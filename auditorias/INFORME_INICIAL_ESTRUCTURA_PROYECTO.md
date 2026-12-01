# Informe Inicial de Estructura y Recopilación del Proyecto

**Proyecto:** Ciencia de Datos – Encuesta Nacional Agropecuaria (ENA 2015–2025)  
**Ubicación raíz:** `c:/Users/pc/Downloads/data_science/Data_Science_`  
**Propósito:** Recopilación estrictamente documental y de solo lectura de la estructura del proyecto, los scripts en `R/`, el grafo `_targets.R`, las dependencias registradas en `renv.lock`, la función de cada script y las relaciones comprobadas en el código.

> **Nota metodológica:** No se modificaron, movieron ni eliminaron archivos existentes; no se ejecutó ningún script ni se instalaron/actualizaron paquetes. Todo lo descrito en las secciones 1 a 6 corresponde a **hechos comprobados directamente en los archivos inspeccionados**. La sección 7 separa explícitamente los elementos que **no fueron revisados o verificados** por las restricciones de alcance.

---

## 1. Estructura del proyecto

### 1.1 Organización de carpetas y subcarpetas

```text
Data_Science_/
├── .tmp/                                # Directorio temporal configurado en .Renviron (198 subcarpetas: renv/ y 197 carpetas Rtmp*)
│   └── renv/
├── _targets/                            # Almacén interno de metadatos y caché de {targets}
│   ├── meta/
│   ├── objects/
│   ├── user/
│   └── workspaces/
├── auditorias/                          # Carpeta en raíz (2 elementos)
├── data/
│   ├── processed/                       # Artefactos intermedios/procesados (16 elementos)
│   └── raw/                             # Insumos crudos (10 elementos)
├── docs/                                # Documentación/diccionarios generados (6 elementos)
├── informe_reproducible_ena/            # Subproyecto/entregable paralelo con estructura Quarto propia (10 elementos en su nivel raíz)
│   ├── .quarto/
│   │   ├── _freeze/
│   │   │   └── informe_reproducible_ena/
│   │   │       └── execute-results/
│   │   ├── idx/
│   │   ├── project-cache/
│   │   │   └── v8-15.0/
│   │   ├── typst/
│   │   └── xref/
│   ├── datos/
│   ├── figuras/
│   └── pipeline_r/                      # Contiene copias de _targets.R, renv.lock y R/ (00 a 08; sin 09)
│       └── R/
├── models/                              # Modelos serializados (9 elementos)
├── R/                                   # Scripts modulares del pipeline principal (12 archivos .R + .gitkeep)
├── renv/                                # Infraestructura de entorno reproducible {renv}
│   └── library/                         # Librería local instalada: .renv-staging/ y windows/R-4.6/x86_64-w64-mingw32/
├── reports/                             # Reporte Quarto principal del pipeline (9 elementos)
│   ├── .quarto/
│   │   └── typst/
│   └── figuras/
└── results/                             # Resultados tabulares, logs y figuras por etapa
    ├── 04_exploracion/                  # Auditorías de unificación, limpieza, EDA y partición (14 elementos)
    ├── 05_modelamiento/                 # Métricas de entrenamiento/validación 2024 y rolling-origin (4 elementos)
    ├── 06_evaluacion_test/              # Métricas, bootstrap, calibración y subgrupos en Test 2025 (5 elementos)
    ├── 07_evaluacion/                   # Carpeta existente en disco (15 elementos; ver nota en sección 6.4)
    ├── 07_shap_y_graficos/              # Tablas SHAP, logs y 5 figuras científicas PNG (11 elementos)
    └── 08_resultados/                   # Simulaciones contrafactuales 2025, logs y 3 figuras ejecutivas PNG (14 elementos)
```

### 1.2 Archivos ubicados en la carpeta raíz

En la raíz del proyecto existen, además de las carpetas anteriores, los siguientes archivos:

- `.gitignore`
- `.Renviron` (define `TMP=.tmp`, `TEMP=.tmp`, `TMPDIR=.tmp`, `RENV_PATHS_ROOT=.tmp/renv`, `RENV_PATHS_SANDBOX=.tmp/renv/sandbox`, `RENV_CONFIG_SANDBOX_ENABLED=FALSE`, `RENV_CONFIG_SYNCHRONIZED_CHECK=FALSE`)
- `.Rprofile` (contiene únicamente `source("renv/activate.R")`)
- `_targets.R`
- `renv.lock`
- `README.md`
- `articulo_ena_ieee.tex`
- `matriz_citas_anotada.md`
- `referencias_ena.bib`

*(Observación verificada: no existe carpeta `.git/` en la raíz del proyecto).*

---

## 2. Scripts de la carpeta `R/`

La carpeta `R/` contiene exactamente **13 archivos** (12 scripts `.R` y 1 archivo `.gitkeep`), sin subcarpetas:

| # | Nombre del archivo | Tipo | Líneas | Tamaño (bytes) |
|---:|---|---|---:|---:|
| 1 | `.gitkeep` | Marcador | — | 2 |
| 2 | `00_config_y_utils.R` | Script R | 490 | 17,789 |
| 3 | `01_unificar_y_auditar_fuentes.R` | Script R | 401 | 21,761 |
| 4 | `02_construir_variables_y_consolidar.R` | Script R | 744 | 36,164 |
| 5 | `02b_eda_cientifico.R` | Script R | 241 | 10,004 |
| 6 | `03_particion_temporal_e_imputacion.R` | Script R | 489 | 18,961 |
| 7 | `04_entrenar_validar_lightgbm.R` | Script R | 897 | 36,625 |
| 8 | `05_evaluar_metricas_y_shap.R` | Script R | 754 | 29,477 |
| 9 | `06a_calcular_shap.R` | Script R | 913 | 39,285 |
| 10 | `06b_generar_graficos.R` | Script R | 646 | 29,666 |
| 11 | `07_simulacion_decisiones_2025.R` | Script R | 558 | 26,499 |
| 12 | `08_graficos_ejecutivos_2025.R` | Script R | 452 | 21,612 |
| 13 | `09_renderizar_reporte_quarto.R` | Script R | 102 | 3,530 |

*(Nota: en `informe_reproducible_ena/pipeline_r/R/` existen también 11 archivos con los mismos nombres `00` a `08`, sin `09_renderizar_reporte_quarto.R`. Sus contenidos no se inspeccionaron en este informe; ver sección 7).*

---

## 3. Archivo `_targets.R` (contenido completo)

Ubicación: `_targets.R` (169 líneas).

```r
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
```

---

## 4. Archivo `renv.lock`

### 4.1 Metadatos generales del entorno

- **Versión de R registrada:** `4.6.1`
- **Repositorios configurados:** `CRAN` (`https://cloud.r-project.org`)
- **Total de paquetes registrados en `renv.lock`:** **63 paquetes** (todos con `Source = "Repository"` y `Repository = "CRAN"`).
- **Configuración complementaria en `renv/settings.json`:**
  - `snapshot.type`: `"implicit"`
  - `package.dependency.fields`: `["Imports", "Depends", "LinkingTo"]`
  - `lockfile.sanitize`: `true`
  - `bioconductor.enabled`: `true` (`bioconductor.version`: `null`)
  - `use.cache`: `true`
- **Campos de dependencia y trazabilidad presentes en `renv.lock`:**
  - Ninguna de las 63 entradas contiene los campos `Hash` ni `Requirements` (`0/63`).
  - Las entradas almacenan metadatos completos estilo `DESCRIPTION`: `Package`, `Version`, `Source`, `Repository`, `Depends`, `Imports`, `LinkingTo` (2 paquetes), `Enhances` (7 paquetes), `Suggests` (56 paquetes), `SystemRequirements` (6 paquetes), `Priority` (3 paquetes con `"recommended"`), `NeedsCompilation`, `License`, `Date`, `Title`, `Description`, `Author`/`Maintainer`/`URL`, entre otros.

### 4.2 Discrepancia comprobada entre `renv.lock`, `_targets.R` y `R/`

Al contrastar los paquetes declarados en `_targets.R` y cargados por los scripts de `R/` contra `renv.lock`, se comprueba lo siguiente:

| Paquete | Referenciado en el código | Estado en `renv.lock` |
|---|---|---|
| `DBI` | `_targets.R`, `R/01`, `R/02`, `R/02b`, `R/03`, `R/04` | Presente (`1.3.0`) |
| `duckdb` | `_targets.R`, `R/01`, `R/02`, `R/02b`, `R/03`, `R/04` | Presente (`2.0.0`) |
| `Matrix` | `_targets.R`, `R/04`, `R/05`, `R/06a` | Presente (`1.7-6`) |
| `lightgbm` | `_targets.R`, `R/03`, `R/04`, `R/05`, `R/06a`, `R/07` | Presente (`4.7.0`) |
| `ggplot2` | `_targets.R`, `R/00` (`::`), `R/06b`, `R/08` | Presente (`4.0.3`) |
| `gridExtra` | `_targets.R`, `R/06b`, `R/08` | Presente (`2.3.1`) |
| `scales` | `R/06b` (`::`), `R/08` (`::`) | Presente (`1.4.0`) |
| `data.table` | `R/06a`, `R/06b`, `R/07`, `R/08` (`requireNamespace`) | Presente (`1.18.6.1`) |
| `targets` | `_targets.R` | Presente (`1.12.0`) |
| `renv` | `.Rprofile` (`renv/activate.R`) | Presente (`1.3.1`) |
| **`glmnet`** | `_targets.R` (`packages`), `R/04`, `R/05`, `R/06a` (`library(glmnet)`) | **AUSENTE en `renv.lock`** |
| **`xgboost`** | `_targets.R` (`packages`), `R/04`, `R/05`, `R/06a` (`library(xgboost)`) | **AUSENTE en `renv.lock`** |
| **`arrow`** | `R/03` (uso opcional vía `requireNamespace("arrow")`, con fallback a `duckdb`) | **AUSENTE en `renv.lock`** |

### 4.3 Listado completo de los 63 paquetes registrados en `renv.lock`

*(Todas las entradas tienen `Source = Repository` y `Repository = CRAN`.)*

| # | Paquete | Versión | Compilación | Prioridad | Depends | Imports | LinkingTo | Enhances |
|---:|---|---|---|---|---|---|---|---|
| 1 | `backports` | `1.5.1` | yes | — | `R (>= 3.0.0)` | — | — | — |
| 2 | `base64enc` | `0.1-6` | yes | — | `R (>= 2.9.0)` | — | — | `png` |
| 3 | `base64url` | `1.4` | yes | — | — | `backports (>= 1.1.0)` | — | — |
| 4 | `bslib` | `0.12.0` | no | — | `R (>= 2.10)` | `base64enc`, `cachem`, `fastmap (>= 1.1.1)`, `grDevices`, `htmltools (>= 0.5.8)`, `jquerylib (>= 0.1.3)`, `jsonlite`, `lifecycle`, `memoise (>= 2.0.1)`, `mime`, `rlang`, `sass (>= 0.4.9)` | — | — |
| 5 | `cachem` | `1.1.0` | yes | — | — | `rlang`, `fastmap (>= 1.2.0)` | — | — |
| 6 | `callr` | `3.8.0` | no | — | `R (>= 3.4)` | `otel (>= 0.2.0)`, `processx (>= 3.6.1)`, `R6`, `utils` | — | — |
| 7 | `cli` | `3.6.6` | yes | — | `R (>= 3.4)` | `utils` | — | — |
| 8 | `codetools` | `0.2-20` | no | recommended | `R (>= 2.1)` | — | — | — |
| 9 | `cpp11` | `0.5.5` | no | — | `R (>= 4.0.0)` | — | — | — |
| 10 | `data.table` | `1.18.6.1` | yes | — | `R (>= 3.4.0)` | `methods` | — | — |
| 11 | `DBI` | `1.3.0` | no | — | `methods`, `R (>= 3.0.0)` | — | — | — |
| 12 | `digest` | `0.6.39` | yes | — | `R (>= 3.3.0)` | `utils` | — | — |
| 13 | `duckdb` | `2.0.0` | yes | — | `DBI`, `R (>= 4.2.0)` | `methods`, `utils` | — | — |
| 14 | `evaluate` | `1.0.5` | no | — | `R (>= 3.6.0)` | — | — | — |
| 15 | `farver` | `2.1.2` | yes | — | — | — | — | — |
| 16 | `fastmap` | `1.2.0` | yes | — | — | — | — | — |
| 17 | `fontawesome` | `0.5.3` | no | — | `R (>= 3.3.0)` | `rlang (>= 1.0.6)`, `htmltools (>= 0.5.1.1)` | — | — |
| 18 | `fs` | `2.1.0` | yes | — | `R (>= 4.1)` | `methods` | — | — |
| 19 | `ggplot2` | `4.0.3` | no | — | `R (>= 4.1)` | `cli`, `grDevices`, `grid`, `gtable (>= 0.3.6)`, `isoband`, `lifecycle (> 1.0.1)`, `rlang (>= 1.1.0)`, `S7`, `scales (>= 1.4.0)`, `stats`, `vctrs (>= 0.6.0)`, `withr (>= 2.5.0)` | — | `sp` |
| 20 | `glue` | `1.8.1` | yes | — | `R (>= 4.1)` | `methods` | — | — |
| 21 | `gridExtra` | `2.3.1` | no | — | — | `gtable`, `grid`, `grDevices`, `graphics`, `utils` | — | — |
| 22 | `gtable` | `0.3.6` | no | — | `R (>= 4.0)` | `cli`, `glue`, `grid`, `lifecycle`, `rlang (>= 1.1.0)`, `stats` | — | — |
| 23 | `highr` | `0.12` | no | — | `R (>= 3.3.0)` | `xfun (>= 0.18)` | — | — |
| 24 | `htmltools` | `0.5.9` | yes | — | `R (>= 2.14.1)` | `base64enc`, `digest`, `fastmap (>= 1.1.0)`, `grDevices`, `rlang (>= 1.0.0)`, `utils` | — | `knitr` |
| 25 | `igraph` | `2.3.4` | yes | — | `methods`, `R (>= 3.5.0)` | `cli`, `graphics`, `grDevices`, `lifecycle`, `magrittr`, `Matrix`, `pkgconfig (>= 2.0.0)`, `rlang (>= 1.1.0)`, `stats`, `utils`, `vctrs` | `cpp11 (>= 0.5.0)` | `graph` |
| 26 | `isoband` | `0.3.0` | yes | — | — | `cli`, `grid`, `rlang`, `utils` | `cpp11` | — |
| 27 | `jquerylib` | `0.1.4` | no | — | — | `htmltools` | — | — |
| 28 | `jsonlite` | `2.0.0` | yes | — | `methods` | — | — | — |
| 29 | `knitr` | `1.52` | no | — | `R (>= 3.6.0)` | `evaluate (>= 0.15)`, `highr (>= 0.11)`, `methods`, `tools`, `xfun (>= 0.52)`, `yaml (>= 2.1.19)` | — | — |
| 30 | `labeling` | `0.4.3` | no | — | — | `stats`, `graphics` | — | — |
| 31 | `lattice` | `0.22-9` | yes | recommended | `R (>= 4.0.0)` | `grid`, `grDevices`, `graphics`, `stats`, `utils` | — | `chron`, `zoo` |
| 32 | `lifecycle` | `1.0.5` | no | — | `R (>= 3.6)` | `cli (>= 3.4.0)`, `rlang (>= 1.1.0)` | — | — |
| 33 | `lightgbm` | `4.7.0` | yes | — | `R (>= 4.0)` | `R6 (>= 2.4.0)`, `data.table (>= 1.9.6)`, `graphics`, `jsonlite (>= 1.0)`, `Matrix (>= 1.1-0)`, `methods`, `parallel`, `utils` | — | — |
| 34 | `magrittr` | `2.0.5` | yes | — | `R (>= 3.4.0)` | — | — | — |
| 35 | `Matrix` | `1.7-6` | yes | recommended | `R (>= 4.4)`, `methods` | `grDevices`, `graphics`, `grid`, `lattice`, `stats`, `utils` | — | `SparseM`, `graph` |
| 36 | `memoise` | `2.0.1` | no | — | — | `rlang (>= 0.4.10)`, `cachem` | — | — |
| 37 | `mime` | `0.13` | yes | — | — | `tools` | — | — |
| 38 | `otel` | `0.3.0` | no | — | `R (>= 3.6.0)` | — | — | — |
| 39 | `pillar` | `1.11.1` | no | — | — | `cli (>= 2.3.0)`, `glue`, `lifecycle`, `rlang (>= 1.0.2)`, `utf8 (>= 1.1.0)`, `utils`, `vctrs (>= 0.5.0)` | — | — |
| 40 | `pkgconfig` | `2.0.3` | no | — | — | `utils` | — | — |
| 41 | `prettyunits` | `1.2.0` | no | — | `R(>= 2.10)` | — | — | — |
| 42 | `processx` | `3.9.0` | yes | — | `R (>= 3.4.0)` | `ps (>= 1.9.3)`, `R6`, `utils` | — | — |
| 43 | `ps` | `1.9.3` | yes | — | `R (>= 3.4)` | `utils` | — | — |
| 44 | `R6` | `2.6.1` | no | — | `R (>= 3.6)` | — | — | — |
| 45 | `rappdirs` | `0.3.4` | yes | — | `R (>= 4.1)` | — | — | — |
| 46 | `RColorBrewer` | `1.1-3` | no | — | `R (>= 2.0.0)` | — | — | — |
| 47 | `renv` | `1.3.1` | no | — | — | `utils` | — | — |
| 48 | `rlang` | `1.3.0` | yes | — | `R (>= 4.0.0)` | `utils` | — | `winch` |
| 49 | `rmarkdown` | `2.32` | no | — | `R (>= 3.0)` | `bslib (>= 0.2.5.1)`, `evaluate (>= 0.13)`, `fontawesome (>= 0.5.0)`, `htmltools (>= 0.5.1)`, `jquerylib`, `jsonlite`, `knitr (>= 1.50)`, `methods`, `tinytex (>= 0.31)`, `tools`, `utils`, `xfun (>= 0.36)`, `yaml (>= 2.1.19)` | — | — |
| 50 | `S7` | `0.2.2` | yes | — | `R (>= 3.5.0)` | `utils` | — | — |
| 51 | `sass` | `0.4.10` | yes | — | — | `fs (>= 1.2.4)`, `rlang (>= 0.4.10)`, `htmltools (>= 0.5.1)`, `R6`, `rappdirs` | — | — |
| 52 | `scales` | `1.4.0` | no | — | `R (>= 4.1)` | `cli`, `farver (>= 2.0.3)`, `glue`, `labeling`, `lifecycle`, `R6`, `RColorBrewer`, `rlang (>= 1.1.0)`, `viridisLite` | — | — |
| 53 | `secretbase` | `1.3.1` | yes | — | `R (>= 3.5)` | — | — | — |
| 54 | `targets` | `1.12.0` | no | — | `R (>= 3.5.0)` | `base64url (>= 1.4)`, `callr (>= 3.7.0)`, `cli (>= 2.0.2)`, `codetools (>= 0.2.16)`, `data.table (>= 1.16.0)`, `igraph (>= 2.0.0)`, `knitr (>= 1.34)`, `prettyunits (>= 1.1.0)`, `ps (>= 1.8.0)`, `R6 (>= 2.4.1)`, `rlang (>= 1.0.0)`, `secretbase (>= 0.5.0)`, `stats`, `tibble (>= 3.0.1)`, `tidyselect (>= 1.1.0)`, `tools`, `utils`, `vctrs (>= 0.2.4)`, `yaml (>= 2.2.1)` | — | — |
| 55 | `tibble` | `3.3.1` | yes | — | `R (>= 3.4.0)` | `cli`, `lifecycle (>= 1.0.0)`, `magrittr`, `methods`, `pillar (>= 1.8.1)`, `pkgconfig`, `rlang (>= 1.0.2)`, `utils`, `vctrs (>= 0.5.0)` | — | — |
| 56 | `tidyselect` | `1.2.1` | yes | — | `R (>= 3.4)` | `cli (>= 3.3.0)`, `glue (>= 1.3.0)`, `lifecycle (>= 1.0.3)`, `rlang (>= 1.0.4)`, `vctrs (>= 0.5.2)`, `withr` | — | — |
| 57 | `tinytex` | `0.61` | no | — | — | `xfun (>= 0.48)` | — | — |
| 58 | `utf8` | `1.2.6` | yes | — | `R (>= 2.10)` | — | — | — |
| 59 | `vctrs` | `0.7.3` | yes | — | `R (>= 4.0.0)` | `cli (>= 3.4.0)`, `glue`, `lifecycle (>= 1.0.3)`, `rlang (>= 1.1.7)` | — | — |
| 60 | `viridisLite` | `0.4.3` | no | — | `R (>= 2.10)` | — | — | — |
| 61 | `withr` | `3.0.3` | no | — | `R (>= 3.6.0)` | `graphics`, `grDevices` | — | — |
| 62 | `xfun` | `0.62` | yes | — | `R (>= 3.2.0)` | `grDevices`, `stats`, `tools` | — | — |
| 63 | `yaml` | `2.3.12` | yes | — | — | — | — | — |

### 4.4 Requisitos del sistema (`SystemRequirements`) y metadatos adicionales en `renv.lock`

Los siguientes 6 paquetes registran explícitamente `SystemRequirements` en `renv.lock`:

- `fs`: `libuv: libuv-devel (rpm) or libuv1-dev (deb). Alternatively to build the vendored libuv 'cmake' is required. GNU make.`
- `igraph`: `libxml2 (optional), glpk (>= 4.57, optional)`
- `knitr`: `Package vignettes based on R Markdown v2 or reStructuredText require Pandoc (http://pandoc.org). The function rst2pdf() requires rst2pdf (https://github.com/rst2pdf/rst2pdf).`
- `lightgbm`: `C++17`
- `rmarkdown`: `pandoc (>= 2.8) - http://pandoc.org`
- `sass`: `GNU make`

Adicionalmente, 56 de los 63 paquetes incluyen el campo `Suggests` copiado desde su metadata CRAN (`DESCRIPTION`), aunque `renv/settings.json` restringe la resolución de dependencias a `Imports`, `Depends` y `LinkingTo`.

---

## 5. Función de cada script en `R/`

Las descripciones siguientes se basan exclusivamente en el contenido verificado de cada archivo y en las llamadas definidas en `_targets.R`.

### `R/.gitkeep`
- Archivo marcador de 2 bytes sin código R.

### `R/00_config_y_utils.R`
- **Rol:** Archivo central de configuración, constantes y utilidades compartidas; se carga automáticamente mediante `tar_source(files = "R")` en `_targets.R`.
- **Qué define:**
  - Esquema maestro de 29 variables: `TARGET_VAR` (`"ORIENTACION_MERCADO"`), `INDEX_TEMPORAL` (`"ANIO"`), `VARS_NUMERICAS` (7), `VARS_CATEGORICAS` (20), `VARS_PREDICTORAS` (27), subclasificaciones (`VARS_BIN_12`, `VARS_BIN_01`, `VARS_MULTICLASE`), `VARS_CONTEMPORANEAS` (4), `VARS_EX_ANTE` (23), `METADATOS_MUESTRALES`, `COLS_AUDITORIA_PARQUET` y `VARS_PROHIBIDAS_X`, más aserciones `stopifnot()` de consistencia interna.
  - Deflactor monetario `IPC_PERU_2015_2025` (base 2021 = 100) y función `deflactar_soles()`.
  - Diccionarios de etiquetas `ETIQUETAS_INEI` y `ETIQUETAS_VARIABLES`.
  - Lista `RUTAS_PROYECTO` y constantes `ANIOS_TRAIN` (`2015:2023`), `ANIO_VALID` (`2024`), `ANIO_TEST` (`2025`), `UMBRALES_SEGMENTO` (`c(0.15, 0.70)`), `SEMILLA_GLOBAL` (`2025`).
  - Funciones utilitarias: `resolver_ruta()`, `calcular_metricas_binarias()`, paleta `PALETA_PUBLICACION` y tema gráfico `tema_publicacion()` (usa `ggplot2::`).

### `R/01_unificar_y_auditar_fuentes.R`
- **Función principal:** `ejecutar_01_unificacion()`.
- **Paquetes cargados:** `DBI`, `duckdb`.
- **Qué hace:** Verifica encabezados de `data/raw/ENA_2014_2024.csv` y `data/raw/ENA_2025_consolidado.csv` (leyendo este último con `gzfile` y descomprimiéndolo en streaming por bloques de 8 MB), homologa 53 columnas mediante expresiones SQL `COALESCE`/`TRY_CAST` (con `P219_CANT_1`, `P219_CANT_2` y `P219_EQUIV_KG` tipadas como `DOUBLE`), procesa ambas fuentes vía DuckDB con `store_rejects = true` hacia archivos Parquet temporales, consolida la tabla `ena_2015_2025` (filtrando `ANIO >= 2015`) en `data/processed/ENA_2015_2025.duckdb`, ejecuta auditorías de rechazos, cobertura anual, `P219`/`CODIGO` y micro-superficies 2018, y aplica aserciones de conteo exacto (`3,843,598` y `2,445,214` filas crudas, `0` rechazos).
- **Salidas retornadas (vector nombrado de rutas):** `data/processed/ENA_2015_2025.duckdb`, `docs/diccionario_homologado_2015_2025.csv`, `results/04_exploracion/auditoria_unificacion_fuentes.csv`, `results/04_exploracion/auditoria_rechazos_csv.csv`, `results/04_exploracion/auditoria_ingesta_p219_y_codigo_01.csv`.

### `R/02_construir_variables_y_consolidar.R`
- **Función principal:** `ejecutar_02_ingenieria_variables()`.
- **Paquetes cargados:** `DBI`, `duckdb`.
- **Qué hace:** Conecta en modo `READ_ONLY` al archivo DuckDB producido por `01`, construye de manera determinista (`MIN`/`MAX`) el perfil a nivel Unidad Agropecuaria (`tmp_perfil_ua`) y los insumos del Cap. 200E por cultivo (`tmp_cap200e`), audita el salto estructural de `P212`/`P213` (excluyéndolas del dataset final), construye `ORIENTACION_MERCADO`, calcula `PRODUCCION_KG` real, limpia micro-superficies (`< 0.0001 ha`), aplica reglas INEI para `P214`, Cap. 1100 en empresas (`CODIGO = 2`) y experiencia `P101 > P1104_A`, deflacta `P1001A_TOTAL` con `IPC_PERU_2015_2025` verificando coincidencia exacta contra `deflactar_soles()`, ejecuta aserciones de integridad (universo exacto de `1,267,692` filas) y hash determinista, genera tablas de auditoría/diccionario y exporta el dataset final ordenado en formato Parquet (ZSTD).
- **Salidas retornadas:** `data/processed/dataset_modelo_2015_2025.parquet`, `docs/diccionario_variables_modelo_limpio.csv`, `results/04_exploracion/auditoria_nulos_2015_2025.csv`, `results/04_exploracion/auditoria_anual_2015_2025.csv`, `results/04_exploracion/auditoria_filtros_y_formulas_02.csv`, `results/04_exploracion/auditoria_calidad_29vars.csv`.

### `R/02b_eda_cientifico.R`
- **Función principal:** `ejecutar_02b_eda_cientifico()`.
- **Paquetes cargados:** `DBI`, `duckdb` (y `stats::`).
- **Qué hace:** Consulta el Parquet generado por `02` mediante DuckDB en memoria y produce cuatro tablas de análisis exploratorio previo al modelado: (1) descriptivos y prueba de Mann-Whitney por clase objetivo para `VARS_NUMERICAS` + `P1001A_TOTAL_NOMINAL`, (2) frecuencias, tasas de venta, Chi-cuadrado y V de Cramér para `VARS_CATEGORICAS`, (3) evolución temporal anual 2015–2025 y (4) matriz de correlaciones de Spearman entre variables numéricas.
- **Salidas retornadas:** `results/04_exploracion/eda_tabla1_numericas.csv`, `results/04_exploracion/eda_tabla1_categoricas.csv`, `results/04_exploracion/eda_evolucion_temporal_2015_2025.csv`, `results/04_exploracion/eda_correlaciones_spearman.csv`.

### `R/03_particion_temporal_e_imputacion.R`
- **Función principal:** `ejecutar_03_particion_temporal()`.
- **Paquetes cargados:** `DBI`, `duckdb`, `lightgbm` (uso opcional de `arrow` si está instalado, con fallback a `duckdb`; usa `stats::`).
- **Qué hace:** Carga el Parquet de `02`, asigna peso censal `1.0` a los registros de Empresas 2015 con `FACTOR_PRODUCTOR` nulo, valida aserciones de esquema (`1,267,692` filas, 27 predictoras, 23 ex-ante) y cero traslape de `LLAVE_UA_SIN_ANIO` entre splits temporales (`Train 2015–2023`, `Valid 2024`, `Test 2025`). Codifica matrices LightGBM ajustando reglas categóricas (`lgb.convert_with_rules`) únicamente en Train y preservando `NA` nativos; construye 3 folds Rolling-Origin (`Fold_2022`, `Fold_2023`, `Fold_2024`) con reglas por fold; prepara matrices GLM (`base_train_df`, `base_valid_df`, `base_test_df`) con niveles controlados, indicadores `_isNA`, imputación por mediana, winsorización P99.9, `log1p` y estandarización z-score ajustadas solo en Train; exporta los splits en `.rds` comprimidos y una tabla de auditoría.
- **Salidas retornadas:** `data/processed/split_lgb_train.rds`, `data/processed/split_lgb_valid.rds`, `data/processed/split_lgb_test.rds`, `data/processed/split_glm_data.rds`, `data/processed/split_rolling_folds.rds`, `results/04_exploracion/auditoria_particion_temporal.csv`.

### `R/04_entrenar_validar_lightgbm.R`
- **Función principal:** `ejecutar_04_entrenar_validar_modelos()` (más funciones auxiliares internas: `calc_curvas_ponderadas()`, `calc_logloss_w()`, `optimizar_umbral_mcc()`, `evaluar_metricas_modelo()`, `preprocesar_fold_glm()`, `ajustar_enet_temporal()`).
- **Paquetes cargados:** `DBI`, `duckdb`, `Matrix`, `glmnet`, `lightgbm`, `xgboost`.
- **Qué hace:** A pesar del nombre histórico del archivo, entrena y valida **6 modelos** (3 familias: `LightGBM`, `XGBoost` y `ElasticNet` × 2 escenarios: `Completo` de 27 variables y `Ex_Ante` de 23 variables), imponiendo aislamiento ciego respecto a Test 2025 (verifica que ninguna entrada referencie `lgb_test`, elimina slots de test de `split_glm_data.rds` y filtra `ANIO <= 2023` al leer el Parquet para los folds Rolling de ElasticNet). Evalúa Rolling-Origin 2022–2024 y Valid 2024 (muestral y ponderado por `FACTOR_PRODUCTOR`), selecciona el umbral óptimo congelado `tau*` maximizando MCC ponderado en Valid 2024, calcula calibración logística, guarda los 6 modelos verificando diferencia de recarga `< 1e-12`, exporta métricas/matrices de confusión, contrato RDS de predicciones en Valid 2024 y `sessionInfo()`.
- **Salidas retornadas:** `data/processed/valid_predicciones_6modelos.rds`, `results/05_modelamiento/metricas_rolling_origin_6modelos.csv`, `results/05_modelamiento/metricas_valid2024_6modelos.csv`, `results/05_modelamiento/matrices_confusion_valid2024_6modelos.csv`, `models/lgb_completo.rds`, `models/lgb_ex_ante.rds`, `models/xgb_completo.ubj`, `models/xgb_ex_ante.ubj`, `models/enet_completo.rds`, `models/enet_ex_ante.rds`, `results/05_modelamiento/metadatos_entrenamiento_sessionInfo.txt`.

### `R/05_evaluar_metricas_y_shap.R`
- **Función principal:** `ejecutar_05_evaluacion_test2025()` (más auxiliares: `calc_curvas_exactas_05()`, `calc_calibracion_deciles_05()`, `evaluar_modelo_05()`, `preparar_modelo_bootstrap()`, `evaluar_bloque_bootstrap()`).
- **Paquetes cargados:** `Matrix`, `glmnet`, `lightgbm`, `xgboost`.
- **Qué hace:** Pese a incluir `y_shap` en su nombre de archivo, el propio encabezado aclara que el cálculo SHAP se aisló en `R/06a`. Este script realiza la evaluación ciega única en Test Hold-out 2025 (`158,721` filas, `35,687` UAs) de los 6 modelos de `04`: verifica recarga exacta (`< 1e-12`) sobre Valid 2024, predice en Test 2025 usando los umbrales `tau*` congelados, calcula métricas ponderadas y muestrales, calibración logística, ECE y curvas por deciles, ejecuta bootstrap pareado estratificado por `LLAVE_UA` (`B = 1000` en bloques de 25) para IC 95% y 6 comparaciones pareadas entre modelos, y desagrega desempeño por `REGION`, `CCDD` (`n >= 100`) y `CODIGO`.
- **Salidas retornadas:** `data/processed/test2025_predicciones_6modelos.rds`, `results/06_evaluacion_test/metricas_test2025_6modelos_con_ic95.csv`, `results/06_evaluacion_test/comparacion_pareada_bootstrap_test2025.csv`, `results/06_evaluacion_test/curvas_calibracion_deciles_test2025.csv`, `results/06_evaluacion_test/matrices_confusion_test2025_6modelos.csv`, `results/06_evaluacion_test/metricas_subgrupos_test2025.csv`.

### `R/06a_calcular_shap.R`
- **Función principal:** `ejecutar_06a_calcular_shap()` (más auxiliares: `crear_logger_06a()`, `muestrear_estratificado_06a()`, `w_quantile_06a()`, `decodificar_cat_06a()`, `etiquetar_nivel_inei_06a()`, `calcular_direccion_shap_06a()`, `construir_tabla_importancia_06a()`, `calc_estabilidad_par_06a()`, `extraer_dependencia_variable_06a()`).
- **Paquetes cargados:** `Matrix`, `glmnet`, `lightgbm`, `xgboost` (y `data.table` condicional para `setDTthreads(8L)`).
- **Qué hace:** Configura límite de 8 hilos de CPU y calcula valores SHAP exactos en log-odds: (1) TreeSHAP nativo por bloques para los 4 modelos GBDT (`LightGBM` y `XGBoost`, `Completo` y `Ex_Ante`) en 100% de Test 2025 más muestras estratificadas `REGION × CODIGO` de Train (`100,000`) y Valid (`50,000`), verificando aditividad (`< 1e-4`) en 500 filas; (2) Linear SHAP exacto agrupado por variable original para `ElasticNet` (`Completo` y `Ex_Ante`) en Test 2025 sobre matrices dispersas; (3) estabilidad de rankings vía correlación de Spearman entre modelos y periodos; (4) curvas de dependencia no lineal, umbrales de cruce `SHAP = 0` e importancia por subgrupos (`REGION` y `CODIGO`); y (5) un artefacto `.rds` compacto con las matrices SHAP de LightGBM y el índice estratificado de 15,000 filas para beeswarm.
- **Salidas retornadas:** `data/processed/shap_test2025_lgb_completo_y_exante.rds`, `results/07_shap_y_graficos/shap_importancia_6modelos_test2025.csv`, `results/07_shap_y_graficos/shap_estabilidad_spearman_modelos_y_periodos.csv`, `results/07_shap_y_graficos/shap_dependencia_y_umbrales_test2025.csv`, `results/07_shap_y_graficos/shap_subgrupos_region_y_codigo_test2025.csv`, `results/07_shap_y_graficos/progreso_06a.log`.

### `R/06b_generar_graficos.R`
- **Función principal:** `ejecutar_06b_generar_graficos()` (más auxiliares: `crear_logger_06b()`, `extraer_leyenda_06b()`, `calc_beeswarm_offset_06b()`, `guardar_png_300dpi_06b()`).
- **Paquetes cargados:** `ggplot2`, `gridExtra` (usa además `grid::`, `grDevices::`, `scales::`, `stats::`, `utils::` y `data.table` condicional).
- **Qué hace:** Lee exclusivamente las 4 tablas CSV y el `.rds` SHAP de `06a` más `split_lgb_test.rds` de `03`, y genera 5 figuras científicas PNG a 300 DPI (validando que cada archivo supere 50 KB): comparación Top-12 de los 6 modelos, beeswarm doble (`n = 15,000`) Completo vs. Ex-Ante, cuadrícula 2×3 de curvas de dependencia no lineal y cruces `SHAP = 0`, estabilidad Spearman entre modelos y periodos, y heterogeneidad SHAP por `REGION` y `CODIGO`.
- **Salidas retornadas:** `results/07_shap_y_graficos/fig1_comparacion_6modelos_test2025.png`, `results/07_shap_y_graficos/fig2_shap_beeswarm_completo_vs_exante.png`, `results/07_shap_y_graficos/fig3_curvas_dependencia_no_lineal_top6.png`, `results/07_shap_y_graficos/fig4_estabilidad_spearman_modelos_y_periodos.png`, `results/07_shap_y_graficos/fig5_heterogeneidad_shap_region_y_codigo.png`, `results/07_shap_y_graficos/progreso_06b.log`.

### `R/07_simulacion_decisiones_2025.R`
- **Función principal:** `ejecutar_07_simulacion_decisiones()` (más auxiliares: `crear_logger_07()`, `w_mean_07()`).
- **Paquetes cargados:** `lightgbm` (y `data.table` condicional).
- **Qué hace:** Recarga el modelo `LightGBM_Completo` (`models/lgb_completo.rds`), verifica coincidencia `< 1e-12` frente a las predicciones Test 2025 de `05`, toma `cat_rules` de `03`, el umbral óptimo `tau*` de `05` y los umbrales de cruce `SHAP = 0` (`P217_SUP_ha` y `P1001A_TOTAL`) de `06a`. Ejecuta simulaciones contrafactuales vectorizadas sobre Test 2025 evaluando 11 palancas/paquetes (`P707_1`, `P214`, `P240`, `P238`, 3 paquetes combinados, `P901`, `P701`, `P704`, `P801`), segmenta el retorno por bandas de probabilidad base (`UMBRALES_SEGMENTO` y `tau*`), `REGION`, `CODIGO` y estratos de `P217_SUP_ha` anclados al umbral `SHAP = 0`, y compara 3 escenarios de asignación de cobertura frente a la línea base (con 0% de intervención sobre cultivos ya sobre el umbral).
- **Salidas retornadas:** `results/08_resultados/simulacion_palancas_2025.csv`, `results/08_resultados/simulacion_segmentacion_retorno_2025.csv`, `results/08_resultados/simulacion_escenarios_2025.csv`, `results/08_resultados/simulacion_region_area_2025.csv`, `data/processed/simulacion_decisiones_2025.rds`, `results/08_resultados/progreso_07.log`.

### `R/08_graficos_ejecutivos_2025.R`
- **Función principal:** `ejecutar_08_graficos_ejecutivos()` (más auxiliares: `crear_logger_08()`, `guardar_png_300dpi_08()`).
- **Paquetes cargados:** `ggplot2`, `gridExtra` (usa además `grid::`, `grDevices::`, `scales::`, `utils::` y `data.table` condicional).
- **Qué hace:** Lee únicamente las 4 tablas CSV y el resumen RDS producidos por `07` y genera 3 figuras ejecutivas PNG a 300 DPI (`> 50 KB`): ranking de impacto de palancas en Zona Gris y conversión nacional expandida, comparativa de los 3 escenarios de asignación junto con retorno marginal por banda de probabilidad base, y mapa de calor `REGION × Superficie Cosechada` anclado al umbral `SHAP = 0` junto con conversión por condición jurídica (`CODIGO`).
- **Salidas retornadas:** `results/08_resultados/ej_01_palancas_impacto_2025.png`, `results/08_resultados/ej_02_escenarios_y_segmentacion_2025.png`, `results/08_resultados/ej_03_heatmap_region_area_2025.png`, `results/08_resultados/progreso_08.log`.

### `R/09_renderizar_reporte_quarto.R`
- **Funciones:** `localizar_quarto_cli()` y `ejecutar_09_renderizar_quarto()`.
- **Paquetes cargados:** Ninguno (solo R base).
- **Qué hace:** Localiza el ejecutable de Quarto CLI (`Sys.which("quarto")` o rutas estándar en Windows), normaliza temporalmente `R_LIBS`, `TMP`, `TEMP` y `TMPDIR` (apuntando a `.tmp` y preservando la librería activa de `renv`), ejecuta `quarto render` sobre `reports/reporte_ena_2015_2025.qmd` mediante `system2()`, verifica que se generen tanto el `.pdf` como el `.html`, valida que el peso del PDF esté dentro del límite (`max_mb_pdf = 100`) y retorna ambas rutas relativas.
- **Salidas retornadas:** `c("reports/reporte_ena_2015_2025.pdf", "reports/reporte_ena_2015_2025.html")`.

---

## 6. Relaciones entre scripts (evidencia comprobada en el código)

### 6.1 Arranque y orquestación global

1. `.Rprofile` llama directamente a `source("renv/activate.R")`.
2. `_targets.R` ejecuta `tar_source(files = "R")`, cargando en el entorno global todas las constantes y funciones de los 12 scripts de `R/`.
3. **Ningún script dentro de `R/` llama a `source()` ni invoca funciones definidas en otros scripts de `R/` distintos de `R/00_config_y_utils.R`.** Toda la conexión entre etapas ocurre por dos mecanismos comprobados:
   - **Dependencia de símbolos compartidos** hacia `R/00_config_y_utils.R` (constantes, etiquetas y utilidades en memoria).
   - **Dependencia de artefactos en disco y grafo de targets** definida explícitamente en `_targets.R` (pasando vectores de rutas entre targets).

### 6.2 Grafo de dependencias de targets en `_targets.R`

```text
raw_14_24 ──┐
            ├──> out_01 (R/01) ──> out_02 (R/02) ──┬──> out_02b (R/02b) ─────────────────────────────┐
raw_2025  ──┘                                      │                                                 │
                                                   └──> out_03 (R/03)                                │
                                                          │                                          │
                        ┌─────────────────────────────────┼─────────────────────────────────┐        │
                        │ (splits + parquet de out_02)    │ (valid/test/glm)                │        │
                        v                                 │                                 │        │
                     out_04 (R/04) ───────────────────────┼──> out_05 (R/05)                │        │
                        │                                 │      │                          │        │
                        │ (modelos)                       │      │ (test_preds)             │        │
                        ├─────────────────────────────────┼──────┴──> out_06a (R/06a)       │        │
                        │                                 │             │         │         │        │
                        │                                 │   (lgb_test)│         │         │        │
                        │                                 ├─────────────┼──> out_06b (R/06b)│        │
                        │                                 │             │                   │        │
                        │ (lgb_completo)                  │             │ (shap_rds)        │        │
                        └─────────────────────────────────┴─────────────┴──> out_07 (R/07)  │        │
                                                                               │            │        │
                                                                               v            │        │
                                                                            out_08 (R/08)   │        │
                                                                               │            │        │
  qmd_reporte ("reports/reporte_ena_2015_2025.qmd") ───────────────────────────┴────────────┴──> out_09_reporte (R/09)
  (deps_archivos = list(out_02, out_02b, out_04, out_05, out_06a, out_06b, out_07, out_08))
```

### 6.3 Dependencias exactas hacia `R/00_config_y_utils.R`

| Script / Archivo | Símbolos de `R/00_config_y_utils.R` utilizados en el código |
|---|---|
| `_targets.R` | `resolver_ruta` |
| `R/01_unificar_y_auditar_fuentes.R` | `RUTAS_PROYECTO` |
| `R/02_construir_variables_y_consolidar.R` | `TARGET_VAR`, `INDEX_TEMPORAL`, `VARS_NUMERICAS`, `VARS_PREDICTORAS`, `VARS_BIN_12`, `VARS_BIN_01`, `METADATOS_MUESTRALES`, `COLS_AUDITORIA_PARQUET`, `IPC_PERU_2015_2025`, `deflactar_soles`, `ETIQUETAS_VARIABLES`, `RUTAS_PROYECTO`, `resolver_ruta` |
| `R/02b_eda_cientifico.R` | `TARGET_VAR`, `INDEX_TEMPORAL`, `VARS_NUMERICAS`, `VARS_CATEGORICAS`, `VARS_BIN_12`, `VARS_BIN_01`, `ETIQUETAS_INEI`, `ETIQUETAS_VARIABLES`, `RUTAS_PROYECTO`, `resolver_ruta` |
| `R/03_particion_temporal_e_imputacion.R` | `TARGET_VAR`, `VARS_NUMERICAS`, `VARS_CATEGORICAS`, `VARS_PREDICTORAS`, `VARS_EX_ANTE`, `METADATOS_MUESTRALES`, `RUTAS_PROYECTO`, `ANIOS_TRAIN`, `ANIO_VALID`, `ANIO_TEST`, `resolver_ruta` |
| `R/04_entrenar_validar_lightgbm.R` | `TARGET_VAR`, `INDEX_TEMPORAL`, `VARS_NUMERICAS`, `VARS_CATEGORICAS`, `VARS_PREDICTORAS`, `VARS_EX_ANTE`, `RUTAS_PROYECTO`, `ANIO_VALID`, `ANIO_TEST`, `SEMILLA_GLOBAL`, `resolver_ruta` |
| `R/05_evaluar_metricas_y_shap.R` | `VARS_PREDICTORAS`, `VARS_EX_ANTE`, `ETIQUETAS_INEI`, `ANIO_TEST`, `SEMILLA_GLOBAL` |
| `R/06a_calcular_shap.R` | `VARS_NUMERICAS`, `VARS_PREDICTORAS`, `VARS_BIN_12`, `VARS_BIN_01`, `VARS_EX_ANTE`, `ETIQUETAS_INEI`, `ETIQUETAS_VARIABLES`, `SEMILLA_GLOBAL` |
| `R/06b_generar_graficos.R` | `VARS_NUMERICAS`, `ETIQUETAS_VARIABLES`, `SEMILLA_GLOBAL`, `PALETA_PUBLICACION`, `tema_publicacion` |
| `R/07_simulacion_decisiones_2025.R` | `VARS_PREDICTORAS`, `ETIQUETAS_INEI`, `UMBRALES_SEGMENTO`, `SEMILLA_GLOBAL` |
| `R/08_graficos_ejecutivos_2025.R` | `SEMILLA_GLOBAL`, `PALETA_PUBLICACION`, `tema_publicacion` |
| `R/09_renderizar_reporte_quarto.R` | *(Ninguno)* |

### 6.4 Dependencias por artefactos entre scripts y reporte Quarto

| Consumidor | Productor(es) directos según `_targets.R` y código fuente | Artefactos consumidos |
|---|---|---|
| `R/01` (`out_01`) | `raw_14_24`, `raw_2025` | `data/raw/ENA_2014_2024.csv`, `data/raw/ENA_2025_consolidado.csv` |
| `R/02` (`out_02`) | `R/01` (`out_01`) | `data/processed/ENA_2015_2025.duckdb` |
| `R/02b` (`out_02b`) | `R/02` (`out_02`) | `data/processed/dataset_modelo_2015_2025.parquet` |
| `R/03` (`out_03`) | `R/02` (`out_02`) | `data/processed/dataset_modelo_2015_2025.parquet` |
| `R/04` (`out_04`) | `R/03` (`out_03`), `R/02` (`out_02`) | `split_lgb_train.rds`, `split_lgb_valid.rds`, `split_glm_data.rds`, `split_rolling_folds.rds`, `dataset_modelo_2015_2025.parquet` |
| `R/05` (`out_05`) | `R/03` (`out_03`), `R/04` (`out_04`) | `split_lgb_valid.rds`, `split_lgb_test.rds`, `split_glm_data.rds`, `valid_predicciones_6modelos.rds`, 6 archivos de modelos (`lgb_*.rds`, `xgb_*.ubj`, `enet_*.rds`) |
| `R/06a` (`out_06a`) | `R/03` (`out_03`), `R/04` (`out_04`), `R/05` (`out_05`) | `split_lgb_train.rds`, `split_lgb_valid.rds`, `split_lgb_test.rds`, `split_glm_data.rds`, 6 archivos de modelos, `test2025_predicciones_6modelos.rds` |
| `R/06b` (`out_06b`) | `R/06a` (`out_06a`), `R/03` (`out_03`) | 4 CSVs SHAP + `shap_test2025_lgb_completo_y_exante.rds` + `split_lgb_test.rds` |
| `R/07` (`out_07`) | `R/03` (`out_03`), `R/04` (`out_04`), `R/05` (`out_05`), `R/06a` (`out_06a`) | `split_lgb_train.rds`, `split_lgb_test.rds`, `lgb_completo.rds`, `test2025_predicciones_6modelos.rds`, `shap_test2025_lgb_completo_y_exante.rds` |
| `R/08` (`out_08`) | `R/07` (`out_07`) | 4 CSVs de simulación (`simulacion_*_2025.csv`) + `simulacion_decisiones_2025.rds` |
| `R/09` (`out_09_reporte`) y `reports/reporte_ena_2015_2025.qmd` | `out_02`, `out_02b`, `out_04`, `out_05`, `out_06a`, `out_06b`, `out_07`, `out_08` (vía `deps_archivos` en `_targets.R`, y lecturas directas en `reports/reporte_ena_2015_2025.qmd`) | `reports/reporte_ena_2015_2025.qmd` lee directamente CSVs de `results/04_exploracion/`, `results/05_modelamiento/`, `results/06_evaluacion_test/`, `results/07_shap_y_graficos/` (incluyendo `progreso_06a.log`), `results/08_resultados/`, más las 5 figuras de `06b` y las 3 figuras de `08` (y también lee `auditoria_rechazos_csv.csv` de `01` y `auditoria_particion_temporal.csv` de `03`, aunque `out_01` y `out_03` no figuran explícitamente en `deps_archivos` de `out_09_reporte`, sino solo de forma transitiva). |

### 6.5 Observaciones estructurales comprobadas en el código (sin modificaciones)

- **Función definida en `R/00` sin consumidores activos:** `calcular_metricas_binarias()` está definida en `R/00_config_y_utils.R`, pero no es llamada por ningún otro archivo del proyecto; `R/04` implementa sus propios helpers (`calc_curvas_ponderadas()`, `evaluar_metricas_modelo()`) y `R/05` implementa los suyos (`calc_curvas_exactas_05()`, `evaluar_modelo_05()`).
- **Rutas legadas en `RUTAS_PROYECTO` (`R/00_config_y_utils.R`):** Las claves `split_rds` (`split_temporal_preparado.rds`), `preds_rds` (`predicciones_evaluacion.rds`), `datos_graficos_rds` (`datos_para_graficos.rds`), `dir_evaluacion` (`results/07_evaluacion`), `modelo_full` (`models/modelo_lightgbm_completo.txt`) y `modelo_exante` (`models/modelo_lightgbm_ex_ante.txt`) no son utilizadas por los scripts actuales `R/03`–`R/08`, que emplean rutas por defecto propias y argumentos inyectados por `_targets.R`.
- **Nombres de archivo vs. contenido real:** `R/04_entrenar_validar_lightgbm.R` entrena LightGBM, XGBoost y ElasticNet (6 modelos), y `R/05_evaluar_metricas_y_shap.R` no calcula SHAP (aislado en `R/06a_calcular_shap.R`).

---

## 7. Alcance de la verificación: hechos comprobados vs. información no verificada

### 7.1 Hechos comprobados directamente

- Árbol de carpetas y subcarpetas del proyecto (excluyendo el detalle individual de subcarpetas temporales `Rtmp*`, los paquetes instalados en `renv/library/` y objetos binarios en `_targets/objects/`).
- Inventario completo de los 13 archivos de `R/` y lectura íntegra de los 12 scripts `.R`.
- Lectura íntegra de `_targets.R`, `renv.lock`, `renv/settings.json`, `.Rprofile` y `.Renviron`.
- Búsqueda dirigida de referencias de lectura en `reports/reporte_ena_2015_2025.qmd`.

### 7.2 Elementos no revisados / no verificados (por alcance y reglas de la tarea)

- **Ejecución del pipeline y estado de caché de `{targets}`:** No se ejecutó ningún script ni comando de `{targets}`, por lo que no se verificó si los targets están actualizados o si el pipeline corre sin errores actualmente.
- **Librería física en `renv/library/`:** No se listaron los paquetes efectivamente instalados en `renv/library/windows/R-4.6/x86_64-w64-mingw32/`; únicamente se auditó lo registrado en `renv.lock` (por lo que no se verificó si `glmnet`, `xgboost` o `arrow` están instalados en disco fuera del lockfile).
- **Datos crudos, bases y resultados pesados:** No se leyó el contenido de `data/raw/`, `data/processed/`, `models/`, `results/`, `docs/` ni `auditorias/`.
- **Subcarpeta `informe_reproducible_ena/pipeline_r/`:** Se comprobó la existencia de `_targets.R`, `renv.lock` y `R/00`–`R/08` dentro de dicha carpeta, pero no se comparó su contenido línea a línea contra los archivos de la raíz del proyecto.
- **Documentos auxiliares en raíz:** No se leyó el contenido de `README.md`, `articulo_ena_ieee.tex`, `matriz_citas_anotada.md`, `referencias_ena.bib` ni el cuerpo narrativo completo de `reports/reporte_ena_2015_2025.qmd` (solo sus líneas de lectura de resultados/figuras).
