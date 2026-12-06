# INFORME PASO 4.5 — Implementación de reglas de calidad de `P217_SUP_ha` (R-A) y `PRODUCCION_KG` (R-B)

**Fecha:** 2026-12-06  
**Norma rectora:** `docs/DECISIONES_VARIABLES_ENA.md` **v1.2** (cierre de pendiente **P2**).  
**Commits realizados (solo F0 y F1):**
- **F0:** `741adb2` — `docs(4.5-diag): informes 4.4-cierre y 4.5-diag, scripts y salidas` (23 archivos).
- **F1:** `b649f19` — `docs: DECISIONES v1.2 (cierre P2, regla P217 en todos los anios, UPM_GRUPO, limitaciones)` (1 archivo).
- **F2–F4:** **SIN commit** (pendiente de revisión).

---

## 1. Archivos creados o modificados en F2–F3 (líneas y función más larga)

| Archivo | Estado | Líneas | Función más larga (líneas) | Propósito |
|---|---|---:|---|---|
| `config/calidad.yml` | Creado | 15 | n/a | Parámetros R-A (`10`), R-B (`20`, `1e6`, `n>=50`, `<=2023`) y rutas |
| `R/13_calidad_produccion.R` | Creado | 219 | `aplicar_reglas_calidad` (96) | `leer_calidad`, `calcular_medianas_rendimiento`, `aplicar_reglas_calidad` |
| `_targets.R` | Modificado (+46) | 179 | n/a | Añade `arch_calidad`, `medianas_rendimiento`, `dataset_modelo_final`, `tabla_calidad_conteos` |
| `config/variables.yml` | Modificado (4 líneas) | 356 | n/a | Actualiza solo `decision:` y `descripcion:` de `P217_SUP_ha` y `PRODUCCION_KG` (`DEC v1.2`) |
| `docs/diccionario_variables.csv` | Regenerado por `targets` | 33 | n/a | Actualizado automáticamente por target `diccionario_variables` (ver §5) |
| `tests/testthat/test-13_calidad.R` | Creado | 124 | `mk_filas_13` (13) | Pruebas sintéticas (a)–(h) de R-A, R-B, anti-fuga 2024 e idempotencia |
| `diagnosticos/74_verificar_45_impl.R` | Creado | 167 | `hash_parquet_cols` (15) | Verificaciones V1–V6 y 6 salidas `diagnosticos/salidas/45i_*.csv` |

---

## 2. Fragmentos literales de las reglas implementadas

**a) Cálculo de medianas `ANIO <= 2023` tras R-A (`R/13_calidad_produccion.R:41-70`):**
```r
      "WITH base AS (",
      "  SELECT P204_COD, P204_NOM, ANIO, P217_SUP_ha, P104_SUP_ha, PRODUCCION_KG",
      "  FROM read_parquet('%s')",
      "  WHERE ANIO <= %d",
      "), con_ra AS (",
      "  SELECT P204_COD, P204_NOM, PRODUCCION_KG,",
      "    CASE",
      "      WHEN P217_SUP_ha IS NOT NULL AND P104_SUP_ha IS NOT NULL",
      "        AND P217_SUP_ha > %.15g * P104_SUP_ha THEN NULL",
      "      ELSE P217_SUP_ha",
      "    END AS p217_corr",
      "  FROM base",
      "), con_rend AS (",
      "  SELECT P204_COD, P204_NOM,",
      "    CASE WHEN p217_corr > 0 AND PRODUCCION_KG IS NOT NULL",
      "      THEN PRODUCCION_KG / p217_corr END AS rend",
      "  FROM con_ra",
      "), nom_moda AS (",
      "  SELECT P204_COD, P204_NOM,",
      "    ROW_NUMBER() OVER (PARTITION BY P204_COD ORDER BY COUNT(*) DESC, P204_NOM ASC) AS rn",
      "  FROM con_rend GROUP BY P204_COD, P204_NOM",
      ")",
      "SELECT r.P204_COD, m.P204_NOM,",
      "  CAST(COUNT(r.rend) AS INTEGER) AS n,",
      "  median(r.rend) AS mediana",
      "FROM con_rend r",
      "INNER JOIN nom_moda m ON r.P204_COD = m.P204_COD AND m.rn = 1",
      "GROUP BY r.P204_COD, m.P204_NOM",
      "HAVING COUNT(r.rend) >= %d",
      "ORDER BY n DESC, r.P204_COD ASC"
```

**b) Aplicación de R-A, luego R-B, y escritura con `SELECT * REPLACE` (`R/13_calidad_produccion.R:150-173` y `196-202`):**
```r
      "    CASE",
      "      WHEN p.P217_SUP_ha IS NOT NULL AND p.P104_SUP_ha IS NOT NULL",
      "        AND p.P217_SUP_ha > %.15g * p.P104_SUP_ha THEN NULL",
      "      ELSE p.P217_SUP_ha",
      "    END AS p217_new",
      "  FROM v_in p",
      "  LEFT JOIN v_med m ON p.P204_COD = m.P204_COD",
      "), paso_rb AS (",
      "  SELECT ID_FILA_CULTIVO, ANIO, P217_SUP_ha, PRODUCCION_KG, p217_new, mediana,",
      "    (P217_SUP_ha IS NOT NULL AND p217_new IS NULL) AS flag_ra,",
      "    CASE WHEN p217_new > 0 AND PRODUCCION_KG IS NOT NULL",
      "      THEN PRODUCCION_KG / p217_new END AS rend",
      "  FROM paso_ra",
      ")",
      "SELECT ID_FILA_CULTIVO, ANIO, p217_new, flag_ra,",
      "  (rend IS NOT NULL AND rend > %.15g) AS flag_rb_tope,",
      "  (rend IS NOT NULL AND mediana IS NOT NULL AND rend >= %.15g * mediana) AS flag_rb_20x,",
      "  CASE",
      "    WHEN (rend IS NOT NULL AND rend > %.15g)",
      "      OR (rend IS NOT NULL AND mediana IS NOT NULL AND rend >= %.15g * mediana) THEN NULL",
      "    ELSE PRODUCCION_KG",
      "  END AS prod_new",
      "FROM paso_rb"
```
```r
        "COPY (",
        "  SELECT p.* REPLACE (c.p217_new AS P217_SUP_ha, c.prod_new AS PRODUCCION_KG)",
        "  FROM v_in p INNER JOIN v_corr c ON p.ID_FILA_CULTIVO = c.ID_FILA_CULTIVO",
        "  ORDER BY p.ID_FILA_CULTIVO",
        ") TO '%s' (FORMAT PARQUET, COMPRESSION 'ZSTD')"
```

---

## 3. Controles iniciales (C1–C4) y commits F0–F1 (salida literal)

```text
=== C1: git log --oneline -1 ===
e658afa chore(lint): desactivar object_usage_linter (falsos positivos con targets)
=== C2: git status --short (24 archivos exactos: 23 '??' + ' M docs/DECISIONES_VARIABLES_ENA.md') ===
 M docs/DECISIONES_VARIABLES_ENA.md
?? diagnosticos/71_diag_45_c3_esquema_uniones.R ... (23 archivos exactos de 4.4-cierre y 4.5-diag)
=== C3 ===
docs/DECISIONES_VARIABLES_ENA.md: Versión 1.2 — 2026-12-06; contiene regla PRODUCCION_KG (>= 20 x mediana) y P217 > 10 x P104.
=== C4 ===
C4 lintr avisos: 0
C4 TESTTHAT: passed=335, failed=0, error=0
```

```text
F0: [main 741adb2] docs(4.5-diag): informes 4.4-cierre y 4.5-diag, scripts y salidas (23 files changed, 2026 insertions(+))
F1: [main b649f19] docs: DECISIONES v1.2 (cierre P2, regla P217 en todos los anios, UPM_GRUPO, limitaciones) (1 file changed, 24 insertions(+), 11 deletions(-))
```

---

## 4. Verificaciones F3 (V1–V9, salida real)

### V1 y V2 — Contrato de parquet e inmutabilidad de las otras 37 columnas
```text
=== V1: Filas, columnas y orden exacto ===
Original: 1218953 filas x 39 cols | Final: 1218953 filas x 39 cols | orden identico: TRUE

=== V2: MD5 de las 37 columnas distintas de P217_SUP_ha y PRODUCCION_KG ===
MD5 37 cols orig: 8be9ab855fe565e08084e885454552b4
MD5 37 cols fin : 8be9ab855fe565e08084e885454552b4
Identico: TRUE
```

### V3 — Medianas (`median()` de DuckDB) vs `45_d3b_rendimiento_cultivos_n50.csv` y exacto sin R-A
```text
Cultivos con mediana: impl=294, d3b=294, emparejados=294
Cultivos con diferencia (|mediana - p50_sin_ra| > 1e-6 o distinto n): 3
 P204_COD     P204_NOM n_d3b n_impl p50_sin_ra   mediana  diff_exacto diff_round2
     1438 PASTO KIKUYO  2531   2530  20000.000 20000.000 0.000000e+00        0.00
     2104 CEBADA GRANO 18258  18257   1111.111  1111.111 1.136868e-12        0.00
     2109  MAIZ CHOCLO 12339  12338   6083.333  6081.667 1.666667e+00        1.66
```
Los otros `291/294` cultivos coinciden exactamente (`< 1e-6`). Los únicos 3 con cambio en `n` o mediana son exactamente los 3 afectados por R-A.

### V4 — R-A (`P217_SUP_ha > 10 * P104_SUP_ha`): conteos todos los años y detalle solo `ANIO <= 2023`
```text
 ANIO n_filas n_ra
 2015  100061    0
 2016  116527    0
 2017  120029    0
 2018  117294    0
 2019  115757    0
 2021  121660    0
 2022  105066    3
 2023  111788    0
 2024  158988    0
 2025  151783    0

 ID_FILA_CULTIVO ANIO P204_COD     P204_NOM p217_orig P104_SUP_ha razon_p217_p104 p217_fin prod_fin
          698765 2022     1438 PASTO KIKUYO     0.276        0.02           13.80       NA     6000
          713578 2022     2109  MAIZ CHOCLO     1.000        0.03           33.33       NA    10000
          733782 2022     2104 CEBADA GRANO   250.000       15.24           16.40       NA    60000
```

### V5 — R-B (`rend > 1e6` o `>= 20x mediana`): conteos todos los años y detalle solo `ANIO <= 2023`
```text
 ANIO n_filas n_ra_p217 n_rb_total n_rb_tope n_rb_20x n_rb_ambos
 2015  100061         0          2         0        2          0
 2016  116527         0          3         1        3          1
 2017  120029         0          1         0        1          0
 2018  117294         0          0         0        0          0
 2019  115757         0          0         0        0          0
 2021  121660         0          0         0        0          0
 2022  105066         3          0         0        0          0
 2023  111788         0          0         0        0          0
 2024  158988         0          0         0        0          0
 2025  151783         0          0         0        0          0

Total R-B en ANIO <= 2023: 6 (tope=1, 20x=6, ambos=1)
 ID_FILA_CULTIVO ANIO P204_COD        P204_NOM P217_SUP_ha  prod_orig        rend  mediana     razon     motivo
          138670 2016     1422  PASTO DACTILYS     0.02500 750000.000 30000000.00 20000.00 1500.0000 tope_y_20x
          166191 2016     2205        MARACUYA     0.00100    160.000   160000.00  6666.67   24.0000        20x
           17911 2015     2111          QUINUA     0.01311    271.844    20735.62   920.00   22.5387        20x
           82642 2015     2701 AVENA FORRAJERA     0.50000 100376.000   200752.00 10000.00   20.0752        20x
          121637 2016     1401         ALFALFA     0.10000  48000.000   480000.00 24000.00   20.0000        20x
          309061 2017     2823            MUÑA     0.00020     12.000    60000.00  3000.00   20.0000        20x
```
*(En `2024` y `2025`: `0` filas cambiadas por R-A y `0` por R-B; solo conteos reportados.)*

### V6 — Doble ejecución (borrar parquet final y medianas CSV, regenerar con `tar_make()`)
```text
               artefacto                         md5_run1                         md5_run2 identico
 parquet_final_contenido 3ad4a10af10d4679d495095d07cffc85 3ad4a10af10d4679d495095d07cffc85     TRUE
   parquet_final_binario 2e9f0aeb9175f074520dbb5996ae3b60 2e9f0aeb9175f074520dbb5996ae3b60     TRUE
    medianas_csv_binario 18dea447388c5df448e33dcf22cbaec3 18dea447388c5df448e33dcf22cbaec3     TRUE
```

### V7 — `targets::tar_make()` (re-ejecuciones, MD5 de `ena_dataset_modelo.parquet` y 2.ª corrida)
- **Primera `tar_make()` tras F2:** `✔ ended pipeline [2m 21.4s, 11 completed, 6 skipped]`.
  - Targets re-ejecutados: `arch_variables` (edición de `config/variables.yml`) disparó `diccionario_variables`, `db_armonizado` (por `invisible(arch_variables)` en `_targets.R`), `dataset_modelo`, `tabla_na_poblacion`, `tabla_cascada_poblacion` y `validacion_dataset_modelo`; además se ejecutaron los 4 targets nuevos (`arch_calidad`, `medianas_rendimiento`, `dataset_modelo_final`, `tabla_calidad_conteos`). `db_ingesta` y los 5 targets de archivos de entrada inalterados fueron saltados (`6 skipped`).
  - **Inmutabilidad de `ena_dataset_modelo.parquet`:** `MD5 ANTES: 71eb26800993f2a7447ff3021206a768` == `MD5 DESPUES: 71eb26800993f2a7447ff3021206a768` (`identico: TRUE`).
- **Segunda `tar_make()` y `tar_outdated()`:**
```text
✔ skipped pipeline [451ms, 17 skipped]
tar_outdated() longitud: 0
```

### V8 — `lintr` y `testthat` completo (sin arreglar fallo preexistente por `variables.yml`)
```text
=== V8a: lintr ===
Total avisos lintr: 0

=== V8b: testthat ===
13_calidad: ....................... (23/23 aprobadas)
utils_io: ..................1.......................
══ Failed ══════════════════════════════════════════════════════════════════════
── 1. Failure ('test-utils_io.R:44:3'): leer_variables verifica exactamente 28 p
Expected `all(grepl("^DEC §4\\.[12]-#[0-9]+$", decisiones))` to be TRUE.
Differences:
`actual`:   FALSE
`expected`: TRUE
V8 TESTTHAT: passed=357, failed=1, error=0
```
- **Reporte del fallo en `test-utils_io.R:44:3` (NO corregido según V8):** `test-utils_io.R:44` exige que `decision:` cumpla `^DEC §4\.[12]-#[0-9]+$`; al actualizar `config/variables.yml` a `"DEC v1.2 §4.2-#25"` y `"DEC v1.2 §4.2-#26"` según F2.4, esa aserción regex falla únicamente en esas dos entradas. Todas las demás 357 aserciones (`334` preexistentes + `23` nuevas de `test-13_calidad.R`) pasaron sin errores.

### V9 — Revisión anti-fuga (`grep ORIENTACION_MERCADO`)
```text
=== V9: grep ORIENTACION_MERCADO en R/13_calidad_produccion.R y diagnosticos/74+ ===
0 coincidencias (NINGUNA referencia a ORIENTACION_MERCADO)
```

---

## 5. Desviaciones declaradas

1. **Fallo esperado en `tests/testthat/test-utils_io.R:44`:** causado por citar `"DEC v1.2"` en el campo `decision:` de `P217_SUP_ha` y `PRODUCCION_KG` en `config/variables.yml` (F2.4). Cumpliendo V8, NO se modificó `test-utils_io.R` y queda reportado para decidir en revisión si se relaja el regex del test (p. ej. `^DEC (v[0-9.]+ )?§4\.[12]-#[0-9]+$`) o si se mantiene `"DEC §4.2-#25"` en `decision:` dejando `"DEC v1.2"` en `descripcion:`.
2. **Actualización automática de `docs/diccionario_variables.csv`:** no fue editado manualmente; al correr `targets::tar_make()` (V7), el target existente `diccionario_variables` lo regeneró desde `config/variables.yml` (2 filas actualizadas: `P217_SUP_ha` y `PRODUCCION_KG`), manteniendo `test-12_trazabilidad_y_contratos.R` en `135/135` aprobadas.
3. **`tar_source()` en `_targets.R`:** se añadió `"R/13_calidad_produccion.R"` al vector de `tar_source()` para que los 4 targets nuevos resuelvan las funciones de Etapa 13.

---

## 6. HECHOS separados de INTERPRETACIÓN

### HECHOS
- `data/processed/ena_dataset_modelo_final.parquet` tiene exactamente `1,218,953` filas y las mismas `39` columnas en el mismo orden que `ena_dataset_modelo.parquet`.
- El MD5 de las `37` columnas distintas de `P217_SUP_ha` y `PRODUCCION_KG` es idéntico (`8be9ab855fe565e08084e885454552b4`).
- `medianas_rendimiento_cultivo.csv` contiene `294` cultivos (`ANIO <= 2023`, `n >= 50` tras R-A); `291/294` coinciden `< 1e-6` con el diagnóstico sin R-A y los otros `3` son exactamente `1438`, `2104` y `2109`.
- R-A anula `3` filas en total (todas `2022`: `698765`, `713578`, `733782`; `0` en `2024–2025`).
- R-B anula `6` filas en total (`2` en 2015, `3` en 2016, `1` en 2017; `1` por tope `> 1e6` y `>= 20x`, `5` solo por `>= 20x`; `0` en `2024–2025`).
- Doble ejecución reproduce exactamente MD5 de contenido (`3ad4a10af10d4679d495095d07cffc85`), MD5 binario del parquet (`2e9f0aeb9175f074520dbb5996ae3b60`) y MD5 del CSV de medianas (`18dea447388c5df448e33dcf22cbaec3`).
- `lintr` = `0` avisos; `testthat` = `357` aprobadas, `1` fallo (`test-utils_io.R:44`); `tar_outdated()` = `0`; `grep ORIENTACION_MERCADO` en `R/13` y `74+` = `0`.

### INTERPRETACIÓN
- Las reglas R-A y R-B operan de forma quirúrgica y determinista (`9` celdas anuladas entre `1,218,953` filas, `0` afectaciones en `2024–2025`), cerrando el pendiente **P2** sin alterar ninguna otra variable ni introducir fuga temporal o del objetivo.

---

## 7. Lo no verificado (fuera de alcance)

- Filas individuales de `2024` y `2025` y cualquier métrica de `ORIENTACION_MERCADO` (prohibido por protocolo anti-fuga).
- Deflactor IPC Nacional INEI para `P1001A_TOTAL` (paso 4.6).
- Commit del código de F2–F4 (se hará tras revisión y decisión sobre `test-utils_io.R:44` / `docs/diccionario_variables.csv`).

---

## 8. Checklist punto por punto

| Punto | Requisito | Estado |
|---|---|---|
| C1–C4 | `HEAD=e658afa`, 24 archivos exactos, `DECISIONES` v1.2, `335` tests y `0` lints | **cumplido** |
| F0–F1 | Commits `741adb2` (23 archivos) y `b649f19` (`DECISIONES` v1.2) | **cumplido** |
| F2.1–2.4 | `config/calidad.yml`, `R/13_calidad_produccion.R` (219 líneas), 4 targets `file`, `variables.yml` | **cumplido** |
| F2.5 | `tests/testthat/test-13_calidad.R` cubre (a)–(h), `23/23` aprobadas | **cumplido** |
| V1–V2 | `1,218,953 x 39` orden idéntico; MD5 37 columnas intactas idéntico | **cumplido** |
| V3 | `294` medianas; solo `1438`, `2104`, `2109` difieren por R-A | **cumplido** |
| V4–V5 | R-A `3` filas 2022 (`698765`, `713578`, `733782`); R-B `6` filas `<=2023`; `0` en 2024–2025 | **cumplido** |
| V6–V7 | Doble ejecución MD5 idénticos; `ena_dataset_modelo` MD5 idéntico; 2.ª `tar_make()` 17 skipped, `tar_outdated()` vacío | **cumplido** |
| V8 | `lintr` = `0`; `testthat` = `357` aprobadas, `1` fallo en `test-utils_io.R:44` reportado sin modificar | **cumplido** |
| V9 | Anti-fuga: `0` referencias a `ORIENTACION_MERCADO` en `R/13` y `74+` | **cumplido** |
| F4 | `diagnosticos/INFORME_4_5.md` sin commit de F2–F4 | **cumplido** |

---

## 9. Salida literal de `git log --oneline -4` y `git status --short`

```text
b649f19 docs: DECISIONES v1.2 (cierre P2, regla P217 en todos los anios, UPM_GRUPO, limitaciones)
741adb2 docs(4.5-diag): informes 4.4-cierre y 4.5-diag, scripts y salidas
e658afa chore(lint): desactivar object_usage_linter (falsos positivos con targets)
fdb3fb5 docs(4.4): informe, scripts de verificacion y salidas
```

```text
 M _targets.R
 M config/variables.yml
 M docs/diccionario_variables.csv
?? R/13_calidad_produccion.R
?? config/calidad.yml
?? diagnosticos/74_verificar_45_impl.R
?? diagnosticos/INFORME_4_5.md
?? diagnosticos/salidas/45i_v3_comparacion_medianas.csv
?? diagnosticos/salidas/45i_v4_ra_detalle_le2023.csv
?? diagnosticos/salidas/45i_v4_ra_por_anio.csv
?? diagnosticos/salidas/45i_v5_conteos_todos_anios.csv
?? diagnosticos/salidas/45i_v5_rb_detalle_le2023.csv
?? diagnosticos/salidas/45i_v6_doble_ejecucion.csv
?? tests/testthat/test-13_calidad.R
```
