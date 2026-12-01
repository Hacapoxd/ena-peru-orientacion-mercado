# ==============================================================================
# DIAGNOSTICO V4 - SCRIPT 32: EXTRACCION STREAMING AISLADA DE COLUMNAS EXTRA
# Extrae SOLO las columnas adicionales no presentes en raw_*_diag.parquet:
#   - P144, P145, P146_* (Secc. 100B 12m), P147_* (parcelas adicionales 12m)
#   - P117_*, P118_AREA* (superficie sembrada/dibujada actual Secc. 100A 2023-25)
#   - P210_SUP_1/2 (superficie sembrada Cap. 200A 12m)
#   - P1203*, P1208_SUP_1..P1214E_SUP_2 (usos de la tierra Cap. 1200A 2015-22)
# Solo lectura sobre data/. Solo R (DBI, duckdb, data.table, base R).
# ==============================================================================
library(DBI)
library(duckdb)
library(data.table)

t0 <- Sys.time()
dir.create("diagnosticos/cache", showWarnings = FALSE, recursive = TRUE)
dir.create("diagnosticos/salidas", showWarnings = FALSE, recursive = TRUE)

p_csv14 <- gsub("'", "''", normalizePath("data/raw/ENA_2014_2024.csv", winslash = "/", mustWork = TRUE))
p_csv25 <- "data/raw/ENA_2025_consolidado.csv"
p_c14   <- gsub("'", "''", normalizePath("diagnosticos/cache/raw_2014_2024_diag.parquet", winslash = "/", mustWork = TRUE))
p_c25   <- gsub("'", "''", normalizePath("diagnosticos/cache/raw_2025_diag.parquet", winslash = "/", mustWork = TRUE))
p_mod   <- gsub("'", "''", normalizePath("data/processed/dataset_modelo_2015_2025.parquet", winslash = "/", mustWork = TRUE))

pq_ex14 <- file.path(normalizePath("diagnosticos/cache", winslash = "/", mustWork = TRUE), "v4_extra_14_24.parquet")
pq_ex25 <- file.path(normalizePath("diagnosticos/cache", winslash = "/", mustWork = TRUE), "v4_extra_2025.parquet")

tmp_duck <- file.path(tempdir(), "diag_v4_32")
dir.create(tmp_duck, showWarnings = FALSE, recursive = TRUE)
on.exit(unlink(tmp_duck, recursive = TRUE), add = TRUE)
tmp_duck_norm <- gsub("'", "''", normalizePath(tmp_duck, winslash = "/", mustWork = FALSE))

limpiar_header <- function(linea) {
  linea <- sub("^\ufeff", "", linea)
  trimws(scan(text = linea, sep = ",", what = character(), quiet = TRUE))
}

con14_h <- file("data/raw/ENA_2014_2024.csv", open = "r", encoding = "UTF-8")
hdr14 <- tryCatch(limpiar_header(readLines(con14_h, n = 1, warn = FALSE)), finally = close(con14_h))

con25_h <- gzfile(p_csv25, open = "rt", encoding = "UTF-8")
hdr25 <- tryCatch(limpiar_header(readLines(con25_h, n = 1, warn = FALSE)), finally = close(con25_h))

key_cols <- c("ANIO", "CCDD", "CCPP", "CCDI", "NSEGM", "CONGLOMERADO", "ID_PROD", "NSELUA", "UA", "CODIGO", "RESFIN", "MODULO_ORIGEN")
extra_cols <- c(
  "P144", "P145",
  "P146_SUP_1", "P146_SUP_2", "P146_UM", "P146_COD", "P146_EQUIV_1", "P146_EQUIV_2", "P146_SUP_ha",
  "P147", "P147_SUP_1", "P147_SUP_2", "P147_EQUIV_1", "P147_EQUIV_2", "P147_SUP_ha",
  "P115_LOTE", "P115_COD", "P117_SUP_1", "P117_SUP_2", "P117_SUP_ha",
  "P118_AREA", "P118_AREA_E", "P118_AREA_D",
  "P210_SUP_1", "P210_SUP_2",
  "P1203", "P1203_SUP_1", "P1203_SUP_2",
  "P1208_SUP_1", "P1208_SUP_2", "P1209_SUP_1", "P1209_SUP_2", "P1210_SUP_1", "P1210_SUP_2",
  "P1211_SUP_1", "P1211_SUP_2", "P1212_SUP_1", "P1212_SUP_2", "P1213_SUP_1", "P1213_SUP_2",
  "P1214_SUP_1", "P1214_SUP_2", "P1214A_SUP_1", "P1214A_SUP_2", "P1214B_SUP_1", "P1214B_SUP_2",
  "P1214C_SUP_1", "P1214C_SUP_2", "P1214D_SUP_1", "P1214D_SUP_2", "P1214E_SUP_1", "P1214E_SUP_2"
)
all_extract <- c(key_cols, extra_cols)

build_sel <- function(hdr) {
  paste(vapply(all_extract, function(col) {
    if (col %in% hdr) sprintf("NULLIF(TRIM(\"%s\"), '') AS \"%s\"", col, col)
    else sprintf("CAST(NULL AS VARCHAR) AS \"%s\"", col)
  }, character(1)), collapse = ", ")
}

build_where_nonnull <- function(hdr) {
  pres <- intersect(extra_cols, hdr)
  paste(sprintf("NULLIF(TRIM(\"%s\"), '') IS NOT NULL", pres), collapse = " OR ")
}

config_duck <- function(cn) {
  dbExecute(cn, "PRAGMA threads=1;")
  dbExecute(cn, "PRAGMA memory_limit='3GB';")
  dbExecute(cn, "SET preserve_insertion_order=false;")
  dbExecute(cn, sprintf("PRAGMA temp_directory='%s';", tmp_duck_norm))
}

# Fase 1: ENA_2014_2024.csv (aislado)
if (!file.exists(pq_ex14)) {
  cat("1/2 Streaming columnas extra de ENA_2014_2024.csv (threads=1, aislado)...\n")
  c1 <- dbConnect(duckdb(), dbdir = ":memory:")
  config_duck(c1)
  dbExecute(c1, sprintf("
    COPY (
      SELECT %s
      FROM read_csv(
        '%s', header=true, all_varchar=true, null_padding=true,
        delim=',', quote='\"', escape='\"', buffer_size=8388608, parallel=false
      )
      WHERE TRY_CAST(NULLIF(TRIM(ANIO), '') AS INTEGER) >= 2015
        AND (%s)
    ) TO '%s' (FORMAT PARQUET, COMPRESSION ZSTD, ROW_GROUP_SIZE 50000);
  ", build_sel(hdr14), p_csv14, build_where_nonnull(hdr14), gsub("'", "''", pq_ex14)))
  dbDisconnect(c1, shutdown = TRUE)
  gc(verbose = FALSE)
  cat(sprintf("  -> Listo en %.1f s (%.1f MB)\n", as.numeric(difftime(Sys.time(), t0, units = "secs")), file.info(pq_ex14)$size / 1e6))
}

# Fase 2: ENA_2025_consolidado.csv (descompresion streaming 8MB -> DuckDB aislado)
if (!file.exists(pq_ex25)) {
  cat("2/2 Streaming columnas extra de ENA_2025_consolidado.csv...\n")
  csv25_tmp <- file.path(tmp_duck, "ena2025_uncomp.csv")
  in_con  <- gzfile(p_csv25, open = "rb")
  out_con <- file(csv25_tmp, open = "wb")
  repeat {
    buf <- readBin(in_con, what = "raw", n = 8L * 1024L * 1024L)
    if (length(buf) == 0L) break
    writeBin(buf, out_con)
  }
  close(in_con); close(out_con)
  c2 <- dbConnect(duckdb(), dbdir = ":memory:")
  config_duck(c2)
  dbExecute(c2, sprintf("
    COPY (
      SELECT %s
      FROM read_csv(
        '%s', header=true, all_varchar=true, null_padding=true,
        delim=',', quote='\"', escape='\"', buffer_size=8388608, parallel=false
      )
      WHERE TRY_CAST(NULLIF(TRIM(ANIO), '') AS INTEGER) >= 2015
        AND (%s)
    ) TO '%s' (FORMAT PARQUET, COMPRESSION ZSTD, ROW_GROUP_SIZE 50000);
  ", build_sel(hdr25), gsub("'", "''", normalizePath(csv25_tmp, winslash = "/")), build_where_nonnull(hdr25), gsub("'", "''", pq_ex25)))
  dbDisconnect(c2, shutdown = TRUE)
  unlink(csv25_tmp)
  gc(verbose = FALSE)
  cat(sprintf("  -> Listo en %.1f s (%.1f MB)\n", as.numeric(difftime(Sys.time(), t0, units = "secs")), file.info(pq_ex25)$size / 1e6))
}

# Fase 3: Inventario de cobertura (n no nulo, CODIGO=1) de TODAS las columnas candidatas (base + extra)
con <- dbConnect(duckdb(), dbdir = ":memory:")
on.exit(try(dbDisconnect(con, shutdown = TRUE), silent = TRUE), add = TRUE)
config_duck(con)

dbExecute(con, sprintf("CREATE TEMP VIEW v_base AS SELECT *, TRY_CAST(ANIO AS INTEGER) AS ANIO_INT FROM read_parquet(['%s','%s']) WHERE TRY_CAST(ANIO AS INTEGER) >= 2015;", p_c14, p_c25))
dbExecute(con, sprintf("CREATE TEMP VIEW v_extra AS SELECT *, TRY_CAST(ANIO AS INTEGER) AS ANIO_INT FROM read_parquet(['%s','%s']);", gsub("'", "''", pq_ex14), gsub("'", "''", pq_ex25)))

cols_base_chk <- c("P102", "P103", "P104_SUP_ha", "P104_ENT", "P104_SUP_1", "P104_UM", "P104_EQUIV_1",
                   "P105", "P105_SUP_ha", "P105_SUP_1", "P105_EQUIV_1",
                   "P217_SUP_ha", "P217_SUP_1",
                   "P1201", "P1202_ENT", "P1202_UM", "P1202_EQUIV_1", "P1206_SUP_1", "P1215_SUP_1", "P1215_SUP_1_HEC")
agg_b <- paste(sprintf("SUM(CASE WHEN \"%s\" IS NOT NULL THEN 1 ELSE 0 END) AS \"%s\"", cols_base_chk, cols_base_chk), collapse = ", ")
cov_b <- as.data.table(dbGetQuery(con, sprintf("SELECT ANIO_INT AS ANIO, %s FROM v_base WHERE TRY_CAST(CODIGO AS INTEGER)=1 GROUP BY 1 ORDER BY 1;", agg_b)))

cols_ex_chk <- c("P144", "P145", "P146_SUP_ha", "P146_SUP_1", "P146_UM", "P146_EQUIV_1",
                 "P147", "P147_SUP_ha", "P147_SUP_1",
                 "P117_SUP_ha", "P117_SUP_1", "P118_AREA", "P118_AREA_E",
                 "P210_SUP_1", "P1203_SUP_1", "P1208_SUP_1", "P1209_SUP_1", "P1210_SUP_1",
                 "P1211_SUP_1", "P1212_SUP_1", "P1213_SUP_1", "P1214_SUP_1")
agg_e <- paste(sprintf("SUM(CASE WHEN \"%s\" IS NOT NULL THEN 1 ELSE 0 END) AS \"%s\"", cols_ex_chk, cols_ex_chk), collapse = ", ")
cov_e <- as.data.table(dbGetQuery(con, sprintf("SELECT ANIO_INT AS ANIO, %s FROM v_extra WHERE TRY_CAST(CODIGO AS INTEGER)=1 GROUP BY 1 ORDER BY 1;", agg_e)))

cat("\n=== COBERTURA COLUMNAS BASE (N NO NULO, CODIGO=1) ===\n")
print(dcast(melt(cov_b, id.vars = "ANIO"), variable ~ ANIO), nrows = 50)
cat("\n=== COBERTURA COLUMNAS EXTRA (N NO NULO, CODIGO=1) ===\n")
print(dcast(melt(cov_e, id.vars = "ANIO"), variable ~ ANIO), nrows = 50)
cat(sprintf("\nCompletado en %.1f s.\n", as.numeric(difftime(Sys.time(), t0, units = "secs"))))
