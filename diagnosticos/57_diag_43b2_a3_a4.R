# Paso 4.3-B2 — Parte A (A3 y A4): SOLO LECTURA
# A3: Perfil completo por anio y variable de ua_armonizado.parquet (numericas, categoricas,
#     valores fuera del dominio de DECISIONES y NA estructurales).
# A4: CORR-08 (P146 y P145 en 2023-2025 y efecto en P104_SUP_ha y NUM_PARCELAS) y
#     CORR-10 (llaves UA distintas antes y despues de normalizar UA, por anio).
# Salidas: diagnosticos/salidas/v12_43b2_a3_*.csv y v12_43b2_a4_*.csv

source("diagnosticos/48_diag_43a_utils.R")

guardar_v12 <- function(df, nombre) {
  ruta <- file.path(
    obtener_raiz_proyecto(), "diagnosticos", "salidas",
    sprintf("v12_43b2_%s.csv", nombre)
  )
  utils::write.csv(df, ruta, row.names = FALSE, na = "")
  cat(sprintf("[OK] %s (%d filas x %d cols)\n", basename(ruta), nrow(df), ncol(df)))
  invisible(ruta)
}

ejecutar_sql_ro <- function(con, ruta_sql) {
  lineas <- readLines(ruta_sql, warn = FALSE, encoding = "UTF-8")
  sin_com <- trimws(sub("--.*$", "", lineas))
  texto <- paste(sin_com[nzchar(sin_com)], collapse = "\n")
  stmts <- trimws(strsplit(texto, ";", fixed = TRUE)[[1L]])
  for (s in stmts[nzchar(stmts)]) {
    DBI::dbExecute(con, s)
  }
  invisible(TRUE)
}

auditar_a3_ua_parquet <- function(ruta_pq, dir_cache) {
  cat("=== A3: AUDITORIA DE ua_armonizado.parquet POR ANIO Y VARIABLE ===\n")
  con_m <- DBI::dbConnect(duckdb::duckdb(shared_home = FALSE), dbdir = ":memory:")
  on.exit(DBI::dbDisconnect(con_m, shutdown = TRUE), add = TRUE)
  DBI::dbExecute(con_m, "SET memory_limit = '3GB'")
  DBI::dbExecute(con_m, "SET threads = 2")
  DBI::dbExecute(con_m, sprintf("SET temp_directory = '%s'", escapar_sql(dir_cache)))

  DBI::dbExecute(
    con_m,
    sprintf("CREATE TEMP VIEW ua AS SELECT * FROM read_parquet('%s')", escapar_sql(ruta_pq))
  )

  # 1) Variables numericas / continuas / conteo
  vars_num <- c("P104_SUP_ha", "NUM_PARCELAS", "C09", "P101", "P1001A_TOTAL")
  num_list <- lapply(vars_num, function(v) {
    sql <- sprintf(
      paste0(
        "SELECT '%s' AS variable, ANIO, ",
        "  COUNT(*) AS n_total, ",
        "  COUNT(%s) AS n_no_na, ",
        "  SUM(CASE WHEN %s IS NULL THEN 1 ELSE 0 END) AS n_na, ",
        "  ROUND(100.0 * SUM(CASE WHEN %s IS NULL THEN 1 ELSE 0 END) / COUNT(*), 4) AS pct_na, ",
        "  MIN(%s) AS min_val, ",
        "  QUANTILE_CONT(%s, 0.50) AS mediana, ",
        "  QUANTILE_CONT(%s, 0.99) AS p99, ",
        "  MAX(%s) AS max_val ",
        "FROM ua GROUP BY ANIO ORDER BY ANIO"
      ),
      v, v, v, v, v, v, v, v
    )
    DBI::dbGetQuery(con_m, sql)
  })
  num_df <- do.call(rbind, num_list)

  # 2) Variables categoricas (frecuencias por anio incluyendo <NA>)
  vars_cat <- c(
    "P111_1", "P301A_3", "P701", "P704", "P801",
    "P901", "P905", "REGION", "CCDD", "P707_1"
  )
  cat_list <- lapply(vars_cat, function(v) {
    sql <- sprintf(
      paste0(
        "WITH tot AS (SELECT ANIO, COUNT(*) AS n_anio FROM ua GROUP BY ANIO) ",
        "SELECT '%s' AS variable, u.ANIO, ",
        "  COALESCE(CAST(u.%s AS VARCHAR), '<NA>') AS valor, ",
        "  COUNT(*) AS n, ",
        "  ROUND(100.0 * COUNT(*) / t.n_anio, 4) AS pct ",
        "FROM ua u JOIN tot t ON u.ANIO = t.ANIO ",
        "GROUP BY u.ANIO, u.%s, t.n_anio ORDER BY u.ANIO, valor"
      ),
      v, v, v
    )
    DBI::dbGetQuery(con_m, sql)
  })
  cat_df <- do.call(rbind, cat_list)

  # 3) Chequeo explicito de dominios de DECISIONES v1.1.2 y NA estructurales
  reglas_dom <- list(
    list(var = "P104_SUP_ha", cond = "P104_SUP_ha < 0", desc = "ha >= 0 (DEC §4.1-#1)"),
    list(var = "NUM_PARCELAS", cond = "NUM_PARCELAS < 1 OR NUM_PARCELAS > 500", desc = "1-500 (DEC §4.1-#2)"),
    list(var = "P111_1", cond = "P111_1 NOT IN (0, 1)", desc = "0/1 (DEC §4.1-#3)"),
    list(var = "C09", cond = "C09 < 0", desc = "ha >= 0 o NULL (DEC §2.2)"),
    list(var = "P301A_3", cond = "P301A_3 NOT IN (1, 2)", desc = "1/2 (DEC §4.1-#12)"),
    list(var = "P701", cond = "P701 NOT IN (1, 2)", desc = "1/2 (DEC §4.1-#13)"),
    list(var = "P704", cond = "P704 NOT IN (1, 2)", desc = "1/2 (DEC §4.1-#14)"),
    list(var = "P801", cond = "P801 NOT IN (1, 2)", desc = "1/2 (DEC §4.1-#15)"),
    list(var = "P901", cond = "P901 NOT IN (1, 2)", desc = "1/2; NA en 2021 (DEC §4.1-#16)"),
    list(var = "P905", cond = "P905 NOT IN (1, 2)", desc = "1/2; NA en 2021 (DEC §4.1-#17)"),
    list(var = "P101", cond = "P101 < 0 OR P101 > 89", desc = "0-89; NA en 2018,2021 (DEC §4.1-#22)"),
    list(var = "REGION", cond = "REGION NOT IN (1, 2, 3)", desc = "1-3 (DEC §4.1-#23)"),
    list(var = "CCDD", cond = "CCDD NOT IN ('01','02','03','04','05','06','07','08','09','10','11','12','13','14','15','16','17','18','19','20','21','22','23','24','25')", desc = "01-25 (DEC §4.1-#24)"),
    list(var = "P1001A_TOTAL", cond = "P1001A_TOTAL < 0", desc = "S/ >= 0 (DEC §4.2-#27)"),
    list(var = "P707_1", cond = "P707_1 NOT IN (1, 2)", desc = "1/2 (DEC §4.2-#28)")
  )
  dom_df <- do.call(rbind, lapply(reglas_dom, function(r) {
    sql <- sprintf(
      paste0(
        "SELECT '%s' AS variable, '%s' AS dominio_decisiones, ",
        "  COUNT(*) AS n_total, ",
        "  SUM(CASE WHEN %s IS NULL THEN 1 ELSE 0 END) AS n_na_total, ",
        "  SUM(CASE WHEN %s IS NOT NULL AND (%s) THEN 1 ELSE 0 END) AS n_fuera_dominio ",
        "FROM ua"
      ),
      r$var, r$desc, r$var, r$var, r$cond
    )
    DBI::dbGetQuery(con_m, sql)
  }))

  # Resumen de NA por anio para variables con NA estructural (P901, P905, P101) + todas con algun NA
  na_estruc <- DBI::dbGetQuery(
    con_m,
    "SELECT ANIO, COUNT(*) AS n_uas,
       ROUND(100.0 * SUM(CASE WHEN P901 IS NULL THEN 1 ELSE 0 END) / COUNT(*), 4) AS pct_na_P901,
       ROUND(100.0 * SUM(CASE WHEN P905 IS NULL THEN 1 ELSE 0 END) / COUNT(*), 4) AS pct_na_P905,
       ROUND(100.0 * SUM(CASE WHEN P101 IS NULL THEN 1 ELSE 0 END) / COUNT(*), 4) AS pct_na_P101,
       SUM(CASE WHEN P101 IS NULL THEN 1 ELSE 0 END) AS n_na_P101,
       ROUND(100.0 * SUM(CASE WHEN C09 IS NULL THEN 1 ELSE 0 END) / COUNT(*), 4) AS pct_na_C09
     FROM ua GROUP BY ANIO ORDER BY ANIO"
  )

  # Tambien revisar si alguna otra variable tiene algun NA en cualquier anio
  todas_vars <- c(vars_num, vars_cat)
  expr_na <- vapply(todas_vars, function(v) {
    sprintf("SUM(CASE WHEN %s IS NULL THEN 1 ELSE 0 END) AS %s", v, v)
  }, character(1L))
  na_global <- DBI::dbGetQuery(con_m, sprintf("SELECT %s FROM ua", paste(expr_na, collapse = ", ")))
  na_global_df <- tibble::tibble(
    variable = names(na_global),
    n_na_total = as.integer(unlist(na_global[1L, ], use.names = FALSE))
  )

  print(dom_df, row.names = FALSE)
  cat("\nNA estructurales por anio (P901, P905, P101, C09):\n")
  print(na_estruc, row.names = FALSE)
  cat("\nConteo total de NA por variable en ua_armonizado.parquet:\n")
  print(na_global_df, row.names = FALSE)

  list(
    numericas = num_df,
    categoricas = cat_df,
    dominios = dom_df,
    na_estructurales = na_estruc
  )
}

auditar_a4_corr08_corr10 <- function(con, raiz) {
  cat("\n=== A4: CORR-08 (2023-2025) Y CORR-10 (LLAVES UA ANTES VS DESPUES) ===\n")
  ejecutar_sql_ro(con, file.path(raiz, "sql", "01_llave_ua.sql"))
  ejecutar_sql_ro(con, file.path(raiz, "sql", "02_superficies_ua.sql"))

  # CORR-08: en 2023-2025 sobre universo de UAs F1-F5 (v_uas_universo)
  sql_corr08 <- paste(
    "WITH agg AS (",
    "  SELECT ANIO, CCDD, CCPP, CCDI, UPM, ID_UA, UA,",
    "    MAX(CASE WHEN TRY_CAST(P104_SUP_ha AS DOUBLE) >= 0 THEN TRY_CAST(P104_SUP_ha AS DOUBLE) END) AS p104_base,",
    "    MAX(TRY_CAST(P146_SUP_ha AS DOUBLE)) AS p146_raw,",
    "    MAX(CASE WHEN TRY_CAST(P146_SUP_ha AS DOUBLE) >= 0 THEN TRY_CAST(P146_SUP_ha AS DOUBLE) END) AS p146_ha,",
    "    MAX(TRY_CAST(ROUND(TRY_CAST(P102 AS DOUBLE)) AS INTEGER)) AS p102_base,",
    "    MAX(TRY_CAST(ROUND(TRY_CAST(P145 AS DOUBLE)) AS INTEGER)) AS p145_num",
    "  FROM v_ena_f1_f3",
    "  WHERE ANIO >= 2023",
    "  GROUP BY ANIO, CCDD, CCPP, CCDI, UPM, ID_UA, UA",
    "), u AS (",
    "  SELECT u.ANIO, a.p104_base, a.p146_raw, a.p146_ha, a.p102_base, a.p145_num,",
    "    a.p104_base + COALESCE(a.p146_ha, 0.0) AS p104_final,",
    "    a.p102_base + COALESCE(a.p145_num, 0) AS parc_final",
    "  FROM v_uas_universo u",
    "  LEFT JOIN agg a",
    "    ON u.ANIO = a.ANIO AND u.CCDD = a.CCDD AND u.CCPP = a.CCPP AND u.CCDI = a.CCDI",
    "    AND u.UPM = a.UPM AND u.ID_UA = a.ID_UA AND u.UA = a.UA",
    "  WHERE u.ANIO >= 2023",
    ")",
    "SELECT ANIO,",
    "  COUNT(*) AS n_uas_universo,",
    "  SUM(CASE WHEN p146_raw IS NOT NULL THEN 1 ELSE 0 END) AS uas_p146_no_nulo,",
    "  SUM(CASE WHEN p146_ha > 0 THEN 1 ELSE 0 END) AS uas_p146_gt0,",
    "  ROUND(100.0 * SUM(CASE WHEN p146_ha > 0 THEN 1 ELSE 0 END) / COUNT(*), 4) AS pct_uas_p146_gt0,",
    "  SUM(CASE WHEN p145_num IS NOT NULL THEN 1 ELSE 0 END) AS uas_p145_no_nulo,",
    "  SUM(CASE WHEN p145_num > 0 THEN 1 ELSE 0 END) AS uas_p145_gt0,",
    "  ROUND(100.0 * SUM(CASE WHEN p145_num > 0 THEN 1 ELSE 0 END) / COUNT(*), 4) AS pct_uas_p145_gt0,",
    "  SUM(CASE WHEN p146_raw IS NOT NULL AND p145_num IS NOT NULL THEN 1 ELSE 0 END) AS uas_ambos_no_nulos,",
    "  ROUND(SUM(p104_base), 2) AS sum_p104_antes_ha,",
    "  ROUND(SUM(p104_final), 2) AS sum_p104_despues_ha,",
    "  ROUND(SUM(COALESCE(p146_ha, 0.0)), 2) AS delta_sum_p104_ha,",
    "  ROUND(100.0 * SUM(COALESCE(p146_ha, 0.0)) / SUM(p104_base), 4) AS delta_pct_p104_total,",
    "  ROUND(AVG(CASE WHEN p146_ha > 0 THEN p146_ha END), 4) AS media_delta_p104_afectadas,",
    "  ROUND(QUANTILE_CONT(CASE WHEN p146_ha > 0 THEN p146_ha END, 0.50), 4) AS med_delta_p104_afectadas,",
    "  ROUND(QUANTILE_CONT(CASE WHEN p146_ha > 0 THEN p146_ha END, 0.99), 4) AS p99_delta_p104_afectadas,",
    "  ROUND(MAX(CASE WHEN p146_ha > 0 THEN p146_ha END), 4) AS max_delta_p104_afectadas,",
    "  SUM(p102_base) AS sum_parc_antes,",
    "  SUM(parc_final) AS sum_parc_despues,",
    "  SUM(COALESCE(p145_num, 0)) AS delta_sum_parc,",
    "  ROUND(100.0 * SUM(COALESCE(p145_num, 0)) / SUM(p102_base), 4) AS delta_pct_parc_total,",
    "  ROUND(AVG(CASE WHEN p145_num > 0 THEN p145_num END), 4) AS media_delta_parc_afectadas,",
    "  QUANTILE_CONT(CASE WHEN p145_num > 0 THEN p145_num END, 0.50) AS med_delta_parc_afectadas,",
    "  MAX(CASE WHEN p145_num > 0 THEN p145_num END) AS max_delta_parc_afectadas,",
    "  SUM(CASE WHEN parc_final > 500 THEN 1 ELSE 0 END) AS uas_parc_gt500",
    "FROM u GROUP BY ANIO ORDER BY ANIO"
  )
  corr08 <- DBI::dbGetQuery(con, sql_corr08)
  cat("\n--- CORR-08 (2023-2025, universo UAs F1-F5) ---\n")
  print(corr08, row.names = FALSE)

  # CORR-10: llaves distintas antes vs despues de normalizar UA (en F1-F3 todos modulos y en F1-F5 cultivos)
  sql_corr10 <- paste(
    "WITH f1f3 AS (",
    "  SELECT CAST(ANIO AS INTEGER) AS ANIO, CCDD, CCPP, CCDI,",
    "    CASE WHEN CAST(ANIO AS INTEGER) <= 2022 THEN CONGLOMERADO ELSE NSEGM END AS UPM,",
    "    CASE WHEN CAST(ANIO AS INTEGER) <= 2022 THEN NSELUA ELSE ID_PROD END AS ID_UA,",
    "    UA AS ua_raw,",
    "    CASE WHEN NULLIF(TRIM(UA), '') IS NULL THEN NULL",
    "         WHEN LTRIM(TRIM(UA), '0') = '' THEN '0'",
    "         ELSE LTRIM(TRIM(UA), '0') END AS ua_norm,",
    "    (TRY_CAST(ROUND(TRY_CAST(P204_TIPO AS DOUBLE)) AS BIGINT) IN (1, 2, 3)",
    "      AND ((CAST(ANIO AS INTEGER) = 2025 AND MODULO_ORIGEN = 'CAP200AB')",
    "           OR (CAST(ANIO AS INTEGER) BETWEEN 2015 AND 2024 AND P208 IS NOT NULL AND P212 IS NOT NULL))",
    "      AND (P220_1_CANT_1 IS NOT NULL OR P220_1_CANT_2 IS NOT NULL OR P220_1_VAL IS NOT NULL)) AS es_f1f5",
    "  FROM ena_raw",
    "  WHERE CAST(ANIO AS INTEGER) IN (2015,2016,2017,2018,2019,2021,2022,2023,2024,2025)",
    "    AND TRY_CAST(ROUND(TRY_CAST(RESFIN AS DOUBLE)) AS BIGINT) = 1",
    "    AND TRY_CAST(ROUND(TRY_CAST(CODIGO AS DOUBLE)) AS BIGINT) = 1",
    ")",
    "SELECT ANIO,",
    "  COUNT(*) AS filas_f1f3,",
    "  SUM(CASE WHEN ua_raw != ua_norm THEN 1 ELSE 0 END) AS filas_f1f3_ua_cambia,",
    "  COUNT(DISTINCT CONCAT_WS('|', CCDD, CCPP, CCDI, UPM, ID_UA, COALESCE(ua_raw, '<NULL>'))) AS llaves_f1f3_antes,",
    "  COUNT(DISTINCT CONCAT_WS('|', CCDD, CCPP, CCDI, UPM, ID_UA, COALESCE(ua_norm, '<NULL>'))) AS llaves_f1f3_despues,",
    "  COUNT(DISTINCT CONCAT_WS('|', CCDD, CCPP, CCDI, UPM, ID_UA, COALESCE(ua_raw, '<NULL>')))",
    "    - COUNT(DISTINCT CONCAT_WS('|', CCDD, CCPP, CCDI, UPM, ID_UA, COALESCE(ua_norm, '<NULL>'))) AS llaves_f1f3_colapsadas,",
    "  SUM(CASE WHEN es_f1f5 THEN 1 ELSE 0 END) AS filas_f1f5,",
    "  SUM(CASE WHEN es_f1f5 AND ua_raw != ua_norm THEN 1 ELSE 0 END) AS filas_f1f5_ua_cambia,",
    "  COUNT(DISTINCT CASE WHEN es_f1f5 THEN CONCAT_WS('|', CCDD, CCPP, CCDI, UPM, ID_UA, COALESCE(ua_raw, '<NULL>')) END) AS llaves_f1f5_antes,",
    "  COUNT(DISTINCT CASE WHEN es_f1f5 THEN CONCAT_WS('|', CCDD, CCPP, CCDI, UPM, ID_UA, COALESCE(ua_norm, '<NULL>')) END) AS llaves_f1f5_despues,",
    "  COUNT(DISTINCT CASE WHEN es_f1f5 THEN CONCAT_WS('|', CCDD, CCPP, CCDI, UPM, ID_UA, COALESCE(ua_raw, '<NULL>')) END)",
    "    - COUNT(DISTINCT CASE WHEN es_f1f5 THEN CONCAT_WS('|', CCDD, CCPP, CCDI, UPM, ID_UA, COALESCE(ua_norm, '<NULL>')) END) AS llaves_f1f5_colapsadas",
    "FROM f1f3 GROUP BY ANIO ORDER BY ANIO"
  )
  corr10 <- DBI::dbGetQuery(con, sql_corr10)
  cat("\n--- CORR-10 (2015-2025, llaves UA antes vs despues de normalizar UA) ---\n")
  print(corr10, row.names = FALSE)

  # Tambien revisar formatos de UA crudos en ena_raw (por si 10_ingesta.R ya normalizo UA)
  sql_fmt_ua <- paste(
    "SELECT CAST(ANIO AS INTEGER) AS ANIO,",
    "  SUM(CASE WHEN UA LIKE '0%' AND LENGTH(UA) > 1 THEN 1 ELSE 0 END) AS n_ua_cero_izq,",
    "  SUM(CASE WHEN UA != TRIM(UA) THEN 1 ELSE 0 END) AS n_ua_con_espacios,",
    "  MIN(LENGTH(UA)) AS min_len_ua, MAX(LENGTH(UA)) AS max_len_ua",
    "FROM ena_raw",
    "WHERE CAST(ANIO AS INTEGER) IN (2015,2016,2017,2018,2019,2021,2022,2023,2024,2025)",
    "GROUP BY 1 ORDER BY 1"
  )
  fmt_ua <- DBI::dbGetQuery(con, sql_fmt_ua)
  cat("\n--- Formato de UA en ena_raw (ya normalizada en 10_ingesta.R?) ---\n")
  print(fmt_ua, row.names = FALSE)

  list(corr08 = corr08, corr10 = corr10, fmt_ua = fmt_ua)
}

# --- Ejecucion principal -----------------------------------------------------
t0 <- proc.time()[["elapsed"]]
raiz <- obtener_raiz_proyecto()
dir_cache <- file.path(raiz, "diagnosticos", "cache")
ruta_pq_ua <- file.path(raiz, "data", "processed", "armonizado", "ua_armonizado.parquet")

res_a3 <- auditar_a3_ua_parquet(ruta_pq_ua, dir_cache)
guardar_v12(res_a3$numericas, "a3_numericas_por_anio")
guardar_v12(res_a3$categoricas, "a3_categoricas_frecuencias_por_anio")
guardar_v12(res_a3$dominios, "a3_dominios_y_na_estructurales")
guardar_v12(res_a3$na_estructurales, "a3_na_estructurales_por_anio")

con_ena <- abrir_ena_raw()
on.exit(cerrar_ena_raw(con_ena), add = TRUE)
res_a4 <- auditar_a4_corr08_corr10(con_ena, raiz)
guardar_v12(res_a4$corr08, "a4_corr08_p146_p145_2023_2025")
guardar_v12(res_a4$corr10, "a4_corr10_llaves_ua_por_anio")

cat(sprintf("\nCompletado 57_diag_43b2_a3_a4.R en %.1f s\n", proc.time()[["elapsed"]] - t0))
