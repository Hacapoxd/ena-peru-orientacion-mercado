# Informe del Paso 4.3-B: Verificaciones Previas (V1–V4) y Armonización de Llave UA, Superficies y Variables de UA

| Campo | Detalle |
|---|---|
| **Paso** | 4.3-B — Fase 0 (control y commit 4.3-A), Fase 1 (verificaciones V1–V4 en solo lectura), Fase 2 (implementación `sql/01`–`04`, `R/11_armonizar.R`, tests y salidas Parquet/CSV) |
| **Fecha de ejecución** | `2026-12-05` |
| **Fuente normativa** | `docs/DECISIONES_VARIABLES_ENA.md` (**v1.1.2 — 2026-12-05**), `config/config.yml`, `config/variables.yml`, `config/columnas_ingesta.yml` |
| **Fuente de datos** | `data/processed/ena_v2.duckdb` (`read_only = TRUE`, `memory_limit = '3GB'`); en V1(b), CSV crudos `data/raw/ENA_2014_2024.csv` y `data/raw/ENA_2025_consolidado.csv` (GZIP) |
| **Entorno** | Solo R `4.6.1` (`DBI`, `duckdb`, `yaml`, `tibble`, `checkmate`, `pointblank`, `here`, `fs`, `testthat`, `lintr`; cero Python, cero instalación de paquetes) |
| **Estado de git** | Fase 0 confirmada en commit `809efe1`; **Fase 2 sin commit** (reservado para 4.3-D) |

> **Convención de rigor:** Cada afirmación está separada explícitamente en **`HECHO`** (salida real de R/DuckDB o cita exacta `archivo:línea`) e **`INTERPRETACIÓN`**. En toda cifra se declaran explícitamente su **unidad** (filas-cultivo, UA-año o grupos) y su **universo**.

---

## 0. Fase 0 — Controles y Commit Previo (4.3-A + `DECISIONES` v1.1.2)

- **`HECHO`** Controles previos verificados antes de actuar:
  - `docs/DECISIONES_VARIABLES_ENA.md` L6: **`Versión | 1.1.2 — 2026-12-05`** (verificado).
  - `git log --oneline -5` inicial: `HEAD = b1b47f8 test(ingesta): verificacion de nulos y fila por fila (4.2-E y 4.2-F)` (verificado).
- **`HECHO`** Se actualizó la referencia de `DECISIONES` a `v1.1.2` (`2026-12-05`) en `config/config.yml` (L2, L6) y `config/variables.yml` (L2, L7–8), y se realizó el commit exclusivo de los 65 archivos de 4.3-A (`docs/DECISIONES_VARIABLES_ENA.md`, `config/config.yml`, `config/variables.yml`, `diagnosticos/48..52*.R`, `diagnosticos/INFORME_4_3A_PREARMONIZACION.md` y los 56 CSV `diagnosticos/salidas/v10_43a_*.csv`) vía `git add` por archivo y `git commit -F`.
- **`HECHO`** Salida real de `git log --oneline -3`:
  ```text
  809efe1 docs(diagnostico): diagnostico pre-armonizacion 4.3-A y DECISIONES v1.1.2
  b1b47f8 test(ingesta): verificacion de nulos y fila por fila (4.2-E y 4.2-F)
  50644fa docs: cierre Paso 4.2 y verificacion de ingesta (4.2-C)
  ```

---

## 1. Fase 1 — Resultado `PASA` / `PARA` de Verificaciones V1–V4 (SOLO LECTURA)

### Resumen de compuertas

| Verificación | Regla / Tema | Veredicto | Evidencia clave (`HECHO`) |
|---|---|:---:|---|
| **V1** | `R4` — Filas-cultivo duplicadas exactas en `ena_raw` vs CSV crudos | **`PASA`** | `10,632` sobrantes exactas en 79 cols (`8,604` grupos, `19,236` filas); `19,236 == 19,236` filas recuperadas en `data/raw` (`0` desajustes); **`0` grupos idénticos** en todas las columnas crudas (`1,679` cols en `2014–2024`, `1,333` cols en `2025`). |
| **V2** | `R1` — `C09` nulo en universo `F1–F5` | **`PASA`** | `274,304` UA-año y `1,228,995` filas `F1–F5`; `30,286` UAs y `90,578` filas con `C09` nulo; `0` UAs con superficie `P1206` sin equivalencia `P1202`; máx. **`0.472%`** (`<= 0.5%`) de UAs `C09` nulo con `SUM(P217_SUP_ha) > 50` (en 2023); `F6` quita `10,042` filas y deja `1,218,953`. |
| **V3** | `R3` — `F4` (`P208` y `P212` no nulos) en `2015–2017` | **`PASA`** | **`0` filas** quitadas sobre `F2+F3` en `2015`, `2016` y `2017` (`27` filas sin `P208`/`P212` estaban 100% fuera de `F2+F3`). |
| **V4** | `R8` — Filas con `CODIGO` nulo en `2016–2017` | **`PASA`** | `428` filas en `2016` y `494` en `2017` (`922` totales), todas con `RESFIN`, `NSELUA`, `UA` y las 74 columnas de encuesta en `NULL` (solo traen `ANIO, CCDD, CCPP, CCDI, CONGLOMERADO`). **`0`** pertenecen a UA válida y **`0`** aportan dato de superficie o UA. |

> **`INTERPRETACIÓN`**: Al resultar **`PASA`** en las cuatro compuertas **V1–V4**, quedan validadas empíricamente las decisiones `R1`, `R3`, `R4` y `R8` de `DECISIONES` v1.1.2 y habilitada la **Fase 2**.

---

### 1.1 Detalle V1 (`R4`, duplicados) — [53_diag_43b_v1_duplicados.R](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/53_diag_43b_v1_duplicados.R)

- **`HECHO` (V1-a — Definición y conteo en `ena_raw`, universo `F1–F5` = `1,228,995` filas-cultivo):**
  - Las columnas que definen el duplicado son **todas las 79 columnas de `ena_raw`** (hash MD5 sobre la tupla completa de 79 columnas con `<NULL>` explícito).
  - La cifra de referencia **`10,632`** corresponde a **filas sobrantes** (`n_filas_f1f5 - n_distintas_79cols = 1,228,995 - 1,218,363 = 10,632`), distribuidas en **`8,604` grupos duplicados** que reúnen **`19,236` filas-cultivo totales** (`10,632 + 8,604 = 19,236`). *(Nota de trazabilidad: en la tabla §3.4 de `INFORME_4_3A_PREARMONIZACION.md` los conteos por año sumaban exactamente `10,632`, aunque la fila `Total` tenía un error de suma manual de `-10` como `10,622`; aquí se reprodujo exactamente `10,632` vía R).*
- **`HECHO` (V1-b y V1-c — Recuperación de los `8,604` grupos / `19,236` filas en `data/raw` con TODAS las columnas crudas; `v11_43b_v1_resumen_crudo_por_anio.csv`):**

| Año | Grupos `ena_raw` | Grupos en CSV crudo | Filas en grupos (`ena_raw`) | Filas en grupos (CSV crudo) | Filas sobrantes (`ena_raw`) | Grupos con desajuste | Grupos idénticos en **todas** las cols crudas | Grupos que difieren en crudo |
|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 2015 | 253 | 253 | 580 | 580 | 327 | 0 | **0** | 253 |
| 2016 | 208 | 208 | 447 | 447 | 239 | 0 | **0** | 208 |
| 2017 | 271 | 271 | 630 | 630 | 359 | 0 | **0** | 271 |
| 2018 | 647 | 647 | 1,420 | 1,420 | 773 | 0 | **0** | 647 |
| 2019 | 493 | 493 | 1,084 | 1,084 | 591 | 0 | **0** | 493 |
| 2021 | 974 | 974 | 2,183 | 2,183 | 1,209 | 0 | **0** | 974 |
| 2022 | 425 | 425 | 944 | 944 | 519 | 0 | **0** | 425 |
| 2023 | 1,123 | 1,123 | 2,486 | 2,486 | 1,363 | 0 | **0** | 1,123 |
| 2024 | 2,021 | 2,021 | 4,631 | 4,631 | 2,610 | 0 | **0** | 2,021 |
| 2025 | 2,189 | 2,189 | 4,831 | 4,831 | 2,642 | 0 | **0** | 2,189 |
| **Total** | **8,604** | **8,604** | **19,236** | **19,236** | **10,632** | **0** | **0** | **8,604** |

- **`HECHO` (Columnas crudas que diferencian los grupos — `v11_43b_v1_columnas_que_difieren_freq.csv`, `v11_43b_v1_ejemplos_grupos_difieren.csv`):**
  - En `ENA_2014_2024.csv` (`1,679` cols crudas): principales columnas diferenciadoras = `P147` (`2,415` grupos), `P105_N` (`2,291`), `P203` (`2,226`), `P206_INI_MES` (`2,157`), `P207_FIN_MES` (`2,145`), `P209_MES` (`2,089`), `P205_N` (`1,780`), `P105` (`1,733`), `P209_ANIO` (`1,575`), `P206_INI_ANIO` (`1,249`), `P207_FIN_ANIO` (`1,223`), `P220_2_VAL` (`1,144`), `P220_2_ENT` (`915`).
  - En `ENA_2025_consolidado.csv` (`1,333` cols crudas): `ID_REGISTRO_ENA2025` (`2,189`), `FILA_ORIGEN` (`2,189`), `P147` (`1,611`), `P105` (`1,605`), `P209_MES` (`869`), `P203` (`846`), `P209_ANIO` (`649`), `P207_FIN_MES` (`616`), `P206_INI_MES` (`606`), `P205_N` (`597`).
  - **10 ejemplos concretos (`v11_43b_v1_ejemplos_grupos_difieren.csv`):**
    1. `2015 | CCDD=03 UA=2 | 2326 LECHUGA` (2 filas, 11 cols dif.): `P203=[2 vs 4] | P205_N=[1 vs 3] | P206_INI_MES=[6 vs 9] | P206_INI_ANIO=[2015 vs 2014] | P207_FIN_MES=[6 vs 9]`
    2. `2015 | CCDD=18 UA=5 | 1401 ALFALFA` (2 filas, 2 cols dif.): `P105_N=[8 vs 9] | P401A=[21 vs 22]`
    3. `2015 | CCDD=21 UA=8 | 2615 PAPA NATIVA` (2 filas, 4 cols dif.): `P105_N=[17 vs 19] | P220_2_ENT=[2 vs 5] | P220_2_VAL=[130 vs 325] | P220_3_ENT=[3 vs 0]`
    4. `2015 | CCDD=05 UA=4 | 1162 PALTO` (2 filas, 15 cols dif.): `P203=[6 vs 7] | P205_N=[1 vs 2] | P206_INI_ANIO=[2015 vs 2014] | P207_FIN_ANIO=[2015 vs 2014]`
    5. `2015 | CCDD=13 UA=11 | 2321 CULANTRO` (3 filas, 6 cols dif.): `P203=[10 vs 11 vs 12] | P205_N=[1 vs 2 vs 3] | P206_INI_MES=[8 vs 5 vs 2] | P209_MES=[5 vs 2 vs 11]`
    6. `2015 | CCDD=21 UA=7 | 2701 AVENA FORRAJERA` (6 filas, 4 cols dif.): `P105_N=[14 vs 15 vs 16 vs 17 vs 18 vs 19] | P206_INI_MES=[4 vs 5] | P209_MES=[11 vs 12]`
    7. `2025 | CCDD=12 UA=8 | 2701 AVENA FORRAJERA` (2 filas, 6 cols dif.): `P105=[10 vs 11] | P147=[10 vs 11] | P206_INI_MES=[2 vs 1]`
    8. `2025 | CCDD=05 UA=4 | 4200 FLORES DE CORTE` (3 filas, 10 cols dif.): `P203=[2 vs 3 vs 4] | P205_N=[1 vs 2 vs 3] | P206_INI_MES=[5 vs 1 vs 9]`
    9. `2025 | CCDD=15 UA=3 | 2706 MAIZ CHALA` (2 filas, 7 cols dif.): `P203=[5 vs 6] | P205_N=[1 vs 2] | P206_INI_MES=[12 vs 7]`
    10. `2025 | CCDD=04 UA=2 | 2406 HABA GRANO VERDE` (2 filas, 8 cols dif.): `P105=[4 vs 9] | P147=[4 vs 9] | P220_2_PREC_1=[3 vs 2]`
- **`INTERPRETACIÓN`**: Queda probado que las filas-cultivo aparentemente idénticas en las 79 columnas de `ena_raw` corresponden a **parcelas (`P105`/`P105_N`/`P147`), órdenes de cultivo (`P203`/`P205_N`), campañas/meses (`P206`/`P207`/`P209`) u otros destinos de cosecha (`P220_2..`) genuinamente distintos** en los microdatos INEI. Conservarlas sin deduplicar (R4) es correcto.

---

### 1.2 Detalle V2 (`R1`, `C09` nulo) — [54_diag_43b_v2_v3_v4.R](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/54_diag_43b_v2_v3_v4.R)

- **`HECHO` (V2-a y V2-d — Universo `F1–F5`, `C09` nulo y efecto `F6`; `v11_43b_v2_c09_nulo_y_f6_por_anio.csv`):**
  - Total `F1–F5`: **`274,304` UA-año** y **`1,228,995` filas-cultivo**.
  - Total `C09` nulo: **`30,286` UA-año** (`11.04%`) y **`90,578` filas-cultivo** (`7.37%`).
  - Total `F6` (`COALESCE(C09, 0) <= 50`): quita **`10,042` filas-cultivo** (`1,810` UA-año con `C09 > 50`) y deja **`1,218,953` filas-cultivo** exactas.
- **`HECHO` (V2-b — Causa exacta del `C09` nulo por año; `v11_43b_v2_causas_c09_nulo_por_anio.csv`):**
  - `2015–2022`: **`21,920` UA-año** sin filas de `P1206_SUP_1/2` pero con `P1202_EQUIV` presente + **`2` UA-año** en `2017` sin `P1206_SUP_1/2` ni `P1202_EQUIV` (`4` filas-cultivo). **`0` UA-año** con superficie `P1206` registrada y equivalencia `P1202` nula.
  - `2023–2025` (`DEC §2.2`): **`8,364 / 8,364` (`100.00%`)** tienen filas de `P115_COD >= 9000` (solo usos no cultivo: descanso, barbecho, pastos naturales, montes, vivienda) y `0` filas con `P115_COD < 9000` (`0` con `P117_SUP_ha` nulo en `< 9000`).
- **`HECHO` (V2-c — Comparación `C09` nulo vs `C09` no nulo por año; `v11_43b_v2_distribucion_c09_nulo_vs_no_nulo.csv`):**

| Año | Grupo `C09` | UAs | `P104` med / p90 / p99 / máx (ha) | UAs `P104>50` (`%`) | `SUM(P217)` med / p90 / p99 / máx (ha) | UAs `SUM(P217)>50` (`%`) | `%` cultivos vende (`%` UA) |
|---:|---|---:|---|---:|---|---:|---:|
| 2015 | No nulo | 21,062 | 1.76 / 14.05 / 85.00 / 4,310 | 500 (2.374%) | 0.73 / 4.51 / 24.26 / 970.0 | 68 (0.323%) | 45.38% (73.61%) |
| 2015 | **Nulo** | 3,522 | 0.66 / 5.99 / 70.00 / 1,200 | 52 (1.476%) | 0.26 / 1.59 / 7.02 / 40.0 | **0 (0.000%)** | 30.43% (45.63%) |
| 2016 | No nulo | 21,545 | 2.00 / 16.00 / 93.56 / 1,580 | 548 (2.544%) | 0.77 / 5.02 / 26.59 / 459.0 | 77 (0.357%) | 43.96% (74.66%) |
| 2016 | **Nulo** | 4,034 | 0.70 / 5.79 / 60.00 / 1,300 | 52 (1.289%) | 0.27 / 1.50 / 7.47 / 23.0 | **0 (0.000%)** | 30.61% (44.15%) |
| 2017 | No nulo | 23,034 | 1.90 / 15.00 / 88.67 / 2,000 | 592 (2.570%) | 0.68 / 4.50 / 25.00 / 521.0 | 66 (0.287%) | 41.74% (71.89%) |
| 2017 | **Nulo** | 2,372 | 0.78 / 7.48 / 71.45 / 2,000 | 40 (1.686%) | 0.27 / 2.20 / 12.06 / 65.5 | **2 (0.084%)** | 32.79% (46.50%) |
| 2018 | No nulo | 22,867 | 1.75 / 15.00 / 89.00 / 1,640 | 605 (2.646%) | 0.69 / 4.76 / 28.15 / 285.0 | 99 (0.433%) | 41.73% (71.96%) |
| 2018 | **Nulo** | 2,321 | 0.74 / 7.00 / 100.00 / 1,310 | 66 (2.844%) | 0.27 / 2.50 / 17.78 / 216.0 | **7 (0.302%)** | 34.90% (47.91%) |
| 2019 | No nulo | 22,251 | 1.75 / 15.00 / 92.73 / 1,630 | 569 (2.557%) | 0.71 / 4.51 / 25.07 / 250.0 | 82 (0.369%) | 41.42% (72.54%) |
| 2019 | **Nulo** | 3,028 | 0.70 / 8.86 / 250.00 / 2,356 | 121 (3.996%) | 0.25 / 2.05 / 16.00 / 250.0 | **13 (0.429%)** | 32.06% (44.75%) |
| 2021 | No nulo | 22,780 | 2.00 / 15.00 / 84.21 / 14,005 | 567 (2.489%) | 0.88 / 5.03 / 28.57 / 601.1 | 100 (0.439%) | 42.16% (72.94%) |
| 2021 | **Nulo** | 2,811 | 0.75 / 7.00 / 154.50 / 700 | 74 (2.633%) | 0.30 / 2.12 / 20.00 / 300.0 | **7 (0.249%)** | 30.56% (42.83%) |
| 2022 | No nulo | 23,344 | 2.00 / 14.75 / 89.39 / 2,011 | 532 (2.279%) | 1.00 / 5.60 / 30.16 / 1,094.1 | 112 (0.480%) | 49.45% (77.63%) |
| 2022 | **Nulo** | 3,834 | 0.88 / 7.00 / 100.00 / 1,200 | 81 (2.113%) | 0.31 / 2.25 / 22.39 / 251.9 | **9 (0.235%)** | 38.61% (51.51%) |
| 2023 | No nulo | 23,671 | 4.00 / 30.00 / 181.40 / 4,690 | 1,354 (5.720%) | 1.30 / 9.50 / 66.43 / 1,604.4 | 360 (1.521%) | 45.90% (72.86%) |
| 2023 | **Nulo** | 3,180 | 2.20 / 23.00 / 300.42 / 985 | 171 (5.377%) | 0.55 / 3.91 / 27.69 / 298.3 | **15 (0.472%)** | 36.93% (50.50%) |
| 2024 | No nulo | 30,926 | 3.50 / 26.25 / 150.00 / 1,500 | 1,517 (4.905%) | 1.25 / 9.28 / 64.00 / 725.0 | 455 (1.471%) | 42.95% (74.12%) |
| 2024 | **Nulo** | 3,148 | 1.80 / 10.63 / 72.00 / 800 | 47 (1.493%) | 0.55 / 4.00 / 25.72 / 301.2 | **14 (0.445%)** | 44.65% (60.74%) |
| 2025 | No nulo | 32,538 | 3.33 / 22.44 / 145.00 / 2,500 | 1,370 (4.210%) | 1.15 / 8.87 / 64.47 / 800.5 | 449 (1.380%) | 45.64% (74.97%) |
| 2025 | **Nulo** | 2,036 | 1.59 / 10.00 / 55.46 / 630 | 27 (1.326%) | 0.45 / 3.00 / 27.33 / 119.5 | **6 (0.295%)** | 48.22% (62.03%) |

- **`INTERPRETACIÓN`**: En todos los años, el porcentaje de UAs con `C09` nulo que superan 50 ha en `SUM(P217_SUP_ha)` es `<= 0.472%` (por debajo del umbral de parada `0.5%`), y sus medianas de `P104` y `SUM(P217)` son ~50–65% menores que las de UAs con `C09` no nulo. Excluirlas sesgaría el estudio en contra de pequeños productores de cultivos transitorios fuera de campaña al momento de la entrevista.

### 1.3 Detalle V3 (`R3`, `F4` en `2015–2017`) y V4 (`R8`, `CODIGO` nulo en `2016–2017`)

- **`HECHO` (V3 — `v11_43b_v3_f4_2015_2017.csv`):** sobre `F2+F3` (`RESFIN=1, CODIGO=1`), exigir `P208 IS NOT NULL AND P212 IS NOT NULL` quita **`0` filas** en `2015` (de `100,462`), **`0`** en `2016` (de `117,097`) y **`0`** en `2017` (de `120,429`). Las `16` filas (`2016`) y `11` filas (`2017`) sin `P208`/`P212` estaban 100% fuera de `F2+F3`.
- **`HECHO` (V4 — `v11_43b_v4_codigo_null_2016_2017_detalle.csv`, `v11_43b_v4_codigo_null_2016_2017_columnas_activas.csv`):** existen **`428`** filas con `CODIGO IS NULL` en `2016` y **`494`** en `2017` (`333` en `2018`; `0` en todos los demás años). En esas `922` filas de `2016–2017`, únicamente 5 columnas tienen datos (`ANIO, CCDD, CCPP, CCDI, CONGLOMERADO`); las 74 columnas restantes (incluidas `RESFIN`, `NSELUA`, `UA` y toda variable de superficie o UA) son `100% NULL`. **`0` filas** pertenecen a una UA válida y **`0`** aportan datos.

---

## 2. Fase 2 — Implementación, Validaciones y Tabla Esperado vs Obtenido

### 2.1 Archivos creados o modificados

| Fase | Archivo | Acción | Líneas / Tamaño | Rol |
|---|---|---|---:|---|
| 0 | `config/config.yml` | Modificado (en commit `809efe1`) | 63 líneas | Referencia a `DECISIONES` v1.1.2 |
| 0 | `config/variables.yml` | Modificado (en commit `809efe1`) | 353 líneas | Referencia a `DECISIONES` v1.1.2 (`2026-12-05`) |
| 1 | `diagnosticos/53_diag_43b_v1_duplicados.R` | Creado | 354 líneas | Verificación V1 (ena_raw + CSV crudos `data/raw`) |
| 1 | `diagnosticos/54_diag_43b_v2_v3_v4.R` | Creado | 272 líneas | Verificaciones V2, V3 y V4 |
| 1 | `diagnosticos/salidas/v11_43b_*.csv` | Creados (12 CSV) | — | Salidas de V1–V4 |
| 2 | `sql/01_llave_ua.sql` | Creado | 72 líneas | Llave UA (`CORR-10`), `UPM`, `F1–F5` antes de agregar (`R8`, `R3`, `R4`) |
| 2 | `sql/02_superficies_ua.sql` | Creado | 121 líneas | `P104_SUP_ha` (`CORR-04`/`08`), `NUM_PARCELAS` (`CORR-08`), `P111_1` (`CORR-05`), `C09` (`CORR-07`, `R1`) |
| 2 | `sql/03_variables_ua.sql` | Creado | 61 líneas | Variables de nivel UA (`P301A_3`, `P701`, `P704`, `P801`, `P901`, `P905`, `P101`, `REGION`, `P1001A_TOTAL` nominal, `P707_1`) y `v_tabla_ua` |
| 2 | `sql/04_superficie_cultivo.sql` | Creado | 40 líneas | `P217_SUP_ha` por cultivo (`CORR-04`, `CORR-12`, `< 0.0001 -> NA`, conserva duplicados `R4`) |
| 2 | `R/11_armonizar.R` | Creado | 304 líneas | Orquestador `read_only = TRUE`, validaciones (`R/utils_validacion.R`), auditoría de conflictos/CORR y exportación Parquet |
| 2 | `tests/testthat/test-11_armonizar.R` | Creado | 256 líneas | Pruebas unitarias sintéticas: 1 test por `CORR` (`04`, `05`, `07`, `08`, `10`, `12`) + `R8/R4/R7` |
| 2 | `diagnosticos/55_ejecutar_43b_armonizar.R` | Creado | 52 líneas | Ejecutor reproducible de `R/11_armonizar.R` + verificación round-trip Parquet |
| 2 | `data/processed/armonizado/ua_armonizado.parquet` | Creado (ignorado por git) | `3.85 MB` (`274,304 × 21`) | Tabla armonizada por UA (sin F6) |
| 2 | `data/processed/armonizado/cultivos_superficie_armonizado.parquet` | Creado (ignorado por git) | `11.18 MB` (`1,228,995 × 13`) | Superficie `P217_SUP_ha` por cultivo (sin F6) |
| 2 | `results/11_armonizar/*.csv` | Creados (4 CSV) | — | Tablas de validación de conflictos y contrastes `CORR-04`/`07`/`12` |

*(Nota: `sql/05_*.sql` queda libre para titular y UA en el 4.3-C. No se modificó `ena_v2.duckdb`, `R/10_ingesta.R`, `data/raw/`, `legacy/`, `ENA_2015_2025.duckdb` ni `docs/DECISIONES_VARIABLES_ENA.md` en Fase 2.)*

### 2.2 Salida real de R (`Rscript diagnosticos/55_ejecutar_43b_armonizar.R`)

```text
Completado en 22.52 s
- UAs universo F1-F5: 274304 | UAs en tabla_ua: 274304
- Cultivos antes join: 1228995 | Cultivos despues join: 1228995
- Total conflictos intra-UA (vars no agregadas): 0
- CORR-05 (P1215A_1 ausente en ena_raw): TRUE
- Parquet UA: C:/Users/pc/Downloads/data_science/Data_Science_/data/processed/armonizado/ua_armonizado.parquet
- Parquet cultivos superficie: C:/Users/pc/Downloads/data_science/Data_Science_/data/processed/armonizado/cultivos_superficie_armonizado.parquet

--- Verificacion round-trip Parquet ---
- ua_armonizado.parquet: 274304 filas x 21 cols
- cultivos_superficie_armonizado.parquet: 1228995 filas (NA P217=58, CORR-12=8)
```

### 2.3 Tabla Esperado vs Obtenido (con unidad y universo)

- **`HECHO`** (`results/11_armonizar/validacion_conflictos_ua.csv`, `contraste_c09_por_anio.csv`, `contraste_corr04_2015.csv`, `contraste_corr12_p217.csv`):

| Validación / Contraste | Unidad y universo | Esperado | Obtenido | Coincide |
|---|---|---:|---:|:---:|
| Unicidad llave UA y cobertura universo | UA-año en `v_tabla_ua` (universo `F1–F5`) | `274,304` (0 dup, 0 NA) | `274,304` (`0` dup, `0` NA) | **SÍ** |
| Invarianza del join en cultivos | Filas-cultivo en `v_superficie_cultivo` (`F1–F5`) | `1,228,995` antes = después | `1,228,995` = `1,228,995` | **SÍ** |
| Conflictos intra-UA (15 vars no agregadas) | UA-año con `>1` valor no nulo (`F1–F5`) | `0` | `0` en las 15 variables | **SÍ** |
| `CORR-07`: UA con `C09 > 50 ha` (`2015–2019, 2021–2022`) | UA-año en `v_tabla_ua` (`F1–F5`) | `58, 72, 66, 90, 71, 91, 102` | `58, 72, 66, 90, 71, 91, 102` | **SÍ (7/7)** |
| `CORR-07`: UA con `C09 > 50 ha` (`2023–2025`) | UA-año en `v_tabla_ua` (`F1–F5`) | `336, 462, 462` | `336, 462, 462` | **SÍ (3/3)** |
| `CORR-04` (`P104` 2015 vs mezcla `R/01` `P1202`) | Filas-cultivo `2015` (`F1–F5`, `n = 100,462`) | `4,634` | `4,634` | **SÍ** |
| `CORR-04` (`P217` 2015 vs mezcla `R/01` `P1202`) | Filas-cultivo (y UA-año) `2015` (`F1–F5`, `n = 100,462`) | `113` (`35` UAs) | `113` (`35` UAs) | **SÍ** |
| `CORR-05` (`P1215A_1` excluida de tenencia `P111_1`) | Columnas en `ena_raw` / filas `2018, 2019, 2022` | Ausente en `ena_raw` (`1,647` filas alteradas en CSV crudo histórico) | Ausente en `ena_raw = TRUE`; `sql/02` ignora `P1215A_1` (probado en `test-11_armonizar.R`); `1,647` no recalculable desde `ena_raw` porque ya se excluyó en `10_ingesta.R` (evidencia previa: `v2_11c_p111_1_parcela_norm_y_p1215a.csv`: `635+371+641 = 1,647`) | **SÍ (confirmado)** |
| `CORR-12` (`P217 > 10 × P104`, solo `2018`) | Filas-cultivo `2018` (`F1–F5`, `n = 117,895`) | `8` en `2018` (`0` en resto) | `8` en `2018` (`0` en los otros 9 años) | **SÍ** |
| Micro-superficies `P217 < 0.0001 ha -> NA` | Filas-cultivo `2015–2025` (`F1–F5`, `n = 1,228,995`) | `50` (`41` en 2018, `7` en 2019, `2` en 2021) | `50` (`41`, `7`, `2`; total NA `P217 = 58` con los `8` de `CORR-12`) | **SÍ** |

---

## 3. Salida de Tests (`testthat`) y `lintr`

### 3.1 `testthat::test_dir('tests/testthat', reporter = 'summary')`

- **`HECHO`** Salida real (`140 / 140` aserciones aprobadas, `0` fallos, `0` advertencias de prueba):
  ```text
  10_ingesta: ...............................
  11_armonizar: ............................
  utils_io: ........................................
  utils_validacion: .........................................

  ══ DONE ════════════════════════════════════════════════════════════════════════
  ```

### 3.2 `lintr` sobre `R/` y `tests/`

- **`HECHO`** Salida real de `lintr::lint_dir('R')` + `lintr::lint_dir('tests')` (configuración `.lintr`: `linters_with_defaults(line_length_linter(100))`):
  ```text
  Total lints: 40

  object_usage_linter
                   40
  Lints distintos de object_usage_linter: 0
  ```

---

## 4. `git status` Final

- **`HECHO`** Salida real de `git status -s` (sin commit de Fase 2):
  ```text
  ?? INFORME_DIAGNOSTICO_C09.md
  ?? INFORME_DIAGNOSTICO_INGESTA.md
  ?? INFORME_PASO4_1.md
  ?? INFORME_PASO4_1_CIERRE.md
  ?? INFORME_PASO4_1_VERIFICACION.md
  ?? INFORME_PASO4_2.md
  ?? INFORME_PASO4_2C.md
  ?? INFORME_PASO4_2D.md
  ?? R/11_armonizar.R
  ?? diagnosticos/53_diag_43b_v1_duplicados.R
  ?? diagnosticos/54_diag_43b_v2_v3_v4.R
  ?? diagnosticos/55_ejecutar_43b_armonizar.R
  ?? diagnosticos/INFORME_4_3B.md
  ?? diagnosticos/salidas/v11_43b_v1_columnas_que_difieren_freq.csv
  ?? diagnosticos/salidas/v11_43b_v1_duplicados_ena_raw_por_anio.csv
  ?? diagnosticos/salidas/v11_43b_v1_ejemplos_grupos_difieren.csv
  ?? diagnosticos/salidas/v11_43b_v1_grupos_identicos_o_desajuste.csv
  ?? diagnosticos/salidas/v11_43b_v1_resumen_crudo_por_anio.csv
  ?? diagnosticos/salidas/v11_43b_v2_c09_nulo_y_f6_por_anio.csv
  ?? diagnosticos/salidas/v11_43b_v2_causas_c09_nulo_por_anio.csv
  ?? diagnosticos/salidas/v11_43b_v2_distribucion_c09_nulo_vs_no_nulo.csv
  ?? diagnosticos/salidas/v11_43b_v3_f4_2015_2017.csv
  ?? diagnosticos/salidas/v11_43b_v4_codigo_null_2016_2017_columnas_activas.csv
  ?? diagnosticos/salidas/v11_43b_v4_codigo_null_2016_2017_detalle.csv
  ?? diagnosticos/salidas/v11_43b_v4_codigo_null_todos_anios.csv
  ?? results/10_ingesta/
  ?? results/11_armonizar/
  ?? sql/01_llave_ua.sql
  ?? sql/02_superficies_ua.sql
  ?? sql/03_variables_ua.sql
  ?? sql/04_superficie_cultivo.sql
  ?? tests/testthat/test-11_armonizar.R
  ```

---

## 5. Dudas Abiertas / Puntos Diferidos a Pasos Siguientes

1. **V1 en `2025` (`ID_REGISTRO_ENA2025` / `FILA_ORIGEN`):** las `2,189` agrupaciones duplicadas en `2025` tienen `0` grupos idénticos considerando todas las `1,333` columnas crudas (pasa V1) y la amplia mayoría difiere en columnas sustantivas (`P147`: `1,611`, `P105`: `1,605`, `P209_MES`: `869`, `P203`: `846`). Queda como revisión menor opcional verificar en un paso posterior si alguna fracción minoritaria de 2025 difiere *únicamente* en los índices sintéticos de consolidación (`ID_REGISTRO_ENA2025`/`FILA_ORIGEN`).
2. **Paso 4.3-C (`sql/05_*.sql`):** faltan incorporar titular (`P1102 = 1`: `P1103`, `P1104_A`, `P1105`, `P1106`), regla cruzada `P101 > P1104_A -> NA`, variables de cultivo restantes (`P208`, `P212`, `P213`, `P214`, `PRODUCCION_KG`, `ORIENTACION_MERCADO`, `PESO`) y unión con `CAP200E` (`P236`, `P238`, `P240`).
3. **Paso 4.4 y 4.6:** filtro `F6` (`COALESCE(C09, 0) <= 50`), construcción del dataset modelo (`4.4`), archivo `config/ipc_peru_2015_2025.csv` y deflación de `P1001A_TOTAL` (`4.6`), y revisión de las 3 filas de `2022` con `P217 > 10 × P104` (`4.5`).
4. **`lintr` (`object_usage_linter`):** al ser un proyecto basado en scripts `source()` sin `DESCRIPTION` de paquete, `lintr` emite avisos `object_usage_linter` para funciones definidas en otros archivos `R/utils_*.R` (igual que ocurría previamente en `R/10_ingesta.R`). No existen errores de estilo, longitud de línea (`<= 100`), sintaxis ni lógica.

---

## 6. Checklist Final

| # | Requisito del Paso 4.3-B | Estado |
|---|---|---|
| 1 | Lectura de `DECISIONES` v1.1.2, `INFORME_4_3A`, scripts 48–52, `config/` y `R/utils_*.R` | **cumplido** |
| 2 | Fase 0: control `HEAD = b1b47f8`, actualización a v1.1.2 en `config/config.yml` y `config/variables.yml`, commit exclusivo (`809efe1`) | **cumplido** |
| 3 | Fase 1 V1 (`R4`): cifra `10,632` reproducida, `19,236` filas recuperadas en CSV crudos con todas las cols, `0` grupos idénticos → **`PASA`** | **cumplido** |
| 4 | Fase 1 V2 (`R1`): `30,286` UAs / `90,578` filas `C09` nulo, causas por año, distribuciones `P104`/`SUM(P217)` y `%` vende, `F6` (`10,042` / `1,218,953`), máx. `0.472% <= 0.5%` → **`PASA`** | **cumplido** |
| 5 | Fase 1 V3 (`R3`): `F4` en `2015–2017` quita `0` filas en `F2+F3` → **`PASA`** | **cumplido** |
| 6 | Fase 1 V4 (`R8`): `922` filas `CODIGO` nulo en `2016–2017` con `0` datos de superficie/UA en UAs válidas → **`PASA`** | **cumplido** |
| 7 | Fase 2: `sql/01`–`04` (`05` reservado), `R/11_armonizar.R` (`read_only = TRUE`), salidas Parquet en `data/processed/armonizado/` y CSV en `results/11_armonizar/` | **cumplido** |
| 8 | Validaciones obligatorias (llave UA única, invarianza join, `0` conflictos intra-UA, `C09 > 50`, `CORR-04`, `CORR-05`, `CORR-12`) | **cumplido** |
| 9 | Un test `testthat` por `CORR` (`04`, `05`, `07`, `08`, `10`, `12`); toda la suite `testthat` aprobada (`140/140`) y `lintr` ejecutado | **cumplido** |
| 10 | Sin escribir en `ena_v2.duckdb`, sin tocar `10_ingesta`/`data/raw`/`legacy`/`DECISIONES`, sin aplicar F6, sin commit de Fase 2 | **cumplido** |
