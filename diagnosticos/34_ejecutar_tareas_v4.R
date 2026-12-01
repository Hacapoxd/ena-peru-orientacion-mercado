# ==============================================================================
# DIAGNOSTICO V4 - SCRIPT 34: EJECUCION COMPLETA DE TAREAS 1, 2 Y 3
# Genera las 4 salidas oficiales en diagnosticos/salidas/:
#   - v4_01_candidatas_superficie.csv
#   - v4_02_mayores_50ha_por_anio.csv
#   - v4_03_impacto_filtro.csv
#   - v4_04_p146_p145.csv
# Solo lectura sobre data/. Solo R (DBI, duckdb, data.table, base R).
# ==============================================================================
library(DBI)
library(duckdb)
library(data.table)

t0 <- Sys.time()
dir.create("diagnosticos/salidas", showWarnings = FALSE, recursive = TRUE)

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
p_db   <- gsub("'", "''", normalizePath("data/processed/ENA_2015_2025.duckdb", winslash = "/", mustWork = TRUE))

# Verificar existencia de P145/P146 en DuckDB (READ_ONLY)
dbExecute(con, sprintf("ATTACH '%s' AS src_db (READ_ONLY);", p_db))
cols_db <- dbGetQuery(con, "DESCRIBE src_db.ena_2015_2025;")$column_name
cat("=== VERIFICACION P144/P145/P146/P147 EN DUCKDB (READ_ONLY) ===\n")
p14x_db <- cols_db[grepl("^P14[4-7]", cols_db)]
cat("Columnas P144-P147 en ENA_2015_2025.duckdb:", if (length(p14x_db) == 0) "NINGUNA (0)" else paste(p14x_db, collapse = ", "), "\n")

# 1. Universo base: dataset_modelo_2015_2025.parquet con CODIGO = 1 (RESFIN=1, CAP200AB validos)
dbExecute(con, sprintf("
  CREATE TEMP TABLE tmp_mod AS
  SELECT
    *,
    CONCAT(
      SUBSTR(LLAVE_UA, 1, LENGTH(LLAVE_UA) - LENGTH(SPLIT_PART(REVERSE(LLAVE_UA), '_', 1))),
      norm_ua(REVERSE(SPLIT_PART(REVERSE(LLAVE_UA), '_', 1)))
    ) AS LLAVE_NORM
  FROM read_parquet('%s')
  WHERE CODIGO = 1;
", p_mod))

# Verificar nulos/ceros de FACTOR_PRODUCTOR en universo base
cat("\n=== VERIFICACION FACTOR_PRODUCTOR EN UNIVERSO BASE (CODIGO=1) ===\n")
print(dbGetQuery(con, "
  SELECT ANIO, COUNT(*) AS n_filas,
         SUM(CASE WHEN FACTOR_PRODUCTOR IS NULL THEN 1 ELSE 0 END) AS na_fac,
         SUM(CASE WHEN FACTOR_PRODUCTOR <= 0 THEN 1 ELSE 0 END) AS le0_fac,
         ROUND(MIN(FACTOR_PRODUCTOR), 2) AS min_fac,
         ROUND(MEDIAN(FACTOR_PRODUCTOR), 2) AS med_fac
  FROM tmp_mod GROUP BY 1 ORDER BY 1;
"))

# Vistas de crudos (CODIGO = 1, ANIO >= 2015) con LLAVE_NORM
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

# Verificar por que P210 < P217 (por P204_TIPO)
cat("\n=== CHEQUEO RAPIDO: P210_SUP_1 vs P204_TIPO (2022-2023) ===\n")
print(dbGetQuery(con, "
  SELECT ANIO_INT AS ANIO,
         COUNT(*) AS n_p210_rows,
         SUM(CASE WHEN num(P210_SUP_1) = 0 AND COALESCE(num(P210_SUP_2),0) = 0 THEN 1 ELSE 0 END) AS n_p210_cero,
         ROUND(100.0 * SUM(CASE WHEN num(P210_SUP_1) = 0 AND COALESCE(num(P210_SUP_2),0) = 0 THEN 1 ELSE 0 END) / COUNT(*), 2) AS pct_p210_cero
  FROM v_ex
  WHERE P210_SUP_1 IS NOT NULL
  GROUP BY 1 ORDER BY 1;
"))

# 2. Construir tabla consolidada a nivel UA (1 fila por UA del universo base)
dbExecute(con, "
  CREATE TEMP TABLE tmp_ua_mod AS
  SELECT
    ANIO,
    LLAVE_NORM,
    COUNT(*) AS n_cultivos,
    MIN(P104_SUP_ha) AS C01_P104_PARQUET,
    SUM(P217_SUP_ha) AS C07_SUM_P217_COSECHADA,
    MIN(FACTOR_PRODUCTOR) AS FACTOR_MOD
  FROM tmp_mod
  GROUP BY 1, 2;
")

dbExecute(con, "
  CREATE TEMP TABLE tmp_ua_base AS
  SELECT
    ANIO_INT AS ANIO,
    LLAVE_NORM,
    MAX(CASE WHEN P104_EQUIV_1 IS NOT NULL THEN num(P104_EQUIV_1) + COALESCE(num(P104_EQUIV_2), 0.0)/10000.0 END) AS eq_p104,
    MAX(CASE WHEN P1202_EQUIV_1 IS NOT NULL THEN num(P1202_EQUIV_1) + COALESCE(num(P1202_EQUIV_2), 0.0)/10000.0 END) AS eq_p1202,
    MIN(CASE WHEN num(P104_SUP_ha) >= 0 THEN num(P104_SUP_ha) END) AS p104_of,
    MIN(CASE WHEN COALESCE(P104_ENT, P104_SUP_1) IS NOT NULL AND P104_EQUIV_1 IS NOT NULL THEN
      (num(COALESCE(P104_ENT, P104_SUP_1)) + COALESCE(num(COALESCE(P104_DEC, P104_SUP_2)), 0.0)/1000.0) *
      (num(P104_EQUIV_1) + COALESCE(num(P104_EQUIV_2), 0.0)/10000.0)
    END) AS p104_calc,
    MIN(CASE WHEN P1202_ENT IS NOT NULL AND P1202_EQUIV_1 IS NOT NULL THEN
      (num(P1202_ENT) + COALESCE(num(P1202_DEC), 0.0)/1000.0) *
      (num(P1202_EQUIV_1) + COALESCE(num(P1202_EQUIV_2), 0.0)/10000.0)
    END) AS C04_P1202_ACTUAL,
    SUM(CASE WHEN num(P105_SUP_ha) >= 0 THEN num(P105_SUP_ha) END) AS sum_p105_ha_of,
    SUM(CASE WHEN P105_SUP_1 IS NOT NULL THEN num(P105_SUP_1) + COALESCE(num(P105_SUP_2), 0.0)/1000.0 END) AS sum_p105_orig,
    SUM(CASE WHEN P1206_SUP_1 IS NOT NULL THEN num(P1206_SUP_1) + COALESCE(num(P1206_SUP_2), 0.0)/1000.0 END) AS sum_p1206_orig,
    -- Parcelas: P102 (2023-25), P103 (2015-17,19,21-22), P1201 (2018)
    MIN(CASE WHEN ROUND(num(P102)) BETWEEN 1 AND 500 THEN ROUND(num(P102)) END) AS p102_parc,
    MIN(CASE WHEN ROUND(num(P103)) BETWEEN 1 AND 500 THEN ROUND(num(P103)) END) AS p103_parc,
    MIN(CASE WHEN ROUND(num(P1201)) BETWEEN 1 AND 500 THEN ROUND(num(P1201)) END) AS p1201_parc
  FROM v_base
  GROUP BY 1, 2;
")

dbExecute(con, "
  CREATE TEMP TABLE tmp_ua_ex AS
  SELECT
    ANIO_INT AS ANIO,
    LLAVE_NORM,
    MIN(CAST(ROUND(num(P144)) AS INTEGER)) AS p144_val,
    MIN(CASE WHEN ROUND(num(P145)) BETWEEN 1 AND 500 THEN ROUND(num(P145)) END) AS p145_parc,
    MIN(CASE WHEN num(P146_SUP_ha) >= 0 THEN num(P146_SUP_ha) END) AS p146_of,
    MIN(CASE WHEN P146_SUP_1 IS NOT NULL AND P146_EQUIV_1 IS NOT NULL THEN
      (num(P146_SUP_1) + COALESCE(num(P146_SUP_2), 0.0)/1000.0) *
      (num(P146_EQUIV_1) + COALESCE(num(P146_EQUIV_2), 0.0)/10000.0)
    END) AS p146_calc,
    SUM(CASE WHEN num(P147_SUP_ha) >= 0 THEN num(P147_SUP_ha) END) AS C06_SUM_P147_PARC12M,
    -- CAP100A_04 (2023-2025), excluyendo USOSTIERRA en 2025 para evitar duplicar:
    --   a) Cultivos instalados actualmente: P115_COD < 9000
    --   b) Superficie agricola total: P115_COD < 9000 OR P115_COD IN ('9001','9002','9003')
    --   c) Superficie total todos los usos: suma completa P117_SUP_ha
    SUM(CASE WHEN ANIO_INT >= 2023 AND num(P117_SUP_ha) >= 0 AND COALESCE(MODULO_ORIGEN,'') != 'USOSTIERRA'
              AND TRY_CAST(TRIM(P115_COD) AS INTEGER) < 9000
             THEN num(P117_SUP_ha) ELSE 0.0 END) AS p117_cult_raw,
    SUM(CASE WHEN ANIO_INT >= 2023 AND num(P117_SUP_ha) >= 0 AND COALESCE(MODULO_ORIGEN,'') != 'USOSTIERRA'
              AND (TRY_CAST(TRIM(P115_COD) AS INTEGER) < 9000 OR TRIM(P115_COD) IN ('9001','9002','9003'))
             THEN num(P117_SUP_ha) ELSE 0.0 END) AS p117_agri_raw,
    SUM(CASE WHEN ANIO_INT >= 2023 AND num(P117_SUP_ha) >= 0 AND COALESCE(MODULO_ORIGEN,'') != 'USOSTIERRA'
             THEN num(P117_SUP_ha) END) AS C11b_P117_TODOS_USOS,
    -- P118 dibujada en ha (2023-24: P118_AREA; 2025: P118_AREA_E + P118_AREA_D/1e6, 6 digitos decimales verificados!)
    SUM(CASE
      WHEN ANIO_INT IN (2023, 2024) AND P118_AREA IS NOT NULL AND num(P118_AREA) >= 0 THEN num(P118_AREA)
      WHEN ANIO_INT = 2025 AND P118_AREA_E IS NOT NULL THEN num(P118_AREA_E) + COALESCE(num(P118_AREA_D), 0.0)/1000000.0
    END) AS C12_SUM_P118_DIB_HA,
    SUM(CASE WHEN P210_SUP_1 IS NOT NULL THEN num(P210_SUP_1) + COALESCE(num(P210_SUP_2), 0.0)/1000.0 END) AS sum_p210_orig,
    SUM(CASE WHEN P1208_SUP_1 IS NOT NULL OR P1209_SUP_1 IS NOT NULL OR P1210_SUP_1 IS NOT NULL THEN
      COALESCE(num(P1208_SUP_1) + COALESCE(num(P1208_SUP_2), 0.0)/1000.0, 0.0) +
      COALESCE(num(P1209_SUP_1) + COALESCE(num(P1209_SUP_2), 0.0)/1000.0, 0.0) +
      COALESCE(num(P1210_SUP_1) + COALESCE(num(P1210_SUP_2), 0.0)/1000.0, 0.0)
    END) AS sum_p1208_1210_orig,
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

dbExecute(con, "
  CREATE TEMP TABLE tmp_ua_full AS
  SELECT
    u.ANIO,
    u.LLAVE_NORM,
    u.n_cultivos,
    u.FACTOR_MOD,
    -- 1. Superficie TOTAL UA (incluye bosques, pastos naturales, vivienda, etc.)
    u.C01_P104_PARQUET,
    COALESCE(b.p104_of, b.p104_calc, b.C04_P1202_ACTUAL) AS C02_P104_RAW_LIMPIO,
    CASE WHEN COALESCE(b.p104_of, b.p104_calc, b.C04_P1202_ACTUAL) IS NOT NULL
         THEN COALESCE(b.p104_of, b.p104_calc, b.C04_P1202_ACTUAL) + COALESCE(e.p146_calc, 0.0)
    END AS C03_P104_MAS_P146,
    b.C04_P1202_ACTUAL,
    COALESCE(b.sum_p105_ha_of, b.sum_p105_orig * COALESCE(b.eq_p104, b.eq_p1202)) AS C05_SUM_P105_PARC,
    e.C06_SUM_P147_PARC12M,
    -- 2. Superficie AGRICOLA COSECHADA y SEMBRADA 12m (Cap. 200AB/A)
    u.C07_SUM_P217_COSECHADA,
    e.sum_p210_orig * COALESCE(b.eq_p104, b.eq_p1202) AS C08_SUM_P210_SEMBRADA,
    -- 3. Superficie CULTIVADA ACTUAL armonizada (2015-22: P1206*eq1202, 0 si sin cultivo actual pero con Cap1200A; 2023-25: P117[COD<9000])
    CASE
      WHEN u.ANIO <= 2022 AND b.C04_P1202_ACTUAL IS NOT NULL THEN COALESCE(b.sum_p1206_orig, 0.0) * b.eq_p1202
      WHEN u.ANIO >= 2023 AND e.C11b_P117_TODOS_USOS IS NOT NULL THEN e.p117_cult_raw
    END AS C09_SUP_CULTIVADA_ACTUAL,
    -- 4. Superficie AGRICOLA TOTAL armonizada (cultivada + sin cultivo <1a + sin cultivo >1a + descanso)
    --    2015-22: (P1206 + P1208 + P1209 + P1210)*eq1202; 2023-25: P117[COD<9000 o 9001..9003]
    CASE
      WHEN u.ANIO <= 2022 AND b.C04_P1202_ACTUAL IS NOT NULL
        THEN (COALESCE(b.sum_p1206_orig, 0.0) + COALESCE(e.sum_p1208_1210_orig, 0.0)) * b.eq_p1202
      WHEN u.ANIO >= 2023 AND e.C11b_P117_TODOS_USOS IS NOT NULL
        THEN e.p117_agri_raw
    END AS C10_SUP_AGRICOLA_TOTAL,
    -- 5. Otras auxiliares 2023-2025
    e.C11b_P117_TODOS_USOS,
    e.C12_SUM_P118_DIB_HA,
    e.p146_of,
    e.p146_calc,
    e.p144_val,
    e.p145_parc,
    b.p102_parc,
    b.p103_parc,
    b.p1201_parc
  FROM tmp_ua_mod u
  LEFT JOIN tmp_ua_base b USING (ANIO, LLAVE_NORM)
  LEFT JOIN tmp_ua_ex   e USING (ANIO, LLAVE_NORM);
")

# ==============================================================================
# TAREA 1: v4_01_candidatas_superficie.csv y v4_02_mayores_50ha_por_anio.csv
# ==============================================================================
meta_cands <- data.table(
  candidata = c(
    "C01_P104_PARQUET", "C02_P104_RAW_LIMPIO", "C03_P104_MAS_P146", "C04_P1202_ACTUAL",
    "C05_SUM_P105_PARC", "C06_SUM_P147_PARC12M", "C07_SUM_P217_COSECHADA",
    "C08_SUM_P210_SEMBRADA", "C09_SUP_CULTIVADA_ACTUAL", "C10_SUP_AGRICOLA_TOTAL",
    "C11b_P117_TODOS_USOS", "C12_SUM_P118_DIB_HA", "p146_calc"
  ),
  nombre_columnas_fuente = c(
    "P104_SUP_ha (dataset_modelo_2015_2025.parquet)",
    "P104_SUP_ha (2016-17,19,21-25) / P104_SUP_1,2*EQUIV (2015) / P1202*EQUIV (2018)",
    "C02_P104_RAW_LIMPIO + COALESCE(P146_calc, 0)",
    "(P1202_ENT + P1202_DEC/1000) * (P1202_EQUIV_1 + P1202_EQUIV_2/10000)",
    "SUM(P105_SUP_ha) (2016-25) / SUM(P105_SUP_1,2)*EQUIV_P104 (2015)",
    "SUM(P147_SUP_ha) (Secc. 100B)",
    "SUM(P217_SUP_ha) por UA en dataset_modelo (CAP200AB validos)",
    "SUM(P210_SUP_1 + P210_SUP_2/1000) * EQUIV_UA (CAP200AB)",
    "SUM(P1206_SUP_1,2)*EQUIV_1202 (2015-22) / SUM(P117_SUP_ha, P115_COD<9000) (2023-25)",
    "SUM(P1206+P1208+P1209+P1210)*EQUIV_1202 (2015-22) / SUM(P117_SUP_ha, P115_COD<9000 o 9001..9003) (2023-25)",
    "SUM(P117_SUP_ha) todos los usos (P115_COD cultivos + 9001..9012, excluyendo USOSTIERRA en 2025)",
    "SUM(P118_AREA) (2023-24) / SUM(P118_AREA_E + P118_AREA_D/1e6) (2025)",
    "(P146_SUP_1 + P146_SUP_2/1000) * (P146_EQUIV_1 + P146_EQUIV_2/10000) (solo P144=1)"
  ),
  anios_disponibles = c(
    "2015-2025", "2015-2025", "2015-2025", "2015-2022",
    "2015-2025", "2023-2025", "2015-2025",
    "2015-2025", "2015-2025", "2015-2025",
    "2023-2025", "2023-2025", "2023-2025 (solo P144=1)"
  ),
  nivel_y_concepto = c(
    "UA | Superficie TOTAL (incluye bosques, pastos naturales, vivienda; 12m en 2015-22, actual en 2023-25)",
    "UA | Superficie TOTAL cruda limpia sin contaminacion P104/P1202 y con UA normalizada 2021",
    "UA | Superficie TOTAL armonizada a ultimos 12 meses (P104 actual + P146 adicional en 2023-25)",
    "UA | Superficie TOTAL al dia de la entrevista en Cap. 1200A (2015-2022)",
    "Parcela->UA | Suma de superficie total por parcela (Cap. 100/100A)",
    "Parcela->UA | Suma de superficie total de todas las parcelas 12m (Secc. 100B: actuales + adicionales)",
    "Cultivo->UA | Suma de superficie COSECHADA en ultimos 12 meses (CAP200AB validos)",
    "Cultivo->UA | Suma de superficie SEMBRADA en ultimos 12 meses (CAP200AB; 0/parcial en permanentes)",
    "Cultivo/Lote->UA | Superficie AGRICOLA CULTIVADA al dia de entrevista (P1206 / P117 cultivos)",
    "Usos tierra->UA | Superficie AGRICOLA TOTAL al dia de entrevista (cultivada + sin cultivo + descanso)",
    "Usos tierra->UA | Superficie TOTAL todos los usos en CAP100A_04 (equivale a P104)",
    "Lote dibujado->UA | Superficie dibujada en tablet/GPS (CAP100A_04 / USOSTIERRA)",
    "UA | Superficie de parcelas ADICIONALES de ultimos 12m (solo 1.3-1.5% UAs con P144=1)"
  )
)

eval_list <- lapply(meta_cands$candidata, function(cn) {
  as.data.table(dbGetQuery(con, sprintf("
    SELECT
      '%s' AS candidata,
      ANIO,
      COUNT(*) AS n_ua_universo,
      SUM(CASE WHEN \"%s\" IS NOT NULL THEN 1 ELSE 0 END) AS n_ua_valid,
      ROUND(100.0 * SUM(CASE WHEN \"%s\" IS NOT NULL THEN 1 ELSE 0 END) / COUNT(*), 2) AS pct_cob_ua,
      SUM(CASE WHEN \"%s\" > 50.0 THEN 1 ELSE 0 END) AS n_ua_gt50,
      ROUND(100.0 * SUM(CASE WHEN \"%s\" > 50.0 THEN 1 ELSE 0 END) / NULLIF(SUM(CASE WHEN \"%s\" IS NOT NULL THEN 1 ELSE 0 END), 0), 3) AS pct_ua_gt50,
      SUM(CASE WHEN \"%s\" >= 50.0 THEN 1 ELSE 0 END) AS n_ua_ge50,
      SUM(CASE WHEN \"%s\" > 50.0 THEN n_cultivos ELSE 0 END) AS n_filas_gt50,
      ROUND(100.0 * SUM(CASE WHEN \"%s\" > 50.0 THEN n_cultivos ELSE 0 END) / SUM(n_cultivos), 3) AS pct_filas_gt50,
      ROUND(MEDIAN(\"%s\"), 3) AS med_ha,
      ROUND(QUANTILE_CONT(\"%s\", 0.95), 2) AS p95_ha,
      ROUND(QUANTILE_CONT(\"%s\", 0.99), 2) AS p99_ha,
      ROUND(MAX(\"%s\"), 2) AS max_ha
    FROM tmp_ua_full
    GROUP BY ANIO ORDER BY ANIO;
  ", cn, cn, cn, cn, cn, cn, cn, cn, cn, cn, cn, cn, cn)))
})
dt_eval <- rbindlist(eval_list)

# Tabla v4_01: Resumen agregado por candidata (validacion 2015-2022 vs 2023-2025)
dt_v4_01 <- dt_eval[, .(
  n_ua_valid_15_22 = sum(n_ua_valid[ANIO <= 2022]),
  n_ua_gt50_15_22  = sum(n_ua_gt50[ANIO <= 2022]),
  pct_ua_gt50_15_22 = round(100 * sum(n_ua_gt50[ANIO <= 2022]) / pmax(1, sum(n_ua_valid[ANIO <= 2022])), 3),
  min_ua_gt50_anio_15_22 = min(n_ua_gt50[ANIO <= 2022]),
  max_ua_gt50_anio_15_22 = max(n_ua_gt50[ANIO <= 2022]),
  n_ua_valid_23_25 = sum(n_ua_valid[ANIO >= 2023]),
  n_ua_gt50_23_25  = sum(n_ua_gt50[ANIO >= 2023]),
  pct_ua_gt50_23_25 = round(100 * sum(n_ua_gt50[ANIO >= 2023]) / pmax(1, sum(n_ua_valid[ANIO >= 2023])), 3),
  n_filas_gt50_23_25 = sum(n_filas_gt50[ANIO >= 2023])
), by = candidata]
dt_v4_01 <- merge(meta_cands, dt_v4_01, by = "candidata", sort = FALSE)
fwrite(dt_v4_01, "diagnosticos/salidas/v4_01_candidatas_superficie.csv")
fwrite(dt_eval,  "diagnosticos/salidas/v4_02_mayores_50ha_por_anio.csv")

cat("\n=== TAREA 1 RESUMEN (v4_01_candidatas_superficie.csv) ===\n")
print(dt_v4_01[, .(candidata, anios_disponibles, n_ua_gt50_15_22, pct_ua_gt50_15_22, n_ua_gt50_23_25, pct_ua_gt50_23_25, n_filas_gt50_23_25)], nrows = 20)

cat("\n=== TAREA 1 DETALLE ANUAL TOP 5 CANDIDATAS (N UA > 50 HA) ===\n")
top5 <- c("C09_SUP_CULTIVADA_ACTUAL", "C07_SUM_P217_COSECHADA", "C10_SUP_AGRICOLA_TOTAL", "C02_P104_RAW_LIMPIO", "C03_P104_MAS_P146")
print(dcast(dt_eval[candidata %in% top5], candidata ~ ANIO, value.var = "n_ua_gt50"))
cat("\n=== TAREA 1 DETALLE ANUAL TOP 5 CANDIDATAS (% UA > 50 HA) ===\n")
print(dcast(dt_eval[candidata %in% top5], candidata ~ ANIO, value.var = "pct_ua_gt50"))
cat("\n=== TAREA 1 DETALLE ANUAL TOP 5 CANDIDATAS (N FILAS-CULTIVO > 50 HA) ===\n")
print(dcast(dt_eval[candidata %in% top5], candidata ~ ANIO, value.var = "n_filas_gt50"))

# ==============================================================================
# TAREA 2: IMPACTO DEL FILTRO <= 50 HA (ANTES vs DESPUES POR ANIO Y CRITERIO)
# Evaluamos los 4 criterios clave para transparencia total:
#   1) C09_SUP_CULTIVADA_ACTUAL <= 50 (definicion literal INEI 2015 "superficie cultivada")
#   2) C07_SUM_P217_COSECHADA   <= 50 (superficie agricola cosechada 12m, 100% en parquet)
#   3) C10_SUP_AGRICOLA_TOTAL   <= 50 (definicion literal INEI 2022 "superficie agricola")
#   4) C01_P104_PARQUET         <= 50 (superficie total UA, incluye bosques/pastos)
# ==============================================================================
dbExecute(con, "
  CREATE TEMP TABLE tmp_mod_enriq AS
  SELECT
    m.*,
    u.C02_P104_RAW_LIMPIO,
    u.C03_P104_MAS_P146,
    u.C07_SUM_P217_COSECHADA,
    u.C09_SUP_CULTIVADA_ACTUAL,
    u.C10_SUP_AGRICOLA_TOTAL
  FROM tmp_mod m
  LEFT JOIN tmp_ua_full u USING (ANIO, LLAVE_NORM);
")

calc_impacto <- function(criterio_label, cond_sql) {
  as.data.table(dbGetQuery(con, sprintf("
    WITH ua_med AS (
      SELECT ANIO, ROUND(MEDIAN(P104_SUP_ha), 3) AS med_p104_ua
      FROM (SELECT DISTINCT ANIO, LLAVE_NORM, P104_SUP_ha FROM tmp_mod_enriq WHERE %s)
      GROUP BY 1
    ),
    row_agg AS (
      SELECT
        ANIO,
        COUNT(*) AS n_filas,
        COUNT(DISTINCT LLAVE_NORM) AS n_ua,
        ROUND(100.0 * AVG(ORIENTACION_MERCADO), 3) AS pct_vende_no_pond,
        ROUND(100.0 * SUM(CASE WHEN FACTOR_PRODUCTOR > 0 THEN ORIENTACION_MERCADO * FACTOR_PRODUCTOR ELSE 0 END) /
              NULLIF(SUM(CASE WHEN FACTOR_PRODUCTOR > 0 THEN FACTOR_PRODUCTOR ELSE 0 END), 0), 3) AS pct_vende_pond,
        ROUND(MEDIAN(P104_SUP_ha), 3) AS med_p104_filas,
        ROUND(MEDIAN(P217_SUP_ha), 3) AS med_p217_filas,
        ROUND(MEDIAN(PRODUCCION_KG), 1) AS med_prod_kg
      FROM tmp_mod_enriq
      WHERE %s
      GROUP BY 1
    )
    SELECT '%s' AS criterio, r.ANIO, r.n_filas, r.n_ua, r.pct_vende_no_pond, r.pct_vende_pond,
           u.med_p104_ua, r.med_p104_filas, r.med_p217_filas, r.med_prod_kg
    FROM row_agg r LEFT JOIN ua_med u USING (ANIO)
    ORDER BY r.ANIO;
  ", cond_sql, cond_sql, criterio_label)))
}

dt_imp <- rbindlist(list(
  calc_impacto("0_ANTES_SIN_FILTRO",              "1 = 1"),
  calc_impacto("1_FILTRO_CULTIVADA_ACT_LE50",     "COALESCE(C09_SUP_CULTIVADA_ACTUAL, 0.0) <= 50.0"),
  calc_impacto("2_FILTRO_SUM_P217_COSECH_LE50",   "COALESCE(C07_SUM_P217_COSECHADA, 0.0) <= 50.0"),
  calc_impacto("3_FILTRO_AGRICOLA_TOTAL_LE50",    "COALESCE(C10_SUP_AGRICOLA_TOTAL, 0.0) <= 50.0"),
  calc_impacto("4_FILTRO_P104_TOTAL_LE50",        "COALESCE(P104_SUP_ha, 0.0) <= 50.0")
))

# Agregar deltas respecto a ANTES (filas y UA perdidas)
base_imp <- dt_imp[criterio == "0_ANTES_SIN_FILTRO", .(ANIO, n_filas_antes = n_filas, n_ua_antes = n_ua)]
dt_imp <- merge(dt_imp, base_imp, by = "ANIO", sort = FALSE)
dt_imp[, `:=`(
  filas_perdidas = n_filas_antes - n_filas,
  pct_filas_perdidas = round(100 * (n_filas_antes - n_filas) / n_filas_antes, 3),
  ua_perdidas = n_ua_antes - n_ua,
  pct_ua_perdidas = round(100 * (n_ua_antes - n_ua) / n_ua_antes, 3)
)]
setorder(dt_imp, criterio, ANIO)
fwrite(dt_imp, "diagnosticos/salidas/v4_03_impacto_filtro.csv")

cat("\n=== TAREA 2: COMPARACION SALTO 2022 -> 2023 POR CRITERIO ===\n")
salto <- dt_imp[ANIO %in% c(2022, 2023), .(
  med_p104_ua_22    = med_p104_ua[ANIO == 2022],
  med_p104_ua_23    = med_p104_ua[ANIO == 2023],
  salto_p104_ua     = round(med_p104_ua[ANIO == 2023] - med_p104_ua[ANIO == 2022], 3),
  med_p104_fil_22   = med_p104_filas[ANIO == 2022],
  med_p104_fil_23   = med_p104_filas[ANIO == 2023],
  salto_p104_fil    = round(med_p104_filas[ANIO == 2023] - med_p104_filas[ANIO == 2022], 3),
  med_p217_22       = med_p217_filas[ANIO == 2022],
  med_p217_23       = med_p217_filas[ANIO == 2023],
  salto_p217        = round(med_p217_filas[ANIO == 2023] - med_p217_filas[ANIO == 2022], 3),
  med_prod_22       = med_prod_kg[ANIO == 2022],
  med_prod_23       = med_prod_kg[ANIO == 2023],
  salto_prod        = round(med_prod_kg[ANIO == 2023] - med_prod_kg[ANIO == 2022], 1),
  vende_np_22       = pct_vende_no_pond[ANIO == 2022],
  vende_np_23       = pct_vende_no_pond[ANIO == 2023],
  salto_vende_np    = round(pct_vende_no_pond[ANIO == 2023] - pct_vende_no_pond[ANIO == 2022], 3),
  vende_p_22        = pct_vende_pond[ANIO == 2022],
  vende_p_23        = pct_vende_pond[ANIO == 2023],
  salto_vende_p     = round(pct_vende_pond[ANIO == 2023] - pct_vende_pond[ANIO == 2022], 3)
), by = criterio]

# % del salto que desaparece respecto a 0_ANTES_SIN_FILTRO
s0 <- salto[criterio == "0_ANTES_SIN_FILTRO"]
salto[, `:=`(
  pct_reduccion_salto_p104_ua  = round(100 * (1 - salto_p104_ua  / s0$salto_p104_ua), 1),
  pct_reduccion_salto_p104_fil = round(100 * (1 - salto_p104_fil / s0$salto_p104_fil), 1),
  pct_reduccion_salto_p217     = round(100 * (1 - salto_p217     / s0$salto_p217), 1),
  pct_reduccion_salto_prod     = round(100 * (1 - salto_prod     / s0$salto_prod), 1),
  pct_reduccion_salto_vende_p  = round(100 * (1 - salto_vende_p  / s0$salto_vende_p), 1)
)]
print(salto[, .(criterio, med_p104_ua_22, med_p104_ua_23, salto_p104_ua, pct_reduccion_salto_p104_ua,
                med_p104_fil_22, med_p104_fil_23, pct_reduccion_salto_p104_fil,
                med_p217_22, med_p217_23, pct_reduccion_salto_p217)])
print(salto[, .(criterio, med_prod_22, med_prod_23, pct_reduccion_salto_prod,
                vende_np_22, vende_np_23, vende_p_22, vende_p_23, pct_reduccion_salto_vende_p)])

# ==============================================================================
# TAREA 3: P146 Y P145 (COBERTURA, FORMULA, SUPERFICIE Y PARCELAS)
# ==============================================================================
dt_t3 <- as.data.table(dbGetQuery(con, "
  SELECT
    ANIO,
    COUNT(*) AS n_ua_univ,
    SUM(n_cultivos) AS n_filas_univ,
    -- Cobertura P144, P145, P146 en el universo base
    SUM(CASE WHEN p144_val IS NOT NULL THEN 1 ELSE 0 END) AS n_ua_p144_valid,
    SUM(CASE WHEN p144_val = 1 THEN 1 ELSE 0 END) AS n_ua_p144_si,
    SUM(CASE WHEN p145_parc IS NOT NULL THEN 1 ELSE 0 END) AS n_ua_p145,
    ROUND(100.0 * SUM(CASE WHEN p145_parc IS NOT NULL THEN 1 ELSE 0 END) / COUNT(*), 3) AS pct_ua_p145,
    SUM(CASE WHEN p146_calc IS NOT NULL THEN 1 ELSE 0 END) AS n_ua_p146,
    ROUND(100.0 * SUM(CASE WHEN p146_calc IS NOT NULL THEN 1 ELSE 0 END) / COUNT(*), 3) AS pct_ua_p146,
    SUM(CASE WHEN p146_calc IS NOT NULL THEN n_cultivos ELSE 0 END) AS n_filas_p146,
    ROUND(100.0 * SUM(CASE WHEN p146_calc IS NOT NULL THEN n_cultivos ELSE 0 END) / SUM(n_cultivos), 3) AS pct_filas_p146,
    -- Verificacion formula P146_calc vs P146_SUP_ha oficial
    MAX(ABS(p146_of - p146_calc)) AS max_diff_p146_of_vs_calc,
    -- Superficie nivel UA: P104 actual vs P146 solo (P144=1) vs P104+P146 (12m) vs SUM(P147) (12m)
    ROUND(MEDIAN(C02_P104_RAW_LIMPIO), 3) AS med_ua_p104,
    ROUND(MEAN(C02_P104_RAW_LIMPIO), 3) AS mean_ua_p104,
    ROUND(MEDIAN(p146_calc), 3) AS med_ua_p146_solo_p144si,
    ROUND(MEAN(p146_calc), 3) AS mean_ua_p146_solo_p144si,
    ROUND(MEDIAN(C03_P104_MAS_P146), 3) AS med_ua_p104_mas_p146,
    ROUND(MEAN(C03_P104_MAS_P146), 3) AS mean_ua_p104_mas_p146,
    ROUND(MEDIAN(C06_SUM_P147_PARC12M), 3) AS med_ua_sum_p147,
    ROUND(MAX(ABS(C03_P104_MAS_P146 - C06_SUM_P147_PARC12M)), 4) AS max_diff_p104p146_vs_p147,
    -- Parcelas nivel UA: P103 (2015-17,19,21-22), P1201 (2018), P102 (2023-25), P102+P145 (2023-25)
    ROUND(MEDIAN(CASE WHEN ANIO <= 2022 THEN CASE WHEN ANIO = 2018 THEN p1201_parc ELSE p103_parc END END), 2) AS med_parc_15_22_p103_1201,
    ROUND(MEAN(CASE WHEN ANIO <= 2022 THEN CASE WHEN ANIO = 2018 THEN p1201_parc ELSE p103_parc END END), 3) AS mean_parc_15_22_p103_1201,
    ROUND(MEDIAN(p102_parc), 2) AS med_parc_p102,
    ROUND(MEAN(p102_parc), 3) AS mean_parc_p102,
    ROUND(MEDIAN(CASE WHEN p102_parc IS NOT NULL THEN p102_parc + COALESCE(p145_parc, 0) END), 2) AS med_parc_p102_mas_p145,
    ROUND(MEAN(CASE WHEN p102_parc IS NOT NULL THEN p102_parc + COALESCE(p145_parc, 0) END), 3) AS mean_parc_p102_mas_p145,
    ROUND(MEDIAN(p145_parc), 2) AS med_p145_solo_p144si,
    ROUND(MEAN(p145_parc), 3) AS mean_p145_solo_p144si
  FROM tmp_ua_full
  GROUP BY ANIO ORDER BY ANIO;
"))

# Tambien agregar medianas a nivel FILAS-CULTIVO para P104 vs P104+P146
dt_t3_fil <- as.data.table(dbGetQuery(con, "
  SELECT ANIO,
         ROUND(MEDIAN(C02_P104_RAW_LIMPIO), 3) AS med_filas_p104,
         ROUND(MEDIAN(C03_P104_MAS_P146), 3) AS med_filas_p104_mas_p146
  FROM tmp_mod_enriq
  GROUP BY ANIO ORDER BY ANIO;
"))
dt_t3 <- merge(dt_t3, dt_t3_fil, by = "ANIO", sort = FALSE)
fwrite(dt_t3, "diagnosticos/salidas/v4_04_p146_p145.csv")

cat("\n=== TAREA 3: P146 Y P145 (v4_04_p146_p145.csv) ===\n")
print(dt_t3[, .(ANIO, n_ua_univ, n_ua_p145, pct_ua_p145, med_ua_p104, med_ua_p146_solo_p144si,
                med_ua_p104_mas_p146, med_ua_sum_p147, med_filas_p104, med_filas_p104_mas_p146)])
print(dt_t3[, .(ANIO, med_parc_15_22_p103_1201, mean_parc_15_22_p103_1201,
                med_parc_p102, mean_parc_p102, med_parc_p102_mas_p145, mean_parc_p102_mas_p145,
                max_diff_p146_of_vs_calc, max_diff_p104p146_vs_p147)])

cat(sprintf("\nCompletado en %.1f s.\n", as.numeric(difftime(Sys.time(), t0, units = "secs"))))
