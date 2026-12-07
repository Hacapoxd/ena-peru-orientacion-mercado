# Pipeline reproducible ENA Perú 2015-2025 (targets)
# Conecta ingesta (ena_v2.duckdb) con armonización (ena_armonizado.duckdb) y diccionario (CORR-15)
# Referencias: docs/DECISIONES_VARIABLES_ENA.md (v1.2.4), docs/CONTEXTO_PROYECTO_ENA.md (§7.1)

library(targets)

tar_option_set(
  packages = c(
    "DBI", "duckdb", "yaml", "tibble", "checkmate",
    "pointblank", "here", "fs", "dplyr", "dbplyr", "logger"
  )
)

tar_source(c(
  "R/utils_io.R",
  "R/utils_validacion.R",
  "R/utils_armonizacion.R",
  "R/10_ingesta.R",
  "R/11_armonizar.R",
  "R/12_poblacion.R",
  "R/13_calidad_produccion.R",
  "R/14_deflactar_ipc.R",
  "R/20_particion.R",
  "R/utils_viz.R",
  "R/30_eda.R",
  "R/31_eda_figuras.R"
))

cfg_ini <- leer_config()
sql_armonizacion <- sort(as.character(fs::dir_ls(ruta_proyecto(cfg_ini$rutas$sql), glob = "*.sql")))

list(
  # Entradas rastreadas por archivo (modificar CSV, config o SQL invalida lo dependiente)
  tar_target(arch_config, "config/config.yml", format = "file"),
  tar_target(arch_cols_ingesta, cfg_ini$rutas$columnas_ingesta_yml, format = "file"),
  tar_target(arch_variables, cfg_ini$rutas$variables_yml, format = "file"),
  tar_target(arch_csv_1424, cfg_ini$rutas$csv_crudos$ena_2014_2024, format = "file"),
  tar_target(arch_csv_2025, cfg_ini$rutas$csv_crudos$ena_2025, format = "file"),
  tar_target(arch_sql_armonizar, sql_armonizacion, format = "file"),

  # Etapa 10: Ingesta fiel -> data/processed/ena_v2.duckdb (único escritor: 10_ingesta)
  tar_target(
    db_ingesta,
    {
      cfg <- leer_config(ruta = arch_config)
      res <- ejecutar_ingesta(
        cfg = cfg,
        ruta_cols = arch_cols_ingesta,
        rutas_csv = c("2014_2024" = arch_csv_1424, "2025" = arch_csv_2025)
      )
      res$ruta_db
    },
    format = "file"
  ),

  # Etapa 11: Armonización -> data/processed/ena_armonizado.duckdb (único escritor: 11_armonizar)
  tar_target(
    db_armonizado,
    {
      cfg <- leer_config(ruta = arch_config)
      invisible(arch_variables)
      res <- ejecutar_armonizacion_ua(
        cfg = cfg,
        ruta_db = db_ingesta,
        archivos_sql = basename(arch_sql_armonizar),
        escribir_db = TRUE,
        exportar = TRUE,
        validar = TRUE
      )
      res$ruta_db_armonizado
    },
    format = "file"
  ),

  # CORR-15: Diccionario oficial generado desde config/variables.yml (única fuente de verdad)
  tar_target(
    diccionario_variables,
    {
      cfg <- leer_config(ruta = arch_config)
      vars_cfg <- leer_variables(ruta = arch_variables)
      generar_diccionario_variables(vars_cfg = vars_cfg, ruta_out = cfg$rutas$diccionario_csv)
      cfg$rutas$diccionario_csv
    },
    format = "file"
  ),

  # Etapa 12: Población F1-F6 y dataset del modelo en Parquet (read_only sobre ena_armonizado)
  tar_target(
    dataset_modelo,
    {
      cfg <- leer_config(ruta = arch_config)
      vars_cfg <- leer_variables(ruta = arch_variables)
      res <- construir_dataset_modelo(
        cfg = cfg, vars_cfg = vars_cfg, ruta_db_armonizado = db_armonizado, validar = TRUE
      )
      res$ruta_parquet
    },
    format = "file"
  ),

  tar_target(
    validacion_dataset_modelo,
    {
      cfg <- leer_config(ruta = arch_config)
      vars_cfg <- leer_variables(ruta = arch_variables)
      espec <- especificar_columnas_modelo(cfg, vars_cfg)
      ruta_html <- ruta_resultados("12_poblacion", "validacion", "validacion_dataset_modelo.html")
      validar_dataset_pointblank(
        ruta_parquet = dataset_modelo, cfg = cfg, vars_cfg = vars_cfg,
        espec = espec, ruta_html = ruta_html
      )
      ruta_html
    },
    format = "file"
  ),

  tar_target(
    tabla_cascada_poblacion,
    {
      cfg <- leer_config(ruta = arch_config)
      vars_cfg <- leer_variables(ruta = arch_variables)
      invisible(dataset_modelo)
      exportar_cascada_poblacion(
        cfg = cfg, vars_cfg = vars_cfg, ruta_db_armonizado = db_armonizado
      )
    },
    format = "file"
  ),

  tar_target(
    tabla_na_poblacion,
    {
      cfg <- leer_config(ruta = arch_config)
      vars_cfg <- leer_variables(ruta = arch_variables)
      exportar_na_poblacion(ruta_parquet = dataset_modelo, cfg = cfg, vars_cfg = vars_cfg)
    },
    format = "file"
  ),

  # Etapa 13 (Paso 4.5): Calidad de P217_SUP_ha (R-A) y PRODUCCION_KG (R-B, DEC v1.2)
  tar_target(arch_calidad, "config/calidad.yml", format = "file"),

  tar_target(
    medianas_rendimiento,
    {
      cfg <- leer_config(ruta = arch_config)
      cal <- leer_calidad(ruta = arch_calidad)
      calcular_medianas_rendimiento(
        ruta_parquet = dataset_modelo, cal = cal, cfg = cfg, ruta_csv = cal$rutas$medianas_csv
      )
      cal$rutas$medianas_csv
    },
    format = "file"
  ),

  tar_target(
    dataset_modelo_final,
    {
      cfg <- leer_config(ruta = arch_config)
      cal <- leer_calidad(ruta = arch_calidad)
      res <- aplicar_reglas_calidad(
        ruta_parquet = dataset_modelo, medianas = medianas_rendimiento, cal = cal,
        ruta_salida = cal$rutas$parquet_salida, cfg = cfg
      )
      res$ruta_salida
    },
    format = "file"
  ),

  tar_target(
    tabla_calidad_conteos,
    {
      cfg <- leer_config(ruta = arch_config)
      cal <- leer_calidad(ruta = arch_calidad)
      invisible(dataset_modelo_final)
      aplicar_reglas_calidad(
        ruta_parquet = dataset_modelo, medianas = medianas_rendimiento, cal = cal,
        ruta_salida = NULL, cfg = cfg, ruta_conteos = cal$rutas$conteos_csv
      )
      cal$rutas$conteos_csv
    },
    format = "file"
  ),

  # Etapa 14 (Paso 4.6): Deflactación de P1001A_TOTAL con IPC Nacional INEI (DEC v1.2.2 §4.2-#27)
  tar_target(arch_ipc, cfg_ini$rutas$ipc_csv, format = "file"),

  tar_target(
    dataset_modelo_deflactado,
    {
      cfg <- leer_config(ruta = arch_config)
      res <- deflactar_p1001a_parquet(
        ruta_parquet = dataset_modelo_final,
        ruta_ipc = arch_ipc,
        ruta_salida = "data/processed/ena_dataset_modelo_deflactado.parquet",
        cfg = cfg
      )
      res$ruta_salida
    },
    format = "file"
  ),

  tar_target(
    tabla_resumen_deflacion,
    {
      cfg <- leer_config(ruta = arch_config)
      exportar_resumen_deflacion(
        ruta_parquet_nominal = dataset_modelo_final,
        ruta_parquet_deflactado = dataset_modelo_deflactado,
        ruta_ipc = arch_ipc,
        cfg = cfg
      )
    },
    format = "file"
  ),

  # Etapa 20 (Paso 5): Partición temporal (Train/Valid/Test, Sens 2023) y folds CV (DEC v1.2.3 §7)
  tar_target(
    particion_parquets,
    {
      cfg <- leer_config(ruta = arch_config)
      res <- construir_particiones_parquet(
        ruta_parquet = dataset_modelo_deflactado,
        dir_salida = cfg$rutas$processed,
        cfg = cfg
      )
      unname(res$rutas)
    },
    format = "file"
  ),

  tar_target(
    folds_cv_parquets,
    {
      cfg <- leer_config(ruta = arch_config)
      res <- construir_folds_cv(
        ruta_train = particion_parquets[[1L]],
        ruta_sens = particion_parquets[[4L]],
        dir_salida = cfg$rutas$processed,
        cfg = cfg
      )
      unname(res$rutas)
    },
    format = "file"
  ),

  tar_target(
    tabla_resumen_particion,
    {
      cfg <- leer_config(ruta = arch_config)
      exportar_resumen_particion(
        rutas_particion = particion_parquets,
        rutas_folds = folds_cv_parquets,
        cfg = cfg
      )
    },
    format = "file"
  ),

  # Etapa 30-31 (Paso 6): EDA ponderado con survey SOLO en Train (DEC v1.2.4 §6)
  tar_target(
    eda_tablas_train,
    {
      cfg <- leer_config(ruta = arch_config)
      generar_tablas_eda_train(
        ruta_train = particion_parquets[[1L]],
        cfg = cfg
      )
    },
    format = "file"
  ),

  tar_target(
    eda_figuras_train,
    {
      cfg <- leer_config(ruta = arch_config)
      generar_figuras_eda_train(
        ruta_train = particion_parquets[[1L]],
        rutas_tablas = eda_tablas_train,
        cfg = cfg
      )
    },
    format = "file"
  )
)
