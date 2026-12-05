# Tarea 4.2-E: Verificación exhaustiva de vacíos, nulos y valores de la ingesta (SOLO LECTURA)
# Solo R + DuckDB (memory_limit='3GB', ena_v2.duckdb con read_only=TRUE).
# Salidas: diagnosticos/salidas/v9_*.csv | Caché temporal: diagnosticos/cache/v9_*.parquet
# No modifica R/, config/, sql/, tests/, docs/, data/ ni ningún .duckdb.

source(here::here("R", "utils_io.R"))
source(here::here("R", "utils_validacion.R"))
source(here::here("R", "10_ingesta.R"))

t_inicio <- proc.time()[["elapsed"]]
cfg <- leer_config()
spec <- leer_columnas_ingesta()
anios_validos <- as.integer(unlist(cfg$anios$estudio))
anios_sql <- paste(anios_validos, collapse = ", ")

ruta_1424 <- ruta_proyecto(cfg$rutas$csv_crudos$ena_2014_2024)
ruta_2025 <- ruta_proyecto(cfg$rutas$csv_crudos$ena_2025)
ruta_db <- ruta_proyecto(cfg$rutas$duckdb)
dir_sal <- asegurar_directorio(ruta_proyecto("diagnosticos", "salidas"))
dir_cache <- asegurar_directorio(ruta_proyecto("diagnosticos", "cache"))

# DuckDB en memoria con memory_limit='3GB', threads=2 (y ena_v2.duckdb en READ_ONLY)
cfg_mem <- list(duckdb = list(memory_limit = "3GB", threads = 2L))
con <- interno_duckdb_memoria(cfg_mem)
on.exit(cerrar_duckdb(con), add = TRUE)
DBI::dbExecute(con, "SET preserve_insertion_order = false")
DBI::dbExecute(
  con,
  sprintf("ATTACH '%s' AS dst (READ_ONLY);", interno_escapar_sql(ruta_db))
)

cat("=== CONFIGURACION DUCKDB ===\n")
print(DBI::dbGetQuery(
  con,
  "SELECT current_setting('memory_limit') AS memory_limit, current_setting('threads') AS threads"
))

# ==============================================================================
# PUNTO 3: PRUEBA DEL METODO (CSV pequeño temporal)
# ==============================================================================
cat("\n=== PUNTO 3: PRUEBA DEL METODO (distincion vacio, \"\", espacios, \"NA\") ===\n")
tmp_dir <- tempfile("prueba_nulos_")
dir.create(tmp_dir, recursive = TRUE)
on.exit(unlink(tmp_dir, recursive = TRUE), add = TRUE)

csv_prueba <- file.path(tmp_dir, "prueba_vacios.csv")
pq_prueba <- file.path(tmp_dir, "prueba_vacios.parquet")
writeLines(
  c(
    "caso,val",
    "1_vacio_sin_comillas,",
    "2_comillas_vacias,\"\"",
    "3_espacios_sin_comillas,   ",
    "4_espacios_con_comillas,\"   \"",
    "5_texto_NA,\"NA\"",
    "6_texto_NULL,\"NULL\"",
    "7_texto_NaN,\"NaN\"",
    "8_texto_punto,\".\"",
    "9_valor_normal,\"10206,\""
  ),
  csv_prueba
)

p_csv_sql <- interno_escapar_sql(csv_prueba)
p_pq_sql <- interno_escapar_sql(pq_prueba)

# Modo A: nullstr='__NUNCA_NULO__', allow_quoted_nulls=false (nada se vuelve NULL solo)
res_modo_a <- DBI::dbGetQuery(con, sprintf(
  paste0(
    "SELECT caso, val IS NULL AS es_null, val = '' AS es_vacio, ",
    "(val IS NOT NULL AND val != '' AND TRIM(val) = '') AS es_solo_espacios, ",
    "LENGTH(val) AS largo, COALESCE(val, '<SQL_NULL>') AS repr ",
    "FROM read_csv('%s', delim=',', quote='\"', escape='\"', header=true, ",
    "all_varchar=true, nullstr='__NUNCA_NULO__', allow_quoted_nulls=false) ORDER BY caso"
  ), p_csv_sql
))
cat("\nModo A (nullstr='__NUNCA_NULO__', allow_quoted_nulls=false -> vacios NO se vuelven NULL):\n")
print(res_modo_a, row.names = FALSE, right = FALSE)

# Modo B: nullstr='', allow_quoted_nulls=false (distingue ,, como NULL vs "" como '')
res_modo_b <- DBI::dbGetQuery(con, sprintf(
  paste0(
    "SELECT caso, val IS NULL AS es_null, val = '' AS es_vacio, ",
    "(val IS NOT NULL AND val != '' AND TRIM(val) = '') AS es_solo_espacios, ",
    "LENGTH(val) AS largo, COALESCE(val, '<SQL_NULL>') AS repr ",
    "FROM read_csv('%s', delim=',', quote='\"', escape='\"', header=true, ",
    "all_varchar=true, nullstr='', allow_quoted_nulls=false) ORDER BY caso"
  ), p_csv_sql
))
cat("\nModo B (nullstr='', allow_quoted_nulls=false -> distingue ,, [NULL] vs \"\" [''] vs espacios vs \"NA\"):\n")
print(res_modo_b, row.names = FALSE, right = FALSE)

# Verificar que el caché Parquet preserva intacto el Modo B
DBI::dbExecute(con, sprintf(
  paste0(
    "COPY (SELECT caso, val FROM read_csv('%s', delim=',', quote='\"', escape='\"', ",
    "header=true, all_varchar=true, nullstr='', allow_quoted_nulls=false)) ",
    "TO '%s' (FORMAT PARQUET, COMPRESSION ZSTD)"
  ), p_csv_sql, p_pq_sql
))
res_pq <- DBI::dbGetQuery(con, sprintf(
  paste0(
    "SELECT caso, val IS NULL AS es_null, val = '' AS es_vacio, ",
    "(val IS NOT NULL AND val != '' AND TRIM(val) = '') AS es_solo_espacios, ",
    "LENGTH(val) AS largo, COALESCE(val, '<SQL_NULL>') AS repr ",
    "FROM read_parquet('%s') ORDER BY caso"
  ), p_pq_sql
))
cat(sprintf("Round-trip Parquet preserva Modo B identico: %s\n", identical(res_modo_b, res_pq)))

ruta_v9_00 <- file.path(dir_sal, "v9_00_prueba_metodo_lectura.csv")
res_modo_a$modo <- "A_nullstr_centinela"
res_modo_b$modo <- "B_nullstr_vacio_sin_comillas"
utils::write.csv(rbind(res_modo_a, res_modo_b), ruta_v9_00, row.names = FALSE)

# ==============================================================================
# CACHE COLUMNAR CRUDO SIN TRANSFORMACIONES (1 pasada por CSV -> diagnosticos/cache/)
# Usa Modo B (nullstr='', allow_quoted_nulls=false):
#   - vacío sin comillas ,,  -> SQL NULL (etiquetado 'vacio_sin_comillas')
#   - comillas vacías ""     -> ''       (etiquetado 'comillas_vacias')
#   - solo espacios          -> '   '    (TRIM(x)='' y x!='')
#   - textos NA/NULL/NaN/.   -> literal
#   - ausente en CSV         -> columna no proyectada (controlado por _fuente)
# ==============================================================================
pq_1424 <- file.path(dir_cache, "v9_csv_crudo_1424.parquet")
pq_2025 <- file.path(dir_cache, "v9_csv_crudo_2025.parquet")

crear_cache_crudo <- function(con, ruta_csv, etiqueta, spec_cols, anios_str, ruta_pq) {
  t0 <- proc.time()[["elapsed"]]
  comp <- if (es_archivo_gzip(ruta_csv)) ", compression = 'gzip'" else ""
  sel <- vapply(seq_len(nrow(spec_cols)), function(i) {
    col <- spec_cols$nombre[i]
    q <- as.character(DBI::dbQuoteIdentifier(con, col))
    if (identical(spec_cols$ausente_en[i], etiqueta)) {
      sprintf("CAST(NULL AS VARCHAR) AS %s", q)
    } else {
      q
    }
  }, character(1L))
  sql <- sprintf(
    paste0(
      "COPY (\n",
      "  SELECT '%s' AS _fuente, TRY_CAST(NULLIF(TRIM(\"ANIO\"), '') AS INTEGER) AS _anio_int,\n",
      "         %s\n",
      "  FROM read_csv('%s', delim=',', quote='\"', escape='\"', header=true,\n",
      "                all_varchar=true, nullstr='', allow_quoted_nulls=false%s)\n",
      "  WHERE TRY_CAST(NULLIF(TRIM(\"ANIO\"), '') AS INTEGER) IN (%s)\n",
      ") TO '%s' (FORMAT PARQUET, COMPRESSION ZSTD, ROW_GROUP_SIZE 100000);"
    ),
    etiqueta,
    paste(sel, collapse = ", "),
    interno_escapar_sql(ruta_csv),
    comp,
    anios_str,
    interno_escapar_sql(ruta_pq)
  )
  DBI::dbExecute(con, sql)
  proc.time()[["elapsed"]] - t0
}

cat("\n=== CREANDO CACHE CRUDO SIN TRANSFORMACIONES (1 PASADA POR CSV) ===\n")
t_c14 <- crear_cache_crudo(con, ruta_1424, "2014_2024", spec, anios_sql, pq_1424)
cat(sprintf("Cache 2014-2024 listo en %.2f s (%.1f MB)\n", t_c14, file.info(pq_1424)$size / 1e6))
t_c25 <- crear_cache_crudo(con, ruta_2025, "2025", spec, anios_sql, pq_2025)
cat(sprintf("Cache 2025 GZIP listo en %.2f s (%.1f MB)\n", t_c25, file.info(pq_2025)$size / 1e6))

DBI::dbExecute(con, sprintf(
  "CREATE OR REPLACE TEMP VIEW v_src AS SELECT * FROM read_parquet(['%s', '%s']);",
  interno_escapar_sql(pq_1424), interno_escapar_sql(pq_2025)
))

# Verificar filas totales en origen cacheado vs destino ena_raw
n_src <- DBI::dbGetQuery(con, "SELECT COUNT(*) AS n FROM v_src")$n
n_dst <- DBI::dbGetQuery(con, "SELECT COUNT(*) AS n FROM dst.ena_raw")$n
cat(sprintf("Verificacion filas totales -> origen=%0.f | destino=%0.f | diff=%0.f\n",
            n_src, n_dst, n_dst - n_src))

# ==============================================================================
# PUNTO 2A: CONTEO DE VACIOS, NULL, ESPACIOS, TEXTOS NA/NULL/NaN/. Y LLENOS
# ==============================================================================
cat("\n=== PUNTO 2A: PERFIL DE NULOS/VACIOS/ESPACIOS/TEXTOS NA (79 cols x 10 anios) ===\n")
t0_2a <- proc.time()[["elapsed"]]

perfil_columna <- function(con, col, ausente_en) {
  q <- as.character(DBI::dbQuoteIdentifier(con, col))
  # En origen (Modo B: NULL = vacío sin comillas o columna ausente; '' = comillas vacías "")
  # Nota: si ausente_en != '' marcamos esas filas en n_ausente_col y las excluimos de vacio_sin_comillas
  cond_aus <- if (nzchar(ausente_en)) {
    sprintf("_fuente = '%s'", ausente_en)
  } else {
    "FALSE"
  }
  sql_o <- sprintf(
    paste0(
      "SELECT _anio_int AS ANIO, COUNT(*) AS n_total,\n",
      "  SUM(CASE WHEN %s THEN 1 ELSE 0 END) AS orig_ausente_col,\n",
      "  SUM(CASE WHEN NOT (%s) AND %s IS NULL THEN 1 ELSE 0 END) AS orig_vacio_sin_comillas,\n",
      "  SUM(CASE WHEN %s = '' THEN 1 ELSE 0 END) AS orig_comillas_vacias,\n",
      "  SUM(CASE WHEN %s IS NOT NULL AND %s != '' AND TRIM(%s) = '' THEN 1 ELSE 0 END) AS orig_solo_espacios,\n",
      "  SUM(CASE WHEN UPPER(TRIM(%s)) IN ('NA','N/A','NULL','NAN','.') THEN 1 ELSE 0 END) AS orig_textos_na,\n",
      "  SUM(CASE WHEN %s IS NOT NULL AND TRIM(%s) != '' AND UPPER(TRIM(%s)) NOT IN ('NA','N/A','NULL','NAN','.') THEN 1 ELSE 0 END) AS orig_llenos\n",
      "FROM v_src GROUP BY 1 ORDER BY 1"
    ),
    cond_aus, cond_aus, q, q, q, q, q, q, q, q, q
  )
  o <- DBI::dbGetQuery(con, sql_o)

  # En destino (ena_raw): ANIO es INTEGER; resto VARCHAR
  col_txt <- if (identical(col, "ANIO")) sprintf("CAST(%s AS VARCHAR)", q) else q
  sql_d <- sprintf(
    paste0(
      "SELECT ANIO, COUNT(*) AS dst_total,\n",
      "  SUM(CASE WHEN %s IS NULL THEN 1 ELSE 0 END) AS dst_null,\n",
      "  SUM(CASE WHEN %s = '' THEN 1 ELSE 0 END) AS dst_vacio,\n",
      "  SUM(CASE WHEN %s IS NOT NULL AND %s != '' AND TRIM(%s) = '' THEN 1 ELSE 0 END) AS dst_solo_espacios,\n",
      "  SUM(CASE WHEN UPPER(TRIM(%s)) IN ('NA','N/A','NULL','NAN','.') THEN 1 ELSE 0 END) AS dst_textos_na,\n",
      "  SUM(CASE WHEN %s IS NOT NULL AND TRIM(%s) != '' AND UPPER(TRIM(%s)) NOT IN ('NA','N/A','NULL','NAN','.') THEN 1 ELSE 0 END) AS dst_llenos\n",
      "FROM dst.ena_raw GROUP BY 1 ORDER BY 1"
    ),
    q, col_txt, col_txt, col_txt, col_txt, col_txt, col_txt, col_txt, col_txt
  )
  d <- DBI::dbGetQuery(con, sql_d)
  m <- merge(o, d, by = "ANIO", sort = TRUE)
  m$columna <- col
  m$ausente_en <- ausente_en
  m$check_null_match <- (m$orig_ausente_col + m$orig_vacio_sin_comillas +
                           m$orig_comillas_vacias + m$orig_solo_espacios) - m$dst_null
  m$check_textos_na_diff <- m$dst_textos_na - m$orig_textos_na
  m$check_llenos_diff <- m$dst_llenos - m$orig_llenos
  m[, c(
    "columna", "ausente_en", "ANIO", "n_total",
    "orig_ausente_col", "orig_vacio_sin_comillas", "orig_comillas_vacias",
    "orig_solo_espacios", "orig_textos_na", "orig_llenos",
    "dst_total", "dst_null", "dst_vacio", "dst_solo_espacios",
    "dst_textos_na", "dst_llenos",
    "check_null_match", "check_textos_na_diff", "check_llenos_diff"
  )]
}

perfiles_list <- lapply(seq_len(nrow(spec)), function(i) {
  perfil_columna(con, spec$nombre[i], spec$ausente_en[i])
})
tab_perfiles <- do.call(rbind, perfiles_list)
ruta_v9_01 <- file.path(dir_sal, "v9_01_perfil_nulos_vacios_79cols_anio.csv")
utils::write.csv(tab_perfiles, ruta_v9_01, row.names = FALSE)

cat(sprintf("Tiempo Punto 2A: %.2f s | Filas perfil: %d\n",
            proc.time()[["elapsed"]] - t0_2a, nrow(tab_perfiles)))
cat(sprintf(
  paste0(
    "Totales globales (79 cols x 6,091,850 filas = %.0f celdas):\n",
    "  orig_ausente_col        = %.0f\n",
    "  orig_vacio_sin_comillas = %.0f\n",
    "  orig_comillas_vacias    = %.0f\n",
    "  orig_solo_espacios      = %.0f\n",
    "  orig_textos_na          = %.0f\n",
    "  orig_llenos             = %.0f\n",
    "  dst_null                = %.0f\n",
    "  dst_vacio ('')          = %.0f\n",
    "  dst_solo_espacios       = %.0f\n",
    "  dst_textos_na           = %.0f\n",
    "  dst_llenos              = %.0f\n",
    "  Celdas con check_null_match != 0    : %d\n",
    "  Celdas con check_textos_na_diff != 0: %d\n",
    "  Celdas con check_llenos_diff != 0   : %d\n"
  ),
  sum(as.numeric(tab_perfiles$n_total)),
  sum(as.numeric(tab_perfiles$orig_ausente_col)),
  sum(as.numeric(tab_perfiles$orig_vacio_sin_comillas)),
  sum(as.numeric(tab_perfiles$orig_comillas_vacias)),
  sum(as.numeric(tab_perfiles$orig_solo_espacios)),
  sum(as.numeric(tab_perfiles$orig_textos_na)),
  sum(as.numeric(tab_perfiles$orig_llenos)),
  sum(as.numeric(tab_perfiles$dst_null)),
  sum(as.numeric(tab_perfiles$dst_vacio)),
  sum(as.numeric(tab_perfiles$dst_solo_espacios)),
  sum(as.numeric(tab_perfiles$dst_textos_na)),
  sum(as.numeric(tab_perfiles$dst_llenos)),
  sum(tab_perfiles$check_null_match != 0),
  sum(tab_perfiles$check_textos_na_diff != 0),
  sum(tab_perfiles$check_llenos_diff != 0)
))

# Reportar exactamente dónde aparecen textos tipo NA/NULL/NaN/. (si hay > 0)
con_textos_na <- tab_perfiles[tab_perfiles$orig_textos_na > 0 | tab_perfiles$dst_textos_na > 0, ]
cat(sprintf("\nCombinaciones (columna, ANIO) con textos tipo NA/NULL/NaN/.: %d\n", nrow(con_textos_na)))
if (nrow(con_textos_na) > 0L) {
  print(con_textos_na[, c("columna", "ANIO", "orig_textos_na", "dst_textos_na")], row.names = FALSE)
  # Desglose de qué texto literal apareció en cada columna
  cols_na_txt <- unique(con_textos_na$columna)
  det_na <- lapply(cols_na_txt, function(col) {
    q <- as.character(DBI::dbQuoteIdentifier(con, col))
    df <- DBI::dbGetQuery(con, sprintf(
      paste0(
        "SELECT '%s' AS columna, _anio_int AS ANIO, %s AS texto_literal, COUNT(*) AS n_filas ",
        "FROM v_src WHERE UPPER(TRIM(%s)) IN ('NA','N/A','NULL','NAN','.') ",
        "GROUP BY 2, 3 ORDER BY 2, 4 DESC"
      ), col, q, q
    ))
    df
  })
  tab_textos_na <- do.call(rbind, det_na)
  ruta_v9_02 <- file.path(dir_sal, "v9_02_detalle_textos_na_literales.csv")
  utils::write.csv(tab_textos_na, ruta_v9_02, row.names = FALSE)
  cat("\nDetalle literal de textos NA/NULL/NaN/.:\n")
  print(utils::head(tab_textos_na, 30L), row.names = FALSE, right = FALSE)
}

# ==============================================================================
# PUNTO 2B: COMPARACION VALOR POR VALOR (frecuencia exacta por columna x anio)
# ==============================================================================
cat("\n=== PUNTO 2B: COMPARACION VALOR POR VALOR (79 columnas x 10 anios) ===\n")
t0_2b <- proc.time()[["elapsed"]]

comparar_valor_a_valor <- function(con, col, ausente_en) {
  q <- as.character(DBI::dbQuoteIdentifier(con, col))
  expr_orig <- if (identical(col, "ANIO")) {
    sprintf("CAST(TRY_CAST(NULLIF(TRIM(%s), '') AS INTEGER) AS VARCHAR)", q)
  } else if (identical(col, "UA")) {
    sprintf(
      paste0(
        "CASE WHEN NULLIF(TRIM(%s), '') IS NULL THEN NULL ",
        "WHEN LTRIM(TRIM(%s), '0') = '' THEN '0' ",
        "ELSE LTRIM(TRIM(%s), '0') END"
      ), q, q, q
    )
  } else {
    sprintf("NULLIF(TRIM(%s), '')", q)
  }
  expr_dst <- if (identical(col, "ANIO")) sprintf("CAST(%s AS VARCHAR)", q) else q

  sql <- sprintf(
    paste0(
      "WITH o AS (\n",
      "  SELECT _anio_int AS ANIO, %s AS val, COUNT(*) AS n_orig\n",
      "  FROM v_src GROUP BY 1, 2\n",
      "), d AS (\n",
      "  SELECT ANIO, %s AS val, COUNT(*) AS n_dst\n",
      "  FROM dst.ena_raw GROUP BY 1, 2\n",
      "), j AS (\n",
      "  SELECT COALESCE(o.ANIO, d.ANIO) AS ANIO,\n",
      "         COALESCE(o.val, d.val) AS val,\n",
      "         (o.val IS NULL AND d.val IS NULL) AS es_null,\n",
      "         COALESCE(o.n_orig, 0) AS n_orig,\n",
      "         COALESCE(d.n_dst, 0) AS n_dst\n",
      "  FROM o FULL OUTER JOIN d\n",
      "    ON o.ANIO = d.ANIO AND o.val IS NOT DISTINCT FROM d.val\n",
      ")\n",
      "SELECT\n",
      "  COUNT(*) AS n_pares_distintos,\n",
      "  SUM(CASE WHEN n_orig != n_dst THEN 1 ELSE 0 END) AS n_diffs\n",
      "FROM j;"
    ),
    expr_orig, expr_dst
  )
  st <- DBI::dbGetQuery(con, sql)
  diffs_df <- NULL
  if (st$n_diffs[1L] > 0) {
    sql_diff <- sprintf(
      paste0(
        "WITH o AS (SELECT _anio_int AS ANIO, %s AS val, COUNT(*) AS n_orig FROM v_src GROUP BY 1, 2),\n",
        "d AS (SELECT ANIO, %s AS val, COUNT(*) AS n_dst FROM dst.ena_raw GROUP BY 1, 2)\n",
        "SELECT '%s' AS columna, COALESCE(o.ANIO, d.ANIO) AS ANIO,\n",
        "       COALESCE(o.val, d.val, '<SQL_NULL>') AS val,\n",
        "       COALESCE(o.n_orig, 0) AS n_orig, COALESCE(d.n_dst, 0) AS n_dst\n",
        "FROM o FULL OUTER JOIN d ON o.ANIO = d.ANIO AND o.val IS NOT DISTINCT FROM d.val\n",
        "WHERE COALESCE(o.n_orig, 0) != COALESCE(d.n_dst, 0)\n",
        "ORDER BY 2, 3 LIMIT 100;"
      ), expr_orig, expr_dst, col
    )
    diffs_df <- DBI::dbGetQuery(con, sql_diff)
  }
  list(
    resumen = tibble::tibble(
      columna = col,
      n_pares_anio_valor = as.numeric(st$n_pares_distintos[1L]),
      n_diferencias = as.numeric(st$n_diffs[1L])
    ),
    diffs = diffs_df
  )
}

res_v2v <- lapply(seq_len(nrow(spec)), function(i) {
  comparar_valor_a_valor(con, spec$nombre[i], spec$ausente_en[i])
})
tab_v2v <- do.call(rbind, lapply(res_v2v, `[[`, "resumen"))
diffs_v2v_list <- Filter(Negate(is.null), lapply(res_v2v, `[[`, "diffs"))
diffs_v2v <- if (length(diffs_v2v_list) > 0L) do.call(rbind, diffs_v2v_list) else tibble::tibble()

ruta_v9_03 <- file.path(dir_sal, "v9_03_comparacion_valor_a_valor_resumen.csv")
utils::write.csv(tab_v2v, ruta_v9_03, row.names = FALSE)
if (nrow(diffs_v2v) > 0L) {
  utils::write.csv(diffs_v2v, file.path(dir_sal, "v9_03_diferencias_valor_a_valor.csv"), row.names = FALSE)
}

cat(sprintf(
  "Tiempo Punto 2B: %.2f s | Columnas: %d | Total pares (ANIO, valor) distintos comparados: %.0f | Diferencias totales: %.0f\n",
  proc.time()[["elapsed"]] - t0_2b,
  nrow(tab_v2v),
  sum(tab_v2v$n_pares_anio_valor),
  sum(tab_v2v$n_diferencias)
))
if (nrow(diffs_v2v) > 0L) {
  print(as.data.frame(diffs_v2v), row.names = FALSE)
}

# ==============================================================================
# PUNTO 2C: CONFIRMACION DE COLUMNAS AUSENTES CON ENCABEZADOS REALES
# ==============================================================================
cat("\n=== PUNTO 2C: CONFIRMACION ENCABEZADOS PARA COLUMNAS ausente_en ===\n")
hdr_14 <- leer_encabezado_csv(ruta_1424)
hdr_25 <- leer_encabezado_csv(ruta_2025)
spec_aus <- spec[nzchar(spec$ausente_en), , drop = FALSE]
tab_aus <- tibble::tibble(
  columna = spec_aus$nombre,
  ausente_en = spec_aus$ausente_en,
  existe_exacto = mapply(function(c, e) c %in% (if (e == "2025") hdr_25 else hdr_14),
                         spec_aus$nombre, spec_aus$ausente_en),
  existe_ci = mapply(function(c, e) toupper(c) %in% toupper(if (e == "2025") hdr_25 else hdr_14),
                     spec_aus$nombre, spec_aus$ausente_en)
)
ruta_v9_04 <- file.path(dir_sal, "v9_04_ausente_en_encabezados.csv")
utils::write.csv(tab_aus, ruta_v9_04, row.names = FALSE)
cat(sprintf("Columnas ausente_en verificadas: %d | Presentes inesperadas: %d\n",
            nrow(tab_aus), sum(tab_aus$existe_exacto | tab_aus$existe_ci)))

# ==============================================================================
# PUNTO 2D: LAS 13 LLAVES UA FUSIONADAS — MODULOS, FILAS Y TITULARES DUPLICADOS
# ==============================================================================
cat("\n=== PUNTO 2D: AUDITORIA DETALLADA DE LAS 13 LLAVES UA FUSIONADAS ===\n")
DBI::dbExecute(con, paste0(
  "CREATE OR REPLACE TEMP TABLE tmp_ua_llaves AS\n",
  "SELECT\n",
  "  _anio_int AS ANIO,\n",
  "  COALESCE(NULLIF(TRIM(CCDD), ''), '<NA>') AS CCDD,\n",
  "  COALESCE(NULLIF(TRIM(CCPP), ''), '<NA>') AS CCPP,\n",
  "  COALESCE(NULLIF(TRIM(CCDI), ''), '<NA>') AS CCDI,\n",
  "  COALESCE(NULLIF(TRIM(CONGLOMERADO), ''), '<NA>') AS CONGLOMERADO,\n",
  "  COALESCE(NULLIF(TRIM(NSEGM), ''), '<NA>') AS NSEGM,\n",
  "  COALESCE(NULLIF(TRIM(NSELUA), ''), '<NA>') AS NSELUA,\n",
  "  COALESCE(NULLIF(TRIM(ID_PROD), ''), '<NA>') AS ID_PROD,\n",
  "  COALESCE(NULLIF(TRIM(UA), ''), '<NA>') AS ua_orig,\n",
  "  CASE WHEN NULLIF(TRIM(UA), '') IS NULL THEN '<NA>'\n",
  "       WHEN LTRIM(TRIM(UA), '0') = '' THEN '0'\n",
  "       ELSE LTRIM(TRIM(UA), '0') END AS ua_norm\n",
  "FROM v_src\n",
  "GROUP BY 1,2,3,4,5,6,7,8,9,10;"
))

DBI::dbExecute(con, paste0(
  "CREATE OR REPLACE TEMP TABLE tmp_13_fusiones AS\n",
  "SELECT ANIO, CCDD, CCPP, CCDI, CONGLOMERADO, NSEGM, NSELUA, ID_PROD, ua_norm,\n",
  "       COUNT(*) AS n_variantes_ua,\n",
  "       STRING_AGG(ua_orig, ' | ' ORDER BY ua_orig) AS variantes_ua\n",
  "FROM tmp_ua_llaves\n",
  "GROUP BY 1,2,3,4,5,6,7,8,9\n",
  "HAVING COUNT(*) >= 2\n",
  "ORDER BY 1,2,3,4,5,7,9;"
))

fus_13 <- DBI::dbGetQuery(con, "SELECT * FROM tmp_13_fusiones")
cat(sprintf("Total llaves fusionadas encontradas: %d\n", nrow(fus_13)))

# Extraer todas las filas de esas 13 llaves y clasificar módulo + titulares + duplicados exactos
cols_no_ua <- setdiff(spec$nombre, "UA")
cols_hash <- paste(
  vapply(cols_no_ua, function(c) {
    sprintf("COALESCE(NULLIF(TRIM(CAST(s.%s AS VARCHAR)), ''), '<N>')",
            as.character(DBI::dbQuoteIdentifier(con, c)))
  }, character(1L)),
  collapse = " || '|' || "
)

sql_det_fus <- sprintf(paste0(
  "WITH filas AS (\n",
  "  SELECT f.ANIO, f.CCDD, f.CCPP, f.CCDI, f.CONGLOMERADO, f.NSELUA, f.ua_norm,\n",
  "         COALESCE(NULLIF(TRIM(s.UA), ''), '<NA>') AS ua_orig,\n",
  "         NULLIF(TRIM(s.MODULO_ORIGEN), '') AS mod_orig,\n",
  "         CASE\n",
  "           WHEN NULLIF(TRIM(s.MODULO_ORIGEN), '') IS NOT NULL THEN NULLIF(TRIM(s.MODULO_ORIGEN), '')\n",
  "           WHEN NULLIF(TRIM(s.P204_TIPO), '') IS NOT NULL THEN 'CAP200AB'\n",
  "           WHEN NULLIF(TRIM(s.P234_COD), '') IS NOT NULL OR NULLIF(TRIM(s.P236), '') IS NOT NULL THEN 'CAP200E'\n",
  "           WHEN NULLIF(TRIM(s.P1102), '') IS NOT NULL THEN 'CAP1100'\n",
  "           WHEN NULLIF(TRIM(s.P1201), '') IS NOT NULL OR NULLIF(TRIM(s.P1202_ENT), '') IS NOT NULL OR NULLIF(TRIM(s.P1206_SUP_1), '') IS NOT NULL THEN 'CAP1200'\n",
  "           WHEN NULLIF(TRIM(s.P104_SUP_ha), '') IS NOT NULL OR NULLIF(TRIM(s.P104_SUP_1), '') IS NOT NULL OR NULLIF(TRIM(s.P103), '') IS NOT NULL OR NULLIF(TRIM(s.P110_1), '') IS NOT NULL THEN 'CAP100'\n",
  "           WHEN NULLIF(TRIM(s.P301A_3), '') IS NOT NULL OR NULLIF(TRIM(s.P701), '') IS NOT NULL OR NULLIF(TRIM(s.P801), '') IS NOT NULL OR NULLIF(TRIM(s.P901), '') IS NOT NULL OR NULLIF(TRIM(s.P1001A_TOTAL), '') IS NOT NULL THEN 'CAP300_1000'\n",
  "           ELSE 'OTRO_MODULO'\n",
  "         END AS modulo_inferido,\n",
  "         CASE WHEN NULLIF(TRIM(s.P1102), '') = '1' THEN 1 ELSE 0 END AS es_titular,\n",
  "         NULLIF(TRIM(s.RESFIN), '') AS RESFIN,\n",
  "         NULLIF(TRIM(s.CODIGO), '') AS CODIGO,\n",
  "         MD5(%s) AS firma_fila_sin_ua\n",
  "  FROM v_src s\n",
  "  INNER JOIN tmp_13_fusiones f\n",
  "    ON s._anio_int = f.ANIO\n",
  "   AND COALESCE(NULLIF(TRIM(s.CCDD), ''), '<NA>') = f.CCDD\n",
  "   AND COALESCE(NULLIF(TRIM(s.CCPP), ''), '<NA>') = f.CCPP\n",
  "   AND COALESCE(NULLIF(TRIM(s.CCDI), ''), '<NA>') = f.CCDI\n",
  "   AND COALESCE(NULLIF(TRIM(s.CONGLOMERADO), ''), '<NA>') = f.CONGLOMERADO\n",
  "   AND COALESCE(NULLIF(TRIM(s.NSEGM), ''), '<NA>') = f.NSEGM\n",
  "   AND COALESCE(NULLIF(TRIM(s.NSELUA), ''), '<NA>') = f.NSELUA\n",
  "   AND COALESCE(NULLIF(TRIM(s.ID_PROD), ''), '<NA>') = f.ID_PROD\n",
  "   AND (CASE WHEN NULLIF(TRIM(s.UA), '') IS NULL THEN '<NA>'\n",
  "             WHEN LTRIM(TRIM(s.UA), '0') = '' THEN '0'\n",
  "             ELSE LTRIM(TRIM(s.UA), '0') END) = f.ua_norm\n",
  ")\n",
  "SELECT ANIO, CCDD, CCPP, CCDI, CONGLOMERADO, NSELUA, ua_norm, ua_orig,\n",
  "       modulo_inferido, COUNT(*) AS n_filas,\n",
  "       SUM(es_titular) AS n_titulares,\n",
  "       COUNT(*) - COUNT(DISTINCT firma_fila_sin_ua) AS dup_internos_misma_var\n",
  "FROM filas\n",
  "GROUP BY 1,2,3,4,5,6,7,8,9\n",
  "ORDER BY 1,2,3,4,5,6,7,8,9;"
), cols_hash)
det_fus_mod <- DBI::dbGetQuery(con, sql_det_fus)

# Resumen por llave fusionada: titulares totales, módulos repetidos entre variantes, filas duplicadas entre variantes
sql_res_fus <- sprintf(paste0(
  "WITH filas AS (\n",
  "  SELECT f.ANIO, f.CCDD, f.CCPP, f.CCDI, f.CONGLOMERADO, f.NSELUA, f.ua_norm,\n",
  "         COALESCE(NULLIF(TRIM(s.UA), ''), '<NA>') AS ua_orig,\n",
  "         CASE\n",
  "           WHEN NULLIF(TRIM(s.P204_TIPO), '') IS NOT NULL THEN 'CAP200AB'\n",
  "           WHEN NULLIF(TRIM(s.P234_COD), '') IS NOT NULL OR NULLIF(TRIM(s.P236), '') IS NOT NULL THEN 'CAP200E'\n",
  "           WHEN NULLIF(TRIM(s.P1102), '') IS NOT NULL THEN 'CAP1100'\n",
  "           WHEN NULLIF(TRIM(s.P1201), '') IS NOT NULL OR NULLIF(TRIM(s.P1202_ENT), '') IS NOT NULL OR NULLIF(TRIM(s.P1206_SUP_1), '') IS NOT NULL THEN 'CAP1200'\n",
  "           WHEN NULLIF(TRIM(s.P104_SUP_ha), '') IS NOT NULL OR NULLIF(TRIM(s.P104_SUP_1), '') IS NOT NULL OR NULLIF(TRIM(s.P103), '') IS NOT NULL OR NULLIF(TRIM(s.P110_1), '') IS NOT NULL THEN 'CAP100'\n",
  "           WHEN NULLIF(TRIM(s.P301A_3), '') IS NOT NULL OR NULLIF(TRIM(s.P701), '') IS NOT NULL OR NULLIF(TRIM(s.P801), '') IS NOT NULL OR NULLIF(TRIM(s.P901), '') IS NOT NULL OR NULLIF(TRIM(s.P1001A_TOTAL), '') IS NOT NULL THEN 'CAP300_1000'\n",
  "           ELSE 'OTRO_MODULO'\n",
  "         END AS modulo_inferido,\n",
  "         CASE WHEN NULLIF(TRIM(s.P1102), '') = '1' THEN 1 ELSE 0 END AS es_titular,\n",
  "         MD5(%s) AS firma_fila_sin_ua\n",
  "  FROM v_src s\n",
  "  INNER JOIN tmp_13_fusiones f\n",
  "    ON s._anio_int = f.ANIO\n",
  "   AND COALESCE(NULLIF(TRIM(s.CCDD), ''), '<NA>') = f.CCDD\n",
  "   AND COALESCE(NULLIF(TRIM(s.CCPP), ''), '<NA>') = f.CCPP\n",
  "   AND COALESCE(NULLIF(TRIM(s.CCDI), ''), '<NA>') = f.CCDI\n",
  "   AND COALESCE(NULLIF(TRIM(s.CONGLOMERADO), ''), '<NA>') = f.CONGLOMERADO\n",
  "   AND COALESCE(NULLIF(TRIM(s.NSEGM), ''), '<NA>') = f.NSEGM\n",
  "   AND COALESCE(NULLIF(TRIM(s.NSELUA), ''), '<NA>') = f.NSELUA\n",
  "   AND COALESCE(NULLIF(TRIM(s.ID_PROD), ''), '<NA>') = f.ID_PROD\n",
  "   AND (CASE WHEN NULLIF(TRIM(s.UA), '') IS NULL THEN '<NA>'\n",
  "             WHEN LTRIM(TRIM(s.UA), '0') = '' THEN '0'\n",
  "             ELSE LTRIM(TRIM(s.UA), '0') END) = f.ua_norm\n",
  "), dup_cross AS (\n",
  "  SELECT ANIO, CCDD, CCPP, CCDI, CONGLOMERADO, NSELUA, ua_norm, firma_fila_sin_ua\n",
  "  FROM filas GROUP BY 1,2,3,4,5,6,7,8 HAVING COUNT(DISTINCT ua_orig) >= 2\n",
  "), mod_cross AS (\n",
  "  SELECT ANIO, CCDD, CCPP, CCDI, CONGLOMERADO, NSELUA, ua_norm, modulo_inferido\n",
  "  FROM filas GROUP BY 1,2,3,4,5,6,7,8 HAVING COUNT(DISTINCT ua_orig) >= 2\n",
  ")\n",
  "SELECT f.ANIO, f.CCDD, f.CCPP, f.CCDI, f.CONGLOMERADO, f.NSELUA, f.ua_norm,\n",
  "       STRING_AGG(DISTINCT f.ua_orig, ' | ' ORDER BY f.ua_orig) AS variantes_ua,\n",
  "       COUNT(*) AS total_filas,\n",
  "       SUM(f.es_titular) AS total_titulares,\n",
  "       COUNT(*) - COUNT(DISTINCT f.firma_fila_sin_ua) AS filas_duplicadas_exactas,\n",
  "       (SELECT COUNT(*) FROM dup_cross dc WHERE dc.ANIO=f.ANIO AND dc.CCDD=f.CCDD AND dc.CCPP=f.CCPP AND dc.CCDI=f.CCDI AND dc.CONGLOMERADO=f.CONGLOMERADO AND dc.NSELUA=f.NSELUA AND dc.ua_norm=f.ua_norm) AS firmas_dup_entre_variantes,\n",
  "       (SELECT COALESCE(STRING_AGG(mc.modulo_inferido, ',' ORDER BY mc.modulo_inferido), 'NINGUNO') FROM mod_cross mc WHERE mc.ANIO=f.ANIO AND mc.CCDD=f.CCDD AND mc.CCPP=f.CCPP AND mc.CCDI=f.CCDI AND mc.CONGLOMERADO=f.CONGLOMERADO AND mc.NSELUA=f.NSELUA AND mc.ua_norm=f.ua_norm) AS modulos_en_ambas_variantes\n",
  "FROM filas f\n",
  "GROUP BY 1,2,3,4,5,6,7\n",
  "ORDER BY 1,2,3,4,5,6,7;"
), cols_hash)
res_fus_13 <- DBI::dbGetQuery(con, sql_res_fus)

ruta_v9_05 <- file.path(dir_sal, "v9_05_13_llaves_fusionadas_resumen.csv")
ruta_v9_06 <- file.path(dir_sal, "v9_06_13_llaves_fusionadas_por_modulo.csv")
utils::write.csv(res_fus_13, ruta_v9_05, row.names = FALSE)
utils::write.csv(det_fus_mod, ruta_v9_06, row.names = FALSE)

cat("\nResumen de las 13 llaves fusionadas:\n")
print(res_fus_13, row.names = FALSE, right = FALSE)
cat("\nDesglose por variante y módulo inferido:\n")
print(det_fus_mod, row.names = FALSE, right = FALSE)

cat(sprintf("\n=== AUDITORIA 4.2-E COMPLETADA EN %.2f s ===\n", proc.time()[["elapsed"]] - t_inicio))
