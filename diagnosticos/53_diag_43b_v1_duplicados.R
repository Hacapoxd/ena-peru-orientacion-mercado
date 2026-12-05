# Paso 4.3-B — Fase 1, Verificación V1 (R4: filas-cultivo duplicadas exactas en ena_raw y CSV crudos)
# SOLO LECTURA: DuckDB ena_v2.duckdb (read_only = TRUE, memory_limit = '3GB') + CSV crudos data/raw/
# Salidas: diagnosticos/salidas/v11_43b_v1_*.csv | Temporales: diagnosticos/cache/v11_*

source("diagnosticos/48_diag_43a_utils.R")

es_archivo_gzip_local <- function(ruta) {
  con_bin <- file(ruta, open = "rb")
  on.exit(close(con_bin), add = TRUE)
  cab <- readBin(con_bin, what = "raw", n = 2L)
  length(cab) == 2L && identical(as.integer(cab), c(0x1fL, 0x8bL))
}

leer_spec_ausentes <- function(raiz) {
  doc <- yaml::read_yaml(file.path(raiz, "config", "columnas_ingesta.yml"))
  tibble::tibble(
    nombre = vapply(doc$columnas, function(x) x$nombre, character(1L)),
    ausente_en = vapply(doc$columnas, function(x) x$ausente_en, character(1L))
  )
}

guardar_v11 <- function(df, nombre) {
  ruta <- file.path(obtener_raiz_proyecto(), "diagnosticos", "salidas", sprintf("v11_43b_%s.csv", nombre))
  utils::write.csv(df, ruta, row.names = FALSE, na = "")
  cat(sprintf("[OK] %s (%d filas x %d cols)\n", basename(ruta), nrow(df), ncol(df)))
  invisible(ruta)
}

construir_expr_hash_79 <- function(con, cols_79, spec_ausente = character(0)) {
  partes <- vapply(cols_79, function(col) {
    if (col %in% spec_ausente) {
      return("'<NULL>'")
    }
    qc <- q_id(con, col)
    if (identical(col, "ANIO")) {
      return(sprintf("COALESCE(CAST(TRY_CAST(NULLIF(TRIM(%s), '') AS INTEGER) AS VARCHAR), '<NULL>')", qc))
    }
    if (identical(col, "UA")) {
      expr_ua <- sprintf(
        "CASE WHEN NULLIF(TRIM(%s), '') IS NULL THEN NULL WHEN LTRIM(TRIM(%s), '0') = '' THEN '0' ELSE LTRIM(TRIM(%s), '0') END",
        qc, qc, qc
      )
      return(sprintf("COALESCE(%s, '<NULL>')", expr_ua))
    }
    sprintf("COALESCE(NULLIF(TRIM(%s), ''), '<NULL>')", qc)
  }, character(1L))
  sprintf("md5(%s)", paste(partes, collapse = " || '|' || "))
}

construir_expr_hash_79_ena_raw <- function(con, cols_79) {
  partes <- vapply(cols_79, function(col) {
    sprintf("COALESCE(CAST(%s AS VARCHAR), '<NULL>')", q_id(con, col))
  }, character(1L))
  sprintf("md5(%s)", paste(partes, collapse = " || '|' || "))
}

extraer_duplicados_ena_raw <- function(con, cols_79, ruta_pq_hashes) {
  hash_sql <- construir_expr_hash_79_ena_raw(con, cols_79)
  # Universo F1-F5 (DEC v1.1.2 §2.1: F4 exige P208 y P212 no nulos en 2015-2024 y MODULO_ORIGEN='CAP200AB' en 2025)
  pred_f4_v112 <- sprintf(
    paste0(
      "(%s IN (1, 2, 3)) AND (",
      "(ANIO = 2025 AND MODULO_ORIGEN = 'CAP200AB') OR ",
      "(ANIO BETWEEN 2015 AND 2024 AND P208 IS NOT NULL AND P212 IS NOT NULL)",
      ")"
    ),
    sql_int("P204_TIPO")
  )
  sql_resumen <- sprintf(
    paste0(
      "WITH base AS (",
      "  SELECT ANIO, %s AS hash_79 FROM ena_raw WHERE %s AND %s AND %s",
      "), grp AS (",
      "  SELECT ANIO, hash_79, COUNT(*) AS n_ena FROM base GROUP BY 1, 2",
      ") ",
      "SELECT ANIO, ",
      "  SUM(n_ena) AS n_filas_f1f5, ",
      "  COUNT(*) AS n_distintas_79cols, ",
      "  SUM(n_ena) - COUNT(*) AS n_sobrantes_79cols, ",
      "  SUM(CASE WHEN n_ena > 1 THEN 1 ELSE 0 END) AS n_grupos_dup, ",
      "  SUM(CASE WHEN n_ena > 1 THEN n_ena ELSE 0 END) AS n_filas_en_grupos_dup ",
      "FROM grp GROUP BY ANIO ORDER BY ANIO"
    ),
    hash_sql, sql_f2_f3(), pred_f4_v112, sql_f5()
  )
  res_anio <- DBI::dbGetQuery(con, sql_resumen)

  # Exportar los grupos duplicados (ANIO, hash_79, n_ena) a cache Parquet
  sql_copy <- sprintf(
    paste0(
      "COPY (",
      "  SELECT ANIO, %s AS hash_79, COUNT(*) AS n_ena ",
      "  FROM ena_raw WHERE %s AND %s AND %s ",
      "  GROUP BY 1, 2 HAVING COUNT(*) > 1",
      ") TO '%s' (FORMAT PARQUET, COMPRESSION ZSTD)"
    ),
    hash_sql, sql_f2_f3(), pred_f4_v112, sql_f5(), escapar_sql(ruta_pq_hashes)
  )
  DBI::dbExecute(con, sql_copy)
  res_anio
}

extraer_filas_crudas_duplicadas <- function(ruta_csv, etiqueta, cols_79, spec_cols,
                                            ruta_pq_hashes, ruta_pq_out, dir_cache) {
  con_m <- DBI::dbConnect(duckdb::duckdb(shared_home = FALSE), dbdir = ":memory:")
  on.exit(DBI::dbDisconnect(con_m, shutdown = TRUE), add = TRUE)
  DBI::dbExecute(con_m, "SET memory_limit = '3GB'")
  DBI::dbExecute(con_m, "SET threads = 2")
  DBI::dbExecute(con_m, sprintf("SET temp_directory = '%s'", escapar_sql(dir_cache)))
  DBI::dbExecute(con_m, "SET preserve_insertion_order = false")

  ausentes <- spec_cols$nombre[spec_cols$ausente_en == etiqueta]
  hash_csv <- construir_expr_hash_79(con_m, cols_79, spec_ausente = ausentes)
  comp_arg <- if (es_archivo_gzip_local(ruta_csv)) ", compression = 'gzip'" else ""
  pred_mod <- if (identical(etiqueta, "2025")) {
    "NULLIF(TRIM(\"MODULO_ORIGEN\"), '') = 'CAP200AB'"
  } else {
    "NULLIF(TRIM(\"P208\"), '') IS NOT NULL AND NULLIF(TRIM(\"P212\"), '') IS NOT NULL"
  }
  pred_anio <- if (identical(etiqueta, "2025")) {
    "TRY_CAST(NULLIF(TRIM(\"ANIO\"), '') AS INTEGER) = 2025"
  } else {
    "TRY_CAST(NULLIF(TRIM(\"ANIO\"), '') AS INTEGER) IN (2015,2016,2017,2018,2019,2021,2022,2023,2024)"
  }

  sql_extract <- sprintf(
    paste0(
      "COPY (",
      "  WITH h AS (SELECT ANIO AS h_anio, hash_79, n_ena FROM read_parquet('%s')), ",
      "  raw_f AS (",
      "    SELECT *, ",
      "      TRY_CAST(NULLIF(TRIM(\"ANIO\"), '') AS INTEGER) AS _anio_int, ",
      "      %s AS _hash_79 ",
      "    FROM read_csv('%s', delim = ',', quote = '\"', escape = '\"', header = true, all_varchar = true%s) ",
      "    WHERE %s ",
      "      AND TRY_CAST(ROUND(TRY_CAST(NULLIF(TRIM(\"RESFIN\"), '') AS DOUBLE)) AS BIGINT) = 1 ",
      "      AND TRY_CAST(ROUND(TRY_CAST(NULLIF(TRIM(\"CODIGO\"), '') AS DOUBLE)) AS BIGINT) = 1 ",
      "      AND TRY_CAST(ROUND(TRY_CAST(NULLIF(TRIM(\"P204_TIPO\"), '') AS DOUBLE)) AS BIGINT) IN (1, 2, 3) ",
      "      AND %s ",
      "      AND (NULLIF(TRIM(\"P220_1_CANT_1\"), '') IS NOT NULL OR NULLIF(TRIM(\"P220_1_CANT_2\"), '') IS NOT NULL OR NULLIF(TRIM(\"P220_1_VAL\"), '') IS NOT NULL)",
      "  ) ",
      "  SELECT r.*, h.n_ena ",
      "  FROM raw_f r ",
      "  INNER JOIN h ON r._anio_int = h.h_anio AND r._hash_79 = h.hash_79",
      ") TO '%s' (FORMAT PARQUET, COMPRESSION ZSTD)"
    ),
    escapar_sql(ruta_pq_hashes),
    hash_csv,
    escapar_sql(ruta_csv),
    comp_arg,
    pred_anio,
    pred_mod,
    escapar_sql(ruta_pq_out)
  )
  DBI::dbExecute(con_m, sql_extract)
  invisible(ruta_pq_out)
}

analizar_parquet_duplicados <- function(ruta_pq, etiqueta) {
  con_m <- DBI::dbConnect(duckdb::duckdb(shared_home = FALSE), dbdir = ":memory:")
  on.exit(DBI::dbDisconnect(con_m, shutdown = TRUE), add = TRUE)
  DBI::dbExecute(con_m, "SET memory_limit = '3GB'")
  DBI::dbExecute(con_m, "SET threads = 2")

  df <- DBI::dbGetQuery(con_m, sprintf("SELECT * FROM read_parquet('%s')", escapar_sql(ruta_pq)))
  meta_cols <- c("_anio_int", "_hash_79", "n_ena")
  raw_cols <- setdiff(names(df), meta_cols)
  cat(sprintf("[%s] Filas crudas recuperadas: %d | Columnas crudas: %d\n", etiqueta, nrow(df), length(raw_cols)))

  # Normalizar vacios/espacios a "" para comparar sin ruido de espacios (y conservar raw)
  # Construimos grupos por (_anio_int, _hash_79)
  claves <- paste(df[["_anio_int"]], df[["_hash_79"]], sep = "|")
  idx_por_grp <- split(seq_len(nrow(df)), claves)

  # Evaluar diferencias por grupo en todas las columnas crudas (normalizando NULL/""/espacios y UA)
  # Primero, detectar columnas que tienen >1 valor no-constante globalmente para acelerar
  mat_norm <- lapply(raw_cols, function(col) {
    v <- df[[col]]
    v <- ifelse(is.na(v), "", trimws(v))
    if (identical(col, "UA")) {
      v <- ifelse(v == "", "", sub("^0+(?=[0-9])", "", v, perl = TRUE))
    }
    v
  })
  names(mat_norm) <- raw_cols

  # Filtrar columnas con al menos 2 valores distintos en el dataset recuperado
  cols_activas <- raw_cols[vapply(mat_norm, function(v) length(unique(v)) > 1L, logical(1L))]
  cat(sprintf("[%s] Columnas crudas con variabilidad entre filas recuperadas: %d\n", etiqueta, length(cols_activas)))

  n_grps <- length(idx_por_grp)
  grp_anio <- integer(n_grps)
  grp_hash <- character(n_grps)
  grp_n_ena <- integer(n_grps)
  grp_n_raw <- integer(n_grps)
  grp_n_cols_dif <- integer(n_grps)
  grp_cols_dif <- character(n_grps)
  col_freq <- stats::setNames(integer(length(cols_activas)), cols_activas)
  ejemplos <- list()

  for (g in seq_len(n_grps)) {
    idxs <- idx_por_grp[[g]]
    grp_anio[g] <- df[["_anio_int"]][idxs[1L]]
    grp_hash[g] <- df[["_hash_79"]][idxs[1L]]
    grp_n_ena[g] <- as.integer(df[["n_ena"]][idxs[1L]])
    grp_n_raw[g] <- length(idxs)

    difs <- character(0)
    for (col in cols_activas) {
      vals <- mat_norm[[col]][idxs]
      if (any(vals != vals[1L])) {
        difs <- c(difs, col)
        col_freq[[col]] <- col_freq[[col]] + 1L
      }
    }
    grp_n_cols_dif[g] <- length(difs)
    grp_cols_dif[g] <- paste(difs, collapse = ";")

    if (length(ejemplos) < 15L && length(difs) > 0L) {
      c_show <- utils::head(difs, 5L)
      det <- vapply(c_show, function(cc) {
        paste0(cc, "=[", paste(unique(mat_norm[[cc]][idxs]), collapse = " vs "), "]")
      }, character(1L))
      ejemplos[[length(ejemplos) + 1L]] <- tibble::tibble(
        fuente = etiqueta,
        ANIO = grp_anio[g],
        CCDD = mat_norm[["CCDD"]][idxs[1L]],
        UA = mat_norm[["UA"]][idxs[1L]],
        P204_COD = mat_norm[["P204_COD"]][idxs[1L]],
        P204_NOM = mat_norm[["P204_NOM"]][idxs[1L]],
        n_filas_grupo = grp_n_raw[g],
        n_cols_difieren = length(difs),
        cols_ejemplo = paste(det, collapse = " | ")
      )
    }
  }

  grp_df <- tibble::tibble(
    fuente = etiqueta,
    ANIO = grp_anio,
    hash_79 = grp_hash,
    n_ena = grp_n_ena,
    n_raw = grp_n_raw,
    coincide_n = grp_n_ena == grp_n_raw,
    n_cols_difieren = grp_n_cols_dif,
    identico_en_crudo = grp_n_cols_dif == 0L,
    cols_difieren = grp_cols_dif
  )

  col_freq_df <- tibble::tibble(
    fuente = etiqueta,
    columna_cruda = names(col_freq)[col_freq > 0L],
    n_grupos_donde_difiere = as.integer(col_freq[col_freq > 0L])
  )
  col_freq_df <- col_freq_df[order(-col_freq_df$n_grupos_donde_difiere), , drop = FALSE]
  ej_df <- if (length(ejemplos) > 0L) do.call(rbind, ejemplos) else tibble::tibble()

  list(grupos = grp_df, cols_freq = col_freq_df, ejemplos = ej_df)
}

# --- Ejecucion principal V1 --------------------------------------------------
t0 <- proc.time()[["elapsed"]]
raiz <- obtener_raiz_proyecto()
cfg <- yaml::read_yaml(file.path(raiz, "config", "config.yml"))
spec_cols <- leer_spec_ausentes(raiz)
dir_cache <- file.path(raiz, "diagnosticos", "cache")
dir.create(dir_cache, recursive = TRUE, showWarnings = FALSE)

ruta_pq_hashes <- file.path(dir_cache, "v11_v1_hashes_dup_ena_raw.parquet")
ruta_pq_1424 <- file.path(dir_cache, "v11_v1_raw_dup_1424.parquet")
ruta_pq_2025 <- file.path(dir_cache, "v11_v1_raw_dup_2025.parquet")

cat("=== V1(a): DUPLICADOS EXACTOS EN ena_raw (79 COLUMNAS) ===\n")
con <- abrir_ena_raw()
cols_79 <- DBI::dbListFields(con, "ena_raw")
res_v1a <- extraer_duplicados_ena_raw(con, cols_79, ruta_pq_hashes)
cerrar_ena_raw(con)

guardar_v11(res_v1a, "v1_duplicados_ena_raw_por_anio")
print(res_v1a, row.names = FALSE)
cat(sprintf(
  "TOTAL ena_raw: filas_f1f5=%d | distintas=%d | sobrantes=%d | grupos_dup=%d | filas_en_grupos_dup=%d\n",
  sum(res_v1a$n_filas_f1f5), sum(res_v1a$n_distintas_79cols),
  sum(res_v1a$n_sobrantes_79cols), sum(res_v1a$n_grupos_dup), sum(res_v1a$n_filas_en_grupos_dup)
))

cat("\n=== V1(b): RECUPERACION DE FILAS CRUDAS EN data/raw (TODAS LAS COLUMNAS) ===\n")
t1 <- proc.time()[["elapsed"]]
extraer_filas_crudas_duplicadas(
  file.path(raiz, cfg$rutas$csv_crudos$ena_2014_2024), "2014_2024",
  cols_79, spec_cols, ruta_pq_hashes, ruta_pq_1424, dir_cache
)
cat(sprintf("Extraido ENA_2014_2024.csv en %.1f s\n", proc.time()[["elapsed"]] - t1))

t2 <- proc.time()[["elapsed"]]
extraer_filas_crudas_duplicadas(
  file.path(raiz, cfg$rutas$csv_crudos$ena_2025), "2025",
  cols_79, spec_cols, ruta_pq_hashes, ruta_pq_2025, dir_cache
)
cat(sprintf("Extraido ENA_2025_consolidado.csv en %.1f s\n", proc.time()[["elapsed"]] - t2))

cat("\n=== V1(c): COMPARACION COLUMNA A COLUMNA EN CSV CRUDOS ===\n")
a_1424 <- analizar_parquet_duplicados(ruta_pq_1424, "2014_2024")
a_2025 <- analizar_parquet_duplicados(ruta_pq_2025, "2025")

grupos_all <- rbind(a_1424$grupos, a_2025$grupos)
cols_freq_all <- rbind(a_1424$cols_freq, a_2025$cols_freq)
ejemplos_all <- rbind(a_1424$ejemplos, a_2025$ejemplos)

# Resumen anual final de V1
anios_ord <- sort(unique(res_v1a$ANIO))
res_v1c <- do.call(rbind, lapply(anios_ord, function(a) {
  sub_g <- grupos_all[grupos_all$ANIO == a, , drop = FALSE]
  sub_e <- res_v1a[res_v1a$ANIO == a, , drop = FALSE]
  tibble::tibble(
    ANIO = a,
    grupos_ena_raw = sub_e$n_grupos_dup,
    grupos_en_crudo = nrow(sub_g),
    filas_en_grupos_ena = sub_e$n_filas_en_grupos_dup,
    filas_en_grupos_crudo = sum(sub_g$n_raw),
    sobrantes_ena = sub_e$n_sobrantes_79cols,
    grupos_conteo_difiere = sum(!sub_g$coincide_n),
    grupos_identicos_todas_cols_crudas = sum(sub_g$identico_en_crudo),
    grupos_difieren_en_crudo = sum(!sub_g$identico_en_crudo)
  )
}))

guardar_v11(res_v1c, "v1_resumen_crudo_por_anio")
guardar_v11(cols_freq_all, "v1_columnas_que_difieren_freq")
guardar_v11(utils::head(ejemplos_all, 20L), "v1_ejemplos_grupos_difieren")

identicos_df <- grupos_all[grupos_all$identico_en_crudo | !grupos_all$coincide_n, , drop = FALSE]
guardar_v11(identicos_df, "v1_grupos_identicos_o_desajuste")

print(res_v1c, row.names = FALSE)
cat("\nTop 15 columnas crudas que diferencian grupos duplicados:\n")
print(utils::head(cols_freq_all[order(-cols_freq_all$n_grupos_donde_difiere), ], 15L), row.names = FALSE)

# Evaluacion PARADA V1
p_cifra <- sum(res_v1a$n_sobrantes_79cols) != 10632L
p_conteo <- (sum(res_v1c$filas_en_grupos_ena) != sum(res_v1c$filas_en_grupos_crudo)) ||
  (sum(res_v1c$grupos_ena_raw) != sum(res_v1c$grupos_en_crudo)) ||
  (sum(res_v1c$grupos_conteo_difiere) > 0L)
p_identicos <- sum(res_v1c$grupos_identicos_todas_cols_crudas) > 0L

cat(sprintf(
  "\n=== EVALUACION PARADA V1 ===\n- Cifra 10,632 reproducida: %s (obtenido=%d)\n- Conteo filas crudas == ena_raw: %s (ena=%d, crudo=%d, grps_desajuste=%d)\n- Grupos identicos en TODAS las columnas crudas: %d\n- VEREDICTO V1: %s\n",
  !p_cifra, sum(res_v1a$n_sobrantes_79cols),
  !p_conteo, sum(res_v1c$filas_en_grupos_ena), sum(res_v1c$filas_en_grupos_crudo), sum(res_v1c$grupos_conteo_difiere),
  sum(res_v1c$grupos_identicos_todas_cols_crudas),
  if (p_cifra || p_conteo || p_identicos) "PARADA" else "PASA"
))
cat(sprintf("Completado 53_diag_43b_v1 en %.1f s\n", proc.time()[["elapsed"]] - t0))
