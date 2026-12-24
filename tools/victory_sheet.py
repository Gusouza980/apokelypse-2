#!/usr/bin/env python3
"""Pranchas da Estrada Vitória (S4v), a partir de tools/capture_victory_road.gd --recorte (todos os grupos, mais mapa e selos):
estrada-mapa (os três salões), estrada-portas (portas, salas, parede, poeira, entulho), estrada-selos (ícones e o pino em Kanto) e
estrada-recorte-profundidade. A estrada-recorte é o trecho como foi aprovado e não se refaz.
Uso: tools/victory_sheet.py PASTA_DAS_CAPTURAS PASTA_DE_SAIDA"""
import sys
from PIL import Image, ImageDraw, ImageFont

SRC, OUT = sys.argv[1], sys.argv[2]
FONT = ImageFont.truetype("DejaVuSans-Bold.ttf", 15)
INK, PAPER, GAP, HEAD = (24, 16, 12), (255, 233, 176), 8, 26


def shot(name, box=None, k=1):
    img = Image.open(f"{SRC}/{name}.png").convert("RGB")
    img = img.crop(box) if box else img
    return img.resize((img.width * k, img.height * k), Image.NEAREST)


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


def hall(h):
    """Planta de um salão: os 12 pedaços do grupo `mapa`, a 1 px de tela por px de arte."""
    out = Image.new("RGB", (900 * 2 + 1280, 640 * 3 + 720))
    for j in range(4):
        for i in range(3):
            out.paste(shot(f"mapa-{h}-{j}-{i}"), (i * 900, j * 640))
    return out.resize((out.width // 2, out.height // 2), Image.NEAREST)


sheet([
    [("Primeiro salão: cinza", hall(0)), ("Segundo salão: ferrugem, a crista com a fenda e a volta larga", hall(1)), ("Terceiro salão: carvão, lava e o sinal dele", hall(2))],
    [(t, shot(f"horda-{f}")) for t, f in [("Com horda: chegada", "chegada"), ("a fenda", "fenda"), ("a volta larga", "volta")]],
    [(t, shot(f"horda-{f}")) for t, f in [("o lago de lava", "lago"), ("o pouso", "pouso"), ("o fim da via", "norte")]],
], "estrada-mapa")

DOOR, WALL, WIDE, CROWD = (460, 20, 860, 300), (440, 150, 840, 390), (240, 0, 1040, 540), (280, 0, 1000, 540)
sheet(
    [[(f"{t}: fechada", shot(f"porta-{f}-fechada", DOOR)), ("abrindo", shot(f"porta-{f}-1", DOOR)), ("abrindo", shot(f"porta-{f}-3", DOOR)), ("aberta", shot(f"porta-{f}-aberta", DOOR))]
        for t, f in [("Lutador", "lutador"), ("Fogo", "fogo"), ("Terra", "terra")]] + [
    [("Pedra: fechada", shot("porta-pedra-fechada", DOOR)), ("Pedra: aberta", shot("porta-pedra-aberta", DOOR)), ("Saída do norte", shot("saida-2", DOOR)), ("Sala do eco", shot("eco-0", DOOR))],
    [("Sala da Pedra", shot("sala-0", CROWD)), ("Duelo na sala do Lutador", shot("duelo", CROWD)), ("Sala do Fogo", shot("sala-2", CROWD))],
    [("Duelo na sala do Fogo", shot("duelo-2", CROWD)), ("Sala da Terra", shot("sala-3", CROWD)), ("Duelo na sala da Terra", shot("duelo-3", CROWD))],
    [("Parede: parada", shot("parede-0", WALL)), ("o primeiro empurrão", shot("parede-1", WALL)), ("um terço", shot("parede-2", WALL)), ("metade", shot("parede-3", WALL))],
    [("quase", shot("parede-4", WALL)), ("quase", shot("parede-5", WALL)), ("aberta", shot("parede-6", WALL))],
    [("Desabamento: aviso do teto", shot("poeira-aviso", WIDE)), ("A frente sobe (fere da crista para baixo)", shot("poeira-3", (240, 180, 1040, 720)))],
    [("Dentro da poeira", shot("poeira-dentro", (240, 180, 1040, 720))), ("O entulho, com a poeira assentada", shot("entulho", (240, 180, 1040, 720)))],
    [("Primeiro salão soterrado, visto do segundo", shot("soterrado", (240, 180, 1040, 720))), ("Segundo salão soterrado, visto do terceiro", shot("soterrado2", (240, 180, 1040, 720)))],
], "estrada-portas")

sheet([
    [("O pino da Estrada Vitória em Kanto", shot("kanto-2", (24, 110, 324, 380), 2)), ("Painel com um selo", shot("kanto-painel-1", (880, 76, 1264, 616))), ("com os três", shot("kanto-painel-2", (880, 76, 1264, 616)))],
    [(t, shot(f"selo-{f}")) for t, f in [("Colmeia", "seal_hive"), ("Dança da Lua", "seal_moon"), ("Marowak", "seal_ghost"), ("Cartão da Usina", "plant_card"), ("Carta das Marés", "tide_chart"), ("Dentes de Ouro", "gold_teeth")]],
], "estrada-selos")

NEAR = (520, 270, 760, 450)
sheet([[(f"{t}: {w}", shot(f"fundo-{f}-{k}", NEAR, 2)) for k, w in [(0, "atrás, longe"), (1, "atrás, perto"), (2, "na frente")]] for t, f in [
    ("Estátua", "estatua"), ("Estandarte", "estandarte"), ("Ardósia", "ardosia"), ("Marco", "marco"), ("Braseiro", "braseiro"), ("Escora (o vão deixa ver)", "escora"),
    ("Verga da porta", "verga"), ("Barraca", "barraca"), ("Carroça", "carroca"), ("Coluna", "coluna"), ("Obsidiana", "obsidiana"), ("Estátua derretida", "derretida"),
    ("Poleiro", "poleiro")]], "estrada-recorte-profundidade")
