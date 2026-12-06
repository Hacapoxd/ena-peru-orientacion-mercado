# INFORME PASO 4.4 — `R/12_poblacion.R`: filtros F1–F6 y dataset del modelo

**Fecha:** 2026-12-05  
**Norma rectora:** `docs/DECISIONES_VARIABLES_ENA.md` (**v1.1.2**).  
**Commit de Fase 1 (orden):** **`14d21d0`** (`chore: ordenar informes, ignorar results/ y corregir referencias a CONTEXTO`).  
**Estado de Fases 2–5:** implementadas y verificadas **sin commit** (en espera de revisión).  
**Protocolo anti-fuga:** NO se calculó, imprimió ni guardó la distribución, media ni conteos por clase de `ORIENTACION_MERCADO` para `2024` ni `2025` (ni en R, ni en logs, ni en el reporte HTML de `pointblank`).

---

## 1. Archivos creados o modificados, líneas y función más larga

Todos los archivos nuevos y modificados cumplen `<= 300` líneas y funciones `<= ~100` líneas (`config/variables.yml` no se modificó en 4.4).

| Archivo | Fase | Estado | Líneas | Función más larga (líneas) |
|---|---|---|---:|---|
| `.gitignore` | 1 | Modificado (+2) | 58 | n/a |
| `diagnosticos/INFORME_*.md` (8 archivos) | 1 | Movidos desde raíz | — | n/a |
| `R/11_armonizar.R` | 1 | Modificado (ref. §7.1) | 162 | `ejecutar_armonizacion_ua` (59) |
| `R/utils_io.R` | 1 | Modificado (ref. §7.1) | 282 | `abrir_duckdb` (41) |
| `R/utils_validacion.R` | 1 | Modificado (ref. §7.1) | 291 | `validar_na_por_anio` (60) |
| `config/config.yml` | 1 y 3 | Modificado | 73 | n/a |
| `_targets.R` | 1 y 3 | Modificado | 133 | n/a |
| `R/12_poblacion.R` | 3 | Creado | 298 | `validar_dataset_pointblank` (49) |
| `docs/trazabilidad.csv` | 4 | Modificado | 16 | n/a |
| `tests/testthat/test-12_poblacion.R` | 4 | Creado | 173 | `correr_pipeline_sintetico_12` (26) |
| `tests/testthat/test-12_trazabilidad_y_contratos.R` | 4 | Modificado | 159 | n/a |
| `diagnosticos/67_fase0_44_control.R` | 0/1/5 | Creado | 51 | `calcular_hashes_referencia_44` (36) |
| `diagnosticos/68_fase2_44_auditoria.R` | 2 | Creado | 177 | n/a |
| `diagnosticos/69_fase5_44_verificacion.R` | 5 | Creado | 181 | `hash_pq_contenido` (15) |
| `diagnosticos/70_fase57_44_tests_y_lintr.R` | 5 | Creado | 25 | n/a |

---

## 2. Fragmentos literales cortos (`R/12_poblacion.R` y `_targets.R`)

**a) Filtro F5 + F6 sin redondeos (`R/12_poblacion.R:138-145`, 8 líneas):**
```r
# Cláusula F5 + F6 sin redondeos: COALESCE(C09, 0) <= umbral (DEC §2.1-F5, §2.1-F6, §2.2)
construir_where_f5_f6 <- function(con, cfg, espec) {
  umbral <- as.numeric(cfg$poblacion$umbral_superficie_ha)[[1L]]
  checkmate::assert_number(umbral, lower = 0, finite = TRUE)
  qobj <- as.character(DBI::dbQuoteIdentifier(con, espec$objetivo))
  qcorte <- as.character(DBI::dbQuoteIdentifier(con, cfg$poblacion$variable_corte))
  sprintf("%s IS NOT NULL AND COALESCE(%s, 0.0) <= %.15g", qobj, qcorte, umbral)
}
```

**b) Selección de columnas y prohibidas desde `config/variables.yml` (`R/12_poblacion.R:78-92`, 15 líneas):**
```r
  # DEC §5: prohibidas desde vars_cfg$excluidas (ANIO se conserva por partición temporal)
  excl <- setdiff(
    vapply(vars_cfg$excluidas, function(x) as.character(x$nombre), character(1L)), "ANIO"
  )
  com <- grepl("*", excl, fixed = TRUE)
  prohib_ex <- excl[!com]
  prohib_rx <- paste0("^", gsub("*", ".*", excl[com], fixed = TRUE), "$")

  cols_salida <- unique(c(
    id_fila, llave_ua, meta_cult, diseno, objetivo, ex_ante, setdiff(completo, ex_ante)
  ))
  viol <- interno_detectar_prohibidas(cols_salida, prohib_ex, prohib_rx)
  if (length(viol) > 0L) {
    stop(sprintf("Columnas prohibidas en salida: %s", paste(viol, collapse = ", ")), call. = FALSE)
  }
```

**c) Validación `pointblank` sobre DuckDB sin fuga (`R/12_poblacion.R:162-181`, 20 líneas — resumido a núcleo de reglas `L166-181`, 16 líneas):**
```r
  agente <- pointblank::col_exists(agente, tidyselect::all_of(espec$cols_salida))
  cols_req <- unique(c(
    espec$id_fila, espec$llave_ua, espec$metadatos_cultivo,
    espec$diseno, espec$objetivo, "P204_TIPO", "P208", "P212"
  ))
  agente <- pointblank::col_vals_not_null(agente, tidyselect::all_of(cols_req))
  agente <- pointblank::rows_distinct(agente, tidyselect::all_of(espec$id_fila))
  agente <- pointblank::col_vals_in_set(
    agente, tidyselect::all_of("ANIO"), set = as.integer(unlist(cfg$anios$estudio))
  )
  agente <- pointblank::col_vals_in_set(
    agente, tidyselect::all_of(espec$objetivo),
    set = as.integer(unlist(vars_cfg$objetivo$valores_validos))
  )
  agente <- pointblank::col_vals_gt(agente, tidyselect::all_of("PESO"), value = 0) # DEC §6
  for (spec in vars_cfg$predictoras) agente <- interno_agregar_regla_dominio(agente, spec)
```

**d) Targets `db_armonizado -> dataset_modelo` (`_targets.R:82-93`, 12 líneas; cada salida es `format = "file"`):**
```r
  tar_target(
    dataset_modelo,
    {
      cfg <- leer_config(ruta = arch_config)
      vars_cfg <- leer_variables(ruta = arch_variables)
      res <- construir_dataset_modelo(
        cfg = cfg, vars_cfg = vars_cfg, ruta_db_armonizado = db_armonizado, validar = TRUE
      )
      res$ruta_parquet
    },
    format = "file"
  ),
```
Los otros 3 archivos de salida también son targets `format = "file"` (`validacion_dataset_modelo` -> `results/12_poblacion/validacion/validacion_dataset_modelo.html`, `tabla_cascada_poblacion` -> `results/12_poblacion/tablas/cascada_poblacion.csv`, `tabla_na_poblacion` -> `results/12_poblacion/tablas/na_por_variable_anio.csv`).

---

## 3. Resultados de Fases 0, 1 y 2

### Fase 0 — Control inicial
- **0.1:** `HEAD = ab98ecd`; `git status --porcelain` mostró únicamente los 8 `INFORME_*.md` en raíz y `results/10_ingesta/`, `results/11_armonizar/`.
- **0.2:** `testthat`: **`295` aprobados, `0` fallos**; `lintr` (sesión limpia): **`49`** avisos, todos `object_usage_linter`.
- **0.3:** `tar_outdated()` = `0` (`character(0)`). Hashes MD5 de referencia (`44_03_hashes_referencia.csv`):
  - `ua_armonizado`: `32ada317af2cd55321c3a60c5b272162` (`274,304 x 21`)
  - `cultivos_superficie_armonizado`: `50c740279db535e2169ce7104ba5242f` (`1,228,995 x 13`)
  - `titular_armonizado`: `2e593db09cba5227cae8a0aa955b2b95` (`274,304 x 11`)
  - `insumos_cap200e_armonizado`: `9fa537dd2ad295ea5d0359447b94b390` (`940,790 x 12`)
  - `cultivo_armonizado`: `b893f186f817966de39d6ad29590e914` (`1,228,995 x 41`)
  - `ena_v2.duckdb` (archivo): `330301333ade6583399c3d5f15b85acc`

### Fase 1 — Orden (commit `14d21d0`)
- **1.1:** 0 colisiones en `diagnosticos/` y 0 referencias ejecutables en código/tests (solo comentarios documentales en `config/columnas_ingesta.yml:2` y `docs/`). Los 8 `INFORME_*.md` fueron movidos a `diagnosticos/`.
- **1.2:** Agregado `results/` a `.gitignore`.
- **1.3 (antes y después de `CONTEXTO §8` -> `CONTEXTO §7.1`):** 13 ocurrencias actualizadas (0 restantes en `R/`, `sql/`, `config/`, `tests/`, `_targets.R`, `docs/` excluyendo `docs/CONTEXTO_PROYECTO_ENA.md`):
  - `R/11_armonizar.R:3`: `CONTEXTO §8.1` -> `CONTEXTO §7.1`
  - `R/utils_io.R:2, 45, 65, 92, 151, 159, 175, 200`: `§8.1` / `§8` -> `§7.1` (8 líneas)
  - `R/utils_validacion.R:2`: `docs/CONTEXTO_PROYECTO_ENA.md (§8)` -> `(§7.1)`
  - `config/config.yml:12, 33`: `§8.1` -> `§7.1` (2 líneas)
  - `_targets.R:3`: `docs/CONTEXTO_PROYECTO_ENA.md (§8)` -> `(§7.1)`
- **1.4–1.5:** `targets::tar_make()` completó en `1m 38.5s` (`4 completed, 5 skipped`); las 5 tablas armonizadas mantuvieron **5/5 MD5 exactos** (`44_14_hashes_post_fase1.csv`). Commit explícito de 14 archivos: **`14d21d0`**.

### Fase 2 — Auditoría previa (solo lectura, `diagnosticos/68_fase2_44_auditoria.R`)
- **2.1 Ubicación exacta de F1–F5 antes de 4.4:**
  - **F1:** `R/10_ingesta.R:136` (`WHERE TRY_CAST(NULLIF(TRIM(%s), '') AS INTEGER) IN (%s)`) y `sql/01_llave_ua.sql:40` (`WHERE CAST(ANIO AS INTEGER) IN (2015, 2016, 2017, 2018, 2019, 2021, 2022, 2023, 2024, 2025)`).
  - **F2:** `sql/01_llave_ua.sql:41` (`AND TRY_CAST(ROUND(TRY_CAST(RESFIN AS DOUBLE)) AS BIGINT) = 1`).
  - **F3:** `sql/01_llave_ua.sql:42` (`AND TRY_CAST(ROUND(TRY_CAST(CODIGO AS DOUBLE)) AS BIGINT) = 1;`).
  - **F4:** `sql/01_llave_ua.sql:77-81` (`WHERE TRY_CAST(ROUND(TRY_CAST(P204_TIPO AS DOUBLE)) AS BIGINT) IN (1, 2, 3) AND ((ANIO = 2025 AND MODULO_ORIGEN = 'CAP200AB') OR (ANIO BETWEEN 2015 AND 2024 AND P208 IS NOT NULL AND P212 IS NOT NULL));`).
  - **F5:** en `sql/07_cultivo_variables.sql:15-21`, `ORIENTACION_MERCADO` se deja `NULL` si las tres columnas `P220_1_*` son nulas sin filtrar (`-- F5 se aplica en 4.4`); en los datos reales 2015–2025 hay `0` filas nulas tras F4, y en `R/12_poblacion.R:144` se aplica explícitamente `ORIENTACION_MERCADO IS NOT NULL`.
- **2.2 Cascada completa por año (`44_22_cascada_completa.csv`; control tras F5 exacto):**

| Año | Crudo filas (UA) | F1 filas (UA) | F2 filas (UA) | F3 filas (UA) | F4 filas (UA) | F5 filas (UA) | F6 filas (UA) |
|---|---:|---:|---:|---:|---:|---:|---:|
| 2014 | 196,962 (27,353) | 0 (0) | 0 (0) | 0 (0) | 0 (0) | 0 (0) | 0 (0) |
| 2015 | 251,795 (29,884) | 251,795 (29,884) | 250,397 (28,922) | 242,125 (27,731) | 100,462 (24,584) | 100,462 (24,584) | 100,061 (24,526) |
| 2016 | 281,677 (30,012) | 281,677 (30,012) | 280,596 (29,524) | 268,829 (28,112) | 117,097 (25,579) | 117,097 (25,579) | 116,527 (25,507) |
| 2017 | 284,751 (30,104) | 284,751 (30,104) | 283,669 (29,560) | 271,481 (28,136) | 120,429 (25,406) | 120,429 (25,406) | 120,029 (25,340) |
| 2018 | 368,718 (29,957) | 368,718 (29,957) | 368,248 (29,602) | 348,655 (28,110) | 117,895 (25,188) | 117,895 (25,188) | 117,294 (25,098) |
| 2019 | 366,615 (29,555) | 366,615 (29,555) | 366,513 (29,540) | 346,742 (28,037) | 116,244 (25,279) | 116,244 (25,279) | 115,757 (25,208) |
| 2021 | 374,116 (68,876) | 374,116 (68,876) | 374,025 (68,832) | 374,025 (68,832) | 122,234 (25,591) | 122,234 (25,591) | 121,660 (25,500) |
| 2022 | 291,667 (30,293) | 291,667 (30,293) | 291,651 (30,289) | 291,651 (30,289) | 105,609 (27,178) | 105,609 (27,178) | 105,066 (27,076) |
| 2023 | 582,748 (31,465) | 582,748 (31,465) | 581,734 (30,526) | 581,734 (30,526) | 113,273 (26,851) | 113,273 (26,851) | 111,788 (26,515) |
| 2024 | 844,549 (41,876) | 844,549 (41,876) | 842,272 (40,700) | 787,256 (37,514) | 161,328 (34,074) | 161,328 (34,074) | 158,988 (33,612) |
| 2025 | 2,445,214 (42,753) | 2,445,214 (42,753) | 2,443,063 (41,577) | 2,355,805 (38,449) | 154,424 (34,574) | 154,424 (34,574) | 151,783 (34,112) |
| **Total 15–25** | **6,091,850** | **6,091,850** | **6,082,168** | **5,868,303** | **1,228,995 (274,304)** | **1,228,995 (274,304)** | **1,218,953 (272,494)** |

- **2.3 F4 explícito (`44_23_*.csv`):** en `2025`, `CAP200A` tiene `114,689` filas en F1–F3 y **`0` pasan F4** (`CAP200AB`: `154,424` de `154,424`). En `2015–2024`, la exigencia `P208 IS NOT NULL AND P212 IS NOT NULL` excluye `37,564` (2018), `37,953` (2019), `43,344` (2021), `36,346` (2022), `54,849` (2023) y `87,765` (2024) filas con `P204_TIPO ∈ {1,2,3}`; en `cultivo_armonizado` hay **`0`** filas con `P208` o `P212` nulo.
- **2.4 `P219_EQUIV_KG` y metadatos de cultivo:** búsqueda en `R/` y `sql/` confirma **0 filtros** sobre `P219_EQUIV_KG` (solo proyección/`ORDER BY` en `sql/01` y cálculo de `PRODUCCION_KG` en `sql/07`). `P204_COD` (`478` códigos distintos, `0` NA) y `P204_NOM` (`0` NA) ya están en `cultivo_armonizado`.

---

## 4. Resultados de Fase 5 (verificaciones 5.1–5.8 con salida real)

### 5.1 y 5.2 Filas y UA tras F6 (`data/processed/ena_dataset_modelo.parquet`, 14,479,272 B, 39 columnas)
- **Filas tras F6:** `100061, 116527, 120029, 117294, 115757, 121660, 105066, 111788, 158988, 151783` -> **Total `1,218,953`** (**10/10 exacto**).
- **UA tras F6:** **`272,494`** exacto; **UA excluidas por año:** `58, 72, 66, 90, 71, 91, 102, 336, 462, 462` (**Total `1,810`**, **10/10 exacto**; `10,042` filas excluidas, `99.1829%` retenido).

### 5.3 `% que vende` SOLO `2015–2023` (`44_53_pct_vende_2015_2023.csv`)

| Año | Filas F6 | Sin pond. (%) | Ref. sin pond. | Diff (pp) | Pond. (%) | Ref. pond. | Diff (pp) |
|---|---:|---:|---:|---:|---:|---:|---:|
| 2015 | 100,061 | 43.91 | 43.91 | 0.00 | 39.01 | 39.01 | 0.00 |
| 2016 | 116,527 | 42.53 | 42.53 | 0.00 | 38.58 | 38.57 | +0.01 |
| 2017 | 120,029 | 41.25 | 41.25 | 0.00 | 36.94 | 36.94 | 0.00 |
| 2018 | 117,294 | 41.37 | 41.37 | 0.00 | 37.26 | 37.26 | 0.00 |
| 2019 | 115,757 | 40.73 | 40.73 | 0.00 | 35.63 | 35.63 | 0.00 |
| 2021 | 121,660 | 41.36 | 41.36 | 0.00 | 36.46 | 36.54 | -0.08 |
| 2022 | 105,066 | 48.39 | 48.39 | 0.00 | 41.88 | 41.88 | 0.00 |
| 2023 | 111,788 | 45.34 | 45.34 | 0.00 | 42.77 | 42.77 | 0.00 |

### 5.4 Matriz completa `% NA` por variable y año (`results/12_poblacion/tablas/na_por_variable_anio.csv`) y dominios
Las 30 columnas sin NA en ningún año (`0%` en los 10 años): `ID_FILA_CULTIVO`, `CCDD`, `CCPP`, `CCDI`, `UPM`, `ID_UA`, `UA`, `P204_COD`, `P204_NOM`, `PESO`, `ORIENTACION_MERCADO`, `P104_SUP_ha`, `NUM_PARCELAS`, `P111_1`, `P204_TIPO`, `P208`, `P212`, `P213`, `P214`, `P301A_3`, `P701`, `P704`, `P801`, `P1103`, `P1104_A`, `P1105`, `REGION`, `PRODUCCION_KG`, `P1001A_TOTAL`, `P707_1`.

Las 8 variables con algún NA (`% NA` exacto por año):

| Variable | 2015 | 2016 | 2017 | 2018 | 2019 | 2021 | 2022 | 2023 | 2024 | 2025 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| `P236` | 0 | 0 | 0 | 0 | 0 | 0.0008 | 0 | 0 | 0 | 0 |
| `P238` | 0 | 0 | 0 | 0 | 0 | 0.0008 | 0 | 0 | 0 | 0 |
| `P240` | 0 | 0 | 0 | 0 | 0 | 0.0008 | 0 | 0 | 0 | 0 |
| `P901` | 0 | 0 | 0 | 0 | 0 | 100 | 0 | 0 | 0 | 0 |
| `P905` | 0 | 0 | 0 | 0 | 0 | 100 | 0 | 0 | 0 | 0 |
| `P1106` | 0.002 | 0 | 0 | 0 | 0 | 100 | 0 | 0 | 0 | 0 |
| `P101` | 0.082 | 0.139 | 0.1175 | 100 | 0.0691 | 100 | 0.1152 | 0.1091 | 0.0956 | 0.0837 |
| `P217_SUP_ha` | 0 | 0 | 0 | 0.0418 | 0.006 | 0.0016 | 0 | 0 | 0 | 0 |

- **Dominios numéricos (`44_54_dominios_numericas.csv`, `0` fuera de rango):** `P104_SUP_ha` `[0.0005, 14004.5]`, `NUM_PARCELAS` `[1, 135]`, `P1104_A` `[15, 100]`, `P101` `[0, 87]` (`239,941` NA), `P217_SUP_ha` `[0.0001, 500]` (`58` NA), `PRODUCCION_KG` `[0.1, 6,000,000]`, `P1001A_TOTAL` `[0, 2,222,400]`, `PESO` `[2.628e-7, 25615.79]`.
- **Dominios categóricos (`44_54_dominios_categoricas.csv`, `0` códigos inválidos):** las 21 categóricas cumplen exactamente los conjuntos de `DECISIONES §4`; prohibidas (`CODIGO`, `ESTRATO`, `P220_*`, `P219_EQUIV_KG`, `C09`, `P1206`) ausentes del parquet.
- **Verificación anti-fuga del HTML `validacion_dataset_modelo.html` (`694,035` B):** `ORIENTACION_MERCADO` aparece únicamente en las 3 reglas de esquema/dominio (`exists`, `not NULL`, `in set {0, 1}`), sin medias ni conteos por clase.

### 5.5 `UPM` (`44_55_upm_por_anio.csv`, `44_55_upm_cruce_marcos.csv`)
- **Nulos:** `0` en todos los años.
- **UPM distintas por año:** `2015: 2,062`, `2016: 2,062`, `2017: 2,058`, `2018: 2,062`, `2019: 2,073`, `2021: 2,072`, `2022: 2,087`, `2023: 6,955`, `2024: 8,720`, `2025: 8,778`.
- **Repetición entre marcos (`2015–2022` vs `2023–2025`):** `4,823` códigos en `2015–2022` (`CONGLOMERADO`), `24,453` en `2023–2025` (`NSEGM`), y **`3,930` códigos se repiten entre ambos marcos** (ej.: `00001`–`00006`, `00008`–`00011`). Solo reportado (sin modificar `UPM`).

### 5.6 Doble ejecución e inmutabilidad (`44_56_reproducibilidad.csv`)
- **MD5 de contenido del parquet (corrida 1 vs corrida 2):** `9eeeceeccb86f1abfc9aca5acbe87446` == `9eeeceeccb86f1abfc9aca5acbe87446` (**idéntico**).
- **MD5 binario del archivo parquet (corrida 1 vs corrida 2):** `71eb26800993f2a7447ff3021206a768` == `71eb26800993f2a7447ff3021206a768` (**idéntico bit a bit**).
- **`ena_v2.duckdb` inmutable durante etapa 12:** `3a71f361299fd901518fe824113b4717` == `3a71f361299fd901518fe824113b4717`; las **5 tablas de `ena_armonizado.duckdb` mantienen 5/5 sus MD5 de Fase 0.3**.

### 5.7 Pipeline `targets`, `testthat` y `lintr` (`diagnosticos/70_fase57_44_tests_y_lintr.R`)
- **Segunda `targets::tar_make()`:** `✔ skipped pipeline [441ms, 13 skipped]`; `targets::tar_outdated()` = **`0` (`character(0)`)**.
- **`testthat` completo:** **`335` aprobados, `0` fallos, `0` errores** (`10_ingesta`: 31, `11_armonizar`: 28, `11_armonizar_43c`: 33, `12_poblacion`: 25, `12_trazabilidad_y_contratos`: 135, `utils_io`: 42, `utils_validacion`: 41).
- **`lintr` (sesión limpia sobre `R/`, `tests/`, `_targets.R`):** **`76` avisos totales, `76 object_usage_linter`, `0` de cualquier otro tipo** (`10_ingesta.R`: 10, `11_armonizar.R`: 19, `12_poblacion.R`: 21, `utils_armonizacion.R`: 15, `testthat/helper-armonizar.R`: 5, `testthat/test-12_poblacion.R`: 6; `0` en `_targets.R`, `utils_io.R`, `utils_validacion.R` y demás tests).
- **`docs/trazabilidad.csv`:** 15/15 correcciones (`CORR-01..15`) en estado **`"implementada"`**, verificadas contra archivos/funciones/tests/targets reales por `test-12_trazabilidad_y_contratos.R`.

### 5.8 `CORR-15`: filas literales de `docs/diccionario_variables.csv` vs `DECISIONES §4 / §5`
```csv
"nombre","bloque","nivel","tipo","valores_validos","na_estructural","decision","descripcion"
"P208","ex_ante","Cultivo","categorica","1, 2, 3, 4","","DEC §4.1-#5","Conducción espacial del cultivo (1 Homogéneo, 2 Asociado, 3 Disperso, 4 Vergel). NO es riego."
"P204_TIPO","ex_ante","Cultivo","categorica","1, 2, 3","","DEC §4.1-#4","Tipo de cultivo (1 Transitorio, 2 Permanente estacional, 3 Permanente continuo)."
"P219_EQUIV_KG","auxiliar","Cultivo","numerica","","","DEC §5","Peso en kg por una unidad de medida, no producción (factor de conversión solo para calcular PRODUCCION_KG)."
```
Comparación: las 3 filas coinciden textualmente con `DECISIONES §4.1 (#4, #5)` y `§5` (`P208` explícitamente conducción espacial y NO riego; `P204_TIPO` 1/2/3 exacto; `P219_EQUIV_KG` factor de conversión y no producción).

---

## 5. Desviaciones declaradas

1. **MD5 binario de `ena_v2.duckdb` respecto a Fase 0.3:** al editar `config/config.yml` (Fase 1.3 y Fase 3 para registrar `dataset_modelo_parquet`), `arch_config` disparó `db_ingesta` en `tar_make()`, lo que actualizó el MD5 binario de `ena_v2.duckdb` (`330301...` -> `3a71f3...`). El contenido de `ena_raw`, las 5 tablas armonizadas (5/5 MD5 exactos) y la inmutabilidad de `ena_v2.duckdb` durante la etapa 12 (`3a71f3...` == `3a71f3...`) quedaron demostrados.
2. **Columna `P219_UM`:** existe en `cultivo_armonizado`, pero no se exportó al parquet del modelo porque no está en las columnas pedidas en Fase 3 (sigue disponible en `ena_armonizado.duckdb` si el paso 4.5 la requiere).
3. **`cascada_poblacion.csv` en `results/12_poblacion/tablas/`:** al leer `R/12_poblacion.R` únicamente `ena_armonizado.duckdb` (`read_only`), esa tabla cubre `F1–F4 -> F5 -> F6`; la cascada completa desde crudo (`2014` incluido) hasta `F6` se generó en `diagnosticos/salidas/44_22_cascada_completa.csv`.
4. **Actualización adicional de `CORR-07` en `docs/trazabilidad.csv`:** además de cambiar `CORR-01`, `CORR-09` y `CORR-14` a `"implementada"`, se añadió `R/12_poblacion.R::construir_dataset_modelo` y `dataset_modelo` a `CORR-07` para reflejar dónde se aplica el corte `C09 <= 50 ha`.

---

## 6. HECHOS separados de INTERPRETACIÓN

### HECHOS
- `data/processed/ena_dataset_modelo.parquet` (`14,479,272` B) contiene `1,218,953` filas, `272,494` UA y `39` columnas ordenadas por `ID_FILA_CULTIVO`, sin ninguna columna prohibida (`CODIGO`, `ESTRATO`, `P220_*`, `P219_EQUIV_KG`, `C09`, `P1206`).
- Todas las cifras de control de F5 (`1,228,995` / `274,304` UA), F6 (`1,218,953` / `272,494` UA) y UA excluidas por año (`58, 72, 66, 90, 71, 91, 102, 336, 462, 462`) coinciden exactamente 10/10.
- En `2015–2023`, `% que vende` sin ponderar coincide `0.00` pp en los 8 años; ponderado difiere `+0.01` pp en 2016 (`38.58` vs `38.57`) y `-0.08` pp en 2021 (`36.46` vs `36.54`).
- Existen `3,930` códigos de `UPM` que aparecen tanto en `2015–2022` como en `2023–2025`.
- La doble ejecución produce el mismo MD5 de contenido (`9eeeceeccb86f1abfc9aca5acbe87446`) y binario (`71eb26800993f2a7447ff3021206a768`); `testthat` aprueba `335/335`, `lintr` reporta `76` `object_usage_linter` (`0` otros), y `tar_outdated()` está vacío.

### INTERPRETACIÓN
- La diferencia ponderada de `-0.08` pp en 2021 se explica por `CORR-03` (peso directo de `CAP200AB` en 15,247 filas en lugar de `MIN()` entre módulos) y el `+0.01` pp de 2016 por `CORR-13` (2 filas con `P220_1_CANT_2 > 0`).
- La coincidencia numérica de `3,930` códigos `UPM` entre `2015–2022` (`CONGLOMERADO`) y `2023–2025` (`NSEGM`) refleja numeraciones independientes reiniciadas en ambos marcos (`00001`, `00002`, ...); en la etapa de modelado/bootstrap conviene agrupar por `(ANIO, UPM)` o `(MARCO, CCDD, UPM)` para evitar colisiones entre conglomerados CENAGRO y segmentos MIDAGRI.

---

## 7. Lo no verificado (fuera de alcance de 4.4)

- **Distribución, media y conteos por clase de `ORIENTACION_MERCADO` en `2024–2025`:** prohibido por protocolo anti-fuga.
- **Regla de validación de rendimientos (`P2`, kg/ha por cultivo) y las 3 filas de 2022:** corresponde al paso 4.5 (`PRODUCCION_KG` permanece sin regla de rendimiento).
- **Deflactor IPC Nacional INEI para `P1001A_TOTAL`:** corresponde al paso 4.6 (`P1001A_TOTAL` sigue nominal).
- **Commit de Fases 2–5:** pendiente de aprobación tras revisar este informe.

---

## 8. Salida literal de `git log --oneline -3` y `git status --short`

```text
14d21d0 chore: ordenar informes, ignorar results/ y corregir referencias a CONTEXTO
ab98ecd docs(4.3-D): informe de cierre
2b4b837 feat(4.3): armonizacion completa en ena_armonizado.duckdb, trazabilidad y CORR-15
```

```text
 M _targets.R
 M config/config.yml
 M docs/trazabilidad.csv
 M tests/testthat/test-12_trazabilidad_y_contratos.R
?? R/12_poblacion.R
?? diagnosticos/67_fase0_44_control.R
?? diagnosticos/68_fase2_44_auditoria.R
?? diagnosticos/69_fase5_44_verificacion.R
?? diagnosticos/70_fase57_44_tests_y_lintr.R
?? diagnosticos/INFORME_4_4.md
?? diagnosticos/salidas/44_03_hashes_referencia.csv
?? diagnosticos/salidas/44_14_hashes_post_fase1.csv
?? diagnosticos/salidas/44_22_cascada_completa.csv
?? diagnosticos/salidas/44_23_2015_2024_f4.csv
?? diagnosticos/salidas/44_23_2025_modulos_f4.csv
?? diagnosticos/salidas/44_51_filas_uas_f6.csv
?? diagnosticos/salidas/44_53_pct_vende_2015_2023.csv
?? diagnosticos/salidas/44_54_dominios_categoricas.csv
?? diagnosticos/salidas/44_54_dominios_numericas.csv
?? diagnosticos/salidas/44_55_upm_cruce_marcos.csv
?? diagnosticos/salidas/44_55_upm_por_anio.csv
?? diagnosticos/salidas/44_56_reproducibilidad.csv
?? tests/testthat/test-12_poblacion.R
```

---

## 9. Checklist punto por punto

| Punto | Requisito | Estado |
|---|---|---|
| 0.1–0.3 | `HEAD=ab98ecd`, `295` tests, `49` lints, `tar_outdated()` vacío, MD5 guardados | **cumplido** |
| 1.1–1.5 | 8 informes movidos, `results/` en `.gitignore`, `CONTEXTO §7.1`, `tar_make()` + MD5, commit `14d21d0` | **cumplido** |
| 2.1–2.4 | Citas F1–F5, cascada exacta (`1,228,995`/`274,304`), `0` CAP200A 2025, sin `P219_EQUIV_KG`, cultivo presente | **cumplido** |
| Fase 3 | `R/12_poblacion.R` (`read_only`), F1–F5 invariantes + F6 sin redondeo, parquet 39 cols desde `variables.yml`, `pointblank` HTML + CSVs, targets `format="file"` | **cumplido** |
| Fase 4 | Tests sintéticos `CORR-01`, `CORR-09`, `CORR-14`, `F5`, `F6` (`50`/`50.0001`/`NULL`) y `trazabilidad.csv` 15/15 `"implementada"` | **cumplido** |
| 5.1–5.2 | Filas F6 `1,218,953` y UA `272,494` (excluidas `58..462`) exactas 10/10 | **cumplido** |
| 5.3 | `% que vende` solo `2015–2023`, sin ponderar y ponderado, con diferencias reportadas | **cumplido** |
| 5.4 | Matriz `% NA` completa y dominios sin fuga de objetivo `2024–2025` | **cumplido** |
| 5.5 | `UPM`: `0` nulos, conteo anual y `3,930` repeticiones entre marcos reportadas | **cumplido** |
| 5.6 | Doble ejecución: mismo hash contenido/archivo; `ena_v2` y 5 tablas armonizadas sin cambios | **cumplido** |
| 5.7 | Segunda `tar_make()` salta 13/13, `tar_outdated()` vacío, `335/335` tests, `76` `object_usage_linter` (`0` otros) | **cumplido** |
| 5.8 | `CORR-15`: filas literales `P208`, `P204_TIPO`, `P219_EQUIV_KG` verificadas vs `DECISIONES §4/§5` | **cumplido** |
| Entrega | `diagnosticos/INFORME_4_4.md` autosuficiente sin commit de Fases 2–5 | **cumplido** |
