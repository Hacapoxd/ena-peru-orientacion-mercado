# Etapa 14 (Paso 4.6): Deflactación de P1001A_TOTAL con IPC Nacional INEI (Base Dic. 2021 = 100)
# Referencias: docs/DECISIONES_VARIABLES_ENA.md v1.2.2 (§4.2-#27, §7, §10-P1)
# ANTI-FUGA: base dic. 2021 = 100; resumen descriptivo solo con ANIO <= 2023; nunca lee el objetivo.

# Lee y valida la serie oficial anual del IPC Nacional INEI (DEC v1.2.2 §4.2-#27, §10-P1)
leer_ipc <- function(ruta = "config/ipc_peru_2015_2025.csv", anios_req = NULL,
                     raiz = here::here()) {
  checkmate::assert_string(ruta, min.chars = 1L)
  checkmate::assert_integerish(anios_req, min.len = 1L, any.missing = FALSE, null.ok = TRUE)
  ruta_abs <- ruta_proyecto(ruta, raiz = raiz)
  checkmate::assert_file_exists(ruta_abs, access = "r")

  ipc <- tibble::as_tibble(utils::read.csv(
    ruta_abs,
    stringsAsFactors = FALSE,
    colClasses = c(
      ANIO = "integer", n_meses = "integer",
      ipc_promedio_anual = "numeric", ipc_diciembre = "numeric",
      deflactor_base_dic2021 = "numeric", base_indice = "character",
      fuente = "character", codigo_serie = "character", fecha_corte = "character"
    )
  ))
  cols_req <- c(
    "ANIO", "n_meses", "ipc_promedio_anual", "ipc_diciembre",
    "deflactor_base_dic2021", "base_indice", "fuente", "codigo_serie", "fecha_corte"
  )
  checkmate::assert_names(names(ipc), must.include = cols_req)
  checkmate::assert_integer(ipc$ANIO, any.missing = FALSE, unique = TRUE)
  checkmate::assert_true(all(ipc$n_meses == 12L))
  checkmate::assert_numeric(ipc$ipc_promedio_anual, lower = 1e-6, finite = TRUE,
                            any.missing = FALSE)
  checkmate::assert_numeric(ipc$deflactor_base_dic2021, lower = 1e-6, finite = TRUE,
                            any.missing = FALSE)
  diff_def <- max(abs(ipc$deflactor_base_dic2021 - ipc$ipc_promedio_anual / 100))
  if (diff_def > 1e-6) {
    stop(sprintf("Inconsistencia deflactor vs ipc_promedio_anual/100 (max diff=%.2e).", diff_def),
         call. = FALSE)
  }
  checkmate::assert_true(all(nzchar(trimws(ipc$fuente))))
  checkmate::assert_true(all(nzchar(trimws(ipc$codigo_serie))))
  checkmate::assert_true(all(nzchar(trimws(ipc$fecha_corte))))
  if (!is.null(anios_req)) {
    falt <- setdiff(as.integer(anios_req), ipc$ANIO)
    if (length(falt) > 0L) {
      stop(sprintf("Años faltantes en tabla IPC: %s", paste(falt, collapse = ", ")), call. = FALSE)
    }
  }
  ipc
}

# ANTI-FUGA (DEC §7): estadísticos descriptivos de P1001A_TOTAL únicamente en Train (ANIO <= 2023)
interno_resumen_deflacion_14 <- function(con, anio_max_train = 2023L) {
  checkmate::assert_int(anio_max_train, upper = 2023L)
  tibble::as_tibble(DBI::dbGetQuery(con, sprintf(
    paste(
      "SELECT i.ANIO,",
      "  CAST(COUNT(*) AS INTEGER) AS n_filas,",
      "  MAX(m.deflactor_base_dic2021) AS deflactor_base_dic2021,",
      "  ROUND(median(i.P1001A_TOTAL), 4) AS mediana_nominal,",
      "  ROUND(median(o.P1001A_TOTAL), 4) AS mediana_real_dic2021,",
      "  ROUND(AVG(i.P1001A_TOTAL), 4) AS media_nominal,",
      "  ROUND(AVG(o.P1001A_TOTAL), 4) AS media_real_dic2021,",
      "  ROUND(MAX(i.P1001A_TOTAL), 4) AS max_nominal,",
      "  ROUND(MAX(o.P1001A_TOTAL), 4) AS max_real_dic2021",
      "FROM v_in i",
      "INNER JOIN v_out o ON i.ID_FILA_CULTIVO = o.ID_FILA_CULTIVO",
      "INNER JOIN v_ipc m ON i.ANIO = m.ANIO",
      "WHERE i.ANIO <= %d",
      "GROUP BY i.ANIO ORDER BY i.ANIO"
    ),
    as.integer(anio_max_train)
  )))
}

# Deflacta P1001A_TOTAL in-place a soles constantes dic. 2021 = 100 (DEC v1.2.2 §4.2-#27, §10-P1)
deflactar_p1001a_parquet <- function(ruta_parquet,
                                     ruta_ipc = "config/ipc_peru_2015_2025.csv",
                                     ruta_salida =
                                       "data/processed/ena_dataset_modelo_deflactado.parquet",
                                     cfg = NULL,
                                     raiz = here::here()) {
  checkmate::assert_string(ruta_parquet, min.chars = 1L)
  checkmate::assert_string(ruta_ipc, min.chars = 1L)
  checkmate::assert_string(ruta_salida, min.chars = 1L)

  if (is.null(cfg)) cfg <- leer_config(raiz = raiz)
  ruta_in_abs <- ruta_proyecto(ruta_parquet, raiz = raiz)
  checkmate::assert_file_exists(ruta_in_abs, access = "r")
  ruta_out_abs <- ruta_proyecto(ruta_salida, raiz = raiz)
  if (identical(as.character(fs::path_norm(ruta_in_abs)),
                as.character(fs::path_norm(ruta_out_abs)))) {
    stop("La ruta de salida deflactada debe diferir del parquet de entrada.", call. = FALSE)
  }

  anios_cfg <- if (!is.null(cfg$anios$estudio)) as.integer(unlist(cfg$anios$estudio)) else NULL
  ipc_df <- leer_ipc(ruta = ruta_ipc, anios_req = anios_cfg, raiz = raiz)

  con <- interno_duckdb_memoria(cfg)
  on.exit(cerrar_duckdb(con), add = TRUE)
  crear_vista_parquet(con, "v_in", ruta_in_abs)
  duckdb::duckdb_register(
    con, "v_ipc", as.data.frame(ipc_df[, c("ANIO", "deflactor_base_dic2021")]), overwrite = TRUE
  )
  on.exit(duckdb::duckdb_unregister(con, "v_ipc"), add = TRUE)

  cols_in <- DBI::dbListFields(con, "v_in")
  checkmate::assert_names(cols_in, must.include = c("ID_FILA_CULTIVO", "ANIO", "P1001A_TOTAL"))
  n_in <- as.integer(DBI::dbGetQuery(con, "SELECT COUNT(*) AS n FROM v_in")$n[[1L]])
  anios_sin_ipc <- DBI::dbGetQuery(con, paste(
    "SELECT DISTINCT p.ANIO FROM v_in p LEFT JOIN v_ipc i ON p.ANIO = i.ANIO",
    "WHERE i.ANIO IS NULL ORDER BY p.ANIO"
  ))$ANIO
  if (length(anios_sin_ipc) > 0L) {
    stop(sprintf("Años en parquet sin IPC: %s", paste(anios_sin_ipc, collapse = ", ")),
         call. = FALSE)
  }

  # SELECT * REPLACE preserva exactamente las demás columnas, tipos y orden sin tocar el objetivo
  consulta_out <- paste(
    "SELECT p.* REPLACE (p.P1001A_TOTAL / i.deflactor_base_dic2021 AS P1001A_TOTAL)",
    "FROM v_in p INNER JOIN v_ipc i ON p.ANIO = i.ANIO",
    "ORDER BY p.ID_FILA_CULTIVO"
  )
  copiar_a_parquet(con, consulta_out, ruta_out_abs)
  crear_vista_parquet(con, "v_out", ruta_out_abs)

  cols_out <- DBI::dbListFields(con, "v_out")
  n_out <- as.integer(DBI::dbGetQuery(con, "SELECT COUNT(*) AS n FROM v_out")$n[[1L]])
  chk_neg <- as.integer(DBI::dbGetQuery(
    con, "SELECT COUNT(*) AS n FROM v_out WHERE P1001A_TOTAL < 0"
  )$n[[1L]])
  if (!identical(cols_in, cols_out) || !identical(n_in, n_out) || chk_neg > 0L) {
    stop(sprintf("Contrato violado en etapa 14: n=%d vs %d, neg=%d", n_in, n_out, chk_neg),
         call. = FALSE)
  }

  logger::log_info("Etapa 14 OK (IPC dic 2021=100): filas={n_out}")
  list(ruta_salida = ruta_out_abs, n_filas = n_out)
}

# Exporta tabla resumen nominal vs real solo en Train (<= 2023) de forma autónoma (DEC §7)
exportar_resumen_deflacion <- function(ruta_parquet_nominal,
                                       ruta_parquet_deflactado,
                                       ruta_ipc = "config/ipc_peru_2015_2025.csv",
                                       ruta_out = NULL,
                                       cfg = NULL,
                                       raiz = here::here()) {
  checkmate::assert_string(ruta_parquet_nominal, min.chars = 1L)
  checkmate::assert_string(ruta_parquet_deflactado, min.chars = 1L)
  checkmate::assert_string(ruta_ipc, min.chars = 1L)
  checkmate::assert_string(ruta_out, min.chars = 1L, null.ok = TRUE)

  if (is.null(cfg)) cfg <- leer_config(raiz = raiz)
  anio_max <- if (!is.null(cfg$particion$principal$train)) {
    max(as.integer(unlist(cfg$particion$principal$train)))
  } else {
    2023L
  }
  checkmate::assert_int(anio_max, upper = 2023L)

  ipc_df <- leer_ipc(ruta = ruta_ipc, raiz = raiz)
  con <- interno_duckdb_memoria(cfg)
  on.exit(cerrar_duckdb(con), add = TRUE)
  crear_vista_parquet(con, "v_in", ruta_proyecto(ruta_parquet_nominal, raiz = raiz))
  crear_vista_parquet(con, "v_out", ruta_proyecto(ruta_parquet_deflactado, raiz = raiz))
  duckdb::duckdb_register(
    con, "v_ipc", as.data.frame(ipc_df[, c("ANIO", "deflactor_base_dic2021")]), overwrite = TRUE
  )
  on.exit(duckdb::duckdb_unregister(con, "v_ipc"), add = TRUE)

  resumen <- interno_resumen_deflacion_14(con, anio_max_train = anio_max)
  dest <- if (is.null(ruta_out)) {
    ruta_resultados("14_deflactar", "tablas", "resumen_deflacion_p1001a.csv", raiz = raiz)
  } else {
    d <- ruta_proyecto(ruta_out, raiz = raiz)
    asegurar_directorio(dirname(d))
    d
  }
  utils::write.csv(resumen, dest, row.names = FALSE)
  dest
}
