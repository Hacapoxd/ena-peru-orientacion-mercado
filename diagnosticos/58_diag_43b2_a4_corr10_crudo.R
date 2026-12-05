# Paso 4.3-B2 — Parte A (A4 complemento CORR-10 sobre CSV crudos data/raw/)
# Dado que 10_ingesta.R ya normalizo UA al construir ena_raw, aqui medimos CORR-10
# directamente sobre ENA_2014_2024.csv y ENA_2025_consolidado.csv (antes vs despues de normalizar UA).
# Tambien verifica el caso de 1 NA en P101 (2024) para A3.

source("diagnosticos/48_diag_43a_utils.R")

t0 <- proc.time()[["elapsed"]]
raiz <- obtener_raiz_proyecto()
cfg <- yaml::read_yaml(file.path(raiz, "config", "config.yml"))
dir_cache <- file.path(raiz, "diagnosticos", "cache")

con_m <- DBI::dbConnect(duckdb::duckdb(shared_home = FALSE), dbdir = ":memory:")
on.exit(DBI::dbDisconnect(con_m, shutdown = TRUE), add = TRUE)
DBI::dbExecute(con_m, "SET memory_limit = '3GB'")
DBI::dbExecute(con_m, "SET threads = 2")
DBI::dbExecute(con_m, sprintf("SET temp_directory = '%s'", escapar_sql(dir_cache)))
DBI::dbExecute(con_m, "SET preserve_insertion_order = false")

consultar_corr10_csv <- function(con_m, ruta_csv, es_2025) {
  comp <- if (es_2025) ", compression = 'gzip'" else ""
  pred_anio <- if (es_2025) {
    "TRY_CAST(NULLIF(TRIM(\"ANIO\"), '') AS INTEGER) = 2025"
  } else {
    "TRY_CAST(NULLIF(TRIM(\"ANIO\"), '') AS INTEGER) IN (2015,2016,2017,2018,2019,2021,2022,2023,2024)"
  }
  pred_mod <- if (es_2025) {
    "NULLIF(TRIM(\"MODULO_ORIGEN\"), '') = 'CAP200AB'"
  } else {
    "NULLIF(TRIM(\"P208\"), '') IS NOT NULL AND NULLIF(TRIM(\"P212\"), '') IS NOT NULL"
  }
  expr_upm <- if (es_2025) {
    "NULLIF(TRIM(\"NSEGM\"), '')"
  } else {
    "CASE WHEN TRY_CAST(NULLIF(TRIM(\"ANIO\"), '') AS INTEGER) <= 2022 THEN NULLIF(TRIM(\"CONGLOMERADO\"), '') ELSE NULLIF(TRIM(\"NSEGM\"), '') END"
  }
  expr_idua <- if (es_2025) {
    "NULLIF(TRIM(\"ID_PROD\"), '')"
  } else {
    "CASE WHEN TRY_CAST(NULLIF(TRIM(\"ANIO\"), '') AS INTEGER) <= 2022 THEN NULLIF(TRIM(\"NSELUA\"), '') ELSE NULLIF(TRIM(\"ID_PROD\"), '') END"
  }

  sql <- sprintf(
    paste0(
      "WITH base AS (",
      "  SELECT ",
      "    TRY_CAST(NULLIF(TRIM(\"ANIO\"), '') AS INTEGER) AS ANIO, ",
      "    NULLIF(TRIM(\"CCDD\"), '') AS CCDD, ",
      "    NULLIF(TRIM(\"CCPP\"), '') AS CCPP, ",
      "    NULLIF(TRIM(\"CCDI\"), '') AS CCDI, ",
      "    %s AS UPM, ",
      "    %s AS ID_UA, ",
      "    NULLIF(TRIM(\"UA\"), '') AS ua_raw, ",
      "    CASE WHEN NULLIF(TRIM(\"UA\"), '') IS NULL THEN NULL ",
      "         WHEN LTRIM(TRIM(\"UA\"), '0') = '' THEN '0' ",
      "         ELSE LTRIM(TRIM(\"UA\"), '0') END AS ua_norm, ",
      "    (TRY_CAST(ROUND(TRY_CAST(NULLIF(TRIM(\"P204_TIPO\"), '') AS DOUBLE)) AS BIGINT) IN (1,2,3) ",
      "      AND %s ",
      "      AND (NULLIF(TRIM(\"P220_1_CANT_1\"), '') IS NOT NULL ",
      "           OR NULLIF(TRIM(\"P220_1_CANT_2\"), '') IS NOT NULL ",
      "           OR NULLIF(TRIM(\"P220_1_VAL\"), '') IS NOT NULL)) AS es_f1f5 ",
      "  FROM read_csv('%s', delim = ',', quote = '\"', escape = '\"', header = true, all_varchar = true%s) ",
      "  WHERE %s ",
      "    AND TRY_CAST(ROUND(TRY_CAST(NULLIF(TRIM(\"RESFIN\"), '') AS DOUBLE)) AS BIGINT) = 1 ",
      "    AND TRY_CAST(ROUND(TRY_CAST(NULLIF(TRIM(\"CODIGO\"), '') AS DOUBLE)) AS BIGINT) = 1",
      ") ",
      "SELECT ANIO, ",
      "  COUNT(*) AS filas_f1f3, ",
      "  SUM(CASE WHEN ua_raw != ua_norm THEN 1 ELSE 0 END) AS filas_f1f3_ua_con_cero_izq, ",
      "  COUNT(DISTINCT CONCAT_WS('|', CCDD, CCPP, CCDI, UPM, ID_UA, COALESCE(ua_raw, '<NULL>'))) AS llaves_f1f3_antes_csv, ",
      "  COUNT(DISTINCT CONCAT_WS('|', CCDD, CCPP, CCDI, UPM, ID_UA, COALESCE(ua_norm, '<NULL>'))) AS llaves_f1f3_despues_csv, ",
      "  COUNT(DISTINCT CONCAT_WS('|', CCDD, CCPP, CCDI, UPM, ID_UA, COALESCE(ua_raw, '<NULL>'))) ",
      "    - COUNT(DISTINCT CONCAT_WS('|', CCDD, CCPP, CCDI, UPM, ID_UA, COALESCE(ua_norm, '<NULL>'))) AS llaves_f1f3_colapsadas_csv, ",
      "  SUM(CASE WHEN es_f1f5 THEN 1 ELSE 0 END) AS filas_f1f5, ",
      "  SUM(CASE WHEN es_f1f5 AND ua_raw != ua_norm THEN 1 ELSE 0 END) AS filas_f1f5_ua_con_cero_izq, ",
      "  COUNT(DISTINCT CASE WHEN es_f1f5 THEN CONCAT_WS('|', CCDD, CCPP, CCDI, UPM, ID_UA, COALESCE(ua_raw, '<NULL>')) END) AS llaves_f1f5_antes_csv, ",
      "  COUNT(DISTINCT CASE WHEN es_f1f5 THEN CONCAT_WS('|', CCDD, CCPP, CCDI, UPM, ID_UA, COALESCE(ua_norm, '<NULL>')) END) AS llaves_f1f5_despues_csv, ",
      "  COUNT(DISTINCT CASE WHEN es_f1f5 THEN CONCAT_WS('|', CCDD, CCPP, CCDI, UPM, ID_UA, COALESCE(ua_raw, '<NULL>')) END) ",
      "    - COUNT(DISTINCT CASE WHEN es_f1f5 THEN CONCAT_WS('|', CCDD, CCPP, CCDI, UPM, ID_UA, COALESCE(ua_norm, '<NULL>')) END) AS llaves_f1f5_colapsadas_csv ",
      "FROM base GROUP BY ANIO ORDER BY ANIO"
    ),
    expr_upm, expr_idua, pred_mod, escapar_sql(ruta_csv), comp, pred_anio
  )
  DBI::dbGetQuery(con_m, sql)
}

cat("=== A4 COMPLEMENTO: CORR-10 DIRECTAMENTE EN CSV CRUDOS (data/raw/) ===\n")
res_1424 <- consultar_corr10_csv(con_m, file.path(raiz, cfg$rutas$csv_crudos$ena_2014_2024), FALSE)
res_2025 <- consultar_corr10_csv(con_m, file.path(raiz, cfg$rutas$csv_crudos$ena_2025), TRUE)
res_csv <- rbind(res_1424, res_2025)
print(res_csv, row.names = FALSE)

ruta_out <- file.path(raiz, "diagnosticos", "salidas", "v12_43b2_a4_corr10_llaves_ua_csv_crudo.csv")
utils::write.csv(res_csv, ruta_out, row.names = FALSE, na = "")
cat(sprintf("[OK] %s (%d filas x %d cols)\n", basename(ruta_out), nrow(res_csv), ncol(res_csv)))

# Revisar el 1 caso de P101 NA en 2024 y las llaves extras en F1-F3 de 2021
con_ena <- abrir_ena_raw()
on.exit(cerrar_ena_raw(con_ena), add = TRUE)
cat("\n=== VERIFICACION EXTRA A3: P101 > 89 EN 2024 (R7) ===\n")
p101_24 <- DBI::dbGetQuery(
  con_ena,
  "SELECT ANIO, CCDD, CCPP, CCDI, NSEGM, ID_PROD, UA, P101, COUNT(*) AS n_filas
   FROM ena_raw
   WHERE CAST(ANIO AS INTEGER) = 2024
     AND TRY_CAST(ROUND(TRY_CAST(RESFIN AS DOUBLE)) AS BIGINT) = 1
     AND TRY_CAST(ROUND(TRY_CAST(CODIGO AS DOUBLE)) AS BIGINT) = 1
     AND (P101 IS NULL OR TRY_CAST(ROUND(TRY_CAST(P101 AS DOUBLE)) AS INTEGER) > 89)
   GROUP BY 1,2,3,4,5,6,7,8
   ORDER BY P101 NULLS FIRST LIMIT 10"
)
print(p101_24, row.names = FALSE)

cat("\n=== VERIFICACION EXTRA A4: POR QUE 2021 TIENE 68,832 LLAVES EN F1-F3 ===\n")
ua_2021 <- DBI::dbGetQuery(
  con_ena,
  "SELECT
     COUNT(*) AS n_filas_f1f3_2021,
     SUM(CASE WHEN NSELUA IS NULL THEN 1 ELSE 0 END) AS n_nselua_null,
     SUM(CASE WHEN UA IS NULL THEN 1 ELSE 0 END) AS n_ua_null,
     COUNT(DISTINCT CASE WHEN NSELUA IS NOT NULL AND UA IS NOT NULL
       THEN CONCAT_WS('|', CCDD, CCPP, CCDI, CONGLOMERADO, NSELUA, UA) END) AS llaves_completas,
     COUNT(DISTINCT CONCAT_WS('|', CCDD, CCPP, CCDI, CONGLOMERADO,
       COALESCE(NSELUA, '<NULL>'), COALESCE(UA, '<NULL>'))) AS llaves_con_null
   FROM ena_raw
   WHERE CAST(ANIO AS INTEGER) = 2021
     AND TRY_CAST(ROUND(TRY_CAST(RESFIN AS DOUBLE)) AS BIGINT) = 1
     AND TRY_CAST(ROUND(TRY_CAST(CODIGO AS DOUBLE)) AS BIGINT) = 1"
)
print(ua_2021, row.names = FALSE)

# Ver ejemplo de NSELUA/CONGLOMERADO/UA en 2021 cuando hay distintas llaves
len_2021 <- DBI::dbGetQuery(
  con_ena,
  "SELECT LENGTH(CONGLOMERADO) AS len_cong, LENGTH(NSELUA) AS len_nselua,
     LENGTH(UA) AS len_ua, COUNT(*) AS n_filas
   FROM ena_raw
   WHERE CAST(ANIO AS INTEGER) = 2021
     AND TRY_CAST(ROUND(TRY_CAST(RESFIN AS DOUBLE)) AS BIGINT) = 1
     AND TRY_CAST(ROUND(TRY_CAST(CODIGO AS DOUBLE)) AS BIGINT) = 1
   GROUP BY 1,2,3 ORDER BY n_filas DESC LIMIT 15"
)
print(len_2021, row.names = FALSE)

cat(sprintf("Completado 58_diag_43b2_a4_corr10_crudo.R en %.1f s\n", proc.time()[["elapsed"]] - t0))
