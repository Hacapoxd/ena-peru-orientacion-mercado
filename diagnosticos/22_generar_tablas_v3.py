# -*- coding: utf-8 -*-
"""
22_generar_tablas_v3.py
Genera los 4 archivos CSV oficiales del diagnostico de cuestionarios y fichas tecnicas:
  - diagnosticos/salidas/v3_00_inventario_pdfs.csv
  - diagnosticos/salidas/v3_01_preguntas_por_anio.csv
  - diagnosticos/salidas/v3_02_hipotesis.csv
  - diagnosticos/salidas/v3_03_fichas_tecnicas.csv
Solo lectura fuera de diagnosticos/.
"""
import os
import csv

OUT_DIR = os.path.join("diagnosticos", "salidas")
os.makedirs(OUT_DIR, exist_ok=True)

def write_csv(filename, fieldnames, rows):
    path = os.path.join(OUT_DIR, filename)
    with open(path, "w", newline="", encoding="utf-8-sig") as f:
        w = csv.DictWriter(f, fieldnames=fieldnames)
        w.writeheader()
        w.writerows(rows)
    print(f"OK {path} ({len(rows)} filas)")

# ==============================================================================
# 1. v3_00_inventario_pdfs.csv
# ==============================================================================
inv_fields = [
    "archivo", "ruta", "anio", "tipo", "paginas", "pags_con_texto",
    "texto_extraible_o_escaneado", "observaciones"
]
inv_rows = [
    {
        "archivo": "FICHATECNICAENA2015_12012015.pdf",
        "ruta": "data/raw/FICHATECNICAENA2015_12012015.pdf",
        "anio": "2015",
        "tipo": "ficha técnica",
        "paginas": 12,
        "pags_con_texto": 12,
        "texto_extraible_o_escaneado": "Texto extraíble (12/12 págs)",
        "observaciones": "Lima, enero de 2015. Cubre Pequeños/Medianos (<50 ha) y Estrato Especial (Empresas y grandes >=50 ha)."
    },
    {
        "archivo": "01_CUESTIONARIO_PEQUENOS_MEDIANOS_2018.pdf",
        "ruta": "data/raw/01_CUESTIONARIO_PEQUENOS_MEDIANOS_2018.pdf",
        "anio": "2018",
        "tipo": "cuestionario PN (I Prueba Piloto)",
        "paginas": 35,
        "pags_con_texto": 34,
        "texto_extraible_o_escaneado": "Texto extraíble (34/35 págs; pág. 35 contraportada sin texto)",
        "observaciones": "Portada literal: 'ENCUESTA NACIONAL AGROPECUARIA 2018 - Pequeños y Medianos Productores/as - I Prueba Piloto - DOC.01.03'. NO es el cuestionario definitivo."
    },
    {
        "archivo": "2-Cuestionario-Pequenos-y-medianos-productores.pdf",
        "ruta": "data/raw/2-Cuestionario-Pequenos-y-medianos-productores.pdf",
        "anio": "2021",
        "tipo": "cuestionario PN",
        "paginas": 22,
        "pags_con_texto": 22,
        "texto_extraible_o_escaneado": "Texto extraíble (22/22 págs)",
        "observaciones": "Portada literal: 'ENCUESTA NACIONAL AGROPECUARIA 2021 - Pequeños y Medianos Productores/as - DOC.01.03'. Cuestionario abreviado COVID-19 (sin P101, sin Cap. 900, sin P1106; añade Cap. 1200C COVID)."
    },
    {
        "archivo": "Cuestionario_pequenos_y_medianos_productores.pdf",
        "ruta": "data/raw/Cuestionario_pequenos_y_medianos_productores.pdf",
        "anio": "2022",
        "tipo": "cuestionario PN",
        "paginas": 34,
        "pags_con_texto": 33,
        "texto_extraible_o_escaneado": "Texto extraíble (33/34 págs; pág. 34 contraportada sin texto)",
        "observaciones": "Portada literal: 'ENCUESTA NACIONAL AGROPECUARIA 2022 - Pequeños y Medianos Productores/as - DOC.01.03'. Introduce Secc. 1200D Maquinaria (P1227)."
    },
    {
        "archivo": "Ficha_Tecnica.pdf",
        "ruta": "data/raw/Ficha_Tecnica.pdf",
        "anio": "2022",
        "tipo": "ficha técnica",
        "paginas": 9,
        "pags_con_texto": 9,
        "texto_extraible_o_escaneado": "Texto extraíble (9/9 págs; tabla p. 6 con celdas sombreadas verificada visualmente)",
        "observaciones": "Lima, julio de 2022. Último año con marco IV CENAGRO 2012 y umbral 'hasta 50 hectáreas'."
    },
    {
        "archivo": "01_CUESTIONARIO_ENA_2023.pdf",
        "ruta": "data/raw/01_CUESTIONARIO_ENA_2023.pdf",
        "anio": "2023",
        "tipo": "cuestionario PN",
        "paginas": 35,
        "pags_con_texto": 33,
        "texto_extraible_o_escaneado": "Texto extraíble (33/35 págs; p. 1 portada institucional, p. 2 en blanco, p. 35 contraportada)",
        "observaciones": "Carátula en p. 3: 'ENCUESTA NACIONAL AGROPECUARIA 2023 - DOC.01.03' (retira subtítulo 'Pequeños y Medianos'). Reorganiza Cap. 100A/100B y Cap. 1200A/1200B."
    },
    {
        "archivo": "02_FICHA_TECNICA_ENA_2023.pdf",
        "ruta": "data/raw/02_FICHA_TECNICA_ENA_2023.pdf",
        "anio": "2023",
        "tipo": "ficha técnica",
        "paginas": 11,
        "pags_con_texto": 9,
        "texto_extraible_o_escaneado": "Texto extraíble (9/11 págs; p. 1 portada, p. 2 en blanco, p. 11 contraportada; tabla p. 7 verificada visualmente)",
        "observaciones": "Documenta el cambio a Marco Maestro de Muestreo de Áreas MIDAGRI (9,214 segmentos) y eliminación del tope de 50 ha para personas naturales."
    },
    {
        "archivo": "01_CUESTIONARIO_ENA_2024.pdf",
        "ruta": "data/raw/01_CUESTIONARIO_ENA_2024.pdf",
        "anio": "2024",
        "tipo": "cuestionario PN",
        "paginas": 33,
        "pags_con_texto": 32,
        "texto_extraible_o_escaneado": "Texto extraíble (32/33 págs; p. 33 contraportada)",
        "observaciones": "Carátula p. 1: 'ENCUESTA NACIONAL AGROPECUARIA 2024 - DOC.01.03'. Añade 2 subcategorías de pérdida en P220 OTROS."
    },
    {
        "archivo": "03_FICHA_TECNICA_ENA_2024.pdf",
        "ruta": "data/raw/03_FICHA_TECNICA_ENA_2024.pdf",
        "anio": "2024",
        "tipo": "ficha técnica",
        "paginas": 9,
        "pags_con_texto": 9,
        "texto_extraible_o_escaneado": "Texto extraíble (9/9 págs)",
        "observaciones": "Lima, abril de 2024. Mantiene Marco de áreas MIDAGRI (9,214 segmentos / ~56,000 parcelas) y Marco de lista (~1,691 empresas)."
    },
    {
        "archivo": "01_CUESTIONARIO_ENA_2025.pdf",
        "ruta": "data/raw/01_CUESTIONARIO_ENA_2025.pdf",
        "anio": "2025",
        "tipo": "cuestionario PN",
        "paginas": 33,
        "pags_con_texto": 0,
        "texto_extraible_o_escaneado": "ESCANEADO (0/33 págs con texto extraíble; leído visualmente página por página)",
        "observaciones": "Carátula p. 1: 'ENCUESTA NACIONAL AGROPECUARIA 2025 - DOC.01.03'. Firmado digitalmente 20.03.2025. Misma estructura y paginación que 2024."
    },
    {
        "archivo": "diccionarios_2025.zip (21 PDFs internos)",
        "ruta": "data/raw/diccionarios_2025.zip",
        "anio": "2025",
        "tipo": "otro (diccionarios de datos comprimidos)",
        "paginas": "NA (archivo ZIP)",
        "pags_con_texto": "NA",
        "texto_extraible_o_escaneado": "Archivo ZIP con 21 PDFs (Diccionario_Datos_01_Cap100A.pdf ... 21_Cap1200B_ME.pdf)",
        "observaciones": "No son cuestionarios ni ficha técnica; tampoco existen PDFs de cuestionarios de grandes productores/empresas sueltos en data/raw/."
    },
]
write_csv("v3_00_inventario_pdfs.csv", inv_fields, inv_rows)

# ==============================================================================
# 2. v3_01_preguntas_por_anio.csv
# ==============================================================================
ARCH = {
    2018: "01_CUESTIONARIO_PEQUENOS_MEDIANOS_2018.pdf",
    2021: "2-Cuestionario-Pequenos-y-medianos-productores.pdf",
    2022: "Cuestionario_pequenos_y_medianos_productores.pdf",
    2023: "01_CUESTIONARIO_ENA_2023.pdf",
    2024: "01_CUESTIONARIO_ENA_2024.pdf",
    2025: "01_CUESTIONARIO_ENA_2025.pdf",
}

def row(var, anio, nro, texto, cats, periodo, unidad, filtro, nivel, pag):
    return {
        "variable": var,
        "anio": anio,
        "nro_pregunta": nro,
        "texto_literal": texto,
        "categorias": cats,
        "periodo": periodo,
        "unidad": unidad,
        "filtro": filtro,
        "nivel": nivel,
        "archivo": ARCH[anio],
        "pagina": pag,
    }

q_fields = [
    "variable", "anio", "nro_pregunta", "texto_literal", "categorias",
    "periodo", "unidad", "filtro", "nivel", "archivo", "pagina"
]
q_rows = []

# --- OBJETIVO: ORIENTACION_MERCADO (P220) ---
p220_txt = "DE LA PRODUCCIÓN DE .........., ¿CUÁNTO SE DESTINÓ PARA:"
p220_cats_18 = "7 grupos: 1) VENTA? (CANTIDAD ENT./DEC., PRECIO UNITARIO ENT./DEC., VALOR S/ Enteros); 2) CONSUMO DEL HOGAR? (CANTIDAD ENT./DEC., PRECIO UNITARIO ENT./DEC., VALOR S/ Enteros); 3) SEMILLA? (CANTIDAD); 4) TRUEQUE? (CANTIDAD); 5) ALIMENTO DE SUS ANIMALES DE CRIANZA? (CANTIDAD); 6) DERIVADOS? (CANTIDAD); 7) OTROS? con 4 subcategorías: Pago en especies?, Donaciones o regalos?, Robos?, Otro? (Especifique)."
p220_cats_21_23 = "7 grupos: 1) VENTA? (CANTIDAD ENT./DEC., PRECIO UNITARIO ENT./DEC., VALOR S/ Enteros, PRECIO POR KILOGRAMO); 2) CONSUMO DEL HOGAR? (CANTIDAD ENT./DEC., PRECIO UNITARIO ENT./DEC., VALOR S/ Enteros, PRECIO POR KILOGRAMO); 3) SEMILLA? (CANTIDAD); 4) TRUEQUE? (CANTIDAD); 5) ALIMENTO DE SUS ANIMALES DE CRIANZA? (CANTIDAD); 6) DERIVADOS? (CANTIDAD); 7) OTROS? con 4 subcategorías: Pago en especies?, Donaciones o regalos?, Robos?, Otro? (Especifique)."
p220_cats_24_25 = "7 grupos: 1) VENTA? (CANTIDAD ENT./DEC., PRECIO UNITARIO ENT./DEC., VALOR S/ ENT., PRECIO POR KILOGRAMO); 2) CONSUMO DEL HOGAR? (CANTIDAD ENT./DEC., PRECIO UNITARIO ENT./DEC., VALOR S/ ENT., PRECIO POR KILOGRAMO); 3) SEMILLA? (CANTIDAD); 4) TRUEQUE? (CANTIDAD); 5) ALIMENTO DE SUS ANIMALES DE CRIANZA? (CANTIDAD); 6) DERIVADOS? (CANTIDAD); 7) OTROS? ampliado a 6 subcategorías: Pago en especies?, Donaciones o regalos?, Robos?, Se perdió antes de la cosecha?, Se perdió o malogró durante la cosecha?, Otro? (Especifique)."
p220_pags = {2018: 5, 2021: 4, 2022: 5, 2023: 9, 2024: 7, 2025: 7}
for yr in [2018, 2021, 2022, 2023, 2024, 2025]:
    cats = p220_cats_18 if yr == 2018 else (p220_cats_21_23 if yr <= 2023 else p220_cats_24_25)
    q_rows.append(row("ORIENTACION_MERCADO (P220)", yr, "220", p220_txt, cats,
                      "Últimos 12 meses / periodo de cosecha de P206-P207",
                      "Misma unidad de medida de P219 (ENT./DEC.); Soles (S/) en Valor y Precio",
                      "Cultivos cosechados en parcela (P202=1). Si existe destino Venta -> P221-P223 (2021 solo P221-P222); si ninguna parcela tiene Venta -> P229A (ausente en 2021).",
                      "Cultivo (por parcela)", p220_pags[yr]))

# --- 1. P104_SUP_ha (P104 / P1202 / P146) ---
p104_pags = {2018: "2 (y P1202 en 31)", 2021: "2 (y P1202 en 20)", 2022: "2 (y P1202 en 30)", 2023: "4 (y P146 en 7)", 2024: "2 (y P146 en 5)", 2025: "2 (y P146 en 5)"}
for yr in [2018, 2021, 2022]:
    q_rows.append(row("P104_SUP_ha", yr, "104 (y 1202 al día de entrevista)",
                      "104. EN LOS ÚLTIMOS 12 MESES, DE ........... A ..........., ¿CUÁL FUE LA SUPERFICIE TOTAL DE TODAS LAS PARCELAS O CHACRAS QUE TRABAJÓ O CONDUJO EN ESTE DISTRITO (Incluya barbecho, descanso, montes y bosques, etc.)? [Nota: en Cap. 1200A existe 1202 con texto '...QUE TRABAJA O CONDUCE ACTUALMENTE EN ESTE DISTRITO']",
                      "Unidad de medida: 1=Hectáreas; 2=Metros cuadrados; 3=Otra unidad de medida (Especifique). Si cod. 1 o 2 -> Pase a 105; si cod. 3 -> registrar Equivalencia en hectáreas (ENT./DEC.).",
                      "Últimos 12 meses (P104); Día de la entrevista / Actualmente (P1202)",
                      "Hectáreas (1), Metros cuadrados (2) u Otra unidad (3) con Equivalencia en Hectáreas (ENT./DEC.)",
                      "Productores con parcelas (no 'Unidad Agropecuaria sin tierra' en P103). Cód. 1 o 2 en UM -> Pase a 105.",
                      "Productor (UA)", p104_pags[yr]))
for yr in [2023, 2024, 2025]:
    q_rows.append(row("P104_SUP_ha", yr, "104 (y 146 para últimos 12 meses)",
                      "104. ¿CUÁL ES LA SUPERFICIE TOTAL DE TODAS LAS PARCELAS O CHACRAS QUE TRABAJA O CONDUCE ACTUALMENTE EN ESTE DISTRITO (Incluya barbecho, descanso, montes y bosques, etc.)? [Nota: en Secc. 100B existe 146 'DE LA/S ... PARCELAS O CHACRAS QUE TRABAJÓ O CONDUJO, ¿CUÁL FUE LA SUPERFICIE TOTAL...?']",
                      "Unidad de medida: 1=Hectáreas; 2=Metros cuadrados; 3=Otra unidad de medida (Especifique). Si cod. 1 o 2 -> Pase a 105; si cod. 3 -> Equivalencia en hectáreas (ENT./DEC.).",
                      "Actualmente / Día de la entrevista (Secc. 100A); últimos 12 meses en P146 (Secc. 100B)",
                      "Hectáreas (1), Metros cuadrados (2) u Otra unidad (3) con Equivalencia en Hectáreas (ENT./DEC.)",
                      "Productores con parcelas (si 'Unidad Agropecuaria sin tierra' en P102 -> Pase a Cap. 400). Cód. 1 o 2 en UM -> Pase a 105.",
                      "Productor (UA)", p104_pags[yr]))

# --- 2. NUM_PARCELAS (P102 / P103 / P1201) ---
for yr, p100, p1200 in [(2018, 2, 31), (2021, 2, 20), (2022, 2, 30)]:
    q_rows.append(row("NUM_PARCELAS (P102/P103/P1201)", yr, "103 (últimos 12m) y 1201 (actualmente); 102=actividad",
                      "103. EN LOS ÚLTIMOS 12 MESES, DE ........... A ..........., ¿CUÁNTAS PARCELAS O CHACRAS TRABAJÓ O CONDUJO EN ESTE DISTRITO (Incluya parcelas arrendadas, propias, invadidas, etc., así actualmente no las conduzca)? || 1201. ¿ACTUALMENTE CUÁNTAS PARCELAS O CHACRAS TRABAJA O CONDUCE EN ESTE DISTRITO (Incluya parcelas arrendadas, propias, invadidas, etc.)? || [102 es actividad: 1=Agrícola, 2=Pecuaria, 3=No realizó actividad]",
                      "Numérica entera + casilla 'UNIDAD AGROPECUARIA SIN TIERRA = 1'",
                      "Últimos 12 meses (P103); Actualmente / Día de la entrevista (P1201)",
                      "Número de parcelas/chacras",
                      "Si P102=3 -> P102A/102B -> Pase a Cap. 1100; si P103='Sin tierra (1)' -> Pase a Cap. 400. En P1201='Sin tierra (1)' -> Pase a 1217.",
                      "Productor (UA)", f"{p100} (P103) y {p1200} (P1201)"))
for yr, p100, p100b, p1200 in [(2023, 4, 7, 33), (2024, 2, 5, 31), (2025, 2, 5, 31)]:
    q_rows.append(row("NUM_PARCELAS (P102/P103/P1201)", yr, "102 (total distrito), 103 (en segmento), 145 (adicionales 12m); 1201=intención siembra",
                      "102. ¿ACTUALMENTE CUÁNTAS PARCELAS O CHACRAS TRABAJA O CONDUCE EN ESTE DISTRITO (Incluya parcelas arrendadas, propias, invadidas, cedidas, etc.)? || 103. SOLO PARA USO DEL ENTREVISTADOR/A EN CAMPO: CANTIDAD DE PARCELAS O CHACRAS QUE SE ENCUENTRAN CONTENIDAS O INTERSECADAS POR EL SEGMENTO: || 1201. EN LOS PRÓXIMOS 12 MESES DE ... A ..., ¿SEMBRARÁ O INSTALARÁ CULTIVOS EN ESTA PARCELA?",
                      "102: Numérica entera + 'UNIDAD AGROPECUARIA SIN TIERRA = 1'; 103: Numérica entera (parcelas en segmento); 1201: 1=Sí, 2=No.",
                      "Actualmente / Día de la entrevista (P102 y P103); Últimos 12m adicionales en P144/P145 (Secc. 100B)",
                      "Número de parcelas/chacras",
                      "Si P102='UNIDAD AGROPECUARIA SIN TIERRA = 1' -> Pase a Cap. 400 (solo productor pecuario sin tierra).",
                      "Productor (UA)", f"{p100} (P102/P103), {p100b} (P145), {p1200} (P1201)"))

# --- 3. P111_1 (P110_1 / P111_1 / P1215A_1) ---
ten_cats = "Selección múltiple: 1=Propietario/a?; 2=Comunero/a?; 3=Arrendatario/a?; 4=Posesionario/a?; 5=Otro? (Especifique)."
for yr, p100, p1215 in [(2018, "2 (y 1215A en 31)", True), (2021, "2 (sin 1215A)", False), (2022, "2 (y 1215A en 31)", True)]:
    extra = " [También existe 1215A en Cap. 1200A al día de entrevista]" if p1215 else ""
    q_rows.append(row("P111_1 (P110_1)", yr, "110" + (" (y 1215A)" if p1215 else ""),
                      "110. DE ESTA PARCELA O CHACRA, ¿UD. ES: (Seleccione uno o más códigos)" + extra,
                      ten_cats,
                      "Últimos 12 meses (P110)" + ("; Día de la entrevista (P1215A)" if p1215 else ""),
                      "Código categórico múltiple (en microdatos variables binarias _1.._5)",
                      "Para cada parcela registrada en P105. Si seleccionó cód. 1 (Propietario) -> P111 (título de propiedad).",
                      "Parcela", p100))
for yr, p100a, p100b in [(2023, 4, 7), (2024, 2, 5), (2025, 2, 5)]:
    q_rows.append(row("P111_1 (P110_1)", yr, "111",
                      "111. DE ESTA PARCELA O CHACRA, ¿UD. ES: (Seleccione uno o más códigos)",
                      ten_cats,
                      "Actualmente / Día de la entrevista (Secc. 100A); transcrita y completada para parcelas de últimos 12m en Secc. 100B",
                      "Código categórico múltiple (en microdatos P111_1..P111_5)",
                      "Para cada parcela registrada en P105 (y P147 en Secc. 100B). Si seleccionó cód. 1 -> P112 (título de propiedad).",
                      "Parcela", f"{p100a} (Secc. 100A) y {p100b} (Secc. 100B)"))

# --- 4. P204_TIPO ---
p204_pags = {2018: 7, 2021: 3, 2022: 3, 2023: 8, 2024: 6, 2025: 6}
for yr in [2018, 2021, 2022, 2023, 2024, 2025]:
    q_rows.append(row("P204_TIPO", yr, "204",
                      "EN ESTA PARCELA, EN LOS ÚLTIMOS 12 MESES, DE ........... A ..........., ¿QUÉ CULTIVOS COSECHÓ? (Registre el nombre y el tipo de cultivo, según Tabla Nº 1)",
                      "Tipo: 1=Transitorio; 2=Permanente de cosecha estacional; 3=Permanente de cosecha continua.",
                      "Últimos 12 meses",
                      "Código de tipo (1..3) + Nombre/código de cultivo",
                      "Solo si P202 = 1 ('¿TUVO COSECHAS DE CULTIVOS EN ESTA PARCELA?'). Si P202 = 2 -> Pase a 224A.",
                      "Cultivo (por parcela)", p204_pags[yr]))

# --- 5. P208 ---
p208_pags = {2018: 3, 2021: 3, 2022: 3, 2023: 8, 2024: 6, 2025: 6}
for yr in [2018, 2021, 2022, 2023, 2024, 2025]:
    q_rows.append(row("P208", yr, "208",
                      "¿LA CONDUCCIÓN DEL CULTIVO FUE:",
                      "1=Homogéneo/un solo cultivo?; 2=Asociado?; 3=Disperso?; 4=Vergel/huerto?",
                      "Últimos 12 meses (cultivo cosechado en P204)",
                      "Código único (1..4)",
                      "Todos los cultivos cosechados en P204 (P202=1). Sin salto.",
                      "Cultivo (por parcela)", p208_pags[yr]))

# --- 6. P212 ---
for yr in [2018, 2021, 2022, 2023, 2024, 2025]:
    q_rows.append(row("P212", yr, "212",
                      "PRINCIPALMENTE, ¿DE DÓNDE PROCEDE EL AGUA PARA REGAR EL CULTIVO DE ..........?",
                      "1=Lluvia(Secano); 2=Río; 3=Manantial o puquio; 4=Pozo/agua subterránea; 5=Reservorio (represa); 6=Pequeño reservorio / embalse de regulación estacional; 7=Otro (Especifique).",
                      "Últimos 12 meses (cultivo cosechado en P204)",
                      "Código único (1..7)",
                      "Todos los cultivos cosechados en P204. SALTO LITERAL: si selecciona Cód. 1 'Lluvia(Secano)' -> 'Pase a 214' (omite P213).",
                      "Cultivo (por parcela)", p208_pags[yr]))

# --- 7. P213 ---
for yr in [2018, 2021, 2022, 2023, 2024, 2025]:
    q_rows.append(row("P213", yr, "213",
                      "¿QUÉ SISTEMA DE RIEGO UTILIZÓ?",
                      "1=Exudación; 2=Goteo; 3=Microaspersión; 4=Aspersión; 5=Multicompuertas; 6=Mangas; 7=Gravedad; 8=Otro (Especifique).",
                      "Últimos 12 meses (cultivo cosechado en P204)",
                      "Código único (1..8)",
                      "Solo si P212 != 1 (es decir, cultivos bajo riego, P212 en 2..7). Omitida obligatoriamente cuando P212 = 1 ('Pase a 214').",
                      "Cultivo (por parcela)", p208_pags[yr]))

# --- 8. P214 ---
for yr in [2018, 2021, 2022, 2023, 2024, 2025]:
    q_rows.append(row("P214", yr, "214",
                      "PARA LA SIEMBRA DE .......... UTILIZÓ SEMILLA:",
                      "1=¿Certificada?; 2=¿No certificada?",
                      "Siembra del cultivo cosechado en los últimos 12 meses",
                      "Código único (1..2)",
                      "Encabezado explícito sobre columna: 'SOLO SI ES CULTIVO TRANSITORIO (PGTA. 204, TIPO = 1)'. No se aplica a Tipo 2 ni Tipo 3.",
                      "Cultivo (por parcela)", p208_pags[yr]))

# --- 9, 10, 11. P236, P238, P240 ---
p200e_pags = {2018: 12, 2021: 7, 2022: 11, 2023: 13, 2024: 11, 2025: 11}
for yr in [2018, 2021, 2022, 2023, 2024, 2025]:
    q_rows.append(row("P236", yr, "236",
                      "EN LOS ÚLTIMOS 12 MESES, DE ...... A ......, ¿UTILIZÓ ABONO?",
                      "1=SÍ; 2=NO",
                      "Últimos 12 meses",
                      "Código binario (1..2)",
                      "Para cada cultivo ingresado en P234 (= cultivos de P204). Si Cód. 2 (NO) -> 'Pase a 238' (omite gasto P237).",
                      "Cultivo (en la UA, Secc. 200E)", p200e_pags[yr]))
    q_rows.append(row("P238", yr, "238",
                      "EN LOS ÚLTIMOS 12 MESES, DE ........... A ..........., ¿UTILIZÓ FERTILIZANTES?",
                      "1=SÍ; 2=NO",
                      "Últimos 12 meses",
                      "Código binario (1..2)",
                      "Para cada cultivo ingresado en P234. Si Cód. 2 (NO) -> 'Pase a 240' (omite gasto P239).",
                      "Cultivo (en la UA, Secc. 200E)", p200e_pags[yr]))
    q_rows.append(row("P240", yr, "240",
                      "EN LOS ÚLTIMOS 12 MESES, DE ...... A ......, ¿UTILIZÓ PLAGUICIDAS?",
                      "1=SÍ; 2=NO",
                      "Últimos 12 meses",
                      "Código binario (1..2)",
                      "Para cada cultivo ingresado en P234. Si Cód. 2 (NO) -> 'Pase a sgte. cultivo' (omite gasto P241). Si P236=2, P238=2 y P240=2 (en todos sus cultivos) -> P242.",
                      "Cultivo (en la UA, Secc. 200E)", p200e_pags[yr]))

# --- 12. P301A_3 ---
p300_pags = {2018: 13, 2021: 8, 2022: 12, 2023: 14, 2024: 12, 2025: 12}
for yr in [2018, 2021, 2022, 2023, 2024, 2025]:
    txt301 = "¿UD. APLICA LA PRÁCTICA AGRÍCOLA DE: [Ítem 3] Rotar los cultivos para proteger el suelo?" if yr == 2018 else "COMO PRODUCTOR/A INDEPENDIENTE, ¿UD. REALIZA LA PRÁCTICA AGRÍCOLA DE: [Ítem 3] Rotar los cultivos para proteger el suelo?"
    q_rows.append(row("P301A_3", yr, "301 (ítem 3)", txt301,
                      "1=SÍ; 2=NO",
                      "Día de la entrevista / práctica habitual como productor independiente",
                      "Código binario (1..2)",
                      "Encabezado Cap. 300: '(PARA LOS CULTIVOS COSECHADOS Y NO COSECHADOS)' (excluye pecuarios puros sin superficie agrícola). Si Cód. 2 (NO) -> 'Pase a sgte. práctica' (omite P302 años).",
                      "Productor (UA)", p300_pags[yr]))

# --- 13. P701 ---
p701_pags = {2018: 22, 2021: 14, 2022: 21, 2023: 24, 2024: 22, 2025: 22}
for yr in [2018, 2021, 2022, 2023, 2024, 2025]:
    q_rows.append(row("P701", yr, "701",
                      "EN LOS ÚLTIMOS 3 AÑOS, DE ........... A ..........., ¿UD. HA RECIBIDO CAPACITACIÓN? (Mínimo 4 horas):",
                      "1=Sí; 2=No",
                      "Últimos 3 años",
                      "Código binario (1..2)",
                      "Todo productor agropecuario. Si Cód. 2 (No) -> 'Pase a Secc. 700B' (omite P702-P703A).",
                      "Productor (UA)", p701_pags[yr]))

# --- 14. P704 ---
p704_pags = {2018: 23, 2021: 15, 2022: 22, 2023: 25, 2024: 23, 2025: 23}
for yr in [2018, 2021, 2022, 2023, 2024, 2025]:
    q_rows.append(row("P704", yr, "704",
                      "EN LOS ÚLTIMOS 3 AÑOS, DE ........... A ..........., ¿UD. HA RECIBIDO ASISTENCIA TÉCNICA?",
                      "1=Sí; 2=No",
                      "Últimos 3 años",
                      "Código binario (1..2)",
                      "Todo productor agropecuario. Si Cód. 2 (No) -> 'Pase a Secc. 700C' (omite P705-P706A; desde 2022 pasa antes o después de P706B/C según flujo).",
                      "Productor (UA)", p704_pags[yr]))

# --- 15. P801 ---
p801_pags = {2018: 25, 2021: 16, 2022: 24, 2023: 27, 2024: 25, 2025: 25}
for yr in [2018, 2021, 2022, 2023, 2024, 2025]:
    salto = "Si Cód. 2 (No) -> Pase a Pgta. 810" if yr == 2018 else ("Si Cód. 2 (No) -> Pase a Cap. 1000 (no existe Cap. 900)" if yr == 2021 else "Si Cód. 2 (No) -> Pase a Pgta. 809A")
    q_rows.append(row("P801", yr, "801",
                      "¿UD. PERTENECE A ALGUNA ASOCIACIÓN, COOPERATIVA Y/O COMITÉ DE PRODUCTORES/AS AGROPECUARIOS/AS?",
                      "1=Sí (¿A cuántas pertenece?); 2=No",
                      "Día de la entrevista (actualmente)",
                      "Código binario (1..2) + conteo si Sí",
                      "Encabezado Cap. 800: '(PARA TODO PRODUCTOR/A AGROPECUARIO/A)'. " + salto,
                      "Productor (UA)", p801_pags[yr]))

# --- 16. P901 & 17. P905 ---
p900_pags = {2018: 27, 2021: None, 2022: 26, 2023: 29, 2024: 27, 2025: 27}
for yr in [2018, 2021, 2022, 2023, 2024, 2025]:
    if yr == 2021:
        q_rows.append(row("P901", yr, "NO EXISTE",
                          "NO EXISTE EN EL CUESTIONARIO 2021 (Cap. 800 p. 16 salta directamente 'Pase a Cap. 1000' en p. 17)",
                          "NA", "NA", "NA", "Capítulo 900 suprimido en ENA 2021", "Productor (UA)", "16-17 (ausente)"))
        q_rows.append(row("P905", yr, "NO EXISTE",
                          "NO EXISTE EN EL CUESTIONARIO 2021 (Cap. 800 p. 16 salta directamente 'Pase a Cap. 1000' en p. 17)",
                          "NA", "NA", "NA", "Capítulo 900 suprimido en ENA 2021", "Productor (UA)", "16-17 (ausente)"))
    else:
        q_rows.append(row("P901", yr, "901",
                          "EN LOS ÚLTIMOS 12 MESES, DE ........... A ..........., ¿UD. SOLICITÓ ALGÚN CRÉDITO?",
                          "1=Sí; 2=No",
                          "Últimos 12 meses",
                          "Código binario (1..2)",
                          "Encabezado Cap. 900: '(PARA TODO PRODUCTOR/A AGROPECUARIO/A)'. Si Cód. 2 (No) -> 'Pase a 905'.",
                          "Productor (UA)", p900_pags[yr]))
        q_rows.append(row("P905", yr, "905",
                          "EN LOS ÚLTIMOS 12 MESES, DE ........... A ..........., ¿UD. HA SIDO BENEFICIARIO DE ALGÚN SEGURO AGROPECUARIO?",
                          "1=Sí; 2=No",
                          "Últimos 12 meses",
                          "Código binario (1..2)",
                          "Todo productor agropecuario. Si Cód. 2 (No) -> 'Pase a 907'.",
                          "Productor (UA)", p900_pags[yr]))

# --- 18. P1103, 19. P1104_A, 20. P1105, 21. P1106 ---
p1100_pags = {2018: 29, 2021: 18, 2022: 28, 2023: 31, 2024: 29, 2025: 29}
p1105_cats = "1=Sin nivel; 2=Inicial; 3=Primaria incompleta; 4=Primaria completa; 5=Secundaria incompleta; 6=Secundaria completa; 7=Sup. no univ. incompleta; 8=Sup. no univ. completa; 9=Sup. univ. incompleta; 10=Sup. univ. completa."
p1106_cats = "1=Quechua?; 2=Aymara?; 3=Otra lengua nativa?; 4=Castellano?; 5=Portugués?; 6=Otra lengua extranjera?; 7=ES SORDOMUDO/A O MUDO/A."
for yr in [2018, 2021, 2022, 2023, 2024, 2025]:
    pg = p1100_pags[yr]
    q_rows.append(row("P1103", yr, "1103", "SEXO", "1=H (Hombre); 2=M (Mujer)",
                      "Día de la entrevista", "Código binario (1..2)",
                      "Todos los miembros del hogar registrados en P1101 (para el titular filtrar P1102 = 1).",
                      "Miembro del hogar / Productor titular (P1102=1)", pg))
    nota_1104a = " [Nota: existe además P1104A '¿EN QUÉ DÍA, MES Y AÑO NACIÓ?' distinta de P1104_A]" if yr in (2018, 2023, 2024, 2025) else " [Sin P1104A fecha de nacimiento en este año]"
    q_rows.append(row("P1104_A", yr, "1104 (subcol. AÑO)",
                      "¿QUÉ EDAD TIENE EN AÑOS CUMPLIDOS?" + nota_1104a,
                      "Numérica entera en subcolumna AÑO (subcolumna MES 'Solo para menores de 1 año')",
                      "Día de la entrevista", "Años cumplidos (entero)",
                      "Todos los miembros del hogar (para el titular filtrar P1102 = 1).",
                      "Miembro del hogar / Productor titular (P1102=1)", pg))
    q_rows.append(row("P1105", yr, "1105",
                      "¿CUÁL ES EL NIVEL DE EDUCACIÓN ALCANZADO?",
                      p1105_cats,
                      "Día de la entrevista", "Código ordinal (1..10)",
                      "Encabezado: 'DE 3 Y MÁS AÑOS DE EDAD' (para el titular filtrar P1102 = 1).",
                      "Miembro del hogar / Productor titular (P1102=1)", pg))
    if yr == 2021:
        q_rows.append(row("P1106", yr, "NO EXISTE",
                          "NO EXISTE EN EL CUESTIONARIO 2021 (Cap. 1100 p. 18 salta de P1105 a P1107)",
                          "NA", "NA", "NA", "Pregunta suprimida en ENA 2021",
                          "Miembro del hogar / Productor titular", "18 (ausente)"))
    else:
        q_rows.append(row("P1106", yr, "1106",
                          "¿CUÁL ES EL IDIOMA O LENGUA QUE APRENDIÓ EN SU NIÑEZ:",
                          p1106_cats,
                          "Niñez (atributo fijo)", "Código nominal (1..7)",
                          "Encabezado: 'DE 3 Y MÁS AÑOS DE EDAD' (para el titular filtrar P1102 = 1).",
                          "Miembro del hogar / Productor titular (P1102=1)", pg))

# --- 22. P101 ---
p101_pags = {2018: 2, 2021: None, 2022: 2, 2023: 4, 2024: 2, 2025: 2}
for yr in [2018, 2021, 2022, 2023, 2024, 2025]:
    if yr == 2021:
        q_rows.append(row("P101", yr, "NO EXISTE",
                          "NO EXISTE EN EL CUESTIONARIO 2021 (Cap. 100 p. 2 inicia directamente en P102)",
                          "NA", "NA", "NA", "Pregunta suprimida en ENA 2021", "Productor (UA)", "2 (ausente)"))
    else:
        obs18 = " [ATENCIÓN: aparece en este PDF 'I Prueba Piloto 2018', pero está 100% ausente en los microdatos definitivos 2018]" if yr == 2018 else ""
        q_rows.append(row("P101", yr, "101",
                          "¿CUÁNTOS AÑOS SE DEDICA DE MANERA INDEPENDIENTE A LA ACTIVIDAD AGROPECUARIA? (Si es menor a un año anote 0)" + obs18,
                          "Numérica entera (0 si menor a un año)",
                          "Acumulado al día de la entrevista", "Años",
                          "Todo productor agropecuario (primera pregunta de Cap. 100).",
                          "Productor (UA)", p101_pags[yr]))

# --- 23. REGION & 24. CCDD (Carátula) ---
car_pags = {2018: 1, 2021: 1, 2022: 1, 2023: 3, 2024: 1, 2025: 1}
for yr in [2018, 2021, 2022, 2023, 2024, 2025]:
    q_rows.append(row("REGION", yr, "NO FIGURA EN CARÁTULA",
                      "NO APARECE COMO ÍTEM EN LA CARÁTULA DEL CUESTIONARIO (derivada por INEI en gabinete a partir de ubicación geográfica/ubigeo; en el cuestionario solo se menciona 'región Sierra' como filtro de P1210/P129 y P301 ítem 12B-12C).",
                      "NO VERIFICADO en cuestionario (en microdatos: 1=Costa, 2=Sierra, 3=Selva)",
                      "Invariante geográfico", "Código geográfico asignado en procesamiento",
                      "Todas las UAs", "Productor (UA)", f"{car_pags[yr]} (ausente en carátula)"))
    q_rows.append(row("CCDD", yr, "Carátula ítem 1",
                      "UBICACIÓN GEOGRÁFICA Y MUESTRAL DE LA UNIDAD AGROPECUARIA — 1. DEPARTAMENTO:",
                      "Nombre y código UBIGEO departamental (24 departamentos + Callao)",
                      "Invariante geográfico", "Código UBIGEO de 2 dígitos",
                      "Todas las UAs (sección Carátula)", "Productor (UA)", car_pags[yr]))

# --- 25. P217_SUP_ha (COMPLETO +4) ---
for yr in [2018, 2021, 2022, 2023, 2024, 2025]:
    nota_regla = "Si Pgta. 215 es 1 o Pgta. 216 es 4, registre la superficie de Pgta. 210" if yr == 2018 else "Si Pgta. 215 es 1, registre la superficie de Pgta. 210"
    q_rows.append(row("P217_SUP_ha", yr, "217",
                      "¿CUÁL FUE LA SUPERFICIE COSECHADA DE ......?",
                      "Numérica (SUPERFICIE ENT. / DEC.). En Secc. 200B recuadro cálculo campo: 'B. EQUIVALENCIA EN HECTÁREAS (Pgta. 104 Cap. 100); C. SUPERFICIE EN HECTÁREAS (Pgta. 217)'.",
                      "Últimos 12 meses (cultivo cosechado en P204)",
                      "Misma unidad de medida declarada en P104 (Cap. 100); convertida a hectáreas con equivalencia de P104",
                      f"Todos los cultivos cosechados en P204. Nota literal: '{nota_regla}'.",
                      "Cultivo (por parcela)", p208_pags[yr]))

# --- 26. PRODUCCION_KG (P219) ---
for yr in [2018, 2021, 2022, 2023, 2024, 2025]:
    extra18 = " (Mencione periodo de Pgta. 206 y Pgta. 207) [Nota: en 2018 p. 7 existe además P224 '¿CUÁNTA PRODUCCIÓN DE ..., COSECHÓ, DE ... A ...? (Considere solo lo cosechado dentro de los últimos 12 meses)']" if yr == 2018 else ""
    q_rows.append(row("PRODUCCION_KG (P219)", yr, "219",
                      "¿CUÁL FUE/SERÁ LA PRODUCCIÓN TOTAL DE .........., QUE COSECHÓ/COSECHARÁ DE ....... A ........?" + extra18,
                      "3 subcampos: 1) CANTIDAD (ENT. / DEC.); 2) UNIDAD DE MEDIDA (libre: kg, sacos, cortes, etc.); 3) ¿CUÁNTO PESA UN/A ..... EN KILOGRAMOS? (factor de conversión unitario en kg).",
                      "Periodo de cosecha P206-P207 (puede exceder fecha de entrevista si 'cosechará')",
                      "Cantidad en Unidad de Medida declarada + equivalencia unitaria en kilogramos (kg/UM)",
                      "Todos los cultivos cosechados en P204 (P202=1).",
                      "Cultivo (por parcela)", p220_pags[yr]))

# --- 27. P1001A_TOTAL ---
p1000_pags = {2018: 28, 2021: 17, 2022: 27, 2023: 30, 2024: 28, 2025: 28}
items_18_21 = "11 rubros en A. AGRÍCOLA (1001): 1=Arrendamiento de tierras; 2A=Pago a jornaleros o peones permanentes (Hombres/Mujeres); 2B=Pago a jornaleros o peones eventuales (Hombres/Mujeres); 3=Agua de riego para sus cultivos; 4=Asistencia técnica agrícola; 5=Elaboración de derivados y obtención de subproductos agrícolas (insumo, materia prima, mano de obra, etc.); 5A=Compra de equipos agrícolas; 5B=Compra de maquinaria agrícola; 6A=Alquiler y/o mantenimiento de equipos agrícolas; 6B=Compra de combustible; 6C=Otro (Alquiler de yunta, etc.). Fila resumen: TOTAL DE GASTOS EN ACTIVIDADES AGRÍCOLAS (1). [No incluye semillas/abonos/fertilizantes/plaguicidas, que van en Cap. 200E]. Columna 1001A: '¿CUÁNTOS HAN SIDO:' (conteo jornaleros)."
items_22_25 = "11 rubros en A. AGRÍCOLA (1001): 1=Arrendamiento de tierras; 2A=Pago a jornaleros o peones permanentes (mano de obra contratada, que viene trabajando en la unidad agropecuaria por un período de 6 meses o más: Hombres/Mujeres); 2B=Pago a jornaleros o peones eventuales (período menor de 6 meses: Hombres/Mujeres); 3=Agua de riego para sus cultivos; 4=Asistencia técnica agrícola; 5=Elaboración de derivados y obtención de subproductos agrícolas (insumo, materia prima, mano de obra, etc.); 5A=Compra de equipos agrícolas; 5B=Compra de maquinaria agrícola; 6A=Alquiler y/o mantenimiento de equipos agrícolas; 6B=Compra de combustible; 6C=Otro (Alquiler de yunta, etc.). Fila resumen: TOTAL DE GASTOS EN ACTIVIDADES AGRÍCOLAS (1). [No incluye semillas/abonos/fertilizantes/plaguicidas, que van en Cap. 200E]. Columna 1001A: 'EN TOTAL, ¿CUÁNTOS HAN SIDO:'."
for yr in [2018, 2021, 2022, 2023, 2024, 2025]:
    filtro_1000 = "Productores con actividad agropecuaria (desde 2023 explícito en Cap. 900: si P142 solo cód. 3 'NO REALIZÓ ACTIVIDAD' -> Pase a Cap. 1100)."
    q_rows.append(row("P1001A_TOTAL", yr, "1001 (Secc. A. Agrícola — Total 1)",
                      "1001. DURANTE LOS ÚLTIMOS 12 MESES, DE ........... A ..........., ¿CUÁNTO GASTÓ EN: [...] TOTAL DE GASTOS EN ACTIVIDADES AGRÍCOLAS (1)",
                      items_18_21 if yr <= 2021 else items_22_25,
                      "Últimos 12 meses",
                      "Soles (S/)",
                      filtro_1000,
                      "Productor (UA)", p1000_pags[yr]))

# --- 28. P707_1 ---
p707_pags = {2018: 24, 2021: 15, 2022: 23, 2023: 26, 2024: 24, 2025: 24}
for yr in [2018, 2021, 2022, 2023, 2024, 2025]:
    q_rows.append(row("P707_1", yr, "707 (ítem 1)",
                      "EN LOS ÚLTIMOS 12 MESES, DE ........... A ..........., ¿UD. UTILIZÓ INFORMACIÓN AGROPECUARIA COMO: [Ítem 1] 1. Precio de venta (chacra, mayorista, minorista)?",
                      "1=SÍ; 2=NO",
                      "Últimos 12 meses",
                      "Código binario (1..2)",
                      "Todo productor agropecuario. 'SI EN TODAS SELECCIONÓ CÓD. 2 NO, PASE A PGTA. 710' (omite P708-P709).",
                      "Productor (UA)", p707_pags[yr]))

# --- AUXILIARES: P1102, P105/P105_N, P234, CODIGO, y P1206 (para Hipótesis 8) ---
for yr in [2018, 2021, 2022, 2023, 2024, 2025]:
    # P1102
    q_rows.append(row("AUX: P1102 (parentesco titular)", yr, "1102",
                      "¿CUÁL ES LA RELACIÓN DE PARENTESCO CON EL PRODUCTOR/A AGROPECUARIO/A?",
                      "1=Productor/a; 2=Esposo/a; 3=Hijo/a; 4=Yerno/Nuera; 5=Nieto/a; 6=Padres/Suegros/as; 7=Hermano/a; 8=Otros parientes; 9=Otros No parientes.",
                      "Día de la entrevista", "Código nominal (1..9)",
                      "Todos los miembros del hogar en Cap. 1100. Fila 1 corresponde al Productor/a (cód. 1).",
                      "Miembro del hogar", p1100_pags[yr]))
    # Llave de parcela P105 / P105_N
    pg_p105 = 2 if yr in (2018, 2021, 2022) else (4 if yr == 2023 else 2)
    txt_p105 = ("105. ¿CUÁL ES LA SUPERFICIE TOTAL DE CADA UNA DE LAS PARCELAS O CHACRAS QUE TRABAJÓ O CONDUJO EN LOS ÚLTIMOS 12 MESES...? [Columna izquierda: PARCELA N° 1, 2, 3...; referenciada en Cap. 200A como 'PARCELA N° 1' y '201. SUPERFICIE DE LA PARCELA (SE MUESTRA PGTA. 105 CAP. 100)']"
                if yr <= 2022 else
                "105. ¿CUÁL ES LA SUPERFICIE TOTAL DE CADA UNA DE LAS PARCELAS O CHACRAS QUE TRABAJA O CONDUCE...? [Columna izquierda: PARCELA N° 1, 2, 3...; en Secc. 100B se transcribe a P147 con el mismo PARCELA N°, referenciada en Cap. 200A como 'PARCELA N° 1_NOMBRE' y '201. SUPERFICIE DE LA PARCELA (SE MUESTRA PGTA. 147 CAP. 100 SECC. 100B)']")
    q_rows.append(row("AUX: P105 / P105_N (llave parcela)", yr, "105 (y 147 en 2023-25)", txt_p105,
                      "Número correlativo de parcela (PARCELA N° = 1, 2, 3...) + superficie ENT./DEC.",
                      "Últimos 12 meses (2018-2022); Día de la entrevista en 105 / Últimos 12m en 147 (2023-2025)",
                      "Número correlativo entero de parcela",
                      "Todas las parcelas conducidas en el distrito.",
                      "Parcela", f"{pg_p105} y Cap. 200A p. {p208_pags[yr]}"))
    # P234
    q_rows.append(row("AUX: P234 (cultivos Cap. 200E)", yr, "234",
                      "NOMBRE Y TIPO DEL CULTIVO COSECHADO EN LOS ÚLTIMOS 12 MESES EN LA UNIDAD AGROPECUARIA [Nota: EN PGTA. 234 SE MOSTRARÁ EL NOMBRE DE CADA CULTIVO INGRESADO EN LA PGTA. 204 DE LA SECC. 200A]",
                      "Nombre/código del cultivo + Tipo: 1=Transitorio; 2=Permanente de cosecha estacional; 3=Permanente de cosecha continua.",
                      "Últimos 12 meses", "Código de cultivo (llave contra P204_COD) + Tipo (1..3)",
                      "Precargado automáticamente desde los cultivos cosechados en P204 (Secc. 200A).",
                      "Cultivo (en la UA, Secc. 200E)", p200e_pags[yr]))
    # CODIGO
    subtit = "Portada explícita: 'Pequeños y Medianos Productores/as — DOC.01.03'" if yr <= 2022 else "Portada: 'ENCUESTA NACIONAL AGROPECUARIA [AÑO] — DOC.01.03' (retira subtítulo Pequeños y Medianos; en Carátula Códigos de Resultado: cód. 8 = Empresa Agropecuaria se excluye del marco de áreas)"
    q_rows.append(row("AUX: CODIGO (tipo productor)", yr, "NO FIGURA COMO PREGUNTA (Tipo de instrumento DOC.01.03)",
                      f"No es una pregunta del cuestionario; queda definido por el tipo de formulario aplicado. {subtit}.",
                      "En microdatos: 1=Persona Natural (DOC.01.03); 2=Empresa/Grande (cuestionario web aparte).",
                      "Invariante de muestreo", "Identificador de cuestionario/estrato",
                      "Todas las UAs entrevistadas con DOC.01.03", "Productor (UA)", car_pags[yr]))
    # P1206 (Maquinaria — para Hipótesis 8)
    if yr in (2018, 2021):
        pg12 = 31 if yr == 2018 else 20
        q_rows.append(row("EXTRA (Hip. 8): P1206 (maquinaria)", yr, "1206 = Superficie sembrada (NO maquinaria)",
                          "1206. ¿CUÁL ES LA SUPERFICIE SEMBRADA DE ......? [NO existe sección ni pregunta de maquinaria y equipo en este cuestionario]",
                          "Superficie ENT./DEC. (Usos de la tierra). Maquinaria: AUSENTE.",
                          "Día de la entrevista (actualmente)", "Superficie en unidad de P1202",
                          "Si P1204 = 1 (tiene cultivos instalados actualmente).",
                          "Cultivo instalado (Cap. 1200A)", pg12))
    elif yr == 2022:
        q_rows.append(row("EXTRA (Hip. 8): P1206 (maquinaria)", yr, "1227 (Secc. 1200D); 1206 aún es Sup. sembrada",
                          "1227. EN LOS ÚLTIMOS 12 MESES DE ...... A ......, ¿UD. HA UTILIZADO MAQUINARIA Y/O EQUIPO PARA EL DESARROLLO DE SU ACTIVIDAD AGRÍCOLA Y/O PECUARIA? [Nota: en p. 30, P1206 todavía es '¿CUÁL ES LA SUPERFICIE SEMBRADA DE ...?']",
                          "1=Sí; 2=No (seguida de P1228 tipo Maquinaria=1/Equipo=2 y P1229 propiedad).",
                          "Últimos 12 meses", "Código binario (1..2)",
                          "Todo productor agropecuario. Si Cód. 2 (No) -> Ingrese al módulo de cobertura.",
                          "Productor (UA)", "32 (P1227) y 30 (P1206)"))
    else:
        pg12 = 33 if yr == 2023 else 31
        q_rows.append(row("EXTRA (Hip. 8): P1206 (maquinaria)", yr, "1206 (Secc. 1200B)",
                          "1206. EN LOS ÚLTIMOS 12 MESES DE ...... A ......, ¿UD. HA UTILIZADO MAQUINARIA Y/O EQUIPO PARA DESARROLLAR SU ACTIVIDAD AGROPECUARIA?",
                          "1=Sí; 2=No (seguida de P1207 tipo Maquinaria=1/Equipo=2 y P1208 propiedad).",
                          "Últimos 12 meses", "Código binario (1..2)",
                          "Todo productor agropecuario. Si Cód. 2 (No) -> 'Pase al Módulo de Cobertura'.",
                          "Productor (UA)", pg12))

write_csv("v3_01_preguntas_por_anio.csv", q_fields, q_rows)

# ==============================================================================
# 3. v3_02_hipotesis.csv (12 hipótesis)
# ==============================================================================
h_fields = ["nro", "hipotesis", "veredicto", "evidencia_literal", "archivo", "pagina"]
h_rows = [
    {
        "nro": 1,
        "hipotesis": "P208 es 'conducción del cultivo' (homogéneo/asociado/disperso/vergel) y NO riego, en TODOS los años.",
        "veredicto": "CONFIRMADA (en los 6 años con cuestionario PN: 2018, 2021-2025; 2014-2017 y 2019 NO VERIFICADO por ausencia de PDF)",
        "evidencia_literal": "Texto idéntico en los 6 años disponibles: \"208. ¿LA CONDUCCIÓN DEL CULTIVO FUE: Homogéneo/un solo cultivo? ... 1; Asociado? ... 2; Disperso? ... 3; Vergel/huerto? ... 4\". No hace referencia alguna a riego.",
        "archivo": "01_CUESTIONARIO_PEQUENOS_MEDIANOS_2018.pdf; 2-Cuestionario-Pequenos-y-medianos-productores.pdf (2021); Cuestionario_pequenos_y_medianos_productores.pdf (2022); 01_CUESTIONARIO_ENA_2023.pdf; 01_CUESTIONARIO_ENA_2024.pdf; 01_CUESTIONARIO_ENA_2025.pdf",
        "pagina": "2018: p.3; 2021: p.3; 2022: p.3; 2023: p.8; 2024: p.6; 2025: p.6"
    },
    {
        "nro": 2,
        "hipotesis": "P212 = 1 es 'lluvia/secano' con salto que omite P213, en todos los años.",
        "veredicto": "CONFIRMADA (en los 6 años disponibles: 2018, 2021-2025; verificado visualmente el recuadro y flecha de salto)",
        "evidencia_literal": "En los 6 cuestionarios: \"212. PRINCIPALMENTE, ¿DE DÓNDE PROCEDE EL AGUA PARA REGAR EL CULTIVO DE ..........? Lluvia(Secano) ... 1\" con recuadro punteado y flecha directa a \"Pase a 214\", omitiendo \"213. ¿QUÉ SISTEMA DE RIEGO UTILIZÓ?\".",
        "archivo": "Todos los cuestionarios PN 2018, 2021, 2022, 2023, 2024, 2025",
        "pagina": "2018: p.3; 2021: p.3; 2022: p.3; 2023: p.8; 2024: p.6; 2025: p.6"
    },
    {
        "nro": 3,
        "hipotesis": "P214 solo se pregunta a cultivos transitorios, en todos los años.",
        "veredicto": "CONFIRMADA (en los 6 años disponibles: 2018, 2021-2025)",
        "evidencia_literal": "Encabezado literal idéntico sobre la columna de P214 en los 6 cuestionarios: \"SOLO SI ES CULTIVO TRANSITORIO (PGTA. 204, TIPO = 1)\" -> \"214. PARA LA SIEMBRA DE .......... UTILIZÓ SEMILLA: ¿Certificada? ... 1; ¿No certificada? ... 2\".",
        "archivo": "Todos los cuestionarios PN 2018, 2021, 2022, 2023, 2024, 2025",
        "pagina": "2018: p.3; 2021: p.3; 2022: p.3; 2023: p.8; 2024: p.6; 2025: p.6"
    },
    {
        "nro": 4,
        "hipotesis": "P103 cambió de significado en 2023 (de 'parcelas que trabaja' a 'parcelas en el segmento') y el total pasó a P102; en 2018 era P1201.",
        "veredicto": "PARCIAL (CONFIRMADA 2023-2025 vs 2021-2022; en 2018 NO VERIFICADO para el cuestionario definitivo porque el PDF disponible es 'I Prueba Piloto', donde aún figuran tanto P103 como P1201)",
        "evidencia_literal": "2021-2022: \"103. EN LOS ÚLTIMOS 12 MESES ... ¿CUÁNTAS PARCELAS O CHACRAS TRABAJÓ O CONDUJO EN ESTE DISTRITO...?\" (p.2). 2023-2025: \"103. SOLO PARA USO DEL ENTREVISTADOR/A EN CAMPO: CANTIDAD DE PARCELAS O CHACRAS QUE SE ENCUENTRAN CONTENIDAS O INTERSECADAS POR EL SEGMENTO:\" y \"102. ¿ACTUALMENTE CUÁNTAS PARCELAS O CHACRAS TRABAJA O CONDUCE EN ESTE DISTRITO...?\" (2023 p.4; 2024-25 p.2). En 2018 ('I Prueba Piloto'): figuran AMBAS, \"103. EN LOS ÚLTIMOS 12 MESES...\" (p.2) y \"1201. ¿ACTUALMENTE CUÁNTAS PARCELAS O CHACRAS TRABAJA O CONDUCE EN ESTE DISTRITO...?\" (p.31).",
        "archivo": "01_CUESTIONARIO_PEQUENOS_MEDIANOS_2018.pdf; 2-Cuestionario-... (2021); Cuestionario_... (2022); 01_CUESTIONARIO_ENA_2023.pdf; 2024; 2025",
        "pagina": "2018: p.2 y p.31; 2021: p.2 y p.20; 2022: p.2 y p.30; 2023: p.4; 2024: p.2; 2025: p.2"
    },
    {
        "nro": 5,
        "hipotesis": "P104 cambió el periodo de 'últimos 12 meses' a 'actualmente' (¿en qué año exacto?).",
        "veredicto": "CONFIRMADA — el cambio ocurre exactamente en 2023",
        "evidencia_literal": "2018, 2021 y 2022: \"104. EN LOS ÚLTIMOS 12 MESES, DE ........... A ..........., ¿CUÁL FUE LA SUPERFICIE TOTAL DE TODAS LAS PARCELAS O CHACRAS QUE TRABAJÓ O CONDUJO EN ESTE DISTRITO...?\" (p.2). Desde 2023 (y en 2024-2025): \"104. ¿CUÁL ES LA SUPERFICIE TOTAL DE TODAS LAS PARCELAS O CHACRAS QUE TRABAJA O CONDUCE ACTUALMENTE EN ESTE DISTRITO...?\" (Secc. 100A Al día de la entrevista; pasando la superficie de los últimos 12 meses a P146 en Secc. 100B).",
        "archivo": "Cuestionario_pequenos_y_medianos_productores.pdf (2022); 01_CUESTIONARIO_ENA_2023.pdf; 01_CUESTIONARIO_ENA_2024.pdf; 01_CUESTIONARIO_ENA_2025.pdf",
        "pagina": "2018/2021/2022: p.2; 2023: p.4 (y P146 p.7); 2024/2025: p.2 (y P146 p.5)"
    },
    {
        "nro": 6,
        "hipotesis": "La nota '(Mínimo 4 horas)' estaba en P704 y pasó a P701 (¿en qué año?).",
        "veredicto": "REFUTADA (en todos los cuestionarios disponibles 2018 y 2021-2025; 2014-2017 y 2019 NO VERIFICADO sin PDF)",
        "evidencia_literal": "En TODOS los 6 cuestionarios oficiales disponibles (2018, 2021, 2022, 2023, 2024 y 2025), la nota \"(Mínimo 4 horas)\" aparece SIEMPRE en P701 y NUNCA en P704: \"701. EN LOS ÚLTIMOS 3 AÑOS, DE ... A ..., ¿UD. HA RECIBIDO CAPACITACIÓN? (Mínimo 4 horas):\" frente a \"704. EN LOS ÚLTIMOS 3 AÑOS, DE ... A ..., ¿UD. HA RECIBIDO ASISTENCIA TÉCNICA?\" (sin nota de horas).",
        "archivo": "Todos los cuestionarios PN 2018, 2021, 2022, 2023, 2024, 2025",
        "pagina": "P701: 2018 p.22, 2021 p.14, 2022 p.21, 2023 p.24, 2024 p.22, 2025 p.22 | P704: 2018 p.23, 2021 p.15, 2022 p.22, 2023 p.25, 2024 p.23, 2025 p.23"
    },
    {
        "nro": 7,
        "hipotesis": "Cap. 900 (P901, P905), P1106 y P101 no aparecen en el cuestionario 2021; P101 no aparece en 2018.",
        "veredicto": "PARCIAL (CONFIRMADA al 100% para 2021; REFUTADA en el PDF 2018 disponible porque es 'I Prueba Piloto' y sí incluye P101 en p. 2 — definitivo 2018 NO VERIFICADO)",
        "evidencia_literal": "En 2021 (22 págs): Cap. 100 p.2 comienza directamente en \"102. EN LOS ÚLTIMOS 12 MESES...\" (no existe P101); Cap. 800 p.16 salta directamente \"Pase a Cap. 1000\" en p.17 (no existe Cap. 900 ni P901/P905); Cap. 1100 p.18 pasa de \"1105\" a \"1107\" (no existe P1106). En 2018 ('I Prueba Piloto', p.2): SÍ figura \"101. ¿CUÁNTOS AÑOS SE DEDICA DE MANERA INDEPENDIENTE A LA ACTIVIDAD AGROPECUARIA? (Si es menor a un año anote 0)\" (pese a faltar en microdatos 2018).",
        "archivo": "2-Cuestionario-Pequenos-y-medianos-productores.pdf (2021); 01_CUESTIONARIO_PEQUENOS_MEDIANOS_2018.pdf",
        "pagina": "2021: p.2, p.16-17, p.18; 2018: p.2"
    },
    {
        "nro": 8,
        "hipotesis": "P1206 (maquinaria) solo existe desde 2023.",
        "veredicto": "PARCIAL (El código P1206 referido a maquinaria sí existe solo desde 2023, PERO la pregunta de maquinaria ya existía en 2022 bajo el número P1227)",
        "evidencia_literal": "2018 (p.31) y 2021 (p.20): no existe sección de maquinaria; P1206 es \"¿CUÁL ES LA SUPERFICIE SEMBRADA DE ...?\". 2022 (p.32, Secc. 1200D): YA EXISTE la pregunta de maquinaria numerada como \"1227. EN LOS ÚLTIMOS 12 MESES DE ... A ..., ¿UD. HA UTILIZADO MAQUINARIA Y/O EQUIPO PARA EL DESARROLLO DE SU ACTIVIDAD AGRÍCOLA Y/O PECUARIA?\" (mientras P1206 p.30 seguía siendo superficie sembrada). Desde 2023 (p.33; 2024-25 p.31, Secc. 1200B): renumerada a \"1206. EN LOS ÚLTIMOS 12 MESES DE ... A ..., ¿UD. HA UTILIZADO MAQUINARIA Y/O EQUIPO PARA DESARROLLAR SU ACTIVIDAD AGROPECUARIA?\".",
        "archivo": "01_CUESTIONARIO_PEQUENOS_MEDIANOS_2018.pdf; 2021; Cuestionario_pequenos_y_medianos_productores.pdf (2022); 01_CUESTIONARIO_ENA_2023.pdf; 2024; 2025",
        "pagina": "2018: p.31; 2021: p.20; 2022: p.30 y p.32; 2023: p.33; 2024: p.31; 2025: p.31"
    },
    {
        "nro": 9,
        "hipotesis": "P219 dice 'cosechó/cosechará' (¿en qué años?) y existe alguna forma de distinguir cosecha real de estimada.",
        "veredicto": "PARCIAL (CONFIRMADO 'cosechó/cosechará' en los 6 años 2018 y 2021-2025; distinción directa solo existía en 2018 vía P224 y P216=3; desde 2021 solo aproximable indirectamente vía fecha final P207 vs fecha de entrevista)",
        "evidencia_literal": "En los 6 años disponibles: \"219. ¿CUÁL FUE/SERÁ LA PRODUCCIÓN TOTAL DE .........., QUE COSECHÓ/COSECHARÁ DE ....... A ........?\" sin flag binario propio. En 2018 existían dos controles explícitos: \"224. ¿CUÁNTA PRODUCCIÓN DE .........., COSECHÓ, DE ........ A ........? (Considere solo lo cosechado dentro de los últimos 12 meses)\" (p.7) y \"216. NO COSECHÓ TODA LA SUPERFICIE QUE SEMBRÓ PORQUE: ¿Aún le falta superficie por cosechar? ... 3\" (p.3). Desde 2021 se eliminaron P224 y P216; solo subsiste \"207. ¿CUÁNDO FUE O SERÁ LA FECHA FINAL DE COSECHA DE ..........?\" (Mes/Año) contrastable con la fecha de entrevista de Carátula.",
        "archivo": "Todos los cuestionarios PN 2018, 2021, 2022, 2023, 2024, 2025",
        "pagina": "P219: 2018 p.5, 2021 p.4, 2022 p.5, 2023 p.9, 2024 p.7, 2025 p.7 | P224/P216: 2018 p.7 y p.3 | P207: 2018 p.7, 2021-22 p.3, 2023 p.8, 2024-25 p.6"
    },
    {
        "nro": 10,
        "hipotesis": "Las categorías de P220 (destinos) cambian entre años: cuáles y cuándo.",
        "veredicto": "CONFIRMADA — los 7 destinos principales no cambian, pero las subcategorías de OTROS cambian en 2024 (+2 pérdidas) y PRECIO POR KILOGRAMO se añade en 2021",
        "evidencia_literal": "En los 6 años (2018, 2021-2025) los 7 grupos principales son idénticos: \"VENTA? | CONSUMO DEL HOGAR? | SEMILLA? | TRUEQUE? | ALIMENTO DE SUS ANIMALES DE CRIANZA? | DERIVADOS? | OTROS?\". Cambios exactos: (1) En 2021 (p.4) se añade la subcolumna \"PRECIO POR KILOGRAMO\" bajo VENTA y CONSUMO DEL HOGAR (ausente en 2018 p.5). (2) En 2024 (p.7, mantenida en 2025 p.7), \"OTROS?\" pasa de 4 subcategorías (\"Pago en especies? | Donaciones o regalos? | Robos? | Otro?\") a 6 subcategorías al añadir \"Se perdió antes de la cosecha?\" y \"Se perdió o malogró durante la cosecha?\".",
        "archivo": "Todos los cuestionarios PN 2018, 2021, 2022, 2023, 2024, 2025",
        "pagina": "2018: p.5; 2021: p.4; 2022: p.5; 2023: p.9; 2024: p.7; 2025: p.7"
    },
    {
        "nro": 11,
        "hipotesis": "Las categorías de P1105 (educación) y P1106 (lengua) son iguales en todos los años.",
        "veredicto": "PARCIAL (CONFIRMADA identidad exacta de códigos 1..10 en P1105 y 1..7 en P1106 en todos los años donde existen, con la salvedad de que P1106 fue suprimida en 2021; 2014-2017 y 2019 NO VERIFICADO sin PDF)",
        "evidencia_literal": "P1105 idéntica en los 6 años (2018, 2021-2025): \"1=Sin nivel, 2=Inicial, 3=Primaria incompleta, 4=Primaria completa, 5=Secundaria incompleta, 6=Secundaria completa, 7=Sup. no univ. incompleta, 8=Sup. no univ. completa, 9=Sup. univ. incompleta, 10=Sup. univ. completa\". P1106 idéntica en los 5 años donde aparece (2018, 2022-2025): \"1=Quechua?, 2=Aymara?, 3=Otra lengua nativa?, 4=Castellano?, 5=Portugués?, 6=Otra lengua extranjera?, 7=ES SORDOMUDO/A O MUDO/A\"; AUSENTE en 2021 (p.18).",
        "archivo": "Todos los cuestionarios PN 2018, 2021, 2022, 2023, 2024, 2025",
        "pagina": "2018: p.29; 2021: p.18; 2022: p.28; 2023: p.31; 2024: p.29; 2025: p.29"
    },
    {
        "nro": 12,
        "hipotesis": "P236/P238/P240 se preguntan por cultivo (no por productor) en todos los años.",
        "veredicto": "CONFIRMADA (en los 6 años disponibles: 2018, 2021-2025)",
        "evidencia_literal": "En los 6 cuestionarios, Secc. 200E incluye la instrucción literal: \"EN PGTA. 234 SE MOSTRARÁ EL NOMBRE DE CADA CULTIVO INGRESADO EN LA PGTA. 204 DE LA SECC. 200A\", con filas numeradas 1..7 por cultivo para \"236. ... ¿UTILIZÓ ABONO?\", \"238. ... ¿UTILIZÓ FERTILIZANTES?\" y \"240. ... ¿UTILIZÓ PLAGUICIDAS?\" (con salto en P240=2 a \"Pase a sgte. cultivo\").",
        "archivo": "Todos los cuestionarios PN 2018, 2021, 2022, 2023, 2024, 2025",
        "pagina": "2018: p.12; 2021: p.7; 2022: p.11; 2023: p.13; 2024: p.11; 2025: p.11"
    },
]
write_csv("v3_02_hipotesis.csv", h_fields, h_rows)

# ==============================================================================
# 4. v3_03_fichas_tecnicas.csv (2015, 2022, 2023, 2024)
# ==============================================================================
f_fields = [
    "anio", "archivo", "marco_muestral", "upm", "estratificacion",
    "def_pequeno_mediano_grande_y_cuestionario", "tamano_muestra",
    "factor_expansion", "cobertura_geografica", "meses_ejecucion",
    "periodos_referencia", "niveles_inferencia", "paginas_citadas"
]
f_rows = [
    {
        "anio": 2015,
        "archivo": "FICHATECNICAENA2015_12012015.pdf",
        "marco_muestral": "\"El marco muestral básico para la selección de la muestra de la encuesta está constituido por la información estadística del marco maestro de unidades agropecuarias con información del IV Censo Nacional Agropecuario 2012 (IV CENAGRO 2012).\" (p. 8)",
        "upm": "NO VERIFICADO en ficha técnica (no especifica explícitamente conglomerado/UPM; en cuestionarios 2018-2022 figura 'CONGLOMERADO N°' y 'SEA N°').",
        "estratificacion": "Solo define nominalmente dos estratos/encuestas: Pequeños/Medianos (<50 ha) y 'Estrato Especial (Empresas y grandes productores)'. No detalla fórmula ni subestratos geográficos (NO VERIFICADO en ficha).",
        "def_pequeno_mediano_grande_y_cuestionario": "Pequeños y medianos: \"Comprende las unidades agropecuarias del país con menos de 50 ha de superficie agrícola cultivada y los productores/as (medianos y pequeños) que las conducen\" (p. 8; p. 6: \"con menos de 50,0 hectáreas de superficie agrícola (Personas Naturales)\"). Estrato Especial (otra encuesta): \"empresas agrícolas, empresas agropecuarias (Granjas Avícolas y Granjas porcinas, granjas de cuyes, centros de engorde y establos) y excepcionalmente las personas naturales con superficie agrícola cultivada de 50,0 hectáreas a más\" (p. 8). Excluye comunidades campesinas y nativas (p. 8).",
        "tamano_muestra": "\"30 577 unidades agropecuarias\": Medianos y Pequeños = \"29 218 unidades agropecuarias\"; Estrato Especial = \"1 359 unidades agropecuarias\"; adicionalmente censo de Personas Naturales del Estrato Especial = \"2 020 unidades agropecuarias\" (pp. 8-9).",
        "factor_expansion": "NO VERIFICADO en la Ficha Técnica 2015 (el documento no incluye sección de cálculo ni calibración del factor de expansión).",
        "cobertura_geografica": "\"a nivel nacional en los 24 departamentos del país.\" (p. 4)",
        "meses_ejecucion": "\"mayo a octubre de 2015\" — Sierra: \"Del 24 de Mayo al 15 de Setiembre de 2015\"; Costa y Selva: \"Del 01 de Agosto al 31 de Octubre de 2015\" (p. 4).",
        "periodos_referencia": "Cap. 100: Día de entrevista y Últimos 12m; Cultivos (sup./caract./costos): Últimos 12m (Prod. y destino: Día entrevista y Últimos 12m); BPA/BPP/Inocuidad/Cap.1100/Usos tierra: Día entrevista; Capacitación y Asist. técnica: Últimos 3 años; Info agraria/Serv. financieros/Costos: Últimos 12m; Asociatividad: Día entrevista y Últimos 12m (pp. 7-8).",
        "niveles_inferencia": "Nacional y Departamental (p. 9).",
        "paginas_citadas": "pp. 3, 4, 6, 7, 8, 9"
    },
    {
        "anio": 2022,
        "archivo": "Ficha_Tecnica.pdf",
        "marco_muestral": "\"El marco muestral básico para la selección de la muestra de la encuesta está constituido por la información estadística del marco maestro de unidades agropecuarias con información del IV Censo Nacional Agropecuario 2012 (IV CENAGRO 2012).\" (p. 7). En Estrategias (pp. 2-3) anuncia piloto en Sierra y Selva con el 'Marco Maestro de Muestreo de Áreas proporcionado por el MIDAGRI'.",
        "upm": "NO VERIFICADO en ficha técnica (en cuestionario 2022 p. 1 figura '4. CONGLOMERADO N°' y '5. SEA N°').",
        "estratificacion": "Divide en Pequeñas y Medianas UAs vs 'Estrato Especial' (Grandes UAs). No detalla estratos muestrales internos (NO VERIFICADO en ficha).",
        "def_pequeno_mediano_grande_y_cuestionario": "Pequeños y medianos (Doc.01.03 Tablet): \"Comprende las unidades agropecuarias del país hasta 50 hectáreas de superficie agrícola cultivada y los productores/as (medianos y pequeños) que las conducen\" (p. 7). Grandes / Estrato Especial (Doc.01.03 B cuestionario web aparte, p. 5): \"Empresas agrícolas; Empresas pecuarias (...); Personas naturales con más de 50,0 hectáreas de superficie agrícola cultivada\" (p. 7). Excluye comunidades campesinas y nativas (p. 7).",
        "tamano_muestra": "\"32 992 unidades agropecuarias\": Medianos y Pequeños = \"31 440 unidades agropecuarias\"; Grandes/Empresas = \"1 552 unidades agropecuarias\" (p. 7).",
        "factor_expansion": "NO VERIFICADO en la Ficha Técnica 2022 (no describe cálculo ni calibración del factor de expansión).",
        "cobertura_geografica": "\"a nivel nacional en los 24 departamentos del país y la Provincia Constitucional del Callao.\" (p. 3)",
        "meses_ejecucion": "\"en los meses de agosto a diciembre de 2022.\" (p. 3)",
        "periodos_referencia": "Verificado visualmente en tabla p. 6: Cap.100: Día entrevista + Últimos 12m; Cultivos (sup./deriv./subprod./costos): Últimos 12m (Prod. y destino: Día entrevista + Últimos 12m); BPA/BPP/Inocuidad/Cap.1100/Usos tierra/Existencia ganado: Día entrevista; Capacitación y Asist. técnica: Últimos 3 años; Acceso info/Asociatividad: Día entrevista + Últimos 12m; Serv. financieros/Costos/Maquinaria y Equipo: Últimos 12m.",
        "niveles_inferencia": "Pequeñas y Medianas: Nacional, Nacional por región natural y Departamental. Grandes: solo Nacional (p. 7).",
        "paginas_citadas": "pp. 2, 3, 5, 6, 7"
    },
    {
        "anio": 2023,
        "archivo": "02_FICHA_TECNICA_ENA_2023.pdf",
        "marco_muestral": "CAMBIO RADICAL: \"El marco maestro de muestreo, para la selección de la muestra, fue proporcionado por el Ministerio de Desarrollo Agrario y Riego, durante el mes de marzo de 2023\" (p. 8) — 'Marco de áreas' para productores agropecuarios (personas naturales) y 'Marco de lista' para empresas agropecuarias (pp. 6-8), usando georreferenciación del Padrón de Productores Agrarios MIDAGRI y listado IV CENAGRO (p. 4).",
        "upm": "Segmento geográfico del Marco de áreas (\"visitará las unidades agropecuarias de los segmentos seleccionados\", p. 6; \"9 214 segmentos\", p. 8).",
        "estratificacion": "Separa dos marcos: Marco de áreas (Productores agropecuarios persona natural) y Marco de lista (Empresas agropecuarias). No detalla estratificación interna de segmentos (NO VERIFICADO en ficha).",
        "def_pequeno_mediano_grande_y_cuestionario": "ELIMINA EL UMBRAL DE 50 HA Y LA CATEGORÍA 'PEQUEÑOS Y MEDIANOS': Productores agropecuarios ENA (Marco de áreas, Tablet): \"Comprende las unidades agropecuarias del país conducidas por personas naturales con superficie agrícola y a los productores que las conducen\" (pp. 7-8). Empresas Agropecuarias (Marco de lista, cuestionario web): únicamente \"Empresas agrícolas\" y \"Empresas pecuarias (Granjas avícolas y granjas porcinas, granjas de cuyes, centros de engorde y establos)\" — desaparecen las personas naturales >50 ha del cuestionario de empresas (pp. 7-8). Sigue excluyendo comunidades campesinas y nativas (p. 8).",
        "tamano_muestra": "Productores (persona natural, Marco de áreas): \"9 214 segmentos, en los cuales se tiene aproximadamente 56 000 parcelas que son conducidas por las unidades agropecuarias\"; Empresas agropecuarias: \"aproximadamente 1 691 unidades agropecuarias\" (p. 8).",
        "factor_expansion": "NO VERIFICADO en la Ficha Técnica 2023 (no detalla fórmulas de ponderación ni calibración).",
        "cobertura_geografica": "\"a nivel nacional en los 24 departamentos del país y la Provincia Constitucional del Callao.\" (p. 4)",
        "meses_ejecucion": "\"se efectuó en los meses de junio a octubre de 2023.\" (p. 4)",
        "periodos_referencia": "Verificado visualmente en tabla p. 7: añade columna 'Próximos 12 meses' (Intención de siembra). Cap.100: Día entrevista + Últimos 12m; Cultivos: Últimos 12m (Prod. y destino también Día entrevista); BPA/BPP/Inocuidad/Cap.1100: Día entrevista; Capacitación y Asist. técnica: Últimos 3 años; Acceso info/Asociatividad: Día entrevista + Últimos 12m; Serv. financieros/Costos/Maquinaria: Últimos 12m.",
        "niveles_inferencia": "Productores (Marco de áreas): Nacional y Departamental (desaparece 'Nacional por región natural'). Empresas (Marco de lista): solo Nacional (p. 8).",
        "paginas_citadas": "pp. 3, 4, 6, 7, 8"
    },
    {
        "anio": 2024,
        "archivo": "03_FICHA_TECNICA_ENA_2024.pdf",
        "marco_muestral": "\"El marco maestro de muestreo, para la selección de la muestra corresponde al marco de la superficie agrícola del MIDAGRI.\" (p. 7) — Marco de áreas para productores (persona natural) y Marco de lista para empresas (pp. 5, 7).",
        "upm": "Segmento geográfico del Marco de áreas (\"visitará las unidades agropecuarias de los segmentos seleccionados\", p. 5; \"9 214 segmentos\", p. 7).",
        "estratificacion": "Separa Marco de áreas (Productores persona natural) y Marco de lista (Empresas agropecuarias). No detalla estratificación interna (NO VERIFICADO en ficha).",
        "def_pequeno_mediano_grande_y_cuestionario": "Mantiene definición 2023 (sin umbral de 50 ha): Productores agropecuarios (Marco de áreas, Tablet): \"Comprende las unidades agropecuarias del país conducidas por personas naturales con superficie agrícola y a los productores que las conducen\" (p. 7). Empresas (Marco de lista, web y/o Tablet p. 5): \"Empresas agrícolas\" y \"Empresas pecuarias (...)\" (p. 7). Excluye comunidades campesinas y nativas (p. 7).",
        "tamano_muestra": "Productores agropecuarios: \"9 214 segmentos, en los cuales se tiene aproximadamente 56 000 parcelas que son conducidas por las unidades agropecuarias\"; Empresas agropecuarias: \"aproximadamente 1 691 unidades agropecuarias\" (p. 7).",
        "factor_expansion": "NO VERIFICADO en la Ficha Técnica 2024 (no detalla cálculo ni calibración del factor de expansión).",
        "cobertura_geografica": "\"a nivel nacional en los 24 departamentos del país y la Provincia Constitucional del Callao.\" (p. 3)",
        "meses_ejecucion": "\"en los meses de mayo a noviembre de 2024.\" (p. 3)",
        "periodos_referencia": "La Ficha Técnica 2024 sustituye el cuadro 7.5 de 'Períodos de Referencia' por '7.5 SISTEMA DE ENTREVISTA' (estructura de capítulos y secciones, p. 6; Cap. 100A al día de entrevista, Cap. 100B últimos 12 meses; Cap. 1200 próximos 12m y últimos 12m en p. 5).",
        "niveles_inferencia": "Productores (Marco de áreas): Nacional y Departamental. Empresas (Marco de lista): solo Nacional (p. 7).",
        "paginas_citadas": "pp. 2, 3, 5, 6, 7"
    },
]
write_csv("v3_03_fichas_tecnicas.csv", f_fields, f_rows)
print("\nTODAS LAS TABLAS v3 GENERADAS CORRECTAMENTE.")
