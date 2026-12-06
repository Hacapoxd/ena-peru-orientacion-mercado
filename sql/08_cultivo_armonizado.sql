-- Paso 4.3-C: Tabla consolidada armonizada a nivel cultivo (lista para Paso 4.4)
-- Une cultivo + UA + titular + insumos (CAP200E) sin aplicar F5 ni F6
-- Aplica DEC §4.1-#22 (P101 > P1104_A -> NA) en un unico punto, sin duplicar la regla

CREATE OR REPLACE TEMP VIEW v_cultivo_armonizado AS
SELECT
  cv.ID_FILA_CULTIVO,
  cv.ANIO, cv.CCDD, cv.CCPP, cv.CCDI, cv.UPM, cv.ID_UA, cv.UA,
  cv.P204_COD,
  cv.P204_NOM,
  cv.P219_UM,
  -- Diseno muestral (DEC §6; UPM ya en llave)
  cv.PESO,
  -- Corte de poblacion (DEC §2.2; F6 se aplica en 4.4; no es predictora)
  ua.C09,
  -- Variable objetivo (DEC §3; F5 se aplica en 4.4)
  cv.ORIENTACION_MERCADO,
  -- 24 predictoras Ex-Ante (DEC §4.1; CCDD ya en llave)
  ua.P104_SUP_ha,
  ua.NUM_PARCELAS,
  ua.P111_1,
  cv.P204_TIPO,
  cv.P208,
  cv.P212,
  cv.P213,
  cv.P214,
  ins.P236,
  ins.P238,
  ins.P240,
  ua.P301A_3,
  ua.P701,
  ua.P704,
  ua.P801,
  ua.P901,
  ua.P905,
  tit.P1103,
  tit.P1104_A,
  tit.P1105,
  tit.P1106,
  -- DEC §4.1-#22: P101 > P1104_A -> NA (unica ubicacion de la regla cruzada)
  CASE
    WHEN ua.P101 IS NOT NULL AND tit.P1104_A IS NOT NULL AND ua.P101 > tit.P1104_A THEN NULL
    ELSE ua.P101
  END AS P101,
  ua.REGION,
  -- 4 predictoras adicionales Modelo Completo (DEC §4.2; P1001A_TOTAL nominal hasta 4.6)
  cv.P217_SUP_ha,
  cv.PRODUCCION_KG,
  ua.P1001A_TOTAL,
  ua.P707_1
FROM v_cultivo_variables cv
INNER JOIN v_tabla_ua ua
  ON cv.ANIO = ua.ANIO AND cv.CCDD = ua.CCDD AND cv.CCPP = ua.CCPP AND cv.CCDI = ua.CCDI
  AND cv.UPM = ua.UPM AND cv.ID_UA = ua.ID_UA AND cv.UA = ua.UA
INNER JOIN v_titular_ua tit
  ON cv.ANIO = tit.ANIO AND cv.CCDD = tit.CCDD AND cv.CCPP = tit.CCPP AND cv.CCDI = tit.CCDI
  AND cv.UPM = tit.UPM AND cv.ID_UA = tit.ID_UA AND cv.UA = tit.UA
LEFT JOIN v_insumos_cap200e ins
  ON cv.ANIO = ins.ANIO AND cv.CCDD = ins.CCDD AND cv.CCPP = ins.CCPP AND cv.CCDI = ins.CCDI
  AND cv.UPM = ins.UPM AND cv.ID_UA = ins.ID_UA AND cv.UA = ins.UA
  AND cv.P204_COD = ins.P234_COD;
