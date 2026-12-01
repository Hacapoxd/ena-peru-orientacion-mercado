# Informe Reproducible — Orientación Comercial Agrícola en el Perú (ENA 2015–2025)

Repositorio autocontenido y reproducible elaborado con **R**, **Quarto**, **VS Code / Positron**, **DuckDB**, **LightGBM**, **XGBoost**, **glmnet** y **`targets`** para la Facultad de Ingeniería Estadística e Informática (FINESI) de la Universidad Nacional del Altiplano de Puno (UNA Puno).

**Autores:**
- **Anderson Brian Flores Suaña** (`brian.fss821@gmail.com`)
- **Harrison Capia Tintaya** (`hacapoxd@gmail.com`)
- **Danny Christian Lopez Pajsi** (`dannylopez@est.unap.edu.pe`)

---

## Estructura de la carpeta

```text
informe_reproducible_ena/
├── _quarto.yml                      # Configuración del proyecto Quarto
├── informe_reproducible_ena.qmd     # Documento reproducible fuente (R + Quarto -> PDF)
├── informe_reproducible_ena.pdf     # Informe final compilado en PDF (< 10 MB)
├── referencias_ena.bib              # 44 referencias científicas verificadas en BibTeX
├── datos/                           # Tablas CSV procesadas y auditorías (< 0.25 MB)
├── figuras/                         # Figuras científicas de alta resolución (300 DPI)
└── pipeline_r/                      # Código fuente completo del pipeline reproducible
    ├── _targets.R                   # Grafo acíclico dirigido (DAG)
    ├── renv.lock                    # Versiones exactas de paquetes R
    └── R/                           # Módulos 00 al 08 (ingesta, modelado, SHAP y simulación)
```

---

## Cómo reproducir el informe PDF

### Opción 1: Desde VS Code o Positron
1. Abra la carpeta `informe_reproducible_ena/` en **VS Code** (con la extensión oficial de Quarto) o en **Positron**.
2. Abra `informe_reproducible_ena.qmd`.
3. Haga clic en **Render** (o presione `Ctrl + Shift + K`).
4. Quarto ejecutará los bloques de código en **R**, cargará dinámicamente las tablas desde `datos/`, validará las aserciones de integridad (`stopifnot`) y generará `informe_reproducible_ena.pdf` mediante el motor **Typst** integrado (sin requerir instalación externa de LaTeX).

### Opción 2: Desde terminal (R + Quarto CLI)
```bash
quarto render informe_reproducible_ena.qmd
```

> **Requisitos mínimos para compilar el informe:** Quarto $\ge 1.5$ (con Typst integrado), R $\ge 4.3$ y los paquetes `knitr` y `rmarkdown`.

---

## Reproducción completa desde microdatos crudos (INEI)

Por tamaño de archivo y políticas de GitHub, los microdatos brutos de la ENA (`6,091,850` registros) y los modelos binarios no se almacenan en este repositorio. Para reconstruir todo desde cero:

1. Descargue los microdatos públicos de la **Encuesta Nacional Agropecuaria (ENA 2015–2025)** desde el portal oficial de microdatos del INEI y colóquelos en `data/raw/`.
2. Restaure el entorno exacto desde `pipeline_r/renv.lock` mediante `renv::restore()`.
3. Ejecute el flujo completo orquestado por `targets`:
   ```r
   targets::tar_make()
   ```
   Esto ejecutará de forma determinista los módulos `R/00` a `R/08` bajo un presupuesto de memoria `< 3 GB` de RAM, regenerando todas las tablas en `datos/` y las figuras en `figuras/`.
