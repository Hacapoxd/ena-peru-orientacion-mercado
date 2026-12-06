-- Paso 4.3-C: Variables a nivel cultivo, objetivo, produccion y peso (grano CAP200AB)
-- Referencias: DEC §3 (ORIENTACION_MERCADO), DEC §4.1 (#4-#8), DEC §4.2 (#25-#26), DEC §6 (PESO)
-- Correcciones: CORR-02, CORR-03, CORR-06, CORR-13; reutiliza P217_SUP_ha de sql/04

CREATE OR REPLACE TEMP VIEW v_cultivo_variables AS
SELECT
  c.ID_FILA_CULTIVO,
  c.ANIO, c.CCDD, c.CCPP, c.CCDI, c.UPM, c.ID_UA, c.UA,
  c.P204_COD,
  c.P204_NOM,
  c.P219_UM,
  -- DEC §6 y CORR-03: PESO directo de la fila CAP200AB (nunca MIN entre modulos)
  c.PESO_FILA AS PESO,
  -- DEC §3 y CORR-13: ORIENTACION_MERCADO (NA si las tres son nulas; F5 se aplica en 4.4)
  CASE
    WHEN c.P220_1_CANT_1 IS NULL AND c.P220_1_CANT_2 IS NULL AND c.P220_1_VAL IS NULL THEN NULL
    WHEN COALESCE(TRY_CAST(c.P220_1_CANT_1 AS DOUBLE), 0.0) > 0.0
      OR COALESCE(TRY_CAST(c.P220_1_CANT_2 AS DOUBLE), 0.0) > 0.0
      OR COALESCE(TRY_CAST(c.P220_1_VAL AS DOUBLE), 0.0) > 0.0 THEN 1
    ELSE 0
  END AS ORIENTACION_MERCADO,
  -- DEC §4.1-#4: tipo de cultivo (1 Transitorio, 2 Perm. estacional, 3 Perm. continuo)
  c.P204_TIPO,
  -- DEC §4.1-#5: conduccion espacial (1-4; NO es riego)
  CASE WHEN TRY_CAST(ROUND(TRY_CAST(c.P208 AS DOUBLE)) AS INTEGER) BETWEEN 1 AND 4
    THEN TRY_CAST(ROUND(TRY_CAST(c.P208 AS DOUBLE)) AS INTEGER) END AS P208,
  -- DEC §4.1-#6 y CORR-02: procedencia del agua (1 secano/lluvia, 2-7 riego)
  CASE WHEN TRY_CAST(ROUND(TRY_CAST(c.P212 AS DOUBLE)) AS INTEGER) BETWEEN 1 AND 7
    THEN TRY_CAST(ROUND(TRY_CAST(c.P212 AS DOUBLE)) AS INTEGER) END AS P212,
  -- DEC §4.1-#7 y CORR-02: sistema de riego (0 si P212=1; 1-8 si P212 en 2..7)
  CASE
    WHEN TRY_CAST(ROUND(TRY_CAST(c.P212 AS DOUBLE)) AS INTEGER) = 1 THEN 0
    WHEN TRY_CAST(ROUND(TRY_CAST(c.P212 AS DOUBLE)) AS INTEGER) BETWEEN 2 AND 7
      AND TRY_CAST(ROUND(TRY_CAST(c.P213 AS DOUBLE)) AS INTEGER) BETWEEN 1 AND 8
      THEN TRY_CAST(ROUND(TRY_CAST(c.P213 AS DOUBLE)) AS INTEGER)
  END AS P213,
  -- DEC §4.1-#8 y R6: semilla certificada (0 si permanente 2/3; valor original si transitorio 1)
  CASE
    WHEN c.P204_TIPO IN (2, 3) THEN 0
    WHEN c.P204_TIPO = 1 AND TRY_CAST(ROUND(TRY_CAST(c.P214 AS DOUBLE)) AS INTEGER) IN (1, 2)
      THEN TRY_CAST(ROUND(TRY_CAST(c.P214 AS DOUBLE)) AS INTEGER)
  END AS P214,
  -- DEC §4.2-#25: reutiliza P217_SUP_ha construida en 4.3-B (sql/04)
  s.P217_SUP_ha,
  -- DEC §4.2-#26 y CORR-06: PRODUCCION_KG sin topes; NA si falta EQUIV o ambas cantidades
  CASE
    WHEN c.P219_EQUIV_KG IS NULL
      OR (c.P219_CANT_1 IS NULL AND c.P219_CANT_2 IS NULL) THEN NULL
    ELSE (
      COALESCE(TRY_CAST(c.P219_CANT_1 AS DOUBLE), 0.0)
      + COALESCE(TRY_CAST(c.P219_CANT_2 AS DOUBLE), 0.0) / 1000.0
    ) * TRY_CAST(c.P219_EQUIV_KG AS DOUBLE)
  END AS PRODUCCION_KG
FROM v_cultivos_f1_f4 c
INNER JOIN v_superficie_cultivo s
  ON c.ID_FILA_CULTIVO = s.ID_FILA_CULTIVO;
