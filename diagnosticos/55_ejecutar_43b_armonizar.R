# Ejecución y validación del Paso 4.3-B (R/11_armonizar.R sobre ena_v2.duckdb READ_ONLY)
source(here::here("R", "utils_io.R"))
source(here::here("R", "utils_validacion.R"))
source(here::here("R", "11_armonizar.R"))

cat("=== EJECUCION DE R/11_armonizar.R (READ_ONLY sobre ena_v2.duckdb) ===\n")
res <- ejecutar_armonizacion_ua(exportar = TRUE, validar = TRUE)

cat(sprintf(
  paste0(
    "Completado en %.2f s\n",
    "- UAs universo F1-F5: %d | UAs en tabla_ua: %d\n",
    "- Cultivos antes join: %d | Cultivos despues join: %d\n",
    "- Total conflictos intra-UA (vars no agregadas): %d\n",
    "- CORR-05 (P1215A_1 ausente en ena_raw): %s\n",
    "- Parquet UA: %s\n",
    "- Parquet cultivos superficie: %s\n"
  ),
  res$segundos,
  res$n_uas_universo, res$n_uas_tabla,
  res$n_cultivos_antes, res$n_cultivos_despues,
  sum(res$conflictos$n_uas_con_conflicto),
  res$contrastes$corr05_p1215a1_ausente,
  res$rutas$ua_parquet,
  res$rutas$cultivos_sup_parquet
))

cat("\n--- Conflictos intra-UA ---\n")
print(as.data.frame(res$conflictos), row.names = FALSE)

cat("\n--- CORR-07: UAs con C09 > 50 ha y C09 nulo por anio ---\n")
print(as.data.frame(res$contrastes$c09_por_anio), row.names = FALSE)

cat("\n--- CORR-04: Contraste 2015 (P104 y P217) ---\n")
print(as.data.frame(res$contrastes$corr04_2015), row.names = FALSE)

cat("\n--- CORR-12: P217 < 0.0001 y P217 > 10 x P104 (solo 2018) ---\n")
print(as.data.frame(res$contrastes$corr12_por_anio), row.names = FALSE)

# Verificacion round-trip de ambos Parquet escritos con DuckDB
ua_pq <- leer_parquet_duckdb(res$rutas$ua_parquet)
cult_pq <- leer_parquet_duckdb(
  res$rutas$cultivos_sup_parquet,
  columnas = c("ANIO", "P217_SUP_ha", "flag_p217_corr12")
)
cat(sprintf(
  "\n--- Verificacion round-trip Parquet ---\n- ua_armonizado.parquet: %d filas x %d cols\n- cultivos_superficie_armonizado.parquet: %d filas (NA P217=%d, CORR-12=%d)\n",
  nrow(ua_pq), ncol(ua_pq), nrow(cult_pq),
  sum(is.na(cult_pq$P217_SUP_ha)), sum(cult_pq$flag_p217_corr12)
))
