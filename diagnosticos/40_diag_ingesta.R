# Paso 4.2-A: Diagnóstico previo a la ingesta (SOLO LECTURA)
# Lee encabezados y verifica estructura de los CSV crudos con DuckDB (memory_limit='3GB', threads=1)
# No modifica ningún archivo existente ni data/processed/ENA_2015_2025.duckdb.

source(here::here("R", "utils_io.R"))

# --- Configuración y rutas (desde config/config.yml) -------------------------

cfg <- leer_config()
ruta_2014_2024 <- ruta_proyecto(cfg$rutas$csv_crudos$ena_2014_2024)
ruta_2025 <- ruta_proyecto(cfg$rutas$csv_crudos$ena_2025)
dir_salidas <- asegurar_directorio(ruta_proyecto("diagnosticos", "salidas"))

checkmate::assert_file_exists(ruta_2014_2024, access = "r")
checkmate::assert_file_exists(ruta_2025, access = "r")

# Lista oficial de 80 columnas solicitadas (DEC §§2, 4, 6 y 8)
columnas_obj <- c(
  # Llave y diseño (15)
  "ANIO", "CCDD", "CCPP", "CCDI", "CONGLOMERADO", "NSEGM", "NSELUA", "ID_PROD",
  "UA", "FACTOR", "FACTOR_PRODUCTOR", "RESFIN", "CODIGO", "REGION", "MODULO_ORIGEN",
  # Superficie y parcelas (25)
  "P101", "P102", "P103", "P104_SUP_ha", "P104_SUP_1", "P104_SUP_2",
  "P104_ENT", "P104_DEC", "P104_UM", "P104_EQUIV_1", "P104_EQUIV_2",
  "P1201", "P1202_ENT", "P1202_DEC", "P1202_EQUIV_1", "P1202_EQUIV_2",
  "P144", "P145", "P146_SUP_ha", "P146_SUP_1", "P146_SUP_2",
  "P146_EQUIV_1", "P146_EQUIV_2", "P105", "P105_N",
  # C09 corte 50 ha (4)
  "P1206", "P1202_UM", "P115_COD", "P117_SUP_ha",
  # Tenencia (2)
  "P110_1", "P111_1",
  # Cultivo (17)
  "P204_COD", "P204_TIPO", "P204_NOM", "P208", "P212", "P213", "P214",
  "P217_SUP_1", "P217_SUP_2", "P217_SUP_ha", "P219_CANT_1", "P219_CANT_2",
  "P219_UM", "P219_EQUIV_KG", "P220_1_CANT_1", "P220_1_CANT_2", "P220_1_VAL",
  # Insumos Cap. 200E (4)
  "P234_COD", "P236", "P238", "P240",
  # UA y titular (13)
  "P301A_3", "P701", "P704", "P707_1", "P801", "P901", "P905",
  "P1001A_TOTAL", "P1102", "P1103", "P1104_A", "P1105", "P1106"
)

# --- 1. Conexión DuckDB en memoria con límites estrictos ---------------------

cfg_diag <- list(duckdb = list(memory_limit = "3GB", threads = 1L))
con <- interno_duckdb_memoria(cfg_diag)
on.exit(cerrar_duckdb(con), add = TRUE)

ajustes <- DBI::dbGetQuery(
  con,
  "SELECT current_setting('memory_limit') AS memory_limit, current_setting('threads') AS threads"
)
cat("=== CONFIGURACION DUCKDB ===\n")
print(ajustes)

# --- 2. Lectura SOLO de encabezados (base R + validación DuckDB read_csv) ----

leer_encabezado_linea <- function(ruta, gzip = FALSE) {
  fh <- if (gzip) gzfile(ruta, open = "rt") else file(ruta, open = "rt")
  on.exit(close(fh), add = TRUE)
  linea <- readLines(fh, n = 1L, warn = FALSE, encoding = "UTF-8")
  linea <- sub("^\ufeff", "", linea)
  n_coma <- nchar(gsub("[^,]", "", linea))
  n_pcoma <- nchar(gsub("[^;]", "", linea))
  sep <- if (n_pcoma > n_coma) ";" else ","
  cols <- names(utils::read.csv(text = linea, sep = sep, check.names = FALSE, nrows = 0L))
  list(sep = sep, cols = cols)
}

leer_encabezado_duckdb <- function(con, ruta, compression = NULL) {
  ruta_sql <- interno_escapar_sql(ruta)
  comp_arg <- if (is.null(compression)) "" else sprintf(", compression = '%s'", compression)
  sql <- sprintf(
    paste0(
      "DESCRIBE SELECT * FROM read_csv('%s', delim = ',', quote = '\"', escape = '\"', ",
      "header = true, all_varchar = true, sample_size = 1000%s)"
    ),
    ruta_sql,
    comp_arg
  )
  desc <- DBI::dbGetQuery(con, sql)
  desc$column_name
}

hdr_raw_1424 <- leer_encabezado_linea(ruta_2014_2024, gzip = FALSE)
hdr_raw_2025 <- leer_encabezado_linea(ruta_2025, gzip = TRUE)

hdr_ddb_1424 <- leer_encabezado_duckdb(con, ruta_2014_2024, compression = NULL)
hdr_ddb_2025 <- leer_encabezado_duckdb(con, ruta_2025, compression = "gzip")

cat("\n=== ENCABEZADOS DETECTADOS ===\n")
cat(sprintf(
  "ENA_2014_2024.csv       | sep='%s' | cols_baseR=%d | cols_duckdb=%d | identicos=%s\n",
  hdr_raw_1424$sep, length(hdr_raw_1424$cols), length(hdr_ddb_1424),
  identical(hdr_raw_1424$cols, hdr_ddb_1424)
))
cat(sprintf(
  "ENA_2025_consolidado.csv| sep='%s' | cols_baseR=%d | cols_duckdb=%d | identicos=%s\n",
  hdr_raw_2025$sep, length(hdr_raw_2025$cols), length(hdr_ddb_2025),
  identical(hdr_raw_2025$cols, hdr_ddb_2025)
))

# --- 3. Matriz de existencia y nombres exactos -------------------------------

buscar_exacto_ci <- function(col, header) {
  idx <- which(toupper(header) == toupper(col))
  if (length(idx) == 0L) {
    return(NA_character_)
  }
  paste(header[idx], collapse = " | ")
}

buscar_candidatas <- function(col, header) {
  up_h <- toupper(header)
  up_c <- toupper(col)

  # Prefijo principal (ej. P104, P1202, P146, P117, FACTOR, MODULO, NSEGM)
  pref <- sub("_.*$", "", up_c)
  patron_pref <- paste0("^", pref, "($|_)")
  cand_pref <- header[grepl(patron_pref, up_h)]

  # Subcadena exacta sin prefijo o raíz numérica si aplica
  cand_sub <- header[grepl(up_c, up_h, fixed = TRUE)]
  cands <- unique(c(cand_sub, cand_pref))
  if (length(cands) == 0L) {
    return("NO ENCONTRADA")
  }
  paste(utils::head(cands, 12L), collapse = "; ")
}

nom_1424 <- vapply(columnas_obj, buscar_exacto_ci, character(1L), header = hdr_ddb_1424)
nom_2025 <- vapply(columnas_obj, buscar_exacto_ci, character(1L), header = hdr_ddb_2025)

matriz <- tibble::tibble(
  columna = columnas_obj,
  existe_2014_2024 = !is.na(nom_1424),
  existe_2025 = !is.na(nom_2025),
  nombre_exacto_2014_2024 = ifelse(is.na(nom_1424), "NO ENCONTRADA", nom_1424),
  nombre_exacto_2025 = ifelse(is.na(nom_2025), "NO ENCONTRADA", nom_2025)
)

ruta_matriz <- file.path(dir_salidas, "v5_ingesta_matriz_columnas.csv")
utils::write.csv(matriz, ruta_matriz, row.names = FALSE)

cat("\n=== RESUMEN MATRIZ DE COLUMNAS ===\n")
cat(sprintf(
  "Total evaluadas: %d | En ambos: %d | Solo 2014-2024: %d | Solo 2025: %d | En ninguno: %d\n",
  nrow(matriz),
  sum(matriz$existe_2014_2024 & matriz$existe_2025),
  sum(matriz$existe_2014_2024 & !matriz$existe_2025),
  sum(!matriz$existe_2014_2024 & matriz$existe_2025),
  sum(!matriz$existe_2014_2024 & !matriz$existe_2025)
))

# Diferencias de mayúsculas/minúsculas cuando existe
diff_case_14 <- matriz$existe_2014_2024 & (matriz$columna != matriz$nombre_exacto_2014_2024)
diff_case_25 <- matriz$existe_2025 & (matriz$columna != matriz$nombre_exacto_2025)
if (any(diff_case_14 | diff_case_25)) {
  cat("\n=== DIFERENCIAS DE MAYUSCULAS/MINUSCULAS ===\n")
  print(matriz[diff_case_14 | diff_case_25, ], n = Inf)
}

# --- 4. Columnas faltantes y nombres alternativos candidatos -----------------

idx_falta <- which(!matriz$existe_2014_2024 | !matriz$existe_2025)
faltantes <- tibble::tibble(
  columna = matriz$columna[idx_falta],
  falta_en_2014_2024 = !matriz$existe_2014_2024[idx_falta],
  falta_en_2025 = !matriz$existe_2025[idx_falta],
  candidatas_2014_2024 = ifelse(
    !matriz$existe_2014_2024[idx_falta],
    vapply(matriz$columna[idx_falta], buscar_candidatas, character(1L), header = hdr_ddb_1424),
    "(existe)"
  ),
  candidatas_2025 = ifelse(
    !matriz$existe_2025[idx_falta],
    vapply(matriz$columna[idx_falta], buscar_candidatas, character(1L), header = hdr_ddb_2025),
    "(existe)"
  )
)

ruta_falt <- file.path(dir_salidas, "v5_ingesta_faltantes_candidatas.csv")
utils::write.csv(faltantes, ruta_falt, row.names = FALSE)

cat("\n=== COLUMNAS FALTANTES Y CANDIDATAS ===\n")
print(as.data.frame(faltantes), right = FALSE, row.names = FALSE)

# --- 5 y 6. Pasada única por archivo en DuckDB (memory_limit='3GB', threads=1)

cat("\n=== PASADA UNICA ENA_2025_consolidado.csv (GZIP) ===\n")
t0_25 <- proc.time()[["elapsed"]]
col_anio_25 <- buscar_exacto_ci("ANIO", hdr_ddb_2025)
col_mod_25 <- buscar_exacto_ci("MODULO_ORIGEN", hdr_ddb_2025)
ruta_25_sql <- interno_escapar_sql(ruta_2025)

sql_2025 <- sprintf(
  paste0(
    "SELECT ",
    "CASE WHEN GROUPING(%s) = 0 THEN 'ANIO' ELSE 'MODULO_ORIGEN' END AS dimension, ",
    "CASE WHEN GROUPING(%s) = 0 THEN COALESCE(CAST(%s AS VARCHAR), '<NA>') ",
    "ELSE COALESCE(CAST(%s AS VARCHAR), '<NA>') END AS valor, ",
    "COUNT(*) AS n_filas ",
    "FROM read_csv('%s', compression = 'gzip', delim = ',', quote = '\"', escape = '\"', ",
    "header = true, all_varchar = true, sample_size = 1000) ",
    "GROUP BY GROUPING SETS ((%s), (%s)) ",
    "ORDER BY dimension, valor"
  ),
  DBI::dbQuoteIdentifier(con, col_anio_25),
  DBI::dbQuoteIdentifier(con, col_anio_25),
  DBI::dbQuoteIdentifier(con, col_anio_25),
  DBI::dbQuoteIdentifier(con, col_mod_25),
  ruta_25_sql,
  DBI::dbQuoteIdentifier(con, col_anio_25),
  DBI::dbQuoteIdentifier(con, col_mod_25)
)
res_2025 <- DBI::dbGetQuery(con, sql_2025)
t1_25 <- proc.time()[["elapsed"]] - t0_25
cat(sprintf("Tiempo pasada unica 2025 (GZIP): %.2f s\n", t1_25))

anios_2025 <- res_2025[res_2025$dimension == "ANIO", c("valor", "n_filas")]
names(anios_2025) <- c("ANIO", "n_filas")
anios_2025$archivo <- "ENA_2025_consolidado.csv"

modulos_2025 <- res_2025[res_2025$dimension == "MODULO_ORIGEN", c("valor", "n_filas")]
names(modulos_2025) <- c("MODULO_ORIGEN", "n_filas")

cat("\nFilas por ANIO (2025):\n")
print(anios_2025, row.names = FALSE)
cat("\nValores distintos de MODULO_ORIGEN (2025):\n")
print(modulos_2025, row.names = FALSE)

ruta_mod <- file.path(dir_salidas, "v5_ingesta_modulo_origen_2025.csv")
utils::write.csv(modulos_2025, ruta_mod, row.names = FALSE)

cat("\n=== PASADA UNICA ENA_2014_2024.csv ===\n")
t0_14 <- proc.time()[["elapsed"]]
col_anio_14 <- buscar_exacto_ci("ANIO", hdr_ddb_1424)
ruta_14_sql <- interno_escapar_sql(ruta_2014_2024)

sql_1424 <- sprintf(
  paste0(
    "SELECT CAST(%s AS VARCHAR) AS ANIO, COUNT(*) AS n_filas ",
    "FROM read_csv('%s', delim = ',', quote = '\"', escape = '\"', ",
    "header = true, all_varchar = true, sample_size = 1000) ",
    "GROUP BY %s ORDER BY ANIO"
  ),
  DBI::dbQuoteIdentifier(con, col_anio_14),
  ruta_14_sql,
  DBI::dbQuoteIdentifier(con, col_anio_14)
)
anios_1424 <- DBI::dbGetQuery(con, sql_1424)
t1_14 <- proc.time()[["elapsed"]] - t0_14
anios_1424$archivo <- "ENA_2014_2024.csv"
cat(sprintf("Tiempo pasada unica 2014-2024: %.2f s\n", t1_14))
print(anios_1424, row.names = FALSE)

filas_anios <- rbind(
  anios_1424[, c("archivo", "ANIO", "n_filas")],
  anios_2025[, c("archivo", "ANIO", "n_filas")]
)
ruta_anios <- file.path(dir_salidas, "v5_ingesta_filas_por_anio.csv")
utils::write.csv(filas_anios, ruta_anios, row.names = FALSE)

cat("\n=== SALIDAS GUARDADAS ===\n")
cat(paste(c(ruta_matriz, ruta_falt, ruta_mod, ruta_anios), collapse = "\n"), "\n")
