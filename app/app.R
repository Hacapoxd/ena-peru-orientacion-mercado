# Dashboard Interactivo Shiny — ENA Perú 2015-2025 (Orientación al Mercado Agrícola)
# Autores: A. B. Flores Suaña, H. Capia Tintaya, D. C. Lopez Pajsi (FINESI — UNA Puno)
# Autocontenido (< 5 MB en app/data) y listo para publicar en Posit Connect Cloud.

suppressPackageStartupMessages({
  library(shiny)
  library(bslib)
  library(plotly)
  library(reactable)
  library(lightgbm)
  library(jsonlite)
})

# --- 1. Carga única de datos livianos y modelo real LightGBM Ex-Ante ---
leer_csv <- function(nombre) {
  utils::read.csv(file.path("data", nombre), stringsAsFactors = FALSE)
}

d_casc <- leer_csv("cascada_poblacion.csv")
d_ipc <- leer_csv("resumen_deflacion_p1001a.csv")
d_part <- leer_csv("resumen_particion.csv")
d_serie <- leer_csv("30_tabla2_serie_temporal.csv")
d_geo <- leer_csv("30_tabla3_geografia.csv")
d_top15 <- leer_csv("30_tabla4_top15_cultivos.csv")
d_test <- leer_csv("42_tabla_metricas_test2025.csv")
d_cmp <- leer_csv("42_tabla_comparaciones_pareadas.csv")
d_dec <- leer_csv("42_tabla_calibracion_deciles.csv")
d_sens <- leer_csv("43_tabla_sensibilidad_2023.csv")
d_del <- leer_csv("43_tabla_delta_sens_vs_principal.csv")
d_roc <- leer_csv("roc_curvas_test2025.csv")
d_sh_ea <- leer_csv("50_tabla_shap_global_ex_ante.csv")
d_sh_co <- leer_csv("50_tabla_shap_global_completo.csv")
d_sh_rg <- leer_csv("50_tabla_shap_por_region_ex_ante.csv")
d_sh_loc <- leer_csv("50_tabla_shap_casos_locales.csv")
d_sub <- leer_csv("60_tabla_subgrupos_test2025.csv")
d_tar <- leer_csv("targets_resumen.csv")

geojson_pe <- jsonlite::read_json("data/peru_departamental_simple.geojson", simplifyVector = FALSE)
lgb_mod <- lightgbm::lgb.load("data/lgb_ex_ante_modelo.txt")
lgb_meta <- readRDS("data/lgb_ex_ante_meta.rds")

# Paleta Okabe-Ito consistente con el paper IEEE
pal <- c(
  primario = "#0072B2", secundario = "#D55E00", mercado = "#009E73",
  acento = "#CC79A7", neutro = "#6B7280", navy = "#1E3A5F"
)

fmt_n <- function(x) format(round(as.numeric(x)), big.mark = ",", scientific = FALSE, trim = TRUE)
fmt_p <- function(x, d = 1) sprintf(paste0("%.", d, "f%%"), 100 * as.numeric(x))

get_m <- function(df_m, esc, mod, met, col = "estimado") {
  df_m[[col]][df_m$escenario == esc & df_m$modelo == mod & df_m$metrica == met][1L]
}

mk_react <- function(df, page_size = 10L, searchable = TRUE) {
  reactable::reactable(
    df, searchable = searchable, striped = TRUE, highlight = TRUE,
    bordered = TRUE, compact = TRUE, defaultPageSize = page_size,
    theme = reactable::reactableTheme(
      headerStyle = list(background = "#f1f5f9", color = "#0f172a", fontWeight = "600",
                         fontSize = "0.84rem"),
      cellStyle = list(fontSize = "0.83rem")
    )
  )
}

# Catálogo de departamentos (CCDD 01-25) para mapa y simulador
dep_df <- d_geo[d_geo$nivel_geo == "CCDD", , drop = FALSE]
dep_df$codigo <- sprintf("%02d", as.integer(dep_df$codigo))
dep_df <- dep_df[order(dep_df$nombre), ]
choices_ccdd <- stats::setNames(dep_df$codigo, paste0(dep_df$nombre, " (", dep_df$codigo, ")"))

etq_vars_ea <- stats::setNames(d_sh_ea$etiqueta, d_sh_ea$variable)

# Función exacta de inferencia + Platt + TreeSHAP para una fila simulada
predecir_simulador <- function(fila_df) {
  vi <- lgb_meta$vars_info
  lvs <- lgb_meta$niveles_cat
  m <- matrix(NA_real_, nrow = 1L, ncol = length(vi$vars))
  colnames(m) <- vi$vars
  for (v in vi$vars) {
    if (v %in% vi$cat_vars) {
      m[1L, v] <- as.numeric(match(as.character(fila_df[[v]]), lvs[[v]]))
    } else {
      m[1L, v] <- as.numeric(fila_df[[v]])
    }
  }
  p_raw <- as.numeric(stats::predict(lgb_mod, m))
  coefs <- lgb_meta$calibracion$coefs_platt
  lp <- stats::qlogis(min(max(p_raw, 1e-15), 1 - 1e-15))
  p_cal <- stats::plogis(unname(coefs[["(Intercept)"]]) + unname(coefs[["lp"]]) * lp)
  contrib <- as.numeric(stats::predict(lgb_mod, m, type = "contrib"))
  shap_v <- contrib[seq_along(vi$vars)]
  base_v <- contrib[length(vi$vars) + 1L]
  tab_sh <- data.frame(
    variable = vi$vars,
    etiqueta = unname(etq_vars_ea[vi$vars]),
    shap = shap_v,
    stringsAsFactors = FALSE
  )
  tab_sh <- tab_sh[order(-abs(tab_sh$shap)), ]
  list(
    p_raw = p_raw, p_cal = p_cal, umbral = lgb_meta$calibracion$umbral_f1,
    baseline = base_v, shap_df = tab_sh
  )
}

# KPIs estáticos verificados
tot_row <- d_casc[d_casc$ANIO == "TOTAL", ]
roc_lgb_ea <- get_m(d_test, "ex_ante", "lightgbm", "roc_auc")
ece_lgb_ea <- get_m(d_test, "ex_ante", "lightgbm", "ece_10")
roc_xgb_co <- get_m(d_test, "completo", "xgboost", "roc_auc")
ece_xgb_co <- get_m(d_test, "completo", "xgboost", "ece_10")

# --- 2. Interfaz de Usuario (bslib Bootstrap 5 moderno) ---
ui <- bslib::page_navbar(
  title = "ENA Perú 2015–2025 | Orientación al Mercado Agrícola",
  theme = bslib::bs_theme(
    version = 5, bootswatch = "flatly",
    primary = "#0072B2", secondary = "#009E73",
    base_font = bslib::font_google("Inter")
  ),
  fillable = FALSE,

  # ---- Pestaña 1: Mapa y Panorama Nacional ----
  bslib::nav_panel(
    title = "Mapa y Panorama EDA",
    bslib::layout_columns(
      col_widths = c(3, 3, 3, 3),
      bslib::value_box(
        title = "Universo Armonizado (F6)",
        value = fmt_n(tot_row$filas_f6),
        paste0(fmt_n(tot_row$uas_f6), " UAs (≤ 50 ha | 10 campañas)"),
        theme = "primary"
      ),
      bslib::value_box(
        title = "Mercado en Train (2015–2023)",
        value = "38.45%",
        "Costa 63.9% | Selva 56.1% | Sierra 30.1%",
        theme = "info"
      ),
      bslib::value_box(
        title = "LightGBM Ex-Ante (Test 2025)",
        value = sprintf("%.4f", roc_lgb_ea),
        paste0("ROC-AUC ponderado | ECE-10: ", fmt_p(ece_lgb_ea, 2)),
        theme = "success"
      ),
      bslib::value_box(
        title = "XGBoost Completo (Test 2025)",
        value = sprintf("%.4f", roc_xgb_co),
        paste0("28 variables | ECE-10: ", fmt_p(ece_xgb_co, 2)),
        theme = "dark"
      )
    ),
    bslib::layout_columns(
      col_widths = c(6, 6),
      bslib::card(
        bslib::card_header(
          "Mapa Interactivo del Perú: Orientación al Mercado por Departamento (Train 2015–2023)"
        ),
        bslib::layout_columns(
          col_widths = c(6, 6),
          shiny::selectInput(
            "eda_reg_filtro", "Filtrar por región modal:",
            choices = c("Todas las regiones" = "TODAS", "Costa", "Sierra", "Selva"),
            selected = "TODAS"
          ),
          shiny::helpText("Pasa el cursor sobre cualquier departamento para ver IC 95 %, UPMs y n.")
        ),
        plotly::plotlyOutput("plt_mapa_peru", height = "470px")
      ),
      bslib::card(
        bslib::card_header("Evolución Temporal 2015–2023 y Cambio de Marco (CENAGRO → MIDAGRI)"),
        shiny::radioButtons(
          "eda_metrica_serie", NULL, inline = TRUE,
          choices = c(
            "Orientación al mercado (% + IC 95%)" = "prev",
            "Efecto de diseño de Kish (deff)" = "deff"
          ),
          selected = "prev"
        ),
        plotly::plotlyOutput("plt_serie_temporal", height = "220px"),
        shiny::hr(),
        plotly::plotlyOutput("plt_top15_cultivos", height = "250px")
      )
    )
  ),

  # ---- Pestaña 2: Modelos y Validación Test 2025 ----
  bslib::nav_panel(
    title = "Modelos y Test 2025",
    bslib::layout_sidebar(
      sidebar = bslib::sidebar(
        title = "Filtros de Evaluación",
        width = 270,
        shiny::selectInput(
          "mod_escenario", "Escenario de variables:",
          choices = c("Ambos escenarios" = "ambos", "Ex-Ante (24 vars)" = "ex_ante",
                      "Completo (28 vars)" = "completo"),
          selected = "ambos"
        ),
        shiny::radioButtons(
          "mod_bloque", "Bloque de entrenamiento:",
          choices = c("Principal (2015–2023)" = "principal",
                      "Sensibilidad (solo 2023 NSEGM)" = "sens_2023"),
          selected = "principal"
        ),
        shiny::selectInput(
          "mod_cal_esc", "Calibración Platt (deciles):",
          choices = c("Ex-Ante (24 vars)" = "ex_ante", "Completo (28 vars)" = "completo"),
          selected = "ex_ante"
        ),
        shiny::hr(),
        shiny::p(
          class = "small text-muted",
          "Evaluación única fuera de tiempo sobre Test 2025 (151,783 cultivos; 8,778 UPMs NSEGM). ",
          "IC 95 % por bootstrap emparejado de UPM (B = 1,000)."
        )
      ),
      bslib::layout_columns(
        col_widths = c(6, 6),
        bslib::card(
          bslib::card_header("Curvas ROC Ponderadas (Test 2025)"),
          plotly::plotlyOutput("plt_roc", height = "340px")
        ),
        bslib::card(
          bslib::card_header("Calibración Probabilística Platt por Deciles (Test 2025)"),
          plotly::plotlyOutput("plt_calibracion", height = "340px")
        )
      ),
      bslib::layout_columns(
        col_widths = c(6, 6),
        bslib::card(
          bslib::card_header("Sensibilidad al Cambio de Marco (2015–2023 vs. solo 2023)"),
          plotly::plotlyOutput("plt_sensibilidad", height = "310px")
        ),
        bslib::card(
          bslib::card_header("Auditoría por Subgrupos — LightGBM Ex-Ante (Test 2025)"),
          plotly::plotlyOutput("plt_subgrupos", height = "310px")
        )
      ),
      bslib::card(
        bslib::card_header(
          "Tabla Maestra de Métricas Ponderadas y Contrastes Pareados (Test 2025)"
        ),
        bslib::navset_card_tab(
          bslib::nav_panel("Métricas Test 2025", reactable::reactableOutput("tab_metricas")),
          bslib::nav_panel("Contrastes Pareados UPM", reactable::reactableOutput("tab_pareadas")),
          bslib::nav_panel("Delta Sensibilidad 2023", reactable::reactableOutput("tab_delta_sens"))
        )
      )
    )
  ),

  # ---- Pestaña 3: Explicabilidad TreeSHAP ----
  bslib::nav_panel(
    title = "Explicabilidad TreeSHAP",
    bslib::layout_sidebar(
      sidebar = bslib::sidebar(
        title = "Opciones TreeSHAP",
        width = 270,
        shiny::radioButtons(
          "shap_esc", "Escenario LightGBM:",
          choices = c("Ex-Ante (24 vars)" = "ex_ante", "Completo (28 vars)" = "completo"),
          selected = "ex_ante"
        ),
        shiny::selectInput(
          "shap_nivel", "Filtrar nivel de variable:",
          choices = c("Todos" = "TODOS", "Cultivo", "UA", "Titular"),
          selected = "TODOS"
        ),
        shiny::sliderInput("shap_topk", "Número de variables a mostrar:", min = 6, max = 24,
                           value = 12, step = 2),
        shiny::hr(),
        shiny::selectInput(
          "shap_caso_local", "Caso real de Test 2025 (Waterfall):",
          choices = c(
            "Orientado a Mercado — Granado (p = 85.0%)" = "mercado",
            "Autoconsumo — Rye Grass (p = 15.0%)" = "autoconsumo"
          ),
          selected = "mercado"
        ),
        shiny::p(
          class = "small text-muted",
          "TreeSHAP exacto en escala log-odds sobre los 151,783 registros de Test 2025 ",
          "(error aditivo < 1.2e-13), ponderado por PESO oficial INEI."
        )
      ),
      bslib::layout_columns(
        col_widths = c(6, 6),
        bslib::card(
          bslib::card_header("Importancia Global TreeSHAP Ponderada"),
          plotly::plotlyOutput("plt_shap_global", height = "370px")
        ),
        bslib::card(
          bslib::card_header("Heterogeneidad Regional TreeSHAP (Costa vs. Sierra vs. Selva)"),
          plotly::plotlyOutput("plt_shap_regional", height = "370px")
        )
      ),
      bslib::card(
        bslib::card_header("Explicación Local Real (Waterfall TreeSHAP en Test 2025)"),
        plotly::plotlyOutput("plt_shap_local", height = "310px")
      )
    )
  ),

  # ---- Pestaña 4: Simulador Ex-Ante en Vivo ----
  bslib::nav_panel(
    title = "Simulador Ex-Ante en Vivo",
    bslib::layout_sidebar(
      sidebar = bslib::sidebar(
        title = "Perfil del Cultivo y Productor",
        width = 340,
        shiny::div(
          class = "d-flex flex-wrap gap-1 mb-2",
          shiny::actionButton("pre_costa", "Costa Comercial",
                              class = "btn-sm btn-outline-primary"),
          shiny::actionButton("pre_sierra", "Sierra Autocons.",
                              class = "btn-sm btn-outline-warning"),
          shiny::actionButton("pre_selva", "Selva Café",
                              class = "btn-sm btn-outline-success")
        ),
        bslib::layout_columns(
          col_widths = c(6, 6),
          shiny::selectInput("sim_region", "Región natural:",
                             choices = c("Costa" = "1", "Sierra" = "2", "Selva" = "3"),
                             selected = "2"),
          shiny::selectInput("sim_ccdd", "Departamento:", choices = choices_ccdd, selected = "21")
        ),
        shiny::selectInput(
          "sim_p204", "Tipo de cultivo (P204_TIPO):",
          choices = c("Transitorio (papa, maíz, arroz)" = "1",
                      "Permanente estacional (café, frutales)" = "2",
                      "Permanente continuo (alfalfa, pastos)" = "3"),
          selected = "1"
        ),
        bslib::layout_columns(
          col_widths = c(6, 6),
          shiny::selectInput("sim_p240", "Plaguicidas (P240):",
                             choices = c("Sí" = "1", "No" = "2"), selected = "1"),
          shiny::selectInput("sim_p238", "Fertilizantes (P238):",
                             choices = c("Sí" = "1", "No" = "2"), selected = "1")
        ),
        bslib::layout_columns(
          col_widths = c(6, 6),
          shiny::selectInput("sim_p208", "Conducción (P208):",
                             choices = c("Homogéneo" = "1", "Asociado" = "2",
                                         "Disperso" = "3", "Vergel" = "4"),
                             selected = "1"),
          shiny::selectInput("sim_p214", "Semilla cert. (P214):",
                             choices = c("No aplica (perm.)" = "0", "Certificada" = "1",
                                         "No certificada" = "2"),
                             selected = "2")
        ),
        bslib::layout_columns(
          col_widths = c(6, 6),
          shiny::selectInput("sim_p212", "Agua (P212):",
                             choices = c("Solo lluvia (secano)" = "1", "Río / canal" = "2",
                                         "Pozo / reservorio" = "3"),
                             selected = "1"),
          shiny::selectInput("sim_p236", "Abono org. (P236):",
                             choices = c("Sí" = "1", "No" = "2"), selected = "1")
        ),
        bslib::layout_columns(
          col_widths = c(6, 6),
          shiny::numericInput("sim_p104", "Sup. total UA (ha):", value = 2.5, min = 0.05,
                              max = 50, step = 0.5),
          shiny::numericInput("sim_parc", "N° parcelas:", value = 2, min = 1, max = 30, step = 1)
        ),
        bslib::accordion(
          open = FALSE,
          bslib::accordion_panel(
            "Servicios y perfil del titular (opcional)",
            bslib::layout_columns(
              col_widths = c(6, 6),
              shiny::selectInput("sim_p901", "Crédito 12m (P901):",
                                 choices = c("Sí" = "1", "No" = "2"), selected = "2"),
              shiny::selectInput("sim_p704", "Asist. téc. (P704):",
                                 choices = c("Sí" = "1", "No" = "2"), selected = "2")
            ),
            bslib::layout_columns(
              col_widths = c(6, 6),
              shiny::selectInput("sim_p701", "Capacitación (P701):",
                                 choices = c("Sí" = "1", "No" = "2"), selected = "2"),
              shiny::selectInput("sim_p801", "Asociado (P801):",
                                 choices = c("Sí" = "1", "No" = "2"), selected = "2")
            ),
            bslib::layout_columns(
              col_widths = c(6, 6),
              shiny::numericInput("sim_edad", "Edad titular:", value = 48, min = 18, max = 90),
              shiny::numericInput("sim_exp", "Experiencia (años):", value = 20, min = 0, max = 70)
            ),
            shiny::selectInput(
              "sim_edu", "Nivel educativo (P1105):",
              choices = c("Sin nivel" = "1", "Primaria" = "3", "Secundaria" = "5",
                          "Superior no univ." = "7", "Superior univ." = "9"),
              selected = "5"
            )
          )
        )
      ),
      shiny::uiOutput("sim_kpi_boxes"),
      bslib::card(
        bslib::card_header(
          "Explicación TreeSHAP en Tiempo Real: ¿Por qué el modelo asigna esta probabilidad?"
        ),
        plotly::plotlyOutput("plt_sim_shap", height = "410px"),
        bslib::card_footer(
          "Predicción generada en vivo con LightGBM Ex-Ante (lgb_07, 24 variables) + ",
          "recalibración logística ponderada de Platt ajustada en Valid 2024. ",
          "Interpretación estrictamente predictiva/asociativa, no causal."
        )
      )
    )
  ),

  # ---- Pestaña 5: Reproducibilidad y Descargas ----
  bslib::nav_panel(
    title = "Reproducibilidad y Descargas",
    bslib::card(
      bslib::card_header("Descargar Tablas Verificadas del Estudio (CSV)"),
      shiny::div(
        class = "d-flex flex-wrap gap-2",
        shiny::downloadButton("dl_test", "Métricas Test 2025 (.csv)", class = "btn-primary"),
        shiny::downloadButton("dl_geo", "Prevalencia por Departamento (.csv)",
                              class = "btn-outline-primary"),
        shiny::downloadButton("dl_shap", "Importancia TreeSHAP Ex-Ante (.csv)",
                              class = "btn-outline-success"),
        shiny::downloadButton("dl_sub", "Auditoría por Subgrupos (.csv)",
                              class = "btn-outline-secondary")
      )
    ),
    bslib::card(
      bslib::card_header("Auditoría del Pipeline Reproducible (targets + ENA 2015–2025)"),
      bslib::navset_card_tab(
        bslib::nav_panel("Cascada Poblacional F1–F6", reactable::reactableOutput("tab_cascada")),
        bslib::nav_panel("Deflactación IPC (P1001A)", reactable::reactableOutput("tab_ipc")),
        bslib::nav_panel("Pipeline targets (57 objetivos)",
                         reactable::reactableOutput("tab_targets")),
        bslib::nav_panel(
          "Créditos y Metodología",
          shiny::div(
            class = "p-3",
            shiny::h5(
              "Predicción Ex-Ante e Interpretabilidad de la Orientación al Mercado Agrícola"
            ),
            shiny::p(
              shiny::strong("Autores: "),
              "Anderson Brian Flores Suaña, Harrison Capia Tintaya y ",
              "Danny Christian Lopez Pajsi — ",
              "Facultad de Ingeniería Estadística e Informática (FINESI), ",
              "Universidad Nacional del Altiplano de Puno, Perú."
            ),
            shiny::p(
              shiny::strong("Fuente oficial: "),
              "Encuesta Nacional Agropecuaria (ENA) 2015–2025, INEI (10 campañas, sin 2020; ",
              "1,218,953 registros de cultivo en 272,494 UAs ≤ 50 ha)."
            ),
            shiny::p(
              shiny::strong("Reproducibilidad: "),
              "100 % R (DuckDB, targets, renv, survey, LightGBM, XGBoost, glmnet, TreeSHAP). ",
              "Semilla global = 42 | 57/57 targets sin errores | 472 aserciones testthat."
            )
          )
        )
      )
    )
  )
)

# --- 3. Lógica del Servidor ---
server <- function(input, output, session) {

  # ---- Pestaña 1: Mapa del Perú ----
  output$plt_mapa_peru <- plotly::renderPlotly({
    df <- dep_df
    if (input$eda_reg_filtro != "TODAS") {
      df <- df[df$region_modal == input$eda_reg_filtro, , drop = FALSE]
    }
    df$prev_pct <- round(100 * df$prevalencia_pond, 1)
    df$hover <- sprintf(
      paste0("<b>%s</b> (%s)<br>Región modal: %s<br>",
             "Mercado: <b>%.1f%%</b> [%.1f%%, %.1f%%]<br>n = %s | UPMs = %s"),
      df$nombre, df$codigo, df$region_modal,
      100 * df$prevalencia_pond, 100 * df$ic95_inf, 100 * df$ic95_sup,
      fmt_n(df$n_filas), fmt_n(df$n_upms)
    )
    plotly::plot_ly(
      data = df, type = "choropleth",
      geojson = geojson_pe, locations = ~codigo, z = ~prev_pct,
      featureidkey = "properties.FIRST_IDDP",
      text = ~hover, hoverinfo = "text",
      colorscale = list(c(0, "#f7fbff"), c(0.35, "#9ecae1"),
                        c(0.7, "#2171b5"), c(1, "#006837")),
      zmin = 0, zmax = 85,
      marker = list(line = list(color = "#ffffff", width = 0.8)),
      colorbar = list(title = "Mercado (%)", len = 0.72)
    ) |>
      plotly::layout(
        geo = list(
          fitbounds = "geojson", visible = FALSE,
          bgcolor = "rgba(0,0,0,0)"
        ),
        margin = list(l = 0, r = 0, t = 8, b = 0)
      )
  })

  # ---- Pestaña 1: Serie temporal ----
  output$plt_serie_temporal <- plotly::renderPlotly({
    df <- d_serie
    df$marco_lbl <- ifelse(df$MARCO == "CONGLOMERADO", "CENAGRO (2015–2022)", "MIDAGRI (2023)")
    if (input$eda_metrica_serie == "prev") {
      df$y_val <- 100 * df$prevalencia_pond
      df$err_up <- 100 * (df$ic95_sup - df$prevalencia_pond)
      df$err_lo <- 100 * (df$prevalencia_pond - df$ic95_inf)
      df$txt <- sprintf(
        "<b>%d</b> (%s)<br>Mercado: <b>%.1f%%</b> [%.1f%%, %.1f%%]<br>UPMs: %s | deff Kish: %.2f",
        df$ANIO, df$marco_lbl, df$y_val, 100 * df$ic95_inf, 100 * df$ic95_sup,
        fmt_n(df$n_upms), df$deff_kish
      )
      plotly::plot_ly(
        df, x = ~ANIO, y = ~y_val, color = ~marco_lbl,
        colors = c("CENAGRO (2015–2022)" = pal[["primario"]],
                   "MIDAGRI (2023)" = pal[["secundario"]]),
        type = "scatter", mode = "lines+markers",
        error_y = list(type = "data", symmetric = FALSE, array = ~err_up, arrayminus = ~err_lo),
        text = ~txt, hoverinfo = "text"
      ) |>
        plotly::layout(
          xaxis = list(title = "Año", dtick = 1),
          yaxis = list(title = "Mercado (%)", range = c(28, 52)),
          shapes = list(list(
            type = "line", x0 = 2022.5, x1 = 2022.5, y0 = 28, y1 = 52,
            line = list(dash = "dash", color = "#DC2626", width = 1.4)
          )),
          legend = list(orientation = "h", y = -0.28),
          margin = list(l = 48, r = 12, t = 10, b = 45)
        )
    } else {
      df$txt <- sprintf(
        "<b>%d</b> (%s)<br>deff Kish: <b>%.2f</b><br>Peso p99: %.1f | Máx: %.1f",
        df$ANIO, df$marco_lbl, df$deff_kish, df$peso_p99, df$peso_max
      )
      plotly::plot_ly(
        df, x = ~as.factor(ANIO), y = ~deff_kish, color = ~marco_lbl,
        colors = c("CENAGRO (2015–2022)" = pal[["primario"]],
                   "MIDAGRI (2023)" = pal[["secundario"]]),
        type = "bar", text = ~txt, hoverinfo = "text"
      ) |>
        plotly::layout(
          xaxis = list(title = "Año"),
          yaxis = list(title = "deff Kish (1 + CV²)"),
          legend = list(orientation = "h", y = -0.28),
          margin = list(l = 48, r = 12, t = 10, b = 45)
        )
    }
  })

  # ---- Pestaña 1: Top 15 cultivos ----
  output$plt_top15_cultivos <- plotly::renderPlotly({
    df <- d_top15[order(d_top15$prevalencia_pond), ]
    df$nom <- factor(df$P204_NOM, levels = df$P204_NOM)
    df$pct <- 100 * df$prevalencia_pond
    df$txt <- sprintf(
      "<b>%s</b><br>Mercado: <b>%.1f%%</b> [%.1f%%, %.1f%%]<br>n = %s (%.1f%% de Train)",
      df$P204_NOM, df$pct, 100 * df$ic95_inf, 100 * df$ic95_sup,
      fmt_n(df$n_filas), df$pct_filas
    )
    plotly::plot_ly(
      df, x = ~pct, y = ~nom, type = "bar", orientation = "h",
      marker = list(color = pal[["mercado"]]), text = ~txt, hoverinfo = "text"
    ) |>
      plotly::layout(
        title = list(text = "Top 15 Cultivos en Train (% Orientado al Mercado)",
                     font = list(size = 12)),
        xaxis = list(title = "Mercado (%)", range = c(0, 105)),
        yaxis = list(title = "", tickfont = list(size = 9.5)),
        margin = list(l = 145, r = 12, t = 30, b = 36)
      )
  })

  # ---- Pestaña 2: ROC ----
  output$plt_roc <- plotly::renderPlotly({
    df <- d_roc
    if (input$mod_escenario != "ambos") {
      df <- df[df$escenario == input$mod_escenario, , drop = FALSE]
    }
    esc_m <- c(ex_ante = "Ex-Ante", completo = "Completo")
    mod_m <- c(lightgbm = "LightGBM", xgboost = "XGBoost", elasticnet = "ElasticNet")
    df$serie <- paste0(unname(esc_m[df$escenario]), " — ", unname(mod_m[df$modelo]))
    cols_s <- c(
      "Ex-Ante — LightGBM" = pal[["mercado"]], "Ex-Ante — XGBoost" = pal[["primario"]],
      "Ex-Ante — ElasticNet" = pal[["secundario"]],
      "Completo — LightGBM" = "#065F46", "Completo — XGBoost" = "#1E3A5F",
      "Completo — ElasticNet" = "#9A3412"
    )
    p <- plotly::plot_ly()
    for (s in unique(df$serie)) {
      sub <- df[df$serie == s, ]
      is_co <- grepl("^Completo", s)
      p <- p |> plotly::add_trace(
        data = sub, x = ~fpr, y = ~tpr, name = s, type = "scatter", mode = "lines",
        line = list(color = cols_s[[s]], width = 2.2, dash = if (is_co) "dash" else "solid"),
        hovertemplate = paste0("<b>", s, "</b><br>FPR: %{x:.3f}<br>TPR: %{y:.3f}<extra></extra>")
      )
    }
    p |> plotly::layout(
      xaxis = list(title = "1 − Especificidad (FPR)", range = c(0, 1)),
      yaxis = list(title = "Sensibilidad (TPR)", range = c(0, 1)),
      shapes = list(list(type = "line", x0 = 0, y0 = 0, x1 = 1, y1 = 1,
                         line = list(dash = "dot", color = "#9CA3AF"))),
      legend = list(orientation = "h", y = -0.25, font = list(size = 10)),
      margin = list(l = 48, r = 10, t = 10, b = 60)
    )
  })

  # ---- Pestaña 2: Calibración Platt ----
  output$plt_calibracion <- plotly::renderPlotly({
    df <- d_dec[d_dec$escenario == input$mod_cal_esc, , drop = FALSE]
    mod_m <- c(lightgbm = "LightGBM", xgboost = "XGBoost", elasticnet = "ElasticNet")
    df$mod_lbl <- unname(mod_m[df$modelo])
    df$p_pct <- 100 * df$prob_media_pond
    df$y_pct <- 100 * df$tasa_obs_pond
    df$txt <- sprintf(
      "<b>%s — Decil %d</b><br>Predicho: %.1f%%<br>Observado: %.1f%%<br>n = %s",
      df$mod_lbl, df$decil, df$p_pct, df$y_pct, fmt_n(df$n_filas)
    )
    plotly::plot_ly(
      df, x = ~p_pct, y = ~y_pct, color = ~mod_lbl,
      colors = c("LightGBM" = pal[["mercado"]], "XGBoost" = pal[["primario"]],
                 "ElasticNet" = pal[["secundario"]]),
      type = "scatter", mode = "lines+markers", text = ~txt, hoverinfo = "text"
    ) |>
      plotly::layout(
        xaxis = list(title = "Probabilidad predicha media (%)", range = c(0, 100)),
        yaxis = list(title = "Tasa observada de mercado (%)", range = c(0, 100)),
        shapes = list(list(type = "line", x0 = 0, y0 = 0, x1 = 100, y1 = 100,
                           line = list(dash = "dash", color = "#9CA3AF"))),
        legend = list(orientation = "h", y = -0.25),
        margin = list(l = 48, r = 10, t = 10, b = 60)
      )
  })

  # ---- Pestaña 2: Sensibilidad 2023 ----
  output$plt_sensibilidad <- plotly::renderPlotly({
    df <- rbind(d_test, d_sens)
    df <- df[df$metrica == "roc_auc", , drop = FALSE]
    esc_m <- c(ex_ante = "Ex-Ante", completo = "Completo")
    mod_m <- c(lightgbm = "LightGBM", xgboost = "XGBoost", elasticnet = "ElasticNet")
    df$blq <- ifelse(df$bloque == "principal", "Principal (2015–2023)", "Sensibilidad (2023)")
    df$etq <- paste0(unname(esc_m[df$escenario]), " — ", unname(mod_m[df$modelo]))
    df$err_hi <- df$ic95_sup - df$estimado
    df$err_lo <- df$estimado - df$ic95_inf
    df$txt <- sprintf("<b>%s</b><br>%s<br>ROC-AUC: <b>%.4f</b> [%.4f, %.4f]",
                      df$etq, df$blq, df$estimado, df$ic95_inf, df$ic95_sup)
    plotly::plot_ly(
      df, x = ~estimado, y = ~etq, color = ~blq,
      colors = c("Principal (2015–2023)" = pal[["primario"]],
                 "Sensibilidad (2023)" = pal[["secundario"]]),
      type = "scatter", mode = "markers", marker = list(size = 9),
      error_x = list(type = "data", symmetric = FALSE, array = ~err_hi, arrayminus = ~err_lo),
      text = ~txt, hoverinfo = "text"
    ) |>
      plotly::layout(
        xaxis = list(title = "ROC-AUC ponderado en Test 2025 (IC 95 % UPM)"),
        yaxis = list(title = ""),
        legend = list(orientation = "h", y = -0.26),
        margin = list(l = 145, r = 12, t = 10, b = 55)
      )
  })

  # ---- Pestaña 2: Subgrupos ----
  output$plt_subgrupos <- plotly::renderPlotly({
    df <- d_sub[d_sub$metrica == "roc_auc" & d_sub$dimension != "Global", , drop = FALSE]
    df$etq <- factor(df$subgrupo, levels = rev(df$subgrupo))
    df$err_hi <- df$ic95_sup - df$estimado
    df$err_lo <- df$estimado - df$ic95_inf
    df$txt <- sprintf(
      "<b>%s</b> (%s)<br>ROC-AUC: <b>%.4f</b> [%.4f, %.4f]<br>Prev: %.1f%% | n = %s",
      df$subgrupo, df$dimension, df$estimado, df$ic95_inf, df$ic95_sup,
      100 * df$prev_real_pond, fmt_n(df$n_filas)
    )
    plotly::plot_ly(
      df, x = ~estimado, y = ~etq, color = ~dimension,
      colors = c("Región natural" = pal[["primario"]], "Tipo de cultivo" = pal[["mercado"]]),
      type = "scatter", mode = "markers", marker = list(size = 10),
      error_x = list(type = "data", symmetric = FALSE, array = ~err_hi, arrayminus = ~err_lo),
      text = ~txt, hoverinfo = "text"
    ) |>
      plotly::layout(
        xaxis = list(title = "ROC-AUC ponderado (IC 95 % UPM)", range = c(0.76, 0.90)),
        yaxis = list(title = ""),
        legend = list(orientation = "h", y = -0.26),
        margin = list(l = 145, r = 12, t = 10, b = 55)
      )
  })

  # ---- Pestaña 2: Tablas ----
  output$tab_metricas <- reactable::renderReactable({
    src <- if (input$mod_bloque == "principal") d_test else d_sens
    escs <- if (input$mod_escenario == "ambos") c("ex_ante", "completo") else input$mod_escenario
    mods <- c("lightgbm", "xgboost", "elasticnet")
    rows <- list()
    for (es in escs) {
      for (mo in mods) {
        s <- src[src$escenario == es & src$modelo == mo, ]
        if (nrow(s) == 0L) next
        ic_s <- function(met) {
          sprintf("%.4f [%.4f, %.4f]", get_m(src, es, mo, met),
                  get_m(src, es, mo, met, "ic95_inf"), get_m(src, es, mo, met, "ic95_sup"))
        }
        rows[[length(rows) + 1L]] <- data.frame(
          Escenario = ifelse(es == "ex_ante", "Ex-Ante (24)", "Completo (28)"),
          Modelo = mo,
          ROC_AUC = ic_s("roc_auc"),
          PR_AUC = ic_s("pr_auc"),
          Log_Loss = ic_s("log_loss"),
          Brier = sprintf("%.4f", get_m(src, es, mo, "brier")),
          F1 = sprintf("%.4f (τ=%.2f)", get_m(src, es, mo, "f1"), s$umbral_f1[1L]),
          ECE_10 = fmt_p(get_m(src, es, mo, "ece_10"), 2),
          stringsAsFactors = FALSE
        )
      }
    }
    mk_react(do.call(rbind, rows), page_size = 6L, searchable = FALSE)
  })

  output$tab_pareadas <- reactable::renderReactable({
    df <- data.frame(
      Modelo_A = d_cmp$modelo_a, Modelo_B = d_cmp$modelo_b, Metrica = d_cmp$metrica,
      Delta = sprintf("%+.4f", d_cmp$delta_media),
      IC95 = sprintf("[%+.4f, %+.4f]", d_cmp$ic95_inf, d_cmp$ic95_sup),
      Sig = ifelse(d_cmp$significativo_95, "Sí (p < 0.05)", "Empate"),
      stringsAsFactors = FALSE
    )
    mk_react(df, page_size = 10L)
  })

  output$tab_delta_sens <- reactable::renderReactable({
    df <- data.frame(
      Escenario = d_del$escenario, Modelo = d_del$modelo, Metrica = d_del$metrica,
      Principal = sprintf("%.4f", d_del$est_principal),
      Sens2023 = sprintf("%.4f", d_del$est_sens2023),
      Delta = sprintf("%+.4f", d_del$delta_sens_menos_princ),
      IC95 = sprintf("[%+.4f, %+.4f]", d_del$ic95_inf, d_del$ic95_sup),
      Sig = ifelse(d_del$diferencia_sig_95, "Sí", "No"),
      stringsAsFactors = FALSE
    )
    mk_react(df, page_size = 10L)
  })

  # ---- Pestaña 3: TreeSHAP ----
  output$plt_shap_global <- plotly::renderPlotly({
    df <- if (input$shap_esc == "ex_ante") d_sh_ea else d_sh_co
    if (input$shap_nivel != "TODOS") df <- df[df$nivel == input$shap_nivel, , drop = FALSE]
    df <- utils::head(df[order(-df$shap_abs_pond), ], input$shap_topk)
    df <- df[order(df$shap_abs_pond), ]
    df$etq <- factor(df$etiqueta, levels = df$etiqueta)
    df$txt <- sprintf("<b>%s</b> (%s)<br>Media |SHAP|: <b>%.4f</b><br>Participación: %.1f%%",
                      df$etiqueta, df$nivel, df$shap_abs_pond, df$pct_importancia_pond)
    plotly::plot_ly(
      df, x = ~shap_abs_pond, y = ~etq, color = ~nivel,
      colors = c("Cultivo" = pal[["mercado"]], "UA" = pal[["primario"]],
                 "Titular" = pal[["secundario"]]),
      type = "bar", orientation = "h", text = ~txt, hoverinfo = "text"
    ) |>
      plotly::layout(
        xaxis = list(title = "Media ponderada de |SHAP| (log-odds)"),
        yaxis = list(title = "", tickfont = list(size = 10)),
        legend = list(orientation = "h", y = -0.22),
        margin = list(l = 175, r = 15, t = 10, b = 50)
      )
  })

  output$plt_shap_regional <- plotly::renderPlotly({
    top8 <- utils::head(d_sh_ea[order(-d_sh_ea$shap_abs_pond), ], 8L)
    df <- d_sh_rg[d_sh_rg$variable %in% top8$variable, , drop = FALSE]
    df$etq <- factor(df$etiqueta, levels = rev(top8$etiqueta))
    df$txt <- sprintf(
      "<b>%s — %s</b><br>Participación regional: <b>%.1f%%</b><br>Media |SHAP|: %.3f",
                      df$region_nombre, df$etiqueta, df$pct_importancia_pond, df$shap_abs_pond)
    plotly::plot_ly(
      df, x = ~pct_importancia_pond, y = ~etq, color = ~region_nombre,
      symbol = ~region_nombre, symbols = c("circle", "triangle-up", "square"),
      colors = c("Costa" = pal[["primario"]], "Sierra" = pal[["secundario"]],
                 "Selva" = pal[["mercado"]]),
      type = "scatter", mode = "markers", marker = list(size = 10),
      text = ~txt, hoverinfo = "text"
    ) |>
      plotly::layout(
        xaxis = list(title = "Participación en TreeSHAP regional (%)", range = c(0, 22)),
        yaxis = list(title = "", tickfont = list(size = 10)),
        legend = list(orientation = "h", y = -0.22),
        margin = list(l = 175, r = 15, t = 10, b = 50)
      )
  })

  output$plt_shap_local <- plotly::renderPlotly({
    df <- d_sh_loc[d_sh_loc$caso == input$shap_caso_local, , drop = FALSE]
    df <- utils::head(df[order(-abs(df$shap_logodds)), ], 10L)
    df <- df[order(df$shap_logodds), ]
    df$lbl <- factor(paste0(df$etiqueta, " = ", df$valor_obs),
                     levels = paste0(df$etiqueta, " = ", df$valor_obs))
    df$dir <- ifelse(df$shap_logodds >= 0, "Empuja a Mercado (+)", "Empuja a Autoconsumo (−)")
    plotly::plot_ly(
      df, x = ~shap_logodds, y = ~lbl, color = ~dir,
      colors = c("Empuja a Mercado (+)" = pal[["mercado"]],
                 "Empuja a Autoconsumo (−)" = pal[["secundario"]]),
      type = "bar", orientation = "h",
      hovertemplate = "<b>%{y}</b><br>SHAP: %{x:+.4f} log-odds<extra></extra>"
    ) |>
      plotly::layout(
        xaxis = list(title = "Contribución TreeSHAP (log-odds)"),
        yaxis = list(title = "", tickfont = list(size = 10)),
        legend = list(orientation = "h", y = -0.24),
        margin = list(l = 235, r = 15, t = 10, b = 50)
      )
  })

  # ---- Pestaña 4: Simulador Ex-Ante en Vivo ----
  shiny::observeEvent(input$pre_costa, {
    shiny::updateSelectInput(session, "sim_region", selected = "1")
    shiny::updateSelectInput(session, "sim_ccdd", selected = "14")
    shiny::updateSelectInput(session, "sim_p204", selected = "1")
    shiny::updateSelectInput(session, "sim_p240", selected = "1")
    shiny::updateSelectInput(session, "sim_p238", selected = "1")
    shiny::updateSelectInput(session, "sim_p208", selected = "1")
    shiny::updateSelectInput(session, "sim_p214", selected = "1")
    shiny::updateSelectInput(session, "sim_p212", selected = "2")
    shiny::updateNumericInput(session, "sim_p104", value = 5.0)
  })

  shiny::observeEvent(input$pre_sierra, {
    shiny::updateSelectInput(session, "sim_region", selected = "2")
    shiny::updateSelectInput(session, "sim_ccdd", selected = "21")
    shiny::updateSelectInput(session, "sim_p204", selected = "3")
    shiny::updateSelectInput(session, "sim_p240", selected = "2")
    shiny::updateSelectInput(session, "sim_p238", selected = "2")
    shiny::updateSelectInput(session, "sim_p208", selected = "2")
    shiny::updateSelectInput(session, "sim_p214", selected = "0")
    shiny::updateSelectInput(session, "sim_p212", selected = "1")
    shiny::updateNumericInput(session, "sim_p104", value = 1.2)
  })

  shiny::observeEvent(input$pre_selva, {
    shiny::updateSelectInput(session, "sim_region", selected = "3")
    shiny::updateSelectInput(session, "sim_ccdd", selected = "22")
    shiny::updateSelectInput(session, "sim_p204", selected = "2")
    shiny::updateSelectInput(session, "sim_p240", selected = "1")
    shiny::updateSelectInput(session, "sim_p238", selected = "1")
    shiny::updateSelectInput(session, "sim_p208", selected = "1")
    shiny::updateSelectInput(session, "sim_p214", selected = "0")
    shiny::updateSelectInput(session, "sim_p212", selected = "1")
    shiny::updateNumericInput(session, "sim_p104", value = 6.0)
  })

  sim_res <- shiny::reactive({
    p213_val <- if (input$sim_p212 == "1") "0" else "1"
    fila <- data.frame(
      P104_SUP_ha = as.numeric(input$sim_p104),
      NUM_PARCELAS = as.integer(input$sim_parc),
      P111_1 = "1",
      P204_TIPO = input$sim_p204,
      P208 = input$sim_p208,
      P212 = input$sim_p212,
      P213 = p213_val,
      P214 = input$sim_p214,
      P236 = input$sim_p236,
      P238 = input$sim_p238,
      P240 = input$sim_p240,
      P301A_3 = "2",
      P701 = input$sim_p701,
      P704 = input$sim_p704,
      P801 = input$sim_p801,
      P901 = input$sim_p901,
      P905 = "2",
      P1103 = "1",
      P1104_A = as.numeric(input$sim_edad),
      P1105 = input$sim_edu,
      P1106 = "1",
      P101 = as.numeric(input$sim_exp),
      REGION = input$sim_region,
      CCDD = input$sim_ccdd,
      stringsAsFactors = FALSE
    )
    predecir_simulador(fila)
  })

  output$sim_kpi_boxes <- shiny::renderUI({
    r <- sim_res()
    es_merc <- r$p_cal >= r$umbral
    bslib::layout_columns(
      col_widths = c(4, 4, 4),
      bslib::value_box(
        title = "Probabilidad Calibrada (Mercado)",
        value = fmt_p(r$p_cal, 1),
        paste0("Cruda: ", fmt_p(r$p_raw, 1), " → Platt Valid 2024"),
        theme = if (es_merc) "success" else "warning"
      ),
      bslib::value_box(
        title = "Clasificación (τ* = 0.30)",
        value = if (es_merc) "Orientado al Mercado" else "Riesgo Autoconsumo",
        "Umbral óptimo F1 ponderado",
        theme = if (es_merc) "primary" else "secondary"
      ),
      bslib::value_box(
        title = "Principal Impulsor TreeSHAP",
        value = r$shap_df$etiqueta[1L],
        sprintf("Contribución: %+.3f log-odds", r$shap_df$shap[1L]),
        theme = "info"
      )
    )
  })

  output$plt_sim_shap <- plotly::renderPlotly({
    r <- sim_res()
    top10 <- utils::head(r$shap_df, 10L)
    top10 <- top10[order(top10$shap), ]
    top10$etq <- factor(top10$etiqueta, levels = top10$etiqueta)
    top10$dir <- ifelse(top10$shap >= 0, "Aumenta prob. Mercado (+)",
                        "Empuja a Autoconsumo (−)")
    plotly::plot_ly(
      top10, x = ~shap, y = ~etq, color = ~dir,
      colors = c("Aumenta prob. Mercado (+)" = pal[["mercado"]],
                 "Empuja a Autoconsumo (−)" = pal[["secundario"]]),
      type = "bar", orientation = "h",
      hovertemplate = "<b>%{y}</b><br>SHAP: %{x:+.4f} log-odds<extra></extra>"
    ) |>
      plotly::layout(
        xaxis = list(title = "Contribución exacta TreeSHAP (log-odds)"),
        yaxis = list(title = "", tickfont = list(size = 10.5)),
        legend = list(orientation = "h", y = -0.20),
        margin = list(l = 195, r = 15, t = 12, b = 50)
      )
  })

  # ---- Pestaña 5: Reproducibilidad y Descargas ----
  output$tab_cascada <- reactable::renderReactable({
    df <- data.frame(
      Campana = d_casc$ANIO,
      Filas_F1_F4 = fmt_n(d_casc$filas_f1_f4),
      Filas_Final_F6 = fmt_n(d_casc$filas_f6),
      UAs_Final_F6 = fmt_n(d_casc$uas_f6),
      Excluidas_F6 = fmt_n(d_casc$filas_excluidas_f6),
      Retencion = sprintf("%.2f%%", d_casc$pct_filas_retenidas),
      stringsAsFactors = FALSE
    )
    mk_react(df, page_size = 12L, searchable = FALSE)
  })

  output$tab_ipc <- reactable::renderReactable({
    df <- data.frame(
      Campana = d_ipc$ANIO,
      Deflactor = sprintf("%.4f", d_ipc$deflactor_base_dic2021),
      Mediana_Nominal = fmt_n(d_ipc$mediana_nominal),
      Mediana_Real_Dic21 = fmt_n(d_ipc$mediana_real_dic2021),
      stringsAsFactors = FALSE
    )
    mk_react(df, page_size = 12L, searchable = FALSE)
  })

  output$tab_targets <- reactable::renderReactable({
    df <- data.frame(
      Target = d_tar$name, Formato = d_tar$format,
      Duracion_s = ifelse(is.na(d_tar$seconds), "—", sprintf("%.1f", d_tar$seconds)),
      Estado = d_tar$estado, stringsAsFactors = FALSE
    )
    mk_react(df, page_size = 12L, searchable = TRUE)
  })

  output$dl_test <- shiny::downloadHandler(
    filename = function() "ena_metricas_test2025.csv",
    content = function(file) utils::write.csv(d_test, file, row.names = FALSE)
  )
  output$dl_geo <- shiny::downloadHandler(
    filename = function() "ena_prevalencia_departamentos.csv",
    content = function(file) utils::write.csv(d_geo, file, row.names = FALSE)
  )
  output$dl_shap <- shiny::downloadHandler(
    filename = function() "ena_treeshap_ex_ante.csv",
    content = function(file) utils::write.csv(d_sh_ea, file, row.names = FALSE)
  )
  output$dl_sub <- shiny::downloadHandler(
    filename = function() "ena_subgrupos_test2025.csv",
    content = function(file) utils::write.csv(d_sub, file, row.names = FALSE)
  )
}

shiny::shinyApp(ui = ui, server = server)
