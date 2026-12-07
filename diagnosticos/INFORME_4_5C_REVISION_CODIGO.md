# INFORME 4.5c — Métricas objetivas y paquetes literales para revisión de código

**Fecha:** 2026-12-06  
**Alcance (solo lectura):** `R/10`–`R/13`, `R/utils_*.R`, `sql/*.sql`, `config/*.yml`, `_targets.R` y `tests/testthat/*.R` (29 archivos, 4,580 líneas).  
**Marco de referencia:** `docs/DECISIONES_VARIABLES_ENA.md` v1.2 y reglas de código de `docs/CONTEXTO_PROYECTO_ENA.md`.  
**Scripts reproducibles (solo R):** `diagnosticos/80_empaquetar_codigo.R` y `diagnosticos/81_metricas_codigo.R`.

---

## 1. Resumen

- **HECHO:** Controles iniciales en verde: repositorio limpio sobre `54a4ac3` (`docs(diag): informe 4.5b y cierre 4.5`) con `ec0fb68` presente; línea base `testthat` = `369/369` aserciones (`0` fallos, `0` errores) y `lintr` = `0` avisos en 17 archivos.
- **HECHO:** Se generaron 7 paquetes literales (`REV_1a_base.md` a `REV_5b_tests.md`, todos `< 1,000` líneas) en `diagnosticos/cache/revision_codigo/`; la verificación en R confirmó fidelidad byte a byte (`MD5` y bytes idénticos) en `29/29` archivos fuente.
- **HECHO:** Se calcularon las métricas objetivas `a–j` en 20 archivos `diagnosticos/salidas/rev_*.csv`: 1 archivo `> 300` líneas (`config/variables.yml`, 356), `0/62` funciones `> 100` líneas (máx. 96), `0` bloques repetidos `>= 6` líneas en R/SQL, `0` hallazgos de robustez (`setwd`, rutas absolutas, `TODO`/`FIXME`, etc.) y `renv::status()` consistente.
- **HECHO:** Se detectaron `61` llamadas de construcción dinámica de SQL (`47` externas, `0` con `params =`), `24/62` funciones de `R/` sin validación explícita de argumentos, `132` literales numéricos `!= {0, 1, -1, 2}` (`26` en `R/`, `106` en `sql/`), `43/62` funciones sin referencia directa `DEC`/`CORR`, `30/62` funciones ausentes por nombre en `tests/` y `covr` no disponible.
- **INTERPRETACIÓN:** El autochequeo (§6) registra puntos de `duda` en trazabilidad por función, literales en `sql/`/`R/`, validaciones de argumentos en funciones auxiliares/públicas, interpolación SQL y contraste con la lista de paquetes de `CONTEXTO`; el dictamen de calidad corresponde exclusivamente al revisor (Claude) sobre los paquetes literales.

---

## 2. Controles iniciales (Fase 0 — salidas literales)

### 2.1 Estado de Git (`git status --short` y `git log --oneline -5`)

```text
=== git status --short ===
(vacío — árbol de trabajo limpio)

=== git log --oneline -5 ===
54a4ac3 docs(diag): informe 4.5b y cierre 4.5
ec0fb68 docs(trazabilidad): actualizar CORR-12 y desfases claros (CORR-04,05,07,08,09) a DECISIONES v1.2
9df0458 docs(4.5): informe, verificaciones y salidas
b6aa409 feat(4.5): reglas de calidad P217 y PRODUCCION_KG (R-A, R-B) en R/13
b649f19 docs: DECISIONES v1.2 (cierre P2, regla P217 en todos los anios, UPM_GRUPO, limitaciones)
```

### 2.2 Línea base (`testthat` y `lintr`)

```text
=== BASELINE TESTTHAT ===
10_ingesta: ...............................
11_armonizar: ............................
11_armonizar_43c: .................................
12_poblacion: ...................
12_trazabilidad_y_contratos: ..................................................................................................................................................
13_calidad: .......................
utils_io: ..........................................
utils_validacion: .........................................

RESUMEN TESTTHAT: passed=369, failed=0, error=0, skipped=0, warning=0

=== BASELINE LINTR ===
Total lints: 0
```

---

## 3. Inventario de archivos revisables (HECHO)

Fuente completa: `diagnosticos/salidas/rev_a_archivos.csv`. (Nota: los marcadores `.gitkeep` en `R/`, `sql/`, `config/` y `tests/testthat/` no forman parte del inventario de código.)

| Archivo | Grupo | Líneas totales | No vacías | Comentario | Bytes | `> 300` |
|---|---|---:|---:|---:|---:|:---:|
| `R/10_ingesta.R` | `R` | 225 | 198 | 13 | 7,873 | No |
| `R/11_armonizar.R` | `R` | 162 | 152 | 8 | 6,657 | No |
| `R/12_poblacion.R` | `R` | 298 | 276 | 9 | 13,552 | No |
| `R/13_calidad_produccion.R` | `R` | 219 | 207 | 10 | 9,369 | No |
| `R/utils_armonizacion.R` | `R` | 271 | 261 | 10 | 13,755 | No |
| `R/utils_io.R` | `R` | 282 | 252 | 16 | 11,049 | No |
| `R/utils_validacion.R` | `R` | 291 | 256 | 15 | 11,436 | No |
| `sql/01_llave_ua.sql` | `sql` | 87 | 84 | 11 | 3,970 | No |
| `sql/02_superficies_ua.sql` | `sql` | 131 | 130 | 13 | 5,370 | No |
| `sql/03_variables_ua.sql` | `sql` | 61 | 59 | 10 | 3,022 | No |
| `sql/04_superficie_cultivo.sql` | `sql` | 40 | 39 | 5 | 1,611 | No |
| `sql/05_titular_ua.sql` | `sql` | 43 | 42 | 7 | 2,011 | No |
| `sql/06_insumos_cap200e.sql` | `sql` | 22 | 21 | 6 | 1,258 | No |
| `sql/07_cultivo_variables.sql` | `sql` | 56 | 55 | 12 | 2,870 | No |
| `sql/08_cultivo_armonizado.sql` | `sql` | 61 | 60 | 9 | 1,985 | No |
| `config/calidad.yml` | `config` | 15 | 13 | 2 | 1,038 | No |
| `config/columnas_ingesta.yml` | `config` | 262 | 254 | 11 | 6,444 | No |
| `config/config.yml` | `config` | 73 | 65 | 11 | 2,484 | No |
| `config/variables.yml` | `config` | **356** | 313 | 7 | 11,136 | **Sí** |
| `_targets.R` | `targets` | 179 | 163 | 9 | 5,446 | No |
| `tests/testthat/helper-armonizar.R` | `tests` | 90 | 86 | 2 | 2,869 | No |
| `tests/testthat/test-10_ingesta.R` | `tests` | 157 | 138 | 10 | 6,369 | No |
| `tests/testthat/test-11_armonizar.R` | `tests` | 183 | 165 | 2 | 9,282 | No |
| `tests/testthat/test-11_armonizar_43c.R` | `tests` | 223 | 204 | 21 | 11,613 | No |
| `tests/testthat/test-12_poblacion.R` | `tests` | 173 | 157 | 13 | 7,689 | No |
| `tests/testthat/test-12_trazabilidad_y_contratos.R` | `tests` | 159 | 145 | 15 | 7,559 | No |
| `tests/testthat/test-13_calidad.R` | `tests` | 124 | 109 | 17 | 6,616 | No |
| `tests/testthat/test-utils_io.R` | `tests` | 137 | 115 | 9 | 5,866 | No |
| `tests/testthat/test-utils_validacion.R` | `tests` | 200 | 175 | 11 | 7,582 | No |
| **TOTAL (29 archivos)** | — | **4,580** | **4,194** | **294** | **190,781** | **1** |

---

## 4. Métricas objetivas `a–j` (HECHO)

Todas las métricas fueron generadas por `diagnosticos/81_metricas_codigo.R` (solo lectura, `parse`/`getParseData`, `testthat`, `lintr`, `renv::status()`).

### 4a. Tamaño por archivo (`rev_a_archivos.csv`)

- **HECHO:** De los 29 archivos, solo **1 supera 300 líneas**: `config/variables.yml` (`356` líneas, especificación YAML declarativa).
- **HECHO:** En `R/` (7 archivos, 1,748 líneas), el máximo es `R/12_poblacion.R` (`298`), seguido por `R/utils_validacion.R` (`291`) y `R/utils_io.R` (`282`). En `sql/` (8 archivos, 501 líneas), el máximo es `sql/02_superficies_ua.sql` (`131`). En `tests/testthat/` (9 archivos, 1,446 líneas), el máximo es `test-11_armonizar_43c.R` (`223`).

### 4b. Funciones en `R/` (`rev_b_funciones.csv`)

- **HECHO:** Se detectaron **62 funciones** en `R/*.R` (`60` `top_level` y `2` anidadas: `contar` en `R/11_armonizar.R:131` y `formatear_item` en `R/utils_io.R:246-265`).
- **HECHO:** **0 funciones superan 100 líneas.** La más larga tiene `96` líneas (`aplicar_reglas_calidad`).

**Top 15 funciones más largas:**

| # | Archivo | Función | Nivel | Líneas | Nº líneas | Nº args | `> 100` |
|---:|---|---|---|---|---:|---:|:---:|
| 1 | `R/13_calidad_produccion.R` | `aplicar_reglas_calidad` | `top_level` | 124–219 | 96 | 7 | No |
| 2 | `R/10_ingesta.R` | `ejecutar_ingesta` | `top_level` | 149–225 | 77 | 6 | No |
| 3 | `R/13_calidad_produccion.R` | `calcular_medianas_rendimiento` | `top_level` | 27–87 | 61 | 5 | No |
| 4 | `R/utils_validacion.R` | `validar_esquema_variables` | `top_level` | 232–291 | 60 | 6 | No |
| 5 | `R/11_armonizar.R` | `ejecutar_armonizacion_ua` | `top_level` | 104–162 | 59 | 9 | No |
| 6 | `R/utils_validacion.R` | `validar_na_por_anio` | `top_level` | 114–169 | 56 | 7 | No |
| 7 | `R/utils_armonizacion.R` | `auditar_correcciones_43b` | `top_level` | 90–140 | 51 | 1 | No |
| 8 | `R/10_ingesta.R` | `construir_sql_fuente_ingesta` | `top_level` | 96–144 | 49 | 5 | No |
| 9 | `R/12_poblacion.R` | `validar_dataset_pointblank` | `top_level` | 148–195 | 48 | 5 | No |
| 10 | `R/utils_armonizacion.R` | `validar_tablas_armonizadas` | `top_level` | 175–222 | 48 | 6 | No |
| 11 | `R/utils_armonizacion.R` | `validar_cultivo_armonizado` | `top_level` | 225–271 | 47 | 2 | No |
| 12 | `R/utils_armonizacion.R` | `auditar_conflictos_ua` | `top_level` | 44–88 | 45 | 1 | No |
| 13 | `R/11_armonizar.R` | `materializar_tablas_db` | `top_level` | 7–50 | 44 | 1 | No |
| 14 | `R/12_poblacion.R` | `construir_dataset_modelo` | `top_level` | 258–298 | 41 | 6 | No |
| 15 | `R/utils_io.R` | `abrir_duckdb` | `top_level` | 152–191 | 40 | 5 | No |

### 4c. Redundancia (`rev_c_bloques_repetidos.csv`, `rev_c_literales_texto.csv`)

- **HECHO (bloques `>= 6` líneas no triviales):** Normalizando espacios e ignorando comentarios y líneas de solo llaves/paréntesis/signos, se encontraron **0 bloques repetidos** dentro de un mismo archivo o entre archivos en `R/` + `_targets.R`, y **0 bloques repetidos** en `sql/*.sql`.
- **HECHO (literales de texto repetidos `>= 3` veces en `R/`):** Se encontraron **14 literales** (se muestran todos, al ser `<= 20`; ubicaciones línea por línea en `rev_c_literales_texto.csv`):

| # | Literal | Ocurrencias | Nº archivos | Archivos |
|---:|---|---:|---:|---|
| 1 | `", "` | 19 | 5 | `10_ingesta`, `12_poblacion`, `utils_armonizacion`, `utils_io`, `utils_validacion` |
| 2 | `"r"` | 15 | 6 | `10_ingesta`, `11_armonizar`, `12_poblacion`, `13_calidad_produccion`, `utils_armonizacion`, `utils_io` |
| 3 | `"ex_ante"` | 10 | 3 | `12_poblacion`, `utils_io`, `utils_validacion` |
| 4 | `""` | 9 | 4 | `10_ingesta`, `utils_armonizacion`, `utils_io`, `utils_validacion` |
| 5 | `"ANIO"` | 9 | 4 | `10_ingesta`, `12_poblacion`, `utils_armonizacion`, `utils_validacion` |
| 6 | `"2014_2024"` | 8 | 1 | `R/10_ingesta.R` |
| 7 | `"2025"` | 8 | 1 | `R/10_ingesta.R` |
| 8 | `"completo"` | 6 | 3 | `12_poblacion`, `utils_io`, `utils_validacion` |
| 9 | `"elapsed"` | 4 | 2 | `R/10_ingesta.R`, `R/11_armonizar.R` |
| 10 | `"\n"` | 3 | 1 | `R/utils_armonizacion.R` |
| 11 | `"*"` | 3 | 2 | `R/12_poblacion.R`, `R/utils_io.R` |
| 12 | `"3GB"` | 3 | 1 | `R/utils_io.R` |
| 13 | `"ena_raw"` | 3 | 3 | `R/10_ingesta.R`, `R/11_armonizar.R`, `R/utils_armonizacion.R` |
| 14 | `"P101"` | 3 | 1 | `R/utils_armonizacion.R` |

### 4d. Dependencias (`rev_d_dependencias_llamadas.csv`, `rev_d_dependencias_paquetes.csv`)

- **HECHO (`library()`/`require()`):** En todo `R/`, `_targets.R` y `tests/testthat/` existe **1 sola llamada** a `library()`: `_targets.R:5` (`library(targets)`). Hay **0 llamadas a `library()` o `require()` dentro de funciones**.
- **HECHO (`renv.lock`):** De los **18 paquetes distintos** usados, los **15 paquetes no-base** están todos en `renv.lock` (`0` paquetes de terceros faltantes). Los únicos 3 ausentes de `renv.lock` son paquetes base de R (`stats`, `tools`, `utils`).
- **HECHO (nota sobre numeración en `CONTEXTO`):** En el archivo `docs/CONTEXTO_PROYECTO_ENA.md` local, la **§7** trata sobre documentos oficiales del INEI y la lista de paquetes de arquitectura figura en **§8** (línea 160: 13 paquetes: `testthat`, `survey`, `patchwork`, `shapviz`, `recipes`, `yardstick`, `checkmate`, `pointblank`, `logger`, `lintr`, `tarchetypes`, `quarto`, `httpgd`); adicionalmente `targets`, `duckdb` y `renv` se mencionan en §3/§8/§8.2. (Varios encabezados del código aún citan la numeración anterior `CONTEXTO §7.1`.)

| Paquete | Llamadas `R/`+`_targets` | Llamadas `tests/` | Tipo de llamada | Base R | En `renv.lock` | En tabla arq. CONTEXTO (§8 L160) | Mencionado en CONTEXTO (§3/§8) |
|---|---:|---:|---|:---:|:---:|:---:|:---:|
| `checkmate` | 129 | 0 | `::`; `tar_option_set` | No | Sí | **Sí** | **Sí** |
| `DBI` | 65 | 17 | `::`; `tar_option_set` | No | Sí | No | No |
| `dbplyr` | 1 | 0 | `tar_option_set` | No | Sí | No | No |
| `dplyr` | 2 | 0 | `::`; `tar_option_set` | No | Sí | No | No |
| `duckdb` | 7 | 1 | `::`; `tar_option_set` | No | Sí | No | **Sí** |
| `fs` | 14 | 0 | `::`; `tar_option_set` | No | Sí | No | No |
| `here` | 17 | 28 | `::`; `tar_option_set` | No | Sí | No | No |
| `logger` | 5 | 0 | `::`; `tar_option_set` | No | Sí | **Sí** | **Sí** |
| `pointblank` | 29 | 0 | `::`; `tar_option_set` | No | Sí | **Sí** | **Sí** |
| `stats` | 0 | 1 | `::` | **Sí** | No | No | No |
| `targets` | 1 | 0 | `library` | No | Sí | No | **Sí** |
| `testthat` | 0 | 288 | `::` | No | Sí | **Sí** | **Sí** |
| `tibble` | 22 | 18 | `::`; `tar_option_set` | No | Sí | No | No |
| `tidyselect` | 17 | 0 | `::` | No | Sí | No | No |
| `tools` | 0 | 2 | `::` | **Sí** | No | No | No |
| `utils` | 9 | 3 | `::` | **Sí** | No | No | No |
| `withr` | 0 | 26 | `::` | No | Sí | No | No |
| `yaml` | 5 | 2 | `::`; `tar_option_set` | No | Sí | No | No |

- **HECHO adicional:** `tidyselect` se invoca 17 veces vía `tidyselect::all_of` (`R/12_poblacion.R`, `R/utils_validacion.R`), está en `renv.lock`, pero no figura en `tar_option_set(packages = ...)` (`_targets.R:7-11`).

### 4e. SQL construido dinámicamente en R (`rev_e_sql_dinamico.csv`)

- **HECHO:** Se detectaron **61 llamadas** de construcción de SQL con `paste`/`paste0`/`sprintf` en `R/*.R` (**47 expresiones SQL externas** y `14` llamadas `paste`/`paste0` anidadas dentro de `sprintf`). Hay **0 llamadas a `glue`**, **0 en `_targets.R`** y **0 consultas con enlace de parámetros `params =`**.

| Archivo | Llamadas totales | Externas | Anidadas | Mecanismos de paso de parámetros observados (detalle línea por línea en `rev_e_sql_dinamico.csv`) |
|---|---:|---:|---:|---|
| `R/10_ingesta.R` | 9 | 7 | 2 | `sprintf` con `DBI::dbQuoteIdentifier()` (`L106,110,114-121,124,132-143,203,209`), `interno_escapar_sql()` para ruta CSV (`L128,132-143`) y `as.integer()` para años (`L130`) |
| `R/11_armonizar.R` | 9 | 9 | 0 | 5 `paste` literales (`L9-31`); `dbQuoteIdentifier` (`L39-43`); `interno_escapar_sql` (`L98`); **sin `dbQuoteIdentifier`**: `sprintf("... FROM %s", tb)` (`L45`) y `paste("... FROM", v)` (`L131`) |
| `R/12_poblacion.R` | 11 | 7 | 4 | `interno_escapar_sql` (`L35-38,278-284`), `dbQuoteIdentifier` (`L119-128,144,206-217,242-243,278-284`), `%.15g` numérico validado (`L144`), `paste` de expresiones internas (`L245-247`) |
| `R/13_calidad_produccion.R` | 9 | 6 | 3 | `interno_escapar_sql` (`L39-76,136-139,195-204,205-208`), `as.integer`/`as.numeric` con `%d`/`%.15g` (`L39-76,144-179`), `paste` literal (`L109-119`) |
| `R/utils_armonizacion.R` | 18 | 13 | 5 | 9 `paste` literales (`L48-62,91-96,127-133,146-158,160-171,235-258`); `sql_join_llave_ua()` (`L7,73-82,97-126`); `sprintf` con vector fijo `nms` (`L68,69-72`) |
| `R/utils_io.R` | 5 | 5 | 0 | `sprintf` con `memory_limit` validado por regex (`L15`), `as.integer(threads)` (`L16`), `dbQuoteIdentifier` + `interno_escapar_sql` (`L218`), `interno_escapar_sql` + constante/choice (`L234-237`), y **`filtro_sql` interpolado directo** (`L219`) |

### 4f. Robustez, reproducibilidad y validaciones (`rev_f_*.csv`)

- **HECHO (patrones de riesgo en `R/` y `_targets.R`, `rev_f_robustez_hallazgos.csv` y `rev_f_codigo_comentado.csv`):**
  - `setwd(`: **0** · Rutas absolutas (`"C:/"`, `"/Users"`, etc.): **0** · `Sys.setenv`: **0** · `set.seed`: **0** · `Sys.time`/`Sys.Date`: **0** · `system2`/`system`/`shell`: **0** · `browser(`: **0** · `print(` de depuración: **0** · `TODO`/`FIXME`/`XXX`/`HACK`: **0**.
  - Líneas de código comentado (heurística de sintaxis R en comentarios): **0** en los 8 archivos (`R/*.R` y `_targets.R`).
  - Nota factual: `semilla_global: 42` existe en `config/config.yml:10`; en las etapas 10–13 implementadas no hay llamadas a `set.seed()`.

- **HECHO (validaciones en `R/`, `rev_f_validaciones_funciones.csv`):**
  - Totales en 62 funciones: `checkmate::` = **128**, `pointblank::` = **28**, `stop(` = **22**, `interno_assert_columna` = **3**, `match.arg` = **2**, `try(` = **1** (`R/11_armonizar.R:119`, para `DETACH raw_db` en `on.exit`), `tryCatch` = **0**, `stopifnot` = **0**.
  - **Lista de las 24 de 62 funciones de `R/` SIN ninguna validación explícita de argumentos** (`checkmate::`, `stopifnot`, `match.arg`, `interno_assert_columna` = 0; solo lista factual, sin juicio):
    1. `R/11_armonizar.R`: `materializar_tablas_db` (`L7`, `stop=1`), `exportar_salidas_armonizacion` (`L53`), `contar` (`L131`, anidada).
    2. `R/12_poblacion.R`: `interno_detectar_prohibidas` (`L6`), `interno_ctx_12` (`L14`), `interno_resolver_csv_12` (`L25`), `interno_agregar_regla_dominio` (`L42`, `pointblank=5`), `verificar_invariantes_f1_f5` (`L101`, `stop=4`), `validar_dataset_pointblank` (`L148`, `stop=3`, `pointblank=9`), `exportar_cascada_poblacion` (`L197`), `exportar_na_poblacion` (`L233`).
    3. `R/13_calidad_produccion.R`: `interno_contar_reglas_13` (`L108`).
    4. `R/utils_armonizacion.R`: `sql_join_llave_ua` (`L5`), `auditar_conflictos_ua` (`L44`), `auditar_correcciones_43b` (`L90`), `auditar_armonizacion_43c` (`L144`), `validar_tablas_armonizadas` (`L175`, `stop=3`), `validar_cultivo_armonizado` (`L225`, `stop=3`).
    5. `R/utils_io.R`: `interno_duckdb_memoria` (`L32`), `cerrar_duckdb` (`L193`), `formatear_item` (`L246`, anidada).
    6. `R/utils_validacion.R`: `interno_res_validacion` (`L13`, `stop=1`), `interno_fallos_pointblank` (`L31`), `interno_fila_esquema` (`L224`).

### 4g. Números mágicos `!= {0, 1, -1, 2}` (`rev_g_numeros_magicos.csv`)

- **HECHO:** Se detectaron **132 literales numéricos** distintos de `0`, `1`, `-1` y `2`: **26 en `R/`** (`15` cuyo valor numérico existe en `config/*.yml`, `11` fuera de `config/`) y **106 en `sql/`** (`83` presentes en `config/`, `23` fuera de `config/`).

| Ámbito / Archivo | Total | Valor presente en `config/` | Valor ausente en `config/` | Principales literales observados |
|---|---:|---:|---:|---|
| `R/10_ingesta.R` | 2 | 0 | 2 | `0x1fL` (31), `0x8bL` (139) en `L42` (cabecera GZIP) |
| `R/12_poblacion.R` | 6 | 4 | 2 | `-Inf`, `Inf` (`L48-49`); `100`, `4` en `round(100*..., 4)` (`L220,226`) |
| `R/13_calidad_produccion.R` | 1 | 1 | 0 | `2023L` (`L17`, cota superior en `assert_int`) |
| `R/utils_armonizacion.R` | 8 | 6 | 2 | `500` (`L193`), `2021L` (`L204,209`), `89` (`L207`), `0.01` (`L208`), `2018L` (`L209`), `3L` (`L210`), `25` (`L212`) |
| `R/utils_io.R` | 3 | 3 | 0 | `4L` (`L12,22,28`, hilos por defecto DuckDB) |
| `R/utils_validacion.R` | 6 | 1 | 5 | `-Inf`, `Inf` (`L42,201,260-261`); `5L` (`L100`, `head(..., 5L)`) |
| `sql/01_llave_ua.sql` | 17 | 17 | 0 | Años `2015..2025` (`L13,15,23,40,79,80`), `3` (`L77`) |
| `sql/02_superficies_ua.sql` | 57 | 38 | 19 | Años (`2015,2018,2022,2023,2025`), `1000.0`, `10000.0`, `0.001`, `0.0001`, `9000` (`L99`), `500` (`L116`), precisiones `DECIMAL(18, 3/4/6/8)` |
| `sql/03_variables_ua.sql` | 6 | 6 | 0 | `2021` (`L18,20,24`), `2018` (`L24`), `89` (`L25`), `3` (`L29`) |
| `sql/04_superficie_cultivo.sql` | 10 | 8 | 2 | `2015`, `2018`, `1000.0` (`L16,18`), `0.0001` (`L33,37`), `10.0` (`L34,39`) |
| `sql/05_titular_ua.sql` | 7 | 6 | 1 | `15`, `100` (`L14`), `99` (`L18`), `10` (`L19`), `2021` (`L24`), `9` (`L25`), `7` (`L26`) |
| `sql/06_insumos_cap200e.sql` | 3 | 3 | 0 | `2025` (`L20`), `2015`, `2024` (`L21`) |
| `sql/07_cultivo_variables.sql` | 6 | 5 | 1 | `4` (`L25`), `7` (`L28,33`), `8` (`L34`), `3` (`L39`), `1000.0` (`L51`) |
| `sql/08_cultivo_armonizado.sql` | 0 | 0 | 0 | — |

- **HECHO adicional:** En algunos casos el valor numérico aparece en `config/` bajo otra clave distinta (p. ej. `4` en `round(..., 4)` de `R/12_poblacion.R:220` coincide numéricamente con `config.yml:duckdb.threads`, y `100` de porcentaje con `P1104_A.max`). El detalle completo de cada coincidencia está en `rev_g_numeros_magicos.csv`.

### 4h. Trazabilidad en código (`rev_h_trazabilidad_archivos.csv`, `rev_h_trazabilidad_funciones.csv`)

- **HECHO (por archivo, `R/`, `_targets.R` y `sql/`):** Se reportan tanto el conteo de prefijo estricto (`# DEC §` / `-- DEC §` y `# CORR-` / `-- CORR-`) como el total de menciones en comentarios (`DEC [vX.Y] [(]§` y `CORR-NN`).

| Archivo | Prefijo `#/-- DEC §` | Prefijo `#/-- CORR-` | Menciones `DEC §` | Menciones `CORR-NN` |
|---|---:|---:|---:|---:|
| `R/10_ingesta.R` | 3 | 0 | 7 | 10 |
| `R/11_armonizar.R` | 0 | 0 | 1 | 1 |
| `R/12_poblacion.R` | 2 | 0 | 6 | 6 |
| `R/13_calidad_produccion.R` | 0 | 0 | 2 | 0 |
| `R/utils_armonizacion.R` | 0 | 0 | 3 | 1 |
| `R/utils_io.R` | 0 | 0 | 4 | 1 |
| `R/utils_validacion.R` | 0 | 0 | 7 | 0 |
| `_targets.R` | 0 | 1 | 0 | 2 |
| `sql/01_llave_ua.sql` | 4 | 1 | 9 | 8 |
| `sql/02_superficies_ua.sql` | 6 | 3 | 8 | 12 |
| `sql/03_variables_ua.sql` | 6 | 0 | 8 | 0 |
| `sql/04_superficie_cultivo.sql` | 1 | 1 | 3 | 4 |
| `sql/05_titular_ua.sql` | 4 | 0 | 6 | 2 |
| `sql/06_insumos_cap200e.sql` | 3 | 0 | 5 | 0 |
| `sql/07_cultivo_variables.sql` | 9 | 0 | 13 | 9 |
| `sql/08_cultivo_armonizado.sql` | 1 | 0 | 7 | 0 |

- **HECHO (funciones de `R/` sin ninguna referencia `DEC`/`CORR` ni en cuerpo ni en bloque de comentario inmediato anterior):** **43 de 62 funciones** (`rev_h_trazabilidad_funciones.csv`):
  - `R/10_ingesta.R` (3/6): `leer_columnas_ingesta`, `leer_encabezado_csv`, `validar_encabezado_ingesta`.
  - `R/11_armonizar.R` (5/5): `materializar_tablas_db`, `exportar_salidas_armonizacion`, `abrir_conexion_armonizacion`, `ejecutar_armonizacion_ua`, `contar`.
  - `R/12_poblacion.R` (8/12): `interno_detectar_prohibidas`, `interno_ctx_12`, `interno_resolver_csv_12`, `interno_abrir_vista_parquet`, `interno_agregar_regla_dominio`, `exportar_cascada_poblacion`, `exportar_na_poblacion`, `construir_dataset_modelo`.
  - `R/13_calidad_produccion.R` (3/5): `leer_calidad`, `interno_cargar_medianas_13`, `interno_contar_reglas_13`.
  - `R/utils_armonizacion.R` (6/8): `sql_join_llave_ua`, `ejecutar_sql_archivo`, `cargar_vistas_armonizacion`, `auditar_conflictos_ua`, `auditar_correcciones_43b`, `validar_tablas_armonizadas`.
  - `R/utils_io.R` (13/16): `interno_escapar_sql`, `interno_aplicar_limites_duckdb`, `interno_limites_desde_cfg`, `interno_duckdb_memoria`, `ruta_proyecto`, `asegurar_directorio`, `ruta_resultados`, `abrir_duckdb`, `cerrar_duckdb`, `leer_parquet_duckdb`, `escribir_parquet_duckdb`, `generar_diccionario_variables` (nota: `CORR-15` está en el separador de sección `L242`, con línea en blanco en `L243`), `formatear_item`.
  - `R/utils_validacion.R` (5/10): `interno_assert_columna`, `interno_res_validacion`, `interno_fallos_pointblank`, `validar_conteo_filas`, `interno_fila_esquema`.

### 4i. Tests (`rev_i_tests_resumen.csv`, `rev_i_funciones_en_tests.csv`)

- **HECHO (por archivo de test):**

| Archivo de test | `test_that` | Llamadas `expect_*` (AST) | Aserciones ejecutadas (`passed`) | `failed` | `skipped` | `error` |
|---|---:|---:|---:|---:|---:|---:|
| `tests/testthat/helper-armonizar.R` | 0 | 0 | 0 | 0 | 0 | 0 |
| `tests/testthat/test-10_ingesta.R` | 3 | 31 | 31 | 0 | 0 | 0 |
| `tests/testthat/test-11_armonizar.R` | 6 | 28 | 28 | 0 | 0 | 0 |
| `tests/testthat/test-11_armonizar_43c.R` | 7 | 33 | 33 | 0 | 0 | 0 |
| `tests/testthat/test-12_poblacion.R` | 4 | 25 | 25 | 0 | 0 | 0 |
| `tests/testthat/test-12_trazabilidad_y_contratos.R` | 4 | 28 | 146 | 0 | 0 | 0 |
| `tests/testthat/test-13_calidad.R` | 2 | 23 | 23 | 0 | 0 | 0 |
| `tests/testthat/test-utils_io.R` | 5 | 42 | 42 | 0 | 0 | 0 |
| `tests/testthat/test-utils_validacion.R` | 6 | 41 | 41 | 0 | 0 | 0 |
| **TOTAL** | **37** | **251** | **369** | **0** | **0** | **0** |

- **HECHO (funciones de `R/` cuyo nombre NO aparece en ningún archivo de `tests/testthat/*.R`):** **30 de 62 funciones** (`28` `top_level` —de ellas `13` con prefijo `interno_`— y `2` anidadas; detalle completo en `rev_i_funciones_en_tests.csv`):
  - `R/10_ingesta.R` (3): `leer_encabezado_csv`, `validar_encabezado_ingesta`, `construir_sql_fuente_ingesta`.
  - `R/11_armonizar.R` (4): `materializar_tablas_db`, `exportar_salidas_armonizacion`, `abrir_conexion_armonizacion`, `contar` (anidada).
  - `R/12_poblacion.R` (7): `interno_detectar_prohibidas`, `interno_ctx_12`, `interno_resolver_csv_12`, `interno_abrir_vista_parquet`, `interno_agregar_regla_dominio`, `verificar_invariantes_f1_f5`, `construir_where_f5_f6`.
  - `R/13_calidad_produccion.R` (2): `interno_cargar_medianas_13`, `interno_contar_reglas_13`.
  - `R/utils_armonizacion.R` (4): `sql_join_llave_ua`, `ejecutar_sql_archivo`, `auditar_armonizacion_43c`, `validar_tablas_armonizadas`.
  - `R/utils_io.R` (6): `interno_escapar_sql`, `interno_aplicar_limites_duckdb`, `interno_limites_desde_cfg`, `interno_duckdb_memoria`, `asegurar_directorio`, `formatear_item` (anidada).
  - `R/utils_validacion.R` (4): `interno_assert_columna`, `interno_res_validacion`, `interno_fallos_pointblank`, `interno_fila_esquema`.

### 4j. `renv::status()`, `lintr` por archivo y `covr` (`rev_j_*.csv`)

- **HECHO (`renv::status()` literal, `rev_j_renv_status.csv`):**
  ```text
  No issues found -- the project is in a consistent state.
  ```
- **HECHO (`lintr` por archivo, `rev_j_lintr_archivos.csv`):** `0` avisos en cada uno de los 17 archivos evaluados (`R/*.R` = 7, `_targets.R` = 1, `tests/testthat/*.R` = 9; suma total = `0`; `lintr` 3.4.0 con `.lintr`: `line_length_linter(100)`, `object_usage_linter = NULL`).
- **HECHO (`covr`, `rev_j_entorno.csv`):** **`no disponible`** (`requireNamespace("covr", quietly = TRUE)` devolvió `FALSE`; no instalado).
- **HECHO (versiones de entorno):** `R version 4.6.1 (2026-06-24 ucrt)`, `renv 1.3.1`, `testthat 3.3.2`, `lintr 3.4.0`.

---

## 5. Paquetes de código literal y verificación byte a byte (HECHO)

Generados por `diagnosticos/80_empaquetar_codigo.R` en `diagnosticos/cache/revision_codigo/` (excluidos de Git vía `.gitignore`). Para respetar el límite de `~1,500` líneas por paquete sin partir ningún archivo, `REV_1_base` (1,729 líneas fuente) se dividió en `REV_1a_base.md` y `REV_1b_base.md`, y `REV_5_tests` (1,446 líneas fuente + encabezados `~1,510`) se dividió en `REV_5a_tests.md` y `REV_5b_tests.md`.

### 5.1 Resumen por paquete (`rev_paquetes_resumen.csv`)

| Paquete | Archivos | Líneas del paquete | Bytes del paquete | Fidelidad byte a byte |
|---|---:|---:|---:|:---:|
| `REV_1a_base.md` (`config/*.yml`, `_targets.R`) | 5 | 920 | 32,713 | `TRUE` |
| `REV_1b_base.md` (`R/utils_*.R`) | 3 | 867 | 41,854 | `TRUE` |
| `REV_2_ingesta.md` (`R/10_ingesta.R`) | 1 | 236 | 9,482 | `TRUE` |
| `REV_3_armonizacion.md` (`R/11_armonizar.R`, `sql/*.sql`) | 9 | 722 | 34,232 | `TRUE` |
| `REV_4_poblacion_calidad.md` (`R/12_poblacion.R`, `R/13_calidad_produccion.R`) | 2 | 534 | 26,481 | `TRUE` |
| `REV_5a_tests.md` (`helper`, `test-10`, `test-11*`) | 4 | 682 | 34,867 | `TRUE` |
| `REV_5b_tests.md` (`test-12*`, `test-13`, `test-utils_*`) | 5 | 828 | 41,077 | `TRUE` |
| **TOTAL (7 paquetes)** | **29** | **4,789** | **220,706** | **7/7 `TRUE`** |

### 5.2 MD5 y verificación byte a byte por archivo fuente (`rev_paquetes_fidelidad.csv`)

| Paquete | Archivo fuente | Líneas | Bytes | MD5 original (= reconstruido) | Idéntico byte a byte |
|---|---|---:|---:|---|:---:|
| `REV_1a_base.md` | `config/calidad.yml` | 15 | 1,038 | `110225684d10b42d02704bbf657bfa4a` | `TRUE` |
| `REV_1a_base.md` | `config/columnas_ingesta.yml` | 262 | 6,444 | `78a2724ceaf9121191eec7a81c826dff` | `TRUE` |
| `REV_1a_base.md` | `config/config.yml` | 73 | 2,484 | `aafacbaf4695ad43669238fb8eedf2b2` | `TRUE` |
| `REV_1a_base.md` | `config/variables.yml` | 356 | 11,136 | `9946ff7faac057d1506c8ad244ed7575` | `TRUE` |
| `REV_1a_base.md` | `_targets.R` | 179 | 5,446 | `e14440b86cd680951d76ca792dd6b167` | `TRUE` |
| `REV_1b_base.md` | `R/utils_armonizacion.R` | 271 | 13,755 | `1bbd21d048c3f5cba0cc7cae4df83b59` | `TRUE` |
| `REV_1b_base.md` | `R/utils_io.R` | 282 | 11,049 | `199174540454d066adea4533335a1574` | `TRUE` |
| `REV_1b_base.md` | `R/utils_validacion.R` | 291 | 11,436 | `e363ee849d181f408b3d480dbc45510e` | `TRUE` |
| `REV_2_ingesta.md` | `R/10_ingesta.R` | 225 | 7,873 | `120f7c3b87a3a84fa19cbcc33fde5d30` | `TRUE` |
| `REV_3_armonizacion.md` | `R/11_armonizar.R` | 162 | 6,657 | `15d63a31f834576ccf1535a9863f4d2d` | `TRUE` |
| `REV_3_armonizacion.md` | `sql/01_llave_ua.sql` | 87 | 3,970 | `18a8d701eb4b8fcacf1a08354adc4f49` | `TRUE` |
| `REV_3_armonizacion.md` | `sql/02_superficies_ua.sql` | 131 | 5,370 | `961ce4260e30beda1f27bba6e49e7ba5` | `TRUE` |
| `REV_3_armonizacion.md` | `sql/03_variables_ua.sql` | 61 | 3,022 | `e2b12beefdf973c877df3af86c958dc4` | `TRUE` |
| `REV_3_armonizacion.md` | `sql/04_superficie_cultivo.sql` | 40 | 1,611 | `1d75c463d8da6695e1cbe32709a3fbfe` | `TRUE` |
| `REV_3_armonizacion.md` | `sql/05_titular_ua.sql` | 43 | 2,011 | `76b26a5c7d54568f3bd08977cc674c35` | `TRUE` |
| `REV_3_armonizacion.md` | `sql/06_insumos_cap200e.sql` | 22 | 1,258 | `20d34c70418dd96265901a0c890dd537` | `TRUE` |
| `REV_3_armonizacion.md` | `sql/07_cultivo_variables.sql` | 56 | 2,870 | `0bcc339329159739939ce6547fdb9e9f` | `TRUE` |
| `REV_3_armonizacion.md` | `sql/08_cultivo_armonizado.sql` | 61 | 1,985 | `a4e2f9ac0edc9719bc484fc431170491` | `TRUE` |
| `REV_4_poblacion_calidad.md` | `R/12_poblacion.R` | 298 | 13,552 | `26654bc533eb105e8781bfc7b2505360` | `TRUE` |
| `REV_4_poblacion_calidad.md` | `R/13_calidad_produccion.R` | 219 | 9,369 | `6679820798cc78fa86ad339b84a425af` | `TRUE` |
| `REV_5a_tests.md` | `tests/testthat/helper-armonizar.R` | 90 | 2,869 | `e4fe4d54af9105163548c2487640ef0c` | `TRUE` |
| `REV_5a_tests.md` | `tests/testthat/test-10_ingesta.R` | 157 | 6,369 | `9e09f4fe3557c88d7b5680c05590fe26` | `TRUE` |
| `REV_5a_tests.md` | `tests/testthat/test-11_armonizar.R` | 183 | 9,282 | `7039db9e66f4d460e6ba93ffab46df90` | `TRUE` |
| `REV_5a_tests.md` | `tests/testthat/test-11_armonizar_43c.R` | 223 | 11,613 | `a7a1d21317d8d8cf1470261ec4dced` | `TRUE` |
| `REV_5b_tests.md` | `tests/testthat/test-12_poblacion.R` | 173 | 7,689 | `7579e64d38bb69bdde41d0afbc3e03b0` | `TRUE` |
| `REV_5b_tests.md` | `tests/testthat/test-12_trazabilidad_y_contratos.R` | 159 | 7,559 | `d60cd3a5a5d19a11559c960c93f864a2` | `TRUE` |
| `REV_5b_tests.md` | `tests/testthat/test-13_calidad.R` | 124 | 6,616 | `38be69bcb6d342a48d3f52b7b66efc8d` | `TRUE` |
| `REV_5b_tests.md` | `tests/testthat/test-utils_io.R` | 137 | 5,866 | `1c1e457a733afbd1b7e50abe53b2cdfe` | `TRUE` |
| `REV_5b_tests.md` | `tests/testthat/test-utils_validacion.R` | 200 | 7,582 | `675d17bddd5bb31d072cf35ea5031a01` | `TRUE` |

---

## 6. Autochequeo frente a reglas del proyecto (INTERPRETACIÓN)

> **Nota:** Esta sección es **INTERPRETACIÓN** basada exclusivamente en las métricas objetivas `a–j`. No constituye un veredicto de calidad; Claude la contrastará directamente contra los paquetes `REV_*.md`.

| Regla del proyecto (medible) | Autochequeo | Evidencia objetiva (archivo:línea o CSV) |
|---|:---:|---|
| Solo R (sin dependencia de Python en pipeline ni revisión) | `cumple` | `rev_a_archivos.csv`: 29 archivos `.R`/`.sql`/`.yml`; `rev_f_robustez_hallazgos.csv`: `0` llamadas a `system2`/`shell`; scripts `80` y `81` 100% R. |
| Ningún archivo `> ~300` líneas | `duda` | `rev_a_archivos.csv`: `0` archivos `.R`/`.sql` superan 300 (máx. `R/12_poblacion.R`: 298, `R/utils_validacion.R`: 291), pero `config/variables.yml` tiene **356** líneas (YAML declarativo). |
| Funciones cortas (`<= ~100` líneas) | `cumple` | `rev_b_funciones.csv`: `0/62` funciones `> 100` líneas; máxima `aplicar_reglas_calidad` (`R/13_calidad_produccion.R:124-219`, 96 líneas). |
| Cero redundancia de código (bloques `>= 6` líneas) | `duda` | `rev_c_bloques_repetidos.csv`: `0` bloques exactos `>= 6` líneas en R y SQL. Sin embargo, `rev_g_numeros_magicos.csv` y `rev_c_literales_texto.csv` muestran reglas/constantes repetidas entre capas (p. ej. `10.0 * P104_SUP_ha` en `sql/04_superficie_cultivo.sql:34,39` y `R/13_calidad_produccion.R:49,152`; `"ex_ante"` 10× en 3 archivos; `"3GB"`/`4L` 3× en `R/utils_io.R:12,22,28`). |
| Sin `library()`/`require()` dentro de funciones; uso de `pkg::fn` | `cumple` | `rev_d_dependencias_llamadas.csv`: `0` llamadas a `library()`/`require()` dentro de funciones; única `library(targets)` en `_targets.R:5`. |
| Paquetes usados presentes en `renv.lock` y entorno reproducible | `cumple` | `rev_d_dependencias_paquetes.csv`: `15/15` paquetes no-base están en `renv.lock`; `rev_j_renv_status.csv`: `No issues found -- the project is in a consistent state.` |
| Paquetes alineados con la lista de `CONTEXTO` (§7/§8) | `duda` | `rev_d_dependencias_paquetes.csv`: en `docs/CONTEXTO_PROYECTO_ENA.md` la lista está en §8 L160 (no §7). `9` paquetes no-base de infraestructura/tests (`DBI`, `dbplyr`, `dplyr`, `fs`, `here`, `tibble`, `tidyselect`, `withr`, `yaml`) están en `renv.lock` pero no figuran en esa tabla resumida; además `tidyselect` no está en `tar_option_set(packages = ...)` (`_targets.R:7-11`). |
| Construcción segura de SQL dinámico | `duda` | `rev_e_sql_dinamico.csv`: `0` consultas usan `params =`; en la mayoría de los 47 sitios externos se usa `dbQuoteIdentifier`/`interno_escapar_sql`/cast numérico, pero hay interpolaciones sin `dbQuoteIdentifier` en `R/11_armonizar.R:45` (`tb`), `R/11_armonizar.R:131` (`v`) y cláusula `filtro_sql` directa en `R/utils_io.R:219`. |
| Reproducibilidad e higiene (sin `setwd`, rutas absolutas, `browser`, `print`, `TODO`, código comentado) | `cumple` | `rev_f_robustez_hallazgos.csv`: `0` hallazgos en las 9 categorías; `rev_f_codigo_comentado.csv`: `0` líneas de código comentado. |
| Validaciones defensivas de argumentos | `duda` | `rev_f_validaciones_funciones.csv`: `38/62` funciones tienen validación explícita (`128` `checkmate::`, `28` `pointblank::`, `22` `stop(`), pero `24/62` no tienen validación explícita de argumentos (incluidas funciones no internas en `R/11`, `R/12`, `R/utils_armonizacion.R` y `cerrar_duckdb` en `R/utils_io.R:193`). |
| Externalización de parámetros en `config/` (sin números mágicos) | `duda` | `rev_g_numeros_magicos.csv`: `132` literales `!= {0,1,-1,2}` (`26` en `R/`, `106` en `sql/`). Varios valores de negocio están en `config/*.yml` pero también codificados literalmente en `sql/*.sql` (años, `500`, `89`, `15–100`, `0.0001`, `10.0`) y en `R/utils_armonizacion.R:193-212` (`500`, `2021L`, `89`, `0.01`, `2018L`, `3L`, `25`). |
| Trazabilidad en código (`# DEC §` / `# CORR-`) | `duda` | `rev_h_trazabilidad_archivos.csv` y `rev_h_trazabilidad_funciones.csv`: `43/62` funciones de `R/` sin referencia directa en cuerpo/encabezado inmediato; `R/13_calidad_produccion.R` tiene `0` menciones literales `CORR-`; encabezados de `_targets.R:3`, `R/11_armonizar.R:3`, `R/12_poblacion.R:3`, `config/config.yml:6` y `config/variables.yml:7` citan `DEC v1.1.2` y `CONTEXTO §7.1`. |
| Tests automatizados | `duda` | `rev_i_tests_resumen.csv`: `369/369` aserciones pasan (`0` fallos). Sin embargo, `rev_i_funciones_en_tests.csv` muestra `30/62` funciones de `R/` ausentes por nombre en `tests/testthat/*.R` y `covr` no está disponible (`rev_j_entorno.csv`). |
| Estilo y análisis estático (`lintr`) | `cumple` | `rev_j_lintr_archivos.csv`: `0` avisos en 17/17 archivos (bajo `.lintr` vigente, que desactiva `object_usage_linter` y excluye `diagnosticos/`, `legacy/` y `renv/`). |

---

## 7. Lo NO verificado

1. **Cobertura real de líneas y ramas:** `covr` no está instalado (`no disponible`); las `30` funciones cuyo nombre no aparece en `tests/` pueden ejecutarse indirectamente desde orquestadores o tener ramas sin ejercitar.
2. **Corrección semántica y conformidad lógica con `DECISIONES` v1.2:** No se evaluó si las fórmulas, filtros, uniones SQL, reglas anti-fuga o contratos son científicamente correctos; eso corresponde a la revisión de Claude sobre `REV_1a`–`REV_5b`.
3. **Ejecución de `tar_make()` y comportamiento sobre datos reales:** Prohibido en esta tarea; no se midieron tiempos reales, consumo de memoria DuckDB, concurrencia ni regeneración de artefactos.
4. **Calidad/estilo de `sql/*.sql` y `config/*.yml`:** `lintr` solo cubre archivos `.R`; no se aplicó un linter SQL ni un validador de esquema YAML más allá de las pruebas existentes.
5. **Duplicación semántica o bloques `< 6` líneas:** La métrica `4c` solo detecta repeticiones exactas normalizadas de `>= 6` líneas no triviales consecutivas; no mide duplicación de menor longitud ni lógica duplicada escrita de forma distinta (p. ej. SQL vs R).
6. **Literales numéricos dentro de cadenas SQL embebidas en `R/`:** En `4g`, el análisis de `R/` inspeccionó tokens `NUM_CONST` del AST de R; los números dentro de `STR_CONST` (consultas SQL escritas como texto dentro de `R/utils_armonizacion.R` o `R/12_poblacion.R`) no se re-tokenizaron como SQL.
7. **Etapas posteriores (`R/20`–`R/60`, `paper/`, `reporte/`) y carpetas históricas (`legacy/`, `diagnosticos/`):** Fuera del alcance de la tarea 4.5c.

---

## Anexo: Índice de salidas CSV generadas (`diagnosticos/salidas/rev_*.csv`)

1. `rev_a_archivos.csv` — líneas, bytes y marca `> 300` por archivo (29 filas).
2. `rev_b_funciones.csv` — funciones en `R/` vía `parse`/`getParseData` (62 filas).
3. `rev_c_bloques_repetidos.csv` — bloques `>= 6` líneas no triviales repetidos (0 filas).
4. `rev_c_literales_texto.csv` — literales de texto repetidos `>= 3` veces en `R/` (14 filas).
5. `rev_d_dependencias_llamadas.csv` — todas las llamadas `pkg::fn`, `library()` y `tar_option_set` por archivo y línea.
6. `rev_d_dependencias_paquetes.csv` — resumen por paquete vs `renv.lock` y `CONTEXTO` (18 filas).
7. `rev_e_sql_dinamico.csv` — sitios con SQL construido vía `paste`/`paste0`/`sprintf`/`glue` (61 filas: 47 externas, 14 anidadas).
8. `rev_f_robustez_hallazgos.csv` — hallazgos de `setwd`, rutas absolutas, `set.seed`, etc. (0 filas).
9. `rev_f_codigo_comentado.csv` — conteo de líneas de código comentado por archivo (8 filas).
10. `rev_f_validaciones_funciones.csv` — conteo de validaciones y bandera de validación de argumentos por función (62 filas).
11. `rev_g_numeros_magicos.csv` — literales numéricos `!= {0, 1, -1, 2}` en `R/` y `sql/` contrastados con `config/` (132 filas).
12. `rev_h_trazabilidad_archivos.csv` — referencias `DEC §` y `CORR-` por archivo (29 filas).
13. `rev_h_trazabilidad_funciones.csv` — referencias `DEC §` y `CORR-` por función de `R/` (62 filas).
14. `rev_i_tests_resumen.csv` — `test_that`, `expect_*` AST y aserciones ejecutadas por archivo de test (9 filas).
15. `rev_i_funciones_en_tests.csv` — presencia de cada función de `R/` en `tests/testthat/*.R` (62 filas).
16. `rev_j_renv_status.csv` — salida literal de `renv::status()`.
17. `rev_j_lintr_archivos.csv` — conteo de avisos `lintr` por archivo (17 filas).
18. `rev_j_entorno.csv` — versiones de `R`, `renv`, `testthat`, `lintr` y estado de `covr`.
19. `rev_paquetes_resumen.csv` — líneas, bytes y estado de verificación de los 7 paquetes `REV_*.md`.
20. `rev_paquetes_fidelidad.csv` — verificación byte a byte y MD5 de las 29 fuentes empaquetadas.
