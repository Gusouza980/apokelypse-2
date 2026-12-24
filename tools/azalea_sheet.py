#!/usr/bin/env python3
"""Pranchas do Ginásio de Azalea (plano docs/plans/2026-12-24-johto.md, J4), a partir de tools/capture_azalea_gym.gd rodado duas
vezes na mesma pasta: sem opção (estufa) e com --moves (arena).
Uso: tools/azalea_sheet.py PASTA_DAS_CAPTURAS PASTA_DE_SAIDA"""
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
    """rows: lista de filas; cada fila, lista de (legenda, imagem). full: 256 cores com pontilhado, que guarda o roxo."""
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
    [("Chegada: teias entre postes, casulos soltos com a mesma fita roxa", shot("chegada")), ("Puxar e mirar: a teia estica, as setas dão o rumo", shot("puxa"))],
    [("Soltar: o jogador voa e atropela", shot("voo")), ("Com a horda em cima: quem encosta na teia fica enrolado", shot("horda"))],
    [("Virada: o casulo amadurece, com alvo, prazo e seta", shot("virada")), ("Rompido a tempo: seda na horda e dano a mais", shot("rompe"))],
    [("Esquecido: a ninhada sai", shot("ninhada")), ("O casulo solto vira bola", shot("bola"))],
    [("Berçário", shot("bercario", NEAR)), ("Viveiro", shot("viveiro", NEAR)), ("Poço dos Slowpoke", shot("poco", NEAR)), ("A mata que entrou", shot("mata", NEAR))],
    [("Atrás do casulo", shot("casulo-atras", NEAR)), ("Na frente do casulo", shot("casulo-frente", NEAR)), ("Atrás da teia", shot("teia-atras", NEAR)), ("Na frente da teia", shot("teia-frente", NEAR))],
], "azalea-estufa", True)

MOVES = [("cometa", "Ledian, Soco Cometa", 1), ("rasante", "Ledian, Rasante", 1), ("estrelas", "Ledian, Estrelas", 2),
    ("guilhotina", "Pinsir, Guilhotina", 1), ("tora", "Pinsir, Arremesso de Tora", 2), ("investida", "Pinsir, Investida", 1),
    ("teia", "Ariados, Teia", 1), ("ferroes", "Ariados, Ferrões", 1), ("salto", "Ariados, Salto", 1),
    ("punho", "Scizor, Punho Bala", 1), ("tesoura", "Scizor, Tesoura X", 1), ("corte", "Scizor, Corta-teia", 2), ("danca", "Scizor, Dança das Espadas", 1)]
rows = [
    [("Cartão", small("cartao")), ("Arena: a rotunda, quatro teias", small("arena"))],
    [("Só resta uma teia: a mira trava no Scizor", small("golpe-ultima-0")), ("Cravado no tronco: Exposto longo, e as teias voltam", small("golpe-ultima-4"))],
]
for n, t, k in MOVES:
    rows.append([(f"{t}: aviso", small(f"golpe-{n}-0")), (f"{t}: golpe", small(f"golpe-{n}-{k}"))])
sheet(rows, "azalea-arena", True)
