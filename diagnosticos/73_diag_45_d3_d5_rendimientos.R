# Paso 4.5-DIAG — D3, D4 y D5 (PRODUCCION_KG y rendimientos kg/ha), SOLO ANIO <= 2023
# SOLO LECTURA; nunca lee ORIENTACION_MERCADO; asercion max(ANIO) <= 2023 en toda salida.
source("R/utils_io.R")

assert_antifuga <- function(df) {
  stopifnot(!("ORIENTACION_MERCADO" %in% names(df)))
  if ("ANIO" %in% names(df) && nrow(df) > 0L) {
    stopifnot(max(as.integer(df$ANIO), na.rm = TRUE) <= 2023L)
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

# Vista anti-fuga 'd': SOLO ANIO <= 2023, excluyendo ORIENTACION_MERCADO, + P219_UM y C09
DBI::dbExecute(con, sprintf(
  paste(
    "CREATE TEMP VIEW d AS",
    "SELECT p.* EXCLUDE (ORIENTACION_MERCADO), c.C09, c.P219_UM,",
    "  CASE WHEN p.P217_SUP_ha > 0 AND p.PRODUCCION_KG IS NOT NULL",
    "    THEN p.PRODUCCION_KG / p.P217_SUP_ha END AS rend_kg_ha",
    "FROM read_parquet('%s') p",
    "INNER JOIN arm.cultivo_armonizado c ON p.ID_FILA_CULTIVO = c.ID_FILA_CULTIVO",
    "WHERE p.ANIO <= 2023"
  ),
  interno_escapar_sql(ruta_pq)
))

chk <- DBI::dbGetQuery(con, "SELECT COUNT(*) AS n, MIN(ANIO) AS mn, MAX(ANIO) AS mx FROM d")
stopifnot(as.integer(chk$n) == 908182L, as.integer(chk$mx) <= 2023L)
cat(sprintf("[OK] Vista d (ANIO<=2023 + P219_UM + C09): n=%d, anios=%d..%d\n",
            chk$n, chk$mn, chk$mx))

# Verificar correspondencia P204_COD -> P204_NOM
chk_nom <- DBI::dbGetQuery(con, paste(
  "SELECT COUNT(DISTINCT P204_COD) AS n_cod,",
  "  COUNT(DISTINCT CONCAT(P204_COD, '|', P204_NOM)) AS n_pares FROM d"
))
cat(sprintf("Mapeo cultivo en d: n_cod=%d, n_pares(COD,NOM)=%d\n",
            chk_nom$n_cod, chk_nom$n_pares))

# Vista de estadisticas por P204_COD (nombre canonico = mas frecuente en d)
DBI::dbExecute(con, paste(
  "CREATE TEMP VIEW v_med_cultivo AS",
  "WITH nom_moda AS (",
  "  SELECT P204_COD, P204_NOM,",
  "    ROW_NUMBER() OVER (PARTITION BY P204_COD ORDER BY COUNT(*) DESC, P204_NOM ASC) AS rn",
  "  FROM d GROUP BY P204_COD, P204_NOM",
  ")",
  "SELECT d.P204_COD, m.P204_NOM AS P204_NOM_CANON,",
  "  COUNT(*) AS n_filas_cod,",
  "  COUNT(d.rend_kg_ha) AS n_rend,",
  "  QUANTILE_CONT(d.rend_kg_ha, 0.01) AS p1,",
  "  QUANTILE_CONT(d.rend_kg_ha, 0.05) AS p5,",
  "  QUANTILE_CONT(d.rend_kg_ha, 0.50) AS p50,",
  "  QUANTILE_CONT(d.rend_kg_ha, 0.95) AS p95,",
  "  QUANTILE_CONT(d.rend_kg_ha, 0.99) AS p99,",
  "  QUANTILE_CONT(d.rend_kg_ha, 0.999) AS p999,",
  "  MAX(d.rend_kg_ha) AS max_rend",
  "FROM d INNER JOIN nom_moda m ON d.P204_COD = m.P204_COD AND m.rn = 1",
  "GROUP BY d.P204_COD, m.P204_NOM"
))

# --- D3a: Nulos de P217 y PRODUCCION_KG por anio -----------------------------
cat("\n=== D3a: P217 nula/0 y PRODUCCION_KG nula por anio ===\n")
d3a <- DBI::dbGetQuery(con, paste(
  "SELECT ANIO, COUNT(*) AS n_filas,",
  "  SUM(CASE WHEN P217_SUP_ha IS NULL THEN 1 ELSE 0 END) AS p217_na,",
  "  SUM(CASE WHEN P217_SUP_ha = 0 THEN 1 ELSE 0 END) AS p217_cero,",
  "  SUM(CASE WHEN rend_kg_ha IS NULL THEN 1 ELSE 0 END) AS rend_no_def,",
  "  SUM(CASE WHEN PRODUCCION_KG IS NULL THEN 1 ELSE 0 END) AS prod_na",
  "FROM d GROUP BY ANIO ORDER BY ANIO"
))
assert_antifuga(d3a)
print(d3a, row.names = FALSE)
utils::write.csv(d3a, file.path(dir_out, "45_d3a_na_rendimiento_anio.csv"), row.names = FALSE)

# --- D3b: Por cultivo con n >= 50 --------------------------------------------
cat("\n=== D3b: Cultivos con n_rend >= 50 (top 40 por n) ===\n")
d3b <- DBI::dbGetQuery(con, paste(
  "SELECT P204_COD, P204_NOM_CANON AS P204_NOM, n_rend AS n,",
  "  ROUND(p1, 2) AS p1, ROUND(p5, 2) AS p5, ROUND(p50, 2) AS p50,",
  "  ROUND(p95, 2) AS p95, ROUND(p99, 2) AS p99, ROUND(p999, 2) AS p999,",
  "  ROUND(max_rend, 2) AS max_rend",
  "FROM v_med_cultivo WHERE n_rend >= 50",
  "ORDER BY n_rend DESC, P204_COD ASC"
))
assert_antifuga(d3b)
cat(sprintf("Total cultivos con n >= 50: %d (filas con rend = %d)\n", nrow(d3b), sum(d3b$n)))
print(utils::head(d3b, 40L), row.names = FALSE)
utils::write.csv(d3b, file.path(dir_out, "45_d3b_rendimiento_cultivos_n50.csv"), row.names = FALSE)

# --- D3c: Cultivos con n < 50 y estadisticas por P204_TIPO -------------------
cat("\n=== D3c: Cultivos con n < 50 y respaldo por P204_TIPO ===\n")
d3c_lt50 <- DBI::dbGetQuery(con, paste(
  "SELECT COUNT(*) AS n_cultivos_lt50, SUM(n_filas_cod) AS n_filas_tot_lt50,",
  "  SUM(n_rend) AS n_filas_rend_lt50 FROM v_med_cultivo WHERE n_rend < 50"
))
print(d3c_lt50, row.names = FALSE)

d3c_tipo_all <- DBI::dbGetQuery(con, paste(
  "SELECT 'todos' AS subconjunto, P204_TIPO, COUNT(rend_kg_ha) AS n,",
  "  ROUND(QUANTILE_CONT(rend_kg_ha, 0.01), 2) AS p1,",
  "  ROUND(QUANTILE_CONT(rend_kg_ha, 0.05), 2) AS p5,",
  "  ROUND(QUANTILE_CONT(rend_kg_ha, 0.50), 2) AS p50,",
  "  ROUND(QUANTILE_CONT(rend_kg_ha, 0.95), 2) AS p95,",
  "  ROUND(QUANTILE_CONT(rend_kg_ha, 0.99), 2) AS p99,",
  "  ROUND(QUANTILE_CONT(rend_kg_ha, 0.999), 2) AS p999,",
  "  ROUND(MAX(rend_kg_ha), 2) AS max_rend",
  "FROM d GROUP BY P204_TIPO ORDER BY P204_TIPO"
))
d3c_tipo_lt50 <- DBI::dbGetQuery(con, paste(
  "SELECT 'cultivos_n_lt50' AS subconjunto, d.P204_TIPO, COUNT(d.rend_kg_ha) AS n,",
  "  ROUND(QUANTILE_CONT(d.rend_kg_ha, 0.01), 2) AS p1,",
  "  ROUND(QUANTILE_CONT(d.rend_kg_ha, 0.05), 2) AS p5,",
  "  ROUND(QUANTILE_CONT(d.rend_kg_ha, 0.50), 2) AS p50,",
  "  ROUND(QUANTILE_CONT(d.rend_kg_ha, 0.95), 2) AS p95,",
  "  ROUND(QUANTILE_CONT(d.rend_kg_ha, 0.99), 2) AS p99,",
  "  ROUND(QUANTILE_CONT(d.rend_kg_ha, 0.999), 2) AS p999,",
  "  ROUND(MAX(d.rend_kg_ha), 2) AS max_rend",
  "FROM d INNER JOIN v_med_cultivo m ON d.P204_COD = m.P204_COD",
  "WHERE m.n_rend < 50 GROUP BY d.P204_TIPO ORDER BY d.P204_TIPO"
))
d3c_tipo <- rbind(d3c_tipo_all, d3c_tipo_lt50)
assert_antifuga(d3c_tipo)
print(d3c_tipo, row.names = FALSE)
utils::write.csv(d3c_tipo, file.path(dir_out, "45_d3c_resumen_p204_tipo.csv"), row.names = FALSE)

# --- D3d: Top 50 filas por razon rend / mediana_cultivo ----------------------
cat("\n=== D3d: Top 50 filas de rendimiento extremo (rend / mediana_cultivo) ===\n")
d3d <- DBI::dbGetQuery(con, paste(
  "SELECT d.ANIO, d.ID_FILA_CULTIVO, d.P204_COD, m.P204_NOM_CANON AS P204_NOM,",
  "  m.n_rend AS n_cult, ROUND(d.P217_SUP_ha, 4) AS P217_SUP_ha,",
  "  ROUND(d.PRODUCCION_KG, 2) AS PRODUCCION_KG,",
  "  ROUND(d.rend_kg_ha, 2) AS rend_kg_ha,",
  "  ROUND(m.p50, 2) AS mediana_cult,",
  "  ROUND(d.rend_kg_ha / NULLIF(m.p50, 0), 2) AS razon,",
  "  d.P219_UM",
  "FROM d INNER JOIN v_med_cultivo m ON d.P204_COD = m.P204_COD",
  "WHERE d.rend_kg_ha IS NOT NULL AND m.p50 > 0",
  "ORDER BY razon DESC, d.ID_FILA_CULTIVO ASC LIMIT 50"
))
assert_antifuga(d3d)
print(d3d, row.names = FALSE)
utils::write.csv(d3d, file.path(dir_out, "45_d3d_top50_razon_extrema.csv"), row.names = FALSE)

# --- D3e: Fila(s) con el maximo de PRODUCCION_KG -----------------------------
cat("\n=== D3e: Fila(s) con el maximo de PRODUCCION_KG en ANIO <= 2023 ===\n")
d3e <- DBI::dbGetQuery(con, paste(
  "SELECT * FROM d WHERE PRODUCCION_KG = (SELECT MAX(PRODUCCION_KG) FROM d)"
))
assert_antifuga(d3e)
for (nm in names(d3e)) {
  cat(sprintf("  %-20s = %s\n", nm, paste(d3e[[nm]], collapse = ", ")))
}
utils::write.csv(d3e, file.path(dir_out, "45_d3e_max_produccion_kg.csv"), row.names = FALSE)

# --- D4: Conteos hipoteticos k = 20, 50, 100, 500 ----------------------------
cat("\n=== D4: Conteos hipoteticos rend > k * mediana_cultivo (NO aplicado) ===\n")
d4_cult <- DBI::dbGetQuery(con, paste(
  "WITH base AS (",
  "  SELECT d.P204_COD, m.P204_NOM_CANON AS P204_NOM, m.n_rend, m.p50,",
  "    d.PESO, d.rend_kg_ha / NULLIF(m.p50, 0) AS razon",
  "  FROM d INNER JOIN v_med_cultivo m ON d.P204_COD = m.P204_COD",
  ")",
  "SELECT P204_COD, P204_NOM, MAX(n_rend) AS n_rend, ROUND(MAX(p50), 2) AS p50,",
  "  SUM(PESO) AS peso_cult,",
  "  SUM(CASE WHEN razon > 20 THEN 1 ELSE 0 END) AS n_k20,",
  "  SUM(CASE WHEN razon > 50 THEN 1 ELSE 0 END) AS n_k50,",
  "  SUM(CASE WHEN razon > 100 THEN 1 ELSE 0 END) AS n_k100,",
  "  SUM(CASE WHEN razon > 500 THEN 1 ELSE 0 END) AS n_k500,",
  "  SUM(CASE WHEN razon > 20 THEN PESO ELSE 0 END) AS peso_k20,",
  "  SUM(CASE WHEN razon > 50 THEN PESO ELSE 0 END) AS peso_k50,",
  "  SUM(CASE WHEN razon > 100 THEN PESO ELSE 0 END) AS peso_k100,",
  "  SUM(CASE WHEN razon > 500 THEN PESO ELSE 0 END) AS peso_k500",
  "FROM base GROUP BY P204_COD, P204_NOM ORDER BY n_k20 DESC, P204_COD ASC"
))
assert_antifuga(d4_cult)
tot_filas <- as.numeric(chk$n)
tot_peso <- DBI::dbGetQuery(con, "SELECT SUM(PESO) AS s FROM d")$s[[1L]]

ks <- c(20L, 50L, 100L, 500L)
d4_glob <- do.call(rbind, lapply(ks, function(k) {
  cn <- paste0("n_k", k)
  cp <- paste0("peso_k", k)
  marc <- d4_cult[[cn]]
  quedan <- d4_cult$n_rend - marc
  data.frame(
    k = k,
    n_filas_marcadas = sum(marc),
    pct_filas_d = round(100 * sum(marc) / tot_filas, 4),
    pct_peso_d = round(100 * sum(d4_cult[[cp]]) / tot_peso, 4),
    n_cultivos_afectados = sum(marc > 0L),
    n_cultivos_total_quedan_lt50 = sum(quedan < 50L),
    n_cultivos_caen_desde_ge50_a_lt50 = sum(d4_cult$n_rend >= 50L & quedan < 50L),
    stringsAsFactors = FALSE
  )
}))
print(d4_glob, row.names = FALSE)
utils::write.csv(d4_glob, file.path(dir_out, "45_d4_hipotetico_global.csv"), row.names = FALSE)
utils::write.csv(d4_cult, file.path(dir_out, "45_d4_hipotetico_por_cultivo.csv"), row.names = FALSE)

# --- D5: Coherencia rendimiento > 1,000,000 kg/ha ----------------------------
cat("\n=== D5: Rendimiento > 1,000,000 kg/ha (cualquier cultivo) ===\n")
d5_det <- DBI::dbGetQuery(con, paste(
  "SELECT d.ANIO, d.ID_FILA_CULTIVO, d.P204_COD, m.P204_NOM_CANON AS P204_NOM,",
  "  ROUND(d.P217_SUP_ha, 4) AS P217_SUP_ha, ROUND(d.PRODUCCION_KG, 2) AS PRODUCCION_KG,",
  "  ROUND(d.rend_kg_ha, 2) AS rend_kg_ha, ROUND(m.p50, 2) AS mediana_cult,",
  "  ROUND(d.rend_kg_ha / NULLIF(m.p50, 0), 2) AS razon, d.P219_UM, ROUND(d.PESO, 4) AS PESO",
  "FROM d INNER JOIN v_med_cultivo m ON d.P204_COD = m.P204_COD",
  "WHERE d.rend_kg_ha > 1000000.0",
  "ORDER BY d.rend_kg_ha DESC, d.ID_FILA_CULTIVO ASC"
))
assert_antifuga(d5_det)
cat(sprintf("Total filas con rend > 1,000,000 kg/ha: %d\n", nrow(d5_det)))
if (nrow(d5_det) > 0L) {
  cat("Por anio:\n")
  print(table(d5_det$ANIO))
  cat("Por cultivo (top 20):\n")
  print(utils::head(sort(table(paste0(d5_det$P204_COD, " - ", d5_det$P204_NOM)), decreasing = TRUE), 20L))
  print(utils::head(d5_det, 30L), row.names = FALSE)
}
utils::write.csv(d5_det, file.path(dir_out, "45_d5_rend_gt_1m_detalle.csv"), row.names = FALSE)
cat("\n[OK] D3, D4 y D5 completados.\n")
