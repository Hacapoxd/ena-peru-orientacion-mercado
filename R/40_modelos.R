# Etapa 40 (Paso 7): Primitivas de modelado, preprocesamiento sin fuga, calibración y métricas
# Referencias: docs/DECISIONES_VARIABLES_ENA.md v1.2.5 (§4, §7, §10-P3)
# P3 CERRADO: entrena sin pesos (W4_sin_peso), evalúa SIEMPRE con PESO oficial intacto,
# recalibración Platt ponderada + umbral F1 óptimo ajustados estrictamente en Valid 2024.

obtener_vars_escenario <- function(escenario, cfg = NULL, raiz = here::here()) {
  checkmate::assert_choice(escenario, c("ex_ante", "completo"))
  if (is.null(cfg)) cfg <- leer_config(raiz = raiz)
  vcfg <- yaml::read_yaml(ruta_proyecto(cfg$rutas$variables_yml, raiz = raiz))
  bloques_ok <- if (escenario == "ex_ante") "ex_ante" else c("ex_ante", "completo")
  lista <- Filter(function(x) x$bloque %in% bloques_ok, vcfg$predictoras)
  vars <- vapply(lista, `[[`, character(1L), "nombre")
  tipos <- vapply(lista, `[[`, character(1L), "tipo")
  list(
    escenario = escenario,
    vars = vars,
    cat_vars = vars[tipos %in% c("categorica", "binaria")],
    num_vars = vars[tipos %in% c("numerica", "entera")],
    log_vars = intersect(c("P104_SUP_ha", "P217_SUP_ha", "PRODUCCION_KG", "P1001A_TOTAL"), vars)
  )
}

# Métricas ponderadas exactas sobre vector ya ordenado por prob descendente (para bootstrap rápido)
interno_metricas_desde_orden <- function(y_ord, p_ord, w_ord, umbral = 0.5) {
  w_sum <- sum(w_ord)
  if (w_sum <= 0) stop("Suma de pesos no positiva en evaluación.", call. = FALSE)
  wy <- w_ord * y_ord
  wn <- w_ord * (1 - y_ord)
  tot_p <- sum(wy)
  tot_n <- sum(wn)

  # Agrupa empates exactos de probabilidad para coincidir con regla trapezoidal exacta
  cambio <- c(which(p_ord[-1L] != p_ord[-length(p_ord)]), length(p_ord))
  tp <- cumsum(wy)[cambio]
  fp <- cumsum(wn)[cambio]
  tpr <- c(0, tp / tot_p)
  fpr <- c(0, fp / tot_n)
  roc_auc <- sum(diff(fpr) * (tpr[-1L] + tpr[-length(tpr)]) / 2)

  prec <- tp / pmax(tp + fp, 1e-15)
  rec <- tp / tot_p
  prec_ant <- c(prec[1L], prec[-length(prec)])
  pr_auc <- sum(diff(c(0, rec)) * (prec_ant + prec) / 2)

  p_c <- pmin(pmax(p_ord, 1e-15), 1 - 1e-15)
  log_loss <- -sum(w_ord * (y_ord * log(p_c) + (1 - y_ord) * log(1 - p_c))) / w_sum
  brier <- sum(w_ord * (y_ord - p_c)^2) / w_sum
  cal_ratio <- (sum(w_ord * p_c) / w_sum) / (tot_p / w_sum)

  pred_pos <- p_ord >= umbral
  tp_u <- sum(wy[pred_pos])
  fp_u <- sum(wn[pred_pos])
  fn_u <- tot_p - tp_u
  tn_u <- tot_n - fp_u
  sens <- tp_u / max(tot_p, 1e-15)
  esp <- tn_u / max(tot_n, 1e-15)
  f1 <- (2 * tp_u) / max(2 * tp_u + fp_u + fn_u, 1e-15)

  # ECE ponderado en 10 deciles de probabilidad (equi-peso)
  cw <- cumsum(w_ord) / w_sum
  dec <- pmin(10L, as.integer(floor(cw * 10L)) + 1L)
  w_dec <- rowsum(w_ord, dec, reorder = FALSE)[, 1L]
  p_dec <- rowsum(w_ord * p_c, dec, reorder = FALSE)[, 1L] / pmax(w_dec, 1e-15)
  y_dec <- rowsum(wy, dec, reorder = FALSE)[, 1L] / pmax(w_dec, 1e-15)
  ece_10 <- sum((w_dec / w_sum) * abs(p_dec - y_dec))

  c(roc_auc = roc_auc, pr_auc = pr_auc, log_loss = log_loss, brier = brier,
    f1 = f1, sensibilidad = sens, especificidad = esp, cal_ratio = cal_ratio, ece_10 = ece_10)
}

calcular_metricas_ponderadas <- function(y, prob, peso, umbral = 0.5) {
  checkmate::assert_integerish(y, lower = 0L, upper = 1L, any.missing = FALSE)
  checkmate::assert_numeric(prob, len = length(y), any.missing = FALSE)
  checkmate::assert_numeric(peso, len = length(y), lower = 0, any.missing = FALSE)
  ord <- order(prob, decreasing = TRUE)
  interno_metricas_desde_orden(as.numeric(y[ord]), as.numeric(prob[ord]),
                               as.numeric(peso[ord]), umbral = umbral)
}

# Preprocesamiento sin fuga para ElasticNet (ajustado SOLO sobre fit)
ajustar_preproc_glm <- function(df_fit, vars_info) {
  meds <- stats::setNames(numeric(length(vars_info$num_vars)), vars_info$num_vars)
  vars_con_na_ind <- character(0)
  for (v in vars_info$num_vars) {
    x <- as.numeric(df_fit[[v]])
    if (anyNA(x)) vars_con_na_ind <- c(vars_con_na_ind, v)
    meds[[v]] <- stats::median(x, na.rm = TRUE)
  }
  lvs_cat <- lapply(stats::setNames(vars_info$cat_vars, vars_info$cat_vars), function(v) {
    xc <- ifelse(is.na(df_fit[[v]]), "NA_MISS", as.character(df_fit[[v]]))
    tab <- sort(table(xc), decreasing = TRUE)
    list(niveles = sort(names(tab)), moda = names(tab)[1L])
  })
  prep <- list(
    vars_info = vars_info, medianas = meds, vars_na_ind = vars_con_na_ind, lvs_cat = lvs_cat
  )
  x_fit <- aplicar_preproc_glm(prep, df_fit, ajustar_cols = TRUE)
  prep$cols_matriz <- colnames(x_fit)
  list(prep = prep, x = x_fit)
}

aplicar_preproc_glm <- function(prep, df_nuevo, ajustar_cols = FALSE) {
  vi <- prep$vars_info
  d <- df_nuevo[, vi$vars, drop = FALSE]
  for (v in vi$num_vars) {
    x <- as.numeric(d[[v]])
    if (v %in% prep$vars_na_ind) d[[paste0(v, "_es_na")]] <- as.numeric(is.na(x))
    x[is.na(x)] <- prep$medianas[[v]]
    if (v %in% vi$log_vars) x <- log1p(pmax(x, 0))
    d[[v]] <- x
  }
  cols_drop <- character(0)
  for (v in vi$cat_vars) {
    info <- prep$lvs_cat[[v]]
    if (length(info$niveles) < 2L) {
      cols_drop <- c(cols_drop, v)
      next
    }
    xc <- ifelse(is.na(d[[v]]), "NA_MISS", as.character(d[[v]]))
    xc[!(xc %in% info$niveles)] <- info$moda
    d[[v]] <- factor(xc, levels = info$niveles)
  }
  if (length(cols_drop) > 0L) d <- d[, setdiff(names(d), cols_drop), drop = FALSE]
  mm <- Matrix::sparse.model.matrix(~ . - 1, data = d)
  if (!ajustar_cols && !is.null(prep$cols_matriz)) {
    falt <- setdiff(prep$cols_matriz, colnames(mm))
    if (length(falt) > 0L) {
      ceros <- Matrix::Matrix(0, nrow = nrow(mm), ncol = length(falt), sparse = TRUE,
                              dimnames = list(NULL, falt))
      mm <- cbind(mm, ceros)
    }
    mm <- mm[, prep$cols_matriz, drop = FALSE]
  }
  mm
}

# Preparación alineada para LightGBM y XGBoost (niveles categóricos aprendidos SOLO en fit)
extraer_niveles_cat <- function(df_fit, vars_info) {
  lapply(stats::setNames(vars_info$cat_vars, vars_info$cat_vars), function(v) {
    sort(unique(as.character(stats::na.omit(df_fit[[v]]))))
  })
}

preparar_matriz_lgb <- function(df, vars_info, niveles_cat) {
  m <- matrix(NA_real_, nrow = nrow(df), ncol = length(vars_info$vars))
  colnames(m) <- vars_info$vars
  for (v in vars_info$vars) {
    if (v %in% vars_info$cat_vars) {
      m[, v] <- as.numeric(match(as.character(df[[v]]), niveles_cat[[v]]))
    } else {
      m[, v] <- as.numeric(df[[v]])
    }
  }
  m
}

preparar_df_xgb <- function(df, vars_info, niveles_cat) {
  d <- as.data.frame(df[, vars_info$vars, drop = FALSE])
  for (v in vars_info$vars) {
    if (v %in% vars_info$cat_vars) {
      d[[v]] <- factor(as.character(d[[v]]), levels = niveles_cat[[v]])
    } else {
      d[[v]] <- as.numeric(d[[v]])
    }
  }
  d
}

# Entrenador unificado sin pesos (DEC v1.2.5 P3) para LightGBM, XGBoost y ElasticNet
entrenar_y_predecir_modelo <- function(modelo,
                                       df_fit,
                                       df_es,
                                       df_eval,
                                       vars_info,
                                       hiper,
                                       n_hilos = 6L,
                                       semilla = 42L) {
  checkmate::assert_choice(modelo, c("lightgbm", "xgboost", "elasticnet"))
  y_fit <- as.integer(df_fit$ORIENTACION_MERCADO)
  y_es <- as.integer(df_es$ORIENTACION_MERCADO)
  niveles_cat <- extraer_niveles_cat(df_fit, vars_info)

  if (modelo == "lightgbm") {
    x_fit <- preparar_matriz_lgb(df_fit, vars_info, niveles_cat)
    x_es <- preparar_matriz_lgb(df_es, vars_info, niveles_cat)
    x_ev <- preparar_matriz_lgb(df_eval, vars_info, niveles_cat)
    cat_idx <- which(vars_info$vars %in% vars_info$cat_vars)
    d_fit <- lightgbm::lgb.Dataset(x_fit, label = y_fit, categorical_feature = cat_idx)
    d_es <- lightgbm::lgb.Dataset.create.valid(d_fit, data = x_es, label = y_es)
    params <- list(
      objective = "binary", metric = "binary_logloss",
      learning_rate = hiper$learning_rate, num_leaves = as.integer(hiper$num_leaves),
      min_data_in_leaf = as.integer(hiper$min_data_in_leaf),
      feature_fraction = hiper$feature_fraction, bagging_fraction = 0.8, bagging_freq = 1L,
      lambda_l2 = hiper$lambda_l2, num_threads = as.integer(n_hilos),
      seed = as.integer(semilla), verbose = -1L
    )
    mod <- lightgbm::lgb.train(
      params = params, data = d_fit, nrounds = as.integer(hiper$nrounds),
      valids = list(es = d_es), early_stopping_rounds = as.integer(hiper$early_stopping_rounds),
      verbose = -1L
    )
    return(list(
      modelo_obj = mod, pred_eval = as.numeric(stats::predict(mod, x_ev)),
      pred_es = as.numeric(stats::predict(mod, x_es)), best_iter = as.integer(mod$best_iter),
      niveles_cat = niveles_cat, prep_glm = NULL
    ))
  }

  if (modelo == "xgboost") {
    d_xf <- xgboost::xgb.DMatrix(preparar_df_xgb(df_fit, vars_info, niveles_cat), label = y_fit)
    d_xe <- xgboost::xgb.DMatrix(preparar_df_xgb(df_es, vars_info, niveles_cat), label = y_es)
    d_xv <- xgboost::xgb.DMatrix(preparar_df_xgb(df_eval, vars_info, niveles_cat))
    params <- list(
      objective = "binary:logistic", eval_metric = "logloss", tree_method = "hist",
      eta = hiper$eta, max_depth = as.integer(hiper$max_depth),
      min_child_weight = hiper$min_child_weight, colsample_bytree = hiper$colsample_bytree,
      subsample = 0.8, reg_lambda = hiper$reg_lambda, nthread = as.integer(n_hilos),
      seed = as.integer(semilla)
    )
    mod <- xgboost::xgb.train(
      params = params, data = d_xf, nrounds = as.integer(hiper$nrounds),
      evals = list(es = d_xe), early_stopping_rounds = as.integer(hiper$early_stopping_rounds),
      verbose = 0L
    )
    bi <- suppressWarnings(as.integer(xgboost::xgb.attr(mod, "best_iteration")))
    if (length(bi) == 0L || is.na(bi)) bi <- as.integer(hiper$nrounds)
    return(list(
      modelo_obj = mod, pred_eval = as.numeric(stats::predict(mod, d_xv)),
      pred_es = as.numeric(stats::predict(mod, d_xe)), best_iter = bi,
      niveles_cat = niveles_cat, prep_glm = NULL
    ))
  }

  # ElasticNet (glmnet): elige mejor lambda sobre early_stop por log-loss
  aj <- ajustar_preproc_glm(df_fit, vars_info)
  x_es <- aplicar_preproc_glm(aj$prep, df_es)
  x_ev <- aplicar_preproc_glm(aj$prep, df_eval)
  mod <- glmnet::glmnet(
    x = aj$x, y = y_fit, family = "binomial", alpha = hiper$alpha, nlambda = 30L
  )
  p_mat_es <- stats::predict(mod, newx = x_es, type = "response")
  lls <- apply(p_mat_es, 2L, function(p) {
    pc <- pmin(pmax(p, 1e-15), 1 - 1e-15)
    -mean(y_es * log(pc) + (1 - y_es) * log(1 - pc))
  })
  idx_best <- which.min(lls)
  lam_best <- mod$lambda[idx_best]
  list(
    modelo_obj = mod,
    pred_eval = as.numeric(stats::predict(mod, newx = x_ev, s = lam_best, type = "response")),
    pred_es = as.numeric(p_mat_es[, idx_best]),
    best_iter = as.integer(idx_best), lambda_opt = lam_best,
    niveles_cat = niveles_cat, prep_glm = aj$prep
  )
}

# Recalibración Platt ponderada + umbral F1 óptimo ajustados SOLO en Valid 2024 (DEC §10-P3)
ajustar_calibracion_y_umbral <- function(y_val, prob_val, peso_val) {
  pc <- pmin(pmax(as.numeric(prob_val), 1e-6), 1 - 1e-6)
  d_cal <- data.frame(y = as.numeric(y_val), lp = stats::qlogis(pc))
  w_norm <- as.numeric(peso_val) / mean(as.numeric(peso_val))
  fit_platt <- suppressWarnings(
    stats::glm(y ~ lp, data = d_cal, family = stats::quasibinomial(), weights = w_norm)
  )
  coefs <- stats::coef(fit_platt)
  if (length(coefs) < 2L || anyNA(coefs) || stats::sd(d_cal$lp) < 1e-8) {
    tasa_w <- pmin(pmax(sum(w_norm * d_cal$y) / sum(w_norm), 1e-6), 1 - 1e-6)
    coefs <- c("(Intercept)" = stats::qlogis(tasa_w), lp = 0)
    p_cal <- rep(tasa_w, nrow(d_cal))
  } else {
    p_cal <- as.numeric(stats::predict(fit_platt, newdata = d_cal, type = "response"))
  }

  umbrales <- seq(0.15, 0.85, by = 0.01)
  f1s <- vapply(umbrales, function(u) {
    calcular_metricas_ponderadas(y_val, p_cal, peso_val, umbral = u)[["f1"]]
  }, numeric(1L))
  u_opt <- umbrales[which.max(f1s)]
  list(
    coefs_platt = coefs,
    umbral_f1 = u_opt,
    f1_valid = max(f1s)
  )
}

aplicar_calibracion <- function(cal_obj, prob_nuevo) {
  pc <- pmin(pmax(as.numeric(prob_nuevo), 1e-6), 1 - 1e-6)
  eta <- cal_obj$coefs_platt[[1L]] + cal_obj$coefs_platt[[2L]] * stats::qlogis(pc)
  stats::plogis(eta)
}
