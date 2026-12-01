# SEGUNDA AUDITORÍA INTEGRAL Y COMPLEMENTARIA DEL PROYECTO ENA PERÚ 2015–2025

---

| Campo | Detalle verificado |
|---|---|
| **Documento** | `auditorias/INFORME_SEGUNDA_AUDITORIA_INTEGRAL.md` |
| **Documento base de partida** | `auditorias/INFORME_AUDITORIA_INTEGRAL.md` (Primera Auditoría Integral, 2026-11-26) |
| **Proyecto auditado** | *Modelado Predictivo Tabular, Explicabilidad TreeSHAP y Simulación Contrafactual de la Orientación Comercial Agrícola en el Perú 2015–2025* (`c:/Users/pc/Downloads/data_science/Data_Science_`) |
| **Régimen de ejecución** | **SOLO LECTURA ESTRICTA** — Cero ejecuciones de pipelines, R, Python, SQL o `renv`; cero modificaciones, creaciones o eliminaciones sobre archivos del proyecto (único archivo nuevo autorizado: este informe) |
| **Fecha de emisión** | 2026-11-26 |

---

## 1. Resumen ejecutivo

Esta segunda auditoría técnica, estadística, metodológica y documental retoma como punto de partida `INFORME_AUDITORIA_INTEGRAL.md`, re-verifica independientemente sus hallazgos, completa todas las comprobaciones factibles en régimen estrictamente de **solo lectura** sobre los seis puntos pendientes de la Sección 27 del informe previo, e inspecciona de forma integral los documentos finales, los encabezados y diccionarios de los microdatos crudos, la serie del IPC, las tablas de resultados y los PDFs compilados.

### Veredicto global

La segunda auditoría **confirma la totalidad de los hallazgos críticos y altos de la primera auditoría** y **descubre 11 nuevos hallazgos confirmados** (1 **CRÍTICO**, 6 **ALTOS**, 3 **MEDIOS** y 1 **BAJO**, más 1 **OBSERVACIÓN** positiva de descarte de citas rotas en los documentos vigentes) que no habían sido identificados previamente. En particular, la inspección directa de los documentos finales, de las series oficiales BCRP/INEI y de los microdatos/resultados auditados demuestra cuatro hechos decisivos:

1. **Defectos graves y contradicciones directas entre documentos finales:**
   - `articulo_ena_ieee.tex` (L253–254) y `matriz_citas_anotada.md` (L218, L240) **describen falsamente `fig1_comparacion_6modelos_test2025.png` como «curvas ROC, PR y calibración por deciles»**, cuando la imagen real (confirmada visualmente en `reporte_ena_2015_2025.pdf` p. 5, `informe_reproducible_ena.pdf` p. 6 y en `R/06b_generar_graficos.R` L124–183) es un gráfico de barras horizontales de **importancia relativa SHAP (Top-12)**; el proyecto nunca genera curvas ROC, PR ni de calibración. Asimismo, `articulo_ena_ieee.tex` (L331–332) afirma que `fig3_curvas_dependencia_no_lineal_top6.png` grafica `P1001A_TOTAL` y `NUM_PARCELAS` (ninguna aparece en la figura) y omite completamente `fig5_heterogeneidad_shap_region_y_codigo.png`.
   - `Informe_Final_IEEE_ENA_2015_2025.docx` (1 autor, 16 nov) e `Informe_Ejecutivo_Decisiones_ENA_2025.docx` (16 nov) pertenecen a un **pipeline anterior incompatible (29 variables con `P212`/`P213`, Youden `0.43`, AUC `0.9047`, Escenario 3 = `64.11%` con riego por goteo)** que contradice a los tres manuscritos actuales (3 autores, 27 variables sin `P212`/`P213`, MCC `0.445`, AUC `0.8980`, Escenario 3 = `57.92%`). Peor aún, `Informe_Final_IEEE_ENA_2015_2025.docx` incluye **tres referencias bibliográficas ajenas al dominio agrario** (resistencia antibiótica en suelos `[7]`, seguridad geriátrica `[9]` y cáncer colorrectal `[10]`) citadas como estudios sobre encuestas poblacionales masivas.
2. **Inexactitud verificada en `IPC_PERU_2015_2025` contra fuentes oficiales BCRP/INEI:**
   - Frente a la serie oficial de variación promedio anual del IPC de Lima Metropolitana (BCRP `PM05217PA` / INEI), `IPC_PERU_2015_2025` (`R/00_config_y_utils.R` L129–141) coincide con 2015–2019 y 2021–2024, pero introduce un **salto erróneo en 2020→2021 de `+4.99%`** (`100.00 / 95.25`) frente al **`4.0%` oficial** (+1.0 p.p., desplazando sistemáticamente todos los gastos reales 2015–2020 respecto a 2021–2025) y un **valor 2024→2025 de `+1.80%`** (`119.46 / 117.35`) frente al **`1.5%` oficial de Lima (`1.30%` Nacional)**, correspondiente a una estimación/proyección preliminar no documentada.
3. **Quiebre estructural (covariate shift) severo en 2023–2025 y anomalías en microdatos:**
   - `auditoria_anual_2015_2025.csv` revela que entre 2022 y 2023 —exactamente al cambiar el marco muestral INEI (`CONGLOMERADO`/`NSELUA` → `NSEGM`/`ID_PROD`)— la mediana de `P104_SUP_ha` **se duplica en un año (+103%, de `2.15` a `4.373 ha`)**, `P217_SUP_ha` **se duplica (+100%, de `0.10` a `0.20 ha`)** y `PRODUCCION_KG` salta **+66% (`405` a `672 kg`)**. Los manuscritos minimizan erróneamente este quiebre como *«incrementos graduales absorbidos por la deflación IPC»*.
   - `R/02_construir_variables_y_consolidar.R` (L222–224) descarta el decimal válido `P219_CANT_2 = 999` (`>= 999.0`), anula `P219_EQUIV_KG > 1000` tras aceptarlo en el filtro de universo (`< 9999999.0`), carece de tope físico en `PRODUCCION_KG` (admitiendo registros de **`2,673,218,427 kg` = 2.67 millones de toneladas métricas en un solo registro**), y sobreescribe `c.FACTOR_PRODUCTOR` con `MIN(FACTOR_PRODUCTOR)` sobre los 21 capítulos apilados sin filtrar `RESFIN = 1` ni `MODULO_ORIGEN`.
   - `data/raw/ENA_2025_consolidado.csv` tiene cabecera binaria GZIP (`0x1F 0x8B`, nombre interno `ENA_2025_consolidado.csv.gz.tmp`) con extensión `.csv` y **sí contiene `ESTRATO` poblado** (`010134003` en filas 1–2), confirmando que `R/01` desechó innecesariamente la estratificación oficial disponible en 2023–2025.
4. **Colapso severo de subgrupos y límites claros de verificación sin ejecución:**
   - En `metricas_subgrupos_test2025.csv`, `ElasticNet_Completo` rinde **peor** que `ElasticNet_Ex_Ante` en Selva (`0.7165` vs `0.7688`), Ucayali (`0.3458` con pendiente de calibración negativa `-0.3379` vs `0.6547`), Loreto, San Martín, Amazonas, Puno y Empresa Agropecuaria (`0.8495` vs `0.8601`), mientras `LightGBM_Ex_Ante` colapsa en Loreto (`MCC = -0.0044`).
   - En estricto cumplimiento de la regla de solo lectura, toda verificación que requiera ejecutar `tar_make()`, `renv::restore()`, re-entrenar modelos o consultar los 6.29 millones de registros crudos se declara expresamente como **`NO VERIFICADA — REQUIERE EJECUCIÓN`** (Secciones 7 y 10).

### Conteo consolidado de hallazgos (Auditoría 1 + Auditoría 2)

| Gravedad | Heredados de Auditoría 1 (re-verificados) | Nuevos en Auditoría 2 | Total consolidado |
|---|---:|---:|---:|
| **CRÍTICO** | 4 (`C1`–`C4`) | 1 (`H2-01`) | **5** |
| **ALTO** | 7 (`A1`–`A7`) | 6 (`H2-02`–`H2-07`) | **13** |
| **MEDIO** | 7 (`M1`–`M7`) | 3 (`H2-08`–`H2-10`) | **10** |
| **BAJO** | 5 (`B1`–`B5`) | 1 (`H2-11`) | **6** |
| **OBSERVACIÓN** | 0 | 1 (`H2-12`) | **1** |
| **Total** | **23** | **12** | **35** |

---

## 2. Alcance y metodología de inspección

### 2.1 Artefactos efectivamente inspeccionados en esta segunda auditoría

A diferencia de la primera auditoría —que dejó sin leer los documentos `.docx`, `.tex`, `.md`, `.pdf`, las fuentes externas del IPC y los diccionarios/encabezados detallados de los CSV crudos—, en esta segunda auditoría se inspeccionó directamente mediante lectura íntegra o selectiva verificable:

1. **Documentos finales completos (100% del contenido leído):**
   - `articulo_ena_ieee.tex` (593 líneas, 73,957 bytes — lectura completa).
   - `matriz_citas_anotada.md` (433 líneas, 85,782 bytes — lectura completa).
   - `referencias_ena.bib` (464 líneas, 44 entradas — lectura completa y comparación byte a byte contra `reports/referencias_ena.bib` e `informe_reproducible_ena/referencias_ena.bib`, más cruce exhaustivo de todas las claves `\cite{}` y `@clave`).
   - `results/08_resultados/Informe_Final_IEEE_ENA_2015_2025.docx` (extracción de solo lectura de `word/document.xml` vía `System.IO.Compression.ZipFile::OpenRead`, contenido íntegro).
   - `results/08_resultados/Informe_Ejecutivo_Decisiones_ENA_2025.docx` (extracción íntegra de solo lectura de `word/document.xml`).
   - `reports/reporte_ena_2015_2025.qmd` (650 líneas), `reports/typst-template.typ` (204 líneas) y `reports/reporte_ena_2015_2025.pdf` (11 páginas inspeccionadas visualmente y por texto completo).
   - `informe_reproducible_ena/informe_reproducible_ena.qmd` (376 líneas) e `informe_reproducible_ena/informe_reproducible_ena.pdf` (14 páginas inspeccionadas visualmente y por texto completo).
   - `results/08_resultados/interpretaciones_resultados_ena_2015_2025.txt` (141 líneas) y `results/08_resultados/metadatos_entrenamiento_sessionInfo.txt` (46 líneas).
2. **Tablas de resultados y logs (100% de las filas leídas):**
   - `results/06_evaluacion_test/metricas_subgrupos_test2025.csv` (349 líneas completas, incluidos todos los departamentos, regiones y condición jurídica).
   - `results/06_evaluacion_test/matrices_confusion_test2025_6modelos.csv` (13 líneas) y `results/05_modelamiento/matrices_confusion_valid2024_6modelos.csv` (13 líneas).
   - `results/07_shap_y_graficos/shap_dependencia_y_umbrales_test2025.csv` (218 líneas completas) y `progreso_06b.log` (13 líneas).
   - `results/08_resultados/progreso_08.log` (9 líneas).
   - `results/04_exploracion/auditoria_anual_2015_2025.csv`, `auditoria_nulos_2015_2025.csv`, `auditoria_rechazos_csv.csv`, `eda_evolucion_temporal_2015_2025.csv`, `eda_tabla1_categoricas.csv`.
3. **Microdatos crudos y diccionarios (inspección selectiva de solo lectura, sin procesamiento masivo):**
   - `data/raw/ENA_2014_2024.csv` (12,011.94 MB): lectura de metadatos, línea de encabezado completa (1,679 columnas) y filas de muestra 1–3 para 18 columnas clave mediante `StreamReader`. **Alcance exacto:** únicamente encabezado + primeras 3 filas; **no** se escanearon los 3,843,598 registros.
   - `data/raw/ENA_2025_consolidado.csv` (74.15 MB): inspección de bytes mágicos (`0x1F 0x8B`), descompresión en memoria únicamente de las primeras 3 líneas vía `GZipStream` + `StreamReader`, verificación completa de encabezado (1,333 columnas) y filas 1–2 para columnas clave. **Alcance exacto:** únicamente encabezado + primeras 2 filas; **no** se escanearon los 2,445,214 registros.
   - Diccionarios completos o por búsqueda dirigida: `data/raw/diccionario_variables_elegidas_clasificacion.csv` (33 líneas completas), `docs/diccionario_homologado_2015_2025.csv` (54 líneas completas), `docs/diccionario_variables_modelo_limpio.csv` (30 líneas completas), `data/raw/diccionario_variables_unificadas_2014_2025.csv` (búsqueda dirigida de `FACTOR`, `ESTRATO`, `P212`, `P213`, `P219`, `CODIGO`, `P301A_3`, `P801`, `P1106`), `data/raw/resultado_variables_2014-2024.csv` (estadísticas precalculadas de faltantes/tipos para dichas variables) y `data/raw/diccionarios_y_cuestionarios_2025_unificado.txt` (búsqueda dirigida sobre los 21 capítulos de 2025).
4. **Código fuente y configuración (re-verificación estática):**
   - `_targets.R` (169 líneas), `R/00_config_y_utils.R`, `R/01_unificar_y_auditar_fuentes.R`, `R/02_construir_variables_y_consolidar.R`, `R/03`–`R/09`, `renv.lock`, `.Renviron`, `_targets/meta/meta`, y `auditorias/INFORME_AUDITORIA_INTEGRAL.md`.
5. **Contrastación externa documental (solo lectura web):**
   - Consultas públicas a fuentes oficiales del **BCRP** (series `PM05217PA` de variación promedio anual del IPC de Lima Metropolitana y variación a diciembre) y del **INEI** (IPC Lima Metropolitana y Nacional 2015–2025).

### 2.2 Metodología de clasificación

Cada hallazgo se evalúa de manera independiente distinguiendo explícitamente:
- **Defecto confirmado en código/datos/documentos** (`CONFIRMADO`, `PARCIALMENTE VERIFICADO`, `NO VERIFICADO`, `DESCARTADO`) frente a **magnitud cuantitativa de su impacto**, que en varios casos permanece `NO VERIFICADA — REQUIERE EJECUCIÓN`.
- **Niveles de gravedad:** `CRÍTICO`, `ALTO`, `MEDIO`, `BAJO` y `OBSERVACIÓN`.
- Todos los hallazgos nuevos y re-evaluados documentan los **11 campos de evidencia obligatoria**.

---

## 3. Restricciones de la auditoría

Esta segunda auditoría se ejecutó bajo una **restricción absoluta de solo lectura**:

- **No se ejecutó** `targets::tar_make()`, `renv::restore()` ni ningún script R, Python o consulta SQL/DuckDB sobre el proyecto.
- **No se re-entrenaron modelos**, no se recalcularon métricas, predicciones, SHAP, intervalos bootstrap ni simulaciones contrafactuales.
- **No se modificó, renombró, movió, sobrescribió ni eliminó** ningún archivo original, dato, modelo, caché `_targets/`, reporte ni `INFORME_AUDITORIA_INTEGRAL.md`.
- **Única escritura realizada en el workspace:** la creación de este archivo `auditorias/INFORME_SEGUNDA_AUDITORIA_INTEGRAL.md`.
- Toda comprobación que exige cómputo sobre microdatos completos o re-entrenamiento fue marcada explícitamente como **`NO VERIFICADA — REQUIERE EJECUCIÓN`**, detallando exactamente el procedimiento requerido para cerrarla en una fase posterior autorizada.

---

## 4. Revisión de los seis puntos pendientes de la primera auditoría

A continuación se aborda individualmente cada uno de los seis puntos registrados en la Sección 27 (*«Limitaciones de la auditoría»*) de `INFORME_AUDITORIA_INTEGRAL.md`.

### 4.1. Punto pendiente 3.1: Reproducibilidad del pipeline (inspección estática)

- **Estado global:** **PARCIALMENTE VERIFICADO** (defectos estructurales **CONFIRMADOS** estáticamente; ejecución completa *end-to-end* **NO VERIFICADA — REQUIERE EJECUCIÓN**).

#### Hallazgos de inspección estática de `_targets.R`, `R/00`–`R/09`, `renv.lock` y artefactos

| Aspecto inspeccionado | Resultado de inspección estática | Evidencia concreta |
|---|---|---|
| **Grafo de dependencias (`_targets.R`)** | **Sin ciclos**, 13 targets declarativos (`raw_14_24` a `out_09_reporte`). Sin embargo, presenta **acoplamiento frágil por `grep()`** en L69–150 (`out_04`–`out_08`) y `deps_archivos` en `out_09_reporte` (L165) se pasa pero no se valida en `R/09`. | `_targets.R` L15–168; `R/09_renderizar_reporte_quarto.R` (usa `invisible(deps_archivos)`). |
| **Referencias a archivos inexistentes / rutas rotas** | **CONFIRMADO en subproyecto duplicado y en `R/00`:** (1) `informe_reproducible_ena/pipeline_r/_targets.R` L158 y L163 referencia `"reports/reporte_ena_2015_2025.qmd"` y llama a `ejecutar_09_renderizar_quarto()`, ambos **inexistentes** dentro de `informe_reproducible_ena/pipeline_r/`; (2) `R/00_config_y_utils.R` conserva 8 de 15 llaves de `RUTAS_PROYECTO` apuntando a nombres/carpetas obsoletas sin uso; (3) `R/09` L12–14 hardcodea rutas absolutas Windows (`C:/Program Files/...`). | `_targets.R` vs `informe_reproducible_ena/pipeline_r/_targets.R` (hash idéntico, pero `pipeline_r/R/` solo contiene 11 scripts `00`–`08`, sin `09`); `R/00` y `R/09`. |
| **Dependencias de paquetes faltantes (`renv.lock` y `tar_option_set`)** | **CONFIRMADO (CRÍTICO):** `renv.lock` (63 paquetes, R `4.6.1`) **omite `glmnet` (5.2) y `xgboost` (3.2.1.1)**, aunque `_targets.R` L8 los declara obligatorios en `tar_option_set(packages = ...)`. Adicionalmente, `tar_option_set` omite `scales`, `data.table`, `knitr` y `rmarkdown`; `R/03` L47 referencia condicionalmente `arrow` (ausente de `renv.lock`); y `.Renviron` + `reports/.Renviron` desactivan el sandbox y la verificación de sincronización (`RENV_CONFIG_SANDBOX_ENABLED=FALSE`, `RENV_CONFIG_SYNCHRONIZED_CHECK=FALSE`, `RENV_PATHS_ROOT=.tmp/renv`). | `renv.lock`, `.Renviron`, `reports/.Renviron`, `_targets.R` L8. |
| **Funciones o módulos desconectados** | **CONFIRMADO:** `calcular_metricas_binarias()` (82 líneas en `R/00`) y 3 vectores de configuración (`VARS_MULTICLASE`, `VARS_CONTEMPORANEAS`, `VARS_PROHIBIDAS_X`) tienen 0 usos. `auditoria_diccionarios_29vars.csv` (22 nov) es huérfano (ningún script en `R/` lo genera). | `R/00_config_y_utils.R`, `results/04_exploracion/`. |
| **Correspondencia artefactos ↔ etapas `_targets`** | **DESINCRONIZACIÓN CONFIRMADA:** `_targets/meta/meta` conserva targets obsoletos del 19 nov (`res_04a`, `res_04b`, `out_04c`, `res_05a`, `out_05b`, `out_06`) y muestra que `out_09_reporte` **no se actualizó vía `tar_make()`** tras la corrida del 23 nov (su último registro en `meta` es del 19 nov, solo `.html` de 3.85 MB, mientras `reports/reporte_ena_2015_2025.{pdf,html}` fueron compilados manualmente el 23 nov 16:48–16:50). Conviven ~1.13 GB de artefactos legacy (`split_temporal_preparado.rds` 868 MB, `dataset_modelo_2015_2025.csv` 187 MB, `results/07_evaluacion/`, `models/*.txt`, `.docx` del 16 nov). | `_targets/meta/{meta,progress}`, marcas de tiempo en `data/processed/`, `models/`, `results/`, `reports/`. |
| **Ejecución completa *end-to-end*** | **NO VERIFICADA — REQUIERE EJECUCIÓN.** Incluso tras corregir `renv.lock`, demostrar reproducibilidad real exige ejecutar `renv::restore()` y `targets::tar_make()` en un entorno limpio aislado y comparar hashes XOR/SHA-256 y métricas con tolerancia `< 1e-12`. | Prohibido ejecutar por restricción de solo lectura. |

---

### 4.2. Punto pendiente 3.2: Datos CSV originales (`ENA_2014_2024.csv` y `ENA_2025_consolidado.csv`)

- **Estado global:** **PARCIALMENTE VERIFICADO** (metadatos, formato binario, encabezados completos, filas de muestra, estadísticas precalculadas en diccionarios oficiales y reglas de transformación **CONFIRMADOS**; validación fila a fila sobre los 6,288,812 registros crudos **NO VERIFICADA — REQUIERE EJECUCIÓN**).

#### Alcance exacto de la inspección realizada

Se inspeccionaron **exclusivamente** metadatos de archivo, firma binaria (magic bytes), encabezados íntegros (`1,679` columnas en 2014–2024; `1,333` columnas en 2025), las primeras **2–3 filas** de cada archivo mediante `StreamReader`/`GZipStream` en memoria, los diccionarios de soporte (`diccionario_variables_elegidas_clasificacion.csv`, `diccionario_variables_unificadas_2014_2025.csv`, `resultado_variables_2014-2024.csv`, `diccionarios_y_cuestionarios_2025_unificado.txt`, `docs/diccionario_homologado_2015_2025.csv`) y las tablas de auditoría ya generadas (`auditoria_rechazos_csv.csv`, `auditoria_nulos_2015_2025.csv`, `auditoria_anual_2015_2025.csv`, `eda_tabla1_categoricas.csv`). **No se escanearon los 6,288,812 registros originales.**

#### Comprobaciones verificadas

1. **Formato real y volumen de los archivos crudos:**
   - `data/raw/ENA_2014_2024.csv`: `12,011.94 MB` (`12.60 GB`), CSV UTF-8 plano sin comprimir, delimitador `,`, **`1,679` columnas**, `3,843,598` filas (0 rechazos según `auditoria_rechazos_csv.csv`). Las filas 1–2 corresponden a `ANIO=2014`, `CCDD=01`, `CONGLOMERADO=05494`, `NSELUA=00009`, `UA=1`, `RESFIN=1`, `REGION=2`, `FACTOR=35.1927272727`, con `NSEGM`, `ID_PROD`, `FACTOR_PRODUCTOR`, `ESTRATO` y `CODIGO` vacíos.
   - `data/raw/ENA_2025_consolidado.csv`: `74.15 MB`, **archivo binario GZIP (`0x1F 0x8B`, nombre interno `ENA_2025_consolidado.csv.gz.tmp`) renombrado con extensión `.csv`**, delimitador `,` al descomprimir, **`1,333` columnas**, `2,445,214` filas (0 rechazos según `auditoria_rechazos_csv.csv`). Las filas 1–2 corresponden a `ANIO=2025`, `NSEGM=30001`, `ID_PROD=01/02`, `UA=01/02`, `CCDD=01`, `RESFIN=1`, `REGION=2`, **`ESTRATO=010134003`**, **`FACTOR_PRODUCTOR=646.7235` / `788.3199`**, `CODIGO=1`, y cuenta con la columna `[2]MODULO_ORIGEN` y `[92]FACTOR_SUPERFICIE`.
2. **Correspondencia crudo → procesado (aritmética verificada):**
   - `3,843,598 + 2,445,214 = 6,288,812` filas brutas totales. Al excluir 2014 (`196,962` filas) quedan `6,091,850` filas (2015–2025). La cascada de `R/02` (L286–291) excluye `9,682` (`RESFIN != 1`), `4,385,180` (`P204_TIPO` fuera de `{1,2,3}`) y `429,296` (`P219_EQUIV_KG` nulo/inválido), dejando exactamente **`1,267,692` cultivos cosechados** (`281,462` UAs anuales).
3. **Estructura de columnas críticas, tipos y omisiones detectadas:**
   - **`ESTRATO` existe en ambos archivos y está poblado en 2023–2025:** `[13]ESTRATO` en `ENA_2014_2024.csv` (`37.61%` no nulos = `1,445,438` filas en `resultado_variables_2014-2024.csv`, proporción prácticamente idéntica a `NSEGM` = `37.13%` de 2023–2024) y `[17]ESTRATO` en `ENA_2025_consolidado.csv` (`010134003` en filas 1–2). Sin embargo, `R/01` L59–113 **no lo incluyó en `especificacion`**, produciendo 100% `NULL` en `dataset_modelo_2015_2025.parquet`.
   - **Columna huérfana `[763]CONGLOME` en `ENA_2014_2024.csv`:** `resultado_variables_2014-2024.csv` reporta `CONGLOME` con `3,840,427` vacíos sobre `3,843,598`, es decir, **`3,171` registros no vacíos**. `R/01` L64 homologa únicamente `c("NSEGM", "CONGLOMERADO")`, ignorando `CONGLOME`; si esos 3,171 registros tienen `NSEGM` y `CONGLOMERADO` vacíos, el `INNER JOIN` en `R/02` L272 (`c.NSEGM = p.NSEGM`) los excluye silenciosamente. Verificar si pertenecen a 2014 o a 2015–2022 es **`NO VERIFICADA — REQUIERE EJECUCIÓN`**.
   - **Patrones estructurales de valores faltantes (`auditoria_nulos_2015_2025.csv`):**
     - `P901` (`122,234` NAs = `9.64%`), `P905` (`122,234` NAs = `9.64%`) y **`P1106` (`122,236` NAs = `9.64%`)** coinciden exactamente con el total de filas de **2021 (`122,234` en `auditoria_anual_2015_2025.csv` L7)** — indicando ausencia total del 100% en 2021. Sin embargo, `docs/diccionario_homologado_2015_2025.csv` L54 **omite documentar que `P1106` está ausente en 2021** (sí lo hace para `P901` y `P905`).
     - `P301A_3` (`30,028` NAs = `2.37%`) y `P801` (`30,028` NAs = `2.37%`) comparten el conteo idéntico de faltantes; `CCDD` (`8,669` NAs = `0.68%`) equivale exactamente a Empresas 2024 (`4,372`) + Empresas 2025 (`4,297`).
     - `P101` (`279,846` NAs = `22.08%`) acumula 2018 (`124,600`) + 2021 (`122,234`) + `33,012` registros adicionales (Empresas anuladas en `R/02` L259 y registros con `P101 > P1104_A`).
   - **Inconsistencia en filtro de edad (`R/02` L130 vs L388 y manuscritos):** `R/02` L130 filtra `P1104_A BETWEEN 15 AND 97` (anulando edades 14 y 98–105), pero L388 y los tres manuscritos actuales afirman haber verificado cero inconsistencias en `[14, 105]`.
   - **Errores de conversión y ausencia de tope físico en `PRODUCCION_KG` (`R/02` L222–224, L307–311):** `P219_CANT_2 >= 999.0` descarta la milésima válida `999`; `P219_EQUIV_KG > 1000.0` anula a `NULL` registros admitidos por el filtro de universo (`< 9999999.0`), contribuyendo a los `8,490` NAs de `PRODUCCION_KG`; y la falta de techo físico permite valores de hasta **`2,673,218,427.0 kg`** (2.67 millones de toneladas en un solo cultivo; `1.34 millones de t` en Test 2025).
   - **Duplicados exactos y consistencia fila a fila en CSV crudos:** **`NO VERIFICADA — REQUIERE EJECUCIÓN`** (se requiere escanear ambos CSV en streaming con DuckDB en modo solo lectura para cuantificar duplicados de clave `(ANIO, LLAVE_UA, P204_COD, MODULO_ORIGEN)`, distribuciones reales de `CONGLOME` y verificación de `P219_CANT_1 * P219_EQUIV_KG` en los percentiles extremos).

---

### 4.3. Punto pendiente 3.3: Verificación externa de `IPC_PERU_2015_2025`

- **Estado global:** **CONFIRMADO (CON DISCREPANCIAS REALES)** frente a la serie oficial anual del **BCRP** (`PM05217PA`: variación porcentual promedio anual del IPC de Lima Metropolitana) y del **INEI**.

#### Comparación tabla a tabla: `IPC_PERU_2015_2025` (`R/00` L129–141) vs. fuentes oficiales BCRP/INEI

En `R/00_config_y_utils.R` L125–141 el proyecto declara usar *«Índice de Precios al Consumidor promedio anual de Perú (base 2021 = 100.00), fuente INEI / BCRP»* y aplica en `deflactar_soles()` (L143–153) y en `R/02` L248:
$$\text{GastoReal}_{i,t} = \text{GastoNominal}_{i,t} \times \frac{100.00}{\text{IPC}_t}.$$

El procedimiento aritmético de deflactación es algebraicamente correcto y consistente entre R y SQL (`< 1e-6`, verificado en Auditoría 1). Sin embargo, al calcular la **variación porcentual anual implícita** $\left(\frac{\text{IPC}_t}{\text{IPC}_{t-1}} - 1\right)\times 100$ y contrastarla contra la serie oficial del BCRP (`PM05217PA`, variación promedio anual IPC Lima Metropolitana) y las publicaciones oficiales del INEI se obtienen discrepancias concretas:

| Año | `IPC` en `R/00` | Var. anual implícita (`R/00`) | Var. promedio anual oficial BCRP/INEI (Lima Metrop.) | Var. Dic–Dic oficial BCRP/INEI (ref.) | Estado de verificación |
|---:|---:|---:|---:|---:|---|
| 2015 | `84.88` | — | `3.5%` | `4.40%` | Base encadenada (ver nota 2020→2021) |
| 2016 | `87.93` | `+3.59%` | `3.6%` | `3.23%` | Coincide con var. promedio anual |
| 2017 | `90.39` | `+2.80%` | `2.8%` | `1.36%` | Coincide con var. promedio anual |
| 2018 | `91.58` | `+1.32%` | `1.3%` | `2.19%` | Coincide con var. promedio anual |
| 2019 | `93.54` | `+2.14%` | `2.1%` | `1.90%` | Coincide con var. promedio anual |
| 2020 | `95.25` | `+1.83%` | `1.8%` | `1.97%` | Coincide con var. promedio anual |
| **2021** | **`100.00`** | **`+4.99%`** | **`4.0%`** (Nacional ~`4.3%`) | **`6.43%`** | **DISCREPANCIA CONFIRMADA (+1.0 p.p.)** |
| 2022 | `107.87` | `+7.87%` | `7.9%` | `8.46%` | Coincide con var. promedio anual |
| 2023 | `114.63` | `+6.27%` | `6.3%` | `3.24%` | Coincide con var. promedio anual |
| 2024 | `117.35` | `+2.37%` | `2.4%` | `1.97%` | Coincide con var. promedio anual |
| **2025** | **`119.46`** | **`+1.80%`** | **`1.5%`** (Nacional `1.30%`) | **`1.51%`** | **DISCREPANCIA CONFIRMADA (+0.3 p.p. Lima / +0.5 p.p. Nac.)** |

#### Conclusiones sobre el IPC (3 hallazgos concretos)

1. **Error de empalme 2020→2021 (+1.0 p.p.):** Entre 2020 y 2021, `IPC_PERU_2015_2025` implica una inflación promedio anual de **`+4.99%`** (`100.00 / 95.25 - 1`), cifra que **no coincide** ni con la inflación promedio anual oficial de Lima Metropolitana (`4.0%`, BCRP `PM05217PA`) ni con la inflación a diciembre (`6.43%`). Como el empalme de 2015–2020 está anclado hacia atrás sobre `95.25`, este error desplaza sistemáticamente en **~1.0%** todos los gastos reales `P1001A_TOTAL` de **2015–2020** respecto a **2021–2025**. *(Posible origen: confusión en el cambio de año base oficial del INEI de Base 2009 = 100 a Base Diciembre 2021 = 100, ya que diciembre 2021 estaba por encima del promedio anual 2021.)*
2. **Tratamiento no documentado de 2025 (+0.3 a +0.5 p.p.):** El valor `"2025" = 119.46` implica `+1.80%` anual, superior al dato oficial publicado para 2025 (`1.5%` promedio anual / `1.51%` diciembre-diciembre en Lima Metropolitana; `1.30%` Nacional). El código y los manuscritos presentan la serie como «oficial INEI/BCRP» sin distinguir que 2025 corresponde a una estimación/proyección preliminar y sin registrar código de serie BCRP ni fecha de corte.
3. **Pertinencia conceptual del deflactor:** Para deflactar gastos monetarios agrícolas rurales (`P1001A_TOTAL`) en los 24 departamentos del Perú se utilizó el IPC de consumo urbano de Lima Metropolitana (o una mezcla de empalme) en lugar del **IPC Nacional** o un **Índice de Precios al Por Mayor / Insumos Agropecuarios (IPM)**, cuya dinámica post-2021 (choque global de fertilizantes 2022–2023) divergió sustancialmente del IPC urbano. El impacto numérico sobre los modelos y el umbral `S/ 1,092.30` es **`NO VERIFICADA — REQUIERE EJECUCIÓN`**.

---

### 4.4. Punto pendiente 3.4: Auditoría completa de los documentos finales

- **Estado global:** **CONFIRMADO** — Se leyó el 100% del contenido de los cinco conjuntos documentales finales exigidos y se detectaron **contradicciones severas**, errores factuales en pies de figura, citas fuera de dominio y desincronización entre versiones.

#### Matriz comparativa de los documentos finales inspeccionados

| Documento | Fecha / Extensión | Autores | Pipeline reflejado | Estado y principales hallazgos verificados |
|---|---|---|---|---|
| `Informe_Final_IEEE_ENA_2015_2025.docx` (`results/08_resultados/`) | 16 nov 2026 (texto íntegro extraído) | **1 autor** (Anderson Brian Flores Suaña) | **OBSOLETO (v1, 29 vars, 6 scripts `revision/scripts/`)** | Contradice en todo a los resultados actuales: LightGBM vs GLM binomial, `P212`/`P213` incluidos (riego por goteo `+0.2937` log-odds, `69.35%` venta), `P219_EQUIV_KG` en vez de `PRODUCCION_KG`, Youden `0.43`, AUC `0.9047`, Ex-Ante `0.8991` (27v), `B=300`, SHAP `n=30k`, Escenario 3 = `64.11%`. Incluso diverge de `results/07_evaluacion/` del 19 nov (`0.9047` vs `0.9046`; `best_iter 1155` vs `1405`). **Incluye 3 referencias fuera de dominio (`[7]` resistencia antibiótica en suelo, `[9]` seguridad geriátrica, `[10]` cáncer colorrectal)** presentadas como estudios de encuestas poblacionales masivas. |
| `Informe_Ejecutivo_Decisiones_ENA_2025.docx` (`results/08_resultados/`) | 16 nov 2026 (texto íntegro extraído) | Sin bloque de coautores | **OBSOLETO (v1, 29 vars)** | Propone paquete de política pública con **Riego por Goteo (`P213=2`)** (`+19.38 p.p.` en Zona Gris; Escenario 3 = `64.11%`; `+1.16 M` cultivos), variable que fue **eliminada** del pipeline actual del 23 nov. |
| `articulo_ena_ieee.tex` (raíz) | 593 líneas (73.9 KB) | **3 autores** (Flores, Capia, Lopez) | **Actual (v2, 27 vars, 6 modelos)** | **Defecto CRÍTICO en Fig. 1 (L253–254):** el pie afirma mostrar *«curvas ROC, PR y calibración por deciles»*, pero `fig1_comparacion_6modelos_test2025.png` son barras SHAP Top-12. **Defecto ALTO en Fig. 3 (L331–332):** afirma graficar `P1001A_TOTAL` y `NUM_PARCELAS`, ausentes de la imagen. Omite `fig5`. Usa rutas sin carpeta en `\includegraphics`. Declara «nueve módulos (`R/00` a `R/08`)» (son 12). Secciones IEEE atípicas (`\section{Metodologías}`, `\subsection{Datos}` dentro de `\section{Datos}`, `\subsection{Modelos Híbridos}` sin modelo híbrido + URL GitHub sin `.git` local). 44/44 citas válidas. |
| `matriz_citas_anotada.md` (raíz) | 433 líneas (85.8 KB) | N/A (anexo de trazabilidad) | **Actual (v2) con múltiples errores internos** | Repite el error de `fig1` (L218, L240: afirma que `R/06b` genera curvas ROC/PR y calibración). **Códigos INEI erróneos (L108):** llama a `P1102` «sexo» y a `P1103` «edad» (real: `P1102`=parentesco, `P1103`=sexo, `P1104_A`=edad). **Zona Gris errónea (L312, L314):** escribe `[0.20, 0.445)` cuando `R/00` L337 define `[0.15, 0.445)`. **Nombres de scripts inexistentes (L144, L164):** cita `R/01_ingesta_duckdb.R`, `R/02_limpieza_y_features.R` y `R/04_entrenar_modelos.R`. |
| `reports/reporte_ena_2015_2025.pdf` y `.qmd` | 23 nov 2026, 11 págs. (IEEE Typst 2 col.) | **3 autores** | **Actual (v2, 27 vars, 6 modelos)** | Es el documento más coherente con los CSV actuales (corrige pies de `fig1` y `fig3`, incluye las 8 figuras, 44/44 citas). Sin embargo: (1) **Tabla 3 (p. 4) afirma falsamente** que `renv.lock` congelado restaura `xgboost 3.2.1.1` y `glmnet 5.2` con `renv::restore()`; (2) dice «diez módulos (`R/00` a `R/09`)» (son 12); (3) minimiza el quiebre 2023–2025 como gradual/IPC; (4) hereda las conclusiones prescriptivas sesgadas de `R/07` y los IC subestimados de `R/05`; (5) presenta discrepancia no explicada entre Tabla 6/Fig. 6A (`+31.95 p.p.`/`+27.81 p.p.`) y Fig. 7B (`+31.4 p.p.`/`+19.1 p.p.`). |
| `informe_reproducible_ena/informe_reproducible_ena.pdf` y `.qmd` | 23 nov 2026, 14 págs. (Typst 1 col.) | **3 autores** | **Actual (v2, 27 vars, 6 modelos)** | Mismos problemas sustantivos que `reporte_ena_2015_2025.pdf`, más: (1) **colisión tipográfica visible en p. 3 Tabla 2** (`"Aso-0.1804"`); (2) **Sección 7 (p. 12) afirma falsamente** que `pipeline_r/_targets.R` y `pipeline_r/renv.lock` garantizan reproducibilidad de extremo a extremo (ambos están rotos); (3) afirma «nueve módulos (`R/00` a `R/08`)» en p. 3 (son 11 en `pipeline_r/R/` y 12 en el proyecto principal). |

#### Revisión de afirmaciones causales e interpretaciones estadísticas en los documentos finales

Aunque los documentos actuales incluyen advertencias formales (*«sensibilidad predictiva condicional y no efecto causal experimental»*), **en Resultados, Discusión y Recomendaciones cruzan repetidamente al lenguaje causal/prescriptivo**:
- Afirman que `P701`, `P704` y `P801` *«carecen de tracción propia»* y *«muestran efecto nulo o negativo»* (`reporte_ena_2015_2025.pdf` p. 7 y p. 10), recomendando *«condicionar capacitación y asociatividad a contratos previos»*, cuando el signo negativo en `LightGBM_Completo` es un **artefacto de ajuste por mediadores post-tratamiento** (comprobado porque en `LightGBM_Ex_Ante` los tres son positivos en `shap_dependencia_y_umbrales_test2025.csv` L213–218).
- Afirman que el Escenario 3 *«eleva la tasa comercial proyectada de 40.62% a 57.92%»* (`1,807,967` cultivos convertidos) usando `P707_1` (variable simultánea con causalidad inversa) y perturbaciones *ceteris paribus* fuera de distribución (`P214=1`, `P238=1`, `P240=1` con gasto agrícola `P1001A_TOTAL` congelado).

---

### 4.5. Punto pendiente 3.5: Problemas de los modelos y su impacto

Se separan rigurosamente los **defectos confirmados por inspección de código/resultados** de su **impacto cuantitativo (pendiente de ejecución)**, sin re-entrenar modelos ni inventar diferencias numéricas.

| Defecto modelado | Estado del defecto | Evidencia directa confirmada | Resultados / conclusiones potencialmente afectados | Estado del impacto cuantitativo |
|---|---|---|---|---|
| **1. Categóricas nominales como ordinales en XGBoost** | **CONFIRMADO** (`CRÍTICO`) | `R/04` L566–617 y `R/06a` L557 construyen `xgb.DMatrix(data = X_train_lgb)` sobre matriz numérica `1..K` sin `enable_categorical = TRUE` ni `feature_types = "c"`. | Comparación LightGBM vs XGBoost (especialmente la diferencia marginal en MCC `p = 0.029`), ranking TreeSHAP de XGBoost en nominales (`CCDD`, `P1106`, `P208`, `REGION`) y concordancia Spearman `rho = 0.9811`. | **NO VERIFICADA — REQUIERE EJECUCIÓN** (re-entrenar XGBoost con partición categórica nativa en `xgboost 3.2.1.1`). |
| **2. Exclusión de `P212` y `P213`** | **CONFIRMADO** (`ALTO`) | `auditoria_filtros_y_formulas_02.csv` prueba `0.00%` NA en `P212` y salto 100% determinista en `P213` cuando `P212 = 1`. Además, `Informe_Final_IEEE_ENA_2015_2025.docx` Tabla VI documenta que cuando se codificó `0 = No aplica (Secano)` en la versión v1, Riego por Goteo (`P213=2`) registró `+0.2937` log-odds y `69.35%` de venta. | Desempeño de los 6 modelos (en especial `Ex-Ante`, que pierde la señal pre-cosecha de infraestructura hídrica) y conclusiones prescriptivas sobre brechas tecnológicas. | **NO VERIFICADA — REQUIERE EJECUCIÓN** (experimento de ablación controlado 27v vs 29v sobre el mismo pipeline v2). |
| **3. `CCDD = NA` en Empresas 2024–2025 mapeado a Ayacucho (`"5"`) en ElasticNet** | **CONFIRMADO** (`ALTO`) | `R/03` L328–334 asigna todo nivel ausente en Train a `moda_tr = "5"` (Ayacucho). En `metricas_subgrupos_test2025.csv` L346–349, `ElasticNet_Completo` en Empresas sufre severa descalibración (`Calib_Intercepto = -0.7446`, `Calib_Pendiente = 0.6194`, `MCC = 0.4376`) y rinde **peor** que `ElasticNet_Ex_Ante` (`AUC 0.8495` vs `0.8601`, `MCC 0.4376` vs `0.5947`). | Métricas de subgrupo `CODIGO = 2` en ElasticNet y validez de la comparación de calibración lineal vs GBDT en el dominio empresarial. | **NO VERIFICADA — REQUIERE EJECUCIÓN** (re-ajustar ElasticNet con nivel explícito `"Desconocido"` o indicador `CCDD_isNA`). |
| **4. Degradación paradójica de `ElasticNet_Completo` vs `Ex-Ante` y colapso en Selva/Loreto** | **CONFIRMADO** (`ALTO`, **nuevo**) | `metricas_subgrupos_test2025.csv` L208–349: añadir las 4 variables contemporáneas lineales en `log1p` **empeora** a ElasticNet en Selva (`0.7165` vs `0.7688`), Ucayali (`0.3458`, pendiente `-0.3379` vs `0.6547`), Loreto (`0.5684` vs `0.6908`), San Martín (`0.6853` vs `0.8118`), Amazonas, Pasco, Madre de Dios, Puno y Empresas. Asimismo, `LightGBM_Ex_Ante` en Loreto obtiene `MCC = -0.0044`. | Afirmación de que el rezago de ElasticNet se debe únicamente a linealidad general; en realidad, falta especificar términos no lineales (splines/polinomios e interacción `P217 × PRODUCCION_KG`) y existe falla de umbral global `tau*` en dominios extremos. | **NO VERIFICADA — REQUIERE EJECUCIÓN** (evaluar modelo lineal/GAM con splines e interacciones y umbrales calibrados por dominio). |
| **5. Sesgo de mediación/colisionador en `R/07` e interpretación de SHAP** | **CONFIRMADO** (`CRÍTICO`) | `shap_dependencia_y_umbrales_test2025.csv` L124–129 vs L213–218 prueba inversión exacta de signo: `P701=1` (`+0.01603` en Ex-Ante → `-0.01926` en Completo), `P801=1` (`+0.00536` → `-0.06868`), `P104_SUP_ha` (`Q01` `-0.336` → `+0.353`; `Q20` `-0.254` → `-0.765`). Además, `P1001A_TOTAL` tiene 3 cruces por cero (`Q07 = +0.00152`, `Q08 = -0.01113`, `Q09 = +0.03959`) y `P104_SUP_ha` Ex-Ante tiene 2 cruces (`0.83 ha` y `~30 ha`). | Todas las conclusiones prescriptivas de `R/07`, `R/08`, Tabla 6, Figuras 6–8 y Recomendaciones de los manuscritos sobre ineficacia de capacitación/asociatividad y ganancias de `P707_1`/`P214`. | **NO VERIFICADA — REQUIERE EJECUCIÓN** (re-estimar sensibilidad en `Ex-Ante` sin mediadores ni `P707_1`, o estimación causal mediante `grf`). |
| **6. Bootstrap por `LLAVE_UA` en vez de PSU `NSEGM` + `ESTRATO` omitido** | **CONFIRMADO** (`CRÍTICO`) | `R/05` L487–504 remuestrea `LLAVE_UA` (35,687) en vez de `NSEGM` (10,020); `ESTRATO` presente en crudo pero nulo en Parquet. Auditoría 1 comprobó razón SE `PSU/UA = 1.15×` en Brier Score. | Amplitud de todos los IC 95% de Tabla 4 y p-valores de Tabla 5 (en especial `LightGBM Completo vs XGBoost Completo` en MCC: `p = 0.029`, altamente sensible a un ensanchamiento de ~15% del SE). | **NO VERIFICADA — REQUIERE EJECUCIÓN** (re-correr `R/05` remuestreando `NSEGM` dentro de `ESTRATO`). |

---

### 4.6. Punto pendiente 3.6: Conflictos intra-UA de `FACTOR_PRODUCTOR` (3,290 UAs)

- **Estado global:** **PARCIALMENTE VERIFICADO** — Se identificó con precisión el **mecanismo de código en `R/01` y `R/02`** que propaga y silencia los conflictos, pero **no es posible determinar la distribución exacta de su causa raíz** (diferencias legítimas por módulo vs. redondeo `F12.5`/`F8.2` vs. error de consolidación/duplicación) sin consultar los registros de `ENA_2015_2025.duckdb` y los CSV crudos (**`NO VERIFICADA — REQUIERE EJECUCIÓN`**).

#### Evidencia verificada por inspección de código y diccionarios

1. **Origen documental en los diccionarios de 2014–2025:**
   - En `diccionarios_y_cuestionarios_2025_unificado.txt`, **`FACTOR_PRODUCTOR` aparece repetido como columna 14 en los 21 capítulos** (`Cap100A` a `Cap1200B_ME`), mientras que una subtabla de `Cap100A` (L485) utiliza **`FACTOR_SUPERFICIE`**, que es una columna separada (`[92]FACTOR_SUPERFICIE` en 2025; `[1549]FACTOR_SUPERFICIE` en 2014–2024). Por tanto, `R/01` **no mezcla** `FACTOR_SUPERFICIE` dentro de `FACTOR_PRODUCTOR`.
   - En `ENA_2014_2024.csv` existen dos columnas ponderadoras de productor: `[18]FACTOR` (`F12.5`, 37.49% faltantes → 2014–2022) y `[1497]FACTOR_PRODUCTOR` (`F8.2`, 63.47% faltantes → 2023–2024). `R/01` L69 las unifica mediante `COALESCE(FACTOR_PRODUCTOR, FACTOR)`.
   - `ENA_2025_consolidado.csv` incluye `[2]MODULO_ORIGEN`, columna que **`R/01` no ingesta**, perdiendo la trazabilidad de a qué capítulo pertenecía cada fila dentro de `ena_2015_2025`.
2. **Defecto estructural confirmado en `R/02_construir_variables_y_consolidar.R` (L76–86 y L209):**
   - `tmp_perfil_ua` agrupa **toda la tabla apilada `ena_2015_2025` (6,091,850 filas de los 21 capítulos, sin filtrar `RESFIN = 1` ni separar por módulo)** por `(ANIO, CCDD, CCPP, CCDI, NSEGM, ID_PROD, UA)` y calcula **`MIN(num(FACTOR_PRODUCTOR))`** (L86).
   - Luego, en L209, la consulta final de cultivos (`base_join`) asigna **`p.FACTOR_PRODUCTOR`** (el mínimo global de los 21 capítulos) en lugar de **`num(c.FACTOR_PRODUCTOR)`** (el factor propio del registro del cultivo en Cap. 200AB).
3. **Diferenciación rigurosa de hipótesis causales para los 3,290 conflictos:**
   - **Diferencias por año:** **DESCARTADA como causa de los 3,290 conflictos**, porque la clave de agrupación incluye explícitamente `ANIO` (`R/02` L79, L134), por lo que los 3,290 conflictos ocurren **dentro del mismo año y misma UA**.
   - **Diferencias legítimas por módulo/cuestionario (ajustes de no respuesta o cobertura distintos entre Cap. 100, Cap. 200AB, Cap. 400, Cap. 1100, o distinto redondeo SPSS `F12.5` vs `F8.2` entre capítulos):** **HIPÓTESIS PRINCIPAL PLAUSIBLE — NO VERIFICADA (REQUIERE EJECUCIÓN)**. Si existen factores distintos por módulo, usar `MIN()` en lugar de `c.FACTOR_PRODUCTOR` (Cap. 200AB) introduce un sesgo sistemático a la baja en el peso de esas 3,290 UAs.
   - **Errores de consolidación previa de los CSV crudos o colisiones de llave (p. ej. duplicaciones de `ID_PROD`/`UA` sin `RESFIN = 1`, o solapamiento de `FACTOR` y `FACTOR_PRODUCTOR` no nulos en la misma fila en 2023–2024):** **NO VERIFICADA — REQUIERE EJECUCIÓN**.
   - **Qué se requiere para verificarlo completamente:** Ejecutar una consulta SQL de solo lectura sobre `ENA_2015_2025.duckdb` y una lectura streaming de `ENA_2025_consolidado.csv` (con `MODULO_ORIGEN`) para desagregar los 3,290 casos por `ANIO`, razón `MAX/MIN`, `RESFIN`, diferencia `|c.FACTOR_PRODUCTOR - p.FACTOR_PRODUCTOR|` y `MODULO_ORIGEN`.

---

## 5. Nuevos hallazgos identificados en la segunda auditoría

A continuación se documentan los **12 nuevos hallazgos** descubiertos exclusivamente en esta segunda auditoría, cada uno con los **11 campos de evidencia obligatoria**.

---

### Hallazgo `H2-01`
1. **Identificador único:** `H2-01`
2. **Nivel de gravedad:** **CRÍTICO**
3. **Estado de verificación:** **CONFIRMADO**
4. **Archivo afectado:** `articulo_ena_ieee.tex` y `matriz_citas_anotada.md`
5. **Ubicación exacta:** `articulo_ena_ieee.tex` L251–255 (`\begin{figure*}...\includegraphics{fig1_comparacion_6modelos_test2025.png}`) y L295–297; `matriz_citas_anotada.md` L218 y L240.
6. **Descripción del problema:** El manuscrito LaTeX IEEE y su matriz de citas describen la Figura 1 (`fig1_comparacion_6modelos_test2025.png`) como un panel de *«curvas ROC, PR y calibración por deciles»*, cuando el gráfico real generado por `R/06b_generar_graficos.R` y embebido en los PDFs corresponde a un **gráfico de barras horizontales de importancia relativa SHAP (Top-12)** entre los 6 modelos. Ningún módulo del pipeline vigente genera curvas ROC, PR ni curvas de calibración por deciles.
7. **Evidencia concreta encontrada:**
   - `articulo_ena_ieee.tex` L253–254: `\caption{Desempeño comparativo de los seis modelos en Test 2025 (N=158,721): curvas ROC, PR y calibración por deciles ponderados por FACTOR\_PRODUCTOR.}`
   - `matriz_citas_anotada.md` L218 y L240: atribuye a `R/06b_generar_graficos.R` (`fig1`) curvas ROC, PR y de calibración.
   - `R/06b_generar_graficos.R` L124–183 y verificación visual directa de `reports/reporte_ena_2015_2025.pdf` p. 5 (`Figura 1`) e `informe_reproducible_ena/informe_reproducible_ena.pdf` p. 6 (`Figura 1`): la imagen `fig1_comparacion_6modelos_test2025.png` titula *«Importancia Relativa SHAP Ponderada en Test Hold-out 2025: Comparativa de 6 Modelos»*.
8. **Consecuencia técnica, estadística o documental:** Invalida la correspondencia figura–texto del artículo principal en LaTeX; ante cualquier revisión por pares IEEE, un pie de figura que describe gráficos inexistentes constituye motivo inmediato de rechazo o cuestionamiento de integridad editorial.
9. **Resultados o conclusiones potencialmente afectados:** Integridad documental de `articulo_ena_ieee.tex` (Sección IV) y trazabilidad de `matriz_citas_anotada.md`.
10. **Qué falta para verificarlo completamente:** Nada; defecto 100% comprobado mediante lectura directa del código, del `.tex` y de las imágenes renderizadas en ambos PDFs.
11. **Recomendación de corrección futura, sin aplicarla:** Corregir el `\caption` y referencias cruzadas de `fig1` en `articulo_ena_ieee.tex` y `matriz_citas_anotada.md` (alineándolos con `reporte_ena_2015_2025.qmd`), o bien generar realmente una figura adicional de curvas ROC, PR y calibración desde `R/05`/`R/06b` si se desea incluir ese análisis visual.

---

### Hallazgo `H2-02`
1. **Identificador único:** `H2-02`
2. **Nivel de gravedad:** **ALTO**
3. **Estado de verificación:** **CONFIRMADO**
4. **Archivo afectado:** `results/04_exploracion/auditoria_anual_2015_2025.csv`, `results/04_exploracion/eda_evolucion_temporal_2015_2025.csv`, `reports/reporte_ena_2015_2025.qmd` (y PDF p. 3), `informe_reproducible_ena/informe_reproducible_ena.qmd` (y PDF p. 4), `articulo_ena_ieee.tex`.
5. **Ubicación exacta:** `auditoria_anual_2015_2025.csv` L2–11; `reporte_ena_2015_2025.pdf` p. 3 (Sección III.B *Evaluación de Estacionariedad*); `informe_reproducible_ena.pdf` p. 4 (Sección 3.1).
6. **Descripción del problema:** Existe un **quiebre estructural abrupto (*covariate shift*) a partir de 2023** que coincide con el cambio de marco muestral de la ENA del INEI (`CONGLOMERADO`/`NSELUA` 2015–2022 → `NSEGM`/`ID_PROD` 2023–2025 y aumento del tamaño muestral de ~26k a ~35k UAs en 2024–2025). Sin embargo, los documentos afirman inexactamente que solo ocurrieron *«incrementos graduales de escala física y gasto real post-2021 absorbidos por la deflación IPC»* y concluyen ausencia de *drift*.
7. **Evidencia concreta encontrada:**
   - En `auditoria_anual_2015_2025.csv` L2–11:
     - Periodo 2015–2022: `med_p104_ha` estable entre `2.00` y `2.25 ha`; `med_p217_ha` entre `0.07` y `0.10 ha`; `med_prod_kg` entre `250` y `405 kg`; `med_gasto_real_2021` entre `S/ 655.16` y `S/ 964.12`; `UAs` entre `25,351` y `27,178`.
     - **Salto 2022 → 2023 (1 solo año):** `med_p104_ha` salta de `2.15` a **`4.373 ha` (+103.4%)**; `med_p217_ha` salta de `0.10` a **`0.20 ha` (+100.0%)**; `med_prod_kg` salta de `405` a **`672 kg` (+65.9%)**; `med_gasto_real_2021` salta de `964.12` a **`1,308.56` (+35.7%, ya deflactado!)**.
     - En 2024–2025 persiste el nuevo régimen: `med_p104_ha = 3.90 / 3.763 ha`, `med_p217_ha = 0.15 / 0.15 ha`, `med_prod_kg = 600 / 792 kg`, `med_gasto_real_2021 = 1,499.79 / 1,674.20`, y `UAs` salta a `35,180 / 35,687` (+31%).
   - `docs/diccionario_homologado_2015_2025.csv` L6–7 y L14–15 confirman el rediseño estructural de identificadores y preguntas de parcelas en 2023–2025.
8. **Consecuencia técnica, estadística o documental:** 7 de las 8 campañas del conjunto de entrenamiento (2015–2022, ~88% de Train) provienen del régimen muestral antiguo (medianas de `0.07–0.10 ha`), mientras el 100% de Valid 2024 y Test 2025 proviene del régimen 2023+ (mediana `0.15 ha`). El modelo, la calibración por subgrupos y los umbrales SHAP (`0.1154 ha`, `S/ 1,092.30`) mezclan dos marcos muestrales sin diagnóstico de *covariate shift* ni análisis de sensibilidad entrenando solo en 2023+ o ponderando por periodo.
9. **Resultados o conclusiones potencialmente afectados:** Afirmaciones de estacionariedad en Sección III.B, estabilidad de umbrales físicos (`0.1154 ha`, `3.30 ha`, `S/ 1,092.30`) y calibración prospectiva en 2025–2026+.
10. **Qué falta para verificarlo completamente:** **NO VERIFICADA — REQUIERE EJECUCIÓN:** (a) inspeccionar si el salto de 2023 responde a cambio del marco de áreas/estratos del INEI o a una diferencia en las fórmulas de reconstrucción de `P104_SUP_ha` y `P217_SUP_ha` antes/después de 2023 en `R/02`; (b) evaluar sensibilidad re-entrenando con ponderación temporal o comparando métricas pre-2023 vs 2023+.
11. **Recomendación de corrección futura, sin aplicarla:** Auditar la causa exacta del salto 2022→2023 (diseño muestral INEI vs. reconstrucción de hectáreas en `R/02`), reportar pruebas formales de *covariate shift* (p. ej. PSI/KS ponderados por año) y documentar explícitamente el cambio de marco muestral de 2023 en los manuscritos.

---

### Hallazgo `H2-03`
1. **Identificador único:** `H2-03`
2. **Nivel de gravedad:** **ALTO**
3. **Estado de verificación:** **CONFIRMADO**
4. **Archivo afectado:** `R/00_config_y_utils.R`, `R/02_construir_variables_y_consolidar.R` y todos los documentos que citan `IPC_PERU_2015_2025` y `S/ 1,092.30`.
5. **Ubicación exacta:** `R/00_config_y_utils.R` L125–153 (`IPC_PERU_2015_2025` y `deflactar_soles()`); `R/02_construir_variables_y_consolidar.R` L55–61 y L246–250.
6. **Descripción del problema:** La serie `IPC_PERU_2015_2025` declarada como «oficial INEI/BCRP base promedio anual 2021 = 100.00» contiene dos discrepancias verificables frente a las series oficiales del BCRP (`PM05217PA`) e INEI: un salto 2020→2021 de `+4.99%` en lugar de `+4.0%` oficial (+1.0 p.p.) y un valor 2024→2025 de `+1.80%` en lugar de `+1.5%` oficial Lima (`1.30%` Nacional), sin documentar código de serie, ámbito geográfico ni carácter preliminar de 2025.
7. **Evidencia concreta encontrada:** Contrastación directa en Sección 4.3 de este informe contra BCRP (`PM05217PA`) e INEI: `100.00 / 95.25 - 1 = +4.9869%` vs. `4.0%` oficial (2021); `119.46 / 117.35 - 1 = +1.7980%` vs. `1.5%` promedio anual / `1.51%` Dic–Dic Lima y `1.30%` Nacional (2025).
8. **Consecuencia técnica, estadística o documental:** Sesgo sistemático de ~1% en los gastos reales deflactados `P1001A_TOTAL` de todo el tramo 2015–2020 respecto a 2021–2025, error de ~0.3%–0.5% en Test 2025 y pérdida de trazabilidad macroeconómica. Además, usar IPC urbano de Lima subestima el encarecimiento real de insumos agropecuarios rurales en 2022–2023.
9. **Resultados o conclusiones potencialmente afectados:** Tabla 1 (`P1001A_TOTAL` mediano), `auditoria_anual_2015_2025.csv`, umbral SHAP `S/ 1,092.30`, y coeficientes de `P1001A_TOTAL` en los modelos.
10. **Qué falta para verificarlo completamente:** **NO VERIFICADA — REQUIERE EJECUCIÓN:** recalcular `P1001A_TOTAL` con la serie oficial verificada (BCRP `PM05217PA` o IPC Nacional/IPM) y medir el desplazamiento exacto de medianas, métricas y umbral SHAP.
11. **Recomendación de corrección futura, sin aplicarla:** Reemplazar el vector hardcodeado en `R/00` por un archivo versionado `config/ipc_peru_2015_2025.csv` con código de serie BCRP/INEI, fecha de descarga, ámbito (preferentemente IPC Nacional o análisis de sensibilidad con IPM agropecuario) y estado oficial de cada año.

---

### Hallazgo `H2-04`
1. **Identificador único:** `H2-04`
2. **Nivel de gravedad:** **ALTO**
3. **Estado de verificación:** **CONFIRMADO**
4. **Archivo afectado:** `results/08_resultados/Informe_Final_IEEE_ENA_2015_2025.docx`, `results/08_resultados/Informe_Ejecutivo_Decisiones_ENA_2025.docx`, `results/08_resultados/interpretaciones_resultados_ena_2015_2025.txt`, `results/08_resultados/metadatos_entrenamiento_sessionInfo.txt`.
5. **Ubicación exacta:** Contenido completo de ambos `.docx` (secciones I–VII y Referencias `[1]`–`[15]` en `Informe_Final_IEEE_ENA_2015_2025.docx`; secciones de palancas y Escenario 3 en `Informe_Ejecutivo_Decisiones_ENA_2025.docx`).
6. **Descripción del problema:** Los dos documentos `.docx` presentes en `results/08_resultados/` (carpeta activa de salidas finales) contradicen frontalmente a los resultados del 23 nov y a los manuscritos `.tex`/`.qmd`/`.pdf` en autoría, variables, modelos, métricas y recomendaciones de política pública; adicionalmente, `Informe_Final_IEEE_ENA_2015_2025.docx` cita **tres artículos completamente ajenos al dominio agrario** como literatura de encuestas poblacionales masivas.
7. **Evidencia concreta encontrada:**
   - Contradicciones cuantitativas y estructurales verificadas:
     - Autoría: `Informe_Final_IEEE_ENA_2015_2025.docx` registra 1 autor (Anderson Brian Flores Suaña) vs. 3 autores en `.tex` y `.qmd`/`.pdf`.
     - Esquema: 29 variables con `P212`, `P213` y `P219_EQUIV_KG` (6 scripts en `revision/scripts/`) vs. 27 variables sin `P212`/`P213` y con `PRODUCCION_KG` + IPC.
     - Métricas y recomendaciones: AUC `0.9047` (Youden `0.43`, `B=300`, `n=30k` SHAP, Escenario 3 = `64.11%` recomendando **Riego por Goteo `P213=2`** con `+19.38 p.p.`) vs. AUC `0.8980` (MCC `0.445`, `B=1000`, `100%` Test SHAP, Escenario 3 = `57.92%` sin riego).
     - Incluso contradice a `results/07_evaluacion/comparacion_modelos_2025.csv` (19 nov: AUC `0.9046`, Youden `0.44`) y `metadatos_entrenamiento_sessionInfo.txt` (`best_iter = 1405` vs `1155` en el `.docx`).
   - Referencias fuera de dominio en `Informe_Final_IEEE_ENA_2015_2025.docx` (Sección II y Bibliografía): `[7]` sobre genes de resistencia antibiótica en suelos (2026), `[9]` sobre percepción de seguridad ambiental en población geriátrica (*Sci. Rep.*), y `[10]` sobre predicción de riesgo de cáncer colorrectal (*Front. Oncol.*), citados como *«estudios recientes sobre encuestas poblacionales masivas»*.
8. **Consecuencia técnica, estadística o documental:** Riesgo severo de entregar o citar resultados, cifras de impacto y recomendaciones de inversión pública (p. ej. riego por goteo vs. semilla/precios) totalmente incompatibles con el pipeline vigente, además de dañar gravemente la credibilidad académica por citas fuera de tema.
9. **Resultados o conclusiones potencialmente afectados:** Todos los entregables ejecutivos y académicos si un evaluador o tomador de decisiones abre los `.docx` alojados en `results/08_resultados/`.
10. **Qué falta para verificarlo completamente:** Nada; inspeccionados íntegramente.
11. **Recomendación de corrección futura, sin aplicarla:** Retirar ambos `.docx` y los `.txt` obsoletos (16 y 19 nov) de `results/08_resultados/` hacia una carpeta de archivo histórico (`archive/v1_legacy/`) claramente etiquetada, o regenerarlos dinámicamente desde el pipeline vigente con bibliografía depurada.

---

### Hallazgo `H2-05`
1. **Identificador único:** `H2-05`
2. **Nivel de gravedad:** **ALTO**
3. **Estado de verificación:** **CONFIRMADO**
4. **Archivo afectado:** `articulo_ena_ieee.tex` y `matriz_citas_anotada.md`.
5. **Ubicación exacta:** `articulo_ena_ieee.tex` L251–430 (Figuras 1–7, especialmente L331–332 y omisión de `fig5`); `matriz_citas_anotada.md` L108, L144, L164, L218, L240, L312, L314.
6. **Descripción del problema:** Múltiples errores factuales de correspondencia código–documento en `articulo_ena_ieee.tex` y `matriz_citas_anotada.md`: pie de figura inexacto para `fig3`, omisión de `fig5`, rutas de imagen sin subdirectorio en `.tex`, códigos de variables INEI invertidos, definición errónea de la Zona Gris y nombres de scripts R inexistentes.
7. **Evidencia concreta encontrada:**
   - `articulo_ena_ieee.tex` L331–332: el pie de `fig3_curvas_dependencia_no_lineal_top6.png` afirma mostrar `P1001A_TOTAL` (`S/ 1,092.30`) y `NUM_PARCELAS`, pero `R/06b` L404–433 y la inspección visual de `reporte_ena_2015_2025.pdf` p. 6 demuestran que `fig3` solo contiene `P217_SUP_ha`, `PRODUCCION_KG`, `P104_SUP_ha`, `P204_TIPO`, `REGION` y `P240`.
   - `articulo_ena_ieee.tex` incluye solo 7 figuras (omite `fig5_heterogeneidad_shap_region_y_codigo.png`, presente en ambos `.qmd`) y utiliza nombres sin ruta (`\includegraphics{fig1_...png}`), por lo que no compila desde la raíz sin copiar manualmente los PNG.
   - `matriz_citas_anotada.md` L108: asigna `P1102` a «sexo» y `P1103` a «edad» (real según `docs/diccionario_homologado_2015_2025.csv` L50–52: `P1102` = parentesco, `P1103` = sexo, `P1104_A` = edad).
   - `matriz_citas_anotada.md` L312 y L314: define Zona Gris como **`[0.20, 0.445)`** en lugar de **`[0.15, 0.445)`** (`R/00` L337: `UMBRALES_SEGMENTO = c(0.15, 0.70)`).
   - `matriz_citas_anotada.md` L144 y L164: cita archivos inexistentes (`R/01_ingesta_duckdb.R`, `R/02_limpieza_y_features.R`, `R/04_entrenar_modelos.R`).
8. **Consecuencia técnica, estadística o documental:** Rompe la auditabilidad documental y genera contradicciones directas entre el manuscrito `.tex`, su matriz de soporte y los PDFs Quarto.
9. **Resultados o conclusiones potencialmente afectados:** Credibilidad y compilabilidad de `articulo_ena_ieee.tex` y validez de `matriz_citas_anotada.md` como documento de respaldo.
10. **Qué falta para verificarlo completamente:** Compilación de prueba de `articulo_ena_ieee.tex` con `pdflatex`/`bibtex` (no ejecutada por regla de solo lectura).
11. **Recomendación de corrección futura, sin aplicarla:** Corregir los pies de `fig1` y `fig3`, incorporar `fig5` o sincronizar numeración, ajustar `\graphicspath{{reports/figuras/}}` en `.tex`, y corregir todos los códigos INEI, umbrales de Zona Gris y nombres de scripts en `matriz_citas_anotada.md` (o generar un único documento maestro desde Quarto).

---

### Hallazgo `H2-06`
1. **Identificador único:** `H2-06`
2. **Nivel de gravedad:** **ALTO**
3. **Estado de verificación:** **CONFIRMADO**
4. **Archivo afectado:** `results/06_evaluacion_test/metricas_subgrupos_test2025.csv` (derivado de `R/04` y `R/05`).
5. **Ubicación exacta:** `metricas_subgrupos_test2025.csv` L26–37 (Selva), L206–217 (Loreto), L218–229 (Madre de Dios), L242–253 (Pasco), L266–277 (Puno), L278–289 (San Martín), L302–313 (Tumbes), L314–325 (Ucayali) y L338–349 (Empresa Agropecuaria).
6. **Descripción del problema:** Se detectan **colapsos severos de desempeño y degradación paradójica** no analizados en los documentos: (a) añadir las 4 variables contemporáneas (`Completo`) **empeora** sistemáticamente a `ElasticNet` respecto a `Ex-Ante` en toda la Selva, en al menos 7 departamentos y en Empresas Agropecuarias, llegando a invertir la ordenación predictiva en Ucayali (`ROC-AUC = 0.3458`, pendiente de calibración negativa `-0.3379`); y (b) el modelo `LightGBM_Ex_Ante` (recomendado para focalización previa a la siembra) colapsa a un **`MCC = -0.0044` (peor que clasificación aleatoria)** en **Loreto** y cae a `MCC = 0.1455` en **Ucayali** bajo el umbral global `tau* = 0.415`.
7. **Evidencia concreta encontrada (evaluación ponderada Test 2025 en `metricas_subgrupos_test2025.csv`):**
   - **Ucayali (`n=1,519`, tasa venta `82.40%`):** `ElasticNet_Completo` `AUC = 0.3458`, `Calib_Pendiente = -0.3379`, `Calib_Intercepto = +2.1979`, `MCC = 0.0332` vs. `ElasticNet_Ex_Ante` `AUC = 0.6547`, `MCC = -0.0112`; `LightGBM_Ex_Ante` `AUC = 0.7541`, `MCC = 0.1455` (`Calib_Intercepto = +0.7224`).
   - **Loreto (`n=1,932`, tasa venta `51.60%`):** `LightGBM_Ex_Ante` `AUC = 0.6653`, **`MCC = -0.0044`**, `Calib_Intercepto = -0.5088`; `ElasticNet_Completo` `AUC = 0.5684`, `Calib_Pendiente = 0.1588` vs. `ElasticNet_Ex_Ante` `AUC = 0.6908`.
   - **Tumbes (`n=1,503`, tasa venta `78.99%`):** `ElasticNet_Completo` **`MCC = -0.0021`** (pese a `AUC = 0.8610`).
   - **Selva (`n=26,453`):** `ElasticNet_Completo` `AUC = 0.7165` vs. `ElasticNet_Ex_Ante` **`0.7688`** (+0.0523); **San Martín:** `0.6853` vs. **`0.8118`** (+0.1265); **Amazonas:** `0.6911` vs. **`0.7440`**; **Pasco:** `0.6865` vs. **`0.7796`**; **Puno:** `0.6730` vs. **`0.7069`**.
   - **Empresa Agropecuaria (`CODIGO=2`, `n=4,297`):** `ElasticNet_Completo` `AUC = 0.8495`, `MCC = 0.4376`, `Brier = 0.1808`, `Calib_Pendiente = 0.6194` vs. `ElasticNet_Ex_Ante` **`AUC = 0.8601`**, **`MCC = 0.5947`**, **`Brier = 0.1429`**, **`Calib_Pendiente = 0.9649`**.
8. **Consecuencia técnica, estadística o documental:** Demuestra dos problemas de fondo ocultos tras los promedios nacionales: (i) el referente `ElasticNet_Completo` sufre especificación inadecuada (impone efecto lineal monótono en `log1p(PRODUCCION_KG)` cuando la relación es en U invertida en cultivos voluminosos amazónicos/forrajeros, degradándose al añadir variables); y (ii) desplegar `LightGBM_Ex_Ante` en campo antes de la siembra con umbral único nacional `tau* = 0.415` produciría decisiones de focalización prácticamente aleatorias o mal calibradas en departamentos amazónicos como Loreto (`MCC = -0.0044`) y Ucayali (`MCC = 0.1455`).
9. **Resultados o conclusiones potencialmente afectados:** Recomendación operativa de desplegar `LightGBM_Ex_Ante` a escala nacional sin recalibración regional y narrativa sobre las causas del rezago de `ElasticNet`.
10. **Qué falta para verificarlo completamente:** **NO VERIFICADA — REQUIERE EJECUCIÓN:** (a) diagnosticar la distribución de predicciones de `LightGBM_Ex_Ante` en Loreto y Ucayali; (b) evaluar un referente lineal bien especificado (splines naturales + interacciones en `PRODUCCION_KG × P217_SUP_ha`) para separar linealidad estricta de mala especificación funcional.
11. **Recomendación de corrección futura, sin aplicarla:** Reportar explícitamente los subgrupos con falla de clasificación/calibración (`MCC <= 0` o `|Calib_Intercepto| > 0.5`), incorporar recalibración/umbrales diferenciados por dominio regional para despliegue operativo de `Ex-Ante`, y comparar contra un GLM con splines como referente paramétrico justo.

---

### Hallazgo `H2-07`
1. **Identificador único:** `H2-07`
2. **Nivel de gravedad:** **ALTO**
3. **Estado de verificación:** **CONFIRMADO**
4. **Archivo afectado:** `R/02_construir_variables_y_consolidar.R` y `R/01_unificar_y_auditar_fuentes.R`.
5. **Ubicación exacta:** `R/02_construir_variables_y_consolidar.R` L76–88 (`tmp_perfil_ua`), L209 (`p.FACTOR_PRODUCTOR`), L222–224 (`equiv_kg_limpio`, `cant1_limpia`, `cant2_limpia`), L288–290 y L307–311 (`PRODUCCION_KG`).
6. **Descripción del problema:** Dos defectos concretos en la lógica SQL de `R/02` que afectan simultáneamente la limpieza de `PRODUCCION_KG` y la asignación del ponderador `FACTOR_PRODUCTOR`:
   - **(a) Filtros inconsistentes y falta de cota física en `PRODUCCION_KG`:** L224 usa `P219_CANT_2 >= 999.0` (descartando el decimal legítimo `.999`); L222 anula `P219_EQUIV_KG > 1000.0` pese a que el filtro de universo L290 aceptó `< 9999999.0`; y L307–311 no impone validación de verosimilitud sobre el producto `cantidad * equivalencia`, permitiendo registros de **`2,673,218,427 kg` (2.67 millones de toneladas métricas en 1 registro; `1.34 millones de t` en Test 2025)**.
   - **(b) Sobreescritura del ponderador de Cap. 200AB con `MIN()` inter-capítulos:** L86 calcula `MIN(num(FACTOR_PRODUCTOR))` sobre los 21 capítulos apilados (incluidas filas `RESFIN != 1` y sin `MODULO_ORIGEN`), y L209 asigna `p.FACTOR_PRODUCTOR` en vez de `c.FACTOR_PRODUCTOR` (propio del registro cosechado).
7. **Evidencia concreta encontrada:**
   - Lectura directa de `R/02_construir_variables_y_consolidar.R` L86, L209, L222–224, L288–290.
   - `results/04_exploracion/auditoria_nulos_2015_2025.csv` L6: `PRODUCCION_KG` `nulos_reales = 8,490` (`0.67%`), `valor_max = 2673218427.0` kg; `P1001A_TOTAL` `valor_max = 232640640.37` soles; `P217_SUP_ha` `valor_max = 50000.0` ha.
   - `results/07_shap_y_graficos/shap_dependencia_y_umbrales_test2025.csv` L44: en Test 2025, el vigésimo cuantíl `Q20 [73080.00, 1342119000.00]` alcanza 1.34 millones de toneladas métricas con tasa de venta observada de apenas `23.85%` y `SHAP = -1.74825`, lo cual sugiere que la cola extrema de la «U invertida» podría mezclar cultivos forrajeros legítimos con errores severos de unidad de medida (`1000×` al declarar kg con equivalencia de tonelada).
8. **Consecuencia técnica, estadística o documental:** Posible contaminación de la cola superior de `PRODUCCION_KG` (y de la interpretación económica de la «paradoja de la U invertida > 6 t») por errores de captura/unidad no filtrados; pérdida evitable de casos válidos (`P219_CANT_2 = 999`); y sesgo a la baja en `FACTOR_PRODUCTOR` para las 3,290 UAs con conflicto inter-módulo.
9. **Resultados o conclusiones potencialmente afectados:** Interpretación de la curva de dependencia de `PRODUCCION_KG` (`Fig. 3B`), métricas ponderadas de las 3,290 UAs con conflicto y distribución de `P1001A_TOTAL`/`PRODUCCION_KG` en `eda_tabla1_numericas.csv`.
10. **Qué falta para verificarlo completamente:** **NO VERIFICADA — REQUIERE EJECUCIÓN:** inspeccionar en `ENA_2015_2025.duckdb` los registros con `PRODUCCION_KG > 100,000 kg` (código de cultivo `P204_COD`, `P219_UM`, `P219_CANT_1`, `P219_EQUIV_KG`, rendimiento `kg/ha`) y comparar `c.FACTOR_PRODUCTOR` vs `p.FACTOR_PRODUCTOR` en las 3,290 UAs con conflicto.
11. **Recomendación de corrección futura, sin aplicarla:** (a) Usar `c.FACTOR_PRODUCTOR` del registro Cap. 200AB (con fallback a `p.FACTOR_PRODUCTOR` solo si es nulo) e ingestar `MODULO_ORIGEN` en `R/01`; (b) corregir `P219_CANT_2 > 999.0` (no `>=`); (c) auditar y documentar/acotar rendimientos físicamente imposibles (`kg/ha`) antes de interpretar la cola extrema de `PRODUCCION_KG`.

---

### Hallazgo `H2-08`
1. **Identificador único:** `H2-08`
2. **Nivel de gravedad:** **MEDIO**
3. **Estado de verificación:** **CONFIRMADO**
4. **Archivo afectado:** `results/07_shap_y_graficos/shap_dependencia_y_umbrales_test2025.csv`, `R/06a_calcular_shap.R`, `R/08_graficos_ejecutivos_2025.R`, `reports/reporte_ena_2015_2025.pdf` (p. 6, 8, 9) e `informe_reproducible_ena.pdf` (p. 7, 9, 10).
5. **Ubicación exacta:** `shap_dependencia_y_umbrales_test2025.csv` L104–112 (`P1001A_TOTAL`) y L170–189 (`P104_SUP_ha` Ex-Ante); `reporte_ena_2015_2025.pdf` Tabla 6 / Fig. 6A vs. Fig. 7B.
6. **Descripción del problema:** Tres simplificaciones/inconsistencias no documentadas en la presentación de umbrales SHAP y ganancias contrafactuales:
   - **(a) Múltiples cruces por cero omitidos:** `P1001A_TOTAL` cruza `SHAP = 0` **tres veces** (`Q06 = -0.02302` → `Q07 = +0.00152` en `S/ 849.66` → `Q08 = -0.01113` en `S/ 1,046.38` → `Q09 = +0.03959` en `S/ 1,255.65`), pero el algoritmo y los reportes presentan `S/ 1,092.30` como umbral único; análogamente, `P104_SUP_ha` en `LightGBM_Ex_Ante` cruza a positivo en `0.83 ha`, pero **vuelve a cruzar a negativo alrededor de `30 ha`** (`Q19 = -0.03608`, `Q20 = -0.25419`, visible en la propia Fig. 3C), segundo cruce no mencionado en el texto.
   - **(b) Discrepancia de cifras entre Tabla 6 / Figura 6A y Figura 7B sin explicación de denominador:** En Zona Gris (`0.15 <= P < 0.445`), Tabla 6 y Figura 6A reportan **`+31.95 p.p.`** (`+31.9`) para *Paquete Integral* y **`+27.81 p.p.`** (`+27.8`) para *Paquete Bajo Costo*, mientras Figura 7B etiqueta esa misma barra como **`+31.4`** y **`+19.1`**. La diferencia proviene de promediar sobre *elegibles* en Zona Gris (Tabla 6 / Fig. 6A) frente a *todos* los cultivos de Zona Gris incluidos los ya tratados con `ΔP = 0` (Fig. 7B), sin declararlo en los títulos ni pies.
   - **(c) Comparación engañosa de tasas de conversión con denominadores heterogéneos:** En Tabla 6 y Fig. 6A, *Semilla certificada sola (`P214`)* muestra mayor tasa de conversión (`83.94%`, `+29.77 p.p.`) que *Paquete Bajo Costo (`P707_1 + P214`)* (`72.49%`, `+27.81 p.p.`), lo que aparenta una pérdida por añadir información de precios, pero en realidad refleja denominadores distintos (`18,176` elegibles transitorios vs. `26,477` transitorios + permanentes).
7. **Evidencia concreta encontrada:** Lectura directa de `shap_dependencia_y_umbrales_test2025.csv` L109–112 y L187–189; inspección visual y OCR de `reporte_ena_2015_2025.pdf` p. 6 (Fig. 3C), p. 8 (Tabla 6 y Fig. 6A) y p. 9 (Fig. 7B).
8. **Consecuencia técnica, estadística o documental:** Induce lecturas imprecisas sobre unicidad de umbrales y sobre la aparente contradicción numérica entre las figuras ejecutivas 6 y 7.
9. **Resultados o conclusiones potencialmente afectados:** Interpretación de umbrales económicos (`S/ 1,092.30`, `0.83 ha`) y lectura ejecutiva de las Figuras 6 y 7.
10. **Qué falta para verificarlo completamente:** Nada para las inconsistencias ya observadas; para evaluar sensibilidad de los cruces al número de cuantiles (`20` bins) se requeriría ejecución (`NO VERIFICADA — REQUIERE EJECUCIÓN`).
11. **Recomendación de corrección futura, sin aplicarla:** Reportar todos los cruces `SHAP = 0` (y su banda de incertidumbre IQR), explicitar en los subtítulos de Fig. 6 y Fig. 7 el denominador exacto (*elegibles* vs. *total banda*), y separar el análisis de palancas sobre población comparable (transitorios vs. permanentes).

---

### Hallazgo `H2-09`
1. **Identificador único:** `H2-09`
2. **Nivel de gravedad:** **MEDIO**
3. **Estado de verificación:** **CONFIRMADO**
4. **Archivo afectado:** `reports/reporte_ena_2015_2025.qmd` (y PDF p. 2, p. 4), `informe_reproducible_ena/informe_reproducible_ena.qmd` (y PDF p. 3, p. 12), `articulo_ena_ieee.tex` (L138).
5. **Ubicación exacta:** `reporte_ena_2015_2025.pdf` p. 2 (Sec. III) y p. 4 (Tabla 3 y Sec. III.E); `informe_reproducible_ena.pdf` p. 3 (Sec. 3) y p. 12 (Sec. 7); `articulo_ena_ieee.tex` L138.
6. **Descripción del problema:** Afirmaciones inexactas de reproducibilidad verificada y conteo erróneo de módulos R embebidos en los tres documentos actuales:
   - `reporte_ena_2015_2025.pdf` Tabla 3 (p. 4) afirma `renv 1.3.1 (renv.lock congelado)` junto con `xgboost 3.2.1.1 | glmnet 5.2` e instruye ejecutar `renv::restore(); targets::tar_make()`, lo cual falla porque `renv.lock` omite `glmnet` y `xgboost`.
   - `informe_reproducible_ena.pdf` Sección 7 (p. 12) afirma que `pipeline_r/_targets.R`, `pipeline_r/renv.lock` y `pipeline_r/R/00–08` garantizan reproducibilidad determinista de extremo a extremo, cuando `pipeline_r/_targets.R` invoca `ejecutar_09_renderizar_quarto()` (ausente) y `pipeline_r/renv.lock` también omite `glmnet` y `xgboost`. Además, el chunk `stopifnot()` de p. 12 solo verifica 6 números en tablas ya precalculadas en `datos/`, no la ejecución del pipeline.
   - Conteo erróneo de módulos R en los tres documentos: `articulo_ena_ieee.tex` L138 e `informe_reproducible_ena.pdf` p. 3 declaran *«nueve módulos secuenciales (`R/00` a `R/08`)»* (son **11** archivos `00`–`08` por existir `02b`, `06a` y `06b`, más `09` = **12** en `R/`); `reporte_ena_2015_2025.pdf` p. 2 declara *«diez módulos secuenciales (`R/00` a `R/09`)»* (son **12** en `R/`).
7. **Evidencia concreta encontrada:** Lectura directa de `renv.lock`, `informe_reproducible_ena/pipeline_r/`, y texto/OCR de ambos PDFs y `.tex`.
8. **Consecuencia técnica, estadística o documental:** Induce a revisores o usuarios a creer que la reproducibilidad *end-to-end* fue garantizada automáticamente, cuando en realidad falla al restaurar el entorno.
9. **Resultados o conclusiones potencialmente afectados:** Credibilidad de la Sección de Reproducibilidad en los tres manuscritos.
10. **Qué falta para verificarlo completamente:** Nada para constatar la falsedad documental; la validación real tras corregir `renv.lock` y `pipeline_r/` es `NO VERIFICADA — REQUIERE EJECUCIÓN`.
11. **Recomendación de corrección futura, sin aplicarla:** Regenerar `renv.lock` con `renv::snapshot()`, corregir `informe_reproducible_ena/pipeline_r/_targets.R` (o empaquetar `R/09` y el `.qmd`), corregir el conteo real de 12 módulos en los textos, y distinguir en Sección 7 entre *reproducibilidad del reporte sobre tablas congeladas* y *reproducibilidad del pipeline completo*.

---

### Hallazgo `H2-10`
1. **Identificador único:** `H2-10`
2. **Nivel de gravedad:** **MEDIO**
3. **Estado de verificación:** **CONFIRMADO**
4. **Archivo afectado:** `data/raw/ENA_2025_consolidado.csv`, `data/raw/ENA_2014_2024.csv`, `R/01_unificar_y_auditar_fuentes.R`, `R/02_construir_variables_y_consolidar.R`, `docs/diccionario_homologado_2015_2025.csv`.
5. **Ubicación exacta:** Firma binaria de `ENA_2025_consolidado.csv`; `ENA_2014_2024.csv` col. `[763]CONGLOME`; `R/01` L64; `R/02` L130 vs. L388; `docs/diccionario_homologado_2015_2025.csv` L54; `auditoria_nulos_2015_2025.csv` L26.
6. **Descripción del problema:** Cuatro anomalías concretas de datos crudos y metadatos no detectadas en la primera auditoría:
   - **(a) Archivo GZIP con extensión `.csv`:** `data/raw/ENA_2025_consolidado.csv` tiene cabecera GZIP (`0x1F 0x8B`, nombre interno `ENA_2025_consolidado.csv.gz.tmp`); aunque `R/01` L217 lo lee con `gzfile()`, la extensión engañosa rompe herramientas estándar que asumen texto plano.
   - **(b) Columna `[763]CONGLOME` no homologada:** `ENA_2014_2024.csv` contiene `CONGLOME` con `3,171` registros no vacíos (`resultado_variables_2014-2024.csv`), omitida en `R/01` L64 (`c("NSEGM", "CONGLOMERADO")`). Si dichos registros carecen de `NSEGM`/`CONGLOMERADO`, `c.NSEGM = p.NSEGM` (`R/02` L272) los descarta silenciosamente.
   - **(c) Omisión documental en `P1106` (100% ausente en 2021):** `auditoria_nulos_2015_2025.csv` L26 muestra `122,236` NAs en `P1106` (vs. `122,234` filas de 2021), pero `docs/diccionario_homologado_2015_2025.csv` L54 no documenta su ausencia en 2021.
   - **(d) Discrepancia de filtro de edad (`[15, 97]` vs `[14, 105]`):** `R/02` L130 filtra `P1104_A BETWEEN 15 AND 97`, pero `R/02` L388 y los tres manuscritos afirman haber verificado rango válido `[14, 105]`.
7. **Evidencia concreta encontrada:** Inspección directa de bytes mágicos (`0x1F 0x8B`), `resultado_variables_2014-2024.csv`, `auditoria_nulos_2015_2025.csv`, `R/01` L64 y `R/02` L130/L388.
8. **Consecuencia técnica, estadística o documental:** Riesgo de pérdida silenciosa de hasta 3,171 filas antiguas (`CONGLOME`), documentación incompleta de la estructura de nulos en 2021 (`P1106`), discrepancia menor en edad y fragilidad de interoperabilidad del archivo de 2025.
9. **Resultados o conclusiones potencialmente afectados:** Cobertura histórica de 2015–2022 (si `CONGLOME` afecta años >= 2015), exactitud de la documentación técnica y descripción del preprocesamiento de `P1104_A`.
10. **Qué falta para verificarlo completamente:** **NO VERIFICADA — REQUIERE EJECUCIÓN:** comprobar en `ENA_2014_2024.csv` a qué años corresponden los 3,171 registros con `CONGLOME` no vacío y cuántos registros reales tienen `P1104_A = 14` o `> 97`.
11. **Recomendación de corrección futura, sin aplicarla:** Renombrar o documentar el formato `.csv.gz` en el manifiesto de insumos crudos, evaluar la inclusión de `CONGLOME` en `R/01` L64 tras verificar su año, actualizar `diccionario_homologado_2015_2025.csv` para `P1106`, y unificar el criterio de edad entre `R/02` L130, L388 y el texto.

---

### Hallazgo `H2-11`
1. **Identificador único:** `H2-11`
2. **Nivel de gravedad:** **BAJO**
3. **Estado de verificación:** **CONFIRMADO**
4. **Archivo afectado:** `informe_reproducible_ena/informe_reproducible_ena.pdf`, `articulo_ena_ieee.tex`, `referencias_ena.bib` (raíz vs. `reports/` e `informe_reproducible_ena/`).
5. **Ubicación exacta:** `informe_reproducible_ena.pdf` p. 3 Tabla 2 (fila `P208`); `articulo_ena_ieee.tex` L136, L186, L241–244; `referencias_ena.bib` vs. copias en `reports/` e `informe_reproducible_ena/`.
6. **Descripción del problema:** Defectos menores de maquetación, estructura académica IEEE y codificación bibliográfica:
   - Colisión tipográfica visible en `informe_reproducible_ena.pdf` p. 3 Tabla 2: `"Aso-0.1804"` (el texto de `P208` invade la columna `V Cramér`).
   - Estructura atípica en `articulo_ena_ieee.tex`: `\section{Metodologías}` (plural inusual), `\subsection{Datos}` redundante dentro de `\section{Datos}`, `\subsection{Modelos Híbridos}` que no presenta ningún modelo híbrido y cita una URL de GitHub (`https://github.com/anderson-flores-unap/ena-peru-comercializacion-ml`) no verificable localmente (sin `.git`).
   - Divergencia de codificación entre `referencias_ena.bib` raíz (`15,902 B`, escapes LaTeX `D{\'\i}az`, `Per{\'u}`) y las copias en `reports/` e `informe_reproducible_ena/` (`15,849 B`, UTF-8 literal `Díaz`, `Perú`).
7. **Evidencia concreta encontrada:** Inspección visual directa de `informe_reproducible_ena.pdf` p. 3, lectura completa de `articulo_ena_ieee.tex` y comparación directa de los tres archivos `.bib`.
8. **Consecuencia técnica, estadística o documental:** Degrada la presentación editorial y obliga a mantener sincronizadas dos codificaciones distintas de la misma bibliografía.
9. **Resultados o conclusiones potencialmente afectados:** Calidad editorial de `informe_reproducible_ena.pdf` y `articulo_ena_ieee.tex`; sin impacto numérico.
10. **Qué falta para verificarlo completamente:** Verificación externa de existencia/contenido del repositorio GitHub citado en `articulo_ena_ieee.tex` L243 (fuera del alcance local).
11. **Recomendación de corrección futura, sin aplicarla:** Ajustar anchos de columna en Tabla 2 de `informe_reproducible_ena.qmd`, corregir la jerarquía de secciones en `articulo_ena_ieee.tex` (eliminando la subsección vacía `Modelos Híbridos`), y unificar `referencias_ena.bib` en UTF-8 único.

---

### Hallazgo `H2-12`
1. **Identificador único:** `H2-12`
2. **Nivel de gravedad:** **OBSERVACIÓN**
3. **Estado de verificación:** **CONFIRMADO** (descarta error de citas rotas en documentos vigentes)
4. **Archivo afectado:** `referencias_ena.bib`, `articulo_ena_ieee.tex`, `reports/reporte_ena_2015_2025.qmd` (y PDF), `informe_reproducible_ena/informe_reproducible_ena.qmd` (y PDF).
5. **Ubicación exacta:** Bloque bibliográfico completo (44 referencias) y todas las invocaciones `\cite{...}` / `@clave`.
6. **Descripción del problema (verificación de conformidad):** El cruce automatizado de claves bibliográficas confirma que los tres manuscritos vigentes citan exactamente **44 de las 44 entradas** definidas en `referencias_ena.bib`, con **0 claves faltantes**, **0 entradas huérfanas** y correspondencia temática pertinente (literatura de economía agraria peruana/desarrollo, GBDT, TreeSHAP, muestreo complejo y calibración).
7. **Evidencia concreta encontrada:** Conteo directo sobre `referencias_ena.bib` (44 llaves), `articulo_ena_ieee.tex` (44 llaves únicas, 0 faltantes, 0 sin citar), `reports/reporte_ena_2015_2025.qmd` (44/44) e `informe_reproducible_ena.qmd` (44/44), y verificación visual de las páginas 10–11 de `reporte_ena_2015_2025.pdf` y 12–14 de `informe_reproducible_ena.pdf`.
8. **Consecuencia técnica, estadística o documental:** Constituye una fortaleza real de la versión v2 frente a los `.docx` obsoletos (que sí presentaban citas fuera de tema, `H2-04`).
9. **Resultados o conclusiones potencialmente afectados:** Ninguno negativamente; se descarta el riesgo de referencias rotas o no utilizadas en los tres manuscritos vigentes.
10. **Qué falta para verificarlo completamente:** Verificación externa de que cada DOI y página citada en las 44 entradas coincida literalmente con la publicación original (no se validó cada DOI uno por uno).
11. **Recomendación de corrección futura, sin aplicarla:** Mantener esta disciplina bibliográfica al unificar los tres archivos `.bib` en uno solo y eliminar los `.docx` legacy.

---

## 6. Hallazgos confirmados y descartados

### 6.1 Re-verificación independiente de los 23 hallazgos de la primera auditoría

Todos los hallazgos registrados en `INFORME_AUDITORIA_INTEGRAL.md` (Sección 24) fueron revisados nuevamente bajo la restricción de solo lectura. **Ninguno resultó falso o exagerado**, y varios se enriquecieron con evidencia nueva en esta segunda auditoría:

| ID Aud. 1 | Gravedad | Estado en Aud. 2 | Archivo(s) y ubicación exacta | Resultado de la re-verificación independiente |
|---|---|---|---|---|
| **`C1`** | **CRÍTICO** | **CONFIRMADO** | `renv.lock`, `.Renviron`, `reports/.Renviron`, `informe_reproducible_ena/pipeline_r/` | Re-confirmado y **agravado por `H2-09`**: `renv.lock` omite `glmnet` y `xgboost`; `.Renviron` anula sync/sandbox; `pipeline_r/_targets.R` llama a `ejecutar_09_renderizar_quarto()` inexistente; y ambos PDFs finales afirman falsamente reproducibilidad garantizada. |
| **`C2`** | **CRÍTICO** | **CONFIRMADO** | `R/07_simulacion_decisiones_2025.R`, `R/08_graficos_ejecutivos_2025.R`, `shap_dependencia_y_umbrales_test2025.csv` L124–129 vs L213–218 | Re-confirmado directamente en los CSV de dependencia SHAP: `P701=1` (`+0.01603` Ex-Ante → `-0.01926` Completo) y `P801=1` (`+0.00536` → `-0.06868`). Re-confirmado que los documentos finales trasladan este artefacto a recomendaciones de política (Sección 4.4). |
| **`C3`** | **CRÍTICO** | **CONFIRMADO** | `R/04_entrenar_validar_lightgbm.R` L566–617, `R/06a_calcular_shap.R` L557 | Re-confirmado estáticamente en código: `xgb.DMatrix(data = X_train_lgb)` sin `enable_categorical = TRUE` ni `feature_types = "c"`. Impacto numérico: `NO VERIFICADA — REQUIERE EJECUCIÓN`. |
| **`C4`** | **CRÍTICO** | **CONFIRMADO** | `R/01_unificar_y_auditar_fuentes.R` L59–113, `R/02` L64–69, `R/05_evaluar_metricas_y_shap.R` L487–504 | Re-confirmado y **reforzado con nueva evidencia cruda**: la inspección de `ENA_2025_consolidado.csv` (filas 1–2) confirma que `ESTRATO` está poblado (`010134003`), y `resultado_variables_2014-2024.csv` confirma `37.61%` poblado en 2014–2024 (100% de 2023–2024). Se desechó gratuitamente la estratificación real. |
| **`A1`** | **ALTO** | **CONFIRMADO** | `R/03_particion_temporal_e_imputacion.R` L328–334, `metricas_subgrupos_test2025.csv` L346–349 | Re-confirmado y **ampliado en `H2-06`**: en `Empresa Agropecuaria` (`CODIGO=2`), `ElasticNet_Completo` (`AUC 0.8495`, `MCC 0.4376`, `Calib_Pendiente 0.6194`) es superado incluso por `ElasticNet_Ex_Ante` (`AUC 0.8601`, `MCC 0.5947`, `Calib_Pendiente 0.9649`). |
| **`A2`** | **ALTO** | **CONFIRMADO** | `R/02` L163–190, `auditoria_filtros_y_formulas_02.csv`, `Informe_Final_IEEE_ENA_2015_2025.docx` Tabla VI | Re-confirmado y **reforzado documentalmente**: el `.docx` del 16 nov prueba que en la versión anterior `P212` y `P213` sí se codificaron limpiamente (`0 = No aplica (Secano)`) y Riego por Goteo (`P213=2`) fue una señal positiva fuerte (`+0.2937` log-odds, `69.35%` venta). |
| **`A3`** | **ALTO** | **CONFIRMADO** | Raíz del workspace (`.git` ausente, `tests/` ausente, `testthat` ausente de `renv.lock`) | Re-confirmado; además `articulo_ena_ieee.tex` L243 cita una URL de GitHub sin trazabilidad Git local (`H2-11`). |
| **`A4`** | **ALTO** | **CONFIRMADO** | `data/processed/`, `models/`, `results/07_evaluacion/`, `results/08_resultados/`, `_targets/meta/meta`, `informe_reproducible_ena/pipeline_r/` | Re-confirmado y **elevado en evidencia por `H2-04`**: los dos `.docx` obsoletos del 16 nov en `results/08_resultados/` contradicen en autoría, variables, métricas y recomendaciones a todos los entregables del 23 nov. |
| **`A5`** | **ALTO** | **CONFIRMADO** | `R/04_entrenar_validar_lightgbm.R` L394–636 | Re-confirmado por lectura estática: hiperparámetros fijos en LGB/XGB, `tau*` y `early_stopping` ajustados sobre el mismo año evaluado en Rolling CV, y `Fold_2024` entrenado dos veces. |
| **`A6`** | **ALTO** | **CONFIRMADO** | `R/02b_eda_cientifico.R`, `results/04_exploracion/eda_tabla1_categoricas.csv` | Re-confirmado directamente en `eda_tabla1_categoricas.csv`: todas las pruebas $\chi^2$ sin pesos ni conglomerado sobre el total `N = 1,267,692` (incluido Test 2025) arrojan `p = 0` o `< 1e-31`. |
| **`A7`** | **ALTO** | **PARCIALMENTE VERIFICADO** (defecto `CONFIRMADO`, causa exacta de conflictos `NO VERIFICADA — REQUIERE EJECUCIÓN`) | `R/01` L69, `R/02` L86 y L209, `metricas_subgrupos_test2025.csv` L338–349 | Re-confirmado el dominio marginal extremo de `CODIGO=2` (`4,297` filas con peso `1.0` = `0.04%` del peso total) y **descubierto el mecanismo de `R/02` L86/L209 (`H2-07`)** que sobreescribe `c.FACTOR_PRODUCTOR` con `MIN()` inter-capítulos. La causa raíz detallada de los 3,290 conflictos sigue requiriendo consulta SQL. |
| **`M1`** | **MEDIO** | **CONFIRMADO** | `R/00`, `R/03`, `R/04`, `R/05`, `R/06a`–`R/08` | Re-confirmado estáticamente: métricas binarias triplicadas (`00` muerto, `04`, `05`), GLM duplicado (`03`/`04`), logger cuadruplicado (`06a`–`08`). |
| **`M2`** | **MEDIO** | **CONFIRMADO** | `R/00_config_y_utils.R` | Re-confirmado: 8/15 llaves de `RUTAS_PROYECTO`, `calcular_metricas_binarias()` y 3 vectores sin uso. |
| **`M3`** | **MEDIO** | **CONFIRMADO** | `R/06a_calcular_shap.R` L678 | Re-confirmado: Linear SHAP centra `x_bar_w` en Test 2025 y la estabilidad temporal usa modelo fijo sobre muestras de covariables. |
| **`M4`** | **MEDIO** | **CONFIRMADO** | `R/06b_generar_graficos.R` L424–432, 575, 608; `R/08_graficos_ejecutivos_2025.R` L221, 316, 349–354, 420 | Re-confirmado: subtítulos hardcodeados y bug latente en `tramo_corto()`. |
| **`M5`** | **MEDIO** | **CONFIRMADO** | `R/02` L222–224, L307–311; `auditoria_nulos_2015_2025.csv` L6; `shap_dependencia_y_umbrales_test2025.csv` L44 | Re-confirmado y **profundizado en `H2-07`**: `PRODUCCION_KG` alcanza `2.67 × 10^9 kg` global y `1.34 × 10^9 kg` en Test 2025 (`tasa_venta = 23.85%` en `Q20`), debido a filtros defectuosos en `R/02` L222–224 y falta de tope físico. |
| **`M6`** | **MEDIO** | **CONFIRMADO** | `_targets.R`, `R/02`, `R/04`, `R/05`, `R/06a`, `R/07` | Re-confirmado estáticamente (targets monolíticos, doble entrenamiento `Fold_2024`, 58 queries en loop en `02`, carga innecesaria de 943k filas en `07`). |
| **`M7`** | **MEDIO** | **CONFIRMADO** | `README.md`, `docs/documentacion_tecnica_pipeline.txt`, `R/04`, `R/05` | Re-confirmado: documentación técnica y nombres de scripts `04`/`05` obsoletos. |
| **`B1`** | **BAJO** | **CONFIRMADO** | `R/01`–`R/08` | Re-confirmado: `library()`, `Sys.setenv()` y `setDTthreads(8L)` ejecutados a nivel top-level. |
| **`B2`** | **BAJO** | **CONFIRMADO** | `R/03` L47, `R/04`, `R/06a`, `R/07` | Re-confirmado: rama muerta `arrow` y uso de `<<-`. |
| **`B3`** | **BAJO** | **CONFIRMADO** | `R/09` L12–14, `R/01` L207 | Re-confirmado: rutas absolutas Windows en `R/09` y sin escape de apóstrofe en `R/01`. |
| **`B4`** | **BAJO** | **CONFIRMADO** | `R/05`, `R/02` L643 | Re-confirmado: 72 pruebas bootstrap sin ajuste por multiplicidad (Holm/BH). |
| **`B5`** | **BAJO** | **CONFIRMADO** | `referencias_ena.bib`, `reports/referencias_ena.bib`, `informe_reproducible_ena/referencias_ena.bib` | Re-confirmado y **explicado en `H2-11`**: la diferencia de tamaño (`15,902 B` vs `15,849 B`) corresponde exactamente a escapes LaTeX de acentos en raíz vs. UTF-8 literal en `reports/` e `informe_reproducible_ena/`; las 44 entradas coinciden. |

### 6.2 Hipótesis y riesgos explícitamente DESCARTADOS por evidencia directa

Para mantener rigor e independencia (sin inflar artificialmente hallazgos), se registran los puntos que fueron comprobados y **DESCARTADOS** como problema:

1. **Referencias faltantes o entradas huérfanas en los tres manuscritos vigentes (`DESCARTADO` — ver `H2-12`):** El cruce automático confirmó **44/44 claves citadas y resueltas** sin faltantes ni huérfanas en `articulo_ena_ieee.tex`, `reports/reporte_ena_2015_2025.qmd` e `informe_reproducible_ena.qmd`. *(El problema bibliográfico grave sí existe, pero confinado a `Informe_Final_IEEE_ENA_2015_2025.docx`, `H2-04`.)*
2. **Mezcla accidental de `FACTOR_SUPERFICIE` dentro de `FACTOR_PRODUCTOR` en `R/01` (`DESCARTADO`):** La inspección de `R/01` L69 y de ambos encabezados crudos (`[1549]FACTOR_SUPERFICIE` en 2014–2024; `[92]FACTOR_SUPERFICIE` en 2025) confirma que `FACTOR_SUPERFICIE` es una columna independiente que **nunca** entra en el `COALESCE(FACTOR_PRODUCTOR, FACTOR)` de `R/01`.
3. **Diferencias interanuales como causa de los 3,290 conflictos intra-UA de `FACTOR_PRODUCTOR` (`DESCARTADO`):** Dado que `ANIO` forma parte de la clave de agrupación `GROUP BY` en `R/02` L79/L134, los 3,290 conflictos son estrictamente **intra-año** (misma UA, mismo año).
4. **Error en la cifra de Ucayali (`0.3458`) citada en `articulo_ena_ieee.tex` L312 y `reporte_ena_2015_2025.pdf` p. 5 (`DESCARTADO` como error de transcripción):** La lectura de `metricas_subgrupos_test2025.csv` L322 confirma literalmente `ROC_AUC = 0.3458` para `ElasticNet_Completo` en Ucayali (si bien revela el hallazgo sustantivo `H2-06` de colapso y pendiente de calibración negativa `-0.3379`).
5. **Dependencias circulares en `_targets.R` (`DESCARTADO`):** El grafo de 13 targets en `_targets.R` L15–168 es estrictamente acíclico.
6. **Inconsistencia aritmética de filas brutas (`6,288,812` → `6,091,850` → `1,267,692`) (`DESCARTADO`):** Verificado directamente contra `auditoria_rechazos_csv.csv` (`3,843,598 + 2,445,214 = 6,288,812`; menos `196,962` de 2014 = `6,091,850`; menos `9,682 + 4,385,180 + 429,296 = 4,824,158` = `1,267,692`).

---

## 7. Problemas cuyo impacto no se puede cuantificar sin ejecución

En estricto cumplimiento del principio de **no confundir un defecto confirmado con la magnitud numérica de su impacto** y de **no inventar diferencias entre modelos originales y corregidos**, la tabla siguiente enumera todos los defectos **CONFIRMADOS** cuyo impacto cuantitativo permanece **`NO VERIFICADA — REQUIERE EJECUCIÓN`**:

| ID(s) | Defecto confirmado | Qué impacto NO puede cuantificarse sin ejecución | Procedimiento exacto necesario para cuantificarlo (cuando se autorice ejecución) |
|---|---|---|---|
| **`C1`, `H2-09`** | `renv.lock` omite `glmnet` y `xgboost`; `pipeline_r/_targets.R` llama a `R/09` inexistente. | Si tras restaurar los paquetes faltantes el pipeline completo reproduce exactamente el hash XOR y métricas (`< 1e-12`). | Corregir `renv.lock` (`renv::snapshot()`), reparar `pipeline_r/`, ejecutar `renv::restore()` y `targets::tar_make()` en un entorno limpio aislado y comparar artefactos. |
| **`C2`** | Simulación en `R/07` sobre `LightGBM_Completo` (sesgo de mediador + causalidad inversa `P707_1` + OOD). | Cambio real en `+p.p.`, tasas de conversión y Escenarios 1–3 al evaluar intervenciones sobre `Ex-Ante` sin mediadores ni `P707_1`, o mediante *Causal Forests* (`grf`). | Re-ejecutar `R/07` sobre `LightGBM_Ex_Ante` (excluyendo `P707_1`) usando cambio esperado $\sum w_i \Delta \hat{p}_i$ con IC bootstrap por `NSEGM`, y contrastar con `grf::causal_forest()` ponderado. |
| **`C3`** | XGBoost trata 20 categóricas nominales como enteros continuos ordinales (`R/04`, `R/06a`). | Variación exacta en ROC-AUC, PR-AUC, MCC, Brier, ECE, significancia `LGB vs XGB` (`p = 0.029`) y ranking TreeSHAP de XGBoost. | Re-entrenar XGBoost en `R/04` y recalcular evaluación/SHAP en `R/05`–`R/06a` con `enable_categorical = TRUE` / `feature_types = "c"` en `xgboost 3.2.1.1`. |
| **`C4`** | Bootstrap remuestrea `LLAVE_UA` en vez de PSU `NSEGM` y omite `ESTRATO` (`R/01`, `R/05`). | Amplitud exacta de los IC 95% y nuevos p-valores pareados de las 72 pruebas de Tabla 4 y Tabla 5 (en especial `p = 0.029` de `LGB vs XGB` en MCC). | Ingestar `ESTRATO` en `R/01`, modificar `R/05` para remuestrear `NSEGM` estratificado por `ESTRATO` (`B >= 1000`) y validar SE contra `survey::svydesign()`. |
| **`A1`, `H2-06`** | `CCDD = NA` (Empresas 2024–2025) mapeado a Ayacucho en ElasticNet + mala especificación lineal en Selva/Ucayali. | Mejora en calibración/AUC/MCC de ElasticNet en `CODIGO = 2` y Selva al usar nivel `"Desconocido"` + splines/interacciones. | Re-ejecutar `R/03`–`R/05` para ElasticNet corrigiendo `CCDD = NA` y evaluando un GLM con splines naturales e interacción `P217 × PRODUCCION_KG`. |
| **`A2`** | Exclusión injustificada de `P212` (0% NA) y `P213` (100% secano determinista). | Ganancia real de discriminación, calibración y explicación SHAP en `Completo` y `Ex-Ante` al reincorporar infraestructura de riego (`27v` → `29v`). | Ejecutar experimento de ablación controlado `27v vs 29v` (codificando `P213 = 0` en secano) sobre la misma partición OOT y evaluar diferencias pareadas con bootstrap PSU. |
| **`A5`** | Ausencia de tuning en LGB/XGB y sesgo optimista en Rolling CV (`R/04`). | Magnitud del sesgo optimista en Rolling CV y ganancia potencial por búsqueda de hiperparámetros en `Ex-Ante` y `Completo`. | Re-ejecutar `R/04` congelando `tau*` del fold previo (o métricas threshold-free) y ejecutando búsqueda controlada de hiperparámetros sobre Train/Valid. |
| **`A7`, `H2-07`** | `MIN(FACTOR_PRODUCTOR)` sobreescribe `c.FACTOR_PRODUCTOR` (3,290 UAs) y outliers extremos en `PRODUCCION_KG` (`2.67 × 10^9 kg`). | Distribución real de la causa de los 3,290 conflictos, efecto sobre totales expandidos/métricas, y sensibilidad de la curva «U invertida > 6 t» tras limpiar posibles errores `1000×` de unidad. | Consultar `ENA_2015_2025.duckdb` y `ENA_2025_consolidado.csv` (`MODULO_ORIGEN`) para auditar las 3,290 UAs y los registros `PRODUCCION_KG > 100,000 kg`, y re-evaluar modelos/SHAP con datos depurados. |
| **`H2-02`** | Quiebre estructural 2022→2023 (+103% `P104`, +100% `P217`, cambio marco INEI). | Efecto del *covariate shift* sobre el desempeño prospectivo en 2025 y estabilidad de umbrales (`0.1154 ha`). | Auditar fórmulas de hectáreas pre/post-2023 en DuckDB y comparar entrenamiento completo (`2015–2023`) vs. ponderación temporal / régimen `2023+`. |
| **`H2-03`** | Discrepancias en `IPC_PERU_2015_2025` (+1.0 p.p. en 2020→2021; +0.3–0.5 p.p. en 2024→2025) y uso de IPC Lima vs. Nacional/IPM. | Desplazamiento exacto de medianas reales, umbral `S/ 1,092.30` y métricas de los modelos. | Re-ejecutar `R/02`–`R/06a` con la serie oficial BCRP `PM05217PA` corregida y análisis de sensibilidad con IPC Nacional / IPM agropecuario. |
| **`H2-10`** | Columna `[763]CONGLOME` (`3,171` filas no vacías) omitida en `R/01` y filtro `P1104_A BETWEEN 15 AND 97`. | Cuántas de las 3,171 filas pertenecen a 2015–2025 y fueron excluidas por `c.NSEGM = p.NSEGM`, y cuántas tienen edad `14` o `98–105`. | Consulta de solo lectura en streaming sobre `ENA_2014_2024.csv` filtrando `CONGLOME IS NOT NULL` y `P1104_A IN (14, 98..105)`. |

---

## 8. Matriz consolidada de hallazgos y gravedad

Se consolidan los **35 hallazgos** del proyecto (**23 heredados y re-verificados de la Auditoría 1** + **12 nuevos de la Auditoría 2**), ordenados por nivel de gravedad:

| ID | Origen | Gravedad | Estado verificación | Dimensión | Archivo(s) principal(es) | Resumen concreto del hallazgo |
|---|---|---|---|---|---|---|
| **`C1`** | Aud. 1 | **CRÍTICO** | **CONFIRMADO** | Reproducibilidad | `renv.lock`, `.Renviron`, `pipeline_r/` | `renv.lock` omite `glmnet` y `xgboost`; `.Renviron` anula sync/sandbox; `pipeline_r/_targets.R` roto (falta `R/09`). |
| **`C2`** | Aud. 1 | **CRÍTICO** | **CONFIRMADO** | Causalidad / ML | `R/07`, `R/08`, reportes | Simulación sobre `LightGBM_Completo` bloquea mediadores (invierte signo de `P701`, `P801`, `P104`), usa `P707_1` con causalidad inversa y crea perfiles OOD. |
| **`C3`** | Aud. 1 | **CRÍTICO** | **CONFIRMADO** | Modelado ML | `R/04` L566–617, `R/06a` L557 | XGBoost recibe 20 categóricas nominales como enteros continuos ordinales sin `enable_categorical = TRUE` ni `feature_types = "c"`. |
| **`C4`** | Aud. 1 | **CRÍTICO** | **CONFIRMADO** | Inferencia muestral | `R/01`, `R/02`, `R/05` L487–504 | Bootstrap por `LLAVE_UA` en vez de PSU `NSEGM` (SE subestimado ~15%) y `ESTRATO` omitido pese a estar poblado en crudo (`010134003` en 2025). |
| **`H2-01`** | **Aud. 2** | **CRÍTICO** | **CONFIRMADO** | Documentos finales | `articulo_ena_ieee.tex` L253–254, `matriz_citas_anotada.md` L218/240 | Pie de `fig1` afirma mostrar curvas ROC, PR y calibración cuando la imagen real son barras SHAP Top-12; el pipeline no genera curvas ROC/PR/calibración. |
| **`A1`** | Aud. 1 | **ALTO** | **CONFIRMADO** | Preprocesamiento ML | `R/03` L328–334, `R/04` | `CCDD = NA` (100% Empresas 2024–2025) mapeado silenciosamente a Ayacucho (`"5"`) en ElasticNet (`Calib_Pendiente = 0.6194`). |
| **`A2`** | Aud. 1 | **ALTO** | **CONFIRMADO** | Selección variables | `R/02` L163–190, `R/00` | Exclusión inconsistente de `P212` (0% NA) y `P213` (100% secano determinista), contradiciendo el tratamiento exitoso en v1 (`.docx`) y en `P214`. |
| **`A3`** | Aud. 1 | **ALTO** | **CONFIRMADO** | Ingeniería SW | Raíz proyecto | Ausencia total de repositorio Git (`.git`) y de suite de pruebas automatizadas (`tests/`, `testthat`). |
| **`A4`** | Aud. 1 | **ALTO** | **CONFIRMADO** | Gobernanza / DAG | `data/processed/`, `models/`, `results/`, `_targets/` | Convivencia de ~1.13 GB y 25+ artefactos obsoletos (16–19 nov) con resultados vigentes; `out_09_reporte` desincronizado en `_targets/meta`. |
| **`A5`** | Aud. 1 | **ALTO** | **CONFIRMADO** | Validación ML | `R/04` L394–636 | Sin tuning de hiperparámetros en LGB/XGB; sesgo optimista en Rolling CV (`tau*` y early stopping en mismo fold). |
| **`A6`** | Aud. 1 | **ALTO** | **CONFIRMADO** | Estadística EDA | `R/02b_eda_cientifico.R` | Pruebas Mann–Whitney y $\chi^2$ sin pesos muestrales ni clustering sobre 2015–2025 completo (incluido Test 2025). |
| **`A7`** | Aud. 1 | **ALTO** | **PARCIALMENTE VERIFICADO** | Muestreo / Datos | `R/01`, `R/02`, `dataset_modelo` | Peso marginal extremo de `CODIGO=2` (`0.04%–0.12%`, `SHAP=0` en 3/4 GBDT) y 3,290 UAs con conflictos intra-UA en `FACTOR_PRODUCTOR` (causa raíz requiere ejecución). |
| **`H2-02`** | **Aud. 2** | **ALTO** | **CONFIRMADO** | Datos / Temporalidad | `auditoria_anual_2015_2025.csv`, reportes | Quiebre estructural abrupto en 2023–2025 (+103% `P104`, +100% `P217`, +66% `PRODUCCION_KG`, cambio marco INEI) minimizado erróneamente como gradual/IPC. |
| **`H2-03`** | **Aud. 2** | **ALTO** | **CONFIRMADO** | Datos / Deflactor | `R/00` L129–141, `R/02` L246–250 | `IPC_PERU_2015_2025` discrepa de BCRP/INEI oficial en 2020→2021 (`+4.99%` vs `4.0%`) y 2024→2025 (`+1.80%` vs `1.5%` Lima / `1.30%` Nac.), sin documentar 2025 preliminar ni ámbito. |
| **`H2-04`** | **Aud. 2** | **ALTO** | **CONFIRMADO** | Documentos finales | `Informe_Final_IEEE...docx`, `Informe_Ejecutivo...docx` | Ambos `.docx` (16 nov, 1 autor, 29v, AUC `0.9047`, riego por goteo `64.11%`) contradicen al pipeline vigente (3 autores, 27v, AUC `0.8980`, `57.92%`) e incluyen 3 referencias fuera de dominio (`[7]`, `[9]`, `[10]`). |
| **`H2-05`** | **Aud. 2** | **ALTO** | **CONFIRMADO** | Documentos finales | `articulo_ena_ieee.tex`, `matriz_citas_anotada.md` | Pie falso en `fig3` (afirma graficar `P1001A_TOTAL` y `NUM_PARCELAS`), omisión de `fig5`, rutas rotas en `.tex`, códigos INEI erróneos (`P1102`/`P1103`), Zona Gris `[0.20, 0.445)` y scripts inexistentes en `matriz_citas_anotada.md`. |
| **`H2-06`** | **Aud. 2** | **ALTO** | **CONFIRMADO** | Subgrupos / ML | `metricas_subgrupos_test2025.csv` | `ElasticNet_Completo` rinde peor que `Ex-Ante` en Selva, 7+ departamentos (Ucayali `AUC=0.3458`, pendiente `-0.3379`) y Empresas; `LightGBM_Ex_Ante` colapsa en Loreto (`MCC = -0.0044`). |
| **`H2-07`** | **Aud. 2** | **ALTO** | **CONFIRMADO** | Ingeniería datos | `R/02` L86, L209, L222–224, L307–311 | `R/02` descarta `P219_CANT_2 = 999`, anula `P219_EQUIV_KG > 1000`, admite `PRODUCCION_KG = 2.67×10^9 kg` sin techo físico, y sobreescribe `c.FACTOR_PRODUCTOR` con `MIN()` inter-capítulos sin filtrar `RESFIN=1`. |
| **`M1`** | Aud. 1 | **MEDIO** | **CONFIRMADO** | Arquitectura código | `R/00`, `R/03`–`R/08` | Duplicación masiva (métricas ×3, GLM ×2, logger ×4, helpers gráficos ×2). |
| **`M2`** | Aud. 1 | **MEDIO** | **CONFIRMADO** | Mantenimiento | `R/00_config_y_utils.R` | Código muerto (`calcular_metricas_binarias` 82 L, 8/15 rutas y 3 vectores sin uso). |
| **`M3`** | Aud. 1 | **MEDIO** | **CONFIRMADO** | Explicabilidad | `R/06a_calcular_shap.R` L678 | Linear SHAP centrado en Test 2025 en vez de Train; estabilidad temporal con modelo fijo. |
| **`M4`** | Aud. 1 | **MEDIO** | **CONFIRMADO** | Visualización / Bugs | `R/06b`, `R/08` L349–354 | Cifras/rankings hardcodeados en subtítulos y bug latente en `tramo_corto()` (`NA` → Comercial). |
| **`M5`** | Aud. 1 | **MEDIO** | **CONFIRMADO** | Calidad de datos | `R/02`, `dataset_modelo` | Outliers extremos sin acotamiento (`2.67×10^9 kg`, `3e7 kg/ha`) y 976 filas `P217 > P104`. |
| **`M6`** | Aud. 1 | **MEDIO** | **CONFIRMADO** | Rendimiento | `_targets.R`, `R/02`, `R/04`–`R/07` | Entrenamiento duplicado `Fold_2024`, 58 queries en loop (`02`), carga de 943k filas solo para `cat_rules` (`07`), targets monolíticos. |
| **`M7`** | Aud. 1 | **MEDIO** | **CONFIRMADO** | Documentación | `README.md`, `docs/`, `R/04`, `R/05` | Documentación obsoleta (describe v1 de 6 scripts/29v) y nombres de archivo desactualizados. |
| **`H2-08`** | **Aud. 2** | **MEDIO** | **CONFIRMADO** | SHAP / Gráficos | `shap_dependencia_y_umbrales_test2025.csv`, PDFs | 3 cruces por cero en `P1001A_TOTAL` y 2 en `P104` Ex-Ante reportados como únicos; discrepancia de denominadores no explicada entre Tabla 6/Fig. 6A (`+31.95`/`+27.81`) y Fig. 7B (`+31.4`/`+19.1`). |
| **`H2-09`** | **Aud. 2** | **MEDIO** | **CONFIRMADO** | Reproducibilidad doc. | `reporte_ena_2015_2025.pdf` p. 4, `informe_reproducible_ena.pdf` p. 12, `.tex` | Afirmaciones falsas de reproducibilidad garantizada con `renv.lock` y `pipeline_r/` en ambos PDFs; conteo erróneo de módulos R («9» o «10» en vez de 12). |
| **`H2-10`** | **Aud. 2** | **MEDIO** | **CONFIRMADO** | Datos crudos / Metadatos | `ENA_2025_consolidado.csv`, `ENA_2014_2024.csv`, `R/01`, `R/02`, `docs/` | `ENA_2025_consolidado.csv` es GZIP con extensión `.csv`; `CONGLOME` (`3,171` filas) no homologado; ausencia 2021 de `P1106` sin documentar; filtro edad `[15,97]` vs texto `[14,105]`. |
| **`B1`** | Aud. 1 | **BAJO** | **CONFIRMADO** | Portabilidad / Estilo | `R/01`–`R/08` | `library()`, `Sys.setenv()` y `setDTthreads(8L)` ejecutados a nivel top-level. |
| **`B2`** | Aud. 1 | **BAJO** | **CONFIRMADO** | Limpieza código | `R/03` L47, `R/04`, `R/06a`, `R/07` | Rama muerta `arrow` y súper-asignación `<<-`. |
| **`B3`** | Aud. 1 | **BAJO** | **CONFIRMADO** | Portabilidad / Seguridad | `R/09` L12–14, `R/01` L207 | Rutas Windows hardcodeadas en `R/09` y falta de escape de apóstrofe en `R/01`. |
| **`B4`** | Aud. 1 | **BAJO** | **CONFIRMADO** | Inferencia menor | `R/05`, `R/02` L643 | Sin corrección por multiplicidad (Holm/BH) en 72 pruebas bootstrap. |
| **`B5`** | Aud. 1 | **BAJO** | **CONFIRMADO** | Mantenimiento doc. | `referencias_ena.bib` (×3) | Triplicación de `.bib` con codificaciones distintas (escapes LaTeX `15,902 B` vs UTF-8 `15,849 B`). |
| **`H2-11`** | **Aud. 2** | **BAJO** | **CONFIRMADO** | Formato IEEE / PDF | `informe_reproducible_ena.pdf` p. 3, `articulo_ena_ieee.tex` | Colisión visual `"Aso-0.1804"` en Tabla 2; secciones IEEE atípicas (`Metodologías`, `Modelos Híbridos` vacío) y enlace GitHub sin `.git` local. |
| **`H2-12`** | **Aud. 2** | **OBSERVACIÓN** | **CONFIRMADO** | Bibliografía vigente | `referencias_ena.bib`, `.tex`, `.qmd`, `.pdf` | 44/44 referencias citadas y resueltas sin errores en los tres manuscritos vigentes (fortaleza confirmada; descarta citas rotas en v2). |

---

## 9. Contraste con la primera auditoría

| Dimensión | Primera Auditoría (`INFORME_AUDITORIA_INTEGRAL.md`) | Segunda Auditoría (`INFORME_SEGUNDA_AUDITORIA_INTEGRAL.md`) |
|---|---|---|
| **Régimen de verificación** | Lectura de código/artefactos + consultas SQL de solo lectura sobre Parquet/DuckDB y cálculo de SE PSU en R. | **Solo lectura absoluta sin ejecución de R/SQL/Python**, complementada con inspección directa de PDFs, DOCX, TEX, MD, encabezados/muestras crudos y contrastación web BCRP/INEI. |
| **Hallazgos de la Aud. 1** | 23 hallazgos (`4` críticos, `7` altos, `7` medios, `5` bajos). | **23/23 re-verificados** (22 `CONFIRMADOS`, 1 `PARCIALMENTE VERIFICADO` por causa raíz de `FACTOR_PRODUCTOR` pendiente de SQL). **0 contradicciones** con Aud. 1. |
| **Nuevos hallazgos descubiertos** | — | **12 hallazgos nuevos** (`1` CRÍTICO `H2-01`, `6` ALTOS `H2-02`–`H2-07`, `3` MEDIOS `H2-08`–`H2-10`, `1` BAJO `H2-11`, `1` OBSERVACIÓN `H2-12`). |
| **Cierre de los 6 puntos de Sec. 27** | Todos abiertos como `NO VERIFICADO`. | **2 cerrados completamente** (`3.3 IPC` y `3.4 Documentos finales`); **4 avanzados sustancialmente a `PARCIALMENTE VERIFICADO`** con defectos estructurales confirmados y fronteras exactas de lo que exige ejecución (`3.1`, `3.2`, `3.5`, `3.6`). |
| **Principales aportes diferenciales** | Identificó `renv.lock` roto, sesgo causal de `R/07`, categóricas ordinales en XGBoost, bootstrap UA vs PSU y bug `CCDD=NA` → Ayacucho. | Destapó: (1) pies de figura falsos en `.tex`/`matriz_citas` (`fig1` y `fig3`); (2) discrepancias reales del IPC en 2020→2021 y 2024→2025; (3) quiebre estructural +103%/+100% en 2023–2025; (4) incompatibilidad total y 3 citas fuera de dominio en los `.docx`; (5) colapso de `ElasticNet_Completo` vs `Ex-Ante` en Selva/Ucayali/Empresas y de `LightGBM_Ex_Ante` en Loreto (`MCC=-0.0044`); (6) errores SQL específicos en `R/02` (`P219_CANT_2 >= 999`, `MIN(FACTOR_PRODUCTOR)` sobre 21 capítulos); (7) GZIP camuflado como `.csv` en 2025 con `ESTRATO` real poblado (`010134003`); y (8) múltiples cruces SHAP e inconsistencia de denominadores Fig. 6 vs Fig. 7. |

---

## 10. Aspectos que continúan sin verificarse

Bajo la restricción absoluta de solo lectura, los siguientes **8 aspectos** continúan clasificados como **`NO VERIFICADA — REQUIERE EJECUCIÓN`** (o verificación externa):

1. **Ejecución completa *end-to-end* de `renv::restore()` + `targets::tar_make()` (`NO VERIFICADA — REQUIERE EJECUCIÓN`):** Requiere reparar `renv.lock`, ejecutar el pipeline en un entorno limpio aislado y verificar convergencia numérica (`< 1e-12`) y hash XOR.
2. **Inspección fila a fila de los 6,288,812 registros crudos en `ENA_2014_2024.csv` y `ENA_2025_consolidado.csv` (`NO VERIFICADA — REQUIERE EJECUCIÓN`):** Solo se leyeron encabezados, primeras 2–3 filas y diccionarios; falta auditar duplicados exactos, años exactos de los `3,171` registros con `[763]CONGLOME` no vacío y registros con `P1104_A = 14` o `> 97`.
3. **Causa raíz desagregada de los 3,290 conflictos intra-UA de `FACTOR_PRODUCTOR` y 13 conflictos de `CODIGO` (`NO VERIFICADA — REQUIERE EJECUCIÓN`):** Falta ejecutar consultas sobre `ENA_2015_2025.duckdb` y `ENA_2025_consolidado.csv` (ingiriendo `MODULO_ORIGEN`) para cuantificar cuántos conflictos provienen de diferencias legítimas por capítulo, redondeo `F12.5`/`F8.2`, filas `RESFIN != 1` o errores de consolidación previa.
4. **Origen exacto del quiebre 2022→2023 en `P104_SUP_ha` (+103%) y `P217_SUP_ha` (+100%) (`NO VERIFICADA — REQUIERE EJECUCIÓN`):** Falta contrastar por año en DuckDB si el salto proviene exclusivamente del nuevo marco muestral del INEI o de un cambio en las ramas de reconstrucción de hectáreas en `R/02` L93–99 y L217–220.
5. **Auditoría de los registros extremos de `PRODUCCION_KG` (hasta `2.67 × 10^9 kg`) y `P1001A_TOTAL` (`S/ 232.6 M`) (`NO VERIFICADA — REQUIERE EJECUCIÓN`):** Falta cruzar `P204_COD`, `P219_UM`, `P219_CANT_1`, `P219_EQUIV_KG` y `P217_SUP_ha` para distinguir forrajes voluminosos reales de errores `1000×` de captura.
6. **Cuantificación numérica de impacto de todas las correcciones de modelado e inferencia (`NO VERIFICADA — REQUIERE EJECUCIÓN`):** Impacto exacto sobre AUC, PR-AUC, MCC, Brier, ECE, SHAP e IC 95% al corregir: XGBoost categórico (`C3`), bootstrap por `NSEGM` + `ESTRATO` (`C4`), reincorporación de `P212`/`P213` (`A2`), `CCDD = NA` + splines en ElasticNet (`A1`/`H2-06`), IPC corregido (`H2-03`), y rediseño causal/Ex-Ante de `R/07` (`C2`).
7. **Compilación LaTeX de `articulo_ena_ieee.tex` (`NO VERIFICADA — REQUIERE EJECUCIÓN`):** Se comprobó estáticamente que las rutas `\includegraphics{fig1_...png}` fallarán desde la raíz sin `\graphicspath`, pero no se invocó `pdflatex`/`bibtex`.
8. **Verificación externa de DOIs individuales y del repositorio GitHub (`NO VERIFICADO`):** Se verificó que las 44 claves de `referencias_ena.bib` coinciden 100% con los tres manuscritos vigentes, pero no se resolvió externamente cada DOI ni la URL `https://github.com/anderson-flores-unap/ena-peru-comercializacion-ml` (`articulo_ena_ieee.tex` L243).

---

## 11. Recomendaciones priorizadas (sin aplicar cambios)

### Prioridad 0 — Bloqueadores inmediatos antes de cualquier publicación o entrega (Editorial + Reproducibilidad)

1. **Corregir las falsedades documentales y retirar artefactos obsoletos (`H2-01`, `H2-04`, `H2-05`, `H2-09`, `A4`):**
   - Corregir los pies de `fig1` y `fig3`, incorporar `fig5` y fijar `\graphicspath` en `articulo_ena_ieee.tex`; corregir códigos INEI, Zona Gris (`[0.15, 0.445)`) y nombres de scripts en `matriz_citas_anotada.md`.
   - Retirar `Informe_Final_IEEE_ENA_2015_2025.docx`, `Informe_Ejecutivo_Decisiones_ENA_2025.docx`, `results/07_evaluacion/` y los `1.13 GB` de artefactos del 16–19 nov hacia un archivo histórico separado.
   - Corregir las afirmaciones de reproducibilidad en Tabla 3 de `reporte_ena_2015_2025.qmd` y Sección 7 de `informe_reproducible_ena.qmd` junto con el conteo real de 12 módulos R.
2. **Reparar reproducibilidad real e inicializar control de versiones (`C1`, `A3`):**
   - Reactivar sandbox y sync en `.Renviron`, ejecutar `renv::snapshot()` incorporando `glmnet`, `xgboost`, `scales`, `survey` y `testthat`, inicializar Git (`.git`), y corregir o autogenerar `informe_reproducible_ena/pipeline_r/`.

### Prioridad 1 — Correcciones científicas y estadísticas obligatorias (requieren re-ejecución controlada)

3. **Rediseñar la inferencia prescriptiva/contrafactual (`C2`, `H2-08`):**
   - Eliminar el uso de `LightGBM_Completo` (y de `P707_1`) para evaluar palancas de política pública. Migrar a sensibilidad sobre `Ex-Ante` sin mediadores con suma esperada $\sum w_i \Delta \hat{p}_i$ e IC bootstrap, o a estimación causal formal (*Causal Forests* con `grf` ponderado por `FACTOR_PRODUCTOR` y agrupado por `NSEGM`), homogeneizando denominadores entre tablas y gráficos.
4. **Corregir la representación categórica en XGBoost (`C3`):**
   - Activar `enable_categorical = TRUE` / `feature_types = "c"` en `R/04`, `R/05` y `R/06a` para que la comparación `LightGBM vs XGBoost` y sus SHAP sean metodológicamente válidos.
5. **Corregir inferencia de diseño muestral complejo (`C4`, `A6`):**
   - Ingestar `ESTRATO` (y `MODULO_ORIGEN`) en `R/01`, ejecutar el bootstrap en `R/05` remuestreando `NSEGM` dentro de `ESTRATO`, validar SE contra `survey::svydesign()`, y restringir las pruebas EDA de `R/02b` a Train con diseño muestral.
6. **Depurar ingeniería de datos, IPC y quiebre 2023 (`H2-02`, `H2-03`, `H2-07`, `H2-10`, `A2`):**
   - Auditar los 3,290 conflictos de `FACTOR_PRODUCTOR` y usar `c.FACTOR_PRODUCTOR` (Cap. 200AB) en `R/02`; corregir `P219_CANT_2 > 999.0` y auditar los valores extremos de `PRODUCCION_KG` (`2.67 × 10^9 kg`) y el salto 2022→2023; corregir `IPC_PERU_2015_2025` contra BCRP `PM05217PA` (2020→2021 y 2024→2025) en un CSV versionado; auditar `CONGLOME` (`3,171` filas) y unificar el filtro de edad; y realizar ablación formal reincorporando `P212`/`P213`.
7. **Corregir subgrupos críticos y especificación del referente lineal (`A1`, `H2-06`, `A5`):**
   - Corregir `CCDD = NA` → `"Desconocido"` en `ElasticNet`, incorporar splines/interacciones como referente paramétrico justo, evaluar recalibración/umbrales regionales para evitar el colapso de `LightGBM_Ex_Ante` en Loreto (`MCC = -0.0044`), y eliminar el sesgo optimista de Rolling CV + tuning acotado en `R/04`.

### Prioridad 2 — Mejoras de ingeniería, mantenibilidad y calidad editorial

8. **Refactorizar arquitectura modular y pruebas unitarias (`M1`–`M7`, `B1`–`B5`, `H2-11`):**
   - Consolidar `utils_metrics.R`, `utils_preprocess.R` y `utils_io.R`; eliminar código muerto en `R/00`; corregir `tramo_corto()` y eliminar hardcoding en `R/06b`/`R/08`; añadir pruebas `testthat`; corregir el desbordamiento `"Aso-0.1804"` en Tabla 2 de `informe_reproducible_ena.qmd` y unificar `referencias_ena.bib` en UTF-8.

---

## 12. Conclusión general sobre la confiabilidad técnica, estadística y documental del proyecto

Integrando ambas auditorías con rigor e independencia, el estado actual del proyecto ENA 2015–2025 puede calificarse en tres dimensiones diferenciadas:

1. **Confiabilidad técnica y de ingeniería — BAJA-MEDIA (NO reproducible en su estado actual):**
   Aunque el núcleo de procesamiento *out-of-core* con DuckDB sobre 12.6 GB de microdatos y la separación *Out-of-Time* para `Test 2025` muestran buena ingeniería base, el proyecto **no es reproducible desde cero** (`renv.lock` incompleto, `.Renviron` permisivo, `pipeline_r/_targets.R` roto, `out_09_reporte` desincronizado, sin Git, sin `testthat`, con `1.13 GB` de artefactos legacy mezclados y defectos concretos en `R/02` sobre `FACTOR_PRODUCTOR`, `ESTRATO` y `P219`).
2. **Confiabilidad estadística y científica — MEDIA-BAJA para inferencia/política; MEDIA para predicción pura:**
   La discriminación predictiva global de `LightGBM_Completo` (`ROC-AUC = 0.8980`) sobre `Test 2025` se apoya en una partición temporal limpia (sin fuga de Test 2025), pero **cuatro defectos críticos y tres altos comprometen las conclusiones sustantivas**: (i) la inferencia prescriptiva de `R/07` sobre `LightGBM_Completo` es metodológicamente inválida para concluir ineficacia de `P701`/`P704`/`P801` o atribuir causalidad a `P707_1`/`P214`; (ii) la comparación `LightGBM vs XGBoost` está viciada por codificar categóricas como ordinales en XGBoost; (iii) los IC 95% y p-valores subestiman la varianza real (~15%) por remuestrear UAs sin `ESTRATO` en vez de PSUs `NSEGM`; y (iv) el quiebre estructural de 2023 (+103%/+100%), las discrepancias del IPC, los outliers sin techo físico en `PRODUCCION_KG` (`2.67 × 10^9 kg`) y el colapso de `LightGBM_Ex_Ante` en Loreto (`MCC = -0.0044`) requieren corrección y análisis explícito antes de respaldar decisiones de política pública en MIDAGRI/PP 0121.
3. **Confiabilidad documental — BAJA en el conjunto de entregables actuales:**
   Mientras el informe Quarto `reports/reporte_ena_2015_2025.pdf` es internamente mucho más coherente (44/44 citas válidas, pies de figuras correctos), el ecosistema documental completo presenta **contradicciones graves inaceptables para publicación o entrega institucional**: pies de figura falsos en `articulo_ena_ieee.tex` (`fig1` y `fig3`) y `matriz_citas_anotada.md`, afirmaciones falsas de reproducibilidad en ambos PDFs, colisión tipográfica en `informe_reproducible_ena.pdf`, y dos informes `.docx` vigentes en `results/08_resultados/` que reportan resultados de otro pipeline obsoleto e incluyen referencias ajenas al dominio agrario.

**Veredicto final:** El proyecto **no debe publicarse, enviarse a revisión por pares IEEE ni utilizarse para recomendar reasignación presupuestal en el PP 0121 en su estado actual**. Sin embargo, cuenta con una base técnica rescatable: ejecutando secuencialmente las correcciones de **Prioridad 0 y Prioridad 1** —seguidas de una corrida limpia verificada de `targets::tar_make()` y de las comprobaciones pendientes listadas en la Sección 10— el proyecto puede alcanzar un estándar técnico, estadístico y documental verdaderamente sólido y auditable.
