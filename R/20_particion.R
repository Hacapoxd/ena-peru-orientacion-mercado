# Etapa 20 (Paso 5): Partición temporal (Train/Valid/Test, Sensibilidad 2023) y folds CV
# Referencias: docs/DECISIONES_VARIABLES_ENA.md v1.2.3 (§6 UPM_GRUPO, §7 partición y CV)
# ANTI-FUGA: nunca lee ORIENTACION_MERCADO ni predictoras en 2024-2025; PESO oficial intacto.

interno_definir_vista_con_upm <- function(con, ruta_parquet, anio_corte_marco = 2022L) {
  checkmate::assert_true(DBI::dbIsValid(con))
  checkmate::assert_int(anio_corte_marco)
  crear_vista_parquet(con, "v_src_20", ruta_parquet)
  cols <- DBI::dbListFields(con, "v_src_20")
  checkmate::assert_names(cols, must.include = c("ID_FILA_CULTIVO", "ANIO", "UPM", "PESO"))
  sql_v <- sprintf(
    paste(
      "CREATE TEMP VIEW v_enriq_20 AS",
      "SELECT *,",
      "  CASE WHEN ANIO <= %d THEN 'CONGLOMERADO' ELSE 'NSEGM' END AS MARCO,",
      "  CASE WHEN ANIO <= %d THEN 'CONGLOMERADO_' || UPM ELSE 'NSEGM_' || UPM END AS UPM_GRUPO",
      "FROM v_src_20"
    ),
    as.integer(anio_corte_marco), as.integer(anio_corte_marco)
  )
  DBI::dbExecute(con, sql_v)
  invisible(TRUE)
}

interno_validar_particiones_20 <- function(con, n_total, counts_map, anios_tr, anios_va, anios_te) {
  n_sum <- counts_map[["train"]] + counts_map[["valid"]] + counts_map[["test"]]
  if (!identical(as.integer(n_sum), as.integer(n_total))) {
    stop(sprintf("Partición incompleta: suma=%d vs total=%d", n_sum, n_total), call. = FALSE)
  }
  n_upm_na <- as.integer(DBI::dbGetQuery(
    con, "SELECT COUNT(*) AS n FROM v_enriq_20 WHERE UPM IS NULL OR TRIM(UPM) = ''"
  )$n[[1L]])
  if (n_upm_na > 0L) {
    stop(sprintf("Se encontraron %d filas con UPM nulo/vacío.", n_upm_na), call. = FALSE)
  }
  tr_sql <- paste(as.integer(anios_tr), collapse = ", ")
  vt_sql <- paste(as.integer(c(anios_va, anios_te)), collapse = ", ")
  ov_upm <- as.integer(DBI::dbGetQuery(con, sprintf(
    paste(
      "WITH a AS (SELECT DISTINCT UPM_GRUPO FROM v_enriq_20 WHERE ANIO IN (%s)),",
      "b AS (SELECT DISTINCT UPM_GRUPO FROM v_enriq_20 WHERE ANIO IN (%s))",
      "SELECT COUNT(*) AS n FROM a INNER JOIN b ON a.UPM_GRUPO = b.UPM_GRUPO"
    ),
    tr_sql, vt_sql
  ))$n[[1L]])
  if (ov_upm > 0L) {
    stop(sprintf("Solapamiento espacial Train vs Valid/Test: %d UPM_GRUPO.", ov_upm), call. = FALSE)
  }
  invisible(TRUE)
}

# Materializa los 4 parquets de partición con MARCO y UPM_GRUPO (DEC v1.2.3 §6, §7)
construir_particiones_parquet <- function(ruta_parquet,
                                          dir_salida = "data/processed",
                                          cfg = NULL,
                                          raiz = here::here()) {
  checkmate::assert_string(ruta_parquet, min.chars = 1L)
  checkmate::assert_string(dir_salida, min.chars = 1L)
  if (is.null(cfg)) cfg <- leer_config(raiz = raiz)
  checkmate::assert_list(cfg)

  ruta_in_abs <- ruta_proyecto(ruta_parquet, raiz = raiz)
  checkmate::assert_file_exists(ruta_in_abs, access = "r")
  dir_out_abs <- asegurar_directorio(ruta_proyecto(dir_salida, raiz = raiz))

  anios_tr <- as.integer(unlist(cfg$particion$principal$train))
  anios_va <- as.integer(unlist(cfg$particion$principal$valid))
  anios_te <- as.integer(unlist(cfg$particion$principal$test))
  anios_s <- as.integer(unlist(cfg$particion$sensibilidad$train))
  if (length(intersect(anios_tr, c(anios_va, anios_te))) > 0L ||
        length(intersect(anios_va, anios_te)) > 0L) {
    stop("Solapamiento de años en cfg$particion$principal.", call. = FALSE)
  }

  con <- interno_duckdb_memoria(cfg)
  on.exit(cerrar_duckdb(con), add = TRUE)
  corte_marco <- max(as.integer(unlist(cfg$anios$marco_lista_cenagro)))
  interno_definir_vista_con_upm(con, ruta_in_abs, anio_corte_marco = corte_marco)
  n_total <- as.integer(DBI::dbGetQuery(con, "SELECT COUNT(*) AS n FROM v_enriq_20")$n[[1L]])

  espec <- list(
    train = list(anios = anios_tr, arch = "ena_train.parquet"),
    valid = list(anios = anios_va, arch = "ena_valid.parquet"),
    test = list(anios = anios_te, arch = "ena_test.parquet"),
    train_sens2023 = list(anios = anios_s, arch = "ena_train_sens2023.parquet")
  )
  rutas <- character(length(espec))
  names(rutas) <- names(espec)
  conteos <- integer(length(espec))
  names(conteos) <- names(espec)

  for (nm in names(espec)) {
    dest <- file.path(dir_out_abs, espec[[nm]]$arch)
    an_sql <- paste(espec[[nm]]$anios, collapse = ", ")
    q <- sprintf("SELECT * FROM v_enriq_20 WHERE ANIO IN (%s) ORDER BY ID_FILA_CULTIVO", an_sql)
    rutas[[nm]] <- copiar_a_parquet(con, q, dest)
    conteos[[nm]] <- as.integer(DBI::dbGetQuery(
      con, sprintf("SELECT COUNT(*) AS n FROM v_enriq_20 WHERE ANIO IN (%s)", an_sql)
    )$n[[1L]])
  }

  interno_validar_particiones_20(con, n_total, conteos, anios_tr, anios_va, anios_te)
  logger::log_info(
    "Etapa 20 particiones OK: train={conteos[['train']]}, valid={conteos[['valid']]}, ",
    "test={conteos[['test']]}, sens2023={conteos[['train_sens2023']]}"
  )
  list(rutas = rutas, conteos = conteos, n_total = n_total)
}

# Genera folds Rolling CV (4 expansivos + early_stop 85/15 por UPM_GRUPO) y 5-fold sens 2023
# Referencias: DEC v1.2.3 §7 (semilla_global = 42, nunca lee 2024-2025 ni objetivo)
construir_folds_cv <- function(ruta_train,
                               ruta_sens,
                               dir_salida = "data/processed",
                               anios_val_rolling = c(2019L, 2021L, 2022L, 2023L),
                               prop_early_stop = 0.15,
                               k_sens = 5L,
                               cfg = NULL,
                               raiz = here::here()) {
  checkmate::assert_string(ruta_train, min.chars = 1L)
  checkmate::assert_string(ruta_sens, min.chars = 1L)
  checkmate::assert_string(dir_salida, min.chars = 1L)
  checkmate::assert_integerish(anios_val_rolling, min.len = 1L, any.missing = FALSE, unique = TRUE)
  checkmate::assert_number(prop_early_stop, lower = 0.05, upper = 0.4)
  checkmate::assert_count(k_sens, positive = TRUE)
  if (is.null(cfg)) cfg <- leer_config(raiz = raiz)

  semilla <- as.integer(cfg$semilla_global)
  anios_tr_cfg <- sort(as.integer(unlist(cfg$particion$principal$train)))
  dir_out_abs <- asegurar_directorio(ruta_proyecto(dir_salida, raiz = raiz))

  con <- interno_duckdb_memoria(cfg)
  on.exit(cerrar_duckdb(con), add = TRUE)
  crear_vista_parquet(con, "v_tr", ruta_proyecto(ruta_train, raiz = raiz))
  crear_vista_parquet(con, "v_sn", ruta_proyecto(ruta_sens, raiz = raiz))

  # Verificar anti-fuga: solo años de Train presentes en ruta_train
  anios_obs <- sort(as.integer(DBI::dbGetQuery(con, "SELECT DISTINCT ANIO FROM v_tr")$ANIO))
  if (any(anios_obs > max(anios_tr_cfg))) {
    stop("Fuga detectada: ruta_train contiene años posteriores a Train.", call. = FALSE)
  }

  # 1. Rolling CV expansivo con sub-split interno fit/early_stop agrupado por UPM_GRUPO
  anios_val <- sort(as.integer(anios_val_rolling))
  bloques_roll <- lapply(seq_along(anios_val), function(k) {
    va <- anios_val[k]
    prev <- anios_tr_cfg[anios_tr_cfg < va]
    if (length(prev) == 0L) stop(sprintf("Sin años previos para val_anio=%d.", va), call. = FALSE)
    tmax <- max(prev)
    upms <- sort(DBI::dbGetQuery(con, sprintf(
      "SELECT DISTINCT UPM_GRUPO FROM v_tr WHERE ANIO <= %d ORDER BY UPM_GRUPO", tmax
    ))$UPM_GRUPO)
    checkmate::assert_character(upms, min.len = 2L, any.missing = FALSE, unique = TRUE)
    set.seed(semilla + k)
    n_es <- max(1L, min(length(upms) - 1L, as.integer(round(prop_early_stop * length(upms)))))
    idx_es <- sample.int(length(upms), size = n_es)
    roles <- rep("fit", length(upms))
    roles[idx_es] <- "early_stop"
    tibble::tibble(
      fold = sprintf("fold_%d_%d", k, va),
      train_max = tmax,
      val_anio = va,
      UPM_GRUPO = upms,
      rol = roles
    )
  })
  df_roll <- do.call(rbind, bloques_roll)

  # 2. GroupKFold por UPM_GRUPO en sensibilidad 2023 (sin tocar 2024)
  upms_s <- sort(DBI::dbGetQuery(
    con, "SELECT DISTINCT UPM_GRUPO FROM v_sn ORDER BY UPM_GRUPO"
  )$UPM_GRUPO)
  checkmate::assert_character(upms_s, min.len = k_sens, any.missing = FALSE, unique = TRUE)
  set.seed(semilla + 100L)
  perm <- sample(upms_s)
  df_sens <- tibble::tibble(
    UPM_GRUPO = perm,
    fold_id = rep(seq_len(as.integer(k_sens)), length.out = length(perm))
  )
  df_sens <- df_sens[order(df_sens$UPM_GRUPO), ]

  r_roll <- escribir_parquet_duckdb(
    df_roll, file.path(dir_out_abs, "ena_folds_rolling.parquet"), cfg = cfg
  )
  r_sens <- escribir_parquet_duckdb(
    df_sens, file.path(dir_out_abs, "ena_folds_sens2023.parquet"), cfg = cfg
  )
  logger::log_info(
    "Etapa 20 folds CV OK: rolling={nrow(df_roll)} asignaciones UPM, sens2023={nrow(df_sens)} UPM"
  )
  list(rutas = c(rolling = r_roll, sens2023 = r_sens), n_rolling = nrow(df_roll),
       n_sens = nrow(df_sens))
}

# Exporta tablas de conteos estructurales de partición y folds CV de forma autónoma (DEC §7)
exportar_resumen_particion <- function(rutas_particion,
                                       rutas_folds,
                                       dir_out = NULL,
                                       cfg = NULL,
                                       raiz = here::here()) {
  checkmate::assert_character(rutas_particion, min.len = 4L, any.missing = FALSE)
  checkmate::assert_character(rutas_folds, min.len = 2L, any.missing = FALSE)
  checkmate::assert_string(dir_out, min.chars = 1L, null.ok = TRUE)
  if (is.null(cfg)) cfg <- leer_config(raiz = raiz)

  dest_dir <- if (is.null(dir_out)) {
    ruta_resultados("20_particion", "tablas", raiz = raiz)
  } else {
    asegurar_directorio(ruta_proyecto(dir_out, raiz = raiz))
  }
  con <- interno_duckdb_memoria(cfg)
  on.exit(cerrar_duckdb(con), add = TRUE)

  # Conteos estructurales por partición y año (CERO objetivo, CERO predictoras)
  nombres_p <- c("train", "valid", "test", "train_sens2023")
  tab_part <- do.call(rbind, lapply(seq_along(nombres_p), function(i) {
    nm <- nombres_p[i]
    vnm <- paste0("vp_", i)
    crear_vista_parquet(con, vnm, ruta_proyecto(rutas_particion[[i]], raiz = raiz))
    df <- DBI::dbGetQuery(con, sprintf(
      paste(
        "SELECT '%s' AS particion, ANIO, MARCO,",
        "  CAST(COUNT(*) AS INTEGER) AS n_filas,",
        "  CAST(COUNT(DISTINCT CONCAT_WS('|', ANIO, CCDD, CCPP, CCDI, UPM, ID_UA, UA)) AS INTEGER)",
        "    AS n_uas,",
        "  CAST(COUNT(DISTINCT UPM_GRUPO) AS INTEGER) AS n_upm_grupos",
        "FROM %s GROUP BY ANIO, MARCO ORDER BY ANIO"
      ),
      nm, vnm
    ))
    df
  }))

  # Conteos de folds CV (solo Train <= 2023)
  crear_vista_parquet(con, "vf_roll", ruta_proyecto(rutas_folds[[1L]], raiz = raiz))
  crear_vista_parquet(con, "vf_sens", ruta_proyecto(rutas_folds[[2L]], raiz = raiz))
  tab_roll <- DBI::dbGetQuery(con, paste(
    "WITH f_tr AS (",
    "  SELECT r.fold, r.train_max, r.val_anio,",
    "    CAST(SUM(CASE WHEN r.rol = 'fit' THEN 1 ELSE 0 END) AS INTEGER) AS n_filas_fit,",
    "    CAST(SUM(CASE WHEN r.rol = 'early_stop' THEN 1 ELSE 0 END) AS INTEGER) AS n_filas_es,",
    "    CAST(COUNT(DISTINCT CASE WHEN r.rol = 'fit' THEN r.UPM_GRUPO END) AS INTEGER)",
    "      AS n_upm_fit,",
    "    CAST(COUNT(DISTINCT CASE WHEN r.rol = 'early_stop' THEN r.UPM_GRUPO END) AS INTEGER)",
    "      AS n_upm_es",
    "  FROM vf_roll r INNER JOIN vp_1 t ON r.UPM_GRUPO = t.UPM_GRUPO AND t.ANIO <= r.train_max",
    "  GROUP BY r.fold, r.train_max, r.val_anio",
    "), f_va AS (",
    "  SELECT ANIO AS val_anio, CAST(COUNT(*) AS INTEGER) AS n_filas_val,",
    "    CAST(COUNT(DISTINCT UPM_GRUPO) AS INTEGER) AS n_upm_val",
    "  FROM vp_1 GROUP BY ANIO",
    ")",
    "SELECT a.fold, a.train_max, a.val_anio, a.n_filas_fit, a.n_filas_es, b.n_filas_val,",
    "  a.n_upm_fit, a.n_upm_es, b.n_upm_val",
    "FROM f_tr a INNER JOIN f_va b ON a.val_anio = b.val_anio ORDER BY a.val_anio"
  ))
  tab_sens <- DBI::dbGetQuery(con, paste(
    "SELECT s.fold_id, CAST(COUNT(*) AS INTEGER) AS n_filas,",
    "  CAST(COUNT(DISTINCT s.UPM_GRUPO) AS INTEGER) AS n_upm_grupos",
    "FROM vf_sens s INNER JOIN vp_4 d ON s.UPM_GRUPO = d.UPM_GRUPO",
    "GROUP BY s.fold_id ORDER BY s.fold_id"
  ))

  out_part <- file.path(dest_dir, "resumen_particion.csv")
  out_roll <- file.path(dest_dir, "resumen_folds_rolling.csv")
  out_sens <- file.path(dest_dir, "resumen_folds_sens2023.csv")
  utils::write.csv(tab_part, out_part, row.names = FALSE)
  utils::write.csv(tab_roll, out_roll, row.names = FALSE)
  utils::write.csv(tab_sens, out_sens, row.names = FALSE)
  c(out_part, out_roll, out_sens)
}
