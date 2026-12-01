# ==============================================================================
# PROYECTO: Ciencia de Datos - Encuesta Nacional Agropecuaria (ENA 2015-2025)
# SCRIPT:   07_simulacion_decisiones_2025.R
# OBJETIVO: Simulaciones contrafactuales 100% vectorizadas sobre Test Hold-out
#           2025 (158,721 cultivos) con LightGBM Completo (27v, umbral congelado
#           de Valid 2024 = 0.445) bajo limite de 8 hilos de CPU:
#           1) Evaluacion de palancas accionables (+Delta P en p.p., muestral y
#              ponderado por FACTOR_PRODUCTOR): P707_1, P214, P240, P238 y
#              paquetes combinados, contrastados contra P901, P701, P704 y P801.
#           2) Segmentacion de retorno optimo por banda de probabilidad base,
#              REGION, CODIGO y tramos de P217_SUP_ha anclados al umbral
#              SHAP = 0 (0.1154 ha) extraido en out_06a.
#           3) Comparativa de 3 escenarios de asignacion de recursos (Conservador,
#              Intermedio Focalizado y Optimo Asignado por Umbral SHAP).
# ==============================================================================

Sys.setenv(OMP_NUM_THREADS = "8", OPENBLAS_NUM_THREADS = "8", MKL_NUM_THREADS = "8")
if (requireNamespace("data.table", quietly = TRUE)) {
  data.table::setDTthreads(8L)
}

library(lightgbm)

# ------------------------------------------------------------------------------
# 1. UTILIDADES INTERNAS (LOG EN VIVO Y METRICAS VECTORIZADAS PONDERADAS)
# ------------------------------------------------------------------------------

crear_logger_07 <- function(log_file) {
  dir.create(dirname(log_file), showWarnings = FALSE, recursive = TRUE)
  cat(sprintf("[%s] === INICIO MODULO 07 (SIMULACION CONTRAFACTUAL 2025) ===\n",
              format(Sys.time(), "%Y-%m-%d %H:%M:%S")),
      file = log_file, append = FALSE)
  function(msg) {
    linea <- sprintf("[%s] %s", format(Sys.time(), "%Y-%m-%d %H:%M:%S"), msg)
    cat(linea, "\n")
    utils::flush.console()
    cat(linea, "\n", file = log_file, append = TRUE)
    invisible(linea)
  }
}

w_mean_07 <- function(x, w) {
  ok <- !is.na(x) & !is.na(w) & w > 0
  if (!any(ok)) return(NA_real_)
  sum(w[ok] * x[ok]) / sum(w[ok])
}

# ------------------------------------------------------------------------------
# 2. FUNCION MAESTRA DEL TARGET `out_07`
# ------------------------------------------------------------------------------

ejecutar_07_simulacion_decisiones <- function(
  ruta_lgb_train   = "data/processed/split_lgb_train.rds",
  ruta_split_rds   = "data/processed/split_lgb_test.rds",
  ruta_preds_rds   = "data/processed/test2025_predicciones_6modelos.rds",
  ruta_shap_rds    = "data/processed/shap_test2025_lgb_completo_y_exante.rds",
  ruta_modelo_full = "models/lgb_completo.rds",
  dir_res          = "results/08_resultados",
  ruta_sim_rds     = "data/processed/simulacion_decisiones_2025.rds"
) {
  Sys.setenv(OMP_NUM_THREADS = "8", OPENBLAS_NUM_THREADS = "8", MKL_NUM_THREADS = "8")
  if (requireNamespace("data.table", quietly = TRUE)) {
    data.table::setDTthreads(8L)
  }
  set.seed(SEMILLA_GLOBAL)
  t0 <- Sys.time()

  rutas_req <- c(ruta_lgb_train, ruta_split_rds, ruta_preds_rds, ruta_shap_rds, ruta_modelo_full)
  for (p in rutas_req) {
    if (!file.exists(p)) stop(sprintf("No se encontro el archivo requerido: '%s'.", p))
  }

  dir.create(dir_res, showWarnings = FALSE, recursive = TRUE)
  dir.create(dirname(ruta_sim_rds), showWarnings = FALSE, recursive = TRUE)

  ruta_log <- file.path(dir_res, "progreso_07.log")
  log_paso <- crear_logger_07(ruta_log)
  log_paso("Configuracion CPU: 8 hilos | Predicciones contrafactuales 100% vectorizadas (LightGBM Completo 27v)")

  # ----------------------------------------------------------------------------
  # FASE 1: CARGA, VERIFICACION DE CONTRATOS Y RECARGA EXACTA (< 1e-12)
  # ----------------------------------------------------------------------------
  log_paso("Fase 1/4: Cargando insumos verificados (cat_rules, Test 2025, umbrales R/05 y SHAP=0 R/06a)...")

  # Extraer unicamente cat_rules de split_lgb_train.rds y liberar 943k filas de inmediato
  tr_obj    <- readRDS(ruta_lgb_train)
  cat_rules <- tr_obj$cat_rules
  rm(tr_obj); gc(verbose = FALSE)

  te_obj <- readRDS(ruta_split_rds)
  X_base <- te_obj$X_test_lgb
  y_test <- as.integer(te_obj$y_test)
  w_test <- as.numeric(te_obj$w_test)
  meta   <- te_obj$meta_test
  rm(te_obj); gc(verbose = FALSE)

  pr <- readRDS(ruta_preds_rds)
  p_base <- as.numeric(pr$predicciones_test[["LightGBM_Completo"]])
  umbral <- as.numeric(pr$umbrales_opt[["LightGBM_Completo"]])
  rm(pr); gc(verbose = FALSE)

  sh_obj <- readRDS(ruta_shap_rds)
  df_umb_shap <- sh_obj$umbrales_cruce_cero
  u_sup_ha <- df_umb_shap$umbral_cruce_cero[
    df_umb_shap$Modelo == "LightGBM_Completo" & df_umb_shap$variable == "P217_SUP_ha"
  ][1L]
  u_gasto_s <- df_umb_shap$umbral_cruce_cero[
    df_umb_shap$Modelo == "LightGBM_Completo" & df_umb_shap$variable == "P1001A_TOTAL"
  ][1L]
  rm(sh_obj); gc(verbose = FALSE)

  stopifnot(
    nrow(X_base) == 158721L,
    identical(colnames(X_base), VARS_PREDICTORAS),
    length(p_base) == nrow(X_base),
    is.numeric(umbral), length(umbral) == 1L, !is.na(umbral),
    is.numeric(u_sup_ha), !is.na(u_sup_ha), u_sup_ha > 0,
    all(!is.na(w_test) & w_test > 0)
  )

  mod_full  <- readRDS(ruta_modelo_full)
  best_iter <- as.integer(mod_full$best_iter)

  predecir_lgb_8h <- function(X_mat) {
    as.numeric(stats::predict(mod_full, newdata = X_mat, num_iteration = best_iter,
                              params = list(num_threads = 8L)))
  }

  # Candado de reproducibilidad exacta contra R/05
  p_check <- predecir_lgb_8h(X_base)
  diff_rec <- max(abs(p_check - p_base))
  stopifnot(diff_rec < 1e-12)
  rm(p_check)

  # Mapear codigos INEI originales -> codigos internos exactos de X_test_lgb
  code_idx <- function(col, raw_val) {
    r   <- cat_rules[[col]]
    key <- as.character(raw_val)
    if (is.null(r) || !(key %in% names(r))) {
      stop(sprintf("Codigo '%s' no encontrado en cat_rules[['%s']].", key, col))
    }
    as.numeric(r[[key]])
  }

  c_p204_trans <- code_idx("P204_TIPO", "1")
  c_p214_cert  <- code_idx("P214",      "1")
  c_p707_si    <- code_idx("P707_1",    "1")
  c_p238_si    <- code_idx("P238",      "1")
  c_p240_si    <- code_idx("P240",      "1")
  c_p901_si    <- code_idx("P901",      "1")
  c_p701_si    <- code_idx("P701",      "1")
  c_p704_si    <- code_idx("P704",      "1")
  c_p801_si    <- code_idx("P801",      "1")

  n_total      <- nrow(X_base)
  w_total      <- sum(w_test)
  u_seg_bajo   <- UMBRALES_SEGMENTO[1L]  # 0.15
  u_seg_alto   <- UMBRALES_SEGMENTO[2L]  # 0.70
  mask_no_com  <- (p_base < umbral)
  mask_zg      <- (p_base >= u_seg_bajo & p_base < umbral)
  idx_no_com   <- which(mask_no_com)
  n_no_com     <- length(idx_no_com)
  w_no_com     <- sum(w_test[mask_no_com])

  log_paso(sprintf("   Recarga verificada max|diff|=%.2e | best_iter=%d | tau*=%.3f | umbral SHAP P217_SUP_ha=%.4f ha",
                   diff_rec, best_iter, umbral, u_sup_ha))
  log_paso(sprintf("   Test 2025: n=%d (W=%.0f) | Bajo umbral (<%.3f): %d (%.2f%%) | Zona Gris [%.2f, %.3f): %d (%.2f%%)",
                   n_total, w_total, umbral, n_no_com, 100 * n_no_com / n_total,
                   u_seg_bajo, umbral, sum(mask_zg), 100 * sum(mask_zg) / n_total))

  # ----------------------------------------------------------------------------
  # FASE 2: SIMULACION VECTORIZADA DE PALANCAS ACCIONABLES Y DE AUDITORIA
  # ----------------------------------------------------------------------------
  log_paso("Fase 2/4: Simulando 11 palancas contrafactuales individuales y paquetes (100% vectorizado)...")

  # Guardar predicciones clave para reutilizar en Fases 3 y 4 sin recalcular
  preds_sim <- list()

  eval_palanca <- function(id_pal, nombre, categoria, costo_rel, elig_mask, mod_fn, guardar = FALSE) {
    t_p   <- Sys.time()
    X_mod <- mod_fn(X_base)
    p_sim <- predecir_lgb_8h(X_mod)
    rm(X_mod)
    if (guardar) preds_sim[[id_pal]] <<- p_sim

    dp       <- p_sim - p_base
    elig_nc  <- elig_mask & mask_no_com
    elig_zg  <- elig_mask & mask_zg
    flip_nc  <- elig_nc & (p_sim >= umbral)
    flip_zg  <- elig_zg & (p_sim >= umbral)

    n_el    <- sum(elig_mask)
    n_el_nc <- sum(elig_nc)
    n_el_zg <- sum(elig_zg)
    n_fl_nc <- sum(flip_nc)
    n_fl_zg <- sum(flip_zg)

    w_el_nc <- sum(w_test[elig_nc])
    w_el_zg <- sum(w_test[elig_zg])
    w_fl_nc <- sum(w_test[flip_nc])
    w_fl_zg <- sum(w_test[flip_zg])

    dp_el_m  <- if (n_el > 0L) mean(dp[elig_mask]) * 100 else 0
    dp_el_w  <- if (n_el > 0L) w_mean_07(dp[elig_mask], w_test[elig_mask]) * 100 else 0
    dp_nc_m  <- if (n_el_nc > 0L) mean(dp[elig_nc]) * 100 else 0
    dp_nc_w  <- if (n_el_nc > 0L) w_mean_07(dp[elig_nc], w_test[elig_nc]) * 100 else 0
    dp_zg_m  <- if (n_el_zg > 0L) mean(dp[elig_zg]) * 100 else 0
    dp_zg_w  <- if (n_el_zg > 0L) w_mean_07(dp[elig_zg], w_test[elig_zg]) * 100 else 0

    log_paso(sprintf("   [%s] DeltaP ZG pond=%+.2f p.p. (muest=%+.2f) | Conv ZG pond=%.1f%% | Exp.Nac=%s (%.2f s)",
                     id_pal, dp_zg_w, dp_zg_m,
                     if (w_el_zg > 0) 100 * w_fl_zg / w_el_zg else 0,
                     format(round(w_fl_nc, 0), big.mark = ","),
                     as.numeric(difftime(Sys.time(), t_p, units = "secs"))))

    data.frame(
      ID_Palanca                    = id_pal,
      Palanca                       = nombre,
      Categoria                     = categoria,
      Costo_Relativo                = costo_rel,
      Elegibles_Total               = n_el,
      Elegibles_Bajo_Umbral         = n_el_nc,
      Elegibles_ZonaGris            = n_el_zg,
      Delta_P_Med_Eleg_pp           = round(dp_el_m, 2),
      Delta_P_Pond_Eleg_pp          = round(dp_el_w, 2),
      Delta_P_Med_NoCom_pp          = round(dp_nc_m, 2),
      Delta_P_Pond_NoCom_pp         = round(dp_nc_w, 2),
      Delta_P_Med_ZonaGris_pp       = round(dp_zg_m, 2),
      Delta_P_Pond_ZonaGris_pp      = round(dp_zg_w, 2),
      Cultivos_Convertidos          = n_fl_nc,
      Tasa_Conversion_NoCom_pct     = round(if (n_el_nc > 0L) 100 * n_fl_nc / n_el_nc else 0, 2),
      Tasa_Conversion_NoCom_Pond_pct = round(if (w_el_nc > 0) 100 * w_fl_nc / w_el_nc else 0, 2),
      Tasa_Conversion_ZG_pct        = round(if (n_el_zg > 0L) 100 * n_fl_zg / n_el_zg else 0, 2),
      Tasa_Conversion_ZG_Pond_pct   = round(if (w_el_zg > 0) 100 * w_fl_zg / w_el_zg else 0, 2),
      Exp_Nacional_Convertidos      = round(w_fl_nc, 0),
      stringsAsFactors              = FALSE
    )
  }

  is_trans  <- !is.na(X_base[, "P204_TIPO"]) & (X_base[, "P204_TIPO"] == c_p204_trans)
  no_p707   <- is.na(X_base[, "P707_1"]) | (X_base[, "P707_1"] != c_p707_si)
  no_p214_t <- is_trans & (is.na(X_base[, "P214"]) | (X_base[, "P214"] != c_p214_cert))
  no_p240   <- is.na(X_base[, "P240"]) | (X_base[, "P240"] != c_p240_si)
  no_p238   <- is.na(X_base[, "P238"]) | (X_base[, "P238"] != c_p238_si)
  no_p901   <- is.na(X_base[, "P901"]) | (X_base[, "P901"] != c_p901_si)
  no_p701   <- is.na(X_base[, "P701"]) | (X_base[, "P701"] != c_p701_si)
  no_p704   <- is.na(X_base[, "P704"]) | (X_base[, "P704"] != c_p704_si)
  no_p801   <- is.na(X_base[, "P801"]) | (X_base[, "P801"] != c_p801_si)

  palancas <- rbind(
    eval_palanca("P707_1", "Info. de Precios de Venta (P707_1=1)", "Palanca Accionable",
                 "Muy Bajo (Digital/Radio)", no_p707,
                 function(X) { X[, "P707_1"] <- c_p707_si; X }),

    eval_palanca("P214_Trans", "Semilla Certificada en Transitorios (P214=1)", "Palanca Accionable",
                 "Medio (Insumo estacional)", no_p214_t,
                 function(X) { X[is_trans, "P214"] <- c_p214_cert; X }),

    eval_palanca("P240", "Control Fitosanitario / Plaguicidas (P240=1)", "Palanca Accionable",
                 "Medio (Recurrente)", no_p240,
                 function(X) { X[, "P240"] <- c_p240_si; X }),

    eval_palanca("P238", "Fertilizantes Quimicos (P238=1)", "Palanca Accionable",
                 "Medio (Recurrente)", no_p238,
                 function(X) { X[, "P238"] <- c_p238_si; X }),

    eval_palanca("Paq_BajoCosto", "Paquete Bajo Costo (Precios P707_1 + Semilla P214 Trans.)", "Paquete Combinado",
                 "Bajo-Medio", no_p707 | no_p214_t,
                 function(X) {
                   X[, "P707_1"] <- c_p707_si
                   X[is_trans, "P214"] <- c_p214_cert
                   X
                 }, guardar = TRUE),

    eval_palanca("Paq_Tecnologico", "Paquete Precios + Fertilizante + Sanidad (P707_1+P238+P240)", "Paquete Combinado",
                 "Medio-Alto", no_p707 | no_p238 | no_p240,
                 function(X) {
                   X[, "P707_1"] <- c_p707_si
                   X[, "P238"]   <- c_p238_si
                   X[, "P240"]   <- c_p240_si
                   X
                 }, guardar = TRUE),

    eval_palanca("Paq_Integral", "Paquete Integral (Precios + Semilla Trans. + Fert. + Sanidad)", "Paquete Combinado",
                 "Alto (Integral)", no_p707 | no_p214_t | no_p238 | no_p240,
                 function(X) {
                   X[, "P707_1"] <- c_p707_si
                   X[is_trans, "P214"] <- c_p214_cert
                   X[, "P238"]   <- c_p238_si
                   X[, "P240"]   <- c_p240_si
                   X
                 }, guardar = TRUE),

    eval_palanca("P901", "Credito Agropecuario (P901=1) [Referencia]", "Referencia Financiera",
                 "Medio (Financiero)", no_p901,
                 function(X) { X[, "P901"] <- c_p901_si; X }),

    eval_palanca("P701", "Capacitacion Agropecuaria (P701=1) [Auditoria]", "Auditoria Institucional",
                 "Bajo", no_p701,
                 function(X) { X[, "P701"] <- c_p701_si; X }),

    eval_palanca("P704", "Asistencia Tecnica (P704=1) [Auditoria]", "Auditoria Institucional",
                 "Bajo-Medio", no_p704,
                 function(X) { X[, "P704"] <- c_p704_si; X }),

    eval_palanca("P801", "Asociatividad (P801=1) [Auditoria]", "Auditoria Institucional",
                 "Bajo", no_p801,
                 function(X) { X[, "P801"] <- c_p801_si; X })
  )

  p_bajo_costo <- preds_sim$Paq_BajoCosto
  p_paq_tec    <- preds_sim$Paq_Tecnologico
  p_integral   <- preds_sim$Paq_Integral

  ruta_pal <- file.path(dir_res, "simulacion_palancas_2025.csv")
  utils::write.csv(palancas, ruta_pal, row.names = FALSE, fileEncoding = "UTF-8")
  log_paso(sprintf("   Exportado: %s (%d palancas)", ruta_pal, nrow(palancas)))

  # Liberar booster tras completar todas las predicciones contrafactuales
  rm(mod_full, preds_sim); gc(verbose = FALSE)

  # ----------------------------------------------------------------------------
  # FASE 3: SEGMENTACION DE RETORNO OPTIMO (BANDA, REGION, CODIGO Y AREA SHAP=0)
  # ----------------------------------------------------------------------------
  log_paso("Fase 3/4: Calculando segmentacion de retorno (banda P_base, REGION, CODIGO y tramos alrededor de 0.1154 ha)...")

  lbl_zg    <- sprintf("2. Zona Gris Alto Retorno (%.2f <= P < %.3f)", u_seg_bajo, umbral)
  lbl_borde <- sprintf("3. Activo en Borde (%.3f <= P < %.2f)", umbral, u_seg_alto)
  banda <- ifelse(p_base >= u_seg_alto, "4. Consolidado (P >= 0.70)",
           ifelse(p_base >= umbral,     lbl_borde,
           ifelse(p_base >= u_seg_bajo, lbl_zg,
                                        "1. Autoconsumo Estructural (P < 0.15)")))

  seg_banda <- do.call(rbind, lapply(sort(unique(banda)), function(b) {
    ix  <- which(banda == b)
    wb  <- w_test[ix]
    wt  <- sum(wb)
    pb  <- p_base[ix]
    p1  <- p_bajo_costo[ix]
    p2  <- p_integral[ix]
    yb  <- y_test[ix]

    data.frame(
      Segmento_Prob_Base          = b,
      Cultivos                    = length(ix),
      Pct_Total_2025              = round(100 * length(ix) / n_total, 2),
      Peso_Nacional_Pond          = round(wt, 0),
      Pct_Nacional_Pond           = round(100 * wt / w_total, 2),
      Tasa_Venta_Real_pct         = round(mean(yb) * 100, 2),
      Tasa_Venta_Real_Pond_pct    = round(w_mean_07(yb, wb) * 100, 2),
      P_Base_Media_pct            = round(mean(pb) * 100, 2),
      P_Base_Pond_pct             = round(w_mean_07(pb, wb) * 100, 2),
      Delta_P_BajoCosto_pp        = round(mean(p1 - pb) * 100, 2),
      Delta_P_BajoCosto_Pond_pp   = round(w_mean_07(p1 - pb, wb) * 100, 2),
      Delta_P_Integral_pp         = round(mean(p2 - pb) * 100, 2),
      Delta_P_Integral_Pond_pp    = round(w_mean_07(p2 - pb, wb) * 100, 2),
      Tasa_Cruce_BajoCosto_pct    = round(mean(p1 >= umbral) * 100, 2),
      Tasa_Cruce_Integral_pct     = round(mean(p2 >= umbral) * 100, 2),
      Tasa_Cruce_Integral_Pond_pct = round(w_mean_07(as.numeric(p2 >= umbral), wb) * 100, 2),
      Cultivos_Flipped_Int        = sum(pb < umbral & p2 >= umbral),
      Exp_Nacional_Flipped_Int    = round(sum(wb[pb < umbral & p2 >= umbral]), 0),
      stringsAsFactors            = FALSE
    )
  }))

  ruta_seg <- file.path(dir_res, "simulacion_segmentacion_retorno_2025.csv")
  utils::write.csv(seg_banda, ruta_seg, row.names = FALSE, fileEncoding = "UTF-8")
  log_paso(sprintf("   Exportado: %s (%d bandas)", ruta_seg, nrow(seg_banda)))

  # Tramos agronomicos de P217_SUP_ha anclados al umbral exacto SHAP = 0 (0.1154 ha)
  area_ha <- as.numeric(X_base[, "P217_SUP_ha"])
  lbl_t1  <- sprintf("1. Micro (< %.4f ha, bajo SHAP=0)", u_sup_ha)
  lbl_t2  <- sprintf("2. Transicion (%.4f - 0.50 ha)", u_sup_ha)
  est_area <- ifelse(is.na(area_ha),    "5. Sin registro (NA)",
              ifelse(area_ha < u_sup_ha, lbl_t1,
              ifelse(area_ha < 0.50,     lbl_t2,
              ifelse(area_ha < 2.00,     "3. Pequena-Mediana (0.50 - 2.00 ha)",
                                         "4. Escala Comercial (>= 2.00 ha)"))))

  reg_lbl <- unname(ETIQUETAS_INEI$REGION[as.character(meta$REGION)])
  cod_lbl <- unname(ETIQUETAS_INEI$CODIGO[as.character(meta$CODIGO)])

  # Funcion vectorizada de agregacion por subgrupos sobre cultivos bajo umbral (P_base < umbral)
  agregar_subgrupos_nc <- function(dim_nombre, grp1, grp2) {
    ix_nc <- which(mask_no_com)
    clave <- paste(grp1[ix_nc], grp2[ix_nc], sep = " ||| ")
    spl   <- split(ix_nc, clave)
    rows  <- lapply(names(spl), function(k) {
      ix   <- spl[[k]]
      wb   <- w_test[ix]
      wt   <- sum(wb)
      pb   <- p_base[ix]
      p1   <- p_bajo_costo[ix]
      p2   <- p_integral[ix]
      zg_i <- mask_zg[ix]
      fl1  <- (p1 >= umbral)
      fl2  <- (p2 >= umbral)

      data.frame(
        Dimension                   = dim_nombre,
        Grupo_1                     = grp1[ix[1L]],
        Grupo_2                     = grp2[ix[1L]],
        Bajo_Umbral_n               = length(ix),
        Peso_Bajo_Umbral            = round(wt, 0),
        Zona_Gris_n                 = sum(zg_i),
        Pct_Zona_Gris               = round(100 * mean(zg_i), 2),
        P_Base_Pond_pct             = round(w_mean_07(pb, wb) * 100, 2),
        DP_BajoCosto_Pond_pp        = round(w_mean_07(p1 - pb, wb) * 100, 2),
        DP_Integral_Pond_pp         = round(w_mean_07(p2 - pb, wb) * 100, 2),
        Flip_BajoCosto_n            = sum(fl1),
        Tasa_Flip_BajoCosto_Pond_pct = round(w_mean_07(as.numeric(fl1), wb) * 100, 2),
        Flip_Integral_n             = sum(fl2),
        Tasa_Flip_Integral_Pond_pct = round(w_mean_07(as.numeric(fl2), wb) * 100, 2),
        Exp_Nacional_Flip_Integral  = round(sum(wb[fl2]), 0),
        stringsAsFactors            = FALSE
      )
    })
    out <- do.call(rbind, rows)
    out[order(-out$Tasa_Flip_Integral_Pond_pct, -out$Exp_Nacional_Flip_Integral), ]
  }

  seg_reg_area <- agregar_subgrupos_nc("REGION_x_AREA_SHAP", reg_lbl, est_area)
  seg_cod_area <- agregar_subgrupos_nc("CODIGO_x_AREA_SHAP", cod_lbl, est_area)
  seg_reg_cod  <- agregar_subgrupos_nc("REGION_x_CODIGO",    reg_lbl, cod_lbl)
  df_seg_sub   <- rbind(seg_reg_area, seg_cod_area, seg_reg_cod)
  rownames(df_seg_sub) <- NULL

  ruta_ra <- file.path(dir_res, "simulacion_region_area_2025.csv")
  utils::write.csv(df_seg_sub, ruta_ra, row.names = FALSE, fileEncoding = "UTF-8")
  log_paso(sprintf("   Exportado: %s (%d celdas REGION/CODIGO/Area alrededor de %.4f ha)",
                   ruta_ra, nrow(df_seg_sub), u_sup_ha))

  # ----------------------------------------------------------------------------
  # FASE 4: 3 ESCENARIOS COMPARATIVOS DE ASIGNACION BAJO RESTRICCION DE COBERTURA
  # ----------------------------------------------------------------------------
  log_paso("Fase 4/4: Evaluando los 3 escenarios comparativos de asignacion de recursos (0% gasto en ya comerciales)...")

  base_activos_n <- sum(p_base >= umbral)
  base_activos_w <- sum(w_test[p_base >= umbral])

  # Escenario 1: Conservador (Bajo Costo: Precios + Semilla Transitorios, Top 20% bajo umbral por Delta_P)
  cap_c1 <- round(0.20 * n_no_com)
  dp_bc  <- p_bajo_costo - p_base
  sel_c1 <- idx_no_com[order(dp_bc[idx_no_com], decreasing = TRUE)][seq_len(cap_c1)]
  p_esc1 <- p_base; p_esc1[sel_c1] <- p_bajo_costo[sel_c1]

  # Escenario 2: Intermedio Focalizado (Top 35% bajo umbral priorizando Zona Gris con Paquete Tecnologico)
  cap_c2   <- round(0.35 * n_no_com)
  dp_tec   <- p_paq_tec - p_base
  score_c2 <- ifelse(mask_zg, dp_tec + 1.0, dp_tec)
  sel_c2   <- idx_no_com[order(score_c2[idx_no_com], decreasing = TRUE)][seq_len(cap_c2)]
  p_esc2   <- p_base; p_esc2[sel_c2] <- p_paq_tec[sel_c2]

  # Escenario 3: Optimo Asignado por Umbral SHAP (Top 50% bajo umbral):
  #   - Zona Gris y P217_SUP_ha >= 0.1154 ha -> Paquete Integral (P707_1 + P214 + P238 + P240)
  #   - Resto bajo umbral elegible (< 0.1154 ha o P < 0.15) -> Paquete Bajo Costo (P707_1 + P214)
  #   - 0% presupuesto en cultivos consolidados o activos (P_base >= 0.445)
  cap_c3         <- round(0.50 * n_no_com)
  elig_integral  <- mask_zg & !is.na(area_ha) & (area_ha >= u_sup_ha)
  p_c3_pot       <- ifelse(elig_integral, p_integral, p_bajo_costo)
  dp_c3          <- p_c3_pot - p_base
  score_c3       <- ifelse(elig_integral, dp_c3 + 2.0, ifelse(mask_zg, dp_c3 + 1.0, dp_c3))
  sel_c3         <- idx_no_com[order(score_c3[idx_no_com], decreasing = TRUE)][seq_len(cap_c3)]
  p_esc3         <- p_base; p_esc3[sel_c3] <- p_c3_pot[sel_c3]

  resumen_esc <- function(nombre, sel, p_fin, n_paq_int, enfoque) {
    flips_m   <- p_base[sel] < umbral & p_fin[sel] >= umbral
    n_fl      <- sum(flips_m)
    w_sel     <- sum(w_test[sel])
    w_fl      <- sum(w_test[sel][flips_m])
    tot_act_n <- sum(p_fin >= umbral)
    tot_act_w <- sum(w_test[p_fin >= umbral])

    data.frame(
      Escenario                      = nombre,
      Cultivos_Intervenidos          = length(sel),
      Pct_Bajo_Umbral_Cubierto       = round(100 * length(sel) / n_no_com, 1),
      Exp_Nacional_Intervenidos      = round(w_sel, 0),
      Cultivos_Paquete_Integral      = n_paq_int,
      Cultivos_Convertidos           = n_fl,
      Eficiencia_Conversion_pct      = round(if (length(sel) > 0L) 100 * n_fl / length(sel) else 0, 2),
      Eficiencia_Conversion_Pond_pct = round(if (w_sel > 0) 100 * w_fl / w_sel else 0, 2),
      Nueva_Tasa_Comercial_pct       = round(100 * tot_act_n / n_total, 2),
      Ganancia_Global_pp             = round(100 * (tot_act_n - base_activos_n) / n_total, 2),
      Nueva_Tasa_Comercial_Pond_pct  = round(100 * tot_act_w / w_total, 2),
      Ganancia_Global_Pond_pp        = round(100 * (tot_act_w - base_activos_w) / w_total, 2),
      Exp_Nacional_Convertidos       = round(w_fl, 0),
      Enfoque_Asignacion             = enfoque,
      stringsAsFactors               = FALSE
    )
  }

  df_esc <- rbind(
    data.frame(
      Escenario                      = "0. Linea Base Actual (Sin Intervencion)",
      Cultivos_Intervenidos          = 0L,
      Pct_Bajo_Umbral_Cubierto       = 0.0,
      Exp_Nacional_Intervenidos      = 0,
      Cultivos_Paquete_Integral      = 0L,
      Cultivos_Convertidos           = 0L,
      Eficiencia_Conversion_pct      = 0.0,
      Eficiencia_Conversion_Pond_pct = 0.0,
      Nueva_Tasa_Comercial_pct       = round(100 * base_activos_n / n_total, 2),
      Ganancia_Global_pp             = 0.0,
      Nueva_Tasa_Comercial_Pond_pct  = round(100 * base_activos_w / w_total, 2),
      Ganancia_Global_Pond_pp        = 0.0,
      Exp_Nacional_Convertidos       = 0,
      Enfoque_Asignacion             = sprintf("Referencia 2025 (umbral congelado tau*=%.3f)", umbral),
      stringsAsFactors               = FALSE
    ),
    resumen_esc("1. Conservador (Bajo Costo: Precios + Semilla)", sel_c1, p_esc1, 0L,
                "Bajo costo unitario (Top 20% por Delta P bajo umbral)"),
    resumen_esc("2. Intermedio Focalizado (Paquete Tecnologico)", sel_c2, p_esc2, 0L,
                "Costo medio (Top 35% priorizando Zona Gris: P707_1+P238+P240)"),
    resumen_esc("3. Optimo Asignado (Integral en >=0.1154 ha + Bajo Costo)", sel_c3, p_esc3, sum(elig_integral[sel_c3]),
                sprintf("Diferenciado por umbral SHAP %.4f ha (Top 50%% bajo umbral, 0%% gasto en P>=%.3f)", u_sup_ha, umbral))
  )

  ruta_esc <- file.path(dir_res, "simulacion_escenarios_2025.csv")
  utils::write.csv(df_esc, ruta_esc, row.names = FALSE, fileEncoding = "UTF-8")
  log_paso(sprintf("   Exportado: %s (%d escenarios)", ruta_esc, nrow(df_esc)))

  # Guardar resumen compacto RDS para R/08
  saveRDS(
    list(
      palancas                 = palancas,
      segmentacion_banda       = seg_banda,
      segmentacion_subgrupos   = df_seg_sub,
      escenarios               = df_esc,
      parametros_referencia    = list(
        umbral_opt_lgb_completo = umbral,
        umbrales_segmento       = UMBRALES_SEGMENTO,
        umbral_shap_p217_ha     = u_sup_ha,
        umbral_shap_p1001a_s    = u_gasto_s,
        n_test_2025             = n_total,
        w_test_2025             = w_total,
        verificacion_recarga    = diff_rec
      )
    ),
    file     = ruta_sim_rds,
    compress = "gzip"
  )
  log_paso(sprintf("   Exportado RDS compacto: %s (%.1f KB)", ruta_sim_rds, file.info(ruta_sim_rds)$size / 1024))

  rm(X_base, p_base, p_bajo_costo, p_paq_tec, p_integral); gc(verbose = FALSE)

  t_tot <- round(as.numeric(difftime(Sys.time(), t0, units = "secs")), 2)
  log_paso(sprintf("=== FIN MODULO 07 COMPLETADO SIN ERRORES en %.2f s ===", t_tot))

  c(
    palancas     = ruta_pal,
    segmentacion = ruta_seg,
    escenarios   = ruta_esc,
    region_area  = ruta_ra,
    sim_rds      = ruta_sim_rds,
    log_progreso = ruta_log
  )
}
