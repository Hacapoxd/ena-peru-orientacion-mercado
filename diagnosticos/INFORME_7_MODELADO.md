# INFORME PASO 7 — Modelado predictivo, evaluación en Test 2025 y sensibilidad 2023 (Etapa 40)

- **Fecha:** 2026-12-07
- **Norma vigente:** `docs/DECISIONES_VARIABLES_ENA.md` **v1.2.5** (commit `f707334`, cierre de `P3` antes del código)
- **Implementación y tests:** `R/40_modelos.R`, `R/41_tuning.R`, `R/42_evaluacion.R`, `R/43_sensibilidad.R`, `_targets.R`, `tests/testthat/test-40_modelado.R` (commit `07c972f`)
- **Diagnóstico previo `P3`:** `diagnosticos/89_diag_7_pesos_p3.R`
- **Verificación integral:** `diagnosticos/90_verificar_7_modelado.R`
- **Entorno y cómputo:** R 4.6.1, `renv` 1.3.1, DuckDB 2.0.0 (`3GB`), `lightgbm`, `xgboost`, `glmnet`, `yardstick`, `targets`, `tarchetypes`, `testthat`, `lintr`. Intel Core i5-12500H (12 núcleos / 16 hilos, 15.6 GB RAM), ejecución estrictamente en serie con `6` hilos + `gc()`.

---

## 1. Resumen ejecutivo (HECHO vs INTERPRETACIÓN)

### HECHO (verificado sobre Test 2025, `151,783` filas, `8,778` UPMs `NSEGM`, `B = 1,000` réplicas bootstrap UPM)
- **Cierre de `P3` (pesos al entrenar):** en el diagnóstico previo (`89_diag_7_pesos_p3.R`), entrenar sin pesos (`W4_sin_peso`) superó a pesos crudos (`W1`), normalizados por año (`W2`) y normalizados + winsorizados `[p01, p99]` (`W3`) en **todas las métricas del Rolling CV** y por **`+0.0110` ROC-AUC / `-0.0127` Log-Loss** en `2023` (`deff_kish = 16.84`). Combinar `W4_sin_peso` con **recalibración Platt ponderada en `Valid 2024`** corrigió el `cal_ratio` en `Test 2025` de `0.9529 → 1.0036` (Ex-Ante LightGBM) y de `0.9668 → 0.9966` (Completo LightGBM), reduciendo `ECE` de `0.0211 → 0.0139` y `0.0148 → 0.0093`.
- **Pipeline `targets::tar_make()`:** corrió los **28 targets nuevos** en `1h 50m 32.8s` (`28 completed, 25 skipped`), dejando `tar_outdated() == character(0)`.
- **Escenario Ex-Ante (principal, 24 predictoras) — Evaluación única en Test 2025:**
  - **Ganador puntual: `LightGBM` (`lgb_07`)** — **`ROC-AUC = 0.8461 [0.8347, 0.8584]`**, **`PR-AUC = 0.8273 [0.8116, 0.8440]`**, **`Log-Loss = 0.4736 [0.4560, 0.4903]`**, **`Brier = 0.1557`**, **`F1 = 0.7263`** (`umbral = 0.30`), **`ECE = 0.0139`**.
  - **`XGBoost` (`xgb_06`)**: `ROC-AUC = 0.8455 [0.8342, 0.8576]`, `PR-AUC = 0.8272`, `Log-Loss = 0.4740`, `Brier = 0.1558`, `F1 = 0.7234`, `ECE = 0.0156`. Empate estadístico con `LightGBM` (`Δ ROC-AUC = +0.0006 [-0.0006, +0.0017]`, NS).
  - **`ElasticNet` (`enet_04`)**: `ROC-AUC = 0.8055 [0.7927, 0.8188]`, `PR-AUC = 0.7888`, `Log-Loss = 0.5229`, `Brier = 0.1738`, `F1 = 0.6967`, `ECE = 0.0388`. Tanto `LightGBM` (`+0.0404 [+0.0337, +0.0474]`) como `XGBoost` (`+0.0398 [+0.0333, +0.0468]`) superan significativamente a `ElasticNet` en las 5 métricas.
- **Escenario Completo (comparativo, 28 predictoras) — Evaluación única en Test 2025:**
  - **`XGBoost` (`xgb_06`)**: **`ROC-AUC = 0.9000 [0.8909, 0.9103]`**, **`PR-AUC = 0.8912 [0.8799, 0.9033]`**, **`Log-Loss = 0.3880 [0.3675, 0.4061]`**, **`Brier = 0.1230`**, **`F1 = 0.7951`**, **`ECE = 0.0093`**.
  - **`LightGBM` (`lgb_06`)**: **`ROC-AUC = 0.8997 [0.8904, 0.9098]`**, **`PR-AUC = 0.8911`**, **`Log-Loss = 0.3882`**, **`Brier = 0.1231`**, **`F1 = 0.7944`**, **`ECE = 0.0113`** (empate estadístico con `XGBoost`: `Δ ROC-AUC = -0.0003 [-0.0013, +0.0006]`, NS).
  - **`ElasticNet` (`enet_05`)**: `ROC-AUC = 0.8156`, `Log-Loss = 0.5140`, `F1 = 0.7001`. Los modelos GBDT superan a `ElasticNet` por **`+0.0838` a `+0.0841` ROC-AUC** y **`-0.1256` a `-0.1259` Log-Loss**.
- **Sensibilidad 2023 (entrenar solo con `2023 NSEGM` → `Valid 2024` → `Test 2025`):**
  - En `LightGBM` y `XGBoost`, el desempeño en Test 2025 es muy estable (`0.8376–0.8407` Ex-Ante; `0.8914–0.8923` Completo), aunque entrenar con la serie histórica completa `2015–2023` **supera significativamente** a entrenar solo con `2023` (`Δ = -0.0050` a `-0.0086` ROC-AUC en sensibilidad vs principal).
  - En `ElasticNet`, ocurre el efecto opuesto: entrenar solo con `2023` **mejora** significativamente (`+0.0079` Ex-Ante, `+0.0085` Completo).
- **Calidad y verificaciones:** recarga nativa de boosters `LightGBM` (`.txt`) y `XGBoost` (`.ubj`) verificada para Etapa 50 (`SHAP`), `lintr = 0` (`R`, `tests`, `_targets.R`), `testthat = 48 bloques / 459 aserciones pasadas / 0 fallos / 0 errores`.

### INTERPRETACIÓN (para el artículo científico)
- Un modelo **Ex-Ante** basado únicamente en características previas a la cosecha alcanza **`ROC-AUC = 0.846`** y excelente calibración (`ECE = 1.4 %`) fuera de tiempo en `2025`, lo cual confirma viabilidad práctica para focalización temprana de políticas agrícolas antes de la cosecha.
- La brecha enorme entre GBDT y `ElasticNet` (`+0.040` en Ex-Ante y **`+0.084` en Completo**) prueba que la orientación al mercado depende de **interacciones no lineales fuertes** (p. ej. escala cosechada × región × tipo de cultivo × prácticas agronómicas) que un modelo lineal aditivo no logra capturar.
- La divergencia en la sensibilidad `2023` (los GBDT **ganan** con el histórico `2015–2023`, mientras `ElasticNet` **pierde** por el cambio de marco) respalda usar **LightGBM Ex-Ante entrenado en `2015–2023`** como modelo principal para el análisis **SHAP (Paso 8)**.

---

## 2. Resultados consolidados en Test 2025 (IC 95 % por bootstrap UPM, `B = 1,000`)

### 2.1 Tabla principal (`results/42_evaluacion/tablas/42_tabla_metricas_test2025.csv`)

| Escenario | Modelo | Config | ROC-AUC [IC 95%] | PR-AUC [IC 95%] | Log-Loss [IC 95%] | Brier | F1 (umbral) | Cal. Ratio | ECE-10 |
|---|---|---|---:|---:|---:|---:|---:|---:|---:|
| Ex-Ante | **LightGBM** | `lgb_07` | **0.8461** [0.8347, 0.8584] | **0.8273** [0.8116, 0.8440] | **0.4736** [0.4560, 0.4903] | **0.1557** | **0.7263** (0.30) | **1.0036** | **0.0139** |
| Ex-Ante | XGBoost | `xgb_06` | 0.8455 [0.8342, 0.8576] | 0.8272 [0.8116, 0.8435] | 0.4740 [0.4565, 0.4904] | 0.1558 | 0.7234 (0.28) | 1.0065 | 0.0156 |
| Ex-Ante | ElasticNet | `enet_04` | 0.8055 [0.7927, 0.8188] | 0.7888 [0.7708, 0.8083] | 0.5229 [0.5073, 0.5366] | 0.1738 | 0.6967 (0.36) | 1.0207 | 0.0388 |
| Completo | LightGBM | `lgb_06` | 0.8997 [0.8904, 0.9098] | 0.8911 [0.8797, 0.9025] | 0.3882 [0.3684, 0.4058] | 0.1231 | 0.7944 (0.34) | 0.9966 | 0.0113 |
| Completo | **XGBoost** | `xgb_06` | **0.9000** [0.8909, 0.9103] | **0.8912** [0.8799, 0.9033] | **0.3880** [0.3675, 0.4061] | **0.1230** | **0.7951** (0.44) | **0.9965** | **0.0093** |
| Completo | ElasticNet | `enet_05` | 0.8156 [0.8039, 0.8280] | 0.7960 [0.7786, 0.8138] | 0.5140 [0.4978, 0.5294] | 0.1701 | 0.7001 (0.30) | 1.0319 | 0.0261 |

### 2.2 Comparaciones emparejadas en Test 2025 (`42_tabla_comparaciones_pareadas.csv`)

| Comparación (`A − B`) | Δ ROC-AUC [IC 95%] | Δ Log-Loss [IC 95%] | Sig. 95% |
|---|---:|---:|:---:|
| `ex_ante__lightgbm` vs `ex_ante__elasticnet` | +0.0404 [+0.0337, +0.0474] | -0.0492 [-0.0570, -0.0422] | SÍ |
| `ex_ante__xgboost` vs `ex_ante__elasticnet` | +0.0398 [+0.0333, +0.0468] | -0.0488 [-0.0566, -0.0419] | SÍ |
| `ex_ante__lightgbm` vs `ex_ante__xgboost` | +0.0006 [-0.0006, +0.0017] | -0.0004 [-0.0021, +0.0012] | NO |
| `completo__lightgbm` vs `completo__elasticnet` | +0.0838 [+0.0753, +0.0925] | -0.1256 [-0.1371, -0.1143] | SÍ |
| `completo__xgboost` vs `completo__elasticnet` | +0.0841 [+0.0758, +0.0926] | -0.1259 [-0.1373, -0.1139] | SÍ |
| `completo__lightgbm` vs `completo__xgboost` | -0.0003 [-0.0013, +0.0006] | +0.0002 [-0.0018, +0.0024] | NO |
| `completo__lightgbm` vs `ex_ante__lightgbm` | +0.0536 [+0.0475, +0.0597] | -0.0854 [-0.0951, -0.0767] | SÍ |
| `completo__xgboost` vs `ex_ante__xgboost` | +0.0545 [+0.0485, +0.0604] | -0.0860 [-0.0952, -0.0772] | SÍ |
| `completo__elasticnet` vs `ex_ante__elasticnet` | +0.0102 [+0.0057, +0.0151] | -0.0090 [-0.0144, -0.0037] | SÍ |

### 2.3 Sensibilidad 2023 vs Principal (`43_tabla_delta_sens_vs_principal.csv`, Test 2025)

| Escenario | Modelo | ROC Principal | ROC Sens. 2023 | Δ ROC (Sens − Princ) [IC 95%] | Δ Log-Loss [IC 95%] |
|---|---|---:|---:|---:|---:|
| Ex-Ante | LightGBM | 0.8463 | 0.8376 | -0.0086 [-0.0124, -0.0048] | +0.0137 [+0.0080, +0.0189] |
| Ex-Ante | XGBoost | 0.8457 | 0.8407 | -0.0050 [-0.0083, -0.0013] | +0.0094 [+0.0042, +0.0143] |
| Ex-Ante | ElasticNet | 0.8058 | 0.8138 | +0.0079 [+0.0036, +0.0128] | -0.0036 [-0.0080, +0.0008] |
| Completo | LightGBM | 0.8999 | 0.8914 | -0.0084 [-0.0116, -0.0053] | +0.0154 [+0.0103, +0.0206] |
| Completo | XGBoost | 0.9002 | 0.8923 | -0.0079 [-0.0110, -0.0048] | +0.0143 [+0.0095, +0.0195] |
| Completo | ElasticNet | 0.8161 | 0.8245 | +0.0085 [+0.0047, +0.0123] | -0.0071 [-0.0122, -0.0018] |

---

## 3. Hashes MD5 de tablas consolidadas y salidas de verificación

| Archivo | Tamaño (bytes) | MD5 |
|---|---:|---|
| `results/42_evaluacion/tablas/42_tabla_metricas_test2025.csv` | 10,458 | `e27df7170d1451539504e33af371eec2` |
| `results/42_evaluacion/tablas/42_tabla_comparaciones_pareadas.csv` | 5,285 | `79fb5f3cd78672b17039bb55ebd044ed` |
| `results/42_evaluacion/tablas/42_tabla_calibracion_deciles.csv` | 4,829 | `36d73eddad53353f9055437563154770` |
| `results/43_sensibilidad/tablas/43_tabla_sensibilidad_2023.csv` | 10,472 | `ff3af376f07f69ca26fbdffbb2935ae8` |
| `results/43_sensibilidad/tablas/43_tabla_delta_sens_vs_principal.csv` | 4,932 | `22f4943fb302d1b0ee73aa79c78e22ca` |

```text
=== 1. targets::tar_outdated() ===
character(0)
Recarga nativa LightGBM (.txt) y XGBoost (.ubj) OK para Ex-Ante y Completo.
lintr: R=0 | tests=0 | _targets.R=0
RESUMEN TESTTHAT: bloques=48 | passed=459 | failed=0 | error=0 | skipped=0
=== VERIFICACION PASO 7 COMPLETADA OK ===
```

---

## 4. Autochequeo contra las reglas del proyecto

| Regla | Estado | Evidencia |
|---|---|---|
| 100 % R, cero Python, cero instalación de paquetes | CUMPLE | Solo `lightgbm`, `xgboost`, `glmnet`, `yardstick`, `Matrix`, `duckdb`, `targets`, `tarchetypes` del `renv` existente |
| Norma actualizada antes del código | CUMPLE | `DECISIONES v1.2.5` (cierre de `P3`) en commit `f707334`, previo a `07c972f` |
| Archivos `<= 300` líneas y funciones `<= 100` líneas | CUMPLE | `40_modelos.R` = 291, `41_tuning.R` = 138, `42_evaluacion.R` = 276, `43_sensibilidad.R` = 144 |
| Cero invalidación de targets previos (`config.yml` intacto) | CUMPLE | `tar_make()` ejecutó `28 completed, 25 skipped` |
| Evaluación única en Test 2025, tuning solo Train, calibración solo Valid 2024 | CUMPLE | Candados de año en `interno_leer_train_modelo()`, split 85/15 UPM_GRUPO dentro de Train |
| Boosters guardados en formato nativo portable para Etapa 50 (SHAP) | CUMPLE | Recarga verificada de `models/42_*_lightgbm_modelo.txt` y `models/42_*_xgboost_modelo.ubj` |
| `lintr == 0` y suite completa `testthat` verde | CUMPLE | `lintr = 0`; `48 bloques / 459 passed / 0 failed / 0 error` |
| `docs/CONTEXTO_*` editados por el usuario sin tocar | CUMPLE | `git add` ejecutado solo con rutas explícitas |

---

## 5. Lo NO verificado en este paso

1. Todavía no se han generado las figuras comparativas de curvas ROC/PR/calibración ni el análisis de explicabilidad **SHAP (`shapviz`)** del mejor modelo Ex-Ante (`LightGBM`); eso corresponde a la **Etapa 50 (`R/50_shap.R`)** y **Etapa 60 (`R/60_figuras.R`)**.
2. El análisis de equidad/subgrupos en `Test 2025` (desempeño por región Costa/Sierra/Selva, por tipo de cultivo o por tamaño de UA) sobre las predicciones ya guardadas en `results/42_evaluacion/predicciones/*.parquet` se incorporará en las figuras/tablas del paper sin reentrenar modelos.

---

## 6. Trazabilidad de commits (Paso 7)

1. `f707334` — `docs: DECISIONES v1.2.5 (cierre P3 y protocolo Paso 7 Etapa 40)`
2. `07c972f` — `feat(7): modelado Etapa 40 (LightGBM, XGBoost, ElasticNet), bootstrap UPM y sensibilidad 2023`
3. *(Siguiente commit)* — `docs(7): informe, diagnostico P3 y verificaciones de Etapa 40`
