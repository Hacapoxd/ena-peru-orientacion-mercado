# ==============================================================================
# 43_paso3b2_borrar_artefactos.R
# Paso 3b-2: Borrar los 169 artefactos viejos autorizados del pipeline v1
# y registrar el cambio con commit local en Git.
#
# Reglas de cumplimiento:
# - Solo R 4.6.1 y git CLI local. Nada de Python.
# - Solo se borran las 168 rutas de diagnosticos/salidas/v6_lista_borrado.csv
#   (incluyendo reports/.gitkeep con autorizacion explicita del usuario en C1)
#   y docs/articulos_cientificos_lightgbm.md (169 archivos en total), mas las
#   carpetas que queden 100% vacias dentro de esos prefijos.
# - Prohibido tocar v6_lista_conservar.csv, data/raw/, .tmp/, renv/, renv.lock,
#   .Renviron, .Rprofile, .gitignore, R/, _targets.R, ENA_2015_2025.duckdb;
#   prohibido instalar paquetes, git remote/push/reset/rebase/rm --cached.
#
# Ejecucion desde la raiz del proyecto:
#   Rscript diagnosticos/43_paso3b2_borrar_artefactos.R
# ==============================================================================

options(width = 140, scipen = 999)

cat("==============================================================================\n")
cat("PASO 3b-2: BORRADO CONTROLADO DE ARTEFACTOS v1 Y COMMIT LOCAL\n")
cat("Fecha/hora ejecucion:", format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z"), "\n")
cat("Directorio de trabajo:", normalizePath(getwd(), winslash = "/"), "\n")
cat("R version:", R.version.string, "\n")
cat("==============================================================================\n\n")

out_dir <- file.path("diagnosticos", "salidas")
mb_from_bytes <- function(b) round(as.numeric(b) / (1024^2), 4)

run_git <- function(args) {
  out <- suppressWarnings(system2("git", args = args, stdout = TRUE, stderr = TRUE))
  st <- attr(out, "status")
  if (is.null(st)) st <- 0L
  list(ok = identical(st, 0L), status = st, output = out)
}

get_free_disk_bytes <- function() {
  out <- suppressWarnings(system2("cmd", c("/c", "dir", "/-c", "."), stdout = TRUE, stderr = TRUE))
  tail2 <- tail(out, 2)
  free_line <- grep("bytes", tail2, value = TRUE)
  val <- NA_real_
  if (length(free_line) > 0L) {
    m <- regmatches(free_line[length(free_line)], regexpr("[0-9]{6,}", free_line[length(free_line)]))
    if (length(m) == 1L && nzchar(m)) val <- as.numeric(m)
  }
  list(bytes = val, lines = tail2)
}

# ==============================================================================
# C1. CONTROLES ESTRICTOS ANTES DE BORRAR (SI FALLA ALGO, DETENER SIN BORRAR)
# ==============================================================================
cat("--- C1: CONTROLES PREVIOS AL BORRADO ---\n")

# 1.1 Control de git status
st_pre <- run_git(c("-c", "core.quotepath=false", "status", "--porcelain"))
if (!st_pre$ok) stop("C1 FALLO: no se pudo consultar git status.")
st_lines <- st_pre$output[nzchar(st_pre$output)]
cat("git status --porcelain previo:\n")
if (length(st_lines) == 0L) {
  cat("  (limpio)\n")
} else {
  cat(paste(" ", st_lines, collapse = "\n"), "\n")
}

# Verificar que no haya cambios en archivos rastreados (solo se permiten ?? en v6_*, INFORME_PASO3B1.md y este script)
allowed_untracked <- function(line) {
  if (!startsWith(line, "?? ")) return(FALSE)
  p <- trimws(sub("^\\?\\?[[:space:]]+", "", line))
  grepl("^diagnosticos/salidas/v6_", p) ||
    p %in% c("diagnosticos/INFORME_PASO3B1.md", "diagnosticos/43_paso3b2_borrar_artefactos.R")
}
bad_git <- st_lines[!vapply(st_lines, allowed_untracked, logical(1))]
cat("Entradas no permitidas en git status previo:", length(bad_git), "\n")
if (length(bad_git) > 0L) {
  cat("  NO PERMITIDAS:\n", paste("  ", bad_git, collapse = "\n"), "\n")
  stop("C1 FALLO: existen cambios rastreados o archivos no previstos en git status. NO SE BORRO NADA.")
}

# 1.2 Cargar listas v6 y construir lista autorizada de 169 rutas
v6_borr_path <- file.path(out_dir, "v6_lista_borrado.csv")
v6_cons_path <- file.path(out_dir, "v6_lista_conservar.csv")
if (!file.exists(v6_borr_path) || !file.exists(v6_cons_path)) {
  stop("C1 FALLO: faltan v6_lista_borrado.csv o v6_lista_conservar.csv. NO SE BORRO NADA.")
}

df_v6_borr <- read.csv(v6_borr_path, stringsAsFactors = FALSE)
df_v6_cons <- read.csv(v6_cons_path, stringsAsFactors = FALSE)

extra_md <- "docs/articulos_cientificos_lightgbm.md"
extra_md_mb <- if (file.exists(extra_md)) mb_from_bytes(file.info(extra_md)$size) else NA_real_

targets_del <- data.frame(
  ruta = c(df_v6_borr$ruta, extra_md),
  tamano_MB_esperado = c(as.numeric(df_v6_borr$tamano_MB), extra_md_mb),
  origen = c(rep("v6_lista_borrado.csv", nrow(df_v6_borr)), "autorizado_extra_paso3b2"),
  stringsAsFactors = FALSE
)

cat("Total rutas a borrar cargadas:", nrow(targets_del), "(esperadas: 169)\n")
if (nrow(targets_del) != 169L) {
  stop("C1 FALLO: se esperaban exactamente 169 rutas y se obtuvieron ", nrow(targets_del), ". NO SE BORRO NADA.")
}
if (anyDuplicated(targets_del$ruta) > 0L) {
  stop("C1 FALLO: existen rutas duplicadas en la lista de borrado. NO SE BORRO NADA.")
}

# 1.3 Control de prefijos autorizados
pref_regex <- "^(_targets/|data/processed/|models/|results/|reports/|informe_reproducible_ena/|docs/)"
pref_ok <- grepl(pref_regex, targets_del$ruta) | targets_del$ruta == "articulo_ena_ieee.tex"
cat("Rutas con prefijo permitido:", sum(pref_ok), "/", nrow(targets_del), "\n")
if (!all(pref_ok)) {
  cat("  FUERA DE PREFIJO:", paste(targets_del$ruta[!pref_ok], collapse = ", "), "\n")
  stop("C1 FALLO: hay rutas fuera de los prefijos permitidos. NO SE BORRO NADA.")
}

# 1.4 Control de no solapamiento con v6_lista_conservar.csv y control de .gitkeep
in_conservar <- targets_del$ruta %in% df_v6_cons$ruta | grepl("^renv/library/", targets_del$ruta)
cat("Rutas presentes en v6_lista_conservar.csv:", sum(in_conservar), "\n")
if (any(in_conservar)) {
  cat("  EN CONSERVAR:", paste(targets_del$ruta[in_conservar], collapse = ", "), "\n")
  stop("C1 FALLO: hay rutas que pertenecen a v6_lista_conservar.csv. NO SE BORRO NADA.")
}

gitkeeps_in_del <- targets_del$ruta[basename(targets_del$ruta) == ".gitkeep"]
# Nota: el usuario autorizo explicitamente borrar tambien reports/.gitkeep para eliminar reports/ completo
unauth_gitkeeps <- setdiff(gitkeeps_in_del, "reports/.gitkeep")
cat("Archivos .gitkeep en lista de borrado:", length(gitkeeps_in_del),
    if (length(gitkeeps_in_del) > 0L) paste0(" -> ", paste(gitkeeps_in_del, collapse = ", "),
                                             " (autorizado explicitamente por usuario en C1)") else "", "\n")
if (length(unauth_gitkeeps) > 0L) {
  cat("  .gitkeep NO AUTORIZADOS:", paste(unauth_gitkeeps, collapse = ", "), "\n")
  stop("C1 FALLO: hay .gitkeep no autorizados en la lista de borrado. NO SE BORRO NADA.")
}

# 1.5 Control de existencia y coincidencia exacta de tamano con CSV
fi_del <- file.info(targets_del$ruta)
ex_del <- file.exists(targets_del$ruta) & !is.na(fi_del$isdir) & !fi_del$isdir
actual_bytes_del <- as.numeric(fi_del$size)
actual_mb_del <- mb_from_bytes(actual_bytes_del)
size_diff_idx <- which(is.na(actual_mb_del) | abs(actual_mb_del - targets_del$tamano_MB_esperado) > 0.00015)

cat("Rutas existentes como archivo regular:", sum(ex_del), "/", nrow(targets_del), "\n")
cat("Diferencias de tamano vs CSV (>0.00015 MB):", length(size_diff_idx), "\n")
if (!all(ex_del)) {
  cat("  NO EXISTEN:", paste(targets_del$ruta[!ex_del], collapse = ", "), "\n")
  stop("C1 FALLO: hay rutas inexistentes en disco. NO SE BORRO NADA.")
}
if (length(size_diff_idx) > 0L) {
  print(data.frame(
    ruta = targets_del$ruta[size_diff_idx],
    esperado_MB = targets_del$tamano_MB_esperado[size_diff_idx],
    actual_MB = actual_mb_del[size_diff_idx]
  ), row.names = FALSE)
  stop("C1 FALLO: hay diferencias de tamano respecto a v6_lista_borrado.csv. NO SE BORRO NADA.")
}

# Snapshot previo de v6_lista_conservar.csv para verificacion posterior en C3
is_renv_summary_row <- startsWith(df_v6_cons$ruta, "renv/library/ (resumen")
cons_regular_paths <- df_v6_cons$ruta[!is_renv_summary_row]
fi_cons_pre <- file.info(cons_regular_paths)
cons_pre_exists <- file.exists(cons_regular_paths)
cons_pre_bytes <- as.numeric(fi_cons_pre$size)

renv_lib_files_pre <- list.files("renv/library", all.files = TRUE, recursive = TRUE, full.names = TRUE, no.. = TRUE)
fi_rl_pre <- file.info(renv_lib_files_pre)
renv_lib_n_pre <- sum(!is.na(fi_rl_pre$isdir) & !fi_rl_pre$isdir)
renv_lib_bytes_pre <- sum(as.numeric(fi_rl_pre$size[!is.na(fi_rl_pre$isdir) & !fi_rl_pre$isdir]), na.rm = TRUE)

cat(sprintf("Snapshot conservar previo: %d/%d archivos regulares existen | renv/library: %d archivos (%.4f MB)\n",
            sum(cons_pre_exists), length(cons_regular_paths), renv_lib_n_pre, mb_from_bytes(renv_lib_bytes_pre)))
if (!all(cons_pre_exists)) {
  stop("C1 FALLO: faltan archivos de v6_lista_conservar.csv antes de empezar.")
}

# Espacio libre en disco ANTES
disk_before <- get_free_disk_bytes()
cat(sprintf("Espacio libre en disco ANTES: %.0f bytes (%.2f MB / %.2f GiB)\n",
            disk_before$bytes, disk_before$bytes / (1024^2), disk_before$bytes / (1024^3)))
cat("CONTROLES C1 APROBADOS. Procediendo a C2.\n\n")

# ==============================================================================
# C2. BORRAR SOLO LAS 169 RUTAS CON unlink() Y ELIMINAR CARPETAS VACIAS
# ==============================================================================
cat("--- C2: BORRADO DE 169 ARCHIVOS Y CARPETAS VACIAS ---\n")

res_rows <- lapply(seq_len(nrow(targets_del)), function(i) {
  p <- targets_del$ruta[i]
  mb <- actual_mb_del[i]
  err_msg <- ""
  ok_flag <- FALSE
  tryCatch(
    {
      code <- unlink(p, recursive = FALSE, force = FALSE)
      ok_flag <<- identical(code, 0L) && !file.exists(p)
      if (!ok_flag) {
        err_msg <<- paste0("unlink devolvio codigo=", code, ", file.exists=", file.exists(p))
      }
    },
    error = function(e) {
      ok_flag <<- FALSE
      err_msg <<- conditionMessage(e)
    }
  )
  data.frame(
    ruta = p,
    tamano_MB = mb,
    borrado = ok_flag,
    error = err_msg,
    stringsAsFactors = FALSE
  )
})
df_res <- do.call(rbind, res_rows)

cat(sprintf("Archivos borrados exitosamente: %d / %d (errores: %d)\n",
            sum(df_res$borrado), nrow(df_res), sum(!df_res$borrado)))

# Eliminar carpetas que quedaron 100% VACIAS dentro de los 7 prefijos de directorio
dir_prefixes <- c("_targets", "data/processed", "models", "results", "reports", "informe_reproducible_ena", "docs")
cand_dirs <- character(0)
for (dp in dir_prefixes) {
  if (dir.exists(dp)) {
    subd <- list.dirs(dp, full.names = TRUE, recursive = TRUE)
    cand_dirs <- c(cand_dirs, subd)
  }
}
cand_dirs <- unique(sub("^\\./", "", cand_dirs))
# Ordenar de mas profunda a menos profunda (bottom-up)
depths <- vapply(strsplit(cand_dirs, "/", fixed = TRUE), length, integer(1))
cand_dirs <- cand_dirs[order(-depths, -nchar(cand_dirs))]

removed_empty_dirs <- character(0)
kept_nonempty_dirs <- character(0)
for (d in cand_dirs) {
  if (!dir.exists(d)) next
  # Verificar que no quede NINGUN archivo ni subcarpeta (ni ocultos ni .gitkeep)
  inner_all <- list.files(d, all.files = TRUE, recursive = TRUE, no.. = TRUE)
  inner_direct <- list.files(d, all.files = TRUE, recursive = FALSE, no.. = TRUE)
  if (length(inner_all) == 0L && length(inner_direct) == 0L) {
    rc <- unlink(d, recursive = TRUE)
    if (identical(rc, 0L) && !dir.exists(d)) {
      removed_empty_dirs <- c(removed_empty_dirs, d)
    }
  } else {
    kept_nonempty_dirs <- c(kept_nonempty_dirs, d)
  }
}

cat(sprintf("Carpetas vacias eliminadas (%d):\n", length(removed_empty_dirs)))
if (length(removed_empty_dirs) > 0L) {
  cat(paste("  -", sort(removed_empty_dirs), collapse = "\n"), "\n")
}
cat(sprintf("Carpetas conservadas (no vacias, %d):\n", length(kept_nonempty_dirs)))
if (length(kept_nonempty_dirs) > 0L) {
  cat(paste("  -", sort(kept_nonempty_dirs), collapse = "\n"), "\n")
}
cat("\n")

# ==============================================================================
# C3. VERIFICACION POST-BORRADO Y SALIDA v7_resultado_borrado.csv
# ==============================================================================
cat("--- C3: VERIFICACION POST-BORRADO ---\n")

# 3.1 Confirmar que ninguna de las 169 rutas existe ya
still_exist <- targets_del$ruta[file.exists(targets_del$ruta)]
cat("Rutas de las 169 que aun existen:", length(still_exist), "\n")
if (length(still_exist) > 0L) {
  cat("  AUN EXISTEN:", paste(still_exist, collapse = ", "), "\n")
}

# 3.2 Confirmar que todas las rutas de v6_lista_conservar.csv existen con el MISMO tamano
fi_cons_post <- file.info(cons_regular_paths)
cons_post_exists <- file.exists(cons_regular_paths)
cons_post_bytes <- as.numeric(fi_cons_post$size)
cons_missing <- cons_regular_paths[!cons_post_exists]
cons_changed_idx <- which(cons_post_exists & (is.na(cons_post_bytes) | cons_post_bytes != cons_pre_bytes))

renv_lib_files_post <- list.files("renv/library", all.files = TRUE, recursive = TRUE, full.names = TRUE, no.. = TRUE)
fi_rl_post <- file.info(renv_lib_files_post)
renv_lib_n_post <- sum(!is.na(fi_rl_post$isdir) & !fi_rl_post$isdir)
renv_lib_bytes_post <- sum(as.numeric(fi_rl_post$size[!is.na(fi_rl_post$isdir) & !fi_rl_post$isdir]), na.rm = TRUE)

cat(sprintf("Conservar post-borrado: %d/%d existen | faltantes: %d | cambios de tamano: %d\n",
            sum(cons_post_exists), length(cons_regular_paths), length(cons_missing), length(cons_changed_idx)))
cat(sprintf("renv/library post-borrado: %d archivos (antes %d) | %.0f bytes (antes %.0f)\n",
            renv_lib_n_post, renv_lib_n_pre, renv_lib_bytes_post, renv_lib_bytes_pre))

if (length(cons_missing) > 0L || length(cons_changed_idx) > 0L ||
    renv_lib_n_post != renv_lib_n_pre || renv_lib_bytes_post != renv_lib_bytes_pre) {
  stop("C3 ALERTA: se detecto alteracion en v6_lista_conservar.csv!")
}

# 3.3 Tamano liberado y espacio en disco ANTES vs DESPUES
bytes_freed <- sum(actual_bytes_del[df_res$borrado], na.rm = TRUE)
disk_after <- get_free_disk_bytes()
disk_delta_bytes <- disk_after$bytes - disk_before$bytes

cat(sprintf("Tamano liberado por archivos borrados: %.4f MB (%.4f GiB | %.0f bytes)\n",
            bytes_freed / (1024^2), bytes_freed / (1024^3), bytes_freed))
cat(sprintf("Espacio libre en disco ANTES  : %.0f bytes (%.2f MB / %.2f GiB)\n",
            disk_before$bytes, disk_before$bytes / (1024^2), disk_before$bytes / (1024^3)))
cat(sprintf("Espacio libre en disco DESPUES: %.0f bytes (%.2f MB / %.2f GiB)\n",
            disk_after$bytes, disk_after$bytes / (1024^2), disk_after$bytes / (1024^3)))
cat(sprintf("Delta espacio libre en disco  : %+.2f MB (%+.4f GiB)\n",
            disk_delta_bytes / (1024^2), disk_delta_bytes / (1024^3)))

# 3.4 Guardar diagnosticos/salidas/v7_resultado_borrado.csv
v7_csv <- file.path(out_dir, "v7_resultado_borrado.csv")
write.csv(df_res, v7_csv, row.names = FALSE, fileEncoding = "UTF-8")
cat(sprintf("CSV generado: %s | existe=%s | bytes=%s | filas=%d\n\n",
            v7_csv, file.exists(v7_csv), file.info(v7_csv)$size, nrow(df_res)))

# ==============================================================================
# C4. GIT ADD -A, VALIDACION STAGING Y GIT COMMIT -F
# ==============================================================================
cat("--- C4: GIT ADD -A, VERIFICACION Y COMMIT LOCAL ---\n")

res_add <- run_git(c("add", "-A"))
cat("git add -A (exit=", res_add$status, ")\n", sep = "")
if (!res_add$ok) stop("C4 FALLO: git add -A fallo.")

res_st_pre_commit <- run_git(c("-c", "core.quotepath=false", "status", "--short"))
res_ns <- run_git(c("-c", "core.quotepath=false", "diff", "--cached", "--name-status"))
if (!res_ns$ok) stop("C4 FALLO: git diff --cached --name-status fallo.")

ns_lines <- res_ns$output[nzchar(res_ns$output)]
ns_codes <- sub("\\t.*$", "", ns_lines)
ns_paths <- sub("^[^\\t]+\\t", "", ns_lines)

cat("Resumen de cambios en staging (git diff --cached --name-status):\n")
print(table(ns_codes))

# Verificar archivos agregados/modificados > 20 MB (excluyendo eliminados D)
non_del_paths <- ns_paths[ns_codes != "D"]
fi_nd <- file.info(non_del_paths)
nd_df <- data.frame(
  estado = ns_codes[ns_codes != "D"],
  ruta = non_del_paths,
  tamano_MB = mb_from_bytes(fi_nd$size),
  tamano_bytes = as.numeric(fi_nd$size),
  stringsAsFactors = FALSE
)
cat("\nArchivos nuevos/modificados en staging:\n")
print(nd_df, row.names = FALSE)

over_20 <- nd_df[!is.na(nd_df$tamano_bytes) & nd_df$tamano_bytes > (20 * 1024^2), , drop = FALSE]
cat("Archivos en staging > 20 MB:", nrow(over_20), "\n")
if (nrow(over_20) > 0L) {
  stop("C4 DETENIDO SIN COMMIT: hay archivos > 20 MB en staging!")
}

# Ejecutar commit con mensaje en archivo temporal (-F)
commit_msg <- "chore: borrar artefactos del pipeline v1 (Paso 3b-2)"
msg_file <- tempfile("git_commit_msg_3b2_", fileext = ".txt")
con_m <- file(msg_file, open = "wb")
writeLines(enc2utf8(commit_msg), con = con_m, sep = "\n", useBytes = TRUE)
close(con_m)
on.exit(unlink(msg_file), add = TRUE)

res_commit <- run_git(c("commit", "-F", shQuote(msg_file)))
cat("\ngit commit -F (exit=", res_commit$status, "):\n", sep = "")
cat(paste(" ", head(res_commit$output, 15), collapse = "\n"), "\n")
if (length(res_commit$output) > 15L) {
  cat(sprintf("  ... (%d lineas totales de salida de git commit)\n", length(res_commit$output)))
}
if (!res_commit$ok) stop("C4 FALLO: git commit fallo.")

res_log <- run_git(c("log", "--oneline"))
res_st_post <- run_git(c("-c", "core.quotepath=false", "status"))
res_rem <- run_git(c("remote", "-v"))

cat("\ngit log --oneline:\n")
cat(paste(" ", res_log$output, collapse = "\n"), "\n")
cat("\ngit status (post-commit):\n")
cat(paste(" ", res_st_post$output, collapse = "\n"), "\n")
cat("git remote -v:", if (length(res_rem$output) == 0L) "(ninguno)" else paste(res_rem$output, collapse = "; "), "\n")
cat("==============================================================================\n")
