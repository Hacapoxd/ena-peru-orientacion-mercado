# Etapa 12 (Paso 4.4): Población de estudio (F1-F6) y dataset del modelo
# Lee data/processed/ena_armonizado.duckdb en read_only = TRUE; nunca escribe en DuckDB.
# Referencias: DEC v1.1.2 (§2.1, §2.2, §3-§6), CONTEXTO §7.1; CORR-01, CORR-09, CORR-14
# ANTI-FUGA: nunca calcula distribución, media ni conteos por clase del objetivo en 2024-2025.

interno_detectar_prohibidas <- function(cols, prohib_exactas, prohib_regex) {
  ex <- intersect(cols, prohib_exactas)
  rx <- cols[vapply(cols, function(cc) {
    any(vapply(prohib_regex, function(p) grepl(p, cc), logical(1L)))
  }, logical(1L))]
  unique(c(ex, rx))
}

interno_ctx_12 <- function(cfg, vars_cfg, ruta_db_armonizado, raiz) {
  if (is.null(cfg)) cfg <- leer_config(raiz = raiz)
  if (is.null(vars_cfg)) vars_cfg <- leer_variables(raiz = raiz)
  espec <- especificar_columnas_modelo(cfg, vars_cfg)
  ruta_arm <- ruta_proyecto(
    if (is.null(ruta_db_armonizado)) cfg$rutas$duckdb_armonizado else ruta_db_armonizado,
    raiz = raiz
  )
  list(cfg = cfg, vars_cfg = vars_cfg, espec = espec, ruta_arm = ruta_arm)
}

interno_resolver_csv_12 <- function(ruta_out, archivo, raiz) {
  if (is.null(ruta_out)) return(ruta_resultados("12_poblacion", "tablas", archivo, raiz = raiz))
  dest <- ruta_proyecto(ruta_out, raiz = raiz)
  asegurar_directorio(dirname(dest))
  dest
}

interno_abrir_vista_parquet <- function(ruta_parquet, cfg) {
  checkmate::assert_file_exists(ruta_parquet, access = "r")
  con <- interno_duckdb_memoria(cfg)
  DBI::dbExecute(con, sprintf(
    "CREATE TEMP VIEW v_modelo AS SELECT * FROM read_parquet('%s')",
    interno_escapar_sql(ruta_parquet)
  ))
  con
}

interno_agregar_regla_dominio <- function(agente, spec) {
  col <- spec$nombre
  vv <- spec$valores_validos
  if (!is.list(vv)) {
    return(pointblank::col_vals_in_set(agente, tidyselect::all_of(col), set = c(unlist(vv), NA)))
  }
  mn <- if (!is.null(vv$min)) as.numeric(vv$min) else -Inf
  mx <- if (!is.null(vv$max)) as.numeric(vv$max) else Inf
  exc <- isTRUE(vv$exclusivo_min)
  if (is.finite(mn) && is.finite(mx)) {
    return(pointblank::col_vals_between(
      agente, tidyselect::all_of(col), mn, mx, c(!exc, TRUE), na_pass = TRUE
    ))
  }
  if (is.finite(mn)) {
    fn <- if (exc) pointblank::col_vals_gt else pointblank::col_vals_gte
    return(fn(agente, tidyselect::all_of(col), mn, na_pass = TRUE))
  }
  if (is.finite(mx)) {
    return(pointblank::col_vals_lte(agente, tidyselect::all_of(col), mx, na_pass = TRUE))
  }
  agente
}

# Especificación de columnas y prohibidas desde config/variables.yml y config.yml (DEC §4, §5)
especificar_columnas_modelo <- function(cfg, vars_cfg) {
  checkmate::assert_list(cfg)
  checkmate::assert_list(vars_cfg)
  objetivo <- as.character(vars_cfg$objetivo$nombre)[[1L]]
  ex_ante <- obtener_nombres_predictoras(vars_cfg, "ex_ante")
  completo <- obtener_nombres_predictoras(vars_cfg, "completo")
  diseno <- vapply(vars_cfg$diseno_muestral, function(x) as.character(x$nombre), character(1L))
  llave_ua <- as.character(unlist(cfg$llave_ua))
  id_fila <- as.character(cfg$poblacion$id_fila_cultivo)[[1L]]
  meta_cult <- as.character(unlist(cfg$poblacion$metadatos_cultivo))

  # DEC §5: prohibidas desde vars_cfg$excluidas (ANIO se conserva por partición temporal)
  excl <- setdiff(
    vapply(vars_cfg$excluidas, function(x) as.character(x$nombre), character(1L)), "ANIO"
  )
  com <- grepl("*", excl, fixed = TRUE)
  prohib_ex <- excl[!com]
  prohib_rx <- paste0("^", gsub("*", ".*", excl[com], fixed = TRUE), "$")

  cols_salida <- unique(c(
    id_fila, llave_ua, meta_cult, diseno, objetivo, ex_ante, setdiff(completo, ex_ante)
  ))
  viol <- interno_detectar_prohibidas(cols_salida, prohib_ex, prohib_rx)
  if (length(viol) > 0L) {
    stop(sprintf("Columnas prohibidas en salida: %s", paste(viol, collapse = ", ")), call. = FALSE)
  }
  list(
    cols_salida = cols_salida, objetivo = objetivo, ex_ante = ex_ante, completo = completo,
    diseno = diseno, llave_ua = llave_ua, id_fila = id_fila, metadatos_cultivo = meta_cult,
    prohibidas_exactas = prohib_ex, prohibidas_regex = prohib_rx
  )
}

# Verifica F1-F5 como invariantes sin duplicar SQL de 4.3 (DEC §2.1, CORR-01, CORR-09, CORR-14)
verificar_invariantes_f1_f5 <- function(con, cfg, espec, tabla = "cultivo_armonizado") {
  cols_tb <- DBI::dbListFields(con, tabla)
  col_corte <- as.character(cfg$poblacion$variable_corte)[[1L]]
  falt <- setdiff(c(espec$cols_salida, col_corte), cols_tb)
  if (length(falt) > 0L) {
    stop(sprintf("Columnas faltantes en '%s': %s", tabla, paste(falt, collapse = ", ")),
         call. = FALSE)
  }
  indeb <- intersect(c("CODIGO", "RESFIN", "ESTRATO", "P219_EQUIV_KG", "P1206"), cols_tb)
  if (length(indeb) > 0L) {
    stop(sprintf("Columnas prohibidas en '%s': %s", tabla, paste(indeb, collapse = ", ")),
         call. = FALSE)
  }
  anios_sql <- paste(as.integer(unlist(cfg$anios$estudio)), collapse = ", ")
  tipos_sql <- paste(as.integer(unlist(cfg$poblacion$p204_tipo_validos)), collapse = ", ")
  qobj <- as.character(DBI::dbQuoteIdentifier(con, espec$objetivo))
  qtab <- as.character(DBI::dbQuoteIdentifier(con, tabla))

  chk <- DBI::dbGetQuery(con, sprintf(
    paste(
      "SELECT COUNT(*) AS n_total,",
      "  SUM(CASE WHEN ANIO IS NULL OR ANIO NOT IN (%s) THEN 1 ELSE 0 END) AS viol_f1,",
      "  SUM(CASE WHEN P204_TIPO IS NULL OR P204_TIPO NOT IN (%s)",
      "    OR P208 IS NULL OR P212 IS NULL THEN 1 ELSE 0 END) AS viol_f4,",
      "  SUM(CASE WHEN %s IS NULL THEN 1 ELSE 0 END) AS n_f5_na FROM %s"
    ),
    anios_sql, tipos_sql, qobj, qtab
  ))
  if (as.integer(chk$viol_f1) > 0L) {
    stop(sprintf("Invariante F1 violada: %d filas.", as.integer(chk$viol_f1)), call. = FALSE)
  }
  if (as.integer(chk$viol_f4) > 0L) {
    stop(sprintf("Invariante F4 violada: %d filas.", as.integer(chk$viol_f4)), call. = FALSE)
  }
  chk
}

# Cláusula F5 + F6 sin redondeos: COALESCE(C09, 0) <= umbral (DEC §2.1-F5, §2.1-F6, §2.2)
construir_where_f5_f6 <- function(con, cfg, espec) {
  umbral <- as.numeric(cfg$poblacion$umbral_superficie_ha)[[1L]]
  checkmate::assert_number(umbral, lower = 0, finite = TRUE)
  qobj <- as.character(DBI::dbQuoteIdentifier(con, espec$objetivo))
  qcorte <- as.character(DBI::dbQuoteIdentifier(con, cfg$poblacion$variable_corte))
  sprintf("%s IS NOT NULL AND COALESCE(%s, 0.0) <= %.15g", qobj, qcorte, umbral)
}

# Validación pointblank sobre el parquet (ANTI-FUGA: solo dominio {0,1} y no-nulo en objetivo)
validar_dataset_pointblank <- function(ruta_parquet, cfg, vars_cfg, espec,
                                       ruta_html = NULL) {
  con <- interno_abrir_vista_parquet(ruta_parquet, cfg)
  on.exit(cerrar_duckdb(con), add = TRUE)

  cols_pq <- DBI::dbListFields(con, "v_modelo")
  prohib <- interno_detectar_prohibidas(cols_pq, espec$prohibidas_exactas, espec$prohibidas_regex)
  if (length(prohib) > 0L) {
    stop("Columnas prohibidas: ", paste(prohib, collapse = ", "), call. = FALSE)
  }
  if (!identical(cols_pq, espec$cols_salida)) {
    stop("Esquema de parquet difiere de variables.yml/config.yml.", call. = FALSE)
  }

  agente <- pointblank::create_agent(
    tbl = dplyr::tbl(con, "v_modelo"),
    label = "Validacion Paso 4.4: dataset_modelo (F1-F6, DEC v1.1.2)"
  )
  agente <- pointblank::col_exists(agente, tidyselect::all_of(espec$cols_salida))
  cols_req <- unique(c(
    espec$id_fila, espec$llave_ua, espec$metadatos_cultivo,
    espec$diseno, espec$objetivo, "P204_TIPO", "P208", "P212"
  ))
  agente <- pointblank::col_vals_not_null(agente, tidyselect::all_of(cols_req))
  agente <- pointblank::rows_distinct(agente, tidyselect::all_of(espec$id_fila))
  agente <- pointblank::col_vals_in_set(
    agente, tidyselect::all_of("ANIO"), set = as.integer(unlist(cfg$anios$estudio))
  )
  agente <- pointblank::col_vals_in_set(
    agente, tidyselect::all_of(espec$objetivo),
    set = as.integer(unlist(vars_cfg$objetivo$valores_validos))
  )
  agente <- pointblank::col_vals_gt(agente, tidyselect::all_of("PESO"), value = 0) # DEC §6
  for (spec in vars_cfg$predictoras) agente <- interno_agregar_regla_dominio(agente, spec)

  agente <- pointblank::interrogate(agente, progress = FALSE)
  n_fallos <- interno_fallos_pointblank(agente)
  n_filas <- as.integer(DBI::dbGetQuery(con, "SELECT COUNT(*) AS n FROM v_modelo")$n[[1L]])
  if (!is.null(ruta_html)) {
    asegurar_directorio(dirname(ruta_html))
    pointblank::export_report(agente, basename(ruta_html), dirname(ruta_html), quiet = TRUE)
  }
  if (n_filas < 1L || n_fallos > 0L) {
    stop(sprintf("Validacion pointblank fallida: n_filas=%d, n_fallos=%d", n_filas, n_fallos),
         call. = FALSE)
  }
  list(ok = TRUE, n_filas = n_filas, n_fallos = n_fallos, ruta_html = ruta_html)
}

exportar_cascada_poblacion <- function(cfg = NULL, vars_cfg = NULL, ruta_db_armonizado = NULL,
                                       ruta_out = NULL, raiz = here::here()) {
  ctx <- interno_ctx_12(cfg, vars_cfg, ruta_db_armonizado, raiz)
  con <- abrir_duckdb(ruta_db = ctx$ruta_arm, read_only = TRUE, cfg = ctx$cfg, raiz = raiz)
  on.exit(cerrar_duckdb(con), add = TRUE)

  wf <- construir_where_f5_f6(con, ctx$cfg, ctx$espec)
  qobj <- as.character(DBI::dbQuoteIdentifier(con, ctx$espec$objetivo))
  k_ua <- "CONCAT_WS('|', CCDD, CCPP, CCDI, UPM, ID_UA, UA)"
  df <- tibble::as_tibble(DBI::dbGetQuery(con, sprintf(
    paste(
      "SELECT CAST(ANIO AS VARCHAR) AS ANIO,",
      "  COUNT(*) AS filas_f1_f4, COUNT(DISTINCT %s) AS uas_f1_f4,",
      "  SUM(CASE WHEN %s IS NOT NULL THEN 1 ELSE 0 END) AS filas_f5,",
      "  COUNT(DISTINCT CASE WHEN %s IS NOT NULL THEN %s END) AS uas_f5,",
      "  SUM(CASE WHEN %s THEN 1 ELSE 0 END) AS filas_f6,",
      "  COUNT(DISTINCT CASE WHEN %s THEN %s END) AS uas_f6",
      "FROM cultivo_armonizado GROUP BY ANIO ORDER BY ANIO"
    ),
    k_ua, qobj, qobj, k_ua, wf, wf, k_ua
  )))
  df$filas_excluidas_f6 <- as.integer(df$filas_f5 - df$filas_f6)
  df$uas_excluidas_f6 <- as.integer(df$uas_f5 - df$uas_f6)
  df$pct_filas_retenidas <- round(100 * df$filas_f6 / df$filas_f5, 4)
  tot <- tibble::tibble(
    ANIO = "TOTAL", filas_f1_f4 = sum(df$filas_f1_f4), uas_f1_f4 = sum(df$uas_f1_f4),
    filas_f5 = sum(df$filas_f5), uas_f5 = sum(df$uas_f5),
    filas_f6 = sum(df$filas_f6), uas_f6 = sum(df$uas_f6),
    filas_excluidas_f6 = sum(df$filas_excluidas_f6), uas_excluidas_f6 = sum(df$uas_excluidas_f6),
    pct_filas_retenidas = round(100 * sum(df$filas_f6) / sum(df$filas_f5), 4)
  )
  dest <- interno_resolver_csv_12(ruta_out, "cascada_poblacion.csv", raiz)
  utils::write.csv(rbind(df, tot), dest, row.names = FALSE)
  dest
}

exportar_na_poblacion <- function(ruta_parquet, cfg = NULL, vars_cfg = NULL,
                                  ruta_out = NULL, raiz = here::here()) {
  ctx <- interno_ctx_12(cfg, vars_cfg, NULL, raiz)
  con <- interno_abrir_vista_parquet(ruta_parquet, ctx$cfg)
  on.exit(cerrar_duckdb(con), add = TRUE)

  cols_audit <- setdiff(ctx$espec$cols_salida, "ANIO")
  exprs <- vapply(cols_audit, function(cc) {
    qc <- as.character(DBI::dbQuoteIdentifier(con, cc))
    sprintf("ROUND(100.0 * SUM(CASE WHEN %s IS NULL THEN 1 ELSE 0 END) / COUNT(*), 4) AS %s",
            qc, qc)
  }, character(1L))
  df_anio <- DBI::dbGetQuery(con, sprintf(
    "SELECT ANIO, %s FROM v_modelo GROUP BY ANIO ORDER BY ANIO", paste(exprs, collapse = ", ")
  ))
  mat <- t(as.matrix(df_anio[, cols_audit, drop = FALSE]))
  colnames(mat) <- paste0("a", df_anio$ANIO)
  out_df <- cbind(data.frame(variable = rownames(mat), stringsAsFactors = FALSE),
                  as.data.frame(mat, stringsAsFactors = FALSE))
  rownames(out_df) <- NULL
  dest <- interno_resolver_csv_12(ruta_out, "na_por_variable_anio.csv", raiz)
  utils::write.csv(out_df, dest, row.names = FALSE)
  dest
}

construir_dataset_modelo <- function(cfg = NULL, vars_cfg = NULL, ruta_db_armonizado = NULL,
                                     ruta_parquet = NULL, raiz = here::here(), validar = TRUE) {
  checkmate::assert_flag(validar)
  ctx <- interno_ctx_12(cfg, vars_cfg, ruta_db_armonizado, raiz)
  ruta_pq <- ruta_proyecto(
    if (is.null(ruta_parquet)) ctx$cfg$rutas$dataset_modelo_parquet else ruta_parquet, raiz = raiz
  )
  logger::log_info("Etapa 12: leyendo {basename(ctx$ruta_arm)} en read_only = TRUE")
  con <- abrir_duckdb(ruta_db = ctx$ruta_arm, read_only = TRUE, cfg = ctx$cfg, raiz = raiz)
  on.exit(cerrar_duckdb(con), add = TRUE)

  chk_inv <- verificar_invariantes_f1_f5(con, ctx$cfg, ctx$espec)
  wf <- construir_where_f5_f6(con, ctx$cfg, ctx$espec)
  sel_cols <- paste(
    vapply(ctx$espec$cols_salida, function(cc) as.character(DBI::dbQuoteIdentifier(con, cc)),
           character(1L)),
    collapse = ", "
  )
  qid <- as.character(DBI::dbQuoteIdentifier(con, ctx$espec$id_fila))
  asegurar_directorio(dirname(ruta_pq))
  DBI::dbExecute(con, sprintf(
    paste(
      "COPY (SELECT %s FROM cultivo_armonizado WHERE %s ORDER BY %s)",
      "TO '%s' (FORMAT PARQUET, COMPRESSION 'ZSTD')"
    ),
    sel_cols, wf, qid, interno_escapar_sql(ruta_pq)
  ))

  res_val <- if (validar) {
    validar_dataset_pointblank(ruta_pq, ctx$cfg, ctx$vars_cfg, ctx$espec, ruta_html = NULL)
  } else {
    list(ok = TRUE, n_filas = NA_integer_, n_fallos = 0L)
  }
  n_out <- as.integer(res_val$n_filas)
  n_col <- length(ctx$espec$cols_salida)
  logger::log_info("Etapa 12 OK: entrada={chk_inv$n_total}, salida={n_out}, cols={n_col}")
  list(
    ruta_parquet = ruta_pq, n_entrada = as.integer(chk_inv$n_total),
    n_f5_na = as.integer(chk_inv$n_f5_na), n_filas = n_out, n_cols = n_col
  )
}
