# ==============================================================================
# DIAGNOSTICO ENA 2014-2025 - SCRIPT 00
# Exploracion de encabezados crudos, esquema DuckDB/Parquet y fuentes documentales
# Solo lectura sobre data/raw/, data/processed/, docs/
# ==============================================================================

library(DBI)
library(duckdb)
library(data.table)

dir.create("diagnosticos/salidas", showWarnings = FALSE, recursive = TRUE)

limpiar_header <- function(linea) {
  linea <- sub("^\ufeff", "", linea)
  cols <- scan(text = linea, sep = ",", what = character(), quiet = TRUE)
  trimws(cols)
}

con14 <- file("data/raw/ENA_2014_2024.csv", open = "r", encoding = "UTF-8")
cols_14_24 <- tryCatch(limpiar_header(readLines(con14, n = 1, warn = FALSE)), finally = close(con14))

con25 <- gzfile("data/raw/ENA_2025_consolidado.csv", open = "rt", encoding = "UTF-8")
cols_2025 <- tryCatch(limpiar_header(readLines(con25, n = 1, warn = FALSE)), finally = close(con25))

cat(sprintf("ENA_2014_2024.csv: %d columnas\n", length(cols_14_24)))
cat(sprintf("ENA_2025_consolidado.csv (GZIP): %d columnas\n", length(cols_2025)))

# Esquema DuckDB (read_only = TRUE) y Parquet
con_db <- dbConnect(duckdb(), dbdir = "data/processed/ENA_2015_2025.duckdb", read_only = TRUE)
dbExecute(con_db, "PRAGMA memory_limit='3GB';")
tablas_db <- dbListTables(con_db)
cat("Tablas en ENA_2015_2025.duckdb:", paste(tablas_db, collapse = ", "), "\n")
cols_db <- dbGetQuery(con_db, "DESCRIBE ena_2015_2025;")
dbDisconnect(con_db, shutdown = TRUE)

con_mem <- dbConnect(duckdb(), dbdir = ":memory:")
dbExecute(con_mem, "PRAGMA memory_limit='3GB';")
cols_pq <- dbGetQuery(con_mem, "DESCRIBE SELECT * FROM read_parquet('data/processed/dataset_modelo_2015_2025.parquet');")
n_pq <- dbGetQuery(con_mem, "SELECT COUNT(*) AS n FROM read_parquet('data/processed/dataset_modelo_2015_2025.parquet');")$n
dbDisconnect(con_mem, shutdown = TRUE)

cat(sprintf("dataset_modelo_2015_2025.parquet: %d filas x %d columnas\n", n_pq, nrow(cols_pq)))

# Buscar columnas relevantes por prefijo/patron
pat_relevantes <- paste(c(
  "^ANIO$", "^CCDD$", "^CCPP$", "^CCDI$", "^REGION$", "^ESTRATO", "^DOMINIO$",
  "^CODIGO$", "^RESFIN$", "^NSEGM$", "^CONGLOM", "^NSELUA$", "^ID_PROD$", "^UA$",
  "^FACTOR", "^MODULO", "^TIPO", "^P101", "^P102", "^P103", "^P104", "^P105",
  "^P110", "^P111", "^P112", "^P202", "^P203", "^P204", "^P205", "^P206", "^P207",
  "^P208", "^P212", "^P213", "^P214", "^P215", "^P216", "^P217", "^P218", "^P219",
  "^P220", "^P234", "^P235", "^P236", "^P237", "^P238", "^P239", "^P240",
  "^P301", "^P701", "^P704", "^P707", "^P801", "^P901", "^P905",
  "^P1000", "^P1001", "^P1102", "^P1103", "^P1104", "^P1105", "^P1106",
  "^P1201", "^P1202", "^P1206", "^P1215", "PARCELA", "ORIGEN"
), collapse = "|")

all_cols <- sort(unique(c(cols_14_24, cols_2025)))
rel_cols <- grep(pat_relevantes, all_cols, value = TRUE, ignore.case = TRUE)

dt_cols <- data.table(
  columna = rel_cols,
  en_2014_2024 = rel_cols %in% cols_14_24,
  en_2025 = rel_cols %in% cols_2025,
  en_duckdb = rel_cols %in% cols_db$column_name,
  en_parquet = rel_cols %in% cols_pq$column_name
)

fwrite(dt_cols, "diagnosticos/salidas/00_columnas_relevantes_esquema.csv")
cat("\n=== COLUMNAS RELEVANTES DETECTADAS (", nrow(dt_cols), ") ===\n", sep = "")
print(dt_cols, nrows = 300)

# Guardar tambien inventario de archivos documentales (cuestionarios y diccionarios)
doc_files <- c(
  list.files("data/raw", full.names = TRUE),
  list.files("docs", full.names = TRUE)
)
doc_info <- data.table(
  archivo = doc_files,
  tamano_bytes = file.info(doc_files)$size,
  extension = tools::file_ext(doc_files)
)
fwrite(doc_info, "diagnosticos/salidas/00_inventario_insumos_documentales.csv")
cat("\n=== INSUMOS DOCUMENTALES ===\n")
print(doc_info, nrows = 100)
