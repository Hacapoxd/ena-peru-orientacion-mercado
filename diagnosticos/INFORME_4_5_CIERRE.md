# INFORME 4.5-CIERRE — Corrección `decision:` (opción A), regeneración de diccionario y commits de Paso 4.5

**Fecha:** 2026-12-06  
**Norma:** `docs/DECISIONES_VARIABLES_ENA.md` **v1.2**.  
**Estado de este informe:** `diagnosticos/INFORME_4_5_CIERRE.md` (**SIN commitear**).

---

## 1. Hashes de los 2 commits de Paso 2

- **Commit A (6 archivos):** `b6aa409` — `feat(4.5): reglas de calidad P217 y PRODUCCION_KG (R-A, R-B) en R/13`
- **Commit B (8 archivos):** `9df0458` — `docs(4.5): informe, verificaciones y salidas`

---

## 2. Controles iniciales (C1–C3, salida literal)

```text
=== C1: git log --oneline -1 ===
b649f19 docs: DECISIONES v1.2 (cierre P2, regla P217 en todos los anios, UPM_GRUPO, limitaciones)
=== C2: git status --short ===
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
=== C3: MD5 de referencia ===
data/processed/ena_dataset_modelo.parquet : 71eb26800993f2a7447ff3021206a768
data/processed/ena_dataset_modelo_final.parquet : 2e9f0aeb9175f074520dbb5996ae3b60
results/13_calidad/tablas/medianas_rendimiento_cultivo.csv : 18dea447388c5df448e33dcf22cbaec3
```

---

## 3. Paso 1 — Corrección `decision:`, `tar_make()`, MD5, `testthat` y `lintr` (salida literal)

### 1.1 Líneas previas literales en `config/variables.yml`
```yaml
268:     decision: "DEC v1.2 §4.2-#25"
269:     descripcion: "Superficie cosechada en ha (< 0.0001 a NA; NA si P217 > 10 x P104 en todos los años; corrige 2015; DEC v1.2)."
277:     decision: "DEC v1.2 §4.2-#26"
278:     descripcion: "Producción en kg (>= 0; P219_EQUIV_KG es peso de 1 unidad; NA si rend > 1,000,000 kg/ha o >= 20 x mediana cultivo 2015-2023 con n>=50; DEC v1.2)."
```

### 1.2 `git diff config/variables.yml` completo vs `HEAD` (`b649f19`)
```diff
diff --git a/config/variables.yml b/config/variables.yml
index 68557fb..37cff45 100644
--- a/config/variables.yml
+++ b/config/variables.yml
@@ -266,7 +266,7 @@ predictoras:
     valores_validos: {min: 0.0001}
     na_estructural: []
     decision: "DEC §4.2-#25"
-    descripcion: "Superficie cosechada en ha (< 0.0001 a NA; en 2018 NA si P217 > 10 x P104; corrige 2015)."
+    descripcion: "Superficie cosechada en ha (< 0.0001 a NA; NA si P217 > 10 x P104 en todos los años; corrige 2015; DEC v1.2)."
 
   - nombre: "PRODUCCION_KG"
     bloque: "completo"
@@ -275,7 +275,7 @@ predictoras:
     valores_validos: {min: 0}
     na_estructural: []
     decision: "DEC §4.2-#26"
-    descripcion: "Producción en kg (>= 0; P219_EQUIV_KG es el peso de una unidad de medida, no la producción; incluye cosechó/cosechará)."
+    descripcion: "Producción en kg (>= 0; P219_EQUIV_KG es peso de 1 unidad; NA si rend > 1,000,000 kg/ha o >= 20 x mediana cultivo 2015-2023 con n>=50; DEC v1.2)."
 
   - nombre: "P1001A_TOTAL"
     bloque: "completo"
```
Confirmado: los únicos cambios en `config/variables.yml` vs `HEAD` son los dos campos `descripcion:` de `P217_SUP_ha` y `PRODUCCION_KG` (`decision:` vuelve a `"DEC §4.2-#25"` y `"DEC §4.2-#26"`).

### 1.3 `targets::tar_make()`
```text
✔ arch_variables completed [360ms, 11.14 kB]
✔ diccionario_variables completed [80ms, 5.12 kB]
✔ db_armonizado completed [47.2s, 126.10 MB]
✔ dataset_modelo completed [26.6s, 14.48 MB]
✔ tabla_na_poblacion completed [210ms, 1.32 kB]
✔ tabla_cascada_poblacion completed [360ms, 835 B]
✔ validacion_dataset_modelo completed [32.2s, 694.03 kB]
✔ ended pipeline [1m 52.9s, 7 completed, 10 skipped]
```
- **Motivo de cada re-ejecución:** el cambio en `config/variables.yml` invalidó `arch_variables`, lo cual disparó `diccionario_variables`, `db_armonizado` (por `invisible(arch_variables)`), `dataset_modelo` y sus 3 targets directos de tablas/validación (`tabla_na_poblacion`, `tabla_cascada_poblacion`, `validacion_dataset_modelo`). Al mantenerse idéntico el hash de `dataset_modelo`, `targets` saltó automáticamente `medianas_rendimiento`, `dataset_modelo_final` y `tabla_calidad_conteos` (10 skipped).

### 1.4 `git diff docs/diccionario_variables.csv` vs `HEAD`
```diff
diff --git a/docs/diccionario_variables.csv b/docs/diccionario_variables.csv
index 5a5fe29..33752b8 100644
--- a/docs/diccionario_variables.csv
+++ b/docs/diccionario_variables.csv
@@ -26,8 +26,8 @@
 "P101","ex_ante","UA","entera","min=0; max=89","2018, 2021","DEC §4.1-#22","Años de experiencia independiente (0-89; NA en 2018 y 2021; NA si P101 > P1104_A)."
 "REGION","ex_ante","UA","categorica","1, 2, 3","","DEC §4.1-#23","Región derivada por ubigeo INEI (1 Costa, 2 Sierra, 3 Selva)."
 "CCDD","ex_ante","UA","categorica","01, 02, 03, 04, 05, 06, 07, 08, 09, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25","","DEC §4.1-#24","Código departamental (01-25; sin NA en CODIGO = 1)."
-"P217_SUP_ha","completo","Cultivo","numerica","min=1e-04","","DEC §4.2-#25","Superficie cosechada en ha (< 0.0001 a NA; en 2018 NA si P217 > 10 x P104; corrige 2015)."
-"PRODUCCION_KG","completo","Cultivo","numerica","min=0","","DEC §4.2-#26","Producción en kg (>= 0; P219_EQUIV_KG es el peso de una unidad de medida, no la producción; incluye cosechó/cosechará)."
+"P217_SUP_ha","completo","Cultivo","numerica","min=1e-04","","DEC §4.2-#25","Superficie cosechada en ha (< 0.0001 a NA; NA si P217 > 10 x P104 en todos los años; corrige 2015; DEC v1.2)."
+"PRODUCCION_KG","completo","Cultivo","numerica","min=0","","DEC §4.2-#26","Producción en kg (>= 0; P219_EQUIV_KG es peso de 1 unidad; NA si rend > 1,000,000 kg/ha o >= 20 x mediana cultivo 2015-2023 con n>=50; DEC v1.2)."
 "P1001A_TOTAL","completo","UA","numerica","min=0","","DEC §4.2-#27","Gasto agrícola total deflactado a soles constantes (S/ >= 0; excluye insumos Cap. 200E; IPC Nacional INEI)."
 "P707_1","completo","UA","binaria","1, 2","","DEC §4.2-#28","Uso de información de precios (1 Sí, 2 No); simultánea a la venta, nunca en Ex-Ante."
 "P219_EQUIV_KG","auxiliar","Cultivo","numerica","","","DEC §5","Peso en kg por una unidad de medida, no producción (factor de conversión solo para calcular PRODUCCION_KG)."
```

### 1.5–1.7 MD5 post-`tar_make`, 2.ª corrida `targets`, `lintr` y `testthat`
```text
=== 1.5: MD5 post tar_make vs C3 ===
data/processed/ena_dataset_modelo_final.parquet : 2e9f0aeb9175f074520dbb5996ae3b60 | identico_C3=True
data/processed/ena_dataset_modelo.parquet : 71eb26800993f2a7447ff3021206a768 | identico_C3=True
results/13_calidad/tablas/medianas_rendimiento_cultivo.csv : 18dea447388c5df448e33dcf22cbaec3 | identico_C3=True

=== 1.6: segunda tar_make() y tar_outdated() ===
✔ skipped pipeline [431ms, 17 skipped]
tar_outdated() longitud: 0

=== 1.7a: lintr ===
Total avisos lintr: 0

=== 1.7b: testthat ===
1.7b TESTTHAT: passed=358, failed=0, error=0
```

---

## 4. Paso 2 — `git diff --cached --stat` y commits (salida literal)

### Commit A (`b6aa409`, 6 archivos)
```text
 R/13_calidad_produccion.R        | 219 +++++++++++++++++++++++++++++++++++++++
 _targets.R                       |  48 ++++++++-
 config/calidad.yml               |  15 +++
 config/variables.yml             |   4 +-
 docs/diccionario_variables.csv   |   4 +-
 tests/testthat/test-13_calidad.R | 124 ++++++++++++++++++++++
 6 files changed, 409 insertions(+), 5 deletions(-)

[main b6aa409] feat(4.5): reglas de calidad P217 y PRODUCCION_KG (R-A, R-B) en R/13
```

### Commit B (`9df0458`, 8 archivos)
```text
 diagnosticos/74_verificar_45_impl.R                | 167 +++++++++++
 diagnosticos/INFORME_4_5.md                        | 307 +++++++++++++++++++++
 .../salidas/45i_v3_comparacion_medianas.csv        | 295 ++++++++++++++++++++
 diagnosticos/salidas/45i_v4_ra_detalle_le2023.csv  |   4 +
 diagnosticos/salidas/45i_v4_ra_por_anio.csv        |  11 +
 .../salidas/45i_v5_conteos_todos_anios.csv         |  11 +
 diagnosticos/salidas/45i_v5_rb_detalle_le2023.csv  |   7 +
 diagnosticos/salidas/45i_v6_doble_ejecucion.csv    |   4 +
 8 files changed, 806 insertions(+)

[main 9df0458] docs(4.5): informe, verificaciones y salidas
```

---

## 5. Paso 3 — Cifras para revisión (salida literal, sin interpretar)

### 3.1 `results/13_calidad/tablas/conteos_reglas_por_anio.csv`
```csv
"ANIO","n_filas","n_ra_p217","n_rb_total","n_rb_tope","n_rb_20x","n_rb_ambos"
2015,100061,0,2,0,2,0
2016,116527,0,3,1,3,1
2017,120029,0,1,0,1,0
2018,117294,0,0,0,0,0
2019,115757,0,0,0,0,0
2021,121660,0,0,0,0,0
2022,105066,3,0,0,0,0
2023,111788,0,0,0,0,0
2024,158988,0,0,0,0,0
2025,151783,0,0,0,0,0
```

### 3.2 `results/13_calidad/tablas/medianas_rendimiento_cultivo.csv` (`n_filas_datos = 294`, 295 líneas con encabezado)
```csv
"P204_COD","P204_NOM","n","mediana"
"2108","MAIZ AMILACEO",73614,1052.63157894737
"1401","ALFALFA",58085,24000
"1171","PLATANO",52298,9444.44444444445
"2612","PAPA BLANCA",50253,9600
"2107","MAIZ AMARILLO DURO",28222,2066.66666666667
```

### 3.3 Conteo de líneas y función más larga de `R/13_calidad_produccion.R`
```text
R/13_calidad_produccion.R            219 lineas  (función más larga: aplicar_reglas_calidad = 96 líneas)
config/calidad.yml                    15 lineas
tests/testthat/test-13_calidad.R     124 lineas
_targets.R                           179 lineas
```

### 3.4 Contenido literal de `config/calidad.yml`
```yaml
# Parámetros de calidad de superficies y producción (Paso 4.5, cierre de P2)
# Fuente normativa: docs/DECISIONES_VARIABLES_ENA.md v1.2 (§4.2-#25 y §4.2-#26)

reglas:
  k_p217_p104: 10              # DEC v1.2 §4.2-#25 (P217_SUP_ha > 10 * P104_SUP_ha -> NA)
  k_mediana: 20                # DEC v1.2 §4.2-#26 (rend >= 20 * mediana_cultivo -> NA)
  tope_rend_kg_ha: 1000000     # DEC v1.2 §4.2-#26 (rend > 1,000,000 kg/ha -> NA)
  n_min_cultivo: 50            # DEC v1.2 §4.2-#26 (mínimo de filas con rend para mediana)
  anio_max_referencia: 2023    # DEC v1.2 §4.2-#26 (medianas solo con Train 2015-2023)

rutas:
  parquet_entrada: "data/processed/ena_dataset_modelo.parquet"                  # DEC v1.2 §4.2-#25/#26
  parquet_salida: "data/processed/ena_dataset_modelo_final.parquet"             # DEC v1.2 §4.2-#25/#26
  medianas_csv: "results/13_calidad/tablas/medianas_rendimiento_cultivo.csv"    # DEC v1.2 §4.2-#26
  conteos_csv: "results/13_calidad/tablas/conteos_reglas_por_anio.csv"          # DEC v1.2 §4.2-#25/#26
```

### 3.5 `CORR-12` en `docs/trazabilidad.csv` (sin editar)
```csv
"CORR-12","Anular P217_SUP_ha cuando P217 > 10 x P104 exclusivamente en 2018","R/11_armonizar.R::ejecutar_armonizacion_ua","sql/04_superficie_cultivo.sql","tests/testthat/test-11_armonizar.R","db_armonizado","implementada"
```
**Reporte 3.5:** `docs/trazabilidad.csv` SÍ contiene `CORR-12`, pero **NO menciona `R/13_calidad_produccion.R` ni `dataset_modelo_final` (ni `test-13_calidad.R`)**, y su descripción aún dice `"exclusivamente en 2018"`. No fue editado en cumplimiento de 3.5.

---

## 6. Verificación final (salida literal)

```text
=== git log --oneline -5 ===
9df0458 docs(4.5): informe, verificaciones y salidas
b6aa409 feat(4.5): reglas de calidad P217 y PRODUCCION_KG (R-A, R-B) en R/13
b649f19 docs: DECISIONES v1.2 (cierre P2, regla P217 en todos los anios, UPM_GRUPO, limitaciones)
741adb2 docs(4.5-diag): informes 4.4-cierre y 4.5-diag, scripts y salidas
e658afa chore(lint): desactivar object_usage_linter (falsos positivos con targets)

=== git status --short ===
?? diagnosticos/INFORME_4_5_CIERRE.md
```

---

## 7. HECHOS separados de INTERPRETACIÓN, desviaciones y lo no verificado

### HECHOS
- Se restauraron únicamente los campos `decision:` de `P217_SUP_ha` (`"DEC §4.2-#25"`) y `PRODUCCION_KG` (`"DEC §4.2-#26"`) en `config/variables.yml`, manteniendo `"DEC v1.2"` en `descripcion:`.
- `targets::tar_make()` regeneró `docs/diccionario_variables.csv` cambiando únicamente esas 2 filas; los 3 archivos de C3 (`ena_dataset_modelo.parquet`, `ena_dataset_modelo_final.parquet`, `medianas_rendimiento_cultivo.csv`) mantuvieron MD5 idéntico; la 2.ª corrida saltó `17/17` y `tar_outdated()` quedó vacío.
- `testthat` aprobó **`358/358`** (`0` fallos, `0` errores) y `lintr` devolvió **`0` avisos**.
- Se realizaron los 2 commits explícitos: **`b6aa409`** (6 archivos) y **`9df0458`** (8 archivos).
- `docs/trazabilidad.csv` aún no refleja `R/13_calidad_produccion.R` ni `dataset_modelo_final` en `CORR-12`.

### INTERPRETACIÓN
- La opción A restauró la compatibilidad completa con `test-utils_io.R:44` sin modificar tests ni alterar los artefactos de datos, dejando cerrado el Paso 4.5 con 0 avisos de linter y 358/358 pruebas en verde. La actualización de `CORR-12` en `docs/trazabilidad.csv` puede abordarse en un `chore` menor o al inicio de 4.6.

### Desviaciones
- Ninguna respecto al prompt.

### Lo no verificado
- Filas individuales de `2024–2025` y `ORIENTACION_MERCADO` (prohibido por anti-fuga).
- Deflactor IPC Nacional INEI de `P1001A_TOTAL` (paso 4.6).

---

## 8. Checklist punto por punto

| Punto | Requisito | Estado |
|---|---|---|
| C1–C3 | `HEAD=b649f19`, 14 archivos exactos en `git status`, 3 MD5 guardados | **cumplido** |
| 1.1–1.2 | Líneas previas mostradas; solo `decision:` vuelto a `DEC §4.2-#25/#26`; `git diff` verificado | **cumplido** |
| 1.3–1.4 | `tar_make()` regeneró `diccionario_variables.csv` (solo 2 filas cambiadas) | **cumplido** |
| 1.5–1.6 | 3/3 MD5 idénticos a C3; 2.ª `tar_make()` 17 skipped; `tar_outdated()` vacío | **cumplido** |
| 1.7 | `testthat`: `358/358` aprobados (`0` fallos); `lintr`: `0` avisos | **cumplido** |
| Paso 2 | Commit A `b6aa409` (6 archivos) y Commit B `9df0458` (8 archivos) con `git add` explícito | **cumplido** |
| Paso 3 | Salidas literales 3.1–3.4 y reporte 3.5 de `CORR-12` en `docs/trazabilidad.csv` sin editar | **cumplido** |
| Verificación final | `git log --oneline -5` y `git status --short` (solo `?? diagnosticos/INFORME_4_5_CIERRE.md`) | **cumplido** |
