# ==============================================================================
# PROYECTO: Ciencia de Datos - Encuesta Nacional Agropecuaria (ENA 2015-2025)
# SCRIPT:   02_construir_variables_y_consolidar.R
# OBJETIVO: Construir la matriz analitica limpia sin fuga de datos, 100%
#           determinista (sin ANY_VALUE), con PRODUCCION_KG real calculada de
#           P219_CANT_1/2 * P219_EQUIV_KG, deflactacion monetaria IPC Peru
#           (base 2021 = 100), correccion de inconsistencias fisicas (P101,
#           P217_SUP_ha < 1 m2, Cap. 1100 en Empresas), exclusion documentada
#           de P212/P213 y auditoria forense sobre las 29 variables del estudio.
# ==============================================================================

library(DBI)
library(duckdb)

ejecutar_02_ingenieria_variables <- function(
  ruta_db       = RUTAS_PROYECTO$duckdb,
  ruta_parquet  = RUTAS_PROYECTO$parquet_modelo,
  ruta_dic_mod  = RUTAS_PROYECTO$diccionario_modelo,
  ruta_aud_cols = file.path(RUTAS_PROYECTO$dir_exploracion, "auditoria_nulos_2015_2025.csv"),
  ruta_aud_anio = file.path(RUTAS_PROYECTO$dir_exploracion, "auditoria_anual_2015_2025.csv"),
  ruta_aud_filt = file.path(RUTAS_PROYECTO$dir_exploracion, "auditoria_filtros_y_formulas_02.csv"),
  ruta_aud_cal  = file.path(RUTAS_PROYECTO$dir_exploracion, "auditoria_calidad_29vars.csv")
) {
  ruta_db <- resolver_ruta(ruta_db, "db")

  if (!file.exists(ruta_db)) {
    stop(sprintf("No se encontro '%s'. Ejecuta primero el script 01.", ruta_db))
  }

  for (p in c(ruta_parquet, ruta_dic_mod, ruta_aud_cols, ruta_aud_anio, ruta_aud_filt, ruta_aud_cal)) {
    dir.create(dirname(p), showWarnings = FALSE, recursive = TRUE)
  }

  tmp_duckdb <- file.path(tempdir(), "ena_tmp_duckdb_02")
  dir.create(tmp_duckdb, showWarnings = FALSE, recursive = TRUE)
  on.exit(unlink(tmp_duckdb, recursive = TRUE), add = TRUE)

  con <- DBI::dbConnect(duckdb::duckdb(), dbdir = ":memory:")
  on.exit(try(DBI::dbDisconnect(con, shutdown = TRUE), silent = TRUE), add = TRUE, after = FALSE)
  on.exit(gc(verbose = FALSE), add = TRUE, after = TRUE)

  DBI::dbExecute(con, "PRAGMA threads=1;")
  DBI::dbExecute(con, "PRAGMA memory_limit='3GB';")
  DBI::dbExecute(
    con,
    sprintf("PRAGMA temp_directory='%s';", normalizePath(tmp_duckdb, winslash = "/", mustWork = FALSE))
  )

  ruta_db_norm <- gsub("'", "''", normalizePath(ruta_db, winslash = "/", mustWork = TRUE))
  DBI::dbExecute(con, sprintf("ATTACH '%s' AS src (READ_ONLY);", ruta_db_norm))
  DBI::dbExecute(con, "CREATE TEMP VIEW ena_2015_2025 AS SELECT * FROM src.ena_2015_2025;")
  DBI::dbExecute(con, "CREATE OR REPLACE MACRO num(x) AS TRY_CAST(NULLIF(TRIM(CAST(x AS VARCHAR)), '') AS DOUBLE);")

  # Registrar tabla de IPC Peru (2015-2025, base 2021 = 100) desde 00_config_y_utils.R
  df_ipc <- data.frame(
    ANIO = as.integer(names(IPC_PERU_2015_2025)),
    IPC  = as.numeric(unname(IPC_PERU_2015_2025)),
    stringsAsFactors = FALSE
  )
  ipc_base_2021 <- unname(IPC_PERU_2015_2025[["2021"]])
  DBI::dbWriteTable(con, "tmp_ipc", df_ipc, temporary = TRUE, overwrite = TRUE)

  # Verificar si ESTRATO existe en la fuente DuckDB (01) para preservarlo como metadato
  cols_src <- DBI::dbListFields(con, "ena_2015_2025")
  expr_estrato_sql <- if ("ESTRATO" %in% cols_src) {
    "MIN(NULLIF(TRIM(CAST(ESTRATO AS VARCHAR)), '')) AS ESTRATO"
  } else {
    "CAST(NULL AS VARCHAR) AS ESTRATO"
  }

  t0 <- Sys.time()
  cat("1/5 Construyendo perfil de productor 100% determinista (sin ANY_VALUE)...\n")

  # Tabla de perfil a nivel Unidad Agropecuaria (llave relacional exacta)
  # Todas las agregaciones son estrictamente deterministas (MIN/MAX ignoran NULL).
  sql_perfil <- sprintf("
  CREATE OR REPLACE TEMP TABLE tmp_perfil_ua AS
  SELECT
      ANIO,
      CCDD,
      CCPP,
      CCDI,
      NSEGM,
      ID_PROD,
      UA,
      MIN(num(FACTOR_PRODUCTOR)) AS FACTOR_PRODUCTOR,
      %s,
      COALESCE(MIN(CAST(ROUND(num(CODIGO)) AS INTEGER)), 1) AS CODIGO,
      MIN(CAST(ROUND(num(REGION)) AS INTEGER)) AS REGION,
      -- Equivalencia oficial a hectareas declarada en Cap 100A (Pgta. 104)
      MAX(num(P104_EQUIV_1) + COALESCE(num(P104_EQUIV_2), 0.0) / 10000.0) AS EQUIV_UA,
      -- Superficie total de la UA en hectareas reales (reconstruida si falta P104_SUP_ha en 2015/2018)
      COALESCE(
          MIN(CASE WHEN num(P104_SUP_ha) >= 0 THEN num(P104_SUP_ha) ELSE NULL END),
          MAX(
              (num(P104_ENT) + COALESCE(num(P104_DEC), 0.0) / 1000.0) *
              (num(P104_EQUIV_1) + COALESCE(num(P104_EQUIV_2), 0.0) / 10000.0)
          )
      ) AS P104_SUP_ha,
      -- Numero de parcelas trabajadas en el distrito (homologacion exacta por periodo)
      MIN(
          CASE
              WHEN CAST(num(ANIO) AS INTEGER) >= 2023 THEN
                  CASE WHEN ROUND(num(P102)) BETWEEN 1 AND 500 THEN CAST(ROUND(num(P102)) AS INTEGER) ELSE NULL END
              WHEN CAST(num(ANIO) AS INTEGER) = 2018 THEN
                  CASE WHEN ROUND(num(P1201)) BETWEEN 1 AND 500 THEN CAST(ROUND(num(P1201)) AS INTEGER) ELSE NULL END
              ELSE
                  CASE WHEN ROUND(num(P103)) BETWEEN 1 AND 500 THEN CAST(ROUND(num(P103)) AS INTEGER) ELSE NULL END
          END
      ) AS NUM_PARCELAS,
      -- Tenencia: 1 si al menos una parcela es propia, 0 si ninguna (limpiando omision 9)
      MAX(
          CASE
              WHEN ROUND(num(P111_1)) = 1 THEN 1
              WHEN ROUND(num(P111_1)) = 0 THEN 0
              ELSE NULL
          END
      ) AS P111_1,
      MIN(CASE WHEN ROUND(num(P101)) BETWEEN 0 AND 89 THEN CAST(ROUND(num(P101)) AS INTEGER) ELSE NULL END) AS P101_RAW,
      MIN(CASE WHEN ROUND(num(P301A_3)) IN (1, 2) THEN CAST(ROUND(num(P301A_3)) AS INTEGER) ELSE NULL END) AS P301A_3,
      MIN(CASE WHEN ROUND(num(P701)) IN (1, 2) THEN CAST(ROUND(num(P701)) AS INTEGER) ELSE NULL END) AS P701,
      MIN(CASE WHEN ROUND(num(P704)) IN (1, 2) THEN CAST(ROUND(num(P704)) AS INTEGER) ELSE NULL END) AS P704,
      MIN(CASE WHEN ROUND(num(P707_1)) IN (1, 2) THEN CAST(ROUND(num(P707_1)) AS INTEGER) ELSE NULL END) AS P707_1,
      MIN(CASE WHEN ROUND(num(P801)) IN (1, 2) THEN CAST(ROUND(num(P801)) AS INTEGER) ELSE NULL END) AS P801,
      MIN(CASE WHEN ROUND(num(P901)) IN (1, 2) THEN CAST(ROUND(num(P901)) AS INTEGER) ELSE NULL END) AS P901,
      MIN(CASE WHEN ROUND(num(P905)) IN (1, 2) THEN CAST(ROUND(num(P905)) AS INTEGER) ELSE NULL END) AS P905,
      MIN(CASE WHEN num(P1001A_TOTAL) >= 0 AND num(P1001A_TOTAL) < 999999999 THEN num(P1001A_TOTAL) ELSE NULL END) AS P1001A_TOTAL_NOMINAL,
      -- Cap 1100: exclusivamente del productor titular (P1102 = 1), sin contaminar con otros miembros ni empresas
      MIN(CASE WHEN ROUND(num(P1102)) = 1 AND ROUND(num(P1103)) IN (1, 2) THEN CAST(ROUND(num(P1103)) AS INTEGER) ELSE NULL END) AS P1103_RAW,
      MIN(CASE WHEN ROUND(num(P1102)) = 1 AND ROUND(num(P1104_A)) BETWEEN 15 AND 97 THEN CAST(ROUND(num(P1104_A)) AS INTEGER) ELSE NULL END) AS P1104_A_RAW,
      MIN(CASE WHEN ROUND(num(P1102)) = 1 AND ROUND(num(P1105)) BETWEEN 1 AND 10 THEN CAST(ROUND(num(P1105)) AS INTEGER) ELSE NULL END) AS P1105_RAW,
      MIN(CASE WHEN ROUND(num(P1102)) = 1 AND ROUND(num(P1106)) BETWEEN 1 AND 7 THEN CAST(ROUND(num(P1106)) AS INTEGER) ELSE NULL END) AS P1106_RAW
  FROM ena_2015_2025
  GROUP BY ANIO, CCDD, CCPP, CCDI, NSEGM, ID_PROD, UA;
  ", expr_estrato_sql)
  DBI::dbExecute(con, sql_perfil)

  cat("2/5 Construyendo insumos del Cap. 200E emparejados exactamente por cultivo (P234_COD)...\n")

  DBI::dbExecute(con, "
  CREATE OR REPLACE TEMP TABLE tmp_cap200e AS
  SELECT
      ANIO,
      CCDD,
      CCPP,
      CCDI,
      NSEGM,
      ID_PROD,
      UA,
      TRIM(P234_COD) AS P234_COD,
      MIN(CASE WHEN ROUND(num(P236)) IN (1, 2) THEN CAST(ROUND(num(P236)) AS INTEGER) ELSE NULL END) AS P236,
      MIN(CASE WHEN ROUND(num(P238)) IN (1, 2) THEN CAST(ROUND(num(P238)) AS INTEGER) ELSE NULL END) AS P238,
      MIN(CASE WHEN ROUND(num(P240)) IN (1, 2) THEN CAST(ROUND(num(P240)) AS INTEGER) ELSE NULL END) AS P240
  FROM ena_2015_2025
  WHERE NULLIF(TRIM(P234_COD), '') IS NOT NULL
    AND (P236 IS NOT NULL OR P238 IS NOT NULL OR P240 IS NOT NULL)
  GROUP BY ANIO, CCDD, CCPP, CCDI, NSEGM, ID_PROD, UA, TRIM(P234_COD);
  ")

  cat("3/5 Auditando salto estructural de P212/P213 y construyendo dataset limpio (PRODUCCION_KG + IPC 2021)...\n")

  # Evidencia empirica para el manuscrito sobre exclusion de P212 y P213 (salto estructural respecto a P208 y secano)
  aud_p212_p213 <- DBI::dbGetQuery(con, "
  WITH base_valida AS (
      SELECT
          ROUND(num(P208)) AS p208_num,
          ROUND(num(P212)) AS p212_num,
          ROUND(num(P213)) AS p213_num
      FROM ena_2015_2025
      WHERE ROUND(num(RESFIN)) = 1
        AND ROUND(num(P204_TIPO)) IN (1, 2, 3)
        AND P219_EQUIV_KG IS NOT NULL
        AND P219_EQUIV_KG > 0.0
        AND P219_EQUIV_KG < 9999999.0
        AND (P220_1_VAL IS NOT NULL OR P220_1_CANT_1 IS NOT NULL)
  )
  SELECT
      COUNT(*) AS n_universo_valido,
      SUM(CASE WHEN p212_num IS NULL OR p212_num NOT BETWEEN 1 AND 7 THEN 1 ELSE 0 END) AS p212_nulo_o_invalido,
      SUM(CASE WHEN p213_num IS NULL OR p213_num NOT BETWEEN 1 AND 8 THEN 1 ELSE 0 END) AS p213_nulo_o_invalido,
      SUM(CASE WHEN p212_num = 1 THEN 1 ELSE 0 END) AS p212_es_secano_1,
      SUM(CASE WHEN p212_num = 1 AND (p213_num IS NULL OR p213_num NOT BETWEEN 1 AND 8) THEN 1 ELSE 0 END) AS p213_salto_por_secano,
      SUM(CASE WHEN p208_num = 1 THEN 1 ELSE 0 END) AS p208_homogeneo_n,
      SUM(CASE WHEN p208_num = 1 AND (p212_num IS NULL OR p212_num NOT BETWEEN 1 AND 7) THEN 1 ELSE 0 END) AS p212_salto_en_p208_homog,
      SUM(CASE WHEN p208_num = 1 AND (p213_num IS NULL OR p213_num NOT BETWEEN 1 AND 8) THEN 1 ELSE 0 END) AS p213_salto_en_p208_homog,
      SUM(CASE WHEN p208_num IN (2, 3, 4) THEN 1 ELSE 0 END) AS p208_no_homogeneo_n,
      SUM(CASE WHEN p208_num IN (2, 3, 4) AND (p212_num IS NULL OR p212_num NOT BETWEEN 1 AND 7) THEN 1 ELSE 0 END) AS p212_salto_en_p208_no_homog,
      SUM(CASE WHEN p208_num IN (2, 3, 4) AND (p213_num IS NULL OR p213_num NOT BETWEEN 1 AND 8) THEN 1 ELSE 0 END) AS p213_salto_en_p208_no_homog
  FROM base_valida;
  ")

  # Construir dataset limpio preservando exactamente el universo de 1,267,692 filas
  DBI::dbExecute(con, "DROP TABLE IF EXISTS dataset_modelo_2015_2025;")
  sql_dataset <- sprintf("
  CREATE TABLE dataset_modelo_2015_2025 AS
  WITH base_join AS (
      SELECT
          CONCAT(
              c.ANIO, '_', COALESCE(c.CCDD, 'NA'), '_', COALESCE(c.CCPP, 'NA'), '_',
              COALESCE(c.CCDI, 'NA'), '_', c.NSEGM, '_', c.ID_PROD, '_', c.UA
          ) AS LLAVE_UA,
          CONCAT(
              COALESCE(c.CCDD, 'NA'), '_', COALESCE(c.CCPP, 'NA'), '_',
              COALESCE(c.CCDI, 'NA'), '_', c.NSEGM, '_', c.ID_PROD, '_', c.UA
          ) AS LLAVE_UA_SIN_ANIO,
          CAST(num(c.ANIO) AS INTEGER) AS ANIO,
          p.ESTRATO,
          CAST(c.NSEGM AS VARCHAR) AS NSEGM,
          p.FACTOR_PRODUCTOR,
          p.P1001A_TOTAL_NOMINAL,
          c.P219_EQUIV_KG,
          CASE
              WHEN COALESCE(num(c.P220_1_VAL), 0.0) > 0.0 OR COALESCE(num(c.P220_1_CANT_1), 0.0) > 0.0 THEN 1
              ELSE 0
          END AS ORIENTACION_MERCADO,
          p.P104_SUP_ha,
          COALESCE(
              CASE WHEN num(c.P217_SUP_ha) > 0 THEN num(c.P217_SUP_ha) ELSE NULL END,
              (num(c.P217_SUP_1) + COALESCE(num(c.P217_SUP_2), 0.0) / 1000.0) * p.EQUIV_UA
          ) AS sup_p217_calc,
          -- Componentes limpios para PRODUCCION_KG (post-filtro de universo, sin descartar filas)
          CASE WHEN c.P219_EQUIV_KG <= 0.0 OR c.P219_EQUIV_KG > 1000.0 THEN NULL ELSE c.P219_EQUIV_KG END AS equiv_kg_limpio,
          CASE WHEN c.P219_CANT_1 < 0.0 OR c.P219_CANT_1 >= 9999999.0 THEN NULL ELSE c.P219_CANT_1 END AS cant1_limpia,
          CASE WHEN c.P219_CANT_2 < 0.0 OR c.P219_CANT_2 >= 999.0 THEN NULL ELSE c.P219_CANT_2 END AS cant2_limpia,
          p.NUM_PARCELAS,
          p.P111_1,
          CAST(ROUND(num(c.P204_TIPO)) AS INTEGER) AS P204_TIPO,
          CASE WHEN ROUND(num(c.P208)) BETWEEN 1 AND 4 THEN CAST(ROUND(num(c.P208)) AS INTEGER) ELSE NULL END AS P208,
          -- Regla oficial INEI: P214 solo aplica a cultivos transitorios (TIPO=1); en permanentes 0 = No aplica
          CASE
              WHEN ROUND(num(c.P204_TIPO)) IN (2, 3) THEN 0
              WHEN ROUND(num(c.P214)) IN (1, 2) THEN CAST(ROUND(num(c.P214)) AS INTEGER)
              ELSE NULL
          END AS P214,
          -- Insumos de Cap 200E exactos por cultivo
          COALESCE(CASE WHEN ROUND(num(c.P236)) IN (1, 2) THEN CAST(ROUND(num(c.P236)) AS INTEGER) ELSE NULL END, e.P236) AS P236,
          COALESCE(CASE WHEN ROUND(num(c.P238)) IN (1, 2) THEN CAST(ROUND(num(c.P238)) AS INTEGER) ELSE NULL END, e.P238) AS P238,
          COALESCE(CASE WHEN ROUND(num(c.P240)) IN (1, 2) THEN CAST(ROUND(num(c.P240)) AS INTEGER) ELSE NULL END, e.P240) AS P240,
          p.P301A_3,
          p.P701,
          p.P704,
          p.P707_1,
          p.P801,
          p.P901,
          p.P905,
          CASE
              WHEN p.P1001A_TOTAL_NOMINAL IS NOT NULL AND ipc.IPC IS NOT NULL THEN
                  p.P1001A_TOTAL_NOMINAL * (%.6f / ipc.IPC)
              ELSE NULL
          END AS P1001A_TOTAL,
          -- Cap 1100 categoricas: 0 = No aplica (Empresa) cuando CODIGO=2; NA real solo en Natural o 2021
          CASE WHEN p.CODIGO = 2 THEN COALESCE(p.P1103_RAW, 0) ELSE p.P1103_RAW END AS P1103,
          -- Edad numerica se mantiene NA en Empresas (CODIGO=2)
          CASE WHEN p.CODIGO = 2 THEN NULL ELSE p.P1104_A_RAW END AS P1104_A,
          CASE WHEN p.CODIGO = 2 THEN COALESCE(p.P1105_RAW, 0) ELSE p.P1105_RAW END AS P1105,
          CASE WHEN p.CODIGO = 2 THEN COALESCE(p.P1106_RAW, 0) ELSE p.P1106_RAW END AS P1106,
          -- Experiencia independiente: NULL en Empresas (CODIGO=2) o cuando P101 > edad P1104_A
          CASE
              WHEN p.CODIGO = 2 THEN NULL
              WHEN p.P101_RAW IS NOT NULL AND p.P1104_A_RAW IS NOT NULL AND p.P101_RAW > p.P1104_A_RAW THEN NULL
              ELSE p.P101_RAW
          END AS P101,
          p.REGION,
          CAST(ROUND(num(c.CCDD)) AS INTEGER) AS CCDD,
          p.CODIGO
      FROM ena_2015_2025 c
      INNER JOIN tmp_perfil_ua p
          ON c.ANIO = p.ANIO
         AND c.CCDD IS NOT DISTINCT FROM p.CCDD
         AND c.CCPP IS NOT DISTINCT FROM p.CCPP
         AND c.CCDI IS NOT DISTINCT FROM p.CCDI
         AND c.NSEGM = p.NSEGM
         AND c.ID_PROD = p.ID_PROD
         AND c.UA = p.UA
      INNER JOIN tmp_ipc ipc
          ON CAST(num(c.ANIO) AS INTEGER) = ipc.ANIO
      LEFT JOIN tmp_cap200e e
          ON c.ANIO = e.ANIO
         AND c.CCDD IS NOT DISTINCT FROM e.CCDD
         AND c.CCPP IS NOT DISTINCT FROM e.CCPP
         AND c.CCDI IS NOT DISTINCT FROM e.CCDI
         AND c.NSEGM = e.NSEGM
         AND c.ID_PROD = e.ID_PROD
         AND c.UA = e.UA
         AND TRIM(c.P204_COD) = e.P234_COD
      WHERE ROUND(num(c.RESFIN)) = 1
        AND ROUND(num(c.P204_TIPO)) IN (1, 2, 3)
        AND c.P219_EQUIV_KG IS NOT NULL
        AND c.P219_EQUIV_KG > 0.0
        AND c.P219_EQUIV_KG < 9999999.0
        AND (c.P220_1_VAL IS NOT NULL OR c.P220_1_CANT_1 IS NOT NULL)
  )
  SELECT
      LLAVE_UA,
      LLAVE_UA_SIN_ANIO,
      ANIO,
      ESTRATO,
      NSEGM,
      FACTOR_PRODUCTOR,
      P1001A_TOTAL_NOMINAL,
      P219_EQUIV_KG,
      ORIENTACION_MERCADO,
      P104_SUP_ha,
      -- Anular micro-superficies < 0.0001 ha (< 1 m2, artefacto crudo INEI)
      CASE WHEN sup_p217_calc >= 0.0001 THEN sup_p217_calc ELSE NULL END AS P217_SUP_ha,
      -- Produccion total cosechada real en kg (cantidad x equivalencia unitaria limpia)
      CASE
          WHEN equiv_kg_limpio IS NULL OR (cant1_limpia IS NULL AND cant2_limpia IS NULL) THEN NULL
          WHEN (COALESCE(cant1_limpia, 0.0) + COALESCE(cant2_limpia, 0.0) / 1000.0) * equiv_kg_limpio <= 0.0 THEN NULL
          ELSE (COALESCE(cant1_limpia, 0.0) + COALESCE(cant2_limpia, 0.0) / 1000.0) * equiv_kg_limpio
      END AS PRODUCCION_KG,
      NUM_PARCELAS,
      P111_1,
      P204_TIPO,
      P208,
      P214,
      P236,
      P238,
      P240,
      P301A_3,
      P701,
      P704,
      P707_1,
      P801,
      P901,
      P905,
      P1001A_TOTAL,
      P1103,
      P1104_A,
      P1105,
      P1106,
      P101,
      REGION,
      CCDD,
      CODIGO
  FROM base_join;
  ", ipc_base_2021)
  DBI::dbExecute(con, sql_dataset)

  DBI::dbExecute(con, "DROP TABLE tmp_perfil_ua;")
  DBI::dbExecute(con, "DROP TABLE tmp_cap200e;")
  DBI::dbExecute(con, "DROP TABLE tmp_ipc;")
  DBI::dbExecute(con, "CHECKPOINT;")

  # Verificar equivalencia exacta entre deflactacion SQL y deflactar_soles() de R/00_config_y_utils.R
  muestra_def <- DBI::dbGetQuery(con, "
    SELECT ANIO, P1001A_TOTAL_NOMINAL, P1001A_TOTAL
    FROM dataset_modelo_2015_2025
    WHERE P1001A_TOTAL_NOMINAL IS NOT NULL
    ORDER BY ANIO, LLAVE_UA
    LIMIT 5000;
  ")
  def_r <- deflactar_soles(muestra_def$P1001A_TOTAL_NOMINAL, muestra_def$ANIO, anio_base = 2021L)
  stopifnot(max(abs(def_r - muestra_def$P1001A_TOTAL), na.rm = TRUE) < 1e-6)

  # 4. Candados de verificacion automatica y auditoria forense -----------------
  cat("4/5 Ejecutando candados de verificacion automatica y auditoria forense de 29 variables...\n")

  cols_tabla <- DBI::dbListFields(con, "dataset_modelo_2015_2025")
  cols_esperadas <- unique(c(
    METADATOS_MUESTRALES,
    COLS_AUDITORIA_PARQUET,
    TARGET_VAR,
    VARS_PREDICTORAS
  ))
  stopifnot(
    setequal(cols_tabla, cols_esperadas),
    !("P212" %in% cols_tabla),
    !("P213" %in% cols_tabla),
    all(c(TARGET_VAR, VARS_PREDICTORAS, METADATOS_MUESTRALES) %in% cols_tabla)
  )

  verif <- DBI::dbGetQuery(con, "
  SELECT
      COUNT(*) AS n_total,
      SUM(CASE WHEN P217_SUP_ha IS NULL THEN 1 ELSE 0 END) AS null_p217,
      SUM(CASE WHEN P217_SUP_ha <= 0 THEN 1 ELSE 0 END) AS bad_p217_le0,
      SUM(CASE WHEN P217_SUP_ha < 0.0001 THEN 1 ELSE 0 END) AS bad_p217_lt_1m2,
      SUM(CASE WHEN PRODUCCION_KG <= 0 THEN 1 ELSE 0 END) AS bad_prod_le0,
      SUM(CASE WHEN P204_TIPO IN (2, 3) AND P214 IN (1, 2) THEN 1 ELSE 0 END) AS bad_p214_perm,
      SUM(CASE WHEN P214 = 0 AND P204_TIPO NOT IN (2, 3) THEN 1 ELSE 0 END) AS bad_p214_zero_en_trans,
      SUM(CASE WHEN CODIGO = 2 AND ANIO >= 2024 AND CCDD IS NOT NULL THEN 1 ELSE 0 END) AS bad_emp_ccdd,
      SUM(CASE WHEN CODIGO = 2 AND (P1103 IS NULL OR P1105 IS NULL OR P1106 IS NULL) THEN 1 ELSE 0 END) AS bad_cap1100_emp_na,
      SUM(CASE WHEN CODIGO = 1 AND (P1103 = 0 OR P1105 = 0 OR P1106 = 0) THEN 1 ELSE 0 END) AS bad_cap1100_nat_0,
      SUM(CASE WHEN CODIGO = 2 AND (P1104_A IS NOT NULL OR P101 IS NOT NULL) THEN 1 ELSE 0 END) AS bad_emp_edad_exp,
      SUM(CASE WHEN P217_SUP_ha > P104_SUP_ha THEN 1 ELSE 0 END) AS inc_p217_gt_p104,
      SUM(CASE WHEN PRODUCCION_KG <= 0 AND ORIENTACION_MERCADO = 1 THEN 1 ELSE 0 END) AS inc_cosecha_le0_venta1,
      SUM(CASE WHEN P1104_A < 14 OR P1104_A > 105 THEN 1 ELSE 0 END) AS inc_edad_fuera_rango,
      SUM(CASE WHEN P101 IS NOT NULL AND P1104_A IS NOT NULL AND P101 > P1104_A THEN 1 ELSE 0 END) AS inc_exp_gt_edad
  FROM dataset_modelo_2015_2025;
  ")
  print(verif)

  stopifnot(verif$n_total == 1267692L)
  stopifnot(verif$null_p217 <= 60L)
  stopifnot(verif$bad_p217_le0 == 0L)
  stopifnot(verif$bad_p217_lt_1m2 == 0L)
  stopifnot(verif$bad_prod_le0 == 0L)
  stopifnot(verif$bad_p214_perm == 0L)
  stopifnot(verif$bad_p214_zero_en_trans == 0L)
  stopifnot(verif$bad_emp_ccdd == 0L)
  stopifnot(verif$bad_cap1100_emp_na == 0L)
  stopifnot(verif$bad_cap1100_nat_0 == 0L)
  stopifnot(verif$bad_emp_edad_exp == 0L)
  stopifnot(verif$inc_cosecha_le0_venta1 == 0L)
  stopifnot(verif$inc_edad_fuera_rango == 0L)
  stopifnot(verif$inc_exp_gt_edad == 0L)

  # Hash determinista de filas (orden-invariante mediante XOR de hashes de fila)
  hash_det <- DBI::dbGetQuery(con, "
  SELECT CAST(BIT_XOR(HASH(
      ANIO, LLAVE_UA, NSEGM, ORIENTACION_MERCADO,
      P104_SUP_ha, P217_SUP_ha, PRODUCCION_KG, P1001A_TOTAL, P204_TIPO, REGION, CCDD, CODIGO
  )) AS VARCHAR) AS hash_filas
  FROM dataset_modelo_2015_2025;
  ")$hash_filas[1]

  # Verificacion empirica de padding AN3/AN4 y unicidad EQUIV_UA
  verif_dec <- DBI::dbGetQuery(con, "
  SELECT
      SUM(CASE WHEN NULLIF(TRIM(P217_SUP_2), '') IS NOT NULL AND LENGTH(TRIM(P217_SUP_2)) <> 3 THEN 1 ELSE 0 END) AS p217_len_not3,
      SUM(CASE WHEN CAST(num(ANIO) AS INTEGER) IN (2015, 2018) AND NULLIF(TRIM(P104_DEC), '') IS NOT NULL AND LENGTH(TRIM(P104_DEC)) <> 3 THEN 1 ELSE 0 END) AS p104_dec_bad_pad,
      SUM(CASE WHEN CAST(num(ANIO) AS INTEGER) IN (2015, 2018) AND NULLIF(TRIM(P104_EQUIV_2), '') IS NOT NULL AND LENGTH(TRIM(P104_EQUIV_2)) <> 4 THEN 1 ELSE 0 END) AS p104_eq2_bad_pad,
      SUM(CASE WHEN CAST(num(ANIO) AS INTEGER) = 2025
                AND num(P217_SUP_ha) > 0 AND num(P217_SUP_1) IS NOT NULL
                AND ABS(num(P217_SUP_ha) - (num(P217_SUP_1) + COALESCE(num(P217_SUP_2), 0.0) / 1000.0) * (num(P104_EQUIV_1) + COALESCE(num(P104_EQUIV_2), 0.0) / 10000.0)) > 0.01
               THEN 1 ELSE 0 END) AS diff_formula_2025
  FROM ena_2015_2025;
  ")

  verif_equiv <- DBI::dbGetQuery(con, "
  SELECT COUNT(*) AS equiv_ua_conflictos
  FROM (
      SELECT ANIO, CCDD, CCPP, CCDI, NSEGM, ID_PROD, UA,
             COUNT(DISTINCT ROUND(num(P104_EQUIV_1) + COALESCE(num(P104_EQUIV_2), 0.0) / 10000.0, 6)) AS n_eq
      FROM ena_2015_2025
      WHERE CAST(num(ANIO) AS INTEGER) >= 2019 AND num(P104_EQUIV_1) IS NOT NULL
      GROUP BY ANIO, CCDD, CCPP, CCDI, NSEGM, ID_PROD, UA
      HAVING n_eq > 1
  ) t;
  ")

  stopifnot(verif_dec$p217_len_not3 == 0L)
  stopifnot(verif_dec$p104_dec_bad_pad == 0L)
  stopifnot(verif_dec$p104_eq2_bad_pad == 0L)
  stopifnot(verif_dec$diff_formula_2025 == 0L)
  stopifnot(verif_equiv$equiv_ua_conflictos == 0L)

  # Percentiles de rendimiento fisico real (PRODUCCION_KG / P217_SUP_ha) por CODIGO
  rend_cod <- DBI::dbGetQuery(con, "
  SELECT
      CODIGO,
      COUNT(PRODUCCION_KG / NULLIF(P217_SUP_ha, 0)) AS n_valid,
      ROUND(QUANTILE_CONT(PRODUCCION_KG / NULLIF(P217_SUP_ha, 0), 0.01), 2) AS p01,
      ROUND(QUANTILE_CONT(PRODUCCION_KG / NULLIF(P217_SUP_ha, 0), 0.25), 2) AS p25,
      ROUND(QUANTILE_CONT(PRODUCCION_KG / NULLIF(P217_SUP_ha, 0), 0.50), 2) AS p50,
      ROUND(QUANTILE_CONT(PRODUCCION_KG / NULLIF(P217_SUP_ha, 0), 0.75), 2) AS p75,
      ROUND(QUANTILE_CONT(PRODUCCION_KG / NULLIF(P217_SUP_ha, 0), 0.99), 2) AS p99,
      ROUND(QUANTILE_CONT(PRODUCCION_KG / NULLIF(P217_SUP_ha, 0), 0.999), 2) AS p999,
      ROUND(MAX(PRODUCCION_KG / NULLIF(P217_SUP_ha, 0)), 2) AS max_v
  FROM dataset_modelo_2015_2025
  WHERE PRODUCCION_KG IS NOT NULL AND P217_SUP_ha IS NOT NULL
  GROUP BY CODIGO
  ORDER BY CODIGO;
  ")
  cat("\nRendimiento fisico real (PRODUCCION_KG / P217_SUP_ha) por CODIGO:\n")
  print(rend_cod, row.names = FALSE)

  # Auditoria de filtros, formulas, salto estructural P212/P213, rendimiento e inconsistencias fisicas
  aud_filt <- DBI::dbGetQuery(con, "
  SELECT 'total_filas_brutas' AS concepto, CAST(COUNT(*) AS VARCHAR) AS valor FROM ena_2015_2025
  UNION ALL
  SELECT 'excluidas_resfin_no_1', CAST(COUNT(*) AS VARCHAR) FROM ena_2015_2025 WHERE COALESCE(ROUND(num(RESFIN)), -1) <> 1
  UNION ALL
  SELECT 'excluidas_tipo_no_123', CAST(COUNT(*) AS VARCHAR) FROM ena_2015_2025 WHERE ROUND(num(RESFIN)) = 1 AND COALESCE(ROUND(num(P204_TIPO)), -1) NOT IN (1, 2, 3)
  UNION ALL
  SELECT 'excluidas_p219_invalida', CAST(COUNT(*) AS VARCHAR) FROM ena_2015_2025 WHERE ROUND(num(RESFIN)) = 1 AND ROUND(num(P204_TIPO)) IN (1, 2, 3) AND (P219_EQUIV_KG IS NULL OR P219_EQUIV_KG <= 0.0 OR P219_EQUIV_KG >= 9999999.0)
  UNION ALL
  SELECT 'excluidas_sin_info_venta', CAST(COUNT(*) AS VARCHAR) FROM ena_2015_2025 WHERE ROUND(num(RESFIN)) = 1 AND ROUND(num(P204_TIPO)) IN (1, 2, 3) AND P219_EQUIV_KG > 0.0 AND P219_EQUIV_KG < 9999999.0 AND P220_1_VAL IS NULL AND P220_1_CANT_1 IS NULL
  UNION ALL
  SELECT 'filas_limpias_modelo', CAST(COUNT(*) AS VARCHAR) FROM dataset_modelo_2015_2025
  UNION ALL
  SELECT 'uas_unicas_con_anio', CAST(COUNT(DISTINCT LLAVE_UA) AS VARCHAR) FROM dataset_modelo_2015_2025
  UNION ALL
  SELECT 'uas_unicas_sin_anio', CAST(COUNT(DISTINCT LLAVE_UA_SIN_ANIO) AS VARCHAR) FROM dataset_modelo_2015_2025
  UNION ALL
  SELECT 'cap200e_con_insumos_filas', CAST(COUNT(*) AS VARCHAR) FROM dataset_modelo_2015_2025 WHERE P236 IS NOT NULL OR P238 IS NOT NULL OR P240 IS NOT NULL;
  ")

  n_uv <- max(1, aud_p212_p213$n_universo_valido)
  n_p208_h <- max(1, aud_p212_p213$p208_homogeneo_n)
  n_p208_nh <- max(1, aud_p212_p213$p208_no_homogeneo_n)
  n_sec <- max(1, aud_p212_p213$p212_es_secano_1)

  rend_rows <- do.call(rbind, lapply(seq_len(nrow(rend_cod)), function(i) {
    cod <- rend_cod$CODIGO[i]
    data.frame(
      concepto = c(
        sprintf("rend_kgha_cod%d_n", cod),
        sprintf("rend_kgha_cod%d_p01", cod),
        sprintf("rend_kgha_cod%d_p25", cod),
        sprintf("rend_kgha_cod%d_p50", cod),
        sprintf("rend_kgha_cod%d_p75", cod),
        sprintf("rend_kgha_cod%d_p99", cod),
        sprintf("rend_kgha_cod%d_p999", cod),
        sprintf("rend_kgha_cod%d_max", cod)
      ),
      valor = as.character(c(
        rend_cod$n_valid[i], rend_cod$p01[i], rend_cod$p25[i],
        rend_cod$p50[i], rend_cod$p75[i], rend_cod$p99[i],
        rend_cod$p999[i], rend_cod$max_v[i]
      )),
      stringsAsFactors = FALSE
    )
  }))

  extra_aud <- data.frame(
    concepto = c(
      "p217_len_not3", "p104_dec_bad_pad", "p104_eq2_bad_pad", "diff_formula_2025", "equiv_ua_conflictos",
      "p212_nulo_o_invalido_pct", "p213_nulo_o_invalido_pct",
      "p213_salto_estructural_secano_pct_sobre_p212_1",
      "p212_salto_en_p208_homogeneo_pct", "p212_salto_en_p208_no_homogeneo_pct",
      "p213_salto_en_p208_homogeneo_pct", "p213_salto_en_p208_no_homogeneo_pct",
      "null_p217_micro_anuladas_lt_1m2",
      "inc_fisica_p217_gt_p104", "inc_fisica_cosecha_le0_venta1",
      "inc_fisica_edad_fuera_14_105", "inc_fisica_exp_p101_gt_edad_p1104a",
      "hash_determinista_filas"
    ),
    valor = as.character(c(
      verif_dec$p217_len_not3, verif_dec$p104_dec_bad_pad, verif_dec$p104_eq2_bad_pad,
      verif_dec$diff_formula_2025, verif_equiv$equiv_ua_conflictos,
      round(aud_p212_p213$p212_nulo_o_invalido * 100 / n_uv, 2),
      round(aud_p212_p213$p213_nulo_o_invalido * 100 / n_uv, 2),
      round(aud_p212_p213$p213_salto_por_secano * 100 / n_sec, 2),
      round(aud_p212_p213$p212_salto_en_p208_homog * 100 / n_p208_h, 2),
      round(aud_p212_p213$p212_salto_en_p208_no_homog * 100 / n_p208_nh, 2),
      round(aud_p212_p213$p213_salto_en_p208_homog * 100 / n_p208_h, 2),
      round(aud_p212_p213$p213_salto_en_p208_no_homog * 100 / n_p208_nh, 2),
      verif$null_p217,
      verif$inc_p217_gt_p104, verif$inc_cosecha_le0_venta1,
      verif$inc_edad_fuera_rango, verif$inc_exp_gt_edad,
      hash_det
    )),
    stringsAsFactors = FALSE
  )
  aud_filt <- rbind(aud_filt, extra_aud, rend_rows)
  write.csv(aud_filt, ruta_aud_filt, row.names = FALSE, fileEncoding = "UTF-8")

  # Auditoria anual (medianas fisicas, produccion real y gasto real vs nominal)
  verif_anual <- DBI::dbGetQuery(con, "
  SELECT
      ANIO,
      COUNT(*) AS total_filas,
      COUNT(DISTINCT LLAVE_UA) AS unidades_agropecuarias,
      SUM(ORIENTACION_MERCADO) AS clase_1_vende,
      SUM(CASE WHEN ORIENTACION_MERCADO = 0 THEN 1 ELSE 0 END) AS clase_0_autoconsumo,
      ROUND(SUM(ORIENTACION_MERCADO) * 100.0 / COUNT(*), 2) AS pct_vende_muestral,
      ROUND(SUM(ORIENTACION_MERCADO * FACTOR_PRODUCTOR) * 100.0 / NULLIF(SUM(FACTOR_PRODUCTOR), 0), 2) AS pct_vende_ponderado,
      ROUND(MEDIAN(P104_SUP_ha), 3) AS med_p104_ha,
      ROUND(MEDIAN(P217_SUP_ha), 3) AS med_p217_ha,
      ROUND(MEDIAN(PRODUCCION_KG), 2) AS med_prod_kg,
      ROUND(MEDIAN(P1001A_TOTAL_NOMINAL), 2) AS med_gasto_nominal,
      ROUND(MEDIAN(P1001A_TOTAL), 2) AS med_gasto_real_2021,
      SUM(CASE WHEN P217_SUP_ha IS NULL THEN 1 ELSE 0 END) AS null_p217
  FROM dataset_modelo_2015_2025
  GROUP BY ANIO
  ORDER BY ANIO;
  ")
  print(verif_anual, row.names = FALSE)

  stopifnot(all(verif_anual$med_p104_ha > 0.5 & verif_anual$med_p104_ha < 10))
  stopifnot(all(verif_anual$med_p217_ha > 0.03 & verif_anual$med_p217_ha < 1.0))
  write.csv(verif_anual, ruta_aud_anio, row.names = FALSE, fileEncoding = "UTF-8")

  # Auditoria de nulos simple (dinamica sobre las 29 variables de 00_config_y_utils.R)
  vars_29_estudio <- c(TARGET_VAR, INDEX_TEMPORAL, VARS_PREDICTORAS)
  stopifnot(length(vars_29_estudio) == 29L)

  sql_aud_cols <- paste(vapply(vars_29_estudio, function(col) {
    sprintf("
    SELECT
        '%s' AS codigo_variable,
        COUNT(*) AS total_filas,
        SUM(CASE WHEN \"%s\" IS NULL THEN 1 ELSE 0 END) AS nulos_reales,
        ROUND(SUM(CASE WHEN \"%s\" IS NULL THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 2) AS pct_nulos_reales,
        CAST(MIN(\"%s\") AS VARCHAR) AS valor_min,
        CAST(MAX(\"%s\") AS VARCHAR) AS valor_max
    FROM dataset_modelo_2015_2025", col, col, col, col, col)
  }, character(1)), collapse = "\nUNION ALL\n")

  df_aud_cols <- DBI::dbGetQuery(con, sql_aud_cols)
  write.csv(df_aud_cols, ruta_aud_cols, row.names = FALSE, fileEncoding = "UTF-8")

  # Auditoria forense completa de las 29 variables (antes vs despues, NA por anio, centinelas, percentiles)
  anios_serie <- c(2015L:2019L, 2021L:2025L)
  na_anio_sql <- function(col) {
    paste(vapply(anios_serie, function(a) {
      sprintf(
        "ROUND(SUM(CASE WHEN ANIO = %d AND \"%s\" IS NULL THEN 1 ELSE 0 END) * 100.0 / NULLIF(SUM(CASE WHEN ANIO = %d THEN 1 ELSE 0 END), 0), 2) AS pct_na_%d",
        a, col, a, a
      )
    }, character(1)), collapse = ",\n        ")
  }

  raw_expr_col <- function(col) {
    if (col == "ORIENTACION_MERCADO") {
      return("CASE WHEN COALESCE(num(P220_1_VAL), 0.0) > 0.0 OR COALESCE(num(P220_1_CANT_1), 0.0) > 0.0 THEN 1.0 ELSE 0.0 END")
    }
    if (col == "NUM_PARCELAS") {
      return("CASE WHEN CAST(num(ANIO) AS INTEGER) >= 2023 THEN num(P102) WHEN CAST(num(ANIO) AS INTEGER) = 2018 THEN num(P1201) ELSE num(P103) END")
    }
    if (col == "PRODUCCION_KG") {
      return("CASE WHEN P219_CANT_1 IS NULL AND P219_CANT_2 IS NULL THEN NULL ELSE (COALESCE(P219_CANT_1, 0.0) + COALESCE(P219_CANT_2, 0.0) / 1000.0) * P219_EQUIV_KG END")
    }
    sprintf("num(\"%s\")", col)
  }

  aud_cal_rows <- lapply(vars_29_estudio, function(col) {
    expr_pre <- raw_expr_col(col)
    q_pre <- sprintf("
      SELECT
          COUNT(*) AS n_pre,
          SUM(CASE WHEN (%s) IS NULL THEN 1 ELSE 0 END) AS na_pre,
          ROUND(SUM(CASE WHEN (%s) IS NULL THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 2) AS pct_na_pre,
          SUM(CASE WHEN (%s) IN (99, 999, 9999, 99999, 999999, 9999999, 999999999) THEN 1 ELSE 0 END) AS n_centinela_pre,
          SUM(CASE WHEN (%s) < 0 THEN 1 ELSE 0 END) AS n_negativos_pre
      FROM ena_2015_2025
      WHERE ROUND(num(RESFIN)) = 1
        AND ROUND(num(P204_TIPO)) IN (1, 2, 3)
        AND P219_EQUIV_KG IS NOT NULL
        AND P219_EQUIV_KG > 0.0
        AND P219_EQUIV_KG < 9999999.0
        AND (P220_1_VAL IS NOT NULL OR P220_1_CANT_1 IS NOT NULL);
    ", expr_pre, expr_pre, expr_pre, expr_pre)
    r_pre <- DBI::dbGetQuery(con, q_pre)

    q_post <- sprintf("
      SELECT
          '%s' AS variable,
          COUNT(*) AS n_post,
          SUM(CASE WHEN \"%s\" IS NULL THEN 1 ELSE 0 END) AS na_post,
          ROUND(SUM(CASE WHEN \"%s\" IS NULL THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 2) AS pct_na_post,
          SUM(CASE WHEN CAST(\"%s\" AS DOUBLE) IN (99, 999, 9999, 99999, 999999, 9999999, 999999999) THEN 1 ELSE 0 END) AS n_centinela_post,
          SUM(CASE WHEN CAST(\"%s\" AS DOUBLE) < 0 THEN 1 ELSE 0 END) AS n_negativos_post,
          ROUND(MIN(CAST(\"%s\" AS DOUBLE)), 4) AS min_val,
          ROUND(QUANTILE_CONT(CAST(\"%s\" AS DOUBLE), 0.01), 4) AS p01,
          ROUND(QUANTILE_CONT(CAST(\"%s\" AS DOUBLE), 0.25), 4) AS p25,
          ROUND(QUANTILE_CONT(CAST(\"%s\" AS DOUBLE), 0.50), 4) AS p50,
          ROUND(QUANTILE_CONT(CAST(\"%s\" AS DOUBLE), 0.75), 4) AS p75,
          ROUND(QUANTILE_CONT(CAST(\"%s\" AS DOUBLE), 0.99), 4) AS p99,
          ROUND(QUANTILE_CONT(CAST(\"%s\" AS DOUBLE), 0.999), 4) AS p99_9,
          ROUND(MAX(CAST(\"%s\" AS DOUBLE)), 4) AS max_val,
          %s
      FROM dataset_modelo_2015_2025;
    ", col, col, col, col, col, col, col, col, col, col, col, col, col, na_anio_sql(col))
    r_post <- DBI::dbGetQuery(con, q_post)

    inc_fis <- if (col %in% c("P104_SUP_ha", "P217_SUP_ha")) {
      as.numeric(verif$inc_p217_gt_p104)
    } else if (col %in% c("PRODUCCION_KG", "ORIENTACION_MERCADO")) {
      as.numeric(verif$inc_cosecha_le0_venta1)
    } else if (col == "P1104_A") {
      as.numeric(verif$inc_edad_fuera_rango)
    } else if (col == "P101") {
      as.numeric(verif$inc_exp_gt_edad)
    } else {
      0
    }

    cbind(
      variable = r_post$variable,
      r_pre[, c("na_pre", "pct_na_pre", "n_centinela_pre", "n_negativos_pre")],
      r_post[, setdiff(names(r_post), "variable")],
      inconsistencias_fisicas_post = inc_fis,
      stringsAsFactors = FALSE
    )
  })
  df_aud_cal <- do.call(rbind, aud_cal_rows)
  write.csv(df_aud_cal, ruta_aud_cal, row.names = FALSE, fileEncoding = "UTF-8")

  # Guardar diccionario oficial actualizado (27 predictoras + 1 target + 1 indice temporal = 29 vars)
  tipo_var <- function(v) {
    if (v == TARGET_VAR) return("Binaria (0/1)")
    if (v == INDEX_TEMPORAL) return("Indice Temporal (2015-2025)")
    if (v %in% VARS_NUMERICAS) return("Numerica")
    if (v %in% VARS_BIN_12) return("Categ. Binaria (1/2)")
    if (v %in% VARS_BIN_01) return("Categ. Binaria (0/1)")
    "Categ. Multiclase"
  }
  rol_var <- function(v) {
    if (v == TARGET_VAR) return("Objetivo (Y)")
    if (v == INDEX_TEMPORAL) return("Indice Temporal (No X)")
    "Predictora (X)"
  }
  desc_var <- function(v) {
    if (v == TARGET_VAR) return("Venta del cultivo cosechado (1=Vende valor/cant > 0, 0=Autoconsumo)")
    if (v == INDEX_TEMPORAL) return("Anio de encuesta ENA (indice de particion temporal)")
    if (v == "P1001A_TOTAL") return("Gastos monetarios agricolas deflactados a soles constantes 2021 (IPC Peru)")
    unname(ETIQUETAS_VARIABLES[[v]])
  }

  dic_limpio <- data.frame(
    codigo_variable          = vars_29_estudio,
    rol                      = vapply(vars_29_estudio, rol_var, character(1)),
    tipo_modelo              = vapply(vars_29_estudio, tipo_var, character(1)),
    descripcion_oficial_inei = vapply(vars_29_estudio, desc_var, character(1)),
    stringsAsFactors         = FALSE
  )
  write.csv(dic_limpio, ruta_dic_mod, row.names = FALSE, fileEncoding = "UTF-8")

  # 5. Exportar unicamente Parquet (ZSTD) ordenado deterministicamente ---------
  cat("5/5 Exportando dataset limpio a Parquet (ZSTD)...\n")
  if (file.exists(ruta_parquet)) file.remove(ruta_parquet)

  ruta_pq_norm <- gsub("'", "''", normalizePath(ruta_parquet, winslash = "/", mustWork = FALSE))
  DBI::dbExecute(con, sprintf(
    "COPY (SELECT * FROM dataset_modelo_2015_2025 ORDER BY ANIO, LLAVE_UA, P204_TIPO, P219_EQUIV_KG, PRODUCCION_KG) TO '%s' (FORMAT PARQUET, COMPRESSION ZSTD);",
    ruta_pq_norm
  ))

  # Validar esquema directamente sobre el Parquet escrito en disco
  cols_pq <- DBI::dbGetQuery(con, sprintf("SELECT * FROM read_parquet('%s') LIMIT 0;", ruta_pq_norm))
  stopifnot(
    setequal(names(cols_pq), cols_esperadas),
    !("P212" %in% names(cols_pq)),
    !("P213" %in% names(cols_pq))
  )

  t_tot <- round(as.numeric(difftime(Sys.time(), t0, units = "secs")), 2)
  tam_mb <- round(file.info(ruta_parquet)$size / (1024^2), 2)
  cat(sprintf(
    "\nDataset limpio Parquet exportado en %s s: %s filas x %d columnas (%.2f MB) | Hash: %s\n",
    t_tot, format(verif$n_total, big.mark = ","), ncol(cols_pq), tam_mb, hash_det
  ))

  c(
    parquet           = ruta_parquet,
    diccionario       = ruta_dic_mod,
    auditoria_nulos   = ruta_aud_cols,
    auditoria_anual   = ruta_aud_anio,
    auditoria_filtros = ruta_aud_filt,
    auditoria_calidad = ruta_aud_cal
  )
}
