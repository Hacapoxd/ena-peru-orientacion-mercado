# INFORME PASO 5 — Partición temporal, `UPM_GRUPO` y folds de validación cruzada (`R/20_particion.R`)

- **Fecha:** 2026-12-07
- **Norma vigente:** `docs/DECISIONES_VARIABLES_ENA.md` **v1.2.3** (commit `7dc9485`, actualizada antes del código)
- **Implementación y tests:** `R/20_particion.R`, `_targets.R`, `tests/testthat/test-20_particion.R` (commit `b3f1991`)
- **Diagnóstico previo:** `diagnosticos/85_diag_5_particion_upm.R`
- **Verificación integral:** `diagnosticos/86_verificar_5_particion.R`
- **Entorno:** R 4.6.1, `renv` 1.3.1, DuckDB 2.0.0 (`memory_limit='3GB'`, `threads=4`), `targets`, `testthat` 3.3.2, `lintr` 3.4.0.

---

## 1. Resumen ejecutivo (HECHO vs INTERPRETACIÓN)

### HECHO (verificado en datos reales y tests)
- Sobre `data/processed/ena_dataset_modelo_deflactado.parquet` (`1,218,953` filas, `39` columnas, MD5 `2da47d2ca6a10253226fadce192ebaf3`) se derivaron exactamente `2` columnas estructurales (`MARCO` y `UPM_GRUPO`), produciendo `41` columnas idénticas en las cuatro particiones:
  - `data/processed/ena_train.parquet`: **908,182 filas** (`204,770` UAs, años `2015–2019, 2021–2023`).
  - `data/processed/ena_valid.parquet`: **158,988 filas** (`33,612` UAs, año `2024`).
  - `data/processed/ena_test.parquet`: **151,783 filas** (`34,112` UAs, año `2025`).
  - `data/processed/ena_train_sens2023.parquet`: **111,788 filas** (`26,515` UAs, `6,955` `UPM_GRUPO`, año `2023`, subconjunto exacto de `train`).
- `908,182 + 158,988 + 151,783 = 1,218,953`, con **0** solapamientos de `ID_FILA_CULTIVO` y **0** valores nulos/vacíos en `UPM`.
- El prefijo de marco (`CONGLOMERADO_<UPM>` para `ANIO <= 2022` y `NSEGM_<UPM>` para `ANIO >= 2023`) eliminó las **3,930 colisiones** de códigos `UPM` crudos entre CENAGRO (`4,823` UPMs) y MIDAGRI (`24,453` segmentos `NSEGM`).
- En el marco MIDAGRI (`2023–2025`), todos los `24,453` segmentos `NSEGM` aparecen en **exactamente 1 año** (`upm_tr_va = 0`, `upm_tr_te = 0`, `upm_va_te = 0`). Las particiones `Train`, `Valid` y `Test` son **100 % disjuntas espacialmente**.
- El factor oficial `PESO` se preservó sin ninguna transformación (`max_diff_peso = 0`, `diff_na_peso = 0`).
- Se generaron dos tablas reproducibles de folds CV (`semilla_global = 42`, sin tocar `2024–2025` ni `ORIENTACION_MERCADO`):
  - `data/processed/ena_folds_rolling.parquet`: **4 folds expansivos** (`<=2018 -> 2019`, `<=2019 -> 2021`, `<=2021 -> 2022`, `<=2022 -> 2023`) con sub-split interno `85 % fit / 15 % early_stop` agrupado por `UPM_GRUPO` (**0** duplicados de `UPM_GRUPO` por fold y cobertura **100 %** de UPMs de entrenamiento).
  - `data/processed/ena_folds_sens2023.parquet`: **5-fold GroupKFold** sobre `6,955` `UPM_GRUPO` de `2023` (`1,391` UPMs exactos por fold, **0** solapamiento).
- `targets::tar_make()` ejecutó únicamente los **3 targets nuevos** (`particion_parquets`, `folds_cv_parquets`, `tabla_resumen_particion`) en `7.6 s`, saltando los **20 targets previos** (`20 skipped`). La prueba de regeneración autónoma tras borrar `results/20_particion/tablas/resumen_particion.csv` regeneró el archivo ejecutando solo `tabla_resumen_particion` (`1 completed, 22 skipped`).
- Estado de calidad final: `targets::tar_outdated() == character(0)`, `lintr = 0` (`R`, `tests`, `_targets.R`), `testthat = 44 bloques / 431 aserciones pasadas / 0 fallos / 0 errores`.

### INTERPRETACIÓN (implicancias metodológicas)
- Mantener los 4 folds Rolling CV **sin purgar UPMs repetidas** (en vez de descartar hasta el `99.08 %` de las filas de validación en `fold_2_2021`) preserva la estructura real de muestra panel/rotativa del marco CENAGRO y evita sesgar la selección por año; además, `fold_4_2023` (`0 %` solapamiento espacial) refleja exactamente la transición de marco (`CONGLOMERADO -> NSEGM`) que ocurrirá al evaluar sobre `Valid 2024` y `Test 2025`.
- Preservar `PESO` oficial intacto en `20_particion.R` es indispensable para que el Paso 6 (`R/30_eda.R`, diseño muestral con `survey`) produzca estimaciones poblacionales válidas, dejando cualquier normalización o acotamiento de cola extrema de `2023` (`p99 = 1,033.99`, `max = 25,615.79`) exclusivamente para el entrenamiento de modelos (Etapa 40) según lo documentado en `DECISIONES v1.2.3 §7`.

---

## 2. Hallazgos del diagnóstico previo (`diagnosticos/85_diag_5_particion_upm.R`)

### 2.1 Conteos estructurales por partición y año (`diag5_conteos_particion.csv`)

| PARTICION | ANIO | MARCO | n_filas | n_uas | n_upms | n_upm_na |
|---|---:|---|---:|---:|---:|---:|
| train | 2015 | CONGLOMERADO | 100,061 | 24,526 | 2,062 | 0 |
| train | 2016 | CONGLOMERADO | 116,527 | 25,507 | 2,062 | 0 |
| train | 2017 | CONGLOMERADO | 120,029 | 25,340 | 2,058 | 0 |
| train | 2018 | CONGLOMERADO | 117,294 | 25,098 | 2,062 | 0 |
| train | 2019 | CONGLOMERADO | 115,757 | 25,208 | 2,073 | 0 |
| train | 2021 | CONGLOMERADO | 121,660 | 25,500 | 2,072 | 0 |
| train | 2022 | CONGLOMERADO | 105,066 | 27,076 | 2,087 | 0 |
| train | 2023 | NSEGM | 111,788 | 26,515 | 6,955 | 0 |
| valid | 2024 | NSEGM | 158,988 | 33,612 | 8,720 | 0 |
| test | 2025 | NSEGM | 151,783 | 34,112 | 8,778 | 0 |

### 2.2 Solapamiento espacial dentro de Rolling CV (`diag5_rolling_cv_solapamiento.csv`)

| fold | train_max | val_anio | n_filas_tr | n_upms_tr | n_filas_va | n_upms_va | n_upms_solapadas | pct_upms_va_solap | pct_filas_va_solap | pct_filas_tr_solap |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| fold_1_2019 | 2018 | 2019 | 453,911 | 2,926 | 115,757 | 2,073 | 1,636 | 78.92 % | 79.21 % | 54.15 % |
| fold_2_2021 | 2019 | 2021 | 569,668 | 3,363 | 121,660 | 2,072 | 2,047 | 98.79 % | 99.08 % | 62.58 % |
| fold_3_2022 | 2021 | 2022 | 691,328 | 3,388 | 105,066 | 2,087 | 652 | 31.24 % | 30.25 % | 22.68 % |
| fold_4_2023 | 2022 | 2023 | 796,394 | 4,823 | 111,788 | 6,955 | 0 | 0.00 % | 0.00 % | 0.00 % |

### 2.3 Distribución de `PESO` y prevalencia de `ORIENTACION_MERCADO` solo en Train (`ANIO <= 2023`, `diag5_train_pesos_y_objetivo.csv`)

| ANIO | MARCO | n_filas | suma_peso | peso_min | peso_mediana | peso_p99 | peso_max | pct_vende_sin_peso | pct_vende_ponderado | pct_peso_total_train |
|---:|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 2015 | CONGLOMERADO | 100,061 | 8,154,646.9 | 4.6923 | 70.64 | 315.40 | 495.64 | 43.91 % | 39.01 % | 10.99 % |
| 2016 | CONGLOMERADO | 116,527 | 9,356,984.3 | 4.3571 | 69.85 | 289.62 | 433.68 | 42.53 % | 38.58 % | 12.61 % |
| 2017 | CONGLOMERADO | 120,029 | 9,627,882.1 | 4.6923 | 70.64 | 289.12 | 495.64 | 41.25 % | 36.94 % | 12.97 % |
| 2018 | CONGLOMERADO | 117,294 | 9,603,735.4 | 4.6923 | 70.64 | 289.62 | 433.68 | 41.37 % | 37.26 % | 12.94 % |
| 2019 | CONGLOMERADO | 115,757 | 9,685,344.3 | 4.3571 | 70.64 | 311.90 | 433.68 | 40.73 % | 35.63 % | 13.05 % |
| 2021 | CONGLOMERADO | 121,660 | 10,367,064.8 | 6.0714 | 74.20 | 291.66 | 444.61 | 41.36 % | 36.46 % | 13.97 % |
| 2022 | CONGLOMERADO | 105,066 | 8,440,981.9 | 6.3500 | 63.12 | 288.52 | 337.89 | 48.39 % | 41.88 % | 11.37 % |
| 2023 | NSEGM | 111,788 | 8,993,990.1 | 0.0000 | 14.74 | 1,033.99 | 25,615.79 | 45.34 % | 42.77 % | 12.12 % |

*(Regla anti-fuga respetada: no se consultaron ni imprimieron estadísticos de `ORIENTACION_MERCADO` ni de `PESO` para `2024` ni `2025`.)*

---

## 3. Artefactos generados y hashes MD5

| Archivo | Tamaño (bytes) | MD5 |
|---|---:|---|
| `data/processed/ena_train.parquet` | 10,780,734 | `ec7ebae97bb9b4fdc87754fe4ef610cc` |
| `data/processed/ena_valid.parquet` | 2,113,036 | `3e75a70500003034001f94993b8601de` |
| `data/processed/ena_test.parquet` | 2,193,288 | `b31f065b723eb92d0fc39b548790fdcd` |
| `data/processed/ena_train_sens2023.parquet` | 1,566,093 | `ad08593a193b6eb3be47bf8ff2ace68a` |
| `data/processed/ena_folds_rolling.parquet` | 23,074 | `5c9a249b960d94cc7969b5bd8947d5a3` |
| `data/processed/ena_folds_sens2023.parquet` | 11,862 | `49ce88b857a74d58b307b0825d7ca56c` |
| `results/20_particion/tablas/resumen_particion.csv` | 558 | `972fc4c3fb50e06b83029a367bf858af` |
| `results/20_particion/tablas/resumen_folds_rolling.csv` | 345 | `c9de109a42299d9e5935dde07292bf02` |
| `results/20_particion/tablas/resumen_folds_sens2023.csv` | 106 | `6b144ac93e376562080e5f1f95032499` |

---

## 4. Tablas resumen de folds CV exportadas

### 4.1 `results/20_particion/tablas/resumen_folds_rolling.csv`

| fold | train_max | val_anio | n_filas_fit | n_filas_es | n_filas_val | n_upm_fit | n_upm_es | n_upm_val |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| fold_1_2019 | 2018 | 2019 | 387,018 | 66,893 | 115,757 | 2,487 | 439 | 2,073 |
| fold_2_2021 | 2019 | 2021 | 486,457 | 83,211 | 121,660 | 2,859 | 504 | 2,072 |
| fold_3_2022 | 2021 | 2022 | 588,905 | 102,423 | 105,066 | 2,880 | 508 | 2,087 |
| fold_4_2023 | 2022 | 2023 | 681,794 | 114,600 | 111,788 | 4,100 | 723 | 6,955 |

### 4.2 `results/20_particion/tablas/resumen_folds_sens2023.csv`

| fold_id | n_filas | n_upm_grupos |
|---:|---:|---:|
| 1 | 22,627 | 1,391 |
| 2 | 21,695 | 1,391 |
| 3 | 21,845 | 1,391 |
| 4 | 22,478 | 1,391 |
| 5 | 23,143 | 1,391 |

---

## 5. Salidas literales de ejecución y verificación

### 5.1 Gate pre-`tar_make()`
```text
=== 1. Line counts ===
  R/20_particion.R: 271 lines
  tests/testthat/test-20_particion.R: 120 lines
  _targets.R: 256 lines

=== 2. lintr ===
  R: 0 | tests: 0 | _targets.R: 0

=== 3. tar_outdated ===
[1] "tabla_resumen_particion" "folds_cv_parquets"      
[3] "particion_parquets"     
```

### 5.2 Ejecución de `targets::tar_make()` y prueba de regeneración autónoma
```text
INFO [2026-12-07 16:30:55] Etapa 20 particiones OK: train=908182, valid=158988, test=151783, sens2023=111788
✔ particion_parquets completed [1.1s, 16.65 MB]
INFO [2026-12-07 16:30:55] Etapa 20 folds CV OK: rolling=14500 asignaciones UPM, sens2023=6955 UPM
✔ folds_cv_parquets completed [250ms, 34.94 kB]
✔ tabla_resumen_particion completed [310ms, 1.01 kB]
✔ ended pipeline [7.6s, 3 completed, 20 skipped]

Archivo borrado: results/20_particion/tablas/resumen_particion.csv
tar_outdated(): [1] "tabla_resumen_particion"
✔ tabla_resumen_particion completed [360ms, 1.01 kB]
✔ ended pipeline [6.2s, 1 completed, 22 skipped]
tar_outdated() final: character(0)
```

### 5.3 Verificación integral (`Rscript diagnosticos/86_verificar_5_particion.R`)
```text
Columnas: src=39, train=41, valid=41, test=41, sens2023=41
   n_src   n_tr   n_va   n_te   n_sn
 1218953 908182 158988 151783 111788
 id_tr_va id_tr_te id_va_te upm_tr_va upm_tr_te upm_va_te sn_anio_mal sn_diff_tr
        0        0        0         0         0         0           0          0
 marco_mal upm_pref_mal max_diff_peso diff_na_peso
         0            0             0            0
 n_dup_upm_en_fold n_folds_cob_mal
                 0               0
 n_filas_fs n_upm_fs n_folds_fs n_upm_sn fs_extra sn_faltante
       6955     6955          5     6955        0           0
lintr: R=0 | tests=0 | _targets.R=0
RESUMEN TESTTHAT: bloques=44 | passed=431 | failed=0 | error=0 | skipped=0
=== VERIFICACION PASO 5 COMPLETADA OK ===
```

---

## 6. Autochequeo contra las reglas del proyecto

| Regla | Estado | Evidencia |
|---|---|---|
| 100 % R, cero Python, cero instalación de paquetes | CUMPLE | Solo R + DuckDB/targets/testthat/lintr del `renv` existente |
| Norma actualizada antes del código | CUMPLE | `docs/DECISIONES_VARIABLES_ENA.md` v1.2.3 en commit `7dc9485`, previo a `b3f1991` |
| Archivos `<= 300` líneas y funciones `<= 100` líneas | CUMPLE | `R/20_particion.R` = 271 líneas (función máx. 84 líneas); `test-20_particion.R` = 120 líneas |
| Reutilización de `R/utils_io.R` sin duplicación | CUMPLE | Usa `crear_vista_parquet()`, `copiar_a_parquet()`, `escribir_parquet_duckdb()`, `interno_duckdb_memoria()` |
| Cero invalidación de targets previos (`config.yml` intacto) | CUMPLE | `tar_make()` reportó `3 completed, 20 skipped` |
| Regeneración autónoma de `tabla_resumen_particion` | CUMPLE | Probada borrando `resumen_particion.csv` (`1 completed, 22 skipped`) |
| Anti-fuga estricto en `2024–2025` | CUMPLE | `construir_folds_cv()` solo lee `ena_train`/`ena_train_sens2023` (`ANIO <= 2023`); `exportar_resumen_particion()` solo computa conteos estructurales |
| `lintr == 0` y suite completa `testthat` verde | CUMPLE | `lintr = 0`; `testthat = 44 bloques / 431 passed / 0 failed / 0 error` |
| `docs/CONTEXTO_*` editados por el usuario sin tocar | CUMPLE | `git add` ejecutado exclusivamente con rutas explícitas |

---

## 7. Lo NO verificado en este paso

1. No se entrenó todavía ningún modelo ni receta de preprocesamiento sobre los folds generados (`ena_folds_rolling.parquet`, `ena_folds_sens2023.parquet`); su uso efectivo como índice de entrenamiento/validación se verificará en las Etapas 35–40.
2. No se inspeccionó la distribución de `PESO` ni de `ORIENTACION_MERCADO` en `ena_valid.parquet` (`2024`) ni en `ena_test.parquet` (`2025`), deliberadamente por política anti-fuga.
3. El acotamiento/normalización opcional de los pesos extremos de `2023` (`P3`) para optimización de pérdida en modelos no se aplicó aquí; se conserva `PESO` oficial intacto para el EDA muestral (Paso 6).

---

## 8. Trazabilidad de commits (Paso 5)

1. `7dc9485` — `docs: DECISIONES v1.2.3 (Paso 5: Rolling CV 4 folds + early_stop UPM_GRUPO y GroupKFold 2023)`
2. `b3f1991` — `feat(5): particion temporal, UPM_GRUPO, folds CV y tests (R/20_particion)`
3. *(Siguiente commit)* — `docs(5): informe, diagnostico y verificaciones de particion`
