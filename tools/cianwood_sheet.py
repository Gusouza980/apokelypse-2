#!/usr/bin/env python3
"""Pranchas do Ginásio de Cianwood (plano docs/plans/2026-12-24-johto.md, J8), a partir de tools/capture_cianwood_gym.gd rodado três
vezes na mesma pasta: sem opção (mapa), com --arena e com --moves.
Uso: tools/cianwood_sheet.py PASTA_DAS_CAPTURAS PASTA_DE_SAIDA"""
import sys
from PIL import Image, ImageDraw, ImageFont

SRC, OUT = sys.argv[1], sys.argv[2]
FONT = ImageFont.truetype("DejaVuSans-Bold.ttf", 15)
INK, PAPER, GAP, HEAD = (24, 22, 32), (240, 226, 196), 8, 26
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
    [("Chegada: represa e carga no painel", shot("chegada")), ("Aviso: as setas correm para onde a água vai", shot("aviso"))],
    [("A frente apanha a horda", shot("cheia")), ("E a leva ao mar", shot("foz"))],
    [("Virada: a água vem sozinha, um leito de cada vez", shot("virada")), ("Curva do Bambuzal, com o baú no caminho", shot("curva"))],
    [("A alavanca", shot("alavanca", NEAR)), ("Levado pela água", shot("levado", NEAR)), ("A carga espera", shot("carga", NEAR)), ("E encosta na margem", shot("entrega", NEAR))],
    [("Represa e gongo", shot("represa")), ("Bambuzal", shot("bambuzal"))],
    [("Treino", shot("treino")), ("Pátio", shot("patio"))],
    [("Rochedo", shot("rochedo")), ("Praia", shot("praia"))],
    [("Lado leste", shot("leste")), ("Ponte: a água passa por baixo", shot("ponte"))],
    [("Atrás do gongo", shot("atras-gongo", NEAR)), ("Atrás da rocha", shot("atras-rocha", NEAR)), ("Atrás do saco", shot("atras-saco", NEAR)), ("Atrás do bambu", shot("atras-bambu", NEAR))],
], "cianwood-mapa")

MOVES = [("carate", "Golpe de Caratê", 0, 2), ("pedra", "Pedregulho", 0, 1), ("cruzado", "Golpe Cruzado", 0, 1), ("pioes", "Piões", 0, 1),
    ("giratoria", "Investida Giratória", 0, 1), ("ciclone", "Ciclone de Areia", 0, 1), ("agulhas", "Míssil de Agulhas", 0, 1), ("megachifre", "Megachifre", 0, 1),
    ("chifres", "Chifres do Chão", 0, 1), ("bolhas", "Bolhas em Espiral", 0, 1), ("punho", "Punho Dinâmico", 0, 1), ("tambor", "Tambor de Barriga", 0, 1)]
MOVE = (320, 100, 960, 470)
rows = [
    [("Cartão", shot("cartao")), ("Aviso no leito, com o Primeape dentro", shot("golpe-aviso-0"))],
    [("A frente o derruba: Exposto", shot("golpe-derrubado-0")), ("Mergulho: o leito escolhido avisa antes", shot("golpe-mergulho-0"))],
    [("Ele nada e solta gêiseres; a seta mostra a alavanca que o encalha", shot("golpe-mergulho-1")), ("Encalhado: Exposto por mais tempo", shot("golpe-encalhe-1"))],
    [("Sem a alavanca, ele salta", shot("golpe-mergulho-2")), ("E cai com a onda", shot("golpe-mergulho-3"))],
    [("Beira norte: as comportas", shot("arena-norte")), ("Beira sul: o mar", shot("arena-sul"))],
]
for k in range(0, len(MOVES), 2):
    rows.append([(f"{t}: {w}", shot(f"golpe-{n}-{i}", MOVE)) for n, t, a, b in MOVES[k:k + 2] for i, w in ((a, "antes"), (b, "golpe"))])
sheet(rows, "cianwood-arena")
