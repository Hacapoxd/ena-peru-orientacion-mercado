# Paso 4.5b — Fase 1: Diagnostico y auditoria completa de docs/trazabilidad.csv (solo lectura)
# Solo R. Sin modificar nada.

ruta_csv <- "docs/trazabilidad.csv"
raw_bytes <- readBin(ruta_csv, what = "raw", n = file.info(ruta_csv)$size)
tiene_bom <- length(raw_bytes) >= 3L && identical(as.integer(raw_bytes[1:3]), c(0xefL, 0xbbL, 0xbfL))
n_cr <- sum(raw_bytes == as.raw(0x0d))
n_lf <- sum(raw_bytes == as.raw(0x0a))
eol_tipo <- if (n_cr == 0L && n_lf > 0L) "LF" else if (n_cr == n_lf) "CRLF" else "MIXTO"

lineas_csv <- readLines(ruta_csv, encoding = "UTF-8", warn = FALSE)
es_utf8 <- all(validUTF8(lineas_csv))
traz <- utils::read.csv(ruta_csv, stringsAsFactors = FALSE, encoding = "UTF-8")

cat("=== 1.1 ESTRUCTURA DE docs/trazabilidad.csv ===\n")
cat(sprintf("Tamano bytes: %d | BOM: %s | UTF-8 valido: %s | EOL: %s (CR=%d, LF=%d)\n",
            length(raw_bytes), tiene_bom, es_utf8, eol_tipo, n_cr, n_lf))
cat(sprintf("Delimitador: ',' | Comillas: '\"' | Lineas totales: %d | Filas de datos: %d | Cols: %d\n",
            length(lineas_csv), nrow(traz), ncol(traz)))
cat("Columnas:", paste(names(traz), collapse = ", "), "\n\n")

cat("=== CONTENIDO LITERAL COMPLETO ===\n")
for (i in seq_along(lineas_csv)) {
  cat(sprintf("%2d: %s\n", i, lineas_csv[i]))
}

cat("\n=== 1.2 TEST QUE LEE trazabilidad.csv ===\n")
arch_tests <- list.files("tests/testthat", pattern = "\\.R$", full.names = TRUE)
for (at in arch_tests) {
  lt <- readLines(at, encoding = "UTF-8", warn = FALSE)
  hits <- grep("trazabilidad", lt)
  if (length(hits) > 0L) {
    cat(sprintf("Encontrado en %s (lineas: %s)\n", at, paste(hits, collapse = ", ")))
  }
}

cat("\n=== 1.3 AUDITORIA FILA POR FILA (CORR-01..15) ===\n")
targets_lines <- readLines("_targets.R", encoding = "UTF-8", warn = FALSE)
dec_lines <- readLines("docs/DECISIONES_VARIABLES_ENA.md", encoding = "UTF-8", warn = FALSE)

buscar_lineas <- function(ruta, patron, fixed = FALSE) {
  if (!file.exists(ruta)) return(integer(0))
  ll <- readLines(ruta, encoding = "UTF-8", warn = FALSE)
  grep(patron, ll, fixed = fixed)
}

res_aud <- lapply(seq_len(nrow(traz)), function(i) {
  cid <- traz$correccion[i]
  # (a) Funciones
  fns <- strsplit(traz$funcion[i], ";", fixed = TRUE)[[1L]]
  fns <- fns[nzchar(fns)]
  ev_a <- vapply(fns, function(fs) {
    p <- strsplit(fs, "::", fixed = TRUE)[[1L]]
    ln <- buscar_lineas(p[1L], paste0("^", p[2L], "\\s*<-\\s*function"))
    if (length(ln) > 0L) sprintf("%s:%d (%s)", p[1L], ln[1L], p[2L]) else sprintf("FALTA:%s", fs)
  }, character(1L))
  ok_a <- all(!startsWith(ev_a, "FALTA:"))

  # (b) SQL
  sqls <- strsplit(traz$sql[i], ";", fixed = TRUE)[[1L]]
  sqls <- sqls[nzchar(sqls)]
  if (length(sqls) == 0L) {
    ev_b <- "(sin SQL)"
    ok_b <- TRUE
  } else {
    ev_b <- vapply(sqls, function(sq) {
      if (!file.exists(sq)) return(sprintf("FALTA:%s", sq))
      ln <- buscar_lineas(sq, cid, fixed = TRUE)
      if (length(ln) > 0L) sprintf("%s:L%s", sq, paste(ln, collapse = ",")) else sprintf("%s(existe,sin_tag)", sq)
    }, character(1L))
    ok_b <- all(!startsWith(ev_b, "FALTA:"))
  }

  # (c) Test
  rt <- traz$test[i]
  if (!file.exists(rt)) {
    ev_c <- sprintf("FALTA:%s", rt)
    ok_c <- FALSE
  } else {
    ln <- buscar_lineas(rt, cid, fixed = TRUE)
    ok_c <- length(ln) > 0L
    ev_c <- if (ok_c) sprintf("%s:L%s", rt, paste(ln, collapse = ",")) else sprintf("%s(SIN_TAG_%s)", rt, cid)
  }

  # (d) Targets
  tgts <- strsplit(traz$target[i], ";", fixed = TRUE)[[1L]]
  tgts <- tgts[nzchar(tgts)]
  ev_d <- vapply(tgts, function(tg) {
    ln <- grep(paste0("tar_target\\(\\s*", tg, "\\b"), targets_lines)
    if (length(ln) == 0L) {
      # formato multilinea: tar_target(\n    <tg>,
      idx <- grep(paste0("^\\s*", tg, ",\\s*$"), targets_lines)
      ln <- idx
    }
    if (length(ln) > 0L) sprintf("_targets.R:%d (%s)", ln[1L], tg) else sprintf("FALTA:%s", tg)
  }, character(1L))
  ok_d <- all(!startsWith(ev_d, "FALTA:"))

  data.frame(
    CORR = cid,
    a_ok = ok_a, a_ev = paste(ev_a, collapse = " ; "),
    b_ok = ok_b, b_ev = paste(ev_b, collapse = " ; "),
    c_ok = ok_c, c_ev = ev_c,
    d_ok = ok_d, d_ev = paste(ev_d, collapse = " ; "),
    stringsAsFactors = FALSE
  )
})
df_aud <- do.call(rbind, res_aud)
for (i in seq_len(nrow(df_aud))) {
  cat(sprintf("%s | a=%s [%s] | b=%s [%s] | c=%s [%s] | d=%s [%s]\n",
              df_aud$CORR[i], df_aud$a_ok[i], df_aud$a_ev[i],
              df_aud$b_ok[i], df_aud$b_ev[i], df_aud$c_ok[i], df_aud$c_ev[i],
              df_aud$d_ok[i], df_aud$d_ev[i]))
}

cat("\n=== Verificacion puntual de CORR-12 en test-13_calidad.R y R/13_calidad_produccion.R ===\n")
cat("CORR-12 en test-13_calidad.R:", length(buscar_lineas("tests/testthat/test-13_calidad.R", "CORR-12", fixed = TRUE)), "\n")
cat("CORR-12 en R/13_calidad_produccion.R:", length(buscar_lineas("R/13_calidad_produccion.R", "CORR-12", fixed = TRUE)), "\n")
cat("aplicar_reglas_calidad en R/13:", paste(buscar_lineas("R/13_calidad_produccion.R", "^aplicar_reglas_calidad\\s*<-\\s*function"), collapse = ","), "\n")
cat("dataset_modelo_final en _targets.R:", paste(grep("^\\s*dataset_modelo_final,", targets_lines), collapse = ","), "\n")
