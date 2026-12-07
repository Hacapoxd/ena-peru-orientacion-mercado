# INFORME 4.5d — Cierre de la revisión de código (P1–P5)

**Fecha:** 2026-12-07  
**Norma rectora:** `docs/DECISIONES_VARIABLES_ENA.md` **v1.2.1** (commit `09535ce`).  
**Script de verificación (solo R):** `diagnosticos/82_verificar_45d.R`.

---

## 1. Resumen

- **HECHO:** Fase 0 en verde: árbol limpio (`8d848a5`), `targets::tar_outdated() == character(0)`, línea base `testthat` = `369/369` (`0` fallos), `lintr` = `0` avisos y 4 respaldos en `diagnosticos/cache/pre45d/` verificados con MD5 idéntico.
- **HECHO:** Se publicó primero `docs/DECISIONES_VARIABLES_ENA.md` **v1.2.1** en commit propio (`09535ce`) y luego se aplicaron únicamente P1–P5 en commit `bf33daa` (12 archivos, `+135/-54` líneas), sin tocar `config/*.yml`, `R/10_ingesta.R` ni cuerpos de funciones existentes de `R/utils_io.R`.
- **HECHO:** `tar_outdated()` previo a `tar_make()` listó 9 targets (sin `db_ingesta`, `arch_config` ni `arch_cols_ingesta`). `targets::tar_make()` completó en `107.78 s` (`9 completed, 8 skipped`).
- **HECHO:** En datos reales (`1,218,953` filas): `ena_dataset_modelo_final.parquet` y `medianas_rendimiento_cultivo.csv` reprodujeron **MD5 idéntico** al respaldo; `ena_dataset_modelo.parquet` difirió únicamente en `P217_SUP_ha` de exactamente 8 filas de 2018 (`> 10 × P104_SUP_ha`); y en `conteos_reglas_por_anio.csv` solo `n_ra_p217` de 2018 pasó de `0` a `8`.
- **HECHO:** Post-cambios: `tar_outdated() == character(0)`, `lintr` = `0` avisos y `testthat` = `40` bloques / `381` aserciones (`+12` netas respecto a `369`), `0` fallos, `0` errores.
- **INTERPRETACIÓN:** El autochequeo (§7) documenta evidencia medida contra cada regla del proyecto; el dictamen de calidad corresponde al revisor (Claude).

---

## 2. Controles iniciales (Fase 0 — salidas literales)

### 2.1 Git inicial

```text
=== git status --short ===
(vacío — árbol de trabajo limpio)

=== git log --oneline -5 ===
8d848a5 docs(4.5c): metricas de codigo y paquetes para revision
54a4ac3 docs(diag): informe 4.5b y cierre 4.5
ec0fb68 docs(trazabilidad): actualizar CORR-12 y desfases claros (CORR-04,05,07,08,09) a DECISIONES v1.2
9df0458 docs(4.5): informe, verificaciones y salidas
b6aa409 feat(4.5): reglas de calidad P217 y PRODUCCION_KG (R-A, R-B) en R/13
```

### 2.2 `tar_outdated()`, respaldos con MD5, `lintr` y `testthat` iniciales

```text
=== F0.2 targets::tar_outdated() ===
character(0)

=== F0.4 Respaldos en diagnosticos/cache/pre45d/ y MD5 ===
OK | data/processed/ena_dataset_modelo.parquet | bytes=14479272 | md5_orig=71eb26800993f2a7447ff3021206a768 | md5_bak=71eb26800993f2a7447ff3021206a768
OK | data/processed/ena_dataset_modelo_final.parquet | bytes=14480676 | md5_orig=2e9f0aeb9175f074520dbb5996ae3b60 | md5_bak=2e9f0aeb9175f074520dbb5996ae3b60
OK | results/13_calidad/tablas/medianas_rendimiento_cultivo.csv | bytes=10629 | md5_orig=18dea447388c5df448e33dcf22cbaec3 | md5_bak=18dea447388c5df448e33dcf22cbaec3
OK | results/13_calidad/tablas/conteos_reglas_por_anio.csv | bytes=309 | md5_orig=8ce9cf9a837d02b5218a69df353588ab | md5_bak=8ce9cf9a837d02b5218a69df353588ab

=== F0.3a lintr ===
Total lints: 0

=== F0.3b testthat ===
10_ingesta: ...............................
11_armonizar: ............................
11_armonizar_43c: .................................
12_poblacion: ...................
12_trazabilidad_y_contratos: ..................................................................................................................................................
13_calidad: .......................
utils_io: ..........................................
utils_validacion: .........................................

RESUMEN TESTTHAT: passed=369, failed=0, error=0, skipped=0, warning=0
```

---

## 3. Cambios en `docs/DECISIONES_VARIABLES_ENA.md` v1.2.1 (diff literal, commit `09535ce`)

```diff
diff --git a/docs/DECISIONES_VARIABLES_ENA.md b/docs/DECISIONES_VARIABLES_ENA.md
index 46d437b..ee3a071 100644
--- a/docs/DECISIONES_VARIABLES_ENA.md
+++ b/docs/DECISIONES_VARIABLES_ENA.md
@@ -3,7 +3,7 @@
 | Campo | Detalle |
 |---|---|
 | **Documento** | `docs/DECISIONES_VARIABLES_ENA.md` (especificación oficial del Paso 1) |
-| **Versión** | 1.2 — 2026-12-06 |
+| **Versión** | 1.2.1 — 2026-12-07 |
 | **Estado** | APROBADO (salvo los puntos marcados como **PENDIENTE** en la Sección 10) |
 | **Rol** | Fuente única de verdad para: (1) reconstruir `R/01`–`R/02`, (2) la nueva arquitectura, (3) el anexo de trazabilidad del artículo |
 | **Evidencia de respaldo** | Todos en `diagnosticos/`: `INFORME_REVISION_VARIABLES.md`, `INFORME_VERIFICACION_PIPELINE.md`, `INFORME_CUESTIONARIOS_FICHAS.md`, `INFORME_FILTRO_50HA_Y_P146.md`, `INFORME_DIAGNOSTICO_INGESTA.md`, `INFORME_DIAGNOSTICO_C09.md`, `INFORME_4_3A_PREARMONIZACION.md`, `INFORME_4_5_DIAG.md` y sus salidas en `diagnosticos/salidas/` |
@@ -117,7 +117,7 @@
 
 | # | Variable | Nivel | Construcción exacta | Valores / tratamiento | Notas |
 |---|---|---|---|---|---|
-| 25 | `P217_SUP_ha` | Cultivo | Oficial cuando existe (2016–2017, 2019, 2021–2025). **2015:** `(P217_SUP_1 + P217_SUP_2/1000) × EQUIV de P104` (**sin `P1202`**). **2018:** igual, pero con `EQUIV de P1202`. | ha; `< 0.0001` → NA. **Regla de coherencia (v1.2, todos los años):** NA si `P217_SUP_ha > 10 × P104_SUP_ha`. | Corrige el bug de 2015 (113 filas infladas hasta 10,000×). La regla `10 × P104` (antes solo 2018) se aplica ahora a **todos los años**; en la serie 2015–2023 afecta 8 filas de 2018 (ya anuladas en armonización) y 3 de 2022. Se aplica en `R/13_calidad_produccion.R`, antes de la validación de `PRODUCCION_KG`. |
+| 25 | `P217_SUP_ha` | Cultivo | Oficial cuando existe (2016–2017, 2019, 2021–2025). **2015:** `(P217_SUP_1 + P217_SUP_2/1000) × EQUIV de P104` (**sin `P1202`**). **2018:** igual, pero con `EQUIV de P1202`. | ha; `< 0.0001` → NA. **Regla de coherencia (v1.2, todos los años):** NA si `P217_SUP_ha > 10 × P104_SUP_ha`. | Corrige el bug de 2015 (113 filas infladas hasta 10,000×). La regla `10 × P104` (antes solo 2018) se aplica ahora a **todos los años**; en la serie 2015–2023 afecta 8 filas de 2018 (ya anuladas en armonización) y 3 de 2022. Se aplica en `R/13_calidad_produccion.R`, antes de la validación de `PRODUCCION_KG`. v1.2.1: la regla vive solo en R/13 (R-A); se eliminó la copia de sql/04 (solo 2018). Afecta 8 filas de 2018 y 3 de 2022 en 2015–2023; los datasets finales no cambian. |
 | 26 | `PRODUCCION_KG` | Cultivo | `(P219_CANT_1 + P219_CANT_2/1000) × P219_EQUIV_KG` | kg ≥ 0. **Se eliminan** los topes `EQUIV > 1000`, `CANT_1 ≥ 9,999,999` y `CANT_2 ≥ 999` (no son centinelas). **Validación (v1.2):** ver regla abajo. | `P219_EQUIV_KG` es el peso de **una unidad** de medida, no la producción. Recupera 8,151 cosechas válidas (alfalfa por cortes, forrajes). Incluye producción "cosechó/cosechará" (limitación). |
 | 27 | `P1001A_TOTAL` | UA | Gasto agrícola total, deflactado a soles constantes | S/ ≥ 0 | Excluye insumos de Cap. 200E. Deflactor: IPC Nacional INEI (P1). |
 | 28 | `P707_1` | UA | Directo | 1/2 | Uso de información de precios. Simultánea a la venta (riesgo de causalidad inversa). **Nunca en Ex-Ante.** |
@@ -158,6 +158,7 @@
 - **Hallazgo clave:** al ponderar, el salto 2022→2023 en superficie cosechada desaparece (mediana 0.100 → 0.100 ha). El salto no ponderado es efecto del nuevo muestreo por áreas, y los pesos INEI lo corrigen. **Todas las métricas descriptivas y de evaluación se reportan ponderadas.**
 - Desde 2023 los pesos tienen otra escala (mediana 63 → 14.5, con valores cercanos a 0). La normalización de pesos para entrenar queda **PENDIENTE** (Sección 10).
 - **`UPM_GRUPO` (v1.2):** `UPM_GRUPO` = marco + `UPM` (marco = `CONGLOMERADO` en 2015–2022, `NSEGM` en 2023–2025). Se crea en el paso 5 (partición) y es el grupo para la validación cruzada. Motivo: 3,930 códigos de `UPM` se repiten entre ambos marcos con numeraciones independientes (verificado en 4.4). Para el bootstrap del test 2025 no hace falta (todo es `NSEGM`).
+- **Auditoría de calidad (v1.2.1):** las tablas de cascada de población y de % de NA incluyen 2024–2025; solo cuentan filas y NA de predictoras, nunca el objetivo ni datos de ajuste del modelo. No es análisis previo al modelado.
 
 ---
 
@@ -189,7 +190,7 @@
 | 9 | Ingestar `MODULO_ORIGEN` y hacer explícito el filtro `CAP200AB` | `R/01`, `R/02` | Hoy depende de `P219_EQUIV_KG` |
 | 10 | Normalizar `UA` (sin ceros a la izquierda) en todas las llaves | `R/01` | Riesgo latente en 2021 |
 | 11 | Edad del titular `15–100` | `R/02` | 334 filas anuladas |
-| 12 | NA en las filas con `P217 > 10 × P104` (v1.2: **todos los años**; 8 filas de 2018 y 3 de 2022) | `R/02`, `R/13` | Error de unidad del INEI |
+| 12 | NA en las filas con `P217 > 10 × P104` (v1.2: **todos los años**; 8 filas de 2018 y 3 de 2022) | `R/13` | Error de unidad del INEI |
 | 13 | Construir `ORIENTACION_MERCADO` incluyendo `P220_1_CANT_2` | `R/02` | 2 filas en 2016 |
 | 14 | Quitar el filtro de universo basado en `P219_EQUIV_KG` | `R/02` | Reemplazado por F4 y F5 |
 | 15 | Corregir el diccionario del estudio (`P208`, `P219_EQUIV_KG`, `P204_TIPO`) | `docs/` | Definiciones erróneas |
@@ -233,4 +234,5 @@
 | 1.1 | 2026-11-29 | Aprobados P1 (deflactor IPC Nacional INEI) y P2 (validación de rendimiento por cultivo). |
 | 1.1.1 | 2026-12-02 | Corrección de redacción (sin cambio de decisiones): `C09` en 2015–2022 usa `P1206_SUP_1/2` y `P1202_EQUIV_1/2` (no `P1206`); `P1206` desde 2023 es maquinaria; `P1202_*` desde 2023 es otro bloque. Actualizados §2.2, §5 y corrección #7. Verificado en `INFORME_DIAGNOSTICO_C09.md`. |
 | 1.1.2 | 2026-12-05 | Aprobadas las decisiones del 4.3-A: R1 `C09` nulo se conserva (§2.2); R2 duplicados de `CAP200E` (var. 9–11); R3 F4 exige `P208`/`P212` en 2015–2024; R4 filas idénticas se conservan (§2.1); R5 regla `10 × P104` solo 2018 (var. 25); R6 `P214` (var. 8); R7 `P101 > 89` → NA (var. 22); R8 F2/F3 antes de agregar (§2.1); R10 `PESO > 0` (§6). R1 y R4 sujetas a verificación en 4.3-B. Cifras corregidas: 8,151 (antes 8,551) y 15,247 filas (antes 15,245). |
-| 1.2 | 2026-12-06 | Cierre de P2: regla de `PRODUCCION_KG` (≥ 20 × mediana del cultivo o > 1,000,000 kg/ha; medianas solo 2015–2023). Regla `P217 > 10 × P104` extendida a todos los años (reemplaza la regla solo-2018; corrección #12). `UPM_GRUPO` (§6). Confirmadas R1 y R4 en 4.3-B (se quita "sujeto a verificación"). Rutas de informes movidas a `diagnosticos/`. Limitaciones 10–13 (§9). Universo tras F6: 1,218,953 filas, 272,494 UA. |
\ No newline at end of file
+| 1.2 | 2026-12-06 | Cierre de P2: regla de `PRODUCCION_KG` (≥ 20 × mediana del cultivo o > 1,000,000 kg/ha; medianas solo 2015–2023). Regla `P217 > 10 × P104` extendida a todos los años (reemplaza la regla solo-2018; corrección #12). `UPM_GRUPO` (§6). Confirmadas R1 y R4 en 4.3-B (se quita "sujeto a verificación"). Rutas de informes movidas a `diagnosticos/`. Limitaciones 10–13 (§9). Universo tras F6: 1,218,953 filas, 272,494 UA. |
+| 1.2.1 | 2026-12-07 | Regla 10×P104 solo en R/13 (se quita la copia de sql/04); aclaración de auditoría de calidad con 2024–2025 (§6). |
```

---

## 4. Código: `git diff` literal completo de P1–P5 (commit `bf33daa`)

Nota de estructura CSV (`docs/trazabilidad.csv`): verificado post-edición = `4,085` bytes, UTF-8 sin BOM (`BOM = FALSE`), LF (`CR = 0`, `LF = 16`), `7` columnas, `15` filas de datos.

```diff
diff --git a/R/11_armonizar.R b/R/11_armonizar.R
index 3f2917e..c1b446d 100644
--- a/R/11_armonizar.R
+++ b/R/11_armonizar.R
@@ -1,6 +1,6 @@
 # Armonización 4.3-B/C/D: orquestador en base separada (ena_armonizado.duckdb)
 # Adjunta ena_v2.duckdb en READ_ONLY; único escritor de ena_armonizado.duckdb = "11_armonizar"
-# Referencias: DEC v1.1.2 (§2.1, §2.2, §3, §4.1, §4.2, §6, §8), CONTEXTO §7.1
+# Referencias: DEC v1.2 (§2.1, §2.2, §3, §4.1, §4.2, §6, §8), CONTEXTO §7.1
 # Correcciones: CORR-02..14 (sin aplicar F5/F6; sin exportar parquet intermedios)
 
 # Materializa las 5 tablas armonizadas en la base de destino (ena_armonizado.duckdb)
@@ -61,7 +61,7 @@ exportar_salidas_armonizacion <- function(conflictos, contrastes, aud_43c,
     validacion_conflictos_ua.csv = conflictos,
     contraste_c09_por_anio.csv = contrastes$c09_por_anio,
     contraste_corr04_2015.csv = contrastes$corr04_2015,
-    contraste_corr12_p217.csv = contrastes$corr12_por_anio,
+    contraste_p217_por_anio.csv = contrastes$p217_por_anio,
     auditoria_p219_por_anio.csv = aud_43c$p219_por_anio,
     auditoria_insumos_por_anio.csv = aud_43c$insumos_por_anio
   )
diff --git a/R/12_poblacion.R b/R/12_poblacion.R
index 3bb6359..02662b0 100644
--- a/R/12_poblacion.R
+++ b/R/12_poblacion.R
@@ -1,6 +1,6 @@
 # Etapa 12 (Paso 4.4): Población de estudio (F1-F6) y dataset del modelo
 # Lee data/processed/ena_armonizado.duckdb en read_only = TRUE; nunca escribe en DuckDB.
-# Referencias: DEC v1.1.2 (§2.1, §2.2, §3-§6), CONTEXTO §7.1; CORR-01, CORR-09, CORR-14
+# Referencias: DEC v1.2 (§2.1, §2.2, §3-§6), CONTEXTO §7.1; CORR-01, CORR-09, CORR-14
 # ANTI-FUGA: nunca calcula distribución, media ni conteos por clase del objetivo en 2024-2025.
 
 interno_detectar_prohibidas <- function(cols, prohib_exactas, prohib_regex) {
@@ -32,10 +32,7 @@ interno_resolver_csv_12 <- function(ruta_out, archivo, raiz) {
 interno_abrir_vista_parquet <- function(ruta_parquet, cfg) {
   checkmate::assert_file_exists(ruta_parquet, access = "r")
   con <- interno_duckdb_memoria(cfg)
-  DBI::dbExecute(con, sprintf(
-    "CREATE TEMP VIEW v_modelo AS SELECT * FROM read_parquet('%s')",
-    interno_escapar_sql(ruta_parquet)
-  ))
+  crear_vista_parquet(con, "v_modelo", ruta_parquet)
   con
 }
 
@@ -274,14 +271,10 @@ construir_dataset_modelo <- function(cfg = NULL, vars_cfg = NULL, ruta_db_armoni
     collapse = ", "
   )
   qid <- as.character(DBI::dbQuoteIdentifier(con, ctx$espec$id_fila))
-  asegurar_directorio(dirname(ruta_pq))
-  DBI::dbExecute(con, sprintf(
-    paste(
-      "COPY (SELECT %s FROM cultivo_armonizado WHERE %s ORDER BY %s)",
-      "TO '%s' (FORMAT PARQUET, COMPRESSION 'ZSTD')"
-    ),
-    sel_cols, wf, qid, interno_escapar_sql(ruta_pq)
-  ))
+  consulta_pq <- sprintf(
+    "SELECT %s FROM cultivo_armonizado WHERE %s ORDER BY %s", sel_cols, wf, qid
+  )
+  copiar_a_parquet(con, consulta_pq, ruta_pq)
 
   res_val <- if (validar) {
     validar_dataset_pointblank(ruta_pq, ctx$cfg, ctx$vars_cfg, ctx$espec, ruta_html = NULL)
diff --git a/R/13_calidad_produccion.R b/R/13_calidad_produccion.R
index 56e8e5b..35eb07a 100644
--- a/R/13_calidad_produccion.R
+++ b/R/13_calidad_produccion.R
@@ -1,5 +1,5 @@
 # Etapa 13 (Paso 4.5): Reglas de calidad de P217_SUP_ha (R-A) y PRODUCCION_KG (R-B)
-# Referencias: docs/DECISIONES_VARIABLES_ENA.md v1.2 (§4.2-#25, §4.2-#26, §8-#12, §10-P2)
+# Referencias: docs/DECISIONES_VARIABLES_ENA.md v1.2 (§4.2-#25, §4.2-#26, CORR-12, §10-P2)
 # ANTI-FUGA: medianas solo con ANIO <= 2023; nunca lee ni calcula nada sobre la variable objetivo.
 
 leer_calidad <- function(ruta = "config/calidad.yml", raiz = here::here()) {
@@ -133,10 +133,7 @@ aplicar_reglas_calidad <- function(ruta_parquet, medianas, cal, ruta_salida = NU
   con <- interno_duckdb_memoria(cfg)
   on.exit(cerrar_duckdb(con), add = TRUE)
 
-  DBI::dbExecute(con, sprintf(
-    "CREATE TEMP VIEW v_in AS SELECT * FROM read_parquet('%s')",
-    interno_escapar_sql(ruta_parquet)
-  ))
+  crear_vista_parquet(con, "v_in", ruta_parquet)
   duckdb::duckdb_register(con, "v_med", as.data.frame(med_df), overwrite = TRUE)
   on.exit(duckdb::duckdb_unregister(con, "v_med"), add = TRUE)
 
@@ -190,22 +187,14 @@ aplicar_reglas_calidad <- function(ruta_parquet, medianas, cal, ruta_salida = NU
     cols_in <- DBI::dbListFields(con, "v_in")
     n_in <- as.integer(DBI::dbGetQuery(con, "SELECT COUNT(*) AS n FROM v_in")$n[[1L]])
     ruta_out_abs <- ruta_proyecto(ruta_salida, raiz = raiz)
-    asegurar_directorio(dirname(ruta_out_abs))
     # SELECT * REPLACE preserva todas las demás columnas, tipos y orden sin tocar el objetivo
-    DBI::dbExecute(con, sprintf(
-      paste(
-        "COPY (",
-        "  SELECT p.* REPLACE (c.p217_new AS P217_SUP_ha, c.prod_new AS PRODUCCION_KG)",
-        "  FROM v_in p INNER JOIN v_corr c ON p.ID_FILA_CULTIVO = c.ID_FILA_CULTIVO",
-        "  ORDER BY p.ID_FILA_CULTIVO",
-        ") TO '%s' (FORMAT PARQUET, COMPRESSION 'ZSTD')"
-      ),
-      interno_escapar_sql(ruta_out_abs)
-    ))
-    DBI::dbExecute(con, sprintf(
-      "CREATE TEMP VIEW v_out AS SELECT * FROM read_parquet('%s')",
-      interno_escapar_sql(ruta_out_abs)
-    ))
+    consulta_out <- paste(
+      "SELECT p.* REPLACE (c.p217_new AS P217_SUP_ha, c.prod_new AS PRODUCCION_KG)",
+      "FROM v_in p INNER JOIN v_corr c ON p.ID_FILA_CULTIVO = c.ID_FILA_CULTIVO",
+      "ORDER BY p.ID_FILA_CULTIVO"
+    )
+    copiar_a_parquet(con, consulta_out, ruta_out_abs)
+    crear_vista_parquet(con, "v_out", ruta_out_abs)
     cols_out <- DBI::dbListFields(con, "v_out")
     n_out <- as.integer(DBI::dbGetQuery(con, "SELECT COUNT(*) AS n FROM v_out")$n[[1L]])
     if (!identical(cols_in, cols_out) || !identical(n_in, n_out)) {
diff --git a/R/utils_armonizacion.R b/R/utils_armonizacion.R
index cdb3fbf..f0bb9dd 100644
--- a/R/utils_armonizacion.R
+++ b/R/utils_armonizacion.R
@@ -1,6 +1,6 @@
 # Utilidades SQL, auditoría y validación de la armonización (Pasos 4.3-B y 4.3-C)
 # Solo define funciones (sin ejecución al hacer source).
-# Referencias: DEC v1.1.2 (§2.1, §2.2, §3, §4.1, §4.2, §6, §8)
+# Referencias: DEC v1.2 (§2.1, §2.2, §3, §4.1, §4.2, §6, §8)
 
 sql_join_llave_ua <- function(a, b) {
   cols <- c("ANIO", "CCDD", "CCPP", "CCDI", "UPM", "ID_UA", "UA")
@@ -124,10 +124,9 @@ auditar_correcciones_43b <- function(con) {
     ),
     sql_join_llave_ua("c", "s"), sql_join_llave_ua("c", "l")
   )))
-  corr12 <- tibble::as_tibble(DBI::dbGetQuery(con, paste(
+  p217_anio <- tibble::as_tibble(DBI::dbGetQuery(con, paste(
     "SELECT ANIO, COUNT(*) AS n_filas_cultivo,",
     "  SUM(CASE WHEN flag_p217_lt_00001 THEN 1 ELSE 0 END) AS filas_p217_lt_00001,",
-    "  SUM(CASE WHEN flag_p217_corr12 THEN 1 ELSE 0 END) AS filas_p217_corr12,",
     "  SUM(CASE WHEN P217_SUP_ha IS NULL THEN 1 ELSE 0 END) AS filas_p217_na",
     "FROM v_superficie_cultivo GROUP BY ANIO ORDER BY ANIO"
   )))
@@ -135,7 +134,7 @@ auditar_correcciones_43b <- function(con) {
     c09_por_anio = c09_anio,
     corr04_2015 = corr04_2015,
     corr05_p1215a1_ausente = !("P1215A_1" %in% DBI::dbListFields(con, "ena_raw")),
-    corr12_por_anio = corr12
+    p217_por_anio = p217_anio
   )
 }
 
diff --git a/R/utils_io.R b/R/utils_io.R
index 72c952f..9ba47b0 100644
--- a/R/utils_io.R
+++ b/R/utils_io.R
@@ -1,5 +1,5 @@
 # Utilidades de entrada/salida, configuración, rutas y DuckDB/Parquet (sin arrow)
-# Referencias: docs/DECISIONES_VARIABLES_ENA.md (v1.1) y docs/CONTEXTO_PROYECTO_ENA.md (§7.1)
+# Referencias: docs/DECISIONES_VARIABLES_ENA.md (v1.2) y docs/CONTEXTO_PROYECTO_ENA.md (§7.1)
 
 # --- Helpers internos --------------------------------------------------------
 
@@ -280,3 +280,21 @@ generar_diccionario_variables <- function(vars_cfg = NULL, ruta_out = NULL, raiz
   }
   dic
 }
+# Helpers Parquet vía DuckDB (sin arrow; DEC §1, CONTEXTO §7.1)
+crear_vista_parquet <- function(con, nombre, ruta) {
+  checkmate::assert_true(DBI::dbIsValid(con))
+  checkmate::assert_string(nombre, min.chars = 1L)
+  checkmate::assert_file_exists(ruta, access = "r")
+  f <- "CREATE TEMP VIEW %s AS SELECT * FROM read_parquet('%s')"
+  DBI::dbExecute(con, sprintf(f, DBI::dbQuoteIdentifier(con, nombre), interno_escapar_sql(ruta)))
+}
+copiar_a_parquet <- function(con, consulta, ruta, compresion = "ZSTD") {
+  checkmate::assert_true(DBI::dbIsValid(con))
+  checkmate::assert_string(consulta, min.chars = 1L)
+  checkmate::assert_string(ruta, min.chars = 1L)
+  checkmate::assert_choice(compresion, c("ZSTD", "SNAPPY", "GZIP", "UNCOMPRESSED"))
+  asegurar_directorio(dirname(ruta))
+  DBI::dbExecute(con, sprintf("COPY (%s) TO '%s' (FORMAT PARQUET, COMPRESSION '%s')",
+                              consulta, interno_escapar_sql(ruta), compresion))
+  invisible(as.character(fs::path_norm(ruta)))
+}
diff --git a/R/utils_validacion.R b/R/utils_validacion.R
index fbb6ce2..c89683c 100644
--- a/R/utils_validacion.R
+++ b/R/utils_validacion.R
@@ -1,5 +1,5 @@
 # Utilidades reutilizables de validación de datos con checkmate y pointblank
-# Referencias: docs/DECISIONES_VARIABLES_ENA.md (v1.1) y docs/CONTEXTO_PROYECTO_ENA.md (§7.1)
+# Referencias: docs/DECISIONES_VARIABLES_ENA.md (v1.2) y docs/CONTEXTO_PROYECTO_ENA.md (§7.1)
 
 # --- Helpers internos compartidos (cero duplicación) -------------------------
 
diff --git a/_targets.R b/_targets.R
index 5726fdc..614afd0 100644
--- a/_targets.R
+++ b/_targets.R
@@ -1,6 +1,6 @@
 # Pipeline reproducible ENA Perú 2015-2025 (targets)
 # Conecta ingesta (ena_v2.duckdb) con armonización (ena_armonizado.duckdb) y diccionario (CORR-15)
-# Referencias: docs/DECISIONES_VARIABLES_ENA.md (v1.1.2), docs/CONTEXTO_PROYECTO_ENA.md (§7.1)
+# Referencias: docs/DECISIONES_VARIABLES_ENA.md (v1.2), docs/CONTEXTO_PROYECTO_ENA.md (§7.1)
 
 library(targets)
 
diff --git a/docs/trazabilidad.csv b/docs/trazabilidad.csv
index 1859b73..d2c1822 100644
--- a/docs/trazabilidad.csv
+++ b/docs/trazabilidad.csv
@@ -10,7 +10,7 @@
 "CORR-09","Ingestar MODULO_ORIGEN (2025) y aplicar filtro explicito F4 de CAP200AB (P208 y P212 no nulos en 2015-2024)","R/10_ingesta.R::ejecutar_ingesta;R/11_armonizar.R::ejecutar_armonizacion_ua;R/12_poblacion.R::construir_dataset_modelo","sql/01_llave_ua.sql","tests/testthat/test-12_poblacion.R","db_ingesta;db_armonizado;dataset_modelo","implementada"
 "CORR-10","Normalizar UA sin ceros a la izquierda en todas las llaves","R/10_ingesta.R::ejecutar_ingesta;R/11_armonizar.R::ejecutar_armonizacion_ua","sql/01_llave_ua.sql","tests/testthat/test-11_armonizar.R","db_ingesta;db_armonizado","implementada"
 "CORR-11","Edad del titular P1104_A en rango 15-100 (recupera 98-100) y P1102 = 1","R/11_armonizar.R::ejecutar_armonizacion_ua","sql/05_titular_ua.sql","tests/testthat/test-11_armonizar_43c.R","db_armonizado","implementada"
-"CORR-12","NA si P217_SUP_ha > 10 × P104_SUP_ha, todos los años (8 filas 2018 en R/11 y 3 filas 2022 en R/13)","R/11_armonizar.R::ejecutar_armonizacion_ua;R/13_calidad_produccion.R::aplicar_reglas_calidad","sql/04_superficie_cultivo.sql","tests/testthat/test-11_armonizar.R","db_armonizado;dataset_modelo_final","implementada"
+"CORR-12","NA si P217_SUP_ha > 10 x P104_SUP_ha en todos los años (R-A en R/13; DEC v1.2.1)","R/13_calidad_produccion.R::aplicar_reglas_calidad","","tests/testthat/test-13_calidad.R","dataset_modelo_final","implementada"
 "CORR-13","Construir ORIENTACION_MERCADO incluyendo P220_1_CANT_2 > 0","R/11_armonizar.R::ejecutar_armonizacion_ua","sql/07_cultivo_variables.sql","tests/testthat/test-11_armonizar_43c.R","db_armonizado","implementada"
 "CORR-14","Eliminar filtro de universo basado en P219_EQUIV_KG (reemplazado por F4 y F5)","R/11_armonizar.R::ejecutar_armonizacion_ua;R/12_poblacion.R::construir_dataset_modelo","sql/01_llave_ua.sql","tests/testthat/test-12_poblacion.R","db_armonizado;dataset_modelo","implementada"
 "CORR-15","Corregir diccionario oficial de variables (P208, P204_TIPO, P219_EQUIV_KG, P111_1)","R/utils_io.R::generar_diccionario_variables","","tests/testthat/test-12_trazabilidad_y_contratos.R","diccionario_variables","implementada"
diff --git a/sql/04_superficie_cultivo.sql b/sql/04_superficie_cultivo.sql
index 5a355a2..c1d45ba 100644
--- a/sql/04_superficie_cultivo.sql
+++ b/sql/04_superficie_cultivo.sql
@@ -1,5 +1,5 @@
 -- Paso 4.3-B: Superficie cosechada por cultivo (P217_SUP_ha)
--- Referencias: DEC §4.2-#25, DEC §2.1 (R4), CORR-04, CORR-12
+-- Referencias: DEC §4.2-#25 (v1.2.1), DEC §2.1 (R4), CORR-04
 -- Conserva todas las filas-cultivo del universo F1-F5 (incluidas filas identicas en 79 cols)
 
 CREATE OR REPLACE TEMP VIEW v_superficie_cultivo AS
@@ -9,7 +9,6 @@ WITH calc AS (
     c.ANIO, c.CCDD, c.CCPP, c.CCDI, c.UPM, c.ID_UA, c.UA,
     c.P204_COD,
     c.P204_TIPO,
-    s.P104_SUP_ha,
     -- CORR-04: reconstruccion 2015 con EQUIV de P104 (sin P1202) y 2018 con EQUIV de P1202
     CASE
       WHEN c.ANIO = 2015 THEN
@@ -28,13 +27,10 @@ SELECT
   ANIO, CCDD, CCPP, CCDI, UPM, ID_UA, UA,
   P204_COD,
   P204_TIPO,
-  -- DEC §4.2-#25 y CORR-12: < 0.0001 -> NA; en 2018, NA si P217 > 10 x P104 (solo 2018)
+  -- DEC §4.2-#25 (v1.2.1): < 0.0001 -> NA (regla 10 x P104 vive solo en R/13, R-A)
   CASE
     WHEN p217_raw IS NULL OR p217_raw < 0.0001 THEN NULL
-    WHEN ANIO = 2018 AND P104_SUP_ha IS NOT NULL AND p217_raw > 10.0 * P104_SUP_ha THEN NULL
     ELSE p217_raw
   END AS P217_SUP_ha,
-  (p217_raw IS NOT NULL AND p217_raw < 0.0001) AS flag_p217_lt_00001,
-  (ANIO = 2018 AND p217_raw IS NOT NULL AND P104_SUP_ha IS NOT NULL
-    AND p217_raw > 10.0 * P104_SUP_ha) AS flag_p217_corr12
+  (p217_raw IS NOT NULL AND p217_raw < 0.0001) AS flag_p217_lt_00001
 FROM calc;
diff --git a/tests/testthat/test-11_armonizar.R b/tests/testthat/test-11_armonizar.R
index 9ef07aa..98aae25 100644
--- a/tests/testthat/test-11_armonizar.R
+++ b/tests/testthat/test-11_armonizar.R
@@ -1,5 +1,5 @@
 # Pruebas unitarias de R/11_armonizar.R y sql/01-04 (datos sintéticos en tempdir)
-# Cubre explícitamente: CORR-04, CORR-05, CORR-07, CORR-08, CORR-10, CORR-12 y R8/R4/R7
+# Cubre explícitamente: CORR-04, CORR-05, CORR-07, CORR-08, CORR-10 y R8/R4/R7
 source(here::here("R", "utils_io.R"))
 source(here::here("R", "utils_validacion.R"))
 source(here::here("R", "utils_armonizacion.R"))
@@ -148,7 +148,7 @@ testthat::test_that("CORR-10 y R8: normaliza UA sin ceros y filtra RESFIN=1/CODI
   testthat::expect_true(is.na(out$ua$P101))
 })
 
-testthat::test_that("CORR-12, R4 y R7: 10xP104 solo en 2018, conserva duplicados y P101>89->NA", {
+testthat::test_that("R4 y R7: sql/04 no anula 10xP104 en 2018, conserva dup., <0.0001 y P101", {
   tmp_dir <- withr::local_tempdir()
   f18_big <- fila_base_ena(
     ANIO = 2018L, P101 = NA_character_, P103 = NA_character_, P1201 = "1",
@@ -174,8 +174,9 @@ testthat::test_that("CORR-12, R4 y R7: 10xP104 solo en 2018, conserva duplicados
   c22 <- out$cult[out$cult$ANIO == 2022L, ]
 
   testthat::expect_equal(nrow(out$cult), 4L)
-  testthat::expect_true(all(is.na(c18$P217_SUP_ha)))
-  testthat::expect_equal(sum(c18$flag_p217_corr12), 1L)
+  testthat::expect_false("flag_p217_corr12" %in% names(c18))
+  testthat::expect_equal(sum(!is.na(c18$P217_SUP_ha)), 1L)
+  testthat::expect_equal(c18$P217_SUP_ha[!is.na(c18$P217_SUP_ha)], 1000, tolerance = 1e-9)
   testthat::expect_equal(sum(c18$flag_p217_lt_00001), 1L)
   testthat::expect_equal(nrow(c22), 2L)
   testthat::expect_equal(c22$P217_SUP_ha, c(1.0, 1.0), tolerance = 1e-9)
diff --git a/tests/testthat/test-13_calidad.R b/tests/testthat/test-13_calidad.R
index 066dada..c0d8652 100644
--- a/tests/testthat/test-13_calidad.R
+++ b/tests/testthat/test-13_calidad.R
@@ -122,3 +122,57 @@ testthat::test_that("F2.5(c,d,e,h): cultivo n<50 (solo tope), anti-fuga 2024 y o
   testthat::expect_true(is.na(df_out$P217_SUP_ha[df_out$ID_FILA_CULTIVO == 300L]))
   testthat::expect_equal(df_out$PRODUCCION_KG[df_out$ID_FILA_CULTIVO == 300L], 500000)
 })
+
+testthat::test_that("Anti-fuga (DEC v1.2.1 §4.2-#26): leer_calidad rechaza 2024 y acepta 2023", {
+  tmp_dir <- withr::local_tempdir()
+  escribir_cal <- function(anio_max, nombre) {
+    ruta <- file.path(tmp_dir, nombre)
+    txt <- c(
+      "reglas:",
+      "  k_p217_p104: 10",
+      "  k_mediana: 20",
+      "  tope_rend_kg_ha: 1000000",
+      "  n_min_cultivo: 50",
+      sprintf("  anio_max_referencia: %d", as.integer(anio_max)),
+      "rutas:",
+      '  parquet_entrada: "data/processed/ena_dataset_modelo.parquet"',
+      '  parquet_salida: "data/processed/ena_dataset_modelo_final.parquet"',
+      '  medianas_csv: "results/13_calidad/tablas/medianas_rendimiento_cultivo.csv"',
+      '  conteos_csv: "results/13_calidad/tablas/conteos_reglas_por_anio.csv"'
+    )
+    writeLines(txt, ruta)
+    ruta
+  }
+  ruta_2024 <- escribir_cal(2024L, "cal_2024.yml")
+  ruta_2023 <- escribir_cal(2023L, "cal_2023.yml")
+
+  testthat::expect_error(leer_calidad(ruta = ruta_2024))
+  cal_ok <- leer_calidad(ruta = ruta_2023)
+  testthat::expect_equal(cal_ok$reglas$anio_max_referencia, 2023L)
+})
+
+testthat::test_that("CORR-12 (DEC v1.2.1): R-A anula P217 > 10 x P104 en todos los anios (2018)", {
+  tmp_dir <- withr::local_tempdir()
+  cal <- leer_calidad()
+  cfg <- list(duckdb = list(memory_limit = "512MB", threads = 1L))
+
+  f18_gt <- mk_filas_13(1L, anio = 2018L, p104 = 0.1, p217 = 2.0, prod = 500, id_ini = 1L)
+  f18_ok <- mk_filas_13(1L, anio = 2018L, p104 = 1.0, p217 = 10.0, prod = 500, id_ini = 2L)
+  f22_gt <- mk_filas_13(1L, anio = 2022L, p104 = 0.5, p217 = 6.0, prod = 500, id_ini = 3L)
+  f24_gt <- mk_filas_13(1L, anio = 2024L, p104 = 0.2, p217 = 3.0, prod = 500, id_ini = 4L)
+  df_in <- rbind(f18_gt, f18_ok, f22_gt, f24_gt)
+  pq_in <- mk_parquet_sintetico_13(df_in, tmp_dir, "in_corr12.parquet")
+
+  med_vacia <- tibble::tibble(P204_COD = character(0), mediana = numeric(0))
+  pq_out <- file.path(tmp_dir, "out_corr12.parquet")
+  res <- aplicar_reglas_calidad(pq_in, med_vacia, cal, ruta_salida = pq_out, cfg = cfg)
+  df_out <- leer_parquet_duckdb(pq_out, cfg = cfg)
+
+  testthat::expect_true(is.na(df_out$P217_SUP_ha[df_out$ID_FILA_CULTIVO == 1L]))
+  testthat::expect_equal(df_out$P217_SUP_ha[df_out$ID_FILA_CULTIVO == 2L], 10.0)
+  testthat::expect_true(is.na(df_out$P217_SUP_ha[df_out$ID_FILA_CULTIVO == 3L]))
+  testthat::expect_true(is.na(df_out$P217_SUP_ha[df_out$ID_FILA_CULTIVO == 4L]))
+  testthat::expect_equal(res$conteos$n_ra_p217[res$conteos$ANIO == 2018L], 1L)
+  testthat::expect_equal(res$conteos$n_ra_p217[res$conteos$ANIO == 2022L], 1L)
+  testthat::expect_equal(res$conteos$n_ra_p217[res$conteos$ANIO == 2024L], 1L)
+})
diff --git a/tests/testthat/test-utils_io.R b/tests/testthat/test-utils_io.R
index 9308b5b..8e286b5 100644
--- a/tests/testthat/test-utils_io.R
+++ b/tests/testthat/test-utils_io.R
@@ -135,3 +135,34 @@ testthat::test_that("escribir_parquet_duckdb y leer_parquet_duckdb operan sin ar
   testthat::expect_equal(nrow(datos_sub), 2L)
   testthat::expect_false("arrow" %in% loadedNamespaces())
 })
+
+testthat::test_that("copiar_a_parquet y crear_vista_parquet (ida/vuelta y comilla simple)", {
+  tmp_dir <- withr::local_tempdir()
+  cfg_tmp <- list(duckdb = list(memory_limit = "512MB", threads = 1L))
+  con <- interno_duckdb_memoria(cfg_tmp)
+  on.exit(cerrar_duckdb(con), add = TRUE)
+
+  df_src <- tibble::tibble(id = 1:3, cod = c("A", "B", "C"), val = c(1.5, NA_real_, 3.25))
+  duckdb::duckdb_register(con, "t_src", as.data.frame(df_src), overwrite = TRUE)
+  on.exit(duckdb::duckdb_unregister(con, "t_src"), add = TRUE)
+
+  # Ida y vuelta estándar
+  pq_std <- file.path(tmp_dir, "sub", "datos.parquet")
+  out_std <- copiar_a_parquet(con, "SELECT * FROM t_src ORDER BY id", pq_std)
+  testthat::expect_true(file.exists(out_std))
+  crear_vista_parquet(con, "v_std", out_std)
+  leido_std <- tibble::as_tibble(DBI::dbGetQuery(con, "SELECT * FROM v_std ORDER BY id"))
+  testthat::expect_equal(leido_std, df_src)
+
+  # Ruta con comilla simple (escape SQL)
+  pq_quote <- file.path(tmp_dir, "dir'comilla", "archivo'ena.parquet")
+  out_quote <- copiar_a_parquet(con, "SELECT * FROM t_src ORDER BY id", pq_quote)
+  testthat::expect_true(file.exists(out_quote))
+  crear_vista_parquet(con, "v_quote", out_quote)
+  leido_quote <- tibble::as_tibble(DBI::dbGetQuery(con, "SELECT * FROM v_quote ORDER BY id"))
+  testthat::expect_equal(leido_quote, df_src)
+
+  # Validaciones checkmate
+  testthat::expect_error(crear_vista_parquet(con, "v_bad", file.path(tmp_dir, "no_existe.parquet")))
+  testthat::expect_error(copiar_a_parquet(con, "SELECT 1", pq_std, compresion = "INVALIDA"))
+})
```

---

## 5. Referencias a `flag_p217_corr12` / `corr12` encontradas y ajustadas (HECHO)

Búsqueda previa a editar sobre `R/*.R`, `sql/*.sql`, `tests/testthat/*.R`, `_targets.R`, `config/*.yml` y `docs/*`:

| Archivo:línea (antes de editar) | Contenido previo | Acción aplicada (P1 / P3) |
|---|---|---|
| `sql/04_superficie_cultivo.sql:2` | `-- Referencias: DEC §4.2-#25, DEC §2.1 (R4), CORR-04, CORR-12` | Retirado `CORR-12` (`DEC §4.2-#25 (v1.2.1), DEC §2.1 (R4), CORR-04`). |
| `sql/04_superficie_cultivo.sql:31,34` | Regla `WHEN ANIO = 2018 ... p217_raw > 10.0 * P104_SUP_ha THEN NULL` | Eliminada (y retirada columna auxiliar `s.P104_SUP_ha` de CTE `calc` en `L12`). |
| `sql/04_superficie_cultivo.sql:38-39` | `(...) AS flag_p217_corr12` | Columna `flag_p217_corr12` eliminada; conservada `flag_p217_lt_00001`. |
| `R/utils_armonizacion.R:127,130,138` | `corr12 <- ...`, `SUM(... flag_p217_corr12 ...) AS filas_p217_corr12`, `corr12_por_anio = corr12` | Eliminada columna `filas_p217_corr12`; renombrado a `p217_anio` / `p217_por_anio`. |
| `R/11_armonizar.R:64` | `contraste_corr12_p217.csv = contrastes$corr12_por_anio,` | Ajustado a `contraste_p217_por_anio.csv = contrastes$p217_por_anio,`. |
| `tests/testthat/test-11_armonizar.R:2,151,178` | Encabezado `CORR-12`, título `"CORR-12, R4 y R7: ..."`, `sum(c18$flag_p217_corr12)` | Movida `CORR-12` a `test-13_calidad.R`; test renombrado a `"R4 y R7: ..."` verificando ausencia de `flag_p217_corr12` y preservación de `1000` en 2018. |
| `docs/trazabilidad.csv:13` | Fila `CORR-12` apuntando a `R/11` + `sql/04` + `test-11` + `db_armonizado` | Actualizada a `R/13_calidad_produccion.R::aplicar_reglas_calidad`, `sql=""`, `tests/testthat/test-13_calidad.R`, `dataset_modelo_final`. |

---

## 6. Verificación con datos reales (Fase 3 — salidas literales, HECHO)

### 6.1 `tar_outdated()` previo a `tar_make()` (3.1)

```text
=== F3.1 targets::tar_outdated() ===
[1] "tabla_cascada_poblacion"   "tabla_na_poblacion"       
[3] "dataset_modelo"            "arch_sql_armonizar"       
[5] "medianas_rendimiento"      "db_armonizado"            
[7] "tabla_calidad_conteos"     "validacion_dataset_modelo"
[9] "dataset_modelo_final"
```

Confirmado: `db_ingesta`, `arch_config` y `arch_cols_ingesta` **NO** figuraron en `tar_outdated()`.

### 6.2 Ejecución de `targets::tar_make()` (3.2)

```text
=== F3.2 targets::tar_make() ===
+ arch_sql_armonizar dispatched
✔ arch_sql_armonizar completed [330ms, 21.85 kB]
+ db_armonizado dispatched
✔ db_armonizado completed [51.7s, 125.58 MB]
+ dataset_modelo dispatched
INFO [2026-12-07 00:51:21] Etapa 12: leyendo ena_armonizado.duckdb en read_only = TRUE
INFO [2026-12-07 00:51:44] Etapa 12 OK: entrada=1228995, salida=1218953, cols=39
✔ dataset_modelo completed [23.4s, 14.48 MB]
+ tabla_na_poblacion dispatched
✔ tabla_na_poblacion completed [140ms, 1.32 kB]
+ tabla_cascada_poblacion dispatched
✔ tabla_cascada_poblacion completed [220ms, 835 B]
+ medianas_rendimiento dispatched
INFO [2026-12-07 00:51:45] Etapa 13 medianas: 294 cultivos (n>=50, ANIO<=2023)
✔ medianas_rendimiento completed [110ms, 10.63 kB]
+ validacion_dataset_modelo dispatched
✔ validacion_dataset_modelo completed [22.2s, 694.03 kB]
+ dataset_modelo_final dispatched
INFO [2026-12-07 00:52:07] Etapa 13 OK: filas=1218953, ra=11, rb=6
✔ dataset_modelo_final completed [700ms, 14.48 MB]
+ tabla_calidad_conteos dispatched
✔ tabla_calidad_conteos completed [70ms, 309 B]
✔ ended pipeline [1m 44.9s, 9 completed, 8 skipped]

Tiempo total tar_make(): 107.78 s
```

### 6.3 Comparaciones 3a–3d (`diagnosticos/82_verificar_45d.R`, DuckDB `read_only`, 3GB)

```text
=== F3.3a ena_dataset_modelo_final.parquet (MD5 antes vs despues) ===
Respaldo: bytes=14480676 | md5=2e9f0aeb9175f074520dbb5996ae3b60
Nuevo   : bytes=14480676 | md5=2e9f0aeb9175f074520dbb5996ae3b60
MD5 identico: TRUE

=== F3.3b ena_dataset_modelo.parquet (comparacion completa contra respaldo) ===
Respaldo: bytes=14479272 | md5=71eb26800993f2a7447ff3021206a768
Nuevo   : bytes=14479277 | md5=25002289818221dfc7a303044b776015
Filas respaldo=1218953 | Filas nuevo=1218953 | Columnas identicas=39
IDs no emparejados: 0 | Diffs en otras 37 columnas: 0 | Diffs en P217_SUP_ha: 8
 ID_FILA_CULTIVO ANIO P104_SUP_ha p217_antes p217_despues ratio_p217_p104
          391698 2018      0.3600         NA      240.000          666.67
          391699 2018      0.3600         NA       48.000          133.33
          391700 2018      0.3600         NA      720.000         2000.00
          393752 2018      0.1000         NA     1000.000        10000.00
          398081 2018      1.7200         NA     2200.000         1279.07
          420570 2018      0.0080         NA        1.000          125.00
          420571 2018      0.0080         NA        0.200           25.00
          438073 2018      0.0085         NA        0.118           13.88
[OK] 3b verificado: exactamente 8 filas de 2018 con P217 > 10 x P104, 0 otras diferencias.

=== F3.3c medianas_rendimiento_cultivo.csv (MD5 antes vs despues) ===
Respaldo: bytes=10629 | md5=18dea447388c5df448e33dcf22cbaec3
Nuevo   : bytes=10629 | md5=18dea447388c5df448e33dcf22cbaec3
MD5 identico: TRUE

=== F3.3d conteos_reglas_por_anio.csv (antes vs despues) ===
MD5 respaldo: 8ce9cf9a837d02b5218a69df353588ab | MD5 nuevo: ce0389f0fb855ae2b37a48eeab3483a4
-- ANTES --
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
-- DESPUES --
 ANIO n_filas n_ra_p217 n_rb_total n_rb_tope n_rb_20x n_rb_ambos
 2015  100061         0          2         0        2          0
 2016  116527         0          3         1        3          1
 2017  120029         0          1         0        1          0
 2018  117294         8          0         0        0          0
 2019  115757         0          0         0        0          0
 2021  121660         0          0         0        0          0
 2022  105066         3          0         0        0          0
 2023  111788         0          0         0        0          0
 2024  158988         0          0         0        0          0
 2025  151783         0          0         0        0          0
-- DIFERENCIAS (DESPUES - ANTES) --
     n_filas n_ra_p217 n_rb_total n_rb_tope n_rb_20x n_rb_ambos
2015       0         0          0         0        0          0
2016       0         0          0         0        0          0
2017       0         0          0         0        0          0
2018       0         8          0         0        0          0
2019       0         0          0         0        0          0
2021       0         0          0         0        0          0
2022       0         0          0         0        0          0
2023       0         0          0         0        0          0
2024       0         0          0         0        0          0
2025       0         0          0         0        0          0
[OK] 3d verificado: unicamente n_ra_p217 de 2018 paso de 0 a 8.
```

### 6.4 `tar_outdated()` post-`tar_make()`, `lintr` y `testthat` (3.4)

```text
=== F3.4a targets::tar_outdated() post tar_make ===
character(0)

=== F3.4b lintr ===
Total lints: 0

=== F3.4c testthat ===
                               file passed failed skipped error
                  test-10_ingesta.R     31      0       0     0
                test-11_armonizar.R     29      0       0     0
            test-11_armonizar_43c.R     33      0       0     0
                test-12_poblacion.R     25      0       0     0
 test-12_trazabilidad_y_contratos.R    142      0       0     0
                  test-13_calidad.R     32      0       0     0
                    test-utils_io.R     48      0       0     0
            test-utils_validacion.R     41      0       0     0

RESUMEN TESTTHAT: bloques=40, passed=381, failed=0, error=0, skipped=0, warning=0
```

Cambio exacto en aserciones (`369` → `381`, `+12` netas; bloques `test_that`: `37` → `40`, `+3` nuevos):
- `test-11_armonizar.R`: `28` → `29` (`+1` aserción al verificar ausencia de `flag_p217_corr12` y valor `1000` en 2018).
- `test-12_trazabilidad_y_contratos.R`: `146` → `142` (`-4` aserciones dinámicas porque la fila `CORR-12` pasó de 2 funciones, 1 SQL y 2 targets a 1 función, 0 SQL y 1 target).
- `test-13_calidad.R`: `23` → `32` (`+9` aserciones en 2 `test_that` nuevos: `+2` anti-fuga 2024/2023 y `+7` `CORR-12` en 2018/2022/2024).
- `test-utils_io.R`: `42` → `48` (`+6` aserciones en 1 `test_that` nuevo para `copiar_a_parquet` y `crear_vista_parquet`, incluida ruta con comilla simple y errores `checkmate`).

---

## 7. Autochequeo contra las reglas del proyecto (INTERPRETACIÓN)

> **Nota:** Esta sección es **INTERPRETACIÓN** basada en las medidas obtenidas tras los cambios de P1–P5. No constituye un veredicto de calidad; corresponde al revisor (Claude) contrastarla con el diff completo (§4).

| Regla del proyecto | Estado | Evidencia medida (`archivo:línea` o salida) |
|---|:---:|---|
| Modularidad y alcance estricto (solo P1–P5) | `cumple` | `git diff --stat 09535ce..bf33daa`: exactamente 12 archivos de P1–P5; `config/*.yml`, `R/10_ingesta.R` y cuerpos existentes de `R/utils_io.R` sin cambios. |
| Funciones `<= ~100` líneas | `cumple` | 64 funciones en `R/`, `0` > 100 líneas; máxima `aplicar_reglas_calidad` (`R/13_calidad_produccion.R:124-208`, bajó de 96 a **85** líneas); nuevas `crear_vista_parquet` (`R/utils_io.R:284-290`, 7 líneas) y `copiar_a_parquet` (`R/utils_io.R:291-300`, 10 líneas). |
| Archivos `<= ~300` líneas | `cumple` | Todos los archivos `.R`, `.sql` y tests `<= 300`: `R/utils_io.R` = **300**, `R/12_poblacion.R` = **291** (antes 298), `R/utils_validacion.R` = **291**, `R/utils_armonizacion.R` = **270**, `R/10_ingesta.R` = **225**, `R/13_calidad_produccion.R` = **208** (antes 219), `R/11_armonizar.R` = **162**, `_targets.R` = **179**, `sql/04_superficie_cultivo.sql` = **36**, tests máx. `223`. (`config/variables.yml` sigue en 356, fuera de alcance por prohibición de tocar `config/`.) |
| Cero redundancia | `cumple` | Eliminada la copia de `10 × P104` en `sql/04_superficie_cultivo.sql` (vive solo en `R/13_calidad_produccion.R:49,149`); centralizados `CREATE TEMP VIEW ... read_parquet` y `COPY (...) TO ... PARQUET` en `R/utils_io.R:284-300` y reutilizados en `R/12_poblacion.R:35,274` y `R/13_calidad_produccion.R:136,196-197`. |
| Uso de paquetes existentes (sin `arrow`, solo R) | `cumple` | Nuevos helpers usan `DBI`, `duckdb`, `checkmate`, `fs` (todos en `renv.lock`); `0` dependencias nuevas; `0` Python. |
| Validaciones defensivas (`checkmate`) | `cumple` | `crear_vista_parquet` (`R/utils_io.R:285-287`) valida `dbIsValid(con)`, `nombre`, `assert_file_exists(ruta, "r")`; `copiar_a_parquet` (`R/utils_io.R:292-295`) valida `dbIsValid(con)`, `consulta`, `ruta`, `compresion`; `leer_calidad()` cubierto por test anti-fuga (`tests/testthat/test-13_calidad.R:126-152`). |
| Reproducibilidad y preservación de salidas | `cumple` | `tar_outdated() == character(0)` post-`tar_make()`; MD5 idéntico en `ena_dataset_modelo_final.parquet` (`2e9f0aeb9175f074520dbb5996ae3b60`) y `medianas_rendimiento_cultivo.csv` (`18dea447388c5df448e33dcf22cbaec3`); `db_ingesta` no re-ejecutado. |
| Tests automatizados | `cumple` | `40` bloques `test_that`, `381/381` aserciones aprobadas, `0` fallos, `0` errores; cubre anti-fuga 2024/2023, `CORR-12` en 2018/2022/2024, y helpers Parquet con comilla simple. |
| Análisis estático (`lintr`) | `cumple` | `0` avisos en `R/`, `tests/` y `_targets.R` (`diagnosticos/82_verificar_45d.R`). |
| Referencias `# DEC §` / `# CORR-` y trazabilidad | `duda` | Cabeceras actualizadas a `v1.2` en `R/11`, `R/12`, `R/utils_*` y `_targets.R`, `CORR-12` añadida en `R/13_calidad_produccion.R:2`, `DEC §1` en `R/utils_io.R:283` y `docs/trazabilidad.csv:13` alineado con `DEC v1.2.1`. Queda en `duda` que el encabezado de `R/11_armonizar.R:4` conserva el rango general `CORR-02..14` y `config/*.yml` mantiene `1.1.2` por prohibición explícita de modificar `config/*.yml`. |

---

## 8. Commits (verificados con `git log`)

- **Commit 1 (Fase 1 — DECISIONES v1.2.1):** `09535ce` — `docs: DECISIONES v1.2.1 (regla 10xP104 solo en R/13; auditoria de calidad 2024-2025)` (solo `docs/DECISIONES_VARIABLES_ENA.md`).
- **Commit 2 (Fase 4 — Código, tests y trazabilidad P1–P5):** `bf33daa` — `refactor(4.5d): regla 10xP104 solo en R/13, test anti-fuga, helpers parquet y trazabilidad CORR-12` (12 archivos de P1–P5).
- **Commit 3 (Fase 4 — Informe y script de verificación):** `docs(4.5d): informe y verificaciones` (`diagnosticos/INFORME_4_5D_CIERRE.md` y `diagnosticos/82_verificar_45d.R`; hash verificado en la salida literal de `git log --oneline -3` al entregar).

---

## 9. Lo NO verificado

1. **Re-ejecución de `db_ingesta`:** Omitida intencionalmente porque `config/*.yml` y `R/10_ingesta.R` no se modificaron y `tar_outdated()` confirmó que `db_ingesta` seguía vigente.
2. **Cobertura de líneas (`covr`):** `covr` no está instalado en el entorno (no se instalaron paquetes).
3. **Archivo `results/11_armonizar/contraste_corr12_p217.csv` previo en disco:** El renombramiento en `R/11_armonizar.R:64` genera `contraste_p217_por_anio.csv` (carpeta `results/` fuera de Git); si existía un `contraste_corr12_p217.csv` anterior en `results/11_armonizar/`, no fue borrado automáticamente.
4. **Cuerpo de `leer_parquet_duckdb()` en `R/utils_io.R`:** No se modificó en cumplimiento de la prohibición de editar cuerpos de funciones existentes de `R/utils_io.R` y de preservar su comportamiento sin crear vistas temporales innecesarias.
5. **Revisión cualitativa de fondo:** Corresponde al revisor (Claude) sobre el `git diff` literal (§4).
