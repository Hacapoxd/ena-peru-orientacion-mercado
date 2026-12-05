-- Paso 4.3-B: Superficie cosechada por cultivo (P217_SUP_ha)
-- Referencias: DEC §4.2-#25, DEC §2.1 (R4), CORR-04, CORR-12
-- Conserva todas las filas-cultivo del universo F1-F5 (incluidas filas identicas en 79 cols)

CREATE OR REPLACE TEMP VIEW v_superficie_cultivo AS
WITH calc AS (
  SELECT
    c.ID_FILA_CULTIVO,
    c.ANIO, c.CCDD, c.CCPP, c.CCDI, c.UPM, c.ID_UA, c.UA,
    c.P204_COD,
    c.P204_TIPO,
    s.P104_SUP_ha,
    -- CORR-04: reconstruccion 2015 con EQUIV de P104 (sin P1202) y 2018 con EQUIV de P1202
    CASE
      WHEN c.ANIO = 2015 THEN
        (c.P217_SUP_1_NUM + COALESCE(c.P217_SUP_2_NUM, 0.0) / 1000.0) * s.EQUIV_P104_2015
      WHEN c.ANIO = 2018 THEN
        (c.P217_SUP_1_NUM + COALESCE(c.P217_SUP_2_NUM, 0.0) / 1000.0) * s.EQUIV_P1202_2018
      ELSE c.P217_SUP_HA_OFI
    END AS p217_raw
  FROM v_cultivos_f1_f5 c
  LEFT JOIN v_superficies_ua s
    ON c.ANIO = s.ANIO AND c.CCDD = s.CCDD AND c.CCPP = s.CCPP AND c.CCDI = s.CCDI
    AND c.UPM = s.UPM AND c.ID_UA = s.ID_UA AND c.UA = s.UA
)
SELECT
  ID_FILA_CULTIVO,
  ANIO, CCDD, CCPP, CCDI, UPM, ID_UA, UA,
  P204_COD,
  P204_TIPO,
  -- DEC §4.2-#25 y CORR-12: < 0.0001 -> NA; en 2018, NA si P217 > 10 x P104 (solo 2018)
  CASE
    WHEN p217_raw IS NULL OR p217_raw < 0.0001 THEN NULL
    WHEN ANIO = 2018 AND P104_SUP_ha IS NOT NULL AND p217_raw > 10.0 * P104_SUP_ha THEN NULL
    ELSE p217_raw
  END AS P217_SUP_ha,
  (p217_raw IS NOT NULL AND p217_raw < 0.0001) AS flag_p217_lt_00001,
  (ANIO = 2018 AND p217_raw IS NOT NULL AND P104_SUP_ha IS NOT NULL
    AND p217_raw > 10.0 * P104_SUP_ha) AS flag_p217_corr12
FROM calc;
