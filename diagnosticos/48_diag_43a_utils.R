# Utilidades compartidas — Diagnóstico 4.3-A (pre-armonización, SOLO LECTURA)
# Fuente única: tabla ena_raw de data/processed/ena_v2.duckdb (read_only = TRUE)
# Salidas: diagnosticos/salidas/v10_43a_*.csv | Temporales: diagnosticos/cache/

obtener_raiz_proyecto <- function() {
  if (requireNamespace("here", quietly = TRUE)) {
    return(normalizePath(here::here(), winslash = "/", mustWork = TRUE))
  }
  normalizePath(getwd(), winslash = "/", mustWork = TRUE)
}

escapar_sql <- function(texto) {
  gsub("'", "''", gsub("\\", "/", texto, fixed = TRUE), fixed = TRUE)
}

q_id <- function(con, col) {
  as.character(DBI::dbQuoteIdentifier(con, col))
}

abrir_ena_raw <- function(memory_limit = "3GB", threads = 4L) {
  raiz <- obtener_raiz_proyecto()
  ruta_db <- file.path(raiz, "data", "processed", "ena_v2.duckdb")
  dir_cache <- file.path(raiz, "diagnosticos", "cache")
  dir.create(dir_cache, recursive = TRUE, showWarnings = FALSE)
  stopifnot(file.exists(ruta_db))

  con <- DBI::dbConnect(
    duckdb::duckdb(shared_home = FALSE),
    dbdir = ruta_db,
    read_only = TRUE
  )
  DBI::dbExecute(con, sprintf("SET memory_limit = '%s'", memory_limit))
  DBI::dbExecute(con, sprintf("SET threads = %d", as.integer(threads)))
  DBI::dbExecute(con, sprintf("SET temp_directory = '%s'", escapar_sql(dir_cache)))
  DBI::dbExecute(con, "SET preserve_insertion_order = false")

  n_filas <- DBI::dbGetQuery(con, "SELECT COUNT(*) AS n FROM ena_raw")$n
  cols <- DBI::dbListFields(con, "ena_raw")
  if (!identical(as.numeric(n_filas), 6091850) || length(cols) != 79L) {
    DBI::dbDisconnect(con, shutdown = TRUE)
    stop(sprintf(
      "Control fallido: ena_raw tiene %.0f filas y %d cols (esperado 6091850 y 79).",
      n_filas, length(cols)
    ), call. = FALSE)
  }
  con
}

cerrar_ena_raw <- function(con) {
  if (!is.null(con) && DBI::dbIsValid(con)) {
    DBI::dbDisconnect(con, shutdown = TRUE)
  }
  invisible(TRUE)
}

guardar_csv <- function(df, nombre) {
  raiz <- obtener_raiz_proyecto()
  dir_sal <- file.path(raiz, "diagnosticos", "salidas")
  dir.create(dir_sal, recursive = TRUE, showWarnings = FALSE)
  ruta <- file.path(dir_sal, sprintf("v10_43a_%s.csv", nombre))
  utils::write.csv(df, ruta, row.names = FALSE, na = "")
  cat(sprintf("[OK] %s (%d filas x %d cols)\n", basename(ruta), nrow(df), ncol(df)))
  invisible(ruta)
}

sql_num <- function(expr) {
  sprintf("TRY_CAST(%s AS DOUBLE)", expr)
}

sql_int <- function(expr) {
  sprintf("TRY_CAST(ROUND(TRY_CAST(%s AS DOUBLE)) AS BIGINT)", expr)
}

# Expresiones de llave UA armonizada (DEC §4)
sql_upm <- function(p = "") {
  sprintf("CASE WHEN %sANIO <= 2022 THEN %sCONGLOMERADO ELSE %sNSEGM END", p, p, p)
}

sql_id_ua <- function(p = "") {
  sprintf("CASE WHEN %sANIO <= 2022 THEN %sNSELUA ELSE %sID_PROD END", p, p, p)
}

sql_peso <- function(p = "") {
  sprintf("CASE WHEN %sANIO <= 2022 THEN %sFACTOR ELSE %sFACTOR_PRODUCTOR END", p, p, p)
}

sql_llave_ua_select <- function(p = "") {
  sprintf(
    "%sANIO AS ANIO, %sCCDD AS CCDD, %sCCPP AS CCPP, %sCCDI AS CCDI, %s AS UPM, %s AS ID_UA, %sUA AS UA",
    p, p, p, p, sql_upm(p), sql_id_ua(p), p
  )
}

sql_llave_ua_cols <- function() {
  "ANIO, CCDD, CCPP, CCDI, UPM, ID_UA, UA"
}

sql_llave_ua_join <- function(a, b) {
  cols <- c("ANIO", "CCDD", "CCPP", "CCDI", "UPM", "ID_UA", "UA")
  paste(sprintf("%s.%s = %s.%s", a, cols, b, cols), collapse = " AND ")
}

# Predicado F2 + F3 (entrevista completa y persona natural)
sql_f2_f3 <- function(p = "") {
  sprintf("%s = 1 AND %s = 1", sql_int(paste0(p, "RESFIN")), sql_int(paste0(p, "CODIGO")))
}

# Predicado F4 oficial (DEC §2.1): CAP200AB con P204_TIPO IN (1,2,3)
sql_f4 <- function(p = "") {
  sprintf(
    paste0(
      "(%s IN (1, 2, 3)) AND (",
      "(%sANIO = 2025 AND %sMODULO_ORIGEN = 'CAP200AB') OR ",
      "(%sANIO BETWEEN 2018 AND 2024 AND %sP208 IS NOT NULL AND %sP212 IS NOT NULL) OR ",
      "(%sANIO BETWEEN 2015 AND 2017)",
      ")"
    ),
    sql_int(paste0(p, "P204_TIPO")), p, p, p, p, p, p
  )
}

# Predicado F5 oficial (DEC §2.1): objetivo definible
sql_f5 <- function(p = "") {
  sprintf(
    "(%sP220_1_CANT_1 IS NOT NULL OR %sP220_1_CANT_2 IS NOT NULL OR %sP220_1_VAL IS NOT NULL)",
    p, p, p
  )
}

# Predicado universo legado (pipeline R/02 previo: F2+F3+P204_TIPO+P219_EQUIV_KG>0&<9999999+P220_1_VAL|CANT_1)
sql_universo_legado <- function(p = "") {
  sprintf(
    paste0(
      "%s AND %s IN (1, 2, 3) AND ",
      "%s > 0.0 AND %s < 9999999.0 AND ",
      "(%sP220_1_VAL IS NOT NULL OR %sP220_1_CANT_1 IS NOT NULL)"
    ),
    sql_f2_f3(p),
    sql_int(paste0(p, "P204_TIPO")),
    sql_num(paste0(p, "P219_EQUIV_KG")),
    sql_num(paste0(p, "P219_EQUIV_KG")),
    p, p
  )
}

sql_p204_cod_norm <- function(expr) {
  sprintf("COALESCE(NULLIF(LTRIM(TRIM(%s), '0'), ''), '0')", expr)
}
