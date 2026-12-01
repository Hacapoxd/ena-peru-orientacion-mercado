# ==============================================================================
# 41_verificar_enlaces_renv.R
# Adenda al diagnostico del entorno (Paso 3a) - ESTRICTAMENTE SOLO LECTURA
#
# Objetivo: determinar si borrar .tmp/ romperia renv/library/ verificando
# enlaces (junctions/symlinks/hardlinks), configuracion activa de renv,
# tamano real en disco sin doble conteo y composicion detallada de .tmp/.
#
# Reglas de cumplimiento:
# - Solo R 4.6.1 (Rscript). Sin Python.
# - Unica escritura: diagnosticos/salidas/v5_07_enlaces_renv.csv
# - Prohibido: borrar/mover/renombrar archivos, instalar/actualizar paquetes,
#   ejecutar funciones renv modificadoras, editar archivos fuera de diagnosticos/.
# - Solo paquetes ya instalados (base, utils, fs, renv) y lectura Windows
#   (cmd /c dir /AL).
#
# Ejecucion reproducible desde la raiz del proyecto:
#   Rscript diagnosticos/41_verificar_enlaces_renv.R
# ==============================================================================

options(width = 140, scipen = 999)

cat("==============================================================================\n")
cat("ADENDA DIAGNOSTICO ENTORNO (PASO 3a): VERIFICACION ENLACES RENV Y .tmp/\n")
cat("Fecha/hora ejecucion:", format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z"), "\n")
cat("Directorio de trabajo:", normalizePath(getwd(), winslash = "/"), "\n")
cat("R version:", R.version.string, "\n")
cat("==============================================================================\n\n")

if (!requireNamespace("fs", quietly = TRUE)) {
  stop("Paquete 'fs' no disponible en .libPaths(). No se instalara nada.")
}

out_dir <- file.path("diagnosticos", "salidas")
if (!dir.exists(out_dir)) {
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
}

mb_from_bytes <- function(b) round(as.numeric(b) / (1024^2), 4)

norm_win_lower <- function(p) {
  if (is.na(p) || !nzchar(p)) return(NA_character_)
  p2 <- gsub("\\\\", "/", p)
  p2 <- sub("^//\\?/", "", p2)
  p2 <- sub("/+$", "", p2)
  tolower(p2)
}

# Recorrido recursivo estricto SIN seguir symlinks ni junctions (solo baja por type == 'directory')
walk_real_files <- function(root_path) {
  if (!fs::dir_exists(root_path)) {
    return(data.frame(
      path = character(0), size_bytes = numeric(0),
      hard_links = integer(0), stringsAsFactors = FALSE
    ))
  }
  acc_paths <- character(0)
  acc_sizes <- numeric(0)
  acc_nlink <- integer(0)
  stack <- as.character(root_path)

  while (length(stack) > 0L) {
    cur <- stack[[length(stack)]]
    stack <- stack[-length(stack)]
    info <- tryCatch(
      fs::dir_info(cur, all = TRUE, recurse = FALSE, fail = FALSE),
      error = function(e) NULL
    )
    if (is.null(info) || nrow(info) == 0L) next

    t_chr <- as.character(info$type)
    # Solo descender en directorios reales (NUNCA en symlink/junction)
    dir_idx <- which(t_chr == "directory")
    if (length(dir_idx) > 0L) {
      stack <- c(stack, as.character(info$path[dir_idx]))
    }
    file_idx <- which(t_chr == "file")
    if (length(file_idx) > 0L) {
      acc_paths <- c(acc_paths, as.character(info$path[file_idx]))
      acc_sizes <- c(acc_sizes, as.numeric(info$size[file_idx]))
      if ("hard_links" %in% names(info)) {
        acc_nlink <- c(acc_nlink, as.integer(info$hard_links[file_idx]))
      } else {
        acc_nlink <- c(acc_nlink, rep(NA_integer_, length(file_idx)))
      }
    }
  }

  data.frame(
    path = acc_paths,
    size_bytes = acc_sizes,
    hard_links = acc_nlink,
    stringsAsFactors = FALSE
  )
}

lib_rel <- "renv/library/windows/R-4.6/x86_64-w64-mingw32"
lib_win <- "renv\\library\\windows\\R-4.6\\x86_64-w64-mingw32"
tmp_abs <- normalizePath(".tmp", winslash = "/", mustWork = FALSE)
tmp_renv_abs <- normalizePath(".tmp/renv", winslash = "/", mustWork = FALSE)
tmp_low <- norm_win_lower(tmp_abs)
tmp_renv_low <- norm_win_lower(tmp_renv_abs)

# ==============================================================================
# A1. INSPECCION DE ENLACES EN renv/library/windows/R-4.6/x86_64-w64-mingw32
# ==============================================================================
cat("--- A1: ENLACES EN renv/library/windows/R-4.6/x86_64-w64-mingw32 ---\n")

# Contraste literal con cmd /c dir /AL
dir_al_out <- tryCatch(
  suppressWarnings(system2("cmd", c("/c", "dir", "/AL", lib_win), stdout = TRUE, stderr = TRUE)),
  error = function(e) paste("ERROR:", conditionMessage(e))
)
dir_al_status <- attr(dir_al_out, "status")
if (is.null(dir_al_status)) dir_al_status <- 0L

cat(sprintf("Salida literal de: cmd /c dir /AL \"%s\" (exit=%d):\n", lib_win, dir_al_status))
cat(paste(" ", dir_al_out, collapse = "\n"), "\n\n")

# Parsear lineas <JUNCTION>, <SYMLINKD>, <SYMLINK> de dir /AL
dir_al_type <- list()
dir_al_target <- list()
for (ln in dir_al_out) {
  m <- regexec("<(JUNCTION|SYMLINKD|SYMLINK)>[[:space:]]+([^\\[]+)[[:space:]]+\\[(.+)\\][[:space:]]*$", ln, perl = TRUE)
  reg <- regmatches(ln, m)[[1]]
  if (length(reg) == 4L) {
    tag <- tolower(reg[2])
    nm  <- trimws(reg[3])
    tgt <- trimws(reg[4])
    dir_al_type[[nm]]   <- tag
    dir_al_target[[nm]] <- gsub("\\\\", "/", tgt)
  }
}

# Inspeccion con fs (sin seguir enlaces)
entries <- fs::dir_info(lib_rel, all = TRUE, recurse = FALSE)
entries <- entries[order(fs::path_file(entries$path)), , drop = FALSE]

rows_a1 <- lapply(seq_len(nrow(entries)), function(i) {
  p_rel <- as.character(entries$path[i])
  pkg   <- fs::path_file(p_rel)
  t_fs  <- as.character(entries$type[i])
  is_lk <- isTRUE(fs::is_link(p_rel))

  # Destino segun fs::link_path y fs::path_real
  lp_fs <- if (is_lk) {
    tryCatch(as.character(fs::link_path(p_rel)), error = function(e) NA_character_)
  } else {
    NA_character_
  }
  pr_fs <- tryCatch(as.character(fs::path_real(p_rel)), error = function(e) NA_character_)

  # Datos desde dir /AL
  t_al  <- if (!is.null(dir_al_type[[pkg]])) dir_al_type[[pkg]] else NA_character_
  tgt_al <- if (!is.null(dir_al_target[[pkg]])) dir_al_target[[pkg]] else NA_character_

  # Clasificacion unificada
  tipo_final <- if (!is.na(t_al) && t_al == "junction") {
    "junction"
  } else if (!is.na(t_al) && t_al %in% c("symlinkd", "symlink")) {
    "symlink"
  } else if (is_lk || t_fs == "symlink") {
    "symlink"
  } else if (t_fs == "directory") {
    "carpeta_real"
  } else {
    t_fs
  }

  # Ruta destino efectiva (priorizar link_path/dir_al si es enlace, path_real si es carpeta real)
  ruta_dest <- if (tipo_final %in% c("junction", "symlink")) {
    if (!is.na(lp_fs) && nzchar(lp_fs)) {
      gsub("\\\\", "/", lp_fs)
    } else if (!is.na(tgt_al) && nzchar(tgt_al)) {
      tgt_al
    } else {
      gsub("\\\\", "/", pr_fs)
    }
  } else {
    gsub("\\\\", "/", pr_fs)
  }

  dest_low <- norm_win_lower(ruta_dest)
  pr_low   <- norm_win_lower(pr_fs)

  in_tmp <- (!is.na(dest_low) && (dest_low == tmp_low || startsWith(dest_low, paste0(tmp_low, "/")))) ||
            (!is.na(pr_low)   && (pr_low   == tmp_low || startsWith(pr_low,   paste0(tmp_low, "/"))))

  in_tmp_renv <- (!is.na(dest_low) && (dest_low == tmp_renv_low || startsWith(dest_low, paste0(tmp_renv_low, "/")))) ||
                 (!is.na(pr_low)   && (pr_low   == tmp_renv_low || startsWith(pr_low,   paste0(tmp_renv_low, "/"))))

  # Verificar si el destino existe (enlace valido) y, si es carpeta real, medir tamano real y hardlinks
  valido <- if (tipo_final %in% c("junction", "symlink")) {
    !is.na(pr_fs) && fs::dir_exists(pr_fs)
  } else {
    fs::dir_exists(p_rel)
  }

  real_mb <- 0
  n_real_files <- 0L
  n_hardlinked_files <- 0L
  if (tipo_final == "carpeta_real") {
    wf <- walk_real_files(p_rel)
    real_mb <- mb_from_bytes(sum(wf$size_bytes, na.rm = TRUE))
    n_real_files <- nrow(wf)
    n_hardlinked_files <- sum(!is.na(wf$hard_links) & wf$hard_links > 1L)
  }

  data.frame(
    paquete = pkg,
    tipo = tipo_final,
    ruta_destino = ruta_dest,
    dentro_tmp = in_tmp,
    dentro_tmp_renv = in_tmp_renv,
    tipo_fs = t_fs,
    tipo_dir_al = ifelse(is.na(t_al), "ninguno", t_al),
    ruta_path_real = gsub("\\\\", "/", pr_fs),
    enlace_valido = valido,
    tamano_real_mb = real_mb,
    n_archivos_reales = n_real_files,
    n_archivos_hardlink_gt1 = n_hardlinked_files,
    stringsAsFactors = FALSE
  )
})

df_a1 <- do.call(rbind, rows_a1)
csv_out <- file.path(out_dir, "v5_07_enlaces_renv.csv")
write.csv(df_a1, csv_out, row.names = FALSE, fileEncoding = "UTF-8")

cat("Muestra primeros 10 registros de v5_07_enlaces_renv.csv:\n")
print(head(df_a1[, c("paquete", "tipo", "dentro_tmp", "dentro_tmp_renv", "tipo_fs", "tipo_dir_al", "tamano_real_mb", "n_archivos_hardlink_gt1")], 10), row.names = FALSE)
cat("\n")

# ==============================================================================
# A2. CONTEOS
# ==============================================================================
cat("--- A2: CONTEO DE CARPETAS REALES VS ENLACES ---\n")
n_total <- nrow(df_a1)
n_real <- sum(df_a1$tipo == "carpeta_real")
n_junc <- sum(df_a1$tipo == "junction")
n_syml <- sum(df_a1$tipo == "symlink")
n_links <- n_junc + n_syml
n_links_tmp <- sum(df_a1$tipo %in% c("junction", "symlink") & df_a1$dentro_tmp)
n_links_tmp_renv <- sum(df_a1$tipo %in% c("junction", "symlink") & df_a1$dentro_tmp_renv)
n_links_rotos <- sum(df_a1$tipo %in% c("junction", "symlink") & !df_a1$enlace_valido)
n_real_with_hl <- sum(df_a1$tipo == "carpeta_real" & df_a1$n_archivos_hardlink_gt1 > 0L)
tot_hl_files <- sum(df_a1$n_archivos_hardlink_gt1, na.rm = TRUE)

cat("Total entradas en renv/library/windows/R-4.6/x86_64-w64-mingw32:", n_total, "\n")
cat("  - Carpetas reales:", n_real, "\n")
cat("  - Enlaces totales (junction + symlink):", n_links, sprintf("(junction=%d, symlink=%d)\n", n_junc, n_syml))
cat("  - Enlaces que apuntan dentro de .tmp/:", n_links_tmp, "\n")
cat("  - Enlaces que apuntan dentro de .tmp/renv/:", n_links_tmp_renv, "\n")
cat("  - Enlaces rotos:", n_links_rotos, "\n")
cat("  - Carpetas reales con archivos con hard_links > 1:", n_real_with_hl, sprintf("(total archivos hardlink>1: %d)\n", tot_hl_files))

if (n_real > 0L && n_real < n_total) {
  cat("Paquetes que son CARPETA REAL:\n  ", paste(df_a1$paquete[df_a1$tipo == "carpeta_real"], collapse = ", "), "\n")
}
if (n_links > 0L && n_links < n_total) {
  cat("Paquetes que son ENLACE:\n  ", paste(df_a1$paquete[df_a1$tipo %in% c("junction", "symlink")], collapse = ", "), "\n")
}
cat("\n")

# ==============================================================================
# A3. RUTAS Y CONFIGURACION ACTIVA DE RENV (SOLO LECTURA, DENTRO DE tryCatch)
# ==============================================================================
cat("--- A3: RUTAS Y CONFIGURACION ACTIVA DE RENV (SOLO LECTURA) ---\n")

safe_eval_print <- function(label, expr) {
  val <- tryCatch(eval(expr), error = function(e) paste0("ERROR: ", conditionMessage(e)))
  cat(sprintf("  %-30s => ", label))
  if (length(val) == 1L && is.null(names(val))) {
    cat(as.character(val), "\n")
  } else {
    cat("\n")
    print(val)
  }
  invisible(val)
}

safe_eval_print("renv::paths$root()", quote(renv::paths$root()))
safe_eval_print("renv::paths$cache()", quote(renv::paths$cache()))
safe_eval_print("renv::paths$library()", quote(renv::paths$library()))
safe_eval_print("renv::settings$use.cache()", quote(renv::settings$use.cache()))
cat("  Sys.getenv(c('RENV_PATHS_ROOT','RENV_PATHS_CACHE','TMP')):\n")
ev_vals <- tryCatch(
  Sys.getenv(c("RENV_PATHS_ROOT", "RENV_PATHS_CACHE", "TMP"), unset = "<UNSET>"),
  error = function(e) paste0("ERROR: ", conditionMessage(e))
)
print(ev_vals)
cat("\n")

# ==============================================================================
# A4. TAMANO REAL EN DISCO SIN DOBLE CONTEO
# ==============================================================================
cat("--- A4: TAMANO REAL EN DISCO SIN DOBLE CONTEO ---\n")

# 1) .tmp/renv (sin seguir enlaces)
wf_tmp_renv <- walk_real_files(".tmp/renv")
sz_tmp_renv_b <- sum(wf_tmp_renv$size_bytes, na.rm = TRUE)
sz_tmp_renv_mb <- mb_from_bytes(sz_tmp_renv_b)

# 2) renv/library completo SIN seguir enlaces (incluye carpetas reales + cualquier archivo en renv/library)
wf_renv_lib <- walk_real_files("renv/library")
sz_renv_lib_real_b <- sum(wf_renv_lib$size_bytes, na.rm = TRUE)
sz_renv_lib_real_mb <- mb_from_bytes(sz_renv_lib_real_b)
n_renv_lib_real_files <- nrow(wf_renv_lib)

# 3) Verificar tamano aparente (siguiendo enlaces con list.files) para evidenciar el doble conteo
lf_apparent <- list.files("renv/library", all.files = TRUE, recursive = TRUE, full.names = TRUE, no.. = TRUE)
fi_apparent <- file.info(lf_apparent)
sz_renv_lib_app_b <- sum(as.numeric(fi_apparent$size[!is.na(fi_apparent$isdir) & !fi_apparent$isdir]), na.rm = TRUE)
sz_renv_lib_app_mb <- mb_from_bytes(sz_renv_lib_app_b)

# 4) Verificar otros subelementos dentro de renv/library (ej. .renv-staging)
renv_lib_children <- fs::dir_info("renv/library", all = TRUE, recurse = FALSE)
cat("Contenido directo de renv/library/:\n")
print(data.frame(
  ruta = as.character(renv_lib_children$path),
  tipo = as.character(renv_lib_children$type),
  stringsAsFactors = FALSE
), row.names = FALSE)

# 5) Tamano real combinado sin doble conteo de (.tmp/renv + renv/library real)
sz_combined_no_dup_mb <- mb_from_bytes(sz_tmp_renv_b + sz_renv_lib_real_b)

cat("\nResumen de tamanos en disco (sin doble conteo):\n")
df_a4 <- data.frame(
  concepto = c(
    ".tmp/renv (real en disco, sin seguir enlaces)",
    "renv/library (SOLO carpetas/archivos reales, sin seguir enlaces)",
    "renv/library (aparente siguiendo enlaces - contiene doble conteo)",
    "Total real combinado (.tmp/renv + renv/library real, sin doble conteo)"
  ),
  n_archivos = c(
    nrow(wf_tmp_renv),
    n_renv_lib_real_files,
    sum(!is.na(fi_apparent$isdir) & !fi_apparent$isdir),
    nrow(wf_tmp_renv) + n_renv_lib_real_files
  ),
  tamano_mb = c(
    sz_tmp_renv_mb,
    sz_renv_lib_real_mb,
    sz_renv_lib_app_mb,
    sz_combined_no_dup_mb
  ),
  tamano_bytes = c(
    sz_tmp_renv_b,
    sz_renv_lib_real_b,
    sz_renv_lib_app_b,
    sz_tmp_renv_b + sz_renv_lib_real_b
  ),
  stringsAsFactors = FALSE
)
print(df_a4, row.names = FALSE)
cat("\n")

# ==============================================================================
# A5. COMPOSICION DETALLADA DE .tmp/
# ==============================================================================
cat("--- A5: COMPOSICION DETALLADA DE .tmp/ ---\n")

# Subcarpetas y archivos directos de .tmp/renv/
tmp_renv_lvl1 <- if (fs::dir_exists(".tmp/renv")) fs::dir_info(".tmp/renv", all = TRUE, recurse = FALSE) else NULL
rows_a5 <- list()

if (!is.null(tmp_renv_lvl1) && nrow(tmp_renv_lvl1) > 0L) {
  for (i in seq_len(nrow(tmp_renv_lvl1))) {
    p <- as.character(tmp_renv_lvl1$path[i])
    nm <- fs::path_file(p)
    tp <- as.character(tmp_renv_lvl1$type[i])
    if (tp == "directory") {
      wf <- walk_real_files(p)
      rows_a5[[length(rows_a5) + 1L]] <- data.frame(
        categoria = paste0(".tmp/renv/", nm),
        tipo_item = "carpeta",
        n_entradas = 1L,
        n_archivos = nrow(wf),
        tamano_mb = mb_from_bytes(sum(wf$size_bytes, na.rm = TRUE)),
        tamano_bytes = sum(wf$size_bytes, na.rm = TRUE),
        stringsAsFactors = FALSE
      )
    } else {
      sz <- as.numeric(tmp_renv_lvl1$size[i])
      rows_a5[[length(rows_a5) + 1L]] <- data.frame(
        categoria = paste0(".tmp/renv/", nm),
        tipo_item = tp,
        n_entradas = 1L,
        n_archivos = 1L,
        tamano_mb = mb_from_bytes(sz),
        tamano_bytes = sz,
        stringsAsFactors = FALSE
      )
    }
  }
}

# Verificar explicitamente renv/cache y renv/sandbox si no existieran
if (!fs::dir_exists(".tmp/renv/cache")) {
  rows_a5[[length(rows_a5) + 1L]] <- data.frame(
    categoria = ".tmp/renv/cache (NO EXISTE)", tipo_item = "ausente",
    n_entradas = 0L, n_archivos = 0L, tamano_mb = 0, tamano_bytes = 0,
    stringsAsFactors = FALSE
  )
}
if (!fs::dir_exists(".tmp/renv/sandbox")) {
  rows_a5[[length(rows_a5) + 1L]] <- data.frame(
    categoria = ".tmp/renv/sandbox (NO EXISTE)", tipo_item = "ausente",
    n_entradas = 0L, n_archivos = 0L, tamano_mb = 0, tamano_bytes = 0,
    stringsAsFactors = FALSE
  )
}

# Resto de elementos directos en .tmp/ (excluyendo .tmp/renv)
tmp_lvl1 <- fs::dir_info(".tmp", all = TRUE, recurse = FALSE)
tmp_other <- tmp_lvl1[fs::path_file(tmp_lvl1$path) != "renv", , drop = FALSE]
nms_other <- fs::path_file(tmp_other$path)

idx_rtmp <- which(grepl("^Rtmp", nms_other))
idx_rscr <- which(grepl("^Rscript", nms_other))
idx_rest <- setdiff(seq_len(nrow(tmp_other)), c(idx_rtmp, idx_rscr))

# Rtmp*
if (length(idx_rtmp) > 0L) {
  rtmp_files <- 0L
  rtmp_bytes <- 0
  for (idx in idx_rtmp) {
    p <- as.character(tmp_other$path[idx])
    if (as.character(tmp_other$type[idx]) == "directory") {
      wf <- walk_real_files(p)
      rtmp_files <- rtmp_files + nrow(wf)
      rtmp_bytes <- rtmp_bytes + sum(wf$size_bytes, na.rm = TRUE)
    } else {
      rtmp_files <- rtmp_files + 1L
      rtmp_bytes <- rtmp_bytes + as.numeric(tmp_other$size[idx])
    }
  }
  rows_a5[[length(rows_a5) + 1L]] <- data.frame(
    categoria = ".tmp/Rtmp*",
    tipo_item = "carpetas_temporales_R",
    n_entradas = length(idx_rtmp),
    n_archivos = rtmp_files,
    tamano_mb = mb_from_bytes(rtmp_bytes),
    tamano_bytes = rtmp_bytes,
    stringsAsFactors = FALSE
  )
}

# Rscript*
if (length(idx_rscr) > 0L) {
  rscr_bytes <- sum(as.numeric(tmp_other$size[idx_rscr]), na.rm = TRUE)
  rows_a5[[length(rows_a5) + 1L]] <- data.frame(
    categoria = ".tmp/Rscript*",
    tipo_item = "archivos_temporales_Rscript",
    n_entradas = length(idx_rscr),
    n_archivos = length(idx_rscr),
    tamano_mb = mb_from_bytes(rscr_bytes),
    tamano_bytes = rscr_bytes,
    stringsAsFactors = FALSE
  )
}

# Otros
if (length(idx_rest) > 0L) {
  for (idx in idx_rest) {
    p <- as.character(tmp_other$path[idx])
    tp <- as.character(tmp_other$type[idx])
    if (tp == "directory") {
      wf <- walk_real_files(p)
      sz <- sum(wf$size_bytes, na.rm = TRUE)
      nf <- nrow(wf)
    } else {
      sz <- as.numeric(tmp_other$size[idx])
      nf <- 1L
    }
    rows_a5[[length(rows_a5) + 1L]] <- data.frame(
      categoria = paste0(".tmp/", fs::path_file(p), " (otro)"),
      tipo_item = tp,
      n_entradas = 1L,
      n_archivos = nf,
      tamano_mb = mb_from_bytes(sz),
      tamano_bytes = sz,
      stringsAsFactors = FALSE
    )
  }
}

df_a5 <- do.call(rbind, rows_a5)
print(df_a5[, c("categoria", "tipo_item", "n_entradas", "n_archivos", "tamano_mb")], row.names = FALSE)
cat(sprintf("Total .tmp/ (sin seguir enlaces): %.4f MB en %d archivos regulares\n\n",
            sum(df_a5$tamano_mb, na.rm = TRUE), sum(df_a5$n_archivos, na.rm = TRUE)))

# ==============================================================================
# A6. SINTESIS DE IMPACTO AL BORRAR .tmp/
# ==============================================================================
cat("--- A6: IMPACTO DE BORRAR .tmp/ SOBRE renv/library ---\n")
rotos_si_borra_tmp <- df_a1$paquete[df_a1$tipo %in% c("junction", "symlink") & df_a1$dentro_tmp]
cat("Paquetes que quedarian ROTOS (enlaces apuntando a .tmp/):", length(rotos_si_borra_tmp), "de", nrow(df_a1), "\n")
if (length(rotos_si_borra_tmp) > 0L) {
  cat("Lista paquetes afectados:\n  ", paste(rotos_si_borra_tmp, collapse = ", "), "\n")
}
cat("Paquetes con carpeta real independiente (sin enlace a .tmp/):", n_real, "de", nrow(df_a1), "\n")

cat("\n==============================================================================\n")
cat(sprintf("CSV generado: %s | existe=%s | bytes=%s\n", csv_out, file.exists(csv_out), file.info(csv_out)$size))
cat("==============================================================================\n")
