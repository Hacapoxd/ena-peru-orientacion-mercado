# Pruebas unitarias Paso 4.4 (R/12_poblacion.R) con datos sintéticos
# Cubre: CORR-01, CORR-09, CORR-14, F5, F6 (C09 = 50, 50.0001 y NULL), pointblank y contratos
source(here::here("R", "utils_io.R"))
source(here::here("R", "utils_validacion.R"))
source(here::here("R", "utils_armonizacion.R"))
source(here::here("R", "11_armonizar.R"))
source(here::here("R", "12_poblacion.R"))

correr_pipeline_sintetico_12 <- function(filas_df, tmp_dir) {
  cfg <- leer_config()
  cfg$duckdb$memory_limit <- "512MB"
  cfg$duckdb$threads <- 1L
  vars_cfg <- leer_variables()
  db_raw <- crear_db_sintetica(filas_df, tmp_dir, "ena_v2.duckdb")
  db_arm <- file.path(tmp_dir, "ena_armonizado.duckdb")
  pq_out <- file.path(tmp_dir, "dataset_modelo.parquet")

  ejecutar_armonizacion_ua(
    cfg = cfg, ruta_db = db_raw, ruta_db_armonizado = db_arm,
    escribir_db = TRUE, exportar = FALSE, validar = FALSE
  )
  md5_arm_antes <- unname(tools::md5sum(db_arm))
  res <- construir_dataset_modelo(
    cfg = cfg, vars_cfg = vars_cfg, ruta_db_armonizado = db_arm,
    ruta_parquet = pq_out, validar = TRUE
  )
  md5_arm_despues <- unname(tools::md5sum(db_arm))
  list(
    cfg = cfg, vars_cfg = vars_cfg, db_arm = db_arm, pq = pq_out, res = res,
    df = leer_parquet_duckdb(pq_out, cfg = cfg),
    arm_inmutable = identical(md5_arm_antes, md5_arm_despues)
  )
}

testthat::test_that("CORR-01 y CORR-09: filtra CODIGO=1, excluye CAP200A 2025 y nulos P208/P212", {
  tmp_dir <- withr::local_tempdir()
  # UA 1 (2019): persona natural valida (CODIGO=1)
  f_nat <- fila_base_ena(ANIO = 2019L, UA = "1", CODIGO = "1", P208 = "1", P212 = "1")
  # UA 2 (2019): empresa (CODIGO=2) excluida por F3 / CORR-01
  f_emp <- fila_base_ena(ANIO = 2019L, UA = "2", CODIGO = "2", P208 = "1", P212 = "1")
  # UA 3 (2019): P208 nulo en 2015-2024 excluida por F4 / CORR-09
  f_sin208 <- fila_base_ena(ANIO = 2019L, UA = "3", CODIGO = "1", P208 = NA_character_, P212 = "1")
  # UA 4 (2025): CAP200AB valido + fila CAP200A (pastos por corte); 0 CAP200A pasan F4
  f_25_ab <- fila_base_ena(
    ANIO = 2025L, CONGLOMERADO = NA_character_, NSELUA = NA_character_,
    NSEGM = "80001", ID_PROD = "01", UA = "4", FACTOR = NA_character_, FACTOR_PRODUCTOR = "15",
    MODULO_ORIGEN = "CAP200AB", P102 = "2", P103 = NA_character_, P110_1 = NA_character_,
    P111_1 = "1", P204_COD = "2108", P234_COD = NA_character_
  )
  f_25_a <- fila_base_ena(
    ANIO = 2025L, CONGLOMERADO = NA_character_, NSELUA = NA_character_,
    NSEGM = "80001", ID_PROD = "01", UA = "4", FACTOR = NA_character_, FACTOR_PRODUCTOR = "15",
    MODULO_ORIGEN = "CAP200A", P102 = "2", P103 = NA_character_, P110_1 = NA_character_,
    P111_1 = "1", P204_COD = "2615", P1102 = NA_character_, P234_COD = NA_character_
  )
  f_25_ins <- fila_base_ena(
    ANIO = 2025L, CONGLOMERADO = NA_character_, NSELUA = NA_character_,
    NSEGM = "80001", ID_PROD = "01", UA = "4", FACTOR = NA_character_, FACTOR_PRODUCTOR = "15",
    MODULO_ORIGEN = "CAP200E", P204_TIPO = NA_character_, P1102 = NA_character_,
    P234_COD = "2108", P236 = "1", P238 = "2", P240 = "2"
  )

  out <- correr_pipeline_sintetico_12(
    rbind(f_nat, f_emp, f_sin208, f_25_ab, f_25_a, f_25_ins), tmp_dir
  )
  testthat::expect_true(out$arm_inmutable)
  testthat::expect_equal(nrow(out$df), 2L)
  testthat::expect_setequal(out$df$UA, c("1", "4"))
  testthat::expect_false("2615" %in% out$df$P204_COD)

  # Prohibidas ausentes del parquet (CORR-01, CORR-14, DEC §5)
  prohib <- c("CODIGO", "ESTRATO", "P219_EQUIV_KG", "C09", "P1206")
  testthat::expect_length(intersect(names(out$df), prohib), 0L)
  testthat::expect_false(any(grepl("^P220_", names(out$df))))
  testthat::expect_true(all(c("P204_COD", "P204_NOM", "ID_FILA_CULTIVO") %in% names(out$df)))
})

testthat::test_that("CORR-14 y F5: conserva P219_EQUIV_KG nulo y filtra objetivo nulo (F5)", {
  tmp_dir <- withr::local_tempdir()
  # UA 1: P219_EQUIV_KG nulo deja PRODUCCION_KG = NA, pero sobrevive F1-F6 (CORR-14)
  f_sin_eq <- fila_base_ena(
    ANIO = 2019L, UA = "1", P219_EQUIV_KG = NA_character_,
    P220_1_CANT_1 = "0", P220_1_CANT_2 = "0", P220_1_VAL = "0"
  )
  # UA 2: las tres P220_1 nulas dejan ORIENTACION_MERCADO = NA y la excluye F5
  f_sin_obj <- fila_base_ena(
    ANIO = 2019L, UA = "2", P220_1_CANT_1 = NA_character_,
    P220_1_CANT_2 = NA_character_, P220_1_VAL = NA_character_
  )

  out <- correr_pipeline_sintetico_12(rbind(f_sin_eq, f_sin_obj), tmp_dir)
  testthat::expect_equal(nrow(out$df), 1L)
  testthat::expect_equal(out$df$UA, "1")
  testthat::expect_true(is.na(out$df$PRODUCCION_KG))
  testthat::expect_equal(out$df$ORIENTACION_MERCADO, 0L)
  testthat::expect_equal(out$res$n_f5_na, 1L)
})

testthat::test_that("F6 exacto sin redondeos: C09=50 queda, C09=50.0001 sale y C09=NULL queda", {
  tmp_dir <- withr::local_tempdir()
  mk_2024 <- function(ua, c09_str) {
    fila_base_ena(
      ANIO = 2024L, CONGLOMERADO = NA_character_, NSELUA = NA_character_,
      NSEGM = "90001", ID_PROD = ua, UA = ua, FACTOR = NA_character_, FACTOR_PRODUCTOR = "12",
      P102 = "2", P103 = NA_character_, P110_1 = NA_character_, P111_1 = "1",
      P115_COD = if (is.na(c09_str)) NA_character_ else "2108",
      P117_SUP_ha = c09_str
    )
  }
  f_50 <- mk_2024("1", "50.0000")
  f_50_mas <- mk_2024("2", "50.0001")
  f_null <- mk_2024("3", NA_character_)

  out <- correr_pipeline_sintetico_12(rbind(f_50, f_50_mas, f_null), tmp_dir)
  testthat::expect_equal(nrow(out$df), 2L)
  testthat::expect_setequal(out$df$UA, c("1", "3"))
  testthat::expect_false("2" %in% out$df$UA)
  testthat::expect_false("C09" %in% names(out$df))

  # Verificar exportacion de HTML pointblank y CSVs de cascada y % NA
  espec <- especificar_columnas_modelo(out$cfg, out$vars_cfg)
  ruta_html <- file.path(tmp_dir, "val", "validacion.html")
  val <- validar_dataset_pointblank(
    out$pq, out$cfg, out$vars_cfg, espec, ruta_html = ruta_html
  )
  testthat::expect_true(val$ok)
  testthat::expect_true(file.exists(ruta_html))

  csv_casc <- exportar_cascada_poblacion(
    out$cfg, out$vars_cfg, out$db_arm, ruta_out = file.path(tmp_dir, "casc.csv")
  )
  df_c <- utils::read.csv(csv_casc, stringsAsFactors = FALSE)
  testthat::expect_equal(df_c$filas_f5[df_c$ANIO == "TOTAL"], 3L)
  testthat::expect_equal(df_c$filas_f6[df_c$ANIO == "TOTAL"], 2L)
  testthat::expect_equal(df_c$uas_excluidas_f6[df_c$ANIO == "TOTAL"], 1L)

  csv_na <- exportar_na_poblacion(
    out$pq, out$cfg, out$vars_cfg, ruta_out = file.path(tmp_dir, "na.csv")
  )
  testthat::expect_true(file.exists(csv_na))
})

testthat::test_that("Validacion pointblank falla ante PESO<=0, ID duplicado o columna prohibida", {
  tmp_dir <- withr::local_tempdir()
  out <- correr_pipeline_sintetico_12(fila_base_ena(ANIO = 2019L, UA = "1"), tmp_dir)
  espec <- especificar_columnas_modelo(out$cfg, out$vars_cfg)

  # 1) PESO = 0 debe fallar
  df_peso0 <- out$df
  df_peso0$PESO <- 0
  pq_p0 <- escribir_parquet_duckdb(df_peso0, file.path(tmp_dir, "p0.parquet"), cfg = out$cfg)
  testthat::expect_error(
    validar_dataset_pointblank(pq_p0, out$cfg, out$vars_cfg, espec),
    "pointblank"
  )

  # 2) ID_FILA_CULTIVO duplicado debe fallar
  df_dup <- rbind(out$df, out$df)
  pq_dup <- escribir_parquet_duckdb(df_dup, file.path(tmp_dir, "dup.parquet"), cfg = out$cfg)
  testthat::expect_error(
    validar_dataset_pointblank(pq_dup, out$cfg, out$vars_cfg, espec),
    "pointblank"
  )

  # 3) Columna prohibida (CODIGO) debe fallar
  df_cod <- out$df
  df_cod$CODIGO <- 1L
  pq_cod <- escribir_parquet_duckdb(df_cod, file.path(tmp_dir, "cod.parquet"), cfg = out$cfg)
  testthat::expect_error(
    validar_dataset_pointblank(pq_cod, out$cfg, out$vars_cfg, espec),
    "prohibidas"
  )
})
