#!/usr/bin/env python3
"""Pranchas da Torre Queimada (plano docs/plans/2026-12-24-johto.md, J6), a partir de tools/capture_burned_tower.gd rodado quatro
vezes na mesma pasta: sem opção (salão, porão, caçada) e com --moves=0, 1 e 2 (as três lutas).
Uso: tools/burned_sheet.py PASTA_DAS_CAPTURAS PASTA_DE_SAIDA"""
import sys
from PIL import Image, ImageDraw, ImageFont

SRC, OUT = sys.argv[1], sys.argv[2]
FONT = ImageFont.truetype("DejaVuSans-Bold.ttf", 15)
INK, PAPER, GAP, HEAD = (24, 16, 12), (255, 233, 176), 8, 26
FULL, NEAR = (0, 60, 1280, 660), (320, 150, 960, 550)


def shot(name, box=FULL):
    return Image.open(f"{SRC}/{name}.png").convert("RGB").crop(box)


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
    (out if full else out.quantize(256, dither=Image.Dither.NONE)).save(f"{OUT}/{name}.png", optimize=True)
    print(name, out.size)


sheet([
    [("Chegada, sob o teto aberto", shot("chegada")), ("Horda cheia em volta de um buraco", shot("horda"))],
    [("Galeria das estátuas", shot("estatuas")), ("O telhado que caiu", shot("telhado"))],
    [("A escadaria que não leva a nada", shot("escadaria")), ("Sala dos biombos", shot("biombos"))],
    [("O piso queimado racha", shot("rachado", NEAR)), ("Afunda, com a horda em cima", shot("afunda", NEAR)), ("E cede", shot("buraco", NEAR)), ("Atrás da viga: aparece através", shot("poste-atras", NEAR))],
    [("Atrás do telhado", shot("atras", NEAR)), ("Na frente dele", shot("frente", NEAR)), ("Atrás da viga caída", shot("caida-atras", NEAR)), ("Viga ao sul, na frente", shot("viga-sul", NEAR))],
], "burned-torre")
sheet([
    [("Porão: as três dormem", shot("porao")), ("Qualquer rampa sobe", shot("rampa"))],
], "burned-porao")
sheet([
    [("Andar contra a viga a empurra: a faixa se marca", shot("viga")), ("Ela cai e fecha o portal", shot("fecha"))],
    [("Raikou: rota acesa, vigas úteis em amarelo", shot("raikou")), ("Entei deixa chamas", shot("entei"))],
    [("Suicune deixa gelo", shot("suicune")), ("Com a horda cheia", shot("caca-horda"))],
    [("Encurralado: a marca é sua", shot("encurralado"))],
], "burned-cacada")
KITS = [("Raikou", [("presas", "Presas de Trovão", 0, 1), ("lancas", "Lanças do Temporal", 0, 1), ("esferas", "Esferas Estáticas", 1, 2), ("corrente", "Corrente nas Vigas", 0, 1), ("anel", "Anel do Trovão", 0, 1), ("corrida", "Corrida da Tempestade", 0, 2)]),
        ("Entei", [("magma", "Investida de Magma", 0, 1), ("erupcao", "Erupção", 0, 1), ("fendas", "Fendas de Lava", 0, 1), ("sagrado", "Fogo Sagrado", 0, 1), ("queima", "Queima das Vigas", 0, 2), ("cataclismo", "Cataclismo", 0, 1)]),
        ("Suicune", [("crista", "Crista da Aurora", 1, 2), ("espinhos", "Lanças de Gelo", 0, 1), ("vento", "Vento Norte", 0, 1), ("redemoinhos", "Redemoinhos", 0, 1), ("geada", "Geada nas Vigas", 0, 1), ("roda", "Roda de Cristal", 0, 1)])]
for k, (who, moves) in enumerate(KITS):
    rows = [[("Cartão (provisório)", shot(f"cartao{k}")), ("Arena provisória", shot(f"arena{k}"))]]
    rows.append([("Viga caindo em cima dela", shot(f"golpe-viga{k}-0")), ("Presa: Exposta", shot(f"golpe-viga{k}-2"))])
    for n, t, a, b in moves:
        rows.append([(f"{t}: aviso", shot(f"golpe-{n}-{a}")), (f"{t}: golpe", shot(f"golpe-{n}-{b}"))])
    sheet(rows, f"burned-{who.lower()}")
