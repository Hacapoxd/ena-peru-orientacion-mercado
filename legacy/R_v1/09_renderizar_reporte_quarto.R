# ==============================================================================
# PROYECTO: Ciencia de Datos - Encuesta Nacional Agropecuaria (ENA 2015-2025)
# SCRIPT:   09_renderizar_reporte_quarto.R
# OBJETIVO: Renderizar el paper IEEE reproducible en Quarto (.qmd -> .pdf)
#           preservando la libreria activa de renv, normalizando rutas
#           temporales para Positron/VS Code/targets y validando el peso PDF.
# ==============================================================================

localizar_quarto_cli <- function() {
  cands <- c(
    Sys.which("quarto"),
    "C:/Program Files/RStudio/resources/app/bin/quarto/bin/quarto.exe",
    "C:/Program Files/Quarto/bin/quarto.exe",
    file.path(Sys.getenv("LOCALAPPDATA"), "Programs/Quarto/bin/quarto.exe")
  )
  cands <- unique(cands[nzchar(cands)])
  existentes <- cands[file.exists(cands)]
  if (length(existentes) == 0L) "" else existentes[1L]
}

ejecutar_09_renderizar_quarto <- function(
  ruta_qmd      = "reports/reporte_ena_2015_2025.qmd",
  deps_archivos = NULL,
  max_mb_pdf    = 100
) {
  invisible(deps_archivos)
  if (!file.exists(ruta_qmd)) {
    stop(sprintf("No se encontro el documento Quarto: '%s'.", ruta_qmd))
  }

  quarto_bin <- localizar_quarto_cli()
  stopifnot(nzchar(quarto_bin), file.exists(quarto_bin))

  # Normalizar directorio temporal absoluto para evitar colisiones con TMP=.tmp
  dir_tmp_abs <- normalizePath(".tmp", winslash = "/", mustWork = FALSE)
  if (!dir.exists(dir_tmp_abs)) {
    dir.create(dir_tmp_abs, recursive = TRUE, showWarnings = FALSE)
  }

  # Preservar y restaurar variables de entorno y directorio de trabajo
  vars_env <- c("R_LIBS", "TMP", "TEMP", "TMPDIR")
  env_prev <- Sys.getenv(vars_env, unset = NA_character_)
  wd_prev  <- getwd()
  on.exit({
    setwd(wd_prev)
    for (v in vars_env) {
      if (is.na(env_prev[[v]])) {
        Sys.unsetenv(v)
      } else {
        do.call(Sys.setenv, setNames(list(env_prev[[v]]), v))
      }
    }
  }, add = TRUE)

  Sys.setenv(
    R_LIBS = paste(.libPaths(), collapse = .Platform$path.sep),
    TMP    = dir_tmp_abs,
    TEMP   = dir_tmp_abs,
    TMPDIR = dir_tmp_abs
  )

  ruta_qmd_abs <- normalizePath(ruta_qmd, winslash = "/", mustWork = TRUE)
  dir_qmd      <- dirname(ruta_qmd_abs)
  archivo_qmd  <- basename(ruta_qmd_abs)

  setwd(dir_qmd)
  status <- system2(
    quarto_bin,
    args = c("render", archivo_qmd)
  )
  if (!identical(status, 0L)) {
    stop(sprintf("Fallo quarto render (codigo de salida %s).", status))
  }

  ruta_pdf_abs  <- sub("\\.qmd$", ".pdf",  ruta_qmd_abs)
  ruta_html_abs <- sub("\\.qmd$", ".html", ruta_qmd_abs)
  if (!file.exists(ruta_pdf_abs)) {
    stop(sprintf("No se genero el archivo PDF esperado: '%s'.", ruta_pdf_abs))
  }
  if (!file.exists(ruta_html_abs)) {
    stop(sprintf("No se genero el archivo HTML esperado: '%s'.", ruta_html_abs))
  }

  peso_pdf_mb  <- file.info(ruta_pdf_abs)$size  / (1024^2)
  peso_html_mb <- file.info(ruta_html_abs)$size / (1024^2)
  if (is.na(peso_pdf_mb) || peso_pdf_mb <= 0 || peso_pdf_mb > max_mb_pdf) {
    stop(sprintf(
      "Peso de PDF fuera de rango permitido (%.2f MB; limite %.1f MB).",
      peso_pdf_mb, max_mb_pdf
    ))
  }

  ruta_pdf_rel  <- sub("\\.qmd$", ".pdf",  ruta_qmd)
  ruta_html_rel <- sub("\\.qmd$", ".html", ruta_qmd)

  message(sprintf(
    "[09_renderizar_reporte_quarto] Salidas generadas OK: %s (%.2f MB <= %.0f MB) | %s (%.2f MB)",
    ruta_pdf_rel, peso_pdf_mb, max_mb_pdf, ruta_html_rel, peso_html_mb
  ))

  c(ruta_pdf_rel, ruta_html_rel)
}
