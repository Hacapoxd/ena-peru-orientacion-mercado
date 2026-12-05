# Paso 4.3-B2 — Parte B1: Demostrar con all.equal que los dos Parquet no cambian
# Compara los Parquet recien generados por el R/11_armonizar.R refactorizado (<300 lineas)
# contra las copias de respaldo tomadas antes del cambio en diagnosticos/cache/.

source("diagnosticos/48_diag_43a_utils.R")

raiz <- obtener_raiz_proyecto()
dir_cache <- file.path(raiz, "diagnosticos", "cache")
dir_pq <- file.path(raiz, "data", "processed", "armonizado")

con <- DBI::dbConnect(duckdb::duckdb(shared_home = FALSE), dbdir = ":memory:")
on.exit(DBI::dbDisconnect(con, shutdown = TRUE), add = TRUE)
DBI::dbExecute(con, "SET memory_limit = '3GB'")
DBI::dbExecute(con, "SET threads = 2")
DBI::dbExecute(con, sprintf("SET temp_directory = '%s'", escapar_sql(dir_cache)))

leer_ordenado <- function(con, ruta, cols_ord) {
  sql <- sprintf(
    "SELECT * FROM read_parquet('%s') ORDER BY %s",
    escapar_sql(ruta),
    paste(cols_ord, collapse = ", ")
  )
  DBI::dbGetQuery(con, sql)
}

cat("=== B1: COMPARACION all.equal DE PARQUET ANTES VS DESPUES ===\n")

# 1) ua_armonizado.parquet (llave unica: ANIO, CCDD, CCPP, CCDI, UPM, ID_UA, UA)
ord_ua <- c("ANIO", "CCDD", "CCPP", "CCDI", "UPM", "ID_UA", "UA")
ua_antes <- leer_ordenado(con, file.path(dir_cache, "v12_backup_ua_armonizado.parquet"), ord_ua)
ua_despues <- leer_ordenado(con, file.path(dir_pq, "ua_armonizado.parquet"), ord_ua)

res_ua_def <- all.equal(ua_antes, ua_despues)
res_ua_0 <- all.equal(ua_antes, ua_despues, tolerance = 0)
dif_c09 <- abs(ua_antes$C09 - ua_despues$C09)
cat(sprintf(
  "ua_armonizado.parquet: filas=%d/%d | cols=%d/%d\n",
  nrow(ua_antes), nrow(ua_despues), ncol(ua_antes), ncol(ua_despues)
))
cat(sprintf("  - all.equal (default tol=1.49e-8): %s\n", paste(res_ua_def, collapse = "; ")))
cat(sprintf("  - all.equal (tol=0): %s\n", paste(res_ua_0, collapse = "; ")))
cat(sprintf(
  "  - C09 max_abs_diff=%.3e | n_diff_gt_0=%d | n_diff_gt_1e-12=%d | identico_gt50=%s\n",
  max(dif_c09, na.rm = TRUE),
  sum(dif_c09 > 0, na.rm = TRUE),
  sum(dif_c09 > 1e-12, na.rm = TRUE),
  identical(ua_antes$C09 > 50, ua_despues$C09 > 50)
))

# 2) cultivos_superficie_armonizado.parquet
# Nota: ID_FILA_CULTIVO es ROW_NUMBER() OVER () con preserve_insertion_order=false,
# por lo que comparamos: (a) todas las 12 columnas sustantivas ordenadas,
# y (b) verificamos el rango/unicidad de ID_FILA_CULTIVO.
ord_cult <- c(
  "ANIO", "CCDD", "CCPP", "CCDI", "UPM", "ID_UA", "UA",
  "P204_COD", "P204_TIPO", "P217_SUP_ha", "flag_p217_lt_00001", "flag_p217_corr12"
)
cult_antes <- leer_ordenado(
  con, file.path(dir_cache, "v12_backup_cultivos_superficie_armonizado.parquet"), ord_cult
)
cult_despues <- leer_ordenado(
  con, file.path(dir_pq, "cultivos_superficie_armonizado.parquet"), ord_cult
)

cols_sust <- setdiff(names(cult_antes), "ID_FILA_CULTIVO")
res_cult_def <- all.equal(
  cult_antes[, cols_sust, drop = FALSE],
  cult_despues[, cols_sust, drop = FALSE]
)
res_cult_0 <- all.equal(
  cult_antes[, cols_sust, drop = FALSE],
  cult_despues[, cols_sust, drop = FALSE],
  tolerance = 0
)
cat(sprintf(
  "cultivos_superficie_armonizado.parquet: filas=%d/%d | cols=%d/%d\n",
  nrow(cult_antes), nrow(cult_despues), ncol(cult_antes), ncol(cult_despues)
))
cat(sprintf("  - all.equal (12 cols sustantivas, default tol): %s\n", paste(res_cult_def, collapse = "; ")))
cat(sprintf("  - all.equal (12 cols sustantivas, tol=0): %s\n", paste(res_cult_0, collapse = "; ")))
cat(sprintf(
  "  - ID_FILA_CULTIVO rango/unicidad: antes=[%d..%d, uniq=%d] | despues=[%d..%d, uniq=%d]\n",
  min(cult_antes$ID_FILA_CULTIVO), max(cult_antes$ID_FILA_CULTIVO),
  length(unique(cult_antes$ID_FILA_CULTIVO)),
  min(cult_despues$ID_FILA_CULTIVO), max(cult_despues$ID_FILA_CULTIVO),
  length(unique(cult_despues$ID_FILA_CULTIVO))
))

if (!isTRUE(res_ua_def) || !isTRUE(res_cult_0)) {
  stop("DIFERENCIA DETECTADA en Parquet tras refactorizar R/11_armonizar.R!", call. = FALSE)
}
cat("[OK] Ambos Parquet verificados equivalentes (all.equal == TRUE).\n")
