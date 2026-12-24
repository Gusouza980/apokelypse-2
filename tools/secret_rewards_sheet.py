#!/usr/bin/env python3
"""Prancha docs/map-mechanics/segredos-premios.png a partir das capturas de tools/capture_secret_rewards.gd.

    python3 tools/secret_rewards_sheet.py /pasta/das/capturas
"""
import os
import sys

from PIL import Image

SRC = sys.argv[1]
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "docs", "map-mechanics", "segredos-premios.png")
GAP = 6


def cut(name, box, zoom=1):
    im = Image.open(os.path.join(SRC, name + ".png")).convert("RGB").crop(box)
    return im.resize((im.width * zoom, im.height * zoom), Image.NEAREST)


LINE = (285, 190, 1005, 520)
rows = [[cut("%d-andando" % a, LINE), cut("%d-atacando" % a, LINE)] for a in (81, 82, 462, 115, 131, 66, 67, 68)]
rows.append([cut("dex-131-trancado", (130, 380, 850, 670)), cut("dex-131-liberado", (130, 380, 850, 670))])
rows.append([cut("fim-cobre", (300, 250, 1020, 440)), cut("fim-aurora", (300, 250, 1020, 440))])
rows.append([cut("mundo-johto", (560, 380, 920, 592), 2), cut("mundo-passo3", (560, 380, 920, 592), 2)])
width = 720 * 2 + GAP * 3
sheet = Image.new("RGB", (width, sum(max(i.height for i in r) + GAP for r in rows) + GAP), (18, 12, 28))
y = GAP
for r in rows:
    x = GAP
    for im in r:
        sheet.paste(im, (x, y))
        x += 720 + GAP
    y += max(i.height for i in r) + GAP
sheet.save(OUT, optimize=True)
print(OUT, sheet.size)
