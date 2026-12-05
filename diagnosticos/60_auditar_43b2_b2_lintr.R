# Paso 4.3-B2 — Parte B2: Auditoria detallada de lintr (actual vs commit 809efe1)
# No desactiva ningun linter; reporta cada aviso por archivo, linea y simbolo.

auditar_dir_lintr <- function(raiz_dir, etiqueta) {
  old_wd <- getwd()
  on.exit(setwd(old_wd), add = TRUE)
  setwd(raiz_dir)
  l_r <- lintr::lint_dir("R")
  l_t <- lintr::lint_dir("tests")
  todos <- c(l_r, l_t)
  if (length(todos) == 0L) {
    return(tibble::tibble(
      version = character(), archivo = character(), linea = integer(),
      columna = integer(), linter = character(), mensaje = character()
    ))
  }
  tibble::tibble(
    version = etiqueta,
    archivo = vapply(todos, function(x) x[["filename"]], character(1L)),
    linea = vapply(todos, function(x) as.integer(x[["line_number"]]), integer(1L)),
    columna = vapply(todos, function(x) as.integer(x[["column_number"]]), integer(1L)),
    linter = vapply(todos, function(x) x[["linter"]], character(1L)),
    mensaje = vapply(todos, function(x) x[["message"]], character(1L))
  )
}

args <- commandArgs(trailingOnly = TRUE)
raiz_actual <- normalizePath(".", winslash = "/", mustWork = TRUE)
df_actual <- auditar_dir_lintr(raiz_actual, "actual_43b2")

cat("=== LINTR EN ARBOL ACTUAL (4.3-B2) ===\n")
cat(sprintf("Total avisos: %d\n", nrow(df_actual)))
print(stats::aggregate(linea ~ archivo + linter, data = df_actual, FUN = length), row.names = FALSE)
cat("\nListado completo de avisos en arbol actual:\n")
for (i in seq_len(nrow(df_actual))) {
  cat(sprintf(
    "%2d. %s:%d:%d [%s] %s\n",
    i, df_actual$archivo[i], df_actual$linea[i], df_actual$columna[i],
    df_actual$linter[i], df_actual$mensaje[i]
  ))
}
utils::write.csv(
  df_actual,
  file.path(raiz_actual, "diagnosticos", "salidas", "v12_43b2_b2_lintr_actual.csv"),
  row.names = FALSE
)

if (length(args) >= 1L && dir.exists(args[1L])) {
  df_base <- auditar_dir_lintr(normalizePath(args[1L], winslash = "/", mustWork = TRUE), "commit_809efe1")
  cat("\n=== LINTR EN COMMIT 809efe1 (WORKTREE LIMPIO) ===\n")
  cat(sprintf("Total avisos en 809efe1: %d\n", nrow(df_base)))
  print(stats::aggregate(linea ~ archivo + linter, data = df_base, FUN = length), row.names = FALSE)
  utils::write.csv(
    df_base,
    file.path(raiz_actual, "diagnosticos", "salidas", "v12_43b2_b2_lintr_809efe1.csv"),
    row.names = FALSE
  )
}
