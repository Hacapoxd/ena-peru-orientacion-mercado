# ==============================================================================
# DIAGNOSTICO V4 - SCRIPT 30: EXPLORACION DE ESQUEMAS Y CANDIDATAS
# Solo lectura sobre data/. Solo R (DBI, duckdb, data.table, base R).
# ==============================================================================
library(DBI)
library(duckdb)
library(data.table)

con <- dbConnect(duckdb(), dbdir = ":memory:")
on.exit(try(dbDisconnect(con, shutdown = TRUE), silent = TRUE), add = TRUE)
dbExecute(con, "PRAGMA threads=2;")
dbExecute(con, "PRAGMA memory_limit='3GB';")
dbExecute(con, "SET preserve_insertion_order=false;")

p_csv14 <- gsub("'", "''", normalizePath("data/raw/ENA_2014_2024.csv", winslash = "/", mustWork = TRUE))
p_csv25 <- gsub("'", "''", normalizePath("data/raw/ENA_2025_consolidado.csv", winslash = "/", mustWork = TRUE))
p_db    <- gsub("'", "''", normalizePath("data/processed/ENA_2015_2025.duckdb", winslash = "/", mustWork = TRUE))
p_mod   <- gsub("'", "''", normalizePath("data/processed/dataset_modelo_2015_2025.parquet", winslash = "/", mustWork = TRUE))
p_c14   <- gsub("'", "''", normalizePath("diagnosticos/cache/raw_2014_2024_diag.parquet", winslash = "/", mustWork = TRUE))
p_c25   <- gsub("'", "''", normalizePath("diagnosticos/cache/raw_2025_diag.parquet", winslash = "/", mustWork = TRUE))

dbExecute(con, sprintf("ATTACH '%s' AS src_db (READ_ONLY);", p_db))
cat("=== TABLAS EN DUCKDB ===\n")
print(dbGetQuery(con, "SELECT table_schema, table_name FROM information_schema.tables;"))

# Leer encabezados directos de CSV (streaming / 1 linea)
hdr14 <- names(fread("data/raw/ENA_2014_2024.csv", nrows = 0))
cat(sprintf("\nCSV 2014-2024: %d columnas\n", length(hdr14)))

# Para CSV 2025 gzipped, leer primera linea con gzfile (base R)
gz <- gzfile("data/raw/ENA_2025_consolidado.csv", "rt")
line1 <- readLines(gz, n = 1)
close(gz)
hdr25 <- names(fread(text = paste0(line1, "\n"), nrows = 0))
cat(sprintf("CSV 2025 (gz): %d columnas\n", length(hdr25)))

cols_db  <- dbGetQuery(con, "DESCRIBE src_db.ena_2015_2025;")$column_name
cols_mod <- dbGetQuery(con, sprintf("DESCRIBE SELECT * FROM read_parquet('%s');", p_mod))$column_name
cols_c14 <- dbGetQuery(con, sprintf("DESCRIBE SELECT * FROM read_parquet('%s');", p_c14))$column_name
cols_c25 <- dbGetQuery(con, sprintf("DESCRIBE SELECT * FROM read_parquet('%s');", p_c25))$column_name

cat(sprintf("DuckDB ena_2015_2025: %d columnas\n", length(cols_db)))
cat(sprintf("Parquet modelo: %d columnas\n", length(cols_mod)))
cat(sprintf("Cache 2014-2024: %d columnas\n", length(cols_c14)))
cat(sprintf("Cache 2025: %d columnas\n", length(cols_c25)))

all_cols <- sort(unique(c(hdr14, hdr25, cols_db, cols_mod)))
dt_all <- data.table(
  col = all_cols,
  en_csv14 = all_cols %in% hdr14,
  en_csv25 = all_cols %in% hdr25,
  en_duckdb = all_cols %in% cols_db,
  en_mod = all_cols %in% cols_mod,
  en_cache14 = all_cols %in% cols_c14,
  en_cache25 = all_cols %in% cols_c25
)

cat("\n=== TODAS LAS COLUMNAS DEL PARQUET MODELO ===\n")
print(cols_mod)

pat <- "^P1(0[2-9]|1[0-9]|2[0-9]|3[0-9]|4[0-9]|5[0-9])|^P2(0[4-9]|1[5-9])|^P12(0[1-9]|1[0-9])|SUP|AREA|HA|PARC|AGRIC|CULT|USO|TOT"
dt_cand <- dt_all[grepl(pat, col, ignore.case = TRUE)]
cat(sprintf("\n=== COLUMNAS CANDIDATAS / CAP100 / CAP200 / CAP1200 (%d) ===\n", nrow(dt_cand)))
print(dt_cand, nrows = 500)

cat("\n=== TODAS LAS COLUMNAS DE CSV14 / CSV25 / DUCKDB ===\n")
print(dt_all, nrows = 500)

# Chequear diccionarios disponibles en data/raw/
cat("\n=== ARCHIVOS CSV/TXT EN data/raw/ ===\n")
print(list.files("data/raw", pattern = "\\.(csv|txt)$", full.names = TRUE))
