# Helpers compartidos para pruebas sintéticas de armonización (4.3-B y 4.3-C)
# Carga el esquema oficial de 79 columnas desde config/columnas_ingesta.yml

obtener_cols_79_test <- function() {
  doc <- yaml::read_yaml(here::here("config", "columnas_ingesta.yml"))
  vapply(doc$columnas, function(x) x$nombre, character(1L))
}

fila_base_ena <- function(...) {
  cols <- obtener_cols_79_test()
  base <- stats::setNames(as.list(rep(NA_character_, length(cols))), cols)
  base$ANIO <- 2019L
  base$CCDD <- "15"
  base$CCPP <- "01"
  base$CCDI <- "01"
  base$CONGLOMERADO <- "10001"
  base$NSELUA <- "00001"
  base$UA <- "1"
  base$FACTOR <- "10.5"
  base$RESFIN <- "1"
  base$CODIGO <- "1"
  base$REGION <- "1"
  base$P101 <- "10"
  base$P103 <- "2"
  base$P104_SUP_ha <- "5.0"
  base$P110_1 <- "1"
  base$P204_COD <- "2108"
  base$P204_TIPO <- "1"
  base$P204_NOM <- "MAIZ"
  base$P208 <- "1"
  base$P212 <- "1"
  base$P214 <- "2"
  base$P217_SUP_ha <- "1.0"
  base$P219_CANT_1 <- "100"
  base$P219_CANT_2 <- "0"
  base$P219_UM <- "KG"
  base$P219_EQUIV_KG <- "1"
  base$P220_1_CANT_1 <- "100"
  base$P220_1_CANT_2 <- "0"
  base$P220_1_VAL <- "250"
  base$P234_COD <- "2108"
  base$P236 <- "1"
  base$P238 <- "2"
  base$P240 <- "2"
  base$P301A_3 <- "1"
  base$P701 <- "2"
  base$P704 <- "2"
  base$P707_1 <- "1"
  base$P801 <- "2"
  base$P901 <- "2"
  base$P905 <- "2"
  base$P1001A_TOTAL <- "500"
  base$P1102 <- "1"
  base$P1103 <- "1"
  base$P1104_A <- "45"
  base$P1105 <- "5"
  base$P1106 <- "1"
  cambios <- list(...)
  for (nm in names(cambios)) {
    base[[nm]] <- cambios[[nm]]
  }
  tibble::as_tibble(base)
}

crear_db_sintetica <- function(filas_df, tmp_dir, nombre = "ena_test.duckdb") {
  ruta_db <- file.path(tmp_dir, nombre)
  con <- DBI::dbConnect(duckdb::duckdb(shared_home = FALSE), dbdir = ruta_db, read_only = FALSE)
  on.exit(DBI::dbDisconnect(con, shutdown = TRUE), add = TRUE)
  DBI::dbWriteTable(con, "ena_raw", as.data.frame(filas_df), overwrite = TRUE)
  ruta_db
}

correr_vistas_en_db <- function(ruta_db) {
  cfg <- list(
    duckdb = list(memory_limit = "512MB", threads = 1L),
    llave_ua = c("ANIO", "CCDD", "CCPP", "CCDI", "UPM", "ID_UA", "UA")
  )
  con <- abrir_duckdb(ruta_db = ruta_db, read_only = TRUE, cfg = cfg)
  on.exit(cerrar_duckdb(con), add = TRUE)
  cargar_vistas_armonizacion(con, raiz = here::here())
  list(
    ua = tibble::as_tibble(DBI::dbGetQuery(con, "SELECT * FROM v_tabla_ua")),
    cult = tibble::as_tibble(DBI::dbGetQuery(con, "SELECT * FROM v_superficie_cultivo")),
    tit = tibble::as_tibble(DBI::dbGetQuery(con, "SELECT * FROM v_titular_ua")),
    ins = tibble::as_tibble(DBI::dbGetQuery(con, "SELECT * FROM v_insumos_cap200e")),
    full = tibble::as_tibble(DBI::dbGetQuery(con, "SELECT * FROM v_cultivo_armonizado")),
    conf = auditar_conflictos_ua(con),
    corr = auditar_correcciones_43b(con)
  )
}
