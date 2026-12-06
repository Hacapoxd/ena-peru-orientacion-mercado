# INFORME 4.5-DIAG — Diagnóstico de valores extremos de `P217_SUP_ha`, `P104_SUP_ha` y `PRODUCCION_KG` (solo lectura, `ANIO <= 2023`)

**Fecha:** 2026-12-06  
**Norma:** `docs/DECISIONES_VARIABLES_ENA.md` v1.1.2 (pendiente **P2**: regla de rendimiento `kg/ha` por cultivo).  
**Alcance:** diagnóstico puramente descriptivo (**solo lectura**, sin aplicar reglas ni proponer umbral final, sin commits ni cambios en código/bases).  
**Protocolo anti-fuga:** todas las consultas se ejecutaron exclusivamente sobre la vista temporal `d = SELECT * EXCLUDE (ORIENTACION_MERCADO) FROM read_parquet(...) WHERE ANIO <= 2023`. Nunca se leyó ni calculó nada con `ORIENTACION_MERCADO`; ninguna fila de `2024` ni `2025` fue leída ni impresa; todas las salidas pasaron `stopifnot(max(ANIO) <= 2023L)` y `stopifnot(!("ORIENTACION_MERCADO" %in% names(df)))`.

---

## 1. Controles iniciales (C1–C3), aserciones anti-fuga y verificación de uniones (salida literal)

```text
=== C1: git log --oneline -1 ===
e658afa chore(lint): desactivar object_usage_linter (falsos positivos con targets)
=== C2: git status --short ===
?? diagnosticos/INFORME_4_4_CIERRE.md
```

```text
=== ASERCION ANTI-FUGA VISTA 'd' ===
 n_filas min_anio max_anio
  908182     2015     2023

=== C3a: Columnas del parquet (data/processed/ena_dataset_modelo.parquet) ===
Total (39): ID_FILA_CULTIVO, ANIO, CCDD, CCPP, CCDI, UPM, ID_UA, UA, P204_COD, P204_NOM, PESO, ORIENTACION_MERCADO, P104_SUP_ha, NUM_PARCELAS, P111_1, P204_TIPO, P208, P212, P213, P214, P236, P238, P240, P301A_3, P701, P704, P801, P901, P905, P1103, P1104_A, P1105, P1106, P101, REGION, P217_SUP_ha, PRODUCCION_KG, P1001A_TOTAL, P707_1

=== C3b: Columnas de arm.ua_armonizado ===
Total (21): ANIO, CCDD, CCPP, CCDI, UPM, ID_UA, UA, P104_SUP_ha, NUM_PARCELAS, P111_1, C09, P301A_3, P701, P704, P801, P901, P905, P101, REGION, P1001A_TOTAL, P707_1

=== C3c: Columnas de arm.cultivo_armonizado ===
Total (41): ID_FILA_CULTIVO, ANIO, CCDD, CCPP, CCDI, UPM, ID_UA, UA, P204_COD, P204_NOM, P219_UM, PESO, C09, ORIENTACION_MERCADO, P104_SUP_ha, NUM_PARCELAS, P111_1, P204_TIPO, P208, P212, P213, P214, P236, P238, P240, P301A_3, P701, P704, P801, P901, P905, P1103, P1104_A, P1105, P1106, P101, REGION, P217_SUP_ha, PRODUCCION_KG, P1001A_TOTAL, P707_1

=== C3d: Columnas P219_* y C09 presentes en ena_armonizado.duckdb ===
  arm.cultivos_superficie_armonizado   (13 cols) -> C09/P219: (ninguna)
  arm.cultivo_armonizado               (41 cols) -> C09/P219: P219_UM, C09
  arm.insumos_cap200e_armonizado       (12 cols) -> C09/P219: (ninguna)
  arm.titular_armonizado               (11 cols) -> C09/P219: (ninguna)
  arm.ua_armonizado                    (21 cols) -> C09/P219: C09

=== C3e: Verificacion de uniones sobre 'd' (ANIO <= 2023) ===
                                                 union filas_antes filas_despues conserva_exacto
          d LEFT JOIN arm.ua_armonizado (llave 7 cols)      908182        908182            TRUE
         d INNER JOIN arm.ua_armonizado (llave 7 cols)      908182        908182            TRUE
  d LEFT JOIN arm.cultivo_armonizado (ID_FILA_CULTIVO)      908182        908182            TRUE
 d INNER JOIN arm.cultivo_armonizado (ID_FILA_CULTIVO)      908182        908182            TRUE
Diferencias C09 entre ua_armonizado y cultivo_armonizado: 0
```

- **Identificación de columnas y llaves:** `C09` vive en `arm.ua_armonizado` y `arm.cultivo_armonizado` (`0` diferencias); la llave de unión `parquet <-> ua_armonizado` es `(ANIO, CCDD, CCPP, CCDI, UPM, ID_UA, UA)`; `P219_UM` vive en `arm.cultivo_armonizado` (unión 1:1 por `ID_FILA_CULTIVO`). **`P219_CANT_1` y `P219_CANT_2` no existen en ninguna tabla de `ena_armonizado.duckdb`** (solo existen en `ena_raw` dentro de `ena_v2.duckdb`, fuera de las fuentes permitidas en esta tarea; ver §7).

---

## 2. D1 — `P217_SUP_ha` (`ANIO <= 2023`, `diagnosticos/72_diag_45_d1_d2_superficies.R`)

### D1a. Distribución por año (`45_d1a_p217_por_anio.csv`)

| Año | `n_total` | `n_no_na` | `n > 50` | `n > 10` | `p50` | `p99` | `max` |
|---|---:|---:|---:|---:|---:|---:|---:|
| 2015 | 100,061 | 100,061 | 4 | 287 | 0.1000 | 5.0 | 221.70 |
| 2016 | 116,527 | 116,527 | 3 | 342 | 0.0800 | 5.0 | 60.00 |
| 2017 | 120,029 | 120,029 | 3 | 319 | 0.0620 | 5.0 | 500.00 |
| 2018 | 117,294 | 117,245 | 10 | 353 | 0.0660 | 5.0 | 216.00 |
| 2019 | 115,757 | 115,750 | 14 | 362 | 0.0625 | 5.0 | 250.00 |
| 2021 | 121,660 | 121,658 | 10 | 389 | 0.0800 | 5.2 | 200.00 |
| 2022 | 105,066 | 105,066 | 8 | 509 | 0.1000 | 7.0 | 250.00 |
| 2023 | 111,788 | 111,788 | 22 | 1,074 | 0.1970 | 10.0 | 297.31 |

### D1b. Top 30 filas por `P217_SUP_ha` (`45_d1b_p217_top30.csv`)

| # | Año | `P204_NOM` | `P217_SUP_ha` | `P104_SUP_ha` | `C09` | `c09_nulo` | `PESO` |
|---:|---|---|---:|---:|---:|---|---:|
| 1 | 2017 | PASTO NATURAL MANEJADO | 500.00 | 1800.000 | 11.750 | FALSE | 27.6514 |
| 2 | 2023 | PASTO NATURAL MANEJADO | 297.31 | 440.000 | NA | TRUE | 1.1679 |
| 3 | 2019 | PASTO NATURAL MANEJADO | 250.00 | 2356.000 | NA | TRUE | 47.7019 |
| 4 | 2022 | CEBADA GRANO | 250.00 | 15.240 | NA | TRUE | 63.0884 |
| 5 | 2015 | PASTO NATURAL MANEJADO | 221.70 | 230.700 | 28.000 | FALSE | 22.9619 |
| 6 | 2018 | PASTO NATURAL MANEJADO | 216.00 | 216.000 | NA | TRUE | 47.7019 |
| 7 | 2021 | PASTO NATURAL MANEJADO | 200.00 | 700.000 | NA | TRUE | 10.7087 |
| 8 | 2021 | PASTO NATURAL MANEJADO | 200.00 | 520.000 | NA | TRUE | 10.7087 |
| 9 | 2021 | PASTO NATURAL MANEJADO | 200.00 | 320.000 | NA | TRUE | 183.0863 |
| 10 | 2021 | PASTO NATURAL MANEJADO | 200.00 | 600.000 | NA | TRUE | 183.0863 |
| 11 | 2023 | PASTO NATURAL MANEJADO | 200.00 | 650.500 | NA | TRUE | 1.3253 |
| 12 | 2019 | MAIZ AMARILLO DURO | 190.00 | 300.000 | 2.092 | FALSE | 6.8333 |
| 13 | 2023 | PASTO NATURAL MANEJADO | 170.00 | 400.000 | NA | TRUE | 1.1092 |
| 14 | 2021 | PASTO NATURAL MANEJADO | 150.00 | 500.000 | NA | TRUE | 10.7087 |
| 15 | 2021 | PASTO NATURAL MANEJADO | 148.98 | 150.000 | NA | TRUE | 183.0863 |
| 16 | 2019 | PASTO NATURAL MANEJADO | 145.00 | 198.000 | 2.000 | FALSE | 22.9619 |
| 17 | 2023 | PASTO BRIZANTHA | 135.90 | 158.100 | 37.000 | FALSE | 9.1618 |
| 18 | 2018 | PASTO NATURAL MANEJADO | 130.00 | 238.000 | 2.000 | FALSE | 26.7889 |
| 19 | 2019 | PASTO NATURAL MANEJADO | 115.00 | 120.000 | 0.600 | FALSE | 22.9619 |
| 20 | 2023 | ARROZ CASCARA | 115.00 | 120.000 | 1.430 | FALSE | 115.3186 |
| 21 | 2023 | ARROZ CASCARA | 115.00 | 120.000 | 1.430 | FALSE | 115.3186 |
| 22 | 2022 | PASTO NATURAL MANEJADO | 107.50 | 112.000 | 4.000 | FALSE | 21.7944 |
| 23 | 2019 | PASTO NATURAL MANEJADO | 101.30 | 145.500 | NA | TRUE | 47.7019 |
| 24 | 2019 | PASTO NATURAL MANEJADO | 101.00 | 262.000 | NA | TRUE | 47.7019 |
| 25 | 2018 | PASTO NATURAL MANEJADO | 100.00 | 200.000 | 15.500 | FALSE | 22.9619 |
| 26 | 2019 | PASTO NATURAL MANEJADO | 100.00 | 200.000 | 15.000 | FALSE | 27.6514 |
| 27 | 2021 | PASTO NATURAL MANEJADO | 100.00 | 520.000 | NA | TRUE | 10.7087 |
| 28 | 2022 | PASTO NATURAL MANEJADO | 100.00 | 148.000 | NA | TRUE | 21.7944 |
| 29 | 2022 | PASTO BRIZANTA | 100.00 | 135.656 | 19.000 | FALSE | 44.5895 |
| 30 | 2023 | PASTO NATURAL MANEJADO | 99.40 | 150.000 | NA | TRUE | 21.2068 |

### D1c. Filas con `P217 > 50` según `C09` (`45_d1c_p217_gt50_por_c09.csv`)
Total `2015–2023`: **`74` filas** con `P217_SUP_ha > 50` -> **`31` en UA con `C09` nulo**, **`43` en UA con `C09 <= 50` no nulo**, y **`0` en UA con `C09 > 50`**.
Por año (`n_gt50 = c09_nulo + c09_le50`): `2015: 4 (0+4)`, `2016: 3 (0+3)`, `2017: 3 (0+3)`, `2018: 10 (3+7)`, `2019: 14 (6+8)`, `2021: 10 (8+2)`, `2022: 8 (5+3)`, `2023: 22 (9+13)`.

### D1d. `P217 > C09` y `P217 > 10 * P104_SUP_ha` (`45_d1d_*.csv`)
- `P217 > C09` (`C09` no nulo): `2015: 7,349`, `2016: 9,778`, `2017: 7,229`, `2018: 7,402`, `2019: 9,162`, `2021: 10,344`, `2022: 8,019`, `2023: 8,153` (**total `67,436` filas**).
- `P217 > 10 * P104_SUP_ha`: **`0`** en `2015–2021` y `2023`; **`3` filas en `2022`**:

| Año | `ID_FILA_CULTIVO` | `CCDD` | `P204_NOM` | `P217_SUP_ha` | `P104_SUP_ha` | `C09` | `P217/P104` | `PRODUCCION_KG` | `PESO` |
|---|---:|---|---|---:|---:|---:|---:|---:|---:|
| 2022 | 733782 | 09 | CEBADA GRANO | 250.000 | 15.24 | NA | 16.40 | 60,000 | 63.0884 |
| 2022 | 713578 | 04 | MAIZ CHOCLO | 1.000 | 0.03 | 0.030 | 33.33 | 10,000 | 53.1536 |
| 2022 | 698765 | 01 | PASTO KIKUYO | 0.276 | 0.02 | 0.009 | 13.80 | 6,000 | 33.7213 |

---

## 3. D2 — `P104_SUP_ha` (`ANIO <= 2023`, `45_d2*.csv`)

### D2a. Distribución por año (nivel fila-cultivo en `d` y nivel UA única)

| Año | `p50` fila (UA) | `p99` fila (UA) | `max` | `n > 50` fila (UA) | `n > 500` fila (UA) |
|---|---:|---:|---:|---:|---:|
| 2015 | 2.00 (1.50) | 82.00 (78.00) | 4,310.000 | 2,463 (494) | 76 (16) |
| 2016 | 2.00 (1.65) | 94.99 (80.00) | 1,580.000 | 2,999 (528) | 101 (15) |
| 2017 | 2.00 (1.73) | 87.00 (80.00) | 2,000.000 | 3,245 (566) | 116 (20) |
| 2018 | 2.00 (1.60) | 80.00 (80.00) | 1,582.000 | 3,004 (581) | 57 (10) |
| 2019 | 2.00 (1.54) | 86.00 (93.74) | 2,356.000 | 2,820 (619) | 95 (21) |
| 2021 | 2.05 (1.88) | 78.00 (77.00) | 14,004.500 | 2,968 (550) | 112 (19) |
| 2022 | 2.12 (1.80) | 80.00 (76.00) | 2,011.000 | 2,286 (511) | 32 (10) |
| 2023 | 4.27 (3.75) | 130.00 (139.43) | 4,689.672 | 4,974 (1,189) | 185 (40) |

### D2b. Top 20 filas (y top 20 UAs únicas en `45_d2b_p104_top20_uas.csv`) por `P104_SUP_ha`

| # | Año | `CCDD` | `ID_FILA` | `P204_NOM` | `P104_SUP_ha` | `C09` | `P104/C09` |
|---:|---|---|---:|---|---:|---:|---:|
| 1–3 | 2021 | 17 | 656772–774 | AGUAJE, LIMON ACIDO, YUCA (3 filas, 1 UA) | 14,004.500 | 35.660 | 392.72 |
| 4 | 2023 | 10 | 859524 | PAPA NATIVA | 4,689.672 | 0.158 | 29,681.47 |
| 5–6 | 2015 | 17 | 67608–609 | CASTAÑA (2 filas, 1 UA) | 4,310.000 | 16.000 | 269.38 |
| 7 | 2019 | 04 | 475590 | PASTO NATURAL MANEJADO | 2,356.000 | NA | NA |
| 8–14 | 2022 | 17 | 764827–833 | CASTAÑA, PLATANO×2, ARROZ, MAIZ×2, YUCA (7 filas, 1 UA) | 2,011.000 | 12.136 | 165.71 |
| 15–16 | 2022 | 18 | 770600–601 | OREGANO (2 filas, 1 UA) | 2,000.280 | 0.060 | 33,338.00 |
| 17 | 2017 | 04 | 239438 | AVENA FORRAJERA | 2,000.000 | NA | NA |
| 18–20 | 2017 | 22 | 324817–819 | PLATANO, CACAO, PASTO BRIZANTA (3 de 6 filas, 1 UA) | 2,000.000 | 36.000 | 55.56 |

*(Nota: en el top 20 de UAs únicas `45_d2b_p104_top20_uas.csv`, `12` de `20` corresponden a `CCDD = 17` Madre de Dios; la razón máxima `P104/C09` es `133,333.33` en una UA de `2022` con `P104 = 1,600 ha` y `C09 = 0.012 ha`.)*

### D2c. Filas y UAs con `P104_SUP_ha < C09` (`45_d2c_p104_lt_c09_anio.csv`)
| Año | 2015 | 2016 | 2017 | 2018 | 2019 | 2021 | 2022 | 2023 | Total |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Filas `P104 < C09` | 1,191 | 419 | 273 | 8 | 78 | 87 | 130 | 0 | **2,186** |
| UAs `P104 < C09` | 390 | 102 | 76 | 5 | 19 | 24 | 34 | 0 | **650** |
| `max(C09 - P104)` ha | 12.00 | 14.00 | 3.70 | 0.00 | 6.93 | 7.00 | 9.38 | NA | 14.00 |

---

## 4. D3 — `PRODUCCION_KG` y rendimiento `kg/ha` (`ANIO <= 2023`, `diagnosticos/73_diag_45_d3_d5_rendimientos.R`)

- **Correspondencia código-nombre en `d`:** existen **`462`** códigos `P204_COD` distintos y **`597`** pares `(P204_COD, P204_NOM)` (variaciones ortográficas entre años para el mismo código, ej. `PASTO BRIZANTHA` / `PASTO BRIZANTA`). Para no fragmentar un cultivo, las estadísticas se agrupan por `P204_COD` con su `P204_NOM` modal.

### D3a. Nulos de `P217_SUP_ha` y `PRODUCCION_KG` por año (`45_d3a_na_rendimiento_anio.csv`)
- `P217_SUP_ha = 0`: **`0`** en todos los años. `PRODUCCION_KG IS NULL`: **`0`** en todos los años.
- `P217_SUP_ha IS NULL` (= rendimiento no definido): **`58` filas en total** (`2018: 49`, `2019: 7`, `2021: 2`; `0` en `2015, 2016, 2017, 2022, 2023`). Filas con rendimiento definido: **`908,124`**.

### D3b. Top 40 cultivos por `n` (de `294` cultivos con `n >= 50`, `905,780` filas; CSV completo en `45_d3b_rendimiento_cultivos_n50.csv`)

| `COD` | Cultivo | `n` | `p1` | `p5` | `p50` | `p95` | `p99` | `p99.9` | `max` |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|
| 2108 | MAIZ AMILACEO | 73,614 | 250.00 | 417.65 | 1,052.63 | 2,530.00 | 4,000.00 | 8,000.00 | 12,345.68 |
| 1401 | ALFALFA | 58,085 | 6,375.00 | 9,100.00 | 24,000.00 | 63,820.00 | 97,199.19 | 137,474.39 | 480,000.00 |
| 1171 | PLATANO | 52,298 | 1,500.00 | 3,000.00 | 9,444.44 | 18,750.00 | 29,000.80 | 43,115.03 | 133,333.33 |
| 2612 | PAPA BLANCA | 50,253 | 2,300.00 | 3,500.00 | 9,600.00 | 24,000.00 | 35,353.54 | 45,454.55 | 80,500.00 |
| 2107 | MAIZ AMARILLO DURO | 28,222 | 500.00 | 800.00 | 2,066.67 | 9,000.00 | 10,769.23 | 13,073.94 | 14,285.71 |
| 1203 | CAFE PERGAMINO | 27,344 | 120.00 | 200.00 | 600.00 | 1,359.97 | 1,916.67 | 2,744.04 | 4,666.67 |
| 1162 | PALTO | 26,075 | 1,200.00 | 2,142.86 | 7,031.25 | 16,000.00 | 25,000.00 | 37,500.00 | 50,000.00 |
| 2615 | PAPA NATIVA | 24,340 | 1,150.00 | 1,800.00 | 6,666.67 | 13,800.00 | 18,750.00 | 27,330.50 | 47,916.67 |
| 2101 | ARROZ CASCARA | 21,634 | 1,050.87 | 1,750.00 | 7,289.44 | 12,121.21 | 13,685.35 | 15,151.52 | 17,197.06 |
| 1476 | RYE GRASS | 19,396 | 4,000.00 | 6,899.14 | 21,428.57 | 50,000.00 | 70,200.00 | 120,000.00 | 180,000.00 |
| 2701 | AVENA FORRAJERA | 19,124 | 2,500.00 | 3,125.00 | 10,000.00 | 20,400.00 | 27,000.00 | 40,000.00 | 200,752.00 |
| 2620 | YUCA | 18,487 | 1,920.00 | 3,333.33 | 9,677.42 | 15,000.00 | 20,000.00 | 30,000.00 | 50,000.00 |
| 2113 | TRIGO | 18,267 | 219.87 | 368.00 | 960.00 | 2,000.00 | 3,030.30 | 6,060.61 | 12,500.00 |
| 2104 | CEBADA GRANO | 18,258 | 200.00 | 400.00 | 1,111.11 | 2,125.00 | 2,913.66 | 4,312.50 | 9,660.00 |
| 2505 | HABA GRANO SECO | 18,101 | 230.00 | 400.00 | 1,000.00 | 2,000.00 | 3,000.00 | 4,636.00 | 6,969.70 |
| 1147 | MANGO | 17,596 | 2,000.00 | 3,000.00 | 7,500.00 | 18,750.00 | 25,000.00 | 40,000.00 | 48,484.85 |
| 1159 | PACAE | 15,528 | 1,061.80 | 2,000.00 | 6,000.00 | 12,500.00 | 18,000.00 | 35,443.44 | 45,000.00 |
| 1202 | CACAO | 15,424 | 120.00 | 200.00 | 600.00 | 1,200.00 | 1,750.00 | 2,500.00 | 4,800.00 |
| 1156 | NARANJO | 15,371 | 2,000.00 | 3,000.00 | 8,000.00 | 19,359.46 | 26,666.67 | 45,000.00 | 60,000.00 |
| 2109 | MAIZ CHOCLO | 12,339 | 1,219.93 | 2,142.25 | 6,083.33 | 15,000.00 | 20,246.94 | 25,788.18 | 37,500.00 |
| 1140 | LIMON ACIDO | 10,264 | 1,200.00 | 2,047.64 | 7,200.00 | 15,000.00 | 22,437.00 | 38,294.80 | 48,240.00 |
| 1149 | MANZANO | 9,707 | 1,000.00 | 2,000.00 | 5,666.67 | 17,777.78 | 23,958.04 | 28,491.49 | 30,000.00 |
| 2111 | QUINUA | 9,017 | 150.00 | 300.00 | 920.00 | 2,133.33 | 3,333.33 | 4,799.87 | 20,735.62 |
| 1477 | TREBOL | 8,419 | 5,000.00 | 7,500.00 | 18,000.00 | 50,000.00 | 96,574.36 | 144,000.00 | 153,000.00 |
| 1152 | MELOCOTONERO | 8,224 | 1,000.00 | 1,600.00 | 5,000.00 | 12,000.00 | 17,636.24 | 31,245.92 | 40,000.00 |
| 1186 | TUNA FRUTA | 7,880 | 1,009.99 | 2,000.00 | 5,000.00 | 11,111.11 | 16,000.00 | 24,535.76 | 50,000.00 |
| 2406 | HABA GRANO VERDE | 7,683 | 600.00 | 1,120.00 | 3,450.00 | 7,878.79 | 10,513.68 | 14,000.00 | 15,000.00 |
| 2706 | MAIZ CHALA | 7,478 | 8,776.00 | 12,000.00 | 35,000.00 | 60,000.00 | 70,000.00 | 84,247.67 | 393,939.00 |
| 2608 | OCA | 7,452 | 800.00 | 1,380.00 | 4,600.00 | 8,750.00 | 11,290.83 | 15,000.00 | 19,166.67 |
| 2613 | PAPA COLOR | 7,174 | 1,955.94 | 2,590.00 | 8,000.00 | 18,732.82 | 25,527.00 | 29,714.61 | 32,258.06 |
| 1192 | VID | 6,816 | 1,500.00 | 2,494.67 | 8,000.00 | 20,000.00 | 25,000.00 | 30,313.04 | 42,000.00 |
| 2609 | OLLUCO | 6,525 | 920.00 | 1,400.00 | 5,000.00 | 9,200.00 | 12,469.60 | 18,000.00 | 20,000.00 |
| 1487 | PASTO NATURAL MANEJADO | 6,161 | 3,000.00 | 4,800.00 | 13,500.00 | 32,000.00 | 48,000.00 | 70,000.00 | 84,000.00 |
| 2501 | ARVEJA GRANO SECO | 6,057 | 180.04 | 300.00 | 793.65 | 1,600.00 | 2,300.00 | 3,594.40 | 4,000.00 |
| 2611 | PAPA AMARILLA | 6,026 | 2,300.00 | 3,430.80 | 9,600.00 | 21,000.00 | 25,981.48 | 29,393.00 | 29,750.00 |
| 2401 | ARVEJA GRANO VERDE | 5,649 | 500.00 | 1,040.00 | 3,000.00 | 7,500.00 | 10,324.76 | 13,841.10 | 20,000.00 |
| 1146 | MANDARINA | 5,226 | 2,000.00 | 3,200.00 | 8,000.00 | 25,000.00 | 36,372.26 | 45,000.00 | 60,000.00 |
| 1121 | CHIRIMOYO | 5,069 | 1,000.00 | 1,666.67 | 5,833.33 | 12,500.00 | 20,000.00 | 33,242.67 | 48,000.00 |
| 1139 | LIMA | 5,027 | 1,166.67 | 2,000.00 | 6,500.00 | 12,500.00 | 20,000.00 | 44,380.89 | 63,718.75 |
| 2314 | CALABAZA | 4,898 | 1,500.00 | 2,400.00 | 8,333.33 | 26,000.00 | 40,000.00 | 50,000.00 | 50,000.00 |

### D3c. Cultivos con `n < 50` y estadísticas por `P204_TIPO` (`45_d3c_resumen_p204_tipo.csv`)
- Cultivos con `n_rend < 50`: **`168` cultivos**, **`2,344` filas con rendimiento definido** (`0.258%` de `908,124`).

| Subconjunto | `P204_TIPO` | `n` | `p1` | `p5` | `p50` | `p95` | `p99` | `p99.9` | `max` |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Todos | 1 (Transitorio) | 475,764 | 290.91 | 575.00 | 4,000.00 | 20,000.00 | 40,000.00 | 95,000.00 | 393,939.00 |
| Todos | 2 (Perm. estacional) | 223,468 | 215.88 | 480.00 | 5,400.00 | 15,000.00 | 25,000.00 | 40,000.00 | 187,500.00 |
| Todos | 3 (Perm. continuo) | 208,892 | 300.00 | 750.00 | 13,333.33 | 54,545.45 | 90,000.00 | 135,000.00 | 30,000,000.00 |
| Solo `n < 50` | 1 (Transitorio) | 1,278 | 266.67 | 460.00 | 2,085.14 | 10,000.00 | 18,181.82 | 36,834.29 | 50,000.00 |
| Solo `n < 50` | 2 (Perm. estacional) | 587 | 500.00 | 1,000.00 | 4,800.00 | 14,816.53 | 24,140.00 | 32,968.00 | 40,000.00 |
| Solo `n < 50` | 3 (Perm. continuo) | 479 | 1,000.00 | 2,500.00 | 24,000.00 | 63,000.00 | 90,660.00 | 119,575.00 | 137,500.00 |

### D3d. Top 50 filas de rendimiento más extremo (`rend / mediana_cultivo`; `45_d3d_top50_razon_extrema.csv`)
*(Nota: `P219_CANT_*` no existe en `ena_armonizado.duckdb`; se muestra `P219_UM` y `PRODUCCION_KG`. Top 25 en tabla + resumen de posiciones 26–50; las 50 completas están en el CSV.)*

| # | Año | Cultivo | `P217` (ha) | `PROD_KG` | `rend` (kg/ha) | `mediana` | Razón | `P219_UM` |
|---:|---|---|---:|---:|---:|---:|---:|---|
| 1 | 2016 | PASTO DACTILYS | 0.0250 | 750,000.00 | 30,000,000.00 | 20,000.00 | **1,500.00** | TONELADAS |
| 2 | 2016 | MARACUYA | 0.0010 | 160.00 | 160,000.00 | 6,666.67 | **24.00** | CIENTOS |
| 3 | 2015 | QUINUA | 0.0131 | 271.84 | 20,735.62 | 920.00 | **22.54** | KILOS |
| 4 | 2015 | AVENA FORRAJERA | 0.5000 | 100,376.00 | 200,752.00 | 10,000.00 | **20.08** | ARCOS |
| 5 | 2016 | ALFALFA | 0.1000 | 48,000.00 | 480,000.00 | 24,000.00 | **20.00** | CORTES |
| 6 | 2017 | MUÑA | 0.0002 | 12.00 | 60,000.00 | 3,000.00 | **20.00** | ATADOS |
| 7 | 2015 | QUINUA | 0.0529 | 937.04 | 17,713.36 | 920.00 | 19.25 | KILOS |
| 8 | 2015 | GUAYABO | 0.0010 | 94.00 | 94,000.00 | 5,000.00 | 18.80 | KILOS |
| 9 | 2015 | LIMON DULCE | 0.0010 | 125.00 | 125,000.00 | 7,500.00 | 16.67 | UNIDADES |
| 10 | 2015 | PLATANO | 0.0180 | 2,400.00 | 133,333.33 | 9,444.44 | 14.12 | CAJAS |
| 11 | 2016 | CULANTRO | 0.0010 | 75.00 | 75,000.00 | 5,333.33 | 14.06 | ATADOS |
| 12 | 2016 | FLORES DE CORTE | 0.0107 | 750.00 | 70,093.46 | 5,000.00 | 14.02 | PAQUETES |
| 13 | 2016 | CULANTRO | 0.0248 | 1,800.00 | 72,727.27 | 5,333.33 | 13.64 | SACOS |
| 14 | 2015 | ROCOTO | 0.0010 | 80.00 | 80,000.00 | 6,000.00 | 13.33 | SACOS |
| 15 | 2017 | MUÑA | 0.0010 | 40.00 | 40,000.00 | 3,000.00 | 13.33 | ATADOS |
| 16 | 2015 | TRIGO | 0.0120 | 150.00 | 12,500.00 | 960.00 | 13.02 | SACOS |
| 17 | 2015 | CULANTRO | 0.0005 | 34.09 | 68,172.00 | 5,333.33 | 12.78 | ARROBAS |
| 18 | 2016 | HIGUERA | 0.0010 | 50.00 | 50,000.00 | 4,000.00 | 12.50 | KILOS |
| 19 | 2016 | FRIJOL CHICLAYO VERDURA GRANO SECO | 0.0030 | 40.00 | 13,333.33 | 1,100.00 | 12.12 | KILOS |
| 20 | 2015 | ZAPALLO | 1.0000 | 158,000.00 | 158,000.00 | 13,333.33 | 11.85 | KILOS |
| 21 | 2015 | MAIZ AMILACEO | 0.0203 | 250.00 | 12,345.68 | 1,052.63 | 11.73 | KILOS |
| 22 | 2015 | MAIZ AMILACEO | 0.0330 | 400.00 | 12,121.21 | 1,052.63 | 11.52 | SACOS |
| 23 | 2015 | MAIZ AMILACEO | 0.0250 | 300.00 | 12,000.00 | 1,052.63 | 11.40 | QUINTALES |
| 24 | 2015 | MAIZ CHALA | 0.7000 | 275,757.30 | 393,939.00 | 35,000.00 | 11.26 | CORTES |
| 25 | 2016 | HIGUERA | 0.0010 | 45.00 | 45,000.00 | 4,000.00 | 11.25 | KILOS |

Posiciones 26–50 (`45_d3d_top50_razon_extrema.csv`): razones entre **`11.11×`** (TARHUI 2016) y **`9.00×`** (FRIJOL PINTO 2016), concentradas en `2015–2018` y `1` fila de `2021` (`MAIZ AMILACEO`, `9.12×`); cero filas de `2019`, `2022` o `2023` en el top 50.

### D3e. Fila con el máximo de `PRODUCCION_KG` (`45_d3e_max_produccion_kg.csv`)
- `ID_FILA_CULTIVO = 850240`, `ANIO = 2023`, `CCDD = 08` (Cusco), `CCPP = 07`, `CCDI = 04`, `UPM = 03758`, `ID_UA = 02`, `UA = 2`, `REGION = 2` (Sierra).
- `P204_COD = 1487`, `P204_NOM = PASTO NATURAL MANEJADO`, `P204_TIPO = 3`, `P208 = 1`, `P212 = 1`, `P213 = 0`, `P214 = 0`, `P236/238/240 = 2/2/2`.
- `P104_SUP_ha = 650.5`, `NUM_PARCELAS = 4`, `P111_1 = 1`, `C09 = NA`, `P217_SUP_ha = 200`, **`PRODUCCION_KG = 6,000,000`**, `P219_UM = TONELADA`, **`rend_kg_ha = 30,000`** (`2.22×` la mediana `13,500` de su cultivo).
- `P301A_3 = 1`, `P701 = 2`, `P704 = 2`, `P707_1 = 1`, `P801 = 2`, `P901 = 2`, `P905 = 2`, `P1001A_TOTAL = 730`, `P1103 = 1`, `P1104_A = 48`, `P1105 = 9`, `P1106 = 4`, `P101 = 28`, `PESO = 1.3253`.

---

## 5. D4 y D5 — Conteos hipotéticos (NO aplicados) y coherencia (`> 1,000,000 kg/ha`)

### D4. Conteos hipotéticos `rendimiento > k × mediana_cultivo` (`45_d4_hipotetico_global.csv` y `45_d4_hipotetico_por_cultivo.csv`)

| `k` | Filas marcadas | `%` filas `d` | `%` suma `PESO` | Cultivos afectados | Cultivos totales `< 50` tras marcar | Cultivos que caen de `>= 50` a `< 50` |
|---:|---:|---:|---:|---:|---:|---:|
| **20** | **4** | 0.0004% | 0.0006% | 4 (`1422`, `2111`, `2205`, `2701`) | 168 | **0** |
| **50** | **1** | 0.0001% | 0.0002% | 1 (`1422 PASTO DACTILYS`) | 168 | **0** |
| **100** | **1** | 0.0001% | 0.0002% | 1 (`1422 PASTO DACTILYS`) | 168 | **0** |
| **500** | **1** | 0.0001% | 0.0002% | 1 (`1422 PASTO DACTILYS`) | 168 | **0** |

### D5. Coherencia: `rendimiento > 1,000,000 kg/ha` (`45_d5_rend_gt_1m_detalle.csv`)
- **Total:** **`1` fila** en todo `2015–2023` (`ANIO = 2016`, `ID_FILA_CULTIVO = 138670`, `1422 PASTO DACTILYS`, `P217_SUP_ha = 0.025 ha`, `PRODUCCION_KG = 750,000 kg`, `P219_UM = TONELADAS`, `rend_kg_ha = 30,000,000`, razón `1,500×` sobre mediana `20,000`, `PESO = 136.7241`).

---

## 6. HECHOS separados de INTERPRETACIÓN

### HECHOS
- En `ANIO <= 2023` (`908,182` filas), `P217_SUP_ha` presenta `58` NA (49 en 2018, 7 en 2019, 2 en 2021), `0` ceros, `74` filas `> 50 ha` (`31` con `C09` nulo y `43` con `C09 <= 50`), y exactamente `3` filas con `P217 > 10 * P104_SUP_ha` (todas en 2022).
- `P104_SUP_ha` alcanza un máximo de `14,004.5 ha` (`CCDD = 17`, Madre de Dios, 2021), con `2,186` filas (`650` UAs) donde `P104_SUP_ha < C09` entre 2015 y 2022 (`0` en 2023).
- El máximo de `PRODUCCION_KG` (`6,000,000 kg`, 2023, `PASTO NATURAL MANEJADO`) corresponde a `200 ha` y un rendimiento implícito de `30,000 kg/ha` (`2.22×` la mediana de su cultivo).
- Solo `4` filas de `908,124` superan `20×` la mediana de su cultivo (`0.0004%` de filas, `0.0006%` de la suma de `PESO`), y exactamente `1` fila supera `50×`, `100×`, `500×` y `1,000,000 kg/ha` (`PASTO DACTILYS` 2016: `30,000,000 kg/ha`).
- Ningún cultivo con `n >= 50` cae por debajo de `50` filas bajo ningún `k ∈ {20, 50, 100, 500}`.

### INTERPRETACIÓN *(solo contextualización descriptiva, sin proponer umbral final)*
- La mayoría de filas con `P217_SUP_ha > 50 ha` (`25` de `30` en el top 30) corresponden a pastos (`PASTO NATURAL MANEJADO` / `PASTO BRIZANTHA`), cuya superficie puede superar `C09` porque `C09` captura superficie agrícola cultivada instalada y excluye pastos naturales o tierras forestales; lo mismo explica gran parte de las UAs amazónicas (`CCDD = 17`) con `P104_SUP_ha > 1,000 ha` y `C09 <= 50 ha`.
- El único caso con rendimiento `> 1,000,000 kg/ha` (`750,000 kg` en `0.025 ha`, unidad `TONELADAS`) sugiere un error de unidad/escala (`750 t` declaradas en lugar de `750 kg`), lo que coincide con una razón `1,500×` frente a la mediana del cultivo.
- Las `3` filas de `2022` con `P217 > 10 * P104_SUP_ha` son los únicos casos de esa magnitud en toda la serie `2015–2023` tras haber aplicado `CORR-12` en `2018`.

---

## 7. Lo no verificado

- **`P219_CANT_1`, `P219_CANT_2` y `P219_EQUIV_KG` (cantidad declarada cruda en D3d y D3e):** no existen en `ena_dataset_modelo.parquet` ni en ninguna tabla de `ena_armonizado.duckdb` (solo existen en `ena_raw` dentro de `data/processed/ena_v2.duckdb`, cuya lectura no estaba incluida en `PERMITIDO`). Se reportaron `PRODUCCION_KG` y `P219_UM` (presente en `arm.cultivo_armonizado`).
- **Años `2024` y `2025` y variable `ORIENTACION_MERCADO`:** excluidos deliberadamente en cumplimiento estricto del protocolo anti-fuga.

---

## 8. Checklist punto por punto y `git status --short` literal

| Punto | Requisito | Estado |
|---|---|---|
| C1–C2 | `HEAD = e658afa` y `git status` solo `?? diagnosticos/INFORME_4_4_CIERRE.md` | **cumplido** |
| C3 | Esquemas listados, `C09`/`P219_UM` identificados, uniones 1:1 verificadas (`908,182 -> 908,182`) | **cumplido** |
| Anti-fuga | Vista `d` (`ANIO <= 2023`, sin `ORIENTACION_MERCADO`), aserción `max(ANIO) <= 2023` en todas las tablas | **cumplido** |
| D1 (a–d) | Distribución anual `P217`, top 30, desglose `P217 > 50` por `C09`, `P217 > C09` y 3 filas de 2022 | **cumplido** |
| D2 (a–c) | Distribución anual `P104`, top 20 filas (+ top 20 UAs), `P104 < C09` por año | **cumplido** |
| D3 (a–e) | Nulos `P217`/`PROD`, 294 cultivos `n>=50` (top 40 + CSV), 168 `n<50` y `P204_TIPO`, top 50 razón, fila máx `PROD` | **cumplido** *(sin `P219_CANT_*`, declarado en §7)* |
| D4 | Conteos hipotéticos `k = 20, 50, 100, 500`, `% PESO` y cultivos `< 50` (sin aplicar regla) | **cumplido** |
| D5 | Coherencia `rend > 1,000,000 kg/ha` (`1` fila en 2016) | **cumplido** |
| Solo lectura / sin commit | Cero cambios a archivos existentes, cero `tar_make()`, cero commits | **cumplido** |

```text
?? diagnosticos/71_diag_45_c3_esquema_uniones.R
?? diagnosticos/72_diag_45_d1_d2_superficies.R
?? diagnosticos/73_diag_45_d3_d5_rendimientos.R
?? diagnosticos/INFORME_4_4_CIERRE.md
?? diagnosticos/INFORME_4_5_DIAG.md
?? diagnosticos/salidas/45_c3_verificacion_uniones.csv
?? diagnosticos/salidas/45_d1a_p217_por_anio.csv
?? diagnosticos/salidas/45_d1b_p217_top30.csv
?? diagnosticos/salidas/45_d1c_p217_gt50_por_c09.csv
?? diagnosticos/salidas/45_d1d_2022_p217_gt10p104.csv
?? diagnosticos/salidas/45_d1d_p217_incoherencias_anio.csv
?? diagnosticos/salidas/45_d2a_p104_por_anio.csv
?? diagnosticos/salidas/45_d2b_p104_top20_filas.csv
?? diagnosticos/salidas/45_d2b_p104_top20_uas.csv
?? diagnosticos/salidas/45_d2c_p104_lt_c09_anio.csv
?? diagnosticos/salidas/45_d3a_na_rendimiento_anio.csv
?? diagnosticos/salidas/45_d3b_rendimiento_cultivos_n50.csv
?? diagnosticos/salidas/45_d3c_resumen_p204_tipo.csv
?? diagnosticos/salidas/45_d3d_top50_razon_extrema.csv
?? diagnosticos/salidas/45_d3e_max_produccion_kg.csv
?? diagnosticos/salidas/45_d4_hipotetico_global.csv
?? diagnosticos/salidas/45_d4_hipotetico_por_cultivo.csv
?? diagnosticos/salidas/45_d5_rend_gt_1m_detalle.csv
```
