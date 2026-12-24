#!/usr/bin/env python3
"""Pranchas do Torre Sino (plano docs/plans/2026-12-24-johto.md, J13), a partir de tools/capture_bell_tower.gd rodado duas vezes
na mesma pasta: sem opção (mapa) e com --moves (arena e golpes).
Uso: tools/bell_sheet.py PASTA_DAS_CAPTURAS PASTA_DE_SAIDA"""
import sys
from PIL import Image, ImageDraw, ImageFont

SRC, OUT = sys.argv[1], sys.argv[2]
FONT = ImageFont.truetype("DejaVuSans-Bold.ttf", 15)
INK, PAPER, GAP, HEAD = (24, 16, 12), (255, 233, 176), 8, 26
FULL, NEAR = (0, 60, 1280, 660), (320, 150, 960, 550)


def shot(name, box=FULL):
    img = Image.open(f"{SRC}/{name}.png").convert("RGB")
    if img.size != (1280, 720):  # a janela pode abrir maior que o pedido
        img = img.resize((1280, 720), Image.LANCZOS)
    return img.crop(box)


def sheet(rows, name, full=False):
    """rows: lista de filas; cada fila, lista de (legenda, imagem). full: sem reduzir a 256 cores."""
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
    (out if full else out.quantize(256, kmeans=2, dither=Image.Dither.NONE)).save(f"{OUT}/{name}.png", optimize=True)
    print(name, out.size)


sheet([
    [("Pátio dos Bordos: a chegada", shot("chegada")), ("A escada, já aberta", shot("escada"))],
    [("Salão das Penas", shot("salao")), ("O Grande Sino do salão", shot("salao-oeste"))],
    [("Mirante do Arco-Íris", shot("mirante")), ("O altar e o último Grande Sino", shot("altar"))],
    [("Atrás do bordo: aparece através", shot("atras-bordo", NEAR)), ("Atrás do sino", shot("atras-sino", NEAR)), ("A mata, atrás do muro", shot("oeste", (0, 90, 640, 490))), ("O canto leste do pátio", shot("escada", (640, 90, 1280, 490)))],
], "bell-torre")
sheet([
    [("Perto de um sino: a ordem em que os outros vão tocar", shot("previa")), ("O primeiro toca", shot("corrente-a"))],
    [("A onda acorda o segundo", shot("corrente-b")), ("E o terceiro", shot("corrente-c"))],
    [("O Grande Sino acorda e abre a escada", shot("grande")), ("A corrente no salão", shot("salao-corrente"))],
    [("A sombra do Ho-Oh chega", shot("sombra")), ("Um sino em fogo sagrado", shot("fogo"))],
], "bell-sinos")
sheet([
    [("Horda cheia no pátio", shot("horda"))], [("Horda cheia no salão", shot("horda-salao"))], [("Horda cheia no mirante", shot("horda-mirante"))],
], "bell-horda")
# bell-arena.png e bell-entrada.png (desenho final) saem de tools/bell_top_sheet.py, com tools/capture_bell_top.gd.
KIT = [("penas", "Penas do Arco-Íris", 0, 2), ("fogo", "Fogo Sagrado", 0, 2), ("voo", "Voo Dourado", 0, 1), ("carrilhao", "Carrilhão", 0, 2),
       ("cinza", "Cinza Sagrada", 0, 2), ("ceu", "Ataque do Céu", 0, 2), ("arco-iris", "Caminho do Arco-Íris (fúria)", 0, 1)]
sheet([[(f"{n}: aviso", shot(f"golpe-{k}-{a}")), (f"{n}: golpe", shot(f"golpe-{k}-{b}"))] for k, n, a, b in KIT], "bell-golpes")
