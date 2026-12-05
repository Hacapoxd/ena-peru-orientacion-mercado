# Paso 4.3-B — Fase 1, Verificaciones V2 (R1 C09 nulo), V3 (R3 F4 2015-2017) y V4 (R8 CODIGO nulo 2016-2017)
# SOLO LECTURA sobre data/processed/ena_v2.duckdb (read_only = TRUE, memory_limit = '3GB')
# Salidas: diagnosticos/salidas/v11_43b_v2_*.csv, v11_43b_v3_*.csv, v11_43b_v4_*.csv

source("diagnosticos/48_diag_43a_utils.R")

guardar_v11 <- function(df, nombre) {
  ruta <- file.path(obtener_raiz_proyecto(), "diagnosticos", "salidas", sprintf("v11_43b_%s.csv", nombre))
  utils::write.csv(df, ruta, row.names = FALSE, na = "")
  cat(sprintf("[OK] %s (%d filas x %d cols)\n", basename(ruta), nrow(df), ncol(df)))
  invisible(ruta)
}

sql_f4_v112 <- function(p = "") {
  sprintf(
    paste0(
      "(%s IN (1, 2, 3)) AND (",
      "(%sANIO = 2025 AND %sMODULO_ORIGEN = 'CAP200AB') OR ",
      "(%sANIO BETWEEN 2015 AND 2024 AND %sP208 IS NOT NULL AND %sP212 IS NOT NULL)",
      ")"
    ),
    sql_int(paste0(p, "P204_TIPO")), p, p, p, p, p
  )
}

verificar_v2_c09_nulo <- function(con) {
  sql_cte <- sprintf(
    paste0(
      "WITH cult_raw AS (",
      "  SELECT %s, P217_SUP_1, P217_SUP_2, P217_SUP_ha, P220_1_CANT_1, P220_1_CANT_2, P220_1_VAL, ",
      "    CASE WHEN COALESCE(%s, 0) > 0 OR COALESCE(%s, 0) > 0 OR COALESCE(%s, 0) > 0 THEN 1 ELSE 0 END AS vende ",
      "  FROM ena_raw WHERE %s AND %s AND %s",
      "), ua_base AS (",
      "  SELECT %s, ",
      "    MAX(CASE WHEN ANIO = 2015 AND P104_SUP_1 IS NOT NULL AND P104_EQUIV_1 IS NOT NULL ",
      "      THEN (%s + COALESCE(%s, 0.0)/1000.0) * (%s + COALESCE(%s, 0.0)/10000.0) END) AS p104_15, ",
      "    MAX(CASE WHEN ANIO = 2018 AND P1202_ENT IS NOT NULL AND P1202_EQUIV_1 IS NOT NULL ",
      "      THEN (%s + COALESCE(%s, 0.0)/1000.0) * (%s + COALESCE(%s, 0.0)/10000.0) END) AS p104_18, ",
      "    MAX(CASE WHEN ANIO NOT IN (2015, 2018) THEN %s END) AS p104_ofi, ",
      "    MAX(CASE WHEN ANIO >= 2023 THEN %s END) AS p146_ofi, ",
      "    MAX(CASE WHEN ANIO = 2015 AND P104_EQUIV_1 IS NOT NULL THEN %s + COALESCE(%s, 0.0)/10000.0 END) AS eq_104_15, ",
      "    MAX(CASE WHEN ANIO <= 2022 AND P1202_EQUIV_1 IS NOT NULL THEN %s + COALESCE(%s, 0.0)/10000.0 END) AS eq_1202, ",
      "    SUM(CASE WHEN ANIO <= 2022 AND (P1206_SUP_1 IS NOT NULL OR P1206_SUP_2 IS NOT NULL) THEN 1 ELSE 0 END) AS n_p1206_filas, ",
      "    SUM(CASE WHEN ANIO <= 2022 AND P1206_SUP_1 IS NOT NULL THEN %s + COALESCE(%s, 0.0)/1000.0 END) AS sum_p1206_orig, ",
      "    SUM(CASE WHEN ANIO >= 2023 AND (ANIO < 2025 OR COALESCE(MODULO_ORIGEN, '') != 'USOSTIERRA') AND %s < 9000 THEN 1 ELSE 0 END) AS n_p115_lt9000, ",
      "    SUM(CASE WHEN ANIO >= 2023 AND (ANIO < 2025 OR COALESCE(MODULO_ORIGEN, '') != 'USOSTIERRA') AND %s >= 9000 THEN 1 ELSE 0 END) AS n_p115_ge9000, ",
      "    SUM(CASE WHEN ANIO >= 2023 AND (ANIO < 2025 OR COALESCE(MODULO_ORIGEN, '') != 'USOSTIERRA') AND %s < 9000 AND P117_SUP_ha IS NULL THEN 1 ELSE 0 END) AS n_p115_lt9000_sup_null, ",
      "    SUM(CASE WHEN ANIO >= 2023 AND (ANIO < 2025 OR COALESCE(MODULO_ORIGEN, '') != 'USOSTIERRA') AND %s < 9000 THEN %s END) AS c09_2325 ",
      "  FROM ena_raw WHERE %s GROUP BY 1, 2, 3, 4, 5, 6, 7",
      "), ua_calc AS (",
      "  SELECT *, ",
      "    CASE WHEN ANIO = 2015 THEN p104_15 WHEN ANIO = 2018 THEN p104_18 ELSE p104_ofi + COALESCE(p146_ofi, 0.0) END AS p104_ha, ",
      "    CASE WHEN ANIO <= 2022 THEN sum_p1206_orig * eq_1202 ELSE c09_2325 END AS c09_ha ",
      "  FROM ua_base",
      "), cult_calc AS (",
      "  SELECT c.ANIO, c.CCDD, c.CCPP, c.CCDI, c.UPM, c.ID_UA, c.UA, c.vende, u.p104_ha, u.c09_ha, ",
      "    CASE ",
      "      WHEN c.ANIO = 2015 THEN (%s + COALESCE(%s, 0.0)/1000.0) * u.eq_104_15 ",
      "      WHEN c.ANIO = 2018 THEN (%s + COALESCE(%s, 0.0)/1000.0) * u.eq_1202 ",
      "      ELSE %s ",
      "    END AS p217_raw ",
      "  FROM cult_raw c LEFT JOIN ua_calc u ON %s",
      "), cult_limpio AS (",
      "  SELECT *, ",
      "    CASE ",
      "      WHEN p217_raw < 0.0001 THEN NULL ",
      "      WHEN ANIO = 2018 AND p217_raw > 10.0 * p104_ha THEN NULL ",
      "      ELSE p217_raw ",
      "    END AS p217_ha ",
      "  FROM cult_calc",
      "), ua_cult AS (",
      "  SELECT c.ANIO, c.CCDD, c.CCPP, c.CCDI, c.UPM, c.ID_UA, c.UA, ",
      "    COUNT(*) AS n_cultivos, ",
      "    SUM(c.vende) AS n_cultivos_vende, ",
      "    MAX(c.vende) AS ua_vende_alguno, ",
      "    SUM(c.p217_ha) AS sum_p217_ha, ",
      "    MAX(c.p104_ha) AS p104_ha, ",
      "    MAX(c.c09_ha) AS c09_ha, ",
      "    MAX(u.n_p1206_filas) AS n_p1206_filas, ",
      "    MAX(u.eq_1202) AS eq_1202, ",
      "    MAX(u.n_p115_lt9000) AS n_p115_lt9000, ",
      "    MAX(u.n_p115_ge9000) AS n_p115_ge9000, ",
      "    MAX(u.n_p115_lt9000_sup_null) AS n_p115_lt9000_sup_null ",
      "  FROM cult_limpio c LEFT JOIN ua_calc u ON %s ",
      "  GROUP BY 1, 2, 3, 4, 5, 6, 7",
      ")"
    ),
    sql_llave_ua_select(),
    sql_num("P220_1_CANT_1"), sql_num("P220_1_CANT_2"), sql_num("P220_1_VAL"),
    sql_f2_f3(), sql_f4_v112(), sql_f5(),
    sql_llave_ua_select(),
    sql_num("P104_SUP_1"), sql_num("P104_SUP_2"), sql_num("P104_EQUIV_1"), sql_num("P104_EQUIV_2"),
    sql_num("P1202_ENT"), sql_num("P1202_DEC"), sql_num("P1202_EQUIV_1"), sql_num("P1202_EQUIV_2"),
    sql_num("P104_SUP_ha"), sql_num("P146_SUP_ha"),
    sql_num("P104_EQUIV_1"), sql_num("P104_EQUIV_2"),
    sql_num("P1202_EQUIV_1"), sql_num("P1202_EQUIV_2"),
    sql_num("P1206_SUP_1"), sql_num("P1206_SUP_2"),
    sql_int("P115_COD"), sql_int("P115_COD"), sql_int("P115_COD"),
    sql_int("P115_COD"), sql_num("P117_SUP_ha"),
    sql_f2_f3(),
    sql_num("c.P217_SUP_1"), sql_num("c.P217_SUP_2"),
    sql_num("c.P217_SUP_1"), sql_num("c.P217_SUP_2"),
    sql_num("c.P217_SUP_ha"),
    sql_llave_ua_join("c", "u"),
    sql_llave_ua_join("c", "u")
  )

  # V2(a) y V2(d): conteos globales y filtro F6
  v2_ad <- DBI::dbGetQuery(con, paste0(
    sql_cte,
    " SELECT ANIO, ",
    "   COUNT(*) AS n_uas_f1f5, ",
    "   SUM(n_cultivos) AS n_filas_f1f5, ",
    "   SUM(CASE WHEN c09_ha IS NULL THEN 1 ELSE 0 END) AS uas_c09_nulo, ",
    "   SUM(CASE WHEN c09_ha IS NULL THEN n_cultivos ELSE 0 END) AS filas_c09_nulo, ",
    "   SUM(CASE WHEN c09_ha > 50.0 THEN 1 ELSE 0 END) AS uas_c09_gt50, ",
    "   SUM(CASE WHEN c09_ha > 50.0 THEN n_cultivos ELSE 0 END) AS filas_quitadas_f6, ",
    "   SUM(CASE WHEN COALESCE(c09_ha, 0.0) <= 50.0 THEN n_cultivos ELSE 0 END) AS filas_tras_f6 ",
    " FROM ua_cult GROUP BY ANIO ORDER BY ANIO"
  ))

  # V2(b): causas exactas del C09 nulo por anio
  v2_b <- DBI::dbGetQuery(con, paste0(
    sql_cte,
    " SELECT ANIO, ",
    "   CASE ",
    "     WHEN ANIO <= 2022 AND n_p1206_filas = 0 AND eq_1202 IS NOT NULL THEN '15_22_sin_filas_P1206_con_equiv' ",
    "     WHEN ANIO <= 2022 AND n_p1206_filas = 0 AND eq_1202 IS NULL THEN '15_22_sin_filas_P1206_sin_equiv' ",
    "     WHEN ANIO <= 2022 AND n_p1206_filas > 0 AND eq_1202 IS NULL THEN '15_22_con_sup_sin_equiv' ",
    "     WHEN ANIO <= 2022 THEN '15_22_otra' ",
    "     WHEN ANIO >= 2023 AND n_p115_lt9000 = 0 AND n_p115_ge9000 > 0 THEN '23_25_solo_usos_no_cultivo_ge9000' ",
    "     WHEN ANIO >= 2023 AND n_p115_lt9000 = 0 AND n_p115_ge9000 = 0 THEN '23_25_sin_filas_P115_P117' ",
    "     WHEN ANIO >= 2023 AND n_p115_lt9000 > 0 AND n_p115_lt9000_sup_null > 0 THEN '23_25_p115_lt9000_con_P117_null' ",
    "     ELSE '23_25_otra' ",
    "   END AS causa_c09_nulo, ",
    "   COUNT(*) AS n_uas, SUM(n_cultivos) AS n_filas ",
    " FROM ua_cult WHERE c09_ha IS NULL GROUP BY 1, 2 ORDER BY 1, 2"
  ))

  # V2(c): comparacion C09 nulo vs no nulo (P104_SUP_ha, SUM(P217_SUP_ha), >50 ha, % vende)
  v2_c <- DBI::dbGetQuery(con, paste0(
    sql_cte,
    " SELECT ANIO, ",
    "   CASE WHEN c09_ha IS NULL THEN 'C09_nulo' ELSE 'C09_no_nulo' END AS grupo_c09, ",
    "   COUNT(*) AS n_uas, ",
    "   SUM(n_cultivos) AS n_filas, ",
    "   ROUND(MEDIAN(p104_ha), 4) AS p104_med, ",
    "   ROUND(QUANTILE_CONT(p104_ha, 0.90), 4) AS p104_p90, ",
    "   ROUND(QUANTILE_CONT(p104_ha, 0.99), 4) AS p104_p99, ",
    "   ROUND(MAX(p104_ha), 4) AS p104_max, ",
    "   SUM(CASE WHEN p104_ha > 50.0 THEN 1 ELSE 0 END) AS uas_p104_gt50, ",
    "   ROUND(100.0 * SUM(CASE WHEN p104_ha > 50.0 THEN 1 ELSE 0 END) / COUNT(*), 3) AS pct_uas_p104_gt50, ",
    "   ROUND(MEDIAN(sum_p217_ha), 4) AS p217_med, ",
    "   ROUND(QUANTILE_CONT(sum_p217_ha, 0.90), 4) AS p217_p90, ",
    "   ROUND(QUANTILE_CONT(sum_p217_ha, 0.99), 4) AS p217_p99, ",
    "   ROUND(MAX(sum_p217_ha), 4) AS p217_max, ",
    "   SUM(CASE WHEN sum_p217_ha > 50.0 THEN 1 ELSE 0 END) AS uas_p217_gt50, ",
    "   ROUND(100.0 * SUM(CASE WHEN sum_p217_ha > 50.0 THEN 1 ELSE 0 END) / COUNT(*), 3) AS pct_uas_p217_gt50, ",
    "   ROUND(100.0 * SUM(n_cultivos_vende) / SUM(n_cultivos), 2) AS pct_cultivos_vende, ",
    "   ROUND(100.0 * SUM(ua_vende_alguno) / COUNT(*), 2) AS pct_uas_vende_alguno ",
    " FROM ua_cult GROUP BY 1, 2 ORDER BY 1, 2"
  ))

  list(ad = v2_ad, b = v2_b, c = v2_c)
}

verificar_v3_f4_1517 <- function(con) {
  DBI::dbGetQuery(con, sprintf(
    paste0(
      "SELECT ANIO, ",
      "  SUM(CASE WHEN %s IN (1,2,3) THEN 1 ELSE 0 END) AS total_tipo13, ",
      "  SUM(CASE WHEN %s IN (1,2,3) AND (P208 IS NULL OR P212 IS NULL) THEN 1 ELSE 0 END) AS quitadas_sin_f2f3, ",
      "  SUM(CASE WHEN %s AND %s IN (1,2,3) THEN 1 ELSE 0 END) AS f2f3_tipo13, ",
      "  SUM(CASE WHEN %s AND %s IN (1,2,3) AND (P208 IS NULL OR P212 IS NULL) THEN 1 ELSE 0 END) AS f2f3_quitadas_por_p208_p212, ",
      "  SUM(CASE WHEN %s AND %s IN (1,2,3) AND %s THEN 1 ELSE 0 END) AS f2f3_f5_tipo13, ",
      "  SUM(CASE WHEN %s AND %s IN (1,2,3) AND %s AND (P208 IS NULL OR P212 IS NULL) THEN 1 ELSE 0 END) AS f2f3_f5_quitadas_por_p208_p212 ",
      "FROM ena_raw WHERE ANIO BETWEEN 2015 AND 2017 GROUP BY ANIO ORDER BY ANIO"
    ),
    sql_int("P204_TIPO"),
    sql_int("P204_TIPO"),
    sql_f2_f3(), sql_int("P204_TIPO"),
    sql_f2_f3(), sql_int("P204_TIPO"),
    sql_f2_f3(), sql_int("P204_TIPO"), sql_f5(),
    sql_f2_f3(), sql_int("P204_TIPO"), sql_f5()
  ))
}

verificar_v4_codigo_nulo <- function(con) {
  # Primero: conteo de CODIGO IS NULL en todos los anios para contexto
  por_anio_all <- DBI::dbGetQuery(con, paste0(
    "SELECT ANIO, COUNT(*) AS n_codigo_null, ",
    "  SUM(CASE WHEN RESFIN IS NULL THEN 1 ELSE 0 END) AS n_resfin_null, ",
    "  SUM(CASE WHEN TRY_CAST(ROUND(TRY_CAST(RESFIN AS DOUBLE)) AS BIGINT) = 1 THEN 1 ELSE 0 END) AS n_resfin_1 ",
    "FROM ena_raw WHERE CODIGO IS NULL GROUP BY ANIO ORDER BY ANIO"
  ))

  # Detalle exhaustivo en 2016-2017 (y verificar si alguna columna de superficie o UA es no nula)
  cols_sup_ua <- c(
    "P101", "P102", "P103", "P1201", "P104_SUP_ha", "P104_SUP_1", "P104_SUP_2",
    "P104_ENT", "P104_DEC", "P104_EQUIV_1", "P104_EQUIV_2",
    "P1202_ENT", "P1202_DEC", "P1202_EQUIV_1", "P1202_EQUIV_2", "P1202_UM",
    "P144", "P145", "P146_SUP_ha", "P146_SUP_1", "P146_SUP_2", "P146_EQUIV_1", "P146_EQUIV_2",
    "P1206_SUP_1", "P1206_SUP_2", "P115_COD", "P117_SUP_ha",
    "P110_1", "P111_1", "P217_SUP_1", "P217_SUP_2", "P217_SUP_ha",
    "P301A_3", "P701", "P704", "P707_1", "P801", "P901", "P905",
    "P1001A_TOTAL", "P1102", "P1103", "P1104_A", "P1105", "P1106", "P1206",
    "P204_COD", "P204_TIPO", "P208", "P212", "P234_COD", "P236", "REGION", "CCDD"
  )
  cols_sup_ua_sin_geo <- setdiff(cols_sup_ua, c("REGION", "CCDD", "P204_COD", "P204_TIPO", "P208", "P212", "P234_COD", "P236"))
  cond_algun_dato <- paste(sprintf("r.%s IS NOT NULL", vapply(cols_sup_ua_sin_geo, function(c) q_id(con, c), character(1L))), collapse = " OR ")

  # Perfil de no-nulos por columna en filas CODIGO IS NULL de 2016-2017
  cnt_exprs <- vapply(cols_sup_ua, function(c) {
    sprintf("COUNT(r.%s) AS n_%s", q_id(con, c), c)
  }, character(1L))

  detalle_1617 <- DBI::dbGetQuery(con, sprintf(
    paste0(
      "WITH uas_validas AS (",
      "  SELECT DISTINCT %s FROM ena_raw WHERE ANIO IN (2016, 2017) AND %s AND %s",
      "), nulos AS (",
      "  SELECT %s, RESFIN, FACTOR, ",
      "    (%s) AS tiene_dato_sup_o_ua, ",
      "    (P204_TIPO IS NOT NULL) AS tiene_p204_tipo, ",
      "    (P234_COD IS NOT NULL) AS tiene_p234_cod ",
      "  FROM ena_raw r WHERE r.ANIO IN (2016, 2017) AND r.CODIGO IS NULL",
      ") ",
      "SELECT n.ANIO, COALESCE(n.RESFIN, '<NULL>') AS resfin, ",
      "  COUNT(*) AS n_filas_cod_null, ",
      "  SUM(CASE WHEN u.ANIO IS NOT NULL THEN 1 ELSE 0 END) AS n_en_ua_valida_cap200ab, ",
      "  SUM(CASE WHEN n.tiene_dato_sup_o_ua THEN 1 ELSE 0 END) AS n_con_dato_sup_o_ua, ",
      "  SUM(CASE WHEN u.ANIO IS NOT NULL AND n.tiene_dato_sup_o_ua THEN 1 ELSE 0 END) AS n_ua_valida_y_dato_sup_o_ua, ",
      "  SUM(CASE WHEN n.tiene_p204_tipo THEN 1 ELSE 0 END) AS n_con_p204_tipo, ",
      "  SUM(CASE WHEN n.tiene_p234_cod THEN 1 ELSE 0 END) AS n_con_p234_cod, ",
      "  SUM(CASE WHEN n.ID_UA IS NULL OR n.UA IS NULL THEN 1 ELSE 0 END) AS n_llave_ua_incompleta ",
      "FROM nulos n LEFT JOIN uas_validas u ON %s ",
      "GROUP BY 1, 2 ORDER BY 1, 2"
    ),
    sql_llave_ua_select(), sql_f2_f3(), sql_f4_v112(),
    sql_llave_ua_select("r."), cond_algun_dato,
    sql_llave_ua_join("n", "u")
  ))

  # Conteo exacto de TODAS las 79 columnas no nulas en filas CODIGO IS NULL (2016-2017)
  cols_79 <- DBI::dbListFields(con, "ena_raw")
  cnt_79 <- vapply(cols_79, function(c) sprintf("COUNT(%s) AS %s", q_id(con, c), q_id(con, paste0("c__", c))), character(1L))
  res_79 <- DBI::dbGetQuery(con, sprintf(
    "SELECT ANIO, %s FROM ena_raw WHERE ANIO IN (2016, 2017) AND CODIGO IS NULL GROUP BY ANIO ORDER BY ANIO",
    paste(cnt_79, collapse = ", ")
  ))
  perfil_cols <- do.call(rbind, lapply(cols_79, function(c) {
    vals <- as.numeric(res_79[[paste0("c__", c)]])
    tibble::tibble(columna = c, n_2016 = if (length(vals) >= 1L) vals[1L] else 0, n_2017 = if (length(vals) >= 2L) vals[2L] else 0)
  }))
  perfil_cols <- perfil_cols[perfil_cols$n_2016 > 0 | perfil_cols$n_2017 > 0, , drop = FALSE]

  list(por_anio_all = por_anio_all, detalle_1617 = detalle_1617, perfil_cols_1617 = perfil_cols)
}

# --- Ejecucion principal V2, V3, V4 -----------------------------------------
t0 <- proc.time()[["elapsed"]]
con <- abrir_ena_raw()
on.exit(cerrar_ena_raw(con), add = TRUE)

cat("=== V2 (R1): C09 NULO ===\n")
v2 <- verificar_v2_c09_nulo(con)
guardar_v11(v2$ad, "v2_c09_nulo_y_f6_por_anio")
guardar_v11(v2$b, "v2_causas_c09_nulo_por_anio")
guardar_v11(v2$c, "v2_distribucion_c09_nulo_vs_no_nulo")
print(v2$ad, row.names = FALSE)
cat("\nCausas de C09 nulo por anio:\n")
print(v2$b, row.names = FALSE)
cat("\nDistribucion P104 y SUM(P217) por anio (C09 nulo vs no nulo):\n")
print(v2$c, row.names = FALSE)

tot_uas <- sum(v2$ad$n_uas_f1f5)
tot_filas <- sum(v2$ad$n_filas_f1f5)
tot_c09_nulo_uas <- sum(v2$ad$uas_c09_nulo)
tot_c09_nulo_filas <- sum(v2$ad$filas_c09_nulo)
tot_f6_quit <- sum(v2$ad$filas_quitadas_f6)
tot_f6_qued <- sum(v2$ad$filas_tras_f6)
n_con_sup_sin_eq <- sum(v2$b$n_uas[v2$b$causa_c09_nulo == "15_22_con_sup_sin_equiv"])
max_pct_p217_gt50_nulo <- max(v2$c$pct_uas_p217_gt50[v2$c$grupo_c09 == "C09_nulo"])

parada_v2 <- (tot_uas != 274304L) || (tot_filas != 1228995L) ||
  (tot_c09_nulo_uas != 30286L) || (tot_c09_nulo_filas != 90578L) ||
  (tot_f6_quit != 10042L) || (tot_f6_qued != 1218953L) ||
  (n_con_sup_sin_eq > 0L) || (max_pct_p217_gt50_nulo > 0.5)

cat(sprintf(
  paste0(
    "\n=== EVALUACION PARADA V2 ===\n",
    "- Universo F1-F5: %d UAs (esp 274304), %d filas (esp 1228995)\n",
    "- C09 nulo: %d UAs (esp 30286), %d filas (esp 90578)\n",
    "- F6: quita %d filas (esp 10042), quedan %d filas (esp 1218953)\n",
    "- UAs con superficie P1206 sin equivalencia P1202: %d\n",
    "- Max %% UAs con C09 nulo y SUM(P217_SUP_ha) > 50: %.3f%% (umbral <= 0.5%%)\n",
    "- VEREDICTO V2: %s\n"
  ),
  tot_uas, tot_filas, tot_c09_nulo_uas, tot_c09_nulo_filas,
  tot_f6_quit, tot_f6_qued, n_con_sup_sin_eq, max_pct_p217_gt50_nulo,
  if (parada_v2) "PARADA" else "PASA"
))

cat("\n=== V3 (R3): F4 EN 2015-2017 ===\n")
v3 <- verificar_v3_f4_1517(con)
guardar_v11(v3, "v3_f4_2015_2017")
print(v3, row.names = FALSE)
parada_v3 <- sum(v3$f2f3_quitadas_por_p208_p212) > 0L || sum(v3$f2f3_f5_quitadas_por_p208_p212) > 0L
cat(sprintf("VEREDICTO V3 (sobre F2+F3): %s (quitadas=%d; fuera de F2+F3=%d)\n",
            if (parada_v3) "PARADA" else "PASA",
            sum(v3$f2f3_quitadas_por_p208_p212), sum(v3$quitadas_sin_f2f3)))

cat("\n=== V4 (R8): FILAS CON CODIGO NULO EN 2016-2017 ===\n")
v4 <- verificar_v4_codigo_nulo(con)
guardar_v11(v4$por_anio_all, "v4_codigo_null_todos_anios")
guardar_v11(v4$detalle_1617, "v4_codigo_null_2016_2017_detalle")
guardar_v11(v4$perfil_cols_1617, "v4_codigo_null_2016_2017_columnas_activas")
print(v4$por_anio_all, row.names = FALSE)
print(v4$detalle_1617, row.names = FALSE)
print(v4$perfil_cols_1617, row.names = FALSE)
parada_v4 <- sum(v4$detalle_1617$n_ua_valida_y_dato_sup_o_ua) > 0L
cat(sprintf("VEREDICTO V4: %s (filas CODIGO NULL en UA valida con dato sup/UA=%d)\n",
            if (parada_v4) "PARADA" else "PASA",
            sum(v4$detalle_1617$n_ua_valida_y_dato_sup_o_ua)))

cat(sprintf("\nCompletado 54_diag_43b_v2_v3_v4 en %.1f s\n", proc.time()[["elapsed"]] - t0))
