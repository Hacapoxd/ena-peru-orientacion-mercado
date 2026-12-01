# ==============================================================================
# 40_diagnostico_entorno.R
# Auditoria de diagnostico del entorno del proyecto (ESTRICTO SOLO LECTURA)
#
# Reglas de cumplimiento:
# - Solo R (R 4.6.1). Sin Python.
# - Unicas escrituras permitidas: 6 CSVs v5_*.csv en diagnosticos/salidas/.
# - Prohibido: install.packages, remove.packages, renv::init/restore/snapshot/
#   install/clean/activate, git con escritura, tar_make, borrar/mover/editar
#   archivos fuera de diagnosticos/.
# - DuckDB solo con read_only = TRUE y memory_limit = '3GB'.
# - Enmascaramiento de cualquier token, clave o contrasena.
#
# Ejecucion reproducible desde la raiz del proyecto:
#   Rscript diagnosticos/40_diagnostico_entorno.R
# ==============================================================================

options(width = 140, scipen = 999)

cat("==============================================================================\n")
cat("DIAGNOSTICO DEL ENTORNO DEL PROYECTO (MODO ESTRICTAMENTE SOLO LECTURA)\n")
cat("Fecha/hora ejecucion:", format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z"), "\n")
cat("Directorio de trabajo:", normalizePath(getwd(), winslash = "/"), "\n")
cat("R version:", R.version.string, "\n")
cat("R_HOME:", normalizePath(R.home(), winslash = "/"), "\n")
cat("==============================================================================\n\n")

# Verificar directorio de salidas (ya existente; no toca nada fuera de diagnosticos/)
out_dir <- file.path("diagnosticos", "salidas")
if (!dir.exists(out_dir)) {
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
}

# ------------------------------------------------------------------------------
# Funciones auxiliares (solo lectura y enmascaramiento de secretos)
# ------------------------------------------------------------------------------

mask_secrets <- function(lines) {
  if (length(lines) == 0) return(lines)
  out <- lines
  # 1. Variables KEY=VAL cuyo nombre sugiera credencial/secreto (sin confundir PATH con PAT)
  pat_var <- paste0(
    "^([[:space:]]*(?:export[[:space:]]+)?[A-Za-z0-9_.-]*",
    "(?:TOKEN|(?<![A-Za-z])PAT(?![A-Za-z])|API[_.-]?KEY|SECRET|PASS(?:WORD)?|(?<![A-Za-z])PWD(?![A-Za-z])|CRED(?:ENTIAL)?|AUTH|PRIVATE[_.-]?KEY|BEARER|COOKIE|SESSION[_.-]?ID)",
    "[A-Za-z0-9_.-]*[[:space:]]*=[[:space:]]*).*$"
  )
  out <- sub(pat_var, "\\1****", out, ignore.case = TRUE, perl = TRUE)
  # 2. Credenciales embebidas en URLs (https://user:pass@host)
  out <- gsub("(https?://[^:@/[:space:]]+:)([^@/[:space:]]+)(@)", "\\1****\\3", out, perl = TRUE)
  # 3. Prefijos comunes de tokens en cualquier lugar de la linea
  out <- gsub("(ghp_|github_pat_|gho_|ghu_|ghs_|ghr_|sk-|AKIA|AIza|xox[baprs]-)[A-Za-z0-9_\\-]+", "\\1****", out, perl = TRUE)
  out
}

safe_read_masked <- function(path) {
  exists_flag <- file.exists(path)
  if (!exists_flag) {
    return(list(path = path, status = "NO_EXISTE_O_NO_ACCESIBLE", lines = character(0)))
  }
  if (dir.exists(path)) {
    return(list(path = path, status = "ES_DIRECTORIO", lines = character(0)))
  }
  tryCatch(
    {
      raw_lines <- readLines(path, warn = FALSE, encoding = "UTF-8")
      list(path = path, status = "OK", lines = mask_secrets(raw_lines))
    },
    error = function(e) {
      list(path = path, status = paste0("ERROR_LECTURA: ", conditionMessage(e)), lines = character(0))
    }
  )
}

fmt_mtime <- function(x) {
  ifelse(is.na(x), NA_character_, format(x, "%Y-%m-%d %H:%M:%S"))
}

mb_from_bytes <- function(b) {
  round(as.numeric(b) / (1024^2), 4)
}

run_cmd_capture <- function(cmd, args = character()) {
  tryCatch(
    {
      out <- suppressWarnings(system2(cmd, args = args, stdout = TRUE, stderr = TRUE))
      st <- attr(out, "status")
      list(ok = is.null(st) || identical(st, 0L), status = if (is.null(st)) 0L else st, output = out)
    },
    error = function(e) {
      list(ok = FALSE, status = NA_integer_, output = paste("ERROR:", conditionMessage(e)))
    }
  )
}

# Lectura directa y confiable de paquetes instalados mediante DESCRIPTION (read.dcf)
# Evita fallos de installed.packages() con enlaces/junturas o cache en Windows
read_lib_packages <- function(lib_path) {
  empty_df <- data.frame(
    Package = character(0), Version = character(0),
    Built = character(0), Priority = character(0),
    stringsAsFactors = FALSE
  )
  if (is.na(lib_path) || !nzchar(lib_path) || !dir.exists(lib_path)) return(empty_df)
  subdirs <- list.files(lib_path, full.names = TRUE, recursive = FALSE, all.files = FALSE)
  if (length(subdirs) == 0) return(empty_df)
  desc_files <- file.path(subdirs, "DESCRIPTION")
  desc_files <- desc_files[file.exists(desc_files)]
  if (length(desc_files) == 0) return(empty_df)

  rows <- lapply(desc_files, function(df_path) {
    tryCatch(
      {
        dcf <- read.dcf(df_path, fields = c("Package", "Version", "Built", "Priority"))
        data.frame(
          Package  = as.character(dcf[1, "Package"]),
          Version  = as.character(dcf[1, "Version"]),
          Built    = as.character(dcf[1, "Built"]),
          Priority = ifelse(is.na(dcf[1, "Priority"]), "", as.character(dcf[1, "Priority"])),
          stringsAsFactors = FALSE
        )
      },
      error = function(e) NULL
    )
  })
  rows <- Filter(Negate(is.null), rows)
  if (length(rows) == 0) return(empty_df)
  out <- do.call(rbind, rows)
  out <- out[order(out$Package), , drop = FALSE]
  rownames(out) <- NULL
  out
}

# Escaneo maestro de archivos del proyecto (reutilizado en T1, T2, T7, T8, T9, T10)
cat("[SCAN] Escaneando arbol completo de archivos del proyecto...\n")
all_files_raw <- list.files(".", all.files = TRUE, recursive = TRUE, full.names = TRUE, no.. = TRUE)
all_files_rel <- sub("^\\./", "", all_files_raw)
fi_all <- file.info(all_files_raw)
master_files <- data.frame(
  ruta = all_files_rel,
  tamano_bytes = as.numeric(fi_all$size),
  tamano_mb = mb_from_bytes(fi_all$size),
  isdir = !is.na(fi_all$isdir) & fi_all$isdir,
  mtime = fi_all$mtime,
  fecha_modificacion = fmt_mtime(fi_all$mtime),
  stringsAsFactors = FALSE
)
master_files <- master_files[!master_files$isdir, , drop = FALSE]
cat(sprintf("[SCAN] Total archivos regulares encontrados en proyecto: %d (%.2f MB)\n\n",
            nrow(master_files), sum(master_files$tamano_bytes, na.rm = TRUE) / (1024^2)))

split_parts <- strsplit(master_files$ruta, "/", fixed = TRUE)
master_files$lvl1 <- vapply(split_parts, function(x) x[1], character(1))
master_files$lvl2 <- vapply(split_parts, function(x) if (length(x) >= 2) paste(x[1:2], collapse = "/") else NA_character_, character(1))

# ==============================================================================
# T1. INVENTARIO DE LA RAIZ (ARBOL HASTA 2 NIVELES) Y ESPACIO LIBRE EN DISCO
# ==============================================================================
cat("--- T1: INVENTARIO DE LA RAIZ (HASTA 2 NIVELES) Y ESPACIO EN DISCO ---\n")

lvl1_entries <- sort(list.files(".", all.files = TRUE, recursive = FALSE, full.names = FALSE, no.. = TRUE))
rows_t1 <- list()

for (e1 in lvl1_entries) {
  info1 <- file.info(e1)
  is_d1 <- isTRUE(info1$isdir)
  if (is_d1) {
    sub_idx <- which(master_files$lvl1 == e1)
    sz_b <- sum(master_files$tamano_bytes[sub_idx], na.rm = TRUE)
    n_f <- length(sub_idx)
  } else {
    sz_b <- as.numeric(info1$size)
    n_f <- 1L
  }
  rows_t1[[length(rows_t1) + 1L]] <- data.frame(
    nivel = 1L,
    ruta = e1,
    tipo = if (is_d1) "carpeta" else "archivo",
    tamano_mb = mb_from_bytes(sz_b),
    tamano_bytes = sz_b,
    n_archivos_internos = n_f,
    fecha_modificacion = fmt_mtime(info1$mtime),
    stringsAsFactors = FALSE
  )

  if (is_d1) {
    lvl2_entries <- sort(list.files(e1, all.files = TRUE, recursive = FALSE, full.names = FALSE, no.. = TRUE))
    for (e2 in lvl2_entries) {
      rel2 <- paste0(e1, "/", e2)
      info2 <- file.info(rel2)
      is_d2 <- isTRUE(info2$isdir)
      if (is_d2) {
        sub_idx2 <- which(master_files$lvl2 == rel2)
        sz_b2 <- sum(master_files$tamano_bytes[sub_idx2], na.rm = TRUE)
        n_f2 <- length(sub_idx2)
      } else {
        sz_b2 <- as.numeric(info2$size)
        n_f2 <- 1L
      }
      rows_t1[[length(rows_t1) + 1L]] <- data.frame(
        nivel = 2L,
        ruta = rel2,
        tipo = if (is_d2) "carpeta" else "archivo",
        tamano_mb = mb_from_bytes(sz_b2),
        tamano_bytes = sz_b2,
        n_archivos_internos = n_f2,
        fecha_modificacion = fmt_mtime(info2$mtime),
        stringsAsFactors = FALSE
      )
    }
  }
}

df_t1 <- do.call(rbind, rows_t1)
write.csv(df_t1, file.path(out_dir, "v5_01_arbol_raiz.csv"), row.names = FALSE, fileEncoding = "UTF-8")

cat("Resumen Nivel 1 (raiz):\n")
df_t1_l1 <- df_t1[df_t1$nivel == 1L, ]
print(df_t1_l1[, c("ruta", "tipo", "tamano_mb", "n_archivos_internos", "fecha_modificacion")], row.names = FALSE)
cat(sprintf("Total proyecto (Nivel 1): %.2f MB en %d archivos regulares (filas CSV niveles 1-2: %d)\n",
            sum(df_t1_l1$tamano_mb, na.rm = TRUE),
            sum(df_t1_l1$n_archivos_internos, na.rm = TRUE),
            nrow(df_t1)))

# Espacio libre en disco (Windows, sin Python)
cmd_disk <- run_cmd_capture("cmd", c("/c", "dir", "/-c", "."))
cat("\nEspacio en disco (cmd dir /-c, ultimas 2 lineas):\n")
cat(paste(" ", tail(cmd_disk$output, 2), collapse = "\n"), "\n")
free_line <- grep("bytes", tail(cmd_disk$output, 2), value = TRUE)
if (length(free_line) > 0) {
  m <- regmatches(free_line[length(free_line)], regexpr("[0-9]{6,}", free_line[length(free_line)]))
  if (length(m) == 1 && nzchar(m)) {
    free_b <- as.numeric(m)
    cat(sprintf("Espacio libre parseado: %.0f bytes = %.2f MB = %.2f GB (GiB)\n\n",
                free_b, free_b / (1024^2), free_b / (1024^3)))
  }
}

# ==============================================================================
# T2. CARPETA Rlibs Y LIBRERIAS DE PAQUETES R DETECTADAS
# ==============================================================================
cat("--- T2: CARPETA Rlibs Y LIBRERIAS DE R ---\n")

wd_norm <- normalizePath(getwd(), winslash = "/")
parent_dir <- dirname(wd_norm)
home_tilde <- normalizePath(path.expand("~"), winslash = "/", mustWork = FALSE)
userprofile <- normalizePath(Sys.getenv("USERPROFILE"), winslash = "/", mustWork = FALSE)

# Extraer rutas R_LIBS / R_LIBS_USER si existieran en .Renviron de usuario o proyecto
renviron_candidates <- unique(c(
  ".Renviron",
  file.path(home_tilde, ".Renviron"),
  file.path(userprofile, ".Renviron"),
  file.path(userprofile, "Documents", ".Renviron"),
  file.path(userprofile, "OneDrive", "Documents", ".Renviron"),
  file.path(userprofile, "OneDrive", "Documentos", ".Renviron")
))
extra_rlibs_from_env <- character(0)
for (ef in renviron_candidates) {
  if (file.exists(ef) && !dir.exists(ef)) {
    elns <- tryCatch(readLines(ef, warn = FALSE, encoding = "UTF-8"), error = function(e) character(0))
    hits <- grep("^[[:space:]]*R_LIBS(_USER|_SITE)?[[:space:]]*=", elns, value = TRUE)
    for (h in hits) {
      val <- trimws(sub("^[^=]+=", "", h))
      val <- gsub('^["\']|["\']$', "", val)
      val <- path.expand(val)
      if (nzchar(val)) extra_rlibs_from_env <- c(extra_rlibs_from_env, unlist(strsplit(val, ";", fixed = TRUE)))
    }
  }
}

# Buscar cualquier carpeta llamada Rlibs en ubicaciones candidatas (incluyendo R_LIBS de .Renviron)
rlibs_candidates <- unique(c(
  file.path(wd_norm, "Rlibs"),
  file.path(parent_dir, "Rlibs"),
  file.path(home_tilde, "Rlibs"),
  file.path(userprofile, "Rlibs"),
  file.path(userprofile, "Documents", "Rlibs"),
  file.path(userprofile, "Documentos", "Rlibs"),
  file.path(userprofile, "OneDrive", "Documents", "Rlibs"),
  file.path(userprofile, "OneDrive", "Documentos", "Rlibs"),
  file.path(userprofile, "Downloads", "Rlibs"),
  file.path(userprofile, "Desktop", "Rlibs"),
  "C:/Rlibs",
  "C:/R/Rlibs",
  extra_rlibs_from_env
))

# Tambien buscar en subcarpetas directas de Documents y OneDrive si son accesibles
for (base_d in c(file.path(userprofile, "Documents"), file.path(userprofile, "OneDrive"),
                 file.path(userprofile, "OneDrive", "Documents"), file.path(userprofile, "OneDrive", "Documentos"))) {
  if (dir.exists(base_d)) {
    sub_hits <- grep("rlib", list.files(base_d, full.names = TRUE), ignore.case = TRUE, value = TRUE)
    if (length(sub_hits) > 0) rlibs_candidates <- unique(c(rlibs_candidates, sub_hits))
  }
}

ws_dirs <- list.dirs(".", recursive = TRUE, full.names = TRUE)
ws_rlibs <- grep("(^|/)rlibs$", ws_dirs, ignore.case = TRUE, value = TRUE)
if (length(ws_rlibs) > 0) {
  rlibs_candidates <- unique(c(normalizePath(ws_rlibs, winslash = "/", mustWork = FALSE), rlibs_candidates))
}

rlibs_found <- character(0)
cat("Verificacion de rutas candidatas para carpeta 'Rlibs':\n")
for (p in rlibs_candidates) {
  de <- dir.exists(p)
  st <- if (de) "EXISTE_ACCESIBLE" else "NO_EXISTE_O_NO_ACCESIBLE"
  cat(sprintf("  - %-58s -> %s\n", p, st))
  if (de) rlibs_found <- c(rlibs_found, p)
}

renv_lib_rel <- "renv/library/windows/R-4.6/x86_64-w64-mingw32"
renv_lib_abs <- if (dir.exists(renv_lib_rel)) normalizePath(renv_lib_rel, winslash = "/") else NA_character_
r_libs_user_default <- Sys.getenv("RENV_DEFAULT_R_LIBS_USER", unset = "")
if (!nzchar(r_libs_user_default)) r_libs_user_default <- Sys.getenv("R_LIBS_USER", unset = "")
r_sys_lib <- normalizePath(R.home("library"), winslash = "/")
r441_lib <- "C:/R/R-4.4.1/library"

inspect_r_library <- function(lib_path, label, es_rlibs = FALSE, precomp_prefix = NULL) {
  if (is.na(lib_path) || !nzchar(lib_path) || !dir.exists(lib_path)) {
    return(list(
      summary = data.frame(
        etiqueta = label, ruta = ifelse(is.na(lib_path), "", lib_path),
        es_carpeta_rlibs = es_rlibs, existe_accesible = FALSE,
        tamano_mb = NA_real_, n_paquetes = NA_integer_,
        stringsAsFactors = FALSE
      ),
      pkgs = NULL
    ))
  }
  if (!is.null(precomp_prefix)) {
    idx <- startsWith(master_files$ruta, precomp_prefix)
    sz_mb <- mb_from_bytes(sum(master_files$tamano_bytes[idx], na.rm = TRUE))
  } else {
    f_list <- list.files(lib_path, all.files = TRUE, recursive = TRUE, full.names = TRUE, no.. = TRUE)
    fi <- file.info(f_list)
    sz_mb <- mb_from_bytes(sum(as.numeric(fi$size[!fi$isdir]), na.rm = TRUE))
  }
  ip <- read_lib_packages(lib_path)
  if (nrow(ip) > 0) {
    pkgs_df <- data.frame(
      libreria_origen = label,
      es_carpeta_rlibs = es_rlibs,
      ruta_libreria = normalizePath(lib_path, winslash = "/"),
      paquete = ip$Package,
      version = ip$Version,
      built_r = ip$Built,
      priority = ip$Priority,
      stringsAsFactors = FALSE
    )
  } else {
    pkgs_df <- NULL
  }
  list(
    summary = data.frame(
      etiqueta = label, ruta = normalizePath(lib_path, winslash = "/"),
      es_carpeta_rlibs = es_rlibs, existe_accesible = TRUE,
      tamano_mb = sz_mb, n_paquetes = nrow(ip),
      stringsAsFactors = FALSE
    ),
    pkgs = pkgs_df
  )
}

lib_checks <- list()
for (rp in rlibs_found) {
  lib_checks[[length(lib_checks) + 1L]] <- inspect_r_library(rp, "Rlibs", es_rlibs = TRUE)
}
lib_checks[[length(lib_checks) + 1L]] <- inspect_r_library(
  renv_lib_abs, "renv_project_library", es_rlibs = FALSE,
  precomp_prefix = paste0(renv_lib_rel, "/")
)
lib_checks[[length(lib_checks) + 1L]] <- inspect_r_library(r_libs_user_default, "R_LIBS_USER_default", es_rlibs = FALSE)
lib_checks[[length(lib_checks) + 1L]] <- inspect_r_library(r_sys_lib, "R_4.6.1_system_library", es_rlibs = FALSE)
if (dir.exists(r441_lib)) {
  # Para R-4.4.1 solo contar paquetes y verificar existencia (evitar re-escaneo lento fuera del proyecto)
  ip441 <- read_lib_packages(r441_lib)
  lib_checks[[length(lib_checks) + 1L]] <- list(
    summary = data.frame(
      etiqueta = "R_4.4.1_system_library", ruta = r441_lib,
      es_carpeta_rlibs = FALSE, existe_accesible = TRUE,
      tamano_mb = NA_real_, n_paquetes = nrow(ip441),
      stringsAsFactors = FALSE
    ),
    pkgs = NULL
  )
}

df_libs_summary <- do.call(rbind, lapply(lib_checks, `[[`, "summary"))
cat("\nResumen de librerias R verificadas:\n")
print(df_libs_summary, row.names = FALSE)

if (length(rlibs_found) > 0) {
  pkgs_for_v5_02 <- do.call(rbind, lapply(lib_checks[seq_along(rlibs_found)], `[[`, "pkgs"))
} else {
  non_sys <- Filter(function(x) !is.null(x$pkgs) && x$summary$etiqueta %in% c("renv_project_library", "R_LIBS_USER_default"), lib_checks)
  if (length(non_sys) > 0) {
    pkgs_for_v5_02 <- do.call(rbind, lapply(non_sys, `[[`, "pkgs"))
  } else {
    pkgs_for_v5_02 <- data.frame(
      libreria_origen = character(0), es_carpeta_rlibs = logical(0),
      ruta_libreria = character(0), paquete = character(0),
      version = character(0), built_r = character(0), priority = character(0),
      stringsAsFactors = FALSE
    )
  }
}
write.csv(pkgs_for_v5_02, file.path(out_dir, "v5_02_rlibs_paquetes.csv"), row.names = FALSE, fileEncoding = "UTF-8")

cat(sprintf("\nCarpetas literalmente llamadas 'Rlibs' encontradas: %d\n", length(rlibs_found)))
if (nrow(pkgs_for_v5_02) > 0) {
  built_ver <- sub("^R ([0-9.]+);.*$", "R \\1", pkgs_for_v5_02$built_r)
  cat("Distribucion de R de compilacion ('Built') en v5_02_rlibs_paquetes.csv:\n")
  print(table(pkgs_for_v5_02$libreria_origen, built_ver))
}
cat("\n")

# ==============================================================================
# T3. CONFIGURACION DE R (.Renviron, .Rprofile, .libPaths normal vs --vanilla)
# ==============================================================================
cat("--- T3: CONFIGURACION DE R ---\n")

cfg_paths <- unique(c(
  ".Renviron",
  ".Rprofile",
  file.path(home_tilde, ".Renviron"),
  file.path(home_tilde, ".Rprofile"),
  file.path(userprofile, ".Renviron"),
  file.path(userprofile, ".Rprofile"),
  file.path(userprofile, "Documents", ".Renviron"),
  file.path(userprofile, "Documents", ".Rprofile"),
  file.path(userprofile, "OneDrive", "Documents", ".Renviron"),
  file.path(userprofile, "OneDrive", "Documents", ".Rprofile"),
  file.path(userprofile, "OneDrive", "Documentos", ".Renviron"),
  file.path(userprofile, "OneDrive", "Documentos", ".Rprofile")
))
if (nzchar(Sys.getenv("R_ENVIRON_USER"))) cfg_paths <- unique(c(cfg_paths, Sys.getenv("R_ENVIRON_USER")))
if (nzchar(Sys.getenv("R_PROFILE_USER"))) cfg_paths <- unique(c(cfg_paths, Sys.getenv("R_PROFILE_USER")))

cat("Variables de entorno R relevantes (enmascaradas):\n")
env_all <- Sys.getenv()
env_keep <- grep("^(R_|RENV|HOME|USERPROFILE|TMP|TEMP)", names(env_all), value = TRUE)
env_lines <- paste0(env_keep, "=", unname(env_all[env_keep]))
cat(paste(" ", mask_secrets(env_lines), collapse = "\n"), "\n\n")

cat("Contenido literal (enmascarado) de archivos .Renviron y .Rprofile:\n")
for (p in cfg_paths) {
  info_f <- safe_read_masked(p)
  cat(sprintf("  [ARCHIVO] %s -> %s\n", info_f$path, info_f$status))
  if (identical(info_f$status, "OK")) {
    if (length(info_f$lines) == 0) {
      cat("    (archivo vacio)\n")
    } else {
      cat(paste(sprintf("    %02d | %s", seq_along(info_f$lines), info_f$lines), collapse = "\n"), "\n")
    }
  }
}

# (a) Rscript normal desde la raiz y (b) Rscript --vanilla desde la raiz
rscript_exe <- normalizePath(file.path(R.home("bin"), "Rscript.exe"), winslash = "\\")
unset_prefix <- paste(
  "set R_LIBS=& set R_LIBS_USER=& set R_LIBS_SITE=&",
  "set RENV_PROJECT=& set RENV_PATHS_ROOT=& set RENV_PATHS_SANDBOX=&",
  "set RENV_CONFIG_SANDBOX_ENABLED=& set RENV_CONFIG_SYNCHRONIZED_CHECK=&",
  "set R_PROFILE_USER=& set R_ENVIRON_USER=&"
)
# Sin saltos de linea literales en el argumento -e para cmd /c
expr_probe <- "lp <- .libPaths(); for (i in seq_along(lp)) cat(paste0('LIB[', i, ']=', lp[i]), sep=''); cat(' | RENV_LOADED=', 'renv' %in% loadedNamespaces(), ' | RENV_PROJECT=', Sys.getenv('RENV_PROJECT'), sep='')"
# Mejor aun: print(.libPaths()) imprime cada elemento limpio sin necesidad de \n literal
expr_probe <- "print(.libPaths()); cat('RENV_LOADED:', 'renv' %in% loadedNamespaces(), 'RENV_PROJECT:', Sys.getenv('RENV_PROJECT'))"

probe_normal <- run_cmd_capture("cmd", c("/c", sprintf('%s "%s" -e "%s"', unset_prefix, rscript_exe, expr_probe)))
probe_vanilla <- run_cmd_capture("cmd", c("/c", sprintf('%s "%s" --vanilla -e "%s"', unset_prefix, rscript_exe, expr_probe)))

cat("\n(a) Salida de .libPaths() en Rscript NORMAL desde la raiz (exit=", probe_normal$status, "):\n", sep = "")
cat(paste(" ", probe_normal$output, collapse = "\n"), "\n")

cat("\n(b) Salida de .libPaths() en Rscript --vanilla desde la raiz (exit=", probe_vanilla$status, "):\n", sep = "")
cat(paste(" ", probe_vanilla$output, collapse = "\n"), "\n\n")

# ==============================================================================
# T4. RENV Y RENV.LOCK
# ==============================================================================
cat("--- T4: RENV Y RENV.LOCK ---\n")

cat("dir.exists('renv'):", dir.exists("renv"), "\n")
cat("file.exists('renv/activate.R'):", file.exists("renv/activate.R"), "\n")
if (dir.exists("renv")) {
  cat("Contenido directo de renv/:", paste(list.files("renv", all.files = TRUE, no.. = TRUE), collapse = ", "), "\n")
}
cat("file.exists('renv.lock'):", file.exists("renv.lock"), "\n")

lock_r_ver <- NA_character_
lock_repos_str <- NA_character_
lock_pkgs_df <- data.frame(paquete = character(0), version_lock = character(0), source_lock = character(0), stringsAsFactors = FALSE)

if (file.exists("renv.lock")) {
  lock_obj <- tryCatch(
    {
      if (requireNamespace("jsonlite", quietly = TRUE)) {
        jsonlite::fromJSON("renv.lock", simplifyVector = FALSE)
      } else if (requireNamespace("renv", quietly = TRUE)) {
        renv::lockfile_read("renv.lock")
      } else {
        stop("Ni jsonlite ni renv disponibles para parsear renv.lock")
      }
    },
    error = function(e) {
      cat("ERROR al leer renv.lock:", conditionMessage(e), "\n")
      NULL
    }
  )
  if (!is.null(lock_obj)) {
    lock_r_ver <- lock_obj$R$Version
    repos <- lock_obj$R$Repositories
    if (length(repos) > 0) {
      lock_repos_str <- paste(vapply(repos, function(r) paste0(r$Name, "=", r$URL), character(1)), collapse = "; ")
    }
    pkgs_list <- lock_obj$Packages
    if (length(pkgs_list) > 0) {
      lock_pkgs_df <- data.frame(
        paquete = vapply(pkgs_list, function(x) if (!is.null(x$Package)) as.character(x$Package) else NA_character_, character(1)),
        version_lock = vapply(pkgs_list, function(x) if (!is.null(x$Version)) as.character(x$Version) else NA_character_, character(1)),
        source_lock = vapply(pkgs_list, function(x) if (!is.null(x$Source)) as.character(x$Source) else NA_character_, character(1)),
        stringsAsFactors = FALSE
      )
      rownames(lock_pkgs_df) <- NULL
    }
  }
}

cat("renv.lock -> Version de R:", lock_r_ver, "\n")
cat("renv.lock -> N paquetes:", nrow(lock_pkgs_df), "\n")
cat("renv.lock -> Repositorios:", lock_repos_str, "\n")

# Comparacion deterministica renv.lock vs libreria de proyecto (usando read_lib_packages)
proj_ip <- read_lib_packages(renv_lib_abs)
sys_ip <- read_lib_packages(r_sys_lib)

cmp <- merge(
  lock_pkgs_df,
  data.frame(paquete = proj_ip$Package, version_proj = proj_ip$Version, stringsAsFactors = FALSE),
  by = "paquete", all = TRUE
)
cmp_missing_in_proj <- cmp[!is.na(cmp$version_lock) & is.na(cmp$version_proj), , drop = FALSE]
cmp_extra_in_proj <- cmp[is.na(cmp$version_lock) & !is.na(cmp$version_proj), , drop = FALSE]
cmp_diff_ver <- cmp[!is.na(cmp$version_lock) & !is.na(cmp$version_proj) & cmp$version_lock != cmp$version_proj, , drop = FALSE]
cmp_match <- cmp[!is.na(cmp$version_lock) & !is.na(cmp$version_proj) & cmp$version_lock == cmp$version_proj, , drop = FALSE]

cat("\nComparacion directa renv.lock vs renv/library/windows/R-4.6/x86_64-w64-mingw32:\n")
cat("  - Total paquetes en renv.lock:", nrow(lock_pkgs_df), "\n")
cat("  - Total paquetes en renv/library:", nrow(proj_ip), "\n")
cat("  - En lock e instalados con MISMA version:", nrow(cmp_match), "\n")
cat("  - En lock e instalados con DISTINTA version:", nrow(cmp_diff_ver), "\n")
if (nrow(cmp_diff_ver) > 0) print(cmp_diff_ver, row.names = FALSE)
cat("  - En lock pero NO instalados en renv/library:", nrow(cmp_missing_in_proj), "\n")
if (nrow(cmp_missing_in_proj) > 0) {
  cat("    ", paste(sprintf("%s (%s)", cmp_missing_in_proj$paquete, cmp_missing_in_proj$version_lock), collapse = ", "), "\n")
}
cat("  - Instalados en renv/library pero NO en lock:", nrow(cmp_extra_in_proj), "\n")
if (nrow(cmp_extra_in_proj) > 0) {
  cat("    ", paste(sprintf("%s (%s)", cmp_extra_in_proj$paquete, cmp_extra_in_proj$version_proj), collapse = ", "), "\n")
}

# Ejecutar renv::status() SOLO lectura dentro de tryCatch
cat("\nSalida literal de renv::status() (solo lectura, dentro de tryCatch):\n")
renv_status_res <- run_cmd_capture(
  "cmd",
  c("/c", sprintf('%s "%s" -e "tryCatch(renv::status(), error = function(e) cat(\'ERROR:\', conditionMessage(e)))"',
                  unset_prefix, rscript_exe))
)
cat("Exit code:", renv_status_res$status, "\n")
cat(paste(" ", renv_status_res$output, collapse = "\n"), "\n\n")

# ==============================================================================
# T5. PAQUETES NECESARIOS Y SOPORTE CATEGORICO DE XGBOOST
# ==============================================================================
cat("--- T5: PAQUETES NECESARIOS ---\n")

req_pkgs <- c(
  "targets", "tarchetypes", "renv", "DBI", "duckdb", "arrow", "data.table",
  "yaml", "glue", "fs", "checkmate", "pointblank", "logger", "testthat",
  "lintr", "quarto", "lightgbm", "xgboost", "glmnet", "recipes",
  "yardstick", "survey", "shapviz", "ggplot2", "languageserver", "httpgd"
)

search_libs <- unique(c(
  if (!is.na(renv_lib_abs) && dir.exists(renv_lib_abs)) renv_lib_abs else character(0),
  r_sys_lib,
  rlibs_found,
  if (nzchar(r_libs_user_default) && dir.exists(r_libs_user_default)) normalizePath(r_libs_user_default, winslash = "/") else character(0)
))

ip_all_list <- lapply(search_libs, function(lp) {
  x <- read_lib_packages(lp)
  if (nrow(x) == 0) return(NULL)
  data.frame(
    paquete = x$Package,
    version = x$Version,
    built_r = x$Built,
    libreria = lp,
    stringsAsFactors = FALSE
  )
})
ip_all_list <- Filter(Negate(is.null), ip_all_list)
ip_all_libs <- if (length(ip_all_list) > 0) do.call(rbind, ip_all_list) else data.frame(
  paquete = character(0), version = character(0), built_r = character(0), libreria = character(0),
  stringsAsFactors = FALSE
)

# Prueba en memoria de soporte categorico nativo de xgboost con factores R
xgb_cat_note <- "xgboost no instalado"
xgb_installed_row <- ip_all_libs[ip_all_libs$paquete == "xgboost", , drop = FALSE]
if (nrow(xgb_installed_row) > 0) {
  xgb_lib <- xgb_installed_row$libreria[1]
  xgb_cat_note <- tryCatch(
    {
      ns_ok <- requireNamespace("xgboost", lib.loc = unique(c(xgb_lib, .libPaths())), quietly = TRUE)
      if (!ns_ok) stop("No se pudo cargar namespace xgboost")
      f_dmat <- names(formals(xgboost::xgb.DMatrix))
      has_enable_cat <- "enable_categorical" %in% f_dmat
      df_toy <- data.frame(
        cat_col = factor(c("a", "b", "a", "b", "c", "a")),
        num_col = c(1.0, 2.0, 3.0, 4.0, 5.0, 6.0)
      )
      y_toy <- c(0, 1, 0, 1, 0, 1)
      # Prueba 1: data.frame con factor directo (sin enable_categorical si >=3.x o con enable_categorical)
      dm_test <- tryCatch(
        {
          if (has_enable_cat) {
            dm <- xgboost::xgb.DMatrix(data = df_toy, label = y_toy, enable_categorical = TRUE)
          } else {
            dm <- xgboost::xgb.DMatrix(data = df_toy, label = y_toy)
          }
          bst <- xgboost::xgb.train(
            params = list(objective = "binary:logistic", tree_method = "hist", max_depth = 2),
            data = dm, nrounds = 2, verbose = 0
          )
          preds <- predict(bst, dm)
          list(ok = TRUE, msg = sprintf("Prueba data.frame+factor en memoria EXITOSA (n_preds=%d, range=[%.3f,%.3f])",
                                        length(preds), min(preds), max(preds)))
        },
        error = function(e) {
          list(ok = FALSE, msg = paste0("Prueba data.frame+factor fallo: ", conditionMessage(e)))
        }
      )
      sprintf("version=%s; args_xgb.DMatrix=[%s]; enable_categorical=%s; %s",
              xgb_installed_row$version[1], paste(f_dmat, collapse = ","), has_enable_cat, dm_test$msg)
    },
    error = function(e) paste("Error al verificar xgboost:", conditionMessage(e))
  )
}

rows_t5 <- lapply(req_pkgs, function(pk) {
  hit <- ip_all_libs[ip_all_libs$paquete == pk, , drop = FALSE]
  lhit <- lock_pkgs_df[lock_pkgs_df$paquete == pk, , drop = FALSE]
  inst <- nrow(hit) > 0
  ver_inst <- if (inst) paste(unique(hit$version), collapse = "; ") else NA_character_
  built_inst <- if (inst) paste(unique(hit$built_r), collapse = "; ") else NA_character_
  lib_inst <- if (inst) paste(unique(hit$libreria), collapse = "; ") else NA_character_
  in_lock <- nrow(lhit) > 0
  ver_lock <- if (in_lock) lhit$version_lock[1] else NA_character_
  coincide <- if (inst && in_lock) identical(hit$version[1], ver_lock) else NA
  nota <- if (pk == "xgboost") xgb_cat_note else ""
  data.frame(
    paquete = pk,
    instalado = if (inst) "SI" else "NO",
    version_instalada = ver_inst,
    built_r = built_inst,
    libreria = lib_inst,
    en_renv_lock = if (in_lock) "SI" else "NO",
    version_renv_lock = ver_lock,
    coincide_version = coincide,
    nota = nota,
    stringsAsFactors = FALSE
  )
})
df_t5 <- do.call(rbind, rows_t5)
write.csv(df_t5, file.path(out_dir, "v5_03_paquetes_necesarios.csv"), row.names = FALSE, fileEncoding = "UTF-8")

print(df_t5[, c("paquete", "instalado", "version_instalada", "en_renv_lock", "version_renv_lock", "coincide_version")], row.names = FALSE)
cat("\nDetalle soporte categorico xgboost:\n ", xgb_cat_note, "\n")
cat(sprintf("Resumen T5: %d/%d instalados; %d/%d en renv.lock; %d faltantes.\n\n",
            sum(df_t5$instalado == "SI"), nrow(df_t5),
            sum(df_t5$en_renv_lock == "SI"), nrow(df_t5),
            sum(df_t5$instalado == "NO")))

# ==============================================================================
# T6. HERRAMIENTAS EXTERNAS, .git/ Y .gitignore
# ==============================================================================
cat("--- T6: HERRAMIENTAS EXTERNAS, .git Y .gitignore ---\n")

git_ver <- run_cmd_capture("git", "--version")
quarto_ver <- run_cmd_capture("quarto", "--version")
rscript_ver <- run_cmd_capture(rscript_exe, "--version")

cat("git --version:", paste(git_ver$output, collapse = " "), "\n")
cat("quarto --version:", paste(quarto_ver$output, collapse = " "), "\n")
cat("R.version.string:", R.version.string, "\n")
cat("Rscript --version:", paste(rscript_ver$output, collapse = " "), "\n")
cat("dir.exists('.git'):", dir.exists(".git"), "\n")
cat("file.exists('.gitignore'):", file.exists(".gitignore"), "\n")

if (file.exists(".gitignore")) {
  gi_lines <- readLines(".gitignore", warn = FALSE, encoding = "UTF-8")
  cat("\nContenido literal de .gitignore:\n")
  cat(paste(sprintf("  %02d | %s", seq_along(gi_lines), gi_lines), collapse = "\n"), "\n")
}

git_cfg_global <- run_cmd_capture("git", c("config", "--global", "--list"))
cat("\ngit config --global --list (solo lectura, enmascarado; exit=", git_cfg_global$status, "):\n", sep = "")
if (length(git_cfg_global$output) > 0) {
  cat(paste(" ", mask_secrets(git_cfg_global$output), collapse = "\n"), "\n")
} else {
  cat("  (sin salida o no accesible)\n")
}
cat("\n")

# ==============================================================================
# T7. ARCHIVOS GRANDES (> 50 MB)
# ==============================================================================
cat("--- T7: ARCHIVOS GRANDES (> 50 MB) ---\n")

thresh_mib <- 50 * 1024^2  # 52,428,800 bytes (50 MiB)
thresh_si  <- 50e6         # 50,000,000 bytes (50 MB decimal)

df_t7 <- master_files[master_files$tamano_bytes > thresh_mib, c("ruta", "tamano_mb", "tamano_bytes", "fecha_modificacion"), drop = FALSE]
df_t7 <- df_t7[order(-df_t7$tamano_bytes), , drop = FALSE]

between_50 <- master_files[master_files$tamano_bytes > thresh_si & master_files$tamano_bytes <= thresh_mib,
                           c("ruta", "tamano_mb", "tamano_bytes", "fecha_modificacion"), drop = FALSE]

if (nrow(df_t7) > 0) {
  df_t7$mayor_100mb_github <- df_t7$tamano_bytes > (100 * 1024^2)
} else {
  df_t7$mayor_100mb_github <- logical(0)
}
rownames(df_t7) <- NULL
write.csv(df_t7, file.path(out_dir, "v5_04_archivos_grandes.csv"), row.names = FALSE, fileEncoding = "UTF-8")

cat(sprintf("Archivos > 50 MiB (52,428,800 bytes): %d\n", nrow(df_t7)))
if (nrow(df_t7) > 0) print(df_t7, row.names = FALSE)
cat(sprintf("Archivos entre 50.00 MB (SI) y 50.00 MiB: %d\n", nrow(between_50)))
if (nrow(between_50) > 0) print(between_50, row.names = FALSE)
cat("\n")

# ==============================================================================
# T8. ARCHIVOS .duckdb Y .parquet (DuckDB read_only=TRUE y memory_limit='3GB')
# ==============================================================================
cat("--- T8: ARCHIVOS .duckdb Y .parquet ---\n")

dp_files <- master_files[grepl("\\.(duckdb|parquet)$", master_files$ruta, ignore.case = TRUE), , drop = FALSE]
dp_files <- dp_files[order(dp_files$ruta), , drop = FALSE]
wal_tmp <- master_files[grepl("\\.duckdb\\.(wal|tmp)$", master_files$ruta, ignore.case = TRUE), , drop = FALSE]

cat(sprintf("Archivos .duckdb/.parquet encontrados: %d (auxiliares .wal/.tmp: %d)\n", nrow(dp_files), nrow(wal_tmp)))
if (nrow(wal_tmp) > 0) {
  cat("Auxiliares DuckDB encontrados:\n")
  print(wal_tmp[, c("ruta", "tamano_mb", "fecha_modificacion")], row.names = FALSE)
}

has_dbi_duckdb <- requireNamespace("DBI", quietly = TRUE) && requireNamespace("duckdb", quietly = TRUE)
cat("DBI y duckdb disponibles:", has_dbi_duckdb, "\n")

rows_t8 <- list()
for (i in seq_len(nrow(dp_files))) {
  f_rel <- dp_files$ruta[i]
  f_mb  <- dp_files$tamano_mb[i]
  f_b   <- dp_files$tamano_bytes[i]
  f_mt  <- dp_files$fecha_modificacion[i]
  ext   <- tolower(tools::file_ext(f_rel))

  if (ext == "parquet") {
    rows_t8[[length(rows_t8) + 1L]] <- data.frame(
      ruta = f_rel, tipo = "parquet", tamano_mb = f_mb, tamano_bytes = f_b,
      fecha_modificacion = f_mt, esquema = NA_character_, tabla = NA_character_,
      tipo_objeto = NA_character_, n_filas = NA_real_, memory_limit_aplicado = NA_character_,
      estado = "OK", stringsAsFactors = FALSE
    )
  } else if (ext == "duckdb") {
    if (!has_dbi_duckdb) {
      rows_t8[[length(rows_t8) + 1L]] <- data.frame(
        ruta = f_rel, tipo = "duckdb", tamano_mb = f_mb, tamano_bytes = f_b,
        fecha_modificacion = f_mt, esquema = NA_character_, tabla = NA_character_,
        tipo_objeto = NA_character_, n_filas = NA_real_, memory_limit_aplicado = NA_character_,
        estado = "PAQUETE_DBI_O_DUCKDB_NO_INSTALADO", stringsAsFactors = FALSE
      )
    } else {
      res_db <- tryCatch(
        {
          con <- DBI::dbConnect(
            duckdb::duckdb(),
            dbdir = f_rel,
            read_only = TRUE,
            config = list(memory_limit = "3GB")
          )
          on.exit(DBI::dbDisconnect(con, shutdown = TRUE), add = TRUE)
          mem_set <- tryCatch(
            as.character(DBI::dbGetQuery(con, "SELECT current_setting('memory_limit') AS ml")$ml[1]),
            error = function(e) "3GB (config)"
          )
          tbls <- DBI::dbGetQuery(
            con,
            paste(
              "SELECT table_schema, table_name, table_type",
              "FROM information_schema.tables",
              "WHERE table_schema NOT IN ('information_schema', 'pg_catalog')",
              "ORDER BY table_schema, table_name"
            )
          )
          if (nrow(tbls) == 0) {
            list(data.frame(
              ruta = f_rel, tipo = "duckdb", tamano_mb = f_mb, tamano_bytes = f_b,
              fecha_modificacion = f_mt, esquema = NA_character_, tabla = NA_character_,
              tipo_objeto = NA_character_, n_filas = 0, memory_limit_aplicado = mem_set,
              estado = "SIN_TABLAS", stringsAsFactors = FALSE
            ))
          } else {
            lapply(seq_len(nrow(tbls)), function(j) {
              sch <- tbls$table_schema[j]
              tn  <- tbls$table_name[j]
              tt  <- tbls$table_type[j]
              q_id <- DBI::Id(schema = sch, table = tn)
              cnt <- tryCatch(
                as.numeric(DBI::dbGetQuery(con, sprintf("SELECT COUNT(*) AS n FROM %s",
                                                        DBI::dbQuoteIdentifier(con, q_id)))$n[1]),
                error = function(e) NA_real_
              )
              data.frame(
                ruta = f_rel, tipo = "duckdb", tamano_mb = f_mb, tamano_bytes = f_b,
                fecha_modificacion = f_mt, esquema = sch, tabla = tn,
                tipo_objeto = tt, n_filas = cnt, memory_limit_aplicado = mem_set,
                estado = if (is.na(cnt)) "ERROR_CONTEO" else "OK",
                stringsAsFactors = FALSE
              )
            })
          }
        },
        error = function(e) {
          list(data.frame(
            ruta = f_rel, tipo = "duckdb", tamano_mb = f_mb, tamano_bytes = f_b,
            fecha_modificacion = f_mt, esquema = NA_character_, tabla = NA_character_,
            tipo_objeto = NA_character_, n_filas = NA_real_, memory_limit_aplicado = "3GB",
            estado = paste0("ERROR_DUCKDB: ", conditionMessage(e)), stringsAsFactors = FALSE
          ))
        }
      )
      rows_t8 <- c(rows_t8, res_db)
    }
  }
}

df_t8 <- if (length(rows_t8) > 0) do.call(rbind, rows_t8) else data.frame(
  ruta = character(0), tipo = character(0), tamano_mb = numeric(0), tamano_bytes = numeric(0),
  fecha_modificacion = character(0), esquema = character(0), tabla = character(0),
  tipo_objeto = character(0), n_filas = numeric(0), memory_limit_aplicado = character(0),
  estado = character(0), stringsAsFactors = FALSE
)
write.csv(df_t8, file.path(out_dir, "v5_05_duckdb_parquet.csv"), row.names = FALSE, fileEncoding = "UTF-8")
print(df_t8[, c("ruta", "tipo", "tamano_mb", "esquema", "tabla", "n_filas", "memory_limit_aplicado", "estado")], row.names = FALSE)
cat("\n")

# ==============================================================================
# T9. INVENTARIO DE ARTEFACTOS VIEJOS Y CLASIFICACION (INTERPRETACION)
# ==============================================================================
cat("--- T9: INVENTARIO DE ARTEFACTOS VIEJOS Y REFERENCIAS EN CODIGO ---\n")

cat("Verificacion carpetas paper/ y manuscrito/:\n")
cat("  dir.exists('paper'):", dir.exists("paper"), "\n")
cat("  dir.exists('manuscrito'):", dir.exists("manuscrito"), "\n")
cat("  dir.exists('reports'):", dir.exists("reports"), "\n")
cat("  dir.exists('informe_reproducible_ena'):", dir.exists("informe_reproducible_ena"), "\n")

code_files <- c(
  if (file.exists("_targets.R")) "_targets.R" else character(0),
  sort(list.files("R", pattern = "\\.R$", full.names = TRUE))
)
code_texts <- setNames(
  lapply(code_files, function(cf) paste(readLines(cf, warn = FALSE, encoding = "UTF-8"), collapse = "\n")),
  code_files
)

find_code_refs <- function(rel_path) {
  bn <- basename(rel_path)
  patterns <- unique(c(rel_path, bn))
  matched_in <- character(0)
  for (cf in names(code_texts)) {
    txt <- code_texts[[cf]]
    hit <- any(vapply(patterns, function(pt) nzchar(pt) && grepl(pt, txt, fixed = TRUE), logical(1)))
    if (hit) matched_in <- c(matched_in, cf)
  }
  matched_in
}

is_root_file <- !grepl("/", master_files$ruta, fixed = TRUE)
is_t9_dir <- grepl("^(results|models|data/processed|_targets|docs|auditorias|paper|manuscrito|reports|informe_reproducible_ena)/",
                   master_files$ruta)

t9_files <- master_files[is_root_file | is_t9_dir, , drop = FALSE]
t9_files <- t9_files[order(t9_files$ruta), , drop = FALSE]

classify_artifact <- function(rel_path, is_ref) {
  bn <- basename(rel_path)
  if (grepl("^auditorias/", rel_path)) {
    return(c("CONSERVAR", "Auditoria historica documental; trazabilidad de decisiones y hallazgos previos."))
  }
  if (grepl("^docs/", rel_path)) {
    if (bn == ".gitkeep") {
      return(c("CONSERVAR", "Marcador de estructura de carpeta docs/."))
    }
    if (grepl("diccionario|decision|schema|variables|metodolog", bn, ignore.case = TRUE)) {
      return(c("CONSERVAR", "Documentacion/diccionario tecnico del proyecto util para trazabilidad."))
    }
    return(c("DUDA", "Archivo en docs/; revisar si es borrador regenerable o documento de decisiones."))
  }
  if (grepl("^_targets/", rel_path)) {
    return(c("CANDIDATO A BORRAR", "Cache interno de {targets} del pipeline anterior; regenerable con tar_make() y excluido en .gitignore."))
  }
  if (grepl("^models/", rel_path)) {
    if (bn == ".gitkeep") return(c("CONSERVAR", "Marcador .gitkeep rastreado en .gitignore para preservar models/."))
    return(c("CANDIDATO A BORRAR", "Modelo serializado del pipeline v1 previo a correcciones ENA; regenerable al reentrenar y excluido en .gitignore."))
  }
  if (grepl("^data/processed/", rel_path)) {
    if (bn == ".gitkeep") return(c("CONSERVAR", "Marcador .gitkeep rastreado en .gitignore para preservar data/processed/."))
    if (grepl("\\.duckdb$", bn, ignore.case = TRUE)) {
      return(c("DUDA", "Base DuckDB procesada del pipeline v1; reconstruible desde data/raw pero util retener hasta validar pipeline v2."))
    }
    return(c("CANDIDATO A BORRAR", "Dataset intermedio procesado del pipeline v1; regenerable desde data/raw y excluido en .gitignore."))
  }
  if (grepl("^results/", rel_path)) {
    if (bn == ".gitkeep") return(c("CONSERVAR", "Marcador de estructura de carpeta results/."))
    if (grepl("^results/07_evaluacion/", rel_path) && !is_ref) {
      return(c("CANDIDATO A BORRAR", "Carpeta legacy results/07_evaluacion/ sin referencias en R/*.R ni _targets.R."))
    }
    return(c("CANDIDATO A BORRAR", "Salida generada por pipeline v1 previo a correcciones; regenerable al reejecutar pipeline v2."))
  }
  if (grepl("^reports/", rel_path)) {
    if (grepl("\\.qmd$|_quarto\\.yml$|\\.bib$|\\.csl$|\\.cls$|\\.tex$", bn, ignore.case = TRUE)) {
      return(c("DUDA", "Fuente Quarto/reporte del pipeline v1; conservar como referencia de plantilla o migrar a manuscrito IEEE."))
    }
    if (grepl("^reports/\\.quarto/", rel_path) || grepl("\\.(html|pdf|docx)$", bn, ignore.case = TRUE)) {
      return(c("CANDIDATO A BORRAR", "Cache .quarto o render compilado del reporte v1; regenerable y excluido en .gitignore."))
    }
    return(c("CANDIDATO A BORRAR", "Figura o artefacto derivado en reports/ del pipeline v1; regenerable."))
  }
  if (grepl("^informe_reproducible_ena/", rel_path)) {
    if (grepl("^informe_reproducible_ena/\\.quarto/", rel_path) || grepl("\\.(html|pdf|docx)$", bn, ignore.case = TRUE)) {
      return(c("CANDIDATO A BORRAR", "Cache .quarto o salida compilada del subproyecto informe_reproducible_ena/."))
    }
    if (grepl("^informe_reproducible_ena/pipeline_r/", rel_path)) {
      return(c("CANDIDATO A BORRAR", "Copia duplicada desactualizada de R/, _targets.R y renv.lock respecto a la raiz."))
    }
    return(c("DUDA", "Subproyecto paralelo de informe reproducible (v1); verificar si se archiva fuera del repo o se retira tras migrar."))
  }
  if (!grepl("/", rel_path, fixed = TRUE)) {
    if (bn %in% c(".gitignore", ".Rprofile", "README.md", "_targets.R", "renv.lock")) {
      return(c("CONSERVAR", "Archivo central de configuracion, codigo o documentacion en la raiz del proyecto."))
    }
    if (bn == ".Renviron") {
      return(c("CONSERVAR", "Configuracion local de entorno R (ignorada por .gitignore); revisar/ajustar al reparar renv."))
    }
    if (bn == "INFORME_INICIAL_ESTRUCTURA_PROYECTO.md") {
      return(c("CONSERVAR", "Informe de auditoria inicial de estructura del proyecto; recomendable mover luego a auditorias/ o docs/."))
    }
    if (bn %in% c("articulo_ena_ieee.tex", "referencias_ena.bib", "matriz_citas_anotada.md")) {
      return(c("DUDA", "Manuscrito/bibliografia/matriz de citas v1 en raiz; conservar referencias/estructura util pero no confundir con resultados v2."))
    }
    return(c("DUDA", "Archivo suelto en raiz; revisar vigencia antes de git init."))
  }
  c("DUDA", "Artefacto fuera de reglas estandar; requiere revision manual.")
}

rows_t9 <- lapply(seq_len(nrow(t9_files)), function(i) {
  rp <- t9_files$ruta[i]
  refs <- find_code_refs(rp)
  is_ref <- length(refs) > 0
  cls <- classify_artifact(rp, is_ref)
  grupo <- if (!grepl("/", rp, fixed = TRUE)) {
    "raiz"
  } else if (grepl("^data/processed/", rp)) {
    "data/processed"
  } else {
    sub("/.*$", "", rp)
  }
  data.frame(
    grupo = grupo,
    ruta = rp,
    tamano_mb = t9_files$tamano_mb[i],
    tamano_bytes = t9_files$tamano_bytes[i],
    fecha_modificacion = t9_files$fecha_modificacion[i],
    referenciado_en_codigo = is_ref,
    archivos_que_referencian = if (is_ref) paste(refs, collapse = "; ") else "",
    clasificacion_interpretacion = cls[1],
    razon_interpretacion = cls[2],
    stringsAsFactors = FALSE
  )
})
df_t9 <- do.call(rbind, rows_t9)
write.csv(df_t9, file.path(out_dir, "v5_06_artefactos_clasificados.csv"), row.names = FALSE, fileEncoding = "UTF-8")

cat("\nResumen T9 por grupo y clasificacion (INTERPRETACION):\n")
print(table(df_t9$grupo, df_t9$clasificacion_interpretacion))
cat("\nTamano (MB) por grupo y clasificacion:\n")
agg_t9 <- aggregate(tamano_mb ~ grupo + clasificacion_interpretacion, data = df_t9, FUN = function(x) round(sum(x, na.rm = TRUE), 3))
print(agg_t9[order(agg_t9$grupo, agg_t9$clasificacion_interpretacion), ], row.names = FALSE)
cat("\nArchivos sueltos en la raiz (detalle):\n")
print(df_t9[df_t9$grupo == "raiz", c("ruta", "tamano_mb", "referenciado_en_codigo", "clasificacion_interpretacion")], row.names = FALSE)
cat("\n")

# ==============================================================================
# T10. PLANTILLA IEEE PARA QUARTO (_extensions/, .tex, .cls)
# ==============================================================================
cat("--- T10: PLANTILLA IEEE PARA QUARTO (_extensions/, .tex, .cls) ---\n")

all_dirs_ws <- list.dirs(".", recursive = TRUE, full.names = TRUE)
ext_dirs <- grep("(^|/)_extensions($|/)", all_dirs_ws, ignore.case = TRUE, value = TRUE)
cat("Directorios _extensions/ encontrados:", length(ext_dirs), "\n")
if (length(ext_dirs) > 0) cat(paste(" ", ext_dirs, collapse = "\n"), "\n")

ieee_candidates <- master_files[
  grepl("\\.(tex|cls|bst|sty|qmd)$|_quarto\\.ya?ml$", master_files$ruta, ignore.case = TRUE) &
    !grepl("^(renv/library|\\.tmp)/", master_files$ruta),
  , drop = FALSE
]
cat(sprintf("Archivos .tex/.cls/.bst/.sty/.qmd/_quarto.yml (fuera de renv/library y .tmp): %d\n", nrow(ieee_candidates)))
if (nrow(ieee_candidates) > 0) {
  for (i in seq_len(nrow(ieee_candidates))) {
    f <- ieee_candidates$ruta[i]
    lns <- tryCatch(readLines(f, n = 80, warn = FALSE, encoding = "UTF-8"), error = function(e) character(0))
    ieee_hits <- grep("ieee", lns, ignore.case = TRUE, value = TRUE)
    cat(sprintf("  - %-55s (%.4f MB) | menciones IEEE en primeras 80 lineas: %d\n",
                f, ieee_candidates$tamano_mb[i], length(ieee_hits)))
    if (length(ieee_hits) > 0) {
      cat(paste("      >", head(ieee_hits, 4), collapse = "\n"), "\n")
    }
  }
}

any_cls <- master_files[grepl("\\.cls$", master_files$ruta, ignore.case = TRUE), c("ruta", "tamano_mb"), drop = FALSE]
cat("Archivos .cls en TODO el proyecto:", nrow(any_cls), "\n")
if (nrow(any_cls) > 0) print(any_cls, row.names = FALSE)

cat("\n==============================================================================\n")
cat("FIN DEL DIAGNOSTICO. CSVs generados en diagnosticos/salidas/:\n")
gen_csvs <- c(
  "v5_01_arbol_raiz.csv",
  "v5_02_rlibs_paquetes.csv",
  "v5_03_paquetes_necesarios.csv",
  "v5_04_archivos_grandes.csv",
  "v5_05_duckdb_parquet.csv",
  "v5_06_artefactos_clasificados.csv"
)
for (gc in gen_csvs) {
  gp <- file.path(out_dir, gc)
  cat(sprintf("  - %-35s | existe=%s | bytes=%s\n", gp, file.exists(gp), file.info(gp)$size))
}
cat("==============================================================================\n")
