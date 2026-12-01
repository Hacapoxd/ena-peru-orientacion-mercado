# CONTEXTO DEL PROYECTO — Paper ENA Perú 2015–2025
 
> **Para qué sirve este archivo:** resume todo lo trabajado y decidido en los chats de planificación (28–30 nov 2026), para que cualquier chat nuevo dentro de este proyecto continúe sin repetir trabajo.
> **Última actualización:** 2026-11-30.
> **Documento complementario obligatorio:** `DECISIONES_VARIABLES_ENA.md` (v1.1). Es la especificación oficial de población y variables, y prevalece sobre este resumen si hay diferencias.
 
---
 
## 1. Qué es el proyecto
 
- **Objetivo:** artículo científico de ciencia de datos, que será publicado, con microdatos de la **Encuesta Nacional Agropecuaria (ENA) del INEI**.
- **Tema:** predecir la **orientación al mercado** de cada cultivo cosechado (vende / no vende), derivada de `P220`.
- **Modelos:** 3 familias (**LightGBM, XGBoost, ElasticNet**) en 2 escenarios: **Ex-Ante** (modelo principal) y **Completo** (comparativo).
- **Autores registrados en los informes del proyecto:** Anderson Brian Flores Suaña, Harrison Capia Tintaya y Danny Christian Lopez Pajsi (FINESI – Universidad Nacional del Altiplano de Puno).
- **Tipo de estudio:** **predictivo**. No se harán afirmaciones causales.
- **Requisito del curso o del paper:** más de 15 variables entre objetivo y predictoras (se cumple).
---
 
## 2. Requisitos y reglas del usuario
 
1. **Solo R.** Python únicamente se toleró para diagnósticos puntuales; nada del proyecto final puede depender de Python.
2. El código debe ser **reproducible, robusto, escalable, modular, mantenible y eficiente**.
3. **Usar paquetes y funciones existentes** siempre que haya uno bueno; escribir a mano solo lo que no existe.
4. **Cero redundancia de código**, dentro de un script y entre scripts.
5. Funciones cortas (**~80–100 líneas máximo**) y ningún archivo de más de ~300 líneas. Los scripts actuales superan las 700 líneas, y eso es lo que se quiere corregir.
6. **Gráficos:** cada gráfico en **su propia imagen**, nunca paneles agrupados, y **una misma paleta** para todos. Recomendación: Okabe-Ito o viridis; el color exacto está pendiente.
7. **Forma de trabajo:** paso a paso, cada decisión aprobada por el usuario antes de avanzar. Respuestas **breves, claras y honestas**, en español sencillo.
---
 
## 3. Cómo se trabaja
 
| Rol | Herramienta | Qué hace |
|---|---|---|
| Planificar, revisar y decidir | **Claude** (este proyecto) | Analiza, propone, escribe prompts y revisa los resultados |
| Ejecutar en la computadora | **Antigravity Pro** en VS Code (modelo **Gemini 4 Neon**, esfuerzo **Extra High**) | Lee archivos locales, ejecuta R y DuckDB y devuelve un informe `.md` |
| Aprobar | **Usuario** | Decide sí/no en cada punto |
 
**Reglas para los prompts de Antigravity:**
- Diagnósticos en **solo lectura**: scripts en `diagnosticos/`, salidas en `diagnosticos/salidas/`, DuckDB con `read_only = TRUE` y `memory_limit='3GB'`.
- No ejecutar `tar_make()` ni modificar `R/`, `data/`, `models/` o `results/` hasta que se apruebe la reconstrucción.
- Exigir evidencia (salida real de R o cita literal con archivo y página) y separar **HECHO** de **INTERPRETACIÓN**.
- **No creer a ciegas a Antigravity:** sus auditorías iniciales pasaron por alto errores, como el significado de `P219_EQUIV_KG` y el uso de `ANIO` como predictora.
**Entorno:** Windows, R 4.6.1, VS Code con la extensión de R, `renv`, `targets`, DuckDB, Quarto. Equipo con 16 GB de RAM y 12 núcleos. Existe una carpeta `Rlibs` (librería local; su relación con `.Renviron` y `renv` está **pendiente de verificar**).
 
---
 
## 4. Estado del proyecto ANTES de reconstruir (situación actual del código)
 
- **Datos crudos:** `data/raw/ENA_2014_2024.csv` (12.6 GB; 3,843,598 filas; 1,679 columnas) y `data/raw/ENA_2025_consolidado.csv` (en realidad GZIP; 2,445,214 filas; 1,333 columnas). Total: 6,288,812 filas, con varios módulos (capítulos) apilados por fila. **El año 2020 no existe.**
- **Pipeline actual:** `_targets.R` + 12 scripts `R/00`–`R/09` (~6,856 líneas). Scripts más largos: `R/02` (744), `R/04` (897), `R/05` (754) y `R/06a` (913).
- **Dataset actual:** `data/processed/dataset_modelo_2015_2025.parquet`, con 1,267,692 filas-cultivo (incluye empresas y no aplica las decisiones nuevas).
- **El pipeline actual NO se ha modificado todavía.** Todo lo hecho hasta ahora fue diagnóstico en solo lectura.
---
 
## 5. Auditorías previas (hechas por Antigravity)
 
Documentos existentes en `auditorias/`: `INFORME_AUDITORIA_INTEGRAL.md`, `INFORME_SEGUNDA_AUDITORIA_INTEGRAL.md`, `PLAN_ARQUITECTURA_Y_MATRIZ_TRAZABILIDAD.md`, más `INFORME_INICIAL_ESTRUCTURA_PROYECTO.md` en la raíz. Consolidan **35 hallazgos** (5 críticos, 13 altos, 10 medios, 6 bajos y 1 observación positiva).
 
**Valoración acordada en el chat:** los hallazgos son mayormente correctos, pero el plan de 8 fases es demasiado grande para un paper y debe recortarse. Además, las auditorías **no evaluaron si las variables tenían sentido científico**; por eso se hizo el Paso 1.
 
**Hallazgos de las auditorías que siguen vigentes para la reconstrucción** (afectan sobre todo a `R/03`–`R/09`):
1. `renv.lock` no incluye `glmnet` ni `xgboost`, y `.Renviron` desactiva los controles de `renv`. No hay Git ni tests.
2. **XGBoost** recibe las categóricas como números ordinales: falta `enable_categorical = TRUE`.
3. El **bootstrap** remuestrea por `LLAVE_UA` en vez de por UPM, lo que subestima los intervalos de confianza (~15% según la auditoría; cifra no verificada de forma independiente).
4. **Sin tuning** de hiperparámetros en LightGBM/XGBoost, y sesgo optimista en el Rolling CV (umbral y early stopping ajustados en el mismo fold).
5. El **EDA** incluye Test 2025 y usa pruebas sin pesos ni conglomerados (p-valores triviales).
6. **Código duplicado:** métricas ×3, preprocesamiento GLM ×2, logger ×4, entre otros.
7. ~1.13 GB de **artefactos viejos** mezclados con los actuales.
8. **Documentos con errores:** pies de figura falsos en `articulo_ena_ieee.tex` (fig1 y fig3); dos `.docx` obsoletos en `results/08_resultados/` con 3 referencias ajenas al tema.
9. La simulación "contrafactual" de `R/07` tiene sesgo causal. **Decisión: se elimina** (ver Sección 8).
---
 
## 6. PASO 1 — Definición de variables: ✅ COMPLETADO
 
Se hicieron 4 diagnósticos con Antigravity, todos en solo lectura y guardados en `diagnosticos/`:
 
| Informe | Qué verificó | Conclusión principal |
|---|---|---|
| `INFORME_REVISION_VARIABLES.md` | Las 32 variables originales, año por año, en datos y diccionarios | `P208` NO es riego (es conducción espacial); `P219_EQUIV_KG` NO es producción (es kg por unidad de medida); `P212`/`P213` están limpias; las 429,296 filas descartadas eran la subtabla de pastos `CAP200A`; quiebre de 2023 por cambio de marco muestral |
| `INFORME_VERIFICACION_PIPELINE.md` | Si `R/01`–`R/02` construyen bien cada variable | Bugs reales: peso 2021, topes de `P219`, mezcla `P1202` en 2015, `P1215A_1`. Correctos: `NUM_PARCELAS`, titular `P1102=1`, `P236`/`P238`/`P240`, uniones 2021 |
| `INFORME_CUESTIONARIOS_FICHAS.md` | Texto oficial de los cuestionarios PN (2018 piloto, 2021–2025) y fichas técnicas (2015, 2022–2024) | Hasta 2022 la población era PN ≤ 50 ha; desde 2023 el INEI quitó ese tope y cambió al marco de áreas MIDAGRI; `P104` pasó a "actualmente" en 2023 |
| `INFORME_FILTRO_50HA_Y_P146.md` | Variable para el corte de 50 ha y uso de `P146`/`P145` | El corte se hace con **superficie agrícola cultivada (C09)**, no con `P104`; `P146` es solo la superficie de parcelas adicionales; **con pesos, el salto de 2023 en superficie cosechada desaparece** |
 
**Errores de juicio corregidos durante el chat** (para no repetirlos):
- Se sospechó un bug en `NUM_PARCELAS` y en las uniones de 2021: **ambos estaban bien**.
- Se supuso que `P146` era la superficie total de 12 meses: **es solo la de parcelas adicionales**.
### 6.1 Decisiones aprobadas (detalle completo en `DECISIONES_VARIABLES_ENA.md` v1.1)
 
- **Población:** persona natural (`CODIGO = 1`) con **≤ 50 ha de superficie agrícola cultivada**, `RESFIN = 1`, años 2015–2019 y 2021–2025, solo cultivos de `CAP200AB`.
- **Objetivo:** `ORIENTACION_MERCADO = 1` si `P220_1_CANT_1 > 0`, `P220_1_CANT_2 > 0` o `P220_1_VAL > 0`.
- **Modelo Ex-Ante (24):** `P104_SUP_ha`, `NUM_PARCELAS`, `P111_1` (a nivel UA), `P204_TIPO`, `P208`, `P212`, `P213`, `P214`, `P236`, `P238`, `P240`, `P301A_3`, `P701`, `P704`, `P801`, `P901`, `P905`, `P1103`, `P1104_A`, `P1105`, `P1106`, `P101`, `REGION`, `CCDD`.
- **Modelo Completo (+4):** `P217_SUP_ha`, `PRODUCCION_KG`, `P1001A_TOTAL`, `P707_1`.
- **Fuera de X:** `ESTRATO`, `ANIO`, `CODIGO`, `P1206`, `P219_EQUIV_KG`.
- **2023–2025:** usar `P104 + P146` y `P102 + P145`.
- **Partición:** Train 2015–2023 / Valid 2024 / Test 2025, más un **análisis de sensibilidad** entrenando solo con 2023.
- **Deflactor:** IPC Nacional INEI.
- **`PRODUCCION_KG`:** sin topes arbitrarios; validación por rendimiento (kg/ha) **por cultivo**, con el umbral a definir con los datos.
- **Pesos:** tomados de la fila del cultivo; métricas siempre ponderadas; UPM = `CONGLOMERADO` (2015–2022) / `NSEGM` (2023–2025). `ESTRATO` no es armonizable y no se usa.
- **15 correcciones obligatorias** a `R/01`–`R/02`: listadas en la Sección 8 de `DECISIONES_VARIABLES_ENA.md`.
---
 
## 7. Documentos oficiales del INEI disponibles (`data/raw/`)
 
- **Cuestionarios PN:** 2018 (solo "I Prueba Piloto"), 2021, 2022, 2023, 2024 y 2025.
- **Fichas técnicas:** 2015, 2022, 2023 y 2024.
- **Faltan:** cuestionarios 2015–2017 y 2019; fichas 2016–2021 y 2025; cuestionario definitivo 2018 (opcional, solo para el anexo).
- **Fuente citable del cambio de marco en 2023:** publicación INEI "Productores Agropecuarios – Principales Resultados de la ENA 2018, 2019, 2022 y 2023" (https://www.inei.gob.pe/media/MenuRecursivo/publicaciones_digitales/Est/Lib1980/libro.pdf).
---
 
## 8. PASO 2 — Arquitectura: ✅ APROBADA (2026-11-30)
 
**Decisiones previas aprobadas:**
| Tema | Decisión |
|---|---|
| Simulación de políticas (`R/07`) | **Se elimina.** El paper es 100% predictivo |
| Paper IEEE | Se escribe en **Quarto con plantilla IEEE** (un solo `.qmd` → PDF), con cifras leídas de los resultados. El `.tex` viejo se descarta |
| Informe de reproducibilidad | **Obligatorio y breve** (2–3 páginas), generado automáticamente por el pipeline |
| Git | Repositorio en el GitHub del usuario. Trabaja solo; coautores quizá con cambios menores |
| Paquetes | Aprobados todos los útiles: `testthat`, `survey`, `patchwork`, `shapviz`, `recipes`, `yardstick`, `checkmate`/`pointblank`, `logger`, `lintr`, entre otros |
| Archivos viejos (~1.1 GB) | **Se borran**, pero después de `git init` y un primer commit |
| Fecha límite | Ninguna fija; priorizar hacerlo bien |
| Gráficos | Uno por imagen y una sola paleta, definida una vez en `R/utils_viz.R` |
 
### 8.1 Estructura de carpetas aprobada
 
```
ENA_paper/
├── _targets.R            # solo arma el DAG
├── config/               # config.yml, variables.yml (28 vars + ref. DECISIONES), ipc_peru_2015_2025.csv
├── sql/                  # SQL de armonización en archivos .sql (01_llave_ua … 05_titular_y_ua)
├── R/
│   ├── utils_io.R  utils_validacion.R  utils_metricas.R  utils_prepro.R  utils_viz.R
│   ├── 10_ingesta.R  11_armonizar.R  12_poblacion.R
│   ├── 20_particion.R
│   ├── 30_eda.R
│   ├── 40_modelos.R  41_tuning.R  42_evaluacion.R  43_sensibilidad.R
│   ├── 50_shap.R
│   └── 60_figuras_tablas.R
├── tests/testthat/       # un test por cada una de las 15 correcciones + utils
├── paper/                # paper.qmd (IEEE), refs.bib
├── reporte/              # reproducibilidad.qmd (2–3 páginas)
├── docs/                 # DECISIONES_VARIABLES_ENA.md, trazabilidad.csv
├── diagnosticos/         # congelado, solo histórico
├── results/<NN_script>/  # tablas/ (.csv), figuras/ (.png), validacion/ (.html)
├── models/               # modelos entrenados
├── data/raw  data/processed (incluye el .duckdb)   # fuera de Git
└── renv.lock  .lintr  .gitignore  README.md
```
 
- **Numeración por decenas:** decena = etapa (10 datos, 20 partición, 30 EDA, 40 modelos, 50 SHAP, 60 figuras); unidad = paso. Permite insertar scripts sin renumerar carpetas, figuras ni referencias del paper. El orden de ejecución lo define el DAG, no el número.
- **Salidas:** cada script escribe en `results/<su número>_<nombre>/`; los archivos llevan el número del script (ej. `fig_30_02_….png`). Cada archivo es un target (`format = "file"`). El paper solo lee de `results/`.
- **DuckDB:** el `.duckdb` vive en `data/processed/`; solo lo escribe `10_ingesta.R`, el resto lo abre `read_only`.
- **Librería de R:** `renv` será la **única** librería (`renv/library/`), incluidos `languageserver` y `httpgd` para VS Code. `Rlibs` queda fuera de Git y se elimina solo tras verificar su contenido y que `renv` funcione.
### 8.2 DAG de `targets`
 
```
csv_crudos (file) → duckdb_ena → tablas_armonizadas → dataset_modelo (parquet + validación)
   → particion ─┬→ eda_train → figuras_eda
                ├→ [tar_map: 2 escenarios × 3 modelos = 6] tuning → ajuste_final → pred_test_2025 → métricas + IC bootstrap UPM
                ├→ [tar_map: sensibilidad 2023 × 3 modelos]
                └→ shap (mejor Ex-Ante) → figuras_shap
   → tablas_y_figuras → paper.qmd + reproducibilidad.qmd (tar_quarto)
```
 
### 8.3 Trazabilidad
 
1. Comentarios en el código con la referencia (`# DEC §2.1-F4`, `# CORR-03`).
2. `config/variables.yml`: cada variable tiene el campo `decision:`.
3. Un test por corrección, y un test que verifica que ninguna corrección quede sin test.
4. `docs/trazabilidad.csv`: corrección → función → .sql → test → target.
5. Commits con formato `fix(CORR-06): …`.
6. Reporte de reproducibilidad automático: `sessionInfo`, `renv`, semillas, hash de los datos crudos y resultado de las validaciones.
**Propuestas a confirmar en la etapa de modelado:** Rolling CV dentro de Train (≤ t → t+1 para 2019, 2021, 2022, 2023) con early stopping en un sub-split interno; Valid 2024 solo para el ajuste final y el umbral.
 
---
 
## 9. Pendiente (en orden)
 
1. **Paso 3a (siguiente):** diagnóstico en solo lectura del entorno (`Rlibs`, `.Renviron`, `.Rprofile`, `renv.lock`, paquetes, Git, archivos grandes e inventario de artefactos viejos). Con su resultado se proponen los comandos exactos del Paso 3b.
2. **Paso 3b:** `git init` + primer commit → borrar artefactos viejos → reparar `renv.lock`/`.Renviron` → crear la estructura aprobada → reconstruir la ingesta y la armonización con las 15 correcciones → definir la regla de rendimiento con los datos (actualizar `DECISIONES_VARIABLES_ENA.md` a v1.2) → crear `config/ipc_peru_2015_2025.csv` con el IPC Nacional INEI.
3. **Modelado:** XGBoost con categóricas nativas, tuning acotado, Rolling CV sin sesgo, normalización de pesos por año (pendiente de decidir), bootstrap por UPM, sensibilidad 2023→2025 y diagnóstico de subgrupos (Loreto y Ucayali fallaban en la versión anterior).
4. **EDA:** solo con Train, ponderado y con `survey`.
5. **SHAP y figuras:** una imagen por gráfico, paleta única y sin cifras escritas a mano.
6. **Paper en Quarto IEEE** e **informe breve de reproducibilidad**.
7. **Opcional:** cuestionario definitivo 2018 y elegir el color exacto de la paleta.
 