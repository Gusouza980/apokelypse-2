#!/usr/bin/env python3
"""Pranchas do Ginásio de Blackthorn (plano docs/plans/2026-12-24-johto.md, J12), a partir de tools/capture_blackthorn_gym.gd rodado duas
vezes na mesma pasta: sem opção (salão) e com --moves (arena).
Uso: tools/blackthorn_sheet.py PASTA_DAS_CAPTURAS PASTA_DE_SAIDA"""
import sys
from PIL import Image, ImageDraw, ImageFont

SRC, OUT = sys.argv[1], sys.argv[2]
FONT = ImageFont.truetype("DejaVuSans-Bold.ttf", 15)
INK, PAPER, GAP, HEAD = (12, 16, 34), (255, 233, 176), 8, 26
FULL, NEAR = (0, 60, 1280, 660), (320, 150, 960, 550)


def shot(name, box=FULL):
    img = Image.open(f"{SRC}/{name}.png").convert("RGB")
    if img.width != 1280:  # a janela pode ter aberto maior
        img = img.resize((1280, 720), Image.Resampling.LANCZOS)
    return img.crop(box)


def small(name):
    return shot(name).resize((896, 420), Image.Resampling.LANCZOS)


def sheet(rows, name, full=False):
    """rows: lista de filas; cada fila, lista de (legenda, imagem). full: 256 cores com pontilhado."""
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
    [("Chegada: o santuário no meio, oito bacias em volta", shot("chegada")), ("Horda cheia, no meio do salão", shot("horda"))],
    [("Aviso da troca: casca na lava, bolhas na água, selos dos dois", shot("aviso")), ("Choque: por 1,4 s a bacia é rocha firme", shot("casca"))],
    [("Pisando na laje: a estátua cospe a lava da bacia", shot("jato-lava")), ("O mesmo com água", shot("jato-agua"))],
    [("Dragões banhados: selo do elemento e tiro anunciado", shot("dragoes")), ("Ovo acordado: falta a chama ou a gota", shot("ovo"))],
    [("Nasceu", shot("nasceu")), ("Virada: a maré corre em volta, uma bacia por vez", shot("virada"))],
], "blackthorn-salao", True)

sheet([
    [("Assento da Clair", shot("assento", NEAR)), ("Berçário", shot("bercario", NEAR)), ("Capas do clã", shot("capas", NEAR)), ("Portão", shot("portao", NEAR))],
    [("Lagoa", shot("lagoa", NEAR)), ("Canto do salão", shot("canto", NEAR)), ("Estátua do norte", shot("norte", NEAR)), ("Bacias do santuário", shot("anel", NEAR))],
    [("Atrás da estátua", shot("estatua-atras", NEAR)), ("Atrás do ninho", shot("ninho-atras", NEAR)), ("Atrás do santuário", shot("santuario-atras", NEAR)), ("Atrás da coluna", shot("coluna-atras", NEAR))],
], "blackthorn-salas", True)

MOVES = [("bocarra", "Gyarados, Bocarra", 1), ("barbatanas", "Gyarados, Maré de Barbatanas", 1), ("furia", "Gyarados, Fúria do Dragão", 1),
    ("rasante", "Charizard, Rasante em Chamas", 1), ("roda", "Charizard, Roda de Fogo", 1), ("garras", "Charizard, Garras do Céu", 1),
    ("laco", "Dragonair, Laço da Serpente", 1), ("perolas", "Dragonair, Pérolas do Dragão", 1), ("cometa", "Dragonair, Cometa Dracônico", 1),
    ("tufao", "Kingdra, Tufão de Dragão", 1), ("canhao", "Kingdra, Canhão das Marés", 1), ("escamas", "Kingdra, Escamas Cortantes", 1), ("dois-dragoes", "Kingdra, Dois Dragões", 2)]
rows = [
    [("Jato do outro elemento: corta o golpe e racha a armadura", small("golpe-certo-1")), ("Troca com ele dentro da bacia: Exposto", small("golpe-choque-2"))],
]
for n, t, k in MOVES:
    rows.append([(f"{t}: aviso", small(f"golpe-{n}-0")), (f"{t}: golpe", small(f"golpe-{n}-{k}"))])
# Duas pranchas: numa só passaria de 5200 px de altura.
sheet(rows[:7], "blackthorn-arena-1", True)
sheet(rows[7:], "blackthorn-arena-2", True)
