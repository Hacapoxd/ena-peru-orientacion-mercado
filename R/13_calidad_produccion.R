# Etapa 13 (Paso 4.5): Reglas de calidad de P217_SUP_ha (R-A) y PRODUCCION_KG (R-B)
# Referencias: docs/DECISIONES_VARIABLES_ENA.md v1.2 (§4.2-#25, §4.2-#26, §8-#12, §10-P2)
# ANTI-FUGA: medianas solo con ANIO <= 2023; nunca lee ni calcula nada sobre la variable objetivo.

leer_calidad <- function(ruta = "config/calidad.yml", raiz = here::here()) {
  checkmate::assert_string(ruta, min.chars = 1L)
  ruta_abs <- ruta_proyecto(ruta, raiz = raiz)
  checkmate::assert_file_exists(ruta_abs, access = "r")
  cal <- yaml::read_yaml(ruta_abs)
  checkmate::assert_list(cal)
  checkmate::assert_names(names(cal), must.include = c("reglas", "rutas"))
  reg <- cal$reglas
  checkmate::assert_number(reg$k_p217_p104, lower = 0, finite = TRUE)
  checkmate::assert_number(reg$k_mediana, lower = 0, finite = TRUE)
  checkmate::assert_number(reg$tope_rend_kg_ha, lower = 0, finite = TRUE)
  checkmate::assert_count(reg$n_min_cultivo, positive = TRUE)
  checkmate::assert_int(reg$anio_max_referencia, upper = 2023L)
  checkmate::assert_names(
    names(cal$rutas),
    must.include = c("parquet_entrada", "parquet_salida", "medianas_csv", "conteos_csv")
  )
  cal
}

# Calcula medianas de rendimiento (kg/ha) sin ponderar solo con ANIO <= 2023 tras R-A
# Referencias: DEC v1.2 §4.2-#25 (R-A), §4.2-#26 (R-B, n >= 50, median() de DuckDB)
calcular_medianas_rendimiento <- function(ruta_parquet, cal, cfg = NULL,
                                          ruta_csv = NULL, raiz = here::here()) {
  checkmate::assert_string(ruta_parquet, min.chars = 1L)
  checkmate::assert_file_exists(ruta_parquet, access = "r")
  checkmate::assert_list(cal)
  if (is.null(cfg)) cfg <- leer_config(raiz = raiz)

  reg <- cal$reglas
  con <- interno_duckdb_memoria(cfg)
  on.exit(cerrar_duckdb(con), add = TRUE)

  # ANTI-FUGA: solo columnas necesarias y ANIO <= anio_max_referencia (2023)
  sql <- sprintf(
    paste(
      "WITH base AS (",
      "  SELECT P204_COD, P204_NOM, ANIO, P217_SUP_ha, P104_SUP_ha, PRODUCCION_KG",
      "  FROM read_parquet('%s')",
      "  WHERE ANIO <= %d",
      "), con_ra AS (",
      "  SELECT P204_COD, P204_NOM, PRODUCCION_KG,",
      "    CASE",
      "      WHEN P217_SUP_ha IS NOT NULL AND P104_SUP_ha IS NOT NULL",
      "        AND P217_SUP_ha > %.15g * P104_SUP_ha THEN NULL",
      "      ELSE P217_SUP_ha",
      "    END AS p217_corr",
      "  FROM base",
      "), con_rend AS (",
      "  SELECT P204_COD, P204_NOM,",
      "    CASE WHEN p217_corr > 0 AND PRODUCCION_KG IS NOT NULL",
      "      THEN PRODUCCION_KG / p217_corr END AS rend",
      "  FROM con_ra",
      "), nom_moda AS (",
      "  SELECT P204_COD, P204_NOM,",
      "    ROW_NUMBER() OVER (PARTITION BY P204_COD ORDER BY COUNT(*) DESC, P204_NOM ASC) AS rn",
      "  FROM con_rend GROUP BY P204_COD, P204_NOM",
      ")",
      "SELECT r.P204_COD, m.P204_NOM,",
      "  CAST(COUNT(r.rend) AS INTEGER) AS n,",
      "  median(r.rend) AS mediana",
      "FROM con_rend r",
      "INNER JOIN nom_moda m ON r.P204_COD = m.P204_COD AND m.rn = 1",
      "GROUP BY r.P204_COD, m.P204_NOM",
      "HAVING COUNT(r.rend) >= %d",
      "ORDER BY n DESC, r.P204_COD ASC"
    ),
    interno_escapar_sql(ruta_parquet),
    as.integer(reg$anio_max_referencia),
    as.numeric(reg$k_p217_p104),
    as.integer(reg$n_min_cultivo)
  )
  med <- tibble::as_tibble(DBI::dbGetQuery(con, sql))
  n_min <- reg$n_min_cultivo
  anio_mx <- reg$anio_max_referencia
  logger::log_info("Etapa 13 medianas: {nrow(med)} cultivos (n>={n_min}, ANIO<={anio_mx})")
  if (!is.null(ruta_csv)) {
    dest <- ruta_proyecto(ruta_csv, raiz = raiz)
    asegurar_directorio(dirname(dest))
    utils::write.csv(med, dest, row.names = FALSE)
  }
  med
}

interno_cargar_medianas_13 <- function(medianas, raiz) {
  if (is.character(medianas)) {
    ruta_m <- ruta_proyecto(medianas[[1L]], raiz = raiz)
    checkmate::assert_file_exists(ruta_m, access = "r")
    med <- tibble::as_tibble(utils::read.csv(
      ruta_m, stringsAsFactors = FALSE,
      colClasses = c(P204_COD = "character", P204_NOM = "character",
                     n = "integer", mediana = "numeric")
    ))
  } else {
    checkmate::assert_data_frame(medianas)
    med <- tibble::as_tibble(medianas)
  }
  checkmate::assert_names(names(med), must.include = c("P204_COD", "mediana"))
  med$P204_COD <- as.character(med$P204_COD)
  med$mediana <- as.numeric(med$mediana)
  med[, c("P204_COD", "mediana"), drop = FALSE]
}

interno_contar_reglas_13 <- function(con) {
  tibble::as_tibble(DBI::dbGetQuery(con, paste(
    "SELECT ANIO, CAST(COUNT(*) AS INTEGER) AS n_filas,",
    "  CAST(SUM(CASE WHEN flag_ra THEN 1 ELSE 0 END) AS INTEGER) AS n_ra_p217,",
    "  CAST(SUM(CASE WHEN flag_rb_tope OR flag_rb_20x THEN 1 ELSE 0 END) AS INTEGER)",
    "    AS n_rb_total,",
    "  CAST(SUM(CASE WHEN flag_rb_tope THEN 1 ELSE 0 END) AS INTEGER) AS n_rb_tope,",
    "  CAST(SUM(CASE WHEN flag_rb_20x THEN 1 ELSE 0 END) AS INTEGER) AS n_rb_20x,",
    "  CAST(SUM(CASE WHEN flag_rb_tope AND flag_rb_20x THEN 1 ELSE 0 END) AS INTEGER)",
    "    AS n_rb_ambos",
    "FROM v_corr GROUP BY ANIO ORDER BY ANIO"
  )))
}

# Aplica R-A y luego R-B sobre el parquet usando SELECT * REPLACE sin alterar otras columnas
# Referencias: DEC v1.2 §4.2-#25 (R-A), §4.2-#26 (R-B); preserva orden y conteo exacto
aplicar_reglas_calidad <- function(ruta_parquet, medianas, cal, ruta_salida = NULL,
                                   cfg = NULL, ruta_conteos = NULL, raiz = here::here()) {
  checkmate::assert_string(ruta_parquet, min.chars = 1L)
  checkmate::assert_file_exists(ruta_parquet, access = "r")
  checkmate::assert_list(cal)
  if (is.null(cfg)) cfg <- leer_config(raiz = raiz)

  reg <- cal$reglas
  med_df <- interno_cargar_medianas_13(medianas, raiz)
  con <- interno_duckdb_memoria(cfg)
  on.exit(cerrar_duckdb(con), add = TRUE)

  DBI::dbExecute(con, sprintf(
    "CREATE TEMP VIEW v_in AS SELECT * FROM read_parquet('%s')",
    interno_escapar_sql(ruta_parquet)
  ))
  duckdb::duckdb_register(con, "v_med", as.data.frame(med_df), overwrite = TRUE)
  on.exit(duckdb::duckdb_unregister(con, "v_med"), add = TRUE)

  # Vista de correcciones (solo columnas de R-A/R-B; nunca proyecta la variable objetivo)
  DBI::dbExecute(con, sprintf(
    paste(
      "CREATE TEMP VIEW v_corr AS",
      "WITH paso_ra AS (",
      "  SELECT p.ID_FILA_CULTIVO, p.ANIO, p.P217_SUP_ha, p.P104_SUP_ha, p.PRODUCCION_KG,",
      "    m.mediana,",
      "    CASE",
      "      WHEN p.P217_SUP_ha IS NOT NULL AND p.P104_SUP_ha IS NOT NULL",
      "        AND p.P217_SUP_ha > %.15g * p.P104_SUP_ha THEN NULL",
      "      ELSE p.P217_SUP_ha",
      "    END AS p217_new",
      "  FROM v_in p",
      "  LEFT JOIN v_med m ON p.P204_COD = m.P204_COD",
      "), paso_rb AS (",
      "  SELECT ID_FILA_CULTIVO, ANIO, P217_SUP_ha, PRODUCCION_KG, p217_new, mediana,",
      "    (P217_SUP_ha IS NOT NULL AND p217_new IS NULL) AS flag_ra,",
      "    CASE WHEN p217_new > 0 AND PRODUCCION_KG IS NOT NULL",
      "      THEN PRODUCCION_KG / p217_new END AS rend",
      "  FROM paso_ra",
      ")",
      "SELECT ID_FILA_CULTIVO, ANIO, p217_new, flag_ra,",
      "  (rend IS NOT NULL AND rend > %.15g) AS flag_rb_tope,",
      "  (rend IS NOT NULL AND mediana IS NOT NULL AND rend >= %.15g * mediana) AS flag_rb_20x,",
      "  CASE",
      "    WHEN (rend IS NOT NULL AND rend > %.15g)",
      "      OR (rend IS NOT NULL AND mediana IS NOT NULL AND rend >= %.15g * mediana) THEN NULL",
      "    ELSE PRODUCCION_KG",
      "  END AS prod_new",
      "FROM paso_rb"
    ),
    as.numeric(reg$k_p217_p104),
    as.numeric(reg$tope_rend_kg_ha),
    as.numeric(reg$k_mediana),
    as.numeric(reg$tope_rend_kg_ha),
    as.numeric(reg$k_mediana)
  ))

  conteos <- interno_contar_reglas_13(con)
  if (!is.null(ruta_conteos)) {
    dest_c <- ruta_proyecto(ruta_conteos, raiz = raiz)
    asegurar_directorio(dirname(dest_c))
    utils::write.csv(conteos, dest_c, row.names = FALSE)
  }

  ruta_out_abs <- NULL
  if (!is.null(ruta_salida)) {
    cols_in <- DBI::dbListFields(con, "v_in")
    n_in <- as.integer(DBI::dbGetQuery(con, "SELECT COUNT(*) AS n FROM v_in")$n[[1L]])
    ruta_out_abs <- ruta_proyecto(ruta_salida, raiz = raiz)
    asegurar_directorio(dirname(ruta_out_abs))
    # SELECT * REPLACE preserva todas las demás columnas, tipos y orden sin tocar el objetivo
    DBI::dbExecute(con, sprintf(
      paste(
        "COPY (",
        "  SELECT p.* REPLACE (c.p217_new AS P217_SUP_ha, c.prod_new AS PRODUCCION_KG)",
        "  FROM v_in p INNER JOIN v_corr c ON p.ID_FILA_CULTIVO = c.ID_FILA_CULTIVO",
        "  ORDER BY p.ID_FILA_CULTIVO",
        ") TO '%s' (FORMAT PARQUET, COMPRESSION 'ZSTD')"
      ),
      interno_escapar_sql(ruta_out_abs)
    ))
    DBI::dbExecute(con, sprintf(
      "CREATE TEMP VIEW v_out AS SELECT * FROM read_parquet('%s')",
      interno_escapar_sql(ruta_out_abs)
    ))
    cols_out <- DBI::dbListFields(con, "v_out")
    n_out <- as.integer(DBI::dbGetQuery(con, "SELECT COUNT(*) AS n FROM v_out")$n[[1L]])
    if (!identical(cols_in, cols_out) || !identical(n_in, n_out)) {
      stop(sprintf("Contrato violado en etapa 13: n=%d vs %d", n_in, n_out), call. = FALSE)
    }
    logger::log_info(
      "Etapa 13 OK: filas={n_out}, ra={sum(conteos$n_ra_p217)}, rb={sum(conteos$n_rb_total)}"
    )
  }
  list(ruta_salida = ruta_out_abs, conteos = conteos)
}
