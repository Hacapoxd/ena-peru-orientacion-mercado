# Paso 4.2-C: Verificación independiente de la ingesta (SOLO LECTURA)
# Reutiliza R/utils_io.R, R/utils_validacion.R y R/10_ingesta.R.
# No modifica R/, config/, tests/, docs/, data/ ni ningún archivo .duckdb.

source(here::here("R", "utils_io.R"))
source(here::here("R", "utils_validacion.R"))
source(here::here("R", "10_ingesta.R"))

cfg <- leer_config()
cfg_ro <- cfg
cfg_ro$duckdb$memory_limit <- "3GB"
cfg_ro$duckdb$threads <- 1L

spec <- leer_columnas_ingesta()
anios_validos <- as.integer(unlist(cfg$anios$estudio))
anios_sql <- paste(anios_validos, collapse = ", ")

ruta_1424 <- ruta_proyecto(cfg$rutas$csv_crudos$ena_2014_2024)
ruta_2025 <- ruta_proyecto(cfg$rutas$csv_crudos$ena_2025)
dir_sal <- asegurar_directorio(ruta_proyecto("diagnosticos", "salidas"))

# Conexión SOLO LECTURA a data/processed/ena_v2.duckdb + DuckDB en memoria para CSV
con_db <- abrir_duckdb(read_only = TRUE, cfg = cfg_ro)
on.exit(cerrar_duckdb(con_db), add = TRUE)
con_mem <- interno_duckdb_memoria(cfg_ro)
on.exit(cerrar_duckdb(con_mem), add = TRUE)
DBI::dbExecute(con_mem, "SET preserve_insertion_order = false")

cat("=== CONFIGURACION DUCKDB (SOLO LECTURA) ===\n")
print(DBI::dbGetQuery(
  con_db,
  "SELECT current_setting('memory_limit') AS memory_limit, current_setting('threads') AS threads"
))

# --- 1. 79 columnas x año: CSV (NULLIF(TRIM)) vs ena_raw ---------------------

contar_no_nulos_csv <- function(con, ruta_csv, etiqueta, spec_cols, anios_str_sql) {
  presentes <- spec_cols$nombre[spec_cols$ausente_en != etiqueta]
  comp <- if (es_archivo_gzip(ruta_csv)) ", compression = 'gzip'" else ""
  exprs <- vapply(presentes, function(col) {
    q <- as.character(DBI::dbQuoteIdentifier(con, col))
    sprintf("SUM(CASE WHEN NULLIF(TRIM(%s), '') IS NOT NULL THEN 1 ELSE 0 END) AS %s", q, q)
  }, character(1L))
  sql <- sprintf(
    paste0(
      "SELECT TRY_CAST(NULLIF(TRIM(\"ANIO\"), '') AS INTEGER) AS _ANIO, %s ",
      "FROM read_csv('%s', delim = ',', quote = '\"', escape = '\"', ",
      "header = true, all_varchar = true%s) ",
      "WHERE TRY_CAST(NULLIF(TRIM(\"ANIO\"), '') AS INTEGER) IN (%s) ",
      "GROUP BY 1 ORDER BY 1"
    ),
    paste(exprs, collapse = ", "),
    interno_escapar_sql(ruta_csv),
    comp,
    anios_str_sql
  )
  df <- DBI::dbGetQuery(con, sql)
  ausentes <- spec_cols$nombre[spec_cols$ausente_en == etiqueta]
  for (col in ausentes) {
    df[[col]] <- 0
  }
  df[, c("_ANIO", spec_cols$nombre), drop = FALSE]
}

cat("\n=== TAREA 1: 79 COLUMNAS x 10 ANIOS (CSV vs ena_raw) ===\n")
t0 <- proc.time()[["elapsed"]]
csv_14 <- contar_no_nulos_csv(con_mem, ruta_1424, "2014_2024", spec, anios_sql)
csv_25 <- contar_no_nulos_csv(con_mem, ruta_2025, "2025", spec, anios_sql)
csv_all <- rbind(csv_14, csv_25)
csv_all <- csv_all[order(csv_all[["_ANIO"]]), , drop = FALSE]

exprs_db <- vapply(spec$nombre, function(col) {
  q <- as.character(DBI::dbQuoteIdentifier(con_db, col))
  sprintf("SUM(CASE WHEN %s IS NOT NULL THEN 1 ELSE 0 END) AS %s", q, q)
}, character(1L))
db_all <- DBI::dbGetQuery(
  con_db,
  sprintf("SELECT ANIO AS _ANIO, %s FROM ena_raw GROUP BY 1 ORDER BY 1",
          paste(exprs_db, collapse = ", "))
)
t1 <- proc.time()[["elapsed"]] - t0

filas_comp <- lapply(spec$nombre, function(col) {
  tibble::tibble(
    columna = col,
    ANIO = as.integer(csv_all[["_ANIO"]]),
    n_csv = as.numeric(csv_all[[col]]),
    n_ena_raw = as.numeric(db_all[[col]]),
    diferencia = as.numeric(db_all[[col]]) - as.numeric(csv_all[[col]])
  )
})
comp_79 <- do.call(rbind, filas_comp)
ruta_v6_01 <- file.path(dir_sal, "v6_01_comparacion_79cols_anio.csv")
utils::write.csv(comp_79, ruta_v6_01, row.names = FALSE)

diffs_79 <- comp_79[comp_79$diferencia != 0 | is.na(comp_79$diferencia), , drop = FALSE]
cat(sprintf(
  "Tiempo Tarea 1: %.2f s | Columnas: %d | Anios: %d | Celdas comparadas: %d | Diferencias: %d\n",
  t1, nrow(spec), nrow(csv_all), nrow(comp_79), nrow(diffs_79)
))
if (nrow(diffs_79) > 0L) {
  print(as.data.frame(diffs_79), row.names = FALSE)
}

# --- 2. Verificación de columnas con ausente_en ------------------------------

cat("\n=== TAREA 2: VERIFICACION DE COLUMNAS CON ausente_en ===\n")
hdr_14 <- leer_encabezado_csv(ruta_1424)
hdr_25 <- leer_encabezado_csv(ruta_2025)
spec_aus <- spec[nzchar(spec$ausente_en), , drop = FALSE]

filas_aus <- lapply(seq_len(nrow(spec_aus)), function(i) {
  col <- spec_aus$nombre[i]
  et <- spec_aus$ausente_en[i]
  hdr <- if (et == "2025") hdr_25 else hdr_14
  ex_exacto <- col %in% hdr
  ex_ci <- toupper(col) %in% toupper(hdr)
  no_nulos_fuera <- NA_real_
  if (ex_ci) {
    col_real <- hdr[which(toupper(hdr) == toupper(col))[1L]]
    ruta_c <- if (et == "2025") ruta_2025 else ruta_1424
    comp <- if (es_archivo_gzip(ruta_c)) ", compression = 'gzip'" else ""
    q <- as.character(DBI::dbQuoteIdentifier(con_mem, col_real))
    sql <- sprintf(
      paste0(
        "SELECT SUM(CASE WHEN NULLIF(TRIM(%s), '') IS NOT NULL THEN 1 ELSE 0 END) AS n ",
        "FROM read_csv('%s', delim = ',', quote = '\"', escape = '\"', ",
        "header = true, all_varchar = true%s) ",
        "WHERE TRY_CAST(NULLIF(TRIM(\"ANIO\"), '') AS INTEGER) IN (%s)"
      ),
      q, interno_escapar_sql(ruta_c), comp, anios_sql
    )
    no_nulos_fuera <- as.numeric(DBI::dbGetQuery(con_mem, sql)$n[1L])
  } else {
    no_nulos_fuera <- 0
  }
  tibble::tibble(
    columna = col,
    ausente_en = et,
    existe_encabezado_exacto = ex_exacto,
    existe_encabezado_ci = ex_ci,
    no_nulos_excluidos = no_nulos_fuera
  )
})
tab_aus <- do.call(rbind, filas_aus)
ruta_v6_02 <- file.path(dir_sal, "v6_02_verificacion_ausente_en.csv")
utils::write.csv(tab_aus, ruta_v6_02, row.names = FALSE)
print(as.data.frame(tab_aus), row.names = FALSE, right = FALSE)

# --- 3. Comparación v5_ingesta_matriz_columnas.csv (80) vs columnas_ingesta.yml (79)

cat("\n=== TAREA 3: v5_ingesta_matriz_columnas.csv vs columnas_ingesta.yml ===\n")
v5 <- utils::read.csv(
  ruta_proyecto("diagnosticos", "salidas", "v5_ingesta_matriz_columnas.csv"),
  stringsAsFactors = FALSE
)
solo_v5 <- setdiff(v5$columna, spec$nombre)
solo_yml <- setdiff(spec$nombre, v5$columna)
en_ambos <- intersect(v5$columna, spec$nombre)

tab_diff_v5 <- tibble::tibble(
  columna = c(solo_v5, solo_yml),
  en_v5_matriz = c(rep(TRUE, length(solo_v5)), rep(FALSE, length(solo_yml))),
  en_columnas_ingesta = c(rep(FALSE, length(solo_v5)), rep(TRUE, length(solo_yml))),
  estado = c(rep("En v5 (excluida de ingesta)", length(solo_v5)),
             rep("Agregada en columnas_ingesta.yml", length(solo_yml)))
)
ruta_v6_03 <- file.path(dir_sal, "v6_03_diff_v5_vs_ingesta.csv")
utils::write.csv(tab_diff_v5, ruta_v6_03, row.names = FALSE)
cat(sprintf(
  "v5 total: %d | columnas_ingesta.yml total: %d | Comunes: %d | Solo en v5: %d | Solo en YAML: %d\n",
  nrow(v5), nrow(spec), length(en_ambos), length(solo_v5), length(solo_yml)
))
print(as.data.frame(tab_diff_v5), row.names = FALSE, right = FALSE)

# --- 4. Estructura de v5b_conteos_no_nulos_por_anio.csv y por qué 27 cols ---

cat("\n=== TAREA 4: ESTRUCTURA DE v5b_conteos_no_nulos_por_anio.csv ===\n")
v5b <- utils::read.csv(
  ruta_proyecto("diagnosticos", "salidas", "v5b_conteos_no_nulos_por_anio.csv"),
  check.names = FALSE,
  stringsAsFactors = FALSE
)
comunes_v5b <- intersect(v5b$columna, spec$nombre)
solo_v5b <- setdiff(v5b$columna, spec$nombre)
solo_ena <- setdiff(spec$nombre, v5b$columna)

cat(sprintf("Dimensiones v5b: %d filas x %d columnas\n", nrow(v5b), ncol(v5b)))
cat(sprintf("Columnas del CSV v5b: %s\n", paste(names(v5b), collapse = ", ")))
cat(sprintf(
  "Interseccion con ena_raw (79 cols): %d | En v5b pero NO en ena_raw: %d | En ena_raw pero NO en v5b: %d\n",
  length(comunes_v5b), length(solo_v5b), length(solo_ena)
))
cat("27 comunes (comparadas en 4.2):", paste(comunes_v5b, collapse = ", "), "\n")
cat("34 solo en v5b (no ingestadas):", paste(solo_v5b, collapse = ", "), "\n")

tab_v5b_est <- tibble::tibble(
  columna = c(comunes_v5b, solo_v5b, solo_ena),
  en_v5b = c(rep(TRUE, length(comunes_v5b) + length(solo_v5b)), rep(FALSE, length(solo_ena))),
  en_ena_raw = c(rep(TRUE, length(comunes_v5b)), rep(FALSE, length(solo_v5b)),
                 rep(TRUE, length(solo_ena))),
  clasificacion = c(
    rep("Comun (comparada en 4.2)", length(comunes_v5b)),
    rep("Solo en v5b (auditoria C09/prefijos, no ingestada)", length(solo_v5b)),
    rep("Solo en ena_raw (no estaba en auditoria C09)", length(solo_ena))
  )
)
ruta_v6_04 <- file.path(dir_sal, "v6_04_estructura_v5b.csv")
utils::write.csv(tab_v5b_est, ruta_v6_04, row.names = FALSE)

# --- 5. Llaves UA originales vs normalizadas en CSV crudos -------------------

cat("\n=== TAREA 5: LLAVES DISTINTAS CON UA ORIGINAL VS NORMALIZADA ===\n")
t0_ua <- proc.time()[["elapsed"]]
sql_ua_fuente <- function(ruta_csv, etiqueta, anios_str_sql) {
  comp <- if (es_archivo_gzip(ruta_csv)) ", compression = 'gzip'" else ""
  cong_expr <- if (etiqueta == "2025") "CAST(NULL AS VARCHAR)" else "NULLIF(TRIM(\"CONGLOMERADO\"), '')"
  nsel_expr <- if (etiqueta == "2025") "CAST(NULL AS VARCHAR)" else "NULLIF(TRIM(\"NSELUA\"), '')"
  sprintf(
    paste0(
      "SELECT ",
      "TRY_CAST(NULLIF(TRIM(\"ANIO\"), '') AS INTEGER) AS ANIO, ",
      "COALESCE(NULLIF(TRIM(\"CCDD\"), ''), '<NA>') AS CCDD, ",
      "COALESCE(NULLIF(TRIM(\"CCPP\"), ''), '<NA>') AS CCPP, ",
      "COALESCE(NULLIF(TRIM(\"CCDI\"), ''), '<NA>') AS CCDI, ",
      "COALESCE(%s, '<NA>') AS CONGLOMERADO, ",
      "COALESCE(NULLIF(TRIM(\"NSEGM\"), ''), '<NA>') AS NSEGM, ",
      "COALESCE(%s, '<NA>') AS NSELUA, ",
      "COALESCE(NULLIF(TRIM(\"ID_PROD\"), ''), '<NA>') AS ID_PROD, ",
      "COALESCE(NULLIF(TRIM(\"UA\"), ''), '<NA>') AS ua_orig, ",
      "CASE WHEN NULLIF(TRIM(\"UA\"), '') IS NULL THEN '<NA>' ",
      "WHEN LTRIM(TRIM(\"UA\"), '0') = '' THEN '0' ",
      "ELSE LTRIM(TRIM(\"UA\"), '0') END AS ua_norm, ",
      "CASE WHEN NULLIF(TRIM(\"P204_TIPO\"), '') IS NOT NULL THEN 1 ELSE 0 END AS es_cap200ab ",
      "FROM read_csv('%s', delim = ',', quote = '\"', escape = '\"', ",
      "header = true, all_varchar = true%s) ",
      "WHERE TRY_CAST(NULLIF(TRIM(\"ANIO\"), '') AS INTEGER) IN (%s)"
    ),
    cong_expr, nsel_expr, interno_escapar_sql(ruta_csv), comp, anios_str_sql
  )
}

sql_t5_base <- paste0(
  "CREATE OR REPLACE TEMP TABLE tmp_ua_variantes AS\n",
  "SELECT ANIO, CCDD, CCPP, CCDI, CONGLOMERADO, NSEGM, NSELUA, ID_PROD, ua_norm, ua_orig,\n",
  "       COUNT(*) AS n_filas, SUM(es_cap200ab) AS n_cap200ab\n",
  "FROM (\n",
  sql_ua_fuente(ruta_1424, "2014_2024", anios_sql),
  "\nUNION ALL\n",
  sql_ua_fuente(ruta_2025, "2025", anios_sql),
  "\n) u\n",
  "GROUP BY 1, 2, 3, 4, 5, 6, 7, 8, 9, 10;"
)
DBI::dbExecute(con_mem, sql_t5_base)

res_llaves <- DBI::dbGetQuery(
  con_mem,
  paste0(
    "WITH por_norm AS (\n",
    "  SELECT ANIO, CCDD, CCPP, CCDI, CONGLOMERADO, NSEGM, NSELUA, ID_PROD, ua_norm,\n",
    "         COUNT(*) AS n_var_ua,\n",
    "         SUM(CASE WHEN n_cap200ab > 0 THEN 1 ELSE 0 END) AS n_var_cap200ab\n",
    "  FROM tmp_ua_variantes\n",
    "  GROUP BY 1, 2, 3, 4, 5, 6, 7, 8, 9\n",
    ")\n",
    "SELECT ANIO,\n",
    "       SUM(n_var_ua) AS llaves_ua_orig,\n",
    "       COUNT(*) AS llaves_ua_norm,\n",
    "       SUM(n_var_ua) - COUNT(*) AS diferencia_llaves,\n",
    "       SUM(CASE WHEN n_var_ua >= 2 THEN 1 ELSE 0 END) AS llaves_fusionadas,\n",
    "       SUM(CASE WHEN n_var_ua >= 2 AND n_var_cap200ab >= 2 THEN 1 ELSE 0 END) AS fusiones_cap200ab_2plus\n",
    "FROM por_norm\n",
    "GROUP BY ANIO ORDER BY ANIO;"
  )
)

ejemplos_fus <- DBI::dbGetQuery(
  con_mem,
  paste0(
    "WITH por_norm AS (\n",
    "  SELECT ANIO, CCDD, CCPP, CCDI, CONGLOMERADO, NSEGM, NSELUA, ID_PROD, ua_norm,\n",
    "         COUNT(*) AS n_var_ua,\n",
    "         SUM(CASE WHEN n_cap200ab > 0 THEN 1 ELSE 0 END) AS n_var_cap200ab,\n",
    "         STRING_AGG(ua_orig || '(filas=' || CAST(n_filas AS VARCHAR) || ',cap200ab=' || CAST(n_cap200ab AS VARCHAR) || ')', ' | ' ORDER BY ua_orig) AS variantes\n",
    "  FROM tmp_ua_variantes\n",
    "  GROUP BY 1, 2, 3, 4, 5, 6, 7, 8, 9\n",
    "  HAVING COUNT(*) >= 2\n",
    ")\n",
    "SELECT * FROM por_norm\n",
    "ORDER BY n_var_cap200ab DESC, ANIO, CCDD, CCPP, CCDI, ID_PROD, NSELUA, ua_norm\n",
    "LIMIT 5;"
  )
)
t1_ua <- proc.time()[["elapsed"]] - t0_ua
cat(sprintf("Tiempo Tarea 5: %.2f s\n", t1_ua))
print(res_llaves, row.names = FALSE)
cat(sprintf(
  "Totales -> dif_llaves=%.0f | llaves_fusionadas=%.0f | fusiones_cap200ab_2plus=%.0f\n",
  sum(res_llaves$diferencia_llaves),
  sum(res_llaves$llaves_fusionadas),
  sum(res_llaves$fusiones_cap200ab_2plus)
))
cat("\n=== 5 EJEMPLOS DE LLAVES FUSIONADAS ===\n")
if (nrow(ejemplos_fus) > 0L) {
  print(ejemplos_fus, row.names = FALSE, right = FALSE)
} else {
  cat("Ninguna llave fusionada encontrada (0 fusiones).\n")
}

ruta_v6_05 <- file.path(dir_sal, "v6_05_llaves_ua_por_anio.csv")
ruta_v6_05_ej <- file.path(dir_sal, "v6_05_ejemplos_fusiones_ua.csv")
utils::write.csv(res_llaves, ruta_v6_05, row.names = FALSE)
utils::write.csv(ejemplos_fus, ruta_v6_05_ej, row.names = FALSE)

cat("\n=== SALIDAS v6 GUARDADAS ===\n")
cat(paste(c(ruta_v6_01, ruta_v6_02, ruta_v6_03, ruta_v6_04, ruta_v6_05, ruta_v6_05_ej), collapse = "\n"), "\n")
