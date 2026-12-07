# INFORME 4.5b — Auditoría y actualización de `docs/trazabilidad.csv` frente a `DECISIONES` v1.2

**Fecha:** 2026-12-06  
**Norma rectora:** `docs/DECISIONES_VARIABLES_ENA.md` **v1.2** (§4.2, §6, §8).

---

## 1. Resumen

- **HECHO:** Se auditaron las 15 filas (`CORR-01`–`CORR-15`) de `docs/trazabilidad.csv` contra `DECISIONES` v1.2 y el código/SQL/tests/targets reales (script `diagnosticos/75_auditar_45b_trazabilidad.R`). Se hallaron y corrigieron **desfases CLAROS** en 6 filas (`CORR-04`, `05`, `07`, `08`, `09`, `12`), manteniendo intacto el esquema UTF-8 sin BOM, LF, comas, comillas, 7 columnas y 15 filas.
- **HECHO:** El test `tests/testthat/test-12_trazabilidad_y_contratos.R:41-46` ya comprueba la existencia de archivos/funciones/SQL/targets y exige una cadena literal `CORR-NN` en un único archivo `test`; como `test-13_calidad.R` no contiene el texto literal `"CORR-12"` y `tests/` no podía modificarse, la columna `test` de `CORR-12` quedó clasificada como **AMBIGUO/BLOQUEADO** (sin tocar) para preservar `0` fallos (`369/369` aserciones aprobadas, `lintr: 0` avisos).
- **INTERPRETACIÓN:** Los elementos nuevos de v1.2 fuera de las 15 filas de §8 (cierre de P2 en `PRODUCCION_KG` y `UPM_GRUPO`) y la asociación dual de tests en `CORR-12` requieren una decisión explícita antes de cambiar `tests/` o el esquema de `trazabilidad.csv`.

---

## 2. Controles iniciales (Fase 0, salida literal)

```text
=== F0.1a: git status --short ===
?? diagnosticos/INFORME_4_5_CIERRE.md
=== F0.1b: git log --oneline -8 ===
9df0458 docs(4.5): informe, verificaciones y salidas
b6aa409 feat(4.5): reglas de calidad P217 y PRODUCCION_KG (R-A, R-B) en R/13
b649f19 docs: DECISIONES v1.2 (cierre P2, regla P217 en todos los anios, UPM_GRUPO, limitaciones)
741adb2 docs(4.5-diag): informes 4.4-cierre y 4.5-diag, scripts y salidas
e658afa chore(lint): desactivar object_usage_linter (falsos positivos con targets)
fdb3fb5 docs(4.4): informe, scripts de verificacion y salidas
73b64ef feat(4.4): R/12_poblacion con filtros F1-F6 y dataset del modelo
14d21d0 chore: ordenar informes, ignorar results/ y corregir referencias a CONTEXTO
=== F0.2: git ls-files docs/trazabilidad.csv ===
docs/trazabilidad.csv
=== F0.3a: lintr ===
Total avisos lintr: 0
=== F0.3b: testthat ===
F0.3b TESTTHAT: passed=358, failed=0, error=0
=== F0.4: respaldo CSV y MD5 ===
MD5 original: 81c54a656abb9316a6c9e02599ccf16a
MD5 respaldo: 81c54a656abb9316a6c9e02599ccf16a (diagnosticos/cache/trazabilidad_pre45b.csv)
Identico: TRUE
```

---

## 3. Contenido de `docs/trazabilidad.csv` antes (literal) y estructura

**HECHO (estructura):** `3,884` bytes, **UTF-8 válido sin BOM**, fin de línea **LF** (`CR = 0`, `LF = 16`), delimitador `,`, comillas `"`, `16` líneas totales (`1` encabezado + `15` filas de datos), `7` columnas: `correccion, descripcion, funcion, sql, test, target, estado`.

```csv
"correccion","descripcion","funcion","sql","test","target","estado"
"CORR-01","Filtrar CODIGO = 1 (persona natural) y excluir CODIGO de predictoras","R/11_armonizar.R::ejecutar_armonizacion_ua;R/12_poblacion.R::construir_dataset_modelo","sql/01_llave_ua.sql","tests/testthat/test-12_poblacion.R","db_armonizado;dataset_modelo","implementada"
"CORR-02","Reincorporar P212 (1-7) y P213 (0 si secano, 1-8 riego) en Ex-Ante","R/11_armonizar.R::ejecutar_armonizacion_ua","sql/07_cultivo_variables.sql","tests/testthat/test-11_armonizar_43c.R","db_armonizado","implementada"
"CORR-03","Tomar PESO directamente de la fila CAP200AB (nunca MIN entre modulos)","R/11_armonizar.R::ejecutar_armonizacion_ua","sql/01_llave_ua.sql;sql/07_cultivo_variables.sql","tests/testthat/test-11_armonizar_43c.R","db_armonizado","implementada"
"CORR-04","Usar P1202 solo en 2018 sin mezclar con P104 en 2015 (P104 y P217)","R/10_ingesta.R::ejecutar_ingesta;R/11_armonizar.R::ejecutar_armonizacion_ua","sql/02_superficies_ua.sql;sql/04_superficie_cultivo.sql","tests/testthat/test-11_armonizar.R","db_armonizado","implementada"
"CORR-05","Excluir P1215A_1 de la tenencia propia P111_1 (MAX por UA)","R/10_ingesta.R::ejecutar_ingesta;R/11_armonizar.R::ejecutar_armonizacion_ua","sql/02_superficies_ua.sql","tests/testthat/test-11_armonizar.R","db_armonizado","implementada"
"CORR-06","Eliminar topes de P219 en PRODUCCION_KG (EQUIV>1000, CANT_1, CANT_2)","R/11_armonizar.R::ejecutar_armonizacion_ua","sql/07_cultivo_variables.sql","tests/testthat/test-11_armonizar_43c.R","db_armonizado","implementada"
"CORR-07","Construir C09 (P1206xP1202 en 2015-2022; P117 con P115_COD<9000 sin USOSTIERRA en 2023-2025) y aplicar F6 (<=50 ha)","R/11_armonizar.R::ejecutar_armonizacion_ua;R/12_poblacion.R::construir_dataset_modelo","sql/02_superficies_ua.sql","tests/testthat/test-11_armonizar.R","db_armonizado;dataset_modelo","implementada"
"CORR-08","Sumar parcelas adicionales 12m en 2023-2025 (P104+P146 y P102+P145; nunca P103)","R/11_armonizar.R::ejecutar_armonizacion_ua","sql/02_superficies_ua.sql","tests/testthat/test-11_armonizar.R","db_armonizado","implementada"
"CORR-09","Ingestar MODULO_ORIGEN y aplicar filtro explicito F4 de CAP200AB","R/10_ingesta.R::ejecutar_ingesta;R/11_armonizar.R::ejecutar_armonizacion_ua;R/12_poblacion.R::construir_dataset_modelo","sql/01_llave_ua.sql","tests/testthat/test-12_poblacion.R","db_ingesta;db_armonizado;dataset_modelo","implementada"
"CORR-10","Normalizar UA sin ceros a la izquierda en todas las llaves","R/10_ingesta.R::ejecutar_ingesta;R/11_armonizar.R::ejecutar_armonizacion_ua","sql/01_llave_ua.sql","tests/testthat/test-11_armonizar.R","db_ingesta;db_armonizado","implementada"
"CORR-11","Edad del titular P1104_A en rango 15-100 (recupera 98-100) y P1102 = 1","R/11_armonizar.R::ejecutar_armonizacion_ua","sql/05_titular_ua.sql","tests/testthat/test-11_armonizar_43c.R","db_armonizado","implementada"
"CORR-12","Anular P217_SUP_ha cuando P217 > 10 x P104 exclusivamente en 2018","R/11_armonizar.R::ejecutar_armonizacion_ua","sql/04_superficie_cultivo.sql","tests/testthat/test-11_armonizar.R","db_armonizado","implementada"
"CORR-13","Construir ORIENTACION_MERCADO incluyendo P220_1_CANT_2 > 0","R/11_armonizar.R::ejecutar_armonizacion_ua","sql/07_cultivo_variables.sql","tests/testthat/test-11_armonizar_43c.R","db_armonizado","implementada"
"CORR-14","Eliminar filtro de universo basado en P219_EQUIV_KG (reemplazado por F4 y F5)","R/11_armonizar.R::ejecutar_armonizacion_ua;R/12_poblacion.R::construir_dataset_modelo","sql/01_llave_ua.sql","tests/testthat/test-12_poblacion.R","db_armonizado;dataset_modelo","implementada"
"CORR-15","Corregir diccionario oficial de variables (P208, P204_TIPO, P219_EQUIV_KG, P111_1)","R/utils_io.R::generar_diccionario_variables","","tests/testthat/test-12_trazabilidad_y_contratos.R","diccionario_variables","implementada"
```

---

## 4. Qué verifica hoy el test de trazabilidad (cita literal)

**HECHO:** El único test que lee `docs/trazabilidad.csv` es `tests/testthat/test-12_trazabilidad_y_contratos.R` (líneas `6–53`):

```r
  cols_esp <- c("correccion", "descripcion", "funcion", "sql", "test", "target", "estado")
  testthat::expect_identical(names(traz), cols_esp)
  testthat::expect_identical(traz$correccion, sprintf("CORR-%02d", 1:15))
  impl <- traz[traz$estado == "implementada", , drop = FALSE]
  testthat::expect_equal(nrow(impl), 15L)
  ...
  # L27-34: para cada funcion (separada por ';'), verifica file.exists(ruta_r) y regex "<fn> <- function"
  # L36-39: para cada sql (separado por ';'), verifica file.exists(ruta_sq)
  # L41-46: para test (SIN separar por ';'), verifica file.exists(ruta_t) y expect_match(txt_t, cid, fixed = TRUE)
  # L48-51: para cada target (separado por ';'), verifica regex "tar_target(\\s*<tg>\\b" en _targets.R
```

- **INTERPRETACIÓN:** El test ya verifica la existencia de los recursos que el CSV cita, pero **no** detecta omisiones ni desfases semánticos contra `DECISIONES` (p. ej., que `CORR-12` haya dejado de mencionar `R/13_calidad_produccion.R` y `dataset_modelo_final` tras v1.2, porque los recursos antiguos de 2018 siguen existiendo). Además, `L41` no divide `test` por `;` y `L45` exige el tag literal `CORR-NN` en el archivo de test.

---

## 5. Auditoría de las 15 `CORR` (`a–e`) y elementos de v1.2

**HECHO (evidencia de `diagnosticos/75_auditar_45b_trazabilidad.R` y `docs/DECISIONES_VARIABLES_ENA.md` v1.2 §8):**

| CORR | (a) R/función (archivo:línea) | (b) SQL | (c) Test con tag `CORR-NN` | (d) Target `_targets.R` | (e) Coincidencia con `DECISIONES` v1.2 §8 |
|---|---|---|---|---|---|
| `CORR-01` | OK: `R/11:104`; `R/12:258` | `sql/01_llave_ua.sql` (L42, sin tag) | OK: `test-12_poblacion.R:L2,35,39,71` | OK: `:53`, `:84` | Coincide (§8-#1) |
| `CORR-02` | OK: `R/11:104` | OK: `sql/07:L3,27,30` | OK: `test-11_armonizar_43c.R:L2,8` | OK: `:53` | Coincide (§8-#2) |
| `CORR-03` | OK: `R/11:104` | OK: `sql/01:L3,22`; `sql/07:L3,12` | OK: `test-11_armonizar_43c.R:L2,26` | OK: `:53` | Coincide (§8-#3; cifra `15,247` está en Evidencia §8) |
| `CORR-04` | OK: `R/10:149`; `R/11:104` | OK: `sql/02:L3,9,18,41`; `sql/04:L2,13` | OK: `test-11_armonizar.R:L2,8` | **Falta `db_ingesta`** (`R/10:3,123`) | Regla coincide (§8-#4 `R/01, R/02`) |
| `CORR-05` | OK: `R/10:149`; `R/11:104` | OK: `sql/02:L3,69` | OK: `test-11_armonizar.R:L2,43` | **Falta `db_ingesta`** (`R/10:3,123`) | Regla coincide (§8-#5 `R/01`) |
| `CORR-06` | OK: `R/11:104` | OK: `sql/07:L3,45` | OK: `test-11_armonizar_43c.R:L2,60` | OK: `:53` | Coincide (§8-#6; cifra `8,151` está en Evidencia §8) |
| `CORR-07` | **Falta `R/10:149`** (`R/10:3`) | OK: `sql/02:L3,78,95` | OK: `test-11_armonizar.R:L2,62` | **Falta `db_ingesta`** | **Desfase:** decía `P1206xP1202` en vez de `P1206_SUP_1/2 x P1202_EQUIV_1/2` (§2.2 L56, §8-#7) |
| `CORR-08` | **Falta `R/10:149`** (`R/10:3`) | OK: `sql/02:L3,34,56` | OK: `test-11_armonizar.R:L2,108` | **Falta `db_ingesta`** | **Falta "Ingestar"** (§8-#8 `R/01, R/02`) |
| `CORR-09` | OK: `R/10:149`; `R/11:104`; `R/12:258` | OK: `sql/01:L3,45` | OK: `test-12_poblacion.R:L2,35,41` | OK: `:38`, `:53`, `:84` | **Incompleto:** omitía `P208/P212 no nulos en 2015-2024` (§2.1-F4 L40) |
| `CORR-10` | OK: `R/10:149`; `R/11:104` | OK: `sql/01:L3,16` | OK: `test-11_armonizar.R:L2,123` | OK: `:38`, `:53` | Coincide (§8-#10) |
| `CORR-11` | OK: `R/11:104` | OK: `sql/05:L3,13` | OK: `test-11_armonizar_43c.R:L2,83` | OK: `:53` | Coincide (§8-#11, `15-100`) |
| `CORR-12` | **Falta `R/13:124`** (`aplicar_reglas_calidad`) | OK: `sql/04:L2,31` (2018) | `test-11_armonizar.R:L2,151` (`test-13` sin tag `CORR-12`) | **Falta `dataset_modelo_final`** (`_targets.R:152`) | **Desfase grave:** decía `"exclusivamente en 2018"` vs v1.2 `"todos los años"` (§4.2-#25, §8-#12) |
| `CORR-13` | OK: `R/11:104` | OK: `sql/07:L3,14` | OK: `test-11_armonizar_43c.R:L2,122` | OK: `:53` | Coincide (§8-#13) |
| `CORR-14` | OK: `R/11:104`; `R/12:258` | OK: `sql/01:L3,45` | OK: `test-12_poblacion.R:L2,71,78,80` | OK: `:53`, `:84` | Coincide (§8-#14) |
| `CORR-15` | OK: `R/utils_io.R:244` | `(sin SQL)` | OK: `test-12_trazabilidad_y_contratos.R:L1,55,97` | OK: `:72` | Coincide (§8-#15) |

**Revisión 1.4 — Novedades de `DECISIONES` v1.2 frente a `docs/trazabilidad.csv`:**
- **Regla `P217_SUP_ha > 10 × P104_SUP_ha` en todos los años:** pertenece a **`CORR-12`** (`DEC v1.2 §8-#12` L192 cita `R/02, R/13`).
- **`dataset_modelo_final`:** entra en **`CORR-12`** (target donde se aplica R-A a todos los años) y también materializa P2.
- **Regla de validación de `PRODUCCION_KG` (`> 1,000,000 kg/ha` o `>= 20× mediana` por `P204_COD`, medianas `2015–2023` `n >= 50`, target `medianas_rendimiento` y `dataset_modelo_final`):** cierra el pendiente **P2** (`§4.2-#26`, `§10-P2`), **no tiene fila** entre `CORR-01..15` (es distinta de `CORR-06`, que eliminaba topes de `P219`).
- **`UPM_GRUPO` (`§6` L160):** creado en el paso 5 (partición); **no tiene fila** en `CORR-01..15` ni está implementado aún.

---

## 6. Tabla de desfases (`CLARO` / `AMBIGUO`)

| CORR | Columna | Valor actual | Valor correcto / opciones | Evidencia (`archivo:línea`) | Clasificación |
|---|---|---|---|---|---|
| `CORR-04` | `target` | `db_armonizado` | `db_ingesta;db_armonizado` | `R/10_ingesta.R:3,123`; `config/columnas_ingesta.yml:78-105`; `DEC §8-#4` L184 | **CLARO** |
| `CORR-05` | `target` | `db_armonizado` | `db_ingesta;db_armonizado` | `R/10_ingesta.R:3,123`; `config/columnas_ingesta.yml:148-151`; `DEC §8-#5` L185 | **CLARO** |
| `CORR-07` | `descripcion`, `funcion`, `target` | `P1206xP1202`, sin `R/10` ni `db_ingesta` | `P1206_SUP_1/2 x P1202_EQUIV_1/2`, añadir `R/10_ingesta.R::ejecutar_ingesta` y `db_ingesta` | `DEC §2.2` L53,56; `DEC §8-#7` L187; `R/10_ingesta.R:3`; `config/columnas_ingesta.yml:108,134-143` | **CLARO** |
| `CORR-08` | `descripcion`, `funcion`, `target` | Sin "Ingestar", sin `R/10` ni `db_ingesta` | Añadir "Ingestar", `R/10_ingesta.R::ejecutar_ingesta` y `db_ingesta` | `DEC §8-#8` L188; `R/10_ingesta.R:3`; `config/columnas_ingesta.yml:111-129` | **CLARO** |
| `CORR-09` | `descripcion` | Omite regla `2015-2024` | Explicitar `MODULO_ORIGEN (2025)` y `P208 y P212 no nulos en 2015-2024` | `DEC §2.1-F4` L40; `sql/01_llave_ua.sql:79-80` | **CLARO** |
| `CORR-12` | `descripcion` | `...exclusivamente en 2018` | `NA si P217_SUP_ha > 10 × P104_SUP_ha, todos los años (8 filas 2018 en R/11 y 3 filas 2022 en R/13)` | `DEC §4.2-#25` L120; `DEC §8-#12` L192; `R/13_calidad_produccion.R:151-152` | **CLARO** |
| `CORR-12` | `funcion` | `R/11_armonizar.R::ejecutar_armonizacion_ua` | Añadir `;R/13_calidad_produccion.R::aplicar_reglas_calidad` | `DEC §8-#12` L192; `R/13_calidad_produccion.R:124` | **CLARO** |
| `CORR-12` | `target` | `db_armonizado` | `db_armonizado;dataset_modelo_final` | `_targets.R:152` | **CLARO** |
| `CORR-12` | `test` | `tests/testthat/test-11_armonizar.R` | (A) Mantener actual hasta editar `tests/`; (B) tras añadir `# CORR-12` en `test-13_calidad.R` y habilitar `;` en `test-12_trazabilidad_y_contratos.R:41`, listar ambos | `test-12_trazabilidad_y_contratos.R:41-46`; `test-13_calidad.R` (0 hits `CORR-12`) | **AMBIGUO** *(bloqueado sin tocar `tests/`)* |
| `P2` (v1.2) | *(sin fila)* | Ausente | (A) Crear fila `P2`/`CORR-16` actualizando `test-12_trazabilidad_y_contratos.R:15,19`; (B) tabla separada para pendientes `P1..P4` | `DEC §4.2-#26` L125-130; `DEC §10-P2` L222 | **AMBIGUO** |
| `UPM_GRUPO` | *(sin fila)* | Ausente | Registrar en paso 5 (partición) en tabla de diseño muestral o trazabilidad ampliada | `DEC §6` L160 | **AMBIGUO** |
| `CORR-03/06` | `descripcion` | Sin cifras de evidencia (`15,247`, `8,151`) | (A) Mantener conciso como el resto; (B) agregar columna `evidencia` en cambio de esquema | `DEC §8` L183,186 | **AMBIGUO** |

---

## 7. Cambios aplicados (Fase 3, `git diff` literal)

**HECHO:** Se editaron únicamente las 6 filas con desfases **CLAROS** (`CORR-04, 05, 07, 08, 09, 12`). Ningún ítem AMBIGUO fue tocado.

```diff
 docs/trazabilidad.csv | 12 ++++++------
 1 file changed, 6 insertions(+), 6 deletions(-)

diff --git a/docs/trazabilidad.csv b/docs/trazabilidad.csv
index c78e152..1859b73 100644
--- a/docs/trazabilidad.csv
+++ b/docs/trazabilidad.csv
@@ -2,15 +2,15 @@
 "CORR-01","Filtrar CODIGO = 1 (persona natural) y excluir CODIGO de predictoras","R/11_armonizar.R::ejecutar_armonizacion_ua;R/12_poblacion.R::construir_dataset_modelo","sql/01_llave_ua.sql","tests/testthat/test-12_poblacion.R","db_armonizado;dataset_modelo","implementada"
 "CORR-02","Reincorporar P212 (1-7) y P213 (0 si secano, 1-8 riego) en Ex-Ante","R/11_armonizar.R::ejecutar_armonizacion_ua","sql/07_cultivo_variables.sql","tests/testthat/test-11_armonizar_43c.R","db_armonizado","implementada"
 "CORR-03","Tomar PESO directamente de la fila CAP200AB (nunca MIN entre modulos)","R/11_armonizar.R::ejecutar_armonizacion_ua","sql/01_llave_ua.sql;sql/07_cultivo_variables.sql","tests/testthat/test-11_armonizar_43c.R","db_armonizado","implementada"
-"CORR-04","Usar P1202 solo en 2018 sin mezclar con P104 en 2015 (P104 y P217)","R/10_ingesta.R::ejecutar_ingesta;R/11_armonizar.R::ejecutar_armonizacion_ua","sql/02_superficies_ua.sql;sql/04_superficie_cultivo.sql","tests/testthat/test-11_armonizar.R","db_armonizado","implementada"
-"CORR-05","Excluir P1215A_1 de la tenencia propia P111_1 (MAX por UA)","R/10_ingesta.R::ejecutar_ingesta;R/11_armonizar.R::ejecutar_armonizacion_ua","sql/02_superficies_ua.sql","tests/testthat/test-11_armonizar.R","db_armonizado","implementada"
+"CORR-04","Usar P1202 solo en 2018 sin mezclar con P104 en 2015 (P104 y P217)","R/10_ingesta.R::ejecutar_ingesta;R/11_armonizar.R::ejecutar_armonizacion_ua","sql/02_superficies_ua.sql;sql/04_superficie_cultivo.sql","tests/testthat/test-11_armonizar.R","db_ingesta;db_armonizado","implementada"
+"CORR-05","Excluir P1215A_1 de la tenencia propia P111_1 (MAX por UA)","R/10_ingesta.R::ejecutar_ingesta;R/11_armonizar.R::ejecutar_armonizacion_ua","sql/02_superficies_ua.sql","tests/testthat/test-11_armonizar.R","db_ingesta;db_armonizado","implementada"
 "CORR-06","Eliminar topes de P219 en PRODUCCION_KG (EQUIV>1000, CANT_1, CANT_2)","R/11_armonizar.R::ejecutar_armonizacion_ua","sql/07_cultivo_variables.sql","tests/testthat/test-11_armonizar_43c.R","db_armonizado","implementada"
-"CORR-07","Construir C09 (P1206xP1202 en 2015-2022; P117 con P115_COD<9000 sin USOSTIERRA en 2023-2025) y aplicar F6 (<=50 ha)","R/11_armonizar.R::ejecutar_armonizacion_ua;R/12_poblacion.R::construir_dataset_modelo","sql/02_superficies_ua.sql","tests/testthat/test-11_armonizar.R","db_armonizado;dataset_modelo","implementada"
-"CORR-08","Sumar parcelas adicionales 12m en 2023-2025 (P104+P146 y P102+P145; nunca P103)","R/11_armonizar.R::ejecutar_armonizacion_ua","sql/02_superficies_ua.sql","tests/testthat/test-11_armonizar.R","db_armonizado","implementada"
-"CORR-09","Ingestar MODULO_ORIGEN y aplicar filtro explicito F4 de CAP200AB","R/10_ingesta.R::ejecutar_ingesta;R/11_armonizar.R::ejecutar_armonizacion_ua;R/12_poblacion.R::construir_dataset_modelo","sql/01_llave_ua.sql","tests/testthat/test-12_poblacion.R","db_ingesta;db_armonizado;dataset_modelo","implementada"
+"CORR-07","Ingestar y construir C09 (P1206_SUP_1/2 x P1202_EQUIV_1/2 en 2015-2022; P117_SUP_ha con P115_COD<9000 sin USOSTIERRA en 2023-2025) y aplicar F6 (<=50 ha)","R/10_ingesta.R::ejecutar_ingesta;R/11_armonizar.R::ejecutar_armonizacion_ua;R/12_poblacion.R::construir_dataset_modelo","sql/02_superficies_ua.sql","tests/testthat/test-11_armonizar.R","db_ingesta;db_armonizado;dataset_modelo","implementada"
+"CORR-08","Ingestar y sumar parcelas adicionales 12m en 2023-2025 (P104+P146 y P102+P145; nunca P103)","R/10_ingesta.R::ejecutar_ingesta;R/11_armonizar.R::ejecutar_armonizacion_ua","sql/02_superficies_ua.sql","tests/testthat/test-11_armonizar.R","db_ingesta;db_armonizado","implementada"
+"CORR-09","Ingestar MODULO_ORIGEN (2025) y aplicar filtro explicito F4 de CAP200AB (P208 y P212 no nulos en 2015-2024)","R/10_ingesta.R::ejecutar_ingesta;R/11_armonizar.R::ejecutar_armonizacion_ua;R/12_poblacion.R::construir_dataset_modelo","sql/01_llave_ua.sql","tests/testthat/test-12_poblacion.R","db_ingesta;db_armonizado;dataset_modelo","implementada"
 "CORR-10","Normalizar UA sin ceros a la izquierda en todas las llaves","R/10_ingesta.R::ejecutar_ingesta;R/11_armonizar.R::ejecutar_armonizacion_ua","sql/01_llave_ua.sql","tests/testthat/test-11_armonizar.R","db_ingesta;db_armonizado","implementada"
 "CORR-11","Edad del titular P1104_A en rango 15-100 (recupera 98-100) y P1102 = 1","R/11_armonizar.R::ejecutar_armonizacion_ua","sql/05_titular_ua.sql","tests/testthat/test-11_armonizar_43c.R","db_armonizado","implementada"
-"CORR-12","Anular P217_SUP_ha cuando P217 > 10 x P104 exclusivamente en 2018","R/11_armonizar.R::ejecutar_armonizacion_ua","sql/04_superficie_cultivo.sql","tests/testthat/test-11_armonizar.R","db_armonizado","implementada"
+"CORR-12","NA si P217_SUP_ha > 10 × P104_SUP_ha, todos los años (8 filas 2018 en R/11 y 3 filas 2022 en R/13)","R/11_armonizar.R::ejecutar_armonizacion_ua;R/13_calidad_produccion.R::aplicar_reglas_calidad","sql/04_superficie_cultivo.sql","tests/testthat/test-11_armonizar.R","db_armonizado;dataset_modelo_final","implementada"
 "CORR-13","Construir ORIENTACION_MERCADO incluyendo P220_1_CANT_2 > 0","R/11_armonizar.R::ejecutar_armonizacion_ua","sql/07_cultivo_variables.sql","tests/testthat/test-11_armonizar_43c.R","db_armonizado","implementada"
 "CORR-14","Eliminar filtro de universo basado en P219_EQUIV_KG (reemplazado por F4 y F5)","R/11_armonizar.R::ejecutar_armonizacion_ua;R/12_poblacion.R::construir_dataset_modelo","sql/01_llave_ua.sql","tests/testthat/test-12_poblacion.R","db_armonizado;dataset_modelo","implementada"
 "CORR-15","Corregir diccionario oficial de variables (P208, P204_TIPO, P219_EQUIV_KG, P111_1)","R/utils_io.R::generar_diccionario_variables","","tests/testthat/test-12_trazabilidad_y_contratos.R","diccionario_variables","implementada"
```

---

## 8. Verificación posterior (Fase 4, salida real)

- **Esquema re-leído con R:** `4,192` bytes, `BOM: FALSE`, `UTF-8 valido: TRUE`, `EOL: LF (CR=0, LF=16)`, `15` filas × `7` columnas idénticas.
- **Re-verificación por celda modificada:** `a=TRUE, b=TRUE, c=TRUE, d=TRUE` en las 15 filas (`R/13_calidad_produccion.R:124`, `_targets.R:152`, `_targets.R:38`, `R/10_ingesta.R:149`).
- **`lintr`:** `Total avisos lintr: 0`.
- **`testthat`:** `F4.3b TESTTHAT: passed=369, failed=0, error=0` (`+11` aserciones respecto a la línea base `358`: las `3` nuevas referencias `funcion` × 2 aserciones = `+6`, más `5` nuevos `target` × 1 = `+5`, todas aprobadas).

---

## 9. Commits (Fase 5)

- **Commit 1 (solo `docs/trazabilidad.csv`):** **`ec0fb68`** — `docs(trazabilidad): actualizar CORR-12 y desfases claros (CORR-04,05,07,08,09) a DECISIONES v1.2`
```text
=== Post Commit 1: git log --oneline -3 ===
ec0fb68 docs(trazabilidad): actualizar CORR-12 y desfases claros (CORR-04,05,07,08,09) a DECISIONES v1.2
9df0458 docs(4.5): informe, verificaciones y salidas
b6aa409 feat(4.5): reglas de calidad P217 y PRODUCCION_KG (R-A, R-B) en R/13
=== Post Commit 1: git status --short ===
?? diagnosticos/75_auditar_45b_trazabilidad.R
?? diagnosticos/INFORME_4_5_CIERRE.md
```
- **Commit 2 (este informe + `diagnosticos/75_auditar_45b_trazabilidad.R` + `diagnosticos/INFORME_4_5_CIERRE.md`):** mensaje `"docs(diag): informe 4.5b y cierre 4.5"` (hash verificado con `git log --oneline -3` en la respuesta final tras realizar el commit).

---

## 10. Propuesta de endurecimiento del test (Fase 6 — NO implementado)

**INTERPRETACIÓN / PROPUESTA:** Como `test-12_trazabilidad_y_contratos.R:24-52` ya valida la existencia de funciones, SQL, tests y targets citados, las brechas reales que dejaron pasar el desfase de `CORR-12` son cuatro y se pueden cerrar en **~25–35 líneas** dentro de `test-12_trazabilidad_y_contratos.R`:

1. **Soporte multi-test en `traz$test[i]` (`strsplit(..., ";")`):** ~5 líneas. Permite listar `test-11_armonizar.R;test-13_calidad.R` en `CORR-12` y verifica existencia + tag literal `CORR-NN` en cada archivo citado. *Riesgo de falso positivo:* muy bajo (solo requiere poner `# CORR-12` en `test-13_calidad.R`).
2. **Coherencia `funcion` ↔ `target`:** ~10 líneas. Comprobar que si `funcion` cita `R/10_ingesta.R` entonces `target` incluye `db_ingesta`; si cita `R/12_poblacion.R` incluye `dataset_modelo`; si cita `R/13_calidad_produccion.R` incluye `dataset_modelo_final`. *Riesgo:* bajo (habría atrapado `CORR-04/05/07/08` de inmediato).
3. **Verificación inversa `DECISIONES §8` ↔ `trazabilidad.csv`:** ~10 líneas. Parsear la tabla de §8 en `docs/DECISIONES_VARIABLES_ENA.md` y verificar que cada mención `R/13` (o `R/01`) en la columna *Archivo* de §8 tiene correspondencia en `funcion` de la fila `CORR-NN` en `trazabilidad.csv`. *Riesgo:* bajo-medio si cambia el formato de la tabla Markdown de §8 (mitigable validando solo prefijos `R/\d+`).
4. **Cobertura de `R/` contra `trazabilidad.csv` (o etiqueta `CORR-NN` inversa):** ~10 líneas. Cualquier script productivo `R/[0-9]{2}_*.R` que contenga `# CORR-NN` debe figurar en `trazabilidad.csv` para esa `CORR-NN`. *Riesgo:* nulo si los comentarios siguen la convención `# CORR-NN` ya exigida por el proyecto.

---

## 11. Lo NO verificado

- No se ejecutó `targets::tar_make()` (prohibido; ningún código/target/dato fue modificado).
- No se modificó `tests/testthat/test-13_calidad.R` ni `test-12_trazabilidad_y_contratos.R` (prohibido tocar `tests/`), por lo que el enlace de `test-13_calidad.R` en la columna `test` de `CORR-12` queda pendiente de autorización.
- No se añadieron filas nuevas para P2 (`PRODUCCION_KG`) ni `UPM_GRUPO` por ser AMBIGUO y requerir cambio de esquema/test.

---

## Checklist final

- [x] ✅ `9df0458` presente al inicio (`git log --oneline -8`)
- [x] ✅ Línea base `358` tests / `0` fallos / `lintr` `0` avisos
- [x] ✅ Respaldo del CSV en `diagnosticos/cache/trazabilidad_pre45b.csv` con MD5 (`81c54a656abb9316a6c9e02599ccf16a`)
- [x] ✅ CSV impreso completo (16 líneas literales en §3)
- [x] ✅ Test de trazabilidad citado literalmente (`test-12_trazabilidad_y_contratos.R:6-53`)
- [x] ✅ 15 filas auditadas (`a–e` en §5 con archivo:línea)
- [x] ✅ Novedades de v1.2 (`PRODUCCION_KG`/P2, `UPM_GRUPO`, `dataset_modelo_final`) revisadas contra el CSV
- [x] ✅ Solo se corrigieron desfases CLAROS (`CORR-04, 05, 07, 08, 09, 12`); AMBIGUOS sin tocar
- [x] ✅ Diff solo en `docs/trazabilidad.csv` (`6 insertions, 6 deletions`)
- [x] ✅ Esquema del CSV intacto (UTF-8 sin BOM, LF, `,`, `"`, 7 cols, 15 filas)
- [x] ✅ Tests (`369/369`, `0` fallos; `+11` aserciones nuevas del propio contrato) y `lintr` (`0` avisos)
- [x] ✅ 2 commits con rutas explícitas y hashes verificados con `git log` (`ec0fb68` y Commit 2)
- [x] ✅ Nada de Python; nada fuera de lo PERMITIDO modificado
