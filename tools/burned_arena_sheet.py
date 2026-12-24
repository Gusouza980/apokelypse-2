#!/usr/bin/env python3
"""Pranchas da entrada e da arena final da Torre Queimada (plano docs/plans/2026-12-24-johto.md, "J6 (entrada e arena)"), a partir
de tools/capture_burned_arena.gd rodado para as três bestas na mesma pasta (com --marks das outras duas).
Uso: tools/burned_arena_sheet.py PASTA_DAS_CAPTURAS PASTA_DE_SAIDA"""
import sys
from PIL import Image, ImageDraw, ImageFont

SRC, OUT = sys.argv[1], sys.argv[2]
FONT = ImageFont.truetype("DejaVuSans-Bold.ttf", 15)
INK, PAPER, GAP, HEAD = (24, 16, 12), (255, 233, 176), 8, 26
NAMES = ("raikou", "entei", "suicune")
BEATS = (
    ("0,9 s: a noite fecha", "1,6 s: primeiro relâmpago, mudo", "2,6 s: segundo, no meio do salto", "3,4 s: terceiro, já no lugar dele",
     "4,5 s: o som chega", "5,2 s: santelmo nas vigas, cicatrizes acesas", "6,0 s: o rugido e a placa", "6,9 s: as outras duas, num relâmpago",
     "8,6 s: a câmera volta"),
    ("0,9 s: a noite fecha na chuva", "2,2 s: a brasa bate no carvão", "3,5 s: corre pelas juntas", "4,6 s: as primeiras vigas reacendem",
     "5,9 s: todas acesas, a chuva vira vapor", "6,9 s: ele se levanta, preto", "7,3 s: em brasa", "7,9 s: o rugido e a placa",
     "8,9 s: as outras duas, à luz das vigas", "10,2 s: as vigas apagam, a câmera volta"),
    ("0,8 s: chuva forte", "1,6 s: a chuva desacelera", "2,5 s: para no ar; as poças viram espelho", "4,0 s: só o reflexo anda",
     "4,9 s: de poça em poça", "5,6 s: ela está lá", "6,7 s: o vento norte e a placa", "7,9 s: as outras duas, só no espelho",
     "9,4 s: a câmera volta"))


def shot(name, size=(640, 360)):
    return Image.open(f"{SRC}/{name}.png").convert("RGB").resize(size, Image.Resampling.LANCZOS)


def sheet(rows, name):
    width = max(sum(i.width + GAP for _, i in r) for r in rows) + GAP
    height = sum(max(i.height for _, i in r) + HEAD + GAP for r in rows)
    out = Image.new("RGB", (width, height), INK)
    pen = ImageDraw.Draw(out)
    y = 0
    for r in rows:
        x = GAP
        for label, img in r:
            pen.text((x + 2, y + 5), label, fill=PAPER, font=FONT)
            out.paste(img, (x, y + HEAD))
            x += img.width + GAP
        y += max(i.height for _, i in r) + HEAD + GAP
    out.save(f"{OUT}/{name}.png", optimize=True)
    print(name, out.size)


for b, name in enumerate(NAMES):
    cells = [(label, shot(f"entrada{b}-{n}")) for n, label in enumerate(BEATS[b])]
    sheet([cells[i:i + 3] for i in range(0, len(cells), 3)], f"burned-entrada-{name}")
rows = []
for b, name in enumerate(NAMES):
    cap = name.capitalize()
    rows.append([(f"{cap}: arena", shot(f"arena{b}-normal")), (f"{cap}: golpe em cena", shot(f"arena{b}-golpe")), (f"{cap}: na beira leste", shot(f"arena{b}-beira"))])
    rows.append([(f"{cap}: fase final", shot(f"arena{b}-furia")), (f"{cap}: fase final, golpe em cena", shot(f"arena{b}-furia-golpe")), (f"{cap}: na beira sul", shot(f"arena{b}-sul"))])
sheet(rows, "burned-arena")
