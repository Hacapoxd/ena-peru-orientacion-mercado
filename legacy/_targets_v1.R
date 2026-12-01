library(targets)

# Cargar funciones modulares desde R/
tar_source(files = "R")

# Configuración global del pipeline (gestion eficiente de RAM)
tar_option_set(
  packages           = c("DBI", "duckdb", "Matrix", "glmnet", "lightgbm", "xgboost", "ggplot2", "gridExtra"),
  format             = "rds",
  memory             = "transient",
  garbage_collection = TRUE
)

# Definición declarativa del grafo de dependencias (ENA 2015-2025)
list(
  # 0. Insumos crudos inmutables
  tar_target(
    raw_14_24,
    "data/raw/ENA_2014_2024.csv",
    format = "file"
  ),
  tar_target(
    raw_2025,
    "data/raw/ENA_2025_consolidado.csv",
    format = "file"
  ),

  # 1. Unificación y auditoría en DuckDB
  tar_target(
    out_01,
    ejecutar_01_unificacion(
      ruta_14_24 = raw_14_24,
      ruta_2025  = raw_2025
    ),
    format = "file"
  ),

  # 2. Ingeniería de variables, deflactación IPC y exportación Parquet
  tar_target(
    out_02,
    ejecutar_02_ingenieria_variables(
      ruta_db = resolver_ruta(out_01, "db")
    ),
    format = "file"
  ),

  # 2b. EDA científico previo al modelado
  tar_target(
    out_02b,
    ejecutar_02b_eda_cientifico(
      ruta_parquet = resolver_ruta(out_02, "parquet")
    ),
    format = "file"
  ),

  # 3. Partición temporal estricta, zero-leakage rolling y artefactos modulares
  tar_target(
    out_03,
    ejecutar_03_particion_temporal(
      ruta_parquet = resolver_ruta(out_02, "parquet")
    ),
    format = "file"
  ),

  # 4. Entrenamiento y validación Rolling-Origin + Valid 2024 (6 modelos: LGB, XGB, ElasticNet)
  tar_target(
    out_04,
    ejecutar_04_entrenar_validar_modelos(
      ruta_lgb_train     = grep("split_lgb_train\\.rds$",     out_03, value = TRUE),
      ruta_lgb_valid     = grep("split_lgb_valid\\.rds$",     out_03, value = TRUE),
      ruta_glm_data      = grep("split_glm_data\\.rds$",      out_03, value = TRUE),
      ruta_rolling_folds = grep("split_rolling_folds\\.rds$", out_03, value = TRUE),
      ruta_parquet       = grep("\\.parquet$",                out_02, value = TRUE)
    ),
    format = "file"
  ),

  # 5. Evaluación ciega única en Test Hold-out 2025 (6 modelos, bootstrap pareado B=1000 y subgrupos)
  tar_target(
    out_05,
    ejecutar_05_evaluacion_test2025(
      ruta_lgb_valid   = grep("split_lgb_valid\\.rds$",             out_03, value = TRUE),
      ruta_lgb_test    = grep("split_lgb_test\\.rds$",              out_03, value = TRUE),
      ruta_glm_data    = grep("split_glm_data\\.rds$",              out_03, value = TRUE),
      ruta_valid_preds = grep("valid_predicciones_6modelos\\.rds$", out_04, value = TRUE),
      ruta_lgb_full    = grep("lgb_completo\\.rds$",                out_04, value = TRUE),
      ruta_lgb_ex      = grep("lgb_ex_ante\\.rds$",                 out_04, value = TRUE),
      ruta_xgb_full    = grep("xgb_completo\\.ubj$",                out_04, value = TRUE),
      ruta_xgb_ex      = grep("xgb_ex_ante\\.ubj$",                 out_04, value = TRUE),
      ruta_enet_full   = grep("enet_completo\\.rds$",               out_04, value = TRUE),
      ruta_enet_ex     = grep("enet_ex_ante\\.rds$",                out_04, value = TRUE)
    ),
    format = "file"
  ),

  # 6a. Interpretabilidad SHAP exacta (TreeSHAP + Linear SHAP, 8 hilos, < 2.5 GB RAM)
  tar_target(
    out_06a,
    ejecutar_06a_calcular_shap(
      ruta_lgb_train  = grep("split_lgb_train\\.rds$",                out_03, value = TRUE),
      ruta_lgb_valid  = grep("split_lgb_valid\\.rds$",                out_03, value = TRUE),
      ruta_lgb_test   = grep("split_lgb_test\\.rds$",                 out_03, value = TRUE),
      ruta_glm_data   = grep("split_glm_data\\.rds$",                 out_03, value = TRUE),
      ruta_lgb_full   = grep("lgb_completo\\.rds$",                   out_04, value = TRUE),
      ruta_lgb_ex     = grep("lgb_ex_ante\\.rds$",                    out_04, value = TRUE),
      ruta_xgb_full   = grep("xgb_completo\\.ubj$",                   out_04, value = TRUE),
      ruta_xgb_ex     = grep("xgb_ex_ante\\.ubj$",                    out_04, value = TRUE),
      ruta_enet_full  = grep("enet_completo\\.rds$",                  out_04, value = TRUE),
      ruta_enet_ex    = grep("enet_ex_ante\\.rds$",                   out_04, value = TRUE),
      ruta_test_preds = grep("test2025_predicciones_6modelos\\.rds$", out_05, value = TRUE)
    ),
    format = "file"
  ),

  # 6b. Generación desacoplada de las 5 figuras científicas SHAP (300 DPI, PNG)
  tar_target(
    out_06b,
    ejecutar_06b_generar_graficos(
      ruta_imp_csv       = grep("shap_importancia_6modelos_test2025\\.csv$",             out_06a, value = TRUE),
      ruta_estab_csv     = grep("shap_estabilidad_spearman_modelos_y_periodos\\.csv$",   out_06a, value = TRUE),
      ruta_dep_csv       = grep("shap_dependencia_y_umbrales_test2025\\.csv$",           out_06a, value = TRUE),
      ruta_subgrupos_csv = grep("shap_subgrupos_region_y_codigo_test2025\\.csv$",        out_06a, value = TRUE),
      ruta_shap_rds      = grep("shap_test2025_lgb_completo_y_exante\\.rds$",            out_06a, value = TRUE),
      ruta_lgb_test      = grep("split_lgb_test\\.rds$",                                 out_03,  value = TRUE)
    ),
    format = "file"
  ),

  # 7. Simulaciones contrafactuales y escenarios de decisión 2025 (8 hilos, vectorizado)
  tar_target(
    out_07,
    ejecutar_07_simulacion_decisiones(
      ruta_lgb_train   = grep("split_lgb_train\\.rds$",                         out_03,  value = TRUE),
      ruta_split_rds   = grep("split_lgb_test\\.rds$",                          out_03,  value = TRUE),
      ruta_preds_rds   = grep("test2025_predicciones_6modelos\\.rds$",          out_05,  value = TRUE),
      ruta_shap_rds    = grep("shap_test2025_lgb_completo_y_exante\\.rds$",     out_06a, value = TRUE),
      ruta_modelo_full = grep("lgb_completo\\.rds$",                            out_04,  value = TRUE)
    ),
    format = "file"
  ),

  # 8. Generación de gráficos ejecutivos (300 DPI, PNG)
  tar_target(
    out_08,
    ejecutar_08_graficos_ejecutivos(
      ruta_palancas     = grep("simulacion_palancas_2025\\.csv$",             out_07, value = TRUE),
      ruta_segmentacion = grep("simulacion_segmentacion_retorno_2025\\.csv$", out_07, value = TRUE),
      ruta_escenarios   = grep("simulacion_escenarios_2025\\.csv$",           out_07, value = TRUE),
      ruta_region_area  = grep("simulacion_region_area_2025\\.csv$",          out_07, value = TRUE),
      ruta_sim_rds      = grep("simulacion_decisiones_2025\\.rds$",           out_07, value = TRUE)
    ),
    format = "file"
  ),

  # 9. Reporte reproducible en Quarto (HTML autocontenido)
  tar_target(
    qmd_reporte,
    "reports/reporte_ena_2015_2025.qmd",
    format = "file"
  ),
  tar_target(
    out_09_reporte,
    ejecutar_09_renderizar_quarto(
      ruta_qmd      = qmd_reporte,
      deps_archivos = list(out_02, out_02b, out_04, out_05, out_06a, out_06b, out_07, out_08)
    ),
    format = "file"
  )
)
