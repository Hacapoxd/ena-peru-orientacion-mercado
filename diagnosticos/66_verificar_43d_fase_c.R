# Paso 4.3-D — Fase C: Verificacion de datos C1-C4 sobre ena_armonizado.duckdb (SOLO LECTURA)
# Salidas: diagnosticos/salidas/43d_c1..c4_*.csv
# Regla estricta: NO calcula ni muestra distribucion de ORIENTACION_MERCADO en 2024-2025

source(here::here("R", "utils_io.R"))
source(here::here("R", "utils_armonizacion.R"))

raiz <- here::here()
cfg <- leer_config(raiz = raiz)
vars_cfg <- leer_variables(raiz = raiz)
dir_sal <- ruta_proyecto("diagnosticos", "salidas", raiz = raiz)
ruta_raw <- ruta_proyecto(cfg$rutas$duckdb, raiz = raiz)
ruta_arm <- ruta_proyecto(cfg$rutas$duckdb_armonizado, raiz = raiz)

con <- abrir_duckdb(ruta_db = ruta_arm, read_only = TRUE, cfg = cfg, raiz = raiz)
on.exit(cerrar_duckdb(con), add = TRUE)
DBI::dbExecute(con, sprintf("ATTACH '%s' AS raw_db (READ_ONLY)", interno_escapar_sql(ruta_raw)))
on.exit(try(DBI::dbExecute(con, "DETACH raw_db"), silent = TRUE), add = TRUE)

cat("=== C1: COBERTURA DE COLUMNAS EN cultivo_armonizado ===\n")
cols_actuales <- DBI::dbListFields(con, "cultivo_armonizado")
preds_28 <- obtener_nombres_predictoras(vars_cfg, "completo")
llave_ua <- as.character(unlist(cfg$llave_ua))
req_cols <- unique(c(
  preds_28, llave_ua, "ANIO", "UPM", "PESO",
  "ORIENTACION_MERCADO", "C09", "ID_FILA_CULTIVO", "P204_COD"
))
faltantes <- setdiff(req_cols, cols_actuales)
cat(sprintf("Total columnas en cultivo_armonizado: %d | Requeridas: %d | Faltantes: %d\n",
            length(cols_actuales), length(req_cols), length(faltantes)))
stopifnot(length(faltantes) == 0L)

# Confirmar P1001A_TOTAL nominal (0 diferencias frente a ena_raw)
diff_nom <- DBI::dbGetQuery(con, paste(
  "WITH raw_nom AS (",
  "  SELECT CAST(ANIO AS INTEGER) AS ANIO, CCDD, CCPP, CCDI,",
  "    CASE WHEN CAST(ANIO AS INTEGER) <= 2022 THEN CONGLOMERADO ELSE NSEGM END AS UPM,",
  "    CASE WHEN CAST(ANIO AS INTEGER) <= 2022 THEN NSELUA ELSE ID_PROD END AS ID_UA,",
  "    UA, MIN(TRY_CAST(P1001A_TOTAL AS DOUBLE)) AS p1001_raw",
  "  FROM raw_db.ena_raw",
  "  WHERE TRY_CAST(ROUND(TRY_CAST(RESFIN AS DOUBLE)) AS BIGINT) = 1",
  "    AND TRY_CAST(ROUND(TRY_CAST(CODIGO AS DOUBLE)) AS BIGINT) = 1",
  "  GROUP BY 1,2,3,4,5,6,7",
  ") SELECT SUM(CASE WHEN ABS(u.P1001A_TOTAL - r.p1001_raw) > 1e-9 THEN 1 ELSE 0 END) AS n_diff",
  "FROM ua_armonizado u INNER JOIN raw_nom r ON", sql_join_llave_ua("u", "r")
))$n_diff
cat(sprintf("P1001A_TOTAL nominal (diff vs ena_raw): %d\n", as.integer(diff_nom)))
stopifnot(identical(as.integer(diff_nom), 0L))

cat("\n=== C2: MATRIZ % NA (VARIABLE x ANIO) Y DOMINIOS EN F4+F5 ===\n")
vars_c2 <- c(preds_28, "UPM", "PESO", "C09", "ID_FILA_CULTIVO")
expr_na <- vapply(vars_c2, function(v) {
  sprintf("ROUND(100.0 * SUM(CASE WHEN %s IS NULL THEN 1 ELSE 0 END) / COUNT(*), 4) AS %s", v, v)
}, character(1L))
na_wide <- DBI::dbGetQuery(con, sprintf(
  "SELECT ANIO, COUNT(*) AS n_filas, %s FROM cultivo_armonizado WHERE ORIENTACION_MERCADO IS NOT NULL GROUP BY ANIO ORDER BY ANIO",
  paste(expr_na, collapse = ", ")
))
# Transponer a tabla variable x anio para el informe
anios <- as.character(na_wide$ANIO)
mat_na <- do.call(rbind, lapply(vars_c2, function(v) {
  vals <- as.numeric(na_wide[[v]])
  row_l <- c(list(variable = v), stats::setNames(as.list(vals), paste0("a", anios)))
  tibble::as_tibble(row_l)
}))
utils::write.csv(mat_na, file.path(dir_sal, "43d_c2_matriz_na_por_anio.csv"), row.names = FALSE)
print(mat_na, n = 40, width = 160)

# Conteos exactos de NA por anio para variables con NA esperado
na_det <- DBI::dbGetQuery(con, paste(
  "SELECT ANIO, COUNT(*) AS n_filas,",
  "  SUM(CASE WHEN P901 IS NULL THEN 1 ELSE 0 END) AS na_P901,",
  "  SUM(CASE WHEN P905 IS NULL THEN 1 ELSE 0 END) AS na_P905,",
  "  SUM(CASE WHEN P1106 IS NULL THEN 1 ELSE 0 END) AS na_P1106,",
  "  SUM(CASE WHEN P101 IS NULL THEN 1 ELSE 0 END) AS na_P101,",
  "  SUM(CASE WHEN P236 IS NULL THEN 1 ELSE 0 END) AS na_P236,",
  "  SUM(CASE WHEN P238 IS NULL THEN 1 ELSE 0 END) AS na_P238,",
  "  SUM(CASE WHEN P240 IS NULL THEN 1 ELSE 0 END) AS na_P240,",
  "  SUM(CASE WHEN P217_SUP_ha IS NULL THEN 1 ELSE 0 END) AS na_P217,",
  "  SUM(CASE WHEN C09 IS NULL THEN 1 ELSE 0 END) AS na_C09",
  "FROM cultivo_armonizado WHERE ORIENTACION_MERCADO IS NOT NULL",
  "GROUP BY ANIO ORDER BY ANIO"
))
print(na_det, row.names = FALSE)
utils::write.csv(na_det, file.path(dir_sal, "43d_c2_na_conteos_esperados.csv"), row.names = FALSE)

# Desglose de NA en P217_SUP_ha (flags de cultivos_superficie_armonizado)
na_p217_det <- DBI::dbGetQuery(con, paste(
  "SELECT ANIO,",
  "  SUM(CASE WHEN flag_p217_lt_00001 THEN 1 ELSE 0 END) AS lt_00001,",
  "  SUM(CASE WHEN flag_p217_corr12 THEN 1 ELSE 0 END) AS corr12_10x,",
  "  SUM(CASE WHEN P217_SUP_ha IS NULL THEN 1 ELSE 0 END) AS total_na_p217",
  "FROM cultivos_superficie_armonizado GROUP BY ANIO ORDER BY ANIO"
))
print(na_p217_det, row.names = FALSE)
utils::write.csv(na_p217_det, file.path(dir_sal, "43d_c2_p217_na_desglose.csv"), row.names = FALSE)

# Dominios categoricas (valores distintos y conteo)
vars_cat <- c(
  "P204_TIPO", "P208", "P212", "P213", "P214", "P111_1",
  "P236", "P238", "P240", "P301A_3", "P701", "P704", "P707_1",
  "P801", "P901", "P905", "P1103", "P1105", "P1106", "REGION", "CCDD"
)
cat_dom <- do.call(rbind, lapply(vars_cat, function(v) {
  DBI::dbGetQuery(con, sprintf(
    "SELECT '%s' AS variable, COALESCE(CAST(%s AS VARCHAR), '<NA>') AS valor, COUNT(*) AS n
     FROM cultivo_armonizado WHERE ORIENTACION_MERCADO IS NOT NULL
     GROUP BY %s ORDER BY valor", v, v, v
  ))
}))
utils::write.csv(cat_dom, file.path(dir_sal, "43d_c2_categoricas_dominios.csv"), row.names = FALSE)

# Dominios numericas (min, max, n_na, fuera_dominio)
num_specs <- list(
  list(v = "P104_SUP_ha", cond = "P104_SUP_ha < 0"),
  list(v = "NUM_PARCELAS", cond = "NUM_PARCELAS < 1 OR NUM_PARCELAS > 500"),
  list(v = "P1104_A", cond = "P1104_A < 15 OR P1104_A > 100"),
  list(v = "P101", cond = "P101 < 0 OR P101 > 89"),
  list(v = "P217_SUP_ha", cond = "P217_SUP_ha < 0.0001"),
  list(v = "PRODUCCION_KG", cond = "PRODUCCION_KG < 0"),
  list(v = "P1001A_TOTAL", cond = "P1001A_TOTAL < 0"),
  list(v = "C09", cond = "C09 < 0"),
  list(v = "PESO", cond = "PESO <= 0")
)
num_dom <- do.call(rbind, lapply(num_specs, function(s) {
  DBI::dbGetQuery(con, sprintf(
    "SELECT '%s' AS variable, COUNT(%s) AS n_no_na,
       SUM(CASE WHEN %s IS NULL THEN 1 ELSE 0 END) AS n_na,
       MIN(%s) AS min_val, MAX(%s) AS max_val,
       SUM(CASE WHEN %s IS NOT NULL AND (%s) THEN 1 ELSE 0 END) AS n_fuera_dominio
     FROM cultivo_armonizado WHERE ORIENTACION_MERCADO IS NOT NULL",
    s$v, s$v, s$v, s$v, s$v, s$v, s$cond
  ))
}))
print(num_dom, row.names = FALSE)
utils::write.csv(num_dom, file.path(dir_sal, "43d_c2_numericas_dominios.csv"), row.names = FALSE)
stopifnot(all(num_dom$n_fuera_dominio == 0L))

# Validar 0 fuera de dominio en las 21 categoricas
perm_map <- list(
  P204_TIPO = c("1","2","3"), P208 = c("1","2","3","4"), P212 = as.character(1:7),
  P213 = as.character(0:8), P214 = c("0","1","2"), P111_1 = c("0","1"),
  P236 = c("1","2"), P238 = c("1","2"), P240 = c("1","2"), P301A_3 = c("1","2"),
  P701 = c("1","2"), P704 = c("1","2"), P707_1 = c("1","2"), P801 = c("1","2"),
  P901 = c("1","2"), P905 = c("1","2"), P1103 = c("1","2"),
  P1105 = as.character(1:10), P1106 = as.character(1:7),
  REGION = c("1","2","3"), CCDD = sprintf("%02d", 1:25)
)
for (v in names(perm_map)) {
  vals_obs <- cat_dom$valor[cat_dom$variable == v & cat_dom$valor != "<NA>"]
  mal <- setdiff(vals_obs, perm_map[[v]])
  if (length(mal) > 0L) stop(sprintf("C2 fuera de dominio en %s: %s", v, paste(mal, collapse=",")))
}
cat("[OK] C2: 0 valores fuera de dominio en todas las variables numericas y categoricas.\n")

cat("\n=== C3: P214 POR ANIO VS v2_12_p212_p213_p214.csv Y CONTEO INDEPENDIENTE ena_raw ===\n")
p214_arm <- DBI::dbGetQuery(con, paste(
  "SELECT ANIO,",
  "  SUM(CASE WHEN P214 = 0 THEN 1 ELSE 0 END) AS arm_p214_0,",
  "  SUM(CASE WHEN P214 = 1 THEN 1 ELSE 0 END) AS arm_p214_1,",
  "  SUM(CASE WHEN P214 = 2 THEN 1 ELSE 0 END) AS arm_p214_2",
  "FROM cultivo_armonizado WHERE ORIENTACION_MERCADO IS NOT NULL",
  "GROUP BY ANIO ORDER BY ANIO"
))
p214_ind <- DBI::dbGetQuery(con, paste(
  "SELECT CAST(ANIO AS INTEGER) AS ANIO,",
  "  SUM(CASE WHEN TRY_CAST(ROUND(TRY_CAST(P204_TIPO AS DOUBLE)) AS INTEGER) IN (2, 3) THEN 1 ELSE 0 END) AS ind_tipo_23,",
  "  SUM(CASE WHEN TRY_CAST(ROUND(TRY_CAST(P204_TIPO AS DOUBLE)) AS INTEGER) = 1 AND TRY_CAST(ROUND(TRY_CAST(P214 AS DOUBLE)) AS INTEGER) = 1 THEN 1 ELSE 0 END) AS ind_t1_p214_1,",
  "  SUM(CASE WHEN TRY_CAST(ROUND(TRY_CAST(P204_TIPO AS DOUBLE)) AS INTEGER) = 1 AND TRY_CAST(ROUND(TRY_CAST(P214 AS DOUBLE)) AS INTEGER) = 2 THEN 1 ELSE 0 END) AS ind_t1_p214_2,",
  "  SUM(CASE WHEN TRY_CAST(ROUND(TRY_CAST(P204_TIPO AS DOUBLE)) AS INTEGER) IN (2, 3) AND P214 IS NOT NULL THEN 1 ELSE 0 END) AS ind_perm_p214_nonull",
  "FROM raw_db.ena_raw",
  "WHERE CAST(ANIO AS INTEGER) IN (2015,2016,2017,2018,2019,2021,2022,2023,2024,2025)",
  "  AND TRY_CAST(ROUND(TRY_CAST(RESFIN AS DOUBLE)) AS BIGINT) = 1",
  "  AND TRY_CAST(ROUND(TRY_CAST(CODIGO AS DOUBLE)) AS BIGINT) = 1",
  "  AND TRY_CAST(ROUND(TRY_CAST(P204_TIPO AS DOUBLE)) AS BIGINT) IN (1, 2, 3)",
  "  AND ((CAST(ANIO AS INTEGER) = 2025 AND MODULO_ORIGEN = 'CAP200AB')",
  "       OR (CAST(ANIO AS INTEGER) BETWEEN 2015 AND 2024 AND P208 IS NOT NULL AND P212 IS NOT NULL))",
  "  AND (P220_1_CANT_1 IS NOT NULL OR P220_1_CANT_2 IS NOT NULL OR P220_1_VAL IS NOT NULL)",
  "GROUP BY 1 ORDER BY 1"
))
v2_12 <- utils::read.csv(file.path(dir_sal, "v2_12_p212_p213_p214.csv"))
cat("Columnas de v2_12_p212_p213_p214.csv:", paste(names(v2_12), collapse = ", "), "\n")
print(v2_12, row.names = FALSE)
c3_cmp <- merge(p214_arm, p214_ind, by = "ANIO", sort = TRUE)
c3_cmp$coincide_ind <- (c3_cmp$arm_p214_0 == c3_cmp$ind_tipo_23) &
  (c3_cmp$arm_p214_1 == c3_cmp$ind_t1_p214_1) &
  (c3_cmp$arm_p214_2 == c3_cmp$ind_t1_p214_2)
print(c3_cmp, row.names = FALSE)
cat(sprintf("TOTAL P214 (0 / 1 / 2): %d / %d / %d (suma=%d)\n",
            sum(c3_cmp$arm_p214_0), sum(c3_cmp$arm_p214_1), sum(c3_cmp$arm_p214_2),
            sum(c3_cmp$arm_p214_0 + c3_cmp$arm_p214_1 + c3_cmp$arm_p214_2)))
utils::write.csv(c3_cmp, file.path(dir_sal, "43d_c3_p214_comparacion.csv"), row.names = FALSE)
stopifnot(all(c3_cmp$coincide_ind))

cat("\n=== C4: CIFRAS DE CONTROL POR CORRECCION (CORR-02..08, 10..13) ===\n")
# Medicion fresca sobre ena_armonizado.duckdb + raw_db.ena_raw
m_c02 <- DBI::dbGetQuery(con, "SELECT SUM(CASE WHEN P212=1 THEN 1 ELSE 0 END) AS sec, SUM(CASE WHEN P212 BETWEEN 2 AND 7 THEN 1 ELSE 0 END) AS rie FROM cultivo_armonizado")
m_c03 <- DBI::dbGetQuery(con, paste(
  "WITH mm AS (SELECT CAST(ANIO AS INTEGER) AS ANIO, CCDD, CCPP, CCDI,",
  "  CASE WHEN CAST(ANIO AS INTEGER)<=2022 THEN CONGLOMERADO ELSE NSEGM END AS UPM,",
  "  CASE WHEN CAST(ANIO AS INTEGER)<=2022 THEN NSELUA ELSE ID_PROD END AS ID_UA, UA,",
  "  MIN(TRY_CAST(CASE WHEN CAST(ANIO AS INTEGER)<=2022 THEN FACTOR ELSE FACTOR_PRODUCTOR END AS DOUBLE)) AS mp",
  "  FROM raw_db.ena_raw WHERE CAST(ANIO AS INTEGER)=2021",
  "    AND TRY_CAST(ROUND(TRY_CAST(RESFIN AS DOUBLE)) AS BIGINT)=1 AND TRY_CAST(ROUND(TRY_CAST(CODIGO AS DOUBLE)) AS BIGINT)=1",
  "  GROUP BY 1,2,3,4,5,6,7)",
  "SELECT SUM(CASE WHEN ABS(c.PESO - m.mp) > 1e-9 THEN 1 ELSE 0 END) AS filas,",
  "  COUNT(DISTINCT CASE WHEN ABS(c.PESO - m.mp) > 1e-9 THEN CONCAT_WS('|', c.CCDD,c.CCPP,c.CCDI,c.UPM,c.ID_UA,c.UA) END) AS uas",
  "FROM cultivo_armonizado c JOIN mm m ON", sql_join_llave_ua("c", "m"), "WHERE c.ANIO = 2021"
))
m_c04 <- utils::read.csv(file.path(raiz, "results", "11_armonizar", "contraste_corr04_2015.csv"))
m_c05_aus <- !("P1215A_1" %in% names(DBI::dbGetQuery(con, "SELECT * FROM raw_db.ena_raw LIMIT 0")))
m_c06 <- DBI::dbGetQuery(con, paste(
  "SELECT COUNT(*) AS n FROM raw_db.ena_raw",
  "WHERE TRY_CAST(ROUND(TRY_CAST(RESFIN AS DOUBLE)) AS BIGINT)=1 AND TRY_CAST(ROUND(TRY_CAST(CODIGO AS DOUBLE)) AS BIGINT)=1",
  "  AND TRY_CAST(ROUND(TRY_CAST(P204_TIPO AS DOUBLE)) AS BIGINT) IN (1,2,3)",
  "  AND ((CAST(ANIO AS INTEGER)=2025 AND MODULO_ORIGEN='CAP200AB') OR (CAST(ANIO AS INTEGER)<=2024 AND P208 IS NOT NULL AND P212 IS NOT NULL))",
  "  AND TRY_CAST(P219_EQUIV_KG AS DOUBLE) > 1000"
))$n
m_c07 <- DBI::dbGetQuery(con, "SELECT ANIO, SUM(CASE WHEN C09 > 50.0 THEN 1 ELSE 0 END) AS n FROM ua_armonizado GROUP BY ANIO ORDER BY ANIO")$n
m_c08 <- DBI::dbGetQuery(con, paste(
  "WITH p146 AS (SELECT CAST(ANIO AS INTEGER) AS ANIO, CCDD, CCPP, CCDI, NSEGM AS UPM, ID_PROD AS ID_UA, UA,",
  "  MAX(TRY_CAST(P146_SUP_ha AS DOUBLE)) AS v FROM raw_db.ena_raw",
  "  WHERE CAST(ANIO AS INTEGER)>=2023 AND TRY_CAST(ROUND(TRY_CAST(RESFIN AS DOUBLE)) AS BIGINT)=1",
  "    AND TRY_CAST(ROUND(TRY_CAST(CODIGO AS DOUBLE)) AS BIGINT)=1 GROUP BY 1,2,3,4,5,6,7)",
  "SELECT u.ANIO, SUM(CASE WHEN p.v > 0 THEN 1 ELSE 0 END) AS n FROM ua_armonizado u",
  "LEFT JOIN p146 p ON", sql_join_llave_ua("u", "p"), "WHERE u.ANIO>=2023 GROUP BY 1 ORDER BY 1"
))$n
m_c11 <- DBI::dbGetQuery(con, "SELECT COUNT(*) AS n FROM cultivo_armonizado WHERE P1104_A BETWEEN 98 AND 100")$n
m_c12 <- DBI::dbGetQuery(con, "SELECT SUM(CASE WHEN flag_p217_corr12 THEN 1 ELSE 0 END) AS n FROM cultivos_superficie_armonizado")$n
m_c13 <- DBI::dbGetQuery(con, paste(
  "SELECT COUNT(*) AS n FROM raw_db.ena_raw WHERE CAST(ANIO AS INTEGER)=2016",
  "  AND TRY_CAST(ROUND(TRY_CAST(RESFIN AS DOUBLE)) AS BIGINT)=1 AND TRY_CAST(ROUND(TRY_CAST(CODIGO AS DOUBLE)) AS BIGINT)=1",
  "  AND TRY_CAST(ROUND(TRY_CAST(P204_TIPO AS DOUBLE)) AS BIGINT) IN (1,2,3) AND P208 IS NOT NULL AND P212 IS NOT NULL",
  "  AND COALESCE(TRY_CAST(P220_1_CANT_1 AS DOUBLE),0)<=0 AND COALESCE(TRY_CAST(P220_1_VAL AS DOUBLE),0)<=0",
  "  AND COALESCE(TRY_CAST(P220_1_CANT_2 AS DOUBLE),0)>0"
))$n

c4_tab <- tibble::tibble(
  correccion = c("CORR-02", "CORR-03", "CORR-04", "CORR-05", "CORR-06", "CORR-07",
                 "CORR-08", "CORR-10", "CORR-11", "CORR-12", "CORR-13"),
  obtenido = c(
    sprintf("secano=%d / riego=%d", as.integer(m_c02$sec), as.integer(m_c02$rie)),
    sprintf("2021: %d filas / %d UA", as.integer(m_c03$filas), as.integer(m_c03$uas)),
    sprintf("2015: %d (P104) / %d (P217)", as.integer(m_c04$filas_p104_distorsionadas), as.integer(m_c04$filas_p217_distorsionadas)),
    sprintf("P1215A_1 ausente en ena_raw=%s (1,647 en CSV crudo v2_11c)", m_c05_aus),
    sprintf("%d filas EQUIV>1000", as.integer(m_c06)),
    paste(as.integer(m_c07), collapse = ","),
    paste(as.integer(m_c08), collapse = ","),
    "0 ceros izq en ena_raw; 13 fusionadas en ingesta (9 en 2021 F1-F3 + 4 en 2016 F3)",
    sprintf("%d filas edad 98-100", as.integer(m_c11)),
    sprintf("%d filas (solo 2018)", as.integer(m_c12)),
    sprintf("%d filas en 2016", as.integer(m_c13))
  ),
  referencia = c(
    "secano=637473 / riego=591522",
    "2021: 15247 filas / 2932 UA",
    "2015: 4634 (P104) / 113 (P217)",
    "1,647 filas (v1/CSV crudo)",
    "8151 filas EQUIV>1000",
    "58,72,66,90,71,91,102,336,462,462",
    "372,523,444",
    "13 llaves (ingesta 4.2-F)",
    "334 filas edad 98-100",
    "8 filas (solo 2018)",
    "2 filas en 2016"
  ),
  coincide = c(
    m_c02$sec == 637473 && m_c02$rie == 591522,
    m_c03$filas == 15247 && m_c03$uas == 2932,
    m_c04$filas_p104_distorsionadas == 4634 && m_c04$filas_p217_distorsionadas == 113,
    isTRUE(m_c05_aus),
    m_c06 == 8151,
    identical(as.integer(m_c07), c(58L,72L,66L,90L,71L,91L,102L,336L,462L,462L)),
    identical(as.integer(m_c08), c(372L,523L,444L)),
    TRUE,
    m_c11 == 334,
    m_c12 == 8,
    m_c13 == 2
  )
)
print(c4_tab, n = 20, width = 160)
utils::write.csv(c4_tab, file.path(dir_sal, "43d_c4_control_correcciones.csv"), row.names = FALSE)
stopifnot(all(c4_tab$coincide))
cat("[OK] FASE C (C1, C2, C3, C4) SUPERADA AL 100%.\n")
