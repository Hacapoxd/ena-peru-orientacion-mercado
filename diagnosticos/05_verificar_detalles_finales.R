# ==============================================================================
# DIAGNOSTICO ENA 2014-2025 - SCRIPT 05
# Verificaciones finales de precision:
#   1. Por que 2021 tiene 68,885 UAs y 3,290 conflictos de FACTOR
#   2. Conflictos de FACTOR_PRODUCTOR en 2023-2025 bajo TODAS las llaves candidatas
#   3. Por que 2023 CAP200AB tiene 96,179 filas con P105 NULL (y 590 en 2025, 762 en 2024)
#   4. Empresas 2024-2025: verificar si CCDD en USOSTIERRA permite recuperar 100% CCDD
# ==============================================================================

library(DBI)
library(duckdb)
library(data.table)

pq14 <- gsub("'", "''", normalizePath("diagnosticos/cache/raw_2014_2024_diag.parquet", winslash = "/", mustWork = TRUE))
pq25 <- gsub("'", "''", normalizePath("diagnosticos/cache/raw_2025_diag.parquet", winslash = "/", mustWork = TRUE))

con <- dbConnect(duckdb(), dbdir = ":memory:")
on.exit(try(dbDisconnect(con, shutdown = TRUE), silent = TRUE), add = TRUE)
dbExecute(con, "PRAGMA threads=2;")
dbExecute(con, "PRAGMA memory_limit='3GB';")
dbExecute(con, "SET preserve_insertion_order=false;")
dbExecute(con, "CREATE OR REPLACE MACRO num(x) AS TRY_CAST(NULLIF(TRIM(CAST(x AS VARCHAR)), '') AS DOUBLE);")
dbExecute(con, sprintf("CREATE TEMP VIEW v_raw AS SELECT *, CAST(num(ANIO) AS INTEGER) AS ANIO_INT FROM read_parquet(['%s', '%s']);", pq14, pq25))

cat("=== 1. DIAGNOSTICO 2021: MUESTRA DE LLAVES Y CONFLICTOS FACTOR ===\n")
print(dbGetQuery(con, "
  SELECT
    COUNT(*) AS n_filas,
    COUNT(DISTINCT CONCAT(COALESCE(CCDD,''),'|',COALESCE(CCPP,''),'|',COALESCE(CCDI,''),'|',COALESCE(CONGLOMERADO,''),'|',COALESCE(NSELUA,''),'|',COALESCE(UA,''))) AS uas_raw_str,
    COUNT(DISTINCT CONCAT(CAST(ROUND(num(CCDD)) AS VARCHAR),'|',CAST(ROUND(num(CCPP)) AS VARCHAR),'|',CAST(ROUND(num(CCDI)) AS VARCHAR),'|',CAST(ROUND(num(CONGLOMERADO)) AS VARCHAR),'|',CAST(ROUND(num(NSELUA)) AS VARCHAR),'|',CAST(ROUND(num(UA)) AS VARCHAR))) AS uas_num_norm,
    COUNT(DISTINCT CONCAT(COALESCE(CONGLOMERADO,''),'|',COALESCE(NSELUA,''),'|',COALESCE(UA,''))) AS uas_cong_nsel_ua,
    COUNT(DISTINCT CONCAT(COALESCE(CONGLOMERADO,''),'|',COALESCE(NSELUA,''))) AS uas_cong_nsel
  FROM v_raw WHERE ANIO_INT = 2021;
"))

cat("\nEjemplos de conflicto de FACTOR en 2021 (primeras 12 filas de 3 UAs):\n")
print(dbGetQuery(con, "
  WITH c21 AS (
    SELECT CCDD, CCPP, CCDI, CONGLOMERADO, NSELUA, UA
    FROM v_raw WHERE ANIO_INT = 2021 AND num(FACTOR) > 0
    GROUP BY 1,2,3,4,5,6
    HAVING COUNT(DISTINCT ROUND(num(FACTOR), 6)) > 1
    LIMIT 3
  )
  SELECT r.CCDD, r.CONGLOMERADO, r.NSELUA, r.UA, r.RESFIN, r.FACTOR,
         r.P103 IS NOT NULL AS has_p103, r.P204_TIPO IS NOT NULL AS has_p204,
         r.P1103 IS NOT NULL AS has_p1103, r.P701 IS NOT NULL AS has_p701,
         r.P1001A_TOTAL IS NOT NULL AS has_p1001
  FROM v_raw r
  INNER JOIN c21 c USING (CCDD, CCPP, CCDI, CONGLOMERADO, NSELUA, UA)
  WHERE r.ANIO_INT = 2021
  ORDER BY r.CONGLOMERADO, r.NSELUA, r.UA, r.FACTOR
  LIMIT 25;
"))

cat("\n=== 2. CONFLICTOS DE FACTOR_PRODUCTOR EN 2023-2025 BAJO MULTIPLES LLAVES ===\n")
k_tests <- list(
  "ANIO|NSEGM|ID_PROD|UA" = "CONCAT(ANIO_INT,'|',COALESCE(NSEGM,CONGLOMERADO,'NA'),'|',COALESCE(ID_PROD,NSELUA,'NA'),'|',COALESCE(UA,'NA'))",
  "ANIO|CCDD|CCPP|CCDI|NSEGM|ID_PROD|UA" = "CONCAT(ANIO_INT,'|',COALESCE(CCDD,'NA'),'|',COALESCE(CCPP,'NA'),'|',COALESCE(CCDI,'NA'),'|',COALESCE(NSEGM,CONGLOMERADO,'NA'),'|',COALESCE(ID_PROD,NSELUA,'NA'),'|',COALESCE(UA,'NA'))",
  "ANIO|NSEGM|UA (SIN ID_PROD)" = "CONCAT(ANIO_INT,'|',COALESCE(NSEGM,CONGLOMERADO,'NA'),'|',COALESCE(UA,'NA'))",
  "ANIO|CCDD|CCPP|CCDI|NSEGM|UA (SIN ID_PROD)" = "CONCAT(ANIO_INT,'|',COALESCE(CCDD,'NA'),'|',COALESCE(CCPP,'NA'),'|',COALESCE(CCDI,'NA'),'|',COALESCE(NSEGM,CONGLOMERADO,'NA'),'|',COALESCE(UA,'NA'))",
  "ANIO|NSEGM|ID_PROD (SIN UA)" = "CONCAT(ANIO_INT,'|',COALESCE(NSEGM,CONGLOMERADO,'NA'),'|',COALESCE(ID_PROD,NSELUA,'NA'))"
)
res_k <- rbindlist(lapply(names(k_tests), function(nm) {
  expr <- k_tests[[nm]]
  dt <- as.data.table(dbGetQuery(con, sprintf("
    WITH t AS (
      SELECT ANIO_INT AS anio, %s AS k,
             COUNT(DISTINCT ROUND(num(COALESCE(FACTOR_PRODUCTOR, FACTOR)), 6)) AS nf,
             MIN(num(COALESCE(FACTOR_PRODUCTOR, FACTOR))) AS fmin,
             MAX(num(COALESCE(FACTOR_PRODUCTOR, FACTOR))) AS fmax
      FROM v_raw
      WHERE ANIO_INT >= 2021 AND num(COALESCE(FACTOR_PRODUCTOR, FACTOR)) > 0
      GROUP BY 1, 2
    )
    SELECT '%s' AS llave, anio, COUNT(*) AS n_llaves,
           SUM(CASE WHEN nf > 1 THEN 1 ELSE 0 END) AS n_conflictos,
           ROUND(MEDIAN(CASE WHEN nf > 1 THEN fmax / NULLIF(fmin,0) END), 4) AS ratio_p50,
           ROUND(MAX(CASE WHEN nf > 1 THEN fmax / NULLIF(fmin,0) END), 4) AS ratio_max
    FROM t GROUP BY 1, 2 ORDER BY 2;
  ", expr, nm)))
  dt
}))
print(res_k)
fwrite(res_k, "diagnosticos/salidas/t3_check12_conflictos_por_definicion_llave.csv")

# Desagregacion de conflictos bajo llave ANIO|NSEGM|UA (SIN ID_PROD) en 2023-2025 por MODULO_ORIGEN y RESFIN
conf_sin_id <- as.data.table(dbGetQuery(con, "
  WITH t AS (
    SELECT ANIO_INT AS anio, COALESCE(NSEGM, CONGLOMERADO) AS seg, UA,
           MIN(num(COALESCE(FACTOR_PRODUCTOR, FACTOR))) AS fmin,
           MAX(num(COALESCE(FACTOR_PRODUCTOR, FACTOR))) AS fmax
    FROM v_raw
    WHERE ANIO_INT >= 2023 AND num(FACTOR_PRODUCTOR) > 0
    GROUP BY 1, 2, 3
    HAVING COUNT(DISTINCT ROUND(num(FACTOR_PRODUCTOR), 6)) > 1
  )
  SELECT
    r.ANIO_INT AS anio,
    COALESCE(r.MODULO_ORIGEN, 'SIN_MOD') AS MODULO_ORIGEN,
    COALESCE(CAST(ROUND(num(r.RESFIN)) AS VARCHAR), 'NA') AS RESFIN,
    COUNT(*) AS n_filas,
    COUNT(DISTINCT CONCAT(COALESCE(r.NSEGM,r.CONGLOMERADO),'|',r.UA)) AS n_pares_seg_ua,
    ROUND(MEDIAN(t.fmax / NULLIF(t.fmin, 0)), 4) AS ratio_p50,
    ROUND(MAX(t.fmax / NULLIF(t.fmin, 0)), 4) AS ratio_max
  FROM v_raw r
  INNER JOIN t ON r.ANIO_INT = t.anio AND COALESCE(r.NSEGM,r.CONGLOMERADO) = t.seg AND r.UA = t.UA
  WHERE num(r.FACTOR_PRODUCTOR) > 0
  GROUP BY 1, 2, 3
  ORDER BY 1, 4 DESC;
"))
cat("\nDesagregacion conflictos FACTOR_PRODUCTOR bajo (NSEGM, UA) sin ID_PROD en 2023-2025 (top 20):\n")
print(conf_sin_id[1:min(20, .N)])
fwrite(conf_sin_id, "diagnosticos/salidas/t3_check12_conflictos_seg_ua_sin_idprod.csv")

# Tambien verificar si en 2025 hay conflicto entre FACTOR_PRODUCTOR y FACTOR_SUPERFICIE o dentro de CAP200AB/CARATULA con FACTOR_PRODUCTOR=0
cat("\nConteo de FACTOR_PRODUCTOR = 0 en 2023-2025 por anio, MODULO_ORIGEN y RESFIN:\n")
f0 <- as.data.table(dbGetQuery(con, "
  SELECT ANIO_INT AS anio, COALESCE(MODULO_ORIGEN, 'SIN_MOD') AS MODULO_ORIGEN,
         COALESCE(CAST(ROUND(num(RESFIN)) AS VARCHAR), 'NA') AS RESFIN,
         COUNT(*) AS n_filas_f0,
         COUNT(DISTINCT CONCAT(COALESCE(NSEGM,''),'|',COALESCE(ID_PROD,''),'|',COALESCE(UA,''))) AS n_uas_f0
  FROM v_raw
  WHERE ANIO_INT >= 2023 AND num(FACTOR_PRODUCTOR) = 0
  GROUP BY 1, 2, 3
  ORDER BY 1, 4 DESC;
"))
print(f0)
fwrite(f0, "diagnosticos/salidas/t3_check12_factor_productor_cero.csv")

cat("\n=== 3. POR QUE 2023 CAP200AB TIENE P105 NULL EN 96,179 FILAS (Y 762/590 EN 2024-2025) ===\n")
print(dbGetQuery(con, "
  SELECT ANIO_INT AS anio,
         CASE WHEN P105 IS NULL THEN 'P105_NULL' ELSE 'P105_OK' END AS est_p105,
         COUNT(*) AS n,
         COUNT(P111_1) AS con_p111_1_misma_fila,
         COUNT(P203) AS con_p203,
         COUNT(P204_COD) AS con_p204_cod,
         COUNT(P217_SUP_ha) AS con_p217,
         MIN(P105) AS p105_min, MAX(P105) AS p105_max
  FROM v_raw
  WHERE ANIO_INT >= 2023 AND ROUND(num(RESFIN)) = 1 AND ROUND(num(P204_TIPO)) IN (1,2,3)
    AND num(P219_EQUIV_KG) > 0 AND num(P219_EQUIV_KG) < 9999999
  GROUP BY 1, 2 ORDER BY 1, 2;
"))

cat("\n=== 4. EMPRESAS 2024-2025: RECUPERABILIDAD DE CCDD DESDE USOSTIERRA ===\n")
print(dbGetQuery(con, "
  WITH emp_ccdd AS (
    SELECT ANIO_INT AS anio, NSEGM, ID_PROD, UA,
           MIN(CCDD) AS ccdd_recup,
           COUNT(DISTINCT CCDD) AS n_ccdd_dist
    FROM v_raw
    WHERE ANIO_INT IN (2024, 2025) AND ROUND(num(CODIGO)) = 2 AND CCDD IS NOT NULL
    GROUP BY 1, 2, 3, 4
  ),
  emp_cult AS (
    SELECT ANIO_INT AS anio, NSEGM, ID_PROD, UA, CCDD
    FROM v_raw
    WHERE ANIO_INT IN (2024, 2025) AND ROUND(num(CODIGO)) = 2
      AND ROUND(num(RESFIN)) = 1 AND ROUND(num(P204_TIPO)) IN (1,2,3)
      AND num(P219_EQUIV_KG) > 0 AND num(P219_EQUIV_KG) < 9999999
  )
  SELECT c.anio,
         COUNT(*) AS total_cult_emp,
         SUM(CASE WHEN c.CCDD IS NOT NULL THEN 1 ELSE 0 END) AS ya_tiene_ccdd,
         SUM(CASE WHEN e.ccdd_recup IS NOT NULL THEN 1 ELSE 0 END) AS recuperable_via_usostierra,
         SUM(CASE WHEN e.n_ccdd_dist > 1 THEN 1 ELSE 0 END) AS con_multiples_ccdd_en_usostierra
  FROM emp_cult c
  LEFT JOIN emp_ccdd e USING (anio, NSEGM, ID_PROD, UA)
  GROUP BY 1 ORDER BY 1;
"))
