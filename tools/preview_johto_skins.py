#!/usr/bin/env python3
"""Prancha das skins de Johto, a partir das folhas de tools/paint_port_skins.py (original, skin e brilhante).
Uso: python3 tools/preview_johto_skins.py            # docs/skins-johto/previa.png, parado
     python3 tools/preview_johto_skins.py Shoot 3    # outra animação e quadro
"""
import json
import os
import sys

from PIL import Image, ImageDraw, ImageFont

from paint_port_skins import MONS, ROOT

OUT = os.path.join(ROOT, "docs", "skins-johto")
IDS = ("sineiro", "brasa-velha", "tempestade", "vitral", "abissal", "cume")
META = json.load(open(os.path.join(ROOT, "data", "sprites_meta.json"), encoding="utf-8"))
SKINS = {s["id"]: s for s in json.load(open(os.path.join(ROOT, "data", "skins_port.json"), encoding="utf-8"))["skins"]}
FONT = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 20)


def main():
    anim, col = (sys.argv[1], int(sys.argv[2])) if len(sys.argv) > 2 else ("Idle", 0)
    strips = []
    for sid in IDS:
        line = SKINS[sid]["dex"]
        big = len(line) == 1
        k = 4 if big else 5
        rows = []
        for sub in ("", sid, sid + "/s"):
            ims = []
            for dex in line:
                s = META[str(dex)][anim]
                im = Image.open(os.path.join(MONS, str(dex), sub, anim + ".png")).convert("RGBA")
                for r in range(8) if big else ((0, 1, 2, 4, 5, 6) if len(line) == 2 else (0, 1, 2, 4)):
                    c = min(col, s["n"] - 1)
                    q = im.crop((c * s["w"], r * s["h"], (c + 1) * s["w"], (r + 1) * s["h"]))
                    q = q.crop(q.getbbox())
                    ims.append(q.resize((q.width * k, q.height * k), 0))
            rows.append(ims)
        w = max(sum(i.width + 12 for i in r) for r in rows) + 20
        h = max(i.height for r in rows for i in r) + 12
        st = Image.new("RGB", (w, 34 + h * 3), (58, 62, 74))
        ImageDraw.Draw(st).text((12, 6), SKINS[sid]["name"], font=FONT, fill=(255, 220, 130))
        for j, r in enumerate(rows):
            x = 12
            for i in r:
                st.paste(i, (x, 34 + h * (j + 1) - i.height - 6), i)
                x += i.width + 12
        strips.append(st)
    sheet = Image.new("RGB", (max(s.width for s in strips), sum(s.height for s in strips)), (58, 62, 74))
    y = 0
    for s in strips:
        sheet.paste(s, (0, y))
        y += s.height
    sheet.save(os.path.join(OUT, "previa.png" if anim == "Idle" else "previa-%s.png" % anim.lower()))
    print(sheet.size)


if __name__ == "__main__":
    main()
