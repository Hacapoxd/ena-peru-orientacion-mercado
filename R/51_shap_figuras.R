# Etapa 51 (Paso 8): Figuras publicables de explicabilidad SHAP (shapviz + paleta R/utils_viz.R)
# Referencias: docs/DECISIONES_VARIABLES_ENA.md v1.2.6 (interpretación asociativa/predictiva)

interno_fig_shap_importancia <- function(tab_imp) {
  pal <- paleta_ena()
  df <- utils::head(tab_imp[order(-tab_imp$shap_abs_pond), ], 15L)
  df$etq_y <- stats::reorder(df$etiqueta, df$shap_abs_pond)
  df$etq_val <- sprintf("%.3f (%.1f%%)", df$shap_abs_pond, df$pct_importancia_pond)
  cols_niv <- c("Cultivo" = pal[["mercado"]], "UA" = pal[["primario"]],
                "Titular" = pal[["secundario"]])

  ggplot2::ggplot(df, ggplot2::aes(x = shap_abs_pond, y = etq_y, fill = nivel)) +
    ggplot2::geom_col(width = 0.72) +
    ggplot2::geom_text(ggplot2::aes(label = etq_val), hjust = -0.08, size = 2.9,
                       fontface = "bold", colour = "#1F2937") +
    ggplot2::scale_fill_manual(values = cols_niv) +
    ggplot2::scale_x_continuous(expand = ggplot2::expansion(mult = c(0, 0.28))) +
    ggplot2::labs(
      title = "Importancia global SHAP ponderada — Modelo LightGBM Ex-Ante (Top 15)",
      subtitle = "Media ponderada de |SHAP| en log-odds sobre todo Test 2025 (PESO oficial INEI)",
      x = "Importancia global: media ponderada de |SHAP| (log-odds)", y = NULL,
      fill = "Nivel de variable",
      caption = paste(
        "Fuente: ENA 2025 Test (n = 151,783).",
        "TreeSHAP exacto; interpretación predictiva, no causal."
      )
    ) +
    tema_ena()
}

interno_fig_shap_beeswarm <- function(sv_obj) {
  pal <- paleta_ena()
  shapviz::sv_importance(
    sv_obj, kind = "beeswarm", max_display = 12L, size = 0.7, alpha = 0.55
  ) +
    ggplot2::scale_colour_gradient(low = pal[["costa"]], high = pal[["sierra"]]) +
    ggplot2::labs(
      title = "Dirección e intensidad de los efectos SHAP — LightGBM Ex-Ante (Top 12)",
      subtitle = "SHAP > 0 empuja hacia venta al mercado; SHAP < 0 empuja hacia autoconsumo",
      x = "Valor SHAP (contribución en log-odds)", y = NULL,
      caption = paste(
        "Fuente: ENA 2025 Test (muestra reproducible n = 12,000).",
        "Color = valor relativo de la variable."
      )
    ) +
    tema_ena()
}

interno_fig_shap_dependencia <- function(sv_obj, top4_etq) {
  pal <- paleta_ena()
  paneles <- lapply(top4_etq, function(v) {
    shapviz::sv_dependence(
      sv_obj, v = v, color_var = "auto", size = 0.65, alpha = 0.45
    ) +
      ggplot2::geom_hline(yintercept = 0, linetype = "dashed", colour = pal[["neutro"]],
                          linewidth = 0.45) +
      ggplot2::scale_colour_gradient(low = pal[["costa"]], high = pal[["sierra"]]) +
      ggplot2::labs(title = v, y = "SHAP (log-odds)") +
      tema_ena(base_size = 9.2)
  })
  patchwork::wrap_plots(paneles, ncol = 2L) +
    patchwork::plot_annotation(
      title = "Efectos no lineales e interacciones SHAP de las 4 predictoras principales (Ex-Ante)",
      subtitle = "Color automático = variable con mayor interacción detectada por TreeSHAP",
      caption = paste(
        "Fuente: ENA 2025 Test (muestra n = 12,000, semilla = 42).",
        "Interpretación predictiva, no causal."
      )
    )
}

interno_fig_shap_waterfall <- function(obj_plot) {
  pal <- paleta_ena()
  sv_c <- shapviz::shapviz(
    obj_plot$s_casos, X = obj_plot$x_casos, baseline = obj_plot$baseline
  )
  mc <- obj_plot$meta_casos
  pc <- obj_plot$prob_casos

  t1 <- sprintf("A. Caso mercado (%s, p = %.1f%%)", mc$P204_NOM[1L], 100 * pc[1L])
  t2 <- sprintf("B. Caso autoconsumo (%s, p = %.1f%%)", mc$P204_NOM[2L], 100 * pc[2L])

  p1 <- shapviz::sv_waterfall(
    sv_c, row_id = 1L, max_display = 9L,
    fill_colors = c(pal[["mercado"]], pal[["autoconsumo"]])
  ) +
    ggplot2::labs(title = t1, x = "Log-odds acumulado") +
    tema_ena(base_size = 9.2)

  p2 <- shapviz::sv_waterfall(
    sv_c, row_id = 2L, max_display = 9L,
    fill_colors = c(pal[["mercado"]], pal[["autoconsumo"]])
  ) +
    ggplot2::labs(title = t2, x = "Log-odds acumulado") +
    tema_ena(base_size = 9.2)

  patchwork::wrap_plots(p1, p2, ncol = 2L) +
    patchwork::plot_annotation(
      title = "Explicación local (SHAP waterfall) de dos cultivos reales de Test 2025 (Ex-Ante)",
      caption = paste(
        "Fuente: ENA 2025 Test.",
        "E[f(x)] = valor base del modelo; f(x) = predicción en log-odds."
      )
    )
}

# Orquestador de las 4 figuras publicables SHAP (PNG 300 dpi + PDF vectorial)
generar_figuras_shap <- function(rutas_shap,
                                 dir_out = NULL,
                                 cfg = NULL,
                                 raiz = here::here()) {
  checkmate::assert_character(rutas_shap, min.len = 5L, any.missing = FALSE)
  if (is.null(cfg)) cfg <- leer_config(raiz = raiz)

  dest_dir <- if (is.null(dir_out)) {
    ruta_resultados("50_shap", "figuras", raiz = raiz)
  } else {
    asegurar_directorio(ruta_proyecto(dir_out, raiz = raiz))
  }

  tab_imp <- utils::read.csv(rutas_shap[[1L]], stringsAsFactors = FALSE)
  obj_plot <- readRDS(rutas_shap[[5L]])
  sv_obj <- shapviz::shapviz(
    obj_plot$s_plot, X = obj_plot$x_plot, baseline = obj_plot$baseline
  )

  r1 <- guardar_figura_ena(
    interno_fig_shap_importancia(tab_imp), dest_dir,
    "50_fig1_shap_importancia_ex_ante", width = 9.2, height = 5.8
  )
  r2 <- guardar_figura_ena(
    interno_fig_shap_beeswarm(sv_obj), dest_dir,
    "50_fig2_shap_beeswarm_ex_ante", width = 9.2, height = 6.0
  )
  r3 <- guardar_figura_ena(
    interno_fig_shap_dependencia(sv_obj, obj_plot$top4_etq), dest_dir,
    "50_fig3_shap_dependencia_top4", width = 10.6, height = 7.2
  )
  r4 <- guardar_figura_ena(
    interno_fig_shap_waterfall(obj_plot), dest_dir,
    "50_fig4_shap_waterfall_casos", width = 11.4, height = 5.6
  )

  rutas <- c(r1, r2, r3, r4)
  logger::log_info(
    "Etapa 51 SHAP figuras OK: {length(rutas)} archivos (4 PNG + 4 PDF) en {dest_dir}"
  )
  rutas
}
