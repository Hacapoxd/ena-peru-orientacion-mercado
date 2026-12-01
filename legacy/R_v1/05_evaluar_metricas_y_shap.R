# ==============================================================================
# PROYECTO: Ciencia de Datos - Encuesta Nacional Agropecuaria (ENA 2015-2025)
# SCRIPT:   05_evaluar_metricas_y_shap.R
# OBJETIVO: Evaluacion ciega unica sobre Test Hold-out 2025 (158,721 cultivos;
#           35,687 UAs) de los 6 modelos entrenados en out_04 (LightGBM,
#           XGBoost, ElasticNet x Completo 27v y Ex-Ante 23v):
#           1) Recarga verificada (<1e-12 vs Valid 2024) y umbrales congelados.
#           2) Metricas principales y complementarias (ponderadas y muestrales),
#              calibracion logistica, ECE y curvas por deciles.
#           3) Bootstrap pareado estratificado por productor (LLAVE_UA, B=1000)
#              para IC 95% y diferencias pareadas entre modelos/escenarios.
#           4) Desagregacion por REGION, CCDD (n>=100) y CODIGO.
# NOTA:     TreeSHAP / Linear SHAP se aisla en R/06 para modularidad y RAM <3GB.
# ==============================================================================

library(Matrix)
library(glmnet)
library(lightgbm)
library(xgboost)

# ------------------------------------------------------------------------------
# 1. HELPERS EXACTOS DE METRICAS, CALIBRACION, DECILES Y BOOTSTRAP POR BLOQUES
# ------------------------------------------------------------------------------

calc_curvas_exactas_05 <- function(y_true, y_prob, w = NULL) {
  y_true <- as.numeric(y_true)
  y_prob <- as.numeric(y_prob)
  w_vec  <- if (is.null(w)) rep(1.0, length(y_true)) else as.numeric(w)

  ok <- !is.na(y_true) & !is.na(y_prob) & !is.na(w_vec) & w_vec > 0
  y_true <- y_true[ok]; y_prob <- y_prob[ok]; w_vec <- w_vec[ok]

  ord <- order(y_prob, decreasing = TRUE)
  p_s <- y_prob[ord]; y_s <- y_true[ord]; w_s <- w_vec[ord]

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

calc_calibracion_deciles_05 <- function(y_true, y_prob, w = NULL, n_deciles = 10L) {
  y_true <- as.numeric(y_true)
  y_prob <- as.numeric(y_prob)
  usar_w <- !is.null(w)
  w_vec  <- if (usar_w) as.numeric(w) else rep(1.0, length(y_true))

  ok <- !is.na(y_true) & !is.na(y_prob) & !is.na(w_vec) & w_vec > 0
  y_true <- y_true[ok]; y_prob <- y_prob[ok]; w_vec <- w_vec[ok]

  # Deciles por cuantiles empiricos de probabilidad predicha (con fallback por rango si hay empates)
  qs <- unique(as.numeric(stats::quantile(y_prob, probs = seq(0, 1, length.out = n_deciles + 1L))))
  if (length(qs) == (n_deciles + 1L)) {
    dec <- as.integer(cut(y_prob, breaks = qs, include.lowest = TRUE, labels = FALSE))
  } else {
    r <- rank(y_prob, ties.method = "first")
    dec <- as.integer(ceiling(r * n_deciles / length(r)))
  }

  w_tot <- sum(w_vec)
  ece   <- 0.0
  rows  <- vector("list", n_deciles)

  for (d in seq_len(n_deciles)) {
    ix <- which(dec == d)
    if (length(ix) == 0L) next
    wd   <- w_vec[ix]
    yd   <- y_true[ix]
    pd   <- y_prob[ix]
    w_d  <- sum(wd)
    p_m  <- sum(wd * pd) / w_d
    o_m  <- sum(wd * yd) / w_d
    ece  <- ece + (w_d / w_tot) * abs(o_m - p_m)

    # Tamano efectivo de Kish para IC 95% de tasa observada en el decil
    n_eff <- if (usar_w) (w_d^2) / sum(wd^2) else length(ix)
    se_o  <- sqrt(max(o_m * (1.0 - o_m), 0.0) / max(n_eff, 1.0))
    ic_i  <- max(0.0, o_m - 1.96 * se_o)
    ic_s  <- min(1.0, o_m + 1.96 * se_o)

    rows[[d]] <- data.frame(
      decil           = d,
      n               = length(ix),
      peso_total      = round(w_d, 2),
      prob_pred_media = round(p_m, 4),
      tasa_obs_media  = round(o_m, 4),
      ic_inf          = round(ic_i, 4),
      ic_sup          = round(ic_s, 4),
      stringsAsFactors = FALSE
    )
  }

  list(ece = ece, tabla = do.call(rbind, rows))
}

evaluar_modelo_05 <- function(y_true, y_prob, umbral, w = NULL, calcular_deciles = TRUE) {
  y_true <- as.numeric(y_true)
  y_prob <- as.numeric(y_prob)
  usar_w <- !is.null(w)
  w_vec  <- if (usar_w) as.numeric(w) else rep(1.0, length(y_true))

  ok <- !is.na(y_true) & !is.na(y_prob) & !is.na(w_vec) & w_vec > 0
  y_true <- y_true[ok]; y_prob <- y_prob[ok]; w_vec <- w_vec[ok]

  curvas <- calc_curvas_exactas_05(y_true, y_prob, w_vec)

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

  tasa_pos <- (tp + fn) / wt
  base_maj <- max(tasa_pos, 1.0 - tasa_pos)

  eps     <- 1e-15
  p_clip  <- pmin(pmax(y_prob, eps), 1.0 - eps)
  logloss <- -sum(w_vec * (y_true * log(p_clip) + (1.0 - y_true) * log(1.0 - p_clip))) / wt
  brier   <- sum(w_vec * ((y_prob - y_true)^2)) / wt

  # Calibracion logistica (intercepto y pendiente)
  cal_int <- NA_real_
  cal_pen <- NA_real_
  if (length(unique(y_true)) == 2L && stats::sd(y_prob) > 0) {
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

  dec_info <- if (calcular_deciles) {
    calc_calibracion_deciles_05(y_true, y_prob, w = if (usar_w) w_vec else NULL, n_deciles = 10L)
  } else {
    list(ece = NA_real_, tabla = NULL)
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
      ECE                  = round(dec_info$ece, 4),
      Balanced_Accuracy    = round(bal_acc, 4),
      Accuracy             = round(acc, 4),
      Baseline_Mayoritaria = round(base_maj, 4),
      Tasa_Venta_Obs       = round(tasa_pos, 4),
      Umbral_Tau_Opt       = round(umbral, 3),
      stringsAsFactors     = FALSE
    ),
    cm = data.frame(
      TP             = round(tp, 2),
      FP             = round(fp, 2),
      TN             = round(tn, 2),
      FN             = round(fn, 2),
      Total_Peso_o_N = round(wt, 2),
      stringsAsFactors = FALSE
    ),
    deciles = dec_info$tabla
  )
}

# Precalculo por modelo para bootstrap pareado exacto y ultra-rapido en bloques
preparar_modelo_bootstrap <- function(y_true, y_prob, tau) {
  ord    <- order(y_prob, decreasing = TRUE)
  p_s    <- y_prob[ord]
  y_s    <- as.numeric(y_true[ord])
  cambio <- c(TRUE, diff(p_s) != 0)
  grp    <- cumsum(cambio)

  pred   <- as.integer(y_prob >= tau)
  eps    <- 1e-15
  p_clip <- pmin(pmax(y_prob, eps), 1.0 - eps)

  list(
    ord     = ord,
    grp     = grp,
    is_pos  = (y_s == 1.0),
    is_neg  = (y_s == 0.0),
    brier_i = (y_prob - y_true)^2,
    ll_i    = -(y_true * log(p_clip) + (1.0 - y_true) * log(1.0 - p_clip)),
    tp_i    = as.numeric(pred == 1L & y_true == 1L),
    tn_i    = as.numeric(pred == 0L & y_true == 0L),
    fp_i    = as.numeric(pred == 1L & y_true == 0L),
    fn_i    = as.numeric(pred == 0L & y_true == 1L)
  )
}

evaluar_bloque_bootstrap <- function(prep, W_mat) {
  # W_mat: matriz [n_rows x B_chunk] de pesos efectivos (mult_i o mult_i * w_i)
  wt <- colSums(W_mat)

  brier <- as.numeric(crossprod(prep$brier_i, W_mat)) / wt
  ll    <- as.numeric(crossprod(prep$ll_i,    W_mat)) / wt
  tp    <- as.numeric(crossprod(prep$tp_i,    W_mat))
  tn    <- as.numeric(crossprod(prep$tn_i,    W_mat))
  fp    <- as.numeric(crossprod(prep$fp_i,    W_mat))
  fn    <- as.numeric(crossprod(prep$fn_i,    W_mat))

  prec <- ifelse((tp + fp) > 0, tp / (tp + fp), 0.0)
  sens <- ifelse((tp + fn) > 0, tp / (tp + fn), 0.0)
  f1   <- ifelse((prec + sens) > 0, 2.0 * prec * sens / (prec + sens), 0.0)
  den  <- sqrt((tp + fp) * (tp + fn) * (tn + fp) * (tn + fn))
  mcc  <- ifelse(den > 0, (tp * tn - fp * fn) / den, 0.0)

  # Curvas exactas libres de sesgo por empates sobre el bloque (C rowsum)
  W_ord <- W_mat[prep$ord, , drop = FALSE]
  W_pos <- W_ord; W_pos[prep$is_neg, ] <- 0.0
  W_neg <- W_ord; W_neg[prep$is_pos, ] <- 0.0

  pos_g <- rowsum(W_pos, prep$grp, reorder = FALSE)
  neg_g <- rowsum(W_neg, prep$grp, reorder = FALSE)
  rm(W_ord, W_pos, W_neg)

  tp_c <- apply(pos_g, 2L, cumsum)
  fp_c <- apply(neg_g, 2L, cumsum)
  n_g  <- nrow(pos_g)

  tot_p <- tp_c[n_g, ]
  tot_n <- fp_c[n_g, ]

  tpr  <- sweep(tp_c, 2L, tot_p, "/")
  fpr  <- sweep(fp_c, 2L, tot_n, "/")
  tot_c <- tp_c + fp_c
  prec_c <- ifelse(tot_c > 0, tp_c / tot_c, 0.0)

  zeros_row <- matrix(0.0, nrow = 1L, ncol = ncol(tpr))
  tpr_prev  <- rbind(zeros_row, tpr[-n_g, , drop = FALSE])
  fpr_prev  <- rbind(zeros_row, fpr[-n_g, , drop = FALSE])

  auc_roc <- colSums((fpr - fpr_prev) * (tpr_prev + tpr) * 0.5)
  auc_pr  <- colSums((tpr - tpr_prev) * prec_c)

  cbind(
    AUC_ROC     = auc_roc,
    AUC_PR      = auc_pr,
    MCC         = mcc,
    F1_Score    = f1,
    Brier_Score = brier,
    LogLoss     = ll
  )
}

# ------------------------------------------------------------------------------
# 2. FUNCION MAESTRA DEL TARGET `out_05`
# ------------------------------------------------------------------------------

ejecutar_05_evaluacion_test2025 <- function(
  ruta_lgb_valid    = "data/processed/split_lgb_valid.rds",
  ruta_lgb_test     = "data/processed/split_lgb_test.rds",
  ruta_glm_data     = "data/processed/split_glm_data.rds",
  ruta_valid_preds  = "data/processed/valid_predicciones_6modelos.rds",
  ruta_lgb_full     = "models/lgb_completo.rds",
  ruta_lgb_ex       = "models/lgb_ex_ante.rds",
  ruta_xgb_full     = "models/xgb_completo.ubj",
  ruta_xgb_ex       = "models/xgb_ex_ante.ubj",
  ruta_enet_full    = "models/enet_completo.rds",
  ruta_enet_ex      = "models/enet_ex_ante.rds",
  dir_res_06        = "results/06_evaluacion_test",
  ruta_test_preds   = "data/processed/test2025_predicciones_6modelos.rds",
  B_boot            = 1000L
) {
  set.seed(SEMILLA_GLOBAL)
  t0 <- Sys.time()

  rutas_req <- c(
    ruta_lgb_valid, ruta_lgb_test, ruta_glm_data, ruta_valid_preds,
    ruta_lgb_full, ruta_lgb_ex, ruta_xgb_full, ruta_xgb_ex,
    ruta_enet_full, ruta_enet_ex
  )
  for (p in rutas_req) {
    if (!file.exists(p)) stop(sprintf("No se encontro el insumo requerido: '%s'.", p))
  }

  dir.create(dir_res_06, showWarnings = FALSE, recursive = TRUE)
  dir.create(dirname(ruta_test_preds), showWarnings = FALSE, recursive = TRUE)

  # 1. Recarga verificada (<1e-12 sobre Valid 2024) y prediccion sobre Test 2025
  cat("1/5 Recargando los 6 modelos, verificando <1e-12 en Valid 2024 y prediciendo en Test 2025...\n")

  vp     <- readRDS(ruta_valid_preds)
  va_obj <- readRDS(ruta_lgb_valid)
  te_obj <- readRDS(ruta_lgb_test)

  umbrales_opt <- vp$umbrales_opt
  y_test       <- as.integer(te_obj$y_test)
  w_test       <- as.numeric(te_obj$w_test)
  meta_test    <- te_obj$meta_test

  stopifnot(
    nrow(te_obj$X_test_lgb) == 158721L,
    length(unique(meta_test$LLAVE_UA)) == 35687L,
    all(meta_test$ANIO == ANIO_TEST),
    identical(colnames(te_obj$X_test_lgb), VARS_PREDICTORAS),
    all(!is.na(w_test) & w_test > 0)
  )

  catalogo_modelos <- data.frame(
    Modelo    = c("LightGBM_Completo", "LightGBM_Ex_Ante", "XGBoost_Completo", "XGBoost_Ex_Ante", "ElasticNet_Completo", "ElasticNet_Ex_Ante"),
    Familia   = c("LightGBM", "LightGBM", "XGBoost", "XGBoost", "ElasticNet", "ElasticNet"),
    Escenario = c("Completo", "Ex_Ante", "Completo", "Ex_Ante", "Completo", "Ex_Ante"),
    N_Vars    = c(27L, 23L, 27L, 23L, 27L, 23L),
    stringsAsFactors = FALSE
  )

  preds_test  <- list()
  verif_rec   <- numeric(0)

  validar_probs_test <- function(p, nombre) {
    stopifnot(
      is.numeric(p),
      length(p) == 158721L,
      !anyNA(p),
      !any(is.nan(p)),
      !any(is.infinite(p)),
      all(p > 0 & p < 1)
    )
    invisible(TRUE)
  }

  # A. LightGBM (Completo y Ex-Ante)
  for (cfg in list(
    list(id = "LightGBM_Completo", cols = VARS_PREDICTORAS, ruta = ruta_lgb_full),
    list(id = "LightGBM_Ex_Ante",  cols = VARS_EX_ANTE,     ruta = ruta_lgb_ex)
  )) {
    mod <- readRDS(cfg$ruta)
    bi  <- as.integer(mod$best_iter)
    p_va_re <- as.numeric(stats::predict(mod, va_obj$X_valid_lgb[, cfg$cols, drop = FALSE], num_iteration = bi))
    diff_v  <- max(abs(p_va_re - vp$predicciones_valid[[cfg$id]]))
    stopifnot(diff_v < 1e-12)
    verif_rec[[cfg$id]] <- diff_v

    p_te <- as.numeric(stats::predict(mod, te_obj$X_test_lgb[, cfg$cols, drop = FALSE], num_iteration = bi))
    validar_probs_test(p_te, cfg$id)
    preds_test[[cfg$id]] <- p_te
    cat(sprintf("   [%s] Recarga Valid24 diff=%.2e | tau* congelado=%.3f | Test25 listo\n",
                cfg$id, diff_v, umbrales_opt[[cfg$id]]))
    rm(mod, p_va_re); gc(verbose = FALSE)
  }

  # B. XGBoost (Completo y Ex-Ante)
  for (cfg in list(
    list(id = "XGBoost_Completo", cols = VARS_PREDICTORAS, ruta = ruta_xgb_full),
    list(id = "XGBoost_Ex_Ante",  cols = VARS_EX_ANTE,     ruta = ruta_xgb_ex)
  )) {
    mod <- xgboost::xgb.load(cfg$ruta)
    dva <- xgboost::xgb.DMatrix(data = va_obj$X_valid_lgb[, cfg$cols, drop = FALSE], missing = NA)
    p_va_re <- as.numeric(stats::predict(mod, dva))
    diff_v  <- max(abs(p_va_re - vp$predicciones_valid[[cfg$id]]))
    stopifnot(diff_v < 1e-12)
    verif_rec[[cfg$id]] <- diff_v

    dte  <- xgboost::xgb.DMatrix(data = te_obj$X_test_lgb[, cfg$cols, drop = FALSE], missing = NA)
    p_te <- as.numeric(stats::predict(mod, dte))
    validar_probs_test(p_te, cfg$id)
    preds_test[[cfg$id]] <- p_te
    cat(sprintf("   [%s] Recarga Valid24 diff=%.2e | tau* congelado=%.3f | Test25 listo\n",
                cfg$id, diff_v, umbrales_opt[[cfg$id]]))
    rm(mod, dva, dte, p_va_re); gc(verbose = FALSE)
  }

  # Liberar matrices de arboles antes de cargar GLM/ElasticNet (RAM < 3 GB)
  rm(va_obj); gc(verbose = FALSE)
  te_obj$X_test_lgb <- NULL
  gc(verbose = FALSE)

  # C. ElasticNet (Completo y Ex-Ante) — liberar cada modelo inmediatamente tras predecir
  glm_obj <- readRDS(ruta_glm_data)
  glm_obj$base_train_df <- NULL
  glm_obj$y_train       <- NULL
  glm_obj$w_train       <- NULL
  gc(verbose = FALSE)

  for (cfg in list(
    list(id = "ElasticNet_Completo", ruta = ruta_enet_full),
    list(id = "ElasticNet_Ex_Ante",  ruta = ruta_enet_ex)
  )) {
    en <- readRDS(cfg$ruta)
    X_mm_va <- Matrix::sparse.model.matrix(~ ., data = glm_obj$base_valid_df[, en$cols_df, drop = FALSE])[, -1L, drop = FALSE]
    X_mm_te <- Matrix::sparse.model.matrix(~ ., data = glm_obj$base_test_df[,  en$cols_df, drop = FALSE])[, -1L, drop = FALSE]
    stopifnot(
      identical(colnames(X_mm_va), en$colnames_mm),
      identical(colnames(X_mm_te), en$colnames_mm)
    )

    p_va_re <- as.numeric(stats::predict(en$modelo_glmnet, newx = X_mm_va, s = en$lambda_opt, type = "response"))
    diff_v  <- max(abs(p_va_re - vp$predicciones_valid[[cfg$id]]))
    stopifnot(diff_v < 1e-12)
    verif_rec[[cfg$id]] <- diff_v

    p_te <- as.numeric(stats::predict(en$modelo_glmnet, newx = X_mm_te, s = en$lambda_opt, type = "response"))
    validar_probs_test(p_te, cfg$id)
    preds_test[[cfg$id]] <- p_te
    cat(sprintf("   [%s] Recarga Valid24 diff=%.2e | tau* congelado=%.3f | Test25 listo\n",
                cfg$id, diff_v, umbrales_opt[[cfg$id]]))
    rm(en, X_mm_va, X_mm_te, p_va_re); gc(verbose = FALSE)
  }

  rm(glm_obj, vp); gc(verbose = FALSE)

  # 2. Metricas puntuales, calibracion, deciles y matrices de confusion --------
  cat("2/5 Calculando metricas exactas, calibracion, deciles y matrices de confusion en Test 2025...\n")

  eval_rows <- list()
  cm_rows   <- list()
  dec_rows  <- list()

  for (i in seq_len(nrow(catalogo_modelos))) {
    m_info <- catalogo_modelos[i, ]
    id_m   <- m_info$Modelo
    p_m    <- preds_test[[id_m]]
    tau_m  <- umbrales_opt[[id_m]]

    ev_p <- evaluar_modelo_05(y_test, p_m, umbral = tau_m, w = w_test, calcular_deciles = TRUE)
    ev_u <- evaluar_modelo_05(y_test, p_m, umbral = tau_m, w = NULL,   calcular_deciles = TRUE)

    for (par in list(list(et = "Ponderado_FACTOR", ev = ev_p), list(et = "Muestral", ev = ev_u))) {
      eval_rows[[length(eval_rows) + 1L]] <- cbind(
        data.frame(Modelo = id_m, Familia = m_info$Familia, Escenario = m_info$Escenario,
                   N_Vars = m_info$N_Vars, Evaluacion = par$et, stringsAsFactors = FALSE),
        par$ev$metricas
      )
      cm_rows[[length(cm_rows) + 1L]] <- cbind(
        data.frame(Modelo = id_m, Familia = m_info$Familia, Escenario = m_info$Escenario,
                   Evaluacion = par$et, Umbral_Tau_Opt = round(tau_m, 3), stringsAsFactors = FALSE),
        par$ev$cm
      )
      dec_rows[[length(dec_rows) + 1L]] <- cbind(
        data.frame(Modelo = id_m, Familia = m_info$Familia, Escenario = m_info$Escenario,
                   Evaluacion = par$et, stringsAsFactors = FALSE),
        par$ev$deciles
      )
    }
  }

  df_eval <- do.call(rbind, eval_rows)
  df_cm   <- do.call(rbind, cm_rows)
  df_dec  <- do.call(rbind, dec_rows)

  # 3. Bootstrap Pareado Estratificado por Productor (LLAVE_UA, B = 1,000) -----
  cat(sprintf("3/5 Ejecutando bootstrap pareado estratificado por LLAVE_UA (B = %d) para los 6 modelos...\n", B_boot))

  ua_fac     <- factor(meta_test$LLAVE_UA)
  ua_idx_row <- as.integer(ua_fac)
  n_uas      <- nlevels(ua_fac)
  first_row_ua <- match(seq_len(n_uas), ua_idx_row)

  # Usar ESTRATO si esta disponible; de lo contrario estratificar por REGION x CODIGO
  if (all(!is.na(meta_test$ESTRATO)) && length(unique(meta_test$ESTRATO)) > 1L) {
    est_ua   <- as.character(meta_test$ESTRATO[first_row_ua])
    est_desc <- "ESTRATO"
  } else {
    est_ua   <- paste0("R", meta_test$REGION[first_row_ua], "_C", meta_test$CODIGO[first_row_ua])
    est_desc <- "REGION_x_CODIGO (ESTRATO ausente en fuente 01)"
  }
  stopifnot(!anyNA(est_ua), n_uas == 35687L)
  cat(sprintf("   Estratificacion bootstrap: %s (%d estratos; %d UAs unicas)\n",
              est_desc, length(unique(est_ua)), n_uas))

  grupos_est <- split(seq_len(n_uas), est_ua)

  # Precomputar estructuras por modelo una sola vez
  preps_boot <- lapply(catalogo_modelos$Modelo, function(id_m) {
    preparar_modelo_bootstrap(y_test, preds_test[[id_m]], umbrales_opt[[id_m]])
  })
  names(preps_boot) <- catalogo_modelos$Modelo

  metric_names_boot <- c("AUC_ROC", "AUC_PR", "MCC", "F1_Score", "Brier_Score", "LogLoss")
  n_mods <- nrow(catalogo_modelos)
  n_met  <- length(metric_names_boot)

  boot_pond <- array(NA_real_, dim = c(B_boot, n_met, n_mods),
                     dimnames = list(NULL, metric_names_boot, catalogo_modelos$Modelo))
  boot_mues <- array(NA_real_, dim = c(B_boot, n_met, n_mods),
                     dimnames = list(NULL, metric_names_boot, catalogo_modelos$Modelo))

  # Generar exactamente las mismas B=1000 replicas estratificadas por bloques de 25 (RAM < 150 MB)
  set.seed(SEMILLA_GLOBAL)
  B_chunk <- 25L
  n_rows  <- length(y_test)

  for (b_start in seq(1L, B_boot, by = B_chunk)) {
    b_end <- min(B_boot, b_start + B_chunk - 1L)
    k_blk <- b_end - b_start + 1L

    # Multiplicidades por UA -> expandidas a multiplicidades por fila [n_rows x k_blk]
    mult_ua_blk <- matrix(0L, nrow = n_uas, ncol = k_blk)
    for (g_uas in grupos_est) {
      ng <- length(g_uas)
      for (j in seq_len(k_blk)) {
        draws <- sample.int(ng, ng, replace = TRUE)
        mult_ua_blk[g_uas, j] <- tabulate(draws, nbins = ng)
      }
    }

    W_mues <- matrix(as.numeric(mult_ua_blk[ua_idx_row, ]), nrow = n_rows, ncol = k_blk)
    W_pond <- W_mues * w_test
    rm(mult_ua_blk)

    for (m_idx in seq_len(n_mods)) {
      id_m <- catalogo_modelos$Modelo[m_idx]
      boot_pond[b_start:b_end, , m_idx] <- evaluar_bloque_bootstrap(preps_boot[[id_m]], W_pond)
      boot_mues[b_start:b_end, , m_idx] <- evaluar_bloque_bootstrap(preps_boot[[id_m]], W_mues)
    }

    rm(W_mues, W_pond)
    if (b_end %% 250L == 0L || b_end == B_boot) {
      gc(verbose = FALSE)
      cat(sprintf("   Bootstrap progreso: %d / %d replicas completadas\n", b_end, B_boot))
    }
  }
  rm(preps_boot); gc(verbose = FALSE)

  # Adjuntar IC 95% (percentiles 2.5% y 97.5%) a df_eval
  for (mn in metric_names_boot) {
    df_eval[[paste0(mn, "_IC95_Inf")]] <- NA_real_
    df_eval[[paste0(mn, "_IC95_Sup")]] <- NA_real_
  }
  df_eval$Estratificacion_Bootstrap <- est_desc
  df_eval$B_Replicas <- B_boot

  for (i in seq_len(nrow(df_eval))) {
    id_m <- df_eval$Modelo[i]
    arr  <- if (df_eval$Evaluacion[i] == "Ponderado_FACTOR") boot_pond[, , id_m] else boot_mues[, , id_m]
    for (mn in metric_names_boot) {
      qs <- stats::quantile(arr[, mn], probs = c(0.025, 0.975), na.rm = TRUE)
      df_eval[[paste0(mn, "_IC95_Inf")]][i] <- round(unname(qs[1L]), 4)
      df_eval[[paste0(mn, "_IC95_Sup")]][i] <- round(unname(qs[2L]), 4)
    }
  }

  # Diferencias pareadas entre modelos (6 comparaciones obligatorias)
  pares_comp <- list(
    c("LightGBM_Completo", "ElasticNet_Completo"),
    c("XGBoost_Completo",  "ElasticNet_Completo"),
    c("LightGBM_Completo", "XGBoost_Completo"),
    c("LightGBM_Ex_Ante",  "ElasticNet_Ex_Ante"),
    c("LightGBM_Ex_Ante",  "XGBoost_Ex_Ante"),
    c("LightGBM_Completo", "LightGBM_Ex_Ante")
  )

  comp_rows <- list()
  for (par_ev in list(
    list(et = "Ponderado_FACTOR", arr = boot_pond),
    list(et = "Muestral",         arr = boot_mues)
  )) {
    for (pr in pares_comp) {
      mA <- pr[1L]; mB <- pr[2L]
      rowA <- df_eval[df_eval$Modelo == mA & df_eval$Evaluacion == par_ev$et, ]
      rowB <- df_eval[df_eval$Modelo == mB & df_eval$Evaluacion == par_ev$et, ]
      for (mn in metric_names_boot) {
        d_boot <- par_ev$arr[, mn, mA] - par_ev$arr[, mn, mB]
        d_punt <- rowA[[mn]][1L] - rowB[[mn]][1L]
        qs     <- stats::quantile(d_boot, probs = c(0.025, 0.975), na.rm = TRUE)
        p_emp  <- min(1.0, (2.0 * min(sum(d_boot <= 0), sum(d_boot >= 0)) + 1.0) / (B_boot + 1.0))

        comp_rows[[length(comp_rows) + 1L]] <- data.frame(
          Comparacion      = paste0(mA, " vs. ", mB),
          Modelo_A         = mA,
          Modelo_B         = mB,
          Evaluacion       = par_ev$et,
          Metrica          = mn,
          Valor_A          = rowA[[mn]][1L],
          Valor_B          = rowB[[mn]][1L],
          Delta_Puntual    = round(d_punt, 4),
          Delta_IC95_Inf   = round(unname(qs[1L]), 4),
          Delta_IC95_Sup   = round(unname(qs[2L]), 4),
          P_Valor_Empirico = round(p_emp, 4),
          Significativo_95 = (unname(qs[1L]) > 0 | unname(qs[2L]) < 0),
          stringsAsFactors = FALSE
        )
      }
    }
  }
  df_comp_par <- do.call(rbind, comp_rows)
  rm(boot_pond, boot_mues); gc(verbose = FALSE)

  # 4. Evaluacion por Subgrupos en Test 2025 (REGION, CCDD >= 100, CODIGO) -----
  cat("4/5 Evaluando subgrupos en Test 2025 (REGION, CCDD con n>=100 y CODIGO)...\n")

  sub_specs <- list()

  # REGION
  for (cod in names(ETIQUETAS_INEI$REGION)) {
    ix <- which(as.character(meta_test$REGION) == cod)
    sub_specs[[length(sub_specs) + 1L]] <- list(
      dim = "REGION", cod = cod, lbl = ETIQUETAS_INEI$REGION[[cod]], ix = ix
    )
  }

  # CCDD (solo departamentos con n >= 100; reportar excluidos explicitamente)
  ccdd_chr <- ifelse(is.na(meta_test$CCDD), "NA", as.character(meta_test$CCDD))
  tab_ccdd <- table(ccdd_chr)
  ccdd_excl <- character(0)
  for (cod in names(ETIQUETAS_INEI$CCDD)) {
    ix <- which(ccdd_chr == cod)
    if (length(ix) >= 100L) {
      sub_specs[[length(sub_specs) + 1L]] <- list(
        dim = "CCDD", cod = cod, lbl = ETIQUETAS_INEI$CCDD[[cod]], ix = ix
      )
    } else {
      ccdd_excl <- c(ccdd_excl, sprintf("%s (%s, n=%d)", cod, ETIQUETAS_INEI$CCDD[[cod]], length(ix)))
    }
  }
  n_ccdd_na <- sum(is.na(meta_test$CCDD))
  if (n_ccdd_na > 0L) {
    ccdd_excl <- c(ccdd_excl, sprintf("NA (Empresas anonimizadas, n=%d)", n_ccdd_na))
  }
  cat("   CCDD excluidos de desglose departamental (n<100 o anonimizados):", paste(ccdd_excl, collapse = " | "), "\n")

  # CODIGO
  for (cod in names(ETIQUETAS_INEI$CODIGO)) {
    ix <- which(as.character(meta_test$CODIGO) == cod)
    sub_specs[[length(sub_specs) + 1L]] <- list(
      dim = "CODIGO", cod = cod, lbl = ETIQUETAS_INEI$CODIGO[[cod]], ix = ix
    )
  }

  sub_rows <- list()
  for (sp in sub_specs) {
    ix     <- sp$ix
    n_sub  <- length(ix)
    n_uas_s <- length(unique(meta_test$LLAVE_UA[ix]))
    y_s    <- y_test[ix]
    w_s    <- w_test[ix]

    for (i in seq_len(nrow(catalogo_modelos))) {
      m_info <- catalogo_modelos[i, ]
      id_m   <- m_info$Modelo
      p_s    <- preds_test[[id_m]][ix]
      tau_m  <- umbrales_opt[[id_m]]

      ev_p <- evaluar_modelo_05(y_s, p_s, umbral = tau_m, w = w_s,  calcular_deciles = FALSE)
      ev_u <- evaluar_modelo_05(y_s, p_s, umbral = tau_m, w = NULL, calcular_deciles = FALSE)

      for (par in list(list(et = "Ponderado_FACTOR", ev = ev_p), list(et = "Muestral", ev = ev_u))) {
        mm <- par$ev$metricas
        sub_rows[[length(sub_rows) + 1L]] <- data.frame(
          Modelo            = id_m,
          Familia           = m_info$Familia,
          Escenario         = m_info$Escenario,
          Dimension         = sp$dim,
          Codigo_Subgrupo   = sp$cod,
          Etiqueta_Subgrupo = sp$lbl,
          Evaluacion        = par$et,
          n                 = n_sub,
          n_UAs             = n_uas_s,
          tasa_venta_obs    = mm$Tasa_Venta_Obs,
          AUC_ROC           = mm$AUC_ROC,
          AUC_PR            = mm$AUC_PR,
          MCC               = mm$MCC,
          F1_Score          = mm$F1_Score,
          Brier_Score       = mm$Brier_Score,
          LogLoss           = mm$LogLoss,
          Calib_Intercepto  = mm$Calib_Intercepto,
          Calib_Pendiente   = mm$Calib_Pendiente,
          stringsAsFactors  = FALSE
        )
      }
    }
  }
  df_sub <- do.call(rbind, sub_rows)

  # 5. Exportar tablas CSV y contrato RDS para R/06 y R/07 ---------------------
  cat("5/5 Exportando tablas de resultados Test 2025 y artefacto RDS para R/06 y R/07...\n")

  ruta_eval_csv <- file.path(dir_res_06, "metricas_test2025_6modelos_con_ic95.csv")
  ruta_par_csv  <- file.path(dir_res_06, "comparacion_pareada_bootstrap_test2025.csv")
  ruta_dec_csv  <- file.path(dir_res_06, "curvas_calibracion_deciles_test2025.csv")
  ruta_cm_csv   <- file.path(dir_res_06, "matrices_confusion_test2025_6modelos.csv")
  ruta_sub_csv  <- file.path(dir_res_06, "metricas_subgrupos_test2025.csv")

  write.csv(df_eval,     ruta_eval_csv, row.names = FALSE, fileEncoding = "UTF-8")
  write.csv(df_comp_par, ruta_par_csv,  row.names = FALSE, fileEncoding = "UTF-8")
  write.csv(df_dec,      ruta_dec_csv,  row.names = FALSE, fileEncoding = "UTF-8")
  write.csv(df_cm,       ruta_cm_csv,   row.names = FALSE, fileEncoding = "UTF-8")
  write.csv(df_sub,      ruta_sub_csv,  row.names = FALSE, fileEncoding = "UTF-8")

  saveRDS(
    list(
      predicciones_test         = preds_test,
      umbrales_opt              = umbrales_opt,
      y_test                    = y_test,
      w_test                    = w_test,
      meta_test                 = meta_test,
      verificacion_recarga      = verif_rec,
      estratificacion_bootstrap = est_desc,
      ccdd_excluidos            = ccdd_excl
    ),
    ruta_test_preds,
    compress = "gzip"
  )

  rm(te_obj, preds_test); gc(verbose = FALSE)

  t_tot <- round(as.numeric(difftime(Sys.time(), t0, units = "secs")), 2)
  cat(sprintf("\nEvaluacion ciega Test 2025 completada en %s s.\n", t_tot))
  print(df_eval[df_eval$Evaluacion == "Ponderado_FACTOR",
                c("Modelo", "Umbral_Tau_Opt", "AUC_ROC", "AUC_PR", "MCC", "F1_Score", "Brier_Score", "LogLoss", "Calib_Pendiente", "ECE")],
        row.names = FALSE)

  c(
    test_preds         = ruta_test_preds,
    metricas_ic95      = ruta_eval_csv,
    comp_pareada       = ruta_par_csv,
    calibracion_decil  = ruta_dec_csv,
    matrices_confusion = ruta_cm_csv,
    subgrupos          = ruta_sub_csv
  )
}
