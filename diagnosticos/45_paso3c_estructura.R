# ==============================================================================
# 45_paso3c_estructura.R
# Paso 3c: Crear la estructura aprobada del proyecto v2 (sin codigo de pipeline)
#
# Reglas de cumplimiento:
# - Solo R 4.6.1 y git CLI local. Nada de Python.
# - Prohibido: tocar data/raw/, data/processed/ENA_2015_2025.duckdb,
#   diagnosticos/ (salvo este script e informe), renv/library/, renv.lock;
#   escribir codigo del pipeline; instalar paquetes; tar_make;
#   git remote/push/reset/rebase/--amend.
# - Archivos rastreados se mueven exclusivamente con git mv.
#
# Modos de ejecucion:
#   Rscript --vanilla diagnosticos/45_paso3c_estructura.R --phase=prep      (E0-E5)
#   Rscript diagnosticos/45_paso3c_estructura.R --phase=settings            (E6-E7)
#   Rscript --vanilla diagnosticos/45_paso3c_estructura.R --phase=commit    (E8)
#   Rscript diagnosticos/45_paso3c_estructura.R                             (E0-E7)
# ==============================================================================

options(width = 140, scipen = 999)

args <- commandArgs(trailingOnly = TRUE)
phase <- "all"
for (a in args) {
  if (startsWith(a, "--phase=")) phase <- sub("^--phase=", "", a)
}

cat("==============================================================================\n")
cat("PASO 3c: CREACION DE ESTRUCTURA DEL PROYECTO v2\n")
cat("Fase seleccionada:", phase, "\n")
cat("Fecha/hora ejecucion:", format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z"), "\n")
cat("Directorio de trabajo:", normalizePath(getwd(), winslash = "/"), "\n")
cat("R version:", R.version.string, "\n")
cat("==============================================================================\n\n")

run_git <- function(g_args) {
  out <- suppressWarnings(system2("git", args = g_args, stdout = TRUE, stderr = TRUE))
  st <- attr(out, "status")
  if (is.null(st)) st <- 0L
  list(ok = identical(st, 0L), status = st, output = out)
}

write_lf <- function(lines, path) {
  con <- file(path, open = "wb")
  writeLines(enc2utf8(lines), con = con, sep = "\n", useBytes = TRUE)
  close(con)
}

# ==============================================================================
# FASE PREP: E0, E1, E2, E3, E4, E5
# ==============================================================================
if (phase %in% c("all", "prep")) {

  # --- E0: Verificar git log (4 commits) y archivos clave en docs/ ---
  cat("--- E0: VERIFICACION INICIAL (GIT LOG Y DOCS) ---\n")
  res_log <- run_git(c("log", "--oneline"))
  log_lines <- res_log$output[nzchar(res_log$output)]
  cat("git log --oneline (", length(log_lines), " commits):\n", sep = "")
  cat(paste(" ", log_lines, collapse = "\n"), "\n")

  if (length(log_lines) < 4L || !grepl("build\\(renv\\)", log_lines[1])) {
    stop("E0 DETENIDO: se esperaban 4 commits con el ultimo 'build(renv)...'.")
  }

  req_docs <- c("docs/DECISIONES_VARIABLES_ENA.md", "docs/CONTEXTO_PROYECTO_ENA.md")
  for (rd in req_docs) {
    ex <- file.exists(rd)
    sz <- if (ex) file.info(rd)$size else NA
    cat(sprintf("  %-38s : existe=%s | bytes=%s\n", rd, ex, sz))
    if (!ex) stop("E0 DETENIDO: falta ", rd)
  }
  cat("E0 APROBADO.\n\n")

  # --- E1: Limpieza de .tmp/ residual y subcarpetas vacias de results/ ---
  cat("--- E1: LIMPIEZA DE .tmp/ Y SUBCARPETAS DE results/ ---\n")
  if (dir.exists(".tmp")) {
    pre_tmp <- list.files(".tmp", all.files = TRUE, recursive = TRUE, full.names = TRUE, no.. = TRUE)
    cat("Archivos en .tmp/ antes de E1:", length(pre_tmp), "\n")
    rc_t <- unlink(".tmp", recursive = TRUE, force = TRUE)
    if (dir.exists(".tmp")) {
      rem_tmp <- list.files(".tmp", all.files = TRUE, recursive = TRUE, full.names = TRUE, no.. = TRUE)
      fi_rt <- file.info(rem_tmp)
      is_rf <- !is.na(fi_rt$isdir) & !fi_rt$isdir
      cat(sprintf("AVISO E1: .tmp/ sigue bloqueado por proceso externo (%d archivos, %.0f bytes); se continua:\n",
                  sum(is_rf), sum(as.numeric(fi_rt$size[is_rf]), na.rm = TRUE)))
      cat(paste("  -", rem_tmp[is_rf], collapse = "\n"), "\n")
    } else {
      cat(".tmp/ eliminada por completo (rc=", rc_t, ").\n", sep = "")
    }
  } else {
    cat(".tmp/ ya no existia.\n")
  }

  old_res_dirs <- c("results/04_exploracion", "results/07_evaluacion", "results/08_resultados")
  for (d in old_res_dirs) {
    if (!dir.exists(d)) {
      cat("  ", d, "-> ya no existe.\n")
      next
    }
    inside <- list.files(d, all.files = TRUE, recursive = TRUE, no.. = TRUE)
    cat(sprintf("  Verificando %-24s -> contenido: [%s]\n", d, paste(inside, collapse = ", ")))
    if (!identical(inside, ".gitkeep")) {
      stop("E1 DETENIDO: ", d, " contiene algo distinto de solo .gitkeep!")
    }
    rc_d <- unlink(d, recursive = TRUE, force = FALSE)
    cat(sprintf("  Eliminada %-26s -> rc=%d | dir.exists=%s\n", d, rc_d, dir.exists(d)))
    if (dir.exists(d)) stop("E1 ERROR: no se pudo eliminar ", d)
  }
  cat("\n")

  # --- E2: Mover archivos rastreados con git mv ---
  cat("--- E2: MOVIMIENTO CON git mv ---\n")
  dir.create("legacy/R_v1", recursive = TRUE, showWarnings = FALSE)
  dir.create("paper", recursive = TRUE, showWarnings = FALSE)

  r_scripts <- sort(list.files("R", pattern = "\\.R$", full.names = TRUE))
  cat("Scripts R/*.R detectados para mover a legacy/R_v1/:", length(r_scripts), "\n")

  moves <- list()
  for (rs in r_scripts) {
    moves[[length(moves) + 1L]] <- c(rs, file.path("legacy/R_v1", basename(rs)))
  }
  moves[[length(moves) + 1L]] <- c("_targets.R", "legacy/_targets_v1.R")
  moves[[length(moves) + 1L]] <- c("INFORME_INICIAL_ESTRUCTURA_PROYECTO.md", "auditorias/INFORME_INICIAL_ESTRUCTURA_PROYECTO.md")
  moves[[length(moves) + 1L]] <- c("referencias_ena.bib", "paper/refs.bib")
  moves[[length(moves) + 1L]] <- c("matriz_citas_anotada.md", "paper/matriz_citas_anotada.md")
  moves[[length(moves) + 1L]] <- c("docs/articulos_cientificos_lightgbm.csv", "paper/articulos_cientificos_lightgbm.csv")

  for (mv in moves) {
    src <- mv[1]
    dst <- mv[2]
    if (file.exists(src)) {
      res_mv <- run_git(c("mv", src, dst))
      cat(sprintf("  git mv %-42s -> %-50s (exit=%d)\n", src, dst, res_mv$status))
      if (!res_mv$ok) {
        cat("    ERROR:", paste(res_mv$output, collapse = " "), "\n")
        stop("E2 ERROR en git mv ", src, " -> ", dst)
      }
    } else if (file.exists(dst)) {
      cat(sprintf("  (ya movido) %s\n", dst))
    } else {
      stop("E2 ERROR: no existe origen ni destino para ", src)
    }
  }
  cat("\n")

  # --- E3: Crear carpetas del proyecto v2 (cada una con .gitkeep) ---
  cat("--- E3: CREACION DE CARPETAS v2 Y .gitkeep ---\n")
  v2_dirs <- c("config", "sql", "R", "tests/testthat", "paper", "reporte", "results", "models", "docs")
  for (d in v2_dirs) {
    ex_d <- dir.exists(d)
    if (!ex_d) dir.create(d, recursive = TRUE, showWarnings = FALSE)
    gk <- file.path(d, ".gitkeep")
    ex_gk <- file.exists(gk)
    if (!ex_gk) write_lf(character(0), gk)
    cat(sprintf("  %-16s | carpeta_existia=%-5s | .gitkeep_creado=%-5s | existe_ahora=%s\n",
                paste0(d, "/"), ex_d, !ex_gk, dir.exists(d) && file.exists(gk)))
  }
  cat("\n")

  # --- E4: Crear .gitattributes ---
  cat("--- E4: CREACION DE .gitattributes ---\n")
  gitattr_lines <- c(
    "* text=auto eol=lf",
    "*.png binary",
    "*.pdf binary",
    "*.duckdb binary",
    "*.parquet binary",
    "*.rds binary"
  )
  write_lf(gitattr_lines, ".gitattributes")
  ga_read <- readLines(".gitattributes", warn = FALSE, encoding = "UTF-8")
  cat("Contenido literal de .gitattributes:\n")
  cat(paste(sprintf("  %02d | %s", seq_along(ga_read), ga_read), collapse = "\n"), "\n\n")

  # --- E5: Crear .lintr ---
  cat("--- E5: CREACION DE .lintr ---\n")
  lintr_lines <- c(
    "linters: linters_with_defaults(line_length_linter(100))",
    'exclusions: list("legacy", "diagnosticos", "renv")'
  )
  write_lf(lintr_lines, ".lintr")
  ln_read <- readLines(".lintr", warn = FALSE, encoding = "UTF-8")
  cat("Contenido literal de .lintr:\n")
  cat(paste(sprintf("  %02d | %s", seq_along(ln_read), ln_read), collapse = "\n"), "\n\n")
}

# ==============================================================================
# FASE SETTINGS: E6 y E7
# ==============================================================================
if (phase %in% c("all", "settings")) {

  # --- E6: renv::settings$snapshot.type("all") ---
  cat("--- E6: CONFIGURACION renv::settings$snapshot.type('all') ---\n")
  cat("renv/settings.json ANTES:\n")
  before_s <- readLines("renv/settings.json", warn = FALSE, encoding = "UTF-8")
  cat(paste(" ", before_s, collapse = "\n"), "\n")

  renv::settings$snapshot.type("all")

  cat("\nrenv/settings.json DESPUES:\n")
  after_s <- readLines("renv/settings.json", warn = FALSE, encoding = "UTF-8")
  cat(paste(" ", after_s, collapse = "\n"), "\n")
  cat("renv::settings$snapshot.type() actual:", renv::settings$snapshot.type(), "\n\n")

  # --- E7: Verificacion de arbol (2 niveles), R/, legacy/, protegidos y git status ---
  cat("--- E7: VERIFICACION DE ESTRUCTURA v2 ---\n")
  lvl1 <- sort(list.files(".", all.files = TRUE, recursive = FALSE, no.. = TRUE))
  lvl1 <- lvl1[!(lvl1 %in% c(".git", ".tmp"))]
  cat("Arbol a 2 niveles (sin .git, .tmp, data/raw ni renv/library):\n")
  for (e1 in lvl1) {
    is_d1 <- dir.exists(e1)
    cat(sprintf("  %s%s\n", e1, if (is_d1) "/" else ""))
    if (is_d1) {
      lvl2 <- sort(list.files(e1, all.files = TRUE, recursive = FALSE, no.. = TRUE))
      for (e2 in lvl2) {
        rel2 <- paste0(e1, "/", e2)
        if (rel2 %in% c("data/raw", "renv/library")) {
          cat(sprintf("    - %s/ (omitido por alcance E7)\n", e2))
        } else {
          is_d2 <- dir.exists(rel2)
          cat(sprintf("    - %s%s\n", e2, if (is_d2) "/" else ""))
        }
      }
    }
  }

  r_contents <- sort(list.files("R", all.files = TRUE, recursive = TRUE, no.. = TRUE))
  legacy_contents <- sort(list.files("legacy", all.files = TRUE, recursive = TRUE, no.. = TRUE))
  cat("\nContenido exacto de R/:", paste(r_contents, collapse = ", "),
      "| solo .gitkeep:", identical(r_contents, ".gitkeep"), "\n")
  cat("Contenido exacto de legacy/ (", length(legacy_contents), " archivos):\n", sep = "")
  cat(paste("  -", legacy_contents, collapse = "\n"), "\n")

  # Verificar protegidos intactos
  prot <- c("data/raw/ENA_2014_2024.csv", "data/processed/ENA_2015_2025.duckdb", "renv.lock")
  fi_p <- file.info(prot)
  cat("\nActivos protegidos intactos:\n")
  print(data.frame(ruta = prot, existe = file.exists(prot), bytes = fi_p$size,
                   mtime = format(fi_p$mtime, "%Y-%m-%d %H:%M:%S")), row.names = FALSE)

  cat("\ngit status --short (antes de E8):\n")
  st_e7 <- run_git(c("-c", "core.quotepath=false", "status", "--short"))
  cat(paste(" ", st_e7$output, collapse = "\n"), "\n\n")
}

# ==============================================================================
# FASE COMMIT: E8 (ejecutar tras redactar diagnosticos/INFORME_PASO3C.md)
# ==============================================================================
if (phase == "commit") {
  cat("--- E8: GIT ADD -A, VALIDACION < 20 MB Y COMMIT LOCAL ---\n")
  if (!file.exists("diagnosticos/INFORME_PASO3C.md")) {
    stop("E8 ERROR: falta diagnosticos/INFORME_PASO3C.md antes del commit.")
  }
  res_add <- run_git(c("add", "-A"))
  if (!res_add$ok) stop("E8 ERROR: git add -A fallo.")

  res_ns <- run_git(c("-c", "core.quotepath=false", "diff", "--cached", "--name-status"))
  cat("Resumen staging (git diff --cached --name-status):\n")
  cat(paste(" ", res_ns$output, collapse = "\n"), "\n")

  # Validar ningun archivo > 20 MB en staging
  res_nm <- run_git(c("-c", "core.quotepath=false", "diff", "--cached", "--name-only", "--diff-filter=ACMR"))
  staged_active <- res_nm$output[nzchar(res_nm$output)]
  fi_s <- file.info(staged_active)
  max_b <- if (length(staged_active) > 0L) max(as.numeric(fi_s$size), na.rm = TRUE) else 0
  over_20 <- staged_active[!is.na(fi_s$size) & as.numeric(fi_s$size) > (20 * 1024^2)]
  cat(sprintf("\nArchivos activos en staging: %d | Maximo: %.4f MB | > 20 MB: %d\n",
              length(staged_active), max_b / (1024^2), length(over_20)))
  if (length(over_20) > 0L) stop("E8 DETENIDO: archivo > 20 MB en staging!")

  commit_msg <- "chore: crear estructura del proyecto v2 (Paso 3c)"
  tf_m <- tempfile("msg_e8_", fileext = ".txt")
  write_lf(commit_msg, tf_m)
  on.exit(unlink(tf_m), add = TRUE)

  res_c <- run_git(c("commit", "-F", shQuote(tf_m)))
  cat("\ngit commit -F (exit=", res_c$status, "):\n", sep = "")
  cat(paste(" ", res_c$output, collapse = "\n"), "\n")
  if (!res_c$ok) stop("E8 ERROR: git commit fallo.")

  cat("\ngit log --oneline:\n")
  cat(paste(" ", run_git(c("log", "--oneline"))$output, collapse = "\n"), "\n")
  cat("\ngit status:\n")
  cat(paste(" ", run_git(c("-c", "core.quotepath=false", "status"))$output, collapse = "\n"), "\n")
  cat("git log --follow --oneline legacy/_targets_v1.R:\n")
  cat(paste(" ", run_git(c("log", "--follow", "--oneline", "legacy/_targets_v1.R"))$output, collapse = "\n"), "\n")
  cat("git remote -v:", paste(run_git(c("remote", "-v"))$output, collapse = " "), "\n")
}

cat("==============================================================================\n")
cat("FIN DE FASE '", phase, "'.\n", sep = "")
cat("==============================================================================\n")
