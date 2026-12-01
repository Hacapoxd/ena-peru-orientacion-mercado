# ==============================================================================
# PROYECTO: Ciencia de Datos - Encuesta Nacional Agropecuaria (ENA 2015-2025)
# SCRIPT:   00_config_y_utils.R
# OBJETIVO: Unica fuente de verdad (Single Source of Truth) para el esquema de
#           variables, deflactor monetario IPC Peru (2015-2025), etiquetas
#           oficiales INEI 2025, rutas relativas, constantes de particion y
#           funciones utilitarias compartidas (DRY).
# NOTA:     Cargado automaticamente por `_targets.R` via `tar_source("R")`.
#           Contiene unicamente constantes, listas y funciones puras.
# ==============================================================================

# ------------------------------------------------------------------------------
# 1. ESQUEMA MAESTRO DE VARIABLES (29 VARIABLES DEL ESTUDIO)
#    27 predictoras (X) + 1 objetivo (Y) + 1 indice temporal (ANIO) = 29
# ------------------------------------------------------------------------------

TARGET_VAR <- "ORIENTACION_MERCADO"

# Indice temporal exclusivo para particion Out-of-Time y auditoria;
# PROHIBIDO incluirlo en VARS_PREDICTORAS.
INDEX_TEMPORAL <- "ANIO"

# Variables numericas limpias producidas por R/02_construir_variables_y_consolidar.R
VARS_NUMERICAS <- c(
  "P104_SUP_ha",
  "P217_SUP_ha",
  "PRODUCCION_KG",
  "NUM_PARCELAS",
  "P1001A_TOTAL",
  "P1104_A",
  "P101"
)

# Variables categoricas limpias (EXCLUYE explicitamente P212, P213 y ESTRATO)
VARS_CATEGORICAS <- c(
  "P111_1",
  "P204_TIPO",
  "P208",
  "P214",
  "P236",
  "P238",
  "P240",
  "P301A_3",
  "P701",
  "P704",
  "P707_1",
  "P801",
  "P901",
  "P905",
  "P1103",
  "P1105",
  "P1106",
  "REGION",
  "CCDD",
  "CODIGO"
)

# Vector maestro de 27 variables predictoras (orden canonico del estudio)
VARS_PREDICTORAS <- c(
  "P104_SUP_ha", "P217_SUP_ha", "PRODUCCION_KG", "NUM_PARCELAS", "P111_1",
  "P204_TIPO", "P208", "P214", "P236", "P238", "P240", "P301A_3",
  "P701", "P704", "P707_1", "P801", "P901", "P905", "P1001A_TOTAL",
  "P1103", "P1104_A", "P1105", "P1106", "P101", "REGION", "CCDD", "CODIGO"
)

# Subclasificacion de categoricas binarias y multiclase (centralizada desde Script 05)
VARS_BIN_12 <- c(
  "P236", "P238", "P240", "P301A_3",
  "P701", "P704", "P707_1", "P801",
  "P901", "P905", "CODIGO"
)

VARS_BIN_01 <- c("P111_1")

VARS_MULTICLASE <- setdiff(VARS_CATEGORICAS, c(VARS_BIN_12, VARS_BIN_01))

# Variables contemporaneas / post-cosecha excluidas del modelo Ex-Ante:
# - PRODUCCION_KG: produccion total efectivamente cosechada (post-cosecha)
# - P217_SUP_ha:   superficie efectivamente cosechada (post-cosecha)
# - P707_1:        uso de informacion de precios de venta (simultanea a la venta)
# - P1001A_TOTAL:  gasto monetario acumulado en la campana (contemporaneo)
VARS_CONTEMPORANEAS <- c("PRODUCCION_KG", "P217_SUP_ha", "P707_1", "P1001A_TOTAL")
VARS_EX_ANTE <- setdiff(VARS_PREDICTORAS, VARS_CONTEMPORANEAS)

# Metadatos muestrales y de trazabilidad (NO son predictoras):
# - ESTRATO: conservado solo para analisis de diseno muestral (fuera de X)
# - NSEGM:   unidad primaria de muestreo / conglomerado para bootstrap real
METADATOS_MUESTRALES <- c(
  "LLAVE_UA",
  "ANIO",
  "ESTRATO",
  "NSEGM",
  "FACTOR_PRODUCTOR"
)

# Columnas de auditoria conservadas en el Parquet (NO son predictoras):
# - P219_EQUIV_KG:        peso unitario en kg de la unidad declarada (factor de conversion)
# - P1001A_TOTAL_NOMINAL: gasto agricola nominal original (soles corrientes)
COLS_AUDITORIA_PARQUET <- c(
  "LLAVE_UA_SIN_ANIO",
  "P219_EQUIV_KG",
  "P1001A_TOTAL_NOMINAL"
)

# Variables prohibidas en X por diseno metodologico y rigor cientifico
VARS_PROHIBIDAS_X <- c("P212", "P213", "ESTRATO", "ANIO", "P219_EQUIV_KG")

# Validacion interna automatica del esquema maestro y blindaje Ex-Ante
stopifnot(
  length(VARS_PREDICTORAS) == 27L,
  length(unique(VARS_PREDICTORAS)) == 27L,
  setequal(c(VARS_NUMERICAS, VARS_CATEGORICAS), VARS_PREDICTORAS),
  length(intersect(VARS_NUMERICAS, VARS_CATEGORICAS)) == 0L,
  !any(VARS_PROHIBIDAS_X %in% VARS_PREDICTORAS),
  !(TARGET_VAR %in% VARS_PREDICTORAS),
  all(c(VARS_BIN_12, VARS_BIN_01) %in% VARS_CATEGORICAS),
  all(VARS_EX_ANTE %in% VARS_PREDICTORAS),
  !any(VARS_CONTEMPORANEAS %in% VARS_EX_ANTE),
  !any(c("PRODUCCION_KG", "P219_EQUIV_KG", "P217_SUP_ha") %in% VARS_EX_ANTE)
)

# ------------------------------------------------------------------------------
# 2. DEFLACTOR MONETARIO IPC PERU (2015-2025, BASE PROMEDIO ANUAL 2021 = 100)
# ------------------------------------------------------------------------------
# Fuente: Indice de Precios al Consumidor (IPC) promedio anual de Peru
#         (INEI / BCRP, serie historica reescalada a promedio anual 2021 = 100.00).
# Nota:   2015-2024 corresponden a promedios anuales observados INEI/BCRP;
#         2025 corresponde al promedio anual consolidado/preliminar BCRP-INEI.
IPC_PERU_2015_2025 <- c(
  "2015" = 84.88,
  "2016" = 87.93,
  "2017" = 90.39,
  "2018" = 91.58,
  "2019" = 93.54,
  "2020" = 95.25,
  "2021" = 100.00,
  "2022" = 107.87,
  "2023" = 114.63,
  "2024" = 117.35,
  "2025" = 119.46
)

#' Deflactar montos nominales en soles a soles constantes de un anio base
#'
#' @param monto     Vector numerico con montos nominales en soles (S/).
#' @param anio      Vector numerico/entero/caracter con el anio correspondiente.
#' @param anio_base Anio base de referencia para soles constantes (defecto: 2021).
#' @param ipc       Vector nombrado de indices IPC anuales (defecto: IPC_PERU_2015_2025).
#' @return Vector numerico en soles constantes del `anio_base`, preservando `NA`.
deflactar_soles <- function(monto, anio, anio_base = 2021L, ipc = IPC_PERU_2015_2025) {
  clave_base <- as.character(as.integer(anio_base))
  if (length(clave_base) != 1L || is.na(clave_base) || !(clave_base %in% names(ipc))) {
    stop(sprintf("`anio_base` invalido: '%s'. Anios disponibles: %s.",
                 as.character(anio_base), paste(names(ipc), collapse = ", ")))
  }

  monto_num <- as.numeric(monto)
  anio_chr  <- as.character(as.integer(anio))

  n_m <- length(monto_num)
  n_a <- length(anio_chr)
  if (n_a == 1L && n_m > 1L) {
    anio_chr <- rep(anio_chr, n_m)
  } else if (n_m == 1L && n_a > 1L) {
    monto_num <- rep(monto_num, n_a)
  } else if (n_m != n_a) {
    stop(sprintf("Longitudes incompatibles: `monto` (%d) vs `anio` (%d).", n_m, n_a))
  }

  anios_obs <- unique(anio_chr[!is.na(anio_chr)])
  anios_inv <- setdiff(anios_obs, names(ipc))
  if (length(anios_inv) > 0L) {
    stop(sprintf("Anios fuera de rango del IPC: %s. Rango valido: %s.",
                 paste(anios_inv, collapse = ", "), paste(range(as.integer(names(ipc))), collapse = "-")))
  }

  ipc_obs <- unname(ipc[anio_chr])
  out <- monto_num * (unname(ipc[[clave_base]]) / ipc_obs)
  out[is.na(monto_num) | is.na(anio_chr)] <- NA_real_
  out
}

# ------------------------------------------------------------------------------
# 3. ETIQUETAS OFICIALES INEI 2025, RUTAS RELATIVAS Y CONSTANTES DE PARTICION
# ------------------------------------------------------------------------------

ETIQUETAS_INEI <- list(
  REGION = c(
    "1" = "Costa",
    "2" = "Sierra",
    "3" = "Selva"
  ),
  P204_TIPO = c(
    "1" = "Transitorio",
    "2" = "Permanente estacional",
    "3" = "Permanente continua"
  ),
  P208 = c(
    "1" = "Homogéneo",
    "2" = "Asociado",
    "3" = "Disperso",
    "4" = "Vergel / huerto"
  ),
  P214 = c(
    "0" = "No aplica (Cultivo permanente)",
    "1" = "Semilla certificada",
    "2" = "Semilla no certificada"
  ),
  CODIGO = c(
    "1" = "Persona Natural",
    "2" = "Empresa Agropecuaria"
  ),
  P1103 = c(
    "0" = "No aplica (Empresa)",
    "1" = "Hombre",
    "2" = "Mujer"
  ),
  P1105 = c(
    "0"  = "No aplica (Empresa)",
    "1"  = "Sin nivel",
    "2"  = "Educación inicial",
    "3"  = "Primaria incompleta",
    "4"  = "Primaria completa",
    "5"  = "Secundaria incompleta",
    "6"  = "Secundaria completa",
    "7"  = "Superior no univ. incompleta",
    "8"  = "Superior no univ. completa",
    "9"  = "Superior univ. incompleta",
    "10" = "Superior univ. completa"
  ),
  P1106 = c(
    "0" = "No aplica (Empresa)",
    "1" = "Quechua",
    "2" = "Aimara",
    "3" = "Otra lengua nativa",
    "4" = "Castellano",
    "5" = "Portugués",
    "6" = "Otra lengua extranjera",
    "7" = "Es sordomudo/a o mudo/a"
  ),
  CCDD = c(
    "1"  = "Amazonas",
    "2"  = "Áncash",
    "3"  = "Apurímac",
    "4"  = "Arequipa",
    "5"  = "Ayacucho",
    "6"  = "Cajamarca",
    "7"  = "Callao",
    "8"  = "Cusco",
    "9"  = "Huancavelica",
    "10" = "Huánuco",
    "11" = "Ica",
    "12" = "Junín",
    "13" = "La Libertad",
    "14" = "Lambayeque",
    "15" = "Lima",
    "16" = "Loreto",
    "17" = "Madre de Dios",
    "18" = "Moquegua",
    "19" = "Pasco",
    "20" = "Piura",
    "21" = "Puno",
    "22" = "San Martín",
    "23" = "Tacna",
    "24" = "Tumbes",
    "25" = "Ucayali"
  ),
  BIN_12 = c(
    "1" = "Sí",
    "2" = "No"
  ),
  BIN_01 = c(
    "0" = "No",
    "1" = "Sí"
  )
)

# Nombres legibles para tablas y graficos del articulo cientifico (27 predictoras)
ETIQUETAS_VARIABLES <- c(
  P104_SUP_ha   = "Superficie total de la UA (ha)",
  P217_SUP_ha   = "Superficie cosechada del cultivo (ha)",
  PRODUCCION_KG = "Producción total cosechada (kg)",
  NUM_PARCELAS  = "Número de parcelas",
  P111_1        = "Tenencia propia de parcela",
  P204_TIPO     = "Tipo de cultivo",
  P208          = "Forma de conducción del cultivo",
  P214          = "Uso de semilla certificada",
  P236          = "Uso de abono orgánico",
  P238          = "Uso de fertilizantes químicos",
  P240          = "Uso de plaguicidas",
  P301A_3       = "Rotación de cultivos",
  P701          = "Capacitación agropecuaria (3 años)",
  P704          = "Asistencia técnica agropecuaria (3 años)",
  P707_1        = "Uso de información de precios de venta",
  P801          = "Asociatividad (cooperativa/comité)",
  P901          = "Solicitud de crédito agropecuario",
  P905          = "Seguro agropecuario",
  P1001A_TOTAL  = "Gastos monetarios agrícolas (S/ 2021)",
  P1103         = "Sexo del productor titular",
  P1104_A       = "Edad del productor titular (años)",
  P1105         = "Nivel educativo del titular",
  P1106         = "Lengua materna del titular",
  P101          = "Experiencia agrícola independiente (años)",
  REGION        = "Región natural",
  CCDD          = "Departamento",
  CODIGO        = "Condición jurídica del productor"
)

stopifnot(
  length(ETIQUETAS_VARIABLES) == length(VARS_PREDICTORAS),
  setequal(names(ETIQUETAS_VARIABLES), VARS_PREDICTORAS)
)

# Rutas relativas estandar del proyecto
RUTAS_PROYECTO <- list(
  raw_14_24          = "data/raw/ENA_2014_2024.csv",
  raw_2025           = "data/raw/ENA_2025_consolidado.csv",
  duckdb             = "data/processed/ENA_2015_2025.duckdb",
  parquet_modelo     = "data/processed/dataset_modelo_2015_2025.parquet",
  diccionario_modelo = "docs/diccionario_variables_modelo_limpio.csv",
  split_rds          = "data/processed/split_temporal_preparado.rds",
  preds_rds          = "data/processed/predicciones_evaluacion.rds",
  datos_graficos_rds = "data/processed/datos_para_graficos.rds",
  dir_exploracion    = "results/04_exploracion",
  dir_evaluacion     = "results/07_evaluacion",
  dir_resultados     = "results/08_resultados",
  dir_modelos        = "models",
  modelo_full        = "models/modelo_lightgbm_completo.txt",
  modelo_exante      = "models/modelo_lightgbm_ex_ante.txt",
  qmd_reporte        = "reports/reporte_ena_2015_2025.qmd"
)

# Constantes de particion temporal, segmentacion y reproducibilidad
ANIOS_TRAIN       <- 2015L:2023L
ANIO_VALID        <- 2024L
ANIO_TEST         <- 2025L
UMBRALES_SEGMENTO <- c(0.15, 0.70)
SEMILLA_GLOBAL    <- 2025L

# ------------------------------------------------------------------------------
# 4. FUNCIONES UTILITARIAS COMPARTIDAS (DRY)
# ------------------------------------------------------------------------------

#' Resolver una ruta desde un vector nombrado de targets o cadena simple
#'
#' @param x     Vector de caracteres (nombrado o no) retornado por un target.
#' @param clave Nombre opcional de la entrada deseada en `x`.
#' @return Cadena escalar con la ruta seleccionada.
resolver_ruta <- function(x, clave = NULL) {
  if (!is.character(x) || length(x) == 0L) {
    stop("`x` debe ser un vector de caracteres no vacio.")
  }
  if (length(x) > 1L && !is.null(clave) && !is.null(names(x)) && clave %in% names(x)) {
    return(unname(x[[clave]]))
  }
  unname(x[1L])
}

#' Calcular metricas exactas de clasificacion binaria (ponderadas o muestrales)
#'
#' Calcula ROC-AUC trapezoidal sobre probabilidades unicas (libre de sesgo por
#' empates), Average Precision exacta (PR_AUC), LogLoss, Brier Score y metricas
#' de matriz de confusion. Soporta pesos muestrales (e.g. `FACTOR_PRODUCTOR`).
#'
#' @param y_true Vector binario (0/1) observado.
#' @param y_prob Vector numerico de probabilidades predichas en [0, 1].
#' @param umbral Umbral de decision para clasificacion binaria (defecto: 0.5).
#' @param pesos  Vector numerico opcional de pesos positivos (defecto: NULL).
#' @return `data.frame` de 1 fila con 15 metricas estandarizadas.
calcular_metricas_binarias <- function(y_true, y_prob, umbral = 0.5, pesos = NULL) {
  y_true <- as.numeric(y_true)
  y_prob <- as.numeric(y_prob)
  w <- if (is.null(pesos)) rep(1.0, length(y_true)) else as.numeric(pesos)

  ok <- !is.na(y_true) & !is.na(y_prob) & !is.na(w) & w > 0
  y_true <- y_true[ok]
  y_prob <- y_prob[ok]
  w      <- w[ok]

  if (length(y_true) == 0L) {
    stop("No hay observaciones validas para calcular metricas binarias.")
  }

  # Curvas exactas agrupando probabilidades unicas (inmune a empates)
  ord <- order(y_prob, decreasing = TRUE)
  p_s <- y_prob[ord]
  y_s <- y_true[ord]
  w_s <- w[ord]

  cambio  <- c(TRUE, diff(p_s) != 0)
  grp     <- cumsum(cambio)
  pos_w   <- as.numeric(rowsum(w_s * y_s, grp, reorder = FALSE))
  neg_w   <- as.numeric(rowsum(w_s * (1 - y_s), grp, reorder = FALSE))
  tp_cum  <- cumsum(pos_w)
  fp_cum  <- cumsum(neg_w)
  tot_pos <- sum(pos_w)
  tot_neg <- sum(neg_w)

  if (tot_pos > 0 && tot_neg > 0) {
    tpr     <- tp_cum / tot_pos
    fpr     <- fp_cum / tot_neg
    prec_c  <- tp_cum / (tp_cum + fp_cum)
    auc_roc <- sum(diff(c(0, fpr)) * (c(0, tpr[-length(tpr)]) + tpr) / 2)
    pr_auc  <- sum(diff(c(0, tpr)) * prec_c)
  } else {
    auc_roc <- NA_real_
    pr_auc  <- NA_real_
  }

  # Matriz de confusion ponderada / muestral
  pred <- as.integer(y_prob >= umbral)
  tp   <- sum(w * (pred == 1L & y_true == 1L))
  tn   <- sum(w * (pred == 0L & y_true == 0L))
  fp   <- sum(w * (pred == 1L & y_true == 0L))
  fn   <- sum(w * (pred == 0L & y_true == 1L))
  wt   <- tp + tn + fp + fn

  acc  <- if (wt > 0) (tp + tn) / wt else NA_real_
  prec <- if ((tp + fp) > 0) tp / (tp + fp) else 0.0
  sens <- if ((tp + fn) > 0) tp / (tp + fn) else 0.0
  esp  <- if ((tn + fp) > 0) tn / (tn + fp) else 0.0
  f1   <- if ((prec + sens) > 0) 2 * prec * sens / (prec + sens) else 0.0

  denom_mcc <- sqrt((tp + fp) * (tp + fn) * (tn + fp) * (tn + fn))
  mcc <- if (denom_mcc > 0) (tp * tn - fp * fn) / denom_mcc else 0.0

  # Metricas probabilisticas propias
  eps     <- 1e-15
  p_clip  <- pmin(pmax(y_prob, eps), 1 - eps)
  logloss <- -sum(w * (y_true * log(p_clip) + (1 - y_true) * log(1 - p_clip))) / wt
  brier   <- sum(w * ((y_prob - y_true)^2)) / wt

  data.frame(
    AUC_ROC       = auc_roc,
    PR_AUC        = pr_auc,
    LogLoss       = logloss,
    Brier         = brier,
    Umbral        = as.numeric(umbral),
    TP            = tp,
    TN            = tn,
    FP            = fp,
    FN            = fn,
    Accuracy      = acc,
    Precision     = prec,
    Sensibilidad  = sens,
    Especificidad = esp,
    F1            = f1,
    MCC           = mcc,
    stringsAsFactors = FALSE
  )
}

# Paleta uniforme de publicacion (centralizada para Scripts 06 y 08)
PALETA_PUBLICACION <- c(
  primario    = "#1B4F72",
  secundario  = "#2874A6",
  positivo    = "#1E8449",
  positivo_cl = "#27AE60",
  alerta      = "#C0392B",
  negativo    = "#D35400",
  acento      = "#E67E22",
  ambar       = "#F39C12",
  claro       = "#5DADE2",
  neutro      = "#7F8C8D",
  gris_claro  = "#95A5A6",
  texto       = "#1B2631",
  subtitulo   = "#4D5656",
  ejes        = "#2C3E50"
)

#' Tema ggplot2 limpio y consistente para figuras cientificas y ejecutivas
#'
#' @param base_size Tamano base de tipografia en puntos (defecto: 11).
#' @return Objeto `theme` de `ggplot2`.
tema_publicacion <- function(base_size = 11) {
  ggplot2::theme_minimal(base_size = base_size) +
    ggplot2::theme(
      plot.title       = ggplot2::element_text(face = "bold", size = base_size + 1.5, color = PALETA_PUBLICACION[["texto"]]),
      plot.subtitle    = ggplot2::element_text(size = base_size - 1.2, color = PALETA_PUBLICACION[["subtitulo"]], margin = ggplot2::margin(b = 7)),
      plot.caption     = ggplot2::element_text(size = base_size - 2.5, color = PALETA_PUBLICACION[["neutro"]], hjust = 1),
      axis.title       = ggplot2::element_text(face = "bold", size = base_size - 0.8, color = PALETA_PUBLICACION[["texto"]]),
      axis.text        = ggplot2::element_text(size = base_size - 2.0, color = PALETA_PUBLICACION[["ejes"]]),
      panel.grid.minor = ggplot2::element_blank(),
      legend.position  = "bottom",
      legend.title     = ggplot2::element_text(face = "bold", size = base_size - 1.8),
      strip.text       = ggplot2::element_text(face = "bold", size = base_size - 0.4, color = PALETA_PUBLICACION[["primario"]]),
      plot.background  = ggplot2::element_rect(fill = "white", color = NA),
      panel.background = ggplot2::element_rect(fill = "white", color = NA)
    )
}
