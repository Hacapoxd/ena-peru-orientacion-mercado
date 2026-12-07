# Tarea 4.5c — Fase 1: Empaquetado literal de código para revisión externa (solo lectura sobre fuentes)
# Genera paquetes .md en diagnosticos/cache/revision_codigo/ con formato "L001| código"
# y verifica fidelidad byte a byte contra cada archivo fuente (MD5 y comparación raw).
# Solo R. Sin modificar ningún archivo fuera de diagnosticos/.

dir_paquetes <- file.path("diagnosticos", "cache", "revision_codigo")
dir_salidas <- file.path("diagnosticos", "salidas")
dir.create(dir_paquetes, recursive = TRUE, showWarnings = FALSE)
dir.create(dir_salidas, recursive = TRUE, showWarnings = FALSE)

# Limpiar paquetes previos en cache/revision_codigo para evitar residuos
previos <- list.files(dir_paquetes, pattern = "^REV_.*\\.md$", full.names = TRUE)
if (length(previos) > 0L) unlink(previos)

# Especificación de paquetes (regla: dividir si supera ~1500 líneas sin partir archivos)
# REV_1_base (1,729 líneas fuente -> dividido en REV_1a_base y REV_1b_base)
# REV_5_tests (1,446 líneas fuente + encabezados ~1,510 -> dividido en REV_5a_tests y REV_5b_tests)
paquetes_spec <- list(
  REV_1a_base = list(
    titulo = "Paquete REV_1a: Configuración (config/*.yml) y DAG (_targets.R)",
    archivos = c(sort(Sys.glob("config/*.yml")), "_targets.R")
  ),
  REV_1b_base = list(
    titulo = "Paquete REV_1b: Utilidades base (R/utils_*.R)",
    archivos = sort(Sys.glob("R/utils_*.R"))
  ),
  REV_2_ingesta = list(
    titulo = "Paquete REV_2: Ingesta (R/10_ingesta.R)",
    archivos = "R/10_ingesta.R"
  ),
  REV_3_armonizacion = list(
    titulo = "Paquete REV_3: Armonización (R/11_armonizar.R y sql/*.sql)",
    archivos = c("R/11_armonizar.R", sort(Sys.glob("sql/*.sql")))
  ),
  REV_4_poblacion_calidad = list(
    titulo = "Paquete REV_4: Población y calidad (R/12_poblacion.R y R/13_calidad_produccion.R)",
    archivos = c("R/12_poblacion.R", "R/13_calidad_produccion.R")
  ),
  REV_5a_tests = list(
    titulo = "Paquete REV_5a: Tests (helper + etapas 10 y 11)",
    archivos = c(
      "tests/testthat/helper-armonizar.R",
      "tests/testthat/test-10_ingesta.R",
      "tests/testthat/test-11_armonizar.R",
      "tests/testthat/test-11_armonizar_43c.R"
    )
  ),
  REV_5b_tests = list(
    titulo = "Paquete REV_5b: Tests (etapas 12, 13 y utils)",
    archivos = c(
      "tests/testthat/test-12_poblacion.R",
      "tests/testthat/test-12_trazabilidad_y_contratos.R",
      "tests/testthat/test-13_calidad.R",
      "tests/testthat/test-utils_io.R",
      "tests/testthat/test-utils_validacion.R"
    )
  )
)

# Verificar cobertura exacta de los 29 archivos del inventario
esperados <- c(
  sort(Sys.glob("R/*.R")),
  sort(Sys.glob("sql/*.sql")),
  sort(Sys.glob("config/*.yml")),
  "_targets.R",
  sort(Sys.glob("tests/testthat/*.R"))
)
incluidos <- unlist(lapply(paquetes_spec, `[[`, "archivos"), use.names = FALSE)
stopifnot(
  length(setdiff(esperados, incluidos)) == 0L,
  length(setdiff(incluidos, esperados)) == 0L,
  length(incluidos) == length(unique(incluidos))
)

lenguaje_archivo <- function(ruta) {
  ext <- tolower(tools::file_ext(ruta))
  if (ext == "r") return("r")
  if (ext == "sql") return("sql")
  if (ext %in% c("yml", "yaml")) return("yaml")
  "text"
}

leer_lineas_raw_lf <- function(ruta) {
  sz <- file.info(ruta)$size
  raw_b <- readBin(ruta, what = "raw", n = sz)
  # Comprobar sin CR y con LF final
  n_cr <- sum(raw_b == as.raw(0x0d))
  termina_lf <- length(raw_b) > 0L && raw_b[length(raw_b)] == as.raw(0x0a)
  if (n_cr > 0L) stop("Archivo con CR detectado: ", ruta)
  if (!termina_lf) stop("Archivo sin LF final detectado: ", ruta)
  txt <- rawToChar(raw_b)
  # Dividir por LF exacto conservando líneas vacías; quitar último elemento vacío tras LF final
  partes <- strsplit(txt, "\n", fixed = TRUE, useBytes = TRUE)[[1L]]
  list(raw = raw_b, lineas = partes, bytes = length(raw_b), md5 = unname(tools::md5sum(ruta)))
}

escribir_utf8_lf <- function(lineas, ruta_dest) {
  txt <- paste0(paste(lineas, collapse = "\n"), "\n")
  con <- file(ruta_dest, open = "wb")
  on.exit(close(con), add = TRUE)
  writeBin(charToRaw(txt), con)
}

# Verificar que ningún archivo contenga el delimitador de bloque ````
fidelidad_rows <- list()
resumen_rows <- list()

for (pkg_nm in names(paquetes_spec)) {
  spec <- paquetes_spec[[pkg_nm]]
  out_md <- file.path(dir_paquetes, paste0(pkg_nm, ".md"))
  buf <- c(
    paste0("# ", spec$titulo),
    "",
    sprintf("- Generado por script: `diagnosticos/80_empaquetar_codigo.R`"),
    sprintf("- Archivos incluidos (%d): %s",
            length(spec$archivos), paste(sprintf("`%s`", spec$archivos), collapse = ", ")),
    ""
  )

  for (arch in spec$archivos) {
    info <- leer_lineas_raw_lf(arch)
    n_lin <- length(info$lineas)
    ancho <- max(3L, nchar(as.character(n_lin)))
    fmt <- paste0("L%0", ancho, "d| %s")
    numeradas <- sprintf(fmt, seq_len(n_lin), info$lineas)
    lang <- lenguaje_archivo(arch)
    # Usar 4 backticks para evitar cualquier colisión con ``` dentro del código
    buf <- c(
      buf,
      paste0("## Archivo: ", arch),
      sprintf("- Líneas: %d | Bytes: %d | MD5: `%s`", n_lin, info$bytes, info$md5),
      "",
      paste0("````", lang),
      numeradas,
      "````",
      ""
    )
  }

  escribir_utf8_lf(buf, out_md)

  # --- Verificación byte a byte leyendo el .md recién escrito desde disco ---
  md_sz <- file.info(out_md)$size
  md_raw <- readBin(out_md, what = "raw", n = md_sz)
  md_txt <- rawToChar(md_raw)
  md_lines <- strsplit(md_txt, "\n", fixed = TRUE, useBytes = TRUE)[[1L]]

  # Parsear secciones "## Archivo: <ruta>" -> bloque ````lang ... ````
  idx_headers <- grep("^## Archivo: ", md_lines, useBytes = TRUE)
  stopifnot(length(idx_headers) == length(spec$archivos))

  pkg_ok <- TRUE
  for (k in seq_along(idx_headers)) {
    h_idx <- idx_headers[k]
    arch_parsed <- sub("^## Archivo: ", "", md_lines[h_idx], useBytes = TRUE)
    stopifnot(identical(arch_parsed, spec$archivos[k]))

    # Buscar apertura y cierre de bloque ````
    start_fence <- h_idx + 1L
    while (start_fence <= length(md_lines) && !grepl("^````[a-z]+$", md_lines[start_fence], useBytes = TRUE)) {
      start_fence <- start_fence + 1L
    }
    end_fence <- start_fence + 1L
    while (end_fence <= length(md_lines) && !identical(md_lines[end_fence], "````")) {
      end_fence <- end_fence + 1L
    }
    stopifnot(start_fence < end_fence, end_fence <= length(md_lines))

    bloque_num <- md_lines[(start_fence + 1L):(end_fence - 1L)]
    # Verificar formato L001| ... y quitar prefijo de número de línea
    ok_fmt <- all(grepl("^L[0-9]{3,}\\| ", bloque_num, useBytes = TRUE))
    stopifnot(ok_fmt)
    bloque_sin_num <- sub("^L[0-9]{3,}\\| ", "", bloque_num, useBytes = TRUE)

    # Reconstruir bytes exactos con LF final
    txt_rec <- paste0(paste(bloque_sin_num, collapse = "\n"), "\n")
    raw_rec <- charToRaw(txt_rec)

    orig <- leer_lineas_raw_lf(arch_parsed)
    tmp_f <- tempfile(fileext = ".tmp")
    con_t <- file(tmp_f, open = "wb")
    writeBin(raw_rec, con_t)
    close(con_t)
    md5_rec <- unname(tools::md5sum(tmp_f))
    unlink(tmp_f)

    identico <- identical(raw_rec, orig$raw) && identical(md5_rec, orig$md5)
    if (!identico) pkg_ok <- FALSE

    fidelidad_rows[[length(fidelidad_rows) + 1L]] <- data.frame(
      paquete = paste0(pkg_nm, ".md"),
      archivo = arch_parsed,
      lineas = length(orig$lineas),
      bytes_orig = orig$bytes,
      bytes_rec = length(raw_rec),
      md5_orig = orig$md5,
      md5_rec = md5_rec,
      identico_byte_a_byte = identico,
      stringsAsFactors = FALSE
    )
  }

  resumen_rows[[length(resumen_rows) + 1L]] <- data.frame(
    paquete = paste0(pkg_nm, ".md"),
    ruta = out_md,
    n_archivos = length(spec$archivos),
    lineas_paquete = length(md_lines),
    bytes_paquete = md_sz,
    verificacion_ok = pkg_ok,
    stringsAsFactors = FALSE
  )
}

df_resumen <- do.call(rbind, resumen_rows)
df_fidelidad <- do.call(rbind, fidelidad_rows)

utils::write.csv(df_resumen, file.path(dir_salidas, "rev_paquetes_resumen.csv"), row.names = FALSE)
utils::write.csv(df_fidelidad, file.path(dir_salidas, "rev_paquetes_fidelidad.csv"), row.names = FALSE)

cat("=== RESUMEN PAQUETES DE CODIGO ===\n")
print(df_resumen[, c("paquete", "n_archivos", "lineas_paquete", "bytes_paquete", "verificacion_ok")],
      row.names = FALSE)
cat("\n=== VERIFICACION BYTE A BYTE POR FUENTE ===\n")
print(df_fidelidad[, c("paquete", "archivo", "lineas", "bytes_orig", "md5_orig", "identico_byte_a_byte")],
      row.names = FALSE)

stopifnot(all(df_resumen$verificacion_ok), all(df_fidelidad$identico_byte_a_byte))
cat(sprintf("\n[OK] %d paquetes generados; %d/%d fuentes verificadas byte a byte (MD5 identico).\n",
            nrow(df_resumen), sum(df_fidelidad$identico_byte_a_byte), nrow(df_fidelidad)))
