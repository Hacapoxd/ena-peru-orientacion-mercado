# ==============================================================================
# DIAGNOSTICO ENA 2014-2025 - SCRIPT 05b
# Verificacion exacta: (1) FACTOR_PRODUCTOR conflictos exactos en DuckDB read_only y raw,
# (2) que son las ~40,000 UAs extra de 2021, (3) comprobar P1227 si es rapido o documentar
# ==============================================================================
library(DBI)
library(duckdb)
library(data.table)

pq14 <- gsub("'", "''", normalizePath("diagnosticos/cache/raw_2014_2024_diag.parquet", winslash = "/", mustWork = TRUE))
pq25 <- gsub("'", "''", normalizePath("diagnosticos/cache/raw_2025_diag.parquet", winslash = "/", mustWork = TRUE))

con <- dbConnect(duckdb(), dbdir = ":memory:")
on.exit(try(dbDisconnect(con, shutdown = TRUE), silent = TRUE), add = TRUE)
dbExecute(con, "PRAGMA threads=2; PRAGMA memory_limit='3GB'; SET preserve_insertion_order=false;")
dbExecute(con, "CREATE OR REPLACE MACRO num(x) AS TRY_CAST(NULLIF(TRIM(CAST(x AS VARCHAR)), '') AS DOUBLE);")
dbExecute(con, sprintf("CREATE TEMP VIEW v_raw AS SELECT *, CAST(num(ANIO) AS INTEGER) AS ANIO_INT FROM read_parquet(['%s', '%s']);", pq14, pq25))

cat("=== 1. CONFLICTOS EXACTOS (SIN REDONDEAR) EN v_raw ===\n")
print(dbGetQuery(con, "
  WITH t AS (
    SELECT ANIO_INT AS anio,
           CONCAT(COALESCE(CCDD,'NA'),'|',COALESCE(CCPP,'NA'),'|',COALESCE(CCDI,'NA'),'|',COALESCE(NSEGM,CONGLOMERADO,'NA'),'|',COALESCE(ID_PROD,NSELUA,'NA'),'|',COALESCE(UA,'NA')) AS k,
           COUNT(DISTINCT num(COALESCE(FACTOR_PRODUCTOR, FACTOR))) AS nf,
           MIN(num(COALESCE(FACTOR_PRODUCTOR, FACTOR))) AS fmin,
           MAX(num(COALESCE(FACTOR_PRODUCTOR, FACTOR))) AS fmax
    FROM v_raw
    WHERE COALESCE(FACTOR_PRODUCTOR, FACTOR) IS NOT NULL
    GROUP BY 1, 2
  )
  SELECT anio, COUNT(*) AS uas, SUM(CASE WHEN nf > 1 THEN 1 ELSE 0 END) AS n_conf_exacto,
         MIN(fmin) AS min_f_global,
         ROUND(MEDIAN(CASE WHEN nf > 1 THEN fmax / NULLIF(fmin,0) END), 6) AS ratio_p50,
         ROUND(MAX(CASE WHEN nf > 1 THEN fmax / NULLIF(fmin,0) END), 6) AS ratio_max
  FROM t GROUP BY 1 ORDER BY 1;
"))

cat("\n=== 2. CONFLICTOS EXACTOS EN ENA_2015_2025.duckdb (READ_ONLY) ===\n")
con_ro <- dbConnect(duckdb(), dbdir = "data/processed/ENA_2015_2025.duckdb", read_only = TRUE)
dbExecute(con_ro, "PRAGMA memory_limit='3GB';")
print(dbGetQuery(con_ro, "
  WITH t AS (
    SELECT CAST(TRY_CAST(ANIO AS DOUBLE) AS INTEGER) AS anio,
           CONCAT(COALESCE(CCDD,'NA'),'|',COALESCE(CCPP,'NA'),'|',COALESCE(CCDI,'NA'),'|',COALESCE(NSEGM,'NA'),'|',COALESCE(ID_PROD,'NA'),'|',COALESCE(UA,'NA')) AS k,
           COUNT(DISTINCT TRY_CAST(FACTOR_PRODUCTOR AS DOUBLE)) AS nf,
           MIN(TRY_CAST(FACTOR_PRODUCTOR AS DOUBLE)) AS fmin,
           MAX(TRY_CAST(FACTOR_PRODUCTOR AS DOUBLE)) AS fmax
    FROM ena_2015_2025
    WHERE FACTOR_PRODUCTOR IS NOT NULL
    GROUP BY 1, 2
  )
  SELECT anio, COUNT(*) AS uas, SUM(CASE WHEN nf > 1 THEN 1 ELSE 0 END) AS n_conf_duckdb,
         ROUND(MEDIAN(CASE WHEN nf > 1 THEN fmax / NULLIF(fmin,0) END), 6) AS ratio_p50,
         ROUND(MAX(CASE WHEN nf > 1 THEN fmax / NULLIF(fmin,0) END), 6) AS ratio_max
  FROM t GROUP BY 1 ORDER BY 1;
"))
dbDisconnect(con_ro, shutdown = TRUE)

cat("\n=== 3. POR QUE 2021 TIENE 68,885 UAs (QUE TIENEN LAS ~40k UAs EXTRA)? ===\n")
print(dbGetQuery(con, "
  WITH ua21 AS (
    SELECT
      CONCAT(COALESCE(CCDD,'NA'),'|',COALESCE(CCPP,'NA'),'|',COALESCE(CCDI,'NA'),'|',COALESCE(CONGLOMERADO,'NA'),'|',COALESCE(NSELUA,'NA'),'|',COALESCE(UA,'NA')) AS k,
      COUNT(*) AS n_filas,
      MAX(CASE WHEN P103 IS NOT NULL THEN 1 ELSE 0 END) AS has_p103,
      MAX(CASE WHEN P204_TIPO IS NOT NULL THEN 1 ELSE 0 END) AS has_p204,
      MAX(CASE WHEN P1103 IS NOT NULL THEN 1 ELSE 0 END) AS has_p1103,
      MAX(CASE WHEN P701 IS NOT NULL THEN 1 ELSE 0 END) AS has_p701,
      MAX(CASE WHEN FACTOR IS NOT NULL THEN 1 ELSE 0 END) AS has_fac,
      MAX(CASE WHEN P104_SUP_ha IS NOT NULL THEN 1 ELSE 0 END) AS has_p104,
      MIN(LENGTH(UA)) AS len_ua_min
    FROM v_raw WHERE ANIO_INT = 2021
    GROUP BY 1
  )
  SELECT has_p103, has_p204, has_p1103, has_p701, has_fac, len_ua_min, COUNT(*) AS n_uas, SUM(n_filas) AS n_filas
  FROM ua21
  GROUP BY 1,2,3,4,5,6
  ORDER BY 7 DESC
  LIMIT 15;
"))

cat("\n=== 4. CONFLICTO DE FACTOR EN 2025 ENTRE FACTOR_PRODUCTOR (CAP200AB vs CARATULA vs OTROS) CON NULL ===\n")
print(dbGetQuery(con, "
  SELECT MODULO_ORIGEN, COUNT(*) AS n, COUNT(FACTOR_PRODUCTOR) AS n_fp, COUNT(FACTOR_SUPERFICIE) AS n_fs,
         MIN(num(FACTOR_PRODUCTOR)) AS min_fp, MAX(num(FACTOR_PRODUCTOR)) AS max_fp
  FROM v_raw WHERE ANIO_INT = 2025
  GROUP BY 1 ORDER BY 2 DESC;
"))
