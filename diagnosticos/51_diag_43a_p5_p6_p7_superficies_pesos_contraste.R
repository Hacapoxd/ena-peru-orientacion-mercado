# Diagnóstico 4.3-A — Puntos 5 (Superficies), 6 (Peso y UPM) y 7 (Contraste)
# SOLO LECTURA sobre data/processed/ena_v2.duckdb (tabla ena_raw)

source("diagnosticos/48_diag_43a_utils.R")

auditar_c09_2015_2022 <- function(con) {
  DBI::dbGetQuery(con, sprintf(
    paste0(
      "WITH uas_cult AS (",
      "  SELECT DISTINCT %s FROM ena_raw WHERE ANIO <= 2022 AND %s AND %s AND %s",
      "), ",
      "filas_ua AS (",
      "  SELECT %s, ",
      "    CASE WHEN P1202_EQUIV_1 IS NOT NULL THEN %s + COALESCE(%s, 0.0) / 10000.0 END AS eq_1202, ",
      "    CASE WHEN P1206_SUP_1 IS NOT NULL OR P1206_SUP_2 IS NOT NULL THEN COALESCE(%s, 0.0) + COALESCE(%s, 0.0) / 1000.0 END AS sup_1206, ",
      "    (P1206_SUP_1 IS NOT NULL OR P1206_SUP_2 IS NOT NULL) AS tiene_sup, ",
      "    (P1202_EQUIV_1 IS NOT NULL) AS tiene_eq ",
      "  FROM ena_raw WHERE ANIO <= 2022 AND %s",
      "), ",
      "por_ua AS (",
      "  SELECT ANIO, CCDD, CCPP, CCDI, UPM, ID_UA, UA, ",
      "    COUNT(DISTINCT eq_1202) AS n_eq_distintas, ",
      "    MAX(eq_1202) AS eq_max, ",
      "    SUM(CASE WHEN tiene_sup THEN 1 ELSE 0 END) AS n_filas_sup, ",
      "    SUM(CASE WHEN tiene_sup AND tiene_eq THEN 1 ELSE 0 END) AS n_filas_sup_y_eq_misma, ",
      "    SUM(CASE WHEN tiene_sup AND NOT tiene_eq THEN 1 ELSE 0 END) AS n_filas_sup_sin_eq_misma, ",
      "    SUM(sup_1206) AS sum_p1206 ",
      "  FROM filas_ua GROUP BY 1, 2, 3, 4, 5, 6, 7",
      ") ",
      "SELECT u.ANIO, ",
      "  COUNT(*) AS n_uas_cultivo, ",
      "  SUM(CASE WHEN COALESCE(p.n_eq_distintas, 0) = 0 THEN 1 ELSE 0 END) AS uas_sin_equiv, ",
      "  SUM(CASE WHEN COALESCE(p.n_eq_distintas, 0) > 1 THEN 1 ELSE 0 END) AS uas_multi_equiv, ",
      "  SUM(CASE WHEN COALESCE(p.n_filas_sup, 0) > 0 AND COALESCE(p.n_eq_distintas, 0) = 0 THEN 1 ELSE 0 END) AS uas_con_p1206_sin_equiv, ",
      "  SUM(CASE WHEN COALESCE(p.n_filas_sup, 0) = 0 THEN 1 ELSE 0 END) AS uas_sin_p1206, ",
      "  SUM(COALESCE(p.n_filas_sup, 0)) AS total_filas_p1206_en_uas_cult, ",
      "  SUM(COALESCE(p.n_filas_sup_y_eq_misma, 0)) AS filas_sup_y_eq_misma_fila, ",
      "  SUM(COALESCE(p.n_filas_sup_sin_eq_misma, 0)) AS filas_sup_y_eq_distinta_fila, ",
      "  SUM(CASE WHEN p.sum_p1206 * p.eq_max > 50.0 THEN 1 ELSE 0 END) AS uas_c09_gt_50_f1f5 ",
      "FROM uas_cult u ",
      "LEFT JOIN por_ua p ON %s ",
      "GROUP BY u.ANIO ORDER BY u.ANIO"
    ),
    sql_llave_ua_select(), sql_f2_f3(), sql_f4(), sql_f5(),
    sql_llave_ua_select(),
    sql_num("P1202_EQUIV_1"), sql_num("P1202_EQUIV_2"),
    sql_num("P1206_SUP_1"), sql_num("P1206_SUP_2"),
    sql_f2_f3(),
    sql_llave_ua_join("u", "p")
  ))
}

auditar_c09_2023_2025 <- function(con) {
  # 1. Verificacion de duplicacion USOSTIERRA en 2025 y codigos P115_COD
  usos_mod_2025 <- DBI::dbGetQuery(con, sprintf(
    paste0(
      "SELECT COALESCE(MODULO_ORIGEN, '<NULL>') AS modulo_origen, ",
      "  COUNT(*) AS n_filas_total, ",
      "  SUM(CASE WHEN %s THEN 1 ELSE 0 END) AS n_filas_f2f3, ",
      "  SUM(CASE WHEN %s AND %s < 9000 THEN 1 ELSE 0 END) AS n_filas_cod_lt9000_f2f3, ",
      "  SUM(CASE WHEN %s AND %s >= 9000 THEN 1 ELSE 0 END) AS n_filas_cod_ge9000_f2f3, ",
      "  SUM(CASE WHEN %s AND P115_COD IS NULL THEN 1 ELSE 0 END) AS n_filas_cod_null_f2f3, ",
      "  SUM(CASE WHEN %s AND %s < 9000 THEN %s ELSE 0 END) AS suma_ha_lt9000_f2f3, ",
      "  SUM(CASE WHEN %s THEN %s ELSE 0 END) AS suma_ha_todos_f2f3 ",
      "FROM ena_raw WHERE ANIO = 2025 AND (P117_SUP_ha IS NOT NULL OR P115_COD IS NOT NULL) ",
      "GROUP BY 1 ORDER BY n_filas_total DESC"
    ),
    sql_f2_f3(),
    sql_f2_f3(), sql_int("P115_COD"),
    sql_f2_f3(), sql_int("P115_COD"),
    sql_f2_f3(),
    sql_f2_f3(), sql_int("P115_COD"), sql_num("P117_SUP_ha"),
    sql_f2_f3(), sql_num("P117_SUP_ha")
  ))

  # Comparacion UA a UA en 2025: CAP100A_04 vs USOSTIERRA
  dup_2025_ua <- DBI::dbGetQuery(con, sprintf(
    paste0(
      "WITH a AS (",
      "  SELECT %s, COUNT(*) AS n_a, SUM(%s) AS sum_a ",
      "  FROM ena_raw WHERE ANIO = 2025 AND %s AND MODULO_ORIGEN = 'CAP100A_04' AND %s < 9000 ",
      "  GROUP BY 1, 2, 3, 4, 5, 6, 7",
      "), b AS (",
      "  SELECT %s, COUNT(*) AS n_b, SUM(%s) AS sum_b ",
      "  FROM ena_raw WHERE ANIO = 2025 AND %s AND MODULO_ORIGEN = 'USOSTIERRA' AND %s < 9000 ",
      "  GROUP BY 1, 2, 3, 4, 5, 6, 7",
      ") ",
      "SELECT COUNT(*) AS n_uas_union, ",
      "  SUM(CASE WHEN a.n_a IS NOT NULL AND b.n_b IS NOT NULL THEN 1 ELSE 0 END) AS uas_en_ambos, ",
      "  SUM(CASE WHEN a.n_a IS NOT NULL AND b.n_b IS NULL THEN 1 ELSE 0 END) AS uas_solo_cap100a04, ",
      "  SUM(CASE WHEN a.n_a IS NULL AND b.n_b IS NOT NULL THEN 1 ELSE 0 END) AS uas_solo_usostierra, ",
      "  SUM(CASE WHEN a.n_a = b.n_b AND ABS(a.sum_a - b.sum_b) < 1e-6 THEN 1 ELSE 0 END) AS uas_identicas_n_y_suma, ",
      "  MAX(ABS(COALESCE(a.sum_a, 0) - COALESCE(b.sum_b, 0))) AS max_abs_diff_ha ",
      "FROM a FULL OUTER JOIN b ON %s"
    ),
    sql_llave_ua_select(), sql_num("P117_SUP_ha"), sql_f2_f3(), sql_int("P115_COD"),
    sql_llave_ua_select(), sql_num("P117_SUP_ha"), sql_f2_f3(), sql_int("P115_COD"),
    sql_llave_ua_join("a", "b")
  ))

  # 2. Resumen 2023-2025 en UAs de cultivo (con y sin P115_COD < 9000)
  c09_2325 <- DBI::dbGetQuery(con, sprintf(
    paste0(
      "WITH uas_cult AS (",
      "  SELECT DISTINCT %s FROM ena_raw WHERE ANIO >= 2023 AND %s AND %s AND %s",
      "), ",
      "p117 AS (",
      "  SELECT %s, ",
      "    SUM(CASE WHEN %s < 9000 THEN %s END) AS c09_lt9000, ",
      "    SUM(%s) AS c09_sin_filtro_cod, ",
      "    SUM(CASE WHEN %s < 9000 THEN 1 ELSE 0 END) AS n_filas_lt9000, ",
      "    SUM(CASE WHEN %s >= 9000 THEN 1 ELSE 0 END) AS n_filas_ge9000, ",
      "    SUM(CASE WHEN P115_COD IS NULL AND P117_SUP_ha IS NOT NULL THEN 1 ELSE 0 END) AS n_filas_cod_null ",
      "  FROM ena_raw ",
      "  WHERE ANIO >= 2023 AND %s AND P117_SUP_ha IS NOT NULL ",
      "    AND (ANIO < 2025 OR COALESCE(MODULO_ORIGEN, '') != 'USOSTIERRA') ",
      "  GROUP BY 1, 2, 3, 4, 5, 6, 7",
      ") ",
      "SELECT u.ANIO, ",
      "  COUNT(*) AS n_uas_cultivo, ",
      "  SUM(CASE WHEN p.c09_lt9000 IS NULL THEN 1 ELSE 0 END) AS uas_c09_null, ",
      "  SUM(CASE WHEN p.c09_lt9000 = 0 THEN 1 ELSE 0 END) AS uas_c09_cero, ",
      "  SUM(CASE WHEN p.c09_lt9000 > 50.0 THEN 1 ELSE 0 END) AS uas_c09_gt50_lt9000, ",
      "  SUM(CASE WHEN p.c09_sin_filtro_cod > 50.0 THEN 1 ELSE 0 END) AS uas_c09_gt50_todos_cod, ",
      "  SUM(COALESCE(p.n_filas_lt9000, 0)) AS n_filas_lt9000, ",
      "  SUM(COALESCE(p.n_filas_ge9000, 0)) AS n_filas_ge9000, ",
      "  SUM(COALESCE(p.n_filas_cod_null, 0)) AS n_filas_cod_null ",
      "FROM uas_cult u ",
      "LEFT JOIN p117 p ON %s ",
      "GROUP BY u.ANIO ORDER BY u.ANIO"
    ),
    sql_llave_ua_select(), sql_f2_f3(), sql_f4(), sql_f5(),
    sql_llave_ua_select(),
    sql_int("P115_COD"), sql_num("P117_SUP_ha"),
    sql_num("P117_SUP_ha"),
    sql_int("P115_COD"), sql_int("P115_COD"),
    sql_f2_f3(),
    sql_llave_ua_join("u", "p")
  ))

  list(usos_mod_2025 = usos_mod_2025, dup_2025_ua = dup_2025_ua, resumen_2325 = c09_2325)
}

auditar_p104_y_p144 <- function(con) {
  # P104 segun DEC §4.1 #1 por anio en UAs de cultivo
  p104_anual <- DBI::dbGetQuery(con, sprintf(
    paste0(
      "WITH uas_cult AS (",
      "  SELECT DISTINCT %s FROM ena_raw WHERE %s AND %s AND %s",
      "), ",
      "raw_p104 AS (",
      "  SELECT %s, ",
      "    CASE ",
      "      WHEN ANIO = 2015 AND P104_SUP_1 IS NOT NULL AND P104_EQUIV_1 IS NOT NULL ",
      "        THEN (%s + COALESCE(%s, 0.0)/1000.0) * (%s + COALESCE(%s, 0.0)/10000.0) ",
      "      WHEN ANIO = 2018 AND P1202_ENT IS NOT NULL AND P1202_EQUIV_1 IS NOT NULL ",
      "        THEN (%s + COALESCE(%s, 0.0)/1000.0) * (%s + COALESCE(%s, 0.0)/10000.0) ",
      "      WHEN ANIO NOT IN (2015, 2018) AND P104_SUP_ha IS NOT NULL ",
      "        THEN %s ",
      "    END AS p104_base, ",
      "    CASE WHEN ANIO >= 2023 AND P146_SUP_ha IS NOT NULL THEN %s END AS p146_ha ",
      "  FROM ena_raw WHERE %s",
      "), ",
      "por_ua AS (",
      "  SELECT ANIO, CCDD, CCPP, CCDI, UPM, ID_UA, UA, ",
      "    COUNT(DISTINCT ROUND(p104_base, 6)) AS n_dist_p104, ",
      "    COUNT(DISTINCT ROUND(p146_ha, 6)) AS n_dist_p146, ",
      "    MIN(p104_base) AS p104_min, MAX(p104_base) AS p104_max, ",
      "    MAX(p146_ha) AS p146_max ",
      "  FROM raw_p104 GROUP BY 1, 2, 3, 4, 5, 6, 7",
      ") ",
      "SELECT u.ANIO, ",
      "  COUNT(*) AS n_uas_cultivo, ",
      "  SUM(CASE WHEN COALESCE(p.n_dist_p104, 0) = 0 THEN 1 ELSE 0 END) AS uas_sin_p104, ",
      "  SUM(CASE WHEN COALESCE(p.n_dist_p104, 0) = 1 THEN 1 ELSE 0 END) AS uas_1_p104, ",
      "  SUM(CASE WHEN COALESCE(p.n_dist_p104, 0) > 1 THEN 1 ELSE 0 END) AS uas_multi_p104, ",
      "  SUM(CASE WHEN COALESCE(p.n_dist_p146, 0) > 1 THEN 1 ELSE 0 END) AS uas_multi_p146, ",
      "  SUM(CASE WHEN p.p146_max IS NOT NULL THEN 1 ELSE 0 END) AS uas_con_p146, ",
      "  SUM(CASE WHEN p.p104_min = 0 THEN 1 ELSE 0 END) AS uas_p104_cero, ",
      "  MIN(p.p104_min) AS min_p104, ",
      "  MEDIAN(p.p104_min + COALESCE(p.p146_max, 0.0)) AS med_p104_final, ",
      "  MAX(p.p104_max + COALESCE(p.p146_max, 0.0)) AS max_p104_final ",
      "FROM uas_cult u ",
      "LEFT JOIN por_ua p ON %s ",
      "GROUP BY u.ANIO ORDER BY u.ANIO"
    ),
    sql_llave_ua_select(), sql_f2_f3(), sql_f4(), sql_f5(),
    sql_llave_ua_select(),
    sql_num("P104_SUP_1"), sql_num("P104_SUP_2"), sql_num("P104_EQUIV_1"), sql_num("P104_EQUIV_2"),
    sql_num("P1202_ENT"), sql_num("P1202_DEC"), sql_num("P1202_EQUIV_1"), sql_num("P1202_EQUIV_2"),
    sql_num("P104_SUP_ha"), sql_num("P146_SUP_ha"),
    sql_f2_f3(),
    sql_llave_ua_join("u", "p")
  ))

  # P146 / P145 frente a P144 (2023-2025, en filas F2+F3 y en UAs de cultivo)
  p144_cruce <- DBI::dbGetQuery(con, sprintf(
    paste0(
      "WITH uas_cult AS (",
      "  SELECT DISTINCT %s FROM ena_raw WHERE ANIO >= 2023 AND %s AND %s AND %s",
      "), ",
      "cap100 AS (",
      "  SELECT %s, ",
      "    COALESCE(P144, '<NULL>') AS p144, ",
      "    P145 IS NOT NULL AS tiene_p145, ",
      "    P146_SUP_ha IS NOT NULL AS tiene_p146_ha, ",
      "    (P146_SUP_1 IS NOT NULL AND P146_EQUIV_1 IS NOT NULL) AS tiene_p146_comp, ",
      "    ABS(%s - (%s + COALESCE(%s, 0.0)/1000.0) * (%s + COALESCE(%s, 0.0)/10000.0)) AS diff_p146_formula ",
      "  FROM ena_raw ",
      "  WHERE ANIO >= 2023 AND %s AND (P144 IS NOT NULL OR P145 IS NOT NULL OR P146_SUP_ha IS NOT NULL)",
      ") ",
      "SELECT c.ANIO, c.p144, c.tiene_p145, c.tiene_p146_ha, c.tiene_p146_comp, ",
      "  COUNT(*) AS n_filas_f2f3, ",
      "  SUM(CASE WHEN u.ANIO IS NOT NULL THEN 1 ELSE 0 END) AS n_en_uas_cultivo, ",
      "  MAX(c.diff_p146_formula) AS max_diff_p146_formula ",
      "FROM cap100 c ",
      "LEFT JOIN uas_cult u ON %s ",
      "GROUP BY 1, 2, 3, 4, 5 ORDER BY 1, 2, 3, 4, 5"
    ),
    sql_llave_ua_select(), sql_f2_f3(), sql_f4(), sql_f5(),
    sql_llave_ua_select(),
    sql_num("P146_SUP_ha"), sql_num("P146_SUP_1"), sql_num("P146_SUP_2"),
    sql_num("P146_EQUIV_1"), sql_num("P146_EQUIV_2"),
    sql_f2_f3(),
    sql_llave_ua_join("c", "u")
  ))

  list(p104_anual = p104_anual, p144_cruce = p144_cruce)
}

auditar_p217 <- function(con) {
  sql_p217_cte <- sprintf(
    paste0(
      "WITH eq_ua AS (",
      "  SELECT %s, ",
      "    COUNT(DISTINCT CASE WHEN ANIO = 2015 AND P104_EQUIV_1 IS NOT NULL THEN %s + COALESCE(%s, 0.0)/10000.0 END) AS n_eq_15, ",
      "    MAX(CASE WHEN ANIO = 2015 AND P104_EQUIV_1 IS NOT NULL THEN %s + COALESCE(%s, 0.0)/10000.0 END) AS eq_15, ",
      "    COUNT(DISTINCT CASE WHEN ANIO = 2018 AND P1202_EQUIV_1 IS NOT NULL THEN %s + COALESCE(%s, 0.0)/10000.0 END) AS n_eq_18, ",
      "    MAX(CASE WHEN ANIO = 2018 AND P1202_EQUIV_1 IS NOT NULL THEN %s + COALESCE(%s, 0.0)/10000.0 END) AS eq_18, ",
      "    MAX(CASE WHEN ANIO = 2018 AND P1202_ENT IS NOT NULL AND P1202_EQUIV_1 IS NOT NULL THEN (%s + COALESCE(%s, 0.0)/1000.0) * (%s + COALESCE(%s, 0.0)/10000.0) END) AS p104_18, ",
      "    MAX(CASE WHEN ANIO = 2018 THEN P1202_UM END) AS p1202_um_18, ",
      "    MAX(CASE WHEN ANIO = 2015 AND P104_SUP_1 IS NOT NULL AND P104_EQUIV_1 IS NOT NULL THEN (%s + COALESCE(%s, 0.0)/1000.0) * (%s + COALESCE(%s, 0.0)/10000.0) END) AS p104_15, ",
      "    MAX(CASE WHEN ANIO NOT IN (2015, 2018) THEN %s END) AS p104_ofi, ",
      "    MAX(CASE WHEN ANIO >= 2023 THEN %s END) AS p146_ofi ",
      "  FROM ena_raw WHERE %s GROUP BY 1, 2, 3, 4, 5, 6, 7",
      "), ",
      "cult AS (",
      "  SELECT %s, P204_COD, P204_NOM, P204_TIPO, P217_SUP_1, P217_SUP_2, P217_SUP_ha, P219_EQUIV_KG, ",
      "    CASE ",
      "      WHEN c.ANIO = 2015 THEN (%s + COALESCE(%s, 0.0)/1000.0) * e.eq_15 ",
      "      WHEN c.ANIO = 2018 THEN (%s + COALESCE(%s, 0.0)/1000.0) * e.eq_18 ",
      "      ELSE %s ",
      "    END AS p217_calc, ",
      "    CASE ",
      "      WHEN c.ANIO = 2015 THEN e.p104_15 ",
      "      WHEN c.ANIO = 2018 THEN e.p104_18 ",
      "      ELSE e.p104_ofi + COALESCE(e.p146_ofi, 0.0) ",
      "    END AS p104_calc, ",
      "    e.n_eq_15, e.n_eq_18, e.eq_15, e.eq_18, e.p1202_um_18, ",
      "    (%s) AS en_legado ",
      "  FROM (SELECT %s, P204_COD, P204_NOM, P204_TIPO, P217_SUP_1, P217_SUP_2, P217_SUP_ha, P219_EQUIV_KG, P220_1_VAL, P220_1_CANT_1, RESFIN, CODIGO FROM ena_raw WHERE %s AND %s AND %s) c ",
      "  LEFT JOIN eq_ua e ON %s",
      ")"
    ),
    sql_llave_ua_select(),
    sql_num("P104_EQUIV_1"), sql_num("P104_EQUIV_2"),
    sql_num("P104_EQUIV_1"), sql_num("P104_EQUIV_2"),
    sql_num("P1202_EQUIV_1"), sql_num("P1202_EQUIV_2"),
    sql_num("P1202_EQUIV_1"), sql_num("P1202_EQUIV_2"),
    sql_num("P1202_ENT"), sql_num("P1202_DEC"), sql_num("P1202_EQUIV_1"), sql_num("P1202_EQUIV_2"),
    sql_num("P104_SUP_1"), sql_num("P104_SUP_2"), sql_num("P104_EQUIV_1"), sql_num("P104_EQUIV_2"),
    sql_num("P104_SUP_ha"), sql_num("P146_SUP_ha"),
    sql_f2_f3(),
    "c.ANIO, c.CCDD, c.CCPP, c.CCDI, c.UPM, c.ID_UA, c.UA",
    sql_num("c.P217_SUP_1"), sql_num("c.P217_SUP_2"),
    sql_num("c.P217_SUP_1"), sql_num("c.P217_SUP_2"),
    sql_num("c.P217_SUP_ha"),
    sql_universo_legado("c."),
    sql_llave_ua_select(), sql_f2_f3(), sql_f4(), sql_f5(),
    sql_llave_ua_join("c", "e")
  )

  resumen <- DBI::dbGetQuery(con, paste0(
    sql_p217_cte,
    " SELECT ANIO, COUNT(*) AS n_filas_f1f5, ",
    "   SUM(CASE WHEN p217_calc IS NULL THEN 1 ELSE 0 END) AS n_p217_null, ",
    "   SUM(CASE WHEN p217_calc = 0 THEN 1 ELSE 0 END) AS n_p217_cero, ",
    "   SUM(CASE WHEN p217_calc < 0.0001 THEN 1 ELSE 0 END) AS n_p217_lt_00001, ",
    "   SUM(CASE WHEN p217_calc > 0 AND p217_calc < 0.0001 THEN 1 ELSE 0 END) AS n_p217_pos_lt_00001, ",
    "   SUM(CASE WHEN ANIO = 2015 AND n_eq_15 > 1 THEN 1 ELSE 0 END) AS filas_multi_eq15, ",
    "   SUM(CASE WHEN ANIO = 2018 AND n_eq_18 > 1 THEN 1 ELSE 0 END) AS filas_multi_eq18, ",
    "   SUM(CASE WHEN p217_calc > 10.0 * p104_calc THEN 1 ELSE 0 END) AS n_gt_10x_p104_f1f5, ",
    "   SUM(CASE WHEN en_legado AND p217_calc > 10.0 * p104_calc THEN 1 ELSE 0 END) AS n_gt_10x_p104_legado, ",
    "   MEDIAN(CASE WHEN p217_calc >= 0.0001 THEN p217_calc END) AS med_p217_ha, ",
    "   MAX(p217_calc) AS max_p217_ha ",
    " FROM cult GROUP BY ANIO ORDER BY ANIO"
  ))

  casos_2018 <- DBI::dbGetQuery(con, paste0(
    sql_p217_cte,
    " SELECT ANIO, CCDD, CCPP, CCDI, UPM, ID_UA, UA, P204_COD, P204_NOM, ",
    "   P217_SUP_1, P217_SUP_2, p1202_um_18, eq_18, p104_calc AS p104_ha, ",
    "   p217_calc AS p217_ha, ROUND(p217_calc / NULLIF(p104_calc, 0), 2) AS ratio_p217_p104, en_legado ",
    " FROM cult WHERE ANIO = 2018 AND p217_calc > 10.0 * p104_calc ",
    " ORDER BY ratio_p217_p104 DESC"
  ))

  list(resumen = resumen, casos_2018 = casos_2018)
}

auditar_peso_y_upm <- function(con) {
  DBI::dbGetQuery(con, sprintf(
    paste0(
      "WITH min_global AS (",
      "  SELECT %s, MIN(%s) AS peso_min_todos_modulos ",
      "  FROM ena_raw WHERE %s IS NOT NULL GROUP BY 1, 2, 3, 4, 5, 6, 7",
      "), ",
      "cult AS (",
      "  SELECT %s, ",
      "    %s AS peso_raw, ",
      "    %s AS peso_num ",
      "  FROM ena_raw WHERE %s AND %s AND %s",
      "), ",
      "por_ua AS (",
      "  SELECT c.ANIO, c.CCDD, c.CCPP, c.CCDI, c.UPM, c.ID_UA, c.UA, ",
      "    COUNT(*) AS n_cult, ",
      "    COUNT(DISTINCT c.peso_num) AS n_pesos_dist_cult, ",
      "    SUM(CASE WHEN ABS(c.peso_num - m.peso_min_todos_modulos) > 1e-9 THEN 1 ELSE 0 END) AS n_cult_dif_min ",
      "  FROM cult c LEFT JOIN min_global m ON %s ",
      "  GROUP BY 1, 2, 3, 4, 5, 6, 7",
      ") ",
      "SELECT c.ANIO, ",
      "  COUNT(*) AS n_filas_cultivo, ",
      "  SUM(CASE WHEN c.peso_raw IS NULL THEN 1 ELSE 0 END) AS n_peso_null, ",
      "  SUM(CASE WHEN c.peso_raw IS NOT NULL AND c.peso_num IS NULL THEN 1 ELSE 0 END) AS n_peso_no_num, ",
      "  SUM(CASE WHEN c.peso_num = 0 THEN 1 ELSE 0 END) AS n_peso_cero, ",
      "  SUM(CASE WHEN c.peso_num < 0 THEN 1 ELSE 0 END) AS n_peso_neg, ",
      "  SUM(CASE WHEN c.UPM IS NULL THEN 1 ELSE 0 END) AS n_upm_null, ",
      "  MIN(c.peso_num) AS min_peso, MEDIAN(c.peso_num) AS med_peso, MAX(c.peso_num) AS max_peso, ",
      "  (SELECT COUNT(*) FROM por_ua u WHERE u.ANIO = c.ANIO) AS n_uas, ",
      "  (SELECT SUM(CASE WHEN u.n_pesos_dist_cult > 1 THEN 1 ELSE 0 END) FROM por_ua u WHERE u.ANIO = c.ANIO) AS uas_multi_peso_cultivo, ",
      "  (SELECT SUM(CASE WHEN u.n_cult_dif_min > 0 THEN 1 ELSE 0 END) FROM por_ua u WHERE u.ANIO = c.ANIO) AS uas_dif_min_global, ",
      "  (SELECT COALESCE(SUM(u.n_cult_dif_min), 0) FROM por_ua u WHERE u.ANIO = c.ANIO) AS filas_dif_min_global ",
      "FROM cult c GROUP BY c.ANIO ORDER BY c.ANIO"
    ),
    sql_llave_ua_select(), sql_num(sql_peso()), sql_peso(),
    sql_llave_ua_select(), sql_peso(), sql_num(sql_peso()),
    sql_f2_f3(), sql_f4(), sql_f5(),
    sql_llave_ua_join("c", "m")
  ))
}

auditar_contraste_p7 <- function(con) {
  # 1. C09 > 50 ha por anio en universo legado (1,228,995 filas) y en F1-F5
  c09_contraste <- DBI::dbGetQuery(con, sprintf(
    paste0(
      "WITH uas_leg AS (",
      "  SELECT DISTINCT %s FROM ena_raw WHERE %s",
      "), uas_new AS (",
      "  SELECT DISTINCT %s FROM ena_raw WHERE %s AND %s AND %s",
      "), c09_1522 AS (",
      "  SELECT %s, ",
      "    SUM(CASE WHEN P1206_SUP_1 IS NOT NULL THEN %s + COALESCE(%s, 0.0)/1000.0 END) * ",
      "    MAX(CASE WHEN P1202_EQUIV_1 IS NOT NULL THEN %s + COALESCE(%s, 0.0)/10000.0 END) AS c09_ha ",
      "  FROM ena_raw WHERE ANIO <= 2022 AND %s GROUP BY 1, 2, 3, 4, 5, 6, 7",
      "), c09_2325 AS (",
      "  SELECT %s, ",
      "    SUM(CASE WHEN %s < 9000 AND (ANIO < 2025 OR COALESCE(MODULO_ORIGEN, '') != 'USOSTIERRA') THEN %s END) AS c09_lt9000, ",
      "    SUM(CASE WHEN (ANIO < 2025 OR COALESCE(MODULO_ORIGEN, '') != 'USOSTIERRA') THEN %s END) AS c09_todos ",
      "  FROM ena_raw WHERE ANIO >= 2023 AND %s AND P117_SUP_ha IS NOT NULL GROUP BY 1, 2, 3, 4, 5, 6, 7",
      "), c09_ua AS (",
      "  SELECT ANIO, CCDD, CCPP, CCDI, UPM, ID_UA, UA, c09_ha AS c09_dec, c09_ha AS c09_sin_lt9000 FROM c09_1522 ",
      "  UNION ALL ",
      "  SELECT ANIO, CCDD, CCPP, CCDI, UPM, ID_UA, UA, c09_lt9000, c09_todos FROM c09_2325",
      ") ",
      "SELECT n.ANIO, ",
      "  COUNT(DISTINCT CASE WHEN l.ANIO IS NOT NULL THEN CONCAT_WS('|', n.CCDD, n.CCPP, n.CCDI, n.UPM, n.ID_UA, n.UA) END) AS n_uas_legado, ",
      "  COUNT(*) AS n_uas_f1f5, ",
      "  SUM(CASE WHEN l.ANIO IS NOT NULL AND c.c09_dec > 50.0 THEN 1 ELSE 0 END) AS gt50_legado_dec, ",
      "  SUM(CASE WHEN l.ANIO IS NOT NULL AND c.c09_sin_lt9000 > 50.0 THEN 1 ELSE 0 END) AS gt50_legado_sin_lt9000, ",
      "  SUM(CASE WHEN c.c09_dec > 50.0 THEN 1 ELSE 0 END) AS gt50_f1f5_dec ",
      "FROM uas_new n ",
      "LEFT JOIN uas_leg l ON %s ",
      "LEFT JOIN c09_ua c ON %s ",
      "GROUP BY n.ANIO ORDER BY n.ANIO"
    ),
    sql_llave_ua_select(), sql_universo_legado(),
    sql_llave_ua_select(), sql_f2_f3(), sql_f4(), sql_f5(),
    sql_llave_ua_select(),
    sql_num("P1206_SUP_1"), sql_num("P1206_SUP_2"),
    sql_num("P1202_EQUIV_1"), sql_num("P1202_EQUIV_2"),
    sql_f2_f3(),
    sql_llave_ua_select(),
    sql_int("P115_COD"), sql_num("P117_SUP_ha"),
    sql_num("P117_SUP_ha"), sql_f2_f3(),
    sql_llave_ua_join("n", "l"),
    sql_llave_ua_join("n", "c")
  ))

  # 2. P219 topes en universo legado vs F1-F5
  p219_c <- DBI::dbGetQuery(con, sprintf(
    paste0(
      "SELECT ",
      "  SUM(CASE WHEN %s THEN 1 ELSE 0 END) AS n_legado, ",
      "  SUM(CASE WHEN %s AND %s > 1000 THEN 1 ELSE 0 END) AS equiv_gt1000_legado, ",
      "  SUM(CASE WHEN %s AND %s >= 9999999 THEN 1 ELSE 0 END) AS cant1_ge9999999_legado, ",
      "  SUM(CASE WHEN %s AND %s >= 999 THEN 1 ELSE 0 END) AS cant2_ge999_legado, ",
      "  SUM(CASE WHEN %s AND %s AND %s THEN 1 ELSE 0 END) AS n_f1f5, ",
      "  SUM(CASE WHEN %s AND %s AND %s AND %s > 1000 THEN 1 ELSE 0 END) AS equiv_gt1000_f1f5, ",
      "  SUM(CASE WHEN %s AND %s AND %s AND %s >= 9999999 THEN 1 ELSE 0 END) AS cant1_ge9999999_f1f5, ",
      "  SUM(CASE WHEN %s AND %s AND %s AND %s >= 999 THEN 1 ELSE 0 END) AS cant2_ge999_f1f5 ",
      "FROM ena_raw"
    ),
    sql_universo_legado(),
    sql_universo_legado(), sql_num("P219_EQUIV_KG"),
    sql_universo_legado(), sql_num("P219_CANT_1"),
    sql_universo_legado(), sql_num("P219_CANT_2"),
    sql_f2_f3(), sql_f4(), sql_f5(),
    sql_f2_f3(), sql_f4(), sql_f5(), sql_num("P219_EQUIV_KG"),
    sql_f2_f3(), sql_f4(), sql_f5(), sql_num("P219_CANT_1"),
    sql_f2_f3(), sql_f4(), sql_f5(), sql_num("P219_CANT_2")
  ))

  # 3. Titulares edad 98-100 en filas de cultivo (legado vs F1-F5)
  edad_c <- DBI::dbGetQuery(con, sprintf(
    paste0(
      "WITH tit AS (",
      "  SELECT %s, MIN(%s) AS edad_tit ",
      "  FROM ena_raw WHERE %s AND %s = 1 AND P1104_A IS NOT NULL ",
      "  GROUP BY 1, 2, 3, 4, 5, 6, 7",
      "), cult AS (",
      "  SELECT %s, (%s) AS en_legado ",
      "  FROM ena_raw WHERE %s AND %s AND %s",
      ") ",
      "SELECT ",
      "  SUM(CASE WHEN c.en_legado AND t.edad_tit BETWEEN 98 AND 100 THEN 1 ELSE 0 END) AS filas_98_100_legado, ",
      "  SUM(CASE WHEN t.edad_tit BETWEEN 98 AND 100 THEN 1 ELSE 0 END) AS filas_98_100_f1f5, ",
      "  SUM(CASE WHEN c.en_legado AND t.edad_tit = 98 THEN 1 ELSE 0 END) AS filas_98_legado, ",
      "  SUM(CASE WHEN c.en_legado AND t.edad_tit = 99 THEN 1 ELSE 0 END) AS filas_99_legado, ",
      "  SUM(CASE WHEN c.en_legado AND t.edad_tit = 100 THEN 1 ELSE 0 END) AS filas_100_legado ",
      "FROM cult c LEFT JOIN tit t ON %s"
    ),
    sql_llave_ua_select(), sql_num("P1104_A"), sql_f2_f3(), sql_int("P1102"),
    sql_llave_ua_select(), sql_universo_legado(), sql_f2_f3(), sql_f4(), sql_f5(),
    sql_llave_ua_join("c", "t")
  ))

  # 4. 2021 peso distinto del minimo (legado vs F1-F5)
  peso_2021 <- DBI::dbGetQuery(con, sprintf(
    paste0(
      "WITH min_all AS (",
      "  SELECT %s, MIN(%s) AS min_f FROM ena_raw WHERE ANIO = 2021 AND FACTOR IS NOT NULL GROUP BY 1, 2, 3, 4, 5, 6, 7",
      "), cult AS (",
      "  SELECT %s, %s AS f_cult, (%s) AS en_legado ",
      "  FROM ena_raw WHERE ANIO = 2021 AND %s AND %s AND %s",
      ") ",
      "SELECT ",
      "  SUM(CASE WHEN c.en_legado AND ABS(c.f_cult - m.min_f) > 1e-9 THEN 1 ELSE 0 END) AS filas_dif_legado, ",
      "  COUNT(DISTINCT CASE WHEN c.en_legado AND ABS(c.f_cult - m.min_f) > 1e-9 THEN CONCAT_WS('|', c.CCDD, c.CCPP, c.CCDI, c.UPM, c.ID_UA, c.UA) END) AS uas_dif_legado, ",
      "  SUM(CASE WHEN ABS(c.f_cult - m.min_f) > 1e-9 THEN 1 ELSE 0 END) AS filas_dif_f1f5, ",
      "  COUNT(DISTINCT CASE WHEN ABS(c.f_cult - m.min_f) > 1e-9 THEN CONCAT_WS('|', c.CCDD, c.CCPP, c.CCDI, c.UPM, c.ID_UA, c.UA) END) AS uas_dif_f1f5 ",
      "FROM cult c LEFT JOIN min_all m ON %s"
    ),
    sql_llave_ua_select(), sql_num("FACTOR"),
    sql_llave_ua_select(), sql_num("FACTOR"), sql_universo_legado(),
    sql_f2_f3(), sql_f4(), sql_f5(),
    sql_llave_ua_join("c", "m")
  ))

  # 5. 2015 distorsion P104 (4,634) y P217 (113) por mezclar P1202
  dist_2015 <- DBI::dbGetQuery(con, sprintf(
    paste0(
      "WITH ua15 AS (",
      "  SELECT %s, ",
      "    MAX(CASE WHEN P104_SUP_1 IS NOT NULL AND P104_EQUIV_1 IS NOT NULL THEN (%s + COALESCE(%s, 0.0)/1000.0) * (%s + COALESCE(%s, 0.0)/10000.0) END) AS p104_puro, ",
      "    MAX(CASE WHEN P1202_ENT IS NOT NULL AND P1202_EQUIV_1 IS NOT NULL THEN (%s + COALESCE(%s, 0.0)/1000.0) * (%s + COALESCE(%s, 0.0)/10000.0) END) AS p1202_ha, ",
      "    MAX(CASE WHEN P104_EQUIV_1 IS NOT NULL THEN %s + COALESCE(%s, 0.0)/10000.0 END) AS eq_104, ",
      "    MAX(CASE WHEN P1202_EQUIV_1 IS NOT NULL THEN %s + COALESCE(%s, 0.0)/10000.0 END) AS eq_1202 ",
      "  FROM ena_raw WHERE ANIO = 2015 AND %s GROUP BY 1, 2, 3, 4, 5, 6, 7",
      "), cult AS (",
      "  SELECT %s, (%s + COALESCE(%s, 0.0)/1000.0) AS p217_orig, (%s) AS en_legado ",
      "  FROM ena_raw WHERE ANIO = 2015 AND %s AND %s AND %s",
      ") ",
      "SELECT ",
      "  SUM(CASE WHEN c.en_legado AND ABS(GREATEST(u.p104_puro, COALESCE(u.p1202_ha, u.p104_puro)) - u.p104_puro) > 0.01 THEN 1 ELSE 0 END) AS p104_dif_gt001_legado, ",
      "  SUM(CASE WHEN c.en_legado AND ABS(GREATEST(u.p104_puro, COALESCE(u.p1202_ha, u.p104_puro)) - u.p104_puro) > 1e-9 THEN 1 ELSE 0 END) AS p104_dif_any_legado, ",
      "  SUM(CASE WHEN c.en_legado AND ABS(COALESCE(u.p1202_ha, u.p104_puro) - u.p104_puro) > 0.01 THEN 1 ELSE 0 END) AS p104_vs_p1202_gt001_legado, ",
      "  SUM(CASE WHEN ABS(GREATEST(u.p104_puro, COALESCE(u.p1202_ha, u.p104_puro)) - u.p104_puro) > 0.01 THEN 1 ELSE 0 END) AS p104_dif_gt001_f1f5, ",
      "  SUM(CASE WHEN c.en_legado AND ABS(c.p217_orig * GREATEST(u.eq_104, COALESCE(u.eq_1202, u.eq_104)) - c.p217_orig * u.eq_104) > 1e-9 THEN 1 ELSE 0 END) AS p217_dist_legado, ",
      "  SUM(CASE WHEN ABS(c.p217_orig * GREATEST(u.eq_104, COALESCE(u.eq_1202, u.eq_104)) - c.p217_orig * u.eq_104) > 1e-9 THEN 1 ELSE 0 END) AS p217_dist_f1f5 ",
      "FROM cult c LEFT JOIN ua15 u ON %s"
    ),
    sql_llave_ua_select(),
    sql_num("P104_SUP_1"), sql_num("P104_SUP_2"), sql_num("P104_EQUIV_1"), sql_num("P104_EQUIV_2"),
    sql_num("P1202_ENT"), sql_num("P1202_DEC"), sql_num("P1202_EQUIV_1"), sql_num("P1202_EQUIV_2"),
    sql_num("P104_EQUIV_1"), sql_num("P104_EQUIV_2"),
    sql_num("P1202_EQUIV_1"), sql_num("P1202_EQUIV_2"),
    sql_f2_f3(),
    sql_llave_ua_select(), sql_num("P217_SUP_1"), sql_num("P217_SUP_2"), sql_universo_legado(),
    sql_f2_f3(), sql_f4(), sql_f5(),
    sql_llave_ua_join("c", "u")
  ))

  # 6. 2016: venta solo por P220_1_CANT_2 (todos los CODIGO vs CODIGO=1, legado vs F1-F5)
  venta_c2 <- DBI::dbGetQuery(con, sprintf(
    paste0(
      "SELECT ANIO, ",
      "  SUM(CASE WHEN %s = 1 AND %s AND %s AND %s > 0 AND COALESCE(%s, 0) = 0 AND COALESCE(%s, 0) = 0 THEN 1 ELSE 0 END) AS solo_cant2_todos_cod, ",
      "  SUM(CASE WHEN %s AND %s AND %s AND %s > 0 AND COALESCE(%s, 0) = 0 AND COALESCE(%s, 0) = 0 THEN 1 ELSE 0 END) AS solo_cant2_cod1_f1f5, ",
      "  SUM(CASE WHEN %s AND %s > 0 AND COALESCE(%s, 0) = 0 AND COALESCE(%s, 0) = 0 THEN 1 ELSE 0 END) AS solo_cant2_cod1_legado ",
      "FROM ena_raw GROUP BY ANIO ORDER BY ANIO"
    ),
    sql_int("RESFIN"), sql_f4(), sql_f5(),
    sql_num("P220_1_CANT_2"), sql_num("P220_1_CANT_1"), sql_num("P220_1_VAL"),
    sql_f2_f3(), sql_f4(), sql_f5(),
    sql_num("P220_1_CANT_2"), sql_num("P220_1_CANT_1"), sql_num("P220_1_VAL"),
    sql_universo_legado(),
    sql_num("P220_1_CANT_2"), sql_num("P220_1_CANT_1"), sql_num("P220_1_VAL")
  ))

  # 7. P1215A_1 ausente en ena_raw
  p1215_presente <- "P1215A_1" %in% DBI::dbListFields(con, "ena_raw")

  list(
    c09 = c09_contraste,
    p219 = p219_c,
    edad = edad_c,
    peso_2021 = peso_2021,
    dist_2015 = dist_2015,
    venta_c2 = venta_c2,
    p1215_presente = p1215_presente
  )
}

# --- Ejecucion principal -----------------------------------------------------
t0 <- proc.time()[["elapsed"]]
con <- abrir_ena_raw()
on.exit(cerrar_ena_raw(con), add = TRUE)

cat("=== PUNTO 5: SUPERFICIES (C09, P104, P144/145/146, P217) ===\n")
c09_1522 <- auditar_c09_2015_2022(con)
guardar_csv(c09_1522, "p5_c09_2015_2022")

c09_2325 <- auditar_c09_2023_2025(con)
guardar_csv(c09_2325$usos_mod_2025, "p5_c09_2025_modulos_usostierra")
guardar_csv(c09_2325$dup_2025_ua, "p5_c09_2025_dup_usostierra_ua")
guardar_csv(c09_2325$resumen_2325, "p5_c09_2023_2025")

res_p104 <- auditar_p104_y_p144(con)
guardar_csv(res_p104$p104_anual, "p5_p104_por_anio")
guardar_csv(res_p104$p144_cruce, "p5_p144_p145_p146_cruce")

res_p217 <- auditar_p217(con)
guardar_csv(res_p217$resumen, "p5_p217_por_anio")
guardar_csv(res_p217$casos_2018, "p5_p217_2018_gt_10x_p104")

cat("\n=== PUNTO 6: PESO Y UPM ===\n")
res_peso <- auditar_peso_y_upm(con)
guardar_csv(res_peso, "p6_peso_y_upm_por_anio")

cat("\n=== PUNTO 7: CONTRASTE CON CIFRAS PREVIAS ===\n")
res_p7 <- auditar_contraste_p7(con)
guardar_csv(res_p7$c09, "p7_contraste_c09_por_anio")
guardar_csv(res_p7$p219, "p7_contraste_p219")
guardar_csv(res_p7$edad, "p7_contraste_edad_98_100")
guardar_csv(res_p7$peso_2021, "p7_contraste_peso_2021")
guardar_csv(res_p7$dist_2015, "p7_contraste_distorsion_2015")
guardar_csv(res_p7$venta_c2, "p7_contraste_venta_cant2")
cat(sprintf("P1215A_1 presente en ena_raw: %s\n", res_p7$p1215_presente))

cat(sprintf("\nCompletado 51_diag_43a_p5_p6_p7 en %.1f s\n", proc.time()[["elapsed"]] - t0))
