# ==============================================================================
# PROYECTO: Ciencia de Datos - Encuesta Nacional Agropecuaria (ENA 2015-2025)
# SCRIPT:   04_entrenar_validar_lightgbm.R
# OBJETIVO: Entrenar y validar 3 familias de modelos (LightGBM, XGBoost y
#           ElasticNet) en 2 escenarios (Completo 27 vars y Ex-Ante 23 vars):
#           1) Aislamiento ciego absoluto de Test 2025 (PROHIBIDO leer Test).
#           2) Validacion temporal Rolling-Origin (2022, 2023, 2024) sin fuga.
#           3) Entrenamiento ponderado por FACTOR_PRODUCTOR con early stopping
#              y seleccion de hiperparametros/umbral congelado tau* (MCC) en
#              Valid 2024.
#           4) Serializacion verificada (<1e-12) y gestion de RAM < 3 GB.
# ==============================================================================

library(DBI)
library(duckdb)
library(Matrix)
library(glmnet)
library(lightgbm)
library(xgboost)

# ------------------------------------------------------------------------------
# 1. HELPERS VECTORIZADOS DE METRICAS (MUESTRAL Y PONDERADO) Y CALIBRACION
# ------------------------------------------------------------------------------

calc_curvas_ponderadas <- function(y_true, y_prob, w = NULL) {
  y_true <- as.numeric(y_true)
  y_prob <- as.numeric(y_prob)
  if (is.null(w)) w <- rep(1.0, length(y_true)) else w <- as.numeric(w)

  ok <- !is.na(y_true) & !is.na(y_prob) & !is.na(w) & w > 0
  y_true <- y_true[ok]
  y_prob <- y_prob[ok]
  w      <- w[ok]

  ord <- order(y_prob, decreasing = TRUE)
  p_s <- y_prob[ord]
  y_s <- y_true[ord]
  w_s <- w[ord]

  cambio  <- c(TRUE, diff(p_s) != 0)
  grp     <- cumsum(cambio)
  pos_w   <- as.numeric(rowsum(w_s * y_s, grp, reorder = FALSE))
  neg_w   <- as.numeric(rowsum(w_s * (1.0 - y_s), grp, reorder = FALSE))

  tp_cum  <- cumsum(pos_w)
  fp_cum  <- cumsum(neg_w)
  tot_pos <- sum(pos_w)
  tot_neg <- sum(neg_w)

  if (tot_pos > 0 && tot_neg > 0) {
    tpr     <- tp_cum / tot_pos
    fpr     <- fp_cum / tot_neg
    prec_c  <- tp_cum / (tp_cum + fp_cum)
    auc_roc <- sum(diff(c(0, fpr)) * (c(0, tpr[-length(tpr)]) + tpr) / 2)
    auc_pr  <- sum(diff(c(0, tpr)) * prec_c)
  } else {
    auc_roc <- NA_real_
    auc_pr  <- NA_real_
  }
  list(auc_roc = auc_roc, auc_pr = auc_pr)
}

calc_logloss_w <- function(y_true, y_prob, w = NULL) {
  eps <- 1e-15
  p <- pmin(pmax(as.numeric(y_prob), eps), 1.0 - eps)
  y <- as.numeric(y_true)
  if (is.null(w)) {
    return(-mean(y * log(p) + (1.0 - y) * log(1.0 - p)))
  }
  w <- as.numeric(w)
  -sum(w * (y * log(p) + (1.0 - y) * log(1.0 - p))) / sum(w)
}

optimizar_umbral_mcc <- function(y_true, y_prob, w = NULL, grid = seq(0.10, 0.90, by = 0.005)) {
  y_true <- as.integer(y_true)
  y_prob <- as.numeric(y_prob)
  if (is.null(w)) w <- rep(1.0, length(y_true)) else w <- as.numeric(w)

  pos   <- (y_true == 1L)
  w_pos <- w[pos];  p_pos <- y_prob[pos];  tot_pos <- sum(w_pos)
  w_neg <- w[!pos]; p_neg <- y_prob[!pos]; tot_neg <- sum(w_neg)

  mcc_v <- vapply(grid, function(tau) {
    tp  <- sum(w_pos[p_pos >= tau])
    fn  <- tot_pos - tp
    fp  <- sum(w_neg[p_neg >= tau])
    tn  <- tot_neg - fp
    den <- sqrt((tp + fp) * (tp + fn) * (tn + fp) * (tn + fn))
    if (den > 0) (tp * tn - fp * fn) / den else 0.0
  }, numeric(1))

  idx <- which.max(mcc_v)
  list(tau_opt = grid[idx], mcc_opt = mcc_v[idx])
}

evaluar_metricas_modelo <- function(y_true, y_prob, umbral, w = NULL, calcular_calibracion = TRUE) {
  y_true <- as.numeric(y_true)
  y_prob <- as.numeric(y_prob)
  usar_w <- !is.null(w)
  w_vec  <- if (usar_w) as.numeric(w) else rep(1.0, length(y_true))

  ok <- !is.na(y_true) & !is.na(y_prob) & !is.na(w_vec) & w_vec > 0
  y_true <- y_true[ok]
  y_prob <- y_prob[ok]
  w_vec  <- w_vec[ok]

  curvas <- calc_curvas_ponderadas(y_true, y_prob, w_vec)

  pred <- as.integer(y_prob >= umbral)
  tp   <- sum(w_vec * (pred == 1L & y_true == 1L))
  tn   <- sum(w_vec * (pred == 0L & y_true == 0L))
  fp   <- sum(w_vec * (pred == 1L & y_true == 0L))
  fn   <- sum(w_vec * (pred == 0L & y_true == 1L))
  wt   <- tp + tn + fp + fn

  acc     <- if (wt > 0) (tp + tn) / wt else NA_real_
  prec    <- if ((tp + fp) > 0) tp / (tp + fp) else 0.0
  sens    <- if ((tp + fn) > 0) tp / (tp + fn) else 0.0
  esp     <- if ((tn + fp) > 0) tn / (tn + fp) else 0.0
  bal_acc <- (sens + esp) / 2.0
  f1      <- if ((prec + sens) > 0) 2.0 * prec * sens / (prec + sens) else 0.0

  denom_mcc <- sqrt((tp + fp) * (tp + fn) * (tn + fp) * (tn + fn))
  mcc       <- if (denom_mcc > 0) (tp * tn - fp * fn) / denom_mcc else 0.0

  p_pos    <- (tp + fn) / wt
  base_maj <- max(p_pos, 1.0 - p_pos)

  eps     <- 1e-15
  p_clip  <- pmin(pmax(y_prob, eps), 1.0 - eps)
  logloss <- -sum(w_vec * (y_true * log(p_clip) + (1.0 - y_true) * log(1.0 - p_clip))) / wt
  brier   <- sum(w_vec * ((y_prob - y_true)^2)) / wt

  cal_int <- NA_real_
  cal_pen <- NA_real_
  if (calcular_calibracion) {
    lp <- stats::qlogis(pmin(pmax(y_prob, 1e-6), 1.0 - 1e-6))
    fit_cal <- tryCatch({
      if (usar_w) {
        w_norm <- w_vec / mean(w_vec)
        suppressWarnings(stats::glm(y_true ~ lp, weights = w_norm, family = stats::quasibinomial()))
      } else {
        stats::glm(y_true ~ lp, family = stats::binomial())
      }
    }, error = function(e) NULL)
    if (!is.null(fit_cal)) {
      cf <- stats::coef(fit_cal)
      cal_int <- unname(cf[1L])
      cal_pen <- unname(cf[2L])
    }
  }

  list(
    metricas = data.frame(
      AUC_ROC              = round(curvas$auc_roc, 4),
      AUC_PR               = round(curvas$auc_pr, 4),
      MCC                  = round(mcc, 4),
      F1_Score             = round(f1, 4),
      Precision            = round(prec, 4),
      Sensibilidad         = round(sens, 4),
      Especificidad        = round(esp, 4),
      Brier_Score          = round(brier, 4),
      LogLoss              = round(logloss, 4),
      Calib_Intercepto     = round(cal_int, 4),
      Calib_Pendiente      = round(cal_pen, 4),
      Balanced_Accuracy    = round(bal_acc, 4),
      Accuracy             = round(acc, 4),
      Baseline_Mayoritaria = round(base_maj, 4),
      Umbral_Tau_Opt       = round(umbral, 3),
      stringsAsFactors     = FALSE
    ),
    cm = data.frame(
      TP = round(tp, 2),
      FP = round(fp, 2),
      TN = round(tn, 2),
      FN = round(fn, 2),
      Total_Peso_o_N = round(wt, 2),
      stringsAsFactors = FALSE
    )
  )
}

# Helper de preprocesamiento GLM Train-only para folds Rolling de ElasticNet (sin fuga)
preprocesar_fold_glm <- function(df_tr, df_va, cols_pred) {
  vars_cat_f <- intersect(VARS_CATEGORICAS, cols_pred)
  vars_num_f <- intersect(VARS_NUMERICAS, cols_pred)
  vars_log_f <- c("P104_SUP_ha", "P217_SUP_ha", "PRODUCCION_KG", "P1001A_TOTAL", "NUM_PARCELAS")

  out_tr <- data.frame(row.names = seq_len(nrow(df_tr)))
  out_va <- data.frame(row.names = seq_len(nrow(df_va)))

  for (col in vars_cat_f) {
    tr_chr <- ifelse(is.na(df_tr[[col]]), "Desconocido", as.character(df_tr[[col]]))
    va_chr <- ifelse(is.na(df_va[[col]]), "Desconocido", as.character(df_va[[col]]))
    lvls_tr <- sort(unique(tr_chr))
    tab_tr  <- table(tr_chr)
    moda_tr <- names(tab_tr)[which.max(tab_tr)]
    fb_lvl  <- if ("Desconocido" %in% lvls_tr) "Desconocido" else moda_tr
    va_chr[!(va_chr %in% lvls_tr)] <- fb_lvl
    out_tr[[col]] <- factor(tr_chr, levels = lvls_tr)
    out_va[[col]] <- factor(va_chr, levels = lvls_tr)
  }

  for (col in vars_num_f) {
    x_tr_o <- as.numeric(df_tr[[col]])
    x_va_o <- as.numeric(df_va[[col]])
    if (sum(is.na(x_tr_o)) > 0L) {
      col_na <- paste0(col, "_isNA")
      out_tr[[col_na]] <- as.integer(is.na(x_tr_o))
      out_va[[col_na]] <- as.integer(is.na(x_va_o))
    }
    med_tr  <- stats::median(x_tr_o, na.rm = TRUE)
    p999_tr <- as.numeric(stats::quantile(x_tr_o, probs = 0.999, na.rm = TRUE))
    x_tr <- pmin(ifelse(is.na(x_tr_o), med_tr, x_tr_o), p999_tr)
    x_va <- pmin(ifelse(is.na(x_va_o), med_tr, x_va_o), p999_tr)
    if (col %in% vars_log_f) {
      x_tr <- log1p(pmax(x_tr, 0))
      x_va <- log1p(pmax(x_va, 0))
    }
    mu_tr <- mean(x_tr)
    sd_tr <- stats::sd(x_tr)
    stopifnot(is.finite(mu_tr), is.finite(sd_tr), sd_tr > 0)
    out_tr[[col]] <- (x_tr - mu_tr) / sd_tr
    out_va[[col]] <- (x_va - mu_tr) / sd_tr
  }

  cols_isna <- setdiff(names(out_tr), cols_pred)
  orden <- c(cols_pred, cols_isna)
  out_tr <- out_tr[, orden, drop = FALSE]
  out_va <- out_va[, orden, drop = FALSE]
  stopifnot(identical(names(out_tr), names(out_va)))
  list(train = out_tr, valid = out_va)
}

# Helper para ajustar ElasticNet sobre grilla temporal de alpha (sin cv.glmnet aleatorio)
ajustar_enet_temporal <- function(X_mm_tr, y_tr, w_tr, X_mm_va, y_va, w_va,
                                  alphas = c(0.1, 0.5, 0.9)) {
  w_tr_norm <- as.numeric(w_tr) / mean(as.numeric(w_tr))
  mejor <- list(logloss_w = Inf)

  for (a in alphas) {
    fit <- glmnet::glmnet(
      x           = X_mm_tr,
      y           = as.integer(y_tr),
      family      = "binomial",
      weights     = w_tr_norm,
      alpha       = a,
      standardize = FALSE
    )
    preds_mat <- stats::predict(fit, newx = X_mm_va, type = "response")
    ll_vec <- apply(preds_mat, 2L, function(pr) calc_logloss_w(y_va, pr, w = w_va))
    j_best <- which.min(ll_vec)

    if (ll_vec[j_best] < mejor$logloss_w) {
      mejor <- list(
        fit       = fit,
        alpha     = a,
        lambda    = fit$lambda[j_best],
        logloss_w = ll_vec[j_best],
        prob_va   = as.numeric(preds_mat[, j_best])
      )
    }
    rm(fit, preds_mat, ll_vec)
  }
  gc(verbose = FALSE)
  mejor
}

# ------------------------------------------------------------------------------
# 2. FUNCION MAESTRA DEL TARGET `out_04`
# ------------------------------------------------------------------------------

ejecutar_04_entrenar_validar_modelos <- function(
  ruta_lgb_train     = "data/processed/split_lgb_train.rds",
  ruta_lgb_valid     = "data/processed/split_lgb_valid.rds",
  ruta_glm_data      = "data/processed/split_glm_data.rds",
  ruta_rolling_folds = "data/processed/split_rolling_folds.rds",
  ruta_parquet       = RUTAS_PROYECTO$parquet_modelo,
  dir_modelos        = RUTAS_PROYECTO$dir_modelos,
  dir_res_05         = "results/05_modelamiento",
  ruta_valid_preds   = "data/processed/valid_predicciones_6modelos.rds"
) {
  set.seed(SEMILLA_GLOBAL)
  t_ini <- Sys.time()

  ruta_lgb_train     <- resolver_ruta(ruta_lgb_train,     "lgb_train")
  ruta_lgb_valid     <- resolver_ruta(ruta_lgb_valid,     "lgb_valid")
  ruta_glm_data      <- resolver_ruta(ruta_glm_data,      "glm_data")
  ruta_rolling_folds <- resolver_ruta(ruta_rolling_folds, "rolling_folds")
  ruta_parquet       <- resolver_ruta(ruta_parquet,       "parquet")

  # Candado ciego de Test 2025: ninguna ruta de entrada puede referenciar Test
  rutas_in <- c(ruta_lgb_train, ruta_lgb_valid, ruta_glm_data, ruta_rolling_folds, ruta_parquet)
  stopifnot(!any(grepl("lgb_test", rutas_in, ignore.case = TRUE)))
  for (p in rutas_in) {
    if (!file.exists(p)) stop(sprintf("No se encontro el archivo requerido: '%s'.", p))
  }

  dir.create(dir_modelos, showWarnings = FALSE, recursive = TRUE)
  dir.create(dir_res_05, showWarnings = FALSE, recursive = TRUE)
  dir.create(dirname(ruta_valid_preds), showWarnings = FALSE, recursive = TRUE)

  ruta_lgb_full   <- file.path(dir_modelos, "lgb_completo.rds")
  ruta_lgb_ex     <- file.path(dir_modelos, "lgb_ex_ante.rds")
  ruta_xgb_full   <- file.path(dir_modelos, "xgb_completo.ubj")
  ruta_xgb_ex     <- file.path(dir_modelos, "xgb_ex_ante.ubj")
  ruta_enet_full  <- file.path(dir_modelos, "enet_completo.rds")
  ruta_enet_ex    <- file.path(dir_modelos, "enet_ex_ante.rds")
  ruta_roll_csv   <- file.path(dir_res_05,  "metricas_rolling_origin_6modelos.csv")
  ruta_val_csv    <- file.path(dir_res_05,  "metricas_valid2024_6modelos.csv")
  ruta_cm_csv     <- file.path(dir_res_05,  "matrices_confusion_valid2024_6modelos.csv")
  ruta_meta_txt   <- file.path(dir_res_05,  "metadatos_entrenamiento_sessionInfo.txt")

  cat("1/6 Cargando splits Train/Valid y validando candados de esquema y aislamiento Test 2025...\n")
  tr_obj <- readRDS(ruta_lgb_train)
  va_obj <- readRDS(ruta_lgb_valid)

  # Candados obligatorios de esquema y aislamiento de Test 2025
  stopifnot(
    is.matrix(tr_obj$X_train_lgb),
    is.matrix(va_obj$X_valid_lgb),
    ncol(tr_obj$X_train_lgb) == 27L,
    ncol(va_obj$X_valid_lgb) == 27L,
    identical(colnames(tr_obj$X_train_lgb), VARS_PREDICTORAS),
    identical(colnames(va_obj$X_valid_lgb), VARS_PREDICTORAS),
    length(VARS_EX_ANTE) == 23L,
    !any(c("PRODUCCION_KG", "P219_EQUIV_KG", "P217_SUP_ha") %in% VARS_EX_ANTE),
    all(va_obj$meta_valid$ANIO == ANIO_VALID),
    !any(va_obj$meta_valid$ANIO == ANIO_TEST)
  )

  rolling_folds <- readRDS(ruta_rolling_folds)
  for (fn in names(rolling_folds)) {
    stopifnot(rolling_folds[[fn]]$anio_valid < ANIO_TEST)
  }

  escenarios <- list(
    Completo = list(cols = VARS_PREDICTORAS, n_vars = 27L),
    Ex_Ante  = list(cols = VARS_EX_ANTE,     n_vars = 23L)
  )

  rolling_rows <- list()
  valid_rows   <- list()
  cm_rows      <- list()
  preds_valid  <- list()
  umbrales_opt <- numeric(0)
  resumen_mods <- list()

  registrar_eval_valid <- function(id_mod, familia, escenario, n_vars, prob_v, info_extra) {
    # Congelar umbral tau* maximizando MCC ponderado exclusivamente sobre Valid 2024
    opt_w <- optimizar_umbral_mcc(va_obj$y_valid, prob_v, w = va_obj$w_valid)
    opt_u <- optimizar_umbral_mcc(va_obj$y_valid, prob_v, w = NULL)
    tau   <- opt_w$tau_opt

    ev_m <- evaluar_metricas_modelo(va_obj$y_valid, prob_v, umbral = tau, w = NULL,           calcular_calibracion = TRUE)
    ev_p <- evaluar_metricas_modelo(va_obj$y_valid, prob_v, umbral = tau, w = va_obj$w_valid, calcular_calibracion = TRUE)

    preds_valid[[id_mod]]  <<- as.numeric(prob_v)
    umbrales_opt[[id_mod]] <<- tau
    resumen_mods[[id_mod]] <<- c(
      list(id_modelo = id_mod, familia = familia, escenario = escenario, n_vars = n_vars,
           tau_opt = tau, tau_mcc_muestral = opt_u$tau_opt),
      info_extra
    )

    valid_rows[[length(valid_rows) + 1L]] <<- cbind(
      data.frame(Modelo = id_mod, Familia = familia, Escenario = escenario, N_Vars = n_vars,
                 Evaluacion = "Muestral", stringsAsFactors = FALSE),
      ev_m$metricas
    )
    valid_rows[[length(valid_rows) + 1L]] <<- cbind(
      data.frame(Modelo = id_mod, Familia = familia, Escenario = escenario, N_Vars = n_vars,
                 Evaluacion = "Ponderado_FACTOR", stringsAsFactors = FALSE),
      ev_p$metricas
    )

    cm_rows[[length(cm_rows) + 1L]] <<- cbind(
      data.frame(Modelo = id_mod, Familia = familia, Escenario = escenario,
                 Evaluacion = "Muestral", Umbral_Tau_Opt = round(tau, 3), stringsAsFactors = FALSE),
      ev_m$cm
    )
    cm_rows[[length(cm_rows) + 1L]] <<- cbind(
      data.frame(Modelo = id_mod, Familia = familia, Escenario = escenario,
                 Evaluacion = "Ponderado_FACTOR", Umbral_Tau_Opt = round(tau, 3), stringsAsFactors = FALSE),
      ev_p$cm
    )

    cat(sprintf("   [%s] Valid24 Pond: AUC=%.4f | PR=%.4f | MCC=%.4f | LogLoss=%.4f | Brier=%.4f | Calib(a=%.3f, b=%.3f) | tau*=%.3f\n",
                id_mod, ev_p$metricas$AUC_ROC, ev_p$metricas$AUC_PR, ev_p$metricas$MCC,
                ev_p$metricas$LogLoss, ev_p$metricas$Brier_Score,
                ev_p$metricas$Calib_Intercepto, ev_p$metricas$Calib_Pendiente, tau))
  }

  registrar_eval_rolling <- function(id_mod, familia, escenario, f_name, anio_va, prob_v, y_v, w_v, best_param_str) {
    opt_f <- optimizar_umbral_mcc(y_v, prob_v, w = w_v)
    ev_m  <- evaluar_metricas_modelo(y_v, prob_v, umbral = opt_f$tau_opt, w = NULL, calcular_calibracion = FALSE)
    ev_p  <- evaluar_metricas_modelo(y_v, prob_v, umbral = opt_f$tau_opt, w = w_v,  calcular_calibracion = FALSE)

    for (par in list(list(tipo = "Muestral", ev = ev_m), list(tipo = "Ponderado_FACTOR", ev = ev_p))) {
      rolling_rows[[length(rolling_rows) + 1L]] <<- data.frame(
        Modelo        = id_mod,
        Familia       = familia,
        Escenario     = escenario,
        Fold          = f_name,
        Anio_Valid    = anio_va,
        Evaluacion    = par$tipo,
        Detalle_Ajuste = best_param_str,
        AUC_ROC       = par$ev$metricas$AUC_ROC,
        AUC_PR        = par$ev$metricas$AUC_PR,
        MCC           = par$ev$metricas$MCC,
        F1_Score      = par$ev$metricas$F1_Score,
        Precision     = par$ev$metricas$Precision,
        Sensibilidad  = par$ev$metricas$Sensibilidad,
        Brier_Score   = par$ev$metricas$Brier_Score,
        LogLoss       = par$ev$metricas$LogLoss,
        stringsAsFactors = FALSE
      )
    }
  }

  # ----------------------------------------------------------------------------
  # A. FAMILIA 1: LIGHTGBM (COMPLETO 27v Y EX-ANTE 23v)
  # ----------------------------------------------------------------------------
  cat("2/6 Entrenando y validando LightGBM (Rolling-Origin 2022-2024 + Valid 2024)...\n")

  params_lgb <- list(
    objective         = "binary",
    metric            = "binary_logloss",
    boosting          = "gbdt",
    learning_rate     = 0.04,
    num_leaves        = 63L,
    max_depth         = 8L,
    min_data_in_leaf  = 100L,
    feature_fraction  = 0.85,
    bagging_fraction  = 0.85,
    bagging_freq      = 1L,
    lambda_l2         = 1.0,
    deterministic     = TRUE,
    num_threads       = 4L,
    seed              = SEMILLA_GLOBAL,
    verbose           = -1L
  )

  for (esc_name in names(escenarios)) {
    cols_sub <- escenarios[[esc_name]]$cols
    cats_sub <- intersect(tr_obj$cat_cols, cols_sub)
    id_mod   <- paste0("LightGBM_", esc_name)
    ruta_mod <- if (esc_name == "Completo") ruta_lgb_full else ruta_lgb_ex

    # Rolling-Origin 2022, 2023, 2024
    for (f_name in names(rolling_folds)) {
      fld <- rolling_folds[[f_name]]
      w_tr_n <- fld$w_train / mean(fld$w_train)
      w_va_n <- fld$w_valid / mean(fld$w_valid)

      dtr_f <- lightgbm::lgb.Dataset(
        data                = fld$X_train[, cols_sub, drop = FALSE],
        label               = fld$y_train,
        weight              = w_tr_n,
        categorical_feature = cats_sub,
        free_raw_data       = TRUE
      )
      dva_f <- lightgbm::lgb.Dataset.create.valid(
        dataset = dtr_f,
        data    = fld$X_valid[, cols_sub, drop = FALSE],
        label   = fld$y_valid,
        weight  = w_va_n
      )
      mod_f <- lightgbm::lgb.train(
        params                = params_lgb,
        data                  = dtr_f,
        nrounds               = 3000L,
        valids                = list(valid = dva_f),
        early_stopping_rounds = 100L,
        verbose               = -1L
      )
      stopifnot(!is.null(mod_f$best_iter), mod_f$best_iter > 0L, mod_f$best_iter < 3000L)
      pr_f <- stats::predict(mod_f, fld$X_valid[, cols_sub, drop = FALSE], num_iteration = mod_f$best_iter)
      registrar_eval_rolling(id_mod, "LightGBM", esc_name, f_name, fld$anio_valid,
                             pr_f, fld$y_valid, fld$w_valid, sprintf("best_iter=%d", mod_f$best_iter))
      rm(dtr_f, dva_f, mod_f, pr_f, w_tr_n, w_va_n); gc(verbose = FALSE)
    }

    # Modelo final Train (2015-2023) -> Valid (2024) con pesos FACTOR_PRODUCTOR
    X_tr_sub <- tr_obj$X_train_lgb[, cols_sub, drop = FALSE]
    X_va_sub <- va_obj$X_valid_lgb[, cols_sub, drop = FALSE]
    w_tr_n   <- tr_obj$w_train / mean(tr_obj$w_train)
    w_va_n   <- va_obj$w_valid / mean(va_obj$w_valid)

    dtr <- lightgbm::lgb.Dataset(
      data                = X_tr_sub,
      label               = tr_obj$y_train,
      weight              = w_tr_n,
      categorical_feature = cats_sub,
      free_raw_data       = TRUE
    )
    dva <- lightgbm::lgb.Dataset.create.valid(
      dataset = dtr,
      data    = X_va_sub,
      label   = va_obj$y_valid,
      weight  = w_va_n
    )
    mod_lgb <- lightgbm::lgb.train(
      params                = params_lgb,
      data                  = dtr,
      nrounds               = 3000L,
      valids                = list(valid = dva),
      early_stopping_rounds = 100L,
      verbose               = -1L
    )
    best_it <- as.integer(mod_lgb$best_iter)
    stopifnot(!is.na(best_it), best_it > 0L, best_it < 3000L)

    pred_orig <- stats::predict(mod_lgb, X_va_sub, num_iteration = best_it)

    # Guardar booster (.rds) y verificar recarga exacta (< 1e-12)
    if (file.exists(ruta_mod)) file.remove(ruta_mod)
    if (exists("saveRDS.lgb.Booster", envir = asNamespace("lightgbm"), inherits = FALSE)) {
      get("saveRDS.lgb.Booster", envir = asNamespace("lightgbm"))(mod_lgb, ruta_mod)
    } else {
      saveRDS(mod_lgb, ruta_mod)
    }
    mod_reload  <- readRDS(ruta_mod)
    pred_reload <- stats::predict(mod_reload, X_va_sub, num_iteration = best_it)
    diff_lgb    <- max(abs(pred_orig - pred_reload))
    stopifnot(diff_lgb < 1e-12)

    registrar_eval_valid(id_mod, "LightGBM", esc_name, length(cols_sub), pred_orig,
                         list(best_iter = best_it, max_diff_reload = diff_lgb, ruta_modelo = ruta_mod))

    rm(X_tr_sub, X_va_sub, dtr, dva, mod_lgb, mod_reload, pred_orig, pred_reload, w_tr_n, w_va_n)
    gc(verbose = FALSE)
  }

  # ----------------------------------------------------------------------------
  # B. FAMILIA 2: XGBOOST (COMPLETO 27v Y EX-ANTE 23v, tree_method = "hist")
  # ----------------------------------------------------------------------------
  cat("3/6 Entrenando y validando XGBoost (Rolling-Origin 2022-2024 + Valid 2024)...\n")

  params_xgb <- list(
    objective        = "binary:logistic",
    eval_metric      = "logloss",
    tree_method      = "hist",
    eta              = 0.04,
    max_depth        = 7L,
    min_child_weight = 50,
    subsample        = 0.85,
    colsample_bytree = 0.85,
    reg_lambda       = 2.0,
    reg_alpha        = 0.5,
    nthread          = 4L,
    seed             = SEMILLA_GLOBAL
  )

  for (esc_name in names(escenarios)) {
    cols_sub <- escenarios[[esc_name]]$cols
    id_mod   <- paste0("XGBoost_", esc_name)
    ruta_mod <- if (esc_name == "Completo") ruta_xgb_full else ruta_xgb_ex

    # Rolling-Origin 2022, 2023, 2024
    for (f_name in names(rolling_folds)) {
      fld <- rolling_folds[[f_name]]
      w_tr_n <- fld$w_train / mean(fld$w_train)
      w_va_n <- fld$w_valid / mean(fld$w_valid)

      dtr_f <- xgboost::xgb.DMatrix(
        data    = fld$X_train[, cols_sub, drop = FALSE],
        label   = as.numeric(fld$y_train),
        weight  = w_tr_n,
        missing = NA
      )
      dva_f <- xgboost::xgb.DMatrix(
        data    = fld$X_valid[, cols_sub, drop = FALSE],
        label   = as.numeric(fld$y_valid),
        weight  = w_va_n,
        missing = NA
      )
      mod_f <- xgboost::xgb.train(
        params                = params_xgb,
        data                  = dtr_f,
        nrounds               = 3000L,
        evals                 = list(valid = dva_f),
        early_stopping_rounds = 100L,
        verbose               = 0L
      )
      best_it_f <- as.integer(xgboost::xgb.attr(mod_f, "best_iteration"))
      stopifnot(!is.na(best_it_f), best_it_f > 0L, best_it_f < 3000L)
      pr_f <- as.numeric(stats::predict(mod_f, dva_f))
      registrar_eval_rolling(id_mod, "XGBoost", esc_name, f_name, fld$anio_valid,
                             pr_f, fld$y_valid, fld$w_valid, sprintf("best_iter=%d", best_it_f))
      rm(dtr_f, dva_f, mod_f, pr_f, w_tr_n, w_va_n); gc(verbose = FALSE)
    }

    # Modelo final Train (2015-2023) -> Valid (2024)
    w_tr_n <- tr_obj$w_train / mean(tr_obj$w_train)
    w_va_n <- va_obj$w_valid / mean(va_obj$w_valid)

    dtr <- xgboost::xgb.DMatrix(
      data    = tr_obj$X_train_lgb[, cols_sub, drop = FALSE],
      label   = as.numeric(tr_obj$y_train),
      weight  = w_tr_n,
      missing = NA
    )
    dva <- xgboost::xgb.DMatrix(
      data    = va_obj$X_valid_lgb[, cols_sub, drop = FALSE],
      label   = as.numeric(va_obj$y_valid),
      weight  = w_va_n,
      missing = NA
    )
    mod_xgb <- xgboost::xgb.train(
      params                = params_xgb,
      data                  = dtr,
      nrounds               = 3000L,
      evals                 = list(valid = dva),
      early_stopping_rounds = 100L,
      verbose               = 0L
    )
    best_it <- as.integer(xgboost::xgb.attr(mod_xgb, "best_iteration"))
    stopifnot(!is.na(best_it), best_it > 0L, best_it < 3000L)

    pred_orig <- as.numeric(stats::predict(mod_xgb, dva))

    # Guardar formato nativo UBJSON y verificar recarga exacta (< 1e-12)
    if (file.exists(ruta_mod)) file.remove(ruta_mod)
    xgboost::xgb.save(mod_xgb, ruta_mod)
    mod_reload  <- xgboost::xgb.load(ruta_mod)
    pred_reload <- as.numeric(stats::predict(mod_reload, dva))
    diff_xgb    <- max(abs(pred_orig - pred_reload))
    stopifnot(diff_xgb < 1e-12)

    registrar_eval_valid(id_mod, "XGBoost", esc_name, length(cols_sub), pred_orig,
                         list(best_iter = best_it, max_diff_reload = diff_xgb, ruta_modelo = ruta_mod))

    rm(dtr, dva, mod_xgb, mod_reload, pred_orig, pred_reload, w_tr_n, w_va_n)
    gc(verbose = FALSE)
  }

  # Liberar matrices de arboles y rolling_folds antes de ElasticNet (RAM < 3 GB)
  rm(tr_obj, rolling_folds)
  gc(verbose = FALSE)

  # ----------------------------------------------------------------------------
  # C. FAMILIA 3: ELASTICNET (COMPLETO Y EX-ANTE VIA glmnet, CERO FUGA TEMPORAL)
  # ----------------------------------------------------------------------------
  cat("4/6 Entrenando y validando ElasticNet (Valid 2024 + Rolling-Origin 2022-2024 sin fuga)...\n")

  glm_obj <- readRDS(ruta_glm_data)
  # Aislamiento estricto de Test 2025: descartar inmediatamente slots de test sin leerlos
  glm_obj$base_test_df <- NULL
  glm_obj$y_test       <- NULL
  glm_obj$w_test       <- NULL
  stopifnot(!any(c("base_test_df", "y_test", "w_test") %in% names(glm_obj)))

  post_vars <- setdiff(VARS_PREDICTORAS, VARS_EX_ANTE)
  excluir_exante_glm <- c(post_vars, paste0(post_vars, "_isNA"))

  cols_glm_full   <- colnames(glm_obj$base_train_df)
  cols_glm_exante <- setdiff(cols_glm_full, excluir_exante_glm)
  stopifnot(length(cols_glm_exante) == 26L)

  esc_glm <- list(
    Completo = list(cols_df = cols_glm_full,   cols_raw = VARS_PREDICTORAS, n_vars = 27L, ruta = ruta_enet_full),
    Ex_Ante  = list(cols_df = cols_glm_exante, cols_raw = VARS_EX_ANTE,     n_vars = 23L, ruta = ruta_enet_ex)
  )

  # C1. Entrenamiento final Train (2015-2023) -> Valid (2024) y Fold_2024 reutilizable
  for (esc_name in names(esc_glm)) {
    eg     <- esc_glm[[esc_name]]
    id_mod <- paste0("ElasticNet_", esc_name)

    df_tr_sub <- glm_obj$base_train_df[, eg$cols_df, drop = FALSE]
    df_va_sub <- glm_obj$base_valid_df[, eg$cols_df, drop = FALSE]

    X_mm_tr <- Matrix::sparse.model.matrix(~ ., data = df_tr_sub)[, -1L, drop = FALSE]
    X_mm_va <- Matrix::sparse.model.matrix(~ ., data = df_va_sub)[, -1L, drop = FALSE]
    stopifnot(identical(colnames(X_mm_tr), colnames(X_mm_va)))

    best_en <- ajustar_enet_temporal(
      X_mm_tr = X_mm_tr, y_tr = glm_obj$y_train, w_tr = glm_obj$w_train,
      X_mm_va = X_mm_va, y_va = glm_obj$y_valid, w_va = glm_obj$w_valid,
      alphas  = c(0.1, 0.5, 0.9)
    )

    # Registrar Fold_2024 reutilizando exactamente el ajuste Train(2015-2023) -> Valid(2024)
    registrar_eval_rolling(
      id_mod, "ElasticNet", esc_name, "Fold_2024", ANIO_VALID,
      best_en$prob_va, glm_obj$y_valid, glm_obj$w_valid,
      sprintf("alpha=%.1f,lambda=%.6g", best_en$alpha, best_en$lambda)
    )

    # Registrar Valid 2024 con calibracion y umbral congelado tau*
    registrar_eval_valid(
      id_mod, "ElasticNet", esc_name, eg$n_vars, best_en$prob_va,
      list(alpha = best_en$alpha, lambda_opt = best_en$lambda,
           n_cols_sparse = ncol(X_mm_tr), ruta_modelo = eg$ruta)
    )

    # Guardar objeto completo ElasticNet y verificar recarga exacta (< 1e-12)
    xlev_sub <- lapply(df_tr_sub[vapply(df_tr_sub, is.factor, logical(1))], levels)
    obj_save <- list(
      modelo_glmnet   = best_en$fit,
      alpha           = best_en$alpha,
      lambda_opt      = best_en$lambda,
      escenario       = esc_name,
      cols_df         = eg$cols_df,
      colnames_mm     = colnames(X_mm_tr),
      terms_obj       = stats::terms(~ ., data = df_tr_sub[1L, , drop = FALSE]),
      xlev            = xlev_sub,
      params_escalado = glm_obj$params_escalado[intersect(names(glm_obj$params_escalado), eg$cols_raw)],
      niveles_cat_glm = glm_obj$niveles_cat_glm[intersect(names(glm_obj$niveles_cat_glm), eg$cols_raw)],
      umbral_opt      = umbrales_opt[[id_mod]]
    )
    if (file.exists(eg$ruta)) file.remove(eg$ruta)
    saveRDS(obj_save, eg$ruta, compress = "gzip")

    en_re     <- readRDS(eg$ruta)
    pred_re   <- as.numeric(stats::predict(en_re$modelo_glmnet, newx = X_mm_va, s = en_re$lambda_opt, type = "response"))
    diff_enet <- max(abs(best_en$prob_va - pred_re))
    stopifnot(diff_enet < 1e-12)
    resumen_mods[[id_mod]]$max_diff_reload <- diff_enet

    rm(df_tr_sub, df_va_sub, X_mm_tr, X_mm_va, best_en, obj_save, en_re, pred_re)
    gc(verbose = FALSE)
  }

  rm(glm_obj); gc(verbose = FALSE)

  # C2. Rolling-Origin Fold_2022 y Fold_2023 para ElasticNet desde Parquet (ANIO <= 2023)
  cat("5/6 Ejecutando Rolling-Origin CV (Fold_2022 y Fold_2023) para ElasticNet desde Parquet (ANIO <= 2023)...\n")

  cols_leer_pq <- unique(c(INDEX_TEMPORAL, TARGET_VAR, "FACTOR_PRODUCTOR", "CODIGO", VARS_PREDICTORAS))
  cols_sql_pq  <- paste(sprintf('"%s"', cols_leer_pq), collapse = ", ")
  df_hist_enet <- local({
    con <- DBI::dbConnect(duckdb::duckdb(), dbdir = ":memory:")
    on.exit(try(DBI::dbDisconnect(con, shutdown = TRUE), silent = TRUE), add = TRUE)
    DBI::dbExecute(con, "PRAGMA threads=1;")
    DBI::dbExecute(con, "PRAGMA memory_limit='3GB';")
    pq_norm <- gsub("'", "''", normalizePath(ruta_parquet, winslash = "/", mustWork = TRUE))
    DBI::dbGetQuery(con, sprintf("SELECT %s FROM read_parquet('%s') WHERE ANIO <= 2023;", cols_sql_pq, pq_norm))
  })
  # Candado ciego estricto: cero filas de 2024 o 2025
  stopifnot(max(df_hist_enet$ANIO) <= 2023L, !any(df_hist_enet$ANIO == ANIO_TEST))

  ix_w_na <- which(is.na(df_hist_enet$FACTOR_PRODUCTOR))
  if (length(ix_w_na) > 0L) {
    stopifnot(all(df_hist_enet$ANIO[ix_w_na] == 2015L & df_hist_enet$CODIGO[ix_w_na] == 2L))
    df_hist_enet$FACTOR_PRODUCTOR[ix_w_na] <- 1.0
  }

  folds_enet <- list(
    Fold_2022 = list(anios_tr = 2015L:2021L, anio_va = 2022L),
    Fold_2023 = list(anios_tr = 2015L:2022L, anio_va = 2023L)
  )

  for (f_name in names(folds_enet)) {
    fd    <- folds_enet[[f_name]]
    ix_tr <- which(df_hist_enet$ANIO %in% fd$anios_tr)
    ix_va <- which(df_hist_enet$ANIO == fd$anio_va)

    y_tr_f <- as.integer(df_hist_enet[[TARGET_VAR]][ix_tr])
    y_va_f <- as.integer(df_hist_enet[[TARGET_VAR]][ix_va])
    w_tr_f <- as.numeric(df_hist_enet$FACTOR_PRODUCTOR[ix_tr])
    w_va_f <- as.numeric(df_hist_enet$FACTOR_PRODUCTOR[ix_va])

    for (esc_name in names(esc_glm)) {
      eg     <- esc_glm[[esc_name]]
      id_mod <- paste0("ElasticNet_", esc_name)

      prep_f <- preprocesar_fold_glm(
        df_tr     = df_hist_enet[ix_tr, eg$cols_raw, drop = FALSE],
        df_va     = df_hist_enet[ix_va, eg$cols_raw, drop = FALSE],
        cols_pred = eg$cols_raw
      )
      X_mm_tr_f <- Matrix::sparse.model.matrix(~ ., data = prep_f$train)[, -1L, drop = FALSE]
      X_mm_va_f <- Matrix::sparse.model.matrix(~ ., data = prep_f$valid)[, -1L, drop = FALSE]
      stopifnot(identical(colnames(X_mm_tr_f), colnames(X_mm_va_f)))

      best_f <- ajustar_enet_temporal(
        X_mm_tr = X_mm_tr_f, y_tr = y_tr_f, w_tr = w_tr_f,
        X_mm_va = X_mm_va_f, y_va = y_va_f, w_va = w_va_f,
        alphas  = c(0.1, 0.5, 0.9)
      )

      registrar_eval_rolling(
        id_mod, "ElasticNet", esc_name, f_name, fd$anio_va,
        best_f$prob_va, y_va_f, w_va_f,
        sprintf("alpha=%.1f,lambda=%.6g", best_f$alpha, best_f$lambda)
      )

      rm(prep_f, X_mm_tr_f, X_mm_va_f, best_f)
      gc(verbose = FALSE)
    }
  }

  rm(df_hist_enet); gc(verbose = FALSE)

  # ----------------------------------------------------------------------------
  # 6. CONSOLIDACION DE TABLAS, CONTRATO PARA R/05 Y TRAZABILIDAD
  # ----------------------------------------------------------------------------
  cat("6/6 Consolidando tablas de metricas, matrices de confusion y contrato para R/05...\n")

  df_roll <- do.call(rbind, rolling_rows)
  df_roll <- df_roll[order(df_roll$Evaluacion, df_roll$Modelo, df_roll$Anio_Valid), ]

  # Agregar resumen Promedio y DE (2022-2024) por Modelo x Evaluacion
  metric_cols_roll <- c("AUC_ROC", "AUC_PR", "MCC", "F1_Score", "Precision", "Sensibilidad", "Brier_Score", "LogLoss")
  grupos_r <- unique(df_roll[, c("Modelo", "Familia", "Escenario", "Evaluacion")])
  resumen_roll_rows <- list()

  for (i in seq_len(nrow(grupos_r))) {
    g <- grupos_r[i, ]
    sub <- df_roll[df_roll$Modelo == g$Modelo & df_roll$Evaluacion == g$Evaluacion, , drop = FALSE]
    meds <- vapply(metric_cols_roll, function(m) round(mean(sub[[m]], na.rm = TRUE), 4), numeric(1))
    des  <- vapply(metric_cols_roll, function(m) round(stats::sd(sub[[m]], na.rm = TRUE), 4), numeric(1))

    r_mean <- data.frame(
      Modelo = g$Modelo, Familia = g$Familia, Escenario = g$Escenario,
      Fold = "Promedio_2022_2024", Anio_Valid = NA_integer_, Evaluacion = g$Evaluacion,
      Detalle_Ajuste = "Media 3 folds", stringsAsFactors = FALSE
    )
    r_sd <- data.frame(
      Modelo = g$Modelo, Familia = g$Familia, Escenario = g$Escenario,
      Fold = "DE_2022_2024", Anio_Valid = NA_integer_, Evaluacion = g$Evaluacion,
      Detalle_Ajuste = "DE 3 folds", stringsAsFactors = FALSE
    )
    for (m in metric_cols_roll) {
      r_mean[[m]] <- meds[[m]]
      r_sd[[m]]   <- des[[m]]
    }
    resumen_roll_rows[[length(resumen_roll_rows) + 1L]] <- r_mean
    resumen_roll_rows[[length(resumen_roll_rows) + 1L]] <- r_sd
  }

  df_roll_final <- rbind(df_roll, do.call(rbind, resumen_roll_rows))
  df_valid_final <- do.call(rbind, valid_rows)
  df_cm_final    <- do.call(rbind, cm_rows)

  write.csv(df_roll_final,  ruta_roll_csv, row.names = FALSE, fileEncoding = "UTF-8")
  write.csv(df_valid_final, ruta_val_csv,  row.names = FALSE, fileEncoding = "UTF-8")
  write.csv(df_cm_final,    ruta_cm_csv,   row.names = FALSE, fileEncoding = "UTF-8")

  # Contrato liviano de Valid 2024 y umbrales congelados para R/05
  saveRDS(
    list(
      predicciones_valid = preds_valid,
      umbrales_opt       = umbrales_opt,
      y_valid            = va_obj$y_valid,
      w_valid            = va_obj$w_valid,
      meta_valid         = va_obj$meta_valid,
      resumen_modelos    = resumen_mods,
      rutas_modelos      = c(
        LightGBM_Completo   = ruta_lgb_full,
        LightGBM_Ex_Ante    = ruta_lgb_ex,
        XGBoost_Completo    = ruta_xgb_full,
        XGBoost_Ex_Ante     = ruta_xgb_ex,
        ElasticNet_Completo = ruta_enet_full,
        ElasticNet_Ex_Ante  = ruta_enet_ex
      )
    ),
    ruta_valid_preds,
    compress = "gzip"
  )

  # Guardar trazabilidad y sessionInfo()
  sink_base <- sink.number()
  sink(ruta_meta_txt)
  on.exit(while (sink.number() > sink_base) sink(), add = TRUE)
  cat("METADATOS DE ENTRENAMIENTO Y VALIDACION (SCRIPT 04 - 6 MODELOS)\n")
  cat("Fecha/Hora fin:", as.character(Sys.time()), "\n")
  cat("Tiempo total (s):", round(as.numeric(difftime(Sys.time(), t_ini, units = "secs")), 2), "\n")
  cat("Versiones: lightgbm=", as.character(packageVersion("lightgbm")),
      "| xgboost=", as.character(packageVersion("xgboost")),
      "| glmnet=", as.character(packageVersion("glmnet")), "\n\n")
  print(df_valid_final[df_valid_final$Evaluacion == "Ponderado_FACTOR", ], row.names = FALSE)
  cat("\n")
  print(utils::sessionInfo())
  if (sink.number() > sink_base) sink()

  rm(va_obj); gc(verbose = FALSE)

  t_tot <- round(as.numeric(difftime(Sys.time(), t_ini, units = "secs")), 2)
  cat(sprintf("\nEntrenamiento y validacion de los 6 modelos completados en %s s.\n", t_tot))

  c(
    valid_preds        = ruta_valid_preds,
    metricas_rolling   = ruta_roll_csv,
    metricas_valid2024 = ruta_val_csv,
    matrices_confusion = ruta_cm_csv,
    lgb_completo       = ruta_lgb_full,
    lgb_ex_ante        = ruta_lgb_ex,
    xgb_completo       = ruta_xgb_full,
    xgb_ex_ante        = ruta_xgb_ex,
    enet_completo      = ruta_enet_full,
    enet_ex_ante       = ruta_enet_ex,
    meta_log           = ruta_meta_txt
  )
}
