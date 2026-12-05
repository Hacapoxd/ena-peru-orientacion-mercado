# Armonización 4.3-B: llave UA, superficies y variables de nivel UA (SOLO LECTURA DuckDB)
# Solo define funciones (sin ejecución al hacer source).
# Referencias: DEC v1.1.2 (§2.1, §2.2, §4.1, §4.2, §6, §8)
# Correcciones: CORR-04, CORR-05, CORR-07, CORR-08, CORR-09, CORR-10, CORR-12, CORR-14

# --- Helpers SQL internos y ejecucion de scripts SQL (01-04; 05 -> 4.3-C) ----

sql_join_llave_ua <- function(a, b) {
  cols <- c("ANIO", "CCDD", "CCPP", "CCDI", "UPM", "ID_UA", "UA")
  paste(sprintf("%s.%s = %s.%s", a, cols, b, cols), collapse = " AND ")
}

ejecutar_sql_archivo <- function(con, ruta_sql) {
  checkmate::assert_file_exists(ruta_sql, access = "r")
  lineas <- readLines(ruta_sql, warn = FALSE, encoding = "UTF-8")
  sin_com <- trimws(sub("--.*$", "", lineas))
  texto <- paste(sin_com[nzchar(sin_com)], collapse = "\n")
  sentencias <- trimws(strsplit(texto, ";", fixed = TRUE)[[1L]])
  sentencias <- sentencias[nzchar(sentencias)]
  for (stmt in sentencias) {
    DBI::dbExecute(con, stmt)
  }
  invisible(length(sentencias))
}

cargar_vistas_armonizacion <- function(con,
                                       raiz = here::here(),
                                       archivos_sql = c(
                                         "01_llave_ua.sql",
                                         "02_superficies_ua.sql",
                                         "03_variables_ua.sql",
                                         "04_superficie_cultivo.sql"
                                       )) {
  checkmate::assert_character(archivos_sql, min.len = 1L, any.missing = FALSE)
  for (arch in archivos_sql) {
    ejecutar_sql_archivo(con, ruta_proyecto("sql", arch, raiz = raiz))
  }
  invisible(archivos_sql)
}

# --- Auditoría de conflictos intra-UA y contrastes CORR-04/05/07/12 ----------

# Verifica 0 conflictos entre filas de una misma UA en variables no agregadas (DEC §4)
auditar_conflictos_ua <- function(con) {
  exprs_ua <- c(
    p104_ofi = "CASE WHEN ANIO NOT IN (2015, 2018) THEN TRY_CAST(P104_SUP_ha AS DOUBLE) END",
    p146_ha = "CASE WHEN ANIO >= 2023 THEN TRY_CAST(P146_SUP_ha AS DOUBLE) END",
    num_parcelas = paste(
      "CASE WHEN ANIO = 2018 THEN TRY_CAST(ROUND(TRY_CAST(P1201 AS DOUBLE)) AS INTEGER)",
      "WHEN ANIO >= 2023 THEN TRY_CAST(ROUND(TRY_CAST(P102 AS DOUBLE)) AS INTEGER)",
      "ELSE TRY_CAST(ROUND(TRY_CAST(P103 AS DOUBLE)) AS INTEGER) END"
    ),
    equiv_p104_2015 = paste(
      "CASE WHEN ANIO = 2015 AND P104_EQUIV_1 IS NOT NULL",
      "THEN TRY_CAST(P104_EQUIV_1 AS DOUBLE)",
      "+ COALESCE(TRY_CAST(P104_EQUIV_2 AS DOUBLE), 0.0) / 10000.0 END"
    ),
    equiv_p1202_1522 = paste(
      "CASE WHEN ANIO <= 2022 AND P1202_EQUIV_1 IS NOT NULL",
      "THEN TRY_CAST(P1202_EQUIV_1 AS DOUBLE)",
      "+ COALESCE(TRY_CAST(P1202_EQUIV_2 AS DOUBLE), 0.0) / 10000.0 END"
    ),
    p301a_3 = "P301A_3", p701 = "P701", p704 = "P704", p707_1 = "P707_1",
    p801 = "P801", p901 = "P901", p905 = "P905", p101 = "P101", region = "REGION",
    p1001a_total = "TRY_CAST(P1001A_TOTAL AS DOUBLE)"
  )
  nms <- names(exprs_ua)
  sel_dist <- paste(sprintf("COUNT(DISTINCT %s) AS d_%s", exprs_ua, nms), collapse = ",\n    ")
  sel_conf <- paste(
    sprintf("SUM(CASE WHEN d_%s > 1 THEN 1 ELSE 0 END) AS %s", nms, nms),
    collapse = ",\n  "
  )
  sql <- sprintf(
    paste(
      "WITH base AS (SELECT f.* FROM v_ena_f1_f3 f INNER JOIN v_uas_universo u ON %s),",
      "por_ua AS (SELECT ANIO, CCDD, CCPP, CCDI, UPM, ID_UA, UA, %s",
      "  FROM base GROUP BY ANIO, CCDD, CCPP, CCDI, UPM, ID_UA, UA)",
      "SELECT %s FROM por_ua",
      sep = "\n"
    ),
    sql_join_llave_ua("f", "u"), sel_dist, sel_conf
  )
  fila <- DBI::dbGetQuery(con, sql)
  tibble::tibble(
    variable = names(fila),
    n_uas_con_conflicto = as.integer(unlist(fila[1L, ], use.names = FALSE))
  )
}

# Contrastes normativos: CORR-07 (C09>50), CORR-04 (2015), CORR-05 (P1215A_1), CORR-12 (2018)
auditar_correcciones_43b <- function(con) {
  c09_anio <- tibble::as_tibble(DBI::dbGetQuery(con, paste(
    "SELECT ANIO, COUNT(*) AS n_uas,",
    "  SUM(CASE WHEN C09 IS NULL THEN 1 ELSE 0 END) AS uas_c09_nulo,",
    "  SUM(CASE WHEN C09 > 50.0 THEN 1 ELSE 0 END) AS uas_c09_gt50",
    "FROM v_tabla_ua GROUP BY ANIO ORDER BY ANIO"
  )))

  # CORR-04: contraste contra mezcla fila-a-fila P104+P1202 (R/01 legado) en 2015
  corr04_2015 <- tibble::as_tibble(DBI::dbGetQuery(con, sprintf(
    paste(
      "WITH legado15 AS (",
      "  SELECT ANIO, CCDD, CCPP, CCDI, UPM, ID_UA, UA,",
      "    MAX((TRY_CAST(COALESCE(P104_SUP_1, P1202_ENT) AS DOUBLE)",
      "      + COALESCE(TRY_CAST(COALESCE(P104_SUP_2, P1202_DEC) AS DOUBLE), 0.0) / 1000.0)",
      "      * (TRY_CAST(COALESCE(P104_EQUIV_1, P1202_EQUIV_1) AS DOUBLE)",
      "      + COALESCE(TRY_CAST(COALESCE(P104_EQUIV_2, P1202_EQUIV_2) AS DOUBLE), 0.0) / 10000.0)",
      "    ) AS p104_legado,",
      "    MAX(TRY_CAST(COALESCE(P104_EQUIV_1, P1202_EQUIV_1) AS DOUBLE)",
      "      + COALESCE(TRY_CAST(COALESCE(P104_EQUIV_2, P1202_EQUIV_2) AS DOUBLE), 0.0) / 10000.0",
      "    ) AS eq_legado",
      "  FROM v_ena_f1_f3 WHERE ANIO = 2015",
      "  GROUP BY ANIO, CCDD, CCPP, CCDI, UPM, ID_UA, UA",
      ") SELECT COUNT(*) AS n_filas_cultivo_2015,",
      "  SUM(CASE WHEN ABS(l.p104_legado - s.P104_SUP_ha) > 0.01",
      "    THEN 1 ELSE 0 END) AS filas_p104_distorsionadas,",
      "  SUM(CASE WHEN ABS(l.eq_legado - s.EQUIV_P104_2015) > 1e-6",
      "    THEN 1 ELSE 0 END) AS filas_p217_distorsionadas,",
      "  COUNT(DISTINCT CASE WHEN ABS(l.eq_legado - s.EQUIV_P104_2015) > 1e-6",
      "    THEN CONCAT_WS('|', c.CCDD, c.CCPP, c.CCDI, c.UPM, c.ID_UA, c.UA) END)",
      "    AS uas_p217_distorsionadas",
      "FROM v_cultivos_f1_f5 c",
      "LEFT JOIN v_superficies_ua s ON %s",
      "LEFT JOIN legado15 l ON %s",
      "WHERE c.ANIO = 2015",
      sep = "\n"
    ),
    sql_join_llave_ua("c", "s"), sql_join_llave_ua("c", "l")
  )))

  # CORR-12: filas anuladas por P217 > 10 * P104 (solo 2018) y < 0.0001
  corr12 <- tibble::as_tibble(DBI::dbGetQuery(con, paste(
    "SELECT ANIO, COUNT(*) AS n_filas_cultivo,",
    "  SUM(CASE WHEN flag_p217_lt_00001 THEN 1 ELSE 0 END) AS filas_p217_lt_00001,",
    "  SUM(CASE WHEN flag_p217_corr12 THEN 1 ELSE 0 END) AS filas_p217_corr12,",
    "  SUM(CASE WHEN P217_SUP_ha IS NULL THEN 1 ELSE 0 END) AS filas_p217_na",
    "FROM v_superficie_cultivo GROUP BY ANIO ORDER BY ANIO"
  )))

  # CORR-05: confirmar ausencia fisica de P1215A_1 en ena_raw
  list(
    c09_por_anio = c09_anio,
    corr04_2015 = corr04_2015,
    corr05_p1215a1_ausente = !("P1215A_1" %in% DBI::dbListFields(con, "ena_raw")),
    corr12_por_anio = corr12
  )
}

# --- Validaciones obligatorias (reutiliza R/utils_validacion.R) --------------

validar_tablas_armonizadas <- function(con, ua_df, n_uas_univ, n_cult_antes,
                                       n_cult_despues, cfg) {
  llave_ua <- as.character(unlist(cfg$llave_ua))
  validar_conteo_filas(ua_df, exacto = as.integer(n_uas_univ), detener = TRUE)
  validar_llaves_unicas(ua_df, llave_ua, permitir_na_llave = FALSE, detener = TRUE)

  if (!identical(as.integer(n_cult_antes), as.integer(n_cult_despues))) {
    stop(sprintf(
      "El join modifico el numero de filas-cultivo: antes=%d, despues=%d",
      as.integer(n_cult_antes), as.integer(n_cult_despues)
    ), call. = FALSE)
  }

  conflictos <- auditar_conflictos_ua(con)
  if (any(conflictos$n_uas_con_conflicto > 0L)) {
    mal <- conflictos$variable[conflictos$n_uas_con_conflicto > 0L]
    stop(sprintf("Conflictos intra-UA detectados en: %s", paste(mal, collapse = ", ")),
         call. = FALSE)
  }

  # Dominios y NA estructurales en tabla UA (DEC §4.1 y §4.2)
  validar_rango(ua_df, "P104_SUP_ha", min = 0, permitir_na = FALSE, detener = TRUE)
  validar_rango(ua_df, "NUM_PARCELAS", min = 1, max = 500, permitir_na = FALSE, detener = TRUE)
  validar_valores_permitidos(ua_df, "P111_1", valores = c(0L, 1L),
                             permitir_na = FALSE, detener = TRUE)
  validar_rango(ua_df, "C09", min = 0, permitir_na = TRUE, detener = TRUE)
  for (col_bin in c("P301A_3", "P701", "P704", "P801", "P707_1")) {
    validar_valores_permitidos(ua_df, col_bin, valores = c(1L, 2L),
                               permitir_na = FALSE, detener = TRUE)
  }
  for (col_21 in c("P901", "P905")) {
    validar_valores_permitidos(ua_df, col_21, valores = c(1L, 2L),
                               permitir_na = TRUE, detener = TRUE)
    validar_na_por_anio(ua_df, col_21, max_pct_na = 0, anios_na_estructural = 2021L,
                        detener = TRUE)
  }
  validar_rango(ua_df, "P101", min = 0, max = 89, permitir_na = TRUE, detener = TRUE)
  validar_na_por_anio(ua_df, "P101", max_pct_na = 0.01,
                      anios_na_estructural = c(2018L, 2021L), detener = TRUE)
  validar_valores_permitidos(ua_df, "REGION", valores = c(1L, 2L, 3L),
                             permitir_na = FALSE, detener = TRUE)
  validar_valores_permitidos(ua_df, "CCDD", valores = sprintf("%02d", 1:25),
                             permitir_na = FALSE, detener = TRUE)
  validar_rango(ua_df, "P1001A_TOTAL", min = 0, permitir_na = FALSE, detener = TRUE)

  # Validar P217_SUP_ha >= 0.0001 en DuckDB
  n_p217_inv <- DBI::dbGetQuery(
    con, "SELECT COUNT(*) AS n FROM v_superficie_cultivo WHERE P217_SUP_ha < 0.0001"
  )$n
  if (as.integer(n_p217_inv) > 0L) {
    stop(sprintf("P217_SUP_ha tiene %d valores < 0.0001", as.integer(n_p217_inv)), call. = FALSE)
  }
  conflictos
}

exportar_parquet_vista <- function(con, vista, ruta_parquet, compresion = "ZSTD") {
  checkmate::assert_string(vista, min.chars = 1L)
  checkmate::assert_string(ruta_parquet, min.chars = 1L)
  asegurar_directorio(dirname(ruta_parquet))
  sql <- sprintf(
    "COPY (SELECT * FROM %s) TO '%s' (FORMAT PARQUET, COMPRESSION '%s')",
    as.character(DBI::dbQuoteIdentifier(con, vista)),
    interno_escapar_sql(ruta_parquet),
    compresion
  )
  DBI::dbExecute(con, sql)
  invisible(as.character(fs::path_norm(ruta_parquet)))
}

# --- Orquestador principal (Paso 4.3-B, estrictamente read_only = TRUE) ------

exportar_salidas_armonizacion <- function(con, conflictos, contrastes, cfg,
                                          dir_parquet, dir_resultados, raiz) {
  dir_pq <- if (is.null(dir_parquet)) {
    ruta_proyecto(cfg$rutas$processed, "armonizado", raiz = raiz)
  } else {
    ruta_proyecto(dir_parquet, raiz = raiz)
  }
  dir_res <- if (is.null(dir_resultados)) {
    ruta_resultados("11_armonizar", raiz = raiz)
  } else {
    asegurar_directorio(ruta_proyecto(dir_resultados, raiz = raiz))
  }
  tablas_csv <- list(
    validacion_conflictos_ua.csv = conflictos,
    contraste_c09_por_anio.csv = contrastes$c09_por_anio,
    contraste_corr04_2015.csv = contrastes$corr04_2015,
    contraste_corr12_p217.csv = contrastes$corr12_por_anio
  )
  for (nm in names(tablas_csv)) {
    utils::write.csv(tablas_csv[[nm]], file.path(dir_res, nm), row.names = FALSE)
  }
  list(
    ua_parquet = exportar_parquet_vista(
      con, "v_tabla_ua", file.path(dir_pq, "ua_armonizado.parquet")
    ),
    cultivos_sup_parquet = exportar_parquet_vista(
      con, "v_superficie_cultivo", file.path(dir_pq, "cultivos_superficie_armonizado.parquet")
    ),
    dir_resultados = dir_res
  )
}

ejecutar_armonizacion_ua <- function(cfg = NULL, ruta_db = NULL, dir_parquet = NULL,
                                     dir_resultados = NULL, raiz = here::here(),
                                     exportar = TRUE, validar = TRUE) {
  t0 <- proc.time()[["elapsed"]]
  if (is.null(cfg)) cfg <- leer_config(raiz = raiz)
  checkmate::assert_list(cfg)
  checkmate::assert_flag(exportar)
  checkmate::assert_flag(validar)

  con <- abrir_duckdb(ruta_db = ruta_db, read_only = TRUE, cfg = cfg, raiz = raiz)
  on.exit(cerrar_duckdb(con), add = TRUE)
  DBI::dbExecute(con, "SET preserve_insertion_order = false")
  cargar_vistas_armonizacion(con, raiz = raiz)

  contar <- function(v) as.integer(DBI::dbGetQuery(con, paste("SELECT COUNT(*) AS n FROM", v))$n)
  n_uas_univ <- contar("v_uas_universo")
  n_cult_antes <- contar("v_cultivos_f1_f5")
  n_cult_despues <- contar("v_superficie_cultivo")
  ua_df <- tibble::as_tibble(DBI::dbGetQuery(con, "SELECT * FROM v_tabla_ua"))

  conflictos <- if (validar) {
    validar_tablas_armonizadas(con, ua_df, n_uas_univ, n_cult_antes, n_cult_despues, cfg)
  } else {
    auditar_conflictos_ua(con)
  }
  contrastes <- auditar_correcciones_43b(con)
  rutas_out <- if (exportar) {
    exportar_salidas_armonizacion(
      con, conflictos, contrastes, cfg, dir_parquet, dir_resultados, raiz
    )
  } else {
    list()
  }

  list(
    n_uas_universo = n_uas_univ, n_uas_tabla = nrow(ua_df),
    n_cultivos_antes = n_cult_antes, n_cultivos_despues = n_cult_despues,
    conflictos = conflictos, contrastes = contrastes,
    rutas = rutas_out, segundos = proc.time()[["elapsed"]] - t0
  )
}
