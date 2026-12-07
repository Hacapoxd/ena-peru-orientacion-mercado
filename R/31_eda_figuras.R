# Etapa 31 (Paso 6): Figuras publicables del EDA ponderado SOLO en Train (2015-2023)
# Referencias: docs/DECISIONES_VARIABLES_ENA.md v1.2.4 (§6), docs/CONTEXTO_PROYECTO_ENA.md (§5)
# Paleta única y tema sobrio definidos en R/utils_viz.R; exporta PNG (300 dpi) + PDF vectorial.

interno_fig1_serie <- function(tab_serie) {
  pal <- paleta_ena()
  df <- tab_serie
  df$grupo_trazo <- ifelse(df$ANIO <= 2019L, "pre2020",
                           ifelse(df$ANIO <= 2022L, "cenagro_post", "midagri"))
  df$marco_etq <- ifelse(df$MARCO == "CONGLOMERADO", "CENAGRO (2015-2022)", "MIDAGRI (2023)")
  df$etq <- sprintf("%.1f%%", 100 * df$prevalencia_pond)
  y_min <- max(0, min(df$ic95_inf) - 0.06)
  y_max <- min(1, max(df$ic95_sup) + 0.08)

  ggplot2::ggplot(df, ggplot2::aes(x = ANIO, y = prevalencia_pond, colour = marco_etq)) +
    ggplot2::geom_vline(xintercept = 2022.5, linetype = "dashed", colour = pal[["alerta"]],
                        linewidth = 0.6) +
    ggplot2::geom_line(ggplot2::aes(group = grupo_trazo), linewidth = 0.9) +
    ggplot2::geom_errorbar(ggplot2::aes(ymin = ic95_inf, ymax = ic95_sup),
                           width = 0.18, linewidth = 0.65) +
    ggplot2::geom_point(size = 2.8) +
    ggplot2::geom_text(ggplot2::aes(y = ic95_sup + 0.014, label = etq),
                       size = 3.0, fontface = "bold", show.legend = FALSE) +
    ggplot2::annotate("text", x = 2020, y = y_min + 0.015, label = "Sin ENA\n2020",
                      size = 2.9, colour = pal[["neutro"]], fontface = "italic") +
    ggplot2::annotate("text", x = 2022.4, y = y_max - 0.015, hjust = 1,
                      label = "Cambio de marco\n(mayor SE en 2023)",
                      size = 2.9, colour = pal[["alerta"]], fontface = "italic") +
    ggplot2::scale_colour_manual(
      values = c("CENAGRO (2015-2022)" = pal[["primario"]],
                 "MIDAGRI (2023)" = pal[["secundario"]])
    ) +
    ggplot2::scale_x_continuous(breaks = c(2015, 2016, 2017, 2018, 2019, 2021, 2022, 2023)) +
    ggplot2::scale_y_continuous(labels = scales::percent_format(accuracy = 1),
                                limits = c(y_min, y_max)) +
    ggplot2::labs(
      title = "Orientación al mercado de cultivos cosechados en Train (2015-2023)",
      subtitle = "Prevalencia ponderada con IC 95% por diseño muestral (UPM_GRUPO, strata = ANIO)",
      x = "Año de encuesta", y = "Cultivos con venta al mercado (%)", colour = "Marco muestral",
      caption = "Fuente: ENA 2015-2023 (INEI), Train (n = 908,182 filas). Sin datos de 2024-2025."
    ) +
    tema_ena()
}

interno_fig2_geografia <- function(tab_geo) {
  pal <- paleta_ena()
  reg <- tab_geo[tab_geo$nivel_geo == "REGION", , drop = FALSE]
  dep <- tab_geo[tab_geo$nivel_geo == "CCDD", , drop = FALSE]
  dep$etq_dep <- ifelse(
    dep$n_filas < 100L, sprintf("%s (n=%d)", dep$nombre, dep$n_filas), dep$nombre
  )
  dep$etq_dep <- stats::reorder(dep$etq_dep, dep$prevalencia_pond)
  cols_reg <- c("Costa" = pal[["costa"]], "Sierra" = pal[["sierra"]], "Selva" = pal[["selva"]])
  sub_reg <- paste(
    sprintf("%s: %.1f%%", reg$nombre, 100 * reg$prevalencia_pond), collapse = "  |  "
  )

  ggplot2::ggplot(dep, ggplot2::aes(x = prevalencia_pond, y = etq_dep, colour = region_modal)) +
    ggplot2::geom_vline(
      data = reg, ggplot2::aes(xintercept = prevalencia_pond, colour = nombre),
      linetype = "dashed", linewidth = 0.55, alpha = 0.8, show.legend = FALSE
    ) +
    ggplot2::geom_errorbar(ggplot2::aes(xmin = ic95_inf, xmax = ic95_sup),
                           width = 0.25, linewidth = 0.6) +
    ggplot2::geom_point(size = 2.5) +
    ggplot2::scale_colour_manual(values = cols_reg) +
    ggplot2::scale_x_continuous(labels = scales::percent_format(accuracy = 1),
                                limits = c(0, 1.02)) +
    ggplot2::labs(
      title = "Brecha departamental y regional en orientación al mercado (Train 2015-2023)",
      subtitle = paste0("Líneas discontinuas = promedio regional ponderado (", sub_reg, ")"),
      x = "Cultivos orientados al mercado (% ponderado, IC 95%)", y = NULL,
      colour = "Región natural modal",
      caption = paste(
        "Fuente: ENA 2015-2023 (INEI). Departamentos coloreados según región modal ponderada."
      )
    ) +
    tema_ena()
}

interno_fig3_top15 <- function(tab_top) {
  pal <- paleta_ena()
  df <- tab_top
  df$etq_y <- sprintf("%s (n=%s)", df$P204_NOM, scales::comma(df$n_filas))
  df$etq_y <- stats::reorder(df$etq_y, df$prevalencia_pond)
  df$etq_val <- sprintf("%.1f%%", 100 * df$prevalencia_pond)
  df$orient <- ifelse(df$prevalencia_pond >= 0.5, "Mayoritariamente mercado (>=50%)",
                      "Mayoritariamente autoconsumo (<50%)")

  ggplot2::ggplot(df, ggplot2::aes(x = prevalencia_pond, y = etq_y, colour = orient)) +
    ggplot2::geom_vline(xintercept = 0.5, linetype = "dotted", colour = pal[["neutro"]],
                        linewidth = 0.55) +
    ggplot2::geom_segment(ggplot2::aes(x = 0, xend = prevalencia_pond, yend = etq_y),
                          linewidth = 0.7, alpha = 0.6) +
    ggplot2::geom_errorbar(ggplot2::aes(xmin = ic95_inf, xmax = ic95_sup),
                           width = 0.25, linewidth = 0.65) +
    ggplot2::geom_point(size = 2.7) +
    ggplot2::geom_text(ggplot2::aes(x = ic95_sup + 0.015, label = etq_val),
                       hjust = 0, size = 3.0, fontface = "bold", show.legend = FALSE) +
    ggplot2::scale_colour_manual(
      values = c("Mayoritariamente mercado (>=50%)" = pal[["mercado"]],
                 "Mayoritariamente autoconsumo (<50%)" = pal[["autoconsumo"]])
    ) +
    ggplot2::scale_x_continuous(labels = scales::percent_format(accuracy = 1),
                                limits = c(0, 1.09)) +
    ggplot2::labs(
      title = "Top 15 cultivos más frecuentes según orientación al mercado (Train 2015-2023)",
      subtitle = "Prevalencia ponderada con IC 95% por diseño muestral (UPM_GRUPO)",
      x = "Cultivos con venta al mercado (%)", y = NULL, colour = NULL,
      caption = "Fuente: ENA 2015-2023 (INEI). Seleccionados por volumen de registros en Train."
    ) +
    tema_ena()
}

interno_fig4_numericas_log1p <- function(ruta_train, cfg, raiz) {
  pal <- paleta_ena()
  con <- interno_duckdb_memoria(cfg)
  on.exit(cerrar_duckdb(con), add = TRUE)
  crear_vista_parquet(con, "v_f4", ruta_proyecto(ruta_train, raiz = raiz))

  max_tr <- max(as.integer(unlist(cfg$particion$principal$train)))
  max_a <- as.integer(DBI::dbGetQuery(con, "SELECT MAX(ANIO) AS m FROM v_f4")$m[[1L]])
  if (is.na(max_a) || max_a > max_tr) stop("Fuga detectada en Figura 4.", call. = FALSE)

  df <- DBI::dbGetQuery(con, paste(
    "SELECT ORIENTACION_MERCADO, PESO, PRODUCCION_KG, P217_SUP_ha, P104_SUP_ha, P1001A_TOTAL",
    "FROM v_f4"
  ))
  vars_etq <- c(
    PRODUCCION_KG = "Producción cosechada (kg)",
    P217_SUP_ha = "Superficie cosechada (ha)",
    P104_SUP_ha = "Superficie total de la UA (ha)",
    P1001A_TOTAL = "Gasto agrícola real (S/ dic. 2021)"
  )
  probs <- c(0.10, 0.25, 0.50, 0.75, 0.90)
  res <- do.call(rbind, lapply(names(vars_etq), function(v) {
    do.call(rbind, lapply(c(0L, 1L), function(g) {
      idx <- df$ORIENTACION_MERCADO == g
      ql <- interno_cuantiles_ponderados(log1p(df[[v]][idx]), df$PESO[idx], probs = probs)
      qm_orig <- interno_cuantiles_ponderados(df[[v]][idx], df$PESO[idx], probs = 0.50)[["p50"]]
      tibble::tibble(
        panel = vars_etq[[v]],
        grupo = ifelse(g == 1L, "Mercado", "Autoconsumo"),
        p10 = ql[["p10"]], p25 = ql[["p25"]], p50 = ql[["p50"]],
        p75 = ql[["p75"]], p90 = ql[["p90"]],
        etq_med = sprintf(
          "Med: %s",
          scales::comma(qm_orig, accuracy = if (is.na(qm_orig) || abs(qm_orig) >= 1) 0.1 else 0.01)
        )
      )
    }))
  }))
  res$panel <- factor(res$panel, levels = unname(vars_etq))

  ggplot2::ggplot(res, ggplot2::aes(x = grupo, y = p50, fill = grupo, colour = grupo)) +
    ggplot2::geom_linerange(ggplot2::aes(ymin = p10, ymax = p90), linewidth = 0.8) +
    ggplot2::geom_crossbar(ggplot2::aes(ymin = p25, ymax = p75), width = 0.45, alpha = 0.35,
                           linewidth = 0.7) +
    ggplot2::geom_text(ggplot2::aes(y = p90, label = etq_med), vjust = -0.5, size = 2.9,
                       fontface = "bold", show.legend = FALSE) +
    ggplot2::facet_wrap(~panel, scales = "free_y", ncol = 2L) +
    ggplot2::scale_fill_manual(
      values = c("Mercado" = pal[["mercado"]], "Autoconsumo" = pal[["autoconsumo"]])
    ) +
    ggplot2::scale_colour_manual(
      values = c("Mercado" = pal[["mercado"]], "Autoconsumo" = pal[["autoconsumo"]])
    ) +
    ggplot2::scale_y_continuous(expand = ggplot2::expansion(mult = c(0.06, 0.18))) +
    ggplot2::labs(
      title = "Distribución ponderada de variables continuas clave (escala log1p)",
      subtitle = paste(
        "Caja = P25-P75, línea = mediana ponderada, bigotes = P10-P90",
        "(etiqueta en escala original)"
      ),
      x = NULL, y = "Valor transformado log(1 + x)", fill = NULL, colour = NULL,
      caption = paste(
        "Fuente: ENA 2015-2023 (INEI), Train (n = 908,182). Cuantiles exactos con PESO oficial."
      )
    ) +
    tema_ena()
}

interno_fig5_diagnostico <- function(tab_na, tab_sp) {
  pal <- paleta_ena()
  na_pos <- tab_na[tab_na$n_na > 0L, , drop = FALSE]
  if (nrow(na_pos) > 0L) {
    na_pos$tipo_na <- ifelse(
      na_pos$pct_na_pond >= 1, "Estructural (2018/2021)", "No estructural (<0.01%)"
    )
    na_pos$variable <- stats::reorder(na_pos$variable, na_pos$pct_na_pond)
    na_pos$etq <- ifelse(na_pos$pct_na_pond >= 0.1, sprintf("%.1f%%", na_pos$pct_na_pond),
                         sprintf("%.3f%%", na_pos$pct_na_pond))
    p_na <- ggplot2::ggplot(na_pos, ggplot2::aes(x = pct_na_pond, y = variable, fill = tipo_na)) +
      ggplot2::geom_col(width = 0.65) +
      ggplot2::geom_text(ggplot2::aes(label = etq), hjust = -0.1, size = 2.9, fontface = "bold") +
      ggplot2::scale_fill_manual(
        values = c("Estructural (2018/2021)" = pal[["secundario"]],
                   "No estructural (<0.01%)" = pal[["neutro"]])
      ) +
      ggplot2::scale_x_continuous(expand = ggplot2::expansion(mult = c(0, 0.25))) +
      ggplot2::labs(title = "A. Faltantes ponderados (% NA)", x = "% NA ponderado", y = NULL,
                    fill = NULL) +
      tema_ena(base_size = 9.5)
  } else {
    p_na <- ggplot2::ggplot() +
      ggplot2::annotate("text", x = 0.5, y = 0.5, label = "Sin valores NA en Train") +
      ggplot2::labs(title = "A. Faltantes ponderados (% NA)") +
      tema_ena(base_size = 9.5)
  }

  vars_sp <- tab_sp$variable
  mat_df <- do.call(rbind, lapply(seq_along(vars_sp), function(i) {
    tibble::tibble(
      var_x = factor(vars_sp, levels = vars_sp),
      var_y = factor(rep(vars_sp[i], length(vars_sp)), levels = rev(vars_sp)),
      rho = as.numeric(tab_sp[i, vars_sp, drop = TRUE])
    )
  }))
  p_sp <- ggplot2::ggplot(mat_df, ggplot2::aes(x = var_x, y = var_y, fill = rho)) +
    ggplot2::geom_tile(colour = "white", linewidth = 0.5) +
    ggplot2::geom_text(ggplot2::aes(label = sprintf("%.2f", rho)), size = 2.8,
                       colour = ifelse(abs(mat_df$rho) > 0.6, "white", "#111827")) +
    ggplot2::scale_fill_gradient2(
      low = pal[["costa"]], mid = "white", high = pal[["sierra"]], midpoint = 0, limits = c(-1, 1)
    ) +
    ggplot2::labs(title = "B. Correlación Spearman (numéricas)", x = NULL, y = NULL, fill = "rho") +
    tema_ena(base_size = 9.5) +
    ggplot2::theme(axis.text.x = ggplot2::element_text(angle = 35, hjust = 1),
                   panel.grid = ggplot2::element_blank())

  cap_f5 <- sprintf(
    "Fuente: ENA 2015-2023 (INEI). %d de %d predictoras presentan NA; %d tienen 0%%.",
    sum(tab_na$n_na > 0L), nrow(tab_na), sum(tab_na$n_na == 0L)
  )
  patchwork::wrap_plots(p_na, p_sp, widths = c(1, 1.3)) +
    patchwork::plot_annotation(
      title = "Diagnóstico de calidad y colinealidad para preprocesamiento (Train 2015-2023)",
      caption = cap_f5
    )
}

# Orquestador de las 5 figuras publicables del Paso 6 (PNG 300 dpi + PDF vectorial)
generar_figuras_eda_train <- function(ruta_train,
                                      rutas_tablas,
                                      dir_out = NULL,
                                      cfg = NULL,
                                      raiz = here::here()) {
  checkmate::assert_string(ruta_train, min.chars = 1L)
  checkmate::assert_character(rutas_tablas, min.len = 6L, any.missing = FALSE)
  checkmate::assert_string(dir_out, min.chars = 1L, null.ok = TRUE)
  if (is.null(cfg)) cfg <- leer_config(raiz = raiz)

  dest_dir <- if (is.null(dir_out)) {
    ruta_resultados("30_eda", "figuras", raiz = raiz)
  } else {
    asegurar_directorio(ruta_proyecto(dir_out, raiz = raiz))
  }

  tab_serie <- utils::read.csv(rutas_tablas[[2L]], stringsAsFactors = FALSE)
  tab_geo <- utils::read.csv(rutas_tablas[[3L]], stringsAsFactors = FALSE)
  tab_top <- utils::read.csv(rutas_tablas[[4L]], stringsAsFactors = FALSE)
  tab_na <- utils::read.csv(rutas_tablas[[5L]], stringsAsFactors = FALSE)
  tab_sp <- utils::read.csv(rutas_tablas[[6L]], stringsAsFactors = FALSE)

  r1 <- guardar_figura_ena(interno_fig1_serie(tab_serie), dest_dir,
                           "30_fig1_serie_temporal", width = 8.6, height = 4.8)
  r2 <- guardar_figura_ena(interno_fig2_geografia(tab_geo), dest_dir,
                           "30_fig2_geografia_departamentos", width = 9.0, height = 7.2)
  r3 <- guardar_figura_ena(interno_fig3_top15(tab_top), dest_dir,
                           "30_fig3_top15_cultivos", width = 9.0, height = 5.6)
  r4 <- guardar_figura_ena(interno_fig4_numericas_log1p(ruta_train, cfg, raiz), dest_dir,
                           "30_fig4_numericas_log1p", width = 9.2, height = 5.8)
  r5 <- guardar_figura_ena(interno_fig5_diagnostico(tab_na, tab_sp), dest_dir,
                           "30_fig5_diagnostico_calidad", width = 10.6, height = 4.9)

  rutas <- c(r1, r2, r3, r4, r5)
  logger::log_info(
    "Etapa 31 EDA figuras OK: {length(rutas)} archivos (5 PNG + 5 PDF) en {dest_dir}"
  )
  rutas
}
