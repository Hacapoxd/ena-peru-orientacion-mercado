# Pruebas unitarias de R/10_ingesta.R (datos sintéticos en tempdir; nunca CSV reales)
source(here::here("R", "utils_io.R"))
source(here::here("R", "utils_validacion.R"))
source(here::here("R", "10_ingesta.R"))

crear_entorno_sintetico <- function(tmp_dir, omitir_col_1424 = NULL) {
  spec_yaml <- file.path(tmp_dir, "columnas_ingesta.yml")
  yaml::write_yaml(
    list(
      columnas = list(
        list(nombre = "ANIO", ausente_en = "", decision = "DEC §2.1-F1"),
        list(nombre = "CCDD", ausente_en = "", decision = "DEC §4.1-#24"),
        list(nombre = "UA", ausente_en = "", decision = "DEC §8-CORR-10"),
        list(nombre = "P104_SUP_1", ausente_en = "2025", decision = "DEC §8-CORR-04"),
        list(nombre = "P1202_ENT", ausente_en = "2025", decision = "DEC §8-CORR-04"),
        list(nombre = "MODULO_ORIGEN", ausente_en = "2014_2024", decision = "DEC §8-CORR-09"),
        list(nombre = "P204_NOM", ausente_en = "", decision = "DEC §10-P2")
      )
    ),
    spec_yaml
  )

  # CSV 2014-2024 plano con: 2014 (excluido), comilla con coma, espacios vacíos, UA con ceros
  csv_1424 <- file.path(tmp_dir, "ena_1424.csv")
  cols_1424 <- c("ANIO", "CCDD", "UA", "P104_SUP_1", "P1202_ENT", "P204_NOM")
  filas_1424 <- list(
    c("2014", "01", "0001", "10", "", "\"10206,\""),
    c("2015", "01", "0001", "5", "", "\"10206,\""),
    c("2018", "15", "000", "", "8", "   "),
    c("2021", "21", "12", " ", " ", "PAPA"),
    c("2023", "08", "", "", "", "MAIZ")
  )
  if (!is.null(omitir_col_1424)) {
    keep <- cols_1424 != omitir_col_1424
    cols_1424 <- cols_1424[keep]
    filas_1424 <- lapply(filas_1424, function(r) r[keep])
  }
  lineas_1424 <- c(
    paste(cols_1424, collapse = ","),
    vapply(filas_1424, function(r) paste(r, collapse = ","), character(1L))
  )
  writeLines(lineas_1424, csv_1424, useBytes = TRUE)

  # CSV 2025 comprimido en GZIP con extensión .csv (como el archivo real, DEC §1)
  csv_2025 <- file.path(tmp_dir, "ena_2025.csv")
  lineas_2025 <- c(
    "ANIO,CCDD,UA,MODULO_ORIGEN,P204_NOM",
    "2025,21,0007,CAP200AB,\"ALFALFA, VERDE\"",
    "2025,15,  ,CAP200A, "
  )
  con_gz <- gzfile(csv_2025, open = "wt")
  writeLines(lineas_2025, con_gz)
  close(con_gz)

  cfg_tmp <- list(
    duckdb = list(memory_limit = "512MB", threads = 1L, escritor_autorizado = "10_ingesta"),
    anios = list(estudio = c(2015L:2019L, 2021L:2025L))
  )

  list(
    cfg = cfg_tmp,
    spec_yaml = spec_yaml,
    rutas_csv = c("2014_2024" = csv_1424, "2025" = csv_2025),
    ruta_db = file.path(tmp_dir, "ena_v2_test.duckdb")
  )
}

testthat::test_that("ingesta lee comillas con coma, gzip .csv, NA, UA, sin 2014 ni COALESCE", {
  tmp_dir <- withr::local_tempdir()
  env <- crear_entorno_sintetico(tmp_dir)

  testthat::expect_false(es_archivo_gzip(env$rutas_csv[["2014_2024"]]))
  testthat::expect_true(es_archivo_gzip(env$rutas_csv[["2025"]]))

  res <- ejecutar_ingesta(
    cfg = env$cfg,
    ruta_cols = env$spec_yaml,
    ruta_db = env$ruta_db,
    rutas_csv = env$rutas_csv,
    raiz = tmp_dir
  )

  # 6. Se excluye 2014: 4 filas de 2015-2023 + 2 filas de 2025 = 6 filas
  testthat::expect_equal(res$n_filas, 6)
  testthat::expect_equal(res$n_columnas, 7L)

  con <- abrir_duckdb(ruta_db = env$ruta_db, read_only = TRUE, cfg = env$cfg, raiz = tmp_dir)
  on.exit(cerrar_duckdb(con), add = TRUE)
  df <- tibble::as_tibble(DBI::dbGetQuery(con, "SELECT * FROM ena_raw ORDER BY ANIO, CCDD"))

  # 1. Campo entrecomillado con coma ("10206," y "ALFALFA, VERDE") intacto sin columnas extra
  testthat::expect_equal(df$P204_NOM[df$ANIO == 2015L], "10206,")
  testthat::expect_equal(df$P204_NOM[df$ANIO == 2025L & df$CCDD == "21"], "ALFALFA, VERDE")

  # 2 y 3. Columnas ausentes rellenadas con NULL según ausente_en
  testthat::expect_true(all(is.na(df$MODULO_ORIGEN[df$ANIO < 2025L])))
  testthat::expect_equal(df$MODULO_ORIGEN[df$ANIO == 2025L & df$CCDD == "21"], "CAP200AB")
  testthat::expect_true(all(is.na(df$P104_SUP_1[df$ANIO == 2025L])))
  testthat::expect_true(all(is.na(df$P1202_ENT[df$ANIO == 2025L])))

  # 4. Cadena vacía y espacios -> NULL
  testthat::expect_true(is.na(df$P204_NOM[df$ANIO == 2018L]))
  testthat::expect_true(is.na(df$P104_SUP_1[df$ANIO == 2021L]))
  testthat::expect_true(is.na(df$P204_NOM[df$ANIO == 2025L & df$CCDD == "15"]))

  # 5. Normalización de UA: '0001'->'1', '12'->'12', '000'->'0', '0007'->'7', vacío->NA
  testthat::expect_equal(df$UA[df$ANIO == 2015L], "1")
  testthat::expect_equal(df$UA[df$ANIO == 2018L], "0")
  testthat::expect_equal(df$UA[df$ANIO == 2021L], "12")
  testthat::expect_true(is.na(df$UA[df$ANIO == 2023L]))
  testthat::expect_equal(df$UA[df$ANIO == 2025L & df$CCDD == "21"], "7")
  testthat::expect_true(is.na(df$UA[df$ANIO == 2025L & df$CCDD == "15"]))

  # 6. Sin COALESCE entre P104_SUP_1 y P1202_ENT (CORR-04) y sin 2014
  testthat::expect_false(2014L %in% df$ANIO)
  testthat::expect_equal(df$P104_SUP_1[df$ANIO == 2015L], "5")
  testthat::expect_true(is.na(df$P1202_ENT[df$ANIO == 2015L]))
  testthat::expect_true(is.na(df$P104_SUP_1[df$ANIO == 2018L]))
  testthat::expect_equal(df$P1202_ENT[df$ANIO == 2018L], "8")
  cerrar_duckdb(con)

  # 7. Idempotencia: volver a correr produce exactamente el mismo conteo
  res2 <- ejecutar_ingesta(
    cfg = env$cfg,
    ruta_cols = env$spec_yaml,
    ruta_db = env$ruta_db,
    rutas_csv = env$rutas_csv,
    raiz = tmp_dir
  )
  testthat::expect_equal(res2$n_filas, res$n_filas)
  testthat::expect_equal(res2$filas_por_anio, res$filas_por_anio)
})

testthat::test_that("columna ausente no declarada en ausente_en lanza error claro", {
  tmp_dir <- withr::local_tempdir()
  env <- crear_entorno_sintetico(tmp_dir, omitir_col_1424 = "P204_NOM")

  testthat::expect_error(
    ejecutar_ingesta(
      cfg = env$cfg,
      ruta_cols = env$spec_yaml,
      ruta_db = env$ruta_db,
      rutas_csv = env$rutas_csv,
      raiz = tmp_dir
    ),
    "P204_NOM"
  )
})

testthat::test_that("config/columnas_ingesta.yml tiene 79 columnas válidas sin excluidas", {
  spec <- leer_columnas_ingesta()
  testthat::expect_equal(nrow(spec), 79L)
  testthat::expect_equal(sum(spec$ausente_en == "2025"), 13L)
  testthat::expect_equal(sum(spec$ausente_en == "2014_2024"), 1L)
  prohibidas <- c("P1215A_1", "P105", "P105_N", "P104_UM", "P1227", "P1202_COD", "P1202_N")
  testthat::expect_length(intersect(spec$nombre, prohibidas), 0L)
})
