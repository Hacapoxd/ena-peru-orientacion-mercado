# ==============================================================================
# PROYECTO: Ciencia de Datos - Encuesta Nacional Agropecuaria (ENA 2015-2025)
# SCRIPT:   06b_generar_graficos.R
# OBJETIVO: Generacion desacoplada de las 5 figuras cientificas de
#           interpretabilidad SHAP en 300 DPI (unicamente .png) leyendo
#           exclusivamente los artefactos verificados de out_06a y out_03:
#           1) fig1_comparacion_6modelos_test2025.png
#           2) fig2_shap_beeswarm_completo_vs_exante.png
#           3) fig3_curvas_dependencia_no_lineal_top6.png
#           4) fig4_estabilidad_spearman_modelos_y_periodos.png
#           5) fig5_heterogeneidad_shap_region_y_codigo.png
# ==============================================================================

Sys.setenv(OMP_NUM_THREADS = "8", OPENBLAS_NUM_THREADS = "8", MKL_NUM_THREADS = "8")
if (requireNamespace("data.table", quietly = TRUE)) {
  data.table::setDTthreads(8L)
}

library(ggplot2)
library(gridExtra)

# ------------------------------------------------------------------------------
# 1. UTILIDADES INTERNAS (LOGGING EN VIVO, COMPOSICION, BEESWARM Y GUARDADO)
# ------------------------------------------------------------------------------

crear_logger_06b <- function(log_file) {
  dir.create(dirname(log_file), showWarnings = FALSE, recursive = TRUE)
  cat(sprintf("[%s] === INICIO MODULO 06b (5 FIGURAS PNG 300 DPI) ===\n",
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

extraer_leyenda_06b <- function(p) {
  g <- ggplot2::ggplotGrob(p)
  idx <- which(vapply(g$grobs, function(x) {
    grepl("^guide-box", x$name) && !inherits(x, "zeroGrob")
  }, logical(1L)))
  if (length(idx) > 0L) g$grobs[[idx[1L]]] else grid::nullGrob()
}

calc_beeswarm_offset_06b <- function(shap_vals, max_half_width = 0.34, n_bins = 45L) {
  n <- length(shap_vals)
  if (n <= 1L) return(rep(0.0, n))
  rng <- range(shap_vals, na.rm = TRUE)
  if (diff(rng) < 1e-12) return(stats::runif(n, -max_half_width, max_half_width))
  brks <- seq(rng[1L], rng[2L], length.out = n_bins + 1L)
  b    <- findInterval(shap_vals, brks, rightmost.closed = TRUE)
  tab  <- tabulate(b, nbins = n_bins)
  dens <- sqrt(tab[b] / max(tab))
  stats::runif(n, -1.0, 1.0) * dens * max_half_width
}

guardar_png_300dpi_06b <- function(plot_obj, ruta_png, width, height, dpi = 300) {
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
# 2. FUNCION MAESTRA DEL TARGET `out_06b`
# ------------------------------------------------------------------------------

ejecutar_06b_generar_graficos <- function(
  ruta_imp_csv      = "results/07_shap_y_graficos/shap_importancia_6modelos_test2025.csv",
  ruta_estab_csv    = "results/07_shap_y_graficos/shap_estabilidad_spearman_modelos_y_periodos.csv",
  ruta_dep_csv      = "results/07_shap_y_graficos/shap_dependencia_y_umbrales_test2025.csv",
  ruta_subgrupos_csv = "results/07_shap_y_graficos/shap_subgrupos_region_y_codigo_test2025.csv",
  ruta_shap_rds     = "data/processed/shap_test2025_lgb_completo_y_exante.rds",
  ruta_lgb_test     = "data/processed/split_lgb_test.rds",
  dir_res_07        = "results/07_shap_y_graficos"
) {
  Sys.setenv(OMP_NUM_THREADS = "8", OPENBLAS_NUM_THREADS = "8", MKL_NUM_THREADS = "8")
  if (requireNamespace("data.table", quietly = TRUE)) {
    data.table::setDTthreads(8L)
  }
  set.seed(SEMILLA_GLOBAL)
  t0 <- Sys.time()

  rutas_req <- c(
    ruta_imp_csv, ruta_estab_csv, ruta_dep_csv,
    ruta_subgrupos_csv, ruta_shap_rds, ruta_lgb_test
  )
  for (p in rutas_req) {
    if (!file.exists(p)) stop(sprintf("No se encontro el insumo requerido: '%s'.", p))
  }

  dir.create(dir_res_07, showWarnings = FALSE, recursive = TRUE)
  ruta_log <- file.path(dir_res_07, "progreso_06b.log")
  log_paso <- crear_logger_06b(ruta_log)
  log_paso("Configuracion CPU: 8 hilos | Composicion de paneles: gridExtra + grid | Salida: 5 PNG (300 DPI)")

  # Evitar generacion de Rplots.pdf al usar arrangeGrob()
  grDevices::pdf(NULL)
  on.exit(try(grDevices::dev.off(), silent = TRUE), add = TRUE)

  # Leer las 4 tablas CSV ligeras
  df_imp   <- utils::read.csv(ruta_imp_csv, stringsAsFactors = FALSE)
  df_estab <- utils::read.csv(ruta_estab_csv, stringsAsFactors = FALSE)
  df_dep   <- utils::read.csv(ruta_dep_csv, stringsAsFactors = FALSE)
  df_sub   <- utils::read.csv(ruta_subgrupos_csv, stringsAsFactors = FALSE)

  # Paleta institucional (reutilizando PALETA_PUBLICACION de R/00_config_y_utils.R)
  pal_familias <- c(
    LightGBM   = PALETA_PUBLICACION[["primario"]],
    XGBoost    = PALETA_PUBLICACION[["negativo"]],
    ElasticNet = PALETA_PUBLICACION[["positivo"]]
  )

  # ============================================================================
  # FIGURA 1: Comparacion de importancia SHAP (%) Top-12 entre los 6 modelos
  # ============================================================================
  log_paso("Figura 1/5 [INICIO]: fig1_comparacion_6modelos_test2025.png")
  t_f1 <- Sys.time()

  construir_panel_fig1 <- function(escenario_cod, titulo_panel) {
    sub_lgb <- df_imp[df_imp$Escenario == escenario_cod & df_imp$Familia == "LightGBM", ]
    top12_v <- head(sub_lgb$variable[order(sub_lgb$rank_pond)], 12L)

    d_p <- df_imp[df_imp$Escenario == escenario_cod & df_imp$variable %in% top12_v, , drop = FALSE]
    ord_etq <- unname(ETIQUETAS_VARIABLES[rev(top12_v)])
    d_p$etq_ord <- factor(d_p$etiqueta, levels = ord_etq)
    d_p$Familia <- factor(d_p$Familia, levels = c("LightGBM", "XGBoost", "ElasticNet"))

    ymax <- max(d_p$pct_importancia_pond, na.rm = TRUE) * 1.22
    ggplot(d_p, aes(x = etq_ord, y = pct_importancia_pond, fill = Familia)) +
      geom_col(position = position_dodge(width = 0.78), width = 0.72) +
      geom_text(
        aes(label = sprintf("%.1f%%", pct_importancia_pond)),
        position = position_dodge(width = 0.78),
        hjust = -0.10, size = 2.45, color = PALETA_PUBLICACION[["texto"]]
      ) +
      coord_flip(ylim = c(0, ymax)) +
      scale_fill_manual(values = pal_familias) +
      labs(
        title = titulo_panel,
        x     = NULL,
        y     = "Importancia SHAP relativa ponderada (%)",
        fill  = "Familia de modelo:"
      ) +
      tema_publicacion(base_size = 10.0) +
      theme(
        axis.text.y     = element_text(size = 8.4),
        legend.position = "bottom"
      )
  }

  p1_a <- construir_panel_fig1("Completo", "A. Escenario Completo (27 variables) — Top-12")
  p1_b <- construir_panel_fig1("Ex_Ante",  "B. Escenario Ex-Ante (23 variables) — Top-12")

  leg_f1 <- extraer_leyenda_06b(p1_a)
  p1_a   <- p1_a + theme(legend.position = "none")
  p1_b   <- p1_b + theme(legend.position = "none")

  tit_f1 <- grid::textGrob(
    "Importancia Relativa SHAP Ponderada en Test Hold-out 2025: Comparativa de 6 Modelos",
    gp = grid::gpar(fontface = "bold", fontsize = 12.8, col = PALETA_PUBLICACION[["texto"]])
  )
  sub_f1 <- grid::textGrob(
    "Top-12 determinantes por escenario (% sobre suma de mean(|SHAP|) en log-odds ponderado por FACTOR_PRODUCTOR; n = 158,721)",
    gp = grid::gpar(fontsize = 9.3, col = PALETA_PUBLICACION[["subtitulo"]])
  )
  fig1_grob <- gridExtra::arrangeGrob(
    tit_f1, sub_f1,
    gridExtra::arrangeGrob(p1_a, p1_b, ncol = 2),
    leg_f1,
    ncol = 1, heights = c(0.055, 0.040, 0.825, 0.080)
  )
  ruta_f1 <- file.path(dir_res_07, "fig1_comparacion_6modelos_test2025.png")
  kb_f1   <- guardar_png_300dpi_06b(fig1_grob, ruta_f1, width = 14.6, height = 8.2)
  rm(p1_a, p1_b, leg_f1, tit_f1, sub_f1, fig1_grob); gc(verbose = FALSE)
  log_paso(sprintf("Figura 1/5 [OK]: %s (%.1f KB en %.1f s)",
                   basename(ruta_f1), kb_f1, as.numeric(difftime(Sys.time(), t_f1, units = "secs"))))

  # ============================================================================
  # FIGURA 2: Beeswarm / Jitter doble (LightGBM Completo vs Ex-Ante, n = 15,000)
  # ============================================================================
  log_paso("Figura 2/5 [INICIO]: fig2_shap_beeswarm_completo_vs_exante.png")
  t_f2 <- Sys.time()

  sh_obj  <- readRDS(ruta_shap_rds)
  idx_15k <- sh_obj$idx_beeswarm_15k
  stopifnot(length(idx_15k) == 15000L)

  te_obj  <- readRDS(ruta_lgb_test)
  X_15k   <- te_obj$X_test_lgb[idx_15k, , drop = FALSE]
  rm(te_obj); gc(verbose = FALSE)

  sh_full_15k <- sh_obj$shap_completo[idx_15k, , drop = FALSE]
  sh_ex_15k   <- sh_obj$shap_ex_ante[idx_15k, , drop = FALSE]
  rm(sh_obj); gc(verbose = FALSE)

  construir_panel_beeswarm <- function(mat_shap, escenario_cod, titulo_panel) {
    sub_imp <- df_imp[df_imp$Escenario == escenario_cod & df_imp$Familia == "LightGBM", ]
    top12_v <- head(sub_imp$variable[order(sub_imp$rank_pond)], 12L)

    set.seed(SEMILLA_GLOBAL)
    rows_b <- lapply(seq_along(top12_v), function(j) {
      vn <- top12_v[j]
      sv <- as.numeric(mat_shap[, vn])
      xv <- as.numeric(X_15k[, vn])

      x_pct <- rep(NA_real_, length(xv))
      ok_x  <- !is.na(xv)
      if (any(ok_x)) {
        if (vn %in% VARS_NUMERICAS) {
          rx <- rank(xv[ok_x], ties.method = "average")
          x_pct[ok_x] <- (rx - 1.0) / max(1.0, length(rx) - 1.0)
        } else {
          # Ordenar categorias por su SHAP medio para lectura direccional intuitiva
          m_c   <- tapply(sv[ok_x], as.character(xv[ok_x]), mean)
          ord_c <- rank(m_c, ties.method = "average")
          x_pct[ok_x] <- (unname(ord_c[as.character(xv[ok_x])]) - 1.0) / max(1.0, length(m_c) - 1.0)
        }
      }

      lim_s <- stats::quantile(sv, probs = c(0.003, 0.997), na.rm = TRUE)
      sv_c  <- pmin(pmax(sv, lim_s[1L]), lim_s[2L])
      y_pos <- (length(top12_v) - j + 1L) + calc_beeswarm_offset_06b(sv_c, max_half_width = 0.34)

      data.frame(
        y_pos   = y_pos,
        shap    = sv_c,
        val_pct = x_pct,
        stringsAsFactors = FALSE
      )
    })
    df_b <- do.call(rbind, rows_b)
    etq_rev <- unname(ETIQUETAS_VARIABLES[rev(top12_v)])

    ggplot(df_b, aes(x = shap, y = y_pos, color = val_pct)) +
      geom_vline(xintercept = 0, linetype = "dashed", color = PALETA_PUBLICACION[["texto"]], linewidth = 0.6) +
      geom_point(size = 0.50, alpha = 0.42, shape = 16) +
      scale_y_continuous(breaks = seq_along(etq_rev), labels = etq_rev) +
      scale_color_gradientn(
        colours  = c("#0072B2", "#56B4E9", "#F0E442", "#E69F00", "#D55E00"),
        na.value = "#BDC3C7",
        breaks   = c(0, 0.5, 1),
        labels   = c("Bajo (P0)", "Medio (P50)", "Alto (P100)")
      ) +
      labs(
        title = titulo_panel,
        x     = "Contribución SHAP en log-odds  (← Autoconsumo  |  Venta al mercado →)",
        y     = NULL,
        color = "Percentil de covariable:"
      ) +
      tema_publicacion(base_size = 9.6) +
      theme(
        axis.text.y     = element_text(size = 8.2),
        legend.position = "bottom",
        legend.key.width = grid::unit(1.5, "cm")
      )
  }

  p2_a   <- construir_panel_beeswarm(sh_full_15k, "Completo", "A. LightGBM Completo (27 variables) — Top-12")
  p2_b   <- construir_panel_beeswarm(sh_ex_15k,   "Ex_Ante",  "B. LightGBM Ex-Ante (23 variables) — Top-12")
  leg_f2 <- extraer_leyenda_06b(p2_a)
  p2_a   <- p2_a + theme(legend.position = "none")
  p2_b   <- p2_b + theme(legend.position = "none")

  tit_f2 <- grid::textGrob(
    "Distribución TreeSHAP (Beeswarm) sobre Muestra Estratificada de Test 2025 (n = 15,000)",
    gp = grid::gpar(fontface = "bold", fontsize = 12.6, col = PALETA_PUBLICACION[["texto"]])
  )
  sub_f2 <- grid::textGrob(
    "Efecto individual en log-odds sobre ORIENTACION_MERCADO coloreado por percentil empírico de la covariable (gris = NA)",
    gp = grid::gpar(fontsize = 9.2, col = PALETA_PUBLICACION[["subtitulo"]])
  )
  fig2_grob <- gridExtra::arrangeGrob(
    tit_f2, sub_f2,
    gridExtra::arrangeGrob(p2_a, p2_b, ncol = 2),
    leg_f2,
    ncol = 1, heights = c(0.055, 0.040, 0.815, 0.090)
  )
  ruta_f2 <- file.path(dir_res_07, "fig2_shap_beeswarm_completo_vs_exante.png")
  kb_f2   <- guardar_png_300dpi_06b(fig2_grob, ruta_f2, width = 15.0, height = 8.4)
  rm(X_15k, sh_full_15k, sh_ex_15k, p2_a, p2_b, leg_f2, tit_f2, sub_f2, fig2_grob); gc(verbose = FALSE)
  log_paso(sprintf("Figura 2/5 [OK]: %s (%.1f KB en %.1f s)",
                   basename(ruta_f2), kb_f2, as.numeric(difftime(Sys.time(), t_f2, units = "secs"))))

  # ============================================================================
  # FIGURA 3: Cuadricula 2x3 de curvas de dependencia no lineal (SHAP = 0)
  # ============================================================================
  log_paso("Figura 3/5 [INICIO]: fig3_curvas_dependencia_no_lineal_top6.png")
  t_f3 <- Sys.time()

  pal_esc <- c(
    "LightGBM Completo (27v)" = PALETA_PUBLICACION[["primario"]],
    "LightGBM Ex-Ante (23v)"  = PALETA_PUBLICACION[["negativo"]]
  )

  hacer_panel_dep_num_06b <- function(vn, letra, unidad, brks_x, lbls_x, modelos_inc) {
    dd <- df_dep[df_dep$variable == vn & df_dep$Modelo %in% modelos_inc & !is.na(df_dep$valor_x_num), , drop = FALSE]
    dd$Modelo_lbl <- ifelse(dd$Modelo == "LightGBM_Completo", "LightGBM Completo (27v)", "LightGBM Ex-Ante (23v)")
    dd <- dd[order(dd$Modelo_lbl, dd$valor_x_num), ]

    umbs <- unique(dd[, c("Modelo_lbl", "umbral_cruce_cero")])
    umbs <- umbs[!is.na(umbs$umbral_cruce_cero), , drop = FALSE]
    fmt_umb <- function(v) {
      if (abs(v) < 10) sprintf("%.2f", v) else formatC(round(v, 1), format = "f", digits = 1, big.mark = ",")
    }
    sub_txt <- if (nrow(umbs) == 1L) {
      sprintf("Cruce SHAP = 0 en %s %s (banda P25–P75)", fmt_umb(umbs$umbral_cruce_cero[1L]), unidad)
    } else if (nrow(umbs) == 2L) {
      paste(vapply(seq_len(nrow(umbs)), function(k) {
        m_c <- if (grepl("Completo", umbs$Modelo_lbl[k])) "Comp." else "Ex-Ante"
        sprintf("%s: %s %s", m_c, fmt_umb(umbs$umbral_cruce_cero[k]), unidad)
      }, character(1L)), collapse = "  |  ")
    } else {
      "Efecto medio ponderado y banda P25–P75"
    }

    sig_x <- max(min(brks_x[brks_x > 0]) / 2, 0.05)
    tr_x  <- if (exists("transform_pseudo_log", envir = asNamespace("scales"))) {
      scales::transform_pseudo_log(sigma = sig_x, base = 10)
    } else {
      scales::pseudo_log_trans(sigma = sig_x, base = 10)
    }

    p <- ggplot(dd, aes(x = valor_x_num, y = shap_media_pond, color = Modelo_lbl, fill = Modelo_lbl)) +
      geom_hline(yintercept = 0, linetype = "dashed", color = PALETA_PUBLICACION[["alerta"]], linewidth = 0.75) +
      geom_ribbon(aes(ymin = shap_p25, ymax = shap_p75), alpha = 0.22, color = NA) +
      geom_line(linewidth = 1.0) +
      geom_point(size = 1.8) +
      scale_color_manual(values = pal_esc) +
      scale_fill_manual(values = pal_esc) +
      scale_x_continuous(transform = tr_x, breaks = brks_x, labels = lbls_x) +
      labs(
        title    = sprintf("%s. %s", letra, ETIQUETAS_VARIABLES[[vn]]),
        subtitle = sub_txt,
        x        = paste0(ETIQUETAS_VARIABLES[[vn]]),
        y        = "SHAP medio ponderado (log-odds)",
        color    = "Modelo:",
        fill     = "Modelo:"
      ) +
      tema_publicacion(base_size = 9.2) +
      theme(
        plot.title    = element_text(size = 9.8),
        plot.subtitle = element_text(size = 8.2),
        legend.position = "bottom"
      )

    if (nrow(umbs) > 0L) {
      p <- p +
        geom_vline(data = umbs, aes(xintercept = umbral_cruce_cero, color = Modelo_lbl),
                   linetype = "dotted", linewidth = 0.85, show.legend = FALSE) +
        geom_point(data = umbs, aes(x = umbral_cruce_cero, y = 0, color = Modelo_lbl),
                   size = 2.8, shape = 18, show.legend = FALSE)
    }
    p
  }

  hacer_panel_dep_cat_06b <- function(vn, letra, modelos_inc, sub_custom) {
    dd <- df_dep[df_dep$variable == vn & df_dep$Modelo %in% modelos_inc, , drop = FALSE]
    dd$Modelo_lbl <- ifelse(dd$Modelo == "LightGBM_Completo", "LightGBM Completo (27v)", "LightGBM Ex-Ante (23v)")
    # Etiqueta compacta quitando prefijo numerico "1: " para limpieza visual
    dd$nivel_lbl <- sub("^[0-9]+:\\s*", "", dd$valor_x)
    dd$nivel_lbl <- gsub("Permanente estacional", "Perm.\nestacional", dd$nivel_lbl)
    dd$nivel_lbl <- gsub("Permanente continua",   "Perm.\ncontinua",   dd$nivel_lbl)
    ord_lvl <- unique(dd$nivel_lbl[order(dd$orden_bin)])
    dd$nivel_lbl <- factor(dd$nivel_lbl, levels = ord_lvl)

    pd <- position_dodge(width = 0.55)
    dd$y_lbl <- ifelse(dd$shap_media_pond >= 0, dd$shap_p75, dd$shap_p25)
    ggplot(dd, aes(x = nivel_lbl, y = shap_media_pond, color = Modelo_lbl)) +
      geom_hline(yintercept = 0, linetype = "dashed", color = PALETA_PUBLICACION[["alerta"]], linewidth = 0.75) +
      geom_errorbar(aes(ymin = shap_p25, ymax = shap_p75), width = 0.18, linewidth = 0.85, position = pd) +
      geom_point(size = 3.0, position = pd) +
      geom_text(
        aes(y = y_lbl, label = sprintf("%+.2f", shap_media_pond),
            vjust = ifelse(shap_media_pond >= 0, -0.60, 1.45)),
        position = pd, size = 2.75, fontface = "bold", show.legend = FALSE
      ) +
      scale_color_manual(values = pal_esc) +
      scale_y_continuous(expand = expansion(mult = c(0.26, 0.26))) +
      labs(
        title    = sprintf("%s. %s", letra, ETIQUETAS_VARIABLES[[vn]]),
        subtitle = sub_custom,
        x        = NULL,
        y        = "SHAP medio ponderado (log-odds)",
        color    = "Modelo:"
      ) +
      tema_publicacion(base_size = 9.2) +
      theme(
        plot.title    = element_text(size = 9.8),
        plot.subtitle = element_text(size = 8.2),
        legend.position = "bottom"
      )
  }

  p3_a <- hacer_panel_dep_num_06b(
    "P217_SUP_ha", "A", "ha",
    brks_x = c(0, 0.05, 0.25, 1, 5, 20),
    lbls_x = c("0", "0.05", "0.25", "1", "5", "20"),
    modelos_inc = "LightGBM_Completo"
  )
  p3_b <- hacer_panel_dep_num_06b(
    "PRODUCCION_KG", "B", "kg",
    brks_x = c(0, 50, 250, 1000, 5000, 25000, 100000),
    lbls_x = c("0", "50", "250", "1k", "5k", "25k", "100k"),
    modelos_inc = "LightGBM_Completo"
  )
  p3_c <- hacer_panel_dep_num_06b(
    "P104_SUP_ha", "C", "ha",
    brks_x = c(0, 0.5, 2, 5, 15, 60),
    lbls_x = c("0", "0.5", "2", "5", "15", "60"),
    modelos_inc = c("LightGBM_Completo", "LightGBM_Ex_Ante")
  )
  p3_d <- hacer_panel_dep_cat_06b(
    "P204_TIPO", "D", c("LightGBM_Completo", "LightGBM_Ex_Ante"),
    sub_custom = "Top-2 en Completo y Ex-Ante (media pond. e IQR P25–P75)"
  )
  p3_e <- hacer_panel_dep_cat_06b(
    "REGION", "E", c("LightGBM_Completo", "LightGBM_Ex_Ante"),
    sub_custom = "Top-1 en Ex-Ante y Top-6 en Completo (media pond. e IQR)"
  )
  p3_f <- hacer_panel_dep_cat_06b(
    "P240", "F", c("LightGBM_Completo", "LightGBM_Ex_Ante"),
    sub_custom = "Top-5 en Ex-Ante y Top-8 en Completo (media pond. e IQR)"
  )

  leg_f3 <- extraer_leyenda_06b(p3_c)
  p3_list <- lapply(list(p3_a, p3_b, p3_c, p3_d, p3_e, p3_f), function(pp) pp + theme(legend.position = "none"))

  tit_f3 <- grid::textGrob(
    "Curvas de Dependencia No Lineal y Puntos de Inflexión SHAP = 0 en Test 2025",
    gp = grid::gpar(fontface = "bold", fontsize = 12.8, col = PALETA_PUBLICACION[["texto"]])
  )
  sub_f3 <- grid::textGrob(
    "Principales determinantes continuos y estructurales (LightGBM Completo vs. Ex-Ante) | Línea roja punteada = umbral neutro (SHAP = 0)",
    gp = grid::gpar(fontsize = 9.2, col = PALETA_PUBLICACION[["subtitulo"]])
  )
  fig3_grob <- gridExtra::arrangeGrob(
    tit_f3, sub_f3,
    gridExtra::arrangeGrob(grobs = p3_list, ncol = 3, nrow = 2),
    leg_f3,
    ncol = 1, heights = c(0.050, 0.038, 0.842, 0.070)
  )
  ruta_f3 <- file.path(dir_res_07, "fig3_curvas_dependencia_no_lineal_top6.png")
  kb_f3   <- guardar_png_300dpi_06b(fig3_grob, ruta_f3, width = 14.8, height = 9.2)
  rm(p3_a, p3_b, p3_c, p3_d, p3_e, p3_f, p3_list, leg_f3, tit_f3, sub_f3, fig3_grob); gc(verbose = FALSE)
  log_paso(sprintf("Figura 3/5 [OK]: %s (%.1f KB en %.1f s)",
                   basename(ruta_f3), kb_f3, as.numeric(difftime(Sys.time(), t_f3, units = "secs"))))

  # ============================================================================
  # FIGURA 4: Estabilidad Spearman entre modelos (Test 2025) y entre periodos
  # ============================================================================
  log_paso("Figura 4/5 [INICIO]: fig4_estabilidad_spearman_modelos_y_periodos.png")
  t_f4 <- Sys.time()

  # Panel A: Entre familias de modelos en Test 2025
  df_e_mod <- df_estab[df_estab$Tipo_Estabilidad == "Entre_Modelos_Test2025", , drop = FALSE]
  df_e_mod$Comparacion_ord <- factor(df_e_mod$Comparacion, levels = rev(df_e_mod$Comparacion))
  df_e_mod$etq_bar <- sprintf("rho = %.4f  (Top-10: %d/10)", df_e_mod$Spearman_Rho, df_e_mod$Overlap_Top10)

  p4_a <- ggplot(df_e_mod, aes(x = Comparacion_ord, y = Spearman_Rho, fill = Modelo_o_Escenario)) +
    geom_col(width = 0.65) +
    geom_hline(yintercept = 0.90, linetype = "dashed", color = PALETA_PUBLICACION[["neutro"]], linewidth = 0.6) +
    geom_text(aes(label = etq_bar), hjust = 1.04, size = 3.0, fontface = "bold", color = "white") +
    coord_flip(ylim = c(0, 1.04)) +
    scale_fill_manual(values = c(
      "Completo (27v)" = PALETA_PUBLICACION[["primario"]],
      "Ex-Ante (23v)"  = PALETA_PUBLICACION[["secundario"]]
    )) +
    labs(
      title    = "A. Consistencia entre Familias de Modelos (Test 2025)",
      subtitle = "Spearman (rho) y solapamiento Top-10 en rankings SHAP ponderados",
      x        = NULL,
      y        = "Correlación de rangos de Spearman (rho)",
      fill     = "Escenario:"
    ) +
    tema_publicacion(base_size = 9.8) +
    theme(axis.text.y = element_text(size = 8.6))

  # Panel B: Estabilidad temporal (matriz 4 modelos x 3 pares temporales)
  df_e_tmp <- df_estab[df_estab$Tipo_Estabilidad == "Temporal_Periodos", , drop = FALSE]
  df_e_tmp$Par_Corto <- ifelse(
    grepl("Train.*Valid", df_e_tmp$Comparacion), "Train (100k)\nvs. Valid (50k)",
    ifelse(grepl("Train.*Test", df_e_tmp$Comparacion), "Train (100k)\nvs. Test (158.7k)",
           "Valid (50k)\nvs. Test (158.7k)")
  )
  df_e_tmp$Par_Corto <- factor(
    df_e_tmp$Par_Corto,
    levels = c("Train (100k)\nvs. Valid (50k)", "Train (100k)\nvs. Test (158.7k)", "Valid (50k)\nvs. Test (158.7k)")
  )
  ord_mods_t <- c("LightGBM Completo (27v)", "XGBoost Completo (27v)",
                  "LightGBM Ex-Ante (23v)",  "XGBoost Ex-Ante (23v)")
  df_e_tmp$Modelo_ord <- factor(df_e_tmp$Modelo_o_Escenario, levels = rev(ord_mods_t))
  df_e_tmp$txt_cell   <- sprintf("rho = %.4f\nTop-10: %d/10\nTop-5: %d/5",
                                 df_e_tmp$Spearman_Rho, df_e_tmp$Overlap_Top10, df_e_tmp$Overlap_Top5)

  p4_b <- ggplot(df_e_tmp, aes(x = Par_Corto, y = Modelo_ord, fill = Spearman_Rho)) +
    geom_tile(color = "white", linewidth = 1.2) +
    geom_text(aes(label = txt_cell), color = "white", size = 3.05, fontface = "bold", lineheight = 1.05) +
    scale_fill_gradientn(
      colours = c("#5DADE2", "#2874A6", "#1B4F72", "#0E2F44"),
      limits  = c(0.95, 1.00),
      oob     = scales::squish,
      name    = "Spearman rho:"
    ) +
    labs(
      title    = "B. Estabilidad Temporal de Rankings SHAP (2015–2025)",
      subtitle = "Muestras estratificadas REGION × CODIGO (Train 100k, Valid 50k) vs. Test 2025 completo",
      x        = "Par temporal evaluado",
      y        = NULL
    ) +
    tema_publicacion(base_size = 9.8) +
    theme(
      panel.grid       = element_blank(),
      axis.text.y      = element_text(size = 8.6, face = "bold"),
      legend.key.width = grid::unit(1.4, "cm")
    )

  tit_f4 <- grid::textGrob(
    "Robustez y Estabilidad de los Determinantes SHAP: Entre Modelos y a Través del Tiempo",
    gp = grid::gpar(fontface = "bold", fontsize = 12.6, col = PALETA_PUBLICACION[["texto"]])
  )
  fig4_grob <- gridExtra::arrangeGrob(
    tit_f4,
    gridExtra::arrangeGrob(p4_a, p4_b, ncol = 2, widths = c(1.05, 1.10)),
    ncol = 1, heights = c(0.065, 0.935)
  )
  ruta_f4 <- file.path(dir_res_07, "fig4_estabilidad_spearman_modelos_y_periodos.png")
  kb_f4   <- guardar_png_300dpi_06b(fig4_grob, ruta_f4, width = 14.4, height = 6.8)
  rm(df_e_mod, df_e_tmp, p4_a, p4_b, tit_f4, fig4_grob); gc(verbose = FALSE)
  log_paso(sprintf("Figura 4/5 [OK]: %s (%.1f KB en %.1f s)",
                   basename(ruta_f4), kb_f4, as.numeric(difftime(Sys.time(), t_f4, units = "secs"))))

  # ============================================================================
  # FIGURA 5: Heterogeneidad SHAP relativa (%) por REGION y por CODIGO (Top-10)
  # ============================================================================
  log_paso("Figura 5/5 [INICIO]: fig5_heterogeneidad_shap_region_y_codigo.png")
  t_f5 <- Sys.time()

  sub_lgb_c <- df_imp[df_imp$Modelo == "LightGBM_Completo", ]
  top10_v   <- head(sub_lgb_c$variable[order(sub_lgb_c$rank_pond)], 10L)
  ord_top10 <- unname(ETIQUETAS_VARIABLES[rev(top10_v)])

  # Panel A: Por REGION (Costa, Sierra, Selva)
  d_reg <- df_sub[df_sub$Modelo == "LightGBM_Completo" &
                  df_sub$Dimension == "REGION" &
                  df_sub$variable %in% top10_v, , drop = FALSE]
  d_reg$etq_ord <- factor(d_reg$etiqueta, levels = ord_top10)
  d_reg$Etiqueta_Subgrupo <- factor(d_reg$Etiqueta_Subgrupo, levels = c("Costa", "Sierra", "Selva"))

  ymax_r <- max(d_reg$pct_importancia_pond, na.rm = TRUE) * 1.18
  p5_a <- ggplot(d_reg, aes(x = etq_ord, y = pct_importancia_pond, fill = Etiqueta_Subgrupo)) +
    geom_col(position = position_dodge(width = 0.78), width = 0.72) +
    geom_text(
      aes(label = sprintf("%.1f%%", pct_importancia_pond)),
      position = position_dodge(width = 0.78),
      hjust = -0.10, size = 2.6, color = PALETA_PUBLICACION[["texto"]]
    ) +
    coord_flip(ylim = c(0, ymax_r)) +
    scale_fill_manual(values = c(
      Costa  = PALETA_PUBLICACION[["primario"]],
      Sierra = PALETA_PUBLICACION[["negativo"]],
      Selva  = PALETA_PUBLICACION[["positivo"]]
    )) +
    labs(
      title    = "A. Por Región Natural (Costa, Sierra y Selva)",
      subtitle = "Costa (n=36,802) | Sierra (n=95,466) | Selva (n=26,453)",
      x        = NULL,
      y        = "Importancia SHAP relativa ponderada (%)",
      fill     = "Región natural:"
    ) +
    tema_publicacion(base_size = 9.8) +
    theme(axis.text.y = element_text(size = 8.6))

  # Panel B: Por CODIGO (Persona Natural vs Empresa Agropecuaria)
  d_cod <- df_sub[df_sub$Modelo == "LightGBM_Completo" &
                  df_sub$Dimension == "CODIGO" &
                  df_sub$variable %in% top10_v, , drop = FALSE]
  d_cod$etq_ord <- factor(d_cod$etiqueta, levels = ord_top10)
  d_cod$Etiqueta_Subgrupo <- factor(
    d_cod$Etiqueta_Subgrupo,
    levels = c("Persona Natural", "Empresa Agropecuaria")
  )

  ymax_c <- max(d_cod$pct_importancia_pond, na.rm = TRUE) * 1.18
  p5_b <- ggplot(d_cod, aes(x = etq_ord, y = pct_importancia_pond, fill = Etiqueta_Subgrupo)) +
    geom_col(position = position_dodge(width = 0.74), width = 0.68) +
    geom_text(
      aes(label = sprintf("%.1f%%", pct_importancia_pond)),
      position = position_dodge(width = 0.74),
      hjust = -0.10, size = 2.75, color = PALETA_PUBLICACION[["texto"]]
    ) +
    coord_flip(ylim = c(0, ymax_c)) +
    scale_fill_manual(values = c(
      "Persona Natural"      = PALETA_PUBLICACION[["secundario"]],
      "Empresa Agropecuaria" = PALETA_PUBLICACION[["acento"]]
    )) +
    labs(
      title    = "B. Por Condición Jurídica (CODIGO)",
      subtitle = "Persona Natural (n=154,424) vs. Empresa Agropecuaria (n=4,297)",
      x        = NULL,
      y        = "Importancia SHAP relativa ponderada (%)",
      fill     = "Condición jurídica:"
    ) +
    tema_publicacion(base_size = 9.8) +
    theme(axis.text.y = element_text(size = 8.6))

  tit_f5 <- grid::textGrob(
    "Heterogeneidad Estructural de Determinantes SHAP en Test 2025 (LightGBM Completo, Top-10)",
    gp = grid::gpar(fontface = "bold", fontsize = 12.6, col = PALETA_PUBLICACION[["texto"]])
  )
  sub_f5 <- grid::textGrob(
    "Contribución porcentual ponderada sobre la suma total de mean(|SHAP|) desagregada por región natural y condición jurídica",
    gp = grid::gpar(fontsize = 9.2, col = PALETA_PUBLICACION[["subtitulo"]])
  )
  fig5_grob <- gridExtra::arrangeGrob(
    tit_f5, sub_f5,
    gridExtra::arrangeGrob(p5_a, p5_b, ncol = 2),
    ncol = 1, heights = c(0.055, 0.040, 0.905)
  )
  ruta_f5 <- file.path(dir_res_07, "fig5_heterogeneidad_shap_region_y_codigo.png")
  kb_f5   <- guardar_png_300dpi_06b(fig5_grob, ruta_f5, width = 14.8, height = 7.8)
  rm(d_reg, d_cod, p5_a, p5_b, tit_f5, sub_f5, fig5_grob); gc(verbose = FALSE)
  log_paso(sprintf("Figura 5/5 [OK]: %s (%.1f KB en %.1f s)",
                   basename(ruta_f5), kb_f5, as.numeric(difftime(Sys.time(), t_f5, units = "secs"))))

  t_tot <- round(as.numeric(difftime(Sys.time(), t0, units = "secs")), 2)
  log_paso(sprintf("=== FIN MODULO 06b COMPLETADO SIN ERRORES en %.2f s (5 PNG > 50 KB) ===", t_tot))

  c(
    fig1_6modelos   = ruta_f1,
    fig2_beeswarm   = ruta_f2,
    fig3_dep_top6   = ruta_f3,
    fig4_spearman   = ruta_f4,
    fig5_heterog    = ruta_f5,
    log_progreso_b  = ruta_log
  )
}
