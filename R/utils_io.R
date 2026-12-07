# Utilidades de entrada/salida, configuración, rutas y DuckDB/Parquet (sin arrow)
# Referencias: docs/DECISIONES_VARIABLES_ENA.md (v1.2) y docs/CONTEXTO_PROYECTO_ENA.md (§7.1)

# --- Helpers internos --------------------------------------------------------

interno_escapar_sql <- function(texto) {
  checkmate::assert_string(texto, min.chars = 1L)
  normalizado <- gsub("\\", "/", texto, fixed = TRUE)
  gsub("'", "''", normalizado, fixed = TRUE)
}

interno_aplicar_limites_duckdb <- function(con, memory_limit = "3GB", threads = 4L) {
  checkmate::assert_string(memory_limit, pattern = "^[0-9]+(\\.[0-9]+)?(MB|GB|TB|MiB|GiB)$")
  checkmate::assert_count(threads, positive = TRUE)
  DBI::dbExecute(con, sprintf("SET memory_limit = '%s'", memory_limit))
  DBI::dbExecute(con, sprintf("SET threads = %d", as.integer(threads)))
  invisible(con)
}

interno_limites_desde_cfg <- function(cfg = NULL) {
  if (is.null(cfg)) {
    return(list(memory_limit = "3GB", threads = 4L))
  }
  checkmate::assert_list(cfg)
  duck_cfg <- cfg$duckdb
  list(
    memory_limit = if (!is.null(duck_cfg$memory_limit)) duck_cfg$memory_limit else "3GB",
    threads = if (!is.null(duck_cfg$threads)) as.integer(duck_cfg$threads) else 4L
  )
}

interno_duckdb_memoria <- function(cfg = NULL) {
  limites <- interno_limites_desde_cfg(cfg)
  con <- DBI::dbConnect(duckdb::duckdb(), dbdir = ":memory:")
  interno_aplicar_limites_duckdb(
    con,
    memory_limit = limites$memory_limit,
    threads = limites$threads
  )
  con
}

# --- Funciones de ruta -------------------------------------------------------

# Construye una ruta normalizada respecto a la raíz del proyecto (CONTEXTO §7.1)
ruta_proyecto <- function(..., raiz = here::here()) {
  checkmate::assert_string(raiz, min.chars = 1L)
  partes <- list(...)
  if (length(partes) == 0L) {
    return(as.character(fs::path_norm(raiz)))
  }
  primera <- as.character(partes[[1L]])
  if (length(partes) == 1L && fs::is_absolute_path(primera)) {
    return(as.character(fs::path_norm(primera)))
  }
  as.character(fs::path_norm(do.call(fs::path, c(list(raiz), partes))))
}

asegurar_directorio <- function(ruta) {
  checkmate::assert_string(ruta, min.chars = 1L)
  fs::dir_create(ruta, recurse = TRUE)
  as.character(fs::path_norm(ruta))
}

# Resuelve y crea rutas bajo results/<NN_etapa>/[subcarpeta]/[archivo] (CONTEXTO §7.1)
ruta_resultados <- function(etapa,
                            subcarpeta = NULL,
                            archivo = NULL,
                            crear = TRUE,
                            raiz = here::here()) {
  checkmate::assert_string(etapa, min.chars = 1L)
  checkmate::assert_string(subcarpeta, min.chars = 1L, null.ok = TRUE)
  checkmate::assert_string(archivo, min.chars = 1L, null.ok = TRUE)
  checkmate::assert_flag(crear)

  partes_dir <- c("results", etapa)
  if (!is.null(subcarpeta)) {
    partes_dir <- c(partes_dir, subcarpeta)
  }
  dir_destino <- do.call(ruta_proyecto, c(as.list(partes_dir), list(raiz = raiz)))
  if (crear) {
    asegurar_directorio(dir_destino)
  }
  if (is.null(archivo)) {
    return(dir_destino)
  }
  as.character(fs::path_norm(fs::path(dir_destino, archivo)))
}

# --- Lectura de configuración YAML -------------------------------------------

# Lee config/config.yml y valida llaves obligatorias (DEC §2, §7; CONTEXTO §7.1)
leer_config <- function(ruta = "config/config.yml", raiz = here::here()) {
  checkmate::assert_string(ruta, min.chars = 1L)
  ruta_abs <- ruta_proyecto(ruta, raiz = raiz)
  checkmate::assert_file_exists(ruta_abs, access = "r")

  cfg <- yaml::read_yaml(ruta_abs)
  checkmate::assert_list(cfg)
  llaves_req <- c("rutas", "semilla_global", "duckdb", "anios", "particion", "poblacion")
  checkmate::assert_names(names(cfg), must.include = llaves_req)
  checkmate::assert_count(cfg$semilla_global)
  checkmate::assert_number(cfg$poblacion$umbral_superficie_ha, lower = 0)
  cfg
}

# Lee config/variables.yml y verifica esquema completo (DEC §3, §4.1, §4.2, §5, §6)
leer_variables <- function(ruta = "config/variables.yml", raiz = here::here()) {
  checkmate::assert_string(ruta, min.chars = 1L)
  ruta_abs <- ruta_proyecto(ruta, raiz = raiz)
  checkmate::assert_file_exists(ruta_abs, access = "r")

  vars_cfg <- yaml::read_yaml(ruta_abs)
  checkmate::assert_list(vars_cfg)
  secciones_req <- c("objetivo", "diseno_muestral", "predictoras", "excluidas")
  checkmate::assert_names(names(vars_cfg), must.include = secciones_req)
  checkmate::assert_list(vars_cfg$predictoras, min.len = 1L)

  campos_req <- c(
    "nombre", "bloque", "nivel", "tipo",
    "valores_validos", "na_estructural", "decision"
  )
  for (idx in seq_along(vars_cfg$predictoras)) {
    item <- vars_cfg$predictoras[[idx]]
    checkmate::assert_list(item)
    checkmate::assert_names(names(item), must.include = campos_req)
    checkmate::assert_string(item$nombre, min.chars = 1L)
    checkmate::assert_choice(item$bloque, c("ex_ante", "completo"))
    checkmate::assert_string(item$decision, min.chars = 1L)
  }
  vars_cfg
}

# Devuelve los nombres de predictoras según escenario: 24 Ex-Ante o 28 Completo (DEC §1, §4)
obtener_nombres_predictoras <- function(vars_cfg, escenario = c("ex_ante", "completo")) {
  checkmate::assert_list(vars_cfg)
  checkmate::assert_list(vars_cfg$predictoras, min.len = 1L)
  escenario <- match.arg(escenario)

  bloques_validos <- if (escenario == "ex_ante") "ex_ante" else c("ex_ante", "completo")
  seleccion <- vapply(
    vars_cfg$predictoras,
    function(item) item$bloque %in% bloques_validos,
    logical(1L)
  )
  vapply(vars_cfg$predictoras[seleccion], function(item) item$nombre, character(1L))
}

# --- Conexión DuckDB (read_only por defecto; solo 10_ingesta escribe) --------

# Abre conexión DuckDB aplicando límites de memoria/hilos (CONTEXTO §3 y §7.1)
abrir_duckdb <- function(ruta_db = NULL, read_only = TRUE, cfg = NULL,
                         origen = NULL, raiz = here::here()) {
  checkmate::assert_flag(read_only)
  checkmate::assert_string(ruta_db, min.chars = 1L, null.ok = TRUE)
  checkmate::assert_string(origen, min.chars = 1L, null.ok = TRUE)
  if (is.null(cfg) && is.null(ruta_db)) cfg <- leer_config(raiz = raiz)

  # Resolver ruta destino antes de validar escritor autorizado por archivo (CONTEXTO §7.1)
  ruta_final <- if (is.null(ruta_db)) {
    ruta_proyecto(cfg$rutas$duckdb, raiz = raiz)
  } else {
    ruta_proyecto(ruta_db, raiz = raiz)
  }
  nombre_db <- basename(ruta_final)
  mapa_esc <- cfg$duckdb$escritor_por_archivo
  escritor_ok <- if (!is.null(mapa_esc) && nombre_db %in% names(mapa_esc)) {
    as.character(mapa_esc[[nombre_db]])[[1L]]
  } else if (!is.null(cfg$duckdb$escritor_autorizado)) {
    as.character(cfg$duckdb$escritor_autorizado)[[1L]]
  } else {
    "10_ingesta"
  }

  # Política de un solo escritor por archivo DuckDB (CONTEXTO §7.1)
  if (!read_only && !identical(origen, escritor_ok)) {
    stop(sprintf(
      "Escritura en '%s' rechazada: solo origen = '%s' puede abrir con read_only = FALSE.",
      nombre_db, escritor_ok
    ), call. = FALSE)
  }
  if (read_only) {
    checkmate::assert_file_exists(ruta_final, access = "r")
  } else {
    asegurar_directorio(dirname(ruta_final))
  }
  limites <- interno_limites_desde_cfg(cfg)
  con <- DBI::dbConnect(duckdb::duckdb(), dbdir = ruta_final, read_only = read_only)
  interno_aplicar_limites_duckdb(con, limites$memory_limit, limites$threads)
  con
}

cerrar_duckdb <- function(con) {
  if (!is.null(con) && DBI::dbIsValid(con)) {
    DBI::dbDisconnect(con, shutdown = TRUE)
  }
  invisible(TRUE)
}

# --- Lectura y escritura Parquet vía DuckDB (sin arrow, CONTEXTO §7.1) -------

leer_parquet_duckdb <- function(ruta, columnas = NULL, filtro_sql = NULL, cfg = NULL) {
  checkmate::assert_string(ruta, min.chars = 1L)
  checkmate::assert_file_exists(ruta, access = "r")
  checkmate::assert_character(columnas, min.len = 1L, any.missing = FALSE, null.ok = TRUE)
  checkmate::assert_string(filtro_sql, min.chars = 1L, null.ok = TRUE)

  con <- interno_duckdb_memoria(cfg)
  on.exit(cerrar_duckdb(con), add = TRUE)
  sel_cols <- if (is.null(columnas)) {
    "*"
  } else {
    paste(
      vapply(columnas, function(col) as.character(DBI::dbQuoteIdentifier(con, col)), character(1L)),
      collapse = ", "
    )
  }
  consulta <- sprintf("SELECT %s FROM read_parquet('%s')", sel_cols, interno_escapar_sql(ruta))
  if (!is.null(filtro_sql)) consulta <- sprintf("%s WHERE %s", consulta, filtro_sql)
  tibble::as_tibble(DBI::dbGetQuery(con, consulta))
}

escribir_parquet_duckdb <- function(datos, ruta, compresion = "ZSTD", cfg = NULL) {
  checkmate::assert_data_frame(datos)
  checkmate::assert_string(ruta, min.chars = 1L)
  checkmate::assert_choice(compresion, c("ZSTD", "SNAPPY", "GZIP", "UNCOMPRESSED"))

  asegurar_directorio(dirname(ruta))
  con <- interno_duckdb_memoria(cfg)
  on.exit(cerrar_duckdb(con), add = TRUE)
  nombre_vista <- "_ena_tmp_export"
  duckdb::duckdb_register(con, nombre_vista, as.data.frame(datos), overwrite = TRUE)
  on.exit(duckdb::duckdb_unregister(con, nombre_vista), add = TRUE)
  sql <- sprintf(
    "COPY %s TO '%s' (FORMAT PARQUET, COMPRESSION '%s')",
    nombre_vista, interno_escapar_sql(ruta), compresion
  )
  DBI::dbExecute(con, sql)
  invisible(as.character(fs::path_norm(ruta)))
}

# --- Diccionario oficial desde config/variables.yml (CORR-15, DEC §8) --------

generar_diccionario_variables <- function(vars_cfg = NULL, ruta_out = NULL, raiz = here::here()) {
  if (is.null(vars_cfg)) vars_cfg <- leer_variables(raiz = raiz)
  formatear_item <- function(it, bloque_def = NULL) {
    vv <- it$valores_validos
    val_txt <- if (is.null(vv)) {
      ""
    } else if (is.list(vv)) {
      paste(sprintf("%s=%s", names(vv), unlist(vv)), collapse = "; ")
    } else {
      paste(as.character(unlist(vv)), collapse = ", ")
    }
    tibble::tibble(
      nombre = as.character(it$nombre),
      bloque = if (!is.null(bloque_def)) bloque_def else as.character(it$bloque),
      nivel = if (!is.null(it$nivel)) as.character(it$nivel) else "",
      tipo = if (!is.null(it$tipo)) as.character(it$tipo) else "",
      valores_validos = val_txt,
      na_estructural = paste(as.character(unlist(it$na_estructural)), collapse = ", "),
      decision = as.character(it$decision),
      descripcion = as.character(it$descripcion)
    )
  }
  aux_p219 <- Filter(function(x) identical(x$nombre, "P219_EQUIV_KG"), vars_cfg$excluidas)
  checkmate::assert_list(aux_p219, len = 1L)
  dic <- do.call(rbind, c(
    list(formatear_item(vars_cfg$objetivo)),
    lapply(vars_cfg$diseno_muestral, formatear_item),
    lapply(vars_cfg$predictoras, formatear_item),
    list(formatear_item(aux_p219[[1L]], bloque_def = "auxiliar"))
  ))
  checkmate::assert_true(all(nzchar(trimws(dic$descripcion))))
  checkmate::assert_true(all(nzchar(trimws(dic$decision))))
  if (!is.null(ruta_out)) {
    ruta_abs <- ruta_proyecto(ruta_out, raiz = raiz)
    asegurar_directorio(dirname(ruta_abs))
    utils::write.csv(dic, ruta_abs, row.names = FALSE)
  }
  dic
}
# Helpers Parquet vía DuckDB (sin arrow; DEC §1, CONTEXTO §7.1)
crear_vista_parquet <- function(con, nombre, ruta) {
  checkmate::assert_true(DBI::dbIsValid(con))
  checkmate::assert_string(nombre, min.chars = 1L)
  checkmate::assert_file_exists(ruta, access = "r")
  f <- "CREATE TEMP VIEW %s AS SELECT * FROM read_parquet('%s')"
  DBI::dbExecute(con, sprintf(f, DBI::dbQuoteIdentifier(con, nombre), interno_escapar_sql(ruta)))
}
copiar_a_parquet <- function(con, consulta, ruta, compresion = "ZSTD") {
  checkmate::assert_true(DBI::dbIsValid(con))
  checkmate::assert_string(consulta, min.chars = 1L)
  checkmate::assert_string(ruta, min.chars = 1L)
  checkmate::assert_choice(compresion, c("ZSTD", "SNAPPY", "GZIP", "UNCOMPRESSED"))
  asegurar_directorio(dirname(ruta))
  DBI::dbExecute(con, sprintf("COPY (%s) TO '%s' (FORMAT PARQUET, COMPRESSION '%s')",
                              consulta, interno_escapar_sql(ruta), compresion))
  invisible(as.character(fs::path_norm(ruta)))
}
