# Pruebas unitarias de R/utils_validacion.R
source(here::here("R", "utils_io.R"))
source(here::here("R", "utils_validacion.R"))

testthat::test_that("validar_rango verifica límites inclusivos, exclusivos y NA", {
  df <- tibble::tibble(
    P1104_A = c(15L, 45L, 100L, NA_integer_),
    PESO = c(0.1, 14.5, 63.0, 2.2)
  )

  # DEC §4.1-#19: edad del titular 15-100
  r_ok <- validar_rango(df, "P1104_A", min = 15, max = 100, permitir_na = TRUE)
  testthat::expect_true(r_ok$ok)
  testthat::expect_equal(r_ok$n_fallos, 0L)

  # Falla si no se permite NA
  r_na <- validar_rango(df, "P1104_A", min = 15, max = 100, permitir_na = FALSE)
  testthat::expect_false(r_na$ok)
  testthat::expect_equal(r_na$n_fallos, 1L)

  # DEC §6: PESO > 0 (límite inferior exclusivo)
  r_peso_ok <- validar_rango(df, "PESO", min = 0, exclusivo_min = TRUE, permitir_na = FALSE)
  testthat::expect_true(r_peso_ok$ok)

  df_mal <- tibble::tibble(P1104_A = c(14L, 50L, 101L))
  r_mal <- validar_rango(df_mal, "P1104_A", min = 15, max = 100)
  testthat::expect_false(r_mal$ok)
  testthat::expect_equal(r_mal$n_fallos, 2L)
  testthat::expect_error(
    validar_rango(df_mal, "P1104_A", min = 15, max = 100, detener = TRUE),
    "Validación fallida"
  )
})

testthat::test_that("validar_valores_permitidos valida conjuntos discretos y códigos inválidos", {
  # DEC §4.1-#5 (P208: 1-4) y DEC §4.1-#24 (CCDD: 01-25)
  df <- tibble::tibble(
    P208 = c(1L, 2L, 3L, 4L, NA_integer_),
    CCDD = c("01", "15", "21", "25", "08")
  )

  r_ok <- validar_valores_permitidos(df, "P208", valores = 1:4, permitir_na = TRUE)
  testthat::expect_true(r_ok$ok)

  r_ccdd <- validar_valores_permitidos(
    df, "CCDD", valores = sprintf("%02d", 1:25), permitir_na = FALSE
  )
  testthat::expect_true(r_ccdd$ok)

  df_inv <- tibble::tibble(P1105 = c(1L, 5L, 99L))
  r_inv <- validar_valores_permitidos(df_inv, "P1105", valores = 1:10)
  testthat::expect_false(r_inv$ok)
  testthat::expect_equal(r_inv$n_fallos, 1L)
  testthat::expect_match(r_inv$detalle, "99")
  testthat::expect_error(
    validar_valores_permitidos(df_inv, "P1105", valores = 1:10, detener = TRUE),
    "Validación fallida"
  )
})

testthat::test_that("validar_na_por_anio respeta NA estructural y detecta imputación indebida", {
  # DEC §4.1-#16 (P901: NA estructural en 2021) y DEC §4.1-#22 (P101: NA en 2018 y 2021)
  df <- tibble::tibble(
    ANIO = c(2018L, 2018L, 2019L, 2019L, 2021L, 2021L, 2022L, 2022L),
    P901 = c(1L, 2L, 1L, NA_integer_, NA_integer_, NA_integer_, 2L, 2L),
    P101 = c(NA_integer_, NA_integer_, 10L, 15L, NA_integer_, NA_integer_, 5L, 8L)
  )

  r_p901 <- validar_na_por_anio(df, "P901", max_pct_na = 0.5, anios_na_estructural = 2021L)
  testthat::expect_true(r_p901$ok)
  testthat::expect_equal(nrow(r_p901$resumen_anual), 4L)

  r_p101 <- validar_na_por_anio(
    df, "P101", max_pct_na = 0.05, anios_na_estructural = c(2018L, 2021L)
  )
  testthat::expect_true(r_p101$ok)

  # Falla si un año normal supera max_pct_na (2019 tiene 50% NA > 10%)
  r_umbral <- validar_na_por_anio(df, "P901", max_pct_na = 0.1, anios_na_estructural = 2021L)
  testthat::expect_false(r_umbral$ok)
  testthat::expect_match(r_umbral$detalle, "2019")

  # Falla si un año de NA estructural fue imputado por error
  df_imp <- df
  df_imp$P901[df_imp$ANIO == 2021L] <- 2L
  r_imp <- validar_na_por_anio(df_imp, "P901", max_pct_na = 0.5, anios_na_estructural = 2021L)
  testthat::expect_false(r_imp$ok)
  testthat::expect_match(r_imp$detalle, "2021")
})

testthat::test_that("validar_llaves_unicas detecta duplicados y NA en llaves compuestas", {
  # DEC §4: llave UA
  llave_ua <- c("ANIO", "CCDD", "CCPP", "CCDI", "UPM", "ID_UA", "UA")
  df_ok <- tibble::tibble(
    ANIO = c(2023L, 2023L),
    CCDD = c("21", "21"),
    CCPP = c("01", "01"),
    CCDI = c("01", "01"),
    UPM = c("1001", "1001"),
    ID_UA = c("10", "11"),
    UA = c("1", "1")
  )
  r_ok <- validar_llaves_unicas(df_ok, llave_ua)
  testthat::expect_true(r_ok$ok)

  df_dup <- rbind(df_ok, df_ok[1L, ])
  r_dup <- validar_llaves_unicas(df_dup, llave_ua)
  testthat::expect_false(r_dup$ok)
  testthat::expect_gt(r_dup$n_fallos, 0L)

  df_na <- df_ok
  df_na$UA[2L] <- NA_character_
  r_na <- validar_llaves_unicas(df_na, llave_ua, permitir_na_llave = FALSE)
  testthat::expect_false(r_na$ok)
  r_na_ok <- validar_llaves_unicas(df_na, llave_ua, permitir_na_llave = TRUE)
  testthat::expect_true(r_na_ok$ok)
})

testthat::test_that("validar_conteo_filas verifica mínimo, máximo y conteo exacto", {
  df <- tibble::tibble(x = 1:5)

  testthat::expect_true(validar_conteo_filas(df, min_filas = 1L, max_filas = 10L)$ok)
  testthat::expect_true(validar_conteo_filas(df, exacto = 5L)$ok)
  testthat::expect_false(validar_conteo_filas(df, min_filas = 6L)$ok)
  testthat::expect_false(validar_conteo_filas(df, max_filas = 4L)$ok)
  testthat::expect_false(validar_conteo_filas(df, exacto = 4L)$ok)
  testthat::expect_error(
    validar_conteo_filas(df, exacto = 4L, detener = TRUE),
    "Validación fallida"
  )
})

testthat::test_that("validar_esquema_variables integra config/variables.yml en ambos escenarios", {
  vars_cfg <- leer_variables()
  df_sim <- tibble::tibble(
    ANIO = c(2018L, 2021L, 2023L),
    P104_SUP_ha = c(2.0, 3.5, 10.0),
    NUM_PARCELAS = c(1L, 2L, 3L),
    P111_1 = c(1L, 0L, 1L),
    P204_TIPO = c(1L, 2L, 3L),
    P208 = c(1L, 2L, 3L),
    P212 = c(1L, 2L, 5L),
    P213 = c(0L, 1L, 4L),
    P214 = c(1L, 0L, 0L),
    P236 = c(1L, 2L, 1L),
    P238 = c(2L, 1L, 2L),
    P240 = c(1L, 1L, 2L),
    P301A_3 = c(1L, 2L, 1L),
    P701 = c(2L, 2L, 1L),
    P704 = c(2L, 1L, 2L),
    P801 = c(2L, 2L, 1L),
    P901 = c(1L, NA_integer_, 2L),
    P905 = c(2L, NA_integer_, 2L),
    P1103 = c(1L, 2L, 1L),
    P1104_A = c(35L, 52L, 99L),
    P1105 = c(3L, 5L, 7L),
    P1106 = c(1L, NA_integer_, 2L),
    P101 = c(NA_integer_, NA_integer_, 15L),
    REGION = c(1L, 2L, 3L),
    CCDD = c("01", "15", "21"),
    P217_SUP_ha = c(0.5, 1.2, 4.0),
    PRODUCCION_KG = c(1200, 3500, 8000),
    P1001A_TOTAL = c(500, 1200, 2500),
    P707_1 = c(1L, 2L, 1L)
  )

  res_ex <- validar_esquema_variables(df_sim, vars_cfg, escenario = "ex_ante", max_pct_na = 0.05)
  testthat::expect_equal(length(unique(res_ex$variable)), 24L)
  testthat::expect_true(all(res_ex$ok))

  res_co <- validar_esquema_variables(df_sim, vars_cfg, escenario = "completo", max_pct_na = 0.05)
  testthat::expect_equal(length(unique(res_co$variable)), 28L)
  testthat::expect_equal(sum(res_co$regla == "descripcion" & res_co$ok), 28L)
  testthat::expect_true(all(res_co$ok))

  # Detecta fallo si se corrompe una variable
  df_bad <- df_sim
  df_bad$P208[1L] <- 9L
  testthat::expect_error(
    validar_esquema_variables(df_bad, vars_cfg, escenario = "ex_ante", detener = TRUE),
    "P208"
  )

  # Exige descripcion no vacía (ausente o solo espacios)
  vars_sin_desc <- vars_cfg
  vars_sin_desc$predictoras[[5L]]$descripcion <- "   "
  res_desc <- validar_esquema_variables(df_sim, vars_sin_desc, escenario = "ex_ante")
  fila_p208 <- res_desc[res_desc$variable == "P208" & res_desc$regla == "descripcion", ]
  testthat::expect_false(fila_p208$ok)
  testthat::expect_error(
    validar_esquema_variables(df_sim, vars_sin_desc, escenario = "ex_ante", detener = TRUE),
    "P208"
  )

  vars_null_desc <- vars_cfg
  vars_null_desc$predictoras[[1L]]$descripcion <- NULL
  res_null <- validar_esquema_variables(df_sim, vars_null_desc, escenario = "ex_ante")
  fila_p104 <- res_null[res_null$variable == "P104_SUP_ha" & res_null$regla == "descripcion", ]
  testthat::expect_false(fila_p104$ok)
})
