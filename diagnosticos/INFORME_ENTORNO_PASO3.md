# Informe de Diagnóstico del Entorno del Proyecto (Paso 3)

- **Proyecto:** Ciencia de Datos – Encuesta Nacional Agropecuaria (ENA 2015–2025)
- **Raíz auditada:** `C:/Users/pc/Downloads/data_science/Data_Science_`
- **Fecha de ejecución:** `2026-11-30 16:57:22 -05`
- **Motor utilizado:** `R version 4.6.1 (2026-06-24 ucrt)` (`C:/Program Files/R/R-4.6.1`) — estrictamente solo R (sin Python)
- **Modo de auditoría:** Estrictamente solo lectura fuera de `diagnosticos/`
- **Script reproducible:** `diagnosticos/40_diagnostico_entorno.R`
- **Salidas tabulares generadas (`diagnosticos/salidas/`):**
  - `v5_01_arbol_raiz.csv` (523 filas)
  - `v5_02_rlibs_paquetes.csv` (206 filas)
  - `v5_03_paquetes_necesarios.csv` (26 filas)
  - `v5_04_archivos_grandes.csv` (8 filas)
  - `v5_05_duckdb_parquet.csv` (6 filas)
  - `v5_06_artefactos_clasificados.csv` (189 filas)

> **Convención de rigor:** Cada afirmación está explícitamente etiquetada como **`HECHO`** (verificado directamente mediante salida real de R 4.6.1) o **`INTERPRETACIÓN`** (juicio técnico derivado de los hechos observados).

---

## 1. Resumen Ejecutivo

1. **`HECHO`** El proyecto ocupa **14,199.04 MB (13.87 GiB)** en **9,926 archivos regulares** y cuenta con **131.03 GiB (134,172.70 MB)** libres en `C:`; el 94.8 % del peso reside en `data/` (13,461.43 MB, de los cuales `data/raw/ENA_2014_2024.csv` pesa 12,011.94 MB). *(Evidencia: `v5_01_arbol_raiz.csv`, `cmd /c dir /-c .`)*
2. **`HECHO`** **No existe ninguna carpeta llamada `Rlibs`** en ninguna de las 11 ubicaciones verificadas (proyecto, padre, usuario, `Documents`, `OneDrive`, `C:/`, `C:/R`). Existen en cambio dos librerías de paquetes no-sistema activas/presentes: la librería del proyecto `renv/library/windows/R-4.6/x86_64-w64-mingw32` (231.63 MB, **81 paquetes**) y la librería de usuario por defecto `C:/Users/pc/AppData/Local/R/win-library/4.6` (226.43 MB, **125 paquetes**), además de una instalación antigua `C:/R/R-4.4.1/library` (91 paquetes). *(Evidencia: `v5_02_rlibs_paquetes.csv`)*
3. **`HECHO`** Al ejecutar `Rscript` normal desde la raíz, **`.Rprofile` sí activa `renv`** (`RENV_LOADED: TRUE`) y R usa exclusivamente `renv/library/...` + `C:/Program Files/R/R-4.6.1/library`. En `Rscript --vanilla`, `renv` no se carga y R pasa a usar `C:/Users/pc/AppData/Local/R/win-library/4.6`. No existen `.Renviron` ni `.Rprofile` de usuario (`~`, `Documents`, `OneDrive`), y no hay secretos expuestos en `.Renviron`, `reports/.Renviron`, `.Rprofile` ni `git config --global --list`. *(Evidencia: T3 y T6)*
4. **`HECHO`** `renv.lock` (`R 4.6.1`, 63 paquetes, CRAN) **difiere significativamente** de `renv/library` (81 paquetes): hay **20 paquetes instalados no registrados en el lock** (entre ellos `xgboost 3.2.1.1`, `glmnet 5.2` y `languageserver 0.3.22`), `renv::status()` reporta 9 paquetes en estado inconsistente (`arrow` usado pero ausente; `glmnet`, `xgboost`, `foreach`, `iterators`, `Rcpp`, `RcppEigen`, `shape`, `survival` no registrados), y **53 de 81 paquetes** de `renv/library` fueron compilados con `R 4.6.2` pese a ejecutarse en `R 4.6.1`. *(Evidencia: T2, T4)*
5. **`HECHO`** De los **26 paquetes necesarios** (T5), **13 están disponibles dentro del entorno activo `renv/library`**, **1 adicional (`lintr 3.4.0`) existe solo en `R_LIBS_USER`** (inaccesible al activar `renv`), y **12 faltan por completo** (`tarchetypes`, `arrow`, `checkmate`, `pointblank`, `logger`, `testthat`, `quarto`, `recipes`, `yardstick`, `survey`, `shapviz`, `httpgd`). `xgboost 3.2.1.1` **sí soporta categóricas nativas con factores R** directamente en `data.frame` (`feature_type: c,int`, verificado en memoria). *(Evidencia: `v5_03_paquetes_necesarios.csv`)*
6. **`HECHO`** `git` (`2.49.0.windows.1`), `quarto` (`1.11.9`) y `R` (`4.6.1`) están instalados; `.git/` **no existe** y `.gitignore` sí existe (49 líneas). Hay **8 archivos > 50 MiB** (4 de ellos > 100 MiB y `models/enet_completo.rds` en 98.14 MiB / 102.91 MB decimal); **7 están cubiertos por `.gitignore`, pero `diagnosticos/cache/raw_2014_2024_diag.parquet` (66.73 MB) NO está ignorado**. *(Evidencia: `v5_04_archivos_grandes.csv`, T6)*
7. **`HECHO`** Existe 1 base DuckDB (`data/processed/ENA_2015_2025.duckdb`, 167.76 MB) que, abierta en `read_only = TRUE` y `memory_limit='3GB'`, contiene 1 tabla (`main.ena_2015_2025`, **6,091,850 filas**), junto a 5 archivos `.parquet` (1 en `data/processed/` y 4 en `diagnosticos/cache/`). No existe ninguna extensión Quarto `_extensions/` ni ningún archivo `.cls` de IEEE en el proyecto (solo `articulo_ena_ieee.tex` en LaTeX puro). *(Evidencia: `v5_05_duckdb_parquet.csv`, T10)*
8. **`INTERPRETACIÓN`** Antes de ejecutar `git init` y reconstruir el pipeline v2, resulta prioritario: (a) añadir `diagnosticos/cache/` y `diagnosticos/cache_pdfs/` a `.gitignore`, (b) limpiar ~1.40 GiB de artefactos regenerables v1 (`data/processed/`, `models/`, `_targets/`, `results/`, copias duplicadas en `informe_reproducible_ena/pipeline_r/`), y (c) sanear `.Renviron` (`.tmp/renv`) y sincronizar `renv.lock` con los 12–13 paquetes faltantes.

---

## 2. Resultados Detallados por Tarea (T1–T10)

### T1. Inventario de la raíz (hasta 2 niveles) y espacio libre en disco

- **`HECHO`** El inventario completo de niveles 1 y 2 consta de **523 entradas** registradas en `diagnosticos/salidas/v5_01_arbol_raiz.csv`, cubriendo **9,926 archivos regulares** que suman **14,199.04 MB (13.87 GiB)**.
- **`HECHO`** Espacio libre en disco `C:` reportado por `cmd /c dir /-c .`:
  ```text
  10 archivos         396485 bytes
  14 dirs    140690268160 bytes libres
  ```
  Equivalente a **140,690,268,160 bytes = 134,172.70 MB (MiB) = 131.03 GiB** (140.69 GB decimal).

#### Tabla T1.1 — Árbol Nivel 1 (raíz completa)

| Ruta (Nivel 1) | Tipo | Tamaño (MB / MiB) | Archivos internos | Fecha modificación |
|---|---|---:|---:|---|
| `.gitignore` | archivo | 0.0006 | 1 | 2026-11-22 20:45:53 |
| `.Renviron` | archivo | 0.0002 | 1 | 2026-11-22 20:57:24 |
| `.Rprofile` | archivo | 0.0000 | 1 | 2026-11-19 11:38:51 |
| `.tmp` | carpeta | 127.6678 | 3,880 | 2026-11-30 16:57:20 |
| `_targets` | carpeta | 28.9352 | 13 | 2026-11-19 13:49:50 |
| `_targets.R` | archivo | 0.0067 | 1 | 2026-11-23 09:37:50 |
| `articulo_ena_ieee.tex` | archivo | 0.0678 | 1 | 2026-11-23 15:43:27 |
| `auditorias` | carpeta | 0.3986 | 3 | 2026-11-27 11:40:25 |
| `data` | carpeta | 13,461.4335 | 34 | 2026-11-19 11:07:16 |
| `diagnosticos` | carpeta | 115.5473 | 165 | 2026-11-30 16:42:30 |
| `docs` | carpeta | 0.0349 | 6 | 2026-11-19 11:19:52 |
| `INFORME_INICIAL_ESTRUCTURA_PROYECTO.md` | archivo | 0.0485 | 1 | 2026-11-27 11:23:54 |
| `informe_reproducible_ena` | carpeta | 6.4249 | 53 | 2026-11-23 16:57:21 |
| `matriz_citas_anotada.md` | archivo | 0.0798 | 1 | 2026-11-23 10:47:04 |
| `models` | carpeta | 209.5211 | 9 | 2026-11-23 00:38:29 |
| `R` | carpeta | 0.2779 | 13 | 2026-11-23 09:14:03 |
| `README.md` | archivo | 0.0019 | 1 | 2026-11-19 11:07:32 |
| `referencias_ena.bib` | archivo | 0.0152 | 1 | 2026-11-23 10:30:32 |
| `renv` | carpeta | 231.6666 | 5,661 | 2026-11-19 11:38:51 |
| `renv.lock` | archivo | 0.1575 | 1 | 2026-11-23 00:15:00 |
| `reports` | carpeta | 11.5073 | 16 | 2026-11-23 16:50:00 |
| `results` | carpeta | 5.2459 | 63 | 2026-11-23 01:22:32 |
| **TOTAL** | **22 entradas** | **14,199.04** | **9,926** | — |

#### Tabla T1.2 — Desglose Nivel 2 (subcarpetas y elementos principales; detalle íntegro en `v5_01_arbol_raiz.csv`)

| Carpeta Nivel 1 | Entradas Nivel 2 (resumen exacto desde `v5_01_arbol_raiz.csv`) |
|---|---|
| `.tmp/` (404 entradas) | `.tmp/renv` (carpeta, 114.6064 MB), `.tmp/t1.rds` (0.0157 MB), **310 carpetas `Rtmp*`** y **92 archivos `Rscript*`** (~13.05 MB acumulados). |
| `_targets/` (5 entradas) | `.gitignore` (0.0003 MB), `meta/` (0.0113 MB, 3 arch.), `objects/` (28.9130 MB, 3 arch.), `user/` (0 MB, 0 arch.), `workspaces/` (0.0106 MB, 6 arch.). |
| `auditorias/` (3 archivos) | `INFORME_AUDITORIA_INTEGRAL.md` (0.1324 MB), `INFORME_SEGUNDA_AUDITORIA_INTEGRAL.md` (0.1097 MB), `PLAN_ARQUITECTURA_Y_MATRIZ_TRAZABILIDAD.md` (0.1565 MB). |
| `data/` (2 carpetas) | `data/raw/` (**12,118.7897 MB**, 18 arch., 2026-11-28), `data/processed/` (**1,342.6438 MB**, 16 arch., 2026-11-23). |
| `diagnosticos/` (30 entradas) | `cache/` (104.1492 MB, 4 arch.), `cache_pdfs/` (7.3635 MB, 32 arch.), `salidas/` (3.4457 MB, 102 arch.), 23 scripts (`00_` a `40_`) y 4 informes `.md` previos. |
| `docs/` (6 archivos) | `.gitkeep` (0 MB), `articulos_cientificos_lightgbm.csv` (0.0060 MB), `.md` (0.0069 MB), `diccionario_homologado_2015_2025.csv` (0.0044 MB), `diccionario_variables_modelo_limpio.csv` (0.0023 MB), `documentacion_tecnica_pipeline.txt` (0.0153 MB). |
| `informe_reproducible_ena/` (10 entradas) | `.gitignore`, `.quarto/` (0.0798 MB, 5 arch.), `_quarto.yml`, `datos/` (0.2097 MB, 21 arch.), `figuras/` (2.7054 MB, 8 arch.), `informe_reproducible_ena.pdf` (2.9342 MB), `.qmd` (0.0385 MB), `pipeline_r/` (0.4387 MB, 13 arch.), `README.md`, `referencias_ena.bib`. |
| `models/` (9 archivos) | `.gitkeep`, `enet_completo.rds` (98.1385 MB), `enet_ex_ante.rds` (79.2206 MB), `modelo_lightgbm_completo.txt` (9.0201 MB), `modelo_lightgbm_ex_ante.txt` (8.6924 MB), `xgb_completo.ubj` (5.7906 MB), `lgb_completo.rds` (3.7935 MB), `xgb_ex_ante.ubj` (3.1836 MB), `lgb_ex_ante.rds` (1.6817 MB). |
| `R/` (13 archivos) | `.gitkeep` y 12 scripts del pipeline (`00_config_y_utils.R` a `09_renderizar_reporte_quarto.R`, total 0.2779 MB). |
| `renv/` (4 entradas) | `.gitignore` (0.0001 MB), `activate.R` (0.0398 MB), `library/` (**231.6263 MB**, 5,658 arch.), `settings.json` (0.0005 MB). |
| `reports/` (9 entradas) | `.gitkeep`, `.quarto/` (0.0035 MB), `.Renviron` (0.0002 MB), `figuras/` (2.7054 MB, 8 arch.), `referencias_ena.bib` (0.0151 MB), `reporte_ena_2015_2025.html` (5.6297 MB), `.pdf` (3.0870 MB), `.qmd` (0.0608 MB), `typst-template.typ` (0.0055 MB). |
| `results/` (6 carpetas) | `04_exploracion/` (0.0285 MB, 14 arch.), `05_modelamiento/` (0.0158 MB, 4 arch.), `06_evaluacion_test/` (0.0790 MB, 5 arch.), `07_evaluacion/` (1.0463 MB, 15 arch.), `07_shap_y_graficos/` (2.1108 MB, 11 arch.), `08_resultados/` (1.9655 MB, 14 arch.). |

---

### T2. Carpeta `Rlibs` y librerías R detectadas

- **`HECHO`** Se verificaron **11 rutas candidatas** para una carpeta llamada `Rlibs` (además de búsqueda recursiva en el árbol del proyecto y extracción de `R_LIBS` en `.Renviron`). **No existe ninguna carpeta llamada `Rlibs` (`0` encontradas)**:
  - `C:/Users/pc/Downloads/data_science/Data_Science_/Rlibs` → no existe
  - `C:/Users/pc/Downloads/data_science/Rlibs` → no existe
  - `C:/Users/pc/Rlibs` → no existe
  - `C:/Users/pc/Documents/Rlibs` → no existe
  - `C:/Users/pc/Documentos/Rlibs` → no existe
  - `C:/Users/pc/OneDrive/Documents/Rlibs` → no existe
  - `C:/Users/pc/OneDrive/Documentos/Rlibs` → no existe
  - `C:/Users/pc/Downloads/Rlibs` → no existe
  - `C:/Users/pc/Desktop/Rlibs` → no existe
  - `C:/Rlibs` → no existe
  - `C:/R/Rlibs` → no existe
- **`HECHO`** En su lugar, las librerías reales de paquetes R existentes en el sistema son las siguientes (el listado completo paquete + versión + `Built` de las dos librerías no-sistema —**206 registros**— quedó documentado en `diagnosticos/salidas/v5_02_rlibs_paquetes.csv` con `es_carpeta_rlibs = FALSE`):

| Etiqueta | Ruta real | ¿Es `Rlibs`? | Tamaño (MB) | Nº paquetes | Compilados (`Built`) |
|---|---|---|---:|---:|---|
| `renv_project_library` | `C:/Users/pc/Downloads/data_science/Data_Science_/renv/library/windows/R-4.6/x86_64-w64-mingw32` | No | 231.63 | 81 | 28 con `R 4.6.1`, **53 con `R 4.6.2`** |
| `R_LIBS_USER_default` | `C:/Users/pc/AppData/Local/R/win-library/4.6` | No | 226.43 | 125 | 112 con `R 4.6.1`, 13 con `R 4.6.2` |
| `R_4.6.1_system_library` | `C:/Program Files/R/R-4.6.1/library` | No | 75.65 | 30 | Base + recommended de R 4.6.1 |
| `R_4.4.1_system_library` | `C:/R/R-4.4.1/library` | No | *(no sumado)* | 91 | Instalación previa de R 4.4.1 |

- **`INTERPRETACIÓN`** La presencia de **53 paquetes compilados con `R 4.6.2`** dentro de `renv/library` (y 13 en `R_LIBS_USER_default`) bajo un motor `R 4.6.1` se explica porque CRAN sirve binarios Windows para la rama `4.6` compilados con el patch más reciente (`4.6.2`). Suele ser compatible binariamente en la misma rama menor (`4.6.x`), pero genera advertencias de versión en R y conviene tenerlo documentado.

---

### T3. Configuración de R (`.Renviron`, `.Rprofile`, `.libPaths()`)

#### Archivos `.Renviron` y `.Rprofile` (proyecto y usuario)

- **`HECHO`** Contenido literal (enmascarado; no contenía secretos) de `.Renviron` del proyecto (`165 bytes`):
  ```ini
  01 | TMP=.tmp
  02 | TEMP=.tmp
  03 | TMPDIR=.tmp
  04 | RENV_PATHS_ROOT=.tmp/renv
  05 | RENV_PATHS_SANDBOX=.tmp/renv/sandbox
  06 | RENV_CONFIG_SANDBOX_ENABLED=FALSE
  07 | RENV_CONFIG_SYNCHRONIZED_CHECK=FALSE
  ```
- **`HECHO`** Contenido literal de `.Rprofile` del proyecto (`27 bytes`):
  ```r
  01 | source("renv/activate.R")
  ```
- **`HECHO`** Adicionalmente, se detectó un segundo archivo `reports/.Renviron` (`180 bytes`, sin secretos) que replica la misma configuración con rutas relativas `../.tmp`:
  ```ini
  01 | TMP=../.tmp
  02 | TEMP=../.tmp
  03 | TMPDIR=../.tmp
  04 | RENV_PATHS_ROOT=../.tmp/renv
  05 | RENV_PATHS_SANDBOX=../.tmp/renv/sandbox
  06 | RENV_CONFIG_SANDBOX_ENABLED=FALSE
  07 | RENV_CONFIG_SYNCHRONIZED_CHECK=FALSE
  ```
- **`HECHO`** Archivos de usuario verificados (`~` = `C:/Users/pc`, `C:/Users/pc/Documents`, `C:/Users/pc/OneDrive/Documents`, `C:/Users/pc/OneDrive/Documentos`): **no existe ningún `.Renviron` ni `.Rprofile` de usuario**. Tampoco están definidas `R_ENVIRON_USER` ni `R_PROFILE_USER`.

#### Salida de `.libPaths()` en ejecución limpia desde la raíz

- **`HECHO`** **(a) `Rscript` normal desde la raíz** (exit code `0`):
  ```text
  [1] "C:/Users/pc/Downloads/data_science/Data_Science_/renv/library/windows/R-4.6/x86_64-w64-mingw32"
  [2] "C:/Program Files/R/R-4.6.1/library"
  RENV_LOADED: TRUE RENV_PROJECT: C:/Users/pc/Downloads/data_science/Data_Science_
  ```
- **`HECHO`** **(b) `Rscript --vanilla` desde la raíz** (exit code `0`):
  ```text
  [1] "C:/Users/pc/AppData/Local/R/win-library/4.6"
  [2] "C:/Program Files/R/R-4.6.1/library"
  RENV_LOADED: FALSE RENV_PROJECT:
  ```
- **`HECHO`** **Conclusión T3:** En una sesión normal desde la raíz del proyecto, **`renv` SÍ se activa** a través de `.Rprofile`, y R utiliza realmente la librería aislada del proyecto `renv/library/windows/R-4.6/x86_64-w64-mingw32` (más la librería del sistema `C:/Program Files/R/R-4.6.1/library`). La librería de usuario `C:/Users/pc/AppData/Local/R/win-library/4.6` queda excluida salvo que se invoque `Rscript --vanilla` o fuera del proyecto.

---

### T4. Estado de `renv` y `renv.lock`

- **`HECHO`** Estructura de `renv/`:
  - `dir.exists("renv")` = `TRUE`
  - `file.exists("renv/activate.R")` = `TRUE` (`41,698 bytes`, `renv 1.3.1`)
  - Contenido directo de `renv/`: `.gitignore`, `activate.R`, `library/`, `settings.json` (`snapshot.type = "implicit"`, `use.cache = true`).
- **`HECHO`** Metadatos de `renv.lock` (`165,145 bytes`, última modificación `2026-11-23 00:15:00`):
  - **Versión de R:** `4.6.1`
  - **Nº de paquetes registrados:** `63`
  - **Repositorio:** `CRAN = https://cloud.r-project.org`
- **`HECHO`** Salida literal de `renv::status()` (ejecutado en modo solo lectura dentro de `tryCatch`, exit code `0`):
  ```text
  The following package(s) are in an inconsistent state:

   package   installed recorded used
   arrow     n         n        y   
   foreach   y         n        y   
   glmnet    y         n        y   
   iterators y         n        y   
   Rcpp      y         n        y   
   RcppEigen y         n        y   
   shape     y         n        y   
   survival  y         n        y   
   xgboost   y         n        y   

  See `?renv::status` for advice on resolving these issues.
  ```
- **`HECHO`** Comparación directa `renv.lock` (63 paquetes) vs `renv/library/windows/R-4.6/x86_64-w64-mingw32` (81 paquetes):

| Categoría de comparación | Cantidad | Detalle exacto |
|---|---:|---|
| En `renv.lock` e instalados en `renv/library` con **misma versión** | 61 | Coincidencia exacta 100 % |
| En `renv.lock` e instalados con **versión distinta** | 0 | Ninguna discrepancia de versión entre los 61 comunes |
| En `renv.lock` pero **no en `renv/library`** | 2 | `codetools (0.2-20)`, `lattice (0.22-9)` *(son paquetes `recommended` presentes en `C:/Program Files/R/R-4.6.1/library`)* |
| Instalados en `renv/library` pero **no en `renv.lock`** | **20** | `brew (1.0-10)`, `collections (0.3.12)`, `commonmark (2.0.0)`, `desc (1.4.3)`, `foreach (1.5.2)`, `glmnet (5.2)`, `iterators (1.0.14)`, `languageserver (0.3.22)`, `pkgbuild (1.4.8)`, `pkgload (1.5.3)`, `Rcpp (1.1.2)`, `RcppEigen (0.3.4.0.2)`, `rdtools (0.1.0)`, `roxygen2 (8.1.1)`, `rprojroot (2.1.1)`, `shape (1.4.6.1)`, `stringi (1.8.9)`, `xgboost (3.2.1.1)`, `xml2 (1.6.0)`, `xmlparsedata (1.0.5)` |

- **`HECHO`** **¿Difiere el lock de lo instalado?** **SÍ.** Existen 20 paquetes instalados en `renv/library` que no figuran en `renv.lock` (incluyendo paquetes críticos del pipeline como `xgboost` y `glmnet`, más `languageserver` y sus dependencias), y `arrow` está referenciado en el código pero no está instalado ni en el lock.
- **`INTERPRETACIÓN`** Como `.Renviron` fija `RENV_CONFIG_SYNCHRONIZED_CHECK=FALSE`, `renv` no avisa al usuario al iniciar R de que el entorno está desincronizado respecto a `renv.lock`, ocultando esta deriva en sesiones interactivas.

---

### T5. Paquetes necesarios y soporte categórico de `xgboost`

- **`HECHO`** Inventario completo de los **26 paquetes solicitados** (evidencia en `diagnosticos/salidas/v5_03_paquetes_necesarios.csv`):
  - **13/26 instalados y visibles en el entorno activo `renv/library`** (`10` en `renv.lock`, `3` fuera del lock: `xgboost`, `glmnet`, `languageserver`).
  - **1/26 (`lintr 3.4.0`) instalado ÚNICAMENTE en `R_LIBS_USER`** (`C:/Users/pc/AppData/Local/R/win-library/4.6`) — **NO visible** al correr `Rscript` normal con `renv`.
  - **12/26 NO instalados** en ninguna librería accesible ni registrados en `renv.lock`.

| # | Paquete | Instalado | Versión instalada | Librería(s) donde reside | En `renv.lock` | Versión lock | Visible con `renv` |
|---:|---|---|---|---|---|---|---|
| 1 | `targets` | SI | `1.12.0` | `renv/library/...` | SI | `1.12.0` | Sí |
| 2 | `tarchetypes` | **NO** | — | — | NO | — | No |
| 3 | `renv` | SI | `1.3.1` | `renv/library/...`; `R_LIBS_USER` | SI | `1.3.1` | Sí |
| 4 | `DBI` | SI | `1.3.0` | `renv/library/...`; `R_LIBS_USER` | SI | `1.3.0` | Sí |
| 5 | `duckdb` | SI | `2.0.0` | `renv/library/...` | SI | `2.0.0` | Sí |
| 6 | `arrow` | **NO** | — | — | NO | — | No |
| 7 | `data.table` | SI | `1.18.6.1` | `renv/library/...`; `R_LIBS_USER` | SI | `1.18.6.1` | Sí |
| 8 | `yaml` | SI | `2.3.12` | `renv/library/...`; `R_LIBS_USER` | SI | `2.3.12` | Sí |
| 9 | `glue` | SI | `1.8.1` | `renv/library/...`; `R_LIBS_USER` | SI | `1.8.1` | Sí |
| 10 | `fs` | SI | `2.1.0` | `renv/library/...`; `R_LIBS_USER` | SI | `2.1.0` | Sí |
| 11 | `checkmate` | **NO** | — | — | NO | — | No |
| 12 | `pointblank` | **NO** | — | — | NO | — | No |
| 13 | `logger` | **NO** | — | — | NO | — | No |
| 14 | `testthat` | **NO** | — | — | NO | — | No |
| 15 | `lintr` | SI *(solo usuario)* | `3.4.0` | `C:/Users/pc/AppData/Local/R/win-library/4.6` | NO | — | **No** |
| 16 | `quarto` | **NO** | — | — | NO | — | No |
| 17 | `lightgbm` | SI | `4.7.0` | `renv/library/...` | SI | `4.7.0` | Sí |
| 18 | `xgboost` | SI | `3.2.1.1` | `renv/library/...` | **NO** | — | Sí |
| 19 | `glmnet` | SI | `5.2` | `renv/library/...` | **NO** | — | Sí |
| 20 | `recipes` | **NO** | — | — | NO | — | No |
| 21 | `yardstick` | **NO** | — | — | NO | — | No |
| 22 | `survey` | **NO** | — | — | NO | — | No |
| 23 | `shapviz` | **NO** | — | — | NO | — | No |
| 24 | `ggplot2` | SI | `4.0.3` | `renv/library/...`; `R_LIBS_USER` | SI | `4.0.3` | Sí |
| 25 | `languageserver` | SI | `0.3.22` (`renv`); `0.3.20` (`R_LIBS_USER`) | `renv/library/...`; `R_LIBS_USER` | **NO** | — | Sí (`0.3.22`) |
| 26 | `httpgd` | **NO** | — | — | NO | — | No |

#### Verificación específica de soporte categórico nativo en `xgboost`

- **`HECHO`** La versión instalada en `renv/library` es **`xgboost 3.2.1.1`** (`Built: R 4.6.2`).
- **`HECHO`** **Sí soporta categóricas nativas con factores R.** En XGBoost R `3.x`, `xgb.DMatrix()` acepta directamente un `data.frame` con columnas `factor` sin necesitar el argumento legado `enable_categorical` (que ya no forma parte de `formals(xgb.DMatrix)`). Verificado mediante ejecución real en memoria:
  - `dm <- xgboost::xgb.DMatrix(data = data.frame(cat = factor(c('a','b','a','b','c','a')), num = 1:6), label = c(0,1,0,1,0,1))`
  - `xgboost::getinfo(dm, "feature_type")` devolvió **`c,int`** (confirmando tipificación nativa categórica `"c"` para el factor).
  - `xgboost::xgb.train(params = list(objective = "binary:logistic", tree_method = "hist", max_depth = 2), data = dm, nrounds = 2, verbose = 0)` + `predict(bst, dm)` completó exitosamente (`n_preds = 6`).

---

### T6. Herramientas externas, `.git/` y `.gitignore`

- **`HECHO`** Versiones y estado detectados:

| Herramienta / Elemento | Resultado literal |
|---|---|
| `git --version` | `git version 2.49.0.windows.1` |
| `quarto --version` | `1.11.9` |
| `R.version.string` | `R version 4.6.1 (2026-06-24 ucrt)` |
| `Rscript --version` | `Rscript (R) version 4.6.1 (2026-06-24)` |
| `dir.exists('.git')` | `FALSE` (el proyecto **aún no es un repositorio Git**) |
| `file.exists('.gitignore')` | `TRUE` (`604 bytes`, 49 líneas) |
| `git config --global --list` *(enmascarado)* | `user.email=brian.fss821@gmail.com` / `user.name=Brian` *(sin tokens/claves)* |

- **`HECHO`** Contenido literal de `.gitignore`:
  ```gitignore
  01 | # --- Datos y modelos (ignorar contenido, rastrear .gitkeep) ---
  02 | data/raw/*
  03 | !data/raw/.gitkeep
  04 | 
  05 | data/processed/*
  06 | !data/processed/.gitkeep
  07 | 
  08 | models/*
  09 | !models/.gitkeep
  10 | 
  11 | # --- DuckDB ---
  12 | *.duckdb
  13 | *.duckdb.wal
  14 | *.duckdb.tmp
  15 | 
  16 | # --- R / RStudio / Positron ---
  17 | .Rproj.user
  18 | .Rhistory
  19 | .RData
  20 | .Ruserdata
  21 | *.Rproj
  22 | .Renviron
  23 | .tmp/
  24 | 
  25 | # --- targets ---
  26 | _targets/
  27 | 
  28 | # --- renv ---
  29 | renv/library/
  30 | renv/local/
  31 | renv/staging/
  32 | renv/python/
  33 | 
  34 | # --- Quarto ---
  35 | .quarto/
  36 | *_files/
  37 | *.html
  38 | *.pdf
  39 | *.docx
  40 | 
  41 | # --- VS Code ---
  42 | .vscode/
  43 | 
  44 | # --- Carpeta legacy / librerías locales ---
  45 | revision/
  46 | 
  47 | # --- Sistema operativo ---
  48 | .DS_Store
  49 | Thumbs.db
  ```

---

### T7. Archivos grandes (> 50 MB)

- **`HECHO`** Se detectaron **8 archivos > 50 MiB (52,428,800 bytes)** en todo el proyecto, y **0 archivos adicionales** entre 50 MB decimal (50,000,000 bytes) y 50 MiB. *(Evidencia: `diagnosticos/salidas/v5_04_archivos_grandes.csv`)*

| # | Ruta | Tamaño (MiB) | Tamaño (bytes) | Fecha modificación | > 100 MiB (límite rechazo GitHub) | ¿Cubierto por `.gitignore` actual? |
|---:|---|---:|---:|---|---|---|
| 1 | `data/raw/ENA_2014_2024.csv` | 12,011.9410 | 12,595,433,011 | 2026-11-14 15:21:25 | **SÍ** | Sí (`data/raw/*`) |
| 2 | `data/processed/split_temporal_preparado.rds` | 827.8967 | 868,112,646 | 2026-11-19 12:50:44 | **SÍ** | Sí (`data/processed/*`) |
| 3 | `data/processed/dataset_modelo_2015_2025.csv` | 178.4724 | 187,141,857 | 2026-11-19 12:50:34 | **SÍ** | Sí (`data/processed/*`) |
| 4 | `data/processed/ENA_2015_2025.duckdb` | 167.7617 | 175,910,912 | 2026-11-22 22:21:33 | **SÍ** | Sí (`data/processed/*` y `*.duckdb`) |
| 5 | `models/enet_completo.rds` | 98.1385 | 102,905,683 | 2026-11-23 00:36:07 | No *(102.91 MB decimal; muy cerca de 100 MiB = 104.86 MB)* | Sí (`models/*`) |
| 6 | `models/enet_ex_ante.rds` | 79.2206 | 83,068,860 | 2026-11-23 00:38:43 | No *(> 50 MiB aviso GitHub)* | Sí (`models/*`) |
| 7 | `data/raw/ENA_2025_consolidado.csv` | 74.1529 | 77,754,926 | 2026-11-14 15:34:16 | No *(> 50 MiB aviso GitHub)* | Sí (`data/raw/*`) |
| 8 | `diagnosticos/cache/raw_2014_2024_diag.parquet` | 66.7260 | 69,967,271 | 2026-11-28 15:56:07 | No *(> 50 MiB aviso GitHub)* | **NO** |

---

### T8. Archivos `.duckdb` y `.parquet`

- **`HECHO`** Se hallaron **1 archivo `.duckdb`** y **5 archivos `.parquet`** (y `0` auxiliares `.duckdb.wal`/`.duckdb.tmp`). `DBI` (`1.3.0`) y `duckdb` (`2.0.0`) estaban instalados; la conexión se ejecutó estrictamente con `read_only = TRUE` y `config = list(memory_limit = "3GB")` (DuckDB reportó `current_setting('memory_limit') = 2.7 GiB`, equivalente a 3 GB decimal). *(Evidencia: `diagnosticos/salidas/v5_05_duckdb_parquet.csv`)*

| Ruta | Tipo | Tamaño (MB) | Fecha modificación | Esquema | Tabla | Tipo objeto | Nº filas | `memory_limit` aplicado | Estado |
|---|---|---:|---|---|---|---|---:|---|---|
| `data/processed/ENA_2015_2025.duckdb` | `duckdb` | 167.7617 | 2026-11-22 22:21:33 | `main` | `ena_2015_2025` | `BASE TABLE` | **6,091,850** | `2.7 GiB` (`3GB`) | `OK` |
| `data/processed/dataset_modelo_2015_2025.parquet` | `parquet` | 14.6912 | 2026-11-22 22:21:53 | — | — | — | — | — | `OK` |
| `diagnosticos/cache/raw_2014_2024_diag.parquet` | `parquet` | 66.7260 | 2026-11-28 15:56:07 | — | — | — | — | — | `OK` |
| `diagnosticos/cache/raw_2025_diag.parquet` | `parquet` | 15.1780 | 2026-11-28 15:56:55 | — | — | — | — | — | `OK` |
| `diagnosticos/cache/v4_extra_14_24.parquet` | `parquet` | 15.9061 | 2026-11-28 21:20:43 | — | — | — | — | — | `OK` |
| `diagnosticos/cache/v4_extra_2025.parquet` | `parquet` | 6.3392 | 2026-11-28 21:21:43 | — | — | — | — | — | `OK` |

---

### T9. Inventario de artefactos viejos y clasificación (`INTERPRETACIÓN`)

- **`HECHO`** Las carpetas `paper/` y `manuscrito/` **no existen** (`dir.exists('paper') = FALSE`, `dir.exists('manuscrito') = FALSE`). Los artefactos de reporte/manuscrito del proyecto residen actualmente en `reports/` (16 archivos), `informe_reproducible_ena/` (53 archivos) y 3 archivos sueltos en la raíz (`articulo_ena_ieee.tex`, `matriz_citas_anotada.md`, `referencias_ena.bib`).
- **`HECHO`** Se inventariaron **189 archivos** en total y se cruzó cada nombre/ruta con `R/*.R` (12 scripts) y `_targets.R`. El listado íntegro archivo por archivo, con fecha, tamaño, referencia en código y clasificación, está en `diagnosticos/salidas/v5_06_artefactos_clasificados.csv`. No se borró ni movió ningún archivo.

#### Tabla T9.1 — Resumen por carpeta y clasificación (`INTERPRETACIÓN`)

| Grupo | `CONSERVAR` (n / MB) | `CANDIDATO A BORRAR` (n / MB) | `DUDA` (n / MB) | Razón general (`INTERPRETACIÓN`) |
|---|---:|---:|---:|---|
| `_targets/` | 0 / 0.000 | 13 / 28.935 | 0 / 0.000 | Caché `{targets}` del pipeline v1; regenerable e ignorado por `.gitignore`. |
| `auditorias/` | 3 / 0.399 | 0 / 0.000 | 0 / 0.000 | Informes y plan de arquitectura; trazabilidad documental clave. |
| `data/processed/` | 1 / 0.000 | 14 / 1,174.882 | 1 / 167.762 | Conservar `.gitkeep`; `ENA_2015_2025.duckdb` en `DUDA` hasta validar v2; demás `.rds`/`.csv`/`.parquet` v1 regenerables. |
| `docs/` | 3 / 0.007 | 0 / 0.000 | 3 / 0.028 | Conservar `.gitkeep` y diccionarios homologados; revisar vigencia de reseña LightGBM y `.txt` de pipeline v1. |
| `informe_reproducible_ena/` | 0 / 0.000 | 19 / 3.453 | 34 / 2.972 | `CANDIDATO A BORRAR`: caché `.quarto/`, PDF y copias duplicadas en `pipeline_r/`; `DUDA`: `.qmd`, datos y figuras v1 (archivar o retirar). |
| `models/` | 1 / 0.000 | 8 / 209.521 | 0 / 0.000 | Conservar `.gitkeep`; los 8 modelos serializados son del pipeline v1 previo a correcciones. |
| `raiz` *(archivos sueltos)* | 7 / 0.215 | 0 / 0.000 | 3 / 0.163 | Ver detalle en Tabla T9.2. |
| `reports/` | 0* / 0.000 | 14* / 11.431 | 2 / 0.076 | `CANDIDATO A BORRAR`: `.quarto/`, `.html`, `.pdf`, figuras derivadas v1; `DUDA`: `.qmd` y `.bib` v1 (*nota: `reports/.gitkeep` de 2 bytes conviene **CONSERVAR** si se mantiene la carpeta). |
| `results/` | 3 / 0.000 | 60 / 5.246 | 0 / 0.000 | Conservar 3 `.gitkeep`; 14 archivos de `results/07_evaluacion/` son legacy sin referencias en código y 46 son salidas regenerables v1. |
| **TOTAL** | **18 / 0.621 MB** | **128 / 1,433.468 MB** | **43 / 171.001 MB** | **~1.40 GiB recuperables limpiando candidatos v1 (sin tocar `data/raw` ni `diagnosticos/`).** |

> **`HECHO`** `data/raw/` (12,118.79 MB, 18 archivos) y `diagnosticos/` (115.55 MB, 165 archivos) quedaron fuera de limpieza como activos base (`INTERPRETACIÓN`: **CONSERVAR** `data/raw/` y los scripts/informes/salidas de `diagnosticos/`, evaluando ignorar en Git `diagnosticos/cache/` y `diagnosticos/cache_pdfs/`).

#### Tabla T9.2 — Detalle de archivos sueltos en la raíz

| Archivo en raíz | Tamaño (MB) | Fecha modificación | Referenciado en `R/*.R` / `_targets.R` (`HECHO`) | Clasificación (`INTERPRETACIÓN`) | Razón en una línea (`INTERPRETACIÓN`) |
|---|---:|---|---|---|---|
| `.gitignore` | 0.0006 | 2026-11-22 20:45:53 | No | `CONSERVAR` | Reglas base de exclusión Git (requiere ampliar antes de `git init`). |
| `.Renviron` | 0.0002 | 2026-11-22 20:57:24 | No | `CONSERVAR` | Configuración local de temporales/`renv` (ignorada en Git; revisar al reparar `renv`). |
| `.Rprofile` | 0.0000 | 2026-11-19 11:38:51 | No | `CONSERVAR` | Activa `renv/activate.R` al abrir el proyecto. |
| `_targets.R` | 0.0067 | 2026-11-23 09:37:50 | Sí (`R/00_config_y_utils.R`) | `CONSERVAR` | Grafo declarativo principal del pipeline `{targets}`. |
| `README.md` | 0.0019 | 2026-11-19 11:07:32 | No | `CONSERVAR` | Documentación de entrada del repositorio. |
| `renv.lock` | 0.1575 | 2026-11-23 00:15:00 | No | `CONSERVAR` | Lockfile de reproducibilidad (requiere reparación/snapshot tras instalar faltantes). |
| `INFORME_INICIAL_ESTRUCTURA_PROYECTO.md` | 0.0485 | 2026-11-27 11:23:54 | No | `CONSERVAR` | Auditoría inicial de estructura; recomendable reubicar luego en `auditorias/` o `docs/`. |
| `articulo_ena_ieee.tex` | 0.0678 | 2026-11-23 15:43:27 | No | `DUDA` | Borrador de artículo IEEE con métricas v1; conservar como referencia textual/plantilla sin mezclar con resultados v2. |
| `matriz_citas_anotada.md` | 0.0798 | 2026-11-23 10:47:04 | No | `DUDA` | Matriz bibliográfica útil para el paper, pero suelta en raíz y basada en narrativa v1. |
| `referencias_ena.bib` | 0.0152 | 2026-11-23 10:30:32 | No | `DUDA` | Base BibTeX reutilizable (duplicada además en `reports/` e `informe_reproducible_ena/`); consolidar en una sola ruta. |

---

### T10. Plantilla IEEE para Quarto (`_extensions/`, `.tex`, `.cls`)

- **`HECHO`** Resultados de la búsqueda recursiva en todo el proyecto:

| Elemento buscado | Encontrado | Detalle exacto (`HECHO`) |
|---|---|---|
| Directorios `_extensions/` | **0** | No existe ninguna extensión Quarto instalada en el proyecto (ni `quarto-journals/ieee` ni otra). |
| Archivos `.cls` (en todo el proyecto) | **0** | No existe `IEEEtran.cls` ni ningún otro `.cls` local en el proyecto. |
| Archivos `.tex` (fuera de `.tmp`/`renv`) | **1** | `articulo_ena_ieee.tex` (`0.0678 MB`, `2026-11-23`): documento LaTeX independiente con `\documentclass[conference]{IEEEtran}`, `\IEEEauthorblockN`, `\IEEEauthorblockA`. |
| Archivos `.qmd` / `_quarto.yml` | **3** | `reports/reporte_ena_2015_2025.qmd`, `informe_reproducible_ena/informe_reproducible_ena.qmd` (ambos solo especifican `bibliographystyle: ieee`, no formato IEEE de Quarto) e `informe_reproducible_ena/_quarto.yml` (sin menciones IEEE). |

- **`INTERPRETACIÓN`** Actualmente el proyecto **no cuenta con una plantilla IEEE para Quarto**. Cuando se desee migrar el manuscrito a Quarto IEEE, habrá que instalar una extensión (p. ej. `quarto add quarto-journals/ieee` en la fase de configuración) o proveer explícitamente un parcial/plantilla LaTeX + `IEEEtran.cls` en la distribución TeX.

---

## 3. Riesgos Detectados (Priorizados)

1. **ALTO — Desincronización y deriva silenciosa de `renv` (`HECHO` + `INTERPRETACIÓN`)**
   - `HECHO`: `renv.lock` registra 63 paquetes pero `renv/library` tiene 81 (20 fuera del lock, incluidos `xgboost 3.2.1.1` y `glmnet 5.2` usados activamente por `R/`). `renv::status()` reporta 9 inconsistencias (`arrow` usado pero no instalado). Además, `.Renviron` tiene `RENV_CONFIG_SYNCHRONIZED_CHECK=FALSE` y 53/81 paquetes de `renv/library` fueron compilados bajo `R 4.6.2`.
   - `INTERPRETACIÓN`: Si otro entorno ejecuta `renv::restore()`, el pipeline fallará de inmediato por ausencia de `xgboost`, `glmnet` y `arrow`.

2. **ALTO — Riesgo de subir archivos > 50 MB / cachés pesados al hacer `git init` (`HECHO` + `INTERPRETACIÓN`)**
   - `HECHO`: `.gitignore` **no ignora** `diagnosticos/cache/` (4 `.parquet`, **104.15 MB** en total, con `raw_2014_2024_diag.parquet` de **66.73 MB** > umbral de advertencia 50 MiB de GitHub), ni `diagnosticos/cache_pdfs/` (7.36 MB), ni `*.parquet`, ni `*.rds` fuera de `data/processed/` y `models/`. Por otro lado, 4 archivos superan 100 MiB (hasta 12.01 GB) y `models/enet_completo.rds` pesa 98.14 MiB (102.91 MB decimal); todos ellos dependen de que `.gitignore` no sea omitido ni sobrescrito.
   - `INTERPRETACIÓN`: Un `git add .` inmediato tras `git init` incluiría ~111.5 MB de cachés de diagnóstico y copias duplicadas en `informe_reproducible_ena/pipeline_r/`, inflando el historial Git desde el primer commit.

3. **MEDIO — Aislamiento y posible confusión entre `R_LIBS_USER` y `renv/library` (sin `Rlibs`) (`HECHO` + `INTERPRETACIÓN`)**
   - `HECHO`: No existe `Rlibs`, pero coexisten `renv/library` (81 paquetes) y `C:/Users/pc/AppData/Local/R/win-library/4.6` (125 paquetes). `lintr 3.4.0` solo existe en `R_LIBS_USER` (invisible bajo `renv`), y `languageserver` tiene versiones distintas (`0.3.22` vs `0.3.20`). Además existe `C:/R/R-4.4.1` (91 paquetes).
   - `INTERPRETACIÓN`: Ejecutar scripts con `--vanilla` o desde subdirectorios sin `.Rprofile` cargará paquetes y versiones diferentes a las del proyecto; los linters/herramientas de desarrollo no estarán disponibles dentro de `renv` hasta instalarlos en el proyecto o configurar `external.libraries`.

4. **MEDIO — `.tmp/` mezcla temporales desechables con la caché raíz de `renv` (`HECHO` + `INTERPRETACIÓN`)**
   - `HECHO`: `.Renviron` y `reports/.Renviron` fijan `TMP=.tmp` y `RENV_PATHS_ROOT=.tmp/renv`. Hoy `.tmp/` pesa 127.67 MB (3,880 archivos): 114.61 MB corresponden a `.tmp/renv` y ~13.05 MB a 310 carpetas `Rtmp*` + 92 archivos `Rscript*` acumulados.
   - `INTERPRETACIÓN`: Si durante una limpieza se borra `.tmp/` completo, se destruye la caché local de `renv` (`.tmp/renv`), obligando a redescargar paquetes; conviene separar `RENV_PATHS_ROOT` fuera de `.tmp/` (p. ej. caché estándar de usuario) antes de limpiar temporales.

5. **MEDIO — Brecha de dependencias para pipeline v2 y plantilla IEEE (`HECHO` + `INTERPRETACIÓN`)**
   - `HECHO`: Faltan 12 paquetes solicitados en todo el sistema (`tarchetypes`, `arrow`, `checkmate`, `pointblank`, `logger`, `testthat`, `quarto`, `recipes`, `yardstick`, `survey`, `shapviz`, `httpgd`) más `lintr` dentro de `renv`, y faltan `_extensions/` y `.cls` de IEEE para Quarto.
   - `INTERPRETACIÓN`: El entorno actual no está listo para ejecutar validación con `pointblank`/`checkmate`, testing con `testthat`, encuestas ponderadas con `survey` ni renderización Quarto IEEE hasta completar la fase de instalación controlada.

6. **BAJO — Secretos y credenciales (`HECHO`)**
   - `HECHO`: No se hallaron tokens, claves API ni contraseñas en `.Renviron`, `reports/.Renviron`, `.Rprofile` ni `git config --global --list` (solo `user.name=Brian` y `user.email=brian.fss821@gmail.com`). `.Renviron` ya está en `.gitignore`.

---

## 4. Lo NO Verificado y Por Qué

1. **Contenido interno y conteo de filas de los 5 archivos `.parquet` y CSV crudos en `data/raw/`:** La tarea T8 solicitó explícitamente tablas y nº de filas únicamente para los archivos `.duckdb`; no se leyeron filas de los `.parquet` ni de `ENA_2014_2024.csv` (12 GB) para mantener la auditoría liviana y acotada al alcance.
2. **Compilación real de `articulo_ena_ieee.tex` y renderizado de los `.qmd` con Quarto:** No se ejecutaron `quarto render` ni `pdflatex`/`tinytex` porque generarían archivos auxiliares/compilados (`.pdf`, `.html`, `.aux`, `.log`) violando el modo estrictamente solo lectura.
3. **Presencia de `IEEEtran.cls` en la distribución TeX global del sistema operativo (p. ej. TinyTeX/MiKTeX en `AppData`):** La tarea T10 acota la búsqueda al árbol del proyecto; verificar la distribución TeX del sistema queda para la etapa de configuración del manuscrito.
4. **Búsqueda de `Rlibs` fuera de las 11 rutas estándar/candidatas o en otras unidades de disco distintas a `C:`:** Se auditaron proyecto, carpeta padre, `HOME`/`USERPROFILE`, `Documents`, `Documentos`, `OneDrive`, `Downloads`, `Desktop`, `C:/` y `C:/R`, así como rutas declaradas en `.Renviron`; no se realizó un escaneo completo de todo el disco `C:` ni de unidades externas por costo de I/O y alcance.
5. **Credenciales en Windows Credential Manager (`git credential-manager`) o `.gitconfig` de sistema (`--system`):** No se consultaron almacenes de credenciales del sistema operativo por seguridad y alcance.
6. **Referencias dinámicas en código (T9):** El cruce con `R/*.R` y `_targets.R` usa coincidencia textual literal por nombre de archivo y ruta relativa; nombres muy genéricos (`meta`, `process`, `INDEX`) pueden producir coincidencias incidentales de texto, mientras que nombres construidos dinámicamente con `paste0()`/`sprintf()` podrían no coincidir literalmente.

---

## 5. Cómo Reproducir

Desde la raíz del proyecto (`C:/Users/pc/Downloads/data_science/Data_Science_`), ejecutar con R 4.6.1:

```powershell
Rscript diagnosticos/40_diagnostico_entorno.R
```

- **Requisitos:** Solo `R 4.6.1` y los paquetes ya presentes en `renv/library` (`base`, `utils`, `tools`, `jsonlite`, `DBI`, `duckdb`, `xgboost`). No requiere conexión a internet ni instala paquetes.
- **Salidas regeneradas:** Sobrescribe exclusivamente los 6 CSV en `diagnosticos/salidas/` (`v5_01_arbol_raiz.csv` a `v5_06_artefactos_clasificados.csv`) e imprime en consola toda la evidencia literal de T1–T10.
- **Nota técnica sobre `.tmp/`:** Al invocar `Rscript` normal (sin `--vanilla`), `.Renviron` dirige `TMP`/`TEMP` a `.tmp/`, por lo que el propio runtime de R crea y limpia su subcarpeta temporal de sesión `Rtmp*` dentro de `.tmp/`.

---

## 6. Checklist Final

- [x] **No se modificó, movió ni borró ningún archivo fuera de `diagnosticos/`.** — **SÍ.** Evidencia (`HECHO`): se verificaron tamaños y fechas `mtime` tras la ejecución y permanecen intactos `.gitignore` (604 B, `2026-11-22 20:45:53`), `.Renviron` (165 B, `2026-11-22 20:57:24`), `.Rprofile` (27 B, `2026-11-19 11:38:51`), `renv.lock` (165,145 B, `2026-11-23 00:15:00`), `_targets.R` (7,019 B, `2026-11-23 09:37:50`), `renv/activate.R` (41,698 B, `2026-11-19 11:38:51`), `renv/settings.json` (520 B, `2026-11-19 11:38:51`) y `data/processed/ENA_2015_2025.duckdb` (175,910,912 B, `2026-11-22 22:21:33`). *(Nota: las escrituras propias del script se limitaron exclusivamente a `diagnosticos/40_diagnostico_entorno.R`, los 6 CSV `diagnosticos/salidas/v5_*.csv` y este informe; la variación de timestamp de `.tmp/` corresponde únicamente al directorio temporal nativo `Rtmp*` que R abre al leer `TMP=.tmp` de `.Renviron`.)*
- [x] **No se instaló ni actualizó ningún paquete.** — **SÍ.** Evidencia (`HECHO`): el script `diagnosticos/40_diagnostico_entorno.R` no contiene ninguna llamada a `install.packages`, `remove.packages`, `update.packages` ni funciones de instalación de `renv`; el conteo en `renv/library` se mantuvo exactamente en `81` paquetes (`231.63 MB`) antes y después de la auditoría.
- [x] **No se ejecutó ningún comando `git` que escriba ni ninguna función `renv` que modifique.** — **SÍ.** Evidencia (`HECHO`): solo se ejecutaron `git --version` y `git config --global --list` (ambos solo lectura; `dir.exists('.git')` sigue siendo `FALSE`) y `renv::status()` dentro de `tryCatch` (solo lectura; `renv.lock` y `renv/settings.json` conservaron sus fechas exactas).
- [x] **Todos los secretos quedaron enmascarados.** — **SÍ.** Evidencia (`HECHO`): `40_diagnostico_entorno.R` aplica `mask_secrets()` a `.Renviron`, `.Rprofile`, variables de entorno y `git config --global --list`; además, se comprobó que dichos archivos no contienen tokens, contraseñas ni claves privadas.
- [x] **Cada afirmación tiene evidencia y está marcada `HECHO`/`INTERPRETACIÓN`.** — **SÍ.** Evidencia (`HECHO`): todas las secciones del informe (resumen, T1–T10, riesgos y checklist) separan explícitamente `HECHO` (con salidas reales de R y referencia a los 6 CSV `v5_*.csv`) e `INTERPRETACIÓN`.
- [x] **Se usó solo R.** — **SÍ.** Evidencia (`HECHO`): toda la auditoría, inventario, consultas DuckDB (`read_only = TRUE`, `memory_limit='3GB'`), prueba en memoria de `xgboost` y generación de los 6 CSV se ejecutaron exclusivamente con `Rscript` de `R version 4.6.1 (2026-06-24 ucrt)` sin invocar Python en ningún paso.
