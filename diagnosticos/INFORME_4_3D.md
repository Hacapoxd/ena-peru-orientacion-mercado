# INFORME PASO 4.3-D — Base armonizada separada, verificación final, trazabilidad, CORR-15 y cierre de 4.3

**Fecha:** 2026-12-05  
**Norma rectora verificada:** `docs/DECISIONES_VARIABLES_ENA.md` (**v1.1.2**) y `docs/CONTEXTO_PROYECTO_ENA.md` (§8).  
**Commits de cierre de 4.3:**
- Código, SQL, pipeline, trazabilidad, diccionario y diagnósticos 4.3-C/D: **`2b4b837`** (`feat(4.3): armonizacion completa en ena_armonizado.duckdb, trazabilidad y CORR-15`, 51 archivos).
- Informe de cierre (este archivo, segundo commit): **`docs(4.3-D): informe de cierre`** (hash reportado en `git log --oneline -4` al cerrar E4).

---

## 1. Control inicial (Fase 0) y hashes MD5 de referencia

- **0.1 Control git:** `HEAD` inicial = **`de0f56e`** (`feat(4.3-B): llave UA, variables de UA y superficies`). `git status --porcelain` coincidió exactamente con la sección 6 de `diagnosticos/INFORME_4_3C.md` (42 líneas esperadas, sin cambios ajenos). `DECISIONES_VARIABLES_ENA.md` confirmado en **v1.1.2**.
- **0.2 Tests y lintr iniciales:** `testthat::test_dir("tests/testthat")` = **`173` aprobados, `0` fallos** (`10_ingesta`: 31, `11_armonizar`: 28, `11_armonizar_43c`: 32, `utils_io`: 41, `utils_validacion`: 41). `lintr` = **`46`** avisos, todos `object_usage_linter` (`0` de otro tipo).
- **0.3 Hashes MD5 de referencia** (`diagnosticos/64_fase0_hashes_43d.R` -> `diagnosticos/salidas/43d_03_hashes_referencia.csv`, método determinístico de 4.3-C):

| Tabla armonizada | Filas | Cols | MD5 de referencia (Fase 0.3) |
|---|---:|---:|---|
| `ua_armonizado` | 274,304 | 21 | `32ada317af2cd55321c3a60c5b272162` |
| `cultivos_superficie_armonizado` | 1,228,995 | 13 | `50c740279db535e2169ce7104ba5242f` |
| `titular_armonizado` | 274,304 | 11 | `2e593db09cba5227cae8a0aa955b2b95` |
| `insumos_cap200e_armonizado` | 940,790 | 12 | `9fa537dd2ad295ea5d0359447b94b390` |
| `cultivo_armonizado` | 1,228,995 | 41 | `b893f186f817966de39d6ad29590e914` |

---

## 2. Archivos creados o modificados en 4.3-D (y núcleo 4.3 en `2b4b837`)

Ningún archivo nuevo o de código R/SQL/tests supera 300 líneas ni tiene funciones > ~100 líneas.

| Archivo | Estado en 4.3-D | Líneas | Función más larga (líneas) | Propósito |
|---|---|---:|---|---|
| `_targets.R` | Creado | 76 | n/a (lista de targets) | Pipeline reproducible `10_ingesta` -> `11_armonizar` + `CORR-15` |
| `config/config.yml` | Modificado | 70 | n/a | Rutas `duckdb_armonizado`, `diccionario_csv`, `trazabilidad_csv` y `escritor_por_archivo` |
| `config/variables.yml` | Modificado (+3) | 356 | n/a | Añade metadatos de auxiliar `P219_EQUIV_KG` para `CORR-15` (preexistente >300; ver §7) |
| `R/utils_io.R` | Modificado | 282 | `abrir_duckdb` (40) | Política 1 escritor/archivo DuckDB y `generar_diccionario_variables()` |
| `R/11_armonizar.R` | Modificado | 162 | `ejecutar_armonizacion_ua` (59) | Escribe en `ena_armonizado.duckdb` con `ATTACH ... (READ_ONLY)`; sin Parquet intermedio |
| `R/utils_armonizacion.R` | Sin cambios en 4.3-D (4.3-C) | 271 | `auditar_correcciones_43b` (51) | Helpers de validación y auditoría de armonización |
| `docs/diccionario_variables.csv` | Creado | 33 | n/a | Diccionario oficial generado desde `config/variables.yml` (32 variables; `CORR-15`) |
| `docs/trazabilidad.csv` | Creado | 16 | n/a | Trazabilidad `CORR-01` a `CORR-15` (función, SQL, test, target, estado) |
| `tests/testthat/test-utils_io.R` | Modificado (+2) | 137 | n/a | Verifica escritor único en `ena_v2.duckdb` y `ena_armonizado.duckdb` |
| `tests/testthat/test-11_armonizar_43c.R` | Modificado | 223 | n/a | Actualizado para dos archivos DuckDB (`ruta_db` + `ruta_db_armonizado`) |
| `tests/testthat/test-12_trazabilidad_y_contratos.R` | Creado | 161 | n/a | Pruebas D3a–D3e (trazabilidad, `CORR-15`, cobertura `ORDER BY`, escritor único) |
| `diagnosticos/64_fase0_hashes_43d.R` | Creado | 44 | n/a | Hashes MD5 de referencia (Fase 0.3) |
| `diagnosticos/65_verificar_43d_fase_b.R` | Creado | 141 | n/a | Verificaciones B1–B3 |
| `diagnosticos/66_verificar_43d_fase_c.R` | Creado | 284 | n/a | Verificaciones C1–C4 |
| `diagnosticos/salidas/43d_*.csv` (11 archivos) | Creados | 2–102 | n/a | Salidas reproducibles de Fases 0, B y C |

**SQL verificado (sin modificar en 4.3-D):** `sql/01_llave_ua.sql` (87), `02_superficies_ua.sql` (131), `03_ua_armonizado.sql` (61), `04_superficie_cultivo.sql` (40), `05_titular_ua.sql` (43), `06_insumos_cap200e.sql` (22), `07_cultivo_variables.sql` (56), `08_cultivo_armonizado.sql` (61).

---

## 3. Tablas por base DuckDB y limpieza E3

| Base DuckDB (`data/processed/`) | Tamaño final | Único escritor autorizado | Tablas contenidas | Filas | Columnas |
|---|---:|---|---|---:|---:|
| `ena_v2.duckdb` | 282,079,232 B (269.01 MB) | `10_ingesta` | `ena_raw` (única tabla) | 6,091,850 | 79 |
| `ena_armonizado.duckdb` | 126,103,552 B (120.26 MB) | `11_armonizar` | `ua_armonizado` | 274,304 | 21 |
| | | | `cultivos_superficie_armonizado` | 1,228,995 | 13 |
| | | | `titular_armonizado` | 274,304 | 11 |
| | | | `insumos_cap200e_armonizado` | 940,790 | 12 |
| | | | `cultivo_armonizado` | 1,228,995 | 41 |

**Limpieza E3 ejecutada tras commit `2b4b837`:** se eliminaron **5 archivos temporales (715,086,525 B = 681.96 MB)** y la carpeta vacía `data/processed/armonizado/`:
- `data/processed/ena_v2_pre43C.duckdb` (282,341,376 B / 269.26 MB)
- `data/processed/ena_v2_pre43D.duckdb` (408,170,496 B / 389.26 MB)
- `data/processed/armonizado/ua_armonizado.parquet` (2,780,533 B), `cultivos_superficie_armonizado.parquet` (5,306,003 B) y `cultivo_armonizado.parquet` (16,488,117 B).

En `data/processed/` solo permanecen `.gitkeep`, `ENA_2015_2025.duckdb` (base histórica intacta, 175,910,912 B), `ena_v2.duckdb` y `ena_armonizado.duckdb`. Verificación post-limpieza: `targets::tar_outdated()` = **`character(0)`**.

---

## 4. Resultados de verificación (Fases A, B, C y D) con salida real

### Fase A (regeneración completa desde CSV crudos vía `targets::tar_make()`)
- Respaldo previo: `ena_v2.duckdb` renombrada a `ena_v2_pre43D.duckdb` (142.2 GB libres en disco).
- Ejecución desde cero: `✔ ended pipeline [2m 2.3s, 9 completed, 0 skipped]` (`db_ingesta`: `1m 5.4s`; `diccionario_variables`: `130ms`; `db_armonizado`: `46.7s`).
- Parquets intermedios: búsqueda `Select-String` sobre `R/`, `sql/`, `config/`, `tests/` confirmó **0 lectores activos**; se retiró la exportación Parquet de `R/11_armonizar.R`.

### Fase B — Reproducibilidad e inmutabilidad (`diagnosticos/65_verificar_43d_fase_b.R`)

- **B1 (`ena_v2.duckdb` nueva vs `ena_v2_pre43D.duckdb`, `43d_b1_ena_raw_vs_respaldo.csv`):**
  - Tablas en `ena_v2.duckdb`: solo `ena_raw` (`6,091,850` filas x `79` columnas; nombres y tipos de las 79 columnas **idénticos**).
  - Por año (`2015–2019, 2021–2025`), `COUNT(*)`, `SUM(CAST(hash(...) AS HUGEINT))` y `BIT_XOR(hash(...))` coinciden **10/10 años exactos**:
    `2015: 251,795`, `2016: 281,677`, `2017: 284,751`, `2018: 368,718`, `2019: 366,615`, `2021: 374,116`, `2022: 291,667`, `2023: 582,748`, `2024: 844,549`, `2025: 2,445,214` (total `6,091,850`, `coincide_n = coincide_sum = coincide_xor = TRUE` en todos).
- **B2 (`ena_armonizado.duckdb` vs Fase 0.3, `43d_b2_hashes_ena_armonizado.csv`):**
  - Las 5 tablas armonizadas coinciden **5/5** bit a bit con los MD5 de referencia de Fase 0.3 (`ua_armonizado = 32ada317af2cd55321c3a60c5b272162`, `cultivos_superficie_armonizado = 50c740279db535e2169ce7104ba5242f`, `titular_armonizado = 2e593db09cba5227cae8a0aa955b2b95`, `insumos_cap200e_armonizado = 9fa537dd2ad295ea5d0359447b94b390`, `cultivo_armonizado = b893f186f817966de39d6ad29590e914`).
- **B3 (inmutabilidad de archivo `ena_v2.duckdb`, `43d_b3_md5_ena_v2_inmutable.csv`):**
  - MD5 antes de correr solo `11_armonizar`: `330301333ade6583399c3d5f15b85acc`
  - MD5 después de correr solo `11_armonizar` (`48.3 s`): `330301333ade6583399c3d5f15b85acc` (`identico = TRUE`).
- **B4 (comportamiento de `targets`):**
  - Segunda corrida `targets::tar_make()`: `✔ skipped pipeline [421ms, 9 skipped]`; `targets::tar_outdated()` = `character(0)`.
  - Prueba reversible añadiendo un comentario al final de `sql/08_cultivo_armonizado.sql`: `targets::tar_outdated()` devolvió únicamente **`c("arch_sql_armonizar", "db_armonizado")`** (no invalidó `db_ingesta` ni `diccionario_variables`). Al restaurar el archivo exactamente, `tar_outdated()` volvió a `character(0)`.

### Fase C — Verificación final de datos (`diagnosticos/66_verificar_43d_fase_c.R`)

- **C1 (cobertura de variables):** `cultivo_armonizado` contiene **41 columnas**; las **39 exigidas** (24 Ex-Ante, 4 Completo, `ORIENTACION_MERCADO`, `C09`, `UPM`, `PESO`, `ID_FILA_CULTIVO` y llaves/metadatos) están presentes (`0` faltantes). `P1001A_TOTAL` sigue en soles nominales (`max(|P1001A_TOTAL - ena_raw|) = 0`, deflactor pendiente 4.6).
- **C2 — Matriz completa de `% NA` por variable y año (`43d_c2_matriz_na_por_anio.csv`, universo `1,228,995` filas `F4+F5`; NO se calcula ni muestra distribución del objetivo en `2024–2025`):**

| Variable | 2015 | 2016 | 2017 | 2018 | 2019 | 2021 | 2022 | 2023 | 2024 | 2025 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| `P104_SUP_ha` | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `NUM_PARCELAS` | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `P111_1` | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `P204_TIPO` | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `P208` | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `P212` | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `P213` | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `P214` | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `P236` | 0 | 0 | 0 | 0 | 0 | 0.0008 | 0 | 0 | 0 | 0 |
| `P238` | 0 | 0 | 0 | 0 | 0 | 0.0008 | 0 | 0 | 0 | 0 |
| `P240` | 0 | 0 | 0 | 0 | 0 | 0.0008 | 0 | 0 | 0 | 0 |
| `P301A_3` | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `P701` | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `P704` | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `P801` | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `P901` | 0 | 0 | 0 | 0 | 0 | 100 | 0 | 0 | 0 | 0 |
| `P905` | 0 | 0 | 0 | 0 | 0 | 100 | 0 | 0 | 0 | 0 |
| `P1103` | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `P1104_A` | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `P1105` | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `P1106` | 0.002 | 0 | 0 | 0 | 0 | 100 | 0 | 0 | 0 | 0 |
| `P101` | 0.0816 | 0.1383 | 0.1171 | 100 | 0.0688 | 100 | 0.1155 | 0.1077 | 0.106 | 0.0907 |
| `REGION` | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `CCDD` | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `P217_SUP_ha` | 0 | 0 | 0 | 0.0416 | 0.006 | 0.0016 | 0 | 0 | 0 | 0 |
| `PRODUCCION_KG` | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `P1001A_TOTAL` | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `P707_1` | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `UPM` | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `PESO` | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `C09` | 9.9898 | 11.2018 | 5.8076 | 5.6966 | 7.6744 | 7.3768 | 10.1033 | 8.1979 | 6.5829 | 3.368 |
| `ID_FILA_CULTIVO` | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |

- **Desglose de NAs no nulos y dominios (`43d_c2_na_conteos_esperados.csv`, `43d_c2_p217_na_desglose.csv`, `43d_c2_numericas_dominios.csv`, `43d_c2_categoricas_dominios.csv`):**
  - **Numéricas (9 variables, `0` valores fuera de dominio):** `P104_SUP_ha` (`[0.0005, 14004.5]`, `0` NA), `NUM_PARCELAS` (`[1, 135]`, `0` NA), `P1104_A` (`[15, 100]`, `0` NA), `P101` (`[0, 87]`, `241,149` NA = 2018 + 2021 + `1,019` por `P101 > P1104_A` + `1` en 2024 con `P101 = 98 > 89`), `P217_SUP_ha` (`[0.0001, 1000]`, `58` NA = `49` en 2018 [`41 < 0.0001` + `8 CORR-12`] + `7` en 2019 [`< 0.0001`] + `2` en 2021 [`< 0.0001`]), `PRODUCCION_KG` (`[0.1, 30,000,000]`, `0` NA), `P1001A_TOTAL` (`[0, 2,222,400]`, `0` NA), `C09` (`[1.6e-5, 1656.521]`, `90,578` NA preservados por R1), `PESO` (`[2.628e-7, 25615.791]`, `0` NA).
  - **Categóricas (21 variables, `0` códigos fuera de dominio):** todas dentro de `DECISIONES §4`. Únicos NA: `P901` (`122,234`, 2021), `P905` (`122,234`, 2021), `P1106` (`122,236` = `122,234` en 2021 + `2` código `9` en 2015), `P236/P238/P240` (`1` fila en 2021).
- **C3 (`P214` vs `v2_12_p212_p213_p214.csv` y conteo independiente sobre `ena_raw`, `43d_c3_p214_comparacion.csv`):**
  - Totales exactos `cultivo_armonizado` = conteo independiente en `ena_raw` = `v2_12_p212_p213_p214.csv` en **10/10 años**: **`0`: `599,359`**, **`1`: `56,547`**, **`2`: `573,089`** (suma = `1,228,995`; incluye `8` filas permanentes con `P214 = '2'` crudo —`6` en 2022 y `2` en 2025— mapeadas a `0` por regla R6).
  - **Explicación de la diferencia `±1,000` frente a `598,359 / 574,089`:** se comprobó que `INFORME_4_3A_PREARMONIZACION.md` L180 tenía un error aritmético de acarreo manual al sumar los 10 años (`598,359` y `574,089` en lugar de `599,359` y `573,089`), mientras que la tabla anual subyacente y `v2_12_p212_p213_p214.csv` suman exactamente `599,359 / 56,547 / 573,089`.
- **C4 (cifras de control de `CORR-02..08, 10..13`, `43d_c4_control_correcciones.csv`):**

| Corrección | Obtenido en `ena_armonizado.duckdb` | Referencia | Estado |
|---|---|---|---|
| `CORR-02` | `secano=637,473 / riego=591,522` | `637,473 / 591,522` | Coincide |
| `CORR-03` | `2021: 15,247 filas / 2,932 UA` | `15,247 / 2,932` | Coincide |
| `CORR-04` | `2015: 4,634 (P104) / 113 (P217)` | `4,634 / 113` | Coincide |
| `CORR-05` | `P1215A_1` ausente en `ena_raw` (`1,647` en CSV crudo `v2_11c`) | `1,647` (v1/CSV) | Coincide (excluida en ingesta) |
| `CORR-06` | `8,151` filas `EQUIV > 1000` | `8,151` | Coincide |
| `CORR-07` | `58, 72, 66, 90, 71, 91, 102, 336, 462, 462` | Exacta por año | Coincide |
| `CORR-08` | `372, 523, 444` (2023–2025) | `372, 523, 444` | Coincide |
| `CORR-10` | `0` ceros izq. en `ena_raw`; `13` fusionadas en ingesta (`9` en 2021 `F1–F3` + `4` en 2016 `F3`) | `13` (ingesta 4.2-F) | Coincide (conciliado 4.3-C) |
| `CORR-11` | `334` filas edad `98–100` | `334` | Coincide |
| `CORR-12` | `8` filas (solo 2018) | `8` (solo 2018) | Coincide |
| `CORR-13` | `2` filas en 2016 | `2` en 2016 | Coincide |

### Fase D — `CORR-15`, trazabilidad, tests y `lintr`

- **D1 (`CORR-15`):** `docs/diccionario_variables.csv` (32 filas + encabezado: 1 objetivo, 2 diseño, 24 Ex-Ante, 4 Completo, 1 auxiliar `P219_EQUIV_KG`) generado automáticamente desde `config/variables.yml` mediante `R/utils_io.R::generar_diccionario_variables()` y el target `diccionario_variables` de `_targets.R`.
- **D2 (`docs/trazabilidad.csv`):** 15 correcciones (`CORR-01` a `CORR-15`); `CORR-01`, `CORR-09` y `CORR-14` figuran como `"pendiente 4.4"`, las otras 12 como `"implementada"`.
- **D3–D4 (tests y `lintr`):**
  - `testthat::test_dir("tests/testthat")`: **`295` aprobados, `0` fallos** (`10_ingesta`: 31, `11_armonizar`: 28, `11_armonizar_43c`: 33, `12_trazabilidad_y_contratos`: 120, `utils_io`: 42, `utils_validacion`: 41).
  - `lintr` en sesión limpia sobre `R/`, `tests/` y `_targets.R`: **`49` avisos totales**, **`49 object_usage_linter`**, **`0` de cualquier otro tipo** (`10_ingesta.R`: 10, `11_armonizar.R`: 19 [+3 respecto a 4.3-C por `abrir_conexion_armonizacion()`], `utils_armonizacion.R`: 15, `testthat/helper-armonizar.R`: 5; `0` en `_targets.R`, `utils_io.R`, `utils_validacion.R` y los 6 archivos `test-*.R`).
  - `targets::tar_make()` final: `✔ skipped pipeline [421ms, 9 skipped]`; `targets::tar_outdated()` = `0`.

---

## 5. Revisión de código (fragmentos literales y auditoría de duplicidad)

Fragmentos literales cortos (`15 + 15 + 13 + 15 + 14 = 72` líneas totales, todos `<= 15` líneas):

**a) Apertura de `ena_armonizado.duckdb` y `ATTACH READ_ONLY` de `ena_v2.duckdb` (`R/11_armonizar.R:86-100`, 15 líneas):**
```r
  ruta_arm <- if (is.null(ruta_db_armonizado)) {
    ruta_proyecto(cfg$rutas$duckdb_armonizado, raiz = raiz)
  } else {
    ruta_proyecto(ruta_db_armonizado, raiz = raiz)
  }
  if (identical(as.character(fs::path_norm(ruta_raw)), as.character(fs::path_norm(ruta_arm)))) {
    stop("La base armonizada debe ser un archivo distinto a ena_v2.duckdb.", call. = FALSE)
  }
  checkmate::assert_file_exists(ruta_raw, access = "r")
  con <- abrir_duckdb(
    ruta_db = ruta_arm, read_only = FALSE, cfg = cfg, origen = "11_armonizar", raiz = raiz
  )
  DBI::dbExecute(con, sprintf("ATTACH '%s' AS raw_db (READ_ONLY)", interno_escapar_sql(ruta_raw)))
  DBI::dbExecute(con, "CREATE OR REPLACE TEMP VIEW ena_raw AS SELECT * FROM raw_db.ena_raw")
  list(con = con, ruta_raw = ruta_raw, ruta_arm = ruta_arm, adjuntada = TRUE)
```

**b) Política de un solo escritor por archivo DuckDB (`R/utils_io.R:167-181`, 15 líneas):**
```r
  escritor_ok <- if (!is.null(mapa_esc) && nombre_db %in% names(mapa_esc)) {
    as.character(mapa_esc[[nombre_db]])[[1L]]
  } else if (!is.null(cfg$duckdb$escritor_autorizado)) {
    as.character(cfg$duckdb$escritor_autorizado)[[1L]]
  } else {
    "10_ingesta"
  }

  # Política de un solo escritor por archivo DuckDB (CONTEXTO §8.1)
  if (!read_only && !identical(origen, escritor_ok)) {
    stop(sprintf(
      "Escritura en '%s' rechazada: solo origen = '%s' puede abrir con read_only = FALSE.",
      nombre_db, escritor_ok
    ), call. = FALSE)
  }
```

**c) Pipeline `_targets.R` — targets `db_ingesta` (`_targets.R:32-44`, 13 líneas) y `db_armonizado` (`_targets.R:47-61`, 15 líneas):**
```r
  tar_target(
    db_ingesta,
    {
      cfg <- leer_config(ruta = arch_config)
      res <- ejecutar_ingesta(
        cfg = cfg,
        ruta_cols = arch_cols_ingesta,
        rutas_csv = c("2014_2024" = arch_csv_1424, "2025" = arch_csv_2025)
      )
      res$ruta_db
    },
    format = "file"
  ),
```
```r
  tar_target(
    db_armonizado,
    {
      cfg <- leer_config(ruta = arch_config)
      invisible(arch_variables)
      res <- ejecutar_armonizacion_ua(
        cfg = cfg,
        ruta_db = db_ingesta,
        archivos_sql = basename(arch_sql_armonizar),
        escribir_db = TRUE,
        exportar = TRUE,
        validar = TRUE
      )
      res$ruta_db_armonizado
    },
    format = "file"
  ),
```

**d) Test de cobertura de las 79 columnas en `ORDER BY` (`tests/testthat/test-12_trazabilidad_y_contratos.R:119-132`, 14 líneas):**
```r
  tokens_ord <- trimws(unlist(strsplit(bloque, "[,\\s]+", perl = TRUE)))
  tokens_ord <- tokens_ord[nzchar(tokens_ord)]

  # Excepciones justificadas de columnas crudas no listadas literalmente:
  # constantes tras filtros F2/F3 (RESFIN, CODIGO) y columnas fuente armonizadas
  # en UPM (CONGLOMERADO, NSEGM), ID_UA (NSELUA, ID_PROD) y PESO_FILA (FACTOR, FACTOR_PRODUCTOR)
  excepciones <- c(
    "RESFIN", "CODIGO",
    "CONGLOMERADO", "NSEGM", "NSELUA", "ID_PROD", "FACTOR", "FACTOR_PRODUCTOR"
  )
  esperadas_lit <- c(setdiff(cols_79, excepciones), "UPM", "ID_UA", "PESO_FILA")
  testthat::expect_length(setdiff(esperadas_lit, tokens_ord), 0L)
  testthat::expect_length(setdiff(tokens_ord, esperadas_lit), 0L)
})
```

**Búsqueda de código y rutas duplicadas:**
- Definiciones de función en `R/*.R`: búsqueda sistemática de `^[a-zA-Z0-9_.]+ <- function` confirmó **0 nombres de función duplicados** entre `R/utils_io.R`, `R/utils_validacion.R`, `R/utils_armonizacion.R`, `R/10_ingesta.R` y `R/11_armonizar.R`.
- Rutas codificadas en duro: búsqueda sobre `R/11_armonizar.R`, `R/utils_armonizacion.R`, `R/utils_io.R` y `_targets.R` confirmó **0 rutas duplicadas de bases DuckDB, CSV crudos, SQL, Parquet o `docs/`**; todas se resuelven desde `config/config.yml` (solo permanecen los valores por defecto de arranque `"config/config.yml"` en `leer_config()`, `"config/variables.yml"` en `leer_variables()`, y en la intacta `R/10_ingesta.R` el parámetro opcional `ruta_cols = "config/columnas_ingesta.yml"`).

---

## 6. Tabla de trazabilidad resumida (`docs/trazabilidad.csv`)

| Corrección | Función(es) | SQL | Test | Target | Estado |
|---|---|---|---|---|---|
| `CORR-01` | `R/11_armonizar.R::ejecutar_armonizacion_ua` | `sql/01_llave_ua.sql` | `test-11_armonizar.R` | `db_armonizado` | `pendiente 4.4` |
| `CORR-02` | `R/11_armonizar.R::ejecutar_armonizacion_ua` | `sql/07_cultivo_variables.sql` | `test-11_armonizar_43c.R` | `db_armonizado` | `implementada` |
| `CORR-03` | `R/11_armonizar.R::ejecutar_armonizacion_ua` | `sql/01_llave_ua.sql;sql/07_cultivo_variables.sql` | `test-11_armonizar_43c.R` | `db_armonizado` | `implementada` |
| `CORR-04` | `R/10_ingesta.R::ejecutar_ingesta;R/11_armonizar.R::ejecutar_armonizacion_ua` | `sql/02_superficies_ua.sql;sql/04_superficie_cultivo.sql` | `test-11_armonizar.R` | `db_armonizado` | `implementada` |
| `CORR-05` | `R/10_ingesta.R::ejecutar_ingesta;R/11_armonizar.R::ejecutar_armonizacion_ua` | `sql/02_superficies_ua.sql` | `test-11_armonizar.R` | `db_armonizado` | `implementada` |
| `CORR-06` | `R/11_armonizar.R::ejecutar_armonizacion_ua` | `sql/07_cultivo_variables.sql` | `test-11_armonizar_43c.R` | `db_armonizado` | `implementada` |
| `CORR-07` | `R/11_armonizar.R::ejecutar_armonizacion_ua` | `sql/02_superficies_ua.sql` | `test-11_armonizar.R` | `db_armonizado` | `implementada` |
| `CORR-08` | `R/11_armonizar.R::ejecutar_armonizacion_ua` | `sql/02_superficies_ua.sql` | `test-11_armonizar.R` | `db_armonizado` | `implementada` |
| `CORR-09` | `R/10_ingesta.R::ejecutar_ingesta;R/11_armonizar.R::ejecutar_armonizacion_ua` | `sql/01_llave_ua.sql` | `test-10_ingesta.R` | `db_armonizado` | `pendiente 4.4` |
| `CORR-10` | `R/10_ingesta.R::ejecutar_ingesta;R/11_armonizar.R::ejecutar_armonizacion_ua` | `sql/01_llave_ua.sql` | `test-11_armonizar.R` | `db_ingesta;db_armonizado` | `implementada` |
| `CORR-11` | `R/11_armonizar.R::ejecutar_armonizacion_ua` | `sql/05_titular_ua.sql` | `test-11_armonizar_43c.R` | `db_armonizado` | `implementada` |
| `CORR-12` | `R/11_armonizar.R::ejecutar_armonizacion_ua` | `sql/04_superficie_cultivo.sql` | `test-11_armonizar.R` | `db_armonizado` | `implementada` |
| `CORR-13` | `R/11_armonizar.R::ejecutar_armonizacion_ua` | `sql/07_cultivo_variables.sql` | `test-11_armonizar_43c.R` | `db_armonizado` | `implementada` |
| `CORR-14` | `R/11_armonizar.R::ejecutar_armonizacion_ua` | `sql/01_llave_ua.sql` | `test-11_armonizar_43c.R` | `db_armonizado` | `pendiente 4.4` |
| `CORR-15` | `R/utils_io.R::generar_diccionario_variables` | *(generado desde `config/variables.yml`)* | `test-12_trazabilidad_y_contratos.R` | `diccionario_variables` | `implementada` |

---

## 7. Desviaciones declaradas respecto al prompt, `DECISIONES` o arquitectura

1. **Longitud de `config/variables.yml` (`356` líneas):** ya superaba las 300 líneas antes de 4.3-D (`353` líneas); en D1 solo se añadieron 3 líneas para incorporar `P219_EQUIV_KG` como auxiliar (necesario para `CORR-15`). Todos los archivos R, SQL, tests y scripts nuevos/modificados cumplen `<= 300` líneas.
2. **Target adicional `diccionario_variables` en `_targets.R`:** además de conectar `db_ingesta` -> `db_armonizado`, se incluyó el target `diccionario_variables` (`format = "file"`) para que `CORR-15` tenga un target real ejecutable y verificado por `test-12_trazabilidad_y_contratos.R` (D3a).
3. **`results/` no figura en `.gitignore`:** al auditar `.gitignore` en E1 se detectó que `results/` no está ignorado (solo `data/`, `_targets/`, `diagnosticos/cache/`, etc.); siguiendo la instrucción, no se agregó `results/` al commit y se reporta aquí por si se desea añadir a `.gitignore` en el próximo paso.
4. **Parámetro opcional en `R/10_ingesta.R`:** como el prompt prohíbe modificar `R/10_ingesta.R` innecesariamente, se conservó su valor por defecto `ruta_cols = "config/columnas_ingesta.yml"`, pero `_targets.R` le pasa explícitamente el target `arch_cols_ingesta` leído desde `config/config.yml`.
5. **Test D3c (`ORDER BY`) con 8 excepciones documentadas:** de las 79 columnas crudas de `ena_raw`, 71 aparecen literalmente en `ROW_NUMBER() OVER (ORDER BY ...)` de `sql/01_llave_ua.sql`, y las 8 restantes se justifican en el propio test (`RESFIN`, `CODIGO` constantes por `F2`/`F3`; `CONGLOMERADO`, `NSEGM` -> `UPM`; `NSELUA`, `ID_PROD` -> `ID_UA`; `FACTOR`, `FACTOR_PRODUCTOR` -> `PESO_FILA`).

---

## 8. HECHOS separados de INTERPRETACIÓN

### HECHOS (verificados directamente por ejecución en R/DuckDB/git)
- `targets::tar_make()` regeneró `data/processed/ena_v2.duckdb` (`6,091,850 x 79`, única tabla `ena_raw`) y `data/processed/ena_armonizado.duckdb` (5 tablas) desde cero en `2m 2.3s`.
- Los `COUNT`, `SUM(hash)` y `BIT_XOR(hash)` por año de `ena_raw` coinciden 10/10 con el respaldo `ena_v2_pre43D.duckdb`, y los MD5 de las 5 tablas armonizadas coinciden 5/5 con los hashes de referencia de Fase 0.3.
- El MD5 binario del archivo `ena_v2.duckdb` permaneció idéntico (`330301333ade6583399c3d5f15b85acc`) antes y después de correr `11_armonizar`.
- `cultivo_armonizado` contiene `0` valores fuera de dominio en las 9 numéricas y 21 categóricas auditadas, y reproduce exactamente `v2_12_p212_p213_p214.csv` en los 10 años (`599,359 / 56,547 / 573,089`).
- `testthat` aprobó `295/295` pruebas; `lintr` reportó `49` avisos, todos `object_usage_linter` (`0` de otro tipo).
- El commit `2b4b837` integró exactamente 51 archivos explícitos sin `data/`, `diagnosticos/cache/`, `_targets/`, `results/` ni `INFORME_*.md` de raíz; la limpieza E3 liberó `681.96 MB` dejando `tar_outdated() = character(0)`.

### INTERPRETACIÓN
- La estrategia `ATTACH '<ena_v2>' AS raw_db (READ_ONLY)` + `TEMP VIEW ena_raw` garantizó la política de un solo escritor por archivo DuckDB sin tocar ninguna regla SQL ya verificada (`sql/01..08`), eliminando el riesgo de corrupción de `ena_raw` durante re-ejecuciones de armonización.
- La discrepancia de `±1,000` en `P214` citada en el prompt se origina exclusivamente en un error de suma manual en el texto de `INFORME_4_3A_PREARMONIZACION.md` L180 y no en la armonización ni en los datos crudos.
- La etapa 4.3 queda cerrada, reproducible y lista para servir como entrada única (`data/processed/ena_armonizado.duckdb`) del paso 4.4 (filtros `F5`/`F6` y construcción del dataset del modelo).

---

## 9. Lo no verificado (fuera de alcance de 4.3-D)

- **Distribución del objetivo `ORIENTACION_MERCADO` en `2024–2025`:** deliberadamente no calculada ni inspeccionada (protocolo anti-fuga de conjunto de prueba).
- **Filtros `F5`/`F6` y dataset final del modelo (`CORR-01`, `CORR-09`, `CORR-14` en estado `"pendiente 4.4"`):** corresponden al paso 4.4.
- **Análisis de rendimientos `P2` y las 3 filas atípicas de 2022:** corresponde al paso 4.5.
- **Deflactor IPC Nacional INEI para `P1001A_TOTAL`:** corresponde al paso 4.6 (la columna permanece nominal).

---

## 10. Checklist punto por punto

| Punto | Requisito | Estado |
|---|---|---|
| 0.1 | `HEAD = de0f56e`, `git status` coincide con 4.3-C §6, `DECISIONES` v1.1.2 | **cumplido** |
| 0.2 | `173` tests aprobados y `46` lints (`object_usage_linter`) | **cumplido** |
| 0.3 | 5 hashes MD5 de referencia verificados exactos | **cumplido** |
| A1 | Un solo escritor por archivo (`ena_v2.duckdb` y `ena_armonizado.duckdb`), `ATTACH READ_ONLY` | **cumplido** |
| A2 | Sin Parquet intermedio en `R/11_armonizar.R` ni lectores activos | **cumplido** |
| A3 | `_targets.R` conecta `10_ingesta` -> `11_armonizar` (+ `CORR-15`) | **cumplido** |
| A4 | Respaldo `ena_v2_pre43D.duckdb` y regeneración completa vía `tar_make()` | **cumplido** |
| B1 | `ena_raw` `6,091,850 x 79` idéntica (esquema + `COUNT`/`SUM`/`XOR` 10/10) y sin tablas armonizadas | **cumplido** |
| B2 | `ena_armonizado.duckdb` con las 5 tablas y 5/5 MD5 exactos vs 0.3 | **cumplido** |
| B3 | MD5 binario de `ena_v2.duckdb` inmutable tras correr `11_armonizar` | **cumplido** |
| B4 | `tar_make()` salta todo, `tar_outdated()` vacío y edición reversible de `.sql` solo invalida `db_armonizado` | **cumplido** |
| C1 | Cobertura completa de variables y `P1001A_TOTAL` nominal | **cumplido** |
| C2 | Matriz `% NA` variable x año, dominios sin violaciones y cero lectura del objetivo 2024–2025 | **cumplido** |
| C3 | Conciliación `P214` con `v2_12` y `ena_raw`, y explicación exacta de `±1,000` | **cumplido** |
| C4 | Cifras de control de `CORR-02..08, 10..13` verificadas | **cumplido** |
| D1 | `CORR-15`: `docs/diccionario_variables.csv` generado desde `config/variables.yml` (incl. `P219_EQUIV_KG`) | **cumplido** |
| D2 | `docs/trazabilidad.csv` con `CORR-01..15` y `CORR-01,09,14 = "pendiente 4.4"` | **cumplido** |
| D3–D4 | Tests D3a–D3e (`295/295` aprobados) y `lintr` (`49`, todos `object_usage_linter`) | **cumplido** |
| E1–E2 | `git add` explícito (51 archivos) y commit `2b4b837` | **cumplido** |
| E3 | Limpieza de `681.96 MB` temporales y `tar_outdated()` vacío | **cumplido** |
| E4 | `diagnosticos/INFORME_4_3D.md` compacto/autosuficiente y segundo commit `docs(4.3-D): informe de cierre` | **cumplido** |
