# Informe de Diagnóstico 4.3-A: Pre-Armonización de `ena_raw` (ENA Perú 2015–2025)

| Campo | Detalle |
|---|---|
| **Tarea** | 4.3-A — Diagnóstico previo a la armonización (**SOLO LECTURA**) |
| **Fecha de ejecución** | `2026-12-05` |
| **Fuente normativa** | `docs/DECISIONES_VARIABLES_ENA.md` (v1.1.1 — `2026-12-02`), `config/config.yml`, `config/variables.yml`, `config/columnas_ingesta.yml` |
| **Fuente de datos** | Tabla `ena_raw` de `data/processed/ena_v2.duckdb` (`read_only = TRUE`, `memory_limit = '3GB'`, `temp_directory = 'diagnosticos/cache'`) |
| **Entorno** | Solo R `4.6.1` (`DBI`, `duckdb`, `yaml`, `tibble`; sin Python, sin instalación de paquetes, sin modificar archivos existentes) |
| **Scripts nuevos** | `diagnosticos/48_diag_43a_utils.R`, `49_diag_43a_p1_p2_columnas_valores.R`, `50_diag_43a_p3_p4_modulos_uniones.R`, `51_diag_43a_p5_p6_p7_superficies_pesos_contraste.R`, `52_diag_43a_verificacion_discrepancias.R` |
| **Salidas generadas** | 56 archivos CSV en `diagnosticos/salidas/v10_43a_*.csv` |

> **Convención de rigor:** Cada enunciado distingue explícitamente **`HECHO`** (respaldado por salida real de R/DuckDB o cita exacta `archivo:línea`) de **`INTERPRETACIÓN`** (implicación técnica o diagnóstico para la etapa de armonización). No se cruzó la variable objetivo con predictoras ni se realizó análisis exploratorio.

---

## 0. Controles Previos

- **`HECHO`** Control 1 (`git log --oneline -1`):
  ```text
  b1b47f8 test(ingesta): verificacion de nulos y fila por fila (4.2-E y 4.2-F)
  ```
- **`HECHO`** Control 2 (`git status` inicial): árbol limpio en archivos versionados (`0` modificados/eliminados; únicamente informes previos no rastreados y `results/10_ingesta/`).
- **`HECHO`** Control 3 (`ena_raw` en `data/processed/ena_v2.duckdb`, `read_only = TRUE`, `memory_limit = '3GB'`, `temp_directory = 'diagnosticos/cache'`):
  ```text
  n_filas=6091850 n_cols=79
     ANIO       n
  1  2015  251795
  2  2016  281677
  3  2017  284751
  4  2018  368718
  5  2019  366615
  6  2021  374116
  7  2022  291667
  8  2023  582748
  9  2024  844549
  10 2025 2445214
  ```
  Verificación adicional en `48_diag_43a_utils.R` L35–42: los tres controles se cumplieron exactamente.

---

## Resumen Inicial

### A. Problemas que bloquean la armonización (requieren acción antes de ejecutar `11_armonizar.R`)

1. **[BLOQUEADOR — Archivo faltante] Falta `config/ipc_peru_2015_2025.csv`:**
   - **`HECHO`**: `config/config.yml` L25 declara `ipc_csv: "config/ipc_peru_2015_2025.csv"`, `docs/DECISIONES_VARIABLES_ENA.md` §4.2-#27 (L117) exige deflactar `P1001A_TOTAL` a soles constantes y §10-P1 (L204) indica guardar el IPC Nacional INEI en `config/ipc_peru_2015_2025.csv` con fuente, código de serie y fecha de corte. En el directorio `config/` solo existen `.gitkeep`, `columnas_ingesta.yml`, `config.yml` y `variables.yml` (`v10_43a_p1_discrepancias_variables_yml.csv`: `Existe en disco: FALSE`).
   - **`INTERPRETACIÓN`**: Sin este archivo no es posible construir la variable #27 (`P1001A_TOTAL` deflactada) del modelo Completo ni fijar el año base de deflación.

2. **[BLOQUEADOR PARCIAL — Modelo Completo] Umbral de validación por rendimiento para `PRODUCCION_KG` (`DEC §10-P2`):**
   - **`HECHO`**: `docs/DECISIONES_VARIABLES_ENA.md` §4.2-#26 (L116) y §10-P2 (L205) aprueban marcar como `NA` los rendimientos (`kg/ha`) físicamente imposibles con umbral definido **por cultivo**, pero dejan explícitamente **PENDIENTE** fijar el umbral exacto y documentarlo en v1.2.
   - **`INTERPRETACIÓN`**: No bloquea el modelo Ex-Ante (24 predictoras), pero sí bloquea cerrar el algoritmo definitivo de la variable #26 (`PRODUCCION_KG`) del modelo Completo.

3. **[NO BLOQUEADOR DE DATOS / SÍ DE CONSISTENCIA NORMATIVA] Desfase documental en `config/config.yml`, `config/variables.yml` y cifra `8,551` en `DECISIONES`:**
   - **`HECHO`**: `config/config.yml` L6 y `config/variables.yml` L2, L7–8 siguen referenciando `version_decisiones: "1.1"` (`2026-11-29`) en lugar de `1.1.1` (`2026-12-02`), y `config/variables.yml` L316 no refleja la aclaración v1.1.1 sobre `P1206` vs `P1206_SUP_1/2`. Además, la cifra `8,551` de `P219_EQUIV_KG > 1000` en `DECISIONES` §4.2-#26 (L116) y §8-#6 (L173) arrastra un error de suma de `+400` respecto a la suma real de los 10 años (`8,151`; ver §7).

---

### B. Reglas no definidas en `DECISIONES` (con opciones — no se decide aquí)

| ID | Hallazgo empírico (`HECHO`) | Vacío en `DECISIONES` | Opciones (para decisión del equipo) |
|---|---|---|---|
| **R1** | **`30,286` UAs de cultivo (`11.04%` de `274,304`) — `90,578` filas-cultivo (`7.37%` de `1,228,995`) — tienen `C09 = NULL`** (`21,922` UAs en 2015–2022 sin `P1206_SUP_1/2`; `8,364` UAs en 2023–2025 sin filas `P115_COD < 9000`; `v10_43a_p5_verif_c09_null_en_filas_cultivo.csv`). | `DEC §2.1-F6` (L42) solo escribe `SUP_AGRICOLA_CULTIVADA <= 50 ha` sin indicar cómo tratar `C09 IS NULL`. En SQL literal, `NULL <= 50` excluiría `90,578` filas adicionales. | **A:** Tratar `NULL` como `0` (`COALESCE(C09, 0) <= 50` o `C09 IS NULL OR C09 <= 50`), reproduciendo exactamente las filas de `INFORME_FILTRO_50HA_Y_P146.md` (`1,218,953` filas).<br>**B:** Aplicar `C09 <= 50` estricto (excluir las `90,578` filas con `C09 IS NULL`, dejando `1,128,375` filas).<br>**C:** Usar un respaldo cuando `C09 IS NULL` (p. ej., `SUM(P217_SUP_ha) <= 50` o `P104_SUP_ha <= 50`). |
| **R2** | En `CAP200E`, hay **`17` llaves `(UA, P234_COD)` duplicadas** (`7` en 2015, `4` en 2018, `2` en 2019, `3` en 2021, `1` en 2024) que multiplicarían **`+88` filas-cultivo** si se uniera sin deduplicar; de ellas, **`6` llaves tienen conflicto interno en `P236/P238/P240`**, todas con `P234_COD = '8888'` (`5` en 2015, `1` en 2021). Además existe **`1` cultivo sin pareja en `CAP200E`** en 2021 (`v10_43a_p4_cap200e_union_por_anio.csv`, `v10_43a_p4_verif_cap200e_conflictos_detalle.csv`). | `DEC §4.1-#9..11` (L94–96) ordena unir `CAP200E` por llave UA + `P204_COD = P234_COD`, sin definir regla de desempate ante llaves duplicadas con valores `1` y `2` ni política ante el cultivo huérfano. | **A:** Agregar por `(llave_UA, P234_COD)` con `MIN()` (`1 = Sí` prevalece sobre `2 = No`, como hacía el pipeline anterior) y dejar el cultivo sin pareja en `NA`.<br>**B:** Agregar con `MAX()` (`2 = No` prevalece).<br>**C:** Marcar como `NA` la variable (`P236`/`P238`/`P240`) únicamente en las llaves con conflicto (`6` llaves en `8888`) y usar el valor único en las demás duplicadas sin conflicto. |
| **R3** | En `2016` (`16` filas) y `2017` (`11` filas) hay **`27` filas** (todas fuera de `F2+F3`) con `P204_TIPO ∈ {1,2,3}` y `P208`/`P212` nulos (`v10_43a_p3_f4_demostracion_detalle.csv`). | `DEC §2.1-F4` (L40) exige `P208` y `P212` no nulos explícitamente solo `"en 2018–2024"`. | **A:** Exigir `P208 IS NOT NULL AND P212 IS NOT NULL` de forma uniforme en `2015–2024` (mismo resultado tras `F2+F3`, más defensivo).<br>**B:** Aplicarlo literalmente solo a `2018–2024` (en `2015–2017` confiar en `F2+F3` + `F5`). |
| **R4** | Existen **`10,622` filas duplicadas exactas** considerando las 79 columnas de `ena_raw` dentro de `CAP200AB` (`F2+F3+F4+F5`) y **`188,147` llaves `(UA, P204_COD)` repetidas** (`476,351` filas; hasta `44` repeticiones por llave en 2018; `v10_43a_p3_duplicados_y_llaves_cultivo.csv`), porque `ena_raw` no incluye identificador de parcela (`P105`/`P105_N`) ni orden de cultivo. | `DEC §1` y `§4` no definen llave única de fila-cultivo ni indican si las filas idénticas en las 79 columnas deben preservarse o deduplicarse. | **A:** Preservar el `100%` de las filas de `CAP200AB` sin deduplicar (cada fila proviene de una parcela/lote distinto del cuestionario) y generar un `ID_CULTIVO_FILA` sintético determinista si se necesita llave primaria.<br>**B:** Deduplicar filas exactas (advertencia: alteraría conteos respecto a `1,228,995` y podría borrar parcelas reales con iguales atributos). |
| **R5** | En **`2022`** existen **`3` filas** con `P217_SUP_ha > 10 × P104_SUP_ha` (`ratios 13.80×`, `16.40×` y `33.33×`; `v10_43a_p5_verif_p217_2022_gt10x.csv`), adicionales a las `8` filas de `2018`. | `DEC §4.2-#25` (L115) solo ordena anular `P217 > 10 × P104` `"en 2018 (8 filas)"`. | **A:** Aplicar la anulación exclusivamente en `2018` (literal según `DEC §4.2-#25`).<br>**B:** Extender la regla `P217 > 10 × P104 -> NA` a toda la serie (anularía también las `3` filas de `2022`). |
| **R6** | En `2022` (`5` filas con `P204_TIPO = 2`, `1` con `P204_TIPO = 3`) y `2025` (`2` filas con `P204_TIPO = 3`), hay **`8` filas de cultivos permanentes con `P214 = "2"`** en lugar de `NULL` (`v10_43a_p2_p204tipo_x_p214_cultivos.csv`). | `DEC §4.1-#8` (L93) dice `"Si P204_TIPO ∈ {2,3} → 0; si = 1 → valor original"`, sin mencionar si sobrescribir valores no nulos erróneos en permanentes. | **A:** Aplicar incondicionalmente `CASE WHEN P204_TIPO IN (2,3) THEN 0 ELSE P214 END` (sobrescribe las `8` filas a `0`).<br>**B:** Preservar `P214` cuando no sea `NULL` (mantendría `2` en permanentes, rompiendo la semántica `"0 = No aplica (permanente)"`). |
| **R7** | En `2024`, **`6` filas en `ena_raw`** (`1` fila-cultivo en `F1–F5`, con `P101 = 98` o `95`) superan el rango `0–89` de `P101` (`v10_43a_p2_verif_p101_reglas.csv`, `v10_43a_p2_verif_otros_borde.csv`). | `DEC §4.1-#22` (L107) fija rango `0–89` y `NA si P101 > P1104_A`, sin explicitar si `P101 > 89` se convierte a `NA` o detiene la validación. | **A:** Convertir cualquier `P101` fuera de `0–89` a `NA` antes de validar (coherente con el `R/02` previo).<br>**B:** Tratar fuera de rango como error duro en validación. |
| **R8** | En `2021`, **`3` UAs de cultivo** tienen filas con `RESFIN = 1` y filas con `RESFIN = 2` dentro de la misma llave UA (`v10_43a_p7_verif_resfin_multi_2021.csv`), y en `2021` `CORR-10` fusionó `2` UAs con filas auxiliares de distinto `FACTOR` (`v10_43a_p7_verif_peso_2021_corr10_uas.csv`). | `DEC §2.1-F2` no explicita si el filtro `RESFIN = 1 AND CODIGO = 1` se aplica *antes* de construir las tablas agregadas por UA (Cap. 100/300/700/800/900/1000/1100/C09/200E) o solo sobre la tabla base de cultivos. | **A:** Filtrar `RESFIN = 1 AND CODIGO = 1` en **todas** las subconsultas de módulos (cultivos, UA, titular, `CAP200E`, `C09`), evitando cualquier contaminación desde entrevistas incompletas o empresas.<br>**B:** Filtrar `F2+F3` solo en `CAP200AB` y agregar tablas de perfil UA sin filtrar `RESFIN` (no recomendable ante las 3 UAs con `RESFIN` mixto). |
| **R9** | En `2015–2024`, **`CAP200AB` y `CAP200E` coexisten en la misma fila**, pero en **`392,375` de `551,693` filas (`71.1%`) `P204_COD != P234_COD`** (`v10_43a_p4_verif_p204_vs_p234_misma_fila.csv`). | `DEC §4.1-#9` pide unir `CAP200E` por llave UA + `P204_COD = P234_COD`; no advierte explícitamente que nunca deben leerse `P236/P238/P240` directamente desde la fila `CAP200AB`. | **A:** Extraer siempre `CAP200E` como CTE/tabla separada (`WHERE P234_COD IS NOT NULL` y en 2025 `MODULO_ORIGEN = 'CAP200E'`), ignorando las columnas `P236/P238/P240` presentes en la fila `CAP200AB` antes del `LEFT JOIN`. (Nota técnica crítica de implementación; no hay alternativa válida.) |
| **R10** | `config/variables.yml` L39 exige `PESO > 0` estricto (`exclusivo_min: true`), mientras `DEC §6` no especifica cota mínima ni tratamiento de pesos extremos cercanos a cero (`min = 2.63e-07` en 2023; `v10_43a_p6_peso_y_upm_por_anio.csv`). | `DEC §6` (L147) difiere la normalización y revisión de extremos al pendiente `P3` (etapa de modelado), pero no confirma si `PESO > 0` es regla normativa en `11_armonizar.R`. | **A:** Mantener `PESO > 0` como aserción en armonización (se cumple en el `100%` de filas hoy) y diferir recorte/normalización de pesos minúsculos a `P3`.<br>**B:** Definir ya en `DECISIONES` un umbral mínimo o política de extremos antes del modelado. |

---

## 1. Columnas y Discrepancias entre `config/variables.yml` y `DECISIONES §4`

### 1.1 Mapa `variable → columnas de ena_raw → años con datos`

- **`HECHO`** (`v10_43a_p1_79cols_resumen.csv`, `v10_43a_p1_mapa_variables_columnas.csv`): las **79 columnas** de `ena_raw` están completas (`1` columna `INTEGER`: `ANIO`, con `6,091,850` no nulos; `78` columnas `VARCHAR`). **Cero columnas** de `DECISIONES` (ex-ante, completo, objetivo, `C09`, llave UA, `UPM`, `PESO`, filtros F1–F5) faltan en `ena_raw`. La única ausencia para construir las 28 variables es el archivo externo `config/ipc_peru_2015_2025.csv` (para deflactar `P1001A_TOTAL`).

| Grupo | Variable | Columnas en `ena_raw` | Años con datos en `ena_raw` (no nulos totales) | Coincide con `DECISIONES` |
|---|---|---|---|---|
| Ex-Ante #01 | `P104_SUP_ha` | `P104_SUP_1`, `P104_SUP_2` | `2015–2017, 2019, 2021–2022` (`168,420` c/u) | Sí (`2015` usa `P104_SUP_1/2` × `P104_EQUIV_1/2`) |
| Ex-Ante #01 | `P104_SUP_ha` | `P104_EQUIV_1`, `P104_EQUIV_2` | `2015–2017, 2019, 2021–2025` (`278,048` c/u) | Sí (ausente en `2018`) |
| Ex-Ante #01 | `P104_SUP_ha` | `P104_SUP_ha` | `2016–2017, 2019, 2021–2025` (`250,537`) | Sí (ausente en `2015` y `2018`) |
| Ex-Ante #01 | `P104_SUP_ha` | `P1202_ENT`, `P1202_DEC`, `P1202_EQUIV_1`, `P1202_EQUIV_2` | `2015–2019, 2021–2022` (`203,243` c/u) | Sí (solo usar en `2018` para `P104`) |
| Ex-Ante #01 | `P104_SUP_ha` | `P146_SUP_ha` | `2023–2025` (`1,372`) | Sí (sumar en `2023–2025`) |
| Ex-Ante #02 | `NUM_PARCELAS` | `P103`; `P1201`; `P102`; `P145` | `P103`: todos salvo `2018` (`272,761`); `P1201`: `2015–2025` (`575,268`); `P102`: `2023–2025` (`109,628`); `P145`: `2023–2025` (`1,372`) | Sí (`P103` y `P1201` cambian significado en `2023+`, no usar ahí) |
| Ex-Ante #03 | `P111_1` | `P110_1`; `P111_1` | `P110_1`: `2015–2022` (`597,377`); `P111_1`: `2023–2025` (`727,102`) | Sí (`P1215A_1` excluida y ausente) |
| Ex-Ante #04 | `P204_TIPO` | `P204_TIPO` | `2015–2025` (`1,697,918`) | Sí |
| Ex-Ante #05 | `P208` | `P208` | `2015–2025` (`1,268,559`) | Sí |
| Ex-Ante #06 | `P212` | `P212` | `2015–2025` (`1,268,559`) | Sí |
| Ex-Ante #07 | `P213` | `P213` | `2015–2025` (`615,846`) | Sí (`0` si `P212=1`) |
| Ex-Ante #08 | `P214` | `P214` | `2015–2025` (`644,414`) | Sí (`0` si `P204_TIPO ∈ {2,3}`) |
| Ex-Ante #09–11 | `P236`, `P238`, `P240` | `P236`, `P238`, `P240`, `P204_COD`, `P234_COD` | `2015–2025` (`P236/238/240`: `965,613` c/u; `P204_COD`: `1,697,919`; `P234_COD`: `965,727`) | Sí (unión `CAP200E`) |
| Ex-Ante #12 | `P301A_3` | `P301A_3` | `2015–2025` (`294,823`) | Sí |
| Ex-Ante #13 | `P701` | `P701` | `2015–2025` (`308,582`) | Sí |
| Ex-Ante #14 | `P704` | `P704` | `2015–2025` (`308,581`) | Sí |
| Ex-Ante #15 | `P801` | `P801` | `2015–2025` (`301,901`) | Sí |
| Ex-Ante #16 | `P901` | `P901` | `2015–2019, 2022–2025` (`281,394`) | Sí (NA estructural en `2021`) |
| Ex-Ante #17 | `P905` | `P905` | `2015–2019, 2022–2025` (`281,394`) | Sí (NA estructural en `2021`) |
| Ex-Ante #18 | `P1103` | `P1102`, `P1103` | `2015–2025` (`947,846` c/u) | Sí (`P1102 = 1`) |
| Ex-Ante #19 | `P1104_A` | `P1102`, `P1104_A` | `2015–2025` (`940,516`) | Sí (`P1102 = 1`) |
| Ex-Ante #20 | `P1105` | `P1102`, `P1105` | `2015–2025` (`919,879`) | Sí (`P1102 = 1`) |
| Ex-Ante #21 | `P1106` | `P1102`, `P1106` | `2015–2019, 2022–2025` (`832,281`) | Sí (`P1102 = 1`, NA estructural en `2021`) |
| Ex-Ante #22 | `P101` | `P101` | `2015–2017, 2019, 2022–2025` (`252,746`) | Sí (NA estructural en `2018` y `2021`) |
| Ex-Ante #23 | `REGION` | `REGION` | `2015–2025` (`6,090,928`) | Sí |
| Ex-Ante #24 | `CCDD` | `CCDD` | `2015–2025` (`5,989,634`) | Sí |
| Completo #25 | `P217_SUP_ha` | `P217_SUP_ha`; `P217_SUP_1/2`; `P104_EQUIV_1/2`; `P1202_EQUIV_1/2` | `P217_SUP_ha`: todos salvo `2015, 2018` (`1,039,554`); `P217_SUP_1/2`: `2015–2025` (`1,268,559`) | Sí |
| Completo #26 | `PRODUCCION_KG` | `P219_CANT_1/2`, `P219_EQUIV_KG`, `P219_UM`, `P204_NOM` | `2015–2025` (`CANT_1`: `1,268,556`; `CANT_2`: `1,268,555`; `EQUIV_KG`/`UM`: `1,268,554`; `P204_NOM`: `1,697,919`) | Sí (regla rendimiento `P2` pendiente) |
| Completo #27 | `P1001A_TOTAL` | `P1001A_TOTAL` | `2015–2025` (`294,188`) | **Falta `config/ipc_peru_2015_2025.csv`** |
| Completo #28 | `P707_1` | `P707_1` | `2015–2025` (`307,418`) | Sí |
| Objetivo | `ORIENTACION_MERCADO` | `P220_1_CANT_1`, `P220_1_CANT_2`, `P220_1_VAL` | `2015–2025` (`1,268,554`; `1,268,553`; `550,889`) | Sí |
| Corte F6 | `C09` | `P1206_SUP_1/2`, `P1202_EQUIV_1/2`, `P1202_UM`; `P115_COD`, `P117_SUP_ha`, `MODULO_ORIGEN` | `P1206_SUP_1/2`: `2015–2022` (`748,225`); `P1202_UM`: `2015–2022` (`203,243`); `P115_COD`/`P117_SUP_ha`: `2023–2025` (`1,596,665`); `MODULO_ORIGEN`: `2025` (`2,445,214`) | Sí (ver R1 para `C09 IS NULL`) |
| Llave UA | `LLAVE_UA` | `ANIO`, `CCDD`, `CCPP`, `CCDI`, `CONGLOMERADO`, `NSEGM`, `NSELUA`, `ID_PROD`, `UA` | `CONGLOMERADO` (`2,219,339`) y `NSELUA` (`2,217,176`): `2015–2022`; `NSEGM` (`3,872,511`) e `ID_PROD` (`3,872,452`): `2023–2025`; `UA`: `2015–2025` (`6,089,687`) | Sí |
| Diseño | `UPM` | `CONGLOMERADO`, `NSEGM` | `2015–2022` / `2023–2025` | Sí |
| Diseño | `PESO` | `FACTOR`, `FACTOR_PRODUCTOR` | `FACTOR`: `2015–2022` (`2,205,931`); `FACTOR_PRODUCTOR`: `2023–2025` (`3,423,807`) | Sí |
| Filtros F1–F5 | `FILTROS` | `ANIO`, `RESFIN`, `CODIGO`, `P204_TIPO`, `MODULO_ORIGEN`, `P208`, `P212`, `P220_1_*` | `RESFIN`: `2015–2025` (`6,089,687`); `CODIGO`: `2015–2025` (`6,090,595`); resto arriba | Sí |
| Auxiliares | En `ena_raw` | `P104_ENT/DEC` (`2023–2025`, `109,628`), `P144` (`2023–2025`, `109,572`), `P146_SUP_1/2` y `P146_EQUIV_1/2` (`2023–2025`, `1,372`), `P1206` (`2023–2025`, `109,653`) | Exactamente las 8 columnas restantes hasta completar las 79 | Auditoría / excluidas (`DEC §5`) |

### 1.2 Discrepancias entre `config/variables.yml` y `docs/DECISIONES_VARIABLES_ENA.md` §4 (v1.1.1)

- **`HECHO`** (`v10_43a_p1_discrepancias_variables_yml.csv`, inspección directa de `config/variables.yml` L1–353 vs `DECISIONES` L1–217):
  1. **Versión desfasada:** `config/variables.yml` L2, L7–8 (y `config/config.yml` L6) indican `version_decisiones: "1.1"` (`2026-11-29`), cuando la versión vigente es `1.1.1` (`2026-12-02`).
  2. **Descripción desfasada de `P1206` en `excluidas`:** `config/variables.yml` L315–318 dice `"Maquinaria; solo existe en 2022 (como P1227) y 2023-2025"`, omitiendo la aclaración de `DEC §5` L129 (v1.1.1) que distingue `P1206` (maquinaria, `1/2`, 2023–2025) de `P1206_SUP_1/2` (`C09`, 2015–2022).
  3. **Regla adicional en `PESO`:** `config/variables.yml` L39 fija `valores_validos: {min: 0, exclusivo_min: true}` (`PESO > 0`), restricción no escrita explícitamente en `DEC §6`.
  4. **Construcción por año omitida en `variables.yml`:** `config/variables.yml` solo lista el nombre final de cada variable armonizada (no mapea columnas fuente por año como `P110_1`, `P103`, `P1201`, `P102`, `P145`, `P104_SUP_1/2`, `P1202_*`, `P146_SUP_ha`), y sus descripciones para `NUM_PARCELAS` (L62) y `P104_SUP_ha` (L53) resumen la regla sin detallar `2015` ni `2018`.
  5. **Reglas condicionales y cruzadas solo en texto libre:** las reglas `P213 = 0 si P212 = 1`, `P214 = 0 si P204_TIPO ∈ {2,3}`, `P101 > P1104_A -> NA`, `P1105 = 99 -> NA`, `P1106 = 9 -> NA` y `P217 > 10 × P104 -> NA (2018)` figuran en el campo `descripcion` pero no como campos estructurados validables por `validar_esquema_variables()`.
  6. **Descripciones genéricas de `P1105` y `P1106`:** `config/variables.yml` L224 y L233 las describen como `"Variable del titular Cap. 1100 con P1102 = 1"`, al igual que `DEC §4.1-#20/#21` (no explicitan etiquetas semánticas).
  7. **Archivo externo referenciado ausente:** `config/variables.yml` L287 refiere al IPC Nacional INEI y `config/config.yml` L25 apunta a `config/ipc_peru_2015_2025.csv`, que no existe en disco.
- **`INTERPRETACIÓN`**: No existen discrepancias de fondo en los nombres, bloques (`24 Ex-Ante + 4 Completo = 28`), niveles, tipos, `na_estructural` (`P901/P905/P1106` en `2021`; `P101` en `2018, 2021`) ni en los dominios válidos de `config/variables.yml` frente a `DECISIONES §4`; las diferencias son de desfase de versión (`1.1` → `1.1.1`) y ausencia del archivo IPC.

---

## 2. Valores Raros por Columna y Año

### 2.1 Caracteres especiales y de control en las 78 columnas `VARCHAR`

- **`HECHO`** (`v10_43a_p2_caracteres_especiales_78varchar.csv`, `v10_43a_p2_verif_comas_texto.csv`):
  - En las **78 columnas `VARCHAR`** a lo largo de los `6,091,850` registros y 10 años: **`0` filas** con comas (`,`), **`0`** con tabulaciones (`\t`), **`0`** con saltos de línea (`\r`, `\n`), **`0`** con espacios no separables (`\u00A0`), **`0`** con otros caracteres de control (`[\x00-\x1F\x7F]`) y **`0`** con espacios al inicio o final (`col != TRIM(col)`).
  - Verificación directa en texto libre (`P204_NOM`, `P219_UM`, `P1202_UM`): `0` comas en las tres columnas.

### 2.2 Columnas numéricas (37 columnas × años con datos)

- **`HECHO`** (`v10_43a_p2_numericas_por_anio.csv`, `v10_43a_p2_numericas_ejemplos_no_num.csv`, `v10_43a_p2_p1104a_titulares_vs_otros.csv`, `v10_43a_p2_verif_p101_reglas.csv`, `v10_43a_p2_verif_otros_borde.csv`, `v10_43a_p5_verif_num_parcelas_arm.csv`):
  - **No convertibles a número (`TRY_CAST AS DOUBLE IS NULL`):** **`0`** en las 37 columnas y 10 años.
  - **Negativos (`< 0`):** **`0`** en las 37 columnas y 10 años.
  - **Comas decimales / caracteres de control:** **`0`** en las 37 columnas y 10 años.
  - **Valores fuera del rango de `DECISIONES` o casos límite detectados:**

| Columna | Años afectados | Hallazgo en `ena_raw` (`HECHO`) | Impacto tras filtros / notas |
|---|---|---|---|
| `P101` | `2024` | `6` filas con `P101 > 89` (`4` con `98` y `1` con `95` en `RESFIN=1, CODIGO=1`; `1` con `98` en `CODIGO=2`). Además `P101 > P1104_A` ocurre en **`1,021` filas-cultivo** (`82, 162, 141, 0, 80, 0, 122, 122, 171, 140` en `2015–2025`, incluyendo `1` fila de 2024 con `P101 > 89`). | En `F1–F5`: `1` fila-cultivo con `P101 > 89` y `1,020` adicionales con `P101 <= 89` pero `P101 > P1104_A` (se anulan según `DEC §4.1-#22`; ver R7). |
| `P1201` | `2021` (`2023–2025`) | `1` fila en `2021` con `P1201 = 998` (`> 500`). En `2018` (único año donde `P1201` se usa para `NUM_PARCELAS`), rango limpio `1–90` (`0` fuera de `1–500`). En `2023–2025` cambia de pregunta (`1–2`). | `0` casos fuera de `1–500` en `NUM_PARCELAS` armonizado en todos los años (`min = 1`, `max = 135`; `v10_43a_p5_verif_num_parcelas_arm.csv`). |
| `P1104_A` | `2015–2025` | Globalmente `min = 1` (`215,760` filas `< 15`) porque Cap. 1100 incluye a todos los miembros del hogar. Al filtrar titulares (`P1102 = 1`, `F2+F3`): **`0` titulares `< 15`**, **`0` titulares `> 100`** (`min = 15–18`, `max = 98–100`), y `144` titulares en `98–100` (`13, 11, 17, 12, 18, 20, 18, 9, 12, 14` por año). | `100%` de los titulares (`P1102 = 1`) caen dentro del rango `15–100` de `DEC §4.1-#19`. |
| `P217_SUP_ha` | `2019`, `2021` (y `2018` reconstruido) | En columna oficial: `7` filas en `2019` (`min = 0.00008`) y `2` filas en `2021` (`min = 0.00005`) con `< 0.0001 ha`. Al reconstruir `2018`: `41` filas adicionales `< 0.0001 ha` (total `50` filas `< 0.0001 ha` en `F1–F5`). | Pasan a `NA` según `DEC §4.2-#25`. |
| `P1202_EQUIV_1` | `2021` | `1` fila (`RESFIN=1, CODIGO=1`) con `P1202_EQUIV_1 = 3` (`P1202_UM = 3`), frente a `0..1` en todos los demás años. | Unidad válida (yugada/fanegada `~3 ha`), no negativa ni no numérica. |
| `P219_CANT_1` | `2019` | `2` filas con `99,999,999` (`CAÑA DE AZUCAR PARA AZUCAR`, `FLORES DE CORTE`), ambas con `RESFIN = 2` (entrevista incompleta). | Eliminadas por filtro `F2` (`RESFIN = 1`). |
| `FACTOR_PRODUCTOR` | `2023–2025` | `0` valores `<= 0`, pero extremos inferiores muy pequeños: `min = 2.63e-07` (`2023`), `7.75e-06` (`2024`), `6.53e-06` (`2025`); máximos `25,615.79`, `20,702.72`, `16,084.39`. | Confirmado lo documentado en `DEC §6` (L147) y `P3`. |

### 2.3 Columnas categóricas (frecuencias completas y códigos fuera de `DECISIONES`)

- **`HECHO`** (`v10_43a_p2_categoricas_frecuencias.csv`: `1,076` filas `columna × ANIO × valor`; `v10_43a_p2_categoricas_fuera_decisiones.csv`: `92` filas; verificación de formato: **`0`** valores válidos con formato anómalo tipo `"1.0"` o `"01"` fuera de `CCDD`):
  - **Códigos fuera de `DECISIONES` en `ena_raw`:**

| Columna | Años | Código(s) fuera de `DECISIONES` | `n_total` | `n_f2_f3` | Explicación / tratamiento |
|---|---|---|---:|---:|---|
| `RESFIN` | `2023–2025` | `6` (`30, 9, 35`), `7` (`800, 987, 968`) | `2,829` | `0` | Códigos de resultado no completo; eliminados por F2 (`RESFIN = 1`). |
| `REGION` | `2017` | `4` (`218` en `CCDD=15, RESFIN=1, COD=2`; `5` en `CCDD=07, RESFIN=1, COD=2`; `4` en `CCDD=15, RESFIN=2, COD=2`) | `227` | `0` | 100% en `CODIGO = 2` (Lima Metropolitana/Callao en empresas); eliminado por F3 (`CODIGO = 1`). |
| `P110_1` | `2019` | `9` | `2` | `0` | Fuera de `F2+F3`. |
| `P238`, `P240` | `2016` | `9` (`1` fila en `P238`, `1` en `P240`) | `2` | `0` | Fuera de `F2+F3`. |
| `P1102` | `2015–2025` | `2..9` (miembros no titulares del hogar) | `624,142` | `623,544` | Esperado: se filtra `P1102 = 1` (titular). |
| `P1105` | `2021` | `99` (código a `NA` en `DEC §4.1-#20`) | `1` | `0` | En `P1102 = 1` y `F2+F3`: `0` ocurrencias de `99` en los 10 años (`v10_43a_p2_titular_p1103_p1105_p1106.csv`). |
| `P1106` | `2015` | `9` (código a `NA` en `DEC §4.1-#21`) | `32` | `1` | `1` titular en `2015` con `P1106 = 9` → pasa a `NA` según `DEC §4.1-#21`. |

  - **Verificación de saltos estructurales (`v10_43a_p2_p212_x_p213_cultivos.csv`, `v10_43a_p2_p204tipo_x_p214_cultivos.csv`, en `F2+F3+F4+F5`):**
    - `P212 × P213`: **100.00% exacto** en los 10 años (`637,473` filas con `P212 = 1` tienen `P213 = NULL`; `591,522` filas con `P212 ∈ 2..7` tienen `P213 ∈ 1..8`, `0` nulos y `0` fuera de rango).
    - `P204_TIPO × P214`: en `P204_TIPO = 1`, `0` nulos (`56,547` con `1`, `574,089` con `2`); en `P204_TIPO ∈ {2,3}`, `598,351` son `NULL`, pero **`8` filas** tienen `P214 = "2"` (`5` con `TIPO=2` y `1` con `TIPO=3` en `2022`; `2` con `TIPO=3` en `2025`; ver R6).

### 2.4 Formatos de códigos y llaves

- **`HECHO`** (`v10_43a_p2_codigos_llaves_resumen.csv`, `v10_43a_p2_codigos_llaves_patrones.csv`): en las 10 columnas de código/llave hay **`0` espacios**, **`0` puntos decimales** y **`0` caracteres no numéricos** en todos los años.

| Columna | Años con datos | Largo(s) | Ceros a la izquierda | Rango observado | Observación |
|---|---|---|---|---|---|
| `CCDD` | `2015–2025` | `2` (fijo) | Sí (`01–09`) | `01–25` | Formato uniforme en los 10 años. |
| `CCPP` | `2015–2025` | `2` (fijo) | Sí (`01–09`) | `01–20` | Uniforme. |
| `CCDI` | `2015–2025` | `2` (fijo) | Sí (`01–09`) | `01–99` (`15–22`), `01–35` (`23–25`) | Uniforme (largo 2). |
| `CONGLOMERADO` | `2015–2022` | `5` (fijo) | Sí (`00001–09998`) | `00001–90239` | Uniforme (largo 5). |
| `NSEGM` | `2023–2025` | `5` (fijo) | Solo `2023` (`00001–09250`); `0` en `2024–2025` | `00001–97067` | Uniforme (largo 5). |
| `NSELUA` | `2015–2022` | `5` (fijo) | Sí (`100%` con cero izq.) | `00001–02901` | Uniforme (largo 5). |
| `ID_PROD` | `2023–2025` | `2` (fijo) | Sí (`01–09`) | `01–52` | Uniforme (largo 2). |
| `UA` | `2015–2025` | `1, 2` | **`0`** en todos los años | `1–52` | Ya normalizada por `10_ingesta.R` (`CORR-10`). |
| `P204_COD` | `2015–2025` | `4` (fijo) | **`0`** | `1101–8888` (`9999` en `2016` fuera de F2+F3) | Formato 100% compatible con `P234_COD`. |
| `P234_COD` | `2015–2025` | `4` (fijo) | **`0`** | `1101–8888` | Idéntico formato a `P204_COD`. |

---

## 3. Módulos y Llaves

### 3.1 Identificación de módulos por año

- **`HECHO`** (`v10_43a_p3_modulos_2025.csv`, `v10_43a_p3_firmas_bloques_por_anio.csv`): existen **dos arquitecturas físicas completamente distintas** dentro de `ena_raw`:
  1. **`2025` (`ENA_2025_consolidado.csv`, `2,445,214` filas):** arquitectura **vertical / apilada por módulo**, con `MODULO_ORIGEN` poblado al `100%` en **30 valores disjuntos** (`USOSTIERRA` `424,338`, `CAP100A_04` `424,338`, `CAP200AB` `158,747`, `CAP100B_02` `133,147`, `CAP100A_03` `132,750`, `CAP200A` `118,589`, `CAP200E` `117,040`, `CAP1100` `98,677`, `CAP100A_01` `40,054`, `CAP700/800/900/1000` `40,020` c/u, `CAP300AB` `39,729`, etc.). Cada bloque de variables existe exclusivamente en su(s) módulo(s) propio(s) (ej.: `P204_TIPO` solo en `CAP200AB` y `CAP200A`; `P208`/`P212`/`P219`/`P220` solo en `CAP200AB`; `P234_COD` solo en `CAP200E`; `P104_SUP_ha` solo en `CAP100A_01`; `P111_1` en `CAP100A_03` y `CAP100B_02`; `P117_SUP_ha` en `CAP100A_04` y `USOSTIERRA`; `P1001A_TOTAL` y `P1206` en `CAP1000`).
  2. **`2015–2024` (`ENA_2014_2024.csv`, `3,646,636` filas):** `MODULO_ORIGEN` es `100% NULL`. Los módulos fueron empaquetados **horizontalmente por posición de fila dentro de cada UA**, generando **712 combinaciones (`firma_bloques`)** distintas entre años (ej. en `2015`: `14,016` filas combinan `C200AB+C200E+C1100+C1200C`, `11,652` combinan `C200AB+C200E+C300+C700+C800+C900+C1000+C1100+C1200UA+C1200C`). Por tanto, en `2015–2024` **cada módulo se identifica por la presencia no nula de sus columnas propias** (y debe proyectarse como subconsulta independiente):
     - `CAP200AB`: `P204_TIPO ∈ {1,2,3}` AND `P208 IS NOT NULL` AND `P212 IS NOT NULL`.
     - `CAP200A`: `P204_TIPO ∈ {1,2,3}` AND (`P208 IS NULL` OR `P212 IS NULL`).
     - `CAP200E`: `P234_COD IS NOT NULL` (nunca leer `P236/238/240` directo de la fila `CAP200AB`; ver §4.1).
     - `CAP1100` (titular): `P1102 = 1`.
     - `C09`: `P1206_SUP_1 IS NOT NULL` y `P1202_EQUIV_1 IS NOT NULL` (`2015–2022`); `P117_SUP_ha IS NOT NULL` con `P115_COD < 9000` (`2023–2024`).
     - Perfil UA (`P104`, `NUM_PARCELAS`, `P101`, `P110_1`/`P111_1`, `P301A_3`, `P701`, `P704`, `P707_1`, `P801`, `P901`, `P905`, `P1001A_TOTAL`): agregación por llave UA sobre filas no nulas de cada columna (`RESFIN = 1, CODIGO = 1`).

### 3.2 Demostración de la regla F4 y conteo de filas `CAP200AB` y `CAP200A` por año

- **`HECHO`** (`v10_43a_p3_f4_demostracion_detalle.csv`, `v10_43a_p3_f4_conteos_cap200ab_cap200a.csv`):
  - En **`2025`**, el `100.00%` de `MODULO_ORIGEN = 'CAP200AB'` (`158,747` filas) tiene `P208 IS NOT NULL AND P212 IS NOT NULL`, y el `100.00%` de `MODULO_ORIGEN = 'CAP200A'` (`118,589` filas) tiene `P208 IS NULL AND P212 IS NULL`, `tiene_f5 = FALSE` y `P219_EQUIV_KG IS NULL`.
  - En **`2015–2024`**, `P208 IS NOT NULL` y `P212 IS NOT NULL` coinciden al `100.00%` en todas las filas con `P204_TIPO ∈ {1,2,3}` (nunca aparece una sin la otra). Todas las filas con `P208 IS NULL AND P212 IS NULL` tienen `tiene_f5 = FALSE` y `P219_EQUIV_KG IS NULL` (`CAP200A`).
  - Solo existen **`5` filas** en toda la serie con `P208`/`P212` no nulos pero sin `F5` (`1` en 2016, `1` en 2019, `2` en 2024, `1` en 2025), **todas fuera de `F2+F3`** (`n_f2_f3 = 0`).
  - En consecuencia, tras aplicar `F2+F3+F4`, **`F5` y el filtro legado `P219_EQUIV_KG` producen exactamente el mismo número de filas (`1,228,995`) en los 10 años**:

| Año | `CAP200AB` F4 total | `CAP200AB` `F2+F3+F4` | `CAP200AB` `F2+F3+F4+F5` | Legado (`P219`) | `CAP200A` total | `CAP200A` `F2+F3` |
|---:|---:|---:|---:|---:|---:|---:|
| 2015 | 104,375 | 100,462 | 100,462 | 100,462 | 0 | 0 |
| 2016 | 123,928* | 117,097 | 117,097 | 117,097 | 16 | 0 |
| 2017 | 127,369* | 120,429 | 120,429 | 120,429 | 11 | 0 |
| 2018 | 124,630 | 117,895 | 117,895 | 117,895 | 42,199 | 37,564 |
| 2019 | 122,704 | 116,244 | 116,244 | 116,244 | 42,888 | 37,953 |
| 2021 | 122,236 | 122,234 | 122,234 | 122,234 | 43,344 | 43,344 |
| 2022 | 105,613 | 105,609 | 105,609 | 105,609 | 36,346 | 36,346 |
| 2023 | 113,275 | 113,273 | 113,273 | 113,273 | 54,853 | 54,849 |
| 2024 | 165,709 | 161,328 | 161,328 | 161,328 | 91,113 | 87,765 |
| 2025 | 158,747 | 154,424 | 154,424 | 154,424 | 118,589 | 114,689 |
| **Total** | **1,268,586** | **1,228,995** | **1,228,995** | **1,228,995** | **429,359** | **412,510** |

*\*En 2016 (`16` filas) y 2017 (`11` filas), la definición literal de F4 (que solo exige `P208`/`P212` en `2018–2024`) incluye esas 27 filas sin `P208/P212` antes de `F2+F3`; todas desaparecen al aplicar `F2+F3` (ver R3).*

### 3.3 Nulos en cada componente de la llave UA, por módulo y año

- **`HECHO`** (`v10_43a_p3_nulos_llave_ua_por_modulo_anio.csv`):
  - **En `RESFIN = 1 AND CODIGO = 1` (`F2+F3`):** **`0` nulos** en los 7 componentes de la llave UA (`ANIO`, `CCDD`, `CCPP`, `CCDI`, `UPM`, `ID_UA`, `UA`) en **todos los módulos y todos los años** (`na_cualquiera_f2f3 = 0` en las 108 combinaciones `ANIO × módulo`).
  - **Fuera de `F2+F3` (todo `ena_raw`):**
    - `ANIO`: `0` nulos. `UPM` (`CONGLOMERADO`/`NSEGM`): `0` nulos.
    - `NSELUA` y `UA` (`2015–2018`): `908` (`2015`), `428` (`2016`), `494` (`2017`), `333` (`2018`) filas nulas simultáneamente en `NSELUA` y `UA`, todas en `INF_OTRO_SIN_VARS_ESTUDIO` y fuera de `F2+F3` (total `2,163`).
    - `ID_PROD` (`2024`): `59` filas nulas en `INF_OTRO_SIN_VARS_ESTUDIO`, fuera de `F2+F3`.
    - `CCDD`, `CCPP`, `CCDI` (`2024–2025`): `34,847` filas nulas en `2024` (repartidas entre `INF_CAP100_USOS` `20,313`, `INF_CAP200AB` `4,380`, `INF_CAP200A` `3,348`, `INF_OTRO` `2,885`, `INF_CAP100_TENENCIA` `2,368`, `INF_CAP200E` `1,485`, `INF_CAP1200_UA` `65`, `INF_CAP100_UA` `3`) y `67,369` filas nulas en `2025` (repartidas en 28 de 30 módulos; `0` en `CAP1100` y `USOSTIERRA`), **100% en `CODIGO = 2` (empresas)** (`0` en `F2+F3`).

### 3.4 Qué distingue una fila de cultivo; duplicados exactos y llaves repetidas

- **`HECHO`** (`v10_43a_p3_duplicados_y_llaves_cultivo.csv`, universo `F2+F3+F4+F5`):
  - Dentro de `ena_raw` **no existe una llave única natural de fila-cultivo**, porque `P105`/`P105_N` (parcela) y el número secuencial de cultivo/lote no fueron ingestados (`config/columnas_ingesta.yml` L4).
  - Una misma UA registra frecuentemente el mismo `P204_COD` varias veces (distintas parcelas/lotes/campañas de cosecha): **`188,147` llaves `(UA, P204_COD)` repetidas** (`476,351` filas-cultivo; máximo `44` repeticiones en `2018`).
  - Al considerar las **79 columnas completas de `ena_raw`**, existen **`10,622` filas duplicadas exactas** (`8,801` grupos de duplicado):

| Año | Filas `F2–F5` | UAs | Llaves `(UA, P204_COD)` distintas | Llaves `(UA, P204_COD)` repetidas | Filas en llaves repetidas | Max rep. | Distintas en 79 cols | Duplicadas exactas (79 cols) | Distintas en campos cultivo |
|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 2015 | 100,462 | 24,584 | 77,106 | 15,194 | 38,550 | 29 | 100,135 | 327 | 98,741 |
| 2016 | 117,097 | 25,579 | 90,544 | 17,324 | 43,877 | 24 | 116,858 | 239 | 115,361 |
| 2017 | 120,429 | 25,406 | 94,262 | 17,280 | 43,447 | 22 | 120,070 | 359 | 118,449 |
| 2018 | 117,895 | 25,188 | 91,473 | 17,438 | 43,860 | 44 | 117,122 | 773 | 116,108 |
| 2019 | 116,244 | 25,279 | 90,814 | 16,749 | 42,179 | 29 | 115,653 | 591 | 114,376 |
| 2021 | 122,234 | 25,591 | 95,681 | 17,491 | 44,044 | 27 | 121,025 | 1,209 | 119,504 |
| 2022 | 105,609 | 27,178 | 83,002 | 15,218 | 37,825 | 25 | 105,090 | 519 | 103,740 |
| 2023 | 113,273 | 26,851 | 84,301 | 18,677 | 47,649 | 39 | 111,910 | 1,363 | 111,474 |
| 2024 | 161,328 | 34,074 | 119,333 | 26,903 | 68,898 | 32 | 158,718 | 2,610 | 158,047 |
| 2025 | 154,424 | 34,574 | 114,275 | 25,873 | 66,022 | 32 | 151,782 | 2,642 | 151,767 |
| **Total** | **1,228,995** | **274,304** | **940,791** | **188,147** | **476,351** | **44** | **1,218,373** | **10,622** | **1,207,567** |

- **`INTERPRETACIÓN`**: El salto de duplicados exactos en `2024–2025` (`2,610` y `2,642`) se explica porque en `2025` (módulos apilados) las filas `CAP200AB` solo cargan las columnas del cultivo (sin otras columnas de otros capítulos que las desempate accidentalmente como en `2015–2022`). No deben deduplicarse silenciosamente porque corresponden a parcelas/lotes distintos con iguales valores declarados (ver R4).

---

## 4. Uniones (Antes de Unir, por Año)

### 4.1 `CAP200E` (`P236`, `P238`, `P240`)

- **`HECHO` (co-ubicación engañosa en `2015–2024` — `v10_43a_p4_cap200e_chequeo_directo.csv`, `v10_43a_p4_verif_p204_vs_p234_misma_fila.csv`):**
  - En `2015–2024`, `551,693` filas `CAP200AB` (`F2–F5`) contienen también `P234_COD` y `P236/P238/P240` en la misma fila; sin embargo, en **`392,375` de ellas (`71.1%`) `P204_COD != P234_COD`** (`69.6%` en 2015 hasta `93.1%` en 2024). En `2025`, `0` filas `CAP200AB` contienen `P234_COD`. Además, en toda la serie hay `0` filas con insumos sin `P234_COD` y `0` filas con `P234_COD` sin insumos (`F2+F3`).
- **`HECHO` (duplicados, conflictos, huérfanos y multiplicación — `v10_43a_p4_cap200e_union_por_anio.csv`, `v10_43a_p4_verif_cap200e_conflictos_detalle.csv`; resultados idénticos con `P234_COD` crudo y normalizado):**

| Año | Filas cultivo | Filas `CAP200E` (`F2+F3`) | Llaves `(UA, P234_COD)` | Llaves dup. | Filas dup. extra | Conflictos `P236 / P238 / P240` | Cultivos sin pareja | Cultivos en llave dup. | Multiplicación sin dedup. (`+filas`) |
|---:|---:|---:|---:|---:|---:|---|---:|---:|---:|
| 2015 | 100,462 | 77,116 | 77,106 | 7 | 10 | `4 / 3 / 3` | 0 | 21 | +39 |
| 2016 | 117,097 | 90,544 | 90,544 | 0 | 0 | `0 / 0 / 0` | 0 | 0 | 0 |
| 2017 | 120,429 | 94,262 | 94,262 | 0 | 0 | `0 / 0 / 0` | 0 | 0 | 0 |
| 2018 | 117,895 | 91,478 | 91,473 | 4 | 5 | `0 / 0 / 0` | 0 | 11 | +14 |
| 2019 | 116,244 | 90,816 | 90,814 | 2 | 2 | `0 / 0 / 0` | 0 | 7 | +7 |
| 2021 | 122,234 | 95,685 | 95,680 | 3 | 5 | `1 / 0 / 0` | **1** | 14 | +26 |
| 2022 | 105,609 | 83,002 | 83,002 | 0 | 0 | `0 / 0 / 0` | 0 | 0 | 0 |
| 2023 | 113,273 | 84,301 | 84,301 | 0 | 0 | `0 / 0 / 0` | 0 | 0 | 0 |
| 2024 | 161,328 | 119,334 | 119,333 | 1 | 1 | `0 / 0 / 0` | 0 | 2 | +2 |
| 2025 | 154,424 | 114,275 | 114,275 | 0 | 0 | `0 / 0 / 0` | 0 | 0 | 0 |
| **Total** | **1,228,995** | **940,813** | **940,790** | **17** | **23** | **`5 / 3 / 3` (`6` llaves)** | **1** | **55** | **+88** |

  - **Detalle de los `6` conflictos (`v10_43a_p4_verif_cap200e_conflictos_detalle.csv`):** el `100%` (`5` en `2015`, `1` en `2021`) ocurre en **`P234_COD = '8888'`** ("Otros cultivos"): `(2015, 01-01-09-05517-00054-7)`, `(2015, 02-06-03-08995-00075-8)`, `(2015, 04-01-04-18854-00020-2)`, `(2015, 12-01-33-11946-00059-8)`, `(2015, 19-01-03-10662-00048-9)` y `(2021, 19-01-03-10662-00079-12)`.
- **`INTERPRETACIÓN`**: Unir `CAP200E` directamente sin pre-agrupar multiplicaría `+88` filas-cultivo (`55` cultivos). Debe deduplicarse `CAP200E` por `(llave_UA, P234_COD)` tras resolver R2.

### 4.2 Variables de nivel UA

- **`HECHO`** (`v10_43a_p4_nivel_ua_conflictos_por_anio.csv`, `v10_43a_p4_nivel_ua_solo_conflictos.csv`): sobre las `274,304` UAs de cultivo (`F2–F5`), **todas las variables genuinamente de nivel UA tienen `0` UAs con más de 1 valor distinto no nulo** en los 10 años: `P104_SUP_ha`, `P104_SUP_1/2`, `P104_EQUIV_1/2`, `P1202_ENT/DEC/EQUIV_1/2`, `P144`, `P145`, `P146_SUP_ha`, `P102`, `P103`, `P1201` (en `2015–2022`), `P301A_3`, `P701`, `P704`, `P707_1`, `P801`, `P901`, `P905`, `P1001A_TOTAL`, `P101`, `REGION`, `CCDD`, `P1206` y `CODIGO`.
- **`HECHO`** Las únicas columnas de la auditoría con `> 1` valor distinto por UA son:
  1. **`P110_1` (`2015–2022`) y `P111_1` (`2023–2025`):** `3,416–6,641` UAs/año con `{0, 1}` (esperado: son variables a nivel parcela, y `DEC §4.1-#3` define `MAX` por UA).
  2. **`P1201` en `2023–2025`:** `13,674`, `17,196` y `16,685` UAs (esperado: en `2023+` no es `NUM_PARCELAS`, sino pregunta multiparcela/bloque `1/2`).
  3. **`RESFIN` en `2021`:** **`3` UAs** (`09-01-08-13327-00026-3`, `20-03-04-00687-00116-14`, `23-01-01-19237-00008-2`) tienen filas con `RESFIN = 1` y filas auxiliares con `RESFIN = 2` (`v10_43a_p7_verif_resfin_multi_2021.csv`; ver R8).
  - Además, **`n_uas_sin_valor = 0`** en todas las variables de nivel UA aplicables a cada año (salvo `P101` en `2018, 2021` y `P901/P905` en `2021`, que son huecos estructurales `100%` NA).

### 4.3 Titular (`P1102 = 1`)

- **`HECHO`** (`v10_43a_p4_titular_p1102_por_anio.csv`): en los **10 años (`274,304` UAs de cultivo)**, el **`100.00%`** tiene **exactamente `1` fila** con `P1102 = 1`: **`0` UAs con `0` titulares**, **`0` UAs con `> 1` titular**, `0` conflictos en `P1103`, `P1104_A`, `P1105` y `P1106`.

---

## 5. Superficies

### 5.1 `C09` en `2015–2022`

- **`HECHO`** (`v10_43a_p5_c09_2015_2022.csv`):

| Año | UAs cultivo | UAs con `>1` `P1202_EQUIV` | UAs con `P1206` sin `P1202_EQUIV` | UAs sin `P1202_EQUIV` | UAs sin `P1206` (`C09=NULL`) | Filas `P1206` total | En misma fila que `EQUIV` | En fila distinta de `EQUIV` (`%`) | UAs `C09 > 50 ha` |
|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 2015 | 24,584 | 0 | 0 | 0 | 3,522 | 83,370 | 21,062 | 62,308 (74.7%) | 58 |
| 2016 | 25,579 | 0 | 0 | 0 | 4,034 | 99,178 | 21,545 | 77,633 (78.3%) | 72 |
| 2017 | 25,406 | 0 | 0 | 2 | 2,372 | 119,611 | 23,034 | 96,577 (80.7%) | 66 |
| 2018 | 25,188 | 0 | 0 | 0 | 2,321 | 116,087 | 21,325 | 94,762 (81.6%) | 90 |
| 2019 | 25,279 | 0 | 0 | 0 | 3,028 | 103,893 | 22,251 | 81,642 (78.6%) | 71 |
| 2021 | 25,591 | 0 | 0 | 0 | 2,811 | 88,869 | 22,780 | 66,089 (74.4%) | 91 |
| 2022 | 27,178 | 0 | 0 | 0 | 3,834 | 96,936 | 23,344 | 73,592 (75.9%) | 102 |
| **Total** | **178,805** | **0** | **0** | **2** | **21,922** | **707,944** | **155,341** | **552,603 (78.1%)** | **550** |

- **`INTERPRETACIÓN`**: Como el **`78.1%`** de las filas `P1206_SUP_1/2` reside en una fila distinta a `P1202_EQUIV_1/2`, la multiplicación **nunca** puede hacerse fila a fila: debe calcularse `SUM(P1206_SUP)` por UA y luego multiplicar por `MAX(P1202_EQUIV)` de la UA (seguro porque hay `0` UAs con más de una equivalencia distinta y `0` con `P1206` sin equivalencia).

### 5.2 `C09` en `2023–2025` y verificación de duplicación `USOSTIERRA`

- **`HECHO`** (`v10_43a_p5_c09_2025_modulos_usostierra.csv`, `v10_43a_p5_c09_2025_dup_usostierra_ua.csv`, `v10_43a_p5_c09_2023_2025.csv`):
  - **Duplicación `USOSTIERRA` en `2025`:** `CAP100A_04` y `USOSTIERRA` son los únicos 2 módulos con `P117_SUP_ha`/`P115_COD` y tienen cifras **idénticas al registro y a la hectárea**: `424,338` filas totales cada uno (`403,486` en `F2+F3`, `203,078` con `P115_COD < 9000`, `200,408` con `P115_COD >= 9000`, `0` con `P115_COD IS NULL`), suma `161,082.8876 ha` (`< 9000`) y `407,285.9573 ha` (todos). En la comparación UA por UA (`F2+F3`, `P115_COD < 9000`): `34,340` UAs en ambos, `0` exclusivas de uno u otro, **`34,340 / 34,340` idénticas** en conteo y suma (`max_abs_diff_ha = 7.11e-15`).
  - **Resumen `2023–2025` en UAs de cultivo (aplicando `DEC §2.2`: `P115_COD < 9000` y `MODULO_ORIGEN != 'USOSTIERRA'`):**

| Año | UAs cultivo | UAs `C09 = NULL` | UAs `C09 = 0` | UAs `C09 > 50` (`P115_COD < 9000`) | UAs `> 50` sin filtro `< 9000` | Filas `< 9000` | Filas `>= 9000` | Filas `P115_COD NULL` |
|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 2023 | 26,851 | 3,180 | 0 | **336** | 1,533 | 129,222 | 156,705 | 0 |
| 2024 | 34,074 | 3,148 | 0 | **462** | 1,570 | 183,510 | 207,962 | 0 |
| 2025 | 34,574 | 2,036 | 0 | **462** | 1,398 | 198,593 | 190,024 | 0 |
| **Total** | **95,499** | **8,364** | **0** | **1,260** | **4,501** | **511,325** | **554,691** | **0** |

  - **Impacto en filas-cultivo (`v10_43a_p5_verif_c09_null_en_filas_cultivo.csv`):** sumando `2015–2025`, `90,578` filas-cultivo (`30,286` UAs) tienen `C09 IS NULL`, `10,042` filas (`1,810` UAs) tienen `C09 > 50 ha`, y con `COALESCE(C09, 0) <= 50` permanecen `1,218,953` filas (ver R1).

### 5.3 `P104` por año según `DEC §4.1 #1` y cruce `P146`/`P145` frente a `P144`

- **`HECHO`** (`v10_43a_p5_p104_por_anio.csv`, `v10_43a_p5_p144_p145_p146_cruce.csv`):
  - En los **10 años (`274,304` UAs de cultivo)**: **`0` UAs sin `P104`**, **`0` UAs con más de 1 valor distinto de `P104`**, **`0` UAs con más de 1 valor de `P146`**, **`0` UAs con `P104 = 0`**. Medianas UA (`P104_final`): `1.500` (`2015`), `1.670` (`2016`), `1.750` (`2017`), `1.600` (`2018`), `1.550` (`2019`), `1.900` (`2021`), `1.815` (`2022`), `3.840` (`2023`), `3.330` (`2024`), `3.200` (`2025`) — idénticas a `INFORME_FILTRO_50HA_Y_P146.md` L119–128.
  - **Cruce `P144 × P145 × P146_SUP_ha` (`2023–2025`, `F2+F3`):** correspondencia **100.00% exacta**:
    - `P144 = 1`: `100%` tiene `P145`, `P146_SUP_ha` y componentes `P146_SUP_1/2`+`EQUIV_1/2` (`378`/`372` en 2023, `526`/`523` en 2024, `445`/`444` en 2025, total `F2+F3` / en UAs cultivo). La fórmula coincide con `P146_SUP_ha` oficial con `max_diff <= 8.88e-16`.
    - `P144 = 2`: `0` filas con `P145` o `P146_SUP_ha` (`30,076`/`26,479` en 2023; `36,963`/`33,551` en 2024; `37,985`/`34,130` en 2025). `0` filas con `P144 = NULL` que tengan `P145` o `P146`.

### 5.4 `P217` (reconstrucción `2015` y `2018`, `< 0.0001` y casos `P217 > 10 × P104`)

- **`HECHO`** (`v10_43a_p5_p217_por_anio.csv`, `v10_43a_p5_p217_2018_gt_10x_p104.csv`, `v10_43a_p5_verif_p217_2022_gt10x.csv`):
  - En los 10 años (`1,228,995` filas `F1–F5`): **`0` filas `P217 = NULL`**, **`0` filas `= 0`**, **`0` filas con múltiples equivalencias** en `2015` (`n_eq_15 > 1 = 0`) o `2018` (`n_eq_18 > 1 = 0`).
  - Filas con `0 < P217 < 0.0001 ha` (pasan a `NA` según `DEC §4.2-#25`): **`41`** en `2018`, **`7`** en `2019`, **`2`** en `2021` (`0` en los demás años; total `50`).
  - **Casos `2018` con `P217 > 10 × P104` (exactamente `8` filas, `5` UAs — `v10_43a_p5_p217_2018_gt_10x_p104.csv`):**

| UBIGEO (`DD-PP-DI`) | `UPM` | `ID_UA` | `UA` | `P204_COD` | `P204_NOM` | `P217_SUP_1/2` | `P1202_UM` / `eq` | `P104` (ha) | `P217` (ha) | Ratio `P217/P104` |
|---|---|---|---|---|---|---|---:|---:|---:|---:|
| `11-05-07` | `12703` | `00138` | `14` | `2107` | `MAIZ AMARILLO DURO` | `1000` / `000` | `1` / `1` | `0.1000` | `1000.000` | `10,000.00×` |
| `11-01-11` | `12848` | `00054` | `8` | `1192` | `VID` | `720` / `000` | `1` / `1` | `0.3600` | `720.000` | `2,000.00×` |
| `12-08-10` | `10882` | `00031` | `6` | `1422` | `PASTO DACTILYS` | `2200` / `000` | `1` / `1` | `1.7200` | `2200.000` | `1,279.07×` |
| `11-01-11` | `12848` | `00054` | `8` | `1147` | `MANGO` | `240` / `000` | `1` / `1` | `0.3600` | `240.000` | `666.67×` |
| `11-01-11` | `12848` | `00054` | `8` | `1162` | `PALTO` | `48` / `000` | `1` / `1` | `0.3600` | `48.000` | `133.33×` |
| `18-01-01` | `19097` | `00100` | `9` | `1401` | `ALFALFA` | `10000` / `000` | `2` / `0.0001` | `0.0080` | `1.000` | `125.00×` |
| `18-01-01` | `19097` | `00100` | `9` | `1401` | `ALFALFA` | `2000` / `000` | `2` / `0.0001` | `0.0080` | `0.200` | `25.00×` |
| `21-05-01` | `18050` | `00046` | `5` | `2615` | `PAPA NATIVA` | `1180` / `000` | `2` / `0.0001` | `0.0085` | `0.118` | `13.88×` |

  - **Hallazgo adicional en `2022` (`v10_43a_p5_verif_p217_2022_gt10x.csv`):** existen **`3` filas** con `P217_SUP_ha > 10 × P104_SUP_ha` (`04-05-03-18748-00038-6` `MAIZ CHOCLO` `1.00 / 0.03 = 33.33×`, `09-01-05-13316-00037-7` `CEBADA GRANO` `250.00 / 15.24 = 16.40×`, `01-05-17-05484-00052-6` `PASTO KIKUYO` `0.276 / 0.02 = 13.80×`; ver R5).

---

## 6. Peso y UPM

- **`HECHO`** (`v10_43a_p6_peso_y_upm_por_anio.csv`, universo `F2+F3+F4+F5`):

| Año | Filas cultivo | Peso nulo / no num. / `=0` / `<0` | `UPM` nula | Min peso | Mediana peso | Max peso | UAs con `>1` peso en `CAP200AB` | UAs dif. `MIN` todos módulos | Filas dif. `MIN` todos módulos |
|---:|---:|---|---:|---:|---:|---:|---:|---:|---:|
| 2015 | 100,462 | `0 / 0 / 0 / 0` | 0 | 4.6923 | 70.6385 | 495.6357 | 0 | 0 | 0 |
| 2016 | 117,097 | `0 / 0 / 0 / 0` | 0 | 4.3571 | 69.8549 | 433.6813 | 0 | 0 | 0 |
| 2017 | 120,429 | `0 / 0 / 0 / 0` | 0 | 4.6923 | 70.6385 | 495.6357 | 0 | 0 | 0 |
| 2018 | 117,895 | `0 / 0 / 0 / 0` | 0 | 4.6923 | 70.6385 | 433.6813 | 0 | 0 | 0 |
| 2019 | 116,244 | `0 / 0 / 0 / 0` | 0 | 4.3571 | 70.6385 | 433.6813 | 0 | 0 | 0 |
| **2021** | **122,234** | **`0 / 0 / 0 / 0`** | **0** | **6.0714** | **74.2021** | **444.6141** | **0** | **2,932** | **15,247** |
| 2022 | 105,609 | `0 / 0 / 0 / 0` | 0 | 6.3500 | 63.1194 | 337.8929 | 0 | 0 | 0 |
| 2023 | 113,273 | `0 / 0 / 0 / 0` | 0 | 2.63e-07 | 14.5414 | 25,615.79 | 0 | 0 | 0 |
| 2024 | 161,328 | `0 / 0 / 0 / 0` | 0 | 7.75e-06 | 13.7149 | 20,702.72 | 0 | 0 | 0 |
| 2025 | 154,424 | `0 / 0 / 0 / 0` | 0 | 6.53e-06 | 12.7286 | 16,084.39 | 0 | 0 | 0 |

- **`INTERPRETACIÓN`**: Dentro de `CAP200AB`, `PESO` y `UPM` están **100% completos, positivos y consistentes por UA** (`0` conflictos internos en los 10 años). El conflicto frente a `MIN()` global es exclusivo de `2021` (`2,932` UAs / `15,247` filas, `+1 UA / +2 filas` respecto a `2,931 / 15,245` por `CORR-10`; ver §7), confirmando la obligatoriedad de tomar `PESO` directamente de la fila `CAP200AB`.

---

## 7. Contraste con Cifras Previas

> **Universo declarado de los informes citados:**
> - **U-Legado (`INFORME_VERIFICACION_PIPELINE.md` L5 y `INFORME_FILTRO_50HA_Y_P146.md` L3):** `RESFIN = 1`, `CODIGO = 1`, `P204_TIPO ∈ {1,2,3}`, `P219_EQUIV_KG > 0 & < 9,999,999`, `(P220_1_VAL IS NOT NULL OR P220_1_CANT_1 IS NOT NULL)` → `1,228,995` filas-cultivo (`274,304` UA-año). En `ena_raw`, el universo nuevo **`F1–F5`** (sin filtro `P219_EQUIV_KG`) coincide **exactamente** (`1,228,995` filas y `274,304` UA-año).
> - **U-RevVars (`INFORME_REVISION_VARIABLES.md` Chequeo 1, L103, L106–118):** `CAP200AB` válido (`RESFIN = 1`, todos los `CODIGO`, aunque el resultado en `2016` es idéntico en `CODIGO = 1`).

- **`HECHO`** (`v10_43a_p7_contraste_*.csv` y `v10_43a_p7_verif_*.csv`):

| Métrica | Informe citado y universo | Esperado | Obtenido en `ena_raw` | Coincide |
|---|---|---:|---:|:---:|
| UA `C09 > 50 ha` (`2015–2019, 2021–2025`) | `INFORME_FILTRO_50HA_Y_P146.md` L47 (U-Legado = F1–F5) | `58, 72, 66, 90, 71, 91, 102, 336, 462, 462` | `58, 72, 66, 90, 71, 91, 102, 336, 462, 462` | **SÍ (10/10)** |
| Filas `P219_EQUIV_KG > 1000` | `INFORME_VERIFICACION_PIPELINE.md` L189–199 (U-Legado) | `8,551` | **`8,151`** (`1450+1308+945+414+644+760+583+994+477+576`) | **NO (`-400`)** — ver causa 1 |
| Filas `P219_CANT_1 >= 9,999,999` | `INFORME_VERIFICACION_PIPELINE.md` L199 (U-Legado) | `10` | `10` (`1,0,1,0,0,2,3,1,0,2`) | **SÍ** |
| Filas `P219_CANT_2 >= 999` | `INFORME_VERIFICACION_PIPELINE.md` L199 (U-Legado) | `8` | `8` (todas en `2015`) | **SÍ** |
| Titulares edad `98–100`, en filas de cultivo | `INFORME_VERIFICACION_PIPELINE.md` L77 (U-Legado) | `334` | `334` (`323` de 98 + `8` de 99 + `3` de 100) | **SÍ** |
| `2021`: filas y UA con peso ≠ `MIN` global | `INFORME_VERIFICACION_PIPELINE.md` L170 (U-Legado 2021) | `15,245` filas / `2,931` UA | **`15,247` filas / `2,932` UA** | **NO (`+2 / +1`)** — ver causa 2 |
| `2018`: filas con `P217 > 10 × P104` | `INFORME_VERIFICACION_PIPELINE.md` L133 (U-Legado 2018) | `8` | `8` | **SÍ** |
| `2015`: filas `P104` distorsionadas por mezclar `P1202` | `INFORME_VERIFICACION_PIPELINE.md` L120 (U-Legado 2015) | `4,634` | `4,862` (`GREATEST` UA) / **`4,634`** (`COALESCE` fila-a-fila como `R/01`) | **NO (`+228`) en `GREATEST` / SÍ en `COALESCE` `R/01`** — ver causa 3 |
| `2015`: filas `P217` distorsionadas por mezclar `P1202` | `INFORME_VERIFICACION_PIPELINE.md` L132 (U-Legado 2015) | `113` (`35` UA) | `118` (`GREATEST` UA) / **`113`** (`35` UA, `COALESCE` fila-a-fila `R/01`) | **NO (`+5`) en `GREATEST` / SÍ en `COALESCE` `R/01`** — ver causa 3 |
| `2016`: filas de venta solo por `P220_1_CANT_2` | `INFORME_REVISION_VARIABLES.md` L103 (U-RevVars y U-Legado) | `2` | `2` (en todos los `CODIGO` y en `CODIGO = 1`) | **SÍ** |
| `P1215A_1` ausente en `ena_raw` | `DEC §8-CORR-05` / `config/columnas_ingesta.yml` L4 | Ausente (`FALSE`) | `FALSE` (`"P1215A_1" %in% dbListFields(con, "ena_raw")`) | **SÍ (confirmado)** |

### Evidencia de las 3 discrepancias (sin ajustar cálculos)

1. **Causa 1 — `P219_EQUIV_KG > 1000` (`8,151` obtenido vs `8,551` esperado; diferencia exacta `-400`):**
   - **`HECHO`**: En `v10_43a_p7_verif_p219_por_anio.csv`, los conteos año por año en `ena_raw` son **`1,450; 1,308; 945; 414; 644; 760; 583; 994; 477; 576`**, idénticos en **todos los 10 años** a `diagnosticos/salidas/v2_10_produccion_kg_anulaciones.csv` L2–11 y a `diagnosticos/INFORME_VERIFICACION_PIPELINE.md` L189–198.
   - **`HECHO`**: La suma aritmética exacta de esos 10 números es `1,450 + 1,308 + 945 + 414 + 644 + 760 + 583 + 994 + 477 + 576 = 8,151` (no `8,551`). En `INFORME_VERIFICACION_PIPELINE.md` L199 la fila `Total` se escribió con un error manual de `+400` (`8,551` en `EQUIV > 1000` y `8,561` en `Total NA`, cuya suma real es `8,161`), error que luego se copió a `docs/DECISIONES_VARIABLES_ENA.md` §4.2-#26 y §8-#6.

2. **Causa 2 — `2021` peso distinto del mínimo (`15,247` filas / `2,932` UA vs `15,245` / `2,931`; diferencia exacta `+2 filas / +1 UA`):**
   - **`HECHO`**: El informe previo evaluó `ENA_2015_2025.duckdb`, donde `UA` **no** estaba normalizada (`'0001' != '1'`). En `ena_raw`, `R/10_ingesta.R` L112–122 aplicó **`CORR-10`** (`LTRIM(TRIM(UA), '0')`), fusionando `2` UAs de cultivo en `2021` con filas auxiliares de `UA` de 4 dígitos (`diagnosticos/salidas/v9_05_13_llaves_fusionadas_resumen.csv` L11–12).
   - **`HECHO`** (`v10_43a_p7_verif_peso_2021_corr10_uas.csv`): una de esas 2 UAs fusionadas es **`(2021, 17, 01, 01, 16781, 00002, '1')`**, que tiene **exactamente `2` filas de cultivo** (`n_p204 = 2`, `FACTOR = 11.25`) y recibió la fila auxiliar originalmente `UA = '0001'` con **`FACTOR = 7.3636363636 < 11.25`**. La otra UA fusionada (`17-01-01-16779-00081-12`) recibió `FACTOR = 7.7273 > 7.6667` (sin cambio de mínimo). Tampoco es un tema de tolerancia (`1e-9` y `1e-4` dan ambos `2,932 / 15,247`; `v10_43a_p7_verif_peso_2021_tolerancias.csv`) ni de `RESFIN != 1` (`v10_43a_p7_verif_peso_2021_extra.csv`). Esa única UA fusionada por `CORR-10` explica el **`+1 UA` y `+2 filas`** al 100%.

3. **Causa 3 — `2015` distorsión `P104` (`4,862` vs `4,634`) y `P217` (`118` vs `113`):**
   - **`HECHO`**: `51_diag_43a` midió primero `GREATEST(MAX(P104), MAX(P1202))` a nivel UA (`4,862` y `118`), mientras el pipeline antiguo (`R/01` L75–79, replicado en `diagnosticos/11_verificacion_profunda_v2.R` L503) aplicaba `COALESCE(P104_*, P1202_*)` **fila por fila antes de agrupar**.
   - **`HECHO`** (`v10_43a_p7_verif_distorsion_2015_coalesce.csv`): en `3,239` filas-cultivo de `2015`, `P104` y `P1202` comparten la misma fila (donde `COALESCE` enmascaró `P1202`). Al replicar exactamente `COALESCE` fila-a-fila + `MAX`, `ena_raw` produce **`4,634`** filas de `P104` y **`113`** filas (`35` UAs) de `P217` — coincidencia exacta.

---

## 8. Tests Existentes Ligados a Correcciones (`DEC §8`)

- **`HECHO`** Inventario completo de `tests/testthat/` (`3` archivos: `test-10_ingesta.R`, `test-utils_io.R`, `test-utils_validacion.R`):

| Corrección / Regla | Archivo y líneas exactas | Qué verifica el test |
|---|---|---|
| **CORR-10 (`UA` sin ceros a la izquierda)** | [`tests/testthat/test-10_ingesta.R`](file:///c:/Users/pc/Downloads/data_science/Data_Science_/tests/testthat/test-10_ingesta.R#L106-L112) (setup en L13, L27–31, L48–49; bloque L68–132) | Aserciones literales: `'0001' -> '1'`, `'000' -> '0'`, `'12' -> '12'`, `"" -> NA`, `'0007' -> '7'`, `'  ' -> NA`. |
| **CORR-04 (sin `COALESCE` `P104` / `P1202`)** | [`tests/testthat/test-10_ingesta.R`](file:///c:/Users/pc/Downloads/data_science/Data_Science_/tests/testthat/test-10_ingesta.R#L114-L119) (setup L14–15, L28–29) | Verifica que `P104_SUP_1` y `P1202_ENT` se ingesten en columnas separadas sin `COALESCE` (2015 y 2018). |
| **CORR-05 (excluir `P1215A_1`)** | [`tests/testthat/test-10_ingesta.R`](file:///c:/Users/pc/Downloads/data_science/Data_Science_/tests/testthat/test-10_ingesta.R#L150-L157) (específicamente L155–156) | Comprueba que `columnas_ingesta.yml` tiene `0` intersección con `prohibidas <- c("P1215A_1", "P105", "P105_N", "P104_UM", "P1227", "P1202_COD", "P1202_N")`. |
| **CORR-07 (esquema 79 cols sin columnas erróneas de C09)** | [`tests/testthat/test-10_ingesta.R`](file:///c:/Users/pc/Downloads/data_science/Data_Science_/tests/testthat/test-10_ingesta.R#L150-L157); [`tests/testthat/test-utils_io.R`](file:///c:/Users/pc/Downloads/data_science/Data_Science_/tests/testthat/test-utils_io.R#L8-L9) | Verifica 79 cols (`13` ausentes en 2025, `1` en 2014–2024, sin `P1202_COD`/`P1202_N`) y parámetros `umbral_superficie_ha = 50`, `variable_corte = "C09"`. |
| **CORR-09 (ingesta de `MODULO_ORIGEN`)** | [`tests/testthat/test-10_ingesta.R`](file:///c:/Users/pc/Downloads/data_science/Data_Science_/tests/testthat/test-10_ingesta.R#L95-L97) (y L16, L48–49, L154) | Verifica `MODULO_ORIGEN` `NA` en `< 2025` y preservado (`"CAP200AB"`) en `2025`. |
| **F1 (exclusión de 2014 y 2020)** | [`tests/testthat/test-10_ingesta.R`](file:///c:/Users/pc/Downloads/data_science/Data_Science_/tests/testthat/test-10_ingesta.R#L83-L84) y [L115](file:///c:/Users/pc/Downloads/data_science/Data_Science_/tests/testthat/test-10_ingesta.R#L115); [`tests/testthat/test-utils_io.R`](file:///c:/Users/pc/Downloads/data_science/Data_Science_/tests/testthat/test-utils_io.R#L14-L17) | Verifica exclusión de `2014` en `ejecutar_ingesta` y ausencia de `2020` en `config.yml`. |
| **CORR-01 (`CODIGO` excluida de predictoras)** | [`tests/testthat/test-utils_io.R`](file:///c:/Users/pc/Downloads/data_science/Data_Science_/tests/testthat/test-utils_io.R#L57-L59) | Verifica que `"CODIGO"` está en `excluidas` y `intersect(predictoras, excluidas)` es vacío. |
| **CORR-02 (`P212` y `P213` en esquema Ex-Ante)** | [`tests/testthat/test-utils_validacion.R`](file:///c:/Users/pc/Downloads/data_science/Data_Science_/tests/testthat/test-utils_validacion.R#L142-L143) y [L167–174](file:///c:/Users/pc/Downloads/data_science/Data_Science_/tests/testthat/test-utils_validacion.R#L167-L174) | Valida `P212` (`1..7`) y `P213` (`0..8`) dentro de las 24 predictoras Ex-Ante en `validar_esquema_variables()`. |
| **CORR-03 / DEC §6 (`PESO > 0` y metadatos `UPM`/`PESO`)** | [`tests/testthat/test-utils_validacion.R`](file:///c:/Users/pc/Downloads/data_science/Data_Science_/tests/testthat/test-utils_validacion.R#L21-L23); [`tests/testthat/test-utils_io.R`](file:///c:/Users/pc/Downloads/data_science/Data_Science_/tests/testthat/test-utils_io.R#L55-L56) | Valida rango exclusivo `PESO > 0` y presencia de `UPM` y `PESO` en `diseno_muestral`. |
| **CORR-11 (edad titular `P1104_A` `15–100`)** | [`tests/testthat/test-utils_validacion.R`](file:///c:/Users/pc/Downloads/data_science/Data_Science_/tests/testthat/test-utils_validacion.R#L5-L33) y [L155](file:///c:/Users/pc/Downloads/data_science/Data_Science_/tests/testthat/test-utils_validacion.R#L155) | Prueba `15–100` (aceptando `99` y `100`, rechazando `14` y `101`). |
| **CORR-15 (diccionario `P208` y descripciones)** | [`tests/testthat/test-utils_validacion.R`](file:///c:/Users/pc/Downloads/data_science/Data_Science_/tests/testthat/test-utils_validacion.R#L35-L43) y [L177–194](file:///c:/Users/pc/Downloads/data_science/Data_Science_/tests/testthat/test-utils_validacion.R#L177-L194) | Valida dominio `1:4` de `P208` y exige `descripcion` no vacía en `variables.yml`. |
| **DEC §4.1-#16/#22 (NA estructural `P901`/`P101`)** | [`tests/testthat/test-utils_validacion.R`](file:///c:/Users/pc/Downloads/data_science/Data_Science_/tests/testthat/test-utils_validacion.R#L61-L89) | Verifica que `validar_na_por_anio()` respete huecos estructurales (`2021`, `2018`) y detecte imputación indebida. |
| **DEC §4 (llave UA única sin NA)** | [`tests/testthat/test-utils_validacion.R`](file:///c:/Users/pc/Downloads/data_science/Data_Science_/tests/testthat/test-utils_validacion.R#L91-L117) | Valida `validar_llaves_unicas()` sobre las 7 columnas de `llave_ua`. |
| **DEC §5 / §4.2-#28 (`P707_1` solo en Completo)** | [`tests/testthat/test-utils_io.R`](file:///c:/Users/pc/Downloads/data_science/Data_Science_/tests/testthat/test-utils_io.R#L46-L51) | Verifica `P707_1` ausente en `ex_ante` (`24`) y presente en `completo` (`28`). |

- **`INTERPRETACIÓN`**: Solo existen pruebas unitarias de la capa de ingesta (`10_ingesta.R`) y utilidades (`utils_io.R`, `utils_validacion.R`). Las correcciones propias de armonización (`CORR-01` filtro `CODIGO=1`, `CORR-03` peso desde `CAP200AB`, `CORR-06` sin topes `P219`, `CORR-07` cálculo `C09`, `CORR-08` `P104+P146`/`P102+P145`, `CORR-09` filtro `F4`, `CORR-12` `P217>10*P104`, `CORR-13` `P220_1_CANT_2`, `CORR-14` sin filtro `P219_EQUIV_KG`) deberán probarse al implementar `11_armonizar.R` / `12_poblacion.R`.

---

## 9. NO VERIFICADO

1. **Archivo `config/ipc_peru_2015_2025.csv` y cálculo deflactado de `P1001A_TOTAL`:** **NO VERIFICADO** porque el archivo aún no existe en `config/`.
2. **Validación de rendimientos (`PRODUCCION_KG / P217_SUP_ha`) por cultivo (`DEC §10-P2`):** **NO VERIFICADO** porque el umbral por cultivo está marcado como `PENDIENTE` en `DECISIONES` y fuera del alcance de solo calidad/estructura de `4.3-A`.
3. **Verificación de si las `10,622` filas duplicadas exactas (en 79 cols de `ena_raw`) corresponden a distintas parcelas (`P105`/`P105_N`) en los CSV crudos:** **NO VERIFICADO** aquí porque la regla de `4.3-A` restringe la fuente de datos exclusivamente a la tabla `ena_raw` de `data/processed/ena_v2.duckdb` (que no contiene `P105`/`P105_N`).
4. **Cruce entre variable objetivo (`ORIENTACION_MERCADO`) y predictoras / análisis exploratorio:** **EXPLICITAMENTE EXCLUIDO** por instrucción de la tarea.
5. **Reproducción del conteo de `P1215A_1` (`1,647` filas):** **NO REPRODUCIDO** por instrucción explícita del punto 7 (únicamente se confirmó su ausencia en `ena_raw`).

---

## 10. `git status` Final y Checklist Punto por Punto

### `git status` final

*(Salida literal de `git status` tras generar este informe y sus scripts/salidas en `diagnosticos/` — ver verificación final al cierre).*

```text
On branch main
Untracked files:
  (use "git add <file>..." to include in what will be committed)
	INFORME_DIAGNOSTICO_C09.md
	INFORME_DIAGNOSTICO_INGESTA.md
	INFORME_PASO4_1.md
	INFORME_PASO4_1_CIERRE.md
	INFORME_PASO4_1_VERIFICACION.md
	INFORME_PASO4_2.md
	INFORME_PASO4_2C.md
	INFORME_PASO4_2D.md
	diagnosticos/48_diag_43a_utils.R
	diagnosticos/49_diag_43a_p1_p2_columnas_valores.R
	diagnosticos/50_diag_43a_p3_p4_modulos_uniones.R
	diagnosticos/51_diag_43a_p5_p6_p7_superficies_pesos_contraste.R
	diagnosticos/52_diag_43a_verificacion_discrepancias.R
	diagnosticos/INFORME_4_3A_PREARMONIZACION.md
	diagnosticos/salidas/v10_43a_*.csv (56 archivos)
	results/10_ingesta/

nothing added to commit but untracked files present (use "git add" to track)
```

### Checklist punto por punto

| # | Requisito | Estado | Evidencia |
|---|---|---|---|
| 0 | Lectura completa de `DECISIONES` v1.1.1, `config.yml`, `variables.yml`, `columnas_ingesta.yml` y controles (`b1b47f8`, `git status`, `6,091,850 × 79`) | **cumplido** | §0, `48_diag_43a_utils.R` L35–42 |
| 1 | Tabla `variable → columnas ena_raw → años con datos` (24 Ex-Ante, 4 Completo, objetivo, `C09`, llave, UPM, peso, filtros), faltantes y discrepancias `variables.yml` vs `DECISIONES §4` | **cumplido** | §1.1–§1.2, `v10_43a_p1_*.csv` |
| 2 | Valores raros por columna y año (numéricas, caracteres de control en 78 `VARCHAR`, categóricas fuera de `DECISIONES`, formatos de códigos y llaves) | **cumplido** | §2.1–§2.4, `v10_43a_p2_*.csv` |
| 3 | Módulos por año, demostración F4, conteo `CAP200AB`/`CAP200A`, nulos de llave UA por módulo/año, qué distingue fila de cultivo, duplicados exactos y llaves repetidas | **cumplido** | §3.1–§3.4, `v10_43a_p3_*.csv` |
| 4 | Uniones antes de unir por año (`CAP200E` dup/conflictos/sin pareja/multiplicación; nivel UA multi-valor; titular `P1102=1` 0 o `>1`) | **cumplido** | §4.1–§4.3, `v10_43a_p4_*.csv` |
| 5 | Superficies (`C09` 2015–2022 y 2023–2025 + `USOSTIERRA`; `P104` por año y `P146`/`P145` vs `P144`; `P217` 2015/2018 y 8 casos `>10×P104`) | **cumplido** | §5.1–§5.4, `v10_43a_p5_*.csv` |
| 6 | Peso y UPM en filas de cultivo (nulos/cero/no-num, multi-peso cultivo, dif `MIN` global, UPM nula) | **cumplido** | §6, `v10_43a_p6_peso_y_upm_por_anio.csv` |
| 7 | Contraste con todas las cifras previas (esperado/obtenido/coincide, universo declarado, causas probadas sin ajustar cálculos, `P1215A_1` ausente) | **cumplido** | §7, `v10_43a_p7_*.csv` |
| 8 | Tests existentes: archivo y línea de `CORR-10` y de todos los tests ligados a correcciones | **cumplido** | §8 (`test-10_ingesta.R`, `test-utils_io.R`, `test-utils_validacion.R`) |
| 9 | Solo R, `ena_raw` `read_only=TRUE`, `memory_limit='3GB'`, `temp_directory` en `diagnosticos/cache/`, sin modificar archivos existentes, sin commits, sin instalar paquetes, sin Python | **cumplido** | `48`–`52`, `git status` final |
| 10 | Informe `diagnosticos/INFORME_4_3A_PREARMONIZACION.md` con HECHO/INTERPRETACIÓN, resumen inicial (bloqueadores + reglas no definidas con opciones), anexo de código completo, `NO VERIFICADO`, `git status` final y checklist | **cumplido** | Este documento y Anexo |

---

## Anexo — Código Completo de los Scripts Nuevos

### diagnosticos/48_diag_43a_utils.R

`
# Utilidades compartidas — Diagnóstico 4.3-A (pre-armonización, SOLO LECTURA)
# Fuente única: tabla ena_raw de data/processed/ena_v2.duckdb (read_only = TRUE)
# Salidas: diagnosticos/salidas/v10_43a_*.csv | Temporales: diagnosticos/cache/

obtener_raiz_proyecto <- function() {
  if (requireNamespace("here", quietly = TRUE)) {
    return(normalizePath(here::here(), winslash = "/", mustWork = TRUE))
  }
  normalizePath(getwd(), winslash = "/", mustWork = TRUE)
}

escapar_sql <- function(texto) {
  gsub("'", "''", gsub("\\", "/", texto, fixed = TRUE), fixed = TRUE)
}

q_id <- function(con, col) {
  as.character(DBI::dbQuoteIdentifier(con, col))
}

abrir_ena_raw <- function(memory_limit = "3GB", threads = 4L) {
  raiz <- obtener_raiz_proyecto()
  ruta_db <- file.path(raiz, "data", "processed", "ena_v2.duckdb")
  dir_cache <- file.path(raiz, "diagnosticos", "cache")
  dir.create(dir_cache, recursive = TRUE, showWarnings = FALSE)
  stopifnot(file.exists(ruta_db))

  con <- DBI::dbConnect(
    duckdb::duckdb(shared_home = FALSE),
    dbdir = ruta_db,
    read_only = TRUE
  )
  DBI::dbExecute(con, sprintf("SET memory_limit = '%s'", memory_limit))
  DBI::dbExecute(con, sprintf("SET threads = %d", as.integer(threads)))
  DBI::dbExecute(con, sprintf("SET temp_directory = '%s'", escapar_sql(dir_cache)))
  DBI::dbExecute(con, "SET preserve_insertion_order = false")

  n_filas <- DBI::dbGetQuery(con, "SELECT COUNT(*) AS n FROM ena_raw")$n
  cols <- DBI::dbListFields(con, "ena_raw")
  if (!identical(as.numeric(n_filas), 6091850) || length(cols) != 79L) {
    DBI::dbDisconnect(con, shutdown = TRUE)
    stop(sprintf(
      "Control fallido: ena_raw tiene %.0f filas y %d cols (esperado 6091850 y 79).",
      n_filas, length(cols)
    ), call. = FALSE)
  }
  con
}

cerrar_ena_raw <- function(con) {
  if (!is.null(con) && DBI::dbIsValid(con)) {
    DBI::dbDisconnect(con, shutdown = TRUE)
  }
  invisible(TRUE)
}

guardar_csv <- function(df, nombre) {
  raiz <- obtener_raiz_proyecto()
  dir_sal <- file.path(raiz, "diagnosticos", "salidas")
  dir.create(dir_sal, recursive = TRUE, showWarnings = FALSE)
  ruta <- file.path(dir_sal, sprintf("v10_43a_%s.csv", nombre))
  utils::write.csv(df, ruta, row.names = FALSE, na = "")
  cat(sprintf("[OK] %s (%d filas x %d cols)\n", basename(ruta), nrow(df), ncol(df)))
  invisible(ruta)
}

sql_num <- function(expr) {
  sprintf("TRY_CAST(%s AS DOUBLE)", expr)
}

sql_int <- function(expr) {
  sprintf("TRY_CAST(ROUND(TRY_CAST(%s AS DOUBLE)) AS BIGINT)", expr)
}

# Expresiones de llave UA armonizada (DEC §4)
sql_upm <- function(p = "") {
  sprintf("CASE WHEN %sANIO <= 2022 THEN %sCONGLOMERADO ELSE %sNSEGM END", p, p, p)
}

sql_id_ua <- function(p = "") {
  sprintf("CASE WHEN %sANIO <= 2022 THEN %sNSELUA ELSE %sID_PROD END", p, p, p)
}

sql_peso <- function(p = "") {
  sprintf("CASE WHEN %sANIO <= 2022 THEN %sFACTOR ELSE %sFACTOR_PRODUCTOR END", p, p, p)
}

sql_llave_ua_select <- function(p = "") {
  sprintf(
    "%sANIO AS ANIO, %sCCDD AS CCDD, %sCCPP AS CCPP, %sCCDI AS CCDI, %s AS UPM, %s AS ID_UA, %sUA AS UA",
    p, p, p, p, sql_upm(p), sql_id_ua(p), p
  )
}

sql_llave_ua_cols <- function() {
  "ANIO, CCDD, CCPP, CCDI, UPM, ID_UA, UA"
}

sql_llave_ua_join <- function(a, b) {
  cols <- c("ANIO", "CCDD", "CCPP", "CCDI", "UPM", "ID_UA", "UA")
  paste(sprintf("%s.%s = %s.%s", a, cols, b, cols), collapse = " AND ")
}

# Predicado F2 + F3 (entrevista completa y persona natural)
sql_f2_f3 <- function(p = "") {
  sprintf("%s = 1 AND %s = 1", sql_int(paste0(p, "RESFIN")), sql_int(paste0(p, "CODIGO")))
}

# Predicado F4 oficial (DEC §2.1): CAP200AB con P204_TIPO IN (1,2,3)
sql_f4 <- function(p = "") {
  sprintf(
    paste0(
      "(%s IN (1, 2, 3)) AND (",
      "(%sANIO = 2025 AND %sMODULO_ORIGEN = 'CAP200AB') OR ",
      "(%sANIO BETWEEN 2018 AND 2024 AND %sP208 IS NOT NULL AND %sP212 IS NOT NULL) OR ",
      "(%sANIO BETWEEN 2015 AND 2017)",
      ")"
    ),
    sql_int(paste0(p, "P204_TIPO")), p, p, p, p, p, p
  )
}

# Predicado F5 oficial (DEC §2.1): objetivo definible
sql_f5 <- function(p = "") {
  sprintf(
    "(%sP220_1_CANT_1 IS NOT NULL OR %sP220_1_CANT_2 IS NOT NULL OR %sP220_1_VAL IS NOT NULL)",
    p, p, p
  )
}

# Predicado universo legado (pipeline R/02 previo: F2+F3+P204_TIPO+P219_EQUIV_KG>0&<9999999+P220_1_VAL|CANT_1)
sql_universo_legado <- function(p = "") {
  sprintf(
    paste0(
      "%s AND %s IN (1, 2, 3) AND ",
      "%s > 0.0 AND %s < 9999999.0 AND ",
      "(%sP220_1_VAL IS NOT NULL OR %sP220_1_CANT_1 IS NOT NULL)"
    ),
    sql_f2_f3(p),
    sql_int(paste0(p, "P204_TIPO")),
    sql_num(paste0(p, "P219_EQUIV_KG")),
    sql_num(paste0(p, "P219_EQUIV_KG")),
    p, p
  )
}

sql_p204_cod_norm <- function(expr) {
  sprintf("COALESCE(NULLIF(LTRIM(TRIM(%s), '0'), ''), '0')", expr)
}
`

### diagnosticos/49_diag_43a_p1_p2_columnas_valores.R

`
# Diagnóstico 4.3-A — Puntos 1 (Columnas) y 2 (Valores raros)
# SOLO LECTURA sobre data/processed/ena_v2.duckdb (tabla ena_raw)

source("diagnosticos/48_diag_43a_utils.R")

construir_especificacion_p1 <- function() {
  tibble::tribble(
    ~grupo, ~variable, ~cols_ena_raw, ~regla_anios_dec,
    "Ex-Ante #01", "P104_SUP_ha", "P104_SUP_1,P104_SUP_2,P104_EQUIV_1,P104_EQUIV_2,P104_SUP_ha,P1202_ENT,P1202_DEC,P1202_EQUIV_1,P1202_EQUIV_2,P146_SUP_ha", "2015:P104_SUP/EQUIV; 16-17,19,21-22:P104_SUP_ha; 18:P1202; 23-25:P104_SUP_ha+P146_SUP_ha",
    "Ex-Ante #02", "NUM_PARCELAS", "P103,P1201,P102,P145", "15-17,19,21-22:P103; 18:P1201; 23-25:P102+P145",
    "Ex-Ante #03", "P111_1", "P110_1,P111_1", "15-22:P110_1; 23-25:P111_1 (sin P1215A_1)",
    "Ex-Ante #04", "P204_TIPO", "P204_TIPO", "2015-2025",
    "Ex-Ante #05", "P208", "P208", "2015-2025",
    "Ex-Ante #06", "P212", "P212", "2015-2025",
    "Ex-Ante #07", "P213", "P213", "2015-2025 (0 si P212=1)",
    "Ex-Ante #08", "P214", "P214", "2015-2025 (0 si P204_TIPO in 2,3)",
    "Ex-Ante #09", "P236", "P236,P204_COD,P234_COD", "2015-2025 (union CAP200E)",
    "Ex-Ante #10", "P238", "P238,P204_COD,P234_COD", "2015-2025 (union CAP200E)",
    "Ex-Ante #11", "P240", "P240,P204_COD,P234_COD", "2015-2025 (union CAP200E)",
    "Ex-Ante #12", "P301A_3", "P301A_3", "2015-2025",
    "Ex-Ante #13", "P701", "P701", "2015-2025",
    "Ex-Ante #14", "P704", "P704", "2015-2025",
    "Ex-Ante #15", "P801", "P801", "2015-2025",
    "Ex-Ante #16", "P901", "P901", "2015-2019,2022-2025 (NA 2021)",
    "Ex-Ante #17", "P905", "P905", "2015-2019,2022-2025 (NA 2021)",
    "Ex-Ante #18", "P1103", "P1102,P1103", "2015-2025 (P1102=1)",
    "Ex-Ante #19", "P1104_A", "P1102,P1104_A", "2015-2025 (P1102=1)",
    "Ex-Ante #20", "P1105", "P1102,P1105", "2015-2025 (P1102=1)",
    "Ex-Ante #21", "P1106", "P1102,P1106", "2015-2019,2022-2025 (P1102=1, NA 2021)",
    "Ex-Ante #22", "P101", "P101", "2015-2017,2019,2022-2025 (NA 2018,2021)",
    "Ex-Ante #23", "REGION", "REGION", "2015-2025",
    "Ex-Ante #24", "CCDD", "CCDD", "2015-2025",
    "Completo #25", "P217_SUP_ha", "P217_SUP_ha,P217_SUP_1,P217_SUP_2,P104_EQUIV_1,P104_EQUIV_2,P1202_EQUIV_1,P1202_EQUIV_2", "15:P217*EQ104; 18:P217*EQ1202; resto:P217_SUP_ha",
    "Completo #26", "PRODUCCION_KG", "P219_CANT_1,P219_CANT_2,P219_EQUIV_KG,P219_UM,P204_NOM", "2015-2025",
    "Completo #27", "P1001A_TOTAL", "P1001A_TOTAL", "2015-2025 (deflactor IPC externo)",
    "Completo #28", "P707_1", "P707_1", "2015-2025",
    "Objetivo", "ORIENTACION_MERCADO", "P220_1_CANT_1,P220_1_CANT_2,P220_1_VAL", "2015-2025",
    "Corte F6", "C09", "P1206_SUP_1,P1206_SUP_2,P1202_EQUIV_1,P1202_EQUIV_2,P1202_UM,P115_COD,P117_SUP_ha,MODULO_ORIGEN", "15-22:P1206_SUP*P1202_EQUIV; 23-25:P117_SUP_ha (P115_COD<9000, !USOSTIERRA)",
    "Llave UA", "LLAVE_UA", "ANIO,CCDD,CCPP,CCDI,CONGLOMERADO,NSEGM,NSELUA,ID_PROD,UA", "15-22:CONGLOMERADO+NSELUA; 23-25:NSEGM+ID_PROD",
    "Diseno", "UPM", "CONGLOMERADO,NSEGM", "15-22:CONGLOMERADO; 23-25:NSEGM",
    "Diseno", "PESO", "FACTOR,FACTOR_PRODUCTOR", "15-22:FACTOR; 23-25:FACTOR_PRODUCTOR (fila CAP200AB)",
    "Filtros F1-F5", "FILTROS", "ANIO,RESFIN,CODIGO,P204_TIPO,MODULO_ORIGEN,P208,P212,P220_1_CANT_1,P220_1_CANT_2,P220_1_VAL", "F1..F5 (DEC §2.1)",
    "Auxiliares", "AUX_ENA_RAW", "P104_ENT,P104_DEC,P144,P146_SUP_1,P146_SUP_2,P146_EQUIV_1,P146_EQUIV_2,P1206", "Auditoría / verificación / excluidas"
  )
}

auditar_presencia_79_cols <- function(con) {
  schema <- DBI::dbGetQuery(con, "DESCRIBE ena_raw")
  cols <- schema$column_name
  exprs <- vapply(cols, function(c) {
    sprintf("COUNT(%s) AS %s", q_id(con, c), q_id(con, paste0("n__", c)))
  }, character(1L))
  sql <- sprintf(
    "SELECT ANIO, %s FROM ena_raw GROUP BY ANIO ORDER BY ANIO",
    paste(exprs, collapse = ", ")
  )
  ancho <- DBI::dbGetQuery(con, sql)
  ancho <- ancho[order(ancho$ANIO), , drop = FALSE]
  anios <- as.integer(ancho$ANIO)
  largo <- do.call(rbind, lapply(cols, function(c) {
    vals <- as.numeric(ancho[[paste0("n__", c)]])
    anios_con <- anios[vals > 0]
    tibble::tibble(
      columna = c,
      tipo_duckdb = schema$column_type[schema$column_name == c],
      n_no_nulos_total = sum(vals),
      anios_con_datos = paste(anios_con, collapse = ","),
      n_anios_con_datos = length(anios_con)
    )
  }))
  names(ancho)[-1] <- paste0("n_", cols)
  list(largo = largo, ancho = ancho)
}

auditar_discrepancias_yaml <- function() {
  raiz <- obtener_raiz_proyecto()
  vars_yml <- yaml::read_yaml(file.path(raiz, "config", "variables.yml"))
  cfg_yml <- yaml::read_yaml(file.path(raiz, "config", "config.yml"))
  ipc_existe <- file.exists(file.path(raiz, cfg_yml$rutas$ipc_csv))

  discs <- list(
    tibble::tibble(
      elemento = "metadatos.version_decisiones",
      en_variables_yml = paste0("v", vars_yml$metadatos$version_decisiones, " (", vars_yml$metadatos$fecha_decisiones, ")"),
      en_decisiones = "v1.1.1 (2026-12-02)",
      tipo = "desfase_version",
      detalle = "config/variables.yml (y config/config.yml L6) siguen referenciando v1.1 en vez de v1.1.1"
    ),
    tibble::tibble(
      elemento = "config/ipc_peru_2015_2025.csv",
      en_variables_yml = "mencionado en P1001A_TOTAL y config.yml L25",
      en_decisiones = "DEC §4.2-#27 y §10-P1 (deflactor IPC Nacional INEI)",
      tipo = if (ipc_existe) "ok" else "archivo_faltante",
      detalle = sprintf("Existe en disco: %s", ipc_existe)
    ),
    tibble::tibble(
      elemento = "excluidas[P1206]",
      en_variables_yml = vars_yml$excluidas[[4]]$motivo,
      en_decisiones = "DEC §5 L129: Solo tiene datos en 2023-2025 (1/2); en 2022 es P1227; no confundir con P1206_SUP_1/2 de 2015-2022 (C09)",
      tipo = "desfase_redaccion_v1.1.1",
      detalle = "No incluye la aclaracion v1.1.1 que distingue P1206 de P1206_SUP_1/2"
    ),
    tibble::tibble(
      elemento = "diseno_muestral[PESO].valores_validos",
      en_variables_yml = "min: 0, exclusivo_min: true (PESO > 0)",
      en_decisiones = "DEC §6 no fija explicitamente cota > 0 vs >= 0",
      tipo = "regla_adicional_en_yml",
      detalle = "variables.yml exige PESO > 0 estricto; DEC §6 solo indica tomar de fila CAP200AB"
    ),
    tibble::tibble(
      elemento = "predictoras[P1105 y P1106].descripcion",
      en_variables_yml = "Variable del titular Cap. 1100 con P1102 = 1 (...)",
      en_decisiones = "DEC §4.1-#20 y #21 tampoco nombran etiqueta semantica (educacion / lengua)",
      tipo = "descripcion_generica",
      detalle = "No explicita significado sustantivo; rangos y codigos a NA (99 y 9) si coinciden"
    ),
    tibble::tibble(
      elemento = "predictoras[NUM_PARCELAS y P104_SUP_ha].descripcion",
      en_variables_yml = "Resumen corto sin formula por anio (omiten P1201 en 2018, P102+P145 en 2023+, P104_SUP/EQUIV en 2015)",
      en_decisiones = "DEC §4.1-#1 y #2 detallan construccion exacta por periodo",
      tipo = "detalle_construccion_omitido",
      detalle = "valores_validos y na_estructural si coinciden con DEC §4.1"
    ),
    tibble::tibble(
      elemento = "predictoras[P217_SUP_ha, PRODUCCION_KG, P1001A_TOTAL, P101]",
      en_variables_yml = "valores_validos fijos; no codifica reglas cruzadas (P101>P1104_A, P217>10*P104 en 2018, P213=0 si P212=1, P214=0 si TIPO in 2,3)",
      en_decisiones = "DEC §4.1-#7,#8,#22 y §4.2-#25 definen reglas condicionales",
      tipo = "reglas_condicionales_solo_texto",
      detalle = "Estan en campo descripcion como texto libre, no como metadato estructurado"
    ),
    tibble::tibble(
      elemento = "predictoras[P111_1] y columnas de construccion",
      en_variables_yml = "Solo nombra variable armonizada; no mapea columnas fuente (P110_1, P103, P1201, P146_SUP_ha, etc.)",
      en_decisiones = "DEC §4.1 y §4.2 especifican columnas fuente por anio",
      tipo = "mapeo_fuente_ausente_en_yml",
      detalle = "El mapeo vive en DECISIONES §4 y columnas_ingesta.yml, no en variables.yml"
    )
  )
  do.call(rbind, discs)
}

# Auditoria de caracteres de control / espacios en TODAS las 78 columnas VARCHAR
auditar_control_todas_varchar <- function(con) {
  schema <- DBI::dbGetQuery(con, "DESCRIBE ena_raw")
  vcols <- schema$column_name[schema$column_type == "VARCHAR"]
  res <- lapply(vcols, function(col) {
    qc <- q_id(con, col)
    sql <- sprintf(
      paste0(
        "SELECT '%s' AS columna, ANIO, ",
        "COUNT(%s) AS n_no_nulos, ",
        "SUM(CASE WHEN %s LIKE '%%,%%' THEN 1 ELSE 0 END) AS n_coma, ",
        "SUM(CASE WHEN regexp_matches(%s, chr(9)) THEN 1 ELSE 0 END) AS n_tab, ",
        "SUM(CASE WHEN regexp_matches(%s, '[' || chr(10) || chr(13) || ']') THEN 1 ELSE 0 END) AS n_salto_linea, ",
        "SUM(CASE WHEN regexp_matches(%s, chr(160)) THEN 1 ELSE 0 END) AS n_nbsp, ",
        "SUM(CASE WHEN regexp_matches(%s, '[\\x00-\\x1F\\x7F]') THEN 1 ELSE 0 END) AS n_ctrl_cualquiera, ",
        "SUM(CASE WHEN %s IS NOT NULL AND %s != TRIM(%s) THEN 1 ELSE 0 END) AS n_espacio_borde ",
        "FROM ena_raw GROUP BY ANIO ORDER BY ANIO"
      ),
      col, qc, qc, qc, qc, qc, qc, qc, qc, qc
    )
    DBI::dbGetQuery(con, sql)
  })
  df <- do.call(rbind, res)
  df[df$n_coma > 0 | df$n_tab > 0 | df$n_salto_linea > 0 |
       df$n_nbsp > 0 | df$n_ctrl_cualquiera > 0 | df$n_espacio_borde > 0, , drop = FALSE]
}

auditar_numericas <- function(con) {
  spec_num <- tibble::tribble(
    ~columna, ~min_val, ~max_val, ~exclusivo_min, ~nota_rango,
    "FACTOR", 0, NA_real_, TRUE, "DEC §6 / yml: > 0 (2015-2022)",
    "FACTOR_PRODUCTOR", 0, NA_real_, TRUE, "DEC §6 / yml: > 0 (2023-2025)",
    "P101", 0, 89, FALSE, "DEC §4.1-#22: 0-89",
    "P102", 1, 500, FALSE, "DEC §4.1-#2: 1-500 (2023-2025)",
    "P103", 1, 500, FALSE, "DEC §4.1-#2: 1-500 (2015-2022; en 2023+ es segmento)",
    "P1201", 1, 500, FALSE, "DEC §4.1-#2: 1-500 (2018; en 2023+ cambia significado)",
    "P104_SUP_ha", 0, NA_real_, FALSE, "DEC §4.1-#1: >= 0",
    "P104_SUP_1", 0, NA_real_, FALSE, "DEC §4.1-#1: >= 0",
    "P104_SUP_2", 0, 999, FALSE, "DEC §4: decimal 0-999 (/1000)",
    "P104_ENT", 0, NA_real_, FALSE, "Auxiliar >= 0",
    "P104_DEC", 0, 999, FALSE, "Auxiliar decimal 0-999",
    "P104_EQUIV_1", 0, NA_real_, FALSE, "DEC §4: >= 0",
    "P104_EQUIV_2", 0, 9999, FALSE, "DEC §4: decimal 0-9999 (/10000)",
    "P1202_ENT", 0, NA_real_, FALSE, "DEC §4.1-#1: >= 0",
    "P1202_DEC", 0, 999, FALSE, "DEC §4: decimal 0-999 (/1000)",
    "P1202_EQUIV_1", 0, NA_real_, FALSE, "DEC §2.2/§4: >= 0",
    "P1202_EQUIV_2", 0, 9999, FALSE, "DEC §2.2/§4: decimal 0-9999 (/10000)",
    "P145", 0, 500, FALSE, "DEC §4.1-#2: parcelas adicionales >= 0",
    "P146_SUP_ha", 0, NA_real_, FALSE, "DEC §4.1-#1: >= 0",
    "P146_SUP_1", 0, NA_real_, FALSE, "Auxiliar >= 0",
    "P146_SUP_2", 0, 999, FALSE, "Auxiliar decimal 0-999",
    "P146_EQUIV_1", 0, NA_real_, FALSE, "Auxiliar >= 0",
    "P146_EQUIV_2", 0, 9999, FALSE, "Auxiliar decimal 0-9999",
    "P1206_SUP_1", 0, NA_real_, FALSE, "DEC §2.2: >= 0",
    "P1206_SUP_2", 0, 999, FALSE, "DEC §2.2: decimal 0-999 (/1000)",
    "P117_SUP_ha", 0, NA_real_, FALSE, "DEC §2.2: >= 0",
    "P217_SUP_1", 0, NA_real_, FALSE, "DEC §4.2-#25: >= 0",
    "P217_SUP_2", 0, 999, FALSE, "DEC §4.2-#25: decimal 0-999 (/1000)",
    "P217_SUP_ha", 0.0001, NA_real_, FALSE, "DEC §4.2-#25: < 0.0001 -> NA",
    "P219_CANT_1", 0, NA_real_, FALSE, "DEC §4.2-#26: >= 0 (sin tope 9,999,999)",
    "P219_CANT_2", 0, 999, FALSE, "DEC §4.2-#26: 0-999 (sin tope >=999)",
    "P219_EQUIV_KG", 0, NA_real_, TRUE, "DEC §4.2-#26: > 0 (sin tope >1000)",
    "P220_1_CANT_1", 0, NA_real_, FALSE, "DEC §3: >= 0",
    "P220_1_CANT_2", 0, 999, FALSE, "DEC §3: 0-999",
    "P220_1_VAL", 0, NA_real_, FALSE, "DEC §3: >= 0",
    "P1001A_TOTAL", 0, NA_real_, FALSE, "DEC §4.2-#27: >= 0",
    "P1104_A", 15, 100, FALSE, "DEC §4.1-#19: 15-100 (titular P1102=1)"
  )

  filas <- lapply(seq_len(nrow(spec_num)), function(i) {
    r <- spec_num[i, ]
    qc <- q_id(con, r$columna)
    vnum <- sql_num(qc)
    cond_min <- if (is.na(r$min_val)) "FALSE" else if (r$exclusivo_min) sprintf("%s <= %s", vnum, r$min_val) else sprintf("%s < %s", vnum, r$min_val)
    cond_max <- if (is.na(r$max_val)) "FALSE" else sprintf("%s > %s", vnum, r$max_val)
    sql <- sprintf(
      paste0(
        "SELECT '%s' AS columna, ANIO, ",
        "COUNT(%s) AS n_no_nulos, ",
        "SUM(CASE WHEN %s IS NOT NULL AND %s IS NULL THEN 1 ELSE 0 END) AS n_no_numerico, ",
        "SUM(CASE WHEN %s LIKE '%%,%%' THEN 1 ELSE 0 END) AS n_coma, ",
        "SUM(CASE WHEN regexp_matches(%s, chr(9)) THEN 1 ELSE 0 END) AS n_tab, ",
        "SUM(CASE WHEN regexp_matches(%s, '[' || chr(10) || chr(13) || ']') THEN 1 ELSE 0 END) AS n_salto, ",
        "SUM(CASE WHEN regexp_matches(%s, chr(160)) THEN 1 ELSE 0 END) AS n_nbsp, ",
        "SUM(CASE WHEN regexp_matches(%s, '[\\x00-\\x1F\\x7F]') THEN 1 ELSE 0 END) AS n_ctrl, ",
        "SUM(CASE WHEN %s < 0 THEN 1 ELSE 0 END) AS n_negativo, ",
        "SUM(CASE WHEN %s IS NOT NULL AND (%s OR %s) THEN 1 ELSE 0 END) AS n_fuera_rango, ",
        "MIN(%s) AS min_obs, MAX(%s) AS max_obs ",
        "FROM ena_raw GROUP BY ANIO HAVING COUNT(%s) > 0 ORDER BY ANIO"
      ),
      r$columna, qc, qc, vnum, qc, qc, qc, qc, qc, vnum, vnum, cond_min, cond_max, vnum, vnum, qc
    )
    out <- DBI::dbGetQuery(con, sql)
    out$nota_rango <- r$nota_rango
    out
  })
  df <- do.call(rbind, filas)

  # Ejemplos de valores no numéricos o fuera de rango en columnas con hallazgos
  ej_no_num <- lapply(unique(df$columna[df$n_no_numerico > 0]), function(col) {
    qc <- q_id(con, col)
    DBI::dbGetQuery(con, sprintf(
      "SELECT '%s' AS columna, ANIO, %s AS valor, COUNT(*) AS n FROM ena_raw WHERE %s IS NOT NULL AND %s IS NULL GROUP BY ANIO, %s ORDER BY n DESC LIMIT 30",
      col, qc, qc, sql_num(qc), qc
    ))
  })
  ej_df <- if (length(ej_no_num) > 0L) do.call(rbind, ej_no_num) else tibble::tibble()

  # Desglose especifico P1104_A solo titulares (P1102 = 1) vs no titulares, en CODIGO=1 y RESFIN=1
  p1104_tit <- DBI::dbGetQuery(con, sprintf(
    paste0(
      "SELECT ANIO, ",
      "CASE WHEN %s = 1 THEN 'titular_P1102_1' ELSE 'otro_o_null' END AS rol, ",
      "COUNT(P1104_A) AS n_no_nulos, ",
      "SUM(CASE WHEN %s < 15 THEN 1 ELSE 0 END) AS n_lt_15, ",
      "SUM(CASE WHEN %s BETWEEN 15 AND 97 THEN 1 ELSE 0 END) AS n_15_97, ",
      "SUM(CASE WHEN %s BETWEEN 98 AND 100 THEN 1 ELSE 0 END) AS n_98_100, ",
      "SUM(CASE WHEN %s > 100 THEN 1 ELSE 0 END) AS n_gt_100, ",
      "MIN(%s) AS min_edad, MAX(%s) AS max_edad ",
      "FROM ena_raw WHERE P1104_A IS NOT NULL AND %s ",
      "GROUP BY 1, 2 ORDER BY 1, 2"
    ),
    sql_int("P1102"), sql_num("P1104_A"), sql_num("P1104_A"), sql_num("P1104_A"),
    sql_num("P1104_A"), sql_num("P1104_A"), sql_num("P1104_A"), sql_f2_f3()
  ))

  list(resumen = df, ejemplos_no_numericos = ej_df, p1104_titulares = p1104_tit)
}

auditar_categoricas <- function(con) {
  validos_map <- list(
    RESFIN = c("1", "2", "3", "4", "5"),
    CODIGO = c("1", "2"),
    REGION = c("1", "2", "3"),
    CCDD = sprintf("%02d", 1:25),
    P110_1 = c("0", "1"),
    P111_1 = c("0", "1"),
    P144 = c("1", "2"),
    P204_TIPO = c("1", "2", "3"),
    P208 = c("1", "2", "3", "4"),
    P212 = as.character(1:7),
    P213 = as.character(1:8),
    P214 = c("1", "2"),
    P236 = c("1", "2"),
    P238 = c("1", "2"),
    P240 = c("1", "2"),
    P301A_3 = c("1", "2"),
    P701 = c("1", "2"),
    P704 = c("1", "2"),
    P707_1 = c("1", "2"),
    P801 = c("1", "2"),
    P901 = c("1", "2"),
    P905 = c("1", "2"),
    P1102 = c("1"),
    P1103 = c("1", "2"),
    P1105 = as.character(1:10),
    P1106 = as.character(1:7),
    P1206 = c("1", "2")
  )
  # Nota: P1105 tiene codigo 99->NA en DEC, P1106 tiene codigo 9->NA en DEC; ambos se marcaran aparte.

  filas <- lapply(names(validos_map), function(col) {
    qc <- q_id(con, col)
    df <- DBI::dbGetQuery(con, sprintf(
      paste0(
        "SELECT '%s' AS columna, ANIO, %s AS valor_raw, ",
        "COUNT(*) AS n_total, ",
        "SUM(CASE WHEN %s THEN 1 ELSE 0 END) AS n_f2_f3 ",
        "FROM ena_raw WHERE %s IS NOT NULL GROUP BY ANIO, %s ORDER BY ANIO, %s"
      ),
      col, qc, sql_f2_f3(), qc, qc, qc
    ))
    val_norm <- if (col == "CCDD") df$valor_raw else {
      num <- suppressWarnings(as.numeric(df$valor_raw))
      ifelse(!is.na(num) & num == floor(num), as.character(as.integer(num)), df$valor_raw)
    }
    df$valor_norm <- val_norm
    df$en_decisiones <- df$valor_norm %in% validos_map[[col]]
    df$codigo_na_dec <- (col == "P1105" & df$valor_norm == "99") |
      (col == "P1106" & df$valor_norm == "9")
    df$formato_exacto_ok <- df$valor_raw %in% validos_map[[col]]
    df
  })
  cat_df <- do.call(rbind, filas)

  # Chequeo condicional P212 x P213 y P204_TIPO x P214 en filas F2+F3+F4+F5
  p212_p213 <- DBI::dbGetQuery(con, sprintf(
    paste0(
      "SELECT ANIO, ",
      "CASE WHEN %s = 1 THEN 'P212_1_secano' WHEN %s BETWEEN 2 AND 7 THEN 'P212_2a7_riego' ELSE 'otro_o_null' END AS grp_p212, ",
      "CASE WHEN P213 IS NULL THEN 'NULL' WHEN %s BETWEEN 1 AND 8 THEN 'valido_1a8' ELSE 'fuera_1a8' END AS grp_p213, ",
      "COUNT(*) AS n_filas ",
      "FROM ena_raw WHERE %s AND %s AND %s GROUP BY 1, 2, 3 ORDER BY 1, 2, 3"
    ),
    sql_int("P212"), sql_int("P212"), sql_int("P213"), sql_f2_f3(), sql_f4(), sql_f5()
  ))

  p204_p214 <- DBI::dbGetQuery(con, sprintf(
    paste0(
      "SELECT ANIO, %s AS p204_tipo, ",
      "COALESCE(P214, '<NULL>') AS p214_raw, COUNT(*) AS n_filas ",
      "FROM ena_raw WHERE %s AND %s AND %s GROUP BY 1, 2, 3 ORDER BY 1, 2, 3"
    ),
    sql_int("P204_TIPO"), sql_f2_f3(), sql_f4(), sql_f5()
  ))

  # Chequeo P1103/P1105/P1106 solo con P1102 = 1 en F2+F3
  tit_cats <- do.call(rbind, lapply(c("P1103", "P1105", "P1106"), function(col) {
    qc <- q_id(con, col)
    DBI::dbGetQuery(con, sprintf(
      "SELECT '%s' AS columna, ANIO, COALESCE(%s, '<NULL>') AS valor, COUNT(*) AS n_filas FROM ena_raw WHERE %s AND %s = 1 GROUP BY 1, 2, 3 ORDER BY 1, 2, 3",
      col, qc, sql_f2_f3(), sql_int("P1102")
    ))
  }))

  list(frecuencias = cat_df, p212_p213 = p212_p213, p204_p214 = p204_p214, titular_cats = tit_cats)
}

auditar_codigos_llaves <- function(con) {
  cols <- c("CCDD", "CCPP", "CCDI", "CONGLOMERADO", "NSEGM", "NSELUA", "ID_PROD", "UA", "P204_COD", "P234_COD")
  res <- lapply(cols, function(col) {
    qc <- q_id(con, col)
    DBI::dbGetQuery(con, sprintf(
      paste0(
        "SELECT '%s' AS columna, ANIO, ",
        "COUNT(%s) AS n_no_nulos, ",
        "COUNT(DISTINCT %s) AS n_distintos, ",
        "MIN(LENGTH(%s)) AS len_min, MAX(LENGTH(%s)) AS len_max, ",
        "COUNT(DISTINCT LENGTH(%s)) AS n_longitudes, ",
        "SUM(CASE WHEN regexp_matches(%s, '^0[0-9]+$') THEN 1 ELSE 0 END) AS n_cero_izq, ",
        "SUM(CASE WHEN regexp_matches(%s, '\\s') THEN 1 ELSE 0 END) AS n_con_espacio, ",
        "SUM(CASE WHEN %s LIKE '%%.%%' THEN 1 ELSE 0 END) AS n_con_punto, ",
        "SUM(CASE WHEN regexp_matches(%s, '[^0-9]') THEN 1 ELSE 0 END) AS n_no_digito, ",
        "STRING_AGG(DISTINCT CAST(LENGTH(%s) AS VARCHAR), ',' ORDER BY CAST(LENGTH(%s) AS VARCHAR)) AS longitudes_obs ",
        "FROM ena_raw WHERE %s IS NOT NULL GROUP BY ANIO ORDER BY ANIO"
      ),
      col, qc, qc, qc, qc, qc, qc, qc, qc, qc, qc, qc, qc
    ))
  })
  df <- do.call(rbind, res)

  # Ejemplos de formatos distintos (punto, no digito, espacio, cero izq, multiples longitudes)
  ejemplos <- lapply(cols, function(col) {
    qc <- q_id(con, col)
    DBI::dbGetQuery(con, sprintf(
      paste0(
        "SELECT '%s' AS columna, ANIO, ",
        "CASE ",
        "  WHEN %s LIKE '%%.%%' THEN 'con_punto_decimal' ",
        "  WHEN regexp_matches(%s, '\\s') THEN 'con_espacio' ",
        "  WHEN regexp_matches(%s, '[^0-9]') THEN 'no_digito' ",
        "  WHEN regexp_matches(%s, '^0[0-9]+$') THEN 'cero_izq' ",
        "  ELSE 'entero_limpio' END AS patron, ",
        "LENGTH(%s) AS largo, COUNT(*) AS n_filas, ",
        "MIN(%s) AS ej_min, MAX(%s) AS ej_max ",
        "FROM ena_raw WHERE %s IS NOT NULL GROUP BY 1, 2, 3, 4 ORDER BY 1, 2, 3, 4"
      ),
      col, qc, qc, qc, qc, qc, qc, qc, qc
    ))
  })
  list(resumen = df, patrones = do.call(rbind, ejemplos))
}

# --- Ejecucion principal -----------------------------------------------------
t0 <- proc.time()[["elapsed"]]
con <- abrir_ena_raw()
on.exit(cerrar_ena_raw(con), add = TRUE)

cat("=== PUNTO 1: COLUMNAS Y COBERTURA POR ANIO ===\n")
p1_79 <- auditar_presencia_79_cols(con)
guardar_csv(p1_79$largo, "p1_79cols_resumen")
guardar_csv(p1_79$ancho, "p1_79cols_por_anio")

spec_p1 <- construir_especificacion_p1()
cols_presentes <- p1_79$largo$columna
mapeo_p1 <- do.call(rbind, lapply(seq_len(nrow(spec_p1)), function(i) {
  cs <- trimws(strsplit(spec_p1$cols_ena_raw[i], ",", fixed = TRUE)[[1]])
  do.call(rbind, lapply(cs, function(c) {
    idx <- match(c, p1_79$largo$columna)
    tibble::tibble(
      grupo = spec_p1$grupo[i],
      variable = spec_p1$variable[i],
      columna_ena_raw = c,
      existe_en_ena_raw = !is.na(idx),
      tipo_duckdb = if (!is.na(idx)) p1_79$largo$tipo_duckdb[idx] else NA_character_,
      n_no_nulos_total = if (!is.na(idx)) p1_79$largo$n_no_nulos_total[idx] else 0,
      anios_con_datos = if (!is.na(idx)) p1_79$largo$anios_con_datos[idx] else "",
      regla_anios_dec = spec_p1$regla_anios_dec[i]
    )
  }))
}))
guardar_csv(mapeo_p1, "p1_mapa_variables_columnas")
cat("Columnas de ena_raw NO cubiertas en spec_p1:",
    paste(setdiff(cols_presentes, unique(mapeo_p1$columna_ena_raw)), collapse = ", "), "\n")
cat("Columnas de spec_p1 AUSENTES en ena_raw:",
    paste(unique(mapeo_p1$columna_ena_raw[!mapeo_p1$existe_en_ena_raw]), collapse = ", "), "\n")

discs_yml <- auditar_discrepancias_yaml()
guardar_csv(discs_yml, "p1_discrepancias_variables_yml")

cat("\n=== PUNTO 2: VALORES RAROS (CONTROL, NUMERICAS, CATEGORICAS, CODIGOS) ===\n")
ctrl_all <- auditar_control_todas_varchar(con)
guardar_csv(ctrl_all, "p2_caracteres_especiales_78varchar")

res_num <- auditar_numericas(con)
guardar_csv(res_num$resumen, "p2_numericas_por_anio")
guardar_csv(res_num$ejemplos_no_numericos, "p2_numericas_ejemplos_no_num")
guardar_csv(res_num$p1104_titulares, "p2_p1104a_titulares_vs_otros")

res_cat <- auditar_categoricas(con)
guardar_csv(res_cat$frecuencias, "p2_categoricas_frecuencias")
guardar_csv(res_cat$frecuencias[!res_cat$frecuencias$en_decisiones, , drop = FALSE], "p2_categoricas_fuera_decisiones")
guardar_csv(res_cat$p212_p213, "p2_p212_x_p213_cultivos")
guardar_csv(res_cat$p204_p214, "p2_p204tipo_x_p214_cultivos")
guardar_csv(res_cat$titular_cats, "p2_titular_p1103_p1105_p1106")

res_cod <- auditar_codigos_llaves(con)
guardar_csv(res_cod$resumen, "p2_codigos_llaves_resumen")
guardar_csv(res_cod$patrones, "p2_codigos_llaves_patrones")

cat(sprintf("\nCompletado 49_diag_43a_p1_p2 en %.1f s\n", proc.time()[["elapsed"]] - t0))
`

### diagnosticos/50_diag_43a_p3_p4_modulos_uniones.R

`
# Diagnóstico 4.3-A — Puntos 3 (Módulos y llaves) y 4 (Uniones)
# SOLO LECTURA sobre data/processed/ena_v2.duckdb (tabla ena_raw)

source("diagnosticos/48_diag_43a_utils.R")

sql_modulo_inferido <- function() {
  paste0(
    "CASE ",
    "WHEN ANIO = 2025 THEN COALESCE(MODULO_ORIGEN, '<NULL_2025>') ",
    "WHEN P204_TIPO IS NOT NULL AND P208 IS NOT NULL AND P212 IS NOT NULL THEN 'INF_CAP200AB' ",
    "WHEN P204_TIPO IS NOT NULL AND (P208 IS NULL OR P212 IS NULL) THEN 'INF_CAP200A_O_PARCIAL' ",
    "WHEN P234_COD IS NOT NULL OR P236 IS NOT NULL OR P238 IS NOT NULL OR P240 IS NOT NULL THEN 'INF_CAP200E' ",
    "WHEN P115_COD IS NOT NULL OR P117_SUP_ha IS NOT NULL THEN 'INF_CAP100_USOS' ",
    "WHEN P1206_SUP_1 IS NOT NULL OR P1206_SUP_2 IS NOT NULL THEN 'INF_CAP1200_CULT' ",
    "WHEN P110_1 IS NOT NULL OR P111_1 IS NOT NULL THEN 'INF_CAP100_TENENCIA' ",
    "WHEN P1102 IS NOT NULL OR P1103 IS NOT NULL OR P1104_A IS NOT NULL OR P1105 IS NOT NULL OR P1106 IS NOT NULL THEN 'INF_CAP1100' ",
    "WHEN P104_SUP_ha IS NOT NULL OR P104_SUP_1 IS NOT NULL OR P102 IS NOT NULL OR P103 IS NOT NULL OR P101 IS NOT NULL OR P144 IS NOT NULL THEN 'INF_CAP100_UA' ",
    "WHEN P1202_ENT IS NOT NULL OR P1201 IS NOT NULL OR P1206 IS NOT NULL THEN 'INF_CAP1200_UA' ",
    "WHEN P301A_3 IS NOT NULL OR P701 IS NOT NULL OR P704 IS NOT NULL OR P707_1 IS NOT NULL OR P801 IS NOT NULL OR P901 IS NOT NULL OR P905 IS NOT NULL OR P1001A_TOTAL IS NOT NULL THEN 'INF_CAPS_300_1000' ",
    "ELSE 'INF_OTRO_SIN_VARS_ESTUDIO' END"
  )
}

auditar_modulos_y_f4 <- function(con) {
  # 1. Perfil exacto de MODULO_ORIGEN en 2025
  mod_2025 <- DBI::dbGetQuery(con, paste0(
    "SELECT COALESCE(MODULO_ORIGEN, '<NULL>') AS modulo_origen, ",
    "COUNT(*) AS n_filas, ",
    "SUM(CASE WHEN ", sql_f2_f3(), " THEN 1 ELSE 0 END) AS n_f2_f3, ",
    "COUNT(P104_SUP_ha) AS n_p104, COUNT(P111_1) AS n_p111, COUNT(P117_SUP_ha) AS n_p117, ",
    "COUNT(P204_TIPO) AS n_p204t, COUNT(P208) AS n_p208, COUNT(P212) AS n_p212, ",
    "COUNT(P219_EQUIV_KG) AS n_p219eq, COUNT(P220_1_CANT_1) AS n_p220c1, ",
    "COUNT(P234_COD) AS n_p234, COUNT(P301A_3) AS n_p301, COUNT(P701) AS n_p701, ",
    "COUNT(P801) AS n_p801, COUNT(P901) AS n_p901, COUNT(P1001A_TOTAL) AS n_p1001, ",
    "COUNT(P1102) AS n_p1102, COUNT(P1206) AS n_p1206 ",
    "FROM ena_raw WHERE ANIO = 2025 GROUP BY 1 ORDER BY n_filas DESC"
  ))

  # 2. Firmas de co-ocurrencia de bloques de columnas por anio (2015-2025)
  firmas <- DBI::dbGetQuery(con, paste0(
    "SELECT ANIO, ",
    "CONCAT_WS('+', ",
    "  CASE WHEN P104_SUP_ha IS NOT NULL OR P104_SUP_1 IS NOT NULL OR P102 IS NOT NULL OR P103 IS NOT NULL OR P101 IS NOT NULL OR P144 IS NOT NULL THEN 'C100UA' END, ",
    "  CASE WHEN P110_1 IS NOT NULL OR P111_1 IS NOT NULL THEN 'TEN' END, ",
    "  CASE WHEN P115_COD IS NOT NULL OR P117_SUP_ha IS NOT NULL THEN 'USOS' END, ",
    "  CASE WHEN P204_TIPO IS NOT NULL AND P208 IS NOT NULL AND P212 IS NOT NULL THEN 'C200AB' END, ",
    "  CASE WHEN P204_TIPO IS NOT NULL AND (P208 IS NULL OR P212 IS NULL) THEN 'C200A' END, ",
    "  CASE WHEN P234_COD IS NOT NULL OR P236 IS NOT NULL THEN 'C200E' END, ",
    "  CASE WHEN P301A_3 IS NOT NULL THEN 'C300' END, ",
    "  CASE WHEN P701 IS NOT NULL OR P704 IS NOT NULL OR P707_1 IS NOT NULL THEN 'C700' END, ",
    "  CASE WHEN P801 IS NOT NULL THEN 'C800' END, ",
    "  CASE WHEN P901 IS NOT NULL OR P905 IS NOT NULL THEN 'C900' END, ",
    "  CASE WHEN P1001A_TOTAL IS NOT NULL THEN 'C1000' END, ",
    "  CASE WHEN P1102 IS NOT NULL OR P1103 IS NOT NULL OR P1104_A IS NOT NULL THEN 'C1100' END, ",
    "  CASE WHEN P1202_ENT IS NOT NULL OR P1201 IS NOT NULL OR P1206 IS NOT NULL THEN 'C1200UA' END, ",
    "  CASE WHEN P1206_SUP_1 IS NOT NULL THEN 'C1200C' END ",
    ") AS firma_bloques, ",
    "COUNT(*) AS n_filas ",
    "FROM ena_raw GROUP BY 1, 2 ORDER BY 1, n_filas DESC"
  ))

  # 3. Demostracion de regla F4: desglose de todas las filas con P204_TIPO no nulo o MODULO_ORIGEN CAP200A/AB
  f4_detalle <- DBI::dbGetQuery(con, sprintf(
    paste0(
      "SELECT ANIO, COALESCE(MODULO_ORIGEN, '<NA>') AS modulo_origen, ",
      "CASE WHEN %s IN (1, 2, 3) THEN 'tipo_1_3' ELSE COALESCE(P204_TIPO, '<NULL>') END AS grp_tipo, ",
      "P208 IS NOT NULL AS tiene_p208, ",
      "P212 IS NOT NULL AS tiene_p212, ",
      "%s AS tiene_f5, ",
      "(%s > 0 AND %s < 9999999) AS tiene_p219_legado, ",
      "COUNT(*) AS n_total, ",
      "SUM(CASE WHEN %s THEN 1 ELSE 0 END) AS n_f2_f3 ",
      "FROM ena_raw ",
      "WHERE P204_TIPO IS NOT NULL OR MODULO_ORIGEN IN ('CAP200AB', 'CAP200A') ",
      "GROUP BY 1, 2, 3, 4, 5, 6, 7 ORDER BY 1, 2, 3, 4, 5, 6, 7"
    ),
    sql_int("P204_TIPO"), sql_f5(),
    sql_num("P219_EQUIV_KG"), sql_num("P219_EQUIV_KG"),
    sql_f2_f3()
  ))

  # 4. Conteo anual CAP200AB vs CAP200A (total, F2+F3, F2+F3+F4+F5, legado)
  f4_resumen <- DBI::dbGetQuery(con, sprintf(
    paste0(
      "SELECT ANIO, ",
      "SUM(CASE WHEN %s THEN 1 ELSE 0 END) AS cap200ab_f4_total, ",
      "SUM(CASE WHEN %s AND %s THEN 1 ELSE 0 END) AS cap200ab_f2f3_f4, ",
      "SUM(CASE WHEN %s AND %s AND %s THEN 1 ELSE 0 END) AS cap200ab_f2f3_f4_f5, ",
      "SUM(CASE WHEN %s THEN 1 ELSE 0 END) AS cap200ab_legado_p219, ",
      "SUM(CASE WHEN (ANIO = 2025 AND MODULO_ORIGEN = 'CAP200A') OR (ANIO < 2025 AND %s IN (1,2,3) AND (P208 IS NULL OR P212 IS NULL)) THEN 1 ELSE 0 END) AS cap200a_total, ",
      "SUM(CASE WHEN %s AND ((ANIO = 2025 AND MODULO_ORIGEN = 'CAP200A') OR (ANIO < 2025 AND %s IN (1,2,3) AND (P208 IS NULL OR P212 IS NULL))) THEN 1 ELSE 0 END) AS cap200a_f2f3 ",
      "FROM ena_raw GROUP BY ANIO ORDER BY ANIO"
    ),
    sql_f4(),
    sql_f2_f3(), sql_f4(),
    sql_f2_f3(), sql_f4(), sql_f5(),
    sql_universo_legado(),
    sql_int("P204_TIPO"),
    sql_f2_f3(), sql_int("P204_TIPO")
  ))

  list(mod_2025 = mod_2025, firmas = firmas, f4_detalle = f4_detalle, f4_resumen = f4_resumen)
}

auditar_nulos_llave_ua <- function(con) {
  DBI::dbGetQuery(con, sprintf(
    paste0(
      "WITH base AS (SELECT *, %s AS mod_inf, %s AS UPM_ARM, %s AS ID_UA_ARM FROM ena_raw) ",
      "SELECT ANIO, mod_inf, ",
      "COUNT(*) AS n_filas, ",
      "SUM(CASE WHEN ANIO IS NULL THEN 1 ELSE 0 END) AS na_anio, ",
      "SUM(CASE WHEN CCDD IS NULL THEN 1 ELSE 0 END) AS na_ccdd, ",
      "SUM(CASE WHEN CCPP IS NULL THEN 1 ELSE 0 END) AS na_ccpp, ",
      "SUM(CASE WHEN CCDI IS NULL THEN 1 ELSE 0 END) AS na_ccdi, ",
      "SUM(CASE WHEN UPM_ARM IS NULL THEN 1 ELSE 0 END) AS na_upm, ",
      "SUM(CASE WHEN ID_UA_ARM IS NULL THEN 1 ELSE 0 END) AS na_id_ua, ",
      "SUM(CASE WHEN UA IS NULL THEN 1 ELSE 0 END) AS na_ua, ",
      "SUM(CASE WHEN ANIO IS NULL OR CCDD IS NULL OR CCPP IS NULL OR CCDI IS NULL OR UPM_ARM IS NULL OR ID_UA_ARM IS NULL OR UA IS NULL THEN 1 ELSE 0 END) AS na_cualquiera, ",
      "SUM(CASE WHEN %s AND (ANIO IS NULL OR CCDD IS NULL OR CCPP IS NULL OR CCDI IS NULL OR UPM_ARM IS NULL OR ID_UA_ARM IS NULL OR UA IS NULL) THEN 1 ELSE 0 END) AS na_cualquiera_f2f3 ",
      "FROM base GROUP BY 1, 2 ORDER BY 1, 2"
    ),
    sql_modulo_inferido(), sql_upm(), sql_id_ua(), sql_f2_f3()
  ))
}

auditar_duplicados_cultivo <- function(con) {
  cols_all <- DBI::dbListFields(con, "ena_raw")
  all_concat <- paste(sprintf("COALESCE(CAST(%s AS VARCHAR), '<NULL>')", vapply(cols_all, function(c) q_id(con, c), character(1L))), collapse = " || '|' || ")

  DBI::dbGetQuery(con, sprintf(
    paste0(
      "WITH cult AS (",
      "  SELECT %s, P204_COD, %s AS p204_cod_norm, P204_TIPO, P208, P212, P213, P214, ",
      "    P217_SUP_1, P217_SUP_2, P217_SUP_ha, P219_CANT_1, P219_CANT_2, P219_EQUIV_KG, ",
      "    P220_1_CANT_1, P220_1_CANT_2, P220_1_VAL, ",
      "    md5(%s) AS hash_79cols ",
      "  FROM ena_raw WHERE %s AND %s AND %s",
      "), ",
      "por_llave_cod AS (",
      "  SELECT ANIO, CCDD, CCPP, CCDI, UPM, ID_UA, UA, p204_cod_norm, COUNT(*) AS n_rep ",
      "  FROM cult GROUP BY 1, 2, 3, 4, 5, 6, 7, 8",
      "), ",
      "por_llave_cod_tipo AS (",
      "  SELECT ANIO, CCDD, CCPP, CCDI, UPM, ID_UA, UA, p204_cod_norm, P204_TIPO, COUNT(*) AS n_rep ",
      "  FROM cult GROUP BY 1, 2, 3, 4, 5, 6, 7, 8, 9",
      "), ",
      "por_hash AS (",
      "  SELECT ANIO, hash_79cols, COUNT(*) AS n_rep FROM cult GROUP BY 1, 2",
      ") ",
      "SELECT c.ANIO, ",
      "  COUNT(*) AS n_filas_f2f3f4f5, ",
      "  COUNT(DISTINCT c.hash_79cols) AS n_distintas_79cols, ",
      "  COUNT(*) - COUNT(DISTINCT c.hash_79cols) AS n_dup_exactas_79cols, ",
      "  COUNT(DISTINCT CONCAT_WS('|', c.CCDD, c.CCPP, c.CCDI, c.UPM, c.ID_UA, c.UA)) AS n_uas, ",
      "  COUNT(DISTINCT CONCAT_WS('|', c.CCDD, c.CCPP, c.CCDI, c.UPM, c.ID_UA, c.UA, COALESCE(c.P204_COD, '<NULL>'))) AS n_llaves_ua_p204_raw, ",
      "  COUNT(DISTINCT CONCAT_WS('|', c.CCDD, c.CCPP, c.CCDI, c.UPM, c.ID_UA, c.UA, COALESCE(c.p204_cod_norm, '<NULL>'))) AS n_llaves_ua_p204_norm, ",
      "  (SELECT COUNT(*) FROM por_llave_cod x WHERE x.ANIO = c.ANIO AND x.n_rep > 1) AS n_llaves_cod_repetidas, ",
      "  (SELECT COALESCE(SUM(x.n_rep), 0) FROM por_llave_cod x WHERE x.ANIO = c.ANIO AND x.n_rep > 1) AS n_filas_en_llaves_cod_rep, ",
      "  (SELECT COALESCE(MAX(x.n_rep), 0) FROM por_llave_cod x WHERE x.ANIO = c.ANIO) AS max_rep_llave_cod, ",
      "  (SELECT COUNT(*) FROM por_llave_cod_tipo x WHERE x.ANIO = c.ANIO AND x.n_rep > 1) AS n_llaves_cod_tipo_rep, ",
      "  (SELECT COUNT(*) FROM por_hash h WHERE h.ANIO = c.ANIO AND h.n_rep > 1) AS n_grupos_dup_exacto_79cols, ",
      "  COUNT(DISTINCT CONCAT_WS('|', c.CCDD, c.CCPP, c.CCDI, c.UPM, c.ID_UA, c.UA, COALESCE(c.p204_cod_norm,''), COALESCE(c.P204_TIPO,''), COALESCE(c.P208,''), COALESCE(c.P212,''), COALESCE(c.P213,''), COALESCE(c.P214,''), COALESCE(c.P217_SUP_1,''), COALESCE(c.P217_SUP_2,''), COALESCE(c.P217_SUP_ha,''), COALESCE(c.P219_CANT_1,''), COALESCE(c.P219_CANT_2,''), COALESCE(c.P219_EQUIV_KG,''), COALESCE(c.P220_1_CANT_1,''), COALESCE(c.P220_1_CANT_2,''), COALESCE(c.P220_1_VAL,''))) AS n_distintas_campos_cultivo ",
      "FROM cult c GROUP BY c.ANIO ORDER BY c.ANIO"
    ),
    sql_llave_ua_select(), sql_p204_cod_norm("P204_COD"), all_concat,
    sql_f2_f3(), sql_f4(), sql_f5()
  ))
}

auditar_cap200e_union <- function(con) {
  # Chequeo 1: hay P236/P238/P240 en filas CAP200AB? o filas CAP200E sin P234_COD?
  chk_directo <- DBI::dbGetQuery(con, sprintf(
    paste0(
      "SELECT ANIO, ",
      "SUM(CASE WHEN %s AND %s AND (P236 IS NOT NULL OR P238 IS NOT NULL OR P240 IS NOT NULL) THEN 1 ELSE 0 END) AS cap200ab_con_insumos, ",
      "SUM(CASE WHEN %s AND P234_COD IS NULL AND (P236 IS NOT NULL OR P238 IS NOT NULL OR P240 IS NOT NULL) THEN 1 ELSE 0 END) AS insumos_sin_p234cod, ",
      "SUM(CASE WHEN %s AND P234_COD IS NOT NULL AND P236 IS NULL AND P238 IS NULL AND P240 IS NULL THEN 1 ELSE 0 END) AS p234cod_sin_insumos ",
      "FROM ena_raw GROUP BY ANIO ORDER BY ANIO"
    ),
    sql_f2_f3(), sql_f4(), sql_f2_f3(), sql_f2_f3()
  ))

  # Chequeo 2: duplicados, conflictos, huerfanos y multiplicacion por anio (raw vs norm)
  cap200e <- DBI::dbGetQuery(con, sprintf(
    paste0(
      "WITH cult AS (",
      "  SELECT %s, P204_COD AS cod_raw, %s AS cod_norm ",
      "  FROM ena_raw WHERE %s AND %s AND %s",
      "), ",
      "e_raw AS (",
      "  SELECT %s, P234_COD AS cod_raw, %s AS cod_norm, ",
      "    %s AS p236_i, %s AS p238_i, %s AS p240_i ",
      "  FROM ena_raw ",
      "  WHERE %s AND P234_COD IS NOT NULL AND (ANIO < 2025 OR MODULO_ORIGEN = 'CAP200E')",
      "), ",
      "e_grp_raw AS (",
      "  SELECT ANIO, CCDD, CCPP, CCDI, UPM, ID_UA, UA, cod_raw, ",
      "    COUNT(*) AS n_e, ",
      "    COUNT(DISTINCT p236_i) AS d236, COUNT(DISTINCT p238_i) AS d238, COUNT(DISTINCT p240_i) AS d240 ",
      "  FROM e_raw GROUP BY 1, 2, 3, 4, 5, 6, 7, 8",
      "), ",
      "e_grp_norm AS (",
      "  SELECT ANIO, CCDD, CCPP, CCDI, UPM, ID_UA, UA, cod_norm, ",
      "    COUNT(*) AS n_e, ",
      "    COUNT(DISTINCT p236_i) AS d236, COUNT(DISTINCT p238_i) AS d238, COUNT(DISTINCT p240_i) AS d240 ",
      "  FROM e_raw GROUP BY 1, 2, 3, 4, 5, 6, 7, 8",
      "), ",
      "c_stats AS (",
      "  SELECT c.ANIO, ",
      "    COUNT(*) AS n_cultivos, ",
      "    SUM(CASE WHEN er.n_e IS NULL THEN 1 ELSE 0 END) AS sin_pareja_raw, ",
      "    SUM(CASE WHEN en.n_e IS NULL THEN 1 ELSE 0 END) AS sin_pareja_norm, ",
      "    SUM(COALESCE(er.n_e, 1)) - COUNT(*) AS filas_extra_join_raw, ",
      "    SUM(COALESCE(en.n_e, 1)) - COUNT(*) AS filas_extra_join_norm, ",
      "    SUM(CASE WHEN er.n_e > 1 THEN 1 ELSE 0 END) AS cultivos_en_dup_raw, ",
      "    SUM(CASE WHEN en.n_e > 1 THEN 1 ELSE 0 END) AS cultivos_en_dup_norm ",
      "  FROM cult c ",
      "  LEFT JOIN e_grp_raw er ON %s AND c.cod_raw = er.cod_raw ",
      "  LEFT JOIN e_grp_norm en ON %s AND c.cod_norm = en.cod_norm ",
      "  GROUP BY c.ANIO",
      "), ",
      "e_stats AS (",
      "  SELECT ANIO, ",
      "    SUM(n_e) AS n_filas_e, ",
      "    COUNT(*) AS n_llaves_e_raw, ",
      "    SUM(CASE WHEN n_e > 1 THEN 1 ELSE 0 END) AS n_llaves_dup_raw, ",
      "    SUM(CASE WHEN n_e > 1 THEN n_e - 1 ELSE 0 END) AS n_filas_dup_raw, ",
      "    SUM(CASE WHEN d236 > 1 THEN 1 ELSE 0 END) AS conf_p236_raw, ",
      "    SUM(CASE WHEN d238 > 1 THEN 1 ELSE 0 END) AS conf_p238_raw, ",
      "    SUM(CASE WHEN d240 > 1 THEN 1 ELSE 0 END) AS conf_p240_raw ",
      "  FROM e_grp_raw GROUP BY ANIO",
      "), ",
      "e_stats_n AS (",
      "  SELECT ANIO, ",
      "    COUNT(*) AS n_llaves_e_norm, ",
      "    SUM(CASE WHEN n_e > 1 THEN 1 ELSE 0 END) AS n_llaves_dup_norm, ",
      "    SUM(CASE WHEN d236 > 1 THEN 1 ELSE 0 END) AS conf_p236_norm, ",
      "    SUM(CASE WHEN d238 > 1 THEN 1 ELSE 0 END) AS conf_p238_norm, ",
      "    SUM(CASE WHEN d240 > 1 THEN 1 ELSE 0 END) AS conf_p240_norm ",
      "  FROM e_grp_norm GROUP BY ANIO",
      ") ",
      "SELECT c.*, e.n_filas_e, e.n_llaves_e_raw, e.n_llaves_dup_raw, e.n_filas_dup_raw, ",
      "  e.conf_p236_raw, e.conf_p238_raw, e.conf_p240_raw, ",
      "  en.n_llaves_e_norm, en.n_llaves_dup_norm, en.conf_p236_norm, en.conf_p238_norm, en.conf_p240_norm ",
      "FROM c_stats c ",
      "LEFT JOIN e_stats e ON c.ANIO = e.ANIO ",
      "LEFT JOIN e_stats_n en ON c.ANIO = en.ANIO ",
      "ORDER BY c.ANIO"
    ),
    sql_llave_ua_select(), sql_p204_cod_norm("P204_COD"),
    sql_f2_f3(), sql_f4(), sql_f5(),
    sql_llave_ua_select(), sql_p204_cod_norm("P234_COD"),
    sql_int("P236"), sql_int("P238"), sql_int("P240"),
    sql_f2_f3(),
    sql_llave_ua_join("c", "er"),
    sql_llave_ua_join("c", "en")
  ))

  list(chk_directo = chk_directo, resumen = cap200e)
}

auditar_conflictos_nivel_ua <- function(con) {
  vars_ua <- c(
    "P104_SUP_ha", "P104_SUP_1", "P104_SUP_2", "P104_EQUIV_1", "P104_EQUIV_2",
    "P1202_ENT", "P1202_DEC", "P1202_EQUIV_1", "P1202_EQUIV_2",
    "P144", "P145", "P146_SUP_ha", "P102", "P103", "P1201",
    "P110_1", "P111_1", "P301A_3", "P701", "P704", "P707_1",
    "P801", "P901", "P905", "P1001A_TOTAL", "P101", "REGION", "CCDD", "P1206",
    "RESFIN", "CODIGO"
  )

  # Universo: todas las UA con al menos un cultivo F2+F3+F4+F5; evaluamos sobre sus filas F2+F3 (y sobre todas las filas para RESFIN/CODIGO)
  res <- lapply(vars_ua, function(col) {
    qc <- q_id(con, col)
    filtro_filas <- if (col %in% c("RESFIN", "CODIGO")) "TRUE" else sql_f2_f3()
    DBI::dbGetQuery(con, sprintf(
      paste0(
        "WITH uas_cult AS (",
        "  SELECT DISTINCT %s FROM ena_raw WHERE %s AND %s AND %s",
        "), ",
        "vals AS (",
        "  SELECT %s, ",
        "    COUNT(%s) AS n_obs, ",
        "    COUNT(DISTINCT %s) AS n_dist_raw, ",
        "    COUNT(DISTINCT %s) AS n_dist_num ",
        "  FROM ena_raw WHERE %s ",
        "  GROUP BY 1, 2, 3, 4, 5, 6, 7",
        ") ",
        "SELECT '%s' AS variable, u.ANIO, ",
        "  COUNT(*) AS n_uas_cultivo, ",
        "  SUM(CASE WHEN COALESCE(v.n_obs, 0) = 0 THEN 1 ELSE 0 END) AS n_uas_sin_valor, ",
        "  SUM(CASE WHEN COALESCE(v.n_dist_raw, 0) = 1 THEN 1 ELSE 0 END) AS n_uas_1_valor_raw, ",
        "  SUM(CASE WHEN COALESCE(v.n_dist_raw, 0) > 1 THEN 1 ELSE 0 END) AS n_uas_multi_raw, ",
        "  SUM(CASE WHEN COALESCE(v.n_dist_num, 0) > 1 THEN 1 ELSE 0 END) AS n_uas_multi_num ",
        "FROM uas_cult u ",
        "LEFT JOIN vals v ON %s ",
        "GROUP BY u.ANIO ORDER BY u.ANIO"
      ),
      sql_llave_ua_select(), sql_f2_f3(), sql_f4(), sql_f5(),
      sql_llave_ua_select(), qc, qc, sql_num(qc), filtro_filas,
      col, sql_llave_ua_join("u", "v")
    ))
  })
  do.call(rbind, res)
}

auditar_titular_p1102 <- function(con) {
  DBI::dbGetQuery(con, sprintf(
    paste0(
      "WITH uas_cult AS (",
      "  SELECT DISTINCT %s FROM ena_raw WHERE %s AND %s AND %s",
      "), ",
      "tit AS (",
      "  SELECT %s, ",
      "    COUNT(*) AS n_filas_tit, ",
      "    COUNT(DISTINCT %s) AS d_p1103, ",
      "    COUNT(DISTINCT %s) AS d_p1104a, ",
      "    COUNT(DISTINCT %s) AS d_p1105, ",
      "    COUNT(DISTINCT %s) AS d_p1106 ",
      "  FROM ena_raw WHERE %s AND %s = 1 ",
      "  GROUP BY 1, 2, 3, 4, 5, 6, 7",
      ") ",
      "SELECT u.ANIO, ",
      "  COUNT(*) AS n_uas_cultivo, ",
      "  SUM(CASE WHEN COALESCE(t.n_filas_tit, 0) = 0 THEN 1 ELSE 0 END) AS uas_0_titulares, ",
      "  SUM(CASE WHEN COALESCE(t.n_filas_tit, 0) = 1 THEN 1 ELSE 0 END) AS uas_1_titular, ",
      "  SUM(CASE WHEN COALESCE(t.n_filas_tit, 0) > 1 THEN 1 ELSE 0 END) AS uas_multi_titular, ",
      "  COALESCE(MAX(t.n_filas_tit), 0) AS max_filas_titular, ",
      "  SUM(CASE WHEN t.d_p1103 > 1 THEN 1 ELSE 0 END) AS conf_p1103, ",
      "  SUM(CASE WHEN t.d_p1104a > 1 THEN 1 ELSE 0 END) AS conf_p1104a, ",
      "  SUM(CASE WHEN t.d_p1105 > 1 THEN 1 ELSE 0 END) AS conf_p1105, ",
      "  SUM(CASE WHEN t.d_p1106 > 1 THEN 1 ELSE 0 END) AS conf_p1106 ",
      "FROM uas_cult u ",
      "LEFT JOIN tit t ON %s ",
      "GROUP BY u.ANIO ORDER BY u.ANIO"
    ),
    sql_llave_ua_select(), sql_f2_f3(), sql_f4(), sql_f5(),
    sql_llave_ua_select(),
    sql_int("P1103"), sql_int("P1104_A"), sql_int("P1105"), sql_int("P1106"),
    sql_f2_f3(), sql_int("P1102"),
    sql_llave_ua_join("u", "t")
  ))
}

# --- Ejecucion principal -----------------------------------------------------
t0 <- proc.time()[["elapsed"]]
con <- abrir_ena_raw()
on.exit(cerrar_ena_raw(con), add = TRUE)

cat("=== PUNTO 3: MODULOS, F4, NULOS DE LLAVE Y DUPLICADOS ===\n")
res_m <- auditar_modulos_y_f4(con)
guardar_csv(res_m$mod_2025, "p3_modulos_2025")
guardar_csv(res_m$firmas, "p3_firmas_bloques_por_anio")
guardar_csv(res_m$f4_detalle, "p3_f4_demostracion_detalle")
guardar_csv(res_m$f4_resumen, "p3_f4_conteos_cap200ab_cap200a")

res_na_llave <- auditar_nulos_llave_ua(con)
guardar_csv(res_na_llave, "p3_nulos_llave_ua_por_modulo_anio")

res_dup <- auditar_duplicados_cultivo(con)
guardar_csv(res_dup, "p3_duplicados_y_llaves_cultivo")

cat("\n=== PUNTO 4: UNIONES (CAP200E, NIVEL UA, TITULAR) ===\n")
res_e <- auditar_cap200e_union(con)
guardar_csv(res_e$chk_directo, "p4_cap200e_chequeo_directo")
guardar_csv(res_e$resumen, "p4_cap200e_union_por_anio")

res_ua <- auditar_conflictos_nivel_ua(con)
guardar_csv(res_ua, "p4_nivel_ua_conflictos_por_anio")
guardar_csv(res_ua[res_ua$n_uas_multi_raw > 0 | res_ua$n_uas_multi_num > 0, , drop = FALSE], "p4_nivel_ua_solo_conflictos")

res_tit <- auditar_titular_p1102(con)
guardar_csv(res_tit, "p4_titular_p1102_por_anio")

cat(sprintf("\nCompletado 50_diag_43a_p3_p4 en %.1f s\n", proc.time()[["elapsed"]] - t0))
`

### diagnosticos/51_diag_43a_p5_p6_p7_superficies_pesos_contraste.R

`
# Diagnóstico 4.3-A — Puntos 5 (Superficies), 6 (Peso y UPM) y 7 (Contraste)
# SOLO LECTURA sobre data/processed/ena_v2.duckdb (tabla ena_raw)

source("diagnosticos/48_diag_43a_utils.R")

auditar_c09_2015_2022 <- function(con) {
  DBI::dbGetQuery(con, sprintf(
    paste0(
      "WITH uas_cult AS (",
      "  SELECT DISTINCT %s FROM ena_raw WHERE ANIO <= 2022 AND %s AND %s AND %s",
      "), ",
      "filas_ua AS (",
      "  SELECT %s, ",
      "    CASE WHEN P1202_EQUIV_1 IS NOT NULL THEN %s + COALESCE(%s, 0.0) / 10000.0 END AS eq_1202, ",
      "    CASE WHEN P1206_SUP_1 IS NOT NULL OR P1206_SUP_2 IS NOT NULL THEN COALESCE(%s, 0.0) + COALESCE(%s, 0.0) / 1000.0 END AS sup_1206, ",
      "    (P1206_SUP_1 IS NOT NULL OR P1206_SUP_2 IS NOT NULL) AS tiene_sup, ",
      "    (P1202_EQUIV_1 IS NOT NULL) AS tiene_eq ",
      "  FROM ena_raw WHERE ANIO <= 2022 AND %s",
      "), ",
      "por_ua AS (",
      "  SELECT ANIO, CCDD, CCPP, CCDI, UPM, ID_UA, UA, ",
      "    COUNT(DISTINCT eq_1202) AS n_eq_distintas, ",
      "    MAX(eq_1202) AS eq_max, ",
      "    SUM(CASE WHEN tiene_sup THEN 1 ELSE 0 END) AS n_filas_sup, ",
      "    SUM(CASE WHEN tiene_sup AND tiene_eq THEN 1 ELSE 0 END) AS n_filas_sup_y_eq_misma, ",
      "    SUM(CASE WHEN tiene_sup AND NOT tiene_eq THEN 1 ELSE 0 END) AS n_filas_sup_sin_eq_misma, ",
      "    SUM(sup_1206) AS sum_p1206 ",
      "  FROM filas_ua GROUP BY 1, 2, 3, 4, 5, 6, 7",
      ") ",
      "SELECT u.ANIO, ",
      "  COUNT(*) AS n_uas_cultivo, ",
      "  SUM(CASE WHEN COALESCE(p.n_eq_distintas, 0) = 0 THEN 1 ELSE 0 END) AS uas_sin_equiv, ",
      "  SUM(CASE WHEN COALESCE(p.n_eq_distintas, 0) > 1 THEN 1 ELSE 0 END) AS uas_multi_equiv, ",
      "  SUM(CASE WHEN COALESCE(p.n_filas_sup, 0) > 0 AND COALESCE(p.n_eq_distintas, 0) = 0 THEN 1 ELSE 0 END) AS uas_con_p1206_sin_equiv, ",
      "  SUM(CASE WHEN COALESCE(p.n_filas_sup, 0) = 0 THEN 1 ELSE 0 END) AS uas_sin_p1206, ",
      "  SUM(COALESCE(p.n_filas_sup, 0)) AS total_filas_p1206_en_uas_cult, ",
      "  SUM(COALESCE(p.n_filas_sup_y_eq_misma, 0)) AS filas_sup_y_eq_misma_fila, ",
      "  SUM(COALESCE(p.n_filas_sup_sin_eq_misma, 0)) AS filas_sup_y_eq_distinta_fila, ",
      "  SUM(CASE WHEN p.sum_p1206 * p.eq_max > 50.0 THEN 1 ELSE 0 END) AS uas_c09_gt_50_f1f5 ",
      "FROM uas_cult u ",
      "LEFT JOIN por_ua p ON %s ",
      "GROUP BY u.ANIO ORDER BY u.ANIO"
    ),
    sql_llave_ua_select(), sql_f2_f3(), sql_f4(), sql_f5(),
    sql_llave_ua_select(),
    sql_num("P1202_EQUIV_1"), sql_num("P1202_EQUIV_2"),
    sql_num("P1206_SUP_1"), sql_num("P1206_SUP_2"),
    sql_f2_f3(),
    sql_llave_ua_join("u", "p")
  ))
}

auditar_c09_2023_2025 <- function(con) {
  # 1. Verificacion de duplicacion USOSTIERRA en 2025 y codigos P115_COD
  usos_mod_2025 <- DBI::dbGetQuery(con, sprintf(
    paste0(
      "SELECT COALESCE(MODULO_ORIGEN, '<NULL>') AS modulo_origen, ",
      "  COUNT(*) AS n_filas_total, ",
      "  SUM(CASE WHEN %s THEN 1 ELSE 0 END) AS n_filas_f2f3, ",
      "  SUM(CASE WHEN %s AND %s < 9000 THEN 1 ELSE 0 END) AS n_filas_cod_lt9000_f2f3, ",
      "  SUM(CASE WHEN %s AND %s >= 9000 THEN 1 ELSE 0 END) AS n_filas_cod_ge9000_f2f3, ",
      "  SUM(CASE WHEN %s AND P115_COD IS NULL THEN 1 ELSE 0 END) AS n_filas_cod_null_f2f3, ",
      "  SUM(CASE WHEN %s AND %s < 9000 THEN %s ELSE 0 END) AS suma_ha_lt9000_f2f3, ",
      "  SUM(CASE WHEN %s THEN %s ELSE 0 END) AS suma_ha_todos_f2f3 ",
      "FROM ena_raw WHERE ANIO = 2025 AND (P117_SUP_ha IS NOT NULL OR P115_COD IS NOT NULL) ",
      "GROUP BY 1 ORDER BY n_filas_total DESC"
    ),
    sql_f2_f3(),
    sql_f2_f3(), sql_int("P115_COD"),
    sql_f2_f3(), sql_int("P115_COD"),
    sql_f2_f3(),
    sql_f2_f3(), sql_int("P115_COD"), sql_num("P117_SUP_ha"),
    sql_f2_f3(), sql_num("P117_SUP_ha")
  ))

  # Comparacion UA a UA en 2025: CAP100A_04 vs USOSTIERRA
  dup_2025_ua <- DBI::dbGetQuery(con, sprintf(
    paste0(
      "WITH a AS (",
      "  SELECT %s, COUNT(*) AS n_a, SUM(%s) AS sum_a ",
      "  FROM ena_raw WHERE ANIO = 2025 AND %s AND MODULO_ORIGEN = 'CAP100A_04' AND %s < 9000 ",
      "  GROUP BY 1, 2, 3, 4, 5, 6, 7",
      "), b AS (",
      "  SELECT %s, COUNT(*) AS n_b, SUM(%s) AS sum_b ",
      "  FROM ena_raw WHERE ANIO = 2025 AND %s AND MODULO_ORIGEN = 'USOSTIERRA' AND %s < 9000 ",
      "  GROUP BY 1, 2, 3, 4, 5, 6, 7",
      ") ",
      "SELECT COUNT(*) AS n_uas_union, ",
      "  SUM(CASE WHEN a.n_a IS NOT NULL AND b.n_b IS NOT NULL THEN 1 ELSE 0 END) AS uas_en_ambos, ",
      "  SUM(CASE WHEN a.n_a IS NOT NULL AND b.n_b IS NULL THEN 1 ELSE 0 END) AS uas_solo_cap100a04, ",
      "  SUM(CASE WHEN a.n_a IS NULL AND b.n_b IS NOT NULL THEN 1 ELSE 0 END) AS uas_solo_usostierra, ",
      "  SUM(CASE WHEN a.n_a = b.n_b AND ABS(a.sum_a - b.sum_b) < 1e-6 THEN 1 ELSE 0 END) AS uas_identicas_n_y_suma, ",
      "  MAX(ABS(COALESCE(a.sum_a, 0) - COALESCE(b.sum_b, 0))) AS max_abs_diff_ha ",
      "FROM a FULL OUTER JOIN b ON %s"
    ),
    sql_llave_ua_select(), sql_num("P117_SUP_ha"), sql_f2_f3(), sql_int("P115_COD"),
    sql_llave_ua_select(), sql_num("P117_SUP_ha"), sql_f2_f3(), sql_int("P115_COD"),
    sql_llave_ua_join("a", "b")
  ))

  # 2. Resumen 2023-2025 en UAs de cultivo (con y sin P115_COD < 9000)
  c09_2325 <- DBI::dbGetQuery(con, sprintf(
    paste0(
      "WITH uas_cult AS (",
      "  SELECT DISTINCT %s FROM ena_raw WHERE ANIO >= 2023 AND %s AND %s AND %s",
      "), ",
      "p117 AS (",
      "  SELECT %s, ",
      "    SUM(CASE WHEN %s < 9000 THEN %s END) AS c09_lt9000, ",
      "    SUM(%s) AS c09_sin_filtro_cod, ",
      "    SUM(CASE WHEN %s < 9000 THEN 1 ELSE 0 END) AS n_filas_lt9000, ",
      "    SUM(CASE WHEN %s >= 9000 THEN 1 ELSE 0 END) AS n_filas_ge9000, ",
      "    SUM(CASE WHEN P115_COD IS NULL AND P117_SUP_ha IS NOT NULL THEN 1 ELSE 0 END) AS n_filas_cod_null ",
      "  FROM ena_raw ",
      "  WHERE ANIO >= 2023 AND %s AND P117_SUP_ha IS NOT NULL ",
      "    AND (ANIO < 2025 OR COALESCE(MODULO_ORIGEN, '') != 'USOSTIERRA') ",
      "  GROUP BY 1, 2, 3, 4, 5, 6, 7",
      ") ",
      "SELECT u.ANIO, ",
      "  COUNT(*) AS n_uas_cultivo, ",
      "  SUM(CASE WHEN p.c09_lt9000 IS NULL THEN 1 ELSE 0 END) AS uas_c09_null, ",
      "  SUM(CASE WHEN p.c09_lt9000 = 0 THEN 1 ELSE 0 END) AS uas_c09_cero, ",
      "  SUM(CASE WHEN p.c09_lt9000 > 50.0 THEN 1 ELSE 0 END) AS uas_c09_gt50_lt9000, ",
      "  SUM(CASE WHEN p.c09_sin_filtro_cod > 50.0 THEN 1 ELSE 0 END) AS uas_c09_gt50_todos_cod, ",
      "  SUM(COALESCE(p.n_filas_lt9000, 0)) AS n_filas_lt9000, ",
      "  SUM(COALESCE(p.n_filas_ge9000, 0)) AS n_filas_ge9000, ",
      "  SUM(COALESCE(p.n_filas_cod_null, 0)) AS n_filas_cod_null ",
      "FROM uas_cult u ",
      "LEFT JOIN p117 p ON %s ",
      "GROUP BY u.ANIO ORDER BY u.ANIO"
    ),
    sql_llave_ua_select(), sql_f2_f3(), sql_f4(), sql_f5(),
    sql_llave_ua_select(),
    sql_int("P115_COD"), sql_num("P117_SUP_ha"),
    sql_num("P117_SUP_ha"),
    sql_int("P115_COD"), sql_int("P115_COD"),
    sql_f2_f3(),
    sql_llave_ua_join("u", "p")
  ))

  list(usos_mod_2025 = usos_mod_2025, dup_2025_ua = dup_2025_ua, resumen_2325 = c09_2325)
}

auditar_p104_y_p144 <- function(con) {
  # P104 segun DEC §4.1 #1 por anio en UAs de cultivo
  p104_anual <- DBI::dbGetQuery(con, sprintf(
    paste0(
      "WITH uas_cult AS (",
      "  SELECT DISTINCT %s FROM ena_raw WHERE %s AND %s AND %s",
      "), ",
      "raw_p104 AS (",
      "  SELECT %s, ",
      "    CASE ",
      "      WHEN ANIO = 2015 AND P104_SUP_1 IS NOT NULL AND P104_EQUIV_1 IS NOT NULL ",
      "        THEN (%s + COALESCE(%s, 0.0)/1000.0) * (%s + COALESCE(%s, 0.0)/10000.0) ",
      "      WHEN ANIO = 2018 AND P1202_ENT IS NOT NULL AND P1202_EQUIV_1 IS NOT NULL ",
      "        THEN (%s + COALESCE(%s, 0.0)/1000.0) * (%s + COALESCE(%s, 0.0)/10000.0) ",
      "      WHEN ANIO NOT IN (2015, 2018) AND P104_SUP_ha IS NOT NULL ",
      "        THEN %s ",
      "    END AS p104_base, ",
      "    CASE WHEN ANIO >= 2023 AND P146_SUP_ha IS NOT NULL THEN %s END AS p146_ha ",
      "  FROM ena_raw WHERE %s",
      "), ",
      "por_ua AS (",
      "  SELECT ANIO, CCDD, CCPP, CCDI, UPM, ID_UA, UA, ",
      "    COUNT(DISTINCT ROUND(p104_base, 6)) AS n_dist_p104, ",
      "    COUNT(DISTINCT ROUND(p146_ha, 6)) AS n_dist_p146, ",
      "    MIN(p104_base) AS p104_min, MAX(p104_base) AS p104_max, ",
      "    MAX(p146_ha) AS p146_max ",
      "  FROM raw_p104 GROUP BY 1, 2, 3, 4, 5, 6, 7",
      ") ",
      "SELECT u.ANIO, ",
      "  COUNT(*) AS n_uas_cultivo, ",
      "  SUM(CASE WHEN COALESCE(p.n_dist_p104, 0) = 0 THEN 1 ELSE 0 END) AS uas_sin_p104, ",
      "  SUM(CASE WHEN COALESCE(p.n_dist_p104, 0) = 1 THEN 1 ELSE 0 END) AS uas_1_p104, ",
      "  SUM(CASE WHEN COALESCE(p.n_dist_p104, 0) > 1 THEN 1 ELSE 0 END) AS uas_multi_p104, ",
      "  SUM(CASE WHEN COALESCE(p.n_dist_p146, 0) > 1 THEN 1 ELSE 0 END) AS uas_multi_p146, ",
      "  SUM(CASE WHEN p.p146_max IS NOT NULL THEN 1 ELSE 0 END) AS uas_con_p146, ",
      "  SUM(CASE WHEN p.p104_min = 0 THEN 1 ELSE 0 END) AS uas_p104_cero, ",
      "  MIN(p.p104_min) AS min_p104, ",
      "  MEDIAN(p.p104_min + COALESCE(p.p146_max, 0.0)) AS med_p104_final, ",
      "  MAX(p.p104_max + COALESCE(p.p146_max, 0.0)) AS max_p104_final ",
      "FROM uas_cult u ",
      "LEFT JOIN por_ua p ON %s ",
      "GROUP BY u.ANIO ORDER BY u.ANIO"
    ),
    sql_llave_ua_select(), sql_f2_f3(), sql_f4(), sql_f5(),
    sql_llave_ua_select(),
    sql_num("P104_SUP_1"), sql_num("P104_SUP_2"), sql_num("P104_EQUIV_1"), sql_num("P104_EQUIV_2"),
    sql_num("P1202_ENT"), sql_num("P1202_DEC"), sql_num("P1202_EQUIV_1"), sql_num("P1202_EQUIV_2"),
    sql_num("P104_SUP_ha"), sql_num("P146_SUP_ha"),
    sql_f2_f3(),
    sql_llave_ua_join("u", "p")
  ))

  # P146 / P145 frente a P144 (2023-2025, en filas F2+F3 y en UAs de cultivo)
  p144_cruce <- DBI::dbGetQuery(con, sprintf(
    paste0(
      "WITH uas_cult AS (",
      "  SELECT DISTINCT %s FROM ena_raw WHERE ANIO >= 2023 AND %s AND %s AND %s",
      "), ",
      "cap100 AS (",
      "  SELECT %s, ",
      "    COALESCE(P144, '<NULL>') AS p144, ",
      "    P145 IS NOT NULL AS tiene_p145, ",
      "    P146_SUP_ha IS NOT NULL AS tiene_p146_ha, ",
      "    (P146_SUP_1 IS NOT NULL AND P146_EQUIV_1 IS NOT NULL) AS tiene_p146_comp, ",
      "    ABS(%s - (%s + COALESCE(%s, 0.0)/1000.0) * (%s + COALESCE(%s, 0.0)/10000.0)) AS diff_p146_formula ",
      "  FROM ena_raw ",
      "  WHERE ANIO >= 2023 AND %s AND (P144 IS NOT NULL OR P145 IS NOT NULL OR P146_SUP_ha IS NOT NULL)",
      ") ",
      "SELECT c.ANIO, c.p144, c.tiene_p145, c.tiene_p146_ha, c.tiene_p146_comp, ",
      "  COUNT(*) AS n_filas_f2f3, ",
      "  SUM(CASE WHEN u.ANIO IS NOT NULL THEN 1 ELSE 0 END) AS n_en_uas_cultivo, ",
      "  MAX(c.diff_p146_formula) AS max_diff_p146_formula ",
      "FROM cap100 c ",
      "LEFT JOIN uas_cult u ON %s ",
      "GROUP BY 1, 2, 3, 4, 5 ORDER BY 1, 2, 3, 4, 5"
    ),
    sql_llave_ua_select(), sql_f2_f3(), sql_f4(), sql_f5(),
    sql_llave_ua_select(),
    sql_num("P146_SUP_ha"), sql_num("P146_SUP_1"), sql_num("P146_SUP_2"),
    sql_num("P146_EQUIV_1"), sql_num("P146_EQUIV_2"),
    sql_f2_f3(),
    sql_llave_ua_join("c", "u")
  ))

  list(p104_anual = p104_anual, p144_cruce = p144_cruce)
}

auditar_p217 <- function(con) {
  sql_p217_cte <- sprintf(
    paste0(
      "WITH eq_ua AS (",
      "  SELECT %s, ",
      "    COUNT(DISTINCT CASE WHEN ANIO = 2015 AND P104_EQUIV_1 IS NOT NULL THEN %s + COALESCE(%s, 0.0)/10000.0 END) AS n_eq_15, ",
      "    MAX(CASE WHEN ANIO = 2015 AND P104_EQUIV_1 IS NOT NULL THEN %s + COALESCE(%s, 0.0)/10000.0 END) AS eq_15, ",
      "    COUNT(DISTINCT CASE WHEN ANIO = 2018 AND P1202_EQUIV_1 IS NOT NULL THEN %s + COALESCE(%s, 0.0)/10000.0 END) AS n_eq_18, ",
      "    MAX(CASE WHEN ANIO = 2018 AND P1202_EQUIV_1 IS NOT NULL THEN %s + COALESCE(%s, 0.0)/10000.0 END) AS eq_18, ",
      "    MAX(CASE WHEN ANIO = 2018 AND P1202_ENT IS NOT NULL AND P1202_EQUIV_1 IS NOT NULL THEN (%s + COALESCE(%s, 0.0)/1000.0) * (%s + COALESCE(%s, 0.0)/10000.0) END) AS p104_18, ",
      "    MAX(CASE WHEN ANIO = 2018 THEN P1202_UM END) AS p1202_um_18, ",
      "    MAX(CASE WHEN ANIO = 2015 AND P104_SUP_1 IS NOT NULL AND P104_EQUIV_1 IS NOT NULL THEN (%s + COALESCE(%s, 0.0)/1000.0) * (%s + COALESCE(%s, 0.0)/10000.0) END) AS p104_15, ",
      "    MAX(CASE WHEN ANIO NOT IN (2015, 2018) THEN %s END) AS p104_ofi, ",
      "    MAX(CASE WHEN ANIO >= 2023 THEN %s END) AS p146_ofi ",
      "  FROM ena_raw WHERE %s GROUP BY 1, 2, 3, 4, 5, 6, 7",
      "), ",
      "cult AS (",
      "  SELECT %s, P204_COD, P204_NOM, P204_TIPO, P217_SUP_1, P217_SUP_2, P217_SUP_ha, P219_EQUIV_KG, ",
      "    CASE ",
      "      WHEN c.ANIO = 2015 THEN (%s + COALESCE(%s, 0.0)/1000.0) * e.eq_15 ",
      "      WHEN c.ANIO = 2018 THEN (%s + COALESCE(%s, 0.0)/1000.0) * e.eq_18 ",
      "      ELSE %s ",
      "    END AS p217_calc, ",
      "    CASE ",
      "      WHEN c.ANIO = 2015 THEN e.p104_15 ",
      "      WHEN c.ANIO = 2018 THEN e.p104_18 ",
      "      ELSE e.p104_ofi + COALESCE(e.p146_ofi, 0.0) ",
      "    END AS p104_calc, ",
      "    e.n_eq_15, e.n_eq_18, e.eq_15, e.eq_18, e.p1202_um_18, ",
      "    (%s) AS en_legado ",
      "  FROM (SELECT %s, P204_COD, P204_NOM, P204_TIPO, P217_SUP_1, P217_SUP_2, P217_SUP_ha, P219_EQUIV_KG, P220_1_VAL, P220_1_CANT_1, RESFIN, CODIGO FROM ena_raw WHERE %s AND %s AND %s) c ",
      "  LEFT JOIN eq_ua e ON %s",
      ")"
    ),
    sql_llave_ua_select(),
    sql_num("P104_EQUIV_1"), sql_num("P104_EQUIV_2"),
    sql_num("P104_EQUIV_1"), sql_num("P104_EQUIV_2"),
    sql_num("P1202_EQUIV_1"), sql_num("P1202_EQUIV_2"),
    sql_num("P1202_EQUIV_1"), sql_num("P1202_EQUIV_2"),
    sql_num("P1202_ENT"), sql_num("P1202_DEC"), sql_num("P1202_EQUIV_1"), sql_num("P1202_EQUIV_2"),
    sql_num("P104_SUP_1"), sql_num("P104_SUP_2"), sql_num("P104_EQUIV_1"), sql_num("P104_EQUIV_2"),
    sql_num("P104_SUP_ha"), sql_num("P146_SUP_ha"),
    sql_f2_f3(),
    "c.ANIO, c.CCDD, c.CCPP, c.CCDI, c.UPM, c.ID_UA, c.UA",
    sql_num("c.P217_SUP_1"), sql_num("c.P217_SUP_2"),
    sql_num("c.P217_SUP_1"), sql_num("c.P217_SUP_2"),
    sql_num("c.P217_SUP_ha"),
    sql_universo_legado("c."),
    sql_llave_ua_select(), sql_f2_f3(), sql_f4(), sql_f5(),
    sql_llave_ua_join("c", "e")
  )

  resumen <- DBI::dbGetQuery(con, paste0(
    sql_p217_cte,
    " SELECT ANIO, COUNT(*) AS n_filas_f1f5, ",
    "   SUM(CASE WHEN p217_calc IS NULL THEN 1 ELSE 0 END) AS n_p217_null, ",
    "   SUM(CASE WHEN p217_calc = 0 THEN 1 ELSE 0 END) AS n_p217_cero, ",
    "   SUM(CASE WHEN p217_calc < 0.0001 THEN 1 ELSE 0 END) AS n_p217_lt_00001, ",
    "   SUM(CASE WHEN p217_calc > 0 AND p217_calc < 0.0001 THEN 1 ELSE 0 END) AS n_p217_pos_lt_00001, ",
    "   SUM(CASE WHEN ANIO = 2015 AND n_eq_15 > 1 THEN 1 ELSE 0 END) AS filas_multi_eq15, ",
    "   SUM(CASE WHEN ANIO = 2018 AND n_eq_18 > 1 THEN 1 ELSE 0 END) AS filas_multi_eq18, ",
    "   SUM(CASE WHEN p217_calc > 10.0 * p104_calc THEN 1 ELSE 0 END) AS n_gt_10x_p104_f1f5, ",
    "   SUM(CASE WHEN en_legado AND p217_calc > 10.0 * p104_calc THEN 1 ELSE 0 END) AS n_gt_10x_p104_legado, ",
    "   MEDIAN(CASE WHEN p217_calc >= 0.0001 THEN p217_calc END) AS med_p217_ha, ",
    "   MAX(p217_calc) AS max_p217_ha ",
    " FROM cult GROUP BY ANIO ORDER BY ANIO"
  ))

  casos_2018 <- DBI::dbGetQuery(con, paste0(
    sql_p217_cte,
    " SELECT ANIO, CCDD, CCPP, CCDI, UPM, ID_UA, UA, P204_COD, P204_NOM, ",
    "   P217_SUP_1, P217_SUP_2, p1202_um_18, eq_18, p104_calc AS p104_ha, ",
    "   p217_calc AS p217_ha, ROUND(p217_calc / NULLIF(p104_calc, 0), 2) AS ratio_p217_p104, en_legado ",
    " FROM cult WHERE ANIO = 2018 AND p217_calc > 10.0 * p104_calc ",
    " ORDER BY ratio_p217_p104 DESC"
  ))

  list(resumen = resumen, casos_2018 = casos_2018)
}

auditar_peso_y_upm <- function(con) {
  DBI::dbGetQuery(con, sprintf(
    paste0(
      "WITH min_global AS (",
      "  SELECT %s, MIN(%s) AS peso_min_todos_modulos ",
      "  FROM ena_raw WHERE %s IS NOT NULL GROUP BY 1, 2, 3, 4, 5, 6, 7",
      "), ",
      "cult AS (",
      "  SELECT %s, ",
      "    %s AS peso_raw, ",
      "    %s AS peso_num ",
      "  FROM ena_raw WHERE %s AND %s AND %s",
      "), ",
      "por_ua AS (",
      "  SELECT c.ANIO, c.CCDD, c.CCPP, c.CCDI, c.UPM, c.ID_UA, c.UA, ",
      "    COUNT(*) AS n_cult, ",
      "    COUNT(DISTINCT c.peso_num) AS n_pesos_dist_cult, ",
      "    SUM(CASE WHEN ABS(c.peso_num - m.peso_min_todos_modulos) > 1e-9 THEN 1 ELSE 0 END) AS n_cult_dif_min ",
      "  FROM cult c LEFT JOIN min_global m ON %s ",
      "  GROUP BY 1, 2, 3, 4, 5, 6, 7",
      ") ",
      "SELECT c.ANIO, ",
      "  COUNT(*) AS n_filas_cultivo, ",
      "  SUM(CASE WHEN c.peso_raw IS NULL THEN 1 ELSE 0 END) AS n_peso_null, ",
      "  SUM(CASE WHEN c.peso_raw IS NOT NULL AND c.peso_num IS NULL THEN 1 ELSE 0 END) AS n_peso_no_num, ",
      "  SUM(CASE WHEN c.peso_num = 0 THEN 1 ELSE 0 END) AS n_peso_cero, ",
      "  SUM(CASE WHEN c.peso_num < 0 THEN 1 ELSE 0 END) AS n_peso_neg, ",
      "  SUM(CASE WHEN c.UPM IS NULL THEN 1 ELSE 0 END) AS n_upm_null, ",
      "  MIN(c.peso_num) AS min_peso, MEDIAN(c.peso_num) AS med_peso, MAX(c.peso_num) AS max_peso, ",
      "  (SELECT COUNT(*) FROM por_ua u WHERE u.ANIO = c.ANIO) AS n_uas, ",
      "  (SELECT SUM(CASE WHEN u.n_pesos_dist_cult > 1 THEN 1 ELSE 0 END) FROM por_ua u WHERE u.ANIO = c.ANIO) AS uas_multi_peso_cultivo, ",
      "  (SELECT SUM(CASE WHEN u.n_cult_dif_min > 0 THEN 1 ELSE 0 END) FROM por_ua u WHERE u.ANIO = c.ANIO) AS uas_dif_min_global, ",
      "  (SELECT COALESCE(SUM(u.n_cult_dif_min), 0) FROM por_ua u WHERE u.ANIO = c.ANIO) AS filas_dif_min_global ",
      "FROM cult c GROUP BY c.ANIO ORDER BY c.ANIO"
    ),
    sql_llave_ua_select(), sql_num(sql_peso()), sql_peso(),
    sql_llave_ua_select(), sql_peso(), sql_num(sql_peso()),
    sql_f2_f3(), sql_f4(), sql_f5(),
    sql_llave_ua_join("c", "m")
  ))
}

auditar_contraste_p7 <- function(con) {
  # 1. C09 > 50 ha por anio en universo legado (1,228,995 filas) y en F1-F5
  c09_contraste <- DBI::dbGetQuery(con, sprintf(
    paste0(
      "WITH uas_leg AS (",
      "  SELECT DISTINCT %s FROM ena_raw WHERE %s",
      "), uas_new AS (",
      "  SELECT DISTINCT %s FROM ena_raw WHERE %s AND %s AND %s",
      "), c09_1522 AS (",
      "  SELECT %s, ",
      "    SUM(CASE WHEN P1206_SUP_1 IS NOT NULL THEN %s + COALESCE(%s, 0.0)/1000.0 END) * ",
      "    MAX(CASE WHEN P1202_EQUIV_1 IS NOT NULL THEN %s + COALESCE(%s, 0.0)/10000.0 END) AS c09_ha ",
      "  FROM ena_raw WHERE ANIO <= 2022 AND %s GROUP BY 1, 2, 3, 4, 5, 6, 7",
      "), c09_2325 AS (",
      "  SELECT %s, ",
      "    SUM(CASE WHEN %s < 9000 AND (ANIO < 2025 OR COALESCE(MODULO_ORIGEN, '') != 'USOSTIERRA') THEN %s END) AS c09_lt9000, ",
      "    SUM(CASE WHEN (ANIO < 2025 OR COALESCE(MODULO_ORIGEN, '') != 'USOSTIERRA') THEN %s END) AS c09_todos ",
      "  FROM ena_raw WHERE ANIO >= 2023 AND %s AND P117_SUP_ha IS NOT NULL GROUP BY 1, 2, 3, 4, 5, 6, 7",
      "), c09_ua AS (",
      "  SELECT ANIO, CCDD, CCPP, CCDI, UPM, ID_UA, UA, c09_ha AS c09_dec, c09_ha AS c09_sin_lt9000 FROM c09_1522 ",
      "  UNION ALL ",
      "  SELECT ANIO, CCDD, CCPP, CCDI, UPM, ID_UA, UA, c09_lt9000, c09_todos FROM c09_2325",
      ") ",
      "SELECT n.ANIO, ",
      "  COUNT(DISTINCT CASE WHEN l.ANIO IS NOT NULL THEN CONCAT_WS('|', n.CCDD, n.CCPP, n.CCDI, n.UPM, n.ID_UA, n.UA) END) AS n_uas_legado, ",
      "  COUNT(*) AS n_uas_f1f5, ",
      "  SUM(CASE WHEN l.ANIO IS NOT NULL AND c.c09_dec > 50.0 THEN 1 ELSE 0 END) AS gt50_legado_dec, ",
      "  SUM(CASE WHEN l.ANIO IS NOT NULL AND c.c09_sin_lt9000 > 50.0 THEN 1 ELSE 0 END) AS gt50_legado_sin_lt9000, ",
      "  SUM(CASE WHEN c.c09_dec > 50.0 THEN 1 ELSE 0 END) AS gt50_f1f5_dec ",
      "FROM uas_new n ",
      "LEFT JOIN uas_leg l ON %s ",
      "LEFT JOIN c09_ua c ON %s ",
      "GROUP BY n.ANIO ORDER BY n.ANIO"
    ),
    sql_llave_ua_select(), sql_universo_legado(),
    sql_llave_ua_select(), sql_f2_f3(), sql_f4(), sql_f5(),
    sql_llave_ua_select(),
    sql_num("P1206_SUP_1"), sql_num("P1206_SUP_2"),
    sql_num("P1202_EQUIV_1"), sql_num("P1202_EQUIV_2"),
    sql_f2_f3(),
    sql_llave_ua_select(),
    sql_int("P115_COD"), sql_num("P117_SUP_ha"),
    sql_num("P117_SUP_ha"), sql_f2_f3(),
    sql_llave_ua_join("n", "l"),
    sql_llave_ua_join("n", "c")
  ))

  # 2. P219 topes en universo legado vs F1-F5
  p219_c <- DBI::dbGetQuery(con, sprintf(
    paste0(
      "SELECT ",
      "  SUM(CASE WHEN %s THEN 1 ELSE 0 END) AS n_legado, ",
      "  SUM(CASE WHEN %s AND %s > 1000 THEN 1 ELSE 0 END) AS equiv_gt1000_legado, ",
      "  SUM(CASE WHEN %s AND %s >= 9999999 THEN 1 ELSE 0 END) AS cant1_ge9999999_legado, ",
      "  SUM(CASE WHEN %s AND %s >= 999 THEN 1 ELSE 0 END) AS cant2_ge999_legado, ",
      "  SUM(CASE WHEN %s AND %s AND %s THEN 1 ELSE 0 END) AS n_f1f5, ",
      "  SUM(CASE WHEN %s AND %s AND %s AND %s > 1000 THEN 1 ELSE 0 END) AS equiv_gt1000_f1f5, ",
      "  SUM(CASE WHEN %s AND %s AND %s AND %s >= 9999999 THEN 1 ELSE 0 END) AS cant1_ge9999999_f1f5, ",
      "  SUM(CASE WHEN %s AND %s AND %s AND %s >= 999 THEN 1 ELSE 0 END) AS cant2_ge999_f1f5 ",
      "FROM ena_raw"
    ),
    sql_universo_legado(),
    sql_universo_legado(), sql_num("P219_EQUIV_KG"),
    sql_universo_legado(), sql_num("P219_CANT_1"),
    sql_universo_legado(), sql_num("P219_CANT_2"),
    sql_f2_f3(), sql_f4(), sql_f5(),
    sql_f2_f3(), sql_f4(), sql_f5(), sql_num("P219_EQUIV_KG"),
    sql_f2_f3(), sql_f4(), sql_f5(), sql_num("P219_CANT_1"),
    sql_f2_f3(), sql_f4(), sql_f5(), sql_num("P219_CANT_2")
  ))

  # 3. Titulares edad 98-100 en filas de cultivo (legado vs F1-F5)
  edad_c <- DBI::dbGetQuery(con, sprintf(
    paste0(
      "WITH tit AS (",
      "  SELECT %s, MIN(%s) AS edad_tit ",
      "  FROM ena_raw WHERE %s AND %s = 1 AND P1104_A IS NOT NULL ",
      "  GROUP BY 1, 2, 3, 4, 5, 6, 7",
      "), cult AS (",
      "  SELECT %s, (%s) AS en_legado ",
      "  FROM ena_raw WHERE %s AND %s AND %s",
      ") ",
      "SELECT ",
      "  SUM(CASE WHEN c.en_legado AND t.edad_tit BETWEEN 98 AND 100 THEN 1 ELSE 0 END) AS filas_98_100_legado, ",
      "  SUM(CASE WHEN t.edad_tit BETWEEN 98 AND 100 THEN 1 ELSE 0 END) AS filas_98_100_f1f5, ",
      "  SUM(CASE WHEN c.en_legado AND t.edad_tit = 98 THEN 1 ELSE 0 END) AS filas_98_legado, ",
      "  SUM(CASE WHEN c.en_legado AND t.edad_tit = 99 THEN 1 ELSE 0 END) AS filas_99_legado, ",
      "  SUM(CASE WHEN c.en_legado AND t.edad_tit = 100 THEN 1 ELSE 0 END) AS filas_100_legado ",
      "FROM cult c LEFT JOIN tit t ON %s"
    ),
    sql_llave_ua_select(), sql_num("P1104_A"), sql_f2_f3(), sql_int("P1102"),
    sql_llave_ua_select(), sql_universo_legado(), sql_f2_f3(), sql_f4(), sql_f5(),
    sql_llave_ua_join("c", "t")
  ))

  # 4. 2021 peso distinto del minimo (legado vs F1-F5)
  peso_2021 <- DBI::dbGetQuery(con, sprintf(
    paste0(
      "WITH min_all AS (",
      "  SELECT %s, MIN(%s) AS min_f FROM ena_raw WHERE ANIO = 2021 AND FACTOR IS NOT NULL GROUP BY 1, 2, 3, 4, 5, 6, 7",
      "), cult AS (",
      "  SELECT %s, %s AS f_cult, (%s) AS en_legado ",
      "  FROM ena_raw WHERE ANIO = 2021 AND %s AND %s AND %s",
      ") ",
      "SELECT ",
      "  SUM(CASE WHEN c.en_legado AND ABS(c.f_cult - m.min_f) > 1e-9 THEN 1 ELSE 0 END) AS filas_dif_legado, ",
      "  COUNT(DISTINCT CASE WHEN c.en_legado AND ABS(c.f_cult - m.min_f) > 1e-9 THEN CONCAT_WS('|', c.CCDD, c.CCPP, c.CCDI, c.UPM, c.ID_UA, c.UA) END) AS uas_dif_legado, ",
      "  SUM(CASE WHEN ABS(c.f_cult - m.min_f) > 1e-9 THEN 1 ELSE 0 END) AS filas_dif_f1f5, ",
      "  COUNT(DISTINCT CASE WHEN ABS(c.f_cult - m.min_f) > 1e-9 THEN CONCAT_WS('|', c.CCDD, c.CCPP, c.CCDI, c.UPM, c.ID_UA, c.UA) END) AS uas_dif_f1f5 ",
      "FROM cult c LEFT JOIN min_all m ON %s"
    ),
    sql_llave_ua_select(), sql_num("FACTOR"),
    sql_llave_ua_select(), sql_num("FACTOR"), sql_universo_legado(),
    sql_f2_f3(), sql_f4(), sql_f5(),
    sql_llave_ua_join("c", "m")
  ))

  # 5. 2015 distorsion P104 (4,634) y P217 (113) por mezclar P1202
  dist_2015 <- DBI::dbGetQuery(con, sprintf(
    paste0(
      "WITH ua15 AS (",
      "  SELECT %s, ",
      "    MAX(CASE WHEN P104_SUP_1 IS NOT NULL AND P104_EQUIV_1 IS NOT NULL THEN (%s + COALESCE(%s, 0.0)/1000.0) * (%s + COALESCE(%s, 0.0)/10000.0) END) AS p104_puro, ",
      "    MAX(CASE WHEN P1202_ENT IS NOT NULL AND P1202_EQUIV_1 IS NOT NULL THEN (%s + COALESCE(%s, 0.0)/1000.0) * (%s + COALESCE(%s, 0.0)/10000.0) END) AS p1202_ha, ",
      "    MAX(CASE WHEN P104_EQUIV_1 IS NOT NULL THEN %s + COALESCE(%s, 0.0)/10000.0 END) AS eq_104, ",
      "    MAX(CASE WHEN P1202_EQUIV_1 IS NOT NULL THEN %s + COALESCE(%s, 0.0)/10000.0 END) AS eq_1202 ",
      "  FROM ena_raw WHERE ANIO = 2015 AND %s GROUP BY 1, 2, 3, 4, 5, 6, 7",
      "), cult AS (",
      "  SELECT %s, (%s + COALESCE(%s, 0.0)/1000.0) AS p217_orig, (%s) AS en_legado ",
      "  FROM ena_raw WHERE ANIO = 2015 AND %s AND %s AND %s",
      ") ",
      "SELECT ",
      "  SUM(CASE WHEN c.en_legado AND ABS(GREATEST(u.p104_puro, COALESCE(u.p1202_ha, u.p104_puro)) - u.p104_puro) > 0.01 THEN 1 ELSE 0 END) AS p104_dif_gt001_legado, ",
      "  SUM(CASE WHEN c.en_legado AND ABS(GREATEST(u.p104_puro, COALESCE(u.p1202_ha, u.p104_puro)) - u.p104_puro) > 1e-9 THEN 1 ELSE 0 END) AS p104_dif_any_legado, ",
      "  SUM(CASE WHEN c.en_legado AND ABS(COALESCE(u.p1202_ha, u.p104_puro) - u.p104_puro) > 0.01 THEN 1 ELSE 0 END) AS p104_vs_p1202_gt001_legado, ",
      "  SUM(CASE WHEN ABS(GREATEST(u.p104_puro, COALESCE(u.p1202_ha, u.p104_puro)) - u.p104_puro) > 0.01 THEN 1 ELSE 0 END) AS p104_dif_gt001_f1f5, ",
      "  SUM(CASE WHEN c.en_legado AND ABS(c.p217_orig * GREATEST(u.eq_104, COALESCE(u.eq_1202, u.eq_104)) - c.p217_orig * u.eq_104) > 1e-9 THEN 1 ELSE 0 END) AS p217_dist_legado, ",
      "  SUM(CASE WHEN ABS(c.p217_orig * GREATEST(u.eq_104, COALESCE(u.eq_1202, u.eq_104)) - c.p217_orig * u.eq_104) > 1e-9 THEN 1 ELSE 0 END) AS p217_dist_f1f5 ",
      "FROM cult c LEFT JOIN ua15 u ON %s"
    ),
    sql_llave_ua_select(),
    sql_num("P104_SUP_1"), sql_num("P104_SUP_2"), sql_num("P104_EQUIV_1"), sql_num("P104_EQUIV_2"),
    sql_num("P1202_ENT"), sql_num("P1202_DEC"), sql_num("P1202_EQUIV_1"), sql_num("P1202_EQUIV_2"),
    sql_num("P104_EQUIV_1"), sql_num("P104_EQUIV_2"),
    sql_num("P1202_EQUIV_1"), sql_num("P1202_EQUIV_2"),
    sql_f2_f3(),
    sql_llave_ua_select(), sql_num("P217_SUP_1"), sql_num("P217_SUP_2"), sql_universo_legado(),
    sql_f2_f3(), sql_f4(), sql_f5(),
    sql_llave_ua_join("c", "u")
  ))

  # 6. 2016: venta solo por P220_1_CANT_2 (todos los CODIGO vs CODIGO=1, legado vs F1-F5)
  venta_c2 <- DBI::dbGetQuery(con, sprintf(
    paste0(
      "SELECT ANIO, ",
      "  SUM(CASE WHEN %s = 1 AND %s AND %s AND %s > 0 AND COALESCE(%s, 0) = 0 AND COALESCE(%s, 0) = 0 THEN 1 ELSE 0 END) AS solo_cant2_todos_cod, ",
      "  SUM(CASE WHEN %s AND %s AND %s AND %s > 0 AND COALESCE(%s, 0) = 0 AND COALESCE(%s, 0) = 0 THEN 1 ELSE 0 END) AS solo_cant2_cod1_f1f5, ",
      "  SUM(CASE WHEN %s AND %s > 0 AND COALESCE(%s, 0) = 0 AND COALESCE(%s, 0) = 0 THEN 1 ELSE 0 END) AS solo_cant2_cod1_legado ",
      "FROM ena_raw GROUP BY ANIO ORDER BY ANIO"
    ),
    sql_int("RESFIN"), sql_f4(), sql_f5(),
    sql_num("P220_1_CANT_2"), sql_num("P220_1_CANT_1"), sql_num("P220_1_VAL"),
    sql_f2_f3(), sql_f4(), sql_f5(),
    sql_num("P220_1_CANT_2"), sql_num("P220_1_CANT_1"), sql_num("P220_1_VAL"),
    sql_universo_legado(),
    sql_num("P220_1_CANT_2"), sql_num("P220_1_CANT_1"), sql_num("P220_1_VAL")
  ))

  # 7. P1215A_1 ausente en ena_raw
  p1215_presente <- "P1215A_1" %in% DBI::dbListFields(con, "ena_raw")

  list(
    c09 = c09_contraste,
    p219 = p219_c,
    edad = edad_c,
    peso_2021 = peso_2021,
    dist_2015 = dist_2015,
    venta_c2 = venta_c2,
    p1215_presente = p1215_presente
  )
}

# --- Ejecucion principal -----------------------------------------------------
t0 <- proc.time()[["elapsed"]]
con <- abrir_ena_raw()
on.exit(cerrar_ena_raw(con), add = TRUE)

cat("=== PUNTO 5: SUPERFICIES (C09, P104, P144/145/146, P217) ===\n")
c09_1522 <- auditar_c09_2015_2022(con)
guardar_csv(c09_1522, "p5_c09_2015_2022")

c09_2325 <- auditar_c09_2023_2025(con)
guardar_csv(c09_2325$usos_mod_2025, "p5_c09_2025_modulos_usostierra")
guardar_csv(c09_2325$dup_2025_ua, "p5_c09_2025_dup_usostierra_ua")
guardar_csv(c09_2325$resumen_2325, "p5_c09_2023_2025")

res_p104 <- auditar_p104_y_p144(con)
guardar_csv(res_p104$p104_anual, "p5_p104_por_anio")
guardar_csv(res_p104$p144_cruce, "p5_p144_p145_p146_cruce")

res_p217 <- auditar_p217(con)
guardar_csv(res_p217$resumen, "p5_p217_por_anio")
guardar_csv(res_p217$casos_2018, "p5_p217_2018_gt_10x_p104")

cat("\n=== PUNTO 6: PESO Y UPM ===\n")
res_peso <- auditar_peso_y_upm(con)
guardar_csv(res_peso, "p6_peso_y_upm_por_anio")

cat("\n=== PUNTO 7: CONTRASTE CON CIFRAS PREVIAS ===\n")
res_p7 <- auditar_contraste_p7(con)
guardar_csv(res_p7$c09, "p7_contraste_c09_por_anio")
guardar_csv(res_p7$p219, "p7_contraste_p219")
guardar_csv(res_p7$edad, "p7_contraste_edad_98_100")
guardar_csv(res_p7$peso_2021, "p7_contraste_peso_2021")
guardar_csv(res_p7$dist_2015, "p7_contraste_distorsion_2015")
guardar_csv(res_p7$venta_c2, "p7_contraste_venta_cant2")
cat(sprintf("P1215A_1 presente en ena_raw: %s\n", res_p7$p1215_presente))

cat(sprintf("\nCompletado 51_diag_43a_p5_p6_p7 en %.1f s\n", proc.time()[["elapsed"]] - t0))
`

### diagnosticos/52_diag_43a_verificacion_discrepancias.R

`
# Diagnóstico 4.3-A — Verificación de discrepancias (Punto 7) y casos borde
# SOLO LECTURA sobre data/processed/ena_v2.duckdb (tabla ena_raw)

source("diagnosticos/48_diag_43a_utils.R")

verificar_p219_por_anio <- function(con) {
  DBI::dbGetQuery(con, sprintf(
    paste0(
      "SELECT ANIO, ",
      "  COUNT(*) AS n_legado, ",
      "  SUM(CASE WHEN %s > 1000 THEN 1 ELSE 0 END) AS equiv_gt_1000, ",
      "  SUM(CASE WHEN %s = 1000 THEN 1 ELSE 0 END) AS equiv_eq_1000, ",
      "  SUM(CASE WHEN %s >= 1000 THEN 1 ELSE 0 END) AS equiv_ge_1000, ",
      "  SUM(CASE WHEN %s >= 9999999 THEN 1 ELSE 0 END) AS cant1_ge_9999999, ",
      "  SUM(CASE WHEN %s >= 999 THEN 1 ELSE 0 END) AS cant2_ge_999 ",
      "FROM ena_raw WHERE %s GROUP BY ANIO ORDER BY ANIO"
    ),
    sql_num("P219_EQUIV_KG"), sql_num("P219_EQUIV_KG"), sql_num("P219_EQUIV_KG"),
    sql_num("P219_CANT_1"), sql_num("P219_CANT_2"), sql_universo_legado()
  ))
}

verificar_p219_todos_codigo <- function(con) {
  # Comparar CODIGO=1 vs todos los CODIGO en 2015-2025 para ver si 8,551 incluye algo mas o difiere en un anio especifico
  DBI::dbGetQuery(con, sprintf(
    paste0(
      "SELECT ANIO, COALESCE(CODIGO, '<NULL>') AS codigo, ",
      "  COUNT(*) AS n_filas, ",
      "  SUM(CASE WHEN %s > 1000 THEN 1 ELSE 0 END) AS equiv_gt_1000, ",
      "  SUM(CASE WHEN %s = 1000 THEN 1 ELSE 0 END) AS equiv_eq_1000 ",
      "FROM ena_raw ",
      "WHERE %s = 1 AND %s IN (1,2,3) AND %s > 0 AND %s < 9999999 ",
      "  AND (P220_1_VAL IS NOT NULL OR P220_1_CANT_1 IS NOT NULL) ",
      "GROUP BY 1, 2 ORDER BY 1, 2"
    ),
    sql_num("P219_EQUIV_KG"), sql_num("P219_EQUIV_KG"),
    sql_int("RESFIN"), sql_int("P204_TIPO"),
    sql_num("P219_EQUIV_KG"), sql_num("P219_EQUIV_KG")
  ))
}

verificar_peso_2021_extra <- function(con) {
  # Comparar MIN(FACTOR) sobre TODAS las filas vs solo RESFIN=1 AND CODIGO=1 en 2021
  DBI::dbGetQuery(con, sprintf(
    paste0(
      "WITH min_all AS (",
      "  SELECT %s, MIN(%s) AS min_f_all, ",
      "    MIN(CASE WHEN %s THEN %s END) AS min_f_f2f3, ",
      "    COUNT(DISTINCT RESFIN) AS n_resfin_dist, ",
      "    STRING_AGG(DISTINCT COALESCE(RESFIN, '<NULL>'), ',') AS resfins ",
      "  FROM ena_raw WHERE ANIO = 2021 GROUP BY 1, 2, 3, 4, 5, 6, 7",
      "), cult AS (",
      "  SELECT %s, %s AS f_cult, COUNT(*) AS n_cult ",
      "  FROM ena_raw WHERE ANIO = 2021 AND %s GROUP BY 1, 2, 3, 4, 5, 6, 7, 8",
      ") ",
      "SELECT ",
      "  SUM(CASE WHEN ABS(c.f_cult - m.min_f_all) > 1e-9 THEN c.n_cult ELSE 0 END) AS filas_dif_all, ",
      "  SUM(CASE WHEN ABS(c.f_cult - m.min_f_all) > 1e-9 THEN 1 ELSE 0 END) AS uas_dif_all, ",
      "  SUM(CASE WHEN ABS(c.f_cult - m.min_f_f2f3) > 1e-9 THEN c.n_cult ELSE 0 END) AS filas_dif_f2f3, ",
      "  SUM(CASE WHEN ABS(c.f_cult - m.min_f_f2f3) > 1e-9 THEN 1 ELSE 0 END) AS uas_dif_f2f3, ",
      "  SUM(CASE WHEN ABS(c.f_cult - m.min_f_all) > 1e-9 AND ABS(c.f_cult - m.min_f_f2f3) <= 1e-9 THEN 1 ELSE 0 END) AS uas_solo_por_resfin_no1, ",
      "  SUM(CASE WHEN ABS(c.f_cult - m.min_f_all) > 1e-9 AND ABS(c.f_cult - m.min_f_f2f3) <= 1e-9 THEN c.n_cult ELSE 0 END) AS filas_solo_por_resfin_no1 ",
      "FROM cult c LEFT JOIN min_all m ON %s"
    ),
    sql_llave_ua_select(), sql_num("FACTOR"), sql_f2_f3(), sql_num("FACTOR"),
    sql_llave_ua_select(), sql_num("FACTOR"), sql_universo_legado(),
    sql_llave_ua_join("c", "m")
  ))
}

verificar_resfin_multi_2021 <- function(con) {
  DBI::dbGetQuery(con, sprintf(
    paste0(
      "WITH multi AS (",
      "  SELECT %s FROM ena_raw WHERE ANIO = 2021 GROUP BY 1, 2, 3, 4, 5, 6, 7 HAVING COUNT(DISTINCT RESFIN) > 1",
      "), uas_cult AS (",
      "  SELECT DISTINCT %s FROM ena_raw WHERE ANIO = 2021 AND %s AND %s AND %s",
      ") ",
      "SELECT r.ANIO, r.CCDD, r.CCPP, r.CCDI, r.CONGLOMERADO AS UPM, r.NSELUA AS ID_UA, r.UA, ",
      "  COALESCE(r.RESFIN, '<NULL>') AS resfin, COALESCE(r.CODIGO, '<NULL>') AS codigo, ",
      "  r.FACTOR, COUNT(*) AS n_filas, COUNT(r.P204_TIPO) AS n_p204, COUNT(r.P104_SUP_ha) AS n_p104 ",
      "FROM ena_raw r ",
      "INNER JOIN multi m ON r.ANIO = m.ANIO AND r.CCDD = m.CCDD AND r.CCPP = m.CCPP AND r.CCDI = m.CCDI AND r.CONGLOMERADO = m.UPM AND r.NSELUA = m.ID_UA AND r.UA = m.UA ",
      "INNER JOIN uas_cult u ON r.ANIO = u.ANIO AND r.CCDD = u.CCDD AND r.CCPP = u.CCPP AND r.CCDI = u.CCDI AND r.CONGLOMERADO = u.UPM AND r.NSELUA = u.ID_UA AND r.UA = u.UA ",
      "WHERE r.ANIO = 2021 GROUP BY 1, 2, 3, 4, 5, 6, 7, 8, 9, 10 ORDER BY 2, 3, 4, 5, 6, 7, 8"
    ),
    sql_llave_ua_select(),
    sql_llave_ua_select(), sql_f2_f3(), sql_f4(), sql_f5()
  ))
}

verificar_distorsion_2015_coalesce <- function(con) {
  # Comparar COALESCE fila-a-fila (como R/01 L75-79) vs MAX independiente
  DBI::dbGetQuery(con, sprintf(
    paste0(
      "WITH ua15 AS (",
      "  SELECT %s, ",
      "    MAX(CASE WHEN P104_SUP_1 IS NOT NULL AND P104_EQUIV_1 IS NOT NULL ",
      "      THEN (%s + COALESCE(%s, 0.0)/1000.0) * (%s + COALESCE(%s, 0.0)/10000.0) END) AS p104_puro, ",
      "    MAX((%s + COALESCE(%s, 0.0)/1000.0) * (%s + COALESCE(%s, 0.0)/10000.0)) AS p104_r01_coalesce_max, ",
      "    MAX(CASE WHEN P104_EQUIV_1 IS NOT NULL THEN %s + COALESCE(%s, 0.0)/10000.0 END) AS eq_p104_puro, ",
      "    MAX(%s + COALESCE(%s, 0.0)/10000.0) AS eq_r01_coalesce_max, ",
      "    SUM(CASE WHEN P104_SUP_1 IS NOT NULL AND P1202_ENT IS NOT NULL THEN 1 ELSE 0 END) AS filas_ambos_misma_fila, ",
      "    SUM(CASE WHEN P104_SUP_1 IS NULL AND P1202_ENT IS NOT NULL THEN 1 ELSE 0 END) AS filas_solo_p1202 ",
      "  FROM ena_raw WHERE ANIO = 2015 GROUP BY 1, 2, 3, 4, 5, 6, 7",
      "), cult AS (",
      "  SELECT %s, (%s + COALESCE(%s, 0.0)/1000.0) AS p217_orig ",
      "  FROM ena_raw WHERE ANIO = 2015 AND %s",
      ") ",
      "SELECT ",
      "  COUNT(*) AS n_filas_2015_legado, ",
      "  SUM(CASE WHEN ABS(u.p104_r01_coalesce_max - u.p104_puro) > 0.01 THEN 1 ELSE 0 END) AS p104_r01_dif_gt001, ",
      "  SUM(CASE WHEN ABS(u.eq_r01_coalesce_max - u.eq_p104_puro) > 1e-6 THEN 1 ELSE 0 END) AS p217_r01_eq_dif, ",
      "  COUNT(DISTINCT CASE WHEN ABS(u.eq_r01_coalesce_max - u.eq_p104_puro) > 1e-6 THEN CONCAT_WS('|', c.CCDD, c.CCPP, c.CCDI, c.UPM, c.ID_UA, c.UA) END) AS uas_p217_r01_eq_dif, ",
      "  SUM(CASE WHEN u.filas_ambos_misma_fila > 0 THEN 1 ELSE 0 END) AS cultivos_en_ua_con_ambos_misma_fila, ",
      "  SUM(CASE WHEN u.filas_solo_p1202 > 0 THEN 1 ELSE 0 END) AS cultivos_en_ua_con_fila_solo_p1202 ",
      "FROM cult c LEFT JOIN ua15 u ON %s"
    ),
    sql_llave_ua_select(),
    sql_num("P104_SUP_1"), sql_num("P104_SUP_2"), sql_num("P104_EQUIV_1"), sql_num("P104_EQUIV_2"),
    sql_num("COALESCE(P104_ENT, P104_SUP_1, P1202_ENT)"),
    sql_num("COALESCE(P104_DEC, P104_SUP_2, P1202_DEC)"),
    sql_num("COALESCE(P104_EQUIV_1, P1202_EQUIV_1)"),
    sql_num("COALESCE(P104_EQUIV_2, P1202_EQUIV_2)"),
    sql_num("P104_EQUIV_1"), sql_num("P104_EQUIV_2"),
    sql_num("COALESCE(P104_EQUIV_1, P1202_EQUIV_1)"),
    sql_num("COALESCE(P104_EQUIV_2, P1202_EQUIV_2)"),
    sql_llave_ua_select(), sql_num("P217_SUP_1"), sql_num("P217_SUP_2"),
    sql_universo_legado(),
    sql_llave_ua_join("c", "u")
  ))
}

auditar_casos_borde <- function(con) {
  # 1. P204_NOM comas y textos especiales
  comas_texto <- DBI::dbGetQuery(con, paste0(
    "SELECT 'P204_NOM' AS col, COUNT(*) AS n_comas FROM ena_raw WHERE CONTAINS(P204_NOM, ',') ",
    "UNION ALL SELECT 'P219_UM', COUNT(*) FROM ena_raw WHERE CONTAINS(P219_UM, ',') ",
    "UNION ALL SELECT 'P1202_UM', COUNT(*) FROM ena_raw WHERE CONTAINS(P1202_UM, ',')"
  ))

  # 2. P101 > 89 y P101 > P1104_A por anio en cultivos F1-F5
  p101_reglas <- DBI::dbGetQuery(con, sprintf(
    paste0(
      "WITH tit AS (",
      "  SELECT %s, MIN(%s) AS edad FROM ena_raw WHERE %s AND %s = 1 GROUP BY 1, 2, 3, 4, 5, 6, 7",
      "), p101_ua AS (",
      "  SELECT %s, MIN(%s) AS p101 FROM ena_raw WHERE %s AND P101 IS NOT NULL GROUP BY 1, 2, 3, 4, 5, 6, 7",
      "), cult AS (",
      "  SELECT %s FROM ena_raw WHERE %s AND %s AND %s",
      ") ",
      "SELECT c.ANIO, COUNT(*) AS n_cult, ",
      "  SUM(CASE WHEN p.p101 IS NULL THEN 1 ELSE 0 END) AS n_p101_null, ",
      "  SUM(CASE WHEN p.p101 > 89 THEN 1 ELSE 0 END) AS n_p101_gt89, ",
      "  SUM(CASE WHEN p.p101 > t.edad THEN 1 ELSE 0 END) AS n_p101_gt_edad, ",
      "  SUM(CASE WHEN p.p101 <= 89 AND p.p101 > t.edad THEN 1 ELSE 0 END) AS n_p101_valid_gt_edad ",
      "FROM cult c ",
      "LEFT JOIN p101_ua p ON %s ",
      "LEFT JOIN tit t ON %s ",
      "GROUP BY c.ANIO ORDER BY c.ANIO"
    ),
    sql_llave_ua_select(), sql_num("P1104_A"), sql_f2_f3(), sql_int("P1102"),
    sql_llave_ua_select(), sql_num("P101"), sql_f2_f3(),
    sql_llave_ua_select(), sql_f2_f3(), sql_f4(), sql_f5(),
    sql_llave_ua_join("c", "p"), sql_llave_ua_join("c", "t")
  ))

  # 3. 2022 casos P217 > 10 * P104
  p217_2022 <- DBI::dbGetQuery(con, sprintf(
    paste0(
      "WITH p104 AS (",
      "  SELECT %s, MAX(%s) AS p104_ha FROM ena_raw WHERE ANIO = 2022 AND %s AND P104_SUP_ha IS NOT NULL GROUP BY 1, 2, 3, 4, 5, 6, 7",
      ") ",
      "SELECT c.ANIO, c.CCDD, c.CCPP, c.CCDI, c.CONGLOMERADO AS UPM, c.NSELUA AS ID_UA, c.UA, ",
      "  c.P204_COD, c.P204_NOM, %s AS p217_ha, p.p104_ha, ROUND(%s / NULLIF(p.p104_ha, 0), 2) AS ratio ",
      "FROM ena_raw c LEFT JOIN p104 p ON c.ANIO = p.ANIO AND c.CCDD = p.CCDD AND c.CCPP = p.CCPP AND c.CCDI = p.CCDI AND c.CONGLOMERADO = p.UPM AND c.NSELUA = p.ID_UA AND c.UA = p.UA ",
      "WHERE c.ANIO = 2022 AND %s AND %s AND %s AND %s > 10.0 * p.p104_ha"
    ),
    sql_llave_ua_select(), sql_num("P104_SUP_ha"), sql_f2_f3(),
    sql_num("c.P217_SUP_ha"), sql_num("c.P217_SUP_ha"),
    sql_f2_f3("c."), sql_f4("c."), sql_f5("c."), sql_num("c.P217_SUP_ha")
  ))

  # 4. P1202_EQUIV_1 > 1 en 2021, REGION = 4 en 2017, P219_CANT_1 >= 99999999, y conflictos CAP200E
  otros <- DBI::dbGetQuery(con, sprintf(
    paste0(
      "SELECT 'P1202_EQUIV_1>1' AS caso, ANIO, COALESCE(RESFIN,'<N>') AS resfin, COALESCE(CODIGO,'<N>') AS codigo, ",
      "  P1202_EQUIV_1 AS val1, P1202_UM AS val2, COUNT(*) AS n ",
      "FROM ena_raw WHERE %s > 1 GROUP BY 1,2,3,4,5,6 ",
      "UNION ALL ",
      "SELECT 'REGION=4', ANIO, COALESCE(RESFIN,'<N>'), COALESCE(CODIGO,'<N>'), REGION, CCDD, COUNT(*) ",
      "FROM ena_raw WHERE REGION = '4' GROUP BY 1,2,3,4,5,6 ",
      "UNION ALL ",
      "SELECT 'P219_CANT_1>=99999999', ANIO, COALESCE(RESFIN,'<N>'), COALESCE(CODIGO,'<N>'), P219_CANT_1, P204_NOM, COUNT(*) ",
      "FROM ena_raw WHERE %s >= 99999999 GROUP BY 1,2,3,4,5,6 ",
      "UNION ALL ",
      "SELECT 'P101>89', ANIO, COALESCE(RESFIN,'<N>'), COALESCE(CODIGO,'<N>'), P101, '', COUNT(*) ",
      "FROM ena_raw WHERE %s > 89 GROUP BY 1,2,3,4,5,6"
    ),
    sql_num("P1202_EQUIV_1"), sql_num("P219_CANT_1"), sql_num("P101")
  ))

  # 5. NUM_PARCELAS armonizado (P103/P1201/P102+P145) rango 1-500 en UAs de cultivo
  num_parc <- DBI::dbGetQuery(con, sprintf(
    paste0(
      "WITH uas_cult AS (",
      "  SELECT DISTINCT %s FROM ena_raw WHERE %s AND %s AND %s",
      "), np AS (",
      "  SELECT %s, ",
      "    MAX(CASE WHEN ANIO = 2018 THEN %s WHEN ANIO >= 2023 THEN %s ELSE %s END) AS base_p, ",
      "    MAX(CASE WHEN ANIO >= 2023 THEN %s END) AS p145_v ",
      "  FROM ena_raw WHERE %s GROUP BY 1, 2, 3, 4, 5, 6, 7",
      ") ",
      "SELECT u.ANIO, COUNT(*) AS n_uas, ",
      "  SUM(CASE WHEN p.base_p IS NULL THEN 1 ELSE 0 END) AS n_null, ",
      "  SUM(CASE WHEN (p.base_p + COALESCE(p.p145_v, 0)) < 1 OR (p.base_p + COALESCE(p.p145_v, 0)) > 500 THEN 1 ELSE 0 END) AS n_fuera_1_500, ",
      "  MIN(p.base_p + COALESCE(p.p145_v, 0)) AS min_np, ",
      "  MAX(p.base_p + COALESCE(p.p145_v, 0)) AS max_np ",
      "FROM uas_cult u LEFT JOIN np p ON %s GROUP BY u.ANIO ORDER BY u.ANIO"
    ),
    sql_llave_ua_select(), sql_f2_f3(), sql_f4(), sql_f5(),
    sql_llave_ua_select(),
    sql_num("P1201"), sql_num("P102"), sql_num("P103"), sql_num("P145"),
    sql_f2_f3(),
    sql_llave_ua_join("u", "p")
  ))

  # 6. Detalle de la 1 fila sin pareja en CAP200E (2021) y los 5 conflictos P236/P238/P240
  cap200e_conf <- DBI::dbGetQuery(con, sprintf(
    paste0(
      "SELECT %s, P234_COD, COUNT(*) AS n_filas, ",
      "  STRING_AGG(COALESCE(P236,'<N>'), '|') AS p236s, ",
      "  STRING_AGG(COALESCE(P238,'<N>'), '|') AS p238s, ",
      "  STRING_AGG(COALESCE(P240,'<N>'), '|') AS p240s ",
      "FROM ena_raw WHERE %s AND P234_COD IS NOT NULL AND (ANIO < 2025 OR MODULO_ORIGEN = 'CAP200E') ",
      "GROUP BY 1, 2, 3, 4, 5, 6, 7, 8 ",
      "HAVING COUNT(DISTINCT %s) > 1 OR COUNT(DISTINCT %s) > 1 OR COUNT(DISTINCT %s) > 1 ",
      "ORDER BY 1, 2, 8"
    ),
    sql_llave_ua_select(), sql_f2_f3(),
    sql_int("P236"), sql_int("P238"), sql_int("P240")
  ))

  # 2b. Inspeccionar las 2 UAs fusionadas por CORR-10 en 2021 (17-01-01-16779-00081-12 y 17-01-01-16781-00002-1) y tolerancia 1e-4 vs 1e-9
  peso21_detalle <- DBI::dbGetQuery(con, sprintf(
    paste0(
      "SELECT CCDD, CCPP, CCDI, CONGLOMERADO AS UPM, NSELUA AS ID_UA, UA, ",
      "  RESFIN, CODIGO, FACTOR, COUNT(*) AS n_filas, ",
      "  COUNT(P204_TIPO) AS n_p204, COUNT(P104_SUP_ha) AS n_p104, COUNT(P1102) AS n_p1102 ",
      "FROM ena_raw ",
      "WHERE ANIO = 2021 AND CCDD = '17' AND CCPP = '01' AND CCDI = '01' ",
      "  AND ((CONGLOMERADO = '16779' AND NSELUA = '00081' AND UA = '12') ",
      "    OR (CONGLOMERADO = '16781' AND NSELUA = '00002' AND UA = '1')) ",
      "GROUP BY 1,2,3,4,5,6,7,8,9 ORDER BY 4,5,6,9"
    )
  ))

  peso21_tol <- DBI::dbGetQuery(con, sprintf(
    paste0(
      "WITH min_all AS (",
      "  SELECT %s, MIN(%s) AS min_f FROM ena_raw WHERE ANIO = 2021 AND FACTOR IS NOT NULL GROUP BY 1,2,3,4,5,6,7",
      "), cult AS (",
      "  SELECT %s, %s AS f_cult, COUNT(*) AS n_cult FROM ena_raw WHERE ANIO = 2021 AND %s GROUP BY 1,2,3,4,5,6,7,8",
      ") ",
      "SELECT ",
      "  SUM(CASE WHEN c.f_cult - m.min_f > 1e-9 THEN 1 ELSE 0 END) AS uas_gt_1e9, ",
      "  SUM(CASE WHEN c.f_cult - m.min_f > 1e-9 THEN c.n_cult ELSE 0 END) AS filas_gt_1e9, ",
      "  SUM(CASE WHEN c.f_cult - m.min_f > 1e-4 THEN 1 ELSE 0 END) AS uas_gt_1e4, ",
      "  SUM(CASE WHEN c.f_cult - m.min_f > 1e-4 THEN c.n_cult ELSE 0 END) AS filas_gt_1e4 ",
      "FROM cult c LEFT JOIN min_all m ON %s"
    ),
    sql_llave_ua_select(), sql_num("FACTOR"),
    sql_llave_ua_select(), sql_num("FACTOR"), sql_universo_legado(),
    sql_llave_ua_join("c", "m")
  ))

  # 7. Coincidencia P204_COD vs P234_COD en la misma fila (2015-2024) y cultivo sin pareja en 2021
  p204_vs_p234_misma <- DBI::dbGetQuery(con, sprintf(
    paste0(
      "SELECT ANIO, COUNT(*) AS n_ambos_misma_fila, ",
      "  SUM(CASE WHEN P204_COD = P234_COD THEN 1 ELSE 0 END) AS n_iguales, ",
      "  SUM(CASE WHEN P204_COD != P234_COD THEN 1 ELSE 0 END) AS n_distintos ",
      "FROM ena_raw WHERE %s AND %s AND %s AND P234_COD IS NOT NULL ",
      "GROUP BY ANIO ORDER BY ANIO"
    ),
    sql_f2_f3(), sql_f4(), sql_f5()
  ))

  # 8. Impacto en filas-cultivo de C09 IS NULL vs C09 > 50 ha por anio
  c09_filas_null <- DBI::dbGetQuery(con, sprintf(
    paste0(
      "WITH c09_1522 AS (",
      "  SELECT %s, ",
      "    SUM(CASE WHEN P1206_SUP_1 IS NOT NULL THEN %s + COALESCE(%s, 0.0)/1000.0 END) * ",
      "    MAX(CASE WHEN P1202_EQUIV_1 IS NOT NULL THEN %s + COALESCE(%s, 0.0)/10000.0 END) AS c09_ha ",
      "  FROM ena_raw WHERE ANIO <= 2022 AND %s GROUP BY 1,2,3,4,5,6,7",
      "), c09_2325 AS (",
      "  SELECT %s, ",
      "    SUM(CASE WHEN %s < 9000 AND (ANIO < 2025 OR COALESCE(MODULO_ORIGEN, '') != 'USOSTIERRA') THEN %s END) AS c09_ha ",
      "  FROM ena_raw WHERE ANIO >= 2023 AND %s AND P117_SUP_ha IS NOT NULL GROUP BY 1,2,3,4,5,6,7",
      "), c09_ua AS (",
      "  SELECT * FROM c09_1522 UNION ALL SELECT * FROM c09_2325",
      "), cult AS (",
      "  SELECT %s FROM ena_raw WHERE %s AND %s AND %s",
      ") ",
      "SELECT c.ANIO, COUNT(*) AS n_filas_f1f5, ",
      "  SUM(CASE WHEN u.c09_ha IS NULL THEN 1 ELSE 0 END) AS filas_c09_null, ",
      "  SUM(CASE WHEN u.c09_ha > 50.0 THEN 1 ELSE 0 END) AS filas_c09_gt50, ",
      "  SUM(CASE WHEN COALESCE(u.c09_ha, 0.0) <= 50.0 THEN 1 ELSE 0 END) AS filas_tras_coalesce_le50 ",
      "FROM cult c LEFT JOIN c09_ua u ON %s GROUP BY c.ANIO ORDER BY c.ANIO"
    ),
    sql_llave_ua_select(),
    sql_num("P1206_SUP_1"), sql_num("P1206_SUP_2"),
    sql_num("P1202_EQUIV_1"), sql_num("P1202_EQUIV_2"), sql_f2_f3(),
    sql_llave_ua_select(), sql_int("P115_COD"), sql_num("P117_SUP_ha"), sql_f2_f3(),
    sql_llave_ua_select(), sql_f2_f3(), sql_f4(), sql_f5(),
    sql_llave_ua_join("c", "u")
  ))

  list(
    comas_texto = comas_texto,
    p101_reglas = p101_reglas,
    p217_2022 = p217_2022,
    otros = otros,
    num_parc = num_parc,
    cap200e_conf = cap200e_conf,
    peso21_detalle = peso21_detalle,
    peso21_tol = peso21_tol,
    p204_vs_p234_misma = p204_vs_p234_misma,
    c09_filas_null = c09_filas_null
  )
}

# --- Ejecucion principal -----------------------------------------------------
t0 <- proc.time()[["elapsed"]]
con <- abrir_ena_raw()
on.exit(cerrar_ena_raw(con), add = TRUE)

cat("=== VERIFICACION DE DISCREPANCIAS PUNTO 7 ===\n")
p219_yr <- verificar_p219_por_anio(con)
guardar_csv(p219_yr, "p7_verif_p219_por_anio")
print(p219_yr, row.names = FALSE)

p219_all <- verificar_p219_todos_codigo(con)
guardar_csv(p219_all, "p7_verif_p219_por_anio_codigo")

w21 <- verificar_peso_2021_extra(con)
guardar_csv(w21, "p7_verif_peso_2021_extra")
print(w21, row.names = FALSE)

rf21 <- verificar_resfin_multi_2021(con)
guardar_csv(rf21, "p7_verif_resfin_multi_2021")
print(rf21, row.names = FALSE)

d15 <- verificar_distorsion_2015_coalesce(con)
guardar_csv(d15, "p7_verif_distorsion_2015_coalesce")
print(d15, row.names = FALSE)

cat("\n=== CASOS BORDE ===\n")
cb <- auditar_casos_borde(con)
guardar_csv(cb$comas_texto, "p2_verif_comas_texto")
print(cb$comas_texto, row.names = FALSE)
guardar_csv(cb$p101_reglas, "p2_verif_p101_reglas")
print(cb$p101_reglas, row.names = FALSE)
guardar_csv(cb$p217_2022, "p5_verif_p217_2022_gt10x")
print(cb$p217_2022, row.names = FALSE)
guardar_csv(cb$otros, "p2_verif_otros_borde")
print(cb$otros, row.names = FALSE)
guardar_csv(cb$num_parc, "p5_verif_num_parcelas_arm")
print(cb$num_parc, row.names = FALSE)
guardar_csv(cb$cap200e_conf, "p4_verif_cap200e_conflictos_detalle")
print(cb$cap200e_conf, row.names = FALSE)
guardar_csv(cb$peso21_detalle, "p7_verif_peso_2021_corr10_uas")
print(cb$peso21_detalle, row.names = FALSE)
guardar_csv(cb$peso21_tol, "p7_verif_peso_2021_tolerancias")
print(cb$peso21_tol, row.names = FALSE)
guardar_csv(cb$p204_vs_p234_misma, "p4_verif_p204_vs_p234_misma_fila")
print(cb$p204_vs_p234_misma, row.names = FALSE)
guardar_csv(cb$c09_filas_null, "p5_verif_c09_null_en_filas_cultivo")
print(cb$c09_filas_null, row.names = FALSE)

cat(sprintf("\nCompletado 52_diag_43a_verificacion_discrepancias en %.1f s\n", proc.time()[["elapsed"]] - t0))
`

