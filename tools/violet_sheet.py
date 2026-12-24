#!/usr/bin/env python3
"""Pranchas do Ginásio de Violet (plano docs/plans/2026-12-24-johto.md, J2), a partir de tools/capture_violet_gym.gd rodado três
vezes na mesma pasta: sem opção (mapa), com --arena e com --moves.
Uso: tools/violet_sheet.py PASTA_DAS_CAPTURAS PASTA_DE_SAIDA"""
import sys
from PIL import Image, ImageDraw, ImageFont

SRC, OUT = sys.argv[1], sys.argv[2]
FONT = ImageFont.truetype("DejaVuSans-Bold.ttf", 15)
INK, PAPER, GAP, HEAD = (28, 22, 52), (255, 240, 205), 8, 26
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
    [("Chegada: a rosa dos ventos", shot("chegada")), ("Aviso: birutas esticam e divisas correm", shot("aviso"))],
    [("Na corrente: a pena leva por cima do vão", shot("voo")), ("A horda que anda é jogada no céu", shot("queda"))],
    [("Ninho no meio do vão, com o baú", shot("ninho")), ("Virada: as correntes invertem", shot("virada"))],
    [("Altar da ave", shot("norte", NEAR)), ("Pipas", shot("pipas", NEAR)), ("Poleiros", shot("poleiros", NEAR)), ("Jardim", shot("jardim", NEAR))],
    [("Observatório", shot("observatorio", NEAR)), ("Sementes", shot("sementes", NEAR)), ("Telhado em obra", shot("obra", NEAR)), ("Passarela", shot("passarela", NEAR))],
    [("Atrás das pipas", shot("atras-pipas", NEAR)), ("Atrás da gaiola", shot("atras-gaiola", NEAR)), ("Atrás da ave", shot("atras-ave", NEAR)), ("Atrás da biruta", shot("atras-mastro", NEAR))],
], "violet-mapa")

MOVES = [("voz", "Voz Ecoada", 1, 3), ("bote", "Bote", 1, 3), ("hipnose", "Hipnose", 1, 3), ("broca", "Bico Broca", 1, 3), ("bicadas", "Fúria de Bicadas", 0, 1),
    ("cortante", "Vento Cortante", 0, 3), ("asa", "Asa de Aço", 0, 3), ("espinhos", "Espinhos", 1, 3), ("acos", "Penas de Aço", 1, 3), ("rajada", "Rajada", 0, 3),
    ("brava", "Ave Brava", 0, 3), ("danca", "Dança das Penas", 0, 2), ("furacao", "Furacão", 0, 3), ("alto", "Voo Alto", 3, 7)]
MOVE = (220, 110, 860, 480)
rows = [
    [("Cartão", shot("cartao")), ("Arena", shot("arena-centro"))],
    [("Aviso da corrente, com o Noctowl do outro lado do vão", shot("arena-vento-1")), ("Na pena, a caminho de derrubá-lo", shot("arena-vento-4"))],
    [("Fúria: as duas correntes juntas", shot("arena-furia-1")), ("Beira norte", shot("arena-norte"))],
]
for k in range(0, len(MOVES), 2):
    rows.append([(f"{t}: {w}", shot(f"golpe-{n}-{i}", MOVE)) for n, t, a, b in MOVES[k:k + 2] for i, w in ((a, "aviso"), (b, "golpe"))])
sheet(rows, "violet-arena")
