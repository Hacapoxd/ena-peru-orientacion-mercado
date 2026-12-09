# Verificación integral del Paso 9 (Etapa 60: R/60_figuras.R)
# Verifica tar_outdated, MD5 de 9 salidas (1 CSV + 4 PNG + 4 PDF), lintr y suite completa testthat.

suppressPackageStartupMessages({
  library(targets)
  library(lintr)
  library(testthat)
})

cat("=== 1. targets::tar_outdated() ===\n")
out <- targets::tar_outdated()
print(out)
stopifnot(length(out) == 0L)

cat("\n=== 2. Artefactos Etapa 60 (1 CSV + 6 PNG + 6 PDF = 13 archivos IEEE) ===\n")
f_tab <- "results/60_figuras/tablas/60_tabla_subgrupos_test2025.csv"
f_base <- c(
  "60_fig1_serie_temporal",
  "60_fig2_departamentos_regiones",
  "60_fig3_roc_test2025",
  "60_fig4_calibracion_ex_ante",
  "60_fig5_sensibilidad_2023",
  "60_fig6_shap_importancia"
)
f_figs <- as.vector(rbind(
  file.path("results/60_figuras/figuras", paste0(f_base, ".png")),
  file.path("results/60_figuras/figuras", paste0(f_base, ".pdf"))
))
todos <- c(f_tab, f_figs)
stopifnot(all(file.exists(todos)))
info_df <- data.frame(
  archivo = todos,
  bytes = as.numeric(file.info(todos)$size),
  md5 = unname(tools::md5sum(todos)),
  stringsAsFactors = FALSE
)
stopifnot(all(info_df$bytes > 0))
print(info_df, right = FALSE, row.names = FALSE)

cat("\n=== 3. Resumen subgrupos LightGBM Ex-Ante en Test 2025 ===\n")
tsub <- utils::read.csv(f_tab, stringsAsFactors = FALSE)
stopifnot(length(unique(tsub$subgrupo)) == 7L)
sub_v <- tsub[tsub$metrica %in% c("roc_auc", "pr_auc", "log_loss", "f1", "ece_10"),
              c("dimension", "subgrupo", "n_filas", "metrica", "estimado",
                "ic95_inf", "ic95_sup")]
sub_v$estimado <- round(sub_v$estimado, 4)
sub_v$ic95_inf <- round(sub_v$ic95_inf, 4)
sub_v$ic95_sup <- round(sub_v$ic95_sup, 4)
print(sub_v[sub_v$metrica %in% c("roc_auc", "log_loss"), ], row.names = FALSE)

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
cat("\n=== VERIFICACION PASO 9 COMPLETADA OK ===\n")
