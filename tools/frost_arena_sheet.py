#!/usr/bin/env python3
"""Pranchas da arena e da entrada do Articuno, final das Ilhas Espuma (S3f): junta capturas de
tools/capture_seafoam.gd (-- --intro, -- --arena) numa grade com legenda, em tamanho real.
Uso: python3 tools/frost_arena_sheet.py <saída.png> <colunas> <arquivo.png=LEGENDA> ...
Um arquivo pode vir de qualquer pasta; `arquivo.png@x,y,w,h=LEGENDA` recorta antes de pôr na grade."""
import sys

from PIL import Image, ImageDraw, ImageFont

out, cols = sys.argv[1], int(sys.argv[2])
W, H, BAR = 1280, 720, 28
cells = []
for arg in sys.argv[3:]:
    path, label = arg.split("=", 1)
    box = None
    if "@" in path:
        path, crop = path.split("@")
        x, y, w, h = [int(v) for v in crop.split(",")]
        box = (x, y, x + w, y + h)
    im = Image.open(path).convert("RGB")
    if box:
        im = im.crop(box)
    if im.size != (W, H):
        k = min(W / im.width, H / im.height)
        k = int(k) if k >= 1 else k
        small = im.resize((int(im.width * k), int(im.height * k)), Image.NEAREST if k >= 1 else Image.LANCZOS)
        im = Image.new("RGB", (W, H), (7, 11, 20))
        im.paste(small, ((W - small.width) // 2, (H - small.height) // 2))
    cells.append((im, label))
rows = (len(cells) + cols - 1) // cols
sheet = Image.new("RGB", (cols * W, rows * (H + BAR)), (7, 11, 20))
draw = ImageDraw.Draw(sheet)
try:
    font = ImageFont.truetype("assets/fonts/Silkscreen-Bold.ttf", 16)
except OSError:
    font = ImageFont.load_default()
for i, (im, label) in enumerate(cells):
    x, y = (i % cols) * W, (i // cols) * (H + BAR)
    draw.text((x + 8, y + 5), label.upper(), fill=(255, 225, 106), font=font)
    sheet.paste(im, (x, y + BAR))
sheet.save(out)
print(out, sheet.size)
