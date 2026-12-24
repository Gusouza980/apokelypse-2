#!/usr/bin/env python3
"""Pranchas do Ginásio de Goldenrod (plano docs/plans/2026-12-24-johto.md, J5), a partir de tools/capture_goldenrod_gym.gd rodado três
vezes na mesma pasta: sem opção (mapa), com --arena e com --moves.
Uso: tools/goldenrod_sheet.py PASTA_DAS_CAPTURAS PASTA_DE_SAIDA"""
import sys
from PIL import Image, ImageDraw, ImageFont

SRC, OUT = sys.argv[1], sys.argv[2]
FONT = ImageFont.truetype("DejaVuSans-Bold.ttf", 15)
INK, PAPER, GAP, HEAD = (52, 22, 56), (255, 226, 238), 8, 26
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
    [("Chegada: a estrela do átrio", shot("chegada")), ("Mira: a pista e as três batidas, com a horda em cima", shot("mira"))],
    [("Rolando pela pista desenhada", shot("rola")), ("A horda no caminho é atropelada", shot("horda"))],
    [("Batida direta: a vitrine só trinca", shot("vitrine-trinca")), ("De tabela: o vidro quebra e o prêmio fica", shot("vitrine-quebra"))],
    [("Liquidação: duas Miltank miram juntas", shot("virada")), ("Leite para beber, horda no chão", shot("batida"))],
    [("Escadas rolantes", shot("palco")), ("Discos e rádio", shot("discos"))],
    [("Butique", shot("butique")), ("Pelúcias e brinquedos", shot("pelucias"))],
    [("Leiteria Moomoo", shot("leiteria")), ("Jogos", shot("jogos"))],
    [("Ginásio cor-de-rosa", shot("ginasio")), ("Entrada", shot("entrada"))],
    [("Atrás da escada", shot("atras-escada", NEAR)), ("Atrás da pelúcia", shot("atras-pelucia", NEAR)), ("Atrás do balcão", shot("atras-balcao", NEAR)), ("Atrás dos discos", shot("atras-disco", NEAR))],
], "goldenrod-mapa")

MOVES = [("canto", "Canto", 0, 1), ("lua", "Explosão Lunar", 0, 1), ("punho", "Punho Meteoro", 1, 2), ("mordida", "Mordida", 0, 2), ("cabecada", "Cabeçada", 0, 2),
    ("briga", "Jogo Duro", 0, 1), ("raio", "Raio Psíquico", 0, 2), ("pisao", "Pisão", 0, 1), ("cauda", "Cauda que Morde", 0, 2), ("pancada", "Pancada Corporal", 1, 2),
    ("atracao", "Atração", 0, 1), ("rolamento", "Rolamento", 0, 2), ("leite", "Bebida de Leite", 0, 1), ("leite-quebra", "Garrafa quebrada", 0, 1)]
MOVE = (320, 100, 960, 470)
rows = [
    [("Cartão", shot("cartao")), ("Arena", shot("arena-centro"))],
    [("Bola de corda: o caminho passa pelo Girafarig depois da batida", shot("golpe-bola-tabela-0")), ("De tabela: Exposto por mais tempo", shot("golpe-bola-tabela-2"))],
    [("Rolamento contra o pilar aceso", shot("golpe-pilar-0")), ("O pilar racha e a Miltank cai tonta", shot("golpe-pilar-2"))],
    [("Fúria: duas bolas e o Rolamento mais rápido", shot("golpe-furia-1")), ("Beira norte", shot("arena-norte"))],
]
for k in range(0, len(MOVES), 2):
    rows.append([(f"{t}: {w}", shot(f"golpe-{n}-{i}", MOVE)) for n, t, a, b in MOVES[k:k + 2] for i, w in ((a, "antes"), (b, "golpe"))])
sheet(rows, "goldenrod-arena")
