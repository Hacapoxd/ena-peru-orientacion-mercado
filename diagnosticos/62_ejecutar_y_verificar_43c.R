# Paso 4.3-C — Ejecucion doble de 11_armonizar + Verificaciones C1-C9
# Escribe las 5 tablas armonizadas en data/processed/ena_v2.duckdb (sin tocar ena_raw)
# y guarda salidas de auditoria en diagnosticos/salidas/43c_*.csv

source(here::here("R", "utils_io.R"))
source(here::here("R", "utils_validacion.R"))
source(here::here("R", "utils_armonizacion.R"))
source(here::here("R", "11_armonizar.R"))

raiz <- here::here()
dir_sal <- ruta_proyecto("diagnosticos", "salidas", raiz = raiz)
dir_cache <- ruta_proyecto("diagnosticos", "cache", raiz = raiz)
asegurar_directorio(dir_sal)
asegurar_directorio(dir_cache)

guardar_43c <- function(df, nombre) {
  ruta <- file.path(dir_sal, sprintf("43c_%s.csv", nombre))
  utils::write.csv(df, ruta, row.names = FALSE, na = "")
  cat(sprintf("[OK] %s (%d filas x %d cols)\n", basename(ruta), nrow(df), ncol(df)))
  invisible(ruta)
}

hash_tabla_duckdb <- function(con, fuente_sql, cols_ord) {
  cols <- DBI::dbGetQuery(con, sprintf("SELECT * FROM (%s) LIMIT 0", fuente_sql)) |> names()
  expr_row <- paste(
    vapply(cols, function(cc) {
      sprintf("COALESCE(CAST(%s AS VARCHAR), '<NULL>')", as.character(DBI::dbQuoteIdentifier(con, cc)))
    }, character(1L)),
    collapse = " || '|' || "
  )
  # Hash agregado determinista sobre las filas ordenadas en bloques por ANIO y globales
  sql <- sprintf(
    paste0(
      "WITH ord AS (",
      "  SELECT ROW_NUMBER() OVER (ORDER BY %s) AS rn, md5(%s) AS h ",
      "  FROM (%s)",
      ") ",
      "SELECT COUNT(*) AS n_filas, ",
      "  md5(STRING_AGG(h, '' ORDER BY rn)) AS hash_global ",
      "FROM ord"
    ),
    paste(cols_ord, collapse = ", "), expr_row, fuente_sql
  )
  DBI::dbGetQuery(con, sql)
}

cat("=== EJECUCION 1 DE 11_armonizar (ESCRITURA EN ena_v2.duckdb) ===\n")
res1 <- ejecutar_armonizacion_ua(escribir_db = TRUE, exportar = TRUE, validar = TRUE, raiz = raiz)
cat(sprintf("Run 1 completado en %.2f s\n", res1$segundos))
print(res1$tablas_db, row.names = FALSE)

# Snapshot de Run 1 a diagnosticos/cache/43c_run1_*.parquet + hashes Run 1
tablas_ord <- list(
  ua_armonizado = c("ANIO", "CCDD", "CCPP", "CCDI", "UPM", "ID_UA", "UA"),
  cultivos_superficie_armonizado = c("ID_FILA_CULTIVO"),
  titular_armonizado = c("ANIO", "CCDD", "CCPP", "CCDI", "UPM", "ID_UA", "UA"),
  insumos_cap200e_armonizado = c("ANIO", "CCDD", "CCPP", "CCDI", "UPM", "ID_UA", "UA", "P234_COD"),
  cultivo_armonizado = c("ID_FILA_CULTIVO")
)

con_r1 <- abrir_duckdb(read_only = TRUE, raiz = raiz)
hashes_r1 <- list()
for (tb in names(tablas_ord)) {
  ruta_pq <- file.path(dir_cache, sprintf("43c_run1_%s.parquet", tb))
  exportar_parquet_vista(con_r1, tb, ruta_pq)
  hashes_r1[[tb]] <- hash_tabla_duckdb(con_r1, paste("SELECT * FROM", tb), tablas_ord[[tb]])
}
cerrar_duckdb(con_r1)

cat("\n=== EJECUCION 2 DE 11_armonizar (REPRODUCIBILIDAD C1) ===\n")
res2 <- ejecutar_armonizacion_ua(escribir_db = TRUE, exportar = TRUE, validar = TRUE, raiz = raiz)
cat(sprintf("Run 2 completado en %.2f s\n", res2$segundos))

# Abrir en SOLO LECTURA para todas las verificaciones C1-C9
con <- abrir_duckdb(read_only = TRUE, raiz = raiz)
on.exit(cerrar_duckdb(con), add = TRUE)

cat("\n=== C1: INTEGRIDAD ena_raw Y REPRODUCIBILIDAD RUN 1 VS RUN 2 ===\n")
n_ena <- DBI::dbGetQuery(con, "SELECT COUNT(*) AS n FROM ena_raw")$n
c_ena <- length(DBI::dbListFields(con, "ena_raw"))
cat(sprintf("ena_raw intacta: %.0f filas x %d columnas\n", n_ena, c_ena))
stopifnot(identical(as.numeric(n_ena), 6091850), identical(c_ena, 79L))

# Verificar ena_raw contra respaldo ena_v2_pre43C.duckdb (conteos por anio)
ruta_bak <- ruta_proyecto("data", "processed", "ena_v2_pre43C.duckdb", raiz = raiz)
DBI::dbExecute(con, sprintf("ATTACH '%s' AS bak (READ_ONLY)", interno_escapar_sql(ruta_bak)))
diff_raw_1 <- DBI::dbGetQuery(con, paste(
  "SELECT COUNT(*) AS n FROM (",
  "  (SELECT ANIO, COUNT(*) AS c FROM ena_raw GROUP BY ANIO)",
  "  EXCEPT ALL",
  "  (SELECT ANIO, COUNT(*) AS c FROM bak.ena_raw GROUP BY ANIO)",
  ")"
))$n
cat(sprintf("ena_raw vs ena_v2_pre43C.duckdb (conteos anuales diff): %d\n", as.integer(diff_raw_1)))
DBI::dbExecute(con, "DETACH bak")

c1_rows <- lapply(names(tablas_ord), function(tb) {
  ruta_pq <- interno_escapar_sql(file.path(dir_cache, sprintf("43c_run1_%s.parquet", tb)))
  ex_12 <- DBI::dbGetQuery(con, sprintf(
    "SELECT COUNT(*) AS n FROM ((SELECT * FROM read_parquet('%s')) EXCEPT ALL (SELECT * FROM %s))",
    ruta_pq, tb
  ))$n
  ex_21 <- DBI::dbGetQuery(con, sprintf(
    "SELECT COUNT(*) AS n FROM ((SELECT * FROM %s) EXCEPT ALL (SELECT * FROM read_parquet('%s')))",
    tb, ruta_pq
  ))$n
  h2 <- hash_tabla_duckdb(con, paste("SELECT * FROM", tb), tablas_ord[[tb]])
  h1 <- hashes_r1[[tb]]
  tibble::tibble(
    tabla = tb,
    n_filas_r1 = as.integer(h1$n_filas),
    n_filas_r2 = as.integer(h2$n_filas),
    except_all_r1_r2 = as.integer(ex_12),
    except_all_r2_r1 = as.integer(ex_21),
    hash_r1 = h1$hash_global,
    hash_r2 = h2$hash_global,
    hash_identico = identical(h1$hash_global, h2$hash_global)
  )
})
c1_df <- do.call(rbind, c1_rows)
print(c1_df, row.names = FALSE)
guardar_43c(c1_df, "c1_reproducibilidad_tablas")
stopifnot(all(c1_df$except_all_r1_r2 == 0L), all(c1_df$except_all_r2_r1 == 0L), all(c1_df$hash_identico))

cat("\n=== C2 + A2: CONTRASTE TABLAS 4.3-B (SOLO ID_FILA_CULTIVO Y REDONDEO C09) ===\n")
bak_ua <- interno_escapar_sql(file.path(dir_cache, "v12_backup_ua_armonizado.parquet"))
bak_sup <- interno_escapar_sql(file.path(dir_cache, "v12_backup_cultivos_superficie_armonizado.parquet"))

# 1) ua_armonizado: 20 columnas sin C09 identicas + max_abs_diff en C09 < 1e-9
cols_ua_no_c09 <- setdiff(DBI::dbListFields(con, "ua_armonizado"), "C09")
sel_ua <- paste(cols_ua_no_c09, collapse = ", ")
ex_ua_a <- DBI::dbGetQuery(con, sprintf(
  "SELECT COUNT(*) AS n FROM ((SELECT %s FROM ua_armonizado) EXCEPT ALL (SELECT %s FROM read_parquet('%s')))",
  sel_ua, sel_ua, bak_ua
))$n
ex_ua_b <- DBI::dbGetQuery(con, sprintf(
  "SELECT COUNT(*) AS n FROM ((SELECT %s FROM read_parquet('%s')) EXCEPT ALL (SELECT %s FROM ua_armonizado))",
  sel_ua, bak_ua, sel_ua
))$n
c09_cmp <- DBI::dbGetQuery(con, sprintf(
  paste(
    "SELECT COUNT(*) AS n_uas,",
    "  SUM(CASE WHEN (a.C09 IS NULL) != (b.C09 IS NULL) THEN 1 ELSE 0 END) AS diff_null,",
    "  MAX(ABS(a.C09 - b.C09)) AS max_abs_diff_c09,",
    "  SUM(CASE WHEN ABS(a.C09 - b.C09) > 0 THEN 1 ELSE 0 END) AS n_diff_gt0,",
    "  SUM(CASE WHEN ABS(a.C09 - b.C09) >= 1e-9 THEN 1 ELSE 0 END) AS n_diff_ge_1e9,",
    "  SUM(CASE WHEN (a.C09 > 50.0) != (b.C09 > 50.0) THEN 1 ELSE 0 END) AS diff_gt50",
    "FROM ua_armonizado a",
    "INNER JOIN read_parquet('%s') b ON %s"
  ),
  bak_ua, sql_join_llave_ua("a", "b")
))
# 2) cultivos_superficie_armonizado: 12 cols sin ID_FILA_CULTIVO identicas
cols_sup_no_id <- setdiff(DBI::dbListFields(con, "cultivos_superficie_armonizado"), "ID_FILA_CULTIVO")
sel_sup <- paste(cols_sup_no_id, collapse = ", ")
ex_sup_a <- DBI::dbGetQuery(con, sprintf(
  "SELECT COUNT(*) AS n FROM ((SELECT %s FROM cultivos_superficie_armonizado) EXCEPT ALL (SELECT %s FROM read_parquet('%s')))",
  sel_sup, sel_sup, bak_sup
))$n
ex_sup_b <- DBI::dbGetQuery(con, sprintf(
  "SELECT COUNT(*) AS n FROM ((SELECT %s FROM read_parquet('%s')) EXCEPT ALL (SELECT %s FROM cultivos_superficie_armonizado))",
  sel_sup, bak_sup, sel_sup
))$n

c2_df <- tibble::tibble(
  ua_20cols_except_ab = as.integer(ex_ua_a),
  ua_20cols_except_ba = as.integer(ex_ua_b),
  c09_diff_null = as.integer(c09_cmp$diff_null),
  c09_max_abs_diff = as.numeric(c09_cmp$max_abs_diff_c09),
  c09_n_diff_gt0 = as.integer(c09_cmp$n_diff_gt0),
  c09_n_diff_ge_1e9 = as.integer(c09_cmp$n_diff_ge_1e9),
  c09_diff_gt50 = as.integer(c09_cmp$diff_gt50),
  sup_12cols_except_ab = as.integer(ex_sup_a),
  sup_12cols_except_ba = as.integer(ex_sup_b)
)
print(c2_df, row.names = FALSE)
guardar_43c(c2_df, "c2_contraste_43b_y_a2_c09")

c09_gt50 <- DBI::dbGetQuery(
  con,
  "SELECT ANIO, COUNT(*) AS n_uas,
     SUM(CASE WHEN C09 IS NULL THEN 1 ELSE 0 END) AS uas_c09_nulo,
     SUM(CASE WHEN C09 > 50.0 THEN 1 ELSE 0 END) AS uas_c09_gt50
   FROM ua_armonizado GROUP BY ANIO ORDER BY ANIO"
)
print(c09_gt50, row.names = FALSE)
guardar_43c(c09_gt50, "a2_c09_gt50_por_anio")
stopifnot(
  identical(as.integer(c09_gt50$uas_c09_gt50), c(58L, 72L, 66L, 90L, 71L, 91L, 102L, 336L, 462L, 462L)),
  c2_df$c09_max_abs_diff < 1e-9,
  c2_df$ua_20cols_except_ab == 0L, c2_df$ua_20cols_except_ba == 0L,
  c2_df$sup_12cols_except_ab == 0L, c2_df$sup_12cols_except_ba == 0L
)

cat("\n=== C3: UNIVERSO F4, F4+F5 Y TRAS F6 (SOLO CONSULTA) ===\n")
c3_df <- DBI::dbGetQuery(
  con,
  "SELECT ANIO,
     COUNT(*) AS n_f4,
     SUM(CASE WHEN ORIENTACION_MERCADO IS NOT NULL THEN 1 ELSE 0 END) AS n_f4_f5,
     SUM(CASE WHEN ORIENTACION_MERCADO IS NOT NULL AND COALESCE(C09, 0.0) <= 50.0
       THEN 1 ELSE 0 END) AS n_f4_f5_f6
   FROM cultivo_armonizado GROUP BY ANIO ORDER BY ANIO"
)
print(c3_df, row.names = FALSE)
cat(sprintf("TOTALES: n_f4=%d | n_f4_f5=%d | n_f4_f5_f6=%d\n",
            sum(c3_df$n_f4), sum(c3_df$n_f4_f5), sum(c3_df$n_f4_f5_f6)))
guardar_43c(c3_df, "c3_universo_f4_f5_f6")
esp_c3 <- c(100462L, 117097L, 120429L, 117895L, 116244L, 122234L, 105609L, 113273L, 161328L, 154424L)
stopifnot(
  identical(as.integer(c3_df$n_f4_f5), esp_c3),
  identical(as.integer(sum(c3_df$n_f4_f5)), 1228995L),
  identical(as.integer(sum(c3_df$n_f4_f5_f6)), 1218953L)
)

cat("\n=== C4: % QUE VENDE NO PONDERADO SOLO 2015-2023 (NUNCA 2024-2025) ===\n")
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
# Verificar en 2016 las 2 filas de venta solo por P220_1_CANT_2 > 0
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
stopifnot(
  identical(as.integer(c5_df$p212_eq_1), 637473L),
  identical(as.integer(c5_df$p212_2_a_7), 591522L),
  identical(as.integer(c5_df$p213_na), 0L),
  identical(as.integer(c5_df$p214_na), 0L),
  identical(as.integer(c5_df$p214_eq_0), 598359L),
  identical(as.integer(c5_df$p214_eq_1), 56547L),
  identical(as.integer(c5_df$p214_eq_2), 574089L)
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
            sum(c7_df$filas_edad_98_100), sum(c7_df$p101_anulado_gt_edad)))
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
c9_full <- merge(c9_df, res2$auditoria_43c$p219_por_anio, by = c("ANIO", "n_filas"), sort = TRUE)
print(c9_full, row.names = FALSE)
cat(sprintf("TOTAL P219_EQUIV_KG > 1000: %d | TOTAL PRODUCCION_KG NA: %d | ceros: %d\n",
            sum(c9_full$eq_gt1000), sum(c9_full$n_na), sum(c9_full$n_ceros)))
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
