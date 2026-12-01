library(DBI); library(duckdb); library(data.table)
con <- dbConnect(duckdb(), dbdir = ":memory:")
on.exit(try(dbDisconnect(con, shutdown = TRUE), silent = TRUE), add = TRUE)
dbExecute(con, "CREATE MACRO num(x) AS TRY_CAST(NULLIF(TRIM(CAST(x AS VARCHAR)),'') AS DOUBLE);")

p_ex14 <- gsub("'", "''", normalizePath("diagnosticos/cache/v4_extra_14_24.parquet", winslash = "/"))
p_ex25 <- gsub("'", "''", normalizePath("diagnosticos/cache/v4_extra_2025.parquet", winslash = "/"))

cat("=== 1. P118_AREA_D en 2025 ===\n")
print(dbGetQuery(con, sprintf("
  SELECT MIN(num(P118_AREA_D)) mn, MEDIAN(num(P118_AREA_D)) md, MAX(num(P118_AREA_D)) mx,
         MIN(LENGTH(TRIM(P118_AREA_D))) minlen, MAX(LENGTH(TRIM(P118_AREA_D))) maxlen
  FROM read_parquet('%s') WHERE P118_AREA_D IS NOT NULL;
", p_ex25)))
print(dbGetQuery(con, sprintf("
  SELECT P118_AREA_E, P118_AREA_D, P117_SUP_ha, P115_COD
  FROM read_parquet('%s') WHERE P118_AREA_D IS NOT NULL LIMIT 10;
", p_ex25)))

cat("\n=== 2. DISTRIBUCION P115_COD < 9000 (CULTIVADA) vs <= 9003 (AGRICOLA) vs TOTAL (2023-2025) ===\n")
print(dbGetQuery(con, sprintf("
  WITH ua_u AS (
    SELECT CAST(num(ANIO) AS INT) AS ANIO, CCDD, CCPP, CCDI, NSEGM, ID_PROD, UA,
           SUM(CASE WHEN CAST(num(P115_COD) AS INT) < 9000 THEN num(P117_SUP_ha) ELSE 0 END) AS cult_ha,
           SUM(CASE WHEN CAST(num(P115_COD) AS INT) < 9000 OR TRIM(P115_COD) IN ('9001','9002','9003') THEN num(P117_SUP_ha) ELSE 0 END) AS agri_ha,
           SUM(CASE WHEN CAST(num(P115_COD) AS INT) >= 9004 THEN num(P117_SUP_ha) ELSE 0 END) AS noagri_ha,
           SUM(num(P117_SUP_ha)) AS tot_ha
    FROM read_parquet(['%s','%s'])
    WHERE CAST(num(ANIO) AS INT) >= 2023 AND CAST(num(CODIGO) AS INT) = 1
      AND P117_SUP_ha IS NOT NULL AND COALESCE(MODULO_ORIGEN,'') != 'USOSTIERRA'
    GROUP BY 1,2,3,4,5,6,7
  )
  SELECT ANIO, COUNT(*) AS n_ua,
         SUM(CASE WHEN cult_ha > 50 THEN 1 ELSE 0 END) AS cult_gt50,
         ROUND(100.0*SUM(CASE WHEN cult_ha > 50 THEN 1 ELSE 0 END)/COUNT(*), 3) AS pct_cult_gt50,
         SUM(CASE WHEN agri_ha > 50 THEN 1 ELSE 0 END) AS agri_gt50,
         ROUND(100.0*SUM(CASE WHEN agri_ha > 50 THEN 1 ELSE 0 END)/COUNT(*), 3) AS pct_agri_gt50,
         SUM(CASE WHEN tot_ha > 50 THEN 1 ELSE 0 END) AS tot_gt50,
         ROUND(MEDIAN(cult_ha), 3) AS med_cult, ROUND(MEDIAN(agri_ha), 3) AS med_agri, ROUND(MEDIAN(tot_ha), 3) AS med_tot
  FROM ua_u GROUP BY 1 ORDER BY 1;
", p_ex14, p_ex25)))

cat("\n=== 3. VERIFICAR ETIQUETAS EXACTAS P115_NOM PARA CODIGOS 9001..9012 DESDE CSV 2025 ===\n")
# Leer lineas hasta encontrar todos los 9001..9012 (streaming rapido)
gz <- gzfile("data/raw/ENA_2025_consolidado.csv", "rt", encoding = "UTF-8")
hdr <- trimws(scan(text = sub("^\ufeff", "", readLines(gz, n = 1)), sep = ",", what = character(), quiet = TRUE))
idx_cod <- which(hdr == "P115_COD")
idx_nom <- which(hdr == "P115_NOM")
idx_tip <- which(hdr == "P115_TIPO")
cat(sprintf("Indices CSV 2025: P115_COD=%d, P115_NOM=%d, P115_TIPO=%d\n", idx_cod, idx_nom, idx_tip))
found <- list()
n_read <- 0L
repeat {
  chunk <- readLines(gz, n = 20000L, warn = FALSE)
  if (length(chunk) == 0L) break
  n_read <- n_read + length(chunk)
  hits <- chunk[grepl(",90(0[1-9]|1[0-2]),", chunk)]
  if (length(hits) > 0L) {
    dt_h <- fread(text = paste(c(paste(hdr, collapse = ","), hits), collapse = "\n"),
                  select = c("P115_COD", "P115_NOM", "P115_TIPO"), colClasses = "character")
    u <- unique(dt_h[P115_COD %in% sprintf("90%02d", 1:12)])
    for (r in seq_len(nrow(u))) {
      k <- u$P115_COD[r]
      if (is.null(found[[k]])) found[[k]] <- u[r]
    }
  }
  if (length(found) >= 12L || n_read >= 600000L) break
}
close(gz)
if (length(found) > 0L) print(rbindlist(found)[order(P115_COD)])
