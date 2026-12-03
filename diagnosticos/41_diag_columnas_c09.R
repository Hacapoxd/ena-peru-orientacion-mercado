# Paso 4.2-B: Diagnóstico de columnas C09 y años con datos (SOLO LECTURA)
# Una sola pasada por CSV con DuckDB (memory_limit='3GB', threads=1).
# No modifica archivos existentes ni data/processed/ENA_2015_2025.duckdb.

source(here::here("R", "utils_io.R"))

cfg <- leer_config()
ruta_1424 <- ruta_proyecto(cfg$rutas$csv_crudos$ena_2014_2024)
ruta_2025 <- ruta_proyecto(cfg$rutas$csv_crudos$ena_2025)
dir_sal <- asegurar_directorio(ruta_proyecto("diagnosticos", "salidas"))

checkmate::assert_file_exists(ruta_1424, access = "r")
checkmate::assert_file_exists(ruta_2025, access = "r")

# --- Configuración DuckDB (memory_limit='3GB', threads=1) --------------------

con <- interno_duckdb_memoria(list(duckdb = list(memory_limit = "3GB", threads = 1L)))
on.exit(cerrar_duckdb(con), add = TRUE)

ajustes <- DBI::dbGetQuery(
  con,
  "SELECT current_setting('memory_limit') AS memory_limit, current_setting('threads') AS threads"
)
cat("=== CONFIGURACION DUCKDB ===\n")
print(ajustes)

# --- 2. Prefijos en encabezados (SOLO primera línea) -------------------------

leer_encabezado <- function(ruta, gzip = FALSE) {
  fh <- if (gzip) gzfile(ruta, open = "rt") else file(ruta, open = "rt")
  on.exit(close(fh), add = TRUE)
  linea <- sub("^\ufeff", "", readLines(fh, n = 1L, warn = FALSE, encoding = "UTF-8"))
  names(utils::read.csv(text = linea, sep = ",", check.names = FALSE, nrows = 0L))
}

hdr_1424 <- leer_encabezado(ruta_1424, gzip = FALSE)
hdr_2025 <- leer_encabezado(ruta_2025, gzip = TRUE)

extraer_prefijos <- function(header, prefijos, archivo) {
  res <- lapply(prefijos, function(pr) {
    cols <- header[grepl(paste0("^", pr), toupper(header))]
    tibble::tibble(
      archivo = archivo,
      prefijo = pr,
      columna = if (length(cols) > 0L) cols else "NO ENCONTRADA"
    )
  })
  do.call(rbind, res)
}

pref_1424 <- extraer_prefijos(
  hdr_1424, c("P1206", "P1202", "P115", "P117", "P1227"), "ENA_2014_2024.csv"
)
pref_2025 <- extraer_prefijos(
  hdr_2025, c("P1206", "P1202", "P115", "P117"), "ENA_2025_consolidado.csv"
)
tabla_prefijos <- rbind(pref_1424, pref_2025)
ruta_pref <- file.path(dir_sal, "v5b_prefijos_encabezados.csv")
utils::write.csv(tabla_prefijos, ruta_pref, row.names = FALSE)

cat("\n=== TAREA 2: COLUMNAS POR PREFIJO EN ENCABEZADOS ===\n")
for (arch in unique(tabla_prefijos$archivo)) {
  sub_a <- tabla_prefijos[tabla_prefijos$archivo == arch, ]
  for (pr in unique(sub_a$prefijo)) {
    cols_pr <- sub_a$columna[sub_a$prefijo == pr]
    cat(sprintf("%s | %-5s (%2d): %s\n", arch, pr, length(cols_pr), paste(cols_pr, collapse = ", ")))
  }
}

# --- 3, 4 y 5. Pasada única por archivo (conteos no nulos + top-10 P1206*) ---

cols_extra <- c(
  "P101", "P102", "P103", "P1201",
  "P104_SUP_1", "P104_SUP_2", "P104_ENT", "P104_SUP_ha",
  "P105", "P105_N", "P110_1", "P111_1",
  "P144", "P145", "P146_SUP_ha", "P146_SUP_1", "P146_SUP_2",
  "P146_EQUIV_1", "P146_EQUIV_2", "P115_COD", "P117_SUP_ha"
)
cols_todas <- unique(c(
  pref_1424$columna[pref_1424$columna != "NO ENCONTRADA"],
  pref_2025$columna[pref_2025$columna != "NO ENCONTRADA"],
  cols_extra
))
cat(sprintf("\nTotal columnas únicas a auditar (Tarea 3): %d\n", length(cols_todas)))

ejecutar_pasada_unica <- function(con, ruta, header, cols_objetivo,
                                  anios_top, cols_p1206, compression = NULL) {
  presentes <- intersect(cols_objetivo, header)
  p1206_pres <- intersect(cols_p1206, header)
  ruta_sql <- interno_escapar_sql(ruta)
  comp_arg <- if (is.null(compression)) "" else sprintf(", compression = '%s'", compression)
  anios_in <- paste(sprintf("'%s'", anios_top), collapse = ", ")

  # Proyección CTE: columnas base + valores filtrados solo en años de Tarea 5
  sel_base <- paste(
    sprintf("NULLIF(TRIM(%s), '') AS %s",
            vapply(presentes, function(x) as.character(DBI::dbQuoteIdentifier(con, x)), ""),
            vapply(presentes, function(x) as.character(DBI::dbQuoteIdentifier(con, x)), "")),
    collapse = ",\n    "
  )
  alias_top <- paste0("_top_", seq_along(p1206_pres))
  sel_top <- paste(
    mapply(function(col, al) {
      qcol <- as.character(DBI::dbQuoteIdentifier(con, col))
      sprintf("CASE WHEN TRIM(\"ANIO\") IN (%s) THEN NULLIF(TRIM(%s), '') END AS %s",
              anios_in, qcol, al)
    }, p1206_pres, alias_top),
    collapse = ",\n    "
  )

  # Sumas no nulas solo cuando estamos en el grouping set principal (ANIO)
  cond_g_main <- paste(sprintf("GROUPING(%s) = 1", alias_top), collapse = " AND ")
  sum_cols <- paste(
    vapply(presentes, function(col) {
      qcol <- as.character(DBI::dbQuoteIdentifier(con, col))
      sprintf("CASE WHEN %s THEN SUM(CASE WHEN %s IS NOT NULL THEN 1 ELSE 0 END) END AS %s",
              cond_g_main, qcol, qcol)
    }, character(1L)),
    collapse = ",\n  "
  )

  gsets <- paste(
    c("(_anio)", sprintf("(_anio, %s)", alias_top)),
    collapse = ", "
  )
  grp_case <- paste(
    c(
      sprintf("WHEN %s THEN 'CONTEOS'", cond_g_main),
      mapply(function(col, al) {
        sprintf("WHEN GROUPING(%s) = 0 THEN '%s'", al, col)
      }, p1206_pres, alias_top)
    ),
    collapse = " "
  )
  val_case <- paste(
    mapply(function(al) {
      sprintf("WHEN GROUPING(%s) = 0 THEN %s", al, al)
    }, alias_top),
    collapse = " "
  )

  sql <- sprintf(
    paste0(
      "WITH base AS (\n",
      "  SELECT TRIM(\"ANIO\") AS _anio,\n    %s,\n    %s\n",
      "  FROM read_csv('%s', delim = ',', quote = '\"', escape = '\"', ",
      "header = true, all_varchar = true%s)\n",
      ")\n",
      "SELECT\n",
      "  CASE %s END AS _bloque,\n",
      "  _anio AS ANIO,\n",
      "  CASE %s END AS _valor,\n",
      "  COUNT(*) AS _n_filas,\n",
      "  %s\n",
      "FROM base\n",
      "GROUP BY GROUPING SETS (%s);"
    ),
    sel_base, sel_top, ruta_sql, comp_arg, grp_case, val_case, sum_cols, gsets
  )

  t0 <- proc.time()[["elapsed"]]
  res <- DBI::dbGetQuery(con, sql)
  elapsed <- proc.time()[["elapsed"]] - t0
  list(res = res, presentes = presentes, p1206_pres = p1206_pres, elapsed = elapsed)
}

cols_p1206_obj <- unique(c(
  hdr_1424[grepl("^P1206($|_)", toupper(hdr_1424))],
  hdr_2025[grepl("^P1206($|_)", toupper(hdr_2025))]
))
cat(sprintf("Columnas P1206 / P1206_* para Tarea 5: %s\n", paste(cols_p1206_obj, collapse = ", ")))

cat("\n=== PASADA UNICA ENA_2025_consolidado.csv (GZIP) ===\n")
out_25 <- ejecutar_pasada_unica(
  con, ruta_2025, hdr_2025, cols_todas,
  anios_top = "2025", cols_p1206 = cols_p1206_obj, compression = "gzip"
)
cat(sprintf("Completado en %.2f s (%d cols presentes)\n", out_25$elapsed, length(out_25$presentes)))

cat("\n=== PASADA UNICA ENA_2014_2024.csv ===\n")
out_14 <- ejecutar_pasada_unica(
  con, ruta_1424, hdr_1424, cols_todas,
  anios_top = c("2022", "2023"), cols_p1206 = cols_p1206_obj, compression = NULL
)
cat(sprintf("Completado en %.2f s (%d cols presentes)\n", out_14$elapsed, length(out_14$presentes)))

# --- Construir matriz columna x año (Tarea 4) --------------------------------

extraer_conteos <- function(out, cols_todas) {
  df_c <- out$res[out$res[["_bloque"]] == "CONTEOS", , drop = FALSE]
  df_c <- df_c[order(as.integer(df_c$ANIO)), , drop = FALSE]
  anios <- df_c$ANIO
  mat <- matrix(0, nrow = length(cols_todas), ncol = length(anios),
                dimnames = list(cols_todas, anios))
  for (col in out$presentes) {
    mat[col, ] <- as.numeric(df_c[[col]])
  }
  mat
}

mat_14 <- extraer_conteos(out_14, cols_todas)
mat_25 <- extraer_conteos(out_25, cols_todas)
mat_all <- cbind(mat_14, mat_25)

tabla_col_anio <- tibble::tibble(
  columna = rownames(mat_all),
  existe_2014_2024 = rownames(mat_all) %in% hdr_1424,
  existe_2025 = rownames(mat_all) %in% hdr_2025
)
for (an in colnames(mat_all)) {
  tabla_col_anio[[an]] <- as.integer(mat_all[, an])
}
ruta_conteos <- file.path(dir_sal, "v5b_conteos_no_nulos_por_anio.csv")
utils::write.csv(tabla_col_anio, ruta_conteos, row.names = FALSE)

cat("\n=== TAREA 4: CONTEOS NO NULOS COLUMNA x ANIO ===\n")
print(as.data.frame(tabla_col_anio), row.names = FALSE, right = FALSE)

# --- Extraer Top-10 de P1206 y P1206_* en 2022, 2023 y 2025 (Tarea 5) --------

extraer_top10 <- function(out, anios_filtro) {
  df_t <- out$res[out$res[["_bloque"]] != "CONTEOS" &
                    out$res$ANIO %in% anios_filtro &
                    !is.na(out$res[["_valor"]]), , drop = FALSE]
  if (nrow(df_t) == 0L) {
    return(tibble::tibble(
      ANIO = character(0), columna = character(0),
      rank = integer(0), valor = character(0), n_filas = integer(0)
    ))
  }
  pares <- unique(df_t[, c("ANIO", "_bloque")])
  pares <- pares[order(as.integer(pares$ANIO), pares[["_bloque"]]), , drop = FALSE]
  res_list <- lapply(seq_len(nrow(pares)), function(i) {
    an <- pares$ANIO[i]
    col <- pares[["_bloque"]][i]
    sub <- df_t[df_t$ANIO == an & df_t[["_bloque"]] == col, , drop = FALSE]
    sub <- sub[order(-as.numeric(sub[["_n_filas"]]), sub[["_valor"]]), , drop = FALSE]
    sub <- utils::head(sub, 10L)
    tibble::tibble(
      ANIO = an,
      columna = col,
      rank = seq_len(nrow(sub)),
      valor = as.character(sub[["_valor"]]),
      n_filas = as.integer(sub[["_n_filas"]])
    )
  })
  do.call(rbind, res_list)
}

top10_all <- rbind(
  extraer_top10(out_14, c("2022", "2023")),
  extraer_top10(out_25, "2025")
)
ruta_top10 <- file.path(dir_sal, "v5b_top10_p1206_2022_2023_2025.csv")
utils::write.csv(top10_all, ruta_top10, row.names = FALSE)

cat("\n=== TAREA 5: TOP 10 VALORES DE P1206 Y P1206_* (2022, 2023, 2025) ===\n")
print(as.data.frame(top10_all), row.names = FALSE, right = FALSE)

cat("\n=== SALIDAS GUARDADAS ===\n")
cat(paste(c(ruta_pref, ruta_conteos, ruta_top10), collapse = "\n"), "\n")
