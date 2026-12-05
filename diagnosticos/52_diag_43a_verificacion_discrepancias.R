# Diagnóstico 4.3-A — Verificación de discrepancias (Punto 7) y casos borde
# SOLO LECTURA sobre data/processed/ena_v2.duckdb (tabla ena_raw)

source("diagnosticos/48_diag_43a_utils.R")

verificar_p219_por_anio <- function(con) {
  DBI::dbGetQuery(con, sprintf(
    paste0(
      "SELECT ANIO, ",
      "  COUNT(*) AS n_legado, ",
      "  SUM(CASE WHEN %s > 1000 THEN 1 ELSE 0 END) AS equiv_gt_1000, ",
      "  SUM(CASE WHEN %s = 1000 THEN 1 ELSE 0 END) AS equiv_eq_1000, ",
      "  SUM(CASE WHEN %s >= 1000 THEN 1 ELSE 0 END) AS equiv_ge_1000, ",
      "  SUM(CASE WHEN %s >= 9999999 THEN 1 ELSE 0 END) AS cant1_ge_9999999, ",
      "  SUM(CASE WHEN %s >= 999 THEN 1 ELSE 0 END) AS cant2_ge_999 ",
      "FROM ena_raw WHERE %s GROUP BY ANIO ORDER BY ANIO"
    ),
    sql_num("P219_EQUIV_KG"), sql_num("P219_EQUIV_KG"), sql_num("P219_EQUIV_KG"),
    sql_num("P219_CANT_1"), sql_num("P219_CANT_2"), sql_universo_legado()
  ))
}

verificar_p219_todos_codigo <- function(con) {
  # Comparar CODIGO=1 vs todos los CODIGO en 2015-2025 para ver si 8,551 incluye algo mas o difiere en un anio especifico
  DBI::dbGetQuery(con, sprintf(
    paste0(
      "SELECT ANIO, COALESCE(CODIGO, '<NULL>') AS codigo, ",
      "  COUNT(*) AS n_filas, ",
      "  SUM(CASE WHEN %s > 1000 THEN 1 ELSE 0 END) AS equiv_gt_1000, ",
      "  SUM(CASE WHEN %s = 1000 THEN 1 ELSE 0 END) AS equiv_eq_1000 ",
      "FROM ena_raw ",
      "WHERE %s = 1 AND %s IN (1,2,3) AND %s > 0 AND %s < 9999999 ",
      "  AND (P220_1_VAL IS NOT NULL OR P220_1_CANT_1 IS NOT NULL) ",
      "GROUP BY 1, 2 ORDER BY 1, 2"
    ),
    sql_num("P219_EQUIV_KG"), sql_num("P219_EQUIV_KG"),
    sql_int("RESFIN"), sql_int("P204_TIPO"),
    sql_num("P219_EQUIV_KG"), sql_num("P219_EQUIV_KG")
  ))
}

verificar_peso_2021_extra <- function(con) {
  # Comparar MIN(FACTOR) sobre TODAS las filas vs solo RESFIN=1 AND CODIGO=1 en 2021
  DBI::dbGetQuery(con, sprintf(
    paste0(
      "WITH min_all AS (",
      "  SELECT %s, MIN(%s) AS min_f_all, ",
      "    MIN(CASE WHEN %s THEN %s END) AS min_f_f2f3, ",
      "    COUNT(DISTINCT RESFIN) AS n_resfin_dist, ",
      "    STRING_AGG(DISTINCT COALESCE(RESFIN, '<NULL>'), ',') AS resfins ",
      "  FROM ena_raw WHERE ANIO = 2021 GROUP BY 1, 2, 3, 4, 5, 6, 7",
      "), cult AS (",
      "  SELECT %s, %s AS f_cult, COUNT(*) AS n_cult ",
      "  FROM ena_raw WHERE ANIO = 2021 AND %s GROUP BY 1, 2, 3, 4, 5, 6, 7, 8",
      ") ",
      "SELECT ",
      "  SUM(CASE WHEN ABS(c.f_cult - m.min_f_all) > 1e-9 THEN c.n_cult ELSE 0 END) AS filas_dif_all, ",
      "  SUM(CASE WHEN ABS(c.f_cult - m.min_f_all) > 1e-9 THEN 1 ELSE 0 END) AS uas_dif_all, ",
      "  SUM(CASE WHEN ABS(c.f_cult - m.min_f_f2f3) > 1e-9 THEN c.n_cult ELSE 0 END) AS filas_dif_f2f3, ",
      "  SUM(CASE WHEN ABS(c.f_cult - m.min_f_f2f3) > 1e-9 THEN 1 ELSE 0 END) AS uas_dif_f2f3, ",
      "  SUM(CASE WHEN ABS(c.f_cult - m.min_f_all) > 1e-9 AND ABS(c.f_cult - m.min_f_f2f3) <= 1e-9 THEN 1 ELSE 0 END) AS uas_solo_por_resfin_no1, ",
      "  SUM(CASE WHEN ABS(c.f_cult - m.min_f_all) > 1e-9 AND ABS(c.f_cult - m.min_f_f2f3) <= 1e-9 THEN c.n_cult ELSE 0 END) AS filas_solo_por_resfin_no1 ",
      "FROM cult c LEFT JOIN min_all m ON %s"
    ),
    sql_llave_ua_select(), sql_num("FACTOR"), sql_f2_f3(), sql_num("FACTOR"),
    sql_llave_ua_select(), sql_num("FACTOR"), sql_universo_legado(),
    sql_llave_ua_join("c", "m")
  ))
}

verificar_resfin_multi_2021 <- function(con) {
  DBI::dbGetQuery(con, sprintf(
    paste0(
      "WITH multi AS (",
      "  SELECT %s FROM ena_raw WHERE ANIO = 2021 GROUP BY 1, 2, 3, 4, 5, 6, 7 HAVING COUNT(DISTINCT RESFIN) > 1",
      "), uas_cult AS (",
      "  SELECT DISTINCT %s FROM ena_raw WHERE ANIO = 2021 AND %s AND %s AND %s",
      ") ",
      "SELECT r.ANIO, r.CCDD, r.CCPP, r.CCDI, r.CONGLOMERADO AS UPM, r.NSELUA AS ID_UA, r.UA, ",
      "  COALESCE(r.RESFIN, '<NULL>') AS resfin, COALESCE(r.CODIGO, '<NULL>') AS codigo, ",
      "  r.FACTOR, COUNT(*) AS n_filas, COUNT(r.P204_TIPO) AS n_p204, COUNT(r.P104_SUP_ha) AS n_p104 ",
      "FROM ena_raw r ",
      "INNER JOIN multi m ON r.ANIO = m.ANIO AND r.CCDD = m.CCDD AND r.CCPP = m.CCPP AND r.CCDI = m.CCDI AND r.CONGLOMERADO = m.UPM AND r.NSELUA = m.ID_UA AND r.UA = m.UA ",
      "INNER JOIN uas_cult u ON r.ANIO = u.ANIO AND r.CCDD = u.CCDD AND r.CCPP = u.CCPP AND r.CCDI = u.CCDI AND r.CONGLOMERADO = u.UPM AND r.NSELUA = u.ID_UA AND r.UA = u.UA ",
      "WHERE r.ANIO = 2021 GROUP BY 1, 2, 3, 4, 5, 6, 7, 8, 9, 10 ORDER BY 2, 3, 4, 5, 6, 7, 8"
    ),
    sql_llave_ua_select(),
    sql_llave_ua_select(), sql_f2_f3(), sql_f4(), sql_f5()
  ))
}

verificar_distorsion_2015_coalesce <- function(con) {
  # Comparar COALESCE fila-a-fila (como R/01 L75-79) vs MAX independiente
  DBI::dbGetQuery(con, sprintf(
    paste0(
      "WITH ua15 AS (",
      "  SELECT %s, ",
      "    MAX(CASE WHEN P104_SUP_1 IS NOT NULL AND P104_EQUIV_1 IS NOT NULL ",
      "      THEN (%s + COALESCE(%s, 0.0)/1000.0) * (%s + COALESCE(%s, 0.0)/10000.0) END) AS p104_puro, ",
      "    MAX((%s + COALESCE(%s, 0.0)/1000.0) * (%s + COALESCE(%s, 0.0)/10000.0)) AS p104_r01_coalesce_max, ",
      "    MAX(CASE WHEN P104_EQUIV_1 IS NOT NULL THEN %s + COALESCE(%s, 0.0)/10000.0 END) AS eq_p104_puro, ",
      "    MAX(%s + COALESCE(%s, 0.0)/10000.0) AS eq_r01_coalesce_max, ",
      "    SUM(CASE WHEN P104_SUP_1 IS NOT NULL AND P1202_ENT IS NOT NULL THEN 1 ELSE 0 END) AS filas_ambos_misma_fila, ",
      "    SUM(CASE WHEN P104_SUP_1 IS NULL AND P1202_ENT IS NOT NULL THEN 1 ELSE 0 END) AS filas_solo_p1202 ",
      "  FROM ena_raw WHERE ANIO = 2015 GROUP BY 1, 2, 3, 4, 5, 6, 7",
      "), cult AS (",
      "  SELECT %s, (%s + COALESCE(%s, 0.0)/1000.0) AS p217_orig ",
      "  FROM ena_raw WHERE ANIO = 2015 AND %s",
      ") ",
      "SELECT ",
      "  COUNT(*) AS n_filas_2015_legado, ",
      "  SUM(CASE WHEN ABS(u.p104_r01_coalesce_max - u.p104_puro) > 0.01 THEN 1 ELSE 0 END) AS p104_r01_dif_gt001, ",
      "  SUM(CASE WHEN ABS(u.eq_r01_coalesce_max - u.eq_p104_puro) > 1e-6 THEN 1 ELSE 0 END) AS p217_r01_eq_dif, ",
      "  COUNT(DISTINCT CASE WHEN ABS(u.eq_r01_coalesce_max - u.eq_p104_puro) > 1e-6 THEN CONCAT_WS('|', c.CCDD, c.CCPP, c.CCDI, c.UPM, c.ID_UA, c.UA) END) AS uas_p217_r01_eq_dif, ",
      "  SUM(CASE WHEN u.filas_ambos_misma_fila > 0 THEN 1 ELSE 0 END) AS cultivos_en_ua_con_ambos_misma_fila, ",
      "  SUM(CASE WHEN u.filas_solo_p1202 > 0 THEN 1 ELSE 0 END) AS cultivos_en_ua_con_fila_solo_p1202 ",
      "FROM cult c LEFT JOIN ua15 u ON %s"
    ),
    sql_llave_ua_select(),
    sql_num("P104_SUP_1"), sql_num("P104_SUP_2"), sql_num("P104_EQUIV_1"), sql_num("P104_EQUIV_2"),
    sql_num("COALESCE(P104_ENT, P104_SUP_1, P1202_ENT)"),
    sql_num("COALESCE(P104_DEC, P104_SUP_2, P1202_DEC)"),
    sql_num("COALESCE(P104_EQUIV_1, P1202_EQUIV_1)"),
    sql_num("COALESCE(P104_EQUIV_2, P1202_EQUIV_2)"),
    sql_num("P104_EQUIV_1"), sql_num("P104_EQUIV_2"),
    sql_num("COALESCE(P104_EQUIV_1, P1202_EQUIV_1)"),
    sql_num("COALESCE(P104_EQUIV_2, P1202_EQUIV_2)"),
    sql_llave_ua_select(), sql_num("P217_SUP_1"), sql_num("P217_SUP_2"),
    sql_universo_legado(),
    sql_llave_ua_join("c", "u")
  ))
}

auditar_casos_borde <- function(con) {
  # 1. P204_NOM comas y textos especiales
  comas_texto <- DBI::dbGetQuery(con, paste0(
    "SELECT 'P204_NOM' AS col, COUNT(*) AS n_comas FROM ena_raw WHERE CONTAINS(P204_NOM, ',') ",
    "UNION ALL SELECT 'P219_UM', COUNT(*) FROM ena_raw WHERE CONTAINS(P219_UM, ',') ",
    "UNION ALL SELECT 'P1202_UM', COUNT(*) FROM ena_raw WHERE CONTAINS(P1202_UM, ',')"
  ))

  # 2. P101 > 89 y P101 > P1104_A por anio en cultivos F1-F5
  p101_reglas <- DBI::dbGetQuery(con, sprintf(
    paste0(
      "WITH tit AS (",
      "  SELECT %s, MIN(%s) AS edad FROM ena_raw WHERE %s AND %s = 1 GROUP BY 1, 2, 3, 4, 5, 6, 7",
      "), p101_ua AS (",
      "  SELECT %s, MIN(%s) AS p101 FROM ena_raw WHERE %s AND P101 IS NOT NULL GROUP BY 1, 2, 3, 4, 5, 6, 7",
      "), cult AS (",
      "  SELECT %s FROM ena_raw WHERE %s AND %s AND %s",
      ") ",
      "SELECT c.ANIO, COUNT(*) AS n_cult, ",
      "  SUM(CASE WHEN p.p101 IS NULL THEN 1 ELSE 0 END) AS n_p101_null, ",
      "  SUM(CASE WHEN p.p101 > 89 THEN 1 ELSE 0 END) AS n_p101_gt89, ",
      "  SUM(CASE WHEN p.p101 > t.edad THEN 1 ELSE 0 END) AS n_p101_gt_edad, ",
      "  SUM(CASE WHEN p.p101 <= 89 AND p.p101 > t.edad THEN 1 ELSE 0 END) AS n_p101_valid_gt_edad ",
      "FROM cult c ",
      "LEFT JOIN p101_ua p ON %s ",
      "LEFT JOIN tit t ON %s ",
      "GROUP BY c.ANIO ORDER BY c.ANIO"
    ),
    sql_llave_ua_select(), sql_num("P1104_A"), sql_f2_f3(), sql_int("P1102"),
    sql_llave_ua_select(), sql_num("P101"), sql_f2_f3(),
    sql_llave_ua_select(), sql_f2_f3(), sql_f4(), sql_f5(),
    sql_llave_ua_join("c", "p"), sql_llave_ua_join("c", "t")
  ))

  # 3. 2022 casos P217 > 10 * P104
  p217_2022 <- DBI::dbGetQuery(con, sprintf(
    paste0(
      "WITH p104 AS (",
      "  SELECT %s, MAX(%s) AS p104_ha FROM ena_raw WHERE ANIO = 2022 AND %s AND P104_SUP_ha IS NOT NULL GROUP BY 1, 2, 3, 4, 5, 6, 7",
      ") ",
      "SELECT c.ANIO, c.CCDD, c.CCPP, c.CCDI, c.CONGLOMERADO AS UPM, c.NSELUA AS ID_UA, c.UA, ",
      "  c.P204_COD, c.P204_NOM, %s AS p217_ha, p.p104_ha, ROUND(%s / NULLIF(p.p104_ha, 0), 2) AS ratio ",
      "FROM ena_raw c LEFT JOIN p104 p ON c.ANIO = p.ANIO AND c.CCDD = p.CCDD AND c.CCPP = p.CCPP AND c.CCDI = p.CCDI AND c.CONGLOMERADO = p.UPM AND c.NSELUA = p.ID_UA AND c.UA = p.UA ",
      "WHERE c.ANIO = 2022 AND %s AND %s AND %s AND %s > 10.0 * p.p104_ha"
    ),
    sql_llave_ua_select(), sql_num("P104_SUP_ha"), sql_f2_f3(),
    sql_num("c.P217_SUP_ha"), sql_num("c.P217_SUP_ha"),
    sql_f2_f3("c."), sql_f4("c."), sql_f5("c."), sql_num("c.P217_SUP_ha")
  ))

  # 4. P1202_EQUIV_1 > 1 en 2021, REGION = 4 en 2017, P219_CANT_1 >= 99999999, y conflictos CAP200E
  otros <- DBI::dbGetQuery(con, sprintf(
    paste0(
      "SELECT 'P1202_EQUIV_1>1' AS caso, ANIO, COALESCE(RESFIN,'<N>') AS resfin, COALESCE(CODIGO,'<N>') AS codigo, ",
      "  P1202_EQUIV_1 AS val1, P1202_UM AS val2, COUNT(*) AS n ",
      "FROM ena_raw WHERE %s > 1 GROUP BY 1,2,3,4,5,6 ",
      "UNION ALL ",
      "SELECT 'REGION=4', ANIO, COALESCE(RESFIN,'<N>'), COALESCE(CODIGO,'<N>'), REGION, CCDD, COUNT(*) ",
      "FROM ena_raw WHERE REGION = '4' GROUP BY 1,2,3,4,5,6 ",
      "UNION ALL ",
      "SELECT 'P219_CANT_1>=99999999', ANIO, COALESCE(RESFIN,'<N>'), COALESCE(CODIGO,'<N>'), P219_CANT_1, P204_NOM, COUNT(*) ",
      "FROM ena_raw WHERE %s >= 99999999 GROUP BY 1,2,3,4,5,6 ",
      "UNION ALL ",
      "SELECT 'P101>89', ANIO, COALESCE(RESFIN,'<N>'), COALESCE(CODIGO,'<N>'), P101, '', COUNT(*) ",
      "FROM ena_raw WHERE %s > 89 GROUP BY 1,2,3,4,5,6"
    ),
    sql_num("P1202_EQUIV_1"), sql_num("P219_CANT_1"), sql_num("P101")
  ))

  # 5. NUM_PARCELAS armonizado (P103/P1201/P102+P145) rango 1-500 en UAs de cultivo
  num_parc <- DBI::dbGetQuery(con, sprintf(
    paste0(
      "WITH uas_cult AS (",
      "  SELECT DISTINCT %s FROM ena_raw WHERE %s AND %s AND %s",
      "), np AS (",
      "  SELECT %s, ",
      "    MAX(CASE WHEN ANIO = 2018 THEN %s WHEN ANIO >= 2023 THEN %s ELSE %s END) AS base_p, ",
      "    MAX(CASE WHEN ANIO >= 2023 THEN %s END) AS p145_v ",
      "  FROM ena_raw WHERE %s GROUP BY 1, 2, 3, 4, 5, 6, 7",
      ") ",
      "SELECT u.ANIO, COUNT(*) AS n_uas, ",
      "  SUM(CASE WHEN p.base_p IS NULL THEN 1 ELSE 0 END) AS n_null, ",
      "  SUM(CASE WHEN (p.base_p + COALESCE(p.p145_v, 0)) < 1 OR (p.base_p + COALESCE(p.p145_v, 0)) > 500 THEN 1 ELSE 0 END) AS n_fuera_1_500, ",
      "  MIN(p.base_p + COALESCE(p.p145_v, 0)) AS min_np, ",
      "  MAX(p.base_p + COALESCE(p.p145_v, 0)) AS max_np ",
      "FROM uas_cult u LEFT JOIN np p ON %s GROUP BY u.ANIO ORDER BY u.ANIO"
    ),
    sql_llave_ua_select(), sql_f2_f3(), sql_f4(), sql_f5(),
    sql_llave_ua_select(),
    sql_num("P1201"), sql_num("P102"), sql_num("P103"), sql_num("P145"),
    sql_f2_f3(),
    sql_llave_ua_join("u", "p")
  ))

  # 6. Detalle de la 1 fila sin pareja en CAP200E (2021) y los 5 conflictos P236/P238/P240
  cap200e_conf <- DBI::dbGetQuery(con, sprintf(
    paste0(
      "SELECT %s, P234_COD, COUNT(*) AS n_filas, ",
      "  STRING_AGG(COALESCE(P236,'<N>'), '|') AS p236s, ",
      "  STRING_AGG(COALESCE(P238,'<N>'), '|') AS p238s, ",
      "  STRING_AGG(COALESCE(P240,'<N>'), '|') AS p240s ",
      "FROM ena_raw WHERE %s AND P234_COD IS NOT NULL AND (ANIO < 2025 OR MODULO_ORIGEN = 'CAP200E') ",
      "GROUP BY 1, 2, 3, 4, 5, 6, 7, 8 ",
      "HAVING COUNT(DISTINCT %s) > 1 OR COUNT(DISTINCT %s) > 1 OR COUNT(DISTINCT %s) > 1 ",
      "ORDER BY 1, 2, 8"
    ),
    sql_llave_ua_select(), sql_f2_f3(),
    sql_int("P236"), sql_int("P238"), sql_int("P240")
  ))

  # 2b. Inspeccionar las 2 UAs fusionadas por CORR-10 en 2021 (17-01-01-16779-00081-12 y 17-01-01-16781-00002-1) y tolerancia 1e-4 vs 1e-9
  peso21_detalle <- DBI::dbGetQuery(con, sprintf(
    paste0(
      "SELECT CCDD, CCPP, CCDI, CONGLOMERADO AS UPM, NSELUA AS ID_UA, UA, ",
      "  RESFIN, CODIGO, FACTOR, COUNT(*) AS n_filas, ",
      "  COUNT(P204_TIPO) AS n_p204, COUNT(P104_SUP_ha) AS n_p104, COUNT(P1102) AS n_p1102 ",
      "FROM ena_raw ",
      "WHERE ANIO = 2021 AND CCDD = '17' AND CCPP = '01' AND CCDI = '01' ",
      "  AND ((CONGLOMERADO = '16779' AND NSELUA = '00081' AND UA = '12') ",
      "    OR (CONGLOMERADO = '16781' AND NSELUA = '00002' AND UA = '1')) ",
      "GROUP BY 1,2,3,4,5,6,7,8,9 ORDER BY 4,5,6,9"
    )
  ))

  peso21_tol <- DBI::dbGetQuery(con, sprintf(
    paste0(
      "WITH min_all AS (",
      "  SELECT %s, MIN(%s) AS min_f FROM ena_raw WHERE ANIO = 2021 AND FACTOR IS NOT NULL GROUP BY 1,2,3,4,5,6,7",
      "), cult AS (",
      "  SELECT %s, %s AS f_cult, COUNT(*) AS n_cult FROM ena_raw WHERE ANIO = 2021 AND %s GROUP BY 1,2,3,4,5,6,7,8",
      ") ",
      "SELECT ",
      "  SUM(CASE WHEN c.f_cult - m.min_f > 1e-9 THEN 1 ELSE 0 END) AS uas_gt_1e9, ",
      "  SUM(CASE WHEN c.f_cult - m.min_f > 1e-9 THEN c.n_cult ELSE 0 END) AS filas_gt_1e9, ",
      "  SUM(CASE WHEN c.f_cult - m.min_f > 1e-4 THEN 1 ELSE 0 END) AS uas_gt_1e4, ",
      "  SUM(CASE WHEN c.f_cult - m.min_f > 1e-4 THEN c.n_cult ELSE 0 END) AS filas_gt_1e4 ",
      "FROM cult c LEFT JOIN min_all m ON %s"
    ),
    sql_llave_ua_select(), sql_num("FACTOR"),
    sql_llave_ua_select(), sql_num("FACTOR"), sql_universo_legado(),
    sql_llave_ua_join("c", "m")
  ))

  # 7. Coincidencia P204_COD vs P234_COD en la misma fila (2015-2024) y cultivo sin pareja en 2021
  p204_vs_p234_misma <- DBI::dbGetQuery(con, sprintf(
    paste0(
      "SELECT ANIO, COUNT(*) AS n_ambos_misma_fila, ",
      "  SUM(CASE WHEN P204_COD = P234_COD THEN 1 ELSE 0 END) AS n_iguales, ",
      "  SUM(CASE WHEN P204_COD != P234_COD THEN 1 ELSE 0 END) AS n_distintos ",
      "FROM ena_raw WHERE %s AND %s AND %s AND P234_COD IS NOT NULL ",
      "GROUP BY ANIO ORDER BY ANIO"
    ),
    sql_f2_f3(), sql_f4(), sql_f5()
  ))

  # 8. Impacto en filas-cultivo de C09 IS NULL vs C09 > 50 ha por anio
  c09_filas_null <- DBI::dbGetQuery(con, sprintf(
    paste0(
      "WITH c09_1522 AS (",
      "  SELECT %s, ",
      "    SUM(CASE WHEN P1206_SUP_1 IS NOT NULL THEN %s + COALESCE(%s, 0.0)/1000.0 END) * ",
      "    MAX(CASE WHEN P1202_EQUIV_1 IS NOT NULL THEN %s + COALESCE(%s, 0.0)/10000.0 END) AS c09_ha ",
      "  FROM ena_raw WHERE ANIO <= 2022 AND %s GROUP BY 1,2,3,4,5,6,7",
      "), c09_2325 AS (",
      "  SELECT %s, ",
      "    SUM(CASE WHEN %s < 9000 AND (ANIO < 2025 OR COALESCE(MODULO_ORIGEN, '') != 'USOSTIERRA') THEN %s END) AS c09_ha ",
      "  FROM ena_raw WHERE ANIO >= 2023 AND %s AND P117_SUP_ha IS NOT NULL GROUP BY 1,2,3,4,5,6,7",
      "), c09_ua AS (",
      "  SELECT * FROM c09_1522 UNION ALL SELECT * FROM c09_2325",
      "), cult AS (",
      "  SELECT %s FROM ena_raw WHERE %s AND %s AND %s",
      ") ",
      "SELECT c.ANIO, COUNT(*) AS n_filas_f1f5, ",
      "  SUM(CASE WHEN u.c09_ha IS NULL THEN 1 ELSE 0 END) AS filas_c09_null, ",
      "  SUM(CASE WHEN u.c09_ha > 50.0 THEN 1 ELSE 0 END) AS filas_c09_gt50, ",
      "  SUM(CASE WHEN COALESCE(u.c09_ha, 0.0) <= 50.0 THEN 1 ELSE 0 END) AS filas_tras_coalesce_le50 ",
      "FROM cult c LEFT JOIN c09_ua u ON %s GROUP BY c.ANIO ORDER BY c.ANIO"
    ),
    sql_llave_ua_select(),
    sql_num("P1206_SUP_1"), sql_num("P1206_SUP_2"),
    sql_num("P1202_EQUIV_1"), sql_num("P1202_EQUIV_2"), sql_f2_f3(),
    sql_llave_ua_select(), sql_int("P115_COD"), sql_num("P117_SUP_ha"), sql_f2_f3(),
    sql_llave_ua_select(), sql_f2_f3(), sql_f4(), sql_f5(),
    sql_llave_ua_join("c", "u")
  ))

  list(
    comas_texto = comas_texto,
    p101_reglas = p101_reglas,
    p217_2022 = p217_2022,
    otros = otros,
    num_parc = num_parc,
    cap200e_conf = cap200e_conf,
    peso21_detalle = peso21_detalle,
    peso21_tol = peso21_tol,
    p204_vs_p234_misma = p204_vs_p234_misma,
    c09_filas_null = c09_filas_null
  )
}

# --- Ejecucion principal -----------------------------------------------------
t0 <- proc.time()[["elapsed"]]
con <- abrir_ena_raw()
on.exit(cerrar_ena_raw(con), add = TRUE)

cat("=== VERIFICACION DE DISCREPANCIAS PUNTO 7 ===\n")
p219_yr <- verificar_p219_por_anio(con)
guardar_csv(p219_yr, "p7_verif_p219_por_anio")
print(p219_yr, row.names = FALSE)

p219_all <- verificar_p219_todos_codigo(con)
guardar_csv(p219_all, "p7_verif_p219_por_anio_codigo")

w21 <- verificar_peso_2021_extra(con)
guardar_csv(w21, "p7_verif_peso_2021_extra")
print(w21, row.names = FALSE)

rf21 <- verificar_resfin_multi_2021(con)
guardar_csv(rf21, "p7_verif_resfin_multi_2021")
print(rf21, row.names = FALSE)

d15 <- verificar_distorsion_2015_coalesce(con)
guardar_csv(d15, "p7_verif_distorsion_2015_coalesce")
print(d15, row.names = FALSE)

cat("\n=== CASOS BORDE ===\n")
cb <- auditar_casos_borde(con)
guardar_csv(cb$comas_texto, "p2_verif_comas_texto")
print(cb$comas_texto, row.names = FALSE)
guardar_csv(cb$p101_reglas, "p2_verif_p101_reglas")
print(cb$p101_reglas, row.names = FALSE)
guardar_csv(cb$p217_2022, "p5_verif_p217_2022_gt10x")
print(cb$p217_2022, row.names = FALSE)
guardar_csv(cb$otros, "p2_verif_otros_borde")
print(cb$otros, row.names = FALSE)
guardar_csv(cb$num_parc, "p5_verif_num_parcelas_arm")
print(cb$num_parc, row.names = FALSE)
guardar_csv(cb$cap200e_conf, "p4_verif_cap200e_conflictos_detalle")
print(cb$cap200e_conf, row.names = FALSE)
guardar_csv(cb$peso21_detalle, "p7_verif_peso_2021_corr10_uas")
print(cb$peso21_detalle, row.names = FALSE)
guardar_csv(cb$peso21_tol, "p7_verif_peso_2021_tolerancias")
print(cb$peso21_tol, row.names = FALSE)
guardar_csv(cb$p204_vs_p234_misma, "p4_verif_p204_vs_p234_misma_fila")
print(cb$p204_vs_p234_misma, row.names = FALSE)
guardar_csv(cb$c09_filas_null, "p5_verif_c09_null_en_filas_cultivo")
print(cb$c09_filas_null, row.names = FALSE)

cat(sprintf("\nCompletado 52_diag_43a_verificacion_discrepancias en %.1f s\n", proc.time()[["elapsed"]] - t0))
