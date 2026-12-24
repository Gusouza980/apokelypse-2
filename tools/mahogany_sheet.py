#!/usr/bin/env python3
"""Pranchas do Ginásio de Mahogany (plano docs/plans/2026-12-24-johto.md, J11), a partir de tools/capture_mahogany_gym.gd rodado duas
vezes na mesma pasta: sem opção (casa) e com --moves (arena).
Uso: tools/mahogany_sheet.py PASTA_DAS_CAPTURAS PASTA_DE_SAIDA"""
import sys
from PIL import Image, ImageDraw, ImageFont

SRC, OUT = sys.argv[1], sys.argv[2]
FONT = ImageFont.truetype("DejaVuSans-Bold.ttf", 15)
INK, PAPER, GAP, HEAD = (24, 16, 12), (255, 233, 176), 8, 26
FULL, NEAR = (0, 60, 1280, 660), (320, 150, 960, 550)


def shot(name, box=FULL):
    img = Image.open(f"{SRC}/{name}.png").convert("RGB")
    if img.width != 1280:  # a janela pode ter aberto maior
        img = img.resize((1280, 720), Image.Resampling.LANCZOS)
    return img.crop(box)


def small(name):
    return shot(name).resize((896, 420), Image.Resampling.LANCZOS)


def sheet(rows, name, full=False):
    """rows: lista de filas; cada fila, lista de (legenda, imagem). full: 256 cores com pontilhado, que guarda as cores raras."""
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
    (out.quantize(256, kmeans=1, dither=Image.Dither.FLOYDSTEINBERG) if full else out.quantize(256, dither=Image.Dither.NONE)).save(f"{OUT}/{name}.png", optimize=True)
    print(name, out.size)


sheet([
    [("Chegada: pátio de ardósia, poças de calor", shot("chegada")), ("Parado: a casca sobe e os cristais contam o estágio", shot("pes"))],
    [("Último aviso", shot("peito")), ("Andar estoura a casca: a horda vira gelo", shot("estouro"))],
    [("Poça ao alcance: congela inteira, e o fogo apaga", shot("poca")), ("Quem insiste parado congela", shot("congelado"))],
    [("Virada: a rajada avisa, com setas no rumo do vento", shot("rajada-aviso")), ("Na rajada a casca cresce andando", shot("rajada"))],
    [("Loja falsa da Equipe Rocket", shot("loja", NEAR)), ("Câmara fria dos geradores", shot("camara", NEAR)), ("Casa de banho", shot("banho", NEAR)), ("Jardim ninja", shot("jardim", NEAR))],
    [("Salão de tatame", shot("salao", NEAR)), ("Casca cheia parte o bloco: o baú sai", shot("carga", NEAR)), ("Atrás do pinheiro", shot("atras", NEAR)), ("Na frente do pinheiro", shot("frente", NEAR))],
], "mahogany-casa", True)

MOVES = [("estalactites", "Dewgong, Estalactites", 1), ("chifrada", "Dewgong, Chifrada", 1), ("bola", "Dewgong, Bola de Neve", 1),
    ("beijo", "Jynx, Beijo Doce", 1), ("leque", "Jynx, Dança do Leque", 1), ("floco", "Jynx, Floco Gigante", 1),
    ("presas", "Piloswine, Presas do Chão", 1), ("sacudida", "Piloswine, Sacudida", 1), ("investida", "Piloswine, Investida", 1),
    ("mamute", "Mamoswine, Investida do Mamute", 1), ("avalanche", "Mamoswine, Avalanche", 2), ("bloco", "Mamoswine, Bloco de Gelo", 1),
    ("coroa", "Mamoswine, Coroa de Estalagmites", 2)]
rows = [
    [("Cartão", small("cartao")), ("Arena: o pátio do mestre, quatro braseiros", small("arena"))],
    [("Casca feita perto dele", small("golpe-gelo-0")), ("Estouro: Exposto dentro do gelo", small("golpe-gelo-1"))],
    [("Mamoswine: o gelo fino do braseiro aceso cede", small("golpe-afunda-2")), ("Estouro ali: preso, Exposto longo", small("golpe-afunda-3"))],
]
for n, t, k in MOVES:
    rows.append([(f"{t}: aviso", small(f"golpe-{n}-0")), (f"{t}: golpe", small(f"golpe-{n}-{k}"))])
sheet(rows, "mahogany-arena", True)
