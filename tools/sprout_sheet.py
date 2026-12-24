#!/usr/bin/env python3
"""Pranchas da Torre Sprout (plano docs/plans/2026-12-24-johto.md, J1), a partir de tools/capture_sprout_tower.gd rodado três
vezes na mesma pasta: sem opção (salão), com --arena e com --moves.
Uso: tools/sprout_sheet.py PASTA_DAS_CAPTURAS PASTA_DE_SAIDA"""
import sys
from PIL import Image, ImageDraw, ImageFont

SRC, OUT = sys.argv[1], sys.argv[2]
FONT = ImageFont.truetype("DejaVuSans-Bold.ttf", 15)
INK, PAPER, GAP, HEAD = (24, 16, 12), (255, 233, 176), 8, 26
FULL, NEAR = (0, 60, 1280, 660), (320, 150, 960, 550)


def shot(name, box=FULL):
    return Image.open(f"{SRC}/{name}.png").convert("RGB").crop(box)


def sheet(rows, name):
    """rows: lista de filas; cada fila, lista de (legenda, imagem)."""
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
    out.quantize(256, dither=Image.Dither.NONE).save(f"{OUT}/{name}.png", optimize=True)
    print(name, out.size)


sheet([
    [("Chegada", shot("chegada")), ("Aviso: sinos do leste tocam, pegadas onde se firmar, pista das peças pesadas", shot("aviso"))],
    [("Piso inclinado: a horda corre para o rombo", shot("horda")), ("A ponte desce do lado da queda e abre o prêmio", shot("ponte"))],
    [("Virada: o pilar racha e as lanternas viram fogo-fátuo", shot("virada")), ("A inclinação passa a girar", shot("girando"))],
    [("Sala do incenso", shot("incenso", NEAR)), ("Tatame", shot("tatame", NEAR)), ("Raízes", shot("raizes", NEAR)), ("Sutras", shot("sutras", NEAR))],
    [("Atrás do pilar", shot("pilar-atras", NEAR)), ("Na frente do pilar", shot("pilar-frente", NEAR)), ("Atrás da viga", shot("viga-atras", NEAR)), ("Atrás do sino", shot("sino-atras", NEAR))],
], "sprout-salao")

MOVES = [("raizes", "Pisão de Raízes"), ("chicote", "Chicote de Vinha"), ("sementes", "Chuva de Sementes"), ("enredar", "Enredar"),
    ("rasante", "Rasante"), ("penas", "Salva de Penas"), ("hipnose", "Hipnose"), ("cravadas", "Penas Cravadas"),
    ("folhas", "Folha Navalha"), ("acido", "Ácido"), ("succao", "Sucção"), ("curvada", "Torre Curvada")]
MOVE = (180, 130, 820, 500)
rows = [
    [("Cartão", shot("cartao")), ("Arena", shot("arena-centro"))],
    [("Aviso: os sinos descem no começo da pista", shot("arena-balanco-0")), ("O sino acerta: Exposto", shot("arena-balanco-5"))],
]
for k in range(0, len(MOVES), 2):
    rows.append([(f"{t}: {w}", shot(f"golpe-{n}-{i}", MOVE)) for n, t in MOVES[k:k + 2] for i, w in ((1, "aviso"), (2, "golpe"))])
sheet(rows, "sprout-arena")
