# Informe Paso 4.1: Base Común (`config/` y `R/utils_*.R`)

- **Proyecto:** Ciencia de Datos – Encuesta Nacional Agropecuaria (ENA Perú 2015–2025)
- **Raíz del proyecto:** `C:/Users/pc/Downloads/data_science/Data_Science_`
- **Fecha de ejecución:** `2026-12-01`
- **Herramientas utilizadas:** R `4.6.1` (`renv`, `yaml`, `DBI`, `duckdb`, `checkmate`, `pointblank`, `testthat`, `lintr`, `here`, `fs`, `tibble`, `tidyselect`, `withr`) y `git` (cero Python, cero `arrow`)
- **Documento normativo aplicado:** `docs/DECISIONES_VARIABLES_ENA.md` (v1.1, 2026-11-29)

> **Convención de rigor:** Cada afirmación se etiqueta explícitamente como **`HECHO`** (respaldada por salida literal de R, sistema de archivos o `git`) o **`INTERPRETACIÓN`** (decisión o valoración técnica).

---

## 1. Controles Previos (Antes de Actuar)

- **`HECHO`** Se verificó la existencia de `docs/DECISIONES_VARIABLES_ENA.md` (`True`), `.lintr` (`True`) y estado limpio del repositorio antes de crear ningún archivo:
  ```text
  On branch main
  nothing to commit, working tree clean
  ```
- **`HECHO`** Se leyó `renv.lock` (175 paquetes CRAN): `yaml`, `DBI`, `duckdb`, `checkmate`, `pointblank`, `testthat`, `lintr`, `here`, `fs`, `tibble`, `tidyselect` y `withr` están instalados; el paquete `config` no forma parte de `renv.lock`, por lo que `R/utils_io.R` usa `yaml::read_yaml()` sin instalar paquetes nuevos.
- **`INTERPRETACIÓN`** Usar `yaml::read_yaml()` en lugar de `config` cumple la prohibición de instalar paquetes, evita dependencias adicionales y mantiene una lectura explícita y validada de ambos YAML.

---

## 2. Archivos Creados y Cumplimiento de Reglas de Código

- **`HECHO`** Se crearon únicamente los 6 archivos permitidos (más este informe), todos con finales de línea LF (`crlf=False` acorde a `.gitattributes`):

| Archivo | Líneas | Máx. car./línea | Máx. líneas/función | Rol |
|---|---:|---:|---:|---|
| `config/config.yml` | 63 | 91 | — | Rutas, semilla (`42`), límites DuckDB (`3GB`, `4` hilos, `read_only` por defecto), años (`2015:2019, 2021:2025`), partición principal/sensibilidad (DEC §7), umbral `50 ha` sobre `C09` (DEC §2.2), llave UA (DEC §4). |
| `config/variables.yml` | 325 | 171 | — | 28 predictoras (`24` Ex-Ante + `4` Completo) con `nombre`, `bloque`, `nivel`, `tipo`, `valores_validos`, `na_estructural` y `decision`; más `objetivo` (`ORIENTACION_MERCADO`), `diseno_muestral` (`UPM`, `PESO`) y `excluidas` (11 entradas de DEC §5). |
| `R/utils_io.R` | 259 | 100 | 49 | Lectura YAML validada (`leer_config`, `leer_variables`, `obtener_nombres_predictoras`), funciones de ruta (`ruta_proyecto`, `asegurar_directorio`, `ruta_resultados`), DuckDB (`abrir_duckdb` con `read_only = TRUE` por defecto y guardia `origen = "10_ingesta"`, `cerrar_duckdb`) y Parquet vía DuckDB sin `arrow` (`leer_parquet_duckdb`, `escribir_parquet_duckdb`). |
| `R/utils_validacion.R` | 274 | 100 | 56 | Validaciones reutilizables con `checkmate` + `pointblank`: `validar_rango`, `validar_valores_permitidos`, `validar_na_por_anio` (respeta NA estructural sin imputar, DEC §4), `validar_llaves_unicas`, `validar_conteo_filas` y orquestador `validar_esquema_variables`. |
| `tests/testthat/test-utils_io.R` | 135 | 100 | — | Pruebas unitarias en directorio temporal aislado (sin tocar `data/` ni el `.duckdb` existente). |
| `tests/testthat/test-utils_validacion.R` | 182 | 100 | — | Pruebas unitarias de las 5 reglas reutilizables y del orquestador sobre `config/variables.yml`. |

- **`INTERPRETACIÓN`** Todos los archivos R cumplen `≤ 300` líneas (máximo `274`) y todas las funciones cumplen `≤ 100` líneas (máximo `56`), sin lógica repetida (helpers internos `interno_*`) y con comentarios trazables (`# DEC §...`). En `validar_na_por_anio`, el comportamiento por defecto `exigir_100_estructural = TRUE` protege explícitamente la regla de DEC §4 (no imputar NA estructurales de 2018 y 2021).

---

## 3. Verificación Posterior (Salidas Reales de R)

### 3.1 `testthat::test_dir("tests/testthat")`

- **`HECHO`** Salida literal:
  ```text
  === 1. TESTTHAT ===
  ✔ | F W  S  OK | Context

  ✔ |         40 | utils_io [2.0s]
  ✔ |         37 | utils_validacion [4.1s]

  ══ Results ═════════════════════════════════════════════════════════════════════
  Duration: 6.1 s

  [ FAIL 0 | WARN 0 | SKIP 0 | PASS 77 ]
  ```

### 3.2 `lintr::lint_dir("R")` y `lintr::lint_dir("tests/testthat")`

- **`HECHO`** Salida literal:
  ```text
  === 2. LINTR R/ ===
  ℹ No lints found.
  N avisos R/: 0

  === 3. LINTR tests/testthat/ ===
  ℹ No lints found.
  N avisos tests/: 0
  ```

### 3.3 Verificación de `config/variables.yml` (28 predictoras = 24 + 4 con `decision`)

- **`HECHO`** Salida literal:
  ```text
  === 4. VARIABLES.YML ===
  Total predictoras: 28 | ex_ante: 24 | completo: 4 | con decision no vacia: 28
  Objetivo: ORIENTACION_MERCADO | Diseno: UPM, PESO | Excluidas: 11
  ```

---

## 4. Integridad de Activos Protegidos y Estado Git

- **`HECHO`** Activos protegidos sin cambios (`docs/`, `legacy/`, `data/`, `renv.lock`):
  ```text
  data/raw/ENA_2014_2024.csv          | 12595433011 bytes | 11/14/2026 3:21:25 PM
  data/processed/ENA_2015_2025.duckdb |   175910912 bytes | 11/22/2026 10:21:33 PM
  renv.lock                           |      393538 bytes | 11/30/2026 10:37:00 PM
  ```
- **`HECHO`** Salida literal de `git status --short` (previa a la creación de este informe):
  ```text
  ?? R/utils_io.R
  ?? R/utils_validacion.R
  ?? config/config.yml
  ?? config/variables.yml
  ?? tests/testthat/test-utils_io.R
  ?? tests/testthat/test-utils_validacion.R
  ```
- **`HECHO`** Salida literal de `git log --oneline -n 5` (commit de Paso 4.1 **aún NO ejecutado**, a la espera de aprobación del usuario):
  ```text
  cc8f2e9 docs: actualizar contexto (Paso 3 cerrado)
  6be8249 chore: crear estructura del proyecto v2 (Paso 3c)
  48b11d2 build(renv): reparar entorno e instalar paquetes (Paso 3b-3)
  ecc2a24 docs: corregir registro de borrado (Paso 3b-2)
  923e4dc chore: borrar artefactos del pipeline v1 (Paso 3b-2)
  ```
- **`HECHO`** **Hash del commit Paso 4.1:** `PENDIENTE DE APROBACIÓN DEL USUARIO` (se registrará aquí tras ejecutar `git commit -F` con mensaje `feat(base): config y utils (Paso 4.1)` y verificar `git log --oneline`).

---

## 5. Checklist Final

- [x] Controles previos aprobados (`docs/DECISIONES_VARIABLES_ENA.md`, `.lintr`, `git status` limpio).
- [x] Solo R; cero Python, cero `arrow`, cero paquetes instalados.
- [x] No se tocaron `docs/`, `legacy/`, `data/`, `data/processed/ENA_2015_2025.duckdb` ni `renv.lock`, ni se crearon scripts `10_*`.
- [x] `config/config.yml` incluye rutas, semilla global, límites DuckDB (`3GB`, `4` hilos), años (`2015:2019, 2021:2025`), partición temporal (DEC §7) y umbral `50 ha` sobre `C09` (DEC §2.2).
- [x] `config/variables.yml` contiene exactamente **28 predictoras** (`24` Ex-Ante + `4` Completo), todas con campo `decision` no vacío, además de objetivo, excluidas (DEC §5) y diseño muestral (`UPM`, `PESO`).
- [x] `R/utils_io.R` y `R/utils_validacion.R` cumplen `≤ 300` líneas por archivo y `≤ 100` líneas por función, con comentarios `# DEC §...`.
- [x] `testthat::test_dir("tests/testthat")`: `PASS 77 | FAIL 0 | WARN 0 | SKIP 0`.
- [x] `lintr::lint_dir("R")` y `lintr::lint_dir("tests/testthat")`: `0` avisos.
- [ ] Commit `feat(base): config y utils (Paso 4.1)` con `git commit -F` y hash verificado en `git log --oneline` (**pendiente de aprobación del usuario**).
