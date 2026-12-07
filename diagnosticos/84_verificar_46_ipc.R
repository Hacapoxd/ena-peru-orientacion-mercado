# Paso 4.6 — Verificación con datos reales de la deflactación IPC (solo lectura)
# Contrasta ena_dataset_modelo_deflactado.parquet vs ena_dataset_modelo_final.parquet
# Solo R. DuckDB con memory_limit='3GB'.

cat("=== 4.6.1 targets::tar_outdated() post tar_make ===\n")
outd <- targets::tar_outdated()
print(outd)
stopifnot(length(outd) == 0L)

pq_nom <- "data/processed/ena_dataset_modelo_final.parquet"
pq_def <- "data/processed/ena_dataset_modelo_deflactado.parquet"
csv_ipc <- "config/ipc_peru_2015_2025.csv"
csv_res <- "results/14_deflactar/tablas/resumen_deflacion_p1001a.csv"

cat("\n=== 4.6.2 Artefactos y MD5 ===\n")
for (f in c(csv_ipc, pq_nom, pq_def, csv_res)) {
  stopifnot(file.exists(f))
  cat(sprintf("%s | bytes=%d | md5=%s\n", f, file.info(f)$size, unname(tools::md5sum(f))))
}

cat("\n=== 4.6.3 Verificacion completa fila a fila (DuckDB 3GB) ===\n")
con <- DBI::dbConnect(duckdb::duckdb(), dbdir = ":memory:")
on.exit(DBI::dbDisconnect(con, shutdown = TRUE), add = TRUE)
DBI::dbExecute(con, "SET memory_limit = '3GB'")
DBI::dbExecute(con, "SET threads = 4")

DBI::dbExecute(con, sprintf("CREATE TEMP VIEW v_nom AS SELECT * FROM read_parquet('%s')", pq_nom))
DBI::dbExecute(con, sprintf("CREATE TEMP VIEW v_def AS SELECT * FROM read_parquet('%s')", pq_def))
ipc_df <- utils::read.csv(csv_ipc, stringsAsFactors = FALSE)
duckdb::duckdb_register(con, "v_ipc", ipc_df[, c("ANIO", "deflactor_base_dic2021")],
                        overwrite = TRUE)

cols_nom <- DBI::dbListFields(con, "v_nom")
cols_def <- DBI::dbListFields(con, "v_def")
stopifnot(identical(cols_nom, cols_def))

cols_otras <- setdiff(cols_def, c("ID_FILA_CULTIVO", "P1001A_TOTAL"))
exprs_otras <- vapply(cols_otras, function(cc) {
  qc <- as.character(DBI::dbQuoteIdentifier(con, cc))
  sprintf("SUM(CASE WHEN a.%s IS DISTINCT FROM b.%s THEN 1 ELSE 0 END) AS %s", qc, qc, qc)
}, character(1L))
sql_chk <- sprintf(
  paste(
    "SELECT CAST(COUNT(*) AS INTEGER) AS n_emp,",
    "  SUM(CASE WHEN a.ID_FILA_CULTIVO IS NULL OR b.ID_FILA_CULTIVO IS NULL",
    "    THEN 1 ELSE 0 END) AS ids_no_emp,",
    "  SUM(CASE WHEN b.P1001A_TOTAL IS NULL THEN 1 ELSE 0 END) AS n_na_def,",
    "  SUM(CASE WHEN b.P1001A_TOTAL < 0 THEN 1 ELSE 0 END) AS n_neg_def,",
    "  MAX(ABS(b.P1001A_TOTAL - a.P1001A_TOTAL / i.deflactor_base_dic2021)) AS max_err_abs,",
    "  %s",
    "FROM v_nom a",
    "FULL OUTER JOIN v_def b ON a.ID_FILA_CULTIVO = b.ID_FILA_CULTIVO",
    "INNER JOIN v_ipc i ON a.ANIO = i.ANIO"
  ),
  paste(exprs_otras, collapse = ", ")
)
chk <- DBI::dbGetQuery(con, sql_chk)
diffs_otras <- sum(unlist(chk[1L, cols_otras, drop = TRUE]))
cat(sprintf(
  "Filas=%d | Cols=%d | IDs_no_emp=%d | Diffs otras 37 cols=%d | NA_def=%d | Neg_def=%d | max_err_abs=%.3e\n",
  chk$n_emp, length(cols_def), as.integer(chk$ids_no_emp), as.integer(diffs_otras),
  as.integer(chk$n_na_def), as.integer(chk$n_neg_def), chk$max_err_abs
))
stopifnot(
  chk$n_emp == 1218953L,
  as.integer(chk$ids_no_emp) == 0L,
  as.integer(diffs_otras) == 0L,
  as.integer(chk$n_na_def) == 0L,
  as.integer(chk$n_neg_def) == 0L,
  chk$max_err_abs < 1e-9
)

cat("\n=== 4.6.4 Tabla resumen nominal vs real (solo Train 2015-2023, anti-fuga DEC §7) ===\n")
res_df <- utils::read.csv(csv_res, stringsAsFactors = FALSE)
print(res_df, row.names = FALSE)
stopifnot(nrow(res_df) == 8L, all(res_df$ANIO <= 2023L))

cat("\n=== 4.6.5 lintr ===\n")
lints <- c(lintr::lint_dir("R"), lintr::lint_dir("tests"), lintr::lint("_targets.R"))
cat("Total lints:", length(lints), "\n")
if (length(lints) > 0L) {
  print(lints)
  stop("DETENER: lintr reporto avisos.", call. = FALSE)
}

cat("\n=== 4.6.6 testthat ===\n")
res_t <- testthat::test_dir("tests/testthat", reporter = "summary")
df_t <- as.data.frame(res_t)
por_arch <- stats::aggregate(cbind(passed, failed, skipped, error) ~ file, data = df_t, FUN = sum)
print(por_arch, row.names = FALSE)
cat(sprintf(
  "\nRESUMEN TESTTHAT: bloques=%d, passed=%d, failed=%d, error=%d, skipped=%d, warning=%d\n",
  nrow(df_t), sum(df_t$passed), sum(df_t$failed), sum(df_t$error),
  sum(df_t$skipped), sum(df_t$warning)
))
stopifnot(sum(df_t$failed) == 0L, sum(df_t$error) == 0L)
cat("\n[OK] VERIFICACION PASO 4.6 COMPLETADA AL 100%.\n")
