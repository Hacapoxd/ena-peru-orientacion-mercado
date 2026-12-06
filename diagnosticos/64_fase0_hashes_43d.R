# Paso 4.3-D — Fase 0.3: Verificar hashes MD5 de referencia de las 5 tablas en ena_v2.duckdb
source("diagnosticos/48_diag_43a_utils.R")

con <- abrir_ena_raw(memory_limit = "3GB", threads = 4L)
on.exit(cerrar_ena_raw(con), add = TRUE)

tabs <- list(
  ua_armonizado = c("ANIO", "CCDD", "CCPP", "CCDI", "UPM", "ID_UA", "UA"),
  cultivos_superficie_armonizado = c("ID_FILA_CULTIVO"),
  titular_armonizado = c("ANIO", "CCDD", "CCPP", "CCDI", "UPM", "ID_UA", "UA"),
  insumos_cap200e_armonizado = c("ANIO", "CCDD", "CCPP", "CCDI", "UPM", "ID_UA", "UA", "P234_COD"),
  cultivo_armonizado = c("ID_FILA_CULTIVO")
)
esperados <- c(
  ua_armonizado = "32ada317af2cd55321c3a60c5b272162",
  cultivos_superficie_armonizado = "50c740279db535e2169ce7104ba5242f",
  titular_armonizado = "2e593db09cba5227cae8a0aa955b2b95",
  insumos_cap200e_armonizado = "9fa537dd2ad295ea5d0359447b94b390",
  cultivo_armonizado = "b893f186f817966de39d6ad29590e914"
)

out <- do.call(rbind, lapply(names(tabs), function(tb) {
  cols <- DBI::dbListFields(con, tb)
  ex <- paste(
    vapply(cols, function(c) sprintf("COALESCE(CAST(%s AS VARCHAR), '<NULL>')", q_id(con, c)), ""),
    collapse = " || '|' || "
  )
  sql <- sprintf(
    paste0(
      "WITH ord AS (SELECT ROW_NUMBER() OVER (ORDER BY %s) AS rn, md5(%s) AS h FROM %s) ",
      "SELECT '%s' AS tabla, COUNT(*) AS n_filas, md5(STRING_AGG(h, '' ORDER BY rn)) AS md5 FROM ord"
    ),
    paste(tabs[[tb]], collapse = ", "), ex, tb, tb
  )
  df <- DBI::dbGetQuery(con, sql)
  df$esperado <- esperados[[tb]]
  df$coincide <- identical(df$md5, df$esperado)
  df
}))

print(out, row.names = FALSE)
utils::write.csv(out, "diagnosticos/salidas/43d_03_hashes_referencia.csv", row.names = FALSE)
stopifnot(all(out$coincide))
cat("[OK] Los 5 hashes MD5 coinciden exactamente con 4.3-C.\n")
