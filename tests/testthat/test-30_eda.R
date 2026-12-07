# Tests unitarios para R/utils_viz.R, R/30_eda.R y R/31_eda_figuras.R (Paso 6, DEC v1.2.4 §6)

source(here::here("R/utils_io.R"))
source(here::here("R/utils_viz.R"))
source(here::here("R/30_eda.R"))
source(here::here("R/31_eda_figuras.R"))

crear_train_sintetico_eda <- function(incluir_fuga_2024 = FALSE) {
  set.seed(42L)
  anios <- if (incluir_fuga_2024) c(2019L, 2022L, 2023L, 2024L) else c(2019L, 2022L, 2023L)
  n_por_anio <- 30L
  n <- length(anios) * n_por_anio
  anio_vec <- rep(anios, each = n_por_anio)
  marco_vec <- ifelse(anio_vec <= 2022L, "CONGLOMERADO", "NSEGM")
  upm_num <- rep(sprintf("%03d", rep(1:6, each = 5L)), times = length(anios))
  ccdd_vec <- rep(c("01", "13", "15", "20", "21", "22"), length.out = n)
  reg_vec <- ifelse(ccdd_vec %in% c("13", "15", "20"), 1L,
                    ifelse(ccdd_vec == "21", 2L, 3L))
  peso_vec <- ifelse(anio_vec == 2023L, rep(c(5, 25, 120), length.out = n),
                     rep(c(40, 70, 90), length.out = n))
  orient <- as.integer(rep(c(0L, 1L, 1L, 0L, 1L), length.out = n))

  tibble::tibble(
    ID_FILA_CULTIVO = seq_len(n),
    ANIO = anio_vec,
    MARCO = marco_vec,
    UPM = upm_num,
    UPM_GRUPO = paste0(marco_vec, "_", upm_num),
    PESO = as.numeric(peso_vec),
    ORIENTACION_MERCADO = orient,
    P204_COD = rep(c("2108", "1203", "2612", "1401"), length.out = n),
    P204_NOM = rep(c("MAIZ AMILACEO", "CAFE PERGAMINO", "PAPA BLANCA", "ALFALFA"), length.out = n),
    P104_SUP_ha = 1 + seq_len(n) * 0.2,
    NUM_PARCELAS = rep(1:5, length.out = n),
    P111_1 = rep(c(0L, 1L), length.out = n),
    P204_TIPO = rep(c(1L, 2L, 3L), length.out = n),
    P208 = rep(1:4, length.out = n),
    P212 = rep(1:3, length.out = n),
    P213 = rep(c(0L, 2L, 4L), length.out = n),
    P214 = rep(c(0L, 1L, 2L), length.out = n),
    P236 = rep(c(1L, 2L), length.out = n),
    P238 = rep(c(1L, 2L), length.out = n),
    P240 = rep(c(1L, 2L), length.out = n),
    P301A_3 = rep(c(1L, 2L), length.out = n),
    P701 = rep(c(1L, 2L), length.out = n),
    P704 = rep(c(1L, 2L), length.out = n),
    P801 = rep(c(1L, 2L), length.out = n),
    P901 = ifelse(anio_vec == 2022L & seq_len(n) %% 5 == 0, NA_integer_,
                  rep(c(1L, 2L), length.out = n)),
    P905 = rep(c(1L, 2L), length.out = n),
    P1103 = rep(c(1L, 2L), length.out = n),
    P1104_A = rep(c(35L, 50L, 65L), length.out = n),
    P1105 = rep(1:5, length.out = n),
    P1106 = rep(1:4, length.out = n),
    P101 = ifelse(anio_vec == 2019L, NA_integer_, rep(c(10L, 20L, 30L), length.out = n)),
    REGION = reg_vec,
    CCDD = ccdd_vec,
    P217_SUP_ha = 0.05 + seq_len(n) * 0.01,
    PRODUCCION_KG = 50 + seq_len(n) * 15,
    P1001A_TOTAL = 200 + seq_len(n) * 20,
    P707_1 = rep(c(1L, 2L), length.out = n)
  )
}

test_that("generar_tablas_eda_train rechaza fuga >2023 y genera las 6 tablas ponderadas", {
  tmp <- tempfile("eda_test_")
  dir.create(tmp, recursive = TRUE)
  on.exit(unlink(tmp, recursive = TRUE), add = TRUE)

  cfg <- leer_config()
  r_fuga <- file.path(tmp, "train_fuga.parquet")
  escribir_parquet_duckdb(crear_train_sintetico_eda(incluir_fuga_2024 = TRUE), r_fuga, cfg = cfg)
  expect_error(
    generar_tablas_eda_train(r_fuga, dir_out = file.path(tmp, "t_err"), cfg = cfg),
    "Fuga detectada"
  )

  df_ok <- crear_train_sintetico_eda(incluir_fuga_2024 = FALSE)
  r_ok <- file.path(tmp, "train_ok.parquet")
  escribir_parquet_duckdb(df_ok, r_ok, cfg = cfg)
  rutas_t <- generar_tablas_eda_train(r_ok, dir_out = file.path(tmp, "tablas"), cfg = cfg)

  expect_length(rutas_t, 6L)
  expect_true(all(file.exists(rutas_t)))

  t1 <- utils::read.csv(rutas_t[[1L]], stringsAsFactors = FALSE)
  t2 <- utils::read.csv(rutas_t[[2L]], stringsAsFactors = FALSE)
  t5 <- utils::read.csv(rutas_t[[5L]], stringsAsFactors = FALSE)
  t6 <- utils::read.csv(rutas_t[[6L]], stringsAsFactors = FALSE)

  expect_equal(length(unique(t1$variable)), 28L)
  expect_equal(nrow(t2), 3L)
  expect_true(all(t2$deff_kish >= 1))
  expect_equal(nrow(t5), 28L)
  expect_equal(nrow(t6), 7L)

  # Verificación exacta de prevalencia ponderada del año 2023
  sub23 <- df_ok[df_ok$ANIO == 2023L, ]
  prev23_exp <- sum(sub23$ORIENTACION_MERCADO * sub23$PESO) / sum(sub23$PESO)
  expect_equal(t2$prevalencia_pond[t2$ANIO == 2023L], prev23_exp, tolerance = 1e-10)
})

test_that("generar_figuras_eda_train y utils_viz exportan 5 PNG + 5 PDF no vacíos", {
  tmp <- tempfile("eda_fig_")
  dir.create(tmp, recursive = TRUE)
  on.exit(unlink(tmp, recursive = TRUE), add = TRUE)

  cfg <- leer_config()
  r_ok <- file.path(tmp, "train_ok.parquet")
  escribir_parquet_duckdb(crear_train_sintetico_eda(incluir_fuga_2024 = FALSE), r_ok, cfg = cfg)

  rutas_t <- generar_tablas_eda_train(r_ok, dir_out = file.path(tmp, "tablas"), cfg = cfg)
  rutas_f <- generar_figuras_eda_train(
    r_ok, rutas_t, dir_out = file.path(tmp, "figuras"), cfg = cfg
  )

  expect_length(rutas_f, 10L)
  expect_true(all(file.exists(rutas_f)))
  expect_true(all(file.info(rutas_f)$size > 1000))
  expect_equal(sum(grepl("\\.png$", rutas_f)), 5L)
  expect_equal(sum(grepl("\\.pdf$", rutas_f)), 5L)
  expect_true(all(c("primario", "mercado", "costa", "sierra", "selva") %in% names(paleta_ena())))
})
