# Paso 4.6: Genera config/ipc_peru_2015_2025.csv desde el cuadro oficial del INEI
# Fuente: INEI - Índice de Precios al Consumidor a Nivel Nacional (Base Dic. 2021 = 100)
# Archivo oficial descargado: diagnosticos/cache/ipc_oficial/n02_indice-precios_al_consumidor-nivel_nacional_nov26.xlsx
# Solo R (base unzip + xml2). Nunca escribe cifras a mano.

url_fuente <- paste0(
  "https://m.inei.gob.pe/media/MenuRecursivo/indices_tematicos/",
  "n02_indice-precios_al_consumidor-nivel_nacional_nov26.xlsx"
)
ruta_xlsx <- file.path(
  "diagnosticos", "cache", "ipc_oficial",
  "n02_indice-precios_al_consumidor-nivel_nacional_nov26.xlsx"
)
stopifnot(file.exists(ruta_xlsx))
md5_xlsx <- unname(tools::md5sum(ruta_xlsx))

tmp_u <- tempfile("xlsx_ipc_")
on.exit(unlink(tmp_u, recursive = TRUE), add = TRUE)
utils::unzip(ruta_xlsx, exdir = tmp_u)

ss_xml <- xml2::read_xml(file.path(tmp_u, "xl", "sharedStrings.xml"))
si_nodes <- xml2::xml_find_all(ss_xml, ".//*[local-name()='si']")
shared_strings <- vapply(si_nodes, function(nd) {
  paste(xml2::xml_text(xml2::xml_find_all(nd, ".//*[local-name()='t']")), collapse = "")
}, character(1L))

sx <- xml2::read_xml(file.path(tmp_u, "xl", "worksheets", "sheet1.xml"))
rows <- xml2::xml_find_all(sx, ".//*[local-name()='sheetData']/*[local-name()='row']")

anio_act <- NA_integer_
regs <- list()
for (r in rows) {
  cells <- xml2::xml_find_all(r, "./*[local-name()='c']")
  mapa <- list()
  for (cnd in cells) {
    col_let <- sub("[0-9]+$", "", xml2::xml_attr(cnd, "r"))
    tp <- xml2::xml_attr(cnd, "t")
    vnd <- xml2::xml_find_first(cnd, "./*[local-name()='v']")
    txt <- if (is.na(vnd)) "" else xml2::xml_text(vnd)
    if (!is.na(tp) && tp == "s" && nzchar(txt)) txt <- shared_strings[as.integer(txt) + 1L]
    mapa[[col_let]] <- trimws(txt)
  }
  a_txt <- if (!is.null(mapa$A)) mapa$A else ""
  if (grepl("^[0-9]{4}$", a_txt)) anio_act <- as.integer(a_txt)
  mes <- if (!is.null(mapa$B)) mapa$B else ""
  idx <- suppressWarnings(as.numeric(if (!is.null(mapa$C)) mapa$C else ""))
  if (!is.na(anio_act) && nzchar(mes) && !is.na(idx) && anio_act >= 2015L && anio_act <= 2025L) {
    regs[[length(regs) + 1L]] <- data.frame(
      ANIO = anio_act, mes = mes, indice = idx, stringsAsFactors = FALSE
    )
  }
}

df_m <- do.call(rbind, regs)
stopifnot(nrow(df_m) == 132L)

ipc_anual <- do.call(rbind, lapply(2015L:2025L, function(yy) {
  sub <- df_m[df_m$ANIO == yy, ]
  stopifnot(nrow(sub) == 12L)
  dic_v <- sub$indice[tolower(sub$mes) == "diciembre"]
  stopifnot(length(dic_v) == 1L)
  prom <- mean(sub$indice)
  data.frame(
    ANIO = yy,
    n_meses = nrow(sub),
    ipc_promedio_anual = round(prom, 6),
    ipc_diciembre = round(dic_v, 6),
    deflactor_base_dic2021 = round(prom / 100, 8),
    base_indice = "Diciembre 2021 = 100",
    fuente = "INEI - Indice de Precios al Consumidor a Nivel Nacional",
    codigo_serie = "INEI_IPC_NACIONAL_DIC2021_CUADRO_N02",
    fecha_corte = "2026-11",
    url_fuente = url_fuente,
    md5_xlsx_fuente = md5_xlsx,
    stringsAsFactors = FALSE
  )
}))

stopifnot(
  nrow(ipc_anual) == 11L,
  identical(ipc_anual$ANIO, 2015L:2025L),
  abs(ipc_anual$ipc_diciembre[ipc_anual$ANIO == 2021L] - 100.0) < 1e-9
)

# Escribir CSV UTF-8 sin BOM con fin de linea LF
ruta_out <- file.path("config", "ipc_peru_2015_2025.csv")
tmp_csv <- tempfile(fileext = ".csv")
utils::write.csv(ipc_anual, tmp_csv, row.names = FALSE)
lineas <- readLines(tmp_csv, warn = FALSE, encoding = "UTF-8")
con_out <- file(ruta_out, open = "wb")
writeBin(charToRaw(paste0(paste(lineas, collapse = "\n"), "\n")), con_out)
close(con_out)
unlink(tmp_csv)

cat(sprintf("[OK] Generado %s | filas=%d | bytes=%d | md5=%s\n",
            ruta_out, nrow(ipc_anual), file.info(ruta_out)$size, unname(tools::md5sum(ruta_out))))
print(ipc_anual[, c("ANIO", "n_meses", "ipc_promedio_anual", "ipc_diciembre",
                    "deflactor_base_dic2021")], row.names = FALSE)
