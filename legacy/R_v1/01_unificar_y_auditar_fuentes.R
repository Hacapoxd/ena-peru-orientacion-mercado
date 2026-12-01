# ==============================================================================
# PROYECTO: Ciencia de Datos - Encuesta Nacional Agropecuaria (ENA 2015-2025)
# SCRIPT:   01_unificar_y_auditar_fuentes.R
# OBJETIVO: Auditar e ingestar en DuckDB las columnas verificadas de
#           ENA_2014_2024.csv y ENA_2025_consolidado.csv usando store_rejects,
#           ingestar P219_CANT_1, P219_CANT_2 y P219_EQUIV_KG como DOUBLE para
#           calcular PRODUCCION_KG real en 02, auditar rangos/centinelas,
#           micro-superficies 2018 y ausencia de CODIGO=2 en 2021-2023.
# ==============================================================================

library(DBI)
library(duckdb)

ejecutar_01_unificacion <- function(
  ruta_14_24      = RUTAS_PROYECTO$raw_14_24,
  ruta_2025       = RUTAS_PROYECTO$raw_2025,
  ruta_db         = RUTAS_PROYECTO$duckdb,
  ruta_dic        = "docs/diccionario_homologado_2015_2025.csv",
  ruta_aud_anios  = file.path(RUTAS_PROYECTO$dir_exploracion, "auditoria_unificacion_fuentes.csv"),
  ruta_aud_rej    = file.path(RUTAS_PROYECTO$dir_exploracion, "auditoria_rechazos_csv.csv"),
  ruta_aud_p219   = file.path(RUTAS_PROYECTO$dir_exploracion, "auditoria_ingesta_p219_y_codigo_01.csv")
) {
  if (!file.exists(ruta_14_24) || !file.exists(ruta_2025)) {
    stop("No se encontraron los CSV crudos en 'data/raw/'. Ejecuta desde la raiz del proyecto.")
  }

  for (p in c(ruta_db, ruta_dic, ruta_aud_anios, ruta_aud_rej, ruta_aud_p219)) {
    dir.create(dirname(p), showWarnings = FALSE, recursive = TRUE)
  }

  tmp_duckdb <- file.path(tempdir(), "ena_tmp_duckdb_01")
  dir.create(tmp_duckdb, showWarnings = FALSE, recursive = TRUE)
  on.exit(unlink(tmp_duckdb, recursive = TRUE), add = TRUE)

  # 1. Verificacion de encabezados reales --------------------------------------
  limpiar_header <- function(linea) {
    linea <- sub("^\ufeff", "", linea)
    cols <- scan(text = linea, sep = ",", what = character(), quiet = TRUE)
    trimws(cols)
  }

  con_14 <- file(ruta_14_24, open = "r", encoding = "UTF-8")
  cols_14_24 <- tryCatch(
    limpiar_header(readLines(con_14, n = 1, warn = FALSE)),
    finally = close(con_14)
  )

  con_25 <- gzfile(ruta_2025, open = "rt", encoding = "UTF-8")
  cols_2025 <- tryCatch(
    limpiar_header(readLines(con_25, n = 1, warn = FALSE)),
    finally = close(con_25)
  )

  cat(sprintf("Columnas en ENA_2014_2024.csv: %d\n", length(cols_14_24)))
  cat(sprintf("Columnas en ENA_2025_consolidado.csv: %d\n", length(cols_2025)))

  # 2. Especificacion estricta y verificada de columnas a conservar ------------
  # Incluye P219_CANT_1, P219_CANT_2 y P219_EQUIV_KG (ingesta tipada DOUBLE)
  especificacion <- list(
    ANIO = list(c14 = "ANIO", c25 = "ANIO", regla = "Mismo codigo (Anio de encuesta)"),
    CCDD = list(c14 = "CCDD", c25 = "CCDD", regla = "Mismo codigo (Departamento; NULL en Empresas 2024-2025)"),
    CCPP = list(c14 = "CCPP", c25 = "CCPP", regla = "Mismo codigo (Provincia)"),
    CCDI = list(c14 = "CCDI", c25 = "CCDI", regla = "Mismo codigo (Distrito)"),
    NSEGM = list(c14 = c("NSEGM", "CONGLOMERADO"), c25 = "NSEGM", regla = "Llave: NSEGM (2023-25) / CONGLOMERADO (2014-22)"),
    ID_PROD = list(c14 = c("ID_PROD", "NSELUA"), c25 = "ID_PROD", regla = "Llave: ID_PROD (2023-25) / NSELUA (2014-22)"),
    UA = list(c14 = "UA", c25 = "UA", regla = "Mismo codigo (Unidad Agropecuaria)"),
    RESFIN = list(c14 = "RESFIN", c25 = "RESFIN", regla = "Mismo codigo (1=Completa, 2=Incompleta)"),
    REGION = list(c14 = "REGION", c25 = "REGION", regla = "Mismo codigo (1=Costa, 2=Sierra, 3=Selva)"),
    FACTOR_PRODUCTOR = list(c14 = c("FACTOR_PRODUCTOR", "FACTOR"), c25 = "FACTOR_PRODUCTOR", regla = "Ponderador: FACTOR_PRODUCTOR / FACTOR"),
    CODIGO = list(c14 = "CODIGO", c25 = "CODIGO", regla = "Mismo codigo (1=Persona Natural, 2=Empresa)"),
    P101 = list(c14 = "P101", c25 = "P101", regla = "Anios de experiencia independiente (ausente en 2018/2021)"),
    P102 = list(c14 = "P102", c25 = "P102", regla = "Parcelas trabajadas en el distrito (2023-2025)"),
    P103 = list(c14 = "P103", c25 = "P103", regla = "Parcelas trabajadas (2014-2022); marco segmento (2023-2025)"),
    P1201 = list(c14 = "P1201", c25 = "P1201", regla = "Parcelas trabajadas en 2018 (en 2023-25 es intencion de siembra)"),
    P104_ENT = list(c14 = c("P104_ENT", "P104_SUP_1", "P1202_ENT"), c25 = "P104_ENT", regla = "Superficie total UA entero en unidad declarada"),
    P104_DEC = list(c14 = c("P104_DEC", "P104_SUP_2", "P1202_DEC"), c25 = "P104_DEC", regla = "Superficie total UA decimal en unidad declarada"),
    P104_UM = list(c14 = c("P104_UM", "P1202_UM"), c25 = "P104_UM", regla = "Unidad de medida superficie UA (1=ha, 2=m2, 3=otra)"),
    P104_EQUIV_1 = list(c14 = c("P104_EQUIV_1", "P1202_EQUIV_1"), c25 = "P104_EQUIV_1", regla = "Equivalencia a ha entero (SIN P1215)"),
    P104_EQUIV_2 = list(c14 = c("P104_EQUIV_2", "P1202_EQUIV_2"), c25 = "P104_EQUIV_2", regla = "Equivalencia a ha decimal (SIN P1215)"),
    P104_SUP_ha = list(c14 = "P104_SUP_ha", c25 = "P104_SUP_ha", regla = "Superficie UA oficial en ha (solo fuente real en ha)"),
    P111_1 = list(c14 = c("P111_1", "P110_1", "P1215A_1"), c25 = "P111_1", regla = "Tenencia propietario de parcela"),
    P204_COD = list(c14 = "P204_COD", c25 = "P204_COD", regla = "Codigo oficial de cultivo cosechado"),
    P204_TIPO = list(c14 = "P204_TIPO", c25 = "P204_TIPO", regla = "1=Transitorio, 2=Perm. estacional, 3=Perm. continua"),
    P208 = list(c14 = "P208", c25 = "P208", regla = "Conduccion cultivo: 1=Homog., 2=Asoc., 3=Disp., 4=Vergel"),
    P212 = list(c14 = "P212", c25 = "P212", regla = "Procedencia del agua (solo auditoria estructural; excluida de X)"),
    P213 = list(c14 = "P213", c25 = "P213", regla = "Sistema de riego (solo auditoria estructural; excluida de X)"),
    P214 = list(c14 = "P214", c25 = "P214", regla = "Semilla certificada (solo cultivo transitorio TIPO=1)"),
    P217_SUP_1 = list(c14 = "P217_SUP_1", c25 = "P217_SUP_1", regla = "Superficie cosechada entero en unidad P104_UM"),
    P217_SUP_2 = list(c14 = "P217_SUP_2", c25 = "P217_SUP_2", regla = "Superficie cosechada decimal en unidad P104_UM"),
    P217_SUP_ha = list(c14 = "P217_SUP_ha", c25 = "P217_SUP_ha", regla = "Superficie cosechada oficial en ha (sin mezclar entero)"),
    P219_CANT_1 = list(c14 = "P219_CANT_1", c25 = "P219_CANT_1", regla = "Produccion cosechada cantidad entero en UM declarada (DOUBLE)"),
    P219_CANT_2 = list(c14 = "P219_CANT_2", c25 = "P219_CANT_2", regla = "Produccion cosechada cantidad decimal en milesimas 0..999 (DOUBLE)"),
    P219_EQUIV_KG = list(c14 = "P219_EQUIV_KG", c25 = "P219_EQUIV_KG", regla = "Equivalencia unitaria en kg de 1 UM declarada (DOUBLE)"),
    P220_1_VAL = list(c14 = "P220_1_VAL", c25 = "P220_1_VAL", regla = "Valor de venta del cultivo cosechado (S/)"),
    P220_1_CANT_1 = list(c14 = "P220_1_CANT_1", c25 = "P220_1_CANT_1", regla = "Cantidad vendida entero"),
    P234_COD = list(c14 = "P234_COD", c25 = "P234_COD", regla = "Codigo de cultivo en Cap 200E (llave exacta contra P204_COD)"),
    P236 = list(c14 = "P236", c25 = "P236", regla = "Uso de abono organico en el cultivo (Cap 200E)"),
    P238 = list(c14 = "P238", c25 = "P238", regla = "Uso de fertilizantes quimicos en el cultivo (Cap 200E)"),
    P240 = list(c14 = "P240", c25 = "P240", regla = "Uso de plaguicidas en el cultivo (Cap 200E)"),
    P301A_3 = list(c14 = "P301A_3", c25 = "P301A_3", regla = "Practica agricola: rotacion de cultivos"),
    P701 = list(c14 = "P701", c25 = "P701", regla = "Recibio capacitacion agropecuaria (ultimos 3 anios)"),
    P704 = list(c14 = "P704", c25 = "P704", regla = "Recibio asistencia tecnica (ultimos 3 anios)"),
    P707_1 = list(c14 = "P707_1", c25 = "P707_1", regla = "Utilizo informacion sobre precios de venta (12m)"),
    P801 = list(c14 = "P801", c25 = "P801", regla = "Pertenece a asociacion, cooperativa o comite"),
    P901 = list(c14 = "P901", c25 = "P901", regla = "Solicito credito agropecuario (ausente en 2021)"),
    P905 = list(c14 = "P905", c25 = "P905", regla = "Beneficiario de seguro agropecuario (ausente en 2021)"),
    P1001A_TOTAL = list(c14 = "P1001A_TOTAL", c25 = "P1001A_TOTAL", regla = "Gasto total exclusivo actividades agricolas (sin P1000_TOTAL)"),
    P1102 = list(c14 = "P1102", c25 = "P1102", regla = "Parentesco con productor agropecuario (1=Productor titular)"),
    P1103 = list(c14 = "P1103", c25 = "P1103", regla = "Sexo (1=Hombre, 2=Mujer)"),
    P1104_A = list(c14 = "P1104_A", c25 = "P1104_A", regla = "Edad en anios cumplidos"),
    P1105 = list(c14 = "P1105", c25 = "P1105", regla = "Nivel educativo alcanzado (1..10)"),
    P1106 = list(c14 = "P1106", c25 = "P1106", regla = "Idioma o lengua materna aprendida en la ninez (1..7)")
  )

  cols_double_p219 <- c("P219_CANT_1", "P219_CANT_2", "P219_EQUIV_KG")

  sql_expr_col <- function(candidatas, cols_disponibles, alias_final) {
    presentes <- intersect(candidatas, cols_disponibles)
    expr_raw <- if (length(presentes) == 0) {
      "CAST(NULL AS VARCHAR)"
    } else if (length(presentes) == 1) {
      sprintf("NULLIF(TRIM(\"%s\"), '')", presentes[1])
    } else {
      partes <- sprintf("NULLIF(TRIM(\"%s\"), '')", presentes)
      sprintf("COALESCE(%s)", paste(partes, collapse = ", "))
    }
    if (alias_final %in% cols_double_p219) {
      return(sprintf("TRY_CAST(%s AS DOUBLE) AS \"%s\"", expr_raw, alias_final))
    }
    sprintf("%s AS \"%s\"", expr_raw, alias_final)
  }

  nombres_cols <- names(especificacion)
  select_14_24 <- character(length(nombres_cols))
  select_2025  <- character(length(nombres_cols))
  reg_dic      <- vector("list", length(nombres_cols))

  for (i in seq_along(nombres_cols)) {
    col <- nombres_cols[i]
    spec <- especificacion[[col]]
    usadas_14 <- intersect(spec$c14, cols_14_24)
    usadas_25 <- intersect(spec$c25, cols_2025)

    if (length(usadas_14) == 0 || length(usadas_25) == 0) {
      stop(sprintf("Columna requerida '%s' ausente en alguna fuente.", col))
    }

    select_14_24[i] <- sql_expr_col(spec$c14, cols_14_24, col)
    select_2025[i]  <- sql_expr_col(spec$c25, cols_2025, col)

    reg_dic[[i]] <- data.frame(
      nro               = i,
      columna_unificada = col,
      origen_2014_2024  = paste(usadas_14, collapse = " + "),
      origen_2025       = paste(usadas_25, collapse = " + "),
      regla_verificada  = spec$regla,
      stringsAsFactors  = FALSE
    )
  }

  df_dic <- do.call(rbind, reg_dic)
  write.csv(df_dic, ruta_dic, row.names = FALSE, fileEncoding = "UTF-8")

  # 3. Ingesta en DuckDB por fases aisladas (libera 100% RAM entre fuentes, 3 GB max)
  if (file.exists(ruta_db)) file.remove(ruta_db)
  if (file.exists(paste0(ruta_db, ".wal"))) file.remove(paste0(ruta_db, ".wal"))

  tmp_duckdb_norm <- normalizePath(tmp_duckdb, winslash = "/", mustWork = FALSE)
  pq_14_24 <- gsub("'", "''", normalizePath(file.path(tmp_duckdb, "stage_14_24.parquet"), winslash = "/", mustWork = FALSE))
  pq_2025  <- gsub("'", "''", normalizePath(file.path(tmp_duckdb, "stage_2025.parquet"),  winslash = "/", mustWork = FALSE))

  config_duckdb <- function(cn) {
    DBI::dbExecute(cn, "PRAGMA threads=1;")
    DBI::dbExecute(cn, "PRAGMA memory_limit='3GB';")
    DBI::dbExecute(cn, "SET preserve_insertion_order=false;")
    DBI::dbExecute(cn, sprintf("PRAGMA temp_directory='%s';", tmp_duckdb_norm))
    DBI::dbExecute(cn, "CREATE OR REPLACE MACRO num(x) AS TRY_CAST(NULLIF(TRIM(CAST(x AS VARCHAR)), '') AS DOUBLE);")
  }

  t0 <- Sys.time()

  # Fase 1/4: Streaming ENA_2014_2024.csv en conexion aislada
  cat("1/4 Streaming ENA_2014_2024.csv -> Parquet temporal (conexion aislada, memory_limit=3GB)...\n")
  n_rej_14_24 <- local({
    c1 <- DBI::dbConnect(duckdb::duckdb(), dbdir = ":memory:")
    on.exit(try(DBI::dbDisconnect(c1, shutdown = TRUE), silent = TRUE), add = TRUE)
    config_duckdb(c1)
    DBI::dbExecute(c1, sprintf("
      COPY (
          SELECT
              %s
          FROM read_csv(
              '%s',
              header = true,
              all_varchar = true,
              null_padding = true,
              delim = ',',
              quote = '\"',
              escape = '\"',
              buffer_size = 8388608,
              store_rejects = true,
              rejects_scan = 'rej_scan_14_24',
              rejects_table = 'rej_err_14_24',
              parallel = false
          )
      ) TO '%s' (FORMAT PARQUET, COMPRESSION ZSTD, ROW_GROUP_SIZE 50000);
    ", paste(select_14_24, collapse = ",\n              "), ruta_14_24, pq_14_24))
    if (DBI::dbExistsTable(c1, "rej_err_14_24")) DBI::dbGetQuery(c1, "SELECT COUNT(*) n FROM rej_err_14_24;")$n else 0L
  })
  gc(verbose = FALSE)

  # Fase 2/4: Descompresion streaming de ENA_2025_consolidado.csv (gzip -> temp CSV)
  # Evita que el lector gzip de DuckDB retenga >2.7 GB de bloques descomprimidos en RAM
  cat("2/4 Descomprimiendo (streaming 8MB) y procesando ENA_2025_consolidado.csv -> Parquet temporal...\n")
  csv_2025_tmp <- file.path(tmp_duckdb, "ena_2025_uncompressed.csv")
  local({
    con_in  <- gzfile(ruta_2025, open = "rb")
    on.exit(close(con_in), add = TRUE)
    con_out <- file(csv_2025_tmp, open = "wb")
    on.exit(close(con_out), add = TRUE)
    repeat {
      buf <- readBin(con_in, what = "raw", n = 8L * 1024L * 1024L)
      if (length(buf) == 0L) break
      writeBin(buf, con_out)
    }
  })
  csv_2025_norm <- gsub("'", "''", normalizePath(csv_2025_tmp, winslash = "/", mustWork = TRUE))

  n_rej_2025 <- local({
    c2 <- DBI::dbConnect(duckdb::duckdb(), dbdir = ":memory:")
    on.exit(try(DBI::dbDisconnect(c2, shutdown = TRUE), silent = TRUE), add = TRUE)
    config_duckdb(c2)
    DBI::dbExecute(c2, sprintf("
      COPY (
          SELECT
              %s
          FROM read_csv(
              '%s',
              header = true,
              all_varchar = true,
              null_padding = true,
              delim = ',',
              quote = '\"',
              escape = '\"',
              buffer_size = 8388608,
              store_rejects = true,
              rejects_scan = 'rej_scan_2025',
              rejects_table = 'rej_err_2025',
              parallel = false
          )
      ) TO '%s' (FORMAT PARQUET, COMPRESSION ZSTD, ROW_GROUP_SIZE 50000);
    ", paste(select_2025, collapse = ",\n              "), csv_2025_norm, pq_2025))
    if (DBI::dbExistsTable(c2, "rej_err_2025")) DBI::dbGetQuery(c2, "SELECT COUNT(*) n FROM rej_err_2025;")$n else 0L
  })
  unlink(csv_2025_tmp)
  gc(verbose = FALSE)

  # Fase 3/4: Consolidacion final en ENA_2015_2025.duckdb desde los Parquet staged
  cat("3/4 Consolidando ena_2015_2025 en DuckDB y auditando P219/CODIGO...\n")
  con <- DBI::dbConnect(duckdb::duckdb(), dbdir = ruta_db)
  on.exit(try(DBI::dbDisconnect(con, shutdown = TRUE), silent = TRUE), add = TRUE, after = FALSE)
  on.exit(gc(verbose = FALSE), add = TRUE, after = TRUE)
  config_duckdb(con)

  n_raw_14_24 <- DBI::dbGetQuery(con, sprintf("SELECT COUNT(*) n FROM read_parquet('%s');", pq_14_24))$n
  n_raw_2025  <- DBI::dbGetQuery(con, sprintf("SELECT COUNT(*) n FROM read_parquet('%s');", pq_2025))$n

  df_rej <- data.frame(
    archivo          = c(ruta_14_24, ruta_2025),
    filas_cargadas   = c(n_raw_14_24, n_raw_2025),
    filas_rechazadas = c(n_rej_14_24, n_rej_2025),
    stringsAsFactors = FALSE
  )
  write.csv(df_rej, ruta_aud_rej, row.names = FALSE, fileEncoding = "UTF-8")

  # Auditoria completa de todos los anios (2014-2025) directamente sobre los Parquet staged
  aud_anios <- DBI::dbGetQuery(con, sprintf("
  SELECT
      CAST(num(ANIO) AS INTEGER) AS ANIO,
      COUNT(*) AS total_filas_brutas,
      SUM(CASE WHEN NSEGM IS NOT NULL AND ID_PROD IS NOT NULL AND UA IS NOT NULL THEN 1 ELSE 0 END) AS filas_llave_completa,
      ROUND(SUM(CASE WHEN NSEGM IS NOT NULL AND ID_PROD IS NOT NULL AND UA IS NOT NULL THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 2) AS pct_llave_ok,
      SUM(CASE WHEN ROUND(num(CODIGO)) = 1 THEN 1 ELSE 0 END) AS filas_codigo_1_natural,
      SUM(CASE WHEN ROUND(num(CODIGO)) = 2 THEN 1 ELSE 0 END) AS filas_codigo_2_empresa,
      CASE WHEN CAST(num(ANIO) AS INTEGER) = 2014 THEN 'Excluido (sin sup/kg reales ni P220_1_VAL)' ELSE 'Incluido en serie homogenea 2015-2025' END AS estado_serie
  FROM read_parquet(['%s', '%s'])
  GROUP BY 1
  ORDER BY 1;
  ", pq_14_24, pq_2025))
  write.csv(aud_anios, ruta_aud_anios, row.names = FALSE, fileEncoding = "UTF-8")

  # Crear tabla definitiva 2015-2025 en dos inserciones ligeras con CHECKPOINT
  DBI::dbExecute(con, "DROP TABLE IF EXISTS ena_2015_2025;")
  DBI::dbExecute(con, sprintf("
  CREATE TABLE ena_2015_2025 AS
  SELECT * FROM read_parquet('%s') WHERE CAST(num(ANIO) AS INTEGER) >= 2015;
  ", pq_14_24))
  DBI::dbExecute(con, "CHECKPOINT;")

  DBI::dbExecute(con, sprintf("
  INSERT INTO ena_2015_2025
  SELECT * FROM read_parquet('%s') WHERE CAST(num(ANIO) AS INTEGER) >= 2015;
  ", pq_2025))
  DBI::dbExecute(con, "CHECKPOINT;")

  # Auditoria forense de P219_CANT_1, P219_CANT_2, P219_EQUIV_KG y micro-superficies por anio
  aud_p219 <- DBI::dbGetQuery(con, "
  SELECT
      CAST(num(ANIO) AS INTEGER) AS ANIO,
      SUM(CASE WHEN ROUND(num(CODIGO)) = 2 THEN 1 ELSE 0 END) AS filas_codigo_2,
      COUNT(P219_CANT_1) AS n_cant1,
      ROUND(MIN(P219_CANT_1), 2) AS cant1_min,
      ROUND(QUANTILE_CONT(P219_CANT_1, 0.99), 2) AS cant1_p99,
      ROUND(MAX(P219_CANT_1), 2) AS cant1_max,
      SUM(CASE WHEN P219_CANT_1 >= 9999999 THEN 1 ELSE 0 END) AS cant1_cent_9999999,
      COUNT(P219_CANT_2) AS n_cant2,
      ROUND(MIN(P219_CANT_2), 2) AS cant2_min,
      ROUND(QUANTILE_CONT(P219_CANT_2, 0.99), 2) AS cant2_p99,
      ROUND(MAX(P219_CANT_2), 2) AS cant2_max,
      SUM(CASE WHEN P219_CANT_2 >= 999 THEN 1 ELSE 0 END) AS cant2_cent_999,
      COUNT(P219_EQUIV_KG) AS n_equiv,
      ROUND(QUANTILE_CONT(P219_EQUIV_KG, 0.50), 2) AS equiv_p50,
      ROUND(QUANTILE_CONT(P219_EQUIV_KG, 0.99), 2) AS equiv_p99,
      ROUND(MAX(P219_EQUIV_KG), 2) AS equiv_max,
      SUM(CASE WHEN P219_EQUIV_KG > 1000 THEN 1 ELSE 0 END) AS equiv_gt_1000
  FROM ena_2015_2025
  GROUP BY 1
  ORDER BY 1;
  ")

  # Verificar origen de micro-superficies P217 < 0.0001 ha en 2018 (crudo INEI vs bug de formula)
  aud_micro_2018 <- DBI::dbGetQuery(con, "
  WITH p_ua AS (
      SELECT ANIO, CCDD, CCPP, CCDI, NSEGM, ID_PROD, UA,
             MAX(num(P104_EQUIV_1) + COALESCE(num(P104_EQUIV_2), 0.0) / 10000.0) AS EQUIV_UA
      FROM ena_2015_2025
      WHERE CAST(num(ANIO) AS INTEGER) = 2018
      GROUP BY 1, 2, 3, 4, 5, 6, 7
  )
  SELECT
      COUNT(*) AS n_micro_2018_lt_1m2,
      SUM(CASE WHEN num(c.P217_SUP_1) = 0 AND num(c.P217_SUP_2) > 0 THEN 1 ELSE 0 END) AS con_entero_0_en_crudo_inei
  FROM ena_2015_2025 c
  INNER JOIN p_ua p
      ON c.ANIO = p.ANIO AND c.CCDD IS NOT DISTINCT FROM p.CCDD
     AND c.CCPP IS NOT DISTINCT FROM p.CCPP AND c.CCDI IS NOT DISTINCT FROM p.CCDI
     AND c.NSEGM = p.NSEGM AND c.ID_PROD = p.ID_PROD AND c.UA = p.UA
  WHERE CAST(num(c.ANIO) AS INTEGER) = 2018
    AND ROUND(num(c.RESFIN)) = 1
    AND ROUND(num(c.P204_TIPO)) IN (1, 2, 3)
    AND c.P219_EQUIV_KG > 0 AND c.P219_EQUIV_KG < 9999999
    AND (num(c.P217_SUP_1) + COALESCE(num(c.P217_SUP_2), 0.0) / 1000.0) * p.EQUIV_UA > 0
    AND (num(c.P217_SUP_1) + COALESCE(num(c.P217_SUP_2), 0.0) / 1000.0) * p.EQUIV_UA < 0.0001;
  ")

  aud_p219$nota_micro_2018 <- ifelse(
    aud_p219$ANIO == 2018L,
    sprintf("%d filas <1m2 originadas en crudo INEI (P217_SUP_1=0, m2: %d/%d)",
            aud_micro_2018$n_micro_2018_lt_1m2,
            aud_micro_2018$con_entero_0_en_crudo_inei,
            aud_micro_2018$n_micro_2018_lt_1m2),
    ""
  )
  write.csv(aud_p219, ruta_aud_p219, row.names = FALSE, fileEncoding = "UTF-8")

  # Verificar tipos DOUBLE en DuckDB y ausencia de CODIGO=2 en 2021-2023 en crudo
  tipos_db <- DBI::dbGetQuery(con, "DESCRIBE ena_2015_2025;")
  tipos_p219 <- tipos_db$column_type[match(cols_double_p219, tipos_db$column_name)]
  stopifnot(all(tipos_p219 == "DOUBLE"))
  stopifnot(all(aud_p219$filas_codigo_2[aud_p219$ANIO %in% c(2021L, 2022L, 2023L)] == 0))

  n_final <- DBI::dbGetQuery(con, "SELECT COUNT(*) n FROM ena_2015_2025;")$n
  t_total <- round(as.numeric(difftime(Sys.time(), t0, units = "secs")), 2)

  # 4. Candados de verificacion automatica (Assertions) ------------------------
  stopifnot(n_raw_14_24 == 3843598)
  stopifnot(n_raw_2025 == 2445214)
  stopifnot(n_rej_14_24 == 0, n_rej_2025 == 0)
  stopifnot(n_final == (3843598 + 2445214 - 196962))

  cat("\n==============================================================================\n")
  cat("       AUDITORIA DE UNIFICACION LIMPIA Y RECHAZOS CSV (SCRIPT 01)             \n")
  cat("==============================================================================\n")
  cat(sprintf("Tiempo total:                      %s segundos\n", t_total))
  cat(sprintf("Rechazos CSV 2014-2024 / 2025:     %d / %d\n", n_rej_14_24, n_rej_2025))
  cat(sprintf("Filas cargadas serie 2015-2025:    %s (%d columnas verificadas)\n",
              format(n_final, big.mark = ","), length(nombres_cols)))
  cat(sprintf("Confirmado CODIGO=2 en 2021-2023:  0 filas en fuente INEI\n"))
  cat(sprintf("Micro-superficies 2018 (<1 m2):    %d casos (todos con P217_SUP_1=0 en crudo INEI -> se anulan en 02)\n",
              aud_micro_2018$n_micro_2018_lt_1m2))
  print(aud_p219[, c("ANIO", "filas_codigo_2", "cant1_min", "cant1_p99", "cant1_max", "cant2_min", "cant2_p99", "cant2_max", "equiv_gt_1000")], row.names = FALSE)
  cat("==============================================================================\n")

  c(
    db                 = ruta_db,
    diccionario        = ruta_dic,
    auditoria_anios    = ruta_aud_anios,
    auditoria_rechazos = ruta_aud_rej,
    auditoria_p219     = ruta_aud_p219
  )
}
