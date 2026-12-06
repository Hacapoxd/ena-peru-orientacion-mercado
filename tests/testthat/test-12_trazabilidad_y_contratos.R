# Pruebas de contrato 4.3-D: trazabilidad (D2/D3a), CORR-15 (D1/D3b/D3e),
# cobertura total del ORDER BY de ID_FILA_CULTIVO (D3c) y escritor por archivo (D3d)
source(here::here("R", "utils_io.R"))
source(here::here("R", "10_ingesta.R"))

testthat::test_that("D3a: trazabilidad.csv cubre CORR-01..15 y apunta a recursos existentes", {
  raiz <- here::here()
  cfg <- leer_config(raiz = raiz)
  ruta_traz <- ruta_proyecto(cfg$rutas$trazabilidad_csv, raiz = raiz)
  testthat::expect_true(file.exists(ruta_traz))

  traz <- utils::read.csv(ruta_traz, stringsAsFactors = FALSE)
  cols_esp <- c("correccion", "descripcion", "funcion", "sql", "test", "target", "estado")
  testthat::expect_identical(names(traz), cols_esp)
  testthat::expect_identical(traz$correccion, sprintf("CORR-%02d", 1:15))

  # CORR-01, CORR-09 y CORR-14 deben figurar como "pendiente 4.4"
  pend <- traz$correccion[traz$estado == "pendiente 4.4"]
  testthat::expect_setequal(pend, c("CORR-01", "CORR-09", "CORR-14"))
  impl <- traz[traz$estado == "implementada", , drop = FALSE]
  testthat::expect_equal(nrow(impl), 12L)

  targets_txt <- paste(readLines(ruta_proyecto("_targets.R", raiz = raiz), warn = FALSE),
                       collapse = "\n")

  for (i in seq_len(nrow(traz))) {
    cid <- traz$correccion[i]
    # Verificar funciones (formato archivo::funcion separados por ';')
    fns <- strsplit(traz$funcion[i], ";", fixed = TRUE)[[1L]]
    for (fn_spec in fns[nzchar(fns)]) {
      partes <- strsplit(fn_spec, "::", fixed = TRUE)[[1L]]
      ruta_r <- ruta_proyecto(partes[1L], raiz = raiz)
      testthat::expect_true(file.exists(ruta_r), info = fn_spec)
      txt_r <- paste(readLines(ruta_r, warn = FALSE), collapse = "\n")
      testthat::expect_match(txt_r, paste0(partes[2L], "\\s*<-\\s*function"), info = fn_spec)
    }
    # Verificar archivos SQL referenciados
    sqls <- strsplit(traz$sql[i], ";", fixed = TRUE)[[1L]]
    for (sq in sqls[nzchar(sqls)]) {
      testthat::expect_true(file.exists(ruta_proyecto(sq, raiz = raiz)), info = sq)
    }
    # Verificar archivo de test existente y referencia literal CORR-NN si esta implementada
    ruta_t <- ruta_proyecto(traz$test[i], raiz = raiz)
    testthat::expect_true(file.exists(ruta_t), info = cid)
    if (identical(traz$estado[i], "implementada")) {
      txt_t <- paste(readLines(ruta_t, warn = FALSE), collapse = "\n")
      testthat::expect_match(txt_t, cid, fixed = TRUE, info = paste(cid, ruta_t))
    }
    # Verificar targets declarados en _targets.R
    tgts <- strsplit(traz$target[i], ";", fixed = TRUE)[[1L]]
    for (tg in tgts[nzchar(tgts)]) {
      testthat::expect_match(targets_txt, paste0("tar_target\\(\\s*", tg, "\\b"), info = tg)
    }
  }
})

testthat::test_that("CORR-15 (D1/D3b/D3e): diccionario sintetico y paridad con variables.yml", {
  tmp_dir <- withr::local_tempdir()
  # Prueba sintetica con variables minimas
  vars_sint <- list(
    objetivo = list(
      nombre = "ORIENTACION_MERCADO", bloque = "objetivo", nivel = "Cultivo",
      tipo = "binaria", valores_validos = c(0L, 1L), na_estructural = integer(0),
      decision = "DEC §3", descripcion = "Venta (1/0)"
    ),
    diseno_muestral = list(
      list(nombre = "UPM", bloque = "diseno_muestral", nivel = "UPM", tipo = "caracter",
           valores_validos = "no_vacio", na_estructural = integer(0),
           decision = "DEC §6", descripcion = "UPM")
    ),
    predictoras = list(
      list(nombre = "P208", bloque = "ex_ante", nivel = "Cultivo", tipo = "categorica",
           valores_validos = 1:4, na_estructural = integer(0),
           decision = "DEC §4.1-#5", descripcion = "Conduccion espacial (no riego)")
    ),
    excluidas = list(
      list(nombre = "P219_EQUIV_KG", nivel = "Cultivo", tipo = "numerica",
           decision = "DEC §5", descripcion = "Peso en kg por una unidad de medida, no produccion")
    )
  )
  out_sint <- file.path(tmp_dir, "dic_sint.csv")
  dic_s <- generar_diccionario_variables(vars_cfg = vars_sint, ruta_out = out_sint, raiz = tmp_dir)
  testthat::expect_true(file.exists(out_sint))
  testthat::expect_equal(nrow(dic_s), 4L)
  testthat::expect_equal(dic_s$bloque[dic_s$nombre == "P219_EQUIV_KG"], "auxiliar")

  # Verificacion real: docs/diccionario_variables.csv == generar_diccionario_variables()
  raiz <- here::here()
  cfg <- leer_config(raiz = raiz)
  dic_esperado <- generar_diccionario_variables(raiz = raiz)
  dic_disco <- tibble::as_tibble(
    utils::read.csv(ruta_proyecto(cfg$rutas$diccionario_csv, raiz = raiz),
                    stringsAsFactors = FALSE, colClasses = "character")
  )
  testthat::expect_equal(dic_disco, dic_esperado)
  testthat::expect_true(all(nzchar(trimws(dic_disco$descripcion))))
  testthat::expect_true(all(nzchar(trimws(dic_disco$decision))))

  # Definiciones obligatorias de CORR-15
  desc_of <- function(nm) dic_disco$descripcion[dic_disco$nombre == nm]
  testthat::expect_match(desc_of("P208"), "Conducción espacial.*Homogéneo.*Vergel.*NO es riego")
  testthat::expect_match(desc_of("P204_TIPO"), "1 Transitorio.*2 Permanente estacional.*3 Perm")
  testthat::expect_match(desc_of("P219_EQUIV_KG"), "kg por una unidad de medida, no producción")
  testthat::expect_match(desc_of("P111_1"), "Tiene al menos una parcela propia")
})

testthat::test_that("D3c: ORDER BY de ID_FILA_CULTIVO cubre las 79 columnas de columnas_ingesta", {
  raiz <- here::here()
  cols_79 <- leer_columnas_ingesta(raiz = raiz)$nombre
  sql_txt <- paste(readLines(ruta_proyecto("sql", "01_llave_ua.sql", raiz = raiz), warn = FALSE),
                   collapse = "\n")
  m <- regexec(
    "ROW_NUMBER\\(\\)\\s+OVER\\s*\\(\\s*ORDER BY([\\s\\S]*?)\\)\\s*AS\\s+ID_FILA_CULTIVO",
    sql_txt, perl = TRUE
  )
  bloque <- regmatches(sql_txt, m)[[1L]][2L]
  testthat::expect_true(nzchar(bloque))

  tokens_ord <- trimws(unlist(strsplit(bloque, "[,\\s]+", perl = TRUE)))
  tokens_ord <- tokens_ord[nzchar(tokens_ord)]

  # Excepciones justificadas de columnas crudas no listadas literalmente:
  # constantes tras filtros F2/F3 (RESFIN, CODIGO) y columnas fuente armonizadas
  # en UPM (CONGLOMERADO, NSEGM), ID_UA (NSELUA, ID_PROD) y PESO_FILA (FACTOR, FACTOR_PRODUCTOR)
  excepciones <- c(
    "RESFIN", "CODIGO",
    "CONGLOMERADO", "NSEGM", "NSELUA", "ID_PROD", "FACTOR", "FACTOR_PRODUCTOR"
  )
  esperadas_lit <- c(setdiff(cols_79, excepciones), "UPM", "ID_UA", "PESO_FILA")
  testthat::expect_length(setdiff(esperadas_lit, tokens_ord), 0L)
  testthat::expect_length(setdiff(tokens_ord, esperadas_lit), 0L)
})

testthat::test_that("D3d: abrir_duckdb autoriza exactamente un escritor por archivo DuckDB", {
  tmp_dir <- withr::local_tempdir()
  cfg <- leer_config()
  db_raw <- file.path(tmp_dir, "ena_v2.duckdb")
  db_arm <- file.path(tmp_dir, "ena_armonizado.duckdb")

  # Rechaza escritor cruzado o no autorizado
  testthat::expect_error(
    abrir_duckdb(ruta_db = db_raw, read_only = FALSE, cfg = cfg, origen = "11_armonizar"),
    "10_ingesta"
  )
  testthat::expect_error(
    abrir_duckdb(ruta_db = db_arm, read_only = FALSE, cfg = cfg, origen = "10_ingesta"),
    "11_armonizar"
  )
  testthat::expect_error(
    abrir_duckdb(ruta_db = db_arm, read_only = FALSE, cfg = cfg, origen = "30_eda"),
    "11_armonizar"
  )

  # Permite unicamente el escritor autorizado de cada archivo
  c_raw <- abrir_duckdb(ruta_db = db_raw, read_only = FALSE, cfg = cfg, origen = "10_ingesta")
  on.exit(cerrar_duckdb(c_raw), add = TRUE)
  c_arm <- abrir_duckdb(ruta_db = db_arm, read_only = FALSE, cfg = cfg, origen = "11_armonizar")
  on.exit(cerrar_duckdb(c_arm), add = TRUE)
  testthat::expect_true(DBI::dbIsValid(c_raw))
  testthat::expect_true(DBI::dbIsValid(c_arm))
})
