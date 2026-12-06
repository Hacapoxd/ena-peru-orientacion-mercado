# Paso 4.5-IMPL — F3: Verificaciones V1-V6 sobre ena_dataset_modelo_final.parquet
# ANTI-FUGA: nunca imprime filas de 2024-2025 (solo conteos por anio y regla) ni referencia el objetivo.
source("R/utils_io.R")
source("R/13_calidad_produccion.R")

cfg <- leer_config()
cal <- leer_calidad()
ruta_orig <- ruta_proyecto(cal$rutas$parquet_entrada)
ruta_fin <- ruta_proyecto(cal$rutas$parquet_salida)
ruta_med <- ruta_proyecto(cal$rutas$medianas_csv)
dir_out <- ruta_proyecto("diagnosticos/salidas")
asegurar_directorio(dir_out)

hash_parquet_cols <- function(ruta, cols_excluir = character(0)) {
  con_h <- interno_duckdb_memoria(cfg)
  on.exit(cerrar_duckdb(con_h), add = TRUE)
  DBI::dbExecute(con_h, sprintf(
    "CREATE TEMP VIEW vh AS SELECT * FROM read_parquet('%s')", interno_escapar_sql(ruta)
  ))
  cols <- setdiff(DBI::dbListFields(con_h, "vh"), cols_excluir)
  ex <- paste(vapply(cols, function(cc) {
    sprintf("COALESCE(CAST(%s AS VARCHAR), '<NULL>')", as.character(DBI::dbQuoteIdentifier(con_h, cc)))
  }, character(1L)), collapse = " || '|' || ")
  sql <- sprintf(
    "WITH o AS (SELECT ROW_NUMBER() OVER (ORDER BY ID_FILA_CULTIVO) AS rn, md5(%s) AS h FROM vh)
     SELECT md5(STRING_AGG(h, '' ORDER BY rn)) AS md5 FROM o", ex
  )
  DBI::dbGetQuery(con_h, sql)$md5[[1L]]
}

con <- interno_duckdb_memoria(cfg)
on.exit(cerrar_duckdb(con), add = TRUE)
DBI::dbExecute(con, sprintf(
  "CREATE TEMP VIEW v_orig AS SELECT * FROM read_parquet('%s')", interno_escapar_sql(ruta_orig)
))
DBI::dbExecute(con, sprintf(
  "CREATE TEMP VIEW v_fin AS SELECT * FROM read_parquet('%s')", interno_escapar_sql(ruta_fin)
))

cat("=== V1: Filas, columnas y orden exacto ===\n")
cols_o <- DBI::dbListFields(con, "v_orig")
cols_f <- DBI::dbListFields(con, "v_fin")
n_o <- as.integer(DBI::dbGetQuery(con, "SELECT COUNT(*) AS n FROM v_orig")$n[[1L]])
n_f <- as.integer(DBI::dbGetQuery(con, "SELECT COUNT(*) AS n FROM v_fin")$n[[1L]])
cat(sprintf("Original: %d filas x %d cols | Final: %d filas x %d cols | orden identico: %s\n",
            n_o, length(cols_o), n_f, length(cols_f), identical(cols_o, cols_f)))
stopifnot(n_o == 1218953L, n_f == 1218953L, length(cols_f) == 39L, identical(cols_o, cols_f))

cat("\n=== V2: MD5 de las 37 columnas distintas de P217_SUP_ha y PRODUCCION_KG ===\n")
h_37_o <- hash_parquet_cols(ruta_orig, c("P217_SUP_ha", "PRODUCCION_KG"))
h_37_f <- hash_parquet_cols(ruta_fin, c("P217_SUP_ha", "PRODUCCION_KG"))
cat(sprintf("MD5 37 cols orig: %s\nMD5 37 cols fin : %s\nIdentico: %s\n",
            h_37_o, h_37_f, identical(h_37_o, h_37_f)))
stopifnot(identical(h_37_o, h_37_f))

cat("\n=== V3: Medianas vs 45_d3b_rendimiento_cultivos_n50.csv (y exacto sin R-A) ===\n")
med_act <- utils::read.csv(
  ruta_med, stringsAsFactors = FALSE,
  colClasses = c(P204_COD = "character", P204_NOM = "character", n = "integer", mediana = "numeric")
)
med_d3b <- utils::read.csv(
  ruta_proyecto("diagnosticos/salidas/45_d3b_rendimiento_cultivos_n50.csv"),
  stringsAsFactors = FALSE,
  colClasses = c(P204_COD = "character", P204_NOM = "character")
)
med_sin_ra <- DBI::dbGetQuery(con, paste(
  "SELECT P204_COD, CAST(COUNT(PRODUCCION_KG / P217_SUP_ha) AS INTEGER) AS n_sin_ra,",
  "  QUANTILE_CONT(PRODUCCION_KG / P217_SUP_ha, 0.50) AS p50_sin_ra",
  "FROM v_orig WHERE ANIO <= 2023 AND P217_SUP_ha > 0 AND PRODUCCION_KG IS NOT NULL",
  "GROUP BY P204_COD HAVING COUNT(PRODUCCION_KG / P217_SUP_ha) >= 50"
))
cmp <- merge(med_act, med_d3b[, c("P204_COD", "n", "p50")], by = "P204_COD",
             suffixes = c("_impl", "_d3b"))
cmp <- merge(cmp, med_sin_ra, by = "P204_COD")
cmp$diff_round2 <- abs(round(cmp$mediana, 2) - as.numeric(cmp$p50))
cmp$diff_exacto <- abs(cmp$mediana - cmp$p50_sin_ra)
cat(sprintf("Cultivos con mediana: impl=%d, d3b=%d, emparejados=%d\n",
            nrow(med_act), nrow(med_d3b), nrow(cmp)))
difs <- cmp[cmp$diff_exacto > 1e-6 | cmp$n_impl != cmp$n_d3b, ]
cat(sprintf("Cultivos con diferencia (|mediana - p50_sin_ra| > 1e-6 o distinto n): %d\n", nrow(difs)))
print(difs[, c("P204_COD", "P204_NOM", "n_d3b", "n_impl", "p50_sin_ra", "mediana",
               "diff_exacto", "diff_round2")], row.names = FALSE)
stopifnot(nrow(med_act) == 294L, nrow(cmp) == 294L,
          all(difs$P204_COD %in% c("2104", "2109", "1438")))
utils::write.csv(cmp, file.path(dir_out, "45i_v3_comparacion_medianas.csv"), row.names = FALSE)

cat("\n=== V4: R-A (P217_SUP_ha cambiadas por anio; detalle solo ANIO <= 2023) ===\n")
v4_anio <- DBI::dbGetQuery(con, paste(
  "SELECT o.ANIO, CAST(COUNT(*) AS INTEGER) AS n_filas,",
  "  CAST(SUM(CASE WHEN o.P217_SUP_ha IS NOT NULL AND f.P217_SUP_ha IS NULL THEN 1 ELSE 0 END) AS INTEGER) AS n_ra",
  "FROM v_orig o INNER JOIN v_fin f ON o.ID_FILA_CULTIVO = f.ID_FILA_CULTIVO",
  "GROUP BY o.ANIO ORDER BY o.ANIO"
))
print(v4_anio, row.names = FALSE)
v4_det <- DBI::dbGetQuery(con, paste(
  "SELECT o.ID_FILA_CULTIVO, o.ANIO, o.P204_COD, o.P204_NOM, o.P217_SUP_ha AS p217_orig,",
  "  o.P104_SUP_ha, ROUND(o.P217_SUP_ha / o.P104_SUP_ha, 2) AS razon_p217_p104,",
  "  f.P217_SUP_ha AS p217_fin, f.PRODUCCION_KG AS prod_fin",
  "FROM v_orig o INNER JOIN v_fin f ON o.ID_FILA_CULTIVO = f.ID_FILA_CULTIVO",
  "WHERE o.ANIO <= 2023 AND o.P217_SUP_ha IS NOT NULL AND f.P217_SUP_ha IS NULL",
  "ORDER BY o.ID_FILA_CULTIVO"
))
print(v4_det, row.names = FALSE)
stopifnot(nrow(v4_det) == 3L, all(v4_det$ANIO == 2022L),
          setequal(as.integer(v4_det$ID_FILA_CULTIVO), c(733782L, 713578L, 698765L)))
utils::write.csv(v4_anio, file.path(dir_out, "45i_v4_ra_por_anio.csv"), row.names = FALSE)
utils::write.csv(v4_det, file.path(dir_out, "45i_v4_ra_detalle_le2023.csv"), row.names = FALSE)

cat("\n=== V5: R-B (conteos todos los anios; detalle completo solo ANIO <= 2023) ===\n")
v5_anio <- utils::read.csv(ruta_proyecto(cal$rutas$conteos_csv), stringsAsFactors = FALSE)
print(v5_anio, row.names = FALSE)

duckdb::duckdb_register(con, "v_med", med_act, overwrite = TRUE)
v5_det <- DBI::dbGetQuery(con, paste(
  "SELECT o.ID_FILA_CULTIVO, o.ANIO, o.P204_COD, o.P204_NOM,",
  "  f.P217_SUP_ha, o.PRODUCCION_KG AS prod_orig,",
  "  ROUND(o.PRODUCCION_KG / f.P217_SUP_ha, 2) AS rend,",
  "  ROUND(m.mediana, 2) AS mediana,",
  "  ROUND((o.PRODUCCION_KG / f.P217_SUP_ha) / m.mediana, 4) AS razon,",
  "  CASE",
  "    WHEN (o.PRODUCCION_KG / f.P217_SUP_ha) > 1000000 AND m.mediana IS NOT NULL",
  "      AND (o.PRODUCCION_KG / f.P217_SUP_ha) >= 20 * m.mediana THEN 'tope_y_20x'",
  "    WHEN (o.PRODUCCION_KG / f.P217_SUP_ha) > 1000000 THEN 'tope'",
  "    ELSE '20x'",
  "  END AS motivo",
  "FROM v_orig o",
  "INNER JOIN v_fin f ON o.ID_FILA_CULTIVO = f.ID_FILA_CULTIVO",
  "LEFT JOIN v_med m ON o.P204_COD = m.P204_COD",
  "WHERE o.ANIO <= 2023 AND o.PRODUCCION_KG IS NOT NULL AND f.PRODUCCION_KG IS NULL",
  "ORDER BY razon DESC NULLS FIRST, o.ID_FILA_CULTIVO"
))
cat(sprintf("Total R-B en ANIO <= 2023: %d (tope=%d, 20x=%d, ambos=%d)\n",
            nrow(v5_det),
            sum(v5_det$motivo %in% c("tope", "tope_y_20x")),
            sum(v5_det$motivo %in% c("20x", "tope_y_20x")),
            sum(v5_det$motivo == "tope_y_20x")))
print(v5_det, row.names = FALSE)
stopifnot(nrow(v5_det) >= 4L, nrow(v5_det) <= 6L, all(v5_det$ANIO <= 2023L))
utils::write.csv(v5_anio, file.path(dir_out, "45i_v5_conteos_todos_anios.csv"), row.names = FALSE)
utils::write.csv(v5_det, file.path(dir_out, "45i_v5_rb_detalle_le2023.csv"), row.names = FALSE)

cat("\n=== V6: Doble ejecucion (borrar solo parquet final y medianas, regenerar con tar_make) ===\n")
h_cont_1 <- hash_parquet_cols(ruta_fin)
h_bin_1 <- unname(tools::md5sum(ruta_fin))
h_med_1 <- unname(tools::md5sum(ruta_med))
cerrar_duckdb(con)

unlink(c(ruta_fin, ruta_med))
stopifnot(!file.exists(ruta_fin), !file.exists(ruta_med))
targets::tar_make()

h_cont_2 <- hash_parquet_cols(ruta_fin)
h_bin_2 <- unname(tools::md5sum(ruta_fin))
h_med_2 <- unname(tools::md5sum(ruta_med))

v6 <- data.frame(
  artefacto = c("parquet_final_contenido", "parquet_final_binario", "medianas_csv_binario"),
  md5_run1 = c(h_cont_1, h_bin_1, h_med_1),
  md5_run2 = c(h_cont_2, h_bin_2, h_med_2),
  identico = c(identical(h_cont_1, h_cont_2), identical(h_bin_1, h_bin_2),
               identical(h_med_1, h_med_2)),
  stringsAsFactors = FALSE
)
print(v6, row.names = FALSE)
stopifnot(all(v6$identico))
utils::write.csv(v6, file.path(dir_out, "45i_v6_doble_ejecucion.csv"), row.names = FALSE)
cat("\n[OK] V1-V6 completadas y verificadas.\n")
