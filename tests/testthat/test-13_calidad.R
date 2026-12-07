# Pruebas unitarias Paso 4.5 (R/13_calidad_produccion.R) con datos sintéticos
# Cubre (a)-(h): R-A, R-B (20x, 19.99x, tope 1e6), n<50, anti-fuga 2024, contrato, idempotencia
source(here::here("R", "utils_io.R"))
source(here::here("R", "13_calidad_produccion.R"))

mk_parquet_sintetico_13 <- function(df, tmp_dir, nombre = "in.parquet") {
  cfg <- list(duckdb = list(memory_limit = "512MB", threads = 1L))
  escribir_parquet_duckdb(df, file.path(tmp_dir, nombre), cfg = cfg)
}

mk_filas_13 <- function(n, anio = 2022L, cod = "2108", nom = "MAIZ", p104 = 10,
                        p217 = 1, prod = 1000, id_ini = 1L) {
  tibble::tibble(
    ID_FILA_CULTIVO = seq.int(id_ini, length.out = n),
    ANIO = rep(as.integer(anio), n),
    P204_COD = rep(as.character(cod), n),
    P204_NOM = rep(as.character(nom), n),
    P104_SUP_ha = rep(as.numeric(p104), n),
    P217_SUP_ha = rep(as.numeric(p217), n),
    PRODUCCION_KG = rep(as.numeric(prod), n),
    PESO = rep(12.5, n),
    COL_EXTRA = seq_len(n)
  )
}

testthat::test_that("F2.5(a,b,f,g): R-A (=10x/>10x), R-B (20x/19.99x), contrato e idemp.", {
  tmp_dir <- withr::local_tempdir()
  cal <- leer_calidad()
  cfg <- list(duckdb = list(memory_limit = "512MB", threads = 1L))

  # 55 filas de cultivo 2108 en 2022 con mediana = 1000 kg/ha
  base_55 <- mk_filas_13(55L, anio = 2022L, cod = "2108", p104 = 10, p217 = 1, prod = 1000,
                         id_ini = 1L)
  # Casos limite R-A y R-B
  f_ra_eq <- mk_filas_13(1L, anio = 2022L, cod = "2108", p104 = 1, p217 = 10, prod = 10000,
                         id_ini = 101L)
  f_ra_gt <- mk_filas_13(1L, anio = 2022L, cod = "2108", p104 = 1, p217 = 10.001, prod = 10001,
                         id_ini = 102L)
  f_rb_20 <- mk_filas_13(1L, anio = 2022L, cod = "2108", p104 = 10, p217 = 1, prod = 20000,
                         id_ini = 103L)
  f_rb_19 <- mk_filas_13(1L, anio = 2022L, cod = "2108", p104 = 10, p217 = 1, prod = 19990,
                         id_ini = 104L)
  df_in <- rbind(base_55, f_ra_eq, f_ra_gt, f_rb_20, f_rb_19)
  pq_in <- mk_parquet_sintetico_13(df_in, tmp_dir, "in1.parquet")

  med <- calcular_medianas_rendimiento(pq_in, cal, cfg = cfg)
  testthat::expect_equal(nrow(med), 1L)
  testthat::expect_equal(med$mediana, 1000, tolerance = 1e-9)

  pq_out1 <- file.path(tmp_dir, "out1.parquet")
  res1 <- aplicar_reglas_calidad(pq_in, med, cal, ruta_salida = pq_out1, cfg = cfg)
  df1 <- leer_parquet_duckdb(pq_out1, cfg = cfg)

  # (f) Mismo numero de filas, columnas, orden y ninguna otra columna cambia
  testthat::expect_identical(names(df1), names(df_in))
  testthat::expect_equal(nrow(df1), nrow(df_in))
  cols_intactas <- setdiff(names(df_in), c("P217_SUP_ha", "PRODUCCION_KG"))
  testthat::expect_equal(df1[, cols_intactas], df_in[order(df_in$ID_FILA_CULTIVO), cols_intactas])

  # (a) R-A: 10x se conserva, >10x pasa a NA
  testthat::expect_equal(df1$P217_SUP_ha[df1$ID_FILA_CULTIVO == 101L], 10)
  testthat::expect_true(is.na(df1$P217_SUP_ha[df1$ID_FILA_CULTIVO == 102L]))
  # (b) R-B: 20x pasa a NA, 19.99x se conserva
  testthat::expect_true(is.na(df1$PRODUCCION_KG[df1$ID_FILA_CULTIVO == 103L]))
  testthat::expect_equal(df1$PRODUCCION_KG[df1$ID_FILA_CULTIVO == 104L], 19990)
  testthat::expect_equal(res1$conteos$n_ra_p217, 1L)
  testthat::expect_equal(res1$conteos$n_rb_20x, 1L)

  # (g) Idempotencia: aplicar dos veces = aplicar una vez
  pq_out2 <- file.path(tmp_dir, "out2.parquet")
  res2 <- aplicar_reglas_calidad(pq_out1, med, cal, ruta_salida = pq_out2, cfg = cfg)
  df2 <- leer_parquet_duckdb(pq_out2, cfg = cfg)
  testthat::expect_equal(df2, df1)
  testthat::expect_equal(res2$conteos$n_ra_p217, 0L)
  testthat::expect_equal(res2$conteos$n_rb_total, 0L)
})

testthat::test_that("F2.5(c,d,e,h): cultivo n<50 (solo tope), anti-fuga 2024 y orden R-A -> R-B", {
  tmp_dir <- withr::local_tempdir()
  cal <- leer_calidad()
  cfg <- list(duckdb = list(memory_limit = "512MB", threads = 1L))

  # Cultivo 2108 (n>=50 en <=2023) con mediana = 1000
  c_big <- mk_filas_13(52L, anio = 2021L, cod = "2108", p104 = 10, p217 = 1, prod = 1000,
                       id_ini = 1L)
  # (e) 60 filas 2024 con rend 50000 (no altera mediana <=2023; se anulan en R-B)
  c_2024 <- mk_filas_13(60L, anio = 2024L, cod = "2108", p104 = 10, p217 = 1, prod = 50000,
                        id_ini = 100L)
  # (c, d) Cultivo 9999 con solo 10 filas (<50): sin mediana, solo tope absoluto 1e6
  c_raro <- mk_filas_13(8L, anio = 2022L, cod = "9999", nom = "RARO", p104 = 10, p217 = 1,
                        prod = 1000, id_ini = 200L)
  c_raro_25x <- mk_filas_13(1L, anio = 2022L, cod = "9999", nom = "RARO", p104 = 10, p217 = 1,
                            prod = 25000, id_ini = 210L)
  c_raro_tope <- mk_filas_13(1L, anio = 2022L, cod = "9999", nom = "RARO", p104 = 10, p217 = 0.01,
                             prod = 20000, id_ini = 211L)
  # (h) Fila donde R-A anula P217 (P217=20 > 10*1) y cuyo rend original era 25000 (>20x):
  # al anularse P217 primero en R-A, R-B NO debe anular PRODUCCION_KG
  c_ra_primero <- mk_filas_13(1L, anio = 2022L, cod = "2108", p104 = 1, p217 = 20, prod = 500000,
                              id_ini = 300L)

  df_in <- rbind(c_big, c_2024, c_raro, c_raro_25x, c_raro_tope, c_ra_primero)
  pq_in <- mk_parquet_sintetico_13(df_in, tmp_dir, "in2.parquet")

  med_csv <- file.path(tmp_dir, "med.csv")
  med <- calcular_medianas_rendimiento(pq_in, cal, cfg = cfg, ruta_csv = med_csv)
  # (d) 9999 no entra a medianas (<50); (e) 2024 no altera la mediana de 2108 (sigue 1000)
  testthat::expect_equal(med$P204_COD, "2108")
  testthat::expect_equal(med$n, 52L)
  testthat::expect_equal(med$mediana, 1000, tolerance = 1e-9)

  pq_out <- file.path(tmp_dir, "out_mix.parquet")
  res <- aplicar_reglas_calidad(pq_in, med_csv, cal, ruta_salida = pq_out, cfg = cfg)
  df_out <- leer_parquet_duckdb(pq_out, cfg = cfg)

  # (c, d) En cultivo sin mediana: 25x (25,000 <= 1e6) queda; 2,000,000 (>1e6) pasa a NA
  testthat::expect_equal(df_out$PRODUCCION_KG[df_out$ID_FILA_CULTIVO == 210L], 25000)
  testthat::expect_true(is.na(df_out$PRODUCCION_KG[df_out$ID_FILA_CULTIVO == 211L]))
  # (e) Las 60 filas extremas de 2024 se anulan con la mediana de 2015-2023
  testthat::expect_true(all(is.na(df_out$PRODUCCION_KG[df_out$ANIO == 2024L])))
  testthat::expect_equal(res$conteos$n_rb_20x[res$conteos$ANIO == 2024L], 60L)
  # (h) Fila 300: P217 anulada por R-A, PRODUCCION_KG conservada intacta por R-B
  testthat::expect_true(is.na(df_out$P217_SUP_ha[df_out$ID_FILA_CULTIVO == 300L]))
  testthat::expect_equal(df_out$PRODUCCION_KG[df_out$ID_FILA_CULTIVO == 300L], 500000)
})

testthat::test_that("Anti-fuga (DEC v1.2.1 §4.2-#26): leer_calidad rechaza 2024 y acepta 2023", {
  tmp_dir <- withr::local_tempdir()
  escribir_cal <- function(anio_max, nombre) {
    ruta <- file.path(tmp_dir, nombre)
    txt <- c(
      "reglas:",
      "  k_p217_p104: 10",
      "  k_mediana: 20",
      "  tope_rend_kg_ha: 1000000",
      "  n_min_cultivo: 50",
      sprintf("  anio_max_referencia: %d", as.integer(anio_max)),
      "rutas:",
      '  parquet_entrada: "data/processed/ena_dataset_modelo.parquet"',
      '  parquet_salida: "data/processed/ena_dataset_modelo_final.parquet"',
      '  medianas_csv: "results/13_calidad/tablas/medianas_rendimiento_cultivo.csv"',
      '  conteos_csv: "results/13_calidad/tablas/conteos_reglas_por_anio.csv"'
    )
    writeLines(txt, ruta)
    ruta
  }
  ruta_2024 <- escribir_cal(2024L, "cal_2024.yml")
  ruta_2023 <- escribir_cal(2023L, "cal_2023.yml")

  testthat::expect_error(leer_calidad(ruta = ruta_2024))
  cal_ok <- leer_calidad(ruta = ruta_2023)
  testthat::expect_equal(cal_ok$reglas$anio_max_referencia, 2023L)
})

testthat::test_that("CORR-12 (DEC v1.2.1): R-A anula P217 > 10 x P104 en todos los anios (2018)", {
  tmp_dir <- withr::local_tempdir()
  cal <- leer_calidad()
  cfg <- list(duckdb = list(memory_limit = "512MB", threads = 1L))

  f18_gt <- mk_filas_13(1L, anio = 2018L, p104 = 0.1, p217 = 2.0, prod = 500, id_ini = 1L)
  f18_ok <- mk_filas_13(1L, anio = 2018L, p104 = 1.0, p217 = 10.0, prod = 500, id_ini = 2L)
  f22_gt <- mk_filas_13(1L, anio = 2022L, p104 = 0.5, p217 = 6.0, prod = 500, id_ini = 3L)
  f24_gt <- mk_filas_13(1L, anio = 2024L, p104 = 0.2, p217 = 3.0, prod = 500, id_ini = 4L)
  df_in <- rbind(f18_gt, f18_ok, f22_gt, f24_gt)
  pq_in <- mk_parquet_sintetico_13(df_in, tmp_dir, "in_corr12.parquet")

  med_vacia <- tibble::tibble(P204_COD = character(0), mediana = numeric(0))
  pq_out <- file.path(tmp_dir, "out_corr12.parquet")
  res <- aplicar_reglas_calidad(pq_in, med_vacia, cal, ruta_salida = pq_out, cfg = cfg)
  df_out <- leer_parquet_duckdb(pq_out, cfg = cfg)

  testthat::expect_true(is.na(df_out$P217_SUP_ha[df_out$ID_FILA_CULTIVO == 1L]))
  testthat::expect_equal(df_out$P217_SUP_ha[df_out$ID_FILA_CULTIVO == 2L], 10.0)
  testthat::expect_true(is.na(df_out$P217_SUP_ha[df_out$ID_FILA_CULTIVO == 3L]))
  testthat::expect_true(is.na(df_out$P217_SUP_ha[df_out$ID_FILA_CULTIVO == 4L]))
  testthat::expect_equal(res$conteos$n_ra_p217[res$conteos$ANIO == 2018L], 1L)
  testthat::expect_equal(res$conteos$n_ra_p217[res$conteos$ANIO == 2022L], 1L)
  testthat::expect_equal(res$conteos$n_ra_p217[res$conteos$ANIO == 2024L], 1L)
})
