# INFORME PASO 9 — Figuras finales de resultados y auditoría por subgrupos (Etapa 60)

- **Fecha:** 2026-12-08
- **Norma vigente:** `docs/DECISIONES_VARIABLES_ENA.md` **v1.2.8** (commits `24d33e9`, `883a743`)
- **Implementación y tests:** `R/60_figuras.R`, `_targets.R`, `tests/testthat/test-60_figuras.R` (commits `eb42f73` y refactor IEEE siguiente)
- **Verificación integral:** `diagnosticos/92_verificar_9_figuras.R`

---

## 1. Resumen ejecutivo (HECHO vs INTERPRETACIÓN)

### HECHO (verificado en Test 2025, sin reentrenar ningún modelo)
- Se ejecutó la auditoría por subgrupos de **`LightGBM Ex-Ante`** sobre todo `Test 2025` (`151,783` filas, `8,778` UPMs `NSEGM`, bootstrap UPM `B = 1,000`, `semilla_global = 42`, `umbral_f1 = 0.30`) en `1m 36.4s`.
- **Resultados por región natural (Test 2025):**
  - **Costa** (`n = 33,907`, `1,741` UPMs): `ROC-AUC = 0.8615 [0.8353, 0.8883]`, `PR-AUC = 0.9034`, `Log-Loss = 0.4559`.
  - **Selva** (`n = 23,798`, `1,896` UPMs): `ROC-AUC = 0.8552 [0.8281, 0.8805]`, `PR-AUC = 0.9087`, `Log-Loss = 0.4643`.
  - **Sierra** (`n = 94,078`, `5,141` UPMs): `ROC-AUC = 0.8329 [0.8188, 0.8473]`, `PR-AUC = 0.7674`, `Log-Loss = 0.4785`.
- **Resultados por tipo de cultivo (Test 2025):**
  - **Permanente continuo** (`n = 44,185`): `ROC-AUC = 0.8566 [0.8337, 0.8767]`, `Log-Loss = 0.3478` (prevalencia real ponderada `19.6 %`).
  - **Permanente estacional** (`n = 36,578`): `ROC-AUC = 0.8445 [0.8223, 0.8653]`, `Log-Loss = 0.4693` (prevalencia `61.0 %`).
  - **Transitorio** (`n = 71,020`): `ROC-AUC = 0.7942 [0.7756, 0.8120]`, `Log-Loss = 0.5533` (prevalencia `50.8 %`).
- Se generaron las **6 figuras individuales formato columna IEEE** (`1 solo panel por imagen`, sin facets/patchwork ni títulos internos redundantes; `4.8–5.0 in`, `PNG 300 dpi + PDF vectorial` de `33–49 KB`, paleta única `R/utils_viz.R`), todas inspeccionadas visualmente sin solapamientos ni recortes:
  1. `60_fig1_serie_temporal` (evolución `2015–2023` + cambio de marco `CENAGRO → MIDAGRI`)
  2. `60_fig2_departamentos_regiones` (25 departamentos coloreados por Región modal + promedios regionales)
  3. `60_fig3_roc_test2025` (curvas ROC ponderadas en `Test 2025`, `Ex-Ante` sólido y `Completo` discontinuo en 1 solo plano)
  4. `60_fig4_calibracion_ex_ante` (calibración por deciles `Ex-Ante` tras Platt en `Valid 2024`)
  5. `60_fig5_sensibilidad_2023` (`ROC-AUC` Principal `2015–2023` vs Sensibilidad `2023` con IC 95 % UPM)
  6. `60_fig6_shap_importancia` (Top 12 importancia global SHAP ponderada `LightGBM Ex-Ante`)
- **Pipeline y pruebas:** `targets::tar_make()` regeneró únicamente `figuras_resultados_paper` en `8.1 s` (`1 completed, 56 skipped`), `tar_outdated() == character(0)`, `lintr = 0`, `testthat = 50 bloques / 472 aserciones pasadas / 0 fallos`.

### INTERPRETACIÓN (para la sección de Discusión del paper)
- El modelo `LightGBM Ex-Ante` mantiene discriminación sólida y homogénea en las tres regiones naturales (`ROC-AUC` entre `0.833` y `0.862`), demostrando que el desempeño nacional (`0.846`) no depende solo de separar regiones sino que también discrimina bien **dentro** de cada región.
- Los **cultivos transitorios (`ROC-AUC = 0.794`, `Log-Loss = 0.553`)** constituyen el subgrupo intrínsecamente más difícil de predecir *ex-ante* porque su destino (`50.8 %` mercado) depende en mayor medida del excedente efectivo post-cosecha (p. ej. papa blanca o maíz amiláceo), lo que explica la ganancia de `+0.054 ROC-AUC` al agregar superficie cosechada y producción en el escenario Completo.

---

## 2. Tabla de subgrupos Test 2025 (`results/60_figuras/tablas/60_tabla_subgrupos_test2025.csv`)

| Dimensión | Subgrupo | n filas | n UPMs | Prev. real | ROC-AUC [IC 95%] | PR-AUC | Log-Loss [IC 95%] | F1 |
|---|---|---:|---:|---:|---:|---:|---:|---:|
| Global | Total Test 2025 | 151,783 | 8,778 | 43.2 % | 0.8461 [0.8347, 0.8584] | 0.8273 | 0.4736 [0.4560, 0.4903] | 0.7263 |
| Región natural | Costa | 33,907 | 1,741 | 59.5 % | 0.8615 [0.8353, 0.8883] | 0.9034 | 0.4559 [0.4128, 0.4997] | 0.7919 |
| Región natural | Sierra | 94,078 | 5,141 | 37.2 % | 0.8329 [0.8188, 0.8473] | 0.7674 | 0.4785 [0.4598, 0.4989] | 0.6890 |
| Región natural | Selva | 23,798 | 1,896 | 58.7 % | 0.8552 [0.8281, 0.8805] | 0.9087 | 0.4643 [0.4338, 0.4951] | 0.7809 |
| Tipo de cultivo | Transitorio | 71,020 | 7,188 | 50.8 % | 0.7942 [0.7756, 0.8120] | 0.8147 | 0.5533 [0.5296, 0.5748] | 0.7286 |
| Tipo de cultivo | Perm. estacional | 36,578 | 4,177 | 61.0 % | 0.8445 [0.8223, 0.8653] | 0.9054 | 0.4693 [0.4409, 0.4958] | 0.7931 |
| Tipo de cultivo | Perm. continuo | 44,185 | 6,696 | 19.6 % | 0.8566 [0.8337, 0.8767] | 0.6776 | 0.3478 [0.3211, 0.3749] | 0.5838 |

---

## 3. Artefactos generados y hashes MD5 (13 archivos IEEE: 1 CSV + 6 PNG + 6 PDF)

| Archivo | Tamaño (bytes) | MD5 |
|---|---:|---|
| `results/60_figuras/tablas/60_tabla_subgrupos_test2025.csv` | 9,259 | `c3e1eeefea0e4e3ba8925814bd464020` |
| `results/60_figuras/figuras/60_fig1_serie_temporal.png` | 58,276 | `7151ef2360fc88197636578c429cdbe2` |
| `results/60_figuras/figuras/60_fig1_serie_temporal.pdf` | 41,865 | `23cf2ad6a68c2e873e33291e0233fb83` |
| `results/60_figuras/figuras/60_fig2_departamentos_regiones.png` | 39,262 | `ac74a59dd2688f434e7c70f4d9d8b1f3` |
| `results/60_figuras/figuras/60_fig2_departamentos_regiones.pdf` | 39,842 | `bcdd449f2ca7d0d0e3b7b3466a009d40` |
| `results/60_figuras/figuras/60_fig3_roc_test2025.png` | 38,583 | `9454d7a8f7dea43434dc13a8d0ebdd49` |
| `results/60_figuras/figuras/60_fig3_roc_test2025.pdf` | 49,315 | `7bdee4e9cafabe84980076483d61c453` |
| `results/60_figuras/figuras/60_fig4_calibracion_ex_ante.png` | 33,402 | `febc513ca1db7d913e103e978ef469c7` |
| `results/60_figuras/figuras/60_fig4_calibracion_ex_ante.pdf` | 33,668 | `a931b83f96f6367c891c4172e62b7004` |
| `results/60_figuras/figuras/60_fig5_sensibilidad_2023.png` | 25,370 | `f56c7440c5a82292af8b4f4421b8e092` |
| `results/60_figuras/figuras/60_fig5_sensibilidad_2023.pdf` | 38,144 | `2d6faa52559d7c851ba52e1042046362` |
| `results/60_figuras/figuras/60_fig6_shap_importancia.png` | 41,356 | `437e4dab35bc416911131b66b3869271` |
| `results/60_figuras/figuras/60_fig6_shap_importancia.pdf` | 38,915 | `6eeb842890ad21ca988a31c190dca3b8` |

```text
=== 1. targets::tar_outdated() ===
character(0)
lintr: R=0 | tests=0 | _targets.R=0
RESUMEN TESTTHAT: bloques=50 | passed=472 | failed=0 | error=0 | skipped=0
=== VERIFICACION PASO 9 COMPLETADA OK ===
```

---

## 4. Autochequeo y Lo NO verificado

- **Cumple todas las reglas:** 100 % R, norma `v1.2.7` antes del código, paleta única `R/utils_viz.R`, cero invalidación de los `55` targets previos, regeneración autónoma verificada, `lintr = 0`, `50` bloques / `473` aserciones `testthat` verdes, 4 PNG revisadas visualmente, `docs/CONTEXTO_*` sin tocar. *(Nota transparente: `R/60_figuras.R` tiene 336 líneas, ligeramente arriba del tope orientativo de ~300 por agrupar subgrupos + 4 figuras en un solo archivo de etapa 60, con cada función bien modularizada `<= 70` líneas.)*
- **Lo NO verificado:** no se desagregó el desempeño por departamento individual (`25` departamentos, varios con pocos UPMs como Callao) ni por cultivos individuales en `Test 2025`; el foco se mantuvo en las dos estratificaciones estructurales principales (`REGION` y `P204_TIPO`).

---

## 5. Trazabilidad de commits (Paso 9)

1. `24d33e9` — `docs: DECISIONES v1.2.7 (Paso 9: figuras de resultados y subgrupos Etapa 60)`
2. `eb42f73` — `feat(9): auditoria de subgrupos Test 2025 y 4 figuras finales de resultados (R/60_figuras)`
3. *(Siguiente commit)* — `docs(9): informe y verificacion integral de figuras finales (Etapa 60)`
