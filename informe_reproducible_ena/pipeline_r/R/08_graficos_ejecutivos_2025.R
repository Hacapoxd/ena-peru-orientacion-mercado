# ==============================================================================
# PROYECTO: Ciencia de Datos - Encuesta Nacional Agropecuaria (ENA 2015-2025)
# SCRIPT:   08_graficos_ejecutivos_2025.R
# OBJETIVO: Generar los 3 graficos ejecutivos de alta resolucion (300 DPI,
#           unicamente .png) leyendo exclusivamente las salidas verificadas
#           de out_07 bajo limite de 8 hilos de CPU:
#           1) ej_01_palancas_impacto_2025.png (Ranking +Delta P en Zona Gris
#              vs. conversion nacional ponderada; palancas vs. auditoria).
#           2) ej_02_escenarios_y_segmentacion_2025.png (3 escenarios frente a
#              linea base 40.62% + retorno marginal por banda de probabilidad).
#           3) ej_03_heatmap_region_area_2025.png (Heatmap REGION x Area ha
#              anclado al umbral SHAP=0 de 0.1154 ha + heterogeneidad CODIGO).
# ==============================================================================

Sys.setenv(OMP_NUM_THREADS = "8", OPENBLAS_NUM_THREADS = "8", MKL_NUM_THREADS = "8")
if (requireNamespace("data.table", quietly = TRUE)) {
  data.table::setDTthreads(8L)
}

library(ggplot2)
library(gridExtra)

# ------------------------------------------------------------------------------
# 1. UTILIDADES INTERNAS (LOG EN VIVO Y GUARDADO PNG 300 DPI)
# ------------------------------------------------------------------------------

crear_logger_08 <- function(log_file) {
  dir.create(dirname(log_file), showWarnings = FALSE, recursive = TRUE)
  cat(sprintf("[%s] === INICIO MODULO 08 (GRAFICOS EJECUTIVOS PNG 300 DPI) ===\n",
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

guardar_png_300dpi_08 <- function(plot_obj, ruta_png, width, height, dpi = 300) {
  ggplot2::ggsave(
    filename = ruta_png,
    plot     = plot_obj,
    width    = width,
    height   = height,
    dpi      = dpi,
    bg       = "white"
  )
  stopifnot(file.exists(ruta_png), file.info(ruta_png)$size > 50 * 1024)
  round(file.info(ruta_png)$size / 1024, 1)
}

# ------------------------------------------------------------------------------
# 2. FUNCION MAESTRA DEL TARGET `out_08`
# ------------------------------------------------------------------------------

ejecutar_08_graficos_ejecutivos <- function(
  ruta_palancas     = "results/08_resultados/simulacion_palancas_2025.csv",
  ruta_segmentacion = "results/08_resultados/simulacion_segmentacion_retorno_2025.csv",
  ruta_escenarios   = "results/08_resultados/simulacion_escenarios_2025.csv",
  ruta_region_area  = "results/08_resultados/simulacion_region_area_2025.csv",
  ruta_sim_rds      = "data/processed/simulacion_decisiones_2025.rds",
  dir_res           = "results/08_resultados"
) {
  Sys.setenv(OMP_NUM_THREADS = "8", OPENBLAS_NUM_THREADS = "8", MKL_NUM_THREADS = "8")
  if (requireNamespace("data.table", quietly = TRUE)) {
    data.table::setDTthreads(8L)
  }
  set.seed(SEMILLA_GLOBAL)
  t0 <- Sys.time()

  rutas_req <- c(ruta_palancas, ruta_segmentacion, ruta_escenarios, ruta_region_area, ruta_sim_rds)
  for (p in rutas_req) {
    if (!file.exists(p)) stop(sprintf("No se encontro el archivo requerido: '%s'.", p))
  }

  dir.create(dir_res, showWarnings = FALSE, recursive = TRUE)
  ruta_log <- file.path(dir_res, "progreso_08.log")
  log_paso <- crear_logger_08(ruta_log)
  log_paso("Configuracion CPU: 8 hilos | Composicion: gridExtra + grid | Salida: 3 PNG ejecutivos (300 DPI)")

  grDevices::pdf(NULL)
  on.exit(try(grDevices::dev.off(), silent = TRUE), add = TRUE)

  pal <- utils::read.csv(ruta_palancas,     stringsAsFactors = FALSE)
  seg <- utils::read.csv(ruta_segmentacion, stringsAsFactors = FALSE)
  esc <- utils::read.csv(ruta_escenarios,   stringsAsFactors = FALSE)
  ra  <- utils::read.csv(ruta_region_area,  stringsAsFactors = FALSE)
  sim <- readRDS(ruta_sim_rds)

  pars        <- sim$parametros_referencia
  umbral_val  <- as.numeric(pars$umbral_opt_lgb_completo)
  u_sup_ha    <- as.numeric(pars$umbral_shap_p217_ha)
  n_test_fmt  <- scales::comma(pars$n_test_2025)
  w_test_fmt  <- sprintf("%.2f M", pars$w_test_2025 / 1e6)
  rm(sim); gc(verbose = FALSE)

  # ============================================================================
  # FIGURA EJECUTIVA 1: Ranking de Palancas (+Delta P ZG vs. Conversion Nacional)
  # ============================================================================
  log_paso("Figura 1/3 [INICIO]: ej_01_palancas_impacto_2025.png")
  t_f1 <- Sys.time()

  etq_cortas <- c(
    Paq_Integral    = "Paquete Integral (Precios + Semilla + Fert. + San.)",
    P214_Trans      = "Semilla Certificada en Transitorios (P214=1)",
    Paq_BajoCosto   = "Paquete Bajo Costo (Precios + Semilla Trans.)",
    Paq_Tecnologico = "Paquete Tecnológico (Precios + Fert. + Sanidad)",
    P707_1          = "Info. de Precios de Venta (P707_1=1)",
    P240            = "Control Fitosanitario / Plaguicidas (P240=1)",
    P238            = "Fertilizantes Químicos (P238=1)",
    P901            = "Crédito Agropecuario (P901=1) [Ref.]",
    P704            = "Asistencia Técnica (P704=1) [Auditoría]",
    P701            = "Capacitación Agropecuaria (P701=1) [Auditoría]",
    P801            = "Asociatividad (P801=1) [Auditoría]"
  )

  pal$Nombre_Corto <- ifelse(pal$ID_Palanca %in% names(etq_cortas),
                             unname(etq_cortas[pal$ID_Palanca]),
                             pal$Palanca)
  pal <- pal[order(pal$Delta_P_Pond_ZonaGris_pp, decreasing = TRUE), ]
  pal$Nombre_Ord <- factor(pal$Nombre_Corto, levels = rev(pal$Nombre_Corto))

  pal$Grupo_Color <- ifelse(pal$Categoria == "Auditoria Institucional", "Auditoría (retorno nulo/negativo)",
                     ifelse(pal$Categoria == "Referencia Financiera",   "Referencia financiera (crédito)",
                     ifelse(pal$ID_Palanca %in% c("P707_1", "P214_Trans", "Paq_BajoCosto"),
                            "Alto retorno / costo eficiente", "Paquete o insumo tecnológico")))

  pal_col_f1 <- c(
    "Alto retorno / costo eficiente"    = PALETA_PUBLICACION[["positivo"]],
    "Paquete o insumo tecnológico"      = PALETA_PUBLICACION[["primario"]],
    "Referencia financiera (crédito)"   = PALETA_PUBLICACION[["ambar"]],
    "Auditoría (retorno nulo/negativo)" = PALETA_PUBLICACION[["neutro"]]
  )

  pal$dp_lbl <- ifelse(abs(pal$Delta_P_Pond_ZonaGris_pp) < 0.05, 0.0, pal$Delta_P_Pond_ZonaGris_pp)
  p1_a <- ggplot(pal, aes(x = Nombre_Ord, y = Delta_P_Pond_ZonaGris_pp, fill = Grupo_Color)) +
    geom_col(width = 0.70) +
    geom_hline(yintercept = 0, color = PALETA_PUBLICACION[["texto"]], linewidth = 0.65) +
    geom_text(
      aes(label = sprintf("%+.1f p.p. (Conv: %.1f%%)", dp_lbl, Tasa_Conversion_ZG_Pond_pct),
          hjust = ifelse(Delta_P_Pond_ZonaGris_pp >= 0, -0.05, 1.05)),
      size = 2.85, fontface = "bold", color = PALETA_PUBLICACION[["texto"]]
    ) +
    coord_flip(ylim = c(-14.5, 48.0)) +
    scale_fill_manual(values = pal_col_f1) +
    labs(
      title    = sprintf("A. Ganancia Marginal Ponderada en Zona Gris (0.15 ≤ P < %.3f)", umbral_val),
      subtitle = "Aumento medio (+p.p.) y tasa de cruce del umbral comercial ponderado por FACTOR_PRODUCTOR",
      x        = NULL,
      y        = "Ganancia esperada en Zona Gris (+ puntos porcentuales)",
      fill     = "Clasificación:"
    ) +
    tema_publicacion(base_size = 9.8) +
    theme(
      axis.text.y     = element_text(size = 8.4),
      legend.position = "bottom"
    ) +
    guides(fill = guide_legend(nrow = 2))

  pal$Exp_Millones <- pal$Exp_Nacional_Convertidos / 1e6
  p1_b <- ggplot(pal, aes(x = Nombre_Ord, y = Exp_Millones, fill = Grupo_Color)) +
    geom_col(width = 0.70) +
    geom_text(
      aes(label = ifelse(Exp_Millones >= 0.10, sprintf("%.2f M", Exp_Millones), sprintf("%.0f mil", Exp_Nacional_Convertidos / 1e3))),
      hjust = -0.10, size = 2.85, fontface = "bold", color = PALETA_PUBLICACION[["texto"]]
    ) +
    coord_flip(ylim = c(0, max(pal$Exp_Millones) * 1.24)) +
    scale_fill_manual(values = pal_col_f1) +
    labs(
      title    = "B. Conversión Nacional Expandida (Millones de Cultivos)",
      subtitle = sprintf("Cultivos que cruzan τ* = %.3f a nivel nacional (universo expandido: %s)", umbral_val, w_test_fmt),
      x        = NULL,
      y        = "Cultivos convertidos al mercado (millones, ponderado)",
      fill     = "Clasificación:"
    ) +
    tema_publicacion(base_size = 9.8) +
    theme(
      axis.text.y     = element_blank(),
      axis.ticks.y    = element_blank(),
      legend.position = "none"
    )

  g_tmp  <- ggplot2::ggplotGrob(p1_a)
  l_idx  <- which(vapply(g_tmp$grobs, function(x) grepl("^guide-box", x$name) && !inherits(x, "zeroGrob"), logical(1L)))
  leg_f1 <- if (length(l_idx) > 0L) g_tmp$grobs[[l_idx[1L]]] else grid::nullGrob()
  p1_a   <- p1_a + theme(legend.position = "none")

  tit_f1 <- grid::textGrob(
    "Simulación Contrafactual de Palancas Accionables vs. Programas Tradicionales (Test 2025)",
    gp = grid::gpar(fontface = "bold", fontsize = 12.6, col = PALETA_PUBLICACION[["texto"]])
  )
  sub_f1 <- grid::textGrob(
    sprintf("Modelo LightGBM Completo (27v, τ* = %.3f) evaluado sobre %s cultivos de ENA 2025 (ponderado por FACTOR_PRODUCTOR)",
            umbral_val, n_test_fmt),
    gp = grid::gpar(fontsize = 9.2, col = PALETA_PUBLICACION[["subtitulo"]])
  )
  fig1_grob <- gridExtra::arrangeGrob(
    tit_f1, sub_f1,
    gridExtra::arrangeGrob(p1_a, p1_b, ncol = 2, widths = c(1.38, 0.78)),
    leg_f1,
    ncol = 1, heights = c(0.055, 0.042, 0.793, 0.110)
  )
  ruta_ej1 <- file.path(dir_res, "ej_01_palancas_impacto_2025.png")
  kb_ej1   <- guardar_png_300dpi_08(fig1_grob, ruta_ej1, width = 14.8, height = 7.4)
  rm(p1_a, p1_b, g_tmp, leg_f1, tit_f1, sub_f1, fig1_grob); gc(verbose = FALSE)
  log_paso(sprintf("Figura 1/3 [OK]: %s (%.1f KB en %.1f s)",
                   basename(ruta_ej1), kb_ej1, as.numeric(difftime(Sys.time(), t_f1, units = "secs"))))

  # ============================================================================
  # FIGURA EJECUTIVA 2: 3 Escenarios de Asignacion vs. Linea Base + Bandas P_base
  # ============================================================================
  log_paso("Figura 2/3 [INICIO]: ej_02_escenarios_y_segmentacion_2025.png")
  t_f2 <- Sys.time()

  esc$Nombre_Corto <- c(
    "0. Línea Base\nActual\n(Sin interv.)",
    "1. Conservador\nBajo Costo\n(Top 20%)",
    "2. Intermedio\nTecnológico\n(Top 35%)",
    "3. Óptimo SHAP\n≥ 0.1154 ha + BC\n(Top 50%)"
  )
  esc$Nombre_Corto <- factor(esc$Nombre_Corto, levels = esc$Nombre_Corto)
  base_tasa_pond   <- esc$Nueva_Tasa_Comercial_Pond_pct[1L]

  esc$Etq_Barra <- ifelse(
    seq_len(nrow(esc)) == 1L,
    sprintf("%.2f%%\n(Base 2025)", esc$Nueva_Tasa_Comercial_Pond_pct),
    sprintf("%.2f%%\n(+%.2f p.p.)\nEfic: %.1f%% | %.2fM",
            esc$Nueva_Tasa_Comercial_Pond_pct,
            esc$Ganancia_Global_Pond_pp,
            esc$Eficiencia_Conversion_Pond_pct,
            esc$Exp_Nacional_Convertidos / 1e6)
  )

  p2_a <- ggplot(esc, aes(x = Nombre_Corto, y = Nueva_Tasa_Comercial_Pond_pct, fill = Nombre_Corto)) +
    geom_hline(yintercept = base_tasa_pond, linetype = "dashed", color = PALETA_PUBLICACION[["alerta"]], linewidth = 0.7) +
    geom_col(width = 0.62, show.legend = FALSE) +
    geom_text(aes(label = Etq_Barra), vjust = -0.20, size = 2.95, fontface = "bold",
              color = PALETA_PUBLICACION[["texto"]], lineheight = 1.05) +
    ylim(0, 74) +
    scale_fill_manual(values = c(
      PALETA_PUBLICACION[["neutro"]],
      PALETA_PUBLICACION[["positivo"]],
      PALETA_PUBLICACION[["secundario"]],
      PALETA_PUBLICACION[["primario"]]
    )) +
    labs(
      title    = "A. Tasa Comercial Nacional Ponderada por Escenario",
      subtitle = sprintf("Línea roja = base actual %.2f%% (τ* = %.3f) | 0%% gasto en ya comerciales", base_tasa_pond, umbral_val),
      x        = NULL,
      y        = "Tasa de comercialización nacional ponderada (%)"
    ) +
    tema_publicacion(base_size = 9.8) +
    theme(axis.text.x = element_text(size = 8.4, face = "bold"))

  seg$Nombre_Seg <- c(
    "1. Autoconsumo\nEstructural\n(P < 0.15)",
    sprintf("2. ZONA GRIS\nAlto Retorno\n(0.15 – %.3f)", umbral_val),
    sprintf("3. Activo\nen Borde\n(%.3f – 0.70)", umbral_val),
    "4. Consolidado\nComercial\n(P ≥ 0.70)"
  )
  seg$Nombre_Seg <- factor(seg$Nombre_Seg, levels = seg$Nombre_Seg)

  seg_long <- rbind(
    data.frame(
      Nombre_Seg   = seg$Nombre_Seg,
      Pct_Nac      = seg$Pct_Nacional_Pond,
      Paquete      = "Paquete Bajo Costo (Precios + Semilla Trans.)",
      Delta_P_Pond = seg$Delta_P_BajoCosto_Pond_pp,
      Rol          = c("Baja tracción", "MÁXIMA PRIORIDAD", "0% Subsidio", "0% Subsidio"),
      stringsAsFactors = FALSE
    ),
    data.frame(
      Nombre_Seg   = seg$Nombre_Seg,
      Pct_Nac      = seg$Pct_Nacional_Pond,
      Paquete      = "Paquete Integral (Precios + Semilla + Fert. + San.)",
      Delta_P_Pond = seg$Delta_P_Integral_Pond_pp,
      Rol          = c("Baja tracción", "MÁXIMA PRIORIDAD", "0% Subsidio", "0% Subsidio"),
      stringsAsFactors = FALSE
    )
  )
  seg_long$Paquete <- factor(seg_long$Paquete, levels = unique(seg_long$Paquete))

  seg_pob <- data.frame(
    Nombre_Seg = seg$Nombre_Seg,
    y_top      = pmax(seg$Delta_P_BajoCosto_Pond_pp, seg$Delta_P_Integral_Pond_pp) + 4.4,
    lbl_pob    = sprintf("Pob: %.1f%%\n(%s)", seg$Pct_Nacional_Pond,
                         c("Baja tracción", "PRIORIDAD #1", "Ya comercial", "0% Subsidio")),
    col_pob    = c(PALETA_PUBLICACION[["neutro"]], PALETA_PUBLICACION[["positivo"]],
                   PALETA_PUBLICACION[["ambar"]], PALETA_PUBLICACION[["alerta"]]),
    stringsAsFactors = FALSE
  )

  p2_b <- ggplot(seg_long, aes(x = Nombre_Seg, y = Delta_P_Pond, fill = Paquete)) +
    geom_col(position = position_dodge(width = 0.72), width = 0.64) +
    geom_text(
      aes(label = sprintf("+%.1f", Delta_P_Pond)),
      position = position_dodge(width = 0.72),
      vjust = -0.35, size = 2.9, fontface = "bold", color = PALETA_PUBLICACION[["texto"]]
    ) +
    geom_label(
      data = seg_pob,
      aes(x = Nombre_Seg, y = y_top, label = lbl_pob, color = col_pob),
      inherit.aes = FALSE, size = 2.65, fontface = "bold",
      fill = "white", linewidth = 0.30, lineheight = 1.05
    ) +
    scale_color_identity() +
    scale_fill_manual(values = c(
      "Paquete Bajo Costo (Precios + Semilla Trans.)"      = PALETA_PUBLICACION[["positivo"]],
      "Paquete Integral (Precios + Semilla + Fert. + San.)" = PALETA_PUBLICACION[["primario"]]
    )) +
    ylim(0, 41) +
    labs(
      title    = "B. Retorno Marginal Ponderado por Banda de Probabilidad Base",
      subtitle = "Evidencia contra subsidios universales: 40.6% nacional ya supera el umbral comercial",
      x        = NULL,
      y        = "Ganancia marginal esperada (+p.p., ponderado)",
      fill     = "Intervención:"
    ) +
    tema_publicacion(base_size = 9.8) +
    theme(
      axis.text.x     = element_text(size = 8.3, face = "bold"),
      legend.position = "bottom"
    ) +
    guides(fill = guide_legend(nrow = 2))

  tit_f2 <- grid::textGrob(
    "Escenarios de Asignación de Recursos y Segmentación de Retorno Óptimo (ENA 2025)",
    gp = grid::gpar(fontface = "bold", fontsize = 12.6, col = PALETA_PUBLICACION[["texto"]])
  )
  fig2_grob <- gridExtra::arrangeGrob(
    tit_f2,
    gridExtra::arrangeGrob(p2_a, p2_b, ncol = 2, widths = c(1.02, 1.08)),
    ncol = 1, heights = c(0.065, 0.935)
  )
  ruta_ej2 <- file.path(dir_res, "ej_02_escenarios_y_segmentacion_2025.png")
  kb_ej2   <- guardar_png_300dpi_08(fig2_grob, ruta_ej2, width = 14.6, height = 6.9)
  rm(p2_a, p2_b, seg_long, seg_pob, tit_f2, fig2_grob); gc(verbose = FALSE)
  log_paso(sprintf("Figura 2/3 [OK]: %s (%.1f KB en %.1f s)",
                   basename(ruta_ej2), kb_ej2, as.numeric(difftime(Sys.time(), t_f2, units = "secs"))))

  # ============================================================================
  # FIGURA EJECUTIVA 3: Heatmap REGION x Area (0.1154 ha) + Heterogeneidad CODIGO
  # ============================================================================
  log_paso("Figura 3/3 [INICIO]: ej_03_heatmap_region_area_2025.png")
  t_f3 <- Sys.time()

  tramo_corto <- function(x) {
    ifelse(grepl("^1\\.", x), sprintf("Micro\n(< %.4f ha)", u_sup_ha),
    ifelse(grepl("^2\\.", x), sprintf("Transición\n(%.4f–0.50 ha)", u_sup_ha),
    ifelse(grepl("^3\\.", x), "Peq.-Mediana\n(0.50–2.00 ha)",
                              "Comercial\n(≥ 2.00 ha)")))
  }
  ord_tramos <- c(
    sprintf("Micro\n(< %.4f ha)", u_sup_ha),
    sprintf("Transición\n(%.4f–0.50 ha)", u_sup_ha),
    "Peq.-Mediana\n(0.50–2.00 ha)",
    "Comercial\n(≥ 2.00 ha)"
  )

  # Panel A: Heatmap REGION x Tramo de Area P217_SUP_ha
  df_hm <- ra[ra$Dimension == "REGION_x_AREA_SHAP", , drop = FALSE]
  df_hm$Tramo  <- factor(tramo_corto(df_hm$Grupo_2), levels = ord_tramos)
  df_hm$Region <- factor(df_hm$Grupo_1, levels = c("Selva", "Sierra", "Costa"))
  df_hm$Vol_lbl <- ifelse(
    df_hm$Exp_Nacional_Flip_Integral >= 1e5,
    sprintf("%.2f M", df_hm$Exp_Nacional_Flip_Integral / 1e6),
    sprintf("%.1f mil", df_hm$Exp_Nacional_Flip_Integral / 1e3)
  )
  df_hm$Txt_Celda <- sprintf("%.1f%% conv.\n+%0.1f p.p.\n(%s nac.)",
                             df_hm$Tasa_Flip_Integral_Pond_pct,
                             df_hm$DP_Integral_Pond_pp,
                             df_hm$Vol_lbl)
  df_hm$Txt_Col <- ifelse(df_hm$Tasa_Flip_Integral_Pond_pct >= 42, "white", PALETA_PUBLICACION[["texto"]])

  p3_a <- ggplot(df_hm, aes(x = Tramo, y = Region, fill = Tasa_Flip_Integral_Pond_pct)) +
    geom_tile(color = "white", linewidth = 1.2) +
    geom_vline(xintercept = 1.5, linetype = "dashed", color = PALETA_PUBLICACION[["alerta"]], linewidth = 0.9) +
    geom_text(aes(label = Txt_Celda, color = Txt_Col), size = 3.0, fontface = "bold", lineheight = 1.08) +
    scale_color_identity() +
    scale_fill_gradientn(
      colours = c("#EBF5FB", "#85C1E9", "#2874A6", "#1B4F72", "#0E2F44"),
      limits  = c(10, 80),
      name    = "Conversión Integral pond. (%):"
    ) +
    labs(
      title    = sprintf("A. Heatmap REGION × Superficie Cosechada (umbral SHAP = %.4f ha)", u_sup_ha),
      subtitle = "Línea roja punteada = punto de inflexión SHAP = 0 | Tasa de conversión, +ΔP y volumen nacional",
      x        = "Estrato de superficie cosechada del cultivo (P217_SUP_ha)",
      y        = "Región natural"
    ) +
    tema_publicacion(base_size = 9.6) +
    theme(
      panel.grid       = element_blank(),
      axis.text.x      = element_text(size = 8.4, face = "bold"),
      axis.text.y      = element_text(size = 9.2, face = "bold"),
      legend.key.width = grid::unit(1.4, "cm")
    )

  # Panel B: Heterogeneidad por CODIGO x Tramo de Area (Paquete Integral vs Bajo Costo)
  df_cod <- ra[ra$Dimension == "CODIGO_x_AREA_SHAP", , drop = FALSE]
  df_cod$Tramo  <- factor(tramo_corto(df_cod$Grupo_2), levels = rev(ord_tramos))
  df_cod$Codigo <- factor(df_cod$Grupo_1, levels = c("Persona Natural", "Empresa Agropecuaria"))

  p3_b <- ggplot(df_cod, aes(x = Tramo, y = Tasa_Flip_Integral_Pond_pct, fill = Codigo)) +
    geom_col(position = position_dodge(width = 0.72), width = 0.65) +
    geom_text(
      aes(label = sprintf("%.1f%% (+%.1f p.p.)", Tasa_Flip_Integral_Pond_pct, DP_Integral_Pond_pp)),
      position = position_dodge(width = 0.72),
      hjust = -0.06, size = 2.85, fontface = "bold", color = PALETA_PUBLICACION[["texto"]]
    ) +
    coord_flip(ylim = c(0, max(df_cod$Tasa_Flip_Integral_Pond_pct) * 1.48)) +
    scale_fill_manual(values = c(
      "Persona Natural"      = PALETA_PUBLICACION[["primario"]],
      "Empresa Agropecuaria" = PALETA_PUBLICACION[["acento"]]
    )) +
    labs(
      title    = "B. Conversión Integral por Condición Jurídica (CODIGO) × Escala",
      subtitle = "Persona Natural concentra >99.9% de la expansión nacional bajo umbral (n = 85,346 vs. 1,430)",
      x        = NULL,
      y        = "Tasa de conversión ponderada con Paquete Integral (%)",
      fill     = "Condición jurídica:"
    ) +
    tema_publicacion(base_size = 9.6) +
    theme(axis.text.y = element_text(size = 8.4, face = "bold"))

  tit_f3 <- grid::textGrob(
    "Focalización Territorial y Productiva Bajo Umbral Comercial (ENA 2025, Ponderado)",
    gp = grid::gpar(fontface = "bold", fontsize = 12.6, col = PALETA_PUBLICACION[["texto"]])
  )
  fig3_grob <- gridExtra::arrangeGrob(
    tit_f3,
    gridExtra::arrangeGrob(p3_a, p3_b, ncol = 2, widths = c(1.18, 0.96)),
    ncol = 1, heights = c(0.065, 0.935)
  )
  ruta_ej3 <- file.path(dir_res, "ej_03_heatmap_region_area_2025.png")
  kb_ej3   <- guardar_png_300dpi_08(fig3_grob, ruta_ej3, width = 14.8, height = 6.8)
  rm(df_hm, df_cod, p3_a, p3_b, tit_f3, fig3_grob); gc(verbose = FALSE)
  log_paso(sprintf("Figura 3/3 [OK]: %s (%.1f KB en %.1f s)",
                   basename(ruta_ej3), kb_ej3, as.numeric(difftime(Sys.time(), t_f3, units = "secs"))))

  t_tot <- round(as.numeric(difftime(Sys.time(), t0, units = "secs")), 2)
  log_paso(sprintf("=== FIN MODULO 08 COMPLETADO SIN ERRORES en %.2f s (3 PNG > 50 KB) ===", t_tot))

  c(
    ej_01_palancas   = ruta_ej1,
    ej_02_escenarios = ruta_ej2,
    ej_03_heatmap    = ruta_ej3,
    log_progreso_08  = ruta_log
  )
}
