# Utilidades SQL, auditoría y validación de la armonización (Pasos 4.3-B y 4.3-C)
# Solo define funciones (sin ejecución al hacer source).
# Referencias: DEC v1.1.2 (§2.1, §2.2, §3, §4.1, §4.2, §6, §8)

sql_join_llave_ua <- function(a, b) {
  cols <- c("ANIO", "CCDD", "CCPP", "CCDI", "UPM", "ID_UA", "UA")
  paste(sprintf("%s.%s = %s.%s", a, cols, b, cols), collapse = " AND ")
}

ejecutar_sql_archivo <- function(con, ruta_sql) {
  checkmate::assert_file_exists(ruta_sql, access = "r")
  lineas <- readLines(ruta_sql, warn = FALSE, encoding = "UTF-8")
  sin_com <- trimws(sub("--.*$", "", lineas))
  texto <- paste(sin_com[nzchar(sin_com)], collapse = "\n")
  sentencias <- trimws(strsplit(texto, ";", fixed = TRUE)[[1L]])
  sentencias <- sentencias[nzchar(sentencias)]
  for (stmt in sentencias) {
    DBI::dbExecute(con, stmt)
  }
  invisible(length(sentencias))
}

cargar_vistas_armonizacion <- function(con,
                                       raiz = here::here(),
                                       archivos_sql = c(
                                         "01_llave_ua.sql",
                                         "02_superficies_ua.sql",
                                         "03_variables_ua.sql",
                                         "04_superficie_cultivo.sql",
                                         "05_titular_ua.sql",
                                         "06_insumos_cap200e.sql",
                                         "07_cultivo_variables.sql",
                                         "08_cultivo_armonizado.sql"
                                       )) {
  checkmate::assert_character(archivos_sql, min.len = 1L, any.missing = FALSE)
  for (arch in archivos_sql) {
    ejecutar_sql_archivo(con, ruta_proyecto("sql", arch, raiz = raiz))
  }
  invisible(archivos_sql)
}

# --- Auditoría de conflictos intra-UA y contrastes 4.3-B ---------------------

auditar_conflictos_ua <- function(con) {
  exprs_ua <- c(
    p104_ofi = "CASE WHEN ANIO NOT IN (2015, 2018) THEN TRY_CAST(P104_SUP_ha AS DOUBLE) END",
    p146_ha = "CASE WHEN ANIO >= 2023 THEN TRY_CAST(P146_SUP_ha AS DOUBLE) END",
    num_parcelas = paste(
      "CASE WHEN ANIO = 2018 THEN TRY_CAST(ROUND(TRY_CAST(P1201 AS DOUBLE)) AS INTEGER)",
      "WHEN ANIO >= 2023 THEN TRY_CAST(ROUND(TRY_CAST(P102 AS DOUBLE)) AS INTEGER)",
      "ELSE TRY_CAST(ROUND(TRY_CAST(P103 AS DOUBLE)) AS INTEGER) END"
    ),
    equiv_p104_2015 = paste(
      "CASE WHEN ANIO = 2015 AND P104_EQUIV_1 IS NOT NULL",
      "THEN TRY_CAST(P104_EQUIV_1 AS DOUBLE)",
      "+ COALESCE(TRY_CAST(P104_EQUIV_2 AS DOUBLE), 0.0) / 10000.0 END"
    ),
    equiv_p1202_1522 = paste(
      "CASE WHEN ANIO <= 2022 AND P1202_EQUIV_1 IS NOT NULL",
      "THEN TRY_CAST(P1202_EQUIV_1 AS DOUBLE)",
      "+ COALESCE(TRY_CAST(P1202_EQUIV_2 AS DOUBLE), 0.0) / 10000.0 END"
    ),
    p301a_3 = "P301A_3", p701 = "P701", p704 = "P704", p707_1 = "P707_1",
    p801 = "P801", p901 = "P901", p905 = "P905", p101 = "P101", region = "REGION",
    p1001a_total = "TRY_CAST(P1001A_TOTAL AS DOUBLE)"
  )
  nms <- names(exprs_ua)
  sel_dist <- paste(sprintf("COUNT(DISTINCT %s) AS d_%s", exprs_ua, nms), collapse = ",\n    ")
  sel_conf <- paste(
    sprintf("SUM(CASE WHEN d_%s > 1 THEN 1 ELSE 0 END) AS %s", nms, nms),
    collapse = ",\n  "
  )
  sql <- sprintf(
    paste(
      "WITH base AS (SELECT f.* FROM v_ena_f1_f3 f INNER JOIN v_uas_universo u ON %s),",
      "por_ua AS (SELECT ANIO, CCDD, CCPP, CCDI, UPM, ID_UA, UA, %s",
      "  FROM base GROUP BY ANIO, CCDD, CCPP, CCDI, UPM, ID_UA, UA)",
      "SELECT %s FROM por_ua",
      sep = "\n"
    ),
    sql_join_llave_ua("f", "u"), sel_dist, sel_conf
  )
  fila <- DBI::dbGetQuery(con, sql)
  tibble::tibble(
    variable = names(fila),
    n_uas_con_conflicto = as.integer(unlist(fila[1L, ], use.names = FALSE))
  )
}

auditar_correcciones_43b <- function(con) {
  c09_anio <- tibble::as_tibble(DBI::dbGetQuery(con, paste(
    "SELECT ANIO, COUNT(*) AS n_uas,",
    "  SUM(CASE WHEN C09 IS NULL THEN 1 ELSE 0 END) AS uas_c09_nulo,",
    "  SUM(CASE WHEN C09 > 50.0 THEN 1 ELSE 0 END) AS uas_c09_gt50",
    "FROM v_tabla_ua GROUP BY ANIO ORDER BY ANIO"
  )))
  corr04_2015 <- tibble::as_tibble(DBI::dbGetQuery(con, sprintf(
    paste(
      "WITH legado15 AS (",
      "  SELECT ANIO, CCDD, CCPP, CCDI, UPM, ID_UA, UA,",
      "    MAX((TRY_CAST(COALESCE(P104_SUP_1, P1202_ENT) AS DOUBLE)",
      "      + COALESCE(TRY_CAST(COALESCE(P104_SUP_2, P1202_DEC) AS DOUBLE), 0.0) / 1000.0)",
      "      * (TRY_CAST(COALESCE(P104_EQUIV_1, P1202_EQUIV_1) AS DOUBLE)",
      "      + COALESCE(TRY_CAST(COALESCE(P104_EQUIV_2, P1202_EQUIV_2) AS DOUBLE), 0.0) / 10000.0)",
      "    ) AS p104_legado,",
      "    MAX(TRY_CAST(COALESCE(P104_EQUIV_1, P1202_EQUIV_1) AS DOUBLE)",
      "      + COALESCE(TRY_CAST(COALESCE(P104_EQUIV_2, P1202_EQUIV_2) AS DOUBLE), 0.0) / 10000.0",
      "    ) AS eq_legado",
      "  FROM v_ena_f1_f3 WHERE ANIO = 2015",
      "  GROUP BY ANIO, CCDD, CCPP, CCDI, UPM, ID_UA, UA",
      ") SELECT COUNT(*) AS n_filas_cultivo_2015,",
      "  SUM(CASE WHEN ABS(l.p104_legado - s.P104_SUP_ha) > 0.01",
      "    THEN 1 ELSE 0 END) AS filas_p104_distorsionadas,",
      "  SUM(CASE WHEN ABS(l.eq_legado - s.EQUIV_P104_2015) > 1e-6",
      "    THEN 1 ELSE 0 END) AS filas_p217_distorsionadas,",
      "  COUNT(DISTINCT CASE WHEN ABS(l.eq_legado - s.EQUIV_P104_2015) > 1e-6",
      "    THEN CONCAT_WS('|', c.CCDD, c.CCPP, c.CCDI, c.UPM, c.ID_UA, c.UA) END)",
      "    AS uas_p217_distorsionadas",
      "FROM v_cultivos_f1_f4 c",
      "LEFT JOIN v_superficies_ua s ON %s",
      "LEFT JOIN legado15 l ON %s",
      "WHERE c.ANIO = 2015",
      sep = "\n"
    ),
    sql_join_llave_ua("c", "s"), sql_join_llave_ua("c", "l")
  )))
  corr12 <- tibble::as_tibble(DBI::dbGetQuery(con, paste(
    "SELECT ANIO, COUNT(*) AS n_filas_cultivo,",
    "  SUM(CASE WHEN flag_p217_lt_00001 THEN 1 ELSE 0 END) AS filas_p217_lt_00001,",
    "  SUM(CASE WHEN flag_p217_corr12 THEN 1 ELSE 0 END) AS filas_p217_corr12,",
    "  SUM(CASE WHEN P217_SUP_ha IS NULL THEN 1 ELSE 0 END) AS filas_p217_na",
    "FROM v_superficie_cultivo GROUP BY ANIO ORDER BY ANIO"
  )))
  list(
    c09_por_anio = c09_anio,
    corr04_2015 = corr04_2015,
    corr05_p1215a1_ausente = !("P1215A_1" %in% DBI::dbListFields(con, "ena_raw")),
    corr12_por_anio = corr12
  )
}

# --- Auditoría y validaciones 4.3-C (cultivo, insumos, titular, peso) --------

auditar_armonizacion_43c <- function(con) {
  # B1: componentes de PRODUCCION_KG en F1-F4 (DEC §4.2-#26, CORR-06)
  p219_anio <- tibble::as_tibble(DBI::dbGetQuery(con, paste(
    "SELECT ANIO, COUNT(*) AS n_filas,",
    "  SUM(CASE WHEN TRY_CAST(P219_CANT_1 AS DOUBLE) IS NULL THEN 1 ELSE 0 END) AS c1_null,",
    "  SUM(CASE WHEN TRY_CAST(P219_CANT_1 AS DOUBLE) = 0 THEN 1 ELSE 0 END) AS c1_cero,",
    "  SUM(CASE WHEN TRY_CAST(P219_CANT_1 AS DOUBLE) < 0 THEN 1 ELSE 0 END) AS c1_neg,",
    "  SUM(CASE WHEN TRY_CAST(P219_CANT_2 AS DOUBLE) IS NULL THEN 1 ELSE 0 END) AS c2_null,",
    "  SUM(CASE WHEN TRY_CAST(P219_CANT_2 AS DOUBLE) = 0 THEN 1 ELSE 0 END) AS c2_cero,",
    "  SUM(CASE WHEN TRY_CAST(P219_CANT_2 AS DOUBLE) < 0 THEN 1 ELSE 0 END) AS c2_neg,",
    "  SUM(CASE WHEN TRY_CAST(P219_EQUIV_KG AS DOUBLE) IS NULL THEN 1 ELSE 0 END) AS eq_null,",
    "  SUM(CASE WHEN TRY_CAST(P219_EQUIV_KG AS DOUBLE) <= 0 THEN 1 ELSE 0 END) AS eq_le0,",
    "  SUM(CASE WHEN TRY_CAST(P219_EQUIV_KG AS DOUBLE) > 1000 THEN 1 ELSE 0 END) AS eq_gt1000",
    "FROM v_cultivos_f1_f4 GROUP BY ANIO ORDER BY ANIO"
  )))
  # B2: insumos CAP200E (llaves duplicadas y filas sin pareja por anio)
  insumos_anio <- tibble::as_tibble(DBI::dbGetQuery(con, paste(
    "WITH dup_e AS (",
    "  SELECT ANIO, SUM(CASE WHEN n_filas_cap200e_llave > 1 THEN 1 ELSE 0 END) AS llaves_dup",
    "  FROM v_insumos_cap200e GROUP BY ANIO",
    ") SELECT c.ANIO, COUNT(*) AS n_filas,",
    "  SUM(CASE WHEN c.P236 IS NULL THEN 1 ELSE 0 END) AS na_p236,",
    "  SUM(CASE WHEN c.P238 IS NULL THEN 1 ELSE 0 END) AS na_p238,",
    "  SUM(CASE WHEN c.P240 IS NULL THEN 1 ELSE 0 END) AS na_p240,",
    "  COALESCE(d.llaves_dup, 0) AS llaves_dup_resueltas",
    "FROM v_cultivo_armonizado c LEFT JOIN dup_e d ON c.ANIO = d.ANIO",
    "GROUP BY c.ANIO, d.llaves_dup ORDER BY c.ANIO"
  )))
  list(p219_por_anio = p219_anio, insumos_por_anio = insumos_anio)
}

validar_tablas_armonizadas <- function(con, ua_df, n_uas_univ, n_cult_antes,
                                       n_cult_despues, cfg) {
  llave_ua <- as.character(unlist(cfg$llave_ua))
  validar_conteo_filas(ua_df, exacto = as.integer(n_uas_univ), detener = TRUE)
  validar_llaves_unicas(ua_df, llave_ua, permitir_na_llave = FALSE, detener = TRUE)
  if (!identical(as.integer(n_cult_antes), as.integer(n_cult_despues))) {
    stop(sprintf(
      "El join modifico filas-cultivo: antes=%d, despues=%d",
      as.integer(n_cult_antes), as.integer(n_cult_despues)
    ), call. = FALSE)
  }
  conflictos <- auditar_conflictos_ua(con)
  if (any(conflictos$n_uas_con_conflicto > 0L)) {
    mal <- conflictos$variable[conflictos$n_uas_con_conflicto > 0L]
    stop(sprintf("Conflictos intra-UA detectados en: %s", paste(mal, collapse = ", ")),
         call. = FALSE)
  }
  validar_rango(ua_df, "P104_SUP_ha", min = 0, permitir_na = FALSE, detener = TRUE)
  validar_rango(ua_df, "NUM_PARCELAS", min = 1, max = 500, permitir_na = FALSE, detener = TRUE)
  validar_valores_permitidos(ua_df, "P111_1", valores = c(0L, 1L),
                             permitir_na = FALSE, detener = TRUE)
  validar_rango(ua_df, "C09", min = 0, permitir_na = TRUE, detener = TRUE)
  for (col_bin in c("P301A_3", "P701", "P704", "P801", "P707_1")) {
    validar_valores_permitidos(ua_df, col_bin, valores = c(1L, 2L),
                               permitir_na = FALSE, detener = TRUE)
  }
  for (col_21 in c("P901", "P905")) {
    validar_valores_permitidos(ua_df, col_21, valores = c(1L, 2L),
                               permitir_na = TRUE, detener = TRUE)
    validar_na_por_anio(ua_df, col_21, max_pct_na = 0, anios_na_estructural = 2021L,
                        detener = TRUE)
  }
  validar_rango(ua_df, "P101", min = 0, max = 89, permitir_na = TRUE, detener = TRUE)
  validar_na_por_anio(ua_df, "P101", max_pct_na = 0.01,
                      anios_na_estructural = c(2018L, 2021L), detener = TRUE)
  validar_valores_permitidos(ua_df, "REGION", valores = c(1L, 2L, 3L),
                             permitir_na = FALSE, detener = TRUE)
  validar_valores_permitidos(ua_df, "CCDD", valores = sprintf("%02d", 1:25),
                             permitir_na = FALSE, detener = TRUE)
  validar_rango(ua_df, "P1001A_TOTAL", min = 0, permitir_na = FALSE, detener = TRUE)
  n_p217_inv <- DBI::dbGetQuery(
    con, "SELECT COUNT(*) AS n FROM v_superficie_cultivo WHERE P217_SUP_ha < 0.0001"
  )$n
  if (as.integer(n_p217_inv) > 0L) {
    stop(sprintf("P217_SUP_ha tiene %d valores < 0.0001", as.integer(n_p217_inv)), call. = FALSE)
  }
  conflictos
}

# Valida compuertas duras de Fase B (B1-B5) directamente en DuckDB (DEC §3, §4, §6)
validar_cultivo_armonizado <- function(con, n_cult_esperado) {
  # B3: exactamente 1 titular por UA
  n_tit_mal <- DBI::dbGetQuery(
    con, "SELECT COUNT(*) AS n FROM v_titular_ua WHERE n_filas_titular != 1"
  )$n
  if (as.integer(n_tit_mal) > 0L) {
    stop(sprintf("Titular (P1102=1): %d UAs sin exactamente 1 titular.", as.integer(n_tit_mal)),
         call. = FALSE)
  }
  # B1-B5: conteo, ID unico, PESO>0, UPM no nula, PRODUCCION_KG>=0 y dominios
  chk <- DBI::dbGetQuery(con, paste(
    "SELECT COUNT(*) AS n_filas,",
    "  COUNT(DISTINCT ID_FILA_CULTIVO) AS n_ids,",
    "  SUM(CASE WHEN ID_FILA_CULTIVO IS NULL THEN 1 ELSE 0 END) AS id_null,",
    "  SUM(CASE WHEN PESO IS NULL OR PESO <= 0 THEN 1 ELSE 0 END) AS peso_mal,",
    "  SUM(CASE WHEN UPM IS NULL OR TRIM(UPM) = '' THEN 1 ELSE 0 END) AS upm_null,",
    "  SUM(CASE WHEN ORIENTACION_MERCADO IS NOT NULL AND PRODUCCION_KG IS NULL",
    "    THEN 1 ELSE 0 END) AS prod_na_f5,",
    "  SUM(CASE WHEN PRODUCCION_KG < 0 THEN 1 ELSE 0 END) AS prod_neg,",
    "  SUM(CASE WHEN P101 IS NOT NULL AND P1104_A IS NOT NULL AND P101 > P1104_A",
    "    THEN 1 ELSE 0 END) AS p101_gt_edad,",
    "  SUM(CASE WHEN P208 NOT IN (1,2,3,4) OR P208 IS NULL THEN 1 ELSE 0 END) AS p208_mal,",
    "  SUM(CASE WHEN P212 NOT IN (1,2,3,4,5,6,7) OR P212 IS NULL THEN 1 ELSE 0 END) AS p212_mal,",
    "  SUM(CASE WHEN P213 NOT BETWEEN 0 AND 8 OR P213 IS NULL THEN 1 ELSE 0 END) AS p213_mal,",
    "  SUM(CASE WHEN P214 NOT IN (0,1,2) OR P214 IS NULL THEN 1 ELSE 0 END) AS p214_mal,",
    "  SUM(CASE WHEN P1103 NOT IN (1,2) OR P1103 IS NULL THEN 1 ELSE 0 END) AS p1103_mal,",
    "  SUM(CASE WHEN P1104_A NOT BETWEEN 15 AND 100 OR P1104_A IS NULL",
    "    THEN 1 ELSE 0 END) AS p1104_mal,",
    "  SUM(CASE WHEN P1105 IS NOT NULL AND P1105 NOT BETWEEN 1 AND 10",
    "    THEN 1 ELSE 0 END) AS p1105_mal,",
    "  SUM(CASE WHEN P1106 IS NOT NULL AND (P1106 NOT BETWEEN 1 AND 7 OR ANIO = 2021)",
    "    THEN 1 ELSE 0 END) AS p1106_mal",
    "FROM v_cultivo_armonizado"
  ))
  if (!identical(as.integer(chk$n_filas), as.integer(n_cult_esperado)) ||
        !identical(as.integer(chk$n_ids), as.integer(n_cult_esperado))) {
    stop(sprintf("v_cultivo_armonizado: n=%d, ids=%d (esperado %d)",
                 as.integer(chk$n_filas), as.integer(chk$n_ids), as.integer(n_cult_esperado)),
         call. = FALSE)
  }
  cols_cero <- setdiff(names(chk), c("n_filas", "n_ids"))
  fallos <- cols_cero[vapply(cols_cero, function(cc) as.integer(chk[[cc]]) > 0L, logical(1L))]
  if (length(fallos) > 0L) {
    stop(sprintf("Validacion 4.3-C fallida en: %s", paste(fallos, collapse = ", ")), call. = FALSE)
  }
  chk
}
