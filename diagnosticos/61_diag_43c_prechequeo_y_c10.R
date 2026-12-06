# Paso 4.3-C — Prechequeo SOLO LECTURA (compuertas Fase A/B + conciliacion C10)
# Fuente: ena_raw en data/processed/ena_v2.duckdb (read_only = TRUE, memory_limit = '3GB')
# Salidas: diagnosticos/salidas/43c_prechequeo_*.csv y 43c_c10_*.csv

source("diagnosticos/48_diag_43a_utils.R")

guardar_43c <- function(df, nombre) {
  ruta <- file.path(
    obtener_raiz_proyecto(), "diagnosticos", "salidas",
    sprintf("43c_%s.csv", nombre)
  )
  utils::write.csv(df, ruta, row.names = FALSE, na = "")
  cat(sprintf("[OK] %s (%d filas x %d cols)\n", basename(ruta), nrow(df), ncol(df)))
  invisible(ruta)
}

con <- abrir_ena_raw(memory_limit = "3GB", threads = 4L)
on.exit(cerrar_ena_raw(con), add = TRUE)

cat("=== CONTROL ena_raw ===\n")
n_ena <- DBI::dbGetQuery(con, "SELECT COUNT(*) AS n_filas FROM ena_raw")$n_filas
n_cols <- length(DBI::dbListFields(con, "ena_raw"))
cat(sprintf("ena_raw: %.0f filas x %d columnas\n", n_ena, n_cols))

# 1) Escala decimal maxima de P117_SUP_ha (para A2 DECIMAL)
cat("\n=== A2: ESCALA DECIMAL DE P117_SUP_ha Y P1206 ===\n")
esc_p117 <- DBI::dbGetQuery(
  con,
  "SELECT
     MAX(CASE WHEN STRPOS(P117_SUP_ha, '.') > 0
       THEN LENGTH(P117_SUP_ha) - STRPOS(P117_SUP_ha, '.') ELSE 0 END) AS max_dec_p117,
     MAX(LENGTH(P117_SUP_ha)) AS max_len_p117,
     MAX(TRY_CAST(P117_SUP_ha AS DOUBLE)) AS max_val_p117
   FROM ena_raw WHERE P117_SUP_ha IS NOT NULL"
)
print(esc_p117, row.names = FALSE)

# 2) Prechequeo B1: F4 vs F4+F5 y componentes de PRODUCCION_KG
cat("\n=== B1: F4 VS F4+F5 Y COMPONENTES PRODUCCION_KG ===\n")
b1_p219 <- DBI::dbGetQuery(
  con,
  "WITH f4 AS (
     SELECT CAST(ANIO AS INTEGER) AS ANIO,
       (P220_1_CANT_1 IS NOT NULL OR P220_1_CANT_2 IS NOT NULL OR P220_1_VAL IS NOT NULL) AS es_f5,
       TRY_CAST(P219_CANT_1 AS DOUBLE) AS c1,
       TRY_CAST(P219_CANT_2 AS DOUBLE) AS c2,
       TRY_CAST(P219_EQUIV_KG AS DOUBLE) AS eq
     FROM ena_raw
     WHERE CAST(ANIO AS INTEGER) IN (2015,2016,2017,2018,2019,2021,2022,2023,2024,2025)
       AND TRY_CAST(ROUND(TRY_CAST(RESFIN AS DOUBLE)) AS BIGINT) = 1
       AND TRY_CAST(ROUND(TRY_CAST(CODIGO AS DOUBLE)) AS BIGINT) = 1
       AND TRY_CAST(ROUND(TRY_CAST(P204_TIPO AS DOUBLE)) AS BIGINT) IN (1, 2, 3)
       AND ((CAST(ANIO AS INTEGER) = 2025 AND MODULO_ORIGEN = 'CAP200AB')
            OR (CAST(ANIO AS INTEGER) BETWEEN 2015 AND 2024 AND P208 IS NOT NULL AND P212 IS NOT NULL))
   )
   SELECT ANIO,
     COUNT(*) AS n_f4,
     SUM(CASE WHEN es_f5 THEN 1 ELSE 0 END) AS n_f4_f5,
     SUM(CASE WHEN c1 IS NULL THEN 1 ELSE 0 END) AS c1_null,
     SUM(CASE WHEN c1 = 0 THEN 1 ELSE 0 END) AS c1_cero,
     SUM(CASE WHEN c1 < 0 THEN 1 ELSE 0 END) AS c1_neg,
     SUM(CASE WHEN c2 IS NULL THEN 1 ELSE 0 END) AS c2_null,
     SUM(CASE WHEN c2 = 0 THEN 1 ELSE 0 END) AS c2_cero,
     SUM(CASE WHEN c2 < 0 THEN 1 ELSE 0 END) AS c2_neg,
     SUM(CASE WHEN eq IS NULL THEN 1 ELSE 0 END) AS eq_null,
     SUM(CASE WHEN eq <= 0 THEN 1 ELSE 0 END) AS eq_le0,
     SUM(CASE WHEN eq < 0 THEN 1 ELSE 0 END) AS eq_neg,
     SUM(CASE WHEN eq IS NULL OR (c1 IS NULL AND c2 IS NULL) THEN 1 ELSE 0 END) AS prod_na,
     SUM(CASE WHEN eq > 1000 THEN 1 ELSE 0 END) AS eq_gt1000
   FROM f4 GROUP BY ANIO ORDER BY ANIO"
)
print(b1_p219, row.names = FALSE)
guardar_43c(b1_p219, "prechequeo_b1_p219")

# 3) Prechequeo B2: CAP200E valores fuera de {1,2} y llaves duplicadas
cat("\n=== B2: CAP200E VALORES FUERA DE {1,2} EN F1-F3 ===\n")
b2_inv <- DBI::dbGetQuery(
  con,
  "SELECT CAST(ANIO AS INTEGER) AS ANIO,
     COUNT(*) AS n_cap200e,
     SUM(CASE WHEN P236 IS NOT NULL AND TRY_CAST(ROUND(TRY_CAST(P236 AS DOUBLE)) AS INTEGER) NOT IN (1,2) THEN 1 ELSE 0 END) AS p236_inv,
     SUM(CASE WHEN P238 IS NOT NULL AND TRY_CAST(ROUND(TRY_CAST(P238 AS DOUBLE)) AS INTEGER) NOT IN (1,2) THEN 1 ELSE 0 END) AS p238_inv,
     SUM(CASE WHEN P240 IS NOT NULL AND TRY_CAST(ROUND(TRY_CAST(P240 AS DOUBLE)) AS INTEGER) NOT IN (1,2) THEN 1 ELSE 0 END) AS p240_inv,
     SUM(CASE WHEN P236 IS NULL THEN 1 ELSE 0 END) AS p236_null,
     SUM(CASE WHEN P238 IS NULL THEN 1 ELSE 0 END) AS p238_null,
     SUM(CASE WHEN P240 IS NULL THEN 1 ELSE 0 END) AS p240_null
   FROM ena_raw
   WHERE CAST(ANIO AS INTEGER) IN (2015,2016,2017,2018,2019,2021,2022,2023,2024,2025)
     AND TRY_CAST(ROUND(TRY_CAST(RESFIN AS DOUBLE)) AS BIGINT) = 1
     AND TRY_CAST(ROUND(TRY_CAST(CODIGO AS DOUBLE)) AS BIGINT) = 1
     AND ((CAST(ANIO AS INTEGER) = 2025 AND MODULO_ORIGEN = 'CAP200E')
          OR (CAST(ANIO AS INTEGER) BETWEEN 2015 AND 2024 AND P234_COD IS NOT NULL))
   GROUP BY 1 ORDER BY 1"
)
print(b2_inv, row.names = FALSE)

# 4) Prechequeo C10: conciliar las 13 llaves fusionadas en ingesta (2021) vs 9 en F1-F3
cat("\n=== C10: CONCILIACION DE LAS 13 LLAVES FUSIONADAS (2021) ===\n")
ruta_13 <- file.path(obtener_raiz_proyecto(), "diagnosticos", "salidas", "v9_05_13_llaves_fusionadas_resumen.csv")
df13 <- utils::read.csv(ruta_13, stringsAsFactors = FALSE, colClasses = "character")
cat(sprintf("Total llaves en v9_05_13_llaves_fusionadas_resumen.csv: %d\n", nrow(df13)))

# Cruzar las 13 llaves directamente contra CSV crudo ENA_2014_2024.csv (2021) y ena_raw (2021)
raiz <- obtener_raiz_proyecto()
cfg <- yaml::read_yaml(file.path(raiz, "config", "config.yml"))
ruta_csv <- file.path(raiz, cfg$rutas$csv_crudos$ena_2014_2024)
con_m <- DBI::dbConnect(duckdb::duckdb(shared_home = FALSE), dbdir = ":memory:")
on.exit(DBI::dbDisconnect(con_m, shutdown = TRUE), add = TRUE)
DBI::dbExecute(con_m, "SET memory_limit = '3GB'")
DBI::dbExecute(con_m, "SET threads = 2")
DBI::dbExecute(con_m, sprintf("SET temp_directory = '%s'", escapar_sql(file.path(raiz, "diagnosticos", "cache"))))

sql_c10 <- sprintf(
  paste0(
    "WITH base21 AS (",
    "  SELECT ",
    "    TRY_CAST(NULLIF(TRIM(\"ANIO\"), '') AS INTEGER) AS ANIO, ",
    "    NULLIF(TRIM(\"CCDD\"), '') AS CCDD, ",
    "    NULLIF(TRIM(\"CCPP\"), '') AS CCPP, ",
    "    NULLIF(TRIM(\"CCDI\"), '') AS CCDI, ",
    "    NULLIF(TRIM(\"CONGLOMERADO\"), '') AS UPM, ",
    "    NULLIF(TRIM(\"NSELUA\"), '') AS ID_UA, ",
    "    NULLIF(TRIM(\"UA\"), '') AS ua_raw, ",
    "    CASE WHEN NULLIF(TRIM(\"UA\"), '') IS NULL THEN NULL ",
    "         WHEN LTRIM(TRIM(\"UA\"), '0') = '' THEN '0' ",
    "         ELSE LTRIM(TRIM(\"UA\"), '0') END AS ua_norm, ",
    "    NULLIF(TRIM(\"RESFIN\"), '') AS RESFIN, ",
    "    NULLIF(TRIM(\"CODIGO\"), '') AS CODIGO, ",
    "    (TRY_CAST(ROUND(TRY_CAST(NULLIF(TRIM(\"RESFIN\"), '') AS DOUBLE)) AS BIGINT) = 1) AS ok_f2, ",
    "    (TRY_CAST(ROUND(TRY_CAST(NULLIF(TRIM(\"CODIGO\"), '') AS DOUBLE)) AS BIGINT) = 1) AS ok_f3, ",
    "    (TRY_CAST(ROUND(TRY_CAST(NULLIF(TRIM(\"P204_TIPO\"), '') AS DOUBLE)) AS BIGINT) IN (1,2,3) ",
    "      AND NULLIF(TRIM(\"P208\"), '') IS NOT NULL AND NULLIF(TRIM(\"P212\"), '') IS NOT NULL) AS ok_f4 ",
    "  FROM read_csv('%s', delim = ',', quote = '\"', escape = '\"', header = true, all_varchar = true) ",
    "  WHERE TRY_CAST(NULLIF(TRIM(\"ANIO\"), '') AS INTEGER) IN (2015,2016,2017,2018,2019,2021,2022,2023,2024)",
    "), grp AS (",
    "  SELECT ANIO, CCDD, CCPP, CCDI, UPM, ID_UA, ua_norm, ",
    "    COUNT(DISTINCT ua_raw) AS n_formatos_total, ",
    "    STRING_AGG(DISTINCT ua_raw, ',') AS formatos_ua_total, ",
    "    COUNT(*) AS n_filas_total, ",
    "    SUM(CASE WHEN ok_f2 AND ok_f3 THEN 1 ELSE 0 END) AS n_filas_f1_f3, ",
    "    COUNT(DISTINCT CASE WHEN ok_f2 AND ok_f3 THEN ua_raw END) AS n_formatos_f1_f3, ",
    "    STRING_AGG(DISTINCT CASE WHEN ok_f2 AND ok_f3 THEN ua_raw END, ',') AS formatos_ua_f1_f3, ",
    "    STRING_AGG(DISTINCT COALESCE(RESFIN, '<NULL>'), ',') AS resfin_vals, ",
    "    STRING_AGG(DISTINCT COALESCE(CODIGO, '<NULL>'), ',') AS codigo_vals, ",
    "    SUM(CASE WHEN NOT ok_f2 THEN 1 ELSE 0 END) AS n_filas_falla_f2_resfin, ",
    "    SUM(CASE WHEN NOT ok_f3 THEN 1 ELSE 0 END) AS n_filas_falla_f3_codigo, ",
    "    SUM(CASE WHEN ok_f2 AND ok_f3 AND ok_f4 THEN 1 ELSE 0 END) AS n_filas_f1_f4 ",
    "  FROM base21 ",
    "  GROUP BY 1,2,3,4,5,6,7 ",
    "  HAVING COUNT(DISTINCT ua_raw) > 1",
    ") ",
    "SELECT *, ",
    "  CASE ",
    "    WHEN n_formatos_f1_f3 > 1 THEN 'FUSIONADA_EN_F1_F3 (una de las 9)' ",
    "    WHEN n_filas_falla_f2_resfin > 0 AND n_filas_falla_f3_codigo > 0 THEN 'EXCLUIDA_POR_F2_Y_F3 (RESFIN y CODIGO)' ",
    "    WHEN n_filas_falla_f2_resfin > 0 THEN 'EXCLUIDA_POR_F2 (RESFIN!=1)' ",
    "    WHEN n_filas_falla_f3_codigo > 0 THEN 'EXCLUIDA_POR_F3 (CODIGO!=1)' ",
    "    ELSE 'OTRO' ",
    "  END AS clasificacion_c10 ",
    "FROM grp ORDER BY clasificacion_c10, CCDD, CCPP, CCDI, UPM, ID_UA, ua_norm"
  ),
  escapar_sql(ruta_csv)
)
res_c10 <- DBI::dbGetQuery(con_m, sql_c10)
print(res_c10, row.names = FALSE)
guardar_43c(res_c10, "c10_conciliacion_13_vs_9_llaves_2021")
