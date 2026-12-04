# CONTEXTO DEL PROYECTO — Paper ENA Perú 2015–2025

> **Para qué sirve este archivo:** resume todo lo trabajado y decidido en los chats de planificación (28 nov – 4 dic 2026), para que cualquier chat nuevo dentro de este proyecto continúe sin repetir trabajo.
> **Última actualización:** 2026-12-04. **Para retomar, leer primero la Sección 0.**
> **Documento complementario obligatorio:** `docs/DECISIONES_VARIABLES_ENA.md` (**v1.1.1**). Es la especificación oficial de población y variables, y prevalece sobre este resumen si hay diferencias.
> **Copias:** la versión oficial está en `docs/` del proyecto local. La copia en Claude debe mantenerse igual. El usuario reemplazó ambos archivos en `docs/` el 2–3 dic 2026. **Esta actualización del 4 dic está solo en la copia de Claude: falta copiarla a `docs/` local.**

---

## 0. DÓNDE NOS QUEDAMOS (4 dic 2026)

| Paso | Estado |
|---|---|
| 1 Variables · 2 Arquitectura · 3 Entorno y Git | ✅ Completados |
| 4.1 Base (config y utils) | ✅ Commit `c5e8593` |
| 4.2-A y 4.2-B diagnósticos | ✅ Revisados |
| 4.2 `10_ingesta` | 🟡 Hecho (commits `019d5ce`, `85ad837`); revisado, **falta cerrar la verificación** |
| 4.2-C verificación de la ingesta | 🟡 Prompt entregado; el usuario indica que ya tiene el reporte. **Claude todavía NO lo ha visto ni revisado** |
| 4.3 en adelante | ⬜ No iniciado |

**Siguiente acción:** el usuario adjunta `INFORME_PASO4_2C.md` → Claude lo revisa con los criterios de la Sección 10.2 → si pasa, marcar 4.2 ✅ y preparar el 4.3 (requiere aprobación sí/no).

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
5. Funciones cortas (**~80–100 líneas máximo**) y ningún archivo de más de ~300 líneas.
6. **Gráficos:** cada gráfico en **su propia imagen**, nunca paneles agrupados, y **una misma paleta** para todos (Okabe-Ito o viridis; el color exacto está pendiente).
7. **Forma de trabajo:** paso a paso, cada decisión aprobada por el usuario antes de avanzar. Respuestas **breves, claras y honestas**, en español sencillo.
8. **Lo que no se usará y no sirve se borra sin respaldo previo** (decisión del usuario, 1 dic 2026).
9. **Respaldo:** los datos crudos (`data/raw/`) están respaldados en Drive. No se vuelve a mencionar el tema del respaldo.
10. **Claude revisa cada prompt contra el estado real de Git y de los archivos ANTES de entregarlo** (en el Paso 4.1 entregó un prompt con un control mal planteado y una verificación de un campo que nunca pidió crear).
11. **Claude lee este contexto completo antes de decir en qué quedó el trabajo** (el 3 dic dio como pendientes dos cosas ya hechas).

---

## 3. Cómo se trabaja

| Rol | Herramienta | Qué hace |
|---|---|---|
| Planificar, revisar y decidir | **Claude** (este proyecto) | Analiza, propone, escribe prompts y revisa los resultados |
| Ejecutar en la computadora | **Antigravity Pro** en VS Code (modelo **Gemini 4 Neon**, esfuerzo **Extra High**) | Lee archivos locales, ejecuta R, DuckDB y git, y devuelve un informe `.md` |
| Aprobar | **Usuario** | Decide sí/no en cada punto |

**Reglas para los prompts de Antigravity:**
- Diagnósticos en **solo lectura**: scripts en `diagnosticos/`, salidas en `diagnosticos/salidas/`, DuckDB con `read_only = TRUE` y `memory_limit='3GB'`.
- Tareas que modifican: lista explícita de lo PERMITIDO y lo PROHIBIDO, controles antes de actuar ("si falla, DETENTE"), respaldo previo y verificación posterior.
- Exigir evidencia (salida real de R o cita literal con archivo y página), separar **HECHO** de **INTERPRETACIÓN** y terminar con un checklist.
- Commits con `git commit -F` (archivo temporal), porque en Windows `system2` rompe los mensajes con espacios.
- Aprobar cada ejecución por separado ("Yes, allow this time"), nunca permisos permanentes.
- **No creer a ciegas a Antigravity:** sus auditorías iniciales pasaron por alto errores, como el significado de `P219_EQUIV_KG` y el uso de `ANIO` como predictora. Además, dos veces omitió el hash del último commit en el informe: verificarlo siempre con `git log --oneline`.
- Los prompts se entregan en bloque de código (para copiar).

**Entorno (verificado en el Paso 3, 30 nov 2026):** Windows, R 4.6.1, git 2.49.0, Quarto 1.11.9, VS Code con la extensión de R, `renv` 1.3.1, `targets`, DuckDB 2.0.0. Equipo con 16 GB de RAM y 12 núcleos.
- **La única librería del proyecto es `renv/library/`.** No existe ninguna carpeta `Rlibs`.
- `.Renviron` quedó limpio (solo un comentario). `tempdir()` y el caché de `renv` están fuera del proyecto (en `AppData`).
- `renv/settings.json` usa `snapshot.type = "all"`. `renv.lock` tiene 175 paquetes, todos de CRAN.
- El mensaje "out-of-sync" al abrir R es esperado: el código nuevo aún no usa todos los paquetes instalados. Desaparecerá durante la reconstrucción.

---

## 4. Estado del código (después del Paso 4.2)

- **Datos crudos (intactos):** `data/raw/ENA_2014_2024.csv` (12.6 GB; 3,843,598 filas; 1,679 columnas) y `data/raw/ENA_2025_consolidado.csv` (en realidad GZIP; 2,445,214 filas; 1,333 columnas). Total: 6,288,812 filas, con varios módulos (capítulos) apilados por fila. **El año 2020 no existe.**
- **Pipeline viejo:** movido a `legacy/R_v1/` (12 scripts, `00`–`09` más `02b`, `06a`, `06b`) y `legacy/_targets_v1.R`. Sirve solo como referencia y se borrará al final. **Ya no puede ejecutarse** (le falta `arrow`, a propósito).
- **Paso 4.1 (commit `c5e8593`):** `config/config.yml`, `config/variables.yml` (28 predictoras con `decision` y `descripcion`, objetivo, excluidas y diseño muestral), `R/utils_io.R`, `R/utils_validacion.R` y sus 2 archivos de tests.
- **Paso 4.2 (commit `019d5ce`):** `config/columnas_ingesta.yml` (79 columnas), `R/10_ingesta.R` (225 líneas; función máx. 72; `ejecutar_ingesta()`), `tests/testthat/test-10_ingesta.R`, y `config/config.yml` con `rutas.duckdb` → `data/processed/ena_v2.duckdb`.
- **Base nueva:** `data/processed/ena_v2.duckdb`, tabla `ena_raw` (6,091,850 filas, 79 columnas, 269 MB; fuera de Git).
- **Base vieja:** `data/processed/ENA_2015_2025.duckdb` se conserva (sin cambios).
- **Calidad (según informe 4.2):** 112 tests pasan, 0 fallos; lintr 0 avisos.
- **Sin seguimiento en Git (según informe 4.2):** `INFORME_DIAGNOSTICO_C09.md`, `INFORME_DIAGNOSTICO_INGESTA.md`, `INFORME_PASO4_1*.md` y `results/10_ingesta/`.

---

## 5. Auditorías previas (hechas por Antigravity)

Documentos en `auditorias/`: `INFORME_AUDITORIA_INTEGRAL.md`, `INFORME_SEGUNDA_AUDITORIA_INTEGRAL.md`, `PLAN_ARQUITECTURA_Y_MATRIZ_TRAZABILIDAD.md` e `INFORME_INICIAL_ESTRUCTURA_PROYECTO.md`. Consolidan **35 hallazgos** (5 críticos, 13 altos, 10 medios, 6 bajos y 1 observación positiva).

**Valoración acordada en el chat:** los hallazgos son mayormente correctos, pero el plan de 8 fases era demasiado grande para un paper y se recortó. Las auditorías **no evaluaron si las variables tenían sentido científico**; por eso se hizo el Paso 1.

**Estado de los hallazgos:**
1. ✅ **Resuelto (Paso 3):** `renv.lock` incompleto, `.Renviron` que desactivaba los controles de `renv`, falta de Git, ~1.4 GB de artefactos viejos, pies de figura falsos en `articulo_ena_ieee.tex` (borrado) y `.docx` obsoletos (borrados).
2. **Pendiente — XGBoost y categóricas:** en xgboost 3.2.1.1 (R) **ya no existe `enable_categorical`**. Basta con pasar las variables como `factor` en un `data.frame` (verificado: `feature_type = c`).
3. **Pendiente — Bootstrap:** remuestrear por **UPM**, no por `LLAVE_UA` (la subestimación de ~15% no está verificada de forma independiente).
4. **Pendiente — Tuning:** no hay tuning en LightGBM/XGBoost, y hay sesgo optimista en el Rolling CV (umbral y early stopping ajustados en el mismo fold).
5. **Pendiente — EDA:** solo con Train, ponderado y con conglomerados.
6. **En curso — Código duplicado:** se evita con `R/utils_*.R` (ya creados `utils_io` y `utils_validacion`).
7. **Decidido:** la simulación "contrafactual" de `R/07` se elimina (ver Sección 8).
8. **En curso — Tests:** se escriben en la reconstrucción (112 pasan).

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
- Se sospechó que `renv/library` dependía de enlaces a `.tmp/`: **eran carpetas reales** (Paso 3a).
- Se dio por hecho que existía `Rlibs`: **no existía**.
- Se escribió que `C09` de 2015–2022 usaba la columna `P1206`: **usa `P1206_SUP_1/2`** (y desde 2023 `P1206` es maquinaria). Corregido en DECISIONES v1.1.1.

### 6.1 Decisiones aprobadas (detalle completo en `docs/DECISIONES_VARIABLES_ENA.md` v1.1.1)

- **Población:** persona natural (`CODIGO = 1`) con **≤ 50 ha de superficie agrícola cultivada**, `RESFIN = 1`, años 2015–2019 y 2021–2025, solo cultivos de `CAP200AB`.
- **Corte `C09`:** 2015–2022 = `SUM(P1206_SUP_1 + P1206_SUP_2/1000) × (P1202_EQUIV_1 + P1202_EQUIV_2/10000)` por UA; 2023–2025 = `SUM(P117_SUP_ha)` con `P115_COD < 9000`, excluyendo `MODULO_ORIGEN = 'USOSTIERRA'` en 2025.
- **Objetivo:** `ORIENTACION_MERCADO = 1` si `P220_1_CANT_1 > 0`, `P220_1_CANT_2 > 0` o `P220_1_VAL > 0`.
- **Modelo Ex-Ante (24):** `P104_SUP_ha`, `NUM_PARCELAS`, `P111_1` (a nivel UA), `P204_TIPO`, `P208`, `P212`, `P213`, `P214`, `P236`, `P238`, `P240`, `P301A_3`, `P701`, `P704`, `P801`, `P901`, `P905`, `P1103`, `P1104_A`, `P1105`, `P1106`, `P101`, `REGION`, `CCDD`.
- **Modelo Completo (+4):** `P217_SUP_ha`, `PRODUCCION_KG`, `P1001A_TOTAL`, `P707_1`.
- **Fuera de X:** `ESTRATO`, `ANIO`, `CODIGO`, `P1206` (maquinaria), `P219_EQUIV_KG`.
- **2023–2025:** usar `P104 + P146` y `P102 + P145`.
- **Partición:** Train 2015–2023 / Valid 2024 / Test 2025, más un **análisis de sensibilidad** entrenando solo con 2023.
- **Deflactor:** IPC Nacional INEI.
- **`PRODUCCION_KG`:** sin topes arbitrarios; validación por rendimiento (kg/ha) **por cultivo**, con el umbral a definir con los datos.
- **Pesos:** tomados de la fila del cultivo; métricas siempre ponderadas; UPM = `CONGLOMERADO` (2015–2022) / `NSEGM` (2023–2025). `ESTRATO` no es armonizable y no se usa.
- **15 correcciones obligatorias** a la ingesta y armonización: listadas en la Sección 8 de `DECISIONES_VARIABLES_ENA.md`.

---

## 7. Documentos oficiales del INEI disponibles (`data/raw/`)

- **Cuestionarios PN:** 2018 (solo "I Prueba Piloto"), 2021, 2022, 2023, 2024 y 2025.
- **Fichas técnicas:** 2015, 2022, 2023 y 2024.
- **Faltan:** cuestionarios 2015–2017 y 2019; fichas 2016–2021 y 2025; cuestionario definitivo 2018 (opcional, solo para el anexo).
- **Fuente citable del cambio de marco en 2023:** publicación INEI "Productores Agropecuarios – Principales Resultados de la ENA 2018, 2019, 2022 y 2023" (https://www.inei.gob.pe/media/MenuRecursivo/publicaciones_digitales/Est/Lib1980/libro.pdf).

---

## 8. PASO 2 — Arquitectura: ✅ APROBADA (2026-11-30)

| Tema | Decisión |
|---|---|
| Simulación de políticas (`R/07`) | **Se elimina.** El paper es 100% predictivo |
| Paper IEEE | Se escribe en **Quarto con plantilla IEEE** (un solo `.qmd` → PDF), con cifras leídas de los resultados. No hay plantilla instalada todavía (`quarto add quarto-journals/ieee` cuando toque) |
| Informe de reproducibilidad | **Obligatorio y breve** (2–3 páginas), generado automáticamente por el pipeline |
| Git | Repositorio **local**. El usuario lo subirá a GitHub **recién al terminar el proyecto**. Datos crudos respaldados en Drive |
| Paquetes | `testthat`, `survey`, `patchwork`, `shapviz`, `recipes`, `yardstick`, `checkmate`, `pointblank`, `logger`, `lintr`, `tarchetypes`, `quarto`, `httpgd` (todos instalados). **`arrow` no se usa:** el parquet se lee y escribe con DuckDB |
| Gráficos | Uno por imagen y una sola paleta, definida una vez en `R/utils_viz.R` |
| Fecha límite | Ninguna fija; priorizar hacerlo bien |

### 8.1 Estructura de carpetas (creada en el Paso 3c)

```
ENA_paper/
├── _targets.R            # (por crear) solo arma el DAG
├── config/               # config.yml ✅, variables.yml ✅, columnas_ingesta.yml ✅, ipc_peru_2015_2025.csv (por crear)
├── sql/                  # SQL de armonización (01_llave_ua … 05_titular_y_ua)
├── R/
│   ├── utils_io.R ✅  utils_validacion.R ✅  utils_metricas.R  utils_prepro.R  utils_viz.R
│   ├── 10_ingesta.R ✅  11_armonizar.R  12_poblacion.R
│   ├── 20_particion.R
│   ├── 30_eda.R
│   ├── 40_modelos.R  41_tuning.R  42_evaluacion.R  43_sensibilidad.R
│   ├── 50_shap.R
│   └── 60_figuras_tablas.R
├── tests/testthat/       # un test por cada una de las 15 correcciones + utils
├── paper/                # paper.qmd (IEEE), refs.bib, matriz_citas_anotada.md, articulos_cientificos_lightgbm.csv
├── reporte/              # reproducibilidad.qmd (2–3 páginas)
├── docs/                 # DECISIONES_VARIABLES_ENA.md, CONTEXTO_PROYECTO_ENA.md, trazabilidad.csv
├── auditorias/           # 4 informes de auditoría (histórico)
├── diagnosticos/         # congelado, solo histórico (cache/ ignorada por Git)
├── legacy/               # código v1 de referencia; se borra al final
├── results/<NN_script>/  # tablas/ (.csv), figuras/ (.png), validacion/ (.html)
├── models/               # modelos entrenados (ignorados por Git)
├── data/raw  data/processed (incluye el .duckdb)   # fuera de Git
└── renv.lock  .lintr  .gitattributes  .gitignore  README.md
```

- **Numeración por decenas:** decena = etapa (10 datos, 20 partición, 30 EDA, 40 modelos, 50 SHAP, 60 figuras); unidad = paso. El orden de ejecución lo define el DAG.
- **Salidas:** cada script escribe en `results/<su número>_<nombre>/`; los archivos llevan el número del script (ej. `fig_30_02_….png`). Cada archivo es un target (`format = "file"`). El paper solo lee de `results/`.
- **DuckDB:** el `.duckdb` vive en `data/processed/`; solo lo escribe `10_ingesta.R`, el resto lo abre `read_only`.
- **Calidad de código:** `.lintr` (líneas de hasta 100 caracteres; excluye `legacy/`, `diagnosticos/` y `renv/`). `.gitattributes` con `eol=lf`.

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
2. `config/variables.yml`: cada variable tiene los campos `decision:` y `descripcion:`.
3. Un test por corrección, y un test que verifica que ninguna corrección quede sin test.
4. `docs/trazabilidad.csv`: corrección → función → .sql → test → target.
5. Commits con formato `fix(CORR-06): …`.
6. Reporte de reproducibilidad automático: `sessionInfo`, `renv`, semillas, hash de los datos crudos y resultado de las validaciones.

**Propuestas a confirmar en la etapa de modelado:** Rolling CV dentro de Train (≤ t → t+1 para 2019, 2021, 2022, 2023) con early stopping en un sub-split interno; Valid 2024 solo para el ajuste final y el umbral.

---

## 9. PASO 3 — Entorno, Git y estructura: ✅ COMPLETADO (2026-12-01)

| Subpaso | Qué se hizo | Informe | Commit |
|---|---|---|---|
| 3a | Diagnóstico del entorno (solo lectura) + adenda: `renv/library` son carpetas reales; no existe `Rlibs` | `INFORME_ENTORNO_PASO3.md`, `INFORME_ENTORNO_PASO3_ADENDA.md` | — |
| 3b-1 | `.gitignore` ampliado, `git init` y commit de respaldo del pipeline v1 | `INFORME_PASO3B1.md` | `07a2e6e` |
| 3b-2 | Borrados 169 archivos v1 (1.4 GB) | `INFORME_PASO3B2.md` | `923e4dc`, `ecc2a24` |
| 3b-3 | `.Renviron` limpio, `.tmp/` borrado, 12 paquetes instalados (CRAN), `renv.lock` 63 → 175 | `INFORME_PASO3B3.md` | `48b11d2` |
| 3c | Estructura v2, código viejo a `legacy/`, `.gitattributes`, `.lintr`, `snapshot.type = "all"` | `INFORME_PASO3C.md` | `6be8249` |
| cierre | Actualización de este contexto (Paso 3 cerrado) | — | `cc8f2e9` |

**Nota:** los datos procesados, modelos y `_targets/` v1 borrados no estaban en Git (se pueden regenerar desde `data/raw/`). El código y los documentos v1 se pueden recuperar desde el commit `07a2e6e`.

**Pendiente menor:** 2 archivos (45 KB) bloqueados en `.tmp/`; borrarlos a mano después de reiniciar la PC.

---

## 10. Pendiente (en orden)

1. **Paso 4 — Reconstrucción:**
   1. ✅ **4.1 Base** (commit `c5e8593`). Informes: `INFORME_PASO4_1.md`, `INFORME_PASO4_1_VERIFICACION.md`, `INFORME_PASO4_1_CIERRE.md`.
   2. 🟡 **4.2 `10_ingesta`:** hecho; falta cerrar la verificación 4.2-C (Secciones 10.1 y 10.2).
   3. ⬜ **4.3** `11_armonizar` + `sql/`: las 15 correcciones, cada una con su test.
   4. ⬜ **4.4** `12_poblacion`: filtros F1–F6 → dataset del modelo, validado.
   5. ⬜ Regla de rendimiento definida con los datos → `DECISIONES_VARIABLES_ENA.md` v1.2.
   6. ⬜ IPC: crear `config/ipc_peru_2015_2025.csv` desde la fuente oficial del INEI.
2. **Modelado:** XGBoost con factores, tuning acotado, Rolling CV sin sesgo, normalización de pesos por año (pendiente de decidir), bootstrap por UPM, sensibilidad 2023→2025 y diagnóstico de subgrupos (Loreto y Ucayali fallaban en la versión anterior).
3. **EDA:** solo con Train, ponderado y con `survey`.
4. **SHAP y figuras:** una imagen por gráfico, paleta única y sin cifras escritas a mano.
5. **Paper en Quarto IEEE** e **informe breve de reproducibilidad**.
6. **Al final:** borrar `legacy/` y el `.duckdb` viejo, actualizar `README.md` y subir a GitHub.
7. **Opcional:** cuestionario definitivo 2018 y elegir el color exacto de la paleta.

### 10.1 Paso 4.2: lo hecho

- ✅ **4.2-A** `INFORME_DIAGNOSTICO_INGESTA.md`: de las 80 columnas pedidas, 67 existen en ambos CSV, 12 solo en 2014–2024 y 1 solo en 2025 (`MODULO_ORIGEN`). Con DuckDB hay que fijar `delim=','`, `quote='"'`, `escape='"'` y `all_varchar=true`; el CSV de 2025 es GZIP.
- ✅ **4.2-B (diagnóstico)** `INFORME_DIAGNOSTICO_C09.md`: `C09` en 2015–2022 usa `P1206_SUP_1/2` y `P1202_EQUIV_1/2`; `P1206` desde 2023 es maquinaria; `P1202_*` desde 2023 es otro bloque. Originó DECISIONES v1.1.1.
- 🟡 **Ingesta** `INFORME_PASO4_2.md` (revisado por Claude el 3 dic; cifras según el informe):
  - Filas por año, todas con diferencia 0: 2015 251,795; 2016 281,677; 2017 284,751; 2018 368,718; 2019 366,615; 2021 374,116; 2022 291,667; 2023 582,748; 2024 844,549; 2025 2,445,214 (total **6,091,850**).
  - 79 columnas (65 en ambos CSV, 13 ausentes en 2025, 1 ausente en 2014–2024). Excluidas: `P1215A_1`, `P105`, `P105_N`, `P104_UM`, `P1227` y `P1202_*` de 2025.
  - `MODULO_ORIGEN`: 30 valores en 2025 (`CAP200AB` 158,747; `CAP200A` 118,589); sin datos en 2015–2024.
  - `UA` normalizada sin ceros a la izquierda en 3,978,461 filas; 0 residuales.
  - 112 tests pasan, lintr 0 avisos. Base vieja y CSV sin cambios según sus fechas.
  - Commits: `019d5ce` (`feat(ingesta)`) y `85ad837` (`docs: DECISIONES v1.1.1 y diagnosticos`).

**Observaciones de la revisión (motivo de no cerrar todavía):**
1. Contra `v5b` solo se compararon **27 de 79 columnas** (270 celdas, 0 diferencias); las otras 52 no están contrastadas.
2. 79 columnas frente a las 80 del diagnóstico: falta la lista exacta de diferencias y su motivo.
3. Falta comprobar que normalizar `UA` no haya fusionado unidades agropecuarias distintas.

### 10.2 Paso 4.2-C: verificación (solo lectura) — informe sin revisar

**Prompt entregado el 3 dic:** control previo `git log --oneline -n 1` = `85ad837`; solo crea `diagnosticos/42_diag_verificar_ingesta.R`, salidas `diagnosticos/salidas/v6_*.csv` e `INFORME_PASO4_2C.md`; sin commits ni cambios en `R/`, `config/`, `tests/`, `docs/`, `data/`.

| # | Qué debe verificar | Criterio para aprobar |
|---|---|---|
| 1 | No nulos de las 79 columnas × año, CSV vs `ena_raw` | 0 diferencias |
| 2 | Columnas con `ausente_en`: si existen en ese CSV y cuántos datos quedaron fuera | Exclusiones justificadas |
| 3 | 80 columnas de `v5_ingesta_matriz_columnas.csv` vs `columnas_ingesta.yml` | Cada diferencia con motivo |
| 4 | Estructura de `v5b` y por qué solo 27 columnas | Explicación coherente |
| 5 | Llaves `(ANIO, CCDD, CCPP, CCDI, CONGLOMERADO, NSEGM, NSELUA, ID_PROD, UA)` antes y después de normalizar `UA`; en fusiones, filas `CAP200AB` en 2+ variantes | Ninguna fusión indebida |

**Si pasa:** marcar 4.2 ✅ aquí y pasar al 4.3. **Si falla:** corregir `10_ingesta` o su YAML (con aprobación) y repetir la verificación.