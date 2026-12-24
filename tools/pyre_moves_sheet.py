#!/usr/bin/env python3
"""Folhas dos golpes do Moltres da Estrada Vitória (S4g): junta as capturas de tools/capture_victory_road.gd -- --moves em tiras de seis quadros
(aviso, golpe, eco), uma linha por golpe.
Uso: python3 tools/pyre_moves_sheet.py <pasta das capturas> <saída.png> [golpe,golpe,...] [--cols=N]"""
import os
import sys

from PIL import Image, ImageDraw, ImageFont

args = [a for a in sys.argv[1:] if not a.startswith("--")]
cols = next((int(a[7:]) for a in sys.argv if a.startswith("--cols=")), 6)
src, out = args[0], args[1]
ALL = "trilha,rasante,apagadas,ar,mergulho,colunas,vento,onda,incendio,chuva,sol,sol-sombra,recuo,renascido,junto"
names = (args[2] if len(args) > 2 else ALL).split(",")
FULL = ("colunas", "vento", "onda", "incendio", "sol", "sol-sombra", "recuo", "renascido-incendio", "junto-onda")  # a tela inteira
W, H = 640, 360
GAP = 4
UP = {"mergulho": 90, "chuva": 70, "renascido": 90, "rasante": 110, "apagadas": 110, "trilha": 110, "ar": 110}  # alto do recorte
TITLE = {"trilha": "Trilha de Fogo", "rasante": "Voo Rasante", "apagadas": "Voo Rasante: asas apagadas", "ar": "Golpe de Ar", "mergulho": "Mergulho em Brasa",
    "colunas": "Colunas de Lava", "vento": "Vento das Asas", "onda": "Onda de Calor", "incendio": "Incendio", "chuva": "Chuva de Brasas",
    "sol": "Sol Descendente", "sol-sombra": "Sol Descendente: na sombra", "recuo": "Sol Descendente: o recuo", "renascido": "Renascido", "junto": "Sobre fogo e cinza"}
cells = []
for n in names:
    row = [os.path.join(src, "%s-%d.png" % (n, k)) for k in range(6)]
    row = [Image.open(p).convert("RGB") for p in row if os.path.exists(p)]
    for i in range(0, len(row), cols):
        cells.append((TITLE.get(n, n) if i == 0 else "", [im.resize((W, H), Image.NEAREST) if n in FULL else im.crop((320, UP.get(n, 150), 960, UP.get(n, 150) + 360)) for im in row[i:i + cols]]))
sheet = Image.new("RGB", (cols * (W + GAP), len(cells) * (H + GAP)), (8, 10, 12))
draw = ImageDraw.Draw(sheet)
font = ImageFont.truetype("assets/fonts/Silkscreen-Bold.ttf", 16)
for y, (title, row) in enumerate(cells):
    for x, im in enumerate(row):
        sheet.paste(im, (x * (W + GAP), y * (H + GAP)))
    if title:
        w = draw.textlength(title.upper(), font=font)
        draw.rectangle((0, y * (H + GAP) + H - 24, w + 14, y * (H + GAP) + H), fill=(8, 10, 12))
        draw.text((7, y * (H + GAP) + H - 21), title.upper(), fill=(255, 225, 106), font=font)
sheet.save(out)
print(out, sheet.size)
