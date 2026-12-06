# Paso 4.5-DIAG — C3: Inspeccion de esquemas, vista anti-fuga 'd' y verificacion de uniones
# SOLO LECTURA; ANIO <= 2023; nunca leer ORIENTACION_MERCADO.
source("R/utils_io.R")

cfg <- leer_config()
ruta_pq <- ruta_proyecto(cfg$rutas$dataset_modelo_parquet)
ruta_arm <- ruta_proyecto(cfg$rutas$duckdb_armonizado)

con <- interno_duckdb_memoria(cfg)
on.exit(cerrar_duckdb(con), add = TRUE)
DBI::dbExecute(con, sprintf("ATTACH '%s' AS arm (READ_ONLY)", interno_escapar_sql(ruta_arm)))

# Vista anti-fuga 'd': SOLO ANIO <= 2023 y EXCLUYENDO ORIENTACION_MERCADO
DBI::dbExecute(con, sprintf(
  paste(
    "CREATE TEMP VIEW d AS",
    "SELECT * EXCLUDE (ORIENTACION_MERCADO)",
    "FROM read_parquet('%s')",
    "WHERE ANIO <= 2023"
  ),
  interno_escapar_sql(ruta_pq)
))

# Asercion anti-fuga sobre 'd'
chk_d <- DBI::dbGetQuery(con, paste(
  "SELECT COUNT(*) AS n_filas, MIN(ANIO) AS min_anio, MAX(ANIO) AS max_anio FROM d"
))
cat("=== ASERCION ANTI-FUGA VISTA 'd' ===\n")
print(chk_d, row.names = FALSE)
stopifnot(as.integer(chk_d$max_anio) <= 2023L)
stopifnot(!("ORIENTACION_MERCADO" %in% DBI::dbListFields(con, "d")))

cat("\n=== C3a: Columnas del parquet (data/processed/ena_dataset_modelo.parquet) ===\n")
cols_pq <- names(DBI::dbGetQuery(con, sprintf(
  "SELECT * FROM read_parquet('%s') LIMIT 0", interno_escapar_sql(ruta_pq)
)))
cat(sprintf("Total (%d): %s\n", length(cols_pq), paste(cols_pq, collapse = ", ")))

cat("\n=== C3b: Columnas de arm.ua_armonizado ===\n")
cols_ua <- names(DBI::dbGetQuery(con, "SELECT * FROM arm.ua_armonizado LIMIT 0"))
cat(sprintf("Total (%d): %s\n", length(cols_ua), paste(cols_ua, collapse = ", ")))

cat("\n=== C3c: Columnas de arm.cultivo_armonizado ===\n")
cols_cult <- names(DBI::dbGetQuery(con, "SELECT * FROM arm.cultivo_armonizado LIMIT 0"))
cat(sprintf("Total (%d): %s\n", length(cols_cult), paste(cols_cult, collapse = ", ")))

cat("\n=== C3d: Columnas P219_* y C09 presentes en ena_armonizado.duckdb ===\n")
tabs_arm <- DBI::dbGetQuery(con, "SELECT table_name FROM information_schema.tables WHERE table_catalog = 'arm'")$table_name
for (tb in tabs_arm) {
  cc <- names(DBI::dbGetQuery(con, sprintf("SELECT * FROM arm.%s LIMIT 0", tb)))
  hits <- grep("^(C09|P219)", cc, value = TRUE)
  cat(sprintf("  arm.%-32s (%2d cols) -> C09/P219: %s\n",
              tb, length(cc), if (length(hits) > 0L) paste(hits, collapse = ", ") else "(ninguna)"))
}

cat("\n=== C3e: Verificacion de uniones sobre 'd' (ANIO <= 2023) ===\n")
n_d <- as.integer(chk_d$n_filas)
n_join_ua <- as.integer(DBI::dbGetQuery(con, paste(
  "SELECT COUNT(*) AS n FROM d",
  "LEFT JOIN arm.ua_armonizado u",
  "  ON d.ANIO = u.ANIO AND d.CCDD = u.CCDD AND d.CCPP = u.CCPP AND d.CCDI = u.CCDI",
  "  AND d.UPM = u.UPM AND d.ID_UA = u.ID_UA AND d.UA = u.UA"
))$n[[1L]])
n_join_ua_match <- as.integer(DBI::dbGetQuery(con, paste(
  "SELECT COUNT(*) AS n FROM d",
  "INNER JOIN arm.ua_armonizado u",
  "  ON d.ANIO = u.ANIO AND d.CCDD = u.CCDD AND d.CCPP = u.CCPP AND d.CCDI = u.CCDI",
  "  AND d.UPM = u.UPM AND d.ID_UA = u.ID_UA AND d.UA = u.UA"
))$n[[1L]])
n_join_cult <- as.integer(DBI::dbGetQuery(con, paste(
  "SELECT COUNT(*) AS n FROM d",
  "LEFT JOIN arm.cultivo_armonizado c ON d.ID_FILA_CULTIVO = c.ID_FILA_CULTIVO"
))$n[[1L]])
n_join_cult_match <- as.integer(DBI::dbGetQuery(con, paste(
  "SELECT COUNT(*) AS n FROM d",
  "INNER JOIN arm.cultivo_armonizado c ON d.ID_FILA_CULTIVO = c.ID_FILA_CULTIVO"
))$n[[1L]])
diff_c09 <- as.integer(DBI::dbGetQuery(con, paste(
  "SELECT COUNT(*) AS n FROM d",
  "INNER JOIN arm.ua_armonizado u",
  "  ON d.ANIO = u.ANIO AND d.CCDD = u.CCDD AND d.CCPP = u.CCPP AND d.CCDI = u.CCDI",
  "  AND d.UPM = u.UPM AND d.ID_UA = u.ID_UA AND d.UA = u.UA",
  "INNER JOIN arm.cultivo_armonizado c ON d.ID_FILA_CULTIVO = c.ID_FILA_CULTIVO",
  "WHERE u.C09 IS DISTINCT FROM c.C09"
))$n[[1L]])

df_uniones <- data.frame(
  union = c("d LEFT JOIN arm.ua_armonizado (llave 7 cols)",
            "d INNER JOIN arm.ua_armonizado (llave 7 cols)",
            "d LEFT JOIN arm.cultivo_armonizado (ID_FILA_CULTIVO)",
            "d INNER JOIN arm.cultivo_armonizado (ID_FILA_CULTIVO)"),
  filas_antes = rep(n_d, 4L),
  filas_despues = c(n_join_ua, n_join_ua_match, n_join_cult, n_join_cult_match),
  conserva_exacto = c(n_join_ua == n_d, n_join_ua_match == n_d,
                      n_join_cult == n_d, n_join_cult_match == n_d),
  stringsAsFactors = FALSE
)
print(df_uniones, row.names = FALSE)
cat(sprintf("Diferencias C09 entre ua_armonizado y cultivo_armonizado: %d\n", diff_c09))
stopifnot(all(df_uniones$conserva_exacto), diff_c09 == 0L)

asegurar_directorio(ruta_proyecto("diagnosticos/salidas"))
utils::write.csv(df_uniones, ruta_proyecto("diagnosticos/salidas/45_c3_verificacion_uniones.csv"),
                 row.names = FALSE)
cat("[OK] C3 completado y verificado.\n")
