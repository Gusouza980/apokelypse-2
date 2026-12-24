#!/usr/bin/env python3
"""Folhas dos golpes da luta final da Usina (S1g): junta as capturas de tools/capture_power_plant.gd -- --moves em tiras.
Uso: python3 tools/plant_moves_sheet.py <pasta das capturas> <saída.png> [golpe,golpe,...]"""
import os
import sys

from PIL import Image

src, out = sys.argv[1], sys.argv[2]
names = sys.argv[3].split(",")
W, H = 640, 440  # recorte em volta do meio da tela, em tamanho real
rows = []
for n in names:
    row = []
    for k in range(6):
        p = os.path.join(src, "%s-%d.png" % (n, k))
        if os.path.exists(p):
            im = Image.open(p).convert("RGB")
            full = n in ("polaridade", "descarga-total", "descarga-total-abrigo", "descarga-total-longe", "apagao", "circuito", "seta")
            if full:
                row.append(im.resize((W, W * im.height // im.width), Image.NEAREST))
            else:
                row.append(im.crop(((im.width - W) // 2, (im.height - H) // 2 - 20, (im.width + W) // 2, (im.height + H) // 2 - 20)))
    if row:
        rows.append(row)
gap = 4
w = max(len(r) for r in rows) * (W + gap)
sheet = Image.new("RGB", (w, sum(r[0].height + gap for r in rows)), (8, 10, 12))
y = 0
for r in rows:
    for i, im in enumerate(r):
        sheet.paste(im, (i * (W + gap), y))
    y += r[0].height + gap
sheet.save(out)
print(out, sheet.size)
