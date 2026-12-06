# Informe de Diagnóstico Previo a la Ingesta — Paso 4.2-A

- **Proyecto:** Ciencia de Datos – Encuesta Nacional Agropecuaria (ENA Perú 2015–2025)
- **Fecha de ejecución:** `2026-12-02`
- **Modo:** **SOLO LECTURA** (sin modificar archivos existentes ni `data/processed/ENA_2015_2025.duckdb`, sin scripts en `R/`, sin commit)
- **Herramientas utilizadas:** R `4.6.1` (`DuckDB 2.0.0`, `DBI`, `yaml`, `here`, `fs`, `tibble`, `checkmate`; cero Python, cero `arrow`)
- **Script reproducible:** `diagnosticos/40_diag_ingesta.R`
- **Salidas CSV generadas (`diagnosticos/salidas/`):**
  - `v5_ingesta_matriz_columnas.csv`
  - `v5_ingesta_faltantes_candidatas.csv`
  - `v5_ingesta_filas_por_anio.csv`
  - `v5_ingesta_modulo_origen_2025.csv`

> **Convención de rigor:** Cada afirmación está etiquetada como **`HECHO`** (respaldada por salida literal de R o `git`) o **`INTERPRETACIÓN`** (análisis técnico derivado para el diseño de `10_ingesta.R`).

---

## 1. Control Antes de Actuar y Configuración DuckDB

- **`HECHO`** Verificación previa al diagnóstico:
  - `git log --oneline -n 1`: `c5e8593 feat(base): config y utils (Paso 4.1)`
  - `data/raw/ENA_2014_2024.csv`: existe (`True`)
  - `data/raw/ENA_2025_consolidado.csv`: existe (`True`)
- **`HECHO`** Salida real de DuckDB confirmando `memory_limit='3GB'` (`2.7 GiB` internos reportados por DuckDB) y `threads=1`, así como lectura idéntica de encabezados entre base R y DuckDB `read_csv` (con `compression='gzip'` en 2025):
  ```text
  === CONFIGURACION DUCKDB ===
    memory_limit threads
  1      2.7 GiB       1

  === ENCABEZADOS DETECTADOS ===
  ENA_2014_2024.csv       | sep=',' | cols_baseR=1679 | cols_duckdb=1679 | identicos=TRUE
  ENA_2025_consolidado.csv| sep=',' | cols_baseR=1333 | cols_duckdb=1333 | identicos=TRUE

  === RESUMEN MATRIZ DE COLUMNAS ===
  Total evaluadas: 80 | En ambos: 67 | Solo 2014-2024: 12 | Solo 2025: 1 | En ninguno: 0
  ```
- **`HECHO` (hallazgo crítico de lectura CSV en DuckDB):** En la primera corrida sin `quote='"'` explícito (`sample_size=1000`), DuckDB auto-detectó `quote = (empty)` en `ENA_2014_2024.csv` y falló en la línea `2534` (`"10206,"` generó `1680` columnas frente a `1679` esperadas). Al fijar explícitamente `delim = ',', quote = '"', escape = '"'` en `read_csv()`, ambos CSV se leyeron completos en una sola pasada con `0` errores y `0` filas omitidas.
- **`INTERPRETACIÓN`** El futuro script `10_ingesta.R` **debe fijar explícitamente** `delim = ',', quote = '"', escape = '"', header = true, all_varchar = true` (y `compression = 'gzip'` para 2025) en `read_csv()` de DuckDB, nunca depender de la autodetección de comillas.

---

## 2. Tabla Completa de Columnas (Punto 3 — 80 Columnas Evaluadas)

- **`HECHO`** Fuente literal: `diagnosticos/salidas/v5_ingesta_matriz_columnas.csv`. No se detectó ninguna diferencia de mayúsculas/minúsculas en las columnas existentes (`0` discrepancias de casing).

| columna | existe_2014_2024 | existe_2025 | nombre_exacto_2014_2024 | nombre_exacto_2025 |
|---|---|---|---|---|
| `ANIO` | TRUE | TRUE | `ANIO` | `ANIO` |
| `CCDD` | TRUE | TRUE | `CCDD` | `CCDD` |
| `CCPP` | TRUE | TRUE | `CCPP` | `CCPP` |
| `CCDI` | TRUE | TRUE | `CCDI` | `CCDI` |
| `CONGLOMERADO` | TRUE | FALSE | `CONGLOMERADO` | NO ENCONTRADA |
| `NSEGM` | TRUE | TRUE | `NSEGM` | `NSEGM` |
| `NSELUA` | TRUE | FALSE | `NSELUA` | NO ENCONTRADA |
| `ID_PROD` | TRUE | TRUE | `ID_PROD` | `ID_PROD` |
| `UA` | TRUE | TRUE | `UA` | `UA` |
| `FACTOR` | TRUE | FALSE | `FACTOR` | NO ENCONTRADA |
| `FACTOR_PRODUCTOR` | TRUE | TRUE | `FACTOR_PRODUCTOR` | `FACTOR_PRODUCTOR` |
| `RESFIN` | TRUE | TRUE | `RESFIN` | `RESFIN` |
| `CODIGO` | TRUE | TRUE | `CODIGO` | `CODIGO` |
| `REGION` | TRUE | TRUE | `REGION` | `REGION` |
| `MODULO_ORIGEN` | FALSE | TRUE | NO ENCONTRADA | `MODULO_ORIGEN` |
| `P101` | TRUE | TRUE | `P101` | `P101` |
| `P102` | TRUE | TRUE | `P102` | `P102` |
| `P103` | TRUE | TRUE | `P103` | `P103` |
| `P104_SUP_ha` | TRUE | TRUE | `P104_SUP_ha` | `P104_SUP_ha` |
| `P104_SUP_1` | TRUE | FALSE | `P104_SUP_1` | NO ENCONTRADA |
| `P104_SUP_2` | TRUE | FALSE | `P104_SUP_2` | NO ENCONTRADA |
| `P104_ENT` | TRUE | TRUE | `P104_ENT` | `P104_ENT` |
| `P104_DEC` | TRUE | TRUE | `P104_DEC` | `P104_DEC` |
| `P104_UM` | TRUE | TRUE | `P104_UM` | `P104_UM` |
| `P104_EQUIV_1` | TRUE | TRUE | `P104_EQUIV_1` | `P104_EQUIV_1` |
| `P104_EQUIV_2` | TRUE | TRUE | `P104_EQUIV_2` | `P104_EQUIV_2` |
| `P1201` | TRUE | TRUE | `P1201` | `P1201` |
| `P1202_ENT` | TRUE | FALSE | `P1202_ENT` | NO ENCONTRADA |
| `P1202_DEC` | TRUE | FALSE | `P1202_DEC` | NO ENCONTRADA |
| `P1202_EQUIV_1` | TRUE | FALSE | `P1202_EQUIV_1` | NO ENCONTRADA |
| `P1202_EQUIV_2` | TRUE | FALSE | `P1202_EQUIV_2` | NO ENCONTRADA |
| `P144` | TRUE | TRUE | `P144` | `P144` |
| `P145` | TRUE | TRUE | `P145` | `P145` |
| `P146_SUP_ha` | TRUE | TRUE | `P146_SUP_ha` | `P146_SUP_ha` |
| `P146_SUP_1` | TRUE | TRUE | `P146_SUP_1` | `P146_SUP_1` |
| `P146_SUP_2` | TRUE | TRUE | `P146_SUP_2` | `P146_SUP_2` |
| `P146_EQUIV_1` | TRUE | TRUE | `P146_EQUIV_1` | `P146_EQUIV_1` |
| `P146_EQUIV_2` | TRUE | TRUE | `P146_EQUIV_2` | `P146_EQUIV_2` |
| `P105` | TRUE | TRUE | `P105` | `P105` |
| `P105_N` | TRUE | FALSE | `P105_N` | NO ENCONTRADA |
| `P1206` | TRUE | TRUE | `P1206` | `P1206` |
| `P1202_UM` | TRUE | FALSE | `P1202_UM` | NO ENCONTRADA |
| `P115_COD` | TRUE | TRUE | `P115_COD` | `P115_COD` |
| `P117_SUP_ha` | TRUE | TRUE | `P117_SUP_ha` | `P117_SUP_ha` |
| `P110_1` | TRUE | FALSE | `P110_1` | NO ENCONTRADA |
| `P111_1` | TRUE | TRUE | `P111_1` | `P111_1` |
| `P204_COD` | TRUE | TRUE | `P204_COD` | `P204_COD` |
| `P204_TIPO` | TRUE | TRUE | `P204_TIPO` | `P204_TIPO` |
| `P204_NOM` | TRUE | TRUE | `P204_NOM` | `P204_NOM` |
| `P208` | TRUE | TRUE | `P208` | `P208` |
| `P212` | TRUE | TRUE | `P212` | `P212` |
| `P213` | TRUE | TRUE | `P213` | `P213` |
| `P214` | TRUE | TRUE | `P214` | `P214` |
| `P217_SUP_1` | TRUE | TRUE | `P217_SUP_1` | `P217_SUP_1` |
| `P217_SUP_2` | TRUE | TRUE | `P217_SUP_2` | `P217_SUP_2` |
| `P217_SUP_ha` | TRUE | TRUE | `P217_SUP_ha` | `P217_SUP_ha` |
| `P219_CANT_1` | TRUE | TRUE | `P219_CANT_1` | `P219_CANT_1` |
| `P219_CANT_2` | TRUE | TRUE | `P219_CANT_2` | `P219_CANT_2` |
| `P219_UM` | TRUE | TRUE | `P219_UM` | `P219_UM` |
| `P219_EQUIV_KG` | TRUE | TRUE | `P219_EQUIV_KG` | `P219_EQUIV_KG` |
| `P220_1_CANT_1` | TRUE | TRUE | `P220_1_CANT_1` | `P220_1_CANT_1` |
| `P220_1_CANT_2` | TRUE | TRUE | `P220_1_CANT_2` | `P220_1_CANT_2` |
| `P220_1_VAL` | TRUE | TRUE | `P220_1_VAL` | `P220_1_VAL` |
| `P234_COD` | TRUE | TRUE | `P234_COD` | `P234_COD` |
| `P236` | TRUE | TRUE | `P236` | `P236` |
| `P238` | TRUE | TRUE | `P238` | `P238` |
| `P240` | TRUE | TRUE | `P240` | `P240` |
| `P301A_3` | TRUE | TRUE | `P301A_3` | `P301A_3` |
| `P701` | TRUE | TRUE | `P701` | `P701` |
| `P704` | TRUE | TRUE | `P704` | `P704` |
| `P707_1` | TRUE | TRUE | `P707_1` | `P707_1` |
| `P801` | TRUE | TRUE | `P801` | `P801` |
| `P901` | TRUE | TRUE | `P901` | `P901` |
| `P905` | TRUE | TRUE | `P905` | `P905` |
| `P1001A_TOTAL` | TRUE | TRUE | `P1001A_TOTAL` | `P1001A_TOTAL` |
| `P1102` | TRUE | TRUE | `P1102` | `P1102` |
| `P1103` | TRUE | TRUE | `P1103` | `P1103` |
| `P1104_A` | TRUE | TRUE | `P1104_A` | `P1104_A` |
| `P1105` | TRUE | TRUE | `P1105` | `P1105` |
| `P1106` | TRUE | TRUE | `P1106` | `P1106` |

---

## 3. Columnas Faltantes y Alternativas Candidatas (Punto 4 — 13 Columnas)

- **`HECHO`** Fuente literal: `diagnosticos/salidas/v5_ingesta_faltantes_candidatas.csv`. Ninguna de las 80 columnas falta en ambos archivos simultáneamente (`En ninguno: 0`).

| columna | Falta en | Candidatas textuales en el encabezado faltante (`HECHO`) | Equivalente / nota según `DECISIONES` (`INTERPRETACIÓN`) |
|---|---|---|---|
| `MODULO_ORIGEN` | `ENA_2014_2024.csv` | `NO ENCONTRADA` | Esperado (`DEC §2.1-F4`): solo existe en 2025; rellenar como `NULL` en 2015–2024 y usar `P208`/`P212` no nulos en 2018–2024. |
| `CONGLOMERADO` | `ENA_2025_consolidado.csv` | `NO ENCONTRADA` | Equivalente 2023–2025: `NSEGM` (sí existe en 2025; `DEC §6`). |
| `NSELUA` | `ENA_2025_consolidado.csv` | `NO ENCONTRADA` | Equivalente 2023–2025: `ID_PROD` (sí existe en 2025; `DEC §4`). |
| `FACTOR` | `ENA_2025_consolidado.csv` | `FACTOR_PRODUCTOR; FACTOR_SUPERFICIE` | Equivalente oficial 2023–2025: `FACTOR_PRODUCTOR` (`DEC §6`). |
| `P104_SUP_1` | `ENA_2025_consolidado.csv` | `P104_ENT; P104_DEC; P104_UM; P104_COD; P104_EQUIV_1; P104_EQUIV_2; P104_SUP_ha` | Solo se requiere en 2015 (`DEC §4.1-#1`); en 2025 se usa `P104_SUP_ha` (y existen `P104_ENT`/`P104_DEC`). |
| `P104_SUP_2` | `ENA_2025_consolidado.csv` | `P104_ENT; P104_DEC; P104_UM; P104_COD; P104_EQUIV_1; P104_EQUIV_2; P104_SUP_ha` | Igual que `P104_SUP_1`: solo 2015 (`DEC §4.1-#1`). |
| `P1202_ENT` | `ENA_2025_consolidado.csv` | `P1202_N; P1202_NOM; P1202_COD; P1202_TIPO` | Solo 2015–2022 (`DEC §2.2`, `§4.1-#1`). **Atención:** en 2025 `P1202_*` corresponde a otro bloque (maquinaria/equipo), NO superficie. |
| `P1202_DEC` | `ENA_2025_consolidado.csv` | `P1202_N; P1202_NOM; P1202_COD; P1202_TIPO` | Solo 2015–2022; no confundir con `P1202_*` de 2025. |
| `P1202_EQUIV_1` | `ENA_2025_consolidado.csv` | `P1202_N; P1202_NOM; P1202_COD; P1202_TIPO` | Solo 2015–2022; no confundir con `P1202_*` de 2025. |
| `P1202_EQUIV_2` | `ENA_2025_consolidado.csv` | `P1202_N; P1202_NOM; P1202_COD; P1202_TIPO` | Solo 2015–2022; no confundir con `P1202_*` de 2025. |
| `P1202_UM` | `ENA_2025_consolidado.csv` | `P1202_N; P1202_NOM; P1202_COD; P1202_TIPO` | Solo 2015–2022; en 2025 `C09` usa `P115_COD` + `P117_SUP_ha` (`DEC §2.2`). |
| `P105_N` | `ENA_2025_consolidado.csv` | `P105; P105_SUP_1; P105_SUP_2; P105_EQUIV_1; P105_EQUIV_2; P105_SUP_ha; P105_DIB` | En 2025 existe `P105` (no `P105_N`); rellenar `P105_N` como `NULL` en 2025. |
| `P110_1` | `ENA_2025_consolidado.csv` | `NO ENCONTRADA` | Equivalente oficial 2023–2025: `P111_1` (sí existe en 2025; `DEC §4.1-#3`). |

---

## 4. Pasada Única por Archivo en DuckDB (Puntos 5 y 6)

### 4.1 Filas por `ANIO` (`ENA_2014_2024.csv` y `ENA_2025_consolidado.csv`)
- **`HECHO`** Salida real de DuckDB (`memory_limit='3GB'`, `threads=1`; `53.05 s` en 2014–2024 y `22.69 s` en 2025 GZIP; fuente CSV: `diagnosticos/salidas/v5_ingesta_filas_por_anio.csv`):
  ```text
  ENA_2014_2024.csv (53.05 s):
   ANIO n_filas           archivo
   2014  196962 ENA_2014_2024.csv
   2015  251795 ENA_2014_2024.csv
   2016  281677 ENA_2014_2024.csv
   2017  284751 ENA_2014_2024.csv
   2018  368718 ENA_2014_2024.csv
   2019  366615 ENA_2014_2024.csv
   2021  374116 ENA_2014_2024.csv
   2022  291667 ENA_2014_2024.csv
   2023  582748 ENA_2014_2024.csv
   2024  844549 ENA_2014_2024.csv

  ENA_2025_consolidado.csv (GZIP, 22.69 s):
   ANIO n_filas                  archivo
   2025 2445214 ENA_2025_consolidado.csv
  ```
- **`HECHO`** Sumas verificadas:
  - Total `ENA_2014_2024.csv`: `3,843,598` filas (`3,646,636` excluyendo `2014`). `2020` no existe (`0` filas).
  - Total `ENA_2025_consolidado.csv`: `2,445,214` filas.
  - Total conjunto `2015–2025` (excluyendo `2014`): `6,091,850` filas (total crudo `2014–2025`: `6,288,812` filas).

### 4.2 Valores distintos de `MODULO_ORIGEN` en 2025 (`30` valores)
- **`HECHO`** Salida real de DuckDB (`GROUPING SETS` en la misma pasada única de `22.69 s`; fuente CSV: `diagnosticos/salidas/v5_ingesta_modulo_origen_2025.csv`):
  ```text
   MODULO_ORIGEN n_filas
         CAP1000   40020
      CAP100A_01   40054
      CAP100A_02      94
      CAP100A_03  132750
      CAP100A_04  424338
      CAP100B_01   40054
      CAP100B_02  133147
         CAP1100   98677
     CAP1200A_IS   72173
     CAP1200B_ME   54016
         CAP200A  118589
        CAP200AB  158747
       CAP200B_1    6021
         CAP200C   17683
         CAP200D    7410
         CAP200E  117040
        CAP300AB   39729
         CAP400A   97364
       CAP400A_1   91691
       CAP400A_2   62682
       CAP400A_3     622
         CAP400B   32163
         CAP400C    6813
        CAP500AB   27755
          CAP600   40020
          CAP700   40020
          CAP800   40020
          CAP900   40020
        CARATULA   41164
      USOSTIERRA  424338
  ```
- **`INTERPRETACIÓN`** Tres confirmaciones directas para `10_ingesta.R` y `11_armonizar.R`:
  1. `CAP200AB` (`158,747` filas) y `CAP200A` (`118,589` filas, pastos por corte) están separados limpiamente por `MODULO_ORIGEN` en 2025 (`DEC §2.1-F4`).
  2. `CAP100A_04` (`424,338` filas) y `USOSTIERRA` (`424,338` filas) tienen exactamente el mismo conteo, corroborando la regla `DEC §2.2` de excluir `MODULO_ORIGEN = 'USOSTIERRA'` al calcular `C09` en 2025 para no duplicar superficie.
  3. Las 80 columnas solicitadas existen todas en al menos un archivo (`67` en ambos, `12` solo en 2014–2024 y `1` solo en 2025), por lo que `10_ingesta.R` podrá construir un `UNION ALL` de esquema fijo con `NULL` explícito en las columnas ausentes de cada bloque sin adivinar nombres.

---

## 5. Integridad del Entorno (Solo Lectura)

- **`HECHO`** Activos protegidos sin cambios:
  ```text
  ENA_2015_2025.duckdb | 175910912 bytes | 11/22/2026 10:21:33 PM
  renv.lock            |    393538 bytes | 11/30/2026 10:37:00 PM
  git log --oneline -n 1: c5e8593 feat(base): config y utils (Paso 4.1)
  ```

---

## 6. Checklist Final

- [x] Controles previos verificados (`ENA_2014_2024.csv`, `ENA_2025_consolidado.csv` y `HEAD = c5e8593`).
- [x] Lectura exclusiva de encabezados para inventario (`1,679` cols en 2014–2024; `1,333` cols en 2025), sin cargar datos completos en memoria.
- [x] Matriz CSV de las 80 columnas generada en `diagnosticos/salidas/v5_ingesta_matriz_columnas.csv` e incluida en el informe.
- [x] Las 13 columnas ausentes en alguno de los archivos reportadas con candidatas reales o `NO ENCONTRADA` (`diagnosticos/salidas/v5_ingesta_faltantes_candidatas.csv`).
- [x] Pasada única ejecutada con DuckDB (`memory_limit='3GB'`, `threads=1`) para conteo de filas por `ANIO` y valores distintos de `MODULO_ORIGEN` en 2025 (`30` módulos).
- [x] Lectura de `ENA_2025_consolidado.csv` verificada explícitamente con `read_csv(..., compression='gzip')` y opciones `delim=',', quote='"', escape='"'`.
- [x] Solo R (`diagnosticos/40_diag_ingesta.R`); cero Python, cero `arrow`, sin instalar paquetes, sin modificar archivos existentes ni `data/processed/ENA_2015_2025.duckdb`, sin scripts en `R/` y sin commit.
