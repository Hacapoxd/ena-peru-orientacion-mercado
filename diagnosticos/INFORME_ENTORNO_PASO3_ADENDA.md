# Adenda al Diagnóstico del Entorno (Paso 3a): Verificación de Enlaces `renv` y `.tmp/`

- **Proyecto:** Ciencia de Datos – Encuesta Nacional Agropecuaria (ENA 2015–2025)
- **Raíz auditada:** `C:/Users/pc/Downloads/data_science/Data_Science_`
- **Fecha de ejecución:** `2026-11-30 21:37:08 -05`
- **Motor utilizado:** `R version 4.6.1 (2026-06-24 ucrt)` — estrictamente solo R (sin Python)
- **Modo de auditoría:** Estrictamente solo lectura fuera de `diagnosticos/`
- **Script reproducible:** `diagnosticos/41_verificar_enlaces_renv.R`
- **Salida CSV:** `diagnosticos/salidas/v5_07_enlaces_renv.csv` (81 filas de paquetes)

> **Convención de rigor:** Cada afirmación está marcada explícitamente como **`HECHO`** (respaldada por salida real de R / `cmd /c dir /AL`) o **`INTERPRETACIÓN`** (conclusión técnica o recomendación derivada de los hechos).

---

## 1. Resumen Ejecutivo (máx. 5 puntos)

1. **`HECHO`** En `renv/library/windows/R-4.6/x86_64-w64-mingw32`, **81 de 81 paquetes (100 %) son carpetas físicas reales independientes**, con **0 junctions**, **0 symlinks** y **0 archivos con `hard_links > 1`**; ningún paquete apunta a `.tmp/` ni a `.tmp/renv/`. *(Evidencia: `v5_07_enlaces_renv.csv`, `fs::dir_info`, `cmd /c dir /AL`)*
2. **`HECHO`** `renv` sí tiene configurada su raíz y caché dentro de `.tmp/` (`renv::paths$root()` = `.../.tmp/renv`, `renv::paths$cache()` = `.../.tmp/renv/cache/v5/windows/R-4.6/x86_64-w64-mingw32`, `renv::settings$use.cache()` = `TRUE`), pero en la práctica la caché solo almacena **7 paquetes** (`31.90 MB`) y `renv/library/` mantiene copias físicas separadas de los 81 paquetes. *(Evidencia: A3 y A5)*
3. **`HECHO`** **No existe doble conteo en disco**: `.tmp/renv` ocupa **114.61 MB** (`3,279` archivos reales) y `renv/library` ocupa **231.63 MB** (`5,658` archivos reales), sumando **346.23 MB** reales combinados (`8,937` archivos). *(Evidencia: A4)*
4. **`HECHO`** `.tmp/` totaliza **131.37 MB** (`3,916` archivos), compuestos por `.tmp/renv/sandbox` (**66.76 MB**, obsoleto tras `RENV_CONFIG_SANDBOX_ENABLED=FALSE`), `.tmp/renv/cache` (**31.90 MB**), `.tmp/Rtmp*` (**16.73 MB**, 322 carpetas), `.tmp/renv/binary` (**13.23 MB**), `.tmp/renv/index` (**2.72 MB**), `.tmp/Rscript*` (`0.02 MB`, 98 archivos) y `.tmp/t1.rds` (`0.02 MB`). *(Evidencia: A5)*
5. **`INTERPRETACIÓN`** **Borrar `.tmp/` NO rompería `renv/library` (0 de 81 paquetes afectados)**; sin embargo, antes de borrar `.tmp/` conviene retirar primero `RENV_PATHS_ROOT`, `RENV_PATHS_SANDBOX` (y evaluar `TMP`/`TEMP`/`TMPDIR`) de `.Renviron` y `reports/.Renviron` para evitar que R/Quarto fallen por un `TMP` inexistente o vuelvan a recrear `.tmp/renv/`. *(Evidencia: A6)*

---

## 2. Resultados Detallados (A1–A6)

### A1. Inspección de enlaces por paquete en `renv/library/windows/R-4.6/x86_64-w64-mingw32`

- **`HECHO`** Salida literal de `cmd /c dir /AL "renv\library\windows\R-4.6\x86_64-w64-mingw32"` (`exit=1`, código estándar de Windows `dir` cuando no hay coincidencias para el filtro de atributos de reparse point `/AL`):
  ```text
   El volumen de la unidad C es OS
   El número de serie del volumen es: 6029-594B

   Directorio de C:\Users\pc\Downloads\data_science\Data_Science_\renv\library\windows\R-4.6\x86_64-w64-mingw32

  No se encuentra el archivo
  ```
- **`HECHO`** Adicionalmente, la verificación recursiva `cmd /c dir /AL /S "renv\library"` devolvió igualmente `No se encuentra el archivo` (**0** junctions/symlinks en toda la jerarquía interna de `renv/library/`).
- **`HECHO`** Contraste con `fs::dir_info(..., recurse = FALSE)`, `fs::is_link()`, `fs::link_path()` y `fs::path_real()`: las 81 entradas tienen `type == "directory"`, `is_link == FALSE`, `tipo_dir_al == "ninguno"`, y `ruta_destino == ruta_path_real` apuntando a su propia carpeta dentro de `renv/library/windows/R-4.6/x86_64-w64-mingw32/<paquete>` (`dentro_tmp = FALSE`, `dentro_tmp_renv = FALSE`).
- **`HECHO`** El inventario íntegro de los 81 paquetes quedó guardado en `diagnosticos/salidas/v5_07_enlaces_renv.csv` (`23,390 bytes`). Muestra de los primeros 10 registros y de los 7 paquetes que también existen en `.tmp/renv/cache/`:

| Paquete | `tipo` | `ruta_destino` (abreviada desde raíz) | `dentro_tmp` | `tipo_fs` | `tipo_dir_al` | Tamaño real (MB) | Archivos `hard_links > 1` |
|---|---|---|---:|---|---|---:|---:|
| `backports` | `carpeta_real` | `.../renv/library/.../backports` | `FALSE` | `directory` | `ninguno` | 0.1412 | 0 |
| `base64enc` | `carpeta_real` | `.../renv/library/.../base64enc` | `FALSE` | `directory` | `ninguno` | 0.0479 | 0 |
| `bslib` | `carpeta_real` | `.../renv/library/.../bslib` | `FALSE` | `directory` | `ninguno` | 11.1955 | 0 |
| `DBI` | `carpeta_real` | `.../renv/library/.../DBI` | `FALSE` | `directory` | `ninguno` | 1.5799 | 0 |
| `duckdb` | `carpeta_real` | `.../renv/library/.../duckdb` | `FALSE` | `directory` | `ninguno` | 46.4002 | 0 |
| `foreach` *(también en caché)* | `carpeta_real` | `.../renv/library/.../foreach` | `FALSE` | `directory` | `ninguno` | 0.3432 | 0 |
| `glmnet` *(también en caché)* | `carpeta_real` | `.../renv/library/.../glmnet` | `FALSE` | `directory` | `ninguno` | 4.3428 | 0 |
| `iterators` *(también en caché)* | `carpeta_real` | `.../renv/library/.../iterators` | `FALSE` | `directory` | `ninguno` | 0.4043 | 0 |
| `Rcpp` *(también en caché)* | `carpeta_real` | `.../renv/library/.../Rcpp` | `FALSE` | `directory` | `ninguno` | 5.2509 | 0 |
| `RcppEigen` *(también en caché)* | `carpeta_real` | `.../renv/library/.../RcppEigen` | `FALSE` | `directory` | `ninguno` | 9.9594 | 0 |
| `shape` *(también en caché)* | `carpeta_real` | `.../renv/library/.../shape` | `FALSE` | `directory` | `ninguno` | 0.7640 | 0 |
| `xgboost` *(también en caché)* | `carpeta_real` | `.../renv/library/.../xgboost` | `FALSE` | `directory` | `ninguno` | 10.8319 | 0 |

---

### A2. Conteo: carpetas reales vs enlaces

- **`HECHO`** Resumen cuantitativo sobre las 81 carpetas de paquete en `renv/library/windows/R-4.6/x86_64-w64-mingw32`:

| Métrica | Valor (`HECHO`) |
|---|---:|
| Total de paquetes en `renv/library/windows/R-4.6/x86_64-w64-mingw32` | **81** |
| Paquetes que son **carpeta real** (`directory`) | **81** |
| Paquetes que son **junction** (`<JUNCTION>`) | **0** |
| Paquetes que son **symlink** (`<SYMLINKD>` / `<SYMLINK>`) | **0** |
| Total de enlaces (junction + symlink) | **0** |
| Enlaces que apuntan dentro de `.tmp/` | **0** |
| Enlaces que apuntan dentro de `.tmp/renv/` | **0** |
| Enlaces rotos | **0** |
| Carpetas reales que contienen algún archivo con `hard_links > 1` (sobre 5,658 archivos) | **0** (`0` archivos) |

- **`INTERPRETACIÓN`** Aunque `renv::settings$use.cache()` es `TRUE`, en Windows `renv` recurrió a **copias físicas completas** en `renv/library/` (comportamiento habitual cuando los symlinks/junctions no se aplican o los paquetes se instalaron/copiaron antes o fuera del caché local), dejando cada paquete completamente desacoplado de `.tmp/renv/cache/`.

---

### A3. Salida literal de configuración activa de `renv` (solo lectura, `tryCatch`)

- **`HECHO`** Salida literal obtenida desde `Rscript diagnosticos/41_verificar_enlaces_renv.R`:
  ```text
  renv::paths$root()             => C:/Users/pc/Downloads/data_science/Data_Science_/.tmp/renv
  renv::paths$cache()            => C:/Users/pc/Downloads/data_science/Data_Science_/.tmp/renv/cache/v5/windows/R-4.6/x86_64-w64-mingw32
  renv::paths$library()          => C:/Users/pc/Downloads/data_science/Data_Science_/renv/library/windows/R-4.6/x86_64-w64-mingw32
  renv::settings$use.cache()     => TRUE
  Sys.getenv(c('RENV_PATHS_ROOT','RENV_PATHS_CACHE','TMP')):
                                               RENV_PATHS_ROOT                                             RENV_PATHS_CACHE
  "C:/Users/pc/Downloads/data_science/Data_Science_/.tmp/renv"                                                    "<UNSET>"
                                                           TMP
                                                        ".tmp"
  ```
- **`HECHO`** El archivo `.tmp/renv/projects` contiene únicamente una línea: `C:/Users/pc/Downloads/data_science/Data_Science_`.

---

### A4. Tamaño real en disco SIN doble conteo

- **`HECHO`** Se recorrieron recursivamente **únicamente directorios reales** (`type == "directory"`, sin seguir symlinks ni junctions) y se contrastó con el recorrido estándar `list.files(recursive = TRUE)`. Además se verificó que `renv/library/.renv-staging` existe como carpeta vacía (`0` archivos):

| Concepto | Nº archivos reales | Tamaño (MB / MiB) | Tamaño (bytes) |
|---|---:|---:|---:|
| `.tmp/renv` (real en disco, sin seguir enlaces) | 3,279 | **114.6064** | 120,173,512 |
| `renv/library` (**solo carpetas reales**, sin seguir enlaces) | 5,658 | **231.6263** | 242,877,773 |
| `renv/library` (aparente siguiendo enlaces — verificación de doble conteo) | 5,658 | **231.6263** | 242,877,773 |
| **Total real combinado (`.tmp/renv` + `renv/library` real, sin doble conteo)** | **8,937** | **346.2327** | **363,051,285** |

- **`HECHO`** El tamaño real y el tamaño aparente de `renv/library` son idénticos al byte (`242,877,773 bytes`), lo que confirma **0 bytes de doble conteo por enlaces**. Asimismo, al tener `0` archivos con `hard_links > 1`, los `31.90 MB` de `.tmp/renv/cache/` son **duplicación física real** en disco respecto a los mismos 7 paquetes en `renv/library/`.

---

### A5. Composición detallada de `.tmp/`

- **`HECHO`** Inventario completo de `.tmp/` (sin seguir enlaces, verificado `0` junctions/symlinks también dentro de `.tmp/renv/sandbox/`):

| Subcarpeta / categoría en `.tmp/` | Tipo | Entradas nivel raíz | Nº archivos internos | Tamaño (MB / MiB) | Observación (`HECHO`) |
|---|---|---:|---:|---:|---|
| `.tmp/renv/sandbox` | carpeta | 1 | 1,813 | **66.7649** | Copias reales (0 links) de librería base/sistema creadas antes de `RENV_CONFIG_SANDBOX_ENABLED=FALSE`. |
| `.tmp/renv/cache` | carpeta | 1 | 1,455 | **31.8965** | Contiene **7 paquetes** (`foreach`, `glmnet`, `iterators`, `Rcpp`, `RcppEigen`, `shape`, `xgboost`). |
| `.tmp/Rtmp*` | carpetas temp. R | 322 | 538 | **16.7303** | Directorios temporales de sesiones R pasadas. |
| `.tmp/renv/binary` | carpeta | 1 | 7 | **13.2260** | Archivos binarios descargados (`.zip`) cacheados por `renv`. |
| `.tmp/renv/index` | carpeta | 1 | 3 | **2.7189** | Índices de repositorio CRAN cacheados por `renv`. |
| `.tmp/t1.rds` (otro) | archivo | 1 | 1 | **0.0157** | Archivo temporal `.rds` aislado (`2026-11-23`). |
| `.tmp/Rscript*` | archivos temp. | 98 | 98 | **0.0151** | Archivos temporales de invocaciones `Rscript`. |
| `.tmp/renv/p3m` | carpeta | 1 | 0 | **0.0000** | Carpeta vacía. |
| `.tmp/renv/projects` | archivo | 1 | 1 | **0.0000** | Registro textual del proyecto actual. |
| **TOTAL `.tmp/`** | — | **427** | **3,916** | **131.3674** | **Incluye 114.61 MB de `.tmp/renv/` + 16.76 MB de temporales R.** |

---

### A6. Conclusión y propuesta de orden seguro (SOLO PROPUESTA, NO EJECUTAR)

1. **¿Borrar `.tmp/` rompería `renv/library`?**
   - **`HECHO` + `INTERPRETACIÓN`**: **NO.** Los 81 paquetes de `renv/library/windows/R-4.6/x86_64-w64-mingw32` son carpetas físicas independientes (`0` junctions, `0` symlinks, `0` hardlinks compartidos).
2. **¿Qué paquetes quedarían rotos?**
   - **`HECHO`**: **0 de 81 paquetes (ninguno).**
3. **Riesgo colateral si se borrara `.tmp/` ANTES de editar `.Renviron` (`INTERPRETACIÓN`)**:
   - Mientras `.Renviron` y `reports/.Renviron` mantengan `TMP=.tmp`, `TEMP=.tmp`, `TMPDIR=.tmp`, `RENV_PATHS_ROOT=.tmp/renv` y `RENV_PATHS_SANDBOX=.tmp/renv/sandbox`, borrar `.tmp/` sin actualizar esos archivos provocaría que futuras sesiones de R/Quarto encuentren un `TMP` ausente o vuelvan a crear `.tmp/renv/` automáticamente, y se perderían los `31.90 MB` de caché + `13.23 MB` de binarios de esos 7 paquetes.
4. **Orden seguro propuesto para mover el caché de `renv` fuera de `.tmp/` (`INTERPRETACIÓN` — solo propuesta, NO ejecutada)**:
   1. **Cerrar todas las sesiones activas de R, RStudio/Positron/VS Code-R y Quarto** en este proyecto para liberar cualquier bloqueo de archivo sobre `.tmp/`.
   2. **Definir la ubicación definitiva del caché `renv` fuera del repositorio**, preferiblemente la ruta nativa estándar de `renv` en Windows (`C:/Users/pc/AppData/Local/R/cache/R/renv`, obtenida automáticamente al no sobreescribir `RENV_PATHS_ROOT`) o una ruta dedicada fuera del proyecto.
   3. *(Opcional)* **Copiar `.tmp/renv/cache/v5/`** al destino elegido si se desea evitar redescargar los 7 paquetes (`31.90 MB`); al ser un volumen pequeño, también es totalmente seguro omitir la copia y dejar que `renv` pueble la nueva caché limpia al instalar los paquetes faltantes.
   4. **Editar `.Renviron` (raíz) y `reports/.Renviron`** para:
      - Eliminar `RENV_PATHS_ROOT` y `RENV_PATHS_SANDBOX` (y evaluar si mantener `RENV_CONFIG_SANDBOX_ENABLED=FALSE` en Windows; conviene retirar `RENV_CONFIG_SYNCHRONIZED_CHECK=FALSE` para recuperar alertas de desincronización).
      - Eliminar `TMP=.tmp`, `TEMP=.tmp`, `TMPDIR=.tmp` para que R use el directorio temporal estándar del sistema operativo y no acumule cientos de `Rtmp*`/`Rscript*` dentro del proyecto (salvo que exista una restricción explícita de cuota/permisos en `%TEMP%`).
   5. **Verificar en una sesión nueva de R desde la raíz** (`Rscript -e "print(renv::paths$root()); print(renv::paths$cache()); print(renv::paths$library()); invisible(lapply(c('DBI','duckdb','targets','lightgbm','xgboost','glmnet'), requireNamespace, quietly=TRUE)); cat('OK\n')"`) que `renv` ya apunta fuera de `.tmp/` y que la librería del proyecto carga sin errores.
   6. **Solo después de superar el paso 5**, eliminar la carpeta `.tmp/` (liberando **131.37 MB** y 3,916 archivos).

---

## 3. Lo NO Verificado y Por Qué

1. **Prueba destructiva real de eliminación o renombrado temporal de `.tmp/`:** Prohibido por la regla de auditoría estrictamente solo lectura; la independencia se demostró mediante inspección de atributos NTFS (`dir /AL /S`), `fs::dir_info`/`fs::is_link`/`fs::path_real` y conteo de `hard_links`.
2. **Inspección de `FileIndex` / números de inodo NTFS mediante `fsutil hardlink list` archivo por archivo:** No se ejecutó sobre los 5,658 archivos por requerir elevación o cientos de llamadas externas; se utilizó el campo nativo `hard_links` de `fs::file_info()` (libuv/Win32 `GetFileInformationByHandle` → `nNumberOfLinks == 1` en los 5,658 archivos), suficiente para descartar hardlinks compartidos.
3. **Verificación de otros proyectos en el disco que pudieran haber apuntado manualmente a `.tmp/renv`:** No se escaneó todo el disco; sin embargo, `.tmp/renv/projects` registra únicamente `C:/Users/pc/Downloads/data_science/Data_Science_`.
4. **Existencia previa de caché global en `C:/Users/pc/AppData/Local/R/cache/R/renv`:** Fuera del alcance de A1–A6 (no se consultaron carpetas de usuario fuera del proyecto en esta adenda para mantener la ejecución confinada al workspace).

---

## 4. Cómo Reproducir

Desde la raíz del proyecto (`C:/Users/pc/Downloads/data_science/Data_Science_`), ejecutar con R 4.6.1:

```powershell
Rscript diagnosticos/41_verificar_enlaces_renv.R
```

- **Requisitos:** Solo `R 4.6.1` y los paquetes ya instalados en `renv/library` (`base`, `utils`, `fs`, `renv`) más `cmd /c dir /AL` (solo lectura).
- **Salida generada:** Regenera únicamente `diagnosticos/salidas/v5_07_enlaces_renv.csv` e imprime en consola la evidencia literal de A1–A6.

---

## 5. Checklist Final

- [x] **No se modificó, movió ni borró ningún archivo fuera de `diagnosticos/`.** — **SÍ.** Evidencia (`HECHO`): tras la ejecución se verificaron tamaños y `mtime` sin cambios en `.gitignore` (604 B, `2026-11-22 20:45:53`), `.Renviron` (165 B, `2026-11-22 20:57:24`), `.Rprofile` (27 B, `2026-11-19 11:38:51`), `renv.lock` (165,145 B, `2026-11-23 00:15:00`), `_targets.R` (7,019 B, `2026-11-23 09:37:50`), `renv/activate.R` (41,698 B, `2026-11-19 11:38:51`), `renv/settings.json` (520 B, `2026-11-19 11:38:51`) y `reports/.Renviron` (180 B, `2026-11-23 16:23:28`). Únicos archivos nuevos creados: `diagnosticos/41_verificar_enlaces_renv.R`, `diagnosticos/salidas/v5_07_enlaces_renv.csv` y este informe. *(Nota: al iniciarse `Rscript`, el runtime de R crea su directorio temporal propio de sesión dentro de `.tmp/` por la variable `TMP=.tmp` de `.Renviron`.)*
- [x] **No se instaló, actualizó ni reparó ningún paquete.** — **SÍ.** Evidencia (`HECHO`): el script no invoca ninguna función de instalación/actualización y el conteo en `renv/library/windows/R-4.6/x86_64-w64-mingw32` permanece exactamente en `81` paquetes (`231.6263 MB`).
- [x] **Ninguna función `renv` que modifique fue ejecutada.** — **SÍ.** Evidencia (`HECHO`): únicamente se invocaron funciones de consulta de solo lectura dentro de `tryCatch`: `renv::paths$root()`, `renv::paths$cache()`, `renv::paths$library()` y `renv::settings$use.cache()`.
- [x] **Cada afirmación marcada `HECHO`/`INTERPRETACIÓN` con evidencia.** — **SÍ.** Evidencia (`HECHO`): cada hallazgo en Resumen, A1–A6 y Checklist lleva etiqueta explícita `HECHO` o `INTERPRETACIÓN` acompañada de salida literal de consola o del CSV `v5_07_enlaces_renv.csv`.
- [x] **Se usó solo R.** — **SÍ.** Evidencia (`HECHO`): todo el diagnóstico y la generación del CSV se ejecutaron exclusivamente con `Rscript` de `R version 4.6.1 (2026-06-24 ucrt)` (y `cmd /c dir /AL` solo lectura invocado desde R), sin Python.
