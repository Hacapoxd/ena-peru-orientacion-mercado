# INFORME PASO 8 — Explicabilidad TreeSHAP exacto + `shapviz` (Etapa 50–51)

- **Fecha:** 2026-12-07
- **Norma vigente:** `docs/DECISIONES_VARIABLES_ENA.md` **v1.2.6** (commit `8e31dec`, actualizada antes del código)
- **Implementación y tests:** `R/50_shap.R`, `R/51_shap_figuras.R`, `_targets.R`, `tests/testthat/test-50_shap.R` (commit `9095ef9`)
- **Verificación integral:** `diagnosticos/91_verificar_8_shap.R`
- **Modelos explicados (sin reentrenar):**
  - Principal: `models/42_ex_ante_lightgbm_modelo.txt` (`ROC-AUC = 0.8461` en Test 2025)
  - Comparativo: `models/42_completo_lightgbm_modelo.txt` (`ROC-AUC = 0.8997` en Test 2025)

---

## 1. Resumen ejecutivo (HECHO vs INTERPRETACIÓN)

### HECHO (verificado sobre todo Test 2025, `151,783` filas, ponderado con `PESO` oficial INEI)
- **Invariante aditiva TreeSHAP verificada a precisión de máquina:**
  - `LightGBM Ex-Ante`: error máximo `|sum(SHAP) + baseline - raw_margin| = 5.151e-14`.
  - `LightGBM Completo`: error máximo `= 1.137e-13`.
- **Top 6 impulsores predictivos Ex-Ante (`72.5 %` de toda la importancia global SHAP ponderada):**
  1. `P240` **Uso de plaguicidas (cultivo):** `0.4774` (`14.56 %`)
  2. `P204_TIPO` **Tipo de cultivo:** `0.4663` (`14.22 %`)
  3. `REGION` **Región natural:** `0.3934` (`12.00 %`)
  4. `CCDD` **Departamento:** `0.3725` (`11.36 %`)
  5. `P238` **Uso de fertilizantes (cultivo):** `0.3650` (`11.13 %`)
  6. `P208` **Conducción espacial:** `0.3039` (`9.27 %`)
- **Peso por nivel conceptual en Ex-Ante:** las variables a nivel **Cultivo** concentran **59.4 %** de la importancia global, **UA** (geografía + escala + prácticas/servicios) **36.4 %**, y **Titular** (`P1105`, `P1104_A`, `P1106`, `P1103`) solo **4.2 %**. Servicios institucionales aislados (`P704` asistencia técnica `0.11 %`, `P701` capacitación `0.15 %`, `P801` asociatividad `0.20 %`, `P905` seguro `0.11 %`) aportan `< 0.6 %` en conjunto.
- **Heterogeneidad regional (Ex-Ante):**
  - **Costa:** dominada por intensificación tecnológica a nivel cultivo (`P240` `19.93 %`, `P238` `14.29 %`, `P208` `13.62 %`, `P204_TIPO` `9.78 %`, `P214` semilla certificada `6.22 %`).
  - **Sierra:** dominada por tipo de cultivo (`P204_TIPO` `14.64 %`), plaguicidas (`14.25 %`) y fuerte variación interdepartamental (`CCDD` `12.75 %`).
  - **Selva:** dominada por pertenencia regional (`REGION` `20.44 %`), tipo de cultivo (`15.17 %`) y plaguicidas (`12.74 %`).
- **Comparativo Completo (28 variables):** las 4 variables post-cosecha absorben **38.1 %** de toda la importancia del modelo (`P217_SUP_ha` #1 con `19.96 %`, `PRODUCCION_KG` #3 con `9.80 %`, `P707_1` uso de información de precios #7 con `5.81 %`, `P1001A_TOTAL` gasto real #12 con `2.57 %`), explicando directamente el salto de `+0.0536` ROC-AUC (`0.8461 → 0.8997`).
- **Casos locales reales en Test 2025 (`50_fig4_shap_waterfall_casos`):**
  - **Mercado (`GRANADO`, `p = 85.0 %`, `f(x) = +1.63`):** impulsado por plaguicidas (`+0.942`), fertilizantes (`+0.644`), conducción homogénea (`+0.492`) y tipo permanente estacional (`+0.469`).
  - **Autoconsumo (`RYE GRASS`, `p = 15.0 %`, `f(x) = -1.91`):** empujado por tipo permanente continuo/forraje (`-0.747`), Sierra (`-0.429`), no usar plaguicidas (`-0.398`) y conducción no homogénea (`-0.369`).
- **Pipeline, inspección visual y pruebas:** `targets::tar_make()` corrió solo los `2` targets nuevos (`13m 41.2s`, `53 skipped`), pasó regeneración autónoma (`1 completed, 54 skipped`), las 4 figuras PNG fueron inspeccionadas visualmente sin solapamientos ni recortes, `tar_outdated() == character(0)`, `lintr = 0`, `testthat = 49 bloques / 468 aserciones pasadas / 0 fallos`.

### INTERPRETACIÓN Y LÍMITES METODOLÓGICOS (para el paper)
- **Interpretación estrictamente predictiva/asociativa (NO causal):** los valores SHAP cuantifican cuánto contribuye cada predictor a la probabilidad estimada por el modelo, no el efecto causal de una intervención.
- **Colinealidad:** en el modelo Completo, `P217_SUP_ha` y `PRODUCCION_KG` (`ρ = 0.84`) comparten señal de escala del cultivo (sumando `29.8 %` juntas); en Ex-Ante, `P1104_A` y `P101` (`ρ = 0.72`) comparten señal etaria/experiencia (`2.8 %` juntas).
- **Convención de códigos en el beeswarm (Fig. 2):** en las binarias de la ENA (`1 = Sí`, `2 = No`), el color azul (valor numérico bajo `= 1`) corresponde a **"Sí"** y el naranja (`= 2`) a **"No"**; por ello en `P240` y `P238` los puntos azules se ubican en SHAP positivo (hacia mercado).

---

## 2. Tablas SHAP verificadas

### 2.1 Top 10 Ex-Ante vs Top 10 Completo (`Test 2025`, ponderado con `PESO`)

| Rank | Ex-Ante (24 vars) | `|SHAP|` pond | % | Completo (28 vars) | `|SHAP|` pond | % |
|---:|---|---:|---:|---|---:|---:|
| 1 | `P240` Uso de plaguicidas | 0.4774 | 14.56 % | `P217_SUP_ha` Superficie cosechada | 0.8544 | 19.96 % |
| 2 | `P204_TIPO` Tipo de cultivo | 0.4663 | 14.22 % | `P204_TIPO` Tipo de cultivo | 0.4705 | 10.99 % |
| 3 | `REGION` Región natural | 0.3934 | 12.00 % | `PRODUCCION_KG` Producción cosechada | 0.4194 | 9.80 % |
| 4 | `CCDD` Departamento | 0.3725 | 11.36 % | `P240` Uso de plaguicidas | 0.3668 | 8.57 % |
| 5 | `P238` Uso de fertilizantes | 0.3650 | 11.13 % | `CCDD` Departamento | 0.3228 | 7.54 % |
| 6 | `P208` Conducción espacial | 0.3039 | 9.27 % | `P238` Uso de fertilizantes | 0.2721 | 6.36 % |
| 7 | `P104_SUP_ha` Superficie total UA | 0.1820 | 5.55 % | `P707_1` Información de precios | 0.2487 | 5.81 % |
| 8 | `P214` Semilla certificada | 0.1088 | 3.32 % | `REGION` Región natural | 0.2194 | 5.13 % |
| 9 | `NUM_PARCELAS` N.º parcelas | 0.1012 | 3.09 % | `P104_SUP_ha` Superficie total UA | 0.1651 | 3.86 % |
| 10 | `P212` Procedencia del agua | 0.0874 | 2.66 % | `P214` Semilla certificada | 0.1597 | 3.73 % |

---

## 3. Artefactos generados y hashes MD5 (13 archivos)

| Archivo | Tamaño (bytes) | MD5 |
|---|---:|---|
| `results/50_shap/tablas/50_tabla_shap_global_ex_ante.csv` | 3,214 | `ed0ba7cc197e73f33d7b6e77477e59fe` |
| `results/50_shap/tablas/50_tabla_shap_global_completo.csv` | 3,757 | `b54b988b943db910e8cf122692b482e3` |
| `results/50_shap/tablas/50_tabla_shap_por_region_ex_ante.csv` | 6,179 | `b7e998bcc00ea48fb57fcc7eb111f493` |
| `results/50_shap/tablas/50_tabla_shap_casos_locales.csv` | 6,677 | `a5d5b6507b516827972a2f8415b2aab9` |
| `results/50_shap/50_shap_objeto_ex_ante.rds` | 2,207,607 | `26ddbfac4ea711927776ba514e04a9a2` |
| `results/50_shap/figuras/50_fig1_shap_importancia_ex_ante.png` | 162,142 | `204f5f6c7214a267e4f215fb62ac32ed` |
| `results/50_shap/figuras/50_fig1_shap_importancia_ex_ante.pdf` | 46,882 | `9b929031e736f90af73cb162550095c4` |
| `results/50_shap/figuras/50_fig2_shap_beeswarm_ex_ante.png` | 344,864 | `d2172a005f1d7850ca3bc49e7fa3f7e7` |
| `results/50_shap/figuras/50_fig2_shap_beeswarm_ex_ante.pdf` | 5,420,170 | `c340406f508e2b14518198ca2814eac3` |
| `results/50_shap/figuras/50_fig3_shap_dependencia_top4.png` | 687,823 | `adf21ba6dda91c76bc67e651dd33102d` |
| `results/50_shap/figuras/50_fig3_shap_dependencia_top4.pdf` | 1,711,337 | `f63eb99527ae9b73a343f3231d643505` |
| `results/50_shap/figuras/50_fig4_shap_waterfall_casos.png` | 141,484 | `49862989cabf92ec93b1cbde9db7dac7` |
| `results/50_shap/figuras/50_fig4_shap_waterfall_casos.pdf` | 45,073 | `830700bdd3950490cca777b2681d1ad2` |

---

## 4. Salida literal de verificación (`diagnosticos/91_verificar_8_shap.R`)

```text
=== 1. targets::tar_outdated() ===
character(0)
Error aditivo max TreeSHAP: Ex-Ante=5.151e-14 | Completo=1.137e-13
lintr: R=0 | tests=0 | _targets.R=0
RESUMEN TESTTHAT: bloques=49 | passed=468 | failed=0 | error=0 | skipped=0
=== VERIFICACION PASO 8 COMPLETADA OK ===
```

---

## 5. Autochequeo contra las reglas del proyecto y Lo NO verificado

- **Cumple todas las reglas:** 100 % R, norma `v1.2.6` antes del código, `R/50_shap.R` = 234 líneas, `R/51_shap_figuras.R` = 149 líneas, paleta única en `R/utils_viz.R`, cero invalidación de los `53` targets previos, `lintr = 0`, `49` bloques / `468` aserciones `testthat` verdes, 4 PNG inspeccionados visualmente, `docs/CONTEXTO_*` sin tocar.
- **Lo NO verificado:**
  1. Los valores SHAP corresponden al margen crudo (`log-odds`) del booster `LightGBM` antes de la transformación afín monótona de Platt scaling (`Valid 2024`), que preserva exactamente el orden y la proporción relativa de las contribuciones.
  2. No se calcularon valores SHAP para `XGBoost` ni para el submodelo de sensibilidad `2023` (ambos disponibles si se desean como anexo; en Test 2025 `LightGBM` y `XGBoost` empataron estadísticamente).

---

## 6. Trazabilidad de commits (Paso 8)

1. `8e31dec` — `docs: DECISIONES v1.2.6 (Paso 8: protocolo SHAP exacto Etapa 50)`
2. `9095ef9` — `feat(8): explicabilidad TreeSHAP exacto + shapviz (R/50_shap, R/51_shap_figuras y tests)`
3. *(Siguiente commit)* — `docs(8): informe y verificacion integral de SHAP (Etapa 50)`
