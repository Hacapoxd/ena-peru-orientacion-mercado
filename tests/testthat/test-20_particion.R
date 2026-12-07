# Pruebas unitarias Paso 5 (R/20_particion.R) con datos sintéticos
# Referencias: DEC v1.2.3 (§6 UPM_GRUPO, §7 partición temporal, Rolling CV y GroupKFold 2023)
source(here::here("R", "utils_io.R"))
source(here::here("R", "20_particion.R"))

mk_dataset_sintetico_20 <- function() {
  anios <- c(2015L, 2016L, 2017L, 2018L, 2019L, 2021L, 2022L, 2023L, 2024L, 2025L)
  bloques <- lapply(seq_along(anios), function(i) {
    yy <- anios[i]
    # Colisión intencional de código UPM "001" entre 2022 y 2023; 2023-2025 con NSEGM disjuntos
    upms <- if (yy <= 2022L) {
      sprintf("%03d", 1:10)
    } else if (yy == 2023L) {
      c("001", sprintf("S23_%02d", 2:10))
    } else if (yy == 2024L) {
      sprintf("S24_%02d", 1:6)
    } else {
      sprintf("S25_%02d", 1:6)
    }
    n <- length(upms)
    tibble::tibble(
      ID_FILA_CULTIVO = (i - 1L) * 100L + seq_len(n),
      ANIO = rep(yy, n),
      CCDD = rep("15", n), CCPP = rep("01", n), CCDI = rep("01", n),
      UPM = upms,
      ID_UA = sprintf("%02d", seq_len(n)),
      UA = rep("1", n),
      PESO = seq(10, length.out = n),
      ORIENTACION_MERCADO = rep(c(1L, 0L), length.out = n)
    )
  })
  do.call(rbind, bloques)
}

testthat::test_that("construir_particiones_parquet separa UPM_GRUPO sin colision y sin fuga", {
  tmp_dir <- withr::local_tempdir()
  cfg <- leer_config()
  cfg$duckdb$memory_limit <- "512MB"
  cfg$duckdb$threads <- 1L

  df_in <- mk_dataset_sintetico_20()
  pq_in <- escribir_parquet_duckdb(df_in, file.path(tmp_dir, "in.parquet"), cfg = cfg)
  res <- construir_particiones_parquet(pq_in, dir_salida = tmp_dir, cfg = cfg)

  tr <- leer_parquet_duckdb(res$rutas[["train"]], cfg = cfg)
  va <- leer_parquet_duckdb(res$rutas[["valid"]], cfg = cfg)
  te <- leer_parquet_duckdb(res$rutas[["test"]], cfg = cfg)
  sn <- leer_parquet_duckdb(res$rutas[["train_sens2023"]], cfg = cfg)

  # Suma exacta de filas, cero solapamiento de IDs y años correctos
  testthat::expect_equal(nrow(tr) + nrow(va) + nrow(te), nrow(df_in))
  testthat::expect_length(intersect(tr$ID_FILA_CULTIVO, c(va$ID_FILA_CULTIVO, te$ID_FILA_CULTIVO)),
                          0L)
  testthat::expect_length(intersect(va$ID_FILA_CULTIVO, te$ID_FILA_CULTIVO), 0L)
  testthat::expect_true(all(tr$ANIO <= 2023L))
  testthat::expect_true(all(va$ANIO == 2024L))
  testthat::expect_true(all(te$ANIO == 2025L))
  testthat::expect_true(all(sn$ANIO == 2023L))

  # Colisión UPM="001" entre 2022 y 2023 resuelta por UPM_GRUPO
  u22 <- tr$UPM_GRUPO[tr$ANIO == 2022L & tr$UPM == "001"]
  u23 <- tr$UPM_GRUPO[tr$ANIO == 2023L & tr$UPM == "001"]
  testthat::expect_equal(u22, "CONGLOMERADO_001")
  testthat::expect_equal(u23, "NSEGM_001")
  testthat::expect_false(identical(u22, u23))
  testthat::expect_length(intersect(tr$UPM_GRUPO, c(va$UPM_GRUPO, te$UPM_GRUPO)), 0L)

  # PESO oficial intacto
  testthat::expect_equal(tr$PESO, df_in$PESO[df_in$ANIO <= 2023L])
})

testthat::test_that("construir_folds_cv y exportar_resumen_particion: deterministas y sin fuga", {
  tmp_dir <- withr::local_tempdir()
  cfg <- leer_config()
  cfg$duckdb$memory_limit <- "512MB"
  cfg$duckdb$threads <- 1L

  df_in <- mk_dataset_sintetico_20()
  pq_in <- escribir_parquet_duckdb(df_in, file.path(tmp_dir, "in.parquet"), cfg = cfg)
  part <- construir_particiones_parquet(pq_in, dir_salida = tmp_dir, cfg = cfg)

  f1 <- construir_folds_cv(part$rutas[["train"]], part$rutas[["train_sens2023"]],
                           dir_salida = file.path(tmp_dir, "cv1"), cfg = cfg)
  f2 <- construir_folds_cv(part$rutas[["train"]], part$rutas[["train_sens2023"]],
                           dir_salida = file.path(tmp_dir, "cv2"), cfg = cfg)

  r1 <- leer_parquet_duckdb(f1$rutas[["rolling"]], cfg = cfg)
  r2 <- leer_parquet_duckdb(f2$rutas[["rolling"]], cfg = cfg)
  s1 <- leer_parquet_duckdb(f1$rutas[["sens2023"]], cfg = cfg)
  s2 <- leer_parquet_duckdb(f2$rutas[["sens2023"]], cfg = cfg)

  # Determinismo exacto con semilla_global = 42
  testthat::expect_equal(r1, r2)
  testthat::expect_equal(s1, s2)
  testthat::expect_identical(sort(unique(r1$val_anio)), c(2019L, 2021L, 2022L, 2023L))

  # En cada fold: 0 solapamiento UPM_GRUPO entre fit y early_stop
  for (fl in unique(r1$fold)) {
    sub <- r1[r1$fold == fl, ]
    u_fit <- sub$UPM_GRUPO[sub$rol == "fit"]
    u_es <- sub$UPM_GRUPO[sub$rol == "early_stop"]
    testthat::expect_true(length(u_fit) >= 1L && length(u_es) >= 1L)
    testthat::expect_length(intersect(u_fit, u_es), 0L)
  }

  # Sensibilidad 2023: 5 folds disjuntos cubriendo 100% de las UPMs de 2023
  testthat::expect_identical(sort(unique(s1$fold_id)), 1:5)
  testthat::expect_equal(nrow(s1), 10L)
  testthat::expect_equal(length(unique(s1$UPM_GRUPO)), 10L)

  # Exportación autónoma de resúmenes sin objetivo ni predictoras
  csvs <- exportar_resumen_particion(
    unname(part$rutas), unname(f1$rutas), dir_out = file.path(tmp_dir, "tab"), cfg = cfg
  )
  testthat::expect_true(all(file.exists(csvs)))
  t_part <- utils::read.csv(csvs[1L], stringsAsFactors = FALSE)
  testthat::expect_false("ORIENTACION_MERCADO" %in% names(t_part))
  t_roll <- utils::read.csv(csvs[2L], stringsAsFactors = FALSE)
  testthat::expect_equal(nrow(t_roll), 4L)
})
