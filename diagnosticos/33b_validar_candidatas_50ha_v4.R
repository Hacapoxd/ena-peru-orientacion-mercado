# ==============================================================================
# DIAGNOSTICO V4 - SCRIPT 33b: VALIDACION DE TODAS LAS CANDIDATAS DE SUPERFICIE (TAREA 1)
# Evalua TODAS las candidatas en el universo base (CODIGO=1, RESFIN=1, CAP200AB validos)
# con llave normalizada de UA (corrige ceros a la izquierda en 2021).
# Solo lectura sobre data/. Solo R (DBI, duckdb, data.table, base R).
# ==============================================================================
library(DBI)
library(duckdb)
library(data.table)

t0 <- Sys.time()
con <- dbConnect(duckdb(), dbdir = ":memory:")
on.exit(try(dbDisconnect(con, shutdown = TRUE), silent = TRUE), add = TRUE)
dbExecute(con, "PRAGMA threads=2;")
dbExecute(con, "PRAGMA memory_limit='3GB';")
dbExecute(con, "SET preserve_insertion_order=false;")
dbExecute(con, "CREATE OR REPLACE MACRO num(x) AS TRY_CAST(NULLIF(TRIM(CAST(x AS VARCHAR)), '') AS DOUBLE);")
dbExecute(con, "CREATE OR REPLACE MACRO norm_ua(x) AS COALESCE(CAST(TRY_CAST(NULLIF(TRIM(CAST(x AS VARCHAR)), '') AS BIGINT) AS VARCHAR), NULLIF(TRIM(CAST(x AS VARCHAR)), ''), 'NA');")

p_c14  <- gsub("'", "''", normalizePath("diagnosticos/cache/raw_2014_2024_diag.parquet", winslash = "/", mustWork = TRUE))
p_c25  <- gsub("'", "''", normalizePath("diagnosticos/cache/raw_2025_diag.parquet", winslash = "/", mustWork = TRUE))
p_ex14 <- gsub("'", "''", normalizePath("diagnosticos/cache/v4_extra_14_24.parquet", winslash = "/", mustWork = TRUE))
p_ex25 <- gsub("'", "''", normalizePath("diagnosticos/cache/v4_extra_2025.parquet", winslash = "/", mustWork = TRUE))
p_mod  <- gsub("'", "''", normalizePath("data/processed/dataset_modelo_2015_2025.parquet", winslash = "/", mustWork = TRUE))

# 1. Universo base desde dataset_modelo_2015_2025.parquet (CODIGO = 1)
# Nota: Construimos LLAVE_NORM normalizando el ultimo segmento (UA) de LLAVE_UA
dbExecute(con, sprintf("
  CREATE TEMP TABLE tmp_mod AS
  SELECT
    *,
    -- Extraer prefijo hasta el ultimo '_' y normalizar UA al final
    CONCAT(
      SUBSTR(LLAVE_UA, 1, LENGTH(LLAVE_UA) - LENGTH(SPLIT_PART(REVERSE(LLAVE_UA), '_', 1))),
      norm_ua(REVERSE(SPLIT_PART(REVERSE(LLAVE_UA), '_', 1)))
    ) AS LLAVE_NORM
  FROM read_parquet('%s')
  WHERE CODIGO = 1;
", p_mod))

# Verificar unicidad y resumen del universo base
cat("=== UNIVERSO BASE (dataset_modelo CODIGO=1) ===\n")
print(dbGetQuery(con, "
  SELECT ANIO, COUNT(*) AS n_filas,
         COUNT(DISTINCT LLAVE_UA) AS n_ua_raw,
         COUNT(DISTINCT LLAVE_NORM) AS n_ua_norm,
         SUM(CASE WHEN P104_SUP_ha IS NULL THEN 1 ELSE 0 END) AS na_p104_mod,
         SUM(CASE WHEN P217_SUP_ha IS NULL THEN 1 ELSE 0 END) AS na_p217_mod
  FROM tmp_mod GROUP BY 1 ORDER BY 1;
"))

# Tabla de UAs del universo base (1 fila por UA normalizada)
dbExecute(con, "
  CREATE TEMP TABLE tmp_ua_univ AS
  SELECT
    ANIO,
    LLAVE_NORM,
    COUNT(*) AS n_cultivos,
    MIN(P104_SUP_ha) AS C01_P104_PARQUET,
    SUM(P217_SUP_ha) AS C07_SUM_P217_COSECHADA
  FROM tmp_mod
  GROUP BY 1, 2;
")

# 2. Agregar variables base desde raw_*_diag.parquet (solo CODIGO=1, 2015-2025)
dbExecute(con, sprintf("
  CREATE TEMP VIEW v_base AS
  SELECT
    *,
    CAST(num(ANIO) AS INTEGER) AS ANIO_INT,
    CONCAT(
      CAST(CAST(num(ANIO) AS INTEGER) AS VARCHAR), '_',
      COALESCE(CCDD, 'NA'), '_', COALESCE(CCPP, 'NA'), '_', COALESCE(CCDI, 'NA'), '_',
      COALESCE(NSEGM, CONGLOMERADO, 'NA'), '_', COALESCE(ID_PROD, NSELUA, 'NA'), '_',
      norm_ua(UA)
    ) AS LLAVE_NORM
  FROM read_parquet(['%s', '%s'])
  WHERE CAST(num(ANIO) AS INTEGER) >= 2015
    AND CAST(num(CODIGO) AS INTEGER) = 1;
", p_c14, p_c25))

dbExecute(con, sprintf("
  CREATE TEMP VIEW v_ex AS
  SELECT
    *,
    CAST(num(ANIO) AS INTEGER) AS ANIO_INT,
    CONCAT(
      CAST(CAST(num(ANIO) AS INTEGER) AS VARCHAR), '_',
      COALESCE(CCDD, 'NA'), '_', COALESCE(CCPP, 'NA'), '_', COALESCE(CCDI, 'NA'), '_',
      COALESCE(NSEGM, CONGLOMERADO, 'NA'), '_', COALESCE(ID_PROD, NSELUA, 'NA'), '_',
      norm_ua(UA)
    ) AS LLAVE_NORM
  FROM read_parquet(['%s', '%s'])
  WHERE CAST(num(ANIO) AS INTEGER) >= 2015
    AND CAST(num(CODIGO) AS INTEGER) = 1;
", p_ex14, p_ex25))

# Perfil base por UA (P104 limpio, P1202 actual, P105 suma parcelas, P1206 cultivada actual)
dbExecute(con, "
  CREATE TEMP TABLE tmp_raw_base_ua AS
  SELECT
    ANIO_INT AS ANIO,
    LLAVE_NORM,
    -- Equivalencias oficiales separadas (sin contaminacion entre P104 y P1202)
    MAX(CASE WHEN P104_EQUIV_1 IS NOT NULL THEN num(P104_EQUIV_1) + COALESCE(num(P104_EQUIV_2), 0.0)/10000.0 END) AS eq_p104,
    MAX(CASE WHEN P1202_EQUIV_1 IS NOT NULL THEN num(P1202_EQUIV_1) + COALESCE(num(P1202_EQUIV_2), 0.0)/10000.0 END) AS eq_p1202,
    -- P104 oficial
    MIN(CASE WHEN num(P104_SUP_ha) >= 0 THEN num(P104_SUP_ha) END) AS p104_oficial,
    -- P104 reconstruido desde P104_SUP_1/2 (2015-22) o P104_ENT/DEC (2023-25)
    MIN(
      CASE WHEN COALESCE(P104_ENT, P104_SUP_1) IS NOT NULL AND P104_EQUIV_1 IS NOT NULL THEN
        (num(COALESCE(P104_ENT, P104_SUP_1)) + COALESCE(num(COALESCE(P104_DEC, P104_SUP_2)), 0.0)/1000.0) *
        (num(P104_EQUIV_1) + COALESCE(num(P104_EQUIV_2), 0.0)/10000.0)
      END
    ) AS p104_calc,
    -- P1202 actual (Cap. 1200A, 2015-2022)
    MIN(
      CASE WHEN P1202_ENT IS NOT NULL AND P1202_EQUIV_1 IS NOT NULL THEN
        (num(P1202_ENT) + COALESCE(num(P1202_DEC), 0.0)/1000.0) *
        (num(P1202_EQUIV_1) + COALESCE(num(P1202_EQUIV_2), 0.0)/10000.0)
      END
    ) AS C04_P1202_ACTUAL,
    -- Suma de parcelas P105_SUP_ha (2016-2025) y P105_SUP_1/2 en unidad declarada (2015)
    SUM(CASE WHEN num(P105_SUP_ha) >= 0 THEN num(P105_SUP_ha) END) AS sum_p105_ha_of,
    SUM(CASE WHEN P105_SUP_1 IS NOT NULL THEN num(P105_SUP_1) + COALESCE(num(P105_SUP_2), 0.0)/1000.0 END) AS sum_p105_orig,
    -- Suma P1206 (cultivos instalados actualmente en Cap. 1200A, 2015-2022, en unidad P1202_UM)
    SUM(CASE WHEN P1206_SUP_1 IS NOT NULL THEN num(P1206_SUP_1) + COALESCE(num(P1206_SUP_2), 0.0)/1000.0 END) AS sum_p1206_orig
  FROM v_base
  GROUP BY 1, 2;
")

# Perfil extra por UA (P146, P147, P117, P118, P210, P1208..P1214)
dbExecute(con, "
  CREATE TEMP TABLE tmp_raw_ex_ua AS
  SELECT
    ANIO_INT AS ANIO,
    LLAVE_NORM,
    MIN(CASE WHEN num(P146_SUP_ha) >= 0 THEN num(P146_SUP_ha) END) AS C12_P146_ADIC,
    SUM(CASE WHEN num(P147_SUP_ha) >= 0 THEN num(P147_SUP_ha) END) AS C06_SUM_P147_PARC12M,
    -- P117_SUP_ha: excluir USOSTIERRA en 2025 para evitar doble conteo (403,585 x 2)
    SUM(CASE WHEN num(P117_SUP_ha) >= 0 AND COALESCE(MODULO_ORIGEN, '') != 'USOSTIERRA' THEN num(P117_SUP_ha) END) AS C09b_P117_CULT_ACT,
    -- P118_AREA (dibujada en lote, 2023-2024: P118_AREA; 2025: P118_AREA_E + P118_AREA_D/1000)
    SUM(CASE
      WHEN P118_AREA IS NOT NULL AND num(P118_AREA) >= 0 THEN num(P118_AREA)
      WHEN P118_AREA_E IS NOT NULL THEN num(P118_AREA_E) + COALESCE(num(P118_AREA_D), 0.0)/1000.0
    END) AS C11_SUM_P118_DIB,
    -- P210 (superficie sembrada 12m en unidad P104_UM)
    SUM(CASE WHEN P210_SUP_1 IS NOT NULL THEN num(P210_SUP_1) + COALESCE(num(P210_SUP_2), 0.0)/1000.0 END) AS sum_p210_orig,
    -- P1208 + P1209 + P1210 (superficie agricola sin cultivo/descanso Cap. 1200A, 2015-2022, en unidad P1202_UM)
    SUM(CASE WHEN P1208_SUP_1 IS NOT NULL OR P1209_SUP_1 IS NOT NULL OR P1210_SUP_1 IS NOT NULL THEN
      COALESCE(num(P1208_SUP_1) + COALESCE(num(P1208_SUP_2), 0.0)/1000.0, 0.0) +
      COALESCE(num(P1209_SUP_1) + COALESCE(num(P1209_SUP_2), 0.0)/1000.0, 0.0) +
      COALESCE(num(P1210_SUP_1) + COALESCE(num(P1210_SUP_2), 0.0)/1000.0, 0.0)
    END) AS sum_p1208_1210_orig,
    -- P1211..P1214E (no agricola: pastos naturales, bosques, infraestructura, otros usos, en unidad P1202_UM)
    SUM(CASE WHEN P1211_SUP_1 IS NOT NULL OR P1212_SUP_1 IS NOT NULL OR P1213_SUP_1 IS NOT NULL OR P1214_SUP_1 IS NOT NULL THEN
      COALESCE(num(P1211_SUP_1) + COALESCE(num(P1211_SUP_2), 0.0)/1000.0, 0.0) +
      COALESCE(num(P1212_SUP_1) + COALESCE(num(P1212_SUP_2), 0.0)/1000.0, 0.0) +
      COALESCE(num(P1213_SUP_1) + COALESCE(num(P1213_SUP_2), 0.0)/1000.0, 0.0) +
      COALESCE(num(P1214_SUP_1) + COALESCE(num(P1214_SUP_2), 0.0)/1000.0, 0.0) +
      COALESCE(num(P1214A_SUP_1) + COALESCE(num(P1214A_SUP_2), 0.0)/1000.0, 0.0) +
      COALESCE(num(P1214B_SUP_1) + COALESCE(num(P1214B_SUP_2), 0.0)/1000.0, 0.0) +
      COALESCE(num(P1214C_SUP_1) + COALESCE(num(P1214C_SUP_2), 0.0)/1000.0, 0.0) +
      COALESCE(num(P1214D_SUP_1) + COALESCE(num(P1214D_SUP_2), 0.0)/1000.0, 0.0) +
      COALESCE(num(P1214E_SUP_1) + COALESCE(num(P1214E_SUP_2), 0.0)/1000.0, 0.0)
    END) AS sum_noagri_orig
  FROM v_ex
  GROUP BY 1, 2;
")

# Unir todas las candidatas sobre el universo base de UAs
dbExecute(con, "
  CREATE TEMP TABLE tmp_all_cand AS
  SELECT
    u.ANIO,
    u.LLAVE_NORM,
    u.n_cultivos,
    u.C01_P104_PARQUET,
    COALESCE(b.p104_oficial, b.p104_calc, b.C04_P1202_ACTUAL) AS C02_P104_RAW_LIMPIO,
    CASE WHEN COALESCE(b.p104_oficial, b.p104_calc, b.C04_P1202_ACTUAL) IS NOT NULL
         THEN COALESCE(b.p104_oficial, b.p104_calc, b.C04_P1202_ACTUAL) + COALESCE(e.C12_P146_ADIC, 0.0)
    END AS C03_P104_MAS_P146,
    b.C04_P1202_ACTUAL,
    COALESCE(b.sum_p105_ha_of, b.sum_p105_orig * COALESCE(b.eq_p104, b.eq_p1202)) AS C05_SUM_P105_PARC,
    e.C06_SUM_P147_PARC12M,
    u.C07_SUM_P217_COSECHADA,
    e.sum_p210_orig * COALESCE(b.eq_p104, b.eq_p1202) AS C08_SUM_P210_SEMBRADA,
    b.sum_p1206_orig * b.eq_p1202 AS C09a_P1206_CULT_ACT,
    e.C09b_P117_CULT_ACT,
    CASE WHEN u.ANIO <= 2022 THEN b.sum_p1206_orig * b.eq_p1202 ELSE e.C09b_P117_CULT_ACT END AS C09_CULT_ACT_ARM,
    CASE WHEN u.ANIO <= 2022 AND (b.sum_p1206_orig IS NOT NULL OR e.sum_p1208_1210_orig IS NOT NULL)
         THEN (COALESCE(b.sum_p1206_orig, 0.0) + COALESCE(e.sum_p1208_1210_orig, 0.0)) * b.eq_p1202
    END AS C10_SUP_AGRI_USOS_1200A,
    e.C11_SUM_P118_DIB,
    e.C12_P146_ADIC,
    e.sum_noagri_orig * b.eq_p1202 AS aux_noagri_ha
  FROM tmp_ua_univ u
  LEFT JOIN tmp_raw_base_ua b USING (ANIO, LLAVE_NORM)
  LEFT JOIN tmp_raw_ex_ua   e USING (ANIO, LLAVE_NORM);
")

# Evaluar TODAS las candidatas por anio
cands <- c("C01_P104_PARQUET", "C02_P104_RAW_LIMPIO", "C03_P104_MAS_P146", "C04_P1202_ACTUAL",
           "C05_SUM_P105_PARC", "C06_SUM_P147_PARC12M", "C07_SUM_P217_COSECHADA",
           "C08_SUM_P210_SEMBRADA", "C09a_P1206_CULT_ACT", "C09b_P117_CULT_ACT",
           "C09_CULT_ACT_ARM", "C10_SUP_AGRI_USOS_1200A", "C11_SUM_P118_DIB", "C12_P146_ADIC")

res_list <- lapply(cands, function(cn) {
  as.data.table(dbGetQuery(con, sprintf("
    SELECT
      '%s' AS candidata,
      ANIO,
      COUNT(*) AS n_ua_univ,
      SUM(CASE WHEN \"%s\" IS NOT NULL THEN 1 ELSE 0 END) AS n_ua_valid,
      ROUND(100.0 * SUM(CASE WHEN \"%s\" IS NOT NULL THEN 1 ELSE 0 END) / COUNT(*), 2) AS pct_cob_ua,
      SUM(CASE WHEN \"%s\" > 50.0 THEN 1 ELSE 0 END) AS n_ua_gt50,
      ROUND(100.0 * SUM(CASE WHEN \"%s\" > 50.0 THEN 1 ELSE 0 END) / NULLIF(SUM(CASE WHEN \"%s\" IS NOT NULL THEN 1 ELSE 0 END), 0), 3) AS pct_ua_gt50,
      SUM(CASE WHEN \"%s\" > 50.0 THEN n_cultivos ELSE 0 END) AS n_filas_gt50,
      ROUND(100.0 * SUM(CASE WHEN \"%s\" > 50.0 THEN n_cultivos ELSE 0 END) / SUM(n_cultivos), 3) AS pct_filas_gt50,
      ROUND(MEDIAN(\"%s\"), 3) AS med_ha,
      ROUND(QUANTILE_CONT(\"%s\", 0.99), 2) AS p99_ha,
      ROUND(MAX(\"%s\"), 1) AS max_ha
    FROM tmp_all_cand
    GROUP BY ANIO
    ORDER BY ANIO;
  ", cn, cn, cn, cn, cn, cn, cn, cn, cn, cn, cn)))
})
dt_res <- rbindlist(res_list)

cat("\n=== RESUMEN VALIDACION 2015-2022 vs 2023-2025: N UA > 50 HA POR CANDIDATA ===\n")
w_gt50 <- dcast(dt_res, candidata ~ ANIO, value.var = "n_ua_gt50")
print(w_gt50, nrows = 30)

cat("\n=== % UA > 50 HA (SOBRE VALIDAS) POR CANDIDATA ===\n")
w_pct <- dcast(dt_res, candidata ~ ANIO, value.var = "pct_ua_gt50")
print(w_pct, nrows = 30)

cat("\n=== COBERTURA % UA VALIDAS POR CANDIDATA ===\n")
w_cob <- dcast(dt_res, candidata ~ ANIO, value.var = "pct_cob_ua")
print(w_cob, nrows = 30)

cat("\n=== INSPECCION DE UA CON P104 > 50 HA EN 2015-2022: ¿TIENEN >50 HA AGRICOLA O SON MONTES/BOSQUES/PASTOS? ===\n")
print(dbGetQuery(con, "
  SELECT ANIO,
         COUNT(*) AS n_ua_p104_gt50,
         ROUND(MEDIAN(C02_P104_RAW_LIMPIO), 1) AS med_p104,
         ROUND(MEDIAN(C07_SUM_P217_COSECHADA), 2) AS med_p217,
         ROUND(MEDIAN(C09a_P1206_CULT_ACT), 2) AS med_p1206_cult,
         ROUND(MEDIAN(C10_SUP_AGRI_USOS_1200A), 2) AS med_agri_1200a,
         ROUND(MEDIAN(aux_noagri_ha), 1) AS med_noagri_pastos_bosques,
         SUM(CASE WHEN C07_SUM_P217_COSECHADA > 50 THEN 1 ELSE 0 END) AS de_esos_p217_gt50,
         SUM(CASE WHEN C09a_P1206_CULT_ACT > 50 THEN 1 ELSE 0 END) AS de_esos_p1206_gt50,
         SUM(CASE WHEN C10_SUP_AGRI_USOS_1200A > 50 THEN 1 ELSE 0 END) AS de_esos_agri1200a_gt50
  FROM tmp_all_cand
  WHERE ANIO <= 2022 AND C02_P104_RAW_LIMPIO > 50
  GROUP BY 1 ORDER BY 1;
"))

cat("\n=== INSPECCION DE UA CON P104 > 50 HA EN 2023-2025: ¿CUANTA SUPERFICIE COSECHADA/SEMBRADA TIENEN? ===\n")
print(dbGetQuery(con, "
  SELECT ANIO,
         COUNT(*) AS n_ua_p104_gt50,
         ROUND(MEDIAN(C02_P104_RAW_LIMPIO), 1) AS med_p104,
         ROUND(MEDIAN(C07_SUM_P217_COSECHADA), 2) AS med_p217,
         ROUND(MEDIAN(C09b_P117_CULT_ACT), 2) AS med_p117_cult,
         SUM(CASE WHEN C07_SUM_P217_COSECHADA > 50 THEN 1 ELSE 0 END) AS de_esos_p217_gt50,
         SUM(CASE WHEN C09b_P117_CULT_ACT > 50 THEN 1 ELSE 0 END) AS de_esos_p117_gt50
  FROM tmp_all_cand
  WHERE ANIO >= 2023 AND C02_P104_RAW_LIMPIO > 50
  GROUP BY 1 ORDER BY 1;
"))

cat(sprintf("\nCompletado en %.1f s.\n", as.numeric(difftime(Sys.time(), t0, units = "secs"))))
