# ==============================================================================
# DIAGNOSTICO ENA 2014-2025 - SCRIPT 01
# Fase A: Streaming de columnas relevantes desde CSV crudos -> Parquet cache en diagnosticos/cache/
#         (memory_limit='3GB', sin cargar CSV completos en R, solo lectura sobre data/raw/)
# Fase B: TAREA 1 - Inventario exhaustivo por variable x anio (2014-2025)
# Salida: diagnosticos/salidas/inventario_variable_anio.csv
# ==============================================================================

library(DBI)
library(duckdb)
library(data.table)

t0 <- Sys.time()
dir.create("diagnosticos/salidas", showWarnings = FALSE, recursive = TRUE)
dir.create("diagnosticos/cache", showWarnings = FALSE, recursive = TRUE)

ruta_14_24 <- "data/raw/ENA_2014_2024.csv"
ruta_2025  <- "data/raw/ENA_2025_consolidado.csv"
pq_14_24   <- "diagnosticos/cache/raw_2014_2024_diag.parquet"
pq_2025    <- "diagnosticos/cache/raw_2025_diag.parquet"

limpiar_header <- function(linea) {
  linea <- sub("^\ufeff", "", linea)
  cols <- scan(text = linea, sep = ",", what = character(), quiet = TRUE)
  trimws(cols)
}

con14 <- file(ruta_14_24, open = "r", encoding = "UTF-8")
cols_14_24 <- tryCatch(limpiar_header(readLines(con14, n = 1, warn = FALSE)), finally = close(con14))

con25 <- gzfile(ruta_2025, open = "rt", encoding = "UTF-8")
cols_2025 <- tryCatch(limpiar_header(readLines(con25, n = 1, warn = FALSE)), finally = close(con25))

# Lista exhaustiva de columnas a preservar en cache de diagnostico
cols_stage <- unique(c(
  # Identificadores, geografia, diseno muestral y metadatos
  "ANIO", "CCDD", "CCPP", "CCDI", "NOMBREDD", "REGION", "DOMINIO", "ESTRATO", "TipoMuestra",
  "CODIGO", "RESFIN", "NSEGM", "CONGLOMERADO", "CONGLOME", "NSELUA", "ID_PROD", "UA",
  "FACTOR", "FACTOR_PRODUCTOR", "FACTOR_SUPERFICIE", "MODULO_ORIGEN", "ARCHIVO_ORIGEN", "FILA_ORIGEN",
  # OMICAP (para trazabilidad de modulo en 2014-2024)
  "OMICAP100A_01", "OMICAP100A_03", "OMICAP100A_04", "OMICAP100B_01", "OMICAP100B_02",
  "OMICAP200", "OMICAP200_00", "OMICAP200_01", "OMICAP200_02", "OMICAP200_03", "OMICAP200_04", "OMICAP200_05",
  "OMICAP300", "OMICAP700", "OMICAP800", "OMICAP900", "OMICAP1000", "OMICAP1100",
  "OMICAP1200", "OMICAP1200B_ME", "OMICAP1200_IS",
  # Cap 100 (Experiencia, parcelas, superficie, tenencia)
  "P101", "P101A", "P102", "P102_1", "P102_2", "P102_N", "P103", "P103_EE", "P103_N", "P14_TOTPARCELAS",
  "P104_ENT", "P104_DEC", "P104_SUP_1", "P104_SUP_2", "P104_UM", "P104_COD", "P104_O",
  "P104_EQUIV_1", "P104_EQUIV_2", "P104_SUP_ha",
  "P105", "P105_N", "P105_SUP_1", "P105_SUP_2", "P105_EQUIV_1", "P105_EQUIV_2", "P105_SUP_ha",
  "P110_1", "P110_2", "P110_3", "P110_4", "P110_5",
  "P111", "P111_1", "P111_2", "P111_3", "P111_4", "P111_5", "P112",
  # Cap 1200 (2018 parcelas/sup/tenencia + Maquinaria P1206 + Intencion siembra)
  "P1201", "P1201_EE", "P1201_N",
  "P1202_ENT", "P1202_DEC", "P1202_UM", "P1202_O", "P1202_EQUIV_1", "P1202_EQUIV_2",
  "P1202_COD", "P1202_NOM", "P1202_TIPO",
  "P1206", "P1206_SUP_1", "P1206_SUP_2", "P1206A", "P1206B",
  "P1215_SUP_1", "P1215_SUP_2", "P1215_SUP_1_HEC", "P1215_SUP_2_HEC",
  "P1215A_1", "P1215A_2", "P1215A_3", "P1215A_4", "P1215A_5",
  # Cap 200AB (Cultivos, cosecha, conduccion, riego, semilla, superficie, produccion, destino)
  "P202", "P203", "P204_COD", "P204_NOM", "P204_TIPO",
  "P205_N", "P205_TOT", "P206_INI_MES", "P206_INI_ANIO", "P207_FIN_MES", "P207_FIN_ANIO",
  "P208", "P212", "P213", "P214", "P215", "P216_1", "P216_2", "P216_3", "P216_4",
  "P217_SUP_1", "P217_SUP_2", "P217_SUP_ha", "P218", "P218A", "P218B",
  "P219_CANT_1", "P219_CANT_2", "P219_EQUIV_KG", "P219_UM", "P219_UM_COD",
  "P220_1", "P220_1_CANT_1", "P220_1_CANT_2", "P220_1_PREC_1", "P220_1_PREC_2", "P220_1_PRE_KG", "P220_1_VAL",
  "P220_2", "P220_2_ENT", "P220_2_DEC", "P220_2_VAL",
  "P220_3", "P220_3_ENT", "P220_3_DEC",
  "P220_3A", "P220_3A_ENT", "P220_3A_DEC",
  "P220_3B", "P220_3B_ENT", "P220_3B_DEC", "P220_3B_VAL",
  "P220_4", "P220_4_ENT", "P220_5", "P220_5_ENT", "P220_6", "P220_6_ENT", "P220_7", "P220_7_ENT",
  "P220_8_ENT", "P220_9_ENT", "P220_10_ENT", "P220_11_ENT", "P220_12_ENT",
  # Cap 200E (Insumos)
  "P234_N", "P234_COD", "P234_NOM", "P234_TIPO", "P236", "P238", "P240",
  # Cap 300, 700, 800, 900, 1000, 1100
  "P301A_3", "P701", "P704", "P707_1", "P801", "P901", "P905",
  "P1001A_TOTAL", "P1000_TOTAL",
  "P1100", "P1102", "P1103", "P1104_A", "P1104_B", "P1105", "P1106"
))

tmp_duck <- file.path(tempdir(), "diag_duck_01")
dir.create(tmp_duck, showWarnings = FALSE, recursive = TRUE)
on.exit(unlink(tmp_duck, recursive = TRUE), add = TRUE)
tmp_duck_norm <- gsub("'", "''", normalizePath(tmp_duck, winslash = "/", mustWork = FALSE))

config_duck <- function(cn) {
  dbExecute(cn, "PRAGMA threads=2;")
  dbExecute(cn, "PRAGMA memory_limit='3GB';")
  dbExecute(cn, "SET preserve_insertion_order=false;")
  dbExecute(cn, sprintf("PRAGMA temp_directory='%s';", tmp_duck_norm))
}

build_select <- function(cols_target, cols_avail, src_label) {
  exprs <- vapply(cols_target, function(col) {
    if (col %in% cols_avail) {
      sprintf("NULLIF(TRIM(\"%s\"), '') AS \"%s\"", col, col)
    } else {
      sprintf("CAST(NULL AS VARCHAR) AS \"%s\"", col)
    }
  }, character(1))
  c(sprintf("'%s' AS \"__FUENTE_CSV__\"", src_label), exprs)
}

# 1. Stage ENA_2014_2024.csv si no existe cache
if (!file.exists(pq_14_24)) {
  cat("1/3 Streaming ENA_2014_2024.csv -> cache Parquet...\n")
  c1 <- dbConnect(duckdb(), dbdir = ":memory:")
  config_duck(c1)
  sel14 <- paste(build_select(cols_stage, cols_14_24, "ENA_2014_2024.csv"), collapse = ",\n      ")
  pq14_norm <- gsub("'", "''", normalizePath(pq_14_24, winslash = "/", mustWork = FALSE))
  dbExecute(c1, sprintf("
    COPY (
      SELECT %s
      FROM read_csv(
        '%s',
        header = true,
        all_varchar = true,
        null_padding = true,
        delim = ',',
        quote = '\"',
        escape = '\"',
        buffer_size = 8388608,
        parallel = false
      )
    ) TO '%s' (FORMAT PARQUET, COMPRESSION ZSTD, ROW_GROUP_SIZE 50000);
  ", sel14, ruta_14_24, pq14_norm))
  dbDisconnect(c1, shutdown = TRUE)
  gc(verbose = FALSE)
} else {
  cat("1/3 Cache raw_2014_2024_diag.parquet ya existe.\n")
}

# 2. Stage ENA_2025_consolidado.csv (GZIP -> temp CSV streaming -> Parquet)
if (!file.exists(pq_2025)) {
  cat("2/3 Descomprimiendo (streaming 8MB) y procesando ENA_2025_consolidado.csv -> cache Parquet...\n")
  csv_2025_tmp <- file.path(tmp_duck, "ena_2025_uncomp.csv")
  local({
    con_in <- gzfile(ruta_2025, open = "rb")
    on.exit(close(con_in), add = TRUE)
    con_out <- file(csv_2025_tmp, open = "wb")
    on.exit(close(con_out), add = TRUE)
    repeat {
      buf <- readBin(con_in, what = "raw", n = 8L * 1024L * 1024L)
      if (length(buf) == 0L) break
      writeBin(buf, con_out)
    }
  })
  csv25_norm <- gsub("'", "''", normalizePath(csv_2025_tmp, winslash = "/", mustWork = TRUE))
  pq25_norm  <- gsub("'", "''", normalizePath(pq_2025, winslash = "/", mustWork = FALSE))
  c2 <- dbConnect(duckdb(), dbdir = ":memory:")
  config_duck(c2)
  sel25 <- paste(build_select(cols_stage, cols_2025, "ENA_2025_consolidado.csv"), collapse = ",\n      ")
  dbExecute(c2, sprintf("
    COPY (
      SELECT %s
      FROM read_csv(
        '%s',
        header = true,
        all_varchar = true,
        null_padding = true,
        delim = ',',
        quote = '\"',
        escape = '\"',
        buffer_size = 8388608,
        parallel = false
      )
    ) TO '%s' (FORMAT PARQUET, COMPRESSION ZSTD, ROW_GROUP_SIZE 50000);
  ", sel25, csv25_norm, pq25_norm))
  dbDisconnect(c2, shutdown = TRUE)
  unlink(csv_2025_tmp)
  gc(verbose = FALSE)
} else {
  cat("2/3 Cache raw_2025_diag.parquet ya existe.\n")
}

cat(sprintf("Staging completado en %.1f s.\n", as.numeric(difftime(Sys.time(), t0, units = "secs"))))

# ==============================================================================
# FASE B: TAREA 1 - Inventario por variable x anio (2014-2025)
# ==============================================================================
cat("3/3 Calculando inventario variable x anio (Tarea 1)...\n")

con <- dbConnect(duckdb(), dbdir = ":memory:")
on.exit(try(dbDisconnect(con, shutdown = TRUE), silent = TRUE), add = TRUE)
config_duck(con)

pq14_norm <- gsub("'", "''", normalizePath(pq_14_24, winslash = "/", mustWork = TRUE))
pq25_norm <- gsub("'", "''", normalizePath(pq_2025, winslash = "/", mustWork = TRUE))

dbExecute(con, sprintf("
  CREATE TEMP VIEW v_raw AS
  SELECT *, CAST(TRY_CAST(ANIO AS DOUBLE) AS INTEGER) AS ANIO_INT
  FROM read_parquet(['%s', '%s']);
", pq14_norm, pq25_norm))

# Verificar conteos por anio y fuente
anios_df <- dbGetQuery(con, "
  SELECT ANIO_INT AS anio, __FUENTE_CSV__ AS fuente, COUNT(*) AS n_total
  FROM v_raw
  GROUP BY 1, 2
  ORDER BY 1, 2;
")
print(anios_df)
anios <- sort(unique(anios_df$anio[!is.na(anios_df$anio)]))

# Cargar metadatos de capitulo/modulo desde diccionario unificado
dic_uni <- fread("data/raw/diccionario_variables_unificadas_2014_2025.csv", encoding = "UTF-8")
map_cap <- setNames(dic_uni$archivos_diccionario_2025, dic_uni$codigo_columna_unificada)

# Definir catalogo de variables a inventariar (32 del estudio + adicionales + auxiliares)
vars_estudio_32 <- c(
  "ORIENTACION_MERCADO", "P104_ENT", "P217_SUP_ha", "P219_EQUIV_KG", "P103", "P111_1",
  "P204_TIPO", "P208", "P212", "P213", "P214", "P236", "P238", "P240", "P301A_3",
  "P1206", "P701", "P704", "P707_1", "P801", "P901", "P905", "P1001A_TOTAL",
  "P1103", "P1104_A", "P1105", "P1106", "P101", "REGION", "ESTRATO", "CCDD", "ANIO"
)

vars_adicionales <- c(
  "CODIGO", "RESFIN", "NSEGM", "CONGLOMERADO", "CONGLOME", "NSELUA", "ID_PROD", "UA",
  "FACTOR", "FACTOR_PRODUCTOR", "FACTOR_SUPERFICIE", "MODULO_ORIGEN", "ARCHIVO_ORIGEN"
)

vars_auxiliares <- c(
  # Derivacion target / ventas
  "P220_1", "P220_1_CANT_1", "P220_1_CANT_2", "P220_1_VAL", "P220_1_PRE_KG",
  "P220_2", "P220_2_ENT", "P220_3", "P220_3_ENT", "P220_3A", "P220_3A_ENT",
  "P220_3B", "P220_3B_ENT", "P220_3B_VAL", "P220_4", "P220_4_ENT",
  "P220_5", "P220_5_ENT", "P220_6", "P220_6_ENT", "P220_7", "P220_7_ENT",
  # Superficie P104_* y homologas 2018 (P1202_*) y parcelas (P102, P1201, P105*)
  "P104_DEC", "P104_SUP_1", "P104_SUP_2", "P104_UM", "P104_COD", "P104_O",
  "P104_EQUIV_1", "P104_EQUIV_2", "P104_SUP_ha",
  "P102", "P102_N", "P103_EE", "P103_N", "P1201",
  "P1202_ENT", "P1202_DEC", "P1202_UM", "P1202_EQUIV_1", "P1202_EQUIV_2",
  "P105", "P105_N", "P105_SUP_1", "P105_SUP_2", "P105_EQUIV_1", "P105_EQUIV_2", "P105_SUP_ha",
  # Tenencia homologas
  "P110_1", "P111", "P1215A_1",
  # Superficie cosechada P217_* y produccion P219_*
  "P217_SUP_1", "P217_SUP_2",
  "P219_CANT_1", "P219_CANT_2", "P219_UM", "P219_UM_COD",
  # Llaves de cultivo, fechas cosecha, Cap 200E, Cap 1000, Cap 1100
  "P202", "P203", "P204_COD", "P206_INI_MES", "P206_INI_ANIO", "P207_FIN_MES", "P207_FIN_ANIO",
  "P215", "P216_3", "P234_COD", "P1000_TOTAL", "P1102", "P1206_SUP_1", "P1206A", "DOMINIO"
)

vars_all <- unique(c(vars_estudio_32, vars_adicionales, vars_auxiliares))

# Clasificacion de tipo de analisis (numerica vs categorica vs id)
vars_numericas <- c(
  "P104_ENT", "P104_DEC", "P104_SUP_1", "P104_SUP_2", "P104_EQUIV_1", "P104_EQUIV_2", "P104_SUP_ha",
  "P1202_ENT", "P1202_DEC", "P1202_EQUIV_1", "P1202_EQUIV_2",
  "P105_SUP_1", "P105_SUP_2", "P105_EQUIV_1", "P105_EQUIV_2", "P105_SUP_ha",
  "P217_SUP_1", "P217_SUP_2", "P217_SUP_ha",
  "P219_CANT_1", "P219_CANT_2", "P219_EQUIV_KG",
  "P220_1_CANT_1", "P220_1_CANT_2", "P220_1_VAL", "P220_1_PRE_KG",
  "P220_2_ENT", "P220_3_ENT", "P220_3A_ENT", "P220_3B_ENT", "P220_3B_VAL",
  "P220_4_ENT", "P220_5_ENT", "P220_6_ENT", "P220_7_ENT",
  "P101", "P102", "P103", "P103_EE", "P1201", "P1206_SUP_1",
  "P1001A_TOTAL", "P1000_TOTAL", "P1104_A",
  "FACTOR", "FACTOR_PRODUCTOR", "FACTOR_SUPERFICIE"
)

vars_ids <- c("NSEGM", "CONGLOMERADO", "CONGLOME", "NSELUA", "ID_PROD", "UA", "P105", "P105_N", "P203", "P204_COD", "P234_COD")

get_nivel <- function(v) {
  if (v %in% c("ANIO", "CCDD", "REGION", "DOMINIO", "ESTRATO", "CODIGO", "RESFIN",
               "NSEGM", "CONGLOMERADO", "CONGLOME", "NSELUA", "ID_PROD", "UA",
               "FACTOR", "FACTOR_PRODUCTOR", "FACTOR_SUPERFICIE", "MODULO_ORIGEN", "ARCHIVO_ORIGEN")) {
    return("llave/diseno (todos los modulos; nivel depende de fila)")
  }
  if (grepl("^P101|^P102|^P103|^P104|^P1201|^P1202|^P301|^P701|^P704|^P707|^P801|^P901|^P905|^P1000|^P1001", v)) {
    return("productor (UA)")
  }
  if (grepl("^P105|^P110_|^P111_|^P111$|^P1215|^P202", v)) {
    return("parcela")
  }
  if (v %in% c("ORIENTACION_MERCADO") || grepl("^P203|^P204|^P205|^P206|^P207|^P208|^P212|^P213|^P214|^P215|^P216|^P217|^P219|^P220|^P234|^P236|^P238|^P240", v)) {
    return("cultivo (Cap200AB/200E)")
  }
  if (grepl("^P110", v)) {
    return("persona del hogar (Cap1100; P1102=1 productor titular)")
  }
  if (grepl("^P1206", v)) {
    return("productor (UA) [2025 Cap1200B_ME] / parcela-cultivo [2018]")
  }
  "otro"
}

get_capitulo <- function(v) {
  if (v == "ORIENTACION_MERCADO") return("Derivada (Cap200AB: P220_1 / P220_1_CANT_1 / P220_1_VAL)")
  if (v %in% names(map_cap) && !is.na(map_cap[[v]]) && nzchar(map_cap[[v]])) {
    s <- map_cap[[v]]
    if (nchar(s) > 120) return("Todos los capitulos (Caratula / Llave comun)")
    return(s)
  }
  if (v %in% c("CONGLOMERADO", "CONGLOME", "NSELUA", "FACTOR", "DOMINIO")) return("Caratula / Llave comun (2014-2022)")
  if (v %in% c("MODULO_ORIGEN", "ARCHIVO_ORIGEN")) return("Metadato consolidacion 2025")
  if (v == "FACTOR_SUPERFICIE") return("Cap100A / Cap200AB (factor de superficie)")
  if (grepl("^P1202|^P1215", v)) return("Cap1200 (2018: superficie/tenencia)")
  if (grepl("^P110_|^P111$", v)) return("Cap100A/B (tenencia 2014-2022)")
  if (grepl("^P220_", v)) return("Cap200AB (destino produccion)")
  if (grepl("^P104_", v)) return("Cap100A (superficie UA)")
  if (grepl("^P105", v)) return("Cap100A/B / Cap200AB (parcela)")
  if (grepl("^P1206", v)) return("Cap1200B_ME (maquinaria 2025) / Cap1200 (2018)")
  "Sin mapeo directo 2025"
}

# Precalcular MODULO_ORIGEN predominante en 2025 para cada columna presente en 2025
mod_2025_map <- list()
for (v in intersect(vars_all, cols_2025)) {
  if (v %in% c("MODULO_ORIGEN", "ARCHIVO_ORIGEN", "ANIO")) next
  q_mod <- sprintf("
    SELECT MODULO_ORIGEN, COUNT(*) AS n
    FROM v_raw
    WHERE ANIO_INT = 2025 AND \"%s\" IS NOT NULL
    GROUP BY 1 ORDER BY 2 DESC LIMIT 5;
  ", v)
  dm <- dbGetQuery(con, q_mod)
  if (nrow(dm) > 0) {
    mod_2025_map[[v]] <- paste0(dm$MODULO_ORIGEN, "(", dm$n, ")", collapse = "; ")
  }
}

res_list <- vector("list", length(vars_all))

for (idx in seq_along(vars_all)) {
  v <- vars_all[idx]
  grp <- if (v %in% vars_estudio_32) "estudio_32" else if (v %in% vars_adicionales) "adicional" else "auxiliar"
  tipo_a <- if (v %in% vars_numericas) "numerica" else if (v %in% vars_ids) "identificador" else "categorica"
  cap_txt <- get_capitulo(v)
  niv_txt <- get_nivel(v)
  mod25_txt <- if (!is.null(mod_2025_map[[v]])) mod_2025_map[[v]] else ""

  if (v == "ORIENTACION_MERCADO") {
    # Derivada: definida sobre filas con info en P220_1 o P220_1_CANT_1 o P220_1_VAL
    q <- "
      WITH d AS (
        SELECT
          ANIO_INT AS anio,
          CASE
            WHEN P220_1 IS NULL AND P220_1_CANT_1 IS NULL AND P220_1_VAL IS NULL THEN NULL
            WHEN COALESCE(TRY_CAST(P220_1_VAL AS DOUBLE), 0) > 0
              OR COALESCE(TRY_CAST(P220_1_CANT_1 AS DOUBLE), 0) > 0
              OR TRY_CAST(P220_1 AS DOUBLE) = 1 THEN '1'
            ELSE '0'
          END AS val
        FROM v_raw
      )
      SELECT
        anio,
        COUNT(*) AS n_total,
        COUNT(val) AS n_no_nulo,
        ROUND((COUNT(*) - COUNT(val)) * 100.0 / COUNT(*), 2) AS pct_na,
        COUNT(DISTINCT val) AS n_distintos,
        SUM(CASE WHEN val = '1' THEN 1 ELSE 0 END) AS n_1,
        SUM(CASE WHEN val = '0' THEN 1 ELSE 0 END) AS n_0
      FROM d
      GROUP BY 1 ORDER BY 1;
    "
    df <- as.data.table(dbGetQuery(con, q))
    df[, `:=`(
      variable = v,
      grupo = grp,
      existe_columna_csv_crudo = FALSE,
      nombre_exacto_csv = ifelse(anio <= 2024, "Derivada(P220_1,P220_1_CANT_1,P220_1_VAL)", "Derivada(P220_1_CANT_1,P220_1_VAL)"),
      capitulo_modulo = cap_txt,
      modulos_2025_observados = "Cap200AB",
      nivel_fila = niv_txt,
      tipo_analisis = "categorica",
      categorias_conteo = sprintf("0: %d | 1: %d", n_0, n_1),
      min = NA_real_, p1 = NA_real_, p25 = NA_real_, mediana = NA_real_, p75 = NA_real_, p99 = NA_real_, max = NA_real_
    )]
    df[, c("n_1", "n_0") := NULL]
    res_list[[idx]] <- df
    next
  }

  # Columnas reales en CSV crudo
  in_14 <- v %in% cols_14_24
  in_25 <- v %in% cols_2025

  if (tipo_a == "numerica") {
    q <- sprintf("
      WITH d AS (
        SELECT ANIO_INT AS anio, \"%s\" AS raw_v, TRY_CAST(\"%s\" AS DOUBLE) AS num_v
        FROM v_raw
      )
      SELECT
        anio,
        COUNT(*) AS n_total,
        COUNT(raw_v) AS n_no_nulo,
        ROUND((COUNT(*) - COUNT(raw_v)) * 100.0 / COUNT(*), 2) AS pct_na,
        COUNT(DISTINCT raw_v) AS n_distintos,
        ROUND(MIN(num_v), 4) AS min,
        ROUND(QUANTILE_CONT(num_v, 0.01), 4) AS p1,
        ROUND(QUANTILE_CONT(num_v, 0.25), 4) AS p25,
        ROUND(QUANTILE_CONT(num_v, 0.50), 4) AS mediana,
        ROUND(QUANTILE_CONT(num_v, 0.75), 4) AS p75,
        ROUND(QUANTILE_CONT(num_v, 0.99), 4) AS p99,
        ROUND(MAX(num_v), 4) AS max
      FROM d
      GROUP BY 1 ORDER BY 1;
    ", v, v)
    df <- as.data.table(dbGetQuery(con, q))
    df[, categorias_conteo := ""]
  } else {
    # Categorica o identificador: conteos basicos + distribucion de categorias por anio
    q_base <- sprintf("
      SELECT
        ANIO_INT AS anio,
        COUNT(*) AS n_total,
        COUNT(\"%s\") AS n_no_nulo,
        ROUND((COUNT(*) - COUNT(\"%s\")) * 100.0 / COUNT(*), 2) AS pct_na,
        COUNT(DISTINCT \"%s\") AS n_distintos
      FROM v_raw
      GROUP BY 1 ORDER BY 1;
    ", v, v, v)
    df <- as.data.table(dbGetQuery(con, q_base))

    if (tipo_a == "categorica") {
      q_cat <- sprintf("
        SELECT ANIO_INT AS anio, \"%s\" AS val, COUNT(*) AS n
        FROM v_raw
        WHERE \"%s\" IS NOT NULL
        GROUP BY 1, 2
        ORDER BY 1, 3 DESC, 2;
      ", v, v)
      dcat <- as.data.table(dbGetQuery(con, q_cat))
      if (nrow(dcat) > 0) {
        cat_agg <- dcat[, {
          if (.N <= 60L) {
            list(categorias_conteo = paste0(val, ": ", n, collapse = " | "))
          } else {
            top30 <- .SD[1:30]
            list(categorias_conteo = paste0(
              paste0(top30$val, ": ", top30$n, collapse = " | "),
              sprintf(" | ... [+%d categorias; total %d distintas]", .N - 30L, .N)
            ))
          }
        }, by = anio]
        df <- merge(df, cat_agg, by = "anio", all.x = TRUE)
        df[is.na(categorias_conteo), categorias_conteo := ""]
      } else {
        df[, categorias_conteo := ""]
      }
    } else {
      # Identificador de alta cardinalidad: solo ejemplo top 5
      df[, categorias_conteo := sprintf("[ID/Alta cardinalidad: %d valores distintos]", n_distintos)]
    }

    df[, `:=`(min = NA_real_, p1 = NA_real_, p25 = NA_real_, mediana = NA_real_, p75 = NA_real_, p99 = NA_real_, max = NA_real_)]
  }

  df[, `:=`(
    variable = v,
    grupo = grp,
    existe_columna_csv_crudo = ifelse(anio <= 2024, in_14, in_25),
    nombre_exacto_csv = ifelse(ifelse(anio <= 2024, in_14, in_25), v, NA_character_),
    capitulo_modulo = cap_txt,
    modulos_2025_observados = mod25_txt,
    nivel_fila = niv_txt,
    tipo_analisis = tipo_a
  )]
  res_list[[idx]] <- df
}

inv <- rbindlist(res_list, use.names = TRUE, fill = TRUE)
setcolorder(inv, c(
  "variable", "grupo", "anio", "existe_columna_csv_crudo", "nombre_exacto_csv",
  "capitulo_modulo", "modulos_2025_observados", "nivel_fila", "tipo_analisis",
  "n_total", "n_no_nulo", "pct_na", "n_distintos", "categorias_conteo",
  "min", "p1", "p25", "mediana", "p75", "p99", "max"
))

fwrite(inv, "diagnosticos/salidas/inventario_variable_anio.csv")
cat(sprintf("TAREA 1 OK: diagnosticos/salidas/inventario_variable_anio.csv (%d filas, %d variables x %d anios) en %.1f s\n",
            nrow(inv), uniqueN(inv$variable), uniqueN(inv$anio),
            as.numeric(difftime(Sys.time(), t0, units = "secs"))))

# Resumen rapido en consola de presencia por anio (variables con n_no_nulo > 0)
pres <- inv[n_no_nulo > 0, .(anios_con_datos = paste(sort(anio), collapse = ",")), by = .(grupo, variable)]
cat("\n=== RESUMEN DE ANIOS CON DATOS NO NULOS ===\n")
print(pres, nrows = 200)
