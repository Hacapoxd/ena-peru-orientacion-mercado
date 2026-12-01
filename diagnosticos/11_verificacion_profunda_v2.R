# ==============================================================================
# 11_verificacion_profunda_v2.R
# Diagnostico profundo (SOLO LECTURA) de discrepancias detectadas en script 10:
#  - V2: Modulo exacto de las 9,520 filas con LENGTH(UA)=4 en 2021 + tabla %NA
#        2019 vs 2021 vs 2022 en el parquet.
#  - V3: Valores exactos de P1104_A anulados por BETWEEN 15 AND 97.
#  - V4: P111_1 parcela exacta con llave normalizada (incl. 2023) + origen de
#        las 1,647 filas donde P1215A_1 difiere de P110_1 (2018, 2019, 2022).
#  - V5: P104_SUP_ha en 2015: comparar parquet vs P104 puro (sin P1202) y ver
#        si R/01+R/02 contaminan 2015 con P1202 via COALESCE + MAX.
#  - V6: P217_SUP_ha en 2015 y 2018: verificar si existen P217_EQUIV/UM propias
#        en CSV crudo y auditar filas con P217_SUP_ha > P104_SUP_ha.
#  - V7: P236/P238/P240: 1 NA en 2021 y posibles conflictos de P234_COD por UA.
#  - V8: CAP200A vs CAP200AB y P218A/P218B ("cosecho" vs "cosechara") en 2015-2025.
#  - V9: FACTOR_PRODUCTOR en TODOS los anios (2015-2025) vs fila CAP200AB y
#        modulo que origina el MIN menor en 2021.
#  - V10: Detalle de los 10 registros CODIGO=1 con P219_CANT_1 >= 9,999,999 y
#         los 8 registros de 2015 con P219_CANT_2 >= 999.
#  - V12 + Extras: Categorias exactas P212/P213 en DuckDB, ESTRATO 100% NULL,
#                  CODIGO=2 presente en parquet, y categorias de P1105 por anio.
# ==============================================================================

suppressPackageStartupMessages({
  library(DBI)
  library(duckdb)
  library(data.table)
})

t0 <- Sys.time()
dir.create("diagnosticos/salidas", recursive = TRUE, showWarnings = FALSE)

con <- dbConnect(duckdb::duckdb(), dbdir = ":memory:")
on.exit(dbDisconnect(con, shutdown = TRUE), add = TRUE)

dbExecute(con, "PRAGMA memory_limit='3GB';")
dbExecute(con, "SET preserve_insertion_order=false;")
dbExecute(con, "ATTACH 'data/processed/ENA_2015_2025.duckdb' AS ena_db (READ_ONLY);")

dbExecute(con, "CREATE MACRO num(x) AS TRY_CAST(NULLIF(TRIM(CAST(x AS VARCHAR)), '') AS DOUBLE);")
dbExecute(con, "CREATE VIEW v_mod AS SELECT * FROM read_parquet('data/processed/dataset_modelo_2015_2025.parquet');")
dbExecute(con, "
  CREATE VIEW v_raw AS
  SELECT *,
    CAST(ROUND(num(ANIO)) AS INTEGER) AS ANIO_INT,
    CONCAT(
      CAST(CAST(ROUND(num(ANIO)) AS INTEGER) AS VARCHAR), '_',
      COALESCE(CCDD, 'NA'), '_', COALESCE(CCPP, 'NA'), '_', COALESCE(CCDI, 'NA'), '_',
      COALESCE(NSEGM, CONGLOMERADO, 'NA'), '_', COALESCE(ID_PROD, NSELUA, 'NA'), '_', COALESCE(UA, 'NA')
    ) AS LLAVE_UA_RAW
  FROM (
    SELECT * FROM read_parquet('diagnosticos/cache/raw_2014_2024_diag.parquet')
    UNION ALL BY NAME
    SELECT * FROM read_parquet('diagnosticos/cache/raw_2025_diag.parquet')
  )
  WHERE CAST(ROUND(num(ANIO)) AS INTEGER) BETWEEN 2015 AND 2025;
")

# ==============================================================================
# A. V2 PROFUNDO: Que son las 9,520 filas con LENGTH(UA)=4 en 2021 + %NA 2019/2021/2022
# ==============================================================================
cat("=== A. V2 PROFUNDO: FILAS LENGTH(UA)=4 EN 2021 ===\n")
# Revisar TODAS las columnas no nulas en esas 9,520 filas en cache v_raw
cols_raw <- dbGetQuery(con, "DESCRIBE v_raw;")$column_name
cols_check <- setdiff(cols_raw, c("ANIO", "ANIO_INT", "LLAVE_UA_RAW"))
exprs <- paste0("COUNT(", paste0('"', cols_check, '"'), ") AS \"", cols_check, "\"", collapse = ", ")
ua4_counts <- as.data.table(dbGetQuery(con, sprintf(
  "SELECT COUNT(*) AS n_tot, %s FROM v_raw WHERE ANIO_INT = 2021 AND LENGTH(TRIM(UA)) = 4;", exprs
)))
ua4_melt <- melt(ua4_counts, measure.vars = names(ua4_counts), variable.name = "columna", value.name = "n_no_nulo")
ua4_melt <- ua4_melt[n_no_nulo > 0][order(-n_no_nulo)]
print(ua4_melt)
fwrite(ua4_melt, "diagnosticos/salidas/v2_11a_ua4_2021_columnas_activas.csv")

# Comprobar si esas UAs (normalizadas en TODOS los componentes) aparecen en el parquet de 2021
ua4_overlap <- as.data.table(dbGetQuery(con, "
  WITH ua4 AS (
    SELECT DISTINCT
      TRIM(CCDD) AS ccdd, TRIM(CCPP) AS ccpp, TRIM(CCDI) AS ccdi,
      CAST(TRY_CAST(TRIM(CONGLOMERADO) AS BIGINT) AS VARCHAR) AS seg_n,
      CAST(TRY_CAST(TRIM(NSELUA) AS BIGINT) AS VARCHAR) AS idp_n,
      CAST(TRY_CAST(TRIM(UA) AS BIGINT) AS VARCHAR) AS ua_n,
      MIN(num(FACTOR)) AS fac_ua4
    FROM v_raw
    WHERE ANIO_INT = 2021 AND LENGTH(TRIM(UA)) = 4
    GROUP BY 1, 2, 3, 4, 5, 6
  ),
  m21 AS (
    SELECT DISTINCT
      LLAVE_UA,
      SPLIT_PART(LLAVE_UA, '_', 2) AS ccdd,
      SPLIT_PART(LLAVE_UA, '_', 3) AS ccpp,
      SPLIT_PART(LLAVE_UA, '_', 4) AS ccdi,
      CAST(TRY_CAST(SPLIT_PART(LLAVE_UA, '_', 5) AS BIGINT) AS VARCHAR) AS seg_n,
      CAST(TRY_CAST(SPLIT_PART(LLAVE_UA, '_', 6) AS BIGINT) AS VARCHAR) AS idp_n,
      CAST(TRY_CAST(SPLIT_PART(LLAVE_UA, '_', 7) AS BIGINT) AS VARCHAR) AS ua_n,
      FACTOR_PRODUCTOR
    FROM v_mod WHERE ANIO = 2021 AND CODIGO = 1
  )
  SELECT
    COUNT(*) AS uas_en_ua4_2021,
    SUM(CASE WHEN m.LLAVE_UA IS NOT NULL THEN 1 ELSE 0 END) AS coinciden_con_parquet_si_norm,
    SUM(CASE WHEN m.LLAVE_UA IS NOT NULL AND ABS(u.fac_ua4 - m.FACTOR_PRODUCTOR) > 1e-4 THEN 1 ELSE 0 END) AS con_factor_distinto
  FROM ua4 u
  LEFT JOIN m21 m ON u.ccdd = m.ccdd AND u.ccpp = m.ccpp AND u.ccdi = m.ccdi
                 AND u.seg_n = m.seg_n AND u.idp_n = m.idp_n AND u.ua_n = m.ua_n;
"))
print(ua4_overlap)
fwrite(ua4_overlap, "diagnosticos/salidas/v2_11a_ua4_2021_cruce_parquet.csv")

# Tabla comparativa % NA 2019 vs 2021 vs 2022 en el parquet (CODIGO=1) para las 28 variables
v13_largo <- fread("diagnosticos/salidas/v2_13_resumen_na_28vars_largo.csv")
cmp_19_21_22 <- dcast(
  v13_largo[anio %in% c(2019, 2021, 2022)],
  bloque + variable + en_parquet ~ anio,
  value.var = "pct_na"
)
setnames(cmp_19_21_22, c("2019", "2021", "2022"), c("pct_na_2019", "pct_na_2021", "pct_na_2022"))
print(cmp_19_21_22)
fwrite(cmp_19_21_22, "diagnosticos/salidas/v2_11a_comparacion_na_2019_2021_2022.csv")

# ==============================================================================
# B. V3 PROFUNDO: Valores exactos de P1104_A anulados por BETWEEN 15 AND 97
# ==============================================================================
cat("\n=== B. V3 PROFUNDO: VALORES DE P1104_A ANULADOS ===\n")
v3_edad <- as.data.table(dbGetQuery(con, "
  WITH tit AS (
    SELECT ANIO_INT AS ANIO, LLAVE_UA_RAW AS LLAVE_UA,
           MIN(CASE WHEN ROUND(num(P1102)) = 1 THEN CAST(ROUND(num(P1104_A)) AS INTEGER) END) AS edad_raw
    FROM v_raw GROUP BY 1, 2
  )
  SELECT
    CASE
      WHEN t.edad_raw < 15 THEN '<15'
      WHEN t.edad_raw = 98 THEN '98'
      WHEN t.edad_raw = 99 THEN '99'
      WHEN t.edad_raw > 99 THEN '>99'
      ELSE 'OTRO'
    END AS rango_anulado,
    MIN(t.edad_raw) AS min_val,
    MAX(t.edad_raw) AS max_val,
    COUNT(*) AS n_filas_cod1,
    COUNT(DISTINCT m.LLAVE_UA) AS n_uas_cod1
  FROM v_mod m
  LEFT JOIN tit t ON m.ANIO = t.ANIO AND m.LLAVE_UA = t.LLAVE_UA
  WHERE m.CODIGO = 1 AND m.P1104_A IS NULL AND t.edad_raw IS NOT NULL
  GROUP BY 1 ORDER BY 1;
"))
print(v3_edad)
fwrite(v3_edad, "diagnosticos/salidas/v2_11b_p1104a_anulados_detalle.csv")

# ==============================================================================
# C. V4 PROFUNDO: P111_1 parcela exacta (con P105/P105_N normalizado) + P1215A_1
# ==============================================================================
cat("\n=== C. V4 PROFUNDO: TENENCIA PARCELA NORMALIZADA Y P1215A_1 ===\n")
v4_norm <- as.data.table(dbGetQuery(con, "
  WITH ten_ua AS (
    SELECT ANIO_INT AS ANIO, LLAVE_UA_RAW AS LLAVE_UA,
           MAX(CASE WHEN ROUND(num(P111_1)) IN (0,1) THEN ROUND(num(P111_1)) END) AS ua_p111_1,
           MAX(CASE WHEN ROUND(num(P110_1)) IN (0,1) THEN ROUND(num(P110_1)) END) AS ua_p110_1,
           MAX(CASE WHEN ROUND(num(P1215A_1)) IN (0,1) THEN ROUND(num(P1215A_1)) END) AS ua_p1215a_1,
           MAX(CASE WHEN ROUND(num(COALESCE(P111_1, P110_1, P1215A_1))) IN (0,1) THEN ROUND(num(COALESCE(P111_1, P110_1, P1215A_1))) END) AS ua_coal
    FROM v_raw GROUP BY 1, 2
  ),
  ten_parc AS (
    SELECT ANIO_INT AS ANIO, LLAVE_UA_RAW AS LLAVE_UA,
           CAST(TRY_CAST(TRIM(COALESCE(P105, P105_N)) AS INTEGER) AS VARCHAR) AS parc_int,
           MAX(CASE WHEN ROUND(num(COALESCE(P111_1, P110_1, P1215A_1))) IN (0,1) THEN ROUND(num(COALESCE(P111_1, P110_1, P1215A_1))) END) AS parc_ten
    FROM v_raw
    WHERE COALESCE(P111_1, P110_1, P1215A_1) IS NOT NULL
      AND TRY_CAST(TRIM(COALESCE(P105, P105_N)) AS INTEGER) IS NOT NULL
    GROUP BY 1, 2, 3
  ),
  cult_raw AS (
    SELECT ANIO_INT AS ANIO, LLAVE_UA_RAW AS LLAVE_UA,
           CAST(TRY_CAST(TRIM(COALESCE(P105, P105_N)) AS INTEGER) AS VARCHAR) AS parc_int
    FROM v_raw
    WHERE ROUND(num(RESFIN)) = 1 AND ROUND(num(P204_TIPO)) IN (1,2,3)
      AND num(P219_EQUIV_KG) > 0 AND num(P219_EQUIV_KG) < 9999999
      AND (P220_1_VAL IS NOT NULL OR P220_1_CANT_1 IS NOT NULL)
      AND COALESCE(ROUND(num(CODIGO)), 1) = 1
  )
  SELECT
    c.ANIO,
    COUNT(*) AS n_cult,
    SUM(CASE WHEN tp.parc_ten IS NOT NULL THEN 1 ELSE 0 END) AS con_parc_norm,
    SUM(CASE WHEN tp.parc_ten IS NOT NULL AND tp.parc_ten <> tu.ua_coal THEN 1 ELSE 0 END) AS dif_parc_vs_ua_max,
    ROUND(100.0 * SUM(CASE WHEN tp.parc_ten IS NOT NULL AND tp.parc_ten <> tu.ua_coal THEN 1 ELSE 0 END) / NULLIF(SUM(CASE WHEN tp.parc_ten IS NOT NULL THEN 1 ELSE 0 END), 0), 2) AS pct_dif_parc,
    SUM(CASE WHEN tu.ua_p110_1 IS NULL AND tu.ua_p1215a_1 IS NOT NULL AND c.ANIO <= 2022 THEN 1 ELSE 0 END) AS solo_p1215a_sin_p110,
    SUM(CASE WHEN tu.ua_p110_1 IS NOT NULL AND tu.ua_p1215a_1 IS NOT NULL AND tu.ua_p110_1 <> tu.ua_p1215a_1 AND c.ANIO <= 2022 THEN 1 ELSE 0 END) AS conflicto_p110_vs_p1215a
  FROM cult_raw c
  LEFT JOIN ten_ua tu ON c.ANIO = tu.ANIO AND c.LLAVE_UA = tu.LLAVE_UA
  LEFT JOIN ten_parc tp ON c.ANIO = tp.ANIO AND c.LLAVE_UA = tp.LLAVE_UA AND c.parc_int = tp.parc_int
  GROUP BY 1 ORDER BY 1;
"))
print(v4_norm)
fwrite(v4_norm, "diagnosticos/salidas/v2_11c_p111_1_parcela_norm_y_p1215a.csv")

# ==============================================================================
# D. V5 PROFUNDO: P104_SUP_ha en 2015 — contaminacion con P1202 via COALESCE+MAX?
# ==============================================================================
cat("\n=== D. V5 PROFUNDO: P104_SUP_ha PARQUET vs P104 PURO (SIN P1202) ===\n")
v5_p1202 <- as.data.table(dbGetQuery(con, "
  WITH p104_sep AS (
    SELECT
      ANIO_INT AS ANIO,
      LLAVE_UA_RAW AS LLAVE_UA,
      MIN(CASE WHEN num(P104_SUP_ha) >= 0 THEN num(P104_SUP_ha) END) AS ofi_ha,
      MAX((num(COALESCE(P104_ENT, P104_SUP_1)) + COALESCE(num(COALESCE(P104_DEC, P104_SUP_2)),0)/1000.0) *
          (num(P104_EQUIV_1) + COALESCE(num(P104_EQUIV_2),0)/10000.0)) AS solo_p104_ha,
      MAX((num(P1202_ENT) + COALESCE(num(P1202_DEC),0)/1000.0) *
          (num(P1202_EQUIV_1) + COALESCE(num(P1202_EQUIV_2),0)/10000.0)) AS solo_p1202_ha
    FROM v_raw GROUP BY 1, 2
  )
  SELECT
    m.ANIO,
    COUNT(*) AS n_cod1,
    SUM(CASE WHEN p.ofi_ha IS NOT NULL THEN 1 ELSE 0 END) AS tiene_ofi_ha,
    SUM(CASE WHEN p.solo_p104_ha IS NOT NULL THEN 1 ELSE 0 END) AS tiene_solo_p104,
    SUM(CASE WHEN p.solo_p1202_ha IS NOT NULL THEN 1 ELSE 0 END) AS tiene_solo_p1202,
    SUM(CASE WHEN p.solo_p104_ha IS NOT NULL AND ABS(m.P104_SUP_ha - p.solo_p104_ha) > 0.01 THEN 1 ELSE 0 END) AS parquet_dif_solo_p104_gt001,
    SUM(CASE WHEN p.solo_p104_ha IS NOT NULL AND m.P104_SUP_ha > p.solo_p104_ha + 0.01 THEN 1 ELSE 0 END) AS parquet_mayor_que_p104,
    SUM(CASE WHEN p.solo_p104_ha IS NOT NULL AND m.P104_SUP_ha < p.solo_p104_ha - 0.01 THEN 1 ELSE 0 END) AS parquet_menor_que_p104,
    ROUND(MEDIAN(CASE WHEN p.solo_p104_ha IS NOT NULL AND ABS(m.P104_SUP_ha - p.solo_p104_ha) > 0.01 THEN m.P104_SUP_ha / NULLIF(p.solo_p104_ha, 0) END), 3) AS ratio_med_dif
  FROM v_mod m
  LEFT JOIN p104_sep p ON m.ANIO = p.ANIO AND m.LLAVE_UA = p.LLAVE_UA
  WHERE m.CODIGO = 1
  GROUP BY 1 ORDER BY 1;
"))
print(v5_p1202)
fwrite(v5_p1202, "diagnosticos/salidas/v2_11d_p104_vs_p1202_contaminacion.csv")

# ==============================================================================
# E. V6 PROFUNDO: Columnas P217* en CSV crudo + P217_SUP_ha > P104_SUP_ha
# ==============================================================================
cat("\n=== E. V6 PROFUNDO: COLUMNAS P217* EN CSV CRUDO Y P217 > P104 ===\n")
cols_csv_1424 <- dbGetQuery(con, "
  SELECT column_name FROM (DESCRIBE SELECT * FROM read_csv('data/raw/ENA_2014_2024.csv', all_varchar=true, sample_size=100))
  WHERE column_name ILIKE '%P217%' OR column_name ILIKE '%P218%' OR column_name ILIKE '%P104%' OR column_name ILIKE '%P1202%'
  ORDER BY column_name;
")
print(cols_csv_1424)
fwrite(cols_csv_1424, "diagnosticos/salidas/v2_11e_cols_p217_p218_p104_csv.csv")

# Comprobar P217_SUP_ha > P104_SUP_ha en 2015 y 2018 (ver unidades y valores)
v6_gt <- as.data.table(dbGetQuery(con, "
  SELECT
    ANIO,
    COUNT(*) AS n_p217_gt_p104,
    ROUND(MEDIAN(P217_SUP_ha / NULLIF(P104_SUP_ha, 0)), 2) AS med_ratio_p217_p104,
    ROUND(MAX(P217_SUP_ha / NULLIF(P104_SUP_ha, 0)), 2) AS max_ratio_p217_p104,
    ROUND(MAX(P217_SUP_ha), 2) AS max_p217_en_gt,
    SUM(CASE WHEN P217_SUP_ha > 2 * P104_SUP_ha THEN 1 ELSE 0 END) AS n_p217_gt_2x_p104,
    SUM(CASE WHEN P217_SUP_ha > 10 * P104_SUP_ha THEN 1 ELSE 0 END) AS n_p217_gt_10x_p104
  FROM v_mod
  WHERE CODIGO = 1 AND P217_SUP_ha > P104_SUP_ha
  GROUP BY 1 ORDER BY 1;
"))
print(v6_gt)
fwrite(v6_gt, "diagnosticos/salidas/v2_11e_p217_gt_p104_detalle.csv")

# Inspeccionar ejemplos de 2015 y 2018 donde P217_SUP_ha > 10 * P104_SUP_ha
v6_ej <- as.data.table(dbGetQuery(con, "
  WITH ua_info AS (
    SELECT ANIO_INT AS ANIO, LLAVE_UA_RAW AS LLAVE_UA,
           STRING_AGG(DISTINCT P104_UM, '|') AS ums_p104,
           STRING_AGG(DISTINCT P1202_UM, '|') AS ums_p1202,
           MIN(num(COALESCE(P104_EQUIV_1, P1202_EQUIV_1)) + COALESCE(num(COALESCE(P104_EQUIV_2, P1202_EQUIV_2)),0)/10000.0) AS eq_min,
           MAX(num(COALESCE(P104_EQUIV_1, P1202_EQUIV_1)) + COALESCE(num(COALESCE(P104_EQUIV_2, P1202_EQUIV_2)),0)/10000.0) AS eq_max
    FROM v_raw WHERE ANIO_INT IN (2015, 2018)
    GROUP BY 1, 2
  )
  SELECT m.ANIO, m.LLAVE_UA, m.P104_SUP_ha, m.P217_SUP_ha,
         ROUND(m.P217_SUP_ha / NULLIF(m.P104_SUP_ha, 0), 1) AS ratio,
         u.ums_p104, u.ums_p1202, u.eq_min, u.eq_max
  FROM v_mod m
  LEFT JOIN ua_info u ON m.ANIO = u.ANIO AND m.LLAVE_UA = u.LLAVE_UA
  WHERE m.CODIGO = 1 AND m.ANIO IN (2015, 2018) AND m.P217_SUP_ha > 10 * m.P104_SUP_ha
  ORDER BY m.ANIO, ratio DESC
  LIMIT 15;
"))
print(v6_ej)
fwrite(v6_ej, "diagnosticos/salidas/v2_11e_p217_gt_10x_p104_ejemplos.csv")

# ==============================================================================
# F. V8 PROFUNDO: CAP200A vs CAP200AB y P218A/P218B ("cosecho" vs "cosechara")
# ==============================================================================
cat("\n=== F. V8 PROFUNDO: P218A / P218B Y FILTRO R/02 ===\n")
v8_p218 <- as.data.table(dbGetQuery(con, "
  SELECT
    ANIO_INT AS ANIO,
    COALESCE(MODULO_ORIGEN, 'SIN_MOD_2015_2024') AS modulo_origen,
    COALESCE(TRIM(P218A), 'NA') AS P218A,
    COALESCE(TRIM(P218B), 'NA') AS P218B,
    COUNT(*) AS n_tot_resfin1_t123,
    SUM(CASE WHEN num(P219_EQUIV_KG) > 0 AND num(P219_EQUIV_KG) < 9999999 AND (P220_1_VAL IS NOT NULL OR P220_1_CANT_1 IS NOT NULL) THEN 1 ELSE 0 END) AS pasa_r02,
    SUM(CASE WHEN num(P219_EQUIV_KG) IS NULL OR num(P219_EQUIV_KG) <= 0 THEN 1 ELSE 0 END) AS sin_p219_equiv
  FROM v_raw
  WHERE ROUND(num(RESFIN)) = 1 AND ROUND(num(P204_TIPO)) IN (1,2,3)
  GROUP BY 1, 2, 3, 4
  ORDER BY 1, 2, 3, 4;
"))
print(v8_p218[pasa_r02 > 0 | ANIO %in% c(2015, 2018, 2024, 2025)])
fwrite(v8_p218, "diagnosticos/salidas/v2_11f_p218a_p218b_vs_filtro_r02.csv")

# Resumen compacto de cuantas filas pasan R/02 con P218A/P218B por anio (CODIGO=1)
v8_p218_cod1 <- as.data.table(dbGetQuery(con, "
  SELECT
    ANIO_INT AS ANIO,
    COUNT(*) AS n_pasa_r02_cod1,
    SUM(CASE WHEN TRIM(P218A) = '1' THEN 1 ELSE 0 END) AS p218a_1,
    SUM(CASE WHEN TRIM(P218A) = '2' THEN 1 ELSE 0 END) AS p218a_2,
    SUM(CASE WHEN TRIM(P218A) IS NULL OR TRIM(P218A) = '' THEN 1 ELSE 0 END) AS p218a_na,
    SUM(CASE WHEN TRIM(P218B) = '1' THEN 1 ELSE 0 END) AS p218b_1,
    SUM(CASE WHEN TRIM(P218B) = '2' THEN 1 ELSE 0 END) AS p218b_2,
    SUM(CASE WHEN TRIM(P218B) IS NULL OR TRIM(P218B) = '' THEN 1 ELSE 0 END) AS p218b_na
  FROM v_raw
  WHERE ROUND(num(RESFIN)) = 1 AND ROUND(num(P204_TIPO)) IN (1,2,3)
    AND num(P219_EQUIV_KG) > 0 AND num(P219_EQUIV_KG) < 9999999
    AND (P220_1_VAL IS NOT NULL OR P220_1_CANT_1 IS NOT NULL)
    AND COALESCE(ROUND(num(CODIGO)), 1) = 1
  GROUP BY 1 ORDER BY 1;
"))
print(v8_p218_cod1)
fwrite(v8_p218_cod1, "diagnosticos/salidas/v2_11f_p218_en_pasa_r02_cod1.csv")

# ==============================================================================
# G. V9 PROFUNDO: FACTOR_PRODUCTOR en TODOS los anios (2015-2025) vs fila CAP200AB
# ==============================================================================
cat("\n=== G. V9 PROFUNDO: FACTOR_PRODUCTOR TODOS LOS ANIOS (2015-2025) ===\n")
v9_all <- as.data.table(dbGetQuery(con, "
  WITH fac_c AS (
    SELECT
      ANIO_INT AS ANIO,
      LLAVE_UA_RAW AS LLAVE_UA,
      COUNT(DISTINCT ROUND(num(COALESCE(FACTOR_PRODUCTOR, FACTOR)), 6)) AS n_dist_cap200ab,
      MIN(num(COALESCE(FACTOR_PRODUCTOR, FACTOR))) AS fac_cap200ab
    FROM v_raw
    WHERE ROUND(num(RESFIN)) = 1 AND ROUND(num(P204_TIPO)) IN (1,2,3)
      AND num(P219_EQUIV_KG) > 0 AND num(P219_EQUIV_KG) < 9999999
      AND (P220_1_VAL IS NOT NULL OR P220_1_CANT_1 IS NOT NULL)
      AND COALESCE(ROUND(num(CODIGO)), 1) = 1
    GROUP BY 1, 2
  ),
  fac_m AS (
    SELECT ANIO, LLAVE_UA, COUNT(*) AS n_filas, MIN(FACTOR_PRODUCTOR) AS fac_parquet
    FROM v_mod WHERE CODIGO = 1
    GROUP BY 1, 2
  )
  SELECT
    m.ANIO,
    COUNT(*) AS n_uas_cod1,
    SUM(m.n_filas) AS n_filas_cod1,
    SUM(CASE WHEN c.n_dist_cap200ab > 1 THEN 1 ELSE 0 END) AS uas_conflicto_en_cap200ab,
    SUM(CASE WHEN ABS(m.fac_parquet - c.fac_cap200ab) > 1e-4 THEN 1 ELSE 0 END) AS uas_dif_parquet_vs_cap200ab,
    SUM(CASE WHEN ABS(m.fac_parquet - c.fac_cap200ab) > 1e-4 THEN m.n_filas ELSE 0 END) AS filas_dif_parquet_vs_cap200ab,
    ROUND(100.0 * SUM(CASE WHEN ABS(m.fac_parquet - c.fac_cap200ab) > 1e-4 THEN m.n_filas ELSE 0 END) / SUM(m.n_filas), 2) AS pct_filas_dif
  FROM fac_m m
  LEFT JOIN fac_c c USING (ANIO, LLAVE_UA)
  GROUP BY 1 ORDER BY 1;
"))
print(v9_all)
fwrite(v9_all, "diagnosticos/salidas/v2_11g_factor_todos_anios.csv")

# Identificar que filas/modulos aportan el FACTOR menor que MIN() eligio en 2021
v9_origen <- as.data.table(dbGetQuery(con, "
  WITH fac_c AS (
    SELECT LLAVE_UA_RAW AS LLAVE_UA, MIN(num(FACTOR)) AS fac_cap200ab
    FROM v_raw
    WHERE ANIO_INT = 2021
      AND ROUND(num(RESFIN)) = 1 AND ROUND(num(P204_TIPO)) IN (1,2,3)
      AND num(P219_EQUIV_KG) > 0 AND num(P219_EQUIV_KG) < 9999999
      AND (P220_1_VAL IS NOT NULL OR P220_1_CANT_1 IS NOT NULL)
      AND COALESCE(ROUND(num(CODIGO)), 1) = 1
    GROUP BY 1
  ),
  conf_rows AS (
    SELECT r.*
    FROM v_raw r
    INNER JOIN fac_c c ON r.LLAVE_UA_RAW = c.LLAVE_UA
    WHERE r.ANIO_INT = 2021 AND num(r.FACTOR) < c.fac_cap200ab - 1e-4
  )
  SELECT
    COUNT(*) AS n_filas_factor_menor_2021,
    COUNT(DISTINCT LLAVE_UA_RAW) AS n_uas_con_factor_menor,
    COUNT(P103) AS con_p103_cap100,
    COUNT(P110_1) AS con_p110_1_cap100b,
    COUNT(P204_TIPO) AS con_p204_cap200,
    COUNT(P236) AS con_p236_cap200e,
    COUNT(P301A_3) AS con_p301_cap300,
    COUNT(P701) AS con_p701_cap700,
    COUNT(P801) AS con_p801_cap800,
    COUNT(P1001A_TOTAL) AS con_p1001_cap1000,
    COUNT(P1103) AS con_p1103_cap1100
  FROM conf_rows;
"))
print(v9_origen)
fwrite(v9_origen, "diagnosticos/salidas/v2_11g_factor_2021_origen_menor.csv")

# ==============================================================================
# H. V10 PROFUNDO: 10 filas CODIGO=1 con P219_CANT_1 >= 9,999,999 y 8 con CANT_2 >= 999
# ==============================================================================
cat("\n=== H. V10 PROFUNDO: P219_CANT_1 >= 9,999,999 (COD=1) Y P219_CANT_2 >= 999 ===\n")
v10_cod1_big <- as.data.table(dbGetQuery(con, "
  SELECT ANIO_INT AS ANIO, CODIGO, P204_COD, P204_NOM, P219_UM,
         P219_CANT_1, P219_CANT_2, P219_EQUIV_KG, P217_SUP_ha, P217_SUP_1, P217_SUP_2
  FROM v_raw
  WHERE ROUND(num(RESFIN)) = 1 AND ROUND(num(P204_TIPO)) IN (1,2,3)
    AND num(P219_EQUIV_KG) > 0 AND num(P219_EQUIV_KG) < 9999999
    AND (P220_1_VAL IS NOT NULL OR P220_1_CANT_1 IS NOT NULL)
    AND COALESCE(ROUND(num(CODIGO)), 1) = 1
    AND (num(P219_CANT_1) >= 9999999 OR num(P219_CANT_2) >= 999)
  ORDER BY ANIO_INT, num(P219_CANT_1) DESC;
"))
print(v10_cod1_big)
fwrite(v10_cod1_big, "diagnosticos/salidas/v2_11h_cant1_cant2_anulados_cod1.csv")

# ==============================================================================
# I. V12 + EXTRAS: P212/P213 categorias exactas en DuckDB, ESTRATO, P1105 categorias, P236 NA 2021
# ==============================================================================
cat("\n=== I. V12 Y EXTRAS: P212/P213 EN DUCKDB, ESTRATO, P1105, P236 ===\n")
p212_cats <- as.data.table(dbGetQuery(con, "
  SELECT ANIO, CAST(ROUND(num(P212)) AS INTEGER) AS P212, COUNT(*) AS n
  FROM ena_db.ena_2015_2025
  WHERE ROUND(num(RESFIN)) = 1 AND ROUND(num(P204_TIPO)) IN (1,2,3)
    AND num(P219_EQUIV_KG) > 0 AND num(P219_EQUIV_KG) < 9999999
    AND (P220_1_VAL IS NOT NULL OR P220_1_CANT_1 IS NOT NULL)
    AND COALESCE(ROUND(num(CODIGO)), 1) = 1
  GROUP BY 1, 2 ORDER BY 1, 2;
"))
p213_cats <- as.data.table(dbGetQuery(con, "
  SELECT CAST(ROUND(num(P212)) AS INTEGER) AS P212,
         CAST(ROUND(num(P213)) AS INTEGER) AS P213,
         COUNT(*) AS n
  FROM ena_db.ena_2015_2025
  WHERE ROUND(num(RESFIN)) = 1 AND ROUND(num(P204_TIPO)) IN (1,2,3)
    AND num(P219_EQUIV_KG) > 0 AND num(P219_EQUIV_KG) < 9999999
    AND (P220_1_VAL IS NOT NULL OR P220_1_CANT_1 IS NOT NULL)
    AND COALESCE(ROUND(num(CODIGO)), 1) = 1
  GROUP BY 1, 2 ORDER BY 1, 2;
"))
print(p213_cats)
fwrite(p212_cats, "diagnosticos/salidas/v2_11i_p212_categorias_duckdb.csv")
fwrite(p213_cats, "diagnosticos/salidas/v2_11i_p212_x_p213_duckdb.csv")

# ESTRATO y CODIGO=2 en parquet
extras_pq <- as.data.table(dbGetQuery(con, "
  SELECT
    COUNT(*) AS n_total_parquet,
    SUM(CASE WHEN CODIGO = 1 THEN 1 ELSE 0 END) AS n_cod1,
    SUM(CASE WHEN CODIGO = 2 THEN 1 ELSE 0 END) AS n_cod2,
    SUM(CASE WHEN ESTRATO IS NULL THEN 1 ELSE 0 END) AS n_estrato_null,
    SUM(CASE WHEN ESTRATO IS NOT NULL THEN 1 ELSE 0 END) AS n_estrato_nonnull,
    SUM(CASE WHEN NSEGM IS NULL THEN 1 ELSE 0 END) AS n_nsegm_null
  FROM v_mod;
"))
print(extras_pq)
fwrite(extras_pq, "diagnosticos/salidas/v2_11i_estrato_y_codigo_parquet.csv")

# Categorias de P1105 y P1106 en parquet por anio (CODIGO=1)
p1105_pq <- as.data.table(dbGetQuery(con, "
  SELECT ANIO, P1105, COUNT(*) AS n
  FROM v_mod WHERE CODIGO = 1
  GROUP BY 1, 2 ORDER BY 1, 2;
"))
p1105_wide <- dcast(p1105_pq, P1105 ~ ANIO, value.var = "n", fill = 0)
print(p1105_wide)
fwrite(p1105_wide, "diagnosticos/salidas/v2_11i_p1105_por_anio_parquet.csv")

# Verificar que es el 1 registro con P236/P238/P240 NA en 2021 y si hay duplicados P234_COD con distinto valor
p236_conf <- as.data.table(dbGetQuery(con, "
  WITH e AS (
    SELECT ANIO_INT AS ANIO, LLAVE_UA_RAW AS LLAVE_UA, TRIM(P234_COD) AS cod,
           COUNT(*) AS n_e,
           COUNT(DISTINCT ROUND(num(P236))) AS d236,
           COUNT(DISTINCT ROUND(num(P238))) AS d238,
           COUNT(DISTINCT ROUND(num(P240))) AS d240
    FROM v_raw
    WHERE P234_COD IS NOT NULL AND TRIM(P234_COD) <> ''
    GROUP BY 1, 2, 3
  )
  SELECT ANIO,
         COUNT(*) AS pares_ua_cultivo,
         SUM(CASE WHEN n_e > 1 THEN 1 ELSE 0 END) AS pares_multi_fila,
         SUM(CASE WHEN d236 > 1 THEN 1 ELSE 0 END) AS conf_p236,
         SUM(CASE WHEN d238 > 1 THEN 1 ELSE 0 END) AS conf_p238,
         SUM(CASE WHEN d240 > 1 THEN 1 ELSE 0 END) AS conf_p240
  FROM e GROUP BY 1 ORDER BY 1;
"))
print(p236_conf)
fwrite(p236_conf, "diagnosticos/salidas/v2_11i_p236_conflictos_cap200e.csv")

# ==============================================================================
# J. CUANTIFICACION EXACTA BUG P217_SUP_ha (2015: P1202_EQUIV; 2018: ejemplos)
#    + Verificacion CAP200A vs P218A en 2025
# ==============================================================================
cat("\n=== J. BUG P217_SUP_ha (2015/2018) Y P218A EN 2025 ===\n")
v6_bug_2015 <- as.data.table(dbGetQuery(con, "
  WITH eq_puro AS (
    SELECT
      LLAVE_UA_RAW AS LLAVE_UA,
      MAX(num(P104_EQUIV_1) + COALESCE(num(P104_EQUIV_2),0)/10000.0) AS eq_p104_puro,
      MAX(num(P1202_EQUIV_1) + COALESCE(num(P1202_EQUIV_2),0)/10000.0) AS eq_p1202_puro,
      MAX(num(COALESCE(P104_EQUIV_1, P1202_EQUIV_1)) + COALESCE(num(COALESCE(P104_EQUIV_2, P1202_EQUIV_2)),0)/10000.0) AS eq_r02_max
    FROM v_raw
    WHERE ANIO_INT = 2015
    GROUP BY 1
  ),
  c15 AS (
    SELECT
      c.LLAVE_UA_RAW AS LLAVE_UA,
      (num(c.P217_SUP_1) + COALESCE(num(c.P217_SUP_2),0)/1000.0) AS raw_sup,
      e.eq_p104_puro,
      e.eq_p1202_puro,
      e.eq_r02_max
    FROM v_raw c
    LEFT JOIN eq_puro e ON c.LLAVE_UA_RAW = e.LLAVE_UA
    WHERE c.ANIO_INT = 2015
      AND ROUND(num(c.RESFIN)) = 1 AND ROUND(num(c.P204_TIPO)) IN (1,2,3)
      AND num(c.P219_EQUIV_KG) > 0 AND num(c.P219_EQUIV_KG) < 9999999
      AND (c.P220_1_VAL IS NOT NULL OR c.P220_1_CANT_1 IS NOT NULL)
      AND COALESCE(ROUND(num(c.CODIGO)), 1) = 1
  )
  SELECT
    COUNT(*) AS n_cod1_2015,
    SUM(CASE WHEN ABS(eq_r02_max - eq_p104_puro) > 1e-6 THEN 1 ELSE 0 END) AS filas_eq_contaminada_por_p1202,
    COUNT(DISTINCT CASE WHEN ABS(eq_r02_max - eq_p104_puro) > 1e-6 THEN LLAVE_UA END) AS uas_eq_contaminada_2015,
    ROUND(MEDIAN(CASE WHEN ABS(eq_r02_max - eq_p104_puro) > 1e-6 THEN eq_r02_max / NULLIF(eq_p104_puro,0) END), 2) AS med_factor_distorsion,
    ROUND(MAX(CASE WHEN ABS(eq_r02_max - eq_p104_puro) > 1e-6 THEN eq_r02_max / NULLIF(eq_p104_puro,0) END), 2) AS max_factor_distorsion,
    SUM(CASE WHEN ABS(eq_r02_max - eq_p104_puro) > 1e-6 AND (eq_r02_max / NULLIF(eq_p104_puro,0)) >= 100 THEN 1 ELSE 0 END) AS filas_distorsion_ge_100x
  FROM c15;
"))
print(v6_bug_2015)
fwrite(v6_bug_2015, "diagnosticos/salidas/v2_11j_p217_bug_p1202_equiv_2015.csv")

# Ejemplos de 2018 donde P217_SUP_ha > 10 * P104_SUP_ha
v6_ej_18 <- as.data.table(dbGetQuery(con, "
  WITH ua_info AS (
    SELECT LLAVE_UA_RAW AS LLAVE_UA,
           STRING_AGG(DISTINCT P1202_UM, '|') AS ums_p1202,
           MIN(num(P1202_EQUIV_1) + COALESCE(num(P1202_EQUIV_2),0)/10000.0) AS eq_min,
           MAX(num(P1202_EQUIV_1) + COALESCE(num(P1202_EQUIV_2),0)/10000.0) AS eq_max
    FROM v_raw WHERE ANIO_INT = 2018
    GROUP BY 1
  )
  SELECT m.ANIO, m.LLAVE_UA, m.P104_SUP_ha, m.P217_SUP_ha,
         ROUND(m.P217_SUP_ha / NULLIF(m.P104_SUP_ha, 0), 1) AS ratio,
         u.ums_p1202, u.eq_min, u.eq_max
  FROM v_mod m
  LEFT JOIN ua_info u ON m.LLAVE_UA = u.LLAVE_UA
  WHERE m.CODIGO = 1 AND m.ANIO = 2018 AND m.P217_SUP_ha > 10 * m.P104_SUP_ha
  ORDER BY ratio DESC;
"))
print(v6_ej_18)
fwrite(v6_ej_18, "diagnosticos/salidas/v2_11j_p217_gt_10x_2018_ejemplos.csv")

# En 2025: verificar si alguna fila CAP200A tiene P219_EQUIV_KG o P220_1_VAL/CANT_1
v8_2025 <- as.data.table(dbGetQuery(con, "
  SELECT MODULO_ORIGEN,
         COUNT(*) AS n_resfin1_t123,
         COUNT(P219_EQUIV_KG) AS con_p219_equiv,
         SUM(CASE WHEN num(P219_EQUIV_KG) > 0 THEN 1 ELSE 0 END) AS con_p219_equiv_pos,
         COUNT(P220_1_VAL) AS con_p220_val,
         COUNT(P220_1_CANT_1) AS con_p220_cant1,
         SUM(CASE WHEN TRIM(P218A) = '1' THEN 1 ELSE 0 END) AS p218a_1,
         SUM(CASE WHEN TRIM(P218A) = '2' THEN 1 ELSE 0 END) AS p218a_2
  FROM v_raw
  WHERE ANIO_INT = 2025 AND ROUND(num(RESFIN)) = 1 AND ROUND(num(P204_TIPO)) IN (1,2,3)
  GROUP BY 1 ORDER BY 1;
"))
print(v8_2025)
fwrite(v8_2025, "diagnosticos/salidas/v2_11j_cap200a_vs_cap200ab_2025.csv")

cat(sprintf("\nSCRIPT 11 COMPLETADO EN %.1f s.\n", as.numeric(difftime(Sys.time(), t0, units = "secs"))))
