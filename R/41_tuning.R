# Etapa 41 (Paso 7.2): Tuning de hiperparámetros en Rolling CV (4 folds) SOLO sobre Train
# Referencias: docs/DECISIONES_VARIABLES_ENA.md v1.2.5 (§7, §10-P3)
# ANTI-FUGA: solo lee ena_train.parquet (ANIO <= 2023) y ena_folds_rolling.parquet.

grilla_hiperparametros <- function(modelo) {
  checkmate::assert_choice(modelo, c("lightgbm", "xgboost", "elasticnet"))
  if (modelo == "lightgbm") {
    return(tibble::tibble(
      config_id = sprintf("lgb_%02d", 1:8),
      learning_rate = rep(0.05, 8L),
      num_leaves = c(31L, 31L, 63L, 63L, 63L, 127L, 127L, 127L),
      min_data_in_leaf = c(50L, 150L, 50L, 150L, 300L, 50L, 150L, 300L),
      feature_fraction = c(0.8, 0.7, 0.8, 0.7, 0.9, 0.7, 0.8, 0.9),
      lambda_l2 = c(0, 5, 1, 5, 10, 5, 10, 1),
      nrounds = rep(800L, 8L),
      early_stopping_rounds = rep(40L, 8L)
    ))
  }
  if (modelo == "xgboost") {
    return(tibble::tibble(
      config_id = sprintf("xgb_%02d", 1:8),
      eta = rep(0.05, 8L),
      max_depth = c(5L, 5L, 7L, 7L, 7L, 9L, 9L, 9L),
      min_child_weight = c(20, 100, 20, 100, 250, 50, 150, 300),
      colsample_bytree = c(0.8, 0.7, 0.8, 0.7, 0.9, 0.7, 0.8, 0.9),
      reg_lambda = c(1, 10, 1, 10, 5, 10, 5, 1),
      nrounds = rep(800L, 8L),
      early_stopping_rounds = rep(40L, 8L)
    ))
  }
  tibble::tibble(
    config_id = sprintf("enet_%02d", 1:5),
    alpha = c(0.0, 0.25, 0.5, 0.75, 1.0)
  )
}

interno_leer_train_modelo <- function(ruta_parquet, vars_info, max_anio_permitido, cfg, raiz) {
  con <- interno_duckdb_memoria(cfg)
  on.exit(cerrar_duckdb(con), add = TRUE)
  crear_vista_parquet(con, "v_mod_in", ruta_proyecto(ruta_parquet, raiz = raiz))
  max_a <- as.integer(DBI::dbGetQuery(con, "SELECT MAX(ANIO) AS m FROM v_mod_in")$m[[1L]])
  if (is.na(max_a) || max_a > max_anio_permitido) {
    stop(sprintf("Fuga detectada: ANIO max=%s > %d.", max_a, max_anio_permitido), call. = FALSE)
  }
  cols <- unique(c("ID_FILA_CULTIVO", "ANIO", "UPM_GRUPO", "PESO", "ORIENTACION_MERCADO",
                   vars_info$vars))
  DBI::dbGetQuery(con, sprintf("SELECT %s FROM v_mod_in", paste(cols, collapse = ", ")))
}

# Ejecuta tuning sobre los 4 folds Rolling CV y guarda tabla de resultados + mejor configuración
ejecutar_tuning_rolling <- function(escenario,
                                    modelo,
                                    ruta_train,
                                    ruta_folds_rolling,
                                    dir_out = NULL,
                                    grilla = NULL,
                                    n_hilos = 6L,
                                    cfg = NULL,
                                    raiz = here::here()) {
  checkmate::assert_choice(escenario, c("ex_ante", "completo"))
  checkmate::assert_choice(modelo, c("lightgbm", "xgboost", "elasticnet"))
  checkmate::assert_string(ruta_train, min.chars = 1L)
  checkmate::assert_string(ruta_folds_rolling, min.chars = 1L)
  checkmate::assert_count(n_hilos, positive = TRUE)
  if (is.null(cfg)) cfg <- leer_config(raiz = raiz)

  dest_dir <- if (is.null(dir_out)) {
    ruta_resultados("41_tuning", "tablas", raiz = raiz)
  } else {
    asegurar_directorio(ruta_proyecto(dir_out, raiz = raiz))
  }
  vars_info <- obtener_vars_escenario(escenario, cfg = cfg, raiz = raiz)
  max_tr <- max(as.integer(unlist(cfg$particion$principal$train)))
  df_tr <- interno_leer_train_modelo(ruta_train, vars_info, max_tr, cfg, raiz)

  con <- interno_duckdb_memoria(cfg)
  on.exit(cerrar_duckdb(con), add = TRUE)
  crear_vista_parquet(con, "v_fr", ruta_proyecto(ruta_folds_rolling, raiz = raiz))
  folds_df <- DBI::dbGetQuery(con, "SELECT * FROM v_fr ORDER BY val_anio, UPM_GRUPO")
  folds_u <- unique(folds_df$fold)

  if (is.null(grilla)) grilla <- grilla_hiperparametros(modelo)
  semilla <- as.integer(cfg$semilla_global)

  filas_fold <- list()
  for (i in seq_len(nrow(grilla))) {
    hiper <- as.list(grilla[i, , drop = FALSE])
    for (fl in folds_u) {
      fr <- folds_df[folds_df$fold == fl, , drop = FALSE]
      tmax <- fr$train_max[1L]
      va <- fr$val_anio[1L]
      i_fit <- df_tr$ANIO <= tmax & df_tr$UPM_GRUPO %in% fr$UPM_GRUPO[fr$rol == "fit"]
      i_es <- df_tr$ANIO <= tmax & df_tr$UPM_GRUPO %in% fr$UPM_GRUPO[fr$rol == "early_stop"]
      i_val <- df_tr$ANIO == va

      t0 <- proc.time()[["elapsed"]]
      res <- entrenar_y_predecir_modelo(
        modelo = modelo,
        df_fit = df_tr[i_fit, , drop = FALSE],
        df_es = df_tr[i_es, , drop = FALSE],
        df_eval = df_tr[i_val, , drop = FALSE],
        vars_info = vars_info, hiper = hiper,
        n_hilos = n_hilos, semilla = semilla + i
      )
      dt <- proc.time()[["elapsed"]] - t0
      met <- calcular_metricas_ponderadas(
        df_tr$ORIENTACION_MERCADO[i_val], res$pred_eval, df_tr$PESO[i_val]
      )
      filas_fold[[length(filas_fold) + 1L]] <- data.frame(
        escenario = escenario, modelo = modelo, config_id = hiper$config_id,
        fold = fl, val_anio = va, best_iter = res$best_iter, seg = round(dt, 2),
        as.list(met), stringsAsFactors = FALSE
      )
      rm(res)
    }
    gc(verbose = FALSE)
  }

  tab_folds <- do.call(rbind, filas_fold)
  tab_resumen <- stats::aggregate(
    cbind(roc_auc, pr_auc, log_loss, brier, f1, cal_ratio, ece_10, best_iter, seg) ~
      escenario + modelo + config_id,
    data = tab_folds, FUN = mean
  )
  tab_resumen <- merge(tab_resumen, as.data.frame(grilla), by = "config_id", sort = FALSE)
  tab_resumen <- tab_resumen[order(tab_resumen$log_loss), ]
  tab_resumen$es_mejor <- seq_len(nrow(tab_resumen)) == 1L

  f_res <- file.path(dest_dir, sprintf("41_tuning_%s_%s.csv", escenario, modelo))
  f_det <- file.path(dest_dir, sprintf("41_tuning_folds_%s_%s.csv", escenario, modelo))
  utils::write.csv(tab_resumen, f_res, row.names = FALSE)
  utils::write.csv(tab_folds, f_det, row.names = FALSE)
  logger::log_info(
    "Etapa 41 tuning OK [{escenario}/{modelo}]: mejor={tab_resumen$config_id[1L]}, ",
    "log_loss={round(tab_resumen$log_loss[1L], 4)}, roc_auc={round(tab_resumen$roc_auc[1L], 4)}"
  )
  c(f_res, f_det)
}
