# Ingesta fiel de CSV crudos ENA 2015-2025 hacia DuckDB v2 (tabla ena_raw)
# Solo define funciones (sin ejecución al hacer source).
# Referencias: DEC §2.1-F1, DEC §8 (CORR-04, CORR-05, CORR-07, CORR-08, CORR-09, CORR-10)

# --- Lectura y validación del esquema de ingesta -----------------------------

leer_columnas_ingesta <- function(ruta = "config/columnas_ingesta.yml", raiz = here::here()) {
  checkmate::assert_string(ruta, min.chars = 1L)
  ruta_abs <- ruta_proyecto(ruta, raiz = raiz)
  checkmate::assert_file_exists(ruta_abs, access = "r")

  doc <- yaml::read_yaml(ruta_abs)
  checkmate::assert_list(doc)
  checkmate::assert_list(doc$columnas, min.len = 1L)

  campos_req <- c("nombre", "ausente_en", "decision")
  filas <- lapply(doc$columnas, function(item) {
    checkmate::assert_list(item)
    checkmate::assert_names(names(item), must.include = campos_req)
    checkmate::assert_string(item$nombre, min.chars = 1L)
    checkmate::assert_choice(item$ausente_en, c("", "2025", "2014_2024"))
    checkmate::assert_string(item$decision, min.chars = 1L)
    tibble::tibble(
      nombre = item$nombre,
      ausente_en = item$ausente_en,
      decision = item$decision
    )
  })
  tabla <- do.call(rbind, filas)
  checkmate::assert_character(tabla$nombre, unique = TRUE)
  checkmate::assert_true("ANIO" %in% tabla$nombre)
  tabla
}

# Detecta compresión GZIP por cabecera mágica (1f 8b), independiente de extensión (DEC §1)
es_archivo_gzip <- function(ruta) {
  checkmate::assert_file_exists(ruta, access = "r")
  con_bin <- file(ruta, open = "rb")
  on.exit(close(con_bin), add = TRUE)
  cabecera <- readBin(con_bin, what = "raw", n = 2L)
  length(cabecera) == 2L &&
    identical(as.integer(cabecera), c(0x1fL, 0x8bL))
}

leer_encabezado_csv <- function(ruta) {
  checkmate::assert_file_exists(ruta, access = "r")
  fh <- if (es_archivo_gzip(ruta)) {
    gzfile(ruta, open = "rt")
  } else {
    file(ruta, open = "rt")
  }
  on.exit(close(fh), add = TRUE)
  linea <- readLines(fh, n = 1L, warn = FALSE, encoding = "UTF-8")
  checkmate::assert_string(linea, min.chars = 1L)
  linea <- sub("^\ufeff", "", linea)
  names(utils::read.csv(text = linea, sep = ",", check.names = FALSE, nrows = 0L))
}

# Valida el encabezado real contra ausente_en definido en columnas_ingesta.yml
validar_encabezado_ingesta <- function(encabezado, spec_cols, etiqueta) {
  checkmate::assert_character(encabezado, min.len = 1L, any.missing = FALSE)
  checkmate::assert_data_frame(spec_cols)
  checkmate::assert_choice(etiqueta, c("2014_2024", "2025"))

  esperadas <- spec_cols$nombre[spec_cols$ausente_en != etiqueta]
  ausentes_esp <- spec_cols$nombre[spec_cols$ausente_en == etiqueta]

  faltantes <- setdiff(esperadas, encabezado)
  if (length(faltantes) > 0L) {
    stop(
      sprintf(
        "Columnas ausentes en CSV '%s' no declaradas en ausente_en: %s",
        etiqueta,
        paste(faltantes, collapse = ", ")
      ),
      call. = FALSE
    )
  }

  inesperadas <- intersect(ausentes_esp, encabezado)
  if (length(inesperadas) > 0L) {
    stop(
      sprintf(
        "Columnas presentes en CSV '%s' pese a figurar en ausente_en: %s",
        etiqueta,
        paste(inesperadas, collapse = ", ")
      ),
      call. = FALSE
    )
  }
  invisible(TRUE)
}

# --- Generación de SQL fiel (sin armonización ni COALESCE, CORR-04/05/10) ----

construir_sql_fuente_ingesta <- function(con, spec_cols, etiqueta, ruta_csv, anios_validos) {
  checkmate::assert_data_frame(spec_cols)
  checkmate::assert_choice(etiqueta, c("2014_2024", "2025"))
  checkmate::assert_file_exists(ruta_csv, access = "r")
  checkmate::assert_integerish(anios_validos, min.len = 1L, any.missing = FALSE)

  exprs <- vapply(seq_len(nrow(spec_cols)), function(i) {
    col <- spec_cols$nombre[i]
    qcol <- as.character(DBI::dbQuoteIdentifier(con, col))
    if (identical(spec_cols$ausente_en[i], etiqueta)) {
      return(sprintf("CAST(NULL AS VARCHAR) AS %s", qcol))
    }
    if (identical(col, "ANIO")) {
      # DEC §2.1-F1: ANIO entero
      return(sprintf("TRY_CAST(NULLIF(TRIM(%s), '') AS INTEGER) AS %s", qcol, qcol))
    }
    if (identical(col, "UA")) {
      # DEC §8-CORR-10: UA sin ceros a la izquierda; si solo ceros -> '0'; NULL sigue NULL
      return(sprintf(
        paste0(
          "CASE WHEN NULLIF(TRIM(%s), '') IS NULL THEN NULL ",
          "WHEN LTRIM(TRIM(%s), '0') = '' THEN '0' ",
          "ELSE LTRIM(TRIM(%s), '0') END AS %s"
        ),
        qcol, qcol, qcol, qcol
      ))
    }
    # DEC §8-CORR-04 y CORR-05: sin COALESCE entre columnas distintas
    sprintf("NULLIF(TRIM(%s), '') AS %s", qcol, qcol)
  }, character(1L))

  comp_arg <- if (es_archivo_gzip(ruta_csv)) ", compression = 'gzip'" else ""
  ruta_sql <- interno_escapar_sql(ruta_csv)
  qanio <- as.character(DBI::dbQuoteIdentifier(con, "ANIO"))
  anios_sql <- paste(as.integer(anios_validos), collapse = ", ")

  sprintf(
    paste0(
      "SELECT\n  %s\nFROM read_csv('%s', delim = ',', quote = '\"', escape = '\"', ",
      "header = true, all_varchar = true%s)\n",
      "WHERE TRY_CAST(NULLIF(TRIM(%s), '') AS INTEGER) IN (%s)"
    ),
    paste(exprs, collapse = ",\n  "),
    ruta_sql,
    comp_arg,
    qanio,
    anios_sql
  )
}

# --- Función principal de ingesta (idempotente, origen = "10_ingesta") -------

# Ingesta ambos CSV crudos hacia tabla ena_raw en DuckDB v2 (DEC §2.1-F1, §8)
ejecutar_ingesta <- function(cfg = NULL,
                             ruta_cols = "config/columnas_ingesta.yml",
                             ruta_db = NULL,
                             rutas_csv = NULL,
                             raiz = here::here(),
                             tabla = "ena_raw") {
  t0 <- proc.time()[["elapsed"]]
  if (is.null(cfg)) {
    cfg <- leer_config(raiz = raiz)
  }
  checkmate::assert_list(cfg)
  checkmate::assert_string(tabla, min.chars = 1L)

  spec_cols <- leer_columnas_ingesta(ruta = ruta_cols, raiz = raiz)
  anios_validos <- as.integer(unlist(cfg$anios$estudio))

  if (is.null(rutas_csv)) {
    rutas_csv <- c(
      "2014_2024" = ruta_proyecto(cfg$rutas$csv_crudos$ena_2014_2024, raiz = raiz),
      "2025" = ruta_proyecto(cfg$rutas$csv_crudos$ena_2025, raiz = raiz)
    )
  }
  checkmate::assert_names(names(rutas_csv), must.include = c("2014_2024", "2025"))

  # Validar encabezados reales contra ausente_en antes de escribir en DuckDB
  for (etiq in c("2014_2024", "2025")) {
    hdr <- leer_encabezado_csv(rutas_csv[[etiq]])
    validar_encabezado_ingesta(hdr, spec_cols, etiq)
  }

  ruta_db_final <- if (is.null(ruta_db)) {
    ruta_proyecto(cfg$rutas$duckdb, raiz = raiz)
  } else {
    ruta_proyecto(ruta_db, raiz = raiz)
  }

  con <- abrir_duckdb(
    ruta_db = ruta_db_final,
    read_only = FALSE,
    cfg = cfg,
    origen = "10_ingesta",
    raiz = raiz
  )
  on.exit(cerrar_duckdb(con), add = TRUE)
  DBI::dbExecute(con, "SET preserve_insertion_order = false")

  sql_1424 <- construir_sql_fuente_ingesta(
    con, spec_cols, "2014_2024", rutas_csv[["2014_2024"]], anios_validos
  )
  sql_2025 <- construir_sql_fuente_ingesta(
    con, spec_cols, "2025", rutas_csv[["2025"]], anios_validos
  )

  qtabla <- as.character(DBI::dbQuoteIdentifier(con, tabla))
  sql_ddl <- sprintf("CREATE OR REPLACE TABLE %s AS\n%s\nUNION ALL\n%s", qtabla, sql_1424, sql_2025)
  DBI::dbExecute(con, sql_ddl)

  filas_anio <- tibble::as_tibble(
    DBI::dbGetQuery(
      con,
      sprintf("SELECT ANIO, COUNT(*) AS n_filas FROM %s GROUP BY ANIO ORDER BY ANIO", qtabla)
    )
  )
  validar_conteo_filas(filas_anio, min_filas = 1L, detener = TRUE)

  cols_tabla <- DBI::dbListFields(con, tabla)
  elapsed <- proc.time()[["elapsed"]] - t0

  list(
    ruta_db = ruta_db_final,
    tabla = tabla,
    n_filas = as.numeric(sum(filas_anio$n_filas)),
    n_columnas = length(cols_tabla),
    filas_por_anio = filas_anio,
    segundos = elapsed
  )
}
