# Etapa 50 (Paso 8): Explicabilidad TreeSHAP exacto + shapviz sobre LightGBM (Test 2025)
# Referencias: docs/DECISIONES_VARIABLES_ENA.md v1.2.6 (interpretación predictiva, no causal)
# Usa boosters nativos (.txt) y metadatos (.rds) generados en Etapa 42 sin reentrenar.

etiquetas_variables_shap <- function() {
  c(
    P104_SUP_ha = "Superficie total UA (ha)",
    NUM_PARCELAS = "Número de parcelas (UA)",
    P111_1 = "Tenencia propia (UA)",
    P204_TIPO = "Tipo de cultivo",
    P208 = "Conducción espacial",
    P212 = "Procedencia del agua (riego)",
    P213 = "Sistema de riego",
    P214 = "Semilla certificada",
    P236 = "Uso de abono (cultivo)",
    P238 = "Uso de fertilizantes (cultivo)",
    P240 = "Uso de plaguicidas (cultivo)",
    P301A_3 = "Rotación de cultivos (UA)",
    P701 = "Capacitación (últimos 3 años)",
    P704 = "Asistencia técnica (3 años)",
    P801 = "Asociatividad (UA)",
    P901 = "Crédito agrícola (12 meses)",
    P905 = "Seguro agropecuario",
    P1103 = "Sexo del titular",
    P1104_A = "Edad del titular (años)",
    P1105 = "Nivel educativo del titular",
    P1106 = "Lengua materna del titular",
    P101 = "Experiencia agrícola (años)",
    REGION = "Región natural",
    CCDD = "Departamento (CCDD)",
    P217_SUP_ha = "Superficie cosechada (ha)",
    PRODUCCION_KG = "Producción cosechada (kg)",
    P1001A_TOTAL = "Gasto agrícola real (S/)",
    P707_1 = "Uso de información de precios"
  )
}

interno_calcular_treeshap_lgb <- function(ruta_txt, ruta_meta, ruta_test, cfg, raiz) {
  checkmate::assert_file_exists(ruta_txt, access = "r")
  checkmate::assert_file_exists(ruta_meta, access = "r")
  meta <- readRDS(ruta_meta)
  mod <- lightgbm::lgb.load(ruta_txt)
  vars_info <- meta$vars_info

  con <- interno_duckdb_memoria(cfg)
  on.exit(cerrar_duckdb(con), add = TRUE)
  crear_vista_parquet(con, "v_sh_te", ruta_proyecto(ruta_test, raiz = raiz))
  cols <- unique(c(
    "ID_FILA_CULTIVO", "ANIO", "REGION", "CCDD", "P204_NOM", "PESO",
    "ORIENTACION_MERCADO", vars_info$vars
  ))
  df <- DBI::dbGetQuery(con, sprintf("SELECT %s FROM v_sh_te", paste(cols, collapse = ", ")))
  x_mat <- preparar_matriz_lgb(df, vars_info, meta$niveles_cat)

  # TreeSHAP exacto nativo de LightGBM (columnas 1..p = SHAP, col p+1 = baseline en log-odds)
  contrib <- stats::predict(mod, x_mat, type = "contrib")
  p <- ncol(x_mat)
  s_mat <- contrib[, seq_len(p), drop = FALSE]
  colnames(s_mat) <- vars_info$vars
  baseline <- as.numeric(contrib[1L, p + 1L])
  raw_margin <- as.numeric(stats::predict(mod, x_mat, type = "raw"))
  max_err <- max(abs(rowSums(s_mat) + baseline - raw_margin))
  if (max_err > 1e-3) {
    stop(sprintf("Invariante aditiva TreeSHAP violada: max_err=%.6f", max_err), call. = FALSE)
  }

  # Importancia global ponderada con PESO oficial intacto sobre TODO Test 2025
  vcfg <- yaml::read_yaml(ruta_proyecto(cfg$rutas$variables_yml, raiz = raiz))
  meta_v <- tibble::tibble(
    variable = vapply(vcfg$predictoras, `[[`, character(1L), "nombre"),
    bloque = vapply(vcfg$predictoras, `[[`, character(1L), "bloque"),
    nivel = vapply(vcfg$predictoras, `[[`, character(1L), "nivel")
  )
  etq_map <- etiquetas_variables_shap()
  w <- as.numeric(df$PESO)
  w_sum <- sum(w)
  abs_s <- abs(s_mat)
  imp_pond <- as.numeric(colSums(abs_s * w) / w_sum)
  imp_brut <- as.numeric(colMeans(abs_s))
  sd_pond <- vapply(seq_len(p), function(j) {
    mu <- sum(w * s_mat[, j]) / w_sum
    sqrt(sum(w * (s_mat[, j] - mu)^2) / w_sum)
  }, numeric(1L))

  tab_imp <- tibble::tibble(
    variable = vars_info$vars,
    etiqueta = unname(etq_map[vars_info$vars]),
    shap_abs_pond = imp_pond,
    shap_abs_bruto = imp_brut,
    pct_importancia_pond = 100 * imp_pond / sum(imp_pond),
    shap_sd_pond = sd_pond
  )
  tab_imp <- merge(tab_imp, meta_v, by = "variable", sort = FALSE)
  tab_imp <- tab_imp[order(-tab_imp$shap_abs_pond), ]
  tab_imp$ranking <- seq_len(nrow(tab_imp))

  prob_raw <- stats::plogis(raw_margin)
  prob_cal <- aplicar_calibracion(meta$calibracion, prob_raw)
  list(
    df = df, x_mat = x_mat, s_mat = s_mat, baseline = baseline,
    prob_cal = prob_cal, tab_imp = tab_imp, max_err_aditivo = max_err
  )
}

interno_casos_locales_shap <- function(sh_ea, etq_map) {
  df <- sh_ea$df
  p_cal <- sh_ea$prob_cal
  idx_m <- which(df$ORIENTACION_MERCADO == 1L & p_cal >= 0.80 & p_cal <= 0.90)
  if (length(idx_m) == 0L) idx_m <- which(df$ORIENTACION_MERCADO == 1L)
  i_merc <- idx_m[which.min(abs(p_cal[idx_m] - 0.85))]

  idx_a <- which(df$ORIENTACION_MERCADO == 0L & p_cal >= 0.10 & p_cal <= 0.20)
  if (length(idx_a) == 0L) idx_a <- which(df$ORIENTACION_MERCADO == 0L)
  i_auto <- idx_a[which.min(abs(p_cal[idx_a] - 0.15))]

  ids <- c(mercado = i_merc, autoconsumo = i_auto)
  tab_casos <- do.call(rbind, lapply(names(ids), function(nm) {
    ii <- ids[[nm]]
    vars <- colnames(sh_ea$s_mat)
    tibble::tibble(
      caso = nm,
      ID_FILA_CULTIVO = df$ID_FILA_CULTIVO[ii],
      P204_NOM = df$P204_NOM[ii],
      REGION = df$REGION[ii],
      CCDD = df$CCDD[ii],
      y_real = df$ORIENTACION_MERCADO[ii],
      prob_calibrada = p_cal[ii],
      baseline_logodds = sh_ea$baseline,
      variable = vars,
      etiqueta = unname(etq_map[vars]),
      valor_obs = as.character(df[ii, vars, drop = TRUE]),
      shap_logodds = as.numeric(sh_ea$s_mat[ii, ])
    )
  }))
  list(indices = ids, tabla = tab_casos)
}

# Orquestador principal de tablas TreeSHAP ponderadas y objeto muestra para figuras
calcular_shap_y_tablas <- function(rutas_eval_ea,
                                   rutas_eval_co,
                                   ruta_test,
                                   dir_out = NULL,
                                   n_muestra_plot = 12000L,
                                   cfg = NULL,
                                   raiz = here::here()) {
  checkmate::assert_character(rutas_eval_ea, min.len = 2L, any.missing = FALSE)
  checkmate::assert_character(rutas_eval_co, min.len = 2L, any.missing = FALSE)
  checkmate::assert_string(ruta_test, min.chars = 1L)
  checkmate::assert_count(n_muestra_plot, positive = TRUE)
  if (is.null(cfg)) cfg <- leer_config(raiz = raiz)

  base_dir <- if (is.null(dir_out)) {
    ruta_resultados("50_shap", raiz = raiz)
  } else {
    asegurar_directorio(ruta_proyecto(dir_out, raiz = raiz))
  }
  dir_tab <- asegurar_directorio(file.path(base_dir, "tablas"))

  txt_ea <- rutas_eval_ea[grepl("\\.txt$", rutas_eval_ea)][1L]
  rds_ea <- rutas_eval_ea[grepl("_meta\\.rds$", rutas_eval_ea)][1L]
  txt_co <- rutas_eval_co[grepl("\\.txt$", rutas_eval_co)][1L]
  rds_co <- rutas_eval_co[grepl("_meta\\.rds$", rutas_eval_co)][1L]

  sh_ea <- interno_calcular_treeshap_lgb(txt_ea, rds_ea, ruta_test, cfg, raiz)
  sh_co <- interno_calcular_treeshap_lgb(txt_co, rds_co, ruta_test, cfg, raiz)

  # Importancia Ex-Ante desagregada por Región natural (Costa / Sierra / Selva)
  reg_map <- catalogo_regiones_pe()
  etq_map <- etiquetas_variables_shap()
  tab_reg <- do.call(rbind, lapply(sort(unique(sh_ea$df$REGION)), function(rg) {
    idx <- sh_ea$df$REGION == rg
    wr <- as.numeric(sh_ea$df$PESO[idx])
    imp_r <- as.numeric(colSums(abs(sh_ea$s_mat[idx, , drop = FALSE]) * wr) / sum(wr))
    vars <- colnames(sh_ea$s_mat)
    df_r <- tibble::tibble(
      REGION = rg, region_nombre = unname(reg_map[as.character(rg)]),
      variable = vars, etiqueta = unname(etq_map[vars]),
      shap_abs_pond = imp_r, pct_importancia_pond = 100 * imp_r / sum(imp_r)
    )
    df_r <- df_r[order(-df_r$shap_abs_pond), ]
    df_r$ranking_region <- seq_len(nrow(df_r))
    df_r
  }))

  casos <- interno_casos_locales_shap(sh_ea, etq_map)

  # Muestra reproducible (semilla_global = 42) para gráficos shapviz sin saturar memoria/PDF
  n_tot <- nrow(sh_ea$s_mat)
  set.seed(as.integer(cfg$semilla_global))
  n_m <- min(as.integer(n_muestra_plot), n_tot)
  idx_m <- sort(sample.int(n_tot, size = n_m, replace = FALSE))
  vars_ea <- colnames(sh_ea$s_mat)
  etq_ea <- unname(etq_map[vars_ea])

  s_plot <- sh_ea$s_mat[idx_m, , drop = FALSE]
  x_plot <- as.data.frame(sh_ea$x_mat[idx_m, , drop = FALSE])
  colnames(s_plot) <- etq_ea
  colnames(x_plot) <- etq_ea

  idx_c <- unname(casos$indices)
  s_casos <- sh_ea$s_mat[idx_c, , drop = FALSE]
  x_casos <- as.data.frame(sh_ea$df[idx_c, vars_ea, drop = FALSE])
  colnames(s_casos) <- etq_ea
  colnames(x_casos) <- etq_ea

  obj_plot <- list(
    s_plot = s_plot, x_plot = x_plot, baseline = sh_ea$baseline,
    s_casos = s_casos, x_casos = x_casos,
    meta_casos = sh_ea$df[idx_c, c("ID_FILA_CULTIVO", "P204_NOM", "REGION", "ORIENTACION_MERCADO")],
    prob_casos = sh_ea$prob_cal[idx_c],
    top4_etq = sh_ea$tab_imp$etiqueta[seq_len(min(4L, nrow(sh_ea$tab_imp)))],
    max_err_ea = sh_ea$max_err_aditivo, max_err_co = sh_co$max_err_aditivo
  )

  f1 <- file.path(dir_tab, "50_tabla_shap_global_ex_ante.csv")
  f2 <- file.path(dir_tab, "50_tabla_shap_global_completo.csv")
  f3 <- file.path(dir_tab, "50_tabla_shap_por_region_ex_ante.csv")
  f4 <- file.path(dir_tab, "50_tabla_shap_casos_locales.csv")
  f5 <- file.path(base_dir, "50_shap_objeto_ex_ante.rds")

  utils::write.csv(sh_ea$tab_imp, f1, row.names = FALSE)
  utils::write.csv(sh_co$tab_imp, f2, row.names = FALSE)
  utils::write.csv(tab_reg, f3, row.names = FALSE)
  utils::write.csv(casos$tabla, f4, row.names = FALSE)
  saveRDS(obj_plot, f5)
  rm(sh_ea, sh_co)
  gc(verbose = FALSE)

  logger::log_info(
    "Etapa 50 SHAP OK (n={n_tot}, err_aditivo_ea={signif(obj_plot$max_err_ea, 3)}): ",
    "Top1 Ex-Ante={obj_plot$top4_etq[1L]}"
  )
  c(f1, f2, f3, f4, f5)
}
