# ==============================================================================
# PROYECTO: Ciencia de Datos - Encuesta Nacional Agropecuaria (ENA 2015-2025)
# SCRIPT:   06a_calcular_shap.R
# OBJETIVO: Calculo desacoplado de interpretabilidad SHAP exacta en log-odds
#           bajo limite de 8 hilos de CPU y < 2.5 GB de RAM:
#           1) TreeSHAP nativo en C++ (LightGBM 4.7.0 y XGBoost 3.2.1.1) sobre
#              100% de Test 2025 (158,721 filas), con candado de aditividad
#              (< 1e-4) en las primeras 500 filas.
#           2) Linear SHAP exacto agrupado por variable original para
#              ElasticNet (Completo 27v y Ex-Ante 23v) en Test 2025 sin
#              densificar X_mm_test.
#           3) Estabilidad del ranking SHAP por correlacion de Spearman entre
#              familias de modelos (Test 2025) y entre periodos temporales
#              (Train muestra estratificada 100k, Valid 50k, Test 158,721).
#           4) Curvas de dependencia no lineal, umbrales SHAP = 0, perfiles por
#              REGION/CODIGO y artefacto RDS compacto para 06b y R/07.
# ==============================================================================

Sys.setenv(OMP_NUM_THREADS = "8", OPENBLAS_NUM_THREADS = "8", MKL_NUM_THREADS = "8")
if (requireNamespace("data.table", quietly = TRUE)) {
  data.table::setDTthreads(8L)
}

library(Matrix)
library(glmnet)
library(lightgbm)
library(xgboost)

# ------------------------------------------------------------------------------
# 1. UTILIDADES DE LOGGING EN VIVO, MUESTREO ESTRATIFICADO, PESOS Y ETIQUETAS
# ------------------------------------------------------------------------------

crear_logger_06a <- function(log_file) {
  dir.create(dirname(log_file), showWarnings = FALSE, recursive = TRUE)
  cat(sprintf("[%s] === INICIO MODULO 06a (SHAP) ===\n", format(Sys.time(), "%Y-%m-%d %H:%M:%S")),
      file = log_file, append = FALSE)
  function(msg) {
    linea <- sprintf("[%s] %s", format(Sys.time(), "%Y-%m-%d %H:%M:%S"), msg)
    cat(linea, "\n")
    utils::flush.console()
    cat(linea, "\n", file = log_file, append = TRUE)
    invisible(linea)
  }
}

muestrear_estratificado_06a <- function(clave_est, n_obj, seed = 2025L) {
  stopifnot(!anyNA(clave_est), length(clave_est) >= n_obj)
  set.seed(seed)
  n_tot <- length(clave_est)
  if (n_obj >= n_tot) return(seq_len(n_tot))

  grps  <- split(seq_len(n_tot), clave_est)
  sizes <- lengths(grps)
  raw_k <- as.numeric(n_obj) * as.numeric(sizes) / as.numeric(n_tot)
  k_int <- floor(raw_k)
  # Garantizar al menos 1 observacion en cada estrato no vacio
  k_int <- pmax(1L, pmin(sizes, as.integer(k_int)))

  # Ajustar exactamente a n_obj repartiendo resto por mayores residuos fraccionarios
  diff_k <- as.integer(n_obj - sum(k_int))
  if (diff_k > 0L) {
    rem  <- raw_k - floor(raw_k)
    cand <- which(k_int < sizes)
    ord  <- cand[order(rem[cand], decreasing = TRUE)]
    add_i <- ord[seq_len(diff_k)]
    k_int[add_i] <- k_int[add_i] + 1L
  } else if (diff_k < 0L) {
    rem  <- raw_k - floor(raw_k)
    cand <- which(k_int > 1L)
    ord  <- cand[order(rem[cand], decreasing = FALSE)]
    sub_i <- ord[seq_len(-diff_k)]
    k_int[sub_i] <- k_int[sub_i] - 1L
  }

  idx <- unlist(Map(function(g, k) sample(g, size = k, replace = FALSE), grps, k_int), use.names = FALSE)
  idx <- sort(idx)
  stopifnot(length(idx) == n_obj, length(unique(idx)) == n_obj)
  idx
}

w_quantile_06a <- function(x, w, probs = c(0.25, 0.50, 0.75)) {
  ok <- !is.na(x) & !is.na(w) & w > 0
  if (!any(ok)) return(rep(NA_real_, length(probs)))
  x <- x[ok]; w <- w[ok]
  ord <- order(x)
  x <- x[ord]; w <- w[ord]
  cw <- cumsum(w) / sum(w)
  vapply(probs, function(p) {
    idx <- which(cw >= p)[1L]
    if (is.na(idx)) x[length(x)] else x[idx]
  }, numeric(1L))
}

decodificar_cat_06a <- function(x_int, col_name, cat_rules) {
  rule_vec <- cat_rules[[col_name]]
  inv <- stats::setNames(names(rule_vec), as.character(as.integer(rule_vec)))
  res <- rep(NA_character_, length(x_int))
  ok  <- !is.na(x_int)
  if (any(ok)) {
    res[ok] <- unname(inv[as.character(as.integer(x_int[ok]))])
  }
  res
}

etiquetar_nivel_inei_06a <- function(col_name, codigos) {
  mapa <- if (col_name %in% names(ETIQUETAS_INEI)) {
    ETIQUETAS_INEI[[col_name]]
  } else if (col_name %in% VARS_BIN_12) {
    ETIQUETAS_INEI$BIN_12
  } else if (col_name %in% VARS_BIN_01) {
    ETIQUETAS_INEI$BIN_01
  } else {
    NULL
  }

  vapply(codigos, function(cd) {
    if (is.na(cd) || cd == "NA") return("NA (Ausente)")
    if (!is.null(mapa) && cd %in% names(mapa)) {
      paste0(cd, ": ", mapa[[cd]])
    } else {
      as.character(cd)
    }
  }, character(1L))
}

calcular_direccion_shap_06a <- function(var_name, x_col, shap_col, w, cat_rules) {
  m_abs <- sum(w * abs(shap_col)) / sum(w)
  if (is.na(m_abs) || m_abs < 1e-8) return("Sin efecto (SHAP = 0)")

  if (var_name %in% VARS_NUMERICAS) {
    ok <- !is.na(x_col) & !is.na(shap_col) & !is.na(w) & w > 0
    if (sum(ok) < 20L || stats::sd(x_col[ok]) == 0 || stats::sd(shap_col[ok]) == 0) {
      return("No evaluable")
    }
    idx_ok <- which(ok)
    if (length(idx_ok) > 40000L) {
      set.seed(SEMILLA_GLOBAL)
      idx_ok <- sample(idx_ok, 40000L)
    }
    rho <- suppressWarnings(stats::cor(x_col[idx_ok], shap_col[idx_ok], method = "spearman"))
    if (is.na(rho)) return("No lineal / mixto")
    if (rho >= 0.05)  return("+ Mayor valor impulsa venta")
    if (rho <= -0.05) return("- Mayor valor asocia a autoconsumo")
    return("No lineal / mixto")
  }

  if (var_name %in% VARS_BIN_12) {
    cod <- decodificar_cat_06a(x_col, var_name, cat_rules)
    i1 <- which(cod == "1")
    i2 <- which(cod == "2")
    if (length(i1) == 0L || length(i2) == 0L) return("Efecto categórico")
    m1 <- sum(w[i1] * shap_col[i1]) / sum(w[i1])
    m2 <- sum(w[i2] * shap_col[i2]) / sum(w[i2])
    if (var_name == "CODIGO") {
      return(if (m2 > m1) "+ Empresa Agropecuaria impulsa venta" else "+ Persona Natural impulsa venta")
    }
    return(if (m1 > m2) "+ Sí (cód. 1) impulsa venta" else "- Sí (cód. 1) asocia a autoconsumo")
  }

  if (var_name %in% VARS_BIN_01) {
    cod <- decodificar_cat_06a(x_col, var_name, cat_rules)
    i1 <- which(cod == "1")
    i0 <- which(cod == "0")
    if (length(i1) == 0L || length(i0) == 0L) return("Efecto categórico")
    m1 <- sum(w[i1] * shap_col[i1]) / sum(w[i1])
    m0 <- sum(w[i0] * shap_col[i0]) / sum(w[i0])
    return(if (m1 > m0) "+ Sí (cód. 1) impulsa venta" else "- Sí (cód. 1) asocia a autoconsumo")
  }

  "Efecto categórico multiclase"
}

construir_tabla_importancia_06a <- function(modelo, familia, escenario, vars,
                                            mean_pond, mean_muest, direcciones) {
  tot_p <- sum(mean_pond)
  pct_p <- if (tot_p > 0) 100.0 * mean_pond / tot_p else rep(0.0, length(mean_pond))
  df <- data.frame(
    Modelo               = modelo,
    Familia              = familia,
    Escenario            = escenario,
    variable             = vars,
    etiqueta             = unname(ETIQUETAS_VARIABLES[vars]),
    mean_abs_shap_pond   = round(mean_pond, 6),
    pct_importancia_pond = round(pct_p, 3),
    mean_abs_shap_muest  = round(mean_muest, 6),
    rank_pond            = rank(-mean_pond, ties.method = "min"),
    rank_muest           = rank(-mean_muest, ties.method = "min"),
    direccion_efecto     = unname(direcciones[vars]),
    stringsAsFactors     = FALSE
  )
  df[order(df$rank_pond, -df$mean_abs_shap_pond), ]
}

calc_estabilidad_par_06a <- function(tipo, escenario_o_modelo, comp_label, v1, v2) {
  stopifnot(identical(names(v1), names(v2)))
  n_v <- length(v1)
  ct  <- suppressWarnings(stats::cor.test(v1, v2, method = "spearman", exact = FALSE))
  top5_1  <- names(sort(v1, decreasing = TRUE))[seq_len(min(5L, n_v))]
  top5_2  <- names(sort(v2, decreasing = TRUE))[seq_len(min(5L, n_v))]
  top10_1 <- names(sort(v1, decreasing = TRUE))[seq_len(min(10L, n_v))]
  top10_2 <- names(sort(v2, decreasing = TRUE))[seq_len(min(10L, n_v))]
  ov5  <- length(intersect(top5_1, top5_2))
  ov10 <- length(intersect(top10_1, top10_2))
  data.frame(
    Tipo_Estabilidad   = tipo,
    Modelo_o_Escenario = escenario_o_modelo,
    Comparacion        = comp_label,
    N_Vars             = n_v,
    Spearman_Rho       = round(unname(ct$estimate), 4),
    P_Valor            = signif(ct$p.value, 4),
    Overlap_Top5       = ov5,
    Overlap_Top10      = ov10,
    Overlap_Top5_Pct   = round(100.0 * ov5 / min(5L, n_v), 1),
    Overlap_Top10_Pct  = round(100.0 * ov10 / min(10L, n_v), 1),
    stringsAsFactors   = FALSE
  )
}

extraer_dependencia_variable_06a <- function(modelo_id, escenario, var_name,
                                             x_col, shap_col, y_vec, w_vec,
                                             cat_rules, n_bins = 20L) {
  etiq_var <- ETIQUETAS_VARIABLES[[var_name]]

  if (var_name %in% VARS_NUMERICAS) {
    is_na  <- is.na(x_col)
    x_ok   <- x_col[!is_na]
    idx_ok <- which(!is_na)

    prop_zero <- mean(x_ok == 0)
    bin_ord   <- rep(NA_integer_, length(x_col))
    bin_lbl   <- rep(NA_character_, length(x_col))

    cur_ord <- 1L
    if (prop_zero >= 0.05) {
      iz <- idx_ok[x_ok == 0]
      bin_ord[iz] <- cur_ord
      bin_lbl[iz] <- "0 (Exacto)"
      cur_ord <- cur_ord + 1L
      ip <- idx_ok[x_ok > 0]
    } else {
      ip <- idx_ok
    }

    if (length(ip) > 0L) {
      xp  <- x_col[ip]
      n_q <- if (prop_zero >= 0.05) max(10L, n_bins - 1L) else n_bins
      qs  <- unique(as.numeric(stats::quantile(xp, probs = seq(0, 1, length.out = n_q + 1L), na.rm = TRUE)))
      if (length(qs) >= 3L) {
        g <- as.integer(cut(xp, breaks = qs, include.lowest = TRUE, labels = FALSE))
      } else {
        g <- as.integer(factor(xp))
      }
      for (gg in sort(unique(g))) {
        sel <- ip[g == gg]
        bin_ord[sel] <- cur_ord
        bin_lbl[sel] <- sprintf("Q%02d [%.2f, %.2f]", cur_ord, min(x_col[sel]), max(x_col[sel]))
        cur_ord <- cur_ord + 1L
      }
    }

    if (any(is_na)) {
      bin_ord[is_na] <- 999L
      bin_lbl[is_na] <- "NA (Ausente)"
    }

    rows <- lapply(sort(unique(bin_ord)), function(bo) {
      ix    <- which(bin_ord == bo)
      wb    <- w_vec[ix]; sb <- shap_col[ix]; yb <- y_vec[ix]; xb <- x_col[ix]
      w_tot <- sum(wb)
      qs_s  <- w_quantile_06a(sb, wb, probs = c(0.25, 0.50, 0.75))
      x_med <- if (bo == 999L) NA_real_ else w_quantile_06a(xb, wb, probs = 0.50)

      data.frame(
        Modelo           = modelo_id,
        Escenario        = escenario,
        variable         = var_name,
        etiqueta         = etiq_var,
        tipo_variable    = "Numerica",
        orden_bin        = bo,
        n                = length(ix),
        peso_total       = round(w_tot, 2),
        valor_x          = bin_lbl[ix[1L]],
        valor_x_num      = if (is.na(x_med)) NA_real_ else round(x_med, 4),
        shap_media_pond  = round(sum(wb * sb) / w_tot, 5),
        shap_p25         = round(qs_s[1L], 5),
        shap_p75         = round(qs_s[3L], 5),
        tasa_venta_obs   = round(sum(wb * yb) / w_tot, 4),
        stringsAsFactors = FALSE
      )
    })
    df_out <- do.call(rbind, rows)

    df_num <- df_out[!is.na(df_out$valor_x_num), , drop = FALSE]
    df_num <- df_num[order(df_num$valor_x_num), , drop = FALSE]
    cruce_x   <- NA_real_
    cruce_dir <- "Sin cruce cero monotono"

    if (nrow(df_num) >= 2L) {
      s_vec  <- df_num$shap_media_pond
      x_vec  <- df_num$valor_x_num
      idx_np <- which(s_vec[-length(s_vec)] < 0 & s_vec[-1L] >= 0)
      if (length(idx_np) > 0L) {
        k_sel <- idx_np[1L]
        for (k in idx_np) {
          if (k + 1L == length(s_vec) || s_vec[min(length(s_vec), k + 2L)] >= 0) {
            k_sel <- k
            break
          }
        }
        x1 <- x_vec[k_sel]; x2 <- x_vec[k_sel + 1L]
        s1 <- s_vec[k_sel]; s2 <- s_vec[k_sel + 1L]
        frac <- (0.0 - s1) / (s2 - s1)
        if (x1 >= 0 && x2 > x1 && (x2 / max(x1, 1e-4) > 3.0)) {
          cruce_x <- expm1(log1p(x1) + frac * (log1p(x2) - log1p(x1)))
        } else {
          cruce_x <- x1 + frac * (x2 - x1)
        }
        cruce_dir <- "Negativo -> Positivo (Autoconsumo -> Mercado)"
      } else {
        idx_pn <- which(s_vec[-length(s_vec)] >= 0 & s_vec[-1L] < 0)
        if (length(idx_pn) > 0L) {
          k_sel <- idx_pn[1L]
          x1 <- x_vec[k_sel]; x2 <- x_vec[k_sel + 1L]
          s1 <- s_vec[k_sel]; s2 <- s_vec[k_sel + 1L]
          frac <- (0.0 - s1) / (s2 - s1)
          cruce_x   <- x1 + frac * (x2 - x1)
          cruce_dir <- "Positivo -> Negativo (Mercado -> Autoconsumo)"
        }
      }
    }

    df_out$umbral_cruce_cero <- if (is.na(cruce_x)) NA_real_ else round(cruce_x, 4)
    df_out$tipo_cruce_cero   <- cruce_dir
    return(df_out)
  }

  # Variable categorica
  cod_raw <- decodificar_cat_06a(x_col, var_name, cat_rules)
  cod_grp <- ifelse(is.na(cod_raw), "NA", cod_raw)
  u_cods  <- sort(unique(cod_grp))
  is_na_c <- (u_cods == "NA")
  u_num   <- suppressWarnings(as.integer(u_cods[!is_na_c]))
  if (!anyNA(u_num)) {
    u_cods <- c(u_cods[!is_na_c][order(u_num)], u_cods[is_na_c])
  }

  rows <- lapply(seq_along(u_cods), function(k) {
    cd <- u_cods[k]
    ix <- which(cod_grp == cd)
    wb <- w_vec[ix]; sb <- shap_col[ix]; yb <- y_vec[ix]
    w_tot <- sum(wb)
    qs_s  <- w_quantile_06a(sb, wb, probs = c(0.25, 0.50, 0.75))
    sm    <- sum(wb * sb) / w_tot

    data.frame(
      Modelo            = modelo_id,
      Escenario         = escenario,
      variable          = var_name,
      etiqueta          = etiq_var,
      tipo_variable     = "Categorica",
      orden_bin         = k,
      n                 = length(ix),
      peso_total        = round(w_tot, 2),
      valor_x           = etiquetar_nivel_inei_06a(var_name, cd),
      valor_x_num       = NA_real_,
      shap_media_pond   = round(sm, 5),
      shap_p25          = round(qs_s[1L], 5),
      shap_p75          = round(qs_s[3L], 5),
      tasa_venta_obs    = round(sum(wb * yb) / w_tot, 4),
      umbral_cruce_cero = NA_real_,
      tipo_cruce_cero   = if (sm >= 0) "Positivo (Impulsa mercado)" else "Negativo (Autoconsumo)",
      stringsAsFactors  = FALSE
    )
  })
  do.call(rbind, rows)
}

# ------------------------------------------------------------------------------
# 2. FUNCION MAESTRA DEL TARGET `out_06a`
# ------------------------------------------------------------------------------

ejecutar_06a_calcular_shap <- function(
  ruta_lgb_train  = "data/processed/split_lgb_train.rds",
  ruta_lgb_valid  = "data/processed/split_lgb_valid.rds",
  ruta_lgb_test   = "data/processed/split_lgb_test.rds",
  ruta_glm_data   = "data/processed/split_glm_data.rds",
  ruta_lgb_full   = "models/lgb_completo.rds",
  ruta_lgb_ex     = "models/lgb_ex_ante.rds",
  ruta_xgb_full   = "models/xgb_completo.ubj",
  ruta_xgb_ex     = "models/xgb_ex_ante.ubj",
  ruta_enet_full  = "models/enet_completo.rds",
  ruta_enet_ex    = "models/enet_ex_ante.rds",
  ruta_test_preds = "data/processed/test2025_predicciones_6modelos.rds",
  dir_res_07      = "results/07_shap_y_graficos",
  ruta_shap_rds   = "data/processed/shap_test2025_lgb_completo_y_exante.rds",
  n_muestra_train = 100000L,
  n_muestra_valid = 50000L,
  n_beeswarm      = 15000L,
  chunk_pred      = 40000L
) {
  # Limite duro de CPU a 8 hilos
  Sys.setenv(OMP_NUM_THREADS = "8", OPENBLAS_NUM_THREADS = "8", MKL_NUM_THREADS = "8")
  if (requireNamespace("data.table", quietly = TRUE)) {
    data.table::setDTthreads(8L)
  }
  set.seed(SEMILLA_GLOBAL)
  t0 <- Sys.time()

  rutas_req <- c(
    ruta_lgb_train, ruta_lgb_valid, ruta_lgb_test, ruta_glm_data,
    ruta_lgb_full, ruta_lgb_ex, ruta_xgb_full, ruta_xgb_ex,
    ruta_enet_full, ruta_enet_ex, ruta_test_preds
  )
  for (p in rutas_req) {
    if (!file.exists(p)) stop(sprintf("No se encontro el insumo requerido: '%s'.", p))
  }

  dir.create(dir_res_07, showWarnings = FALSE, recursive = TRUE)
  dir.create(dirname(ruta_shap_rds), showWarnings = FALSE, recursive = TRUE)

  ruta_log <- file.path(dir_res_07, "progreso_06a.log")
  log_paso <- crear_logger_06a(ruta_log)
  log_paso("Configuracion CPU: OMP/OPENBLAS/MKL/DT/LGB/XGB = 8 hilos | RAM objetivo < 2.5 GB")

  # ----------------------------------------------------------------------------
  # FASE 1: CARGA LIGERA Y MUESTRAS ESTRATIFICADAS POR REGION x CODIGO
  # ----------------------------------------------------------------------------
  log_paso("Fase 1/5: Cargando splits y construyendo muestras estratificadas REGION x CODIGO (Train=100k, Valid=50k, Test=100%)...")

  # Train -> extraer solo 100,000 filas estratificadas por REGION x CODIGO y liberar 943k
  tr_obj    <- readRDS(ruta_lgb_train)
  cat_rules <- tr_obj$cat_rules
  reg_tr    <- decodificar_cat_06a(tr_obj$X_train_lgb[, "REGION"], "REGION", cat_rules)
  cod_tr    <- decodificar_cat_06a(tr_obj$X_train_lgb[, "CODIGO"], "CODIGO", cat_rules)
  stopifnot(!anyNA(reg_tr), !anyNA(cod_tr))
  est_tr    <- paste0("R", reg_tr, "_C", cod_tr)
  idx_tr_s  <- muestrear_estratificado_06a(est_tr, n_obj = n_muestra_train, seed = SEMILLA_GLOBAL)
  X_train_s <- tr_obj$X_train_lgb[idx_tr_s, , drop = FALSE]
  w_train_s <- as.numeric(tr_obj$w_train[idx_tr_s])
  rm(tr_obj, reg_tr, cod_tr, est_tr, idx_tr_s); gc(verbose = FALSE)
  log_paso(sprintf("   Train muestreado estratificado: %d filas x %d cols (0 NA en REGION x CODIGO)", nrow(X_train_s), ncol(X_train_s)))

  # Valid -> extraer solo 50,000 filas estratificadas por REGION x CODIGO y liberar 165k
  va_obj    <- readRDS(ruta_lgb_valid)
  reg_va    <- as.character(va_obj$meta_valid$REGION)
  cod_va    <- as.character(va_obj$meta_valid$CODIGO)
  stopifnot(!anyNA(reg_va), !anyNA(cod_va))
  est_va    <- paste0("R", reg_va, "_C", cod_va)
  idx_va_s  <- muestrear_estratificado_06a(est_va, n_obj = n_muestra_valid, seed = SEMILLA_GLOBAL)
  X_valid_s <- va_obj$X_valid_lgb[idx_va_s, , drop = FALSE]
  w_valid_s <- as.numeric(va_obj$w_valid[idx_va_s])
  rm(va_obj, reg_va, cod_va, est_va, idx_va_s); gc(verbose = FALSE)
  log_paso(sprintf("   Valid muestreado estratificado: %d filas x %d cols (0 NA en REGION x CODIGO)", nrow(X_valid_s), ncol(X_valid_s)))

  # Test -> 100% (158,721 filas) + indice Beeswarm 15k estratificado por REGION x CODIGO
  te_obj    <- readRDS(ruta_lgb_test)
  X_test    <- te_obj$X_test_lgb
  y_test    <- as.integer(te_obj$y_test)
  w_test    <- as.numeric(te_obj$w_test)
  meta_test <- te_obj$meta_test
  rm(te_obj); gc(verbose = FALSE)

  reg_te <- as.character(meta_test$REGION)
  cod_te <- as.character(meta_test$CODIGO)
  stopifnot(
    nrow(X_test) == 158721L,
    identical(colnames(X_test), VARS_PREDICTORAS),
    !anyNA(reg_te), !anyNA(cod_te),
    identical(decodificar_cat_06a(X_test[, "REGION"], "REGION", cat_rules), reg_te),
    identical(decodificar_cat_06a(X_test[, "CODIGO"], "CODIGO", cat_rules), cod_te)
  )
  est_te           <- paste0("R", reg_te, "_C", cod_te)
  idx_beeswarm_15k <- muestrear_estratificado_06a(est_te, n_obj = n_beeswarm, seed = SEMILLA_GLOBAL)
  rm(reg_te, cod_te, est_te)
  log_paso(sprintf("   Test 2025 completo cargado: %d filas | idx_beeswarm_15k (%d filas) listo", nrow(X_test), length(idx_beeswarm_15k)))

  # Primeras 500 filas de Test 2025 para candado obligatorio de aditividad
  idx_chk <- seq_len(500L)

  imp_test_list    <- list()
  imp_pond_test    <- list()
  imp_pond_valid   <- list()
  imp_pond_train   <- list()
  verif_aditividad <- numeric(0)
  tiempos_modelos  <- numeric(0)

  shap_lgb_full_test <- NULL
  bias_lgb_full_test <- NULL
  shap_lgb_ex_test   <- NULL
  bias_lgb_ex_test   <- NULL

  # ----------------------------------------------------------------------------
  # FASE 2: TreeSHAP NATIVO EN C++ (4 MODELOS GBDT A 8 HILOS CON CHUNKS)
  # ----------------------------------------------------------------------------
  log_paso("Fase 2/5: Calculando TreeSHAP nativo (LightGBM y XGBoost) a 8 hilos...")

  predecir_shap_en_bloques <- function(pred_fn, X_mat, p_cols, etiqueta_log) {
    n_tot <- nrow(X_mat)
    out   <- matrix(0.0, nrow = n_tot, ncol = p_cols + 1L)
    n_blk <- ceiling(n_tot / chunk_pred)
    blk_i <- 0L
    for (s_i in seq(1L, n_tot, by = chunk_pred)) {
      blk_i <- blk_i + 1L
      e_i   <- min(n_tot, s_i + chunk_pred - 1L)
      t_b   <- Sys.time()
      out[s_i:e_i, ] <- pred_fn(X_mat[s_i:e_i, , drop = FALSE])
      log_paso(sprintf("      %s bloque %d/%d (filas %d-%d) en %.1f s",
                       etiqueta_log, blk_i, n_blk, s_i, e_i,
                       as.numeric(difftime(Sys.time(), t_b, units = "secs"))))
    }
    out
  }

  acumular_mean_abs_en_bloques <- function(pred_fn, X_mat, w_vec, p_cols, etiqueta_log) {
    n_tot <- nrow(X_mat)
    sum_w <- numeric(p_cols)
    n_blk <- ceiling(n_tot / chunk_pred)
    blk_i <- 0L
    for (s_i in seq(1L, n_tot, by = chunk_pred)) {
      blk_i <- blk_i + 1L
      e_i   <- min(n_tot, s_i + chunk_pred - 1L)
      t_b   <- Sys.time()
      sh_b  <- pred_fn(X_mat[s_i:e_i, , drop = FALSE])
      sum_w <- sum_w + as.numeric(crossprod(w_vec[s_i:e_i], abs(sh_b[, seq_len(p_cols), drop = FALSE])))
      rm(sh_b)
      log_paso(sprintf("      %s bloque %d/%d (filas %d-%d) en %.1f s",
                       etiqueta_log, blk_i, n_blk, s_i, e_i,
                       as.numeric(difftime(Sys.time(), t_b, units = "secs"))))
    }
    sum_w / sum(w_vec)
  }

  procesar_gbdt_06a <- function(id_m, familia, escenario, ruta_mod, cols) {
    t_m    <- Sys.time()
    p_cols <- length(cols)
    log_paso(sprintf("-> Iniciando [%s] (%s, %d vars)...", id_m, familia, p_cols))

    if (familia == "LightGBM") {
      bst <- readRDS(ruta_mod)
      bi  <- as.integer(bst$best_iter)
      pred_shap_fn <- function(X_sub) {
        stats::predict(bst, newdata = X_sub, num_iteration = bi,
                       type = "contrib", params = list(num_threads = 8L))
      }
      pred_raw_fn <- function(X_sub) {
        as.numeric(stats::predict(bst, newdata = X_sub, num_iteration = bi,
                                  type = "raw", params = list(num_threads = 8L)))
      }
    } else {
      bst <- xgboost::xgb.load(ruta_mod)
      if (exists("xgb.model.parameters<-", envir = asNamespace("xgboost"))) {
        xgboost::xgb.model.parameters(bst) <- list(nthread = 8L)
      } else if (exists("xgb.parameters<-", envir = asNamespace("xgboost"))) {
        xgboost::xgb.parameters(bst) <- list(nthread = 8L)
      }
      pred_shap_fn <- function(X_sub) {
        dmat <- xgboost::xgb.DMatrix(data = X_sub, missing = NA, nthread = 8L)
        out  <- stats::predict(bst, newdata = dmat, predcontrib = TRUE)
        rm(dmat)
        out
      }
      pred_raw_fn <- function(X_sub) {
        dmat <- xgboost::xgb.DMatrix(data = X_sub, missing = NA, nthread = 8L)
        out  <- as.numeric(stats::predict(bst, newdata = dmat, outputmargin = TRUE))
        rm(dmat)
        out
      }
    }

    # 2a. Candado obligatorio de aditividad en las primeras 500 filas de Test 2025
    X_chk   <- X_test[idx_chk, cols, drop = FALSE]
    sh_chk  <- pred_shap_fn(X_chk)
    raw_chk <- pred_raw_fn(X_chk)
    err_add <- max(abs(rowSums(sh_chk) - raw_chk))
    stopifnot(ncol(sh_chk) == (p_cols + 1L), err_add < 1e-4)
    verif_aditividad[[id_m]] <<- err_add
    log_paso(sprintf("   [%s] Candado aditividad (500 filas Test25) OK: max|diff| = %.2e (< 1e-4)", id_m, err_add))
    rm(X_chk, sh_chk, raw_chk)

    # 2b. Test 2025 completo (158,721 filas)
    X_te_sub <- X_test[, cols, drop = FALSE]
    sh_te    <- predecir_shap_en_bloques(pred_shap_fn, X_te_sub, p_cols, paste0(id_m, " [Test 2025 158.7k]"))
    bias_te  <- sh_te[, p_cols + 1L]
    sh_te_f  <- sh_te[, seq_len(p_cols), drop = FALSE]
    colnames(sh_te_f) <- cols
    rm(sh_te)

    m_pond_te  <- as.numeric(crossprod(w_test, abs(sh_te_f))) / sum(w_test)
    m_muest_te <- colMeans(abs(sh_te_f))
    names(m_pond_te)  <- cols
    names(m_muest_te) <- cols

    dirs_te <- vapply(cols, function(vn) {
      calcular_direccion_shap_06a(vn, X_te_sub[, vn], sh_te_f[, vn], w_test, cat_rules)
    }, character(1L))

    imp_test_list[[id_m]] <<- construir_tabla_importancia_06a(
      modelo = id_m, familia = familia, escenario = escenario, vars = cols,
      mean_pond = m_pond_te, mean_muest = m_muest_te, direcciones = dirs_te
    )
    imp_pond_test[[id_m]] <<- m_pond_te

    if (id_m == "LightGBM_Completo") {
      shap_lgb_full_test <<- sh_te_f
      bias_lgb_full_test <<- if (max(abs(bias_te - bias_te[1L])) < 1e-8) bias_te[1L] else bias_te
    } else if (id_m == "LightGBM_Ex_Ante") {
      shap_lgb_ex_test <<- sh_te_f
      bias_lgb_ex_test <<- if (max(abs(bias_te - bias_te[1L])) < 1e-8) bias_te[1L] else bias_te
    }
    rm(X_te_sub, sh_te_f, bias_te); gc(verbose = FALSE)

    # 2c. Valid 2024 (muestra estratificada 50,000 filas)
    m_pond_va <- acumular_mean_abs_en_bloques(
      pred_shap_fn, X_valid_s[, cols, drop = FALSE], w_valid_s, p_cols,
      paste0(id_m, " [Valid 2024 50k]")
    )
    names(m_pond_va) <- cols
    imp_pond_valid[[id_m]] <<- m_pond_va
    gc(verbose = FALSE)

    # 2d. Train 2015-2023 (muestra estratificada 100,000 filas)
    m_pond_tr <- acumular_mean_abs_en_bloques(
      pred_shap_fn, X_train_s[, cols, drop = FALSE], w_train_s, p_cols,
      paste0(id_m, " [Train 15-23 100k]")
    )
    names(m_pond_tr) <- cols
    imp_pond_train[[id_m]] <<- m_pond_tr

    rm(bst); gc(verbose = FALSE)
    dur_m <- round(as.numeric(difftime(Sys.time(), t_m, units = "secs")), 1)
    tiempos_modelos[[id_m]] <<- dur_m
    log_paso(sprintf("<- Completado [%s] en %.1f s (%.2f min)", id_m, dur_m, dur_m / 60))
  }

  procesar_gbdt_06a("LightGBM_Completo", "LightGBM", "Completo", ruta_lgb_full, VARS_PREDICTORAS)
  procesar_gbdt_06a("LightGBM_Ex_Ante",  "LightGBM", "Ex_Ante",  ruta_lgb_ex,   VARS_EX_ANTE)
  procesar_gbdt_06a("XGBoost_Completo",  "XGBoost",  "Completo", ruta_xgb_full, VARS_PREDICTORAS)
  procesar_gbdt_06a("XGBoost_Ex_Ante",   "XGBoost",  "Ex_Ante",  ruta_xgb_ex,   VARS_EX_ANTE)

  rm(X_train_s, w_train_s, X_valid_s, w_valid_s); gc(verbose = FALSE)

  # ----------------------------------------------------------------------------
  # FASE 3: LINEAR SHAP EXACTO AGRUPADO POR VARIABLE (ElasticNet EN TEST 2025)
  # ----------------------------------------------------------------------------
  log_paso("Fase 3/5: Calculando Linear SHAP exacto agrupado (ElasticNet Completo y Ex-Ante en Test 2025)...")

  glm_obj      <- readRDS(ruta_glm_data)
  base_test_df <- glm_obj$base_test_df
  rm(glm_obj); gc(verbose = FALSE)

  procesar_enet_06a <- function(id_m, escenario, ruta_en, vars_orig) {
    t_m <- Sys.time()
    en  <- readRDS(ruta_en)

    # Mismo preprocesamiento verificado en R/05 (sin densificar X_mm_te)
    X_mm_full <- Matrix::sparse.model.matrix(~ ., data = base_test_df[, en$cols_df, drop = FALSE])
    assign_v  <- attr(X_mm_full, "assign")[-1L]
    X_mm_te   <- X_mm_full[, -1L, drop = FALSE]
    rm(X_mm_full)

    stopifnot(
      identical(colnames(X_mm_te), en$colnames_mm),
      length(assign_v) == ncol(X_mm_te)
    )

    # Mapear cada columna dispersa (dummies + flags _isNA) a su variable original
    var_parent <- sub("_isNA$", "", en$cols_df[assign_v])
    stopifnot(all(var_parent %in% vars_orig))

    cf   <- as.matrix(stats::coef(en$modelo_glmnet, s = en$lambda_opt))
    b0   <- as.numeric(cf[1L, 1L])
    beta <- as.numeric(cf[-1L, 1L])
    names(beta) <- rownames(cf)[-1L]
    stopifnot(identical(names(beta), colnames(X_mm_te)))

    # Media ponderada por columna sobre la matriz dispersa (sin densificar)
    w_norm  <- w_test / sum(w_test)
    x_bar_w <- as.numeric(Matrix::crossprod(X_mm_te, w_norm))

    # Sumar dummies por observacion i dentro de cada variable original v:
    # Phi_{iv} = sum_{k in v} beta_k * (x_{ik} - x_bar_{k,w})
    p_orig <- length(vars_orig)
    Phi_en <- matrix(0.0, nrow = nrow(X_mm_te), ncol = p_orig, dimnames = list(NULL, vars_orig))
    for (j in seq_len(p_orig)) {
      v  <- vars_orig[j]
      ks <- which(var_parent == v)
      if (length(ks) > 0L) {
        Phi_en[, j] <- as.numeric(X_mm_te[, ks, drop = FALSE] %*% beta[ks]) - sum(beta[ks] * x_bar_w[ks])
      }
    }

    # Candado de aditividad sobre las primeras 500 filas de Test 2025
    base_en <- b0 + sum(beta * x_bar_w)
    raw_lp  <- as.numeric(stats::predict(en$modelo_glmnet, newx = X_mm_te[idx_chk, , drop = FALSE],
                                         s = en$lambda_opt, type = "link"))
    err_en  <- max(abs((rowSums(Phi_en[idx_chk, , drop = FALSE]) + base_en) - raw_lp))
    stopifnot(err_en < 1e-4)
    verif_aditividad[[id_m]] <<- err_en

    m_pond  <- as.numeric(crossprod(w_test, abs(Phi_en))) / sum(w_test)
    m_muest <- colMeans(abs(Phi_en))
    names(m_pond)  <- vars_orig
    names(m_muest) <- vars_orig

    X_te_orig <- X_test[, vars_orig, drop = FALSE]
    dirs_en <- vapply(vars_orig, function(vn) {
      calcular_direccion_shap_06a(vn, X_te_orig[, vn], Phi_en[, vn], w_test, cat_rules)
    }, character(1L))

    imp_test_list[[id_m]] <<- construir_tabla_importancia_06a(
      modelo = id_m, familia = "ElasticNet", escenario = escenario, vars = vars_orig,
      mean_pond = m_pond, mean_muest = m_muest, direcciones = dirs_en
    )
    imp_pond_test[[id_m]] <<- m_pond

    rm(en, X_mm_te, Phi_en, X_te_orig); gc(verbose = FALSE)
    dur_m <- round(as.numeric(difftime(Sys.time(), t_m, units = "secs")), 1)
    tiempos_modelos[[id_m]] <<- dur_m
    log_paso(sprintf("   [%s] Linear SHAP agrupado OK | aditividad max|diff|=%.2e | %.1f s", id_m, err_en, dur_m))
  }

  procesar_enet_06a("ElasticNet_Completo", "Completo", ruta_enet_full, VARS_PREDICTORAS)
  procesar_enet_06a("ElasticNet_Ex_Ante",  "Ex_Ante",  ruta_enet_ex,   VARS_EX_ANTE)
  rm(base_test_df); gc(verbose = FALSE)

  # ----------------------------------------------------------------------------
  # FASE 4: EXPORTACION DE LAS 4 TABLAS CSV
  # ----------------------------------------------------------------------------
  log_paso("Fase 4/5: Construyendo y exportando las 4 tablas CSV en results/07_shap_y_graficos/...")

  # CSV 1: Ranking global SHAP (6 modelos, Test 2025)
  df_imp_6mod <- do.call(rbind, imp_test_list)
  rownames(df_imp_6mod) <- NULL
  ruta_imp_csv <- file.path(dir_res_07, "shap_importancia_6modelos_test2025.csv")
  utils::write.csv(df_imp_6mod, ruta_imp_csv, row.names = FALSE, fileEncoding = "UTF-8")
  log_paso(sprintf("   Exportado: %s (%d filas)", ruta_imp_csv, nrow(df_imp_6mod)))

  # CSV 2: Estabilidad Spearman entre modelos (Test 2025) y entre periodos (Train 100k / Valid 50k / Test 158.7k)
  estab_rows <- list(
    calc_estabilidad_par_06a("Entre_Modelos_Test2025", "Completo (27v)", "LightGBM Completo vs. XGBoost Completo",
                             imp_pond_test$LightGBM_Completo[VARS_PREDICTORAS],
                             imp_pond_test$XGBoost_Completo[VARS_PREDICTORAS]),
    calc_estabilidad_par_06a("Entre_Modelos_Test2025", "Completo (27v)", "LightGBM Completo vs. ElasticNet Completo",
                             imp_pond_test$LightGBM_Completo[VARS_PREDICTORAS],
                             imp_pond_test$ElasticNet_Completo[VARS_PREDICTORAS]),
    calc_estabilidad_par_06a("Entre_Modelos_Test2025", "Completo (27v)", "XGBoost Completo vs. ElasticNet Completo",
                             imp_pond_test$XGBoost_Completo[VARS_PREDICTORAS],
                             imp_pond_test$ElasticNet_Completo[VARS_PREDICTORAS]),
    calc_estabilidad_par_06a("Entre_Modelos_Test2025", "Ex-Ante (23v)",  "LightGBM Ex-Ante vs. XGBoost Ex-Ante",
                             imp_pond_test$LightGBM_Ex_Ante[VARS_EX_ANTE],
                             imp_pond_test$XGBoost_Ex_Ante[VARS_EX_ANTE]),
    calc_estabilidad_par_06a("Entre_Modelos_Test2025", "Ex-Ante (23v)",  "LightGBM Ex-Ante vs. ElasticNet Ex-Ante",
                             imp_pond_test$LightGBM_Ex_Ante[VARS_EX_ANTE],
                             imp_pond_test$ElasticNet_Ex_Ante[VARS_EX_ANTE]),
    calc_estabilidad_par_06a("Entre_Modelos_Test2025", "Ex-Ante (23v)",  "XGBoost Ex-Ante vs. ElasticNet Ex-Ante",
                             imp_pond_test$XGBoost_Ex_Ante[VARS_EX_ANTE],
                             imp_pond_test$ElasticNet_Ex_Ante[VARS_EX_ANTE])
  )

  for (cfg_t in list(
    list(id = "LightGBM_Completo", lbl = "LightGBM Completo (27v)", cols = VARS_PREDICTORAS),
    list(id = "XGBoost_Completo",  lbl = "XGBoost Completo (27v)",  cols = VARS_PREDICTORAS),
    list(id = "LightGBM_Ex_Ante",  lbl = "LightGBM Ex-Ante (23v)",  cols = VARS_EX_ANTE),
    list(id = "XGBoost_Ex_Ante",   lbl = "XGBoost Ex-Ante (23v)",   cols = VARS_EX_ANTE)
  )) {
    v_tr <- imp_pond_train[[cfg_t$id]][cfg_t$cols]
    v_va <- imp_pond_valid[[cfg_t$id]][cfg_t$cols]
    v_te <- imp_pond_test[[cfg_t$id]][cfg_t$cols]

    estab_rows[[length(estab_rows) + 1L]] <- calc_estabilidad_par_06a(
      "Temporal_Periodos", cfg_t$lbl, "Train (2015-2023, 100k) vs. Valid (2024, 50k)", v_tr, v_va
    )
    estab_rows[[length(estab_rows) + 1L]] <- calc_estabilidad_par_06a(
      "Temporal_Periodos", cfg_t$lbl, "Train (2015-2023, 100k) vs. Test (2025, 158.7k)", v_tr, v_te
    )
    estab_rows[[length(estab_rows) + 1L]] <- calc_estabilidad_par_06a(
      "Temporal_Periodos", cfg_t$lbl, "Valid (2024, 50k) vs. Test (2025, 158.7k)", v_va, v_te
    )
  }

  df_estab <- do.call(rbind, estab_rows)
  rownames(df_estab) <- NULL
  ruta_estab_csv <- file.path(dir_res_07, "shap_estabilidad_spearman_modelos_y_periodos.csv")
  utils::write.csv(df_estab, ruta_estab_csv, row.names = FALSE, fileEncoding = "UTF-8")
  log_paso(sprintf("   Exportado: %s (%d filas)", ruta_estab_csv, nrow(df_estab)))

  # CSV 3: Curvas de dependencia y umbrales SHAP = 0 (LightGBM Completo y Ex-Ante en Test 2025)
  vars_clave_comp <- c("PRODUCCION_KG", "P217_SUP_ha", "P1001A_TOTAL", "P707_1",
                       "P104_SUP_ha", "REGION", "P204_TIPO", "P238", "P240",
                       "P701", "P704", "P801")
  vars_dep_comp <- unique(c(head(imp_test_list$LightGBM_Completo$variable, 10L), vars_clave_comp))
  vars_dep_ex   <- unique(c(head(imp_test_list$LightGBM_Ex_Ante$variable, 10L), intersect(vars_clave_comp, VARS_EX_ANTE)))

  dep_rows <- list()
  for (vn in vars_dep_comp) {
    dep_rows[[length(dep_rows) + 1L]] <- extraer_dependencia_variable_06a(
      modelo_id = "LightGBM_Completo", escenario = "Completo", var_name = vn,
      x_col = X_test[, vn], shap_col = shap_lgb_full_test[, vn],
      y_vec = y_test, w_vec = w_test, cat_rules = cat_rules, n_bins = 20L
    )
  }
  for (vn in vars_dep_ex) {
    dep_rows[[length(dep_rows) + 1L]] <- extraer_dependencia_variable_06a(
      modelo_id = "LightGBM_Ex_Ante", escenario = "Ex_Ante", var_name = vn,
      x_col = X_test[, vn], shap_col = shap_lgb_ex_test[, vn],
      y_vec = y_test, w_vec = w_test, cat_rules = cat_rules, n_bins = 20L
    )
  }
  df_dep <- do.call(rbind, dep_rows)
  rownames(df_dep) <- NULL
  ruta_dep_csv <- file.path(dir_res_07, "shap_dependencia_y_umbrales_test2025.csv")
  utils::write.csv(df_dep, ruta_dep_csv, row.names = FALSE, fileEncoding = "UTF-8")
  log_paso(sprintf("   Exportado: %s (%d filas)", ruta_dep_csv, nrow(df_dep)))

  df_umb_num <- unique(df_dep[df_dep$tipo_variable == "Numerica",
                              c("Modelo", "Escenario", "variable", "etiqueta", "umbral_cruce_cero", "tipo_cruce_cero")])
  rownames(df_umb_num) <- NULL

  # CSV 4: Importancia SHAP relativa por REGION y CODIGO (LightGBM Completo y Ex-Ante)
  sub_specs <- list()
  for (cd in names(ETIQUETAS_INEI$REGION)) {
    sub_specs[[length(sub_specs) + 1L]] <- list(
      dim = "REGION", cod = cd, lbl = ETIQUETAS_INEI$REGION[[cd]],
      ix  = which(as.character(meta_test$REGION) == cd)
    )
  }
  for (cd in names(ETIQUETAS_INEI$CODIGO)) {
    sub_specs[[length(sub_specs) + 1L]] <- list(
      dim = "CODIGO", cod = cd, lbl = ETIQUETAS_INEI$CODIGO[[cd]],
      ix  = which(as.character(meta_test$CODIGO) == cd)
    )
  }

  sub_shap_rows <- list()
  for (m_cfg in list(
    list(id = "LightGBM_Completo", esc = "Completo", mat = shap_lgb_full_test, vars = VARS_PREDICTORAS),
    list(id = "LightGBM_Ex_Ante",  esc = "Ex_Ante",  mat = shap_lgb_ex_test,   vars = VARS_EX_ANTE)
  )) {
    for (sp in sub_specs) {
      ix    <- sp$ix
      ws    <- w_test[ix]
      w_tot <- sum(ws)
      m_abs <- as.numeric(crossprod(ws, abs(m_cfg$mat[ix, , drop = FALSE]))) / w_tot
      pct_s <- 100.0 * m_abs / sum(m_abs)
      df_s  <- data.frame(
        Modelo               = m_cfg$id,
        Escenario            = m_cfg$esc,
        Dimension            = sp$dim,
        Codigo_Subgrupo      = sp$cod,
        Etiqueta_Subgrupo    = sp$lbl,
        n                    = length(ix),
        peso_total           = round(w_tot, 2),
        variable             = m_cfg$vars,
        etiqueta             = unname(ETIQUETAS_VARIABLES[m_cfg$vars]),
        mean_abs_shap_pond   = round(m_abs, 6),
        pct_importancia_pond = round(pct_s, 3),
        rank_pond            = rank(-m_abs, ties.method = "min"),
        stringsAsFactors     = FALSE
      )
      sub_shap_rows[[length(sub_shap_rows) + 1L]] <- df_s[order(df_s$rank_pond), ]
    }
  }
  df_sub_shap <- do.call(rbind, sub_shap_rows)
  rownames(df_sub_shap) <- NULL
  ruta_sub_shap_csv <- file.path(dir_res_07, "shap_subgrupos_region_y_codigo_test2025.csv")
  utils::write.csv(df_sub_shap, ruta_sub_shap_csv, row.names = FALSE, fileEncoding = "UTF-8")
  log_paso(sprintf("   Exportado: %s (%d filas)", ruta_sub_shap_csv, nrow(df_sub_shap)))

  # ----------------------------------------------------------------------------
  # FASE 5: EXPORTACION DEL ARTEFACTO RDS COMPACTO PARA 06b Y R/07
  # ----------------------------------------------------------------------------
  log_paso("Fase 5/5: Guardando artefacto compacto RDS para 06b y R/07...")

  tp_obj <- readRDS(ruta_test_preds)
  saveRDS(
    list(
      shap_completo           = shap_lgb_full_test,
      bias_completo           = bias_lgb_full_test,
      shap_ex_ante            = shap_lgb_ex_test,
      bias_ex_ante            = bias_lgb_ex_test,
      idx_beeswarm_15k        = idx_beeswarm_15k,
      meta_test               = meta_test,
      umbrales_opt            = tp_obj$umbrales_opt,
      umbrales_cruce_cero     = df_umb_num,
      verificacion_aditividad = verif_aditividad,
      tiempos_modelos_seg     = tiempos_modelos,
      muestras_estabilidad    = list(
        estratificacion = "REGION_x_CODIGO",
        n_train_muestra = n_muestra_train,
        n_valid_muestra = n_muestra_valid,
        n_test_completo = nrow(X_test),
        n_beeswarm      = length(idx_beeswarm_15k)
      )
    ),
    file     = ruta_shap_rds,
    compress = "gzip"
  )
  rm(tp_obj, shap_lgb_full_test, shap_lgb_ex_test, X_test); gc(verbose = FALSE)

  tam_rds <- round(file.info(ruta_shap_rds)$size / 1e6, 2)
  t_tot   <- round(as.numeric(difftime(Sys.time(), t0, units = "secs")), 2)
  log_paso(sprintf("   Exportado: %s (%.2f MB)", ruta_shap_rds, tam_rds))
  log_paso(sprintf("=== FIN MODULO 06a COMPLETADO SIN ERRORES en %.1f s (%.2f min) ===", t_tot, t_tot / 60))

  c(
    shap_rds     = ruta_shap_rds,
    imp_6modelos = ruta_imp_csv,
    estab_spear  = ruta_estab_csv,
    dependencia  = ruta_dep_csv,
    subgrupos_sh = ruta_sub_shap_csv,
    log_progreso = ruta_log
  )
}
