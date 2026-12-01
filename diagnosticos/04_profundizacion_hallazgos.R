# ==============================================================================
# DIAGNOSTICO ENA 2014-2025 - SCRIPT 04
# Profundizacion forense sobre hallazgos criticos detectados en Tareas 1-3:
#   A. 2021 n_uas=68,885 y conflictos FACTOR / FACTOR_PRODUCTOR (todas las llaves y >=0)
#   B. Empresas 2024-2025 CCDD NULL por MODULO_ORIGEN y P101A
#   C. ESTRATO 2023 vs 2024 vs 2025 (y por CODIGO)
#   D. P105 (llave parcela) en 2023-2025: CAP200AB vs CAP200A
#   E. P1206 y P1227 (maquinaria) en ENA_2014_2024.csv
#   F. Salto 2022->2023 en P104_SUP_ha: descomposicion completa (REGION, P105 sum, percentiles, FACTOR)
#   G. Produccion > 100,000 kg: resumen por CODIGO, cultivo y rendimientos extremos
# ==============================================================================

library(DBI)
library(duckdb)
library(data.table)

dir.create("diagnosticos/salidas", showWarnings = FALSE, recursive = TRUE)

pq14 <- gsub("'", "''", normalizePath("diagnosticos/cache/raw_2014_2024_diag.parquet", winslash = "/", mustWork = TRUE))
pq25 <- gsub("'", "''", normalizePath("diagnosticos/cache/raw_2025_diag.parquet", winslash = "/", mustWork = TRUE))

con <- dbConnect(duckdb(), dbdir = ":memory:")
on.exit(try(dbDisconnect(con, shutdown = TRUE), silent = TRUE), add = TRUE)
dbExecute(con, "PRAGMA threads=2;")
dbExecute(con, "PRAGMA memory_limit='3GB';")
dbExecute(con, "SET preserve_insertion_order=false;")
dbExecute(con, "CREATE OR REPLACE MACRO num(x) AS TRY_CAST(NULLIF(TRIM(CAST(x AS VARCHAR)), '') AS DOUBLE);")

dbExecute(con, sprintf("
  CREATE TEMP VIEW v_raw AS
  SELECT
    *,
    CAST(num(ANIO) AS INTEGER) AS ANIO_INT,
    COALESCE(NSEGM, CONGLOMERADO) AS KEY_SEG,
    COALESCE(ID_PROD, NSELUA) AS KEY_PROD,
    CONCAT(
      CAST(CAST(num(ANIO) AS INTEGER) AS VARCHAR), '|',
      COALESCE(CCDD, 'NA'), '|', COALESCE(CCPP, 'NA'), '|', COALESCE(CCDI, 'NA'), '|',
      COALESCE(NSEGM, CONGLOMERADO, 'NA'), '|', COALESCE(ID_PROD, NSELUA, 'NA'), '|', COALESCE(UA, 'NA')
    ) AS UA_KEY,
    CONCAT(
      CAST(CAST(num(ANIO) AS INTEGER) AS VARCHAR), '|',
      COALESCE(NSEGM, CONGLOMERADO, 'NA'), '|', COALESCE(ID_PROD, NSELUA, 'NA'), '|', COALESCE(UA, 'NA')
    ) AS UA_KEY_SIN_UBIGEO
  FROM read_parquet(['%s', '%s']);
", pq14, pq25))

# ------------------------------------------------------------------------------
# A. Investigacion de 2021 (68,885 UAs) y conflictos de FACTOR / FACTOR_PRODUCTOR
# ------------------------------------------------------------------------------
cat("\n=== A1. FORMATO DE LLAVES EN 2021 vs 2022 ===\n")
a_2021 <- dbGetQuery(con, "
  SELECT
    ANIO_INT AS anio,
    LENGTH(CONGLOMERADO) AS len_cong,
    LENGTH(NSELUA) AS len_nselua,
    LENGTH(UA) AS len_ua,
    COUNT(*) AS n_filas,
    COUNT(DISTINCT UA_KEY) AS n_uas,
    MIN(CONGLOMERADO) AS ej_cong,
    MIN(NSELUA) AS ej_nselua,
    MIN(UA) AS ej_ua,
    COUNT(P204_TIPO) AS con_p204,
    COUNT(P103) AS con_p103,
    COUNT(P1103) AS con_p1103
  FROM v_raw
  WHERE ANIO_INT IN (2021, 2022)
  GROUP BY 1, 2, 3, 4
  ORDER BY 1, 5 DESC;
")
print(a_2021)

cat("\n=== A2. CONFLICTOS DE FACTOR_PRODUCTOR / FACTOR (CON Y SIN UBIGEO, INCLUYENDO 0) ===\n")
a_conf_sin <- as.data.table(dbGetQuery(con, "
  WITH f_ua AS (
    SELECT
      ANIO_INT AS anio,
      UA_KEY_SIN_UBIGEO AS key_ua,
      COUNT(*) AS n_filas,
      COUNT(DISTINCT ROUND(num(COALESCE(FACTOR_PRODUCTOR, FACTOR)), 6)) AS n_dist_all,
      COUNT(DISTINCT CASE WHEN num(COALESCE(FACTOR_PRODUCTOR, FACTOR)) > 0 THEN ROUND(num(COALESCE(FACTOR_PRODUCTOR, FACTOR)), 6) END) AS n_dist_pos,
      MIN(num(COALESCE(FACTOR_PRODUCTOR, FACTOR))) AS f_min_all,
      MIN(CASE WHEN num(COALESCE(FACTOR_PRODUCTOR, FACTOR)) > 0 THEN num(COALESCE(FACTOR_PRODUCTOR, FACTOR)) END) AS f_min_pos,
      MAX(num(COALESCE(FACTOR_PRODUCTOR, FACTOR))) AS f_max
    FROM v_raw
    WHERE COALESCE(FACTOR_PRODUCTOR, FACTOR) IS NOT NULL
    GROUP BY 1, 2
  )
  SELECT
    anio,
    COUNT(*) AS uas_key_sin_ubigeo,
    SUM(CASE WHEN n_dist_all > 1 THEN 1 ELSE 0 END) AS conf_incl_cero,
    SUM(CASE WHEN n_dist_pos > 1 THEN 1 ELSE 0 END) AS conf_solo_pos,
    ROUND(MEDIAN(CASE WHEN n_dist_pos > 1 THEN f_max / NULLIF(f_min_pos, 0) END), 4) AS ratio_p50,
    ROUND(QUANTILE_CONT(CASE WHEN n_dist_pos > 1 THEN f_max / NULLIF(f_min_pos, 0) END, 0.95), 4) AS ratio_p95,
    ROUND(MAX(CASE WHEN n_dist_pos > 1 THEN f_max / NULLIF(f_min_pos, 0) END), 4) AS ratio_max
  FROM f_ua
  GROUP BY 1 ORDER BY 1;
"))
print(a_conf_sin)
fwrite(a_conf_sin, "diagnosticos/salidas/t3_check12_conflictos_factor_sin_ubigeo.csv")

# Desagregacion de conflictos sin ubigeo en 2023-2025 por MODULO_ORIGEN y RESFIN (y 2025 incluyendo factor=0)
a_conf_2325 <- as.data.table(dbGetQuery(con, "
  WITH conf_ua AS (
    SELECT ANIO_INT AS anio, UA_KEY_SIN_UBIGEO AS key_ua,
           MIN(CASE WHEN num(COALESCE(FACTOR_PRODUCTOR, FACTOR)) > 0 THEN num(COALESCE(FACTOR_PRODUCTOR, FACTOR)) END) AS f_min_pos,
           MAX(num(COALESCE(FACTOR_PRODUCTOR, FACTOR))) AS f_max,
           COUNT(DISTINCT CASE WHEN num(COALESCE(FACTOR_PRODUCTOR, FACTOR)) > 0 THEN ROUND(num(COALESCE(FACTOR_PRODUCTOR, FACTOR)), 6) END) AS n_pos,
           COUNT(DISTINCT ROUND(num(COALESCE(FACTOR_PRODUCTOR, FACTOR)), 6)) AS n_all
    FROM v_raw
    WHERE COALESCE(FACTOR_PRODUCTOR, FACTOR) IS NOT NULL AND ANIO_INT >= 2023
    GROUP BY 1, 2
    HAVING n_all > 1
  )
  SELECT
    r.ANIO_INT AS anio,
    CASE WHEN c.n_pos > 1 THEN 'MULTI_POS' ELSE 'CERO_VS_POS' END AS tipo_conflicto,
    COALESCE(r.MODULO_ORIGEN, 'SIN_MOD') AS MODULO_ORIGEN,
    COALESCE(CAST(ROUND(num(r.RESFIN)) AS VARCHAR), 'NA') AS RESFIN,
    COALESCE(CAST(ROUND(num(r.CODIGO)) AS VARCHAR), 'NA') AS CODIGO,
    COUNT(*) AS n_filas,
    COUNT(DISTINCT r.UA_KEY_SIN_UBIGEO) AS n_uas,
    ROUND(MIN(num(COALESCE(r.FACTOR_PRODUCTOR, r.FACTOR))), 4) AS f_min,
    ROUND(MAX(num(COALESCE(r.FACTOR_PRODUCTOR, r.FACTOR))), 4) AS f_max,
    ROUND(MEDIAN(c.f_max / NULLIF(c.f_min_pos, 0)), 4) AS med_ratio_pos,
    ROUND(MAX(c.f_max / NULLIF(c.f_min_pos, 0)), 4) AS max_ratio_pos
  FROM v_raw r
  INNER JOIN conf_ua c ON r.ANIO_INT = c.anio AND r.UA_KEY_SIN_UBIGEO = c.key_ua
  WHERE COALESCE(r.FACTOR_PRODUCTOR, r.FACTOR) IS NOT NULL
  GROUP BY 1, 2, 3, 4, 5
  ORDER BY 1, 2, 6 DESC;
"))
cat("\n=== A3. CONFLICTOS 2023-2025 (KEY SIN UBIGEO / INCL CERO) ===\n")
print(a_conf_2325[1:min(40, .N)])
fwrite(a_conf_2325, "diagnosticos/salidas/t3_check12_conflictos_2023_2025_detalle.csv")

# Tambien revisar conflictos con UA_KEY COMPLETA incluyendo FACTOR=0 en 2023-2025!
a_conf_full0 <- as.data.table(dbGetQuery(con, "
  WITH f_ua AS (
    SELECT
      ANIO_INT AS anio,
      UA_KEY,
      COUNT(DISTINCT ROUND(num(COALESCE(FACTOR_PRODUCTOR, FACTOR)), 6)) AS n_dist_all,
      SUM(CASE WHEN num(COALESCE(FACTOR_PRODUCTOR, FACTOR)) = 0 THEN 1 ELSE 0 END) AS n_ceros,
      MIN(CASE WHEN num(COALESCE(FACTOR_PRODUCTOR, FACTOR)) > 0 THEN num(COALESCE(FACTOR_PRODUCTOR, FACTOR)) END) AS f_min_pos,
      MAX(num(COALESCE(FACTOR_PRODUCTOR, FACTOR))) AS f_max
    FROM v_raw
    WHERE COALESCE(FACTOR_PRODUCTOR, FACTOR) IS NOT NULL
    GROUP BY 1, 2
  )
  SELECT
    anio,
    COUNT(*) AS total_uas,
    SUM(CASE WHEN n_dist_all > 1 THEN 1 ELSE 0 END) AS uas_conflicto_incl_cero,
    SUM(CASE WHEN n_dist_all > 1 AND n_ceros > 0 THEN 1 ELSE 0 END) AS uas_conf_con_cero,
    SUM(CASE WHEN n_dist_all > 1 AND n_ceros = 0 THEN 1 ELSE 0 END) AS uas_conf_sin_cero
  FROM f_ua
  GROUP BY 1 ORDER BY 1;
"))
cat("\n=== A4. CONFLICTOS UA_KEY COMPLETA INCLUYENDO FACTOR=0 ===\n")
print(a_conf_full0)
fwrite(a_conf_full0, "diagnosticos/salidas/t3_check12_conflictos_ua_completa_incl_cero.csv")

# En 2021: por que 3,290 UAs tienen conflicto de FACTOR? Revisar si hay UAs con distinto CCDD o distinto RESFIN o si NSELUA tiene ceros a la izquierda
a_2021_ex <- dbGetQuery(con, "
  WITH conf21 AS (
    SELECT UA_KEY, COUNT(DISTINCT ROUND(num(FACTOR),6)) AS nf, MIN(num(FACTOR)) AS fmin, MAX(num(FACTOR)) AS fmax
    FROM v_raw WHERE ANIO_INT = 2021 AND num(FACTOR) > 0
    GROUP BY 1 HAVING nf > 1
  )
  SELECT
    CASE
      WHEN r.P204_TIPO IS NOT NULL THEN 'Cap200_cultivo'
      WHEN r.P1103 IS NOT NULL THEN 'Cap1100_persona'
      WHEN r.P103 IS NOT NULL THEN 'Cap100_UA'
      WHEN r.P110_1 IS NOT NULL THEN 'Cap100_parcela'
      WHEN r.P236 IS NOT NULL THEN 'Cap200E_insumos'
      WHEN r.P701 IS NOT NULL THEN 'Cap700'
      WHEN r.P1001A_TOTAL IS NOT NULL THEN 'Cap1000'
      ELSE 'Otro_modulo'
    END AS modulo_inferido,
    COUNT(*) AS n_filas,
    COUNT(DISTINCT r.UA_KEY) AS n_uas,
    ROUND(MEDIAN(num(r.FACTOR)), 3) AS med_fac,
    ROUND(MIN(num(r.FACTOR)), 3) AS min_fac,
    ROUND(MAX(num(r.FACTOR)), 3) AS max_fac
  FROM v_raw r
  INNER JOIN conf21 c ON r.UA_KEY = c.UA_KEY
  WHERE r.ANIO_INT = 2021 AND num(r.FACTOR) > 0
  GROUP BY 1 ORDER BY 2 DESC;
")
cat("\n=== A5. CONFLICTOS 2021 POR MODULO INFERIDO ===\n")
print(a_2021_ex)

# ------------------------------------------------------------------------------
# B. Empresas 2024-2025: por que CCDD es NULL en algunas filas y no en otras
# ------------------------------------------------------------------------------
cat("\n=== B. EMPRESAS (CODIGO=2) 2024-2025: CCDD NULL vs NO NULL ===\n")
b_emp <- as.data.table(dbGetQuery(con, "
  SELECT
    ANIO_INT AS anio,
    COALESCE(MODULO_ORIGEN, '2024_SIN_MOD') AS MODULO_ORIGEN,
    COALESCE(P101A, 'NA') AS P101A,
    CASE WHEN CCDD IS NULL THEN 'CCDD_NULL' ELSE 'CCDD_OK' END AS estado_ccdd,
    COUNT(*) AS n_filas,
    COUNT(DISTINCT UA_KEY_SIN_UBIGEO) AS n_uas,
    COUNT(P204_TIPO) AS con_p204
  FROM v_raw
  WHERE ANIO_INT IN (2024, 2025) AND ROUND(num(CODIGO)) = 2
  GROUP BY 1, 2, 3, 4
  ORDER BY 1, 5 DESC;
"))
print(b_emp[1:min(35, .N)])
fwrite(b_emp, "diagnosticos/salidas/t3_check10_empresas_2024_2025_ccdd_detalle.csv")

# ------------------------------------------------------------------------------
# C. ESTRATO valores en 2024 y top 15 en 2025, y cruce con CODIGO
# ------------------------------------------------------------------------------
cat("\n=== C. ESTRATO EN 2023, 2024, 2025 POR CODIGO ===\n")
c_est <- as.data.table(dbGetQuery(con, "
  SELECT
    ANIO_INT AS anio,
    COALESCE(CAST(ROUND(num(CODIGO)) AS VARCHAR), 'NA') AS CODIGO,
    COUNT(*) AS n_total,
    COUNT(ESTRATO) AS n_estrato,
    COUNT(DISTINCT ESTRATO) AS dist_estrato,
    MIN(ESTRATO) AS ej_min,
    MAX(ESTRATO) AS ej_max
  FROM v_raw
  WHERE ANIO_INT >= 2014
  GROUP BY 1, 2
  ORDER BY 1, 2;
"))
print(c_est)
fwrite(c_est, "diagnosticos/salidas/t3_check11_estrato_por_codigo.csv")

cat("\nValores exactos de ESTRATO en 2024:\n")
print(dbGetQuery(con, "SELECT ESTRATO, CODIGO, COUNT(*) AS n FROM v_raw WHERE ANIO_INT = 2024 GROUP BY 1, 2 ORDER BY 3 DESC;"))
cat("\nTop 15 valores de ESTRATO en 2025:\n")
print(dbGetQuery(con, "SELECT ESTRATO, CODIGO, COUNT(*) AS n FROM v_raw WHERE ANIO_INT = 2025 GROUP BY 1, 2 ORDER BY 3 DESC LIMIT 15;"))

# ------------------------------------------------------------------------------
# D. P105 (llave parcela) en 2023-2025: CAP200AB (P219 valido) vs CAP200A
# ------------------------------------------------------------------------------
cat("\n=== D. LLAVE PARCELA P105/P105_N EN CULTIVOS VALIDOS (CAP200AB) vs CAP200A ===\n")
d_p105 <- as.data.table(dbGetQuery(con, "
  SELECT
    ANIO_INT AS anio,
    CASE WHEN num(P219_EQUIV_KG) > 0 AND num(P219_EQUIV_KG) < 9999999 THEN 'CAP200AB_valido' ELSE 'CAP200A_pasto_cortes' END AS subtabla,
    COUNT(*) AS n_cultivos,
    COUNT(COALESCE(P105, P105_N)) AS con_llave_parcela,
    SUM(CASE WHEN COALESCE(P105, P105_N) IS NULL THEN 1 ELSE 0 END) AS sin_llave_parcela,
    ROUND(100.0 * COUNT(COALESCE(P105, P105_N)) / COUNT(*), 2) AS pct_con_llave
  FROM v_raw
  WHERE ROUND(num(RESFIN)) = 1 AND ROUND(num(P204_TIPO)) IN (1,2,3)
  GROUP BY 1, 2
  ORDER BY 1, 2;
"))
print(d_p105)
fwrite(d_p105, "diagnosticos/salidas/t3_check06_p105_por_subtabla.csv")

# ------------------------------------------------------------------------------
# E. Verificar P1227 (y columnas maquinaria) en ENA_2014_2024.csv
# ------------------------------------------------------------------------------
cat("\n=== E. BUSQUEDA DE P1227 Y COLUMNAS DE MAQUINARIA EN ENA_2014_2024.csv ===\n")
dic14 <- fread("data/raw/resultado_variables_2014-2024.csv", encoding = "UTF-8")
maq_vars <- dic14[grepl("maquin|equipo|P1206|P1227", etiqueta, ignore.case = TRUE) | grepl("P1206|P1227", variable, ignore.case = TRUE)]
print(maq_vars[, .(variable, etiqueta, `%_faltantes`)])
fwrite(maq_vars[, .(variable, etiqueta, formato_spss, `%_faltantes`)], "diagnosticos/salidas/t3_check05_maquinaria_variables_2014_2024.csv")

# Consultar rapidamente P1227 directo del CSV 2014-2024? Primero ver si existe en header!
con14 <- file("data/raw/ENA_2014_2024.csv", open = "r", encoding = "UTF-8")
h14 <- scan(text = sub("^\ufeff", "", readLines(con14, n = 1, warn = FALSE)), sep = ",", what = character(), quiet = TRUE)
close(con14)
cat("P1227 en ENA_2014_2024.csv:", "P1227" %in% h14, "\n")

# ------------------------------------------------------------------------------
# F. Salto 2022->2023 en P104_SUP_ha: descomposicion profunda
# ------------------------------------------------------------------------------
cat("\n=== F. DESCOMPOSICION DEL SALTO 2022->2023 EN P104_SUP_ha ===\n")
f_reg <- as.data.table(dbGetQuery(con, "
  WITH ua AS (
    SELECT
      ANIO_INT AS anio,
      UA_KEY,
      MIN(ROUND(num(REGION))) AS reg,
      MIN(ROUND(num(CODIGO))) AS cod,
      MIN(num(COALESCE(FACTOR_PRODUCTOR, FACTOR))) AS fac,
      COALESCE(
        MIN(CASE WHEN num(P104_SUP_ha) >= 0 THEN num(P104_SUP_ha) END),
        MAX((num(COALESCE(P104_ENT, P104_SUP_1, P1202_ENT)) + COALESCE(num(COALESCE(P104_DEC, P104_SUP_2, P1202_DEC)),0)/1000.0) *
            (num(COALESCE(P104_EQUIV_1, P1202_EQUIV_1)) + COALESCE(num(COALESCE(P104_EQUIV_2, P1202_EQUIV_2)),0)/10000.0))
      ) AS p104_ha,
      SUM(CASE WHEN num(P105_SUP_ha) > 0 THEN num(P105_SUP_ha) END) AS sum_p105_ha,
      MIN(CASE WHEN ANIO_INT >= 2023 THEN num(P102) WHEN ANIO_INT = 2018 THEN num(P1201) ELSE num(P103) END) AS n_parcelas
    FROM v_raw
    WHERE ROUND(num(RESFIN)) = 1
    GROUP BY 1, 2
  )
  SELECT
    anio,
    COUNT(*) AS n_ua,
    ROUND(100.0*SUM(CASE WHEN reg=1 THEN 1 ELSE 0 END)/COUNT(*), 2) AS pct_costa_nopond,
    ROUND(100.0*SUM(CASE WHEN reg=2 THEN 1 ELSE 0 END)/COUNT(*), 2) AS pct_sierra_nopond,
    ROUND(100.0*SUM(CASE WHEN reg=3 THEN 1 ELSE 0 END)/COUNT(*), 2) AS pct_selva_nopond,
    ROUND(100.0*SUM(CASE WHEN reg=1 THEN fac ELSE 0 END)/NULLIF(SUM(fac),0), 2) AS pct_costa_pond,
    ROUND(100.0*SUM(CASE WHEN reg=2 THEN fac ELSE 0 END)/NULLIF(SUM(fac),0), 2) AS pct_sierra_pond,
    ROUND(100.0*SUM(CASE WHEN reg=3 THEN fac ELSE 0 END)/NULLIF(SUM(fac),0), 2) AS pct_selva_pond,
    ROUND(QUANTILE_CONT(p104_ha, 0.10), 4) AS p104_p10,
    ROUND(QUANTILE_CONT(p104_ha, 0.25), 4) AS p104_p25,
    ROUND(QUANTILE_CONT(p104_ha, 0.50), 4) AS p104_p50,
    ROUND(QUANTILE_CONT(p104_ha, 0.75), 4) AS p104_p75,
    ROUND(QUANTILE_CONT(p104_ha, 0.90), 4) AS p104_p90,
    ROUND(MEDIAN(sum_p105_ha), 4) AS med_sum_p105_ha,
    ROUND(MEDIAN(n_parcelas), 2) AS med_parcelas,
    ROUND(AVG(n_parcelas), 3) AS mean_parcelas,
    ROUND(CORR(LN(NULLIF(p104_ha,0)+0.001), LN(NULLIF(fac,0)+0.001)), 4) AS corr_log_p104_log_fac,
    ROUND(SUM(CASE WHEN p104_ha IS NOT NULL THEN fac ELSE 0 END), 0) AS suma_factores_ua_con_p104
  FROM ua
  WHERE anio >= 2015
  GROUP BY 1 ORDER BY 1;
"))
print(f_reg)
fwrite(f_reg, "diagnosticos/salidas/t3_check02_descomposicion_salto_2022_2023.csv")

# ------------------------------------------------------------------------------
# G. Resumen de produccion > 100,000 kg por CODIGO, cultivo y rendimientos extremos
# ------------------------------------------------------------------------------
cat("\n=== G. PRODUCCION > 100,000 KG: RESUMEN POR CODIGO Y TOP CULTIVOS ===\n")
gt100 <- fread("diagnosticos/salidas/t3_check03_produccion_gt_100000kg.csv")
g_cod <- gt100[, .(
  n_filas = .N,
  n_equiv_gt1000 = sum(p219_equiv_kg > 1000, na.rm = TRUE),
  n_rend_gt250k = sum(rendimiento_kg_ha > 250000, na.rm = TRUE),
  med_prod_kg = round(median(prod_kg, na.rm = TRUE), 1),
  max_prod_kg = round(max(prod_kg, na.rm = TRUE), 1),
  med_sup_ha = round(median(sup_ha, na.rm = TRUE), 2),
  med_rend_kgha = round(median(rendimiento_kg_ha, na.rm = TRUE), 1)
), by = CODIGO]
print(g_cod)

g_cult <- gt100[, .(
  n_filas = .N,
  n_nat = sum(CODIGO == 1, na.rm = TRUE),
  n_emp = sum(CODIGO == 2, na.rm = TRUE),
  med_prod_kg = round(median(prod_kg, na.rm = TRUE), 0),
  max_prod_kg = round(max(prod_kg, na.rm = TRUE), 0),
  med_sup_ha = round(median(sup_ha, na.rm = TRUE), 2),
  med_rend_kgha = round(median(rendimiento_kg_ha, na.rm = TRUE), 0),
  p99_rend_kgha = round(quantile(rendimiento_kg_ha, 0.99, na.rm = TRUE), 0)
), by = .(P204_COD, P204_NOM)][order(-n_filas)][1:20]
print(g_cult)
fwrite(g_cult, "diagnosticos/salidas/t3_check03_gt100k_resumen_cultivos.csv")

# Tambien listar top 25 outliers con rendimiento > 500,000 kg/ha o P219_EQUIV_KG > 1000
g_out <- gt100[rendimiento_kg_ha > 500000 | p219_equiv_kg > 1000][order(-rendimiento_kg_ha)][1:30]
cat("\nTop 15 casos con rendimiento > 500,000 kg/ha o equiv > 1000:\n")
print(g_out[1:15, .(anio, CODIGO, P204_COD, P204_NOM, P219_UM, p219_cant_1, p219_equiv_kg, prod_kg, sup_ha, rendimiento_kg_ha)])
fwrite(g_out, "diagnosticos/salidas/t3_check03_gt100k_outliers_rendimiento.csv")
