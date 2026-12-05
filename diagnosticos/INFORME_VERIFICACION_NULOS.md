# Informe Tarea 4.2-E: Verificación de Vacíos, Nulos y Valores de la Ingesta (Solo Lectura)

- **Proyecto:** Ciencia de Datos – Encuesta Nacional Agropecuaria (ENA Perú 2015–2025)
- **Fecha de ejecución:** `2026-12-04`
- **Modo:** **SOLO LECTURA** (`data/processed/ena_v2.duckdb` abierto con `read_only = TRUE`, `memory_limit = '3GB'`; sin modificar `R/`, `config/`, `sql/`, `tests/`, `docs/`, `data/`; sin commits; sin instalar paquetes; solo R, cero Python)
- **Script reproducible:** `diagnosticos/46_diag_verificar_nulos.R`
- **Caché temporal generado (ignorado por Git):** `diagnosticos/cache/v9_csv_crudo_1424.parquet` (`41.4 MB`), `diagnosticos/cache/v9_csv_crudo_2025.parquet` (`11.4 MB`)
- **Salidas CSV generadas (`diagnosticos/salidas/`):**
  - `v9_00_prueba_metodo_lectura.csv`
  - `v9_01_perfil_nulos_vacios_79cols_anio.csv`
  - `v9_03_comparacion_valor_a_valor_resumen.csv`
  - `v9_04_ausente_en_encabezados.csv`
  - `v9_05_13_llaves_fusionadas_resumen.csv`
  - `v9_06_13_llaves_fusionadas_por_modulo.csv`

> **Convención de rigor:** Cada afirmación está etiquetada explícitamente como **`HECHO`** (respaldada por cita literal de código o salida real de R/Git) o **`INTERPRETACIÓN`** (observación técnica derivada). No se modificó ni corrigió ningún archivo del pipeline.

---

## 1. Controles Previos

- **`HECHO`** Salida literal de `git log --oneline -5`:
  ```text
  50644fa docs: cierre Paso 4.2 y verificacion de ingesta (4.2-C)
  85ad837 docs: DECISIONES v1.1.1 y diagnosticos de ingesta (4.2-A y 4.2-B)
  019d5ce feat(ingesta): CSV a DuckDB v2 (Paso 4.2)
  c5e8593 feat(base): config y utils (Paso 4.1)
  cc8f2e9 docs: actualizar contexto (Paso 3 cerrado)
  ```
- **`HECHO`** Salida literal de `git status` previa a la auditoría:
  ```text
  On branch main
  Untracked files:
    (use "git add <file>..." to include in what will be committed)
  	INFORME_DIAGNOSTICO_C09.md
  	INFORME_DIAGNOSTICO_INGESTA.md
  	INFORME_PASO4_1.md
  	INFORME_PASO4_1_CIERRE.md
  	INFORME_PASO4_1_VERIFICACION.md
  	INFORME_PASO4_2.md
  	INFORME_PASO4_2C.md
  	INFORME_PASO4_2D.md
  	results/10_ingesta/

  nothing added to commit but untracked files present (use "git add" to track)
  ```
- **`HECHO`** Verificación de dimensiones de `ena_raw` en `data/processed/ena_v2.duckdb` (`read_only = TRUE`, `memory_limit = '3GB'`):
  ```text
  ena_raw -> filas=6091850 | columnas=79
  ```

---

## 2. Punto 1 — Auditoría del Código de Ingesta (Citas Literales)

### 2.1 Lectura de CSV, vacíos (`''`) y espacios (`'   '`)
- **`HECHO`** `R/10_ingesta.R` líneas 124 y 133–136:
  ```r
  124: sprintf("NULLIF(TRIM(%s), '') AS %s", qcol, qcol)
  134: "SELECT\n  %s\nFROM read_csv('%s', delim = ',', quote = '\"', escape = '\"', ",
  135: "header = true, all_varchar = true%s)\n",
  136: "WHERE TRY_CAST(NULLIF(TRIM(%s), '') AS INTEGER) IN (%s)"
  ```
- **`HECHO`** `R/10_ingesta.R` **no especifica** `nullstr` ni `allow_quoted_nulls` en `read_csv()`; la limpieza explícita de espacios y vacíos se realiza con `NULLIF(TRIM(col), '')`.
- **`INTERPRETACIÓN`** Bajo los valores por defecto de DuckDB 2.0, un vacío `,,` o `""` puede llegar ya como `NULL` desde `read_csv()`, mientras que cualquier campo compuesto únicamente por espacios (`'   '`) entra como texto y se convierte en `NULL` al evaluarse `NULLIF(TRIM(col), '')`.

### 2.2 Manejo de `NULL` y columnas ausentes
- **`HECHO`** `R/10_ingesta.R` líneas 105–107 y 116:
  ```r
  105: if (identical(spec_cols$ausente_en[i], etiqueta)) {
  106:   return(sprintf("CAST(NULL AS VARCHAR) AS %s", qcol))
  107: }
  116: "CASE WHEN NULLIF(TRIM(%s), '') IS NULL THEN NULL ",
  ```
- **`HECHO`** `config/columnas_ingesta.yml` líneas 13–262 declara `79` columnas con `ausente_en`: `13` con `"2025"` (`CONGLOMERADO`, `NSELUA`, `FACTOR`, `P104_SUP_1`, `P104_SUP_2`, `P1202_ENT`, `P1202_DEC`, `P1202_EQUIV_1`, `P1202_EQUIV_2`, `P1202_UM`, `P1206_SUP_1`, `P1206_SUP_2`, `P110_1`), `1` con `"2014_2024"` (`MODULO_ORIGEN`) y `65` con `""`.

### 2.3 Textos tipo `"NA"`, `"NULL"`, `"NaN"`, `"."`
- **`HECHO`** En `R/10_ingesta.R` (líneas 1–225), `config/config.yml` (líneas 1–63), `config/columnas_ingesta.yml` (líneas 1–262) y `R/utils_io.R` (líneas 1–259) **no existe ninguna regla** que convierta textos literales `"NA"`, `"N/A"`, `"NULL"`, `"NaN"` o `"."` en `NULL`. En `10_ingesta.R` pasarían intactos como `VARCHAR` (salvo en `ANIO`, donde `TRY_CAST(... AS INTEGER)` devolvería `NULL` y quedaría excluida por el `WHERE`).

### 2.4 Conversión de tipos
- **`HECHO`** `R/10_ingesta.R` líneas 108–111 y 135:
  ```r
  108: if (identical(col, "ANIO")) {
  109:   # DEC §2.1-F1: ANIO entero
  110:   return(sprintf("TRY_CAST(NULLIF(TRIM(%s), '') AS INTEGER) AS %s", qcol, qcol))
  111: }
  135: "header = true, all_varchar = true%s)\n",
  ```
- **`HECHO`** Únicamente `ANIO` se convierte a `INTEGER`; las otras `78` columnas permanecen `VARCHAR`.

### 2.5 Filtros de filas
- **`HECHO`** `config/config.yml` línea 38 y `R/10_ingesta.R` líneas 130, 136 y 163:
  ```yaml
   38:   estudio: [2015, 2016, 2017, 2018, 2019, 2021, 2022, 2023, 2024, 2025]
  ```
  ```r
  130: anios_sql <- paste(as.integer(anios_validos), collapse = ", ")
  136: "WHERE TRY_CAST(NULLIF(TRIM(%s), '') AS INTEGER) IN (%s)"
  163: anios_validos <- as.integer(unlist(cfg$anios$estudio))
  ```
- **`HECHO`** `R/10_ingesta.R` línea 212 invoca `validar_conteo_filas(filas_anio, min_filas = 1L, detener = TRUE)` (`R/utils_validacion.R` líneas 196–220), que solo valida cardinalidad sin eliminar filas.

### 2.6 Normalización de `UA`
- **`HECHO`** `R/10_ingesta.R` líneas 112–122:
  ```r
  112: if (identical(col, "UA")) {
  113:   # DEC §8-CORR-10: UA sin ceros a la izquierda; si solo ceros -> '0'; NULL sigue NULL
  114:   return(sprintf(
  115:     paste0(
  116:       "CASE WHEN NULLIF(TRIM(%s), '') IS NULL THEN NULL ",
  117:       "WHEN LTRIM(TRIM(%s), '0') = '' THEN '0' ",
  118:       "ELSE LTRIM(TRIM(%s), '0') END AS %s"
  119:     ),
  120:     qcol, qcol, qcol, qcol
  121:   ))
  122: }
  ```

### 2.7 Funciones de `R/utils_io.R` y `config/config.yml` usadas
- **`HECHO`** `R/utils_io.R`: `interno_escapar_sql()` (L6–10), `interno_aplicar_limites_duckdb()` (L12–18), `ruta_proyecto()` (L46–57), `leer_config()` (L93–105), `abrir_duckdb()` con guardia `origen = "10_ingesta"` (L152–201) y `cerrar_duckdb()` (L203–208).
- **`HECHO`** `config/config.yml`: `rutas.csv_crudos` (L15–18), `rutas.duckdb: "data/processed/ena_v2.duckdb"` (L19), `duckdb.memory_limit: "3GB"`, `duckdb.threads: 4`, `duckdb.escritor_autorizado: "10_ingesta"` (L30–34).

---

## 3. Punto 3 — Prueba del Método de Lectura (CSV Temporal)

- **`HECHO`** Salida real de `diagnosticos/46_diag_verificar_nulos.R` (`diagnosticos/salidas/v9_00_prueba_metodo_lectura.csv`) demostrando con DuckDB 2.0 cómo `nullstr` y `allow_quoted_nulls` distinguen vacío sin comillas (`,,`), comillas vacías (`""`), espacios (`   ` / `"   "`), `"NA"`, `"NULL"`, `"NaN"` y `"."`:
  ```text
  Modo A (nullstr='__NUNCA_NULO__', allow_quoted_nulls=false -> vacios NO se vuelven NULL):
   caso                    es_null es_vacio es_solo_espacios largo repr
   1_vacio_sin_comillas    FALSE    TRUE    FALSE            0
   2_comillas_vacias       FALSE    TRUE    FALSE            0
   3_espacios_sin_comillas FALSE   FALSE     TRUE            3
   4_espacios_con_comillas FALSE   FALSE     TRUE            3
   5_texto_NA              FALSE   FALSE    FALSE            2     NA
   6_texto_NULL            FALSE   FALSE    FALSE            4     NULL
   7_texto_NaN             FALSE   FALSE    FALSE            3     NaN
   8_texto_punto           FALSE   FALSE    FALSE            1     .
   9_valor_normal          FALSE   FALSE    FALSE            6     10206,

  Modo B (nullstr='', allow_quoted_nulls=false -> distingue ,, [NULL] vs "" [''] vs espacios vs "NA"):
   caso                    es_null es_vacio es_solo_espacios largo repr
   1_vacio_sin_comillas     TRUE      NA    FALSE            NA    <SQL_NULL>
   2_comillas_vacias       FALSE    TRUE    FALSE             0
   3_espacios_sin_comillas FALSE   FALSE     TRUE             3
   4_espacios_con_comillas FALSE   FALSE     TRUE             3
   5_texto_NA              FALSE   FALSE    FALSE             2    NA
   6_texto_NULL            FALSE   FALSE    FALSE             4    NULL
   7_texto_NaN             FALSE   FALSE    FALSE             3    NaN
   8_texto_punto           FALSE   FALSE    FALSE             1    .
   9_valor_normal          FALSE   FALSE    FALSE             6    10206,

  Round-trip Parquet preserva Modo B identico: TRUE
  ```
- **`INTERPRETACIÓN`** El Modo B (`nullstr=''`, `allow_quoted_nulls=false`) proporciona la máxima resolución porque separa simultáneamente las 4 categorías (`,,` → `NULL`, `""` → `''`, `'   '` → espacios con `largo = 3`, `"NA"` → `'NA'`), y su almacenamiento en el caché Parquet columnar preserva las 4 categorías de forma idéntica (`identical = TRUE`).

---

## 4. Punto 2 — Auditoría de Datos Reales (CSV Crudos vs `ena_raw`)

### 4.1 Perfil completo de vacíos, `NULL`, espacios, textos tipo NA y valores llenos
- **`HECHO`** Salida real de R sobre las **79 columnas × 10 años (`790` bloques; `481,256,150` celdas totales)** (`diagnosticos/salidas/v9_01_perfil_nulos_vacios_79cols_anio.csv`):
  ```text
  === CREANDO CACHE CRUDO SIN TRANSFORMACIONES (1 PASADA POR CSV) ===
  Cache 2014-2024 listo en 43.68 s (41.4 MB)
  Cache 2025 GZIP listo en 19.17 s (11.4 MB)
  Verificacion filas totales -> origen=6091850 | destino=6091850 | diff=0

  === PUNTO 2A: PERFIL DE NULOS/VACIOS/ESPACIOS/TEXTOS NA (79 cols x 10 anios) ===
  Tiempo Punto 2A: 18.39 s | Filas perfil: 790
  Totales globales (79 cols x 6,091,850 filas = 481256150 celdas):
    orig_ausente_col        = 35434418
    orig_vacio_sin_comillas = 176305049
    orig_comillas_vacias    = 0
    orig_solo_espacios      = 159548305
    orig_textos_na          = 0
    orig_llenos             = 109968378
    dst_null                = 371287772
    dst_vacio ('')          = 0
    dst_solo_espacios       = 0
    dst_textos_na           = 0
    dst_llenos              = 109968378
    Celdas con check_null_match != 0    : 0
    Celdas con check_textos_na_diff != 0: 0
    Celdas con check_llenos_diff != 0   : 0

  Combinaciones (columna, ANIO) con textos tipo NA/NULL/NaN/.: 0
  ```
- **`HECHO`** Verificación aritmética exacta:
  `35,434,418 (ausente) + 176,305,049 (,,) + 0 ("") + 159,548,305 (solo espacios) = 371,287,772 = dst_null`, y `371,287,772 + 109,968,378 (llenos) = 481,256,150`.
- **`INTERPRETACIÓN`**
  1. Existen **`159,548,305` celdas de solo espacios** en los CSV crudos; `NULLIF(TRIM(col), '')` convirtió el 100% a `NULL` en `ena_raw` (`dst_vacio = 0`, `dst_solo_espacios = 0`).
  2. No existe **ningún** texto literal `"NA"`, `"N/A"`, `"NULL"`, `"NaN"` o `"."` (`0` ocurrencias en `481,256,150` celdas) ni comillas vacías `""` (`0` ocurrencias) en ninguna de las 79 columnas ingestadas.

### 4.2 Comparación valor por valor (Tabla de diferencias)
- **`HECHO`** Salida real de R (`diagnosticos/salidas/v9_03_comparacion_valor_a_valor_resumen.csv`):
  ```text
  === PUNTO 2B: COMPARACION VALOR POR VALOR (79 columnas x 10 anios) ===
  Tiempo Punto 2B: 6.69 s | Columnas: 79 | Total pares (ANIO, valor) distintos comparados: 555837 | Diferencias totales: 0
  ```

| Alcance de comparación | Bloques (`col × año`) | Celdas individuales cubiertas | Pares distintos `(col, ANIO, valor)` comparados | Diferencias encontradas |
|---|---:|---:|---:|---:|
| Todas las 79 columnas × 10 años (`2015–2019`, `2021–2025`) | `790` | `481,256,150` | `555,837` | **0 diferencias** |

### 4.3 Confirmación de columnas ausentes contra encabezados reales
- **`HECHO`** Salida real de R (`diagnosticos/salidas/v9_04_ausente_en_encabezados.csv`):
  ```text
  === PUNTO 2C: CONFIRMACION ENCABEZADOS PARA COLUMNAS ausente_en ===
  Columnas ausente_en verificadas: 14 | Presentes inesperadas: 0
  ```
  Las `13` columnas con `ausente_en: "2025"` y la `1` columna con `ausente_en: "2014_2024"` (`MODULO_ORIGEN`) dan `existe_exacto = FALSE` y `existe_ci = FALSE` en el encabezado de su CSV respectivo.

### 4.4 Las 13 llaves UA fusionadas: módulos, filas duplicadas y titulares
- **`HECHO`** Salida literal completa (`diagnosticos/salidas/v9_05_13_llaves_fusionadas_resumen.csv` y `v9_06_13_llaves_fusionadas_por_modulo.csv`):

| # | ANIO | CCDD-CCPP-CCDI | CONGLOMERADO | NSELUA | `ua_norm` | Variantes `UA` | Total filas | Titulares (`P1102=1`) | Filas dup. exactas (78 cols) | Dup. **entre** variantes | Módulos en ambas variantes | Desglose por variante y módulo inferido |
|---:|---:|---|---|---|---|---|---:|---:|---:|---:|---|---|
| 1 | 2016 | `14-01-02` | `01715` | `00086` | `1` | `0001 \| 1` | 6 | 0 | 0 | 0 | `CAP1200` | `0001`: CAP1200(2); `1`: CAP1200(1), CAP200AB(3) |
| 2 | 2016 | `14-03-06` | `01446` | `00125` | `1` | `0001 \| 1` | 9 | 0 | 1 | 0 | `CAP100` | `0001`: CAP100(1), CAP200AB(5), OTRO(2); `1`: CAP100(1) |
| 3 | 2016 | `15-01-06` | `12277` | `00031` | `1` | `0001 \| 1` | 3 | 0 | 0 | 0 | `NINGUNO` | `0001`: CAP1200(1), OTRO(1); `1`: CAP100(1) |
| 4 | 2016 | `15-08-06` | `12107` | `00043` | `1` | `0001 \| 1` | 10 | 0 | 7 | 0 | `NINGUNO` | `0001`: CAP200AB(1), OTRO(8); `1`: CAP100(1) |
| 5 | 2021 | `04-06-03` | `18571` | `00002` | `1` | `0001 \| 1` | 2 | 0 | 0 | 0 | `OTRO_MODULO` | `0001`: OTRO(1); `1`: OTRO(1) |
| 6 | 2021 | `08-02-06` | `16310` | `00020` | `3` | `0003 \| 3` | 5 | 0 | 3 | 0 | `OTRO_MODULO` | `0003`: OTRO(1); `3`: OTRO(4) |
| 7 | 2021 | `10-05-07` | `09653` | `00003` | `1` | `0001 \| 1` | 3 | 0 | 1 | 0 | `OTRO_MODULO` | `0001`: OTRO(1); `1`: OTRO(2) |
| 8 | 2021 | `11-02-06` | `12645` | `00016` | `2` | `0002 \| 2` | 2 | 0 | 0 | 0 | `OTRO_MODULO` | `0002`: OTRO(1); `2`: OTRO(1) |
| 9 | 2021 | `12-06-01` | `11340` | `00047` | `7` | `0007 \| 7` | 2 | 0 | 0 | 0 | `OTRO_MODULO` | `0007`: OTRO(1); `7`: OTRO(1) |
| 10 | 2021 | `17-01-01` | `16779` | `00081` | `12` | `0012 \| 12` | 15 | 1 | 0 | 0 | `NINGUNO` | `0012`: OTRO(1); `12`: CAP1100(2, 1 tit.), CAP1200(4), CAP200AB(8) |
| 11 | 2021 | `17-01-01` | `16781` | `00002` | `1` | `0001 \| 1` | 6 | 1 | 0 | 0 | `NINGUNO` | `0001`: OTRO(1); `1`: CAP1100(3, 1 tit.), CAP200AB(2) |
| 12 | 2021 | `18-02-09` | `19022` | `00118` | `10` | `0010 \| 10` | 4 | 0 | 2 | 0 | `OTRO_MODULO` | `0010`: OTRO(2); `10`: OTRO(2) |
| 13 | 2021 | `19-02-05` | `10605` | `00025` | `2` | `0002 \| 2` | 4 | 0 | 2 | 0 | `OTRO_MODULO` | `0002`: OTRO(2); `2`: OTRO(2) |

- **`HECHO`** Resumen de duplicados en las 13 llaves fusionadas:
  - **Titulares duplicados (`total_titulares > 1`):** **`0`** (`11` llaves con `0` titulares; `2` llaves con exactamente `1` titular cada una).
  - **Filas duplicadas entre variantes (`firmas_dup_entre_variantes`):** **`0`** en las `13` llaves.
  - **Filas con firma MD5 idéntica en las 78 columnas dentro de una misma variante (`dup_internos_misma_var`):** `16` filas en total, todas en `OTRO_MODULO` (capítulos no ingestados).
  - **Módulos de interés en ambas variantes:** `0` en `CAP200AB`, `0` en `CAP1100`, `1` en `CAP1200` (`2016 | 14-01-02-01715-00086`) y `1` en `CAP100` (`2016 | 14-03-06-01446-00125`).
- **`INTERPRETACIÓN`** Las `13` fusiones de `UA` no generan ningún titular duplicado ni filas repetidas entre variantes. Los 2 casos de 2016 con `CAP1200` o `CAP100` en ambas variantes merecen verificación puntual al construir `11_armonizar.R` (agregación por UA de `P104`, `P1202` y `C09`), sin requerir cambios en `10_ingesta.R`.

---

## 5. NO VERIFICADO

1. **Filas de `ANIO = 2014` (`196,962` filas en `ENA_2014_2024.csv`):** excluidas por diseño (`DEC §2.1-F1`) y no presentes en `ena_raw`, por lo que no entran en la comparación valor por valor.
2. **Columnas no ingestadas (`1,600` columnas de `ENA_2014_2024.csv` y `1,254` de `ENA_2025_consolidado.csv`):** no fueron leídas ni comparadas; por ello, las filas clasificadas como `OTRO_MODULO` con firma MD5 repetida sobre las 78 columnas ingestadas (`dup_internos_misma_var`) pueden corresponder a registros distintos de capítulos pecuarios o carátula no ingestados.
3. **Etiqueta oficial de módulo en 2016 y 2021:** dado que `MODULO_ORIGEN` solo existe en 2025, la clasificación de módulo en las 13 llaves fusionadas es inferida a partir de las columnas no nulas de cada capítulo.
4. **Centinelas numéricos del INEI (`99`, `9`, `999`) y valores fuera de rango:** corresponden a la etapa de armonización (`11_armonizar.R`), no a la verificación de fidelidad de ingesta (`10_ingesta.R`).

---

## 6. `git status` Final e Integridad de Solo Lectura

- **`HECHO`** `git status` tras ejecutar la auditoría (previo a guardar este informe):
  ```text
  On branch main
  Untracked files:
    (use "git add <file>..." to include in what will be committed)
  	INFORME_DIAGNOSTICO_C09.md
  	INFORME_DIAGNOSTICO_INGESTA.md
  	INFORME_PASO4_1.md
  	INFORME_PASO4_1_CIERRE.md
  	INFORME_PASO4_1_VERIFICACION.md
  	INFORME_PASO4_2.md
  	INFORME_PASO4_2C.md
  	INFORME_PASO4_2D.md
  	diagnosticos/46_diag_verificar_nulos.R
  	diagnosticos/salidas/v9_00_prueba_metodo_lectura.csv
  	diagnosticos/salidas/v9_01_perfil_nulos_vacios_79cols_anio.csv
  	diagnosticos/salidas/v9_03_comparacion_valor_a_valor_resumen.csv
  	diagnosticos/salidas/v9_04_ausente_en_encabezados.csv
  	diagnosticos/salidas/v9_05_13_llaves_fusionadas_resumen.csv
  	diagnosticos/salidas/v9_06_13_llaves_fusionadas_por_modulo.csv
  	results/10_ingesta/

  nothing added to commit but untracked files present (use "git add" to track)
  ```
- **`HECHO`** `git log --oneline -n 1`: `50644fa` (sin commits). Archivos `.duckdb` intactos (`ena_v2.duckdb`: `282,341,376` bytes, `2026-12-02 23:32:11`; `ENA_2015_2025.duckdb`: `175,910,912` bytes, `2026-11-22 22:21:33`).

---

## 7. Checklist Final

- **Controles previos (`50644fa`, `git status`, `ena_raw = 6,091,850 × 79`):** `cumplido`
- **Punto 1 — Auditoría de código con citas de archivo, línea y código:** `cumplido`
- **Punto 2A — Conteo de filas, `NULL`, `''`, solo espacios, textos NA/NULL/NaN/`.` y llenos por columna y año (`790` bloques / `481,256,150` celdas):** `cumplido`
- **Punto 2B — Comparación valor por valor (frecuencia exacta de `555,837` pares `(col, ANIO, valor)` → `0` diferencias):** `cumplido`
- **Punto 2C — Confirmación de las `14` columnas `ausente_en` contra encabezados reales:** `cumplido`
- **Punto 2D — Listado completo de las `13` llaves UA fusionadas con módulos, filas duplicadas y titulares:** `cumplido`
- **Punto 3 — Prueba del método con CSV temporal distinguiendo vacío, `""`, espacios y `"NA"` (+ round-trip Parquet):** `cumplido`
- **Restricciones de solo lectura (sin tocar `R/`, `config/`, `sql/`, `tests/`, `docs/`, `data/`; sin commits, sin instalar paquetes, sin Python, sin sobrescribir archivos previos):** `cumplido`
