# -*- coding: utf-8 -*-
"""
21_mapear_paginas_cuestionarios.py
Mapea las paginas exactas de cada capitulo/pregunta clave en los 5 cuestionarios
con texto extraible (2018, 2021, 2022, 2023, 2024) y divide 01_CUESTIONARIO_ENA_2025.pdf
(escaneado) en lotes de 4 paginas en diagnosticos/cache_pdfs/ena_2025_batches/
para lectura visual pagina por pagina sin modificar data/raw/.
"""
import os
import re
import PyPDF2

FILES = [
    ("2018", "diagnosticos/cache_pdfs/01_CUESTIONARIO_PEQUENOS_MEDIANOS_2018.txt"),
    ("2021", "diagnosticos/cache_pdfs/2-Cuestionario-Pequenos-y-medianos-productores.txt"),
    ("2022", "diagnosticos/cache_pdfs/Cuestionario_pequenos_y_medianos_productores.txt"),
    ("2023", "diagnosticos/cache_pdfs/01_CUESTIONARIO_ENA_2023.txt"),
    ("2024", "diagnosticos/cache_pdfs/01_CUESTIONARIO_ENA_2024.txt"),
]

PATTERNS = [
    ("CARATULA", r"UBICACIÓN GEOGRÁFICA|REGIÓN NATURAL|DEPARTAMENTO"),
    ("CAP100", r"CAPÍTULO\s*1\s*00|101\.|102\.|103\.|104\.|105\.|110\.|111\."),
    ("CAP200AB", r"CAPÍTULO\s*2\s*00|204\.|208\.|212\.|213\.|214\.|217\.|219\.|220\."),
    ("CAP200E", r"SECCIÓN\s*200E|234\.|236\.|238\.|240\."),
    ("CAP300", r"CAPÍTULO\s*3\s*00|301A|301\."),
    ("CAP700", r"CAPÍTULO\s*7\s*00|701\.|704\.|707\."),
    ("CAP800", r"CAPÍTULO\s*8\s*00|801\."),
    ("CAP900", r"CAPÍTULO\s*9\s*00|901\.|905\."),
    ("CAP1000", r"CAPÍTULO\s*1\s*000|1001A|1001\."),
    ("CAP1100", r"CAPÍTULO\s*1\s*100|1102\.|1103\.|1104\.|1105\.|1106\."),
    ("CAP1200", r"CAPÍTULO\s*1\s*200|1201\.|1202\.|1206\.|1215"),
]

for yr, path in FILES:
    txt = open(path, encoding="utf-8").read()
    pages = re.split(r"===== PAGE (\d+) \(chars=\d+\) =====", txt)
    # pages = [header, pg1_num, pg1_txt, pg2_num, pg2_txt, ...]
    print(f"================ {yr} ({os.path.basename(path)}) ================")
    for label, pat in PATTERNS:
        hits = []
        for i in range(1, len(pages), 2):
            pnum = int(pages[i])
            ptxt = pages[i + 1]
            if re.search(pat, ptxt, flags=re.IGNORECASE):
                hits.append(pnum)
        print(f"  {label:10s}: {hits}")
    print()

# Dividir 01_CUESTIONARIO_ENA_2025.pdf en lotes de 4 paginas para lectura visual
src25 = "data/raw/01_CUESTIONARIO_ENA_2025.pdf"
out_dir = "diagnosticos/cache_pdfs/ena_2025_batches"
os.makedirs(out_dir, exist_ok=True)
reader = PyPDF2.PdfReader(src25)
n = len(reader.pages)
batch_size = 4
for start in range(0, n, batch_size):
    end = min(start + batch_size, n)
    writer = PyPDF2.PdfWriter()
    for p in range(start, end):
        writer.add_page(reader.pages[p])
    out_pdf = os.path.join(out_dir, f"ena_2025_p{start+1:02d}_p{end:02d}.pdf")
    with open(out_pdf, "wb") as f:
        writer.write(f)
print(f"01_CUESTIONARIO_ENA_2025.pdf dividido en lotes de {batch_size} pags ({n} pags) en {out_dir}")
