# Pruebas unitarias de R/utils_io.R, config/config.yml y config/variables.yml
source(here::here("R", "utils_io.R"))

testthat::test_that("leer_config carga parámetros oficiales de DEC v1.1", {
  cfg <- leer_config()

  testthat::expect_type(cfg, "list")
  testthat::expect_equal(cfg$poblacion$umbral_superficie_ha, 50)
  testthat::expect_equal(cfg$poblacion$variable_corte, "C09")
  testthat::expect_equal(cfg$duckdb$memory_limit, "3GB")
  testthat::expect_true(isTRUE(cfg$duckdb$read_only_default))
  testthat::expect_equal(cfg$duckdb$escritor_autorizado, "10_ingesta")
  testthat::expect_equal(cfg$duckdb$escritor_por_archivo$ena_v2.duckdb, "10_ingesta")
  testthat::expect_equal(cfg$duckdb$escritor_por_archivo$ena_armonizado.duckdb, "11_armonizar")

  # DEC §2.1-F1: 2015-2019 y 2021-2025 (2020 no existe)
  anios_esp <- c(2015L:2019L, 2021L:2025L)
  testthat::expect_equal(as.integer(unlist(cfg$anios$estudio)), anios_esp)
  testthat::expect_false(2020L %in% as.integer(unlist(cfg$anios$estudio)))

  # DEC §7: partición principal y sensibilidad
  testthat::expect_equal(
    as.integer(unlist(cfg$particion$principal$train)),
    c(2015L:2019L, 2021L:2023L)
  )
  testthat::expect_equal(as.integer(unlist(cfg$particion$principal$valid)), 2024L)
  testthat::expect_equal(as.integer(unlist(cfg$particion$principal$test)), 2025L)
  testthat::expect_equal(as.integer(unlist(cfg$particion$sensibilidad$train)), 2023L)
})

testthat::test_that("leer_variables verifica exactamente 28 predictoras (24 + 4) con decision", {
  vars_cfg <- leer_variables()
  preds <- vars_cfg$predictoras

  testthat::expect_length(preds, 28L)

  bloques <- vapply(preds, function(x) x$bloque, character(1L))
  decisiones <- vapply(preds, function(x) x$decision, character(1L))
  nombres <- vapply(preds, function(x) x$nombre, character(1L))

  testthat::expect_equal(sum(bloques == "ex_ante"), 24L)
  testthat::expect_equal(sum(bloques == "completo"), 4L)
  testthat::expect_true(all(nzchar(decisiones)))
  testthat::expect_true(all(grepl("^DEC §4\\.[12]-#[0-9]+$", decisiones)))
  testthat::expect_equal(length(unique(nombres)), 28L)

  # Helpers de escenarios (DEC §1)
  ex_ante <- obtener_nombres_predictoras(vars_cfg, "ex_ante")
  completo <- obtener_nombres_predictoras(vars_cfg, "completo")
  testthat::expect_length(ex_ante, 24L)
  testthat::expect_length(completo, 28L)
  testthat::expect_false("P707_1" %in% ex_ante)
  testthat::expect_true("P707_1" %in% completo)

  # Objetivo, diseño muestral y excluidas (DEC §3, §5, §6)
  testthat::expect_equal(vars_cfg$objetivo$nombre, "ORIENTACION_MERCADO")
  diseno <- vapply(vars_cfg$diseno_muestral, function(x) x$nombre, character(1L))
  testthat::expect_setequal(diseno, c("UPM", "PESO"))
  excl <- vapply(vars_cfg$excluidas, function(x) x$nombre, character(1L))
  testthat::expect_true(all(c("ESTRATO", "ANIO", "CODIGO", "C09", "P219_EQUIV_KG") %in% excl))
  testthat::expect_length(intersect(nombres, excl), 0L)
})

testthat::test_that("funciones de ruta resuelven y crean directorios en un entorno temporal", {
  tmp_raiz <- withr::local_tempdir()
  ruta_tab <- ruta_resultados("30_eda", subcarpeta = "tablas", archivo = "res.csv", raiz = tmp_raiz)

  testthat::expect_true(dir.exists(dirname(ruta_tab)))
  testthat::expect_true(endsWith(ruta_tab, "results/30_eda/tablas/res.csv"))
  testthat::expect_equal(ruta_proyecto(ruta_tab, raiz = tmp_raiz), ruta_tab)
})

testthat::test_that("abrir_duckdb exige 10_ingesta al escribir y usa read_only por defecto", {
  tmp_dir <- withr::local_tempdir()
  db_tmp <- file.path(tmp_dir, "prueba.duckdb")
  cfg_tmp <- list(duckdb = list(memory_limit = "512MB", threads = 2L))

  # Rechaza escritura sin origen autorizado
  testthat::expect_error(
    abrir_duckdb(ruta_db = db_tmp, read_only = FALSE, cfg = cfg_tmp),
    "10_ingesta"
  )
  testthat::expect_error(
    abrir_duckdb(ruta_db = db_tmp, read_only = FALSE, cfg = cfg_tmp, origen = "11_armonizar"),
    "10_ingesta"
  )

  # Permite escritura únicamente con origen = "10_ingesta"
  con_w <- abrir_duckdb(ruta_db = db_tmp, read_only = FALSE, cfg = cfg_tmp, origen = "10_ingesta")
  on.exit(cerrar_duckdb(con_w), add = TRUE)
  DBI::dbWriteTable(con_w, "cultivos", data.frame(id = 1:3, venta = c(1L, 0L, 1L)))

  hilos <- DBI::dbGetQuery(con_w, "SELECT current_setting('threads') AS t")$t
  testthat::expect_equal(as.integer(hilos), 2L)
  cerrar_duckdb(con_w)

  # Lectura por defecto (read_only = TRUE)
  con_r <- abrir_duckdb(ruta_db = db_tmp, cfg = cfg_tmp)
  on.exit(cerrar_duckdb(con_r), add = TRUE)
  df_leido <- DBI::dbGetQuery(con_r, "SELECT * FROM cultivos ORDER BY id")
  testthat::expect_equal(nrow(df_leido), 3L)
  testthat::expect_error(
    DBI::dbExecute(con_r, "INSERT INTO cultivos VALUES (4, 0)")
  )
  cerrar_duckdb(con_r)
})

testthat::test_that("escribir_parquet_duckdb y leer_parquet_duckdb operan sin arrow", {
  tmp_dir <- withr::local_tempdir()
  pq_tmp <- file.path(tmp_dir, "sub", "cultivos.parquet")
  cfg_tmp <- list(duckdb = list(memory_limit = "512MB", threads = 2L))

  datos_orig <- tibble::tibble(
    ANIO = c(2015L, 2021L, 2025L),
    CCDD = c("01", "15", "21"),
    P104_SUP_ha = c(2.5, NA_real_, 12.75),
    ORIENTACION_MERCADO = c(1L, 0L, 1L)
  )

  ruta_out <- escribir_parquet_duckdb(datos_orig, pq_tmp, cfg = cfg_tmp)
  testthat::expect_true(file.exists(ruta_out))

  datos_leidos <- leer_parquet_duckdb(ruta_out, cfg = cfg_tmp)
  testthat::expect_s3_class(datos_leidos, "tbl_df")
  testthat::expect_equal(datos_leidos, datos_orig)

  # Selección de columnas y filtro SQL
  datos_sub <- leer_parquet_duckdb(
    ruta_out,
    columnas = c("ANIO", "CCDD"),
    filtro_sql = "ANIO >= 2021",
    cfg = cfg_tmp
  )
  testthat::expect_equal(names(datos_sub), c("ANIO", "CCDD"))
  testthat::expect_equal(nrow(datos_sub), 2L)
  testthat::expect_false("arrow" %in% loadedNamespaces())
})

testthat::test_that("copiar_a_parquet y crear_vista_parquet (ida/vuelta y comilla simple)", {
  tmp_dir <- withr::local_tempdir()
  cfg_tmp <- list(duckdb = list(memory_limit = "512MB", threads = 1L))
  con <- interno_duckdb_memoria(cfg_tmp)
  on.exit(cerrar_duckdb(con), add = TRUE)

  df_src <- tibble::tibble(id = 1:3, cod = c("A", "B", "C"), val = c(1.5, NA_real_, 3.25))
  duckdb::duckdb_register(con, "t_src", as.data.frame(df_src), overwrite = TRUE)
  on.exit(duckdb::duckdb_unregister(con, "t_src"), add = TRUE)

  # Ida y vuelta estándar
  pq_std <- file.path(tmp_dir, "sub", "datos.parquet")
  out_std <- copiar_a_parquet(con, "SELECT * FROM t_src ORDER BY id", pq_std)
  testthat::expect_true(file.exists(out_std))
  crear_vista_parquet(con, "v_std", out_std)
  leido_std <- tibble::as_tibble(DBI::dbGetQuery(con, "SELECT * FROM v_std ORDER BY id"))
  testthat::expect_equal(leido_std, df_src)

  # Ruta con comilla simple (escape SQL)
  pq_quote <- file.path(tmp_dir, "dir'comilla", "archivo'ena.parquet")
  out_quote <- copiar_a_parquet(con, "SELECT * FROM t_src ORDER BY id", pq_quote)
  testthat::expect_true(file.exists(out_quote))
  crear_vista_parquet(con, "v_quote", out_quote)
  leido_quote <- tibble::as_tibble(DBI::dbGetQuery(con, "SELECT * FROM v_quote ORDER BY id"))
  testthat::expect_equal(leido_quote, df_src)

  # Validaciones checkmate
  testthat::expect_error(crear_vista_parquet(con, "v_bad", file.path(tmp_dir, "no_existe.parquet")))
  testthat::expect_error(copiar_a_parquet(con, "SELECT 1", pq_std, compresion = "INVALIDA"))
})
