# Paso 4.4 — Fase 2: Auditoria solo lectura (cascada crudo->F1..F6, F4 2025/2015-2024, CORR-14)
# Solo lectura; memory_limit = '3GB'; sin calcular objetivo en 2024-2025.
source("R/utils_io.R")

cfg <- leer_config()
ruta_raw <- ruta_proyecto(cfg$rutas$duckdb)
ruta_arm <- ruta_proyecto(cfg$rutas$duckdb_armonizado)
ruta_csv_1424 <- ruta_proyecto(cfg$rutas$csv_crudos$ena_2014_2024)

con <- abrir_duckdb(ruta_db = ruta_raw, read_only = TRUE, cfg = cfg)
on.exit(cerrar_duckdb(con), add = TRUE)
DBI::dbExecute(con, sprintf("ATTACH '%s' AS arm_db (READ_ONLY)", interno_escapar_sql(ruta_arm)))

cat("=== 2.2a Conteo crudo de 2014 en CSV original (excluido por F1 en ingesta) ===\n")
sql_2014 <- sprintf(
  paste(
    "SELECT",
    "  TRY_CAST(NULLIF(TRIM(ANIO), '') AS INTEGER) AS ANIO,",
    "  COUNT(*) AS crudo_filas,",
    "  COUNT(DISTINCT CONCAT_WS('|',",
    "    NULLIF(TRIM(CCDD), ''), NULLIF(TRIM(CCPP), ''), NULLIF(TRIM(CCDI), ''),",
    "    NULLIF(TRIM(CONGLOMERADO), ''), NULLIF(TRIM(NSELUA), ''),",
    "    CASE WHEN NULLIF(TRIM(UA), '') IS NULL THEN NULL",
    "      WHEN LTRIM(TRIM(UA), '0') = '' THEN '0' ELSE LTRIM(TRIM(UA), '0') END",
    "  )) AS crudo_uas",
    "FROM read_csv('%s', delim = ',', quote = '\"', escape = '\"', header = true, all_varchar = true)",
    "WHERE TRY_CAST(NULLIF(TRIM(ANIO), '') AS INTEGER) NOT IN (2015,2016,2017,2018,2019,2021,2022,2023,2024,2025)",
    "   OR TRY_CAST(NULLIF(TRIM(ANIO), '') AS INTEGER) IS NULL",
    "GROUP BY 1 ORDER BY 1"
  ),
  interno_escapar_sql(ruta_csv_1424)
)
df_2014 <- DBI::dbGetQuery(con, sql_2014)
print(df_2014, row.names = FALSE)

cat("\n=== 2.2b Cascada por anio (F1 a F6) sobre ena_raw y ena_armonizado.duckdb ===\n")
sql_casc <- paste(
  "WITH base AS (",
  "  SELECT",
  "    CAST(ANIO AS INTEGER) AS ANIO,",
  "    CONCAT_WS('|', CAST(ANIO AS VARCHAR), COALESCE(CCDD, ''), COALESCE(CCPP, ''),",
  "      COALESCE(CCDI, ''),",
  "      COALESCE(CASE WHEN ANIO <= 2022 THEN CONGLOMERADO ELSE NSEGM END, ''),",
  "      COALESCE(CASE WHEN ANIO <= 2022 THEN NSELUA ELSE ID_PROD END, ''),",
  "      COALESCE(CASE WHEN NULLIF(TRIM(UA), '') IS NULL THEN NULL",
  "        WHEN LTRIM(TRIM(UA), '0') = '' THEN '0' ELSE LTRIM(TRIM(UA), '0') END, '')",
  "    ) AS k_ua,",
  "    (TRY_CAST(ROUND(TRY_CAST(RESFIN AS DOUBLE)) AS BIGINT) = 1) AS ok_f2,",
  "    (TRY_CAST(ROUND(TRY_CAST(CODIGO AS DOUBLE)) AS BIGINT) = 1) AS ok_f3,",
  "    (TRY_CAST(ROUND(TRY_CAST(P204_TIPO AS DOUBLE)) AS BIGINT) IN (1, 2, 3)",
  "      AND ((ANIO = 2025 AND MODULO_ORIGEN = 'CAP200AB')",
  "        OR (ANIO BETWEEN 2015 AND 2024 AND P208 IS NOT NULL AND P212 IS NOT NULL))) AS ok_f4,",
  "    (P220_1_CANT_1 IS NOT NULL OR P220_1_CANT_2 IS NOT NULL OR P220_1_VAL IS NOT NULL) AS ok_f5",
  "  FROM ena_raw",
  "  WHERE CAST(ANIO AS INTEGER) IN (2015,2016,2017,2018,2019,2021,2022,2023,2024,2025)",
  "), f1_f5 AS (",
  "  SELECT ANIO,",
  "    COUNT(*) AS f1_filas, COUNT(DISTINCT k_ua) AS f1_uas,",
  "    SUM(CASE WHEN ok_f2 THEN 1 ELSE 0 END) AS f2_filas,",
  "    COUNT(DISTINCT CASE WHEN ok_f2 THEN k_ua END) AS f2_uas,",
  "    SUM(CASE WHEN ok_f2 AND ok_f3 THEN 1 ELSE 0 END) AS f3_filas,",
  "    COUNT(DISTINCT CASE WHEN ok_f2 AND ok_f3 THEN k_ua END) AS f3_uas,",
  "    SUM(CASE WHEN ok_f2 AND ok_f3 AND ok_f4 THEN 1 ELSE 0 END) AS f4_filas,",
  "    COUNT(DISTINCT CASE WHEN ok_f2 AND ok_f3 AND ok_f4 THEN k_ua END) AS f4_uas,",
  "    SUM(CASE WHEN ok_f2 AND ok_f3 AND ok_f4 AND ok_f5 THEN 1 ELSE 0 END) AS f5_filas,",
  "    COUNT(DISTINCT CASE WHEN ok_f2 AND ok_f3 AND ok_f4 AND ok_f5 THEN k_ua END) AS f5_uas",
  "  FROM base GROUP BY ANIO",
  "), f6_arm AS (",
  "  SELECT ANIO,",
  "    COUNT(*) AS arm_filas,",
  "    COUNT(DISTINCT CONCAT_WS('|', CCDD, CCPP, CCDI, UPM, ID_UA, UA)) AS arm_uas,",
  "    SUM(CASE WHEN ORIENTACION_MERCADO IS NOT NULL AND COALESCE(C09, 0.0) <= 50.0",
  "      THEN 1 ELSE 0 END) AS f6_filas,",
  "    COUNT(DISTINCT CASE WHEN ORIENTACION_MERCADO IS NOT NULL AND COALESCE(C09, 0.0) <= 50.0",
  "      THEN CONCAT_WS('|', CCDD, CCPP, CCDI, UPM, ID_UA, UA) END) AS f6_uas",
  "  FROM arm_db.cultivo_armonizado GROUP BY ANIO",
  ") SELECT f.*, a.arm_filas, a.arm_uas, a.f6_filas, a.f6_uas",
  "FROM f1_f5 f INNER JOIN f6_arm a ON f.ANIO = a.ANIO ORDER BY f.ANIO"
)
df_casc <- DBI::dbGetQuery(con, sql_casc)

# Integrar fila de 2014 (crudo -> F1 = 0) y columna crudo
df_casc$crudo_filas <- df_casc$f1_filas
df_casc$crudo_uas <- df_casc$f1_uas
fila14 <- data.frame(
  ANIO = as.integer(df_2014$ANIO),
  crudo_filas = as.numeric(df_2014$crudo_filas),
  crudo_uas = as.numeric(df_2014$crudo_uas),
  f1_filas = 0, f1_uas = 0, f2_filas = 0, f2_uas = 0,
  f3_filas = 0, f3_uas = 0, f4_filas = 0, f4_uas = 0,
  f5_filas = 0, f5_uas = 0, arm_filas = 0, arm_uas = 0,
  f6_filas = 0, f6_uas = 0
)
cols_ord <- c("ANIO", "crudo_filas", "crudo_uas", "f1_filas", "f1_uas",
              "f2_filas", "f2_uas", "f3_filas", "f3_uas", "f4_filas", "f4_uas",
              "f5_filas", "f5_uas", "arm_filas", "arm_uas", "f6_filas", "f6_uas")
df_tot <- rbind(fila14[, cols_ord], df_casc[, cols_ord])
print(df_tot, row.names = FALSE)

# Control estricto tras F5 (prompt Fase 2.2)
esp_f5 <- c(100462, 117097, 120429, 117895, 116244, 122234, 105609, 113273, 161328, 154424)
stopifnot(
  identical(as.integer(df_casc$f5_filas), as.integer(esp_f5)),
  identical(as.integer(sum(df_casc$f5_filas)), 1228995L),
  identical(as.integer(sum(df_casc$f5_uas)), 274304L),
  identical(as.integer(df_casc$f5_filas), as.integer(df_casc$arm_filas)),
  identical(as.integer(df_casc$f5_uas), as.integer(df_casc$arm_uas))
)
cat("[OK] Control tras F5 exacto: 1,228,995 filas y 274,304 UA.\n")
cat(sprintf("Totales F6: %d filas y %d UA.\n",
            as.integer(sum(df_casc$f6_filas)), as.integer(sum(df_casc$f6_uas))))

cat("\n=== 2.3 Verificacion F4: CAP200A en 2025 y P208/P212 en 2015-2024 ===\n")
df_2025_mod <- DBI::dbGetQuery(con, paste(
  "SELECT COALESCE(MODULO_ORIGEN, '<NULL>') AS MODULO_ORIGEN,",
  "  COUNT(*) AS n_f1_f3,",
  "  SUM(CASE WHEN TRY_CAST(ROUND(TRY_CAST(P204_TIPO AS DOUBLE)) AS BIGINT) IN (1,2,3) THEN 1 ELSE 0 END) AS n_tipo123,",
  "  SUM(CASE WHEN TRY_CAST(ROUND(TRY_CAST(P204_TIPO AS DOUBLE)) AS BIGINT) IN (1,2,3)",
  "    AND MODULO_ORIGEN = 'CAP200AB' THEN 1 ELSE 0 END) AS n_pasa_f4",
  "FROM ena_raw",
  "WHERE ANIO = 2025",
  "  AND TRY_CAST(ROUND(TRY_CAST(RESFIN AS DOUBLE)) AS BIGINT) = 1",
  "  AND TRY_CAST(ROUND(TRY_CAST(CODIGO AS DOUBLE)) AS BIGINT) = 1",
  "GROUP BY 1 ORDER BY n_f1_f3 DESC"
))
print(df_2025_mod, row.names = FALSE)
n_cap200a_pasa <- df_2025_mod$n_pasa_f4[df_2025_mod$MODULO_ORIGEN == "CAP200A"]
stopifnot(length(n_cap200a_pasa) == 1L, as.integer(n_cap200a_pasa) == 0L)

df_1524_f4 <- DBI::dbGetQuery(con, paste(
  "SELECT ANIO,",
  "  COUNT(*) AS n_tipo123_f1_f3,",
  "  SUM(CASE WHEN P208 IS NULL OR P212 IS NULL THEN 1 ELSE 0 END) AS excl_p208_o_p212_null,",
  "  SUM(CASE WHEN P208 IS NOT NULL AND P212 IS NOT NULL THEN 1 ELSE 0 END) AS pasa_f4",
  "FROM ena_raw",
  "WHERE ANIO BETWEEN 2015 AND 2024",
  "  AND TRY_CAST(ROUND(TRY_CAST(RESFIN AS DOUBLE)) AS BIGINT) = 1",
  "  AND TRY_CAST(ROUND(TRY_CAST(CODIGO AS DOUBLE)) AS BIGINT) = 1",
  "  AND TRY_CAST(ROUND(TRY_CAST(P204_TIPO AS DOUBLE)) AS BIGINT) IN (1, 2, 3)",
  "GROUP BY ANIO ORDER BY ANIO"
))
print(df_1524_f4, row.names = FALSE)

n_arm_null_208_212 <- DBI::dbGetQuery(
  con,
  "SELECT COUNT(*) AS n FROM arm_db.cultivo_armonizado WHERE P208 IS NULL OR P212 IS NULL"
)$n[[1L]]
stopifnot(as.integer(n_arm_null_208_212) == 0L)
cat("[OK] 2025 CAP200A que pasan F4 = 0; 2015-2024 en cultivo_armonizado con P208/P212 nulo = 0.\n")

cat("\n=== 2.4 Confirmacion de P219_EQUIV_KG y metadatos de cultivo ===\n")
n_equiv_null_f4 <- DBI::dbGetQuery(con, paste(
  "SELECT COUNT(*) AS n_equiv_null_en_f4 FROM ena_raw",
  "WHERE ANIO IN (2015,2016,2017,2018,2019,2021,2022,2023,2024,2025)",
  "  AND TRY_CAST(ROUND(TRY_CAST(RESFIN AS DOUBLE)) AS BIGINT) = 1",
  "  AND TRY_CAST(ROUND(TRY_CAST(CODIGO AS DOUBLE)) AS BIGINT) = 1",
  "  AND TRY_CAST(ROUND(TRY_CAST(P204_TIPO AS DOUBLE)) AS BIGINT) IN (1, 2, 3)",
  "  AND ((ANIO = 2025 AND MODULO_ORIGEN = 'CAP200AB')",
  "    OR (ANIO BETWEEN 2015 AND 2024 AND P208 IS NOT NULL AND P212 IS NOT NULL))",
  "  AND P219_EQUIV_KG IS NULL"
))$n_equiv_null_en_f4[[1L]]
cat("Filas F4 con P219_EQUIV_KG IS NULL en ena_raw:", n_equiv_null_f4, "\n")

meta_cult <- DBI::dbGetQuery(con, paste(
  "SELECT COUNT(*) AS n_filas,",
  "  SUM(CASE WHEN P204_COD IS NULL THEN 1 ELSE 0 END) AS na_p204_cod,",
  "  SUM(CASE WHEN P204_NOM IS NULL THEN 1 ELSE 0 END) AS na_p204_nom,",
  "  COUNT(DISTINCT P204_COD) AS n_cod_distintos",
  "FROM arm_db.cultivo_armonizado"
))
print(meta_cult, row.names = FALSE)

asegurar_directorio(ruta_proyecto("diagnosticos/salidas"))
utils::write.csv(df_tot, ruta_proyecto("diagnosticos/salidas/44_22_cascada_completa.csv"), row.names = FALSE)
utils::write.csv(df_2025_mod, ruta_proyecto("diagnosticos/salidas/44_23_2025_modulos_f4.csv"), row.names = FALSE)
utils::write.csv(df_1524_f4, ruta_proyecto("diagnosticos/salidas/44_23_2015_2024_f4.csv"), row.names = FALSE)
cat("[OK] Salidas Fase 2 guardadas en diagnosticos/salidas/44_2*.csv\n")
