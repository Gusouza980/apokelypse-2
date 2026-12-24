#!/usr/bin/env python3
"""Pranchas da entrada do Ho-Oh e do Terraço das Sete Cores (plano docs/plans/2026-12-24-johto.md, "J13 (entrada e arena)"), a
partir de tools/capture_bell_top.gd.
Uso: tools/bell_top_sheet.py PASTA_DAS_CAPTURAS PASTA_DE_SAIDA"""
import sys
from PIL import Image, ImageDraw, ImageFont

SRC, OUT = sys.argv[1], sys.argv[2]
FONT = ImageFont.truetype("DejaVuSans-Bold.ttf", 15)
INK, PAPER, GAP, HEAD = (24, 16, 12), (255, 233, 176), 8, 26
TILE = (852, 480)


def shot(name, crop=None):
    img = Image.open(f"{SRC}/{name}.png").convert("RGB")
    if img.size != (1280, 720):  # a janela pode abrir maior que o pedido
        img = img.resize((1280, 720), Image.LANCZOS)
    if crop:
        return img.crop(crop)
    return img.resize(TILE, Image.LANCZOS)


def sheet(rows, name):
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
    # 256 cores com difusão: as pranchas ficam em ~1/4 do tamanho sem perder a leitura das sete cores.
    out.quantize(256, method=Image.Quantize.MEDIANCUT, kmeans=2, dither=Image.Dither.FLOYDSTEINBERG).save(f"{OUT}/{name}.png", optimize=True)
    print(name, out.size)


def rows_of(items, n=3):
    return [items[i:i + n] for i in range(0, len(items), n)]


ENTRADA = ["0,5 s: o terraço, a pedra ainda sem cor", "1,5 s: os seis sinos tocam sozinhos, em roda", "3,5 s: ao norte, os Grandes Sinos acordados respondem",
           "4,4 s: de trás da Torre Queimada, o risco de ouro e o fio das sete cores", "5,2 s: três luzes na ruína, as bestas correm nas nuvens",
           "7,0 s: a Asa Arco-Íris cai no sol de bronze", "7,9 s: o arco-íris nasce no piso, anel por anel", "8,9 s: ele desce quando o violeta chega à beira",
           "9,6 s: pousa: as folhas abrem em roda, o arco sobe", "10,4 s: a placa (dourados os Grandes Sinos acordados)", "11,8 s: a câmera volta ao jogador"]
if __name__ == "__main__":
    sheet(rows_of([(t, shot("entrada-%02d" % i)) for i, t in enumerate(ENTRADA)]), "bell-entrada")
    NEAR = (320, 160, 960, 520)
    ARENA = [("O Terraço das Sete Cores", "arena-0"), ("Fase final: os filetes acendem, do meio para fora", "furia-1"), ("Fase final, inteira", "furia-2"),
             ("A beira norte: os Grandes Sinos (dois acordados)", "norte-0"), ("A noroeste, a Torre Queimada", "oeste-0"), ("A beira sul: a testa de laca e o telhado", "sul-0"),
             ("Fase final, ao norte: o sol se pôs", "furia-norte-0"), ("Fase final, ao sul: o arco-íris rodeia a torre", "furia-sul-0"),
             ("Corrente de sinos: segunda onda", "sinos-0"), ("Terceira onda", "sinos-1"), ("Penas do Arco-Íris: aviso", "penas-0"),
             ("Penas: golpe", "penas-1"), ("Fogo Sagrado: aviso", "fogo-0"), ("Fogo Sagrado: golpe", "fogo-1"),
             ("Voo Dourado: aviso", "voo-0"), ("Voo Dourado: golpe", "voo-1"), ("Carrilhão: aviso", "carrilhao-0"),
             ("Carrilhão: golpe", "carrilhao-1"), ("Cinza Sagrada: aviso", "cinza-0"), ("Cinza Sagrada: as bestas", "cinza-1"),
             ("Ataque do Céu: aviso", "ceu-0"), ("Ataque do Céu: golpe", "ceu-1"), ("Fase final: Fogo Sagrado", "furia-fogo-0"),
             ("Fase final: Ataque do Céu", "furia-ceu-0"), ("Caminho do Arco-Íris: aviso", "arco-iris-0"), ("Caminho do Arco-Íris: em chamas", "arco-iris-1"),
             ("Caminho do Arco-Íris: girando", "arco-iris-2")]
    tiles = [(t, shot(n)) for t, n in ARENA]
    rows = rows_of(tiles)
    rows.append([("De perto, escala do jogo: o piso e o estrado", shot("arena-0", (280, 180, 920, 540))), ("O sol de bronze", shot("arena-0", (400, 80, 880, 440))),
                 ("As lótus do Caminho", shot("arco-iris-1", (700, 300, 1280, 660))), ("Balaústre com sininho de vento e a beira", shot("leste-0", (640, 180, 1280, 540)))])
    sheet(rows, "bell-arena")
