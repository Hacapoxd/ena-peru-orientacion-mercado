# Paso 4.4 — Fase 0.3 / 1.4 / 5.6: Hashes MD5 de las 5 tablas de ena_armonizado.duckdb y ena_v2.duckdb
source("R/utils_io.R")

calcular_hashes_referencia_44 <- function(cfg = leer_config()) {
  ruta_v2 <- ruta_proyecto(cfg$rutas$duckdb)
  ruta_arm <- ruta_proyecto(cfg$rutas$duckdb_armonizado)
  md5_v2 <- unname(tools::md5sum(ruta_v2))

  con <- abrir_duckdb(ruta_db = ruta_arm, read_only = TRUE, cfg = cfg)
  on.exit(cerrar_duckdb(con), add = TRUE)

  tabs <- list(
    ua_armonizado = c("ANIO", "CCDD", "CCPP", "CCDI", "UPM", "ID_UA", "UA"),
    cultivos_superficie_armonizado = c("ID_FILA_CULTIVO"),
    titular_armonizado = c("ANIO", "CCDD", "CCPP", "CCDI", "UPM", "ID_UA", "UA"),
    insumos_cap200e_armonizado = c("ANIO", "CCDD", "CCPP", "CCDI", "UPM", "ID_UA", "UA", "P234_COD"),
    cultivo_armonizado = c("ID_FILA_CULTIVO")
  )
  filas <- lapply(names(tabs), function(tb) {
    cols <- DBI::dbListFields(con, tb)
    ex <- paste(
      vapply(cols, function(cc) {
        sprintf("COALESCE(CAST(%s AS VARCHAR), '<NULL>')", as.character(DBI::dbQuoteIdentifier(con, cc)))
      }, character(1L)),
      collapse = " || '|' || "
    )
    sql <- sprintf(
      paste0(
        "WITH ord AS (SELECT ROW_NUMBER() OVER (ORDER BY %s) AS rn, md5(%s) AS h FROM %s) ",
        "SELECT '%s' AS objeto, 'tabla_ena_armonizado' AS tipo, COUNT(*) AS n_filas, ",
        "%d AS n_cols, md5(STRING_AGG(h, '' ORDER BY rn)) AS md5 FROM ord"
      ),
      paste(tabs[[tb]], collapse = ", "), ex, tb, tb, length(cols)
    )
    DBI::dbGetQuery(con, sql)
  })
  do.call(rbind, c(filas, list(data.frame(
    objeto = "ena_v2.duckdb", tipo = "archivo", n_filas = NA_integer_, n_cols = NA_integer_,
    md5 = md5_v2, stringsAsFactors = FALSE
  ))))
}

if (sys.nframe() == 0L) {
  args <- commandArgs(trailingOnly = TRUE)
  ruta_out <- if (length(args) >= 1L) args[1L] else "diagnosticos/salidas/44_03_hashes_referencia.csv"
  df_ref <- calcular_hashes_referencia_44()
  print(df_ref, row.names = FALSE)
  asegurar_directorio(dirname(ruta_proyecto(ruta_out)))
  utils::write.csv(df_ref, ruta_proyecto(ruta_out), row.names = FALSE)
  cat("[OK] Guardado:", ruta_out, "\n")
}
