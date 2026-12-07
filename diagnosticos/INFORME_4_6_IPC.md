# INFORME 4.6 — Deflactación de `P1001A_TOTAL` con IPC Nacional INEI (cierre de P1)

**Fecha:** 2026-12-07  
**Norma rectora:** `docs/DECISIONES_VARIABLES_ENA.md` **v1.2.2** (§4.2-#27, §7 y §10-P1, commit `cdda99d`).  
**Scripts reproducibles (solo R):** `diagnosticos/83_generar_ipc_oficial.R` y `diagnosticos/84_verificar_46_ipc.R`.

---

## 1. Resumen (HECHO)

- Se descargó el cuadro oficial del **INEI** (*Índice de Precios al Consumidor a Nivel Nacional, Base Diciembre 2021 = 100*, archivo `n02_indice-precios_al_consumidor-nivel_nacional_nov26.xlsx`, MD5 `01fc23f208af9a395b8a245c98844432`, corte `2026-11`) y se generó `config/ipc_peru_2015_2025.csv` por script R (11 años, 12 meses completos por año, `0` cifras escritas a mano).
- Se actualizó `docs/DECISIONES_VARIABLES_ENA.md` a **v1.2.2** en commit propio (`cdda99d`) antes de programar.
- Se implementó `R/14_deflactar_ipc.R` (172 líneas; 4 funciones `<= 64` líneas; reutiliza `crear_vista_parquet` y `copiar_a_parquet` de `R/utils_io.R`), sus tests en `tests/testthat/test-14_deflactar_ipc.R` y 3 targets nuevos en `_targets.R` (`arch_ipc`, `dataset_modelo_deflactado`, `tabla_resumen_deflacion` autónomo), **sin tocar `config/config.yml`**.
- `targets::tar_make()` no re-ejecutó `db_ingesta`–`dataset_modelo_final`; la regeneración autónoma de `tabla_resumen_deflacion` tras borrar el CSV se verificó (`190 ms`, `1 completed, 19 skipped`).
- Verificación fila a fila en DuckDB sobre `1,218,953` filas: `0` IDs no emparejados, `0` diferencias en las otras `37` columnas (`38` intactas contando `ID_FILA_CULTIVO`), `0` NA, `0` negativos, error máximo absoluto `0.000e+00`, `lintr = 0` avisos y `testthat = 42` bloques / `402` aserciones (`0` fallos).

---

## 2. Serie oficial INEI generada (`config/ipc_peru_2015_2025.csv`)

- **Fuente:** INEI — Índice de Precios al Consumidor a Nivel Nacional (`Base Diciembre 2021 = 100`).
- **URL oficial:** `https://m.inei.gob.pe/media/MenuRecursivo/indices_tematicos/n02_indice-precios_al_consumidor-nivel_nacional_nov26.xlsx`
- **MD5 archivo fuente `.xlsx`:** `01fc23f208af9a395b8a245c98844432` (cache local en `diagnosticos/cache/ipc_oficial/`).
- **MD5 `config/ipc_peru_2015_2025.csv`:** `9b88df8094450684d409d61c2d174e3d` (`3,719` bytes, UTF-8 sin BOM, LF).
- **Fórmula aplicada:** `P1001A_TOTAL_real = P1001A_TOTAL / deflactor_base_dic2021`, donde `deflactor_base_dic2021 = ipc_promedio_anual / 100` (soles constantes de diciembre 2021 = 100; promedio aritmético exacto de los 12 meses oficiales de cada año).

| `ANIO` | `n_meses` | `ipc_promedio_anual` | `ipc_diciembre` | `deflactor_base_dic2021` |
|---:|---:|---:|---:|---:|
| 2015 | 12 | 82.089392 | 83.5497 | 0.82089392 |
| 2016 | 12 | 85.009067 | 86.3388 | 0.85009067 |
| 2017 | 12 | 87.554517 | 87.6361 | 0.87554517 |
| 2018 | 12 | 88.876058 | 89.8138 | 0.88876058 |
| 2019 | 12 | 90.877217 | 91.5011 | 0.90877217 |
| 2020 | 12 | 92.698158 | 93.4662 | 0.92698158 |
| 2021 | 12 | 96.657225 | 100.0000 | 0.96657225 |
| 2022 | 12 | 104.713167 | 108.5634 | 1.04713167 |
| 2023 | 12 | 111.473042 | 112.2665 | 1.11473042 |
| 2024 | 12 | 113.774933 | 114.3963 | 1.13774933 |
| 2025 | 12 | 115.451292 | 115.8826 | 1.15451292 |

---

## 3. Ejecución del pipeline y verificación con datos reales (HECHO)

### 3.1 `tar_make()` y prueba de regeneración autónoma

```text
=== tar_outdated() antes de tar_make() ===
[1] "dataset_modelo_deflactado" "tabla_resumen_deflacion"

=== tar_make() ===
INFO [2026-12-07 16:06:14] Etapa 14 OK (IPC dic 2021=100): filas=1218953
✔ dataset_modelo_deflactado completed [710ms, 14.75 MB]
✔ tabla_resumen_deflacion completed [150ms, 768 B]
✔ ended pipeline [6.9s, 2 completed, 18 skipped]

=== Prueba de regeneracion autonoma (borrar CSV y re-ejecutar tar_make) ===
[1] "tabla_resumen_deflacion"
✔ tabla_resumen_deflacion completed [190ms, 768 B]
✔ ended pipeline [6.1s, 1 completed, 19 skipped]
[OK] tabla_resumen_deflacion regenero su CSV de forma autonoma.
```

### 3.2 Verificación fila a fila, artefactos, `lintr` y `testthat` (`84_verificar_46_ipc.R`)

```text
=== 4.6.1 targets::tar_outdated() post tar_make ===
character(0)

=== 4.6.2 Artefactos y MD5 ===
config/ipc_peru_2015_2025.csv | bytes=3719 | md5=9b88df8094450684d409d61c2d174e3d
data/processed/ena_dataset_modelo_final.parquet | bytes=14480676 | md5=2e9f0aeb9175f074520dbb5996ae3b60
data/processed/ena_dataset_modelo_deflactado.parquet | bytes=14754516 | md5=2da47d2ca6a10253226fadce192ebaf3
results/14_deflactar/tablas/resumen_deflacion_p1001a.csv | bytes=768 | md5=b421cc96c39a982bf3832a529db6aaf2

=== 4.6.3 Verificacion completa fila a fila (DuckDB 3GB) ===
Filas=1218953 | Cols=39 | IDs_no_emp=0 | Diffs otras 37 cols=0 | NA_def=0 | Neg_def=0 | max_err_abs=0.000e+00

=== 4.6.5 lintr ===
Total lints: 0

=== 4.6.6 testthat ===
RESUMEN TESTTHAT: bloques=42, passed=402, failed=0, error=0, skipped=0, warning=0
```

### 3.3 Comparación nominal vs. real — solo Train `2015–2023` (anti-fuga `DEC §7`)

> **Nota anti-fuga:** 2024 (Valid) y 2025 (Test) se excluyen deliberadamente de esta tabla descriptiva (`WHERE ANIO <= 2023`). Las medianas/medias mostradas son **sin ponderar** (el salto 2022→2023 refleja el cambio de marco muestral MIDAGRI documentado en `DEC §6`; las cifras descriptivas del paper se reportarán ponderadas en el EDA).

| `ANIO` | `n_filas` | Deflactor | Mediana nominal (S/) | Mediana real dic. 2021 (S/) | Media nominal (S/) | Media real dic. 2021 (S/) |
|---:|---:|---:|---:|---:|---:|---:|
| 2015 | 100,061 | 0.82089392 | 645.00 | 785.73 | 3,513.81 | 4,280.47 |
| 2016 | 116,527 | 0.85009067 | 550.00 | 646.99 | 2,699.46 | 3,175.50 |
| 2017 | 120,029 | 0.87554517 | 600.00 | 685.29 | 2,640.75 | 3,016.12 |
| 2018 | 117,294 | 0.88876058 | 525.00 | 590.71 | 3,420.78 | 3,848.93 |
| 2019 | 115,757 | 0.90877217 | 665.00 | 731.76 | 3,281.50 | 3,610.92 |
| 2021 | 121,660 | 0.96657225 | 820.00 | 848.36 | 2,960.65 | 3,063.04 |
| 2022 | 105,066 | 1.04713167 | 1,030.00 | 983.64 | 4,504.97 | 4,302.20 |
| 2023 | 111,788 | 1.11473042 | 1,489.50 | 1,336.20 | 8,172.81 | 7,331.65 |

---

## 4. Autochequeo frente a reglas del proyecto (INTERPRETACIÓN)

| Regla | Estado | Evidencia |
|---|:---:|---|
| Orden normativo (`DECISIONES` antes de código) | `cumple` | Commit `cdda99d` (`DECISIONES` v1.2.2) previo a `1515db4`. |
| Solo R; cero cifras a mano | `cumple` | `config/ipc_peru_2015_2025.csv` generado desde `.xlsx` oficial INEI por `diagnosticos/83_generar_ipc_oficial.R`. |
| Tamaño (`<= 300` líneas/archivo, `<= 100` líneas/función) | `cumple` | `R/14_deflactar_ipc.R`: `172` líneas; máx. función `deflactar_p1001a_parquet` (`64` líneas). |
| Reutilización y validaciones `checkmate` | `cumple` | Usa `crear_vista_parquet` y `copiar_a_parquet` (`R/utils_io.R`); valida todas las entradas en `R/14_deflactar_ipc.R`. |
| Anti-fuga (`DEC §7`) y reproducibilidad DAG | `cumple` | Base dic. 2021 = 100; `exportar_resumen_deflacion()` filtra `ANIO <= 2023` y regenera su CSV de forma autónoma (`190 ms`); `db_ingesta` no se re-ejecutó. |
| Tests y `lintr` | `cumple` | `42` bloques / `402` aserciones (`0` fallos); `lintr = 0` avisos; `tar_outdated() == character(0)`. |

---

## 5. Lo NO verificado

1. **`config/variables.yml` y `docs/diccionario_variables.csv`:** No se modificaron para no invalidar `dataset_modelo` ni `diccionario_variables`; la descripción textual de `P1001A_TOTAL` en `variables.yml` ya decía *"deflactado a soles constantes"* (sin detallar "base dic. 2021").
2. **Distribución ponderada de `P1001A_TOTAL` real:** Se evaluará en la etapa 30 (EDA ponderado con `survey`, solo Train).
3. **Cobertura `covr`:** No instalada en el entorno.

---

## 6. Commits del Paso 4.6

- **Commit 1 (DECISIONES v1.2.2):** `cdda99d` — `docs: DECISIONES v1.2.2 (cierre P1: deflactacion P1001A_TOTAL con IPC Nacional INEI base dic 2021)`
- **Commit 2 (Código, IPC y tests):** `1515db4` — `feat(4.6): deflactacion P1001A_TOTAL con IPC Nacional INEI (R/14, config/ipc, targets y tests)`
- **Commit 3 (Informe y scripts):** `80060ac` — `docs(4.6): informe y verificaciones IPC`
- **Commit 4 (Corrección anti-fuga, target autónomo e informe):** `fix(4.6): resumen IPC solo Train, target autonomo e informe completo`
