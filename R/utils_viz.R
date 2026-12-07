# Utilidades gráficas unificadas para todo el proyecto ENA Perú 2015-2025
# Referencias: docs/CONTEXTO_PROYECTO_ENA.md (§5), docs/DECISIONES_VARIABLES_ENA.md v1.2.4 (§6)
# Regla: una sola paleta daltónico-segura y un solo tema sobrio de publicación científica.

# Paleta central del artículo (inspirada en Okabe-Ito + tonos editoriales sobrios)
paleta_ena <- function() {
  c(
    primario = "#1B4F72",
    secundario = "#D35400",
    mercado = "#1B7837",
    autoconsumo = "#636363",
    costa = "#0072B2",
    sierra = "#D55E00",
    selva = "#009E73",
    alerta = "#B2182B",
    neutro = "#4B5563",
    gris_suave = "#E5E7EB"
  )
}

# Tema ggplot2 estándar para figuras del artículo
tema_ena <- function(base_size = 10.5) {
  checkmate::assert_number(base_size, lower = 6, upper = 24)
  pal <- paleta_ena()
  ggplot2::theme_minimal(base_size = base_size) +
    ggplot2::theme(
      plot.background = ggplot2::element_rect(fill = "white", colour = NA),
      panel.background = ggplot2::element_rect(fill = "white", colour = NA),
      panel.grid.minor = ggplot2::element_blank(),
      panel.grid.major = ggplot2::element_line(colour = pal[["gris_suave"]], linewidth = 0.35),
      axis.line = ggplot2::element_line(colour = "#9CA3AF", linewidth = 0.4),
      axis.text = ggplot2::element_text(colour = "#1F2937"),
      axis.title = ggplot2::element_text(colour = "#111827", face = "bold"),
      plot.title = ggplot2::element_text(
        colour = "#111827", face = "bold", size = base_size + 2, margin = ggplot2::margin(b = 4)
      ),
      plot.subtitle = ggplot2::element_text(
        colour = pal[["neutro"]], size = base_size - 0.5, margin = ggplot2::margin(b = 8)
      ),
      plot.caption = ggplot2::element_text(
        colour = pal[["neutro"]], size = base_size - 2, hjust = 0, margin = ggplot2::margin(t = 8)
      ),
      strip.text = ggplot2::element_text(face = "bold", colour = "#111827"),
      strip.background = ggplot2::element_rect(fill = "#F3F4F6", colour = NA),
      legend.position = "bottom",
      legend.title = ggplot2::element_text(face = "bold", size = base_size - 0.5),
      plot.margin = ggplot2::margin(10, 12, 10, 10)
    )
}

# Guarda un gráfico ggplot2 en PNG (300 dpi) y PDF vectorial; devuelve ambas rutas
guardar_figura_ena <- function(grafico,
                               dir_out,
                               nombre_base,
                               width = 8.5,
                               height = 5.2,
                               dpi = 300L) {
  checkmate::assert_class(grafico, "ggplot")
  checkmate::assert_string(dir_out, min.chars = 1L)
  checkmate::assert_string(nombre_base, min.chars = 1L)
  checkmate::assert_number(width, lower = 2, upper = 20)
  checkmate::assert_number(height, lower = 2, upper = 20)
  checkmate::assert_count(dpi, positive = TRUE)

  dir_abs <- asegurar_directorio(dir_out)
  r_png <- file.path(dir_abs, paste0(nombre_base, ".png"))
  r_pdf <- file.path(dir_abs, paste0(nombre_base, ".pdf"))

  ggplot2::ggsave(
    filename = r_png, plot = grafico, width = width, height = height,
    units = "in", dpi = as.integer(dpi), bg = "white"
  )
  dev_pdf <- if (isTRUE(capabilities("cairo"))) grDevices::cairo_pdf else "pdf"
  ggplot2::ggsave(
    filename = r_pdf, plot = grafico, width = width, height = height,
    units = "in", device = dev_pdf, bg = "white"
  )
  c(r_png, r_pdf)
}

# Catálogo oficial de regiones naturales INEI (DEC §4.1-#23)
catalogo_regiones_pe <- function() {
  c("1" = "Costa", "2" = "Sierra", "3" = "Selva")
}

# Catálogo oficial de los 25 departamentos del Perú por CCDD INEI (DEC §4.1-#24)
catalogo_departamentos_pe <- function() {
  tibble::tibble(
    CCDD = sprintf("%02d", 1:25),
    nombre = c(
      "Amazonas", "Áncash", "Apurímac", "Arequipa", "Ayacucho",
      "Cajamarca", "Callao", "Cusco", "Huancavelica", "Huánuco",
      "Ica", "Junín", "La Libertad", "Lambayeque", "Lima",
      "Loreto", "Madre de Dios", "Moquegua", "Pasco", "Piura",
      "Puno", "San Martín", "Tacna", "Tumbes", "Ucayali"
    )
  )
}
