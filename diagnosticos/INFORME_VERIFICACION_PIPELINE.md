# Informe de Verificación del Pipeline Actual (`R/01` y `R/02`) — ENA 2015–2025

> **Naturaleza del documento:** Diagnóstico técnico de verificación en modo **solo lectura** sobre el código fuente (`R/00_config_y_utils.R`, `R/01_unificar_y_auditar_fuentes.R`, `R/02_construir_variables_y_consolidar.R`, `R/03_particion_temporal_e_imputacion.R`) y sus salidas generadas (`data/processed/ENA_2015_2025.duckdb`, `data/processed/dataset_modelo_2015_2025.parquet`), contrastados contra los hallazgos de [INFORME_REVISION_VARIABLES.md](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/INFORME_REVISION_VARIABLES.md) y los microdatos crudos cacheados (`2015–2025`). No se modificó ningún archivo fuera de `diagnosticos/`.
>
> **Población evaluada (decisión aprobada):** Persona Natural (`CODIGO = 1`), años `2015–2025` (`1,228,995` filas-cultivo en el parquet actual; `2020` no existe en fuente INEI).

---

## 1. Resumen Ejecutivo (Bugs Confirmados Ordenados por Gravedad)

1. **[CRÍTICO — Faltante de esquema]** `P212` y `P213` (aprobadas en el bloque Ex-Ante) están **ausentes (`100%`)** de `dataset_modelo_2015_2025.parquet` por exclusión explícita (`R/00` L34, L106; `R/02` L368–369), aunque ya existen íntegras en `ENA_2015_2025.duckdb` (`R/01` L85–86).
2. **[CRÍTICO — Población no filtrada]** `R/02` L286–291 **no filtra `CODIGO = 1`**: el parquet actual retiene **`38,697` filas de Empresas (`CODIGO = 2`)** (`2015–2019`, `2024–2025`), incumpliendo la población aprobada de solo Persona Natural.
3. **[ALTO — Ponderadores 2021 corruptos]** `R/02` L86 y L209 asignan `MIN(FACTOR_PRODUCTOR)` global entre todos los módulos en vez del factor de `CAP200AB`, distorsionando **`15,245` filas (`2,931` UAs; `12.47%` de 2021)** hasta `1.9566x` (`-13,085` productores expandidos).
4. **[ALTO — Pérdida indebida en `PRODUCCION_KG`]** `R/02` L222–223 anulan **`8,551` registros válidos** (`P219_EQUIV_KG > 1000`, `99.99%` con rendimientos plausibles: `4,602` en `CORTES`, `5,294` de alfalfa) y **`10` cosechas válidas** de pastos (`P219_CANT_1 >= 9,999,999`, `30–55 t/ha`).
5. **[ALTO — Distorsión 10,000x en `P217_SUP_ha` y sesgo en `P104_SUP_ha` (2015)]** `R/01` L75–79 fusiona `P104_*` con `P1202_*` y `R/02` L91–98 aplica `MAX(...)`: en 2015 contamina `EQUIV_UA` en **`113` filas (`35` UAs)** (distorsión hasta `10,000x`, `48` filas `≥100x`: `0.40 ha → 4,000 ha`) e infla `P104_SUP_ha` en **`4,634` filas (`4.61%`)**. En 2018 hay `8` filas con error de unidad crudo INEI (`hasta 10,000x`).
6. **[MEDIO — Nivel de agregación y mezcla en `P111_1`]** `R/02` L112–118 agrega tenencia por `MAX` a nivel UA (en vez de unir por parcela): difiere de la parcela exacta en **`97,648` filas (`8.63%`, `7.65%–9.38%/año`)**. Además `COALESCE(..., P1215A_1)` (`R/01` L81) altera **`1,647` filas** (`2018/2019/2022`) sin rescatar ningún NA.
7. **[BAJO / LATENTE]** (a) `R/01`/`R/02` no normalizan `UA` (`0` cultivos afectados en 2021 hoy, riesgo latente); (b) separación de `CAP200A` es implícita vía `P219_EQUIV_KG` (`0` fugas hoy, frágil); (c) `ESTRATO` es `100% NULL` en el parquet (`R/01` no lo ingesta); (d) `P1104_A BETWEEN 15 AND 97` anula `334` filas de titulares de 98–100 años. **Verificados 100% correctos:** `NUM_PARCELAS`, titular `P1102 = 1`, cruce `P236/P238/P240` por cultivo (`P234_COD`), `P214` y preservación de huecos (`P101`, `P901`, `P905`, `P1106`).

---

## 2. Resultados Detallados de las 13 Verificaciones Obligatorias

> **Evidencia base:** Todos los conteos se generaron ejecutando [10_verificacion_pipeline_v2.R](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/10_verificacion_pipeline_v2.R) y [11_verificacion_profunda_v2.R](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/11_verificacion_profunda_v2.R) sobre `dataset_modelo_2015_2025.parquet` (`1,267,692` filas totales = `1,228,995` `CODIGO=1` + `38,697` `CODIGO=2`), `ENA_2015_2025.duckdb` (`READ_ONLY`) y los cachés crudos `diagnosticos/cache/*.parquet` ([v2_00_esquema_parquet.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/v2_00_esquema_parquet.csv)).

---

### Verificación 1 — `NUM_PARCELAS`

- **HECHO (Código):**
  - [R/01_unificar_y_auditar_fuentes.R](file:///c:/Users/pc/Downloads/data_science/Data_Science_/R/01_unificar_y_auditar_fuentes.R#L72-L74) ingesta por separado `P102`, `P103` y `P1201`.
  - [R/02_construir_variables_y_consolidar.R](file:///c:/Users/pc/Downloads/data_science/Data_Science_/R/02_construir_variables_y_consolidar.R#L101-L110) construye `NUM_PARCELAS` en `tmp_perfil_ua` con la regla exacta: `ANIO >= 2023 -> P102`, `ANIO = 2018 -> P1201`, `ELSE -> P103`, filtrando `BETWEEN 1 AND 500` y agregando con `MIN(...)`.
- **HECHO (Evidencia empírica, `CODIGO = 1` — [v2_01_num_parcelas.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/v2_01_num_parcelas.csv)):**

| Año | Filas `COD=1` | NA Parquet | Mediana Parquet | Mediana Armonizada Correcta | Mediana solo `P103` | Mediana solo `P102` | Mediana `P1201` | Filas ≠ Armonizada | Filas ≠ solo `P103` |
| :---: | ---: | ---: | :---: | :---: | :---: | :---: | :---: | ---: | ---: |
| 2015 | 100,462 | 0 | 3 | 3 | 3 | NA | 3 | **0** | 0 |
| 2016 | 117,097 | 0 | 3 | 3 | 3 | NA | 3 | **0** | 0 |
| 2017 | 120,429 | 0 | 3 | 3 | 3 | NA | 3 | **0** | 0 |
| 2018 | 117,895 | 0 | 3 | 3 | NA | NA | 3 | **0** | 117,895 |
| 2019 | 116,244 | 0 | 3 | 3 | 3 | NA | 3 | **0** | 0 |
| 2021 | 122,234 | 0 | 3 | 3 | 3 | NA | 3 | **0** | 0 |
| 2022 | 105,609 | 0 | 3 | 3 | 3 | NA | 3 | **0** | 0 |
| 2023 | 113,273 | 0 | 3 | 3 | **1** | 3 | 1 | **0** | 90,339 |
| 2024 | 161,328 | 0 | 3 | 3 | **1** | 3 | 1 | **0** | 128,949 |
| 2025 | 154,424 | 0 | 3 | 3 | **1** | 3 | 1 | **0** | 118,757 |

- **INTERPRETACIÓN:** **CORRECTO.** `R/02` ya armoniza exactamente `P103` (2015–17, 2019, 2021–22), `P1201` (2018) y `P102` (2023–25), con `0` discrepancias en toda la serie y mediana constante `= 3`. No requiere corrección.

---

### Verificación 2 — Uniones en 2021 (`UA` con ceros a la izquierda `'0001'`)

- **HECHO (Código):**
  - [R/01_unificar_y_auditar_fuentes.R](file:///c:/Users/pc/Downloads/data_science/Data_Science_/R/01_unificar_y_auditar_fuentes.R#L66) extrae `UA` con `NULLIF(TRIM("UA"), '')` (sin eliminar ceros a la izquierda).
  - [R/02_construir_variables_y_consolidar.R](file:///c:/Users/pc/Downloads/data_science/Data_Science_/R/02_construir_variables_y_consolidar.R#L85) agrupa por `UA` textual exacto y cruza por igualdad exacta `c.UA = p.UA` (L274) y `c.UA = e.UA` (L284). **No normaliza `UA`.**
- **HECHO (Evidencia empírica en 2021 — [v2_02_uniones_2021_ua.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/v2_02_uniones_2021_ua.csv), [v2_02_filas_ua4_2021.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/v2_02_filas_ua4_2021.csv), [v2_11a_ua4_2021_columnas_activas.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/v2_11a_ua4_2021_columnas_activas.csv), [v2_11a_ua4_2021_cruce_parquet.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/v2_11a_ua4_2021_cruce_parquet.csv)):**
  - En los `122,234` cultivos de `CAP200AB` 2021: **`0` filas** tienen `UA` de 4 dígitos (`'0001'`).
  - Fallos de unión en `CAP200AB` 2021 (llave `UA` cruda vs `UA` normalizada sin ceros):
    - Perfil UA / `P104`: **`0` cruda / `0` normalizada**.
    - Cap. 1100 (`P1103`, `P1105`): **`0` / `0`** (`P1104_A`: `53` / `53`, todas por el filtro `P1104_A BETWEEN 15 AND 97`, no por unión).
    - Cap. 700 (`P701`, `P704`, `P707_1`) y Cap. 800 (`P801`): **`0` / `0`**.
    - Cap. 900 (`P901`, `P905`): `122,234` / `122,234` (módulo inexistente en cuestionario 2021).
    - Cap. 1000 (`P1001A_TOTAL`): **`0` / `0`**.
    - Cap. 200E (`P236`, `P238`, `P240`): **`1` / `1`** (no se resuelve normalizando `UA`).
  - **Origen exacto de las `9,520` filas (`6,118` UAs) con `LENGTH(TRIM(UA)) = 4` (`'0001'..'0021'`) en 2021:** contienen únicamente `P102_1`, `P102_2`, `FACTOR` e identificadores geográficos, y **`0` registros** en `P103`, `P104`, `P204`, `P236`, `P301A_3`, `P701`, `P801`, `P1001A_TOTAL` o `P1103`. Incluso normalizando todos los componentes de la llave (`CONGLOMERADO`, `NSELUA`, `UA`), solo **`2` de `6,118` UAs** coinciden con el parquet de 2021.
  - **Comparación `% NA` en el parquet (`CODIGO = 1`): 2021 vs 2019 y 2022 ([v2_11a_comparacion_na_2019_2021_2022.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/v2_11a_comparacion_na_2019_2021_2022.csv)):** todas las variables presentes en cuestionario 2021 exhiben `0.000%` NA en 2021 —idéntico a 2019 y 2022— salvo `P1104_A` (`0.043%` vs `0.023%` en 2019 y `0.045%` en 2022), `P236/P238/P240` (`0.001%` = 1 fila vs `0.000%`), `P217_SUP_ha` (`0.002%` = 2 filas vs `0.006%` y `0.000%`) y `PRODUCCION_KG` (`0.623%` vs `0.554%` y `0.555%`). Los únicos `100%` NA en 2021 son los 4 huecos estructurales del cuestionario (`P101`, `P901`, `P905`, `P1106`) más las 2 variables ausentes del esquema (`P212`, `P213`).
- **INTERPRETACIÓN:** **PARCIALMENTE CORRECTO (riesgo latente, `0` filas afectadas hoy).** Empíricamente, la falta de normalización de `UA` **no rompió ninguna unión de cultivos en 2021** porque todos los módulos del modelo en 2021 comparten `UA` sin ceros iniciales (el relleno `'0001'` solo apareció en un submódulo auxiliar `P102_1/P102_2`). Conviene igualmente normalizar `UA` (`LTRIM(..., '0')` o `TRY_CAST AS BIGINT`) en `R/01` como defensa contra futuros años o módulos.

---

### Verificación 3 — Cap. 1100 Titular (`P1102 = 1`)

- **HECHO (Código):**
  - [R/02_construir_variables_y_consolidar.R](file:///c:/Users/pc/Downloads/data_science/Data_Science_/R/02_construir_variables_y_consolidar.R#L129-L132) filtra explícitamente `ROUND(num(P1102)) = 1` en las cuatro variables del titular (`P1103`, `P1104_A`, `P1105`, `P1106`), acotando `P1104_A BETWEEN 15 AND 97`, `P1105 BETWEEN 1 AND 10` y `P1106 BETWEEN 1 AND 7`.
- **HECHO (Evidencia empírica — [v2_03_cap1100_titular.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/v2_03_cap1100_titular.csv), [v2_11b_p1104a_anulados_detalle.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/v2_11b_p1104a_anulados_detalle.csv)):**
  - En los 10 años (`1,228,995` filas `CODIGO = 1`): `sin_titular_en_raw = 0`, `multi_titular_en_raw = 0`, `diff_p1103 = 0`, `diff_p1104a_vs_15_97 = 0`, `diff_p1105 = 0`, `diff_p1106 = 0`. **Cero cultivos contaminados por otros miembros del hogar.**
  - El límite superior `<= 97` de `P1104_A` anula **`334` filas-cultivo (`99` UAs)** acumuladas en 2015–2025 (`16–53` filas/año): **`323` filas (`93` UAs) con edad `98`**, **`8` filas (`5` UAs) con edad `99`** y **`3` filas (`1` UA) con edad `100`** (`0` con `< 15`).
- **INTERPRETACIÓN:** **CORRECTO** respecto al filtro de titular (`P1102 = 1`). Como ajuste menor opcional, podría ampliarse el techo de edad a `98` o `100` (descartando solo `99` si se documenta como centinela "No sabe"), aunque el impacto actual es marginal (`0.027%`).

---

### Verificación 4 — Tenencia (`P111_1` / `P110_1` / `P1215A_1`)

- **HECHO (Código):**
  - [R/01_unificar_y_auditar_fuentes.R](file:///c:/Users/pc/Downloads/data_science/Data_Science_/R/01_unificar_y_auditar_fuentes.R#L81) unifica `COALESCE(P111_1, P110_1, P1215A_1)` en una sola columna `P111_1`.
  - [R/02_construir_variables_y_consolidar.R](file:///c:/Users/pc/Downloads/data_science/Data_Science_/R/02_construir_variables_y_consolidar.R#L112-L118) agrega a **nivel UA** mediante `MAX(CASE WHEN 1 THEN 1 WHEN 0 THEN 0 END)`, asignando `1` a todos los cultivos de la UA si al menos una parcela es propia. No realiza unión a nivel parcela (`P105`/`P105_N`).
- **HECHO (Evidencia empírica — [v2_04_p111_1_tenencia.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/v2_04_p111_1_tenencia.csv), [v2_11c_p111_1_parcela_norm_y_p1215a.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/v2_11c_p111_1_parcela_norm_y_p1215a.csv)):**
  - **Cobertura temporal:** Sí cubre 2015–2022 (`P110_1`) y 2023–2025 (`P111_1`), con **`0` NA (`0.00%`)** en los 10 años.
  - **Discrepancia parcela exacta vs `MAX` a nivel UA:**

| Año | Filas `COD=1` | Con tenencia de parcela exacta (`P105/P105_N`) | Difiere parcela exacta vs UA `MAX` | `%` Difiere | Filas solo `P1215A_1` sin `P110_1` | Conflicto `P110_1` vs `P1215A_1` (altera `MAX`) |
| :---: | ---: | ---: | ---: | :---: | ---: | :---: |
| 2015 | 100,462 | 100,462 | 7,724 | 7.69% | 0 | 0 (0) |
| 2016 | 117,097 | 117,097 | 10,982 | 9.38% | 0 | 0 (0) |
| 2017 | 120,429 | 120,429 | 10,765 | 8.94% | 0 | 0 (0) |
| 2018 | 117,895 | 117,895 | 10,978 | 9.31% | 0 | **1,448 (635)** |
| 2019 | 116,244 | 116,244 | 10,254 | 8.82% | 0 | **1,136 (371)** |
| 2021 | 122,234 | 122,234 | 10,135 | 8.29% | 0 | 0 (0) |
| 2022 | 105,609 | 105,609 | 8,198 | 7.76% | 0 | **2,190 (641)** |
| 2023 | 113,273 | 17,094* | 1,308 | 7.65% | — | — |
| 2024 | 161,328 | 160,587 | 14,142 | 8.81% | — | — |
| 2025 | 154,424 | 153,848 | 13,162 | 8.56% | — | — |
| **Total** | **1,228,995** | **1,131,580** | **97,648** | **8.63%** | **0** | **4,774 (1,647)** |

*\*En 2023 `P105` falta en `84.9%` de las filas `CAP200AB` en crudo (hallazgo ya documentado en el diagnóstico previo).*

- **INTERPRETACIÓN:** **PARCIALMENTE INCORRECTO (2 hallazgos).**
  1. `COALESCE(P111_1, P110_1, P1215A_1)` **no necesita `P1215A_1`** (`0` filas dependieron de ella como rescate en 2015–2022) y su inclusión contamina el `MAX` de **`1,647` filas** (`2018/2019/2022`) con tenencia del módulo Cap. 1200. Debe eliminarse `P1215A_1` del `COALESCE`.
  2. La agregación por `MAX` a nivel UA cambia el régimen de tenencia real del cultivo en **`97,648` filas (`8.63%`)**: o bien se une por parcela exacta (`P105`/`P105_N`, con fallback UA solo en 2023), o se documenta explícitamente la variable como *"productor posee al menos una parcela propia"*.

---

### Verificación 5 — `P104_SUP_ha`

- **HECHO (Código):**
  - [R/01_unificar_y_auditar_fuentes.R](file:///c:/Users/pc/Downloads/data_science/Data_Science_/R/01_unificar_y_auditar_fuentes.R#L75-L80) ingesta `P104_SUP_ha`, y fusiona `P104_ENT = COALESCE(P104_ENT, P104_SUP_1, P1202_ENT)`, `P104_DEC = COALESCE(P104_DEC, P104_SUP_2, P1202_DEC)` y `P104_EQUIV_1/2 = COALESCE(P104_EQUIV_1/2, P1202_EQUIV_1/2)`.
  - [R/02_construir_variables_y_consolidar.R](file:///c:/Users/pc/Downloads/data_science/Data_Science_/R/02_construir_variables_y_consolidar.R#L93-L99) aplica `COALESCE(MIN(P104_SUP_ha >= 0), MAX((P104_ENT + P104_DEC/1000) * (P104_EQUIV_1 + P104_EQUIV_2/10000)))`.
- **HECHO (Evidencia empírica — [v2_05_p104_sup_ha.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/v2_05_p104_sup_ha.csv), [v2_11d_p104_vs_p1202_contaminacion.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/v2_11d_p104_vs_p1202_contaminacion.csv)):**
  - En los 10 años: `0` NA, `0` ceros. Las medianas del parquet coinciden al 4.º decimal con el diagnóstico: `2.0000 ha` (2015, 2017–2019), `2.0200` (2016), `2.0700` (2021), `2.1500` (2022), `4.3725` (2023), `3.7600` (2024), `3.6465` (2025). En 2018 usa correctamente `P1202_*` (`tiene_solo_p104 = 0`, `tiene_solo_p1202 = 117,895`).
  - **Bug oculto detectado en 2015:** en 2015 **no existe `P104_SUP_ha` oficial (`tiene_ofi_ha = 0`)**, pero **sí coexisten** `P104_SUP_1/2` (`100,462` filas) y `P1202_ENT/DEC` (`100,462` filas) en la misma UA. Al fusionarlos en `R/01` y aplicar `MAX(...)` en `R/02` L95, **`4,634` filas de 2015 (`4.61%`)** difieren en `> 0.01 ha` respecto a `P104` puro (`4,568` quedan sobreestimadas porque `P1202 > P104`, razón mediana **`1.167x`**). En 2016–2017, 2019 y 2021–2025 hay **`0` filas** afectadas porque `P104_SUP_ha` oficial prevalece en el `COALESCE`.
- **INTERPRETACIÓN:** **INCORRECTO EN 2015 (`4,634` filas afectadas); CORRECTO en 2016–2025.** La fusión `P104_*` + `P1202_*` en `R/01` debe condicionarse exclusivamente a `ANIO = 2018` (único año sin `P104`), nunca mezclarse con `P104` en 2015.

---

### Verificación 6 — `P217_SUP_ha` (2015, 2018 y serie completa)

- **HECHO (Código):**
  - [R/01_unificar_y_auditar_fuentes.R](file:///c:/Users/pc/Downloads/data_science/Data_Science_/R/01_unificar_y_auditar_fuentes.R#L88-L90) ingesta `P217_SUP_1`, `P217_SUP_2` y `P217_SUP_ha` (en los CSV crudos no existen `P217_UM` ni `P217_EQUIV_*`, confirmado en [v2_11e_cols_p217_p218_p104_csv.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/v2_11e_cols_p217_p218_p104_csv.csv)).
  - [R/02_construir_variables_y_consolidar.R](file:///c:/Users/pc/Downloads/data_science/Data_Science_/R/02_construir_variables_y_consolidar.R#L91) calcula `EQUIV_UA = MAX(P104_EQUIV_1 + P104_EQUIV_2/10000)` sobre las columnas ya fusionadas con `P1202_EQUIV_*`. Luego L217–220 reconstruyen `P217_SUP_ha` cuando falta la columna oficial (2015 y 2018) como `(P217_SUP_1 + P217_SUP_2/1000) * p.EQUIV_UA`, y L305 anula `< 0.0001 ha` (`< 1 m²`).
- **HECHO (Evidencia empírica — [v2_06_p217_sup_ha.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/v2_06_p217_sup_ha.csv), [v2_11e_p217_gt_p104_detalle.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/v2_11e_p217_gt_p104_detalle.csv), [v2_11e_p217_gt_10x_p104_ejemplos.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/v2_11e_p217_gt_10x_p104_ejemplos.csv), [v2_11j_p217_bug_p1202_equiv_2015.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/v2_11j_p217_bug_p1202_equiv_2015.csv), [v2_11j_p217_gt_10x_2018_ejemplos.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/v2_11j_p217_gt_10x_2018_ejemplos.csv)):**
  - **Sí se reconstruye en 2015 y 2018** (no queda NA): medianas `0.100 ha` (2015) y `0.068 ha` (2018). Solo quedan NA `50` micro-superficies `< 0.0001 ha` anuladas por L305 (`41` en 2018, `7` en 2019, `2` en 2021).
  - **Bug grave en 2015 por contaminación `P1202_EQUIV`:** cuando una UA declaró `P104` y `P217` en **m²** (`P104_UM = 2`, `EQUIV = 0.0001`), pero `P1202` en **hectáreas** (`P1202_UM = 1`, `EQUIV = 1.0`), el `MAX` de `R/02` L91 eligió `1.0` y multiplicó los m² por `1.0`. Resultado: **`113` filas (`35` UAs) de 2015** distorsionadas (mediana **`4x`**, máximo **`10,000x`**; **`48` filas con distorsión `≥ 100x`**; ej. `2015_10_01_01_10109_00152_0014`: finca de `0.43 ha` con `P217_SUP_ha = 4,000 ha`; `2015_01_03_06_05372_00051_0006`: finca de `2.025 ha` con `P217_SUP_ha = 5,000 ha`).
  - **Anomalía cruda INEI en 2018:** **`8` filas (`3` UAs)** tienen `P217_SUP_ha > 10 × P104_SUP_ha` (hasta `10,000x` y `2,200 ha`; ej. `2018_11_05_07_12703_00138_14`: `P104 = 0.10 ha`, `P1202_UM = 1`, `P217 = 1,000 ha`, evidenciando captura de `P217_SUP_1` en m² cuando `P1202_UM` era ha).
- **INTERPRETACIÓN:** **RECONSTRUIDA PERO CON BUG GRAVE EN 2015 (`113` filas, error hasta `10,000x`) Y OUTLIERS CRUDOS EN 2018 (`8` filas).** Separar `P1202_EQUIV` de `P104_EQUIV` en `R/01` (usando `P1202` solo en 2018) elimina el 100% del error de 2015; en 2018 conviene auditar/depurar filas con `P217_SUP_ha > 10 × P104_SUP_ha` y ratio cercano a `10,000x`.

---

### Verificación 7 — `P236`, `P238`, `P240` (nivel cultivo vs UA)

- **HECHO (Código):**
  - [R/02_construir_variables_y_consolidar.R](file:///c:/Users/pc/Downloads/data_science/Data_Science_/R/02_construir_variables_y_consolidar.R#L140-L158) construye `tmp_cap200e` agrupando por `(ANIO, CCDD, CCPP, CCDI, NSEGM, ID_PROD, UA, TRIM(P234_COD))`, y L277–285 la cruzan por **`TRIM(c.P204_COD) = e.P234_COD`** (con `COALESCE` contra la fila `c` en L236–238). **Se unen a nivel cultivo, NO se agregan por UA.**
- **HECHO (Evidencia empírica — [v2_07_p236_p238_p240.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/v2_07_p236_p238_p240.csv), [v2_11i_p236_conflictos_cap200e.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/v2_11i_p236_conflictos_cap200e.csv)):**
  - En todos los años, `P236`, `P238` y `P240` varían entre cultivos dentro de una misma UA en el parquet (`7,400–12,849` UAs multicultivo/año para `P236`, `5,831–11,901` para `P238`, `6,362–13,662` para `P240`).
  - NAs en el parquet (`CODIGO = 1`): **`0`** en 2015–2019 y 2022–2025; solo **`1` fila** en 2021 (`0.0008%`). Conflictos intra-`(UA, P234_COD)` en `CAP200E`: marginales (`≤ 4` pares en 2015, `0–1` en 2016–2025).
- **INTERPRETACIÓN:** **CORRECTO.** La unión exacta por código de cultivo está bien implementada y preserva la heterogeneidad intra-finca.

---

### Verificación 8 — Filtro `CAP200A` vs `CAP200AB`

- **HECHO (Código):**
  - [R/01_unificar_y_auditar_fuentes.R](file:///c:/Users/pc/Downloads/data_science/Data_Science_/R/01_unificar_y_auditar_fuentes.R#L59-L113) **no ingesta `MODULO_ORIGEN`** (ni `P218A`/`P218B`).
  - [R/02_construir_variables_y_consolidar.R](file:///c:/Users/pc/Downloads/data_science/Data_Science_/R/02_construir_variables_y_consolidar.R#L286-L291) **no separa explícitamente `CAP200A` de `CAP200AB`**: depende implícitamente del filtro `c.P219_EQUIV_KG IS NOT NULL AND c.P219_EQUIV_KG > 0.0 AND c.P219_EQUIV_KG < 9999999.0 AND (c.P220_1_VAL IS NOT NULL OR c.P220_1_CANT_1 IS NOT NULL)`.
- **HECHO (Evidencia empírica — [v2_11j_cap200a_vs_cap200ab_2025.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/v2_11j_cap200a_vs_cap200ab_2025.csv), [v2_11f_p218a_p218b_vs_filtro_r02.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/v2_11f_p218a_p218b_vs_filtro_r02.csv)):**
  - En 2025 (único año con `MODULO_ORIGEN` explícito): de las `118,589` filas de `CAP200A` (`RESFIN=1, P204_TIPO IN 1..3`), **`0`** tienen `P219_EQUIV_KG` y **`0`** tienen `P220_1_VAL`/`P220_1_CANT_1` (`0%` pasan el filtro); mientras el `100.00%` (`158,721 / 158,721`) de `CAP200AB` pasa el filtro.
  - En 2018–2024 se excluyen exactamente las `310,707` filas hijas de `CAP200A` (`429,296` en total incluyendo 2025), confirmando **`0` falsos positivos y `0` falsos negativos** en la serie 2015–2025.
  - *Nota técnica:* En `CAP200AB`, `P218A/P218B` también aparecen pobladas en cultivos de pastos/corte (`11,691–33,304` filas/año en `CODIGO = 1`, [v2_11f_p218_en_pasa_r02_cod1.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/v2_11f_p218_en_pasa_r02_cod1.csv)), por lo que `P218A IS NOT NULL` no distingue por sí sola `CAP200A` de `CAP200AB`.
- **INTERPRETACIÓN:** **FUNCIONA EMPÍRICAMENTE HOY (`0` filas erróneas), PERO ES FRÁGIL.** Depender exclusivamente de `P219_EQUIV_KG IS NOT NULL` es un filtro accidental; conviene ingestar `MODULO_ORIGEN` (2025+) y exigir además presencia estructural de `CAP200AB` (`P208 IS NOT NULL AND P212 IS NOT NULL`).

---

### Verificación 9 — `FACTOR_PRODUCTOR` en 2021 (y toda la serie 2015–2025)

- **HECHO (Código):**
  - [R/02_construir_variables_y_consolidar.R](file:///c:/Users/pc/Downloads/data_science/Data_Science_/R/02_construir_variables_y_consolidar.R#L86) calcula `MIN(num(FACTOR_PRODUCTOR)) AS FACTOR_PRODUCTOR` en `tmp_perfil_ua` agregando **todos los capítulos/módulos de la tabla unificada** (`ena_2015_2025`), y L209 asigna **`p.FACTOR_PRODUCTOR`** (el mínimo global) en lugar de `num(c.FACTOR_PRODUCTOR)` de la fila `CAP200AB`.
- **HECHO (Evidencia empírica — [v2_09_factor_2021_conflicto.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/v2_09_factor_2021_conflicto.csv), [v2_11g_factor_todos_anios.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/v2_11g_factor_todos_anios.csv), [v2_11g_factor_2021_origen_menor.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/v2_11g_factor_2021_origen_menor.csv)):**
  - En **2015–2019 y 2022–2025**: **`0` UAs / `0` filas** presentan diferencia entre el `FACTOR_PRODUCTOR` del parquet y el de `CAP200AB`.
  - En **2021** (único año con conflicto):
    - Conflictos internos dentro de `CAP200AB`: **`0` UAs** (cada UA tiene un único factor agrícola coherente en todas sus filas de cultivos).
    - UAs afectadas en el parquet: **`2,931` de `25,591` UAs (`11.45%`)**, equivalentes a **`15,245` de `122,234` filas-cultivo (`12.47%` de 2021)**.
    - Origen del factor menor tomado por `MIN()`: `9,484` filas de otros capítulos no agrícolas/hogar (`0` con `P103`, `P110_1`, `P204`, `P236`, `P301A_3`, `P701`, `P801`, `P1001A_TOTAL` o `P1103`).
    - Magnitud de la distorsión (`FACTOR_CAP200AB / FACTOR_PARQUET`): mediana **`1.0373x`**, p95 **`1.1502x`**, máximo **`1.9566x`**.
    - Impacto agregado: la suma de productores expandidos en 2021 cae artificialmente de **`2,138,703`** (`CAP200AB`) a **`2,125,618`** (`parquet`, **`-13,085` productores**).
- **INTERPRETACIÓN:** **BUG CONFIRMADO (ALTA GRAVEDAD).** Afecta métricas ponderadas, calibración y modelos entrenados con pesos muestrales en 2021 (`12.47%` del año). La corrección es trivial: usar `num(c.FACTOR_PRODUCTOR)` directamente de la fila `CAP200AB` en `R/02` L209.

---

### Verificación 10 — `PRODUCCION_KG`, centinelas y anulación de `CORTES`/alfalfa

- **HECHO (Código):**
  - [R/02_construir_variables_y_consolidar.R](file:///c:/Users/pc/Downloads/data_science/Data_Science_/R/02_construir_variables_y_consolidar.R#L222-L224) limpia componentes antes de multiplicar en L307–311 (`(COALESCE(cant1, 0) + COALESCE(cant2, 0)/1000) * equiv`):
    - L222: `P219_EQUIV_KG <= 0 OR P219_EQUIV_KG > 1000 -> NULL` (anula toda `PRODUCCION_KG`).
    - L223: `P219_CANT_1 < 0 OR P219_CANT_1 >= 9999999 -> NULL`.
    - L224: `P219_CANT_2 < 0 OR P219_CANT_2 >= 999 -> NULL` (se convierte en `0.0` vía `COALESCE` en L310, recortando el decimal `.999`).
- **HECHO (Evidencia empírica, `CODIGO = 1` — [v2_10_produccion_kg_anulaciones.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/v2_10_produccion_kg_anulaciones.csv), [v2_10_equiv_gt1000_detalle_cod1.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/v2_10_equiv_gt1000_detalle_cod1.csv), [v2_11h_cant1_cant2_anulados_cod1.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/v2_11h_cant1_cant2_anulados_cod1.csv)):**

| Año | Filas `COD=1` | Anuladas por `EQUIV > 1000` | En UM `CORTE*` | Cultivo `ALFALFA` | Forrajes/Pastos | Con rendimiento plausible (`0.5–200 t/ha`) | Anuladas por `CANT_1 ≥ 9.99M` | Recortadas por `CANT_2 ≥ 999` | Total NA `PRODUCCION_KG` en Parquet |
| :---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 2015 | 100,462 | 1,450 | 1,247 | 1,236 | 1,410 | 1,449 | 1 | 8 | 1,451 |
| 2016 | 117,097 | 1,308 | 1,199 | 1,176 | 1,268 | 1,308 | 0 | 0 | 1,308 |
| 2017 | 120,429 | 945 | 678 | 790 | 888 | 945 | 1 | 0 | 946 |
| 2018 | 117,895 | 414 | 215 | 192 | 387 | 414 | 0 | 0 | 414 |
| 2019 | 116,244 | 644 | 446 | 400 | 609 | 644 | 0 | 0 | 644 |
| 2021 | 122,234 | 760 | 0* | 490 | 709 | 760 | 2 | 0 | 762 |
| 2022 | 105,609 | 583 | 257 | 266 | 511 | 583 | 3 | 0 | 586 |
| 2023 | 113,273 | 994 | 513 | 369 | 924 | 994 | 1 | 0 | 995 |
| 2024 | 161,328 | 477 | 0* | 15 | 354 | 477 | 0 | 0 | 477 |
| 2025 | 154,424 | 576 | 47 | 149 | 439 | 576 | 2 | 0 | 578 |
| **Total** | **1,228,995** | **8,551** | **4,602** | **5,283** | **7,499** | **8,550 (99.99%)** | **10** | **8** | **8,561** |

*\*En 2021 y 2024 `P219_UM` usa denominaciones como `CARGAS`, `CAMION`, `CAMIONES`, `CARRETA`, `ARCOS`.*

  - Top pares (`P219_UM`, `P204_NOM`) anulados por `EQUIV > 1000`: `CORTES / ALFALFA` (`3,631` filas, rend. mediano `36.4 t/ha`), `CORTE / ALFALFA` (`642`, `40.0 t/ha`), `CARGAS / ALFALFA` (`595`, `32.0 t/ha`), `CAMION / AVENA FORRAJERA` (`479`, `10.7 t/ha`), `CAMIONES / AVENA FORRAJERA` (`291`, `13.3 t/ha`), `CARRETA / MAIZ CHALA` (`248`, `30.0 t/ha`).
  - Los **`10` registros `CODIGO = 1`** anulados por `P219_CANT_1 >= 9,999,999` son **100% cosechas reales** de `PASTO BRAQUIARIA`/`PASTO BRIZANTA` en `KILOS` sobre `160–970 ha` (`10.47M–29.10M kg`, rendimiento `30–55 t/ha`; ningún centinela `9999999`).
  - Los **`8` registros** de 2015 con `P219_CANT_2 = 999` son decimales `.999` legítimos (`10,979.999 kg` plátano, `3.999 kg` berenjena, etc.).
- **INTERPRETACIÓN:** **BUG CONFIRMADO (ALTA GRAVEDAD).** El umbral arbitrario `P219_EQUIV_KG > 1000` anula sistemáticamente **`8,551` cosechas agronómicamente válidas** (sesgando los NAs de `PRODUCCION_KG` hacia productores ganaderos/forrajeros). Asimismo, `P219_CANT_1 >= 9,999,999` y `P219_CANT_2 >= 999` no corresponden a códigos centinela INEI en estos datos; cualquier depuración debe basarse en **rendimiento agronómico implícito (`PRODUCCION_KG / P217_SUP_ha`)** y no en topes fijos a la equivalencia unitaria.

---

### Verificación 11 — `P101` y huecos estructurales (2018 y 2021)

- **HECHO (Código):**
  - [R/02_construir_variables_y_consolidar.R](file:///c:/Users/pc/Downloads/data_science/Data_Science_/R/02_construir_variables_y_consolidar.R#L119) acota `P101 BETWEEN 0 AND 89` y L260 anula `P101 > P1104_A`; L125–126 (`P901`, `P905`) y L132 (`P1106`) no realizan ninguna imputación.
  - Aguas abajo, [R/03_particion_temporal_e_imputacion.R](file:///c:/Users/pc/Downloads/data_science/Data_Science_/R/03_particion_temporal_e_imputacion.R#L125-L129) preserva NAs nativos para LightGBM, mientras que en la rama GLM (L324–326 y L353–366) recodifica categóricas NA a `"Desconocido"` e imputa `P101` a la mediana de Train más indicador `P101_isNA`.
- **HECHO (Evidencia empírica en el parquet, `CODIGO = 1` — [v2_11_p101_y_huecos.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/v2_11_p101_y_huecos.csv)):**
  - `P101`: **`100.00%` NA** en 2018 (`117,895` filas) y 2021 (`122,234` filas). En los demás 8 años: `0.07%–0.14%` NA (`1,020` filas anuladas por `P101 > P1104_A`, más `1` fila en 2024 con `P101 >= 90`).
  - `P901`, `P905`, `P1106`: **`100.00%` NA** en 2021 (`122,234` filas cada una) y **`0.00%` NA** en los otros 9 años.
- **INTERPRETACIÓN:** **CORRECTO en `R/02`** (todos los huecos estructurales se preservan fielmente como `NA`, sin imputación artificial). *Observación aguas abajo:* en el GLM de `R/03`, la categoría `"Desconocido"` de `P901`/`P905`/`P1106` será colineal con el año `2021`.

---

### Verificación 12 — `P212`, `P213` y `P214`

- **HECHO (Código):**
  - `P212` y `P213` están **explícitamente prohibidas** en [R/00_config_y_utils.R](file:///c:/Users/pc/Downloads/data_science/Data_Science_/R/00_config_y_utils.R#L34) y L106 (`VARS_PROHIBIDAS_X`), y excluidas con aserción `stopifnot(!("P212" %in% cols_tabla), !("P213" %in% cols_tabla))` en [R/02_construir_variables_y_consolidar.R](file:///c:/Users/pc/Downloads/data_science/Data_Science_/R/02_construir_variables_y_consolidar.R#L368-L369).
  - **Sin embargo, ambas YA están ingestadas en `data/processed/ENA_2015_2025.duckdb`** por [R/01_unificar_y_auditar_fuentes.R](file:///c:/Users/pc/Downloads/data_science/Data_Science_/R/01_unificar_y_auditar_fuentes.R#L85-L86).
  - `P214` **sí existe** en el parquet (`R/02` L230–234: `0` si `P204_TIPO IN (2,3)`, `1` certificada, `2` no certificada).
- **HECHO (Evidencia empírica en `ENA_2015_2025.duckdb` y parquet, `CODIGO = 1` — [v2_12_p212_p213_p214.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/v2_12_p212_p213_p214.csv), [v2_11i_p212_x_p213_duckdb.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/v2_11i_p212_x_p213_duckdb.csv)):**
  - `P212` en DuckDB (`1,228,995` filas `CODIGO = 1`): **`0` NAs ni códigos inválidos en los 10 años** (`637,473` secano `P212 = 1`; `591,522` riego `P212 IN 2..7`).
  - `P213` en DuckDB: **`0` NAs en los `591,522` cultivos bajo riego** (`P212 IN 2..7`, códigos válidos `1..8`); **`637,473` NAs exactos (100.00%)** cuando `P212 = 1` (secano, salto literal *"Pase a 214"*).
  - `P214` en parquet: **`0` NAs en los 10 años** (`598,359` permanentes `= 0`, `56,547` certificada `= 1`, `574,089` no certificada `= 2`).
- **INTERPRETACIÓN:** **INCORRECTO para `P212` y `P213` (ausentes del parquet pese a estar aprobadas en Ex-Ante); CORRECTO para `P214`.** Para recuperar `P212` y `P213` **no se requiere tocar `R/01` ni re-leer CSVs crudos**: basta con (1) retirarlas de `VARS_PROHIBIDAS_X` y añadirlas a `VARS_CATEGORICAS`/`VARS_PREDICTORAS` en `R/00`, y (2) proyectarlas en `R/02` (`P212` códigos `1..7`; `P213` recodificando `0 = Secano/No aplica` cuando `P212 = 1` y `1..8` cuando `P212 IN 2..7`).

---

### Verificación 13 — Resumen `% NA` por Variable × Año (`28` variables, `CODIGO = 1`)

- **HECHO (Evidencia directa de `dataset_modelo_2015_2025.parquet`, `n = 1,228,995` — [v2_13_resumen_na_28vars_ancho.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/v2_13_resumen_na_28vars_ancho.csv), [v2_13_resumen_na_28vars_largo.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/v2_13_resumen_na_28vars_largo.csv)):**
  - Regla de bandera: **`ALERTA`** = `% NA > 5%` en un año en que el cuestionario ENA sí preguntó la variable; `[HUECO]` = `100% NA` legítimo por ausencia en cuestionario.

| Bloque | Variable | 2015 | 2016 | 2017 | 2018 | 2019 | 2021 | 2022 | 2023 | 2024 | 2025 |
| :--- | :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| Ex-Ante | `P104_SUP_ha` | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% |
| Ex-Ante | `NUM_PARCELAS` | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% |
| Ex-Ante | `P111_1` | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% |
| Ex-Ante | `P204_TIPO` | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% |
| Ex-Ante | `P208` | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% |
| Ex-Ante | **`P212`** | **100% ALERTA** | **100% ALERTA** | **100% ALERTA** | **100% ALERTA** | **100% ALERTA** | **100% ALERTA** | **100% ALERTA** | **100% ALERTA** | **100% ALERTA** | **100% ALERTA** |
| Ex-Ante | **`P213`** | **100% ALERTA** | **100% ALERTA** | **100% ALERTA** | **100% ALERTA** | **100% ALERTA** | **100% ALERTA** | **100% ALERTA** | **100% ALERTA** | **100% ALERTA** | **100% ALERTA** |
| Ex-Ante | `P214` | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% |
| Ex-Ante | `P236` | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00%* | 0.00% | 0.00% | 0.00% | 0.00% |
| Ex-Ante | `P238` | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00%* | 0.00% | 0.00% | 0.00% | 0.00% |
| Ex-Ante | `P240` | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00%* | 0.00% | 0.00% | 0.00% | 0.00% |
| Ex-Ante | `P301A_3` | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% |
| Ex-Ante | `P701` | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% |
| Ex-Ante | `P704` | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% |
| Ex-Ante | `P801` | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% |
| Ex-Ante | `P901` | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 100% [HUECO] | 0.00% | 0.00% | 0.00% | 0.00% |
| Ex-Ante | `P905` | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 100% [HUECO] | 0.00% | 0.00% | 0.00% | 0.00% |
| Ex-Ante | `P1103` | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% |
| Ex-Ante | `P1104_A` | 0.03% | 0.03% | 0.04% | 0.03% | 0.02% | 0.04% | 0.04% | 0.01% | 0.02% | 0.01% |
| Ex-Ante | `P1105` | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% |
| Ex-Ante | `P1106` | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 100% [HUECO] | 0.00% | 0.00% | 0.00% | 0.00% |
| Ex-Ante | `P101` | 0.08% | 0.14% | 0.12% | 100% [HUECO] | 0.07% | 100% [HUECO] | 0.12% | 0.11% | 0.11% | 0.09% |
| Ex-Ante | `REGION` | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% |
| Ex-Ante | `CCDD` | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% |
| Completo | `P217_SUP_ha` | 0.00% | 0.00% | 0.00% | 0.04% | 0.01% | 0.00%* | 0.00% | 0.00% | 0.00% | 0.00% |
| Completo | `PRODUCCION_KG` | 1.44% | 1.12% | 0.79% | 0.35% | 0.55% | 0.62% | 0.56% | 0.88% | 0.30% | 0.37% |
| Completo | `P1001A_TOTAL` | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% |
| Completo | `P707_1` | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% |

*\*Valores > 0 menores a 0.005%: en 2021 `P236/P238/P240` tienen `1` NA (`0.0008%`) y `P217_SUP_ha` tiene `2` NA (`0.0016%`).*

- **HECHO (Verificaciones colaterales de esquema — [v2_11i_estrato_y_codigo_parquet.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/v2_11i_estrato_y_codigo_parquet.csv), [v2_11i_p1105_por_anio_parquet.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/v2_11i_p1105_por_anio_parquet.csv)):**
  - `CODIGO`: el parquet retiene `38,697` filas con `CODIGO = 2` (`3.05%` del total), porque `R/02` L286–291 no filtra `CODIGO = 1` (`R/00` L55 además incluye `CODIGO` como predictora).
  - `ESTRATO`: `1,267,692 / 1,267,692` (`100%`) son `NULL` en el parquet porque `R/01` no ingesta `ESTRATO` y `R/02` L65–69 emite `CAST(NULL AS VARCHAR)`.
  - `P1105`: las 10 categorías `1..10` aparecen pobladas en los 10 años sin huecos; no se realizó reagrupación de categorías entre periodos.

---

## 3. Tabla Final Consolidada — Las 28 Variables del Estudio (24 Ex-Ante + 4 Completo)

| # | Variable | Bloque | Cómo la construye `R/02` hoy (líneas exactas) | ¿Correcto? | Filas / años afectados (`CODIGO = 1`) | Corrección necesaria (**INTERPRETACIÓN**) |
| :---: | :--- | :--- | :--- | :---: | :--- | :--- |
| 1 | `P104_SUP_ha` | Ex-Ante | `R/01` L75–80 fusiona `P104_*` y `P1202_*`; `R/02` L93–99 `COALESCE(MIN(P104_SUP_ha >= 0), MAX((ent+dec/1000)*(eq1+eq2/10000)))` | **NO (2015)** | **`4,634` filas en 2015** (`4.61%`, `4,568` infladas por `P1202 > P104`, med. `1.167x`); `0` en 2016–2025 | En `R/01`, usar `P1202_*` **exclusivamente cuando `ANIO = 2018`** (mantener `P104` puro en 2015). |
| 2 | `NUM_PARCELAS` | Ex-Ante | `R/02` L101–110 `MIN`: `ANIO>=2023 -> P102`, `2018 -> P1201`, `ELSE -> P103` (`1..500`) | **SÍ** | `0` filas en 2015–2025 | Ninguna. |
| 3 | `P111_1` | Ex-Ante | `R/01` L81 `COALESCE(P111_1, P110_1, P1215A_1)`; `R/02` L112–118 `MAX(0/1)` a nivel UA | **PARCIAL** | **`97,648` filas (`8.63%`)** difieren vs parcela exacta (`2015–2025`); **`1,647` filas** alteradas por `P1215A_1` (`2018/19/22`) | (1) Quitar `P1215A_1` de `R/01` L81; (2) unir por parcela (`P105`/`P105_N`, fallback UA en 2023) o renombrar explícitamente como tenencia a nivel UA. |
| 4 | `P204_TIPO` | Ex-Ante | `R/02` L227 `CAST(ROUND(num(c.P204_TIPO)) AS INTEGER)`, filtro `IN (1,2,3)` L287 | **SÍ** | `0` filas (separación de `CAP200A` funciona hoy, pero es implícita) | Hacer explícito el filtro `CAP200AB` (ingestar `MODULO_ORIGEN` y validar `P208`/`P212` no nulos). |
| 5 | `P208` | Ex-Ante | `R/02` L228 `BETWEEN 1 AND 4` desde fila `CAP200AB` | **SÍ** | `0` filas en 2015–2025 | Ninguna en código (verificar que etiquetas/manuscrito indiquen *conducción espacial*, no riego). |
| 6 | **`P212`** | Ex-Ante | **EXCLUIDA** (`R/00` L34, L106; `R/02` L368 `stopifnot`), pese a estar en DuckDB (`R/01` L85) | **NO (CRÍTICO)** | **`1,228,995` filas (`100%`, todos los años 2015–2025)** | Quitar de `VARS_PROHIBIDAS_X` en `R/00` y proyectar `P212` (`1..7`, `0% NA`) en `R/02`. |
| 7 | **`P213`** | Ex-Ante | **EXCLUIDA** (`R/00` L34, L106; `R/02` L369 `stopifnot`), pese a estar en DuckDB (`R/01` L86) | **NO (CRÍTICO)** | **`1,228,995` filas (`100%`, todos los años 2015–2025)** | Quitar de `VARS_PROHIBIDAS_X` en `R/00` y proyectar en `R/02` recodificando `0 = Secano (P212=1)` y `1..8` bajo riego (`0% NA`). |
| 8 | `P214` | Ex-Ante | `R/02` L230–234: `0` si `P204_TIPO IN (2,3)`, `1/2` si `TIPO = 1` | **SÍ** | `0` filas en 2015–2025 | Ninguna. |
| 9 | `P236` | Ex-Ante | `R/02` L140–158, L236, L277–285: unión `CAP200E` por `TRIM(c.P204_COD) = e.P234_COD` | **SÍ** | `1` fila NA en 2021 (`0.0008%`) | Ninguna. |
| 10 | `P238` | Ex-Ante | `R/02` L140–158, L237, L277–285: unión `CAP200E` por `TRIM(c.P204_COD) = e.P234_COD` | **SÍ** | `1` fila NA en 2021 (`0.0008%`) | Ninguna. |
| 11 | `P240` | Ex-Ante | `R/02` L140–158, L238, L277–285: unión `CAP200E` por `TRIM(c.P204_COD) = e.P234_COD` | **SÍ** | `1` fila NA en 2021 (`0.0008%`) | Ninguna. |
| 12 | `P301A_3` | Ex-Ante | `R/02` L120, L239: `MIN` (`1/2`) en `tmp_perfil_ua` | **SÍ** | `0` filas en 2015–2025 | Ninguna. |
| 13 | `P701` | Ex-Ante | `R/02` L121, L240: `MIN` (`1/2`) en `tmp_perfil_ua` | **SÍ** | `0` filas en 2015–2025 | Ninguna. |
| 14 | `P704` | Ex-Ante | `R/02` L122, L241: `MIN` (`1/2`) en `tmp_perfil_ua` | **SÍ** | `0` filas en 2015–2025 | Ninguna. |
| 15 | `P801` | Ex-Ante | `R/02` L124, L243: `MIN` (`1/2`) en `tmp_perfil_ua` | **SÍ** | `0` filas en 2015–2025 | Ninguna. |
| 16 | `P901` | Ex-Ante | `R/02` L125, L244: `MIN` (`1/2`) en `tmp_perfil_ua` (sin imputar) | **SÍ** | `0` filas erróneas (hueco estructural 2021 preservado como `NA`) | Ninguna en `R/02` (vigilar colinealidad de `"Desconocido"` con 2021 en GLM de `R/03`). |
| 17 | `P905` | Ex-Ante | `R/02` L126, L245: `MIN` (`1/2`) en `tmp_perfil_ua` (sin imputar) | **SÍ** | `0` filas erróneas (hueco estructural 2021 preservado como `NA`) | Ninguna en `R/02` (igual observación para GLM). |
| 18 | `P1103` | Ex-Ante | `R/02` L129, L252: `MIN` (`1/2`) filtrado por `P1102 = 1` | **SÍ** | `0` filas en 2015–2025 | Al filtrar `CODIGO = 1`, eliminar la rama `CODIGO = 2 -> 0` de L252. |
| 19 | `P1104_A` | Ex-Ante | `R/02` L130, L254: `MIN` (`BETWEEN 15 AND 97`) filtrado por `P1102 = 1` | **SÍ (menor)** | `334` filas (`99` UAs) con edad 98–100 anuladas (`0.027%`) | Opcional: permitir `98` y `100` (o mantener `15..98` excluyendo solo posible centinela `99`). |
| 20 | `P1105` | Ex-Ante | `R/02` L131, L255: `MIN` (`BETWEEN 1 AND 10`) filtrado por `P1102 = 1` | **SÍ** | `0` filas en 2015–2025 | Eliminar rama `CODIGO = 2 -> 0`; evaluar si el cambio de etiquetas de `P1105` entre años requiere recodificación semántica (revisado en diagnóstico previo). |
| 21 | `P1106` | Ex-Ante | `R/02` L132, L256: `MIN` (`BETWEEN 1 AND 7`) filtrado por `P1102 = 1` | **SÍ** | `0` filas erróneas (hueco estructural 2021 preservado como `NA`) | Eliminar rama `CODIGO = 2 -> 0`; vigilar GLM con 2021. |
| 22 | `P101` | Ex-Ante | `R/02` L119, L258–262: `MIN` (`0..89`), anula si `P101 > P1104_A` | **SÍ** | `0` filas erróneas (huecos 2018 y 2021 preservados como `NA`; `1,021` inconsistentes anuladas) | Ninguna en `R/02`. |
| 23 | `REGION` | Ex-Ante | `R/02` L89, L263: `MIN(REGION)` en `tmp_perfil_ua` | **SÍ** | `0` filas en 2015–2025 | Ninguna. |
| 24 | `CCDD` | Ex-Ante | `R/02` L264: `CAST(ROUND(num(c.CCDD)) AS INTEGER)` desde `CAP200AB` | **SÍ (en PN)** | `0` filas en `CODIGO = 1` (el problema de `CCDD = NA` 2024–2025 solo afectaba a `CODIGO = 2`, que sale del universo) | Ninguna tras filtrar `CODIGO = 1`. |
| 25 | **`P217_SUP_ha`** | Completo (+4) | `R/02` L91, L217–220, L305: `COALESCE(P217_SUP_ha > 0, (sup1+sup2/1000) * p.EQUIV_UA)`, anula `< 0.0001` | **NO (2015/18)** | **`113` filas (`35` UAs) en 2015** distorsionadas hasta `10,000x` (`48` `≥100x`) por `P1202_EQUIV`; **`8` filas en 2018** con error crudo de unidad | En `R/01`, aislar `P1202_EQUIV` solo a `ANIO = 2018` para que `EQUIV_UA` de 2015 use únicamente `P104_EQUIV`; auditar/anular los `8` casos `>10x` de 2018. |
| 26 | **`PRODUCCION_KG`** | Completo (+4) | `R/02` L222–224, L307–311: `(cant1 + cant2/1000) * equiv`, anulando `EQUIV > 1000`, `CANT_1 >= 9.99M`, `CANT_2 >= 999` | **NO (ALTO)** | **`8,551` filas** anuladas por `EQUIV > 1000` (`2015–2025`, `99.99%` plausibles); **`10` filas** por `CANT_1 >= 9.99M`; **`8` decimales** `.999` recortados en 2015 | Eliminar el tope arbitrario `P219_EQUIV_KG > 1000` y los falsos centinelas `CANT_1 >= 9.99M` / `CANT_2 >= 999`; reemplazar por validación de rendimiento agronómico (`kg/ha`). |
| 27 | `P1001A_TOTAL` | Completo (+4) | `R/02` L127, L246–250: `MIN(>=0 & <999999999)` deflactado a soles 2021 vía tabla `tmp_ipc` (verificado L346–354) | **SÍ** | `0` filas en 2015–2025 (`0.00%` NA) | Ninguna en `R/02` (mantener excluida del modelo Ex-Ante). |
| 28 | `P707_1` | Completo (+4) | `R/02` L123, L242: `MIN` (`1/2`) en `tmp_perfil_ua` | **SÍ** | `0` filas en 2015–2025 (`0.00%` NA) | Ninguna en `R/02` (mantener excluida del modelo Ex-Ante). |

**Columnas clave de población y diseño muestral (fuera de las 28 predictoras):**
- **`CODIGO` (`R/02` L88, L265, L286–291):** **NO cumple decisión aprobada** — faltó filtrar `CODIGO = 1` (`38,697` filas de `CODIGO = 2` siguen en el parquet) y retirar `CODIGO` de `VARS_PREDICTORAS` en `R/00` L55.
- **`FACTOR_PRODUCTOR` (`R/02` L86, L209):** **INCORRECTO en 2021** — **`15,245` filas (`2,931` UAs; `12.47%` de 2021)** reciben un factor menor de otros capítulos; debe tomarse `num(c.FACTOR_PRODUCTOR)` de la fila `CAP200AB`.
- **`ESTRATO` (`R/01` ausente; `R/02` L65–69, L207):** `100% NULL` (`1,267,692` filas) en el parquet (no afecta las 28 predictoras pero invalida cualquier uso como metadato de estratificación muestral).

---

## 4. Lo NO Verificado (y Motivo)

1. **Scripts aguas abajo `R/04` a `R/08` (modelado, métricas ponderadas, calibración y reportes):** fuera del alcance explícito de esta verificación (enfocada en `R/01` y `R/02`; de `R/03` solo se revisó el manejo de huecos de la Verificación 11).
2. **Nombre exacto del capítulo origen de las `9,484` filas con `FACTOR` menor en 2021:** **NO VERIFICADO** a nivel de nombre de tabla porque `MODULO_ORIGEN` no existe en `ENA_2014_2024.csv`; sí se verificó que tienen `0` registros en todos los capítulos del modelo (`Cap. 100/200/200E/300/700/800/1000/1100`).
3. **Semántica de categorías de `P1105` en `R/02`:** no se re-auditaron PDFs históricos 2015–2024 (ya documentados en [INFORME_REVISION_VARIABLES.md](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/INFORME_REVISION_VARIABLES.md)); aquí se verificó únicamente la distribución de códigos `1..10` presentes en el parquet.
4. **Causa de captura en campo de los `8` casos de `P217_SUP_ha > 10 × P104_SUP_ha` en 2018:** no existe columna `P217_UM` ni `P217_SUP_ha` oficial en el CSV crudo de 2018 para probar con certeza absoluta la unidad digitada; la razón exacta `10,000x` (`1,000 ha` sobre `0.10 ha`) constituye una **INTERPRETACIÓN** basada en evidencia numérica.

---

## 5. Scripts Creados y Cómo Reproducirlos

Todos los scripts operan en modo **estrictamente solo lectura** (`READ_ONLY` en DuckDB, `memory_limit='3GB'`) y escriben únicamente en `diagnosticos/salidas/v2_*.csv`.

| Script | Propósito | Salidas generadas (`diagnosticos/salidas/`) |
| :--- | :--- | :--- |
| [10_verificacion_pipeline_v2.R](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/10_verificacion_pipeline_v2.R) | Ejecuta las 13 verificaciones obligatorias sobre el parquet, DuckDB (`READ_ONLY`) y cachés crudos | `v2_00_esquema_parquet.csv`, `v2_01_num_parcelas.csv`, `v2_02_uniones_2021_ua.csv`, `v2_02_filas_ua4_2021.csv`, `v2_03_cap1100_titular.csv`, `v2_04_p111_1_tenencia.csv`, `v2_05_p104_sup_ha.csv`, `v2_06_p217_sup_ha.csv`, `v2_07_p236_p238_p240.csv`, `v2_08_filtro_cap200a_vs_cap200ab.csv`, `v2_09_factor_2021_conflicto.csv`, `v2_10_produccion_kg_anulaciones.csv`, `v2_10_equiv_gt1000_detalle_cod1.csv`, `v2_10_cant1_ge_9999999.csv`, `v2_11_p101_y_huecos.csv`, `v2_12_p212_p213_p214.csv`, `v2_13_resumen_na_28vars_ancho.csv`, `v2_13_resumen_na_28vars_largo.csv` |
| [11_verificacion_profunda_v2.R](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/11_verificacion_profunda_v2.R) | Audita casos borde y bugs ocultos (`UA` 4 dígitos 2021, `P104`/`P217` contaminados por `P1202` en 2015, `P111_1` parcela normalizada, `FACTOR` 2015–2025, `P218A`/`CAP200A`, `P212×P213`, `ESTRATO`/`CODIGO`) | `v2_11a_ua4_2021_columnas_activas.csv`, `v2_11a_ua4_2021_cruce_parquet.csv`, `v2_11a_comparacion_na_2019_2021_2022.csv`, `v2_11b_p1104a_anulados_detalle.csv`, `v2_11c_p111_1_parcela_norm_y_p1215a.csv`, `v2_11d_p104_vs_p1202_contaminacion.csv`, `v2_11e_cols_p217_p218_p104_csv.csv`, `v2_11e_p217_gt_p104_detalle.csv`, `v2_11e_p217_gt_10x_p104_ejemplos.csv`, `v2_11f_p218a_p218b_vs_filtro_r02.csv`, `v2_11f_p218_en_pasa_r02_cod1.csv`, `v2_11g_factor_todos_anios.csv`, `v2_11g_factor_2021_origen_menor.csv`, `v2_11h_cant1_cant2_anulados_cod1.csv`, `v2_11i_p212_categorias_duckdb.csv`, `v2_11i_p212_x_p213_duckdb.csv`, `v2_11i_estrato_y_codigo_parquet.csv`, `v2_11i_p1105_por_anio_parquet.csv`, `v2_11i_p236_conflictos_cap200e.csv`, `v2_11j_p217_bug_p1202_equiv_2015.csv`, `v2_11j_p217_gt_10x_2018_ejemplos.csv`, `v2_11j_cap200a_vs_cap200ab_2025.csv` |

### Comandos de reproducción (PowerShell, desde la raíz del proyecto)

```powershell
Rscript diagnosticos/10_verificacion_pipeline_v2.R
Rscript diagnosticos/11_verificacion_profunda_v2.R
```
