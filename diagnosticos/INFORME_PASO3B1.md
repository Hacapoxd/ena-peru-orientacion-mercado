# Informe Paso 3b-1: Preparación de Git Local y Lista de Artefactos Viejos (Sin Borrar)

- **Proyecto:** Ciencia de Datos – Encuesta Nacional Agropecuaria (ENA 2015–2025)
- **Raíz del proyecto:** `C:/Users/pc/Downloads/data_science/Data_Science_`
- **Fecha de ejecución:** `2026-11-30 21:56:12 -05`
- **Herramientas utilizadas:** `R version 4.6.1 (2026-06-24 ucrt)` y `git version 2.49.0.windows.1` (sin Python)
- **Script reproducible:** `diagnosticos/42_paso3b1_git_y_lista.R`
- **Salidas generadas en `diagnosticos/salidas/` (`v6_`):**
  - `v6_gitignore_original.txt` (604 bytes — respaldo íntegro previo a edición)
  - `v6_staging_commit_inicial.csv` (292 archivos incluidos en el commit inicial)
  - `v6_lista_borrado.csv` (168 archivos candidatos a borrado — **NO borrados**)
  - `v6_lista_conservar.csv` (191 entradas a conservar, incluyendo `renv/library/` resumida en 1 fila)

> **Convención de rigor:** Cada afirmación está explícitamente etiquetada como **`HECHO`** (respaldada por salida literal de R o `git`) o **`INTERPRETACIÓN`** (observación técnica derivada).

---

## 1. Resumen Ejecutivo (máx. 5 puntos)

1. **`HECHO`** Se respaldó `.gitignore` en `diagnosticos/salidas/v6_gitignore_original.txt` (`604 B`, MD5 `ef161309a0bd8c838a0263087be8fa31`) y se añadió al final el bloque del Paso 3b (`diagnosticos/cache/`, `diagnosticos/cache_pdfs/`, `*.parquet`, `*.rds`, `*.ubj`, `.Rhistory`), pasando de 49 a 57 líneas con las 49 líneas originales 100 % intactas. *(Evidencia: B1–B2)*
2. **`HECHO`** Se inicializó el repositorio Git local en la rama `main` (`git init -b main`), verificando `user.name = Brian`, `user.email = brian.fss821@gmail.com` y `git remote -v` vacío (sin remoto ni push). *(Evidencia: B3)*
3. **`HECHO`** Tras `git add .`, el staging contenía **292 archivos** que suman **15.5005 MB**, con archivo máximo de **2.5732 MB** (`diagnosticos/salidas/t3_check03_produccion_gt_100000kg.csv`), **0 archivos > 20 MB** y **0 archivos excluidos** (`data/raw/*`, `data/processed/*`, `models/*` salvo `.gitkeep`, `_targets/`, `renv/library/`, `.tmp/`, `.Renviron`, `diagnosticos/cache/`, `diagnosticos/cache_pdfs/`). *(Evidencia: B4, `v6_staging_commit_inicial.csv`)*
4. **`HECHO`** Se creó el commit inicial local **`07a2e6e`** con el mensaje exacto `"chore: estado inicial del pipeline v1 (respaldo antes de la reconstrucción)"`, quedando el árbol limpio al concluir B5 (`nothing to commit, working tree clean`). *(Evidencia: B5)*
5. **`HECHO`** Sin borrar ningún archivo, se generó `v6_lista_borrado.csv` con **168 archivos** que suman **1,436.6063 MB (1.4029 GiB)** y `v6_lista_conservar.csv` con **191 entradas** (**12,523.4079 MB** / 12.23 GiB, **0 solapamiento**). El archivo `docs/articulos_cientificos_lightgbm.md` (`7,221 B`) quedó **sin clasificar** y reportado aparte para tu decisión. *(Evidencia: B6)*

---

## 2. Resultados por Tarea (B1–B6)

### B1. Respaldo de `.gitignore`

- **`HECHO`** Antes de editar `.gitignore`, se copió a `diagnosticos/salidas/v6_gitignore_original.txt`:
  ```text
  Respaldo creado: diagnosticos/salidas/v6_gitignore_original.txt
  MD5 .gitignore actual (antes de B2): ef161309a0bd8c838a0263087be8fa31 | bytes: 604
  MD5 respaldo original              : ef161309a0bd8c838a0263087be8fa31 | bytes: 604
  ```

### B2. Actualización de `.gitignore` (sin borrar líneas existentes)

- **`HECHO`** Se anexó el bloque solicitado al final de `.gitignore` (`730 bytes`, MD5 `716327dd013630f5a47bae99a15c63cc`). Verificación programática: `Lineas originales: 49 | Lineas actuales: 57 | Todas las lineas originales intactas al inicio: TRUE`.
- **`HECHO`** Salida literal de las últimas 12 líneas de `.gitignore`:
  ```gitignore
  46 | 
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
  57 | .Rhistory
  ```

### B3. `git init` (rama `main`) y verificación de identidad Git

- **`HECHO`** Salida literal de inicialización y consulta de configuración (sin modificar `user.name` ni `user.email`):
  ```text
  git init -b main (exit=0):
    Initialized empty Git repository in C:/Users/pc/Downloads/data_science/Data_Science_/.git/
  Rama actual (HEAD): main
  git config user.name : Brian
  git config user.email: brian.fss821@gmail.com
  git remote -v        : (ninguno)
  ```

### B4. `git add .` y auditoría de staging previa al commit

- **`HECHO`** Resumen del staging (`git -c core.quotepath=false diff --cached --name-only`):
  - **Total de archivos en staging:** `292`
  - **Tamaño total combinado:** `15.5005 MB`
  - **Archivo más grande:** `2.5732 MB` (`diagnosticos/salidas/t3_check03_produccion_gt_100000kg.csv`)
  - **Archivos > 20 MB:** **`0`** (guardrail cumplido; el mayor representa solo el 12.9 % del umbral de 20 MB)
  - Inventario completo de los 292 archivos y sus tamaños guardado en `diagnosticos/salidas/v6_staging_commit_inicial.csv`.

#### Tabla B4.1 — Top 10 archivos más grandes en staging

| # | Archivo en staging | Tamaño (MB) | Tamaño (bytes) |
|---:|---|---:|---:|
| 1 | `diagnosticos/salidas/t3_check03_produccion_gt_100000kg.csv` | 2.5732 | 2,698,201 |
| 2 | `informe_reproducible_ena/figuras/fig2_shap_beeswarm_completo_vs_exante.png` | 1.0803 | 1,132,767 |
| 3 | `reports/figuras/fig2_shap_beeswarm_completo_vs_exante.png` | 1.0803 | 1,132,767 |
| 4 | `results/07_shap_y_graficos/fig2_shap_beeswarm_completo_vs_exante.png` | 1.0803 | 1,132,767 |
| 5 | `results/07_evaluacion/04_explicabilidad_shap_y_niveles_2025.png` | 0.3022 | 316,863 |
| 6 | `informe_reproducible_ena/figuras/ej_03_heatmap_region_area_2025.png` | 0.2547 | 267,041 |
| 7 | `reports/figuras/ej_03_heatmap_region_area_2025.png` | 0.2547 | 267,041 |
| 8 | `results/08_resultados/ej_03_heatmap_region_area_2025.png` | 0.2547 | 267,041 |
| 9 | `informe_reproducible_ena/figuras/fig4_estabilidad_spearman_modelos_y_periodos.png` | 0.2517 | 263,934 |
| 10 | `reports/figuras/fig4_estabilidad_spearman_modelos_y_periodos.png` | 0.2517 | 263,934 |

#### Tabla B4.2 — Verificación de exclusiones obligatorias en staging

| Patrón / ruta que NO debe entrar al staging | Archivos encontrados (`HECHO`) | Estado |
|---|---:|---|
| `data/raw/*` *(excl. `.gitkeep`)* | 0 | OK |
| `data/processed/*` *(excl. `.gitkeep`)* | 0 | OK |
| `models/*` *(excl. `.gitkeep`)* | 0 | OK |
| `_targets/*` | 0 | OK |
| `renv/library/*` | 0 | OK |
| `.tmp/*` | 0 | OK |
| `.Renviron` *(raíz y `reports/.Renviron`)* | 0 | OK |
| `diagnosticos/cache/*` | 0 | OK |
| `diagnosticos/cache_pdfs/*` | 0 | OK |
| `*.parquet`, `*.rds`, `*.ubj`, `*.duckdb` | 0 | OK |

- **`HECHO`** Nota de transparencia: los 9 marcadores `.gitkeep` (`data/processed/.gitkeep`, `data/raw/.gitkeep`, `docs/.gitkeep`, `models/.gitkeep`, `R/.gitkeep`, `reports/.gitkeep`, `results/04_exploracion/.gitkeep`, `results/07_evaluacion/.gitkeep`, `results/08_resultados/.gitkeep`) sí entraron en staging conforme a las reglas explícitas `!*/.gitkeep` del `.gitignore` original.

### B5. Commit inicial local, `git log --oneline` y `git status`

- **`HECHO`** Salida literal del commit y verificación inmediata:
  ```text
  git commit (exit=0):
    [main (root-commit) 07a2e6e] chore: estado inicial del pipeline v1 (respaldo antes de la reconstrucción)
     292 files changed, 94606 insertions(+)

  git log --oneline:
    07a2e6e chore: estado inicial del pipeline v1 (respaldo antes de la reconstrucción)

  git status (inmediatamente despues del commit):
    On branch main
    nothing to commit, working tree clean
  ```
- **`HECHO`** Después de generar las salidas de B6 (`v6_lista_borrado.csv`, `v6_lista_conservar.csv`, `v6_staging_commit_inicial.csv`) y este informe, `git status --short` muestra únicamente dichos archivos nuevos sin rastrear bajo `diagnosticos/` (ningún archivo rastreado fue modificado ni eliminado).

### B6. Listas de borrado y conservación (NO SE BORRÓ NADA)

- **`HECHO`** Se generaron `diagnosticos/salidas/v6_lista_borrado.csv` y `diagnosticos/salidas/v6_lista_conservar.csv` con **0 solapamiento** entre ambas listas.

#### Tabla B6.1 — Resumen de `v6_lista_borrado.csv` por grupo (SOLO LISTADO; nada borrado)

| Grupo | Nº de archivos | Tamaño (MB / MiB) | Alcance aplicado (`HECHO`) |
|---|---:|---:|---|
| `_targets` | 13 | 28.9353 | `_targets/` completo |
| `data/processed` | 14 | 1,174.8821 | Todo excepto `ENA_2015_2025.duckdb` y `.gitkeep` |
| `docs` | 3 | 0.0220 | `diccionario_homologado_2015_2025.csv`, `diccionario_variables_modelo_limpio.csv`, `documentacion_tecnica_pipeline.txt` |
| `informe_reproducible_ena` | 53 | 6.4250 | Carpeta completa |
| `models` | 8 | 209.5210 | Todo excepto `.gitkeep` |
| `raiz` | 1 | 0.0678 | `articulo_ena_ieee.tex` |
| `reports` | 16 | 11.5073 | Carpeta completa (incluye `reports/.Renviron`) |
| `results` | 60 | 5.2460 | Subcarpetas `04_` a `08_` completas, excepto los 3 `.gitkeep` |
| **TOTAL A BORRAR** | **168 archivos** | **1,436.6063 MB (1.4029 GiB)** | **1,506,390,848 bytes totales (NO borrados aún)** |

#### Resumen de `v6_lista_conservar.csv`

- **`HECHO`** Contiene **191 entradas** (correspondientes a **5,848 archivos individuales** al resumir `renv/library/` en 1 fila de `81 paquetes / 5,658 archivos`) por un total de **12,523.4079 MB (12.2299 GiB)**, cubriendo exactamente: `data/raw/` (18 arch.), `diagnosticos/` scripts/informes/salidas (129 arch. al momento del escaneo), `auditorias/` (3 arch.), `R/` (13 arch.), `_targets.R`, `renv/` (3 arch. raíz + fila resumen de `renv/library/`), `renv.lock`, `.Rprofile`, `.Renviron`, `.gitignore`, `README.md`, `INFORME_INICIAL_ESTRUCTURA_PROYECTO.md`, `matriz_citas_anotada.md`, `referencias_ena.bib`, `docs/articulos_cientificos_lightgbm.csv`, `docs/.gitkeep`, `data/processed/ENA_2015_2025.duckdb`, y los 5 marcadores `.gitkeep` preservados en `data/processed/`, `models/` y `results/`.

#### Reporte aparte: archivo `.md` en `docs/` (SIN CLASIFICAR — queda a tu decisión)

- **`HECHO`** Metadatos exactos:
  - **Nombre exacto:** `docs/articulos_cientificos_lightgbm.md`
  - **Tamaño:** `0.0069 MB` (`7,221 bytes`)
  - **Fecha de modificación:** `2026-11-16 00:25:52`
  - **Extensión:** `36` líneas
  - **Inclusión en listas:** `En v6_lista_borrado.csv: FALSE` | `En v6_lista_conservar.csv: FALSE`
- **`HECHO`** Resumen literal de su contenido (2 secciones):
  1. **`## 1. Tabla de los 12 Artículos Científicos de Respaldo`:** versión Markdown de la revisión bibliográfica con 12 artículos indexados sobre LightGBM, métricas y explicabilidad SHAP (Ke et al. 2017; Lundberg et al. 2020; Mahesh & Soundrapandiyan 2024; Liang et al. 2022; Chala & Ray 2023; Wang et al. 2025; Kenzi et al. 2026; Yan et al. 2025; Wu et al. 2025; Du et al. 2025; Chicco & Jurman 2020; Saito & Rehmsmeier 2015), incluyendo revista/editorial, DOI/URL, validación y métricas — contenido paralelo a `docs/articulos_cientificos_lightgbm.csv`.
  2. **`## 2. Síntesis Metodológica: Qué tomamos de estos 12 artículos para los scripts 03–06`:** resume el esquema temporal (*Rolling-Origin* + *Hold-out* 2025), 14 métricas y explicabilidad dual, pero **cita cifras concretas del pipeline v1** (`2015–2023: 943,271 cultivos`, `2024: 165,700 cultivos`, `best_iter = 1,155 < 3,000`, `2025: 158,721 cultivos`, `29 Variables Verificadas`).
- **`INTERPRETACIÓN`** Su Sección 1 es bibliografía reutilizable (complementaria al `.csv` que ya decides conservar), mientras que su Sección 2 contiene métricas/conteos heredados del pipeline v1 que quedarán obsoletos tras la reconstrucción v2. Queda sin clasificar para que decidas si conservarlo, actualizarlo o incluirlo en el borrado.

#### Trazabilidad de otros elementos fuera de ambas listas (fuera de `.git/`)

- **`HECHO`** Para asegurar contabilidad del 100 % del proyecto, los únicos elementos no incluidos ni en `v6_lista_borrado.csv` ni en `v6_lista_conservar.csv` son:
  - `docs/articulos_cientificos_lightgbm.md` (`1` archivo, `0.0069 MB` — pendiente de tu decisión)
  - `.tmp/` (`3,907` archivos, `127.9973 MB` — gestión separada según Adenda Paso 3a)
  - `diagnosticos/cache/` (`4` archivos `.parquet`, `104.1493 MB` — caché local de diagnóstico ignorado por `.gitignore`)
  - `diagnosticos/cache_pdfs/` (`32` archivos, `7.3638 MB` — caché local de extracción PDF ignorado por `.gitignore`)

---

## 3. Problemas Encontrados

1. **`HECHO` (resuelto durante B5) — Comillas en `system2("git", c("commit", "-m", ...))` en Windows:** En la primera corrida del script, `system2()` en Windows pasó las palabras del mensaje de commit sin entrecomillado automático, haciendo fallar `git commit` con `error: pathspec 'estado' did not match...`. Se corrigió en `diagnosticos/42_paso3b1_git_y_lista.R` escribiendo el mensaje UTF-8 en un archivo temporal (`tempfile()`) y pasando `git commit -F <shQuote(msg_file)>`, logrando un commit limpio (`07a2e6e`) con la tilde de `"reconstrucción"` intacta.
2. **`HECHO` (informativo) — Avisos de fin de línea `LF will be replaced by CRLF` en `git add .`:** Git en Windows (`core.autocrlf=true` por defecto) emitió avisos de normalización LF/CRLF para archivos de texto; no impidió ni alteró el commit.
3. **`HECHO` (informativo) — Entrada `.Rhistory` repetida en `.gitignore`:** `.Rhistory` ya figuraba en la línea 18 del `.gitignore` original y quedó también en la línea 57 al anexar literalmente el bloque del Paso 3b sin borrar líneas existentes. Es inofensivo para Git.
4. **`HECHO` (esperado por secuencia B5→B6) — Archivos `v6_` generados después del commit:** `v6_lista_borrado.csv`, `v6_lista_conservar.csv`, `v6_staging_commit_inicial.csv` y `diagnosticos/INFORME_PASO3B1.md` se generan tras el commit `07a2e6e`, por lo que figuran como `untracked (??)` en `git status` hasta un próximo commit si deseas incluirlos.

---

## 4. Lo NO Verificado

1. **Conectividad o publicación remota (`git remote` / `git push`):** Prohibido expresamente en las reglas del Paso 3b-1; el repositorio es estrictamente local (`git remote -v` vacío).
2. **Simulación o ejecución real de borrado de los 168 archivos de `v6_lista_borrado.csv`:** Prohibido expresamente ("NO BORRAR NADA"); todos los archivos permanecen intactos en disco.
3. **Verificación de contenido interno línea por línea de los 168 archivos listados para borrado:** La clasificación siguió literalmente las reglas de carpeta/archivo especificadas en B6 y sus metadatos (`file.info`), salvo `docs/articulos_cientificos_lightgbm.md`, cuyo contenido sí se leyó completo para resumirlo aparte.
4. **Limpieza de `.tmp/` o edición de `.Renviron`:** Fuera del alcance del Paso 3b-1 (prohibido editar `.Renviron` y borrar archivos).

---

## 5. Checklist Final

- [x] **No se borró, movió ni renombró ningún archivo.** — **SÍ.** Evidencia (`HECHO`): se verificó la existencia e integridad intacta de `articulo_ena_ieee.tex` (`71,101 B`, `2026-11-23 15:43:27`), `reports/.Renviron` (`180 B`, `2026-11-23 16:23:28`), `data/processed/ENA_2015_2025.duckdb` (`175,910,912 B`, `2026-11-22 22:21:33`), y `git status --short` muestra `0` eliminaciones (`D`) ni renombramientos (`R`).
- [x] **Solo se editó `.gitignore` (y se respaldó antes).** — **SÍ.** Evidencia (`HECHO`): respaldo creado previamente en `diagnosticos/salidas/v6_gitignore_original.txt` (`604 B`, MD5 `ef161309a0bd8c838a0263087be8fa31`); `.Renviron` (`165 B`, `2026-11-22 20:57:24`), `.Rprofile` (`27 B`, `2026-11-19 11:38:51`), `renv.lock` (`165,145 B`, `2026-11-23 00:15:00`), `_targets.R` (`7,019 B`, `2026-11-23 09:37:50`), `renv/activate.R` (`41,698 B`, `2026-11-19 11:38:51`) y `renv/settings.json` (`520 B`, `2026-11-19 11:38:51`) conservan exactamente sus tamaños y fechas originales.
- [x] **Ningún archivo > 20 MB entró al commit.** — **SÍ.** Evidencia (`HECHO`): de los 292 archivos del commit `07a2e6e` (total `15.5005 MB`), el archivo más grande es `diagnosticos/salidas/t3_check03_produccion_gt_100000kg.csv` con **`2.5732 MB`** (`2,698,201 bytes`); `Archivos en staging > 20 MB: 0` (ver `v6_staging_commit_inicial.csv`).
- [x] **No se ejecutó `git remote` ni `git push`.** — **SÍ.** Evidencia (`HECHO`): solo se ejecutaron `git init -b main`, `git add .`, `git commit` local y consultas de lectura (`git status`, `git log`, `git config`, `git diff`, `git remote -v`), devolviendo `git remote -v` vacío.
- [x] **No se instaló ningún paquete ni se modificó `renv`.** — **SÍ.** Evidencia (`HECHO`): el script no invoca `install.packages`, `remove.packages` ni funciones de `renv`; `renv.lock`, `renv/activate.R` y `renv/settings.json` permanecen sin cambios.
- [x] **Cada afirmación marcada `HECHO`/`INTERPRETACIÓN` con evidencia.** — **SÍ.** Evidencia (`HECHO`): todas las secciones del informe llevan etiqueta explícita `HECHO` o `INTERPRETACIÓN` junto con salidas literales de consola, hashes MD5 y archivos CSV `v6_*.csv`.
- [x] **Se usó solo R y `git`.** — **SÍ.** Evidencia (`HECHO`): toda la ejecución se realizó únicamente mediante `Rscript` de `R 4.6.1` (`diagnosticos/42_paso3b1_git_y_lista.R`) e invocaciones locales a `git 2.49.0.windows.1`, sin Python.
