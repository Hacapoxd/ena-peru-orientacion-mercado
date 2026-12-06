# Utilidades reutilizables de validación de datos con checkmate y pointblank
# Referencias: docs/DECISIONES_VARIABLES_ENA.md (v1.1) y docs/CONTEXTO_PROYECTO_ENA.md (§7.1)

# --- Helpers internos compartidos (cero duplicación) -------------------------

interno_assert_columna <- function(datos, columna) {
  checkmate::assert_data_frame(datos)
  checkmate::assert_string(columna, min.chars = 1L)
  checkmate::assert_choice(columna, names(datos))
  invisible(TRUE)
}

interno_res_validacion <- function(regla, columna, n_filas, n_fallos,
                                   detalle = "", detener = FALSE,
                                   agente = NULL, extra = list()) {
  ok <- identical(as.integer(n_fallos), 0L)
  res <- c(
    list(
      ok = ok, regla = regla, columna = columna,
      n_filas = as.integer(n_filas), n_fallos = as.integer(n_fallos),
      detalle = detalle, agente = agente
    ),
    extra
  )
  if (!ok && isTRUE(detener)) {
    stop(sprintf("Validación fallida [%s] en '%s': %s", regla, columna, detalle), call. = FALSE)
  }
  res
}

interno_fallos_pointblank <- function(agente) {
  vset <- agente$validation_set
  if (is.null(vset) || nrow(vset) == 0L) {
    return(0L)
  }
  as.integer(sum(vset$n_failed, na.rm = TRUE))
}

# --- 1. Validación de rango numérico -----------------------------------------

# Valida rango numérico de una columna con pointblank (ej. P1104_A 15-100, DEC §4.1-#19)
validar_rango <- function(datos, columna, min = -Inf, max = Inf,
                          permitir_na = TRUE, exclusivo_min = FALSE, detener = FALSE) {
  interno_assert_columna(datos, columna)
  checkmate::assert_number(min)
  checkmate::assert_number(max, lower = min)
  checkmate::assert_flag(permitir_na)
  checkmate::assert_flag(exclusivo_min)
  checkmate::assert_flag(detener)
  checkmate::assert_numeric(datos[[columna]])

  agente <- pointblank::create_agent(tbl = datos)
  if (is.finite(min) && is.finite(max)) {
    agente <- pointblank::col_vals_between(
      agente, columns = tidyselect::all_of(columna),
      left = min, right = max, inclusive = c(!exclusivo_min, TRUE), na_pass = permitir_na
    )
  } else if (is.finite(min)) {
    fn_cmp <- if (exclusivo_min) pointblank::col_vals_gt else pointblank::col_vals_gte
    agente <- fn_cmp(
      agente, columns = tidyselect::all_of(columna), value = min, na_pass = permitir_na
    )
  } else if (is.finite(max)) {
    agente <- pointblank::col_vals_lte(
      agente, columns = tidyselect::all_of(columna), value = max, na_pass = permitir_na
    )
  } else if (!permitir_na) {
    agente <- pointblank::col_vals_not_null(agente, columns = tidyselect::all_of(columna))
  }

  agente <- pointblank::interrogate(agente, progress = FALSE)
  n_fallos <- interno_fallos_pointblank(agente)
  op_min <- if (exclusivo_min) "(" else "["
  detalle <- sprintf("Rango esperado %s%s, %s]; fallos = %d", op_min, min, max, n_fallos)

  interno_res_validacion("rango", columna, nrow(datos), n_fallos, detalle, detener, agente)
}

# --- 2. Validación de valores permitidos -------------------------------------

# Valida pertenencia a un conjunto cerrado (ej. P208 en {1,2,3,4}, DEC §4.1-#5)
validar_valores_permitidos <- function(datos, columna, valores,
                                       permitir_na = TRUE, detener = FALSE) {
  interno_assert_columna(datos, columna)
  checkmate::assert_atomic_vector(valores, min.len = 1L, any.missing = FALSE)
  checkmate::assert_flag(permitir_na)
  checkmate::assert_flag(detener)

  conjunto <- if (permitir_na) c(valores, NA) else valores
  agente <- pointblank::create_agent(tbl = datos)
  agente <- pointblank::col_vals_in_set(
    agente, columns = tidyselect::all_of(columna), set = conjunto
  )
  agente <- pointblank::interrogate(agente, progress = FALSE)
  n_fallos <- interno_fallos_pointblank(agente)

  vec <- datos[[columna]]
  invalidos <- unique(vec[!is.na(vec) & !(vec %in% valores)])
  sufijo <- if (length(invalidos) > 0L) {
    paste0("; no permitidos: ", paste(utils::head(invalidos, 5L), collapse = ", "))
  } else {
    ""
  }
  detalle <- sprintf("Fallos = %d%s", n_fallos, sufijo)

  interno_res_validacion(
    "valores_permitidos", columna, nrow(datos), n_fallos, detalle, detener, agente
  )
}

# --- 3. Validación de % de NA por año (incluye NA estructural, DEC §4) -------

# Evalúa % de NA anual respetando años de NA estructural sin imputar (DEC §4)
validar_na_por_anio <- function(datos, columna, col_anio = "ANIO", max_pct_na = 1,
                                anios_na_estructural = integer(0),
                                exigir_100_estructural = TRUE, detener = FALSE) {
  interno_assert_columna(datos, columna)
  checkmate::assert_string(col_anio, min.chars = 1L)
  checkmate::assert_choice(col_anio, names(datos))
  checkmate::assert_number(max_pct_na, lower = 0, upper = 1)
  checkmate::assert_integerish(anios_na_estructural, any.missing = FALSE, null.ok = TRUE)
  checkmate::assert_flag(exigir_100_estructural)
  checkmate::assert_flag(detener)

  anios_unicos <- sort(unique(datos[[col_anio]]))
  anios_est <- if (is.null(anios_na_estructural)) integer(0) else as.integer(anios_na_estructural)

  filas_res <- lapply(anios_unicos, function(anio) {
    sub_vec <- datos[[columna]][datos[[col_anio]] == anio]
    n_tot <- length(sub_vec)
    n_na <- sum(is.na(sub_vec))
    pct_na <- if (n_tot > 0L) n_na / n_tot else 0
    es_est <- as.integer(anio) %in% anios_est
    cumple <- if (es_est) {
      if (exigir_100_estructural) n_na == n_tot else TRUE
    } else {
      pct_na <= max_pct_na
    }
    tibble::tibble(
      anio = as.integer(anio), n_filas = as.integer(n_tot), n_na = as.integer(n_na),
      pct_na = pct_na, es_na_estructural = es_est, cumple = cumple
    )
  })

  resumen <- if (length(filas_res) > 0L) {
    do.call(rbind, filas_res)
  } else {
    tibble::tibble(
      anio = integer(0), n_filas = integer(0), n_na = integer(0),
      pct_na = numeric(0), es_na_estructural = logical(0), cumple = logical(0)
    )
  }

  anios_fallidos <- resumen$anio[!resumen$cumple]
  n_fallos <- length(anios_fallidos)
  detalle <- if (n_fallos == 0L) {
    sprintf("Todos los años (%d) cumplen política de NA (max = %.2f)", nrow(resumen), max_pct_na)
  } else {
    sprintf(
      "Años fuera de política de NA: %s (max = %.2f)",
      paste(anios_fallidos, collapse = ", "), max_pct_na
    )
  }

  interno_res_validacion(
    "na_por_anio", columna, nrow(datos), n_fallos, detalle, detener,
    extra = list(resumen_anual = resumen)
  )
}

# --- 4. Validación de llaves únicas (DEC §4) ---------------------------------

# Valida unicidad de llaves compuestas con pointblank (ej. llave UA, DEC §4)
validar_llaves_unicas <- function(datos, columnas_llave,
                                  permitir_na_llave = FALSE, detener = FALSE) {
  checkmate::assert_data_frame(datos)
  checkmate::assert_character(columnas_llave, min.len = 1L, any.missing = FALSE, unique = TRUE)
  checkmate::assert_subset(columnas_llave, names(datos))
  checkmate::assert_flag(permitir_na_llave)
  checkmate::assert_flag(detener)

  agente <- pointblank::create_agent(tbl = datos)
  agente <- pointblank::rows_distinct(agente, columns = tidyselect::all_of(columnas_llave))
  if (!permitir_na_llave) {
    agente <- pointblank::col_vals_not_null(agente, columns = tidyselect::all_of(columnas_llave))
  }
  agente <- pointblank::interrogate(agente, progress = FALSE)

  n_fallos <- interno_fallos_pointblank(agente)
  llave_txt <- paste(columnas_llave, collapse = " + ")
  detalle <- sprintf("Llave (%s): %d incumplimiento(s)", llave_txt, n_fallos)

  interno_res_validacion(
    "llaves_unicas", llave_txt, nrow(datos), n_fallos, detalle, detener, agente
  )
}

# --- 5. Validación de conteo de filas ----------------------------------------

# Valida cardinalidad mínima, máxima o exacta de una tabla
validar_conteo_filas <- function(datos, min_filas = 1L, max_filas = Inf,
                                 exacto = NULL, detener = FALSE) {
  checkmate::assert_data_frame(datos)
  checkmate::assert_number(min_filas, lower = 0)
  checkmate::assert_number(max_filas, lower = min_filas)
  checkmate::assert_count(exacto, null.ok = TRUE)
  checkmate::assert_flag(detener)

  n <- nrow(datos)
  if (!is.null(exacto)) {
    cumple <- identical(as.integer(n), as.integer(exacto))
    detalle <- sprintf("Filas = %d (esperado exacto = %d)", n, as.integer(exacto))
  } else {
    cumple <- n >= min_filas && n <= max_filas
    detalle <- sprintf("Filas = %d (rango esperado [%s, %s])", n, min_filas, max_filas)
  }
  n_fallos <- if (cumple) 0L else 1L

  interno_res_validacion("conteo_filas", "<tabla>", n, n_fallos, detalle, detener)
}

# --- 6. Orquestador basado en config/variables.yml ---------------------------

interno_fila_esquema <- function(variable, regla, ok, n_fallos, detalle, decision) {
  tibble::tibble(
    variable = variable, regla = regla, ok = ok,
    n_fallos = as.integer(n_fallos), detalle = detalle, decision = decision
  )
}

# Aplica validaciones de descripción, dominio y NA anual según variables.yml (DEC §4)
validar_esquema_variables <- function(datos, vars_cfg, escenario = c("ex_ante", "completo"),
                                      col_anio = "ANIO", max_pct_na = 1, detener = FALSE) {
  checkmate::assert_data_frame(datos)
  checkmate::assert_list(vars_cfg)
  escenario <- match.arg(escenario)
  bloques <- if (escenario == "ex_ante") "ex_ante" else c("ex_ante", "completo")

  specs <- Filter(function(item) item$bloque %in% bloques, vars_cfg$predictoras)
  resultados <- lapply(specs, function(spec) {
    col <- spec$nombre
    desc_ok <- checkmate::test_string(spec$descripcion, min.chars = 1L) &&
      nzchar(trimws(spec$descripcion))
    fila_desc <- interno_fila_esquema(
      col, "descripcion", desc_ok, if (desc_ok) 0L else 1L,
      if (desc_ok) "Descripción no vacía" else "Falta campo descripcion no vacío",
      spec$decision
    )
    if (!(col %in% names(datos))) {
      return(rbind(
        fila_desc,
        interno_fila_esquema(
          col, "presencia", FALSE, 1L, "Columna ausente en el dataset", spec$decision
        )
      ))
    }
    res_dom <- if (is.list(spec$valores_validos)) {
      validar_rango(
        datos, col,
        min = if (!is.null(spec$valores_validos$min)) spec$valores_validos$min else -Inf,
        max = if (!is.null(spec$valores_validos$max)) spec$valores_validos$max else Inf,
        exclusivo_min = isTRUE(spec$valores_validos$exclusivo_min)
      )
    } else {
      validar_valores_permitidos(datos, col, valores = unlist(spec$valores_validos))
    }
    res_na <- if (col_anio %in% names(datos)) {
      validar_na_por_anio(
        datos, col, col_anio = col_anio, max_pct_na = max_pct_na,
        anios_na_estructural = unlist(spec$na_estructural)
      )
    } else {
      list(ok = TRUE, n_fallos = 0L, detalle = "Sin columna de año")
    }
    rbind(
      fila_desc,
      interno_fila_esquema(
        c(col, col), c(res_dom$regla, "na_por_anio"),
        c(res_dom$ok, res_na$ok), c(res_dom$n_fallos, res_na$n_fallos),
        c(res_dom$detalle, res_na$detalle), c(spec$decision, spec$decision)
      )
    )
  })

  tabla <- do.call(rbind, resultados)
  if (detener && any(!tabla$ok)) {
    fallidas <- unique(tabla$variable[!tabla$ok])
    stop(sprintf("Esquema inválido en: %s", paste(fallidas, collapse = ", ")), call. = FALSE)
  }
  tabla
}
