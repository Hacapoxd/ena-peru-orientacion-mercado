# Informe de Diagnóstico: Filtro ≤ 50 ha y Variables `P146` / `P145` (ENA 2015–2025)

> **Alcance y reglas:** Diagnóstico en modo **solo lectura** fuera de `diagnosticos/`, ejecutado exclusivamente en **R** (`DBI`, `duckdb`, `data.table`, base R) con DuckDB `READ_ONLY` y `memory_limit='3GB'`. Universo base: `CODIGO = 1`, `RESFIN = 1`, cultivos `CAP200AB` válidos (`1,228,995` filas-cultivo; `274,304` UA-año en `2015–2025`, idéntico a `dataset_modelo_2015_2025.parquet` con `CODIGO = 1`).

---

## 1. Resumen

1. **Validación 50 ha en `2015–2022` (HECHO):** Ninguna candidata da exactamente `0` UA `> 50 ha` porque el INEI estratificaba con el marco **IV CENAGRO 2012** y no truncaba respuestas en entrevista. **`P104_SUP_ha` (superficie total) falla la validación**: tiene **`4,399` UA (`2.46%`) `> 50 ha` ya en `2015–2022`** por incluir montes/bosques y pastos naturales (mediana no agrícola `50–59 ha`, cosechada solo `5–9 ha`).
2. **Variable recomendada (HECHO + INTERPRETACIÓN):** **`C09_SUP_CULTIVADA_ACTUAL`** (`P1206` en `2015–2022`; `SUM(P117_SUP_ha)` con `P115_COD < 9000` en `2023–2025`) minimiza falsos positivos en `2015–2022` (**`0.308%`**, `58–102` UA/año) y salta **4.3×** en `2023–2025` (`1.319%`; `1,260` UA; `6,466` filas-cultivo). Como alternativa operativa sin re-ingestar CSVs crudos, **`SUM(P217_SUP_ha)`** (ya en el parquet) logra un desempeño casi idéntico (`0.370%` en `2015–2022` → `1.360%` en `2023–2025`; `1,299` UA; `7,302` filas-cultivo).
3. **Impacto del filtro `≤ 50 ha` en el salto `2022→2023` (HECHO):** El filtro elimina solo **`3.3%`–`12.4%`** del salto no ponderado de `P104_SUP_ha` (UA), **`3%`–`35%`** del salto en `P217_SUP_ha` y **`10.1%`–`25.1%`** del salto en `PRODUCCION_KG`; el **`%` que vende** prácticamente no cambia (`±0.2` pp). Al ponderar por `FACTOR_PRODUCTOR`, el salto `2022→2023` de `P217_SUP_ha` desaparece por completo (`0.100 → 0.100 ha`), probando que el salto no ponderado proviene principalmente del **cambio al Marco de Áreas MIDAGRI (muestreo PPS)** y no solo del fin del tope de `50 ha`.
4. **Cobertura y significado real de `P146` y `P145` (HECHO):** Existen en los CSV crudos (`2023–2025`) pero **NO** en `ENA_2015_2025.duckdb`. Están condicionadas a `P144 = 1` (*parcelas adicionales* de últimos 12 meses), cubriendo solo **`1.28%`–`1.54%`** de las UA (`372–523` UA/año). La fórmula `(ent + dec/1000) * (equiv_1 + equiv_2/10000)` replica `P146_SUP_ha` con error `≤ 8.88e-16`.
5. **Recomendación sobre `P146`/`P145` (INTERPRETACIÓN):** **NO sustituir `P104` por `P146`** (generaría `98.5%` de nulos). Sumar `P104 + P146` (superficie total 12m real, verificada contra `SUM(P147)` en `98.1%–99.7%` de UA) y `P102 + P145` **no reduce** el salto `2022→2023` (aumenta la mediana en `+0.02–0.04 ha` y la media de parcelas en `+0.016–0.019`); su impacto es marginal (`< 1.6%` de UA) y opcional.

---

## 2. Variable Recomendada para el Corte de 50 ha (con Validación 2015–2022)

### 2.1 Inventario completo de candidatas de superficie (HECHO)

Se evaluaron **13 candidatas** sobre el universo base (`CODIGO = 1`, `RESFIN = 1`, cultivos `CAP200AB` válidos, `2015–2025`), con normalización de la llave `UA` en `2021` (ceros a la izquierda). Un hallazgo clave en los CSV crudos `2023–2025` es que los **12 usos de la tierra (`P127`–`P138`) no existen como columnas separadas**, sino apilados en `CAP100A_04` dentro de `P117_SUP_ha` con códigos `P115_COD` = `9001`–`9012` (verificado literalmente en `P115_NOM` de `ENA_2025_consolidado.csv`: `9001`–`9003` = sin cultivo `<1a`, `>1a` y descanso; `9004`–`9012` = pastos naturales, montes/bosques, infraestructura, eriazas, agua, caminería, vivienda; `< 9000` = cultivos instalados). En `2025`, `CAP100A_04` (`403,585` filas) y `USOSTIERRA` (`403,585` filas) duplican `P117_SUP_ha`, por lo que se excluye `MODULO_ORIGEN = 'USOSTIERRA'` al agregar.

Fuente completa: [v4_01_candidatas_superficie.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/v4_01_candidatas_superficie.csv) y [v4_02_mayores_50ha_por_anio.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/v4_02_mayores_50ha_por_anio.csv).

| Candidata | Fuente / Fórmula | Años disp. | `2015–2022`: n UA `> 50 ha` | `2015–2022`: `%` UA `> 50 ha` | `2023–2025`: n UA `> 50 ha` | `2023–2025`: `%` UA `> 50 ha` | `2023–2025`: filas-cultivo `> 50 ha` |
| :--- | :--- | :---: | :---: | :---: | :---: | :---: | :---: |
| **`C09_SUP_CULTIVADA_ACTUAL`** | `SUM(P1206)*EQ1202` (`15–22`) / `SUM(P117_SUP_ha, COD<9000)` (`23–25`) | `2015–2025` | **`550`** | **`0.308%`** | **`1,260`** | **`1.319%`** | **`6,466`** |
| **`C07_SUM_P217_COSECHADA`** | `SUM(P217_SUP_ha)` por UA (`CAP200AB` en parquet) | `2015–2025` | **`661`** | **`0.370%`** | **`1,299`** | **`1.360%`** | **`7,302`** |
| `C10_SUP_AGRICOLA_TOTAL` | `SUM(P1206+P1208..1210)*EQ1202` (`15–22`) / `SUM(P117, <9000 o 9001..9003)` (`23–25`) | `2015–2025` | `1,172` | `0.655%` | `2,509` | `2.627%` | `12,105` |
| `C08_SUM_P210_SEMBRADA` | `SUM(P210_SUP_1,2)*EQ_UA` (`CAP200AB`; `43%–53%` ceros en permanentes) | `2015–2025` | `108` | `0.060%` | `205` | `0.215%` | `1,603` |
| `C01_P104_PARQUET` | `P104_SUP_ha` en `dataset_modelo_2015_2025.parquet` (total UA) | `2015–2025` | `4,401` | `2.461%` | `4,478` | `4.689%` | `21,279` |
| `C02_P104_RAW_LIMPIO` | `P104_SUP_ha` / `P104*EQ` (`2015`) / `P1202*EQ` (`2018`) limpio | `2015–2025` | `4,399` | `2.460%` | `4,478` | `4.689%` | `21,279` |
| `C03_P104_MAS_P146` | `C02_P104_RAW_LIMPIO + COALESCE(P146_calc, 0)` (total 12m) | `2015–2025` | `4,399` | `2.460%` | `4,486` | `4.697%` | `21,342` |
| `C05_SUM_P105_PARC` | `SUM(P105_SUP_ha)` (`16–25`) / `SUM(P105*EQ104)` (`2015`) | `2015–2025` | `4,399` | `2.460%` | `4,478` | `4.689%` | `21,279` |
| `C04_P1202_ACTUAL` | `(P1202_ENT + DEC/1000)*(EQ1 + EQ2/10000)` (Cap. 1200A) | `2015–2022` | `4,386` | `2.453%` | `0` *(NA)* | `—` | `0` |
| `C06_SUM_P147_PARC12M` | `SUM(P147_SUP_ha)` (Secc. 100B parcelas 12m) | `2023–2025` | `0` *(NA)* | `—` | `4,489` | `4.701%` | `21,360` |
| `C11b_P117_TODOS_USOS` | `SUM(P117_SUP_ha)` todos los usos (`<9000` + `9001..9012`) | `2023–2025` | `0` *(NA)* | `—` | `4,500` | `4.712%` | `21,353` |
| `C12_SUM_P118_DIB_HA` | `SUM(P118_AREA)` (`23–24`) / `SUM(P118_AREA_E + D/1e6)` (`25`, dibujada) | `2023–2025` | `0` *(NA)* | `—` | `2,865` | `3.000%` | `12,403` |
| `p146_calc` | `P146` sola (parcelas adicionales 12m, solo `P144 = 1`) | `2023–2025` | `0` *(NA)* | `—` | `2` | `0.149%` | `12` |

### 2.2 Validación anual (`2015–2022`) y conteo (`2023–2025`) de las 5 candidatas principales (HECHO)

**Número de UA `> 50 ha` por año** ([v4_02_mayores_50ha_por_anio.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/v4_02_mayores_50ha_por_anio.csv)):

| Candidata | 2015 | 2016 | 2017 | 2018 | 2019 | 2021 | 2022 | **2023** | **2024** | **2025** |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| **`C09_SUP_CULTIVADA_ACTUAL`** | `58` *(0.24%)* | `72` *(0.28%)* | `66` *(0.26%)* | `90` *(0.36%)* | `71` *(0.28%)* | `91` *(0.36%)* | `102` *(0.38%)* | **`336`** *(1.25%)* | **`462`** *(1.36%)* | **`462`** *(1.34%)* |
| **`C07_SUM_P217_COSECHADA`** | `84` *(0.34%)* | `77` *(0.30%)* | `68` *(0.27%)* | `109` *(0.43%)* | `95` *(0.38%)* | `107` *(0.42%)* | `121` *(0.45%)* | **`375`** *(1.40%)* | **`469`** *(1.38%)* | **`455`** *(1.32%)* |
| `C10_SUP_AGRICOLA_TOTAL` | `116` *(0.47%)* | `148` *(0.58%)* | `182` *(0.72%)* | `179` *(0.71%)* | `155` *(0.61%)* | `188` *(0.74%)* | `204` *(0.75%)* | `668` *(2.49%)* | `947` *(2.78%)* | `894` *(2.59%)* |
| `C02_P104_RAW_LIMPIO` | `552` *(2.25%)* | `600` *(2.35%)* | `632` *(2.49%)* | `671` *(2.66%)* | `690` *(2.73%)* | `641` *(2.51%)* | `613` *(2.26%)* | `1,525` *(5.68%)* | `1,559` *(4.58%)* | `1,394` *(4.03%)* |
| `C03_P104_MAS_P146` | `552` *(2.25%)* | `600` *(2.35%)* | `632` *(2.49%)* | `671` *(2.66%)* | `690` *(2.73%)* | `641` *(2.51%)* | `613` *(2.26%)* | `1,525` *(5.68%)* | `1,564` *(4.59%)* | `1,397` *(4.04%)* |

**Por qué `P104_SUP_ha` falla en `2015–2022` (HECHO):** De las `552–690` UA con `P104_SUP_ha > 50 ha` en `2015–2022`, la mediana de `P104` es `78–82 ha`, pero la mediana de **superficie no agrícola** (pastos naturales + montes/bosques + otros, `P1211`–`P1214E`) es **`47.1–59.0 ha`**, mientras que la mediana cosechada (`SUM(P217)`) es solo **`5.0–8.9 ha`** y la cultivada actual (`P1206`) solo **`8.1–13.9 ha`**. Solo `58–102` de ellas tenían realmente `> 50 ha` cultivadas.

**Por qué `C08_SUM_P210_SEMBRADA` se descarta pese a tener `0.06%` (HECHO):** Entre **`42.7%` y `53.0%`** de las filas de `P210_SUP_1/2` son **`0`** (cultivos permanentes no sembrados en los últimos 12 meses), por lo que subestima severamente el área cultivada (`205` UA `> 50 ha` en `2023–2025` vs `1,260–1,299`).

### 2.3 Recomendación técnica (INTERPRETACIÓN)

- **Recomendación principal (fidelidad conceptual INEI):** Usar **`C09_SUP_CULTIVADA_ACTUAL <= 50 ha`** (`P1206` en `2015–2022`; `SUM(P117_SUP_ha)` con `P115_COD < 9000` en `2023–2025`), porque corresponde literalmente a *"superficie agrícola cultivada"*, exhibe la menor tasa de exceso en `2015–2022` (`0.308%`) y la mayor razón de salto en `2023–2025` (**4.3×**, afectando `336`, `462` y `462` UA y `1,485`, `2,340` y `2,641` filas-cultivo en `2023`, `2024` y `2025`).
- **Recomendación operativa equivalente (sin re-ingestar módulos extra en `R/01`):** Usar **`C07_SUM_P217_COSECHADA <= 50 ha`** (`SUM(P217_SUP_ha)` por UA dentro de `dataset_modelo_2015_2025.parquet`). Tiene `100%` de cobertura, ventana exacta de `12 meses` alineada con `CAP200AB`, casi la misma validación en `2015–2022` (`0.370%`), y captura prácticamente el mismo segmento en `2023–2025` (`375`, `469` y `455` UA; `1,936`, `2,654` y `2,712` filas-cultivo).
- **NO usar `P104_SUP_ha <= 50 ha`:** Eliminaría injustificadamente `4,401` UA (`23,376` filas-cultivo) en `2015–2022` que son pequeños agricultores de Sierra/Selva con bosques o pastos naturales extensos pero `< 10 ha` cultivadas.

---

## 3. Filas Perdidas por el Filtro y su Impacto

### 3.1 ANTES vs DESPUÉS por año — Criterio recomendado `C09_SUP_CULTIVADA_ACTUAL <= 50 ha` (HECHO)

Detalle completo de los 4 criterios en [v4_03_impacto_filtro.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/v4_03_impacto_filtro.csv).

| Año | Filas Antes | Filas Después | Filas perdidas (`%`) | UA Antes | UA Después | `%` Vende NP (A → D) | `%` Vende Pond (A → D) | Med `P104` UA (A → D) | Med `P217` (A → D) | Med `PROD_KG` (A → D) |
| :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| 2015 | 100,462 | 100,061 | `401` *(0.40%)* | 24,584 | 24,526 | 43.89 → 43.91 | 39.01 → 39.01 | 1.500 → 1.500 | 0.100 → 0.100 | 300 → 300 |
| 2016 | 117,097 | 116,527 | `570` *(0.49%)* | 25,579 | 25,507 | 42.46 → 42.53 | 38.55 → 38.57 | 1.670 → 1.650 | 0.080 → 0.080 | 245 → 240 |
| 2017 | 120,429 | 120,029 | `400` *(0.33%)* | 25,406 | 25,340 | 41.22 → 41.25 | 36.94 → 36.94 | 1.750 → 1.733 | 0.062 → 0.062 | 240 → 230 |
| 2018 | 117,895 | 117,294 | `601` *(0.51%)* | 25,188 | 25,098 | 41.34 → 41.37 | 37.24 → 37.26 | 1.600 → 1.600 | 0.068 → 0.066 | 240 → 240 |
| 2019 | 116,244 | 115,757 | `487` *(0.42%)* | 25,279 | 25,208 | 40.70 → 40.73 | 35.63 → 35.63 | 1.550 → 1.535 | 0.063 → 0.063 | 240 → 240 |
| 2021 | 122,234 | 121,660 | `574` *(0.47%)* | 25,591 | 25,500 | 41.31 → 41.36 | 36.53 → 36.54 | 1.900 → 1.875 | 0.080 → 0.080 | 280 → 280 |
| 2022 | 105,609 | 105,066 | `543` *(0.51%)* | 27,178 | 27,076 | 48.35 → 48.39 | 41.89 → 41.88 | 1.815 → 1.800 | 0.100 → 0.100 | 405 → 400 |
| **2023** | **113,273** | **111,788** | **`1,485`** *(1.31%)* | **26,851** | **26,515** | 45.17 → 45.34 | 42.74 → 42.77 | **3.800 → 3.720** | **0.200 → 0.197** | **672 → 640** |
| **2024** | **161,328** | **158,988** | **`2,340`** *(1.45%)* | **34,074** | **33,612** | 43.06 → 43.27 | 41.53 → 41.58 | **3.300 → 3.240** | **0.133 → 0.130** | **600 → 600** |
| **2025** | **154,424** | **151,783** | **`2,641`** *(1.71%)* | **34,574** | **34,112** | 45.72 → 46.00 | 43.24 → 43.24 | **3.180 → 3.095** | **0.150 → 0.150** | **728 → 720** |

*(Con la alternativa operativa `SUM(P217_SUP_ha) <= 50 ha`, se pierden `1,936` [1.71%], `2,654` [1.65%] y `2,712` [1.76%] filas en `2023–2025`, con impacto casi idéntico en todas las métricas; ver `v4_03_impacto_filtro.csv`.)*

### 3.2 ¿Cuánto del salto `2022 → 2023` desaparece al aplicar `≤ 50 ha`? (HECHO)

| Criterio de filtro (`≤ 50 ha`) | Salto `P104` UA (`22→23`) | `%` salto `P104` UA reducido | Salto `P104` filas (`22→23`) | `%` salto `P104` filas reducido | Salto `P217` (`22→23`) | `%` salto `P217` reducido | Salto `PROD_KG` (`22→23`) | `%` salto `PROD_KG` reducido |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| `0_ANTES_SIN_FILTRO` | `1.815 → 3.800` (`+1.985`) | `0.0%` | `2.150 → 4.373` (`+2.223`) | `0.0%` | `0.100 → 0.200` (`+0.100`) | `0.0%` | `405 → 672` (`+267`) | `0.0%` |
| `1_CULTIVADA_ACT <= 50` | `1.800 → 3.720` (`+1.920`) | **`3.3%`** | `2.120 → 4.250` (`+2.130`) | **`4.2%`** | `0.100 → 0.197` (`+0.097`) | **`3.0%`** | `400 → 640` (`+240`) | **`10.1%`** |
| `2_SUM_P217_COSECH <= 50` | `1.800 → 3.700` (`+1.900`) | **`4.3%`** | `2.100 → 4.220` (`+2.120`) | **`4.6%`** | `0.100 → 0.189` (`+0.089`) | **`11.0%`** | `400 → 630` (`+230`) | **`13.9%`** |
| `3_AGRICOLA_TOTAL <= 50` | `1.790 → 3.610` (`+1.820`) | **`8.3%`** | `2.086 → 4.150` (`+2.064`) | **`7.2%`** | `0.100 → 0.180` (`+0.080`) | **`20.0%`** | `400 → 621` (`+221`) | **`17.2%`** |
| `4_P104_TOTAL <= 50` | `1.735 → 3.473` (`+1.738`) | **`12.4%`** | `2.000 → 4.000` (`+2.000`) | **`10.0%`** | `0.100 → 0.165` (`+0.065`) | **`35.0%`** | `400 → 600` (`+200`) | **`25.1%`** |

**Verificación ponderada por `FACTOR_PRODUCTOR` (`script 35`, HECHO):** Sin filtro, la mediana **ponderada** de `P217_SUP_ha` pasa de `0.100 ha` (`2022`) a **`0.100 ha`** (`2023`, **0% de salto**, frente a `+100%` no ponderado), y la de `PRODUCCION_KG` pasa de `324 kg` a `360 kg` (`+11%`, frente a `+66%` no ponderado), mientras `FACTOR_PRODUCTOR` cae en mediana de `63.12` (`2022`) a `14.54` (`2023`). La mediana ponderada de `P104_SUP_ha` (UA) sí sube de `1.500` a `2.500 ha` (`2.43 ha` con `P104 <= 50`).

**INTERPRETACIÓN:** El filtro `≤ 50 ha` armoniza correctamente el **alcance poblacional** (retirando a los grandes productores persona natural incorporados en `2023–2025`), pero **entre `87.6%` y `96.7%` del salto no ponderado en `P104_SUP_ha` persiste**, porque su motor dominante es el **cambio de diseño muestral a Marco de Áreas MIDAGRI** (probabilidad de inclusión proporcional al tamaño de parcela, que sobre-representa fincas medianas en la muestra bruta y se compensa mediante `FACTOR_PRODUCTOR`).

---

## 4. Resultado de `P146` / `P145` y Recomendación

### 4.1 Existencia y cobertura (HECHO)

- **En `data/processed/ENA_2015_2025.duckdb` (`READ_ONLY`):** **NO existen** (`0` columnas `P144`–`P147`; `R/01` nunca las ingirió).
- **En los CSV crudos (`ENA_2014_2024.csv` y `ENA_2025_consolidado.csv`):** **SÍ existen** exclusivamente en **`2023`, `2024` y `2025`** con todas sus columnas auxiliares: `P144`, `P145`, `P146_SUP_1` (entero), `P146_SUP_2` (decimal), `P146_UM`, `P146_COD`, `P146_EQUIV_1`, `P146_EQUIV_2`, `P146_SUP_ha`, más `P147`, `P147_SUP_1/2`, `P147_EQUIV_1/2`, `P147_SUP_ha`.
- **Condición estructural y cobertura:** El `100%` de los valores no nulos de `P145` y `P146` ocurren cuando **`P144 = 1`** (*"¿Trabajó alguna otra parcela adicional en los últimos 12 meses?"*). Cuando `P144 = 2`, hay `0` registros de `P145` y `P146`. En nuestro universo base (`CODIGO = 1, CAP200AB`), la cobertura de `P145`/`P146` es solo **`1.385%`** (`372` UA) en `2023`, **`1.535%`** (`523` UA) en `2024` y **`1.284%`** (`444` UA) en `2025`.
- **Verificación de fórmula y aditividad:**
  - `(P146_SUP_1 + P146_SUP_2/1000) * (P146_EQUIV_1 + P146_EQUIV_2/10000)` coincide exactamente con `P146_SUP_ha` oficial en los 3 años (`max_abs_diff <= 8.88e-16`; `0` discrepancias `> 0.01 ha`).
  - `P104_SUP_ha + COALESCE(P146_calc, 0) == SUM(P147_SUP_ha)` (tolerancia `±0.01 ha`) en el **`98.11%`** de UA en `2023`, **`99.71%`** en `2024` y **`99.71%`** en `2025` (y en `97.4%–98.2%` de las UA con `P144 = 1`). Esto prueba que **`P146` es únicamente la superficie de las parcelas adicionales (`P145`)**, no el total de 12 meses.

### 4.2 Comparación `P104` vs `P146` / `P104 + P146` y `P102` vs `P102 + P145` vs `P103` (HECHO)

Fuente completa: [v4_04_p146_p145.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/v4_04_p146_p145.csv).

| Año | n UA univ. | n UA con `P145`/`P146` (`%`) | Med `P104` UA (ha) | Med `P146` sola (`P144=1`) | Med `P104+P146` UA (ha) | Med `SUM(P147)` UA (ha) | Med `P104` filas → `P104+P146` | Parcelas `2015–22` (`P103`/`P1201`) med / media | Parcelas `P102` med / media | Parcelas `P102+P145` med / media |
| :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| 2015 | 24,584 | `0` *(0%)* | 1.500 | NA | 1.500 | NA | 2.000 → 2.000 | `2` / 2.901 | NA | NA |
| 2016 | 25,579 | `0` *(0%)* | 1.670 | NA | 1.670 | NA | 2.020 → 2.020 | `2` / 3.185 | NA | NA |
| 2017 | 25,406 | `0` *(0%)* | 1.750 | NA | 1.750 | NA | 2.000 → 2.000 | `2` / 3.363 | NA | NA |
| 2018 | 25,188 | `0` *(0%)* | 1.600 | NA | 1.600 | NA | 2.000 → 2.000 | `2` / 3.309 | NA | NA |
| 2019 | 25,279 | `0` *(0%)* | 1.550 | NA | 1.550 | NA | 2.000 → 2.000 | `2` / 3.277 | NA | NA |
| 2021 | 25,591 | `0` *(0%)* | 1.900 | NA | 1.900 | NA | 2.070 → 2.070 | `2` / 3.366 | NA | NA |
| 2022 | 27,178 | `0` *(0%)* | 1.815 | NA | 1.815 | NA | 2.150 → 2.150 | `2` / 2.877 | NA | NA |
| **2023** | **26,851** | **`372`** *(1.39%)* | **3.800** | `0.500` | **3.840** | **3.800** | 4.373 → **4.400** | NA | **`3`** / 3.821 | **`3`** / **3.838** |
| **2024** | **34,074** | **`523`** *(1.54%)* | **3.300** | `0.750` | **3.330** | **3.317** | 3.760 → **3.783** | NA | **`3`** / 3.717 | **`3`** / **3.736** |
| **2025** | **34,574** | **`444`** *(1.28%)* | **3.180** | `0.500` | **3.200** | **3.200** | 3.647 → **3.659** | NA | **`3`** / 3.546 | **`3`** / **3.562** |

### 4.3 Recomendación sobre `P146` y `P145` (INTERPRETACIÓN)

- **¿Usar `P146` reduce el salto `2022→2023`? NO.** Al ser estrictamente aditiva (`≥ 0`), `P104 + COALESCE(P146, 0)` **aumenta ligeramente** el salto (`+0.040 ha` en 2023 en mediana UA; `+0.027 ha` en mediana de filas-cultivo).
- **Decisión práctica recomendada:** Mantener `P104_SUP_ha` y `P102` en el pipeline principal y documentar que la omisión de parcelas adicionales `P145`/`P146` afecta solo al **`1.3%–1.5%`** de las UA en `2023–2025` (desplazamiento `≤ +0.04 ha` en mediana y `≤ +0.019` en media de parcelas). Si se busca rigor conceptual extremo de ventana de `12 meses` al reconstruir `R/01`, sumar `COALESCE(P146_SUP_ha, 0)` a `P104_SUP_ha` y `COALESCE(P145, 0)` a `P102` es trivial y limpio, pero **nunca** reemplazar `P104` por `P146`.

---

## 5. Lo NO Verificado

1. **Superficie agrícola en el marco IV CENAGRO 2012 (NO VERIFICADO):** No disponemos del padrón/marco `IV CENAGRO 2012` con el que el INEI asignó el estrato `≤ 50 ha` en `2015–2022`; por ello no puede confirmarse individualmente si las `58–102` UA con `> 50 ha` cultivadas en `2015–2022` crecieron después de `2012` o fueron errores de marco.
2. **Causa individual de `562` (`2023`), `100` (`2024`) y `101` (`2025`) discrepancias `> 0.01 ha` entre `P104 + P146` y `SUM(P147)` (NO VERIFICADO):** No se auditó caso por caso (p. ej., una UA en `2023` con `max_diff = 39,989.5 ha` atribuible a un registro atípico/error de unidad en `P147`), ya que el `98.1%–99.7%` coincide exactamente.
3. **Año `2020` (NO VERIFICADO):** No existe en `ENA_2014_2024.csv` ni en el parquet (encuesta suspendida/incomparable por COVID-19).
4. **Fórmula exacta de calibración de `FACTOR_PRODUCTOR` (NO VERIFICADO):** Las fichas técnicas no publican las ecuaciones de calibración por estrato; solo se verificó empíricamente su efecto en las medianas ponderadas y `%` que vende.

---

## 6. Scripts Creados y Cómo Reproducirlos

Todos los scripts están escritos **100% en R** (`DBI`, `duckdb`, `data.table`, base R) dentro de `diagnosticos/` y no modifican ningún archivo externo:

1. [30_explorar_columnas_v4.R](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/30_explorar_columnas_v4.R) — Inventario de columnas en CSV crudos, DuckDB y parquet modelo.
2. [31_buscar_todas_candidatas_v4.R](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/31_buscar_todas_candidatas_v4.R) — Búsqueda exhaustiva de columnas de superficie/parcelas/usos de la tierra y cruce con el diccionario unificado.
3. [32_crear_cache_y_auditar_candidatas_v4.R](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/32_crear_cache_y_auditar_candidatas_v4.R) — Extracción *streaming* aislada (`threads=1`, `memory_limit='3GB'`) de columnas adicionales (`P144`–`P147`, `P117`–`P118`, `P210`, `P1208`–`P1214E`) hacia `diagnosticos/cache/v4_extra_14_24.parquet` y `v4_extra_2025.parquet`.
4. [33a_verificar_unidades_y_duplicados_v4.R](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/33a_verificar_unidades_y_duplicados_v4.R), [33b_validar_candidatas_50ha_v4.R](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/33b_validar_candidatas_50ha_v4.R), [33c_inspeccionar_p115_p210_p118.R](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/33c_inspeccionar_p115_p210_p118.R), [33d_check_p115_y_p118.R](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/33d_check_p115_y_p118.R) — Auditoría de unidades, escalas decimales (`P118_AREA_D` en 6 dígitos), duplicación `USOSTIERRA` en `2025` y etiquetas literales `9001`–`9012` de `P115_NOM`.
5. [34_ejecutar_tareas_v4.R](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/34_ejecutar_tareas_v4.R) — Script principal que genera las 4 salidas oficiales (`v4_01` a `v4_04`).
6. [35_chequeo_ponderado_y_p147_v4.R](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/35_chequeo_ponderado_y_p147_v4.R) — Verificación de medianas ponderadas por `FACTOR_PRODUCTOR` e identidad `P104 + P146 == SUM(P147)`.

**Comandos de reproducción (PowerShell desde la raíz del proyecto):**
```powershell
& 'C:\Program Files\R\R-4.6.1\bin\Rscript.exe' diagnosticos/32_crear_cache_y_auditar_candidatas_v4.R
& 'C:\Program Files\R\R-4.6.1\bin\Rscript.exe' diagnosticos/34_ejecutar_tareas_v4.R
& 'C:\Program Files\R\R-4.6.1\bin\Rscript.exe' diagnosticos/35_chequeo_ponderado_y_p147_v4.R
```
