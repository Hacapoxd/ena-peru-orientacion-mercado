# Tests unitarios para Etapa 60 (R/60_figuras.R — 7 figuras individuales IEEE) — DEC v1.2.8

source(here::here("R/utils_io.R"))
source(here::here("R/utils_viz.R"))
source(here::here("R/40_modelos.R"))
source(here::here("R/42_evaluacion.R"))
source(here::here("R/60_figuras.R"))

test_that("calcular_subgrupos_test2025 y generar_figuras_resultados exportan CSV y 7 PNG+PDF", {
  tmp <- tempfile("fig60_")
  dir.create(tmp, recursive = TRUE)
  on.exit(unlink(tmp, recursive = TRUE), add = TRUE)

  set.seed(42L)
  cfg <- leer_config()
  n <- 180L
  df_te <- tibble::tibble(
    ID_FILA_CULTIVO = seq_len(n),
    ANIO = rep(2025L, n),
    UPM_GRUPO = rep(sprintf("NSEGM_%02d", rep(1:18, each = 10L))),
    PESO = stats::runif(n, 5, 50),
    REGION = rep(1:3, length.out = n),
    P204_TIPO = rep(1:3, each = n / 3L),
    ORIENTACION_MERCADO = sample(c(0L, 1L), n, replace = TRUE)
  )
  r_te <- file.path(tmp, "test.parquet")
  escribir_parquet_duckdb(df_te, r_te, cfg = cfg)

  rutas_princ <- character(0)
  tabs_met <- list()
  tabs_dec <- list()
  tabs_sens <- list()
  for (esc in c("ex_ante", "completo")) {
    for (mod in c("lightgbm", "xgboost", "elasticnet")) {
      pref <- sprintf("42_%s_%s", esc, mod)
      p_cal <- stats::plogis(ifelse(df_te$ORIENTACION_MERCADO == 1L, 0.9, -0.9) +
                               stats::rnorm(n, 0, 0.6))
      f_pred <- file.path(tmp, paste0(pref, "_pred_test2025.parquet"))
      escribir_parquet_duckdb(tibble::tibble(
        ID_FILA_CULTIVO = df_te$ID_FILA_CULTIVO, UPM_GRUPO = df_te$UPM_GRUPO,
        PESO = df_te$PESO, ORIENTACION_MERCADO = df_te$ORIENTACION_MERCADO,
        prob_cruda = p_cal, prob_calibrada = p_cal
      ), f_pred, cfg = cfg)
      bt <- evaluar_bootstrap_upm(
        df_te$ORIENTACION_MERCADO, p_cal, df_te$PESO, df_te$UPM_GRUPO,
        umbral = 0.4, n_boot = 20L, semilla = 42L
      )$resumen
      bt$bloque <- "principal"
      bt$escenario <- esc
      bt$modelo <- mod
      bt$umbral_f1 <- 0.4
      f_met <- file.path(tmp, paste0(pref, "_metricas.csv"))
      utils::write.csv(bt, f_met, row.names = FALSE)
      rutas_princ <- c(rutas_princ, f_met, f_pred)
      tabs_met[[length(tabs_met) + 1L]] <- bt
      bt_s <- bt
      bt_s$bloque <- "sens_2023"
      tabs_sens[[length(tabs_sens) + 1L]] <- bt_s
      tabs_dec[[length(tabs_dec) + 1L]] <- interno_deciles_calibracion(
        df_te$ORIENTACION_MERCADO, p_cal, df_te$PESO, esc, mod, "principal"
      )
    }
  }
  f_res_met <- file.path(tmp, "res_met.csv")
  f_res_dec <- file.path(tmp, "res_dec.csv")
  f_res_sens <- file.path(tmp, "res_sens.csv")
  utils::write.csv(do.call(rbind, tabs_met), f_res_met, row.names = FALSE)
  utils::write.csv(do.call(rbind, tabs_dec), f_res_dec, row.names = FALSE)
  utils::write.csv(do.call(rbind, tabs_sens), f_res_sens, row.names = FALSE)

  # Tablas sintéticas mínimas de EDA (serie y geografía) y SHAP
  f_eda_serie <- file.path(tmp, "eda_serie.csv")
  f_eda_geo <- file.path(tmp, "eda_geo.csv")
  f_shap <- file.path(tmp, "shap.csv")
  f_shap_reg <- file.path(tmp, "shap_reg.csv")
  utils::write.csv(tibble::tibble(
    ANIO = c(2019L, 2021L, 2022L, 2023L),
    MARCO = c("CONGLOMERADO", "CONGLOMERADO", "CONGLOMERADO", "NSEGM"),
    prevalencia_pond = c(0.36, 0.37, 0.42, 0.43),
    ic95_inf = c(0.34, 0.35, 0.40, 0.39), ic95_sup = c(0.38, 0.39, 0.44, 0.47)
  ), f_eda_serie, row.names = FALSE)
  utils::write.csv(tibble::tibble(
    nivel_geo = c("REGION", "REGION", "REGION", "CCDD", "CCDD", "CCDD"),
    nombre = c("Costa", "Sierra", "Selva", "Lima", "Puno", "Loreto"),
    region_modal = c("Costa", "Sierra", "Selva", "Costa", "Sierra", "Selva"),
    n_filas = c(1000L, 1000L, 1000L, 500L, 500L, 500L),
    prevalencia_pond = c(0.64, 0.30, 0.56, 0.62, 0.12, 0.66),
    ic95_inf = c(0.62, 0.29, 0.55, 0.59, 0.10, 0.63),
    ic95_sup = c(0.66, 0.31, 0.57, 0.65, 0.14, 0.69)
  ), f_eda_geo, row.names = FALSE)
  utils::write.csv(tibble::tibble(
    variable = c("P240", "P204_TIPO", "REGION", "P1105"),
    etiqueta = c("Plaguicidas", "Tipo cultivo", "Región", "Educación"),
    nivel = c("Cultivo", "Cultivo", "UA", "Titular"),
    shap_abs_pond = c(0.48, 0.46, 0.39, 0.05),
    pct_importancia_pond = c(34.8, 33.3, 28.3, 3.6)
  ), f_shap, row.names = FALSE)
  utils::write.csv(tibble::tibble(
    REGION = rep(1:3, each = 4L),
    region_nombre = rep(c("Costa", "Sierra", "Selva"), each = 4L),
    variable = rep(c("P240", "P204_TIPO", "REGION", "P1105"), 3L),
    etiqueta = rep(c("Plaguicidas", "Tipo cultivo", "Región", "Educación"), 3L),
    shap_abs_pond = c(0.66, 0.32, 0.18, 0.06, 0.45, 0.46, 0.33, 0.04, 0.49, 0.59, 0.79, 0.03),
    pct_importancia_pond = c(20, 10, 6, 2, 14, 15, 11, 1.4, 13, 15, 20, 1)
  ), f_shap_reg, row.names = FALSE)

  r_ea <- rutas_princ[grepl("42_ex_ante_lightgbm_", rutas_princ)]
  f_sub <- calcular_subgrupos_test2025(
    c(r_ea, "d1", "d2"), r_te, dir_out = file.path(tmp, "tab"), n_boot = 20L, cfg = cfg
  )
  expect_true(file.exists(f_sub))

  r_figs <- generar_figuras_resultados(
    rutas_eda_tablas = c("d0", f_eda_serie, f_eda_geo),
    rutas_eval_principal = rutas_princ,
    rutas_resumen_test = c(f_res_met, f_res_dec),
    rutas_resumen_sens = f_res_sens,
    rutas_shap = c(f_shap, "d_co", f_shap_reg),
    dir_out = file.path(tmp, "fig"),
    cfg = cfg
  )
  expect_length(r_figs, 14L)
  expect_true(all(file.exists(r_figs)))
  expect_true(all(file.info(r_figs)$size > 1000))
})
