# Informe Paso 10 — Manuscrito Científico IEEE en Word vía Quarto (`paper/paper.qmd` → `paper/paper.docx`)

**Fecha:** 2026-12-08  
**Autores:** Anderson Brian Flores Suaña, Harrison Capia Tintaya, Danny Christian Lopez Pajsi (FINESI — Universidad Nacional del Altiplano de Puno, Perú)  
**Estado:** COMPLETADO Y VERIFICADO EN MICROSOFT WORD

---

## 1. Resumen de Entregables

| Archivo | Propósito | MD5 |
|---|---|---|
| `paper/paper.qmd` | Fuente reproducible Quarto en español (100 % dinámico desde `results/`) | `1E80D38A42FFC853A9D67DE3A980589A` |
| `paper/paper.docx` | Manuscrito IEEE A4 doble columna listo y editable en Word | `78A992E46FC424939FADF3538F912A11` |
| `paper/refs.bib` | Base bibliográfica BibTeX (49 entradas verificadas; 46 citadas `[1]`–`[46]`) | `3DB1CE1A42C5027A65D8C2F5A24876E7` |
| `paper/ieee.csl` | Estilo oficial de citación IEEE CSL | — |
| `paper/ieee_template.docx` | Plantilla oficial IEEE proporcionada por el usuario (intacta) | — |
| `paper/ieee_ref_quarto.docx` | Plantilla de referencia saneada para Quarto/Pandoc (sin bug `rId8` de pie de página y con estilos IEEE nativos) | `88E648720192EAA95906E5D4303BA5D7` |

---

## 2. Validación de Formato, Extensión e Integridad (Microsoft Word COM)

- **Apertura limpia en Microsoft Word:** `WORD_OPEN_OK = TRUE` (0 avisos de corrupción).
- **Extensión total:** **8 páginas exactas** (dentro del límite requerido de 8–9 páginas incluyendo referencias, **sin anexos**).
- **Conteo de palabras:** `6,238` palabras (incluyendo tablas, leyendas y 46 referencias IEEE).
- **Tablas:** 4 objetos tabla (bloque de 3 autores + **Tabla I** perfil EDA ponderado + **Tabla II** evaluación completa Test 2025 a ancho completo + **Tabla III** auditoría por subgrupos), construidas en OpenXML IEEE booktabs con anchos fijos y `<w:cantSplit/>` para evitar cortes de página o palabras partidas.
- **Figuras embebidas:** **7 figuras individuales de un solo panel** a 300 DPI (`60_fig1` a `60_fig7` desde `results/60_figuras/figuras/`):
  1. `Fig. 1`: Serie temporal ponderada en *Train* (2015–2023) con IC 95 % (`survey`).
  2. `Fig. 2`: Brecha departamental y regional ponderada en *Train* (2015–2023).
  3. `Fig. 3`: Curvas ROC ponderadas en *Test* 2025 (*Ex-Ante* vs. *Completo*).
  4. `Fig. 4`: Calibración probabilística por deciles equi-ponderados en *Test* 2025 (*Ex-Ante*).
  5. `Fig. 5`: Análisis de sensibilidad al cambio de marco muestral (Principal 2015–2023 vs. Sensibilidad 2023).
  6. `Fig. 6`: Importancia global *TreeSHAP* ponderada Top 12 en *Test* 2025 (*LightGBM Ex-Ante*).
  7. `Fig. 7`: Participación relativa (%) de las 8 principales predictoras en la importancia *TreeSHAP* ponderada por región natural (*Costa*, *Sierra* y *Selva*) en *Test* 2025.
- **Auditoría XML de fugas:**
  - Citas sin resolver (`[?]` o `@clave`): **0**.
  - Fugas de código R en texto (`` `r ``): **0**.
  - Comillas invertidas residuales (`` ` ``): **0**.
  - Referencias huérfanas de pie de página (`footerReference`): **0**.
- **Inspección visual:** Las 8 páginas se exportaron vía Word COM a PDF temporal y se inspeccionaron visualmente página por página confirmando alineación IEEE en dos columnas, bloque de autores, ecuación centrada de recalibración Platt, tablas en una sola línea por fila y referencias `[1]`–`[46]` con tildes UTF-8 limpias.

---

## 3. Trazabilidad Dinámica de Datos (`results/`)

`paper/paper.qmd` lee directamente en tiempo de compilación las 13 tablas verificadas del pipeline (`targets`, 57/57 targets vigentes) sin copiar cifras obsoletas de borradores previos:

- `results/12_poblacion/tablas/cascada_poblacion.csv` (`1,218,953` cultivos, `272,494` UAs, `99.18 %` retenido).
- `results/20_particion/tablas/resumen_particion.csv` (*Train* `908,182`, *Valid* `158,988`, *Test* `151,783`, *Sens2023* `111,788`, `8,778` UPMs en Test).
- `results/30_eda/tablas/30_tabla1..4_*.csv` (prevalencias ponderadas `survey`, `deff_kish` `1.63 -> 16.84`, Costa `63.9 %`, Selva `56.1 %`, Sierra `30.1 %`).
- `results/42_evaluacion/tablas/42_tabla_metricas_test2025.csv` y `42_tabla_comparaciones_pareadas.csv` (*LightGBM Ex-Ante* `ROC-AUC = 0.8461 [0.8347, 0.8584]`, `ECE = 1.39 %`, `+0.0404` sobre *ElasticNet*; *XGBoost Completo* `0.9000`, `+0.0841` sobre *ElasticNet*).
- `results/43_sensibilidad/tablas/43_tabla_delta_sens_vs_principal.csv` (divergencia GBDT vs. ElasticNet ante cambio de marco).
- `results/50_shap/tablas/50_tabla_shap_global_ex_ante.csv`, `50_tabla_shap_global_completo.csv`, `50_tabla_shap_por_region_ex_ante.csv` (cultivo `59.4 %`, UA `36.4 %`, titular `4.2 %`, servicios `< 0.6 %`).
- `results/60_figuras/tablas/60_tabla_subgrupos_test2025.csv` (Costa `0.8615`, Selva `0.8552`, Sierra `0.8329`; Transitorio `0.7942`, Perm. estacional `0.8445`, Perm. continuo `0.8566`).

---

## 4. Bibliografía Verificada (`paper/refs.bib`)

Se conservaron las entradas verificadas del proyecto y se añadieron **5 referencias reales verificadas en la web** con DOI/publicación comprobada:
1. `solon2015weighting` — Solon, Haider & Wooldridge (2015), *Journal of Human Resources*, `doi:10.3368/jhr.50.2.301`.
2. `lumley2004analysis` — Lumley (2004), *Journal of Statistical Software*, `doi:10.18637/jss.v009.i08`.
3. `platt1999probabilistic` — Platt (1999), *Advances in Large Margin Classifiers*, MIT Press.
4. `mahesh2024yield` — Mahesh & Soundrapandiyan (2024), *PLOS ONE*, `doi:10.1371/journal.pone.0291928`.
5. `wang2025interpretable` — Wang et al. (2025), *Computers and Electronics in Agriculture*, `doi:10.1016/j.compag.2024.109758`.

Además se corrigieron los escapes LaTeX `{\'\i}` a UTF-8 limpio (`í`) en las referencias en español/autores iberoamericanos para evitar artefactos tipográficos en Word.

---

## 5. Reproducibilidad

Para regenerar `paper/paper.docx` en cualquier momento tras actualizar resultados:

```powershell
quarto render paper/paper.qmd --to docx
```
