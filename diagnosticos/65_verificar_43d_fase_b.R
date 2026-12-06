# Paso 4.3-D — Fase B: Verificacion de reproducibilidad (B1, B2, B3, B4)
# Salidas: diagnosticos/salidas/43d_b1_*.csv, 43d_b2_*.csv, 43d_b3_*.csv

source(here::here("R", "utils_io.R"))
source(here::here("R", "utils_validacion.R"))
source(here::here("R", "utils_armonizacion.R"))
source(here::here("R", "11_armonizar.R"))

raiz <- here::here()
cfg <- leer_config(raiz = raiz)
dir_sal <- ruta_proyecto("diagnosticos", "salidas", raiz = raiz)
ruta_raw <- ruta_proyecto(cfg$rutas$duckdb, raiz = raiz)
ruta_arm <- ruta_proyecto(cfg$rutas$duckdb_armonizado, raiz = raiz)
ruta_bak <- ruta_proyecto("data", "processed", "ena_v2_pre43D.duckdb", raiz = raiz)

cat("=== TARGETS WARNINGS CHECK ===\n")
w_meta <- targets::tar_meta(fields = c("name", "warnings"), complete_only = TRUE)
print(w_meta[!is.na(w_meta$warnings), , drop = FALSE], row.names = FALSE)

cat("\n=== B1: ena_raw NUEVA VS ena_v2_pre43D.duckdb ===\n")
con_raw <- abrir_duckdb(ruta_db = ruta_raw, read_only = TRUE, cfg = cfg, raiz = raiz)
tablas_raw <- sort(DBI::dbListTables(con_raw))
cat("Tablas en ena_v2.duckdb nueva:", paste(tablas_raw, collapse = ", "), "\n")
stopifnot(identical(tablas_raw, "ena_raw"))

DBI::dbExecute(con_raw, sprintf("ATTACH '%s' AS bak (READ_ONLY)", interno_escapar_sql(ruta_bak)))
sch_new <- DBI::dbGetQuery(con_raw, "DESCRIBE ena_raw")[, c("column_name", "column_type")]
sch_bak <- DBI::dbGetQuery(con_raw, "DESCRIBE bak.ena_raw")[, c("column_name", "column_type")]
stopifnot(identical(nrow(sch_new), 79L), identical(sch_new, sch_bak))
cat(sprintf("Esquema 79 cols identico (nombres y tipos): %s\n", identical(sch_new, sch_bak)))

cols <- sch_new$column_name
expr_fila <- paste(
  vapply(cols, function(cc) {
    sprintf("COALESCE(CAST(%s AS VARCHAR), '<NULL>')", as.character(DBI::dbQuoteIdentifier(con_raw, cc)))
  }, character(1L)),
  collapse = " || '|' || "
)
sql_b1_tpl <- paste0(
  "SELECT ANIO, COUNT(*) AS n_filas, ",
  "  CAST(SUM(CAST(hash(%s) AS HUGEINT)) AS VARCHAR) AS sum_hash, ",
  "  CAST(BIT_XOR(hash(%s)) AS VARCHAR) AS xor_hash ",
  "FROM %s GROUP BY ANIO ORDER BY ANIO"
)
b1_new <- DBI::dbGetQuery(con_raw, sprintf(sql_b1_tpl, expr_fila, expr_fila, "ena_raw"))
b1_bak <- DBI::dbGetQuery(con_raw, sprintf(sql_b1_tpl, expr_fila, expr_fila, "bak.ena_raw"))
DBI::dbExecute(con_raw, "DETACH bak")
cerrar_duckdb(con_raw)

b1_cmp <- merge(b1_new, b1_bak, by = "ANIO", suffixes = c("_new", "_bak"), sort = TRUE)
b1_cmp$coincide_n <- b1_cmp$n_filas_new == b1_cmp$n_filas_bak
b1_cmp$coincide_sum <- b1_cmp$sum_hash_new == b1_cmp$sum_hash_bak
b1_cmp$coincide_xor <- b1_cmp$xor_hash_new == b1_cmp$xor_hash_bak
print(b1_cmp[, c("ANIO", "n_filas_new", "coincide_n", "coincide_sum", "coincide_xor")], row.names = FALSE)
cat(sprintf("TOTAL filas ena_raw nueva: %.0f\n", sum(b1_cmp$n_filas_new)))
utils::write.csv(b1_cmp, file.path(dir_sal, "43d_b1_ena_raw_vs_respaldo.csv"), row.names = FALSE)
stopifnot(
  identical(as.numeric(sum(b1_cmp$n_filas_new)), 6091850),
  all(b1_cmp$coincide_n), all(b1_cmp$coincide_sum), all(b1_cmp$coincide_xor)
)

cat("\n=== B2: HASHES MD5 DE LAS 5 TABLAS EN ena_armonizado.duckdb ===\n")
ref_df <- utils::read.csv(file.path(dir_sal, "43d_03_hashes_referencia.csv"), stringsAsFactors = FALSE)
tabs_ord <- list(
  ua_armonizado = c("ANIO", "CCDD", "CCPP", "CCDI", "UPM", "ID_UA", "UA"),
  cultivos_superficie_armonizado = c("ID_FILA_CULTIVO"),
  titular_armonizado = c("ANIO", "CCDD", "CCPP", "CCDI", "UPM", "ID_UA", "UA"),
  insumos_cap200e_armonizado = c("ANIO", "CCDD", "CCPP", "CCDI", "UPM", "ID_UA", "UA", "P234_COD"),
  cultivo_armonizado = c("ID_FILA_CULTIVO")
)
con_arm <- abrir_duckdb(ruta_db = ruta_arm, read_only = TRUE, cfg = cfg, raiz = raiz)
tablas_arm <- sort(DBI::dbListTables(con_arm))
cat("Tablas en ena_armonizado.duckdb:", paste(tablas_arm, collapse = ", "), "\n")
stopifnot(setequal(tablas_arm, names(tabs_ord)))

b2_df <- do.call(rbind, lapply(names(tabs_ord), function(tb) {
  cs <- DBI::dbListFields(con_arm, tb)
  ex <- paste(
    vapply(cs, function(c) sprintf("COALESCE(CAST(%s AS VARCHAR), '<NULL>')", as.character(DBI::dbQuoteIdentifier(con_arm, c))), ""),
    collapse = " || '|' || "
  )
  sql <- sprintf(
    paste0(
      "WITH ord AS (SELECT ROW_NUMBER() OVER (ORDER BY %s) AS rn, md5(%s) AS h FROM %s) ",
      "SELECT '%s' AS tabla, COUNT(*) AS n_filas, %d AS n_cols, md5(STRING_AGG(h, '' ORDER BY rn)) AS md5_arm FROM ord"
    ),
    paste(tabs_ord[[tb]], collapse = ", "), ex, tb, tb, length(cs)
  )
  df <- DBI::dbGetQuery(con_arm, sql)
  df$md5_ref <- ref_df$md5[ref_df$tabla == tb]
  df$coincide <- identical(df$md5_arm, df$md5_ref)
  df
}))
cerrar_duckdb(con_arm)
print(b2_df, row.names = FALSE)
utils::write.csv(b2_df, file.path(dir_sal, "43d_b2_hashes_ena_armonizado.csv"), row.names = FALSE)
stopifnot(all(b2_df$coincide))

cat("\n=== B3: MD5 DE ena_v2.duckdb ANTES Y DESPUES DE EJECUTAR SOLO 11_armonizar ===\n")
md5_antes <- unname(tools::md5sum(ruta_raw))
res_arm <- ejecutar_armonizacion_ua(cfg = cfg, escribir_db = TRUE, exportar = TRUE, validar = TRUE, raiz = raiz)
md5_despues <- unname(tools::md5sum(ruta_raw))
b3_df <- tibble::tibble(
  archivo = basename(ruta_raw),
  md5_antes = md5_antes,
  md5_despues = md5_despues,
  identico = identical(md5_antes, md5_despues),
  segundos_11_armonizar = round(res_arm$segundos, 2)
)
print(b3_df, row.names = FALSE)
utils::write.csv(b3_df, file.path(dir_sal, "43d_b3_md5_ena_v2_inmutable.csv"), row.names = FALSE)
stopifnot(b3_df$identico)

cat("\n=== B4: RE-EJECUCION tar_make() Y PRUEBA REVERSIBLE DE INVALIDACION SQL ===\n")
targets::tar_make()
out_limpio <- targets::tar_outdated()
cat("tar_outdated() tras tar_make():", if (length(out_limpio) == 0L) "<vacio (character(0))>" else paste(out_limpio, collapse = ", "), "\n")
stopifnot(length(out_limpio) == 0L)

# Prueba reversible: agregar comentario a sql/08_cultivo_armonizado.sql y verificar tar_outdated()
ruta_sql_test <- ruta_proyecto("sql", "08_cultivo_armonizado.sql", raiz = raiz)
bytes_orig <- readBin(ruta_sql_test, what = "raw", n = file.info(ruta_sql_test)$size)
on.exit({
  writeBin(bytes_orig, ruta_sql_test)
}, add = TRUE)
writeBin(c(bytes_orig, charToRaw("\n-- prueba_b4_invalidacion_reversible\n")), ruta_sql_test)
out_tras_cambio <- targets::tar_outdated()
cat("tar_outdated() tras modificar sql/08_cultivo_armonizado.sql:", paste(out_tras_cambio, collapse = ", "), "\n")

# Restaurar archivo exacto byte a byte
writeBin(bytes_orig, ruta_sql_test)
out_restaurado <- targets::tar_outdated()
cat("tar_outdated() tras restaurar sql/08_cultivo_armonizado.sql:",
    if (length(out_restaurado) == 0L) "<vacio (character(0))>" else paste(out_restaurado, collapse = ", "), "\n")

stopifnot(
  "db_armonizado" %in% out_tras_cambio,
  !("db_ingesta" %in% out_tras_cambio),
  length(out_restaurado) == 0L
)
cat("[OK] FASE B (B1, B2, B3, B4) SUPERADA AL 100%.\n")
