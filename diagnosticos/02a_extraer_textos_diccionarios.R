# ==============================================================================
# DIAGNOSTICO ENA 2014-2025 - SCRIPT 02a
# Extraccion literal de definiciones de diccionarios 2014-2024 (SPSS CSV)
# y diccionarios oficiales 2025 (PDF/TXT) con archivo y pagina exacta
# ==============================================================================

library(data.table)

dir.create("diagnosticos/salidas", showWarnings = FALSE, recursive = TRUE)

# 1. Leer diccionarios tabulares 2014-2024 y unificado
res14 <- fread("data/raw/resultado_variables_2014-2024.csv", encoding = "UTF-8")
dic_u <- fread("data/raw/diccionario_variables_unificadas_2014_2025.csv", encoding = "UTF-8")

# Variables de interes (32 estudio + adicionales + auxiliares clave)
vars_target <- unique(c(
  "P220_1", "P220_1_CANT_1", "P220_1_CANT_2", "P220_1_VAL", "P220_2", "P220_2_ENT",
  "P220_3", "P220_3A", "P220_3B", "P220_4", "P220_5", "P220_6", "P220_7",
  "P104_ENT", "P104_DEC", "P104_SUP_1", "P104_SUP_2", "P104_UM", "P104_COD",
  "P104_EQUIV_1", "P104_EQUIV_2", "P104_SUP_ha",
  "P1202_ENT", "P1202_DEC", "P1202_UM", "P1202_EQUIV_1", "P1202_EQUIV_2",
  "P217_SUP_1", "P217_SUP_2", "P217_SUP_ha",
  "P219_CANT_1", "P219_CANT_2", "P219_EQUIV_KG", "P219_UM", "P219_UM_COD",
  "P101", "P102", "P103", "P103_EE", "P1201", "P105", "P105_N",
  "P110_1", "P111", "P111_1", "P112", "P1215A_1",
  "P202", "P203", "P204_COD", "P204_TIPO", "P206_INI_MES", "P207_FIN_MES",
  "P208", "P212", "P213", "P214", "P215", "P216_3",
  "P234_COD", "P236", "P238", "P240",
  "P301A_3", "P1206", "P1206A", "P1206_SUP_1",
  "P701", "P704", "P707_1", "P801", "P901", "P905",
  "P1001A_TOTAL", "P1000_TOTAL",
  "P1102", "P1103", "P1104_A", "P1105", "P1106",
  "REGION", "ESTRATO", "CCDD", "ANIO",
  "CODIGO", "RESFIN", "NSEGM", "CONGLOMERADO", "CONGLOME", "NSELUA", "ID_PROD", "UA",
  "FACTOR", "FACTOR_PRODUCTOR", "FACTOR_SUPERFICIE", "MODULO_ORIGEN"
))

# 2. Parsear diccionarios_y_cuestionarios_2025_unificado.txt por archivo y pagina
lines_25 <- readLines("data/raw/diccionarios_y_cuestionarios_2025_unificado.txt", encoding = "UTF-8", warn = FALSE)

cur_file <- ""
cur_page <- ""
blocks <- list()
k <- 0L
for (i in seq_along(lines_25)) {
  ln <- lines_25[i]
  if (grepl("^ARCHIVO:", ln)) {
    cur_file <- trimws(sub("^ARCHIVO:\\s*", "", ln))
    next
  }
  if (grepl("^--- \\[.*Pagina", ln)) {
    cur_page <- trimws(ln)
    k <- k + 1L
    blocks[[k]] <- list(file = cur_file, page = cur_page, start_line = i, text = character())
    next
  }
  if (k > 0L) {
    blocks[[k]]$text <- c(blocks[[k]]$text, ln)
  }
}

# Para cada variable, extraer bloque literal de 2025 (donde aparece como entrada numerada de tabla del diccionario)
extract_var_2025 <- function(var_name) {
  # En los diccionarios PDF 2025 las variables aparecen como: "<num> <VARNAME> <desc>..." o con espacio interno por corte PDF (ej FACTOR_PROD UCTOR)
  pat_exact <- paste0("(^|\\s)", var_name, "(\\s|$)")
  hits <- list()
  for (b in blocks) {
    if (!grepl("DICCIONARIO_2025", b$file)) next
    txt <- b$text
    idx <- grep(pat_exact, txt)
    if (length(idx) == 0 && var_name == "FACTOR_PRODUCTOR") {
      idx <- grep("FACTOR_PROD", txt)
    }
    if (length(idx) > 0) {
      # Tomar desde la linea de aparicion hasta la siguiente variable numerada (ej "^[0-9]+ [A-Z]") o +20 lineas
      for (pos in idx) {
        # Evitar repetir Caratula/llaves comunes en 21 archivos: solo guardar primeros 2 diccionarios para llaves comunes
        if (var_name %in% c("ANIO","CCDD","REGION","ESTRATO","CODIGO","RESFIN","NSEGM","ID_PROD","UA","FACTOR_PRODUCTOR") && length(hits) >= 2) break
        end_pos <- min(length(txt), pos + 25L)
        if (pos < end_pos) {
          nxt <- grep("^[0-9]+\\s+[A-Z][A-Z0-9_]+", txt[(pos + 1L):end_pos])
          if (length(nxt) > 0) end_pos <- pos + nxt[1] - 1L
        }
        snippet <- paste(txt[pos:end_pos], collapse = " \\n ")
        hits[[length(hits) + 1L]] <- list(
          archivo_pag = gsub("^--- \\[\\s*|\\s*\\] ---$", "", b$page),
          linea_txt = b$start_line + pos,
          texto_literal = snippet
        )
      }
    }
  }
  hits
}

rows_out <- list()
for (v in vars_target) {
  r14 <- res14[variable == v]
  lbl14 <- if (nrow(r14) > 0) r14$etiqueta[1] else NA_character_
  fmt14 <- if (nrow(r14) > 0) r14$formato_spss[1] else NA_character_

  ru <- dic_u[codigo_columna_unificada == v]
  crit_u <- if (nrow(ru) > 0) ru$criterio_validacion_pregunta[1] else NA_character_
  p14_u  <- if (nrow(ru) > 0) ru$pregunta_2014_2024_csv[1] else NA_character_
  p25_u  <- if (nrow(ru) > 0) ru$pregunta_2025_pdf_txt[1] else NA_character_

  hits <- extract_var_2025(v)
  if (length(hits) == 0) {
    rows_out[[length(rows_out) + 1L]] <- data.table(
      variable = v,
      etiqueta_spss_2014_2024 = lbl14,
      formato_spss_2014_2024 = fmt14,
      criterio_unificado = crit_u,
      pregunta_unif_2014_2024 = p14_u,
      pregunta_unif_2025 = p25_u,
      fuente_dic_2025 = "NO ENCONTRADA EN DICCIONARIOS_2025_TXT",
      linea_txt_2025 = NA_integer_,
      texto_literal_dic_2025 = NA_character_
    )
  } else {
    for (h in hits) {
      rows_out[[length(rows_out) + 1L]] <- data.table(
        variable = v,
        etiqueta_spss_2014_2024 = lbl14,
        formato_spss_2014_2024 = fmt14,
        criterio_unificado = crit_u,
        pregunta_unif_2014_2024 = p14_u,
        pregunta_unif_2025 = p25_u,
        fuente_dic_2025 = h$archivo_pag,
        linea_txt_2025 = h$linea_txt,
        texto_literal_dic_2025 = h$texto_literal
      )
    }
  }
}

dt_ext <- rbindlist(rows_out, use.names = TRUE, fill = TRUE)
fwrite(dt_ext, "diagnosticos/salidas/02a_extractos_literales_diccionarios.csv")
cat(sprintf("02a OK: %d extractos escritos en diagnosticos/salidas/02a_extractos_literales_diccionarios.csv\n", nrow(dt_ext)))
