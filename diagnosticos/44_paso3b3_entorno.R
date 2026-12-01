# ==============================================================================
# 44_paso3b3_entorno.R
# Paso 3b-3: Reparar .Renviron y .gitignore, verificar entorno limpio,
# borrar .tmp/, instalar paquetes CRAN en renv, ejecutar snapshot y commit.
#
# Reglas de cumplimiento:
# - Solo R 4.6.1 y git CLI local. Nada de Python.
# - Permitido solo: editar .Renviron (previo respaldo) y .gitignore (quitar
#   linea 57 duplicada .Rhistory), borrar .tmp/ tras pasar D4, renv::install()
#   solo desde CRAN (sin arrow), renv::snapshot(type = "all"), git add/commit.
# - Prohibido: tocar data/, R/, _targets.R, renv/activate.R, renv/settings.json;
#   renv::clean/rebuild/restore/init; desinstalar paquetes; tar_make;
#   git remote/push/reset/rebase/--amend.
#
# Modos de ejecucion:
#   Rscript diagnosticos/44_paso3b3_entorno.R --phase=prep     (D1-D3)
#   Rscript diagnosticos/44_paso3b3_entorno.R --phase=install  (D4-D8)
#   Rscript diagnosticos/44_paso3b3_entorno.R --phase=commit   (D9)
#   Rscript diagnosticos/44_paso3b3_entorno.R                  (D1-D8 completo)
# ==============================================================================

options(width = 140, scipen = 999)

args <- commandArgs(trailingOnly = TRUE)
phase <- "all"
for (a in args) {
  if (startsWith(a, "--phase=")) phase <- sub("^--phase=", "", a)
}

cat("==============================================================================\n")
cat("PASO 3b-3: REPARACION DE .Renviron Y renv, INSTALACION Y SNAPSHOT\n")
cat("Fase seleccionada:", phase, "\n")
cat("Fecha/hora ejecucion:", format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z"), "\n")
cat("Directorio de trabajo:", normalizePath(getwd(), winslash = "/"), "\n")
cat("R version:", R.version.string, "\n")
cat("==============================================================================\n\n")

out_dir <- file.path("diagnosticos", "salidas")
if (!dir.exists(out_dir)) dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

mb_from_bytes <- function(b) round(as.numeric(b) / (1024^2), 4)
norm_low <- function(p) tolower(sub("/+$", "", gsub("\\\\", "/", p)))

run_cmd <- function(cmd, args = character()) {
  out <- suppressWarnings(system2(cmd, args = args, stdout = TRUE, stderr = TRUE))
  st <- attr(out, "status")
  if (is.null(st)) st <- 0L
  list(ok = identical(st, 0L), status = st, output = out)
}

rscript_exe <- normalizePath(file.path(R.home("bin"), "Rscript.exe"), winslash = "\\")
wd_norm <- normalizePath(getwd(), winslash = "/")
wd_low  <- norm_low(wd_norm)

# Variables heredadas a limpiar al lanzar subprocesos Rscript limpios
unset_env_cmd <- paste(
  "set TMP=& set TEMP=& set TMPDIR=&",
  "set RENV_PATHS_ROOT=& set RENV_PATHS_SANDBOX=& set RENV_PATHS_CACHE=&",
  "set RENV_CONFIG_SANDBOX_ENABLED=& set RENV_CONFIG_SYNCHRONIZED_CHECK=&",
  "set RENV_PROJECT=& set R_LIBS=& set R_LIBS_USER=& set R_LIBS_SITE=&"
)

run_fresh_rscript <- function(r_expr) {
  tf <- tempfile("r_probe_", fileext = ".R")
  con <- file(tf, open = "wb")
  writeLines(enc2utf8(r_expr), con = con, sep = "\n", useBytes = TRUE)
  close(con)
  on.exit(unlink(tf), add = TRUE)
  # Restaurar TEMP/TMP al valor por defecto de Windows del usuario en el subproceso
  # (evitando heredar TMP=.tmp si el padre hubiera arrancado con .Renviron antiguo)
  localapp <- Sys.getenv("LOCALAPPDATA")
  win_tmp <- if (nzchar(localapp)) paste0(localapp, "\\Temp") else ""
  set_win_tmp <- if (nzchar(win_tmp)) sprintf('set "TMP=%s"& set "TEMP=%s"& set "TMPDIR=%s"&', win_tmp, win_tmp, win_tmp) else ""
  cmd_str <- sprintf('%s %s "%s" "%s"', unset_env_cmd, set_win_tmp, rscript_exe, normalizePath(tf, winslash = "\\"))
  run_cmd("cmd", c("/c", cmd_str))
}

renviron_path <- ".Renviron"
renviron_bak  <- file.path(out_dir, "v8_Renviron_original.txt")
gitignore_path <- ".gitignore"

# ==============================================================================
# FASE PREP: D1, D2, D3
# ==============================================================================
if (phase %in% c("all", "prep")) {

  # --- D1: Respaldo de .Renviron ---
  cat("--- D1: RESPALDO DE .Renviron ---\n")
  if (!file.exists(renviron_path)) stop("D1 ERROR: no existe .Renviron en la raiz.")
  if (!file.exists(renviron_bak)) {
    ok_cp <- file.copy(renviron_path, renviron_bak, overwrite = FALSE)
    if (!isTRUE(ok_cp)) stop("D1 ERROR: fallo al copiar .Renviron a ", renviron_bak)
    cat("Respaldo creado:", renviron_bak, "\n")
  } else {
    cat("Respaldo ya existia (no sobreescrito):", renviron_bak, "\n")
  }
  cat("MD5 .Renviron original:", unname(tools::md5sum(renviron_bak)), "| bytes:", file.info(renviron_bak)$size, "\n")
  cat("Contenido literal de respaldo:\n")
  bak_lns <- readLines(renviron_bak, warn = FALSE, encoding = "UTF-8")
  cat(paste(sprintf("  %02d | %s", seq_along(bak_lns), bak_lns), collapse = "\n"), "\n\n")

  # --- D2: Editar .Renviron eliminando las 7 variables indicadas ---
  cat("--- D2: EDICION DE .Renviron ---\n")
  vars_to_remove <- c(
    "TMP", "TEMP", "TMPDIR",
    "RENV_PATHS_ROOT", "RENV_PATHS_SANDBOX",
    "RENV_CONFIG_SANDBOX_ENABLED", "RENV_CONFIG_SYNCHRONIZED_CHECK"
  )
  curr_re <- readLines(renviron_path, warn = FALSE, encoding = "UTF-8")
  var_names <- trimws(sub("=.*$", "", curr_re))
  is_rm <- grepl("=", curr_re, fixed = TRUE) & (var_names %in% vars_to_remove)
  kept_re <- curr_re[!is_rm]
  kept_nonblank <- kept_re[nzchar(trimws(kept_re))]

  if (length(kept_nonblank) == 0L) {
    final_re <- "# Configuraci\u00f3n local del proyecto (sin secretos)"
  } else {
    final_re <- kept_re
  }
  con_re <- file(renviron_path, open = "wb")
  writeLines(enc2utf8(final_re), con = con_re, sep = "\n", useBytes = TRUE)
  close(con_re)

  cat("Lineas eliminadas de .Renviron:", sum(is_rm), "\n")
  new_re <- readLines(renviron_path, warn = FALSE, encoding = "UTF-8")
  cat("Contenido literal actual de .Renviron:\n")
  cat(paste(sprintf("  %02d | %s", seq_along(new_re), new_re), collapse = "\n"), "\n\n")

  # --- D3: Eliminar SOLO la linea duplicada .Rhistory del bloque Paso 3b en .gitignore ---
  cat("--- D3: LIMPIEZA DE LINEA DUPLICADA .Rhistory EN .gitignore ---\n")
  gi_lns <- readLines(gitignore_path, warn = FALSE, encoding = "UTF-8")
  rhist_idx <- which(trimws(gi_lns) == ".Rhistory")
  cat("Apariciones de '.Rhistory' en .gitignore antes:", paste(rhist_idx, collapse = ", "), "\n")
  marker_idx <- which(grepl("Paso 3b", gi_lns, fixed = TRUE))
  if (length(rhist_idx) >= 2L && length(marker_idx) >= 1L) {
    dup_idx <- rhist_idx[rhist_idx > marker_idx[1]]
    if (length(dup_idx) == 1L) {
      gi_lns_new <- gi_lns[-dup_idx]
      con_gi <- file(gitignore_path, open = "wb")
      writeLines(enc2utf8(gi_lns_new), con = con_gi, sep = "\n", useBytes = TRUE)
      close(con_gi)
      cat("Eliminada linea duplicada #", dup_idx, " ('.Rhistory' del bloque Paso 3b).\n", sep = "")
    } else {
      cat("No se encontro exactamente 1 duplicado tras el marcador Paso 3b; sin cambios.\n")
    }
  } else {
    cat("No hay linea duplicada de '.Rhistory' en .gitignore (ya limpia).\n")
  }
  gi_after <- readLines(gitignore_path, warn = FALSE, encoding = "UTF-8")
  cat("Lineas totales en .gitignore:", length(gi_after),
      "| Apariciones de '.Rhistory':", paste(which(trimws(gi_after) == ".Rhistory"), collapse = ", "), "\n")
  cat("Ultimas 10 lineas de .gitignore:\n")
  t_idx <- seq(max(1L, length(gi_after) - 9L), length(gi_after))
  cat(paste(sprintf("  %02d | %s", t_idx, gi_after[t_idx]), collapse = "\n"), "\n\n")
}

# ==============================================================================
# FASE INSTALL: D4, D5, D6, D7, D8
# ==============================================================================
if (phase %in% c("all", "install")) {

  # --- D4: Verificacion en Rscript NUEVO desde la raiz ---
  cat("--- D4: VERIFICACION EN Rscript NUEVO DESDE LA RAIZ ---\n")
  d4_code <- c(
    'td <- normalizePath(tempdir(), winslash = "/", mustWork = FALSE)',
    'rp_root <- normalizePath(renv::paths$root(), winslash = "/", mustWork = FALSE)',
    'rp_cache <- normalizePath(renv::paths$cache(), winslash = "/", mustWork = FALSE)',
    'lp <- .libPaths()',
    'cat("TEMPDIR=", td, "\n", sep = "")',
    'cat("RENV_ROOT=", rp_root, "\n", sep = "")',
    'cat("RENV_CACHE=", rp_cache, "\n", sep = "")',
    'cat("LIBPATHS=", paste(lp, collapse = " | "), "\n", sep = "")',
    'pkgs <- c("DBI", "duckdb", "targets", "lightgbm", "xgboost", "glmnet", "data.table")',
    'ok_all <- TRUE',
    'for (pk in pkgs) {',
    '  res <- tryCatch({',
    '    ok <- requireNamespace(pk, quietly = TRUE)',
    '    ver <- if (ok) as.character(packageVersion(pk)) else NA_character_',
    '    list(ok = ok, msg = ver)',
    '  }, error = function(e) list(ok = FALSE, msg = conditionMessage(e)))',
    '  cat(sprintf("LOAD %-12s : ok=%s | %s\n", pk, res$ok, res$msg))',
    '  if (!isTRUE(res$ok)) ok_all <- FALSE',
    '}',
    'cat("ALL_LOAD_OK=", ok_all, "\n", sep = "")',
    'if (!ok_all) quit(status = 2L)'
  )
  d4_res <- run_fresh_rscript(d4_code)
  cat("Exit code D4:", d4_res$status, "\n")
  cat(paste(" ", d4_res$output, collapse = "\n"), "\n")

  get_kv <- function(lines, key) {
    hit <- grep(paste0("^", key, "="), lines, value = TRUE)
    if (length(hit) == 0L) return(NA_character_)
    sub(paste0("^", key, "="), "", hit[1])
  }
  d4_td <- get_kv(d4_res$output, "TEMPDIR")
  d4_root <- get_kv(d4_res$output, "RENV_ROOT")
  d4_load_ok <- identical(get_kv(d4_res$output, "ALL_LOAD_OK"), "TRUE")

  in_project <- function(p) {
    if (is.na(p) || !nzchar(p)) return(TRUE)
    pl <- norm_low(p)
    pl == wd_low || startsWith(pl, paste0(wd_low, "/"))
  }

  td_outside <- !in_project(d4_td)
  root_outside <- !in_project(d4_root)
  cat(sprintf("Chequeo D4: exit_ok=%s | tempdir_fuera=%s | renv_root_fuera=%s | 7_paquetes_ok=%s\n",
              d4_res$ok, td_outside, root_outside, d4_load_ok))

  if (!d4_res$ok || !td_outside || !root_outside || !d4_load_ok) {
    cat("D4 FALLO -> Restaurando .Renviron desde respaldo ", renviron_bak, "...\n", sep = "")
    if (file.exists(renviron_bak)) file.copy(renviron_bak, renviron_path, overwrite = TRUE)
    stop("D4 FALLO: .Renviron restaurado. Detenido sin borrar .tmp/.")
  }
  cat("D4 APROBADO.\n\n")

  # --- D5: Borrar .tmp/ completa (solo si D4 paso) ---
  cat("--- D5: ELIMINACION DE .tmp/ ---\n")
  if (dir.exists(".tmp")) {
    tmp_files <- list.files(".tmp", all.files = TRUE, recursive = TRUE, full.names = TRUE, no.. = TRUE)
    fi_tmp <- file.info(tmp_files)
    is_f <- !is.na(fi_tmp$isdir) & !fi_tmp$isdir
    tmp_n <- sum(is_f)
    tmp_bytes <- sum(as.numeric(fi_tmp$size[is_f]), na.rm = TRUE)
    cat(sprintf("Antes de borrar .tmp/: %d archivos regulares | %.4f MB (%.0f bytes)\n",
                tmp_n, tmp_bytes / (1024^2), tmp_bytes))
    rc_tmp <- unlink(".tmp", recursive = TRUE, force = TRUE)
    cat("unlink('.tmp', recursive=TRUE, force=TRUE) codigo:", rc_tmp, "| dir.exists('.tmp'):", dir.exists(".tmp"), "\n")
    if (dir.exists(".tmp")) {
      rem_files <- list.files(".tmp", all.files = TRUE, recursive = TRUE, full.names = TRUE, no.. = TRUE)
      fi_rem <- file.info(rem_files)
      is_rf <- !is.na(fi_rem$isdir) & !fi_rem$isdir
      rem_bytes <- sum(as.numeric(fi_rem$size[is_rf]), na.rm = TRUE)
      cat(sprintf("AVISO D5: %d archivo(s) bloqueado(s) por otro proceso activo en Windows (%.4f MB):\n",
                  sum(is_rf), rem_bytes / (1024^2)))
      cat(paste("  -", rem_files[is_rf], collapse = "\n"), "\n")
      cat(sprintf("Espacio liberado en esta corrida: %.4f MB\n\n", (tmp_bytes - rem_bytes) / (1024^2)))
    } else {
      cat(sprintf("Espacio liberado al borrar .tmp/: %.4f MB (%d archivos)\n\n", tmp_bytes / (1024^2), tmp_n))
    }
  } else {
    cat(".tmp/ ya no existia.\n\n")
  }

  # --- D6: Instalar 12 paquetes desde CRAN con renv::install() (SIN arrow) ---
  cat("--- D6: INSTALACION CON renv::install() (SOLO CRAN, SIN arrow) ---\n")
  pkgs_to_install <- c(
    "tarchetypes", "checkmate", "pointblank", "logger", "testthat",
    "lintr", "quarto", "recipes", "yardstick", "survey", "shapviz", "httpgd"
  )
  # Asegurar que arrow NO este en la lista
  if ("arrow" %in% pkgs_to_install) stop("PROHIBIDO instalar arrow!")

  cran_repo <- c(CRAN = "https://cloud.r-project.org")
  options(repos = cran_repo)

  d6_rows <- lapply(pkgs_to_install, function(pk) {
    cat(sprintf("\n[D6] Instalando '%s' desde CRAN (%s)...\n", pk, cran_repo[["CRAN"]]))
    res_inst <- tryCatch(
      {
        renv::install(pk, repos = cran_repo, prompt = FALSE)
        list(ok = TRUE, err = "")
      },
      error = function(e) {
        msg <- conditionMessage(e)
        cat(sprintf("  [ERROR D6] '%s': %s\n", pk, msg))
        list(ok = FALSE, err = msg)
      }
    )
    data.frame(
      paquete = pk,
      instalacion_ok = res_inst$ok,
      error_instalacion = res_inst$err,
      stringsAsFactors = FALSE
    )
  })
  df_d6 <- do.call(rbind, d6_rows)
  write.csv(df_d6, file.path(out_dir, "v8_log_instalacion_d6.csv"), row.names = FALSE, fileEncoding = "UTF-8")
  cat("\nResumen D6 (instalacion CRAN):\n")
  print(df_d6, row.names = FALSE)
  cat("\n")

  # --- D7: Verificacion en Rscript NUEVO (requireNamespace + version) ---
  cat("--- D7: VERIFICACION EN Rscript NUEVO (requireNamespace + version) ---\n")
  v8_pkgs_csv <- file.path(out_dir, "v8_paquetes_instalados.csv")
  d7_code <- c(
    'pkgs <- c("tarchetypes", "checkmate", "pointblank", "logger", "testthat",',
    '          "lintr", "quarto", "recipes", "yardstick", "survey", "shapviz", "httpgd")',
    'd6_path <- "diagnosticos/salidas/v8_log_instalacion_d6.csv"',
    'd6 <- if (file.exists(d6_path)) read.csv(d6_path, stringsAsFactors = FALSE) else NULL',
    'rows <- lapply(pkgs, function(pk) {',
    '  res <- tryCatch({',
    '    ok <- requireNamespace(pk, quietly = TRUE)',
    '    if (ok) {',
    '      list(ver = as.character(packageVersion(pk)), ok = TRUE, err = "")',
    '    } else {',
    '      d6_err <- if (!is.null(d6) && pk %in% d6$paquete) d6$error_instalacion[d6$paquete == pk][1] else ""',
    '      list(ver = NA_character_, ok = FALSE, err = if (nzchar(d6_err)) d6_err else "No disponible en .libPaths()")',
    '    }',
    '  }, error = function(e) list(ver = NA_character_, ok = FALSE, err = conditionMessage(e)))',
    '  data.frame(paquete = pk, version = res$ver, carga_ok = res$ok, error = res$err, stringsAsFactors = FALSE)',
    '})',
    'df <- do.call(rbind, rows)',
    'write.csv(df, "diagnosticos/salidas/v8_paquetes_instalados.csv", row.names = FALSE, fileEncoding = "UTF-8")',
    'print(df, row.names = FALSE)',
    'cat(sprintf("Resumen D7: %d/%d cargan OK | %d fallaron\n", sum(df$carga_ok), nrow(df), sum(!df$carga_ok)))'
  )
  d7_res <- run_fresh_rscript(d7_code)
  cat("Exit code D7:", d7_res$status, "\n")
  cat(paste(" ", d7_res$output, collapse = "\n"), "\n\n")

  # --- D8: renv::snapshot(type = "all", prompt = FALSE) + renv::status() en Rscript NUEVO ---
  cat("--- D8: renv::snapshot(type = 'all') Y renv::status() ---\n")
  lock_before <- jsonlite::fromJSON("renv.lock", simplifyVector = FALSE)$Packages
  pkgs_before <- sort(names(lock_before))
  cat("Paquetes en renv.lock ANTES del snapshot:", length(pkgs_before), "\n")

  renv::snapshot(type = "all", prompt = FALSE)

  lock_after <- jsonlite::fromJSON("renv.lock", simplifyVector = FALSE)$Packages
  pkgs_after <- sort(names(lock_after))
  added_pkgs <- setdiff(pkgs_after, pkgs_before)
  removed_pkgs <- setdiff(pkgs_before, pkgs_after)

  cat("Paquetes en renv.lock DESPUES del snapshot:", length(pkgs_after), "\n")
  cat("Paquetes ANADIDOS al lock:", length(added_pkgs), "\n")
  if (length(added_pkgs) > 0L) {
    added_vers <- vapply(added_pkgs, function(p) as.character(lock_after[[p]]$Version), character(1))
    df_added <- data.frame(paquete = added_pkgs, version = added_vers, stringsAsFactors = FALSE)
    write.csv(df_added, file.path(out_dir, "v8_renv_lock_anadidos.csv"), row.names = FALSE, fileEncoding = "UTF-8")
    cat("  Lista anadidos:\n  ", paste(sprintf("%s (%s)", added_pkgs, added_vers), collapse = ", "), "\n")
  }
  cat("Paquetes REMOVIDOS del lock:", length(removed_pkgs), "\n")
  if (length(removed_pkgs) > 0L) {
    cat("  Lista removidos:", paste(removed_pkgs, collapse = ", "), "\n")
  }

  cat("\nSalida literal de renv::status() en Rscript NUEVO:\n")
  d8_st <- run_fresh_rscript('tryCatch(renv::status(), error = function(e) cat("ERROR:", conditionMessage(e), "\n"))')
  cat("Exit code renv::status():", d8_st$status, "\n")
  cat(paste(" ", d8_st$output, collapse = "\n"), "\n")
  cat("Verificacion .tmp/ sigue sin existir:", !dir.exists(".tmp"), "\n\n")
}

# ==============================================================================
# FASE COMMIT: D9 (ejecutar tras redactar diagnosticos/INFORME_PASO3B3.md)
# ==============================================================================
if (phase == "commit") {
  cat("--- D9: GIT ADD SELECTIVO, VALIDACION < 20 MB Y COMMIT LOCAL ---\n")
  v8_files <- sort(list.files(out_dir, pattern = "^v8_", full.names = TRUE))
  to_add <- c(
    "renv.lock",
    ".gitignore",
    "diagnosticos/44_paso3b3_entorno.R",
    "diagnosticos/INFORME_PASO3B3.md",
    v8_files
  )
  missing_add <- to_add[!file.exists(to_add)]
  if (length(missing_add) > 0L) {
    stop("D9 ERROR: faltan archivos requeridos antes del commit: ", paste(missing_add, collapse = ", "))
  }
  # Asegurar que .Renviron NO este en to_add
  if (any(basename(to_add) == ".Renviron")) stop("D9 PROHIBIDO: .Renviron no debe incluirse!")

  res_add <- run_cmd("git", c("add", to_add))
  if (!res_add$ok) stop("D9 ERROR: git add fallo: ", paste(res_add$output, collapse = " "))

  res_st <- run_cmd("git", c("-c", "core.quotepath=false", "diff", "--cached", "--name-only"))
  staged <- res_st$output[nzchar(res_st$output)]
  fi_s <- file.info(staged)
  df_s <- data.frame(
    ruta = staged,
    tamano_MB = mb_from_bytes(fi_s$size),
    tamano_bytes = as.numeric(fi_s$size),
    stringsAsFactors = FALSE
  )
  print(df_s, row.names = FALSE)
  if (any(basename(staged) == ".Renviron")) stop("D9 DETENIDO: .Renviron aparecio en staging!")
  if (any(!is.na(df_s$tamano_bytes) & df_s$tamano_bytes > (20 * 1024^2))) {
    stop("D9 DETENIDO: hay un archivo > 20 MB en staging!")
  }

  commit_msg <- "build(renv): reparar entorno e instalar paquetes (Paso 3b-3)"
  tf_m <- tempfile("msg_d9_", fileext = ".txt")
  con_m <- file(tf_m, open = "wb")
  writeLines(enc2utf8(commit_msg), con = con_m, sep = "\n", useBytes = TRUE)
  close(con_m)
  on.exit(unlink(tf_m), add = TRUE)

  res_c <- run_cmd("git", c("commit", "-F", shQuote(tf_m)))
  cat("\ngit commit -F (exit=", res_c$status, "):\n", sep = "")
  cat(paste(" ", res_c$output, collapse = "\n"), "\n")
  if (!res_c$ok) stop("D9 ERROR: git commit fallo.")

  cat("\ngit log --oneline:\n")
  cat(paste(" ", run_cmd("git", c("log", "--oneline"))$output, collapse = "\n"), "\n")
  cat("\ngit status:\n")
  cat(paste(" ", run_cmd("git", c("-c", "core.quotepath=false", "status"))$output, collapse = "\n"), "\n")
  cat("git remote -v:", paste(run_cmd("git", c("remote", "-v"))$output, collapse = " "), "\n")
}

cat("==============================================================================\n")
cat("FIN DE FASE '", phase, "'.\n", sep = "")
cat("==============================================================================\n")
