# Pruebas unitarias de R/11_armonizar.R y sql/01-04 (datos sintéticos en tempdir)
# Cubre explícitamente: CORR-04, CORR-05, CORR-07, CORR-08, CORR-10 y R8/R4/R7
source(here::here("R", "utils_io.R"))
source(here::here("R", "utils_validacion.R"))
source(here::here("R", "utils_armonizacion.R"))
source(here::here("R", "11_armonizar.R"))

testthat::test_that("CORR-04: 2015 usa P104 puro sin P1202; 2018 usa P1202 en P104 y P217", {
  tmp_dir <- withr::local_tempdir()
  f15_cult <- fila_base_ena(
    ANIO = 2015L, P104_SUP_ha = NA_character_,
    P104_SUP_1 = "4000", P104_SUP_2 = "000", P104_EQUIV_1 = "0", P104_EQUIV_2 = "0001",
    P217_SUP_ha = NA_character_, P217_SUP_1 = "2000", P217_SUP_2 = "000"
  )
  f15_1202 <- fila_base_ena(
    ANIO = 2015L, P104_SUP_ha = NA_character_, P204_TIPO = NA_character_,
    P1102 = NA_character_, P234_COD = NA_character_,
    P1202_ENT = "50", P1202_DEC = "000", P1202_EQUIV_1 = "1", P1202_EQUIV_2 = "0000"
  )
  f18 <- fila_base_ena(
    ANIO = 2018L, P101 = NA_character_, P103 = NA_character_, P1201 = "4",
    P104_SUP_ha = NA_character_, P1202_ENT = "3", P1202_DEC = "500",
    P1202_EQUIV_1 = "1", P1202_EQUIV_2 = "0000",
    P217_SUP_ha = NA_character_, P217_SUP_1 = "1", P217_SUP_2 = "250"
  )
  db <- crear_db_sintetica(rbind(f15_cult, f15_1202, f18), tmp_dir)
  out <- correr_vistas_en_db(db)

  ua15 <- out$ua[out$ua$ANIO == 2015L, ]
  ua18 <- out$ua[out$ua$ANIO == 2018L, ]
  c15 <- out$cult[out$cult$ANIO == 2015L, ]
  c18 <- out$cult[out$cult$ANIO == 2018L, ]

  testthat::expect_equal(ua15$P104_SUP_ha, 0.4, tolerance = 1e-9)
  testthat::expect_equal(c15$P217_SUP_ha, 0.2, tolerance = 1e-9)
  testthat::expect_equal(ua18$P104_SUP_ha, 3.5, tolerance = 1e-9)
  testthat::expect_equal(ua18$NUM_PARCELAS, 4L)
  testthat::expect_equal(c18$P217_SUP_ha, 1.25, tolerance = 1e-9)
  testthat::expect_equal(out$corr$corr04_2015$filas_p104_distorsionadas, 1)
  testthat::expect_equal(out$corr$corr04_2015$filas_p217_distorsionadas, 1)
})

testthat::test_that("CORR-05: P111_1 agrega MAX de P110_1/P111_1 e ignora P1215A_1", {
  tmp_dir <- withr::local_tempdir()
  f1 <- fila_base_ena(ANIO = 2019L, UA = "1", P110_1 = "0")
  f2 <- fila_base_ena(ANIO = 2019L, UA = "1", P110_1 = "0", P204_TIPO = NA_character_,
                      P1102 = NA_character_, P234_COD = NA_character_)
  f3 <- fila_base_ena(ANIO = 2019L, UA = "2", P110_1 = "0")
  f4 <- fila_base_ena(ANIO = 2019L, UA = "2", P110_1 = "1", P204_TIPO = NA_character_,
                      P1102 = NA_character_, P234_COD = NA_character_)
  df <- rbind(f1, f2, f3, f4)
  df$P1215A_1 <- c("1", "1", "0", "0")

  db <- crear_db_sintetica(df, tmp_dir)
  out <- correr_vistas_en_db(db)

  testthat::expect_equal(out$ua$P111_1[out$ua$UA == "1"], 0L)
  testthat::expect_equal(out$ua$P111_1[out$ua$UA == "2"], 1L)
  testthat::expect_false(out$corr$corr05_p1215a1_ausente)
})

testthat::test_that("CORR-07: C09 suma P1206 por UA x equiv, excluye USOSTIERRA y >=9000", {
  tmp_dir <- withr::local_tempdir()
  f22_a <- fila_base_ena(ANIO = 2022L, UA = "1", P1202_EQUIV_1 = "0", P1202_EQUIV_2 = "5000")
  f22_b <- fila_base_ena(ANIO = 2022L, UA = "1", P204_TIPO = NA_character_,
                         P1102 = NA_character_, P234_COD = NA_character_,
                         P1206_SUP_1 = "10", P1206_SUP_2 = "000")
  f22_c <- fila_base_ena(ANIO = 2022L, UA = "1", P204_TIPO = NA_character_,
                         P1102 = NA_character_, P234_COD = NA_character_,
                         P1206_SUP_1 = "15", P1206_SUP_2 = "000")
  f22_null <- fila_base_ena(ANIO = 2022L, UA = "2", P1202_EQUIV_1 = "1", P1202_EQUIV_2 = "0000")
  f25_c <- fila_base_ena(
    ANIO = 2025L, CONGLOMERADO = NA_character_, NSELUA = NA_character_,
    NSEGM = "30001", ID_PROD = "01", UA = "1", FACTOR = NA_character_, FACTOR_PRODUCTOR = "12",
    MODULO_ORIGEN = "CAP200AB", P102 = "2", P103 = NA_character_, P110_1 = NA_character_,
    P111_1 = "1", P234_COD = NA_character_
  )
  f25_u1 <- fila_base_ena(
    ANIO = 2025L, CONGLOMERADO = NA_character_, NSELUA = NA_character_,
    NSEGM = "30001", ID_PROD = "01", UA = "1", FACTOR = NA_character_, FACTOR_PRODUCTOR = "12",
    MODULO_ORIGEN = "CAP100A_04", P204_TIPO = NA_character_, P1102 = NA_character_,
    P234_COD = NA_character_, P115_COD = "2108", P117_SUP_ha = "60"
  )
  f25_u2 <- fila_base_ena(
    ANIO = 2025L, CONGLOMERADO = NA_character_, NSELUA = NA_character_,
    NSEGM = "30001", ID_PROD = "01", UA = "1", FACTOR = NA_character_, FACTOR_PRODUCTOR = "12",
    MODULO_ORIGEN = "CAP100A_04", P204_TIPO = NA_character_, P1102 = NA_character_,
    P234_COD = NA_character_, P115_COD = "9005", P117_SUP_ha = "500"
  )
  f25_dup <- fila_base_ena(
    ANIO = 2025L, CONGLOMERADO = NA_character_, NSELUA = NA_character_,
    NSEGM = "30001", ID_PROD = "01", UA = "1", FACTOR = NA_character_, FACTOR_PRODUCTOR = "12",
    MODULO_ORIGEN = "USOSTIERRA", P204_TIPO = NA_character_, P1102 = NA_character_,
    P234_COD = NA_character_, P115_COD = "2108", P117_SUP_ha = "60"
  )

  db <- crear_db_sintetica(rbind(f22_a, f22_b, f22_c, f22_null, f25_c, f25_u1, f25_u2, f25_dup),
                           tmp_dir)
  out <- correr_vistas_en_db(db)

  testthat::expect_equal(
    out$ua$C09[out$ua$ANIO == 2022L & out$ua$UA == "1"], 12.5, tolerance = 1e-9
  )
  testthat::expect_true(is.na(out$ua$C09[out$ua$ANIO == 2022L & out$ua$UA == "2"]))
  testthat::expect_equal(out$ua$C09[out$ua$ANIO == 2025L], 60.0, tolerance = 1e-9)
})

testthat::test_that("CORR-08: 2023-2025 suma P146 a P104 y P145 a P102 (nunca P103)", {
  tmp_dir <- withr::local_tempdir()
  f24 <- fila_base_ena(
    ANIO = 2024L, CONGLOMERADO = NA_character_, NSELUA = NA_character_,
    NSEGM = "40001", ID_PROD = "05", UA = "5", FACTOR = NA_character_, FACTOR_PRODUCTOR = "8.2",
    P102 = "3", P103 = "1", P104_SUP_ha = "4.25", P144 = "1", P145 = "2", P146_SUP_ha = "1.75",
    P110_1 = NA_character_, P111_1 = "1"
  )
  db <- crear_db_sintetica(f24, tmp_dir)
  out <- correr_vistas_en_db(db)

  testthat::expect_equal(out$ua$P104_SUP_ha, 6.0, tolerance = 1e-9)
  testthat::expect_equal(out$ua$NUM_PARCELAS, 5L)
})

testthat::test_that("CORR-10 y R8: normaliza UA sin ceros y filtra RESFIN=1/CODIGO=1 antes", {
  tmp_dir <- withr::local_tempdir()
  f_cult <- fila_base_ena(ANIO = 2021L, UA = "0007", P101 = NA_character_,
                          P901 = NA_character_, P905 = NA_character_,
                          P104_SUP_ha = NA_character_, P701 = NA_character_,
                          P1106 = NA_character_)
  f_ua <- fila_base_ena(ANIO = 2021L, UA = "7", P204_TIPO = NA_character_,
                        P1102 = NA_character_, P234_COD = NA_character_,
                        P101 = NA_character_, P901 = NA_character_, P905 = NA_character_,
                        P104_SUP_ha = "2.5", P701 = "1")
  f_bad <- fila_base_ena(ANIO = 2021L, UA = "0007", RESFIN = "2", P204_TIPO = NA_character_,
                         P1102 = NA_character_, P234_COD = NA_character_,
                         P104_SUP_ha = "999.0", P701 = "2")
  f_emp <- fila_base_ena(ANIO = 2021L, UA = "0007", CODIGO = "2", P204_TIPO = NA_character_,
                         P1102 = NA_character_, P234_COD = NA_character_,
                         P104_SUP_ha = "888.0", P701 = "2")

  db <- crear_db_sintetica(rbind(f_cult, f_ua, f_bad, f_emp), tmp_dir)
  out <- correr_vistas_en_db(db)

  testthat::expect_equal(nrow(out$ua), 1L)
  testthat::expect_equal(out$ua$UA, "7")
  testthat::expect_equal(out$ua$P104_SUP_ha, 2.5, tolerance = 1e-9)
  testthat::expect_equal(out$ua$P701, 1L)
  testthat::expect_true(is.na(out$ua$P901))
  testthat::expect_true(is.na(out$ua$P101))
})

testthat::test_that("R4 y R7: sql/04 no anula 10xP104 en 2018, conserva dup., <0.0001 y P101", {
  tmp_dir <- withr::local_tempdir()
  f18_big <- fila_base_ena(
    ANIO = 2018L, P101 = NA_character_, P103 = NA_character_, P1201 = "1",
    P104_SUP_ha = NA_character_, P1202_ENT = "0", P1202_DEC = "100",
    P1202_EQUIV_1 = "1", P1202_EQUIV_2 = "0000",
    P217_SUP_ha = NA_character_, P217_SUP_1 = "1000", P217_SUP_2 = "000"
  )
  f18_tiny <- fila_base_ena(
    ANIO = 2018L, P101 = NA_character_, P103 = NA_character_, P1201 = "1",
    P1102 = NA_character_, P234_COD = NA_character_,
    P104_SUP_ha = NA_character_, P1202_ENT = "0", P1202_DEC = "100",
    P1202_EQUIV_1 = "1", P1202_EQUIV_2 = "0000",
    P217_SUP_ha = NA_character_, P217_SUP_1 = "0", P217_SUP_2 = "000"
  )
  f22_1 <- fila_base_ena(ANIO = 2022L, P101 = "95", P104_SUP_ha = "0.03", P217_SUP_ha = "1.0")
  f22_2 <- fila_base_ena(ANIO = 2022L, P101 = "95", P104_SUP_ha = "0.03", P217_SUP_ha = "1.0",
                         P1102 = NA_character_)

  db <- crear_db_sintetica(rbind(f18_big, f18_tiny, f22_1, f22_2), tmp_dir)
  out <- correr_vistas_en_db(db)

  c18 <- out$cult[out$cult$ANIO == 2018L, ]
  c22 <- out$cult[out$cult$ANIO == 2022L, ]

  testthat::expect_equal(nrow(out$cult), 4L)
  testthat::expect_false("flag_p217_corr12" %in% names(c18))
  testthat::expect_equal(sum(!is.na(c18$P217_SUP_ha)), 1L)
  testthat::expect_equal(c18$P217_SUP_ha[!is.na(c18$P217_SUP_ha)], 1000, tolerance = 1e-9)
  testthat::expect_equal(sum(c18$flag_p217_lt_00001), 1L)
  testthat::expect_equal(nrow(c22), 2L)
  testthat::expect_equal(c22$P217_SUP_ha, c(1.0, 1.0), tolerance = 1e-9)
  testthat::expect_true(is.na(out$ua$P101[out$ua$ANIO == 2022L]))
})
