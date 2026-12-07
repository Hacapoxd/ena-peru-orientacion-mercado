# Etapa 30 (Paso 6): EDA ponderado con diseño muestral complejo (survey) SOLO en Train
# Referencias: docs/DECISIONES_VARIABLES_ENA.md v1.2.4 (§6 diseño survey, §7 anti-fuga)
# ANTI-FUGA: solo lee ena_train.parquet (ANIO <= 2023); nunca accede a Valid 2024 ni Test 2025.

interno_cuantiles_ponderados <- function(x, w, probs = c(0.25, 0.5, 0.75)) {
  ok <- !is.na(x) & !is.na(w) & w > 0
  etq <- paste0("p", round(probs * 100))
  if (!any(ok)) return(stats::setNames(rep(NA_real_, length(probs)), etq))
  ord <- order(x[ok])
  xo <- x[ok][ord]
  cw <- cumsum(w[ok][ord]) / sum(w[ok])
  vals <- vapply(probs, function(p) xo[which(cw >= p)[1L]], numeric(1L))
  stats::setNames(vals, etq)
}

interno_cargar_train_eda <- function(ruta_train, cfg, raiz) {
  ruta_abs <- ruta_proyecto(ruta_train, raiz = raiz)
  checkmate::assert_file_exists(ruta_abs, access = "r")
  vars_cfg <- yaml::read_yaml(ruta_proyecto(cfg$rutas$variables_yml, raiz = raiz))
  meta_vars <- tibble::tibble(
    variable = vapply(vars_cfg$predictoras, `[[`, character(1L), "nombre"),
    bloque = vapply(vars_cfg$predictoras, `[[`, character(1L), "bloque"),
    nivel = vapply(vars_cfg$predictoras, `[[`, character(1L), "nivel"),
    tipo = vapply(vars_cfg$predictoras, `[[`, character(1L), "tipo")
  )

  con <- interno_duckdb_memoria(cfg)
  on.exit(cerrar_duckdb(con), add = TRUE)
  crear_vista_parquet(con, "v_eda_tr", ruta_abs)

  # Candado anti-fuga y validez de diseño muestral (DEC v1.2.4 §6-7)
  max_train <- max(as.integer(unlist(cfg$particion$principal$train)))
  chk <- DBI::dbGetQuery(con, paste(
    "SELECT MAX(ANIO) AS max_a, MIN(PESO) AS min_p,",
    "  SUM(CASE WHEN PESO IS NULL OR UPM_GRUPO IS NULL OR ORIENTACION_MERCADO IS NULL",
    "    THEN 1 ELSE 0 END) AS n_na_clave",
    "FROM v_eda_tr"
  ))
  if (is.na(chk$max_a) || chk$max_a > max_train) {
    stop(sprintf("Fuga detectada en EDA: ANIO max=%s > %d.", chk$max_a, max_train), call. = FALSE)
  }
  if (is.na(chk$min_p) || chk$min_p <= 0 || chk$n_na_clave > 0L) {
    stop("Diseño muestral inválido en Train: PESO <= 0 o NA en columnas clave.", call. = FALSE)
  }

  cols_base <- c("ANIO", "MARCO", "UPM_GRUPO", "PESO", "ORIENTACION_MERCADO", "P204_COD",
                 "P204_NOM")
  cols_sel <- unique(c(cols_base, meta_vars$variable))
  df <- DBI::dbGetQuery(con, sprintf("SELECT %s FROM v_eda_tr", paste(cols_sel, collapse = ", ")))
  cat_vars <- meta_vars$variable[meta_vars$tipo %in% c("categorica", "binaria")]
  for (v in cat_vars) df[[v]] <- factor(as.character(df[[v]]))
  dis <- survey::svydesign(
    ids = ~UPM_GRUPO, strata = ~ANIO, weights = ~PESO, data = df, nest = TRUE
  )
  list(df = df, dis = dis, meta_vars = meta_vars)
}

interno_tabla1_perfil <- function(df, dis, meta_vars) {
  dis_m1 <- subset(dis, ORIENTACION_MERCADO == 1L)
  dis_m0 <- subset(dis, ORIENTACION_MERCADO == 0L)
  idx_m1 <- df$ORIENTACION_MERCADO == 1L
  idx_m0 <- df$ORIENTACION_MERCADO == 0L

  filas <- lapply(seq_len(nrow(meta_vars)), function(i) {
    v <- meta_vars$variable[i]
    tp <- meta_vars$tipo[i]
    fml <- stats::as.formula(paste("~", v))

    if (tp %in% c("numerica", "entera")) {
      eg <- survey::svymean(fml, dis, na.rm = TRUE)
      e1 <- survey::svymean(fml, dis_m1, na.rm = TRUE)
      e0 <- survey::svymean(fml, dis_m0, na.rm = TRUE)
      qg <- interno_cuantiles_ponderados(df[[v]], df$PESO)
      q1 <- interno_cuantiles_ponderados(df[[v]][idx_m1], df$PESO[idx_m1])
      q0 <- interno_cuantiles_ponderados(df[[v]][idx_m0], df$PESO[idx_m0])
      pv <- tryCatch(
        as.numeric(survey::svyttest(
          stats::as.formula(paste(v, "~ ORIENTACION_MERCADO")), dis
        )$p.value),
        error = function(e) NA_real_
      )
      tibble::tibble(
        variable = v, bloque = meta_vars$bloque[i], nivel = meta_vars$nivel[i], tipo = tp,
        categoria = "media_y_cuantiles",
        est_global = as.numeric(stats::coef(eg)), se_global = as.numeric(survey::SE(eg)),
        est_mercado = as.numeric(stats::coef(e1)), se_mercado = as.numeric(survey::SE(e1)),
        est_autoconsumo = as.numeric(stats::coef(e0)), se_autoconsumo = as.numeric(survey::SE(e0)),
        p25_global = qg[["p25"]], p50_global = qg[["p50"]], p75_global = qg[["p75"]],
        p50_mercado = q1[["p50"]], p50_autoconsumo = q0[["p50"]],
        p_valor_diseno = pv
      )
    } else {
      eg <- survey::svymean(fml, dis, na.rm = TRUE)
      e1 <- survey::svymean(fml, dis_m1, na.rm = TRUE)
      e0 <- survey::svymean(fml, dis_m0, na.rm = TRUE)
      pv <- tryCatch(
        as.numeric(survey::svychisq(
          stats::as.formula(paste("~", v, "+ ORIENTACION_MERCADO")), dis
        )$p.value),
        error = function(e) NA_real_
      )
      lvs <- sub(paste0("^", v), "", names(stats::coef(eg)))
      tibble::tibble(
        variable = v, bloque = meta_vars$bloque[i], nivel = meta_vars$nivel[i], tipo = tp,
        categoria = lvs,
        est_global = as.numeric(stats::coef(eg)), se_global = as.numeric(survey::SE(eg)),
        est_mercado = as.numeric(stats::coef(e1)), se_mercado = as.numeric(survey::SE(e1)),
        est_autoconsumo = as.numeric(stats::coef(e0)), se_autoconsumo = as.numeric(survey::SE(e0)),
        p25_global = NA_real_, p50_global = NA_real_, p75_global = NA_real_,
        p50_mercado = NA_real_, p50_autoconsumo = NA_real_,
        p_valor_diseno = pv
      )
    }
  })
  do.call(rbind, filas)
}

interno_tablas_cortes_eda <- function(df, dis, meta_vars) {
  # Tabla 2: Serie temporal anual 2015-2023 + efecto de diseño Kish por año
  sv_a <- survey::svyby(
    ~ORIENTACION_MERCADO, ~ANIO, dis, survey::svymean, vartype = c("se", "ci")
  )
  anios_u <- sort(unique(df$ANIO))
  tab_serie <- do.call(rbind, lapply(anios_u, function(a) {
    sub_df <- df[df$ANIO == a, , drop = FALSE]
    w <- sub_df$PESO
    r <- sv_a[sv_a$ANIO == a, , drop = FALSE]
    tibble::tibble(
      ANIO = as.integer(a), MARCO = as.character(sub_df$MARCO[1L]),
      n_filas = nrow(sub_df), n_upms = length(unique(sub_df$UPM_GRUPO)),
      prevalencia_pond = r$ORIENTACION_MERCADO, se = r$se,
      ic95_inf = pmax(0, r$ci_l), ic95_sup = pmin(1, r$ci_u),
      deff_kish = 1 + (stats::sd(w) / mean(w))^2,
      peso_mediana = stats::median(w),
      peso_p99 = as.numeric(stats::quantile(w, 0.99)), peso_max = max(w)
    )
  }))

  # Tabla 3: Geografía (Región natural y 25 Departamentos)
  reg_map <- catalogo_regiones_pe()
  dep_map <- catalogo_departamentos_pe()
  sv_r <- survey::svyby(
    ~ORIENTACION_MERCADO, ~REGION, dis, survey::svymean, vartype = c("se", "ci")
  )
  tab_reg <- tibble::tibble(
    nivel_geo = "REGION", codigo = as.character(sv_r$REGION),
    nombre = unname(reg_map[as.character(sv_r$REGION)]),
    region_modal = unname(reg_map[as.character(sv_r$REGION)]),
    n_filas = as.integer(tapply(df$PESO, df$REGION, length)[as.character(sv_r$REGION)]),
    n_upms = as.integer(tapply(
      df$UPM_GRUPO, df$REGION, function(x) length(unique(x))
    )[as.character(sv_r$REGION)]),
    prevalencia_pond = sv_r$ORIENTACION_MERCADO, se = sv_r$se,
    ic95_inf = pmax(0, sv_r$ci_l), ic95_sup = pmin(1, sv_r$ci_u)
  )

  sv_d <- survey::svyby(
    ~ORIENTACION_MERCADO, ~CCDD, dis, survey::svymean, vartype = c("se", "ci")
  )
  cod_d <- as.character(sv_d$CCDD)
  reg_mod_d <- vapply(cod_d, function(cc) {
    sub_d <- df[as.character(df$CCDD) == cc, , drop = FALSE]
    ws <- tapply(sub_d$PESO, as.character(sub_d$REGION), sum)
    unname(reg_map[names(ws)[which.max(ws)]])
  }, character(1L))
  tab_dep <- tibble::tibble(
    nivel_geo = "CCDD", codigo = cod_d,
    nombre = dep_map$nombre[match(cod_d, dep_map$CCDD)],
    region_modal = reg_mod_d,
    n_filas = as.integer(tapply(df$PESO, as.character(df$CCDD), length)[cod_d]),
    n_upms = as.integer(tapply(
      df$UPM_GRUPO, as.character(df$CCDD), function(x) length(unique(x))
    )[cod_d]),
    prevalencia_pond = sv_d$ORIENTACION_MERCADO, se = sv_d$se,
    ic95_inf = pmax(0, sv_d$ci_l), ic95_sup = pmin(1, sv_d$ci_u)
  )
  tab_geo <- rbind(tab_reg, tab_dep)

  # Tabla 4: Top 15 cultivos por filas con IC95 survey
  cnt_c <- sort(table(df$P204_COD), decreasing = TRUE)
  top_cod <- names(utils::head(cnt_c, 15L))
  dis_top <- subset(dis, P204_COD %in% top_cod)
  sv_c <- survey::svyby(
    ~ORIENTACION_MERCADO, ~P204_COD, dis_top, survey::svymean, vartype = c("se", "ci")
  )
  nom_map <- tapply(df$P204_NOM, df$P204_COD, function(x) sort(unique(x))[1L])
  tab_top <- tibble::tibble(
    P204_COD = as.character(sv_c$P204_COD),
    P204_NOM = unname(nom_map[as.character(sv_c$P204_COD)]),
    n_filas = as.integer(cnt_c[as.character(sv_c$P204_COD)]),
    pct_filas = 100 * as.integer(cnt_c[as.character(sv_c$P204_COD)]) / nrow(df),
    prevalencia_pond = sv_c$ORIENTACION_MERCADO, se = sv_c$se,
    ic95_inf = pmax(0, sv_c$ci_l), ic95_sup = pmin(1, sv_c$ci_u)
  )
  tab_top <- tab_top[order(-tab_top$n_filas), ]

  # Tabla 5 y 6: Faltantes (28 predictoras) y Spearman (7 numéricas)
  w_tot <- sum(df$PESO)
  tab_na <- do.call(rbind, lapply(seq_len(nrow(meta_vars)), function(i) {
    v <- meta_vars$variable[i]
    is_m <- is.na(df[[v]])
    tibble::tibble(
      variable = v, bloque = meta_vars$bloque[i], nivel = meta_vars$nivel[i],
      tipo = meta_vars$tipo[i], n_na = sum(is_m),
      pct_na_bruto = 100 * mean(is_m),
      pct_na_pond = 100 * sum(df$PESO[is_m]) / w_tot,
      n_distintos = length(unique(df[[v]][!is_m]))
    )
  }))
  num_vars <- meta_vars$variable[meta_vars$tipo %in% c("numerica", "entera")]
  cor_sp <- stats::cor(df[, num_vars, drop = FALSE], use = "pairwise.complete.obs",
                       method = "spearman")
  tab_sp <- cbind(data.frame(variable = rownames(cor_sp), stringsAsFactors = FALSE),
                  as.data.frame(round(cor_sp, 4)))

  list(serie = tab_serie, geo = tab_geo, top15 = tab_top, faltantes = tab_na, spearman = tab_sp)
}

# Orquestador principal de tablas EDA ponderadas (DEC v1.2.4 §6)
generar_tablas_eda_train <- function(ruta_train,
                                     dir_out = NULL,
                                     cfg = NULL,
                                     raiz = here::here()) {
  checkmate::assert_string(ruta_train, min.chars = 1L)
  checkmate::assert_string(dir_out, min.chars = 1L, null.ok = TRUE)
  if (is.null(cfg)) cfg <- leer_config(raiz = raiz)

  dest_dir <- if (is.null(dir_out)) {
    ruta_resultados("30_eda", "tablas", raiz = raiz)
  } else {
    asegurar_directorio(ruta_proyecto(dir_out, raiz = raiz))
  }

  carga <- interno_cargar_train_eda(ruta_train, cfg = cfg, raiz = raiz)
  tab1 <- interno_tabla1_perfil(carga$df, carga$dis, carga$meta_vars)
  cortes <- interno_tablas_cortes_eda(carga$df, carga$dis, carga$meta_vars)

  rutas <- c(
    tabla1 = file.path(dest_dir, "30_tabla1_perfil_ponderado.csv"),
    tabla2 = file.path(dest_dir, "30_tabla2_serie_temporal.csv"),
    tabla3 = file.path(dest_dir, "30_tabla3_geografia.csv"),
    tabla4 = file.path(dest_dir, "30_tabla4_top15_cultivos.csv"),
    tabla5 = file.path(dest_dir, "30_tabla5_faltantes.csv"),
    tabla6 = file.path(dest_dir, "30_tabla6_spearman_numericas.csv")
  )
  utils::write.csv(tab1, rutas[["tabla1"]], row.names = FALSE)
  utils::write.csv(cortes$serie, rutas[["tabla2"]], row.names = FALSE)
  utils::write.csv(cortes$geo, rutas[["tabla3"]], row.names = FALSE)
  utils::write.csv(cortes$top15, rutas[["tabla4"]], row.names = FALSE)
  utils::write.csv(cortes$faltantes, rutas[["tabla5"]], row.names = FALSE)
  utils::write.csv(cortes$spearman, rutas[["tabla6"]], row.names = FALSE)

  logger::log_info(
    "Etapa 30 EDA tablas OK (n={nrow(carga$df)}, 28 predictoras): 6 tablas en {dest_dir}"
  )
  unname(rutas)
}
