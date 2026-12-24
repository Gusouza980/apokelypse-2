#!/usr/bin/env python3
"""Pranchas da luta final da Zona Safari (S2v), a partir das capturas de tools/capture_safari_boss.gd.

Uso:
  python3 tools/safari_boss_sheet.py golpes <pasta> <dex> <saída.png> <golpe,golpe,...>   uma linha por golpe, seis quadros
  python3 tools/safari_boss_sheet.py grade <saída.png> <colunas> <largura> <arq.png[@x0,y0,x1,y1]> ...   montagem livre
"""
import os
import sys

from PIL import Image

GAP = 4
BACK = (10, 8, 8)


def paste(rows, out):
    w = max(sum(i.width + GAP for i in r) for r in rows)
    sheet = Image.new("RGB", (w, sum(max(i.height for i in r) + GAP for r in rows)), BACK)
    y = 0
    for r in rows:
        x = 0
        for i in r:
            sheet.paste(i, (x, y))
            x += i.width + GAP
        y += max(i.height for i in r) + GAP
    sheet.save(out, optimize=True)
    print(out, sheet.size)


def moves(src, dex, out, names):
    box = (190, 110, 890, 610)  # em tamanho real, com o chefe e o jogador
    rows = []
    for n in names.split(","):
        files = [os.path.join(src, "%s-%s-%d.png" % (dex, n, k)) for k in range(6)]
        rows.append([Image.open(f).convert("RGB").crop(box) for f in files])
    paste(rows, out)


def grid(out, cols, width, files):
    ims = []
    for f in files:
        crop = None
        if "@" in f:
            f, b = f.split("@")
            crop = tuple(int(v) for v in b.split(","))
        i = Image.open(f).convert("RGB")
        if crop:
            i = i.crop(crop)
        ims.append(i if i.width == width else i.resize((width, round(i.height * width / i.width)), Image.NEAREST if width > i.width else Image.BOX))
    paste([ims[k:k + cols] for k in range(0, len(ims), cols)], out)


if sys.argv[1] == "golpes":
    moves(*sys.argv[2:6])
else:
    grid(sys.argv[2], int(sys.argv[3]), int(sys.argv[4]), sys.argv[5:])
