# ==============================================================================
# DIAGNOSTICO ENA 2014-2025 - SCRIPT 03
# TAREA 3: Ejecucion de los 16 chequeos especificos obligatorios
# Lee: diagnosticos/cache/*.parquet, data/processed/ENA_2015_2025.duckdb (READ_ONLY),
#      data/processed/dataset_modelo_2015_2025.parquet
# Salidas: diagnosticos/salidas/t3_check01_...csv hasta t3_check16_...csv
# ==============================================================================

library(DBI)
library(duckdb)
library(data.table)

t0 <- Sys.time()
dir.create("diagnosticos/salidas", showWarnings = FALSE, recursive = TRUE)

pq14 <- gsub("'", "''", normalizePath("diagnosticos/cache/raw_2014_2024_diag.parquet", winslash = "/", mustWork = TRUE))
pq25 <- gsub("'", "''", normalizePath("diagnosticos/cache/raw_2025_diag.parquet", winslash = "/", mustWork = TRUE))
pq_mod <- gsub("'", "''", normalizePath("data/processed/dataset_modelo_2015_2025.parquet", winslash = "/", mustWork = TRUE))
db_proc <- "data/processed/ENA_2015_2025.duckdb"

tmp_duck <- file.path(tempdir(), "diag_duck_03")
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
    ) AS UA_KEY
  FROM read_parquet(['%s', '%s']);
", pq14, pq25))

dbExecute(con, sprintf("
  CREATE TEMP VIEW v_mod AS
  SELECT * FROM read_parquet('%s');
", pq_mod))

# ==============================================================================
# CHECK 1: Variable objetivo (P220_1, P220_1_CANT_1, P220_1_VAL, destinos, % vende)
# ==============================================================================
cat("Ejecutando Check 1: Variable objetivo...\n")
c1_cod <- as.data.table(dbGetQuery(con, "
  SELECT
    ANIO_INT AS anio,
    COUNT(*) AS n_filas_raw,
    SUM(CASE WHEN ROUND(num(RESFIN)) = 1 AND ROUND(num(P204_TIPO)) IN (1,2,3) THEN 1 ELSE 0 END) AS n_cultivo_resfin1,
    COUNT(P220_1) AS n_p220_1,
    SUM(CASE WHEN ROUND(num(P220_1)) = 1 THEN 1 ELSE 0 END) AS p220_1_eq1,
    SUM(CASE WHEN ROUND(num(P220_1)) = 0 THEN 1 ELSE 0 END) AS p220_1_eq0,
    SUM(CASE WHEN ROUND(num(P220_1)) = 2 THEN 1 ELSE 0 END) AS p220_1_eq2,
    COUNT(P220_1_CANT_1) AS n_cant1,
    SUM(CASE WHEN num(P220_1_CANT_1) > 0 THEN 1 ELSE 0 END) AS cant1_gt0,
    SUM(CASE WHEN num(P220_1_CANT_1) = 0 THEN 1 ELSE 0 END) AS cant1_eq0,
    COUNT(P220_1_CANT_2) AS n_cant2,
    SUM(CASE WHEN num(P220_1_CANT_2) > 0 AND COALESCE(num(P220_1_CANT_1),0) = 0 AND COALESCE(num(P220_1_VAL),0) = 0 THEN 1 ELSE 0 END) AS solo_cant2_gt0,
    COUNT(P220_1_VAL) AS n_val,
    SUM(CASE WHEN num(P220_1_VAL) > 0 THEN 1 ELSE 0 END) AS val_gt0,
    SUM(CASE WHEN num(P220_1_VAL) = 0 THEN 1 ELSE 0 END) AS val_eq0,
    -- Semilla para venta (P220_3B) en universo cultivo
    SUM(CASE WHEN num(P220_3B_VAL) > 0 OR num(P220_3B_ENT) > 0 THEN 1 ELSE 0 END) AS venta_semilla_3b,
    SUM(CASE WHEN (num(P220_3B_VAL) > 0 OR num(P220_3B_ENT) > 0) AND COALESCE(num(P220_1_VAL),0) <= 0 AND COALESCE(num(P220_1_CANT_1),0) <= 0 THEN 1 ELSE 0 END) AS solo_venta_semilla_3b,
    -- % vende en universo con info de P220_1_VAL o P220_1_CANT_1 (y RESFIN=1, TIPO in 1..3, P219 valido)
    SUM(CASE WHEN ROUND(num(RESFIN))=1 AND ROUND(num(P204_TIPO)) IN (1,2,3) AND num(P219_EQUIV_KG)>0 AND num(P219_EQUIV_KG)<9999999 AND (P220_1_VAL IS NOT NULL OR P220_1_CANT_1 IS NOT NULL) THEN 1 ELSE 0 END) AS n_univ_modelo,
    SUM(CASE WHEN ROUND(num(RESFIN))=1 AND ROUND(num(P204_TIPO)) IN (1,2,3) AND num(P219_EQUIV_KG)>0 AND num(P219_EQUIV_KG)<9999999 AND (P220_1_VAL IS NOT NULL OR P220_1_CANT_1 IS NOT NULL) AND (COALESCE(num(P220_1_VAL),0)>0 OR COALESCE(num(P220_1_CANT_1),0)>0) THEN 1 ELSE 0 END) AS n_vende_modelo,
    ROUND(100.0 * SUM(CASE WHEN ROUND(num(RESFIN))=1 AND ROUND(num(P204_TIPO)) IN (1,2,3) AND num(P219_EQUIV_KG)>0 AND num(P219_EQUIV_KG)<9999999 AND (P220_1_VAL IS NOT NULL OR P220_1_CANT_1 IS NOT NULL) AND (COALESCE(num(P220_1_VAL),0)>0 OR COALESCE(num(P220_1_CANT_1),0)>0) THEN 1 ELSE 0 END) /
      NULLIF(SUM(CASE WHEN ROUND(num(RESFIN))=1 AND ROUND(num(P204_TIPO)) IN (1,2,3) AND num(P219_EQUIV_KG)>0 AND num(P219_EQUIV_KG)<9999999 AND (P220_1_VAL IS NOT NULL OR P220_1_CANT_1 IS NOT NULL) THEN 1 ELSE 0 END), 0), 2) AS pct_vende_modelo,
    -- % vende en todos los cultivos con P220_1 o CANT_1 o VAL no nulos
    SUM(CASE WHEN ROUND(num(RESFIN))=1 AND ROUND(num(P204_TIPO)) IN (1,2,3) AND (P220_1 IS NOT NULL OR P220_1_VAL IS NOT NULL OR P220_1_CANT_1 IS NOT NULL) THEN 1 ELSE 0 END) AS n_con_p220_any,
    ROUND(100.0 * SUM(CASE WHEN ROUND(num(RESFIN))=1 AND ROUND(num(P204_TIPO)) IN (1,2,3) AND (COALESCE(num(P220_1_VAL),0)>0 OR COALESCE(num(P220_1_CANT_1),0)>0 OR ROUND(num(P220_1))=1) THEN 1 ELSE 0 END) /
      NULLIF(SUM(CASE WHEN ROUND(num(RESFIN))=1 AND ROUND(num(P204_TIPO)) IN (1,2,3) AND (P220_1 IS NOT NULL OR P220_1_VAL IS NOT NULL OR P220_1_CANT_1 IS NOT NULL) THEN 1 ELSE 0 END), 0), 2) AS pct_vende_raw_any
  FROM v_raw
  GROUP BY 1 ORDER BY 1;
"))
fwrite(c1_cod, "diagnosticos/salidas/t3_check01_objetivo_por_anio.csv")

# Destinos de produccion (cantidades > 0) por anio en cultivos RESFIN=1, P204_TIPO in 1..3
c1_dest <- as.data.table(dbGetQuery(con, "
  SELECT
    ANIO_INT AS anio,
    COUNT(*) AS n_cultivos,
    SUM(CASE WHEN COALESCE(num(P220_1_CANT_1),0)>0 OR COALESCE(num(P220_1_CANT_2),0)>0 OR COALESCE(num(P220_1_VAL),0)>0 OR ROUND(num(P220_1))=1 THEN 1 ELSE 0 END) AS d1_venta,
    SUM(CASE WHEN COALESCE(num(P220_2_ENT),0)>0 OR COALESCE(num(P220_2_DEC),0)>0 OR ROUND(num(P220_2))=1 THEN 1 ELSE 0 END) AS d2_consumo_hogar,
    SUM(CASE WHEN COALESCE(num(P220_3_ENT),0)>0 OR COALESCE(num(P220_3_DEC),0)>0 OR ROUND(num(P220_3))=1 THEN 1 ELSE 0 END) AS d3_semilla,
    SUM(CASE WHEN COALESCE(num(P220_3A_ENT),0)>0 OR COALESCE(num(P220_3A_DEC),0)>0 OR ROUND(num(P220_3A))=1 THEN 1 ELSE 0 END) AS d3a_semilla_auto,
    SUM(CASE WHEN COALESCE(num(P220_3B_ENT),0)>0 OR COALESCE(num(P220_3B_DEC),0)>0 OR COALESCE(num(P220_3B_VAL),0)>0 OR ROUND(num(P220_3B))=1 THEN 1 ELSE 0 END) AS d3b_semilla_venta,
    SUM(CASE WHEN COALESCE(num(P220_4_ENT),0)>0 OR ROUND(num(P220_4))=1 THEN 1 ELSE 0 END) AS d4_trueque,
    SUM(CASE WHEN COALESCE(num(P220_5_ENT),0)>0 OR ROUND(num(P220_5))=1 THEN 1 ELSE 0 END) AS d5_alimento_animales,
    SUM(CASE WHEN COALESCE(num(P220_6_ENT),0)>0 OR ROUND(num(P220_6))=1 THEN 1 ELSE 0 END) AS d6_derivados,
    SUM(CASE WHEN COALESCE(num(P220_7_ENT),0)>0 OR ROUND(num(P220_7))=1 THEN 1 ELSE 0 END) AS d7_otro_o_pago_esp,
    SUM(CASE WHEN COALESCE(num(P220_8_ENT),0)>0 THEN 1 ELSE 0 END) AS d8_donaciones,
    SUM(CASE WHEN COALESCE(num(P220_9_ENT),0)>0 THEN 1 ELSE 0 END) AS d9_robos,
    SUM(CASE WHEN COALESCE(num(P220_10_ENT),0)>0 THEN 1 ELSE 0 END) AS d10_perdida_antes,
    SUM(CASE WHEN COALESCE(num(P220_11_ENT),0)>0 THEN 1 ELSE 0 END) AS d11_perdida_durante,
    SUM(CASE WHEN COALESCE(num(P220_12_ENT),0)>0 THEN 1 ELSE 0 END) AS d12_otro
  FROM v_raw
  WHERE ROUND(num(RESFIN)) = 1 AND ROUND(num(P204_TIPO)) IN (1,2,3)
  GROUP BY 1 ORDER BY 1;
"))
fwrite(c1_dest, "diagnosticos/salidas/t3_check01_destinos_produccion.csv")

# ==============================================================================
# CHECK 2: Superficie (P104 y P217), unidades, conversion y salto 2022->2023
# ==============================================================================
cat("Ejecutando Check 2: Superficie P104 y P217 + salto 2022->2023...\n")
c2_um <- as.data.table(dbGetQuery(con, "
  WITH u AS (
    SELECT
      ANIO_INT AS anio,
      COALESCE(P104_UM, P1202_UM) AS um,
      COALESCE(P104_O, P1202_O, P104_COD) AS um_esp,
      num(COALESCE(P104_ENT, P104_SUP_1, P1202_ENT)) AS ent,
      num(COALESCE(P104_DEC, P104_SUP_2, P1202_DEC)) AS dec_v,
      num(COALESCE(P104_EQUIV_1, P1202_EQUIV_1)) AS eq1,
      num(COALESCE(P104_EQUIV_2, P1202_EQUIV_2)) AS eq2,
      num(P104_SUP_ha) AS sup_ha_ofi
    FROM v_raw
    WHERE COALESCE(P104_ENT, P104_SUP_1, P1202_ENT, P104_SUP_ha) IS NOT NULL
  )
  SELECT
    anio,
    um,
    COUNT(*) AS n_filas,
    ROUND(MEDIAN(ent + COALESCE(dec_v,0)/1000.0), 4) AS med_antes_conv,
    ROUND(MEDIAN(eq1 + COALESCE(eq2,0)/10000.0), 6) AS med_equiv_ha,
    ROUND(MEDIAN((ent + COALESCE(dec_v,0)/1000.0) * (eq1 + COALESCE(eq2,0)/10000.0)), 4) AS med_calc_ha,
    ROUND(MEDIAN(sup_ha_ofi), 4) AS med_ofi_ha,
    COUNT(sup_ha_ofi) AS n_ofi_ha
  FROM u
  GROUP BY 1, 2
  ORDER BY 1, 2;
"))
fwrite(c2_um, "diagnosticos/salidas/t3_check02_p104_unidades_por_anio.csv")

# Top otras unidades (um=3) en P104_O / P1202_O / P104_COD
c2_otras <- as.data.table(dbGetQuery(con, "
  SELECT
    ANIO_INT AS anio,
    UPPER(TRIM(COALESCE(P104_O, P1202_O, P104_COD, 'SIN_DESC'))) AS otra_unidad,
    COUNT(*) AS n,
    ROUND(MEDIAN(num(COALESCE(P104_EQUIV_1, P1202_EQUIV_1)) + COALESCE(num(COALESCE(P104_EQUIV_2, P1202_EQUIV_2)),0)/10000.0), 6) AS med_equiv_ha
  FROM v_raw
  WHERE ROUND(num(COALESCE(P104_UM, P1202_UM))) = 3
  GROUP BY 1, 2
  HAVING COUNT(*) >= 30
  ORDER BY 1, 3 DESC;
"))
fwrite(c2_otras, "diagnosticos/salidas/t3_check02_p104_otras_unidades.csv")

# Comparacion medianas P104 y P217 antes vs despues de conversion por anio (UA-level y cultivo-level, ponderado y no ponderado)
c2_comp <- as.data.table(dbGetQuery(con, "
  WITH ua_sup AS (
    SELECT
      ANIO_INT AS anio,
      UA_KEY,
      MIN(ROUND(num(CODIGO))) AS cod,
      MIN(ROUND(num(REGION))) AS reg,
      MIN(num(COALESCE(FACTOR_PRODUCTOR, FACTOR))) AS fac,
      MIN(ROUND(num(COALESCE(P104_UM, P1202_UM)))) AS um,
      MAX(num(COALESCE(P104_ENT, P104_SUP_1, P1202_ENT)) + COALESCE(num(COALESCE(P104_DEC, P104_SUP_2, P1202_DEC)),0)/1000.0) AS p104_raw_um,
      MAX(num(COALESCE(P104_EQUIV_1, P1202_EQUIV_1)) + COALESCE(num(COALESCE(P104_EQUIV_2, P1202_EQUIV_2)),0)/10000.0) AS equiv_ha,
      COALESCE(
        MIN(CASE WHEN num(P104_SUP_ha) >= 0 THEN num(P104_SUP_ha) ELSE NULL END),
        MAX((num(COALESCE(P104_ENT, P104_SUP_1, P1202_ENT)) + COALESCE(num(COALESCE(P104_DEC, P104_SUP_2, P1202_DEC)),0)/1000.0) *
            (num(COALESCE(P104_EQUIV_1, P1202_EQUIV_1)) + COALESCE(num(COALESCE(P104_EQUIV_2, P1202_EQUIV_2)),0)/10000.0))
      ) AS p104_ha_final
    FROM v_raw
    WHERE ROUND(num(RESFIN)) = 1
    GROUP BY 1, 2
  ),
  cult_sup AS (
    SELECT
      c.ANIO_INT AS anio,
      num(c.P217_SUP_1) + COALESCE(num(c.P217_SUP_2),0)/1000.0 AS p217_raw_um,
      num(c.P217_SUP_ha) AS p217_ofi_ha,
      COALESCE(
        CASE WHEN num(c.P217_SUP_ha) > 0 THEN num(c.P217_SUP_ha) ELSE NULL END,
        (num(c.P217_SUP_1) + COALESCE(num(c.P217_SUP_2),0)/1000.0) * u.equiv_ha
      ) AS p217_ha_final,
      u.p104_ha_final,
      u.cod,
      u.reg
    FROM v_raw c
    INNER JOIN ua_sup u ON c.ANIO_INT = u.anio AND c.UA_KEY = u.UA_KEY
    WHERE ROUND(num(c.RESFIN)) = 1
      AND ROUND(num(c.P204_TIPO)) IN (1,2,3)
      AND num(c.P219_EQUIV_KG) > 0 AND num(c.P219_EQUIV_KG) < 9999999
      AND (c.P220_1_VAL IS NOT NULL OR c.P220_1_CANT_1 IS NOT NULL)
  )
  SELECT
    u.anio,
    COUNT(*) AS n_ua_resfin1,
    SUM(CASE WHEN u.p104_ha_final IS NOT NULL THEN 1 ELSE 0 END) AS n_ua_con_p104,
    ROUND(MEDIAN(u.p104_raw_um), 4) AS p104_med_antes_conv_ua,
    ROUND(MEDIAN(u.p104_ha_final), 4) AS p104_med_ha_ua_no_pond,
    ROUND(MEDIAN(CASE WHEN u.cod = 1 THEN u.p104_ha_final END), 4) AS p104_med_ha_ua_nat,
    ROUND(MEDIAN(CASE WHEN u.cod = 2 THEN u.p104_ha_final END), 4) AS p104_med_ha_ua_emp,
    ROUND(MEDIAN(CASE WHEN u.reg = 1 THEN u.p104_ha_final END), 4) AS p104_med_ha_costa,
    ROUND(MEDIAN(CASE WHEN u.reg = 2 THEN u.p104_ha_final END), 4) AS p104_med_ha_sierra,
    ROUND(MEDIAN(CASE WHEN u.reg = 3 THEN u.p104_ha_final END), 4) AS p104_med_ha_selva,
    ROUND(100.0 * SUM(CASE WHEN u.um = 1 THEN 1 ELSE 0 END) / NULLIF(COUNT(u.um),0), 2) AS pct_um1_ha,
    ROUND(100.0 * SUM(CASE WHEN u.um = 2 THEN 1 ELSE 0 END) / NULLIF(COUNT(u.um),0), 2) AS pct_um2_m2,
    ROUND(100.0 * SUM(CASE WHEN u.um = 3 THEN 1 ELSE 0 END) / NULLIF(COUNT(u.um),0), 2) AS pct_um3_otra
  FROM ua_sup u
  GROUP BY 1 ORDER BY 1;
"))

# Mediana ponderada de P104_ha por anio (a nivel UA) y medianas P217 a nivel cultivo
dt_ua_pond <- as.data.table(dbGetQuery(con, "
  SELECT
    ANIO_INT AS anio,
    UA_KEY,
    MIN(ROUND(num(CODIGO))) AS cod,
    MIN(num(COALESCE(FACTOR_PRODUCTOR, FACTOR))) AS fac,
    COALESCE(
      MIN(CASE WHEN num(P104_SUP_ha) >= 0 THEN num(P104_SUP_ha) ELSE NULL END),
      MAX((num(COALESCE(P104_ENT, P104_SUP_1, P1202_ENT)) + COALESCE(num(COALESCE(P104_DEC, P104_SUP_2, P1202_DEC)),0)/1000.0) *
          (num(COALESCE(P104_EQUIV_1, P1202_EQUIV_1)) + COALESCE(num(COALESCE(P104_EQUIV_2, P1202_EQUIV_2)),0)/10000.0))
    ) AS p104_ha
  FROM v_raw
  WHERE ROUND(num(RESFIN)) = 1
  GROUP BY 1, 2;
"))

wmedian <- function(x, w) {
  ok <- !is.na(x) & !is.na(w) & w > 0
  if (!any(ok)) return(NA_real_)
  x <- x[ok]; w <- w[ok]
  ord <- order(x)
  x <- x[ord]; w <- w[ord]
  cw <- cumsum(w) / sum(w)
  x[which(cw >= 0.5)[1]]
}

pond_agg <- dt_ua_pond[, .(
  p104_med_ha_ua_pond = round(wmedian(p104_ha, fac), 4),
  p104_med_ha_ua_nat_pond = round(wmedian(p104_ha[cod == 1], fac[cod == 1]), 4),
  p104_mean_ha_ua_pond = round(weighted.mean(p104_ha[!is.na(p104_ha) & !is.na(fac) & fac > 0], fac[!is.na(p104_ha) & !is.na(fac) & fac > 0]), 4),
  p104_pct_gt_5ha_nopond = round(mean(p104_ha > 5, na.rm = TRUE) * 100, 2),
  p104_pct_gt_5ha_pond = round(sum(fac[!is.na(p104_ha) & p104_ha > 5 & !is.na(fac) & fac > 0]) * 100 /
                               sum(fac[!is.na(p104_ha) & !is.na(fac) & fac > 0]), 2),
  p104_pct_lt_1ha_nopond = round(mean(p104_ha < 1, na.rm = TRUE) * 100, 2),
  p104_pct_lt_1ha_pond = round(sum(fac[!is.na(p104_ha) & p104_ha < 1 & !is.na(fac) & fac > 0]) * 100 /
                               sum(fac[!is.na(p104_ha) & !is.na(fac) & fac > 0]), 2)
), by = anio]

c2_p217 <- as.data.table(dbGetQuery(con, "
  WITH ua_eq AS (
    SELECT ANIO_INT AS anio, UA_KEY,
           MAX(num(COALESCE(P104_EQUIV_1, P1202_EQUIV_1)) + COALESCE(num(COALESCE(P104_EQUIV_2, P1202_EQUIV_2)),0)/10000.0) AS equiv_ha,
           COALESCE(
             MIN(CASE WHEN num(P104_SUP_ha) >= 0 THEN num(P104_SUP_ha) ELSE NULL END),
             MAX((num(COALESCE(P104_ENT, P104_SUP_1, P1202_ENT)) + COALESCE(num(COALESCE(P104_DEC, P104_SUP_2, P1202_DEC)),0)/1000.0) *
                 (num(COALESCE(P104_EQUIV_1, P1202_EQUIV_1)) + COALESCE(num(COALESCE(P104_EQUIV_2, P1202_EQUIV_2)),0)/10000.0))
           ) AS p104_ha
    FROM v_raw
    GROUP BY 1, 2
  )
  SELECT
    c.ANIO_INT AS anio,
    COUNT(*) AS n_cult_p217,
    ROUND(MEDIAN(num(c.P217_SUP_1) + COALESCE(num(c.P217_SUP_2),0)/1000.0), 4) AS p217_med_antes_conv,
    ROUND(MEDIAN(num(c.P217_SUP_ha)), 4) AS p217_med_ofi_ha,
    ROUND(MEDIAN(COALESCE(CASE WHEN num(c.P217_SUP_ha)>0 THEN num(c.P217_SUP_ha) END, (num(c.P217_SUP_1)+COALESCE(num(c.P217_SUP_2),0)/1000.0)*u.equiv_ha)), 4) AS p217_med_calc_ha,
    ROUND(MEDIAN(u.p104_ha), 4) AS p104_med_ha_nivel_cultivo
  FROM v_raw c
  LEFT JOIN ua_eq u ON c.ANIO_INT = u.anio AND c.UA_KEY = u.UA_KEY
  WHERE ROUND(num(c.RESFIN)) = 1 AND ROUND(num(c.P204_TIPO)) IN (1,2,3)
    AND (c.P217_SUP_1 IS NOT NULL OR c.P217_SUP_ha IS NOT NULL)
  GROUP BY 1 ORDER BY 1;
"))

c2_all <- merge(merge(c2_comp, pond_agg, by = "anio", all = TRUE), c2_p217, by = "anio", all = TRUE)
fwrite(c2_all, "diagnosticos/salidas/t3_check02_superficie_salto_2022_2023.csv")

# ==============================================================================
# CHECK 3: Produccion (P219), >100,000 kg, cosecha real vs estimada ("cosechara")
# ==============================================================================
cat("Ejecutando Check 3: Produccion P219...\n")
c3_dist <- as.data.table(dbGetQuery(con, "
  WITH p AS (
    SELECT
      ANIO_INT AS anio,
      num(P219_CANT_1) AS c1,
      num(P219_CANT_2) AS c2,
      num(P219_EQUIV_KG) AS eq,
      CASE
        WHEN num(P219_CANT_1) >= 0 AND num(P219_CANT_1) < 9999999
         AND num(P219_EQUIV_KG) > 0 AND num(P219_EQUIV_KG) < 9999999
        THEN (num(P219_CANT_1) + CASE WHEN num(P219_CANT_2) >= 0 AND num(P219_CANT_2) < 999 THEN num(P219_CANT_2)/1000.0 ELSE 0.0 END) * num(P219_EQUIV_KG)
        ELSE NULL
      END AS prod_kg,
      CASE
        WHEN num(P219_EQUIV_KG) > 0 AND num(P219_EQUIV_KG) <= 1000
         AND num(P219_CANT_1) >= 0 AND num(P219_CANT_1) < 9999999
        THEN (num(P219_CANT_1) + CASE WHEN num(P219_CANT_2) >= 0 AND num(P219_CANT_2) < 999 THEN num(P219_CANT_2)/1000.0 ELSE 0.0 END) * num(P219_EQUIV_KG)
        ELSE NULL
      END AS prod_kg_limpia
    FROM v_raw
    WHERE ROUND(num(RESFIN)) = 1 AND ROUND(num(P204_TIPO)) IN (1,2,3)
  )
  SELECT
    anio,
    COUNT(*) AS n_cultivos,
    COUNT(eq) AS n_equiv,
    ROUND(MEDIAN(eq), 2) AS equiv_p50,
    ROUND(QUANTILE_CONT(eq, 0.99), 2) AS equiv_p99,
    ROUND(MAX(eq), 2) AS equiv_max,
    SUM(CASE WHEN eq > 1000 THEN 1 ELSE 0 END) AS n_equiv_gt1000,
    COUNT(prod_kg) AS n_prod_kg,
    ROUND(MIN(prod_kg), 2) AS prod_min,
    ROUND(QUANTILE_CONT(prod_kg, 0.25), 2) AS prod_p25,
    ROUND(QUANTILE_CONT(prod_kg, 0.50), 2) AS prod_p50,
    ROUND(QUANTILE_CONT(prod_kg, 0.75), 2) AS prod_p75,
    ROUND(QUANTILE_CONT(prod_kg, 0.99), 2) AS prod_p99,
    ROUND(MAX(prod_kg), 2) AS prod_max,
    SUM(CASE WHEN prod_kg > 100000 THEN 1 ELSE 0 END) AS n_gt_100k_bruta,
    SUM(CASE WHEN prod_kg_limpia > 100000 THEN 1 ELSE 0 END) AS n_gt_100k_limpia
  FROM p
  GROUP BY 1 ORDER BY 1;
"))
fwrite(c3_dist, "diagnosticos/salidas/t3_check03_p219_distribucion_anio.csv")

# Verificacion de P219_UM vs P219_EQUIV_KG (prueba de que P219_EQUIV_KG es peso unitario en kg)
c3_um <- as.data.table(dbGetQuery(con, "
  SELECT
    UPPER(TRIM(P219_UM)) AS p219_um,
    P219_UM_COD,
    COUNT(*) AS n,
    ROUND(MIN(num(P219_EQUIV_KG)), 3) AS eq_min,
    ROUND(MEDIAN(num(P219_EQUIV_KG)), 3) AS eq_p50,
    ROUND(MAX(num(P219_EQUIV_KG)), 3) AS eq_max,
    ROUND(MEDIAN(num(P219_CANT_1)), 2) AS cant1_p50
  FROM v_raw
  WHERE P219_UM IS NOT NULL AND num(P219_EQUIV_KG) > 0 AND num(P219_EQUIV_KG) < 9999999
  GROUP BY 1, 2
  ORDER BY 3 DESC
  LIMIT 30;
"))
fwrite(c3_um, "diagnosticos/salidas/t3_check03_p219_unidades_equiv.csv")

# Listado de registros con produccion > 100,000 kg (resumen por cultivo + listado completo/top 500)
c3_gt100k <- as.data.table(dbGetQuery(con, "
  WITH ua_eq AS (
    SELECT ANIO_INT AS anio, UA_KEY,
           MAX(num(COALESCE(P104_EQUIV_1, P1202_EQUIV_1)) + COALESCE(num(COALESCE(P104_EQUIV_2, P1202_EQUIV_2)),0)/10000.0) AS equiv_ha
    FROM v_raw GROUP BY 1, 2
  ),
  calc AS (
    SELECT
      c.ANIO_INT AS anio,
      c.CODIGO,
      c.CCDD,
      c.P204_COD,
      c.P204_NOM,
      c.P204_TIPO,
      c.P219_UM,
      c.P219_UM_COD,
      num(c.P219_CANT_1) AS p219_cant_1,
      num(c.P219_CANT_2) AS p219_cant_2,
      num(c.P219_EQUIV_KG) AS p219_equiv_kg,
      (num(c.P219_CANT_1) + CASE WHEN num(c.P219_CANT_2) >= 0 AND num(c.P219_CANT_2) < 999 THEN num(c.P219_CANT_2)/1000.0 ELSE 0.0 END) * num(c.P219_EQUIV_KG) AS prod_kg,
      COALESCE(
        CASE WHEN num(c.P217_SUP_ha) > 0 THEN num(c.P217_SUP_ha) END,
        (num(c.P217_SUP_1) + COALESCE(num(c.P217_SUP_2),0)/1000.0) * u.equiv_ha
      ) AS sup_ha
    FROM v_raw c
    LEFT JOIN ua_eq u ON c.ANIO_INT = u.anio AND c.UA_KEY = u.UA_KEY
    WHERE ROUND(num(c.RESFIN)) = 1 AND ROUND(num(c.P204_TIPO)) IN (1,2,3)
      AND num(c.P219_CANT_1) >= 0 AND num(c.P219_CANT_1) < 9999999
      AND num(c.P219_EQUIV_KG) > 0 AND num(c.P219_EQUIV_KG) < 9999999
  )
  SELECT *,
         ROUND(prod_kg / NULLIF(sup_ha, 0), 2) AS rendimiento_kg_ha
  FROM calc
  WHERE prod_kg > 100000
  ORDER BY prod_kg DESC;
"))
fwrite(c3_gt100k, "diagnosticos/salidas/t3_check03_produccion_gt_100000kg.csv")

# Cosecha real vs "cosechara" (estimada): revisar P207_FIN_ANIO > ANIO, P215, P216_3
c3_est <- as.data.table(dbGetQuery(con, "
  SELECT
    ANIO_INT AS anio,
    COUNT(*) AS n_cultivos,
    SUM(CASE WHEN num(P207_FIN_ANIO) > ANIO_INT THEN 1 ELSE 0 END) AS fin_anio_gt_anio_encuesta,
    SUM(CASE WHEN num(P207_FIN_ANIO) = ANIO_INT THEN 1 ELSE 0 END) AS fin_anio_eq_anio_encuesta,
    SUM(CASE WHEN num(P207_FIN_ANIO) < ANIO_INT THEN 1 ELSE 0 END) AS fin_anio_lt_anio_encuesta,
    SUM(CASE WHEN P207_FIN_ANIO IS NULL THEN 1 ELSE 0 END) AS fin_anio_na,
    SUM(CASE WHEN ROUND(num(P215)) = 1 THEN 1 ELSE 0 END) AS p215_cosecho_todo_si,
    SUM(CASE WHEN ROUND(num(P215)) = 2 THEN 1 ELSE 0 END) AS p215_cosecho_todo_no,
    SUM(CASE WHEN ROUND(num(P216_3)) = 1 THEN 1 ELSE 0 END) AS p216_3_falta_cosechar
  FROM v_raw
  WHERE ROUND(num(RESFIN)) = 1 AND ROUND(num(P204_TIPO)) IN (1,2,3)
  GROUP BY 1 ORDER BY 1;
"))
fwrite(c3_est, "diagnosticos/salidas/t3_check03_cosecha_real_vs_estimada.csv")

# ==============================================================================
# CHECK 4: Riego (P208 x P212 x P213 por anio)
# ==============================================================================
cat("Ejecutando Check 4: Riego P208 x P212 x P213...\n")
c4_cross <- as.data.table(dbGetQuery(con, "
  SELECT
    ANIO_INT AS anio,
    COALESCE(CAST(ROUND(num(P208)) AS VARCHAR), 'NA') AS P208,
    COALESCE(CAST(ROUND(num(P212)) AS VARCHAR), 'NA') AS P212,
    COALESCE(CAST(ROUND(num(P213)) AS VARCHAR), 'NA') AS P213,
    COUNT(*) AS n
  FROM v_raw
  WHERE ROUND(num(RESFIN)) = 1 AND ROUND(num(P204_TIPO)) IN (1,2,3)
  GROUP BY 1, 2, 3, 4
  ORDER BY 1, 2, 3, 4;
"))
fwrite(c4_cross, "diagnosticos/salidas/t3_check04_riego_p208_p212_p213.csv")

c4_res <- as.data.table(dbGetQuery(con, "
  SELECT
    ANIO_INT AS anio,
    COUNT(*) AS n_cultivos,
    SUM(CASE WHEN P208 IS NOT NULL THEN 1 ELSE 0 END) AS n_p208,
    SUM(CASE WHEN P212 IS NOT NULL THEN 1 ELSE 0 END) AS n_p212,
    SUM(CASE WHEN P213 IS NOT NULL THEN 1 ELSE 0 END) AS n_p213,
    SUM(CASE WHEN ROUND(num(P212)) = 1 THEN 1 ELSE 0 END) AS p212_secano,
    SUM(CASE WHEN ROUND(num(P212)) = 1 AND P213 IS NULL THEN 1 ELSE 0 END) AS secano_con_p213_na,
    SUM(CASE WHEN ROUND(num(P212)) = 1 AND P213 IS NOT NULL THEN 1 ELSE 0 END) AS secano_con_p213_no_na,
    SUM(CASE WHEN ROUND(num(P212)) BETWEEN 2 AND 7 THEN 1 ELSE 0 END) AS p212_riego,
    SUM(CASE WHEN ROUND(num(P212)) BETWEEN 2 AND 7 AND P213 IS NULL THEN 1 ELSE 0 END) AS riego_con_p213_na,
    SUM(CASE WHEN ROUND(num(P212)) BETWEEN 2 AND 7 AND P213 IS NOT NULL THEN 1 ELSE 0 END) AS riego_con_p213_no_na,
    SUM(CASE WHEN P212 IS NULL AND P213 IS NULL THEN 1 ELSE 0 END) AS ambos_na,
    SUM(CASE WHEN P212 IS NULL AND P213 IS NOT NULL THEN 1 ELSE 0 END) AS p212_na_pero_p213_no_na
  FROM v_raw
  WHERE ROUND(num(RESFIN)) = 1 AND ROUND(num(P204_TIPO)) IN (1,2,3)
  GROUP BY 1 ORDER BY 1;
"))
fwrite(c4_res, "diagnosticos/salidas/t3_check04_riego_resumen_secano_na.csv")

# ==============================================================================
# CHECK 5: P1206 (maquinaria) por anio
# ==============================================================================
cat("Ejecutando Check 5: P1206 maquinaria...\n")
c5_maq <- as.data.table(dbGetQuery(con, "
  SELECT
    ANIO_INT AS anio,
    COUNT(*) AS n_total,
    COUNT(P1206) AS n_p1206,
    SUM(CASE WHEN ROUND(num(P1206)) = 1 THEN 1 ELSE 0 END) AS p1206_1,
    SUM(CASE WHEN ROUND(num(P1206)) = 2 THEN 1 ELSE 0 END) AS p1206_2,
    SUM(CASE WHEN P1206 IS NOT NULL AND ROUND(num(P1206)) NOT IN (1,2) THEN 1 ELSE 0 END) AS p1206_otro,
    COUNT(P1206_SUP_1) AS n_p1206_sup1,
    COUNT(P1206A) AS n_p1206a,
    COUNT(DISTINCT CASE WHEN P1206 IS NOT NULL THEN UA_KEY END) AS uas_con_p1206
  FROM v_raw
  GROUP BY 1 ORDER BY 1;
"))
fwrite(c5_maq, "diagnosticos/salidas/t3_check05_p1206_maquinaria.csv")

# ==============================================================================
# CHECK 6: P111_1 (tenencia), llave parcela y cultivos sin parcela asociada
# ==============================================================================
cat("Ejecutando Check 6: P111_1 tenencia y llave parcela...\n")
c6_ten <- as.data.table(dbGetQuery(con, "
  WITH ten_parc AS (
    SELECT
      ANIO_INT AS anio,
      UA_KEY,
      TRIM(COALESCE(P105, P105_N)) AS parc_key,
      MAX(CASE WHEN ROUND(num(COALESCE(P111_1, P110_1, P1215A_1))) = 1 THEN 1
               WHEN ROUND(num(COALESCE(P111_1, P110_1, P1215A_1))) = 0 THEN 0 END) AS ten_prop
    FROM v_raw
    WHERE COALESCE(P111_1, P110_1, P1215A_1) IS NOT NULL
    GROUP BY 1, 2, 3
  ),
  ten_ua AS (
    SELECT
      ANIO_INT AS anio,
      UA_KEY,
      COUNT(DISTINCT TRIM(COALESCE(P105, P105_N))) AS n_parcelas_con_ten,
      COUNT(DISTINCT CASE WHEN ROUND(num(COALESCE(P111_1, P110_1, P1215A_1))) IN (0,1) THEN ROUND(num(COALESCE(P111_1, P110_1, P1215A_1))) END) AS n_vals_ten_en_ua,
      MAX(CASE WHEN ROUND(num(COALESCE(P111_1, P110_1, P1215A_1))) = 1 THEN 1
               WHEN ROUND(num(COALESCE(P111_1, P110_1, P1215A_1))) = 0 THEN 0 END) AS ten_ua_max
    FROM v_raw
    WHERE COALESCE(P111_1, P110_1, P1215A_1) IS NOT NULL
    GROUP BY 1, 2
  ),
  cult AS (
    SELECT
      ANIO_INT AS anio,
      UA_KEY,
      TRIM(COALESCE(P105, P105_N)) AS parc_key,
      CASE WHEN COALESCE(P111_1, P110_1, P1215A_1) IS NOT NULL THEN 1 ELSE 0 END AS tiene_ten_misma_fila
    FROM v_raw
    WHERE ROUND(num(RESFIN)) = 1 AND ROUND(num(P204_TIPO)) IN (1,2,3)
  )
  SELECT
    c.anio,
    COUNT(*) AS n_cultivos,
    SUM(c.tiene_ten_misma_fila) AS cult_ten_en_misma_fila,
    SUM(CASE WHEN c.parc_key IS NOT NULL THEN 1 ELSE 0 END) AS cult_con_llave_parcela,
    SUM(CASE WHEN c.parc_key IS NULL THEN 1 ELSE 0 END) AS cult_sin_llave_parcela,
    SUM(CASE WHEN tp.ten_prop IS NOT NULL THEN 1 ELSE 0 END) AS cult_match_exacto_parcela,
    SUM(CASE WHEN tp.ten_prop IS NULL AND tu.ten_ua_max IS NOT NULL THEN 1 ELSE 0 END) AS cult_solo_match_ua,
    SUM(CASE WHEN tp.ten_prop IS NULL AND tu.ten_ua_max IS NULL THEN 1 ELSE 0 END) AS cult_sin_match_tenencia,
    SUM(CASE WHEN tp.ten_prop IS NOT NULL AND tu.ten_ua_max IS NOT NULL AND tp.ten_prop <> tu.ten_ua_max THEN 1 ELSE 0 END) AS cult_difiere_parcela_vs_ua_max
  FROM cult c
  LEFT JOIN ten_parc tp ON c.anio = tp.anio AND c.UA_KEY = tp.UA_KEY AND c.parc_key = tp.parc_key
  LEFT JOIN ten_ua tu ON c.anio = tu.anio AND c.UA_KEY = tu.UA_KEY
  GROUP BY 1 ORDER BY 1;
"))
fwrite(c6_ten, "diagnosticos/salidas/t3_check06_p111_1_tenencia_llave_parcela.csv")

# ==============================================================================
# CHECK 7: P236, P238, P240, P214 (nivel cultivo vs productor)
# ==============================================================================
cat("Ejecutando Check 7: P236, P238, P240, P214...\n")
c7_ins <- as.data.table(dbGetQuery(con, "
  WITH e200 AS (
    SELECT ANIO_INT AS anio, UA_KEY, TRIM(P234_COD) AS cod_c,
           MIN(CASE WHEN ROUND(num(P236)) IN (1,2) THEN ROUND(num(P236)) END) AS p236,
           MIN(CASE WHEN ROUND(num(P238)) IN (1,2) THEN ROUND(num(P238)) END) AS p238,
           MIN(CASE WHEN ROUND(num(P240)) IN (1,2) THEN ROUND(num(P240)) END) AS p240
    FROM v_raw
    WHERE P234_COD IS NOT NULL AND (P236 IS NOT NULL OR P238 IS NOT NULL OR P240 IS NOT NULL)
    GROUP BY 1, 2, 3
  ),
  ua_var AS (
    SELECT anio, UA_KEY,
           COUNT(DISTINCT cod_c) AS n_cult_200e,
           COUNT(DISTINCT p236) AS d_p236,
           COUNT(DISTINCT p238) AS d_p238,
           COUNT(DISTINCT p240) AS d_p240
    FROM e200 GROUP BY 1, 2
  ),
  cult AS (
    SELECT
      c.ANIO_INT AS anio,
      c.UA_KEY,
      TRIM(c.P204_COD) AS cod_c,
      ROUND(num(c.P204_TIPO)) AS tipo,
      ROUND(num(c.P214)) AS p214,
      CASE WHEN c.P236 IS NOT NULL OR c.P238 IS NOT NULL OR c.P240 IS NOT NULL THEN 1 ELSE 0 END AS ins_misma_fila,
      CASE WHEN e.cod_c IS NOT NULL THEN 1 ELSE 0 END AS ins_match_200e
    FROM v_raw c
    LEFT JOIN e200 e ON c.ANIO_INT = e.anio AND c.UA_KEY = e.UA_KEY AND TRIM(c.P204_COD) = e.cod_c
    WHERE ROUND(num(c.RESFIN)) = 1 AND ROUND(num(c.P204_TIPO)) IN (1,2,3)
  ),
  ua_var_res AS (
    SELECT anio,
           COUNT(*) AS uas_en_200e,
           SUM(CASE WHEN n_cult_200e > 1 THEN 1 ELSE 0 END) AS uas_multi_cult_200e,
           SUM(CASE WHEN d_p236 > 1 THEN 1 ELSE 0 END) AS uas_p236_varia_entre_cultivos,
           SUM(CASE WHEN d_p238 > 1 THEN 1 ELSE 0 END) AS uas_p238_varia_entre_cultivos,
           SUM(CASE WHEN d_p240 > 1 THEN 1 ELSE 0 END) AS uas_p240_varia_entre_cultivos
    FROM ua_var GROUP BY 1
  )
  SELECT
    c.anio,
    COUNT(*) AS n_cultivos,
    SUM(c.ins_misma_fila) AS ins_en_misma_fila,
    SUM(c.ins_match_200e) AS ins_match_por_p234_cod,
    ROUND(100.0 * SUM(GREATEST(c.ins_misma_fila, c.ins_match_200e)) / COUNT(*), 2) AS pct_cultivos_con_insumos,
    SUM(CASE WHEN c.tipo = 1 THEN 1 ELSE 0 END) AS n_transitorios,
    SUM(CASE WHEN c.tipo = 1 AND c.p214 IN (1,2) THEN 1 ELSE 0 END) AS trans_con_p214,
    SUM(CASE WHEN c.tipo IN (2,3) THEN 1 ELSE 0 END) AS n_permanentes,
    SUM(CASE WHEN c.tipo IN (2,3) AND c.p214 IN (1,2) THEN 1 ELSE 0 END) AS perm_con_p214,
    MAX(u.uas_en_200e) AS uas_en_200e,
    MAX(u.uas_multi_cult_200e) AS uas_multi_cult_200e,
    MAX(u.uas_p236_varia_entre_cultivos) AS uas_p236_varia,
    MAX(u.uas_p238_varia_entre_cultivos) AS uas_p238_varia,
    MAX(u.uas_p240_varia_entre_cultivos) AS uas_p240_varia
  FROM cult c
  LEFT JOIN ua_var_res u ON c.anio = u.anio
  GROUP BY 1 ORDER BY 1;
"))
fwrite(c7_ins, "diagnosticos/salidas/t3_check07_p236_p238_p240_p214.csv")

# ==============================================================================
# CHECK 8: P1105 y P1106 categorias por anio (titulares P1102=1 y todos Cap1100)
# ==============================================================================
cat("Ejecutando Check 8: P1105 y P1106 categorias por anio...\n")
c8_1105 <- as.data.table(dbGetQuery(con, "
  SELECT ANIO_INT AS anio, 'P1105' AS variable,
         COALESCE(CAST(ROUND(num(P1105)) AS VARCHAR), 'NA') AS categoria,
         COUNT(*) AS n_todos_cap1100,
         SUM(CASE WHEN ROUND(num(P1102)) = 1 THEN 1 ELSE 0 END) AS n_titular_p1102_1
  FROM v_raw
  WHERE P1105 IS NOT NULL OR P1102 IS NOT NULL
  GROUP BY 1, 2, 3
  ORDER BY 1, 3;
"))
c8_1106 <- as.data.table(dbGetQuery(con, "
  SELECT ANIO_INT AS anio, 'P1106' AS variable,
         COALESCE(CAST(ROUND(num(P1106)) AS VARCHAR), 'NA') AS categoria,
         COUNT(*) AS n_todos_cap1100,
         SUM(CASE WHEN ROUND(num(P1102)) = 1 THEN 1 ELSE 0 END) AS n_titular_p1102_1
  FROM v_raw
  WHERE P1106 IS NOT NULL OR P1102 IS NOT NULL
  GROUP BY 1, 2, 3
  ORDER BY 1, 3;
"))
fwrite(rbind(c8_1105, c8_1106), "diagnosticos/salidas/t3_check08_p1105_p1106_categorias.csv")

# ==============================================================================
# CHECK 9: Huecos (P901, P905, P1106 en 2021; P101 en 2018, 2021; ausencia 2020)
# ==============================================================================
cat("Ejecutando Check 9: Huecos estructurales...\n")
c9_huecos <- as.data.table(dbGetQuery(con, "
  SELECT
    ANIO_INT AS anio,
    COUNT(*) AS n_filas_raw,
    COUNT(DISTINCT UA_KEY) AS n_uas_raw,
    COUNT(P101) AS n_p101,
    COUNT(P901) AS n_p901,
    COUNT(P905) AS n_p905,
    COUNT(P1106) AS n_p1106,
    COUNT(P1103) AS n_p1103,
    COUNT(P1105) AS n_p1105,
    COUNT(OMICAP900) AS n_omicap900,
    COUNT(OMICAP1100) AS n_omicap1100,
    COUNT(OMICAP100A_01) AS n_omicap100a01
  FROM v_raw
  GROUP BY 1 ORDER BY 1;
"))
fwrite(c9_huecos, "diagnosticos/salidas/t3_check09_huecos.csv")

# ==============================================================================
# CHECK 10: CODIGO (persona natural vs empresa) + variables NA en empresas + CCDD NA 2024-2025
# ==============================================================================
cat("Ejecutando Check 10: CODIGO y empresas...\n")
c10_cod <- as.data.table(dbGetQuery(con, "
  SELECT
    ANIO_INT AS anio,
    COALESCE(CAST(ROUND(num(CODIGO)) AS VARCHAR), 'NA') AS CODIGO,
    COUNT(*) AS n_filas_raw,
    COUNT(DISTINCT UA_KEY) AS n_uas,
    SUM(CASE WHEN CCDD IS NULL THEN 1 ELSE 0 END) AS ccdd_na,
    SUM(CASE WHEN CCPP IS NULL THEN 1 ELSE 0 END) AS ccpp_na,
    SUM(CASE WHEN CCDI IS NULL THEN 1 ELSE 0 END) AS ccdi_na,
    SUM(CASE WHEN REGION IS NULL THEN 1 ELSE 0 END) AS region_na,
    SUM(CASE WHEN P101 IS NOT NULL THEN 1 ELSE 0 END) AS p101_non_na,
    SUM(CASE WHEN P1103 IS NOT NULL THEN 1 ELSE 0 END) AS p1103_non_na,
    SUM(CASE WHEN P1104_A IS NOT NULL THEN 1 ELSE 0 END) AS p1104a_non_na,
    SUM(CASE WHEN P1105 IS NOT NULL THEN 1 ELSE 0 END) AS p1105_non_na,
    SUM(CASE WHEN P1106 IS NOT NULL THEN 1 ELSE 0 END) AS p1106_non_na,
    SUM(CASE WHEN P104_SUP_ha IS NOT NULL OR P104_ENT IS NOT NULL THEN 1 ELSE 0 END) AS p104_non_na,
    SUM(CASE WHEN P1001A_TOTAL IS NOT NULL THEN 1 ELSE 0 END) AS p1001a_non_na
  FROM v_raw
  GROUP BY 1, 2
  ORDER BY 1, 2;
"))
fwrite(c10_cod, "diagnosticos/salidas/t3_check10_codigo_empresas_raw.csv")

# Tambien en dataset_modelo_2015_2025.parquet: % NA de todas las variables para CODIGO=2 vs CODIGO=1
c10_mod <- as.data.table(dbGetQuery(con, "
  SELECT
    ANIO, CODIGO,
    COUNT(*) AS n,
    ROUND(100.0*SUM(CASE WHEN CCDD IS NULL THEN 1 ELSE 0 END)/COUNT(*),2) AS pct_na_CCDD,
    ROUND(100.0*SUM(CASE WHEN REGION IS NULL THEN 1 ELSE 0 END)/COUNT(*),2) AS pct_na_REGION,
    ROUND(100.0*SUM(CASE WHEN P101 IS NULL THEN 1 ELSE 0 END)/COUNT(*),2) AS pct_na_P101,
    ROUND(100.0*SUM(CASE WHEN P1104_A IS NULL THEN 1 ELSE 0 END)/COUNT(*),2) AS pct_na_P1104_A,
    ROUND(100.0*SUM(CASE WHEN P1103 = 0 OR P1103 IS NULL THEN 1 ELSE 0 END)/COUNT(*),2) AS pct_na0_P1103,
    ROUND(100.0*SUM(CASE WHEN P1105 = 0 OR P1105 IS NULL THEN 1 ELSE 0 END)/COUNT(*),2) AS pct_na0_P1105,
    ROUND(100.0*SUM(CASE WHEN P1106 = 0 OR P1106 IS NULL THEN 1 ELSE 0 END)/COUNT(*),2) AS pct_na0_P1106,
    ROUND(100.0*SUM(CASE WHEN P104_SUP_ha IS NULL THEN 1 ELSE 0 END)/COUNT(*),2) AS pct_na_P104,
    ROUND(100.0*SUM(CASE WHEN P1001A_TOTAL IS NULL THEN 1 ELSE 0 END)/COUNT(*),2) AS pct_na_P1001A
  FROM v_mod
  GROUP BY 1, 2
  ORDER BY 1, 2;
"))
fwrite(c10_mod, "diagnosticos/salidas/t3_check10_codigo_empresas_modelo.csv")

# ==============================================================================
# CHECK 11: Diseno muestral (ESTRATO, NSEGM, CONGLOMERADO, CONGLOME, FACTOR, FACTOR_PRODUCTOR)
# ==============================================================================
cat("Ejecutando Check 11: Diseno muestral...\n")
c11_dis <- as.data.table(dbGetQuery(con, "
  SELECT
    ANIO_INT AS anio,
    COUNT(*) AS n_total,
    COUNT(ESTRATO) AS n_estrato,
    COUNT(DISTINCT ESTRATO) AS dist_estrato,
    COUNT(NSEGM) AS n_nsegm,
    COUNT(CONGLOMERADO) AS n_conglomerado,
    COUNT(CONGLOME) AS n_conglome,
    COUNT(NSELUA) AS n_nselua,
    COUNT(ID_PROD) AS n_id_prod,
    COUNT(FACTOR) AS n_factor,
    COUNT(FACTOR_PRODUCTOR) AS n_factor_prod,
    COUNT(FACTOR_SUPERFICIE) AS n_factor_sup
  FROM v_raw
  GROUP BY 1 ORDER BY 1;
"))
fwrite(c11_dis, "diagnosticos/salidas/t3_check11_diseno_muestral_cobertura.csv")

c11_est <- as.data.table(dbGetQuery(con, "
  SELECT ANIO_INT AS anio, ESTRATO, COUNT(*) AS n
  FROM v_raw
  WHERE ESTRATO IS NOT NULL
  GROUP BY 1, 2
  ORDER BY 1, 3 DESC;
"))
fwrite(c11_est, "diagnosticos/salidas/t3_check11_estrato_valores_anio.csv")

c11_cong <- as.data.table(dbGetQuery(con, "
  SELECT
    ANIO_INT AS anio,
    COUNT(*) AS n_conglome_non_null,
    COUNT(DISTINCT CONGLOME) AS dist_conglome,
    COUNT(CONGLOMERADO) AS tambien_tiene_conglomerado,
    COUNT(NSEGM) AS tambien_tiene_nsegm,
    COUNT(RESFIN) AS con_resfin,
    COUNT(P204_TIPO) AS con_p204_tipo,
    COUNT(P101) AS con_p101,
    COUNT(P901) AS con_p901,
    COUNT(P1206) AS con_p1206,
    MIN(CONGLOME) AS ej_min,
    MAX(CONGLOME) AS ej_max
  FROM v_raw
  WHERE CONGLOME IS NOT NULL
  GROUP BY 1 ORDER BY 1;
"))
fwrite(c11_cong, "diagnosticos/salidas/t3_check11_conglome_no_vacio.csv")

# ==============================================================================
# CHECK 12: Conflictos de FACTOR_PRODUCTOR (y FACTOR)
# ==============================================================================
cat("Ejecutando Check 12: Conflictos de FACTOR_PRODUCTOR...\n")
c12_conf <- as.data.table(dbGetQuery(con, "
  WITH f_ua AS (
    SELECT
      ANIO_INT AS anio,
      UA_KEY,
      COUNT(*) AS n_filas_ua,
      COUNT(DISTINCT ROUND(num(COALESCE(FACTOR_PRODUCTOR, FACTOR)), 6)) AS n_dist_fac,
      MIN(num(COALESCE(FACTOR_PRODUCTOR, FACTOR))) AS f_min,
      MAX(num(COALESCE(FACTOR_PRODUCTOR, FACTOR))) AS f_max,
      COUNT(DISTINCT ROUND(num(FACTOR_PRODUCTOR), 6)) AS n_dist_fp_estricto,
      MIN(num(FACTOR_PRODUCTOR)) AS fp_min,
      MAX(num(FACTOR_PRODUCTOR)) AS fp_max
    FROM v_raw
    WHERE num(COALESCE(FACTOR_PRODUCTOR, FACTOR)) > 0
    GROUP BY 1, 2
  )
  SELECT
    anio,
    COUNT(*) AS total_uas_con_factor,
    SUM(CASE WHEN n_dist_fac > 1 THEN 1 ELSE 0 END) AS uas_conflicto_coalesce,
    ROUND(100.0 * SUM(CASE WHEN n_dist_fac > 1 THEN 1 ELSE 0 END) / COUNT(*), 2) AS pct_conflicto_coalesce,
    ROUND(MEDIAN(CASE WHEN n_dist_fac > 1 THEN f_max / NULLIF(f_min, 0) END), 4) AS ratio_max_min_p50,
    ROUND(QUANTILE_CONT(CASE WHEN n_dist_fac > 1 THEN f_max / NULLIF(f_min, 0) END, 0.95), 4) AS ratio_max_min_p95,
    ROUND(MAX(CASE WHEN n_dist_fac > 1 THEN f_max / NULLIF(f_min, 0) END), 4) AS ratio_max_min_max,
    SUM(CASE WHEN n_dist_fp_estricto > 1 THEN 1 ELSE 0 END) AS uas_conflicto_fp_estricto
  FROM f_ua
  GROUP BY 1 ORDER BY 1;
"))
fwrite(c12_conf, "diagnosticos/salidas/t3_check12_conflictos_factor_resumen_anio.csv")

# Desagregacion de conflictos por anio, RESFIN y MODULO_ORIGEN (2025) / presencia de factor
c12_desag <- as.data.table(dbGetQuery(con, "
  WITH conf_ua AS (
    SELECT ANIO_INT AS anio, UA_KEY,
           MIN(num(COALESCE(FACTOR_PRODUCTOR, FACTOR))) AS f_min,
           MAX(num(COALESCE(FACTOR_PRODUCTOR, FACTOR))) AS f_max
    FROM v_raw
    WHERE num(COALESCE(FACTOR_PRODUCTOR, FACTOR)) > 0
    GROUP BY 1, 2
    HAVING COUNT(DISTINCT ROUND(num(COALESCE(FACTOR_PRODUCTOR, FACTOR)), 6)) > 1
  )
  SELECT
    r.ANIO_INT AS anio,
    COALESCE(r.MODULO_ORIGEN, 'SIN_COL_MODULO_2014_2024') AS MODULO_ORIGEN,
    COALESCE(CAST(ROUND(num(r.RESFIN)) AS VARCHAR), 'NA') AS RESFIN,
    COUNT(*) AS n_filas_en_uas_conflicto,
    COUNT(DISTINCT r.UA_KEY) AS n_uas_conflicto,
    ROUND(MEDIAN(num(COALESCE(r.FACTOR_PRODUCTOR, r.FACTOR))), 4) AS med_factor,
    ROUND(MEDIAN(c.f_max / NULLIF(c.f_min, 0)), 4) AS med_ratio_max_min,
    ROUND(MAX(c.f_max / NULLIF(c.f_min, 0)), 4) AS max_ratio_max_min
  FROM v_raw r
  INNER JOIN conf_ua c ON r.ANIO_INT = c.anio AND r.UA_KEY = c.UA_KEY
  WHERE num(COALESCE(r.FACTOR_PRODUCTOR, r.FACTOR)) > 0
  GROUP BY 1, 2, 3
  ORDER BY 1, 4 DESC;
"))
fwrite(c12_desag, "diagnosticos/salidas/t3_check12_conflictos_factor_desagregado.csv")

# Verificar tambien si dentro de una misma UA-anio en 2025 hay conflicto entre MODULO_ORIGEN (ej Caratula vs Cap200AB vs Cap100)
c12_mod25 <- as.data.table(dbGetQuery(con, "
  WITH conf_ua AS (
    SELECT UA_KEY
    FROM v_raw
    WHERE ANIO_INT = 2025 AND num(FACTOR_PRODUCTOR) > 0
    GROUP BY 1
    HAVING COUNT(DISTINCT ROUND(num(FACTOR_PRODUCTOR), 6)) > 1
  )
  SELECT
    r.MODULO_ORIGEN,
    r.RESFIN,
    COUNT(*) AS n_filas,
    COUNT(DISTINCT r.UA_KEY) AS n_uas,
    COUNT(DISTINCT ROUND(num(r.FACTOR_PRODUCTOR), 6)) AS n_factores_dist,
    ROUND(MIN(num(r.FACTOR_PRODUCTOR)), 4) AS f_min,
    ROUND(MEDIAN(num(r.FACTOR_PRODUCTOR)), 4) AS f_med,
    ROUND(MAX(num(r.FACTOR_PRODUCTOR)), 4) AS f_max
  FROM v_raw r
  INNER JOIN conf_ua c ON r.UA_KEY = c.UA_KEY
  WHERE r.ANIO_INT = 2025 AND num(r.FACTOR_PRODUCTOR) > 0
  GROUP BY 1, 2
  ORDER BY 3 DESC;
"))
fwrite(c12_mod25, "diagnosticos/salidas/t3_check12_conflictos_factor_2025_modulos.csv")

# ==============================================================================
# CHECK 13: Cascada de filas (6.29M -> 1,267,692) por anio + caracterizacion ~429k P219 invalido
# ==============================================================================
cat("Ejecutando Check 13: Cascada de filas y ~429k P219 invalido...\n")
c13_casc <- as.data.table(dbGetQuery(con, "
  SELECT
    ANIO_INT AS anio,
    COUNT(*) AS paso0_raw_total,
    SUM(CASE WHEN ANIO_INT < 2015 OR ANIO_INT IS NULL THEN 1 ELSE 0 END) AS excl_anio_2014,
    SUM(CASE WHEN ANIO_INT >= 2015 THEN 1 ELSE 0 END) AS paso1_serie_2015_2025,
    SUM(CASE WHEN ANIO_INT >= 2015 AND COALESCE(ROUND(num(RESFIN)), -1) <> 1 THEN 1 ELSE 0 END) AS excl_resfin_no_1,
    SUM(CASE WHEN ANIO_INT >= 2015 AND ROUND(num(RESFIN)) = 1 THEN 1 ELSE 0 END) AS paso2_resfin_1,
    SUM(CASE WHEN ANIO_INT >= 2015 AND ROUND(num(RESFIN)) = 1 AND COALESCE(ROUND(num(P204_TIPO)), -1) NOT IN (1,2,3) THEN 1 ELSE 0 END) AS excl_p204_tipo_no_123,
    SUM(CASE WHEN ANIO_INT >= 2015 AND ROUND(num(RESFIN)) = 1 AND ROUND(num(P204_TIPO)) IN (1,2,3) THEN 1 ELSE 0 END) AS paso3_p204_tipo_123,
    SUM(CASE WHEN ANIO_INT >= 2015 AND ROUND(num(RESFIN)) = 1 AND ROUND(num(P204_TIPO)) IN (1,2,3)
             AND (num(P219_EQUIV_KG) IS NULL OR num(P219_EQUIV_KG) <= 0 OR num(P219_EQUIV_KG) >= 9999999) THEN 1 ELSE 0 END) AS excl_p219_invalido,
    SUM(CASE WHEN ANIO_INT >= 2015 AND ROUND(num(RESFIN)) = 1 AND ROUND(num(P204_TIPO)) IN (1,2,3)
             AND num(P219_EQUIV_KG) > 0 AND num(P219_EQUIV_KG) < 9999999 THEN 1 ELSE 0 END) AS paso4_p219_valido,
    SUM(CASE WHEN ANIO_INT >= 2015 AND ROUND(num(RESFIN)) = 1 AND ROUND(num(P204_TIPO)) IN (1,2,3)
             AND num(P219_EQUIV_KG) > 0 AND num(P219_EQUIV_KG) < 9999999
             AND P220_1_VAL IS NULL AND P220_1_CANT_1 IS NULL THEN 1 ELSE 0 END) AS excl_sin_info_venta,
    SUM(CASE WHEN ANIO_INT >= 2015 AND ROUND(num(RESFIN)) = 1 AND ROUND(num(P204_TIPO)) IN (1,2,3)
             AND num(P219_EQUIV_KG) > 0 AND num(P219_EQUIV_KG) < 9999999
             AND (P220_1_VAL IS NOT NULL OR P220_1_CANT_1 IS NOT NULL) THEN 1 ELSE 0 END) AS paso5_final_candidato
  FROM v_raw
  GROUP BY 1 ORDER BY 1;
"))

# Cruzar con conteo exacto en dataset_modelo_2015_2025.parquet y en ENA_2015_2025.duckdb (READ_ONLY)
mod_an <- as.data.table(dbGetQuery(con, "SELECT ANIO AS anio, COUNT(*) AS filas_parquet_modelo FROM v_mod GROUP BY 1 ORDER BY 1;"))
con_ro <- dbConnect(duckdb(), dbdir = db_proc, read_only = TRUE)
dbExecute(con_ro, "PRAGMA memory_limit='3GB';")
duck_an <- as.data.table(dbGetQuery(con_ro, "SELECT CAST(TRY_CAST(ANIO AS DOUBLE) AS INTEGER) AS anio, COUNT(*) AS filas_duckdb_ena FROM ena_2015_2025 GROUP BY 1 ORDER BY 1;"))
dbDisconnect(con_ro, shutdown = TRUE)

c13_casc <- merge(merge(c13_casc, duck_an, by = "anio", all = TRUE), mod_an, by = "anio", all = TRUE)
fwrite(c13_casc, "diagnosticos/salidas/t3_check13_cascada_filas_por_anio.csv")

# Caracterizacion de las ~429k filas eliminadas por P219 invalido
c13_p219_inv <- as.data.table(dbGetQuery(con, "
  SELECT
    ANIO_INT AS anio,
    ROUND(num(P204_TIPO)) AS P204_TIPO,
    COALESCE(MODULO_ORIGEN, '2015_2024_SIN_MOD') AS MODULO_ORIGEN,
    CASE
      WHEN P219_EQUIV_KG IS NULL THEN 'P219_EQUIV_KG_NULL'
      WHEN num(P219_EQUIV_KG) <= 0 THEN 'P219_EQUIV_KG_LE0'
      WHEN num(P219_EQUIV_KG) >= 9999999 THEN 'P219_EQUIV_KG_CENTINELA'
      ELSE 'OTRO'
    END AS motivo_p219,
    COUNT(*) AS n,
    SUM(CASE WHEN P219_CANT_1 IS NOT NULL THEN 1 ELSE 0 END) AS con_p219_cant1,
    SUM(CASE WHEN P217_SUP_1 IS NOT NULL OR P217_SUP_ha IS NOT NULL THEN 1 ELSE 0 END) AS con_p217,
    SUM(CASE WHEN P220_1_VAL IS NOT NULL OR P220_1_CANT_1 IS NOT NULL THEN 1 ELSE 0 END) AS con_p220_venta,
    SUM(CASE WHEN num(P207_FIN_ANIO) > ANIO_INT THEN 1 ELSE 0 END) AS con_fin_anio_futuro,
    SUM(CASE WHEN ROUND(num(P216_3)) = 1 THEN 1 ELSE 0 END) AS con_p216_3_falta_cosechar,
    SUM(CASE WHEN P218B IS NOT NULL OR P218A IS NOT NULL THEN 1 ELSE 0 END) AS es_pasto_p218ab,
    SUM(CASE WHEN P208 IS NULL AND P212 IS NULL THEN 1 ELSE 0 END) AS sin_p208_ni_p212
  FROM v_raw
  WHERE ANIO_INT >= 2015
    AND ROUND(num(RESFIN)) = 1
    AND ROUND(num(P204_TIPO)) IN (1,2,3)
    AND (num(P219_EQUIV_KG) IS NULL OR num(P219_EQUIV_KG) <= 0 OR num(P219_EQUIV_KG) >= 9999999)
  GROUP BY 1, 2, 3, 4
  ORDER BY 1, 5 DESC;
"))
fwrite(c13_p219_inv, "diagnosticos/salidas/t3_check13_caracterizacion_p219_invalido.csv")

# Top cultivos en las ~429k filas eliminadas por P219 invalido
c13_p219_cult <- as.data.table(dbGetQuery(con, "
  SELECT
    P204_COD,
    UPPER(TRIM(P204_NOM)) AS P204_NOM,
    ROUND(num(P204_TIPO)) AS P204_TIPO,
    COUNT(*) AS n,
    SUM(CASE WHEN P219_CANT_1 IS NOT NULL THEN 1 ELSE 0 END) AS con_cant1,
    SUM(CASE WHEN P218A IS NOT NULL THEN 1 ELSE 0 END) AS con_p218a_pasto
  FROM v_raw
  WHERE ANIO_INT >= 2015
    AND ROUND(num(RESFIN)) = 1
    AND ROUND(num(P204_TIPO)) IN (1,2,3)
    AND (num(P219_EQUIV_KG) IS NULL OR num(P219_EQUIV_KG) <= 0 OR num(P219_EQUIV_KG) >= 9999999)
  GROUP BY 1, 2, 3
  ORDER BY 4 DESC
  LIMIT 40;
"))
fwrite(c13_p219_cult, "diagnosticos/salidas/t3_check13_top_cultivos_p219_invalido.csv")

# ==============================================================================
# CHECK 14: Unidad de analisis (cultivos por UA por anio; productores unicos)
# ==============================================================================
cat("Ejecutando Check 14: Unidad de analisis...\n")
c14_mod <- as.data.table(dbGetQuery(con, "
  WITH ua_c AS (
    SELECT ANIO AS anio, LLAVE_UA, COUNT(*) AS n_cult
    FROM v_mod
    GROUP BY 1, 2
  )
  SELECT
    anio,
    COUNT(*) AS productores_unicos_modelo,
    SUM(n_cult) AS total_filas_cultivo_modelo,
    ROUND(AVG(n_cult), 3) AS media_cultivos_ua,
    ROUND(MEDIAN(n_cult), 2) AS mediana_cultivos_ua,
    ROUND(QUANTILE_CONT(n_cult, 0.75), 2) AS p75_cultivos_ua,
    ROUND(QUANTILE_CONT(n_cult, 0.95), 2) AS p95_cultivos_ua,
    MAX(n_cult) AS max_cultivos_ua,
    SUM(CASE WHEN n_cult = 1 THEN 1 ELSE 0 END) AS uas_1_cultivo,
    SUM(CASE WHEN n_cult >= 5 THEN 1 ELSE 0 END) AS uas_5_mas_cultivos
  FROM ua_c
  GROUP BY 1 ORDER BY 1;
"))
c14_raw <- as.data.table(dbGetQuery(con, "
  SELECT
    ANIO_INT AS anio,
    COUNT(DISTINCT UA_KEY) AS uas_unicas_raw_total,
    COUNT(DISTINCT CASE WHEN ROUND(num(RESFIN)) = 1 THEN UA_KEY END) AS uas_unicas_raw_resfin1,
    COUNT(DISTINCT CASE WHEN ROUND(num(RESFIN)) = 1 AND ROUND(num(P204_TIPO)) IN (1,2,3) THEN UA_KEY END) AS uas_unicas_con_cosecha
  FROM v_raw
  GROUP BY 1 ORDER BY 1;
"))
c14_all <- merge(c14_raw, c14_mod, by = "anio", all = TRUE)
fwrite(c14_all, "diagnosticos/salidas/t3_check14_unidad_analisis.csv")

# ==============================================================================
# CHECK 16: Edad P1104_A (conteos en <14, 14, 15-97, 98-105, >105)
# ==============================================================================
cat("Ejecutando Check 16: Edad P1104_A...\n")
c16_raw <- as.data.table(dbGetQuery(con, "
  SELECT
    ANIO_INT AS anio,
    CASE WHEN ROUND(num(P1102)) = 1 THEN 'Titular (P1102=1)' ELSE 'Otro/NA P1102' END AS grupo_p1102,
    COUNT(P1104_A) AS n_con_edad,
    SUM(CASE WHEN num(P1104_A) < 14 THEN 1 ELSE 0 END) AS lt_14,
    SUM(CASE WHEN ROUND(num(P1104_A)) = 14 THEN 1 ELSE 0 END) AS eq_14,
    SUM(CASE WHEN ROUND(num(P1104_A)) BETWEEN 15 AND 97 THEN 1 ELSE 0 END) AS rng_15_97,
    SUM(CASE WHEN ROUND(num(P1104_A)) BETWEEN 98 AND 105 THEN 1 ELSE 0 END) AS rng_98_105,
    SUM(CASE WHEN ROUND(num(P1104_A)) > 105 THEN 1 ELSE 0 END) AS gt_105,
    MIN(num(P1104_A)) AS min_edad,
    MAX(num(P1104_A)) AS max_edad
  FROM v_raw
  WHERE P1104_A IS NOT NULL
  GROUP BY 1, 2
  ORDER BY 1, 2;
"))
fwrite(c16_raw, "diagnosticos/salidas/t3_check16_edad_p1104a_raw.csv")

c16_mod <- as.data.table(dbGetQuery(con, "
  SELECT
    ANIO AS anio,
    COUNT(*) AS n_filas_modelo,
    SUM(CASE WHEN P1104_A IS NULL THEN 1 ELSE 0 END) AS edad_na,
    SUM(CASE WHEN P1104_A = 14 THEN 1 ELSE 0 END) AS eq_14,
    SUM(CASE WHEN P1104_A BETWEEN 15 AND 97 THEN 1 ELSE 0 END) AS rng_15_97,
    SUM(CASE WHEN P1104_A BETWEEN 98 AND 105 THEN 1 ELSE 0 END) AS rng_98_105,
    MIN(P1104_A) AS min_edad,
    MAX(P1104_A) AS max_edad
  FROM v_mod
  GROUP BY 1 ORDER BY 1;
"))
fwrite(c16_mod, "diagnosticos/salidas/t3_check16_edad_p1104a_modelo.csv")

cat(sprintf("TAREA 3 OK: Todos los chequeos ejecutados en %.1f s.\n",
            as.numeric(difftime(Sys.time(), t0, units = "secs"))))
