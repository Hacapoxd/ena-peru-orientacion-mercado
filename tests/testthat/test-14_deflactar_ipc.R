# Pruebas unitarias Paso 4.6 (R/14_deflactar_ipc.R y config/ipc_peru_2015_2025.csv)
# Referencias: DEC v1.2.2 (§4.2-#27, §7, §10-P1)
source(here::here("R", "utils_io.R"))
source(here::here("R", "14_deflactar_ipc.R"))

testthat::test_that("leer_ipc valida config/ipc_peru_2015_2025.csv oficial y rechaza errores", {
  cfg <- leer_config()
  anios_est <- as.integer(unlist(cfg$anios$estudio))
  ipc <- leer_ipc(ruta = cfg$rutas$ipc_csv, anios_req = anios_est)

  testthat::expect_equal(nrow(ipc), 11L)
  testthat::expect_identical(ipc$ANIO, 2015L:2025L)
  testthat::expect_true(all(ipc$n_meses == 12L))
  testthat::expect_equal(ipc$ipc_diciembre[ipc$ANIO == 2021L], 100.0, tolerance = 1e-9)
  testthat::expect_equal(ipc$deflactor_base_dic2021, ipc$ipc_promedio_anual / 100, tolerance = 1e-6)
  testthat::expect_true(all(anios_est %in% ipc$ANIO))

  # Rechaza año faltante, n_meses != 12 o inconsistencia de deflactor
  tmp_dir <- withr::local_tempdir()
  ipc_mal_mes <- ipc
  ipc_mal_mes$n_meses[1L] <- 11L
  f_mes <- file.path(tmp_dir, "ipc_mes.csv")
  utils::write.csv(ipc_mal_mes, f_mes, row.names = FALSE)
  testthat::expect_error(leer_ipc(ruta = f_mes))

  ipc_mal_def <- ipc
  ipc_mal_def$deflactor_base_dic2021[1L] <- 9.99
  f_def <- file.path(tmp_dir, "ipc_def.csv")
  utils::write.csv(ipc_mal_def, f_def, row.names = FALSE)
  testthat::expect_error(leer_ipc(ruta = f_def))

  testthat::expect_error(leer_ipc(ruta = cfg$rutas$ipc_csv, anios_req = c(2015L, 2030L)))
})

testthat::test_that("deflactar_p1001a_parquet y resumen Train-only (anti-fuga DEC §7)", {
  tmp_dir <- withr::local_tempdir()
  cfg_tmp <- list(duckdb = list(memory_limit = "512MB", threads = 1L))

  df_in <- tibble::tibble(
    ID_FILA_CULTIVO = 1:5,
    ANIO = c(2015L, 2021L, 2025L, 2022L, 2023L),
    ORIENTACION_MERCADO = c(1L, 0L, 1L, 1L, 0L),
    P1001A_TOTAL = c(800, 1000, 1200, 0, NA_real_),
    P104_SUP_ha = c(1.5, 2.0, 3.5, 4.0, 5.0)
  )
  pq_in <- escribir_parquet_duckdb(df_in, file.path(tmp_dir, "in.parquet"), cfg = cfg_tmp)
  pq_out <- file.path(tmp_dir, "out.parquet")
  csv_res <- file.path(tmp_dir, "resumen.csv")

  res <- deflactar_p1001a_parquet(
    ruta_parquet = pq_in,
    ruta_ipc = "config/ipc_peru_2015_2025.csv",
    ruta_salida = pq_out,
    cfg = cfg_tmp
  )
  testthat::expect_equal(res$n_filas, 5L)
  df_out <- leer_parquet_duckdb(pq_out, cfg = cfg_tmp)
  ipc <- leer_ipc()

  # Contrato de esquema, filas y columnas intactas (incluido objetivo)
  testthat::expect_identical(names(df_out), names(df_in))
  testthat::expect_equal(nrow(df_out), nrow(df_in))
  cols_intactas <- setdiff(names(df_in), "P1001A_TOTAL")
  testthat::expect_equal(df_out[, cols_intactas], df_in[, cols_intactas])

  # Exactitud matemática de la deflactación (incl. 2025 en parquet, 0 y NA)
  defs <- ipc$deflactor_base_dic2021[match(df_in$ANIO, ipc$ANIO)]
  esperado <- df_in$P1001A_TOTAL / defs
  testthat::expect_equal(df_out$P1001A_TOTAL[1:4], esperado[1:4], tolerance = 1e-9)
  testthat::expect_equal(df_out$P1001A_TOTAL[4L], 0)
  testthat::expect_true(is.na(df_out$P1001A_TOTAL[5L]))

  # Exportación autónoma del resumen: ANTI-FUGA (solo ANIO <= 2023; excluye 2025)
  ruta_csv <- exportar_resumen_deflacion(pq_in, pq_out, ruta_out = csv_res, cfg = cfg_tmp)
  testthat::expect_true(file.exists(ruta_csv))
  res_df <- utils::read.csv(ruta_csv, stringsAsFactors = FALSE)
  testthat::expect_identical(as.integer(res_df$ANIO), c(2015L, 2021L, 2022L, 2023L))
  testthat::expect_true(all(res_df$ANIO <= 2023L))

  # Rechaza sobrescribir el mismo archivo de entrada
  testthat::expect_error(
    deflactar_p1001a_parquet(pq_in, ruta_salida = pq_in, cfg = cfg_tmp)
  )

  # Rechaza año en parquet ausente en tabla IPC
  df_bad <- tibble::tibble(ID_FILA_CULTIVO = 1L, ANIO = 2010L, P1001A_TOTAL = 100)
  pq_bad <- escribir_parquet_duckdb(df_bad, file.path(tmp_dir, "bad.parquet"), cfg = cfg_tmp)
  testthat::expect_error(
    deflactar_p1001a_parquet(pq_bad, ruta_salida = file.path(tmp_dir, "o.parquet"), cfg = cfg_tmp)
  )
})
