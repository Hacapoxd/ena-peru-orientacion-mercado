# Diagnóstico 4.3-A — Puntos 1 (Columnas) y 2 (Valores raros)
# SOLO LECTURA sobre data/processed/ena_v2.duckdb (tabla ena_raw)

source("diagnosticos/48_diag_43a_utils.R")

construir_especificacion_p1 <- function() {
  tibble::tribble(
    ~grupo, ~variable, ~cols_ena_raw, ~regla_anios_dec,
    "Ex-Ante #01", "P104_SUP_ha", "P104_SUP_1,P104_SUP_2,P104_EQUIV_1,P104_EQUIV_2,P104_SUP_ha,P1202_ENT,P1202_DEC,P1202_EQUIV_1,P1202_EQUIV_2,P146_SUP_ha", "2015:P104_SUP/EQUIV; 16-17,19,21-22:P104_SUP_ha; 18:P1202; 23-25:P104_SUP_ha+P146_SUP_ha",
    "Ex-Ante #02", "NUM_PARCELAS", "P103,P1201,P102,P145", "15-17,19,21-22:P103; 18:P1201; 23-25:P102+P145",
    "Ex-Ante #03", "P111_1", "P110_1,P111_1", "15-22:P110_1; 23-25:P111_1 (sin P1215A_1)",
    "Ex-Ante #04", "P204_TIPO", "P204_TIPO", "2015-2025",
    "Ex-Ante #05", "P208", "P208", "2015-2025",
    "Ex-Ante #06", "P212", "P212", "2015-2025",
    "Ex-Ante #07", "P213", "P213", "2015-2025 (0 si P212=1)",
    "Ex-Ante #08", "P214", "P214", "2015-2025 (0 si P204_TIPO in 2,3)",
    "Ex-Ante #09", "P236", "P236,P204_COD,P234_COD", "2015-2025 (union CAP200E)",
    "Ex-Ante #10", "P238", "P238,P204_COD,P234_COD", "2015-2025 (union CAP200E)",
    "Ex-Ante #11", "P240", "P240,P204_COD,P234_COD", "2015-2025 (union CAP200E)",
    "Ex-Ante #12", "P301A_3", "P301A_3", "2015-2025",
    "Ex-Ante #13", "P701", "P701", "2015-2025",
    "Ex-Ante #14", "P704", "P704", "2015-2025",
    "Ex-Ante #15", "P801", "P801", "2015-2025",
    "Ex-Ante #16", "P901", "P901", "2015-2019,2022-2025 (NA 2021)",
    "Ex-Ante #17", "P905", "P905", "2015-2019,2022-2025 (NA 2021)",
    "Ex-Ante #18", "P1103", "P1102,P1103", "2015-2025 (P1102=1)",
    "Ex-Ante #19", "P1104_A", "P1102,P1104_A", "2015-2025 (P1102=1)",
    "Ex-Ante #20", "P1105", "P1102,P1105", "2015-2025 (P1102=1)",
    "Ex-Ante #21", "P1106", "P1102,P1106", "2015-2019,2022-2025 (P1102=1, NA 2021)",
    "Ex-Ante #22", "P101", "P101", "2015-2017,2019,2022-2025 (NA 2018,2021)",
    "Ex-Ante #23", "REGION", "REGION", "2015-2025",
    "Ex-Ante #24", "CCDD", "CCDD", "2015-2025",
    "Completo #25", "P217_SUP_ha", "P217_SUP_ha,P217_SUP_1,P217_SUP_2,P104_EQUIV_1,P104_EQUIV_2,P1202_EQUIV_1,P1202_EQUIV_2", "15:P217*EQ104; 18:P217*EQ1202; resto:P217_SUP_ha",
    "Completo #26", "PRODUCCION_KG", "P219_CANT_1,P219_CANT_2,P219_EQUIV_KG,P219_UM,P204_NOM", "2015-2025",
    "Completo #27", "P1001A_TOTAL", "P1001A_TOTAL", "2015-2025 (deflactor IPC externo)",
    "Completo #28", "P707_1", "P707_1", "2015-2025",
    "Objetivo", "ORIENTACION_MERCADO", "P220_1_CANT_1,P220_1_CANT_2,P220_1_VAL", "2015-2025",
    "Corte F6", "C09", "P1206_SUP_1,P1206_SUP_2,P1202_EQUIV_1,P1202_EQUIV_2,P1202_UM,P115_COD,P117_SUP_ha,MODULO_ORIGEN", "15-22:P1206_SUP*P1202_EQUIV; 23-25:P117_SUP_ha (P115_COD<9000, !USOSTIERRA)",
    "Llave UA", "LLAVE_UA", "ANIO,CCDD,CCPP,CCDI,CONGLOMERADO,NSEGM,NSELUA,ID_PROD,UA", "15-22:CONGLOMERADO+NSELUA; 23-25:NSEGM+ID_PROD",
    "Diseno", "UPM", "CONGLOMERADO,NSEGM", "15-22:CONGLOMERADO; 23-25:NSEGM",
    "Diseno", "PESO", "FACTOR,FACTOR_PRODUCTOR", "15-22:FACTOR; 23-25:FACTOR_PRODUCTOR (fila CAP200AB)",
    "Filtros F1-F5", "FILTROS", "ANIO,RESFIN,CODIGO,P204_TIPO,MODULO_ORIGEN,P208,P212,P220_1_CANT_1,P220_1_CANT_2,P220_1_VAL", "F1..F5 (DEC §2.1)",
    "Auxiliares", "AUX_ENA_RAW", "P104_ENT,P104_DEC,P144,P146_SUP_1,P146_SUP_2,P146_EQUIV_1,P146_EQUIV_2,P1206", "Auditoría / verificación / excluidas"
  )
}

auditar_presencia_79_cols <- function(con) {
  schema <- DBI::dbGetQuery(con, "DESCRIBE ena_raw")
  cols <- schema$column_name
  exprs <- vapply(cols, function(c) {
    sprintf("COUNT(%s) AS %s", q_id(con, c), q_id(con, paste0("n__", c)))
  }, character(1L))
  sql <- sprintf(
    "SELECT ANIO, %s FROM ena_raw GROUP BY ANIO ORDER BY ANIO",
    paste(exprs, collapse = ", ")
  )
  ancho <- DBI::dbGetQuery(con, sql)
  ancho <- ancho[order(ancho$ANIO), , drop = FALSE]
  anios <- as.integer(ancho$ANIO)
  largo <- do.call(rbind, lapply(cols, function(c) {
    vals <- as.numeric(ancho[[paste0("n__", c)]])
    anios_con <- anios[vals > 0]
    tibble::tibble(
      columna = c,
      tipo_duckdb = schema$column_type[schema$column_name == c],
      n_no_nulos_total = sum(vals),
      anios_con_datos = paste(anios_con, collapse = ","),
      n_anios_con_datos = length(anios_con)
    )
  }))
  names(ancho)[-1] <- paste0("n_", cols)
  list(largo = largo, ancho = ancho)
}

auditar_discrepancias_yaml <- function() {
  raiz <- obtener_raiz_proyecto()
  vars_yml <- yaml::read_yaml(file.path(raiz, "config", "variables.yml"))
  cfg_yml <- yaml::read_yaml(file.path(raiz, "config", "config.yml"))
  ipc_existe <- file.exists(file.path(raiz, cfg_yml$rutas$ipc_csv))

  discs <- list(
    tibble::tibble(
      elemento = "metadatos.version_decisiones",
      en_variables_yml = paste0("v", vars_yml$metadatos$version_decisiones, " (", vars_yml$metadatos$fecha_decisiones, ")"),
      en_decisiones = "v1.1.1 (2026-12-02)",
      tipo = "desfase_version",
      detalle = "config/variables.yml (y config/config.yml L6) siguen referenciando v1.1 en vez de v1.1.1"
    ),
    tibble::tibble(
      elemento = "config/ipc_peru_2015_2025.csv",
      en_variables_yml = "mencionado en P1001A_TOTAL y config.yml L25",
      en_decisiones = "DEC §4.2-#27 y §10-P1 (deflactor IPC Nacional INEI)",
      tipo = if (ipc_existe) "ok" else "archivo_faltante",
      detalle = sprintf("Existe en disco: %s", ipc_existe)
    ),
    tibble::tibble(
      elemento = "excluidas[P1206]",
      en_variables_yml = vars_yml$excluidas[[4]]$motivo,
      en_decisiones = "DEC §5 L129: Solo tiene datos en 2023-2025 (1/2); en 2022 es P1227; no confundir con P1206_SUP_1/2 de 2015-2022 (C09)",
      tipo = "desfase_redaccion_v1.1.1",
      detalle = "No incluye la aclaracion v1.1.1 que distingue P1206 de P1206_SUP_1/2"
    ),
    tibble::tibble(
      elemento = "diseno_muestral[PESO].valores_validos",
      en_variables_yml = "min: 0, exclusivo_min: true (PESO > 0)",
      en_decisiones = "DEC §6 no fija explicitamente cota > 0 vs >= 0",
      tipo = "regla_adicional_en_yml",
      detalle = "variables.yml exige PESO > 0 estricto; DEC §6 solo indica tomar de fila CAP200AB"
    ),
    tibble::tibble(
      elemento = "predictoras[P1105 y P1106].descripcion",
      en_variables_yml = "Variable del titular Cap. 1100 con P1102 = 1 (...)",
      en_decisiones = "DEC §4.1-#20 y #21 tampoco nombran etiqueta semantica (educacion / lengua)",
      tipo = "descripcion_generica",
      detalle = "No explicita significado sustantivo; rangos y codigos a NA (99 y 9) si coinciden"
    ),
    tibble::tibble(
      elemento = "predictoras[NUM_PARCELAS y P104_SUP_ha].descripcion",
      en_variables_yml = "Resumen corto sin formula por anio (omiten P1201 en 2018, P102+P145 en 2023+, P104_SUP/EQUIV en 2015)",
      en_decisiones = "DEC §4.1-#1 y #2 detallan construccion exacta por periodo",
      tipo = "detalle_construccion_omitido",
      detalle = "valores_validos y na_estructural si coinciden con DEC §4.1"
    ),
    tibble::tibble(
      elemento = "predictoras[P217_SUP_ha, PRODUCCION_KG, P1001A_TOTAL, P101]",
      en_variables_yml = "valores_validos fijos; no codifica reglas cruzadas (P101>P1104_A, P217>10*P104 en 2018, P213=0 si P212=1, P214=0 si TIPO in 2,3)",
      en_decisiones = "DEC §4.1-#7,#8,#22 y §4.2-#25 definen reglas condicionales",
      tipo = "reglas_condicionales_solo_texto",
      detalle = "Estan en campo descripcion como texto libre, no como metadato estructurado"
    ),
    tibble::tibble(
      elemento = "predictoras[P111_1] y columnas de construccion",
      en_variables_yml = "Solo nombra variable armonizada; no mapea columnas fuente (P110_1, P103, P1201, P146_SUP_ha, etc.)",
      en_decisiones = "DEC §4.1 y §4.2 especifican columnas fuente por anio",
      tipo = "mapeo_fuente_ausente_en_yml",
      detalle = "El mapeo vive en DECISIONES §4 y columnas_ingesta.yml, no en variables.yml"
    )
  )
  do.call(rbind, discs)
}

# Auditoria de caracteres de control / espacios en TODAS las 78 columnas VARCHAR
auditar_control_todas_varchar <- function(con) {
  schema <- DBI::dbGetQuery(con, "DESCRIBE ena_raw")
  vcols <- schema$column_name[schema$column_type == "VARCHAR"]
  res <- lapply(vcols, function(col) {
    qc <- q_id(con, col)
    sql <- sprintf(
      paste0(
        "SELECT '%s' AS columna, ANIO, ",
        "COUNT(%s) AS n_no_nulos, ",
        "SUM(CASE WHEN %s LIKE '%%,%%' THEN 1 ELSE 0 END) AS n_coma, ",
        "SUM(CASE WHEN regexp_matches(%s, chr(9)) THEN 1 ELSE 0 END) AS n_tab, ",
        "SUM(CASE WHEN regexp_matches(%s, '[' || chr(10) || chr(13) || ']') THEN 1 ELSE 0 END) AS n_salto_linea, ",
        "SUM(CASE WHEN regexp_matches(%s, chr(160)) THEN 1 ELSE 0 END) AS n_nbsp, ",
        "SUM(CASE WHEN regexp_matches(%s, '[\\x00-\\x1F\\x7F]') THEN 1 ELSE 0 END) AS n_ctrl_cualquiera, ",
        "SUM(CASE WHEN %s IS NOT NULL AND %s != TRIM(%s) THEN 1 ELSE 0 END) AS n_espacio_borde ",
        "FROM ena_raw GROUP BY ANIO ORDER BY ANIO"
      ),
      col, qc, qc, qc, qc, qc, qc, qc, qc, qc
    )
    DBI::dbGetQuery(con, sql)
  })
  df <- do.call(rbind, res)
  df[df$n_coma > 0 | df$n_tab > 0 | df$n_salto_linea > 0 |
       df$n_nbsp > 0 | df$n_ctrl_cualquiera > 0 | df$n_espacio_borde > 0, , drop = FALSE]
}

auditar_numericas <- function(con) {
  spec_num <- tibble::tribble(
    ~columna, ~min_val, ~max_val, ~exclusivo_min, ~nota_rango,
    "FACTOR", 0, NA_real_, TRUE, "DEC §6 / yml: > 0 (2015-2022)",
    "FACTOR_PRODUCTOR", 0, NA_real_, TRUE, "DEC §6 / yml: > 0 (2023-2025)",
    "P101", 0, 89, FALSE, "DEC §4.1-#22: 0-89",
    "P102", 1, 500, FALSE, "DEC §4.1-#2: 1-500 (2023-2025)",
    "P103", 1, 500, FALSE, "DEC §4.1-#2: 1-500 (2015-2022; en 2023+ es segmento)",
    "P1201", 1, 500, FALSE, "DEC §4.1-#2: 1-500 (2018; en 2023+ cambia significado)",
    "P104_SUP_ha", 0, NA_real_, FALSE, "DEC §4.1-#1: >= 0",
    "P104_SUP_1", 0, NA_real_, FALSE, "DEC §4.1-#1: >= 0",
    "P104_SUP_2", 0, 999, FALSE, "DEC §4: decimal 0-999 (/1000)",
    "P104_ENT", 0, NA_real_, FALSE, "Auxiliar >= 0",
    "P104_DEC", 0, 999, FALSE, "Auxiliar decimal 0-999",
    "P104_EQUIV_1", 0, NA_real_, FALSE, "DEC §4: >= 0",
    "P104_EQUIV_2", 0, 9999, FALSE, "DEC §4: decimal 0-9999 (/10000)",
    "P1202_ENT", 0, NA_real_, FALSE, "DEC §4.1-#1: >= 0",
    "P1202_DEC", 0, 999, FALSE, "DEC §4: decimal 0-999 (/1000)",
    "P1202_EQUIV_1", 0, NA_real_, FALSE, "DEC §2.2/§4: >= 0",
    "P1202_EQUIV_2", 0, 9999, FALSE, "DEC §2.2/§4: decimal 0-9999 (/10000)",
    "P145", 0, 500, FALSE, "DEC §4.1-#2: parcelas adicionales >= 0",
    "P146_SUP_ha", 0, NA_real_, FALSE, "DEC §4.1-#1: >= 0",
    "P146_SUP_1", 0, NA_real_, FALSE, "Auxiliar >= 0",
    "P146_SUP_2", 0, 999, FALSE, "Auxiliar decimal 0-999",
    "P146_EQUIV_1", 0, NA_real_, FALSE, "Auxiliar >= 0",
    "P146_EQUIV_2", 0, 9999, FALSE, "Auxiliar decimal 0-9999",
    "P1206_SUP_1", 0, NA_real_, FALSE, "DEC §2.2: >= 0",
    "P1206_SUP_2", 0, 999, FALSE, "DEC §2.2: decimal 0-999 (/1000)",
    "P117_SUP_ha", 0, NA_real_, FALSE, "DEC §2.2: >= 0",
    "P217_SUP_1", 0, NA_real_, FALSE, "DEC §4.2-#25: >= 0",
    "P217_SUP_2", 0, 999, FALSE, "DEC §4.2-#25: decimal 0-999 (/1000)",
    "P217_SUP_ha", 0.0001, NA_real_, FALSE, "DEC §4.2-#25: < 0.0001 -> NA",
    "P219_CANT_1", 0, NA_real_, FALSE, "DEC §4.2-#26: >= 0 (sin tope 9,999,999)",
    "P219_CANT_2", 0, 999, FALSE, "DEC §4.2-#26: 0-999 (sin tope >=999)",
    "P219_EQUIV_KG", 0, NA_real_, TRUE, "DEC §4.2-#26: > 0 (sin tope >1000)",
    "P220_1_CANT_1", 0, NA_real_, FALSE, "DEC §3: >= 0",
    "P220_1_CANT_2", 0, 999, FALSE, "DEC §3: 0-999",
    "P220_1_VAL", 0, NA_real_, FALSE, "DEC §3: >= 0",
    "P1001A_TOTAL", 0, NA_real_, FALSE, "DEC §4.2-#27: >= 0",
    "P1104_A", 15, 100, FALSE, "DEC §4.1-#19: 15-100 (titular P1102=1)"
  )

  filas <- lapply(seq_len(nrow(spec_num)), function(i) {
    r <- spec_num[i, ]
    qc <- q_id(con, r$columna)
    vnum <- sql_num(qc)
    cond_min <- if (is.na(r$min_val)) "FALSE" else if (r$exclusivo_min) sprintf("%s <= %s", vnum, r$min_val) else sprintf("%s < %s", vnum, r$min_val)
    cond_max <- if (is.na(r$max_val)) "FALSE" else sprintf("%s > %s", vnum, r$max_val)
    sql <- sprintf(
      paste0(
        "SELECT '%s' AS columna, ANIO, ",
        "COUNT(%s) AS n_no_nulos, ",
        "SUM(CASE WHEN %s IS NOT NULL AND %s IS NULL THEN 1 ELSE 0 END) AS n_no_numerico, ",
        "SUM(CASE WHEN %s LIKE '%%,%%' THEN 1 ELSE 0 END) AS n_coma, ",
        "SUM(CASE WHEN regexp_matches(%s, chr(9)) THEN 1 ELSE 0 END) AS n_tab, ",
        "SUM(CASE WHEN regexp_matches(%s, '[' || chr(10) || chr(13) || ']') THEN 1 ELSE 0 END) AS n_salto, ",
        "SUM(CASE WHEN regexp_matches(%s, chr(160)) THEN 1 ELSE 0 END) AS n_nbsp, ",
        "SUM(CASE WHEN regexp_matches(%s, '[\\x00-\\x1F\\x7F]') THEN 1 ELSE 0 END) AS n_ctrl, ",
        "SUM(CASE WHEN %s < 0 THEN 1 ELSE 0 END) AS n_negativo, ",
        "SUM(CASE WHEN %s IS NOT NULL AND (%s OR %s) THEN 1 ELSE 0 END) AS n_fuera_rango, ",
        "MIN(%s) AS min_obs, MAX(%s) AS max_obs ",
        "FROM ena_raw GROUP BY ANIO HAVING COUNT(%s) > 0 ORDER BY ANIO"
      ),
      r$columna, qc, qc, vnum, qc, qc, qc, qc, qc, vnum, vnum, cond_min, cond_max, vnum, vnum, qc
    )
    out <- DBI::dbGetQuery(con, sql)
    out$nota_rango <- r$nota_rango
    out
  })
  df <- do.call(rbind, filas)

  # Ejemplos de valores no numéricos o fuera de rango en columnas con hallazgos
  ej_no_num <- lapply(unique(df$columna[df$n_no_numerico > 0]), function(col) {
    qc <- q_id(con, col)
    DBI::dbGetQuery(con, sprintf(
      "SELECT '%s' AS columna, ANIO, %s AS valor, COUNT(*) AS n FROM ena_raw WHERE %s IS NOT NULL AND %s IS NULL GROUP BY ANIO, %s ORDER BY n DESC LIMIT 30",
      col, qc, qc, sql_num(qc), qc
    ))
  })
  ej_df <- if (length(ej_no_num) > 0L) do.call(rbind, ej_no_num) else tibble::tibble()

  # Desglose especifico P1104_A solo titulares (P1102 = 1) vs no titulares, en CODIGO=1 y RESFIN=1
  p1104_tit <- DBI::dbGetQuery(con, sprintf(
    paste0(
      "SELECT ANIO, ",
      "CASE WHEN %s = 1 THEN 'titular_P1102_1' ELSE 'otro_o_null' END AS rol, ",
      "COUNT(P1104_A) AS n_no_nulos, ",
      "SUM(CASE WHEN %s < 15 THEN 1 ELSE 0 END) AS n_lt_15, ",
      "SUM(CASE WHEN %s BETWEEN 15 AND 97 THEN 1 ELSE 0 END) AS n_15_97, ",
      "SUM(CASE WHEN %s BETWEEN 98 AND 100 THEN 1 ELSE 0 END) AS n_98_100, ",
      "SUM(CASE WHEN %s > 100 THEN 1 ELSE 0 END) AS n_gt_100, ",
      "MIN(%s) AS min_edad, MAX(%s) AS max_edad ",
      "FROM ena_raw WHERE P1104_A IS NOT NULL AND %s ",
      "GROUP BY 1, 2 ORDER BY 1, 2"
    ),
    sql_int("P1102"), sql_num("P1104_A"), sql_num("P1104_A"), sql_num("P1104_A"),
    sql_num("P1104_A"), sql_num("P1104_A"), sql_num("P1104_A"), sql_f2_f3()
  ))

  list(resumen = df, ejemplos_no_numericos = ej_df, p1104_titulares = p1104_tit)
}

auditar_categoricas <- function(con) {
  validos_map <- list(
    RESFIN = c("1", "2", "3", "4", "5"),
    CODIGO = c("1", "2"),
    REGION = c("1", "2", "3"),
    CCDD = sprintf("%02d", 1:25),
    P110_1 = c("0", "1"),
    P111_1 = c("0", "1"),
    P144 = c("1", "2"),
    P204_TIPO = c("1", "2", "3"),
    P208 = c("1", "2", "3", "4"),
    P212 = as.character(1:7),
    P213 = as.character(1:8),
    P214 = c("1", "2"),
    P236 = c("1", "2"),
    P238 = c("1", "2"),
    P240 = c("1", "2"),
    P301A_3 = c("1", "2"),
    P701 = c("1", "2"),
    P704 = c("1", "2"),
    P707_1 = c("1", "2"),
    P801 = c("1", "2"),
    P901 = c("1", "2"),
    P905 = c("1", "2"),
    P1102 = c("1"),
    P1103 = c("1", "2"),
    P1105 = as.character(1:10),
    P1106 = as.character(1:7),
    P1206 = c("1", "2")
  )
  # Nota: P1105 tiene codigo 99->NA en DEC, P1106 tiene codigo 9->NA en DEC; ambos se marcaran aparte.

  filas <- lapply(names(validos_map), function(col) {
    qc <- q_id(con, col)
    df <- DBI::dbGetQuery(con, sprintf(
      paste0(
        "SELECT '%s' AS columna, ANIO, %s AS valor_raw, ",
        "COUNT(*) AS n_total, ",
        "SUM(CASE WHEN %s THEN 1 ELSE 0 END) AS n_f2_f3 ",
        "FROM ena_raw WHERE %s IS NOT NULL GROUP BY ANIO, %s ORDER BY ANIO, %s"
      ),
      col, qc, sql_f2_f3(), qc, qc, qc
    ))
    val_norm <- if (col == "CCDD") df$valor_raw else {
      num <- suppressWarnings(as.numeric(df$valor_raw))
      ifelse(!is.na(num) & num == floor(num), as.character(as.integer(num)), df$valor_raw)
    }
    df$valor_norm <- val_norm
    df$en_decisiones <- df$valor_norm %in% validos_map[[col]]
    df$codigo_na_dec <- (col == "P1105" & df$valor_norm == "99") |
      (col == "P1106" & df$valor_norm == "9")
    df$formato_exacto_ok <- df$valor_raw %in% validos_map[[col]]
    df
  })
  cat_df <- do.call(rbind, filas)

  # Chequeo condicional P212 x P213 y P204_TIPO x P214 en filas F2+F3+F4+F5
  p212_p213 <- DBI::dbGetQuery(con, sprintf(
    paste0(
      "SELECT ANIO, ",
      "CASE WHEN %s = 1 THEN 'P212_1_secano' WHEN %s BETWEEN 2 AND 7 THEN 'P212_2a7_riego' ELSE 'otro_o_null' END AS grp_p212, ",
      "CASE WHEN P213 IS NULL THEN 'NULL' WHEN %s BETWEEN 1 AND 8 THEN 'valido_1a8' ELSE 'fuera_1a8' END AS grp_p213, ",
      "COUNT(*) AS n_filas ",
      "FROM ena_raw WHERE %s AND %s AND %s GROUP BY 1, 2, 3 ORDER BY 1, 2, 3"
    ),
    sql_int("P212"), sql_int("P212"), sql_int("P213"), sql_f2_f3(), sql_f4(), sql_f5()
  ))

  p204_p214 <- DBI::dbGetQuery(con, sprintf(
    paste0(
      "SELECT ANIO, %s AS p204_tipo, ",
      "COALESCE(P214, '<NULL>') AS p214_raw, COUNT(*) AS n_filas ",
      "FROM ena_raw WHERE %s AND %s AND %s GROUP BY 1, 2, 3 ORDER BY 1, 2, 3"
    ),
    sql_int("P204_TIPO"), sql_f2_f3(), sql_f4(), sql_f5()
  ))

  # Chequeo P1103/P1105/P1106 solo con P1102 = 1 en F2+F3
  tit_cats <- do.call(rbind, lapply(c("P1103", "P1105", "P1106"), function(col) {
    qc <- q_id(con, col)
    DBI::dbGetQuery(con, sprintf(
      "SELECT '%s' AS columna, ANIO, COALESCE(%s, '<NULL>') AS valor, COUNT(*) AS n_filas FROM ena_raw WHERE %s AND %s = 1 GROUP BY 1, 2, 3 ORDER BY 1, 2, 3",
      col, qc, sql_f2_f3(), sql_int("P1102")
    ))
  }))

  list(frecuencias = cat_df, p212_p213 = p212_p213, p204_p214 = p204_p214, titular_cats = tit_cats)
}

auditar_codigos_llaves <- function(con) {
  cols <- c("CCDD", "CCPP", "CCDI", "CONGLOMERADO", "NSEGM", "NSELUA", "ID_PROD", "UA", "P204_COD", "P234_COD")
  res <- lapply(cols, function(col) {
    qc <- q_id(con, col)
    DBI::dbGetQuery(con, sprintf(
      paste0(
        "SELECT '%s' AS columna, ANIO, ",
        "COUNT(%s) AS n_no_nulos, ",
        "COUNT(DISTINCT %s) AS n_distintos, ",
        "MIN(LENGTH(%s)) AS len_min, MAX(LENGTH(%s)) AS len_max, ",
        "COUNT(DISTINCT LENGTH(%s)) AS n_longitudes, ",
        "SUM(CASE WHEN regexp_matches(%s, '^0[0-9]+$') THEN 1 ELSE 0 END) AS n_cero_izq, ",
        "SUM(CASE WHEN regexp_matches(%s, '\\s') THEN 1 ELSE 0 END) AS n_con_espacio, ",
        "SUM(CASE WHEN %s LIKE '%%.%%' THEN 1 ELSE 0 END) AS n_con_punto, ",
        "SUM(CASE WHEN regexp_matches(%s, '[^0-9]') THEN 1 ELSE 0 END) AS n_no_digito, ",
        "STRING_AGG(DISTINCT CAST(LENGTH(%s) AS VARCHAR), ',' ORDER BY CAST(LENGTH(%s) AS VARCHAR)) AS longitudes_obs ",
        "FROM ena_raw WHERE %s IS NOT NULL GROUP BY ANIO ORDER BY ANIO"
      ),
      col, qc, qc, qc, qc, qc, qc, qc, qc, qc, qc, qc, qc
    ))
  })
  df <- do.call(rbind, res)

  # Ejemplos de formatos distintos (punto, no digito, espacio, cero izq, multiples longitudes)
  ejemplos <- lapply(cols, function(col) {
    qc <- q_id(con, col)
    DBI::dbGetQuery(con, sprintf(
      paste0(
        "SELECT '%s' AS columna, ANIO, ",
        "CASE ",
        "  WHEN %s LIKE '%%.%%' THEN 'con_punto_decimal' ",
        "  WHEN regexp_matches(%s, '\\s') THEN 'con_espacio' ",
        "  WHEN regexp_matches(%s, '[^0-9]') THEN 'no_digito' ",
        "  WHEN regexp_matches(%s, '^0[0-9]+$') THEN 'cero_izq' ",
        "  ELSE 'entero_limpio' END AS patron, ",
        "LENGTH(%s) AS largo, COUNT(*) AS n_filas, ",
        "MIN(%s) AS ej_min, MAX(%s) AS ej_max ",
        "FROM ena_raw WHERE %s IS NOT NULL GROUP BY 1, 2, 3, 4 ORDER BY 1, 2, 3, 4"
      ),
      col, qc, qc, qc, qc, qc, qc, qc, qc
    ))
  })
  list(resumen = df, patrones = do.call(rbind, ejemplos))
}

# --- Ejecucion principal -----------------------------------------------------
t0 <- proc.time()[["elapsed"]]
con <- abrir_ena_raw()
on.exit(cerrar_ena_raw(con), add = TRUE)

cat("=== PUNTO 1: COLUMNAS Y COBERTURA POR ANIO ===\n")
p1_79 <- auditar_presencia_79_cols(con)
guardar_csv(p1_79$largo, "p1_79cols_resumen")
guardar_csv(p1_79$ancho, "p1_79cols_por_anio")

spec_p1 <- construir_especificacion_p1()
cols_presentes <- p1_79$largo$columna
mapeo_p1 <- do.call(rbind, lapply(seq_len(nrow(spec_p1)), function(i) {
  cs <- trimws(strsplit(spec_p1$cols_ena_raw[i], ",", fixed = TRUE)[[1]])
  do.call(rbind, lapply(cs, function(c) {
    idx <- match(c, p1_79$largo$columna)
    tibble::tibble(
      grupo = spec_p1$grupo[i],
      variable = spec_p1$variable[i],
      columna_ena_raw = c,
      existe_en_ena_raw = !is.na(idx),
      tipo_duckdb = if (!is.na(idx)) p1_79$largo$tipo_duckdb[idx] else NA_character_,
      n_no_nulos_total = if (!is.na(idx)) p1_79$largo$n_no_nulos_total[idx] else 0,
      anios_con_datos = if (!is.na(idx)) p1_79$largo$anios_con_datos[idx] else "",
      regla_anios_dec = spec_p1$regla_anios_dec[i]
    )
  }))
}))
guardar_csv(mapeo_p1, "p1_mapa_variables_columnas")
cat("Columnas de ena_raw NO cubiertas en spec_p1:",
    paste(setdiff(cols_presentes, unique(mapeo_p1$columna_ena_raw)), collapse = ", "), "\n")
cat("Columnas de spec_p1 AUSENTES en ena_raw:",
    paste(unique(mapeo_p1$columna_ena_raw[!mapeo_p1$existe_en_ena_raw]), collapse = ", "), "\n")

discs_yml <- auditar_discrepancias_yaml()
guardar_csv(discs_yml, "p1_discrepancias_variables_yml")

cat("\n=== PUNTO 2: VALORES RAROS (CONTROL, NUMERICAS, CATEGORICAS, CODIGOS) ===\n")
ctrl_all <- auditar_control_todas_varchar(con)
guardar_csv(ctrl_all, "p2_caracteres_especiales_78varchar")

res_num <- auditar_numericas(con)
guardar_csv(res_num$resumen, "p2_numericas_por_anio")
guardar_csv(res_num$ejemplos_no_numericos, "p2_numericas_ejemplos_no_num")
guardar_csv(res_num$p1104_titulares, "p2_p1104a_titulares_vs_otros")

res_cat <- auditar_categoricas(con)
guardar_csv(res_cat$frecuencias, "p2_categoricas_frecuencias")
guardar_csv(res_cat$frecuencias[!res_cat$frecuencias$en_decisiones, , drop = FALSE], "p2_categoricas_fuera_decisiones")
guardar_csv(res_cat$p212_p213, "p2_p212_x_p213_cultivos")
guardar_csv(res_cat$p204_p214, "p2_p204tipo_x_p214_cultivos")
guardar_csv(res_cat$titular_cats, "p2_titular_p1103_p1105_p1106")

res_cod <- auditar_codigos_llaves(con)
guardar_csv(res_cod$resumen, "p2_codigos_llaves_resumen")
guardar_csv(res_cod$patrones, "p2_codigos_llaves_patrones")

cat(sprintf("\nCompletado 49_diag_43a_p1_p2 en %.1f s\n", proc.time()[["elapsed"]] - t0))
