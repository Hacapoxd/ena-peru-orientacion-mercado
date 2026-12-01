# ==============================================================================
# DIAGNOSTICO VERIFICACION PIPELINE (V2) - SCRIPT 10
# Verifica empiricamente las 13 comprobaciones obligatorias sobre:
#   - data/processed/dataset_modelo_2015_2025.parquet
#   - data/processed/ENA_2015_2025.duckdb (READ_ONLY)
#   - diagnosticos/cache/raw_2014_2024_diag.parquet y raw_2025_diag.parquet
# Solo lectura sobre data/, R/, docs/. Todo se escribe en diagnosticos/salidas/v2_*.csv
# ==============================================================================

library(DBI)
library(duckdb)
library(data.table)

t0 <- Sys.time()
dir.create("diagnosticos/salidas", showWarnings = FALSE, recursive = TRUE)

pq14   <- gsub("'", "''", normalizePath("diagnosticos/cache/raw_2014_2024_diag.parquet", winslash = "/", mustWork = TRUE))
pq25   <- gsub("'", "''", normalizePath("diagnosticos/cache/raw_2025_diag.parquet", winslash = "/", mustWork = TRUE))
pq_mod <- gsub("'", "''", normalizePath("data/processed/dataset_modelo_2015_2025.parquet", winslash = "/", mustWork = TRUE))
db_ena <- gsub("'", "''", normalizePath("data/processed/ENA_2015_2025.duckdb", winslash = "/", mustWork = TRUE))

tmp_duck <- file.path(tempdir(), "diag_v2_10")
dir.create(tmp_duck, showWarnings = FALSE, recursive = TRUE)
on.exit(unlink(tmp_duck, recursive = TRUE), add = TRUE)
tmp_duck_norm <- gsub("'", "''", normalizePath(tmp_duck, winslash = "/", mustWork = FALSE))

con <- dbConnect(duckdb(), dbdir = ":memory:")
on.exit(try(dbDisconnect(con, shutdown = TRUE), silent = TRUE), add = TRUE)
dbExecute(con, "PRAGMA threads=2;")
dbExecute(con, "PRAGMA memory_limit='3GB';")
dbExecute(con, "SET preserve_insertion_order=false;")
dbExecute(con, sprintf("PRAGMA temp_directory='%s';", tmp_duck_norm))
dbExecute(con, "CREATE OR REPLACE MACRO num(x) AS TRY_CAST(NULLIF(TRIM(CAST(x AS VARCHAR)), '') AS DOUBLE);")

# Attach ENA_2015_2025.duckdb en modo READ_ONLY
dbExecute(con, sprintf("ATTACH '%s' AS src_db (READ_ONLY);", db_ena))
dbExecute(con, "CREATE TEMP VIEW v_db AS SELECT *, CAST(num(ANIO) AS INTEGER) AS ANIO_INT FROM src_db.ena_2015_2025;")
dbExecute(con, sprintf("CREATE TEMP VIEW v_mod AS SELECT * FROM read_parquet('%s');", pq_mod))
dbExecute(con, sprintf("
  CREATE TEMP VIEW v_raw AS
  SELECT
    *,
    CAST(num(ANIO) AS INTEGER) AS ANIO_INT,
    COALESCE(NSEGM, CONGLOMERADO) AS KEY_SEG,
    COALESCE(ID_PROD, NSELUA) AS KEY_PROD,
    CONCAT(
      CAST(CAST(num(ANIO) AS INTEGER) AS VARCHAR), '_',
      COALESCE(CCDD, 'NA'), '_', COALESCE(CCPP, 'NA'), '_', COALESCE(CCDI, 'NA'), '_',
      COALESCE(NSEGM, CONGLOMERADO, 'NA'), '_', COALESCE(ID_PROD, NSELUA, 'NA'), '_', COALESCE(UA, 'NA')
    ) AS LLAVE_UA_RAW
  FROM read_parquet(['%s', '%s'])
  WHERE CAST(num(ANIO) AS INTEGER) >= 2015;
", pq14, pq25))

cat("=== 0. ESQUEMA Y CONTEO GENERAL DEL PARQUET (TOTAL vs CODIGO=1) ===\n")
cols_mod <- dbGetQuery(con, "DESCRIBE v_mod;")
cols_db  <- dbGetQuery(con, "DESCRIBE v_db;")
fwrite(as.data.table(cols_mod), "diagnosticos/salidas/v2_00_esquema_parquet.csv")
print(dbGetQuery(con, "
  SELECT ANIO, COUNT(*) AS n_total,
         SUM(CASE WHEN CODIGO = 1 THEN 1 ELSE 0 END) AS n_cod1,
         SUM(CASE WHEN CODIGO = 2 THEN 1 ELSE 0 END) AS n_cod2
  FROM v_mod GROUP BY 1 ORDER BY 1;
"))

# ==============================================================================
# VERIFICACION 1: NUM_PARCELAS (Parquet actual vs Armonizado correcto vs P103 cruda)
# ==============================================================================
cat("\n=== VERIFICACION 1: NUM_PARCELAS ===\n")
v1 <- as.data.table(dbGetQuery(con, "
  WITH raw_parc AS (
    SELECT
      ANIO_INT AS ANIO,
      LLAVE_UA_RAW AS LLAVE_UA,
      MIN(CASE WHEN ANIO_INT >= 2023 THEN CASE WHEN ROUND(num(P102)) BETWEEN 1 AND 500 THEN ROUND(num(P102)) END
               WHEN ANIO_INT = 2018  THEN CASE WHEN ROUND(num(P1201)) BETWEEN 1 AND 500 THEN ROUND(num(P1201)) END
               ELSE                       CASE WHEN ROUND(num(P103)) BETWEEN 1 AND 500 THEN ROUND(num(P103)) END END) AS arm_correcto,
      MIN(CASE WHEN ROUND(num(P103)) BETWEEN 1 AND 500 THEN ROUND(num(P103)) END) AS solo_p103,
      MIN(CASE WHEN ROUND(num(P102)) BETWEEN 1 AND 500 THEN ROUND(num(P102)) END) AS solo_p102,
      MIN(CASE WHEN ROUND(num(P1201)) BETWEEN 1 AND 500 THEN ROUND(num(P1201)) END) AS solo_p1201,
      -- Verificar valores fuera de 1..500
      SUM(CASE WHEN ANIO_INT >= 2023 AND num(P102) IS NOT NULL AND NOT (ROUND(num(P102)) BETWEEN 1 AND 500) THEN 1
               WHEN ANIO_INT = 2018  AND num(P1201) IS NOT NULL AND NOT (ROUND(num(P1201)) BETWEEN 1 AND 500) THEN 1
               WHEN ANIO_INT NOT IN (2018, 2023, 2024, 2025) AND num(P103) IS NOT NULL AND NOT (ROUND(num(P103)) BETWEEN 1 AND 500) THEN 1
               ELSE 0 END) AS n_fuera_1_500
    FROM v_raw
    GROUP BY 1, 2
  )
  SELECT
    m.ANIO,
    COUNT(*) AS n_cod1,
    SUM(CASE WHEN m.NUM_PARCELAS IS NULL THEN 1 ELSE 0 END) AS na_parquet,
    ROUND(100.0 * SUM(CASE WHEN m.NUM_PARCELAS IS NULL THEN 1 ELSE 0 END) / COUNT(*), 3) AS pct_na_parquet,
    ROUND(MEDIAN(m.NUM_PARCELAS), 2) AS med_parquet,
    ROUND(MEDIAN(r.arm_correcto), 2) AS med_armonizado_correcto,
    ROUND(MEDIAN(r.solo_p103), 2) AS med_solo_p103,
    ROUND(MEDIAN(r.solo_p102), 2) AS med_solo_p102,
    ROUND(MEDIAN(r.solo_p1201), 2) AS med_solo_p1201,
    SUM(CASE WHEN m.NUM_PARCELAS IS DISTINCT FROM r.arm_correcto THEN 1 ELSE 0 END) AS filas_difieren_de_correcto,
    SUM(CASE WHEN m.NUM_PARCELAS IS DISTINCT FROM r.solo_p103 THEN 1 ELSE 0 END) AS filas_difieren_de_p103,
    SUM(CASE WHEN r.n_fuera_1_500 > 0 THEN 1 ELSE 0 END) AS filas_con_raw_fuera_1_500
  FROM v_mod m
  LEFT JOIN raw_parc r ON m.ANIO = r.ANIO AND m.LLAVE_UA = r.LLAVE_UA
  WHERE m.CODIGO = 1
  GROUP BY 1 ORDER BY 1;
"))
print(v1)
fwrite(v1, "diagnosticos/salidas/v2_01_num_parcelas.csv")

# ==============================================================================
# VERIFICACION 2: Uniones en 2021 (UA con ceros '0001') + % NA 2021 vs 2019 y 2022
# ==============================================================================
cat("\n=== VERIFICACION 2: UNIONES 2021 Y UA CON CEROS ===\n")
v2_ua <- as.data.table(dbGetQuery(con, "
  WITH c21 AS (
    SELECT
      LLAVE_UA_RAW,
      CONCAT('2021_', COALESCE(CCDD,'NA'), '_', COALESCE(CCPP,'NA'), '_', COALESCE(CCDI,'NA'), '_',
             COALESCE(KEY_SEG,'NA'), '_', COALESCE(KEY_PROD,'NA'), '_',
             COALESCE(CAST(TRY_CAST(UA AS INTEGER) AS VARCHAR), UA, 'NA')) AS LLAVE_NORM,
      TRIM(P204_COD) AS P204_COD,
      UA, LENGTH(UA) AS len_ua
    FROM v_raw
    WHERE ANIO_INT = 2021 AND ROUND(num(RESFIN)) = 1 AND ROUND(num(P204_TIPO)) IN (1,2,3)
      AND num(P219_EQUIV_KG) > 0 AND num(P219_EQUIV_KG) < 9999999
      AND (P220_1_VAL IS NOT NULL OR P220_1_CANT_1 IS NOT NULL)
  ),
  p_raw AS (
    SELECT LLAVE_UA_RAW,
           MAX(CASE WHEN P104_SUP_ha IS NOT NULL OR P104_ENT IS NOT NULL OR P104_SUP_1 IS NOT NULL THEN 1 ELSE 0 END) AS has_p104,
           MAX(CASE WHEN ROUND(num(P1102))=1 AND P1103 IS NOT NULL THEN 1 ELSE 0 END) AS has_p1103,
           MAX(CASE WHEN ROUND(num(P1102))=1 AND ROUND(num(P1104_A)) BETWEEN 15 AND 97 THEN 1 ELSE 0 END) AS has_p1104a,
           MAX(CASE WHEN ROUND(num(P1102))=1 AND ROUND(num(P1105)) BETWEEN 1 AND 10 THEN 1 ELSE 0 END) AS has_p1105,
           MAX(CASE WHEN P701 IS NOT NULL THEN 1 ELSE 0 END) AS has_p701,
           MAX(CASE WHEN P801 IS NOT NULL THEN 1 ELSE 0 END) AS has_p801,
           MAX(CASE WHEN P901 IS NOT NULL THEN 1 ELSE 0 END) AS has_p901,
           MAX(CASE WHEN P1001A_TOTAL IS NOT NULL THEN 1 ELSE 0 END) AS has_p1001a
    FROM v_raw WHERE ANIO_INT = 2021 GROUP BY 1
  ),
  p_norm AS (
    SELECT CONCAT('2021_', COALESCE(CCDD,'NA'), '_', COALESCE(CCPP,'NA'), '_', COALESCE(CCDI,'NA'), '_',
                  COALESCE(KEY_SEG,'NA'), '_', COALESCE(KEY_PROD,'NA'), '_',
                  COALESCE(CAST(TRY_CAST(UA AS INTEGER) AS VARCHAR), UA, 'NA')) AS LLAVE_NORM,
           MAX(CASE WHEN P104_SUP_ha IS NOT NULL OR P104_ENT IS NOT NULL OR P104_SUP_1 IS NOT NULL THEN 1 ELSE 0 END) AS has_p104,
           MAX(CASE WHEN ROUND(num(P1102))=1 AND P1103 IS NOT NULL THEN 1 ELSE 0 END) AS has_p1103,
           MAX(CASE WHEN ROUND(num(P1102))=1 AND ROUND(num(P1104_A)) BETWEEN 15 AND 97 THEN 1 ELSE 0 END) AS has_p1104a,
           MAX(CASE WHEN ROUND(num(P1102))=1 AND ROUND(num(P1105)) BETWEEN 1 AND 10 THEN 1 ELSE 0 END) AS has_p1105,
           MAX(CASE WHEN P701 IS NOT NULL THEN 1 ELSE 0 END) AS has_p701,
           MAX(CASE WHEN P801 IS NOT NULL THEN 1 ELSE 0 END) AS has_p801,
           MAX(CASE WHEN P1001A_TOTAL IS NOT NULL THEN 1 ELSE 0 END) AS has_p1001a
    FROM v_raw WHERE ANIO_INT = 2021 GROUP BY 1
  ),
  e_raw AS (
    SELECT DISTINCT LLAVE_UA_RAW, TRIM(P234_COD) AS P234_COD
    FROM v_raw WHERE ANIO_INT = 2021 AND P234_COD IS NOT NULL AND (P236 IS NOT NULL OR P238 IS NOT NULL OR P240 IS NOT NULL)
  ),
  e_norm AS (
    SELECT DISTINCT CONCAT('2021_', COALESCE(CCDD,'NA'), '_', COALESCE(CCPP,'NA'), '_', COALESCE(CCDI,'NA'), '_',
                           COALESCE(KEY_SEG,'NA'), '_', COALESCE(KEY_PROD,'NA'), '_',
                           COALESCE(CAST(TRY_CAST(UA AS INTEGER) AS VARCHAR), UA, 'NA')) AS LLAVE_NORM,
                    TRIM(P234_COD) AS P234_COD
    FROM v_raw WHERE ANIO_INT = 2021 AND P234_COD IS NOT NULL AND (P236 IS NOT NULL OR P238 IS NOT NULL OR P240 IS NOT NULL)
  )
  SELECT
    COUNT(*) AS n_cultivos_2021_cap200ab,
    SUM(CASE WHEN c.len_ua = 4 THEN 1 ELSE 0 END) AS cult_con_ua_4dig,
    SUM(CASE WHEN pr.LLAVE_UA_RAW IS NULL THEN 1 ELSE 0 END) AS sin_perfil_raw,
    SUM(CASE WHEN COALESCE(pr.has_p104,0)=0 THEN 1 ELSE 0 END) AS sin_p104_raw,
    SUM(CASE WHEN COALESCE(pn.has_p104,0)=0 THEN 1 ELSE 0 END) AS sin_p104_norm,
    SUM(CASE WHEN COALESCE(pr.has_p1103,0)=0 THEN 1 ELSE 0 END) AS sin_p1103_raw,
    SUM(CASE WHEN COALESCE(pn.has_p1103,0)=0 THEN 1 ELSE 0 END) AS sin_p1103_norm,
    SUM(CASE WHEN COALESCE(pr.has_p1104a,0)=0 THEN 1 ELSE 0 END) AS sin_p1104a_raw,
    SUM(CASE WHEN COALESCE(pn.has_p1104a,0)=0 THEN 1 ELSE 0 END) AS sin_p1104a_norm,
    SUM(CASE WHEN COALESCE(pr.has_p1105,0)=0 THEN 1 ELSE 0 END) AS sin_p1105_raw,
    SUM(CASE WHEN COALESCE(pn.has_p1105,0)=0 THEN 1 ELSE 0 END) AS sin_p1105_norm,
    SUM(CASE WHEN COALESCE(pr.has_p701,0)=0 THEN 1 ELSE 0 END) AS sin_cap700_raw,
    SUM(CASE WHEN COALESCE(pn.has_p701,0)=0 THEN 1 ELSE 0 END) AS sin_cap700_norm,
    SUM(CASE WHEN COALESCE(pr.has_p801,0)=0 THEN 1 ELSE 0 END) AS sin_cap800_raw,
    SUM(CASE WHEN COALESCE(pr.has_p901,0)=0 THEN 1 ELSE 0 END) AS sin_cap900_raw,
    SUM(CASE WHEN COALESCE(pr.has_p1001a,0)=0 THEN 1 ELSE 0 END) AS sin_cap1000_raw,
    SUM(CASE WHEN COALESCE(pn.has_p1001a,0)=0 THEN 1 ELSE 0 END) AS sin_cap1000_norm,
    SUM(CASE WHEN er.P234_COD IS NULL THEN 1 ELSE 0 END) AS sin_cap200e_raw,
    SUM(CASE WHEN en.P234_COD IS NULL THEN 1 ELSE 0 END) AS sin_cap200e_norm
  FROM c21 c
  LEFT JOIN p_raw pr ON c.LLAVE_UA_RAW = pr.LLAVE_UA_RAW
  LEFT JOIN p_norm pn ON c.LLAVE_NORM = pn.LLAVE_NORM
  LEFT JOIN e_raw er ON c.LLAVE_UA_RAW = er.LLAVE_UA_RAW AND c.P204_COD = er.P234_COD
  LEFT JOIN e_norm en ON c.LLAVE_NORM = en.LLAVE_NORM AND c.P204_COD = en.P234_COD;
"))
print(v2_ua)
fwrite(v2_ua, "diagnosticos/salidas/v2_02_uniones_2021_ua.csv")

# Que filas tienen UA de 4 digitos ('0001') en 2021?
v2_ua4 <- as.data.table(dbGetQuery(con, "
  SELECT
    COUNT(*) AS n_filas_ua4,
    COUNT(DISTINCT LLAVE_UA_RAW) AS n_uas_ua4,
    COUNT(P103) AS con_p103, COUNT(P104_SUP_ha) AS con_p104,
    COUNT(P204_TIPO) AS con_p204, COUNT(P236) AS con_p236,
    COUNT(P301A_3) AS con_p301, COUNT(P701) AS con_p701,
    COUNT(P801) AS con_p801, COUNT(P1001A_TOTAL) AS con_p1001,
    COUNT(P1103) AS con_p1103, COUNT(FACTOR) AS con_factor,
    MIN(UA) AS min_ua, MAX(UA) AS max_ua
  FROM v_raw
  WHERE ANIO_INT = 2021 AND LENGTH(UA) = 4;
"))
cat("Filas con LENGTH(UA)=4 en 2021:\n")
print(v2_ua4)
fwrite(v2_ua4, "diagnosticos/salidas/v2_02_filas_ua4_2021.csv")

# ==============================================================================
# VERIFICACION 3: Cap. 1100 titular (P1102 = 1) vs parquet
# ==============================================================================
cat("\n=== VERIFICACION 3: CAP 1100 TITULAR (P1102 = 1) ===\n")
v3 <- as.data.table(dbGetQuery(con, "
  WITH tit AS (
    SELECT
      ANIO_INT AS ANIO,
      LLAVE_UA_RAW AS LLAVE_UA,
      SUM(CASE WHEN ROUND(num(P1102)) = 1 THEN 1 ELSE 0 END) AS n_filas_titular,
      MIN(CASE WHEN ROUND(num(P1102)) = 1 AND ROUND(num(P1103)) IN (1,2) THEN CAST(ROUND(num(P1103)) AS INTEGER) END) AS t_p1103,
      MIN(CASE WHEN ROUND(num(P1102)) = 1 AND ROUND(num(P1104_A)) BETWEEN 15 AND 97 THEN CAST(ROUND(num(P1104_A)) AS INTEGER) END) AS t_p1104a,
      MIN(CASE WHEN ROUND(num(P1102)) = 1 AND ROUND(num(P1104_A)) IS NOT NULL THEN CAST(ROUND(num(P1104_A)) AS INTEGER) END) AS t_p1104a_sin_trunc,
      MIN(CASE WHEN ROUND(num(P1102)) = 1 AND ROUND(num(P1105)) BETWEEN 1 AND 10 THEN CAST(ROUND(num(P1105)) AS INTEGER) END) AS t_p1105,
      MIN(CASE WHEN ROUND(num(P1102)) = 1 AND ROUND(num(P1106)) BETWEEN 1 AND 7 THEN CAST(ROUND(num(P1106)) AS INTEGER) END) AS t_p1106
    FROM v_raw
    GROUP BY 1, 2
  )
  SELECT
    m.ANIO,
    COUNT(*) AS n_cod1,
    SUM(CASE WHEN COALESCE(t.n_filas_titular,0) = 0 THEN 1 ELSE 0 END) AS sin_titular_en_raw,
    SUM(CASE WHEN t.n_filas_titular > 1 THEN 1 ELSE 0 END) AS multi_titular_en_raw,
    SUM(CASE WHEN m.P1103 IS DISTINCT FROM t.t_p1103 THEN 1 ELSE 0 END) AS diff_p1103,
    SUM(CASE WHEN m.P1104_A IS DISTINCT FROM t.t_p1104a THEN 1 ELSE 0 END) AS diff_p1104a_vs_15_97,
    SUM(CASE WHEN m.P1104_A IS NULL AND t.t_p1104a_sin_trunc IS NOT NULL THEN 1 ELSE 0 END) AS p1104a_anulado_por_gt97,
    SUM(CASE WHEN m.P1105 IS DISTINCT FROM t.t_p1105 THEN 1 ELSE 0 END) AS diff_p1105,
    SUM(CASE WHEN m.P1106 IS DISTINCT FROM t.t_p1106 THEN 1 ELSE 0 END) AS diff_p1106
  FROM v_mod m
  LEFT JOIN tit t ON m.ANIO = t.ANIO AND m.LLAVE_UA = t.LLAVE_UA
  WHERE m.CODIGO = 1
  GROUP BY 1 ORDER BY 1;
"))
print(v3)
fwrite(v3, "diagnosticos/salidas/v2_03_cap1100_titular.csv")

# ==============================================================================
# VERIFICACION 4: P111_1 / P110_1 / P1215A_1 (cobertura, UA MAX vs parcela exacta)
# ==============================================================================
cat("\n=== VERIFICACION 4: P111_1 TENENCIA ===\n")
v4 <- as.data.table(dbGetQuery(con, "
  WITH ten_ua AS (
    SELECT ANIO_INT AS ANIO, LLAVE_UA_RAW AS LLAVE_UA,
           MAX(CASE WHEN ROUND(num(P111_1)) IN (0,1) THEN ROUND(num(P111_1)) END) AS ua_solo_p111_1,
           MAX(CASE WHEN ROUND(num(P110_1)) IN (0,1) THEN ROUND(num(P110_1)) END) AS ua_solo_p110_1,
           MAX(CASE WHEN ROUND(num(P1215A_1)) IN (0,1) THEN ROUND(num(P1215A_1)) END) AS ua_solo_p1215a_1,
           MAX(CASE WHEN ROUND(num(COALESCE(P111_1, P110_1, P1215A_1))) IN (0,1) THEN ROUND(num(COALESCE(P111_1, P110_1, P1215A_1))) END) AS ua_coalesce_max
    FROM v_raw GROUP BY 1, 2
  ),
  ten_parc AS (
    SELECT ANIO_INT AS ANIO, LLAVE_UA_RAW AS LLAVE_UA, TRIM(COALESCE(P105, P105_N)) AS parc_key,
           MAX(CASE WHEN ROUND(num(COALESCE(P111_1, P110_1, P1215A_1))) IN (0,1) THEN ROUND(num(COALESCE(P111_1, P110_1, P1215A_1))) END) AS parc_ten
    FROM v_raw
    WHERE COALESCE(P111_1, P110_1, P1215A_1) IS NOT NULL AND COALESCE(P105, P105_N) IS NOT NULL
    GROUP BY 1, 2, 3
  ),
  cult_raw AS (
    SELECT ANIO_INT AS ANIO, LLAVE_UA_RAW AS LLAVE_UA, TRIM(COALESCE(P105, P105_N)) AS parc_key
    FROM v_raw
    WHERE ROUND(num(RESFIN)) = 1 AND ROUND(num(P204_TIPO)) IN (1,2,3)
      AND num(P219_EQUIV_KG) > 0 AND num(P219_EQUIV_KG) < 9999999
      AND (P220_1_VAL IS NOT NULL OR P220_1_CANT_1 IS NOT NULL)
      AND COALESCE(ROUND(num(CODIGO)), 1) = 1
  ),
  cmp_parc AS (
    SELECT c.ANIO,
           COUNT(*) AS n_cult_raw_cod1,
           SUM(CASE WHEN tp.parc_ten IS NOT NULL THEN 1 ELSE 0 END) AS con_ten_parcela_exacta,
           SUM(CASE WHEN tp.parc_ten IS NOT NULL AND tp.parc_ten <> tu.ua_coalesce_max THEN 1 ELSE 0 END) AS difiere_parcela_vs_ua_max,
           SUM(CASE WHEN tu.ua_solo_p110_1 IS DISTINCT FROM tu.ua_coalesce_max AND c.ANIO <= 2022 THEN 1 ELSE 0 END) AS difiere_p110_1_vs_coalesce1215a
    FROM cult_raw c
    LEFT JOIN ten_ua tu ON c.ANIO = tu.ANIO AND c.LLAVE_UA = tu.LLAVE_UA
    LEFT JOIN ten_parc tp ON c.ANIO = tp.ANIO AND c.LLAVE_UA = tp.LLAVE_UA AND c.parc_key = tp.parc_key
    GROUP BY 1
  ),
  mod_p111 AS (
    SELECT ANIO, COUNT(*) AS n_mod_cod1,
           SUM(CASE WHEN P111_1 IS NULL THEN 1 ELSE 0 END) AS na_parquet,
           SUM(CASE WHEN P111_1 = 1 THEN 1 ELSE 0 END) AS val1_parquet,
           SUM(CASE WHEN P111_1 = 0 THEN 1 ELSE 0 END) AS val0_parquet,
           ROUND(100.0 * SUM(CASE WHEN P111_1 = 1 THEN 1 ELSE 0 END) / COUNT(*), 2) AS pct_prop_parquet
    FROM v_mod WHERE CODIGO = 1 GROUP BY 1
  )
  SELECT m.*, p.con_ten_parcela_exacta, p.difiere_parcela_vs_ua_max,
         ROUND(100.0 * p.difiere_parcela_vs_ua_max / NULLIF(p.con_ten_parcela_exacta, 0), 2) AS pct_difiere_parcela_vs_ua,
         p.difiere_p110_1_vs_coalesce1215a
  FROM mod_p111 m LEFT JOIN cmp_parc p USING (ANIO)
  ORDER BY 1;
"))
print(v4)
fwrite(v4, "diagnosticos/salidas/v2_04_p111_1_tenencia.csv")

# ==============================================================================
# VERIFICACION 5: P104_SUP_ha (construccion 2015, 2018 y toda la serie vs diagnostico)
# ==============================================================================
cat("\n=== VERIFICACION 5: P104_SUP_ha ===\n")
v5 <- as.data.table(dbGetQuery(con, "
  WITH diag_p104 AS (
    SELECT
      ANIO_INT AS ANIO,
      LLAVE_UA_RAW AS LLAVE_UA,
      MIN(CASE WHEN num(P104_SUP_ha) >= 0 THEN num(P104_SUP_ha) END) AS ofi_ha,
      MAX((num(COALESCE(P104_ENT, P104_SUP_1)) + COALESCE(num(COALESCE(P104_DEC, P104_SUP_2)), 0.0) / 1000.0) *
          (num(P104_EQUIV_1) + COALESCE(num(P104_EQUIV_2), 0.0) / 10000.0)) AS calc_p104_ha,
      MAX((num(P1202_ENT) + COALESCE(num(P1202_DEC), 0.0) / 1000.0) *
          (num(P1202_EQUIV_1) + COALESCE(num(P1202_EQUIV_2), 0.0) / 10000.0)) AS calc_p1202_ha,
      COALESCE(
        MIN(CASE WHEN num(P104_SUP_ha) >= 0 THEN num(P104_SUP_ha) END),
        MAX((num(COALESCE(P104_ENT, P104_SUP_1, P1202_ENT)) + COALESCE(num(COALESCE(P104_DEC, P104_SUP_2, P1202_DEC)), 0.0) / 1000.0) *
            (num(COALESCE(P104_EQUIV_1, P1202_EQUIV_1)) + COALESCE(num(COALESCE(P104_EQUIV_2, P1202_EQUIV_2)), 0.0) / 10000.0))
      ) AS diag_ha,
      -- Comprobar si P104 y P1202 difieren cuando ambos existen en 2015-2022
      COUNT(DISTINCT ROUND(num(COALESCE(P104_EQUIV_1, P1202_EQUIV_1)) + COALESCE(num(COALESCE(P104_EQUIV_2, P1202_EQUIV_2)),0)/10000.0, 6)) AS n_equiv_dist
    FROM v_raw
    GROUP BY 1, 2
  )
  SELECT
    m.ANIO,
    COUNT(*) AS n_cod1,
    SUM(CASE WHEN m.P104_SUP_ha IS NULL THEN 1 ELSE 0 END) AS na_parquet,
    SUM(CASE WHEN m.P104_SUP_ha = 0 THEN 1 ELSE 0 END) AS eq0_parquet,
    ROUND(MEDIAN(m.P104_SUP_ha), 4) AS med_parquet,
    ROUND(MEDIAN(d.diag_ha), 4) AS med_diagnostico,
    ROUND(MEDIAN(d.ofi_ha), 4) AS med_ofi_ha,
    ROUND(MEDIAN(d.calc_p104_ha), 4) AS med_calc_p104,
    ROUND(MEDIAN(d.calc_p1202_ha), 4) AS med_calc_p1202,
    SUM(CASE WHEN ABS(COALESCE(m.P104_SUP_ha, -999) - COALESCE(d.diag_ha, -999)) > 0.001 THEN 1 ELSE 0 END) AS filas_diff_gt_0001,
    SUM(CASE WHEN d.calc_p104_ha IS NOT NULL AND d.calc_p1202_ha IS NOT NULL AND ABS(d.calc_p104_ha - d.calc_p1202_ha) > 0.01 THEN 1 ELSE 0 END) AS filas_p104_vs_p1202_diff,
    SUM(CASE WHEN d.n_equiv_dist > 1 THEN 1 ELSE 0 END) AS filas_equiv_conflicto_ua
  FROM v_mod m
  LEFT JOIN diag_p104 d ON m.ANIO = d.ANIO AND m.LLAVE_UA = d.LLAVE_UA
  WHERE m.CODIGO = 1
  GROUP BY 1 ORDER BY 1;
"))
print(v5)
fwrite(v5, "diagnosticos/salidas/v2_05_p104_sup_ha.csv")

# ==============================================================================
# VERIFICACION 6: P217_SUP_ha en 2015, 2018 y toda la serie
# ==============================================================================
cat("\n=== VERIFICACION 6: P217_SUP_ha ===\n")
v6 <- as.data.table(dbGetQuery(con, "
  WITH ua_eq AS (
    SELECT ANIO_INT AS ANIO, LLAVE_UA_RAW AS LLAVE_UA,
           MAX(num(COALESCE(P104_EQUIV_1, P1202_EQUIV_1)) + COALESCE(num(COALESCE(P104_EQUIV_2, P1202_EQUIV_2)), 0.0) / 10000.0) AS equiv_ua
    FROM v_raw GROUP BY 1, 2
  ),
  raw_p217 AS (
    SELECT
      c.ANIO_INT AS ANIO,
      COUNT(*) AS n_raw_cod1,
      COUNT(c.P217_SUP_ha) AS n_ofi_ha_raw,
      ROUND(MEDIAN(COALESCE(CASE WHEN num(c.P217_SUP_ha) > 0 THEN num(c.P217_SUP_ha) END,
                            (num(c.P217_SUP_1) + COALESCE(num(c.P217_SUP_2),0)/1000.0) * u.equiv_ua)), 4) AS med_diag_ha,
      SUM(CASE WHEN COALESCE(CASE WHEN num(c.P217_SUP_ha) > 0 THEN num(c.P217_SUP_ha) END,
                             (num(c.P217_SUP_1) + COALESCE(num(c.P217_SUP_2),0)/1000.0) * u.equiv_ua) < 0.0001 THEN 1 ELSE 0 END) AS n_micro_lt_1m2
    FROM v_raw c
    LEFT JOIN ua_eq u ON c.ANIO_INT = u.ANIO AND c.LLAVE_UA_RAW = u.LLAVE_UA
    WHERE ROUND(num(c.RESFIN)) = 1 AND ROUND(num(c.P204_TIPO)) IN (1,2,3)
      AND num(c.P219_EQUIV_KG) > 0 AND num(c.P219_EQUIV_KG) < 9999999
      AND (c.P220_1_VAL IS NOT NULL OR c.P220_1_CANT_1 IS NOT NULL)
      AND COALESCE(ROUND(num(c.CODIGO)), 1) = 1
    GROUP BY 1
  ),
  mod_p217 AS (
    SELECT
      ANIO,
      COUNT(*) AS n_mod_cod1,
      SUM(CASE WHEN P217_SUP_ha IS NULL THEN 1 ELSE 0 END) AS na_parquet,
      ROUND(100.0 * SUM(CASE WHEN P217_SUP_ha IS NULL THEN 1 ELSE 0 END) / COUNT(*), 4) AS pct_na_parquet,
      ROUND(MIN(P217_SUP_ha), 5) AS min_parquet,
      ROUND(MEDIAN(P217_SUP_ha), 4) AS med_parquet,
      ROUND(MAX(P217_SUP_ha), 2) AS max_parquet,
      SUM(CASE WHEN P217_SUP_ha > P104_SUP_ha THEN 1 ELSE 0 END) AS n_p217_gt_p104
    FROM v_mod WHERE CODIGO = 1 GROUP BY 1
  )
  SELECT m.*, r.n_ofi_ha_raw, r.med_diag_ha, r.n_micro_lt_1m2
  FROM mod_p217 m LEFT JOIN raw_p217 r USING (ANIO)
  ORDER BY 1;
"))
print(v6)
fwrite(v6, "diagnosticos/salidas/v2_06_p217_sup_ha.csv")

# ==============================================================================
# VERIFICACION 7: P236, P238, P240 (nivel cultivo P204_COD == P234_COD vs UA)
# ==============================================================================
cat("\n=== VERIFICACION 7: P236 / P238 / P240 ===\n")
v7 <- as.data.table(dbGetQuery(con, "
  WITH ua_var AS (
    SELECT ANIO, LLAVE_UA,
           COUNT(*) AS n_cult,
           COUNT(DISTINCT P236) AS d236,
           COUNT(DISTINCT P238) AS d238,
           COUNT(DISTINCT P240) AS d240
    FROM v_mod WHERE CODIGO = 1
    GROUP BY 1, 2
  )
  SELECT
    m.ANIO,
    COUNT(*) AS n_cod1,
    SUM(CASE WHEN m.P236 IS NULL THEN 1 ELSE 0 END) AS na_p236,
    SUM(CASE WHEN m.P238 IS NULL THEN 1 ELSE 0 END) AS na_p238,
    SUM(CASE WHEN m.P240 IS NULL THEN 1 ELSE 0 END) AS na_p240,
    MAX(u.uas_multi) AS uas_multicultivo,
    MAX(u.uas_var_236) AS uas_p236_varia_en_parquet,
    MAX(u.uas_var_238) AS uas_p238_varia_en_parquet,
    MAX(u.uas_var_240) AS uas_p240_varia_en_parquet
  FROM v_mod m
  LEFT JOIN (
    SELECT ANIO,
           SUM(CASE WHEN n_cult > 1 THEN 1 ELSE 0 END) AS uas_multi,
           SUM(CASE WHEN d236 > 1 THEN 1 ELSE 0 END) AS uas_var_236,
           SUM(CASE WHEN d238 > 1 THEN 1 ELSE 0 END) AS uas_var_238,
           SUM(CASE WHEN d240 > 1 THEN 1 ELSE 0 END) AS uas_var_240
    FROM ua_var GROUP BY 1
  ) u ON m.ANIO = u.ANIO
  WHERE m.CODIGO = 1
  GROUP BY 1 ORDER BY 1;
"))
print(v7)
fwrite(v7, "diagnosticos/salidas/v2_07_p236_p238_p240.csv")

# ==============================================================================
# VERIFICACION 8: Filtro CAP200A vs CAP200AB
# ==============================================================================
cat("\n=== VERIFICACION 8: FILTRO CAP200A vs CAP200AB ===\n")
v8 <- as.data.table(dbGetQuery(con, "
  SELECT
    ANIO_INT AS ANIO,
    COALESCE(MODULO_ORIGEN, CASE WHEN P218A IS NOT NULL THEN 'INFERIDO_CAP200A' ELSE 'INFERIDO_CAP200AB' END) AS modulo_tipo,
    COUNT(*) AS n_cultivos_resfin1_tipo123,
    SUM(CASE WHEN num(P219_EQUIV_KG) > 0 AND num(P219_EQUIV_KG) < 9999999 AND (P220_1_VAL IS NOT NULL OR P220_1_CANT_1 IS NOT NULL) THEN 1 ELSE 0 END) AS pasa_filtro_r02,
    SUM(CASE WHEN NOT (num(P219_EQUIV_KG) > 0 AND num(P219_EQUIV_KG) < 9999999 AND (P220_1_VAL IS NOT NULL OR P220_1_CANT_1 IS NOT NULL)) THEN 1 ELSE 0 END) AS excluido_por_r02
  FROM v_raw
  WHERE ROUND(num(RESFIN)) = 1 AND ROUND(num(P204_TIPO)) IN (1,2,3)
  GROUP BY 1, 2
  ORDER BY 1, 2;
"))
print(v8)
fwrite(v8, "diagnosticos/salidas/v2_08_filtro_cap200a_vs_cap200ab.csv")

# ==============================================================================
# VERIFICACION 9: FACTOR 2021 (3,290 UAs en conflicto: MIN global vs CAP200AB real)
# ==============================================================================
cat("\n=== VERIFICACION 9: FACTOR 2021 EN CONFLICTO ===\n")
v9_res <- as.data.table(dbGetQuery(con, "
  WITH fac_cap200ab AS (
    SELECT
      LLAVE_UA_RAW AS LLAVE_UA,
      COUNT(*) AS n_cult_ua,
      COUNT(DISTINCT ROUND(num(FACTOR), 6)) AS n_dist_fac_en_cap200ab,
      MIN(num(FACTOR)) AS fac_cap200ab_min,
      MAX(num(FACTOR)) AS fac_cap200ab_max
    FROM v_raw
    WHERE ANIO_INT = 2021
      AND ROUND(num(RESFIN)) = 1 AND ROUND(num(P204_TIPO)) IN (1,2,3)
      AND num(P219_EQUIV_KG) > 0 AND num(P219_EQUIV_KG) < 9999999
      AND (P220_1_VAL IS NOT NULL OR P220_1_CANT_1 IS NOT NULL)
    GROUP BY 1
  ),
  fac_mod AS (
    SELECT LLAVE_UA, COUNT(*) AS n_filas_parquet, MIN(FACTOR_PRODUCTOR) AS fac_parquet
    FROM v_mod WHERE ANIO = 2021 AND CODIGO = 1
    GROUP BY 1
  )
  SELECT
    COUNT(*) AS uas_en_parquet_2021,
    SUM(m.n_filas_parquet) AS filas_en_parquet_2021,
    SUM(CASE WHEN c.n_dist_fac_en_cap200ab > 1 THEN 1 ELSE 0 END) AS uas_conflicto_dentro_cap200ab,
    SUM(CASE WHEN ABS(m.fac_parquet - c.fac_cap200ab_min) > 1e-4 THEN 1 ELSE 0 END) AS uas_parquet_difiere_de_cap200ab,
    SUM(CASE WHEN ABS(m.fac_parquet - c.fac_cap200ab_min) > 1e-4 THEN m.n_filas_parquet ELSE 0 END) AS filas_parquet_difieren_de_cap200ab,
    ROUND(100.0 * SUM(CASE WHEN ABS(m.fac_parquet - c.fac_cap200ab_min) > 1e-4 THEN m.n_filas_parquet ELSE 0 END) / SUM(m.n_filas_parquet), 2) AS pct_filas_afectadas_2021,
    ROUND(MEDIAN(CASE WHEN ABS(m.fac_parquet - c.fac_cap200ab_min) > 1e-4 THEN c.fac_cap200ab_min / NULLIF(m.fac_parquet, 0) END), 4) AS ratio_cap200ab_sobre_parquet_p50,
    ROUND(QUANTILE_CONT(CASE WHEN ABS(m.fac_parquet - c.fac_cap200ab_min) > 1e-4 THEN c.fac_cap200ab_min / NULLIF(m.fac_parquet, 0) END, 0.95), 4) AS ratio_p95,
    ROUND(MAX(CASE WHEN ABS(m.fac_parquet - c.fac_cap200ab_min) > 1e-4 THEN c.fac_cap200ab_min / NULLIF(m.fac_parquet, 0) END), 4) AS ratio_max,
    ROUND(SUM(m.fac_parquet), 1) AS suma_fac_parquet_uas,
    ROUND(SUM(c.fac_cap200ab_min), 1) AS suma_fac_cap200ab_uas
  FROM fac_mod m
  LEFT JOIN fac_cap200ab c USING (LLAVE_UA);
"))
print(v9_res)
fwrite(v9_res, "diagnosticos/salidas/v2_09_factor_2021_conflicto.csv")

# ==============================================================================
# VERIFICACION 10: PRODUCCION_KG, centinelas y CORTES / ALFALFA anulados
# ==============================================================================
cat("\n=== VERIFICACION 10: PRODUCCION_KG Y ANULACION POR EQUIV > 1000 / CENTINELAS ===\n")
v10_anio <- as.data.table(dbGetQuery(con, "
  WITH ua_eq AS (
    SELECT ANIO_INT AS ANIO, LLAVE_UA_RAW AS LLAVE_UA,
           MAX(num(COALESCE(P104_EQUIV_1, P1202_EQUIV_1)) + COALESCE(num(COALESCE(P104_EQUIV_2, P1202_EQUIV_2)),0)/10000.0) AS equiv_ua
    FROM v_raw GROUP BY 1, 2
  ),
  raw_prod AS (
    SELECT
      c.ANIO_INT AS ANIO,
      COALESCE(ROUND(num(c.CODIGO)), 1) AS CODIGO,
      c.P204_COD,
      UPPER(TRIM(c.P204_NOM)) AS P204_NOM,
      UPPER(TRIM(c.P219_UM)) AS P219_UM,
      num(c.P219_CANT_1) AS c1,
      num(c.P219_CANT_2) AS c2,
      num(c.P219_EQUIV_KG) AS eq,
      COALESCE(CASE WHEN num(c.P217_SUP_ha)>0 THEN num(c.P217_SUP_ha) END,
               (num(c.P217_SUP_1)+COALESCE(num(c.P217_SUP_2),0)/1000.0)*u.equiv_ua) AS sup_ha
    FROM v_raw c
    LEFT JOIN ua_eq u ON c.ANIO_INT = u.ANIO AND c.LLAVE_UA_RAW = u.LLAVE_UA
    WHERE ROUND(num(c.RESFIN)) = 1 AND ROUND(num(c.P204_TIPO)) IN (1,2,3)
      AND num(c.P219_EQUIV_KG) > 0 AND num(c.P219_EQUIV_KG) < 9999999
      AND (c.P220_1_VAL IS NOT NULL OR c.P220_1_CANT_1 IS NOT NULL)
  )
  SELECT
    ANIO,
    COUNT(*) AS n_cod1,
    SUM(CASE WHEN eq > 1000 THEN 1 ELSE 0 END) AS n_equiv_gt1000,
    SUM(CASE WHEN eq > 1000 AND P219_UM LIKE 'CORTE%' THEN 1 ELSE 0 END) AS n_equiv_gt1000_cortes,
    SUM(CASE WHEN eq > 1000 AND P204_NOM LIKE '%ALFALFA%' THEN 1 ELSE 0 END) AS n_equiv_gt1000_alfalfa,
    SUM(CASE WHEN eq > 1000 AND (P204_NOM LIKE '%ALFALFA%' OR P204_NOM LIKE '%PASTO%' OR P204_NOM LIKE '%RYE%' OR P204_NOM LIKE '%TREBOL%' OR P204_NOM LIKE '%AVENA%' OR P204_NOM LIKE '%CHALA%') THEN 1 ELSE 0 END) AS n_equiv_gt1000_forrajes,
    SUM(CASE WHEN eq > 1000 AND ((c1 + COALESCE(c2,0)/1000.0)*eq / NULLIF(sup_ha, 0)) BETWEEN 500 AND 200000 THEN 1 ELSE 0 END) AS n_equiv_gt1000_rend_plausible,
    SUM(CASE WHEN c1 >= 9999999 THEN 1 ELSE 0 END) AS n_cant1_ge_9999999,
    SUM(CASE WHEN c2 >= 999 THEN 1 ELSE 0 END) AS n_cant2_ge_999,
    SUM(CASE WHEN COALESCE(c1,0) = 0 AND COALESCE(c2,0) = 0 THEN 1 ELSE 0 END) AS n_cant_cero,
    SUM(CASE WHEN eq > 1000 OR c1 >= 9999999 OR (COALESCE(c1,0)=0 AND COALESCE(c2,0)=0) THEN 1 ELSE 0 END) AS total_na_esperado_r02
  FROM raw_prod
  WHERE CODIGO = 1
  GROUP BY 1 ORDER BY 1;
"))
mod_p_na <- as.data.table(dbGetQuery(con, "
  SELECT ANIO, SUM(CASE WHEN PRODUCCION_KG IS NULL THEN 1 ELSE 0 END) AS na_produccion_parquet
  FROM v_mod WHERE CODIGO = 1 GROUP BY 1 ORDER BY 1;
"))
v10_anio <- merge(v10_anio, mod_p_na, by = "ANIO", all = TRUE)
print(v10_anio)
fwrite(v10_anio, "diagnosticos/salidas/v2_10_produccion_kg_anulaciones.csv")

# Desglose por P219_UM y P204_NOM de los registros CODIGO=1 anulados por P219_EQUIV_KG > 1000
v10_um <- as.data.table(dbGetQuery(con, "
  WITH ua_eq AS (
    SELECT ANIO_INT AS ANIO, LLAVE_UA_RAW AS LLAVE_UA,
           MAX(num(COALESCE(P104_EQUIV_1, P1202_EQUIV_1)) + COALESCE(num(COALESCE(P104_EQUIV_2, P1202_EQUIV_2)),0)/10000.0) AS equiv_ua
    FROM v_raw GROUP BY 1, 2
  ),
  r AS (
    SELECT UPPER(TRIM(c.P219_UM)) AS P219_UM, UPPER(TRIM(c.P204_NOM)) AS P204_NOM,
           num(c.P219_CANT_1) AS c1, num(c.P219_EQUIV_KG) AS eq,
           (num(c.P219_CANT_1)+COALESCE(num(c.P219_CANT_2),0)/1000.0)*num(c.P219_EQUIV_KG) AS prod_kg,
           COALESCE(CASE WHEN num(c.P217_SUP_ha)>0 THEN num(c.P217_SUP_ha) END,
                    (num(c.P217_SUP_1)+COALESCE(num(c.P217_SUP_2),0)/1000.0)*u.equiv_ua) AS sup_ha
    FROM v_raw c LEFT JOIN ua_eq u ON c.ANIO_INT = u.ANIO AND c.LLAVE_UA_RAW = u.LLAVE_UA
    WHERE ROUND(num(c.RESFIN)) = 1 AND ROUND(num(c.P204_TIPO)) IN (1,2,3)
      AND num(c.P219_EQUIV_KG) > 1000 AND num(c.P219_EQUIV_KG) < 9999999
      AND (c.P220_1_VAL IS NOT NULL OR c.P220_1_CANT_1 IS NOT NULL)
      AND COALESCE(ROUND(num(c.CODIGO)), 1) = 1
  )
  SELECT P219_UM, P204_NOM, COUNT(*) AS n,
         ROUND(MEDIAN(eq), 1) AS med_eq, ROUND(MAX(eq), 1) AS max_eq,
         ROUND(MEDIAN(prod_kg / NULLIF(sup_ha,0)), 1) AS med_rend_kgha,
         SUM(CASE WHEN (prod_kg / NULLIF(sup_ha,0)) BETWEEN 500 AND 200000 THEN 1 ELSE 0 END) AS n_rend_plausible
  FROM r GROUP BY 1, 2 ORDER BY 3 DESC LIMIT 30;
"))
print(v10_um[1:15])
fwrite(v10_um, "diagnosticos/salidas/v2_10_equiv_gt1000_detalle_cod1.csv")

# Listar tambien los registros con P219_CANT_1 >= 9,999,999 (CODIGO=1 y CODIGO=2)
v10_c1 <- as.data.table(dbGetQuery(con, "
  SELECT ANIO_INT AS ANIO, CODIGO, P204_COD, P204_NOM, P219_UM, P219_CANT_1, P219_CANT_2, P219_EQUIV_KG, P217_SUP_ha
  FROM v_raw
  WHERE ROUND(num(RESFIN)) = 1 AND ROUND(num(P204_TIPO)) IN (1,2,3)
    AND num(P219_CANT_1) >= 9999999
  ORDER BY ANIO_INT, num(P219_CANT_1) DESC;
"))
cat("Registros con P219_CANT_1 >= 9,999,999 (total:", nrow(v10_c1), "):\n")
print(v10_c1[1:min(15, .N)])
fwrite(v10_c1, "diagnosticos/salidas/v2_10_cant1_ge_9999999.csv")

# ==============================================================================
# VERIFICACION 11: P101 y huecos (2018, 2021) + depuracion P101 > edad
# ==============================================================================
cat("\n=== VERIFICACION 11: P101 Y HUECOS ===\n")
v11 <- as.data.table(dbGetQuery(con, "
  WITH raw_p101 AS (
    SELECT ANIO_INT AS ANIO, LLAVE_UA_RAW AS LLAVE_UA,
           MIN(num(P101)) AS p101_raw,
           MIN(CASE WHEN ROUND(num(P1102))=1 THEN num(P1104_A) END) AS edad_tit
    FROM v_raw GROUP BY 1, 2
  )
  SELECT
    m.ANIO,
    COUNT(*) AS n_cod1,
    SUM(CASE WHEN m.P101 IS NULL THEN 1 ELSE 0 END) AS na_p101_parquet,
    ROUND(100.0 * SUM(CASE WHEN m.P101 IS NULL THEN 1 ELSE 0 END) / COUNT(*), 2) AS pct_na_p101,
    SUM(CASE WHEN r.p101_raw > r.edad_tit THEN 1 ELSE 0 END) AS p101_gt_edad_anulado,
    SUM(CASE WHEN r.p101_raw >= 90 THEN 1 ELSE 0 END) AS p101_ge_90_anulado,
    ROUND(100.0 * SUM(CASE WHEN m.P901 IS NULL THEN 1 ELSE 0 END) / COUNT(*), 2) AS pct_na_p901,
    ROUND(100.0 * SUM(CASE WHEN m.P905 IS NULL THEN 1 ELSE 0 END) / COUNT(*), 2) AS pct_na_p905,
    ROUND(100.0 * SUM(CASE WHEN m.P1106 IS NULL THEN 1 ELSE 0 END) / COUNT(*), 2) AS pct_na_p1106
  FROM v_mod m
  LEFT JOIN raw_p101 r ON m.ANIO = r.ANIO AND m.LLAVE_UA = r.LLAVE_UA
  WHERE m.CODIGO = 1
  GROUP BY 1 ORDER BY 1;
"))
print(v11)
fwrite(v11, "diagnosticos/salidas/v2_11_p101_y_huecos.csv")

# ==============================================================================
# VERIFICACION 12: P212, P213, P214 (presencia en Parquet y DuckDB READ_ONLY)
# ==============================================================================
cat("\n=== VERIFICACION 12: P212 / P213 / P214 ===\n")
v12_db <- as.data.table(dbGetQuery(con, "
  SELECT
    ANIO_INT AS ANIO,
    COUNT(*) AS n_cod1_db,
    SUM(CASE WHEN P212 IS NULL OR NOT (ROUND(num(P212)) BETWEEN 1 AND 7) THEN 1 ELSE 0 END) AS p212_na_o_inv_db,
    SUM(CASE WHEN ROUND(num(P212)) = 1 THEN 1 ELSE 0 END) AS p212_secano_db,
    SUM(CASE WHEN ROUND(num(P212)) BETWEEN 2 AND 7 THEN 1 ELSE 0 END) AS p212_riego_db,
    SUM(CASE WHEN ROUND(num(P212)) BETWEEN 2 AND 7 AND (P213 IS NULL OR NOT (ROUND(num(P213)) BETWEEN 1 AND 8)) THEN 1 ELSE 0 END) AS p213_na_en_riego_db,
    SUM(CASE WHEN ROUND(num(P204_TIPO)) = 1 AND (P214 IS NULL OR NOT (ROUND(num(P214)) IN (1,2))) THEN 1 ELSE 0 END) AS p214_na_en_trans_db
  FROM v_db
  WHERE ROUND(num(RESFIN)) = 1 AND ROUND(num(P204_TIPO)) IN (1,2,3)
    AND P219_EQUIV_KG > 0 AND P219_EQUIV_KG < 9999999
    AND (P220_1_VAL IS NOT NULL OR P220_1_CANT_1 IS NOT NULL)
    AND COALESCE(ROUND(num(CODIGO)), 1) = 1
  GROUP BY 1 ORDER BY 1;
"))
v12_pq <- as.data.table(dbGetQuery(con, "
  SELECT ANIO,
         SUM(CASE WHEN P214 IS NULL THEN 1 ELSE 0 END) AS p214_na_parquet,
         SUM(CASE WHEN P214 = 0 THEN 1 ELSE 0 END) AS p214_0_perm_parquet,
         SUM(CASE WHEN P214 = 1 THEN 1 ELSE 0 END) AS p214_1_cert_parquet,
         SUM(CASE WHEN P214 = 2 THEN 1 ELSE 0 END) AS p214_2_nocert_parquet
  FROM v_mod WHERE CODIGO = 1 GROUP BY 1 ORDER BY 1;
"))
v12 <- merge(v12_db, v12_pq, by = "ANIO", all = TRUE)
v12[, `:=`(p212_en_parquet = "P212" %in% cols_mod$column_name,
           p213_en_parquet = "P213" %in% cols_mod$column_name,
           p214_en_parquet = "P214" %in% cols_mod$column_name,
           p212_en_duckdb  = "P212" %in% cols_db$column_name,
           p213_en_duckdb  = "P213" %in% cols_db$column_name)]
print(v12)
fwrite(v12, "diagnosticos/salidas/v2_12_p212_p213_p214.csv")

# ==============================================================================
# VERIFICACION 13: Resumen % NA por variable x anio (28 variables, CODIGO = 1)
# ==============================================================================
cat("\n=== VERIFICACION 13: RESUMEN % NA (28 VARIABLES, CODIGO = 1) ===\n")
vars_28 <- c(
  # 24 Ex-Ante
  "P104_SUP_ha", "NUM_PARCELAS", "P111_1", "P204_TIPO", "P208", "P212", "P213", "P214",
  "P236", "P238", "P240", "P301A_3", "P701", "P704", "P801", "P901", "P905",
  "P1103", "P1104_A", "P1105", "P1106", "P101", "REGION", "CCDD",
  # + 4 Contemporaneas (Completo = 28)
  "P217_SUP_ha", "PRODUCCION_KG", "P1001A_TOTAL", "P707_1"
)
stopifnot(length(vars_28) == 28L)

# Huecos conocidos del cuestionario (NO marcar como ALERTA si el cuestionario no la pregunto ese anio)
es_hueco_cuest <- function(v, a) {
  (v == "P101" && a %in% c(2018L, 2021L)) ||
    (v %in% c("P901", "P905", "P1106") && a == 2021L)
}

anios <- c(2015L:2019L, 2021L:2025L)
rows_13 <- list()
for (v in vars_28) {
  bloque <- if (v %in% c("P217_SUP_ha", "PRODUCCION_KG", "P1001A_TOTAL", "P707_1")) "Completo (+4)" else "Ex-Ante (24)"
  if (v %in% cols_mod$column_name) {
    df_v <- as.data.table(dbGetQuery(con, sprintf("
      SELECT ANIO AS anio,
             COUNT(*) AS n_cod1,
             SUM(CASE WHEN \"%s\" IS NULL THEN 1 ELSE 0 END) AS n_na,
             ROUND(100.0 * SUM(CASE WHEN \"%s\" IS NULL THEN 1 ELSE 0 END) / COUNT(*), 3) AS pct_na
      FROM v_mod
      WHERE CODIGO = 1
      GROUP BY 1 ORDER BY 1;
    ", v, v)))
    df_v[, `:=`(
      variable = v,
      bloque = bloque,
      en_parquet = TRUE,
      cuestionario_pregunto = !mapply(es_hueco_cuest, v, anio),
      estado = ifelse(!mapply(es_hueco_cuest, v, anio) & pct_na > 5.0, "ALERTA",
                      ifelse(mapply(es_hueco_cuest, v, anio), "HUECO_CUESTIONARIO", "OK"))
    )]
  } else {
    # Ausente en parquet (P212, P213)
    df_v <- data.table(
      anio = anios,
      n_cod1 = as.numeric(dbGetQuery(con, "SELECT COUNT(*) AS n FROM v_mod WHERE CODIGO = 1 GROUP BY ANIO ORDER BY ANIO;")$n),
      n_na = as.numeric(dbGetQuery(con, "SELECT COUNT(*) AS n FROM v_mod WHERE CODIGO = 1 GROUP BY ANIO ORDER BY ANIO;")$n),
      pct_na = 100.0,
      variable = v,
      bloque = bloque,
      en_parquet = FALSE,
      cuestionario_pregunto = TRUE,
      estado = "ALERTA (AUSENTE EN PARQUET)"
    )
  }
  rows_13[[v]] <- df_v
}

v13_long <- rbindlist(rows_13, use.names = TRUE)
setcolorder(v13_long, c("variable", "bloque", "en_parquet", "anio", "n_cod1", "n_na", "pct_na", "cuestionario_pregunto", "estado"))
fwrite(v13_long, "diagnosticos/salidas/v2_13_resumen_na_28vars_largo.csv")

# Formato ancho (variable x anio) con etiqueta ALERTA si pct_na > 5% y fue preguntada
v13_long[, celda := ifelse(estado == "ALERTA (AUSENTE EN PARQUET)", "100% [ALERTA: AUSENTE]",
                           ifelse(estado == "ALERTA", sprintf("%.2f%% [ALERTA]", pct_na),
                                  ifelse(estado == "HUECO_CUESTIONARIO", sprintf("%.2f%% [HUECO]", pct_na),
                                         sprintf("%.2f%%", pct_na))))]
v13_wide <- dcast(v13_long, bloque + variable + en_parquet ~ anio, value.var = "celda")
# Preservar orden canonico de vars_28
v13_wide[, ord := match(variable, vars_28)]
setorder(v13_wide, ord)
v13_wide[, ord := NULL]
fwrite(v13_wide, "diagnosticos/salidas/v2_13_resumen_na_28vars_ancho.csv")
print(v13_wide, nrows = 30)

cat(sprintf("\nSCRIPT 10 COMPLETADO EN %.1f s.\n", as.numeric(difftime(Sys.time(), t0, units = "secs"))))
