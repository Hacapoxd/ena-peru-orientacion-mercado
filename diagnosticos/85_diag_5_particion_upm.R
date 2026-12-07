# Paso 5 (pre-construcción) — Diagnóstico en solo lectura para R/20_particion.R
# Verifica: conteos por partición, colisión UPM entre marcos, solapamiento UPM_GRUPO en Rolling CV
# (solo Train 2015-2023), rotación NSEGM, y pesos/prevalencia SOLO en Train (<= 2023).
# ANTI-FUGA ESTRICTO: nunca lee ni calcula predictoras ni ORIENTACION_MERCADO en 2024-2025.
# Solo R. DuckDB in-memory con memory_limit='3GB'.

dir_out <- file.path("diagnosticos", "salidas")
dir.create(dir_out, recursive = TRUE, showWarnings = FALSE)

pq <- "data/processed/ena_dataset_modelo_deflactado.parquet"
stopifnot(file.exists(pq))

con <- DBI::dbConnect(duckdb::duckdb(), dbdir = ":memory:")
on.exit(DBI::dbDisconnect(con, shutdown = TRUE), add = TRUE)
DBI::dbExecute(con, "SET memory_limit = '3GB'")
DBI::dbExecute(con, "SET threads = 4")

DBI::dbExecute(con, sprintf(
  paste(
    "CREATE TEMP VIEW v_base AS",
    "SELECT ID_FILA_CULTIVO, ANIO, CCDD, CCPP, CCDI, UPM, ID_UA, UA, PESO, ORIENTACION_MERCADO,",
    "  CASE WHEN ANIO <= 2022 THEN 'CONGLOMERADO' ELSE 'NSEGM' END AS MARCO,",
    "  CASE WHEN ANIO <= 2022 THEN 'CONGLOMERADO_' || UPM ELSE 'NSEGM_' || UPM END AS UPM_GRUPO,",
    "  CONCAT_WS('|', ANIO, CCDD, CCPP, CCDI, UPM, ID_UA, UA) AS KEY_UA,",
    "  CASE",
    "    WHEN ANIO <= 2023 THEN 'train'",
    "    WHEN ANIO = 2024 THEN 'valid'",
    "    ELSE 'test'",
    "  END AS PARTICION",
    "FROM read_parquet('%s')"
  ),
  pq
))

cat("=== 1. CONTEOS ESTRUCTURALES POR PARTICION Y ANIO (sin objetivo ni predictoras) ===\n")
df_part <- DBI::dbGetQuery(con, paste(
  "SELECT PARTICION, ANIO, MARCO,",
  "  CAST(COUNT(*) AS INTEGER) AS n_filas,",
  "  CAST(COUNT(DISTINCT KEY_UA) AS INTEGER) AS n_uas,",
  "  CAST(COUNT(DISTINCT UPM_GRUPO) AS INTEGER) AS n_upms,",
  "  CAST(SUM(CASE WHEN UPM IS NULL OR TRIM(UPM) = '' THEN 1 ELSE 0 END) AS INTEGER) AS n_upm_na",
  "FROM v_base GROUP BY PARTICION, ANIO, MARCO ORDER BY ANIO"
))
print(df_part, row.names = FALSE)
utils::write.csv(df_part, file.path(dir_out, "diag5_conteos_particion.csv"), row.names = FALSE)

res_part <- stats::aggregate(cbind(n_filas, n_uas) ~ PARTICION, data = df_part, FUN = sum)
cat("\nTotales por particion (sumando anios):\n")
print(res_part, row.names = FALSE)
cat(sprintf("Total global filas: %d (esperado 1218953)\n", sum(df_part$n_filas)))
stopifnot(sum(df_part$n_filas) == 1218953L, sum(df_part$n_upm_na) == 0L)

cat("\n=== 2. COLISION DE CODIGOS UPM ENTRE MARCOS VS UPM_GRUPO ===\n")
df_col <- DBI::dbGetQuery(con, paste(
  "WITH m1 AS (SELECT DISTINCT UPM, UPM_GRUPO FROM v_base WHERE MARCO = 'CONGLOMERADO'),",
  "m2 AS (SELECT DISTINCT UPM, UPM_GRUPO FROM v_base WHERE MARCO = 'NSEGM')",
  "SELECT",
  "  (SELECT COUNT(*) FROM m1) AS upms_cenagro,",
  "  (SELECT COUNT(*) FROM m2) AS upms_midagri,",
  "  (SELECT COUNT(*) FROM m1 INNER JOIN m2 ON m1.UPM = m2.UPM) AS colisiones_upm_sin_prefijo,",
  "  (SELECT COUNT(*) FROM m1 INNER JOIN m2 ON m1.UPM_GRUPO = m2.UPM_GRUPO) AS colisiones_upm_grupo"
))
print(df_col, row.names = FALSE)

cat("\n=== 3. REPETICION DE UPM_GRUPO ENTRE ANIOS (ROTACION DEL MARCO) ===\n")
df_rot_cen <- DBI::dbGetQuery(con, paste(
  "WITH u AS (SELECT UPM_GRUPO, COUNT(DISTINCT ANIO) AS n_anios",
  "  FROM v_base WHERE MARCO = 'CONGLOMERADO' GROUP BY UPM_GRUPO)",
  "SELECT n_anios, CAST(COUNT(*) AS INTEGER) AS n_upms",
  "FROM u GROUP BY n_anios ORDER BY n_anios"
))
cat("Marco CONGLOMERADO (2015-2022): distribucion de # de anios por UPM_GRUPO:\n")
print(df_rot_cen, row.names = FALSE)

df_rot_mid <- DBI::dbGetQuery(con, paste(
  "WITH u AS (SELECT UPM_GRUPO, COUNT(DISTINCT ANIO) AS n_anios",
  "  FROM v_base WHERE MARCO = 'NSEGM' GROUP BY UPM_GRUPO)",
  "SELECT n_anios, CAST(COUNT(*) AS INTEGER) AS n_upms",
  "FROM u GROUP BY n_anios ORDER BY n_anios"
))
cat("\nMarco NSEGM (2023-2025): distribucion de # de anios por UPM_GRUPO (solo llave geografica):\n")
print(df_rot_mid, row.names = FALSE)

# Solapamiento de llaves NSEGM entre Train(2023), Valid(2024) y Test(2025)
df_mid_ov <- DBI::dbGetQuery(con, paste(
  "WITH u23 AS (SELECT DISTINCT UPM_GRUPO FROM v_base WHERE ANIO = 2023),",
  "u24 AS (SELECT DISTINCT UPM_GRUPO FROM v_base WHERE ANIO = 2024),",
  "u25 AS (SELECT DISTINCT UPM_GRUPO FROM v_base WHERE ANIO = 2025)",
  "SELECT",
  "  (SELECT COUNT(*) FROM u23) AS upm_2023,",
  "  (SELECT COUNT(*) FROM u24) AS upm_2024,",
  "  (SELECT COUNT(*) FROM u25) AS upm_2025,",
  "  (SELECT COUNT(*) FROM u23 INNER JOIN u24 ON u23.UPM_GRUPO = u24.UPM_GRUPO) AS ov_23_24,",
  "  (SELECT COUNT(*) FROM u23 INNER JOIN u25 ON u23.UPM_GRUPO = u25.UPM_GRUPO) AS ov_23_25,",
  "  (SELECT COUNT(*) FROM u24 INNER JOIN u25 ON u24.UPM_GRUPO = u25.UPM_GRUPO) AS ov_24_25"
))
cat("\nSolapamiento de segmentos NSEGM entre 2023, 2024 y 2025:\n")
print(df_mid_ov, row.names = FALSE)

cat("\n=== 4. ROLLING CV EXPANSIVO DENTRO DE TRAIN (SOLO ANIO <= 2023) ===\n")
folds_spec <- list(
  list(fold = "fold_1_2019", train_max = 2018L, val_anio = 2019L),
  list(fold = "fold_2_2021", train_max = 2019L, val_anio = 2021L),
  list(fold = "fold_3_2022", train_max = 2021L, val_anio = 2022L),
  list(fold = "fold_4_2023", train_max = 2022L, val_anio = 2023L)
)
df_folds <- do.call(rbind, lapply(folds_spec, function(fs) {
  q <- sprintf(paste(
    "WITH tr AS (SELECT ID_FILA_CULTIVO, UPM_GRUPO FROM v_base WHERE ANIO <= %d),",
    "va AS (SELECT ID_FILA_CULTIVO, UPM_GRUPO FROM v_base WHERE ANIO = %d),",
    "ov AS (SELECT DISTINCT tr.UPM_GRUPO FROM tr INNER JOIN va ON tr.UPM_GRUPO = va.UPM_GRUPO)",
    "SELECT '%s' AS fold, %d AS train_max, %d AS val_anio,",
    "  (SELECT COUNT(*) FROM tr) AS n_filas_tr,",
    "  (SELECT COUNT(DISTINCT UPM_GRUPO) FROM tr) AS n_upms_tr,",
    "  (SELECT COUNT(*) FROM va) AS n_filas_va,",
    "  (SELECT COUNT(DISTINCT UPM_GRUPO) FROM va) AS n_upms_va,",
    "  (SELECT COUNT(*) FROM ov) AS n_upms_solapadas,",
    "  (SELECT COUNT(*) FROM va WHERE UPM_GRUPO IN (SELECT UPM_GRUPO FROM ov)) AS n_filas_va_en_upm_solap,",
    "  (SELECT COUNT(*) FROM tr WHERE UPM_GRUPO IN (SELECT UPM_GRUPO FROM ov)) AS n_filas_tr_en_upm_solap"
  ), fs$train_max, fs$val_anio, fs$fold, fs$train_max, fs$val_anio)
  DBI::dbGetQuery(con, q)
}))
df_folds$pct_upms_va_solap <- round(100 * df_folds$n_upms_solapadas / df_folds$n_upms_va, 2)
df_folds$pct_filas_va_solap <- round(100 * df_folds$n_filas_va_en_upm_solap / df_folds$n_filas_va, 2)
df_folds$pct_filas_tr_solap <- round(100 * df_folds$n_filas_tr_en_upm_solap / df_folds$n_filas_tr, 2)
print(df_folds, row.names = FALSE)
utils::write.csv(df_folds, file.path(dir_out, "diag5_rolling_cv_solapamiento.csv"),
                 row.names = FALSE)

cat("\n=== 5. PESOS Y PREVALENCIA DEL OBJETIVO — SOLO TRAIN (ANIO <= 2023; ANTI-FUGA) ===\n")
df_tr_stats <- DBI::dbGetQuery(con, paste(
  "SELECT ANIO, MARCO,",
  "  CAST(COUNT(*) AS INTEGER) AS n_filas,",
  "  ROUND(SUM(PESO), 1) AS suma_peso,",
  "  ROUND(MIN(PESO), 4) AS peso_min,",
  "  ROUND(median(PESO), 2) AS peso_mediana,",
  "  ROUND(quantile_cont(PESO, 0.99), 2) AS peso_p99,",
  "  ROUND(MAX(PESO), 2) AS peso_max,",
  "  ROUND(100.0 * AVG(ORIENTACION_MERCADO), 2) AS pct_vende_sin_peso,",
  "  ROUND(100.0 * SUM(ORIENTACION_MERCADO * PESO) / SUM(PESO), 2) AS pct_vende_ponderado",
  "FROM v_base WHERE ANIO <= 2023",
  "GROUP BY ANIO, MARCO ORDER BY ANIO"
))
df_tr_stats$pct_peso_total_train <- round(100 * df_tr_stats$suma_peso / sum(df_tr_stats$suma_peso), 2)
print(df_tr_stats, row.names = FALSE)
utils::write.csv(df_tr_stats, file.path(dir_out, "diag5_train_pesos_y_objetivo.csv"),
                 row.names = FALSE)

cat("\n[OK] Diagnostico Paso 5 completado (solo lectura, anti-fuga 2024-2025 respetado).\n")
