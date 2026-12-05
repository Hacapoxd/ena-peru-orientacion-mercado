# Diagnóstico 4.3-A — Puntos 3 (Módulos y llaves) y 4 (Uniones)
# SOLO LECTURA sobre data/processed/ena_v2.duckdb (tabla ena_raw)

source("diagnosticos/48_diag_43a_utils.R")

sql_modulo_inferido <- function() {
  paste0(
    "CASE ",
    "WHEN ANIO = 2025 THEN COALESCE(MODULO_ORIGEN, '<NULL_2025>') ",
    "WHEN P204_TIPO IS NOT NULL AND P208 IS NOT NULL AND P212 IS NOT NULL THEN 'INF_CAP200AB' ",
    "WHEN P204_TIPO IS NOT NULL AND (P208 IS NULL OR P212 IS NULL) THEN 'INF_CAP200A_O_PARCIAL' ",
    "WHEN P234_COD IS NOT NULL OR P236 IS NOT NULL OR P238 IS NOT NULL OR P240 IS NOT NULL THEN 'INF_CAP200E' ",
    "WHEN P115_COD IS NOT NULL OR P117_SUP_ha IS NOT NULL THEN 'INF_CAP100_USOS' ",
    "WHEN P1206_SUP_1 IS NOT NULL OR P1206_SUP_2 IS NOT NULL THEN 'INF_CAP1200_CULT' ",
    "WHEN P110_1 IS NOT NULL OR P111_1 IS NOT NULL THEN 'INF_CAP100_TENENCIA' ",
    "WHEN P1102 IS NOT NULL OR P1103 IS NOT NULL OR P1104_A IS NOT NULL OR P1105 IS NOT NULL OR P1106 IS NOT NULL THEN 'INF_CAP1100' ",
    "WHEN P104_SUP_ha IS NOT NULL OR P104_SUP_1 IS NOT NULL OR P102 IS NOT NULL OR P103 IS NOT NULL OR P101 IS NOT NULL OR P144 IS NOT NULL THEN 'INF_CAP100_UA' ",
    "WHEN P1202_ENT IS NOT NULL OR P1201 IS NOT NULL OR P1206 IS NOT NULL THEN 'INF_CAP1200_UA' ",
    "WHEN P301A_3 IS NOT NULL OR P701 IS NOT NULL OR P704 IS NOT NULL OR P707_1 IS NOT NULL OR P801 IS NOT NULL OR P901 IS NOT NULL OR P905 IS NOT NULL OR P1001A_TOTAL IS NOT NULL THEN 'INF_CAPS_300_1000' ",
    "ELSE 'INF_OTRO_SIN_VARS_ESTUDIO' END"
  )
}

auditar_modulos_y_f4 <- function(con) {
  # 1. Perfil exacto de MODULO_ORIGEN en 2025
  mod_2025 <- DBI::dbGetQuery(con, paste0(
    "SELECT COALESCE(MODULO_ORIGEN, '<NULL>') AS modulo_origen, ",
    "COUNT(*) AS n_filas, ",
    "SUM(CASE WHEN ", sql_f2_f3(), " THEN 1 ELSE 0 END) AS n_f2_f3, ",
    "COUNT(P104_SUP_ha) AS n_p104, COUNT(P111_1) AS n_p111, COUNT(P117_SUP_ha) AS n_p117, ",
    "COUNT(P204_TIPO) AS n_p204t, COUNT(P208) AS n_p208, COUNT(P212) AS n_p212, ",
    "COUNT(P219_EQUIV_KG) AS n_p219eq, COUNT(P220_1_CANT_1) AS n_p220c1, ",
    "COUNT(P234_COD) AS n_p234, COUNT(P301A_3) AS n_p301, COUNT(P701) AS n_p701, ",
    "COUNT(P801) AS n_p801, COUNT(P901) AS n_p901, COUNT(P1001A_TOTAL) AS n_p1001, ",
    "COUNT(P1102) AS n_p1102, COUNT(P1206) AS n_p1206 ",
    "FROM ena_raw WHERE ANIO = 2025 GROUP BY 1 ORDER BY n_filas DESC"
  ))

  # 2. Firmas de co-ocurrencia de bloques de columnas por anio (2015-2025)
  firmas <- DBI::dbGetQuery(con, paste0(
    "SELECT ANIO, ",
    "CONCAT_WS('+', ",
    "  CASE WHEN P104_SUP_ha IS NOT NULL OR P104_SUP_1 IS NOT NULL OR P102 IS NOT NULL OR P103 IS NOT NULL OR P101 IS NOT NULL OR P144 IS NOT NULL THEN 'C100UA' END, ",
    "  CASE WHEN P110_1 IS NOT NULL OR P111_1 IS NOT NULL THEN 'TEN' END, ",
    "  CASE WHEN P115_COD IS NOT NULL OR P117_SUP_ha IS NOT NULL THEN 'USOS' END, ",
    "  CASE WHEN P204_TIPO IS NOT NULL AND P208 IS NOT NULL AND P212 IS NOT NULL THEN 'C200AB' END, ",
    "  CASE WHEN P204_TIPO IS NOT NULL AND (P208 IS NULL OR P212 IS NULL) THEN 'C200A' END, ",
    "  CASE WHEN P234_COD IS NOT NULL OR P236 IS NOT NULL THEN 'C200E' END, ",
    "  CASE WHEN P301A_3 IS NOT NULL THEN 'C300' END, ",
    "  CASE WHEN P701 IS NOT NULL OR P704 IS NOT NULL OR P707_1 IS NOT NULL THEN 'C700' END, ",
    "  CASE WHEN P801 IS NOT NULL THEN 'C800' END, ",
    "  CASE WHEN P901 IS NOT NULL OR P905 IS NOT NULL THEN 'C900' END, ",
    "  CASE WHEN P1001A_TOTAL IS NOT NULL THEN 'C1000' END, ",
    "  CASE WHEN P1102 IS NOT NULL OR P1103 IS NOT NULL OR P1104_A IS NOT NULL THEN 'C1100' END, ",
    "  CASE WHEN P1202_ENT IS NOT NULL OR P1201 IS NOT NULL OR P1206 IS NOT NULL THEN 'C1200UA' END, ",
    "  CASE WHEN P1206_SUP_1 IS NOT NULL THEN 'C1200C' END ",
    ") AS firma_bloques, ",
    "COUNT(*) AS n_filas ",
    "FROM ena_raw GROUP BY 1, 2 ORDER BY 1, n_filas DESC"
  ))

  # 3. Demostracion de regla F4: desglose de todas las filas con P204_TIPO no nulo o MODULO_ORIGEN CAP200A/AB
  f4_detalle <- DBI::dbGetQuery(con, sprintf(
    paste0(
      "SELECT ANIO, COALESCE(MODULO_ORIGEN, '<NA>') AS modulo_origen, ",
      "CASE WHEN %s IN (1, 2, 3) THEN 'tipo_1_3' ELSE COALESCE(P204_TIPO, '<NULL>') END AS grp_tipo, ",
      "P208 IS NOT NULL AS tiene_p208, ",
      "P212 IS NOT NULL AS tiene_p212, ",
      "%s AS tiene_f5, ",
      "(%s > 0 AND %s < 9999999) AS tiene_p219_legado, ",
      "COUNT(*) AS n_total, ",
      "SUM(CASE WHEN %s THEN 1 ELSE 0 END) AS n_f2_f3 ",
      "FROM ena_raw ",
      "WHERE P204_TIPO IS NOT NULL OR MODULO_ORIGEN IN ('CAP200AB', 'CAP200A') ",
      "GROUP BY 1, 2, 3, 4, 5, 6, 7 ORDER BY 1, 2, 3, 4, 5, 6, 7"
    ),
    sql_int("P204_TIPO"), sql_f5(),
    sql_num("P219_EQUIV_KG"), sql_num("P219_EQUIV_KG"),
    sql_f2_f3()
  ))

  # 4. Conteo anual CAP200AB vs CAP200A (total, F2+F3, F2+F3+F4+F5, legado)
  f4_resumen <- DBI::dbGetQuery(con, sprintf(
    paste0(
      "SELECT ANIO, ",
      "SUM(CASE WHEN %s THEN 1 ELSE 0 END) AS cap200ab_f4_total, ",
      "SUM(CASE WHEN %s AND %s THEN 1 ELSE 0 END) AS cap200ab_f2f3_f4, ",
      "SUM(CASE WHEN %s AND %s AND %s THEN 1 ELSE 0 END) AS cap200ab_f2f3_f4_f5, ",
      "SUM(CASE WHEN %s THEN 1 ELSE 0 END) AS cap200ab_legado_p219, ",
      "SUM(CASE WHEN (ANIO = 2025 AND MODULO_ORIGEN = 'CAP200A') OR (ANIO < 2025 AND %s IN (1,2,3) AND (P208 IS NULL OR P212 IS NULL)) THEN 1 ELSE 0 END) AS cap200a_total, ",
      "SUM(CASE WHEN %s AND ((ANIO = 2025 AND MODULO_ORIGEN = 'CAP200A') OR (ANIO < 2025 AND %s IN (1,2,3) AND (P208 IS NULL OR P212 IS NULL))) THEN 1 ELSE 0 END) AS cap200a_f2f3 ",
      "FROM ena_raw GROUP BY ANIO ORDER BY ANIO"
    ),
    sql_f4(),
    sql_f2_f3(), sql_f4(),
    sql_f2_f3(), sql_f4(), sql_f5(),
    sql_universo_legado(),
    sql_int("P204_TIPO"),
    sql_f2_f3(), sql_int("P204_TIPO")
  ))

  list(mod_2025 = mod_2025, firmas = firmas, f4_detalle = f4_detalle, f4_resumen = f4_resumen)
}

auditar_nulos_llave_ua <- function(con) {
  DBI::dbGetQuery(con, sprintf(
    paste0(
      "WITH base AS (SELECT *, %s AS mod_inf, %s AS UPM_ARM, %s AS ID_UA_ARM FROM ena_raw) ",
      "SELECT ANIO, mod_inf, ",
      "COUNT(*) AS n_filas, ",
      "SUM(CASE WHEN ANIO IS NULL THEN 1 ELSE 0 END) AS na_anio, ",
      "SUM(CASE WHEN CCDD IS NULL THEN 1 ELSE 0 END) AS na_ccdd, ",
      "SUM(CASE WHEN CCPP IS NULL THEN 1 ELSE 0 END) AS na_ccpp, ",
      "SUM(CASE WHEN CCDI IS NULL THEN 1 ELSE 0 END) AS na_ccdi, ",
      "SUM(CASE WHEN UPM_ARM IS NULL THEN 1 ELSE 0 END) AS na_upm, ",
      "SUM(CASE WHEN ID_UA_ARM IS NULL THEN 1 ELSE 0 END) AS na_id_ua, ",
      "SUM(CASE WHEN UA IS NULL THEN 1 ELSE 0 END) AS na_ua, ",
      "SUM(CASE WHEN ANIO IS NULL OR CCDD IS NULL OR CCPP IS NULL OR CCDI IS NULL OR UPM_ARM IS NULL OR ID_UA_ARM IS NULL OR UA IS NULL THEN 1 ELSE 0 END) AS na_cualquiera, ",
      "SUM(CASE WHEN %s AND (ANIO IS NULL OR CCDD IS NULL OR CCPP IS NULL OR CCDI IS NULL OR UPM_ARM IS NULL OR ID_UA_ARM IS NULL OR UA IS NULL) THEN 1 ELSE 0 END) AS na_cualquiera_f2f3 ",
      "FROM base GROUP BY 1, 2 ORDER BY 1, 2"
    ),
    sql_modulo_inferido(), sql_upm(), sql_id_ua(), sql_f2_f3()
  ))
}

auditar_duplicados_cultivo <- function(con) {
  cols_all <- DBI::dbListFields(con, "ena_raw")
  all_concat <- paste(sprintf("COALESCE(CAST(%s AS VARCHAR), '<NULL>')", vapply(cols_all, function(c) q_id(con, c), character(1L))), collapse = " || '|' || ")

  DBI::dbGetQuery(con, sprintf(
    paste0(
      "WITH cult AS (",
      "  SELECT %s, P204_COD, %s AS p204_cod_norm, P204_TIPO, P208, P212, P213, P214, ",
      "    P217_SUP_1, P217_SUP_2, P217_SUP_ha, P219_CANT_1, P219_CANT_2, P219_EQUIV_KG, ",
      "    P220_1_CANT_1, P220_1_CANT_2, P220_1_VAL, ",
      "    md5(%s) AS hash_79cols ",
      "  FROM ena_raw WHERE %s AND %s AND %s",
      "), ",
      "por_llave_cod AS (",
      "  SELECT ANIO, CCDD, CCPP, CCDI, UPM, ID_UA, UA, p204_cod_norm, COUNT(*) AS n_rep ",
      "  FROM cult GROUP BY 1, 2, 3, 4, 5, 6, 7, 8",
      "), ",
      "por_llave_cod_tipo AS (",
      "  SELECT ANIO, CCDD, CCPP, CCDI, UPM, ID_UA, UA, p204_cod_norm, P204_TIPO, COUNT(*) AS n_rep ",
      "  FROM cult GROUP BY 1, 2, 3, 4, 5, 6, 7, 8, 9",
      "), ",
      "por_hash AS (",
      "  SELECT ANIO, hash_79cols, COUNT(*) AS n_rep FROM cult GROUP BY 1, 2",
      ") ",
      "SELECT c.ANIO, ",
      "  COUNT(*) AS n_filas_f2f3f4f5, ",
      "  COUNT(DISTINCT c.hash_79cols) AS n_distintas_79cols, ",
      "  COUNT(*) - COUNT(DISTINCT c.hash_79cols) AS n_dup_exactas_79cols, ",
      "  COUNT(DISTINCT CONCAT_WS('|', c.CCDD, c.CCPP, c.CCDI, c.UPM, c.ID_UA, c.UA)) AS n_uas, ",
      "  COUNT(DISTINCT CONCAT_WS('|', c.CCDD, c.CCPP, c.CCDI, c.UPM, c.ID_UA, c.UA, COALESCE(c.P204_COD, '<NULL>'))) AS n_llaves_ua_p204_raw, ",
      "  COUNT(DISTINCT CONCAT_WS('|', c.CCDD, c.CCPP, c.CCDI, c.UPM, c.ID_UA, c.UA, COALESCE(c.p204_cod_norm, '<NULL>'))) AS n_llaves_ua_p204_norm, ",
      "  (SELECT COUNT(*) FROM por_llave_cod x WHERE x.ANIO = c.ANIO AND x.n_rep > 1) AS n_llaves_cod_repetidas, ",
      "  (SELECT COALESCE(SUM(x.n_rep), 0) FROM por_llave_cod x WHERE x.ANIO = c.ANIO AND x.n_rep > 1) AS n_filas_en_llaves_cod_rep, ",
      "  (SELECT COALESCE(MAX(x.n_rep), 0) FROM por_llave_cod x WHERE x.ANIO = c.ANIO) AS max_rep_llave_cod, ",
      "  (SELECT COUNT(*) FROM por_llave_cod_tipo x WHERE x.ANIO = c.ANIO AND x.n_rep > 1) AS n_llaves_cod_tipo_rep, ",
      "  (SELECT COUNT(*) FROM por_hash h WHERE h.ANIO = c.ANIO AND h.n_rep > 1) AS n_grupos_dup_exacto_79cols, ",
      "  COUNT(DISTINCT CONCAT_WS('|', c.CCDD, c.CCPP, c.CCDI, c.UPM, c.ID_UA, c.UA, COALESCE(c.p204_cod_norm,''), COALESCE(c.P204_TIPO,''), COALESCE(c.P208,''), COALESCE(c.P212,''), COALESCE(c.P213,''), COALESCE(c.P214,''), COALESCE(c.P217_SUP_1,''), COALESCE(c.P217_SUP_2,''), COALESCE(c.P217_SUP_ha,''), COALESCE(c.P219_CANT_1,''), COALESCE(c.P219_CANT_2,''), COALESCE(c.P219_EQUIV_KG,''), COALESCE(c.P220_1_CANT_1,''), COALESCE(c.P220_1_CANT_2,''), COALESCE(c.P220_1_VAL,''))) AS n_distintas_campos_cultivo ",
      "FROM cult c GROUP BY c.ANIO ORDER BY c.ANIO"
    ),
    sql_llave_ua_select(), sql_p204_cod_norm("P204_COD"), all_concat,
    sql_f2_f3(), sql_f4(), sql_f5()
  ))
}

auditar_cap200e_union <- function(con) {
  # Chequeo 1: hay P236/P238/P240 en filas CAP200AB? o filas CAP200E sin P234_COD?
  chk_directo <- DBI::dbGetQuery(con, sprintf(
    paste0(
      "SELECT ANIO, ",
      "SUM(CASE WHEN %s AND %s AND (P236 IS NOT NULL OR P238 IS NOT NULL OR P240 IS NOT NULL) THEN 1 ELSE 0 END) AS cap200ab_con_insumos, ",
      "SUM(CASE WHEN %s AND P234_COD IS NULL AND (P236 IS NOT NULL OR P238 IS NOT NULL OR P240 IS NOT NULL) THEN 1 ELSE 0 END) AS insumos_sin_p234cod, ",
      "SUM(CASE WHEN %s AND P234_COD IS NOT NULL AND P236 IS NULL AND P238 IS NULL AND P240 IS NULL THEN 1 ELSE 0 END) AS p234cod_sin_insumos ",
      "FROM ena_raw GROUP BY ANIO ORDER BY ANIO"
    ),
    sql_f2_f3(), sql_f4(), sql_f2_f3(), sql_f2_f3()
  ))

  # Chequeo 2: duplicados, conflictos, huerfanos y multiplicacion por anio (raw vs norm)
  cap200e <- DBI::dbGetQuery(con, sprintf(
    paste0(
      "WITH cult AS (",
      "  SELECT %s, P204_COD AS cod_raw, %s AS cod_norm ",
      "  FROM ena_raw WHERE %s AND %s AND %s",
      "), ",
      "e_raw AS (",
      "  SELECT %s, P234_COD AS cod_raw, %s AS cod_norm, ",
      "    %s AS p236_i, %s AS p238_i, %s AS p240_i ",
      "  FROM ena_raw ",
      "  WHERE %s AND P234_COD IS NOT NULL AND (ANIO < 2025 OR MODULO_ORIGEN = 'CAP200E')",
      "), ",
      "e_grp_raw AS (",
      "  SELECT ANIO, CCDD, CCPP, CCDI, UPM, ID_UA, UA, cod_raw, ",
      "    COUNT(*) AS n_e, ",
      "    COUNT(DISTINCT p236_i) AS d236, COUNT(DISTINCT p238_i) AS d238, COUNT(DISTINCT p240_i) AS d240 ",
      "  FROM e_raw GROUP BY 1, 2, 3, 4, 5, 6, 7, 8",
      "), ",
      "e_grp_norm AS (",
      "  SELECT ANIO, CCDD, CCPP, CCDI, UPM, ID_UA, UA, cod_norm, ",
      "    COUNT(*) AS n_e, ",
      "    COUNT(DISTINCT p236_i) AS d236, COUNT(DISTINCT p238_i) AS d238, COUNT(DISTINCT p240_i) AS d240 ",
      "  FROM e_raw GROUP BY 1, 2, 3, 4, 5, 6, 7, 8",
      "), ",
      "c_stats AS (",
      "  SELECT c.ANIO, ",
      "    COUNT(*) AS n_cultivos, ",
      "    SUM(CASE WHEN er.n_e IS NULL THEN 1 ELSE 0 END) AS sin_pareja_raw, ",
      "    SUM(CASE WHEN en.n_e IS NULL THEN 1 ELSE 0 END) AS sin_pareja_norm, ",
      "    SUM(COALESCE(er.n_e, 1)) - COUNT(*) AS filas_extra_join_raw, ",
      "    SUM(COALESCE(en.n_e, 1)) - COUNT(*) AS filas_extra_join_norm, ",
      "    SUM(CASE WHEN er.n_e > 1 THEN 1 ELSE 0 END) AS cultivos_en_dup_raw, ",
      "    SUM(CASE WHEN en.n_e > 1 THEN 1 ELSE 0 END) AS cultivos_en_dup_norm ",
      "  FROM cult c ",
      "  LEFT JOIN e_grp_raw er ON %s AND c.cod_raw = er.cod_raw ",
      "  LEFT JOIN e_grp_norm en ON %s AND c.cod_norm = en.cod_norm ",
      "  GROUP BY c.ANIO",
      "), ",
      "e_stats AS (",
      "  SELECT ANIO, ",
      "    SUM(n_e) AS n_filas_e, ",
      "    COUNT(*) AS n_llaves_e_raw, ",
      "    SUM(CASE WHEN n_e > 1 THEN 1 ELSE 0 END) AS n_llaves_dup_raw, ",
      "    SUM(CASE WHEN n_e > 1 THEN n_e - 1 ELSE 0 END) AS n_filas_dup_raw, ",
      "    SUM(CASE WHEN d236 > 1 THEN 1 ELSE 0 END) AS conf_p236_raw, ",
      "    SUM(CASE WHEN d238 > 1 THEN 1 ELSE 0 END) AS conf_p238_raw, ",
      "    SUM(CASE WHEN d240 > 1 THEN 1 ELSE 0 END) AS conf_p240_raw ",
      "  FROM e_grp_raw GROUP BY ANIO",
      "), ",
      "e_stats_n AS (",
      "  SELECT ANIO, ",
      "    COUNT(*) AS n_llaves_e_norm, ",
      "    SUM(CASE WHEN n_e > 1 THEN 1 ELSE 0 END) AS n_llaves_dup_norm, ",
      "    SUM(CASE WHEN d236 > 1 THEN 1 ELSE 0 END) AS conf_p236_norm, ",
      "    SUM(CASE WHEN d238 > 1 THEN 1 ELSE 0 END) AS conf_p238_norm, ",
      "    SUM(CASE WHEN d240 > 1 THEN 1 ELSE 0 END) AS conf_p240_norm ",
      "  FROM e_grp_norm GROUP BY ANIO",
      ") ",
      "SELECT c.*, e.n_filas_e, e.n_llaves_e_raw, e.n_llaves_dup_raw, e.n_filas_dup_raw, ",
      "  e.conf_p236_raw, e.conf_p238_raw, e.conf_p240_raw, ",
      "  en.n_llaves_e_norm, en.n_llaves_dup_norm, en.conf_p236_norm, en.conf_p238_norm, en.conf_p240_norm ",
      "FROM c_stats c ",
      "LEFT JOIN e_stats e ON c.ANIO = e.ANIO ",
      "LEFT JOIN e_stats_n en ON c.ANIO = en.ANIO ",
      "ORDER BY c.ANIO"
    ),
    sql_llave_ua_select(), sql_p204_cod_norm("P204_COD"),
    sql_f2_f3(), sql_f4(), sql_f5(),
    sql_llave_ua_select(), sql_p204_cod_norm("P234_COD"),
    sql_int("P236"), sql_int("P238"), sql_int("P240"),
    sql_f2_f3(),
    sql_llave_ua_join("c", "er"),
    sql_llave_ua_join("c", "en")
  ))

  list(chk_directo = chk_directo, resumen = cap200e)
}

auditar_conflictos_nivel_ua <- function(con) {
  vars_ua <- c(
    "P104_SUP_ha", "P104_SUP_1", "P104_SUP_2", "P104_EQUIV_1", "P104_EQUIV_2",
    "P1202_ENT", "P1202_DEC", "P1202_EQUIV_1", "P1202_EQUIV_2",
    "P144", "P145", "P146_SUP_ha", "P102", "P103", "P1201",
    "P110_1", "P111_1", "P301A_3", "P701", "P704", "P707_1",
    "P801", "P901", "P905", "P1001A_TOTAL", "P101", "REGION", "CCDD", "P1206",
    "RESFIN", "CODIGO"
  )

  # Universo: todas las UA con al menos un cultivo F2+F3+F4+F5; evaluamos sobre sus filas F2+F3 (y sobre todas las filas para RESFIN/CODIGO)
  res <- lapply(vars_ua, function(col) {
    qc <- q_id(con, col)
    filtro_filas <- if (col %in% c("RESFIN", "CODIGO")) "TRUE" else sql_f2_f3()
    DBI::dbGetQuery(con, sprintf(
      paste0(
        "WITH uas_cult AS (",
        "  SELECT DISTINCT %s FROM ena_raw WHERE %s AND %s AND %s",
        "), ",
        "vals AS (",
        "  SELECT %s, ",
        "    COUNT(%s) AS n_obs, ",
        "    COUNT(DISTINCT %s) AS n_dist_raw, ",
        "    COUNT(DISTINCT %s) AS n_dist_num ",
        "  FROM ena_raw WHERE %s ",
        "  GROUP BY 1, 2, 3, 4, 5, 6, 7",
        ") ",
        "SELECT '%s' AS variable, u.ANIO, ",
        "  COUNT(*) AS n_uas_cultivo, ",
        "  SUM(CASE WHEN COALESCE(v.n_obs, 0) = 0 THEN 1 ELSE 0 END) AS n_uas_sin_valor, ",
        "  SUM(CASE WHEN COALESCE(v.n_dist_raw, 0) = 1 THEN 1 ELSE 0 END) AS n_uas_1_valor_raw, ",
        "  SUM(CASE WHEN COALESCE(v.n_dist_raw, 0) > 1 THEN 1 ELSE 0 END) AS n_uas_multi_raw, ",
        "  SUM(CASE WHEN COALESCE(v.n_dist_num, 0) > 1 THEN 1 ELSE 0 END) AS n_uas_multi_num ",
        "FROM uas_cult u ",
        "LEFT JOIN vals v ON %s ",
        "GROUP BY u.ANIO ORDER BY u.ANIO"
      ),
      sql_llave_ua_select(), sql_f2_f3(), sql_f4(), sql_f5(),
      sql_llave_ua_select(), qc, qc, sql_num(qc), filtro_filas,
      col, sql_llave_ua_join("u", "v")
    ))
  })
  do.call(rbind, res)
}

auditar_titular_p1102 <- function(con) {
  DBI::dbGetQuery(con, sprintf(
    paste0(
      "WITH uas_cult AS (",
      "  SELECT DISTINCT %s FROM ena_raw WHERE %s AND %s AND %s",
      "), ",
      "tit AS (",
      "  SELECT %s, ",
      "    COUNT(*) AS n_filas_tit, ",
      "    COUNT(DISTINCT %s) AS d_p1103, ",
      "    COUNT(DISTINCT %s) AS d_p1104a, ",
      "    COUNT(DISTINCT %s) AS d_p1105, ",
      "    COUNT(DISTINCT %s) AS d_p1106 ",
      "  FROM ena_raw WHERE %s AND %s = 1 ",
      "  GROUP BY 1, 2, 3, 4, 5, 6, 7",
      ") ",
      "SELECT u.ANIO, ",
      "  COUNT(*) AS n_uas_cultivo, ",
      "  SUM(CASE WHEN COALESCE(t.n_filas_tit, 0) = 0 THEN 1 ELSE 0 END) AS uas_0_titulares, ",
      "  SUM(CASE WHEN COALESCE(t.n_filas_tit, 0) = 1 THEN 1 ELSE 0 END) AS uas_1_titular, ",
      "  SUM(CASE WHEN COALESCE(t.n_filas_tit, 0) > 1 THEN 1 ELSE 0 END) AS uas_multi_titular, ",
      "  COALESCE(MAX(t.n_filas_tit), 0) AS max_filas_titular, ",
      "  SUM(CASE WHEN t.d_p1103 > 1 THEN 1 ELSE 0 END) AS conf_p1103, ",
      "  SUM(CASE WHEN t.d_p1104a > 1 THEN 1 ELSE 0 END) AS conf_p1104a, ",
      "  SUM(CASE WHEN t.d_p1105 > 1 THEN 1 ELSE 0 END) AS conf_p1105, ",
      "  SUM(CASE WHEN t.d_p1106 > 1 THEN 1 ELSE 0 END) AS conf_p1106 ",
      "FROM uas_cult u ",
      "LEFT JOIN tit t ON %s ",
      "GROUP BY u.ANIO ORDER BY u.ANIO"
    ),
    sql_llave_ua_select(), sql_f2_f3(), sql_f4(), sql_f5(),
    sql_llave_ua_select(),
    sql_int("P1103"), sql_int("P1104_A"), sql_int("P1105"), sql_int("P1106"),
    sql_f2_f3(), sql_int("P1102"),
    sql_llave_ua_join("u", "t")
  ))
}

# --- Ejecucion principal -----------------------------------------------------
t0 <- proc.time()[["elapsed"]]
con <- abrir_ena_raw()
on.exit(cerrar_ena_raw(con), add = TRUE)

cat("=== PUNTO 3: MODULOS, F4, NULOS DE LLAVE Y DUPLICADOS ===\n")
res_m <- auditar_modulos_y_f4(con)
guardar_csv(res_m$mod_2025, "p3_modulos_2025")
guardar_csv(res_m$firmas, "p3_firmas_bloques_por_anio")
guardar_csv(res_m$f4_detalle, "p3_f4_demostracion_detalle")
guardar_csv(res_m$f4_resumen, "p3_f4_conteos_cap200ab_cap200a")

res_na_llave <- auditar_nulos_llave_ua(con)
guardar_csv(res_na_llave, "p3_nulos_llave_ua_por_modulo_anio")

res_dup <- auditar_duplicados_cultivo(con)
guardar_csv(res_dup, "p3_duplicados_y_llaves_cultivo")

cat("\n=== PUNTO 4: UNIONES (CAP200E, NIVEL UA, TITULAR) ===\n")
res_e <- auditar_cap200e_union(con)
guardar_csv(res_e$chk_directo, "p4_cap200e_chequeo_directo")
guardar_csv(res_e$resumen, "p4_cap200e_union_por_anio")

res_ua <- auditar_conflictos_nivel_ua(con)
guardar_csv(res_ua, "p4_nivel_ua_conflictos_por_anio")
guardar_csv(res_ua[res_ua$n_uas_multi_raw > 0 | res_ua$n_uas_multi_num > 0, , drop = FALSE], "p4_nivel_ua_solo_conflictos")

res_tit <- auditar_titular_p1102(con)
guardar_csv(res_tit, "p4_titular_p1102_por_anio")

cat(sprintf("\nCompletado 50_diag_43a_p3_p4 en %.1f s\n", proc.time()[["elapsed"]] - t0))
