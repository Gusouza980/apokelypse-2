#!/usr/bin/env python3
"""Pranchas do mapa inteiro das Ilhas Espuma (S3v), a partir de tools/capture_seafoam.gd --recorte: espuma-mapa e, com a pasta
das capturas de antes, espuma-ajustes. As do recorte aprovado (espuma-recorte*.png) ficam como registro e não são refeitas.
Uso: tools/seafoam_sheet.py PASTA_DAS_CAPTURAS PASTA_DE_SAIDA [PASTA_DE_ANTES]"""
import sys
from PIL import Image, ImageDraw, ImageFont

SRC, OUT = sys.argv[1], sys.argv[2]
FONT = ImageFont.truetype("DejaVuSans-Bold.ttf", 15)
INK, PAPER, GAP, HEAD = (24, 16, 12), (255, 233, 176), 8, 26


def shot(name, box=None, src=SRC):
    img = Image.open(f"{src}/{name}.png").convert("RGB")
    return img.crop(box) if box else img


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
    out.save(f"{OUT}/{name}.png", optimize=True)
    print(name, out.size)


def zoom(name, box, k=2, src=SRC):
    img = shot(name, box, src)
    return img.resize((img.width * k, img.height * k), Image.NEAREST)


sheet([[(t, shot(f)) for t, f in row] for row in [
    [("Chegada com horda", "horda-chegada"), ("Leste com horda", "horda-leste")],
    [("Pedra do norte", "lugar-norte"), ("Lago de gelo fino e a popa que ele levou", "lugar-lago")],
    [("Pedra do oeste", "lugar-pedra-oeste"), ("Pedra do leste", "lugar-pedra-leste")],
    [("Longe: cemitério de barcos", "lugar-barcos"), ("Outro cemitério", "lugar-barcos-2")],
    [("Longe: jardim de coral", "lugar-coral"), ("Outro jardim", "lugar-coral-2")],
    [("Longe: órgão de basalto", "lugar-basalto"), ("Longe: floresta de gelo", "lugar-gelo")],
    [("Longe: praia de espuma", "lugar-praia"), ("Outra praia, com a baleia", "lugar-praia-2")],
    [("Galeria: corrente, baú e destroços", "galeria-corrente-0"), ("Galeria: subida", "galeria-subida-1")],
]], "espuma-mapa")

if len(sys.argv) > 3:
    OLD = sys.argv[3]

    def pair(label, name, box, k):
        return [(label + ": antes", zoom(name, box, k, OLD)), ("depois", zoom(name, box, k))]

    sheet([
        [("Jogador coberto pela horda: antes", zoom("realce-antes", (520, 240, 760, 390), 4)), ("depois", zoom("realce-depois", (520, 240, 760, 390), 4))],
        pair("Margem do canal e colunas", "agua-leste-0", (400, 160, 880, 460), 2),
        pair("Canal do leste", "agua-sul-0", (560, 100, 1040, 400), 2),
        pair("Buraco na beira da rocha", "gelo-3", (560, 230, 800, 380), 4),
        pair("Naufrágio e chegada", "lugar-naufragio", (160, 60, 1120, 660), 1),
    ], "espuma-ajustes")
