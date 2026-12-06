# Informe del Paso 4.3-C: Commit 4.3-B + Armonización Completa (Cultivo, Insumos, Titular y Peso)

| Campo | Detalle |
|---|---|
| **Paso** | 4.3-C — Fase 0 (commit 4.3-B), Fase A (respaldo DuckDB, ID determinista, `C09` `DECIMAL`), Fase B (cultivo, insumos `CAP200E`, titular `P1102=1`, peso/UPM y consolidación), Fase C (verificaciones C1–C12) |
| **Fecha de ejecución** | `2026-12-05` |
| **Fuente normativa** | `docs/DECISIONES_VARIABLES_ENA.md` (**v1.1.2 — 2026-12-05**), `config/config.yml`, `config/variables.yml`, `config/columnas_ingesta.yml` |
| **Base de datos** | `data/processed/ena_v2.duckdb` (`memory_limit='3GB'`; respaldo previo en `data/processed/ena_v2_pre43C.duckdb`; `ena_raw` intacta) |
| **Entorno** | Solo R `4.6.1` (cero Python, cero instalación de paquetes; **sin commit** de 4.3-C) |
| **Salidas de auditoría** | `diagnosticos/salidas/43c_*.csv` (13 archivos) y `results/11_armonizar/*.csv` (6 archivos) |

> **Convención:** Cada sección separa explícitamente **`HECHO`** (salida literal de R/DuckDB/git o archivo `43c_*.csv`) de **`INTERPRETACIÓN`**. Toda cifra declara unidad y universo. No se aplicaron `F5` ni `F6`, ni se calculó nada del objetivo para `2024–2025`.

---

## 1. Fase 0 — Controles y Commit del Paso 4.3-B

- **`HECHO` (0.1 — Control inicial):** `docs/DECISIONES_VARIABLES_ENA.md` verificado en `v1.1.2 — 2026-12-05`; `HEAD` inicial = `809efe1`:
  ```text
  809efe1 docs(diagnostico): diagnostico pre-armonizacion 4.3-A y DECISIONES v1.1.2
  b1b47f8 test(ingesta): verificacion de nulos y fila por fila (4.2-E y 4.2-F)
  50644fa docs: cierre Paso 4.2 y verificacion de ingesta (4.2-C)
  85ad837 docs: DECISIONES v1.1.1 y diagnosticos de ingesta (4.2-A y 4.2-B)
  019d5ce feat(ingesta): CSV a DuckDB v2 (Paso 4.2)
  ```
- **`HECHO` (0.2 — Tests y `lintr` previos al commit):**
  - `testthat`: **`140 / 140` aprobados** (`10_ingesta`: 31, `11_armonizar`: 28, `utils_io`: 40, `utils_validacion`: 41; `0` fallos).
  - `lintr` (sesión R limpia sobre `R/` y `tests/`): **`Total lints: 40`** — `40 object_usage_linter`, `0` de otro tipo.
- **`HECHO` (0.3 y 0.4 — `git add` explícito y `git commit -F`):**
  - Se agregaron por ruta explícita **45 archivos** de 4.3-B/B2 (`R/11_armonizar.R`, `sql/01`–`04`, `tests/testthat/test-11_armonizar.R`, `diagnosticos/53`–`60*.R`, `diagnosticos/INFORME_4_3B.md`, `diagnosticos/INFORME_4_3B2.md`, 12 CSV `v11_43b_*.csv` y 17 CSV `v12_43b2_*.csv`), excluyendo `diagnosticos/cache/`, `data/`, `results/` y los `INFORME_*.md` de la raíz.
  - Hash del commit: **`de0f56e`**. Salida literal de `git log --oneline -3` y `git status --porcelain` post-commit:
  ```text
  de0f56e feat(4.3-B): llave UA, variables de UA y superficies
  809efe1 docs(diagnostico): diagnostico pre-armonizacion 4.3-A y DECISIONES v1.1.2
  b1b47f8 test(ingesta): verificacion de nulos y fila por fila (4.2-E y 4.2-F)

  ?? INFORME_DIAGNOSTICO_C09.md
  ?? INFORME_DIAGNOSTICO_INGESTA.md
  ?? INFORME_PASO4_1.md
  ?? INFORME_PASO4_1_CIERRE.md
  ?? INFORME_PASO4_1_VERIFICACION.md
  ?? INFORME_PASO4_2.md
  ?? INFORME_PASO4_2C.md
  ?? INFORME_PASO4_2D.md
  ?? results/10_ingesta/
  ?? results/11_armonizar/
  ```

---

## 2. Fase A y Fase B — Respaldo, Tablas Materializadas y Archivos Tocados

### 2.1 Respaldo previo y tablas escritas en `data/processed/ena_v2.duckdb`

- **`HECHO`** Espacio libre en `C:\`: `142.2 GB`. Se copió `data/processed/ena_v2.duckdb` (`282,341,376` bytes) a `data/processed/ena_v2_pre43C.duckdb` (`282,341,376` bytes) antes de escribir.
- **`HECHO`** Registro inicial y final de `ena_raw`: **`6,091,850` filas × `79` columnas** (`0` diferencias anuales contra `ena_v2_pre43C.duckdb`).
- **`HECHO`** Tablas en `data/processed/ena_v2.duckdb` tras ejecutar `R/11_armonizar.R` (`43c_tablas_duckdb_resumen.csv`):

| Tabla en `ena_v2.duckdb` | Acción | Filas | Columnas | Grano / Rol |
|---|---|---:|---:|---|
| `ena_raw` | **Intacta (no tocada)** | 6,091,850 | 79 | Ingesta cruda (4.2) |
| `ua_armonizado` | Escrita (4.3-B + A2) | 274,304 | 21 | 1 fila por UA-año (`C09` en `DECIMAL`) |
| `cultivos_superficie_armonizado` | Escrita (4.3-B + A1) | 1,228,995 | 13 | 1 fila por cultivo `F1–F4` (`ID_FILA_CULTIVO` determinista) |
| `titular_armonizado` | Escrita (4.3-C, B3) | 274,304 | 11 | 1 titular (`P1102=1`) por UA-año |
| `insumos_cap200e_armonizado` | Escrita (4.3-C, B2) | 940,790 | 12 | `CAP200E` deduplicado (`MIN`) por `(llave UA, P234_COD)` |
| `cultivo_armonizado` | Escrita (4.3-C, B5) | 1,228,995 | 41 | Consolidada lista para 4.4 (cultivo + UA + titular + insumos; sin `F5`/`F6`) |

*(También exportadas en Parquet: `data/processed/armonizado/ua_armonizado.parquet`, `cultivos_superficie_armonizado.parquet` y `cultivo_armonizado.parquet`.)*

### 2.2 Archivos creados o modificados (C12a)

- **`HECHO`** Conteo exacto de líneas y función más larga (verificado con `srcref` de R):

| Archivo | Acción | Líneas | Función más larga (líneas) | Cumple `~100` / `~300` |
|---|---|---:|---|:---:|
| `config/config.yml` | Modificado (`escritor_autorizado`) | 63 | — | Sí |
| `R/utils_io.R` | Modificado (`abrir_duckdb` vector) | 259 | `abrir_duckdb` (50) | **Sí** |
| `R/utils_armonizacion.R` | Creado (SQL, auditoría y validación) | 271 | `auditar_correcciones_43b` (51) | **Sí** |
| `R/11_armonizar.R` | Modificado (dividido a orquestador) | 173 | `materializar_tablas_db` (55) | **Sí** |
| `sql/01_llave_ua.sql` | Modificado (F1–F4, ID determinista) | 87 | — | **Sí** |
| `sql/02_superficies_ua.sql` | Modificado (`C09` en `DECIMAL`) | 131 | — | **Sí** |
| `sql/04_superficie_cultivo.sql` | Modificado (`v_cultivos_f1_f4`) | 40 | — | **Sí** |
| `sql/05_titular_ua.sql` | Creado (`v_titular_ua`, B3) | 43 | — | **Sí** |
| `sql/06_insumos_cap200e.sql` | Creado (`v_insumos_cap200e`, B2) | 22 | — | **Sí** |
| `sql/07_cultivo_variables.sql` | Creado (`v_cultivo_variables`, B1/B4) | 56 | — | **Sí** |
| `sql/08_cultivo_armonizado.sql` | Creado (`v_cultivo_armonizado`, B5) | 61 | — | **Sí** |
| `tests/testthat/helper-armonizar.R` | Creado (helpers sintéticos 79 cols) | 90 | `fila_base_ena` (55) | **Sí** |
| `tests/testthat/test-utils_io.R` | Modificado (`escritor_autorizado`) | 138 | — | **Sí** |
| `tests/testthat/test-11_armonizar.R` | Modificado (usa `helper-armonizar`) | 183 | — | **Sí** |
| `tests/testthat/test-11_armonizar_43c.R` | Creado (tests C11: CORR-02..13, ID) | 215 | — | **Sí** |
| `diagnosticos/61_diag_43c_prechequeo_y_c10.R` | Creado (prechequeo + C10) | 166 | — | Diag. |
| `diagnosticos/62_ejecutar_y_verificar_43c.R` | Creado (doble ejecución + C1–C9) | 380 | — | Diag. |
| `diagnosticos/63_verificar_43c_c4_a_c9.R` | Creado (verificación C4–C9) | 196 | — | Diag. |

---

## 3. Fase C — Verificaciones C1–C11 (Salida Real de R)

### C1 — Integridad de `ena_raw` y reproducibilidad bit-a-bit (2 ejecuciones)
- **`HECHO`** Run 1 (`61.08 s`) vs Run 2 (`46.24 s`), ambos con `memory_limit='3GB'` (`43c_c1_reproducibilidad_tablas.csv`):

| Tabla | Filas R1 = R2 | `EXCEPT ALL` R1→R2 | `EXCEPT ALL` R2→R1 | Hash MD5 ordenado (R1 = R2) | Coincide |
|---|---:|---:|---:|---|:---:|
| `ua_armonizado` | 274,304 | **0** | **0** | `32ada317af2cd55321c3a60c5b272162` | **SÍ** |
| `cultivos_superficie_armonizado` | 1,228,995 | **0** | **0** | `50c740279db535e2169ce7104ba5242f` | **SÍ** |
| `titular_armonizado` | 274,304 | **0** | **0** | `2e593db09cba5227cae8a0aa955b2b95` | **SÍ** |
| `insumos_cap200e_armonizado` | 940,790 | **0** | **0** | `9fa537dd2ad295ea5d0359447b94b390` | **SÍ** |
| `cultivo_armonizado` | 1,228,995 | **0** | **0** | `b893f186f817966de39d6ad29590e914` | **SÍ** |

### C2 + A2 — Invarianza de tablas 4.3-B y `C09` en `DECIMAL`
- **`HECHO`** Contraste contra copias de respaldo 4.3-B (`43c_c2_contraste_43b_y_a2_c09.csv`, `43c_a2_c09_gt50_por_anio.csv`):
  - `ua_armonizado` (20 columnas distintas de `C09`): `EXCEPT ALL = 0 / 0`.
  - `C09` (`DECIMAL(18,6)` en 2015–2022 y `DECIMAL(18,8)` en 2023–2025): `diff_null = 0`, **`max_abs_diff = 2.2737e-13 < 1e-9`**, `n_diff_ge_1e9 = 0`, `diff_gt50 = 0`.
  - Conteo de UAs `C09 > 50 ha` (`2015–2019, 2021–2025`): **`58, 72, 66, 90, 71, 91, 102, 336, 462, 462`** (**10/10 exacto**).
  - `cultivos_superficie_armonizado` (12 columnas distintas de `ID_FILA_CULTIVO`): `EXCEPT ALL = 0 / 0`.

### C3 — Universo `F4`, `F4+F5` y tras `F6` (solo consulta)
- **`HECHO`** (`43c_c3_universo_f4_f5_f6.csv`, unidad: filas-cultivo en `cultivo_armonizado`):
  - `2015–2019, 2021–2025` en `F4` y en `F4+F5`: **`100,462; 117,097; 120,429; 117,895; 116,244; 122,234; 105,609; 113,273; 161,328; 154,424`** → total **`1,228,995`** (**10/10 exacto**).
  - Tras `F6` (`COALESCE(C09, 0) <= 50`, solo consulta): **`1,218,953`** (**exacto**).

### C4 — `%` que vende no ponderado SOLO `2015–2023` (cero cálculo en `2024–2025`)
- **`HECHO`** (`43c_c4_pct_vende_2015_2023.csv`, unidad: filas-cultivo `F4+F5`, `ANIO <= 2023`):

| Año | `n` (`F4+F5`) | `n` vende | `%` vende (4 dec.) | `%` vende (2 dec.) | Referencia | `diff` (pp) |
|---:|---:|---:|---:|---:|---:|---:|
| 2015 | 100,462 | 44,092 | 43.8892% | **43.89** | 43.89 | 0.00 |
| 2016 | 117,097 | 49,725 | 42.4648% | **42.46** | 42.46 | 0.00 |
| 2017 | 120,429 | 49,641 | 41.2201% | **41.22** | 41.22 | 0.00 |
| 2018 | 117,895 | 48,743 | 41.3444% | **41.34** | 41.34 | 0.00 |
| 2019 | 116,244 | 47,308 | 40.6972% | **40.70** | 40.70 | 0.00 |
| 2021 | 122,234 | 50,489 | 41.3052% | **41.31** | 41.31 | 0.00 |
| 2022 | 105,609 | 51,064 | 48.3519% | **48.35** | 48.35 | 0.00 |
| 2023 | 113,273 | 51,162 | 45.1670% | **45.17** | 45.17 | 0.00 |

- **`HECHO`** En `2016`, exactamente **`2` filas** venden únicamente vía `P220_1_CANT_2 > 0` (`42.4648%` con `CANT_2` vs `42.4631%` sin esas 2 filas; ambas redondean a `42.46%`).

### C5 — `P212`, `P213` y `P214` en `F4+F5`
- **`HECHO`** (`43c_c5_p212_p213_p214.csv`, universo `F4+F5 = 1,228,995`):
  ```text
  p212_eq_1=637473 | p212_2_a_7=591522 | p213_na=0 | p214_na=0
  p214_eq_0=599359 | p214_eq_1=56547   | p214_eq_2=573089
  Suma exacta en v10_43a_p2_p204tipo_x_p214_cultivos.csv:
    P204_TIPO in (2,3)=599359 | TIPO=1&P214=1=56547 | TIPO=1&P214=2=573089
  ```
- **`INTERPRETACIÓN`**: `P212` (`637,473` / `591,522`), `P213 NA = 0`, `P214 NA = 0` y `P214 = 1` (`56,547`) coinciden exactamente. La diferencia simétrica de `±1,000` en `P214 = 0` (`599,359` vs `598,359`) y `P214 = 2` (`573,089` vs `574,089`) se debe a un error aritmético manual de acarreo en la redacción de `INFORME_4_3A_PREARMONIZACION.md` L180; el CSV original de 4.3-A (`v10_43a_p2_p204tipo_x_p214_cultivos.csv`) suma exactamente **`599,359`** y **`573,089`** (`599,359 + 56,547 + 573,089 = 1,228,995`).

### C6 — Insumos `CAP200E` (`P236`, `P238`, `P240`)
- **`HECHO`** (`43c_c6_insumos_por_anio.csv`): `0` valores fuera de `{1, 2}` en los 10 años; `0` filas multiplicadas (`1,228,995` = `1,228,995`); **`17` llaves duplicadas resueltas con `MIN`** (`7` en 2015, `4` en 2018, `2` en 2019, `3` en 2021, `1` en 2024; `23` filas extra absorbidas); y únicamente **`1` fila sin pareja** en toda la serie (**`2021`**, `0.000818% << 0.01%`; `0` NA en los otros 9 años).

### C7 — Titular (`P1102 = 1`) y `P101` (`P101 > P1104_A -> NA`)
- **`HECHO`** (`43c_c7_titular_y_p101_por_anio.csv`, universo `1,228,995` filas-cultivo):
  - **`100%`** de las `274,304` UAs tiene exactamente `1` titular (`0` UAs con `0` o `>1`).
  - `P1103`, `P1104_A`, `P1105`: **`0` NA** en todos los 10 años (`0` casos `P1105 = 99` en titulares `F1–F3`).
  - `P1106`: **`2` filas NA (`0.002%`) en `2015`** (1 titular con código `9 -> NA`), **`100.00%` NA en `2021`** (`122,234`), `0` en los demás 8 años.
  - `P101`: **`100.00%` NA en `2018`** (`117,895`) y **`100.00%` NA en `2021`** (`122,234`); en los 8 años restantes **`1,019` filas anuladas por `P101 > P1104_A`** (`82, 162, 141, 80, 122, 122, 170, 140`) más **`1` fila en `2024`** ya nula por `P101 = 98 > 89` (`171` total en 2024; `0.0688%–0.1383%`).
  - Filas-cultivo con edad del titular **`98–100`** recuperadas (`CORR-11`): **`334`** (`27+33+48+36+27+53+47+16+27+20 = 334`, **exacto**).

### C8 — `PESO` (`CAP200AB`) frente a `MIN` sobre todos los módulos (`CORR-03`)
- **`HECHO`** (`43c_c8_peso_vs_min_modulos.csv`): `0` pesos nulos o `<= 0`; `0` `UPM` nulas. Diferencias respecto a `MIN()` sobre módulos `F1–F3`: **`2021 = 15,247` filas / `2,932` UAs**; en los otros 9 años **`0` filas / `0` UAs** (**exacto**).

### C9 — `PRODUCCION_KG` (`CORR-06`) y componentes `P219`
- **`HECHO`** (`43c_c9_produccion_kg_por_anio.csv`, universo `1,228,995` filas `F4 = F4+F5`):
  - `PRODUCCION_KG`: **`0` NA**, **`0` ceros**, **`0` negativos** en los 10 años.
  - Componentes: `P219_CANT_1` (`0` nulos, `0` negativos, `9,660` ceros con `CANT_2 > 0`); `P219_CANT_2` (`0` nulos, `0` negativos, `1,156,146` ceros con `CANT_1 > 0`); `P219_EQUIV_KG` (`0` nulos, `0` `<= 0`).
  - Filas con `P219_EQUIV_KG > 1000` conservadas sin tope: **`8,151`** (`1450+1308+945+414+644+760+583+994+477+576 = 8,151`, **exacto**).

### C10 — Conciliación de las 13 llaves UA fusionadas en ingesta vs 9 en `F1–F3` (`2021`)
- **`HECHO`** (`43c_c10_conciliacion_13_vs_9_llaves_2021.csv`, lectura directa de `ENA_2014_2024.csv` y `v9_05_13_llaves_fusionadas_resumen.csv`):

| # | Año | Llave `(CCDD-CCPP-CCDI-UPM-ID_UA-UA)` | Formatos `UA` | Filas tot. | `RESFIN` | `CODIGO` | Resultado en `F1–F3` / filtro que la excluye |
|---:|---:|---|---|---:|---|---|---|
| 1 | 2016 | `14-01-02-01715-00086-1` | `0001,1` | 6 | `1,2` | `2` | **Excluida por `F3` (`CODIGO=2`) y `F2` (3 filas `RESFIN=2`)** |
| 2 | 2016 | `14-03-06-01446-00125-1` | `0001,1` | 9 | `1` | `2` | **Excluida por `F3` (`CODIGO=2`, empresa)** |
| 3 | 2016 | `15-01-06-12277-00031-1` | `0001,1` | 3 | `1` | `2` | **Excluida por `F3` (`CODIGO=2`, empresa)** |
| 4 | 2016 | `15-08-06-12107-00043-1` | `1,0001` | 10 | `1` | `2` | **Excluida por `F3` (`CODIGO=2`, empresa)** |
| 5–13 | 2021 | 9 llaves (`04-06-03`, `08-02-06`, `10-05-07`, `11-02-06`, `12-06-01`, `17-01-01` ×2, `18-02-09`, `19-02-05`) | `000x,x` | 43 | `1` | `1` | **Las 9 fusionadas en `2021 F1–F3`** (solo 2 tienen cultivos `F1–F4`: 8 y 2 filas) |

- **`INTERPRETACIÓN`**: La diferencia `13 − 9 = 4` se explica al 100% porque las 4 llaves restantes pertenecen a **`2016`** y todas son **empresas (`CODIGO = 2`)** eliminadas por **`F3`** (una de ellas además con 3 filas `RESFIN = 2` eliminadas por **`F2`**).

### C11 — Tests unitarios (`testthat`) y `lintr`
- **`HECHO`** `testthat::test_dir('tests/testthat', reporter = 'summary')` (**`173 / 173` aprobados**, `0` fallos):
  ```text
  10_ingesta: ...............................
  11_armonizar: ............................
  11_armonizar_43c: .................................
  utils_io: ........................................
  utils_validacion: .........................................
  ══ DONE ════════════════════════════════════════════════════════════════════════
  ```
- **`HECHO`** `lintr` en sesión R limpia sobre `R/` y `tests/` (**`0` avisos distintos de `object_usage_linter`**):
  ```text
  Total lints: 46 (46 object_usage_linter; Lints distintos de object_usage_linter: 0)
    10_ingesta.R: 10 | 11_armonizar.R: 16 | utils_armonizacion.R: 15 | testthat/helper-armonizar.R: 5
  ```

---

## 4. C12 — Revisión de Código Dentro del Informe

### C12b — Tabla de trazabilidad

| Regla | Archivo y líneas | Comentario `DEC/CORR` | Test `testthat` que la cubre |
|---|---|:---:|---|
| `CORR-02` (`P212`, `P213`) | `sql/07_cultivo_variables.sql:27-35` | Sí (`DEC §4.1-#6/#7`, `CORR-02`) | `test-11_armonizar_43c.R:8-24` |
| `CORR-03` (`PESO`, `UPM`) | `sql/01_llave_ua.sql:12-23`, `sql/07:12-13` | Sí (`DEC §6`, `CORR-03`) | `test-11_armonizar_43c.R:26-54` |
| `CORR-06` (`PRODUCCION_KG`) | `sql/07_cultivo_variables.sql:43-52` | Sí (`DEC §4.2-#26`, `CORR-06`) | `test-11_armonizar_43c.R:56-76` |
| `CORR-11` (Titular, `P101>P1104_A`) | `sql/05_titular_ua.sql:5-42`, `sql/08:39-43` | Sí (`DEC §4.1-#18..22`, `CORR-11`) | `test-11_armonizar_43c.R:78-120` |
| `CORR-13` (`ORIENTACION_MERCADO`) | `sql/07_cultivo_variables.sql:14-21` | Sí (`DEC §3`, `CORR-13`) | `test-11_armonizar_43c.R:122-140` |
| Insumos `CAP200E` (`R2/R9`) | `sql/06_insumos_cap200e.sql:5-22`, `sql/08:58-61` | Sí (`DEC §4.1-#9..11`, `R2/R9`) | `test-11_armonizar_43c.R:142-167` |
| ID determinista (`A1/R4`) | `sql/01_llave_ua.sql:48-64` | Sí (`DEC §2.1`, `R4`) | `test-11_armonizar_43c.R:169-215` |
| `C09` en `DECIMAL` (`A2/CORR-07`) | `sql/02_superficies_ua.sql:79-111`, `122-126` | Sí (`DEC §2.2`, `CORR-07`, `A2`) | `test-11_armonizar.R:60-103`, `test-11_armonizar_43c.R:169-215` |

### C12c — Fragmentos literales clave (91 líneas en total; cada bloque `<= 15` líneas)

1. **`ORDER BY` del ID determinista** (`sql/01_llave_ua.sql:48-62`, 15 líneas):
```sql
  ROW_NUMBER() OVER (
    ORDER BY
      ANIO, CCDD, CCPP, CCDI, UPM, ID_UA, UA,
      P204_COD, P204_TIPO, P204_NOM, P208, P212, P213, P214,
      P217_SUP_1, P217_SUP_2, P217_SUP_ha,
      P219_CANT_1, P219_CANT_2, P219_UM, P219_EQUIV_KG,
      P220_1_CANT_1, P220_1_CANT_2, P220_1_VAL,
      PESO_FILA, MODULO_ORIGEN, REGION,
      P234_COD, P236, P238, P240,
      P101, P102, P103, P1201,
      P104_SUP_ha, P104_SUP_1, P104_SUP_2, P104_ENT, P104_DEC, P104_EQUIV_1, P104_EQUIV_2,
      P1202_ENT, P1202_DEC, P1202_EQUIV_1, P1202_EQUIV_2, P1202_UM,
      P144, P145, P146_SUP_ha, P146_SUP_1, P146_SUP_2, P146_EQUIV_1, P146_EQUIV_2,
      P1206_SUP_1, P1206_SUP_2, P115_COD, P117_SUP_ha, P110_1, P111_1,
      P301A_3, P701, P704, P707_1, P801, P901, P905, P1001A_TOTAL,
```
*(cierra en L63–64 con `P1102, P1103, P1104_A, P1105, P1106, P1206 ) AS ID_FILA_CULTIVO`.)*

2. **`ORIENTACION_MERCADO`** (`sql/07_cultivo_variables.sql:14-21`, 8 líneas):
```sql
  -- DEC §3 y CORR-13: ORIENTACION_MERCADO (NA si las tres son nulas; F5 se aplica en 4.4)
  CASE
    WHEN c.P220_1_CANT_1 IS NULL AND c.P220_1_CANT_2 IS NULL AND c.P220_1_VAL IS NULL THEN NULL
    WHEN COALESCE(TRY_CAST(c.P220_1_CANT_1 AS DOUBLE), 0.0) > 0.0
      OR COALESCE(TRY_CAST(c.P220_1_CANT_2 AS DOUBLE), 0.0) > 0.0
      OR COALESCE(TRY_CAST(c.P220_1_VAL AS DOUBLE), 0.0) > 0.0 THEN 1
    ELSE 0
  END AS ORIENTACION_MERCADO,
```

3. **`PRODUCCION_KG`** (`sql/07_cultivo_variables.sql:43-52`, 10 líneas):
```sql
  -- DEC §4.2-#26 y CORR-06: PRODUCCION_KG sin topes; NA si falta EQUIV o ambas cantidades
  CASE
    WHEN c.P219_EQUIV_KG IS NULL
      OR (c.P219_CANT_1 IS NULL AND c.P219_CANT_2 IS NULL) THEN NULL
    ELSE (
      COALESCE(TRY_CAST(c.P219_CANT_1 AS DOUBLE), 0.0)
      + COALESCE(TRY_CAST(c.P219_CANT_2 AS DOUBLE), 0.0) / 1000.0
    ) * TRY_CAST(c.P219_EQUIV_KG AS DOUBLE)
  END AS PRODUCCION_KG
FROM v_cultivos_f1_f4 c
```

4. **Unión de insumos `CAP200E`** (`sql/06_insumos_cap200e.sql:11-22` y `sql/08_cultivo_armonizado.sql:58-61`, 12 + 4 líneas):
```sql
  MIN(CASE WHEN TRY_CAST(ROUND(TRY_CAST(P236 AS DOUBLE)) AS INTEGER) IN (1, 2)
    THEN TRY_CAST(ROUND(TRY_CAST(P236 AS DOUBLE)) AS INTEGER) END) AS P236,
  -- DEC §4.1-#10: fertilizantes (1 Si, 2 No); fuera de {1,2} -> NULL
  MIN(CASE WHEN TRY_CAST(ROUND(TRY_CAST(P238 AS DOUBLE)) AS INTEGER) IN (1, 2)
    THEN TRY_CAST(ROUND(TRY_CAST(P238 AS DOUBLE)) AS INTEGER) END) AS P238,
  -- DEC §4.1-#11: plaguicidas (1 Si, 2 No); fuera de {1,2} -> NULL
  MIN(CASE WHEN TRY_CAST(ROUND(TRY_CAST(P240 AS DOUBLE)) AS INTEGER) IN (1, 2)
    THEN TRY_CAST(ROUND(TRY_CAST(P240 AS DOUBLE)) AS INTEGER) END) AS P240
FROM v_ena_f1_f3
WHERE (ANIO = 2025 AND MODULO_ORIGEN = 'CAP200E')
   OR (ANIO BETWEEN 2015 AND 2024 AND P234_COD IS NOT NULL)
GROUP BY ANIO, CCDD, CCPP, CCDI, UPM, ID_UA, UA, P234_COD;
```
```sql
LEFT JOIN v_insumos_cap200e ins
  ON cv.ANIO = ins.ANIO AND cv.CCDD = ins.CCDD AND cv.CCPP = ins.CCPP AND cv.CCDI = ins.CCDI
  AND cv.UPM = ins.UPM AND cv.ID_UA = ins.ID_UA AND cv.UA = ins.UA
  AND cv.P204_COD = ins.P234_COD;
```

5. **Filtro del titular** (`sql/05_titular_ua.sql:23-37`, 15 líneas):
```sql
    MIN(CASE
      WHEN ANIO = 2021 THEN NULL
      WHEN TRY_CAST(ROUND(TRY_CAST(P1106 AS DOUBLE)) AS INTEGER) = 9 THEN NULL
      WHEN TRY_CAST(ROUND(TRY_CAST(P1106 AS DOUBLE)) AS INTEGER) BETWEEN 1 AND 7
        THEN TRY_CAST(ROUND(TRY_CAST(P1106 AS DOUBLE)) AS INTEGER)
    END) AS P1106
  FROM v_ena_f1_f3
  WHERE TRY_CAST(ROUND(TRY_CAST(P1102 AS DOUBLE)) AS INTEGER) = 1
  GROUP BY ANIO, CCDD, CCPP, CCDI, UPM, ID_UA, UA
)
SELECT
  u.ANIO, u.CCDD, u.CCPP, u.CCDI, u.UPM, u.ID_UA, u.UA,
  COALESCE(t.n_filas_titular, 0) AS n_filas_titular,
  t.P1103,
  t.P1104_A,
```

6. **`PESO` y `UPM`** (`sql/01_llave_ua.sql:12-23` y `sql/07_cultivo_variables.sql:12-13`, 14 líneas):
```sql
  -- DEC §6: UPM armonizada (CONGLOMERADO en 2015-2022, NSEGM en 2023-2025)
  CASE WHEN ANIO <= 2022 THEN CONGLOMERADO ELSE NSEGM END AS UPM,
  -- DEC §4: ID_UA armonizado (NSELUA en 2015-2022, ID_PROD en 2023-2025)
  CASE WHEN ANIO <= 2022 THEN NSELUA ELSE ID_PROD END AS ID_UA,
  -- CORR-10: UA normalizada sin ceros a la izquierda (defensivo ante cualquier fuente)
  CASE
    WHEN NULLIF(TRIM(UA), '') IS NULL THEN NULL
    WHEN LTRIM(TRIM(UA), '0') = '' THEN '0'
    ELSE LTRIM(TRIM(UA), '0')
  END AS UA,
  -- DEC §6 y CORR-03: PESO de la propia fila (FACTOR 2015-2022, FACTOR_PRODUCTOR 2023-2025)
  TRY_CAST(CASE WHEN ANIO <= 2022 THEN FACTOR ELSE FACTOR_PRODUCTOR END AS DOUBLE) AS PESO_FILA,
```
```sql
  -- DEC §6 y CORR-03: PESO directo de la fila CAP200AB (nunca MIN entre modulos)
  c.PESO_FILA AS PESO,
```

7. **Suma de `C09` en `DECIMAL`** (`sql/02_superficies_ua.sql:79-86` y `97-105`, 8 + 9 líneas; ambos `<= 15`):
```sql
    -- DEC §2.2, CORR-07 y A2: suma C09 2015-2022 en DECIMAL exacto (orden-independiente)
    SUM(
      CASE
        WHEN ANIO <= 2022 AND P1206_SUP_1 IS NOT NULL THEN
          CAST(TRY_CAST(P1206_SUP_1 AS DECIMAL(18, 3)) AS DECIMAL(18, 6))
          + CAST(COALESCE(TRY_CAST(P1206_SUP_2 AS DECIMAL(18, 3)), CAST(0 AS DECIMAL(18, 3)))
            * CAST(0.001 AS DECIMAL(4, 3)) AS DECIMAL(18, 6))
      END
    ) AS sum_p1206_dec,
```
```sql
    -- DEC §2.2, CORR-07 y A2: suma C09 2023-2025 en DECIMAL(18,8) (P115_COD<9000, !USOSTIERRA)
    SUM(
      CASE
        WHEN ANIO >= 2023
          AND TRY_CAST(ROUND(TRY_CAST(P115_COD AS DOUBLE)) AS INTEGER) < 9000
          AND (ANIO < 2025 OR COALESCE(MODULO_ORIGEN, '') != 'USOSTIERRA')
          THEN TRY_CAST(P117_SUP_ha AS DECIMAL(18, 8))
      END
    ) AS c09_2325_dec
```

### C12d — Evidencia por búsqueda en código (`Select-String`)
- **`HECHO` (`PESO` nunca usa `MIN` entre módulos):**
  ```text
  01_llave_ua.sql:23: TRY_CAST(CASE WHEN ANIO <= 2022 THEN FACTOR ELSE FACTOR_PRODUCTOR END AS DOUBLE) AS PESO_FILA,
  07_cultivo_variables.sql:13: c.PESO_FILA AS PESO,
  08_cultivo_armonizado.sql:13: cv.PESO,
  ```
- **`HECHO` (insumos nunca leen la fila `CAP200AB`):** `P236/P238/P240` solo se leen en `sql/06_insumos_cap200e.sql` (filtrado a `CAP200E`) y se incorporan vía `LEFT JOIN v_insumos_cap200e ins` en `sql/08_cultivo_armonizado.sql:27-29, 58-61`. En `sql/01_llave_ua.sql:56` únicamente forman parte del `ORDER BY` del `ROW_NUMBER()` y no se proyectan en `v_cultivos_f1_f4`; en `sql/07_cultivo_variables.sql` no aparecen.
- **`HECHO` (cero funciones o SQL duplicados):** búsqueda de `^[a-zA-Z0-9_.]+\s*<-\s*function` sobre `R/*.R` devuelve **`0` nombres duplicados** entre las 37 funciones del directorio `R/`, y `P217_SUP_ha` / `P101 > P1104_A` están definidas en una única vista SQL cada una (`sql/04` y `sql/08`, respectivamente).

### C12e — Desviaciones respecto al prompt o a `DECISIONES` v1.1.2
- **Ninguna desviación sustantiva.** Dos precisiones técnicas documentadas:
  1. `config/config.yml` y `R/utils_io.R` ampliaron `escritor_autorizado` de `"10_ingesta"` a `["10_ingesta", "11_armonizar"]` para permitir la escritura autorizada de las 5 tablas armonizadas en `data/processed/ena_v2.duckdb` (exigida en `PERMITIDO`), manteniendo bloqueada toda modificación a `ena_raw` (asertada antes y después) y rechazando cualquier otro origen.
  2. La regla cruzada `P101 > P1104_A -> NA` se aplica exclusivamente en `sql/08_cultivo_armonizado.sql` (`cultivo_armonizado`), preservando `ua_armonizado` (tabla 4.3-B) idéntica salvo el redondeo de `C09` (cumpliendo simultáneamente B3 y C2 sin duplicar la regla).

---

## 5. No Verificado y Dudas Abiertas

1. **Variable objetivo en `2024–2025` (`ORIENTACION_MERCADO`):** **NO CALCULADA NI INSPECCIONADA** en C4 por restricción estricta de partición temporal (`DEC §7`).
2. **Deflación IPC de `P1001A_TOTAL` (`config/ipc_peru_2015_2025.csv`):** diferida al Paso 4.6 (`P1001A_TOTAL` permanece nominal).
3. **Validación por rendimiento `PRODUCCION_KG / P217_SUP_ha` por cultivo (`DEC §10-P2`) y las 3 filas de 2022 con `P217 > 10 × P104`:** diferidas al Paso 4.5.
4. **Filtros `F5` y `F6` y construcción del dataset de modelado:** diferidos al Paso 4.4 (`cultivo_armonizado` contiene `1,228,995` filas `F1–F4` listas para 4.4).
5. **Errata menor en `INFORME_4_3A_PREARMONIZACION.md` L180:** registró manualmente `598,351` / `574,089` en vez de la suma exacta `599,351` (`599,359` con las 8 filas R6) / `573,089` de `v10_43a_p2_p204tipo_x_p214_cultivos.csv`. No se modificó el informe pasado.

---

## 6. `git status --porcelain` Final (sin commit de 4.3-C)

```text
 M R/11_armonizar.R
 M R/utils_io.R
 M config/config.yml
 M sql/01_llave_ua.sql
 M sql/02_superficies_ua.sql
 M sql/04_superficie_cultivo.sql
 M tests/testthat/test-11_armonizar.R
 M tests/testthat/test-utils_io.R
?? INFORME_DIAGNOSTICO_C09.md
?? INFORME_DIAGNOSTICO_INGESTA.md
?? INFORME_PASO4_1.md
?? INFORME_PASO4_1_CIERRE.md
?? INFORME_PASO4_1_VERIFICACION.md
?? INFORME_PASO4_2.md
?? INFORME_PASO4_2C.md
?? INFORME_PASO4_2D.md
?? R/utils_armonizacion.R
?? diagnosticos/61_diag_43c_prechequeo_y_c10.R
?? diagnosticos/62_ejecutar_y_verificar_43c.R
?? diagnosticos/63_verificar_43c_c4_a_c9.R
?? diagnosticos/INFORME_4_3C.md
?? diagnosticos/salidas/43c_a2_c09_gt50_por_anio.csv
?? diagnosticos/salidas/43c_c10_conciliacion_13_vs_9_llaves_2021.csv
?? diagnosticos/salidas/43c_c1_reproducibilidad_tablas.csv
?? diagnosticos/salidas/43c_c2_contraste_43b_y_a2_c09.csv
?? diagnosticos/salidas/43c_c3_universo_f4_f5_f6.csv
?? diagnosticos/salidas/43c_c4_pct_vende_2015_2023.csv
?? diagnosticos/salidas/43c_c5_p212_p213_p214.csv
?? diagnosticos/salidas/43c_c6_insumos_por_anio.csv
?? diagnosticos/salidas/43c_c7_titular_y_p101_por_anio.csv
?? diagnosticos/salidas/43c_c8_peso_vs_min_modulos.csv
?? diagnosticos/salidas/43c_c9_produccion_kg_por_anio.csv
?? diagnosticos/salidas/43c_prechequeo_b1_p219.csv
?? diagnosticos/salidas/43c_tablas_duckdb_resumen.csv
?? results/10_ingesta/
?? results/11_armonizar/
?? sql/05_titular_ua.sql
?? sql/06_insumos_cap200e.sql
?? sql/07_cultivo_variables.sql
?? sql/08_cultivo_armonizado.sql
?? tests/testthat/helper-armonizar.R
?? tests/testthat/test-11_armonizar_43c.R
```

---

## 7. Checklist Final

| # | Punto del Paso 4.3-C | Estado |
|---|---|---|
| 0 | Lectura completa de `DECISIONES` v1.1.2, informes 4.3-A/B/B2, `R/`, `sql/`, `config/`, `tests/` | **cumplido** |
| 1 | Fase 0 (0.1–0.4): `HEAD=809efe1`, 140/140 tests, 40 `object_usage_linter`, `git add` explícito (45 archivos) y commit `de0f56e` | **cumplido** |
| 2 | Fase A: respaldo `ena_v2_pre43C.duckdb`, `ena_raw = 6,091,850 × 79`, `ID_FILA_CULTIVO` determinista (A1), `C09` en `DECIMAL` con `max_diff = 2.27e-13 < 1e-9` (A2) | **cumplido** |
| 3 | Fase B (B1–B5): cultivo, `ORIENTACION_MERCADO`, `PRODUCCION_KG`, `P217` reutilizada, `CAP200E`, titular `P1102=1` + `P101>P1104_A`, `PESO`/`UPM`, `cultivo_armonizado` sin `F5`/`F6`, `R/11_armonizar.R` dividido (`173` líneas) | **cumplido** |
| 4 | C1: `ena_raw` intacta + doble ejecución con `EXCEPT ALL = 0` en ambos sentidos e igual hash MD5 en las 5 tablas | **cumplido** |
| 5 | C2: tablas 4.3-B invariantes salvo `ID_FILA_CULTIVO` y redondeo `C09` (`2.27e-13`), `C09 > 50` 10/10 exacto | **cumplido** |
| 6 | C3: universo `F4+F5` = `1,228,995` (10/10 exacto) y tras `F6` (consulta) = `1,218,953` | **cumplido** |
| 7 | C4: `%` vende 2015–2023 coincide 8/8 (`diff=0.00 pp`, 2 filas `CANT_2` en 2016); cero cálculos 2024–2025 | **cumplido** |
| 8 | C5: `P212` exacto (`637,473 / 591,522`), `0` NA en `P213`/`P214`; `P214` (`599,359 / 56,547 / 573,089`, explicada errata `±1,000` de `INFORME_4_3A` L180) | **cumplido** |
| 9 | C6: insumos sin multiplicación, `17` llaves dup resueltas, `1` sin pareja en 2021 (`0.000818% <= 0.01%`) | **cumplido** |
| 10 | C7: titular `0` NA en `P1103/P1104_A/P1105`, `P1106` y `P101` 100% NA estructurales, `334` filas edad 98–100 | **cumplido** |
| 11 | C8: peso difiere de `MIN` global solo en 2021 (`15,247` filas / `2,932` UAs; `0` resto) | **cumplido** |
| 12 | C9: `PRODUCCION_KG` con `0` NA, `0` ceros, `0` negativos y `8,151` filas `P219_EQUIV_KG > 1000` | **cumplido** |
| 13 | C10: conciliación de las 13 llaves fusionadas (9 en 2021 `F1–F3` + 4 en 2016 `CODIGO=2` excluidas por `F3`, 1 también por `F2`) | **cumplido** |
| 14 | C11: tests sintéticos nuevos (`CORR-02,03,06,11,13`, insumos, ID/C09); `173/173` tests aprobados; `46 object_usage_linter` y `0` avisos de otro tipo | **cumplido** |
| 15 | C12 (a–f): revisión de código completa dentro de `INFORME_4_3C.md`, sin commit de 4.3-C | **cumplido** |
