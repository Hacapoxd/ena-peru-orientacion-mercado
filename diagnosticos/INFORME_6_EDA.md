# INFORME PASO 6 — EDA ponderado con diseño muestral complejo (`R/30_eda.R`, `R/31_eda_figuras.R`, `R/utils_viz.R`)

- **Fecha:** 2026-12-07
- **Norma vigente:** `docs/DECISIONES_VARIABLES_ENA.md` **v1.2.4** (commit `8f88f30`, actualizada antes del código)
- **Implementación y tests:** `R/utils_viz.R`, `R/30_eda.R`, `R/31_eda_figuras.R`, `_targets.R`, `tests/testthat/test-30_eda.R` (commit `1a13d42`)
- **Diagnóstico previo:** `diagnosticos/87_diag_6_eda_train.R`
- **Verificación integral:** `diagnosticos/88_verificar_6_eda.R`
- **Entorno:** R 4.6.1, `renv` 1.3.1, DuckDB 2.0.0 (`memory_limit='3GB'`, `threads=4`), `survey`, `ggplot2`, `patchwork`, `scales`, `targets`, `testthat` 3.3.2, `lintr` 3.4.0.

---

## 1. Resumen ejecutivo (HECHO vs INTERPRETACIÓN)

### HECHO (verificado en `ena_train.parquet`, 2015–2023)
- Todo el EDA se ejecutó **estrictamente sobre `data/processed/ena_train.parquet`** (`908,182` filas, `ANIO ∈ [2015, 2023]`, candado anti-fuga verificado tanto en código como en tests unitarios; cero acceso a `Valid 2024` ni `Test 2025`).
- Diseño muestral complejo ejecutado en `survey`: `svydesign(ids = ~UPM_GRUPO, strata = ~ANIO, weights = ~PESO, nest = TRUE)` con **0 estratos con 1 sola UPM** (*lonely PSUs*) y `0` filas con `PESO <= 0` o `NA`.
- **Prevalencia global ponderada de `ORIENTACION_MERCADO = 1` en Train (2015–2023):** **38.45 %** (`SE = 0.00349`, `IC 95% = [37.76 %, 39.13 %]`).
- **Serie temporal y efecto de diseño Kish (`1 + CV²(PESO)`):**
  - En `2015–2022` (`CONGLOMERADO`), la prevalencia ponderada se mantiene entre `35.63 %` (`2019`) y `41.88 %` (`2022`), con `SE = 0.0073–0.0086` y `deff_kish = 1.56–1.65`.
  - En `2023` (`NSEGM`), la prevalencia ponderada es `42.77 %`, pero `deff_kish` salta a **16.84** (>10×) por la dispersión extrema de `FACTOR_PRODUCTOR` (`min = 2.63e-07`, `max = 25,615.79`), elevando el `SE` a **`0.0210`** (`IC 95% = [38.65 %, 46.88 %]`) pese a triplicar las UPMs (`6,955` vs `~2,070`).
- **Brecha geográfica ponderada:** **Costa 63.89 %** (`[62.80 %, 64.98 %]`) vs **Selva 56.11 %** (`[55.03 %, 57.18 %]`) vs **Sierra 30.10 %** (`[29.35 %, 30.85 %]`). Callao (`CCDD = 07`) tiene solo `20` registros en Train (etiquetado explícitamente como `(n=20)` en la Figura 2).
- **Tabla 1 ponderada completa (`30_tabla1_perfil_ponderado.csv`):** `102` filas cubriendo las **28 predictoras** (24 Ex-Ante + 4 Completo), con medias/SE, medianas ponderadas `[P25–P75]` y pruebas por diseño (`svyttest` y Rao-Scott `svychisq`).
  - Variables continuas clave (`Mediana ponderada Mercado vs Autoconsumo`): `PRODUCCION_KG` (**600.0 vs 120.0 kg**), `P217_SUP_ha` (**0.24 vs 0.04 ha**), `P1001A_TOTAL` (**S/ 1,146.3 vs S/ 511.6**), `P104_SUP_ha` (**2.5 vs 1.6 ha**).
- **Insumos de calidad y colinealidad para Etapa 40 (`recipes`):**
  - `19` de `28` predictoras tienen `0 %` NA; `4` presentan NA estructural (`P101` 27.0 % ponderado en 2018/2021; `P901`, `P905`, `P1106` 14.0 % en 2021) y `5` tienen NA no estructural `< 0.01 %` (`P217_SUP_ha` 61 filas, `PRODUCCION_KG` 6, `P236/P238/P240` 1 fila cada una).
  - Colinealidad Spearman alta en `P217_SUP_ha`–`PRODUCCION_KG` (**ρ = 0.836**) y `P1104_A`–`P101` (**ρ = 0.719**).
  - `10` categorías con frecuencia bruta `< 1 %` (`P213`, `P1105`, `P1106`, `CCDD = 07`).
- **Pipeline, inspección visual y pruebas:**
  - `targets::tar_make()` ejecutó únicamente los 2 targets nuevos (`eda_tablas_train` en `1m 31.9s` y `eda_figuras_train` en `4.9s`; `23 skipped`). La prueba de regeneración autónoma tras borrar `30_fig1_serie_temporal.png` pasó (`1 completed, 24 skipped`).
  - Se inspeccionaron visualmente las **5 figuras PNG (300 dpi)**; tras detectar y corregir dos detalles (precisión `0.01 ha` en la mediana de superficie cosechada en la Fig. 4 y conteo dinámico `9 de 28` en el pie de la Fig. 5), se regeneró solo `eda_figuras_train` (`5.5 s`, `24 skipped`) y se re-verificaron visualmente.
  - Estado final: `tar_outdated() == character(0)`, `lintr = 0` (`R`, `tests`, `_targets.R`), `testthat = 46 bloques / 446 aserciones pasadas / 0 fallos / 0 errores`.

### INTERPRETACIÓN (implicancias directas para el paper y el Paso 7)
- El salto de `deff_kish` (`1.63 -> 16.84`) en `2023` confirma cuantitativamente por qué la decisión `P3` (normalización/acotamiento de pesos extremos al entrenar modelos en Etapa 40) debe evaluarse con cuidado: dejar `PESO` crudo sin regularización en la función de pérdida haría que un pequeño grupo de filas de `2023` con `PESO > 1,000` domine el gradiente.
- En `PRODUCCION_KG`, la mediana ponderada es 5× mayor en cultivos orientados al mercado (`600` vs `120 kg`), pero `svyttest` sobre la media cruda arroja `p = 0.0765` por la cola derecha extrema (`max = 6,000,000 kg`). Esto respalda metodológicamente tanto reportar medianas/RIC en la Tabla 1 como aplicar `log1p()` en modelos lineales (GLM/Elastic Net) en la Etapa 40.

---

## 2. Tablas verificadas (extractos literales de `results/30_eda/tablas/`)

### 2.1 Serie temporal ponderada y `deff_kish` (`30_tabla2_serie_temporal.csv`)

| ANIO | MARCO | n_filas | n_upms | prevalencia_pond | se | deff_kish |
|---:|---|---:|---:|---:|---:|---:|
| 2015 | CONGLOMERADO | 100,061 | 2,062 | 0.3901 | 0.00837 | 1.648 |
| 2016 | CONGLOMERADO | 116,527 | 2,062 | 0.3858 | 0.00763 | 1.611 |
| 2017 | CONGLOMERADO | 120,029 | 2,058 | 0.3694 | 0.00757 | 1.575 |
| 2018 | CONGLOMERADO | 117,294 | 2,062 | 0.3726 | 0.00726 | 1.607 |
| 2019 | CONGLOMERADO | 115,757 | 2,073 | 0.3563 | 0.00766 | 1.611 |
| 2021 | CONGLOMERADO | 121,660 | 2,072 | 0.3646 | 0.00768 | 1.563 |
| 2022 | CONGLOMERADO | 105,066 | 2,087 | 0.4188 | 0.00857 | 1.634 |
| 2023 | NSEGM | 111,788 | 6,955 | 0.4277 | 0.02100 | 16.835 |

### 2.2 Regiones naturales (`30_tabla3_geografia.csv`)

| Región | n_filas | prevalencia_pond | se | IC 95% inf | IC 95% sup |
|---|---:|---:|---:|---:|---:|
| Costa | 154,878 | 0.6389 | 0.00557 | 0.6280 | 0.6498 |
| Sierra | 571,390 | 0.3010 | 0.00382 | 0.2935 | 0.3085 |
| Selva | 181,914 | 0.5611 | 0.00549 | 0.5503 | 0.5718 |

### 2.3 Resumen de las 7 variables numéricas/enteras (`30_tabla1_perfil_ponderado.csv`)

| Variable | Media global | Mediana global | Mediana Mercado | Mediana Autoconsumo | p-valor (`svyttest`) |
|---|---:|---:|---:|---:|---:|
| `P104_SUP_ha` | 6.05 | 2.00 | 2.50 | 1.60 | `4.76e-04` |
| `NUM_PARCELAS` | 4.52 | 3.00 | 3.00 | 3.00 | `2.50e-26` |
| `P1104_A` | 54.08 | 54.00 | 53.00 | 54.00 | `2.66e-23` |
| `P101` | 27.77 | 27.00 | 25.00 | 28.00 | `8.85e-87` |
| `P217_SUP_ha` | 0.38 | 0.08 | 0.24 | 0.04 | `< 1e-300` |
| `PRODUCCION_KG` | 5,075.50 | 240.00 | 600.00 | 120.00 | `7.65e-02` |
| `P1001A_TOTAL` | 3,035.18 | 675.10 | 1,146.32 | 511.64 | `5.28e-108` |

---

## 3. Artefactos generados y hashes MD5 (16 archivos)

| Archivo | Tamaño (bytes) | MD5 |
|---|---:|---|
| `results/30_eda/tablas/30_tabla1_perfil_ponderado.csv` | 19,489 | `46e4e22cffb6736adea6a1124284e97c` |
| `results/30_eda/tablas/30_tabla2_serie_temporal.csv` | 1,480 | `b29d0ae2ce161ad573ddc79fdbbec0dd` |
| `results/30_eda/tablas/30_tabla3_geografia.csv` | 3,323 | `9b10bc96bfa7e781afc30ce34685b678` |
| `results/30_eda/tablas/30_tabla4_top15_cultivos.csv` | 1,873 | `320a69b6ff81c2004ef84211e9478f68` |
| `results/30_eda/tablas/30_tabla5_faltantes.csv` | 1,744 | `80d3ea30dacd7f9c30c61bb8f729866e` |
| `results/30_eda/tablas/30_tabla6_spearman_numericas.csv` | 531 | `00214fe3f48bb797f259ebf9df2760e0` |
| `results/30_eda/figuras/30_fig1_serie_temporal.png` | 117,018 | `af167c4dcae82578e579d5713a7e8a6e` |
| `results/30_eda/figuras/30_fig1_serie_temporal.pdf` | 53,155 | `5e8be9252314eda0c65e183398df1622` |
| `results/30_eda/figuras/30_fig2_geografia_departamentos.png` | 127,410 | `42a9d923f948a90ce285666da4880427` |
| `results/30_eda/figuras/30_fig2_geografia_departamentos.pdf` | 45,186 | `1b919553827eee420424b6c93036c5e8` |
| `results/30_eda/figuras/30_fig3_top15_cultivos.png` | 166,404 | `54f6270e134435370616256fe981e895` |
| `results/30_eda/figuras/30_fig3_top15_cultivos.pdf` | 46,512 | `16d607fcef7ee477683167029de9cb15` |
| `results/30_eda/figuras/30_fig4_numericas_log1p.png` | 109,013 | `dbff6599e6b9561672a6085cdffbfbb0` |
| `results/30_eda/figuras/30_fig4_numericas_log1p.pdf` | 44,855 | `2b903a5958e9c725e149df3264231f18` |
| `results/30_eda/figuras/30_fig5_diagnostico_calidad.png` | 172,752 | `3dd9795e9fc3509f41cfaca694d03a07` |
| `results/30_eda/figuras/30_fig5_diagnostico_calidad.pdf` | 45,420 | `537eef22a2d94b61f1edb1c06d62b372` |

---

## 4. Salidas literales de verificación (`diagnosticos/88_verificar_6_eda.R`)

```text
=== 1. targets::tar_outdated() ===
character(0)

Tabla 1: 102 filas, 28 variables unicas (esperado 28)

=== 4. lintr completo ===
lintr: R=0 | tests=0 | _targets.R=0

=== 5. Suite completa testthat ===
RESUMEN TESTTHAT: bloques=46 | passed=446 | failed=0 | error=0 | skipped=0

=== VERIFICACION PASO 6 COMPLETADA OK ===
```

---

## 5. Autochequeo contra las reglas del proyecto

| Regla | Estado | Evidencia |
|---|---|---|
| 100 % R, cero Python, cero instalación de paquetes | CUMPLE | Usa exclusivamente `survey`, `ggplot2`, `patchwork`, `scales`, `duckdb`, `targets` del `renv` existente |
| Norma actualizada antes del código | CUMPLE | `DECISIONES v1.2.4` en commit `8f88f30`, previo a `1a13d42` |
| Archivos `<= 300` líneas y funciones `<= 100` líneas | CUMPLE | `utils_viz.R` = 98, `30_eda.R` = 257, `31_eda_figuras.R` = 275, `test-30_eda.R` = 123 |
| Paleta única centralizada en `R/utils_viz.R` | CUMPLE | Todas las figuras usan `paleta_ena()`, `tema_ena()` y `guardar_figura_ena()` |
| Cero invalidación de targets previos (`config.yml` intacto) | CUMPLE | `tar_make()` corrió `2 completed, 23 skipped` y al pulir figuras `1 completed, 24 skipped` |
| Anti-fuga estricto (`ANIO <= 2023`) | CUMPLE | Candado explícito en `interno_cargar_train_eda()` y `interno_fig4_numericas_log1p()`, probado en `test-30_eda.R` |
| Inspección visual real de las 5 figuras PNG | CUMPLE | Revisadas visualmente; corregidos 2 detalles menores en Fig. 4 y Fig. 5 y re-verificadas |
| `lintr == 0` y suite completa `testthat` verde | CUMPLE | `lintr = 0`; `46 bloques / 446 passed / 0 failed / 0 error` |
| `docs/CONTEXTO_*` del usuario sin tocar | CUMPLE | `git add` ejecutado solo con rutas explícitas |

---

## 6. Lo NO verificado en este paso

1. No se calculó ninguna estadística ni gráfico sobre `Valid 2024` ni `Test 2025` (deliberado por política anti-fuga).
2. Los archivos PDF vectoriales se verificaron en existencia y tamaño no nulo (`44–53 KB` con dispositivo `cairo_pdf`), mientras que la inspección visual pixel a pixel se realizó sobre las versiones `PNG (300 dpi)` generadas por el mismo objeto `ggplot`.
3. Las decisiones de preprocesamiento (`log1p`, agrupación de categorías raras `< 1 %`, manejo de NA estructurales y tratamiento de pesos extremos `P3`) se formalizarán y evaluarán mediante Rolling CV en la Etapa 40 (Paso 7).

---

## 7. Trazabilidad de commits (Paso 6)

1. `8f88f30` — `docs: DECISIONES v1.2.4 (Paso 6: diseno survey EDA Train y salidas 30_eda)`
2. `1a13d42` — `feat(6): EDA ponderado con survey sobre Train, utils_viz, 5 figuras y tests`
3. *(Siguiente commit)* — `docs(6): informe, diagnostico y verificaciones del EDA ponderado`
