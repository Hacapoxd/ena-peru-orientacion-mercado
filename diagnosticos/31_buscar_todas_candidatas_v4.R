# ==============================================================================
# DIAGNOSTICO V4 - SCRIPT 31: BUSQUEDA EXHAUSTIVA DE TODAS LAS COLUMNAS DE SUPERFICIE
# Solo R (DBI, duckdb, data.table, base R).
# ==============================================================================
library(data.table)

hdr14 <- names(fread("data/raw/ENA_2014_2024.csv", nrows = 0))
gz <- gzfile("data/raw/ENA_2025_consolidado.csv", "rt")
line1 <- readLines(gz, n = 1)
close(gz)
hdr25 <- names(fread(text = paste0(line1, "\n"), nrows = 0))
all_cols <- sort(unique(c(hdr14, hdr25)))

# Buscar patrones amplios de superficie / area / hectarea / parcela / uso tierra / recuadros
pat <- "SUP|AREA|HEC|_HA$|_HA_|PARC|AGRI|CULT|REC|TOT|P104|P105|P106|P113|P117|P118|P12[7-9]|P13[0-9]|P14[4-8]|P201|P210|P217|P120[1-3]|P120[6-9]|P121[0-5]|P1216D"
hits <- all_cols[grepl(pat, all_cols, ignore.case = TRUE)]

cat(sprintf("=== HITS AMPLIOS EN CSV14/CSV25 (%d columnas) ===\n", length(hits)))
dt_hits <- data.table(
  col = hits,
  en_csv14 = hits %in% hdr14,
  en_csv25 = hits %in% hdr25
)
print(dt_hits, nrows = 300)

# Tambien inspeccionar columnas que NO empiezan por P[0-9] (posibles totales/resumenes)
non_p <- all_cols[!grepl("^P[0-9]", all_cols)]
cat(sprintf("\n=== COLUMNAS QUE NO EMPIEZAN CON P[0-9] (%d) ===\n", length(non_p)))
print(data.table(col = non_p, en_csv14 = non_p %in% hdr14, en_csv25 = non_p %in% hdr25), nrows = 200)

# Consultar diccionario_variables_unificadas_2014_2025.csv para descripciones de esas columnas
if (file.exists("data/raw/diccionario_variables_unificadas_2014_2025.csv")) {
  dic <- fread("data/raw/diccionario_variables_unificadas_2014_2025.csv")
  cat("\n=== COLUMNAS DEL DICCIONARIO UNIFICADO ===\n")
  print(names(dic))
  vcol <- names(dic)[1]
  cat("\n=== ENTRADAS DE SUPERFICIE EN DICCIONARIO UNIFICADO ===\n")
  txt_all <- apply(dic, 1, paste, collapse = " ")
  m <- grepl("superficie|hect|parcela|P104|P105|P117|P127|P128|P129|P139|P145|P146|P147|P1201|P1202|P1206|P1208|P1215|P210|P217", txt_all, ignore.case = TRUE)
  print(dic[m], nrows = 200)
}
