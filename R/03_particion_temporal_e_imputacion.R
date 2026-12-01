# ==============================================================================
# PROYECTO: Ciencia de Datos - Encuesta Nacional Agropecuaria (ENA 2015-2025)
# SCRIPT:   03_particion_temporal_e_imputacion.R
# OBJETIVO: Construir particion temporal estricta (Train 2015-2023, Valid 2024,
#           Hold-out Test 2025) y folds Rolling-Origin (2022, 2023, 2024) sin
#           fuga de datos (ajustando reglas categoricas estrictamente dentro de
#           cada ventana de entrenamiento), preparar matrices GLM estandarizadas
#           sin niveles huerfanos ni NA/NaN/Inf, y exportar artefactos modulares
#           comprimidos (gzip) eliminando el monolito de 828 MB.
# ==============================================================================

library(DBI)
library(duckdb)
library(lightgbm)

ejecutar_03_particion_temporal <- function(
  ruta_parquet        = RUTAS_PROYECTO$parquet_modelo,
  ruta_lgb_train      = "data/processed/split_lgb_train.rds",
  ruta_lgb_valid      = "data/processed/split_lgb_valid.rds",
  ruta_lgb_test       = "data/processed/split_lgb_test.rds",
  ruta_glm_data       = "data/processed/split_glm_data.rds",
  ruta_rolling_folds  = "data/processed/split_rolling_folds.rds",
  ruta_aud_part       = file.path(RUTAS_PROYECTO$dir_exploracion, "auditoria_particion_temporal.csv")
) {
  ruta_parquet <- resolver_ruta(ruta_parquet, "parquet")

  if (!file.exists(ruta_parquet)) {
    stop(sprintf("No se encontro '%s'. Ejecuta primero el script 02.", ruta_parquet))
  }

  rutas_salida <- c(
    ruta_lgb_train, ruta_lgb_valid, ruta_lgb_test,
    ruta_glm_data, ruta_rolling_folds, ruta_aud_part
  )
  for (p in rutas_salida) {
    dir.create(dirname(p), showWarnings = FALSE, recursive = TRUE)
  }

  # Constantes de particion temporal (desde 00_config_y_utils.R con respaldo)
  anios_tr <- if (exists("ANIOS_TRAIN", inherits = TRUE)) ANIOS_TRAIN else 2015L:2023L
  anio_va  <- if (exists("ANIO_VALID",  inherits = TRUE)) ANIO_VALID  else 2024L
  anio_te  <- if (exists("ANIO_TEST",   inherits = TRUE)) ANIO_TEST   else 2025L

  t0 <- Sys.time()
  cat("1/5 Cargando dataset limpio desde Parquet y validando candados de integridad...\n")

  if (requireNamespace("arrow", quietly = TRUE)) {
    df <- as.data.frame(arrow::read_parquet(ruta_parquet))
  } else {
    df <- local({
      con <- DBI::dbConnect(duckdb::duckdb(), dbdir = ":memory:")
      on.exit(try(DBI::dbDisconnect(con, shutdown = TRUE), silent = TRUE), add = TRUE)
      DBI::dbExecute(con, "PRAGMA threads=1;")
      DBI::dbExecute(con, "PRAGMA memory_limit='3GB';")
      pq_norm <- gsub("'", "''", normalizePath(ruta_parquet, winslash = "/", mustWork = TRUE))
      DBI::dbGetQuery(con, sprintf("SELECT * FROM read_parquet('%s');", pq_norm))
    })
  }

  # En 2015, 255 registros de Empresas (CODIGO=2, marco censal) vienen sin FACTOR_PRODUCTOR;
  # verificar que no existan otros NA ni pesos <= 0, y asignar peso censal unitario (1.0, igual que Empresas 2024-2025)
  ix_w_na <- which(is.na(df$FACTOR_PRODUCTOR))
  if (length(ix_w_na) > 0L) {
    stopifnot(
      length(ix_w_na) <= 300L,
      all(df$ANIO[ix_w_na] == 2015L & df$CODIGO[ix_w_na] == 2L)
    )
    cat(sprintf("   Nota muestral: %d filas de Empresas 2015 (CODIGO=2) con FACTOR_PRODUCTOR=NA -> peso censal 1.0.\n", length(ix_w_na)))
    df$FACTOR_PRODUCTOR[ix_w_na] <- 1.0
  }

  # Candados obligatorios de integridad sobre el Parquet limpio
  stopifnot(
    nrow(df) == 1267692L,
    length(VARS_PREDICTORAS) == 27L,
    length(VARS_NUMERICAS) == 7L,
    length(VARS_CATEGORICAS) == 20L,
    length(VARS_EX_ANTE) == 23L,
    setequal(c(VARS_NUMERICAS, VARS_CATEGORICAS), VARS_PREDICTORAS),
    !any(c("P212", "P213", "P219_EQUIV_KG", "ESTRATO", "ANIO") %in% VARS_PREDICTORAS),
    all(c(TARGET_VAR, VARS_PREDICTORAS, METADATOS_MUESTRALES) %in% names(df)),
    sum(df$P101 > df$P1104_A, na.rm = TRUE) == 0L,
    sum(df$P217_SUP_ha < 0.0001, na.rm = TRUE) == 0L,
    all(df[[TARGET_VAR]] %in% c(0L, 1L)),
    all(!is.na(df$FACTOR_PRODUCTOR) & df$FACTOR_PRODUCTOR > 0)
  )

  # 2. Particion Temporal Estricta y Verificacion de Cero Traslape -------------
  cat("2/5 Generando particion temporal estricta (Train 2015-2023, Valid 2024, Test 2025)...\n")

  idx_train <- which(df$ANIO %in% anios_tr)
  idx_valid <- which(df$ANIO == anio_va)
  idx_test  <- which(df$ANIO == anio_te)

  stopifnot(
    length(idx_train) + length(idx_valid) + length(idx_test) == nrow(df),
    max(df$ANIO[idx_train]) < min(df$ANIO[idx_valid]),
    max(df$ANIO[idx_valid]) < min(df$ANIO[idx_test])
  )

  overlap_tv <- length(intersect(df$LLAVE_UA_SIN_ANIO[idx_train], df$LLAVE_UA_SIN_ANIO[idx_valid]))
  overlap_ht <- length(intersect(df$LLAVE_UA_SIN_ANIO[c(idx_train, idx_valid)], df$LLAVE_UA_SIN_ANIO[idx_test]))
  stopifnot(overlap_tv == 0L, overlap_ht == 0L)

  # Helpers puros para codificacion LightGBM sin fuga y preservacion nativa de NA
  preparar_df_lgb_raw <- function(sub_df) {
    out <- sub_df[, VARS_PREDICTORAS, drop = FALSE]
    for (col in VARS_NUMERICAS) {
      out[[col]] <- as.numeric(out[[col]])
    }
    for (col in VARS_CATEGORICAS) {
      v <- out[[col]]
      v_chr <- ifelse(is.na(v), NA_character_, as.character(v))
      out[[col]] <- v_chr
    }
    out
  }

  convertir_a_matriz_lgb <- function(sub_raw_df, rules_obj, cat_cols) {
    conv <- lightgbm::lgb.convert_with_rules(data = sub_raw_df, rules = rules_obj)
    dat <- conv$data
    # lgb.convert_with_rules() mapea NA_character_ y niveles no vistos en Train a 0L
    # mientras que los niveles vistos (incluyendo "0" = No aplica) quedan en 1..K.
    # Devolver 0 -> NA_real_ solo en cat_cols preserva NA nativos para LightGBM.
    for (col in cat_cols) {
      v <- as.numeric(dat[[col]])
      v[v == 0] <- NA_real_
      dat[[col]] <- v
    }
    mat <- as.matrix(dat)
    storage.mode(mat) <- "double"
    list(mat = mat, rules = conv$rules)
  }

  # 3. Codificacion LightGBM Principal (Train-only) y Exportacion Modular ------
  cat("3/5 Codificando matrices LightGBM (Train-only) y exportando splits modulares...\n")

  X_tr_raw <- preparar_df_lgb_raw(df[idx_train, , drop = FALSE])
  conv_tr  <- convertir_a_matriz_lgb(X_tr_raw, rules_obj = NULL, cat_cols = VARS_CATEGORICAS)
  X_train_lgb <- conv_tr$mat
  cat_rules   <- conv_tr$rules
  rm(X_tr_raw, conv_tr); gc(verbose = FALSE)

  X_va_raw <- preparar_df_lgb_raw(df[idx_valid, , drop = FALSE])
  X_valid_lgb <- convertir_a_matriz_lgb(X_va_raw, rules_obj = cat_rules, cat_cols = VARS_CATEGORICAS)$mat
  rm(X_va_raw); gc(verbose = FALSE)

  X_te_raw <- preparar_df_lgb_raw(df[idx_test, , drop = FALSE])
  X_test_lgb <- convertir_a_matriz_lgb(X_te_raw, rules_obj = cat_rules, cat_cols = VARS_CATEGORICAS)$mat
  rm(X_te_raw); gc(verbose = FALSE)

  # Candados sobre matrices LightGBM (orden exacto, NA nativos preservados, "0" conservado)
  stopifnot(
    identical(colnames(X_train_lgb), VARS_PREDICTORAS),
    identical(colnames(X_valid_lgb), VARS_PREDICTORAS),
    identical(colnames(X_test_lgb),  VARS_PREDICTORAS),
    anyNA(X_train_lgb[, "P901"]),
    sum(is.na(X_test_lgb[, "CCDD"])) == sum(is.na(df$CCDD[idx_test])),
    sum(is.na(X_train_lgb[, "PRODUCCION_KG"])) == sum(is.na(df$PRODUCCION_KG[idx_train])),
    sum(is.na(X_test_lgb[, "P1103"])) == 0L,
    sum(is.na(X_test_lgb[, "P214"])) == 0L
  )

  y_train <- as.integer(df[[TARGET_VAR]][idx_train])
  y_valid <- as.integer(df[[TARGET_VAR]][idx_valid])
  y_test  <- as.integer(df[[TARGET_VAR]][idx_test])
  w_train <- as.numeric(df$FACTOR_PRODUCTOR[idx_train])
  w_valid <- as.numeric(df$FACTOR_PRODUCTOR[idx_valid])
  w_test  <- as.numeric(df$FACTOR_PRODUCTOR[idx_test])

  cols_meta_eval <- unique(c(
    METADATOS_MUESTRALES, "CODIGO", "REGION", "P204_TIPO", "CCDD", TARGET_VAR
  ))
  meta_valid <- df[idx_valid, cols_meta_eval, drop = FALSE]
  meta_test  <- df[idx_test,  cols_meta_eval, drop = FALSE]
  rownames(meta_valid) <- NULL
  rownames(meta_test)  <- NULL

  saveRDS(
    list(
      X_train_lgb      = X_train_lgb,
      y_train          = y_train,
      w_train          = w_train,
      cat_cols         = VARS_CATEGORICAS,
      cat_rules        = cat_rules,
      vars_predictoras = VARS_PREDICTORAS,
      vars_ex_ante     = VARS_EX_ANTE
    ),
    ruta_lgb_train,
    compress = "gzip"
  )
  saveRDS(
    list(
      X_valid_lgb = X_valid_lgb,
      y_valid     = y_valid,
      w_valid     = w_valid,
      meta_valid  = meta_valid
    ),
    ruta_lgb_valid,
    compress = "gzip"
  )
  saveRDS(
    list(
      X_test_lgb = X_test_lgb,
      y_test     = y_test,
      w_test     = w_test,
      meta_test  = meta_test
    ),
    ruta_lgb_test,
    compress = "gzip"
  )
  rm(X_train_lgb, X_valid_lgb, X_test_lgb, meta_valid, meta_test)
  gc(verbose = FALSE)

  # 4. Rolling-Origin Sin Leakage (reglas ajustadas estrictamente por fold) ----
  cat("4/5 Construyendo 3 folds Rolling-Origin (2022, 2023, 2024) sin fuga temporal...\n")

  definicion_folds <- list(
    Fold_2022 = list(anios_tr = 2015L:2021L, anio_va = 2022L),
    Fold_2023 = list(anios_tr = 2015L:2022L, anio_va = 2023L),
    Fold_2024 = list(anios_tr = 2015L:2023L, anio_va = 2024L)
  )

  rolling_encoded <- list()
  aud_rolling_rows <- list()

  for (f_name in names(definicion_folds)) {
    fdef <- definicion_folds[[f_name]]
    ix_tr <- which(df$ANIO %in% fdef$anios_tr)
    ix_va <- which(df$ANIO == fdef$anio_va)

    overlap_f <- length(intersect(df$LLAVE_UA_SIN_ANIO[ix_tr], df$LLAVE_UA_SIN_ANIO[ix_va]))
    stopifnot(
      length(ix_tr) > 0L,
      length(ix_va) > 0L,
      max(df$ANIO[ix_tr]) < min(df$ANIO[ix_va])
    )
    if (fdef$anio_va >= 2023L) stopifnot(overlap_f == 0L)

    tr_raw_f <- preparar_df_lgb_raw(df[ix_tr, , drop = FALSE])
    cv_tr_f  <- convertir_a_matriz_lgb(tr_raw_f, rules_obj = NULL, cat_cols = VARS_CATEGORICAS)
    rm(tr_raw_f)

    va_raw_f <- preparar_df_lgb_raw(df[ix_va, , drop = FALSE])
    cv_va_f  <- convertir_a_matriz_lgb(va_raw_f, rules_obj = cv_tr_f$rules, cat_cols = VARS_CATEGORICAS)
    rm(va_raw_f)

    stopifnot(
      identical(colnames(cv_tr_f$mat), VARS_PREDICTORAS),
      identical(colnames(cv_va_f$mat), VARS_PREDICTORAS)
    )

    y_tr_f <- as.integer(df[[TARGET_VAR]][ix_tr])
    y_va_f <- as.integer(df[[TARGET_VAR]][ix_va])
    w_tr_f <- as.numeric(df$FACTOR_PRODUCTOR[ix_tr])
    w_va_f <- as.numeric(df$FACTOR_PRODUCTOR[ix_va])

    rolling_encoded[[f_name]] <- list(
      anio_valid = fdef$anio_va,
      X_train    = cv_tr_f$mat,
      y_train    = y_tr_f,
      w_train    = w_tr_f,
      X_valid    = cv_va_f$mat,
      y_valid    = y_va_f,
      w_valid    = w_va_f,
      cat_cols   = VARS_CATEGORICAS,
      cat_rules  = cv_tr_f$rules
    )

    aud_rolling_rows[[length(aud_rolling_rows) + 1L]] <- data.frame(
      Conjunto             = sprintf("Rolling %s - Train", f_name),
      Anios                = paste(sort(unique(df$ANIO[ix_tr])), collapse = ", "),
      Filas                = length(ix_tr),
      Productores_UA       = length(unique(df$LLAVE_UA[ix_tr])),
      Clase_1_Vende        = sum(y_tr_f == 1L),
      Clase_0_Autoconsumo  = sum(y_tr_f == 0L),
      Pct_Vende_Muestral   = round(mean(y_tr_f) * 100, 2),
      Pct_Vende_Ponderado  = round(sum(y_tr_f * w_tr_f) / sum(w_tr_f) * 100, 2),
      Traslape_UA_Anterior = 0L,
      Cols_LGB             = ncol(cv_tr_f$mat),
      Cols_GLM             = NA_integer_,
      stringsAsFactors     = FALSE
    )
    aud_rolling_rows[[length(aud_rolling_rows) + 1L]] <- data.frame(
      Conjunto             = sprintf("Rolling %s - Valid", f_name),
      Anios                = as.character(fdef$anio_va),
      Filas                = length(ix_va),
      Productores_UA       = length(unique(df$LLAVE_UA[ix_va])),
      Clase_1_Vende        = sum(y_va_f == 1L),
      Clase_0_Autoconsumo  = sum(y_va_f == 0L),
      Pct_Vende_Muestral   = round(mean(y_va_f) * 100, 2),
      Pct_Vende_Ponderado  = round(sum(y_va_f * w_va_f) / sum(w_va_f) * 100, 2),
      Traslape_UA_Anterior = overlap_f,
      Cols_LGB             = ncol(cv_va_f$mat),
      Cols_GLM             = NA_integer_,
      stringsAsFactors     = FALSE
    )

    rm(cv_tr_f, cv_va_f, y_tr_f, y_va_f, w_tr_f, w_va_f)
    gc(verbose = FALSE)
  }

  saveRDS(rolling_encoded, ruta_rolling_folds, compress = "gzip")
  rm(rolling_encoded); gc(verbose = FALSE)

  # 5. Matrices GLM (Baseline) Sin Colinealidad ni Niveles Huerfanos -----------
  cat("5/5 Construyendo matrices GLM (Train-only: winsor P99.9, log1p, z-score, 0 NA/NaN/Inf)...\n")

  vars_log_glm <- c("P104_SUP_ha", "P217_SUP_ha", "PRODUCCION_KG", "P1001A_TOTAL", "NUM_PARCELAS")

  base_train_df <- data.frame(row.names = seq_along(idx_train))
  base_valid_df <- data.frame(row.names = seq_along(idx_valid))
  base_test_df  <- data.frame(row.names = seq_along(idx_test))

  params_escalado <- list()
  niveles_cat_glm <- list()

  # 5a. Procesar categoricas (NA -> "Desconocido", conservar "0", mapear huerfanos)
  for (col in VARS_CATEGORICAS) {
    raw_tr <- df[[col]][idx_train]
    raw_va <- df[[col]][idx_valid]
    raw_te <- df[[col]][idx_test]

    tr_chr <- ifelse(is.na(raw_tr), "Desconocido", as.character(raw_tr))
    va_chr <- ifelse(is.na(raw_va), "Desconocido", as.character(raw_va))
    te_chr <- ifelse(is.na(raw_te), "Desconocido", as.character(raw_te))

    lvls_tr <- sort(unique(tr_chr))
    tab_tr  <- table(tr_chr)
    moda_tr <- names(tab_tr)[which.max(tab_tr)]
    fallback_lvl <- if ("Desconocido" %in% lvls_tr) "Desconocido" else moda_tr

    va_chr[!(va_chr %in% lvls_tr)] <- fallback_lvl
    te_chr[!(te_chr %in% lvls_tr)] <- fallback_lvl

    base_train_df[[col]] <- factor(tr_chr, levels = lvls_tr)
    base_valid_df[[col]] <- factor(va_chr, levels = lvls_tr)
    base_test_df[[col]]  <- factor(te_chr, levels = lvls_tr)

    niveles_cat_glm[[col]] <- list(
      levels   = lvls_tr,
      moda     = moda_tr,
      fallback = fallback_lvl
    )
  }

  # 5b. Procesar numericas (indicador _isNA solo si NA en Train, mediana, P99.9, log1p, z-score)
  for (col in VARS_NUMERICAS) {
    x_tr_orig <- as.numeric(df[[col]][idx_train])
    x_va_orig <- as.numeric(df[[col]][idx_valid])
    x_te_orig <- as.numeric(df[[col]][idx_test])

    tiene_na_tr <- sum(is.na(x_tr_orig)) > 0L
    if (tiene_na_tr) {
      col_na <- paste0(col, "_isNA")
      base_train_df[[col_na]] <- as.integer(is.na(x_tr_orig))
      base_valid_df[[col_na]] <- as.integer(is.na(x_va_orig))
      base_test_df[[col_na]]  <- as.integer(is.na(x_te_orig))
    }

    med_tr  <- stats::median(x_tr_orig, na.rm = TRUE)
    p999_tr <- as.numeric(stats::quantile(x_tr_orig, probs = 0.999, na.rm = TRUE))

    x_tr <- x_tr_orig; x_tr[is.na(x_tr)] <- med_tr; x_tr <- pmin(x_tr, p999_tr)
    x_va <- x_va_orig; x_va[is.na(x_va)] <- med_tr; x_va <- pmin(x_va, p999_tr)
    x_te <- x_te_orig; x_te[is.na(x_te)] <- med_tr; x_te <- pmin(x_te, p999_tr)

    usar_log <- col %in% vars_log_glm
    if (usar_log) {
      x_tr <- log1p(pmax(x_tr, 0))
      x_va <- log1p(pmax(x_va, 0))
      x_te <- log1p(pmax(x_te, 0))
    }

    mu_tr <- mean(x_tr)
    sd_tr <- stats::sd(x_tr)
    stopifnot(is.finite(mu_tr), is.finite(sd_tr), sd_tr > 0)

    base_train_df[[col]] <- (x_tr - mu_tr) / sd_tr
    base_valid_df[[col]] <- (x_va - mu_tr) / sd_tr
    base_test_df[[col]]  <- (x_te - mu_tr) / sd_tr

    params_escalado[[col]] <- list(
      creo_isNA = tiene_na_tr,
      med_tr    = med_tr,
      p999_tr   = p999_tr,
      log1p     = usar_log,
      mu_tr     = mu_tr,
      sd_tr     = sd_tr
    )
  }

  # Ordenar columnas GLM deterministicamente (VARS_PREDICTORAS + columnas *_isNA)
  cols_isna <- setdiff(names(base_train_df), VARS_PREDICTORAS)
  orden_glm <- c(VARS_PREDICTORAS, cols_isna)
  base_train_df <- base_train_df[, orden_glm, drop = FALSE]
  base_valid_df <- base_valid_df[, orden_glm, drop = FALSE]
  base_test_df  <- base_test_df[,  orden_glm, drop = FALSE]

  # Candados obligatorios sobre matrices GLM: mismas columnas/orden y 0 NA/NaN/Inf
  validar_limpieza_glm <- function(d) {
    all(vapply(d, function(v) {
      if (is.numeric(v)) {
        !any(is.na(v) | is.nan(v) | is.infinite(v))
      } else {
        !any(is.na(v))
      }
    }, logical(1)))
  }

  stopifnot(
    identical(names(base_train_df), names(base_valid_df)),
    identical(names(base_train_df), names(base_test_df)),
    validar_limpieza_glm(base_train_df),
    validar_limpieza_glm(base_valid_df),
    validar_limpieza_glm(base_test_df)
  )

  n_cols_glm <- ncol(base_train_df)

  saveRDS(
    list(
      base_train_df   = base_train_df,
      y_train         = y_train,
      w_train         = w_train,
      base_valid_df   = base_valid_df,
      y_valid         = y_valid,
      w_valid         = w_valid,
      base_test_df    = base_test_df,
      y_test          = y_test,
      w_test          = w_test,
      params_escalado = params_escalado,
      niveles_cat_glm = niveles_cat_glm
    ),
    ruta_glm_data,
    compress = "gzip"
  )
  rm(base_train_df, base_valid_df, base_test_df)
  gc(verbose = FALSE)

  # Auditoria completa de particiones (Main + Rolling-Origin)
  resumen_part <- function(idx, nombre) {
    y_sub <- df[[TARGET_VAR]][idx]
    w_sub <- df$FACTOR_PRODUCTOR[idx]
    data.frame(
      Conjunto             = nombre,
      Anios                = paste(sort(unique(df$ANIO[idx])), collapse = ", "),
      Filas                = length(idx),
      Productores_UA       = length(unique(df$LLAVE_UA[idx])),
      Clase_1_Vende        = sum(y_sub == 1L),
      Clase_0_Autoconsumo  = sum(y_sub == 0L),
      Pct_Vende_Muestral   = round(mean(y_sub) * 100, 2),
      Pct_Vende_Ponderado  = round(sum(y_sub * w_sub, na.rm = TRUE) / sum(w_sub, na.rm = TRUE) * 100, 2),
      Traslape_UA_Anterior = 0L,
      Cols_LGB             = length(VARS_PREDICTORAS),
      Cols_GLM             = n_cols_glm,
      stringsAsFactors     = FALSE
    )
  }

  df_aud_part <- rbind(
    resumen_part(idx_train, "1. Train (2015-2023)"),
    resumen_part(idx_valid, "2. Validation Out-of-Time (2024)"),
    resumen_part(idx_test,  "3. Test Hold-out Out-of-Time (2025)"),
    do.call(rbind, aud_rolling_rows)
  )
  write.csv(df_aud_part, ruta_aud_part, row.names = FALSE, fileEncoding = "UTF-8")

  rm(df); gc(verbose = FALSE)

  t_tot <- round(as.numeric(difftime(Sys.time(), t0, units = "secs")), 2)
  tamanos_mb <- round(file.info(c(
    ruta_lgb_train, ruta_lgb_valid, ruta_lgb_test,
    ruta_glm_data, ruta_rolling_folds
  ))$size / (1024^2), 2)

  cat(sprintf("\nParticion modular completada en %s s | Total RDS comprimidos: %.2f MB (vs 827.90 MB previos).\n",
              t_tot, sum(tamanos_mb)))
  print(df_aud_part[, c("Conjunto", "Filas", "Pct_Vende_Muestral", "Cols_LGB", "Cols_GLM")], row.names = FALSE)

  c(
    lgb_train           = ruta_lgb_train,
    lgb_valid           = ruta_lgb_valid,
    lgb_test            = ruta_lgb_test,
    glm_data            = ruta_glm_data,
    rolling_folds       = ruta_rolling_folds,
    auditoria_particion = ruta_aud_part
  )
}
