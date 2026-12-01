# Matriz de Citas Anotada — Manuscrito IEEE (ENA Perú 2015–2025)

> **Estado:** **COMPLETO — 44 de 44 referencias verificadas (`[1]`–`[44]`: `barrett2008smallholder` hasta `wager2018estimation`)**.  
> **Archivo BibTeX:** [`referencias_ena.bib`](referencias_ena.bib) (44 entradas completas).  
> **Criterio de rigor:** Cada aporte bibliográfico proviene exclusivamente de la verificación web de cada publicación; cada cifra del proyecto está auditada directamente contra `R/00`–`R/08` y `results/` (base limpia exacta: `1,267,692` cultivos cosechados en `281,462` UA-año / `254,896` UA únicas; Test 2025: `158,721` registros, `35,687` UA, `10,455,796` cultivos expandidos; tasa observada ponderada de venta en Test 2025: `43.24%` y tasa base predicha a $\tau^* = 0.445$: `40.62%`).

---

## Resumen rápido de cobertura completa (`[1]`–`[44]`)

| Rango IEEE | Sección IEEE principal | Referencias (`@citekey`) |
| :---: | :--- | :--- |
| `[1]`–`[7]` | **I. Introducción** | `barrett2008smallholder`, `key2000transactions`, `dejanvry1991peasant`, `escobal2012transaction`, `mullainathan2017machine`, `storm2020machine`, `arrieta2020explainable` |
| `[8]`–`[15]` | **II. Datos y Preprocesamiento** | `inei2023ena`, `pfeffermann1993role`, `carletto2017agricultural`, `twala2008good`, `bergmeir2012use`, `kapoor2023leakage`, `raasveldt2019duckdb`, `landau2021targets` |
| `[16]`–`[32]` | **III. Metodología (Modelos, Métricas, Bootstrap y XAI)** | `shwartzziv2022tabular`, `grinsztajn2022tree`, `ke2017lightgbm`, `chen2016xgboost`, `friedman2010regularization`, `gneiting2007strictly`, `saito2015precision`, `chicco2020advantages`, `vancalster2019calibration`, `kish1992weighting`, `field2007bootstrapping`, `cameron2008bootstrap`, `lundberg2017unified`, `lundberg2020local`, `aas2021explaining`, `nogueira2018stability`, `goldstein2015peeking` |
| `[33]`–`[44]` | **IV–V. Resultados, Discusión, Política Pública y Limitaciones** | `carter2006economics`, `nakasone2013role`, `fabregas2019realizing`, `duflo2011nudging`, `guirkinger2008credit`, `bernard2009reaching`, `jayne2013input`, `rudin2019stop`, `hernan2019second`, `fafchamps2005selling`, `athey2019machine`, `wager2018estimation` |

---

## Sección I — Introducción (`[1]`–`[7]`)

### `[1]` `@barrett2008smallholder` — Barrett (2008), *Food Policy* (`10.1016/j.foodpol.2007.10.005`)
- **Sección IEEE:** Introducción *(uso cruzado: Discusión)*.
- **Hallazgo o aporte real verificado:** Sintetiza el marco conceptual y la evidencia empírica de participación en mercados de granos básicos por pequeños productores en África oriental y meridional. Demuestra que los altos costos fijos y variables de transacción generan bandas de precios ("doble amortiguación") y trampas de pobreza semi-subsistentes en las que las políticas macroeconómicas o comerciales de precios no alcanzan a agricultores autárquicos. Salir de la subsistencia exige acumulación de activos y adopción tecnológica (semillas mejoradas, fertilizantes), reducción de costos de transporte/comercio y políticas diferenciadas a niveles micro, meso y macro.
- **Enlace exacto con nuestro proyecto ENA 2015–2025:** Sustenta la persistente brecha estructural de comercialización hallada en Test 2025 (`43.24%` ponderado nacional; `37.15%` en Sierra y `16.43%` en Puno frente a `59.94%` en Costa y `58.04%` en Selva; `R/05`), los umbrales mínimos de activos/escala identificados vía TreeSHAP (`P217_SUP_ha = 0.1154 ha`, `PRODUCCION_KG = 83.77 kg`, `P1001A_TOTAL = S/ 1,092.30`; `R/06a`), y la necesidad de focalización diferenciada demostrada en los escenarios de asignación de `R/07` (Escenario 3 guiado por SHAP alcanza `57.92%` comercial, `+17.29 p.p.`).
- **Frase modelo de citación IEEE:**  
  > En economías agrarias con altos costos de transacción, los pequeños productores suelen quedar atrapados en equilibrios de semi-subsistencia debido a umbrales mínimos de activos productivos y tecnología que impiden responder a señales agregadas de precios [1] (`@barrett2008smallholder`); nuestros microdatos de la ENA 2025 confirman esta heterogeneidad estructural en el Perú, donde la tasa ponderada de comercialización agrícola alcanza 43.24% a nivel nacional pero desciende a 37.15% en la Sierra y 16.43% en Puno.

---

### `[2]` `@key2000transactions` — Key, Sadoulet & de Janvry (2000), *AJAE* (`10.1111/0002-9092.00022`)
- **Sección IEEE:** Introducción *(uso cruzado: Discusión)*.
- **Hallazgo o aporte real verificado:** Desarrolla un modelo estructural de hogares agrícolas (aplicado a productores de maíz en México) que descompone explícitamente los costos de transacción en **costos proporcionales (PTCs)** —asociados al transporte y comercialización por unidad, generadores de una banda de precios de autarquía— y **costos fijos (FTCs)** —búsqueda de compradores, información, negociación y monitoreo de contratos—. Prueba empíricamente que ambos tipos explican de forma estadísticamente significativa la heterogeneidad entre vendedores netos, compradores netos y hogares autárquicos, atenuando la elasticidad de oferta.
- **Enlace exacto con nuestro proyecto ENA 2015–2025:** Fundamenta la inclusión y lectura económica de los predictores de fricciones comerciales y costos fijos de información/escala en `R/02`/`R/06a`/`R/07`: `P707_1` (acceso a información de precios de venta), `P214` (uso de semilla certificada en cultivos transitorios), `P104_SUP_ha` (superficie total de la UA), `NUM_PARCELAS` (fragmentación parcelaria, umbral `SHAP = 0` en `4.44` parcelas) y el peso de `DEPARTAMENTO`/`REGION` como aproximación de fricciones espaciales de transporte.
- **Frase modelo de citación IEEE:**  
  > La literatura estructural demuestra que la participación en el mercado depende tanto de costos de transacción proporcionales (transporte por unidad) como de costos fijos de búsqueda, información y negociación, los cuales definen umbrales endógenos de autarquía [2] (`@key2000transactions`). En consecuencia, nuestro conjunto de 27 variables combina escala productiva, fragmentación parcelaria, adopción tecnológica y acceso a información de precios (`P707_1`) para capturar ambas dimensiones.

---

### `[3]` `@dejanvry1991peasant` — de Janvry, Fafchamps & Sadoulet (1991), *The Economic Journal* (`10.2307/2234892`)
- **Sección IEEE:** Introducción.
- **Hallazgo o aporte real verificado:** Formula el modelo canónico de hogar campesino **no separable** bajo mercados de alimentos y/o trabajo ausentes o imperfectos. Demuestra que las decisiones de producción y consumo son conjuntas y responden a precios sombra internos endógenos del hogar más que a precios externos de mercado, resolviendo la paradoja de la baja respuesta de oferta de cultivos comerciales y mostrando que mejoras de productividad en cultivos alimentarios liberan tierra y trabajo para la comercialización.
- **Enlace exacto con nuestro proyecto ENA 2015–2025:** Justifica la existencia de interacciones no lineales entre variables del hogar/unidad agropecuaria (demografía `P1102`/`P1103`/`P1104_A`, tenencia/escala `P104_SUP_ha`, `NUM_PARCELAS`) y decisiones de producción-venta por cultivo (`PRODUCCION_KG`, `P217_SUP_ha`, `P214`), explicando por qué los modelos no lineales de árboles (`LightGBM_Completo`, ROC-AUC `0.8980`) superan ampliamente al referente lineal aditivo (`ElasticNet_Completo`, ROC-AUC `0.8126`, $\Delta\text{AUC} = +0.0854$, $p = 0.001$; `R/05`).
- **Frase modelo de citación IEEE:**  
  > Bajo imperfecciones de mercado, las decisiones productivas y de consumo del hogar campesino son no separables y responden a precios sombra internos endógenos [3] (`@dejanvry1991peasant`), lo que induce interacciones no lineales entre dotación familiar, productividad y orientación comercial que los modelos lineales aditivos tradicionales no logran capturar por completo.

---

### `[4]` `@escobal2012transaction` — Escobal & Cavero (2012), *World Development* (`10.1016/j.worlddev.2011.07.016`)
- **Sección IEEE:** Introducción *(uso cruzado: Discusión)*.
- **Hallazgo o aporte real verificado:** Analiza empíricamente la comercialización de papa por pequeños agricultores de la **sierra rural del Perú**. Demuestra que reducir los costos de transacción eleva el ingreso neto promedio, pero advierte que los productores con **mayor dotación de tierra, mayor educación y mejor organización** capturan de manera desproporcionada las nuevas oportunidades contractuales de mercado, pudiendo polarizar la economía campesina si no existen intervenciones complementarias.
- **Enlace exacto con nuestro proyecto ENA 2015–2025:** Ancla el problema directamente al contexto agrario peruano y dialoga con nuestros hallazgos en `R/05`, `R/06a` y `R/07`: la brecha entre `Persona Natural` (`43.24%` de venta, mediana de `6,080 kg/ha`) y `Empresa Agropecuaria` (`60.11%`, `13,131 kg/ha`), la baja comercialización andina (`37.15%` en Sierra), y el hallazgo contrafactual de que las palancas técnicas/comerciales rinden con mayor eficiencia sobre unidades que superan el umbral mínimo de escala (`P217_SUP_ha ≥ 0.1154 ha`, Escenario 3 en `R/07`).
- **Frase modelo de citación IEEE:**  
  > Evidencia empírica previa en la sierra rural peruana advierte que, aunque reducir los costos de transacción eleva el ingreso promedio, las nuevas oportunidades de mercado tienden a ser capturadas de forma desigual por agricultores con mayor dotación de tierra, educación y capacidad organizativa [4] (`@escobal2012transaction`). Este resultado motiva la evaluación desagregada por región natural, personería jurídica y estratos de escala que desarrollamos en los módulos de interpretabilidad y simulación contrafactual.

---

### `[5]` `@mullainathan2017machine` — Mullainathan & Spiess (2017), *JEP* (`10.1257/jep.31.2.87`)
- **Sección IEEE:** Introducción *(uso cruzado: Metodología y Discusión)*.
- **Hallazgo o aporte real verificado:** Traza la distinción epistemológica fundamental entre la econometría clásica —enfocada en la estimación consistente e insesgada de parámetros estructurales ($\hat{\beta}$)— y el *machine learning* (ML) —enfocado en optimizar la predicción fuera de muestra ($\hat{y}$) mediante regularización, selección empírica de funciones flexibles y compromiso sesgo-varianza—. Destaca el valor del ML para los *"prediction policy problems"* y advierte explícitamente contra interpretar coeficientes o importancias de modelos predictivos como parámetros causales estructurales.
- **Enlace exacto con nuestro proyecto ENA 2015–2025:** Define el encuadre metodológico exacto de todo el artículo: (1) predicción fuera de tiempo (`Train 2015–2023` $\rightarrow$ `Test 2025`) para focalización de política agraria (`R/03`–`R/05`), y (2) cautela explícita en `R/07` de que las simulaciones contrafactuales sobre `LightGBM` representan **sensibilidades predictivas condicionales (*what-if* de focalización)** y no efectos causales identificados.
- **Frase modelo de citación IEEE:**  
  > Siguiendo la distinción entre estimación estructural de parámetros ($\hat{\beta}$) y problemas de política basados en predicción ($\hat{y}$) [5] (`@mullainathan2017machine`), formulamos la identificación de productores con potencial de articulación comercial como un problema de predicción supervisada fuera de muestra, interpretando nuestras simulaciones de palancas como análisis predictivos condicionales para focalización y no como efectos causales estructurales.

---

### `[6]` `@storm2020machine` — Storm, Baylis & Heckelei (2020), *ERAE* (`10.1093/erae/jbz033`)
- **Sección IEEE:** Introducción *(uso cruzado: Metodología)*.
- **Hallazgo o aporte real verificado:** Revisa el estado del arte del ML en economía agrícola y aplicada, posicionándolo como complemento —y no sustituto— de la econometría. Subraya su capacidad para modelar formas funcionales no lineales flexibles e interacciones de alta dimensión con validación fuera de muestra, pero enfatiza que su utilidad en política agraria depende de integrar conocimiento de dominio y herramientas de interpretabilidad (como valores de Shapley y dependencia parcial) para superar la opacidad de "caja negra".
- **Enlace exacto con nuestro proyecto ENA 2015–2025:** Respalda la arquitectura dual del pipeline: combinar ensambles de árboles no lineales (`LightGBM` y `XGBoost`, `R/04`) con interpretabilidad exacta post-hoc (`TreeSHAP` y umbrales `SHAP = 0`, `R/06a`–`R/06b`) y diseño de variables guiado por dominio agrario (`Completo` 27 vars vs. `Ex-Ante` 23 vars pre-cosecha, `R/03`).
- **Frase modelo de citación IEEE:**  
  > En economía agrícola aplicada, la adopción de modelos flexibles de aprendizaje automático resulta más efectiva cuando se integra con conocimiento de dominio, validación rigurosa fuera de muestra y técnicas de interpretabilidad como los valores de Shapley [6] (`@storm2020machine`). Nuestro diseño implementa precisamente esta integración mediante una arquitectura dual (`Completo` vs. `Ex-Ante`) acoplada a descomposición exacta TreeSHAP.

---

### `[7]` `@arrieta2020explainable` — Barredo Arrieta et al. (2020), *Information Fusion* (`10.1016/j.inffus.2019.12.012`)
- **Sección IEEE:** Introducción *(uso cruzado: Metodología)*.
- **Hallazgo o aporte real verificado:** Revisión fundacional de la Inteligencia Artificial Explicable (XAI) que precisa la diferencia entre interpretabilidad intrínseca y explicabilidad post-hoc, establece taxonomías sistemáticas (modelos intrínsecamente interpretables vs. técnicas post-hoc, agnósticas vs. específicas de modelo, y explicaciones locales vs. globales), enfatiza que la explicación debe adaptarse a la audiencia objetivo y vincula XAI con los principios de IA Responsable (equidad, trazabilidad y rendición de cuentas).
- **Enlace exacto con nuestro proyecto ENA 2015–2025:** Ubica taxonómicamente nuestra estrategia de XAI en `R/06a`–`R/06b`: contraste entre un modelo intrínsecamente interpretable (`ElasticNet` + Linear SHAP exacto) y ensambles complejos auditados mediante explicaciones post-hoc específicas de modelo, tanto globales (ranking SHAP y estabilidad Spearman `0.9811`) como locales (interacciones y umbrales no lineales por cultivo y subgrupo regional).
- **Frase modelo de citación IEEE:**  
  > Conforme a la taxonomía de Inteligencia Artificial Explicable orientada a audiencias tomadoras de decisiones [7] (`@arrieta2020explainable`), combinamos un referente intrínsecamente interpretable (`ElasticNet`) con explicaciones post-hoc específicas de modelo a escala global y local (`TreeSHAP`), garantizando auditabilidad técnica y traductibilidad directa para gestores de política agraria.

---

## Sección II — Datos y Preprocesamiento (`[8]`–`[15]`)

### `[8]` `@inei2023ena` — INEI (2023), *Documento Metodológico ENA* (`04_INFORME_MEF_2023.pdf`)
- **Sección IEEE:** Datos y Preprocesamiento.
- **Hallazgo o aporte real verificado:** Documentación metodológica oficial del INEI (elaborada con el MIDAGRI y el MEF) para la Encuesta Nacional Agropecuaria (ENA). Cubre los 24 departamentos y la Provincia Constitucional del Callao mediante el *Marco Maestro Muestral de áreas* (conglomerados/segmentos con parcelas y lotes digitalizados diferenciados para pequeños/medianos productores y empresas agropecuarias), y sustenta el cálculo de 27 indicadores oficiales de seguimiento de Programas Presupuestales por Resultados —entre ellos el `PP 0121` de articulación de pequeños productores al mercado, además de `PP 0089`, `PP 0041` y `PP 0042`—.
- **Enlace exacto con nuestro proyecto ENA 2015–2025:** Define la fuente de microdatos (`6,091,850` registros brutos en 10 campañas 2015–2025, excluyendo 2014 [`196,962` filas] y el vacío censal pandémico 2020; `R/01`), la estructura de unidad agropecuaria (`LLAVE_UA`, `CODIGO` Persona Natural vs. Empresa Agropecuaria), el factor de expansión oficial `FACTOR_PRODUCTOR` (`10,455,796` cultivos expandidos en 2025) y el marco de política pública peruano (`PP 0121`) al que apuntan las simulaciones de `R/07`.
- **Frase modelo de citación IEEE:**  
  > Los microdatos provienen de diez campañas anuales (2015–2025, excluyendo 2020 por la interrupción pandémica) de la Encuesta Nacional Agropecuaria (ENA) del INEI, diseñada sobre un marco muestral probabilístico de áreas con cobertura en los 24 departamentos y el Callao para monitorear programas presupuestales de articulación comercial como el PP 0121 [8] (`@inei2023ena`).

---

### `[9]` `@pfeffermann1993role` — Pfeffermann (1993), *Int. Stat. Rev.* (`10.2307/1403631`)
- **Sección IEEE:** Datos y Preprocesamiento *(uso cruzado: Metodología)*.
- **Hallazgo o aporte real verificado:** Examina formalmente el papel de los pesos muestrales en la inferencia descriptiva y analítica sobre encuestas complejas. Distingue diseños muestrales informativos y no informativos, demostrando que omitir los pesos bajo diseños complejos informativos produce estimadores sesgados de los parámetros poblacionales, lo cual motiva la estimación ponderada por probabilidad (PWMLE) y el diagnóstico sistemático entre estimaciones ponderadas y no ponderadas.
- **Enlace exacto con nuestro proyecto ENA 2015–2025:** Justifica el uso obligatorio de `FACTOR_PRODUCTOR` normalizado durante el entrenamiento (`R/04`), la evaluación principal ponderada en Test 2025 (`R/05`), la ponderación de importancias SHAP (`R/06a`) y la expansión poblacional de impactos contrafactuales (`R/07`), así como el reporte dual **Ponderado vs. Muestral** en `R/05` (p. ej., tasa de venta Test 2025 `43.24%` ponderada vs. `46.11%` muestral; ECE `0.0159` ponderado vs. `0.0048` muestral en `LightGBM_Completo`).
- **Frase modelo de citación IEEE:**  
  > En encuestas probabilísticas complejas con probabilidades desiguales de selección, ignorar los factores de expansión introduce sesgo cuando el diseño muestral es informativo respecto a la variable respuesta [9] (`@pfeffermann1993role`). Por ello, incorporamos `FACTOR_PRODUCTOR` en la función de pérdida, la evaluación probabilística fuera de tiempo y la agregación poblacional de efectos, reportando en paralelo diagnósticos ponderados y muestrales.

---

### `[10]` `@carletto2017agricultural` — Carletto, Corral & Guelfi (2017), *Food Policy* (`10.1016/j.foodpol.2016.09.020`)
- **Sección IEEE:** Datos y Preprocesamiento *(uso cruzado: Discusión)*.
- **Hallazgo o aporte real verificado:** Revisa la medición empírica de la comercialización agrícola mediante encuestas nacionales representativas de hogares (Malaui, Tanzania y Uganda), analizando indicadores operativos de participación comercial entre pequeños agricultores, matices de género en la conducción productiva y advirtiendo que una mayor comercialización agrícola no se traduce automáticamente en mejoras nutricionales sin examinar los canales mediadores del hogar.
- **Enlace exacto con nuestro proyecto ENA 2015–2025:** Respalda la definición operativa de la variable objetivo binaria de participación comercial a nivel cultivo-unidad agropecuaria (`R/02`: venta positiva de la producción cosechada en `1,267,692` cultivos cosechados limpios), la inclusión de variables de perfil del conductor incluyendo sexo (`P1102`) y edad (`P1103`), y sirve en Discusión para delimitar que el incremento simulado de la tasa de comercialización (`+17.29 p.p.`) es una meta intermedia de articulación y no garantiza automáticamente bienestar nutricional sin políticas complementarias.
- **Frase modelo de citación IEEE:**  
  > Al igual que en estudios comparativos basados en encuestas agropecuarias nacionalmente representativas [10] (`@carletto2017agricultural`), operacionalizamos la comercialización agrícola a nivel de cultivo cosechado (`n = 1,267,692`) incorporando atributos sociodemográficos del conductor, y delimitamos nuestros resultados a la participación efectiva en el mercado sin extrapolar mecánicamente impactos nutricionales.

---

### `[11]` `@twala2008good` — Twala, Jones & Hand (2008), *Pattern Recognition Letters* (`10.1016/j.patrec.2008.01.010`)
- **Sección IEEE:** Datos y Preprocesamiento *(uso cruzado: Metodología)*.
- **Hallazgo o aporte real verificado:** Introduce el método **Missingness Incorporated in Attributes (MIA)** para árboles de decisión, tratando los valores faltantes como información utilizable directamente en las divisiones de atributos categóricos y continuos sin imputación previa. Demuestra experimentalmente que MIA alcanza una precisión predictiva comparable a métodos costosos como la imputación múltiple vía EM, pero con una fracción del costo computacional.
- **Enlace exacto con nuestro proyecto ENA 2015–2025:** Justifica nuestra política diferenciada de tratamiento de `NA` en `R/02`–`R/04`: (1) exclusión de `P212`/`P213` por salto estructural sistemático del cuestionario (`P213` presenta `51.46%` de `NA` global y `100%` en secano `P212 = 1`), (2) anulación controlada a `NA` de anomalías (`50` micro-superficies `< 0.0001 ha` y casos `P101 > P1104_A`), y (3) preservación nativa de faltantes sin imputación artificial en `LightGBM` y `XGBoost` (frente a imputación de mediana + bandera en `ElasticNet`).
- **Frase modelo de citación IEEE:**  
  > En modelos basados en árboles, incorporar el patrón de ausencia directamente en las reglas de partición (*Missingness Incorporated in Attributes*) alcanza un desempeño competitivo frente a esquemas costosos de imputación múltiple sin distorsionar la distribución observada [11] (`@twala2008good`). Por ello, tras depurar saltos estructurales del cuestionario (`P213`, con 51.46% de valores faltantes y 100% en secano) y anular 50 micro-superficies inverosímiles (`< 0.0001 ha`), preservamos los valores faltantes nativos en `LightGBM` y `XGBoost`.

---

### `[12]` `@bergmeir2012use` — Bergmeir & Benítez (2012), *Information Sciences* (`10.1016/j.ins.2011.12.028`)
- **Sección IEEE:** Datos y Preprocesamiento *(uso cruzado: Metodología)*.
- **Hallazgo o aporte real verificado:** Evalúa empíricamente el uso de validación cruzada frente a una única partición final (*hold-out* al cierre de la serie) en datos ordenados temporalmente, donde la autocorrelación serial y la no estacionariedad violan el supuesto clásico *i.i.d.*. Demuestra que esquemas de validación cruzada estructurados temporalmente (en bloques/secuenciales) preservan la dependencia cronológica mientras entregan estimaciones más robustas de desempeño para selección de modelos que un único corte temporal.
- **Enlace exacto con nuestro proyecto ENA 2015–2025:** Respalda directamente el protocolo de validación temporal de `R/03` y `R/04`: (1) validación cruzada **Rolling-Origin** expansiva sobre 3 pliegues cronológicos (`2022`, `2023`, `2024`; AUC media `0.8863 ± 0.0088` en `LightGBM_Completo`) para verificar estabilidad interanual y seleccionar hiperparámetros, complementada con (2) un conjunto ciego final **Out-of-Time** (`Test 2025`, `158,721` observaciones) jamás tocado en entrenamiento ni ajuste.
- **Frase modelo de citación IEEE:**  
  > Dado que los datos agropecuarios multianuales presentan no estacionariedad climática y de precios que invalida el particionamiento aleatorio *i.i.d.*, adoptamos una evaluación temporal estructurada [12] (`@bergmeir2012use`) combinando validación cruzada expansiva (*Rolling-Origin* sobre 2022–2024, ROC-AUC medio `0.8863 ± 0.0088`) con una prueba ciega estrictamente futura en la campaña 2025 (`n = 158,721`).

---

### `[13]` `@kapoor2023leakage` — Kapoor & Narayanan (2023), *Patterns* (`10.1016/j.patter.2023.100804`)
- **Sección IEEE:** Datos y Preprocesamiento *(uso cruzado: Metodología)*.
- **Hallazgo o aporte real verificado:** Audita la crisis de reproducibilidad en ciencia basada en ML, documentando fugas de datos (*data leakage*) en 17 disciplinas científicas y más de 294 artículos. Propone una taxonomía de ocho tipos de fuga —incluyendo fuga de objetivo (*target leakage*), sesgo de preprocesamiento antes del particionamiento, solapamiento de entidades/grupos entre entrenamiento y prueba, y fuga temporal— y muestra en un estudio de caso que corregir la fuga puede eliminar ganancias aparentemente abrumadoras del ML sobre la regresión logística, proponiendo auditorías estrictas (*Model Info Sheets*).
- **Enlace exacto con nuestro proyecto ENA 2015–2025:** Sustenta cuatro salvaguardas anti-fuga verificadas en nuestro código (`R/02`–`R/05`): (1) partición cronológica estricta con **cero solapamiento** de unidades agropecuarias (`0` UA compartidas con `Test 2025`), (2) codificación de variables, deflación IPC (base 2021), transformación y congelamiento de umbrales $\tau^*$ ajustados exclusivamente en `Train`/`Valid` dentro de cada pliegue, (3) **arquitectura dual `Completo` (27 vars) vs. `Ex-Ante` (23 vars)** que elimina variables contemporáneas de cosecha (`PRODUCCION_KG`, `P217_SUP_ha`, `P707_1`, `P1001A_TOTAL`) para aislar la fuga temporal/simultánea ($\Delta\text{AUC} = +0.0578$, $p = 0.001$), y (4) demostración de que incluso en el escenario `Ex-Ante` estricto, `LightGBM` mantiene superioridad sobre `ElasticNet` (`0.8402` vs. `0.8052`).
- **Frase modelo de citación IEEE:**  
  > Para prevenir las modalidades críticas de fuga de datos documentadas en ciencia aplicada con ML —solapamiento de entidades, fuga temporal, fuga de preprocesamiento y fuga de variables contemporáneas— [13] (`@kapoor2023leakage`), garantizamos cero solapamiento de unidades agropecuarias en `Test 2025`, confinamos toda codificación y calibración del umbral $\tau^*$ a `Train/Valid`, y contrastamos explícitamente el modelo `Completo` (27 predictores) frente a una especificación estrictamente `Ex-Ante` (23 predictores pre-cosecha).

---

### `[14]` `@raasveldt2019duckdb` — Raasveldt & Mühleisen (2019), *SIGMOD '19* (`10.1145/3299869.3320212`)
- **Sección IEEE:** Datos y Preprocesamiento.
- **Hallazgo o aporte real verificado:** Presenta **DuckDB**, un sistema de gestión de bases de datos analítico (OLAP) embebible en proceso (*in-process*), con almacenamiento columnar estilo PAX, motor de ejecución vectorizado y control de concurrencia multiversión (MVCC). Permite ejecutar consultas SQL analíticas a gran escala directamente dentro de procesos anfitriones como R o Python sin servidor externo y con mínima sobrecarga de transferencia de datos.
- **Enlace exacto con nuestro proyecto ENA 2015–2025:** Respalda la ingeniería de datos reproducible en `R/01_ingesta_duckdb.R` y `R/02_limpieza_y_features.R`: ingesta columnar directa de `6,091,850` filas brutas multi-año con auditoría `store_rejects` (`0` registros rechazados), agregaciones SQL vectorizadas por `LLAVE_UA`, generación de hash determinístico XOR (`2829371582876984172`) y exportación compacta en Parquet ZSTD (`14.69 MB`), manteniendo todo el flujo bajo restricciones estrictas de memoria (`< 3 GB` RAM).
- **Frase modelo de citación IEEE:**  
  > La consolidación de los `6,091,850` registros brutos de diez campañas ENA se ejecutó en proceso mediante DuckDB, aprovechando su motor analítico columnar y vectorizado para realizar uniones SQL auditables (`0` rechazos de ingesta) y exportar la base depurada de `1,267,692` cultivos en formato Parquet ZSTD (`14.69 MB`) con bajo consumo de memoria [14] (`@raasveldt2019duckdb`).

---

### `[15]` `@landau2021targets` — Landau (2021), *JOSS* (`10.21105/joss.02959`)
- **Sección IEEE:** Datos y Preprocesamiento *(uso cruzado: Metodología)*.
- **Hallazgo o aporte real verificado:** Presenta el paquete de R `targets`, un marco funcional de orquestación de flujos de trabajo inspirado en *Make* que emplea análisis estático de código para construir automáticamente un grafo acíclico dirigido (DAG) de dependencias. Permite omitir objetivos actualizados, ejecutar cómputo reproducible de extremo a extremo y escalar hacia computación de alto rendimiento sin intervención manual propensa a errores.
- **Enlace exacto con nuestro proyecto ENA 2015–2025:** Sustenta la orquestación integral y trazable definida en `_targets.R`, que encadena los módulos `out_01` a `out_08` (ingesta, limpieza, partición temporal, entrenamiento de 6 modelos, evaluación con bootstrap por conglomerados, cálculo TreeSHAP/Linear SHAP, gráficos de interpretabilidad, simulación contrafactual y gráficos ejecutivos) con control de dependencias reproducible en entorno `renv`.
- **Frase modelo de citación IEEE:**  
  > Todo el flujo analítico —desde la ingesta en DuckDB hasta la evaluación con bootstrap, la descomposición SHAP y las simulaciones contrafactuales— fue orquestado como un grafo acíclico dirigido reproducible mediante el paquete `targets` en R [15] (`@landau2021targets`), asegurando trazabilidad determinística entre código, datos y figuras finales.

---

## Sección III — Metodología (Parte 1: `[16]`–`[22]`)

### `[16]` `@shwartzziv2022tabular` — Shwartz-Ziv & Armon (2022), *Information Fusion* (`10.1016/j.inffus.2021.11.011`)
- **Sección IEEE:** Metodología.
- **Hallazgo o aporte real verificado:** Evalúa de forma sistemática arquitecturas modernas de *deep learning* para datos tabulares frente a árboles potenciados por gradiente (`XGBoost`) en un conjunto diverso de bases de datos (incluyendo los propios conjuntos de referencia usados en los artículos de *deep learning*). Concluye que `XGBoost` supera consistentemente a los modelos profundos individuales, además de requerir considerablemente menos costo de ajuste de hiperparámetros y cómputo.
- **Enlace exacto con nuestro proyecto ENA 2015–2025:** Justifica la selección de familias de modelos en `R/04_entrenar_modelos.R`: priorizar dos implementaciones estado del arte de GBDT (`LightGBM` y `XGBoost`) contrastadas contra un referente lineal regularizado (`ElasticNet`), descartando arquitecturas neuronales tabulares que no ofrecen ventaja empírica consistente ni explicabilidad exacta de bajo costo para encuestas heterogéneas como la ENA.
- **Frase modelo de citación IEEE:**  
  > Evidencia comparativa reciente muestra que, sobre datos tabulares heterogéneos, los árboles potenciados por gradiente superan de manera consistente a modelos individuales de aprendizaje profundo con menor costo de ajuste y mayor estabilidad fuera de muestra [16] (`@shwartzziv2022tabular`), lo que respalda nuestra elección de `LightGBM` y `XGBoost` como modelos principales frente a un referente lineal regularizado.

---

### `[17]` `@grinsztajn2022tree` — Grinsztajn, Oyallon & Varoquaux (2022), *NeurIPS* (`10.48550/arXiv.2207.08815`)
- **Sección IEEE:** Metodología *(uso cruzado: Resultados/Discusión)*.
- **Hallazgo o aporte real verificado:** Realiza un *benchmark* exhaustivo en 45 conjuntos de datos tabulares (~20,000 horas de cómputo) comparando modelos basados en árboles frente a redes neuronales. Demuestra que la ventaja de los árboles responde a tres sesgos inductivos intrínsecos de los datos tabulares: capacidad para aproximar funciones objetivo irregulares con discontinuidades/umbrales bruscos, mayor robustez ante predictores poco informativos y ausencia de invariancia rotacional (los ejes individuales poseen significado propio).
- **Enlace exacto con nuestro proyecto ENA 2015–2025:** Explica mecánicamente por qué `LightGBM` y `XGBoost` (`ROC-AUC 0.8980` y `0.8979`) superan por `+8.54 p.p.` de AUC a `ElasticNet` (`0.8126`, $p = 0.001$; `R/05`) y conecta directamente con los umbrales abruptos y no monótonos descubiertos en `R/06a`: cruce brusco `SHAP = 0` en `P217_SUP_ha = 0.1154 ha` y forma de U invertida en `PRODUCCION_KG` (cruce en `83.77 kg`, caída sobre `6 t`).
- **Frase modelo de citación IEEE:**  
  > Los modelos basados en árboles exhiben sesgos inductivos particularmente adecuados para datos tabulares con variables semánticamente alineadas a los ejes y respuestas irregulares con umbrales abruptos [17] (`@grinsztajn2022tree`), propiedad que explica tanto la ganancia de `+0.0854` en ROC-AUC sobre `ElasticNet` (`p = 0.001`) como la detección de quiebres no lineales nítidos en superficie (`0.1154 ha`) y volumen cosechado (`83.77 kg`).

---

### `[18]` `@ke2017lightgbm` — Ke et al. (2017), *NeurIPS* (LightGBM)
- **Sección IEEE:** Metodología.
- **Hallazgo o aporte real verificado:** Introduce **LightGBM**, un marco de *Gradient Boosting Decision Trees* (GBDT) basado en histogramas que incorpora dos algoritmos clave: **Gradient-based One-Side Sampling (GOSS)** (retiene instancias con gradientes grandes y muestrea aleatoriamente las de gradiente pequeño) y **Exclusive Feature Bundling (EFB)** (agrupa variables mutuamente excluyentes en espacios dispersos), logrando aceleraciones superiores a 20× respecto a GBDT convencional con precisión virtualmente equivalente en grandes volúmenes de datos.
- **Enlace exacto con nuestro proyecto ENA 2015–2025:** Respalda la configuración exacta de nuestro modelo campeón en `R/04` y `R/05`: `LightGBM_Completo` (`num_leaves = 63`, `max_depth = 8`, `best_iter = 1,054`, $\tau^* = 0.445$, entrenado sobre `943,271` filas con manejo nativo de variables categóricas de alta cardinalidad y pesos muestrales), que logra el mejor desempeño global ponderado en Test 2025 (`ROC-AUC = 0.8980`, `PR-AUC = 0.8898`, `MCC = 0.6432`, `Brier = 0.1241`, `LogLoss = 0.3917`, `Calib slope = 1.0079`).
- **Frase modelo de citación IEEE:**  
  > Como arquitectura principal implementamos LightGBM, un algoritmo GBDT basado en histogramas que optimiza la escalabilidad en grandes conjuntos tabulares mediante muestreo orientado por gradientes y empaquetamiento de variables excluyentes [18] (`@ke2017lightgbm`); ajustado con `num_leaves = 63` y `max_depth = 8`, alcanzó el mayor desempeño predictivo en Test 2025 (`ROC-AUC = 0.8980`, `MCC = 0.6432`).

---

### `[19]` `@chen2016xgboost` — Chen & Guestrin (2016), *KDD '16* (`10.1145/2939672.2939785`)
- **Sección IEEE:** Metodología.
- **Hallazgo o aporte real verificado:** Presenta **XGBoost**, un sistema escalable de *tree boosting* que optimiza un objetivo de Taylor de segundo orden con regularización explícita $L_1$/$L_2$ sobre los pesos de las hojas, introduce búsqueda de particiones consciente de la dispersión (*sparsity-aware split finding*, aprendiendo la dirección por defecto óptima para valores faltantes), propone un boceto de cuantiles ponderados (*weighted quantile sketch*) y organiza el cómputo en bloques columnares paralelos conscientes de caché.
- **Enlace exacto con nuestro proyecto ENA 2015–2025:** Respalda la segunda arquitectura GBDT (`R/04`: `XGBoost_Completo` con `tree_method = "hist"`, `max_depth = 7`, `best_iter = 1,000`, $\tau^* = 0.440$; y `XGBoost_Ex_Ante`, `best_iter = 449`), clave como prueba de robustez algorítmica: alcanza desempeño prácticamente indistinguible de `LightGBM_Completo` en Test 2025 (`ROC-AUC = 0.8979`, $\Delta\text{AUC} = +0.0001$, $p = 0.890$; `ECE = 0.0147`) y una concordancia de ranking SHAP de Spearman $\rho = 0.9811$ (`10/10` coincidencias en el Top-10; `R/06a`).
- **Frase modelo de citación IEEE:**  
  > Como contraparte de robustez dentro de la familia de árboles potenciados entrenamos XGBoost con aproximación por histogramas, regularización $L_1$/$L_2$ de segundo orden y direccionamiento nativo de valores faltantes [19] (`@chen2016xgboost`), obteniendo un poder discriminativo virtualmente equivalente al de LightGBM (`ROC-AUC = 0.8979`, $p = 0.890$) y una alta concordancia explicativa ($\rho = 0.9811$ en ranking SHAP).

---

### `[20]` `@friedman2010regularization` — Friedman, Hastie & Tibshirani (2010), *JSS* (`10.18637/jss.v033.i01`)
- **Sección IEEE:** Metodología.
- **Hallazgo o aporte real verificado:** Presenta los algoritmos rápidos de descenso cíclico por coordenadas implementados en `glmnet` para calcular trayectorias completas de regularización *Elastic Net* (combinación convexa de penalizaciones $L_1$ Lasso y $L_2$ Ridge) en modelos lineales generalizados —incluyendo regresión logística binaria—, explotando inicios en caliente (*warm starts*), conjuntos activos y matrices dispersas de alta dimensión.
- **Enlace exacto con nuestro proyecto ENA 2015–2025:** Respalda exactamente nuestro referente lineal interpretable en `R/04` y `R/05`: regresión logística binaria con `glmnet` sobre matriz dispersa de `85` columnas (`ElasticNet_Completo`, $\alpha = 0.9$, $\lambda = 1.109 \times 10^{-4}$, $\tau^* = 0.400$; `ROC-AUC = 0.8126`, `MCC = 0.4712`, `LogLoss = 0.5222`) y `78` columnas (`ElasticNet_Ex_Ante`, $\alpha = 0.9$, $\lambda = 8.524 \times 10^{-5}$, $\tau^* = 0.520$; `ROC-AUC = 0.8052`), cuantificando el valor agregado real de las no linealidades y las interacciones en los datos de la ENA.
- **Frase modelo de citación IEEE:**  
  > Como referente lineal regularizado e intrínsecamente interpretable ajustamos una regresión logística binaria con penalización Elastic Net mediante descenso cíclico por coordenadas en `glmnet` [20] (`@friedman2010regularization`) sobre la representación dispersa codificada (`85` columnas en el escenario `Completo`, $\alpha = 0.9$), estableciendo la línea base aditiva frente a la cual medimos la ganancia no lineal de los ensambles de árboles.

---

### `[21]` `@gneiting2007strictly` — Gneiting & Raftery (2007), *JASA* (`10.1198/016214506000001437`)
- **Sección IEEE:** Metodología.
- **Hallazgo o aporte real verificado:** Desarrolla la teoría unificada basada en análisis convexo de las **reglas de puntuación estrictamente propias** (*strictly proper scoring rules*), destacando el puntaje logarítmico (**Log-Loss**) y el **Brier Score**. Demuestra que estas reglas se optimizan únicamente cuando las probabilidades pronosticadas coinciden con la distribución verdadera, validándolas tanto como funciones de pérdida de estimación como criterios rigurosos para comparar pronósticos probabilísticos fuera de muestra.
- **Enlace exacto con nuestro proyecto ENA 2015–2025:** Justifica la evaluación probabilística estricta en `R/05_evaluar_metricas_y_shap.R` mediante **Log-Loss ponderado** y **Brier Score ponderado** —esenciales porque `R/07` usa probabilidades calibradas continuas ($\Delta P$) y no solo etiquetas binarias—: `LightGBM_Completo` alcanza `LogLoss = 0.3917` y `Brier = 0.1241`, reduciendo significativamente el error probabilístico frente a `ElasticNet_Completo` (`LogLoss = 0.5222`, $\Delta = -0.1305$, $p = 0.001$; `Brier = 0.1720`).
- **Frase modelo de citación IEEE:**  
  > Dado que las simulaciones de política requieren probabilidades bien calibradas y no solo ordenamientos binarios, evaluamos todos los modelos mediante reglas de puntuación estrictamente propias —Log-Loss y Brier Score— [21] (`@gneiting2007strictly`), verificando que `LightGBM_Completo` reduce el Log-Loss ponderado en `-0.1305` respecto a `ElasticNet_Completo` (`0.3917` frente a `0.5222`, $p = 0.001$).

---

### `[22]` `@saito2015precision` — Saito & Rehmsmeier (2015), *PLOS ONE* (`10.1371/journal.pone.0118432`)
- **Sección IEEE:** Metodología.
- **Hallazgo o aporte real verificado:** Demuestra analítica y empíricamente que la curva ROC y su área bajo la curva (ROC-AUC) pueden proyectar una visión excesivamente optimista cuando existe desbalance de clases, dado que un volumen elevado de verdaderos negativos deprime la tasa de falsos positivos (FPR). En contraste, la curva **Precisión-Sensibilidad (Precision-Recall, PR)** refleja directamente la carga de falsos positivos y el valor predictivo positivo, resultando indispensable para evaluar clasificadores en escenarios desbalanceados o con subgrupos minoritarios.
- **Enlace exacto con nuestro proyecto ENA 2015–2025:** Sustenta la inclusión conjunta de **PR-AUC ponderado** junto a ROC-AUC en `R/05` y en la figura comparativa de curvas ROC/PR (`R/06b`), lo cual resulta particularmente relevante en la ENA donde la prevalencia comercial ponderada global es asimétrica (`38.45%` en Train, `43.24%` en Test 2025) y severamente minoritaria en departamentos andinos (p. ej., Puno `16.43%`): `LightGBM_Completo` logra `PR-AUC = 0.8898` [`0.8799–0.8986`] frente a `0.7811` en `ElasticNet_Completo` ($\Delta\text{PR-AUC} = +0.1087$, $p = 0.001$).
- **Frase modelo de citación IEEE:**  
  > Debido a la asimetría de clases en la participación comercial nacional (`43.24%` ponderado en Test 2025) y su marcada escasez en departamentos altoandinos (`16.43%` en Puno), complementamos el ROC-AUC con el área bajo la curva Precisión-Sensibilidad (PR-AUC), métrica más informativa sobre el costo de falsos positivos bajo desbalance [22] (`@saito2015precision`), donde `LightGBM_Completo` alcanza `0.8898` frente a `0.7811` de `ElasticNet_Completo` ($p = 0.001$).

---

---

## Sección III — Metodología (Parte 2: Métricas, Bootstrap y XAI, `[23]`–`[32]`)

### `[23]` `@chicco2020advantages` — Chicco & Jurman (2020), *BMC Genomics* (`10.1186/s12864-019-6413-7`)
- **Sección IEEE:** Metodología *(uso cruzado: Resultados)*.
- **Hallazgo o aporte real verificado:** Demuestra en seis escenarios sintéticos y datos reales que la exactitud (*Accuracy*) y el puntaje **F1** pueden producir evaluaciones peligrosamente optimistas en conjuntos desbalanceados (Accuracy sufre la paradoja de la clase mayoritaria; F1 ignora los verdaderos negativos y es asimétrico ante intercambio de clases). En cambio, el **Coeficiente de Correlación de Matthews (MCC)** —escala $[-1, +1]$, simétrico e invariante al intercambio de clases— integra las cuatro celdas de la matriz de confusión (TP, TN, FP, FN) y solo arroja valores altos cuando el clasificador acierta proporcionalmente en ambas clases.
- **Enlace exacto con nuestro proyecto ENA 2015–2025:** Justifica directamente la selección del umbral de decisión óptimo $\tau^*$ maximizando el **MCC ponderado** en `Valid 2024` (`R/04`, congelado para `Test 2025`: $\tau^* = 0.445$ en `LightGBM_Completo`, $0.440$ en `XGBoost_Completo`, $0.400$ en `ElasticNet_Completo`) y el uso de MCC como métrica binaria principal en `R/05`: `LightGBM_Completo` logra `MCC = 0.6432` [`0.6237–0.6617`] frente a `0.4712` de `ElasticNet_Completo` ($\Delta\text{MCC} = +0.1720$, $p = 0.001$) y `0.6364` de `XGBoost_Completo` ($\Delta\text{MCC} = +0.0068$, $p = 0.0290$), superando ampliamente la línea base mayoritaria (`Accuracy = 0.8257` vs. `0.5676`).
- **Frase modelo de citación IEEE:**  
  > Para seleccionar el punto de corte $\tau^*$ en `Valid 2024` y evaluar la clasificación binaria sin sesgo por prevalencia ni omisión de verdaderos negativos, empleamos el Coeficiente de Correlación de Matthews (MCC), demostrado como más informativo y simétrico que la exactitud y el F1 [23] (`@chicco2020advantages`); con $\tau^* = 0.445$ congelado, `LightGBM_Completo` alcanza un MCC ponderado de `0.6432` frente a `0.4712` de `ElasticNet_Completo` ($p = 0.001$).

---

### `[24]` `@vancalster2019calibration` — Van Calster et al. (2019), *BMC Medicine* (`10.1186/s12916-019-1466-7`)
- **Sección IEEE:** Metodología *(uso cruzado: Resultados)*.
- **Hallazgo o aporte real verificado:** Señala la **calibración** (acuerdo entre probabilidades absolutas predichas y frecuencias observadas) como el "talón de Aquiles" de la analítica predictiva, habitualmente eclipsada por medidas de discriminación como el AUC. Demuestra que modelos mal calibrados (por sobreajuste o heterogeneidad poblacional) inducen decisiones erróneas, y recomienda evaluar explícitamente la calibración mediante **curvas de calibración**, intercepto (*calibration-in-the-large*) y pendiente de calibración sobre conjuntos de validación externa suficientemente grandes en lugar de depender solo de pruebas globales como Hosmer-Lemeshow.
- **Enlace exacto con nuestro proyecto ENA 2015–2025:** Respalda la auditoría completa de calibración en `R/05` (`curvas_calibracion_deciles_test2025.csv`) y `R/06b` (`fig1`), indispensable porque `R/07` suma probabilidades continuas ($\Delta P$) para asignar presupuesto público: `LightGBM_Completo` presenta una pendiente casi unitaria (`Calib_Pendiente = 1.0079`, `Calib_Intercepto = 0.1279`, `ECE = 0.0159` ponderado y `0.0048` muestral) y `XGBoost_Completo` logra `Calib_Pendiente = 1.0170` (`ECE = 0.0147`), superando a `ElasticNet_Completo` (`Calib_Pendiente = 0.9430`, `ECE = 0.0238`).
- **Frase modelo de citación IEEE:**  
  > Dado que una alta discriminación no garantiza probabilidades fiables para la toma de decisiones, auditamos la calibración mediante curvas por deciles, intercepto, pendiente y error esperado de calibración (ECE) siguiendo las recomendaciones de Van Calster et al. [24] (`@vancalster2019calibration`); en Test 2025, `LightGBM_Completo` exhibe una pendiente prácticamente unitaria (`1.0079`) y un ECE ponderado de `0.0159` (`0.0048` muestral).

---

### `[25]` `@kish1992weighting` — Kish (1992), *Journal of Official Statistics*
- **Sección IEEE:** Metodología *(uso cruzado: Datos y Resultados)*.
- **Hallazgo o aporte real verificado:** Sistematiza las razones de la ponderación en encuestas complejas con probabilidades desiguales de selección ($\pi_i$) y cuantifica formalmente el compromiso sesgo-varianza mediante el **efecto de diseño por ponderación** $\text{Deff}_w = 1 + \text{CV}(w)^2$ y el **tamaño muestral efectivo** $n_{\text{eff}} = n / \text{Deff}_w$. Demuestra que, aunque los pesos corrigen el sesgo de selección/expansión, la variabilidad propia de los pesos infla inevitablemente la varianza muestral de los estimadores.
- **Enlace exacto con nuestro proyecto ENA 2015–2025:** Explica rigurosamente la diferencia en precisión observada entre nuestras evaluaciones **Ponderada (`FACTOR_PRODUCTOR`)** y **Muestral** en `R/05` (`metricas_test2025_6modelos_con_ic95.csv`): en `LightGBM_Completo`, el IC 95% del ROC-AUC ponderado (`[0.8894–0.9057]`, amplitud `0.0163`) es aproximadamente `3.5×` más amplio que el muestral (`[0.9037–0.9083]`, amplitud `0.0046`), y el del MCC ponderado (`[0.6237–0.6617]`) es `3.4×` más amplio que el muestral (`[0.6455–0.6566]`), reflejando el efecto de diseño de los factores de expansión heterogéneos del INEI.
- **Frase modelo de citación IEEE:**  
  > Conforme al principio del efecto de diseño por ponderación ($\text{Deff}_w = 1 + \text{CV}(w)^2$), corregir probabilidades desiguales de selección reduce el sesgo poblacional a costa de inflar la varianza muestral y reducir el tamaño efectivo [25] (`@kish1992weighting`); en nuestra evaluación Test 2025, este fenómeno explica por qué los intervalos de confianza al 95% ponderados por `FACTOR_PRODUCTOR` (`ROC-AUC: 0.8894–0.9057`) resultan cerca de 3.5 veces más amplios que los muestrales (`0.9037–0.9083`).

---

### `[26]` `@field2007bootstrapping` — Field & Welsh (2007), *JRSS: Series B* (`10.1111/j.1467-9868.2007.00593.x`)
- **Sección IEEE:** Metodología.
- **Hallazgo o aporte real verificado:** Provee la fundamentación teórica formal del remuestreo *bootstrap* en datos jerárquicos o conglomerados (*clustered data*), comparando el *cluster bootstrap*, esquemas en dos etapas y *bootstraps* residuales. Demuestra que el *bootstrap* ingenuo a nivel de observación destruye la correlación intra-conglomerado y subestima los errores estándar, mientras que el **cluster bootstrap** (remuestrear conglomerados completos con reemplazo preservando todas sus observaciones internas) garantiza estimaciones de varianza consistentes de forma no paramétrica bajo estructuras tanto de efectos aleatorios como de transformación.
- **Enlace exacto con nuestro proyecto ENA 2015–2025:** Sustenta directamente el diseño del *bootstrap* por conglomerados implementado en `R/05_evaluar_metricas_y_shap.R`: dado que los `158,721` cultivos de `Test 2025` se agrupan en `35,687` unidades agropecuarias (`LLAVE_UA`, promedio `4.45` cultivos/UA), el remuestreo se realiza a nivel de **UA completa** ($B = 1,000$ réplicas estratificadas por `REGION × CODIGO`), preservando intacta la correlación intra-finca.
- **Frase modelo de citación IEEE:**  
  > Dado que los `158,721` cultivos de `Test 2025` están anidados en `35,687` unidades agropecuarias (`LLAVE_UA`), un remuestreo ingenuo por fila subestimaría severamente la incertidumbre; por ello implementamos un *cluster bootstrap* no paramétrico de $B = 1,000$ réplicas remuestreando unidades agropecuarias completas —esquema teóricamente consistente para preservar la correlación intra-conglomerado [26] (`@field2007bootstrapping`)— estratificado por `REGION × CODIGO`.

---

### `[27]` `@cameron2008bootstrap` — Cameron, Gelbach & Miller (2008), *The Review of Economics and Statistics* (`10.1162/rest.90.3.414`)
- **Sección IEEE:** Metodología.
- **Hallazgo o aporte real verificado:** Demuestra en inferencia econométrica con errores agrupados que omitir la correlación intra-conglomerado produce errores estándar sesgados a la baja y tasas infladas de falsos positivos (sobre-rechazo de la hipótesis nula), y que los procedimientos de inferencia basados en *cluster bootstrap* ofrecen mejoras sustanciales de tamaño en muestras finitas respecto a aproximaciones asintóticas estándar.
- **Enlace exacto con nuestro proyecto ENA 2015–2025:** Respalda las **pruebas pareadas de hipótesis por cluster-bootstrap** en `R/05` (`comparacion_pareada_bootstrap_test2025.csv`, $B = 1,000$): sobre los mismos conglomerados `LLAVE_UA` remuestreados, probamos diferencias de desempeño entre modelos sin sobre-rechazo espúreo, confirmando diferencias altamente significativas entre `LightGBM_Completo` y `ElasticNet_Completo` ($\Delta\text{AUC} = +0.0854$, $\Delta\text{MCC} = +0.1720$, $\Delta\text{LogLoss} = -0.1305$; todos $p = 0.001$) y descartando diferencias espúreas en AUC entre `LightGBM_Completo` y `XGBoost_Completo` ($\Delta\text{AUC} = +0.0001$, $p = 0.8901$).
- **Frase modelo de citación IEEE:**  
  > Para evitar el sobre-rechazo de hipótesis nulas característico de la inferencia que ignora la dependencia intra-conglomerado [27] (`@cameron2008bootstrap`), contrastamos las diferencias pareadas entre modelos sobre las mismas `1,000` réplicas de *cluster bootstrap* por `LLAVE_UA`, confirmando que `LightGBM_Completo` supera significativamente a `ElasticNet_Completo` en todas las métricas ($p = 0.001$), mientras resulta estadísticamente indistinguible de `XGBoost_Completo` en ROC-AUC ($p = 0.8901$).

---

### `[28]` `@lundberg2017unified` — Lundberg & Lee (2017), *NeurIPS* (SHAP)
- **Sección IEEE:** Metodología *(uso cruzado: Resultados)*.
- **Hallazgo o aporte real verificado:** Introduce **SHAP (SHapley Additive exPlanations)**, unificando seis métodos de atribución aditiva de variables bajo la teoría de juegos cooperativos. Demuestra que los valores de Shapley constituyen la **única solución** que satisface simultáneamente tres axiomas fundamentales: **exactitud local (eficiencia)** ($\phi_0 + \sum_j \phi_j = f(x)$), **ausencia (*missingness*)** y **consistencia** (a diferencia de heurísticas previas como la ganancia de impureza o variantes de LIME que pueden violar la consistencia).
- **Enlace exacto con nuestro proyecto ENA 2015–2025:** Fundamenta la descomposición aditiva implementada en `R/06a_calcular_shap.R` para los 6 modelos y la auditoría empírica obligatoria del axioma de exactitud local (`max |sum(SHAP) + bias - margin| < 1e-4`), verificada con errores máximos de `5.31e-14` (`LightGBM`), `7.22e-06` (`XGBoost`) y `1.33e-15` (`ElasticNet` Linear SHAP exacto agrupado por variable).
- **Frase modelo de citación IEEE:**  
  > Para atribuir contribuciones marginales a nivel de cultivo con garantías teóricas de exactitud local y consistencia —propiedades que las importancias heurísticas de ganancia en árboles no aseguran—, aplicamos el marco axiomatizado SHAP [28] (`@lundberg2017unified`), verificando numéricamente la aditividad exacta en todos los modelos (`error máximo ≤ 7.22 × 10⁻⁶`).

---

### `[29]` `@lundberg2020local` — Lundberg et al. (2020), *Nature Machine Intelligence* (`10.1038/s42256-019-0138-9`)
- **Sección IEEE:** Metodología *(uso cruzado: Resultados)*.
- **Hallazgo o aporte real verificado:** Desarrolla **TreeSHAP**, un algoritmo exacto de tiempo polinómico para calcular valores de Shapley e interacciones locales en ensambles de árboles (LightGBM, XGBoost, Random Forests). Demuestra cómo agregar miles de explicaciones locales consistentes permite construir una comprensión global rica sin ocultar no linealidades, descubrir subgrupos de riesgo diferenciados, identificar factores de alta magnitud en colas y monitorear el desempeño y deriva de modelos a lo largo del tiempo.
- **Enlace exacto con nuestro proyecto ENA 2015–2025:** Sustenta directamente todo el módulo `R/06a`–`R/06b`: (1) cálculo exacto TreeSHAP nativo en C++ sobre el **100% de Test 2025 (`158,721` cultivos)** para `LightGBM` y `XGBoost` (`Completo` y `Ex-Ante`), (2) agregación local-a-global en gráficos *beeswarm* (`fig2`) y curvas de dependencia no lineal con cruces `SHAP = 0` (`fig3`), (3) desagregación por subgrupos territoriales y jurídicos (`REGION × CODIGO`, `fig5`), y (4) monitoreo temporal del perfil SHAP entre `Train (2015–2023)`, `Valid (2024)` y `Test (2025)` (`fig4`).
- **Frase modelo de citación IEEE:**  
  > Mediante el algoritmo exacto TreeSHAP en tiempo polinómico [29] (`@lundberg2020local`), calculamos atribuciones locales para el 100% de los `158,721` cultivos de `Test 2025` y las agregamos de lo local a lo global para identificar umbrales no lineales de comercialización, heterogeneidad entre regiones naturales y estabilidad temporal de determinantes entre 2015 y 2025.

---

### `[30]` `@aas2021explaining` — Aas, Jullum & Løland (2021), *Artificial Intelligence* (`10.1016/j.artint.2021.103502`)
- **Sección IEEE:** Metodología *(uso cruzado: Discusión / Limitaciones)*.
- **Hallazgo o aporte real verificado:** Demuestra que las aproximaciones estándar de Shapley que asumen independencia entre predictores evalúan combinaciones irreales de variables cuando existe colinealidad, distorsionando las atribuciones incluso en modelos lineales. Propone estimaciones condicionales conscientes de la dependencia y un marco formal para **agrupar valores de Shapley en bloques de variables dependientes** a fin de evitar atribuciones ruidosas o fragmentadas.
- **Enlace exacto con nuestro proyecto ENA 2015–2025:** Respalda dos decisiones técnicas y una salvedad metodológica clave de nuestro pipeline: (1) en `R/06a`, la **agrupación aditiva de Linear SHAP** sobre las `85`/`78` columnas codificadas (*one-hot* + indicadores) de `ElasticNet` hacia las `27`/`23` variables originales, y (2) en Discusión/Limitaciones, la lectura prudente del reparto de crédito entre predictores de escala fuertemente correlacionados (`P217_SUP_ha`, `PRODUCCION_KG`, `P104_SUP_ha`, `P1001A_TOTAL`), cuyo efecto conjunto auditamos explícitamente mediante la ablación `Completo` vs. `Ex-Ante` (donde el umbral de `P104_SUP_ha` pasa de `3.30 ha` a `0.83 ha` al retirar `P217_SUP_ha` y `PRODUCCION_KG`).
- **Frase modelo de citación IEEE:**  
  > Dado que las variables de escala agrícola (`P217_SUP_ha`, `PRODUCCION_KG`, `P104_SUP_ha` y `P1001A_TOTAL`) exhiben fuerte dependencia estadística, y considerando que la colinealidad afecta el reparto individual de valores de Shapley [30] (`@aas2021explaining`), agrupamos aditivamente los términos codificados en `ElasticNet` a nivel de variable original y auditamos la redistribución de crédito mediante la ablación `Completo` frente a `Ex-Ante`.

---

### `[31]` `@nogueira2018stability` — Nogueira, Sechidis & Brown (2018), *JMLR*
- **Sección IEEE:** Metodología *(uso cruzado: Resultados)*.
- **Hallazgo o aporte real verificado:** Establece una fundamentación estadística formal para cuantificar la **estabilidad** de rankings/selecciones de variables frente a perturbaciones de datos, demostrando que la inestabilidad suele reflejar sobreajuste y varianza muestral, mientras que una alta estabilidad aporta un eje independiente de validación (sin penalizar necesariamente la precisión predictiva) de que los determinantes descubiertos pertenecen a la distribución subyacente y no al ruido muestral.
- **Enlace exacto con nuestro proyecto ENA 2015–2025:** Respalda el bloque de auditoría de **estabilidad del ranking SHAP** en `R/06a` y `fig4` (`shap_estabilidad_spearman_modelos_y_periodos.csv`): demostramos robustez tanto **entre familias de algoritmos** (`LightGBM vs. XGBoost Completo`: Spearman $\rho = 0.9811$, $p = 2.40 \times 10^{-19}$, `10/10` en el Top-10; `LightGBM vs. ElasticNet Completo`: $\rho = 0.9237$, `9/10` en Top-10) como **a lo largo del tiempo** (`Train 2015–2023`, `Valid 2024` y `Test 2025`: $\rho \in [0.9891, 0.9994]$, con `100%` de solapamiento en el Top-5 y Top-10 en `LightGBM Completo`).
- **Frase modelo de citación IEEE:**  
  > Siguiendo el principio de evaluar la estabilidad de las variables seleccionadas como criterio independiente de reproducibilidad frente a perturbaciones muestrales [31] (`@nogueira2018stability`), verificamos que el ranking global SHAP es altamente invariante tanto entre algoritmos (`LightGBM` vs. `XGBoost`: $\rho = 0.9811$, `10/10` en el Top-10) como entre campañas temporales (`2015–2023`, `2024` y `2025`: $\rho \ge 0.9891$).

---

### `[32]` `@goldstein2015peeking` — Goldstein, Kapelner, Bleich & Pitkin (2015), *JCGS* (`10.1080/10618600.2014.907095`)
- **Sección IEEE:** Metodología *(uso cruzado: Resultados)*.
- **Hallazgo o aporte real verificado:** Introduce los gráficos de **Expectativa Condicional Individual (ICE)** como refinamiento desagregado de los gráficos de dependencia parcial (PDP). Demuestra que promediar respuestas marginales en un único PDP puede aplanar u ocultar interacciones fuertes y efectos heterogéneos de signo opuesto entre subgrupos, mientras que visualizar trayectorias individuales (variando una covariable y manteniendo constantes las demás por observación) expone con claridad las zonas de interacción y heterogeneidad.
- **Enlace exacto con nuestro proyecto ENA 2015–2025:** Fundamenta directamente el diseño individualizado tanto de las curvas de dependencia SHAP (`fig3`, `R/06b`, mostrando la nube de observaciones individuales junto a la tendencia suavizada) como del motor de simulación de palancas de `R/07`–`R/08` (`ej_02` y `ej_03`), donde evaluamos el cambio individual de probabilidad $\Delta P_i = \hat{P}(x_{i,\text{intervenido}}) - \hat{P}(x_{i,\text{base}})$ manteniendo fijas las demás covariables por cultivo y desagregando en 4 bandas de probabilidad base (revelando que el retorno marginal se concentra en la **Zona Gris** $[0.20, 0.445)$) y en 26 celdas `REGION × CODIGO × Área`.
- **Frase modelo de citación IEEE:**  
  > Debido a que los promedios agregados pueden enmascarar fuertes interacciones y respuestas heterogéneas entre observaciones [32] (`@goldstein2015peeking`), evaluamos las perturbaciones de cada palanca manteniendo constantes las covariables individuales de cada cultivo ($\Delta P_i$) y desagregamos las respuestas por bandas de probabilidad base, región natural y umbral de superficie, evidenciando que las mayores ganancias marginales se concentran en la Zona Gris ($P \in [0.20, 0.445)$).

---

## Secciones IV y V — Resultados, Discusión, Política Pública y Limitaciones (`[33]`–`[44]`)

### `[33]` `@carter2006economics` — Carter & Barrett (2006), *The Journal of Development Studies* (`10.1080/00220380500405261`)
- **Sección IEEE:** Discusión *(uso cruzado: Resultados y Política Pública)*.
- **Hallazgo o aporte real verificado:** Desarrolla el enfoque dinámico basado en activos para distinguir pobreza transitoria de **trampas estructurales de pobreza** con equilibrios múltiples. Formaliza el **umbral de Micawber**, un punto de inflexión crítico de activos por debajo del cual las familias quedan bloqueadas en un equilibrio bajo de subsistencia sin capacidad de acumulación autónoma, mientras que por encima pueden capitalizarse; concluye que las políticas efectivas deben identificar ese umbral y desplegar transferencias diferenciadas ("redes de carga") en lugar de ayudas uniformes.
- **Enlace exacto con nuestro proyecto ENA 2015–2025:** Provee la interpretación económica directa de los **umbrales críticos no lineales `SHAP = 0`** extraídos en `R/06a` (`P217_SUP_ha = 0.1154 ha`, `PRODUCCION_KG = 83.77 kg`, `P1001A_TOTAL = S/ 1,092.30`, `P104_SUP_ha = 3.30 ha` en `Completo` / `0.83 ha` en `Ex-Ante`), que operan como un análogo empírico del umbral de Micawber para la comercialización agrícola peruana, y fundamenta la regla de diferenciación del **Escenario 3** en `R/07` (paquete integral focalizado en cultivos $\ge 0.1154\text{ ha}$ y paquete de bajo costo debajo del umbral, elevando la tasa comercial ponderada de `40.62%` a `57.92%`, `+17.29 p.p.`, `1,807,967` cultivos convertidos).
- **Frase modelo de citación IEEE:**  
  > Los puntos de cruce exactos donde la contribución TreeSHAP cambia de signo (`P217_SUP_ha = 0.1154 ha`, `PRODUCCION_KG = 83.77 kg` y `P1001A_TOTAL = S/ 1,092.30`) constituyen una operacionalización empírica del umbral de activos de Micawber descrito en la teoría de trampas de pobreza [33] (`@carter2006economics`), respaldando intervenciones diferenciadas por escala como nuestro Escenario 3 (`+17.29 p.p.` en tasa comercial ponderada).

---

### `[34]` `@nakasone2013role` — Nakasone (2013), *AAEA* (`10.22004/ag.econ.150418`)
- **Sección IEEE:** Discusión *(uso cruzado: Resultados — Palancas de Política)*.
- **Hallazgo o aporte real verificado:** Mediante un experimento aleatorio controlado (RCT) en la **sierra central del Perú**, envía cotizaciones de precios agrícolas de mercados regionales vía mensajes SMS post-cosecha (en teléfonos restringidos únicamente a recibir los mensajes). Demuestra que el acceso a información de precios incrementó los precios de venta obtenidos en **13% a 14%** (especialmente en cultivos perecederos y hogares más aversos al riesgo) y **aumentó significativamente la probabilidad de vender comercialmente (margen extensivo)**, sin derrames significativos hacia vecinos no tratados.
- **Enlace exacto con nuestro proyecto ENA 2015–2025:** Convergencia empírica directa con nuestra palanca de menor costo en `R/07` (`simulacion_palancas_2025.csv`): activar `P707_1` (**Información de Precios de Venta**) genera un salto predictivo de **`+12.19 p.p.` ponderado en Zona Gris** (`+6.66 p.p.` en el total de elegibles), convirtiendo al **`35.80%`** de los cultivos elegibles en Zona Gris (`338,042` cultivos expandidos a nivel nacional) con un costo unitario clasificado como *Muy Bajo (Digital/Radio)*.
- **Frase modelo de citación IEEE:**  
  > El alto retorno simulado de la información de precios (`P707_1`: `+12.19 p.p.` ponderados en Zona Gris y `35.80%` de tasa de conversión, equivalentes a `338,042` cultivos expandidos) es altamente coherente con la evidencia experimental obtenida en la sierra central peruana, donde el envío de precios de mercado por SMS elevó los precios recibidos en 13%–14% e incrementó significativamente la participación comercial en el margen extensivo [34] (`@nakasone2013role`).

---

### `[35]` `@fabregas2019realizing` — Fabregas, Kremer & Schilbach (2019), *Science* (`10.1126/science.aay3038`)
- **Sección IEEE:** Discusión *(uso cruzado: Política Pública)*.
- **Hallazgo o aporte real verificado:** Revisión y metaanálisis en *Science* sobre asesoría agrícola digital a pequeños productores en países en desarrollo. Documenta que los mensajes digitales (SMS/voz) aumentan en promedio los rendimientos en **4%** y elevan en **22% las probabilidades (*odds*) de adoptar insumos recomendados** (fertilizantes, semillas), con costos marginales de transmisión cercanos a cero y relaciones beneficio-costo muy elevadas. Destaca fallas de mercado de bien público que justifican respaldo estatal y recomienda combinar extensión digital con ciencia de datos, personalización local y experimentación continua.
- **Enlace exacto con nuestro proyecto ENA 2015–2025:** Sustenta la viabilidad operativa y fiscal del **Escenario 1 (Conservador — Bajo Costo: Precios `P707_1` + Semilla Certificada `P214` en transitorios)** en `R/07` (`simulacion_escenarios_2025.csv`), que logra la mayor eficiencia de conversión de todo el estudio (**`90.76%` ponderada**, `+11.29 p.p.` en la tasa nacional de `40.62%` a `51.92%`, `1,180,834` cultivos convertidos), y refuerza la recomendación de desplegar alertas digitales de precios y semilla personalizada mediante focalización predictiva.
- **Frase modelo de citación IEEE:**  
  > Metaanálisis recientes sobre extensión agrícola digital confirman que la difusión móvil de información presenta costos marginales cercanos a cero, eleva en 22% las probabilidades de adopción de insumos y justifica provisión pública focalizada mediante ciencia de datos [35] (`@fabregas2019realizing`); este hallazgo respalda la alta eficiencia fiscal de nuestro Escenario 1 de bajo costo (`P707_1` + `P214`), que alcanza `90.76%` de conversión ponderada (`+11.29 p.p.` nacionales).

---

### `[36]` `@duflo2011nudging` — Duflo, Kremer & Robinson (2011), *American Economic Review* (`10.1257/aer.101.6.2350`)
- **Sección IEEE:** Discusión *(uso cruzado: Política Pública)*.
- **Hallazgo o aporte real verificado:** Modela y prueba experimentalmente en Kenia por qué pequeños agricultores sub-adoptan fertilizantes altamente rentables: el sesgo por el presente (*present bias*) interactuando con pequeños costos fijos de transacción provoca procrastinación desde la post-cosecha (cuando hay liquidez) hasta la siembra. Demuestra que pequeños incentivos acotados en el tiempo (como entrega gratuita inmediatamente después de la cosecha) incrementan significativamente la adopción y generan mayor bienestar agregado que subsidios masivos permanentes o el *laissez-faire*.
- **Enlace exacto con nuestro proyecto ENA 2015–2025:** Ayuda a interpretar el rendimiento moderado en aislamiento de `P238` (**Fertilizantes Químicos**: `+6.06 p.p.` ZG ponderado, `16.88%` conversión ZG, `361,953` cultivos expandidos) y `P240` (**Control Fitosanitario**: `+7.66 p.p.` ZG, `18.24%` conversión ZG, `375,195` expandidos) frente a paquetes focalizados (`Paq_Tecnologico`: `+17.24 p.p.` ZG, `48.36%` conv.; `R/07`), sugiriendo acompañar la oferta de insumos con mecanismos de entrega oportuna/compromiso post-cosecha dirigidos a la Zona Gris en lugar de subsidios indiscriminados.
- **Frase modelo de citación IEEE:**  
  > En línea con la evidencia conductual que muestra que pequeños incentivos oportunos post-cosecha superan en bienestar a subsidios generalizados de fertilizantes [36] (`@duflo2011nudging`), nuestras simulaciones indican que fertilizantes (`P238`, `+6.06 p.p.` en Zona Gris) y sanidad (`P240`, `+7.66 p.p.`) maximizan su retorno cuando se integran en paquetes focalizados (`Paq_Tecnologico`: `48.36%` de conversión en Zona Gris) y se restringen a productores bajo el umbral $\tau^* = 0.445$.

---

### `[37]` `@guirkinger2008credit` — Guirkinger & Boucher (2008), *Agricultural Economics* (`10.1111/j.1574-0862.2008.00334.x`)
- **Sección IEEE:** Discusión *(uso cruzado: Resultados — Auditoría de Palancas)*.
- **Hallazgo o aporte real verificado:** Con datos de panel de productores agrícolas en **Piura (norte del Perú)**, amplía el concepto de restricción crediticia incorporando tres formas de racionamiento no basado en precios: **racionamiento por cantidad**, **racionamiento por costos de transacción** y **racionamiento por riesgo** (agricultores que renuncian voluntariamente al crédito formal por temor a perder tierras u otros colaterales ante choques climáticos). Estima mediante regresión de cambio endógeno que las restricciones crediticias reducen el valor total de la producción agrícola regional en **26%**, concluyendo que inyectar liquidez por sí sola es insuficiente sin seguros ni simplificación operativa.
- **Enlace exacto con nuestro proyecto ENA 2015–2025:** Explica el modesto impacto predictivo aislado de nuestra palanca de referencia financiera `P901` (**Crédito Agropecuario**, `R/07`): apenas **`+3.64 p.p.` ponderado en Zona Gris** (`+2.22 p.p.` en elegibles, `10.34%` conversión ZG, `240,486` cultivos expandidos), muy por debajo de semilla certificada (`+29.77 p.p.`) e información de precios (`+12.19 p.p.`). En el contexto peruano, el crédito aislado sin reducción de riesgo productivo ni paquete tecnológico no basta para detonar comercialización en pequeños productores.
- **Frase modelo de citación IEEE:**  
  > El retorno predictivo moderado del crédito agropecuario aislado (`P901`: `+3.64 p.p.` ponderados en Zona Gris y `10.34%` de conversión) dialoga con evidencia previa en la agricultura peruana que cuantificó una pérdida del 26% del valor productivo por restricciones crediticias impulsadas por racionamiento de riesgo y costos de transacción [37] (`@guirkinger2008credit`), confirmando que la liquidez formal por sí sola resulta insuficiente sin instrumentos complementarios de mitigación de riesgo y paquetes productivos.

---

### `[38]` `@bernard2009reaching` — Bernard & Spielman (2009), *Food Policy* (`10.1016/j.foodpol.2008.08.001`)
- **Sección IEEE:** Discusión *(uso cruzado: Resultados — Auditoría Institucional)*.
- **Hallazgo o aporte real verificado:** Evalúa cooperativas de comercialización agrícola en Etiopía con encuestas nacionales de hogares y organizaciones, demostrando que los agricultores más pobres suelen quedar **excluidos de la membresía directa** por carecer de excedentes comercializables mínimos, que cuando participan tienden a ser marginados de la toma de decisiones (captura por élites) y que existe una **tensión estructural entre inclusión participativa y desempeño comercial**.
- **Enlace exacto con nuestro proyecto ENA 2015–2025:** Da soporte empírico directo a uno de los hallazgos contraintuitivos más relevantes de nuestra **auditoría institucional en `R/07`**: activar `P801` (**Asociatividad**) de forma aislada produce una variación condicional promedio de **`-1.74 p.p.` ponderado en Zona Gris** (`-1.18 p.p.` en elegibles, apenas `0.64%` de conversión ZG, `15,435` cultivos expandidos). La membresía asociativa por sí sola, sin superar primero el umbral mínimo de excedente productivo (`0.1154 ha` / `83.77 kg`), no convierte a productores de subsistencia en vendedores comerciales.
- **Frase modelo de citación IEEE:**  
  > Nuestra auditoría de palancas institucionales revela que la asociatividad aislada (`P801`) arroja un desplazamiento condicional nulo o levemente negativo en Zona Gris (`-1.74 p.p.`, `0.64%` de conversión), hallazgo consistente con evidencia empírica que muestra que las organizaciones de productores tienden a excluir a los agricultores más pobres carentes de excedente comercializable y enfrentan tensiones entre inclusión social y desempeño comercial [38] (`@bernard2009reaching`).

---

### `[39]` `@jayne2013input` — Jayne & Rashid (2013), *Agricultural Economics* (`10.1111/agec.12073`)
- **Sección IEEE:** Discusión *(uso cruzado: Política Pública y Asignación Presupuestal)*.
- **Hallazgo o aporte real verificado:** Sintetiza la evidencia de programas de subsidios a insumos en África subsahariana (absorbiendo en promedio **28.6%** del gasto público agrícola). Muestra que, aunque elevan la producción de corto plazo, sus costos totales frecuentemente superan los beneficios debido a bajas tasas de respuesta agronómica, **desplazamiento (*crowding out*) de mercados privados de insumos**, filtraciones hacia productores acomodados y el alto costo de oportunidad frente a inversión en I+D, riego e infraestructura; recomienda reformas hacia subsidios inteligentes y estrictamente focalizados.
- **Enlace exacto con nuestro proyecto ENA 2015–2025:** Respalda el principio rector de eficiencia fiscal de nuestros escenarios de asignación en `R/07` (`simulacion_escenarios_2025.csv`): imponer **`0%` de gasto en unidades ya comerciales ($P \ge 0.445$)** evita filtraciones y *crowding out*, mientras que priorizar el Top 20% por retorno marginal (`Escenario 1`) alcanza `90.76%` de eficiencia de conversión (`+11.29 p.p.`) frente a `56.92%` en paquetes más amplios (`Escenario 2`, Top 35%) o `62.19%` en asignación diferenciada por umbral SHAP (`Escenario 3`, Top 50%, `+17.29 p.p.`).
- **Frase modelo de citación IEEE:**  
  > La evidencia internacional sobre subsidios agrícolas advierte que las transferencias mal focalizadas desplazan mercados comerciales privados, filtran recursos hacia productores que ya operaban en el mercado y presentan relaciones costo-beneficio desfavorables [39] (`@jayne2013input`). Nuestros escenarios contrafactuales mitigan este riesgo imponiendo gasto cero sobre cultivos ya articulados ($P \ge 0.445$) y demostrando que la focalización guiada por retorno marginal y umbrales SHAP eleva la eficiencia de conversión entre `62.19%` (Escenario 3) y `90.76%` (Escenario 1).

---

### `[40]` `@rudin2019stop` — Rudin (2019), *Nature Machine Intelligence* (`10.1038/s42256-019-0048-x`)
- **Sección IEEE:** Discusión *(uso cruzado: Metodología y Gobernanza XAI)*.
- **Hallazgo o aporte real verificado:** Critica el uso rutinario de modelos de "caja negra" combinados con explicadores aproximados post-hoc en decisiones de alto impacto, señalando que las explicaciones subrogadas pueden ser infieles, inducir falsa confianza y ocultar errores de los datos. Argumenta que en muchos problemas tabulares estructurados la supuesta disyuntiva precisión-interpretabilidad es un mito, y promueve evaluar modelos intrínsecamente interpretables como punto de partida.
- **Enlace exacto con nuestro proyecto ENA 2015–2025:** Enmarca el contraste empírico directo que realizamos en `R/04`–`R/06a` en respuesta al planteamiento de Rudin: no asumimos a priori la superioridad de la caja negra, sino que **sometemos a prueba** un modelo intrínsecamente interpretable (`ElasticNet`) frente a `LightGBM` y `XGBoost`, demostrando que en la ENA **sí existe una brecha predictiva sustantiva y estadísticamente significativa** (`ΔAUC = +0.0854`, `ΔMCC = +0.1720`, `ΔLogLoss = -0.1305`, $p = 0.001$ en `Completo`; `ΔAUC = +0.0350`, $p = 0.001$ en `Ex-Ante`). Para mitigar los riesgos advertidos por Rudin, reemplazamos aproximaciones subrogadas por **TreeSHAP exacto** (error de aditividad `≤ 7.22e-06`) y auditamos su concordancia inter-modelo ($\rho = 0.9811$).
- **Frase modelo de citación IEEE:**  
  > Atendiendo la advertencia de que los modelos intrínsecamente interpretables deben evaluarse antes de adoptar arquitecturas complejas con explicaciones post-hoc [40] (`@rudin2019stop`), contrastamos `ElasticNet` frente a ensambles de árboles y verificamos que en la ENA persiste una ganancia estadísticamente significativa a favor de `LightGBM` (`+0.0854` en ROC-AUC y `+0.1720` en MCC, $p = 0.001$); para mitigar los riesgos de infidelidad de explicadores subrogados, empleamos TreeSHAP exacto verificado por aditividad y estabilidad inter-modelo ($\rho = 0.9811$).

---

### `[41]` `@hernan2019second` — Hernán, Hsu & Healy (2019), *CHANCE* (`10.1080/09332480.2019.1579578`)
- **Sección IEEE:** Discusión — Limitaciones *(uso cruzado: Metodología)*.
- **Hallazgo o aporte real verificado:** Clasifica rigurosamente las tareas de la ciencia de datos en tres categorías distintas —**Descripción**, **Predicción** y **Predicción Contrafactual (Inferencia Causal)**—, demostrando que cada una exige ingredientes, supuestos y herramientas diferentes. Advierte que una alta precisión predictiva con ML no valida automáticamente conclusiones causales sobre intervenciones sin incorporar conocimiento experto de dominio, estructura causal y control de confusores.
- **Enlace exacto con nuestro proyecto ENA 2015–2025:** Define con máxima honestidad científica la frontera metodológica de todo el manuscrito: los módulos `R/02b` (Descripción), `R/04`–`R/05` (Predicción Out-of-Time con `ROC-AUC = 0.8980`) y `R/06a` (interpretación del modelo predictivo) cumplen estrictamente las tareas 1 y 2; mientras que `R/07`–`R/08` se delimitan explícitamente como **simulaciones predictivas condicionales (*what-if* observacional)** para priorización de pilotos y no como estimaciones de efectos causales identificados bajo intervención externa.
- **Frase modelo de citación IEEE:**  
  > Conforme a la taxonomía que separa estrictamente descripción, predicción y predicción contrafactual causal en ciencia de datos [41] (`@hernan2019second`), nuestros modelos validados en Test 2025 resuelven con alta precisión la tarea predictiva de focalización, mientras que las simulaciones de palancas (`R/07`) deben interpretarse como análisis condicionales observacionales orientados al diseño de pilotos y no como efectos causales identificados.

---

### `[42]` `@fafchamps2005selling` — Fafchamps & Hill (2005), *AJAE* (`10.1111/j.1467-8276.2005.00758.x`)
- **Sección IEEE:** Discusión *(uso cruzado: Resultados)*.
- **Hallazgo o aporte real verificado:** Analiza la decisión de productores agrícolas (café en Uganda) entre vender en chacra (*farmgate*, menor precio sin costo de transporte) o trasladarse a mercados regionales (mayor precio con costo fijo de transporte y tiempo). Demuestra que trasladarse al mercado responde a cálculos microeconómicos racionales de **volumen cosechado (economías de escala para amortizar el transporte)**, **proximidad al mercado** y **liquidez/costo de oportunidad del tiempo**, descartando hipótesis conductuales de autocontrol.
- **Enlace exacto con nuestro proyecto ENA 2015–2025:** Ilumina dos resultados clave de `R/06a` y `R/07`: (1) el liderazgo absoluto de los predictores de volumen/escala (`PRODUCCION_KG` con umbral `83.77 kg` y `P217_SUP_ha` con umbral `0.1154 ha`) junto a las brechas espaciales de comercialización (Costa `59.94%` y Selva `58.04%` frente a Sierra `37.15%`, donde los costos fijos de traslado son severos), y (2) por qué intervenciones puramente informativas de manejo (`P701` Capacitación `-0.83 p.p.`, `P704` Asistencia Técnica `-0.02 p.p.`) fracasan por sí solas cuando el productor no alcanza el volumen físico mínimo necesario para amortizar el transporte al mercado.
- **Frase modelo de citación IEEE:**  
  > El predominio del volumen cosechado (`PRODUCCION_KG`, umbral `83.77 kg`) y la superficie (`P217_SUP_ha`, `0.1154 ha`) sobre las intervenciones aisladas de capacitación (`P701`: `-0.83 p.p.`) o asistencia técnica (`P704`: `-0.02 p.p.`) concuerda con la evidencia microeconómica de que el acceso rentable a mercados exige volúmenes suficientes para amortizar costos fijos de transporte y tiempo [42] (`@fafchamps2005selling`).

---

### `[43]` `@athey2019machine` — Athey & Imbens (2019), *Annual Review of Economics* (`10.1146/annurev-economics-080217-053433`)
- **Sección IEEE:** Discusión — Trabajo Futuro *(uso cruzado: Metodología)*.
- **Hallazgo o aporte real verificado:** Revisa los métodos de ML esenciales para economistas, diferenciando predicción pura de inferencia causal y mostrando por qué insertar predicciones ML de forma ingenua (*plug-in*) genera sesgo de regularización e inferencia inválida. Presenta la frontera híbrida de **Double/Debiased Machine Learning (DML)** para efectos promedio en alta dimensión, **árboles/bosques causales** para efectos heterogéneos del tratamiento (HTE) y aprendizaje de **reglas óptimas de política pública**.
- **Enlace exacto con nuestro proyecto ENA 2015–2025:** Traza la hoja de ruta metodológica exacta para la siguiente fase del estudio (sección de Limitaciones y Trabajo Futuro): aprovechar que la ENA se enlaza crecientemente con registros administrativos y paneles de beneficiarios MIDAGRI (`PP 0121`) para migrar desde reglas de asignación basadas en sensibilidad predictiva (`R/07`) hacia estimación de efectos causales mediante **Double/Debiased ML** y aprendizaje de reglas óptimas de política (*optimal policy learning*).
- **Frase modelo de citación IEEE:**  
  > Como extensión natural orientada a inferencia causal y asignación óptima de política pública, trabajos futuros podrán integrar paneles longitudinales o registros de asignación del PP 0121 empleando métodos híbridos de *Double/Debiased Machine Learning* y aprendizaje de reglas óptimas de política que corrigen el sesgo de regularización del uso *plug-in* de predictores ML [43] (`@athey2019machine`).

---

### `[44]` `@wager2018estimation` — Wager & Athey (2018), *JASA* (`10.1080/01621459.2017.1319839`)
- **Sección IEEE:** Discusión — Trabajo Futuro *(uso cruzado: Limitaciones)*.
- **Hallazgo o aporte real verificado:** Introduce los **Bosques Causales (*Causal Forests*)**, construidos a partir de árboles honestos (separando submuestras para definir particiones y para estimar efectos en hojas) con submuestreo sin reemplazo bajo inconfundibilidad. Demuestra teóricamente consistencia puntual y **normalidad asintótica** del estimador del Efecto Promedio Condicional del Tratamiento $\tau(x) = \mathbb{E}[Y(1) - Y(0) \mid X = x]$, habilitando por primera vez intervalos de confianza asintóticamente válidos en bosques aleatorios y superando en potencia al emparejamiento clásico en alta dimensión.
- **Enlace exacto con nuestro proyecto ENA 2015–2025:** Complementa directamente `[43]` en la sección de Trabajo Futuro: constituye la metodología indicada para estimar con intervalos de confianza válidos el **CATE** $\hat{\tau}(x)$ de cada palanca priorizada por nuestro estudio (`P707_1`, `P214`, `P238`, `P240`) a través de las 26 celdas `REGION × CODIGO × Área` cuando se disponga de asignación experimental o cuasi-experimental en programas del MIDAGRI.
- **Frase modelo de citación IEEE:**  
  > Asimismo, la disponibilidad futura de pilotos aleatorizados o diseños cuasi-experimentales sobre las palancas priorizadas (`P707_1`, `P214`, `P238` y `P240`) permitirá estimar efectos causales heterogéneos $\hat{\tau}(x)$ con intervalos de confianza asintóticamente válidos mediante bosques causales honestos (*Causal Forests*) [44] (`@wager2018estimation`), validando causalmente la segmentación territorial y de escala obtenida en el presente estudio.

---

## Verificación final de integridad (`44 / 44`)

- **Citas verificadas vía `search_web`:** `44 / 44` (`[1]` `@barrett2008smallholder` hasta `[44]` `@wager2018estimation`), cero citas inventadas o sin respaldo bibliográfico.
- **Correspondencia 1:1 con [`referencias_ena.bib`](referencias_ena.bib):** Exacta en orden numérico IEEE `[1]`–`[44]` y claves `@citekey`.
- **Auditoría contra `R/00`–`R/08` y `results/`:** Todas las cifras (`1,267,692` cultivos, `158,721` filas y `35,687` UA en Test 2025, `43.24%` observado / `40.62%` base predicha, `ROC-AUC = 0.8980`, `PR-AUC = 0.8898`, `MCC = 0.6432`, `Calib_Pendiente = 1.0079`, `ECE = 0.0159`, $\rho = 0.9811$, umbrales `SHAP = 0`, retornos de las 11 palancas y los 3 escenarios) verificadas directamente contra los CSV finales del pipeline.

