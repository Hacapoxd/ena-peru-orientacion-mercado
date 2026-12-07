# Tarea 4.5d — Fase 3: Verificación con datos reales (3a–3d), tests, lintr y métricas
# Solo lectura sobre data/processed/ y results/. DuckDB con memory_limit='3GB'.
# Solo R. Sin modificar ningún archivo del proyecto.

dir_bak <- file.path("diagnosticos", "cache", "pre45d")

cat("=== F3.3a ena_dataset_modelo_final.parquet (MD5 antes vs despues) ===\n")
pq_fin_new <- "data/processed/ena_dataset_modelo_final.parquet"
pq_fin_bak <- file.path(dir_bak, "ena_dataset_modelo_final.parquet")
md5_fin_bak <- unname(tools::md5sum(pq_fin_bak))
md5_fin_new <- unname(tools::md5sum(pq_fin_new))
cat(sprintf("Respaldo: bytes=%d | md5=%s\n", file.info(pq_fin_bak)$size, md5_fin_bak))
cat(sprintf("Nuevo   : bytes=%d | md5=%s\n", file.info(pq_fin_new)$size, md5_fin_new))
cat(sprintf("MD5 identico: %s\n", identical(md5_fin_bak, md5_fin_new)))

con <- DBI::dbConnect(duckdb::duckdb(), dbdir = ":memory:")
on.exit(DBI::dbDisconnect(con, shutdown = TRUE), add = TRUE)
DBI::dbExecute(con, "SET memory_limit = '3GB'")
DBI::dbExecute(con, "SET threads = 4")

if (!identical(md5_fin_bak, md5_fin_new)) {
  cat("ALERTA: MD5 de ena_dataset_modelo_final.parquet difiere. Comparando fila a fila...\n")
  DBI::dbExecute(con, sprintf(
    "CREATE TEMP VIEW v_fb AS SELECT * FROM read_parquet('%s')", gsub("\\\\", "/", pq_fin_bak)
  ))
  DBI::dbExecute(con, sprintf(
    "CREATE TEMP VIEW v_fn AS SELECT * FROM read_parquet('%s')", gsub("\\\\", "/", pq_fin_new)
  ))
  n_diff <- DBI::dbGetQuery(con, paste(
    "SELECT",
    "  (SELECT COUNT(*) FROM (SELECT * FROM v_fb EXCEPT SELECT * FROM v_fn)) AS solo_bak,",
    "  (SELECT COUNT(*) FROM (SELECT * FROM v_fn EXCEPT SELECT * FROM v_fb)) AS solo_new"
  ))
  print(n_diff)
  stop("DETENER: ena_dataset_modelo_final.parquet NO tiene MD5 identico.", call. = FALSE)
}

cat("\n=== F3.3b ena_dataset_modelo.parquet (comparacion completa contra respaldo) ===\n")
pq_mod_new <- "data/processed/ena_dataset_modelo.parquet"
pq_mod_bak <- file.path(dir_bak, "ena_dataset_modelo.parquet")
cat(sprintf("Respaldo: bytes=%d | md5=%s\n",
            file.info(pq_mod_bak)$size, unname(tools::md5sum(pq_mod_bak))))
cat(sprintf("Nuevo   : bytes=%d | md5=%s\n",
            file.info(pq_mod_new)$size, unname(tools::md5sum(pq_mod_new))))

DBI::dbExecute(con, sprintf(
  "CREATE TEMP VIEW v_mb AS SELECT * FROM read_parquet('%s')", gsub("\\\\", "/", pq_mod_bak)
))
DBI::dbExecute(con, sprintf(
  "CREATE TEMP VIEW v_mn AS SELECT * FROM read_parquet('%s')", gsub("\\\\", "/", pq_mod_new)
))

cols_bak <- DBI::dbListFields(con, "v_mb")
cols_new <- DBI::dbListFields(con, "v_mn")
stopifnot(identical(cols_bak, cols_new))

n_cnt <- DBI::dbGetQuery(con, paste(
  "SELECT (SELECT COUNT(*) FROM v_mb) AS n_bak, (SELECT COUNT(*) FROM v_mn) AS n_new"
))
cat(sprintf("Filas respaldo=%d | Filas nuevo=%d | Columnas identicas=%d\n",
            n_cnt$n_bak, n_cnt$n_new, length(cols_new)))
stopifnot(identical(as.integer(n_cnt$n_bak), as.integer(n_cnt$n_new)))

# Contar diferencias en TODAS las columnas (uniendo por ID_FILA_CULTIVO)
cols_no_id <- setdiff(cols_new, "ID_FILA_CULTIVO")
exprs_diff <- vapply(cols_no_id, function(cc) {
  qc <- as.character(DBI::dbQuoteIdentifier(con, cc))
  sprintf("SUM(CASE WHEN b.%s IS DISTINCT FROM n.%s THEN 1 ELSE 0 END) AS %s", qc, qc, qc)
}, character(1L))
sql_diff_cols <- sprintf(
  paste(
    "SELECT SUM(CASE WHEN b.ID_FILA_CULTIVO IS NULL OR n.ID_FILA_CULTIVO IS NULL",
    "  THEN 1 ELSE 0 END) AS ids_no_emparejados, %s",
    "FROM v_mb b FULL OUTER JOIN v_mn n ON b.ID_FILA_CULTIVO = n.ID_FILA_CULTIVO"
  ),
  paste(exprs_diff, collapse = ", ")
)
df_diff_cols <- DBI::dbGetQuery(con, sql_diff_cols)
otras_cols <- setdiff(names(df_diff_cols), "P217_SUP_ha")
diffs_otras <- unlist(df_diff_cols[1L, otras_cols, drop = TRUE])
cat(sprintf("IDs no emparejados: %d | Diffs en otras %d columnas: %d | Diffs en P217_SUP_ha: %d\n",
            as.integer(df_diff_cols$ids_no_emparejados),
            length(otras_cols) - 1L,
            as.integer(sum(diffs_otras)),
            as.integer(df_diff_cols$P217_SUP_ha)))

if (as.integer(sum(diffs_otras)) > 0L) {
  print(diffs_otras[diffs_otras > 0])
  stop("DETENER: diferencias inesperadas fuera de P217_SUP_ha.", call. = FALSE)
}

df_8 <- DBI::dbGetQuery(con, paste(
  "SELECT n.ID_FILA_CULTIVO, n.ANIO, n.P104_SUP_ha,",
  "  b.P217_SUP_ha AS p217_antes, n.P217_SUP_ha AS p217_despues,",
  "  ROUND(n.P217_SUP_ha / n.P104_SUP_ha, 2) AS ratio_p217_p104",
  "FROM v_mb b INNER JOIN v_mn n ON b.ID_FILA_CULTIVO = n.ID_FILA_CULTIVO",
  "WHERE b.P217_SUP_ha IS DISTINCT FROM n.P217_SUP_ha",
  "ORDER BY n.ID_FILA_CULTIVO"
))
print(df_8, row.names = FALSE)
stopifnot(
  nrow(df_8) == 8L,
  all(df_8$ANIO == 2018L),
  all(is.na(df_8$p217_antes)),
  all(!is.na(df_8$p217_despues)),
  all(df_8$p217_despues > 10 * df_8$P104_SUP_ha)
)
cat("[OK] 3b verificado: exactamente 8 filas de 2018 con P217 > 10 x P104, 0 otras diferencias.\n")

cat("\n=== F3.3c medianas_rendimiento_cultivo.csv (MD5 antes vs despues) ===\n")
med_new <- "results/13_calidad/tablas/medianas_rendimiento_cultivo.csv"
med_bak <- file.path(dir_bak, "medianas_rendimiento_cultivo.csv")
md5_med_bak <- unname(tools::md5sum(med_bak))
md5_med_new <- unname(tools::md5sum(med_new))
cat(sprintf("Respaldo: bytes=%d | md5=%s\n", file.info(med_bak)$size, md5_med_bak))
cat(sprintf("Nuevo   : bytes=%d | md5=%s\n", file.info(med_new)$size, md5_med_new))
cat(sprintf("MD5 identico: %s\n", identical(md5_med_bak, md5_med_new)))
stopifnot(identical(md5_med_bak, md5_med_new))

cat("\n=== F3.3d conteos_reglas_por_anio.csv (antes vs despues) ===\n")
cnt_new_path <- "results/13_calidad/tablas/conteos_reglas_por_anio.csv"
cnt_bak_path <- file.path(dir_bak, "conteos_reglas_por_anio.csv")
cnt_bak <- utils::read.csv(cnt_bak_path, stringsAsFactors = FALSE)
cnt_new <- utils::read.csv(cnt_new_path, stringsAsFactors = FALSE)
cat(sprintf("MD5 respaldo: %s | MD5 nuevo: %s\n",
            unname(tools::md5sum(cnt_bak_path)), unname(tools::md5sum(cnt_new_path))))
cat("-- ANTES --\n")
print(cnt_bak, row.names = FALSE)
cat("-- DESPUES --\n")
print(cnt_new, row.names = FALSE)
stopifnot(identical(names(cnt_bak), names(cnt_new)), identical(cnt_bak$ANIO, cnt_new$ANIO))
diff_mat <- cnt_new[, -1L, drop = FALSE] - cnt_bak[, -1L, drop = FALSE]
rownames(diff_mat) <- cnt_new$ANIO
cat("-- DIFERENCIAS (DESPUES - ANTES) --\n")
print(diff_mat)
stopifnot(
  cnt_bak$n_ra_p217[cnt_bak$ANIO == 2018L] == 0L,
  cnt_new$n_ra_p217[cnt_new$ANIO == 2018L] == 8L,
  sum(abs(as.matrix(diff_mat))) == 8L
)
cat("[OK] 3d verificado: unicamente n_ra_p217 de 2018 paso de 0 a 8.\n")

cat("\n=== F3.4a targets::tar_outdated() post tar_make ===\n")
outd_post <- targets::tar_outdated()
print(outd_post)
stopifnot(length(outd_post) == 0L)

cat("\n=== F3.4b lintr ===\n")
lints <- c(lintr::lint_dir("R"), lintr::lint_dir("tests"), lintr::lint("_targets.R"))
cat("Total lints:", length(lints), "\n")
if (length(lints) > 0L) {
  print(lints)
  stop("DETENER: lintr reporto avisos.", call. = FALSE)
}

cat("\n=== F3.4c testthat ===\n")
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

cat("\n=== Metricas de tamano post-4.5d (autochequeo) ===\n")
arch_chk <- c(
  sort(Sys.glob("R/*.R")), sort(Sys.glob("sql/*.sql")),
  "_targets.R", sort(Sys.glob("tests/testthat/*.R"))
)
for (af in arch_chk) {
  cat(sprintf("%4d  %s\n", length(readLines(af, warn = FALSE)), af))
}

cat("\n[OK] FASE 3 COMPLETADA AL 100%.\n")
