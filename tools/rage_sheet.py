#!/usr/bin/env python3
"""Pranchas do Lago da Fúria (plano docs/plans/2026-12-24-johto.md, J10), a partir de tools/capture_lake_of_rage.gd rodado duas vezes
na mesma pasta: sem opção (mapa) e com --moves (entrada, arena e golpes).
Uso: tools/rage_sheet.py PASTA_DAS_CAPTURAS PASTA_DE_SAIDA"""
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
    [("Chegada, na baixa", shot("chegada")), ("O mesmo lugar, na cheia", shot("chegada-cheia"))],
    [("Cemitério de barcos: a primeira antena", shot("barcos")), ("Na cheia, tudo debaixo d'água", shot("barcos-cheia"))],
    [("Acampamento da Equipe Rocket", shot("rocket")), ("Na cheia", shot("rocket-cheia"))],
    [("Pinheiros afogados", shot("pinheiros")), ("A vila que o lago engoliu", shot("vila"))],
], "rage-lago")
sheet([
    [("Vai subir: as listras vão alagar até a linha", shot("barcos-aviso")), ("O mesmo, com a horda em cima", shot("horda-aviso"))],
    [("Quem ficou é levado ao seco", shot("onda")), ("Vai baixar: os pontos vão secar", shot("desce"))],
    [("Horda cheia na baixa", shot("horda")), ("Horda cheia na cheia: quem nada, nada", shot("horda-cheia"))],
    [("Desligando a antena", shot("desliga")), ("Desligada", shot("desligada"))],
    [("Atrás da cabana: aparece através", shot("atras", NEAR)), ("Atrás do barco", shot("atras-barco", NEAR)), ("Os cais na cheia", shot("cais", NEAR)), ("A margem e a mata", shot("margem", NEAR))],
], "rage-mare")
ALL = (0, 0, 1280, 720)
sheet([
    [("A chuva para; sobra um Magikarp", shot("entrada-0", ALL)), ("O vulto cresce na poça", shot("entrada-1", ALL))],
    [("Ele sai", shot("entrada-2", ALL)), ("O rugido traz a chuva de volta", shot("entrada-3", ALL))],
], "rage-entrada")
sheet([
    [("Arena na baixa", shot("golpe-arena-baixa-0")), ("Vai subir", shot("golpe-arena-aviso-0"))],
    [("Cheia: ele nada no fosso", shot("golpe-arena-cheia-0")), ("Vai baixar", shot("golpe-arena-desce-0"))],
    [("Encalhou: Exposto", shot("golpe-encalha-0")), ("A pedra corta o jato", shot("golpe-jato-pedra-0"))],
], "rage-arena")
KIT = [("jato", "Hidro Bomba", 0, 1), ("boca", "Mandíbulas", 0, 1), ("cauda", "Cauda de Água", 0, 2), ("redemoinho", "Redemoinhos (só na cheia)", 0, 1),
       ("dragao", "Fúria do Dragão", 0, 1), ("salto", "Salto do Lago", 2, 3), ("raio", "Hiper Raio (fúria)", 0, 2)]
sheet([[(f"{t}: aviso", shot(f"golpe-{n}-{a}")), (f"{t}: golpe", shot(f"golpe-{n}-{b}"))] for n, t, a, b in KIT], "rage-golpes", True)
