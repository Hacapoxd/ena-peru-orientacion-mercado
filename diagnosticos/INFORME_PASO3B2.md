# Informe Paso 3b-2: Borrado Controlado de Artefactos v1 y Commit Local

- **Proyecto:** Ciencia de Datos – Encuesta Nacional Agropecuaria (ENA 2015–2025)
- **Raíz del proyecto:** `C:/Users/pc/Downloads/data_science/Data_Science_`
- **Fecha de ejecución:** `2026-11-30 22:16:15 -05`
- **Herramientas utilizadas:** `R version 4.6.1 (2026-06-24 ucrt)` y `git version 2.49.0.windows.1` (sin Python)
- **Script reproducible:** `diagnosticos/43_paso3b2_borrar_artefactos.R`
- **Salida CSV:** `diagnosticos/salidas/v7_resultado_borrado.csv` (169 filas)

> **Convención de rigor:** Cada afirmación está explícitamente etiquetada como **`HECHO`** (respaldada por salida real de R o `git`) o **`INTERPRETACIÓN`** (observación técnica derivada).

---

## 1. Resumen Ejecutivo (máx. 5 puntos)

1. **`HECHO`** En el control previo C1 se detuvo la ejecución al detectarse `reports/.gitkeep` (`2 B`) dentro de `v6_lista_borrado.csv` (mientras todos los demás controles pasaban 169/169); tras tu **autorización explícita** para incluir `reports/.gitkeep` y eliminar `reports/` por completo, se procedió al borrado. *(Evidencia: C1)*
2. **`HECHO`** Se eliminaron exactamente los **169 archivos autorizados** (168 de `v6_lista_borrado.csv` + `docs/articulos_cientificos_lightgbm.md`) y **26 carpetas que quedaron 100 % vacías** (`_targets/`, `reports/`, `informe_reproducible_ena/`, `results/05_modelamiento`, `06_evaluacion_test`, `07_shap_y_graficos` y sus subcarpetas), conservando las 7 carpetas con archivos protegidos o `.gitkeep`. *(Evidencia: C2, `v7_resultado_borrado.csv`)*
3. **`HECHO`** Verificación post-borrado: **0 de las 169 rutas existen ya**; **190/190 archivos individuales de `v6_lista_conservar.csv`** y los **5,658 archivos de `renv/library/`** (`242,877,773 B`) permanecen intactos con el mismo tamaño. Se liberaron **1,436.613 MB (1.4029 GiB)** en archivos (delta real en disco `C:`: **`+1,435.98 MB` / `+1.4023 GiB`**). *(Evidencia: C3)*
4. **`HECHO`** Se ejecutó `git add -A` (`122` eliminados `D` correspondientes a los rastreados en `07a2e6e` + `6` añadidos `A` en `diagnosticos/`, **0 archivos > 20 MB**, máximo `0.0288 MB`) y se creó el commit local **`923e4dc`** (`"chore: borrar artefactos del pipeline v1 (Paso 3b-2)"`) mediante `git commit -F`, dejando el árbol limpio tras C4 (`git remote -v` vacío). *(Evidencia: C4)*
5. **`HECHO`** Se detectó y corrigió un bug de alcance (`<<-` dentro de `tryCatch`) que había registrado `borrado = FALSE` en el `v7_resultado_borrado.csv` incluido en `923e4dc` pese a haberse borrado los 169 archivos; tanto `43_paso3b2_borrar_artefactos.R` como `v7_resultado_borrado.csv` (`169/169 borrado=TRUE`) quedaron corregidos en disco sin alterar el historial Git. *(Evidencia: Sección 3)*

---

## 2. Resultados por Tarea (C1–C4)

### C1. Controles previos al borrado

- **`HECHO`** Salida literal de los controles previos ejecutados antes de cualquier `unlink()`:
  ```text
  git status --porcelain previo:
    ?? diagnosticos/43_paso3b2_borrar_artefactos.R
    ?? diagnosticos/INFORME_PASO3B1.md
    ?? diagnosticos/salidas/v6_lista_borrado.csv
    ?? diagnosticos/salidas/v6_lista_conservar.csv
    ?? diagnosticos/salidas/v6_staging_commit_inicial.csv
  Entradas no permitidas en git status previo: 0
  Total rutas a borrar cargadas: 169 (esperadas: 169)
  Rutas con prefijo permitido: 169 / 169
  Rutas presentes en v6_lista_conservar.csv: 0
  Archivos .gitkeep en lista de borrado: 1  -> reports/.gitkeep (autorizado explicitamente por usuario en C1)
  Rutas existentes como archivo regular: 169 / 169
  Diferencias de tamano vs CSV (>0.00015 MB): 0
  Snapshot conservar previo: 190/190 archivos regulares existen | renv/library: 5658 archivos (231.6263 MB)
  Espacio libre en disco ANTES: 140050681856 bytes (133562.74 MB / 130.43 GiB)
  CONTROLES C1 APROBADOS. Procediendo a C2.
  ```
- **`HECHO`** Excepción documentada en C1: `reports/.gitkeep` (`2 bytes`) estaba en `v6_lista_borrado.csv` por la instrucción B6 (`reports/ completo`). Antes de borrar nada se detuvo y consultó al usuario, quien autorizó expresamente: *"Borrar también `reports/.gitkeep` (borrar los 169 archivos y eliminar la carpeta `reports/` por completo, según B6 'reports/ completo')"*. Ningún otro `.gitkeep` del proyecto estuvo en la lista de borrado.

### C2. Borrado de los 169 archivos y limpieza de carpetas vacías

- **`HECHO`** Se aplicó `unlink(p, recursive = FALSE, force = FALSE)` únicamente sobre las 169 rutas autorizadas (168 de `v6_lista_borrado.csv` + `docs/articulos_cientificos_lightgbm.md`).
- **`HECHO`** Posteriormente se evaluaron de abajo hacia arriba (`bottom-up`) todas las carpetas bajo los 7 prefijos permitidos, eliminando exclusivamente las **26 carpetas que quedaron 100 % vacías** (`0` archivos y `0` subcarpetas, sin `.gitkeep`):
  - `_targets` (`_targets`, `meta`, `objects`, `user`, `workspaces`) — 5 carpetas
  - `reports` (`reports`, `.quarto`, `.quarto/typst`, `figuras`) — 4 carpetas
  - `informe_reproducible_ena` (`informe_reproducible_ena`, `.quarto`, `.quarto/_freeze`, `.quarto/_freeze/informe_reproducible_ena`, `.../execute-results`, `.quarto/idx`, `.quarto/project-cache`, `.quarto/project-cache/v8-15.0`, `.quarto/typst`, `.quarto/xref`, `datos`, `figuras`, `pipeline_r`, `pipeline_r/R`) — 14 carpetas
  - `results` (`results/05_modelamiento`, `results/06_evaluacion_test`, `results/07_shap_y_graficos`) — 3 carpetas
- **`HECHO`** Se conservaron intactas las **7 carpetas no vacías**: `data/processed` (conserva `ENA_2015_2025.duckdb` y `.gitkeep`), `docs` (conserva `articulos_cientificos_lightgbm.csv` y `.gitkeep`), `models` (conserva `.gitkeep`), `results`, `results/04_exploracion`, `results/07_evaluacion`, `results/08_resultados` (conservan sus `.gitkeep`).

### C3. Verificación post-borrado y espacio liberado

- **`HECHO`** Comprobación de eliminación e integridad de los archivos conservados:

| Verificación post-borrado | Resultado (`HECHO`) |
|---|---:|
| Rutas de las 169 borradas que aún existen en disco | **0 / 169** |
| Filas en `diagnosticos/salidas/v7_resultado_borrado.csv` con `borrado == TRUE` | **169 / 169** (`0` errores) |
| Archivos regulares de `v6_lista_conservar.csv` existentes con **mismo tamaño** | **190 / 190** (`0` faltantes, `0` cambios) |
| Archivos en `renv/library/` post-borrado vs pre-borrado | **5,658** (`242,877,773 B`) = idéntico |
| Tamaño liberado (suma exacta de los 169 archivos borrados) | **1,436.613 MB (1.4029 GiB)** |
| Espacio libre en disco `C:` **ANTES** (`cmd /c dir /-c .`) | **140,050,681,856 bytes** (`133,562.74 MB` / `130.43 GiB`) |
| Espacio libre en disco `C:` **DESPUÉS** (`cmd /c dir /-c .`) | **141,556,416,512 bytes** (`134,998.72 MB` / `131.83 GiB`) |
| **Delta real de espacio libre en disco `C:`** | **`+1,435.98 MB` (`+1.4023 GiB`)** |

- **`HECHO`** Verificación adicional de activos críticos tras C3:
  ```text
  ruta                                 existe       bytes               mtime
  data/raw/ENA_2014_2024.csv             TRUE 12595433011 2026-11-14 15:21:25
  data/processed/ENA_2015_2025.duckdb    TRUE   175910912 2026-11-22 22:21:33
  R/00_config_y_utils.R                  TRUE       17789 2026-11-22 22:00:58
  _targets.R                             TRUE        7019 2026-11-23 09:37:50
  .Renviron                              TRUE         165 2026-11-22 20:57:24
  .Rprofile                              TRUE          27 2026-11-19 11:38:51
  .gitignore                             TRUE         730 2026-11-30 21:55:32
  renv.lock                              TRUE      165145 2026-11-23 00:15:00
  ```
- **`INTERPRETACIÓN`** La pequeña diferencia de `0.63 MB` entre los `1,436.61 MB` sumados de los archivos borrados y el delta neto del volumen `C:` (`+1,435.98 MB`) es normal en Windows debido a actividad concurrente del sistema operativo y a la creación del propio CSV `v7_resultado_borrado.csv` / objetos de sesión temporal.

### C4. Commit local (`git add -A` + `git commit -F`)

- **`HECHO`** Resumen del staging (`git diff --cached --name-status`) antes del commit:
  - **`D` (deleted):** `122` archivos *(los 47 archivos restantes de los 169 borrados —como `data/processed/*.rds/*.csv/*.parquet`, `models/*`, `_targets/*`, `reports/.Renviron`, `.quarto/`, `.html`, `.pdf`— estaban excluidos por `.gitignore` y nunca habían sido rastreados por Git)*.
  - **`A` (added):** `6` archivos en `diagnosticos/` (todos < 0.03 MB; **0 archivos > 20 MB**):
    - `diagnosticos/43_paso3b2_borrar_artefactos.R` (`0.0170 MB`)
    - `diagnosticos/INFORME_PASO3B1.md` (`0.0165 MB`)
    - `diagnosticos/salidas/v6_lista_borrado.csv` (`0.0284 MB`)
    - `diagnosticos/salidas/v6_lista_conservar.csv` (`0.0288 MB`)
    - `diagnosticos/salidas/v6_staging_commit_inicial.csv` (`0.0248 MB`)
    - `diagnosticos/salidas/v7_resultado_borrado.csv` (`0.0116 MB`)
- **`HECHO`** Salida literal del commit (ejecutado con `git commit -F` desde archivo temporal UTF-8), `git log --oneline` y `git status`:
  ```text
  git commit -F (exit=0):
    [main 923e4dc] chore: borrar artefactos del pipeline v1 (Paso 3b-2)
     128 files changed, 1401 insertions(+), 16064 deletions(-)

  git log --oneline:
    923e4dc chore: borrar artefactos del pipeline v1 (Paso 3b-2)
    07a2e6e chore: estado inicial del pipeline v1 (respaldo antes de la reconstrucción)

  git status (post-commit inmediato):
    On branch main
    nothing to commit, working tree clean
  git remote -v: (ninguno)
  ```

---

## 3. Problemas Encontrados

1. **`HECHO` (resuelto antes de borrar) — Conflicto en C1 por `reports/.gitkeep`:** `v6_lista_borrado.csv` contenía `reports/.gitkeep` (`2 B`) debido a la regla B6 (`reports/ completo`), lo que chocó con la regla C1 (`ni ser un .gitkeep`). Se respetó la directiva de detenerse sin borrar nada y se consultó al usuario, quien autorizó expresamente eliminar también `reports/.gitkeep` y la carpeta `reports/` completa.
2. **`HECHO` (corregido en disco sin reescribir historial Git) — Bug de alcance `<<-` en `tryCatch` en `43_paso3b2_borrar_artefactos.R`:** Durante la ejecución inicial que generó el commit `923e4dc`, la asignación `ok_flag <<- ...` dentro de `tryCatch()` escribió en `.GlobalEnv` en lugar del frame local del `lapply()`, haciendo que el `v7_resultado_borrado.csv` registrado en `923e4dc` marcara `borrado = FALSE` (con `error = ""`) y reportara `0.0000 MB` en consola pese a haberse borrado efectivamente los 169 archivos (confirmado por `Rutas de las 169 que aun existen: 0`, `+1,435.98 MB` libres en disco y 122 eliminaciones en `git commit`). Al estar prohibidos `git reset`/`git rebase`/`--amend`, se corrigió el bug en `diagnosticos/43_paso3b2_borrar_artefactos.R` (devolviendo `list(ok, err)` desde `tryCatch`) y se regeneró `diagnosticos/salidas/v7_resultado_borrado.csv` verificando `!file.exists(ruta)` para las 169 filas (`169/169 borrado=TRUE`, suma `1,436.613 MB`). Estos dos archivos corregidos más el presente `INFORME_PASO3B2.md` quedan listos en el working tree para incluirse en el siguiente commit que autorices.

---

## 4. Lo NO Verificado

1. **Sincronización remota (`git remote` / `git push`):** Prohibido por alcance; el repositorio sigue siendo 100 % local.
2. **Ejecución del código `R/` o `targets::tar_make()` tras la limpieza:** Prohibido en Paso 3b-2; no se ejecutó ninguna etapa del pipeline ni de Quarto.
3. **Limpieza de `.tmp/` o reparación de `renv` / `.Renviron`:** Fuera del alcance del Paso 3b-2 (prohibido tocar `.tmp/`, `renv/` y `.Renviron`).
4. **Commit adicional de la corrección de `v7_resultado_borrado.csv` y de este informe:** No se creó un tercer commit no solicitado para mantener exactamente el historial pedido en C4 (`07a2e6e` y `923e4dc`).

---

## 5. Checklist Final

- [x] **Se borraron solo las 169 rutas autorizadas.** — **SÍ.** Evidencia (`HECHO`): `diagnosticos/salidas/v7_resultado_borrado.csv` registra exactamente las 169 rutas (168 de `v6_lista_borrado.csv`, incluyendo `reports/.gitkeep` por autorización explícita del usuario, más `docs/articulos_cientificos_lightgbm.md`), todas con `borrado = TRUE` y `0` existentes en disco, más las 26 carpetas que quedaron estrictamente vacías dentro de los prefijos permitidos.
- [x] **Todas las rutas de `v6_lista_conservar.csv` siguen intactas.** — **SÍ.** Evidencia (`HECHO`): en C3 se verificó `190/190` archivos individuales existentes con `0` faltantes y `0` cambios de tamaño, y `renv/library/` con `5,658` archivos y `242,877,773 bytes` idénticos antes y después.
- [x] **`data/raw/`, el `.duckdb`, `R/`, `renv/` y `.Renviron` no se tocaron.** — **SÍ.** Evidencia (`HECHO`): comprobación directa de `file.info()` post-borrado confirma intactos `data/raw/ENA_2014_2024.csv` (`12,595,433,011 B`, `2026-11-14`), `data/processed/ENA_2015_2025.duckdb` (`175,910,912 B`, `2026-11-22`), `R/00_config_y_utils.R` (`17,789 B`, `2026-11-22`), `_targets.R` (`7,019 B`, `2026-11-23`), `.Renviron` (`165 B`, `2026-11-22`), `.Rprofile` (`27 B`, `2026-11-19`) y `renv.lock` (`165,145 B`, `2026-11-23`).
- [x] **El commit se hizo y ningún archivo > 20 MB entró.** — **SÍ.** Evidencia (`HECHO`): commit `923e4dc chore: borrar artefactos del pipeline v1 (Paso 3b-2)` creado con `122` eliminaciones y `6` archivos añadidos en `diagnosticos/` (tamaño máximo `0.0288 MB`, `0` archivos > 20 MB).
- [x] **No se ejecutó `git remote`, `push`, `reset` ni `rebase`.** — **SÍ.** Evidencia (`HECHO`): solo se ejecutaron `git status`, `git add -A`, `git diff --cached`, `git commit -F`, `git log --oneline` y consulta `git remote -v` (resultado vacío `(ninguno)`).
- [x] **Cada afirmación marcada `HECHO`/`INTERPRETACIÓN` con evidencia.** — **SÍ.** Evidencia (`HECHO`): todas las secciones del informe separan explícitamente `HECHO` e `INTERPRETACIÓN` respaldados por salidas literales de consola y `v7_resultado_borrado.csv`.
- [x] **Se usó solo R y `git`.** — **SÍ.** Evidencia (`HECHO`): todo el proceso se ejecutó exclusivamente con `Rscript` de `R 4.6.1` y `git 2.49.0.windows.1`, sin Python.
