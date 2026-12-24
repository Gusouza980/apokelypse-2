#!/usr/bin/env python3
"""Pranchas do Ginásio de Olivine (plano docs/plans/2026-12-24-johto.md, J9), a partir de tools/capture_olivine_gym.gd rodado duas
vezes na mesma pasta: sem opção (salão) e com --moves (arena).
Uso: tools/olivine_sheet.py PASTA_DAS_CAPTURAS PASTA_DE_SAIDA"""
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
    [("Chegada: a lanterna com o Ampharos, dois fachos crus e os espelhos", shot("chegada")), ("O facho avisa para onde vai girar: tracejado e setas no aro", shot("aviso"))],
    [("Prévia: o caminho que a luz tomaria, antes de empurrar", shot("previa")), ("Empurrando: os dentes enchem e a seta vira", shot("empurra"))],
    [("Corrente de espelhos com a horda em cima", shot("corrente")), ("Horda cheia, no meio do salão", shot("horda"))],
    [("Aço no facho: brilha, guarda fechada, anuncia o tiro", shot("aco")), ("Fora do facho: guarda aberta (escudo partido)", shot("guarda"))],
    [("Um barco chama: a janela fica marcada", shot("barco")), ("A luz chega à janela", shot("guiado"))],
    [("Virada: a lanterna apaga", shot("apagao")), ("O remédio chega: lanterna forte", shot("remedio"))],
], "olivine-salao", True)

sheet([
    [("Bandeiras", shot("bandeiras", NEAR)), ("Oficina de lentes", shot("oficina", NEAR)), ("Máquinas do giro", shot("maquinas", NEAR)), ("Quarto do faroleiro", shot("quarto", NEAR))],
    [("Sala das cartas", shot("cartas", NEAR)), ("Rouparia de bordo", shot("rouparia", NEAR)), ("Ninho do Ampharos", shot("ninho", NEAR)), ("Doca dos botes", shot("barcos", NEAR))],
    [("Convés da escada", shot("escada", NEAR)), ("Caldeira", shot("caldeira", NEAR)), ("Atrás do espelho", shot("espelho-atras", NEAR)), ("Atrás da lanterna", shot("lanterna-atras", NEAR))],
], "olivine-salas", True)

MOVES = [("ima", "Magneton, Bomba Ímã", 1), ("triangulo", "Magneton, Triângulo Elétrico", 1), ("bola", "Magneton, Bola Elétrica", 2),
    ("rasante", "Skarmory, Rasante de Aço", 1), ("chuva", "Skarmory, Chuva de Penas", 1), ("penas", "Skarmory, Penas que Voltam", 1),
    ("espinhos", "Forretress, Espinhos", 2), ("giro", "Forretress, Giro Rápido", 1), ("casca", "Forretress, Casca Aberta", 1),
    ("cauda", "Steelix, Cauda de Ferro", 1), ("escavar", "Steelix, Escavar", 1), ("abraco", "Steelix, Abraço de Ferro", 2), ("enrolar", "Steelix, Enrolar na Lente", 1)]
rows = [
    [("Cartão", small("cartao")), ("Facho cru: polido, leva menos dano", small("golpe-polido-0"))],
    [("Luz dourada: o calor enche", small("golpe-calor-1")), ("Exposto", small("golpe-calor-2"))],
    [("Enrolado: três espelhos na lanterna", small("golpe-derrete-1")), ("Armadura derretida: Exposto longo", small("golpe-derrete-2"))],
]
for n, t, k in MOVES:
    rows.append([(f"{t}: aviso", small(f"golpe-{n}-0")), (f"{t}: golpe", small(f"golpe-{n}-{k}"))])
sheet(rows, "olivine-arena", True)
