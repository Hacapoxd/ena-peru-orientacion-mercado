# ==============================================================================
# DIAGNOSTICO V4 - SCRIPT 33c: INSPECCION DE P115_COD (USOS 2023-25), P210 Y P118
# Solo R (DBI, duckdb, data.table, base R).
# ==============================================================================
library(DBI)
library(duckdb)
library(data.table)

con <- dbConnect(duckdb(), dbdir = ":memory:")
on.exit(try(dbDisconnect(con, shutdown = TRUE), silent = TRUE), add = TRUE)
dbExecute(con, "PRAGMA threads=2;")
dbExecute(con, "PRAGMA memory_limit='3GB';")
dbExecute(con, "CREATE OR REPLACE MACRO num(x) AS TRY_CAST(NULLIF(TRIM(CAST(x AS VARCHAR)), '') AS DOUBLE);")

p_c14  <- gsub("'", "''", normalizePath("diagnosticos/cache/raw_2014_2024_diag.parquet", winslash = "/", mustWork = TRUE))
p_c25  <- gsub("'", "''", normalizePath("diagnosticos/cache/raw_2025_diag.parquet", winslash = "/", mustWork = TRUE))
p_ex14 <- gsub("'", "''", normalizePath("diagnosticos/cache/v4_extra_14_24.parquet", winslash = "/", mustWork = TRUE))
p_ex25 <- gsub("'", "''", normalizePath("diagnosticos/cache/v4_extra_2025.parquet", winslash = "/", mustWork = TRUE))

dbExecute(con, sprintf("CREATE TEMP VIEW v_base AS SELECT *, CAST(num(ANIO) AS INTEGER) AS ANIO_INT FROM read_parquet(['%s','%s']) WHERE CAST(num(ANIO) AS INTEGER) >= 2015 AND CAST(num(CODIGO) AS INTEGER) = 1;", p_c14, p_c25))
dbExecute(con, sprintf("CREATE TEMP VIEW v_ex   AS SELECT *, CAST(num(ANIO) AS INTEGER) AS ANIO_INT FROM read_parquet(['%s','%s']) WHERE CAST(num(ANIO) AS INTEGER) >= 2015 AND CAST(num(CODIGO) AS INTEGER) = 1;", p_ex14, p_ex25))

cat("=== 1. P115_COD y P117_SUP_ha en 2023-2025 (TOP CODIGOS Y CODIGOS DE USO DE TIERRA) ===\n")
print(dbGetQuery(con, "
  SELECT ANIO_INT AS ANIO,
         CASE WHEN P115_COD IS NULL THEN 'NULL'
              WHEN LENGTH(TRIM(P115_COD)) <= 2 THEN CONCAT('SHORT_', TRIM(P115_COD))
              WHEN TRIM(P115_COD) LIKE '9%' THEN CONCAT('9XX_', TRIM(P115_COD))
              ELSE 'CULTIVO_COD' END AS grp_cod,
         COUNT(*) AS n,
         ROUND(SUM(num(P117_SUP_ha)), 1) AS sum_ha,
         ROUND(MEDIAN(num(P117_SUP_ha)), 3) AS med_ha
  FROM v_ex
  WHERE ANIO_INT >= 2023 AND P117_SUP_ha IS NOT NULL AND COALESCE(MODULO_ORIGEN, '') != 'USOSTIERRA'
  GROUP BY 1, 2 ORDER BY 1, 3 DESC;
"))

cat("\n=== 1b. TODOS LOS CODIGOS P115_COD CON FRECUENCIA > 5000 EN 2023-2025 ===\n")
print(dbGetQuery(con, "
  SELECT TRIM(P115_COD) AS p115_cod,
         SUM(CASE WHEN ANIO_INT=2023 THEN 1 ELSE 0 END) AS n23,
         SUM(CASE WHEN ANIO_INT=2024 THEN 1 ELSE 0 END) AS n24,
         SUM(CASE WHEN ANIO_INT=2025 THEN 1 ELSE 0 END) AS n25,
         ROUND(MEDIAN(num(P117_SUP_ha)), 3) AS med_ha,
         ROUND(MAX(num(P117_SUP_ha)), 1) AS max_ha
  FROM v_ex
  WHERE ANIO_INT >= 2023 AND P117_SUP_ha IS NOT NULL AND COALESCE(MODULO_ORIGEN, '') != 'USOSTIERRA'
  GROUP BY 1
  HAVING COUNT(*) > 5000
  ORDER BY (n23 + n24 + n25) DESC;
"))

cat("\n=== 1c. VERIFICAR QUE CODIGOS P115_COD SON USOS DE TIERRA EN DICCIONARIO 2025 TXT ===\n")
if (file.exists("data/raw/diccionarios_y_cuestionarios_2025_unificado.txt")) {
  txt <- readLines("data/raw/diccionarios_y_cuestionarios_2025_unificado.txt", warn = FALSE)
  idx <- grep("P115_COD|P115_TIPO|P117_SUP|P118_AREA|USOSTIERRA|SIN CULTIVO|MONTES Y", txt, ignore.case = TRUE)
  cat(sprintf("Hits en txt 2025: %d\n", length(idx)))
  if (length(idx) > 0) {
    sel <- unique(unlist(lapply(head(idx, 20), function(i) max(1, i-1):min(length(txt), i+3))))
    cat(paste(txt[head(sel, 80)], collapse = "\n"), "\n")
  }
}

cat("\n=== 2. POR QUE P210_SUP FUE MENOR QUE P217_SUP_ha? (COMP POR UM) ===\n")
print(dbGetQuery(con, "
  WITH b AS (
    SELECT ANIO_INT, CCDD, CCPP, CCDI, COALESCE(NSEGM, CONGLOMERADO) AS SEG, COALESCE(ID_PROD, NSELUA) AS PROD, UA,
           MAX(num(P104_UM)) AS um104,
           MAX(num(P104_EQUIV_1) + COALESCE(num(P104_EQUIV_2),0)/10000.0) AS eq104,
           SUM(num(P217_SUP_ha)) AS sum_p217_ha,
           SUM(num(P217_SUP_1) + COALESCE(num(P217_SUP_2),0)/1000.0) AS sum_p217_raw
    FROM v_base WHERE ANIO_INT IN (2022, 2023)
    GROUP BY 1,2,3,4,5,6,7
  ),
  e AS (
    SELECT ANIO_INT, CCDD, CCPP, CCDI, COALESCE(NSEGM, CONGLOMERADO) AS SEG, COALESCE(ID_PROD, NSELUA) AS PROD, UA,
           SUM(num(P210_SUP_1) + COALESCE(num(P210_SUP_2),0)/1000.0) AS sum_p210_raw
    FROM v_ex WHERE ANIO_INT IN (2022, 2023) AND P210_SUP_1 IS NOT NULL
    GROUP BY 1,2,3,4,5,6,7
  )
  SELECT b.ANIO_INT, b.um104, COUNT(*) AS n,
         ROUND(MEDIAN(b.sum_p217_ha), 3) AS med_p217_ha,
         ROUND(MEDIAN(b.sum_p217_raw), 3) AS med_p217_raw,
         ROUND(MEDIAN(e.sum_p210_raw), 3) AS med_p210_raw,
         ROUND(MEDIAN(e.sum_p210_raw * b.eq104), 3) AS med_p210_x_eq
  FROM b INNER JOIN e USING (ANIO_INT, CCDD, CCPP, CCDI, SEG, PROD, UA)
  WHERE b.um104 IS NOT NULL
  GROUP BY 1, 2 ORDER BY 1, 2;
"))

cat("\n=== 3. INSPECCION DE P118_AREA (2023-2024) vs P118_AREA_E/D (2025) ===\n")
print(dbGetQuery(con, "
  SELECT ANIO_INT,
         COUNT(*) AS n,
         ROUND(MIN(COALESCE(num(P118_AREA), num(P118_AREA_E))), 3) AS min_v,
         ROUND(MEDIAN(COALESCE(num(P118_AREA), num(P118_AREA_E))), 3) AS med_v,
         ROUND(QUANTILE_CONT(COALESCE(num(P118_AREA), num(P118_AREA_E)), 0.99), 2) AS p99_v,
         ROUND(MAX(COALESCE(num(P118_AREA), num(P118_AREA_E))), 1) AS max_v
  FROM v_ex
  WHERE ANIO_INT >= 2023 AND (P118_AREA IS NOT NULL OR P118_AREA_E IS NOT NULL)
  GROUP BY 1 ORDER BY 1;
"))
