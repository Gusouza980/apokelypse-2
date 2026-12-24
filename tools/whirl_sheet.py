#!/usr/bin/env python3
"""Pranchas do Ilhas Redemoinho (plano docs/plans/2026-12-24-johto.md, J14), a partir de tools/capture_whirl_islands.gd rodado duas vezes
na mesma pasta: sem opção (mapa), com --moves (arena e golpes) e com --intro (a entrada).
Uso: tools/whirl_sheet.py PASTA_DAS_CAPTURAS PASTA_DE_SAIDA [prancha...] (sem nomes: todas; ex.: whirl-entrada whirl-arena)"""
import sys
from PIL import Image, ImageDraw, ImageFont

SRC, OUT, ONLY = sys.argv[1], sys.argv[2], sys.argv[3:]
FONT = ImageFont.truetype("DejaVuSans-Bold.ttf", 15)
INK, PAPER, GAP, HEAD = (24, 16, 12), (255, 233, 176), 8, 26
FULL, NEAR, MID, WIDE = (0, 60, 1280, 660), (320, 150, 960, 550), (216, 110, 1064, 610), (0, 0, 1280, 720)


def shot(name, box=FULL):
    return Image.open(f"{SRC}/{name}.png").convert("RGB").crop(box)


def sheet(make, name, full=False):
    """make() devolve as filas; cada fila, lista de (legenda, imagem). full: sem reduzir a 256 cores."""
    if ONLY and name not in ONLY:
        return
    rows = make()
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


sheet(lambda: [
    [("Boca do Mar: a chegada", shot("boca")), ("Ossário", shot("ossario"))],
    [("Templo", shot("templo")), ("Cascatas", shot("cascatas"))],
    [("Medusas", shot("medusas")), ("Algas", shot("algas"))],
    [("Conchas, com o baú", shot("conchas")), ("Uma galeria", shot("galeria"))],
], "whirl-mapa", True)
sheet(lambda: [
    [("O símbolo é a gruta aonde ele leva", shot("cascatas")), ("Perdendo força: contagem em volta", shot("perde"))],
    [("Parado: não leva; o símbolo é o próximo", shot("parado")), ("A pena gira no redemoinho", shot("pena"))],
    [("Levado", shot("pega")), ("Chegou, com a pena", shot("chega"))],
    [("Vai alagar: linhas correm para fora", shot("alaga")), ("Alagada", shot("alagada"))],
    [("A corrente leva para fora, sem dano", shot("corrente")), ("Atrás da coluna: aparece através", shot("atras"))],
], "whirl-redemoinhos", True)
sheet(lambda: [
    [("Horda cheia junto do redemoinho", shot("horda")), ("Aviso de alagar com a horda em cima", shot("horda-aviso"))],
    [("Horda cheia na Boca, na tempestade", shot("horda-boca")), ("A Boca na tempestade", shot("tempestade"))],
], "whirl-horda")
KIT = [("aero", "Aeroblasto", 0, 1), ("penas", "Penas de Prata", 0, 1), ("mergulho", "Mergulho do Abismo", 1, 3), ("ressaca", "Ressaca", 0, 2),
       ("canto", "Canto do Abismo", 0, 1), ("trombas", "Trombas d'Água", 0, 1), ("olho", "Olho da Tempestade (fúria)", 1, 2)]
BEATS = ["0,9 s: as bolhas param no ar", "2,0 s: o canto corre pelo chão", "3,3 s: as medusas apagam, uma a uma", "4,6 s: escuro; os redemoinhos param",
         "5,3 s: voltam girando ao contrário", "6,5 s: as penas apanhadas respondem", "7,3 s: a sombra entra pelo sul", "7,9 s: maior que a tela; apaga cada luz",
         "8,8 s: ele desce onde ela saiu", "9,4 s: pousa", "9,75 s: um bater de asas", "10,5 s: a luz volta; a placa", "11,9 s: a câmera volta"]


def arena_rows():
    rows = [
        [("O Leito do Guardião: as penas gravadas, os canais e os quatro redemoinhos", shot("golpe-leito-0")), ("Beira norte: a parede do poço, com as medusas por trás", shot("golpe-beira-norte-0"))],
        [("Fase final: a tempestade desce (frio, chuva, canais acesos)", shot("golpe-furia-0")), ("Fase final na beira: a parede roda e a espuma avança", shot("golpe-beira-furia-0"))],
        [("Ressaca: aviso", shot("golpe-ressaca-0")), ("Ressaca que vem de lado: a onda vista de cima", shot("golpe-ressaca-2"))],
    ]
    cells = [("Beira sul: só peças baixas", shot("golpe-beira-sul-0", MID)), ("Beira leste", shot("golpe-beira-leste-0", MID)), ("A pena na água: a gravada pulsa", shot("golpe-pena-0", MID))]
    for n, t, a, b in KIT:
        if n != "ressaca":
            cells += [(f"{t}: aviso", shot(f"golpe-{n}-{a}", MID)), (f"{t}: golpe", shot(f"golpe-{n}-{b}", MID))]
    cells += [("O Aeroblasto volta nele", shot("golpe-aero-volta-1", MID)), ("O redemoinho pega o Mergulho", shot("golpe-mergulho-preso-0", MID)), ("Chegada", shot("golpe-arena-0", MID))]
    return rows + [cells[i:i + 3] for i in range(0, len(cells), 3)]


def intro_rows():
    cells = [(BEATS[i], shot("entrada-%02d" % i, (0, 20, 1280, 700))) for i in range(1, 13)]
    return [cells[i:i + 2] for i in range(0, len(cells), 2)]


sheet(intro_rows, "whirl-entrada", True)
sheet(arena_rows, "whirl-arena", True)
sheet(lambda: [[(f"{t}: aviso", shot(f"golpe-{n}-{a}")), (f"{t}: golpe", shot(f"golpe-{n}-{b}"))] for n, t, a, b in KIT], "whirl-golpes", True)
