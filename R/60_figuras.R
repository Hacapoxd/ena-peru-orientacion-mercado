# Etapa 60 (Paso 9): Subgrupos Test 2025 y 7 figuras individuales formato columna IEEE
# Referencias: docs/DECISIONES_VARIABLES_ENA.md v1.2.8; paleta única en R/utils_viz.R
# Regla estricta: 1 solo panel por imagen (sin facets/patchwork), listas para IEEE doble columna.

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

interno_curvas_roc <- function(ruta_pred, escenario, modelo, cfg, n_puntos = 200L) {
  con <- interno_duckdb_memoria(cfg)
  on.exit(cerrar_duckdb(con), add = TRUE)
  crear_vista_parquet(con, "v_c60", ruta_pred)
  df <- DBI::dbGetQuery(con, "SELECT ORIENTACION_MERCADO, PESO, prob_calibrada FROM v_c60")
  ord <- order(df$prob_calibrada, decreasing = TRUE)
  y <- as.numeric(df$ORIENTACION_MERCADO[ord])
  w <- as.numeric(df$PESO[ord])
  p <- as.numeric(df$prob_calibrada[ord])
  cambio <- c(which(p[-1L] != p[-length(p)]), length(p))
  tpr <- c(0, cumsum(w * y)[cambio] / sum(w * y))
  fpr <- c(0, cumsum(w * (1 - y))[cambio] / sum(w * (1 - y)))
  m <- length(tpr)
  idx <- unique(c(1L, round(seq(1, m, length.out = min(as.integer(n_puntos), m))), m))
  tibble::tibble(escenario = escenario, modelo = modelo, fpr = fpr[idx], tpr = tpr[idx])
}

interno_fig_ieee_serie <- function(tab_serie) {
  pal <- paleta_ena()
  df <- tab_serie
  df$grp <- ifelse(df$ANIO <= 2019L, "a", ifelse(df$ANIO <= 2022L, "b", "c"))
  df$marco <- ifelse(df$MARCO == "CONGLOMERADO", "CENAGRO (2015–2022)", "MIDAGRI (2023)")
  df$etq <- sprintf("%.1f%%", 100 * df$prevalencia_pond)
  y_min <- max(0, min(df$ic95_inf) - 0.05)
  y_max <- min(1, max(df$ic95_sup) + 0.07)

  ggplot2::ggplot(df, ggplot2::aes(x = ANIO, y = prevalencia_pond, colour = marco)) +
    ggplot2::geom_vline(xintercept = 2022.5, linetype = "dashed", colour = pal[["alerta"]],
                        linewidth = 0.55) +
    ggplot2::geom_line(ggplot2::aes(group = grp), linewidth = 0.8) +
    ggplot2::geom_errorbar(ggplot2::aes(ymin = ic95_inf, ymax = ic95_sup),
                           width = 0.2, linewidth = 0.55) +
    ggplot2::geom_point(size = 2.2) +
    ggplot2::geom_text(ggplot2::aes(y = ic95_sup + 0.016, label = etq),
                       size = 2.6, fontface = "bold", show.legend = FALSE) +
    ggplot2::annotate("text", x = 2020, y = y_min + 0.015, label = "Sin ENA\n2020",
                      size = 2.5, colour = pal[["neutro"]], fontface = "italic") +
    ggplot2::annotate("text", x = 2022.35, y = y_max - 0.012, hjust = 1,
                      label = "Cambio de marco", size = 2.5, colour = pal[["alerta"]],
                      fontface = "italic") +
    ggplot2::scale_colour_manual(
      values = c("CENAGRO (2015–2022)" = pal[["primario"]],
                 "MIDAGRI (2023)" = pal[["secundario"]])
    ) +
    ggplot2::scale_x_continuous(breaks = c(2015, 2016, 2017, 2018, 2019, 2021, 2022, 2023)) +
    ggplot2::scale_y_continuous(labels = scales::percent_format(accuracy = 1),
                                limits = c(y_min, y_max)) +
    ggplot2::labs(x = "Año de encuesta", y = "Orientación al mercado (%)", colour = NULL) +
    tema_ena(base_size = 9.0)
}

interno_fig_ieee_depto <- function(tab_geo) {
  pal <- paleta_ena()
  reg <- tab_geo[tab_geo$nivel_geo == "REGION", , drop = FALSE]
  dep <- tab_geo[tab_geo$nivel_geo == "CCDD", , drop = FALSE]
  dep$etq <- ifelse(dep$n_filas < 100L, sprintf("%s (n=%d)", dep$nombre, dep$n_filas), dep$nombre)
  dep$etq <- stats::reorder(dep$etq, dep$prevalencia_pond)
  cols_r <- c("Costa" = pal[["costa"]], "Sierra" = pal[["sierra"]], "Selva" = pal[["selva"]])

  ggplot2::ggplot(dep, ggplot2::aes(x = prevalencia_pond, y = etq, colour = region_modal)) +
    ggplot2::geom_vline(
      data = reg, ggplot2::aes(xintercept = prevalencia_pond, colour = nombre),
      linetype = "dashed", linewidth = 0.5, alpha = 0.85, show.legend = FALSE
    ) +
    ggplot2::geom_errorbar(ggplot2::aes(xmin = ic95_inf, xmax = ic95_sup),
                           width = 0.25, linewidth = 0.55) +
    ggplot2::geom_point(size = 2.0) +
    ggplot2::scale_colour_manual(values = cols_r) +
    ggplot2::scale_x_continuous(labels = scales::percent_format(accuracy = 1),
                                limits = c(0, 1.0)) +
    ggplot2::labs(x = "Orientación al mercado ponderada (IC 95%)", y = NULL,
                  colour = "Región modal") +
    tema_ena(base_size = 8.6)
}

interno_fig_ieee_roc <- function(rutas_pred, tab_met, cfg) {
  pal <- paleta_ena()
  mod_m <- c(lightgbm = "LightGBM", xgboost = "XGBoost", elasticnet = "ElasticNet")
  esc_m <- c(ex_ante = "Ex-Ante", completo = "Completo")
  cols_m <- c("LightGBM" = pal[["mercado"]], "XGBoost" = pal[["costa"]],
              "ElasticNet" = pal[["sierra"]])

  curvas <- do.call(rbind, lapply(rutas_pred, function(rp) {
    bn <- basename(rp)
    esc <- ifelse(grepl("^42_ex_ante_", bn), "ex_ante", "completo")
    mod <- sub("^42_(ex_ante|completo)_(lightgbm|xgboost|elasticnet)_pred_test2025\\.parquet$",
               "\\2", bn)
    interno_curvas_roc(rp, esc, mod, cfg = cfg)
  }))
  curvas$mod_lbl <- factor(unname(mod_m[curvas$modelo]), levels = unname(mod_m))
  curvas$esc_lbl <- factor(unname(esc_m[curvas$escenario]), levels = unname(esc_m))

  d_auc <- tab_met[tab_met$metrica == "roc_auc", , drop = FALSE]
  d_auc$esc_lbl <- factor(unname(esc_m[d_auc$escenario]), levels = unname(esc_m))
  d_auc$mod_lbl <- factor(unname(mod_m[d_auc$modelo]), levels = unname(mod_m))
  d_auc <- d_auc[order(d_auc$esc_lbl, d_auc$mod_lbl), ]
  txt <- paste(
    sprintf("%s %s: %.4f", d_auc$esc_lbl, d_auc$mod_lbl, d_auc$estimado),
    collapse = "\n"
  )

  ggplot2::ggplot(
    curvas, ggplot2::aes(x = fpr, y = tpr, colour = mod_lbl, linetype = esc_lbl)
  ) +
    ggplot2::geom_abline(slope = 1, intercept = 0, linetype = "dotted", colour = pal[["neutro"]]) +
    ggplot2::geom_path(linewidth = 0.78) +
    ggplot2::annotate("label", x = 0.99, y = 0.03, label = txt, hjust = 1, vjust = 0,
                      size = 2.45, fill = "white", alpha = 0.92, lineheight = 1.05) +
    ggplot2::scale_colour_manual(values = cols_m) +
    ggplot2::scale_linetype_manual(values = c("Ex-Ante" = "solid", "Completo" = "dashed")) +
    ggplot2::labs(x = "1 − Especificidad (FPR)", y = "Sensibilidad (TPR)",
                  colour = NULL, linetype = NULL) +
    tema_ena(base_size = 9.0) +
    ggplot2::theme(legend.box = "vertical", legend.margin = ggplot2::margin(0, 0, 0, 0))
}

interno_fig_ieee_cal <- function(tab_dec, tab_met) {
  pal <- paleta_ena()
  mod_m <- c(lightgbm = "LightGBM", xgboost = "XGBoost", elasticnet = "ElasticNet")
  cols_m <- c("LightGBM" = pal[["mercado"]], "XGBoost" = pal[["costa"]],
              "ElasticNet" = pal[["sierra"]])

  df <- tab_dec[tab_dec$escenario == "ex_ante", , drop = FALSE]
  df$mod_lbl <- factor(unname(mod_m[df$modelo]), levels = unname(mod_m))
  ece <- tab_met[tab_met$escenario == "ex_ante" & tab_met$metrica == "ece_10", , drop = FALSE]
  ece$mod_lbl <- factor(unname(mod_m[ece$modelo]), levels = unname(mod_m))
  ece <- ece[order(ece$mod_lbl), ]
  txt <- paste(sprintf("%s ECE: %.2f%%", ece$mod_lbl, 100 * ece$estimado), collapse = "\n")

  ggplot2::ggplot(
    df, ggplot2::aes(x = prob_media_pond, y = tasa_obs_pond, colour = mod_lbl)
  ) +
    ggplot2::geom_abline(slope = 1, intercept = 0, linetype = "dashed", colour = pal[["neutro"]]) +
    ggplot2::geom_line(linewidth = 0.8) +
    ggplot2::geom_point(size = 2.0) +
    ggplot2::annotate("label", x = 0.03, y = 0.97, label = txt, hjust = 0, vjust = 1,
                      size = 2.6, fill = "white", alpha = 0.92) +
    ggplot2::scale_colour_manual(values = cols_m) +
    ggplot2::scale_x_continuous(labels = scales::percent_format(accuracy = 1), limits = c(0, 1)) +
    ggplot2::scale_y_continuous(labels = scales::percent_format(accuracy = 1), limits = c(0, 1)) +
    ggplot2::labs(x = "Probabilidad predicha media (decil)",
                  y = "Tasa observada de mercado (%)", colour = NULL) +
    tema_ena(base_size = 9.0)
}

interno_fig_ieee_sens <- function(tab_met, tab_sens) {
  pal <- paleta_ena()
  mod_m <- c(lightgbm = "LightGBM", xgboost = "XGBoost", elasticnet = "ElasticNet")
  esc_m <- c(ex_ante = "Ex-Ante", completo = "Completo")
  df <- rbind(tab_met, tab_sens)
  df <- df[df$metrica == "roc_auc", , drop = FALSE]
  df$blq <- ifelse(df$bloque == "principal", "Principal (2015–2023)", "Sensibilidad (2023)")
  df$etq <- sprintf("%s — %s", unname(esc_m[df$escenario]), unname(mod_m[df$modelo]))
  df$etq <- factor(df$etq, levels = rev(c(
    "Ex-Ante — LightGBM", "Ex-Ante — XGBoost", "Ex-Ante — ElasticNet",
    "Completo — LightGBM", "Completo — XGBoost", "Completo — ElasticNet"
  )))
  pos <- ggplot2::position_dodge(width = 0.45)

  ggplot2::ggplot(df, ggplot2::aes(x = estimado, y = etq, colour = blq)) +
    ggplot2::geom_errorbar(ggplot2::aes(xmin = ic95_inf, xmax = ic95_sup),
                           width = 0.22, linewidth = 0.65, position = pos) +
    ggplot2::geom_point(size = 2.3, position = pos) +
    ggplot2::scale_colour_manual(
      values = c("Principal (2015–2023)" = pal[["primario"]],
                 "Sensibilidad (2023)" = pal[["secundario"]])
    ) +
    ggplot2::labs(x = "ROC-AUC ponderado en Test 2025 (IC 95% UPM)", y = NULL, colour = NULL) +
    tema_ena(base_size = 9.0)
}

interno_fig_ieee_shap <- function(tab_shap) {
  pal <- paleta_ena()
  df <- utils::head(tab_shap[order(-tab_shap$shap_abs_pond), ], 12L)
  df$etq_y <- stats::reorder(df$etiqueta, df$shap_abs_pond)
  df$etq_v <- sprintf("%.3f (%.1f%%)", df$shap_abs_pond, df$pct_importancia_pond)
  cols_n <- c("Cultivo" = pal[["mercado"]], "UA" = pal[["primario"]],
              "Titular" = pal[["secundario"]])

  ggplot2::ggplot(df, ggplot2::aes(x = shap_abs_pond, y = etq_y, fill = nivel)) +
    ggplot2::geom_col(width = 0.72) +
    ggplot2::geom_text(ggplot2::aes(label = etq_v), hjust = -0.07, size = 2.55,
                       fontface = "bold", colour = "#1F2937") +
    ggplot2::scale_fill_manual(values = cols_n) +
    ggplot2::scale_x_continuous(expand = ggplot2::expansion(mult = c(0, 0.34))) +
    ggplot2::labs(x = "Media ponderada de |SHAP| (log-odds)", y = NULL, fill = "Nivel") +
    tema_ena(base_size = 8.8)
}

interno_fig_ieee_shap_regional <- function(tab_shap, tab_shap_reg) {
  pal <- paleta_ena()
  top8 <- utils::head(tab_shap[order(-tab_shap$shap_abs_pond), ], 8L)
  df <- tab_shap_reg[tab_shap_reg$variable %in% top8$variable, , drop = FALSE]
  df$etq_y <- factor(df$etiqueta, levels = rev(top8$etiqueta))
  df$region_nombre <- factor(df$region_nombre, levels = c("Costa", "Sierra", "Selva"))
  df$pct_prop <- df$pct_importancia_pond / 100

  rng <- stats::aggregate(pct_prop ~ etq_y, data = df, FUN = function(z) c(min(z), max(z)))
  rng_df <- data.frame(
    etq_y = rng$etq_y,
    x_min = rng$pct_prop[, 1L],
    x_max = rng$pct_prop[, 2L]
  )
  cols_r <- c("Costa" = pal[["costa"]], "Sierra" = pal[["sierra"]], "Selva" = pal[["selva"]])
  shps_r <- c("Costa" = 16L, "Sierra" = 17L, "Selva" = 15L)

  ggplot2::ggplot(df, ggplot2::aes(x = pct_prop, y = etq_y)) +
    ggplot2::geom_segment(
      data = rng_df,
      ggplot2::aes(x = x_min, xend = x_max, y = etq_y, yend = etq_y),
      colour = "#9CA3AF", linewidth = 0.75, inherit.aes = FALSE
    ) +
    ggplot2::geom_point(
      ggplot2::aes(colour = region_nombre, shape = region_nombre),
      size = 2.7
    ) +
    ggplot2::scale_colour_manual(values = cols_r) +
    ggplot2::scale_shape_manual(values = shps_r) +
    ggplot2::scale_x_continuous(
      labels = scales::percent_format(accuracy = 1),
      limits = c(0, 0.22),
      breaks = seq(0, 0.20, by = 0.05)
    ) +
    ggplot2::labs(
      x = "Participación en la importancia TreeSHAP regional (%)",
      y = NULL, colour = "Región", shape = "Región"
    ) +
    tema_ena(base_size = 8.8)
}

# Orquestador de las 7 figuras individuales formato columna IEEE (PNG 300 dpi + PDF)
generar_figuras_resultados <- function(rutas_eda_tablas,
                                       rutas_eval_principal,
                                       rutas_resumen_test,
                                       rutas_resumen_sens,
                                       rutas_shap,
                                       dir_out = NULL,
                                       cfg = NULL,
                                       raiz = here::here()) {
  checkmate::assert_character(rutas_eda_tablas, min.len = 3L, any.missing = FALSE)
  checkmate::assert_character(rutas_eval_principal, min.len = 4L, any.missing = FALSE)
  checkmate::assert_character(rutas_resumen_test, min.len = 2L, any.missing = FALSE)
  checkmate::assert_character(rutas_resumen_sens, min.len = 1L, any.missing = FALSE)
  checkmate::assert_character(rutas_shap, min.len = 3L, any.missing = FALSE)
  if (is.null(cfg)) cfg <- leer_config(raiz = raiz)

  dest_dir <- if (is.null(dir_out)) {
    ruta_resultados("60_figuras", "figuras", raiz = raiz)
  } else {
    asegurar_directorio(ruta_proyecto(dir_out, raiz = raiz))
  }

  tab_serie <- utils::read.csv(rutas_eda_tablas[[2L]], stringsAsFactors = FALSE)
  tab_geo <- utils::read.csv(rutas_eda_tablas[[3L]], stringsAsFactors = FALSE)
  rutas_pred <- rutas_eval_principal[grepl("_pred_test2025\\.parquet$", rutas_eval_principal)]
  tab_met <- utils::read.csv(rutas_resumen_test[[1L]], stringsAsFactors = FALSE)
  tab_dec <- utils::read.csv(rutas_resumen_test[[2L]], stringsAsFactors = FALSE)
  tab_sens <- utils::read.csv(rutas_resumen_sens[[1L]], stringsAsFactors = FALSE)
  tab_shap <- utils::read.csv(rutas_shap[[1L]], stringsAsFactors = FALSE)
  tab_shap_reg <- utils::read.csv(rutas_shap[[3L]], stringsAsFactors = FALSE)

  r1 <- guardar_figura_ena(interno_fig_ieee_serie(tab_serie), dest_dir,
                           "60_fig1_serie_temporal", width = 4.8, height = 3.2)
  r2 <- guardar_figura_ena(interno_fig_ieee_depto(tab_geo), dest_dir,
                           "60_fig2_departamentos_regiones", width = 4.8, height = 5.4)
  r3 <- guardar_figura_ena(interno_fig_ieee_roc(rutas_pred, tab_met, cfg), dest_dir,
                           "60_fig3_roc_test2025", width = 4.8, height = 3.8)
  r4 <- guardar_figura_ena(interno_fig_ieee_cal(tab_dec, tab_met), dest_dir,
                           "60_fig4_calibracion_ex_ante", width = 4.8, height = 3.6)
  r5 <- guardar_figura_ena(interno_fig_ieee_sens(tab_met, tab_sens), dest_dir,
                           "60_fig5_sensibilidad_2023", width = 4.9, height = 3.3)
  r6 <- guardar_figura_ena(interno_fig_ieee_shap(tab_shap), dest_dir,
                           "60_fig6_shap_importancia", width = 5.0, height = 3.7)
  r7 <- guardar_figura_ena(interno_fig_ieee_shap_regional(tab_shap, tab_shap_reg), dest_dir,
                           "60_fig7_shap_regional", width = 4.9, height = 3.2)

  rutas <- c(r1, r2, r3, r4, r5, r6, r7)
  logger::log_info("Etapa 60 figuras IEEE OK: {length(rutas)} archivos (7 PNG + 7 PDF)")
  rutas
}
