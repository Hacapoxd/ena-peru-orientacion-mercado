# Verificación integral del Paso 6 (R/30_eda.R, R/31_eda_figuras.R, R/utils_viz.R)
# 100% R, anti-fuga (solo verifica salidas de Train <= 2023), MD5, lintr y suite completa testthat.

suppressPackageStartupMessages({
  library(targets)
  library(lintr)
  library(testthat)
})

cat("=== 1. targets::tar_outdated() ===\n")
out <- targets::tar_outdated()
print(out)
stopifnot(length(out) == 0L)

cat("\n=== 2. Artefactos Paso 6 (6 CSV + 5 PNG + 5 PDF = 16 archivos) ===\n")
tablas <- c(
  "results/30_eda/tablas/30_tabla1_perfil_ponderado.csv",
  "results/30_eda/tablas/30_tabla2_serie_temporal.csv",
  "results/30_eda/tablas/30_tabla3_geografia.csv",
  "results/30_eda/tablas/30_tabla4_top15_cultivos.csv",
  "results/30_eda/tablas/30_tabla5_faltantes.csv",
  "results/30_eda/tablas/30_tabla6_spearman_numericas.csv"
)
figs_base <- c(
  "30_fig1_serie_temporal",
  "30_fig2_geografia_departamentos",
  "30_fig3_top15_cultivos",
  "30_fig4_numericas_log1p",
  "30_fig5_diagnostico_calidad"
)
figuras <- as.vector(rbind(
  file.path("results/30_eda/figuras", paste0(figs_base, ".png")),
  file.path("results/30_eda/figuras", paste0(figs_base, ".pdf"))
))
todos <- c(tablas, figuras)
stopifnot(all(file.exists(todos)))
info_df <- data.frame(
  archivo = todos,
  bytes = as.numeric(file.info(todos)$size),
  md5 = unname(tools::md5sum(todos)),
  stringsAsFactors = FALSE
)
stopifnot(all(info_df$bytes > 0))
print(info_df, right = FALSE, row.names = FALSE)

cat("\n=== 3. Validacion de contenido de tablas EDA ===\n")
t1 <- utils::read.csv(tablas[1], stringsAsFactors = FALSE)
t2 <- utils::read.csv(tablas[2], stringsAsFactors = FALSE)
t3 <- utils::read.csv(tablas[3], stringsAsFactors = FALSE)
t4 <- utils::read.csv(tablas[4], stringsAsFactors = FALSE)
t5 <- utils::read.csv(tablas[5], stringsAsFactors = FALSE)
t6 <- utils::read.csv(tablas[6], stringsAsFactors = FALSE)

cat(sprintf("Tabla 1: %d filas, %d variables unicas (esperado 28)\n",
            nrow(t1), length(unique(t1$variable))))
stopifnot(length(unique(t1$variable)) == 28L)
stopifnot(all(t2$ANIO <= 2023L), nrow(t2) == 8L)
stopifnot(sum(t3$nivel_geo == "REGION") == 3L, sum(t3$nivel_geo == "CCDD") == 25L)
stopifnot(nrow(t4) == 15L, nrow(t5) == 28L, nrow(t6) == 7L)

cat("\n--- Tabla 2: Serie temporal ponderada y efecto de diseno Kish ---\n")
print(t2[, c("ANIO", "MARCO", "n_filas", "n_upms", "prevalencia_pond", "se", "deff_kish")],
      row.names = FALSE)

cat("\n--- Tabla 3 (Regiones) ---\n")
print(t3[t3$nivel_geo == "REGION",
         c("nombre", "n_filas", "prevalencia_pond", "se", "ic95_inf", "ic95_sup")],
      row.names = FALSE)

cat("\n--- Tabla 1 (Resumen de las 7 variables numericas/enteras) ---\n")
t1_num <- t1[t1$tipo %in% c("numerica", "entera"),
             c("variable", "est_global", "p50_global", "p50_mercado", "p50_autoconsumo",
               "p_valor_diseno")]
print(t1_num, row.names = FALSE)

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
cat("\n=== VERIFICACION PASO 6 COMPLETADA OK ===\n")
