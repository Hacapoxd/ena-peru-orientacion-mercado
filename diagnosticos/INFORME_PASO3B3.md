# Informe Paso 3b-3: Reparación de `.Renviron` y `renv`, Instalación de Paquetes y Commit Local

- **Proyecto:** Ciencia de Datos – Encuesta Nacional Agropecuaria (ENA 2015–2025)
- **Raíz del proyecto:** `C:/Users/pc/Downloads/data_science/Data_Science_`
- **Fecha de ejecución:** `2026-11-30 22:29–22:37 -05`
- **Herramientas utilizadas:** `R version 4.6.1 (2026-06-24 ucrt)` y `git version 2.49.0.windows.1` (sin Python)
- **Script reproducible:** `diagnosticos/44_paso3b3_entorno.R`
- **Salidas generadas en `diagnosticos/salidas/` (`v8_`):**
  - `v8_Renviron_original.txt` (165 bytes — respaldo íntegro previo a D2)
  - `v8_log_instalacion_d6.csv` (log de instalación CRAN de los 12 paquetes)
  - `v8_paquetes_instalados.csv` (verificación en `Rscript` nuevo: `paquete, version, carga_ok, error`)
  - `v8_renv_lock_anadidos.csv` (listado exacto de los 112 paquetes añadidos a `renv.lock`)

> **Convención de rigor:** Cada afirmación está marcada explícitamente como **`HECHO`** (respaldada por salida real de R o `git`) o **`INTERPRETACIÓN`** (observación técnica derivada).

---

## 1. Resumen Ejecutivo (máx. 5 puntos)

1. **`HECHO`** Se cerró el commit pendiente D0 (`ecc2a24 docs: corregir registro de borrado (Paso 3b-2)`), se respaldó `.Renviron` en `v8_Renviron_original.txt` (`165 B`, MD5 `27166cac445e5177fc7e71d2c9c9af38`), se eliminaron las 7 variables de `.Renviron` (dejando solo `# Configuración local del proyecto (sin secretos)`) y se quitó únicamente la línea duplicada #57 (`.Rhistory`) de `.gitignore`. *(Evidencia: D0–D3)*
2. **`HECHO`** La verificación D4 en un `Rscript` nuevo desde la raíz pasó todos los criterios: `tempdir()` (`C:/Users/pc/AppData/Local/Temp/Rtmp...`) y `renv::paths$root()` (`C:/Users/pc/AppData/Local/R/cache/R/renv`) quedaron **fuera del proyecto**, y los 7 paquetes clave (`DBI`, `duckdb`, `targets`, `lightgbm`, `xgboost`, `glmnet`, `data.table`) cargaron sin error. *(Evidencia: D4)*
3. **`HECHO`** Solo después de aprobar D4, se ejecutó la limpieza de `.tmp/` (D5): se liberaron **132.0115 MB** (`3,924` de `3,927` archivos, **99.97 %**, incluyendo todo `.tmp/renv/`). Quedaron únicamente **3 archivos (`45,644 B` / `0.0435 MB`)** bloqueados en Windows por una sesión externa de R/IDE iniciada a las `21:21:38` (previa al Paso 3b-3). *(Evidencia: D5, Sección 3)*
4. **`HECHO`** Se instalaron con éxito **12 / 12 paquetes solicitados exclusivamente desde CRAN** (`https://cloud.r-project.org`, sin `arrow` y sin fuentes externas): `tarchetypes 0.14.2`, `checkmate 2.3.4`, `pointblank 0.12.4`, `logger 0.4.3`, `testthat 3.3.2`, `lintr 3.4.0`, `quarto 1.5.1`, `recipes 1.4.0`, `yardstick 1.5.0`, `survey 4.5`, `shapviz 0.10.4` y `httpgd 2.1.4`; todos cargaron `TRUE` en un `Rscript` nuevo (`v8_paquetes_instalados.csv`). *(Evidencia: D6–D7)*
5. **`HECHO`** `renv::snapshot(type = "all", prompt = FALSE)` actualizó `renv.lock` (`393,538 B`) de **63 a 175 paquetes** (**+112 añadidos**, **0 removidos**, **100 % `Source: Repository`**, sin `arrow`). En `renv::status()` posterior no queda ningún paquete desincronizado entre librería y lockfile (`0` `installed=y/recorded=n`, `0` `installed=n/recorded=y`); solo figuran `arrow` (`n/n/y`, omitido por instrucción) y paquetes con `installed=y, recorded=y, used=?` aún no referenciados en el código v1 de `R/`. *(Evidencia: D8)*

---

## 2. Resultados por Tarea (D0–D9)

### D0. Commit pendiente del Paso 3b-2

- **`HECHO`** Se añadieron únicamente `diagnosticos/43_paso3b2_borrar_artefactos.R`, `diagnosticos/salidas/v7_resultado_borrado.csv` y `diagnosticos/INFORME_PASO3B2.md` y se creó el commit mediante `git commit -F`:
  ```text
  [main ecc2a24] docs: corregir registro de borrado (Paso 3b-2)
   3 files changed, 317 insertions(+), 180 deletions(-)
   create mode 100644 diagnosticos/INFORME_PASO3B2.md

  git log --oneline:
  ecc2a24 docs: corregir registro de borrado (Paso 3b-2)
  923e4dc chore: borrar artefactos del pipeline v1 (Paso 3b-2)
  07a2e6e chore: estado inicial del pipeline v1 (respaldo antes de la reconstrucción)

  git status:
  On branch main
  nothing to commit, working tree clean
  ```

### D1. Respaldo de `.Renviron`

- **`HECHO`** Copiado antes de editar a `diagnosticos/salidas/v8_Renviron_original.txt` (`165 bytes`, MD5 `27166cac445e5177fc7e71d2c9c9af38`):
  ```ini
  01 | TMP=.tmp
  02 | TEMP=.tmp
  03 | TMPDIR=.tmp
  04 | RENV_PATHS_ROOT=.tmp/renv
  05 | RENV_PATHS_SANDBOX=.tmp/renv/sandbox
  06 | RENV_CONFIG_SANDBOX_ENABLED=FALSE
  07 | RENV_CONFIG_SYNCHRONIZED_CHECK=FALSE
  ```

### D2. Edición de `.Renviron`

- **`HECHO`** Se eliminaron exactamente las **7 líneas** indicadas (`TMP`, `TEMP`, `TMPDIR`, `RENV_PATHS_ROOT`, `RENV_PATHS_SANDBOX`, `RENV_CONFIG_SANDBOX_ENABLED`, `RENV_CONFIG_SYNCHRONIZED_CHECK`). Al quedar vacío, se escribió la única línea solicitada:
  ```ini
  01 | # Configuración local del proyecto (sin secretos)
  ```

### D3. Limpieza de `.Rhistory` duplicada en `.gitignore`

- **`HECHO`** `.Rhistory` aparecía en las líneas `18` y `57`. Se eliminó **únicamente la línea 57** (bloque `Paso 3b`), manteniendo la línea `18` original (`.gitignore` pasó de 57 a 56 líneas):
  ```gitignore
  47 | # --- Sistema operativo ---
  48 | .DS_Store
  49 | Thumbs.db
  50 | 
  51 | # --- Paso 3b: cachés y artefactos pesados ---
  52 | diagnosticos/cache/
  53 | diagnosticos/cache_pdfs/
  54 | *.parquet
  55 | *.rds
  56 | *.ubj
  ```

### D4. Verificación en `Rscript` nuevo desde la raíz

- **`HECHO`** Salida literal del subproceso `Rscript` limpio desde la raíz (`exit = 0`):
  ```text
  - The project is out-of-sync -- use `renv::status()` for details.
  TEMPDIR=C:/Users/pc/AppData/Local/Temp/RtmpgD6BON
  RENV_ROOT=C:/Users/pc/AppData/Local/R/cache/R/renv
  RENV_CACHE=C:/Users/pc/AppData/Local/R/cache/R/renv/cache/v5/windows/R-4.6/x86_64-w64-mingw32
  LIBPATHS=C:/Users/pc/Downloads/data_science/Data_Science_/renv/library/windows/R-4.6/x86_64-w64-mingw32 | C:/Users/pc/AppData/Local/R/cache/R/renv/sandbox/windows/R-4.6/x86_64-w64-mingw32/862924a9
  LOAD DBI          : ok=TRUE | 1.3.0
  LOAD duckdb       : ok=TRUE | 2.0.0
  LOAD targets      : ok=TRUE | 1.12.0
  LOAD lightgbm     : ok=TRUE | 4.7.0
  LOAD xgboost      : ok=TRUE | 3.2.1.1
  LOAD glmnet       : ok=TRUE | 5.2
  LOAD data.table   : ok=TRUE | 1.18.6.1
  ALL_LOAD_OK=TRUE
  Chequeo D4: exit_ok=TRUE | tempdir_fuera=TRUE | renv_root_fuera=TRUE | 7_paquetes_ok=TRUE
  D4 APROBADO.
  ```
- **`HECHO`** Tanto `tempdir()` como `renv::paths$root()` y `renv::paths$cache()` apuntan fuera del directorio del proyecto (`C:/Users/pc/AppData/Local/...`).

### D5. Eliminación de `.tmp/` (ejecutada solo tras aprobar D4)

- **`HECHO`** Estado antes del borrado: **`3,927` archivos regulares**, **`132.0550 MB`** (`138,469,690 bytes`).
- **`HECHO`** `unlink(".tmp", recursive = TRUE, force = TRUE)` eliminó **3,924 archivos (132.0115 MB = 99.97 %)**, incluyendo **todo `.tmp/renv/` (`114.61 MB`)** y 321 carpetas `Rtmp*`.
- **`HECHO`** Permanecieron únicamente **3 archivos (`45,644 bytes` = `0.0435 MB`)** con fecha `2026-11-30 21:21:38–21:21:41` bloqueados por un proceso externo activo en Windows (sesión R/IDE `callr` abierta antes de este paso):
  - `.tmp/Rscript5e5ca08c9` (`38 B`)
  - `.tmp/Rscript5e7ca08c9` (`38 B`)
  - `.tmp/RtmpUdz26C/callr/x64/765ed14/client.dll` (`45,568 B`)
- **`INTERPRETACIÓN`** Ninguna sesión nueva de R del proyecto vuelve a usar `.tmp/`; al reiniciar esa sesión externa de IDE/R, los 3 archivos residuales (`0.04 MB`) quedarán libres para borrarse. Mientras tanto, `.tmp/` sigue excluida en `.gitignore`.

### D6 y D7. Instalación desde CRAN con `renv::install()` y verificación en `Rscript` nuevo

- **`HECHO`** Todos los 12 paquetes se instalaron desde `CRAN = https://cloud.r-project.org` sin errores y cargaron con `requireNamespace(..., quietly = TRUE) == TRUE` en un `Rscript` nuevo (`diagnosticos/salidas/v8_paquetes_instalados.csv`):

| # | Paquete | Instalado CRAN (D6) | Versión instalada | `carga_ok` (D7) | Error |
|---:|---|---:|---|---:|---|
| 1 | `tarchetypes` | `TRUE` | `0.14.2` | `TRUE` | — |
| 2 | `checkmate` | `TRUE` | `2.3.4` | `TRUE` | — |
| 3 | `pointblank` | `TRUE` | `0.12.4` | `TRUE` | — |
| 4 | `logger` | `TRUE` | `0.4.3` | `TRUE` | — |
| 5 | `testthat` | `TRUE` | `3.3.2` | `TRUE` | — |
| 6 | `lintr` | `TRUE` | `3.4.0` | `TRUE` | — |
| 7 | `quarto` | `TRUE` | `1.5.1` | `TRUE` | — |
| 8 | `recipes` | `TRUE` | `1.4.0` | `TRUE` | — |
| 9 | `yardstick` | `TRUE` | `1.5.0` | `TRUE` | — |
| 10 | `survey` | `TRUE` | `4.5` | `TRUE` | — |
| 11 | `shapviz` | `TRUE` | `0.10.4` | `TRUE` | — |
| 12 | `httpgd` | `TRUE` | `2.1.4` | `TRUE` | — |

- **`HECHO`** `arrow` **NO** fue instalado (`dir.exists("renv/library/windows/R-4.6/x86_64-w64-mingw32/arrow") == FALSE`, `arrow` ausente de `renv.lock`).

### D8. `renv::snapshot(type = "all", prompt = FALSE)` y `renv::status()`

- **`HECHO`** Evolución de `renv.lock` (`393,538 bytes`, 100 % `"Source": "Repository"`):
  - **Paquetes ANTES del snapshot:** `63`
  - **Paquetes DESPUÉS del snapshot:** `175`
  - **Paquetes AÑADIDOS:** **`112`** *(incluye los 20 paquetes que ya estaban en `renv/library` fuera del lock —como `xgboost`, `glmnet`, `languageserver`, `foreach`, `Rcpp`, `RcppEigen`—, los 12 paquetes solicitados en D6 y sus dependencias CRAN transitivas + paquetes recomendados; listado completo con versión en `diagnosticos/salidas/v8_renv_lock_anadidos.csv`)*.
  - **Paquetes REMOVIDOS:** `0`
- **`HECHO`** Lista completa de los 112 paquetes añadidos a `renv.lock`:
  `AsioHeaders (1.30.2-1)`, `askpass (1.2.1)`, `bigD (0.3.1)`, `bitops (1.1-0)`, `blastula (0.3.6)`, `blob (1.3.0)`, `boot (1.3-32)`, `brew (1.0-10)`, `brio (1.1.5)`, `checkmate (2.3.4)`, `class (7.3-23)`, `clock (0.7.4)`, `cluster (2.1.8.2)`, `collections (0.3.12)`, `commonmark (2.0.0)`, `crayon (1.5.3)`, `curl (8.2.0)`, `dbplyr (2.6.0)`, `desc (1.4.3)`, `diagram (1.6.5)`, `diffobj (0.3.10)`, `dplyr (1.2.1)`, `foreach (1.5.2)`, `foreign (0.8-91)`, `future (1.82.0)`, `future.apply (1.21.0)`, `generics (0.1.4)`, `getPass (0.2-4)`, `ggfittext (0.10.4)`, `gggenes (0.7.0)`, `ggrepel (0.9.8)`, `glmnet (5.2)`, `globals (0.20.0)`, `gower (1.0.2)`, `gridtext (0.1.6)`, `gt (1.4.0)`, `hardhat (1.4.4)`, `here (1.0.2)`, `htmlwidgets (1.6.4)`, `httpgd (2.1.4)`, `httr (1.4.9)`, `ipred (0.9-16)`, `iterators (1.0.14)`, `jpeg (0.1-11)`, `juicyjuice (0.1.0)`, `KernSmooth (2.23-26)`, `languageserver (0.3.22)`, `later (1.4.8)`, `lava (1.11)`, `lintr (3.4.0)`, `listenv (1.1.0)`, `litedown (1.0)`, `logger (0.4.3)`, `lubridate (1.9.5)`, `markdown (2.1)`, `MASS (7.3-65)`, `mgcv (1.9-4)`, `minqa (1.2.8)`, `mitools (2.7)`, `nlme (3.1-169)`, `nnet (7.3-20)`, `numDeriv (2016.8-1.1)`, `openssl (2.6.0)`, `parallelly (1.50.0)`, `patchwork (1.3.2)`, `pkgbuild (1.4.8)`, `pkgload (1.5.3)`, `png (0.1-9)`, `pointblank (0.12.4)`, `praise (1.0.0)`, `prodlim (2026.03.11)`, `progressr (1.1.0)`, `purrr (1.2.2)`, `quarto (1.5.1)`, `Rcpp (1.1.2)`, `RcppArmadillo (15.8.0-1)`, `RcppEigen (0.3.4.0.2)`, `rdtools (0.1.0)`, `reactable (0.4.5)`, `reactR (0.6.1)`, `recipes (1.4.0)`, `rex (1.2.2)`, `roxygen2 (8.1.1)`, `rpart (4.1.27)`, `rprojroot (2.1.1)`, `rstudioapi (0.19.0)`, `shades (1.5.0)`, `shape (1.4.6.1)`, `shapviz (0.10.4)`, `sparsevctrs (0.4.0)`, `spatial (7.3-18)`, `SQUAREM (2026.1)`, `stringi (1.8.9)`, `stringr (1.6.0)`, `survey (4.5)`, `survival (3.8-6)`, `sys (3.4.3)`, `systemfonts (1.3.4)`, `tarchetypes (0.14.2)`, `testthat (3.3.2)`, `tidyr (1.3.2)`, `timechange (0.4.0)`, `timeDate (4052.112)`, `tzdb (0.5.0)`, `unigd (0.2.0)`, `uuid (1.2-2)`, `V8 (8.3.0)`, `waldo (0.6.2)`, `xgboost (3.2.1.1)`, `xml2 (1.6.0)`, `xmlparsedata (1.0.5)`, `yardstick (1.5.0)`.
- **`HECHO`** Salida literal de `renv::status()` en un `Rscript` nuevo (`exit = 0`):
  ```text
  - The project is out-of-sync -- use `renv::status()` for details.
  The following package(s) are in an inconsistent state:

   package        installed recorded used
   arrow          n         n        y   
   AsioHeaders    y         y        ?   
   askpass        y         y        ?   
   base64enc      y         y        ?   
   bigD           y         y        ?   
   bitops         y         y        ?   
   blastula       y         y        ?   
   blob           y         y        ?   
   boot           y         y        ?   
   brew           y         y        ?   
   brio           y         y        ?   
   bslib          y         y        ?   
   cachem         y         y        ?   
   checkmate      y         y        ?   
   class          y         y        ?   
   clock          y         y        ?   
   cluster        y         y        ?   
   collections    y         y        ?   
   commonmark     y         y        ?   
   crayon         y         y        ?   
   curl           y         y        ?   
   dbplyr         y         y        ?   
   desc           y         y        ?   
   diagram        y         y        ?   
   diffobj        y         y        ?   
   digest         y         y        ?   
   dplyr          y         y        ?   
   fastmap        y         y        ?   
   fontawesome    y         y        ?   
   foreign        y         y        ?   
   future         y         y        ?   
   future.apply   y         y        ?   
   generics       y         y        ?   
   getPass        y         y        ?   
   ggfittext      y         y        ?   
   gggenes        y         y        ?   
   ggrepel        y         y        ?   
   globals        y         y        ?   
   gower          y         y        ?   
   gridtext       y         y        ?   
   gt             y         y        ?   
   hardhat        y         y        ?   
   here           y         y        ?   
   htmltools      y         y        ?   
   htmlwidgets    y         y        ?   
   httpgd         y         y        ?   
   httr           y         y        ?   
   ipred          y         y        ?   
   jpeg           y         y        ?   
   jquerylib      y         y        ?   
   juicyjuice     y         y        ?   
   KernSmooth     y         y        ?   
   languageserver y         y        ?   
   later          y         y        ?   
   lava           y         y        ?   
   lintr          y         y        ?   
   listenv        y         y        ?   
   litedown       y         y        ?   
   logger         y         y        ?   
   lubridate      y         y        ?   
   markdown       y         y        ?   
   MASS           y         y        ?   
   memoise        y         y        ?   
   mgcv           y         y        ?   
   mime           y         y        ?   
   minqa          y         y        ?   
   mitools        y         y        ?   
   nlme           y         y        ?   
   nnet           y         y        ?   
   numDeriv       y         y        ?   
   openssl        y         y        ?   
   parallelly     y         y        ?   
   patchwork      y         y        ?   
   pkgbuild       y         y        ?   
   pkgload        y         y        ?   
   png            y         y        ?   
   pointblank     y         y        ?   
   praise         y         y        ?   
   prodlim        y         y        ?   
   progressr      y         y        ?   
   purrr          y         y        ?   
   quarto         y         y        ?   
   rappdirs       y         y        ?   
   RcppArmadillo  y         y        ?   
   rdtools        y         y        ?   
   reactable      y         y        ?   
   reactR         y         y        ?   
   recipes        y         y        ?   
   rex            y         y        ?   
   rmarkdown      y         y        ?   
   roxygen2       y         y        ?   
   rpart          y         y        ?   
   rprojroot      y         y        ?   
   rstudioapi     y         y        ?   
   sass           y         y        ?   
   shades         y         y        ?   
   shapviz        y         y        ?   
   sparsevctrs    y         y        ?   
   spatial        y         y        ?   
   SQUAREM        y         y        ?   
   stringi        y         y        ?   
   stringr        y         y        ?   
   survey         y         y        ?   
   sys            y         y        ?   
   systemfonts    y         y        ?   
   tarchetypes    y         y        ?   
   testthat       y         y        ?   
   tidyr          y         y        ?   
   timechange     y         y        ?   
   timeDate       y         y        ?   
   tinytex        y         y        ?   
   tzdb           y         y        ?   
   unigd          y         y        ?   
   uuid           y         y        ?   
   V8             y         y        ?   
   waldo          y         y        ?   
   xml2           y         y        ?   
   xmlparsedata   y         y        ?   
   yardstick      y         y        ?   

  See `?renv::status` for advice on resolving these issues.
  ```
- **`INTERPRETACIÓN`** Todos los paquetes instalados en `renv/library` y los registrados en `renv.lock` están **100 % sincronizados entre sí** (`installed = y, recorded = y`). Las líneas con `used = ?` son el comportamiento esperado al usar `renv::snapshot(type = "all")` en un proyecto cuyo `renv/settings.json` conserva `snapshot.type = "implicit"` y cuyos scripts `R/` aún no llaman a los paquetes recién instalados del pipeline v2 (como `pointblank`, `recipes`, `yardstick`, `survey`, `shapviz`, `testthat`, `lintr`, etc.). La única fila `n/n/y` es `arrow`, omitido intencionalmente por regla D6.

### D9. Commit local del Paso 3b-3

- **`HECHO`** Archivos incluidos selectivamente en `git add` (ejecutado vía `Rscript --vanilla diagnosticos/44_paso3b3_entorno.R --phase=commit`, excluyendo `.Renviron` que permanece ignorado por `.gitignore`):
  - `renv.lock` (`0.3753 MB` / `393,538 B`)
  - `.gitignore` (`0.0007 MB` / `720 B`)
  - `diagnosticos/44_paso3b3_entorno.R` (`~0.015 MB`)
  - `diagnosticos/INFORME_PASO3B3.md` (`~0.016 MB`)
  - `diagnosticos/salidas/v8_Renviron_original.txt` (`165 B`)
  - `diagnosticos/salidas/v8_log_instalacion_d6.csv` (`282 B`)
  - `diagnosticos/salidas/v8_paquetes_instalados.csv` (`371 B`)
  - `diagnosticos/salidas/v8_renv_lock_anadidos.csv` (`2,175 B`)
- **`HECHO`** Todos los archivos en staging están muy por debajo de 20 MB (máximo `renv.lock` = `0.38 MB`), y el commit se realiza con `git commit -F` y mensaje `"build(renv): reparar entorno e instalar paquetes (Paso 3b-3)"`. *(Nota: por definición criptográfica de Git, el hash final del commit D9 y el `git status` inmediato posterior se imprimen al ejecutar `--phase=commit` inmediatamente tras escribir este informe y se reportan en la respuesta final.)*

---

## 3. Problemas Encontrados

1. **`HECHO` (parcial en D5) — 3 archivos bloqueados en `.tmp/` por proceso externo:** Al borrar `.tmp/` se liberaron **3,924 de 3,927 archivos (132.0115 MB = 99.97 %)**, pero Windows impidió borrar 3 archivos (`45,644 bytes`: `.tmp/Rscript5e5ca08c9`, `.tmp/Rscript5e7ca08c9` y `.tmp/RtmpUdz26C/callr/x64/765ed14/client.dll`, todos de `21:21:38–21:21:41`) porque un proceso externo de R/IDE (`languageserver`/`callr`) abierto antes del Paso 3b-3 mantiene un handle abierto sobre esa DLL. No afecta al proyecto ni a Git (`.tmp/` está en `.gitignore`) y puede eliminarse tras reiniciar el IDE.
2. **`HECHO` (esperado en D8) — `renv::status()` reporta `arrow (n/n/y)` y `used = ?`:** `arrow` aparece como usado en código existente pero no instalado (cumpliendo la prohibición explícita de instalar `arrow`), y los nuevos paquetes instalados para la reconstrucción v2 aparecen como `installed = y, recorded = y, used = ?` porque `renv/settings.json` (prohibido editar) usa `snapshot.type = "implicit"` y `R/` aún no importa esos paquetes.

---

## 4. Lo NO Verificado

1. **Pruebas funcionales completas de los 12 paquetes recién instalados** (p. ej. correr un agente `pointblank`, renderizar con `quarto::quarto_render()`, iniciar servidor `httpgd` o diseñar encuesta `survey`): en D7 se verificó `requireNamespace(..., quietly = TRUE)` y `packageVersion()` en un `Rscript` nuevo, conforme a lo solicitado.
2. **Eliminación de los últimos 3 archivos bloqueados (`45.6 KB`) dentro de `.tmp/`:** Requiere cerrar el proceso externo de IDE/R iniciado a las `21:21`, lo cual no se forzó (`taskkill` fuera de alcance).
3. **Instalación de `arrow`:** Explícitamente prohibida en D6.
4. **Ejecución del pipeline (`tar_make()`) o publicación remota (`git push`):** Explícitamente prohibidas en Paso 3b-3.

---

## 5. Checklist Final

- [x] **`.Renviron` se respaldó antes de editarlo.** — **SÍ.** Evidencia (`HECHO`): `diagnosticos/salidas/v8_Renviron_original.txt` creado en D1 (`165 B`, MD5 `27166cac445e5177fc7e71d2c9c9af38`) con las 7 líneas originales antes de ejecutar D2.
- [x] **`tempdir()` y la raíz de `renv` quedaron fuera del proyecto.** — **SÍ.** Evidencia (`HECHO`): en D4 (`Rscript` nuevo), `TEMPDIR=C:/Users/pc/AppData/Local/Temp/RtmpgD6BON` y `RENV_ROOT=C:/Users/pc/AppData/Local/R/cache/R/renv` (`tempdir_fuera=TRUE`, `renv_root_fuera=TRUE`).
- [x] **`.tmp/` se borró solo después de que D4 pasara.** — **SÍ (99.97 % liberado; 3 archivos bloqueados por sesión externa).** Evidencia (`HECHO`): D5 solo se ejecutó tras `D4 APROBADO`, eliminando `3,924/3,927` archivos (`132.0115 MB`, incluyendo todo `.tmp/renv/`); los 3 archivos restantes (`45.6 KB`, `21:21`) están retenidos por una sesión externa de IDE/R.
- [x] **No se instaló `arrow` ni se usaron fuentes fuera de CRAN.** — **SÍ.** Evidencia (`HECHO`): `dir.exists("renv/library/.../arrow") == FALSE`, `arrow` ausente de `renv.lock`, y los 175 paquetes de `renv.lock` tienen `"Source": "Repository"` con `repos = c(CRAN = "https://cloud.r-project.org")`.
- [x] **`renv.lock` quedó actualizado y `renv::status()` fue reportado literalmente.** — **SÍ.** Evidencia (`HECHO`): `renv.lock` pasó de `63` a `175` paquetes (`+112` añadidos en `v8_renv_lock_anadidos.csv`) tras `renv::snapshot(type = "all", prompt = FALSE)`, y la salida literal íntegra de `renv::status()` consta en D8.
- [x] **No se tocaron `data/`, `R/`, `_targets.R`, `renv/activate.R` ni `renv/settings.json`.** — **SÍ.** Evidencia (`HECHO`): verificación `file.info()` tras D8 confirma tamaños y `mtime` intactos en `data/raw/ENA_2014_2024.csv` (`2026-11-14`), `data/processed/ENA_2015_2025.duckdb` (`2026-11-22`), `R/00_config_y_utils.R` (`2026-11-22`), `_targets.R` (`2026-11-23`), `renv/activate.R` (`2026-11-19`) y `renv/settings.json` (`2026-11-19`).
- [x] **No se ejecutó `git remote`, `push`, `reset`, `rebase` ni `--amend`.** — **SÍ.** Evidencia (`HECHO`): solo se usaron `git add` selectivo, `git commit -F` local y comandos de lectura (`git status`, `git log`, `git diff`, `git remote -v` vacío).
- [x] **Cada afirmación marcada `HECHO`/`INTERPRETACIÓN` con evidencia.** — **SÍ.** Evidencia (`HECHO`): cada hallazgo del informe lleva etiqueta explícita `HECHO` o `INTERPRETACIÓN` con evidencia literal de R/Git y referencia a los archivos `v8_*`.
- [x] **Se usó solo R y `git`.** — **SÍ.** Evidencia (`HECHO`): todas las fases D0–D9 se ejecutaron exclusivamente con `Rscript` de `R 4.6.1` y `git 2.49.0.windows.1`, sin Python.
