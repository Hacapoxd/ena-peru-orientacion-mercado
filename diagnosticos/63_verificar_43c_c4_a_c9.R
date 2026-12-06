# Paso 4.3-C — Verificaciones C4-C9 y resumen de tablas DuckDB (SOLO LECTURA)
# Lee directamente las tablas ya materializadas en data/processed/ena_v2.duckdb

source("diagnosticos/48_diag_43a_utils.R")

raiz <- obtener_raiz_proyecto()
dir_sal <- file.path(raiz, "diagnosticos", "salidas")
guardar_43c <- function(df, nombre) {
  ruta <- file.path(dir_sal, sprintf("43c_%s.csv", nombre))
  utils::write.csv(df, ruta, row.names = FALSE, na = "")
  cat(sprintf("[OK] %s (%d filas x %d cols)\n", basename(ruta), nrow(df), ncol(df)))
  invisible(ruta)
}

con <- abrir_ena_raw(memory_limit = "3GB", threads = 4L)
on.exit(cerrar_ena_raw(con), add = TRUE)

cat("=== C4: % QUE VENDE NO PONDERADO SOLO 2015-2023 (NUNCA 2024-2025) ===\n")
c4_df <- DBI::dbGetQuery(
  con,
  "SELECT ANIO,
     COUNT(*) AS n_f4_f5,
     SUM(ORIENTACION_MERCADO) AS n_vende,
     ROUND(100.0 * AVG(CAST(ORIENTACION_MERCADO AS DOUBLE)), 4) AS pct_vende_4d,
     ROUND(100.0 * AVG(CAST(ORIENTACION_MERCADO AS DOUBLE)), 2) AS pct_vende_2d
   FROM cultivo_armonizado
   WHERE ANIO <= 2023 AND ORIENTACION_MERCADO IS NOT NULL
   GROUP BY ANIO ORDER BY ANIO"
)
c4_df$referencia <- c(43.89, 42.46, 41.22, 41.34, 40.70, 41.31, 48.35, 45.17)
c4_df$diff_pp <- round(c4_df$pct_vende_2d - c4_df$referencia, 4)
print(c4_df, row.names = FALSE)
c4_16 <- DBI::dbGetQuery(
  con,
  "SELECT COUNT(*) AS n_solo_cant2_2016
   FROM ena_raw
   WHERE CAST(ANIO AS INTEGER) = 2016
     AND TRY_CAST(ROUND(TRY_CAST(RESFIN AS DOUBLE)) AS BIGINT) = 1
     AND TRY_CAST(ROUND(TRY_CAST(CODIGO AS DOUBLE)) AS BIGINT) = 1
     AND TRY_CAST(ROUND(TRY_CAST(P204_TIPO AS DOUBLE)) AS BIGINT) IN (1, 2, 3)
     AND P208 IS NOT NULL AND P212 IS NOT NULL
     AND COALESCE(TRY_CAST(P220_1_CANT_1 AS DOUBLE), 0.0) <= 0.0
     AND COALESCE(TRY_CAST(P220_1_VAL AS DOUBLE), 0.0) <= 0.0
     AND COALESCE(TRY_CAST(P220_1_CANT_2 AS DOUBLE), 0.0) > 0.0"
)
cat(sprintf("2016 filas venta SOLO por P220_1_CANT_2 > 0: %d\n", as.integer(c4_16$n_solo_cant2_2016)))
# Tambien verificar % vende 2016 sin esas 2 filas (para explicar exactamente la diferencia)
pct16_sin <- round(100 * (c4_df$n_vende[c4_df$ANIO == 2016] - as.integer(c4_16$n_solo_cant2_2016)) /
                     c4_df$n_f4_f5[c4_df$ANIO == 2016], 4)
cat(sprintf("2016 pct_vende con CANT_2=%.4f%% | sin esas 2 filas=%.4f%%\n",
            c4_df$pct_vende_4d[c4_df$ANIO == 2016], pct16_sin))
guardar_43c(c4_df, "c4_pct_vende_2015_2023")

cat("\n=== C5: P212, P213 Y P214 EN F4+F5 ===\n")
c5_df <- DBI::dbGetQuery(
  con,
  "SELECT
     SUM(CASE WHEN P212 = 1 THEN 1 ELSE 0 END) AS p212_eq_1,
     SUM(CASE WHEN P212 BETWEEN 2 AND 7 THEN 1 ELSE 0 END) AS p212_2_a_7,
     SUM(CASE WHEN P213 IS NULL THEN 1 ELSE 0 END) AS p213_na,
     SUM(CASE WHEN P214 IS NULL THEN 1 ELSE 0 END) AS p214_na,
     SUM(CASE WHEN P214 = 0 THEN 1 ELSE 0 END) AS p214_eq_0,
     SUM(CASE WHEN P214 = 1 THEN 1 ELSE 0 END) AS p214_eq_1,
     SUM(CASE WHEN P214 = 2 THEN 1 ELSE 0 END) AS p214_eq_2
   FROM cultivo_armonizado WHERE ORIENTACION_MERCADO IS NOT NULL"
)
print(c5_df, row.names = FALSE)
guardar_43c(c5_df, "c5_p212_p213_p214")
# Contrastar tambien contra suma directa del CSV 4.3-A (v10_43a_p2_p204tipo_x_p214_cultivos.csv)
csv_43a <- utils::read.csv(file.path(dir_sal, "v10_43a_p2_p204tipo_x_p214_cultivos.csv"))
cat(sprintf(
  "Suma exacta en v10_43a_p2_p204tipo_x_p214_cultivos.csv: P204_TIPO in (2,3)=%d | TIPO=1&P214=1:%d | TIPO=1&P214=2:%d\n",
  sum(csv_43a$n_filas[csv_43a$p204_tipo %in% c(2, 3)]),
  sum(csv_43a$n_filas[csv_43a$p204_tipo == 1 & csv_43a$p214_raw == "1"]),
  sum(csv_43a$n_filas[csv_43a$p204_tipo == 1 & csv_43a$p214_raw == "2"])
))
stopifnot(
  identical(as.integer(c5_df$p212_eq_1), 637473L),
  identical(as.integer(c5_df$p212_2_a_7), 591522L),
  identical(as.integer(c5_df$p213_na), 0L),
  identical(as.integer(c5_df$p214_na), 0L),
  identical(as.integer(c5_df$p214_eq_0), 599359L),
  identical(as.integer(c5_df$p214_eq_1), 56547L),
  identical(as.integer(c5_df$p214_eq_2), 573089L)
)

cat("\n=== C6: INSUMOS CAP200E (SIN PAREJA, NA Y LLAVES DUPLICADAS POR ANIO) ===\n")
c6_df <- DBI::dbGetQuery(
  con,
  "WITH dup_e AS (
     SELECT ANIO,
       SUM(CASE WHEN n_filas_cap200e_llave > 1 THEN 1 ELSE 0 END) AS llaves_dup_resueltas,
       SUM(CASE WHEN n_filas_cap200e_llave > 1 THEN n_filas_cap200e_llave - 1 ELSE 0 END) AS filas_dup_extra
     FROM insumos_cap200e_armonizado GROUP BY ANIO
   )
   SELECT c.ANIO, COUNT(*) AS n_filas,
     SUM(CASE WHEN c.P236 IS NULL AND c.P238 IS NULL AND c.P240 IS NULL THEN 1 ELSE 0 END) AS sin_pareja,
     SUM(CASE WHEN c.P236 IS NULL THEN 1 ELSE 0 END) AS na_p236,
     SUM(CASE WHEN c.P238 IS NULL THEN 1 ELSE 0 END) AS na_p238,
     SUM(CASE WHEN c.P240 IS NULL THEN 1 ELSE 0 END) AS na_p240,
     ROUND(100.0 * SUM(CASE WHEN c.P236 IS NULL THEN 1 ELSE 0 END) / COUNT(*), 6) AS pct_na_p236,
     COALESCE(d.llaves_dup_resueltas, 0) AS llaves_dup_resueltas,
     COALESCE(d.filas_dup_extra, 0) AS filas_dup_extra
   FROM cultivo_armonizado c
   LEFT JOIN dup_e d ON c.ANIO = d.ANIO
   GROUP BY c.ANIO, d.llaves_dup_resueltas, d.filas_dup_extra
   ORDER BY c.ANIO"
)
print(c6_df, row.names = FALSE)
guardar_43c(c6_df, "c6_insumos_por_anio")
stopifnot(all(c6_df$pct_na_p236 <= 0.01))

cat("\n=== C7: TITULAR Y P101 (NA POR ANIO Y EDAD 98-100) ===\n")
c7_df <- DBI::dbGetQuery(
  con,
  "SELECT c.ANIO, COUNT(*) AS n_filas,
     SUM(CASE WHEN c.P1103 IS NULL THEN 1 ELSE 0 END) AS na_p1103,
     SUM(CASE WHEN c.P1104_A IS NULL THEN 1 ELSE 0 END) AS na_p1104_a,
     SUM(CASE WHEN c.P1105 IS NULL THEN 1 ELSE 0 END) AS na_p1105,
     SUM(CASE WHEN c.P1106 IS NULL THEN 1 ELSE 0 END) AS na_p1106,
     ROUND(100.0 * SUM(CASE WHEN c.P1106 IS NULL THEN 1 ELSE 0 END) / COUNT(*), 4) AS pct_na_p1106,
     SUM(CASE WHEN c.P101 IS NULL THEN 1 ELSE 0 END) AS na_p101,
     ROUND(100.0 * SUM(CASE WHEN c.P101 IS NULL THEN 1 ELSE 0 END) / COUNT(*), 4) AS pct_na_p101,
     SUM(CASE WHEN u.P101 IS NOT NULL AND c.P101 IS NULL THEN 1 ELSE 0 END) AS p101_anulado_gt_edad,
     SUM(CASE WHEN c.P1104_A BETWEEN 98 AND 100 THEN 1 ELSE 0 END) AS filas_edad_98_100
   FROM cultivo_armonizado c
   INNER JOIN ua_armonizado u
     ON c.ANIO = u.ANIO AND c.CCDD = u.CCDD AND c.CCPP = u.CCPP AND c.CCDI = u.CCDI
     AND c.UPM = u.UPM AND c.ID_UA = u.ID_UA AND c.UA = u.UA
   GROUP BY c.ANIO ORDER BY c.ANIO"
)
print(c7_df, row.names = FALSE)
cat(sprintf("TOTAL filas edad 98-100: %d | TOTAL P101 anulado por >P1104_A: %d\n",
            as.integer(sum(c7_df$filas_edad_98_100)), as.integer(sum(c7_df$p101_anulado_gt_edad))))
guardar_43c(c7_df, "c7_titular_y_p101_por_anio")

cat("\n=== C8: PESO VS MIN GLOBAL SOBRE TODOS LOS MODULOS ===\n")
c8_df <- DBI::dbGetQuery(
  con,
  "WITH min_mod AS (
     SELECT CAST(ANIO AS INTEGER) AS ANIO, CCDD, CCPP, CCDI,
       CASE WHEN CAST(ANIO AS INTEGER) <= 2022 THEN CONGLOMERADO ELSE NSEGM END AS UPM,
       CASE WHEN CAST(ANIO AS INTEGER) <= 2022 THEN NSELUA ELSE ID_PROD END AS ID_UA,
       CASE WHEN NULLIF(TRIM(UA), '') IS NULL THEN NULL
            WHEN LTRIM(TRIM(UA), '0') = '' THEN '0'
            ELSE LTRIM(TRIM(UA), '0') END AS UA,
       MIN(TRY_CAST(CASE WHEN CAST(ANIO AS INTEGER) <= 2022 THEN FACTOR ELSE FACTOR_PRODUCTOR END AS DOUBLE)) AS min_peso
     FROM ena_raw
     WHERE CAST(ANIO AS INTEGER) IN (2015,2016,2017,2018,2019,2021,2022,2023,2024,2025)
       AND TRY_CAST(ROUND(TRY_CAST(RESFIN AS DOUBLE)) AS BIGINT) = 1
       AND TRY_CAST(ROUND(TRY_CAST(CODIGO AS DOUBLE)) AS BIGINT) = 1
     GROUP BY 1,2,3,4,5,6,7
   )
   SELECT c.ANIO,
     COUNT(*) AS n_filas,
     SUM(CASE WHEN ABS(c.PESO - m.min_peso) > 1e-9 THEN 1 ELSE 0 END) AS filas_dif_min,
     COUNT(DISTINCT CASE WHEN ABS(c.PESO - m.min_peso) > 1e-9
       THEN CONCAT_WS('|', c.CCDD, c.CCPP, c.CCDI, c.UPM, c.ID_UA, c.UA) END) AS uas_dif_min
   FROM cultivo_armonizado c
   INNER JOIN min_mod m
     ON c.ANIO = m.ANIO AND c.CCDD = m.CCDD AND c.CCPP = m.CCPP AND c.CCDI = m.CCDI
     AND c.UPM = m.UPM AND c.ID_UA = m.ID_UA AND c.UA = m.UA
   GROUP BY c.ANIO ORDER BY c.ANIO"
)
print(c8_df, row.names = FALSE)
guardar_43c(c8_df, "c8_peso_vs_min_modulos")

cat("\n=== C9: PRODUCCION_KG POR ANIO Y P219_EQUIV_KG > 1000 ===\n")
c9_df <- DBI::dbGetQuery(
  con,
  "SELECT ANIO,
     COUNT(*) AS n_filas,
     SUM(CASE WHEN PRODUCCION_KG IS NULL THEN 1 ELSE 0 END) AS n_na,
     SUM(CASE WHEN PRODUCCION_KG = 0 THEN 1 ELSE 0 END) AS n_ceros,
     SUM(CASE WHEN PRODUCCION_KG < 0 THEN 1 ELSE 0 END) AS n_negativos
   FROM cultivo_armonizado GROUP BY ANIO ORDER BY ANIO"
)
p219_aud <- utils::read.csv(file.path(raiz, "results", "11_armonizar", "auditoria_p219_por_anio.csv"))
c9_full <- merge(c9_df, p219_aud, by = c("ANIO", "n_filas"), sort = TRUE)
print(c9_full, row.names = FALSE)
cat(sprintf("TOTAL P219_EQUIV_KG > 1000: %d | TOTAL PRODUCCION_KG NA: %d | ceros: %d\n",
            as.integer(sum(c9_full$eq_gt1000)), as.integer(sum(c9_full$n_na)),
            as.integer(sum(c9_full$n_ceros))))
guardar_43c(c9_full, "c9_produccion_kg_por_anio")

cat("\n=== TABLAS MATERIALIZADAS EN ena_v2.duckdb ===\n")
tbs <- DBI::dbListTables(con)
res_tbs <- do.call(rbind, lapply(sort(tbs), function(tb) {
  tibble::tibble(
    tabla = tb,
    n_filas = as.integer(DBI::dbGetQuery(con, sprintf("SELECT COUNT(*) AS n FROM %s", tb))$n),
    n_columnas = length(DBI::dbListFields(con, tb))
  )
}))
print(res_tbs, row.names = FALSE)
guardar_43c(res_tbs, "tablas_duckdb_resumen")
