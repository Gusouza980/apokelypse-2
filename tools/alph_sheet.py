#!/usr/bin/env python3
"""Pranchas das Ruínas de Alph (plano docs/plans/2026-12-24-johto.md, J3), a partir de tools/capture_ruins_of_alph.gd rodado duas
vezes na mesma pasta: sem opção (câmaras) e com --moves (arena).
Uso: tools/alph_sheet.py PASTA_DAS_CAPTURAS PASTA_DE_SAIDA"""
import sys
from PIL import Image, ImageDraw, ImageFont

SRC, OUT = sys.argv[1], sys.argv[2]
FONT = ImageFont.truetype("DejaVuSans-Bold.ttf", 15)
INK, PAPER, GAP, HEAD = (24, 16, 12), (255, 233, 176), 8, 26
FULL, NEAR = (0, 60, 1280, 660), (320, 150, 960, 550)


def shot(name, box=FULL):
    return Image.open(f"{SRC}/{name}.png").convert("RGB").crop(box)


def sheet(rows, name, full=False):
    """rows: lista de filas; cada fila, lista de (legenda, imagem). full: sem reduzir a 256 cores (o roxo viraria cinza)."""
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
    (out if full else out.quantize(256, dither=Image.Dither.NONE)).save(f"{OUT}/{name}.png", optimize=True)
    print(name, out.size)


sheet([
    [("Chegada: o painel pede LUZ e a primeira letra", shot("chegada")), ("L pisado: a próxima, U, acende e ganha marca", shot("letras"))],
    [("Com a horda em cima", shot("horda")), ("A horda enterra as letras; parado em cima, o jogador varre", shot("areia"))],
    [("LUZ: a horda fica lenta", shot("luz")), ("PESO: tudo fica lento, os golpes pesam", shot("peso"))],
    [("ECO: cada golpe se repete", shot("eco")), ("Palavra escrita num canto: o mural abre o cofre", shot("cofre"))],
    [("Virada: os Unown escrevem FIM", shot("virada")), ("Ninguém desfez: o teto cai nas sombras", shot("pedras"))],
    [("Câmara do Kabuto", shot("kabuto", NEAR)), ("Escavação do Aerodactyl", shot("aerodactyl", NEAR)), ("Câmara do Omanyte", shot("omanyte", NEAR)), ("Santuário do Ho-Oh", shot("hooh", NEAR))],
    [("Atrás da coluna", shot("coluna-atras", NEAR)), ("Na frente da coluna", shot("coluna-frente", NEAR)), ("Atrás da estela", shot("mural-atras", NEAR)), ("Na frente do mural", shot("mural-frente", NEAR))],
], "alph-camaras")

MOVES = [("raio", "RAIO"), ("chuva", "CHUVA"), ("anel", "ANEL"), ("onda", "ONDA"), ("muro", "MURO"), ("olho", "OLHO"), ("fim", "FIM")]
rows = [
    [("Cartão", shot("cartao")), ("Arena: o mesmo dial, sem areia", shot("arena"))],
    [("LUZ escrita na arena: letras espalhadas, núcleo Exposto", shot("golpe-quebra-1")), ("Depois de cada golpe: a janela de punição", shot("golpe-olho-3"))],
]
for n, t in MOVES:
    rows.append([(f"{t}: aviso", shot(f"golpe-{n}-{1 if n == "fim" else 0}")), (f"{t}: golpe", shot(f"golpe-{n}-{ {'raio': 1, 'chuva': 2, 'anel': 2, 'onda': 2, 'muro': 2, 'olho': 2, 'fim': 3}[n]}"))])
sheet(rows, "alph-arena", True)
