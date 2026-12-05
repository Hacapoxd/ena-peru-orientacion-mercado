# Paso 4.3-B2 — Parte A (A1 y A2): SOLO LECTURA
# A1: Repetir V1(b,c) para 2025 excluyendo ID_REGISTRO_ENA2025 y FILA_ORIGEN;
#     demostrar como se generan; revisar otras columnas tecnicas en 2025 y 2014-2024.
# A2: Auditar las 333 filas con CODIGO nulo de 2018 en ena_raw.
# Salidas: diagnosticos/salidas/v12_43b2_a1_*.csv y v12_43b2_a2_*.csv

source("diagnosticos/48_diag_43a_utils.R")

guardar_v12 <- function(df, nombre) {
  ruta <- file.path(
    obtener_raiz_proyecto(), "diagnosticos", "salidas",
    sprintf("v12_43b2_%s.csv", nombre)
  )
  utils::write.csv(df, ruta, row.names = FALSE, na = "")
  cat(sprintf("[OK] %s (%d filas x %d cols)\n", basename(ruta), nrow(df), ncol(df)))
  invisible(ruta)
}

abrir_memoria_3gb <- function(dir_cache) {
  con_m <- DBI::dbConnect(duckdb::duckdb(shared_home = FALSE), dbdir = ":memory:")
  DBI::dbExecute(con_m, "SET memory_limit = '3GB'")
  DBI::dbExecute(con_m, "SET threads = 2")
  DBI::dbExecute(con_m, sprintf("SET temp_directory = '%s'", escapar_sql(dir_cache)))
  DBI::dbExecute(con_m, "SET preserve_insertion_order = false")
  con_m
}

detectar_cols_tecnicas <- function(cols, fuente) {
  patron <- paste0(
    "(^ID_REG|^FILA_|_ORIGEN$|^ARCHIVO|^FILE|^ROW_|^INDEX|^IDX|^SEQ|",
    "^ORDEN_FILA|^HASH|^UUID|^TIMESTAMP|^FECHA_CARGA|^CONSOL|^UNNAMED|^V[0-9]+$|^X[0-9]*$|_ID_REG)"
  )
  hits <- cols[grepl(patron, cols, ignore.case = TRUE)]
  # Tambien revisar columnas que no empiezan por P[0-9] ni son llaves/diseno INEI estandar
  estandar <- c(
    "ANIO", "CCDD", "CCPP", "CCDI", "NOMBREDD", "NOMBREPP", "NOMBREDI",
    "CONGLOMERADO", "NSEGM", "NSELUA", "ID_PROD", "UA", "RESFIN", "CODIGO",
    "REGION", "ESTRATO", "FACTOR", "FACTOR_PRODUCTOR", "DOMINIO", "AREA",
    "TIPOPROD", "PANEL", "MES", "TRIMESTRE", "PERIODO", "CCPP_COD", "CCDI_COD"
  )
  no_p <- cols[!grepl("^(P[0-9]|C[0-9]|O[0-9]|I[0-9]|S[0-9]|T[0-9]|E[0-9]|F[0-9]|M[0-9]|N[0-9]|D[0-9])", cols)]
  extra <- setdiff(no_p, estandar)
  todas <- sort(unique(c(hits, extra)))
  tibble::tibble(
    fuente = fuente,
    columna = todas,
    match_patron_tecnico = todas %in% hits,
    no_prefijo_cuestionario = todas %in% extra
  )
}

verificar_generacion_2025 <- function(con_m, ruta_csv_2025) {
  cat("\n=== A1-1: EVIDENCIA EN DATOS DE ID_REGISTRO_ENA2025 Y FILA_ORIGEN (CSV 2025) ===\n")
  r_esc <- escapar_sql(ruta_csv_2025)

  # 1) Propiedades globales de ID_REGISTRO_ENA2025 y FILA_ORIGEN en todo el CSV 2025
  sql_glob <- sprintf(
    paste0(
      "WITH raw_ord AS (",
      "  SELECT ",
      "    ROW_NUMBER() OVER () AS rn_csv, ",
      "    NULLIF(TRIM(\"MODULO_ORIGEN\"), '') AS modulo_origen, ",
      "    TRY_CAST(NULLIF(TRIM(\"ID_REGISTRO_ENA2025\"), '') AS BIGINT) AS id_reg, ",
      "    TRY_CAST(NULLIF(TRIM(\"FILA_ORIGEN\"), '') AS BIGINT) AS fila_orig, ",
      "    NULLIF(TRIM(\"ID_REGISTRO_ENA2025\"), '') AS id_reg_txt, ",
      "    NULLIF(TRIM(\"FILA_ORIGEN\"), '') AS fila_orig_txt ",
      "  FROM read_csv('%s', delim = ',', quote = '\"', escape = '\"', header = true, ",
      "    all_varchar = true, compression = 'gzip')",
      "), por_mod AS (",
      "  SELECT *, ROW_NUMBER() OVER (PARTITION BY modulo_origen ORDER BY rn_csv) AS rn_mod ",
      "  FROM raw_ord",
      ") ",
      "SELECT ",
      "  COUNT(*) AS n_filas_total, ",
      "  COUNT(id_reg) AS n_id_reg_num, ",
      "  COUNT(DISTINCT id_reg) AS n_id_reg_distintos, ",
      "  MIN(id_reg) AS min_id_reg, ",
      "  MAX(id_reg) AS max_id_reg, ",
      "  SUM(CASE WHEN id_reg = rn_csv THEN 1 ELSE 0 END) AS n_id_reg_igual_rn_csv, ",
      "  COUNT(fila_orig) AS n_fila_orig_num, ",
      "  COUNT(DISTINCT fila_orig) AS n_fila_orig_distintos, ",
      "  MIN(fila_orig) AS min_fila_orig, ",
      "  MAX(fila_orig) AS max_fila_orig, ",
      "  SUM(CASE WHEN fila_orig = rn_mod THEN 1 ELSE 0 END) AS n_fila_orig_igual_rn_mod, ",
      "  SUM(CASE WHEN fila_orig = rn_mod + 1 THEN 1 ELSE 0 END) AS n_fila_orig_igual_rn_mod_mas1 ",
      "FROM por_mod"
    ),
    r_esc
  )
  # Nota: preservar orden de insercion para ROW_NUMBER() OVER () sobre el CSV
  DBI::dbExecute(con_m, "SET preserve_insertion_order = true")
  DBI::dbExecute(con_m, "SET threads = 1")
  glob <- DBI::dbGetQuery(con_m, sql_glob)
  print(glob, row.names = FALSE)

  # 2) Desglose por MODULO_ORIGEN (min/max/conteo/igualdad con rn_mod)
  sql_mod <- sprintf(
    paste0(
      "WITH raw_ord AS (",
      "  SELECT ",
      "    ROW_NUMBER() OVER () AS rn_csv, ",
      "    NULLIF(TRIM(\"MODULO_ORIGEN\"), '') AS modulo_origen, ",
      "    TRY_CAST(NULLIF(TRIM(\"ID_REGISTRO_ENA2025\"), '') AS BIGINT) AS id_reg, ",
      "    TRY_CAST(NULLIF(TRIM(\"FILA_ORIGEN\"), '') AS BIGINT) AS fila_orig ",
      "  FROM read_csv('%s', delim = ',', quote = '\"', escape = '\"', header = true, ",
      "    all_varchar = true, compression = 'gzip')",
      "), por_mod AS (",
      "  SELECT *, ROW_NUMBER() OVER (PARTITION BY modulo_origen ORDER BY rn_csv) AS rn_mod ",
      "  FROM raw_ord",
      ") ",
      "SELECT modulo_origen, ",
      "  COUNT(*) AS n_filas, ",
      "  MIN(id_reg) AS min_id_reg, MAX(id_reg) AS max_id_reg, ",
      "  MIN(fila_orig) AS min_fila_orig, MAX(fila_orig) AS max_fila_orig, ",
      "  COUNT(DISTINCT fila_orig) AS n_dist_fila_orig, ",
      "  SUM(CASE WHEN fila_orig = rn_mod THEN 1 ELSE 0 END) AS n_eq_rn_mod, ",
      "  SUM(CASE WHEN id_reg = rn_csv THEN 1 ELSE 0 END) AS n_eq_rn_csv ",
      "FROM por_mod GROUP BY modulo_origen ORDER BY min_id_reg"
    ),
    r_esc
  )
  por_mod <- DBI::dbGetQuery(con_m, sql_mod)
  DBI::dbExecute(con_m, "SET preserve_insertion_order = false")
  DBI::dbExecute(con_m, "SET threads = 2")
  print(por_mod, row.names = FALSE)
  list(global = glob, por_modulo = por_mod)
}

analizar_duplicados_sin_cols <- function(con_m, ruta_pq, etiqueta, excluir_cols = character(0)) {
  df <- DBI::dbGetQuery(con_m, sprintf("SELECT * FROM read_parquet('%s')", escapar_sql(ruta_pq)))
  meta_cols <- c("_anio_int", "_hash_79", "n_ena")
  raw_cols <- setdiff(names(df), meta_cols)
  excluir_presentes <- intersect(excluir_cols, raw_cols)
  eval_cols <- setdiff(raw_cols, excluir_presentes)

  mat_norm <- lapply(eval_cols, function(col) {
    v <- df[[col]]
    v <- ifelse(is.na(v), "", trimws(v))
    if (identical(col, "UA")) {
      v <- ifelse(v == "", "", sub("^0+(?=[0-9])", "", v, perl = TRUE))
    }
    v
  })
  names(mat_norm) <- eval_cols

  cols_activas <- eval_cols[vapply(mat_norm, function(v) length(unique(v)) > 1L, logical(1L))]
  claves <- paste(df[["_anio_int"]], df[["_hash_79"]], sep = "|")
  idx_por_grp <- split(seq_len(nrow(df)), claves)

  n_grps <- length(idx_por_grp)
  grp_anio <- integer(n_grps)
  grp_hash <- character(n_grps)
  grp_n_raw <- integer(n_grps)
  grp_n_cols_dif <- integer(n_grps)
  grp_cols_dif <- character(n_grps)
  grp_ua_ej <- character(n_grps)
  grp_cod_ej <- character(n_grps)
  grp_idreg_ej <- character(n_grps)
  grp_fila_ej <- character(n_grps)
  col_freq <- stats::setNames(integer(length(cols_activas)), cols_activas)

  for (g in seq_len(n_grps)) {
    idxs <- idx_por_grp[[g]]
    grp_anio[g] <- df[["_anio_int"]][idxs[1L]]
    grp_hash[g] <- df[["_hash_79"]][idxs[1L]]
    grp_n_raw[g] <- length(idxs)
    grp_ua_ej[g] <- paste(
      trimws(df[["CCDD"]][idxs[1L]]),
      trimws(df[["UA"]][idxs[1L]]),
      sep = "-"
    )
    grp_cod_ej[g] <- trimws(df[["P204_COD"]][idxs[1L]])
    if ("ID_REGISTRO_ENA2025" %in% names(df)) {
      grp_idreg_ej[g] <- paste(trimws(df[["ID_REGISTRO_ENA2025"]][idxs]), collapse = "|")
    }
    if ("FILA_ORIGEN" %in% names(df)) {
      grp_fila_ej[g] <- paste(trimws(df[["FILA_ORIGEN"]][idxs]), collapse = "|")
    }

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
  }

  grp_df <- tibble::tibble(
    fuente = etiqueta,
    ANIO = grp_anio,
    hash_79 = grp_hash,
    n_filas_grupo = grp_n_raw,
    n_sobrantes_grupo = grp_n_raw - 1L,
    n_cols_difieren = grp_n_cols_dif,
    identico_sin_tecnicas = grp_n_cols_dif == 0L,
    ccdd_ua = grp_ua_ej,
    P204_COD = grp_cod_ej,
    id_reg_2025 = grp_idreg_ej,
    fila_origen_2025 = grp_fila_ej,
    cols_difieren = grp_cols_dif
  )

  col_freq_df <- tibble::tibble(
    fuente = etiqueta,
    columna_cruda = names(col_freq)[col_freq > 0L],
    n_grupos_donde_difiere = as.integer(col_freq[col_freq > 0L])
  )
  col_freq_df <- col_freq_df[order(-col_freq_df$n_grupos_donde_difiere), , drop = FALSE]

  # Detectar columnas que difieren en >= 95% de grupos (candidatas a tecnicas ocultas)
  cols_alta_var <- col_freq_df[col_freq_df$n_grupos_donde_difiere >= 0.5 * n_grps, , drop = FALSE]

  list(
    raw_cols = raw_cols,
    excluidas = excluir_presentes,
    grupos = grp_df,
    cols_freq = col_freq_df,
    cols_alta_var = cols_alta_var
  )
}

auditar_a2_codigo_null_2018 <- function(con) {
  cat("\n=== A2: FILAS CON CODIGO NULO EN 2018 (ena_raw) ===\n")
  cols_79 <- DBI::dbListFields(con, "ena_raw")

  # 1) Resumen general de las filas con CODIGO IS NULL en 2018
  sql_res <- paste(
    "WITH nulas AS (SELECT * FROM ena_raw WHERE CAST(ANIO AS INTEGER) = 2018 AND CODIGO IS NULL),",
    "uas_validas_f1f5 AS (",
    "  SELECT DISTINCT CCDD, CCPP, CCDI, CONGLOMERADO, NSELUA,",
    "    CASE WHEN NULLIF(TRIM(UA), '') IS NULL THEN NULL",
    "         WHEN LTRIM(TRIM(UA), '0') = '' THEN '0'",
    "         ELSE LTRIM(TRIM(UA), '0') END AS UA_NORM",
    "  FROM ena_raw",
    "  WHERE CAST(ANIO AS INTEGER) = 2018",
    "    AND TRY_CAST(ROUND(TRY_CAST(RESFIN AS DOUBLE)) AS BIGINT) = 1",
    "    AND TRY_CAST(ROUND(TRY_CAST(CODIGO AS DOUBLE)) AS BIGINT) = 1",
    "    AND TRY_CAST(ROUND(TRY_CAST(P204_TIPO AS DOUBLE)) AS BIGINT) IN (1, 2, 3)",
    "    AND P208 IS NOT NULL AND P212 IS NOT NULL",
    "    AND (P220_1_CANT_1 IS NOT NULL OR P220_1_CANT_2 IS NOT NULL OR P220_1_VAL IS NOT NULL)",
    "), uas_validas_f1f3 AS (",
    "  SELECT DISTINCT CCDD, CCPP, CCDI, CONGLOMERADO, NSELUA,",
    "    CASE WHEN NULLIF(TRIM(UA), '') IS NULL THEN NULL",
    "         WHEN LTRIM(TRIM(UA), '0') = '' THEN '0'",
    "         ELSE LTRIM(TRIM(UA), '0') END AS UA_NORM",
    "  FROM ena_raw",
    "  WHERE CAST(ANIO AS INTEGER) = 2018",
    "    AND TRY_CAST(ROUND(TRY_CAST(RESFIN AS DOUBLE)) AS BIGINT) = 1",
    "    AND TRY_CAST(ROUND(TRY_CAST(CODIGO AS DOUBLE)) AS BIGINT) = 1",
    "), nulas_norm AS (",
    "  SELECT n.*,",
    "    CASE WHEN NULLIF(TRIM(n.UA), '') IS NULL THEN NULL",
    "         WHEN LTRIM(TRIM(n.UA), '0') = '' THEN '0'",
    "         ELSE LTRIM(TRIM(n.UA), '0') END AS UA_NORM",
    "  FROM nulas n",
    ")",
    "SELECT",
    "  COUNT(*) AS n_filas_codigo_null_2018,",
    "  COUNT(n.RESFIN) AS n_resfin_no_nulo,",
    "  SUM(CASE WHEN TRY_CAST(ROUND(TRY_CAST(n.RESFIN AS DOUBLE)) AS BIGINT) = 1 THEN 1 ELSE 0 END) AS n_resfin_eq_1,",
    "  COUNT(DISTINCT n.RESFIN) AS n_dist_resfin,",
    "  STRING_AGG(DISTINCT COALESCE(n.RESFIN, '<NULL>'), ',') AS valores_resfin,",
    "  COUNT(n.NSELUA) AS n_nselua_no_nulo,",
    "  COUNT(n.UA) AS n_ua_no_nulo,",
    "  SUM(CASE WHEN u5.UA_NORM IS NOT NULL THEN 1 ELSE 0 END) AS n_en_ua_valida_f1f5,",
    "  SUM(CASE WHEN u3.UA_NORM IS NOT NULL THEN 1 ELSE 0 END) AS n_en_ua_valida_f1f3,",
    "  SUM(CASE WHEN n.P104_SUP_ha IS NOT NULL OR n.P104_SUP_1 IS NOT NULL OR n.P1202_ENT IS NOT NULL",
    "    OR n.P1202_EQUIV_1 IS NOT NULL OR n.P1206_SUP_1 IS NOT NULL OR n.P217_SUP_ha IS NOT NULL",
    "    OR n.P217_SUP_1 IS NOT NULL OR n.P117_SUP_ha IS NOT NULL OR n.P146_SUP_ha IS NOT NULL",
    "    THEN 1 ELSE 0 END) AS n_con_dato_superficie,",
    "  SUM(CASE WHEN n.P103 IS NOT NULL OR n.P1201 IS NOT NULL OR n.P102 IS NOT NULL",
    "    OR n.P110_1 IS NOT NULL OR n.P111_1 IS NOT NULL OR n.P301A_3 IS NOT NULL",
    "    OR n.P701 IS NOT NULL OR n.P704 IS NOT NULL OR n.P707_1 IS NOT NULL",
    "    OR n.P801 IS NOT NULL OR n.P901 IS NOT NULL OR n.P905 IS NOT NULL",
    "    OR n.P101 IS NOT NULL OR n.P1001A_TOTAL IS NOT NULL",
    "    THEN 1 ELSE 0 END) AS n_con_dato_var_ua,",
    "  SUM(CASE WHEN n.P1102 IS NOT NULL OR n.P1103 IS NOT NULL OR n.P1104_A IS NOT NULL",
    "    OR n.P1105 IS NOT NULL OR n.P1106 IS NOT NULL THEN 1 ELSE 0 END) AS n_con_dato_titular,",
    "  SUM(CASE WHEN n.P204_COD IS NOT NULL OR n.P204_TIPO IS NOT NULL OR n.P208 IS NOT NULL",
    "    OR n.P212 IS NOT NULL OR n.P234_COD IS NOT NULL THEN 1 ELSE 0 END) AS n_con_dato_cultivo",
    "FROM nulas_norm n",
    "LEFT JOIN uas_validas_f1f5 u5",
    "  ON n.CCDD = u5.CCDD AND n.CCPP = u5.CCPP AND n.CCDI = u5.CCDI",
    "  AND n.CONGLOMERADO = u5.CONGLOMERADO AND n.NSELUA = u5.NSELUA AND n.UA_NORM = u5.UA_NORM",
    "LEFT JOIN uas_validas_f1f3 u3",
    "  ON n.CCDD = u3.CCDD AND n.CCPP = u3.CCPP AND n.CCDI = u3.CCDI",
    "  AND n.CONGLOMERADO = u3.CONGLOMERADO AND n.NSELUA = u3.NSELUA AND n.UA_NORM = u3.UA_NORM"
  )
  resumen <- DBI::dbGetQuery(con, sql_res)
  print(resumen, row.names = FALSE)

  # 2) Conteo de no-nulos por CADA una de las 79 columnas en esas filas
  exprs <- vapply(cols_79, function(c) {
    sprintf("SUM(CASE WHEN %s IS NOT NULL THEN 1 ELSE 0 END) AS %s", q_id(con, c), q_id(con, c))
  }, character(1L))
  sql_cols <- sprintf(
    "SELECT %s FROM ena_raw WHERE CAST(ANIO AS INTEGER) = 2018 AND CODIGO IS NULL",
    paste(exprs, collapse = ", ")
  )
  fila_cols <- DBI::dbGetQuery(con, sql_cols)
  cols_df <- tibble::tibble(
    columna = names(fila_cols),
    n_no_nulos = as.integer(unlist(fila_cols[1L, ], use.names = FALSE))
  )
  cols_activas <- cols_df[cols_df$n_no_nulos > 0L, , drop = FALSE]
  cols_activas <- cols_activas[order(-cols_activas$n_no_nulos, cols_activas$columna), , drop = FALSE]
  cat("\nColumnas con al menos 1 valor no nulo en CODIGO IS NULL (2018):\n")
  print(cols_activas, row.names = FALSE)

  # 3) Tambien inspeccionar distribucion de RESFIN y valores muestra si hubiera mas cols
  resfin_dist <- DBI::dbGetQuery(
    con,
    "SELECT COALESCE(RESFIN, '<NULL>') AS RESFIN, COUNT(*) AS n
     FROM ena_raw WHERE CAST(ANIO AS INTEGER) = 2018 AND CODIGO IS NULL
     GROUP BY 1 ORDER BY n DESC"
  )
  cat("\nDistribucion RESFIN en CODIGO IS NULL (2018):\n")
  print(resfin_dist, row.names = FALSE)

  list(resumen = resumen, cols_activas = cols_activas, resfin_dist = resfin_dist)
}

# --- Ejecucion principal -----------------------------------------------------
t0 <- proc.time()[["elapsed"]]
raiz <- obtener_raiz_proyecto()
cfg <- yaml::read_yaml(file.path(raiz, "config", "config.yml"))
dir_cache <- file.path(raiz, "diagnosticos", "cache")
ruta_pq_1424 <- file.path(dir_cache, "v11_v1_raw_dup_1424.parquet")
ruta_pq_2025 <- file.path(dir_cache, "v11_v1_raw_dup_2025.parquet")
ruta_csv_2025 <- file.path(raiz, cfg$rutas$csv_crudos$ena_2025)

con_m <- abrir_memoria_3gb(dir_cache)
on.exit(DBI::dbDisconnect(con_m, shutdown = TRUE), add = TRUE)

# A1-1: Evidencia en datos de ID_REGISTRO_ENA2025 y FILA_ORIGEN en ENA_2025_consolidado.csv
ev_2025 <- verificar_generacion_2025(con_m, ruta_csv_2025)
guardar_v12(ev_2025$por_modulo, "a1_evidencia_id_y_fila_origen_2025")

# A1-2: Revisar columnas candidatas a tecnicas en 2025 y 2014-2024
cols_2025 <- setdiff(
  DBI::dbGetQuery(con_m, sprintf("SELECT * FROM read_parquet('%s') LIMIT 0", escapar_sql(ruta_pq_2025))) |> names(),
  c("_anio_int", "_hash_79", "n_ena")
)
cols_1424 <- setdiff(
  DBI::dbGetQuery(con_m, sprintf("SELECT * FROM read_parquet('%s') LIMIT 0", escapar_sql(ruta_pq_1424))) |> names(),
  c("_anio_int", "_hash_79", "n_ena")
)
cand_tec <- rbind(
  detectar_cols_tecnicas(cols_2025, "2025"),
  detectar_cols_tecnicas(cols_1424, "2014_2024")
)
guardar_v12(cand_tec, "a1_columnas_tecnicas_candidatas")
cat("\n=== A1-2: COLUMNAS CON PATRON TECNICO O SIN PREFIJO DE CUESTIONARIO ===\n")
print(cand_tec[cand_tec$match_patron_tecnico, , drop = FALSE], row.names = FALSE)
cat(sprintf("Total candidatas no-prefijo (2025=%d, 2014-2024=%d); ver CSV completo.\n",
            sum(cand_tec$fuente == "2025"), sum(cand_tec$fuente == "2014_2024")))

# A1-3: Repetir V1(b,c) excluyendo ID_REGISTRO_ENA2025 y FILA_ORIGEN
cat("\n=== A1-3: V1(b,c) EXCLUYENDO ID_REGISTRO_ENA2025 Y FILA_ORIGEN ===\n")
excluir_2025 <- c("ID_REGISTRO_ENA2025", "FILA_ORIGEN")
a_2025 <- analizar_duplicados_sin_cols(con_m, ruta_pq_2025, "2025", excluir_cols = excluir_2025)
a_1424 <- analizar_duplicados_sin_cols(con_m, ruta_pq_1424, "2014_2024", excluir_cols = character(0))

grupos_all <- rbind(a_1424$grupos, a_2025$grupos)
anios <- sort(unique(grupos_all$ANIO))
res_anio <- do.call(rbind, lapply(anios, function(a) {
  sub <- grupos_all[grupos_all$ANIO == a, , drop = FALSE]
  id_sub <- sub[sub$identico_sin_tecnicas, , drop = FALSE]
  tibble::tibble(
    ANIO = a,
    grupos_dup_ena_raw = nrow(sub),
    filas_en_grupos = sum(sub$n_filas_grupo),
    sobrantes_ena_raw = sum(sub$n_sobrantes_grupo),
    grupos_identicos_sin_tecnicas = nrow(id_sub),
    filas_en_grupos_identicos = sum(id_sub$n_filas_grupo),
    sobrantes_en_grupos_identicos = sum(id_sub$n_sobrantes_grupo),
    grupos_difieren_sin_tecnicas = sum(!sub$identico_sin_tecnicas)
  )
}))
guardar_v12(res_anio, "a1_resumen_por_anio_sin_tecnicas")
guardar_v12(a_2025$cols_freq, "a1_cols_difieren_2025_sin_tecnicas")
guardar_v12(a_1424$cols_freq, "a1_cols_difieren_1424")
guardar_v12(
  grupos_all[grupos_all$identico_sin_tecnicas, , drop = FALSE],
  "a1_grupos_identicos_sin_tecnicas"
)

print(res_anio, row.names = FALSE)
cat("\nTop 20 columnas que diferencian grupos en 2025 (sin ID_REGISTRO_ENA2025 ni FILA_ORIGEN):\n")
print(utils::head(a_2025$cols_freq, 20L), row.names = FALSE)
cat("\nTop 15 columnas que diferencian grupos en 2014-2024:\n")
print(utils::head(a_1424$cols_freq, 15L), row.names = FALSE)

# Si hay columnas que varian en muchos grupos de 2014-2024, revisar sus nombres
cat("\nColumnas que varian en >=50% de grupos:\n")
print(rbind(a_1424$cols_alta_var, a_2025$cols_alta_var), row.names = FALSE)

# A2: Auditar las 333 filas con CODIGO nulo de 2018
con_ena <- abrir_ena_raw()
on.exit(cerrar_ena_raw(con_ena), add = TRUE)
res_a2 <- auditar_a2_codigo_null_2018(con_ena)
guardar_v12(res_a2$resumen, "a2_codigo_null_2018_resumen")
guardar_v12(res_a2$cols_activas, "a2_codigo_null_2018_cols_no_nulas")

cat(sprintf("\nCompletado 56_diag_43b2_a1_a2.R en %.1f s\n", proc.time()[["elapsed"]] - t0))
