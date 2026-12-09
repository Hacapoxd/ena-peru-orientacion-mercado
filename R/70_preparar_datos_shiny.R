# Etapa 70: Empaquetado autocontenido (< 5 MB) para Dashboard Shiny en Posit Connect Cloud
# Copia SOLO CSV livianos, curvas ROC precalculadas, GeoJSON de Peru y modelo LightGBM Ex-Ante.

preparar_datos_shiny <- function(dir_app_data = "app/data", raiz = here::here()) {
  source(file.path(raiz, "R/utils_io.R"))
  source(file.path(raiz, "R/utils_viz.R"))
  source(file.path(raiz, "R/60_figuras.R"))

  cfg <- leer_config(raiz = raiz)
  dest <- asegurardir <- asegurar_directorio(ruta_proyecto(dir_app_data, raiz = raiz))

  # 1. Copiar CSVs livianos verificados desde results/
  csvs_src <- c(
    "results/12_poblacion/tablas/cascada_poblacion.csv",
    "results/14_deflactar/tablas/resumen_deflacion_p1001a.csv",
    "results/20_particion/tablas/resumen_particion.csv",
    "results/20_particion/tablas/resumen_folds_rolling.csv",
    "results/30_eda/tablas/30_tabla1_perfil_ponderado.csv",
    "results/30_eda/tablas/30_tabla2_serie_temporal.csv",
    "results/30_eda/tablas/30_tabla3_geografia.csv",
    "results/30_eda/tablas/30_tabla4_top15_cultivos.csv",
    "results/42_evaluacion/tablas/42_tabla_metricas_test2025.csv",
    "results/42_evaluacion/tablas/42_tabla_comparaciones_pareadas.csv",
    "results/42_evaluacion/tablas/42_tabla_calibracion_deciles.csv",
    "results/43_sensibilidad/tablas/43_tabla_sensibilidad_2023.csv",
    "results/43_sensibilidad/tablas/43_tabla_delta_sens_vs_principal.csv",
    "results/50_shap/tablas/50_tabla_shap_global_ex_ante.csv",
    "results/50_shap/tablas/50_tabla_shap_global_completo.csv",
    "results/50_shap/tablas/50_tabla_shap_por_region_ex_ante.csv",
    "results/50_shap/tablas/50_tabla_shap_casos_locales.csv",
    "results/60_figuras/tablas/60_tabla_subgrupos_test2025.csv"
  )
  for (rel in csvs_src) {
    src_f <- ruta_proyecto(rel, raiz = raiz)
    if (!file.exists(src_f)) stop("Falta CSV requerido para Shiny: ", rel)
    file.copy(src_f, file.path(dest, basename(src_f)), overwrite = TRUE)
  }

  # 2. Precalcular curvas ROC de Test 2025 en CSV liviano (evita DuckDB/Arrow en la nube)
  dir_eval <- ruta_proyecto("results/42_evaluacion/predicciones", raiz = raiz)
  rutas_pred <- sort(list.files(dir_eval, pattern = "_pred_test2025\\.parquet$", full.names = TRUE))
  if (length(rutas_pred) < 6L) {
    dir_eval_alt <- ruta_proyecto("results/42_evaluacion", raiz = raiz)
    rutas_pred <- sort(list.files(dir_eval_alt, pattern = "_pred_test2025\\.parquet$",
                                  recursive = TRUE, full.names = TRUE))
  }
  curvas <- do.call(rbind, lapply(rutas_pred, function(rp) {
    bn <- basename(rp)
    esc <- ifelse(grepl("^42_ex_ante_", bn), "ex_ante", "completo")
    mod <- sub("^42_(ex_ante|completo)_(lightgbm|xgboost|elasticnet)_pred_test2025\\.parquet$",
               "\\2", bn)
    interno_curvas_roc(rp, esc, mod, cfg = cfg, n_puntos = 180L)
  }))
  utils::write.csv(curvas, file.path(dest, "roc_curvas_test2025.csv"), row.names = FALSE)

  # 3. Copiar modelo LightGBM Ex-Ante y metadatos portables (sin rutas absolutas locales)
  file.copy(
    ruta_proyecto("models/42_ex_ante_lightgbm_modelo.txt", raiz = raiz),
    file.path(dest, "lgb_ex_ante_modelo.txt"),
    overwrite = TRUE
  )
  meta <- readRDS(ruta_proyecto("models/42_ex_ante_lightgbm_modelo_meta.rds", raiz = raiz))
  meta$ruta_nativo <- "data/lgb_ex_ante_modelo.txt"
  saveRDS(meta, file.path(dest, "lgb_ex_ante_meta.rds"))

  # 4. Snapshot reproducible del estado de targets
  tm <- targets::tar_meta(store = ruta_proyecto("_targets", raiz = raiz))
  tm <- tm[tm$type %in% c("stem", "pattern") & !is.na(tm$time),
           c("name", "format", "seconds", "bytes", "error"), drop = FALSE]
  tm$estado <- ifelse(is.na(tm$error), "OK", "ERROR")
  utils::write.csv(tm[, c("name", "format", "seconds", "bytes", "estado")],
                   file.path(dest, "targets_resumen.csv"), row.names = FALSE)

  arch <- list.files(dest, full.names = TRUE)
  tot_mb <- sum(file.info(arch)$size) / (1024^2)
  cat(sprintf("app/data empaquetado OK: %d archivos | %.2f MB totales\n", length(arch), tot_mb))
  invisible(arch)
}

if (sys.nframe() == 0L) {
  preparar_datos_shiny()
}
