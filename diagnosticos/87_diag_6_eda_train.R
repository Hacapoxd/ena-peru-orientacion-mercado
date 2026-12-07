# Diagnóstico previo al Paso 6 (R/30_eda.R): ESTRICTAMENTE sobre Train (2015-2023)
# ANTI-FUGA: solo lee data/processed/ena_train.parquet (nunca valid 2024 ni test 2025).
# 100% R, DuckDB en modo solo lectura (3 GB).

suppressPackageStartupMessages({
  library(DBI)
  library(duckdb)
  library(yaml)
  library(survey)
})

dir.create("diagnosticos/salidas", recursive = TRUE, showWarnings = FALSE)
vars_cfg <- yaml::read_yaml("config/variables.yml")
preds <- vapply(vars_cfg$predictoras, `[[`, character(1), "nombre")
tipos <- vapply(vars_cfg$predictoras, `[[`, character(1), "tipo")
bloques <- vapply(vars_cfg$predictoras, `[[`, character(1), "bloque")
niveles <- vapply(vars_cfg$predictoras, `[[`, character(1), "nivel")
meta_vars <- data.frame(
  variable = preds, bloque = bloques, nivel = niveles, tipo = tipos,
  stringsAsFactors = FALSE
)

con <- DBI::dbConnect(duckdb::duckdb(), dbdir = ":memory:")
on.exit(DBI::dbDisconnect(con, shutdown = TRUE), add = TRUE)
DBI::dbExecute(con, "SET memory_limit = '3GB'; SET threads = 4;")
DBI::dbExecute(
  con,
  "CREATE TEMP VIEW v_tr AS SELECT * FROM read_parquet('data/processed/ena_train.parquet')"
)

cat("=== 1. Esquema y candado anti-fuga de ena_train.parquet ===\n")
sch <- DBI::dbGetQuery(con, "DESCRIBE v_tr")
print(sch[, c("column_name", "column_type")], row.names = FALSE)
anios <- DBI::dbGetQuery(con, "SELECT MIN(ANIO) AS min_a, MAX(ANIO) AS max_a, COUNT(*) AS n FROM v_tr")
print(anios, row.names = FALSE)
stopifnot(anios$max_a == 2023L, anios$n == 908182L)

cat("\n=== 2. Auditoria de diseno muestral (PESO, UPM_GRUPO, estratos) ===\n")
peso_chk <- DBI::dbGetQuery(con, paste(
  "SELECT MARCO,",
  "  COUNT(*) AS n,",
  "  SUM(CASE WHEN PESO IS NULL THEN 1 ELSE 0 END) AS n_na,",
  "  SUM(CASE WHEN PESO <= 0 THEN 1 ELSE 0 END) AS n_le0,",
  "  SUM(CASE WHEN PESO < 0.01 THEN 1 ELSE 0 END) AS n_lt001,",
  "  MIN(PESO) AS min_p,",
  "  QUANTILE_CONT(PESO, 0.01) AS p01,",
  "  QUANTILE_CONT(PESO, 0.50) AS p50,",
  "  QUANTILE_CONT(PESO, 0.99) AS p99,",
  "  MAX(PESO) AS max_p",
  "FROM v_tr GROUP BY MARCO ORDER BY MARCO"
))
print(peso_chk, row.names = FALSE)

# Chequear UPMs por (ANIO, CCDD) para detectar posibles lonely PSUs si se estratificara por ANIO x CCDD
lonely <- DBI::dbGetQuery(con, paste(
  "WITH c AS (SELECT ANIO, CCDD, COUNT(DISTINCT UPM_GRUPO) AS n_upm FROM v_tr GROUP BY ANIO, CCDD)",
  "SELECT COUNT(*) AS n_celdas, MIN(n_upm) AS min_upm, SUM(CASE WHEN n_upm = 1 THEN 1 ELSE 0 END) AS n_lonely",
  "FROM c"
))
cat("Celdas ANIO x CCDD (UPM_GRUPO distintos):\n")
print(lonely, row.names = FALSE)

cat("\n=== 3. Faltantes (NA) en las 28 predictoras (Train 2015-2023) ===\n")
na_rows <- lapply(seq_len(nrow(meta_vars)), function(i) {
  v <- meta_vars$variable[i]
  q <- sprintf(paste(
    "SELECT '%s' AS variable,",
    "  COUNT(*) - COUNT(%s) AS n_na,",
    "  ROUND(100.0 * (COUNT(*) - COUNT(%s)) / COUNT(*), 3) AS pct_na_bruto,",
    "  ROUND(100.0 * SUM(CASE WHEN %s IS NULL THEN PESO ELSE 0 END) / SUM(PESO), 3) AS pct_na_pond,",
    "  COUNT(DISTINCT %s) AS n_distintos",
    "FROM v_tr"
  ), v, v, v, v, v)
  DBI::dbGetQuery(con, q)
})
df_na <- merge(meta_vars, do.call(rbind, na_rows), by = "variable", sort = FALSE)
print(df_na, row.names = FALSE)
utils::write.csv(df_na, "diagnosticos/salidas/diag6_faltantes_28vars.csv", row.names = FALSE)

cat("\n=== 4. Distribucion y ceros de las 7 variables numericas/enteras ===\n")
num_vars <- meta_vars$variable[meta_vars$tipo %in% c("numerica", "entera")]
num_rows <- lapply(num_vars, function(v) {
  q <- sprintf(paste(
    "SELECT '%s' AS variable,",
    "  COUNT(%s) AS n_obs,",
    "  ROUND(100.0 * SUM(CASE WHEN %s = 0 THEN 1 ELSE 0 END) / COUNT(%s), 2) AS pct_cero,",
    "  MIN(%s) AS min_v,",
    "  ROUND(QUANTILE_CONT(%s, 0.25), 4) AS p25,",
    "  ROUND(QUANTILE_CONT(%s, 0.50), 4) AS p50,",
    "  ROUND(QUANTILE_CONT(%s, 0.75), 4) AS p75,",
    "  ROUND(QUANTILE_CONT(%s, 0.95), 4) AS p95,",
    "  ROUND(QUANTILE_CONT(%s, 0.99), 4) AS p99,",
    "  MAX(%s) AS max_v",
    "FROM v_tr"
  ), v, v, v, v, v, v, v, v, v, v, v)
  DBI::dbGetQuery(con, q)
})
df_num <- do.call(rbind, num_rows)
print(df_num, row.names = FALSE)
utils::write.csv(df_num, "diagnosticos/salidas/diag6_numericas_train.csv", row.names = FALSE)

cat("\n=== 5. Correlacion Spearman entre numericas (pares |rho| >= 0.25) ===\n")
dat_num <- DBI::dbGetQuery(con, sprintf(
  "SELECT %s FROM v_tr", paste(num_vars, collapse = ", ")
))
cor_sp <- stats::cor(dat_num, use = "pairwise.complete.obs", method = "spearman")
print(round(cor_sp, 3))
utils::write.csv(round(cor_sp, 4), "diagnosticos/salidas/diag6_spearman_numericas.csv")

cat("\n=== 6. Categorias raras (< 1% bruto) en categoricas/binarias ===\n")
cat_vars <- meta_vars$variable[meta_vars$tipo %in% c("categorica", "binaria")]
raras <- do.call(rbind, lapply(cat_vars, function(v) {
  q <- sprintf(paste(
    "SELECT '%s' AS variable, CAST(%s AS VARCHAR) AS categoria,",
    "  COUNT(*) AS n, ROUND(100.0 * COUNT(*) / (SELECT COUNT(*) FROM v_tr WHERE %s IS NOT NULL), 3) AS pct",
    "FROM v_tr WHERE %s IS NOT NULL GROUP BY %s HAVING pct < 1.0 ORDER BY pct ASC"
  ), v, v, v, v, v)
  DBI::dbGetQuery(con, q)
}))
cat(sprintf("Total categorias < 1%%: %d\n", nrow(raras)))
print(utils::head(raras, 30), row.names = FALSE)
utils::write.csv(raras, "diagnosticos/salidas/diag6_categorias_raras.csv", row.names = FALSE)

cat("\n=== 7. Top 15 cultivos por filas y prevalencia ponderada de ORIENTACION_MERCADO ===\n")
top_cult <- DBI::dbGetQuery(con, paste(
  "SELECT P204_COD, MIN(P204_NOM) AS P204_NOM, COUNT(*) AS n_filas,",
  "  ROUND(100.0 * COUNT(*) / (SELECT COUNT(*) FROM v_tr), 2) AS pct_filas,",
  "  ROUND(100.0 * SUM(ORIENTACION_MERCADO * PESO) / SUM(PESO), 2) AS pct_vende_pond",
  "FROM v_tr GROUP BY P204_COD ORDER BY n_filas DESC LIMIT 15"
))
print(top_cult, row.names = FALSE)
utils::write.csv(top_cult, "diagnosticos/salidas/diag6_top15_cultivos.csv", row.names = FALSE)

cat("\n=== 8. Benchmark survey::svydesign sobre Train completo (908,182 filas) ===\n")
t0 <- proc.time()
d_svy_raw <- DBI::dbGetQuery(
  con,
  "SELECT ANIO, MARCO, CCDD, REGION, UPM_GRUPO, PESO, ORIENTACION_MERCADO, P204_TIPO FROM v_tr"
)
# Opcion A: estratificado por ANIO (0 lonely PSUs; coherente con DEC §5-6)
dis_a <- survey::svydesign(ids = ~UPM_GRUPO, strata = ~ANIO,
                           weights = ~PESO, data = d_svy_raw, nest = TRUE)
m_glob_a <- survey::svymean(~ORIENTACION_MERCADO, dis_a)
ci_glob_a <- stats::confint(m_glob_a)
by_anio <- survey::svyby(~ORIENTACION_MERCADO, ~ANIO, dis_a, survey::svymean, vartype = c("se", "ci"))
by_reg <- survey::svyby(~ORIENTACION_MERCADO, ~REGION, dis_a, survey::svymean, vartype = c("se", "ci"))
elapsed_a <- (proc.time() - t0)[["elapsed"]]

# Opcion B: estratificado por ANIO x CCDD con lonely.psu = 'adjust' (2 celdas Callao con 1 UPM)
old_opt <- getOption("survey.lonely.psu")
on.exit(options(survey.lonely.psu = old_opt), add = TRUE)
options(survey.lonely.psu = "adjust")
t1 <- proc.time()
dis_b <- survey::svydesign(ids = ~UPM_GRUPO, strata = ~interaction(ANIO, CCDD),
                           weights = ~PESO, data = d_svy_raw, nest = TRUE)
m_glob_b <- survey::svymean(~ORIENTACION_MERCADO, dis_b)
elapsed_b <- (proc.time() - t1)[["elapsed"]]

cat(sprintf("Opcion A (strata=ANIO): %.2f seg | media=%.4f (SE=%.5f, IC95=[%.4f, %.4f])\n",
            elapsed_a, coef(m_glob_a), survey::SE(m_glob_a), ci_glob_a[1], ci_glob_a[2]))
cat(sprintf("Opcion B (strata=ANIOxCCDD, lonely='adjust'): %.2f seg | media=%.4f (SE=%.5f)\n",
            elapsed_b, coef(m_glob_b), survey::SE(m_glob_b)))
print(by_anio, row.names = FALSE)
print(by_reg, row.names = FALSE)
utils::write.csv(by_anio, "diagnosticos/salidas/diag6_survey_anio.csv", row.names = FALSE)
utils::write.csv(by_reg, "diagnosticos/salidas/diag6_survey_region.csv", row.names = FALSE)

cat("\n=== DIAGNOSTICO PASO 6 COMPLETADO OK ===\n")
