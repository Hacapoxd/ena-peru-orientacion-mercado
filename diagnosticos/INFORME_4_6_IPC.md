# INFORME 4.6 — Deflactación de `P1001A_TOTAL` con IPC Nacional INEI (cierre de P1)

**Fecha:** 2026-12-07  
**Norma rectora:** `docs/DECISIONES_VARIABLES_ENA.md` **v1.2.2** (§4.2-#27 y §10-P1, commit `cdda99d`).  
**Scripts reproducibles (solo R):** `diagnosticos/83_generar_ipc_oficial.R` y `diagnosticos/84_verificar_46_ipc.R`.

---

## 1. Resumen (HECHO)

- Se descargó el cuadro oficial del **INEI** (*Índice de Precios al Consumidor a Nivel Nacional, Base Diciembre 2021 = 100*, archivo `n02_indice-precios_al_consumidor-nivel_nacional_nov26.xlsx`, MD5 `01fc23f208af9a395b8a245c98844432`, corte `2026-11`) y se generó `config/ipc_peru_2015_2025.csv` por script R (11 años, 12 meses completos por año, `0` cifras escritas a mano).
- Se actualizó `docs/DECISIONES_VARIABLES_ENA.md` a **v1.2.2** en commit propio (`cdda99d`) antes de programar.
- Se implementó `R/14_deflactar_ipc.R` (144 líneas; 3 funciones `<= 69` líneas; reutiliza `crear_vista_parquet` y `copiar_a_parquet` de `R/utils_io.R`), sus tests en `tests/testthat/test-14_deflactar_ipc.R` y 3 targets nuevos en `_targets.R` (`arch_ipc`, `dataset_modelo_deflactado`, `tabla_resumen_deflacion`), **sin tocar `config/config.yml`** (commit `1515db4`).
- `targets::tar_make()` ejecutó únicamente los 3 targets nuevos en `7.7 s` (`3 completed, 17 skipped`); `db_ingesta`–`dataset_modelo_final` permanecieron intactos.
- Verificación fila a fila en DuckDB sobre `1,218,953` filas: `0` diferencias en las otras 37 columnas, `0` NA, `0` negativos, error máximo absoluto `0.000e+00`, `lintr = 0` avisos, `testthat = 42` bloques / `400` aserciones (`0` fallos).

---

## 2. Serie oficial INEI generada (`config/ipc_peru_2015_2025.csv`)

- **Fuente:** INEI — Índice de Precios al Consumidor a Nivel Nacional (`Base Diciembre 2021 = 100`).
- **URL oficial:** `https://m.inei.gob.pe/media/MenuRecursivo/indices_tematicos/n02_indice-precios_al_consumidor-nivel_nacional_nov26.xlsx`
- **MD5 archivo fuente `.xlsx`:** `01fc23f208af9a395b8a245c98844432` (cache local en `diagnosticos/cache/ipc_oficial/`).
- **MD5 `config/ipc_peru_2015_2025.csv`:** `9b88df8094450684d409d61c2d174e3d` (`3,719` bytes, UTF-8 sin BOM, LF).
- **Fórmula aplicada:** `P1001A_TOTAL_real = P1001A_TOTAL / deflactor_base_dic2021`, donde `deflactor_base_dic2021 = ipc_promedio_anual / 100` (soles constantes de diciembre 2021 = 100; promedio aritmético de los 12 meses oficiales de cada año).

| `ANIO` | `n_meses` | `ipc_promedio_anual` | `ipc_diciembre` | `deflactor_base_dic2021` |
|---:|---:|---:|---:|---:|
| 2015 | 12 | 82.08939 | 83.5497 | 0.8208939 |
| 2016 | 12 | 85.00907 | 86.3388 | 0.8500907 |
| 2017 | 12 | 87.55452 | 87.6361 | 0.8755452 |
| 2018 | 12 | 88.87606 | 89.8138 | 0.8887606 |
| 2019 | 12 | 90.87722 | 91.5011 | 0.9087722 |
| 2020 | 12 | 92.69816 | 93.4662 | 0.9269816 |
| 2021 | 12 | 96.65722 | 100.0000 | 0.9665723 |
| 2022 | 12 | 104.71317 | 108.5634 | 1.0471317 |
| 2023 | 12 | 111.47304 | 112.2665 | 1.1147304 |
| 2024 | 12 | 113.77493 | 114.3963 | 1.1377493 |
| 2025 | 12 | 115.45129 | 115.8826 | 1.1545129 |

---

## 3. Ejecución del pipeline y verificación con datos reales (HECHO)

### 3.1 `tar_outdated()` y `tar_make()`

```text
=== tar_outdated() antes de tar_make() ===
[1] "dataset_modelo_deflactado" "tabla_resumen_deflacion" "arch_ipc"

=== tar_make() ===
+ arch_ipc dispatched
✔ arch_ipc completed [890ms, 3.72 kB]
+ dataset_modelo_deflactado dispatched
INFO [2026-12-07 15:47:59] Etapa 14 OK (IPC dic 2021=100): filas=1218953, anios=10
✔ dataset_modelo_deflactado completed [990ms, 14.75 MB]
+ tabla_resumen_deflacion dispatched
✔ tabla_resumen_deflacion completed [0ms, 925 B]
✔ ended pipeline [7.7s, 3 completed, 17 skipped]
```

### 3.2 Verificación fila a fila, artefactos, `lintr` y `testthat` (`84_verificar_46_ipc.R`)

```text
=== 4.6.1 targets::tar_outdated() post tar_make ===
character(0)

=== 4.6.2 Artefactos y MD5 ===
config/ipc_peru_2015_2025.csv | bytes=3719 | md5=9b88df8094450684d409d61c2d174e3d
data/processed/ena_dataset_modelo_final.parquet | bytes=14480676 | md5=2e9f0aeb9175f074520dbb5996ae3b60
data/processed/ena_dataset_modelo_deflactado.parquet | bytes=14754516 | md5=2da47d2ca6a10253226fadce192ebaf3
results/14_deflactar/tablas/resumen_deflacion_p1001a.csv | bytes=925 | md5=e74ddac266440b764b115f17b3b5a03f

=== 4.6.3 Verificacion completa fila a fila (DuckDB 3GB) ===
Filas=1218953 | Cols=39 | IDs_no_emp=0 | Diffs otras 37 cols=0 | NA_def=0 | Neg_def=0 | max_err_abs=0.000e+00

=== 4.6.5 lintr ===
Total lints: 0

=== 4.6.6 testthat ===
RESUMEN TESTTHAT: bloques=42, passed=400, failed=0, error=0, skipped=0, warning=0
```

### 3.3 Comparación nominal vs. real (soles constantes de dic. 2021 = 100)

| `ANIO` | `n_filas` | Deflactor | Mediana nominal (S/) | Mediana real dic. 2021 (S/) | Media nominal (S/) | Media real dic. 2021 (S/) |
|---:|---:|---:|---:|---:|---:|---:|
| 2015 | 100,061 | 0.8208939 | 645.00 | 785.73 | 3,513.81 | 4,280.47 |
| 2016 | 116,527 | 0.8500907 | 550.00 | 646.99 | 2,699.46 | 3,175.50 |
| 2017 | 120,029 | 0.8755452 | 600.00 | 685.29 | 2,640.75 | 3,016.12 |
| 2018 | 117,294 | 0.8887606 | 525.00 | 590.71 | 3,420.78 | 3,848.93 |
| 2019 | 115,757 | 0.9087722 | 665.00 | 731.76 | 3,281.50 | 3,610.92 |
| 2021 | 121,660 | 0.9665723 | 820.00 | 848.36 | 2,960.65 | 3,063.04 |
| 2022 | 105,066 | 1.0471317 | 1,030.00 | 983.64 | 4,504.97 | 4,302.20 |
| 2023 | 111,788 | 1.1147304 | 1,489.50 | 1,336.20 | 8,172.81 | 7,331.65 |
| 2024 | 158,988 | 1.1377493 | 1,670.00 | 1,467.81 | 7,947.29 | 6,985.10 |
| 2025 | 151,783 | 1.1545129 | 1,870.00 | 1,619.73 | 9,581.54 | 8,299.21 |

---

## 4. Commits del Paso 4.6

- **Commit 1 (DECISIONES v1.2.2):** `cdda99d` — `docs: DECISIONES v1.2.2 (cierre P1: deflactacion P1001A_TOTAL con IPC Nacional INEI base dic 2021)`
- **Commit 2 (Código, IPC y tests):** `1515db4` — `feat(4.6): deflactacion P1001A_TOTAL con IPC Nacional INEI (R/14, config/ipc, targets y tests)`
- **Commit 3 (Informe y scripts):** `docs(4.6): informe y verificaciones IPC` (`diagnosticos/INFORME_4_6_IPC.md`, `diagnosticos/83_generar_ipc_oficial.R`, `diagnosticos/84_verificar_46_ipc.R`).
