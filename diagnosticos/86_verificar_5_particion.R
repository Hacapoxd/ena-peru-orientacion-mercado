# Verificación integral del Paso 5 (R/20_particion.R): parquets reales, folds CV, lintr y testthat
# 100% R, DuckDB en modo solo lectura (3 GB), anti-fuga (cero estadísticos de Y/X en 2024-2025)

suppressPackageStartupMessages({
  library(DBI)
  library(duckdb)
  library(targets)
  library(lintr)
  library(testthat)
})

cat("=== 1. targets::tar_outdated() ===\n")
out <- targets::tar_outdated()
print(out)
stopifnot(length(out) == 0L)

cat("\n=== 2. Artefactos (tamano en bytes y MD5) ===\n")
artefactos <- c(
  "data/processed/ena_train.parquet",
  "data/processed/ena_valid.parquet",
  "data/processed/ena_test.parquet",
  "data/processed/ena_train_sens2023.parquet",
  "data/processed/ena_folds_rolling.parquet",
  "data/processed/ena_folds_sens2023.parquet",
  "results/20_particion/tablas/resumen_particion.csv",
  "results/20_particion/tablas/resumen_folds_rolling.csv",
  "results/20_particion/tablas/resumen_folds_sens2023.csv"
)
stopifnot(all(file.exists(artefactos)))
info_df <- data.frame(
  archivo = artefactos,
  bytes = as.numeric(file.info(artefactos)$size),
  md5 = unname(tools::md5sum(artefactos)),
  stringsAsFactors = FALSE
)
print(info_df, right = FALSE, row.names = FALSE)

cat("\n=== 3. Invariantes sobre datos reales (DuckDB read-only 3GB) ===\n")
con <- DBI::dbConnect(duckdb::duckdb(), dbdir = ":memory:")
on.exit(DBI::dbDisconnect(con, shutdown = TRUE), add = TRUE)
DBI::dbExecute(con, "SET memory_limit = '3GB'; SET threads = 4;")

vistas <- c(
  v_src = "data/processed/ena_dataset_modelo_deflactado.parquet",
  v_tr = "data/processed/ena_train.parquet",
  v_va = "data/processed/ena_valid.parquet",
  v_te = "data/processed/ena_test.parquet",
  v_sn = "data/processed/ena_train_sens2023.parquet",
  v_fr = "data/processed/ena_folds_rolling.parquet",
  v_fs = "data/processed/ena_folds_sens2023.parquet"
)
for (nm in names(vistas)) {
  DBI::dbExecute(con, sprintf(
    "CREATE TEMP VIEW %s AS SELECT * FROM read_parquet('%s')", nm, vistas[[nm]]
  ))
}

cols_src <- DBI::dbListFields(con, "v_src")
cols_tr <- DBI::dbListFields(con, "v_tr")
cols_va <- DBI::dbListFields(con, "v_va")
cols_te <- DBI::dbListFields(con, "v_te")
cols_sn <- DBI::dbListFields(con, "v_sn")
cat(sprintf("Columnas: src=%d, train=%d, valid=%d, test=%d, sens2023=%d\n",
            length(cols_src), length(cols_tr), length(cols_va), length(cols_te), length(cols_sn)))
stopifnot(identical(cols_tr, c(cols_src, "MARCO", "UPM_GRUPO")))
stopifnot(identical(cols_tr, cols_va), identical(cols_tr, cols_te), identical(cols_tr, cols_sn))

cnt <- DBI::dbGetQuery(con, paste(
  "SELECT",
  "(SELECT COUNT(*) FROM v_src) AS n_src,",
  "(SELECT COUNT(*) FROM v_tr) AS n_tr,",
  "(SELECT COUNT(*) FROM v_va) AS n_va,",
  "(SELECT COUNT(*) FROM v_te) AS n_te,",
  "(SELECT COUNT(*) FROM v_sn) AS n_sn"
))
print(cnt, row.names = FALSE)
stopifnot(cnt$n_tr + cnt$n_va + cnt$n_te == cnt$n_src)
stopifnot(cnt$n_src == 1218953L, cnt$n_tr == 908182L, cnt$n_va == 158988L,
          cnt$n_te == 151783L, cnt$n_sn == 111788L)

# Solapamientos ID_FILA_CULTIVO y UPM_GRUPO
ov <- DBI::dbGetQuery(con, paste(
  "SELECT",
  "(SELECT COUNT(*) FROM (SELECT ID_FILA_CULTIVO FROM v_tr INTERSECT SELECT ID_FILA_CULTIVO FROM v_va)) AS id_tr_va,",
  "(SELECT COUNT(*) FROM (SELECT ID_FILA_CULTIVO FROM v_tr INTERSECT SELECT ID_FILA_CULTIVO FROM v_te)) AS id_tr_te,",
  "(SELECT COUNT(*) FROM (SELECT ID_FILA_CULTIVO FROM v_va INTERSECT SELECT ID_FILA_CULTIVO FROM v_te)) AS id_va_te,",
  "(SELECT COUNT(*) FROM (SELECT DISTINCT UPM_GRUPO FROM v_tr INTERSECT SELECT DISTINCT UPM_GRUPO FROM v_va)) AS upm_tr_va,",
  "(SELECT COUNT(*) FROM (SELECT DISTINCT UPM_GRUPO FROM v_tr INTERSECT SELECT DISTINCT UPM_GRUPO FROM v_te)) AS upm_tr_te,",
  "(SELECT COUNT(*) FROM (SELECT DISTINCT UPM_GRUPO FROM v_va INTERSECT SELECT DISTINCT UPM_GRUPO FROM v_te)) AS upm_va_te,",
  "(SELECT COUNT(*) FROM v_sn WHERE ANIO <> 2023) AS sn_anio_mal,",
  "(SELECT COUNT(*) FROM (SELECT ID_FILA_CULTIVO FROM v_sn EXCEPT SELECT ID_FILA_CULTIVO FROM v_tr WHERE ANIO = 2023)) AS sn_diff_tr"
))
print(ov, row.names = FALSE)
stopifnot(all(unlist(ov) == 0))

# MARCO y preservación exacta de PESO
chk_mp <- DBI::dbGetQuery(con, paste(
  "WITH u AS (SELECT ID_FILA_CULTIVO, ANIO, MARCO, UPM_GRUPO, PESO FROM v_tr",
  "  UNION ALL SELECT ID_FILA_CULTIVO, ANIO, MARCO, UPM_GRUPO, PESO FROM v_va",
  "  UNION ALL SELECT ID_FILA_CULTIVO, ANIO, MARCO, UPM_GRUPO, PESO FROM v_te)",
  "SELECT",
  "  SUM(CASE WHEN (u.ANIO <= 2022 AND u.MARCO <> 'CONGLOMERADO') OR (u.ANIO >= 2023 AND u.MARCO <> 'NSEGM') THEN 1 ELSE 0 END) AS marco_mal,",
  "  SUM(CASE WHEN (u.ANIO <= 2022 AND NOT STARTS_WITH(u.UPM_GRUPO, 'CONGLOMERADO_')) OR (u.ANIO >= 2023 AND NOT STARTS_WITH(u.UPM_GRUPO, 'NSEGM_')) THEN 1 ELSE 0 END) AS upm_pref_mal,",
  "  MAX(ABS(u.PESO - s.PESO)) AS max_diff_peso,",
  "  SUM(CASE WHEN (u.PESO IS NULL) <> (s.PESO IS NULL) THEN 1 ELSE 0 END) AS diff_na_peso",
  "FROM u INNER JOIN v_src s ON u.ID_FILA_CULTIVO = s.ID_FILA_CULTIVO"
))
print(chk_mp, row.names = FALSE)
stopifnot(chk_mp$marco_mal == 0, chk_mp$upm_pref_mal == 0,
          chk_mp$max_diff_peso == 0, chk_mp$diff_na_peso == 0)

# Invariantes de folds CV
chk_roll <- DBI::dbGetQuery(con, paste(
  "WITH dup AS (",
  "  SELECT fold, UPM_GRUPO, COUNT(*) AS c FROM v_fr GROUP BY fold, UPM_GRUPO HAVING COUNT(*) > 1",
  "), cob AS (",
  "  SELECT r.fold, r.train_max,",
  "    COUNT(DISTINCT r.UPM_GRUPO) AS n_upm_fold,",
  "    (SELECT COUNT(DISTINCT t.UPM_GRUPO) FROM v_tr t WHERE t.ANIO <= r.train_max) AS n_upm_tr",
  "  FROM v_fr r GROUP BY r.fold, r.train_max",
  ")",
  "SELECT (SELECT COUNT(*) FROM dup) AS n_dup_upm_en_fold,",
  "  (SELECT COUNT(*) FROM cob WHERE n_upm_fold <> n_upm_tr) AS n_folds_cob_mal"
))
print(chk_roll, row.names = FALSE)
stopifnot(chk_roll$n_dup_upm_en_fold == 0, chk_roll$n_folds_cob_mal == 0)

chk_sens <- DBI::dbGetQuery(con, paste(
  "SELECT COUNT(*) AS n_filas_fs, COUNT(DISTINCT UPM_GRUPO) AS n_upm_fs,",
  "  COUNT(DISTINCT fold_id) AS n_folds_fs,",
  "  (SELECT COUNT(DISTINCT UPM_GRUPO) FROM v_sn) AS n_upm_sn,",
  "  (SELECT COUNT(*) FROM (SELECT UPM_GRUPO FROM v_fs EXCEPT SELECT DISTINCT UPM_GRUPO FROM v_sn)) AS fs_extra,",
  "  (SELECT COUNT(*) FROM (SELECT DISTINCT UPM_GRUPO FROM v_sn EXCEPT SELECT UPM_GRUPO FROM v_fs)) AS sn_faltante",
  "FROM v_fs"
))
print(chk_sens, row.names = FALSE)
stopifnot(chk_sens$n_filas_fs == 6955L, chk_sens$n_upm_fs == 6955L,
          chk_sens$n_folds_fs == 5L, chk_sens$n_upm_sn == 6955L,
          chk_sens$fs_extra == 0L, chk_sens$sn_faltante == 0L)

cat("\n=== 4. Tablas resumen exportadas ===\n")
cat("\n--- resumen_particion.csv ---\n")
print(utils::read.csv("results/20_particion/tablas/resumen_particion.csv"), row.names = FALSE)
cat("\n--- resumen_folds_rolling.csv ---\n")
print(utils::read.csv("results/20_particion/tablas/resumen_folds_rolling.csv"), row.names = FALSE)
cat("\n--- resumen_folds_sens2023.csv ---\n")
print(utils::read.csv("results/20_particion/tablas/resumen_folds_sens2023.csv"), row.names = FALSE)

cat("\n=== 5. lintr completo ===\n")
l_r <- lintr::lint_dir("R")
l_t <- lintr::lint_dir("tests")
l_tgt <- lintr::lint("_targets.R")
cat(sprintf("lintr: R=%d | tests=%d | _targets.R=%d\n", length(l_r), length(l_t), length(l_tgt)))
stopifnot(length(l_r) == 0L, length(l_t) == 0L, length(l_tgt) == 0L)

cat("\n=== 6. Suite completa testthat ===\n")
res_all <- as.data.frame(testthat::test_dir("tests/testthat", reporter = "summary"))
n_blocks <- nrow(res_all)
n_pass <- sum(res_all$passed)
n_fail <- sum(res_all$failed)
n_err <- sum(res_all$error)
n_skip <- sum(res_all$skipped)
cat(sprintf("\nRESUMEN TESTTHAT: bloques=%d | passed=%d | failed=%d | error=%d | skipped=%d\n",
            n_blocks, n_pass, n_fail, n_err, n_skip))
stopifnot(n_fail == 0L, n_err == 0L)
cat("\n=== VERIFICACION PASO 5 COMPLETADA OK ===\n")
