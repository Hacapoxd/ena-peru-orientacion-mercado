# Tarea 4.2-F: Comparación fila por fila (EXCEPT ALL), prueba negativa e inspección UA 2016
# SOLO LECTURA. Independiente de R/10_ingesta.R y sin reutilizar caché v9.
# Solo R + DuckDB (memory_limit='3GB', temp_directory en diagnosticos/cache/, ena_v2 READ_ONLY).

t_global <- proc.time()[["elapsed"]]

# --- Rutas y parámetros (leídos directamente con yaml, sin R/10_ingesta.R) ---
raiz <- normalizePath(here::here(), winslash = "/", mustWork = TRUE)
cfg <- yaml::read_yaml(file.path(raiz, "config", "config.yml"))
cols_doc <- yaml::read_yaml(file.path(raiz, "config", "columnas_ingesta.yml"))

spec <- do.call(rbind, lapply(cols_doc$columnas, function(x) {
  data.frame(
    nombre = as.character(x$nombre),
    ausente_en = as.character(x$ausente_en),
    stringsAsFactors = FALSE
  )
}))
anios_estudio <- as.integer(unlist(cfg$anios$estudio))
anios_sql <- paste(anios_estudio, collapse = ", ")

ruta_1424 <- normalizePath(file.path(raiz, cfg$rutas$csv_crudos$ena_2014_2024), winslash = "/")
ruta_2025 <- normalizePath(file.path(raiz, cfg$rutas$csv_crudos$ena_2025), winslash = "/")
ruta_db <- normalizePath(file.path(raiz, cfg$rutas$duckdb), winslash = "/")

dir_sal <- file.path(raiz, "diagnosticos", "salidas")
dir_cache <- file.path(raiz, "diagnosticos", "cache")
dir_tmp_duck <- file.path(dir_cache, "tmp_duck_47")
dir_stage <- file.path(dir_cache, "v10_stage_origen")
dir.create(dir_sal, recursive = TRUE, showWarnings = FALSE)
dir.create(dir_tmp_duck, recursive = TRUE, showWarnings = FALSE)
unlink(dir_stage, recursive = TRUE)
dir.create(dir_stage, recursive = TRUE, showWarnings = FALSE)
on.exit(unlink(dir_tmp_duck, recursive = TRUE), add = TRUE)
on.exit(unlink(dir_stage, recursive = TRUE), add = TRUE)

esc_sql <- function(s) gsub("'", "''", gsub("\\", "/", s, fixed = TRUE), fixed = TRUE)

# --- Conexión DuckDB (memory_limit='3GB', temp_directory en cache, dst READ_ONLY)
con <- DBI::dbConnect(duckdb::duckdb(), dbdir = ":memory:")
on.exit(DBI::dbDisconnect(con, shutdown = TRUE), add = TRUE)
DBI::dbExecute(con, "SET memory_limit = '3GB';")
DBI::dbExecute(con, "SET threads = 1;")
DBI::dbExecute(con, "SET preserve_insertion_order = false;")
DBI::dbExecute(con, sprintf("SET temp_directory = '%s';", esc_sql(dir_tmp_duck)))
DBI::dbExecute(con, sprintf("ATTACH '%s' AS dst (READ_ONLY);", esc_sql(ruta_db)))

cat("=== CONFIGURACION DUCKDB Y CONTROL INICIAL ===\n")
print(DBI::dbGetQuery(
  con,
  paste0(
    "SELECT current_setting('memory_limit') AS memory_limit, ",
    "current_setting('threads') AS threads, ",
    "current_setting('temp_directory') AS temp_directory"
  )
), row.names = FALSE)

n_ena <- DBI::dbGetQuery(con, "SELECT COUNT(*) AS n FROM dst.ena_raw")$n[1L]
cols_ena <- DBI::dbGetQuery(con, "DESCRIBE dst.ena_raw")$column_name
cat(sprintf("Control ena_raw -> filas=%.0f | columnas=%d | orden_igual_yaml=%s\n",
            n_ena, length(cols_ena), identical(cols_ena, spec$nombre)))
if (!identical(as.numeric(n_ena), 6091850) || !identical(length(cols_ena), 79L)) {
  stop("CONTROL FALLIDO: ena_raw no tiene 6,091,850 filas y 79 columnas.", call. = FALSE)
}

# --- Función reutilizable de comparación EXCEPT ALL en ambos sentidos --------
comparar_except_all <- function(con, sql_orig, sql_dest, cols_lista, max_ej = 20L) {
  qcols <- paste(
    vapply(cols_lista, function(c) as.character(DBI::dbQuoteIdentifier(con, c)), character(1L)),
    collapse = ", "
  )
  q_od <- sprintf("SELECT %s FROM (%s) _o EXCEPT ALL SELECT %s FROM (%s) _d",
                  qcols, sql_orig, qcols, sql_dest)
  q_do <- sprintf("SELECT %s FROM (%s) _d EXCEPT ALL SELECT %s FROM (%s) _o",
                  qcols, sql_dest, qcols, sql_orig)

  n_o <- as.numeric(DBI::dbGetQuery(con, sprintf("SELECT COUNT(*) AS n FROM (%s) _x", sql_orig))$n)
  n_d <- as.numeric(DBI::dbGetQuery(con, sprintf("SELECT COUNT(*) AS n FROM (%s) _x", sql_dest))$n)
  sob_o <- as.numeric(DBI::dbGetQuery(con, sprintf("SELECT COUNT(*) AS n FROM (%s) _x", q_od))$n)
  sob_d <- as.numeric(DBI::dbGetQuery(con, sprintf("SELECT COUNT(*) AS n FROM (%s) _x", q_do))$n)

  ej_o <- if (sob_o > 0) DBI::dbGetQuery(con, sprintf("%s LIMIT %d", q_od, max_ej)) else NULL
  ej_d <- if (sob_d > 0) DBI::dbGetQuery(con, sprintf("%s LIMIT %d", q_do, max_ej)) else NULL
  list(n_orig = n_o, n_dest = n_d, sob_orig = sob_o, sob_dest = sob_d, ej_orig = ej_o, ej_dest = ej_d)
}

# ==============================================================================
# TAREA 2: PRUEBA NEGATIVA (intercambio de valor entre 2 filas, mismas frecuencias)
# ==============================================================================
cat("\n=== TAREA 2: PRUEBA NEGATIVA (intercambio entre 2 filas) ===\n")
df_a <- data.frame(
  ANIO = c(2015L, 2015L, 2015L, 2021L, 2021L, 2021L),
  UA = c("1", "2", "3", "1", "2", "3"),
  P208 = c("1", "2", "3", "1", "2", NA_character_),
  P212 = c("1", "4", "1", "2", "1", "3"),
  stringsAsFactors = FALSE
)
df_b <- df_a
# Intercambiar P208 entre fila 1 y fila 2 del mismo año 2015 (frecuencias marginales intactas)
df_b$P208[1L] <- df_a$P208[2L]
df_b$P208[2L] <- df_a$P208[1L]

duckdb::duckdb_register(con, "tmp_neg_a", df_a, overwrite = TRUE)
duckdb::duckdb_register(con, "tmp_neg_b", df_b, overwrite = TRUE)

# Confirmar que frecuencias por columna x año son idénticas (0 diffs)
cols_neg <- names(df_a)
freq_diffs <- sum(vapply(cols_neg, function(col) {
  qc <- as.character(DBI::dbQuoteIdentifier(con, col))
  DBI::dbGetQuery(con, sprintf(
    paste0(
      "WITH fa AS (SELECT ANIO, CAST(%s AS VARCHAR) AS v, COUNT(*) AS n FROM tmp_neg_a GROUP BY 1,2), ",
      "fb AS (SELECT ANIO, CAST(%s AS VARCHAR) AS v, COUNT(*) AS n FROM tmp_neg_b GROUP BY 1,2) ",
      "SELECT COUNT(*) AS d FROM fa FULL OUTER JOIN fb ON fa.ANIO=fb.ANIO AND fa.v IS NOT DISTINCT FROM fb.v ",
      "WHERE COALESCE(fa.n,0) != COALESCE(fb.n,0)"
    ), qc, qc
  ))$d[1L]
}, numeric(1L)))

res_neg <- comparar_except_all(con, "SELECT * FROM tmp_neg_a", "SELECT * FROM tmp_neg_b", cols_neg)
cat(sprintf(
  "Diferencias en frecuencias marginales por columna x anio: %.0f\n", freq_diffs
))
cat(sprintf(
  "EXCEPT ALL -> filas_A=%.0f | filas_B=%.0f | sobrantes_en_A=%.0f | sobrantes_en_B=%.0f\n",
  res_neg$n_orig, res_neg$n_dest, res_neg$sob_orig, res_neg$sob_dest
))
cat("Sobrantes en A (A EXCEPT ALL B):\n")
print(res_neg$ej_orig, row.names = FALSE)
cat("Sobrantes en B (B EXCEPT ALL A):\n")
print(res_neg$ej_dest, row.names = FALSE)

ej_neg_out <- rbind(
  cbind(sentido = "A_EXCEPT_ALL_B", res_neg$ej_orig),
  cbind(sentido = "B_EXCEPT_ALL_A", res_neg$ej_dest)
)
utils::write.csv(ej_neg_out, file.path(dir_sal, "v10_02_prueba_negativa.csv"), row.names = FALSE)
duckdb::duckdb_unregister(con, "tmp_neg_a")
duckdb::duckdb_unregister(con, "tmp_neg_b")

# ==============================================================================
# TAREA 1: COMPARACION FILA POR FILA (79 cols x 10 anios, independiente de 10_ingesta.R)
# ==============================================================================
cat("\n=== TAREA 1: FILA POR FILA DESDE CSV CRUDOS (SIN CACHE v9, SIN 10_ingesta.R) ===\n")

construir_select_indep <- function(con, spec_df, etiqueta, ruta_csv, es_gzip, anios_str) {
  exprs <- vapply(seq_len(nrow(spec_df)), function(i) {
    col <- spec_df$nombre[i]
    q <- as.character(DBI::dbQuoteIdentifier(con, col))
    if (identical(spec_df$ausente_en[i], etiqueta)) {
      return(sprintf("CAST(NULL AS VARCHAR) AS %s", q))
    }
    if (identical(col, "ANIO")) {
      return(sprintf("TRY_CAST(NULLIF(TRIM(%s), '') AS INTEGER) AS %s", q, q))
    }
    if (identical(col, "UA")) {
      return(sprintf(
        paste0(
          "CASE WHEN NULLIF(TRIM(%s), '') IS NULL THEN NULL ",
          "WHEN LTRIM(TRIM(%s), '0') = '' THEN '0' ",
          "ELSE LTRIM(TRIM(%s), '0') END AS %s"
        ), q, q, q, q
      ))
    }
    sprintf("NULLIF(TRIM(%s), '') AS %s", q, q)
  }, character(1L))
  comp <- if (es_gzip) ", compression = 'gzip'" else ""
  sprintf(
    paste0(
      "SELECT TRY_CAST(NULLIF(TRIM(\"ANIO\"), '') AS INTEGER) AS _part_anio, %s ",
      "FROM read_csv('%s', delim=',', quote='\"', escape='\"', header=true, all_varchar=true%s) ",
      "WHERE TRY_CAST(NULLIF(TRIM(\"ANIO\"), '') AS INTEGER) IN (%s)"
    ),
    paste(exprs, collapse = ", "),
    esc_sql(ruta_csv),
    comp,
    anios_str
  )
}

# Staging fresco por año directo desde los 2 CSV crudos (sin tocar ni leer v9_*)
t0_st <- proc.time()[["elapsed"]]
sql_csv_14 <- construir_select_indep(con, spec, "2014_2024", ruta_1424, FALSE, anios_sql)
sql_csv_25 <- construir_select_indep(con, spec, "2025", ruta_2025, TRUE, anios_sql)

DBI::dbExecute(con, sprintf(
  "COPY (%s) TO '%s' (FORMAT PARQUET, PARTITION_BY (_part_anio), COMPRESSION ZSTD, OVERWRITE_OR_IGNORE 1);",
  sql_csv_14, esc_sql(dir_stage)
))
t1_st14 <- proc.time()[["elapsed"]] - t0_st
cat(sprintf("Lectura independiente CSV 2014-2024 -> staging por anio: %.2f s\n", t1_st14))

t0_st25 <- proc.time()[["elapsed"]]
DBI::dbExecute(con, sprintf(
  "COPY (%s) TO '%s' (FORMAT PARQUET, PARTITION_BY (_part_anio), COMPRESSION ZSTD, OVERWRITE_OR_IGNORE 1);",
  sql_csv_25, esc_sql(dir_stage)
))
t1_st25 <- proc.time()[["elapsed"]] - t0_st25
cat(sprintf("Lectura independiente CSV 2025 GZIP -> staging por anio: %.2f s\n", t1_st25))

qcols_79 <- paste(
  vapply(spec$nombre, function(c) as.character(DBI::dbQuoteIdentifier(con, c)), character(1L)),
  collapse = ", "
)

res_anios <- list()
ejemplos_diff <- list()
for (an in anios_estudio) {
  t0_a <- proc.time()[["elapsed"]]
  patron_pq <- esc_sql(file.path(dir_stage, sprintf("_part_anio=%d", an), "*.parquet"))
  sql_o <- sprintf("SELECT %s FROM read_parquet('%s')", qcols_79, patron_pq)
  sql_d <- sprintf("SELECT %s FROM dst.ena_raw WHERE ANIO = %d", qcols_79, an)

  r <- comparar_except_all(con, sql_o, sql_d, spec$nombre, max_ej = 20L)
  seg <- proc.time()[["elapsed"]] - t0_a
  res_anios[[length(res_anios) + 1L]] <- data.frame(
    ANIO = an,
    filas_origen = r$n_orig,
    filas_destino = r$n_dest,
    sobrantes_origen = r$sob_orig,
    sobrantes_destino = r$sob_dest,
    segundos = round(seg, 2),
    stringsAsFactors = FALSE
  )
  if (!is.null(r$ej_orig)) {
    ejemplos_diff[[length(ejemplos_diff) + 1L]] <- cbind(sentido = "ORIGEN_EXCEPT_DESTINO", r$ej_orig)
  }
  if (!is.null(r$ej_dest)) {
    ejemplos_diff[[length(ejemplos_diff) + 1L]] <- cbind(sentido = "DESTINO_EXCEPT_ORIGEN", r$ej_dest)
  }
}

tab_fxf <- do.call(rbind, res_anios)
utils::write.csv(tab_fxf, file.path(dir_sal, "v10_01_fila_por_fila_except_all.csv"), row.names = FALSE)
print(tab_fxf, row.names = FALSE)
cat(sprintf(
  "TOTALES -> filas_origen=%.0f | filas_destino=%.0f | sobrantes_origen=%.0f | sobrantes_destino=%.0f\n",
  sum(tab_fxf$filas_origen), sum(tab_fxf$filas_destino),
  sum(tab_fxf$sobrantes_origen), sum(tab_fxf$sobrantes_destino)
))
if (length(ejemplos_diff) > 0L) {
  tab_ej <- utils::head(do.call(rbind, ejemplos_diff), 20L)
  utils::write.csv(tab_ej, file.path(dir_sal, "v10_01_ejemplos_diferencias.csv"), row.names = FALSE)
  print(tab_ej, row.names = FALSE)
}

# ==============================================================================
# TAREA 3: INSPECCION COMPLETA DE LAS 2 UA DE 2016 (TODAS LAS 1,679 COLS CRUDAS)
# ==============================================================================
cat("\n=== TAREA 3: UA 2016 (14-01-02-01715-00086 y 14-03-06-01446-00125) - TODAS LAS COLS CRUDAS ===\n")
t0_u <- proc.time()[["elapsed"]]
df_ua16 <- DBI::dbGetQuery(con, sprintf(
  paste0(
    "SELECT * FROM read_csv('%s', delim=',', quote='\"', escape='\"', header=true, all_varchar=true) ",
    "WHERE TRIM(\"ANIO\") = '2016' AND TRIM(\"CCDD\") = '14' AND (",
    "  (TRIM(\"CCPP\") = '01' AND TRIM(\"CCDI\") = '02' AND TRIM(\"CONGLOMERADO\") = '01715' AND TRIM(\"NSELUA\") = '00086') OR ",
    "  (TRIM(\"CCPP\") = '03' AND TRIM(\"CCDI\") = '06' AND TRIM(\"CONGLOMERADO\") = '01446' AND TRIM(\"NSELUA\") = '00125')",
    ")"
  ), esc_sql(ruta_1424)
))
cat(sprintf("Filas extraidas del CSV crudo (1679 cols) en %.2f s: %d\n",
            proc.time()[["elapsed"]] - t0_u, nrow(df_ua16)))

# Limpiar espacios y extraer solo las columnas no nulas por fila
limpiar_vec <- function(x) {
  y <- trimws(as.character(x))
  y[is.na(y) | y == ""] <- NA_character_
  y
}
df_clean <- as.data.frame(lapply(df_ua16, limpiar_vec), stringsAsFactors = FALSE, check.names = FALSE)
df_clean$llave_ua <- paste(
  df_clean$CCDD, df_clean$CCPP, df_clean$CCDI, df_clean$CONGLOMERADO, df_clean$NSELUA, sep = "-"
)
df_clean <- df_clean[order(df_clean$llave_ua, df_clean$UA), , drop = FALSE]
df_clean$fila_id <- seq_len(nrow(df_clean))

filas_largo <- list()
for (idx in seq_len(nrow(df_clean))) {
  fila <- df_clean[idx, , drop = FALSE]
  cols_orig <- setdiff(names(df_clean), c("llave_ua", "fila_id"))
  vals <- unlist(fila[1L, cols_orig], use.names = TRUE)
  no_nulas <- vals[!is.na(vals)]
  cat(sprintf("\n--- Fila #%d | Llave=%s | UA_orig='%s' | N_cols_no_nulas=%d ---\n",
              fila$fila_id, fila$llave_ua, fila$UA, length(no_nulas)))
  pares <- paste(sprintf("%s=%s", names(no_nulas), unname(no_nulas)), collapse = " | ")
  cat(pares, "\n")
  filas_largo[[idx]] <- data.frame(
    fila_id = fila$fila_id,
    llave_ua = fila$llave_ua,
    UA_orig = fila$UA,
    columna = names(no_nulas),
    valor = unname(no_nulas),
    stringsAsFactors = FALSE
  )
}
tab_ua16_largo <- do.call(rbind, filas_largo)
utils::write.csv(
  tab_ua16_largo,
  file.path(dir_sal, "v10_03_ua_2016_todas_columnas_no_nulas.csv"),
  row.names = FALSE
)

cat(sprintf("\n=== TAREA 4.2-F COMPLETADA EN %.2f s ===\n", proc.time()[["elapsed"]] - t_global))
