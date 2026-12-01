# ==============================================================================
# DIAGNOSTICO V4 - SCRIPT 33a: VERIFICAR UNIDADES, DECIMALES Y DUPLICADOS
# Solo lectura sobre data/. Solo R (DBI, duckdb, data.table, base R).
# ==============================================================================
library(DBI)
library(duckdb)
library(data.table)

con <- dbConnect(duckdb(), dbdir = ":memory:")
on.exit(try(dbDisconnect(con, shutdown = TRUE), silent = TRUE), add = TRUE)
dbExecute(con, "PRAGMA threads=2;")
dbExecute(con, "PRAGMA memory_limit='3GB';")
dbExecute(con, "SET preserve_insertion_order=false;")
dbExecute(con, "CREATE OR REPLACE MACRO num(x) AS TRY_CAST(NULLIF(TRIM(CAST(x AS VARCHAR)), '') AS DOUBLE);")

p_c14  <- gsub("'", "''", normalizePath("diagnosticos/cache/raw_2014_2024_diag.parquet", winslash = "/", mustWork = TRUE))
p_c25  <- gsub("'", "''", normalizePath("diagnosticos/cache/raw_2025_diag.parquet", winslash = "/", mustWork = TRUE))
p_ex14 <- gsub("'", "''", normalizePath("diagnosticos/cache/v4_extra_14_24.parquet", winslash = "/", mustWork = TRUE))
p_ex25 <- gsub("'", "''", normalizePath("diagnosticos/cache/v4_extra_2025.parquet", winslash = "/", mustWork = TRUE))
p_mod  <- gsub("'", "''", normalizePath("data/processed/dataset_modelo_2015_2025.parquet", winslash = "/", mustWork = TRUE))

dbExecute(con, sprintf("CREATE TEMP VIEW v_base AS SELECT *, CAST(num(ANIO) AS INTEGER) AS ANIO_INT FROM read_parquet(['%s','%s']) WHERE CAST(num(ANIO) AS INTEGER) >= 2015;", p_c14, p_c25))
dbExecute(con, sprintf("CREATE TEMP VIEW v_ex   AS SELECT *, CAST(num(ANIO) AS INTEGER) AS ANIO_INT FROM read_parquet(['%s','%s']);", p_ex14, p_ex25))
dbExecute(con, sprintf("CREATE TEMP VIEW v_mod  AS SELECT * FROM read_parquet('%s');", p_mod))

cat("=== 1. VERIFICAR FORMULA P146: P146_SUP_ha vs (SUP_1 + SUP_2/1000)*(EQUIV_1 + EQUIV_2/10000) ===\n")
print(dbGetQuery(con, "
  SELECT ANIO_INT AS ANIO,
         COUNT(*) AS n_p146,
         SUM(CASE WHEN num(P146_UM) = 1 THEN 1 ELSE 0 END) AS um_1_ha,
         SUM(CASE WHEN num(P146_UM) = 2 THEN 1 ELSE 0 END) AS um_2_m2,
         SUM(CASE WHEN num(P146_UM) = 3 THEN 1 ELSE 0 END) AS um_3_otra,
         MAX(num(P146_SUP_2)) AS max_sup2,
         MAX(num(P146_EQUIV_2)) AS max_eq2,
         MEDIAN(num(P146_SUP_ha)) AS med_oficial,
         MEDIAN((num(P146_SUP_1) + COALESCE(num(P146_SUP_2),0)/1000.0) * (num(P146_EQUIV_1) + COALESCE(num(P146_EQUIV_2),0)/10000.0)) AS med_calc,
         MAX(ABS(num(P146_SUP_ha) - (num(P146_SUP_1) + COALESCE(num(P146_SUP_2),0)/1000.0) * (num(P146_EQUIV_1) + COALESCE(num(P146_EQUIV_2),0)/10000.0))) AS max_abs_diff,
         SUM(CASE WHEN ABS(num(P146_SUP_ha) - (num(P146_SUP_1) + COALESCE(num(P146_SUP_2),0)/1000.0) * (num(P146_EQUIV_1) + COALESCE(num(P146_EQUIV_2),0)/10000.0)) > 0.01 THEN 1 ELSE 0 END) AS n_diff_gt001
  FROM v_ex
  WHERE CAST(num(CODIGO) AS INTEGER) = 1 AND P146_SUP_ha IS NOT NULL
  GROUP BY 1 ORDER BY 1;
"))

cat("\n=== 2. INSPECCIONAR P144 vs P145 vs P146 vs P104 (EJEMPLOS Y RELACION) ===\n")
print(dbGetQuery(con, "
  SELECT ANIO_INT AS ANIO, P144, COUNT(*) AS n,
         SUM(CASE WHEN P145 IS NOT NULL THEN 1 ELSE 0 END) AS n_p145,
         SUM(CASE WHEN P146_SUP_ha IS NOT NULL THEN 1 ELSE 0 END) AS n_p146
  FROM v_ex
  WHERE CAST(num(CODIGO) AS INTEGER) = 1 AND P144 IS NOT NULL
  GROUP BY 1, 2 ORDER BY 1, 2;
"))

cat("\n=== 3. VERIFICAR P147_SUP_ha vs P105_SUP_ha EN 2023-2025 (MODULOS Y DUPLICADOS) ===\n")
print(dbGetQuery(con, "
  SELECT ANIO_INT AS ANIO, MODULO_ORIGEN,
         COUNT(*) AS n_filas,
         SUM(CASE WHEN P147_SUP_ha IS NOT NULL THEN 1 ELSE 0 END) AS n_p147_ha,
         SUM(CASE WHEN P117_SUP_ha IS NOT NULL THEN 1 ELSE 0 END) AS n_p117_ha,
         SUM(CASE WHEN P118_AREA IS NOT NULL OR P118_AREA_E IS NOT NULL THEN 1 ELSE 0 END) AS n_p118,
         SUM(CASE WHEN P210_SUP_1 IS NOT NULL THEN 1 ELSE 0 END) AS n_p210
  FROM v_ex
  WHERE CAST(num(CODIGO) AS INTEGER) = 1 AND ANIO_INT >= 2023
  GROUP BY 1, 2 ORDER BY 1, 2;
"))

cat("\n=== 4. VERIFICAR UNIDADES Y DECIMALES DE P1206..P1215 Y P210 EN 2015-2022 ===\n")
print(dbGetQuery(con, "
  SELECT ANIO_INT AS ANIO,
         MAX(num(P1208_SUP_2)) AS max_1208_d,
         MAX(num(P1209_SUP_2)) AS max_1209_d,
         MAX(num(P1210_SUP_2)) AS max_1210_d,
         MAX(num(P210_SUP_2)) AS max_210_d,
         MEDIAN(num(P1208_SUP_1) + COALESCE(num(P1208_SUP_2),0)/1000.0) AS med_1208_raw,
         MEDIAN(num(P1213_SUP_1) + COALESCE(num(P1213_SUP_2),0)/1000.0) AS med_1213_raw
  FROM v_ex
  WHERE CAST(num(CODIGO) AS INTEGER) = 1 AND ANIO_INT <= 2022
  GROUP BY 1 ORDER BY 1;
"))

cat("\n=== 5. VERIFICAR SI P1208..P1215 ESTAN EN HA O EN UNIDAD P1202_UM (2015 Y 2022) ===\n")
print(dbGetQuery(con, "
  WITH p12 AS (
    SELECT ANIO_INT, CCDD, CCPP, CCDI, COALESCE(NSEGM, CONGLOMERADO) AS SEG, COALESCE(ID_PROD, NSELUA) AS PROD, UA,
           MAX(num(P1202_UM)) AS um1202,
           MAX((num(P1202_ENT) + COALESCE(num(P1202_DEC),0)/1000.0) * (num(P1202_EQUIV_1) + COALESCE(num(P1202_EQUIV_2),0)/10000.0)) AS sup1202_ha,
           MAX(num(P1202_ENT) + COALESCE(num(P1202_DEC),0)/1000.0) AS sup1202_orig,
           SUM(num(P1215_SUP_1) + COALESCE(num(P1215_SUP_2),0)/1000.0) AS sum_1215,
           SUM(num(P1215_SUP_1_HEC) + COALESCE(num(P1215_SUP_2_HEC),0)/1000.0) AS sum_1215_hec
    FROM v_base
    WHERE CAST(num(CODIGO) AS INTEGER) = 1 AND ANIO_INT IN (2015, 2022)
    GROUP BY 1,2,3,4,5,6,7
  ),
  u12 AS (
    SELECT ANIO_INT, CCDD, CCPP, CCDI, COALESCE(NSEGM, CONGLOMERADO) AS SEG, COALESCE(ID_PROD, NSELUA) AS PROD, UA,
           SUM(COALESCE(num(P1208_SUP_1) + COALESCE(num(P1208_SUP_2),0)/1000.0, 0) +
               COALESCE(num(P1209_SUP_1) + COALESCE(num(P1209_SUP_2),0)/1000.0, 0) +
               COALESCE(num(P1210_SUP_1) + COALESCE(num(P1210_SUP_2),0)/1000.0, 0) +
               COALESCE(num(P1211_SUP_1) + COALESCE(num(P1211_SUP_2),0)/1000.0, 0) +
               COALESCE(num(P1212_SUP_1) + COALESCE(num(P1212_SUP_2),0)/1000.0, 0) +
               COALESCE(num(P1213_SUP_1) + COALESCE(num(P1213_SUP_2),0)/1000.0, 0) +
               COALESCE(num(P1214_SUP_1) + COALESCE(num(P1214_SUP_2),0)/1000.0, 0)) AS sum_usos
    FROM v_ex
    WHERE CAST(num(CODIGO) AS INTEGER) = 1 AND ANIO_INT IN (2015, 2022)
    GROUP BY 1,2,3,4,5,6,7
  )
  SELECT p.ANIO_INT, p.um1202, COUNT(*) AS n,
         ROUND(MEDIAN(p.sup1202_ha), 3) AS med_1202_ha,
         ROUND(MEDIAN(p.sup1202_orig), 3) AS med_1202_orig,
         ROUND(MEDIAN(p.sum_1215), 3) AS med_1215,
         ROUND(MEDIAN(p.sum_1215_hec), 3) AS med_1215_hec,
         ROUND(MEDIAN(u.sum_usos), 3) AS med_usos_sin_conv
  FROM p12 p LEFT JOIN u12 u USING (ANIO_INT, CCDD, CCPP, CCDI, SEG, PROD, UA)
  WHERE p.um1202 IS NOT NULL
  GROUP BY 1, 2 ORDER BY 1, 2;
"))

cat("\n=== 6. VERIFICAR P105_SUP_ha Y P1206_SUP_1 UNIDADES (UM != 1) ===\n")
print(dbGetQuery(con, "
  WITH u104 AS (
    SELECT ANIO_INT, CCDD, CCPP, CCDI, COALESCE(NSEGM, CONGLOMERADO) AS SEG, COALESCE(ID_PROD, NSELUA) AS PROD, UA,
           MAX(num(P104_UM)) AS um104,
           MAX(num(P104_SUP_ha)) AS p104_ha,
           MAX(num(P1202_UM)) AS um1202,
           MAX((num(P1202_ENT) + COALESCE(num(P1202_DEC),0)/1000.0) * (num(P1202_EQUIV_1) + COALESCE(num(P1202_EQUIV_2),0)/10000.0)) AS p1202_ha,
           SUM(num(P105_SUP_ha)) AS sum_p105_ha,
           SUM(num(P105_SUP_1) + COALESCE(num(P105_SUP_2),0)/1000.0) AS sum_p105_orig,
           SUM(num(P1206_SUP_1) + COALESCE(num(P1206_SUP_2),0)/1000.0) AS sum_p1206_raw
    FROM v_base
    WHERE CAST(num(CODIGO) AS INTEGER) = 1 AND ANIO_INT IN (2015, 2018, 2022, 2023)
    GROUP BY 1,2,3,4,5,6,7
  )
  SELECT ANIO_INT, COALESCE(um104, um1202) AS um, COUNT(*) AS n,
         ROUND(MEDIAN(p104_ha), 3) AS med_p104_ha,
         ROUND(MEDIAN(p1202_ha), 3) AS med_p1202_ha,
         ROUND(MEDIAN(sum_p105_ha), 3) AS med_sum_p105_ha,
         ROUND(MEDIAN(sum_p105_orig), 3) AS med_sum_p105_orig,
         ROUND(MEDIAN(sum_p1206_raw), 3) AS med_sum_p1206_raw
  FROM u104
  WHERE COALESCE(um104, um1202) IS NOT NULL
  GROUP BY 1, 2 ORDER BY 1, 2;
"))
