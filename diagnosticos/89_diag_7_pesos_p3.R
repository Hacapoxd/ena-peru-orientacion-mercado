# Diagnóstico P3 (Paso 7 — Etapa 40): Comparación de esquemas de pesos al entrenar
# y benchmark de tiempos (2 hilos conservadores) SOLO en Train (2015-2023).
# ANTI-FUGA: nunca lee Valid 2024 ni Test 2025. Evalua SIEMPRE con PESO oficial intacto.

suppressPackageStartupMessages({
  library(DBI)
  library(duckdb)
  library(yaml)
  library(lightgbm)
  library(xgboost)
  library(glmnet)
  library(Matrix)
  library(yardstick)
})

dir.create("diagnosticos/salidas", recursive = TRUE, showWarnings = FALSE)
N_HILOS <- 2L
cat(sprintf("=== Configuracion conservadora: %d hilos ===\n", N_HILOS))

vars_cfg <- yaml::read_yaml("config/variables.yml")
ex_ante_vars <- vapply(
  Filter(function(x) x$bloque == "ex_ante", vars_cfg$predictoras),
  `[[`, character(1L), "nombre"
)
cat_vars <- vapply(
  Filter(function(x) x$bloque == "ex_ante" && x$tipo %in% c("categorica", "binaria"),
         vars_cfg$predictoras),
  `[[`, character(1L), "nombre"
)
num_vars <- setdiff(ex_ante_vars, cat_vars)

# Cargar Train + folds desde DuckDB read-only (3 GB)
con <- DBI::dbConnect(duckdb::duckdb(), dbdir = ":memory:")
on.exit(DBI::dbDisconnect(con, shutdown = TRUE), add = TRUE)
DBI::dbExecute(con, "SET memory_limit = '3GB'; SET threads = 2;")

cols_q <- paste(c("ANIO", "UPM_GRUPO", "PESO", "ORIENTACION_MERCADO", ex_ante_vars), collapse = ", ")
df_tr <- DBI::dbGetQuery(con, sprintf(
  "SELECT %s FROM read_parquet('data/processed/ena_train.parquet')", cols_q
))
folds_roll <- DBI::dbGetQuery(con, "SELECT * FROM read_parquet('data/processed/ena_folds_rolling.parquet')")
folds_s23 <- DBI::dbGetQuery(con, "SELECT * FROM read_parquet('data/processed/ena_folds_sens2023.parquet')")
stopifnot(max(df_tr$ANIO) == 2023L, min(df_tr$PESO) > 0)

# Preparar matriz numerica para LightGBM/XGBoost (codificando CCDD como entero 1..25)
prep_mat <- function(d) {
  m <- matrix(NA_real_, nrow = nrow(d), ncol = length(ex_ante_vars))
  colnames(m) <- ex_ante_vars
  for (v in ex_ante_vars) {
    x <- d[[v]]
    if (is.character(x)) x <- as.integer(x)
    m[, v] <- as.numeric(x)
  }
  m
}

# Esquemas de peso P3 (calculados SOLO sobre el conjunto fit; nunca sobre val)
calcular_pesos_fit <- function(w, anio, esquema) {
  if (esquema == "W4_sin_peso") return(rep(1.0, length(w)))
  if (esquema == "W1_crudo") return(w / mean(w))
  # Normalizado por año: cada año suma igual peso total y media global = 1
  w_out <- numeric(length(w))
  anios_u <- unique(anio)
  for (a in anios_u) {
    idx <- anio == a
    wa <- w[idx]
    if (esquema == "W3_norm_anio_p99") {
      qs <- stats::quantile(wa, probs = c(0.01, 0.99), names = FALSE)
      wa <- pmin(pmax(wa, qs[1L]), qs[2L])
    }
    w_out[idx] <- wa / sum(wa)
  }
  w_out * (length(w_out) / length(anios_u))
}

# Metricas ponderadas EXACTAS usando PESO oficial intacto
eval_metricas_pond <- function(y, p, w) {
  p_clip <- pmin(pmax(p, 1e-15), 1 - 1e-15)
  yf <- factor(ifelse(y == 1L, "mercado", "autoconsumo"), levels = c("mercado", "autoconsumo"))
  cw <- if (requireNamespace("hardhat", quietly = TRUE)) hardhat::importance_weights(w) else w
  roc <- yardstick::roc_auc_vec(yf, p_clip, event_level = "first", case_weights = cw)
  pr <- yardstick::pr_auc_vec(yf, p_clip, event_level = "first", case_weights = cw)
  ll <- -sum(w * (y * log(p_clip) + (1 - y) * log(1 - p_clip))) / sum(w)
  brier <- sum(w * (y - p_clip)^2) / sum(w)
  cal_ratio <- (sum(w * p_clip) / sum(w)) / (sum(w * y) / sum(w))
  c(roc_auc = roc, pr_auc = pr, log_loss = ll, brier = brier, cal_ratio = cal_ratio)
}

correr_lgb <- function(X_fit, y_fit, w_fit, X_es, y_es, w_es, X_val, cat_idx) {
  d_fit <- lightgbm::lgb.Dataset(
    data = X_fit, label = y_fit, weight = w_fit, categorical_feature = cat_idx
  )
  d_es <- lightgbm::lgb.Dataset.create.valid(
    d_fit, data = X_es, label = y_es, weight = w_es
  )
  params <- list(
    objective = "binary", metric = "binary_logloss", learning_rate = 0.05,
    num_leaves = 31L, min_data_in_leaf = 50L, feature_fraction = 0.8,
    bagging_fraction = 0.8, bagging_freq = 1L, num_threads = N_HILOS,
    seed = 42L, verbose = -1L
  )
  mod <- lightgbm::lgb.train(
    params = params, data = d_fit, nrounds = 500L, valids = list(es = d_es),
    early_stopping_rounds = 30L, verbose = -1L
  )
  p_val <- stats::predict(mod, X_val)
  list(pred = p_val, best_iter = mod$best_iter)
}

X_all <- prep_mat(df_tr)
cat_idx <- which(colnames(X_all) %in% cat_vars)
esquemas <- c("W1_crudo", "W2_norm_anio", "W3_norm_anio_p99", "W4_sin_peso")

# 0. Efecto de W3 sobre deff_kish en 2023
w23 <- df_tr$PESO[df_tr$ANIO == 2023L]
w23_p99 <- calcular_pesos_fit(w23, rep(2023L, length(w23)), "W3_norm_anio_p99")
cat(sprintf(
  "deff_kish en 2023: crudo=%.2f vs W3_norm_anio_p99=%.2f (reduccion=%.1f%%)\n",
  1 + (stats::sd(w23) / mean(w23))^2,
  1 + (stats::sd(w23_p99) / mean(w23_p99))^2,
  100 * (1 - (1 + (stats::sd(w23_p99) / mean(w23_p99))^2) / (1 + (stats::sd(w23) / mean(w23))^2))
))

# 1. Experimento A: 4 folds Rolling CV (Ex-Ante, LightGBM)
cat("\n=== 1. Rolling CV (4 folds) — Comparacion de esquemas P3 ===\n")
res_roll <- list()
for (esq in esquemas) {
  for (fl in unique(folds_roll$fold)) {
    fr <- folds_roll[folds_roll$fold == fl, ]
    tmax <- fr$train_max[1L]
    va <- fr$val_anio[1L]
    upm_fit <- fr$UPM_GRUPO[fr$rol == "fit"]
    upm_es <- fr$UPM_GRUPO[fr$rol == "early_stop"]

    i_fit <- df_tr$ANIO <= tmax & df_tr$UPM_GRUPO %in% upm_fit
    i_es <- df_tr$ANIO <= tmax & df_tr$UPM_GRUPO %in% upm_es
    i_val <- df_tr$ANIO == va

    w_fit <- calcular_pesos_fit(df_tr$PESO[i_fit], df_tr$ANIO[i_fit], esq)
    w_es <- calcular_pesos_fit(df_tr$PESO[i_es], df_tr$ANIO[i_es], esq)

    t0 <- proc.time()[["elapsed"]]
    out <- correr_lgb(
      X_all[i_fit, , drop = FALSE], df_tr$ORIENTACION_MERCADO[i_fit], w_fit,
      X_all[i_es, , drop = FALSE], df_tr$ORIENTACION_MERCADO[i_es], w_es,
      X_all[i_val, , drop = FALSE], cat_idx
    )
    dt <- proc.time()[["elapsed"]] - t0
    met <- eval_metricas_pond(df_tr$ORIENTACION_MERCADO[i_val], out$pred, df_tr$PESO[i_val])
    res_roll[[length(res_roll) + 1L]] <- data.frame(
      eval_bloque = "rolling_cv", esquema = esq, fold = fl, best_iter = out$best_iter,
      seg = round(dt, 2), as.list(met), stringsAsFactors = FALSE
    )
  }
  gc(verbose = FALSE)
}
df_roll_res <- do.call(rbind, res_roll)
utils::write.csv(df_roll_res, "diagnosticos/salidas/diag7_p3_rolling_cv.csv", row.names = FALSE)

agg_roll <- stats::aggregate(
  cbind(roc_auc, pr_auc, log_loss, brier, cal_ratio, seg) ~ esquema,
  data = df_roll_res, FUN = mean
)
print(agg_roll, row.names = FALSE)

# 2. Experimento B: 5-fold GroupKFold en 2023 (entrena CON pesos extremos NSEGM!)
cat("\n=== 2. Sensibilidad 2023 (5-fold GroupKFold) — Entrenando CON pesos 2023 ===\n")
idx_23 <- which(df_tr$ANIO == 2023L)
df23 <- df_tr[idx_23, , drop = FALSE]
X23 <- X_all[idx_23, , drop = FALSE]
fmap <- stats::setNames(folds_s23$fold_id, folds_s23$UPM_GRUPO)
fid23 <- unname(fmap[df23$UPM_GRUPO])

res_s23 <- list()
for (esq in esquemas) {
  for (k in 1:5) {
    i_val <- fid23 == k
    upms_tr <- sort(unique(df23$UPM_GRUPO[!i_val]))
    set.seed(42L + k)
    upm_es <- sample(upms_tr, size = round(0.15 * length(upms_tr)))
    i_es <- !i_val & df23$UPM_GRUPO %in% upm_es
    i_fit <- !i_val & !(df23$UPM_GRUPO %in% upm_es)

    w_fit <- calcular_pesos_fit(df23$PESO[i_fit], df23$ANIO[i_fit], esq)
    w_es <- calcular_pesos_fit(df23$PESO[i_es], df23$ANIO[i_es], esq)

    t0 <- proc.time()[["elapsed"]]
    out <- correr_lgb(
      X23[i_fit, , drop = FALSE], df23$ORIENTACION_MERCADO[i_fit], w_fit,
      X23[i_es, , drop = FALSE], df23$ORIENTACION_MERCADO[i_es], w_es,
      X23[i_val, , drop = FALSE], cat_idx
    )
    dt <- proc.time()[["elapsed"]] - t0
    met <- eval_metricas_pond(df23$ORIENTACION_MERCADO[i_val], out$pred, df23$PESO[i_val])
    res_s23[[length(res_s23) + 1L]] <- data.frame(
      eval_bloque = "sens_2023_5fold", esquema = esq, fold = paste0("s23_f", k),
      best_iter = out$best_iter, seg = round(dt, 2), as.list(met), stringsAsFactors = FALSE
    )
  }
  gc(verbose = FALSE)
}
df_s23_res <- do.call(rbind, res_s23)
utils::write.csv(df_s23_res, "diagnosticos/salidas/diag7_p3_sens2023.csv", row.names = FALSE)

agg_s23 <- stats::aggregate(
  cbind(roc_auc, pr_auc, log_loss, brier, cal_ratio, seg) ~ esquema,
  data = df_s23_res, FUN = mean
)
print(agg_s23, row.names = FALSE)

# 3. Benchmark de tiempos en fold_4_2023 (fold mas grande: 681k fit) para 3 familias (2 hilos)
cat("\n=== 3. Benchmark 3 familias en fold_4_2023 (681k fit, 2 hilos, W3_norm_anio_p99) ===\n")
fr4 <- folds_roll[folds_roll$fold == "fold_4_2023", ]
i_f4 <- df_tr$ANIO <= 2022L & df_tr$UPM_GRUPO %in% fr4$UPM_GRUPO[fr4$rol == "fit"]
i_e4 <- df_tr$ANIO <= 2022L & df_tr$UPM_GRUPO %in% fr4$UPM_GRUPO[fr4$rol == "early_stop"]
i_v4 <- df_tr$ANIO == 2023L
wf4 <- calcular_pesos_fit(df_tr$PESO[i_f4], df_tr$ANIO[i_f4], "W3_norm_anio_p99")
we4 <- calcular_pesos_fit(df_tr$PESO[i_e4], df_tr$ANIO[i_e4], "W3_norm_anio_p99")

# 3a. LightGBM (ya medido arriba, tomamos fila)
r_lgb <- df_roll_res[df_roll_res$esquema == "W3_norm_anio_p99" & df_roll_res$fold == "fold_4_2023", ]

# 3b. XGBoost (hist, 2 hilos)
t0 <- proc.time()[["elapsed"]]
df_xgb <- df_tr[, ex_ante_vars, drop = FALSE]
for (v in cat_vars) df_xgb[[v]] <- factor(as.character(df_xgb[[v]]))
d_xf <- xgboost::xgb.DMatrix(
  data = df_xgb[i_f4, , drop = FALSE], label = df_tr$ORIENTACION_MERCADO[i_f4],
  weight = wf4, enable_categorical = TRUE
)
d_xe <- xgboost::xgb.DMatrix(
  data = df_xgb[i_e4, , drop = FALSE], label = df_tr$ORIENTACION_MERCADO[i_e4],
  weight = we4, enable_categorical = TRUE
)
d_xv <- xgboost::xgb.DMatrix(data = df_xgb[i_v4, , drop = FALSE], enable_categorical = TRUE)
mod_xgb <- xgboost::xgb.train(
  params = list(
    objective = "binary:logistic", eval_metric = "logloss", tree_method = "hist",
    eta = 0.05, max_depth = 6L, subsample = 0.8, colsample_bytree = 0.8, nthread = N_HILOS
  ),
  data = d_xf, nrounds = 500L, evals = list(es = d_xe),
  early_stopping_rounds = 30L, verbose = 0L
)
p_xgb <- stats::predict(mod_xgb, d_xv)
dt_xgb <- proc.time()[["elapsed"]] - t0
met_xgb <- eval_metricas_pond(df_tr$ORIENTACION_MERCADO[i_v4], p_xgb, df_tr$PESO[i_v4])
rm(d_xf, d_xe, d_xv, mod_xgb); gc(verbose = FALSE)

# 3c. ElasticNet (glmnet con matriz dispersa + imputacion mediana/nivel NA solo con fit)
t0 <- proc.time()[["elapsed"]]
prep_glm <- function(d_fit, d_val) {
  d_f <- d_fit[, ex_ante_vars, drop = FALSE]
  d_v <- d_val[, ex_ante_vars, drop = FALSE]
  for (v in num_vars) {
    med <- stats::median(d_f[[v]], na.rm = TRUE)
    d_f[[v]][is.na(d_f[[v]])] <- med
    d_v[[v]][is.na(d_v[[v]])] <- med
    if (v %in% c("P104_SUP_ha")) {
      d_f[[v]] <- log1p(d_f[[v]])
      d_v[[v]] <- log1p(d_v[[v]])
    }
  }
  for (v in cat_vars) {
    xf <- ifelse(is.na(d_f[[v]]), "NA_MISS", as.character(d_f[[v]]))
    xv <- ifelse(is.na(d_v[[v]]), "NA_MISS", as.character(d_v[[v]]))
    lvs <- sort(unique(xf))
    xv[!(xv %in% lvs)] <- lvs[1L]
    d_f[[v]] <- factor(xf, levels = lvs)
    d_v[[v]] <- factor(xv, levels = lvs)
  }
  list(
    Xf = Matrix::sparse.model.matrix(~ . - 1, data = d_f),
    Xv = Matrix::sparse.model.matrix(~ . - 1, data = d_v)
  )
}
mats <- prep_glm(df_tr[i_f4, , drop = FALSE], df_tr[i_v4, , drop = FALSE])
mod_glm <- glmnet::glmnet(
  x = mats$Xf, y = df_tr$ORIENTACION_MERCADO[i_f4], family = "binomial",
  weights = wf4, alpha = 0.5, nlambda = 30L
)
p_glm <- as.numeric(stats::predict(mod_glm, newx = mats$Xv, s = min(mod_glm$lambda), type = "response"))
dt_glm <- proc.time()[["elapsed"]] - t0
met_glm <- eval_metricas_pond(df_tr$ORIENTACION_MERCADO[i_v4], p_glm, df_tr$PESO[i_v4])
rm(mats, mod_glm); gc(verbose = FALSE)

bench <- data.frame(
  modelo = c("LightGBM", "XGBoost_hist", "ElasticNet_glmnet"),
  seg_fold4 = round(c(r_lgb$seg, dt_xgb, dt_glm), 2),
  roc_auc = round(c(r_lgb$roc_auc, met_xgb[["roc_auc"]], met_glm[["roc_auc"]]), 4),
  pr_auc = round(c(r_lgb$pr_auc, met_xgb[["pr_auc"]], met_glm[["pr_auc"]]), 4),
  log_loss = round(c(r_lgb$log_loss, met_xgb[["log_loss"]], met_glm[["log_loss"]]), 4),
  brier = round(c(r_lgb$brier, met_xgb[["brier"]], met_glm[["brier"]]), 4),
  cal_ratio = round(c(r_lgb$cal_ratio, met_xgb[["cal_ratio"]], met_glm[["cal_ratio"]]), 4)
)
print(bench, row.names = FALSE)
utils::write.csv(bench, "diagnosticos/salidas/diag7_benchmark_3familias.csv", row.names = FALSE)

cat("\n=== DIAGNOSTICO P3 COMPLETADO OK ===\n")
