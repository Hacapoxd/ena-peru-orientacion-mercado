# -*- coding: utf-8 -*-
"""
20_inventario_y_extraccion_pdfs.py
Solo lectura sobre data/raw/. Inventaria todos los PDFs, cuenta paginas,
mide texto extraible por pagina con PyPDF2 y guarda volcados por pagina en
diagnosticos/cache_pdfs/ para inspeccion exhaustiva.
"""
import os
import glob
import csv
import PyPDF2

RAW_DIR = os.path.join("data", "raw")
OUT_CACHE = os.path.join("diagnosticos", "cache_pdfs")
OUT_SALIDAS = os.path.join("diagnosticos", "salidas")
os.makedirs(OUT_CACHE, exist_ok=True)
os.makedirs(OUT_SALIDAS, exist_ok=True)

pdfs = sorted(glob.glob(os.path.join(RAW_DIR, "**", "*.pdf"), recursive=True))
print(f"Total PDFs en data/raw/: {len(pdfs)}\n")

rows = []
for p in pdfs:
    rel = os.path.relpath(p, ".").replace("\\", "/")
    fname = os.path.basename(p)
    size = os.path.getsize(p)
    reader = PyPDF2.PdfReader(p)
    n_pages = len(reader.pages)
    page_chars = []
    texts = []
    for idx, page in enumerate(reader.pages, start=1):
        try:
            t = page.extract_text() or ""
        except Exception as e:
            t = f"[ERROR EXTRACCION: {e}]"
        page_chars.append(len(t.strip()))
        texts.append(f"\n===== PAGE {idx} (chars={len(t.strip())}) =====\n{t}")
    total_chars = sum(page_chars)
    pages_with_text = sum(1 for c in page_chars if c >= 30)
    avg_chars = round(total_chars / max(n_pages, 1), 1)
    if pages_with_text == 0:
        estado_texto = "ESCANEADO (0 pags con texto)"
    elif pages_with_text < n_pages * 0.5:
        estado_texto = f"MIXTO/MAYORIA ESCANEADO ({pages_with_text}/{n_pages} pags)"
    elif pages_with_text < n_pages:
        estado_texto = f"TEXTO EXTRAIBLE PARCIAL ({pages_with_text}/{n_pages} pags)"
    else:
        estado_texto = f"TEXTO EXTRAIBLE ({pages_with_text}/{n_pages} pags)"

    cache_path = os.path.join(OUT_CACHE, os.path.splitext(fname)[0] + ".txt")
    with open(cache_path, "w", encoding="utf-8") as f:
        f.write(f"ARCHIVO: {rel}\nPAGINAS: {n_pages}\nTOTAL_CHARS: {total_chars}\n")
        f.write("\n".join(texts))

    preview = ""
    for t in texts[:2]:
        clean = " ".join(t.split())
        preview += clean[:220] + " | "

    rows.append({
        "archivo": fname,
        "ruta": rel,
        "bytes": size,
        "paginas": n_pages,
        "pags_con_texto": pages_with_text,
        "total_chars": total_chars,
        "promedio_chars_pag": avg_chars,
        "estado_texto": estado_texto,
        "preview": preview[:350]
    })
    print(f"- {fname} | pags={n_pages} | con_texto={pages_with_text}/{n_pages} | avg={avg_chars} | {estado_texto}")
    print(f"  PREVIEW: {preview[:280]}\n")

with open(os.path.join(OUT_CACHE, "_resumen_extraccion.csv"), "w", newline="", encoding="utf-8") as f:
    w = csv.DictWriter(f, fieldnames=list(rows[0].keys()))
    w.writeheader()
    w.writerows(rows)

print("Listo. Volcados guardados en diagnosticos/cache_pdfs/")
