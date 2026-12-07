# Tarea 4.5c — Fase 2: Métricas objetivas de código (a–j) en solo lectura
# Genera CSV en diagnosticos/salidas/rev_*.csv sin modificar ningún archivo de código ni datos.
# Solo R. Sin instalar paquetes, sin tar_make(), sin renv::snapshot/restore.

dir_salidas <- file.path("diagnosticos", "salidas")
dir.create(dir_salidas, recursive = TRUE, showWarnings = FALSE)

# Conjuntos de archivos del inventario
arch_r <- sort(Sys.glob("R/*.R"))
arch_sql <- sort(Sys.glob("sql/*.sql"))
arch_cfg <- sort(Sys.glob("config/*.yml"))
arch_targets <- "_targets.R"
arch_tests <- sort(Sys.glob("tests/testthat/*.R"))
todos_archivos <- c(arch_r, arch_sql, arch_cfg, arch_targets, arch_tests)

leer_utf8 <- function(ruta) {
  readLines(ruta, warn = FALSE, encoding = "UTF-8")
}

parsear_pd <- function(ruta) {
  exprs <- parse(file = ruta, keep.source = TRUE, encoding = "UTF-8")
  pd <- utils::getParseData(exprs, includeText = TRUE)
  pd
}

# ==============================================================================
# (a) MÉTRICAS POR ARCHIVO (líneas totales, marca > 300)
# ==============================================================================
cat("=== (a) Métricas por archivo ===\n")
grupo_archivo <- function(f) {
  if (startsWith(f, "R/")) return("R")
  if (startsWith(f, "sql/")) return("sql")
  if (startsWith(f, "config/")) return("config")
  if (identical(f, "_targets.R")) return("targets")
  if (startsWith(f, "tests/")) return("tests")
  "otro"
}

rev_a <- do.call(rbind, lapply(todos_archivos, function(f) {
  lin <- leer_utf8(f)
  grp <- grupo_archivo(f)
  n_tot <- length(lin)
  n_vacias <- sum(!nzchar(trimws(lin)))
  pat_com <- if (grp == "sql") "^\\s*--" else "^\\s*#"
  n_com <- sum(grepl(pat_com, lin))
  data.frame(
    archivo = f,
    grupo = grp,
    lineas_totales = n_tot,
    lineas_no_vacias = n_tot - n_vacias,
    lineas_comentario = n_com,
    bytes = as.integer(file.info(f)$size),
    supera_300 = n_tot > 300L,
    stringsAsFactors = FALSE
  )
}))
utils::write.csv(rev_a, file.path(dir_salidas, "rev_a_archivos.csv"), row.names = FALSE)
cat(sprintf("Total archivos: %d | Total líneas: %d | >300 líneas: %d (%s)\n",
            nrow(rev_a), sum(rev_a$lineas_totales), sum(rev_a$supera_300),
            paste(rev_a$archivo[rev_a$supera_300], collapse = ", ")))

# ==============================================================================
# (b) MÉTRICAS POR FUNCIÓN (parse / getParseData)
# ==============================================================================
cat("\n=== (b) Métricas por función (R/*.R) ===\n")
extraer_funciones_archivo <- function(ruta) {
  pd <- parsear_pd(ruta)
  if (is.null(pd) || nrow(pd) == 0L) return(NULL)

  # Buscar asignaciones: expr -> [expr(SYMBOL), LEFT_ASSIGN|EQ_ASSIGN, expr(FUNCTION ...)]
  assign_toks <- pd[pd$token %in% c("LEFT_ASSIGN", "EQ_ASSIGN"), , drop = FALSE]
  if (nrow(assign_toks) == 0L) return(NULL)

  filas <- list()
  for (i in seq_len(nrow(assign_toks))) {
    pid <- assign_toks$parent[i]
    hijos <- pd[pd$parent == pid, , drop = FALSE]
    hijos <- hijos[order(hijos$line1, hijos$col1), , drop = FALSE]
    if (nrow(hijos) < 3L) next

    # Encontrar índice del operador de asignación entre los hijos
    idx_op <- which(hijos$id == assign_toks$id[i])
    if (length(idx_op) != 1L || idx_op == 1L || idx_op >= nrow(hijos)) next

    lhs <- hijos[idx_op - 1L, , drop = FALSE]
    rhs <- hijos[idx_op + 1L, , drop = FALSE]
    if (!identical(rhs$token, "expr")) next

    rhs_hijos <- pd[pd$parent == rhs$id, , drop = FALSE]
    if (!any(rhs_hijos$token == "FUNCTION")) next

    # Nombre de la función en LHS
    lhs_hijos <- pd[pd$parent == lhs$id, , drop = FALSE]
    sym_rows <- lhs_hijos[lhs_hijos$token == "SYMBOL", , drop = FALSE]
    if (nrow(sym_rows) != 1L) next
    fn_name <- sym_rows$text[1L]

    parent_row <- pd[pd$id == pid, , drop = FALSE]
    nivel <- if (parent_row$parent[1L] == 0L) "top_level" else "anidada"

    # Contar argumentos formales directos del expr de FUNCTION (incluye '...')
    n_args <- sum(rhs_hijos$token == "SYMBOL_FORMALS")

    l1 <- parent_row$line1[1L]
    l2 <- parent_row$line2[1L]
    n_lin <- l2 - l1 + 1L

    filas[[length(filas) + 1L]] <- data.frame(
      archivo = ruta,
      funcion = fn_name,
      nivel = nivel,
      linea_ini = l1,
      linea_fin = l2,
      n_lineas = n_lin,
      n_argumentos = n_args,
      supera_100 = n_lin > 100L,
      fn_expr_id = rhs$id[1L],
      stringsAsFactors = FALSE
    )
  }
  if (length(filas) == 0L) return(NULL)
  do.call(rbind, filas)
}

rev_b_raw <- do.call(rbind, lapply(arch_r, extraer_funciones_archivo))
rev_b <- rev_b_raw[order(-rev_b_raw$n_lineas, rev_b_raw$archivo, rev_b_raw$linea_ini), ]
rownames(rev_b) <- NULL
utils::write.csv(
  rev_b[, setdiff(names(rev_b), "fn_expr_id")],
  file.path(dir_salidas, "rev_b_funciones.csv"),
  row.names = FALSE
)
cat(sprintf("Funciones en R/: %d total (%d top_level, %d anidadas) | >100 líneas: %d\n",
            nrow(rev_b), sum(rev_b$nivel == "top_level"), sum(rev_b$nivel == "anidada"),
            sum(rev_b$supera_100)))
print(utils::head(rev_b[, c("archivo", "funcion", "nivel", "linea_ini", "linea_fin",
                            "n_lineas", "n_argumentos", "supera_100")], 15L), row.names = FALSE)

# ==============================================================================
# (c) REDUNDANCIA: bloques >= 6 líneas no triviales + literales de texto >= 3
# ==============================================================================
cat("\n=== (c) Redundancia: bloques repetidos (>= 6 líneas no triviales) ===\n")

normalizar_archivo_no_trivial <- function(ruta, tipo = c("R", "sql")) {
  tipo <- match.arg(tipo)
  lineas <- leer_utf8(ruta)
  n_l <- length(lineas)

  if (tipo == "R") {
    pd <- parsear_pd(ruta)
    com_rows <- pd[pd$token == "COMMENT", , drop = FALSE]
    # Quitar comentarios usando posición exacta de columna (evita tocar '#' dentro de strings)
    limpias <- lineas
    if (nrow(com_rows) > 0L) {
      for (k in seq_len(nrow(com_rows))) {
        ln <- com_rows$line1[k]
        c1 <- com_rows$col1[k]
        if (ln >= 1L && ln <= n_l) {
          limpias[ln] <- if (c1 <= 1L) "" else substr(limpias[ln], 1L, c1 - 1L)
        }
      }
    }
  } else {
    limpias <- sub("--.*$", "", lineas)
  }

  norm <- trimws(gsub("[ \t]+", " ", limpias))
  # Triviales: vacías o solo llaves/paréntesis/corchetes/comas/punto y coma
  es_trivial <- !nzchar(norm) | grepl("^[\\{\\}\\(\\)\\[\\],;\\s]+$", norm, perl = TRUE)
  idx <- which(!es_trivial)
  data.frame(
    archivo = rep(ruta, length(idx)),
    linea_orig = idx,
    texto_norm = norm[idx],
    stringsAsFactors = FALSE
  )
}

buscar_bloques_repetidos <- function(archivos, tipo, min_len = 6L) {
  tablas <- lapply(archivos, normalizar_archivo_no_trivial, tipo = tipo)
  # Construir secuencia global separada por centinelas únicos por archivo
  seq_texto <- character(0)
  seq_arch <- character(0)
  seq_lin <- integer(0)
  for (i in seq_along(tablas)) {
    tb <- tablas[[i]]
    if (nrow(tb) > 0L) {
      seq_texto <- c(seq_texto, tb$texto_norm)
      seq_arch <- c(seq_arch, tb$archivo)
      seq_lin <- c(seq_lin, tb$linea_orig)
    }
    seq_texto <- c(seq_texto, sprintf("<<<SENTINEL_%d>>>", i))
    seq_arch <- c(seq_arch, "")
    seq_lin <- c(seq_lin, NA_integer_)
  }

  n_tot <- length(seq_texto)
  if (n_tot < min_len) return(data.frame())

  # Indexar todas las ventanas válidas de longitud min_len
  claves <- character(n_tot - min_len + 1L)
  valida <- logical(n_tot - min_len + 1L)
  for (p in seq_len(n_tot - min_len + 1L)) {
    sub_v <- seq_texto[p:(p + min_len - 1L)]
    if (any(startsWith(sub_v, "<<<SENTINEL_"))) {
      valida[p] <- FALSE
    } else {
      valida[p] <- TRUE
      claves[p] <- paste(sub_v, collapse = "\n")
    }
  }
  pos_validas <- which(valida)
  grupos <- split(pos_validas, claves[pos_validas])
  grupos_rep <- grupos[lengths(grupos) >= 2L]
  if (length(grupos_rep) == 0L) return(data.frame())

  # Extender cada par maximal (que no se pueda extender hacia atrás)
  bloques_map <- list()
  for (pos_vec in grupos_rep) {
    m <- length(pos_vec)
    for (a in seq_len(m - 1L)) {
      for (b in (a + 1L):m) {
        p1 <- pos_vec[a]
        p2 <- pos_vec[b]
        if (p2 < p1 + min_len) next
        # Verificar maximalidad hacia atrás
        if (p1 > 1L && p2 > 1L &&
            !startsWith(seq_texto[p1 - 1L], "<<<SENTINEL_") &&
            identical(seq_texto[p1 - 1L], seq_texto[p2 - 1L])) {
          next
        }
        # Extender hacia adelante sin cruzar centinelas ni solapar
        len <- min_len
        while ((p1 + len) < p2 && (p2 + len) <= n_tot &&
               !startsWith(seq_texto[p1 + len], "<<<SENTINEL_") &&
               !startsWith(seq_texto[p2 + len], "<<<SENTINEL_") &&
               identical(seq_texto[p1 + len], seq_texto[p2 + len])) {
          len <- len + 1L
        }
        txt_blk <- paste(seq_texto[p1:(p1 + len - 1L)], collapse = "\n")
        if (is.null(bloques_map[[txt_blk]])) {
          bloques_map[[txt_blk]] <- list(len = len, inicios = integer(0))
        }
        bloques_map[[txt_blk]]$inicios <- sort(unique(c(bloques_map[[txt_blk]]$inicios, p1, p2)))
      }
    }
  }
  if (length(bloques_map) == 0L) return(data.frame())

  # Descartar bloques estrictamente contenidos dentro de un bloque más largo con mismas ocurrencias
  res_list <- lapply(names(bloques_map), function(txt_blk) {
    info <- bloques_map[[txt_blk]]
    len <- info$len
    inicios <- info$inicios
    # Quedarse con ocurrencias no solapadas de izquierda a derecha
    sel <- integer(0)
    ultimo_fin <- 0L
    for (st in inicios) {
      if (st > ultimo_fin) {
        sel <- c(sel, st)
        ultimo_fin <- st + len - 1L
      }
    }
    if (length(sel) < 2L) return(NULL)
    ocurs <- vapply(sel, function(st) {
      sprintf("%s:L%d-L%d", seq_arch[st], seq_lin[st], seq_lin[st + len - 1L])
    }, character(1L))
    archs_unicos <- unique(seq_arch[sel])
    alcance <- if (length(archs_unicos) == 1L) "intra_archivo" else "entre_archivos"
    primera <- strsplit(txt_blk, "\n", fixed = TRUE)[[1L]][1L]
    data.frame(
      ambito = tipo,
      alcance = alcance,
      n_lineas_no_triviales = len,
      n_ocurrencias = length(sel),
      ocurrencias = paste(ocurs, collapse = " ; "),
      primera_linea = substr(primera, 1L, 120L),
      stringsAsFactors = FALSE
    )
  })
  res_list <- Filter(Negate(is.null), res_list)
  if (length(res_list) == 0L) return(data.frame())
  df <- do.call(rbind, res_list)
  df[order(-df$n_lineas_no_triviales, -df$n_ocurrencias), ]
}

blk_r <- buscar_bloques_repetidos(c(arch_r, arch_targets), tipo = "R", min_len = 6L)
blk_sql <- buscar_bloques_repetidos(arch_sql, tipo = "sql", min_len = 6L)
rev_c_bloques <- rbind(blk_r, blk_sql)
if (nrow(rev_c_bloques) > 0L) {
  rev_c_bloques <- cbind(bloque_id = seq_len(nrow(rev_c_bloques)), rev_c_bloques)
} else {
  rev_c_bloques <- data.frame(
    bloque_id = integer(0), ambito = character(0), alcance = character(0),
    n_lineas_no_triviales = integer(0), n_ocurrencias = integer(0),
    ocurrencias = character(0), primera_linea = character(0),
    stringsAsFactors = FALSE
  )
}
utils::write.csv(rev_c_bloques, file.path(dir_salidas, "rev_c_bloques_repetidos.csv"),
                 row.names = FALSE)
cat(sprintf("Bloques repetidos >=6 líneas: %d (R=%d, sql=%d)\n",
            nrow(rev_c_bloques), nrow(blk_r), nrow(blk_sql)))
if (nrow(rev_c_bloques) > 0L) print(rev_c_bloques, row.names = FALSE)

# Literales de texto repetidos >= 3 veces en R/
cat("\n=== (c2) Literales de texto repetidos >= 3 veces en R/ ===\n")
lits_list <- lapply(arch_r, function(f) {
  pd <- parsear_pd(f)
  st <- pd[pd$token == "STR_CONST", , drop = FALSE]
  if (nrow(st) == 0L) return(NULL)
  vals <- vapply(st$text, function(x) {
    v <- tryCatch(eval(parse(text = x)), error = function(e) x)
    as.character(v)[1L]
  }, character(1L))
  data.frame(
    archivo = f,
    linea = st$line1,
    literal = vals,
    stringsAsFactors = FALSE
  )
})
df_lits_all <- do.call(rbind, lits_list)
gr_lits <- split(df_lits_all, df_lits_all$literal)
rev_c_lits <- do.call(rbind, lapply(seq_along(gr_lits), function(k) {
  sub <- gr_lits[[k]]
  if (nrow(sub) < 3L) return(NULL)
  val <- sub$literal[1L]
  ubics <- paste(sprintf("%s:%d", sub$archivo, sub$linea), collapse = "; ")
  data.frame(
    literal = val,
    n_ocurrencias = nrow(sub),
    n_archivos = length(unique(sub$archivo)),
    archivos = paste(unique(sub$archivo), collapse = "; "),
    ubicaciones = ubics,
    stringsAsFactors = FALSE
  )
}))
rev_c_lits <- rev_c_lits[order(-rev_c_lits$n_ocurrencias, rev_c_lits$literal), ]
rownames(rev_c_lits) <- NULL
utils::write.csv(rev_c_lits, file.path(dir_salidas, "rev_c_literales_texto.csv"), row.names = FALSE)
cat(sprintf("Literales repetidos >=3 en R/: %d (top 20 abajo)\n", nrow(rev_c_lits)))
print(utils::head(rev_c_lits[, c("literal", "n_ocurrencias", "n_archivos", "archivos")], 20L),
      row.names = FALSE)

# ==============================================================================
# (d) DEPENDENCIAS: pkg::fn, library()/require(), renv.lock, CONTEXTO
# ==============================================================================
cat("\n=== (d) Dependencias ===\n")

# Leer renv.lock
lock_obj <- jsonlite::fromJSON("renv.lock")
pkgs_lock <- names(lock_obj$Packages)
pkgs_base_rec <- rownames(utils::installed.packages(priority = c("base", "recommended")))

# Lista explícita en docs/CONTEXTO_PROYECTO_ENA.md (§8 línea 160; referenciada como §7 en versiones previas)
pkgs_ctx_tabla <- c(
  "testthat", "survey", "patchwork", "shapviz", "recipes", "yardstick",
  "checkmate", "pointblank", "logger", "lintr", "tarchetypes", "quarto", "httpgd"
)
# Paquetes mencionados en el resto de CONTEXTO (entorno/arquitectura §3, §8, §8.2)
pkgs_ctx_mencionados <- union(pkgs_ctx_tabla, c("targets", "duckdb", "renv"))

extraer_deps_archivo <- function(ruta) {
  pd <- parsear_pd(ruta)
  fns_r <- extraer_funciones_archivo(ruta)
  esta_en_fn <- function(linea) {
    if (is.null(fns_r) || nrow(fns_r) == 0L) return(FALSE)
    any(linea >= fns_r$linea_ini & linea <= fns_r$linea_fin)
  }

  filas <- list()
  # 1. Llamadas pkg::fn y pkg:::fn
  ns_rows <- pd[pd$token %in% c("NS_GET", "NS_GET_INT"), , drop = FALSE]
  if (nrow(ns_rows) > 0L) {
    for (k in seq_len(nrow(ns_rows))) {
      pid <- ns_rows$parent[k]
      hijos <- pd[pd$parent == pid, , drop = FALSE]
      hijos <- hijos[order(hijos$line1, hijos$col1), , drop = FALSE]
      idx_ns <- which(hijos$id == ns_rows$id[k])
      if (length(idx_ns) == 1L && idx_ns > 1L && idx_ns < nrow(hijos)) {
        pkg <- hijos$text[idx_ns - 1L]
        fn <- hijos$text[idx_ns + 1L]
        ln <- ns_rows$line1[k]
        filas[[length(filas) + 1L]] <- data.frame(
          archivo = ruta,
          ambito = grupo_archivo(ruta),
          linea = ln,
          tipo_llamada = ns_rows$text[k],
          paquete = pkg,
          simbolo = fn,
          dentro_de_funcion = esta_en_fn(ln),
          stringsAsFactors = FALSE
        )
      }
    }
  }

  # 2. Llamadas library(), require(), requireNamespace()
  lr_rows <- pd[pd$token == "SYMBOL_FUNCTION_CALL" &
                  pd$text %in% c("library", "require", "requireNamespace"), , drop = FALSE]
  if (nrow(lr_rows) > 0L) {
    for (k in seq_len(nrow(lr_rows))) {
      call_expr_id <- pd$parent[pd$id == lr_rows$parent[k]]
      hijos <- pd[pd$parent == call_expr_id, , drop = FALSE]
      hijos <- hijos[order(hijos$line1, hijos$col1), , drop = FALSE]
      # Primer argumento tras '('
      idx_lp <- which(hijos$token == "'('")
      pkg <- NA_character_
      if (length(idx_lp) == 1L && idx_lp < nrow(hijos)) {
        arg_expr <- hijos[idx_lp + 1L, , drop = FALSE]
        arg_toks <- pd[pd$parent == arg_expr$id, , drop = FALSE]
        if (nrow(arg_toks) > 0L) {
          raw_t <- arg_toks$text[1L]
          pkg <- gsub('^["\']|["\']$', "", raw_t)
        }
      }
      ln <- lr_rows$line1[k]
      filas[[length(filas) + 1L]] <- data.frame(
        archivo = ruta,
        ambito = grupo_archivo(ruta),
        linea = ln,
        tipo_llamada = lr_rows$text[k],
        paquete = pkg,
        simbolo = lr_rows$text[k],
        dentro_de_funcion = esta_en_fn(ln),
        stringsAsFactors = FALSE
      )
    }
  }

  # 3. tar_option_set(packages = c(...)) en _targets.R
  if (identical(ruta, "_targets.R")) {
    exprs_t <- parse(file = ruta, keep.source = TRUE, encoding = "UTF-8")
    for (ex in exprs_t) {
      if (is.call(ex) && identical(as.character(ex[[1L]]), "tar_option_set")) {
        pkgs_arg <- eval(ex[["packages"]], envir = baseenv())
        for (pk in pkgs_arg) {
          filas[[length(filas) + 1L]] <- data.frame(
            archivo = ruta,
            ambito = "targets",
            linea = 7L,
            tipo_llamada = "tar_option_set",
            paquete = as.character(pk),
            simbolo = "packages",
            dentro_de_funcion = FALSE,
            stringsAsFactors = FALSE
          )
        }
      }
    }
  }

  if (length(filas) == 0L) return(NULL)
  do.call(rbind, filas)
}

arch_r_todos <- c(arch_r, arch_targets, arch_tests)
rev_d_llamadas <- do.call(rbind, lapply(arch_r_todos, extraer_deps_archivo))
utils::write.csv(rev_d_llamadas, file.path(dir_salidas, "rev_d_dependencias_llamadas.csv"),
                 row.names = FALSE)

# Resumen por paquete
pkgs_usados <- sort(unique(rev_d_llamadas$paquete[!is.na(rev_d_llamadas$paquete)]))
rev_d_paquetes <- do.call(rbind, lapply(pkgs_usados, function(pk) {
  sub <- rev_d_llamadas[rev_d_llamadas$paquete == pk, , drop = FALSE]
  sub_prod <- sub[sub$ambito %in% c("R", "targets"), , drop = FALSE]
  data.frame(
    paquete = pk,
    n_llamadas_total = nrow(sub),
    n_llamadas_R_targets = nrow(sub_prod),
    n_llamadas_tests = sum(sub$ambito == "tests"),
    tipos_llamada = paste(sort(unique(sub$tipo_llamada)), collapse = "; "),
    archivos = paste(sort(unique(sub$archivo)), collapse = "; "),
    es_base_o_rec = pk %in% pkgs_base_rec,
    en_renv_lock = pk %in% pkgs_lock,
    en_contexto_tabla_arq = pk %in% pkgs_ctx_tabla,
    en_contexto_mencionado = pk %in% pkgs_ctx_mencionados,
    stringsAsFactors = FALSE
  )
}))
utils::write.csv(rev_d_paquetes, file.path(dir_salidas, "rev_d_dependencias_paquetes.csv"),
                 row.names = FALSE)

lib_en_fn <- rev_d_llamadas[rev_d_llamadas$tipo_llamada %in% c("library", "require") &
                              rev_d_llamadas$dentro_de_funcion, , drop = FALSE]
cat(sprintf("Paquetes distintos usados: %d | library()/require() dentro de funciones: %d\n",
            nrow(rev_d_paquetes), nrow(lib_en_fn)))
print(rev_d_paquetes[, c("paquete", "n_llamadas_R_targets", "n_llamadas_tests",
                         "es_base_o_rec", "en_renv_lock", "en_contexto_tabla_arq",
                         "en_contexto_mencionado")], row.names = FALSE)

# ==============================================================================
# (e) SQL DINÁMICO CONSTRUIDO EN R (paste / paste0 / sprintf / glue)
# ==============================================================================
cat("\n=== (e) Construcción dinámica de SQL en R ===\n")
sql_kw_rx <- paste0(
  "\\b(SELECT|FROM|WHERE|CREATE\\s+(OR\\s+REPLACE\\s+)?(TEMP\\s+)?(TABLE|VIEW)|",
  "COPY\\s*\\(|COPY\\s+%s|ATTACH|DETACH|SET\\s+(memory_limit|threads|preserve_insertion_order)|",
  "GROUP\\s+BY|ORDER\\s+BY|INNER\\s+JOIN|LEFT\\s+JOIN|UNION\\s+ALL|read_csv|read_parquet|",
  "CASE\\s+WHEN|TRY_CAST|CAST\\s*\\(|NULLIF|LTRIM|COALESCE|COUNT\\s*\\(|\\bAND\\b)\\b|%s\\.%s = %s\\.%s"
)

clasificar_parametros_sql <- function(codigo, contexto_fn = "") {
  mec <- character(0)
  if (grepl("dbQuoteIdentifier", codigo, fixed = TRUE)) {
    mec <- c(mec, "dbQuoteIdentifier_en_linea")
  } else if (grepl("dbQuoteIdentifier", contexto_fn, fixed = TRUE) &&
             grepl("\\b(qcol|qanio|qtabla|qobj|qtab|qcorte|qc|qid|sel_cols)\\b", codigo)) {
    mec <- c(mec, "dbQuoteIdentifier_previo")
  }
  if (grepl("interno_escapar_sql", codigo, fixed = TRUE)) {
    mec <- c(mec, "interno_escapar_sql_en_linea")
  } else if (grepl("interno_escapar_sql", contexto_fn, fixed = TRUE) &&
             grepl("\\bruta_sql\\b", codigo)) {
    mec <- c(mec, "interno_escapar_sql_previo")
  }
  if (grepl("sql_join_llave_ua", codigo, fixed = TRUE)) mec <- c(mec, "sql_join_llave_ua")
  if (grepl("as\\.integer|as\\.numeric", codigo)) mec <- c(mec, "cast_numerico(as.integer/as.numeric)")
  if (grepl("params\\s*=", codigo)) mec <- c(mec, "parametros_bind(params=)")
  if (grepl("sprintf\\(", codigo) && grepl("%s", codigo, fixed = TRUE)) {
    mec <- c(mec, "interpolacion_sprintf_%s")
  }
  if (grepl("sprintf\\(", codigo) && grepl("%d|%\\.15g", codigo)) {
    mec <- c(mec, "interpolacion_sprintf_num")
  }
  if (grepl("paste0?\\(", codigo)) mec <- c(mec, "concatenacion_paste/paste0")
  if (length(mec) == 0L) mec <- "literal_sin_parametros"
  paste(unique(mec), collapse = " + ")
}

extraer_sql_dinamico <- function(ruta) {
  pd <- parsear_pd(ruta)
  lineas <- leer_utf8(ruta)
  fns_r <- extraer_funciones_archivo(ruta)
  info_fn_en_linea <- function(ln) {
    if (is.null(fns_r) || nrow(fns_r) == 0L) return(list(nombre = "<top_level>", txt = ""))
    hit <- fns_r[ln >= fns_r$linea_ini & ln <= fns_r$linea_fin, , drop = FALSE]
    if (nrow(hit) == 0L) return(list(nombre = "<top_level>", txt = ""))
    r <- hit[nrow(hit), ]
    list(nombre = r$funcion, txt = paste(lineas[r$linea_ini:r$linea_fin], collapse = "\n"))
  }

  # Buscar llamadas a paste, paste0, sprintf, glue
  calls <- pd[pd$token == "SYMBOL_FUNCTION_CALL" &
                pd$text %in% c("paste", "paste0", "sprintf", "glue"), , drop = FALSE]
  if (nrow(calls) == 0L) return(NULL)

  filas <- list()
  for (k in seq_len(nrow(calls))) {
    ce_id <- pd$parent[pd$id == calls$parent[k]]
    row_ce <- pd[pd$id == ce_id, , drop = FALSE]
    l1 <- row_ce$line1[1L]
    l2 <- row_ce$line2[1L]
    c1 <- row_ce$col1[1L]
    c2 <- row_ce$col2[1L]
    frag <- paste(lineas[l1:l2], collapse = "\n")
    # Verificar si contiene literales SQL (solo mirar texto de STR_CONST dentro de esta llamada)
    sub_pd <- pd[pd$line1 >= l1 & pd$line2 <= l2 & pd$token == "STR_CONST", , drop = FALSE]
    txt_strs <- paste(sub_pd$text, collapse = " ")
    if (!grepl(sql_kw_rx, txt_strs, perl = TRUE)) next

    fn_info <- info_fn_en_linea(l1)
    filas[[length(filas) + 1L]] <- data.frame(
      archivo = ruta,
      funcion = fn_info$nombre,
      linea_ini = l1,
      linea_fin = l2,
      col_ini = c1,
      col_fin = c2,
      constructor = calls$text[k],
      mecanismo_parametros = clasificar_parametros_sql(frag, fn_info$txt),
      extracto = substr(trimws(gsub("\\s+", " ", lineas[l1])), 1L, 120L),
      stringsAsFactors = FALSE
    )
  }
  if (length(filas) == 0L) return(NULL)
  df <- do.call(rbind, filas)
  # Marcar si la llamada está estrictamente anidada dentro de otra llamada SQL detectada
  anidada <- logical(nrow(df))
  for (i in seq_len(nrow(df))) {
    for (j in seq_len(nrow(df))) {
      if (i == j) next
      dentro <- (df$linea_ini[i] > df$linea_ini[j] ||
                   (df$linea_ini[i] == df$linea_ini[j] && df$col_ini[i] > df$col_ini[j])) &&
        (df$linea_fin[i] < df$linea_fin[j] ||
           (df$linea_fin[i] == df$linea_fin[j] && df$col_fin[i] < df$col_fin[j]))
      if (dentro) {
        anidada[i] <- TRUE
        break
      }
    }
  }
  df$es_llamada_anidada <- anidada
  df[, c("archivo", "funcion", "linea_ini", "linea_fin", "constructor",
         "es_llamada_anidada", "mecanismo_parametros", "extracto")]
}

rev_e <- do.call(rbind, lapply(c(arch_r, arch_targets), extraer_sql_dinamico))
if (is.null(rev_e)) rev_e <- data.frame()
utils::write.csv(rev_e, file.path(dir_salidas, "rev_e_sql_dinamico.csv"), row.names = FALSE)
cat(sprintf("Sitios con SQL construido vía paste/paste0/sprintf/glue: %d (%d externos, %d anidados)\n",
            nrow(rev_e), sum(!rev_e$es_llamada_anidada), sum(rev_e$es_llamada_anidada)))
print(rev_e[!rev_e$es_llamada_anidada,
            c("archivo", "funcion", "linea_ini", "linea_fin", "constructor",
              "mecanismo_parametros")], row.names = FALSE)

# ==============================================================================
# (f) ROBUSTEZ, REPRODUCIBILIDAD Y VALIDACIONES
# ==============================================================================
cat("\n=== (f) Robustez, reproducibilidad y validaciones ===\n")

patrones_f <- list(
  setwd = "\\bsetwd\\s*\\(",
  ruta_absoluta = "[\"']([A-Za-z]:[/\\\\]|/Users/|/home/|\\\\\\\\[A-Za-z0-9_.])",
  Sys_setenv = "\\bSys\\.setenv\\s*\\(",
  set_seed = "\\bset\\.seed\\s*\\(",
  Sys_time_Date = "\\bSys\\.(time|Date)\\s*\\(",
  system2_shell = "\\b(system2|system|shell)\\s*\\(",
  browser = "\\bbrowser\\s*\\(",
  print_depuracion = "\\bprint\\s*\\(",
  TODO_FIXME = "\\b(TODO|FIXME|XXX|HACK)\\b"
)

# Heurística de líneas de código comentado en R: comentario que contiene sintaxis de código R
rx_codigo_comentado <- paste0(
  "^\\s*#.*(",
  "<-|\\bfunction\\s*\\(|\\b(library|require|source|stop|return|if|for|while)\\s*\\(|",
  "[A-Za-z0-9_.]+::[A-Za-z0-9_.]+|\\|>|%>%"
  , ")"
)

filas_f <- list()
filas_f_com <- list()
for (f in c(arch_r, arch_targets)) {
  lin <- leer_utf8(f)
  pd <- parsear_pd(f)
  for (pat_nm in names(patrones_f)) {
    hits <- grep(patrones_f[[pat_nm]], lin, perl = TRUE)
    # Para patrones de código (no TODO_FIXME ni ruta_absoluta), ignorar líneas de solo comentario
    if (!(pat_nm %in% c("TODO_FIXME"))) {
      hits <- hits[!grepl("^\\s*#", lin[hits])]
    }
    for (h in hits) {
      filas_f[[length(filas_f) + 1L]] <- data.frame(
        archivo = f,
        linea = h,
        categoria = pat_nm,
        extracto = substr(trimws(lin[h]), 1L, 120L),
        stringsAsFactors = FALSE
      )
    }
  }
  # Contar líneas de código comentado
  idx_cc <- grep(rx_codigo_comentado, lin, perl = TRUE)
  # Excluir encabezados tipo "# --- ... ---" o comentarios de documentación de función
  filas_f_com[[length(filas_f_com) + 1L]] <- data.frame(
    archivo = f,
    n_lineas_codigo_comentado = length(idx_cc),
    lineas_detectadas = if (length(idx_cc) > 0L) paste(idx_cc, collapse = ",") else "",
    stringsAsFactors = FALSE
  )
}

rev_f_hallazgos <- if (length(filas_f) > 0L) {
  do.call(rbind, filas_f)
} else {
  data.frame(archivo = character(0), linea = integer(0), categoria = character(0),
             extracto = character(0), stringsAsFactors = FALSE)
}
rev_f_comentado <- do.call(rbind, filas_f_com)

# Validaciones por archivo y por función en R/
filas_val_fn <- list()
for (i in seq_len(nrow(rev_b_raw))) {
  r_fn <- rev_b_raw[i, ]
  pd <- parsear_pd(r_fn$archivo)
  sub <- pd[pd$line1 >= r_fn$linea_ini & pd$line2 <= r_fn$linea_fin, , drop = FALSE]
  # Excluir tokens pertenecientes a funciones anidadas si r_fn es top_level? No, contar directo + notar
  fcalls <- sub[sub$token == "SYMBOL_FUNCTION_CALL", , drop = FALSE]
  pkgs <- sub[sub$token == "SYMBOL_PACKAGE", , drop = FALSE]

  n_trycatch <- sum(fcalls$text == "tryCatch")
  n_try <- sum(fcalls$text == "try")
  n_stop <- sum(fcalls$text == "stop")
  n_stopifnot <- sum(fcalls$text == "stopifnot")
  n_match_arg <- sum(fcalls$text == "match.arg")
  n_checkmate <- sum(pkgs$text == "checkmate")
  n_pointblank <- sum(pkgs$text == "pointblank")
  n_int_assert <- sum(fcalls$text == "interno_assert_columna")

  # Validación explícita de argumentos: checkmate::*, stopifnot, match.arg, interno_assert_columna
  tiene_val_args <- (n_checkmate + n_stopifnot + n_match_arg + n_int_assert) > 0L
  tiene_cualquier_guarda <- (n_checkmate + n_stopifnot + n_match_arg + n_int_assert +
                               n_stop + n_pointblank + n_trycatch) > 0L

  filas_val_fn[[length(filas_val_fn) + 1L]] <- data.frame(
    archivo = r_fn$archivo,
    funcion = r_fn$funcion,
    nivel = r_fn$nivel,
    linea_ini = r_fn$linea_ini,
    linea_fin = r_fn$linea_fin,
    n_tryCatch = n_trycatch,
    n_try = n_try,
    n_stop = n_stop,
    n_stopifnot = n_stopifnot,
    n_match_arg = n_match_arg,
    n_checkmate = n_checkmate,
    n_pointblank = n_pointblank,
    n_interno_assert = n_int_assert,
    tiene_val_args = tiene_val_args,
    tiene_cualquier_guarda = tiene_cualquier_guarda,
    stringsAsFactors = FALSE
  )
}
rev_f_val_fn <- do.call(rbind, filas_val_fn)
utils::write.csv(rev_f_hallazgos, file.path(dir_salidas, "rev_f_robustez_hallazgos.csv"),
                 row.names = FALSE)
utils::write.csv(rev_f_comentado, file.path(dir_salidas, "rev_f_codigo_comentado.csv"),
                 row.names = FALSE)
utils::write.csv(rev_f_val_fn, file.path(dir_salidas, "rev_f_validaciones_funciones.csv"),
                 row.names = FALSE)

cat(sprintf("Hallazgos de robustez (setwd/rutas/seed/etc.): %d\n", nrow(rev_f_hallazgos)))
if (nrow(rev_f_hallazgos) > 0L) print(rev_f_hallazgos, row.names = FALSE)
cat("Código comentado por archivo:\n")
print(rev_f_comentado, row.names = FALSE)
cat(sprintf("Funciones en R/ SIN validación explícita de argumentos (%d de %d):\n",
            sum(!rev_f_val_fn$tiene_val_args), nrow(rev_f_val_fn)))
print(rev_f_val_fn[!rev_f_val_fn$tiene_val_args,
                   c("archivo", "funcion", "nivel", "linea_ini", "n_stop", "n_pointblank")],
      row.names = FALSE)

# ==============================================================================
# (g) NÚMEROS MÁGICOS (!= 0, 1, -1, 2) EN R/ Y sql/, CONTRASTADOS CON config/
# ==============================================================================
cat("\n=== (g) Números mágicos en R/ y sql/ ===\n")

# Extraer todos los valores numéricos definidos en config/*.yml
extraer_nums_yaml <- function(obj, prefijo = "") {
  out <- list()
  if (is.numeric(obj)) {
    for (v in obj) {
      out[[length(out) + 1L]] <- data.frame(
        valor = as.numeric(v),
        ruta_yaml = prefijo,
        stringsAsFactors = FALSE
      )
    }
  } else if (is.list(obj)) {
    nms <- names(obj)
    for (i in seq_along(obj)) {
      key <- if (!is.null(nms) && nzchar(nms[i])) nms[i] else paste0("[", i, "]")
      # Si es lista de variables con campo 'nombre', usarlo para legibilidad
      if (is.list(obj[[i]]) && !is.null(obj[[i]]$nombre) && is.character(obj[[i]]$nombre)) {
        key <- obj[[i]]$nombre
      }
      sub_pref <- if (nzchar(prefijo)) paste0(prefijo, ".", key) else key
      out <- c(out, extraer_nums_yaml(obj[[i]], sub_pref))
    }
  }
  out
}

cfg_nums_df <- do.call(rbind, lapply(arch_cfg, function(cf) {
  y <- yaml::read_yaml(cf)
  lst <- extraer_nums_yaml(y, basename(cf))
  if (length(lst) == 0L) return(NULL)
  do.call(rbind, lst)
}))

buscar_en_config <- function(val) {
  hits <- cfg_nums_df[abs(cfg_nums_df$valor - val) < 1e-12, , drop = FALSE]
  if (nrow(hits) == 0L) return(list(en_cfg = FALSE, ubic = ""))
  u <- unique(hits$ruta_yaml)
  if (length(u) > 4L) u <- c(u[1:4], sprintf("(+%d más)", length(u) - 4L))
  list(en_cfg = TRUE, ubic = paste(u, collapse = "; "))
}

# 1. Números en R/*.R (AST NUM_CONST)
filas_g <- list()
for (f in arch_r) {
  pd <- parsear_pd(f)
  lin <- leer_utf8(f)
  nc <- pd[pd$token == "NUM_CONST", , drop = FALSE]
  if (nrow(nc) == 0L) next
  for (k in seq_len(nrow(nc))) {
    txt <- nc$text[k]
    val <- tryCatch(as.numeric(eval(parse(text = txt))), error = function(e) NA_real_)
    if (is.na(val)) next
    # Detectar signo unario '-'
    parent_expr <- pd[pd$id == nc$parent[k], , drop = FALSE]
    if (nrow(parent_expr) == 1L && parent_expr$parent[1L] != 0L) {
      gp_hijos <- pd[pd$parent == parent_expr$parent[1L], , drop = FALSE]
      gp_hijos <- gp_hijos[order(gp_hijos$line1, gp_hijos$col1), , drop = FALSE]
      if (nrow(gp_hijos) == 2L && identical(gp_hijos$token[1L], "'-'") &&
          identical(gp_hijos$id[2L], parent_expr$id[1L])) {
        val <- -val
        txt <- paste0("-", txt)
      }
    }
    if (val %in% c(0, 1, -1, 2)) next
    hit_cfg <- buscar_en_config(val)
    filas_g[[length(filas_g) + 1L]] <- data.frame(
      ambito = "R",
      archivo = f,
      linea = nc$line1[k],
      literal_texto = txt,
      valor_numerico = val,
      en_config = hit_cfg$en_cfg,
      ubicacion_config = hit_cfg$ubic,
      extracto = substr(trimws(lin[nc$line1[k]]), 1L, 110L),
      stringsAsFactors = FALSE
    )
  }
}

# 2. Números en sql/*.sql (excluyendo comentarios y strings)
for (f in arch_sql) {
  lin <- leer_utf8(f)
  for (ln in seq_along(lin)) {
    sin_com <- sub("--.*$", "", lin[ln])
    sin_str <- gsub("'[^']*'", "''", sin_com)
    m <- gregexpr("(?<![A-Za-z0-9_])[0-9]+(?:\\.[0-9]+)?(?:[eE][+-]?[0-9]+)?(?![A-Za-z0-9_])",
                  sin_str, perl = TRUE)
    toks <- regmatches(sin_str, m)[[1L]]
    if (length(toks) == 0L) next
    for (tk in toks) {
      val <- suppressWarnings(as.numeric(tk))
      if (is.na(val) || val %in% c(0, 1, -1, 2)) next
      hit_cfg <- buscar_en_config(val)
      filas_g[[length(filas_g) + 1L]] <- data.frame(
        ambito = "sql",
        archivo = f,
        linea = ln,
        literal_texto = tk,
        valor_numerico = val,
        en_config = hit_cfg$en_cfg,
        ubicacion_config = hit_cfg$ubic,
        extracto = substr(trimws(lin[ln]), 1L, 110L),
        stringsAsFactors = FALSE
      )
    }
  }
}

rev_g <- do.call(rbind, filas_g)
utils::write.csv(rev_g, file.path(dir_salidas, "rev_g_numeros_magicos.csv"), row.names = FALSE)
cat(sprintf("Números mágicos (!= 0,1,-1,2): %d total (R=%d, sql=%d) | En config/: %d | Fuera config/: %d\n",
            nrow(rev_g), sum(rev_g$ambito == "R"), sum(rev_g$ambito == "sql"),
            sum(rev_g$en_config), sum(!rev_g$en_config)))

# ==============================================================================
# (h) TRAZABILIDAD EN CÓDIGO (# DEC § y # CORR-)
# ==============================================================================
cat("\n=== (h) Trazabilidad en código (# DEC § y # CORR-) ===\n")

contar_refs_traz <- function(lineas, es_sql = FALSE) {
  # Líneas con comentario
  pref <- if (es_sql) "--" else "#"
  # Conteo estricto (# DEC § / # CORR-) y amplio (DEC [vX.Y] § / CORR-NN en cualquier comentario)
  n_dec_estricto <- sum(grepl(paste0(pref, "\\s*DEC\\s+§"), lineas))
  n_corr_estricto <- sum(grepl(paste0(pref, "\\s*CORR-[0-9]{2}"), lineas))
  # Contar todas las menciones dentro de comentarios (una línea puede citar múltiples CORR-NN)
  com_txt <- vapply(lineas, function(x) {
    pos <- regexpr(pref, x, fixed = TRUE)
    if (pos < 0L) "" else substr(x, pos, nchar(x))
  }, character(1L))
  n_dec_menciones <- sum(vapply(com_txt, function(s) {
    m <- gregexpr("DEC(\\s+v[0-9.]+)?\\s*\\(?§", s, perl = TRUE)[[1L]]
    if (length(m) == 1L && m[1L] == -1L) 0L else length(m)
  }, integer(1L)))
  n_corr_menciones <- sum(vapply(com_txt, function(s) {
    m <- gregexpr("CORR-[0-9]{2}", s, perl = TRUE)[[1L]]
    if (length(m) == 1L && m[1L] == -1L) 0L else length(m)
  }, integer(1L)))
  list(
    n_dec_estricto = n_dec_estricto,
    n_corr_estricto = n_corr_estricto,
    n_dec_menciones = n_dec_menciones,
    n_corr_menciones = n_corr_menciones
  )
}

rev_h_arch <- do.call(rbind, lapply(c(arch_r, arch_targets, arch_sql, arch_cfg, arch_tests), function(f) {
  lin <- leer_utf8(f)
  es_sql <- endsWith(f, ".sql")
  r <- contar_refs_traz(lin, es_sql = es_sql)
  data.frame(
    archivo = f,
    grupo = grupo_archivo(f),
    n_dec_prefijo_estricto = r$n_dec_estricto,
    n_corr_prefijo_estricto = r$n_corr_estricto,
    n_dec_menciones_coment = r$n_dec_menciones,
    n_corr_menciones_coment = r$n_corr_menciones,
    stringsAsFactors = FALSE
  )
}))
utils::write.csv(rev_h_arch, file.path(dir_salidas, "rev_h_trazabilidad_archivos.csv"),
                 row.names = FALSE)

# Por función en R/: contar en cuerpo y en bloque de comentario inmediatamente anterior
rev_h_fn <- do.call(rbind, lapply(seq_len(nrow(rev_b_raw)), function(i) {
  r_fn <- rev_b_raw[i, ]
  lin <- leer_utf8(r_fn$archivo)
  # Bloque de comentarios contiguos inmediatamente antes de linea_ini
  enc_ini <- r_fn$linea_ini - 1L
  while (enc_ini >= 1L && grepl("^\\s*#", lin[enc_ini])) {
    enc_ini <- enc_ini - 1L
  }
  enc_ini <- enc_ini + 1L
  lin_enc <- if (enc_ini < r_fn$linea_ini) lin[enc_ini:(r_fn$linea_ini - 1L)] else character(0)
  lin_cuerpo <- lin[r_fn$linea_ini:r_fn$linea_fin]

  rc_cuerpo <- contar_refs_traz(lin_cuerpo, es_sql = FALSE)
  rc_total <- contar_refs_traz(c(lin_enc, lin_cuerpo), es_sql = FALSE)
  data.frame(
    archivo = r_fn$archivo,
    funcion = r_fn$funcion,
    nivel = r_fn$nivel,
    linea_ini = r_fn$linea_ini,
    linea_fin = r_fn$linea_fin,
    dec_en_cuerpo = rc_cuerpo$n_dec_menciones,
    corr_en_cuerpo = rc_cuerpo$n_corr_menciones,
    dec_con_encabezado = rc_total$n_dec_menciones,
    corr_con_encabezado = rc_total$n_corr_menciones,
    sin_ref_con_encabezado = (rc_total$n_dec_menciones + rc_total$n_corr_menciones) == 0L,
    stringsAsFactors = FALSE
  )
}))
utils::write.csv(rev_h_fn, file.path(dir_salidas, "rev_h_trazabilidad_funciones.csv"),
                 row.names = FALSE)
cat(sprintf("Funciones en R/ sin ninguna ref DEC/CORR (incl. encabezado inmediato): %d de %d\n",
            sum(rev_h_fn$sin_ref_con_encabezado), nrow(rev_h_fn)))
print(rev_h_arch[rev_h_arch$grupo %in% c("R", "targets", "sql"), ], row.names = FALSE)

# ==============================================================================
# (i) TESTS: test_that y expectativas por archivo + funciones R/ no referenciadas
# ==============================================================================
cat("\n=== (i) Métricas de tests ===\n")

# Estático por AST
rev_i_est <- do.call(rbind, lapply(arch_tests, function(f) {
  pd <- parsear_pd(f)
  fcalls <- pd[pd$token == "SYMBOL_FUNCTION_CALL", , drop = FALSE]
  n_tt <- sum(fcalls$text == "test_that")
  n_exp_ast <- sum(grepl("^expect_", fcalls$text))
  data.frame(
    archivo = f,
    n_test_that = n_tt,
    n_expect_llamadas_ast = n_exp_ast,
    stringsAsFactors = FALSE
  )
}))

# Dinámico (aserciones ejecutadas reales por archivo de test)
res_t <- testthat::test_dir("tests/testthat", reporter = "silent")
df_t <- as.data.frame(res_t)
dyn_por_arch <- stats::aggregate(
  cbind(passed, failed, skipped, error, warning) ~ file,
  data = df_t,
  FUN = sum
)
dyn_por_arch$archivo <- file.path("tests", "testthat", dyn_por_arch$file)
rev_i <- merge(rev_i_est, dyn_por_arch[, c("archivo", "passed", "failed", "skipped", "error")],
               by = "archivo", all.x = TRUE)
rev_i$passed[is.na(rev_i$passed)] <- 0L
rev_i$failed[is.na(rev_i$failed)] <- 0L
rev_i$skipped[is.na(rev_i$skipped)] <- 0L
rev_i$error[is.na(rev_i$error)] <- 0L
rev_i <- rev_i[order(rev_i$archivo), ]
utils::write.csv(rev_i, file.path(dir_salidas, "rev_i_tests_resumen.csv"), row.names = FALSE)
print(rev_i, row.names = FALSE)
cat(sprintf("Total: test_that=%d | expect_* AST=%d | aserciones ejecutadas=%d (fallos=%d, errores=%d)\n",
            sum(rev_i$n_test_that), sum(rev_i$n_expect_llamadas_ast),
            sum(rev_i$passed), sum(rev_i$failed), sum(rev_i$error)))

# Funciones de R/ buscadas en tests/testthat/*.R (búsqueda por palabra completa)
textos_tests <- stats::setNames(lapply(arch_tests, leer_utf8), arch_tests)
rev_i_fns <- do.call(rbind, lapply(seq_len(nrow(rev_b_raw)), function(i) {
  r_fn <- rev_b_raw[i, ]
  pat <- paste0("\\b", r_fn$funcion, "\\b")
  arch_hits <- character(0)
  n_tot <- 0L
  for (tf in arch_tests) {
    h <- sum(grepl(pat, textos_tests[[tf]], perl = TRUE))
    if (h > 0L) {
      arch_hits <- c(arch_hits, basename(tf))
      n_tot <- n_tot + h
    }
  }
  data.frame(
    archivo_origen = r_fn$archivo,
    funcion = r_fn$funcion,
    nivel = r_fn$nivel,
    n_lineas_en_tests = n_tot,
    aparece_en_tests = n_tot > 0L,
    archivos_test = paste(arch_hits, collapse = "; "),
    stringsAsFactors = FALSE
  )
}))
utils::write.csv(rev_i_fns, file.path(dir_salidas, "rev_i_funciones_en_tests.csv"), row.names = FALSE)
cat(sprintf("Funciones de R/ que NO aparecen en ningún test (%d de %d):\n",
            sum(!rev_i_fns$aparece_en_tests), nrow(rev_i_fns)))
print(rev_i_fns[!rev_i_fns$aparece_en_tests, c("archivo_origen", "funcion", "nivel")],
      row.names = FALSE)

# ==============================================================================
# (j) renv::status() LITERAL, lintr POR ARCHIVO Y covr (SOLO LECTURA)
# ==============================================================================
cat("\n=== (j) renv::status() literal ===\n")
renv_out <- utils::capture.output(
  renv_msg <- utils::capture.output(renv::status(), type = "message"),
  type = "output"
)
renv_literal <- c(renv_out, renv_msg)
cat(paste(renv_literal, collapse = "\n"), "\n")
df_renv_lit <- data.frame(
  linea = seq_along(renv_literal),
  texto = renv_literal,
  stringsAsFactors = FALSE
)
utils::write.csv(df_renv_lit, file.path(dir_salidas, "rev_j_renv_status.csv"), row.names = FALSE)

cat("\n=== (j) lintr por archivo ===\n")
arch_lint <- c(arch_r, arch_targets, arch_tests)
rev_j_lintr <- do.call(rbind, lapply(arch_lint, function(f) {
  ll <- lintr::lint(f)
  linters_det <- if (length(ll) > 0L) {
    paste(unique(vapply(ll, `[[`, character(1L), "linter")), collapse = "; ")
  } else {
    ""
  }
  data.frame(
    archivo = f,
    grupo = grupo_archivo(f),
    n_lints = length(ll),
    linters = linters_det,
    stringsAsFactors = FALSE
  )
}))
utils::write.csv(rev_j_lintr, file.path(dir_salidas, "rev_j_lintr_archivos.csv"), row.names = FALSE)
cat(sprintf("Total lints (suma archivo por archivo en %d archivos): %d\n",
            nrow(rev_j_lintr), sum(rev_j_lintr$n_lints)))

cat("\n=== (j) covr ===\n")
covr_inst <- requireNamespace("covr", quietly = TRUE)
covr_estado <- if (covr_inst) "disponible" else "no disponible"
cat("covr instalado:", covr_inst, "| estado:", covr_estado, "\n")
if (covr_inst) {
  cov_obj <- covr::file_coverage(source_files = arch_r, test_files = arch_tests)
  cov_pct <- covr::percent_coverage(cov_obj)
  covr_estado <- sprintf("disponible (cobertura=%.2f%%)", cov_pct)
  cat("Cobertura covr:", covr_estado, "\n")
}

rev_j_entorno <- data.frame(
  herramienta = c("R", "renv", "testthat", "lintr", "covr"),
  estado = c(
    R.version.string,
    as.character(utils::packageVersion("renv")),
    sprintf("%s (passed=%d, failed=%d, error=%d)",
            as.character(utils::packageVersion("testthat")),
            sum(rev_i$passed), sum(rev_i$failed), sum(rev_i$error)),
    sprintf("%s (total_lints=%d)", as.character(utils::packageVersion("lintr")),
            sum(rev_j_lintr$n_lints)),
    covr_estado
  ),
  stringsAsFactors = FALSE
)
utils::write.csv(rev_j_entorno, file.path(dir_salidas, "rev_j_entorno.csv"), row.names = FALSE)
cat("\n[OK] Script 81 completado.\n")
