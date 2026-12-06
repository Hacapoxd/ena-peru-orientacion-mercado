# Paso 4.5-DIAG — D1 (P217_SUP_ha) y D2 (P104_SUP_ha), SOLO ANIO <= 2023
# SOLO LECTURA; nunca lee ORIENTACION_MERCADO; asercion max(ANIO) <= 2023 en toda salida.
source("R/utils_io.R")

assert_antifuga <- function(df, nombre = "") {
  stopifnot(!("ORIENTACION_MERCADO" %in% names(df)))
  if ("ANIO" %in% names(df) && nrow(df) > 0L) {
    mx <- max(as.integer(df$ANIO), na.rm = TRUE)
    stopifnot(mx <= 2023L)
  }
  invisible(TRUE)
}

cfg <- leer_config()
ruta_pq <- ruta_proyecto(cfg$rutas$dataset_modelo_parquet)
ruta_arm <- ruta_proyecto(cfg$rutas$duckdb_armonizado)
dir_out <- ruta_proyecto("diagnosticos/salidas")
asegurar_directorio(dir_out)

con <- interno_duckdb_memoria(cfg)
on.exit(cerrar_duckdb(con), add = TRUE)
DBI::dbExecute(con, sprintf("ATTACH '%s' AS arm (READ_ONLY)", interno_escapar_sql(ruta_arm)))

# Vista anti-fuga 'd': SOLO ANIO <= 2023 y sin ORIENTACION_MERCADO
DBI::dbExecute(con, sprintf(
  paste(
    "CREATE TEMP VIEW d AS",
    "SELECT p.* EXCLUDE (ORIENTACION_MERCADO), u.C09",
    "FROM read_parquet('%s') p",
    "INNER JOIN arm.ua_armonizado u",
    "  ON p.ANIO = u.ANIO AND p.CCDD = u.CCDD AND p.CCPP = u.CCPP AND p.CCDI = u.CCDI",
    "  AND p.UPM = u.UPM AND p.ID_UA = u.ID_UA AND p.UA = u.UA",
    "WHERE p.ANIO <= 2023"
  ),
  interno_escapar_sql(ruta_pq)
))

chk <- DBI::dbGetQuery(con, "SELECT COUNT(*) AS n, MIN(ANIO) AS mn, MAX(ANIO) AS mx FROM d")
stopifnot(as.integer(chk$n) == 908182L, as.integer(chk$mx) <= 2023L)
cat(sprintf("[OK] Vista d (ANIO<=2023 + C09): n=%d, anios=%d..%d\n", chk$n, chk$mn, chk$mx))

# --- D1a: P217_SUP_ha por anio -----------------------------------------------
cat("\n=== D1a: P217_SUP_ha por anio (ANIO <= 2023) ===\n")
d1a <- DBI::dbGetQuery(con, paste(
  "SELECT ANIO, COUNT(*) AS n_total, COUNT(P217_SUP_ha) AS n_no_na,",
  "  SUM(CASE WHEN P217_SUP_ha > 50 THEN 1 ELSE 0 END) AS n_gt50,",
  "  SUM(CASE WHEN P217_SUP_ha > 10 THEN 1 ELSE 0 END) AS n_gt10,",
  "  ROUND(QUANTILE_CONT(P217_SUP_ha, 0.50), 4) AS p50,",
  "  ROUND(QUANTILE_CONT(P217_SUP_ha, 0.99), 4) AS p99,",
  "  ROUND(MAX(P217_SUP_ha), 4) AS max_p217",
  "FROM d GROUP BY ANIO ORDER BY ANIO"
))
assert_antifuga(d1a, "d1a")
print(d1a, row.names = FALSE)
utils::write.csv(d1a, file.path(dir_out, "45_d1a_p217_por_anio.csv"), row.names = FALSE)

# --- D1b: Top 30 filas por P217_SUP_ha ---------------------------------------
cat("\n=== D1b: Top 30 filas por P217_SUP_ha ===\n")
d1b <- DBI::dbGetQuery(con, paste(
  "SELECT ANIO, ID_FILA_CULTIVO, P204_COD, P204_NOM,",
  "  ROUND(P217_SUP_ha, 4) AS P217_SUP_ha,",
  "  ROUND(P104_SUP_ha, 4) AS P104_SUP_ha,",
  "  ROUND(C09, 4) AS C09,",
  "  (C09 IS NULL) AS c09_nulo,",
  "  ROUND(PESO, 4) AS PESO",
  "FROM d WHERE P217_SUP_ha IS NOT NULL",
  "ORDER BY P217_SUP_ha DESC, ID_FILA_CULTIVO ASC LIMIT 30"
))
assert_antifuga(d1b, "d1b")
print(d1b, row.names = FALSE)
utils::write.csv(d1b, file.path(dir_out, "45_d1b_p217_top30.csv"), row.names = FALSE)

# --- D1c: Filas con P217 > 50 segun C09 nulo vs C09 <= 50 no nulo ------------
cat("\n=== D1c: Filas con P217 > 50 segun estado de C09 ===\n")
d1c <- DBI::dbGetQuery(con, paste(
  "SELECT ANIO,",
  "  COUNT(*) AS n_p217_gt50,",
  "  SUM(CASE WHEN C09 IS NULL THEN 1 ELSE 0 END) AS en_ua_c09_nulo,",
  "  SUM(CASE WHEN C09 IS NOT NULL AND C09 <= 50.0 THEN 1 ELSE 0 END) AS en_ua_c09_le50_nonulo,",
  "  SUM(CASE WHEN C09 > 50.0 THEN 1 ELSE 0 END) AS en_ua_c09_gt50",
  "FROM d WHERE P217_SUP_ha > 50",
  "GROUP BY ANIO ORDER BY ANIO"
))
assert_antifuga(d1c, "d1c")
print(d1c, row.names = FALSE)
cat(sprintf("TOTAL P217>50: n=%d | C09 nulo=%d | C09<=50 no nulo=%d | C09>50=%d\n",
            sum(d1c$n_p217_gt50), sum(d1c$en_ua_c09_nulo),
            sum(d1c$en_ua_c09_le50_nonulo), sum(d1c$en_ua_c09_gt50)))
utils::write.csv(d1c, file.path(dir_out, "45_d1c_p217_gt50_por_c09.csv"), row.names = FALSE)

# --- D1d: P217 > C09 y P217 > 10*P104 por anio + listado 2022 ----------------
cat("\n=== D1d: P217 > C09 (C09 no nulo) y P217 > 10*P104 por anio ===\n")
d1d <- DBI::dbGetQuery(con, paste(
  "SELECT ANIO,",
  "  SUM(CASE WHEN C09 IS NOT NULL AND P217_SUP_ha > C09 THEN 1 ELSE 0 END) AS n_p217_gt_c09,",
  "  SUM(CASE WHEN P217_SUP_ha > 10.0 * P104_SUP_ha THEN 1 ELSE 0 END) AS n_p217_gt_10p104",
  "FROM d GROUP BY ANIO ORDER BY ANIO"
))
assert_antifuga(d1d, "d1d")
print(d1d, row.names = FALSE)
utils::write.csv(d1d, file.path(dir_out, "45_d1d_p217_incoherencias_anio.csv"), row.names = FALSE)

cat("\n=== D1d (detalle 2022): filas con P217 > 10 * P104_SUP_ha ===\n")
d1d_22 <- DBI::dbGetQuery(con, paste(
  "SELECT ANIO, ID_FILA_CULTIVO, CCDD, UPM, ID_UA, UA, P204_COD, P204_NOM,",
  "  P217_SUP_ha, P104_SUP_ha, C09, ROUND(P217_SUP_ha / NULLIF(P104_SUP_ha, 0), 2) AS razon_p217_p104,",
  "  PRODUCCION_KG, PESO",
  "FROM d WHERE ANIO = 2022 AND P217_SUP_ha > 10.0 * P104_SUP_ha",
  "ORDER BY P217_SUP_ha DESC"
))
assert_antifuga(d1d_22, "d1d_22")
print(d1d_22, row.names = FALSE)
utils::write.csv(d1d_22, file.path(dir_out, "45_d1d_2022_p217_gt10p104.csv"), row.names = FALSE)

# --- D2a: P104_SUP_ha por anio (nivel fila-cultivo y nivel UA) ---------------
cat("\n=== D2a: P104_SUP_ha por anio (nivel fila-cultivo en d y nivel UA unica) ===\n")
d2a <- DBI::dbGetQuery(con, paste(
  "WITH uas AS (",
  "  SELECT DISTINCT ANIO, CCDD, CCPP, CCDI, UPM, ID_UA, UA, P104_SUP_ha, C09 FROM d",
  "), f AS (",
  "  SELECT ANIO, COUNT(*) AS n_filas,",
  "    ROUND(QUANTILE_CONT(P104_SUP_ha, 0.50), 4) AS p50_fila,",
  "    ROUND(QUANTILE_CONT(P104_SUP_ha, 0.99), 4) AS p99_fila,",
  "    ROUND(MAX(P104_SUP_ha), 4) AS max_p104,",
  "    SUM(CASE WHEN P104_SUP_ha > 50 THEN 1 ELSE 0 END) AS filas_gt50,",
  "    SUM(CASE WHEN P104_SUP_ha > 500 THEN 1 ELSE 0 END) AS filas_gt500",
  "  FROM d GROUP BY ANIO",
  "), u AS (",
  "  SELECT ANIO, COUNT(*) AS n_uas,",
  "    ROUND(QUANTILE_CONT(P104_SUP_ha, 0.50), 4) AS p50_ua,",
  "    ROUND(QUANTILE_CONT(P104_SUP_ha, 0.99), 4) AS p99_ua,",
  "    SUM(CASE WHEN P104_SUP_ha > 50 THEN 1 ELSE 0 END) AS uas_gt50,",
  "    SUM(CASE WHEN P104_SUP_ha > 500 THEN 1 ELSE 0 END) AS uas_gt500",
  "  FROM uas GROUP BY ANIO",
  ") SELECT f.ANIO, f.n_filas, f.p50_fila, f.p99_fila, f.max_p104, f.filas_gt50, f.filas_gt500,",
  "  u.n_uas, u.p50_ua, u.p99_ua, u.uas_gt50, u.uas_gt500",
  "FROM f INNER JOIN u ON f.ANIO = u.ANIO ORDER BY f.ANIO"
))
assert_antifuga(d2a, "d2a")
print(d2a, row.names = FALSE)
utils::write.csv(d2a, file.path(dir_out, "45_d2a_p104_por_anio.csv"), row.names = FALSE)

# --- D2b: Top 20 filas y Top 20 UAs por P104_SUP_ha --------------------------
cat("\n=== D2b: Top 20 filas por P104_SUP_ha ===\n")
d2b_f <- DBI::dbGetQuery(con, paste(
  "SELECT ANIO, ID_FILA_CULTIVO, CCDD, UPM, ID_UA, UA, P204_NOM,",
  "  ROUND(P104_SUP_ha, 4) AS P104_SUP_ha, ROUND(C09, 4) AS C09,",
  "  CASE WHEN C09 > 0 THEN ROUND(P104_SUP_ha / C09, 2) END AS razon_p104_c09",
  "FROM d ORDER BY P104_SUP_ha DESC, ID_FILA_CULTIVO ASC LIMIT 20"
))
assert_antifuga(d2b_f, "d2b_f")
print(d2b_f, row.names = FALSE)
utils::write.csv(d2b_f, file.path(dir_out, "45_d2b_p104_top20_filas.csv"), row.names = FALSE)

cat("\n=== D2b (complemento): Top 20 UAs unicas por P104_SUP_ha ===\n")
d2b_u <- DBI::dbGetQuery(con, paste(
  "SELECT ANIO, CCDD, CCPP, CCDI, UPM, ID_UA, UA,",
  "  COUNT(*) AS n_cultivos_ua,",
  "  ROUND(MAX(P104_SUP_ha), 4) AS P104_SUP_ha, ROUND(MAX(C09), 4) AS C09,",
  "  CASE WHEN MAX(C09) > 0 THEN ROUND(MAX(P104_SUP_ha) / MAX(C09), 2) END AS razon_p104_c09",
  "FROM d GROUP BY ANIO, CCDD, CCPP, CCDI, UPM, ID_UA, UA",
  "ORDER BY P104_SUP_ha DESC, ANIO ASC LIMIT 20"
))
assert_antifuga(d2b_u, "d2b_u")
print(d2b_u, row.names = FALSE)
utils::write.csv(d2b_u, file.path(dir_out, "45_d2b_p104_top20_uas.csv"), row.names = FALSE)

# --- D2c: Filas y UAs con P104 < C09 por anio --------------------------------
cat("\n=== D2c: Filas y UAs con P104_SUP_ha < C09 por anio ===\n")
d2c <- DBI::dbGetQuery(con, paste(
  "SELECT ANIO,",
  "  SUM(CASE WHEN C09 IS NOT NULL AND P104_SUP_ha < C09 THEN 1 ELSE 0 END) AS filas_p104_lt_c09,",
  "  COUNT(DISTINCT CASE WHEN C09 IS NOT NULL AND P104_SUP_ha < C09",
  "    THEN CONCAT_WS('|', CCDD, CCPP, CCDI, UPM, ID_UA, UA) END) AS uas_p104_lt_c09,",
  "  ROUND(MAX(CASE WHEN C09 IS NOT NULL AND P104_SUP_ha < C09 THEN C09 - P104_SUP_ha END), 4) AS max_diff_c09_p104",
  "FROM d GROUP BY ANIO ORDER BY ANIO"
))
assert_antifuga(d2c, "d2c")
print(d2c, row.names = FALSE)
utils::write.csv(d2c, file.path(dir_out, "45_d2c_p104_lt_c09_anio.csv"), row.names = FALSE)
cat("\n[OK] D1 y D2 completados.\n")
