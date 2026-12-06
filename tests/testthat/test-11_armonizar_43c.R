# Pruebas unitarias 4.3-C (datos sintéticos en tempdir):
# Cubre: CORR-02, CORR-03, CORR-06, CORR-11, CORR-13, unión CAP200E e ID/C09 deterministas
source(here::here("R", "utils_io.R"))
source(here::here("R", "utils_validacion.R"))
source(here::here("R", "utils_armonizacion.R"))
source(here::here("R", "11_armonizar.R"))

testthat::test_that("CORR-02 y R6: P212 (1-7), P213 (0 secano / 1-8 riego), P208 y P214", {
  tmp_dir <- withr::local_tempdir()
  f_sec <- fila_base_ena(UA = "1", P204_TIPO = "1", P208 = "2", P212 = "1",
                         P213 = NA_character_, P214 = "1")
  f_rie <- fila_base_ena(UA = "2", P204_TIPO = "2", P208 = "4", P212 = "3",
                         P213 = "5", P214 = "2")
  f_per <- fila_base_ena(UA = "3", P204_TIPO = "3", P208 = "1", P212 = "7",
                         P213 = "8", P214 = NA_character_)
  out <- correr_vistas_en_db(crear_db_sintetica(rbind(f_sec, f_rie, f_per), tmp_dir))
  df <- out$full[order(out$full$UA), ]

  testthat::expect_equal(df$P208, c(2L, 4L, 1L))
  testthat::expect_equal(df$P212, c(1L, 3L, 7L))
  testthat::expect_equal(df$P213, c(0L, 5L, 8L))
  # R6: permanente (tipo 2 con P214='2' erroneo y tipo 3 con NULL) queda en 0
  testthat::expect_equal(df$P214, c(1L, 0L, 0L))
})

testthat::test_that("CORR-03: PESO viene de fila CAP200AB (nunca MIN entre modulos) y UPM", {
  tmp_dir <- withr::local_tempdir()
  # 2021: cultivo tiene FACTOR=11.25; fila auxiliar de otro modulo tiene FACTOR=7.36
  f_c21 <- fila_base_ena(ANIO = 2021L, UA = "1", FACTOR = "11.25",
                         P101 = NA_character_, P901 = NA_character_, P905 = NA_character_,
                         P1106 = NA_character_)
  f_aux <- fila_base_ena(ANIO = 2021L, UA = "1", FACTOR = "7.36",
                         P204_TIPO = NA_character_, P1102 = NA_character_,
                         P234_COD = NA_character_, P101 = NA_character_,
                         P901 = NA_character_, P905 = NA_character_, P1106 = NA_character_)
  # 2024: PESO=FACTOR_PRODUCTOR y UPM=NSEGM
  f_c24 <- fila_base_ena(
    ANIO = 2024L, CONGLOMERADO = NA_character_, NSELUA = NA_character_,
    NSEGM = "90123", ID_PROD = "02", UA = "2", FACTOR = NA_character_, FACTOR_PRODUCTOR = "14.5",
    P102 = "2", P103 = NA_character_, P110_1 = NA_character_, P111_1 = "1"
  )
  out <- correr_vistas_en_db(crear_db_sintetica(rbind(f_c21, f_aux, f_c24), tmp_dir))
  df <- out$full[order(out$full$ANIO), ]

  testthat::expect_equal(df$PESO, c(11.25, 14.5), tolerance = 1e-9)
  testthat::expect_equal(df$UPM, c("10001", "90123"))

  # PESO <= 0 debe fallar la validacion dura
  f_bad <- fila_base_ena(UA = "9", FACTOR = "0")
  db_bad <- crear_db_sintetica(f_bad, tmp_dir, "bad_peso.duckdb")
  cfg <- list(duckdb = list(memory_limit = "512MB", threads = 1L),
              llave_ua = c("ANIO", "CCDD", "CCPP", "CCDI", "UPM", "ID_UA", "UA"))
  testthat::expect_error(
    ejecutar_armonizacion_ua(cfg = cfg, ruta_db = db_bad, escribir_db = FALSE,
                             exportar = FALSE, validar = TRUE),
    "peso_mal"
  )
})

testthat::test_that("CORR-06: PRODUCCION_KG sin topes, maneja 1 nulo como 0 y NA si falta EQUIV", {
  tmp_dir <- withr::local_tempdir()
  # EQUIV > 1000 y CANT_1 >= 9,999,999 y CANT_2 >= 999 sin tope
  f_big <- fila_base_ena(UA = "1", P219_CANT_1 = "10000000", P219_CANT_2 = "999",
                         P219_EQUIV_KG = "1500")
  # Solo CANT_1 nulo -> cuenta como 0; (0 + 500/1000) * 10 = 5
  f_c1n <- fila_base_ena(UA = "2", P219_CANT_1 = NA_character_, P219_CANT_2 = "500",
                         P219_EQUIV_KG = "10")
  # Falta EQUIV -> NA
  f_eqn <- fila_base_ena(UA = "3", P219_CANT_1 = "20", P219_CANT_2 = "0",
                         P219_EQUIV_KG = NA_character_)
  # Faltan ambas cantidades -> NA
  f_amb <- fila_base_ena(UA = "4", P219_CANT_1 = NA_character_, P219_CANT_2 = NA_character_,
                         P219_EQUIV_KG = "5")
  out <- correr_vistas_en_db(crear_db_sintetica(rbind(f_big, f_c1n, f_eqn, f_amb), tmp_dir))
  df <- out$full[order(out$full$UA), ]

  testthat::expect_equal(df$PRODUCCION_KG[1L], (10000000 + 0.999) * 1500, tolerance = 1e-6)
  testthat::expect_equal(df$PRODUCCION_KG[2L], 5.0, tolerance = 1e-9)
  testthat::expect_true(is.na(df$PRODUCCION_KG[3L]))
  testthat::expect_true(is.na(df$PRODUCCION_KG[4L]))
})

testthat::test_that("CORR-11 y titular: edad 98-100, codigos 99/9->NA, P101>P1104_A y 1 titular", {
  tmp_dir <- withr::local_tempdir()
  f_99 <- fila_base_ena(ANIO = 2019L, UA = "1", P1102 = "1", P1103 = "2", P1104_A = "99",
                        P1105 = "99", P1106 = "9", P101 = "40")
  # P101=50 > P1104_A=40 -> P101 pasa a NA en cultivo_armonizado; miembro P1102=2 ignorado
  f_40 <- fila_base_ena(ANIO = 2019L, UA = "2", P1102 = "1", P1103 = "1", P1104_A = "40",
                        P1105 = "6", P1106 = "2", P101 = "50")
  f_m2 <- fila_base_ena(ANIO = 2019L, UA = "2", P204_TIPO = NA_character_,
                        P234_COD = NA_character_, P101 = NA_character_,
                        P1102 = "2", P1103 = "2", P1104_A = "12")
  # 2021: P1106 debe ser NA estructural
  f_21 <- fila_base_ena(ANIO = 2021L, UA = "3", P1102 = "1", P1104_A = "100",
                        P1106 = "1", P101 = NA_character_, P901 = NA_character_,
                        P905 = NA_character_)
  out <- correr_vistas_en_db(crear_db_sintetica(rbind(f_99, f_40, f_m2, f_21), tmp_dir))
  df <- out$full[order(out$full$UA), ]

  testthat::expect_equal(df$P1104_A, c(99L, 40L, 100L))
  testthat::expect_equal(df$P1103, c(2L, 1L, 1L))
  testthat::expect_true(is.na(df$P1105[1L]))
  testthat::expect_true(is.na(df$P1106[1L]))
  testthat::expect_equal(df$P1105[2L], 6L)
  testthat::expect_equal(df$P1106[2L], 2L)
  testthat::expect_true(is.na(df$P1106[3L]))
  testthat::expect_equal(df$P101[1L], 40L)
  testthat::expect_true(is.na(df$P101[2L]))

  # Si faltan titulares (0), validar_cultivo_armonizado debe detenerse
  f_notit <- fila_base_ena(UA = "8", P1102 = "2")
  db_nt <- crear_db_sintetica(f_notit, tmp_dir, "no_tit.duckdb")
  cfg <- list(duckdb = list(memory_limit = "512MB", threads = 1L),
              llave_ua = c("ANIO", "CCDD", "CCPP", "CCDI", "UPM", "ID_UA", "UA"))
  testthat::expect_error(
    ejecutar_armonizacion_ua(cfg = cfg, ruta_db = db_nt, escribir_db = FALSE,
                             exportar = FALSE, validar = TRUE),
    "titular"
  )
})

testthat::test_that("CORR-13: ORIENTACION_MERCADO cubre CANT_2 > 0 y conserva NA sin aplicar F5", {
  tmp_dir <- withr::local_tempdir()
  # Venta solo por P220_1_CANT_2 > 0 (caso 2016)
  f_c2 <- fila_base_ena(ANIO = 2016L, UA = "1", P220_1_CANT_1 = "0", P220_1_CANT_2 = "500",
                        P220_1_VAL = "0")
  # Sin venta (todo 0) -> 0
  f_0 <- fila_base_ena(ANIO = 2016L, UA = "2", P220_1_CANT_1 = "0", P220_1_CANT_2 = "0",
                       P220_1_VAL = NA_character_)
  # Las tres nulas -> NA (F5 NO se aplica en 4.3-C)
  f_na <- fila_base_ena(ANIO = 2016L, UA = "3", P220_1_CANT_1 = NA_character_,
                        P220_1_CANT_2 = NA_character_, P220_1_VAL = NA_character_)
  out <- correr_vistas_en_db(crear_db_sintetica(rbind(f_c2, f_0, f_na), tmp_dir))
  df <- out$full[order(out$full$UA), ]

  testthat::expect_equal(nrow(df), 3L)
  testthat::expect_equal(df$ORIENTACION_MERCADO[1L], 1L)
  testthat::expect_equal(df$ORIENTACION_MERCADO[2L], 0L)
  testthat::expect_true(is.na(df$ORIENTACION_MERCADO[3L]))
})

testthat::test_that("Insumos CAP200E: ignora CAP200AB, MIN, NA fuera {1,2} y sin multiplicar", {
  tmp_dir <- withr::local_tempdir()
  # Cultivo 2108 trae P234_COD=9999 en su propia fila (engano 2015-2024); nunca debe usarse
  f_c1 <- fila_base_ena(UA = "1", P204_COD = "2108", P234_COD = "9999",
                        P236 = "2", P238 = "2", P240 = "2")
  # Cultivo 2615 sin pareja en CAP200E -> NA
  f_c2 <- fila_base_ena(UA = "1", P204_COD = "2615", P1102 = NA_character_,
                        P234_COD = NA_character_, P236 = NA_character_,
                        P238 = NA_character_, P240 = NA_character_)
  # CAP200E duplicado para 2108 con conflicto (2 vs 1 -> gana 1) y P240='9' fuera de {1,2} -> NA
  f_e1 <- fila_base_ena(UA = "1", P204_TIPO = NA_character_, P1102 = NA_character_,
                        P234_COD = "2108", P236 = "2", P238 = "1", P240 = "9")
  f_e2 <- fila_base_ena(UA = "1", P204_TIPO = NA_character_, P1102 = NA_character_,
                        P234_COD = "2108", P236 = "1", P238 = "2", P240 = "9")
  out <- correr_vistas_en_db(crear_db_sintetica(rbind(f_c1, f_c2, f_e1, f_e2), tmp_dir))
  df <- out$full[order(out$full$P204_COD), ]

  # No multiplica filas-cultivo (siguen siendo exactamente 2)
  testthat::expect_equal(nrow(df), 2L)
  testthat::expect_equal(df$P236[1L], 1L)
  testthat::expect_equal(df$P238[1L], 1L)
  testthat::expect_true(is.na(df$P240[1L]))
  testthat::expect_true(all(is.na(c(df$P236[2L], df$P238[2L], df$P240[2L]))))
})

testthat::test_that("Reproducibilidad A1/A2: ID_FILA_CULTIVO y C09 DECIMAL invariantes al orden", {
  tmp_dir <- withr::local_tempdir()
  # Incluye 2 filas identicas en las 79 cols + suma decimal delicada (0.1 + 0.2 + 0.3)
  f1 <- fila_base_ena(
    ANIO = 2024L, CONGLOMERADO = NA_character_, NSELUA = NA_character_,
    NSEGM = "50001", ID_PROD = "01", UA = "1", FACTOR = NA_character_, FACTOR_PRODUCTOR = "5",
    P102 = "2", P103 = NA_character_, P110_1 = NA_character_, P111_1 = "1",
    P204_COD = "2108", P115_COD = "2108", P117_SUP_ha = "0.1"
  )
  f2 <- f1
  f2$P1102 <- NA_character_
  f2$P115_COD <- NA_character_
  f2$P117_SUP_ha <- NA_character_
  f3 <- f2
  f4 <- fila_base_ena(
    ANIO = 2024L, CONGLOMERADO = NA_character_, NSELUA = NA_character_,
    NSEGM = "50001", ID_PROD = "01", UA = "1", FACTOR = NA_character_, FACTOR_PRODUCTOR = "5",
    P204_TIPO = NA_character_, P1102 = NA_character_, P234_COD = NA_character_,
    P115_COD = "2108", P117_SUP_ha = "0.2"
  )
  f5 <- fila_base_ena(
    ANIO = 2024L, CONGLOMERADO = NA_character_, NSELUA = NA_character_,
    NSEGM = "50001", ID_PROD = "01", UA = "1", FACTOR = NA_character_, FACTOR_PRODUCTOR = "5",
    P204_TIPO = NA_character_, P1102 = NA_character_, P234_COD = NA_character_,
    P115_COD = "2108", P117_SUP_ha = "0.3"
  )
  df_ord1 <- rbind(f1, f2, f3, f4, f5)
  df_ord2 <- df_ord1[c(5L, 3L, 1L, 4L, 2L), ]

  db1 <- crear_db_sintetica(df_ord1, tmp_dir, "ord1.duckdb")
  db2 <- crear_db_sintetica(df_ord2, tmp_dir, "ord2.duckdb")
  arm1 <- file.path(tmp_dir, "arm1", "ena_armonizado.duckdb")
  arm2 <- file.path(tmp_dir, "arm2", "ena_armonizado.duckdb")
  cfg <- list(
    duckdb = list(
      memory_limit = "512MB", threads = 2L,
      escritor_por_archivo = list(ena_armonizado.duckdb = "11_armonizar")
    ),
    llave_ua = c("ANIO", "CCDD", "CCPP", "CCDI", "UPM", "ID_UA", "UA")
  )
  ejecutar_armonizacion_ua(cfg = cfg, ruta_db = db1, ruta_db_armonizado = arm1,
                           escribir_db = TRUE, exportar = FALSE)
  ejecutar_armonizacion_ua(cfg = cfg, ruta_db = db2, ruta_db_armonizado = arm2,
                           escribir_db = TRUE, exportar = FALSE)

  c1 <- abrir_duckdb(ruta_db = arm1, read_only = TRUE, cfg = cfg)
  on.exit(cerrar_duckdb(c1), add = TRUE)
  c2 <- abrir_duckdb(ruta_db = arm2, read_only = TRUE, cfg = cfg)
  on.exit(cerrar_duckdb(c2), add = TRUE)

  t1 <- DBI::dbGetQuery(c1, "SELECT * FROM cultivo_armonizado ORDER BY ID_FILA_CULTIVO")
  t2 <- DBI::dbGetQuery(c2, "SELECT * FROM cultivo_armonizado ORDER BY ID_FILA_CULTIVO")

  testthat::expect_equal(nrow(t1), 3L)
  testthat::expect_true(isTRUE(all.equal(t1, t2, tolerance = 0)))
  testthat::expect_equal(t1$C09[1L], 0.6, tolerance = 0)
})
