# Etapa 43 (Paso 7.4): Análisis de sensibilidad obligatorio entrenando solo en 2023 (marco NSEGM)
# Referencias: docs/DECISIONES_VARIABLES_ENA.md v1.2.5 (§7 sensibilidad 2023 -> Valid 24 -> Test 25)

# Tuning 5-fold GroupKFold por UPM_GRUPO dentro de 2023 (sin tocar 2024 ni 2025)
ejecutar_tuning_sens2023 <- function(escenario,
                                     modelo,
                                     ruta_sens2023,
                                     ruta_folds_sens2023,
                                     dir_out = NULL,
                                     grilla = NULL,
                                     n_hilos = 6L,
                                     cfg = NULL,
                                     raiz = here::here()) {
  checkmate::assert_choice(escenario, c("ex_ante", "completo"))
  checkmate::assert_choice(modelo, c("lightgbm", "xgboost", "elasticnet"))
  if (is.null(cfg)) cfg <- leer_config(raiz = raiz)

  dest_dir <- if (is.null(dir_out)) {
    ruta_resultados("43_sensibilidad", "tablas", raiz = raiz)
  } else {
    asegurar_directorio(ruta_proyecto(dir_out, raiz = raiz))
  }
  vars_info <- obtener_vars_escenario(escenario, cfg = cfg, raiz = raiz)
  anio_s <- max(as.integer(unlist(cfg$particion$sensibilidad$train)))
  df_s <- interno_leer_train_modelo(ruta_sens2023, vars_info, anio_s, cfg, raiz)
  if (!all(df_s$ANIO == anio_s)) {
    stop("Sensibilidad 2023 contiene años distintos de 2023.", call. = FALSE)
  }

  con <- interno_duckdb_memoria(cfg)
  on.exit(cerrar_duckdb(con), add = TRUE)
  crear_vista_parquet(con, "v_fs", ruta_proyecto(ruta_folds_sens2023, raiz = raiz))
  fs_df <- DBI::dbGetQuery(con, "SELECT UPM_GRUPO, fold_id FROM v_fs")
  fmap <- stats::setNames(as.integer(fs_df$fold_id), as.character(fs_df$UPM_GRUPO))
  fid <- unname(fmap[as.character(df_s$UPM_GRUPO)])
  folds_u <- sort(unique(fid))

  if (is.null(grilla)) grilla <- grilla_hiperparametros(modelo)
  semilla <- as.integer(cfg$semilla_global)

  filas <- list()
  for (i in seq_len(nrow(grilla))) {
    hiper <- as.list(grilla[i, , drop = FALSE])
    for (k in folds_u) {
      i_val <- fid == k
      upms_tr <- sort(unique(df_s$UPM_GRUPO[!i_val]))
      set.seed(semilla + 100L + k)
      upm_es <- sample(upms_tr, size = max(1L, as.integer(round(0.15 * length(upms_tr)))))
      i_es <- !i_val & df_s$UPM_GRUPO %in% upm_es
      i_fit <- !i_val & !i_es

      t0 <- proc.time()[["elapsed"]]
      res <- entrenar_y_predecir_modelo(
        modelo = modelo,
        df_fit = df_s[i_fit, , drop = FALSE],
        df_es = df_s[i_es, , drop = FALSE],
        df_eval = df_s[i_val, , drop = FALSE],
        vars_info = vars_info, hiper = hiper,
        n_hilos = n_hilos, semilla = semilla + i
      )
      dt <- proc.time()[["elapsed"]] - t0
      met <- calcular_metricas_ponderadas(
        df_s$ORIENTACION_MERCADO[i_val], res$pred_eval, df_s$PESO[i_val]
      )
      filas[[length(filas) + 1L]] <- data.frame(
        escenario = escenario, modelo = modelo, config_id = hiper$config_id,
        fold_id = k, best_iter = res$best_iter, seg = round(dt, 2),
        as.list(met), stringsAsFactors = FALSE
      )
      rm(res)
    }
    gc(verbose = FALSE)
  }

  tab_f <- do.call(rbind, filas)
  tab_res <- stats::aggregate(
    cbind(roc_auc, pr_auc, log_loss, brier, f1, cal_ratio, ece_10, best_iter, seg) ~
      escenario + modelo + config_id,
    data = tab_f, FUN = mean
  )
  tab_res <- merge(tab_res, as.data.frame(grilla), by = "config_id", sort = FALSE)
  tab_res <- tab_res[order(tab_res$log_loss), ]
  tab_res$es_mejor <- seq_len(nrow(tab_res)) == 1L

  f_res <- file.path(dest_dir, sprintf("43_tuning_sens2023_%s_%s.csv", escenario, modelo))
  utils::write.csv(tab_res, f_res, row.names = FALSE)
  logger::log_info(
    "Etapa 43 tuning sens2023 OK [{escenario}/{modelo}]: mejor={tab_res$config_id[1L]}, ",
    "log_loss={round(tab_res$log_loss[1L], 4)}, roc_auc={round(tab_res$roc_auc[1L], 4)}"
  )
  f_res
}

# Consolida sensibilidad 2023 vs Principal (2015-2023) con Δ pareado por bootstrap UPM
consolidar_sensibilidad_2023 <- function(rutas_sens,
                                         rutas_principal,
                                         dir_out = NULL,
                                         cfg = NULL,
                                         raiz = here::here()) {
  checkmate::assert_character(rutas_sens, min.len = 4L, any.missing = FALSE)
  checkmate::assert_character(rutas_principal, min.len = 4L, any.missing = FALSE)
  if (is.null(cfg)) cfg <- leer_config(raiz = raiz)

  dest_dir <- if (is.null(dir_out)) {
    ruta_resultados("43_sensibilidad", "tablas", raiz = raiz)
  } else {
    asegurar_directorio(ruta_proyecto(dir_out, raiz = raiz))
  }

  f_ms <- rutas_sens[grepl("_metricas\\.csv$", rutas_sens)]
  f_rs <- rutas_sens[grepl("_boot_replicas\\.rds$", rutas_sens)]
  f_rp <- rutas_principal[grepl("_boot_replicas\\.rds$", rutas_principal)]

  tab_sens <- do.call(rbind, lapply(f_ms, utils::read.csv, stringsAsFactors = FALSE))
  reps_s <- lapply(f_rs, readRDS)
  reps_p <- lapply(f_rp, readRDS)
  names(reps_s) <- vapply(reps_s, function(x) paste0(x$escenario, "__", x$modelo), character(1L))
  names(reps_p) <- vapply(reps_p, function(x) paste0(x$escenario, "__", x$modelo), character(1L))

  claves <- intersect(names(reps_s), names(reps_p))
  filas_delta <- list()
  for (cl in claves) {
    partes <- strsplit(cl, "__", fixed = TRUE)[[1L]]
    rs <- reps_s[[cl]]$replicas
    rp <- reps_p[[cl]]$replicas
    for (met in c("roc_auc", "pr_auc", "log_loss", "brier", "f1", "ece_10")) {
      dif <- rs[, met] - rp[, met]
      ic <- stats::quantile(dif, probs = c(0.025, 0.975), names = FALSE)
      filas_delta[[length(filas_delta) + 1L]] <- tibble::tibble(
        escenario = partes[1L], modelo = partes[2L], metrica = met,
        est_principal = mean(rp[, met]), est_sens2023 = mean(rs[, met]),
        delta_sens_menos_princ = mean(dif), ic95_inf = ic[1L], ic95_sup = ic[2L],
        diferencia_sig_95 = (ic[1L] > 0) || (ic[2L] < 0)
      )
    }
  }
  tab_delta <- if (length(filas_delta) > 0L) do.call(rbind, filas_delta) else tibble::tibble()

  out_s <- file.path(dest_dir, "43_tabla_sensibilidad_2023.csv")
  out_d <- file.path(dest_dir, "43_tabla_delta_sens_vs_principal.csv")
  utils::write.csv(tab_sens, out_s, row.names = FALSE)
  utils::write.csv(tab_delta, out_d, row.names = FALSE)
  c(out_s, out_d)
}
