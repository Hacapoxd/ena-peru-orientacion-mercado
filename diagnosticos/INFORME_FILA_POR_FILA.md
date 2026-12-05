# Informe Tarea 4.2-F: Comparación Fila por Fila (`EXCEPT ALL`), Prueba Negativa e Inspección de UA 2016

- **Proyecto:** Ciencia de Datos – Encuesta Nacional Agropecuaria (ENA Perú 2015–2025)
- **Fecha de ejecución:** `2026-12-04`
- **Modo:** **SOLO LECTURA** (`data/processed/ena_v2.duckdb` con `read_only = TRUE`, `memory_limit = '3GB'`, `temp_directory` en `diagnosticos/cache/tmp_duck_47`; sin reutilizar caché `v9`; sin llamar funciones de `R/10_ingesta.R`; sin modificar archivos existentes; sin commits; sin instalar paquetes; solo R, cero Python)
- **Script reproducible:** `diagnosticos/47_diag_fila_por_fila.R`
- **Salidas CSV generadas (`diagnosticos/salidas/`):**
  - `v10_01_fila_por_fila_except_all.csv`
  - `v10_02_prueba_negativa.csv`
  - `v10_03_ua_2016_todas_columnas_no_nulas.csv`

> **Convención de rigor:** Cada afirmación está etiquetada explícitamente como **`HECHO`** (respaldada por salida real de R o `git`) o **`INTERPRETACIÓN`** (análisis técnico derivado). No se corrigió ni modificó ningún archivo del pipeline.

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
- **`HECHO`** Control inicial de configuración DuckDB y dimensiones de `ena_raw` (`read_only = TRUE`):
  ```text
  === CONFIGURACION DUCKDB Y CONTROL INICIAL ===
   memory_limit threads
        2.7 GiB       1
                                                                    temp_directory
   C:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/cache/tmp_duck_47
  Control ena_raw -> filas=6091850 | columnas=79 | orden_igual_yaml=TRUE
  ```

---

## 2. Tarea 2 — Prueba Negativa del Método `EXCEPT ALL`

- **`HECHO`** En una copia sintética de `6` filas (`ANIO`, `UA`, `P208`, `P212`), se intercambió `P208` entre las filas 1 y 2 del año `2015` (las frecuencias marginales por columna y año permanecen 100% idénticas). Salida real de R (`diagnosticos/salidas/v10_02_prueba_negativa.csv`):
  ```text
  === TAREA 2: PRUEBA NEGATIVA (intercambio entre 2 filas) ===
  Diferencias en frecuencias marginales por columna x anio: 0
  EXCEPT ALL -> filas_A=6 | filas_B=6 | sobrantes_en_A=2 | sobrantes_en_B=2
  Sobrantes en A (A EXCEPT ALL B):
   ANIO UA P208 P212
   2015  1    1    1
   2015  2    2    4
  Sobrantes en B (B EXCEPT ALL A):
   ANIO UA P208 P212
   2015  1    2    1
   2015  2    1    4
  ```
- **`INTERPRETACIÓN`** Demuestra empíricamente que el método `EXCEPT ALL` en ambos sentidos detecta inmediatamente corrupciones de alineación entre columnas (intercambios de valores entre filas) que una comparación de frecuencias marginales por columna (`0` diferencias) no puede detectar.

---

## 3. Tarea 1 — Comparación Fila por Fila (`EXCEPT ALL`, 79 Columnas × 10 Años)

- **`HECHO`** Lectura directa e independiente de `data/raw/ENA_2014_2024.csv` y `data/raw/ENA_2025_consolidado.csv` (GZIP), sin reutilizar el caché `v9` y sin invocar `R/10_ingesta.R`, aplicando en SQL independiente las reglas de ingesta (`NULLIF(TRIM(col), '')`, `ANIO` entero en `2015:2019, 2021:2025`, `UA` sin ceros a la izquierda o `'0'`, columnas ausentes como `NULL`) y comparando las 79 columnas completas por año con `EXCEPT ALL` en ambos sentidos (`diagnosticos/salidas/v10_01_fila_por_fila_except_all.csv`):
  ```text
  === TAREA 1: FILA POR FILA DESDE CSV CRUDOS (SIN CACHE v9, SIN 10_ingesta.R) ===
  Lectura independiente CSV 2014-2024 -> staging por anio: 85.61 s
  Lectura independiente CSV 2025 GZIP -> staging por anio: 35.42 s
   ANIO filas_origen filas_destino sobrantes_origen sobrantes_destino segundos
   2015       251795        251795                0                 0     4.60
   2016       281677        281677                0                 0     5.06
   2017       284751        284751                0                 0     5.00
   2018       368718        368718                0                 0     6.59
   2019       366615        366615                0                 0     6.55
   2021       374116        374116                0                 0     6.56
   2022       291667        291667                0                 0     5.05
   2023       582748        582748                0                 0     9.97
   2024       844549        844549                0                 0    14.57
   2025      2445214       2445214                0                 0    87.72
  TOTALES -> filas_origen=6091850 | filas_destino=6091850 | sobrantes_origen=0 | sobrantes_destino=0
  ```
- **`INTERPRETACIÓN`** Igualdad exacta de multiconjunto fila por fila en las **79 columnas completas** para las **6,091,850 filas** de los 10 años (`0` sobrantes en origen y `0` sobrantes en destino). Queda descartada cualquier desalineación entre columnas, pérdida de filas, duplicación o divergencia de tipos/valores en `data/processed/ena_v2.duckdb`.

---

## 4. Tarea 3 — Inspección Completa de las 2 UA de 2016 (Todas las 1,679 Columnas Crudas)

- **`HECHO`** Extracción directa desde `data/raw/ENA_2014_2024.csv` (`1,679` columnas, `142.94 s`): `15` filas en total (`6` para `14-01-02-01715-00086` y `9` para `14-03-06-01446-00125`). El listado completo de cada columna no nula por fila se guardó en `diagnosticos/salidas/v10_03_ua_2016_todas_columnas_no_nulas.csv` y se resume literalmente abajo.

### 4.1 Llave `2016 | 14-01-02-01715-00086` (Chiclayo – Chongoyape, `6` filas)

- **`HECHO`** Todas las `6` filas tienen **`CODIGO = 2`** (empresa agropecuaria) y `FACTOR = 1.043755724288711`:

| Fila | `UA` orig. | `RESFIN` | `CODIGO` | N cols no nulas | Contenido principal (valores literales del CSV crudo) | `P104_SUP_ha` | `P1202_ENT/DEC` + `EQUIV` | `P1206_SUP_1/2` (`C09`) |
|---:|---|---:|---:|---:|---|---:|---|---|
| #1 | `'0001'` | 1 | 2 | 163 | Cap. 600–1000 (`P1001A_TOTAL=19375200`) + Cap. 1200 parcela `P1203=1`, cultivo `P1205=2` (`CAÑA DE AZUCAR PARA AZUCAR`, `P1205_COD=2808`), `P1206A=1` | `NULL` | `NULL` | `1017` / `180` (`1,017.180`) |
| #2 | `'0001'` | 1 | 2 | 28 | Cap. 1200 parcela `P1203=1`, cultivo `P1205=1` (`VID`, `P1205_COD=1192`), `P1206A=1` | `NULL` | `NULL` | `516` / `160` (`516.160`) |
| #3 | `'1'` | 1 | 2 | 36 | Carátula/Cap. 100 (`CCCP=0027`, `HUACA BLANCA`, `P103_EE=2`, `P104_SUP_1=1533`, `P104_SUP_2=340`, `P104_UM=1`, `P104_EQUIV_1=1`) + cabecera Cap. 1200 | `1533.34` | `1533`/`340`, `UM=1`, `EQ=1.0000` | `NULL` |
| #4 | `'1'` | 2 | 2 | 84 | Parcela `P105_N=1` (`P110_1=1`, `P105_SUP_ha=1017.18`) + cultivo `P203=1` (`CAÑA DE AZUCAR`, `P217_SUP_ha=715.53`) | `NULL` | `NULL` | `NULL` |
| #5 | `'1'` | 2 | 2 | 104 | Parcela `P105_N=2` (`P110_1=1`, `P105_SUP_ha=516.16`) + cultivo `P203=1` (`VID`, `P205_N=1/2`, `P217_SUP_ha=409.52`) | `NULL` | `NULL` | `NULL` |
| #6 | `'1'` | 2 | 2 | 63 | Parcela `P105_N=2`, cultivo `P203=2` (`VID`, `P205_N=2/2`, `P217_SUP_ha=314.97`) | `NULL` | `NULL` | `NULL` |

- **`INTERPRETACIÓN`**
  - **Registros distintos, NO repetidos:** las 2 filas de `CAP1200` en `UA='0001'` son dos cultivos distintos de la parcela 1 (`CAÑA` `1,017.180 ha` y `VID` `516.160 ha`, cuya suma es exactamente **`1,533.340 ha`**), y la fila de `CAP1200` en `UA='1'` (Fila #3) es la cabecera de superficie total (`P1202 = 1,533.340 ha` y `P104_SUP_ha = 1,533.34 ha`), **sin** `P1206_SUP_1/2`.
  - **Efecto sobre `P104`, `P1202` y `C09` (`DEC §2.2` y `§4.1`):** ninguno se duplica (`P104` y `P1202` existen solo en Fila #3; `P1206_SUP_1/2` solo en Filas #1 y #2). De hecho, normalizar `UA` permite vincular `P1206_SUP_1/2` (`0001`) con su `P1202_EQUIV_1` (`1`). Además, **`CODIGO = 2`** (empresa agropecuaria) excluye toda esta UA del universo de estudio por filtro **F3** (`CODIGO = 1`) y por **F6** (`1,533.34 > 50 ha`), y las filas #4–#6 también tienen `RESFIN = 2` (F2).

### 4.2 Llave `2016 | 14-03-06-01446-00125` (Lambayeque – Mórrope, `9` filas)

- **`HECHO`** Todas las `9` filas tienen **`CODIGO = 2`** (empresa agropecuaria), `RESFIN = 1` y `FACTOR = 1.043755724288711`:

| Fila | `UA` orig. | `RESFIN` | `CODIGO` | N cols no nulas | Contenido principal (valores literales del CSV crudo) | `P104_SUP_ha` | `P1202_ENT/DEC` + `EQUIV` | `P1206_SUP_1/2` (`C09`) |
|---:|---|---:|---:|---:|---|---:|---|---|
| #7 | `'0001'` | 1 | 2 | 108 | Parcela `P105_N=1`, cultivo `P203=2` (`QUINUA`, `P205_N=2/3`, `P217_SUP_ha=80`) + Cap. 200E (`P234_N=3` Caña) | `NULL` | `NULL` | `NULL` |
| #8 | `'0001'` | 1 | 2 | 83 | Parcela `P105_N=2` (`P110_1=0`, `P105_SUP_ha=3865.148`), cultivo `P203=2` (`ALGODON`, `P217_SUP_ha=25.33`) | `NULL` | `NULL` | `NULL` |
| #9 | `'0001'` | 1 | 2 | 77 | Parcela `P105_N=2`, cultivo `P203=1` (`CAÑA DE AZUCAR`, `P217_SUP_ha=87`) | `NULL` | `NULL` | `NULL` |
| #10 | `'0001'` | 1 | 2 | 32 | Parcela `P105_N=3` (`P110_1=0`, `P202=2`, `P105_SUP_ha=5435.942`, sin cultivo cosechado) | `NULL` | `NULL` | `NULL` |
| #11 | `'0001'` | 1 | 2 | 245 | Parcela `P105_N=1` (`P110_1=0`, `P105_SUP_ha=2397.148`), cultivo `P203=3` (`QUINUA`, `P217_SUP_ha=91.6`), Cap. 300–1000 (`P1001A_TOTAL=2378992`), Cap. 1200 `P1203=1` cultivo `P1205=2` (`AJI`) | `NULL` | `11698`/`238`, `UM=1`, `EQ=1.0000` | `37` / `850` (`37.850`) |
| #12 | `'0001'` | 1 | 2 | 110 | Parcela `P105_N=1`, cultivo `P203=1` (`QUINUA`, `P205_N=1/3`, `P217_SUP_ha=8`) + Cap. 1200 `P1203=1` cultivo `P1205=1` (`ALGODON`) | `NULL` | `NULL` | `30` / `780` (`30.780`) |
| #13 | `'0001'` | 1 | 2 | 36 | Cap. 1200 parcela `P1203=2` (`P1204=2`, `P1208=112.330`, `P1209=3750.818`, `P1214=2.000`, sin cultivos instalados) | `NULL` | `NULL` | `NULL` |
| #14 | `'0001'` | 1 | 2 | 36 | Cap. 1200 parcela `P1203=3` (`P1204=2`, `P1209=5435.941`, sin cultivos instalados) | `NULL` | `NULL` | `NULL` |
| #15 | `'1'` | 1 | 2 | 30 | Carátula/Cap. 100 (`CCCP=0020`, `LA COLORADA`, `P103_EE=3`, `P104_SUP_1=11698`, `P104_SUP_2=238`, `P104_UM=1`, `P104_EQUIV_1=1`) | `11698.24` | `NULL` | `NULL` |

- **`INTERPRETACIÓN`**
  - **Registros distintos, NO repetidos:** las 8 filas de `UA='0001'` son parcelas/cultivos distintos (`P105_N=1,2,3`, `P1203=1,2,3`, suma de `P105_SUP_ha` = `2,397.148 + 3,865.148 + 5,435.942 = 11,698.238 ha`, idéntica al `P1202 = 11,698.238 ha` de Fila #11 y al `P104_SUP_ha = 11,698.24 ha` de Fila #15 de `UA='1'`). La coincidencia previa de etiqueta `CAP100` en `4.2-E` se debía únicamente a que `P110_1` (tenencia por parcela) está en `0001` y `P104_SUP_ha` (superficie total UA) está en `1`.
  - **Efecto sobre `P104`, `P1202` y `C09` (`DEC §2.2` y `§4.1`):** ninguno se duplica (`P104` solo en Fila #15; `P1202` solo en Fila #11; `P1206_SUP_1/2` solo en Filas #11 y #12 con 2 cultivos distintos: ají `37.850` + algodón `30.780` = `68.630 ha`). Además, **`CODIGO = 2`** (empresa agropecuaria) excluye toda esta UA del estudio por **F3** (`CODIGO = 1`) y por **F6** (`68.63 > 50 ha`).

---

## 5. NO VERIFICADO

1. **Filas de `ANIO = 2014` (`196,962` filas en `ENA_2014_2024.csv`):** excluidas por `DEC §2.1-F1`, no existen en `ena_raw` ni entran en `EXCEPT ALL`.
2. **Columnas no ingestadas (`1,600` en 2014–2024 y `1,254` en 2025):** no forman parte de `ena_raw`, salvo las 15 filas de las 2 UA de 2016 inspeccionadas íntegramente en la Tarea 3.
3. **Las otras 11 llaves UA fusionadas (2 de 2016 y 9 de 2021):** no fueron extraídas con las 1,679 columnas completas en esta tarea porque la Tarea 3 pidió específicamente `14-01-02-01715-00086` y `14-03-06-01446-00125` (ya se verificó en `4.2-E` que ninguna de las 13 tiene titulares duplicados ni filas repetidas entre variantes).

---

## 6. `git status` Final e Integridad de Solo Lectura

- **`HECHO`** Salida literal de `git status` y verificación de `.duckdb` (previo a escribir este informe):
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
  	diagnosticos/47_diag_fila_por_fila.R
  	diagnosticos/INFORME_VERIFICACION_NULOS.md
  	diagnosticos/salidas/v10_01_fila_por_fila_except_all.csv
  	diagnosticos/salidas/v10_02_prueba_negativa.csv
  	diagnosticos/salidas/v10_03_ua_2016_todas_columnas_no_nulas.csv
  	diagnosticos/salidas/v9_00_prueba_metodo_lectura.csv
  	diagnosticos/salidas/v9_01_perfil_nulos_vacios_79cols_anio.csv
  	diagnosticos/salidas/v9_03_comparacion_valor_a_valor_resumen.csv
  	diagnosticos/salidas/v9_04_ausente_en_encabezados.csv
  	diagnosticos/salidas/v9_05_13_llaves_fusionadas_resumen.csv
  	diagnosticos/salidas/v9_06_13_llaves_fusionadas_por_modulo.csv
  	results/10_ingesta/

  nothing added to commit but untracked files present (use "git add" to track)
  ```
- **`HECHO`** `git log --oneline -n 1`: `50644fa`. Archivos `.duckdb` sin cambios (`ena_v2.duckdb`: `282,341,376` bytes, `2026-12-02 23:32:11`; `ENA_2015_2025.duckdb`: `175,910,912` bytes, `2026-11-22 22:21:33`). Los directorios temporales `diagnosticos/cache/tmp_duck_47` y `diagnosticos/cache/v10_stage_origen` se eliminaron limpiamente al terminar el script.

---

## 7. Checklist Final

- **Controles previos (`50644fa`, `git status`, `ena_raw = 6,091,850 × 79`):** `cumplido`
- **Tarea 1 — Comparación fila por fila (`EXCEPT ALL` en ambos sentidos, 79 cols × 10 años, independiente de `R/10_ingesta.R` y sin caché `v9` → `0` sobrantes origen y `0` sobrantes destino):** `cumplido`
- **Tarea 2 — Prueba negativa (intercambio entre 2 filas con mismas frecuencias marginales detectado por `EXCEPT ALL`: `2` y `2`):** `cumplido`
- **Tarea 3 — Inspección completa (1,679 columnas crudas) de las 2 UA de 2016 (`14-01-02-01715-00086` y `14-03-06-01446-00125`) con impacto en `P104`, `P1202` y `C09`:** `cumplido`
- **Anexo con código completo y sin recortes de `47_diag_fila_por_fila.R`, `46_diag_verificar_nulos.R` y `R/10_ingesta.R`:** `cumplido`
- **Restricciones de solo lectura (sin tocar `R/`, `config/`, `sql/`, `tests/`, `docs/`, `data/` ni archivos previos; `memory_limit='3GB'`, `temp_directory` en `diagnosticos/cache/`, `ena_v2.duckdb` `read_only=TRUE`; sin commits, sin instalar paquetes, sin Python):** `cumplido`

---

## 8. Anexo — Código Completo y Sin Recortes

### 8.1 diagnosticos/47_diag_fila_por_fila.R

<!-- lineas: 303 -->
`
# Tarea 4.2-F: Comparación fila por fila (EXCEPT ALL), prueba negativa e inspección UA 2016
# SOLO LECTURA. Independiente de R/10_ingesta.R y sin reutilizar caché v9.
# Solo R + DuckDB (memory_limit='3GB', temp_directory en diagnosticos/cache/, ena_v2 READ_ONLY).

t_global <- proc.time()[["elapsed"]]

# --- Rutas y parámetros (leídos directamente con yaml, sin R/10_ingesta.R) ---
raiz <- normalizePath(here::here(), winslash = "/", mustWork = TRUE)
cfg <- yaml::read_yaml(file.path(raiz, "config", "config.yml"))
cols_doc <- yaml::read_yaml(file.path(raiz, "config", "columnas_ingesta.yml"))

spec <- do.call(rbind, lapply(cols_doc$columnas, function(x) {
  data.frame(
    nombre = as.character(x$nombre),
    ausente_en = as.character(x$ausente_en),
    stringsAsFactors = FALSE
  )
}))
anios_estudio <- as.integer(unlist(cfg$anios$estudio))
anios_sql <- paste(anios_estudio, collapse = ", ")

ruta_1424 <- normalizePath(file.path(raiz, cfg$rutas$csv_crudos$ena_2014_2024), winslash = "/")
ruta_2025 <- normalizePath(file.path(raiz, cfg$rutas$csv_crudos$ena_2025), winslash = "/")
ruta_db <- normalizePath(file.path(raiz, cfg$rutas$duckdb), winslash = "/")

dir_sal <- file.path(raiz, "diagnosticos", "salidas")
dir_cache <- file.path(raiz, "diagnosticos", "cache")
dir_tmp_duck <- file.path(dir_cache, "tmp_duck_47")
dir_stage <- file.path(dir_cache, "v10_stage_origen")
dir.create(dir_sal, recursive = TRUE, showWarnings = FALSE)
dir.create(dir_tmp_duck, recursive = TRUE, showWarnings = FALSE)
unlink(dir_stage, recursive = TRUE)
dir.create(dir_stage, recursive = TRUE, showWarnings = FALSE)
on.exit(unlink(dir_tmp_duck, recursive = TRUE), add = TRUE)
on.exit(unlink(dir_stage, recursive = TRUE), add = TRUE)

esc_sql <- function(s) gsub("'", "''", gsub("\\", "/", s, fixed = TRUE), fixed = TRUE)

# --- Conexión DuckDB (memory_limit='3GB', temp_directory en cache, dst READ_ONLY)
con <- DBI::dbConnect(duckdb::duckdb(), dbdir = ":memory:")
on.exit(DBI::dbDisconnect(con, shutdown = TRUE), add = TRUE)
DBI::dbExecute(con, "SET memory_limit = '3GB';")
DBI::dbExecute(con, "SET threads = 1;")
DBI::dbExecute(con, "SET preserve_insertion_order = false;")
DBI::dbExecute(con, sprintf("SET temp_directory = '%s';", esc_sql(dir_tmp_duck)))
DBI::dbExecute(con, sprintf("ATTACH '%s' AS dst (READ_ONLY);", esc_sql(ruta_db)))

cat("=== CONFIGURACION DUCKDB Y CONTROL INICIAL ===\n")
print(DBI::dbGetQuery(
  con,
  paste0(
    "SELECT current_setting('memory_limit') AS memory_limit, ",
    "current_setting('threads') AS threads, ",
    "current_setting('temp_directory') AS temp_directory"
  )
), row.names = FALSE)

n_ena <- DBI::dbGetQuery(con, "SELECT COUNT(*) AS n FROM dst.ena_raw")$n[1L]
cols_ena <- DBI::dbGetQuery(con, "DESCRIBE dst.ena_raw")$column_name
cat(sprintf("Control ena_raw -> filas=%.0f | columnas=%d | orden_igual_yaml=%s\n",
            n_ena, length(cols_ena), identical(cols_ena, spec$nombre)))
if (!identical(as.numeric(n_ena), 6091850) || !identical(length(cols_ena), 79L)) {
  stop("CONTROL FALLIDO: ena_raw no tiene 6,091,850 filas y 79 columnas.", call. = FALSE)
}

# --- Función reutilizable de comparación EXCEPT ALL en ambos sentidos --------
comparar_except_all <- function(con, sql_orig, sql_dest, cols_lista, max_ej = 20L) {
  qcols <- paste(
    vapply(cols_lista, function(c) as.character(DBI::dbQuoteIdentifier(con, c)), character(1L)),
    collapse = ", "
  )
  q_od <- sprintf("SELECT %s FROM (%s) _o EXCEPT ALL SELECT %s FROM (%s) _d",
                  qcols, sql_orig, qcols, sql_dest)
  q_do <- sprintf("SELECT %s FROM (%s) _d EXCEPT ALL SELECT %s FROM (%s) _o",
                  qcols, sql_dest, qcols, sql_orig)

  n_o <- as.numeric(DBI::dbGetQuery(con, sprintf("SELECT COUNT(*) AS n FROM (%s) _x", sql_orig))$n)
  n_d <- as.numeric(DBI::dbGetQuery(con, sprintf("SELECT COUNT(*) AS n FROM (%s) _x", sql_dest))$n)
  sob_o <- as.numeric(DBI::dbGetQuery(con, sprintf("SELECT COUNT(*) AS n FROM (%s) _x", q_od))$n)
  sob_d <- as.numeric(DBI::dbGetQuery(con, sprintf("SELECT COUNT(*) AS n FROM (%s) _x", q_do))$n)

  ej_o <- if (sob_o > 0) DBI::dbGetQuery(con, sprintf("%s LIMIT %d", q_od, max_ej)) else NULL
  ej_d <- if (sob_d > 0) DBI::dbGetQuery(con, sprintf("%s LIMIT %d", q_do, max_ej)) else NULL
  list(n_orig = n_o, n_dest = n_d, sob_orig = sob_o, sob_dest = sob_d, ej_orig = ej_o, ej_dest = ej_d)
}

# ==============================================================================
# TAREA 2: PRUEBA NEGATIVA (intercambio de valor entre 2 filas, mismas frecuencias)
# ==============================================================================
cat("\n=== TAREA 2: PRUEBA NEGATIVA (intercambio entre 2 filas) ===\n")
df_a <- data.frame(
  ANIO = c(2015L, 2015L, 2015L, 2021L, 2021L, 2021L),
  UA = c("1", "2", "3", "1", "2", "3"),
  P208 = c("1", "2", "3", "1", "2", NA_character_),
  P212 = c("1", "4", "1", "2", "1", "3"),
  stringsAsFactors = FALSE
)
df_b <- df_a
# Intercambiar P208 entre fila 1 y fila 2 del mismo año 2015 (frecuencias marginales intactas)
df_b$P208[1L] <- df_a$P208[2L]
df_b$P208[2L] <- df_a$P208[1L]

duckdb::duckdb_register(con, "tmp_neg_a", df_a, overwrite = TRUE)
duckdb::duckdb_register(con, "tmp_neg_b", df_b, overwrite = TRUE)

# Confirmar que frecuencias por columna x año son idénticas (0 diffs)
cols_neg <- names(df_a)
freq_diffs <- sum(vapply(cols_neg, function(col) {
  qc <- as.character(DBI::dbQuoteIdentifier(con, col))
  DBI::dbGetQuery(con, sprintf(
    paste0(
      "WITH fa AS (SELECT ANIO, CAST(%s AS VARCHAR) AS v, COUNT(*) AS n FROM tmp_neg_a GROUP BY 1,2), ",
      "fb AS (SELECT ANIO, CAST(%s AS VARCHAR) AS v, COUNT(*) AS n FROM tmp_neg_b GROUP BY 1,2) ",
      "SELECT COUNT(*) AS d FROM fa FULL OUTER JOIN fb ON fa.ANIO=fb.ANIO AND fa.v IS NOT DISTINCT FROM fb.v ",
      "WHERE COALESCE(fa.n,0) != COALESCE(fb.n,0)"
    ), qc, qc
  ))$d[1L]
}, numeric(1L)))

res_neg <- comparar_except_all(con, "SELECT * FROM tmp_neg_a", "SELECT * FROM tmp_neg_b", cols_neg)
cat(sprintf(
  "Diferencias en frecuencias marginales por columna x anio: %.0f\n", freq_diffs
))
cat(sprintf(
  "EXCEPT ALL -> filas_A=%.0f | filas_B=%.0f | sobrantes_en_A=%.0f | sobrantes_en_B=%.0f\n",
  res_neg$n_orig, res_neg$n_dest, res_neg$sob_orig, res_neg$sob_dest
))
cat("Sobrantes en A (A EXCEPT ALL B):\n")
print(res_neg$ej_orig, row.names = FALSE)
cat("Sobrantes en B (B EXCEPT ALL A):\n")
print(res_neg$ej_dest, row.names = FALSE)

ej_neg_out <- rbind(
  cbind(sentido = "A_EXCEPT_ALL_B", res_neg$ej_orig),
  cbind(sentido = "B_EXCEPT_ALL_A", res_neg$ej_dest)
)
utils::write.csv(ej_neg_out, file.path(dir_sal, "v10_02_prueba_negativa.csv"), row.names = FALSE)
duckdb::duckdb_unregister(con, "tmp_neg_a")
duckdb::duckdb_unregister(con, "tmp_neg_b")

# ==============================================================================
# TAREA 1: COMPARACION FILA POR FILA (79 cols x 10 anios, independiente de 10_ingesta.R)
# ==============================================================================
cat("\n=== TAREA 1: FILA POR FILA DESDE CSV CRUDOS (SIN CACHE v9, SIN 10_ingesta.R) ===\n")

construir_select_indep <- function(con, spec_df, etiqueta, ruta_csv, es_gzip, anios_str) {
  exprs <- vapply(seq_len(nrow(spec_df)), function(i) {
    col <- spec_df$nombre[i]
    q <- as.character(DBI::dbQuoteIdentifier(con, col))
    if (identical(spec_df$ausente_en[i], etiqueta)) {
      return(sprintf("CAST(NULL AS VARCHAR) AS %s", q))
    }
    if (identical(col, "ANIO")) {
      return(sprintf("TRY_CAST(NULLIF(TRIM(%s), '') AS INTEGER) AS %s", q, q))
    }
    if (identical(col, "UA")) {
      return(sprintf(
        paste0(
          "CASE WHEN NULLIF(TRIM(%s), '') IS NULL THEN NULL ",
          "WHEN LTRIM(TRIM(%s), '0') = '' THEN '0' ",
          "ELSE LTRIM(TRIM(%s), '0') END AS %s"
        ), q, q, q, q
      ))
    }
    sprintf("NULLIF(TRIM(%s), '') AS %s", q, q)
  }, character(1L))
  comp <- if (es_gzip) ", compression = 'gzip'" else ""
  sprintf(
    paste0(
      "SELECT TRY_CAST(NULLIF(TRIM(\"ANIO\"), '') AS INTEGER) AS _part_anio, %s ",
      "FROM read_csv('%s', delim=',', quote='\"', escape='\"', header=true, all_varchar=true%s) ",
      "WHERE TRY_CAST(NULLIF(TRIM(\"ANIO\"), '') AS INTEGER) IN (%s)"
    ),
    paste(exprs, collapse = ", "),
    esc_sql(ruta_csv),
    comp,
    anios_str
  )
}

# Staging fresco por año directo desde los 2 CSV crudos (sin tocar ni leer v9_*)
t0_st <- proc.time()[["elapsed"]]
sql_csv_14 <- construir_select_indep(con, spec, "2014_2024", ruta_1424, FALSE, anios_sql)
sql_csv_25 <- construir_select_indep(con, spec, "2025", ruta_2025, TRUE, anios_sql)

DBI::dbExecute(con, sprintf(
  "COPY (%s) TO '%s' (FORMAT PARQUET, PARTITION_BY (_part_anio), COMPRESSION ZSTD, OVERWRITE_OR_IGNORE 1);",
  sql_csv_14, esc_sql(dir_stage)
))
t1_st14 <- proc.time()[["elapsed"]] - t0_st
cat(sprintf("Lectura independiente CSV 2014-2024 -> staging por anio: %.2f s\n", t1_st14))

t0_st25 <- proc.time()[["elapsed"]]
DBI::dbExecute(con, sprintf(
  "COPY (%s) TO '%s' (FORMAT PARQUET, PARTITION_BY (_part_anio), COMPRESSION ZSTD, OVERWRITE_OR_IGNORE 1);",
  sql_csv_25, esc_sql(dir_stage)
))
t1_st25 <- proc.time()[["elapsed"]] - t0_st25
cat(sprintf("Lectura independiente CSV 2025 GZIP -> staging por anio: %.2f s\n", t1_st25))

qcols_79 <- paste(
  vapply(spec$nombre, function(c) as.character(DBI::dbQuoteIdentifier(con, c)), character(1L)),
  collapse = ", "
)

res_anios <- list()
ejemplos_diff <- list()
for (an in anios_estudio) {
  t0_a <- proc.time()[["elapsed"]]
  patron_pq <- esc_sql(file.path(dir_stage, sprintf("_part_anio=%d", an), "*.parquet"))
  sql_o <- sprintf("SELECT %s FROM read_parquet('%s')", qcols_79, patron_pq)
  sql_d <- sprintf("SELECT %s FROM dst.ena_raw WHERE ANIO = %d", qcols_79, an)

  r <- comparar_except_all(con, sql_o, sql_d, spec$nombre, max_ej = 20L)
  seg <- proc.time()[["elapsed"]] - t0_a
  res_anios[[length(res_anios) + 1L]] <- data.frame(
    ANIO = an,
    filas_origen = r$n_orig,
    filas_destino = r$n_dest,
    sobrantes_origen = r$sob_orig,
    sobrantes_destino = r$sob_dest,
    segundos = round(seg, 2),
    stringsAsFactors = FALSE
  )
  if (!is.null(r$ej_orig)) {
    ejemplos_diff[[length(ejemplos_diff) + 1L]] <- cbind(sentido = "ORIGEN_EXCEPT_DESTINO", r$ej_orig)
  }
  if (!is.null(r$ej_dest)) {
    ejemplos_diff[[length(ejemplos_diff) + 1L]] <- cbind(sentido = "DESTINO_EXCEPT_ORIGEN", r$ej_dest)
  }
}

tab_fxf <- do.call(rbind, res_anios)
utils::write.csv(tab_fxf, file.path(dir_sal, "v10_01_fila_por_fila_except_all.csv"), row.names = FALSE)
print(tab_fxf, row.names = FALSE)
cat(sprintf(
  "TOTALES -> filas_origen=%.0f | filas_destino=%.0f | sobrantes_origen=%.0f | sobrantes_destino=%.0f\n",
  sum(tab_fxf$filas_origen), sum(tab_fxf$filas_destino),
  sum(tab_fxf$sobrantes_origen), sum(tab_fxf$sobrantes_destino)
))
if (length(ejemplos_diff) > 0L) {
  tab_ej <- utils::head(do.call(rbind, ejemplos_diff), 20L)
  utils::write.csv(tab_ej, file.path(dir_sal, "v10_01_ejemplos_diferencias.csv"), row.names = FALSE)
  print(tab_ej, row.names = FALSE)
}

# ==============================================================================
# TAREA 3: INSPECCION COMPLETA DE LAS 2 UA DE 2016 (TODAS LAS 1,679 COLS CRUDAS)
# ==============================================================================
cat("\n=== TAREA 3: UA 2016 (14-01-02-01715-00086 y 14-03-06-01446-00125) - TODAS LAS COLS CRUDAS ===\n")
t0_u <- proc.time()[["elapsed"]]
df_ua16 <- DBI::dbGetQuery(con, sprintf(
  paste0(
    "SELECT * FROM read_csv('%s', delim=',', quote='\"', escape='\"', header=true, all_varchar=true) ",
    "WHERE TRIM(\"ANIO\") = '2016' AND TRIM(\"CCDD\") = '14' AND (",
    "  (TRIM(\"CCPP\") = '01' AND TRIM(\"CCDI\") = '02' AND TRIM(\"CONGLOMERADO\") = '01715' AND TRIM(\"NSELUA\") = '00086') OR ",
    "  (TRIM(\"CCPP\") = '03' AND TRIM(\"CCDI\") = '06' AND TRIM(\"CONGLOMERADO\") = '01446' AND TRIM(\"NSELUA\") = '00125')",
    ")"
  ), esc_sql(ruta_1424)
))
cat(sprintf("Filas extraidas del CSV crudo (1679 cols) en %.2f s: %d\n",
            proc.time()[["elapsed"]] - t0_u, nrow(df_ua16)))

# Limpiar espacios y extraer solo las columnas no nulas por fila
limpiar_vec <- function(x) {
  y <- trimws(as.character(x))
  y[is.na(y) | y == ""] <- NA_character_
  y
}
df_clean <- as.data.frame(lapply(df_ua16, limpiar_vec), stringsAsFactors = FALSE, check.names = FALSE)
df_clean$llave_ua <- paste(
  df_clean$CCDD, df_clean$CCPP, df_clean$CCDI, df_clean$CONGLOMERADO, df_clean$NSELUA, sep = "-"
)
df_clean <- df_clean[order(df_clean$llave_ua, df_clean$UA), , drop = FALSE]
df_clean$fila_id <- seq_len(nrow(df_clean))

filas_largo <- list()
for (idx in seq_len(nrow(df_clean))) {
  fila <- df_clean[idx, , drop = FALSE]
  cols_orig <- setdiff(names(df_clean), c("llave_ua", "fila_id"))
  vals <- unlist(fila[1L, cols_orig], use.names = TRUE)
  no_nulas <- vals[!is.na(vals)]
  cat(sprintf("\n--- Fila #%d | Llave=%s | UA_orig='%s' | N_cols_no_nulas=%d ---\n",
              fila$fila_id, fila$llave_ua, fila$UA, length(no_nulas)))
  pares <- paste(sprintf("%s=%s", names(no_nulas), unname(no_nulas)), collapse = " | ")
  cat(pares, "\n")
  filas_largo[[idx]] <- data.frame(
    fila_id = fila$fila_id,
    llave_ua = fila$llave_ua,
    UA_orig = fila$UA,
    columna = names(no_nulas),
    valor = unname(no_nulas),
    stringsAsFactors = FALSE
  )
}
tab_ua16_largo <- do.call(rbind, filas_largo)
utils::write.csv(
  tab_ua16_largo,
  file.path(dir_sal, "v10_03_ua_2016_todas_columnas_no_nulas.csv"),
  row.names = FALSE
)

cat(sprintf("\n=== TAREA 4.2-F COMPLETADA EN %.2f s ===\n", proc.time()[["elapsed"]] - t_global))
`

### 8.2 diagnosticos/46_diag_verificar_nulos.R

<!-- lineas: 576 -->
`
# Tarea 4.2-E: Verificación exhaustiva de vacíos, nulos y valores de la ingesta (SOLO LECTURA)
# Solo R + DuckDB (memory_limit='3GB', ena_v2.duckdb con read_only=TRUE).
# Salidas: diagnosticos/salidas/v9_*.csv | Caché temporal: diagnosticos/cache/v9_*.parquet
# No modifica R/, config/, sql/, tests/, docs/, data/ ni ningún .duckdb.

source(here::here("R", "utils_io.R"))
source(here::here("R", "utils_validacion.R"))
source(here::here("R", "10_ingesta.R"))

t_inicio <- proc.time()[["elapsed"]]
cfg <- leer_config()
spec <- leer_columnas_ingesta()
anios_validos <- as.integer(unlist(cfg$anios$estudio))
anios_sql <- paste(anios_validos, collapse = ", ")

ruta_1424 <- ruta_proyecto(cfg$rutas$csv_crudos$ena_2014_2024)
ruta_2025 <- ruta_proyecto(cfg$rutas$csv_crudos$ena_2025)
ruta_db <- ruta_proyecto(cfg$rutas$duckdb)
dir_sal <- asegurar_directorio(ruta_proyecto("diagnosticos", "salidas"))
dir_cache <- asegurar_directorio(ruta_proyecto("diagnosticos", "cache"))

# DuckDB en memoria con memory_limit='3GB', threads=2 (y ena_v2.duckdb en READ_ONLY)
cfg_mem <- list(duckdb = list(memory_limit = "3GB", threads = 2L))
con <- interno_duckdb_memoria(cfg_mem)
on.exit(cerrar_duckdb(con), add = TRUE)
DBI::dbExecute(con, "SET preserve_insertion_order = false")
DBI::dbExecute(
  con,
  sprintf("ATTACH '%s' AS dst (READ_ONLY);", interno_escapar_sql(ruta_db))
)

cat("=== CONFIGURACION DUCKDB ===\n")
print(DBI::dbGetQuery(
  con,
  "SELECT current_setting('memory_limit') AS memory_limit, current_setting('threads') AS threads"
))

# ==============================================================================
# PUNTO 3: PRUEBA DEL METODO (CSV pequeño temporal)
# ==============================================================================
cat("\n=== PUNTO 3: PRUEBA DEL METODO (distincion vacio, \"\", espacios, \"NA\") ===\n")
tmp_dir <- tempfile("prueba_nulos_")
dir.create(tmp_dir, recursive = TRUE)
on.exit(unlink(tmp_dir, recursive = TRUE), add = TRUE)

csv_prueba <- file.path(tmp_dir, "prueba_vacios.csv")
pq_prueba <- file.path(tmp_dir, "prueba_vacios.parquet")
writeLines(
  c(
    "caso,val",
    "1_vacio_sin_comillas,",
    "2_comillas_vacias,\"\"",
    "3_espacios_sin_comillas,   ",
    "4_espacios_con_comillas,\"   \"",
    "5_texto_NA,\"NA\"",
    "6_texto_NULL,\"NULL\"",
    "7_texto_NaN,\"NaN\"",
    "8_texto_punto,\".\"",
    "9_valor_normal,\"10206,\""
  ),
  csv_prueba
)

p_csv_sql <- interno_escapar_sql(csv_prueba)
p_pq_sql <- interno_escapar_sql(pq_prueba)

# Modo A: nullstr='__NUNCA_NULO__', allow_quoted_nulls=false (nada se vuelve NULL solo)
res_modo_a <- DBI::dbGetQuery(con, sprintf(
  paste0(
    "SELECT caso, val IS NULL AS es_null, val = '' AS es_vacio, ",
    "(val IS NOT NULL AND val != '' AND TRIM(val) = '') AS es_solo_espacios, ",
    "LENGTH(val) AS largo, COALESCE(val, '<SQL_NULL>') AS repr ",
    "FROM read_csv('%s', delim=',', quote='\"', escape='\"', header=true, ",
    "all_varchar=true, nullstr='__NUNCA_NULO__', allow_quoted_nulls=false) ORDER BY caso"
  ), p_csv_sql
))
cat("\nModo A (nullstr='__NUNCA_NULO__', allow_quoted_nulls=false -> vacios NO se vuelven NULL):\n")
print(res_modo_a, row.names = FALSE, right = FALSE)

# Modo B: nullstr='', allow_quoted_nulls=false (distingue ,, como NULL vs "" como '')
res_modo_b <- DBI::dbGetQuery(con, sprintf(
  paste0(
    "SELECT caso, val IS NULL AS es_null, val = '' AS es_vacio, ",
    "(val IS NOT NULL AND val != '' AND TRIM(val) = '') AS es_solo_espacios, ",
    "LENGTH(val) AS largo, COALESCE(val, '<SQL_NULL>') AS repr ",
    "FROM read_csv('%s', delim=',', quote='\"', escape='\"', header=true, ",
    "all_varchar=true, nullstr='', allow_quoted_nulls=false) ORDER BY caso"
  ), p_csv_sql
))
cat("\nModo B (nullstr='', allow_quoted_nulls=false -> distingue ,, [NULL] vs \"\" [''] vs espacios vs \"NA\"):\n")
print(res_modo_b, row.names = FALSE, right = FALSE)

# Verificar que el caché Parquet preserva intacto el Modo B
DBI::dbExecute(con, sprintf(
  paste0(
    "COPY (SELECT caso, val FROM read_csv('%s', delim=',', quote='\"', escape='\"', ",
    "header=true, all_varchar=true, nullstr='', allow_quoted_nulls=false)) ",
    "TO '%s' (FORMAT PARQUET, COMPRESSION ZSTD)"
  ), p_csv_sql, p_pq_sql
))
res_pq <- DBI::dbGetQuery(con, sprintf(
  paste0(
    "SELECT caso, val IS NULL AS es_null, val = '' AS es_vacio, ",
    "(val IS NOT NULL AND val != '' AND TRIM(val) = '') AS es_solo_espacios, ",
    "LENGTH(val) AS largo, COALESCE(val, '<SQL_NULL>') AS repr ",
    "FROM read_parquet('%s') ORDER BY caso"
  ), p_pq_sql
))
cat(sprintf("Round-trip Parquet preserva Modo B identico: %s\n", identical(res_modo_b, res_pq)))

ruta_v9_00 <- file.path(dir_sal, "v9_00_prueba_metodo_lectura.csv")
res_modo_a$modo <- "A_nullstr_centinela"
res_modo_b$modo <- "B_nullstr_vacio_sin_comillas"
utils::write.csv(rbind(res_modo_a, res_modo_b), ruta_v9_00, row.names = FALSE)

# ==============================================================================
# CACHE COLUMNAR CRUDO SIN TRANSFORMACIONES (1 pasada por CSV -> diagnosticos/cache/)
# Usa Modo B (nullstr='', allow_quoted_nulls=false):
#   - vacío sin comillas ,,  -> SQL NULL (etiquetado 'vacio_sin_comillas')
#   - comillas vacías ""     -> ''       (etiquetado 'comillas_vacias')
#   - solo espacios          -> '   '    (TRIM(x)='' y x!='')
#   - textos NA/NULL/NaN/.   -> literal
#   - ausente en CSV         -> columna no proyectada (controlado por _fuente)
# ==============================================================================
pq_1424 <- file.path(dir_cache, "v9_csv_crudo_1424.parquet")
pq_2025 <- file.path(dir_cache, "v9_csv_crudo_2025.parquet")

crear_cache_crudo <- function(con, ruta_csv, etiqueta, spec_cols, anios_str, ruta_pq) {
  t0 <- proc.time()[["elapsed"]]
  comp <- if (es_archivo_gzip(ruta_csv)) ", compression = 'gzip'" else ""
  sel <- vapply(seq_len(nrow(spec_cols)), function(i) {
    col <- spec_cols$nombre[i]
    q <- as.character(DBI::dbQuoteIdentifier(con, col))
    if (identical(spec_cols$ausente_en[i], etiqueta)) {
      sprintf("CAST(NULL AS VARCHAR) AS %s", q)
    } else {
      q
    }
  }, character(1L))
  sql <- sprintf(
    paste0(
      "COPY (\n",
      "  SELECT '%s' AS _fuente, TRY_CAST(NULLIF(TRIM(\"ANIO\"), '') AS INTEGER) AS _anio_int,\n",
      "         %s\n",
      "  FROM read_csv('%s', delim=',', quote='\"', escape='\"', header=true,\n",
      "                all_varchar=true, nullstr='', allow_quoted_nulls=false%s)\n",
      "  WHERE TRY_CAST(NULLIF(TRIM(\"ANIO\"), '') AS INTEGER) IN (%s)\n",
      ") TO '%s' (FORMAT PARQUET, COMPRESSION ZSTD, ROW_GROUP_SIZE 100000);"
    ),
    etiqueta,
    paste(sel, collapse = ", "),
    interno_escapar_sql(ruta_csv),
    comp,
    anios_str,
    interno_escapar_sql(ruta_pq)
  )
  DBI::dbExecute(con, sql)
  proc.time()[["elapsed"]] - t0
}

cat("\n=== CREANDO CACHE CRUDO SIN TRANSFORMACIONES (1 PASADA POR CSV) ===\n")
t_c14 <- crear_cache_crudo(con, ruta_1424, "2014_2024", spec, anios_sql, pq_1424)
cat(sprintf("Cache 2014-2024 listo en %.2f s (%.1f MB)\n", t_c14, file.info(pq_1424)$size / 1e6))
t_c25 <- crear_cache_crudo(con, ruta_2025, "2025", spec, anios_sql, pq_2025)
cat(sprintf("Cache 2025 GZIP listo en %.2f s (%.1f MB)\n", t_c25, file.info(pq_2025)$size / 1e6))

DBI::dbExecute(con, sprintf(
  "CREATE OR REPLACE TEMP VIEW v_src AS SELECT * FROM read_parquet(['%s', '%s']);",
  interno_escapar_sql(pq_1424), interno_escapar_sql(pq_2025)
))

# Verificar filas totales en origen cacheado vs destino ena_raw
n_src <- DBI::dbGetQuery(con, "SELECT COUNT(*) AS n FROM v_src")$n
n_dst <- DBI::dbGetQuery(con, "SELECT COUNT(*) AS n FROM dst.ena_raw")$n
cat(sprintf("Verificacion filas totales -> origen=%0.f | destino=%0.f | diff=%0.f\n",
            n_src, n_dst, n_dst - n_src))

# ==============================================================================
# PUNTO 2A: CONTEO DE VACIOS, NULL, ESPACIOS, TEXTOS NA/NULL/NaN/. Y LLENOS
# ==============================================================================
cat("\n=== PUNTO 2A: PERFIL DE NULOS/VACIOS/ESPACIOS/TEXTOS NA (79 cols x 10 anios) ===\n")
t0_2a <- proc.time()[["elapsed"]]

perfil_columna <- function(con, col, ausente_en) {
  q <- as.character(DBI::dbQuoteIdentifier(con, col))
  # En origen (Modo B: NULL = vacío sin comillas o columna ausente; '' = comillas vacías "")
  # Nota: si ausente_en != '' marcamos esas filas en n_ausente_col y las excluimos de vacio_sin_comillas
  cond_aus <- if (nzchar(ausente_en)) {
    sprintf("_fuente = '%s'", ausente_en)
  } else {
    "FALSE"
  }
  sql_o <- sprintf(
    paste0(
      "SELECT _anio_int AS ANIO, COUNT(*) AS n_total,\n",
      "  SUM(CASE WHEN %s THEN 1 ELSE 0 END) AS orig_ausente_col,\n",
      "  SUM(CASE WHEN NOT (%s) AND %s IS NULL THEN 1 ELSE 0 END) AS orig_vacio_sin_comillas,\n",
      "  SUM(CASE WHEN %s = '' THEN 1 ELSE 0 END) AS orig_comillas_vacias,\n",
      "  SUM(CASE WHEN %s IS NOT NULL AND %s != '' AND TRIM(%s) = '' THEN 1 ELSE 0 END) AS orig_solo_espacios,\n",
      "  SUM(CASE WHEN UPPER(TRIM(%s)) IN ('NA','N/A','NULL','NAN','.') THEN 1 ELSE 0 END) AS orig_textos_na,\n",
      "  SUM(CASE WHEN %s IS NOT NULL AND TRIM(%s) != '' AND UPPER(TRIM(%s)) NOT IN ('NA','N/A','NULL','NAN','.') THEN 1 ELSE 0 END) AS orig_llenos\n",
      "FROM v_src GROUP BY 1 ORDER BY 1"
    ),
    cond_aus, cond_aus, q, q, q, q, q, q, q, q, q
  )
  o <- DBI::dbGetQuery(con, sql_o)

  # En destino (ena_raw): ANIO es INTEGER; resto VARCHAR
  col_txt <- if (identical(col, "ANIO")) sprintf("CAST(%s AS VARCHAR)", q) else q
  sql_d <- sprintf(
    paste0(
      "SELECT ANIO, COUNT(*) AS dst_total,\n",
      "  SUM(CASE WHEN %s IS NULL THEN 1 ELSE 0 END) AS dst_null,\n",
      "  SUM(CASE WHEN %s = '' THEN 1 ELSE 0 END) AS dst_vacio,\n",
      "  SUM(CASE WHEN %s IS NOT NULL AND %s != '' AND TRIM(%s) = '' THEN 1 ELSE 0 END) AS dst_solo_espacios,\n",
      "  SUM(CASE WHEN UPPER(TRIM(%s)) IN ('NA','N/A','NULL','NAN','.') THEN 1 ELSE 0 END) AS dst_textos_na,\n",
      "  SUM(CASE WHEN %s IS NOT NULL AND TRIM(%s) != '' AND UPPER(TRIM(%s)) NOT IN ('NA','N/A','NULL','NAN','.') THEN 1 ELSE 0 END) AS dst_llenos\n",
      "FROM dst.ena_raw GROUP BY 1 ORDER BY 1"
    ),
    q, col_txt, col_txt, col_txt, col_txt, col_txt, col_txt, col_txt, col_txt
  )
  d <- DBI::dbGetQuery(con, sql_d)
  m <- merge(o, d, by = "ANIO", sort = TRUE)
  m$columna <- col
  m$ausente_en <- ausente_en
  m$check_null_match <- (m$orig_ausente_col + m$orig_vacio_sin_comillas +
                           m$orig_comillas_vacias + m$orig_solo_espacios) - m$dst_null
  m$check_textos_na_diff <- m$dst_textos_na - m$orig_textos_na
  m$check_llenos_diff <- m$dst_llenos - m$orig_llenos
  m[, c(
    "columna", "ausente_en", "ANIO", "n_total",
    "orig_ausente_col", "orig_vacio_sin_comillas", "orig_comillas_vacias",
    "orig_solo_espacios", "orig_textos_na", "orig_llenos",
    "dst_total", "dst_null", "dst_vacio", "dst_solo_espacios",
    "dst_textos_na", "dst_llenos",
    "check_null_match", "check_textos_na_diff", "check_llenos_diff"
  )]
}

perfiles_list <- lapply(seq_len(nrow(spec)), function(i) {
  perfil_columna(con, spec$nombre[i], spec$ausente_en[i])
})
tab_perfiles <- do.call(rbind, perfiles_list)
ruta_v9_01 <- file.path(dir_sal, "v9_01_perfil_nulos_vacios_79cols_anio.csv")
utils::write.csv(tab_perfiles, ruta_v9_01, row.names = FALSE)

cat(sprintf("Tiempo Punto 2A: %.2f s | Filas perfil: %d\n",
            proc.time()[["elapsed"]] - t0_2a, nrow(tab_perfiles)))
cat(sprintf(
  paste0(
    "Totales globales (79 cols x 6,091,850 filas = %.0f celdas):\n",
    "  orig_ausente_col        = %.0f\n",
    "  orig_vacio_sin_comillas = %.0f\n",
    "  orig_comillas_vacias    = %.0f\n",
    "  orig_solo_espacios      = %.0f\n",
    "  orig_textos_na          = %.0f\n",
    "  orig_llenos             = %.0f\n",
    "  dst_null                = %.0f\n",
    "  dst_vacio ('')          = %.0f\n",
    "  dst_solo_espacios       = %.0f\n",
    "  dst_textos_na           = %.0f\n",
    "  dst_llenos              = %.0f\n",
    "  Celdas con check_null_match != 0    : %d\n",
    "  Celdas con check_textos_na_diff != 0: %d\n",
    "  Celdas con check_llenos_diff != 0   : %d\n"
  ),
  sum(as.numeric(tab_perfiles$n_total)),
  sum(as.numeric(tab_perfiles$orig_ausente_col)),
  sum(as.numeric(tab_perfiles$orig_vacio_sin_comillas)),
  sum(as.numeric(tab_perfiles$orig_comillas_vacias)),
  sum(as.numeric(tab_perfiles$orig_solo_espacios)),
  sum(as.numeric(tab_perfiles$orig_textos_na)),
  sum(as.numeric(tab_perfiles$orig_llenos)),
  sum(as.numeric(tab_perfiles$dst_null)),
  sum(as.numeric(tab_perfiles$dst_vacio)),
  sum(as.numeric(tab_perfiles$dst_solo_espacios)),
  sum(as.numeric(tab_perfiles$dst_textos_na)),
  sum(as.numeric(tab_perfiles$dst_llenos)),
  sum(tab_perfiles$check_null_match != 0),
  sum(tab_perfiles$check_textos_na_diff != 0),
  sum(tab_perfiles$check_llenos_diff != 0)
))

# Reportar exactamente dónde aparecen textos tipo NA/NULL/NaN/. (si hay > 0)
con_textos_na <- tab_perfiles[tab_perfiles$orig_textos_na > 0 | tab_perfiles$dst_textos_na > 0, ]
cat(sprintf("\nCombinaciones (columna, ANIO) con textos tipo NA/NULL/NaN/.: %d\n", nrow(con_textos_na)))
if (nrow(con_textos_na) > 0L) {
  print(con_textos_na[, c("columna", "ANIO", "orig_textos_na", "dst_textos_na")], row.names = FALSE)
  # Desglose de qué texto literal apareció en cada columna
  cols_na_txt <- unique(con_textos_na$columna)
  det_na <- lapply(cols_na_txt, function(col) {
    q <- as.character(DBI::dbQuoteIdentifier(con, col))
    df <- DBI::dbGetQuery(con, sprintf(
      paste0(
        "SELECT '%s' AS columna, _anio_int AS ANIO, %s AS texto_literal, COUNT(*) AS n_filas ",
        "FROM v_src WHERE UPPER(TRIM(%s)) IN ('NA','N/A','NULL','NAN','.') ",
        "GROUP BY 2, 3 ORDER BY 2, 4 DESC"
      ), col, q, q
    ))
    df
  })
  tab_textos_na <- do.call(rbind, det_na)
  ruta_v9_02 <- file.path(dir_sal, "v9_02_detalle_textos_na_literales.csv")
  utils::write.csv(tab_textos_na, ruta_v9_02, row.names = FALSE)
  cat("\nDetalle literal de textos NA/NULL/NaN/.:\n")
  print(utils::head(tab_textos_na, 30L), row.names = FALSE, right = FALSE)
}

# ==============================================================================
# PUNTO 2B: COMPARACION VALOR POR VALOR (frecuencia exacta por columna x anio)
# ==============================================================================
cat("\n=== PUNTO 2B: COMPARACION VALOR POR VALOR (79 columnas x 10 anios) ===\n")
t0_2b <- proc.time()[["elapsed"]]

comparar_valor_a_valor <- function(con, col, ausente_en) {
  q <- as.character(DBI::dbQuoteIdentifier(con, col))
  expr_orig <- if (identical(col, "ANIO")) {
    sprintf("CAST(TRY_CAST(NULLIF(TRIM(%s), '') AS INTEGER) AS VARCHAR)", q)
  } else if (identical(col, "UA")) {
    sprintf(
      paste0(
        "CASE WHEN NULLIF(TRIM(%s), '') IS NULL THEN NULL ",
        "WHEN LTRIM(TRIM(%s), '0') = '' THEN '0' ",
        "ELSE LTRIM(TRIM(%s), '0') END"
      ), q, q, q
    )
  } else {
    sprintf("NULLIF(TRIM(%s), '')", q)
  }
  expr_dst <- if (identical(col, "ANIO")) sprintf("CAST(%s AS VARCHAR)", q) else q

  sql <- sprintf(
    paste0(
      "WITH o AS (\n",
      "  SELECT _anio_int AS ANIO, %s AS val, COUNT(*) AS n_orig\n",
      "  FROM v_src GROUP BY 1, 2\n",
      "), d AS (\n",
      "  SELECT ANIO, %s AS val, COUNT(*) AS n_dst\n",
      "  FROM dst.ena_raw GROUP BY 1, 2\n",
      "), j AS (\n",
      "  SELECT COALESCE(o.ANIO, d.ANIO) AS ANIO,\n",
      "         COALESCE(o.val, d.val) AS val,\n",
      "         (o.val IS NULL AND d.val IS NULL) AS es_null,\n",
      "         COALESCE(o.n_orig, 0) AS n_orig,\n",
      "         COALESCE(d.n_dst, 0) AS n_dst\n",
      "  FROM o FULL OUTER JOIN d\n",
      "    ON o.ANIO = d.ANIO AND o.val IS NOT DISTINCT FROM d.val\n",
      ")\n",
      "SELECT\n",
      "  COUNT(*) AS n_pares_distintos,\n",
      "  SUM(CASE WHEN n_orig != n_dst THEN 1 ELSE 0 END) AS n_diffs\n",
      "FROM j;"
    ),
    expr_orig, expr_dst
  )
  st <- DBI::dbGetQuery(con, sql)
  diffs_df <- NULL
  if (st$n_diffs[1L] > 0) {
    sql_diff <- sprintf(
      paste0(
        "WITH o AS (SELECT _anio_int AS ANIO, %s AS val, COUNT(*) AS n_orig FROM v_src GROUP BY 1, 2),\n",
        "d AS (SELECT ANIO, %s AS val, COUNT(*) AS n_dst FROM dst.ena_raw GROUP BY 1, 2)\n",
        "SELECT '%s' AS columna, COALESCE(o.ANIO, d.ANIO) AS ANIO,\n",
        "       COALESCE(o.val, d.val, '<SQL_NULL>') AS val,\n",
        "       COALESCE(o.n_orig, 0) AS n_orig, COALESCE(d.n_dst, 0) AS n_dst\n",
        "FROM o FULL OUTER JOIN d ON o.ANIO = d.ANIO AND o.val IS NOT DISTINCT FROM d.val\n",
        "WHERE COALESCE(o.n_orig, 0) != COALESCE(d.n_dst, 0)\n",
        "ORDER BY 2, 3 LIMIT 100;"
      ), expr_orig, expr_dst, col
    )
    diffs_df <- DBI::dbGetQuery(con, sql_diff)
  }
  list(
    resumen = tibble::tibble(
      columna = col,
      n_pares_anio_valor = as.numeric(st$n_pares_distintos[1L]),
      n_diferencias = as.numeric(st$n_diffs[1L])
    ),
    diffs = diffs_df
  )
}

res_v2v <- lapply(seq_len(nrow(spec)), function(i) {
  comparar_valor_a_valor(con, spec$nombre[i], spec$ausente_en[i])
})
tab_v2v <- do.call(rbind, lapply(res_v2v, `[[`, "resumen"))
diffs_v2v_list <- Filter(Negate(is.null), lapply(res_v2v, `[[`, "diffs"))
diffs_v2v <- if (length(diffs_v2v_list) > 0L) do.call(rbind, diffs_v2v_list) else tibble::tibble()

ruta_v9_03 <- file.path(dir_sal, "v9_03_comparacion_valor_a_valor_resumen.csv")
utils::write.csv(tab_v2v, ruta_v9_03, row.names = FALSE)
if (nrow(diffs_v2v) > 0L) {
  utils::write.csv(diffs_v2v, file.path(dir_sal, "v9_03_diferencias_valor_a_valor.csv"), row.names = FALSE)
}

cat(sprintf(
  "Tiempo Punto 2B: %.2f s | Columnas: %d | Total pares (ANIO, valor) distintos comparados: %.0f | Diferencias totales: %.0f\n",
  proc.time()[["elapsed"]] - t0_2b,
  nrow(tab_v2v),
  sum(tab_v2v$n_pares_anio_valor),
  sum(tab_v2v$n_diferencias)
))
if (nrow(diffs_v2v) > 0L) {
  print(as.data.frame(diffs_v2v), row.names = FALSE)
}

# ==============================================================================
# PUNTO 2C: CONFIRMACION DE COLUMNAS AUSENTES CON ENCABEZADOS REALES
# ==============================================================================
cat("\n=== PUNTO 2C: CONFIRMACION ENCABEZADOS PARA COLUMNAS ausente_en ===\n")
hdr_14 <- leer_encabezado_csv(ruta_1424)
hdr_25 <- leer_encabezado_csv(ruta_2025)
spec_aus <- spec[nzchar(spec$ausente_en), , drop = FALSE]
tab_aus <- tibble::tibble(
  columna = spec_aus$nombre,
  ausente_en = spec_aus$ausente_en,
  existe_exacto = mapply(function(c, e) c %in% (if (e == "2025") hdr_25 else hdr_14),
                         spec_aus$nombre, spec_aus$ausente_en),
  existe_ci = mapply(function(c, e) toupper(c) %in% toupper(if (e == "2025") hdr_25 else hdr_14),
                     spec_aus$nombre, spec_aus$ausente_en)
)
ruta_v9_04 <- file.path(dir_sal, "v9_04_ausente_en_encabezados.csv")
utils::write.csv(tab_aus, ruta_v9_04, row.names = FALSE)
cat(sprintf("Columnas ausente_en verificadas: %d | Presentes inesperadas: %d\n",
            nrow(tab_aus), sum(tab_aus$existe_exacto | tab_aus$existe_ci)))

# ==============================================================================
# PUNTO 2D: LAS 13 LLAVES UA FUSIONADAS — MODULOS, FILAS Y TITULARES DUPLICADOS
# ==============================================================================
cat("\n=== PUNTO 2D: AUDITORIA DETALLADA DE LAS 13 LLAVES UA FUSIONADAS ===\n")
DBI::dbExecute(con, paste0(
  "CREATE OR REPLACE TEMP TABLE tmp_ua_llaves AS\n",
  "SELECT\n",
  "  _anio_int AS ANIO,\n",
  "  COALESCE(NULLIF(TRIM(CCDD), ''), '<NA>') AS CCDD,\n",
  "  COALESCE(NULLIF(TRIM(CCPP), ''), '<NA>') AS CCPP,\n",
  "  COALESCE(NULLIF(TRIM(CCDI), ''), '<NA>') AS CCDI,\n",
  "  COALESCE(NULLIF(TRIM(CONGLOMERADO), ''), '<NA>') AS CONGLOMERADO,\n",
  "  COALESCE(NULLIF(TRIM(NSEGM), ''), '<NA>') AS NSEGM,\n",
  "  COALESCE(NULLIF(TRIM(NSELUA), ''), '<NA>') AS NSELUA,\n",
  "  COALESCE(NULLIF(TRIM(ID_PROD), ''), '<NA>') AS ID_PROD,\n",
  "  COALESCE(NULLIF(TRIM(UA), ''), '<NA>') AS ua_orig,\n",
  "  CASE WHEN NULLIF(TRIM(UA), '') IS NULL THEN '<NA>'\n",
  "       WHEN LTRIM(TRIM(UA), '0') = '' THEN '0'\n",
  "       ELSE LTRIM(TRIM(UA), '0') END AS ua_norm\n",
  "FROM v_src\n",
  "GROUP BY 1,2,3,4,5,6,7,8,9,10;"
))

DBI::dbExecute(con, paste0(
  "CREATE OR REPLACE TEMP TABLE tmp_13_fusiones AS\n",
  "SELECT ANIO, CCDD, CCPP, CCDI, CONGLOMERADO, NSEGM, NSELUA, ID_PROD, ua_norm,\n",
  "       COUNT(*) AS n_variantes_ua,\n",
  "       STRING_AGG(ua_orig, ' | ' ORDER BY ua_orig) AS variantes_ua\n",
  "FROM tmp_ua_llaves\n",
  "GROUP BY 1,2,3,4,5,6,7,8,9\n",
  "HAVING COUNT(*) >= 2\n",
  "ORDER BY 1,2,3,4,5,7,9;"
))

fus_13 <- DBI::dbGetQuery(con, "SELECT * FROM tmp_13_fusiones")
cat(sprintf("Total llaves fusionadas encontradas: %d\n", nrow(fus_13)))

# Extraer todas las filas de esas 13 llaves y clasificar módulo + titulares + duplicados exactos
cols_no_ua <- setdiff(spec$nombre, "UA")
cols_hash <- paste(
  vapply(cols_no_ua, function(c) {
    sprintf("COALESCE(NULLIF(TRIM(CAST(s.%s AS VARCHAR)), ''), '<N>')",
            as.character(DBI::dbQuoteIdentifier(con, c)))
  }, character(1L)),
  collapse = " || '|' || "
)

sql_det_fus <- sprintf(paste0(
  "WITH filas AS (\n",
  "  SELECT f.ANIO, f.CCDD, f.CCPP, f.CCDI, f.CONGLOMERADO, f.NSELUA, f.ua_norm,\n",
  "         COALESCE(NULLIF(TRIM(s.UA), ''), '<NA>') AS ua_orig,\n",
  "         NULLIF(TRIM(s.MODULO_ORIGEN), '') AS mod_orig,\n",
  "         CASE\n",
  "           WHEN NULLIF(TRIM(s.MODULO_ORIGEN), '') IS NOT NULL THEN NULLIF(TRIM(s.MODULO_ORIGEN), '')\n",
  "           WHEN NULLIF(TRIM(s.P204_TIPO), '') IS NOT NULL THEN 'CAP200AB'\n",
  "           WHEN NULLIF(TRIM(s.P234_COD), '') IS NOT NULL OR NULLIF(TRIM(s.P236), '') IS NOT NULL THEN 'CAP200E'\n",
  "           WHEN NULLIF(TRIM(s.P1102), '') IS NOT NULL THEN 'CAP1100'\n",
  "           WHEN NULLIF(TRIM(s.P1201), '') IS NOT NULL OR NULLIF(TRIM(s.P1202_ENT), '') IS NOT NULL OR NULLIF(TRIM(s.P1206_SUP_1), '') IS NOT NULL THEN 'CAP1200'\n",
  "           WHEN NULLIF(TRIM(s.P104_SUP_ha), '') IS NOT NULL OR NULLIF(TRIM(s.P104_SUP_1), '') IS NOT NULL OR NULLIF(TRIM(s.P103), '') IS NOT NULL OR NULLIF(TRIM(s.P110_1), '') IS NOT NULL THEN 'CAP100'\n",
  "           WHEN NULLIF(TRIM(s.P301A_3), '') IS NOT NULL OR NULLIF(TRIM(s.P701), '') IS NOT NULL OR NULLIF(TRIM(s.P801), '') IS NOT NULL OR NULLIF(TRIM(s.P901), '') IS NOT NULL OR NULLIF(TRIM(s.P1001A_TOTAL), '') IS NOT NULL THEN 'CAP300_1000'\n",
  "           ELSE 'OTRO_MODULO'\n",
  "         END AS modulo_inferido,\n",
  "         CASE WHEN NULLIF(TRIM(s.P1102), '') = '1' THEN 1 ELSE 0 END AS es_titular,\n",
  "         NULLIF(TRIM(s.RESFIN), '') AS RESFIN,\n",
  "         NULLIF(TRIM(s.CODIGO), '') AS CODIGO,\n",
  "         MD5(%s) AS firma_fila_sin_ua\n",
  "  FROM v_src s\n",
  "  INNER JOIN tmp_13_fusiones f\n",
  "    ON s._anio_int = f.ANIO\n",
  "   AND COALESCE(NULLIF(TRIM(s.CCDD), ''), '<NA>') = f.CCDD\n",
  "   AND COALESCE(NULLIF(TRIM(s.CCPP), ''), '<NA>') = f.CCPP\n",
  "   AND COALESCE(NULLIF(TRIM(s.CCDI), ''), '<NA>') = f.CCDI\n",
  "   AND COALESCE(NULLIF(TRIM(s.CONGLOMERADO), ''), '<NA>') = f.CONGLOMERADO\n",
  "   AND COALESCE(NULLIF(TRIM(s.NSEGM), ''), '<NA>') = f.NSEGM\n",
  "   AND COALESCE(NULLIF(TRIM(s.NSELUA), ''), '<NA>') = f.NSELUA\n",
  "   AND COALESCE(NULLIF(TRIM(s.ID_PROD), ''), '<NA>') = f.ID_PROD\n",
  "   AND (CASE WHEN NULLIF(TRIM(s.UA), '') IS NULL THEN '<NA>'\n",
  "             WHEN LTRIM(TRIM(s.UA), '0') = '' THEN '0'\n",
  "             ELSE LTRIM(TRIM(s.UA), '0') END) = f.ua_norm\n",
  ")\n",
  "SELECT ANIO, CCDD, CCPP, CCDI, CONGLOMERADO, NSELUA, ua_norm, ua_orig,\n",
  "       modulo_inferido, COUNT(*) AS n_filas,\n",
  "       SUM(es_titular) AS n_titulares,\n",
  "       COUNT(*) - COUNT(DISTINCT firma_fila_sin_ua) AS dup_internos_misma_var\n",
  "FROM filas\n",
  "GROUP BY 1,2,3,4,5,6,7,8,9\n",
  "ORDER BY 1,2,3,4,5,6,7,8,9;"
), cols_hash)
det_fus_mod <- DBI::dbGetQuery(con, sql_det_fus)

# Resumen por llave fusionada: titulares totales, módulos repetidos entre variantes, filas duplicadas entre variantes
sql_res_fus <- sprintf(paste0(
  "WITH filas AS (\n",
  "  SELECT f.ANIO, f.CCDD, f.CCPP, f.CCDI, f.CONGLOMERADO, f.NSELUA, f.ua_norm,\n",
  "         COALESCE(NULLIF(TRIM(s.UA), ''), '<NA>') AS ua_orig,\n",
  "         CASE\n",
  "           WHEN NULLIF(TRIM(s.P204_TIPO), '') IS NOT NULL THEN 'CAP200AB'\n",
  "           WHEN NULLIF(TRIM(s.P234_COD), '') IS NOT NULL OR NULLIF(TRIM(s.P236), '') IS NOT NULL THEN 'CAP200E'\n",
  "           WHEN NULLIF(TRIM(s.P1102), '') IS NOT NULL THEN 'CAP1100'\n",
  "           WHEN NULLIF(TRIM(s.P1201), '') IS NOT NULL OR NULLIF(TRIM(s.P1202_ENT), '') IS NOT NULL OR NULLIF(TRIM(s.P1206_SUP_1), '') IS NOT NULL THEN 'CAP1200'\n",
  "           WHEN NULLIF(TRIM(s.P104_SUP_ha), '') IS NOT NULL OR NULLIF(TRIM(s.P104_SUP_1), '') IS NOT NULL OR NULLIF(TRIM(s.P103), '') IS NOT NULL OR NULLIF(TRIM(s.P110_1), '') IS NOT NULL THEN 'CAP100'\n",
  "           WHEN NULLIF(TRIM(s.P301A_3), '') IS NOT NULL OR NULLIF(TRIM(s.P701), '') IS NOT NULL OR NULLIF(TRIM(s.P801), '') IS NOT NULL OR NULLIF(TRIM(s.P901), '') IS NOT NULL OR NULLIF(TRIM(s.P1001A_TOTAL), '') IS NOT NULL THEN 'CAP300_1000'\n",
  "           ELSE 'OTRO_MODULO'\n",
  "         END AS modulo_inferido,\n",
  "         CASE WHEN NULLIF(TRIM(s.P1102), '') = '1' THEN 1 ELSE 0 END AS es_titular,\n",
  "         MD5(%s) AS firma_fila_sin_ua\n",
  "  FROM v_src s\n",
  "  INNER JOIN tmp_13_fusiones f\n",
  "    ON s._anio_int = f.ANIO\n",
  "   AND COALESCE(NULLIF(TRIM(s.CCDD), ''), '<NA>') = f.CCDD\n",
  "   AND COALESCE(NULLIF(TRIM(s.CCPP), ''), '<NA>') = f.CCPP\n",
  "   AND COALESCE(NULLIF(TRIM(s.CCDI), ''), '<NA>') = f.CCDI\n",
  "   AND COALESCE(NULLIF(TRIM(s.CONGLOMERADO), ''), '<NA>') = f.CONGLOMERADO\n",
  "   AND COALESCE(NULLIF(TRIM(s.NSEGM), ''), '<NA>') = f.NSEGM\n",
  "   AND COALESCE(NULLIF(TRIM(s.NSELUA), ''), '<NA>') = f.NSELUA\n",
  "   AND COALESCE(NULLIF(TRIM(s.ID_PROD), ''), '<NA>') = f.ID_PROD\n",
  "   AND (CASE WHEN NULLIF(TRIM(s.UA), '') IS NULL THEN '<NA>'\n",
  "             WHEN LTRIM(TRIM(s.UA), '0') = '' THEN '0'\n",
  "             ELSE LTRIM(TRIM(s.UA), '0') END) = f.ua_norm\n",
  "), dup_cross AS (\n",
  "  SELECT ANIO, CCDD, CCPP, CCDI, CONGLOMERADO, NSELUA, ua_norm, firma_fila_sin_ua\n",
  "  FROM filas GROUP BY 1,2,3,4,5,6,7,8 HAVING COUNT(DISTINCT ua_orig) >= 2\n",
  "), mod_cross AS (\n",
  "  SELECT ANIO, CCDD, CCPP, CCDI, CONGLOMERADO, NSELUA, ua_norm, modulo_inferido\n",
  "  FROM filas GROUP BY 1,2,3,4,5,6,7,8 HAVING COUNT(DISTINCT ua_orig) >= 2\n",
  ")\n",
  "SELECT f.ANIO, f.CCDD, f.CCPP, f.CCDI, f.CONGLOMERADO, f.NSELUA, f.ua_norm,\n",
  "       STRING_AGG(DISTINCT f.ua_orig, ' | ' ORDER BY f.ua_orig) AS variantes_ua,\n",
  "       COUNT(*) AS total_filas,\n",
  "       SUM(f.es_titular) AS total_titulares,\n",
  "       COUNT(*) - COUNT(DISTINCT f.firma_fila_sin_ua) AS filas_duplicadas_exactas,\n",
  "       (SELECT COUNT(*) FROM dup_cross dc WHERE dc.ANIO=f.ANIO AND dc.CCDD=f.CCDD AND dc.CCPP=f.CCPP AND dc.CCDI=f.CCDI AND dc.CONGLOMERADO=f.CONGLOMERADO AND dc.NSELUA=f.NSELUA AND dc.ua_norm=f.ua_norm) AS firmas_dup_entre_variantes,\n",
  "       (SELECT COALESCE(STRING_AGG(mc.modulo_inferido, ',' ORDER BY mc.modulo_inferido), 'NINGUNO') FROM mod_cross mc WHERE mc.ANIO=f.ANIO AND mc.CCDD=f.CCDD AND mc.CCPP=f.CCPP AND mc.CCDI=f.CCDI AND mc.CONGLOMERADO=f.CONGLOMERADO AND mc.NSELUA=f.NSELUA AND mc.ua_norm=f.ua_norm) AS modulos_en_ambas_variantes\n",
  "FROM filas f\n",
  "GROUP BY 1,2,3,4,5,6,7\n",
  "ORDER BY 1,2,3,4,5,6,7;"
), cols_hash)
res_fus_13 <- DBI::dbGetQuery(con, sql_res_fus)

ruta_v9_05 <- file.path(dir_sal, "v9_05_13_llaves_fusionadas_resumen.csv")
ruta_v9_06 <- file.path(dir_sal, "v9_06_13_llaves_fusionadas_por_modulo.csv")
utils::write.csv(res_fus_13, ruta_v9_05, row.names = FALSE)
utils::write.csv(det_fus_mod, ruta_v9_06, row.names = FALSE)

cat("\nResumen de las 13 llaves fusionadas:\n")
print(res_fus_13, row.names = FALSE, right = FALSE)
cat("\nDesglose por variante y módulo inferido:\n")
print(det_fus_mod, row.names = FALSE, right = FALSE)

cat(sprintf("\n=== AUDITORIA 4.2-E COMPLETADA EN %.2f s ===\n", proc.time()[["elapsed"]] - t_inicio))
`

### 8.3 R/10_ingesta.R

<!-- lineas: 225 -->
`
# Ingesta fiel de CSV crudos ENA 2015-2025 hacia DuckDB v2 (tabla ena_raw)
# Solo define funciones (sin ejecución al hacer source).
# Referencias: DEC §2.1-F1, DEC §8 (CORR-04, CORR-05, CORR-07, CORR-08, CORR-09, CORR-10)

# --- Lectura y validación del esquema de ingesta -----------------------------

leer_columnas_ingesta <- function(ruta = "config/columnas_ingesta.yml", raiz = here::here()) {
  checkmate::assert_string(ruta, min.chars = 1L)
  ruta_abs <- ruta_proyecto(ruta, raiz = raiz)
  checkmate::assert_file_exists(ruta_abs, access = "r")

  doc <- yaml::read_yaml(ruta_abs)
  checkmate::assert_list(doc)
  checkmate::assert_list(doc$columnas, min.len = 1L)

  campos_req <- c("nombre", "ausente_en", "decision")
  filas <- lapply(doc$columnas, function(item) {
    checkmate::assert_list(item)
    checkmate::assert_names(names(item), must.include = campos_req)
    checkmate::assert_string(item$nombre, min.chars = 1L)
    checkmate::assert_choice(item$ausente_en, c("", "2025", "2014_2024"))
    checkmate::assert_string(item$decision, min.chars = 1L)
    tibble::tibble(
      nombre = item$nombre,
      ausente_en = item$ausente_en,
      decision = item$decision
    )
  })
  tabla <- do.call(rbind, filas)
  checkmate::assert_character(tabla$nombre, unique = TRUE)
  checkmate::assert_true("ANIO" %in% tabla$nombre)
  tabla
}

# Detecta compresión GZIP por cabecera mágica (1f 8b), independiente de extensión (DEC §1)
es_archivo_gzip <- function(ruta) {
  checkmate::assert_file_exists(ruta, access = "r")
  con_bin <- file(ruta, open = "rb")
  on.exit(close(con_bin), add = TRUE)
  cabecera <- readBin(con_bin, what = "raw", n = 2L)
  length(cabecera) == 2L &&
    identical(as.integer(cabecera), c(0x1fL, 0x8bL))
}

leer_encabezado_csv <- function(ruta) {
  checkmate::assert_file_exists(ruta, access = "r")
  fh <- if (es_archivo_gzip(ruta)) {
    gzfile(ruta, open = "rt")
  } else {
    file(ruta, open = "rt")
  }
  on.exit(close(fh), add = TRUE)
  linea <- readLines(fh, n = 1L, warn = FALSE, encoding = "UTF-8")
  checkmate::assert_string(linea, min.chars = 1L)
  linea <- sub("^\ufeff", "", linea)
  names(utils::read.csv(text = linea, sep = ",", check.names = FALSE, nrows = 0L))
}

# Valida el encabezado real contra ausente_en definido en columnas_ingesta.yml
validar_encabezado_ingesta <- function(encabezado, spec_cols, etiqueta) {
  checkmate::assert_character(encabezado, min.len = 1L, any.missing = FALSE)
  checkmate::assert_data_frame(spec_cols)
  checkmate::assert_choice(etiqueta, c("2014_2024", "2025"))

  esperadas <- spec_cols$nombre[spec_cols$ausente_en != etiqueta]
  ausentes_esp <- spec_cols$nombre[spec_cols$ausente_en == etiqueta]

  faltantes <- setdiff(esperadas, encabezado)
  if (length(faltantes) > 0L) {
    stop(
      sprintf(
        "Columnas ausentes en CSV '%s' no declaradas en ausente_en: %s",
        etiqueta,
        paste(faltantes, collapse = ", ")
      ),
      call. = FALSE
    )
  }

  inesperadas <- intersect(ausentes_esp, encabezado)
  if (length(inesperadas) > 0L) {
    stop(
      sprintf(
        "Columnas presentes en CSV '%s' pese a figurar en ausente_en: %s",
        etiqueta,
        paste(inesperadas, collapse = ", ")
      ),
      call. = FALSE
    )
  }
  invisible(TRUE)
}

# --- Generación de SQL fiel (sin armonización ni COALESCE, CORR-04/05/10) ----

construir_sql_fuente_ingesta <- function(con, spec_cols, etiqueta, ruta_csv, anios_validos) {
  checkmate::assert_data_frame(spec_cols)
  checkmate::assert_choice(etiqueta, c("2014_2024", "2025"))
  checkmate::assert_file_exists(ruta_csv, access = "r")
  checkmate::assert_integerish(anios_validos, min.len = 1L, any.missing = FALSE)

  exprs <- vapply(seq_len(nrow(spec_cols)), function(i) {
    col <- spec_cols$nombre[i]
    qcol <- as.character(DBI::dbQuoteIdentifier(con, col))
    if (identical(spec_cols$ausente_en[i], etiqueta)) {
      return(sprintf("CAST(NULL AS VARCHAR) AS %s", qcol))
    }
    if (identical(col, "ANIO")) {
      # DEC §2.1-F1: ANIO entero
      return(sprintf("TRY_CAST(NULLIF(TRIM(%s), '') AS INTEGER) AS %s", qcol, qcol))
    }
    if (identical(col, "UA")) {
      # DEC §8-CORR-10: UA sin ceros a la izquierda; si solo ceros -> '0'; NULL sigue NULL
      return(sprintf(
        paste0(
          "CASE WHEN NULLIF(TRIM(%s), '') IS NULL THEN NULL ",
          "WHEN LTRIM(TRIM(%s), '0') = '' THEN '0' ",
          "ELSE LTRIM(TRIM(%s), '0') END AS %s"
        ),
        qcol, qcol, qcol, qcol
      ))
    }
    # DEC §8-CORR-04 y CORR-05: sin COALESCE entre columnas distintas
    sprintf("NULLIF(TRIM(%s), '') AS %s", qcol, qcol)
  }, character(1L))

  comp_arg <- if (es_archivo_gzip(ruta_csv)) ", compression = 'gzip'" else ""
  ruta_sql <- interno_escapar_sql(ruta_csv)
  qanio <- as.character(DBI::dbQuoteIdentifier(con, "ANIO"))
  anios_sql <- paste(as.integer(anios_validos), collapse = ", ")

  sprintf(
    paste0(
      "SELECT\n  %s\nFROM read_csv('%s', delim = ',', quote = '\"', escape = '\"', ",
      "header = true, all_varchar = true%s)\n",
      "WHERE TRY_CAST(NULLIF(TRIM(%s), '') AS INTEGER) IN (%s)"
    ),
    paste(exprs, collapse = ",\n  "),
    ruta_sql,
    comp_arg,
    qanio,
    anios_sql
  )
}

# --- Función principal de ingesta (idempotente, origen = "10_ingesta") -------

# Ingesta ambos CSV crudos hacia tabla ena_raw en DuckDB v2 (DEC §2.1-F1, §8)
ejecutar_ingesta <- function(cfg = NULL,
                             ruta_cols = "config/columnas_ingesta.yml",
                             ruta_db = NULL,
                             rutas_csv = NULL,
                             raiz = here::here(),
                             tabla = "ena_raw") {
  t0 <- proc.time()[["elapsed"]]
  if (is.null(cfg)) {
    cfg <- leer_config(raiz = raiz)
  }
  checkmate::assert_list(cfg)
  checkmate::assert_string(tabla, min.chars = 1L)

  spec_cols <- leer_columnas_ingesta(ruta = ruta_cols, raiz = raiz)
  anios_validos <- as.integer(unlist(cfg$anios$estudio))

  if (is.null(rutas_csv)) {
    rutas_csv <- c(
      "2014_2024" = ruta_proyecto(cfg$rutas$csv_crudos$ena_2014_2024, raiz = raiz),
      "2025" = ruta_proyecto(cfg$rutas$csv_crudos$ena_2025, raiz = raiz)
    )
  }
  checkmate::assert_names(names(rutas_csv), must.include = c("2014_2024", "2025"))

  # Validar encabezados reales contra ausente_en antes de escribir en DuckDB
  for (etiq in c("2014_2024", "2025")) {
    hdr <- leer_encabezado_csv(rutas_csv[[etiq]])
    validar_encabezado_ingesta(hdr, spec_cols, etiq)
  }

  ruta_db_final <- if (is.null(ruta_db)) {
    ruta_proyecto(cfg$rutas$duckdb, raiz = raiz)
  } else {
    ruta_proyecto(ruta_db, raiz = raiz)
  }

  con <- abrir_duckdb(
    ruta_db = ruta_db_final,
    read_only = FALSE,
    cfg = cfg,
    origen = "10_ingesta",
    raiz = raiz
  )
  on.exit(cerrar_duckdb(con), add = TRUE)
  DBI::dbExecute(con, "SET preserve_insertion_order = false")

  sql_1424 <- construir_sql_fuente_ingesta(
    con, spec_cols, "2014_2024", rutas_csv[["2014_2024"]], anios_validos
  )
  sql_2025 <- construir_sql_fuente_ingesta(
    con, spec_cols, "2025", rutas_csv[["2025"]], anios_validos
  )

  qtabla <- as.character(DBI::dbQuoteIdentifier(con, tabla))
  sql_ddl <- sprintf("CREATE OR REPLACE TABLE %s AS\n%s\nUNION ALL\n%s", qtabla, sql_1424, sql_2025)
  DBI::dbExecute(con, sql_ddl)

  filas_anio <- tibble::as_tibble(
    DBI::dbGetQuery(
      con,
      sprintf("SELECT ANIO, COUNT(*) AS n_filas FROM %s GROUP BY ANIO ORDER BY ANIO", qtabla)
    )
  )
  validar_conteo_filas(filas_anio, min_filas = 1L, detener = TRUE)

  cols_tabla <- DBI::dbListFields(con, tabla)
  elapsed <- proc.time()[["elapsed"]] - t0

  list(
    ruta_db = ruta_db_final,
    tabla = tabla,
    n_filas = as.numeric(sum(filas_anio$n_filas)),
    n_columnas = length(cols_tabla),
    filas_por_anio = filas_anio,
    segundos = elapsed
  )
}
`
