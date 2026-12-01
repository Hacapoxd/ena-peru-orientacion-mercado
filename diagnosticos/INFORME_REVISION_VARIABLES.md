# INFORME DE DIAGNÓSTICO Y REVISIÓN EXHAUSTIVA DE VARIABLES — ENA 2014–2025

**Rol:** Diagnóstico forense de variables (solo lectura sobre el proyecto; cero modificaciones fuera de `diagnosticos/`).  
**Alcance temporal:** Serie completa 2014–2025 (2014 informativo; foco analítico 2015–2025; **2020 ausente** en las fuentes).  
**Principio metodológico:** Cada afirmación distingue explícitamente **HECHO** (verificado con salidas reales en `diagnosticos/salidas/*.csv`, consultas DuckDB en modo `read_only = TRUE` o texto literal de cuestionarios PDF con archivo y página) de **INTERPRETACIÓN** (juicio técnico preliminar).

---

## 1. Resumen Ejecutivo (hallazgos más graves)

1. **HECHO (`P208` mal etiquetada en diccionario de clasificación):** `P208` **NO** es riego/secano; según `01_CUESTIONARIO_ENA_2025.pdf` (p. 6), es la **conducción espacial del cultivo** (`1=Homogéneo`, `2=Asociado`, `3=Disperso`, `4=Vergel`). El riego/secano está en `P212` (`1=Lluvia/Secano`, `2..7=fuentes de riego`) y `P213` (sistema de riego, NA en **100.00%** de secano).
2. **HECHO (`P219_EQUIV_KG` NO es producción):** Según `01_CUESTIONARIO_ENA_2025.pdf` (p. 7), es el **peso unitario en kg de 1 unidad de medida** (`KILOGRAMO=1`, `ARROBA=11.5`, `SACO=60`, `TONELADA=1000`). La producción real es `(P219_CANT_1 + P219_CANT_2/1000) * P219_EQUIV_KG`. Existen `36,975` registros > 100,000 kg (mayoría caña/pastos/agroindustria, pero con outliers extremos de `CORTES` con equivalencia hasta `1,700,000 kg`).
3. **HECHO (Salto 2022→2023 de superficie NO es error de conversión):** La mediana no ponderada de `P104` salta de `1.70 ha` (2022) a `3.60 ha` (2023, +112%), pero **dentro de `P104_UM=1` (ha, equiv=1)** ya salta de `2.30` a `4.36 ha` antes de convertir. El quiebre coincide exactamente con el **cambio de marco muestral `CONGLOMERADO` → `NSEGM` (segmentos de área)**, que sobrerrepresenta fincas más grandes; al ponderar por `FACTOR_PRODUCTOR`, la mediana 2023 cae de `3.60` a `2.50 ha` (aunque persiste un alza real de `1.50`→`2.50–3.00 ha`).
4. **HECHO (Cambio radical de significado de `P103` y renumeraciones):** En 2014–2022 (salvo 2018, donde fue `P1201`) `P103` era parcelas totales trabajadas en el distrito; en 2023–2025 `P103` pasó a ser **parcelas contenidas/intersecadas por el segmento muestral** (mediana cae de `2` a `1`), mientras el total pasó a `P102` (y `P1201` pasó a intención de siembra). Igualmente `P104_ENT` solo tiene datos en 2023–2025 (`P104_SUP_1`/`P1202_ENT` antes), `P111_1` solo en 2023–2025 (`P110_1` antes), y `P1206` (maquinaria) solo en 2023–2025.
5. **HECHO (Quiebres de cobertura y diseño muestral):** `CODIGO=2` (Empresas) está **100% ausente en 2021–2023**; `P901`, `P905` y `P1106` tienen **100% NA en 2021**; `P101` tiene **100% NA en 2018 y 2021**; `ESTRATO` cambia de codificación **4 veces** (1–4 solo empresas 2014–2019 → 100% NA 2021–2022 → 5,240 códigos 2023 → 3 códigos `0/1/2` 2024 → 4,322 códigos 2025).
6. **HECHO (429,296 filas eliminadas por `P219` inválido son 100% subtabla `CAP200A` de cortes de pastos):** En 2018–2025, `100.00%` (`429,296/429,296`) corresponden a `P204_TIPO=3` (pastos: Alfalfa, Rye Grass, Trébol, etc.) con `P218A/B` poblados y sin `P208/P212/P217/P219/P220` (en 2025: 100% `MODULO_ORIGEN=CAP200A`). No son cultivos "no cosechados aún", sino filas hijas por corte.
7. **HECHO (Empresas 2024–2025 con `CCDD` NULL recuperable al 100%):** En `CAP200AB`, `100%` de las empresas 2024 (`4,372`) y 2025 (`4,297`) tienen `CCDD=NULL`, pero el **100.00%** tiene `CCDD` único y sin ambigüedad en `USOSTIERRA` bajo la misma llave `(ANIO, NSEGM, ID_PROD, UA)`.
8. **HECHO (Conflictos de `FACTOR` solo en 2021 y factores `<1` en 2023–2025):** Existen `3,290` UA-año con conflictos de `FACTOR` exclusivamente en **2021** (razón max/min mediana `1.045`, máx. `1.957`); en 2014–2019 y 2022–2025 hay **0 conflictos**, aunque en 2023–2025 aparecen `FACTOR_PRODUCTOR` sub-unitarios hasta `2.63e-7`.
9. **HECHO (Falta de cuestionarios PDF 2014–2024 y de fecha de entrevista):** Solo existen PDFs de cuestionarios/diccionarios para **2025**; 2014–2024 solo se verificó mediante etiquetas SPSS y datos crudos. Sin fecha de entrevista en los CSV, **no es posible separar cosecha real ("cosechó") de estimada ("cosechará")** dentro del año de encuesta.

---

## 2. Cuestionarios y Diccionarios Encontrados (y Años que Cubren)

**HECHO** (verificado en [00_inventario_insumos_documentales.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/00_inventario_insumos_documentales.csv)):

| Archivo | Ubicación | Tipo / Tamaño | Años cubiertos | Observación verificada |
| :--- | :--- | :--- | :--- | :--- |
| [01_CUESTIONARIO_ENA_2025.pdf](file:///c:/Users/pc/Downloads/data_science/Data_Science_/data/raw/01_CUESTIONARIO_ENA_2025.pdf) | `data/raw/` | PDF escaneado (33 pp., 4.76 MB) | **2025** (Persona Natural) | 0 caracteres extraíbles por texto (solo imagen); leído visualmente página a página. |
| [02_CUESTIONARIO_EMPRESA_2025.pdf](file:///c:/Users/pc/Downloads/data_science/Data_Science_/data/raw/02_CUESTIONARIO_EMPRESA_2025.pdf) | `data/raw/` | PDF escaneado (29 pp., 2.71 MB) | **2025** (Empresas) | 0 caracteres extraíbles por texto; leído visualmente. Omite Cap. 1100 sociodemográfico (pp. 26). |
| [diccionarios_2025.zip](file:///c:/Users/pc/Downloads/data_science/Data_Science_/data/raw/diccionarios_2025.zip) | `data/raw/` | ZIP con 21 PDFs (2.74 MB) | **2025** | `Diccionario_Datos_01_Cap100A.pdf` a `Diccionario_Datos_21_Cap1200B_ME.pdf`. |
| [diccionarios_y_cuestionarios_2025_unificado.txt](file:///c:/Users/pc/Downloads/data_science/Data_Science_/data/raw/diccionarios_y_cuestionarios_2025_unificado.txt) | `data/raw/` | TXT (7,582 líneas, 289 KB) | **2025** | Contiene texto completo de los 21 diccionarios PDF (líneas 1–7390), pero **páginas en blanco** para los 2 cuestionarios PDF (líneas 7391–7582) por ser escaneados. |
| [resultado_variables_2014-2024.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/data/raw/resultado_variables_2014-2024.csv) | `data/raw/` | CSV metadatos SPSS (1,679 vars) | **2014–2024** (agregado) | Etiquetas SPSS, formatos y % faltantes consolidados (sin desagregación por año ni saltos literales). |
| [diccionario_variables_unificadas_2014_2025.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/data/raw/diccionario_variables_unificadas_2014_2025.csv) | `data/raw/` | CSV homologación (1,324 vars) | **2014–2025** | Emparejamiento de etiquetas 2014–2024 vs 2025; contiene errores puntuales (ej. `P102` etiquetada como superficie). |
| [diccionario_variables_elegidas_clasificacion.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/data/raw/diccionario_variables_elegidas_clasificacion.csv) | `data/raw/` | CSV del estudio (32 vars) | **2014–2025** | Contiene errores de definición detectados en `P208`, `P219_EQUIV_KG` y `P204_TIPO`. |
| [diccionario_homologado_2015_2025.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/docs/diccionario_homologado_2015_2025.csv) y [diccionario_variables_modelo_limpio.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/docs/diccionario_variables_modelo_limpio.csv) | `docs/` | CSV del pipeline | **2015–2025** | Documentación generada por `R/01` y `R/02`. |

**NO VERIFICADO:** No existe **ningún cuestionario PDF ni diccionario oficial por año individual para 2014–2024** en el repositorio.

---

## 3. Resultados de las Tareas 1, 2 y 3

### 3.1. Tarea 1 — Inventario por Variable × Año

**HECHO:** Se procesaron por streaming en DuckDB (`memory_limit='3GB'`) las dos fuentes crudas: `data/raw/ENA_2014_2024.csv` (`3,843,598` filas × `1,679` columnas; 10 años: 2014–2019 y 2021–2024; **2020 ausente**) y `data/raw/ENA_2025_consolidado.csv` (comprimido GZIP; `2,445,214` filas × `1,333` columnas; año 2025). Total bruto: **`6,288,812` filas** en 11 años.

La tabla completa con las **117 variables inventariadas × 11 años (`1,287` filas)** —incluyendo existencia en encabezado CSV, nombre exacto, capítulo/módulo, módulos observados en 2025, nivel de fila, `n_total`, `n_no_nulo`, `% NA`, categorías con conteo exacto y percentiles (`min`, `p1`, `p25`, `mediana`, `p75`, `p99`, `max`)— se encuentra en:
- [inventario_variable_anio.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/inventario_variable_anio.csv)
- [00_columnas_relevantes_esquema.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/00_columnas_relevantes_esquema.csv)

**Resumen de filas crudas por año (HECHO):**

| Año | Fuente CSV | Total filas brutas | UAs únicas (`UA_KEY`) | Observación clave |
| :---: | :--- | ---: | ---: | :--- |
| 2014 | `ENA_2014_2024.csv` | 196,962 | 27,353 | Solo informativo; sin `P217_SUP_ha`, sin `P219_EQUIV_KG`, sin `P220_1_VAL`, sin `P1001A_TOTAL`; `P220_1` flag binario solo existe aquí. |
| 2015 | `ENA_2014_2024.csv` | 251,795 | 29,884 | Sin `P104_SUP_ha` ni `P217_SUP_ha` oficiales (requiere conversión). |
| 2016 | `ENA_2014_2024.csv` | 281,677 | 30,016 | Serie completa con Empresas (`CODIGO=2`). |
| 2017 | `ENA_2014_2024.csv` | 284,751 | 30,104 | Serie completa con Empresas (`CODIGO=2`). |
| 2018 | `ENA_2014_2024.csv` | 368,718 | 29,957 | `P101` 100% NA; `P103` 100% NA (pasó a `P1201`); `P104_SUP_ha` y `P217_SUP_ha` 100% NA; aparece subtabla `CAP200A` de pastos. |
| 2019 | `ENA_2014_2024.csv` | 366,615 | 29,555 | Último año pre-pandemia con Empresas (`CODIGO=2`). |
| **2020** | — | **0** | **0** | **Año completamente ausente en los insumos crudos.** |
| 2021 | `ENA_2014_2024.csv` | 374,116 | 68,885* | **Huecos críticos:** `P101`, `P901`, `P905`, `P1106`, `ESTRATO` y `CODIGO=2` 100% ausentes; 3,290 conflictos de `FACTOR`; 40,855 UAs extra sin módulos agrícolas/Cap1100 (incl. 6,118 con `UA` de 4 dígitos `0001`). |
| 2022 | `ENA_2014_2024.csv` | 291,667 | 30,293 | `CODIGO=2` y `ESTRATO` 100% ausentes. Último año del marco `CONGLOMERADO`. |
| 2023 | `ENA_2014_2024.csv` | 582,748 | 31,465 | **Quiebre de marco muestral (`NSEGM`):** aparecen `P104_ENT`, `P102`, `P111_1`, `P1206`, `FACTOR_PRODUCTOR`, `FACTOR_SUPERFICIE`; `CODIGO=2` sigue ausente; `P105` falta en 84.9% de `CAP200AB`. |
| 2024 | `ENA_2014_2024.csv` | 844,549 | 41,876 | Regresa `CODIGO=2` (pero con `CCDD=NULL` en todos los módulos salvo uso de tierras); `ESTRATO` solo tiene 3 valores (`0,1,2`). |
| 2025 | `ENA_2025_consolidado.csv` | 2,445,214 | 42,753 | Apila 30 módulos SPSS (`MODULO_ORIGEN`); `CAP100A_04` (424k) + `USOSTIERRA` (424k) explican la explosión de filas; `ESTRATO` vuelve a 4,322 códigos de 9 dígitos. |

---

### 3.2. Tarea 2 — Comparación de Cuestionarios entre Años

**HECHO:** Se extrajeron los textos literales, categorías, periodos de referencia, unidades de medida y reglas de filtro/salto de los cuestionarios 2025 (`01_CUESTIONARIO_ENA_2025.pdf` y `02_CUESTIONARIO_EMPRESA_2025.pdf`) y de los 21 diccionarios PDF 2025, contrastándolos con las etiquetas SPSS 2014–2024 (`resultado_variables_2014-2024.csv`).

Archivos de evidencia generados:
- [armonizacion_cuestionarios.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/armonizacion_cuestionarios.csv) (tabla estructurada completa de Tarea 2).
- [02a_extractos_literales_diccionarios.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/02a_extractos_literales_diccionarios.csv) (139 extractos literales con archivo, página y línea de `diccionarios_y_cuestionarios_2025_unificado.txt`).

**Cambios literales y estructurales más relevantes confirmados (HECHO):**
1. **`P103` → `P102` (2023–2025) y `P1201` (2018):** En `resultado_variables_2014-2024.csv`, `P103` es *"EN LOS ÚLTIMOS 12 MESES, ¿CUÁNTAS PARCELAS O CHACRAS TRABAJÓ O CONDUJO EN ESTE DISTRITO?"*. En `01_CUESTIONARIO_ENA_2025.pdf` (p. 2), esa pregunta es `102` (*"¿ACTUALMENTE CUÁNTAS PARCELAS O CHACRAS TRABAJA O CONDUCE EN ESTE DISTRITO...?"*; en `02_CUESTIONARIO_EMPRESA_2025.pdf` p. 2 dice *"EN ESTE DEPARTAMENTO"*), mientras `103` es `[SOLO PARA USO DEL ENTREVISTADOR EN CAMPO] CANTIDAD DE PARCELAS O CHACRAS QUE SE ENCUENTRAN CONTENIDAS O INTERSECADAS POR EL SEGMENTO` (y en Empresa: *"SEGÚN EL MARCO DE TRABAJO"*).
2. **`P104` periodo de referencia y ámbito:** En SPSS 2014–2022 (`P104_SUP_1`), preguntaba *"EN LOS ÚLTIMOS 12 MESES..."*; en 2025 (`01_CUESTIONARIO_ENA_2025.pdf` p. 2, Secc. 100A), pregunta *"ACTUALMENTE"* (al día de la entrevista) en el **distrito** (PN) o **departamento** (Empresa, `02_CUESTIONARIO_EMPRESA_2025.pdf` p. 2), mientras la superficie de los últimos 12 meses está en Secc. 100B (`Pgta. 146`, p. 5).
3. **`P208` vs `P212` vs `P213`:** En `01_CUESTIONARIO_ENA_2025.pdf` (p. 6): `208. ¿LA CONDUCCIÓN DEL CULTIVO FUE: 1 Homogéneo / 2 Asociado / 3 Disperso / 4 Vergel/huerto?`; `212. PRINCIPALMENTE, ¿DE DÓNDE PROCEDE EL AGUA PARA REGAR EL CULTIVO DE......? 1 Lluvia(Secano) -> Pase a 214 / 2 Río ... 7 Otro`; `213. ¿QUÉ SISTEMA DE RIEGO UTILIZÓ? 1 Exudación ... 8 Otro`.
4. **Diferencias Persona Natural vs Empresa (`02_CUESTIONARIO_EMPRESA_2025.pdf`):**
   - `Pgta. 101` (p. 2) lleva filtro literal: *"SI EN PGTA. 101A TIENE SELECCIONADO EL CÓD. 1 DILIGENCIE LA PGTA. 101. SI EN PGTA. 101A TIENE SELECCIONADO EL CÓD. 2,3,4,5,6,7 U 8 PASE A PGTA. 102."*
   - `Pgta. 220` (p. 7) agrega **`SEMILLA AUTOINSUMO?`** (`P220_3A`) y **`SEMILLA VENTA?`** (`P220_3B`, con valor en S/) y restringe `CONSUMO DEL HOGAR?` solo a `P101A = 1`.
   - **Cap. 1100** (p. 26) **omite por completo** `P1101`–`P1109B` (`P1103`, `P1104_A`, `P1105`, `P1106`), conservando únicamente dirección (`1110–1111`).
5. **`P701` vs `P704` criterio "(Mínimo 4 horas)":** En `01_CUESTIONARIO_ENA_2025.pdf` (pp. 22–23), *"(Mínimo 4 horas)"* aparece en `Pgta. 701` (Capacitación) y **no** en `Pgta. 704` (Asistencia técnica); en las etiquetas SPSS 2014–2024 aparecía al revés (en `P704` y no en `P701`).

---

### 3.3. Tarea 3 — Resultados de los 16 Chequeos Específicos Obligatorios

#### Chequeo 1 — Variable objetivo (`ORIENTACION_MERCADO`, `P220_1`, `P220_1_CANT_1`, `P220_1_VAL`)

**HECHO** ([t3_check01_objetivo_por_anio.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/t3_check01_objetivo_por_anio.csv), [t3_check01_destinos_produccion.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/t3_check01_destinos_produccion.csv)):
- **`P220_1`** (bandera binaria `0=No / 1=Sí / 9=Omisión`) **SOLO tiene datos en 2014** (`78,846` registros: `41,663` ceros, `37,173` unos, `10` códigos `9`). En **2015–2024** tiene **0 registros no nulos** y en **2025** la columna ya no existe en el CSV.
- En **2015–2025**, la venta se registra con `P220_1_CANT_1` (entero, poblada en 100% de `CAP200AB`, donde `0` = no vendió), `P220_1_CANT_2` (decimal en milésimas) y `P220_1_VAL` (soles enteros, poblada **solo cuando hay venta**; `val_eq0 = 0` en todos los años salvo 2 casos en 2016).
- **Categorías de destino observadas (`P220_*`):**
  - 2014–2015: 7 destinos (`1` Venta, `2` Consumo hogar, `3` Semilla [`3A`/`3B` en empresas], `4` Trueque, `5` Alimento animales, `6` Derivados, `7` Otro).
  - 2016–2023: se desagrega "Otros" en `P220_7` a `P220_10` (Pago en especies, Donaciones, Robos, Pérdidas).
  - 2024–2025: se expande hasta `P220_12` (`P220_10` pérdida antes de cosecha, `P220_11` pérdida durante cosecha, `P220_12` otro; ver `01_CUESTIONARIO_ENA_2025.pdf` p. 7).
- **Sensibilidad de la definición de venta:**
  - Filas con `P220_1_CANT_2 > 0` pero `P220_1_CANT_1 == 0` y `P220_1_VAL == 0`: solo **2 filas** en toda la serie (año 2016).
  - Filas de Empresas con venta exclusiva de **semilla (`P220_3B_VAL > 0` o `P220_3B_ENT > 0`)** sin venta en `P220_1_*`: **127 filas** en 2015–2025 (`25` en 2015, `22` en 2016, `39` en 2017, `14` en 2018, `17` en 2019, `6` en 2024, `4` en 2025; `0.01%` del universo).

| Año | Universo modelo (`CAP200AB` válido) | Vende (`VAL>0` o `CANT_1>0`) | % Vende | `P220_1` no nulos | `P220_1_VAL` no nulos | Solo `P220_3B` (semilla venta) |
| :---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 2014* | 78,497 (`P220_1`) | 37,065 (`P220_1=1`) | 47.22% | 78,846 | 0 | 0 |
| 2015 | 104,208 | 45,968 | 44.11% | 0 | 46,072 | 25 |
| 2016 | 123,600 | 52,323 | 42.33% | 0 | 52,458 | 22 |
| 2017 | 127,071 | 52,352 | 41.20% | 0 | 52,489 | 39 |
| 2018 | 124,600 | 51,773 | 41.55% | 0 | 51,796 | 14 |
| 2019 | 122,676 | 50,101 | 40.84% | 0 | 50,113 | 17 |
| 2021 | 122,234 | 50,489 | 41.31% | 0 | 50,489 | 0 |
| 2022 | 105,609 | 51,064 | 48.35% | 0 | 51,068 | 0 |
| 2023 | 113,273 | 51,162 | 45.17% | 0 | 51,162 | 0 |
| 2024 | 165,700 | 72,025 | 43.47% | 0 | 72,031 | 6 |
| 2025 | 158,721 | 73,189 | 46.11% | 0 | 73,211 | 4 |

**INTERPRETACIÓN:** La definición operativa de `ORIENTACION_MERCADO` (`P220_1_VAL > 0 OR P220_1_CANT_1 > 0`) es altamente consistente en 2015–2025 (2014 usa un esquema binario distinto). La omisión de `P220_3B` afecta solo `127` filas (`0.01%`), pero conviene documentarla explícitamente o incluirla en futuras versiones.

---

#### Chequeo 2 — Superficie (`P104` y `P217`): unidades, conversión y causa del salto 2022→2023

**HECHO** ([t3_check02_superficie_salto_2022_2023.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/t3_check02_superficie_salto_2022_2023.csv), [t3_check02_p104_unidades_por_anio.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/t3_check02_p104_unidades_por_anio.csv), [t3_check02_p104_otras_unidades.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/t3_check02_p104_otras_unidades.csv), [t3_check02_descomposicion_salto_2022_2023.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/t3_check02_descomposicion_salto_2022_2023.csv)):
- **Columnas por periodo:**
  - `P104` (superficie UA): `2015–2017, 2019, 2021–2022` usan `P104_SUP_1`/`P104_SUP_2` + `P104_UM` + `P104_EQUIV_1/2` (y `P104_SUP_ha` oficial existe desde 2016 salvo 2018); `2018` usa `P1202_ENT`/`P1202_DEC`/`P1202_UM`/`P1202_EQUIV_1/2` (sin `P104_SUP_ha`); `2023–2025` usan `P104_ENT`/`P104_DEC`/`P104_UM`/`P104_EQUIV_1/2` y `P104_SUP_ha`.
  - `P217` (superficie cosechada): `P217_SUP_1`/`P217_SUP_2` existen en 2015–2025 en la unidad declarada en `P104_UM`; `P217_SUP_ha` oficial existe en 2016–2017 y 2019–2025 (ausente en 2015 y 2018).
- **Unidades de medida (`P104_UM`) y conversión a hectáreas:**
  - `1 = Hectáreas` (`equiv = 1.0`), `2 = Metros cuadrados` (`equiv = 0.0001`), `3 = Otra unidad local`: destacan `TOPO` (cód. `25`/`025`, equiv. mediana `0.33 ha`), `YUGADA` (cód. `27`/`027`, `0.25 ha`), `CUADRA` (cód. `8`/`008`, `1.0 ha`), `TAREA` (cód. `22`, `0.10–0.13 ha`), `YUNTADA` (cód. `29`, `0.23 ha`), `CUARTILLA` (cód. `9`, `0.09 ha`).
  - Fórmula verificada: `ha = (ent + dec/1000) * (equiv_1 + equiv_2/10000)`. En 2023–2025 `med_calc_ha == med_ofi_ha` exactamente en las 3 unidades.

**Comparación antes vs. después de convertir y descomposición del salto 2022→2023 (HECHO):**

| Año | `P104` med. antes conv. (UM cruda) | `P104` med. **en `UM=1` (ha)** | `P104` med. **en `UM=2` (m²)** | `P104` med. ha UA **(no pond.)** | `P104` med. ha UA **(ponderada)** | `P104` `% < 1 ha` (no pond. / pond.) | `P104` `% > 5 ha` (no pond. / pond.) | `P217` med. antes conv. | `P217` med. ha | `SUM(P105_ha)` med. UA | `Corr(ln P104, ln FAC)` |
| :---: | ---: | ---: | ---: | ---: | ---: | :---: | :---: | ---: | ---: | ---: | ---: |
| 2015 | 4.55 | 2.83 | 4,500 | 1.570 | 1.450 | 36.4% / 39.1% | 24.1% / 19.9% | 0.35 | 0.10 | — | -0.2655 |
| 2016 | 5.00 | 3.00 | 5,510 | 1.815 | 1.500 | 34.2% / 37.5% | 26.5% / 21.4% | 0.30 | 0.09 | 1.80 | -0.3252 |
| 2017 | 5.50 | 3.11 | 5,500 | 1.875 | 1.500 | 33.2% / 36.8% | 26.3% / 20.9% | 0.30 | 0.07 | 1.87 | -0.3375 |
| 2018 | 4.50 | 3.00 | 4,000 | 1.750 | 1.450 | 34.5% / 38.9% | 25.5% / 20.0% | 0.25 | 0.08 | 1.75 | -0.3490 |
| 2019 | 4.50 | 3.00 | 4,000 | 1.700 | 1.350 | 35.4% / 40.1% | 25.1% / 19.0% | 0.25 | 0.08 | 1.72 | -0.3578 |
| 2021 | 6.00 | 3.00 | 4,755 | 1.800 | 1.500 | 33.0% / 36.0% | 23.4% / 20.7% | 0.50 | 0.08 | 1.82 | -0.1524 |
| **2022** | **3.50** | **2.30** | **3,700** | **1.700** | **1.500** | **33.7% / 37.3%** | **22.7% / 19.6%** | **0.25** | **0.10** | **1.75** | **-0.1599** |
| **2023** | **5.11** | **4.36** | **10,000** | **3.600** | **2.500** | **17.4% / 28.7%** | **40.1% / 28.5%** | **0.27** | **0.20** | **3.60** | **-0.1162** |
| 2024 | 4.86 | 4.00 | 8,650 | 3.300 | 2.644 | 19.1% / 24.5% | 38.7% / 32.6% | 0.25 | 0.15 | 3.30 | -0.0493 |
| 2025 | 4.40 | 3.70 | 9,200 | 3.112 | 3.000 | 20.3% / 20.3% | 37.0% / 36.6% | 0.25 | 0.15 | 3.11 | +0.0104 |

**Diagnóstico causal del salto 2022→2023:**
- **HECHO 1 (Descarta error de unidades/conversión):** El salto ocurre **antes de cualquier conversión**, dentro de cada unidad individual (`UM=1` hectáreas: `2.30`→`4.36 ha`; `UM=2` m²: `3,700`→`10,000 m²`; `UM=3`: `3.635`→`6.242`), en `P104_SUP_ha` oficial INEI, en `SUM(P105_SUP_ha)` (`1.75`→`3.60 ha`), en `P217_SUP_ha` (`0.10`→`0.20 ha`), en `PRODUCCION_KG` (`420`→`700 kg`), en `P1001A_TOTAL` (`S/ 796`→`S/ 1,223`) y en las 3 regiones simultáneamente (Costa `1.65`→`3.30`, Sierra `1.10`→`2.71`, Selva `5.00`→`10.70 ha`).
- **HECHO 2 (Confirma impacto del cambio de marco muestral `CONGLOMERADO` → `NSEGM`):** En 2023 cambia el marco muestral al **marco de áreas por segmentos (`NSEGM`)** y `% UM=2 (m²)` cae de `15.6%` a `8.3%`, mientras `% < 1 ha` no ponderado colapsa de `33.7%` a `17.4%`. Al ponderar por `FACTOR_PRODUCTOR`, la mediana 2023 baja de `3.60` a `2.50 ha` (reduciendo más de la mitad del salto inicial). Sin embargo, en 2024–2025 la correlación `Corr(ln P104, ln FACTOR)` pasa de `-0.35` (2016–2019) a `-0.05` (2024) y `+0.01` (2025), haciendo que la mediana ponderada suba a `2.644` (2024) y `3.00 ha` (2025) y la suma de factores salte de `2.23 M` (2022) a `2.47–2.51 M` UAs (2023–2025).
- **INTERPRETACIÓN:** El salto 2022→2023 **NO es un bug de conversión**, sino un **quiebre estructural del diseño muestral INEI** (transición al marco de segmentos de área `NSEGM`, donde parcelas/fincas más grandes tienen mayor probabilidad de intersecar el segmento, acompañada de un nuevo método de calibración/expansión en `FACTOR_PRODUCTOR` y cambio de referencia de `P104` a "actualmente" + módulo de dibujo GIS en tablet). Esto genera un **shift de covariables severo** entre entrenamiento (2015–2022) y validación/test (2023–2025).

---

#### Chequeo 3 — Producción (`P219`): definición de `P219_EQUIV_KG`, distribución, >100,000 kg y cosecha estimada

**HECHO** ([t3_check03_p219_unidades_equiv.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/t3_check03_p219_unidades_equiv.csv), [t3_check03_p219_distribucion_anio.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/t3_check03_p219_distribucion_anio.csv), [t3_check03_produccion_gt_100000kg.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/t3_check03_produccion_gt_100000kg.csv), [t3_check03_gt100k_resumen_cultivos.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/t3_check03_gt100k_resumen_cultivos.csv), [t3_check03_cosecha_real_vs_estimada.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/t3_check03_cosecha_real_vs_estimada.csv)):
- **Confirmación de `P219_EQUIV_KG`:** Tanto el cuestionario literal (`01_CUESTIONARIO_ENA_2025.pdf` p. 7: *"¿CUÁNTO PESA UN/A .... EN KILOGRAMOS?"*) como la distribución por `P219_UM` confirman al 100% que es el **factor de conversión por unidad de medida**: `KILOGRAMO/KILOS` = `1.0`, `ARROBA` = `11.5`, `QUINTAL` = `50.0`, `SACO` = `60.0` (mediana), `TONELADA` = `1,000.0`, `JABA` = `20.0`, `UNIDAD` = `0.3`. Excepción anómala: `CORTES` (`n=7,290`) tiene `eq_p50 = 1,237 kg` y `eq_max = 1,700,000 kg`, y `CARGAS` tiene `eq_max = 150,000 kg` (hay `8,416` registros en 2015–2025 con `P219_EQUIV_KG > 1,000`).
- **Fórmula verificada:** `PRODUCCION_KG = (P219_CANT_1 + P219_CANT_2 / 1000) * P219_EQUIV_KG` (limpiando centinelas `P219_CANT_1 >= 9,999,999` —ej. `99,999,999` en 2019— y `P219_CANT_2 >= 999`).
- **Distribución anual de `PRODUCCION_KG` (bruta, sin truncar `equiv > 1000`):**

| Año | `n` válidos | `p25` (kg) | Mediana (kg) | `p75` (kg) | `p99` (kg) | Máximo (kg) | `n > 100,000 kg` (bruta / `equiv<=1000`) | `n` con `equiv > 1,000` |
| :---: | ---: | ---: | ---: | ---: | ---: | ---: | :---: | ---: |
| 2015 | 104,193 | 80.0 | 350.0 | 2,000.0 | 600,000 | 800,000,000 | 2,769 / 2,636 | 1,490 |
| 2016 | 123,591 | 60.0 | 287.5 | 1,800.0 | 720,000 | 2,673,218,427 | 3,541 / 3,455 | 1,331 |
| 2017 | 127,062 | 50.0 | 264.5 | 1,750.0 | 1,008,000 | 1,040,000,000 | 3,834 / 3,703 | 1,028 |
| 2018 | 124,593 | 52.5 | 280.0 | 1,800.0 | 945,400 | 1,625,336,000 | 3,927 / 3,889 | 443 |
| 2019 | 122,672 | 50.0 | 276.0 | 1,800.0 | 877,321 | 1,228,231,000 | 3,920 / 3,895 | 665 |
| 2021 | 122,232 | 57.5 | 290.0 | 1,600.0 | 122,000 | 9,375,000 | 1,433 / 1,396 | 760 |
| 2022 | 105,606 | 92.0 | 420.0 | 2,437.5 | 144,000 | 8,740,000 | 1,421 / 1,400 | 583 |
| 2023 | 113,272 | 149.5 | 700.0 | 4,000.0 | 360,000 | 30,000,000 | 3,123 / 3,070 | 994 |
| 2024 | 165,691 | 120.0 | 625.0 | 4,100.0 | 710,000 | 1,012,525,000 | 6,582 / 6,561 | 519 |
| 2025 | 158,705 | 150.0 | 800.0 | 4,850.0 | 720,000 | 1,342,119,000 | 6,425 / 6,375 | 603 |

- **Registros con `PRODUCCION_KG > 100,000 kg` (`36,975` registros listados en [t3_check03_produccion_gt_100000kg.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/t3_check03_produccion_gt_100000kg.csv)):**
  - **Principales cultivos:** Pastos forrajeros (`PASTO BRAQUEARIA/BRAQUIARIA/BRACHIARIA` `5,266`, `MAIZ CHALA` `2,392`, `ALFALFA` `1,914`, `RYE GRASS` `1,304`), agroindustria (`CAÑA DE AZUCAR PARA AZUCAR` `2,575`, rend. med. `120,000 kg/ha`, máx. `2,673,218,427 kg` en `18,399.7 ha` = `145 t/ha` agronómicamente plausible; `PALTO` `1,136`; `VID` `983`; `MANDARINA` `960`; `ESPARRAGO` `770`; `PALMA ACEITERA` `548`) y `ARROZ CASCARA` (`1,743`, rend. med. `7,796 kg/ha`).
  - **Muestra de casos top y outliers extremos** (ver [t3_check03_gt100k_outliers_rendimiento.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/t3_check03_gt100k_outliers_rendimiento.csv)):
    - *Agroindustria legítima:* `2016 | CODIGO=2 | 2808 CAÑA DE AZUCAR | TONELADAS | cant=2,673,218.427 | equiv=1,000 | sup=18,399.71 ha | rend=145,286 kg/ha`.
    - *Outlier anómalo:* `2016 | CODIGO=1 | 1422 PASTO DACTILYS | TONELADAS | cant=750 | equiv=1,000 | prod=750,000 kg | sup=0.025 ha | rend=30,000,000 kg/ha` (error de unidad: declaró kg como toneladas).
    - *`CORTES` con `equiv > 1,000`:* `2015 | CODIGO=1 | 1401 ALFALFA | CORTES | cant=10 | equiv=40,000 | prod=400,000 kg | sup=2.50 ha | rend=160,000 kg/ha`. Note que en `R/02` anular `P219_EQUIV_KG > 1,000` elimina legítimamente algunos errores, pero también anula `CORTES` de alfalfa cuyo peso por corte en parcelas grandes supera 1 tonelada (`595` registros `>100k kg`).
- **¿Existe forma de distinguir cosecha real ("cosechó") vs. estimada ("cosechará")?**
  - **HECHO:** En 2015–2025, `P207_FIN_ANIO > ANIO` es **`0` registros** en todos los años (solo `15` en 2014). La pregunta `P216_3` (*"¿Aún le falta superficie por cosechar?"*) solo existió en 2014–2019 (`485–836` casos/año) y desapareció en 2021–2025 (`0` casos; columna ausente en 2025). Los CSV crudos **NO contienen fecha/mes de entrevista** para comparar contra `P207_FIN_MES`. Por tanto, **NO existe forma verificable en 2015–2025 de separar cosecha real de estimada**.

---

#### Chequeo 4 — Riego (`P208 × P212 × P213`)

**HECHO** ([t3_check04_riego_resumen_secano_na.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/t3_check04_riego_resumen_secano_na.csv), [t3_check04_riego_p208_p212_p213.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/t3_check04_riego_p208_p212_p213.csv)):
- **`P212` NO repite información de `P208`:** `P208` mide arreglo espacial del cultivo (`1=Homogéneo`, `2=Asociado`, `3=Disperso`, `4=Vergel`), mientras `P212` mide procedencia del agua (`1=Lluvia/Secano`, `2=Río`, `3=Manantial`, `4=Pozo`, `5=Reservorio`, `6=Pequeño reservorio`, `7=Otro`). En cada categoría de `P208` (`1..4`) coexisten cultivos bajo secano (`P212=1`) y bajo riego (`P212=2..7`).
- **¿Los NA de `P213` coinciden 100% con secano?** **SÍ, AL 100.00% EN TODOS LOS AÑOS (2014–2025)** sobre filas con `P212` poblada:
  - `secano_con_p213_no_na = 0` en todos los 11 años (`2014–2025`).
  - `riego_con_p213_na = 0` en todos los 11 años (`2014–2025`).
  - `p212_na_pero_p213_no_na = 0` en todos los 11 años (`2014–2025`).
  - Las filas con `ambos_na` en 2018–2025 (`42,178` a `118,589`) corresponden al 100% a la subtabla `CAP200A` de cortes de pastos (ver Chequeo 13).
- **INTERPRETACIÓN:** `R/02` excluyó `P212` y `P213` argumentando "salto estructural respecto a `P208`" — **esa justificación fue errónea respecto a `P212`**, porque `P212` **no tiene salto estructural** (`0%` NA en `CAP200AB` válido en 2015–2025!) y contiene la única señal directa de **riego vs. secano** del Cap. 200AB; el salto estructural real ocurre **solo de `P212=1` (Secano) hacia `P213`** (`01_CUESTIONARIO_ENA_2025.pdf` p. 6: *"1 Lluvia(Secano) → Pase a 214"*), lo cual puede recodificarse limpiamente como `P213 = 0 ("Secano / Sin sistema de riego")`.

---

#### Chequeo 5 — `P1206` (maquinaria)

**HECHO** ([t3_check05_p1206_maquinaria.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/t3_check05_p1206_maquinaria.csv), [t3_check05_maquinaria_variables_2014_2024.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/t3_check05_maquinaria_variables_2014_2024.csv)):
- `P1206` (maquinaria/equipo, `1=Sí`, `2=No`) **SOLO tiene datos en 2023 (`30,526` UAs), 2024 (`39,110` UAs) y 2025 (`40,017` UAs)**; en **2014–2022 tiene `0` registros no nulos (`100%` NA)**.
- En 2025 reside curiosamente en el archivo `CAP1000` (`MODULO_ORIGEN = CAP1000`, `40,017` filas; `Diccionario_Datos_18_Cap1000.pdf` p. 6), aunque en el cuestionario impreso está en Sección 1200B (`01_CUESTIONARIO_ENA_2025.pdf` p. 31).
- En `ENA_2014_2024.csv` existe también la columna `P1227` con idéntica etiqueta SPSS (*"¿EN LOS ÚLTIMOS 12 MESES..., LA EMPRESA/UD. HA UTILIZADO MAQUINAR"*) y `99.21%` faltantes (~30,364 filas, equivalente a 1 solo año en 2014–2022; año exacto de `P1227` marcado como **NO VERIFICADO** al no estar en el caché staging). Además, en 2015–2022 existían `P1206_SUP_1` y `P1206A` que **no** eran maquinaria sino superficie sembrada y riego del antiguo Cap. 1200.
- **INTERPRETACIÓN:** `P1206` **no es utilizable** en una serie homogénea 2015–2025 (ausente en 7 de 10 años, incluyendo todo 2015–2021).

---

#### Chequeo 6 — `P111_1` (tenencia): nivel parcela, llave de unión y cultivos sin parcela

**HECHO** ([t3_check06_p111_1_tenencia_llave_parcela.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/t3_check06_p111_1_tenencia_llave_parcela.csv), [t3_check06_p105_por_subtabla.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/t3_check06_p105_por_subtabla.csv)):
- **Nivel:** `P111_1` (2023–2025; `P110_1` en 2014–2022; `P1215A_1` en 2018/2019/2022) se pregunta **a nivel de PARCELA** (`01_CUESTIONARIO_ENA_2025.pdf` pp. 2 y 5, `CAP100A_03` y `CAP100B_02`).
- **Llave de unión cultivo ↔ parcela:** `(ANIO, CCDD, CCPP, CCDI, NSEGM/CONGLOMERADO, ID_PROD/NSELUA, UA, P105/P105_N)`, donde la llave de parcela se llamó `P105_N` en 2014–2022 y `P105` en 2023–2025.
- **Cobertura de llave parcela en `CAP200AB` válido (cultivos cosechados con `P219` válido):**
  - **2015–2022:** `100.00%` de los cultivos tienen `P105_N` y hacen match exacto con su parcela (`0` cultivos sin parcela).
  - **2023:** **QUIEBRE GRAVE:** Solo **`15.09%`** (`17,094 / 113,273`) de los cultivos en `CAP200AB` tienen `P105` poblado; **`96,179` cultivos (`84.91%`)** tienen `P105 = NULL` (no pueden unirse a su parcela exacta; solo al nivel UA).
  - **2024:** `99.54%` (`164,938 / 165,700`) con `P105`; **`762`** cultivos sin `P105`.
  - **2025:** `99.63%` (`158,131 / 158,721`) con `P105`; **`590`** cultivos sin `P105`.
  - En `CAP200A` (pastos por corte), en 2023–2025 el `100%` tiene `P105 = NULL`.
- **Diferencia entre unión exacta por parcela vs. agregación `MAX(P111_1)` a nivel UA (usada en `R/02`):** En cada año con llave completa, entre **`8%` y `12%`** de los cultivos (`8,022` en 2015 hasta `15,710` en 2018; `14,412` en 2024; `13,488` en 2025) son cultivados en una parcela **NO propia (`0`)** perteneciente a una UA que posee al menos otra parcela propia (`MAX = 1`), por lo que agregar a nivel UA reclasifica ~13–15 mil cultivos/año de "no propio" a "propio".

---

#### Chequeo 7 — `P236`, `P238`, `P240` y `P214`: nivel y periodo de referencia

**HECHO** ([t3_check07_p236_p238_p240_p214.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/t3_check07_p236_p238_p240_p214.csv), `01_CUESTIONARIO_ENA_2025.pdf` pp. 6 y 11):
- **`P236` (abono), `P238` (fertilizantes), `P240` (plaguicidas):** Se preguntan **POR CULTIVO cosechado en la UA** (Cap. 200E, llave `P234_COD` = cada cultivo ingresado en `P204_COD`), con periodo de referencia **"EN LOS ÚLTIMOS 12 MESES"**.
  - Emparejamiento exacto `P204_COD == P234_COD`: **`100.00%`** en todos los años (`2014–2025`, con solo 2 filas sin match en 2015 y 1 en 2021).
  - Prueba empírica de variación intracultivo (no es constante por productor): entre las UAs con >1 cultivo en Cap. 200E (ej. `27,194` UAs en 2025), `P236` varía entre cultivos de la misma UA en **`13,102` UAs (`48.2%`)**, `P238` en **`12,103` (`44.5%`)** y `P240` en **`13,845` (`50.9%`)**.
- **`P214` (semilla certificada):** Se pregunta **POR CULTIVO-PARCELA** en Cap. 200A (`01_CUESTIONARIO_ENA_2025.pdf` p. 6), con periodo **"PARA LA SIEMBRA DE ..."** y filtro estricto **`SOLO SI ES CULTIVO TRANSITORIO (PGTA. 204, TIPO = 1)`**.
  - Cumplimiento empírico: **`100.00%`** de los cultivos transitorios (`TIPO=1`) tienen `P214 in (1,2)` en 2014–2025; en permanentes (`TIPO in 2,3`) es NA en casi el 100% (solo `6` excepciones en 2022 y `2` en 2025).

---

#### Chequeo 8 — `P1105` y `P1106`: estabilidad de categorías entre años

**HECHO** ([t3_check08_p1105_p1106_categorias.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/t3_check08_p1105_p1106_categorias.csv)):
- **`P1105` (nivel educativo):** Las **10 categorías (`1..10`) NO cambiaron** entre 2014 y 2025 (`1=Sin nivel` hasta `10=Sup. univ. completa`). Solo aparecen códigos de omisión `99` residuales en 2014 (`46` filas; `11` titulares) y 2021 (`1` titular). Los NA en Cap. 1100 corresponden al 100% a menores de 3 años (0 NA en titulares `P1102=1`).
- **`P1106` (lengua materna):** Las **7 categorías (`1..7`) NO cambiaron** en los años con datos (`2014–2019` y `2022–2025`): `1=Quechua`, `2=Aimara`, `3=Otra lengua nativa`, `4=Castellano`, `5=Portugués`, `6=Otra lengua extranjera`, `7=Es sordomudo/mudo`. Aparece código `9` (omisión) solo en 2014 (`37` filas) y 2015 (`32` titulares). En **2021 es 100% NA** (`89,813` filas Cap. 1100).
- **Alerta empírica en `P1106` categoría `3` (Otra lengua nativa) 2022→2023:** Los titulares en `P1106=3` caen abruptamente de `930` (2022) a `137` (2023), `156` (2024) y `238` (2025), mientras `P1106=1` (Quechua) sube de `9,144` a `11,198–12,947` (posiblemente asociado al cambio de marco muestral en Amazonía/Selva).

---

#### Chequeo 9 — Huecos estructurales (`P901`, `P905`, `P1106`, `P101`, año 2020)

**HECHO** ([t3_check09_huecos.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/t3_check09_huecos.csv)):
- **2020:** Ausencia completa del año en los archivos crudos.
- **2021 — `P901`, `P905`, `P1106`, `P101`:** Confirmado **`0` registros no nulos (`100.00%` NA)** para las cuatro variables en 2021, a pesar de que Cap. 1100 sí se recolectó en 2021 (`P1103 = 89,813`, `P1105 = 87,598`). En 2021 `OMICAP900 = 0` y `OMICAP1100 = 0`, indicando que el Cap. 900 completo y la pregunta `P1106` no fueron incluidos/publicados en el archivo consolidado 2021.
- **2018 — `P101`:** Confirmado **`0` registros no nulos (`100.00%` NA)** en 2018 (`P101` reaparece en 2019 con `28,712` UAs).
- **INTERPRETACIÓN:** Estos huecos corresponden a recortes del cuestionario ENA en 2018 (reestructuración de Cap. 100/1200) y en 2021 (operativo ENA abreviado post-COVID sin empresas ni Cap. 900/lengua/experiencia).

---

#### Chequeo 10 — `CODIGO` (Persona Natural vs. Empresa), variables NA en empresas y `CCDD` NA 2024–2025

**HECHO** ([t3_check10_codigo_empresas_raw.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/t3_check10_codigo_empresas_raw.csv), [t3_check10_codigo_empresas_modelo.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/t3_check10_codigo_empresas_modelo.csv), [t3_check10_empresas_2024_2025_ccdd_detalle.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/t3_check10_empresas_2024_2025_ccdd_detalle.csv)):

| Año | Filas `CODIGO=1` (PN) | UAs `CODIGO=1` | Filas `CODIGO=2` (Empresa) | UAs `CODIGO=2` | Filas `CODIGO=NA` | `CCDD` NA en `CODIGO=2` (raw / modelo) |
| :---: | ---: | ---: | ---: | ---: | ---: | :---: |
| 2014 | 120,252 | 26,207 | 4,428 | 1,157 | 72,282 (Cap1100) | 0 / — |
| 2015 | 242,694 | 27,941 | 9,101 | 1,956 | 0 | 0 / 0% |
| 2016 | 269,423 | 28,164 | 11,826 | 1,424 | 428 | 0 / 0% |
| 2017 | 271,986 | 28,177 | 12,271 | 1,433 | 494 | 0 / 0% |
| 2018 | 348,687 | 28,119 | 19,698 | 1,505 | 333 | 0 / 0% |
| 2019 | 346,784 | 28,043 | 19,831 | 1,512 | 0 | 0 / 0% |
| **2021** | 374,116 | 68,885 | **0** | **0** | 0 | — |
| **2022** | 291,667 | 30,293 | **0** | **0** | 0 | — |
| **2023** | 582,748 | 31,465 | **0** | **0** | 0 | — |
| **2024** | 788,278 | 38,503 | **56,271** | **3,373** | 0 | **34,847 (61.9%) / 100.0% (4,372)** |
| **2025** | 2,357,092 | 39,485 | **88,122** | **3,268** | 0 | **67,369 (76.5%) / 100.0% (4,297)** |

- **Variables estructuralmente NA en Empresas (`CODIGO=2`):**
  - `P1103`, `P1104_A`, `P1105`, `P1106`: **100% NA en todos los años** (comprobado en `02_CUESTIONARIO_EMPRESA_2025.pdf` p. 26: el cuestionario de empresas no contiene esas preguntas).
  - `P101`: En los datos crudos, **sí existe en Empresas cuando `P101A = 1` (Persona Natural en el marco de empresas)** (`456–678` UAs/año, ej. `644` en 2025), y es NA en jurídicas (`P101A in 2..8`, p. 2); en `dataset_modelo_2015_2025.parquet` el pipeline la fuerza a `100% NA` para todo `CODIGO=2`.
  - `ESTRATO`: `100% NA` en Empresas en 2024–2025 (mientras en 2014–2019 era al revés: solo Empresas tenía `ESTRATO`).
- **Hallazgo crítico sobre `CCDD` NA en Empresas 2024–2025:** En `CAP200AB`, `CARATULA` y casi todos los módulos, `CCDD`, `CCPP` y `CCDI` vienen `NULL` para Empresas (`34,847` filas en 2024; `67,369` en 2025). Sin embargo, en `USOSTIERRA` (2025, `20,753` filas de empresas) y su equivalente de 2024 (`21,424` filas), **`CCDD` SÍ ESTÁ POBLADO**, y al unir por `(ANIO, NSEGM, ID_PROD, UA)` **se recupera el 100.00% (`4,372/4,372` en 2024 y `4,297/4,297` en 2025) con `0` conflictos de múltiples departamentos**!

---

#### Chequeo 11 — Diseño muestral (`ESTRATO`, `NSEGM`, `CONGLOMERADO`, `CONGLOME`, `FACTOR`, `FACTOR_PRODUCTOR`)

**HECHO** ([t3_check11_diseno_muestral_cobertura.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/t3_check11_diseno_muestral_cobertura.csv), [t3_check11_estrato_valores_anio.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/t3_check11_estrato_valores_anio.csv), [t3_check11_estrato_por_codigo.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/t3_check11_estrato_por_codigo.csv), [t3_check11_conglome_no_vacio.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/t3_check11_conglome_no_vacio.csv)):

| Año | `ESTRATO` (`n` / distintos / valores) | `NSEGM` | `CONGLOMERADO` | `CONGLOME` | `FACTOR` | `FACTOR_PRODUCTOR` | `FACTOR_SUPERFICIE` |
| :---: | :--- | ---: | ---: | ---: | ---: | ---: | ---: |
| 2014 | 4,070 / 3 (`1,3,4`, solo `COD=2`) | 0 | 196,541 | **3,171** | 196,541 | 0 | 0 |
| 2015 | 7,702 / 3 (`1,3,4`, solo `COD=2`) | 0 | 251,795 | 0 | 250,243 | 0 | 0 |
| 2016 | 11,826 / 4 (`1..4`, solo `COD=2`) | 0 | 281,677 | 0 | 281,249 | 0 | 0 |
| 2017 | 12,271 / 4 (`1..4`, solo `COD=2`) | 0 | 284,751 | 0 | 284,257 | 0 | 0 |
| 2018 | 19,698 / 4 (`1..4`, solo `COD=2`) | 0 | 368,718 | 0 | 368,385 | 0 | 0 |
| 2019 | 19,831 / 4 (`1..4`, solo `COD=2`) | 0 | 366,615 | 0 | 366,615 | 0 | 0 |
| 2021 | **0 / 0** (100% NA) | 0 | 374,116 | 0 | 363,515 | 0 | 0 |
| 2022 | **0 / 0** (100% NA) | 0 | 291,667 | 0 | 291,667 | 0 | 0 |
| 2023 | 582,748 / **5,240** (`100131002..90784003`, sin cero inicial) | 582,748 | 0 | 0 | 0 | 581,820 | 115,430 |
| 2024 | 787,292 / **3** (`0, 1, 2`, solo `COD=1`) | 844,549 | 0 | 0 | 0 | 822,139 | 426,505 |
| 2025 | 2,356,064 / **4,322** (`010131003..250493005`, 9 díg. con cero inicial, solo `COD=1`) | 2,445,214 | 0 | 0 | 0 | 2,019,848 | 424,338 |

- **`ESTRATO` cambia radicalmente de codificación 4 veces:** (1) 2014–2019: `1..4` solo en Empresas; (2) 2021–2022: 100% NA; (3) 2023 y 2025: 4,322–5,240 códigos de estrato geográfico-muestral de 8–9 dígitos (sin cero inicial en 2023, con cero inicial en 2025); (4) 2024: colapsado a solo 3 códigos (`0`: `407,102`, `1`: `224,363`, `2`: `155,827`) solo en PN. **No es armonizable ni usable como predictora.**
- **`CONGLOME` (~3,171 registros):** Confirmado al 100% que los **`3,171` registros** con `CONGLOME` no vacío pertenecen **exclusivamente al año 2014** (`0` en 2015–2025; `2,750` además tienen `CONGLOMERADO` y `421` solo `CONGLOME`).

---

#### Chequeo 12 — Conflictos de `FACTOR_PRODUCTOR` (y `FACTOR`)

**HECHO** ([t3_check12_conflictos_factor_resumen_anio.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/t3_check12_conflictos_factor_resumen_anio.csv), [t3_check12_conflictos_factor_desagregado.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/t3_check12_conflictos_factor_desagregado.csv), [t3_check12_conflictos_por_definicion_llave.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/t3_check12_conflictos_por_definicion_llave.csv), script `05b`):
- Verificado de forma exacta (sin redondear) tanto en los CSV crudos como en `data/processed/ENA_2015_2025.duckdb` (`read_only = TRUE`):
  - **2014–2019 y 2022–2025:** **`0` conflictos** de `FACTOR` / `FACTOR_PRODUCTOR` por UA-año bajo todas las llaves (`ANIO|CCDD|CCPP|CCDI|NSEGM|ID_PROD|UA`, `ANIO|NSEGM|ID_PROD|UA`, `ANIO|NSEGM|UA`). En 2025, `USOSTIERRA` lleva `FACTOR_SUPERFICIE` (y `FACTOR_PRODUCTOR = NULL`), mientras los 29 módulos restantes tienen un único `FACTOR_PRODUCTOR` por UA.
  - **2021 (único año con conflictos):** **`3,290` UA-años** (`5.29%` de las `62,247` UAs con factor) presentan más de un valor distinto de `FACTOR` (`50,173` filas en `RESFIN=1`, más `4` de esas UAs con `7` filas en `RESFIN=2`).
    - **Razón `max/min` (2021):** mediana **`1.0448`**, p95 **`1.1780`**, máximo **`1.9566`**.
    - **Origen por módulo en 2021** (`MODULO_ORIGEN` no existe en 2014–2024; inferido por columnas pobladas): los conflictos ocurren entre filas de módulos sin variables agrícolas/hogar (`Otro_modulo`, ej. Cap. 400 pecuario o carátula, mediana `84.145`) y filas de módulos agrícolas/hogar (`Cap200_cultivo`, `Cap1100`, `Cap100_parcela`, mediana `76.715`). Ejemplo real: `CCDD=03, CONGLOMERADO=14564, NSELUA=00017, UA=3` tiene `FACTOR=65.5929` en `Otro_modulo` y `66.8857` en `Cap200/Cap100/Cap1100`.
    - **Nota adicional 2023–2025:** Aunque no hay conflictos intra-UA, el mínimo de `FACTOR_PRODUCTOR` cae por debajo de `1.0` (`2.63e-7` en 2023, `7.75e-6` en 2024, `6.53e-6` en 2025), atípico para factores de expansión poblacional.

---

#### Chequeo 13 — Cascada de filas (`6,288,812` → `1,267,692`) y caracterización de las `429,296` filas eliminadas por `P219`

**HECHO** ([t3_check13_cascada_filas_por_anio.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/t3_check13_cascada_filas_por_anio.csv), [t3_check13_caracterizacion_p219_invalido.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/t3_check13_caracterizacion_p219_invalido.csv), [t3_check13_top_cultivos_p219_invalido.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/t3_check13_top_cultivos_p219_invalido.csv)):

| Año | Paso 0: Crudo | Excl. 2014 | Excl. `RESFIN!=1` | Excl. `P204_TIPO∉{1,2,3}` (otros módulos) | Paso 3: Cultivos `1,2,3` | Excl. `P219` inválido (`CAP200A`) | Excl. sin venta | **Final Parquet** (`dataset_modelo`) |
| :---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 2014 | 196,962 | 196,962 | — | — | — | — | — | — |
| 2015 | 251,795 | 0 | 1,398 | 146,189 | 104,208 | 0 | 0 | **104,208** |
| 2016 | 281,677 | 0 | 1,081 | 156,996 | 123,600 | 0 | 0 | **123,600** |
| 2017 | 284,751 | 0 | 1,082 | 156,598 | 127,071 | 0 | 0 | **127,071** |
| 2018 | 368,718 | 0 | 470 | 201,470 | 166,778 | 42,178 | 0 | **124,600** |
| 2019 | 366,615 | 0 | 102 | 200,956 | 165,557 | 42,881 | 0 | **122,676** |
| 2021 | 374,116 | 0 | 91 | 208,447 | 165,578 | 43,344 | 0 | **122,234** |
| 2022 | 291,667 | 0 | 16 | 149,696 | 141,955 | 36,346 | 0 | **105,609** |
| 2023 | 582,748 | 0 | 1,014 | 413,612 | 168,122 | 54,849 | 0 | **113,273** |
| 2024 | 844,549 | 0 | 2,277 | 585,463 | 256,809 | 91,109 | 0 | **165,700** |
| 2025 | 2,445,214 | 0 | 2,151 | 2,165,753 | 277,310 | 118,589 | 0 | **158,721** |
| **TOTAL** | **6,288,812** | **196,962** | **9,682** | **4,385,180** | **1,696,988** | **429,296** | **0** | **1,267,692** |

*Conciliación exacta verificada contra `ENA_2015_2025.duckdb` (`6,091,850` filas) y `dataset_modelo_2015_2025.parquet` (`1,267,692` filas): `0` discrepancias.*

- **Caracterización exacta de las `429,296` filas eliminadas por `P219` inválido (HECHO):**
  - **`100.00%` (`429,296 / 429,296`)** tienen `P219_EQUIV_KG IS NULL`, `P204_TIPO = 3`, `P218A/B` (módulo de pastos por corte/pastoreo) poblado, y **`0`** filas con `P208`, `P212`, `P217`, `P219_CANT_1`, `P220_1_*`, `P207_FIN_ANIO > ANIO` o `P216_3=1`.
  - En 2025, **`100.00%` (`118,589 / 118,589`)** provienen de **`MODULO_ORIGEN = CAP200A`** (la tabla hija de detalle por corte/pastoreo de pastos cultivados, introducida en 2018). Top cultivos: `ALFALFA` (`201,508`), `RYE GRASS` (`70,583`), `TREBOL` (`34,097`), `PASTO KIKUYO` (`18,417`), `PASTO DACTYLIS` (`13,796`), `PASTO BRIZANTA` (`12,378`).
  - **INTERPRETACIÓN:** NO son cultivos "no cosechados aún" ni pérdidas por calidad de datos; son registros hijos por corte de pastos cuya fila consolidada de cosecha y venta ya está incluida en `CAP200AB`. El filtro de `P219_EQUIV_KG` funcionó accidentalmente como separador perfecto entre `CAP200AB` y `CAP200A`.

---

#### Chequeo 14 — Unidad de análisis (cultivos por UA y productores únicos por año)

**HECHO** ([t3_check14_unidad_analisis.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/t3_check14_unidad_analisis.csv)):

| Año | UAs únicas raw (`RESFIN=1`) | Productores únicos en modelo | Filas cultivo en modelo | Media cultivos/UA | Mediana | p75 | p95 | Máx. cultivos/UA | UAs con 1 cultivo | UAs con ≥5 cultivos |
| :---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 2015 | 28,922 | 25,351 | 104,208 | 4.111 | 3 | 5 | 10 | 69 | 4,730 | 8,281 |
| 2016 | 29,528 | 26,590 | 123,600 | 4.648 | 4 | 6 | 12 | 47 | 3,719 | 10,596 |
| 2017 | 29,560 | 26,419 | 127,071 | 4.810 | 4 | 6 | 12 | 60 | 3,394 | 10,810 |
| 2018 | 29,602 | 26,255 | 124,600 | 4.746 | 4 | 6 | 12 | 205 | 3,685 | 10,620 |
| 2019 | 29,540 | 26,360 | 122,676 | 4.654 | 4 | 6 | 12 | 100 | 3,889 | 10,516 |
| 2021 | 68,841* | 25,591 | 122,234 | 4.776 | 4 | 6 | 12 | 59 | 3,400 | 10,563 |
| 2022 | 30,289 | 27,178 | 105,609 | 3.886 | 3 | 5 | 10 | 62 | 5,609 | 8,303 |
| 2023 | 30,526 | 26,851 | 113,273 | 4.219 | 3 | 6 | 10 | 45 | 4,652 | 9,537 |
| 2024 | 40,700 | 35,180 | 165,700 | 4.710 | 4 | 6 | 12 | 78 | 5,073 | 14,327 |
| 2025 | 41,577 | 35,687 | 158,721 | 4.448 | 4 | 6 | 11 | 58 | 5,611 | 13,508 |

**INTERPRETACIÓN:** Cada UA aporta en promedio `3.9–4.8` filas-cultivo (hasta `205`), lo que induce fuerte correlación intra-UA (las variables de productor se repiten ~4.5 veces por UA) y obliga a agrupar por `LLAVE_UA` / `NSEGM` en validación e inferencia.

---

#### Chequeo 15 — Temporalidad de cada predictora (según cuestionario literal)

**HECHO (clasificación basada en el periodo de referencia literal de `01_CUESTIONARIO_ENA_2025.pdf` y `02_CUESTIONARIO_EMPRESA_2025.pdf`):**

- **PRE-SIEMBRA / ESTRUCTURAL (disponible antes de decidir la campaña o invariante):**
  - `P101` (experiencia acumulada independiente, p. 2), `P103`/`P102` (dotación de parcelas actuales/últimos 12m, p. 2), `P104_ENT`/`P104_SUP_ha` (superficie total UA actualmente/últimos 12m, p. 2), `P111_1` (tenencia de parcela, pp. 2/5), `P204_TIPO` (tipo agronómico del cultivo — *con salvedad de selección muestral por haber cosechado*, p. 6), `P208` (conducción espacial al instalar el cultivo, p. 6), `P214` (*"PARA LA SIEMBRA DE ... UTILIZÓ SEMILLA"*, p. 6), `P301A_3` (práctica habitual como productor independiente, p. 12), `P801` (membresía vigente en asociación/cooperativa, p. 25), `P1103` (sexo, p. 29), `P1104_A` (edad, p. 29), `P1105` (educación, p. 29), `P1106` (lengua materna en niñez, p. 29), `REGION`, `CCDD`, `CODIGO`.
  - *Mixtas de ventana larga (3 años previos, predominantemente pre-siembra pero traslapan últimos 12m):* `P701` (*"EN LOS ÚLTIMOS 3 AÑOS"*, p. 22), `P704` (*"EN LOS ÚLTIMOS 3 AÑOS"*, p. 23).
- **DURANTE EL CICLO (decisiones y recursos aplicados durante la campaña de los últimos 12 meses):**
  - `P212` (procedencia del agua para regar el cultivo, p. 6), `P213` (sistema de riego utilizado, p. 6), `P236` (uso de abono últimos 12m por cultivo, p. 11), `P238` (uso de fertilizantes últimos 12m por cultivo, p. 11), `P240` (uso de plaguicidas últimos 12m por cultivo, p. 11), `P1206` (uso de maquinaria/equipo últimos 12m, p. 31), `P901` (solicitud de crédito últimos 12m, p. 27), `P905` (seguro agropecuario últimos 12m, p. 27).
- **POST-COSECHA / SIMULTÁNEA A LA VENTA (alto riesgo de fuga/endogeneidad ex-post):**
  - `P217_SUP_ha` (*"¿CUÁL FUE LA SUPERFICIE COSECHADA?"*, p. 6 — post-cosecha), `P219_EQUIV_KG` y `PRODUCCION_KG` (*"PRODUCCIÓN TOTAL ... QUE COSECHÓ/COSECHARÁ"*, p. 7 — post-cosecha), `P707_1` (*"EN LOS ÚLTIMOS 12 MESES ... UTILIZÓ INFORMACIÓN: Precio de venta"*, p. 24 — simultánea a la venta), `P1001A_TOTAL` (*"DURANTE LOS ÚLTIMOS 12 MESES ... TOTAL DE GASTOS EN ACTIVIDADES AGRÍCOLAS"*, p. 28 — contemporánea/acumula jornales de cosecha y elaboración de derivados).
- **NO PREDICTORAS (Metadatos / Diseño / Índice / Objetivo):** `ORIENTACION_MERCADO` (objetivo Y), `ESTRATO` (diseño muestral), `ANIO` (índice temporal).

---

#### Chequeo 16 — Edad (`P1104_A`) en `14`, `15–97` y `98–105`

**HECHO** ([t3_check16_edad_p1104a_raw.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/t3_check16_edad_p1104a_raw.csv), [t3_check16_edad_p1104a_modelo.csv](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/salidas/t3_check16_edad_p1104a_modelo.csv)):

| Ámbito (2015–2025 acumulado) | `< 14` | `= 14` | `15–97` | `98–105` | `> 105` | Min / Máx observados |
| :--- | ---: | ---: | ---: | ---: | ---: | :---: |
| **Crudo Cap. 1100 — Titulares (`P1102 = 1`)** (2015–2025) | **0** | **0** | **304,027** | **177** | **0** | 15 / 100 (`2024`: 100; `2015,2021,2022`: 99) |
| **Crudo Cap. 1100 — Titulares (`P1102 = 1`)** (2014 info.) | 0 | 0 | 26,158 | 19 | 0 | 15 / 99 |
| **Crudo Cap. 1100 — Otros miembros (`P1102 != 1`)** (2015–2025) | 192,851 | 18,658 | 424,785 | 295 | 0 | 1 / 99 |
| **Parquet modelo (`dataset_modelo_2015_2025.parquet`)** | **0** | **0** | **1,232,961** | **0** | **0** | 15 / 97 (NA: `34,731`: empresas + `177` titulares 98–100 anulados por `R/02`) |

**Desglose anual de titulares (`P1102=1`) en `98–105`:** 2014: `19`; 2015: `44`; 2016: `11`; 2017: `17`; 2018: `12`; 2019: `18`; 2021: `21`; 2022: `18`; 2023: `9`; 2024: `12`; 2025: `14`.  
**INTERPRETACIÓN:** En titulares (`P1102=1`) **no existe ningún productor de 14 años** (`0` en toda la serie); el filtro `BETWEEN 15 AND 97` de `R/02` elimina únicamente `177` productores titulares de 98–100 años (`0.06%`), donde conviene distinguir `98`/`100` (edades reales) de eventual centinela `99` en 2014/2015/2021/2022.

---

## 4. Tabla Final Exhaustiva por Variable (32 del Estudio + Adicionales y Auxiliares)

| Variable | Existe en qué años (datos no nulos) | Nivel (UA / parcela / cultivo) | Temporalidad | Cambios entre años | Problemas detectados | Evidencia (archivo / página / salida) | Sugerencia preliminar (**INTERPRETACIÓN**) |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **ORIENTACION_MERCADO** (`P220_1`, `P220_1_CANT_1`, `P220_1_VAL`) | Derivada 2014–2025 (`P220_1` solo 2014; `CANT_1`/`VAL` 2015–2025) | Cultivo (`CAP200AB`) | Post-cosecha / Simultánea a venta (Y) | 2014: flag binario `P220_1`; 2015–2025: `CANT_1`/`VAL`; Empresas tienen además `P220_3B` (semilla venta) | 127 filas de empresas con venta exclusiva de semilla (`P220_3B`) quedan como `0`; 2 filas 2016 con solo `CANT_2>0` | `01_CUESTIONARIO_ENA_2025.pdf` p.7; `02_CUESTIONARIO_EMPRESA_2025.pdf` p.7; `t3_check01_objetivo_por_anio.csv` | Mantener foco 2015–2025; evaluar incluir `P220_3B_VAL>0` y `P220_1_CANT_2>0` en la definición de Y. |
| **P104_ENT** | 2023–2025 (`P104_SUP_1` 2015–17,19,21–22; `P1202_ENT` 2015–22; `P104_SUP_ha` 2016–17,19,21–25) | Productor (UA) | Pre-siembra / Estructural | Cambia nombre de col., periodo ("12m"→"actualmente"), ámbito (distrito PN vs depto Empresa) y marco (`CONGLOMERADO`→`NSEGM`) | Salto med. `1.70→3.60 ha` en 2022→2023 por marco de áreas `NSEGM` (no por conversión); `P104_ENT` crudo mezcla ha, m² y topos | `01_CUESTIONARIO_ENA_2025.pdf` p.2; `02_CUESTIONARIO_EMPRESA_2025.pdf` p.2; `t3_check02_superficie_salto_2022_2023.csv` | Usar siempre versión convertida en ha (`P104_SUP_ha`), nunca `P104_ENT` cruda; modelar/reportar quiebre de marco 2023. |
| **P217_SUP_ha** | 2016–17, 2019, 2021–25 (reconstruible 2015 y 2018 vía `P217_SUP_1/2 * EQUIV_UA`) | Cultivo (`CAP200AB`) | Post-cosecha | Ausente oficial en 2015 y 2018; duplica mediana en 2023 (`0.10→0.20 ha`) por marco `NSEGM` | Micro-superficies `<0.0001 ha` en 2018 en crudo INEI; post-cosecha (fuga en modelo ex-ante) | `01_CUESTIONARIO_ENA_2025.pdf` pp.6–7; `t3_check02_superficie_salto_2022_2023.csv` | Reconstruir 2015 y 2018 con `EQUIV_UA`; excluir de modelos ex-ante; anular `<1 m²`. |
| **P219_EQUIV_KG** | 2015–2025 (ausente 2014) | Cultivo (`CAP200AB`) | Post-cosecha | Semántica estable, pero mal documentada en diccionario del estudio | **NO es producción**, es peso unitario en kg/UM; `8,416` casos `>1,000 kg` (`CORTES` hasta `1.7M kg`); mezcla "cosechó/cosechará" | `01_CUESTIONARIO_ENA_2025.pdf` p.7; `t3_check03_p219_unidades_equiv.csv`; `t3_check03_p219_distribucion_anio.csv` | Prohibir su uso como proxy de producción; usar `PRODUCCION_KG` (solo en modelos ex-post) con auditoría de rendimientos extremos. |
| **P103** | 2014–2017, 2019, 2021–2025 (ausente 2018) | Productor (UA) | Pre-siembra / Estructural | **Cambio radical en 2023:** 2014–22 = parcelas trabajadas (2018 en `P1201`); 2023–25 = parcelas en segmento muestral (total pasó a `P102`) | Usar `P103` cruda mezcla conceptos distintos (mediana cae de `2` a `1` en 2023) | `01_CUESTIONARIO_ENA_2025.pdf` p.2; `inventario_variable_anio.csv` líneas 46–56 | Homologar obligatoriamente (`P103` 2015–17,19,21–22 + `P1201` 2018 + `P102` 2023–25); documentar diferencia distrito vs departamento en Empresas. |
| **P111_1** | 2023–2025 (`P110_1` 2014–2022; `P1215A_1` 2018–19, 2022) | Parcela (`CAP100A_03`/`B_02`) | Pre-siembra / Estructural | Renumerada `P110_1`→`P111_1`; llave parcela `P105_N`→`P105` | `P105` falta en `84.9%` de `CAP200AB` en 2023 (`96,179` filas); agregar por `MAX` a nivel UA cambia ~8–12% de cultivos | `01_CUESTIONARIO_ENA_2025.pdf` pp.2,5; `t3_check06_p111_1_tenencia_llave_parcela.csv`; `t3_check06_p105_por_subtabla.csv` | Usar unión exacta por parcela donde exista `P105/P105_N` (99.6–100% salvo 2023) con fallback UA en 2023, o redefinir explícitamente como "UA tiene al menos 1 parcela propia". |
| **P204_TIPO** | 2014–2025 | Cultivo (`CAP200AB` + `CAP200A`) | Pre-siembra (con selección post-cosecha) | Categorías `1,2,3` estables; desde 2018 `TIPO=3` se infla en crudo por subtabla `CAP200A` de pastos | Etiqueta errónea en `diccionario_variables_elegidas` (cod. 3 es *Permanente continua*, no solo pasto); sin filtrar `CAP200A` duplica pastos | `01_CUESTIONARIO_ENA_2025.pdf` p.6; `t3_check13_caracterizacion_p219_invalido.csv` | Corregir etiqueta oficial; filtrar siempre `CAP200A` (filas sin `P208`/`P212`/`P219`). |
| **P208** | 2014–2025 | Cultivo (`CAP200AB`) | Pre-siembra / Siembra | Categorías `1..4` estables (5 casos cod. `9` en 2014) | **Error grave de descripción en diccionario del estudio:** se etiquetó como riego/secano cuando es conducción espacial (Homogéneo/Asociado/Disperso/Vergel) | `01_CUESTIONARIO_ENA_2025.pdf` p.6; `inventario_variable_anio.csv` líneas 79–89 | Conservar como predictora ex-ante con su definición correcta (conducción espacial). |
| **P212** | 2014–2025 | Cultivo (`CAP200AB`) | Durante el ciclo | Categorías `1..7` estables (5 casos cod. `9` en 2014) | Excluida innecesariamente en `R/02`: **0% NA** en `CAP200AB` válido y **no repite `P208`**; es la variable real de secano vs. riego | `01_CUESTIONARIO_ENA_2025.pdf` p.6; `t3_check04_riego_resumen_secano_na.csv` | **Reincorporar** como predictora clave (riego vs. secano + fuente de agua). |
| **P213** | 2014–2025 | Cultivo (`CAP200AB`) | Durante el ciclo | Categorías `1..8` estables (5 casos cod. `9` en 2014) | NA estructural en **100.00%** de secano (`P212=1`) por salto literal *"Pase a 214"* | `01_CUESTIONARIO_ENA_2025.pdf` p.6; `t3_check04_riego_resumen_secano_na.csv` | Recodificar NA cuando `P212=1` como categoría `0 = Secano (sin riego)` y reevaluar inclusión. |
| **P214** | 2014–2025 | Cultivo (`CAP200AB`) | Pre-siembra / Siembra | Estable (`1=Certificada`, `2=No certificada`; 2 casos cod. `9` en 2014) | Filtro estricto: solo aplica a `P204_TIPO=1` (transitorios); NA estructural en permanentes (`6` excepciones en 2022, `2` en 2025) | `01_CUESTIONARIO_ENA_2025.pdf` p.6; `t3_check07_p236_p238_p240_p214.csv` | Mantener recodificación `0 = No aplica (cultivo permanente)` para `P204_TIPO in (2,3)`. |
| **P236** | 2014–2025 | Cultivo-UA (`CAP200E`) | Durante el ciclo (12m) | Estable (`1=Sí`, `2=No`; 1 caso cod. `9` en 2014) | Reside en módulo separado `CAP200E` (en 2025 `0` filas en `CAP200AB`); requiere unión por `P204_COD == P234_COD` (match 100%) | `01_CUESTIONARIO_ENA_2025.pdf` p.11; `t3_check07_p236_p238_p240_p214.csv` | Mantener unión exacta por `P234_COD` (nunca agregar a nivel UA pues varía en ~48% de UAs multicultivo). |
| **P238** | 2014–2025 | Cultivo-UA (`CAP200E`) | Durante el ciclo (12m) | Estable (`1=Sí`, `2=No`; 1 caso cod. `9` en 2014 y 2016) | Igual que `P236`: requiere unión por `P234_COD` | `01_CUESTIONARIO_ENA_2025.pdf` p.11; `t3_check07_p236_p238_p240_p214.csv` | Mantener unión exacta por `P234_COD`. |
| **P240** | 2014–2025 | Cultivo-UA (`CAP200E`) | Durante el ciclo (12m) | Estable (`1=Sí`, `2=No`; 1 caso cod. `9` en 2014 y 2016) | Igual que `P236`: requiere unión por `P234_COD` | `01_CUESTIONARIO_ENA_2025.pdf` p.11; `t3_check07_p236_p238_p240_p214.csv` | Mantener unión exacta por `P234_COD`. |
| **P301A_3** | 2014–2025 | Productor (UA) (`CAP300AB`) | Pre-siembra (práctica habitual) | Redacción ligeramente ajustada ("aplica"→"realiza como productor independiente") | Sin huecos de años; ligera exclusión de pecuarios puros sin superficie agrícola | `01_CUESTIONARIO_ENA_2025.pdf` p.12; `inventario_variable_anio.csv` líneas 156–166 | Mantener como predictora ex-ante estable. |
| **P1206** | **Solo 2023–2025** (`0` filas 2014–2022) | Productor (UA) (`CAP1000` en 2025; Secc. 1200B) | Durante el ciclo (12m) | Ausente en 2014–2022 (`P1227` en SPSS tiene 1 año no verificado; `P1206_SUP_1`/`P1206A` 2015–22 eran otro tema) | **70% de los años (2015–2022) con 100% NA** | `01_CUESTIONARIO_ENA_2025.pdf` p.31; `Diccionario_Datos_18_Cap1000.pdf` p.6; `t3_check05_p1206_maquinaria.csv` | **Excluir** de modelos multianuales 2015–2025 (solo viable para subanálisis 2023–2025). |
| **P701** | 2014–2025 | Productor (UA) (`CAP700`) | Pre-siembra / Mixta (3 años) | "(Mínimo 4 horas)" aparece en `P701` en 2025 (en SPSS 2014–24 figuraba en `P704`) | Cobertura completa 2014–2025 (`1/2`) | `01_CUESTIONARIO_ENA_2025.pdf` p.22; `inventario_variable_anio.csv` líneas 178–188 | Mantener; documentar ajuste menor de umbral de 4 horas. |
| **P704** | 2014–2025 | Productor (UA) (`CAP700`) | Pre-siembra / Mixta (3 años) | "(Mínimo 4 horas)" retirado de `P704` en cuestionario 2025 | Cobertura completa 2014–2025 (`1/2`) | `01_CUESTIONARIO_ENA_2025.pdf` p.23; `inventario_variable_anio.csv` líneas 189–199 | Mantener; documentar cambio de nota de 4 horas. |
| **P707_1** | 2014–2025 | Productor (UA) (`CAP700`) | **Simultánea a la venta (12m)** | Estable (`1/2`); `% Sí` sube de 18% (2014) a 56–60% (2018–2025) | Alto riesgo de causalidad inversa/simultaneidad con `ORIENTACION_MERCADO` | `01_CUESTIONARIO_ENA_2025.pdf` p.24; `inventario_variable_anio.csv` líneas 200–210 | Excluir del modelo Ex-Ante; mantener solo en modelo contemporáneo con advertencia de endogeneidad. |
| **P801** | 2014–2025 | Productor (UA) (`CAP800`) | Pre-siembra / Estructural | Estable (`1/2`) | Cobertura completa 2014–2025 | `01_CUESTIONARIO_ENA_2025.pdf` p.25; `inventario_variable_anio.csv` líneas 211–221 | Mantener como predictora ex-ante. |
| **P901** | 2014–2019, 2022–2025 (**ausente 2021**) | Productor (UA) (`CAP900`) | Durante el ciclo (12m) | Estable (`1/2`), pero **100% NA en 2021** | Hueco estructural completo en 2021 (`0` registros) | `01_CUESTIONARIO_ENA_2025.pdf` p.27; `t3_check09_huecos.csv` | Mantener con manejo nativo de NA / categoría faltante para 2021; reportar limitación. |
| **P905** | 2014–2019, 2022–2025 (**ausente 2021**) | Productor (UA) (`CAP900`) | Durante el ciclo (12m) | Estable (`1/2`), pero **100% NA en 2021** | Hueco estructural completo en 2021 (`0` registros); baja prevalencia (`~1–2% Sí`) | `01_CUESTIONARIO_ENA_2025.pdf` p.27; `t3_check09_huecos.csv` | Mantener con manejo nativo de NA para 2021. |
| **P1001A_TOTAL** | 2015–2025 (ausente 2014) | Productor (UA) (`CAP1000`) | Durante el ciclo / Post-cosecha (12m) | Sub-ítems `2` y `6` se desdoblan en 2A/2B y 6A/6B/6C; montos nominales en S/ | Salto nominal `S/ 796→1,223→1,600` (inflación + marco `NSEGM` + regreso empresas); incluye gastos de cosecha y derivados; **no** incluye insumos de Cap. 200E | `01_CUESTIONARIO_ENA_2025.pdf` p.28; `inventario_variable_anio.csv` líneas 244–254 | Deflactar por IPC; excluir de modelo Ex-Ante; documentar que excluye insumos de Cap. 200E. |
| **P1103** | 2014–2025 (solo PN) | Persona hogar (`CAP1100`; titular `P1102=1`) | Pre-siembra / Estructural | Estable (`1=Hombre`, `2=Mujer`) | **100% NA en Empresas (`CODIGO=2`)**; sin filtro `P1102=1` mezcla cónyuges/hijos | `01_CUESTIONARIO_ENA_2025.pdf` p.29; `02_CUESTIONARIO_EMPRESA_2025.pdf` p.26; `t3_check10_codigo_empresas_raw.csv` | Filtrar siempre `P1102=1` y codificar `0=No aplica (Empresa)` para `CODIGO=2`. |
| **P1104_A** | 2014–2025 (solo PN) | Persona hogar (`CAP1100`; titular `P1102=1`) | Pre-siembra / Estructural | Estable (años cumplidos) | **100% NA en Empresas**; `0` titulares con edad 14; `177` titulares en `98–100` (posible centinela `99` en 2014/15/21/22) | `01_CUESTIONARIO_ENA_2025.pdf` p.29; `t3_check16_edad_p1104a_raw.csv` | Filtrar `P1102=1`; mantener NA en Empresas; revisar si excluir solo `99` o `>97`. |
| **P1105** | 2014–2025 (solo PN) | Persona hogar >=3 años (`CAP1100`; `P1102=1`) | Pre-siembra / Estructural | Categorías `1..10` 100% estables (46 casos `99` en 2014, 1 en 2021) | **100% NA en Empresas**; requiere filtro `P1102=1` y limpiar cod. `99` | `01_CUESTIONARIO_ENA_2025.pdf` p.29; `t3_check08_p1105_p1106_categorias.csv` | Filtrar `P1102=1`, limpiar `99` y codificar `0=No aplica (Empresa)`. |
| **P1106** | 2014–2019, 2022–2025 (**ausente 2021**, solo PN) | Persona hogar >=3 años (`CAP1100`; `P1102=1`) | Pre-siembra / Estructural | Categorías `1..7` estables (cod. `9` residual en 2014–15); **100% NA en 2021** | Hueco total 2021; 100% NA en Empresas; caída brusca de cod. `3` (otra lengua nativa) en 2023–25 (`930→137`) | `01_CUESTIONARIO_ENA_2025.pdf` p.29; `t3_check08_p1105_p1106_categorias.csv`; `t3_check09_huecos.csv` | Filtrar `P1102=1`, codificar `0=Empresa`, NA en 2021 y limpiar `9`. |
| **P101** | 2014–2017, 2019, 2022–2025 (**ausente 2018 y 2021**) | Productor (UA) (`CAP100A_01`) | Pre-siembra / Estructural | Estable, pero **100% NA en 2018 y 2021** | Huecos totales 2018 y 2021; NA estructural en empresas jurídicas (`P101A in 2..8`, sí existe en `P101A=1`) | `01_CUESTIONARIO_ENA_2025.pdf` p.2; `02_CUESTIONARIO_EMPRESA_2025.pdf` p.2; `t3_check09_huecos.csv` | Mantener con NA nativo en 2018/2021 y en empresas jurídicas (y limpiar `P101 > P1104_A`). |
| **REGION** | 2014–2025 | Llave / Geografía | Pre-siembra / Estructural | Estable (`1=Costa`, `2=Sierra`, `3=Selva`) | `421` NA en 2014, `428` en 2016, `494` en 2017 (filas con `CODIGO=NA`, fuera de `CAP200AB` válido); `0%` NA en modelo | `Diccionario_Datos_01_Cap100A.pdf` p.3; `t3_check10_codigo_empresas_raw.csv` | Mantener como predictora geográfica limpia. |
| **ESTRATO** | 2014–2019 (solo `COD=2`), 2023–2025 (solo `COD=1`); **ausente 2021–2022** | Diseño muestral | Diseño muestral (NO predictora) | **4 esquemas incompatibles:** `1..4` solo Empresas (14–19) → NA (21–22) → 5,240 códs (23) → `0,1,2` (24) → 4,322 códs (25) | Completamente heterogénea entre años y vacía en empresas 2024–2025 | `Diccionario_Datos_01_Cap100A.pdf` p.3; `t3_check11_estrato_por_codigo.csv`; `t3_check11_estrato_valores_anio.csv` | **Prohibir como predictora X**; conservar solo como metadato muestral específico por año. |
| **CCDD** | 2014–2025 (pero NULL en `CAP200AB` Empresas 2024–2025) | Llave / Geografía | Pre-siembra / Estructural | Códigos `01..25` estables | **`100%` NA en `CAP200AB` de Empresas 2024–2025 (`4,372` y `4,297` filas)**, pero **100.00% recuperable sin ambigüedad desde `USOSTIERRA`** | `t3_check10_empresas_2024_2025_ccdd_detalle.csv`; script `05_verificar_detalles_finales.R` | Evaluar recuperar `CCDD` de Empresas 2024–2025 desde `USOSTIERRA` vía `(ANIO, NSEGM, ID_PROD, UA)` en futura iteración del pipeline. |
| **ANIO** | 2014–2019, 2021–2025 (**sin 2020**) | Índice temporal | Índice temporal (NO X) | Ausencia de 2020 | 2014 incompatible en variables monetarias/físicas clave | `inventario_variable_anio.csv` | Usar solo para partición Out-of-Time y análisis de estabilidad; nunca como predictora. |
| **CODIGO** *(adicional)* | 2014–2025 (`CODIGO=2` ausente 2021–2023) | Marco muestral / UA | Pre-siembra / Marco muestral | `1=PN`, `2=Empresa` estable; `CODIGO=2` desaparece en 2021–2023 y regresa en 2024–2025 | Quiebre de composición muestral (0 empresas en 2021–2023 vs ~1,500–3,373 UAs en resto); `72,282` NA en Cap1100 de 2014 | `Diccionario_Datos_01_Cap100A.pdf` p.3; `t3_check10_codigo_empresas_raw.csv` | Mantener como estratificador clave y reportar métricas por separado para `CODIGO=1` vs `CODIGO=2`. |
| **RESFIN** *(adicional)* | 2014–2025 | Entrevista / Carátula | Metadato de entrevista | Códigos `1=Completa`, `2=Incompleta`, `3..7` en Carátula | `9,682` filas no completas en 2015–2025 | `01_CUESTIONARIO_ENA_2025.pdf` p.1; `t3_check13_cascada_filas_por_anio.csv` | Mantener filtro `RESFIN = 1`. |
| **NSEGM** *(adicional)* | **2023–2025** | UPM / Diseño muestral | Diseño muestral | Reemplaza a `CONGLOMERADO` desde 2023 (marco de áreas) | Cambio de marco UPM 2022→2023 genera salto en tamaño de finca (`P104`) | `Diccionario_Datos_01_Cap100A.pdf` p.3; `t3_check11_diseno_muestral_cobertura.csv` | Usar como conglomerado/UPM para bootstrap y varianza compleja (coalesce con `CONGLOMERADO`). |
| **CONGLOMERADO** *(adicional)* | **2014–2022** | UPM / Diseño muestral | Diseño muestral | Reemplazada por `NSEGM` en 2023; ausente en CSV 2025 | No existe en 2023–2025 | `t3_check11_diseno_muestral_cobertura.csv` | Coalesce con `NSEGM` como llave UPM 2014–2022. |
| **CONGLOME** *(adicional)* | **Solo 2014** (`3,171` filas) | UPM / Diseño muestral | Diseño muestral | Solo presente en 2014 (`0` filas 2015–2025) | Irrelevante para serie 2015–2025 (`421` filas de 2014 la tienen sin `CONGLOMERADO`) | `t3_check11_conglome_no_vacio.csv` | Ignorar en serie 2015–2025. |
| **NSELUA** *(adicional)* | **2014–2022** | Llave UA | Diseño muestral | Reemplazada por `ID_PROD` en 2023; ausente en CSV 2025 | En 2021 hay `40,855` UAs extra sin módulos agrícolas/hogar | `t3_check11_diseno_muestral_cobertura.csv`; script `05b` | Coalesce con `ID_PROD` para llave relacional de UA. |
| **ID_PROD** *(adicional)* | **2023–2025** | Llave UA | Diseño muestral | Reemplaza a `NSELUA` desde 2023 | Necesaria en llave UA junto a `NSEGM` y `UA` | `Diccionario_Datos_01_Cap100A.pdf` p.3; `t3_check11_diseno_muestral_cobertura.csv` | Conservar en llave relacional de UA. |
| **UA** *(adicional)* | 2014–2025 | Llave UA | Diseño muestral | Presente en toda la serie | En 2021 `9,520` filas (`6,118` UAs) tienen padding a 4 dígitos (`'0001'`) en vez de 1–2 dígitos (`'1'`) | `t3_check11_diseno_muestral_cobertura.csv`; script `04` (A1) | Normalizar `UA` sin ceros a la izquierda al construir llaves entre módulos (especialmente en 2021). |
| **FACTOR** *(adicional)* | **2014–2022** | Ponderador UA | Diseño muestral | Reemplazada por `FACTOR_PRODUCTOR` en 2023 | **`3,290` UAs con conflicto de `FACTOR` en 2021** (razón max/min hasta `1.957`) entre `Otro_modulo` y módulos agrícolas | `t3_check12_conflictos_factor_resumen_anio.csv`; script `05` | Tomar `FACTOR` específicamente desde filas `CAP200AB` (no `MIN` global sobre todos los módulos) en 2021. |
| **FACTOR_PRODUCTOR** *(adicional)* | **2023–2025** | Ponderador UA | Diseño muestral | Reemplaza a `FACTOR` desde 2023; `NULL` en `USOSTIERRA` | `0` conflictos intra-UA en 2023–2025, pero contiene **valores `< 1.0`** (mín. `2.63e-7` en 2023, `6.53e-6` en 2025) y cambio de correlación con `P104` | `Diccionario_Datos_01_Cap100A.pdf` p.3; script `05b`; `t3_check02_descomposicion_salto_2022_2023.csv` | Auditar con INEI el origen de factores `< 1` y el cambio de calibración 2023–2025; usar para métricas poblacionales con cautela. |
| **FACTOR_SUPERFICIE** *(adicional)* | **2023–2025** | Ponderador lote (`USOSTIERRA`) | Diseño muestral | Nuevo en 2023–2025 (solo `USOSTIERRA` en 2025: `424,338` filas) | No aplica a `CAP200AB` (pondera superficie/lotes, no productores) | `Diccionario_Datos_01_Cap100A.pdf` p.11; script `05b` | No confundir ni mezclar con `FACTOR_PRODUCTOR`. |
| **MODULO_ORIGEN** *(adicional)* | **Solo 2025** | Metadato fila | Metadato consolidación | Solo existe en `ENA_2025_consolidado.csv` (30 módulos) | Ausente en `ENA_2014_2024.csv` (obliga a inferir módulo por columnas no nulas en 2014–2024) | `inventario_variable_anio.csv` líneas 475–485 | Usar para auditar 2025 y como referencia para filtrar `CAP200AB` vs `CAP200A`. |
| **Auxiliares superficie (`P104_DEC`, `P104_SUP_1/2`, `P104_UM/COD/O`, `P104_EQUIV_1/2`, `P104_SUP_ha`, `P1202_*`, `P105*`)** | Variable según año (`P104_SUP_1/2` 15–17,19,21–22; `P1202_*` 15–22; `P104_ENT/DEC` 23–25; `P105_N` 14–22; `P105` 23–25) | Productor (UA) / Parcela (`P105*`) | Pre-siembra / Estructural | Múltiples renombres entre 2015–2018–2023 | `P104_DEC` y `P217_SUP_2` en milésimas (`/1000`), `P104_EQUIV_2` en diezmilésimas (`/10000`); `P105` falta en 84.9% de `CAP200AB` 2023 | `01_CUESTIONARIO_ENA_2025.pdf` p.2; `inventario_variable_anio.csv`; `t3_check02_p104_unidades_por_anio.csv` | Mantener estrictamente la fórmula verificada y nunca mezclar enteros sin equivalencia. |
| **Auxiliares cosecha/producción/venta (`P217_SUP_1/2`, `P219_CANT_1/2`, `P219_UM/COD`, `P220_*`, `P204_COD`, `P234_COD`, `P102`, `P1102`, `P1000_TOTAL`)** | `P217_1/2`, `P219_CANT_1/2`, `P219_UM`, `P220_1_CANT_1/VAL`, `P1000_TOTAL`: 2015–2025; `P204_COD`, `P234_COD`, `P1102`: 2014–2025; `P102`: 2023–2025 | Cultivo / UA / Persona | Mixta (ver variable principal) | `P220_1..7` solo 2014; `P220_1_PRE_KG` desde 2018; `P220_11/12` desde 2024 | Centinelas `99,999,999` en `P219_CANT_1` (2019) y `999` en `P219_CANT_2` (2015,17,19); `P1000_TOTAL` mezcla agrícola + pecuario | `01_CUESTIONARIO_ENA_2025.pdf` pp.6–7,11,28–29; `inventario_variable_anio.csv` | Usar `P219_CANT_1/2` (sin centinelas) para `PRODUCCION_KG`; usar `P1001A_TOTAL` (no `P1000_TOTAL`); usar `P1102=1` y `P234_COD` como llaves obligatorias. |

---

## 5. Lo que NO se pudo verificar y por qué

1. **Texto literal, categorías impresas y saltos de los cuestionarios ENA 2014–2024 — `NO VERIFICADO`:** En el repositorio solo existen los cuestionarios PDF y diccionarios PDF oficiales del año **2025** (`01_CUESTIONARIO_ENA_2025.pdf`, `02_CUESTIONARIO_EMPRESA_2025.pdf`, `diccionarios_2025.zip`). Para 2014–2024 solo se dispone de metadatos SPSS agregados (`resultado_variables_2014-2024.csv`) y datos empíricos por año en `ENA_2014_2024.csv`. Por ello, cambios sutiles de redacción o de instrucciones al entrevistador entre 2014 y 2024 que no alteraron etiquetas SPSS ni rangos de códigos no pudieron comprobarse contra formularios originales.
2. **Separación entre cosecha realizada ("cosechó") vs. estimada ("cosechará") dentro del mismo año de encuesta — `NO VERIFICADO`:** Los archivos crudos (`ENA_2014_2024.csv` y `ENA_2025_consolidado.csv`) no incluyen fecha/mes de entrevista para contrastar contra `P207_FIN_MES`/`P207_FIN_ANIO`, y la pregunta `P216_3` (*"¿Aún le falta superficie por cosechar?"*) desapareció desde 2021.
3. **Año(s) exacto(s) de la columna auxiliar `P1227` (maquinaria) dentro de `ENA_2014_2024.csv` — `NO VERIFICADO`:** Se verificó en `resultado_variables_2014-2024.csv` que `P1227` existe con etiqueta idéntica a `P1206` y `99.21%` faltantes (~30,364 filas, correspondiente a 1 solo año en 2014–2022), pero no se realizó un segundo escaneo completo del CSV de 12.6 GB exclusivo para `P1227` al no formar parte de la lista obligatoria y ser insuficiente de todos modos para cubrir 2015–2022.
4. **Causa metodológica oficial del INEI detrás de `FACTOR_PRODUCTOR < 1` (hasta `2.63e-7`) y del alza de la mediana ponderada de `P104` en 2023–2025 (`1.50` → `2.50–3.00 ha`) — `NO VERIFICADO`:** El repositorio no contiene la Ficha Técnica ni el documento de diseño muestral ENA 2023–2025 del INEI; se verificó empíricamente el fenómeno, pero la fórmula exacta de calibración INEI no está documentada en el proyecto.

---

## 6. Lista de Scripts Creados y Cómo Reproducirlos

Todos los scripts son de **solo lectura** sobre `data/raw/`, `data/processed/` y `docs/`, usan únicamente paquetes ya instalados (`DBI`, `duckdb`, `data.table`, base R), abren DuckDB con `read_only = TRUE` y `memory_limit='3GB'`, y escriben exclusivamente dentro de `diagnosticos/`.

1. [00_explorar_esquemas_y_cuestionarios.R](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/00_explorar_esquemas_y_cuestionarios.R) — Inspección de encabezados crudos, esquema DuckDB/Parquet e inventario documental (`salidas/00_*.csv`).
2. [01_stage_y_inventario_tarea1.R](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/01_stage_y_inventario_tarea1.R) — Streaming de columnas relevantes desde los CSV crudos (incl. descompresión streaming GZIP de 2025) a caché Parquet en `diagnosticos/cache/` y generación de `salidas/inventario_variable_anio.csv` (**Tarea 1**).
3. [02a_extraer_textos_diccionarios.R](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/02a_extraer_textos_diccionarios.R) — Extracción literal de definiciones de los 21 diccionarios PDF 2025 (`diccionarios_y_cuestionarios_2025_unificado.txt`) y metadatos SPSS 2014–2024 (`salidas/02a_extractos_literales_diccionarios.csv`).
4. [02b_armonizacion_cuestionarios_tarea2.R](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/02b_armonizacion_cuestionarios_tarea2.R) — Generación de `salidas/armonizacion_cuestionarios.csv` (**Tarea 2**).
5. [03_chequeos_especificos_tarea3.R](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/03_chequeos_especificos_tarea3.R) — Ejecución de los 16 chequeos obligatorios de **Tarea 3** (`salidas/t3_check01_*.csv` a `salidas/t3_check16_*.csv`).
6. [04_profundizacion_hallazgos.R](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/04_profundizacion_hallazgos.R) — Profundización forense sobre el salto 2022→2023, `ESTRATO`, `P105`, `CCDD` en empresas 2024–2025, `P1227` y outliers > 100,000 kg.
7. [05_verificar_detalles_finales.R](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/05_verificar_detalles_finales.R) y [05b_verificar_factor_y_2021.R](file:///c:/Users/pc/Downloads/data_science/Data_Science_/diagnosticos/05b_verificar_factor_y_2021.R) — Verificación exacta de conflictos de `FACTOR_PRODUCTOR` en DuckDB (`read_only = TRUE`) y raw, recuperación de `CCDD` en empresas vía `USOSTIERRA`, y anomalía de llaves de 2021.

### Comandos de reproducción (PowerShell desde la raíz del proyecto)

```powershell
Rscript diagnosticos/00_explorar_esquemas_y_cuestionarios.R
Rscript diagnosticos/01_stage_y_inventario_tarea1.R
Rscript diagnosticos/02a_extraer_textos_diccionarios.R
Rscript diagnosticos/02b_armonizacion_cuestionarios_tarea2.R
Rscript diagnosticos/03_chequeos_especificos_tarea3.R
Rscript diagnosticos/04_profundizacion_hallazgos.R
Rscript diagnosticos/05_verificar_detalles_finales.R
Rscript diagnosticos/05b_verificar_factor_y_2021.R
```
