# Informe Paso 4.2-C: Verificación Independiente de la Ingesta (Solo Lectura)

- **Proyecto:** Ciencia de Datos – Encuesta Nacional Agropecuaria (ENA Perú 2015–2025)
- **Fecha de ejecución:** `2026-12-03`
- **Modo:** **SOLO LECTURA** (`data/processed/ena_v2.duckdb` abierto con `read_only = TRUE` y `memory_limit = '3GB'`; sin modificar `R/`, `config/`, `tests/`, `docs/`, `data/` ni ningún `.duckdb`; sin commits; sin instalar paquetes)
- **Herramientas utilizadas:** R `4.6.1` (`DuckDB 2.0.0`, `DBI`, `yaml`, `checkmate`, `tibble`, `here`, `fs`, reutilizando `R/utils_io.R`, `R/utils_validacion.R` y `R/10_ingesta.R`; cero Python, cero `arrow`)
- **Script reproducible:** `diagnosticos/42_diag_verificar_ingesta.R`
- **Salidas CSV generadas (`diagnosticos/salidas/`):**
  - `v6_01_comparacion_79cols_anio.csv`
  - `v6_02_verificacion_ausente_en.csv`
  - `v6_03_diff_v5_vs_ingesta.csv`
  - `v6_04_estructura_v5b.csv`
  - `v6_05_llaves_ua_por_anio.csv`
  - `v6_05_ejemplos_fusiones_ua.csv`

> **Convención de rigor:** Cada afirmación está etiquetada como **`HECHO`** (respaldada por salida real de R o `git`) o **`INTERPRETACIÓN`** (observación técnica derivada).

---

## 1. Control Previo y Configuración de Solo Lectura

- **`HECHO`** Verificación inicial:
  - `git log --oneline -n 1`: `85ad837 docs: DECISIONES v1.1.1 y diagnosticos de ingesta (4.2-A y 4.2-B)`
  - Configuración DuckDB verificada en `ena_v2.duckdb` (`read_only = TRUE`):
    ```text
    === CONFIGURACION DUCKDB (SOLO LECTURA) ===
      memory_limit threads
    1      2.7 GiB       1
    ```
  - Lectura CSV en DuckDB con `delim = ',', quote = '"', escape = '"', header = true, all_varchar = true` (`compression = 'gzip'` en 2025), excluyendo `ANIO = 2014`.

---

## 2. Punto 1 — Comparación Completa: 79 Columnas × 10 Años (CSV vs `ena_raw`)

- **`HECHO`** Salida real de R (`diagnosticos/salidas/v6_01_comparacion_79cols_anio.csv`):
  ```text
  === TAREA 1: 79 COLUMNAS x 10 ANIOS (CSV vs ena_raw) ===
  Tiempo Tarea 1: 96.19 s | Columnas: 79 | Anios: 10 | Celdas comparadas: 790 | Diferencias: 0
  ```
- **`INTERPRETACIÓN`** La ingesta en `ena_raw` reproduce con **100% de fidelidad** (`790 / 790` celdas exactas, `0` diferencias) los conteos de no nulos tras `NULLIF(TRIM(col), '')` de los dos CSV crudos en todas las 79 columnas y en los 10 años de estudio (`2015–2019` y `2021–2025`).

---

## 3. Punto 2 — Verificación de Columnas con `ausente_en` (14 Columnas)

- **`HECHO`** Salida real de R (`diagnosticos/salidas/v6_02_verificacion_ausente_en.csv`):
  ```text
  === TAREA 2: VERIFICACION DE COLUMNAS CON ausente_en ===
   columna       ausente_en existe_encabezado_exacto existe_encabezado_ci no_nulos_excluidos
   CONGLOMERADO  2025       FALSE                    FALSE                0
   NSELUA        2025       FALSE                    FALSE                0
   FACTOR        2025       FALSE                    FALSE                0
   MODULO_ORIGEN 2014_2024  FALSE                    FALSE                0
   P104_SUP_1    2025       FALSE                    FALSE                0
   P104_SUP_2    2025       FALSE                    FALSE                0
   P1202_ENT     2025       FALSE                    FALSE                0
   P1202_DEC     2025       FALSE                    FALSE                0
   P1202_EQUIV_1 2025       FALSE                    FALSE                0
   P1202_EQUIV_2 2025       FALSE                    FALSE                0
   P1202_UM      2025       FALSE                    FALSE                0
   P1206_SUP_1   2025       FALSE                    FALSE                0
   P1206_SUP_2   2025       FALSE                    FALSE                0
   P110_1        2025       FALSE                    FALSE                0
  ```
- **`INTERPRETACIÓN`** Ninguna de las 14 columnas marcadas con `ausente_en` existe (ni siquiera ignorando mayúsculas/minúsculas) en el encabezado del CSV correspondiente; por tanto, `0` valores no nulos quedaron fuera por `ausente_en`.

---

## 4. Punto 3 — Comparación `v5_ingesta_matriz_columnas.csv` (80) vs `config/columnas_ingesta.yml` (79)

- **`HECHO`** Salida real de R (`diagnosticos/salidas/v6_03_diff_v5_vs_ingesta.csv`):
  ```text
  === TAREA 3: v5_ingesta_matriz_columnas.csv vs columnas_ingesta.yml ===
  v5 total: 80 | columnas_ingesta.yml total: 79 | Comunes: 77 | Solo en v5: 3 | Solo en YAML: 2
   columna     en_v5_matriz en_columnas_ingesta estado
   P104_UM      TRUE        FALSE               En v5 (excluida de ingesta)
   P105         TRUE        FALSE               En v5 (excluida de ingesta)
   P105_N       TRUE        FALSE               En v5 (excluida de ingesta)
   P1206_SUP_1 FALSE         TRUE               Agregada en columnas_ingesta.yml
   P1206_SUP_2 FALSE         TRUE               Agregada en columnas_ingesta.yml
  ```
- **`INTERPRETACIÓN`** Balance exacto `80 - 3 + 2 = 79` y motivos trazados a `DECISIONES v1.1.1`:
  - **Sobrantes en `v5` (excluidas de la ingesta, `3`):**
    1. `P104_UM`: unidad declarada de `P104`; la conversión a hectáreas usa `P104_EQUIV_1/2` (`DEC §4.1-#1`), excluida explícitamente en Diseño A del Paso 4.2-B.
    2. `P105`: detalle de parcelas 2023–2025 no requerido por ninguna predictora ni por `C09` (excluida en Diseño A del Paso 4.2-B).
    3. `P105_N`: identificador de parcela 2014–2022; innecesario porque `P111_1` se agrega a nivel UA (`DEC §4.1-#3`, excluida en Diseño A del Paso 4.2-B).
  - **Agregadas en `columnas_ingesta.yml` (ausentes en `v5`, `2`):**
    1. `P1206_SUP_1` y `P1206_SUP_2`: columnas reales de superficie agrícola cultivada (`C09`) en 2015–2022 identificadas en `INFORME_DIAGNOSTICO_C09.md` (`DEC v1.1.1 §2.2`, `§8-CORR-07`).

---

## 5. Punto 4 — Estructura de `v5b_conteos_no_nulos_por_anio.csv` y Por Qué Se Compararon 27 Columnas en 4.2

- **`HECHO`** Salida real de R (`diagnosticos/salidas/v6_04_estructura_v5b.csv`):
  ```text
  === TAREA 4: ESTRUCTURA DE v5b_conteos_no_nulos_por_anio.csv ===
  Dimensiones v5b: 61 filas x 14 columnas
  Columnas del CSV v5b: columna, existe_2014_2024, existe_2025, 2014, 2015, 2016, 2017, 2018, 2019, 2021, 2022, 2023, 2024, 2025
  Interseccion con ena_raw (79 cols): 27 | En v5b pero NO en ena_raw: 34 | En ena_raw pero NO en v5b: 52
  27 comunes (comparadas en 4.2): P1206_SUP_1, P1206_SUP_2, P1206, P1202_ENT, P1202_DEC, P1202_UM, P1202_EQUIV_1, P1202_EQUIV_2, P115_COD, P117_SUP_ha, P101, P102, P103, P1201, P104_SUP_1, P104_SUP_2, P104_ENT, P104_SUP_ha, P110_1, P111_1, P144, P145, P146_SUP_ha, P146_SUP_1, P146_SUP_2, P146_EQUIV_1, P146_EQUIV_2
  34 solo en v5b (no ingestadas): P1206A, P1206A_1, P1206A_2, P1206B, P1206AA_1_MES, P1206AA_1_ANIO, P1206AA_2_MES, P1206AA_2_ANIO, P1206AB, P1206AC, P1202_O, P1202_COD, P1202_N, P1202_NOM, P1202_TIPO, P1202A, P1202A_1, P1202B_N, P1202B_DEP_COD, P1202B_DEP, P1202B_PROV_COD, P1202B_PROV, P1202B_DIST_COD, P1202B_DIST, P1202B_CANT, P115_LOTE, P115, P115_NOM, P115_TIPO, P117_SUP_1, P117_SUP_2, P1227, P105, P105_N
  ```
- **`INTERPRETACIÓN`** En el Paso 4.2 solo se compararon `27` columnas contra `v5b` porque `v5b_conteos_no_nulos_por_anio.csv` era un diagnóstico focalizado en `C09` (los prefijos `P1206*`, `P1202*`, `P115*`, `P117*`, `P1227` más 19 columnas de superficie/tenencia = `61` columnas), donde `34` columnas correspondían a subcampos/bloques no ingestados (`P1206A/B*`, `P1202_N/NOM/COD/TIPO/A/B*`, `P115_LOTE/NOM/TIPO`, `P117_SUP_1/2`, `P1227`, `P105*`), y las otras `52` columnas de `ena_raw` (llaves, diseño, cultivos, insumos, titular) nunca estuvieron en `v5b`. La Tarea 1 de este informe cierra ese hueco verificando las `79` columnas completas (`790 / 790` celdas = `0` diferencias).

---

## 6. Punto 5 — Llaves Distintas con `UA` Original vs Normalizada (`CORR-10`)

- **`HECHO`** Salida real de R sobre la llave `(ANIO, CCDD, CCPP, CCDI, CONGLOMERADO, NSEGM, NSELUA, ID_PROD, UA)` en ambos CSV crudos (`diagnosticos/salidas/v6_05_llaves_ua_por_anio.csv` y `v6_05_ejemplos_fusiones_ua.csv`):
  ```text
  === TAREA 5: LLAVES DISTINTAS CON UA ORIGINAL VS NORMALIZADA ===
  Tiempo Tarea 5: 79.64 s
   ANIO llaves_ua_orig llaves_ua_norm diferencia_llaves llaves_fusionadas fusiones_cap200ab_2plus
   2015          29884          29884                 0                 0                       0
   2016          30016          30012                 4                 4                       0
   2017          30104          30104                 0                 0                       0
   2018          29957          29957                 0                 0                       0
   2019          29555          29555                 0                 0                       0
   2021          68885          68876                 9                 9                       0
   2022          30293          30293                 0                 0                       0
   2023          31465          31465                 0                 0                       0
   2024          41876          41876                 0                 0                       0
   2025          42753          42753                 0                 0                       0
  Totales -> dif_llaves=13 | llaves_fusionadas=13 | fusiones_cap200ab_2plus=0

  === 5 EJEMPLOS DE LLAVES FUSIONADAS ===
   ANIO CCDD CCPP CCDI CONGLOMERADO NSEGM NSELUA ID_PROD ua_norm n_var_ua n_var_cap200ab variantes
   2016 14   01   02   01715        <NA>  00086  <NA>    1       2        1              0001(filas=2,cap200ab=0) | 1(filas=4,cap200ab=3)
   2016 14   03   06   01446        <NA>  00125  <NA>    1       2        1              0001(filas=8,cap200ab=5) | 1(filas=1,cap200ab=0)
   2016 15   08   06   12107        <NA>  00043  <NA>    1       2        1              0001(filas=9,cap200ab=1) | 1(filas=1,cap200ab=0)
   2021 17   01   01   16781        <NA>  00002  <NA>    1       2        1              0001(filas=1,cap200ab=0) | 1(filas=5,cap200ab=2)
   2021 17   01   01   16779        <NA>  00081  <NA>    12      2        1              0012(filas=1,cap200ab=0) | 12(filas=14,cap200ab=8)
  ```
- **`INTERPRETACIÓN`**
  1. Solo hubo **`13` llaves fusionadas** en los 10 años (`4` en `2016` y `9` en `2021`; `0` en todos los demás años).
  2. Exactamente **`0` fusiones** tienen filas `CAP200AB` (`P204_TIPO` no nulo) en 2 o más variantes de `UA`: en todos los casos observados, una variante con ceros a la izquierda (`0001`, `0012`) correspondía a filas de otros módulos de la misma UA mientras la otra variante (`1`, `12`) contenía los cultivos (o viceversa). Por tanto, `CORR-10` no colisiona productores distintos: **reunifica módulos de la misma UA que antes no hacían join**.

---

## 7. Integridad de Solo Lectura

- **`HECHO`** Verificación posterior en Git y sistema de archivos:
  - `git log --oneline -n 1`: `85ad837 docs: DECISIONES v1.1.1 y diagnosticos de ingesta (4.2-A y 4.2-B)` (sin commits).
  - `git status --short`: `0` archivos rastreados modificados (`R/`, `config/`, `tests/`, `docs/` intactos).
  - Archivos `.duckdb` sin cambios:
    ```text
    ena_v2.duckdb        | 282341376 bytes | 12/2/2026 11:32:11 PM
    ENA_2015_2025.duckdb | 175910912 bytes | 11/22/2026 10:21:33 PM
    ```

---

## 8. Checklist Final

- [x] Control previo aprobado (`git log --oneline -n 1` = `85ad837`).
- [x] Modo estricto de solo lectura (`ena_v2.duckdb` con `read_only = TRUE`, `memory_limit = '3GB'`, `threads = 1`); cero modificaciones en `R/`, `config/`, `tests/`, `docs/`, `data/` o cualquier `.duckdb`.
- [x] Punto 1: `79` columnas × `10` años = `790` celdas comparadas entre CSV y `ena_raw` (`0` diferencias).
- [x] Punto 2: las `14` columnas con `ausente_en` verificadas contra encabezados reales (`FALSE` en todas, `0` no nulos excluidos).
- [x] Punto 3: diferencia entre `v5` (`80`) y `columnas_ingesta.yml` (`79`) auditada (`-3` excluidas: `P104_UM`, `P105`, `P105_N`; `+2` agregadas: `P1206_SUP_1`, `P1206_SUP_2`).
- [x] Punto 4: estructura de `v5b` (`61 × 14`) y origen exacto de las `27` columnas comparadas en 4.2 explicados con listado completo.
- [x] Punto 5: llaves `UA` original vs normalizada comparadas por año (`13` fusiones totales: `4` en 2016 y `9` en 2021; `0` fusiones con `CAP200AB` en 2+ variantes; `5` ejemplos reportados).
- [x] Solo R (reutilizando `R/utils_*.R` y `R/10_ingesta.R`); cero Python, cero `arrow`, sin instalar paquetes, sin commits.
