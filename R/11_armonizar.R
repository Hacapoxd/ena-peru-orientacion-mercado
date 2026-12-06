# Armonización 4.3-B/C/D: orquestador en base separada (ena_armonizado.duckdb)
# Adjunta ena_v2.duckdb en READ_ONLY; único escritor de ena_armonizado.duckdb = "11_armonizar"
# Referencias: DEC v1.1.2 (§2.1, §2.2, §3, §4.1, §4.2, §6, §8), CONTEXTO §7.1
# Correcciones: CORR-02..14 (sin aplicar F5/F6; sin exportar parquet intermedios)

# Materializa las 5 tablas armonizadas en la base de destino (ena_armonizado.duckdb)
materializar_tablas_db <- function(con) {
  espec_tablas <- list(
    ua_armonizado = paste(
      "SELECT * FROM v_tabla_ua",
      "ORDER BY ANIO, CCDD, CCPP, CCDI, UPM, ID_UA, UA"
    ),
    cultivos_superficie_armonizado = paste(
      "SELECT * FROM v_superficie_cultivo",
      "ORDER BY ID_FILA_CULTIVO"
    ),
    titular_armonizado = paste(
      "SELECT ANIO, CCDD, CCPP, CCDI, UPM, ID_UA, UA, P1103, P1104_A, P1105, P1106",
      "FROM v_titular_ua",
      "ORDER BY ANIO, CCDD, CCPP, CCDI, UPM, ID_UA, UA"
    ),
    insumos_cap200e_armonizado = paste(
      "SELECT ANIO, CCDD, CCPP, CCDI, UPM, ID_UA, UA, P234_COD,",
      "  P236, P238, P240, n_filas_cap200e_llave",
      "FROM v_insumos_cap200e",
      "ORDER BY ANIO, CCDD, CCPP, CCDI, UPM, ID_UA, UA, P234_COD"
    ),
    cultivo_armonizado = paste(
      "SELECT * FROM v_cultivo_armonizado",
      "ORDER BY ID_FILA_CULTIVO"
    )
  )
  resumen <- lapply(names(espec_tablas), function(tb) {
    if (identical(tb, "ena_raw")) {
      stop("Prohibido escribir ena_raw en armonizacion.", call. = FALSE)
    }
    DBI::dbExecute(
      con,
      sprintf(
        "CREATE OR REPLACE TABLE %s AS %s",
        as.character(DBI::dbQuoteIdentifier(con, tb)),
        espec_tablas[[tb]]
      )
    )
    n_f <- DBI::dbGetQuery(con, sprintf("SELECT COUNT(*) AS n FROM %s", tb))$n
    n_c <- length(DBI::dbListFields(con, tb))
    tibble::tibble(tabla = tb, n_filas = as.integer(n_f), n_columnas = as.integer(n_c))
  })
  do.call(rbind, resumen)
}

# Exporta tablas CSV de auditoria (sin parquet intermedios; parquet solo en 4.4)
exportar_salidas_armonizacion <- function(conflictos, contrastes, aud_43c,
                                          dir_resultados, raiz) {
  dir_res <- if (is.null(dir_resultados)) {
    ruta_resultados("11_armonizar", raiz = raiz)
  } else {
    asegurar_directorio(ruta_proyecto(dir_resultados, raiz = raiz))
  }
  tablas_csv <- list(
    validacion_conflictos_ua.csv = conflictos,
    contraste_c09_por_anio.csv = contrastes$c09_por_anio,
    contraste_corr04_2015.csv = contrastes$corr04_2015,
    contraste_corr12_p217.csv = contrastes$corr12_por_anio,
    auditoria_p219_por_anio.csv = aud_43c$p219_por_anio,
    auditoria_insumos_por_anio.csv = aud_43c$insumos_por_anio
  )
  for (nm in names(tablas_csv)) {
    utils::write.csv(tablas_csv[[nm]], file.path(dir_res, nm), row.names = FALSE)
  }
  list(dir_resultados = dir_res)
}

# Abre conexion de armonizacion adjuntando ena_v2 en READ_ONLY (un escritor por archivo)
abrir_conexion_armonizacion <- function(cfg, ruta_db, ruta_db_armonizado,
                                        escribir_db, raiz) {
  ruta_raw <- if (is.null(ruta_db)) {
    ruta_proyecto(cfg$rutas$duckdb, raiz = raiz)
  } else {
    ruta_proyecto(ruta_db, raiz = raiz)
  }
  if (!escribir_db) {
    con <- abrir_duckdb(ruta_db = ruta_raw, read_only = TRUE, cfg = cfg, raiz = raiz)
    return(list(con = con, ruta_raw = ruta_raw, ruta_arm = NULL, adjuntada = FALSE))
  }
  ruta_arm <- if (is.null(ruta_db_armonizado)) {
    ruta_proyecto(cfg$rutas$duckdb_armonizado, raiz = raiz)
  } else {
    ruta_proyecto(ruta_db_armonizado, raiz = raiz)
  }
  if (identical(as.character(fs::path_norm(ruta_raw)), as.character(fs::path_norm(ruta_arm)))) {
    stop("La base armonizada debe ser un archivo distinto a ena_v2.duckdb.", call. = FALSE)
  }
  checkmate::assert_file_exists(ruta_raw, access = "r")
  con <- abrir_duckdb(
    ruta_db = ruta_arm, read_only = FALSE, cfg = cfg, origen = "11_armonizar", raiz = raiz
  )
  DBI::dbExecute(con, sprintf("ATTACH '%s' AS raw_db (READ_ONLY)", interno_escapar_sql(ruta_raw)))
  DBI::dbExecute(con, "CREATE OR REPLACE TEMP VIEW ena_raw AS SELECT * FROM raw_db.ena_raw")
  list(con = con, ruta_raw = ruta_raw, ruta_arm = ruta_arm, adjuntada = TRUE)
}

# Orquestador principal de armonizacion (4.3-B/C/D; sin F5 ni F6)
ejecutar_armonizacion_ua <- function(cfg = NULL, ruta_db = NULL, ruta_db_armonizado = NULL,
                                     dir_resultados = NULL, archivos_sql = NULL,
                                     raiz = here::here(), escribir_db = TRUE,
                                     exportar = TRUE, validar = TRUE) {
  t0 <- proc.time()[["elapsed"]]
  if (is.null(cfg)) cfg <- leer_config(raiz = raiz)
  checkmate::assert_list(cfg)
  checkmate::assert_flag(escribir_db)
  checkmate::assert_flag(exportar)
  checkmate::assert_flag(validar)

  ctx <- abrir_conexion_armonizacion(cfg, ruta_db, ruta_db_armonizado, escribir_db, raiz)
  con <- ctx$con
  on.exit({
    if (isTRUE(ctx$adjuntada) && DBI::dbIsValid(con)) {
      try(DBI::dbExecute(con, "DETACH raw_db"), silent = TRUE)
    }
    cerrar_duckdb(con)
  }, add = TRUE)

  DBI::dbExecute(con, "SET preserve_insertion_order = false")
  if (is.null(archivos_sql)) {
    cargar_vistas_armonizacion(con, raiz = raiz)
  } else {
    cargar_vistas_armonizacion(con, raiz = raiz, archivos_sql = archivos_sql)
  }

  contar <- function(v) as.integer(DBI::dbGetQuery(con, paste("SELECT COUNT(*) AS n FROM", v))$n)
  n_uas_univ <- contar("v_uas_universo")
  n_cult_antes <- contar("v_cultivos_f1_f4")
  n_cult_despues <- contar("v_superficie_cultivo")
  ua_df <- tibble::as_tibble(DBI::dbGetQuery(con, "SELECT * FROM v_tabla_ua"))

  conflictos <- if (validar) {
    validar_tablas_armonizadas(con, ua_df, n_uas_univ, n_cult_antes, n_cult_despues, cfg)
  } else {
    auditar_conflictos_ua(con)
  }
  chk_43c <- if (validar) validar_cultivo_armonizado(con, n_cult_antes) else NULL
  contrastes <- auditar_correcciones_43b(con)
  aud_43c <- auditar_armonizacion_43c(con)

  tablas_db <- if (escribir_db) materializar_tablas_db(con) else NULL
  rutas_out <- if (exportar) {
    exportar_salidas_armonizacion(conflictos, contrastes, aud_43c, dir_resultados, raiz)
  } else {
    list()
  }

  list(
    ruta_db_raw = ctx$ruta_raw, ruta_db_armonizado = ctx$ruta_arm,
    n_uas_universo = n_uas_univ, n_uas_tabla = nrow(ua_df),
    n_cultivos_antes = n_cult_antes, n_cultivos_despues = n_cult_despues,
    conflictos = conflictos, contrastes = contrastes,
    auditoria_43c = aud_43c, validacion_43c = chk_43c,
    tablas_db = tablas_db, rutas = rutas_out,
    segundos = proc.time()[["elapsed"]] - t0
  )
}
