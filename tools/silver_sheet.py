#!/usr/bin/env python3
"""Pranchas do Monte Prateado (plano docs/plans/2026-12-24-johto.md, J15), a partir de tools/capture_mt_silver.gd rodado três vezes na
mesma pasta: sem opção (subida), com --intro (entrada) e com --moves (arena).
Uso: tools/silver_sheet.py PASTA_DAS_CAPTURAS PASTA_DE_SAIDA"""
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
    (out.quantize(256, kmeans=0, dither=Image.Dither.FLOYDSTEINBERG) if full else out.quantize(256, dither=Image.Dither.NONE)).save(f"{OUT}/{name}.png", optimize=True)
    print(name, out.size)


sheet([
    [("Mata nevada, no pé", shot("mata")), ("O rastro quase fechado: a seta de ouro mostra a pegada que falta", shot("mata-rastro"))],
    [("A placa desce e leva quem estava em cima", shot("mata-placa")), ("Neve do pinheiro: sombra e cantos que fecham", shot("mata-neve"))],
    [("Gruta de prata: estalactites em fila", shot("gruta-queda")), ("A placa chama as estalactites de cima", shot("gruta-placa"))],
    [("Encosta aberta: a rajada vai apagar as pegadas", shot("encosta-rajada")), ("Avalanche anunciada: saia da faixa ou pise na rocha", shot("encosta-aviso"))],
    [("Avalanche", shot("encosta-avalanche")), ("Cume: ninguém, só as pegadas de quem subiu antes", shot("cume"))],
], "silver-trechos", True)

sheet([
    [("Horda cheia na mata", shot("mata-horda")), ("Horda cheia na gruta", shot("gruta-horda"))],
    [("Horda cheia na encosta", shot("encosta-horda")), ("A passagem para o acampamento abre", shot("passagem"))],
    [("Acampamento: leve uma coisa só", shot("acampamento")), ("O segundo, com outras ofertas", shot("acampamento-2"))],
    [("Atrás de um pinheiro", shot("atras-pinheiro", NEAR)), ("Atrás de uma coluna", shot("atras-coluna", NEAR)), ("Atrás de uma laje", shot("atras-laje", NEAR)), ("A beira do cume", shot("cume-borda", NEAR))],
], "silver-horda", True)

FILM = (0, 0, 1280, 720)
sheet([
    [("A câmera segue as pegadas", shot("entrada-40", FILM)), ("Os flocos param no ar", shot("entrada-150", FILM))],
    [("O Pikachu ouve primeiro", shot("entrada-185", FILM)), ("Ele se vira", shot("entrada-230", FILM))],
    [("Não diz nada", shot("entrada-262", FILM)), ("O nome, sem frase", shot("entrada-330", FILM))],
], "silver-entrada", True)

MOVES = [("corpo", "Snorlax, Corpo Pesado", 1), ("engolir", "Snorlax, Engolir", 2), ("descanso", "Snorlax, Descanso", 1),
    ("cancao", "Lapras, Canção", 1), ("surfar", "Lapras, Surfar", 1), ("agulhas", "Lapras, Agulhas de Gelo", 1),
    ("cipo", "Venusaur, Chicote de Cipó", 1), ("sementes", "Venusaur, Semente Sanguessuga", 2), ("sol", "Venusaur, Raio Solar", 2), ("canhoes", "Blastoise, Canhões Duplos", 1),
    ("casco", "Blastoise, Casco Giratório", 1), ("geiseres", "Blastoise, Gêiseres", 1), ("mergulho", "Charizard, Mergulho em Chamas", 2), ("varredura", "Charizard, Lança-chamas", 1),
    ("roda", "Charizard, Círculo de Fogo", 1), ("laco", "Pikachu, Laço Relâmpago", 2), ("pegadas", "Pikachu, Raio nas Pegadas", 1), ("volt", "Pikachu, Volt Tackle", 1),
    ("cauda", "Pikachu, Cauda de Ferro", 1), ("tempestade", "Pikachu, Tempestade do Cume", 0)]
rows = [[("A placa por baixo do Pokémon: golpe cortado e Exposto", small("golpe-placa-0")), ("Na rocha à mostra o raio se perde", small("golpe-aterrado-0"))]]
for n, t, k in MOVES:
    rows.append([(f"{t}: aviso", small(f"golpe-{n}-{1 if n == 'tempestade' else 0}")), (f"{t}: golpe", small(f"golpe-{n}-{k}"))])
# Duas pranchas: numa só passaria de 5200 px de altura.
sheet(rows[:11], "silver-arena-1", True)
sheet(rows[11:], "silver-arena-2", True)
