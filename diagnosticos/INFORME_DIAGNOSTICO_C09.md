# Informe de Diagnóstico 4.2-B: Columnas de `C09` y Años con Datos

- **Proyecto:** Ciencia de Datos – Encuesta Nacional Agropecuaria (ENA Perú 2015–2025)
- **Fecha de ejecución:** `2026-12-02`
- **Modo:** **SOLO LECTURA** (sin modificar archivos existentes ni `data/processed/ENA_2015_2025.duckdb`, sin scripts en `R/`, sin commit)
- **Herramientas utilizadas:** R `4.6.1` (`DuckDB 2.0.0`, `DBI`, `yaml`, `here`, `fs`, `tibble`, `checkmate`; cero Python, cero `arrow`)
- **Script reproducible:** `diagnosticos/41_diag_columnas_c09.R`
- **Salidas CSV generadas (`diagnosticos/salidas/`):**
  - `v5b_prefijos_encabezados.csv`
  - `v5b_conteos_no_nulos_por_anio.csv`
  - `v5b_top10_p1206_2022_2023_2025.csv`

> **Convención de rigor:** Cada afirmación está etiquetada como **`HECHO`** (respaldada por cita literal de código o salida real de R/DuckDB) o **`INTERPRETACIÓN`** (conclusión técnica para el diseño de `10_ingesta.R` y `11_armonizar.R`).

---

## 1. Control Antes de Actuar y Configuración DuckDB

- **`HECHO`** Controles previos verificados:
  - `git log --oneline -n 1`: `c5e8593 feat(base): config y utils (Paso 4.1)`
  - `data/raw/ENA_2014_2024.csv`: `True`
  - `data/raw/ENA_2025_consolidado.csv`: `True`
  - `diagnosticos/32_crear_cache_y_auditar_candidatas_v4.R`: `True`
  - `diagnosticos/33b_validar_candidatas_50ha_v4.R`: `True`
- **`HECHO`** Salida real de DuckDB (pasada única por CSV con `delim=','`, `quote='"'`, `escape='"'`, `header=true`, `all_varchar=true`, `compression='gzip'` en 2025, `NULLIF(TRIM(col), '')` como no nulo):
  ```text
  === CONFIGURACION DUCKDB ===
    memory_limit threads
  1      2.7 GiB       1

  Total columnas únicas a auditar (Tarea 3): 61
  Columnas P1206 / P1206_* para Tarea 5: P1206_SUP_1, P1206_SUP_2, P1206

  === PASADA UNICA ENA_2025_consolidado.csv (GZIP) ===
  Completado en 23.65 s (28 cols presentes)

  === PASADA UNICA ENA_2014_2024.csv ===
  Completado en 61.14 s (61 cols presentes)
  ```

---

## 2. Tarea 1 — Citas Literales de Cálculo de `C09` en Scripts v4

### 2.1 `C09` en 2015–2022 (`C09a_P1206_CULT_ACT`)
- **`HECHO`** `diagnosticos/32_crear_cache_y_auditar_candidatas_v4.R` (línea 141):
  ```r
  141: "P1201", "P1202_ENT", "P1202_UM", "P1202_EQUIV_1", "P1206_SUP_1", "P1215_SUP_1", "P1215_SUP_1_HEC")
  ```
- **`HECHO`** `diagnosticos/33b_validar_candidatas_50ha_v4.R` (líneas 106, 126–127, 188, 190):
  ```sql
  106: MAX(CASE WHEN P1202_EQUIV_1 IS NOT NULL THEN num(P1202_EQUIV_1) + COALESCE(num(P1202_EQUIV_2), 0.0)/10000.0 END) AS eq_p1202,
  126: -- Suma P1206 (cultivos instalados actualmente en Cap. 1200A, 2015-2022, en unidad P1202_UM)
  127: SUM(CASE WHEN P1206_SUP_1 IS NOT NULL THEN num(P1206_SUP_1) + COALESCE(num(P1206_SUP_2), 0.0)/1000.0 END) AS sum_p1206_orig
  188: b.sum_p1206_orig * b.eq_p1202 AS C09a_P1206_CULT_ACT,
  190: CASE WHEN u.ANIO <= 2022 THEN b.sum_p1206_orig * b.eq_p1202 ELSE e.C09b_P117_CULT_ACT END AS C09_CULT_ACT_ARM,
  ```
- **`HECHO`** Columnas exactas usadas en 2015–2022:
  - **Superficie:** `P1206_SUP_1` (entero) y `P1206_SUP_2` (decimal `/ 1000.0`) — **NO** la columna `P1206`.
  - **Unidad declarada:** `P1202_UM` (referencia documental; no interviene aritméticamente al usarse la equivalencia).
  - **Equivalencia a hectáreas:** `P1202_EQUIV_1` + `COALESCE(P1202_EQUIV_2, 0.0) / 10000.0`.
  - **Fórmula:** `SUM(P1206_SUP_1 + COALESCE(P1206_SUP_2, 0)/1000) * MAX(P1202_EQUIV_1 + COALESCE(P1202_EQUIV_2, 0)/10000)` por UA.

### 2.2 `C09` en 2023–2025 (`C09b_P117_CULT_ACT`)
- **`HECHO`** `diagnosticos/32_crear_cache_y_auditar_candidatas_v4.R` (línea 48):
  ```r
   48: "P115_LOTE", "P115_COD", "P117_SUP_1", "P117_SUP_2", "P117_SUP_ha",
  ```
- **`HECHO`** `diagnosticos/33b_validar_candidatas_50ha_v4.R` (líneas 140–141 y 189–190):
  ```sql
  140: -- P117_SUP_ha: excluir USOSTIERRA en 2025 para evitar doble conteo (403,585 x 2)
  141: SUM(CASE WHEN num(P117_SUP_ha) >= 0 AND COALESCE(MODULO_ORIGEN, '') != 'USOSTIERRA' THEN num(P117_SUP_ha) END) AS C09b_P117_CULT_ACT,
  189: e.C09b_P117_CULT_ACT,
  190: CASE WHEN u.ANIO <= 2022 THEN b.sum_p1206_orig * b.eq_p1202 ELSE e.C09b_P117_CULT_ACT END AS C09_CULT_ACT_ARM,
  ```
- **`HECHO`** En `33b_validar_candidatas_50ha_v4.R` L141 se sumó `P117_SUP_ha >= 0` excluyendo `MODULO_ORIGEN = 'USOSTIERRA'` en 2025 (sin incluir en esa línea el predicado `P115_COD < 9000` que sí exige `docs/DECISIONES_VARIABLES_ENA.md` §2.2).
- **`INTERPRETACIÓN`** Para el nuevo pipeline prevalece `docs/DECISIONES_VARIABLES_ENA.md` §2.2: ingestar `P1206_SUP_1`, `P1206_SUP_2`, `P1202_UM`, `P1202_EQUIV_1`, `P1202_EQUIV_2` (2015–2022) y `P115_COD`, `P117_SUP_ha`, `MODULO_ORIGEN` (2023–2025), aplicando `P115_COD < 9000` y `MODULO_ORIGEN != 'USOSTIERRA'` en `11_armonizar.R`/`12_poblacion.R`.

---

## 3. Tarea 2 — Prefijos en los Encabezados Crudos

- **`HECHO`** Salida literal (`diagnosticos/salidas/v5b_prefijos_encabezados.csv`):
  ```text
  ENA_2014_2024.csv | P1206 (13): P1206_SUP_1, P1206_SUP_2, P1206A, P1206A_1, P1206A_2, P1206B, P1206AA_1_MES, P1206AA_1_ANIO, P1206AA_2_MES, P1206AA_2_ANIO, P1206AB, P1206AC, P1206
  ENA_2014_2024.csv | P1202 (20): P1202_ENT, P1202_DEC, P1202_UM, P1202_O, P1202_COD, P1202_EQUIV_1, P1202_EQUIV_2, P1202_N, P1202_NOM, P1202_TIPO, P1202A, P1202A_1, P1202B_N, P1202B_DEP_COD, P1202B_DEP, P1202B_PROV_COD, P1202B_PROV, P1202B_DIST_COD, P1202B_DIST, P1202B_CANT
  ENA_2014_2024.csv | P115  ( 5): P115_LOTE, P115, P115_NOM, P115_COD, P115_TIPO
  ENA_2014_2024.csv | P117  ( 3): P117_SUP_1, P117_SUP_2, P117_SUP_ha
  ENA_2014_2024.csv | P1227 ( 1): P1227

  ENA_2025_consolidado.csv | P1206 ( 1): P1206
  ENA_2025_consolidado.csv | P1202 ( 4): P1202_N, P1202_NOM, P1202_COD, P1202_TIPO
  ENA_2025_consolidado.csv | P115  ( 5): P115_LOTE, P115, P115_NOM, P115_COD, P115_TIPO
  ENA_2025_consolidado.csv | P117  ( 3): P117_SUP_1, P117_SUP_2, P117_SUP_ha
  ```

---

## 4. Tareas 3 y 4 — Conteos No Nulos (`columna × ANIO`, 61 Columnas)

- **`HECHO`** Fuente literal: `diagnosticos/salidas/v5b_conteos_no_nulos_por_anio.csv` (cadena vacía y espacios en blanco tratados como `NULL` vía `NULLIF(TRIM(col), '')`). La columna `Cambio` marca columnas/familias cuyo significado o bloque cambia entre 2015–2022 y 2023–2025.

| columna | 2014 | 2015 | 2016 | 2017 | 2018 | 2019 | 2021 | 2022 | 2023 | 2024 | 2025 | Cambio entre años |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---|
| `P1206_SUP_1` | 0 | 88474 | 106864 | 127976 | 123976 | 111057 | 90449 | 99429 | 0 | 0 | 0 | **[CAMBIA bloque `P1206*`]** Solo 2015–2022 (superficie C09) |
| `P1206_SUP_2` | 0 | 88474 | 106864 | 127976 | 123976 | 111057 | 90449 | 99429 | 0 | 0 | 0 | **[CAMBIA bloque `P1206*`]** Solo 2015–2022 (decimal C09) |
| `P1206A` | 0 | 0 | 106854 | 127976 | 123976 | 111057 | 0 | 99429 | 0 | 0 | 0 | Solo 2016–2019, 2022 |
| `P1206A_1` | 0 | 0 | 0 | 30821 | 30893 | 33639 | 0 | 28915 | 0 | 0 | 0 | Solo 2017–2019, 2022 |
| `P1206A_2` | 0 | 0 | 0 | 17534 | 18516 | 15522 | 0 | 14459 | 0 | 0 | 0 | Solo 2017–2019, 2022 |
| `P1206B` | 0 | 0 | 0 | 0 | 0 | 30893 | 0 | 25773 | 0 | 0 | 0 | Solo 2019, 2022 |
| `P1206AA_1_MES` | 0 | 0 | 0 | 0 | 0 | 15522 | 0 | 0 | 0 | 0 | 0 | Solo 2019 |
| `P1206AA_1_ANIO` | 0 | 0 | 0 | 0 | 0 | 15522 | 0 | 0 | 0 | 0 | 0 | Solo 2019 |
| `P1206AA_2_MES` | 0 | 0 | 0 | 0 | 0 | 16181 | 0 | 0 | 0 | 0 | 0 | Solo 2019 |
| `P1206AA_2_ANIO` | 0 | 0 | 0 | 0 | 0 | 16181 | 0 | 0 | 0 | 0 | 0 | Solo 2019 |
| `P1206AB` | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 49046 | 0 | 0 | 0 | Solo 2022 |
| `P1206AC` | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 49046 | 0 | 0 | 0 | Solo 2022 |
| `P1206` | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 30526 | 39110 | 40017 | **[CAMBIA bloque `P1206*`]** Solo 2023–2025 (valores `1`/`2`, NO superficie) |
| `P1202_ENT` | 0 | 28458 | 29145 | 29196 | 29301 | 29301 | 27776 | 30066 | 0 | 0 | 0 | **[CAMBIA bloque `P1202_*`]** Solo 2015–2022 (superficie) |
| `P1202_DEC` | 0 | 28458 | 29145 | 29196 | 29301 | 29301 | 27776 | 30066 | 0 | 0 | 0 | **[CAMBIA bloque `P1202_*`]** Solo 2015–2022 (superficie) |
| `P1202_UM` | 0 | 28458 | 29145 | 29196 | 29301 | 29301 | 27776 | 30066 | 0 | 0 | 0 | **[CAMBIA bloque `P1202_*`]** Solo 2015–2022 (unidad) |
| `P1202_O` | 0 | 2820 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | Solo 2015 |
| `P1202_COD` | 0 | 2820 | 2832 | 3127 | 3351 | 3214 | 3065 | 2474 | 63099 | 75993 | 72173 | **[CAMBIA SIGNIFICADO]** 2015–2022 unidad medida vs 2023–2025 bloque `CAP1200A_IS` |
| `P1202_EQUIV_1` | 0 | 28458 | 29145 | 29196 | 29301 | 29301 | 27776 | 30066 | 0 | 0 | 0 | **[CAMBIA bloque `P1202_*`]** Solo 2015–2022 (equiv. C09) |
| `P1202_EQUIV_2` | 0 | 28458 | 29145 | 29196 | 29301 | 29301 | 27776 | 30066 | 0 | 0 | 0 | **[CAMBIA bloque `P1202_*`]** Solo 2015–2022 (equiv. C09) |
| `P1202_N` | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 63099 | 75993 | 72173 | **[CAMBIA bloque `P1202_*`]** Solo 2023–2025 (`CAP1200A_IS`) |
| `P1202_NOM` | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 63099 | 75993 | 72173 | **[CAMBIA bloque `P1202_*`]** Solo 2023–2025 (`CAP1200A_IS`) |
| `P1202_TIPO` | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 63099 | 75993 | 72173 | **[CAMBIA bloque `P1202_*`]** Solo 2023–2025 (`CAP1200A_IS`) |
| `P1202A` | 0 | 0 | 0 | 0 | 0 | 0 | 28029 | 0 | 0 | 0 | 0 | Solo 2021 |
| `P1202A_1` | 0 | 0 | 0 | 0 | 0 | 0 | 1214 | 0 | 0 | 0 | 0 | Solo 2021 |
| `P1202B_N` | 0 | 0 | 0 | 0 | 0 | 0 | 1250 | 0 | 0 | 0 | 0 | Solo 2021 |
| `P1202B_DEP_COD` | 0 | 0 | 0 | 0 | 0 | 0 | 1249 | 0 | 0 | 0 | 0 | Solo 2021 |
| `P1202B_DEP` | 0 | 0 | 0 | 0 | 0 | 0 | 1249 | 0 | 0 | 0 | 0 | Solo 2021 |
| `P1202B_PROV_COD` | 0 | 0 | 0 | 0 | 0 | 0 | 1250 | 0 | 0 | 0 | 0 | Solo 2021 |
| `P1202B_PROV` | 0 | 0 | 0 | 0 | 0 | 0 | 1250 | 0 | 0 | 0 | 0 | Solo 2021 |
| `P1202B_DIST_COD` | 0 | 0 | 0 | 0 | 0 | 0 | 1250 | 0 | 0 | 0 | 0 | Solo 2021 |
| `P1202B_DIST` | 0 | 0 | 0 | 0 | 0 | 0 | 1250 | 0 | 0 | 0 | 0 | Solo 2021 |
| `P1202B_CANT` | 0 | 0 | 0 | 0 | 0 | 0 | 1250 | 0 | 0 | 0 | 0 | Solo 2021 |
| `P115_LOTE` | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 169588 | 278955 | 539906 | Solo 2023–2025 |
| `P115` | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 300060 | 447929 | 848676 | Solo 2023–2025 |
| `P115_NOM` | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 300060 | 447929 | 848676 | Solo 2023–2025 |
| `P115_COD` | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 300060 | 447929 | 848676 | Solo 2023–2025 (filtro C09) |
| `P115_TIPO` | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 133382 | 203796 | 421814 | Solo 2023–2025 |
| `P117_SUP_1` | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 300060 | 447929 | 848676 | Solo 2023–2025 |
| `P117_SUP_2` | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 300060 | 447929 | 848676 | Solo 2023–2025 |
| `P117_SUP_ha` | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 300060 | 447929 | 848676 | Solo 2023–2025 (superficie C09; en 2025 = `2 × 424,338` por `USOSTIERRA`) |
| `P1227` | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 30293 | 0 | 0 | 0 | Solo 2022 (`DEC §5`) |
| `P101` | 26415 | 28244 | 28842 | 28851 | 0 | 28712 | 0 | 30293 | 30537 | 38166 | 39101 | NA estructural en 2018 y 2021 (`DEC §4.1-#22`) |
| `P102` | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 30465 | 39128 | 40035 | Solo 2023–2025 (`NUM_PARCELAS`) |
| `P103` | 25394 | 26351 | 27089 | 27050 | 0 | 26696 | 26928 | 29019 | 30465 | 39128 | 40035 | **[CAMBIA SIGNIFICADO]** 2015–2022 total parcelas vs 2023–2025 en segmento (`DEC §4.1-#2`) |
| `P1201` | 0 | 27261 | 27730 | 27766 | 29301 | 27790 | 27776 | 30066 | 108977 | 135950 | 132651 | **[CAMBIA SIGNIFICADO]** 2015–2022 parcelas UA (usado 2018) vs 2023–2025 otro nivel (~3–4× filas) |
| `P104_SUP_1` | 0 | 27511 | 28430 | 28408 | 0 | 28124 | 26928 | 29019 | 0 | 0 | 0 | Solo 2015–2017, 2019, 2021–2022 |
| `P104_SUP_2` | 0 | 27511 | 28430 | 28408 | 0 | 28124 | 26928 | 29019 | 0 | 0 | 0 | Solo 2015–2017, 2019, 2021–2022 |
| `P104_ENT` | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 30465 | 39128 | 40035 | Solo 2023–2025 |
| `P104_SUP_ha` | 0 | 0 | 28430 | 28408 | 0 | 28124 | 26928 | 29019 | 30465 | 39128 | 40035 | Ausente en 2015 y 2018 (`DEC §4.1-#1`) |
| `P105` | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 404365 | 720564 | 1344367 | Solo 2023–2025 |
| `P105_N` | 89781 | 125339 | 149435 | 157955 | 195754 | 193262 | 208557 | 166208 | 0 | 0 | 0 | Solo 2014–2022 |
| `P110_1` | 56799 | 75536 | 85860 | 90588 | 89053 | 87703 | 87950 | 80687 | 0 | 0 | 0 | Solo 2014–2022 (`DEC §4.1-#3`) |
| `P111_1` | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 204173 | 257049 | 265880 | Solo 2023–2025 (`DEC §4.1-#3`) |
| `P144` | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 30458 | 39100 | 40014 | Solo 2023–2025 |
| `P145` | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 378 | 538 | 456 | Solo 2023–2025 (parcelas adicionales) |
| `P146_SUP_ha` | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 378 | 538 | 456 | Solo 2023–2025 |
| `P146_SUP_1` | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 378 | 538 | 456 | Solo 2023–2025 |
| `P146_SUP_2` | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 378 | 538 | 456 | Solo 2023–2025 |
| `P146_EQUIV_1` | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 378 | 538 | 456 | Solo 2023–2025 |
| `P146_EQUIV_2` | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 378 | 538 | 456 | Solo 2023–2025 |

---

## 5. Tarea 5 — Top 10 Valores de `P1206` y `P1206_*` en 2022, 2023 y 2025 (Solo Evidencia)

- **`HECHO`** Salida real de R/DuckDB (`diagnosticos/salidas/v5b_top10_p1206_2022_2023_2025.csv`). En `2022` la columna `P1206` tiene `0` no nulos; en `2023` y `2025` las columnas `P1206_SUP_1` y `P1206_SUP_2` tienen `0` no nulos.

| ANIO | columna | rank | valor | n_filas |
|---|---|---:|---|---:|
| 2022 | `P1206_SUP_1` | 1 | `0` | 71187 |
| 2022 | `P1206_SUP_1` | 2 | `1` | 8630 |
| 2022 | `P1206_SUP_1` | 3 | `2` | 3459 |
| 2022 | `P1206_SUP_1` | 4 | `3` | 1593 |
| 2022 | `P1206_SUP_1` | 5 | `4` | 934 |
| 2022 | `P1206_SUP_1` | 6 | `5` | 815 |
| 2022 | `P1206_SUP_1` | 7 | `10` | 680 |
| 2022 | `P1206_SUP_1` | 8 | `100` | 615 |
| 2022 | `P1206_SUP_1` | 9 | `200` | 615 |
| 2022 | `P1206_SUP_1` | 10 | `500` | 549 |
| 2022 | `P1206_SUP_2` | 1 | `000` | 22996 |
| 2022 | `P1206_SUP_2` | 2 | `500` | 8071 |
| 2022 | `P1206_SUP_2` | 3 | `250` | 4715 |
| 2022 | `P1206_SUP_2` | 4 | `001` | 4210 |
| 2022 | `P1206_SUP_2` | 5 | `010` | 3922 |
| 2022 | `P1206_SUP_2` | 6 | `100` | 3892 |
| 2022 | `P1206_SUP_2` | 7 | `002` | 3545 |
| 2022 | `P1206_SUP_2` | 8 | `050` | 3478 |
| 2022 | `P1206_SUP_2` | 9 | `020` | 3019 |
| 2022 | `P1206_SUP_2` | 10 | `005` | 2530 |
| 2023 | `P1206` | 1 | `1` | 16500 |
| 2023 | `P1206` | 2 | `2` | 14026 |
| 2025 | `P1206` | 1 | `1` | 27583 |
| 2025 | `P1206` | 2 | `2` | 12434 |

- **`INTERPRETACIÓN`** Evidencia directa para `10_ingesta.R`:
  - Las columnas necesarias para `C09` en 2015–2022 son **`P1206_SUP_1`**, **`P1206_SUP_2`**, **`P1202_EQUIV_1`** y **`P1202_EQUIV_2`** (más `P1202_UM` opcional para auditoría), **NO `P1206`** (que solo existe con datos en 2023–2025 y toma exclusivamente valores `1`/`2`).
  - Las columnas necesarias para `C09` en 2023–2025 son **`P115_COD`**, **`P117_SUP_ha`** y **`MODULO_ORIGEN`** (excluyendo `'USOSTIERRA'` en 2025).

---

## 6. Checklist Final

- [x] Controles previos verificados (`HEAD = c5e8593`, 2 CSV en `data/raw/` y 2 scripts v4 presentes).
- [x] Citas literales con archivo y línea de `32_crear_cache_y_auditar_candidatas_v4.R` y `33b_validar_candidatas_50ha_v4.R` para `C09` en 2015–2022 y 2023–2025.
- [x] Prefijos `P1206`, `P1202`, `P115`, `P117` (y `P1227` en 2014–2024) listados desde encabezados en `v5b_prefijos_encabezados.csv`.
- [x] Pasada única por archivo en DuckDB (`delim=','`, `quote='"'`, `escape='"'`, `header=true`, `all_varchar=true`, `compression='gzip'` en 2025, `memory_limit='3GB'`, `threads=1`) para las 61 columnas.
- [x] Tabla `columna × ANIO` completa (`v5b_conteos_no_nulos_por_anio.csv`) con columnas que cambian de significado marcadas (`P1206*`, `P1202_COD`, `P1202_*`, `P1201`, `P103`).
- [x] Top 10 valores de `P1206`, `P1206_SUP_1` y `P1206_SUP_2` en 2022, 2023 y 2025 reportados (`v5b_top10_p1206_2022_2023_2025.csv`).
- [x] Solo R (`diagnosticos/41_diag_columnas_c09.R`); cero Python, cero `arrow`, sin instalar paquetes, sin modificar archivos existentes ni `data/processed/ENA_2015_2025.duckdb`, sin scripts en `R/` y sin commit.
