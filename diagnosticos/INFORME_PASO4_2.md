# Informe Paso 4.2-B: Ingesta Fiel de CSV Crudos a DuckDB v2 (`R/10_ingesta.R`)

- **Proyecto:** Ciencia de Datos – Encuesta Nacional Agropecuaria (ENA Perú 2015–2025)
- **Fecha de ejecución:** `2026-12-02`
- **Herramientas utilizadas:** R `4.6.1` (`DuckDB 2.0.0`, `DBI`, `yaml`, `checkmate`, `pointblank`, `testthat`, `lintr`, `here`, `fs`, `tibble`, `withr`) y `git` (cero Python, cero `arrow`, cero paquetes instalados)
- **Documento normativo:** `docs/DECISIONES_VARIABLES_ENA.md` (`v1.1.1 — 2026-12-02`)
- **Commits creados (verificados con `git log --oneline -n 4`):**
  - **Commit 1:** `019d5ce` — `feat(ingesta): CSV a DuckDB v2 (Paso 4.2)`
  - **Commit 2:** `85ad837` — `docs: DECISIONES v1.1.1 y diagnosticos de ingesta (4.2-A y 4.2-B)`

> **Convención de rigor:** Cada afirmación está etiquetada como **`HECHO`** (respaldada por salida real de R, sistema de archivos o `git`) o **`INTERPRETACIÓN`** (observación técnica derivada).

---

## 1. Controles Previos (Antes de Actuar)

- **`HECHO`** Los 5 controles previos se aprobaron sin incidentes:
  1. `git log --oneline -n 1`: `c5e8593 feat(base): config y utils (Paso 4.1)`.
  2. `git status --short`: únicamente `M docs/CONTEXTO_PROYECTO_ENA.md`, `M docs/DECISIONES_VARIABLES_ENA.md` y archivos sin seguimiento de `INFORME_*.md` y `diagnosticos/`.
  3. `docs/DECISIONES_VARIABLES_ENA.md` línea 6: `| **Versión** | 1.1.1 — 2026-12-02 |`.
  4. `data/raw/ENA_2014_2024.csv` (`True`) y `data/raw/ENA_2025_consolidado.csv` (`True`).
  5. `diagnosticos/salidas/v5b_conteos_no_nulos_por_anio.csv` (`True`).

---

## 2. Archivos Creados / Modificados y Aviso de `config/config.yml`

- **`HECHO`** **Aviso explícito de cambio en `config/config.yml` (Diseño D):** `rutas.duckdb` apuntaba a `data/processed/ENA_2015_2025.duckdb`, por lo que se cambió **únicamente esa línea** a `data/processed/ena_v2.duckdb` para no tocar el `.duckdb` viejo:
  ```diff
  -  duckdb: "data/processed/ENA_2015_2025.duckdb"
  +  duckdb: "data/processed/ena_v2.duckdb"
  ```
- **`HECHO`** Archivos creados/modificados del pipeline:

| Archivo | Líneas | Máx. car./línea | Máx. líneas/función | Rol |
|---|---:|---:|---:|---|
| `config/columnas_ingesta.yml` | 262 | 116 | — | Esquema fijo de **79 columnas** (`65` en ambos CSV, `13` con `ausente_en: "2025"`, `1` con `ausente_en: "2014_2024"`), cada una con `decision`. Excluye `P1215A_1`, `P105`, `P105_N`, `P104_UM`, `P1227` y `P1202_*` de 2025. |
| `R/10_ingesta.R` | 225 | 100 | 72 | Solo funciones (sin ejecución al hacer `source`). `ejecutar_ingesta()` valida encabezados vs `ausente_en`, lee con `delim=','`, `quote='"'`, `escape='"'`, `all_varchar=true`, `compression='gzip'` (por cabecera mágica `1f 8b`), aplica `NULLIF(TRIM(...), '')`, `ANIO` entero en `2015:2019, 2021:2025`, `UA` normalizada sin ceros a la izquierda (`CORR-10`), `NULL` en ausentes y cero `COALESCE` (`CORR-04/05`). Usa `abrir_duckdb(origen = "10_ingesta")`. |
| `tests/testthat/test-10_ingesta.R` | 157 | 95 | — | Pruebas sintéticas en `tempdir()` cubriendo los 7 escenarios solicitados + verificación de `columnas_ingesta.yml`. |
| `config/config.yml` | 63 | 91 | — | Solo 1 línea modificada (`rutas.duckdb` → `data/processed/ena_v2.duckdb`). |

---

## 3. Ejecución Real y Validaciones (Puntos 1 a 8 — Salidas Reales de R)

### 3.1 Ejecución real de `ejecutar_ingesta()` (Punto 1)
- **`HECHO`** Salida real (corrió con `memory_limit='3GB'` y `threads=4` de `config.yml`, sin errores de memoria):
  ```text
  === 1. EJECUCION REAL DE ejecutar_ingesta() ===
  Config: duckdb=data/processed/ena_v2.duckdb | memory_limit=3GB | threads=4
  Ingesta completada en 34.97 s | n_filas=6091850 | n_columnas=79 | ruta_db=C:/Users/pc/Downloads/data_science/Data_Science_/data/processed/ena_v2.duckdb
  ```

### 3.2 Filas por `ANIO` (Punto 2)
- **`HECHO`** Salida real (guardada en `results/10_ingesta/tablas/tab_10_01_filas_por_anio.csv`):
  ```text
  === 2. FILAS POR ANIO ===
   ANIO n_esperado n_filas diferencia
   2015     251795  251795          0
   2016     281677  281677          0
   2017     284751  284751          0
   2018     368718  368718          0
   2019     366615  366615          0
   2021     374116  374116          0
   2022     291667  291667          0
   2023     582748  582748          0
   2024     844549  844549          0
   2025    2445214 2445214          0
  Total filas ena_raw: 6091850 (esperado: 6091850) | Diferencias: 0
  ```

### 3.3 Conteo de no nulos por columna × año vs `v5b_conteos_no_nulos_por_anio.csv` (Punto 3)
- **`HECHO`** Salida real (tabla completa de las 79 columnas guardada en `results/10_ingesta/tablas/tab_10_02_no_nulos_por_columna_anio.csv`):
  ```text
  === 3. CONTEO NO NULOS POR COLUMNA x ANIO vs v5b ===
  Columnas comunes comparadas: 27 | Celdas comparadas: 270 | Diferencias encontradas: 0
  ```

### 3.4 `MODULO_ORIGEN` (Punto 4)
- **`HECHO`** Salida real:
  ```text
  === 4. MODULO_ORIGEN ===
  No nulos en 2015-2024: 0
  Valores distintos en 2025: 30
  CAP200AB = 158747 | CAP200A = 118589
  ```

### 3.5 Normalización de `UA` (Punto 5 — `CORR-10`)
- **`HECHO`** Salida real:
  ```text
  === 5. VALIDACION NORMALIZACION UA ===
  Filas en ena_raw con ceros a la izquierda (salvo '0'): 0
   ANIO n_filas n_cambiadas
   2015  251795      250887
   2016  281677          37
   2017  284751           0
   2018  368718           0
   2019  366615           0
   2021  374116        9520
   2022  291667           0
   2023  582748      560637
   2024  844549      814014
   2025 2445214     2343366
  Total filas con UA normalizada (cambiadas): 3978461
  ```
- **`INTERPRETACIÓN`** Se confirma exactamente las `9,520` filas con ceros a la izquierda en `2021` (así como la normalización sistemática en `2015`, `2016` y `2023–2025`), dejando `0` registros residuales con ceros a la izquierda en `ena_raw`.

### 3.6 Columnas, tamaño en disco, tablas guardadas e integridad (Puntos 6, 7 y 8)
- **`HECHO`** Salida real:
  ```text
  === 6. COLUMNAS Y TAMANO EN DISCO ===
  Columnas ena_raw: 79 (YAML: 79) | Coinciden nombres y orden: TRUE
  Nuevo DuckDB (data/processed/ena_v2.duckdb): 282341376 bytes (269.26 MB)

  === 7. TABLAS GUARDADAS ===
  C:/Users/pc/Downloads/data_science/Data_Science_/results/10_ingesta/tablas/tab_10_01_filas_por_anio.csv
  C:/Users/pc/Downloads/data_science/Data_Science_/results/10_ingesta/tablas/tab_10_02_no_nulos_por_columna_anio.csv

  === 8. INTEGRIDAD DUCKDB VIEJO Y DATA/RAW ===
                               archivo       bytes                      mtime
   data/processed/ENA_2015_2025.duckdb   175910912  2026-11-22 22:21:33.16931
            data/raw/ENA_2014_2024.csv 12595433011 2026-11-14 15:21:25.326374
     data/raw/ENA_2025_consolidado.csv    77754926 2026-11-14 15:34:16.613457
  ```

---

## 4. Calidad: `testthat` y `lintr` (Salida Real de R)

- **`HECHO`** Salida real (`81` pruebas anteriores + `31` pruebas nuevas de `10_ingesta` = `112` PASS, `0` FAIL, `0` avisos de `lintr`):
  ```text
  === 9. TESTTHAT Y LINTR FINAL ===
  ✔ | F W  S  OK | Context

  ✔ |         31 | 10_ingesta
  ✔ |         40 | utils_io
  ✔ |         41 | utils_validacion [5.5s]

  ══ Results ═════════════════════════════════════════════════════════════════════
  Duration: 6.3 s

  [ FAIL 0 | WARN 0 | SKIP 0 | PASS 112 ]
  TESTTHAT -> FAIL: 0 | WARN: 0 | SKIP: 0 | PASS: 112
  ℹ No lints found.
  LINTR R/ avisos: 0
  ℹ No lints found.
  LINTR tests/testthat/ avisos: 0
  ```

---

## 5. Commits Creados (Copiados de `git log --oneline -n 4` y `git show --stat`)

- **`HECHO`** Salida literal de `git log --oneline -n 4`:
  ```text
  85ad837 docs: DECISIONES v1.1.1 y diagnosticos de ingesta (4.2-A y 4.2-B)
  019d5ce feat(ingesta): CSV a DuckDB v2 (Paso 4.2)
  c5e8593 feat(base): config y utils (Paso 4.1)
  cc8f2e9 docs: actualizar contexto (Paso 3 cerrado)
  ```
- **`HECHO`** Salida literal de `git show --stat --oneline` de cada commit:
  ```text
  --- COMMIT 1 ---
  019d5ce feat(ingesta): CSV a DuckDB v2 (Paso 4.2)
   R/10_ingesta.R                   | 225 +++++++++++++++++++++++++++++++++
   config/columnas_ingesta.yml      | 262 +++++++++++++++++++++++++++++++++++++++
   config/config.yml                |   2 +-
   tests/testthat/test-10_ingesta.R | 157 +++++++++++++++++++++++
   4 files changed, 645 insertions(+), 1 deletion(-)

  --- COMMIT 2 ---
  85ad837 docs: DECISIONES v1.1.1 y diagnosticos de ingesta (4.2-A y 4.2-B)
   diagnosticos/40_diag_ingesta.R                     | 265 +++++++++++++++++++++
   diagnosticos/41_diag_columnas_c09.R                | 261 ++++++++++++++++++++
   .../salidas/v5_ingesta_faltantes_candidatas.csv    |  14 ++
   diagnosticos/salidas/v5_ingesta_filas_por_anio.csv |  12 +
   .../salidas/v5_ingesta_matriz_columnas.csv         |  81 +++++++
   .../salidas/v5_ingesta_modulo_origen_2025.csv      |  31 +++
   .../salidas/v5b_conteos_no_nulos_por_anio.csv      |  62 +++++
   diagnosticos/salidas/v5b_prefijos_encabezados.csv  |  56 +++++
   .../salidas/v5b_top10_p1206_2022_2023_2025.csv     |  25 ++
   docs/CONTEXTO_PROYECTO_ENA.md                      |  33 +--
   docs/DECISIONES_VARIABLES_ENA.md                   |  14 +-
   11 files changed, 834 insertions(+), 20 deletions(-)
  ```
- **`HECHO`** `git status --short` posterior a ambos commits (excluidos `INFORME_*.md`, `results/` y `data/processed/ena_v2.duckdb` ignorado por `.gitignore`):
  ```text
  ?? INFORME_DIAGNOSTICO_C09.md
  ?? INFORME_DIAGNOSTICO_INGESTA.md
  ?? INFORME_PASO4_1.md
  ?? INFORME_PASO4_1_CIERRE.md
  ?? INFORME_PASO4_1_VERIFICACION.md
  ?? results/10_ingesta/
  ```

---

## 6. Checklist Final

- [x] Controles previos aprobados (`c5e8593`, `DECISIONES v1.1.1`, CSV crudos y `v5b_conteos_no_nulos_por_anio.csv`).
- [x] `config/columnas_ingesta.yml` creado con exactamente `79` columnas, `ausente_en` (`13` en `"2025"`, `1` en `"2014_2024"`) y `decision`; excluidas prohibidas verificadas (`0`).
- [x] `config/config.yml`: actualizada únicamente la clave `rutas.duckdb` a `data/processed/ena_v2.duckdb` (avisado explícitamente).
- [x] `R/10_ingesta.R` (`225` líneas, máx. `72` líneas/función): solo funciones, sin ejecución al `source()`, lectura explícita `delim=',', quote='"', escape='"'`, `compression='gzip'`, sin `COALESCE`, idempotente, con `abrir_duckdb(origen = "10_ingesta")`.
- [x] Ejecución real completada en `34.97 s` (`memory_limit='3GB'`, `threads=4`): `6,091,850` filas, `79` columnas, `269.26 MB` (`data/processed/ena_v2.duckdb`).
- [x] Validaciones 2–8 aprobadas con `0` diferencias (`10` años exactos, `270/270` celdas vs `v5b`, `MODULO_ORIGEN` `30` valores en 2025 / `0` no nulos en 2015–2024, `UA` con `0` ceros a la izquierda residuales y `9,520` en 2021, tablas guardadas en `results/10_ingesta/tablas/`, `.duckdb` viejo y `data/raw/` intactos).
- [x] `testthat::test_dir("tests/testthat")`: `PASS 112 | FAIL 0 | WARN 0 | SKIP 0`; `lintr::lint_dir("R")` y `lintr::lint_dir("tests/testthat")`: `0` avisos.
- [x] Dos commits separados con `git commit -F` (`019d5ce` y `85ad837`), excluyendo `INFORME_*.md`, `results/` y `cache/`, verificados con `git log --oneline -n 4` y `git show --stat`.
- [x] Solo R; cero Python, cero `arrow`, sin instalar paquetes, sin modificar `docs/`, `legacy/`, `data/raw/`, `.duckdb` viejo, `renv.lock` ni `config/variables.yml`.
