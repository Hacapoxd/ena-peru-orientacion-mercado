# Paso 4.4 — Fase 5: Verificaciones 5.1-5.6 y 5.8 sobre dataset_modelo.parquet
# ANTI-FUGA: NUNCA calcula distribucion, media ni conteos por clase del objetivo en 2024-2025.
source("R/utils_io.R")
source("R/utils_validacion.R")
source("R/12_poblacion.R")
source("diagnosticos/67_fase0_44_control.R")

cfg <- leer_config()
vars_cfg <- leer_variables()
ruta_pq <- ruta_proyecto(cfg$rutas$dataset_modelo_parquet)
ruta_arm <- ruta_proyecto(cfg$rutas$duckdb_armonizado)
ruta_v2 <- ruta_proyecto(cfg$rutas$duckdb)
asegurar_directorio(ruta_proyecto("diagnosticos/salidas"))

con <- interno_duckdb_memoria(cfg)
on.exit(cerrar_duckdb(con), add = TRUE)
DBI::dbExecute(con, sprintf(
  "CREATE TEMP VIEW v_pq AS SELECT * FROM read_parquet('%s')", interno_escapar_sql(ruta_pq)
))

cat("=== 5.1 y 5.2 Filas y UA tras F6 vs referencia ===\n")
df_f6 <- DBI::dbGetQuery(con, paste(
  "SELECT ANIO, COUNT(*) AS filas_f6,",
  "  COUNT(DISTINCT CONCAT_WS('|', CCDD, CCPP, CCDI, UPM, ID_UA, UA)) AS uas_f6",
  "FROM v_pq GROUP BY ANIO ORDER BY ANIO"
))
con_arm <- abrir_duckdb(ruta_db = ruta_arm, read_only = TRUE, cfg = cfg)
df_f5 <- DBI::dbGetQuery(con_arm, paste(
  "SELECT ANIO, COUNT(*) AS filas_f5,",
  "  COUNT(DISTINCT CONCAT_WS('|', CCDD, CCPP, CCDI, UPM, ID_UA, UA)) AS uas_f5",
  "FROM cultivo_armonizado GROUP BY ANIO ORDER BY ANIO"
))
cerrar_duckdb(con_arm)

df_51 <- merge(df_f5, df_f6, by = "ANIO")
df_51 <- df_51[order(df_51$ANIO), ]
df_51$filas_excl <- df_51$filas_f5 - df_51$filas_f6
df_51$uas_excl <- df_51$uas_f5 - df_51$uas_f6
df_51$esp_filas_f6 <- c(100061L, 116527L, 120029L, 117294L, 115757L,
                        121660L, 105066L, 111788L, 158988L, 151783L)
df_51$esp_uas_excl <- c(58L, 72L, 66L, 90L, 71L, 91L, 102L, 336L, 462L, 462L)
df_51$ok_filas <- as.integer(df_51$filas_f6) == df_51$esp_filas_f6
df_51$ok_uas_excl <- as.integer(df_51$uas_excl) == df_51$esp_uas_excl
print(df_51, row.names = FALSE)
cat(sprintf("TOTAL filas_f6=%d (esp=1218953) | TOTAL uas_f6=%d (esp=272494) | uas_excl=%d\n",
            as.integer(sum(df_51$filas_f6)), as.integer(sum(df_51$uas_f6)),
            as.integer(sum(df_51$uas_excl))))
stopifnot(all(df_51$ok_filas), all(df_51$ok_uas_excl),
          as.integer(sum(df_51$filas_f6)) == 1218953L,
          as.integer(sum(df_51$uas_f6)) == 272494L)
utils::write.csv(df_51, "diagnosticos/salidas/44_51_filas_uas_f6.csv", row.names = FALSE)

cat("\n=== 5.3 % que vende SOLO 2015-2023 (sin ponderar y ponderado) ===\n")
df_53 <- DBI::dbGetQuery(con, paste(
  "SELECT ANIO, COUNT(*) AS n_filas,",
  "  ROUND(100.0 * AVG(CAST(ORIENTACION_MERCADO AS DOUBLE)), 2) AS pct_sin_pond,",
  "  ROUND(100.0 * SUM(CAST(ORIENTACION_MERCADO AS DOUBLE) * PESO) / SUM(PESO), 2) AS pct_pond",
  "FROM v_pq WHERE ANIO <= 2023 GROUP BY ANIO ORDER BY ANIO"
))
df_53$ref_sin_pond <- c(43.91, 42.53, 41.25, 41.37, 40.73, 41.36, 48.39, 45.34)
df_53$ref_pond <- c(39.01, 38.57, 36.94, 37.26, 35.63, 36.54, 41.88, 42.77)
df_53$diff_sin_pond <- round(df_53$pct_sin_pond - df_53$ref_sin_pond, 2)
df_53$diff_pond <- round(df_53$pct_pond - df_53$ref_pond, 2)
print(df_53, row.names = FALSE)
utils::write.csv(df_53, "diagnosticos/salidas/44_53_pct_vende_2015_2023.csv", row.names = FALSE)

cat("\n=== 5.4 Dominios de columnas (sin distribucion del objetivo 2024-2025) ===\n")
cols_num <- c("P104_SUP_ha", "NUM_PARCELAS", "P1104_A", "P101",
              "P217_SUP_ha", "PRODUCCION_KG", "P1001A_TOTAL", "PESO")
df_num <- do.call(rbind, lapply(cols_num, function(cc) {
  DBI::dbGetQuery(con, sprintf(
    paste("SELECT '%s' AS variable, COUNT(%s) AS n_no_na,",
          "SUM(CASE WHEN %s IS NULL THEN 1 ELSE 0 END) AS n_na,",
          "MIN(%s) AS min_val, MAX(%s) AS max_val FROM v_pq"),
    cc, cc, cc, cc, cc
  ))
}))
print(df_num, row.names = FALSE)
utils::write.csv(df_num, "diagnosticos/salidas/44_54_dominios_numericas.csv", row.names = FALSE)

cols_cat <- c("P111_1", "P204_TIPO", "P208", "P212", "P213", "P214",
              "P236", "P238", "P240", "P301A_3", "P701", "P704", "P801",
              "P901", "P905", "P1103", "P1105", "P1106", "REGION", "CCDD", "P707_1")
df_cat <- do.call(rbind, lapply(cols_cat, function(cc) {
  DBI::dbGetQuery(con, sprintf(
    paste("SELECT '%s' AS variable,",
          "STRING_AGG(DISTINCT CAST(%s AS VARCHAR), ',' ORDER BY CAST(%s AS VARCHAR)) AS valores,",
          "SUM(CASE WHEN %s IS NULL THEN 1 ELSE 0 END) AS n_na FROM v_pq"),
    cc, cc, cc, cc
  ))
}))
print(df_cat, row.names = FALSE)
utils::write.csv(df_cat, "diagnosticos/salidas/44_54_dominios_categoricas.csv", row.names = FALSE)

cat("\n=== 5.5 UPM: nulos, conteo anual y cruce 2015-2022 vs 2023-2025 ===\n")
df_upm_anio <- DBI::dbGetQuery(con, paste(
  "SELECT ANIO, SUM(CASE WHEN UPM IS NULL OR TRIM(UPM) = '' THEN 1 ELSE 0 END) AS n_null,",
  "  COUNT(DISTINCT UPM) AS n_upm_distintas FROM v_pq GROUP BY ANIO ORDER BY ANIO"
))
print(df_upm_anio, row.names = FALSE)
df_upm_cruce <- DBI::dbGetQuery(con, paste(
  "WITH u1 AS (SELECT DISTINCT UPM FROM v_pq WHERE ANIO <= 2022),",
  "     u2 AS (SELECT DISTINCT UPM FROM v_pq WHERE ANIO >= 2023)",
  "SELECT (SELECT COUNT(*) FROM u1) AS upm_1522,",
  "  (SELECT COUNT(*) FROM u2) AS upm_2325,",
  "  (SELECT COUNT(*) FROM u1 INNER JOIN u2 ON u1.UPM = u2.UPM) AS upm_repetidas_entre_marcos"
))
print(df_upm_cruce, row.names = FALSE)
if (as.integer(df_upm_cruce$upm_repetidas_entre_marcos) > 0L) {
  ej <- DBI::dbGetQuery(con, paste(
    "WITH u1 AS (SELECT DISTINCT UPM FROM v_pq WHERE ANIO <= 2022),",
    "     u2 AS (SELECT DISTINCT UPM FROM v_pq WHERE ANIO >= 2023)",
    "SELECT u1.UPM FROM u1 INNER JOIN u2 ON u1.UPM = u2.UPM ORDER BY u1.UPM LIMIT 10"
  ))
  cat("Ejemplos UPM repetidas (hasta 10):", paste(ej$UPM, collapse = ", "), "\n")
}
utils::write.csv(df_upm_anio, "diagnosticos/salidas/44_55_upm_por_anio.csv", row.names = FALSE)
utils::write.csv(df_upm_cruce, "diagnosticos/salidas/44_55_upm_cruce_marcos.csv", row.names = FALSE)

cat("\n=== 5.6 Doble ejecucion: hash de contenido del parquet e inmutabilidad de bases ===\n")
hash_pq_contenido <- function(ruta) {
  c_h <- interno_duckdb_memoria(cfg)
  on.exit(cerrar_duckdb(c_h), add = TRUE)
  DBI::dbExecute(c_h, sprintf(
    "CREATE TEMP VIEW vp AS SELECT * FROM read_parquet('%s')", interno_escapar_sql(ruta)
  ))
  cols <- DBI::dbListFields(c_h, "vp")
  ex <- paste(vapply(cols, function(cc) {
    sprintf("COALESCE(CAST(%s AS VARCHAR), '<NULL>')", as.character(DBI::dbQuoteIdentifier(c_h, cc)))
  }, character(1L)), collapse = " || '|' || ")
  sql <- sprintf(
    "WITH o AS (SELECT ROW_NUMBER() OVER (ORDER BY ID_FILA_CULTIVO) AS rn, md5(%s) AS h FROM vp)
     SELECT md5(STRING_AGG(h, '' ORDER BY rn)) AS md5_cont FROM o", ex
  )
  DBI::dbGetQuery(c_h, sql)$md5_cont[[1L]]
}

h_antes <- calcular_hashes_referencia_44(cfg)
pq_run2 <- ruta_proyecto("diagnosticos/cache/ena_dataset_modelo_run2.parquet")
construir_dataset_modelo(cfg = cfg, vars_cfg = vars_cfg, ruta_parquet = pq_run2, validar = TRUE)
h_despues <- calcular_hashes_referencia_44(cfg)

md5_cont_1 <- hash_pq_contenido(ruta_pq)
md5_cont_2 <- hash_pq_contenido(pq_run2)
md5_bin_1 <- unname(tools::md5sum(ruta_pq))
md5_bin_2 <- unname(tools::md5sum(pq_run2))
unlink(pq_run2)

df_56 <- data.frame(
  prueba = c("parquet_contenido_run1_vs_run2", "parquet_archivo_run1_vs_run2",
             "ena_v2_inmutable_en_12", "tablas_arm_5_de_5_vs_fase0"),
  val1 = c(md5_cont_1, md5_bin_1,
           h_antes$md5[h_antes$objeto == "ena_v2.duckdb"], "5/5"),
  val2 = c(md5_cont_2, md5_bin_2,
           h_despues$md5[h_despues$objeto == "ena_v2.duckdb"], "5/5"),
  coincide = c(
    identical(md5_cont_1, md5_cont_2),
    identical(md5_bin_1, md5_bin_2),
    identical(h_antes$md5[h_antes$objeto == "ena_v2.duckdb"],
              h_despues$md5[h_despues$objeto == "ena_v2.duckdb"]),
    identical(h_antes$md5[h_antes$tipo == "tabla_ena_armonizado"],
              h_despues$md5[h_despues$tipo == "tabla_ena_armonizado"])
  ),
  stringsAsFactors = FALSE
)
print(df_56, row.names = FALSE)
ref0 <- utils::read.csv("diagnosticos/salidas/44_03_hashes_referencia.csv", stringsAsFactors = FALSE)
m0 <- merge(ref0[ref0$tipo == "tabla_ena_armonizado", ],
            h_despues[h_despues$tipo == "tabla_ena_armonizado", ], by = "objeto")
stopifnot(identical(md5_cont_1, md5_cont_2), all(m0$md5.x == m0$md5.y),
          df_56$coincide[df_56$prueba == "ena_v2_inmutable_en_12"])
utils::write.csv(df_56, "diagnosticos/salidas/44_56_reproducibilidad.csv", row.names = FALSE)

cat("\n=== 5.8 CORR-15: filas literales de docs/diccionario_variables.csv ===\n")
dic_lines <- readLines(ruta_proyecto(cfg$rutas$diccionario_csv), encoding = "UTF-8", warn = FALSE)
cat(dic_lines[1L], "\n")
for (nm in c("P208", "P204_TIPO", "P219_EQUIV_KG")) {
  hit <- grep(paste0('^"', nm, '",'), dic_lines, value = TRUE)
  cat(hit, "\n")
}
cat("\n[OK] Fase 5 (5.1-5.6, 5.8) completada sin errores.\n")
