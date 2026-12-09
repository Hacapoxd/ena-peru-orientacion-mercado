# Etapa 60 (Paso 9): Subgrupos Test 2025 y 4 figuras finales comparativas de resultados
# Referencias: docs/DECISIONES_VARIABLES_ENA.md v1.2.7; paleta única en R/utils_viz.R
# No reentrena modelos: lee exclusivamente salidas verificadas de Etapas 42 y 43.

calcular_subgrupos_test2025 <- function(rutas_eval_ea,
                                        ruta_test,
                                        dir_out = NULL,
                                        n_boot = 1000L,
                                        cfg = NULL,
                                        raiz = here::here()) {
  checkmate::assert_character(rutas_eval_ea, min.len = 4L, any.missing = FALSE)
  checkmate::assert_string(ruta_test, min.chars = 1L)
  checkmate::assert_count(n_boot, positive = TRUE)
  if (is.null(cfg)) cfg <- leer_config(raiz = raiz)

  dest_dir <- if (is.null(dir_out)) {
    ruta_resultados("60_figuras", "tablas", raiz = raiz)
  } else {
    asegurar_directorio(ruta_proyecto(dir_out, raiz = raiz))
  }

  f_met <- rutas_eval_ea[grepl("_metricas\\.csv$", rutas_eval_ea)][1L]
  f_pred <- rutas_eval_ea[grepl("_pred_test2025\\.parquet$", rutas_eval_ea)][1L]
  tab_m <- utils::read.csv(f_met, stringsAsFactors = FALSE)
  umbral_f1 <- as.numeric(tab_m$umbral_f1[1L])
  semilla <- as.integer(cfg$semilla_global)

  con <- interno_duckdb_memoria(cfg)
  on.exit(cerrar_duckdb(con), add = TRUE)
  crear_vista_parquet(con, "v_p60", f_pred)
  crear_vista_parquet(con, "v_t60", ruta_proyecto(ruta_test, raiz = raiz))
  df <- DBI::dbGetQuery(con, paste(
    "SELECT p.ID_FILA_CULTIVO, p.UPM_GRUPO, p.PESO, p.ORIENTACION_MERCADO,",
    "  p.prob_calibrada, t.REGION, t.P204_TIPO",
    "FROM v_p60 p INNER JOIN v_t60 t ON p.ID_FILA_CULTIVO = t.ID_FILA_CULTIVO"
  ))

  reg_map <- catalogo_regiones_pe()
  tipo_map <- c("1" = "Transitorio", "2" = "Permanente estacional", "3" = "Permanente continuo")

  eval_grupo <- function(d_sub, dim_nm, grp_nm) {
    bt <- evaluar_bootstrap_upm(
      d_sub$ORIENTACION_MERCADO, d_sub$prob_calibrada, d_sub$PESO, d_sub$UPM_GRUPO,
      umbral = umbral_f1, n_boot = n_boot, semilla = semilla
    )
    res <- bt$resumen
    res$dimension <- dim_nm
    res$subgrupo <- grp_nm
    res$n_filas <- nrow(d_sub)
    res$n_upms <- length(unique(d_sub$UPM_GRUPO))
    res$prev_real_pond <- sum(d_sub$ORIENTACION_MERCADO * d_sub$PESO) / sum(d_sub$PESO)
    res
  }

  bloques <- list(eval_grupo(df, "Global", "Total Test 2025"))
  for (rg in sort(unique(df$REGION))) {
    sub_d <- df[df$REGION == rg, , drop = FALSE]
    if (length(unique(sub_d$ORIENTACION_MERCADO)) == 2L) {
      bloques[[length(bloques) + 1L]] <- eval_grupo(
        sub_d, "Región natural", unname(reg_map[as.character(rg)])
      )
    }
  }
  for (tp in sort(unique(df$P204_TIPO))) {
    sub_d <- df[df$P204_TIPO == tp, , drop = FALSE]
    if (length(unique(sub_d$ORIENTACION_MERCADO)) == 2L) {
      bloques[[length(bloques) + 1L]] <- eval_grupo(
        sub_d, "Tipo de cultivo", unname(tipo_map[as.character(tp)])
      )
    }
  }
  tab_sub <- do.call(rbind, bloques)
  f_out <- file.path(dest_dir, "60_tabla_subgrupos_test2025.csv")
  utils::write.csv(tab_sub, f_out, row.names = FALSE)
  logger::log_info("Etapa 60 subgrupos OK (n={nrow(df)}): {length(bloques)} grupos en {f_out}")
  f_out
}

interno_curvas_roc_pr <- function(ruta_pred, escenario, modelo, cfg, n_puntos = 220L) {
  con <- interno_duckdb_memoria(cfg)
  on.exit(cerrar_duckdb(con), add = TRUE)
  crear_vista_parquet(con, "v_c60", ruta_pred)
  df <- DBI::dbGetQuery(con, "SELECT ORIENTACION_MERCADO, PESO, prob_calibrada FROM v_c60")
  ord <- order(df$prob_calibrada, decreasing = TRUE)
  y <- as.numeric(df$ORIENTACION_MERCADO[ord])
  w <- as.numeric(df$PESO[ord])
  p <- as.numeric(df$prob_calibrada[ord])

  wy <- w * y
  wn <- w * (1 - y)
  cambio <- c(which(p[-1L] != p[-length(p)]), length(p))
  tp <- cumsum(wy)[cambio]
  fp <- cumsum(wn)[cambio]
  tpr <- c(0, tp / sum(wy))
  fpr <- c(0, fp / sum(wn))
  rec <- c(0, tp / sum(wy))
  prec <- tp / pmax(tp + fp, 1e-15)
  prec <- c(prec[1L], prec)

  m <- length(tpr)
  idx <- unique(c(1L, round(seq(1, m, length.out = min(as.integer(n_puntos), m))), m))
  tibble::tibble(
    escenario = escenario, modelo = modelo,
    fpr = fpr[idx], tpr = tpr[idx], recall = rec[idx], precision = prec[idx]
  )
}

interno_etq_modelos <- function() {
  pal <- paleta_ena()
  list(
    mod = c(lightgbm = "LightGBM", xgboost = "XGBoost", elasticnet = "ElasticNet"),
    esc = c(ex_ante = "Ex-Ante (24 vars)", completo = "Completo (28 vars)"),
    cols = c("LightGBM" = pal[["mercado"]], "XGBoost" = pal[["costa"]],
             "ElasticNet" = pal[["sierra"]]),
    lts = c("LightGBM" = "solid", "XGBoost" = "dashed", "ElasticNet" = "dotdash")
  )
}

interno_fig60_roc_pr <- function(rutas_pred, tab_met, cfg) {
  pal <- paleta_ena()
  em <- interno_etq_modelos()

  curvas <- do.call(rbind, lapply(rutas_pred, function(rp) {
    bn <- basename(rp)
    esc <- ifelse(grepl("^42_ex_ante_", bn), "ex_ante", "completo")
    mod <- sub("^42_(ex_ante|completo)_(lightgbm|xgboost|elasticnet)_pred_test2025\\.parquet$",
               "\\2", bn)
    interno_curvas_roc_pr(rp, esc, mod, cfg = cfg)
  }))
  curvas$modelo_lbl <- factor(unname(em$mod[curvas$modelo]), levels = unname(em$mod))
  curvas$esc_lbl <- factor(unname(em$esc[curvas$escenario]), levels = unname(em$esc))

  mk_anot <- function(met_nm) {
    d <- tab_met[tab_met$metrica == met_nm, , drop = FALSE]
    d$esc_lbl <- factor(unname(em$esc[d$escenario]), levels = unname(em$esc))
    d$modelo_lbl <- factor(unname(em$mod[d$modelo]), levels = unname(em$mod))
    d <- d[order(d$esc_lbl, d$modelo_lbl), ]
    do.call(rbind, lapply(levels(d$esc_lbl), function(es) {
      sd <- d[d$esc_lbl == es, ]
      lbl <- paste(sprintf("%s: %.4f", sd$modelo_lbl, sd$estimado), collapse = "\n")
      tibble::tibble(esc_lbl = factor(es, levels = levels(d$esc_lbl)), texto = lbl)
    }))
  }

  p_roc <- ggplot2::ggplot(
    curvas, ggplot2::aes(x = fpr, y = tpr, colour = modelo_lbl, linetype = modelo_lbl)
  ) +
    ggplot2::geom_abline(slope = 1, intercept = 0, linetype = "dotted", colour = pal[["neutro"]]) +
    ggplot2::geom_path(linewidth = 0.85) +
    ggplot2::geom_label(
      data = mk_anot("roc_auc"), ggplot2::aes(x = 0.98, y = 0.06, label = texto),
      inherit.aes = FALSE, hjust = 1, vjust = 0, size = 2.8, fill = "white", alpha = 0.9
    ) +
    ggplot2::facet_wrap(~esc_lbl, ncol = 2L) +
    ggplot2::scale_colour_manual(values = em$cols) +
    ggplot2::scale_linetype_manual(values = em$lts) +
    ggplot2::labs(title = "A. Curvas ROC ponderadas", x = "1 − Especificidad (FPR)",
                  y = "Sensibilidad (TPR)", colour = "Modelo", linetype = "Modelo") +
    tema_ena(base_size = 9.8)

  p_pr <- ggplot2::ggplot(
    curvas, ggplot2::aes(x = recall, y = precision, colour = modelo_lbl, linetype = modelo_lbl)
  ) +
    ggplot2::geom_path(linewidth = 0.85) +
    ggplot2::geom_label(
      data = mk_anot("pr_auc"), ggplot2::aes(x = 0.03, y = 0.42, label = texto),
      inherit.aes = FALSE, hjust = 0, vjust = 0, size = 2.8, fill = "white", alpha = 0.9
    ) +
    ggplot2::facet_wrap(~esc_lbl, ncol = 2L) +
    ggplot2::scale_colour_manual(values = em$cols) +
    ggplot2::scale_linetype_manual(values = em$lts) +
    ggplot2::coord_cartesian(ylim = c(0.35, 1.0)) +
    ggplot2::labs(title = "B. Curvas Precisión–Recall ponderadas", x = "Sensibilidad (Recall)",
                  y = "Precisión", colour = "Modelo", linetype = "Modelo") +
    tema_ena(base_size = 9.8)

  patchwork::wrap_plots(p_roc, p_pr, ncol = 1L, guides = "collect") +
    patchwork::plot_annotation(
      title = "Desempeño discriminativo ponderado en Test 2025 (n = 151,783 cultivos)",
      caption = "Fuente: ENA 2025 Test (INEI). Ponderado con PESO oficial; Platt Valid 2024."
    ) &
    ggplot2::theme(legend.position = "bottom")
}

interno_fig60_calibracion <- function(tab_dec, tab_met) {
  pal <- paleta_ena()
  em <- interno_etq_modelos()
  df <- tab_dec
  df$modelo_lbl <- factor(unname(em$mod[df$modelo]), levels = unname(em$mod))
  df$esc_lbl <- factor(unname(em$esc[df$escenario]), levels = unname(em$esc))

  ece_df <- tab_met[tab_met$metrica == "ece_10", , drop = FALSE]
  ece_df$esc_lbl <- factor(unname(em$esc[ece_df$escenario]), levels = unname(em$esc))
  ece_df$modelo_lbl <- factor(unname(em$mod[ece_df$modelo]), levels = unname(em$mod))
  ece_df <- ece_df[order(ece_df$esc_lbl, ece_df$modelo_lbl), ]
  anot <- do.call(rbind, lapply(levels(ece_df$esc_lbl), function(es) {
    sd <- ece_df[ece_df$esc_lbl == es, ]
    lbl <- paste(sprintf("%s ECE: %.2f%%", sd$modelo_lbl, 100 * sd$estimado), collapse = "\n")
    tibble::tibble(esc_lbl = factor(es, levels = levels(ece_df$esc_lbl)), texto = lbl)
  }))

  ggplot2::ggplot(
    df, ggplot2::aes(x = prob_media_pond, y = tasa_obs_pond, colour = modelo_lbl)
  ) +
    ggplot2::geom_abline(slope = 1, intercept = 0, linetype = "dashed", colour = pal[["neutro"]]) +
    ggplot2::geom_line(linewidth = 0.8) +
    ggplot2::geom_point(size = 2.1) +
    ggplot2::geom_label(
      data = anot, ggplot2::aes(x = 0.03, y = 0.96, label = texto),
      inherit.aes = FALSE, hjust = 0, vjust = 1, size = 2.9, fill = "white", alpha = 0.9
    ) +
    ggplot2::facet_wrap(~esc_lbl, ncol = 2L) +
    ggplot2::scale_colour_manual(values = em$cols) +
    ggplot2::scale_x_continuous(labels = scales::percent_format(accuracy = 1), limits = c(0, 1)) +
    ggplot2::scale_y_continuous(labels = scales::percent_format(accuracy = 1), limits = c(0, 1)) +
    ggplot2::labs(
      title = "Calibración probabilística por deciles ponderados en Test 2025",
      subtitle = "Recalibración Platt ponderada ajustada exclusivamente en Valid 2024",
      x = "Probabilidad predicha media (decil)", y = "Tasa observada de mercado (ponderada)",
      colour = "Modelo",
      caption = "Fuente: ENA 2025 Test (INEI). Línea discontinua = calibración perfecta (ECE = 0%)."
    ) +
    tema_ena()
}

interno_fig60_sensibilidad <- function(tab_met, tab_sens) {
  pal <- paleta_ena()
  em <- interno_etq_modelos()
  esc_c <- c(ex_ante = "Ex-Ante", completo = "Completo")
  df <- rbind(tab_met, tab_sens)
  df <- df[df$metrica %in% c("roc_auc", "log_loss"), , drop = FALSE]
  df$bloque_lbl <- ifelse(df$bloque == "principal", "Principal (2015-2023)", "Sensibilidad (2023)")
  df$etq <- sprintf("%s — %s", unname(esc_c[df$escenario]), unname(em$mod[df$modelo]))
  df$etq <- factor(df$etq, levels = rev(c(
    "Ex-Ante — LightGBM", "Ex-Ante — XGBoost", "Ex-Ante — ElasticNet",
    "Completo — LightGBM", "Completo — XGBoost", "Completo — ElasticNet"
  )))
  df$met_lbl <- ifelse(df$metrica == "roc_auc", "ROC-AUC (mayor es mejor)",
                       "Log-Loss (menor es mejor)")
  pos <- ggplot2::position_dodge(width = 0.45)

  ggplot2::ggplot(df, ggplot2::aes(x = estimado, y = etq, colour = bloque_lbl)) +
    ggplot2::geom_errorbar(ggplot2::aes(xmin = ic95_inf, xmax = ic95_sup),
                           width = 0.2, linewidth = 0.7, position = pos) +
    ggplot2::geom_point(size = 2.6, position = pos) +
    ggplot2::facet_wrap(~met_lbl, scales = "free_x", ncol = 2L) +
    ggplot2::scale_colour_manual(
      values = c("Principal (2015-2023)" = pal[["primario"]],
                 "Sensibilidad (2023)" = pal[["secundario"]])
    ) +
    ggplot2::labs(
      title = "Robustez ante cambio de marco: Principal (2015-2023) vs Sensibilidad (2023)",
      subtitle = "Evaluación ponderada en Test 2025 con IC 95% por bootstrap de UPM (B = 1,000)",
      x = "Estimación ponderada en Test 2025 (IC 95%)", y = NULL, colour = "Entrenamiento",
      caption = "Fuente: ENA 2025 Test (8,778 UPMs NSEGM). Mismas 1,000 réplicas bootstrap."
    ) +
    tema_ena()
}

interno_fig60_subgrupos <- function(tab_sub) {
  pal <- paleta_ena()
  df <- tab_sub[tab_sub$metrica %in% c("roc_auc", "log_loss"), , drop = FALSE]
  ref <- df[df$dimension == "Global", c("metrica", "estimado"), drop = FALSE]
  sub <- df[df$dimension != "Global", , drop = FALSE]
  sub$etq <- sprintf("%s (n=%s)", sub$subgrupo, scales::comma(sub$n_filas))
  sub$met_lbl <- ifelse(sub$metrica == "roc_auc", "ROC-AUC (mayor es mejor)",
                        "Log-Loss (menor es mejor)")
  ref$met_lbl <- ifelse(ref$metrica == "roc_auc", "ROC-AUC (mayor es mejor)",
                        "Log-Loss (menor es mejor)")
  cols_d <- c("Región natural" = pal[["costa"]], "Tipo de cultivo" = pal[["mercado"]])

  ggplot2::ggplot(sub, ggplot2::aes(x = estimado, y = stats::reorder(etq, estimado),
                                    colour = dimension)) +
    ggplot2::geom_vline(data = ref, ggplot2::aes(xintercept = estimado),
                        linetype = "dashed", colour = pal[["alerta"]], linewidth = 0.6) +
    ggplot2::geom_errorbar(ggplot2::aes(xmin = ic95_inf, xmax = ic95_sup),
                           width = 0.22, linewidth = 0.7) +
    ggplot2::geom_point(size = 2.7) +
    ggplot2::facet_wrap(~met_lbl, scales = "free_x", ncol = 2L) +
    ggplot2::scale_colour_manual(values = cols_d) +
    ggplot2::labs(
      title = "Auditoría por subgrupos en Test 2025 — LightGBM Ex-Ante",
      subtitle = "Línea roja = global Test 2025; barras = IC 95% bootstrap UPM (B = 1,000)",
      x = "Métrica ponderada (IC 95%)", y = NULL, colour = "Dimensión",
      caption = "Fuente: ENA 2025 Test (n = 151,783). Bootstrap por UPM (semilla = 42)."
    ) +
    tema_ena()
}

# Orquestador de las 4 figuras finales comparativas del Paso 9 (PNG 300 dpi + PDF vectorial)
generar_figuras_resultados <- function(rutas_eval_principal,
                                       rutas_resumen_test,
                                       rutas_resumen_sens,
                                       ruta_subgrupos,
                                       dir_out = NULL,
                                       cfg = NULL,
                                       raiz = here::here()) {
  checkmate::assert_character(rutas_eval_principal, min.len = 4L, any.missing = FALSE)
  checkmate::assert_character(rutas_resumen_test, min.len = 2L, any.missing = FALSE)
  checkmate::assert_character(rutas_resumen_sens, min.len = 1L, any.missing = FALSE)
  checkmate::assert_string(ruta_subgrupos, min.chars = 1L)
  if (is.null(cfg)) cfg <- leer_config(raiz = raiz)

  dest_dir <- if (is.null(dir_out)) {
    ruta_resultados("60_figuras", "figuras", raiz = raiz)
  } else {
    asegurar_directorio(ruta_proyecto(dir_out, raiz = raiz))
  }

  rutas_pred <- rutas_eval_principal[grepl("_pred_test2025\\.parquet$", rutas_eval_principal)]
  tab_met <- utils::read.csv(rutas_resumen_test[[1L]], stringsAsFactors = FALSE)
  tab_dec <- utils::read.csv(rutas_resumen_test[[2L]], stringsAsFactors = FALSE)
  tab_sens <- utils::read.csv(rutas_resumen_sens[[1L]], stringsAsFactors = FALSE)
  tab_sub <- utils::read.csv(ruta_subgrupos, stringsAsFactors = FALSE)

  r1 <- guardar_figura_ena(
    interno_fig60_roc_pr(rutas_pred, tab_met, cfg = cfg), dest_dir,
    "60_fig1_curvas_roc_pr_test2025", width = 10.2, height = 7.4
  )
  r2 <- guardar_figura_ena(
    interno_fig60_calibracion(tab_dec, tab_met), dest_dir,
    "60_fig2_calibracion_test2025", width = 9.8, height = 4.9
  )
  r3 <- guardar_figura_ena(
    interno_fig60_sensibilidad(tab_met, tab_sens), dest_dir,
    "60_fig3_sensibilidad_2023", width = 10.2, height = 5.2
  )
  r4 <- guardar_figura_ena(
    interno_fig60_subgrupos(tab_sub), dest_dir,
    "60_fig4_subgrupos_test2025", width = 10.2, height = 5.2
  )

  rutas <- c(r1, r2, r3, r4)
  logger::log_info("Etapa 60 figuras OK: {length(rutas)} archivos (4 PNG + 4 PDF) en {dest_dir}")
  rutas
}
