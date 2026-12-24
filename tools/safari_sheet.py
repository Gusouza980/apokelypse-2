#!/usr/bin/env python3
"""Pranchas do recorte da Zona Safari (S2v), a partir de tools/capture_safari.gd --recorte.
Uso: tools/safari_sheet.py PASTA_DAS_CAPTURAS PASTA_DE_SAIDA [--mapa]
--mapa: safari-mapa.png e safari-cercas.png, com as capturas de capture_safari.gd --mapa. horda-savana.png é a `horda` do
recorte; jogador-antes.png, a mesma cena sem o contorno do jogador, é opcional."""
import sys
from PIL import Image, ImageDraw, ImageFont

SRC, OUT = sys.argv[1], sys.argv[2]
FONT = ImageFont.truetype("DejaVuSans-Bold.ttf", 15)
INK, PAPER, GAP, HEAD = (24, 16, 12), (255, 233, 176), 8, 26


def shot(name, box=None):
    img = Image.open(f"{SRC}/{name}.png").convert("RGB")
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


if "--mapa" in sys.argv:
    MID = (320, 60, 960, 660)
    sheet([
        [("Área 1, savana", shot("mapa-savana")), ("Área 1 com horda", shot("horda-savana"))],
        [("Área 2, beira do lago", shot("mapa-lago")), ("Área 2 com horda", shot("horda-lago"))],
        [("Área 3, mata alta", shot("mapa-mata")), ("Área 3 com horda", shot("horda-mata"))],
        [("Entre a savana e o lago", shot("mapa-entre-savana-lago")), ("Entre o lago e a mata", shot("mapa-entre-lago-mata"))],
        [(t, shot("longe-" + f, MID)) for t, f in [("Longe: acampamento", "acampamento"), ("Baobá", "baoba"), ("Cata-vento", "cata-vento"), ("Jipe", "jipe")]],
        [(t, shot("longe-" + f, MID)) for t, f in [("Matacões", "matacoes"), ("Ossada", "ossada"), ("Curral", "curral"), ("Cupinzeiros", "cupins")]],
    ], "safari-mapa")
    HERD, BAIT, NEAR = (150, 60, 1130, 700), (560, 170, 980, 510), (480, 250, 800, 450)
    rows = [
        [("Antes", shot("cerca-antes", HERD)), ("Aviso", shot("cerca-aviso", HERD))],
        [("A manada bate na cerca", shot("cerca-durante-4", HERD)), ("Tábuas no ar", shot("cerca-durante-6", HERD))],
        [("Depois: destroços até o fim da run", shot("cerca-depois", HERD))],
        [("Isca ao lado do raro", shot("isca-128-0", BAIT)), ("Metade comida", shot("isca-128-1", BAIT)), ("Resto", shot("isca-128-2", BAIT)), ("Atordoado: corpo à vista", shot("isca-128-pedra", BAIT))],
        [("Outro raro, mesma ordem", shot("isca-115-0", BAIT)), ("", shot("isca-115-1", BAIT)), ("", shot("isca-115-2", BAIT)), ("", shot("isca-115-pedra", BAIT))],
    ]
    try:
        big = [(t, shot(f, NEAR).resize((960, 600), Image.NEAREST)) for t, f in [("Jogador na multidão, antes (3x)", "jogador-antes"), ("Depois (3x)", "horda-savana")]]
        rows.insert(3, big)
    except FileNotFoundError:
        pass
    sheet(rows, "safari-cercas")
    sys.exit()

sheet([
    [("Trecho na escala do jogo, sem HUD", shot("lugar-trecho")), ("Com horda e HUD", shot("horda"))],
    [("Torre, cerca e trilha a oeste", shot("lugar-torre")), ("Porteira e barranco ao norte", shot("lugar-barranco"))],
    [("Bebedouro a leste (poça de 1 tile do terreno)", shot("lugar-bebedouro")), ("O mesmo chão num lago grande, fora do trecho", shot("lugar-lago"))],
], "safari-recorte")

RUSTLE = (560, 150, 1200, 510)
RARE = (580, 200, 1000, 480)
sheet([
    [("Capim parado", shot("caca-parado", RUSTLE)), ("Mexendo, 0,4 s (raro a 300 px)", shot("caca-mexendo-24", RUSTLE)), ("0,7 s", shot("caca-mexendo-42", RUSTLE))],
    [("Pastando: dá para capturar", shot("caca-pastando", RARE)), ("Apressado: jogador perto demais", shot("caca-apressado", RARE)), ("Comendo a isca", shot("caca-comendo", RARE)), ("Atordoado pela pedra", shot("caca-atordoado", RARE))],
    [("Manada: aviso, ainda mirando", shot("manada-aviso", (0, 60, 960, 640))), ("Travada: 0,8 s para sair", shot("manada-travada", (0, 60, 960, 640)))],
    [("Passagem", shot("manada-passa-2", (0, 60, 960, 640))), ("Passagem", shot("manada-passa-4", (0, 60, 960, 640)))],
], "safari-recorte-caca")

BODY = (400, 130, 880, 560)
rows = [[(f"{t}: {k}", shot(f"fundo-{f}-{i}", BODY)) for i, k in enumerate(["atrás", "encostado atrás", "na frente"])]
        for t, f in [("Cerca", "cerca"), ("Torre", "torre"), ("Acácia", "acacia")]]
rows.append([("Dentro do capim", shot("fundo-capim-0", BODY)), ("Na trilha, fora do capim", shot("fundo-capim-1", BODY))])
sheet(rows, "safari-recorte-profundidade")
