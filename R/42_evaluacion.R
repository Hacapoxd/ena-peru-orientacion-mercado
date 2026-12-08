# Etapa 42 (Paso 7.3): Ajuste final, calibración Valid 2024 y evaluación única en Test 2025
# Referencias: docs/DECISIONES_VARIABLES_ENA.md v1.2.5 (§7, §10-P3)
# Bootstrap exacto por UPM (NSEGM, B = 1,000, semilla_global = 42) compartido para Δ emparejados.

generar_multiplicadores_upm <- function(upm_vec, n_boot = 1000L, semilla = 42L) {
  upms_u <- sort(unique(as.character(upm_vec)))
  g <- length(upms_u)
  checkmate::assert_true(g >= 2L)
  set.seed(as.integer(semilla))
  mat <- matrix(0L, nrow = g, ncol = as.integer(n_boot))
  for (b in seq_len(as.integer(n_boot))) {
    mat[, b] <- tabulate(sample.int(g, size = g, replace = TRUE), nbins = g)
  }
  list(upms = upms_u, mat = mat)
}

evaluar_bootstrap_upm <- function(y, prob, peso, upm_vec, umbral, n_boot = 1000L, semilla = 42L) {
  ord <- order(prob, decreasing = TRUE)
  y_o <- as.numeric(y[ord])
  p_o <- as.numeric(prob[ord])
  w_o <- as.numeric(peso[ord])
  mult <- generar_multiplicadores_upm(upm_vec, n_boot = n_boot, semilla = semilla)
  idx_upm_o <- match(as.character(upm_vec[ord]), mult$upms)

  est <- interno_metricas_desde_orden(y_o, p_o, w_o, umbral = umbral)
  m_names <- names(est)
  reps <- matrix(NA_real_, nrow = as.integer(n_boot), ncol = length(est),
                 dimnames = list(NULL, m_names))
  for (b in seq_len(as.integer(n_boot))) {
    w_b <- w_o * mult$mat[idx_upm_o, b]
    reps[b, ] <- interno_metricas_desde_orden(y_o, p_o, w_b, umbral = umbral)
  }
  resumen <- tibble::tibble(
    metrica = m_names,
    estimado = as.numeric(est),
    se_boot = apply(reps, 2L, stats::sd),
    ic95_inf = apply(reps, 2L, stats::quantile, probs = 0.025, names = FALSE),
    ic95_sup = apply(reps, 2L, stats::quantile, probs = 0.975, names = FALSE)
  )
  list(resumen = resumen, replicas = reps)
}

interno_guardar_modelo_nativo <- function(res_mod, modelo, prefijo, dir_models, meta) {
  asegurar_directorio(dir_models)
  r_meta <- file.path(dir_models, paste0(prefijo, "_meta.rds"))
  r_nativo <- NA_character_
  if (modelo == "lightgbm") {
    r_nativo <- file.path(dir_models, paste0(prefijo, ".txt"))
    lightgbm::lgb.save(res_mod$modelo_obj, filename = r_nativo)
    meta$ruta_nativo <- r_nativo
  } else if (modelo == "xgboost") {
    r_nativo <- file.path(dir_models, paste0(prefijo, ".ubj"))
    xgboost::xgb.save(res_mod$modelo_obj, fname = r_nativo)
    meta$ruta_nativo <- r_nativo
  } else {
    meta$modelo_obj <- res_mod$modelo_obj
    meta$lambda_opt <- res_mod$lambda_opt
  }
  saveRDS(meta, r_meta)
  c(r_meta, if (!is.na(r_nativo)) r_nativo)
}

interno_deciles_calibracion <- function(y, prob, peso, escenario, modelo, bloque = "principal") {
  ord <- order(prob)
  w_o <- peso[ord]
  cw <- cumsum(w_o) / sum(w_o)
  dec <- pmin(10L, as.integer(floor(cw * 10L)) + 1L)
  do.call(rbind, lapply(1:10, function(d) {
    idx <- dec == d
    wd <- w_o[idx]
    tibble::tibble(
      bloque = bloque, escenario = escenario, modelo = modelo, decil = d,
      n_filas = sum(idx),
      prob_media_pond = sum(wd * prob[ord][idx]) / sum(wd),
      tasa_obs_pond = sum(wd * y[ord][idx]) / sum(wd)
    )
  }))
}

# Entrena modelo final con mejor configuración, calibra en Valid 2024 y evalúa en Test 2025
ajustar_y_evaluar_modelo_final <- function(escenario,
                                           modelo,
                                           ruta_tuning_csv,
                                           ruta_train,
                                           ruta_valid,
                                           ruta_test,
                                           dir_models = "models",
                                           dir_out = NULL,
                                           bloque = "principal",
                                           n_boot = 1000L,
                                           n_hilos = 6L,
                                           cfg = NULL,
                                           raiz = here::here()) {
  checkmate::assert_choice(escenario, c("ex_ante", "completo"))
  checkmate::assert_choice(modelo, c("lightgbm", "xgboost", "elasticnet"))
  checkmate::assert_file_exists(ruta_proyecto(ruta_tuning_csv, raiz = raiz), access = "r")
  if (is.null(cfg)) cfg <- leer_config(raiz = raiz)

  sub_dir <- if (bloque == "principal") "42_evaluacion" else "43_sensibilidad"
  base_out <- if (is.null(dir_out)) {
    ruta_resultados(sub_dir, raiz = raiz)
  } else {
    asegurar_directorio(ruta_proyecto(dir_out, raiz = raiz))
  }
  dir_tab <- asegurar_directorio(file.path(base_out, "tablas"))
  dir_pred <- asegurar_directorio(file.path(base_out, "predicciones"))
  dir_rep <- asegurar_directorio(file.path(base_out, "replicas"))
  dir_mod_abs <- asegurar_directorio(ruta_proyecto(dir_models, raiz = raiz))

  vars_info <- obtener_vars_escenario(escenario, cfg = cfg, raiz = raiz)
  tab_tun <- utils::read.csv(ruta_proyecto(ruta_tuning_csv, raiz = raiz), stringsAsFactors = FALSE)
  hiper <- as.list(tab_tun[which(tab_tun$es_mejor)[1L], , drop = FALSE])

  max_tr <- max(as.integer(unlist(cfg$particion$principal$train)))
  max_va <- max(as.integer(unlist(cfg$particion$principal$valid)))
  max_te <- max(as.integer(unlist(cfg$particion$principal$test)))
  df_tr <- interno_leer_train_modelo(ruta_train, vars_info, max_tr, cfg, raiz)
  df_va <- interno_leer_train_modelo(ruta_valid, vars_info, max_va, cfg, raiz)
  df_te <- interno_leer_train_modelo(ruta_test, vars_info, max_te, cfg, raiz)

  # Split interno 85/15 agrupado por UPM_GRUPO dentro de Train para early_stop (Valid 2024 intacto)
  semilla <- as.integer(cfg$semilla_global)
  upms_tr <- sort(unique(df_tr$UPM_GRUPO))
  set.seed(semilla + 500L)
  upm_es <- sample(upms_tr, size = max(1L, as.integer(round(0.15 * length(upms_tr)))))
  i_es <- df_tr$UPM_GRUPO %in% upm_es
  df_fit <- df_tr[!i_es, , drop = FALSE]
  df_es <- df_tr[i_es, , drop = FALSE]

  # Entrenamiento y predicción conjunta sobre Valid 2024 + Test 2025
  df_vt <- rbind(df_va, df_te)
  n_va <- nrow(df_va)
  res_mod <- entrenar_y_predecir_modelo(
    modelo = modelo, df_fit = df_fit, df_es = df_es, df_eval = df_vt,
    vars_info = vars_info, hiper = hiper, n_hilos = n_hilos, semilla = semilla
  )
  p_va_raw <- res_mod$pred_eval[seq_len(n_va)]
  p_te_raw <- res_mod$pred_eval[(n_va + 1L):nrow(df_vt)]

  # Calibración Platt ponderada + umbral F1 estrictamente en Valid 2024
  cal <- ajustar_calibracion_y_umbral(df_va$ORIENTACION_MERCADO, p_va_raw, df_va$PESO)
  p_va_cal <- aplicar_calibracion(cal, p_va_raw)
  p_te_cal <- aplicar_calibracion(cal, p_te_raw)

  met_va_raw <- calcular_metricas_ponderadas(df_va$ORIENTACION_MERCADO, p_va_raw, df_va$PESO, 0.5)
  met_va_cal <- calcular_metricas_ponderadas(
    df_va$ORIENTACION_MERCADO, p_va_cal, df_va$PESO, cal$umbral_f1
  )
  boot_cal <- evaluar_bootstrap_upm(
    df_te$ORIENTACION_MERCADO, p_te_cal, df_te$PESO, df_te$UPM_GRUPO,
    umbral = cal$umbral_f1, n_boot = n_boot, semilla = semilla
  )
  met_te_raw <- calcular_metricas_ponderadas(df_te$ORIENTACION_MERCADO, p_te_raw, df_te$PESO, 0.5)

  pref <- sprintf("%s_%s_%s", ifelse(bloque == "principal", "42", "43"), escenario, modelo)
  meta <- list(
    bloque = bloque, escenario = escenario, modelo = modelo, hiper = hiper,
    best_iter = res_mod$best_iter, calibracion = cal, vars_info = vars_info,
    niveles_cat = res_mod$niveles_cat, prep_glm = res_mod$prep_glm
  )
  r_mod <- interno_guardar_modelo_nativo(
    res_mod, modelo, paste0(pref, "_modelo"), dir_mod_abs, meta
  )
  out_files <- interno_exportar_eval_modelo(
    boot_cal, met_te_raw, met_va_raw, met_va_cal, cal, hiper, res_mod$best_iter,
    df_te, p_te_raw, p_te_cal, bloque, escenario, modelo, pref, dir_tab, dir_rep, dir_pred, cfg
  )
  rm(res_mod, df_tr, df_fit, df_es, df_va, df_te, df_vt)
  gc(verbose = FALSE)
  c(out_files, r_mod)
}

interno_exportar_eval_modelo <- function(boot_cal, met_te_raw, met_va_raw, met_va_cal, cal,
                                         hiper, best_iter, df_te, p_te_raw, p_te_cal,
                                         bloque, escenario, modelo, pref,
                                         dir_tab, dir_rep, dir_pred, cfg) {
  tab_met <- boot_cal$resumen
  tab_met$bloque <- bloque
  tab_met$escenario <- escenario
  tab_met$modelo <- modelo
  tab_met$config_id <- hiper$config_id
  tab_met$best_iter <- best_iter
  tab_met$umbral_f1 <- cal$umbral_f1
  tab_met$est_test_crudo <- as.numeric(met_te_raw[tab_met$metrica])
  tab_met$est_valid_crudo <- as.numeric(met_va_raw[tab_met$metrica])
  tab_met$est_valid_cal <- as.numeric(met_va_cal[tab_met$metrica])

  f_met <- file.path(dir_tab, paste0(pref, "_metricas.csv"))
  f_dec <- file.path(dir_tab, paste0(pref, "_calibracion_deciles.csv"))
  f_rep <- file.path(dir_rep, paste0(pref, "_boot_replicas.rds"))
  f_pred <- file.path(dir_pred, paste0(pref, "_pred_test2025.parquet"))

  utils::write.csv(tab_met, f_met, row.names = FALSE)
  utils::write.csv(
    interno_deciles_calibracion(df_te$ORIENTACION_MERCADO, p_te_cal, df_te$PESO,
                                escenario, modelo, bloque),
    f_dec, row.names = FALSE
  )
  saveRDS(
    list(bloque = bloque, escenario = escenario, modelo = modelo, replicas = boot_cal$replicas),
    f_rep
  )
  pred_df <- tibble::tibble(
    ID_FILA_CULTIVO = df_te$ID_FILA_CULTIVO, UPM_GRUPO = df_te$UPM_GRUPO,
    PESO = df_te$PESO, ORIENTACION_MERCADO = df_te$ORIENTACION_MERCADO,
    prob_cruda = p_te_raw, prob_calibrada = p_te_cal
  )
  escribir_parquet_duckdb(pred_df, f_pred, cfg = cfg)
  logger::log_info(
    "Evaluacion Test 2025 OK [{bloque}/{escenario}/{modelo}]: ",
    "ROC={round(tab_met$estimado[tab_met$metrica == 'roc_auc'], 4)}, ",
    "LL={round(tab_met$estimado[tab_met$metrica == 'log_loss'], 4)}, ",
    "ECE={round(tab_met$estimado[tab_met$metrica == 'ece_10'], 4)}"
  )
  c(f_met, f_dec, f_rep, f_pred)
}

# Consolida métricas, deciles y comparaciones emparejadas por bootstrap UPM de los 6 modelos
consolidar_evaluacion_test <- function(rutas_por_modelo,
                                       dir_out = NULL,
                                       cfg = NULL,
                                       raiz = here::here()) {
  checkmate::assert_character(rutas_por_modelo, min.len = 4L, any.missing = FALSE)
  if (is.null(cfg)) cfg <- leer_config(raiz = raiz)
  dest_dir <- if (is.null(dir_out)) {
    ruta_resultados("42_evaluacion", "tablas", raiz = raiz)
  } else {
    asegurar_directorio(ruta_proyecto(dir_out, raiz = raiz))
  }

  f_mets <- rutas_por_modelo[grepl("_metricas\\.csv$", rutas_por_modelo)]
  f_decs <- rutas_por_modelo[grepl("_calibracion_deciles\\.csv$", rutas_por_modelo)]
  f_reps <- rutas_por_modelo[grepl("_boot_replicas\\.rds$", rutas_por_modelo)]

  tab_all <- do.call(rbind, lapply(f_mets, utils::read.csv, stringsAsFactors = FALSE))
  dec_all <- do.call(rbind, lapply(f_decs, utils::read.csv, stringsAsFactors = FALSE))
  reps_list <- lapply(f_reps, readRDS)
  names(reps_list) <- vapply(reps_list, function(x) paste0(x$escenario, "__", x$modelo),
                             character(1L))

  pares <- list(
    c("ex_ante__lightgbm", "ex_ante__elasticnet"),
    c("ex_ante__xgboost", "ex_ante__elasticnet"),
    c("ex_ante__lightgbm", "ex_ante__xgboost"),
    c("completo__lightgbm", "completo__elasticnet"),
    c("completo__xgboost", "completo__elasticnet"),
    c("completo__lightgbm", "completo__xgboost"),
    c("completo__lightgbm", "ex_ante__lightgbm"),
    c("completo__xgboost", "ex_ante__xgboost"),
    c("completo__elasticnet", "ex_ante__elasticnet")
  )
  filas_comp <- list()
  for (par in pares) {
    if (!all(par %in% names(reps_list))) next
    r_a <- reps_list[[par[1L]]]$replicas
    r_b <- reps_list[[par[2L]]]$replicas
    for (met in c("roc_auc", "pr_auc", "log_loss", "brier", "f1")) {
      dif <- r_a[, met] - r_b[, met]
      ic <- stats::quantile(dif, probs = c(0.025, 0.975), names = FALSE)
      filas_comp[[length(filas_comp) + 1L]] <- tibble::tibble(
        modelo_a = par[1L], modelo_b = par[2L], metrica = met,
        delta_media = mean(dif), ic95_inf = ic[1L], ic95_sup = ic[2L],
        significativo_95 = (ic[1L] > 0) || (ic[2L] < 0)
      )
    }
  }
  tab_comp <- if (length(filas_comp) > 0L) do.call(rbind, filas_comp) else tibble::tibble()

  out_met <- file.path(dest_dir, "42_tabla_metricas_test2025.csv")
  out_dec <- file.path(dest_dir, "42_tabla_calibracion_deciles.csv")
  out_cmp <- file.path(dest_dir, "42_tabla_comparaciones_pareadas.csv")
  utils::write.csv(tab_all, out_met, row.names = FALSE)
  utils::write.csv(dec_all, out_dec, row.names = FALSE)
  utils::write.csv(tab_comp, out_cmp, row.names = FALSE)
  c(out_met, out_dec, out_cmp)
}
