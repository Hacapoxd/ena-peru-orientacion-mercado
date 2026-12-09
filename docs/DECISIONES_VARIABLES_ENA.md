# DECISIONES DE VARIABLES Y POBLACIÓN — ENA PERÚ 2015–2025

| Campo | Detalle |
|---|---|
| **Documento** | `docs/DECISIONES_VARIABLES_ENA.md` (especificación oficial del Paso 1) |
| **Versión** | 1.2.8 — 2026-12-08 |
| **Estado** | APROBADO (salvo los puntos marcados como **PENDIENTE** en la Sección 10) |
| **Rol** | Fuente única de verdad para: (1) reconstruir `R/01`–`R/02`, (2) la nueva arquitectura, (3) el anexo de trazabilidad del artículo |
| **Evidencia de respaldo** | Todos en `diagnosticos/`: `INFORME_REVISION_VARIABLES.md`, `INFORME_VERIFICACION_PIPELINE.md`, `INFORME_CUESTIONARIOS_FICHAS.md`, `INFORME_FILTRO_50HA_Y_P146.md`, `INFORME_DIAGNOSTICO_INGESTA.md`, `INFORME_DIAGNOSTICO_C09.md`, `INFORME_4_3A_PREARMONIZACION.md`, `INFORME_4_5_DIAG.md` y sus salidas en `diagnosticos/salidas/` |

> **Regla de uso:** Ningún script del pipeline puede construir, filtrar o excluir una variable de forma distinta a lo escrito aquí. Si algo debe cambiar, primero se actualiza este documento (nueva versión) y luego el código.

---

## 1. Pregunta de investigación y alcance

- **Tipo de estudio:** **predictivo**, no causal. Ningún resultado se interpretará como efecto causal de una variable.
- **Objetivo:** predecir si un cultivo cosechado se destina (total o parcialmente) a la **venta** (`ORIENTACION_MERCADO`).
- **Modelo principal:** **Ex-Ante** (24 predictoras disponibles antes o durante el ciclo, sin información de cosecha ni de venta).
- **Modelo comparativo:** **Completo** (Ex-Ante + 4 variables post-cosecha o simultáneas a la venta). Solo sirve como referencia de techo predictivo.
- **Unidad de análisis:** el **cultivo cosechado** (una fila del módulo `CAP200AB`) dentro de una Unidad Agropecuaria (UA) en un año. Cada UA aporta en promedio 3.9–4.8 cultivos: la inferencia y la validación deben agrupar por UA/UPM.
- **Fuente:** ENA (INEI), microdatos `ENA_2014_2024.csv` y `ENA_2025_consolidado.csv` (este último está comprimido en GZIP aunque tenga extensión `.csv`).

---

## 2. Población de estudio

**Definición para el artículo:**
> Productores agropecuarios **persona natural** con **hasta 50 ha de superficie agrícola cultivada** ("pequeños y medianos productores"), con entrevista completa, en las campañas 2015–2019 y 2021–2025. Se excluyen empresas agropecuarias y comunidades campesinas y nativas (estas últimas excluidas por diseño INEI).

**Justificación oficial:** hasta 2022 el cuestionario `DOC.01.03` abarcaba solo a personas naturales con ≤ 50 ha (fichas técnicas 2015 p. 8 y 2022 p. 7). Desde 2023 el INEI eliminó ese tope (ficha técnica 2023 pp. 7–8). Aplicar el corte a toda la serie mantiene **la misma población en los 10 años**.

### 2.1 Filtros, en este orden exacto

| # | Filtro | Regla | Motivo |
|---|---|---|---|
| F1 | Años | `ANIO ∈ {2015…2019, 2021…2025}` | 2014 no tiene variables monetarias/físicas compatibles; **2020 no existe** en la fuente. |
| F2 | Entrevista completa | `RESFIN = 1` | Elimina entrevistas incompletas o rechazos. |
| F3 | Persona natural | `CODIGO = 1` | Decisión aprobada. Las empresas no existen en 2021–2023 y no tienen variables sociodemográficas. |
| F4 | Módulo de cultivos | Filas de `CAP200AB` con `P204_TIPO ∈ {1,2,3}`. Exclusión **explícita** de `CAP200A` (subtabla de pastos por corte): en 2025 vía `MODULO_ORIGEN`; en 2015–2024, exigir `P208` y `P212` no nulos. | Hoy la exclusión ocurre "por accidente" mediante `P219_EQUIV_KG`. Debe ser explícita y verificable. |
| F5 | Objetivo definible | `P220_1_CANT_1`, `P220_1_CANT_2` o `P220_1_VAL` no nulo | Sin destino de la producción no hay variable objetivo. |
| F6 | Tamaño | `SUP_AGRICOLA_CULTIVADA ≤ 50 ha` (ver 2.2) en **todos** los años | Homogeneiza la población (Sección 2). |

**Ya no se filtra por `P219_EQUIV_KG`.** Un cultivo con `PRODUCCION_KG` nulo sigue siendo válido para el modelo Ex-Ante.

- **Momento de F2 y F3 (v1.1.2):** `RESFIN = 1` y `CODIGO = 1` se aplican en **todos los módulos antes de agregar** por UA.
- **Filas de cultivo idénticas (v1.1.2; confirmado en 4.3-B):** se conservan.

### 2.2 Variable de corte: superficie agrícola cultivada (`C09`)

| Años | Construcción |
|---|---|
| 2015–2022 | `SUM(P1206_SUP_1 + COALESCE(P1206_SUP_2, 0)/1000) × (P1202_EQUIV_1 + COALESCE(P1202_EQUIV_2, 0)/10000)` por UA (superficie con cultivos, Cap. 1200A). `P1202_UM` solo se ingesta para auditoría. |
| 2023–2025 | `SUM(P117_SUP_ha)` por UA con `P115_COD < 9000` (solo cultivos instalados). En 2025 excluir `MODULO_ORIGEN = 'USOSTIERRA'` para no duplicar. |

- **Aclaración (v1.1.1, verificada en `INFORME_DIAGNOSTICO_C09.md`):** en 2015–2022 la superficie está en `P1206_SUP_1` y `P1206_SUP_2`, **no** en `P1206`. Desde 2023 `P1206` es otra pregunta (maquinaria, valores 1/2) y las columnas `P1202_*` pertenecen a otro bloque (`CAP1200A_IS`): **no usar `P1206` ni `P1202_*` para `C09` en 2023–2025.**
- **Cálculo en 2015–2022 (v1.1.2):** la superficie y la equivalencia suelen estar en filas distintas: primero se suma la superficie por UA y luego se multiplica por la equivalencia de la UA.
- **`C09` nulo (v1.1.2; confirmado en 4.3-B):** la UA se **conserva**; para F6 se trata como 0 ha instaladas. En 4.3-A: 30,286 UA y 90,578 filas-cultivo; universo tras F6: 1,218,953 filas (272,494 UA).
- **No usar `P104_SUP_ha` para el corte:** incluye bosques y pastos naturales y eliminaría ~4,400 UA de pequeños agricultores en 2015–2022.
- Validación: con `C09`, solo el 0.31% de las UA de 2015–2022 superan 50 ha (frente al 2.46% con `P104`). Conteos de referencia de UA > 50 ha: 58, 72, 66, 90, 71, 91 y 102 (2015–2019, 2021, 2022) y 336, 462 y 462 (2023–2025).
- Impacto esperado: se pierde ~0.3–0.5% de filas por año en 2015–2022 y ~1.3–1.7% en 2023–2025. El % que vende cambia menos de 0.3 pp.
- `C09` se usa **solo para filtrar**. No es predictora.

---

## 3. Variable objetivo

| Variable | Regla | Años |
|---|---|---|
| `ORIENTACION_MERCADO` | `1` si `P220_1_CANT_1 > 0` **o** `P220_1_CANT_2 > 0` **o** `P220_1_VAL > 0`; `0` en otro caso | 2015–2025 |

- La definición es consistente en toda la serie: los 7 destinos de `P220` no cambian. En 2024–2025 solo se añadieron 2 subcategorías de pérdida dentro de "Otros", que no afectan a "Venta".
- Se incluye `P220_1_CANT_2 > 0` (cubre 2 filas de 2016 que antes quedaban como 0).
- `P220_3B` (venta de semilla) solo existe en empresas, así que no aplica con `CODIGO = 1`.
- Ninguna variable `P220_*` puede usarse como predictora.

---

## 4. Variables predictoras

**Convenciones:**
- Llave UA: `(ANIO, CCDD, CCPP, CCDI, UPM, ID_UA, UA)`, donde `UPM = CONGLOMERADO` (2015–2022) o `NSEGM` (2023–2025), `ID_UA = NSELUA` (2015–2022) o `ID_PROD` (2023–2025), y **`UA` normalizada sin ceros a la izquierda**.
- Fórmula de superficie: `ha = (ENT + DEC/1000) × (EQUIV_1 + EQUIV_2/10000)`.
- Categorías `1 = Sí, 2 = No` se mantienen así salvo indicación.
- **NA estructural:** cuando el INEI no hizo la pregunta ese año, el valor es `NA` y **nunca se imputa** en `R/02`.

### 4.1 Modelo Ex-Ante (24 variables)

| # | Variable | Nivel | Construcción exacta | Valores / tratamiento | Notas |
|---|---|---|---|---|---|
| 1 | `P104_SUP_ha` | UA | **2015:** fórmula con `P104_SUP_1/2` y `P104_EQUIV_1/2` (**sin mezclar `P1202`**). **2016–2017, 2019, 2021–2022:** `P104_SUP_ha` oficial. **2018:** fórmula con `P1202_ENT/DEC/EQUIV`. **2023–2025:** `P104_SUP_ha + COALESCE(P146_SUP_ha, 0)`. | ha ≥ 0 | Superficie total de la UA en los últimos 12 meses. En 2023+ `P104` es "actualmente" y `P146` suma las parcelas adicionales de 12 meses (verificado: igual a `SUM(P147)` en 98–99.7% de UA). Corrige el bug de 2015 (4,634 filas infladas). Valores extremos (máx. 14,004 ha): no se corrigen (ver §9). |
| 2 | `NUM_PARCELAS` | UA | `P103` (2015–2017, 2019, 2021–2022); `P1201` (2018); `P102 + COALESCE(P145, 0)` (2023–2025) | 1–500 | Desde 2023 `P103` significa "parcelas en el segmento": **nunca usar `P103` en 2023–2025**. |
| 3 | `P111_1` | UA | `MAX` por UA de tenencia = propietario: `P110_1` (2015–2022), `P111_1` (2023–2025). **Sin `P1215A_1`.** | 1 = tiene ≥ 1 parcela propia; 0 = no | Se define a nivel UA en todos los años porque en 2023 falta la llave de parcela en el 85% de los cultivos. Nombre en el paper: "Tiene al menos una parcela propia". |
| 4 | `P204_TIPO` | Cultivo | Directo de `CAP200AB` | 1 Transitorio, 2 Permanente estacional, 3 Permanente continuo | Estable 2015–2025. |
| 5 | `P208` | Cultivo | Directo | 1 Homogéneo, 2 Asociado, 3 Disperso, 4 Vergel | **Es la conducción espacial del cultivo, NO el riego.** Corregir el diccionario anterior. |
| 6 | `P212` | Cultivo | Directo | 1 Lluvia (secano), 2–7 fuente de agua de riego | 0% NA. Es la variable real de riego vs. secano. **Se reincorpora.** |
| 7 | `P213` | Cultivo | Si `P212 = 1` → `0`; si `P212 ∈ 2..7` → valor original | 0 Secano/no aplica; 1–8 sistema de riego | El NA coincide 100% con secano por el salto oficial "Pase a 214". **Se reincorpora.** |
| 8 | `P214` | Cultivo | Si `P204_TIPO ∈ {2,3}` → `0`; si `= 1` → valor original | 0 No aplica (permanente); 1 Certificada; 2 No certificada | Solo se pregunta a transitorios. La regla incluye los 8 permanentes con `P214 = 2` (quedan en `0`). |
| 9 | `P236` | Cultivo | Unión con `CAP200E` (módulo aparte) por llave UA + `P204_COD = P234_COD`. Llaves duplicadas: prevalece "Sí" (`MIN`). Cultivo sin pareja: `NA` | 1/2 | Abono, últimos 12 meses. **Nunca agregar por UA** (varía en ~48% de UA multicultivo). No usar las columnas de la fila `CAP200AB` (no corresponden al cultivo en 71.1% de los casos, 2015–2024). |
| 10 | `P238` | Cultivo | Igual que `P236` | 1/2 | Fertilizantes. |
| 11 | `P240` | Cultivo | Igual que `P236` | 1/2 | Plaguicidas. |
| 12 | `P301A_3` | UA | Directo | 1/2 | Rotación de cultivos. Cambio menor de redacción en 2021. |
| 13 | `P701` | UA | Directo | 1/2 | Capacitación, últimos 3 años ("mínimo 4 horas" en todos los años). |
| 14 | `P704` | UA | Directo | 1/2 | Asistencia técnica, últimos 3 años. |
| 15 | `P801` | UA | Directo | 1/2 | Pertenece a una asociación. |
| 16 | `P901` | UA | Directo | 1/2; **NA en 2021** | Crédito, últimos 12 meses. Cap. 900 suprimido en 2021. |
| 17 | `P905` | UA | Directo | 1/2; **NA en 2021** | Seguro agropecuario. |
| 18 | `P1103` | Titular | Cap. 1100 con `P1102 = 1` | 1 Hombre, 2 Mujer | Siempre filtrar el titular. |
| 19 | `P1104_A` | Titular | Cap. 1100 con `P1102 = 1` | Edad **15–100** (antes 15–97) | Recupera 334 filas de titulares de 98–100 años. |
| 20 | `P1105` | Titular | Cap. 1100 con `P1102 = 1` | 1–10; código 99 → NA | Categorías idénticas en todos los años. |
| 21 | `P1106` | Titular | Cap. 1100 con `P1102 = 1` | 1–7; código 9 → NA; **NA en 2021** | Suprimida en 2021. |
| 22 | `P101` | UA | Directo | 0–89; `> 89` → NA; **NA en 2018 y 2021**; NA si `P101 > P1104_A` | Años de experiencia independiente. |
| 23 | `REGION` | UA | Directo (la deriva el INEI por ubigeo) | 1 Costa, 2 Sierra, 3 Selva | No es pregunta del cuestionario. |
| 24 | `CCDD` | UA | Directo | 01–25 | Sin NA en `CODIGO = 1`. |

### 4.2 Modelo Completo (+4 variables post-cosecha o simultáneas)

| # | Variable | Nivel | Construcción exacta | Valores / tratamiento | Notas |
|---|---|---|---|---|---|
| 25 | `P217_SUP_ha` | Cultivo | Oficial cuando existe (2016–2017, 2019, 2021–2025). **2015:** `(P217_SUP_1 + P217_SUP_2/1000) × EQUIV de P104` (**sin `P1202`**). **2018:** igual, pero con `EQUIV de P1202`. | ha; `< 0.0001` → NA. **Regla de coherencia (v1.2, todos los años):** NA si `P217_SUP_ha > 10 × P104_SUP_ha`. | Corrige el bug de 2015 (113 filas infladas hasta 10,000×). La regla `10 × P104` (antes solo 2018) se aplica ahora a **todos los años**; en la serie 2015–2023 afecta 8 filas de 2018 (ya anuladas en armonización) y 3 de 2022. Se aplica en `R/13_calidad_produccion.R`, antes de la validación de `PRODUCCION_KG`. v1.2.1: la regla vive solo en R/13 (R-A); se eliminó la copia de sql/04 (solo 2018). Afecta 8 filas de 2018 y 3 de 2022 en 2015–2023; los datasets finales no cambian. |
| 26 | `PRODUCCION_KG` | Cultivo | `(P219_CANT_1 + P219_CANT_2/1000) × P219_EQUIV_KG` | kg ≥ 0. **Se eliminan** los topes `EQUIV > 1000`, `CANT_1 ≥ 9,999,999` y `CANT_2 ≥ 999` (no son centinelas). **Validación (v1.2):** ver regla abajo. | `P219_EQUIV_KG` es el peso de **una unidad** de medida, no la producción. Recupera 8,151 cosechas válidas (alfalfa por cortes, forrajes). Incluye producción "cosechó/cosechará" (limitación). |
| 27 | `P1001A_TOTAL` | UA | Gasto agrícola total deflactado a soles constantes de **diciembre 2021 = 100**: `P1001A_TOTAL / (IPC_prom_anual(ANIO) / 100)` usando el **promedio anual de 12 meses** del IPC a Nivel Nacional del INEI (`config/ipc_peru_2015_2025.csv`). | S/ constantes dic. 2021 ≥ 0 | Excluye insumos de Cap. 200E. **Cierre P1 (v1.2.2):** aplicado en `R/14_deflactar_ipc.R` sobre `dataset_modelo_final`, sobrescribiendo `P1001A_TOTAL` sin alterar las demás 38 columnas. Fuente oficial: INEI cuadro `n02` (Base Dic. 2021 = 100, corte 2026-11). Base 2021 evita cualquier uso de 2024–2025 en el escalado. |
| 28 | `P707_1` | UA | Directo | 1/2 | Uso de información de precios. Simultánea a la venta (riesgo de causalidad inversa). **Nunca en Ex-Ante.** |

**Regla de validación de `PRODUCCION_KG` (v1.2, cierra P2):** se aplica después de la regla de coherencia de `P217_SUP_ha`.
- Rendimiento = `PRODUCCION_KG / P217_SUP_ha` (solo si `P217_SUP_ha` no es nulo y es > 0).
- `PRODUCCION_KG` = NA si el rendimiento es > 1,000,000 kg/ha (cualquier cultivo) **o** si el rendimiento es ≥ 20 × mediana de su cultivo (`P204_COD`).
- Mediana **sin ponderar**, calculada **solo con 2015–2023** (después de la regla de `P217`), solo para cultivos con ≥ 50 filas con rendimiento definido. Las mismas medianas se aplican a todos los años (2024–2025 nunca participan en el cálculo).
- Cultivos sin mediana (menos de 50 filas): solo el tope absoluto de 1,000,000 kg/ha.
- El umbral de 20× es **criterio del equipo**: los datos no marcan un corte natural (en 2015–2023 solo cambian 4–6 filas de 908,124). Evidencia: `INFORME_4_5_DIAG.md`.

---

## 5. Variables excluidas como predictoras

| Variable | Motivo | Uso permitido |
|---|---|---|
| `ESTRATO` | Diseño muestral; 4 codificaciones incompatibles entre años | Ninguno en el modelo |
| `ANIO` | El año de test (2025) nunca se ve en entrenamiento | Partición temporal y estabilidad |
| `CODIGO` | Constante (`= 1`) tras el filtro F3 | Ninguno |
| `P1206` (maquinaria) | Solo tiene datos en 2023–2025 (valores 1/2; en 2022 la misma pregunta es `P1227`). No confundir con `P1206_SUP_1/2` de 2015–2022, que es superficie (`C09`) | Posible subanálisis 2022–2025 |
| `P219_EQUIV_KG` | No es producción (factor de conversión) | Solo para calcular `PRODUCCION_KG` |
| `P220_*` | Definen la variable objetivo (fuga directa) | Solo para construir `ORIENTACION_MERCADO` |
| `C09` (superficie cultivada) | Se usa como filtro de población | Solo filtro F6 |
| `FACTOR`, `FACTOR_PRODUCTOR`, `CONGLOMERADO`, `NSEGM` | Diseño muestral | Pesos e inferencia (Sección 6) |

---

## 6. Diseño muestral (metadatos, no predictoras)

| Elemento | 2015–2022 | 2023–2025 | Regla |
|---|---|---|---|
| Marco | IV CENAGRO 2012 (lista) | Marco de áreas MIDAGRI (segmentos) | Cambio oficial documentado en fichas técnicas 2022 y 2023. |
| UPM | `CONGLOMERADO` | `NSEGM` | Variable única `UPM`. Bootstrap e intervalos de confianza se remuestrean por UPM. |
| Peso | `FACTOR` | `FACTOR_PRODUCTOR` | Variable única `PESO`, **tomada de la fila del cultivo (`CAP200AB`)**, nunca `MIN()` sobre todos los módulos (corrige 2021: 15,247 filas, 2,932 UA). Validar `PESO > 0`; los extremos se tratan en el modelado. |
| Estrato | No armonizable | No armonizable | No se usa. Limitación documentada. |

- **Hallazgo clave:** al ponderar, el salto 2022→2023 en superficie cosechada desaparece (mediana 0.100 → 0.100 ha). El salto no ponderado es efecto del nuevo muestreo por áreas, y los pesos INEI lo corrigen. **Todas las métricas descriptivas y de evaluación se reportan ponderadas.**
- Desde 2023 los pesos tienen otra escala (mediana 63 → 14.5, con valores cercanos a 0). La normalización de pesos para entrenar queda **PENDIENTE** (Sección 10).
- **`UPM_GRUPO` (v1.2):** `UPM_GRUPO` = marco + `UPM` (marco = `CONGLOMERADO` en 2015–2022, `NSEGM` en 2023–2025). Se crea en el paso 5 (partición) y es el grupo para la validación cruzada. Motivo: 3,930 códigos de `UPM` se repiten entre ambos marcos con numeraciones independientes (verificado en 4.4). Para el bootstrap del test 2025 no hace falta (todo es `NSEGM`).
- **Auditoría de calidad (v1.2.1):** las tablas de cascada de población y de % de NA incluyen 2024–2025; solo cuentan filas y NA de predictoras, nunca el objetivo ni datos de ajuste del modelo. No es análisis previo al modelado.
- **Diseño `survey` para EDA ponderado (v1.2.4, Paso 6 `R/30_eda.R` + `R/utils_viz.R`):** estrictamente sobre `ena_train.parquet` (`2015–2023`, 908,182 filas; nunca `2024–2025`). Se usa `survey::svydesign(ids = ~UPM_GRUPO, strata = ~ANIO, weights = ~PESO, nest = TRUE)`: 0 *lonely PSUs* (evita los 2 estratos con 1 sola UPM de Callao al cruzar `ANIO × CCDD`), coherente con la exclusión de `ESTRATO` (§5) y conservador en errores estándar. Se reporta el efecto de diseño aproximado de Kish por año (`1 + CV²(PESO)`) para documentar el incremento de varianza en 2023 (`SE = 0.0210` vs `0.0073–0.0086` en 2015–2022). Salidas oficiales: tablas en `results/30_eda/tablas/` (Tabla 1 ponderada de las 28 predictoras, serie temporal, geografía, top 15 cultivos, faltantes y correlación Spearman) y 5 figuras publicables (`PNG 300 dpi + PDF`) con paleta única en `R/utils_viz.R`.

---

## 7. Partición temporal

| Conjunto | Años | Uso |
|---|---|---|
| Train | 2015–2019, 2021–2023 | Ajuste de modelos y preprocesamiento |
| Valid | 2024 | Early stopping, hiperparámetros y umbral |
| Test | 2025 | Evaluación final, una sola vez |

- **Análisis de sensibilidad obligatorio:** entrenar solo con 2023 (marco nuevo), validar con 2024 y testear con 2025. Si los resultados se parecen a los de la partición principal, el modelo es robusto al cambio de marco.
- Ningún cálculo previo al modelado (EDA inferencial, preprocesamiento) puede usar datos de 2024 o 2025.
- **Validación interna oficial (v1.2.3, Paso 5 `R/20_particion.R`):**
  - **Rolling CV principal (dentro de Train):** 4 folds expansivos (`≤2018 → 2019`, `≤2019 → 2021`, `≤2021 → 2022`, `≤2022 → 2023`) sin purga de UPMs repetidas en el marco rotativo CENAGRO (solapamiento documentado: 79.2%, 99.1%, 30.3% y 0.0% en `fold_4_2023`). Dentro del entrenamiento de cada fold se define un sub-split interno **85% `fit` / 15% `early_stop` agrupado por `UPM_GRUPO`** (`semilla_global = 42`, cero fuga de UPM entre `fit` y `early_stop`).
  - **Validación interna sensibilidad 2023:** **5-fold GroupKFold por `UPM_GRUPO`** dentro de 2023 (`6,955` segmentos, `semilla_global = 42`) sin tocar 2024.
  - **Separación espacial verificada:** en el marco MIDAGRI (`2023–2025`), los `24,453` segmentos `NSEGM` son 100% disjuntos entre años (`2023∩2024 = 0`, `2023∩2025 = 0`, `2024∩2025 = 0`). En `R/20_particion.R` se conserva `PESO` oficial intacto para el EDA ponderado; el tratamiento de extremos/normalización de pesos para entrenar (`P3`) se define en la etapa de modelado.

---

## 8. Correcciones obligatorias al pipeline (`R/01` y `R/02`)

| # | Corrección | Archivo | Evidencia |
|---|---|---|---|
| 1 | Filtrar `CODIGO = 1` y quitar `CODIGO` de predictoras | `R/02`, `R/00` | 38,697 filas de empresas en el parquet actual |
| 2 | Reincorporar `P212` y `P213` (con `0 = secano`) | `R/00`, `R/02` | Ya están en DuckDB; hoy excluidas al 100% |
| 3 | Tomar el peso de la fila `CAP200AB` | `R/02` | 2021: 15,247 filas con peso de otro módulo |
| 4 | Usar `P1202` solo en 2018 (no mezclar con `P104` en 2015) | `R/01`, `R/02` | 2015: 4,634 filas (`P104`) y 113 filas (`P217`) distorsionadas |
| 5 | Quitar `P1215A_1` del `COALESCE` de tenencia | `R/01` | 1,647 filas alteradas |
| 6 | Eliminar topes de `P219` (`EQUIV > 1000`, `CANT_1`, `CANT_2`) | `R/02` | 8,151 + 10 + 8 registros válidos anulados |
| 7 | Ingestar y aplicar el corte `C09 ≤ 50 ha` (`P1206_SUP_1`, `P1206_SUP_2`, `P1202_UM`, `P1202_EQUIV_1`, `P1202_EQUIV_2` en 2015–2022; `P115_COD`, `P117_SUP_ha`, `MODULO_ORIGEN` en 2023–2025) | `R/01`, `R/02` | Nueva decisión; columnas verificadas en `INFORME_DIAGNOSTICO_C09.md` (v1.1.1) |
| 8 | Ingestar `P146`, `P145` (y `P144`) y sumarlas en 2023–2025 | `R/01`, `R/02` | No existen hoy en DuckDB |
| 9 | Ingestar `MODULO_ORIGEN` y hacer explícito el filtro `CAP200AB` | `R/01`, `R/02` | Hoy depende de `P219_EQUIV_KG` |
| 10 | Normalizar `UA` (sin ceros a la izquierda) en todas las llaves | `R/01` | Riesgo latente en 2021 |
| 11 | Edad del titular `15–100` | `R/02` | 334 filas anuladas |
| 12 | NA en las filas con `P217 > 10 × P104` (v1.2: **todos los años**; 8 filas de 2018 y 3 de 2022) | `R/13` | Error de unidad del INEI |
| 13 | Construir `ORIENTACION_MERCADO` incluyendo `P220_1_CANT_2` | `R/02` | 2 filas en 2016 |
| 14 | Quitar el filtro de universo basado en `P219_EQUIV_KG` | `R/02` | Reemplazado por F4 y F5 |
| 15 | Corregir el diccionario del estudio (`P208`, `P219_EQUIV_KG`, `P204_TIPO`) | `docs/` | Definiciones erróneas |

---

## 9. Limitaciones para el artículo

1. **Cambio de marco muestral en 2023** (lista CENAGRO → áreas MIDAGRI). Se mitiga con pesos INEI, corte ≤ 50 ha y el análisis de sensibilidad 2023→2025.
2. **2020 no existe**, y 2021 fue un operativo abreviado (sin Cap. 900, `P1106` ni `P101`).
3. **`P101` no existe en 2018.**
4. **Producción mezcla cosecha real y estimada** ("cosechó/cosechará"); no hay forma de separarlas desde 2021.
5. **Periodo de referencia:** en 2018 la superficie y las parcelas vienen de Cap. 1200 ("actualmente"); en 2023–2025 se reconstruyen a 12 meses sumando parcelas adicionales.
6. **Tenencia (`P111_1`) definida a nivel UA**, no por parcela.
7. **El estrato muestral no es armonizable**; la inferencia usa solo UPM y pesos.
8. **Las fichas técnicas no publican la fórmula de calibración** de los factores de expansión.
9. **Corte de 50 ha aproximado con `C09`:** reproduce el criterio INEI, pero no es idéntico al marco CENAGRO 2012 (0.31% de UA de 2015–2022 lo superan).
10. **`P104_SUP_ha` con valores extremos** (máx. 14,004 ha en 2021; hasta 4,689 ha con `C09` de 0.158 ha en 2023) no se corrigen. Parte es plausible (castaña en Madre de Dios, pastos) y parte parece error de unidad; no se pueden separar con los datos. Se tratan en el preprocesamiento (transformación logarítmica ajustada solo con Train).
11. **`P104_SUP_ha < C09`** en 2,186 filas (650 UA) en 2015–2022 y 0 en 2023. Sin explicación verificada.
12. **`P217_SUP_ha > C09`** en 67,436 filas (7.4%) en 2015–2023. Sin explicación verificada (puede ser pastos, doble campaña o cultivos asociados).
13. **UA con `C09` nulo:** 31 de las 74 filas con `P217 > 50 ha` (2015–2023) pertenecen a UA con `C09` nulo, que se conservan (R1). Efecto pequeño, no medido a nivel UA.

---

## 10. Pendientes (requieren decisión antes de construir)

| # | Tema | Opciones | Recomendación |
|---|---|---|---|
| P1 | Serie del deflactor para `P1001A_TOTAL` | **CERRADO en v1.2.2:** IPC Nacional INEI (Base Dic. 2021 = 100, promedio anual de 12 meses) en `config/ipc_peru_2015_2025.csv`; aplicado en `R/14_deflactar_ipc.R` | — |
| P2 | Regla de validación de `PRODUCCION_KG` | **CERRADO en v1.2:** ver Sección 4.2 (regla de rendimiento y regla de `P217`) | — |
| P3 | Normalización de pesos para entrenar | **CERRADO en v1.2.5 (Paso 7):** entrenamiento sin pesos (`W4_sin_peso`), evaluación siempre con `PESO` oficial intacto y recalibración logística ponderada (Platt scaling) + umbral óptimo F1 ajustados estrictamente en `Valid 2024`. Evidencia empírica en `diagnosticos/89_diag_7_pesos_p3.R`: en `2023` (`deff_kish = 16.84`), `W4_sin_peso` supera a `W1_crudo` (+0.0110 ROC-AUC, -0.0127 Log-Loss) y a `W3_norm_anio_p99` (+0.0070 ROC-AUC), además de ganar en todas las métricas del Rolling CV (`2015–2023`). | — |
| P4 | Cuestionario definitivo 2018 | Descargar el definitivo (el disponible es la "I Prueba Piloto") | Opcional; solo para el anexo |

---

## 11. Control de versiones de este documento

| Versión | Fecha | Cambio |
|---|---|---|
| 1.0 | 2026-11-28 | Primera versión aprobada: población, filtros, objetivo, 28 variables, exclusiones, diseño muestral, partición, 15 correcciones, limitaciones y pendientes. |
| 1.1 | 2026-11-29 | Aprobados P1 (deflactor IPC Nacional INEI) y P2 (validación de rendimiento por cultivo). |
| 1.1.1 | 2026-12-02 | Corrección de redacción (sin cambio de decisiones): `C09` en 2015–2022 usa `P1206_SUP_1/2` y `P1202_EQUIV_1/2` (no `P1206`); `P1206` desde 2023 es maquinaria; `P1202_*` desde 2023 es otro bloque. Actualizados §2.2, §5 y corrección #7. Verificado en `INFORME_DIAGNOSTICO_C09.md`. |
| 1.1.2 | 2026-12-05 | Aprobadas las decisiones del 4.3-A: R1 `C09` nulo se conserva (§2.2); R2 duplicados de `CAP200E` (var. 9–11); R3 F4 exige `P208`/`P212` en 2015–2024; R4 filas idénticas se conservan (§2.1); R5 regla `10 × P104` solo 2018 (var. 25); R6 `P214` (var. 8); R7 `P101 > 89` → NA (var. 22); R8 F2/F3 antes de agregar (§2.1); R10 `PESO > 0` (§6). R1 y R4 sujetas a verificación en 4.3-B. Cifras corregidas: 8,151 (antes 8,551) y 15,247 filas (antes 15,245). |
| 1.2 | 2026-12-06 | Cierre de P2: regla de `PRODUCCION_KG` (≥ 20 × mediana del cultivo o > 1,000,000 kg/ha; medianas solo 2015–2023). Regla `P217 > 10 × P104` extendida a todos los años (reemplaza la regla solo-2018; corrección #12). `UPM_GRUPO` (§6). Confirmadas R1 y R4 en 4.3-B (se quita "sujeto a verificación"). Rutas de informes movidas a `diagnosticos/`. Limitaciones 10–13 (§9). Universo tras F6: 1,218,953 filas, 272,494 UA. |
| 1.2.1 | 2026-12-07 | Regla 10×P104 solo en R/13 (se quita la copia de sql/04); aclaración de auditoría de calidad con 2024–2025 (§6). |
| 1.2.2 | 2026-12-07 | Cierre de P1 (Paso 4.6): deflactación de `P1001A_TOTAL` a soles constantes de dic. 2021 = 100 con promedio anual de 12 meses del IPC Nacional INEI (`config/ipc_peru_2015_2025.csv`, `R/14_deflactar_ipc.R`). |
| 1.2.3 | 2026-12-07 | Paso 5 (`R/20_particion.R`): especificación oficial de Rolling CV (4 folds expansivos + sub-split 85/15 por `UPM_GRUPO`), 5-fold GroupKFold por `UPM_GRUPO` para sensibilidad 2023 y confirmación de 0 solapamiento espacial `NSEGM` entre 2023, 2024 y 2025 (§7). |
| 1.2.4 | 2026-12-07 | Paso 6 (`R/30_eda.R` + `R/utils_viz.R`): diseño `survey` oficial sobre Train (`ids = ~UPM_GRUPO, strata = ~ANIO, weights = ~PESO, nest = TRUE`, 0 lonely PSUs), tablas descriptivas ponderadas y pack completo de 5 figuras publicables PNG 300 dpi + PDF (§6). |
| 1.2.5 | 2026-12-07 | Cierre de P3 y protocolo Paso 7 (`R/40_modelos.R`–`R/43_sensibilidad.R`): entrenamiento sin pesos (`W4_sin_peso`) con evaluación ponderada por `PESO` oficial y recalibración Platt + umbral F1 en `Valid 2024`; 3 familias (`LightGBM`, `XGBoost`, `ElasticNet`) × 2 escenarios (`ex_ante`, `completo`) + sensibilidad 2023; bootstrap UPM (`B = 1,000`, `semilla_global = 42`) en Test 2025; ejecución serial con `6` hilos (§10). |
| 1.2.6 | 2026-12-07 | Paso 8 (`R/50_shap.R` + `R/51_shap_figuras.R`): explicabilidad TreeSHAP exacto (`type = "contrib"`) + `shapviz` sobre el ganador Ex-Ante (`LightGBM`, `ROC-AUC = 0.8461`) y tabla comparativa de `LightGBM Completo` (`ROC-AUC = 0.8997`), con importancia global y por región ponderadas por `PESO` oficial sobre todo `Test 2025` (`151,783` filas) y 4 figuras publicables (`PNG 300 dpi + PDF`; muestra visual `n = 12,000`, `semilla_global = 42`). Interpretación estrictamente asociativa/predictiva (no causal). |
| 1.2.7 | 2026-12-08 | Paso 9 (`R/60_figuras.R`): auditoría de desempeño por subgrupos en `Test 2025` (`LightGBM Ex-Ante` por `REGION` y `P204_TIPO` con bootstrap UPM `B = 1,000`, `semilla_global = 42`) y 4 figuras finales comparativas de resultados (`ROC/PR`, calibración por deciles, sensibilidad 2023 y subgrupos) en `results/60_figuras/` (`PNG 300 dpi + PDF`) sin reentrenar modelos. |
| 1.2.8 | 2026-12-08 | Ajuste Paso 9 (`R/60_figuras.R`): estandarización estricta **"uno por imagen"** para artículo IEEE doble columna (8–9 páginas, sin anexos): reemplaza las 4 figuras multipanel por exactamente **6 figuras individuales de 1 solo panel** dimensionadas para columna IEEE (`4.6–4.8 in`, 300 dpi PNG + PDF vectorial): `60_fig1_serie_temporal`, `60_fig2_departamentos_regiones`, `60_fig3_roc_test2025`, `60_fig4_calibracion_ex_ante`, `60_fig5_sensibilidad_2023` y `60_fig6_shap_importancia`. |