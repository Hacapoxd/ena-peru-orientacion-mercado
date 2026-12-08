# Tests unitarios para Etapa 40 (R/40_modelos.R, R/41_tuning.R, R/42_evaluacion.R,
# R/43_sensibilidad.R) — DEC v1.2.5 (§7, §10-P3)

source(here::here("R/utils_io.R"))
source(here::here("R/40_modelos.R"))
source(here::here("R/41_tuning.R"))
source(here::here("R/42_evaluacion.R"))
source(here::here("R/43_sensibilidad.R"))

crear_datos_sinteticos_40 <- function(anios = c(2018L, 2019L, 2023L, 2024L, 2025L), n_anio = 80L) {
  set.seed(42L)
  n <- length(anios) * n_anio
  anio_v <- rep(anios, each = n_anio)
  marco_v <- ifelse(anio_v <= 2022L, "CONGLOMERADO", "NSEGM")
  upm_v <- rep(sprintf("U%02d", rep(1:8, each = 10L)), times = length(anios))
  p104 <- stats::rexp(n, rate = 0.3) + 0.1
  p217 <- stats::rexp(n, rate = 2.0) + 0.01
  prod_kg <- p217 * 2000 + stats::runif(n, 10, 200)
  gasto <- stats::rexp(n, rate = 0.002)
  lin <- -1.2 + 0.6 * log1p(p104) + 0.8 * log1p(p217) + stats::rnorm(n, 0, 0.5)
  y <- as.integer(stats::plogis(lin) > 0.5)
  ccdd_v <- rep(c("01", "13", "15", "21"), length.out = n)

  tibble::tibble(
    ID_FILA_CULTIVO = seq_len(n),
    ANIO = anio_v,
    MARCO = marco_v,
    UPM = upm_v,
    UPM_GRUPO = paste0(marco_v, "_", upm_v),
    PESO = stats::runif(n, 1, 100),
    ORIENTACION_MERCADO = y,
    P104_SUP_ha = p104,
    NUM_PARCELAS = rep(1:5, length.out = n),
    P111_1 = rep(c(0L, 1L), length.out = n),
    P204_TIPO = rep(1:3, length.out = n),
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
    P901 = ifelse(seq_len(n) %% 7 == 0, NA_integer_, rep(c(1L, 2L), length.out = n)),
    P905 = rep(c(1L, 2L), length.out = n),
    P1103 = rep(c(1L, 2L), length.out = n),
    P1104_A = rep(c(35L, 50L, 65L), length.out = n),
    P1105 = rep(1:5, length.out = n),
    P1106 = rep(1:4, length.out = n),
    P101 = ifelse(seq_len(n) %% 5 == 0, NA_integer_, rep(c(10L, 25L, 40L), length.out = n)),
    REGION = rep(1:3, length.out = n),
    CCDD = ccdd_v,
    P217_SUP_ha = p217,
    PRODUCCION_KG = prod_kg,
    P1001A_TOTAL = gasto,
    P707_1 = rep(c(1L, 2L), length.out = n)
  )
}

test_that("calcular_metricas_ponderadas coincide exactamente con yardstick", {
  set.seed(42L)
  n <- 300L
  y <- sample(c(0L, 1L), n, replace = TRUE)
  p <- stats::runif(n, 0.05, 0.95)
  p[1:5] <- 0.5
  w <- stats::rexp(n, rate = 0.1) + 0.1

  m <- calcular_metricas_ponderadas(y, p, w, umbral = 0.5)
  yf <- factor(ifelse(y == 1L, "mercado", "autoconsumo"), levels = c("mercado", "autoconsumo"))
  cw <- hardhat::importance_weights(w)
  roc_y <- yardstick::roc_auc_vec(yf, p, event_level = "first", case_weights = cw)
  pr_y <- yardstick::pr_auc_vec(yf, p, event_level = "first", case_weights = cw)
  brier_exp <- sum(w * (y - p)^2) / sum(w)

  expect_equal(m[["roc_auc"]], roc_y, tolerance = 1e-6)
  expect_equal(m[["pr_auc"]], pr_y, tolerance = 1e-2)
  expect_equal(m[["brier"]], brier_exp, tolerance = 1e-12)
  expect_true(m[["ece_10"]] >= 0 && m[["ece_10"]] <= 1)
})

test_that("las 3 familias entrenan sin fuga, calibran y completan tuning + evaluacion + sens2023", {
  tmp <- tempfile("mod40_")
  dir.create(tmp, recursive = TRUE)
  on.exit(unlink(tmp, recursive = TRUE), add = TRUE)

  cfg <- leer_config()
  df_all <- crear_datos_sinteticos_40()
  r_tr <- file.path(tmp, "train.parquet")
  r_va <- file.path(tmp, "valid.parquet")
  r_te <- file.path(tmp, "test.parquet")
  r_s23 <- file.path(tmp, "sens2023.parquet")
  r_fr <- file.path(tmp, "folds_roll.parquet")
  r_fs <- file.path(tmp, "folds_s23.parquet")

  df_tr <- df_all[df_all$ANIO <= 2023L, ]
  df_s23 <- df_all[df_all$ANIO == 2023L, ]
  escribir_parquet_duckdb(df_tr, r_tr, cfg = cfg)
  escribir_parquet_duckdb(df_all[df_all$ANIO == 2024L, ], r_va, cfg = cfg)
  escribir_parquet_duckdb(df_all[df_all$ANIO == 2025L, ], r_te, cfg = cfg)
  escribir_parquet_duckdb(df_s23, r_s23, cfg = cfg)

  upm18 <- sort(unique(df_tr$UPM_GRUPO[df_tr$ANIO == 2018L]))
  f_roll <- tibble::tibble(
    fold = "fold_1_2019", train_max = 2018L, val_anio = 2019L,
    UPM_GRUPO = upm18, rol = c(rep("fit", length(upm18) - 2L), "early_stop", "early_stop")
  )
  upm23 <- sort(unique(df_s23$UPM_GRUPO))
  f_s23 <- tibble::tibble(UPM_GRUPO = upm23, fold_id = rep(1:2, length.out = length(upm23)))
  escribir_parquet_duckdb(f_roll, r_fr, cfg = cfg)
  escribir_parquet_duckdb(f_s23, r_fs, cfg = cfg)

  # Candado anti-fuga en tuning
  r_fuga <- file.path(tmp, "fuga.parquet")
  escribir_parquet_duckdb(df_all[df_all$ANIO <= 2024L, ], r_fuga, cfg = cfg)
  expect_error(
    ejecutar_tuning_rolling("ex_ante", "lightgbm", r_fuga, r_fr,
                            dir_out = file.path(tmp, "t_err"), n_hilos = 2L, cfg = cfg),
    "Fuga detectada"
  )

  # Grillas mínimas de 1 fila para probar los 3 motores rápido y sin warnings
  g_lgb <- grilla_hiperparametros("lightgbm")[1L, ]
  g_lgb$nrounds <- 20L
  g_lgb$min_data_in_leaf <- 5L
  g_xgb <- grilla_hiperparametros("xgboost")[1L, ]
  g_xgb$nrounds <- 20L
  g_xgb$min_child_weight <- 2
  g_en <- grilla_hiperparametros("elasticnet")[1L, ]
  grillas <- list(lightgbm = g_lgb, xgboost = g_xgb, elasticnet = g_en)

  rutas_princ <- character(0)
  rutas_sens <- character(0)
  for (m in c("lightgbm", "xgboost", "elasticnet")) {
    rt <- ejecutar_tuning_rolling(
      "ex_ante", m, r_tr, r_fr, dir_out = file.path(tmp, "tun"),
      grilla = grillas[[m]], n_hilos = 2L, cfg = cfg
    )
    re <- ajustar_y_evaluar_modelo_final(
      "ex_ante", m, rt[[1L]], r_tr, r_va, r_te,
      dir_models = file.path(tmp, "models"), dir_out = file.path(tmp, "eval"),
      bloque = "principal", n_boot = 25L, n_hilos = 2L, cfg = cfg
    )
    rutas_princ <- c(rutas_princ, re)

    rts <- ejecutar_tuning_sens2023(
      "ex_ante", m, r_s23, r_fs, dir_out = file.path(tmp, "sens_tun"),
      grilla = grillas[[m]], n_hilos = 2L, cfg = cfg
    )
    res <- ajustar_y_evaluar_modelo_final(
      "ex_ante", m, rts[[1L]], r_s23, r_va, r_te,
      dir_models = file.path(tmp, "models"), dir_out = file.path(tmp, "sens_eval"),
      bloque = "sens_2023", n_boot = 25L, n_hilos = 2L, cfg = cfg
    )
    rutas_sens <- c(rutas_sens, res)
  }

  out_c <- consolidar_evaluacion_test(rutas_princ, dir_out = file.path(tmp, "cons"), cfg = cfg)
  out_s <- consolidar_sensibilidad_2023(
    rutas_sens, rutas_princ, dir_out = file.path(tmp, "cons_s"), cfg = cfg
  )

  expect_true(all(file.exists(out_c)))
  expect_true(all(file.exists(out_s)))
  tab_m <- utils::read.csv(out_c[[1L]], stringsAsFactors = FALSE)
  expect_equal(sort(unique(tab_m$modelo)), c("elasticnet", "lightgbm", "xgboost"))
  expect_true(all(tab_m$ic95_inf <= tab_m$ic95_sup))
  # Verificar que los boosters nativos se guardaron y se pueden recargar
  expect_true(file.exists(file.path(tmp, "models", "42_ex_ante_lightgbm_modelo.txt")))
  expect_true(file.exists(file.path(tmp, "models", "42_ex_ante_xgboost_modelo.ubj")))
  lgb_re <- lightgbm::lgb.load(file.path(tmp, "models", "42_ex_ante_lightgbm_modelo.txt"))
  xgb_re <- xgboost::xgb.load(file.path(tmp, "models", "42_ex_ante_xgboost_modelo.ubj"))
  expect_s3_class(lgb_re, "lgb.Booster")
  expect_s3_class(xgb_re, "xgb.Booster")
})
