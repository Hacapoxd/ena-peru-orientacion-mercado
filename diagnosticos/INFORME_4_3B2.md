# Informe del Paso 4.3-B2: Cierre de Pendientes del Paso 4.3-B

| Campo | Detalle |
|---|---|
| **Paso** | 4.3-B2 — Parte A (diagnósticos solo lectura A1–A4) y Parte B (refactorización `R/11_armonizar.R < 300` líneas + `all.equal` + auditoría `lintr` vs `809efe1` + `testthat`) |
| **Fecha de ejecución** | `2026-12-05` |
| **Fuente normativa** | `docs/DECISIONES_VARIABLES_ENA.md` (**v1.1.2 — 2026-12-05**), `diagnosticos/INFORME_4_3B.md` |
| **Fuente de datos** | `data/processed/ena_v2.duckdb` (`read_only = TRUE`, `memory_limit = '3GB'`), `data/processed/armonizado/*.parquet`, CSV crudos `data/raw/ENA_2014_2024.csv` y `data/raw/ENA_2025_consolidado.csv` (GZIP) |
| **Entorno** | Solo R `4.6.1` (cero Python, cero instalación de paquetes) |
| **Control git** | `git log --oneline -1` = **`809efe1`** (`docs(diagnostico): diagnostico pre-armonizacion 4.3-A y DECISIONES v1.1.2`). **Sin commit** en este paso. |

> **Convención de rigor:** Cada afirmación distingue **`HECHO`** (salida literal de R/DuckDB o archivo CSV de respaldo `diagnosticos/salidas/v12_43b2_*.csv`) de **`INTERPRETACIÓN`**. Toda cifra declara unidad y universo.

---

## 0. Control Inicial

- **`HECHO`** Salida real de `git log --oneline -1`:
  ```text
  809efe1 docs(diagnostico): diagnostico pre-armonizacion 4.3-A y DECISIONES v1.1.2
  ```
- **`HECHO`** Se verificó que `docs/DECISIONES_VARIABLES_ENA.md` está en versión `1.1.2 — 2026-12-05`.

---

## 1. PARTE A (Solo Lectura) — Diagnósticos A1–A4

### 1.1 A1 — Duplicados de 2025 sin `ID_REGISTRO_ENA2025` ni `FILA_ORIGEN`, origen técnico y revisión 2014–2025

Scripts: [56_diag_43b2_a1_a2.R](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/56_diag_43b2_a1_a2.R).
Salidas: `v12_43b2_a1_evidencia_id_y_fila_origen_2025.csv`, `v12_43b2_a1_columnas_tecnicas_candidatas.csv`, `v12_43b2_a1_resumen_por_anio_sin_tecnicas.csv`, `v12_43b2_a1_cols_difieren_2025_sin_tecnicas.csv`, `v12_43b2_a1_cols_difieren_1424.csv`, `v12_43b2_a1_grupos_identicos_sin_tecnicas.csv`.

#### Demostración de generación de `ID_REGISTRO_ENA2025` y `FILA_ORIGEN`
- **`HECHO`** No existe ningún script de consolidación de `ENA_2025_consolidado.csv` en el repositorio (revisados raíz, `R/`, `legacy/`, `diagnosticos/` y `data/raw/`); el archivo llegó pre-consolidado en `data/raw/ENA_2025_consolidado.csv` (GZIP).
- **`HECHO`** Evidencia directa sobre el 100% de `data/raw/ENA_2025_consolidado.csv` (`2,445,214` filas repartidas en `30` valores de `MODULO_ORIGEN`, salida real de R):
  ```text
   n_filas_total n_id_reg_num n_id_reg_distintos min_id_reg max_id_reg
         2445214      2445214            2445214          1    2445214
   n_id_reg_igual_rn_csv n_fila_orig_num n_fila_orig_distintos min_fila_orig
                 2445214         2445214                424338             1
   max_fila_orig n_fila_orig_igual_rn_mod n_fila_orig_igual_rn_mod_mas1
          424338                  2445214                             0
  ```
  - `ID_REGISTRO_ENA2025` coincide en **`2,445,214 / 2,445,214` (`100.00%`)** con `ROW_NUMBER() OVER ()` en orden físico del CSV consolidado (`1..2,445,214`, sin huecos ni repetidos).
  - `FILA_ORIGEN` coincide en **`2,445,214 / 2,445,214` (`100.00%`)** con `ROW_NUMBER() OVER (PARTITION BY MODULO_ORIGEN ORDER BY rn_csv)` (`1..n_modulo` dentro de cada uno de los 30 módulos; en particular, `CAP200AB` ocupa `ID_REGISTRO_ENA2025 = 1,354,529..1,513,275` y `FILA_ORIGEN = 1..158,747`).

#### Revisión de otras columnas técnicas en 2025 y 2014–2024
- **`HECHO`** Escaneo de las `1,333` columnas crudas de `2025` y las `1,679` columnas crudas de `2014–2024` (`v12_43b2_a1_columnas_tecnicas_candidatas.csv`):
  - En **`2025`**, solo existen **4 columnas técnicas** agregadas por la consolidación: `ID_REGISTRO_ENA2025`, `FILA_ORIGEN`, `MODULO_ORIGEN` y `ARCHIVO_ORIGEN`. En los `2,189` grupos duplicados de `CAP200AB`, tanto `MODULO_ORIGEN` como `ARCHIVO_ORIGEN` son constantes (no aparecen entre las 73 columnas que varían).
  - En **`2014–2024`**, **no existe ninguna columna técnica de consolidación ni índice de fila**. Las únicas 8 columnas sin prefijo `P[0-9]` que varían en algún grupo son atributos geográficos/GPS (`UBIGEO, ZONA, X, Y, LONGITUD, LATITUD, ALTITUD` en 13 grupos y `NOMBREPP` en 3 grupos).

#### Repetición de V1(b,c) por año excluyendo `ID_REGISTRO_ENA2025` y `FILA_ORIGEN`
- **`HECHO`** Universo: los `8,604` grupos duplicados exactos en las 79 cols de `ena_raw` (`19,236` filas-cultivo totales, `10,632` sobrantes, sobre `F1–F5 = 1,228,995` filas). Salida real (`v12_43b2_a1_resumen_por_anio_sin_tecnicas.csv`):

| Año | Grupos dup `ena_raw` | Filas en grupos | Sobrantes `ena_raw` | Grupos idénticos (sin técnicas) | Filas en grupos idénticos | Sobrantes idénticos | Grupos que difieren |
|---:|---:|---:|---:|---:|---:|---:|---:|
| 2015 | 253 | 580 | 327 | **0** | **0** | **0** | 253 |
| 2016 | 208 | 447 | 239 | **0** | **0** | **0** | 208 |
| 2017 | 271 | 630 | 359 | **0** | **0** | **0** | 271 |
| 2018 | 647 | 1,420 | 773 | **0** | **0** | **0** | 647 |
| 2019 | 493 | 1,084 | 591 | **0** | **0** | **0** | 493 |
| 2021 | 974 | 2,183 | 1,209 | **0** | **0** | **0** | 974 |
| 2022 | 425 | 944 | 519 | **0** | **0** | **0** | 425 |
| 2023 | 1,123 | 2,486 | 1,363 | **0** | **0** | **0** | 1,123 |
| 2024 | 2,021 | 4,631 | 2,610 | **0** | **0** | **0** | 2,021 |
| 2025 | 2,189 | 4,831 | 2,642 | **0** | **0** | **0** | 2,189 |
| **Total** | **8,604** | **19,236** | **10,632** | **0** | **0** | **0** | **8,604** |

- **`HECHO`** En los **`2,189` grupos de `2025`** (excluyendo `ID_REGISTRO_ENA2025` y `FILA_ORIGEN`), **todas las 73 columnas que diferencian los grupos son preguntas sustantivas INEI** (`v12_43b2_a1_cols_difieren_2025_sin_tecnicas.csv`): `P147` (`1,611` grupos), `P105` (`1,605`), `P209_MES` (`869`), `P203` (`846`), `P209_ANIO` (`649`), `P207_FIN_MES` (`616`), `P206_INI_MES` (`606`), `P205_N` (`597`), `P207_FIN_ANIO` (`493`), `P206_INI_ANIO` (`484`), `P220_2_VAL` (`379`), `P211_4` (`342`), `P220_2_ENT` (`302`), `P211_8` (`298`), `P211_1..7` (`233–283`), `P210_SUP_1/2` (`226–257`), `P105_DIB` (`248`).
- **`INTERPRETACIÓN`**: Incluso al remover las dos columnas técnicas de consolidación de `2025`, **ningún grupo en ninguno de los 10 años es un duplicado real en los microdatos crudos** (`0 / 8,604`). Cada fila corresponde a una parcela, orden de cultivo, mes de siembra/cosecha o destino distinto. **R4 (`DECISIONES §2.1`) queda confirmada sin reservas.**

---

### 1.2 A2 — Auditoría de las 333 filas con `CODIGO` nulo en `2018`

- **`HECHO`** Salida real de [56_diag_43b2_a1_a2.R](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/56_diag_43b2_a1_a2.R) (`v12_43b2_a2_codigo_null_2018_resumen.csv`, `v12_43b2_a2_codigo_null_2018_cols_no_nulas.csv`) sobre `ena_raw` (`ANIO = 2018 AND CODIGO IS NULL`):
  ```text
  n_filas_codigo_null_2018 = 333
  n_resfin_no_nulo = 0 | valores_resfin = <NULL> (333/333)
  n_nselua_no_nulo = 0 | n_ua_no_nulo = 0
  n_en_ua_valida_f1f5 = 0 | n_en_ua_valida_f1f3 = 0
  n_con_dato_superficie = 0 | n_con_dato_var_ua = 0 | n_con_dato_titular = 0 | n_con_dato_cultivo = 0

  Columnas con al menos 1 valor no nulo (6 de 79):
    ANIO (333), CCDD (333), CCDI (333), CCPP (333), CONGLOMERADO (333), REGION (333)
  ```
- **`HECHO`** Las 73 columnas restantes de `ena_raw` (incluyendo `MODULO_ORIGEN`, `RESFIN`, `CODIGO`, `NSELUA`, `UA`, todas las variables de superficie, parcelas, tenencia, crédito, capacitación, gasto, titular y cultivos) son `100% NULL` en las 333 filas.
- **`INTERPRETACIÓN`**: Al igual que las 922 filas de `2016–2017` auditadas en V4, se trata de filas-cabecera de conglomerados vacíos o no entrevistados (sin unidad agropecuaria identificada ni resultado de entrevista). No pertenecen a ninguna UA válida ni aportan dato alguno; **R8 (`DECISIONES §2.1`) queda confirmada también para 2018.**

---

### 1.3 A3 — Perfil completo de `ua_armonizado.parquet` por año y variable

Script: [57_diag_43b2_a3_a4.R](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/57_diag_43b2_a3_a4.R). Universo: `274,304` UA-año (`F1–F5`, sin aplicar `F6`).
Salidas: `v12_43b2_a3_numericas_por_anio.csv`, `v12_43b2_a3_categoricas_frecuencias_por_anio.csv`, `v12_43b2_a3_dominios_y_na_estructurales.csv`, `v12_43b2_a3_na_estructurales_por_anio.csv`.

#### Verificación de dominios de `DECISIONES` v1.1.2 y NA estructurales
- **`HECHO`** Salida real (`v12_43b2_a3_dominios_y_na_estructurales.csv`): **`0` valores fuera del dominio de `DECISIONES`** en las 15 variables armonizadas (`274,304` UA-año):

| Variable | Dominio `DECISIONES` v1.1.2 | `n` total | `n` NA total | Fuera de dominio |
|---|---|---:|---:|---:|
| `P104_SUP_ha` | `ha >= 0` (§4.1 #1) | 274,304 | 0 | **0** |
| `NUM_PARCELAS` | `1–500` (§4.1 #2) | 274,304 | 0 | **0** |
| `P111_1` | `0 / 1` (§4.1 #3) | 274,304 | 0 | **0** |
| `C09` | `ha >= 0` o `NULL` (§2.2, R1) | 274,304 | 30,286 | **0** |
| `P301A_3`, `P701`, `P704`, `P801`, `P707_1` | `1 / 2` (§4.1 #12–15, §4.2 #28) | 274,304 c/u | 0 c/u | **0 c/u** |
| `P901` | `1 / 2`; NA en 2021 (§4.1 #16) | 274,304 | 25,591 | **0** |
| `P905` | `1 / 2`; NA en 2021 (§4.1 #17) | 274,304 | 25,591 | **0** |
| `P101` | `0–89`; NA en 2018, 2021 (§4.1 #22, R7) | 274,304 | 50,780 | **0** |
| `REGION` | `1 / 2 / 3` (§4.1 #23) | 274,304 | 0 | **0** |
| `CCDD` | `01–25` (§4.1 #24) | 274,304 | 0 | **0** |
| `P1001A_TOTAL` | `S/ >= 0` nominal (§4.2 #27) | 274,304 | 0 | **0** |

- **`HECHO`** Confirmación de NA estructurales por año (`v12_43b2_a3_na_estructurales_por_anio.csv`):
  - **`P901` y `P905`:** **`100.0000%` NA en `2021`** (`25,591 / 25,591` UA) y **`0.0000%` NA** en los otros 9 años.
  - **`P101`:** **`100.0000%` NA en `2018`** (`25,188 / 25,188`) y **`100.0000%` NA en `2021`** (`25,591 / 25,591`); **`0.0000%` NA** en 2015–2017, 2019, 2022–2023 y 2025; y exactamente **`1` NA (`0.0029%`) en `2024`** correspondiente a la UA `(2024, CCDD=08, CCPP=01, CCDI=04, UPM=15875, ID_UA=13, UA=13)` cuyo valor crudo en `ena_raw` es `P101 = 98` (`> 89`, anulado conforme a `R7`).

#### Variables numéricas por año (`v12_43b2_a3_numericas_por_anio.csv`)
- **`HECHO`** Resumen completo (`n`, `% NA`, `mín`, `mediana`, `p99`, `máx`):

| Variable | Año | `n` | `% NA` | Mín | Mediana | p99 | Máx |
|---|---:|---:|---:|---:|---:|---:|---:|
| `P104_SUP_ha` | 2015 | 24,584 | 0.00% | 0.0005 | 1.500 | 81.00 | 4,310.00 |
| `P104_SUP_ha` | 2016 | 25,579 | 0.00% | 0.0020 | 1.670 | 87.00 | 1,580.00 |
| `P104_SUP_ha` | 2017 | 25,406 | 0.00% | 0.0020 | 1.750 | 87.00 | 2,000.00 |
| `P104_SUP_ha` | 2018 | 25,188 | 0.00% | 0.0020 | 1.600 | 90.00 | 1,640.00 |
| `P104_SUP_ha` | 2019 | 25,279 | 0.00% | 0.0010 | 1.550 | 100.00 | 2,356.00 |
| `P104_SUP_ha` | 2021 | 25,591 | 0.00% | 0.0010 | 1.900 | 88.10 | 14,004.50 |
| `P104_SUP_ha` | 2022 | 27,178 | 0.00% | 0.0010 | 1.815 | 90.00 | 2,011.00 |
| `P104_SUP_ha` | 2023 | 26,851 | 0.00% | 0.0049 | 3.840 | 192.00 | 4,689.67 |
| `P104_SUP_ha` | 2024 | 34,074 | 0.00% | 0.0075 | 3.330 | 147.13 | 1,500.00 |
| `P104_SUP_ha` | 2025 | 34,574 | 0.00% | 0.0020 | 3.200 | 140.11 | 2,500.00 |
| `NUM_PARCELAS` | 2015–2025 | 24,584–34,574 | 0.00% | 1 | 2 (15–22) / 3 (23–25) | 13–18 | 52–135 |
| `C09` | 2015 | 24,584 | 14.33% | 0.00006 | 0.630 | 24.30 | 1,000.04 |
| `C09` | 2016 | 25,579 | 15.77% | 0.00020 | 0.594 | 26.00 | 461.00 |
| `C09` | 2017 | 25,406 | 9.34% | 0.000016 | 0.600 | 25.78 | 365.73 |
| `C09` | 2018 | 25,188 | 9.21% | 0.00010 | 0.594 | 26.93 | 280.16 |
| `C09` | 2019 | 25,279 | 11.98% | 0.00013 | 0.550 | 25.00 | 250.02 |
| `C09` | 2021 | 25,591 | 10.98% | 0.00020 | 0.650 | 26.54 | 600.09 |
| `C09` | 2022 | 27,178 | 14.11% | 0.00010 | 0.785 | 30.00 | 1,094.06 |
| `C09` | 2023 | 26,851 | 11.84% | 0.00050 | 1.160 | 61.08 | 1,604.38 |
| `C09` | 2024 | 34,074 | 9.24% | 0.00025 | 1.130 | 65.82 | 1,189.63 |
| `C09` | 2025 | 34,574 | 5.89% | 0.00030 | 1.250 | 66.95 | 1,656.52 |
| `P101` | 2015–17,19,22–25 | 24,584–34,574 | 0.00% (`0.0029%` en 24) | 0 | 23–30 | 60–63 | 80–87 |
| `P101` | 2018, 2021 | 25,188 / 25,591 | **100.00%** | `NA` | `NA` | `NA` | `NA` |
| `P1001A_TOTAL` | 2015 | 24,584 | 0.00% | 0 | 520 | 40,280.06 | 2,222,400 |
| `P1001A_TOTAL` | 2016 | 25,579 | 0.00% | 0 | 450 | 32,040.04 | 533,444 |
| `P1001A_TOTAL` | 2017 | 25,406 | 0.00% | 0 | 500 | 29,349.50 | 559,384 |
| `P1001A_TOTAL` | 2018 | 25,188 | 0.00% | 0 | 440 | 39,382.60 | 610,760 |
| `P1001A_TOTAL` | 2019 | 25,279 | 0.00% | 0 | 535 | 37,114.40 | 1,080,290 |
| `P1001A_TOTAL` | 2021 | 25,591 | 0.00% | 0 | 696 | 31,382.00 | 296,956 |
| `P1001A_TOTAL` | 2022 | 27,178 | 0.00% | 0 | 840 | 47,592.15 | 1,061,584 |
| `P1001A_TOTAL` | 2023 | 26,851 | 0.00% | 0 | 1,280 | 106,540.00 | 854,820 |
| `P1001A_TOTAL` | 2024 | 34,074 | 0.00% | 0 | 1,495 | 98,464.80 | 1,855,310 |
| `P1001A_TOTAL` | 2025 | 34,574 | 0.00% | 0 | 1,570 | 126,640.80 | 1,902,000 |

*(El detalle anual exacto de `NUM_PARCELAS` y `P101` está en `v12_43b2_a3_numericas_por_anio.csv`.)*

#### Variables categóricas por año (`v12_43b2_a3_categoricas_frecuencias_por_anio.csv`, 433 filas)
- **`HECHO`** `%` de categoría `1` ("Sí" / propietario) por año y distribución de `REGION` (`%` Costa / Sierra / Selva); `CCDD` cubre `01`–`25` (`07` Callao tiene `0` UAs en 2015–17 y 2021–22 y `1–3` UAs en 2018–19 y 2023–25; detalle completo en `v12_43b2_a3_categoricas_frecuencias_por_anio.csv`):

| Año | `P111_1=1` | `P301A_3=1` | `P701=1` | `P704=1` | `P801=1` | `P901=1` | `P905=1` | `P707_1=1` | `REGION` (1 / 2 / 3) |
|---:|---:|---:|---:|---:|---:|---:|---:|---:|---|
| 2015 | 74.70% | 47.90% | 14.39% | 8.19% | 7.24% | 14.41% | 1.13% | 33.73% | 19.53% / 58.89% / 21.58% |
| 2016 | 72.80% | 50.78% | 11.57% | 6.32% | 7.28% | 15.28% | 0.70% | 44.22% | 19.45% / 58.87% / 21.68% |
| 2017 | 72.36% | 50.32% | 14.12% | 8.22% | 7.16% | 13.93% | 1.26% | 50.39% | 19.59% / 59.16% / 21.25% |
| 2018 | 75.10% | 51.60% | 12.95% | 7.58% | 6.73% | 12.58% | 1.68% | 60.54% | 19.12% / 59.70% / 21.18% |
| 2019 | 78.29% | 47.87% | 11.46% | 6.26% | 6.43% | 10.82% | 1.59% | 60.98% | 18.86% / 59.89% / 21.25% |
| 2021 | 78.04% | 45.57% | 11.81% | 8.63% | 8.82% | `100% NA` | `100% NA` | 60.90% | 18.90% / 59.80% / 21.30% |
| 2022 | 76.61% | 47.46% | 7.80% | 5.09% | 8.12% | 10.94% | 1.65% | 59.33% | 22.23% / 54.26% / 23.50% |
| 2023 | 70.91% | 54.23% | 8.71% | 4.89% | 7.93% | 12.77% | 2.36% | 63.36% | 19.36% / 60.08% / 20.57% |
| 2024 | 73.31% | 57.28% | 8.52% | 4.75% | 7.37% | 12.83% | 2.03% | 60.00% | 21.98% / 59.88% / 18.14% |
| 2025 | 71.25% | 57.10% | 8.55% | 5.03% | 6.92% | 12.84% | 1.43% | 59.49% | 22.08% / 58.86% / 19.06% |

- **`INTERPRETACIÓN`**: La tabla `ua_armonizado.parquet` cumple íntegramente con todos los dominios y NA estructurales de `DECISIONES` v1.1.2. El aumento no ponderado de medianas en 2023–2025 (`P104`, `C09`, `NUM_PARCELAS`, `P1001A_TOTAL`) refleja el cambio de marco muestral documentado en `DECISIONES §6` y `§9` (y aún no incluye el corte `F6`, reservado para 4.4).

---

### 1.4 A4 — Cuantificación de `CORR-08` (2023–2025) y `CORR-10` (2015–2025)

Scripts: [57_diag_43b2_a3_a4.R](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/57_diag_43b2_a3_a4.R) y [58_diag_43b2_a4_corr10_crudo.R](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/58_diag_43b2_a4_corr10_crudo.R).
Salidas: `v12_43b2_a4_corr08_p146_p145_2023_2025.csv`, `v12_43b2_a4_corr10_llaves_ua_por_anio.csv`, `v12_43b2_a4_corr10_llaves_ua_csv_crudo.csv`.

#### `CORR-08` (`2023–2025`, universo: UA-año `F1–F5` en `v_uas_universo`)
- **`HECHO`** En los tres años, el conjunto de UAs con `P146_SUP_ha` no nulo coincide exactamente `1:1` con el de `P145` no nulo (y todos son `> 0`), sin ningún caso con `NUM_PARCELAS > 500` tras sumar `P145`:

| Año | UAs universo | UAs con `P146` y `P145` no nulos (`%`) | `SUM(P104)` antes → después (ha) | `Δ P104` total (`%`) | `Δ P104` afectadas (media / med / p99 / máx ha) | `SUM(PARC)` antes → después | `Δ PARC` total (`%`) | `Δ PARC` afectadas (media / med / máx) |
|---:|---:|---:|---|---:|---|---:|---:|---|
| 2023 | 26,851 | **372** (`1.3854%`) | `406,578.2 → 407,274.2` | `+695.99` (`+0.1712%`) | `1.871 / 0.50 / 21.74 / 40.0` | `102,611 → 103,065` | `+454` (`+0.4424%`) | `1.220 / 1 / 5` |
| 2024 | 34,074 | **523** (`1.5349%`) | `407,351.9 → 408,355.5` | `+1,003.66` (`+0.2464%`) | `1.919 / 0.75 / 19.56 / 45.0` | `126,670 → 127,305` | `+635` (`+0.5013%`) | `1.214 / 1 / 7` |
| 2025 | 34,574 | **444** (`1.2842%`) | `381,077.4 → 381,922.7` | `+845.23` (`+0.2218%`) | `1.904 / 0.50 / 15.86 / 80.0` | `122,616 → 123,138` | `+522` (`+0.4257%`) | `1.176 / 1 / 6` |

#### `CORR-10` (`2015–2025`, llaves UA distintas antes vs después de normalizar `UA`)
- **`HECHO`** Dado que `R/10_ingesta.R` ya normalizó `UA` al construir `ena_raw`, se midió `CORR-10` tanto en **`data/raw` (CSV crudos)** como en **`ena_raw`**:

| Año | Filas `F1–F3` con cero izq. en `UA` (CSV crudo) | Llaves `F1–F3` antes → después (CSV crudo) | Colapsadas `F1–F3` (CSV) | Llaves `F1–F5` antes → después (CSV crudo) | Filas con cero izq. en `ena_raw` |
|---:|---:|---|---:|---|---:|
| 2015 | 242,125 | `27,731 → 27,731` | 0 | `24,584 → 24,584` | 0 |
| 2016 | 0 | `28,112 → 28,112` | 0 | `25,579 → 25,579` | 0 |
| 2017 | 0 | `28,136 → 28,136` | 0 | `25,406 → 25,406` | 0 |
| 2018 | 0 | `28,110 → 28,110` | 0 | `25,188 → 25,188` | 0 |
| 2019 | 0 | `28,037 → 28,037` | 0 | `25,279 → 25,279` | 0 |
| **2021** | **9,502** | **`68,841 → 68,832`** | **9** | `25,591 → 25,591` | 0 |
| 2022 | 0 | `30,289 → 30,289` | 0 | `27,178 → 27,178` | 0 |
| 2023 | 559,717 | `30,526 → 30,526` | 0 | `26,851 → 26,851` | 0 |
| 2024 | 756,815 | `37,514 → 37,514` | 0 | `34,074 → 34,074` | 0 |
| 2025 | 2,254,089 | `38,449 → 38,449` | 0 | `34,574 → 34,574` | 0 |

- **`INTERPRETACIÓN`**: En los CSV crudos, `2021` es el único año que mezcla `UA` con y sin ceros a la izquierda (`9,502` filas `F1–F3` con cero a la izquierda), provocando el **colapso real de `9` llaves UA en `2021`** (`68,841 → 68,832`), exactamente el riesgo latente documentado en `DECISIONES §8 CORR-10`. En `ena_raw`, `10_ingesta.R` ya eliminó los ceros a la izquierda (`0` filas pendientes) y `sql/01_llave_ua.sql` reaplica la normalización de forma defensiva.

---

### 1.5 Compuerta A → B

- **`HECHO`** A1 (`0` grupos idénticos en los 10 años sin columnas técnicas), A2 (`0` filas de las 333 de 2018 en UAs válidas y `0` datos de superficie/UA) y A3 (`0` valores fuera de dominio y NA estructurales 100% conformes) confirman íntegramente `docs/DECISIONES_VARIABLES_ENA.md` v1.1.2.
- **Veredicto:** **`PASA`** — habilitada la **PARTE B**.

---

## 2. PARTE B (Solo `R/` y `tests/`) — Refactorización B1 y Auditoría `lintr` B2

### 2.1 B1 — Refactorización de `R/11_armonizar.R` (< 300 líneas) y demostración `all.equal`

- **`HECHO`** Antes de tocar `R/11_armonizar.R`, se respaldaron ambos Parquet en `diagnosticos/cache/`:
  - `diagnosticos/cache/v12_backup_ua_armonizado.parquet` (`4,037,570` bytes)
  - `diagnosticos/cache/v12_backup_cultivos_superficie_armonizado.parquet` (`11,727,463` bytes)
- **`HECHO`** Se refactorizó [R/11_armonizar.R](file:///c:/Users/pc/Downloads/data_science/Data_Science_/R/11_armonizar.R) de **`304` a `294` líneas** eliminando duplicación de SQL:
  - Helper interno `sql_join_llave_ua(a, b)` reutilizado en los 3 joins de llave UA (`auditar_conflictos_ua` y `auditar_correcciones_43b`).
  - Generación programática de `COUNT(DISTINCT ...)` y `SUM(CASE WHEN d_... > 1 ...)` sobre un único vector nombrado `exprs_ua` en `auditar_conflictos_ua()`.
  - Extracción de `exportar_salidas_armonizacion()` y helper local `contar()` en `ejecutar_armonizacion_ua()`.
- **`HECHO`** Se re-ejecutó `Rscript diagnosticos/55_ejecutar_43b_armonizar.R` (`27.29 s`, código de salida `0`, todas las validaciones y contrastes idénticos: `274,304` UAs, `1,228,995` cultivos, `0` conflictos, `C09 > 50` 10/10 exacto, `CORR-04` `4,634 / 113`, `CORR-12` `8`).
- **`HECHO`** Salida real de [59_verificar_43b2_b1_all_equal.R](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/59_verificar_43b2_b1_all_equal.R) (`all.equal` contra las copias en `diagnosticos/cache/`):
  ```text
  === B1: COMPARACION all.equal DE PARQUET ANTES VS DESPUES ===
  ua_armonizado.parquet: filas=274304/274304 | cols=21/21
    - all.equal (default tol=1.49e-8): TRUE
    - all.equal (tol=0): Component "C09": Mean relative difference: 7.892005e-16
    - C09 max_abs_diff=1.776e-15 | n_diff_gt_0=2 | n_diff_gt_1e-12=0 | identico_gt50=TRUE
  cultivos_superficie_armonizado.parquet: filas=1228995/1228995 | cols=13/13
    - all.equal (12 cols sustantivas, default tol): TRUE
    - all.equal (12 cols sustantivas, tol=0): TRUE
    - ID_FILA_CULTIVO rango/unicidad: antes=[1..1228995, uniq=1228995] | despues=[1..1228995, uniq=1228995]
  [OK] Ambos Parquet verificados equivalentes (all.equal == TRUE).
  ```
- **`INTERPRETACIÓN`**: Ambos Parquet son equivalentes (`all.equal == TRUE`). Las diferencias de `1.776e-15` (1 ULP IEEE-754) en `2` de `274,304` UAs en `C09` (con `0` diferencias `> 1e-12` e identidad exacta en `C09 > 50`) y la permutación de la clave subrogada `ID_FILA_CULTIVO = ROW_NUMBER() OVER ()` provienen únicamente de la ejecución paralela con `SET preserve_insertion_order = false` en DuckDB, no de ningún cambio de lógica.

---

### 2.2 B2 — Auditoría de los 40 avisos de `lintr`, contraste con commit `809efe1` y propuesta

Script: [60_auditar_43b2_b2_lintr.R](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/60_auditar_43b2_b2_lintr.R).
Salidas: `v12_43b2_b2_lintr_actual.csv`, `v12_43b2_b2_lintr_809efe1.csv`.

#### Conteo por archivo (actual vs commit `809efe1` verificado con `git worktree`)
- **`HECHO`** Salida real de `lintr::lint_dir("R")` + `lintr::lint_dir("tests")` (sin desactivar ningún linter en `.lintr`):

| Archivo | Commit `809efe1` | Árbol actual `4.3-B2` | Tipo de linter |
|---|---:|---:|---|
| `R/10_ingesta.R` | **10** | **10** | `object_usage_linter` |
| `R/11_armonizar.R` | *(no existía)* | **25** | `object_usage_linter` |
| `tests/testthat/test-11_armonizar.R` | *(no existía)* | **5** | `object_usage_linter` |
| `R/utils_io.R`, `R/utils_validacion.R`, `tests/testthat/test-10_ingesta.R`, `test-utils_io.R`, `test-utils_validacion.R` | **0** | **0** | — |
| **Total** | **10** | **40** | **100% `object_usage_linter` (`0` de estilo/sintaxis/longitud)** |

#### Listado completo de los 40 avisos en el árbol actual (`salida real de R`)
```text
 1. 10_ingesta.R:9:15 [object_usage_linter] no visible global function definition for 'ruta_proyecto'
 2. 10_ingesta.R:128:15 [object_usage_linter] no visible global function definition for 'interno_escapar_sql'
 3. 10_ingesta.R:157:12 [object_usage_linter] no visible global function definition for 'leer_config'
 4. 10_ingesta.R:167:21 [object_usage_linter] no visible global function definition for 'ruta_proyecto'
 5. 10_ingesta.R:167:21 [object_usage_linter] no visible global function definition for 'ruta_proyecto'
 6. 10_ingesta.R:180:5 [object_usage_linter] no visible global function definition for 'ruta_proyecto'
 7. 10_ingesta.R:182:5 [object_usage_linter] no visible global function definition for 'ruta_proyecto'
 8. 10_ingesta.R:185:10 [object_usage_linter] no visible global function definition for 'abrir_duckdb'
 9. 10_ingesta.R:192:11 [object_usage_linter] no visible global function definition for 'cerrar_duckdb'
10. 10_ingesta.R:212:3 [object_usage_linter] no visible global function definition for 'validar_conteo_filas'
11. 11_armonizar.R:36:31 [object_usage_linter] no visible global function definition for 'ruta_proyecto'
12. 11_armonizar.R:154:3 [object_usage_linter] no visible global function definition for 'validar_conteo_filas'
13. 11_armonizar.R:155:3 [object_usage_linter] no visible global function definition for 'validar_llaves_unicas'
14. 11_armonizar.R:172:3 [object_usage_linter] no visible global function definition for 'validar_rango'
15. 11_armonizar.R:173:3 [object_usage_linter] no visible global function definition for 'validar_rango'
16. 11_armonizar.R:174:3 [object_usage_linter] no visible global function definition for 'validar_valores_permitidos'
17. 11_armonizar.R:176:3 [object_usage_linter] no visible global function definition for 'validar_rango'
18. 11_armonizar.R:178:5 [object_usage_linter] no visible global function definition for 'validar_valores_permitidos'
19. 11_armonizar.R:182:5 [object_usage_linter] no visible global function definition for 'validar_valores_permitidos'
20. 11_armonizar.R:184:5 [object_usage_linter] no visible global function definition for 'validar_na_por_anio'
21. 11_armonizar.R:187:3 [object_usage_linter] no visible global function definition for 'validar_rango'
22. 11_armonizar.R:188:3 [object_usage_linter] no visible global function definition for 'validar_na_por_anio'
23. 11_armonizar.R:190:3 [object_usage_linter] no visible global function definition for 'validar_valores_permitidos'
24. 11_armonizar.R:192:3 [object_usage_linter] no visible global function definition for 'validar_valores_permitidos'
25. 11_armonizar.R:194:3 [object_usage_linter] no visible global function definition for 'validar_rango'
26. 11_armonizar.R:209:3 [object_usage_linter] no visible global function definition for 'asegurar_directorio'
27. 11_armonizar.R:213:5 [object_usage_linter] no visible global function definition for 'interno_escapar_sql'
28. 11_armonizar.R:225:5 [object_usage_linter] no visible global function definition for 'ruta_proyecto'
29. 11_armonizar.R:227:5 [object_usage_linter] no visible global function definition for 'ruta_proyecto'
30. 11_armonizar.R:230:5 [object_usage_linter] no visible global function definition for 'ruta_resultados'
31. 11_armonizar.R:232:5 [object_usage_linter] no visible global function definition for 'asegurar_directorio'
32. 11_armonizar.R:232:25 [object_usage_linter] no visible global function definition for 'ruta_proyecto'
33. 11_armonizar.R:258:28 [object_usage_linter] no visible global function definition for 'leer_config'
34. 11_armonizar.R:263:10 [object_usage_linter] no visible global function definition for 'abrir_duckdb'
35. 11_armonizar.R:264:11 [object_usage_linter] no visible global function definition for 'cerrar_duckdb'
36. testthat/test-11_armonizar.R:73:10 [object_usage_linter] no visible global function definition for 'abrir_duckdb'
37. testthat/test-11_armonizar.R:74:11 [object_usage_linter] no visible global function definition for 'cerrar_duckdb'
38. testthat/test-11_armonizar.R:75:3 [object_usage_linter] no visible global function definition for 'cargar_vistas_armonizacion'
39. testthat/test-11_armonizar.R:79:12 [object_usage_linter] no visible global function definition for 'auditar_conflictos_ua'
40. testthat/test-11_armonizar.R:80:12 [object_usage_linter] no visible global function definition for 'auditar_correcciones_43b'
```

- **`INTERPRETACIÓN` y PROPUESTA DE SOLUCIÓN (sin desactivar el linter):**
  - **Causa exacta:** Los **40/40 avisos** son funciones definidas en otros archivos del propio proyecto (`R/utils_io.R`, `R/utils_validacion.R` y `R/11_armonizar.R`). Al no existir `DESCRIPTION` en la raíz, `lintr::object_usage_linter()` analiza cada archivo de forma aislada con `codetools::checkUsage()`, que desconoce los símbolos definidos en archivos hermanos cargados mediante `source()`.
  - **Propuesta (sin desactivar `object_usage_linter`):**
    1. **Opción recomendada — `DESCRIPTION` mínimo (Research Compendium):** Añadir un archivo `DESCRIPTION` mínimo en la raíz (sin instalar paquetes adicionales). Con `DESCRIPTION`, `lintr::lint_package()` (o `lint_dir()` tras cargar el espacio de nombres) resuelve las funciones compartidas dentro de `R/`, elimina los 35 falsos positivos de `R/` manteniendo 100% activo `object_usage_linter` para detectar errores reales (variables no definidas o typos), y permite usar `pkgload::load_all()` en tests y en `_targets.R`.
    2. **Complemento para `tests/testthat/test-11_armonizar.R` (5 avisos):** Al adoptar `DESCRIPTION`, los tests cargan las funciones del proyecto automáticamente; alternativamente, manteniendo `source()`, se puede inyectar el entorno de utilidades en `ejecutar_vistas_en_db()` o cargar el namespace del compendio en `tests/testthat/helper-setup.R`.

---

### 2.3 Salida real de `testthat::test_dir('tests/testthat', reporter = 'summary')`

- **`HECHO`** Todos los tests aprobados (**`140 / 140`**, `0` fallos):
  ```text
  10_ingesta: ...............................
  11_armonizar: ............................
  utils_io: ........................................
  utils_validacion: .........................................

  ══ DONE ════════════════════════════════════════════════════════════════════════
  ```

---

## 3. Conteo de Líneas (`wc -l`) de Archivos Tocados y `git status` Final

- **`HECHO`** Conteo exacto de líneas de los archivos modificados o creados en 4.3-B2:
  ```text
    294 R/11_armonizar.R
    409 diagnosticos/56_diag_43b2_a1_a2.R
    288 diagnosticos/57_diag_43b2_a3_a4.R
    145 diagnosticos/58_diag_43b2_a4_corr10_crudo.R
     92 diagnosticos/59_verificar_43b2_b1_all_equal.R
     58 diagnosticos/60_auditar_43b2_b2_lintr.R
  ```
- **`HECHO`** `git worktree` temporal `diagnosticos/cache/wt_809efe1` eliminado limpiamente (`git worktree list` muestra solo `main` en `809efe1`).
- **`HECHO`** Salida real de `git status -s` (sin commit):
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
  ?? diagnosticos/56_diag_43b2_a1_a2.R
  ?? diagnosticos/57_diag_43b2_a3_a4.R
  ?? diagnosticos/58_diag_43b2_a4_corr10_crudo.R
  ?? diagnosticos/59_verificar_43b2_b1_all_equal.R
  ?? diagnosticos/60_auditar_43b2_b2_lintr.R
  ?? diagnosticos/INFORME_4_3B.md
  ?? diagnosticos/INFORME_4_3B2.md
  ?? diagnosticos/salidas/v11_43b_*.csv (12 archivos)
  ?? diagnosticos/salidas/v12_43b2_*.csv (17 archivos)
  ?? results/10_ingesta/
  ?? results/11_armonizar/
  ?? sql/01_llave_ua.sql
  ?? sql/02_superficies_ua.sql
  ?? sql/03_variables_ua.sql
  ?? sql/04_superficie_cultivo.sql
  ?? tests/testthat/test-11_armonizar.R
  ```

---

## 4. Checklist Final

| # | Requisito del Paso 4.3-B2 | Estado |
|---|---|---|
| 1 | Lectura de `DECISIONES` v1.1.2 e `INFORME_4_3B.md`; control `git log --oneline -1 = 809efe1`; solo R; DuckDB `read_only = TRUE` y `memory_limit='3GB'`; sin commit; sin instalar paquetes | **cumplido** |
| 2 | A1: V1(b,c) repetido sin `ID_REGISTRO_ENA2025` ni `FILA_ORIGEN`, demostración empírica de generación, revisión de otras columnas técnicas en 2025 y 2014–2024, reporte anual (`0` grupos idénticos; R4 sin cambios) | **cumplido** |
| 3 | A2: Auditoría de las `333` filas con `CODIGO` nulo en 2018 (`RESFIN = NULL`, 6 cols geográficas, `0` en UAs válidas, `0` datos de superficie/UA) | **cumplido** |
| 4 | A3: Perfil completo por año y variable de `ua_armonizado.parquet` (numéricas, categóricas, `0` fuera de dominio, NA estructurales confirmados) | **cumplido** |
| 5 | A4: `CORR-08` (2023–2025: `372 / 523 / 444` UAs afectadas y efecto en `P104_SUP_ha` y `NUM_PARCELAS`) y `CORR-10` (antes vs después por año en CSV crudos — `9` llaves colapsadas en 2021 — y en `ena_raw`) | **cumplido** |
| 6 | Evaluación de compuerta A → B (ningún hallazgo contradice `DECISIONES` v1.1.2) | **cumplido** |
| 7 | B1: `R/11_armonizar.R` en `< 300` líneas (`294` líneas) sin duplicar código, respaldo previo en `diagnosticos/cache/` y equivalencia demostrada con `all.equal == TRUE` | **cumplido** |
| 8 | B2: 40 avisos de `lintr` detallados por archivo, contraste con `809efe1` vía `git worktree` (`10` avisos en `10_ingesta.R`), propuesta de solución sin desactivar el linter, `testthat` (`140/140`) y `lintr` ejecutados | **cumplido** |
| 9 | Informe `diagnosticos/INFORME_4_3B2.md` con salida real de R, `HECHO` vs `INTERPRETACIÓN`, `wc -l`, `git status` y checklist final | **cumplido** |
