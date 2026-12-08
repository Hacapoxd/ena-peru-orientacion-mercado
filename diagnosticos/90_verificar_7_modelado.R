# Verificación integral del Paso 7 (Etapa 40: R/40_modelos..R/43_sensibilidad)
# Verifica tar_outdated, tablas consolidadas Test 2025 y sensibilidad 2023, recarga de modelos
# nativos (.txt/.ubj/.rds), MD5, lintr y suite completa testthat.

suppressPackageStartupMessages({
  library(targets)
  library(lightgbm)
  library(xgboost)
  library(lintr)
  library(testthat)
})

cat("=== 1. targets::tar_outdated() ===\n")
out <- targets::tar_outdated()
print(out)
stopifnot(length(out) == 0L)

cat("\n=== 2. Tablas consolidadas (tamano y MD5) ===\n")
tablas_cons <- c(
  "results/42_evaluacion/tablas/42_tabla_metricas_test2025.csv",
  "results/42_evaluacion/tablas/42_tabla_comparaciones_pareadas.csv",
  "results/42_evaluacion/tablas/42_tabla_calibracion_deciles.csv",
  "results/43_sensibilidad/tablas/43_tabla_sensibilidad_2023.csv",
  "results/43_sensibilidad/tablas/43_tabla_delta_sens_vs_principal.csv"
)
stopifnot(all(file.exists(tablas_cons)))
info_t <- data.frame(
  archivo = tablas_cons,
  bytes = as.numeric(file.info(tablas_cons)$size),
  md5 = unname(tools::md5sum(tablas_cons)),
  stringsAsFactors = FALSE
)
print(info_t, right = FALSE, row.names = FALSE)

cat("\n=== 3. Tabla principal Test 2025 (ROC-AUC, PR-AUC, Log-Loss, Brier, F1, ECE) ===\n")
t_met <- utils::read.csv(tablas_cons[1], stringsAsFactors = FALSE)
m_clave <- c("roc_auc", "pr_auc", "log_loss", "brier", "f1", "cal_ratio", "ece_10")
t_sub <- t_met[t_met$metrica %in% m_clave, ]
for (esc in c("ex_ante", "completo")) {
  cat(sprintf("\n--- Escenario: %s ---\n", esc))
  d <- t_sub[t_sub$escenario == esc,
             c("modelo", "config_id", "metrica", "estimado", "ic95_inf", "ic95_sup",
               "est_test_crudo", "est_valid_cal", "umbral_f1")]
  d$estimado <- round(d$estimado, 4)
  d$ic95_inf <- round(d$ic95_inf, 4)
  d$ic95_sup <- round(d$ic95_sup, 4)
  d$est_test_crudo <- round(d$est_test_crudo, 4)
  d$est_valid_cal <- round(d$est_valid_cal, 4)
  print(d[order(d$metrica, d$modelo), ], row.names = FALSE)
}

cat("\n=== 4. Comparaciones pareadas (bootstrap UPM B=1,000, ROC-AUC y Log-Loss) ===\n")
t_cmp <- utils::read.csv(tablas_cons[2], stringsAsFactors = FALSE)
t_cmp_sub <- t_cmp[t_cmp$metrica %in% c("roc_auc", "log_loss", "brier"), ]
t_cmp_sub$delta_media <- round(t_cmp_sub$delta_media, 4)
t_cmp_sub$ic95_inf <- round(t_cmp_sub$ic95_inf, 4)
t_cmp_sub$ic95_sup <- round(t_cmp_sub$ic95_sup, 4)
print(t_cmp_sub, row.names = FALSE)

cat("\n=== 5. Sensibilidad 2023 vs Principal (ROC-AUC y Log-Loss pareados en Test 2025) ===\n")
t_del <- utils::read.csv(tablas_cons[5], stringsAsFactors = FALSE)
t_del_sub <- t_del[t_del$metrica %in% c("roc_auc", "log_loss", "ece_10"), ]
t_del_sub$est_principal <- round(t_del_sub$est_principal, 4)
t_del_sub$est_sens2023 <- round(t_del_sub$est_sens2023, 4)
t_del_sub$delta_sens_menos_princ <- round(t_del_sub$delta_sens_menos_princ, 4)
t_del_sub$ic95_inf <- round(t_del_sub$ic95_inf, 4)
t_del_sub$ic95_sup <- round(t_del_sub$ic95_sup, 4)
print(t_del_sub, row.names = FALSE)

cat("\n=== 6. Verificacion de recarga de boosters nativos para Etapa 50 (SHAP) ===\n")
m_lgb_ea <- lightgbm::lgb.load("models/42_ex_ante_lightgbm_modelo.txt")
m_xgb_ea <- xgboost::xgb.load("models/42_ex_ante_xgboost_modelo.ubj")
m_lgb_co <- lightgbm::lgb.load("models/42_completo_lightgbm_modelo.txt")
m_xgb_co <- xgboost::xgb.load("models/42_completo_xgboost_modelo.ubj")
stopifnot(inherits(m_lgb_ea, "lgb.Booster"), inherits(m_xgb_ea, "xgb.Booster"),
          inherits(m_lgb_co, "lgb.Booster"), inherits(m_xgb_co, "xgb.Booster"))
cat("Recarga nativa LightGBM (.txt) y XGBoost (.ubj) OK para Ex-Ante y Completo.\n")

cat("\n=== 7. lintr completo ===\n")
l_r <- lintr::lint_dir("R")
l_t <- lintr::lint_dir("tests")
l_tgt <- lintr::lint("_targets.R")
cat(sprintf("lintr: R=%d | tests=%d | _targets.R=%d\n", length(l_r), length(l_t), length(l_tgt)))
stopifnot(length(l_r) == 0L, length(l_t) == 0L, length(l_tgt) == 0L)

cat("\n=== 8. Suite completa testthat ===\n")
res_all <- as.data.frame(testthat::test_dir("tests/testthat", reporter = "summary"))
n_blocks <- nrow(res_all)
n_pass <- sum(res_all$passed)
n_fail <- sum(res_all$failed)
n_err <- sum(res_all$error)
n_skip <- sum(res_all$skipped)
cat(sprintf("\nRESUMEN TESTTHAT: bloques=%d | passed=%d | failed=%d | error=%d | skipped=%d\n",
            n_blocks, n_pass, n_fail, n_err, n_skip))
stopifnot(n_fail == 0L, n_err == 0L)
cat("\n=== VERIFICACION PASO 7 COMPLETADA OK ===\n")
