# ==============================================================================
# PROYECTO: Ciencia de Datos - Encuesta Nacional Agropecuaria (ENA 2015-2025)
# SCRIPT:   02b_eda_cientifico.R
# OBJETIVO: Ejecutar Analisis Exploratorio de Datos (EDA) cientifico previo al
#           modelado sobre el Parquet limpio generado por el Script 02:
#           1) Tabla 1 numerica (n_valido, pct_na, Mediana, RIC, Media, DE, MW)
#           2) Tabla 1 categorica (n_valido, pct_na, Frecuencias, %, Chi2, V)
#           3) Evolucion temporal 2015-2025 (comercializacion, gasto real/nom)
#           4) Matriz de correlaciones de Spearman entre variables numericas
# ==============================================================================

library(DBI)
library(duckdb)

ejecutar_02b_eda_cientifico <- function(
  ruta_parquet = RUTAS_PROYECTO$parquet_modelo,
  dir_salida   = RUTAS_PROYECTO$dir_exploracion
) {
  ruta_parquet <- resolver_ruta(ruta_parquet, "parquet")

  if (!file.exists(ruta_parquet)) {
    stop(sprintf("No se encontro '%s'. Ejecuta primero el script 02.", ruta_parquet))
  }

  dir.create(dir_salida, showWarnings = FALSE, recursive = TRUE)

  tmp_duckdb <- file.path(tempdir(), "ena_tmp_duckdb_02b")
  dir.create(tmp_duckdb, showWarnings = FALSE, recursive = TRUE)
  on.exit(unlink(tmp_duckdb, recursive = TRUE), add = TRUE)

  con <- DBI::dbConnect(duckdb::duckdb(), dbdir = ":memory:")
  on.exit(try(DBI::dbDisconnect(con, shutdown = TRUE), silent = TRUE), add = TRUE, after = FALSE)
  on.exit(gc(verbose = FALSE), add = TRUE, after = TRUE)

  DBI::dbExecute(con, "PRAGMA threads=1;")
  DBI::dbExecute(con, "PRAGMA memory_limit='3GB';")
  DBI::dbExecute(
    con,
    sprintf("PRAGMA temp_directory='%s';", normalizePath(tmp_duckdb, winslash = "/", mustWork = FALSE))
  )

  ruta_pq_norm <- gsub("'", "''", normalizePath(ruta_parquet, winslash = "/", mustWork = TRUE))
  DBI::dbExecute(con, sprintf("CREATE TEMP VIEW ds AS SELECT * FROM read_parquet('%s');", ruta_pq_norm))

  n_filas_total <- DBI::dbGetQuery(con, "SELECT COUNT(*) AS n FROM ds;")$n[1]
  t0 <- Sys.time()

  # 1. Tabla 1 Numericas (n_valido, pct_na, Mediana, RIC, Media, DE, Mann-Whitney)
  cat("1/4 Calculando Tabla 1 de variables numericas (dinamico desde VARS_NUMERICAS)...\n")
  vars_num_eda <- c(VARS_NUMERICAS, "P1001A_TOTAL_NOMINAL")

  etiqueta_num <- function(v) {
    if (v == "P1001A_TOTAL_NOMINAL") return("Gastos monetarios agrícolas nominales (S/ corrientes)")
    if (v == "P1001A_TOTAL") return("Gastos monetarios agrícolas reales (S/ constantes 2021)")
    unname(ETIQUETAS_VARIABLES[[v]])
  }

  filas_num <- lapply(vars_num_eda, function(v) {
    st <- DBI::dbGetQuery(con, sprintf("
      SELECT
          %s AS grp,
          COUNT(\"%s\") AS n_val,
          ROUND(QUANTILE_CONT(\"%s\", 0.50), 4) AS med,
          ROUND(QUANTILE_CONT(\"%s\", 0.25), 4) AS q1,
          ROUND(QUANTILE_CONT(\"%s\", 0.75), 4) AS q3,
          ROUND(AVG(\"%s\"), 4) AS media,
          ROUND(STDDEV_SAMP(\"%s\"), 4) AS de
      FROM ds
      WHERE \"%s\" IS NOT NULL
      GROUP BY %s
      ORDER BY grp;
    ", TARGET_VAR, v, v, v, v, v, v, v, TARGET_VAR))

    dat_v <- DBI::dbGetQuery(con, sprintf(
      "SELECT %s AS y, CAST(\"%s\" AS DOUBLE) AS x FROM ds WHERE \"%s\" IS NOT NULL;",
      TARGET_VAR, v, v
    ))
    x1 <- dat_v$x[dat_v$y == 1L]
    x0 <- dat_v$x[dat_v$y == 0L]
    p_mw <- if (length(x1) > 0L && length(x0) > 0L) {
      stats::wilcox.test(x1, x0, exact = FALSE)$p.value
    } else {
      NA_real_
    }
    rm(dat_v, x1, x0)

    r0 <- st[st$grp == 0L, ]
    r1 <- st[st$grp == 1L, ]
    n_val_tot <- as.numeric(r0$n_val + r1$n_val)
    pct_na_v  <- round((n_filas_total - n_val_tot) * 100 / max(1, n_filas_total), 2)

    data.frame(
      variable              = v,
      etiqueta              = etiqueta_num(v),
      n_valido              = n_val_tot,
      pct_na                = pct_na_v,
      n_vende_1             = r1$n_val,
      mediana_1             = r1$med,
      q1_1                  = r1$q1,
      q3_1                  = r1$q3,
      ric_1                 = round(r1$q3 - r1$q1, 4),
      media_1               = r1$media,
      de_1                  = r1$de,
      n_autoconsumo_0       = r0$n_val,
      mediana_0             = r0$med,
      q1_0                  = r0$q1,
      q3_0                  = r0$q3,
      ric_0                 = round(r0$q3 - r0$q1, 4),
      media_0               = r0$media,
      de_0                  = r0$de,
      p_valor_mann_whitney  = p_mw,
      stringsAsFactors      = FALSE
    )
  })
  df_t1_num <- do.call(rbind, filas_num)
  ruta_t1_num <- file.path(dir_salida, "eda_tabla1_numericas.csv")
  write.csv(df_t1_num, ruta_t1_num, row.names = FALSE, fileEncoding = "UTF-8")
  gc(verbose = FALSE)

  # 2. Tabla 1 Categoricas (n_valido, pct_na, Frecuencias, %, Chi2, V de Cramer)
  cat("2/4 Calculando Tabla 1 de variables categoricas (dinamico desde VARS_CATEGORICAS)...\n")

  etiquetar_nivel <- function(v, cod) {
    cod_chr <- as.character(cod)
    if (v %in% names(ETIQUETAS_INEI)) {
      mapa <- ETIQUETAS_INEI[[v]]
      return(ifelse(cod_chr %in% names(mapa), unname(mapa[cod_chr]), cod_chr))
    }
    if (v %in% VARS_BIN_12) {
      mapa <- ETIQUETAS_INEI$BIN_12
      return(ifelse(cod_chr %in% names(mapa), unname(mapa[cod_chr]), cod_chr))
    }
    if (v %in% VARS_BIN_01) {
      mapa <- ETIQUETAS_INEI$BIN_01
      return(ifelse(cod_chr %in% names(mapa), unname(mapa[cod_chr]), cod_chr))
    }
    cod_chr
  }

  filas_cat <- lapply(VARS_CATEGORICAS, function(v) {
    tab <- DBI::dbGetQuery(con, sprintf("
      SELECT codigo, n_autoconsumo_0, n_vende_1, n_total
      FROM (
          SELECT
              CAST(\"%s\" AS VARCHAR) AS codigo,
              SUM(CASE WHEN %s = 0 THEN 1 ELSE 0 END) AS n_autoconsumo_0,
              SUM(CASE WHEN %s = 1 THEN 1 ELSE 0 END) AS n_vende_1,
              COUNT(*) AS n_total
          FROM ds
          WHERE \"%s\" IS NOT NULL
          GROUP BY 1
      ) t
      ORDER BY TRY_CAST(codigo AS INTEGER), codigo;
    ", v, TARGET_VAR, TARGET_VAR, v))

    mat <- as.matrix(tab[, c("n_autoconsumo_0", "n_vende_1"), drop = FALSE])
    n_tot_v <- sum(mat)
    pct_na_v <- round((n_filas_total - n_tot_v) * 100 / max(1, n_filas_total), 2)
    min_dim <- min(nrow(mat), ncol(mat))

    if (nrow(mat) >= 2L && ncol(mat) >= 2L && n_tot_v > 0) {
      chi_res <- suppressWarnings(stats::chisq.test(mat, correct = FALSE))
      chi_stat <- unname(chi_res$statistic)
      p_chi    <- unname(chi_res$p.value)
      v_cramer <- sqrt(chi_stat / (n_tot_v * (min_dim - 1)))
    } else {
      chi_stat <- NA_real_
      p_chi    <- NA_real_
      v_cramer <- NA_real_
    }

    tot_0 <- sum(tab$n_autoconsumo_0)
    tot_1 <- sum(tab$n_vende_1)

    data.frame(
      variable             = v,
      etiqueta_variable    = unname(ETIQUETAS_VARIABLES[[v]]),
      n_valido             = n_tot_v,
      pct_na               = pct_na_v,
      codigo               = tab$codigo,
      etiqueta_nivel       = etiquetar_nivel(v, tab$codigo),
      n_total              = tab$n_total,
      n_autoconsumo_0      = tab$n_autoconsumo_0,
      pct_en_grupo_0       = round(tab$n_autoconsumo_0 * 100 / max(1, tot_0), 2),
      n_vende_1            = tab$n_vende_1,
      pct_en_grupo_1       = round(tab$n_vende_1 * 100 / max(1, tot_1), 2),
      tasa_venta_nivel_pct = round(tab$n_vende_1 * 100 / pmax(1, tab$n_total), 2),
      chi_cuadrado         = round(chi_stat, 2),
      p_valor_chisq        = p_chi,
      v_cramer             = round(v_cramer, 4),
      stringsAsFactors     = FALSE
    )
  })
  df_t1_cat <- do.call(rbind, filas_cat)
  ruta_t1_cat <- file.path(dir_salida, "eda_tabla1_categoricas.csv")
  write.csv(df_t1_cat, ruta_t1_cat, row.names = FALSE, fileEncoding = "UTF-8")

  # 3. Evolucion temporal 2015-2025 --------------------------------------------
  cat("3/4 Calculando evolucion temporal 2015-2025...\n")
  df_evol <- DBI::dbGetQuery(con, sprintf("
    SELECT
        %s AS ANIO,
        COUNT(*) AS n_muestral,
        COUNT(DISTINCT LLAVE_UA) AS n_uas,
        ROUND(AVG(%s) * 100.0, 2) AS tasa_comercializacion_pct,
        ROUND(SUM(%s * FACTOR_PRODUCTOR) * 100.0 / NULLIF(SUM(FACTOR_PRODUCTOR), 0), 2) AS tasa_comercializacion_ponderada_pct,
        ROUND(MEDIAN(P1001A_TOTAL), 2) AS gasto_real_mediano_2021,
        ROUND(MEDIAN(P1001A_TOTAL_NOMINAL), 2) AS gasto_nominal_mediano,
        ROUND(MEDIAN(P217_SUP_ha), 4) AS superficie_cosechada_mediana_ha,
        ROUND(MEDIAN(P104_SUP_ha), 4) AS superficie_ua_mediana_ha,
        ROUND(MEDIAN(PRODUCCION_KG), 2) AS produccion_mediana_kg
    FROM ds
    GROUP BY %s
    ORDER BY %s;
  ", INDEX_TEMPORAL, TARGET_VAR, TARGET_VAR, INDEX_TEMPORAL, INDEX_TEMPORAL))
  ruta_evol <- file.path(dir_salida, "eda_evolucion_temporal_2015_2025.csv")
  write.csv(df_evol, ruta_evol, row.names = FALSE, fileEncoding = "UTF-8")

  # 4. Matriz de correlaciones de Spearman entre variables numericas -----------
  cat("4/4 Calculando matriz de correlaciones de Spearman...\n")
  cols_num_sql <- paste(sprintf('CAST("%s" AS DOUBLE) AS "%s"', vars_num_eda, vars_num_eda), collapse = ", ")
  df_num_mat <- DBI::dbGetQuery(con, sprintf("SELECT %s FROM ds;", cols_num_sql))
  cor_sp <- round(stats::cor(df_num_mat, use = "pairwise.complete.obs", method = "spearman"), 4)
  rm(df_num_mat)
  gc(verbose = FALSE)

  df_cor_sp <- cbind(variable = rownames(cor_sp), as.data.frame(cor_sp, stringsAsFactors = FALSE))
  rownames(df_cor_sp) <- NULL
  ruta_cor <- file.path(dir_salida, "eda_correlaciones_spearman.csv")
  write.csv(df_cor_sp, ruta_cor, row.names = FALSE, fileEncoding = "UTF-8")

  t_tot <- round(as.numeric(difftime(Sys.time(), t0, units = "secs")), 2)
  cat(sprintf("EDA cientifico completado en %s s (4 tablas exportadas en '%s').\n", t_tot, dir_salida))

  c(
    tabla1_numericas     = ruta_t1_num,
    tabla1_categoricas   = ruta_t1_cat,
    evolucion_temporal   = ruta_evol,
    correlaciones_spear  = ruta_cor
  )
}
