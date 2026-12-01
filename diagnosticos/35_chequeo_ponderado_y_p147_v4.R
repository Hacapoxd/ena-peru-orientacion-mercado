# ==============================================================================
# DIAGNOSTICO V4 - SCRIPT 35: CHEQUEO PONDERADO DEL SALTO 2022->2023 Y DISCREPANCIA P147
# Solo R (DBI, duckdb, data.table, base R).
# ==============================================================================
library(DBI); library(duckdb); library(data.table)

con <- dbConnect(duckdb(), dbdir = ":memory:")
on.exit(try(dbDisconnect(con, shutdown = TRUE), silent = TRUE), add = TRUE)
dbExecute(con, "PRAGMA threads=2; PRAGMA memory_limit='3GB';")
p_mod <- gsub("'", "''", normalizePath("data/processed/dataset_modelo_2015_2025.parquet", winslash = "/"))

dt <- as.data.table(dbGetQuery(con, sprintf("
  SELECT ANIO, LLAVE_UA, FACTOR_PRODUCTOR, P104_SUP_ha, P217_SUP_ha, PRODUCCION_KG
  FROM read_parquet('%s')
  WHERE CODIGO = 1 AND ANIO IN (2021, 2022, 2023, 2024, 2025);
", p_mod)))

w_med <- function(x, w) {
  ok <- !is.na(x) & !is.na(w) & w > 0
  x <- x[ok]; w <- w[ok]
  o <- order(x)
  x <- x[o]; w <- w[o]
  cw <- cumsum(w) / sum(w)
  x[which(cw >= 0.5)[1]]
}

cat("=== MEDIANAS NO PONDERADAS vs PONDERADAS POR FACTOR_PRODUCTOR (SIN FILTRO vs P104<=50) ===\n")
ua <- dt[, .(P104_SUP_ha = P104_SUP_ha[1], FAC = FACTOR_PRODUCTOR[1]), by = .(ANIO, LLAVE_UA)]
res_ua <- ua[, .(
  med_p104_ua_nopond       = round(median(P104_SUP_ha, na.rm = TRUE), 3),
  med_p104_ua_pond         = round(w_med(P104_SUP_ha, FAC), 3),
  med_p104_ua_nopond_le50  = round(median(P104_SUP_ha[P104_SUP_ha <= 50], na.rm = TRUE), 3),
  med_p104_ua_pond_le50    = round(w_med(P104_SUP_ha[P104_SUP_ha <= 50], FAC[P104_SUP_ha <= 50]), 3)
), by = ANIO][order(ANIO)]
print(res_ua)

res_fil <- dt[, .(
  med_p217_nopond = round(median(P217_SUP_ha, na.rm = TRUE), 3),
  med_p217_pond   = round(w_med(P217_SUP_ha, FACTOR_PRODUCTOR), 3),
  med_prod_nopond = round(median(PRODUCCION_KG, na.rm = TRUE), 1),
  med_prod_pond   = round(w_med(PRODUCCION_KG, FACTOR_PRODUCTOR), 1)
), by = ANIO][order(ANIO)]
print(res_fil)

cat("\n=== VERIFICAR POR QUE P104+P146 DIFIERE DE SUM(P147) EN 2023-2025 ===\n")
p_c14  <- gsub("'", "''", normalizePath("diagnosticos/cache/raw_2014_2024_diag.parquet", winslash = "/"))
p_c25  <- gsub("'", "''", normalizePath("diagnosticos/cache/raw_2025_diag.parquet", winslash = "/"))
p_ex14 <- gsub("'", "''", normalizePath("diagnosticos/cache/v4_extra_14_24.parquet", winslash = "/"))
p_ex25 <- gsub("'", "''", normalizePath("diagnosticos/cache/v4_extra_2025.parquet", winslash = "/"))
dbExecute(con, "CREATE MACRO num(x) AS TRY_CAST(NULLIF(TRIM(CAST(x AS VARCHAR)),'') AS DOUBLE);")
print(dbGetQuery(con, sprintf("
  WITH b AS (
    SELECT CAST(num(ANIO) AS INT) AS ANIO, CCDD, CCPP, CCDI, NSEGM, ID_PROD, UA,
           MIN(num(P104_SUP_ha)) AS p104
    FROM read_parquet(['%s','%s'])
    WHERE CAST(num(ANIO) AS INT) >= 2023 AND CAST(num(CODIGO) AS INT) = 1 AND P104_SUP_ha IS NOT NULL
    GROUP BY 1,2,3,4,5,6,7
  ),
  e AS (
    SELECT CAST(num(ANIO) AS INT) AS ANIO, CCDD, CCPP, CCDI, NSEGM, ID_PROD, UA,
           MIN(num(P146_SUP_ha)) AS p146,
           SUM(num(P147_SUP_ha)) AS sum_p147
    FROM read_parquet(['%s','%s'])
    WHERE CAST(num(ANIO) AS INT) >= 2023 AND CAST(num(CODIGO) AS INT) = 1
    GROUP BY 1,2,3,4,5,6,7
  )
  SELECT b.ANIO, COUNT(*) AS n_ua,
         SUM(CASE WHEN ABS((b.p104 + COALESCE(e.p146, 0)) - e.sum_p147) <= 0.01 THEN 1 ELSE 0 END) AS n_iguales_001,
         ROUND(100.0 * SUM(CASE WHEN ABS((b.p104 + COALESCE(e.p146, 0)) - e.sum_p147) <= 0.01 THEN 1 ELSE 0 END) / COUNT(*), 3) AS pct_iguales,
         SUM(CASE WHEN ABS((b.p104 + COALESCE(e.p146, 0)) - e.sum_p147) > 0.01 THEN 1 ELSE 0 END) AS n_diff_gt001,
         SUM(CASE WHEN e.p146 IS NOT NULL AND ABS((b.p104 + e.p146) - e.sum_p147) <= 0.01 THEN 1 ELSE 0 END) AS p144si_igual_suma,
         SUM(CASE WHEN e.p146 IS NOT NULL AND ABS(e.p146 - e.sum_p147) <= 0.01 THEN 1 ELSE 0 END) AS p144si_igual_solo_p146
  FROM b INNER JOIN e USING (ANIO, CCDD, CCPP, CCDI, NSEGM, ID_PROD, UA)
  GROUP BY 1 ORDER BY 1;
", p_c14, p_c25, p_ex14, p_ex25)))
