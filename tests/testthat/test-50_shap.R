# Tests unitarios para Etapa 50-51 (R/50_shap.R y R/51_shap_figuras.R) — DEC v1.2.6

source(here::here("R/utils_io.R"))
source(here::here("R/utils_viz.R"))
source(here::here("R/40_modelos.R"))
source(here::here("R/41_tuning.R"))
source(here::here("R/42_evaluacion.R"))
source(here::here("R/50_shap.R"))
source(here::here("R/51_shap_figuras.R"))

crear_datos_sinteticos_50 <- function(n = 180L) {
  set.seed(42L)
  anio_v <- rep(c(2022L, 2024L, 2025L), each = n / 3L)
  marco_v <- ifelse(anio_v <= 2022L, "CONGLOMERADO", "NSEGM")
  upm_v <- rep(sprintf("U%02d", rep(1:10, each = n / 30L)), times = 3L)
  p104 <- stats::rexp(n, rate = 0.4) + 0.1
  p217 <- stats::rexp(n, rate = 2.0) + 0.01
  prod_kg <- p217 * 1500 + stats::runif(n, 20, 300)
  gasto <- stats::rexp(n, rate = 0.002)
  lin <- -1.0 + 0.7 * log1p(p104) + 0.9 * log1p(p217) + stats::rnorm(n, 0, 0.4)
  y <- as.integer(stats::plogis(lin) > 0.5)

  tibble::tibble(
    ID_FILA_CULTIVO = seq_len(n),
    ANIO = anio_v, MARCO = marco_v, UPM = upm_v,
    UPM_GRUPO = paste0(marco_v, "_", upm_v),
    PESO = stats::runif(n, 2, 80), ORIENTACION_MERCADO = y,
    P204_NOM = rep(c("CAFE PERGAMINO", "PAPA NATIVA", "MAIZ AMILACEO"), length.out = n),
    P104_SUP_ha = p104, NUM_PARCELAS = rep(1:5, length.out = n),
    P111_1 = rep(c(0L, 1L), length.out = n), P204_TIPO = rep(1:3, length.out = n),
    P208 = rep(1:4, length.out = n), P212 = rep(1:3, length.out = n),
    P213 = rep(c(0L, 2L, 4L), length.out = n), P214 = rep(c(0L, 1L, 2L), length.out = n),
    P236 = rep(c(1L, 2L), length.out = n), P238 = rep(c(1L, 2L), length.out = n),
    P240 = rep(c(1L, 2L), length.out = n), P301A_3 = rep(c(1L, 2L), length.out = n),
    P701 = rep(c(1L, 2L), length.out = n), P704 = rep(c(1L, 2L), length.out = n),
    P801 = rep(c(1L, 2L), length.out = n), P901 = rep(c(1L, 2L), length.out = n),
    P905 = rep(c(1L, 2L), length.out = n), P1103 = rep(c(1L, 2L), length.out = n),
    P1104_A = rep(c(35L, 50L, 65L), length.out = n), P1105 = rep(1:5, length.out = n),
    P1106 = rep(1:4, length.out = n), P101 = rep(c(10L, 25L, 40L), length.out = n),
    REGION = rep(1:3, length.out = n), CCDD = rep(c("01", "13", "15", "21"), length.out = n),
    P217_SUP_ha = p217, PRODUCCION_KG = prod_kg, P1001A_TOTAL = gasto,
    P707_1 = rep(c(1L, 2L), length.out = n)
  )
}

test_that("calcular_shap_y_tablas y generar_figuras_shap cumplen aditividad y exportan 4 PNG+PDF", {
  tmp <- tempfile("shap50_")
  dir.create(tmp, recursive = TRUE)
  on.exit(unlink(tmp, recursive = TRUE), add = TRUE)

  cfg <- leer_config()
  df_all <- crear_datos_sinteticos_50()
  r_tr <- file.path(tmp, "tr.parquet")
  r_va <- file.path(tmp, "va.parquet")
  r_te <- file.path(tmp, "te.parquet")
  escribir_parquet_duckdb(df_all[df_all$ANIO == 2022L, ], r_tr, cfg = cfg)
  escribir_parquet_duckdb(df_all[df_all$ANIO == 2024L, ], r_va, cfg = cfg)
  escribir_parquet_duckdb(df_all[df_all$ANIO == 2025L, ], r_te, cfg = cfg)

  g <- grilla_hiperparametros("lightgbm")[1L, ]
  g$nrounds <- 15L
  g$min_data_in_leaf <- 5L
  g$es_mejor <- TRUE
  r_tun <- file.path(tmp, "tun.csv")
  utils::write.csv(g, r_tun, row.names = FALSE)

  re_ea <- ajustar_y_evaluar_modelo_final(
    "ex_ante", "lightgbm", r_tun, r_tr, r_va, r_te,
    dir_models = file.path(tmp, "models"), dir_out = file.path(tmp, "eval"),
    bloque = "principal", n_boot = 15L, n_hilos = 2L, cfg = cfg
  )
  re_co <- ajustar_y_evaluar_modelo_final(
    "completo", "lightgbm", r_tun, r_tr, r_va, r_te,
    dir_models = file.path(tmp, "models"), dir_out = file.path(tmp, "eval"),
    bloque = "principal", n_boot = 15L, n_hilos = 2L, cfg = cfg
  )

  rutas_s <- calcular_shap_y_tablas(
    re_ea, re_co, r_te, dir_out = file.path(tmp, "shap"), n_muestra_plot = 50L, cfg = cfg
  )
  expect_length(rutas_s, 5L)
  expect_true(all(file.exists(rutas_s)))

  t_ea <- utils::read.csv(rutas_s[[1L]], stringsAsFactors = FALSE)
  t_co <- utils::read.csv(rutas_s[[2L]], stringsAsFactors = FALSE)
  t_rg <- utils::read.csv(rutas_s[[3L]], stringsAsFactors = FALSE)
  expect_equal(nrow(t_ea), 24L)
  expect_equal(nrow(t_co), 28L)
  expect_equal(sum(t_ea$pct_importancia_pond), 100, tolerance = 1e-6)
  expect_equal(length(unique(t_rg$REGION)), 3L)

  rutas_f <- generar_figuras_shap(rutas_s, dir_out = file.path(tmp, "shap_fig"), cfg = cfg)
  expect_length(rutas_f, 8L)
  expect_true(all(file.exists(rutas_f)))
  expect_true(all(file.info(rutas_f)$size > 1000))
})
