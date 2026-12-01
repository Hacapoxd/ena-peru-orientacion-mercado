# INFORME DE AUDITORÍA INTEGRAL CIENTÍFICA, ESTADÍSTICA Y DE INGENIERÍA DE DATOS EN R

---

## 1. Portada e identificación del proyecto

| Campo | Detalle verificado |
|---|---|
| **Proyecto auditado** | Modelado Predictivo Tabular, Explicabilidad TreeSHAP y Simulación Contrafactual de la Orientación Comercial Agrícola en el Perú (ENA 2015–2025) |
| **Directorio raíz del workspace** | `c:/Users/pc/Downloads/data_science/Data_Science_` |
| **Autores registrados en reportes** | Anderson Brian Flores Suaña, Harrison Capia Tintaya, Danny Christian Lopez Pajsi (FINESI – Universidad Nacional del Altiplano de Puno) |
| **Lenguaje y ecosistema principal** | R `4.6.1` (`x86_64-w64-mingw32/x64`, Windows 11), `targets 1.12.0`, `renv 1.3.1`, `duckdb 2.0.0`, `lightgbm 4.7.0`, `xgboost 3.2.1.1`, `glmnet 5.2`, `ggplot2 4.0.3`, Quarto/Typst |
| **Volumen de datos verificado** | Crudo total: **6,288,812** filas (`ENA_2014_2024.csv`: 3,843,598 filas, 12.60 GB; `ENA_2025_consolidado.csv`: 2,445,214 filas, 77.75 MB gzip); serie 2015–2025: **6,091,850** filas; matriz analítica limpia: **1,267,692** cultivos cosechados (281,462 UAs anuales; 254,896 UAs sin año) |
| **Cantidad real de archivos R auditados** | **13 archivos R activos del pipeline** (`_targets.R` + 12 módulos en `R/`), totalizando **6,856 líneas** (6,687 en `R/` + 169 en `_targets.R`). Adicionalmente existen **12 copias duplicadas** en `informe_reproducible_ena/pipeline_r/` (11 scripts `00`–`08` + `_targets.R`, sin `09`), 1 archivo autogenerado (`renv/activate.R`, 1,423 líneas) y 2 documentos `.qmd` con bloques R embebidos (`reports/reporte_ena_2015_2025.qmd` y `informe_reproducible_ena/informe_reproducible_ena.qmd`) |
| **Tipo de auditoría** | Independiente, crítica, exhaustiva, de solo lectura (cero modificaciones a archivos originales y cero operaciones destructivas sobre datos) |
| **Fecha de auditoría** | 2026-11-26 |
| **Entregable único** | `auditorias/INFORME_AUDITORIA_INTEGRAL.md` |

---

## 2. Resumen ejecutivo

### Diagnóstico general honesto

El proyecto muestra un **nivel de esfuerzo técnico y ambición científica superior al promedio académico**: implementa procesamiento fuera de memoria sobre 12.6 GB de microdatos CSV mediante DuckDB, separación temporal *Out-of-Time* (`2015–2023` / `2024` / `2025`), comparación de tres familias de modelos en escenarios `Completo` y `Ex-Ante`, verificación de serialización (`< 1e-12`), verificación de aditividad TreeSHAP (`< 1e-4`), orquestación mediante `targets` y publicación dinámica en Quarto.

Sin embargo, una auditoría forense línea por línea y sobre los datos/artefactos reales demuestra que **las auditorías previas que calificaron el proyecto como “correcto” omitieron defectos críticos de validez científica, inferencia estadística, ingeniería de Machine Learning, reproducibilidad y gobernanza de artefactos**. El proyecto **NO es reproducible desde cero en su estado actual** y contiene **sesgos metodológicos de alto impacto en sus conclusiones sustantivas**.

### Los 7 hallazgos más graves (todos verificados con evidencia directa)

1. **[CRÍTICO — Reproducibilidad rota] `renv.lock` omite `glmnet` y `xgboost` (2 de las 3 librerías centrales de ML):** Verificado directamente sobre `renv.lock` (63 paquetes) y `_targets.R` L8. Además, `.Renviron` desactiva la sincronización (`RENV_CONFIG_SYNCHRONIZED_CHECK=FALSE`, `RENV_CONFIG_SANDBOX_ENABLED=FALSE`) y redirige `RENV_PATHS_ROOT=.tmp/renv`. Ejecutar `renv::restore()` seguido de `targets::tar_make()` en un entorno limpio **fallará inmediatamente**. Peor aún, `informe_reproducible_ena/pipeline_r/_targets.R` llama a `ejecutar_09_renderizar_quarto()` pero omite `R/09_renderizar_reporte_quarto.R`, por lo que el paquete autocontenido tampoco ejecuta.
2. **[CRÍTICO — Falacia causal y sesgo de mediación post-tratamiento en `R/07`]:** Las “simulaciones contrafactuales” de política pública (`R/07_simulacion_decisiones_2025.R`) intervienen columnas individuales sobre el modelo puramente predictivo **`LightGBM_Completo` (27v)** —que incluye variables contemporáneas/post-cosecha (`P217_SUP_ha`, `PRODUCCION_KG`, `P1001A_TOTAL`, `P707_1`)— manteniendo fijos los mediadores productivos. En los propios CSV del proyecto (`shap_importancia_6modelos_test2025.csv`) se comprueba **inversión de signo (paradoja de Simpson / sesgo de mediador/colisionador)**: en `LightGBM_Ex_Ante`, `P701` (capacitación), `P801` (asociatividad) y `P104_SUP_ha` tienen efecto **positivo (`+`)** hacia la venta; al condicionar por cosecha y gasto en `LightGBM_Completo`, los tres **invierten su signo a negativo (`-`)**. Con base en ese artefacto, `R/07` y `R/08` concluyen que capacitación (`-0.83 p.p.`), asistencia técnica (`-0.02 p.p.`) y asociatividad (`-1.74 p.p.`) tienen “retorno nulo/negativo”, mientras atribuyen `+12.19 p.p.` a `P707_1` (variable simultánea a la venta con causalidad inversa severa) y `+29.77 p.p.` a `P214` (sin ajustar `P1001A_TOTAL` ni `PRODUCCION_KG`, creando perfiles fuera de distribución).
3. **[CRÍTICO — Error de representación categórica en XGBoost (`R/04` y `R/06a`)]:** `R/04` (L566–617) pasa a `xgboost::xgb.DMatrix()` la matriz numérica `X_train_lgb` codificada a enteros `1..K` por `lightgbm::lgb.convert_with_rules()` **sin activar `enable_categorical = TRUE`, sin factores y sin *one-hot encoding***. En consecuencia, XGBoost trata las **20 variables categóricas nominales** —incluidos los 25 departamentos (`CCDD`), lengua materna (`P1106`), conducción (`P208`) y región (`REGION`)— como **variables continuas ordinales arbitrarias**. Lo mismo ocurre al calcular su TreeSHAP en `R/06a` (L557).
4. **[CRÍTICO — Inferencia muestral subestimada y `ESTRATO` perdido por omisión en ingesta]:** Aunque `ESTRATO` **existe en ambos CSV crudos** (`ENA_2014_2024.csv` y `ENA_2025_consolidado.csv`), `R/01` **nunca lo incluyó en `especificacion`**, produciendo 100% `NULL` en el Parquet (`0/1,267,692`). Además, aunque `R/00` L87 define `NSEGM` como *“unidad primaria de muestreo / conglomerado para bootstrap real”*, `R/05` remuestrea por **`LLAVE_UA` (35,687 UAs)** en lugar de **`NSEGM` (10,020 conglomerados PSU)**. Verificamos analíticamente sobre las predicciones reales de Test 2025 que el error estándar ponderado del Brier Score agrupado por PSU (`0.003253`) es **1.15× mayor** que agrupado por UA (`0.002821`) y **1.65× mayor** que bajo IID (`0.001970`); por tanto, los IC 95% publicados subestiman la incertidumbre real en ~15%.
5. **[ALTO — Cambio de dominio no tratado en `CODIGO = 2` (Empresas) y `CCDD = NA`]:** En `Train (2015–2023)`, `CODIGO = 2` está ausente en 2021–2023, representa solo **0.12% del peso total** (`sum_w = 90,433` vs `74,350,925`) y tiene **0 casos con `CCDD = NA`**. En `Valid 2024` y `Test 2025`, el **100% de las Empresas (`4,372` y `4,297`) tienen `CCDD = NA`** (anonimización INEI) y peso `1.0` (`0.04%` del peso total). En `ElasticNet`, `R/03` L333–334 reasigna silenciosamente el **100% de las empresas agropecuarias del Perú en 2024–2025 al departamento modal de Train: `CCDD = 5` (Ayacucho)**, provocando severa descalibración (`Calib_Intercepto = -0.7446`, `Calib_Pendiente = 0.6194`). En los GBDT ponderados, el peso normalizado de una empresa es `~0.015`, dejando a `CODIGO` con **SHAP exactamente `0.000000`** en 3 de los 4 modelos GBDT.
6. **[ALTO — Inconsistencia metodológica al excluir `P212` (0% NA) y `P213` (salto determinista de secano)]:** `auditoria_filtros_y_formulas_02.csv` prueba que **`P212` (procedencia del agua) tiene 0.00% de nulos/inválidos** en el universo limpio de 1,267,692 filas, y que el 51.46% de nulos en `P213` (sistema de riego) corresponde exactamente en **100%** a cultivos de secano (`P212 = 1`), idéntico al salto estructural ya resuelto con código `0 = No aplica` en `P214` y Cap. 1100. Excluir acceso al riego de un estudio de comercialización agraria en el Perú por un “salto estructural” inexistente en `P212` carece de sustento empírico.
7. **[ALTO — Redundancia masiva, artefactos obsoletos mezclados y ausencia de control de versiones y pruebas]:** No existe repositorio Git (`.git` ausente pese a `.gitignore` y `.gitkeep`), no existe carpeta `tests/` ni pruebas `testthat`, y conviven **>1.1 GB de artefactos obsoletos** del 16–19 de noviembre (`split_temporal_preparado.rds` 868 MB, `dataset_modelo_2015_2025.csv` 187 MB, `results/07_evaluacion/` con métricas viejas de 29v, `docs/documentacion_tecnica_pipeline.txt` obsoleto, `.docx` obsoletos) con los artefactos actuales del 22–23 de noviembre. El propio código contiene **3 implementaciones independientes** de métricas binarias (una 100% muerta en `R/00`), **4 copias exactas** de `crear_logger_*`, **2 copias** de preprocesamiento GLM, y **8 de 15 rutas** en `RUTAS_PROYECTO` sin usar.

---

## 3. Alcance y metodología de auditoría

### 3.1 Alcance

Se inspeccionó íntegramente el árbol de directorios del workspace `Data_Science_` (excluyendo únicamente la caché binaria `.tmp/renv/cache` del listado recursivo por contener miles de cabeceras de compilación C++), abarcando:

- **Código fuente R:** Lectura línea por línea del 100% de `_targets.R` y los 12 archivos en `R/` (`00` a `09`).
- **Configuración y entorno:** `.gitignore`, `.Renviron`, `.Rprofile`, `renv.lock`, `renv/settings.json`, `reports/.Renviron`, `_targets/meta/{meta,progress,process}`.
- **Documentación y reportes:** `README.md`, `docs/documentacion_tecnica_pipeline.txt`, `reports/reporte_ena_2015_2025.qmd`, `informe_reproducible_ena/{README.md,_quarto.yml,informe_reproducible_ena.qmd}` y verificación por hash SHA-256 de las copias en `informe_reproducible_ena/pipeline_r/` y `informe_reproducible_ena/datos/`.
- **Resultados y datos procesados (solo lectura, sin cargar el CSV crudo de 12.6 GB en RAM):** Inspección directa de todas las tablas CSV de auditoría, EDA, modelado, test, SHAP y simulación; consultas SQL de solo lectura sobre `dataset_modelo_2015_2025.parquet` (15.4 MB) y `ENA_2015_2025.duckdb` (175.9 MB); lectura de encabezados de los 2 CSV crudos; y validación analítica de varianza por conglomerado sobre `test2025_predicciones_6modelos.rds` (5.5 MB).

### 3.2 Metodología y distinción epistemológica

Se siguió estrictamente el orden de 15 etapas establecido en los términos de referencia. Para evitar afirmaciones complacientes o sin sustento, cada afirmación en este informe distingue explícitamente entre:

- **Hecho comprobado:** Verificado directamente en el código fuente (con archivo y líneas), en metadatos/logs, mediante hash criptográfico o mediante consulta de solo lectura sobre los artefactos del proyecto.
- **Inferencia técnica:** Consecuencia lógica, matemática o estadística derivada de hechos comprobados (p. ej., impacto de pasar enteros ordinales a XGBoost o efecto de la ponderación sobre `min_child_weight`).
- **NO VERIFICADO:** Aspecto que no pudo comprobarse sin ejecutar re-entrenamientos pesados o fuera del alcance no destructivo de esta auditoría (detallado en la Sección 27).

---

## 4. Inventario completo del proyecto

### 4.1 Estructura de carpetas y artefactos principales

| Ruta | Contenido observado | Estado / Hallazgo preliminar |
|---|---|---|
| `_targets.R` | Grafo declarativo `targets` (13 targets: `raw_14_24` a `out_09_reporte`) | Activo, pero `out_09_reporte` no fue re-ejecutado vía `tar_make()` tras el 22–23 nov (`_targets/meta/meta` conserva registro del 19 nov). |
| `R/` | **12 archivos `.R`** (`00` a `09`, incluyendo `02b`, `06a`, `06b`) + `.gitkeep` | Núcleo activo del pipeline (**6,687 líneas**). Nombres heredados desactualizados en `04` y `05`. |
| `data/raw/` | 9 archivos: `ENA_2014_2024.csv` (12.60 GB), `ENA_2025_consolidado.csv` (77.75 MB gzip), 2 PDFs cuestionarios, `diccionarios_2025.zip`, 3 CSV diccionarios, 1 TXT | Insumos crudos intactos. `ENA_2025_consolidado.csv` está comprimido con gzip pese a su extensión `.csv`. |
| `data/processed/` | 15 archivos (~1.38 GB total) | **Mezcla de 11 archivos actuales (22–23 nov, ~310 MB) con 4 archivos obsoletos del 19 nov (~1.11 GB)**: `split_temporal_preparado.rds` (868 MB), `dataset_modelo_2015_2025.csv` (187 MB), `predicciones_evaluacion.rds` (48 MB), `datos_para_graficos.rds` (2.7 MB). |
| `models/` | 8 modelos serializados (~219 MB) | **Mezcla de 6 modelos actuales (23 nov)** (`lgb_*.rds`, `xgb_*.ubj`, `enet_*.rds`) **con 2 modelos obsoletos del 19 nov** (`modelo_lightgbm_completo.txt` y `modelo_lightgbm_ex_ante.txt`, 18.6 MB). |
| `results/04_exploracion/` | 13 CSV (22 nov) | Activos. `auditoria_diccionarios_29vars.csv` (22 nov 22:23) es **huérfano**: ningún script en `R/` lo genera. |
| `results/05_modelamiento/` | 3 CSV + 1 TXT (23 nov 00:47) | Activos (salidas de `R/04`). |
| `results/06_evaluacion_test/` | 5 CSV (23 nov 01:10) | Activos (salidas de `R/05`). |
| `results/07_evaluacion/` | 6 PNG + 8 CSV (19 nov 13:05–13:49) | **100% OBSOLETO (legacy 29 variables)**; contradice numéricamente a `results/06_evaluacion_test/`. |
| `results/07_shap_y_graficos/` | 4 CSV + 5 PNG + 2 logs (23 nov 03:21 y 09:16) | Activos (salidas de `R/06a` y `R/06b`). |
| `results/08_resultados/` | 4 CSV + 3 PNG + 2 logs (23 nov) + **2 `.docx` (16 nov) + 2 `.txt` (16 y 19 nov)** | **Mezcla de salidas actuales con 4 documentos obsoletos** anteriores al rediseño del pipeline. |
| `reports/` | `reporte_ena_2015_2025.{qmd,html,pdf}`, `typst-template.typ`, `referencias_ena.bib`, `.Renviron`, `figuras/` (8 PNG copiados) | Activo (23 nov 16:48–16:50). Compilado manualmente fuera del registro actual de `_targets/meta/meta`. |
| `informe_reproducible_ena/` | Subproyecto Quarto autónomo: `.qmd`, `.pdf`, `datos/` (20 archivos), `figuras/` (8 PNG), `pipeline_r/` (`_targets.R`, `renv.lock`, 11 scripts `R/00`–`08`) | **Duplicación íntegra (hash SHA-256 idéntico)** de `R/00`–`08`, `_targets.R`, `renv.lock` y 20 archivos de `results/`. **Roto**: `_targets.R` exige `R/09`, ausente en `pipeline_r/R/`. |
| `docs/` | 5 archivos (`documentacion_tecnica_pipeline.txt`, diccionarios, lista artículos LightGBM) | `documentacion_tecnica_pipeline.txt` está **completamente desactualizado** (describe viejo pipeline de 6 scripts en `revision/scripts/` con 29 variables). |
| Raíz (otros) | `README.md`, `articulo_ena_ieee.tex` (71 KB), `matriz_citas_anotada.md` (84 KB), `referencias_ena.bib`, `.gitignore`, `.Renviron`, `.Rprofile`, `renv.lock`, `_targets/`, `.tmp/` | `README.md` desactualizado; `referencias_ena.bib` triplicado (raíz, `reports/`, `informe_reproducible_ena/` con distinto tamaño: 15,902 B vs 15,849 B). **Sin carpeta `.git/` ni `tests/`.** |

### 4.2 Inventario detallado de los archivos R del proyecto

> **Nota sobre conteo real:** El propietario estimó “aproximadamente 12 archivos R” con algunos de “~700 líneas”. La verificación exacta con `readLines()` confirma **12 archivos en `R/`** + **`_targets.R`** (**13 archivos activos**, **6,856 líneas totales**), y 4 scripts superan las 700 líneas (`02`: 744; `05`: 754; `04`: 897; `06a`: 913). Además existen **12 copias duplicadas** en `informe_reproducible_ena/pipeline_r/` y `renv/activate.R` (1,423 líneas, autogenerado).

| Archivo | Responsabilidad principal | Líneas totales (Código / Com. / Blanco) | Funciones definidas | Paquetes usados (`library` / `::`) | Entradas | Salidas | Dependencias de otros scripts | Problemas preliminares clave |
|---|---|---:|---:|---|---|---|---|---|
| `_targets.R` | Orquestación DAG del pipeline completo (`raw` -> `out_09_reporte`) | 169 (140 / 15 / 14) | 0 | `targets`, `tar_option_set` (8 pkgs) | Todos los scripts en `R/` y CSVs crudos | Control de targets en `_targets/` | `tar_source("R")` | `out_09_reporte` desincronizado en `_targets/meta`; usa `grep()` frágil sobre vectores de rutas; omite `scales`/`data.table` en `tar_option_set`. |
| `R/00_config_y_utils.R` | Constantes maestras (27 X, Y, ANIO), IPC 2015–2025, etiquetas INEI, rutas, tema gráfico | 490 (369 / 80 / 41) | 4 | `ggplot2::` | Ninguna | Objetos globales en sesión | Base de `01`–`09` | **Contradice su rol SSOT:** `calcular_metricas_binarias()` (82 L) es **código muerto** (0 usos); 8/15 llaves de `RUTAS_PROYECTO` no se usan y apuntan a archivos legacy; 3 vectores (`VARS_MULTICLASE`, `VARS_CONTEMPORANEAS`, `VARS_PROHIBIDAS_X`) tienen 0 usos. |
| `R/01_unificar_y_auditar_fuentes.R` | Ingesta streaming 2 CSV crudos a DuckDB + Parquet staging + auditoría rechazos/P219 | 401 (340 / 23 / 38) | 4 | `DBI`, `duckdb` | `ENA_2014_2024.csv`, `ENA_2025_consolidado.csv` | `ENA_2015_2025.duckdb`, diccionario homologado, 3 CSV auditoría | `R/00` (`RUTAS_PROYECTO`) | **No ingesta `ESTRATO`** aunque existe en ambos CSV; `library()` a nivel raíz; conteos exactos hardcodeados en `stopifnot` (L376–379). |
| `R/02_construir_variables_y_consolidar.R` | Ingeniería de variables SQL en DuckDB, deflactación IPC, candados físicos, export Parquet | 744 (666 / 28 / 50) | 6 | `DBI`, `duckdb` | `ENA_2015_2025.duckdb` | `dataset_modelo_2015_2025.parquet`, diccionario limpio, 4 CSV auditoría | `R/00` | Excluye `P212` (0% NA) y `P213`; `MIN(FACTOR_PRODUCTOR)` colapsa 3,290 UAs con conflicto y `MIN(CODIGO)` 13 UAs; `ESTRATO` se rellena con `NULL`; 976 filas `P217 > P104` y outliers extremos (`3e7 kg/ha`) sin tratamiento; 58 consultas SQL en loop (`aud_cal_rows`). |
| `R/02b_eda_cientifico.R` | EDA: Tabla 1 numéricas/categóricas, evolución temporal, matriz Spearman | 241 (200 / 14 / 27) | 3 | `DBI`, `duckdb`, `stats::` | `dataset_modelo_2015_2025.parquet` | 4 CSV EDA en `results/04_exploracion/` | `R/00` | Ejecuta EDA sobre **todo 2015–2025 incluido Test 2025**; Mann–Whitney y $\chi^2$ sin pesos muestrales ni clustering ($p=0$ trivial en $N=1.27\text{M}$); extrae 1.27M filas a R 9 veces; duplica `etiquetar_nivel()`. |
| `R/03_particion_temporal_e_imputacion.R` | Partición OOT (`15–23`/`24`/`25`), 3 folds Rolling, matrices LGB y GLM *Train-only* | 489 (396 / 28 / 65) | 5 | `DBI`, `duckdb`, `lightgbm`, `arrow::` (opc.), `stats::` | `dataset_modelo_2015_2025.parquet` | 5 `.rds` splits + `auditoria_particion_temporal.csv` | `R/00` | Empaqueta `base_test_df` dentro de `split_glm_data.rds` (rompiendo aislamiento físico en `04`); mapea `CCDD=NA` (Empresas 24–25) a moda `CCDD=5` (Ayacucho) en GLM; `Fold_2022` conserva 616 UAs solapadas; `arrow` no está en `renv.lock`. |
| `R/04_entrenar_validar_lightgbm.R` | Entrenamiento y validación Rolling + Valid 2024 de 6 modelos (LGB, XGB, ElasticNet) | 897 (733 / 52 / 112) | 9 | `DBI`, `duckdb`, `Matrix`, `glmnet`, `lightgbm`, `xgboost`, `stats::`, `utils::` | 4 `.rds` splits + Parquet (`ANIO<=2023`) | 6 modelos (`models/`), `valid_predicciones_6modelos.rds`, 3 CSV + 1 TXT | `R/00`, `R/03` | **Error crítico:** XGBoost recibe códigos enteros sin `enable_categorical`; sin tuning de hiperparámetros para LGB/XGB; duplica métricas de `00` y preprocesamiento GLM de `03`; optimiza `tau*` y `early_stopping` sobre mismo fold Rolling reportado; nombre de archivo obsoleto (`...lightgbm.R`). |
| `R/05_evaluar_metricas_y_shap.R` | Evaluación ciega única en Test 2025, calibración, bootstrap `B=1000`, subgrupos | 754 (609 / 44 / 101) | 7 | `Matrix`, `glmnet`, `lightgbm`, `xgboost`, `stats::` | 3 `.rds` splits, `valid_predicciones`, 6 modelos | `test2025_predicciones_6modelos.rds`, 5 CSV evaluación | `R/00`, `R/03`, `R/04` | **Bootstrap por `LLAVE_UA` en vez de PSU `NSEGM`** (subestima SE ~15%); tercer duplicado de métricas binarias; deciles con `n_eff` de Kish sin corrección por conglomerado; nombre de archivo obsoleto (`...y_shap.R`, no calcula SHAP). |
| `R/06a_calcular_shap.R` | TreeSHAP (LGB/XGB) 100% Test + muestras Train/Valid; Linear SHAP (ElasticNet); curvas dependencia | 913 (761 / 60 / 92) | 18 | `Matrix`, `glmnet`, `lightgbm`, `xgboost`, `data.table::`, `stats::`, `utils::` | 4 `.rds` splits, 6 modelos, `test2025_predicciones` | `shap_test2025_lgb_completo_y_exante.rds`, 4 CSV SHAP, 1 log | `R/00`, `R/03`–`05` | **Cuello de botella: 28.6 min (1,717 s)**; Linear SHAP centra `x_bar_w` en **Test 2025** en vez de Train; XGBoost SHAP sobre enteros ordinales; `Sys.setenv()` global a nivel top-level; duplica logger/etiquetado; 913 líneas monolíticas. |
| `R/06b_generar_graficos.R` | Generación de 5 figuras científicas SHAP en PNG 300 DPI | 646 (544 / 42 / 60) | 10 | `ggplot2`, `gridExtra`, `grid::`, `scales::`, `grDevices::`, `data.table::` (sin uso real) | 4 CSV SHAP, `shap_...rds`, `split_lgb_test.rds` | 5 PNG (300 DPI) + 1 log | `R/00`, `R/03`, `R/06a` | **Cifras y rankings hardcodeados en subtítulos** (L424, 428, 432, 575, 608); beeswarm manual con `runif()` en vez de `shapviz`/`ggbeeswarm`; duplica logger/guardado PNG; `setDTthreads` innecesario (no usa `data.table`). |
| `R/07_simulacion_decisiones_2025.R` | Simulaciones “contrafactuales” (11 palancas, segmentación, 3 escenarios) sobre Test 2025 | 558 (440 / 47 / 71) | 8 | `lightgbm`, `data.table::` (sin uso real), `stats::`, `utils::` | `split_lgb_train`, `split_lgb_test`, `test_preds`, `shap_rds`, `lgb_completo.rds` | 4 CSV simulación, `simulacion_decisiones_2025.rds`, 1 log | `R/00`, `R/03`–`06a` | **Defecto científico crítico:** intervenciones sobre `LightGBM_Completo` (sesgo de mediación/colisionador + causalidad inversa en `P707_1` + OOD en insumos sin gasto); lee `split_lgb_train.rds` completo (8.5 MB) solo para extraer `cat_rules`; usa hard-flips `>= 0.445` en vez de cambio esperado $\sum \Delta p_i$; duplica logger. |
| `R/08_graficos_ejecutivos_2025.R` | Generación de 3 gráficos ejecutivos PNG 300 DPI | 452 (383 / 30 / 39) | 4 | `ggplot2`, `gridExtra`, `grid::`, `scales::`, `grDevices::`, `data.table::` (sin uso real) | 4 CSV + 1 RDS de `R/07` | 3 PNG ejecutivos + 1 log | `R/00`, `R/07` | **Bug latente en `tramo_corto()` (L349–354)**: cualquier categoría distinta de `1./2./3.` (como `"5. Sin registro (NA)"`) caería en `"Comercial (>= 2.00 ha)"`; **hardcoding en etiquetas/subtítulos** (L221, 316, 420); asignación posicional frágil (L217, 257); duplica logger/PNG/leyenda. |
| `R/09_renderizar_reporte_quarto.R` | Renderizado de `reports/reporte_ena_2015_2025.qmd` a PDF y HTML vía Quarto CLI | 102 (80 / 9 / 13) | 2 | Base R (`system2`, `setNames`) | `reports/reporte_ena_2015_2025.qmd` + salidas `02`–`08` | `reporte_ena_2015_2025.{pdf,html}` | `_targets.R` | Rutas Windows hardcodeadas (`C:/Program Files/...`, L12–14); contradicción entre cabecera (`-> .pdf`), `_targets.R` (`HTML autocontenido`) y código (exige ambos); `deps_archivos` no se valida ni inspecciona; ausente en `informe_reproducible_ena/pipeline_r/R/`. |

---

## 5. Arquitectura y flujo de ejecución actual

### 5.1 Grafo de dependencias reconstruido (DAG real vs. ejecuciones registradas)

```mermaid
flowchart TD
    R1["data/raw/ENA_2014_2024.csv (12.6 GB)"] --> T01["out_01: R/01_unificar_y_auditar_fuentes.R (117.8 s)"]
    R2["data/raw/ENA_2025_consolidado.csv (77.8 MB gz)"] --> T01
    T01 -->|"ENA_2015_2025.duckdb"| T02["out_02: R/02_construir_variables_y_consolidar.R (19.7 s)"]
    T02 -->|"dataset_modelo_2015_2025.parquet"| T02b["out_02b: R/02b_eda_cientifico.R (34.8 s)"]
    T02 -->|"dataset_modelo_2015_2025.parquet"| T03["out_03: R/03_particion_temporal_e_imputacion.R (29.7 s)"]
    T02 -->|"Parquet (ANIO <= 2023)"| T04["out_04: R/04_entrenar_validar_lightgbm.R (1488.0 s)"]
    T03 -->|"split_lgb_{train,valid}, split_glm_data, split_rolling_folds"| T04
    T03 -->|"split_lgb_{valid,test}, split_glm_data"| T05["out_05: R/05_evaluar_metricas_y_shap.R (937.0 s)"]
    T04 -->|"6 modelos + valid_predicciones"| T05
    T03 -->|"4 splits RDS"| T06a["out_06a: R/06a_calcular_shap.R (1717.6 s)"]
    T04 -->|"6 modelos"| T06a
    T05 -->|"test2025_predicciones"| T06a
    T03 -->|"split_lgb_test"| T06b["out_06b: R/06b_generar_graficos.R (13.0 s)"]
    T06a -->|"4 CSV SHAP + shap_rds"| T06b
    T03 -->|"split_lgb_train (solo cat_rules) + split_lgb_test"| T07["out_07: R/07_simulacion_decisiones_2025.R (42.0 s)"]
    T04 -->|"lgb_completo.rds"| T07
    T05 -->|"test2025_predicciones"| T07
    T06a -->|"shap_rds (solo umbral 0.1154 ha)"| T07
    T07 -->|"4 CSV + sim_rds"| T08["out_08: R/08_graficos_ejecutivos_2025.R (4.6 s)"]
    T02b -.-> T09["out_09_reporte: R/09_renderizar_reporte_quarto.R (DESINCRONIZADO en _targets)"]
    T06b -.-> T09
    T08 -.-> T09
```

### 5.2 Dependencias anómalas, pasos repetidos y desincronización detectada

- **No existen dependencias circulares** en `_targets.R` (hecho comprobado).
- **Ejecución repetida de lectura de datos e ingeniería GLM:**
  - `R/04` vuelve a abrir DuckDB y leer `dataset_modelo_2015_2025.parquet` (`ANIO <= 2023`, 943k filas) y vuelve a ejecutar toda la limpieza/winsorización/escalado GLM para `Fold_2022` y `Fold_2023` (L728–793), duplicando la lógica de `R/03` (que ya construyó `split_rolling_folds.rds` para árboles pero omitió los folds GLM).
  - `R/07` carga `split_lgb_train.rds` completo (943,271 × 27 doubles = ~204 MB en RAM) únicamente para extraer la lista pequeña `cat_rules` (L86–88) y luego desecha la matriz entera.
  - `R/04` carga `split_glm_data.rds` que contiene `base_test_df` en memoria y luego asigna `NULL` (L647–652) para simular aislamiento de Test.
- **Metadatos `_targets` contaminados y desincronizados:** `_targets/meta/meta` retiene registros obsoletos de una versión anterior (`res_04a`, `res_04b`, `out_04c`, `res_05a`, `out_05b`, `out_06`, con advertencia registrada en `res_04b`: *"prediction from rank-deficient fit"*). Además, `_targets/meta/progress` confirma que la última corrida de `tar_make()` (23 nov) **terminó en `out_08`** y nunca actualizó `out_09_reporte` (cuyo último registro en `meta` es del 19 nov, solo `.html`, de 3.85 MB, mientras el `.html` actual en `reports/` pesa 5.90 MB del 23 nov 16:50).
- **Efectos secundarios globales al cargar `R/`:** `tar_source("R")` ejecuta sentencias de nivel superior (`library(...)` en 9 scripts y `Sys.setenv(OMP_NUM_THREADS = "8", ...)` + `data.table::setDTthreads(8L)` en `06a`, `06b`, `07`, `08`). Esto muta las variables de entorno de hilos para todo el proceso R antes siquiera de iniciar un target.

---

## 6. Auditoría individual de los archivos R

### 6.1 `_targets.R` (169 líneas)
- **Fortalezas comprobadas:** Uso correcto de `format = "file"`, `memory = "transient"` y `garbage_collection = TRUE` para controlar RAM; separación clara entre `raw_14_24`/`raw_2025` y los pasos de procesamiento.
- **Defectos comprobados:**
  1. **Resolución frágil de rutas por `grep()` (L69–150):** Mientras `out_02` y `out_03` usan `resolver_ruta(out_01, "db")`, a partir de `out_04` se emplea `grep("...\\.rds$", out_03, value = TRUE)`. Si un nombre cambia o hay dos coincidencias, `grep()` retorna vector vacío o longitud > 1 y el fallo se difiere hasta la ejecución del target.
  2. **`tar_option_set(packages = ...)` incompleto (L8):** Declara 8 paquetes pero omite `scales` (usado con `::` en `06b` y `08`), `data.table` (referenciado condicionalmente en `06a`–`08`), y `knitr`/`rmarkdown` (necesarios para `out_09_reporte`).
  3. **Target `out_09_reporte` con contrato incoherente (L155–168):** Comentario dice *“HTML autocontenido”*, pero `R/09` valida PDF y HTML; además, `deps_archivos` pasa una lista de rutas que `R/09` descarta con `invisible(deps_archivos)`.

### 6.2 `R/00_config_y_utils.R` (490 líneas)
- **Fortalezas comprobadas:** Auto-validación del esquema con `stopifnot()` al cargar (L109–120, L309–312); documentación estilo roxygen en `deflactar_soles()`, `resolver_ruta()`, `calcular_metricas_binarias()` y `tema_publicacion()`; centralización limpia de `ETIQUETAS_INEI` y `ETIQUETAS_VARIABLES`.
- **Defectos comprobados:**
  1. **Código muerto (82 líneas):** `calcular_metricas_binarias()` (L370–451) tiene **0 llamadas** en todo el proyecto.
  2. **Constantes huérfanas (0 referencias externas):** `VARS_MULTICLASE` (L75), `VARS_CONTEMPORANEAS` (L82) y `VARS_PROHIBIDAS_X` (L106). Otros scripts reescriben literalmente estos vectores (`R/03` L80, `R/04` L654).
  3. **`RUTAS_PROYECTO` obsoleto (L315–331):** 8 de 15 entradas nunca se usan y 6 apuntan a archivos legacy del 19 nov (`split_temporal_preparado.rds`, `predicciones_evaluacion.rds`, `datos_para_graficos.rds`, `results/07_evaluacion`, `models/modelo_lightgbm_*.txt`).
  4. **Inconsistencia en `IPC_PERU_2015_2025` (L128–141):** El valor `"2025" = 119.46` está codificado manualmente como “consolidado/preliminar BCRP-INEI” sin fuente exacta verificable en archivo de datos externo ni marca de fecha de corte.

### 6.3 `R/01_unificar_y_auditar_fuentes.R` (401 líneas)
- **Fortalezas comprobadas:** Excelente patrón de ingesta por fases aisladas en DuckDB (`:memory:` -> Parquet ZSTD -> DuckDB final) con `store_rejects = true`, `buffer_size = 8388608`, `memory_limit='3GB'` y descompresión streaming de 8 MB para `ENA_2025_consolidado.csv` (L215–226). Comprueba `0` rechazos CSV en 6.29M filas.
- **Defectos comprobados:**
  1. **Omisión de `ESTRATO` en `especificacion` (L59–113):** Verificamos que `ESTRATO` existe en los encabezados de `ENA_2014_2024.csv` y `ENA_2025_consolidado.csv`, pero no fue incluido en `especificacion`. Esto inutilizó la estratificación real en `R/05`.
  2. **Aserciones con conteos mágicos fijos (L376–379):** `n_raw_14_24 == 3843598`, `n_raw_2025 == 2445214` y `n_final == (3843598 + 2445214 - 196962)` impiden reusar el script ante futuras actualizaciones INEI (p. ej. campaña 2026) salvo edición manual del código.
  3. **Inyección de rutas en SQL sin parametrización:** `ruta_14_24` (L207) no se sanitiza con `gsub("'", "''", ...)` a diferencia de `pq_14_24` (L169) y `csv_2025_norm` (L227). Si una ruta contiene apóstrofe, fallaría el SQL.
  4. **Macro `num()` no elimina espacios Unicode/NBSP** y `library(DBI); library(duckdb)` se ejecutan a nivel global (L11–12).

### 6.4 `R/02_construir_variables_y_consolidar.R` (744 líneas)
- **Fortalezas comprobadas:** Eliminación de `ANY_VALUE` por agregaciones deterministas; validación cruzada de deflación SQL vs `deflactar_soles()` en R (`< 1e-6`, L346–354); verificación de padding decimal AN3/AN4 (L419–447); huella XOR determinista (L410–416); exportación ZSTD ordenada de 15.4 MB.
- **Defectos comprobados:**
  1. **Agregación `MIN()` enmascara conflictos reales en `FACTOR_PRODUCTOR` (3,290 UAs) y `CODIGO` (13 UAs) (L86–88):** Verificado directamente sobre `ENA_2015_2025.duckdb`. Aunque 7 variables del perfil (`P701`, `P704`, `P707_1`, `P801`, `P901`, `P1001A_TOTAL`, `P104_SUP_ha`) tuvieron **0 conflictos**, `FACTOR_PRODUCTOR` presentó 3,290 UAs con múltiples valores distintos (tomar `MIN()` sesga a la baja el factor de expansión) y `CODIGO` presentó 13 UAs mixtas (tomar `MIN()` fuerza a `1 = Persona Natural`).
  2. **Exclusión injustificada de `P212` y `P213` (L163–190, L368–369):** Verificado en `auditoria_filtros_y_formulas_02.csv`: `P212` tiene **0.00% de nulos/inválidos** y `P213` es 100% determinista en secano (`P212 = 1`).
  3. **Corte arbitrario en `P219_EQUIV_KG > 1000.0` (L222) y `P219_CANT_2 >= 999.0` (L224):** Anula a `NA` 8,422 registros con equivalencia `> 1,000 kg` (p. ej. 1,300–2,000 kg en 2015–2016) y 15 casos con decimal `999` (que podría ser `.999` válido).
  4. **Outliers físicos severos no tratados ni acotados:** Quedan 976 cultivos con `P217_SUP_ha > P104_SUP_ha`, un máximo de `PRODUCCION_KG = 2,673,218,427 kg` (2.67 millones de toneladas en un solo cultivo) y un rendimiento máximo en Personas Naturales de **`30,000,000 kg/ha`** (`auditoria_filtros_y_formulas_02.csv` L36).
  5. **Bucle ineficiente de 58 consultas SQL separadas (L618–677):** Ejecuta 2 escaneos completos (`q_pre` sobre 6.09M filas y `q_post` sobre 1.27M filas) por cada una de las 29 variables. Puede consolidarse en 2 consultas agregadas.
  6. **Detección ingenua de centinelas en auditoría (L625, L643):** Cuenta `99`, `999`, `9999` como “centinelas” incluso en `P104_SUP_ha`, `PRODUCCION_KG` y `P1001A_TOTAL`, donde `99` o `999` kg/soles/ha son valores legítimos (falso positivo de auditoría: `147` en `P104_SUP_ha`, `86` en `PRODUCCION_KG`, `60` en `NUM_PARCELAS`).

### 6.5 `R/02b_eda_cientifico.R` (241 líneas)
- **Fortalezas comprobadas:** Cálculo en DuckDB de cuantiles y tablas de contingencia con bajo consumo de RAM en la parte categórica; limpieza explícita con `rm()` y `gc()`.
- **Defectos comprobados:**
  1. **EDA sobre el universo completo 2015–2025 incluyendo `Test 2025` (L43):** Contradice la premisa de aislamiento ciego estricto si se usa “previo al modelado”. Debe restringirse a `Train (2015–2023)` o reportarse explícitamente como descriptivo poblacional separado.
  2. **Pruebas inferenciales estadísticamente inadecuadas (L81, L162):** Aplica `wilcox.test()` y `chisq.test()` sin pesos muestrales (`FACTOR_PRODUCTOR`) y asumiendo independencia entre los 1.27 millones de cultivos (ignorando el anidamiento de ~4.5 cultivos/UA y ~3.6–13 UAs/PSU). Con $N = 1,267,692$, todos los $p$-valores colapsan a `0` (`eda_tabla1_numericas.csv` L2–9), aportando cero poder discriminativo práctico; no reporta tamaño de efecto no paramétrico (p. ej., $r$ de rangos biseriales o *Cliff's delta* ponderado) para numéricas.
  3. **Extracción repetida de 1.27M filas a R (L74–77 y L222):** Trae a memoria de R 8 vectores de 1.27M filas en un bucle y luego una matriz 1.27M × 8 para `cor(..., method = "spearman")` (~81 MB + copias de rangos), cuando DuckDB soporta `CORR()` sobre `RANK()` directamente en SQL.
  4. **Duplicación de `etiquetar_nivel()` (L123–138):** Reimplementada luego en `R/06a` (L105–124).

### 6.6 `R/03_particion_temporal_e_imputacion.R` (489 líneas)
- **Fortalezas comprobadas:** Partición estrictamente cronológica con aserciones de orden temporal; codificación `lgb.convert_with_rules()` estrictamente *Train-only* devolviendo `0 -> NA_real_` para preservar `NA` nativo frente a `"0" = No aplica`; ajuste separado de reglas por fold Rolling; compresión gzip que redujo 868 MB previos a ~53.8 MB totales.
- **Defectos comprobados:**
  1. **Empaquetado acoplado de Test en `split_glm_data.rds` (L421–437):** Guarda `base_train_df`, `base_valid_df` y `base_test_df` en un solo archivo de 13.2 MB, obligando a `R/04` a cargar `base_test_df` y luego borrarlo de RAM (violando la separación física lograda para LightGBM).
  2. **Falla de mapeo de `CCDD = NA` (Empresas 2024–2025) en GLM (L328–334):** Como `CCDD` tuvo **0% NA en Train (2015–2023)**, `"Desconocido"` no ingresa a `lvls_tr`; por tanto `fallback_lvl` toma `moda_tr = "5"` (**Ayacucho**), asignando falsamente el departamento de Ayacucho al 100% de las empresas agropecuarias del país en Valid 2024 y Test 2025.
  3. **Asimetría de *Rolling-Origin*:** Construye `split_rolling_folds.rds` para árboles, pero NO para GLM, forzando a `R/04` a releer el Parquet y duplicar el preprocesamiento GLM.
  4. **Excepción silenciosa en `Fold_2022` (L238):** `if (fdef$anio_va >= 2023L) stopifnot(overlap_f == 0L)` tolera 616 UAs repetidas en `Fold_2022` (aunque lo reporta en el CSV).
  5. **Código defensivo redundante (L40–42):** `if (exists("ANIOS_TRAIN", ...))` es innecesario porque `R/00` siempre se carga antes.
  6. **Dependencia fantasma `arrow` (L47–48):** Usa `if (requireNamespace("arrow"))` cuando `arrow` no está instalado ni en `renv.lock`, cayendo siempre en el *fallback* DuckDB.

### 6.7 `R/04_entrenar_validar_lightgbm.R` (897 líneas)
- **Fortalezas comprobadas:** Entrenamiento ponderado normalizado (`w / mean(w)`), validación de recarga serializada `< 1e-12` para los 6 modelos, limpieza disciplinada de memoria (`rm()`/`gc()`), captura de `sessionInfo()`, uso de `Matrix::sparse.model.matrix()` para ElasticNet.
- **Defectos comprobados:**
  1. **[CRÍTICO] XGBoost entrenado sin soporte categórico (L566–617):** Pasa la matriz numérica `X_train_lgb` con códigos enteros `1..K` sin `enable_categorical = TRUE` ni `feature_types = "c"`, tratando 20 variables categóricas nominales (incluyendo 25 departamentos `CCDD`) como continuas ordinales.
  2. **Ausencia de tuning de hiperparámetros en LightGBM y XGBoost (L426–442, L540–553):** Todos los hiperparámetros salvo `nrounds` están fijos a mano (a diferencia de la versión anterior documentada en `docs/` que probaba 3 grillas). Solo ElasticNet busca `alpha ∈ {0.1, 0.5, 0.9}` y `lambda`.
  3. **Sesgo optimista en métricas *Rolling-Origin* (L395, L474, L583, L251):** Tanto `early_stopping_rounds`, la selección `(alpha, lambda)` de ElasticNet y el umbral `tau*` que maximiza MCC se ajustan sobre el **mismo año de validación** del fold reportado (`Fold_2022`, `Fold_2023`, `Fold_2024`).
  4. **Duplicación masiva de código:** Reimplementa `calc_curvas_ponderadas()` (L25–61), `calc_logloss_w()` (L63–72) y `evaluar_metricas_modelo()` (L96–181) duplicando `R/00`; reimplementa `preprocesar_fold_glm()` (L184–233) duplicando `R/03`.
  5. **Uso de súper-asignación `<<-` (L358–400):** `registrar_eval_valid()` y `registrar_eval_rolling()` mutan 5 listas/vectores en el entorno padre mediante `<<-`, dificultando pruebas unitarias y razonamiento funcional.
  6. **Aserción frágil en L659:** `stopifnot(length(cols_glm_exante) == 26L)` depende implícitamente de que exactamente 3 de las 4 variables numéricas ex-ante tengan `NA` en Train (`NUM_PARCELAS_isNA`, `P1104_A_isNA`, `P101_isNA`).
  7. **Nombre de archivo engañoso:** `04_entrenar_validar_lightgbm.R` entrena 3 familias (LGB, XGB, ElasticNet).

### 6.8 `R/05_evaluar_metricas_y_shap.R` (754 líneas)
- **Fortalezas comprobadas:** Verificación estricta de recarga `< 1e-12` contra `Valid 2024` antes de predecir en Test; implementación vectorizada por bloques (`B_chunk = 25`) de bootstrap pareado exacto (`B = 1,000`) usando multiplicidades y `crossprod()`/`rowsum()`, manteniendo RAM bajo 150 MB; cálculo de calibración logística, deciles y ECE.
- **Defectos comprobados:**
  1. **[CRÍTICO] Unidad de conglomerado incorrecta en Bootstrap (L487–504):** Remuestrea `LLAVE_UA` (35,687 UAs) en lugar de `NSEGM` (10,020 PSUs), subestimando la varianza real del diseño bietápico de la ENA (~15% de subestimación del SE verificada en Test 2025). Además, estratifica por `REGION × CODIGO` (6 estratos) porque `ESTRATO` se perdió en `R/01`.
  2. **Tercer duplicado de funciones de métricas (L25–56, L112–205):** `calc_curvas_exactas_05()` y `evaluar_modelo_05()` replican casi línea por línea a `R/04` y `R/00`.
  3. **Conteo mágico en aserciones (L335–336, L356, L500):** Fija `158721L` y `35687L` directamente en código.
  4. **Calibración por deciles (L92):** El IC 95% de cada decil usa $n_{\text{eff}}$ de Kish (ajusta pesos desiguales), pero no ajusta el efecto de conglomerado intra-UA / intra-PSU.
  5. **Cálculo de $p$-valor empírico bootstrap (L599):** Usa `(2 * min(sum(d_boot <= 0), sum(d_boot >= 0)) + 1) / (B_boot + 1)` — fórmula estándar de Davison–Hinkley, pero **no aplica corrección por comparaciones múltiples** pese a reportar 6 pares × 6 métricas × 2 evaluaciones = **72 pruebas simultáneas**.
  6. **Nombre de archivo engañoso:** `05_evaluar_metricas_y_shap.R` ya no calcula SHAP.

### 6.9 `R/06a_calcular_shap.R` (913 líneas)
- **Fortalezas comprobadas:** Uso de TreeSHAP nativo en C++ por bloques de 40,000 filas; verificación de aditividad `< 1e-4` en las primeras 500 filas (errores reales `5.3e-14` en LGB, `7.2e-6` en XGB, `1.3e-15` en ElasticNet); cálculo de Linear SHAP agrupado sin densificar la matriz dispersa `X_mm_te`.
- **Defectos comprobados:**
  1. **Script más extenso y lento del proyecto (913 líneas, 18 funciones, 1,717.6 s = 28.6 min):** Concentra 5 responsabilidades distintas (muestreo estratificado, cálculo TreeSHAP GBDT, cálculo Linear SHAP, cálculo de estabilidad temporal/inter-modelo, curvas de dependencia + detección de cruces por cero + desagregación por subgrupos).
  2. **Inconsistencia de referencia (*background*) en Linear SHAP (L677–688):** Calcula la media ponderada `x_bar_w` sobre **`X_mm_te` (Test 2025)** en lugar de sobre `Train (2015–2023)`, mientras TreeSHAP usa implícitamente la distribución de entrenamiento almacenada en los nodos de los árboles. Además, Linear SHAP asume independencia entre features (violada por `PRODUCCION_KG` vs `P217_SUP_ha`, $\rho = 0.8472$, y `P1104_A` vs `P101`, $\rho = 0.7208$).
  3. **TreeSHAP de XGBoost calculado sobre códigos enteros ordinales (L557):** Hereda el defecto de `R/04`.
  4. **Estabilidad temporal asimétrica y no evaluada para ElasticNet (L760–779):** Evalúa estabilidad temporal solo en GBDT y compara un **único modelo fijo** evaluado en muestras de `Train 100k` vs `Valid 50k` vs `Test 158.7k` — eso mide estabilidad de *atribuciones bajo cambio de covariables*, **NO estabilidad ante re-entrenamiento del modelo** (a diferencia de re-entrenar en distintos periodos).
  5. **Dirección SHAP mediante Spearman sin ponderar sobre submuestra aleatoria (L136–140):** Para variables numéricas toma 40,000 filas sin ponderar (`sample`), perdiendo el ponderador `FACTOR_PRODUCTOR` usado en el resto del módulo.
  6. **Efecto secundario global de hilos (L19–22):** `Sys.setenv(OMP_NUM_THREADS="8", ...)` se ejecuta al nivel raíz al hacer `tar_source("R")`.

### 6.10 `R/06b_generar_graficos.R` (646 líneas)
- **Fortalezas comprobadas:** Desacoplado del cómputo SHAP (ejecuta en 13.0 s); verifica tamaño mínimo de PNG (`> 50 KB`); evita `Rplots.pdf` con `grDevices::pdf(NULL)`; estética visual cuidada y consistente con `tema_publicacion()`.
- **Defectos comprobados:**
  1. **Cifras y rankings hardcodeados en subtítulos (L424, L428, L432, L575, L608):** Ejemplo: `"Costa (n=36,802) | Sierra (n=95,466) | Selva (n=26,453)"` y `"Top-1 en Ex-Ante y Top-6 en Completo"` están escritos como texto literal en vez de leerse de `df_sub` y `df_imp`. Si cambian los datos o el modelo, las figuras mostrarán cifras falsas.
  2. **Beeswarm aproximado artesanal (L48–58, L206–266):** Usa histograma de 45 bins + ruido `runif()` en vez de un beeswarm real o `shapviz::sv_importance(..., kind = "beeswarm")`.
  3. **Coloreado de categóricas en Beeswarm por su propio SHAP medio (L224–226):** Ordenar niveles categóricos por su SHAP medio y colorearlos en la misma escala `"Bajo (P0) – Alto (P100)"` induce circularidad visual (los puntos a la derecha siempre son naranjas y a la izquierda azules) y confunde la leyenda `"Percentil de covariable"`.
  4. **Duplicación de utilidades:** `crear_logger_06b()`, `guardar_png_300dpi_06b()`, `extraer_leyenda_06b()` y bloque `Sys.setenv`/`setDTthreads` (sin usar `data.table`).

### 6.11 `R/07_simulacion_decisiones_2025.R` (558 líneas)
- **Fortalezas comprobadas:** Ejecución rápida (42.0 s) y vectorizada; recarga verificada `< 1e-12` contra `R/05`; extracción dinámica de `umbral` y `u_sup_ha` desde artefactos previos.
- **Defectos comprobados:**
  1. **[CRÍTICO] Falacia causal / sesgo de mediador post-tratamiento:** Ver análisis completo en Sección 9.2 y 11.
  2. **Métrica de conversión basada en salto discreto (`p_sim >= 0.445`) en lugar de ganancia esperada de probabilidad:** Un cultivo que pasa de `0.444` a `0.446` (`+0.2 p.p.`) cuenta como `100% convertido`, mientras uno que pasa de `0.15` a `0.44` (`+29 p.p.`) cuenta como `0% convertido`. Esto sobredimensiona artificialmente la eficiencia del Escenario 1 (`90.76%`) y distorsiona la priorización.
  3. **Optimización de escenarios directamente sobre `Test 2025` (L442–464):** Selecciona los Top 20%/35%/50% de `Test 2025` usando las probabilidades del modelo evaluado sobre el mismo `Test 2025` sin estimar incertidumbre (cero IC 95% en ninguna tabla de simulación).
  4. **Carga ineficiente de `split_lgb_train.rds` (L86–88):** Lee 943k filas solo para obtener `cat_rules`, que debería guardarse en un archivo ligero aparte o dentro de `split_lgb_test.rds`.
  5. **Duplicación de `crear_logger_07()` y `Sys.setenv`/`setDTthreads`.**

### 6.12 `R/08_graficos_ejecutivos_2025.R` (452 líneas)
- **Fortalezas comprobadas:** Ejecución rápida (4.6 s); visualizaciones limpias con composición en paneles.
- **Defectos comprobados:**
  1. **Bug latente en `tramo_corto()` (L349–354):** El `else` final asigna `"Comercial\n(≥ 2.00 ha)"` a cualquier fila cuyo nombre no empiece con `1.`, `2.` o `3.`. Aunque en Test 2025 `P217_SUP_ha` tuvo `0` NAs (verificado por consulta Parquet), si en otra campaña existiera `"5. Sin registro (NA)"` (creado explícitamente por `R/07` L374), sería reclasificado silenciosamente como **Comercial >= 2.00 ha**.
  2. **Hardcoding de cifras y etiquetas posicionales (L217–222, L257–262, L316, L420):** Escribe literalmente `"≥ 0.1154 ha"`, `"40.6% nacional"` y `"(n = 85,346 vs. 1,430)"`, y asigna nombres a `esc` y `seg` por posición asumiendo orden fijo de filas.
  3. **Duplicación de `crear_logger_08()`, `guardar_png_300dpi_08()` y extracción de leyenda (L185–187).**

### 6.13 `R/09_renderizar_reporte_quarto.R` (102 líneas)
- **Fortalezas comprobadas:** Preserva y restaura variables de entorno (`R_LIBS`, `TMP`, `TEMP`, `TMPDIR`) y directorio de trabajo mediante `on.exit()`; valida existencia y tamaño de PDF/HTML generados.
- **Defectos comprobados:**
  1. **Portabilidad limitada a Windows (L12–14):** Las rutas de respaldo de `localizar_quarto_cli()` son exclusivas de Windows (`C:/Program Files/...`, `LOCALAPPDATA`).
  2. **Desconexión de dependencias `targets` (L26):** `deps_archivos` se ignora con `invisible()`; el `.qmd` lee 18 archivos por rutas relativas `../results/...` no verificadas como insumos explícitos del target.
  3. **Contradicción de contrato:** `_targets.R` L155 dice `(HTML autocontenido)`, `R/09` L4 dice `(.qmd -> .pdf)` y L75–82 exige ambos `.pdf` y `.html`.

---

## 7. Análisis de redundancias y código innecesario

| Tipo de redundancia | Ubicaciones exactas (archivo y líneas) | Cuantificación verificada | Impacto |
|---|---|---|---|
| **Triplicación de métricas binarias y curvas ROC/PR** | `R/00` L370–451 (`calcular_metricas_binarias`, **0 usos**); `R/04` L25–181 (`calc_curvas_ponderadas`, `calc_logloss_w`, `evaluar_metricas_modelo`); `R/05` L25–205 (`calc_curvas_exactas_05`, `evaluar_modelo_05`) | **~330 líneas** de lógica prácticamente idéntica (82 L muertas + ~250 L duplicadas) | Alto riesgo de divergencia silenciosa en fórmulas (p. ej. `00` usa `PR_AUC`, `04`/`05` usan `AUC_PR`; `00` no calcula calibración ni `Balanced_Accuracy`). |
| **Duplicación de preprocesamiento GLM** | `R/03` L309–398 vs `R/04` L184–233 (`preprocesar_fold_glm`) | **~140 líneas** (~50 L copiadas) | Si cambia la lista `vars_log_glm`, el umbral de winsorización `0.999` o la regla de huérfanos, `Fold_2022/2023` diverge de `Train/Valid/Test`. |
| **Cuadruplicación de fábrica de logger** | `R/06a` L33–44, `R/06b` L26–38, `R/07` L28–40, `R/08` L27–39 | **4 copias** (~50 líneas) | Ruido innecesario; debería ser una única función `crear_logger()` en `R/00` o usar el paquete `logger`. |
| **Duplicación de guardado PNG y extracción de leyenda** | `R/06b` L40–46 y L60–71 vs `R/08` L41–52 y L185–187 | **2 copias** (~30 líneas) | Reemplazable por 1 helper compartido + `patchwork`. |
| **Duplicación de etiquetado de niveles INEI** | `R/02b` L123–138 (`etiquetar_nivel`) vs `R/06a` L105–124 (`etiquetar_nivel_inei_06a`) | **2 copias** (~35 líneas) | Diferente formato de salida (`"Costa"` vs `"1: Costa"`), obligando luego a `R/06b` L370 a borrar el prefijo con `sub("^[0-9]+:\\s*", "", ...)`. |
| **Repetición de control de hilos** | `R/06a` L19–22 & L402–405, `R/06b` L14–17 & L86–89, `R/07` L17–20 & L61–64, `R/08` L15–18 & L66–69 | **8 bloques idénticos** (~32 líneas) | Muta entorno global al cargar scripts; llama a `data.table::setDTthreads()` en 3 scripts que ni siquiera usan `data.table`. |
| **Llaves obsoletas en `RUTAS_PROYECTO` y constantes sin uso** | `R/00` L75, L82, L106, L321–330 | **8/15 llaves + 3 vectores + 1 función** sin uso | Confunde al lector y contradice el lema *Single Source of Truth*. |
| **Duplicación completa del repositorio de código y datos** | `informe_reproducible_ena/pipeline_r/` (12 archivos R idénticos, **6,754 líneas**), `informe_reproducible_ena/datos/` (20 archivos idénticos), `figuras/` triplicadas (`results/`, `reports/figuras/`, `informe_reproducible_ena/figuras/`), `referencias_ena.bib` triplicado | **>6,750 líneas R y 36+ archivos duplicados** | Riesgo extremo de desincronización (ya ocurrido: falta `R/09` en `pipeline_r/`, y `referencias_ena.bib` difiere en tamaño entre raíz y `reports/`). |
| **Artefactos obsoletos en disco** | `data/processed/` (4 archivos, 1.11 GB), `models/` (2 `.txt`, 18.6 MB), `results/07_evaluacion/` (14 archivos), `results/08_resultados/` (4 archivos), `docs/documentacion_tecnica_pipeline.txt` | **~1.13 GB y 25 archivos obsoletos** | Riesgo grave de reportar o leer resultados de una versión anterior (29v vs 27v). |

---

## 8. Análisis de funciones manuales y oportunidades de uso de paquetes

En total se identificaron **80 definiciones de función** en `R/`. A continuación se auditan las funciones manuales no triviales de mayor peso técnico, evaluando rigor, rendimiento y riesgo de sustitución:

| Función manual (Archivo y líneas) | Problema que resuelve | ¿Necesita implementación propia? | Alternativa R especializada | Ventajas de la alternativa | ¿Sustituirla altera resultados o metodología? | Veredicto de auditoría |
|---|---|---|---|---|---|---|
| `calc_curvas_ponderadas` / `calc_curvas_exactas_05` / `calcular_metricas_binarias` (`00` L370, `04` L25, `05` L25) | ROC-AUC trapezoidal y PR-AUC (Average Precision) **ponderados** e inmunes a empates + LogLoss/Brier/MCC/F1 | **Parcialmente sí** (para velocidad vectorizada en bloques bootstrap de 158k × 25), pero **NO triplicada** | `yardstick` (soporta `case_weights` con `roc_auc`, `pr_auc`, `mcc`, `brier_class`, `mn_log_loss`) o `WeightedROC` | Estandarización, pruebas unitarias mantenidas, menor código en evaluación puntual | **Revisar definición de PR-AUC:** el código actual usa integración escalón (Average Precision exacta: $\sum \Delta\text{TPR}\cdot\text{Prec}$), mientras `yardstick::pr_auc()` usa interpolación Davis–Goadrich (ligera diferencia numérica en ~4º decimal; `yardstick::average_precision()` sí es equivalente). | **Consolidar en 1 sola función probada en `R/metrics.R`** (o usar `yardstick` en evaluación puntual validando equivalencia `< 1e-6` y conservar la versión matricial en `evaluar_bloque_bootstrap`). |
| `evaluar_bloque_bootstrap` + `preparar_modelo_bootstrap` (`05` L208–286) | Bootstrap pareado por bloques con pesos muestrales sobre 158k filas × 6 modelos × 1,000 réplicas | **Sí (por rendimiento)**; `boot` o `rsample` serían órdenes de magnitud más lentos con pesos y 6 modelos pareados | `rsample::bootstraps()` + `survey::as.svrepdesign(type="bootstrap")` | `survey` maneja correctamente diseños estratificados por PSU (`NSEGM`), aunque más lento para ROC-AUC | **Sí mejora la metodología** si corrige la unidad de muestreo a PSU (`NSEGM`) y estrato real (`ESTRATO`). | **Mantener motor matricial propio**, pero corregirlo para remuestrear por **`NSEGM` (PSU)** y validar sus SE contra `survey::svymean()` en pruebas `testthat`. |
| `optimizar_umbral_mcc` (`04` L74–94) | Búsqueda de umbral $\tau^*$ en grilla `[0.10, 0.90]` paso `0.005` maximizando MCC ponderado | **Opcional**, código corto (20 L) y rápido | `cutpointr` o `probably::threshold_perf()` | Soporte de suavizado y diagnóstico visual | No altera resultados si usa misma grilla y pesos; `probably` requiere verificar soporte de pesos ponderados. | **Mantener en `R/metrics.R`** (simple, transparente, cero dependencias extra). |
| `preprocesar_fold_glm` y bloque GLM de `03` (`03` L309–398, `04` L184–233) | Indicador `_isNA`, imputación mediana, winsorización P99.9, `log1p`, z-score y manejo de niveles categóricos *Train-only* | **No**; es propensa a bugs (de hecho produjo el bug de `CCDD=NA -> Ayacucho`) | `recipes` (`step_indicate_na`, `step_impute_median`, `step_log`, `step_normalize`, `step_unknown`, `step_novel`, `step_dummy`) | Elimina duplicación entre `03` y `04`, gestiona explícitamente niveles nuevos (`step_novel`) y desconocidos (`step_unknown`) evitando colapsar `CCDD=NA` a la moda | **Sí alterará ligeramente ElasticNet** al corregir el bug de `CCDD=NA` (mejora metodológica necesaria en Empresas 2024–2025). | **Sustituir por `recipes` o unificar en 1 función `fit_preprocess_glm()` / `apply_preprocess_glm()`** con manejo explícito de `"Desconocido"` incluso sin `NA` en Train. |
| `muestrear_estratificado_06a` (`06a` L46–79) | Muestreo estratificado proporcional exacto a `n_obj` con reparto de residuos | **No estrictamente** (34 L), aunque está bien implementada y es libre de dependencias | `rsample::initial_split(strata=...)` o `splitstackshape::stratified()` | Menos código propio | No altera resultados (solo cambia la secuencia PRNG de la muestra). | **Mantener o mover a `R/utils_sampling.R`**; no justifica añadir una dependencia solo por 30 líneas limpias. |
| `w_quantile_06a` (`06a` L81–92) | Cuantiles ponderados escalón para bandas P25–P75 de SHAP | **No** | `Hmisc::wtd.quantile` o `matrixStats::weightedMedian` / `spatstat.univar::weighted.quantile` | Implementación en C más rápida y con interpolación configurable | Diferencia despreciable (`< 1e-4`) por método de interpolación. | **Mantener si se unifica en `R/utils.R`**, añadiendo verificación de orden y suma de pesos > 0. |
| `calc_beeswarm_offset_06b` (`06b` L48–58) | Aproximación visual tipo beeswarm con histograma + `runif()` | **No** | `shapviz::sv_importance(..., kind = "beeswarm")` o `ggbeeswarm::geom_quasirandom()` | Elimina código artesanal (~70 L), produce beeswarm real sin artefactos de bins y gestiona nativamente objetos `lightgbm`/`xgboost` | No altera métricas numéricas; mejora sustancialmente la calidad y rigor visual (evita el sesgo visual de colorear categóricas por su propio SHAP medio). | **Recomendado sustituir por `shapviz`** (especializado, ligero, mantenido, nativo para LightGBM y XGBoost). |
| `extraer_leyenda_06b` + `gridExtra::arrangeGrob` (`06b` L40, `08` L185) | Composición multipanel con leyenda compartida mediante manipulación manual de grobs | **No** | `patchwork` (`(p1 + p2) + plot_layout(guides = "collect") + plot_annotation(...)`) | Reduce ~80–120 líneas de `textGrob`/`arrangeGrob`/`ggplotGrob`, alinea automáticamente ejes y títulos sin proporciones manuales frágiles (`heights = c(0.055, 0.040, ...)`) | Cero impacto en datos/modelos; gran mejora en mantenibilidad. | **Recomendado sustituir `gridExtra` por `patchwork`.** |
| `crear_logger_06a/06b/07/08` (4 scripts) | Logging con timestamp a consola y archivo | **No** (4 copias) | `logger` o 1 función centralizada `crear_logger()` en `R/utils_io.R` | Elimina 4 duplicados; `logger` ofrece niveles (`INFO`/`WARN`/`ERROR`) | Cero impacto en resultados. | **Consolidar en 1 función en `R/utils_io.R`** (o `logger` si se desea trazabilidad estructurada). |
| `deflactar_soles` (`00` L150–181) | Deflactación monetaria con IPC Perú 2015–2025 | **Sí** (regla de dominio específica Perú/INEI-BCRP) | Ningún paquete estándar resuelve IPC específico INEI 2015–2025 | N/A | N/A | **Mantener**, externalizando la tabla IPC a un CSV versionado (`config/ipc_peru_2015_2025.csv`) con metadatos de fuente y fecha. |

---

## 9. Auditoría estadística y científica

### 9.1 Diseño muestral complejo, ponderación e inferencia

1. **Unidad de análisis vs. unidad de muestreo (Hecho comprobado):** La unidad de análisis del modelo es el **cultivo cosechado** (`N = 1,267,692`), anidado dentro de la **Unidad Agropecuaria (`LLAVE_UA`, 281,462 UAs anuales, promedio 4.50 cultivos/UA)**, que a su vez está anidado dentro del **segmento muestral / conglomerado (`NSEGM`, 10,020 PSUs en 2025, promedio 3.56 UAs/PSU en 2025 y hasta 13.02 UAs/PSU en 2022)**, seleccionado bajo estratificación (`ESTRATO`).
   - **Problema 1 (`FACTOR_PRODUCTOR` aplicado a nivel de cultivo):** El propio `docs/documentacion_tecnica_pipeline.txt` (L189) reconocía que aplicar `FACTOR_PRODUCTOR` (factor de expansión del productor/UA) directamente a cada fila de cultivo expande el universo a `10,455,796` “cultivos nacionales” como aproximación muestral. Estadísticamente, esto es válido para estimar la proporción poblacional de *eventos cultivo-parcela cosechados* únicamente si cada productor con múltiples cultivos recibe su mismo peso de expansión sin submuestreo intra-UA (lo cual es coherente con la ENA donde se relevan todos los cultivos de la UA). **Sin embargo**, la inferencia de varianza (IC 95%, pruebas $p$) **DEBE respetar la Unidad Primaria de Muestreo (`NSEGM`) y el estrato (`ESTRATO`)**, no el nivel inferior (`LLAVE_UA`).
   - **Evidencia empírica medida en esta auditoría:** El cálculo analítico exacto del error estándar por conglomerados sobre el Brier Score ponderado de `LightGBM_Completo` en Test 2025 arroja:
     - Bajo independencia (IID): `SE = 0.001970`
     - Agrupado por `LLAVE_UA` (implementado en `R/05`): `SE = 0.002821`
     - Agrupado por `NSEGM` (PSU real): **`SE = 0.003253`** (**1.15× mayor que UA**, **1.65× mayor que IID**).
     - **Consecuencia:** Todos los IC 95% de `metricas_test2025_6modelos_con_ic95.csv` y las pruebas pareadas de `comparacion_pareada_bootstrap_test2025.csv` están **subestimados**. En particular, la ventaja declarada significativa de `LightGBM_Completo` sobre `XGBoost_Completo` en MCC ponderado (`Delta = +0.0068`, IC 95% UA `[0.0007, 0.0129]`, $p = 0.029$) queda al borde o pierde significancia al corregir por PSU (`NSEGM`).
   - **Problema 2 (Omisión de `ESTRATO`):** `ESTRATO` existe en ambos CSV crudos, pero `R/01` no lo ingesta; `R/05` recurre a 6 pseudo-estratos (`REGION × CODIGO`). Aunque `docs/` (L121–123) justificaba excluir `ESTRATO` *como predictor X* por cambios de codificación entre años, **eso no justifica excluirlo como metadato muestral para el bootstrap del año 2025**, donde la codificación de `ESTRATO` dentro de 2025 sí es internamente consistente.
   - **Problema 3 (Pruebas EDA no ponderadas y sin clustering en `R/02b`):** Reportar $p < 0.001$ de Mann–Whitney y $\chi^2$ sin pesos ni corrección por conglomerados sobre $N = 1,267,692$ es estadísticamente inválido y vacua la significancia estadística (cualquier diferencia minúscula da $p = 0$; p. ej., edad mediana 54 vs 55 años da $p = 0$). Deberían usarse pruebas de diseño complejo (Rao–Scott $\chi^2$ y regresión/Wilcoxon de diseño mediante `survey`) y tamaños de efecto estandarizados ponderados (diferencia de medias estandarizada SMD o *rank-biserial correlation*).

### 9.2 Validez científica de la simulación contrafactual (`R/07`) — Hallazgo Crítico

Aunque `reporte_ena_2015_2025.qmd` (L384) incluye un descargo epistemológico (*“interpretándose estrictamente como sensibilidad predictiva condicional y no como efecto causal experimental”*), el propio texto del artículo, el abstract y `R/07`–`R/08` contradicen dicho descargo en la práctica al extraer recomendaciones prescriptivas directas de asignación fiscal para el PP 0121 y al declarar que capacitación, asistencia técnica y asociatividad *“carecen de tracción propia”* y tienen *“retorno nulo/negativo”*.

Existen **cuatro defectos metodológicos graves** en `R/07`:

1. **Sesgo de mediación post-tratamiento / colisionador (comprobado empíricamente):**
   En un grafo causal agrario estándar, la intervención ex-ante ($A$: capacitación `P701`, asistencia técnica `P704`, asociatividad `P801`, crédito `P901`, semilla certificada `P214`, fertilizante `P238`) afecta la orientación comercial ($Y$) **a través de mediadores productivos** ($M$: superficie cosechada `P217_SUP_ha`, producción `PRODUCCION_KG`, gasto monetario `P1001A_TOTAL` y búsqueda de precios `P707_1`): $A \rightarrow M \rightarrow Y$.
   Al simular $\hat{f}_{\text{Completo}}(A=1, M_{\text{fijo}}, X)$ manteniendo $M$ fijo en `LightGBM_Completo`, se **bloquea el efecto indirecto** y se abre un sesgo de colisionador ($A \rightarrow M \leftarrow U \rightarrow Y$). La prueba empírica irrefutable está en `shap_importancia_6modelos_test2025.csv`:
   - En `LightGBM_Ex_Ante` (sin $M$): `P701` (`+`), `P801` (`+`), `P704` (`+`), `P104_SUP_ha` (`+`).
   - En `LightGBM_Completo` (condicionando en $M$): **`P701` cambia a `-`**, **`P801` cambia a `-`**, **`P104_SUP_ha` cambia a `-`**.
   Por lo tanto, el resultado negativo de `P801` (`-1.74 p.p.`) y `P701` (`-0.83 p.p.`) en `simulacion_palancas_2025.csv` es un **artefacto de condicionamiento post-tratamiento**, no evidencia de ineficacia institucional.
2. **Causalidad inversa / simultaneidad en `P707_1`:** `R/00` L80 clasifica explícitamente `P707_1` (*uso de información de precios de venta*) como *“simultánea a la venta”* y la excluye de `Ex-Ante`. Sin embargo, `R/07` la convierte en palanca estrella de política pública (`+12.19 p.p.` y componente base de los 3 paquetes). Un productor que ya decidió vender consulta precios; otorgar información de precios a un agricultor de autoconsumo no reproduce el efecto observacional de quienes ya comercian.
3. **Extrapolación fuera de distribución (OOD):** En `Paq_Integral`, `R/07` fuerza simultáneamente `P214 = 1`, `P238 = 1`, `P240 = 1` y `P707_1 = 1` dejando `P1001A_TOTAL` intacto (incluso en S/ 0) y `PRODUCCION_KG` intacto. Los árboles evalúan regiones del espacio de covariables casi inexistentes en los datos reales (inconsistencia económica interna).
4. **Distorsión por conteo de cruces de umbral duro (`p_sim >= 0.445`) sin incertidumbre:** Reportar `1,807,967` cultivos “convertidos” contando cruces discretos de $\tau^* = 0.445$ sobreestima la ganancia cuando muchos cultivos se concentran justo debajo de `0.445`, y subestima cuando suben de `0.10` a `0.40`. El indicador probabilísticamente coherente (bajo calibración verificada) es el incremento esperado $\sum_i w_i (\hat{p}_{i,\text{sim}} - \hat{p}_{i,\text{base}})$, acompañado de intervalos de incertidumbre y **siempre evaluado con un marco de inferencia causal apropiado** (p. ej. *Double/Debiased Machine Learning*, *Causal Forests* vía `grf`, o al menos sensibilidad sobre `Ex-Ante` sin mediadores post-cosecha ni `P707_1`).

### 9.3 Selección de variables, valores faltantes y atípicos

- **Exclusión inconsistente de `P212` y `P213`:** Ya demostrada en Sección 6.4 (`P212` tiene **0.00% NA**; `P213` es 100% determinista cuando `P212 = 1`). Además, en el modelo previo (`results/07_evaluacion/comparacion_modelos_2025.csv`), cuando `P212` y `P213` estaban presentes (y `P217`/`PRODUCCION_KG` estaban en Ex-Ante), la estructura de riego aportaba señal agronómica real. Excluir `P212` y `P213` priva al modelo `Ex-Ante` (cuyo AUC cae a `0.8402`) de una de las variables pre-cosecha más relevantes y limpias de la agricultura peruana.
- **Valores faltantes estructurales y temporales (Hecho comprobado en `auditoria_calidad_29vars.csv`):**
  - `P901`, `P905`, `P1106`: **100% NA en 2021**.
  - `P101`: **100% NA en 2018 y 2021**.
  - `CCDD`: **0% NA en 2015–2023**, **2.64% NA en 2024** y **2.71% NA en 2025** (100% concentrado en `CODIGO = 2`).
  - **Riesgo metodológico:** En árboles con manejo nativo de `NA` (MIA), el patrón de `NA` en `P901/P905/P1106/P101` actúa parcialmente como **indicador implícito de año (2018 y 2021)** dentro de Train. Aunque no hay fuga hacia 2024–2025 (donde esos `NA` desaparecen), sí introduce confusión temporal en el entrenamiento de `P101`/`P901`/`P905`/`P1106`. En cambio, `CCDD = NA` aparece *únicamente* en Valid/Test, nunca en Train — generando un *covariate shift* puro no aprendido.
- **Valores atípicos extremos sin control en rama GBDT:** `PRODUCCION_KG` alcanza `2,673,218,427 kg` (max), `P217_SUP_ha` alcanza `50,000 ha` y el rendimiento implícito `PRODUCCION_KG / P217_SUP_ha` alcanza `30,000,000 kg/ha` en Personas Naturales (frente a mediana `6,080 kg/ha` y `P99.9 = 115,000 kg/ha`). Aunque los árboles son robustos a outliers univariados en splits, los extremos alteran la partición de histogramas (`max_bin = 255`), las medias de EDA (`eda_tabla1_numericas.csv`: media de `PRODUCCION_KG` en autoconsumo es `95,183 kg` con DE `5,835,781 kg`, ¡superior a la media de comerciales `86,397 kg`, pese a que la mediana es `180 kg` vs `900 kg`!) y las curvas de dependencia SHAP en el último cuantil.
- **Rediseño muestral INEI 2023 y ausencia de `CODIGO = 2` en 2021–2023:** La consulta forense sobre Parquet confirma un quiebre estructural en 2023: `n_nsegm` salta de `2,087` (2022) a `7,039` (2023) y `10,020` (2025); la mediana de `P104_SUP_ha` se duplica en 2023 (`docs/` L92); y `CODIGO = 2` desaparece en 2021–2023 (0 filas) y reaparece masivamente en 2024–2025 (4,372 y 4,297 cultivos limpios). En `Train`, las empresas solo provienen de **2015–2019** (pre-pandemia, sin `CCDD=NA` y con peso medio `3.01`), mientras en `Test 2025` provienen de **2025** (con `CCDD=NA` y peso `1.00`). Esto explica la descalibración sistemática observada en el subgrupo `Empresa Agropecuaria` (`Calib_Intercepto = -0.3173` en LightGBM Completo y `-0.7446` en ElasticNet Completo).

---

## 10. Auditoría de ingeniería de datos

### 10.1 Evaluación del pipeline de datos (6.29M -> 1.27M registros)

| Dimensión | Implementación actual | Evaluación crítica con evidencia |
|---|---|---|
| **Ingestión (12.6 GB CSV + 77.8 MB gz)** | DuckDB `2.0.0` fuera de memoria (`memory_limit='3GB'`, `threads=1`, `store_rejects=true`) + descompresión streaming 8 MB de `ENA_2025_consolidado.csv` (`R/01`) | **Excelente decisión de ingeniería.** Procesa 6.29M filas (1,679 cols en 2014–2024; 1,333 cols en 2025) en **117.8 s** con **0 rechazos CSV** y bajo RAM < 3 GB. Muy superior a intentar leer 12.6 GB con `read.csv`/`dplyr`/`data.table` en RAM. |
| **Limpieza y transformación** | SQL determinista en DuckDB (`R/02`), 19.7 s; exportación Parquet ZSTD (15.4 MB) | Muy eficiente en tiempo y compresión (15.4 MB vs 187 MB CSV previo = **91.8% reducción**). **Deficiencias:** (1) `ESTRATO` omitido en `01`; (2) `MIN(FACTOR_PRODUCTOR)` oculta 3,290 UAs con conflicto y `MIN(CODIGO)` 13 UAs; (3) 58 queries SQL en bucle para `auditoria_calidad_29vars.csv`; (4) 976 inconsistencias `P217 > P104` y rendimientos de `3e7 kg/ha` permanecen en el dataset limpio. |
| **Integridad y llaves** | Llave compuesta `ANIO + CCDD + CCPP + CCDI + NSEGM + ID_PROD + UA` (`LLAVE_UA`) y `LLAVE_UA_SIN_ANIO` | **Matiz crítico verificado:** en Empresas 2024–2025 (`8,669` filas), `CCDD`, `CCPP` y `CCDI` son `NA`, por lo que `LLAVE_UA` colapsa a `ANIO_NA_NA_NA_NSEGM_ID_PROD_UA`. La verificación de cero traslape en `03` entre 2023–2025 se beneficia del cambio de marco muestral INEI 2023 (verificado: 6,000+ UAs/año repetían entre 2016–2021, 616 en 2022, y 0 en 2023–2025). |
| **Almacenamiento y formatos** | DuckDB (175.9 MB) + Parquet ZSTD (15.4 MB) + RDS gzip (~54 MB activos) + **1.11 GB de RDS/CSV legacy** | El paso a Parquet ZSTD + RDS modulares fue un gran acierto frente al monolito previo de 868 MB, pero **los archivos obsoletos nunca fueron eliminados**. Además, guardar `ENA_2015_2025.duckdb` (175.9 MB) y además 5 `.rds` duplicando matrices en `double` (`split_lgb_*` y `split_rolling_folds`) mantiene redundancia de disco. Usar `qs`/`qs2` o leer particionado desde Parquet reduciría I/O y tamaño. |
| **Procesamiento incremental y reutilización** | Orquestado por `targets` con `format = "file"` | Permite reutilizar `out_01`–`out_03` sin releer 12.6 GB. **Limitación:** al agrupar múltiples salidas en un solo target monolítico (`out_04` agrupa 6 modelos + 3 folds rolling = 24.8 min; `out_06a` agrupa 6 modelos SHAP = 28.6 min), cambiar un solo modelo obliga a recomputar todo el target. El *dynamic branching* de `targets` resolvería esto. |
| **Gestión de errores y validación** | 85 llamadas a `stopifnot()` distribuidas en `R/00`–`09` | Buena práctica defensiva, pero `stopifnot()` ofrece mensajes crípticos en fallos y carece de diferenciación entre errores bloqueantes y advertencias estructuradas (p. ej. `pointblank` o `checkmate`). |

### 10.2 Evaluación comparativa de motores de datos en R para este volumen

- **`duckdb` (actual):** **Óptimo** para `R/01` y `R/02` (streaming de 12.6 GB CSV -> 1.27M filas Parquet en < 2.5 min con < 3 GB RAM). Mantener como motor principal de ingesta y agregación.
- **`arrow`:** Actualmente invocado condicionalmente en `R/03` L47 (`requireNamespace("arrow")`), pero **no está instalado ni en `renv.lock`**. Dado que DuckDB ya lee/escribe Parquet nativamente y en `03` solo se lee un archivo de 15.4 MB en < 2 s, **no es necesario instalar `arrow`** (evita un binario C++ pesado de >100 MB sin beneficio real). Debe eliminarse la rama muerta `if (requireNamespace("arrow"))`.
- **`data.table`:** Está en `renv.lock` (`1.18.6.1`, arrastrado por `lightgbm`), pero **el proyecto jamás usa `data.table` para procesar datos** (solo llama `setDTthreads(8L)` innecesariamente y usa `utils::write.csv()`/`read.csv()` y `do.call(rbind, lapply(...))` de R base). Para tablas de resultados pequeñas (< 50k filas) `write.csv` es aceptable, pero en `R/03`, `R/06a` y `R/07` (`158k–1.27M` filas), `data.table` aceleraría agrupaciones (`split`/`lapply` en `07` L387–418 y `06a` L266–291) con menor copia en memoria y **cero dependencias nuevas** (ya está instalado por `lightgbm`).
- **`dplyr` / `tidyr`:** No están instalados ni en `renv.lock`. Para 1.27M filas, añadir todo el `tidyverse` solo aumentaría dependencias sin superar el rendimiento de `duckdb` + `data.table`/R base. **No se recomienda introducir `dplyr`/`tidyr`** salvo si se adopta `tidymodels`/`recipes`.

---

## 11. Auditoría de Machine Learning

### 11.1 Inventario y evaluación individual de los 6 modelos

| Modelo | Escenario | Hiperparámetros / Tuning | Preprocesamiento | Test 2025 Pond. (AUC / PR / MCC / Brier / LogLoss / $\beta_{\text{cal}}$) | Problemas metodológicos específicos |
|---|---|---|---|---|---|
| **LightGBM Completo** | 27v (incluye 4 post-cosecha) | **Fijos a mano** (`lr=0.04, leaves=63, depth=8, min_data=100, l2=1`); solo `best_iter=1054` en Valid 2024 | Nativo categórico + MIA para `NA` | `0.8980 / 0.8898 / 0.6432 / 0.1241 / 0.3917 / 1.0079` | Sin búsqueda de hiperparámetros; `CCDD=NA` nunca visto en Train; `CODIGO` casi ignorado (SHAP `0.002%`); descalibración en Empresas ($\alpha_c = -0.3173$); usado impropiamente para simulación causal en `07`. |
| **LightGBM Ex-Ante** | 23v (pre-cosecha) | **Fijos a mano** (idénticos al Completo); `best_iter=310` en Valid 2024 | Igual | `0.8402 / 0.8182 / 0.5143 / 0.1591 / 0.4852 / 0.9902` | Usa mismos hiperparámetros sin re-optimizar para 23v; `CODIGO` tiene **SHAP = 0.000000**; privado de `P212` (agua, 0% NA) y `P213` (riego), limitando su potencia predictiva pre-cosecha. |
| **XGBoost Completo** | 27v | **Fijos a mano** (`eta=0.04, depth=7, min_child_w=50, l2=2, l1=0.5`); `best_iter=1000` en Valid 2024 | **ERROR:** enteros `1..K` sin `enable_categorical=TRUE` | `0.8979 / 0.8894 / 0.6364 / 0.1246 / 0.3920 / 1.0170` | **Trata 20 categóricas nominales (incl. 25 departamentos) como continuas ordinales**; `min_child_weight=50` con pesos normalizados bloquea splits en Empresas (`CODIGO` SHAP = `0.000000`); comparación con LightGBM es asimétrica (LGB nativo categórico vs XGB ordinal). |
| **XGBoost Ex-Ante** | 23v | **Fijos a mano**; `best_iter=449` en Valid 2024 | **ERROR:** enteros `1..K` sin `enable_categorical=TRUE` | `0.8397 / 0.8175 / 0.5122 / 0.1596 / 0.4856 / 0.9862` | Mismo defecto categórico ordinal y `CODIGO` SHAP = `0.000000`. Sorprendentemente logra casi empatar a LightGBM (`0.8397` vs `0.8402`) a pesar de la desventaja de codificación, lo que sugiere que con `enable_categorical=TRUE` XGBoost podría igualar o superar a LightGBM. |
| **ElasticNet Completo** | 27v (+ 5 `_isNA` = 85 cols dispersas) | Tuning temporal en Valid 2024: $\alpha \in \{0.1, 0.5, 0.9\}$ ($\alpha^*=0.9$, $\lambda^*=1.11\times 10^{-4}$) | Winsor P99.9, `log1p`, z-score, one-hot *Train-only* | `0.8126 / 0.7811 / 0.4712 / 0.1720 / 0.5222 / 0.9430` | **Bug `CCDD=NA` -> Ayacucho** en Empresas 2024–2025 ($\alpha_c = -0.7446$, $\beta_c = 0.6194$ en Empresas); sin interacciones ni splines (p. ej. `P217_SUP_ha × P204_TIPO`), generando un baseline lineal artificialmente débil en Selva (AUC `0.7165`) y sobrestimando la brecha GBDT vs lineal. |
| **ElasticNet Ex-Ante** | 23v (+ 3 `_isNA` = 78 cols dispersas) | Tuning temporal en Valid 2024: $\alpha^*=0.9$, $\lambda^*=8.52\times 10^{-5}$ | Igual | `0.8052 / 0.7789 / 0.4890 / 0.1757 / 0.5289 / 1.0381` | Mismo bug `CCDD=NA` -> Ayacucho; umbral congelado alto ($\tau^*=0.520$) provoca sensibilidad ponderada baja (`0.6027` en Test, `0.4874` en Valid). |

### 11.2 Auditoría de prevención de *data leakage* y validación

- **Prevención de fuga temporal en `Test 2025` (CUMPLE con matiz):**
  - El escalado, mediana, P99.9 y `cat_rules` se ajustan estrictamente en `Train (2015–2023)` (`R/03`).
  - `early_stopping`, `(alpha, lambda)` y el umbral congelado `tau*` se ajustan en `Valid 2024`, nunca en `Test 2025`.
  - **Matices detectados:** (a) `R/02b` ejecuta EDA sobre 2015–2025 incluido 2025; (b) `R/04` carga físicamente `base_test_df` desde `split_glm_data.rds` antes de borrarlo; (c) `R/06a` calcula la media de referencia `x_bar_w` de Linear SHAP sobre `Test 2025` en vez de `Train`.
- **Sesgo optimista en *Rolling-Origin CV* (`R/04`):** En los 3 pliegues (`2022`, `2023`, `2024`), el mismo año de validación se utiliza simultáneamente para *early stopping* (LGB/XGB), selección de `alpha`/`lambda` (ElasticNet), optimización de `tau*` (MCC) **y** reporte de las métricas del pliegue. Además, `Fold_2022` contiene 616 UAs solapadas con 2016–2021.
- **Métricas y desbalance:** Con tasa positiva poblacional del `43.24%` (clases moderadamente balanceadas), la selección de ROC-AUC, PR-AUC, MCC, Brier Score, LogLoss, calibración logística $(\alpha_c, \beta_c)$ y ECE es **metodológicamente pertinente y rigurosa**.
- **Inconsistencia en el tratamiento de `Train` vs `Test` (desempeño superior en 2025 que en 2024):** Obsérvese que todos los modelos GBDT obtienen **mejor AUC en Test 2025 (`0.8980`) que en Valid 2024 (`0.8879`)**, y mejor que el promedio Rolling (`0.8863`). Esto es plausible por cambios de composición interanual en 2025 (tasa comercial ponderada sube de `41.54%` en 2024 a `43.24%` en 2025) y confirma ausencia de sobreajuste temporal severo en el periodo evaluado, aunque no se verifica estabilidad en subgrupos de departamentos pequeños (`Callao` excluido por $n < 100$).
- **Evaluación de frameworks alternativos (`tidymodels`, `mlr3`, `caret`, `shapviz`):**
  - `caret` está en modo mantenimiento y no se recomienda para proyectos nuevos.
  - Migrar todo el entrenamiento a `tidymodels` o `mlr3` **no es obligatorio** (los motores nativos `lightgbm`, `xgboost`, `glmnet` ofrecen control directo de memoria RAM < 3 GB y pesos muestrales sin sobrecarga de copias de `tibble`/`data.frame`). Sin embargo, incorporar **`recipes`** (o un preprocesador unificado sin bugs), **`yardstick`** (para estandarizar métricas puntuales), **`shapviz`** (para visualización SHAP) y, en una fase de investigación causal, **`grf`** (bosques causales con pesos y conglomerados) o **`DoubleML`** aportaría mejoras científicas y de ingeniería reales sin sacrificar eficiencia.

---

## 12. Auditoría de librerías y dependencias

### 12.1 Inventario completo de paquetes utilizados en el proyecto

| Paquete | Versión instalada | Versión en `renv.lock` | Dónde se usa | Función en el proyecto | ¿Necesario? | Estado / Hallazgo crítico |
|---|---|---|---|---|---|---|
| `targets` | `1.12.0` | `1.12.0` | `_targets.R` | Orquestación DAG del pipeline | **Sí** | Correcto, pero infrautilizado (sin *branching* ni `out_09` sincronizado). |
| `renv` | `1.3.1` | `1.3.1` | `.Rprofile`, `renv/activate.R` | Aislamiento y congelación de paquetes | **Sí** | **DEFECTO CRÍTICO:** `renv.lock` desincronizado (faltan `glmnet` y `xgboost`); `.Renviron` deshabilita `SANDBOX` y `SYNCHRONIZED_CHECK`. |
| `DBI` | `1.3.0` | `1.3.0` | `01`, `02`, `02b`, `03`, `04` | Interfaz SQL estándar | **Sí** | Correcto (evitar `library()` top-level en `R/`). |
| `duckdb` | `2.0.0` | `2.0.0` | `01`, `02`, `02b`, `03`, `04` | Ingesta streaming 12.6 GB CSV, SQL analítico, Parquet | **Sí** | Correcto y óptimo. Aviso menor: compilado bajo R `4.6.2` en sistema con R `4.6.1`. |
| `lightgbm` | `4.7.0` | `4.7.0` | `03`, `04`, `05`, `06a`, `07` | GBDT *leaf-wise*, `lgb.convert_with_rules`, TreeSHAP nativo | **Sí** | Correcto. |
| `xgboost` | `3.2.1.1` | **AUSENTE** | `_targets.R`, `04`, `05`, `06a` | GBDT segundo orden + TreeSHAP nativo | **Sí** | **CRÍTICO:** Falta en `renv.lock` (rompe `renv::restore()`); usado sin `enable_categorical = TRUE`. |
| `glmnet` | `5.2` | **AUSENTE** | `_targets.R`, `04`, `05`, `06a` | Regresión logística ElasticNet ($L_1/L_2$) | **Sí** | **CRÍTICO:** Falta en `renv.lock` (rompe `renv::restore()`). |
| `Matrix` | `1.7-6` | `1.7-6` | `_targets.R`, `04`, `05`, `06a` | Matrices dispersas `sparse.model.matrix` y `crossprod` | **Sí** | Correcto. |
| `ggplot2` | `4.0.3` | `4.0.3` | `00`, `06b`, `08` | Gráficos científicos y ejecutivos | **Sí** | Correcto. |
| `gridExtra` | `2.3.1` | `2.3.1` | `06b`, `08` | Composición multipanel `arrangeGrob` | **Sustituible** | Funcional pero anticuado frente a `patchwork` (obliga a hacks con `ggplotGrob`/`textGrob`). |
| `scales` | `1.4.0` | `1.4.0` | `06b`, `08` (`::`) | Escala pseudo-log y formateo de comas | **Sí** | Falta declararlo en `tar_option_set(packages = ...)`. |
| `data.table` | `1.18.6.1` | `1.18.6.1` | `06a`–`08` (solo `setDTthreads`) | Ningún procesamiento real de datos | **Subutilizado** | Se invoca `setDTthreads(8L)` sin usarlo; paradójicamente sería muy útil para reemplazar `split`/`lapply`/`do.call(rbind)` en `06a`/`07` y `write.csv` sin añadir dependencia nueva (ya viene con `lightgbm`). |
| `arrow` | No instalado | **AUSENTE** | `03` L47 (`requireNamespace`) | Rama opcional muerta para leer Parquet | **No** | **Código muerto:** DuckDB ya lee Parquet de 15 MB en < 2 s; eliminar referencia a `arrow`. |
| `knitr` / `rmarkdown` | `1.52` / `2.32` | `1.52` / `2.32` | `.qmd` | Renderizado Quarto | **Sí** | Correcto. |
| `stats`, `utils`, `grid`, `grDevices` | `4.6.1` (base) | N/A (base) | Varios | Estadística base, I/O, gráficos | **Sí** | Correcto. |

### 12.2 Paquetes R adicionales recomendados (con justificación estricta)

| Paquete recomendado | Problema concreto que resuelve en este proyecto | Beneficio verificable | Prioridad |
|---|---|---|---|
| **`testthat`** | El proyecto tiene **0 pruebas automatizadas** (solo `stopifnot` acoplados a ejecución de 73 min). | Permite probar en < 5 s invariantes de `deflactar_soles`, métricas ponderadas, preprocesamiento GLM (`CCDD=NA`), codificación categórica y aditividad SHAP con datos sintéticos. | **Alta** |
| **`survey`** | `R/02b` usa Mann–Whitney/$\chi^2$ sin diseño muestral y `R/05` no valida sus SE bootstrap contra estimadores de varianza por PSU (`NSEGM`) y estrato (`ESTRATO`). | Provee `svydesign(ids = ~NSEGM, strata = ~ESTRATO, weights = ~FACTOR_PRODUCTOR)`, pruebas Rao–Scott válidas y validación exacta de errores estándar de diseño complejo. | **Alta** |
| **`patchwork`** | `R/06b` y `R/08` dedican >120 líneas a hacks de `gridExtra::arrangeGrob`, `textGrob` y extracción manual de `guide-box`. | Reemplaza `gridExtra` con sintaxis declarativa `(p1 | p2) + plot_layout(guides = "collect")`, alineación exacta de ejes y código mucho más mantenible. | **Media** |
| **`shapviz`** | `R/06b` implementa un beeswarm aproximado artesanal (histograma + `runif()`) con coloreado circular de categóricas. | Visualizaciones SHAP estándar de publicación (beeswarm, dependencia, waterfall) compatibles nativamente con matrices TreeSHAP de LightGBM/XGBoost. | **Media** |
| **`recipes`** (o módulo propio unificado) | Duplicación de preprocesamiento GLM en `03`/`04` y bug `CCDD=NA -> Ayacucho`. | Pipeline declarativo *Train-only* (`step_unknown`, `step_novel`, `step_indicate_na`, `step_impute_median`, `step_log`, `step_normalize`) serializable con el modelo. | **Media** |
| **`pointblank`** (opcional) | Validaciones de calidad de datos dispersas en 58 queries SQL y 85 `stopifnot()`. | Reporte declarativo reproducible de calidad de datos sobre DuckDB/Parquet sin código repetitivo. | **Baja/Opcional** |
| **`grf`** (solo si se mantiene objetivo causal) | `R/07` simula efectos causales usando predicciones observacionales de un GBDT con mediadores post-tratamiento. | Bosques causales (*Causal Forests*) con soporte nativo de `sample.weights = FACTOR_PRODUCTOR` y `clusters = NSEGM` para estimar CATE heterogéneos rigurosamente. | **Alta (si se busca inferencia causal)** |

> **Paquetes evaluados y DESCARTADOS deliberadamente para evitar sobrecarga:** `arrow` (redundante con DuckDB), `caret` (obsoleto), `tidymodels`/`mlr3` completos (sobreingeniería frente a `lightgbm`/`xgboost`/`glmnet` directos bajo restricción de 3 GB RAM), `DALEX`/`iml` (redundantes y mucho más lentos que TreeSHAP nativo en C++), `future`/`future.apply` (LightGBM, XGBoost y DuckDB ya paralelizan internamente en C++; paralelizar en R encima multiplicaría el consumo de RAM por encima del límite de 3 GB).

---

## 13. Evaluación de arquitectura y modularidad

### 13.1 Diagnóstico de la división actual en 12 scripts

La existencia de 12 scripts en `R/` **NO es intrínsecamente mala**, pero su división actual responde a un **crecimiento orgánico por parches** (evidenciado por los sufijos `02b`, `06a`, `06b`, los nombres obsoletos `04_...lightgbm.R` y `05_...y_shap.R`, y las funciones helper copiadas en cada archivo) más que a un diseño arquitectónico deliberado:

1. **Mezcla de funciones de dominio y scripts orquestadores:** `R/04`, `R/05`, `R/06a`, `R/06b`, `R/07` y `R/08` combinan en un mismo archivo utilidades reutilizables (métricas, loggers, etiquetado, bootstrap, gráficos) con funciones maestras `ejecutar_*` de 350–620 líneas cada una.
2. **Ausencia de capa de utilidades compartidas (`R/utils_*`):** Aunque `R/00_config_y_utils.R` pretendía ser esa capa, terminó congelado en una versión anterior mientras `04`–`08` crearon sus propias utilidades locales con sufijos `_05`, `_06a`, `_06b`, `_07`, `_08`.
3. **Granularidad inadecuada de targets pesados:** `out_04` (24.8 min) entrena los 6 modelos y los 3 folds rolling en un único monolito; `out_06a` (28.6 min) calcula SHAP para los 6 modelos y 3 periodos en un único monolito. Dividirlos por familia/escenario o separar utilidades de ejecución mejora drásticamente la iterabilidad y el aprovechamiento de la caché de `targets`.
4. **Duplicación arquitectónica grave (`informe_reproducible_ena/` vs raíz):** Mantener dos copias completas del pipeline, los resultados, las figuras y el `.bib` dentro del mismo proyecto ya provocó divergencia (`R/09` faltante en `pipeline_r/`, `.bib` con distinto tamaño). Un subproducto autocontenido debe generarse automáticamente por script de empaquetado (*build artifact*), nunca mantenerse como código fuente duplicado a mano.

---

## 14. Análisis de cantidad de líneas y complejidad

### 14.1 Desglose exacto de líneas de los 13 archivos R activos

Obtenido directamente mediante análisis estático reproducible (`readLines()` sobre los archivos reales):

| Archivo | Total líneas | Código | Comentarios | Blanco | % Código | Funciones | `stopifnot` | Función más larga (aprox.) | Diagnóstico de extensión |
|---|---:|---:|---:|---:|---:|---:|---:|---|---|
| `R/06a_calcular_shap.R` | **913** | 761 | 60 | 92 | 83.4% | 18 | 11 | `ejecutar_06a_calcular_shap` (~531 L) | **Injustificadamente largo**: mezcla 5 responsabilidades + helpers duplicados. Debe dividirse en 2–3 módulos. |
| `R/04_entrenar_validar_lightgbm.R` | **897** | 733 | 52 | 112 | 81.7% | 9 | 18 | `ejecutar_04_entrenar_validar_modelos` (~624 L) | **Injustificadamente largo**: ~200 L de código duplicado (métricas + GLM) + 3 familias en una función de 624 L. |
| `R/05_evaluar_metricas_y_shap.R` | **754** | 609 | 44 | 101 | 80.8% | 7 | 7 | `ejecutar_05_evaluacion_test2025` (~462 L) | **Parcialmente excesivo**: ~180 L duplicadas de métricas + función maestra muy larga. |
| `R/02_construir_variables_y_consolidar.R` | **744** | 666 | 28 | 50 | 89.5% | 6 | 25 | `ejecutar_02_ingenieria_variables` (~729 L) | **Función única monolítica (729 L)**: ~45% es SQL de transformación (justificado) y ~40% es código de auditoría/diccionario acoplado que debería separarse. |
| `R/06b_generar_graficos.R` | **646** | 544 | 42 | 60 | 84.2% | 10 | 2 | `ejecutar_06b_generar_graficos` (~569 L) | **Excesivo por boilerplate gráfico**: ~150 L reducibles usando `patchwork`, `shapviz` y helpers compartidos. |
| `R/07_simulacion_decisiones_2025.R` | **558** | 440 | 47 | 71 | 78.9% | 8 | 2 | `ejecutar_07_simulacion_decisiones` (~506 L) | Moderado, pero requiere rediseño metodológico completo (causal/ex-ante) y separación de helpers. |
| `R/00_config_y_utils.R` | **490** | 369 | 80 | 41 | 75.3% | 4 | 2 | `calcular_metricas_binarias` (82 L, **muerta**) | **Inflado por diccionarios inline** (120 L de `ETIQUETAS_INEI`/`ETIQUETAS_VARIABLES` + 82 L muertas). Los metadatos deben ir a CSV/YAML. |
| `R/03_particion_temporal_e_imputacion.R` | **489** | 396 | 28 | 65 | 81.0% | 5 | 10 | `ejecutar_03_particion_temporal` (~473 L) | Extensión razonable, pero su función principal de 473 L debe descomponerse en `split_oot`, `encode_trees` y `preprocess_glm`. |
| `R/08_graficos_ejecutivos_2025.R` | **452** | 383 | 30 | 39 | 84.7% | 4 | 1 | `ejecutar_08_graficos_ejecutivos` (~394 L) | ~100 L reducibles con `patchwork` y helpers compartidos. |
| `R/01_unificar_y_auditar_fuentes.R` | **401** | 340 | 23 | 38 | 84.8% | 4 | 6 | `ejecutar_01_unificacion` (~387 L) | **Extensión bien justificada** por el mapeo de 53 columnas ENA y streaming en 4 fases; conviene externalizar `especificacion` a un CSV/YAML de homologación. |
| `R/02b_eda_cientifico.R` | **241** | 200 | 14 | 27 | 83.0% | 3 | 0 | `ejecutar_02b_eda_cientifico` (~226 L) | Extensión adecuada; requiere reemplazo metodológico hacia pruebas de diseño muestral complejo (`survey`). |
| `_targets.R` | **169** | 140 | 15 | 14 | 82.8% | 0 | 0 | N/A | Extensión adecuada. |
| `R/09_renderizar_reporte_quarto.R` | **102** | 80 | 9 | 13 | 78.4% | 2 | 1 | `ejecutar_09_renderizar_quarto` (~81 L) | Extensión adecuada; simplificable usando `quarto::quarto_render()`. |
| **TOTAL (13 archivos activos)** | **6,856** | **5,661** | **472** | **723** | **82.6%** | **80** | **85** | — | — |

### 14.2 Composición funcional estimada del volumen de código (`R/`, 6,687 líneas)

Con base en la inspección línea por línea de los 12 archivos en `R/`:

- **Lógica científica y de ingeniería necesaria (~62%–66%, ~4,200–4,400 L):** SQL de homologación/limpieza en DuckDB, partición temporal, entrenamiento de 3 familias, motor matricial de bootstrap, TreeSHAP/Linear SHAP, lógica de gráficos esenciales y orquestación.
- **Visualización y composición gráfica en `ggplot2`/`gridExtra` (~15%, ~1,000 L):** Concentrada en `06b` y `08`, con ~200–250 L de boilerplate eliminable con `patchwork` y `shapviz`.
- **Código repetido o muerto (~10%–12%, ~680–800 L):** Métricas triplicadas (`00`/`04`/`05`), preprocesamiento GLM duplicado (`03`/`04`), 4 loggers, 2 guardadores PNG, 2 etiquetadores INEI, 8 bloques de hilos, constantes/rutas sin uso.
- **Configuración, catálogos y documentación inline (~10%, ~680 L):** Diccionarios de etiquetas INEI, mapeo de 53 columnas, comentarios (457 L) y metadatos que pertenecen a archivos de configuración externos (`config/*.csv` o `.yml`).

**Conclusión sobre el número de líneas:** El problema real **no es que el proyecto tenga ~6,700 líneas** —un pipeline de 12.6 GB con 6 modelos, SHAP, bootstrap y 8 figuras puede legítimamente tener entre 3,500 y 4,500 líneas bien modulares— sino que **las funciones `ejecutar_*` son procedimientos monolíticos de 400 a 729 líneas** con alta complejidad ciclomática, efectos secundarios (`<<-`, `Sys.setenv`), duplicación de lógica crítica y ausencia de pruebas unitarias.

---

## 15. Evaluación de reproducibilidad

**Clasificación global:** **Reproducibilidad parcial / NO VERIFICADA desde cero (actualmente ROTA en entorno limpio).**

### Evidencias verificadas

| Dimensión de reproducibilidad | Estado verificado | Evidencia concreta |
|---|---|---|
| **Semillas aleatorias y determinismo algorítmico** | **CUMPLE PARCIALMENTE** | `SEMILLA_GLOBAL <- 2025L` (`R/00` L338) usada en `04`, `05`, `06a`, `06b`, `07`, `08`; `deterministic = TRUE` en LightGBM (`04` L438); `PRAGMA threads=1` en DuckDB (`01` L173, `02` L42). **Brechas:** XGBoost `hist` en 4 hilos (`04` L551) puede presentar variaciones numéricas menores entre hardware/OS; `R/04` llama `set.seed()` solo una vez al inicio (L283) y no antes de cada modelo/fold; `R/06a` L137 re-siembra `set.seed(2025L)` dentro de un bucle de `vapply` (lo que corrompe el estado PRNG del resto de la función). |
| **Versiones de R y paquetes (`renv.lock`)** | **NO CUMPLE** | **Hecho comprobado:** `renv.lock` (63 paquetes, R `4.6.1`) **omite `glmnet` (`5.2`) y `xgboost` (`3.2.1.1`)**, que son dependencias obligatorias en `_targets.R` L8, `R/04`, `R/05` y `R/06a`. Además `.Renviron` (y `reports/.Renviron`) desactiva `RENV_CONFIG_SANDBOX_ENABLED=FALSE` y `RENV_CONFIG_SYNCHRONIZED_CHECK=FALSE` y apunta a `.tmp/renv`. `duckdb 2.0.0` muestra aviso de compilación bajo R `4.6.2`. |
| **Orquestación de pipeline (`targets`)** | **CUMPLE PARCIALMENTE** | `_targets.R` orquesta `out_01` a `out_08` (ejecutados el 22–23 nov según `_targets/meta/meta`), pero **`out_09_reporte` está desincronizado** (último registro `targets` del 19 nov; PDF/HTML actuales compilados fuera de `tar_make()`). `_targets/meta/meta` retiene 6 targets obsoletos de versiones previas. |
| **Paquete autocontenido (`informe_reproducible_ena/`)** | **NO CUMPLE** | `informe_reproducible_ena/pipeline_r/_targets.R` invoca `ejecutar_09_renderizar_quarto()`, pero `R/09_renderizar_reporte_quarto.R` **no existe** en `informe_reproducible_ena/pipeline_r/R/`, y su `renv.lock` también carece de `glmnet` y `xgboost`. Solo compila el PDF leyendo CSVs precalculados en `datos/`. |
| **Rutas relativas vs. absolutas** | **CUMPLE PARCIALMENTE** | El pipeline `R/00`–`R/08` usa rutas relativas; **excepción:** `R/09` L12–14 contiene rutas absolutas de Windows para Quarto (`C:/Program Files/...`). |
| **Ejecución completa desde cero** | **NO VERIFICADO** | No se re-ejecutó `tar_make()` (requeriría ~73 min + corrección previa de `renv.lock` y violaría la regla de no sobrescribir artefactos del proyecto). |

> **Conclusión de reproducibilidad:** Aunque existe infraestructura de `renv`, `targets` y semillas fijas, **una persona que clone el proyecto y siga las instrucciones del propio `README` (`renv::restore(); targets::tar_make()`) NO podrá reproducirlo** por la ausencia de `glmnet` y `xgboost` en `renv.lock`, la ausencia de `R/09` en `informe_reproducible_ena/pipeline_r/` y la necesidad de los 12.6 GB de CSVs crudos externos no versionados (sin script ni checksum SHA-256 oficial de descarga desde INEI).

---

## 16. Evaluación de robustez

- **Fortalezas comprobadas:**
  - Uso extensivo de aserciones (`85` `stopifnot()` en el pipeline) que protegen esquemas, ausencia de `NA/NaN/Inf`, orden temporal, recarga serializada `< 1e-12` y aditividad TreeSHAP `< 1e-4`.
  - Limpieza segura de recursos con `on.exit()` para conexiones DuckDB, carpetas temporales, dispositivos gráficos (`pdf(NULL)`/`dev.off()`), `sink()` y `setwd()`.
  - Manejo de archivos gzip en streaming (`gzfile` + `readBin` 8 MB en `R/01`).
- **Debilidades comprobadas:**
  - **Fragilidad ante cambios de datos o campañas futuras:** Conteos exactos hardcodeados (`3843598`, `2445214`, `1267692`, `158721`, `35687`, `length(cols_glm_exante) == 26L`) romperán el pipeline si se agrega ENA 2026 o cambia una fila.
  - **Fallos silenciosos de lógica de negocio:** `tramo_corto()` en `R/08` L349–354 reclasifica silenciosamente cualquier etiqueta no esperada (incluyendo `"5. Sin registro (NA)"`) a `"Comercial (>= 2.00 ha)"`; `R/03` L333–334 reasigna silenciosamente `CCDD = NA` a Ayacucho (`"5"`); `R/02` L86–88 colapsa 3,290 conflictos de `FACTOR_PRODUCTOR` y 13 de `CODIGO` sin advertencia ni registro.
  - **Manejo de errores pobre:** Casi cero `tryCatch()` con mensajes accionables (solo 2 en GLM de calibración en `04`/`05` y 1 en `quarto_ver` del `.qmd`); `stopifnot()` detiene el proceso sin indicar fila, variable o diagnóstico.
  - **Fuga de estado global:** `Sys.setenv(...)` top-level en `06a`–`08` y súper-asignaciones `<<-` en `04`, `06a` y `07`.

---

## 17. Evaluación de escalabilidad

- **Evaluación para el volumen actual (6.29M crudo -> 1.27M limpio) y crecimiento futuro (2×–5×, p. ej. 2015–2030):**
  - **Ingesta (`R/01` y `R/02` — ESCALA MUY BIEN):** DuckDB fuera de memoria con `memory_limit='3GB'` y Parquet ZSTD escala linealmente a decenas de millones de filas sin requerir RAM proporcional al tamaño del archivo.
  - **EDA (`R/02b` — ESCALA MAL):** Traer 1.27M × 8 doubles a R para `cor(..., method="spearman")` y 8 veces 1.27M filas para `wilcox.test()` agotará 3 GB RAM si el dataset crece 3×–4×. Debe ejecutarse en DuckDB o mediante estimadores de diseño complejo sobre submuestras/agregados.
  - **Partición y matrices (`R/03` y `R/04` — ESCALA REGULAR):** `R/03` carga todo el Parquet en R (`df`: 1.27M × 35 cols) y construye matrices `double` densas en memoria (`X_train_lgb` ~204 MB; `split_rolling_folds.rds` guarda 3 copias solapadas de `2015–2021`, `2015–2022` y `2015–2023`, sumando ~2.5M filas de matrices densas en disco/RAM). Al crecer a 2030, `split_rolling_folds.rds` crecerá cuadráticamente ($O(T^2)$) en lugar de almacenar índices temporales sobre un único dataset base.
  - **Bootstrap (`R/05` — ESCALA BIEN EN RAM, REGULAR EN CPU):** El diseño en bloques `B_chunk = 25` mantiene RAM < 150 MB, pero toma **937 s (15.6 min)** en 1 hilo de R (ver Sección 18).
  - **TreeSHAP (`R/06a` — PRINCIPAL CUELLO DE BOTELLA):** Toma **1,717.6 s (28.6 min)** para 4 modelos GBDT sobre `158.7k + 100k + 50k = 308.7k` filas por modelo (~1.23M evaluaciones TreeSHAP exactas). Con `best_iter = 1,054` árboles de profundidad 8, la complejidad $O(T L D^2)$ es alta y no admite reanudación parcial por modelo al ser un solo target monolítico.

---

## 18. Evaluación de eficiencia

### 18.1 Tiempos reales medidos del pipeline (extraídos de `_targets/meta/meta` y logs)

| Etapa / Target | Tiempo real medido | % del tiempo total (01–08) | Operación dominante |
|---|---:|---:|---|
| `out_06a` (TreeSHAP + Linear SHAP) | **1,717.62 s (28.6 min)** | **39.0%** | TreeSHAP C++ en 4 GBDT (LGB Comp: 629 s, XGB Comp: 579 s, XGB ExA: 301 s, LGB ExA: 194 s; ElasticNet: 6.7 s) |
| `out_04` (Entrenamiento 6 modelos + Rolling) | **1,487.98 s (24.8 min)** | **33.8%** | 4 folds × 2 escenarios de LGB y XGB (4 hilos) + relectura Parquet y 3 alphas de ElasticNet |
| `out_05` (Test 2025 + Bootstrap `B=1000`) | **937.04 s (15.6 min)** | **21.3%** | `evaluar_bloque_bootstrap()`: 40 bloques × 6 modelos × 2 (Pond/Mues) de `rowsum()`/`apply(cumsum)` en R single-thread |
| `out_01` (Ingesta 12.6 GB CSV -> DuckDB) | 117.78 s (2.0 min) | 2.7% | Streaming disco/parsing CSV en `threads=1` |
| `out_07` (Simulaciones 2025) | 42.02 s | 1.0% | 11 predicciones vectorizadas LightGBM (~3.1 s c/u) |
| `out_02b` (EDA científico) | 34.83 s | 0.8% | 8 `wilcox.test()` + `cor(spearman)` en R sobre 1.27M filas |
| `out_03` (Partición + splits) | 29.70 s | 0.7% | Codificación + compresión gzip de 5 RDS |
| `out_02` (Ingeniería DuckDB + Parquet) | 19.71 s | 0.4% | Joins SQL + 58 queries de auditoría |
| `out_06b` (5 gráficos SHAP) | 13.03 s | 0.3% | Render PNG 300 DPI (`fig2` beeswarm 15k×12 puntos) |
| `out_08` (3 gráficos ejecutivos) | 4.59 s | 0.1% | Render PNG 300 DPI |
| **TOTAL PIPELINE (`out_01`–`out_08`)** | **4,404.30 s (73.4 min)** | **100.0%** | 94.1% del tiempo concentrado en `06a`, `04` y `05` |

### 18.2 Ineficiencias concretas detectadas

1. **Bootstrap en `R/05` (`937 s`) repite trabajo evitable:** En `evaluar_bloque_bootstrap()` (L259–260), usa `apply(pos_g, 2L, cumsum)` (bucle R sobre columnas) y construye `W_pos`/`W_neg` copiando la matriz `158,721 × 25` tres veces (`W_ord`, `W_pos`, `W_neg`, ~95 MB/iteración) × 6 modelos × 2 ponderaciones × 40 bloques = **480 veces**. Pre-dividir índices `ord_pos` y `ord_neg` una vez en `preparar_modelo_bootstrap()` y usar `matrixStats::colCumsums()` (o C++ / vectorización directa) reduciría este tiempo sustancialmente (~3×–5×) sin cambiar un solo dígito del resultado.
2. **Desperdicio de memoria y disco en `R/03` y `R/04`:** `split_rolling_folds.rds` almacena 3 copias casi completas de `X_train` (724k + 830k + 943k filas). Guardar solo `X_all_train` (943k) + los 3 vectores de índices y `cat_rules` reduciría tamaño en disco y I/O ~65%. Además, `R/04` repite `Fold_2024` para LightGBM y XGBoost **dos veces exactas** (primero en el loop Rolling L451–482 y luego como “Modelo final Train 2015–2023 -> Valid 2024” L485–510 — **¡4 entrenamientos GBDT idénticos ejecutados por duplicado!**, desperdiciando ~4–6 minutos; en ElasticNet sí reutilizó `Fold_2024` en L684, pero en LGB y XGB lo entrenó dos veces).
3. **`R/01` usa `PRAGMA threads=1`:** Justificado en `01` por tope de 3 GB RAM en CSV de 12.6 GB, pero en `02` (`19.7 s`) y `02b` (`34.8 s`) sobre Parquet de 15.4 MB usar `threads=4` es seguro y más rápido.
4. **58 queries secuenciales en `R/02` (L618–677)** y carga de 943k filas en `R/07` L86 solo para leer `cat_rules`.
5. **TreeSHAP en `R/06a` (`1,717.6 s`):** Calcula TreeSHAP sobre `100%` de Test 2025 (`158,721` filas) + `100k` Train + `50k` Valid para los 4 GBDT. Para el propósito de estabilidad de rangos Spearman (27 valores agregados), `30k–50k` estratificadas en Train/Valid dan correlaciones de rango virtualmente idénticas a 100k/50k en la mitad del tiempo (aunque mantener 100% de Test para `LightGBM_Completo`/`Ex_Ante` sí es valioso para `R/06b` y subgrupos).

---

## 19. Evaluación de trazabilidad

- **Aspectos positivos verificados:**
  - Huella XOR determinista (`2829371582876984172`) sobre el Parquet limpio; logs con timestamps en `06a`, `06b`, `07`, `08`; `sessionInfo()` guardado en `results/05_modelamiento/metadatos_entrenamiento_sessionInfo.txt`; `reports/reporte_ena_2015_2025.qmd` carga dinámicamente las tablas CSV con candados `stopifnot()`.
- **Rupturas graves de trazabilidad verificadas:**
  1. **Ausencia total de Git (`.git` no existe):** No hay historial de commits, etiquetas (*tags*), *diffs* ni manera de saber qué código produjo los artefactos obsoletos del 16 y 19 de noviembre frente a los del 22–23 de noviembre.
  2. **Artefactos huérfanos sin script generador:** `results/04_exploracion/auditoria_diccionarios_29vars.csv` (22 nov 22:23), `results/08_resultados/*.docx` (16 nov), `results/08_resultados/interpretaciones_resultados_ena_2015_2025.txt` (16 nov), `articulo_ena_ieee.tex` y `matriz_citas_anotada.md` no tienen ningún script en `R/` ni target en `_targets.R` que los genere.
  3. **Colisión de metadatos duplicados:** Existen dos `metadatos_entrenamiento_sessionInfo.txt` distintos (`results/05_modelamiento/` del 23 nov con 6 modelos vs `results/08_resultados/` del 19 nov del pipeline anterior).
  4. **Reportes compilados fuera de `_targets`:** El último `reporte_ena_2015_2025.pdf` y `.html` (23 nov 16:50) no coinciden con `_targets/meta/meta` (19 nov), y `informe_reproducible_ena/` no forma parte del DAG.

---

## 20. Evaluación de mantenibilidad

**Diagnóstico:** **Baja a media (CUMPLE PARCIALMENTE).**

- **Factores que dificultan el mantenimiento:**
  1. Funciones monolíticas de 400–729 líneas sin separación de capas (datos, métricas, modelado, visualización).
  2. Duplicación activa en 2 niveles: dentro de `R/` (métricas ×3, GLM ×2, loggers ×4) y entre raíz y `informe_reproducible_ena/pipeline_r/` (12 archivos completos duplicados).
  3. Nombres de archivo que contradicen su contenido (`04_entrenar_validar_lightgbm.R`, `05_evaluar_metricas_y_shap.R`).
  4. Documentación contradictoria (`README.md`, `docs/documentacion_tecnica_pipeline.txt` y `RUTAS_PROYECTO` describen arquitecturas anteriores).
  5. Textos hardcodeados en gráficos (`R/06b`, `R/08`) que obligan a editar manualmente strings ante cualquier re-entrenamiento.
- **Factores positivos que facilitan la refactorización futura:**
  - Estilo de código legible y ordenado con cabeceras de sección claras; convenciones consistentes de nombres de variables del esquema INEI; uso de `targets` ya introducido.

---

## 21. Evaluación de pruebas y validación

- **Pruebas automatizadas (`testthat` / `tests/`):** **NO CUMPLE (0 archivos de prueba).** No existe carpeta `tests/` ni `testthat` en `renv.lock`.
- **Aserciones en tiempo de ejecución (`stopifnot()`):** Existen **85 `stopifnot()`** embebidos en `R/00`–`09`. Esto proporciona **validación de integración en ejecución**, pero **no sustituye a pruebas unitarias**:
  - No se puede probar `calcular_metricas_binarias`, `optimizar_umbral_mcc`, `evaluar_bloque_bootstrap`, `preprocesar_fold_glm` ni `tramo_corto` en segundos con casos borde (p. ej. `CCDD = NA` ausente en Train, categoría `"5. Sin registro (NA)"`, empates exactos de probabilidad, pesos extremos `1.0` vs `100.0`).
  - De haber existido 5 pruebas unitarias `testthat`, se habrían detectado automáticamente el bug de `CCDD = NA -> moda`, el bug de `tramo_corto()`, el error de XGBoost sin `enable_categorical`, y la omisión de `ESTRATO`.

---

## 22. Evaluación de resultados

### 22.1 Coherencia entre código actual y tablas generadas (22–23 nov)

Se verificaron las tablas actuales en `results/04_exploracion/`, `results/05_modelamiento/`, `results/06_evaluacion_test/`, `results/07_shap_y_graficos/` y `results/08_resultados/`, así como su reflejo en `informe_reproducible_ena/datos/` y `reports/reporte_ena_2015_2025.qmd`:

- **Consistencia numérica interna (CUMPLE para los artefactos del 22–23 nov):**
  - Los 20 archivos de `informe_reproducible_ena/datos/` son **byte-idénticos (SHA-256)** a los archivos actuales de `results/`.
  - Las cifras en `reports/reporte_ena_2015_2025.qmd` (AUC `0.8980`, $\Delta\text{AUC}=+0.0854$, $\beta=1.0079$, umbral `0.1154 ha`, Escenario 3 `57.92%`) coinciden exactamente con los CSV del 23 nov y pasan los candados `stopifnot` del `.qmd`.
  - La recarga serializada de los 6 modelos verificó `diff < 1e-12` y la aditividad TreeSHAP/Linear SHAP verificó `max|diff| <= 7.22e-6` (`progreso_06a.log`).
- **Contradicciones graves con resultados antiguos coexistentes en el mismo directorio `results/` (NO CUMPLE en limpieza/gobernanza):**
  - `results/07_evaluacion/comparacion_modelos_2025.csv` (19 nov) reporta `LightGBM Completo (29v)` con `ROC_AUC = 0.9046` (muestral) / `0.8976` (ponderado) y `LightGBM Ex-Ante (27v)` con `ROC_AUC = 0.8987` — **radicalmente distinto** al resultado actual `results/06_evaluacion_test/metricas_test2025_6modelos_con_ic95.csv` (`LightGBM_Completo 27v`: `0.9061` muestral / `0.8980` ponderado; `LightGBM_Ex_Ante 23v`: `0.8465` muestral / `0.8402` ponderado).
  - Asimismo, `results/08_resultados/Informe_Final_IEEE_ENA_2015_2025.docx`, `Informe_Ejecutivo_Decisiones_ENA_2025.docx` y `interpretaciones_resultados_ena_2015_2025.txt` (del **16 nov**) contienen cifras obsoletas de corridas anteriores a la versión final del 23 nov.
- **Inconsistencias científicas sustantivas en los resultados actuales:**
  1. Los resultados de **XGBoost** (`0.8979` / `0.8397` AUC y su ranking SHAP) reflejan un XGBoost **mal configurado** (categóricas nominales como floats ordinales).
  2. Los **IC 95% y $p$-valores** de `metricas_test2025_6modelos_con_ic95.csv` y `comparacion_pareada_bootstrap_test2025.csv` están **subestimados en ~15%** al remuestrear `LLAVE_UA` en lugar de `NSEGM` (PSU).
  3. Los resultados de **ElasticNet** en el subgrupo `Empresa Agropecuaria` (`AUC = 0.8495`, `Calib_Intercepto = -0.7446`, `Calib_Pendiente = 0.6194`) están contaminados por el bug `CCDD = NA -> Ayacucho`.
  4. Los resultados de **`simulacion_palancas_2025.csv`** y **`simulacion_escenarios_2025.csv`** (especialmente el efecto negativo de `P701`/`P801` y el efecto masivo de `P707_1`) están sesgados por **mediación post-tratamiento, causalidad inversa y extrapolación OOD** al ejecutarse sobre `LightGBM_Completo`.
  5. En **`eda_tabla1_numericas.csv`**, la media de `PRODUCCION_KG` para autoconsumo (`95,183 kg`, DE `5.84M`) supera a la de venta (`86,397 kg`, DE `4.47M`) por la presencia de outliers sin depurar (`max = 2.67 × 10^9 kg`).

---

## 23. Matriz global de cumplimiento

> **Regla metodológica:** No se asignan porcentajes ni puntajes numéricos arbitrarios. Cada criterio se clasifica estrictamente en una de las cinco categorías exigidas (`CUMPLE`, `CUMPLE PARCIALMENTE`, `NO CUMPLE`, `NO VERIFICADO`, `NO APLICA`) con base exclusiva en evidencia comprobada.

| # | Criterio profesional | Nivel de cumplimiento | Evidencia principal encontrada | Riesgos clave |
|---:|---|---|---|---|
| 1 | **Reproducibilidad** | **NO CUMPLE** | `renv.lock` omite `glmnet` y `xgboost`; `.Renviron` deshabilita checks de `renv`; `out_09` fuera de `_targets`; `pipeline_r/` roto sin `R/09`. | Imposibilidad de reconstruir el proyecto en una máquina limpia siguiendo el `README`. |
| 2 | **Robustez** | **CUMPLE PARCIALMENTE** | 85 `stopifnot()` y buen uso de `on.exit()`, pero conteos mágicos fijos, bugs silenciosos (`CCDD=NA`, `tramo_corto`), `<<-` y escaso `tryCatch`. | Fallos silenciosos o roturas inmediatas al actualizar datos ENA. |
| 3 | **Escalabilidad** | **CUMPLE PARCIALMENTE** | DuckDB + Parquet ZSTD escalan muy bien en `01`–`02`; `02b`, `03` (`split_rolling_folds` $O(T^2)$) y `06a` (28.6 min monolítico) escalan mal. | Cuellos de RAM en `02b`/`03` y tiempos > 2 h si se agregan nuevas campañas. |
| 4 | **Eficiencia computacional** | **CUMPLE PARCIALMENTE** | Streaming DuckDB (118 s para 12.6 GB) y bootstrap por bloques en RAM < 150 MB son buenos; pero `Fold_2024` se entrena 2× en LGB/XGB, `05` tarda 15.6 min en R single-thread, `02` hace 58 queries SQL y `07` carga 943k filas solo por `cat_rules`. | Desperdicio de ~15–25 min por corrida completa y recomputación monolítica. |
| 5 | **Trazabilidad** | **CUMPLE PARCIALMENTE** | Hash XOR, logs `06a`–`08`, `sessionInfo` y carga dinámica en `.qmd`; pero sin Git, 25+ artefactos obsoletos mezclados, CSV/DOCX huérfanos y `out_09` desincronizado. | Confusión entre versiones de resultados (29v vs 27v) y pérdida de linaje real. |
| 6 | **Modularidad** | **CUMPLE PARCIALMENTE** | Separación por etapas `00`–`09`, pero funciones `ejecutar_*` monolíticas de 400–729 L, utilidades duplicadas y targets pesados sin granularidad. | Cualquier cambio menor exige editar bloques gigantes y re-ejecutar targets de 25–29 min. |
| 7 | **Mantenibilidad** | **CUMPLE PARCIALMENTE** | Código legible y comentado, pero alta duplicación (métricas ×3, GLM ×2, loggers ×4), nombres de archivo obsoletos, copias duplicadas en `informe_reproducible_ena/` y documentación desactualizada. | Alta probabilidad de corregir un bug en un archivo y dejarlo vivo en otro. |
| 8 | **Legibilidad** | **CUMPLE PARCIALMENTE** | Nomenclatura de dominio clara, indentación uniforme y secciones rotuladas; penalizada por funciones excesivamente largas (hasta 729 L) y súper-asignación `<<-`. | Curva de comprensión lenta para auditores o nuevos colaboradores. |
| 9 | **Reutilización** | **NO CUMPLE** | `calcular_metricas_binarias()` en `R/00` tiene 0 usos; 8/15 llaves de `RUTAS_PROYECTO` sin uso; lógica de métricas, GLM, loggers y etiquetado copiada en cada script. | Falla el principio DRY declarado en `R/00`. |
| 10 | **Integridad de datos** | **CUMPLE PARCIALMENTE** | 0 rechazos CSV, validación de padding AN3/AN4, deflación IPC verificada `< 1e-6`, 0 conflictos UA en 7 variables; pero `ESTRATO` perdido (100% NULL), 3,290 conflictos en `FACTOR_PRODUCTOR`, 13 en `CODIGO`, 976 `P217 > P104` y rendimientos de `3e7 kg/ha`. | Sesgo en pesos de 3,290 UAs, distorsión de medias EDA y pérdida de estratificación real. |
| 11 | **Validación** | **CUMPLE PARCIALMENTE** | Excelente separación OOT para Test 2025, recarga `< 1e-12` y aditividad SHAP `< 1e-4`; pero sesgo optimista en Rolling CV, EDA tocando 2025 y ausencia de validación externa de métricas/SE. | Métricas Rolling ligeramente optimistas e IC 95% de Test subestimados. |
| 12 | **Seguridad** | **CUMPLE PARCIALMENTE** | Sin credenciales hardcodeadas ni acceso a red en ejecución; pero `ruta_14_24` se interpola en SQL sin escape de apóstrofes (`R/01` L207) y `R/09` ejecuta `system2` con rutas locales. No se detectaron datos personales identificables (PII) en código ni tablas procesadas (INEI anonimiza Empresas). | Riesgo menor de rotura/inyección SQL local si hay caracteres especiales en rutas. |
| 13 | **Gestión de dependencias** | **NO CUMPLE** | `glmnet` y `xgboost` ausentes de `renv.lock`; `arrow` referenciado sin existir; `.Renviron` anula `renv` sandbox y synchronized check; `scales` omitido en `tar_option_set`. | Entorno no reconstruible de forma fiable. |
| 14 | **Control de versiones** | **NO CUMPLE** | `git status` confirmó `fatal: not a git repository` (no existe `.git`), pese a existir `.gitignore` y `.gitkeep`. | Cero historial auditable, cero control de cambios ni rollback seguro. |
| 15 | **Documentación** | **CUMPLE PARCIALMENTE** | `.qmd` muy bien redactado y cabeceras de scripts informativas; pero `README.md` y `docs/documentacion_tecnica_pipeline.txt` están **obsoletos** (describen el viejo pipeline 29v de 6 scripts en `revision/`). | Induce a error a cualquier lector o revisor que consulte `README.md` o `docs/`. |
| 16 | **Pruebas automatizadas** | **NO CUMPLE** | `Test-Path tests` = `False`; `testthat` ausente de `renv.lock`; 0 pruebas unitarias. | Regresiones y casos borde pasan inadvertidos hasta corridas completas de 73 min. |
| 17 | **Gestión de errores** | **CUMPLE PARCIALMENTE** | `stop()` para archivos faltantes y `stopifnot()` para contratos; pero ausencia de `tryCatch` informativo, de validación de esquemas declarativa y de manejo explícito de casos borde (`NA` nuevos). | Diagnóstico lento ante fallos en producción o re-ejecución. |
| 18 | **Portabilidad** | **CUMPLE PARCIALMENTE** | Rutas relativas en `00`–`08`, pero `R/09` L12–14 hardcodea rutas de Windows (`C:/Program Files/...`), `.Renviron` fija rutas `.tmp/renv` y `duckdb` presenta discrepancia menor de versión R (`4.6.2` vs `4.6.1`). | Falla al portar `R/09` o `renv` a Linux/macOS o entornos CI/CD. |
| 19 | **Calidad científica** | **CUMPLE PARCIALMENTE** | Diseño OOT sólido, ponderación muestral y evaluación multi-métrica bien planteadas; **severamente comprometida** por: (a) simulación causal sobre modelo con mediadores post-cosecha (`R/07`), (b) XGBoost ordinal sobre categóricas (`R/04`), (c) bootstrap por UA en vez de PSU (`R/05`), (d) exclusión injustificada de `P212`/`P213` y (e) pruebas EDA sin diseño muestral. | Conclusiones prescriptivas sobre programas institucionales (`P701`/`P704`/`P801`) y comparación LGB vs XGB son vulnerables a rechazo en revisión por pares rigurosa. |
| 20 | **Calidad de ingeniería** | **CUMPLE PARCIALMENTE** | Gran acierto en DuckDB streaming y memoria < 3 GB; penalizada por falta de Git, `renv.lock` roto, 1.13 GB de artefactos obsoletos, código duplicado, funciones monolíticas y ausencia de tests. | Deuda técnica elevada que encarece cualquier extensión o auditoría futura. |

---

## 24. Hallazgos clasificados por prioridad

### CRÍTICAS (comprometen la validez científica, estadística o la reproducibilidad básica)

- **C1.** `renv.lock` omite `glmnet` y `xgboost` + `.Renviron` deshabilita verificación de sincronización (`renv.lock`, `.Renviron`, `informe_reproducible_ena/pipeline_r/`).
- **C2.** Falacia causal, sesgo de mediador/colisionador post-tratamiento (inversión verificada de signo en `P701`, `P801`, `P104_SUP_ha`), causalidad inversa en `P707_1` y extrapolación OOD en `R/07_simulacion_decisiones_2025.R`.
- **C3.** XGBoost (`R/04` L566–617 y `R/06a` L557) trata las 20 variables categóricas nominales (incluidos 25 departamentos `CCDD`) como continuas ordinales por omitir `enable_categorical = TRUE` / `feature_types = "c"`.
- **C4.** Bootstrap en `R/05` (L487–504) remuestrea `LLAVE_UA` en lugar de la PSU `NSEGM` y carece de `ESTRATO` (omitido en `R/01`), subestimando los errores estándar en ~15% (verificado: `1.15×` en Brier ponderado).

### ALTAS (impacto importante en calidad, validez de subgrupos, gobernanza y reproducibilidad)

- **A1.** Bug de mapeo en `R/03` (L328–334): `CCDD = NA` (100% de Empresas Agropecuarias en 2024–2025) es asignado silenciosamente al departamento modal `CCDD = 5` (Ayacucho) en `ElasticNet`, descalibrando severamente ese dominio (`Calib_Intercepto = -0.7446`, `Calib_Pendiente = 0.6194`).
- **A2.** Exclusión metodológicamente inconsistente de `P212` (0.00% NA verificado) y `P213` (salto determinista 100% secano) en `R/02`.
- **A3.** Ausencia total de control de versiones Git (`.git` no inicializado) y ausencia de pruebas automatizadas (`tests/` y `testthat`).
- **A4.** Convivencia de ~1.13 GB y 25+ archivos obsoletos (del 16–19 nov) mezclados con resultados actuales, más duplicación rota en `informe_reproducible_ena/pipeline_r/` (falta `R/09` aunque `_targets.R` lo invoca) y desincronización de `out_09_reporte` en `_targets/meta/meta`.
- **A5.** Ausencia de tuning de hiperparámetros para LightGBM y XGBoost + sesgo optimista en *Rolling-Origin CV* (early stopping, lambda y `tau*` ajustados sobre el mismo año evaluado en `R/04`).
- **A6.** Pruebas estadísticas EDA (`R/02b`) no ponderadas ni corregidas por conglomerado sobre el universo completo 2015–2025 (incluyendo Test 2025).
- **A7.** `CODIGO = 2` (Empresas) sufre dominio/peso marginal extremo (`0.04%–0.12%` del peso total, ausente en 2021–2023, `SHAP = 0` en 3 de 4 GBDT) y 3,290 UAs presentan conflictos internos en `FACTOR_PRODUCTOR` silenciados por `MIN()` en `R/02`.

### MEDIAS (arquitectura, modularidad, eficiencia, mantenimiento y documentación)

- **M1.** Triplicación de métricas binarias (`R/00` muerto, `R/04`, `R/05`), duplicación de preprocesamiento GLM (`R/03`, `R/04`), cuadruplicación de logger (`06a`–`08`) y duplicación de helpers gráficos y de etiquetado.
- **M2.** `R/00_config_y_utils.R` desactualizado (8/15 llaves de `RUTAS_PROYECTO` y 3 vectores de variables sin uso).
- **M3.** Linear SHAP en `R/06a` (L678) centra `x_bar_w` en Test 2025 en vez de Train; estabilidad temporal mide cambio de covariables sobre un modelo fijo, no estabilidad de re-entrenamiento.
- **M4.** Valores y rankings hardcodeados en subtítulos de `R/06b` (L424–432, 575, 608) y `R/08` (L221, 316, 420), más bug latente en `tramo_corto()` (`R/08` L349–354).
- **M5.** Outliers extremos sin acotamiento en `PRODUCCION_KG` (`2.67 × 10^9 kg`, rendimiento `3e7 kg/ha`) y 976 filas `P217 > P104`.
- **M6.** Ineficiencias evitables: entrenamiento duplicado de `Fold_2024` para LGB/XGB en `R/04`; 58 queries SQL en bucle en `R/02`; carga de 943k filas en `R/07` solo para `cat_rules`; bootstrap single-thread lento en `R/05` (`937 s`); targets monolíticos `out_04` y `out_06a`.
- **M7.** Documentación obsoleta (`README.md`, `docs/documentacion_tecnica_pipeline.txt`) y nombres de archivo desactualizados (`04_...lightgbm.R`, `05_...y_shap.R`).

### BAJAS (estilo, portabilidad menor y limpieza)

- **B1.** `library()` y `Sys.setenv(OMP_NUM_THREADS=...)` + `setDTthreads(8L)` ejecutados a nivel top-level en `R/` (incluyendo scripts que no usan `data.table`).
- **B2.** Rama muerta `requireNamespace("arrow")` en `R/03` L47; uso de `<<-` en `R/04`, `R/06a`, `R/07`.
- **B3.** Rutas absolutas de Windows en `R/09` L12–14 y sin escape de apóstrofe para `ruta_14_24` en `R/01` L207.
- **B4.** Sin corrección por comparaciones múltiples (Holm/BH) en las 72 pruebas bootstrap de `R/05`, ni detección diferenciada de centinelas en `R/02` L643.
- **B5.** Triplicación de `referencias_ena.bib` con divergencia de tamaño (15,902 B vs 15,849 B).

---

## 25. Arquitectura profesional recomendada

La estructura propuesta conserva el flujo `targets` + `DuckDB` + `Quarto`, elimina la duplicación y desacopla utilidades puras (probables con `testthat`) de las etapas del pipeline:

```text
Data_Science_/
├── .git/                                # [NUEVO] Repositorio Git real
├── .gitignore                           # Actualizado (incluir *.rds pesados, .tmp/, _targets/)
├── .Rprofile / .Renviron                # Limpio (renv sandbox/sync activos)
├── renv.lock                            # Regenerado con renv::snapshot() incluyendo glmnet, xgboost, testthat, patchwork, survey, shapviz
├── _targets.R                           # DAG granular con targets separados por familia/escenario y sin grep() frágil
├── README.md                            # Actualizado al pipeline real y pasos verificables
├── config/
│   ├── schema_ena_2015_2025.csv         # [EXTRAÍDO de R/01] Especificación de homologación (incl. ESTRATO, P212, P213)
│   ├── etiquetas_inei_2025.yml          # [EXTRAÍDO de R/00] Etiquetas oficiales INEI
│   └── ipc_peru_2015_2025.csv           # [EXTRAÍDO de R/00] Serie IPC con fuente y fecha de corte
├── R/
│   ├── 00_config.R                      # [LIMPIADO] Solo carga de config/, constantes activas y rutas vigentes
│   ├── utils_io.R                       # [NUEVO] resolver_ruta, crear_logger, guardar_png_300dpi, config_duckdb
│   ├── utils_metrics.R                  # [NUEVO] Única implementación de métricas ponderadas, calibración, umbral MCC y bootstrap PSU
│   ├── utils_preprocess.R               # [NUEVO] Única implementación de codificación árboles (LGB/XGB categórico) y GLM (sin bug CCDD=NA)
│   ├── 01_ingesta_duckdb.R              # [MANTENER + ESTRATO] Streaming CSV -> DuckDB
│   ├── 02_ingenieria_variables.R        # [MANTENER + LIMPIAR] SQL limpio + P212/P213 + manejo conflictos FACTOR/CODIGO
│   ├── 02b_auditoria_y_eda.R            # [FUSIONAR auditoría de 02 + EDA 02b] EDA Train-only con diseño muestral (survey)
│   ├── 03_particion_y_splits.R          # [DIVIDIR GLM test aparte] Splits ligeros + cat_rules aparte + índices rolling
│   ├── 04_modelado_entrenamiento.R      # [RENOMBRAR + DIVIDIR en 3 funciones por familia] LGB, XGB (enable_categorical=TRUE), ElasticNet + tuning
│   ├── 05_evaluacion_test_psu.R         # [RENOMBRAR] Evaluación ciega Test 2025 + Bootstrap por PSU (NSEGM) y ESTRATO
│   ├── 06a_explicabilidad_shap.R        # [SIMPLIFICAR] TreeSHAP + Linear SHAP (centrado en Train) con targets por modelo
│   ├── 06b_figuras_shap.R               # [SIMPLIFICAR] patchwork + shapviz, 0 cifras hardcodeadas
│   ├── 07_analisis_politica.R           # [REDISEÑAR] Sensibilidad sobre Ex-Ante (sin mediadores) o Causal Forest (grf) con IC 95%
│   ├── 08_figuras_ejecutivas.R          # [SIMPLIFICAR] patchwork, 0 cifras hardcodeadas, corregir tramo_corto()
│   └── 09_reporte_y_empaquetado.R       # [MEJORAR] quarto::quarto_render() + generación automática de bundle autocontenido
├── tests/
│   └── testthat/
│       ├── test-metrics.R               # Validación métricas ponderadas y SE PSU vs survey
│       ├── test-preprocess.R            # Validación CCDD=NA, P214=0, cero leakage y factor XGB
│       └── test-utils.R                 # Validación deflactar_soles, tramo_corto, etiquetado
├── data/
│   ├── raw/                             # Insumos crudos inmutables + SHA256SUMS.txt
│   └── processed/                       # SOLO artefactos vigentes (eliminar 1.11 GB legacy)
├── models/                              # SOLO los 6 modelos vigentes (eliminar .txt legacy)
├── results/                             # SOLO carpetas vigentes (eliminar results/07_evaluacion/ y .docx/.txt obsoletos)
├── reports/                             # Único reporte fuente .qmd + referencias_ena.bib único
├── docs/                                # Documentación técnica actualizada
└── auditorias/                          # Informes de auditoría independientes
```

**Reglas concretas de refactorización:**
- **Mantener (corrigiendo bugs):** `01`, `02`, `03`, `06a`, `06b`, `08`, `09`.
- **Renombrar y modularizar:** `04_entrenar_validar_lightgbm.R` -> `04_modelado_entrenamiento.R`; `05_evaluar_metricas_y_shap.R` -> `05_evaluacion_test_psu.R`.
- **Rediseñar metodológicamente:** `02b_eda_cientifico.R` (diseño muestral + Train-only) y `07_simulacion_decisiones_2025.R` (eliminar sesgo de mediador/causalidad inversa).
- **Extraer a módulos puros:** `utils_io.R`, `utils_metrics.R`, `utils_preprocess.R` + `config/`.
- **Eliminar tras respaldo/archivo:** Artefactos legacy del 16–19 nov (`1.13 GB`), código muerto en `R/00`, y copia manual `informe_reproducible_ena/pipeline_r/` (sustituir por tarea automatizada de empaquetado).

---

## 26. Plan de mejora priorizado

> **Distinción explícita:** Los ítems **P1–P9 (CRÍTICAS y ALTAS)** son **correcciones necesarias** para que el proyecto sea científicamente defendible y reproducible. Los ítems **P10–P14 (MEDIAS y BAJAS)** son **mejoras de ingeniería y estilo opcionales/recomendables**.

| ID | Prioridad | Tipo | 1. Problema | 2. Archivo(s) afectado(s) | 3. Evidencia verificada | 4. Consecuencia | 5. Solución propuesta | 6. Paquete R recomendado | 8. Riesgo de aplicar el cambio |
|---|---|---|---|---|---|---|---|---|---|
| **P1** | **CRÍTICA** | Corrección necesaria | `renv.lock` omite `glmnet` y `xgboost`; `.Renviron` anula sync/sandbox; `pipeline_r/` omite `R/09`. | `renv.lock`, `.Renviron`, `reports/.Renviron`, `informe_reproducible_ena/pipeline_r/` | `static_metrics.R` sec. 2 (`in_renv_lock=FALSE` para `glmnet` y `xgboost`); `diff` confirmó `R/09` ausente en `pipeline_r/`. | `renv::restore(); tar_make()` falla de inmediato en cualquier entorno limpio. | Habilitar sync en `.Renviron`, instalar/verificar dependencias en librería `renv`, ejecutar `renv::snapshot()` y validar restauración en entorno limpio; generar bundle `informe_reproducible_ena/` automáticamente desde script. | `renv` | **Bajo** (no altera resultados numéricos; valida reproducibilidad real). |
| **P2** | **CRÍTICA** | Corrección necesaria | Simulación “contrafactual” en `R/07` usa `LightGBM_Completo` (bloquea mediadores post-cosecha, introduce causalidad inversa vía `P707_1` y crea perfiles OOD). | `R/07_simulacion_decisiones_2025.R`, `R/08_graficos_ejecutivos_2025.R`, `reports/reporte_ena_2015_2025.qmd` | `shap_importancia_6modelos_test2025.csv`: `P701`, `P801` y `P104_SUP_ha` son `+` en `Ex-Ante` e invierten a `-` en `Completo`. `P707_1` está declarada simultánea en `R/00` L80. | Conclusiones prescriptivas sesgadas contra capacitación/asociatividad y sobrestimación de `P707_1`/`P214`. | (a) Separar estrictamente análisis predictivo de inferencia causal; (b) si se mantiene simulación prescriptiva, ejecutarla sobre `Ex-Ante` sin `P707_1`/mediadores usando incremento esperado $\sum w_i \Delta \hat{p}_i$ con IC bootstrap; (c) para efectos de política rigurosos, estimar CATE mediante *Causal Forests* (`grf`) ponderados y agrupados por `NSEGM`. | `grf` (si inferencia causal) | **Alto** (cambiará los resultados numéricos de `R/07`–`R/08` y las conclusiones prescriptivas del manuscrito, lo cual es científicamente necesario). |
| **P3** | **CRÍTICA** | Corrección necesaria | XGBoost trata 20 categóricas nominales (`CCDD`, `P1106`, `P208`, `REGION`, etc.) como continuas ordinales. | `R/03`, `R/04` (L566–617), `R/06a` (L557) | `xgb.DMatrix(data = X_train_lgb)` sobre matriz `double` sin `enable_categorical=TRUE` ni `feature_types="c"`. | Comparación LightGBM vs XGBoost es metodológicamente inválida; TreeSHAP de XGBoost distorsionado en variables nominales. | Pasar `data.frame` con factores y `xgb.DMatrix(..., enable_categorical = TRUE)` (o `feature_types = ifelse(cols %in% cats, "c", "q")`, soportado en `xgboost 3.2.1.1`) en `R/04`, `R/05` y `R/06a`. | `xgboost` (>= 2.0, ya en `3.2.1.1`) | **Medio** (re-entrena XGBoost y actualiza métricas/SHAP de XGBoost). |
| **P4** | **CRÍTICA** | Corrección necesaria | Bootstrap remuestrea por `LLAVE_UA` en vez de PSU `NSEGM` y `ESTRATO` fue omitido en `R/01`. | `R/01` (L59–113), `R/02`, `R/05` (L487–504) | `forensic_audit.R` sec. 1, 8, 11: `ESTRATO` existe en ambos CSV crudos pero es 100% NULL en Parquet; SE por `NSEGM` es `1.15×` mayor que por `LLAVE_UA`. | IC 95% subestimados ~15%; posibles falsos positivos en comparaciones estrechas (p. ej. LGB vs XGB MCC `p=0.029`). | Ingestar `ESTRATO` en `R/01` como metadato (fuera de X); modificar `R/05` para remuestrear `NSEGM` dentro de `ESTRATO` (2025) y verificar SE contra `survey::svydesign()`. | `survey` | **Medio** (ensanchará los IC 95% y puede cambiar significancia de diferencias marginales). |
| **P5** | **ALTA** | Corrección necesaria | Bug `CCDD = NA` (100% Empresas 2024–2025) reasignado a Ayacucho (`"5"`) en `ElasticNet`. | `R/03` (L328–334), `R/04` (L192–202) | `forensic_audit.R` sec. 2, 6, 10: `CCDD=NA` ausente en Train; moda Train = `5` (Ayacucho); `ElasticNet_Completo` en Empresas tiene $\alpha_c = -0.7446, \beta_c = 0.6194$. | Descalibración severa y predicciones espurias para Empresas Agropecuarias en ElasticNet. | Reservar nivel explícito `"Desconocido"` o incluir indicador `CCDD_isNA` / usar `recipes::step_unknown()` + `step_novel()` y evaluar modelos separados o interacción `CODIGO × CCDD_isNA`. | `recipes` (o helper propio) | **Medio** (mejora ElasticNet en Empresas; requiere re-entrenar ElasticNet). |
| **P6** | **ALTA** | Corrección necesaria | Exclusión injustificada de `P212` (0% NA) y `P213` (100% determinista en secano). | `R/00`, `R/02` (L163–190) | `auditoria_filtros_y_formulas_02.csv` L16–22: `p212_nulo_o_invalido_pct = 0%`, `p213_salto_estructural_secano = 100%`. | Pérdida de predictor agronómico clave (riego vs secano), especialmente en el modelo `Ex-Ante`. | Reincorporar `P212` y `P213` (con `0 = No aplica (Secano)` cuando `P212 = 1`, idéntico a `P214`) o realizar experimento de ablación formal que justifique su inclusión/exclusión con evidencia empírica. | Ninguno adicional | **Alto** (cambia el esquema de 27v a 29v y requiere re-entrenar modelos si se incorporan). |
| **P7** | **ALTA** | Corrección necesaria | Falta de tuning en LGB/XGB, sesgo optimista en Rolling CV y doble entrenamiento de `Fold_2024`. | `R/04` (L394–636) | `R/04` L426–442, L540–553 (hiperparámetros fijos); L395 (`optimizar_umbral_mcc` sobre el mismo fold); `Fold_2024` entrenado 2 veces. | Sub-optimización potencial de `Ex-Ante` y métricas Rolling levemente optimistas. | Definir búsqueda acotada (p. ej. grilla o aleatoria 10–15 configs) en folds anteriores, congelar `tau*` del fold previo al evaluar el siguiente (o reportar solo métricas threshold-free en Rolling) y reutilizar el modelo de `Fold_2024` sin entrenarlo dos veces. | `dials` / `tune` (opcional) o grilla controlada en R | **Medio** (aumenta tiempo de `04` si se añade tuning, compensado al no duplicar `Fold_2024`). |
| **P8** | **ALTA** | Corrección necesaria | Sin Git, sin `tests/`, 1.13 GB de artefactos obsoletos mezclados y `out_09` fuera de `_targets`. | Todo el workspace, `_targets.R`, `results/07_evaluacion/`, `data/processed/`, `models/`, `docs/` | `git status` falla; `Test-Path tests` = `False`; 25+ archivos del 16–19 nov contradicen los del 22–23 nov. | Pérdida de trazabilidad, riesgo de citar tablas viejas y cero red de seguridad ante regresiones. | Inicializar Git (`git init`), archivar/eliminar artefactos obsoletos, crear `tests/testthat/` con tests unitarios de métricas/preprocesamiento/utilidades, y re-ejecutar `tar_make()` incluyendo `out_09_reporte`. | `testthat` | **Bajo** (tras respaldar archivos legacy antes de borrar). |
| **P9** | **ALTA** | Corrección necesaria | Pruebas EDA sin diseño muestral sobre 2015–2025 (incl. Test 2025) + conflictos en `FACTOR_PRODUCTOR` (3,290 UAs) y outliers extremos (`3e7 kg/ha`). | `R/02`, `R/02b` | `forensic_audit.R` sec. 7 (`conf_factor=3290`, `conf_codigo=13`); `eda_tabla1_numericas.csv` (`p=0` en todas, media autoconsumo > venta). | Pruebas EDA inválidas bajo diseño complejo; sesgo en pesos de 3,290 UAs. | Auditar origen de conflictos `FACTOR_PRODUCTOR`/`CODIGO` en crudo (p. ej. si el factor difiere por capítulo, tomar el del capítulo 200AB / carátula en vez de `MIN`); restringir EDA pre-modelado a `Train (2015–2023)` usando `survey::svychisq()` y tamaños de efecto ponderados; documentar sensibilidad a outliers `> P99.9`. | `survey` | **Medio** (ajusta tablas EDA y potencialmente pesos de 3,290 UAs). |
| **P10** | **MEDIA** | Mejora de arquitectura | Código duplicado (métricas ×3, GLM ×2, loggers ×4, PNG/leyenda ×2) y código muerto en `R/00`. | `R/00`, `R/03`, `R/04`, `R/05`, `R/06a`, `R/06b`, `R/07`, `R/08` | `static_metrics.R` sec. 4–6 (`calcular_metricas_binarias` = 0 usos; 8/15 llaves `RUTAS_PROYECTO` = 0 usos). | Mantenimiento costoso y riesgo de divergencia en métricas. | Extraer `utils_io.R`, `utils_metrics.R`, `utils_preprocess.R`; eliminar código muerto; limpiar `RUTAS_PROYECTO` y externalizar etiquetas/esquemas a `config/`. | `patchwork`, `shapviz` | **Bajo** (refactorización verificable mediante tests de regresión `< 1e-12`). |
| **P11** | **MEDIA** | Mejora de rigor y UX | Cifras/rankings hardcodeados en `R/06b` y `R/08` + bug latente en `tramo_corto()` + Linear SHAP centrado en Test (`R/06a`). | `R/06a` (L678), `R/06b` (L424–432, 575, 608), `R/08` (L221, 316, 349–354, 420) | Lectura directa de las líneas citadas. | Figuras muestran cifras falsas si cambian datos; posible reclasificación de `NA` como Comercial; referencia de Linear SHAP inconsistente con TreeSHAP. | Leer dinámicamente `n` y rangos en subtítulos; manejar explícitamente `"5. Sin registro (NA)"` en `tramo_corto()`; centrar `x_bar_w` de Linear SHAP sobre `Train (2015–2023)`. | `patchwork`, `shapviz` | **Bajo**. |
| **P12** | **MEDIA** | Mejora de rendimiento | `out_04` (24.8 min), `out_05` (15.6 min) y `out_06a` (28.6 min) monolíticos y con trabajo redundante. | `_targets.R`, `R/02`, `R/03`, `R/05`, `R/06a`, `R/07` | `_targets/meta/meta` y `progreso_06a.log`. | Iteraciones lentas (> 73 min). | Dividir `out_04` y `out_06a` en targets por familia/escenario; guardar `cat_rules` aparte; consolidar 58 queries de `02` en 2; optimizar `evaluar_bloque_bootstrap()` pre-particionando positivos/negativos y usando `matrixStats::colCumsums()`. | `matrixStats` (o `data.table` ya instalado) | **Bajo** (equivalencia exacta verificable `< 1e-12`). |
| **P13** | **BAJA** | Mejora de documentación | `README.md`, `docs/documentacion_tecnica_pipeline.txt` y nombres de `04`/`05` desactualizados; `referencias_ena.bib` triplicado. | `README.md`, `docs/`, `R/04`, `R/05`, `referencias_ena.bib` | Lectura directa y comparación de tamaños (15,902 B vs 15,849 B). | Confusión para usuarios y revisores externos. | Actualizar `README.md` y `docs/` al pipeline real, renombrar `04` y `05`, mantener un único `referencias_ena.bib`. | Ninguno | **Nulo**. |
| **P14** | **BAJA** | Mejora de portabilidad/estilo | `library()`/`Sys.setenv()` top-level en `R/`, rama muerta `arrow`, rutas Windows en `R/09`, falta de escape SQL en `R/01` L207, corrección por multiplicidad en `R/05`. | `R/01`, `R/03`, `R/05`, `R/06a`–`09` | `static_metrics.R` sec. 1–2 y lectura de código. | Efectos secundarios globales y menor portabilidad a Linux/macOS. | Usar `package::fn()` dentro de funciones (quitar `library()`/`Sys.setenv()` top-level), eliminar rama `arrow`, usar `quarto::quarto_render()`, escapar `ruta_14_24` y añadir `p.adjust(..., method = "BH")` en `R/05`. | `quarto` (opcional) | **Nulo / Bajo**. |

---

## 27. Limitaciones de la auditoría

En estricto cumplimiento de las reglas de transparencia (clasificación explícita de todo aspecto `NO VERIFICADO`):

1. **Re-ejecución completa *end-to-end* del pipeline (`NO VERIFICADO`):** No se ejecutó `targets::tar_make()` (duración real >73 minutos) ni se corrió `renv::restore()` porque hacerlo modificaría artefactos del proyecto (prohibido por la Regla 2) y porque `renv.lock` carece de `glmnet` y `xgboost`. Los tiempos de ejecución y logs reportados corresponden a los metadatos persistidos en `_targets/meta/meta` y `results/**/progreso_*.log`.
2. **Inspección de contenido fila a fila de los CSV crudos de 12.6 GB (`NO VERIFICADO`):** Conforme a la regla de no cargar conjuntos de datos completos en memoria, sobre `ENA_2014_2024.csv` (12.60 GB) y `ENA_2025_consolidado.csv` (77.8 MB gz) solo se leyeron encabezados (confirmando la existencia de `ESTRATO`). Las verificaciones de contenido de microdatos se realizaron sobre `ENA_2015_2025.duckdb` (175.9 MB) y `dataset_modelo_2015_2025.parquet` (15.4 MB).
3. **Verificación externa de la serie `IPC_PERU_2015_2025` contra publicaciones oficiales INEI/BCRP (`NO VERIFICADO`):** Se verificó la consistencia aritmética entre SQL y `deflactar_soles()` (`< 1e-6`), pero no se contrastó externamente cada índice anual (en particular el preliminar `"2025" = 119.46`) contra series oficiales descargadas de BCRP/INEI.
4. **Contenido interno de archivos binarios `.docx` y `.pdf` y manuscrito `.tex` (`NO VERIFICADO`):** Se comprobaron sus fechas de modificación, pesos y coexistencia con artefactos más recientes (demostrando que los `.docx` del 16 nov preceden en 7 días a los modelos finales del 23 nov), pero no se auditó el texto interno de `Informe_Final_IEEE_ENA_2015_2025.docx`, `Informe_Ejecutivo_Decisiones_ENA_2025.docx`, `articulo_ena_ieee.tex` ni `matriz_citas_anotada.md`.
5. **Impacto numérico exacto de corregir XGBoost (`enable_categorical = TRUE`), reincorporar `P212`/`P213` y corregir `CCDD = NA` en ElasticNet (`NO VERIFICADO`):** Por regla de no modificar ni re-entrenar modelos, se identificaron y probaron los defectos en código y datos, pero la magnitud exacta de la mejora en AUC/Brier/SHAP tras corregirlos requiere re-ejecución experimental en la fase de refactorización.
6. **Causa raíz de los 3,290 conflictos intra-UA de `FACTOR_PRODUCTOR` en crudo INEI (`NO VERIFICADO`):** Se verificó que existen 3,290 UAs con >1 valor distinto de `FACTOR_PRODUCTOR` dentro de `ENA_2015_2025.duckdb`, pero no se desagregó por capítulo/año del cuestionario crudo para determinar si responden a distintos factores por módulo (carátula vs productor vs cultivo) o a errores de consolidación previa de los CSV crudos.

---

## 28. Conclusiones finales

El proyecto analizado **no es un trabajo improvisado**: cuenta con cimientos técnicos valiosos —especialmente su ingeniería de ingesta fuera de memoria con DuckDB sobre 12.6 GB de datos ENA, su partición temporal *Out-of-Time* sin fuga para `Test 2025`, la verificación de recarga serializada `< 1e-12`, la verificación de aditividad TreeSHAP `< 1e-4` y el intento genuino de adoptar `targets`, `renv` y Quarto.

No obstante, la evaluación independiente demuestra con evidencias verificables que **las auditorías previas fueron excesivamente benignas** y dejaron sin detectar problemas que hoy impiden considerar el proyecto científicamente blindado o técnicamente listo para publicación/producción:

1. **En reproducibilidad e ingeniería de software:** El entorno está roto (`renv.lock` carece de `glmnet` y `xgboost`), no hay repositorio Git, no hay pruebas automatizadas (`testthat`), conviven `1.13 GB` de artefactos obsoletos de corridas anteriores con resultados actuales, existe un subproyecto duplicado parcialmente roto (`informe_reproducible_ena/pipeline_r/`) y el código concentra ~680–800 líneas de lógica duplicada o muerta dentro de funciones monolíticas de hasta 729 líneas.
2. **En estadística y Machine Learning:** Cuatro defectos sustantivos afectan directamente la validez de los hallazgos publicados: (i) la simulación “contrafactual” en `R/07` sobre `LightGBM_Completo` sufre sesgo de mediación post-tratamiento (con inversión verificada de signos en `P701`, `P801` y `P104_SUP_ha`) y causalidad inversa en `P707_1`; (ii) `XGBoost` trata 20 variables categóricas nominales como continuas ordinales; (iii) el bootstrap en `R/05` remuestrea UAs en lugar de PSUs (`NSEGM`) y carece de `ESTRATO`, subestimando los errores estándar en ~15%; y (iv) `ElasticNet` asigna silenciosamente el 100% de las Empresas Agropecuarias de 2024–2025 (`CCDD = NA`) a Ayacucho, mientras `P212` (0% NA) y `P213` fueron excluidas sin justificación empírica coherente.

**Ruta recomendada:** No es necesario descartar el proyecto ni reescribirlo desde cero. Ejecutando de forma disciplinada las correcciones críticas y altas del Plan de Mejora (P1–P9) y consolidando la arquitectura modular propuesta (P10–P12), el proyecto pasará de un prototipo académico vulnerable a críticas severas de revisión por pares a un **pipeline científico en R verdaderamente reproducible, metodológicamente sólido, limpio y de nivel profesional**.
