# Verificación integral del Paso 8 (Etapa 50-51: R/50_shap.R y R/51_shap_figuras.R)
# Verifica tar_outdated, aditividad TreeSHAP, MD5 de 13 salidas, lintr y suite completa testthat.

suppressPackageStartupMessages({
  library(targets)
  library(lintr)
  library(testthat)
})

cat("=== 1. targets::tar_outdated() ===\n")
out <- targets::tar_outdated()
print(out)
stopifnot(length(out) == 0L)

cat("\n=== 2. Artefactos Etapa 50-51 (4 CSV + 1 RDS + 4 PNG + 4 PDF = 13 archivos) ===\n")
tabs <- c(
  "results/50_shap/tablas/50_tabla_shap_global_ex_ante.csv",
  "results/50_shap/tablas/50_tabla_shap_global_completo.csv",
  "results/50_shap/tablas/50_tabla_shap_por_region_ex_ante.csv",
  "results/50_shap/tablas/50_tabla_shap_casos_locales.csv",
  "results/50_shap/50_shap_objeto_ex_ante.rds"
)
f_base <- c(
  "50_fig1_shap_importancia_ex_ante",
  "50_fig2_shap_beeswarm_ex_ante",
  "50_fig3_shap_dependencia_top4",
  "50_fig4_shap_waterfall_casos"
)
figs <- as.vector(rbind(
  file.path("results/50_shap/figuras", paste0(f_base, ".png")),
  file.path("results/50_shap/figuras", paste0(f_base, ".pdf"))
))
todos <- c(tabs, figs)
stopifnot(all(file.exists(todos)))
info_df <- data.frame(
  archivo = todos,
  bytes = as.numeric(file.info(todos)$size),
  md5 = unname(tools::md5sum(todos)),
  stringsAsFactors = FALSE
)
stopifnot(all(info_df$bytes > 0))
print(info_df, right = FALSE, row.names = FALSE)

cat("\n=== 3. Validacion numerica y Top 5 por Region (Costa, Sierra, Selva) ===\n")
t_ea <- utils::read.csv(tabs[1], stringsAsFactors = FALSE)
t_co <- utils::read.csv(tabs[2], stringsAsFactors = FALSE)
t_rg <- utils::read.csv(tabs[3], stringsAsFactors = FALSE)
obj <- readRDS(tabs[5])

stopifnot(nrow(t_ea) == 24L, nrow(t_co) == 28L, nrow(t_rg) == 72L)
stopifnot(abs(sum(t_ea$pct_importancia_pond) - 100) < 1e-6)
stopifnot(abs(sum(t_co$pct_importancia_pond) - 100) < 1e-6)
stopifnot(obj$max_err_ea < 1e-10, obj$max_err_co < 1e-10)
cat(sprintf("Error aditivo max TreeSHAP: Ex-Ante=%.3e | Completo=%.3e\n",
            obj$max_err_ea, obj$max_err_co))

for (rn in c("Costa", "Sierra", "Selva")) {
  cat(sprintf("\n--- Top 5 SHAP Ex-Ante en %s ---\n", rn))
  sub_r <- t_rg[t_rg$region_nombre == rn & t_rg$ranking_region <= 5L,
                c("ranking_region", "variable", "etiqueta", "shap_abs_pond",
                  "pct_importancia_pond")]
  sub_r$shap_abs_pond <- round(sub_r$shap_abs_pond, 4)
  sub_r$pct_importancia_pond <- round(sub_r$pct_importancia_pond, 2)
  print(sub_r, row.names = FALSE)
}

cat("\n=== 4. lintr completo ===\n")
l_r <- lintr::lint_dir("R")
l_t <- lintr::lint_dir("tests")
l_tgt <- lintr::lint("_targets.R")
cat(sprintf("lintr: R=%d | tests=%d | _targets.R=%d\n", length(l_r), length(l_t), length(l_tgt)))
stopifnot(length(l_r) == 0L, length(l_t) == 0L, length(l_tgt) == 0L)

cat("\n=== 5. Suite completa testthat ===\n")
res_all <- as.data.frame(testthat::test_dir("tests/testthat", reporter = "summary"))
n_blocks <- nrow(res_all)
n_pass <- sum(res_all$passed)
n_fail <- sum(res_all$failed)
n_err <- sum(res_all$error)
n_skip <- sum(res_all$skipped)
cat(sprintf("\nRESUMEN TESTTHAT: bloques=%d | passed=%d | failed=%d | error=%d | skipped=%d\n",
            n_blocks, n_pass, n_fail, n_err, n_skip))
stopifnot(n_fail == 0L, n_err == 0L)
cat("\n=== VERIFICACION PASO 8 COMPLETADA OK ===\n")
