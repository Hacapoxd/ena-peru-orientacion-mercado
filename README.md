# Investigación en Ciencia de Datos: Encuesta Nacional Agraria del Perú (ENA 2014–2025)

Proyecto de investigación reproducible en **R**, **DuckDB** y **Quarto** (desarrollado en VS Code) para la integración, procesamiento, análisis exploratorio, modelado y reporte de la Encuesta Nacional Agraria del Perú (ENA) en el periodo **2014–2025**.

## Arquitectura de Directorios

```text
.
├── .gitignore
├── _targets.R
├── README.md
├── R/                          # Scripts modulares del pipeline (01 al 08)
├── data/
│   ├── raw/                    # Insumos crudos inmutables (CSVs, diccionarios, cuestionarios)
│   └── processed/              # Base local DuckDB y datasets limpios/transformados
├── docs/                       # Documentación metodológica curada
├── models/                     # Modelos entrenados serializados
├── reports/                    # Documento principal en Quarto (.qmd)
└── results/
    ├── 04_exploracion/         # Gráficos y tablas del análisis exploratorio
    ├── 07_evaluacion/          # Métricas, matrices de confusión y curvas de evaluación
    └── 08_resultados/          # Tablas e importancia de variables finales para reporte
```

## Nota Metodológica y Control de Versiones

- **Exclusión de datos y artefactos pesados:** Por su tamaño y para mantener el repositorio ágil, los directorios `data/raw/` y `data/processed/` (incluida la base de datos local en **DuckDB** `*.duckdb` y sus archivos WAL) así como `models/` están explícitamente excluidos del control de versiones en `.gitignore`. Cada carpeta conserva únicamente un archivo `.gitkeep` para preservar la estructura del proyecto.
- **Inmutabilidad de insumos:** Los archivos originales en `data/raw/` deben tratarse como de solo lectura; toda transformación debe ejecutarse de forma reproducible mediante los scripts en `R/` y orquestarse con `targets` (`_targets.R`).
