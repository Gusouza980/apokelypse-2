#!/usr/bin/env python3
"""Pranchas do Ginásio de Ecruteak (plano docs/plans/2026-12-24-johto.md, J7), a partir de tools/capture_ecruteak_gym.gd rodado três
vezes na mesma pasta: sem opção (mapa), com --arena e com --moves.
Uso: tools/ecruteak_sheet.py PASTA_DAS_CAPTURAS PASTA_DE_SAIDA"""
import sys
from PIL import Image, ImageDraw, ImageFont

SRC, OUT = sys.argv[1], sys.argv[2]
FONT = ImageFont.truetype("DejaVuSans-Bold.ttf", 15)
INK, PAPER, GAP, HEAD = (24, 19, 44), (240, 226, 196), 8, 26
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
    [("Chegada: no escuro, o chão falso tem tábuas atravessadas e névoa", shot("chegada")), ("Acendeu: a luz desfaz a ilusão", shot("acesa"))],
    [("Horda cheia, no escuro", shot("horda-escuro")), ("Na luz, quem flutua sobre o buraco cai", shot("horda-luz"))],
    [("As tábuas racham antes de ceder", shot("rachadura", NEAR)), ("Quem fica em cima cai: 8% da vida e volta ao piso firme", shot("queda", NEAR)), ("Vela na mão", shot("mao", NEAR)), ("Abrindo", shot("abrindo", NEAR))],
    [("Vela na mão, com a horda", shot("mao-horda")), ("Mudança de cena: onde o biombo vai parar e o que vai virar falso", shot("aviso"))],
    [("A troca: o vento apaga as de longe", shot("troca")), ("O cofre dos camarins, com a vela na mão", shot("cofre"))],
    [("Palco", shot("palco")), ("Camarins das máscaras", shot("camarins"))],
    [("Sala dos tambores", shot("tambores")), ("Casa de chá", shot("cha"))],
    [("Oficina dos bonecos", shot("bonecos")), ("Lanternas", shot("lanternas"))],
    [("Figurinos", shot("figurinos")), ("Saguão", shot("saguao"))],
    [("Atrás do biombo", shot("atras-biombo", NEAR)), ("Atrás dos quimonos", shot("atras-kimono", NEAR)), ("Atrás do castiçal", shot("atras-castical", NEAR)), ("Atrás dos bonecos", shot("atras-boneco", NEAR))],
], "ecruteak-mapa")

MOVES = [("canto", "Canto Lúgubre", 0, 2), ("perolas", "Colar de Pérolas", 0, 2), ("fogo", "Fogo-Fátuo", 0, 2), ("maos", "Mãos no Escuro", 0, 2),
    ("cortina", "Cortina Fantasma", 1, 2), ("investida", "Investida Sombria", 0, 2), ("gema", "Gema Poderosa", 0, 2), ("garra", "Garra Sombria", 0, 1),
    ("emboscada", "Emboscada", 0, 2), ("bola", "Bola Sombria", 0, 2), ("sorriso", "Sorriso", 0, 2), ("sombras", "Teatro de Sombras", 0, 1)]
MOVE = (320, 100, 960, 470)
rows = [
    [("Cartão", shot("cartao")), ("Três velas acesas mostram três alçapões", shot("golpe-alcapao-0"))],
    [("Mergulho na Sombra: a sombra persegue e as mãos sobem", shot("golpe-mergulho-1")), ("Acender a vela com a sombra perto a arranca do chão", shot("golpe-mergulho-luz-1"))],
    [("Quatro velas: Exposto; elas se apagam", shot("golpe-velas-1")), ("Beira norte", shot("arena-norte"))],
]
for k in range(0, len(MOVES), 2):
    rows.append([(f"{t}: {w}", shot(f"golpe-{n}-{i}", MOVE)) for n, t, a, b in MOVES[k:k + 2] for i, w in ((a, "antes"), (b, "golpe"))])
sheet(rows, "ecruteak-arena")
