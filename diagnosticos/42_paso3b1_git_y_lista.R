# ==============================================================================
# 42_paso3b1_git_y_lista.R
# Paso 3b-1: Preparar Git local (respaldo inicial v1) y listar artefactos viejos
# SIN BORRAR, MOVER NI RENOMBRAR NINGUN ARCHIVO.
#
# Reglas de cumplimiento:
# - Solo R 4.6.1 y git CLI local. Nada de Python.
# - Permitido solo: editar .gitignore (previo respaldo), git init, git add,
#   git commit (local) y generar salidas v6_* en diagnosticos/salidas/.
# - Prohibido: git remote, git push, borrar/mover/renombrar archivos,
#   instalar paquetes, funciones renv modificadoras, editar .Renviron/.Rprofile/
#   renv.lock, tar_make.
# - Guardrail: si algun archivo en staging pesa > 20 MB, se detiene sin commit.
#
# Ejecucion desde la raiz del proyecto:
#   Rscript diagnosticos/42_paso3b1_git_y_lista.R
# ==============================================================================

options(width = 140, scipen = 999)

cat("==============================================================================\n")
cat("PASO 3b-1: PREPARACION GIT LOCAL Y LISTA DE BORRADO (SIN BORRAR NADA)\n")
cat("Fecha/hora ejecucion:", format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z"), "\n")
cat("Directorio de trabajo:", normalizePath(getwd(), winslash = "/"), "\n")
cat("R version:", R.version.string, "\n")
cat("==============================================================================\n\n")

out_dir <- file.path("diagnosticos", "salidas")
if (!dir.exists(out_dir)) {
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
}

mb_from_bytes <- function(b) round(as.numeric(b) / (1024^2), 4)
fmt_mtime <- function(x) ifelse(is.na(x), NA_character_, format(x, "%Y-%m-%d %H:%M:%S"))

run_git <- function(args) {
  out <- suppressWarnings(system2("git", args = args, stdout = TRUE, stderr = TRUE))
  st <- attr(out, "status")
  if (is.null(st)) st <- 0L
  list(ok = identical(st, 0L), status = st, output = out)
}

# ==============================================================================
# B1. RESPALDO DE .gitignore
# ==============================================================================
cat("--- B1: RESPALDO DE .gitignore ---\n")
gi_path <- ".gitignore"
gi_backup <- file.path(out_dir, "v6_gitignore_original.txt")

if (!file.exists(gi_path)) {
  stop("No existe .gitignore en la raiz del proyecto.")
}

if (!file.exists(gi_backup)) {
  copied <- file.copy(gi_path, gi_backup, overwrite = FALSE)
  if (!isTRUE(copied)) stop("Fallo al copiar .gitignore a ", gi_backup)
  cat("Respaldo creado:", gi_backup, "\n")
} else {
  cat("Respaldo ya existia (no sobreescrito):", gi_backup, "\n")
}

cat("MD5 .gitignore actual:", unname(tools::md5sum(gi_path)), "| bytes:", file.info(gi_path)$size, "\n")
cat("MD5 respaldo original:", unname(tools::md5sum(gi_backup)), "| bytes:", file.info(gi_backup)$size, "\n\n")

# ==============================================================================
# B2. ANADIR BLOQUE AL FINAL DE .gitignore (SIN BORRAR LINEAS EXISTENTES)
# ==============================================================================
cat("--- B2: ACTUALIZACION DE .gitignore ---\n")

orig_lines <- readLines(gi_backup, warn = FALSE, encoding = "UTF-8")
curr_lines <- readLines(gi_path, warn = FALSE, encoding = "UTF-8")

marker_line <- "# --- Paso 3b: cach\u00e9s y artefactos pesados ---"
block_lines <- c(
  marker_line,
  "diagnosticos/cache/",
  "diagnosticos/cache_pdfs/",
  "*.parquet",
  "*.rds",
  "*.ubj",
  ".Rhistory"
)

if (!any(curr_lines == marker_line)) {
  new_lines <- if (length(curr_lines) > 0L && nzchar(curr_lines[length(curr_lines)])) {
    c(curr_lines, "", block_lines)
  } else {
    c(curr_lines, block_lines)
  }
  con_gi <- file(gi_path, open = "wb")
  writeLines(enc2utf8(new_lines), con = con_gi, sep = "\n", useBytes = TRUE)
  close(con_gi)
  cat("Bloque anadido al final de .gitignore.\n")
} else {
  cat("El bloque del Paso 3b ya estaba presente en .gitignore (sin cambios duplicados).\n")
}

after_lines <- readLines(gi_path, warn = FALSE, encoding = "UTF-8")
preserves_orig <- length(after_lines) >= length(orig_lines) &&
  identical(after_lines[seq_along(orig_lines)], orig_lines)
cat("Lineas originales:", length(orig_lines), "| Lineas actuales:", length(after_lines), "\n")
cat("Todas las lineas originales intactas al inicio:", preserves_orig, "\n")
if (!preserves_orig) {
  stop("ERROR DE INTEGRIDAD: las lineas originales de .gitignore no coinciden!")
}
cat("Ultimas 12 lineas de .gitignore:\n")
tail_idx <- seq(max(1L, length(after_lines) - 11L), length(after_lines))
cat(paste(sprintf("  %02d | %s", tail_idx, after_lines[tail_idx]), collapse = "\n"), "\n\n")

# ==============================================================================
# B3. GIT INIT (RAMA main) Y VERIFICACION DE user.name / user.email
# ==============================================================================
cat("--- B3: GIT INIT (RAMA main) Y CONFIGURACION GIT ---\n")

if (!dir.exists(".git")) {
  res_init <- run_git(c("init", "-b", "main"))
  cat("git init -b main (exit=", res_init$status, "):\n", sep = "")
  cat(paste(" ", res_init$output, collapse = "\n"), "\n")
  if (!res_init$ok) stop("Fallo git init -b main")
} else {
  cat(".git/ ya existia.\n")
}

res_branch <- run_git(c("symbolic-ref", "--short", "HEAD"))
res_uname  <- run_git(c("config", "user.name"))
res_uemail <- run_git(c("config", "user.email"))
res_remote <- run_git(c("remote", "-v"))

cat("Rama actual (HEAD):", paste(res_branch$output, collapse = " "), "\n")
cat("git config user.name :", paste(res_uname$output, collapse = " "), "\n")
cat("git config user.email:", paste(res_uemail$output, collapse = " "), "\n")
cat("git remote -v        :", if (length(res_remote$output) == 0L) "(ninguno)" else paste(res_remote$output, collapse = "; "), "\n\n")

if (!nzchar(paste(res_uname$output, collapse = "")) || !nzchar(paste(res_uemail$output, collapse = ""))) {
  stop("user.name o user.email no estan configurados en git; no se modificaran automaticamente.")
}

# ==============================================================================
# B4. GIT ADD . Y AUDITORIA ESTRICTA DE STAGING ANTES DE COMMIT
# ==============================================================================
cat("--- B4: GIT ADD . Y AUDITORIA DE STAGING ---\n")

res_add <- run_git(c("add", "."))
cat("git add . (exit=", res_add$status, ")\n", sep = "")
if (length(res_add$output) > 0L) {
  cat(paste(" ", head(res_add$output, 20), collapse = "\n"), "\n")
}
if (!res_add$ok) stop("Fallo git add .")

res_staged <- run_git(c("-c", "core.quotepath=false", "diff", "--cached", "--name-only"))
if (!res_staged$ok) stop("Fallo git diff --cached --name-only")
staged_files <- res_staged$output[nzchar(res_staged$output)]

fi_st <- file.info(staged_files)
df_staged <- data.frame(
  ruta = staged_files,
  tamano_bytes = as.numeric(fi_st$size),
  tamano_MB = mb_from_bytes(fi_st$size),
  fecha = fmt_mtime(fi_st$mtime),
  stringsAsFactors = FALSE
)
df_staged <- df_staged[order(-df_staged$tamano_bytes, df_staged$ruta), , drop = FALSE]
rownames(df_staged) <- NULL

cat(sprintf("Total archivos en staging: %d | Peso total: %.4f MB | Archivo maximo: %.4f MB (%s)\n",
            nrow(df_staged),
            sum(df_staged$tamano_bytes, na.rm = TRUE) / (1024^2),
            if (nrow(df_staged) > 0L) max(df_staged$tamano_MB, na.rm = TRUE) else 0,
            if (nrow(df_staged) > 0L) df_staged$ruta[1] else "ninguno"))

cat("\nTop 15 archivos mas grandes en staging:\n")
print(head(df_staged[, c("ruta", "tamano_MB", "tamano_bytes")], 15), row.names = FALSE)

# Verificacion de exclusiones obligatorias
check_excl <- list(
  "data/raw/* (excl. .gitkeep)"       = df_staged$ruta[grepl("^data/raw/", df_staged$ruta) & basename(df_staged$ruta) != ".gitkeep"],
  "data/processed/* (excl. .gitkeep)" = df_staged$ruta[grepl("^data/processed/", df_staged$ruta) & basename(df_staged$ruta) != ".gitkeep"],
  "models/* (excl. .gitkeep)"         = df_staged$ruta[grepl("^models/", df_staged$ruta) & basename(df_staged$ruta) != ".gitkeep"],
  "_targets/*"                        = df_staged$ruta[grepl("^_targets/", df_staged$ruta)],
  "renv/library/*"                    = df_staged$ruta[grepl("^renv/library/", df_staged$ruta)],
  ".tmp/*"                            = df_staged$ruta[grepl("^\\.tmp/", df_staged$ruta)],
  ".Renviron (cualquier nivel)"       = df_staged$ruta[basename(df_staged$ruta) == ".Renviron"],
  "diagnosticos/cache/*"              = df_staged$ruta[grepl("^diagnosticos/cache/", df_staged$ruta)],
  "diagnosticos/cache_pdfs/*"         = df_staged$ruta[grepl("^diagnosticos/cache_pdfs/", df_staged$ruta)],
  "*.parquet / *.rds / *.ubj / *.duckdb" = df_staged$ruta[grepl("\\.(parquet|rds|ubj|duckdb|duckdb\\.wal|duckdb\\.tmp)$", df_staged$ruta, ignore.case = TRUE)]
)

cat("\nVerificacion de exclusiones en staging (todos deben ser 0):\n")
any_forbidden <- FALSE
for (nm in names(check_excl)) {
  hits <- check_excl[[nm]]
  cat(sprintf("  - %-38s : %d\n", nm, length(hits)))
  if (length(hits) > 0L) {
    any_forbidden <- TRUE
    cat("      ENCONTRADOS:", paste(hits, collapse = ", "), "\n")
  }
}

gitkeeps_staged <- df_staged$ruta[basename(df_staged$ruta) == ".gitkeep"]
cat("Nota: archivos .gitkeep rastreados intencionalmente segun .gitignore:",
    length(gitkeeps_staged), "->", paste(gitkeeps_staged, collapse = ", "), "\n")

# Guardrail > 20 MB (20 * 1024^2 = 20,971,520 bytes)
over_20mb <- df_staged[!is.na(df_staged$tamano_bytes) & df_staged$tamano_bytes > (20 * 1024^2), , drop = FALSE]
cat("Archivos en staging > 20 MB:", nrow(over_20mb), "\n")
if (nrow(over_20mb) > 0L) {
  print(over_20mb, row.names = FALSE)
  stop("DETENIDO SIN COMMIT: existen archivos > 20 MB en staging!")
}
if (any_forbidden) {
  stop("DETENIDO SIN COMMIT: existen archivos excluidos en staging!")
}
cat("VALIDACION B4 APROBADA: 0 archivos > 20 MB y 0 archivos prohibidos en staging.\n\n")

# ==============================================================================
# B5. GIT COMMIT LOCAL, GIT LOG Y GIT STATUS
# ==============================================================================
cat("--- B5: GIT COMMIT LOCAL ---\n")

commit_msg <- "chore: estado inicial del pipeline v1 (respaldo antes de la reconstrucci\u00f3n)"
if (nrow(df_staged) > 0L) {
  msg_file <- tempfile("git_commit_msg_", fileext = ".txt")
  con_m <- file(msg_file, open = "wb")
  writeLines(enc2utf8(commit_msg), con = con_m, sep = "\n", useBytes = TRUE)
  close(con_m)
  on.exit(unlink(msg_file), add = TRUE)
  res_commit <- run_git(c("commit", "-F", shQuote(msg_file)))
  cat("git commit (exit=", res_commit$status, "):\n", sep = "")
  cat(paste(" ", head(res_commit$output, 15), collapse = "\n"), "\n")
  if (length(res_commit$output) > 15L) {
    cat(sprintf("  ... (%d lineas totales de salida de git commit)\n", length(res_commit$output)))
  }
  if (!res_commit$ok) stop("Fallo git commit")
} else {
  cat("Nada nuevo en staging (commit inicial ya realizado).\n")
}

res_log <- run_git(c("log", "--oneline"))
res_st  <- run_git(c("-c", "core.quotepath=false", "status"))
cat("\ngit log --oneline:\n")
cat(paste(" ", res_log$output, collapse = "\n"), "\n")
cat("\ngit status (inmediatamente despues del commit):\n")
cat(paste(" ", res_st$output, collapse = "\n"), "\n\n")

# Guardar inventario completo del staging del commit inicial (fuera del commit, prefijo v6_)
if (nrow(df_staged) > 0L) {
  write.csv(df_staged, file.path(out_dir, "v6_staging_commit_inicial.csv"), row.names = FALSE, fileEncoding = "UTF-8")
}

# ==============================================================================
# B6. LISTAS DE BORRADO Y CONSERVAR (NO BORRAR NADA) + REPORTE .md EN docs/
# ==============================================================================
cat("--- B6: GENERACION DE LISTAS DE BORRADO Y CONSERVAR (SOLO LISTADO, SIN BORRAR) ---\n")

all_raw <- list.files(".", all.files = TRUE, recursive = TRUE, full.names = TRUE, no.. = TRUE)
all_rel <- sub("^\\./", "", all_raw)
# Excluir el directorio interno .git/
all_rel <- all_rel[!grepl("^\\.git(/|$)", all_rel)]
fi_all <- file.info(all_rel)
proj_files <- data.frame(
  ruta = all_rel,
  tamano_bytes = as.numeric(fi_all$size),
  tamano_MB = mb_from_bytes(fi_all$size),
  fecha = fmt_mtime(fi_all$mtime),
  isdir = !is.na(fi_all$isdir) & fi_all$isdir,
  stringsAsFactors = FALSE
)
proj_files <- proj_files[!proj_files$isdir, , drop = FALSE]
proj_files <- proj_files[order(proj_files$ruta), , drop = FALSE]

# Regla exacta de borrado segun B6
motivo_borrado <- function(rp) {
  bn <- basename(rp)
  if (grepl("^_targets/", rp)) {
    return("Cache interno completo de {targets} del pipeline v1 (_targets/).")
  }
  if (grepl("^data/processed/", rp) && !(bn %in% c("ENA_2015_2025.duckdb", ".gitkeep"))) {
    return("Artefacto procesado intermedio del pipeline v1 en data/processed/ (excepto ENA_2015_2025.duckdb y .gitkeep).")
  }
  if (grepl("^models/", rp) && bn != ".gitkeep") {
    return("Modelo serializado del pipeline v1 en models/ (excepto .gitkeep).")
  }
  if (grepl("^results/", rp) && bn != ".gitkeep") {
    return("Salida tabular, figura o log del pipeline v1 en results/ (04_ a 08_, excepto .gitkeep).")
  }
  if (grepl("^reports/", rp)) {
    return("Carpeta reports/ completa del reporte v1 (incluye reports/.Renviron, .quarto/, figuras y renders).")
  }
  if (grepl("^informe_reproducible_ena/", rp)) {
    return("Subproyecto completo informe_reproducible_ena/ v1 (incluye copias duplicadas en pipeline_r/).")
  }
  if (rp == "articulo_ena_ieee.tex") {
    return("Manuscrito LaTeX v1 en raiz (articulo_ena_ieee.tex) con resultados anteriores a la reconstruccion.")
  }
  if (rp %in% c("docs/diccionario_homologado_2015_2025.csv",
                "docs/diccionario_variables_modelo_limpio.csv",
                "docs/documentacion_tecnica_pipeline.txt")) {
    return("Documentacion/diccionario generado por el pipeline v1 en docs/ (a regenerar en v2).")
  }
  NA_character_
}

motivos_b <- vapply(proj_files$ruta, motivo_borrado, character(1))
idx_borr <- which(!is.na(motivos_b))
df_borr <- data.frame(
  ruta = proj_files$ruta[idx_borr],
  tamano_MB = proj_files$tamano_MB[idx_borr],
  fecha = proj_files$fecha[idx_borr],
  motivo = unname(motivos_b[idx_borr]),
  stringsAsFactors = FALSE
)
write.csv(df_borr, file.path(out_dir, "v6_lista_borrado.csv"), row.names = FALSE, fileEncoding = "UTF-8")

# Regla exacta de conservacion segun B6 (sin clasificar docs/articulos_cientificos_lightgbm.md)
# Nota: renv/library/ (5658 archivos) se agrega en una fila resumen para legibilidad; el resto va archivo por archivo.
motivo_conservar <- function(rp) {
  bn <- basename(rp)
  if (grepl("^data/raw/", rp)) {
    return("Insumo crudo oficial ENA en data/raw/ (CONSERVAR).")
  }
  if (grepl("^diagnosticos/", rp) && !grepl("^diagnosticos/(cache|cache_pdfs)/", rp)) {
    return("Scripts, informes o salidas de diagnostico/auditoria en diagnosticos/ (CONSERVAR).")
  }
  if (grepl("^auditorias/", rp)) {
    return("Auditoria documental e historial de decisiones en auditorias/ (CONSERVAR).")
  }
  if (grepl("^R/", rp)) {
    return("Codigo fuente modular R del proyecto en R/ (CONSERVAR).")
  }
  if (rp == "_targets.R") {
    return("Definicion del grafo {targets} en raiz (CONSERVAR).")
  }
  if (grepl("^renv/", rp) && !grepl("^renv/library/", rp)) {
    return("Infraestructura de entorno reproducible renv/ (CONSERVAR).")
  }
  if (rp %in% c("renv.lock", ".Rprofile", ".Renviron", ".gitignore", "README.md",
                "INFORME_INICIAL_ESTRUCTURA_PROYECTO.md", "matriz_citas_anotada.md",
                "referencias_ena.bib")) {
    return("Archivo raiz central de configuracion, documentacion o referencias (CONSERVAR).")
  }
  if (rp %in% c("docs/articulos_cientificos_lightgbm.csv", "docs/.gitkeep")) {
    return("Recurso bibliografico / marcador expresamente conservado en docs/ (CONSERVAR).")
  }
  if (rp == "data/processed/ENA_2015_2025.duckdb") {
    return("Base DuckDB consolidada expresamente conservada hasta validar pipeline v2 (CONSERVAR).")
  }
  if (rp %in% c("data/processed/.gitkeep", "models/.gitkeep") ||
      (grepl("^results/", rp) && bn == ".gitkeep")) {
    return("Marcador .gitkeep preservado explicitamente al limpiar la carpeta (CONSERVAR).")
  }
  NA_character_
}

motivos_c <- vapply(proj_files$ruta, motivo_conservar, character(1))
idx_cons <- which(!is.na(motivos_c))
df_cons <- data.frame(
  ruta = proj_files$ruta[idx_cons],
  tamano_MB = proj_files$tamano_MB[idx_cons],
  fecha = proj_files$fecha[idx_cons],
  motivo = unname(motivos_c[idx_cons]),
  stringsAsFactors = FALSE
)

# Agregar fila consolidada para renv/library/ (81 paquetes, 5658 archivos)
idx_renv_lib <- which(grepl("^renv/library/", proj_files$ruta))
renv_lib_row <- data.frame(
  ruta = "renv/library/ (resumen carpeta: 81 paquetes, 5658 archivos)",
  tamano_MB = mb_from_bytes(sum(proj_files$tamano_bytes[idx_renv_lib], na.rm = TRUE)),
  fecha = fmt_mtime(file.info("renv/library")$mtime),
  motivo = "Libreria local de paquetes renv/ (CONSERVAR; resumida en 1 fila, ignorada por .gitignore).",
  stringsAsFactors = FALSE
)
df_cons <- rbind(df_cons, renv_lib_row)
df_cons <- df_cons[order(df_cons$ruta), , drop = FALSE]
rownames(df_cons) <- NULL
write.csv(df_cons, file.path(out_dir, "v6_lista_conservar.csv"), row.names = FALSE, fileEncoding = "UTF-8")

# Comprobar solapamiento = 0
overlap <- intersect(df_borr$ruta, df_cons$ruta)
cat("Solapamiento entre v6_lista_borrado y v6_lista_conservar:", length(overlap), "\n")
if (length(overlap) > 0L) stop("ERROR: hay rutas duplicadas entre borrar y conservar!")

# Resumen cuantitativo de borrado por grupo
borr_bytes <- sum(proj_files$tamano_bytes[idx_borr], na.rm = TRUE)
borr_grp <- ifelse(!grepl("/", df_borr$ruta, fixed = TRUE), "raiz",
                   ifelse(grepl("^data/processed/", df_borr$ruta), "data/processed",
                          sub("/.*$", "", df_borr$ruta)))
agg_borr <- aggregate(
  cbind(n_archivos = rep(1L, nrow(df_borr)), tamano_MB = df_borr$tamano_MB) ~ grupo,
  data = data.frame(grupo = borr_grp, tamano_MB = df_borr$tamano_MB),
  FUN = sum
)
agg_borr$tamano_MB <- round(agg_borr$tamano_MB, 4)

cat("\nResumen v6_lista_borrado.csv por grupo (NO SE BORRO NADA):\n")
print(agg_borr, row.names = FALSE)
cat(sprintf("TOTAL A BORRAR: %d archivos | %.4f MB (%.4f GiB) | %.0f bytes\n",
            nrow(df_borr), borr_bytes / (1024^2), borr_bytes / (1024^3), borr_bytes))

cons_bytes <- sum(proj_files$tamano_bytes[idx_cons], na.rm = TRUE) + sum(proj_files$tamano_bytes[idx_renv_lib], na.rm = TRUE)
cat(sprintf("TOTAL A CONSERVAR: %d entradas en CSV (%d archivos individuales incluyendo renv/library) | %.4f MB (%.4f GiB)\n",
            nrow(df_cons), length(idx_cons) + length(idx_renv_lib), cons_bytes / (1024^2), cons_bytes / (1024^3)))

# Reporte separado del archivo .md en docs/ (sin clasificar)
cat("\n--- REPORTE APARTE: ARCHIVO .md EN docs/ (SIN CLASIFICAR) ---\n")
docs_md <- proj_files[grepl("^docs/.*\\.md$", proj_files$ruta, ignore.case = TRUE), , drop = FALSE]
for (i in seq_len(nrow(docs_md))) {
  fp <- docs_md$ruta[i]
  lns <- readLines(fp, warn = FALSE, encoding = "UTF-8")
  heads <- grep("^#", lns, value = TRUE)
  cat(sprintf("  Nombre exacto : %s\n", fp))
  cat(sprintf("  Tamano        : %.4f MB (%d bytes)\n", docs_md$tamano_MB[i], docs_md$tamano_bytes[i]))
  cat(sprintf("  Fecha modif.  : %s\n", docs_md$fecha[i]))
  cat(sprintf("  Lineas        : %d\n", length(lns)))
  cat(sprintf("  Encabezados   : %s\n", paste(heads, collapse = " | ")))
  cat(sprintf("  En v6_borrado : %s | En v6_conservar: %s\n", fp %in% df_borr$ruta, fp %in% df_cons$ruta))
}

# Verificar archivos fuera de ambas listas (excluyendo .git/) para trazabilidad total
classified_idx <- union(union(idx_borr, idx_cons), idx_renv_lib)
unclass <- proj_files[setdiff(seq_len(nrow(proj_files)), classified_idx), , drop = FALSE]
cat("\nOtros elementos no incluidos en borrado ni conservar (fuera de .git/):\n")
u_grp <- ifelse(grepl("^\\.tmp/", unclass$ruta), ".tmp/ (gestion separada Paso 3a)",
         ifelse(grepl("^diagnosticos/cache/", unclass$ruta), "diagnosticos/cache/ (cache local ignorado por Git)",
         ifelse(grepl("^diagnosticos/cache_pdfs/", unclass$ruta), "diagnosticos/cache_pdfs/ (cache local ignorado por Git)",
                unclass$ruta)))
u_agg <- aggregate(
  cbind(n_archivos = rep(1L, nrow(unclass)), tamano_MB = unclass$tamano_MB) ~ categoria,
  data = data.frame(categoria = u_grp, tamano_MB = unclass$tamano_MB),
  FUN = sum
)
u_agg$tamano_MB <- round(u_agg$tamano_MB, 4)
print(u_agg, row.names = FALSE)

cat("\n==============================================================================\n")
cat("SALIDAS v6_ GENERADAS EN diagnosticos/salidas/:\n")
v6_files <- sort(list.files(out_dir, pattern = "^v6_", full.names = TRUE))
fi_v6 <- file.info(v6_files)
print(data.frame(archivo = v6_files, existe = file.exists(v6_files), bytes = fi_v6$size), row.names = FALSE)
cat("==============================================================================\n")
