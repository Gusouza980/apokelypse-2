#!/usr/bin/env python3
"""Arte do Ginásio de Cianwood (plano docs/plans/2026-12-24-johto.md, J8): as peças do dojo na rocha, os pisos e as faces (costão,
represa, comportas), a crista da enxurrada e os miúdos, a alavanca e o emblema da arena e o fundo do cartão. Tudo desenhado aqui, em
px de arte (1 px = 2 px de mundo), com luz de cima-esquerda e a classe Art de paint_goldenrod. Só PIL.
Uso: python3 tools/paint_cianwood.py [pieces|house|wave|bits|arena|card]...; depois godot --headless --import
"""
import math
import os
import random
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import paint_goldenrod as g  # noqa: E402
from paint_goldenrod import Art, bayer, h2, noise, ramp  # noqa: E402

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
MAPS, ARENA = os.path.join(ROOT, "assets/maps"), os.path.join(ROOT, "assets/arena/cianwood")
INK = g.INK = (24, 22, 32)

ROCK = ramp("2c2a34 484650 6e6964 988f7c c6bb9a")
CLIFF = ramp("2a2632 4a3f46 75604f a3855f d4b684")
CEDAR = ramp("321d1e 5a3628 8c5a3a bb875a e6bc8c")
STRAW = ramp("3c4034 686a48 98945e c0b87c e4dca4")
BAMB = ramp("14302c 28563c 48864a 82b65c cce28e")
SEA = ramp("0c2236 143e56 1e6076 36909a 80c8c0")
PAPER = ramp("6c5e54 a09078 d0c0a0 eee2c4 fffbec")
RED = ramp("42141f 7e2430 ba3e3c e2704e fab080")
INDIGO = ramp("171a34 2a315c 47568e 7084ba acc0e2")
IRON = ramp("1c1c28 343643 565c6a 868e9a c2cad0")
BRASS = ramp("4c2e18 8a5a22 c48c34 ecc460 fff2b4")
SAND = ramp("5c4a3e 8c7254 b89a6c d8c08c f2e2b4")
FOAM = ramp("2c7c94 58b4c0 9ce0dc d8f8f0 ffffff")
SKIN = ramp("6a3428 a8603e d8935c f4c088 ffe4b8")


# ---------------------------------------------------------------- peças

def post(a, x, y0, y1, r, w=2, v=2.0):
    """Estaca em pé, com fio de luz à esquerda."""
    for y in range(int(y0), int(y1) + 1):
        for k in range(-w, w + 1):
            a.tone(x + k, y, r, v + (1.3 if k == -w else 0.3 if k <= 0 else -0.8) + (h2(y // 5, x, 3) - 0.5) * 0.5)
        a.put(x - w - 1, y, INK)
        a.put(x + w + 1, y, INK)
    a.rect(x - w, y0 - 1, x + w, y0 - 1, INK)
    a.rect(x - w, y1 + 1, x + w, y1 + 1, INK)


def lash(a, x, y, w=3, r=PAPER):
    """Amarra de corda numa estaca."""
    for k in range(3):
        a.rect(x - w, y + k * 2, x + w, y + k * 2, r[3 if k == 0 else 2])
        a.rect(x - w, y + k * 2 + 1, x + w, y + k * 2 + 1, r[0])


def bank(a, cx, w, h=5, r=ROCK, seed=1):
    """Pedras assentadas no pé da peça: é o que a prende ao chão."""
    rnd = random.Random(seed)
    n = max(3, int(w / 5))
    for k in range(n):
        x = cx - w + (k + 0.5) * 2 * w / n + rnd.uniform(-1.5, 1.5)
        a.ball(x, 58 - rnd.uniform(0, 2), rnd.uniform(4, 6.5), rnd.uniform(2.6, h * 0.8), r, 2.0 + rnd.uniform(-0.3, 0.4))


def lever(bed, down):
    """Alavanca de comporta: pedestal de pedra, roda dentada, cabo de ferro comprido e a placa do leito (bambu ou rocha)."""
    a = Art(96, 80)
    a.shadow(49, 59, 25, 6)
    a.box(34, 47, 62, 57, ROCK, 2.2)
    for x in (41, 50, 57):
        a.rect(x, 49, x, 56, ROCK[1])
    a.rect(35, 52, 61, 52, ROCK[1])
    a.ball(48, 42, 10, 9, IRON, 2.0)
    for k in range(8):
        t = k * math.tau / 8 + (0.4 if down else 0)
        a.rect(48 + math.cos(t) * 9 - 1, 42 + math.sin(t) * 8 - 1, 48 + math.cos(t) * 9, 42 + math.sin(t) * 8, IRON[3])
    a.ball(48, 42, 4, 3.6, BRASS, 2.6)
    tip = (72, 42) if down else (62, 12)
    a.line([(48, 42), tip], 5.2, INK)
    a.line([(48, 42), tip], 3, IRON[2])
    a.line([(47, 41), (tip[0] - 1, tip[1] - 1)], 1.1, IRON[4])
    a.ball(tip[0], tip[1], 4.6, 4.6, RED, 2.6)
    # placa do leito, numa estaca atrás
    r = BAMB if bed == 0 else CLIFF
    post(a, 30, 18, 57, CEDAR, 2)
    a.box(17, 13, 43, 30, CEDAR, 2.3)
    a.box(20, 16, 40, 27, PAPER, 2.8, False)
    if bed == 0:
        for x in (25, 31, 36):
            a.rect(x, 16, x + 1, 27, r[2])
            a.rect(x, 20 + x % 3, x + 1, 20 + x % 3, r[0])
        a.poly([(27, 20), (33, 17), (31, 22)], r, 2, False)
        a.poly([(32, 23), (39, 21), (36, 26)], r, 2, False)
    else:
        a.poly([(21, 27), (25, 19), (29, 22), (33, 17), (39, 27)], r, 2.4)
    lash(a, 30, 32)
    return a


def sack():
    """Saco de treino de couro num tripé de bambu, com remendo e faixa."""
    a = Art(96, 80)
    a.shadow(49, 59, 27, 6)
    for (x0, x1) in ((44, 22), (52, 74)):
        a.line([(x0, 6), (x1, 57)], 5, INK)
        a.line([(x0, 6), (x1, 57)], 3, BAMB[2])
        a.line([(x0 - 1, 6), (x1 - 1, 57)], 1, BAMB[4])
    lash(a, 48, 7, 5)
    a.rect(47, 13, 48, 20, IRON[3])
    a.cyl(39, 22, 57, 48, RED, 1.9, 3)
    a.rect(38, 25, 58, 26, PAPER[2])
    a.rect(38, 42, 58, 43, PAPER[2])
    a.box(43, 31, 51, 37, CEDAR, 2.4, False)
    for (x, y) in ((42, 30), (52, 30), (42, 38), (52, 38)):
        a.put(x, y, PAPER[4])
    a.shadow(48, 59, 10, 3, 130)
    return a


def sacks():
    """Trave com três sacos de areia de tamanhos diferentes."""
    a = Art(96, 80)
    a.shadow(49, 59, 41, 6)
    for x in (10, 86):
        post(a, x, 8, 57, CEDAR, 3)
        a.box(x - 5, 54, x + 5, 58, ROCK, 2)
    a.box(6, 5, 90, 10, CEDAR, 2.5)
    for (x, y, h, r) in ((27, 19, 21, STRAW), (48, 17, 28, RED), (69, 20, 19, INDIGO)):
        a.rect(x, 11, x + 1, y - 2, PAPER[3])
        a.rect(x + 2, 11, x + 2, y - 2, INK)
        a.cyl(x - 7, y, x + 8, y + h, r, 2.0, 3)
        a.rect(x - 7, y + 4, x + 8, y + 5, r[0])
        a.rect(x - 7, y + h - 3, x + 8, y + h - 2, r[0])
        a.put(x - 2, y + h // 2, PAPER[4])
        a.put(x, y + h // 2 + 2, PAPER[4])
        a.shadow(x + 1, 61, 9, 3, 120)
    return a


def wooden(a, x, top, v=2.2):
    """Boneco de madeira: tronco, três braços e a perna de baixo."""
    a.cyl(x - 6, top, x + 5, 53, CEDAR, v, 2)
    for (y, s) in ((top + 9, -1), (top + 9, 1), (top + 17, -1)):
        a.line([(x + s * 5, y), (x + s * 16, y - 3)], 4.4, INK)
        a.line([(x + s * 5, y), (x + s * 16, y - 3)], 2.4, CEDAR[3])
        a.put(x + s * 16, y - 4, CEDAR[4])
    a.line([(x + 4, 46), (x + 13, 50), (x + 13, 56)], 4.4, INK)
    a.line([(x + 4, 46), (x + 13, 50), (x + 13, 56)], 2.4, CEDAR[2])
    a.rect(x - 6, top + 4, x + 5, top + 5, RED[2])
    a.rect(x - 6, top + 26, x + 5, top + 27, PAPER[2])


def dummy():
    a = Art(96, 80)
    a.shadow(49, 59, 21, 6)
    wooden(a, 48, 13)
    bank(a, 47, 13, seed=3)
    return a


def dummies():
    a = Art(96, 80)
    a.shadow(49, 59, 41, 6)
    wooden(a, 23, 17, 1.9)
    wooden(a, 72, 17, 1.9)
    wooden(a, 48, 11, 2.4)
    bank(a, 48, 36, seed=5)
    return a


def gong():
    """Gongo de bronze numa armação vermelha, com o martelo encostado."""
    a = Art(96, 80)
    a.shadow(49, 59, 38, 6)
    for x in (15, 81):
        post(a, x, 10, 57, RED, 3)
        a.box(x - 6, 53, x + 6, 58, ROCK, 2.2)
    a.poly([(6, 12), (10, 4), (86, 4), (90, 12), (84, 10), (12, 10)], RED, 2.6)
    a.rect(12, 14, 84, 16, RED[2])
    a.rect(12, 14, 84, 14, RED[4])
    a.rect(12, 17, 84, 17, INK)
    for x in (36, 60):
        a.line([(x, 17), (x + (48 - x) * 0.2, 24)], 1.4, PAPER[3])
    a.ball(48, 35, 19, 19, BRASS, 2.2)
    a.ball(48, 35, 14, 14, BRASS, 2.0)
    a.ball(48, 35, 6, 6, BRASS, 3.0)
    a.line([(72, 57), (79, 33)], 3.4, INK)
    a.line([(72, 57), (79, 33)], 1.6, CEDAR[3])
    a.ball(79, 32, 5, 4, PAPER, 2.6)
    return a


def stalk(a, x, foot, top, lean, w=2.4):
    n = 7
    pts = [(x + lean * (k / n) ** 1.6, foot + (top - foot) * k / n) for k in range(n + 1)]
    a.line(pts, w + 2, INK)
    a.line(pts, w, BAMB[2])
    a.line([(px - 0.8, py) for px, py in pts], 0.9, BAMB[4])
    for px, py in pts[1:-1]:
        a.rect(px - w / 2, py, px + w / 2, py, BAMB[0])
        a.rect(px - w / 2, py + 1, px + w / 2, py + 1, BAMB[4])
    return pts


def leaf(a, x, y, d, s, v):
    c, k = math.cos(d), math.sin(d)
    a.poly([(x, y), (x + c * s * 0.5 - k * 2, y + k * s * 0.5 + c * 2), (x + c * s, y + k * s), (x + c * s * 0.5 + k * 1.6, y + k * s * 0.5 - c * 1.6)], BAMB, v, True, 0.4)


def bamboo(seed):
    """Touceira de bambu: canas com nós, folhas em leque e brotos no pé."""
    a = Art(96, 80)
    a.shadow(49, 59, 30, 7)
    rnd = random.Random(seed)
    canes = [(30, -9), (39, -4), (48, 2), (57, 6), (65, 11)]
    if seed % 2:
        canes = [(33, -12), (43, -2), (52, 5), (62, 9)]
    tops = []
    for i, (x, lean) in enumerate(canes):
        pts = stalk(a, x, 57 - abs(i - 2), rnd.uniform(6, 16), lean + rnd.uniform(-2, 2), 2.6 if i % 2 else 3.2)
        tops += [pts[-1], pts[-2], pts[-3]]
    for (x, y) in tops:
        for k in range(3):
            leaf(a, x, y, rnd.choice([0.3, 0.9, 2.2, 2.8, -0.4, 3.5]) + rnd.uniform(-0.2, 0.2), rnd.uniform(9, 14), rnd.uniform(1.6, 3.0))
    bank(a, 48, 20, seed=seed)
    a.poly([(24, 58), (27, 47), (31, 58)], BAMB, 2.8)
    a.poly([(70, 59), (74, 50), (77, 59)], BAMB, 2.4)
    return a


def rock(fist):
    """Rochedo de treino; `fist`: com o soco afundado no meio e as trincas em volta."""
    a = Art(96, 80)
    a.shadow(50, 59, 37, 8)
    a.poly([(14, 57), (17, 36), (27, 20), (43, 11), (60, 13), (74, 24), (83, 43), (84, 57), (66, 60), (30, 60)], CLIFF, 1.9, True, 1.4)
    a.poly([(27, 21), (43, 12), (59, 14), (52, 26), (36, 30)], CLIFF, 3.2, False)
    a.poly([(59, 14), (74, 25), (82, 43), (70, 46), (62, 32), (52, 26)], CLIFF, 1.2, False)
    a.poly([(17, 37), (27, 22), (36, 30), (32, 47), (18, 54)], CLIFF, 2.5, False)
    if fist:
        a.ball(50, 38, 13, 11, CLIFF, 0.6)
        for k in range(4):  # nós dos dedos
            a.ball(43 + k * 4.6, 34, 2.4, 3, CLIFF, 1.6, False)
        a.rect(42, 40, 57, 42, CLIFF[0])
        for (x, y, x1, y1) in ((38, 34, 25, 27), (62, 33, 74, 28), (40, 47, 31, 57), (60, 47, 69, 57), (50, 49, 52, 59)):
            a.line([(x, y), ((x + x1) / 2 + 2, (y + y1) / 2 - 2), (x1, y1)], 1.7, INK)
            a.line([(x, y + 1.5), ((x + x1) / 2 + 2, (y + y1) / 2), (x1, y1 + 1.5)], 0.8, CLIFF[4])
    else:
        a.line([(43, 28), (47, 39), (44, 50), (48, 58)], 1.4, INK)
        for (x, y) in ((24, 24), (30, 19), (38, 15), (47, 13), (20, 33)):  # musgo na coroa
            a.ball(x, y, 5, 2.6, BAMB, 1.9, False)
    bank(a, 50, 32, 6, CLIFF, 8 + fist)
    return a


def stone_lantern():
    a = Art(96, 80)
    a.shadow(49, 59, 18, 5)
    a.box(38, 51, 58, 57, ROCK, 2.2)
    a.box(43, 38, 53, 50, ROCK, 1.9)
    a.box(37, 34, 59, 37, ROCK, 2.5)
    a.box(40, 22, 56, 33, ROCK, 2.1)
    a.rect(44, 24, 52, 31, INK)
    a.rect(45, 25, 51, 30, BRASS[2])
    a.rect(47, 26, 49, 30, BRASS[4])
    a.poly([(30, 22), (38, 13), (48, 10), (58, 13), (66, 22), (58, 20), (38, 20)], ROCK, 2.4)
    a.ball(48, 8, 4, 4, ROCK, 2.6)
    for (x, y) in ((34, 20), (41, 12), (55, 13), (44, 51), (52, 45)):
        a.ball(x, y, 3.6, 1.8, BAMB, 1.8, False)
    return a


def rack():
    """Cavalete de bastões e halteres de pedra."""
    a = Art(96, 80)
    a.shadow(49, 59, 36, 6)
    for x in (18, 77):
        post(a, x, 22, 57, CEDAR, 2)
    for k, (x, r) in enumerate(((28, BAMB), (36, CEDAR), (44, BAMB), (53, RED), (62, CEDAR), (69, BAMB))):
        a.line([(x, 8 + k % 3 * 3), (x + 2, 52)], 4, INK)
        a.line([(x, 8 + k % 3 * 3), (x + 2, 52)], 2.2, r[2])
        a.line([(x - 1, 8 + k % 3 * 3), (x + 1, 52)], 0.8, r[4])
    a.box(14, 27, 81, 30, CEDAR, 2.6)
    a.box(14, 45, 81, 49, CEDAR, 2.3)
    for x in (30, 58):
        a.ball(x - 7, 55, 5.4, 4.6, ROCK, 2.3)
        a.ball(x + 7, 55, 5.4, 4.6, ROCK, 2.1)
        a.rect(x - 3, 54, x + 3, 55, IRON[3])
    return a


def tub():
    """Tina de cedro com água fresca e a concha de bambu."""
    a = Art(96, 80)
    a.shadow(49, 60, 27, 6)
    a.cyl(28, 38, 67, 54, CEDAR, 2.0, 7)
    for x in range(30, 67, 6):
        a.rect(x, 44, x, 60, CEDAR[1])
    for y in (46, 55):
        for x in range(28, 68):
            u = (x + 0.5 - 48) / 20
            a.put(x, y + round(6 * math.sqrt(max(0, 1 - u * u))) - 3, IRON[3 if x < 44 else 2])
    a.ball(48, 38, 17, 5.4, SEA, 2.6)
    a.line([(36, 37), (44, 35)], 1.2, FOAM[3])
    a.line([(52, 40), (58, 39)], 1.0, FOAM[2])
    a.line([(55, 37), (78, 22)], 3.4, INK)
    a.line([(55, 37), (78, 22)], 1.6, BAMB[3])
    a.ball(54, 37, 4, 3, BAMB, 2.4)
    return a


def boat():
    """Bote de pesca puxado para a areia, com o remo e a rede."""
    a = Art(96, 80)
    a.shadow(50, 60, 44, 7)
    a.poly([(4, 36), (16, 41), (78, 41), (93, 32), (84, 54), (70, 60), (24, 60), (11, 53)], CEDAR, 1.9)
    a.poly([(8, 37), (18, 42), (77, 42), (88, 36), (76, 47), (20, 47)], CEDAR, 0.6)
    a.line([(5, 36), (17, 41), (78, 41), (92, 33)], 2.2, CEDAR[4])
    a.line([(12, 50), (30, 53), (66, 53), (84, 48)], 1.4, INDIGO[3])
    for x in (32, 56):
        a.box(x, 42, x + 5, 46, CEDAR, 2.8)
    a.line([(24, 44), (72, 22)], 3.4, INK)
    a.line([(24, 44), (72, 22)], 1.6, CEDAR[3])
    a.poly([(70, 25), (76, 16), (82, 15), (78, 24), (73, 27)], CEDAR, 3.0)
    for k in range(9):
        a.ball(43 + k * 1.6, 43 - (k % 3), 2.4, 1.8, PAPER, 1.6 + k % 3 * 0.5, k % 4 == 0)
    return a


def banner():
    """Estandarte do dojo: o punho fechado sobre a onda, em pano índigo."""
    a = Art(96, 80)
    a.shadow(49, 59, 16, 5)
    post(a, 32, 3, 57, BAMB, 2)
    a.box(30, 5, 67, 8, BAMB, 2.6)
    a.poly([(37, 9), (65, 9), (66, 46), (60, 50), (55, 46), (49, 51), (43, 46), (37, 50)], INDIGO, 2.0)
    a.ball(51, 24, 10, 9, PAPER, 2.9, False)
    fist(a, 51, 23, 0.62)
    for k in range(3):
        a.ball(42 + k * 9, 41, 5, 5, FOAM, 1.6, False)
        a.ball(43 + k * 9, 42, 3.4, 3.4, INDIGO, 1.6, False)
    bank(a, 33, 10, seed=4)
    b = Art(96, 80)
    b.im.paste(a.im, (14, 0))
    return b


def fist(a, x, y, k=1.0, r=SKIN):
    """Punho de frente com o pulso enfaixado."""
    a.poly([(x - 5 * k, y + 8 * k), (x + 6 * k, y + 8 * k), (x + 6 * k, y + 15 * k), (x - 5 * k, y + 15 * k)], PAPER, 2.8)
    a.poly([(x - 10 * k, y - 6 * k), (x + 10 * k, y - 6 * k), (x + 11 * k, y + 4 * k), (x + 6 * k, y + 9 * k), (x - 7 * k, y + 9 * k), (x - 11 * k, y + 3 * k)], r, 2.3)
    for q in range(4):
        a.ball(x + (-7.5 + q * 5) * k, y - 5 * k, 2.9 * k, 4.2 * k, r, 2.7)
    a.line([(x - 8 * k, y + 3 * k), (x + 3 * k, y + 4 * k)], 3.6 * k, INK)
    a.line([(x - 8 * k, y + 3 * k), (x + 3 * k, y + 4 * k)], 2.2 * k, r[3])


def pine():
    """Pinheiro torto agarrado numa pedra."""
    a = Art(96, 80)
    a.shadow(49, 59, 34, 7)
    pts = [(46, 56), (40, 44), (50, 34), (44, 22), (54, 14)]
    a.line(pts, 7.6, INK)
    a.line(pts, 5.4, CEDAR[1])
    a.line([(x - 1.4, y) for x, y in pts], 1.4, CEDAR[3])
    a.line([(47, 36), (68, 30), (78, 32)], 4.4, INK)
    a.line([(47, 36), (68, 30), (78, 32)], 2.4, CEDAR[1])
    a.line([(44, 26), (24, 24)], 4.0, INK)
    a.line([(44, 26), (24, 24)], 2.0, CEDAR[1])
    for (x, y, r) in ((56, 11, 15), (40, 15, 12), (24, 21, 14), (76, 28, 13), (62, 27, 10)):
        a.ball(x, y, r, r * 0.46, BAMB, 1.7)
        for k in range(int(r)):
            a.put(x - r * 0.8 + k * 1.6, y - r * 0.2 - (k % 3), BAMB[3 if k % 2 else 2])
    bank(a, 48, 30, 6, CLIFF, 12)
    return a


def makiwara():
    """Poste de socos com almofada de corda."""
    a = Art(96, 80)
    a.shadow(49, 59, 16, 5)
    post(a, 48, 9, 57, CEDAR, 5, 2.2)
    for y in range(14, 33):
        for x in range(41, 56):
            a.tone(x, y, PAPER, 2.7 - (x - 41) * 0.09 - (0.9 if y % 3 == 0 else 0))
        a.put(40, y, INK)
        a.put(56, y, INK)
    a.rect(41, 13, 55, 13, INK)
    a.rect(41, 33, 55, 33, INK)
    a.ball(48, 23, 5, 4.6, RED, 1.7, False)
    a.ball(48, 23, 2.4, 2, PAPER, 2.0, False)
    bank(a, 48, 13, seed=9)
    return a


# --- de chão ---

def pebbles():
    a = Art(96, 80)
    rnd = random.Random(21)
    for _ in range(9):
        x, y, r = 48 + rnd.uniform(-26, 26), 55 + rnd.uniform(-9, 9), rnd.uniform(2.4, 5)
        a.shadow(x + 1, y + r * 0.6, r + 1.5, r * 0.6, 100)
        a.ball(x, y, r, r * 0.7, ROCK, 2.1)
    return a


def belt():
    """Faixa preta largada, com as pontas gastas."""
    a = Art(96, 80)
    pts = [(24, 52), (35, 46), (47, 55), (58, 49), (70, 58)]
    a.line([(x + 1, y + 2) for x, y in pts], 5, INK, 120)
    a.line(pts, 6, INK)
    a.line(pts, 4, INDIGO[1])
    a.line([(x, y - 1) for x, y in pts], 1.2, INDIGO[3])
    a.poly([(43, 48), (53, 50), (51, 58), (42, 56)], INDIGO, 1.4)
    a.line([(47, 56), (43, 66)], 3.4, INDIGO[1])
    a.rect(67, 57, 69, 61, BRASS[3])
    a.rect(24, 50, 25, 54, BRASS[3])
    return a


def leaves():
    a = Art(96, 80)
    rnd = random.Random(31)
    for _ in range(17):
        t, r = rnd.uniform(0, math.tau), math.sqrt(rnd.random())
        x, y, d = 48 + math.cos(t) * r * 30, 54 + math.sin(t) * r * 14, rnd.uniform(0, math.tau)
        leaf(a, x, y, d, rnd.uniform(8, 13), rnd.uniform(1.4, 3.2))
    return a


def shells():
    a = Art(96, 80)
    for (x, y, r) in ((36, 52, PAPER), (59, 58, RED)):
        a.shadow(x + 1, y + 3, 7, 3, 100)
        a.poly([(x - 6, y - 1), (x - 3, y - 5), (x + 3, y - 5), (x + 6, y - 1), (x + 1, y + 4), (x - 1, y + 4)], r, 2.8)
        for k in (-3, 0, 3):
            a.line([(x + k, y - 4), (x + k * 0.2, y + 3)], 0.8, r[1])
    a.shadow(49, 47, 7, 3, 90)
    a.flat(g.star(48, 44, 5, 7, 2.8), INK)
    a.flat(g.star(48, 44, 5, 5.6, 2.2), RED[3])
    a.put(48, 44, BRASS[4])
    return a


def boards():
    """Tábuas quebradas no meio pelo golpe."""
    a = Art(96, 80)
    for (x, y, t) in ((32, 50, -0.25), (60, 54, 0.3), (46, 62, 0.05)):
        c, s = math.cos(t), math.sin(t)
        q = lambda u, v: (x + u * c - v * s, y + u * s + v * c)
        a.flat([q(-13, -3), q(13, -3), q(13, 7), q(-13, 7)], INK, 110)
        a.poly([q(-13, -5), q(8, -5), q(13, -2), q(8, 0), q(12, 4), q(-13, 4)], CEDAR, 2.8)
        a.line([q(-10, 0), q(5, 0)], 0.8, CEDAR[1])
    for (x, y) in ((48, 47), (72, 48), (30, 60), (62, 66)):
        a.flat([(x, y), (x + 5, y + 1), (x + 2, y + 3)], CEDAR[4])
    return a


def weights():
    """Pedras de levantar, com alça de corda."""
    a = Art(96, 80)
    for (x, y, r) in ((36, 53, 9), (59, 56, 11)):
        a.shadow(x + 1, y + r * 0.6, r + 2, r * 0.45, 120)
        a.ball(x, y, r, r * 0.8, ROCK, 2.2)
        a.line([(x - 4, y - r * 0.7), (x, y - r * 1.05), (x + 4, y - r * 0.7)], 2.2, PAPER[2])
        a.rect(x - 2, y - 1, x + 2, y, ROCK[0])
    return a


def bucket():
    a = Art(96, 80)
    a.shadow(40, 60, 11, 4)
    a.cyl(31, 48, 47, 57, CEDAR, 2.3, 3)
    a.ball(39, 48, 7, 2.4, SEA, 2.6, False)
    a.line([(32, 47), (39, 39), (46, 47)], 1.4, PAPER[2])
    a.line([(52, 60), (66, 57), (74, 61), (68, 66), (55, 65)], 4.4, INK)
    a.line([(52, 60), (66, 57), (74, 61), (68, 66), (55, 65)], 2.8, PAPER[3])
    a.line([(54, 60), (66, 58)], 0.9, INDIGO[3])
    return a


def puddle():
    a = Art(96, 80)
    for (x, y, rx, ry) in ((44, 54, 21, 7), (62, 59, 12, 5)):
        for yy in range(int(y - ry), int(y + ry) + 1):
            for xx in range(int(x - rx), int(x + rx) + 1):
                d = ((xx - x) / rx) ** 2 + ((yy - y) / ry) ** 2 + (noise(xx / 5, yy / 4, 9) - 0.5) * 0.5
                if d < 0.9:
                    a.put(xx, yy, SEA[1] if d > 0.72 else SEA[2], 176)
    a.line([(33, 52), (42, 51)], 1, FOAM[3], 200)
    a.line([(50, 56), (55, 55)], 1, FOAM[2], 200)
    a.line([(60, 58), (66, 57)], 1, FOAM[3], 200)
    return a


PIECES = [lambda: lever(0, False), lambda: lever(0, True), lambda: lever(1, False), lambda: lever(1, True), sack, sacks, dummy, dummies, gong, lambda: bamboo(2), lambda: bamboo(5),
    lambda: rock(0), lambda: rock(1), stone_lantern, rack, tub, boat, banner, pine, makiwara,
    pebbles, belt, leaves, shells, boards, weights, bucket, puddle]


def paint_pieces():
    rows = (len(PIECES) + 3) // 4
    im = Image.new("RGBA", (384, rows * 80), (0, 0, 0, 0))
    for k, fn in enumerate(PIECES):
        im.paste(fn().im, (k % 4 * 96, k // 4 * 80))
    im.save(f"{MAPS}/cianwood.png")


# ---------------------------------------------------------------- casa: pisos 64 × 64 (y 0), faces (y 64: costão 192 × 64; represa 64; comportas 80)

def slabs(a, ox, r, v, seed, moss=0.0):
    """Lajes irregulares de rocha, com junta, quina de luz e musgo nas juntas."""
    pts = [((i + 0.2 + 0.6 * h2(i, j, seed)) * 16, (j + 0.2 + 0.6 * h2(i, j, seed + 1)) * 16, i, j) for i in range(4) for j in range(4)]
    for y in range(64):
        for x in range(64):
            best = []
            for (px, py, i, j) in pts:
                dx = min(abs(x - px), 64 - abs(x - px))
                dy = min(abs(y - py), 64 - abs(y - py)) * 1.25
                best.append((math.hypot(dx, dy), i * 4 + j, (y - py + 32) % 64 - 32, (x - px + 32) % 64 - 32))
            best.sort()
            gap = best[1][0] - best[0][0]
            t = v + (h2(best[0][1], 3, seed) - 0.5) * 0.7 + (noise(x / 5, y / 4, seed + 7) - 0.5) * 0.8
            if gap < 1.3:
                if moss and noise(x / 7, y / 7, seed + 9) < moss:
                    a.tone(ox + x, y, BAMB, 1.0 + h2(x, y, 2) * 0.8)
                else:
                    a.tone(ox + x, y, r, 0.3)
                continue
            if gap < 3.0:
                t += 0.55 if best[0][2] + best[0][3] < 0 else -0.55
            a.tone(ox + x, y, r, t)


def paint_house():
    """Pisos, na ordem de CianwoodArt.zone: 0 pátio de laje, 1 tatame molhado, 2 varanda de cedro, 3 bambuzal, 4 areia, 5 terra do treino,
    6 rochedo, 7 ponte, 8 fundo do leito. Embaixo, as faces."""
    a = Art(576, 128)
    slabs(a, 0, ROCK, 1.75, 5, 0.42)
    for y in range(64):
        for x in range(64):
            # 1 tatame: esteiras 32 × 16 em espinha, com a fita índigo
            row = y // 16
            xx = (x + (16 if row % 2 else 0)) % 64
            u, w = xx % 32, y % 16
            t = 2.0 + (0.5 if y % 2 else -0.2) + (noise(x / 9, y / 7, 31) - 0.5) * 1.0 + (h2(xx // 32, row, 5) - 0.5) * 0.5
            a.tone(64 + x, y, STRAW, t - 0.25)
            if w in (0, 15):
                a.put(64 + x, y, INDIGO[1] if w == 0 else INDIGO[0])
            elif u == 0:
                a.put(64 + x, y, STRAW[0])
            # 2 varanda: tábuas deitadas
            k = y // 8
            cut = int(h2(k, 1, 11) * 64)
            t = 1.75 + (h2(k, 1, 3) - 0.5) * 0.7 + (noise(x / 11, y * 0.9, 21) - 0.5) * 0.9
            t = 0.1 if y % 8 == 0 or ((x - cut) % 64 == 0) else t + (0.5 if y % 8 == 1 else 0)
            if (x - cut) % 64 in (3, 61) and y % 8 == 4:
                t = 0.2
            a.tone(128 + x, y, CEDAR, t)
            # 3 bambuzal: terra escura, folhas caídas
            n = noise(x / 8, y / 6, 41)
            a.tone(192 + x, y, ramp("28302a 3e4632 586040 78804e a4a466"), 1.3 + (n - 0.5) * 1.6 + (h2(x, y, 4) - 0.5) * 0.4)
            # 4 areia
            t = 2.0 + (noise(x / 13, y / 5, 51) - 0.5) * 1.5 + (0.35 if math.sin((y + 3 * math.sin(x * math.tau / 64)) * math.tau / 8) > 0.6 else 0)
            a.tone(256 + x, y, SAND, t - 0.2)
            if h2(x, y, 6) < 0.012:
                a.put(256 + x, y, SAND[4])
            # 5 terra batida
            t = 1.75 + (noise(x / 10, y / 8, 61) - 0.5) * 1.3 + (h2(x // 2, y // 2, 7) - 0.5) * 0.35
            a.tone(320 + x, y, ramp("3c2c2c 604638 866246 aa8358 cfa978"), t)
            # 7 ponte: tábuas em pé com dois fios de prego
            k = x // 8
            t = 2.3 + (h2(k, 9, 3) - 0.5) * 0.7 + (noise(x * 0.9, y / 9, 71) - 0.5) * 0.9
            t = 0.0 if x % 8 == 0 else t + (0.6 if x % 8 == 1 else 0)
            a.tone(448 + x, y, CEDAR, t)
    slabs(a, 384, CLIFF, 1.6, 9)
    rnd = random.Random(77)
    for k in range(22):  # folhas do bambuzal (dão a volta na telha)
        x, y, d = rnd.randrange(64), rnd.randrange(64), rnd.uniform(0, math.pi)
        for q in range(6):
            a.put(192 + int(x + math.cos(d) * q) % 64, int(y + math.sin(d) * q) % 64, BAMB[2 if k % 3 else 3])
    # 8 fundo do leito: seixos redondos, molhados
    for y in range(64):
        for x in range(64):
            a.tone(512 + x, y, ramp("2c2830 443e40 5e5650 7a6f60 988c74"), 1.1 + (noise(x / 6, y / 6, 81) - 0.5) * 0.9)
    for k in range(64):
        cx, cy, r = rnd.uniform(0, 64), rnd.uniform(0, 64), rnd.uniform(2.2, 4.6)
        pal = rnd.choice([ROCK, ROCK, CLIFF, SAND])
        for y in range(int(cy - r) - 1, int(cy + r) + 2):
            for x in range(int(cx - r) - 1, int(cx + r) + 2):
                dx, dy = (x + 0.5 - cx) / r, (y + 0.5 - cy) / (r * 0.8)
                d = dx * dx + dy * dy
                if d <= 1:
                    a.tone(512 + x % 64, y % 64, pal, 0.9 + 1.5 * (math.sqrt(1 - d) * 0.6 - dx * 0.5 - dy * 0.6))
                elif d < 1.5 and dy > 0:
                    a.put(512 + x % 64, y % 64, (44, 38, 48))
    # costão: camadas de rocha com quina, trincas, tufos e raízes (192 × 64, dá a volta)
    for y in range(64):
        for x in range(192):
            w = noise(x / 12, 0, 91) * 6 + noise((x % 192) / 5, y / 9, 92) * 4
            k = int((y + w) // 11)
            u = (y + w) % 11
            jut = int((x + 37 * k + 9 * h2(k, 1, 93)) // (17 + 6 * h2(k, 2, 94)))
            t = 1.9 + (h2(jut, k, 95) - 0.5) * 1.3 - y / 64 * 0.9 + (noise(x / 4, y / 4, 96) - 0.5) * 0.7
            if u < 1.2:
                t = 3.5 - y / 64
            elif u > 9.4:
                t = 0.4
            if (x + 37 * k + 9 * h2(k, 1, 93)) % (17 + 6 * h2(k, 2, 94)) < 1.4:
                t = 0.3
            a.tone(x, 64 + y, CLIFF, t)
    for (x, y) in ((22, 14), (70, 30), (118, 9), (160, 36), (96, 48), (182, 20)):
        for q in range(9):
            leaf(a, x + (q - 4) * 1.6, 64 + y, 0.5 + q * 0.26, 6 + q % 3 * 2, 1.4 + q % 3 * 0.6)
    # represa: blocos grandes escorridos, com vigas de cedro
    for y in range(64):
        for x in range(64):
            row = y // 12
            xx = (x + (16 if row % 2 else 0)) % 64
            t = 1.9 + (h2(xx // 32, row, 101) - 0.5) * 0.8 + (noise(x / 5, y / 5, 102) - 0.5) * 0.8 - y / 64 * 0.7
            if y % 12 == 0 or xx % 32 == 0:
                t = 0.2
            elif y % 12 == 1 or xx % 32 == 1:
                t += 0.8
            if noise(x / 3, y / 26, 103) > 0.72:  # escorrido de limo
                a.tone(192 + x, 64 + y, BAMB, 0.8 + t * 0.35)
            else:
                a.tone(192 + x, 64 + y, ROCK, t)
    # comportas (80 × 64): fechada e aberta
    for k in range(2):
        ox = 256 + k * 80
        a.rect(ox, 64, ox + 79, 127, INK)
        for s in (0, 70):
            a.box(ox + s + 1, 65, ox + s + 8, 126, CEDAR, 2.0)
            for y in (70, 86, 102, 118):
                a.rect(ox + s + 2, y, ox + s + 7, y + 1, IRON[3])
        a.box(ox + 1, 65, ox + 78, 73, CEDAR, 2.6)
        for x in range(4):
            a.ball(ox + 16 + x * 16, 69, 2.4, 2.4, BRASS, 2.6)
        top = 78 if k == 0 else 74
        end = 126 if k == 0 else 84
        for y in range(top, end + 1):
            for x in range(10, 70):
                q = (y - (0 if k == 0 else -3)) % 9
                t = 1.9 + (h2(y // 9, 5, 111) - 0.5) * 0.8 + (noise(x / 9, y, 112) - 0.5) * 0.7
                a.tone(ox + x, y, CEDAR, 0.1 if q == 0 else t + (0.7 if q == 1 else 0))
        for x in (20, 57):
            a.rect(ox + x, top, ox + x + 3, end, IRON[2])
            a.rect(ox + x, top, ox + x, end, IRON[4])
            for y in range(top + 3, end, 9):
                a.put(ox + x + 1, y, IRON[4])
        if k == 0:  # punho pintado e a água que vaza por baixo
            a.ball(ox + 40, 100, 14, 13, RED, 1.6)
            a.ball(ox + 40, 100, 11, 10, PAPER, 2.6, False)
            fist(a, ox + 40, 97, 0.7)
            for x in range(12, 68, 7):
                a.rect(ox + x, 122 + x % 3, ox + x + 1, 127, FOAM[2])
        else:
            for x in range(10, 70):
                a.put(ox + x, 85, INK)
                for y in range(86, 128):
                    a.tone(ox + x, y, SEA, 0.4 + (y - 86) / 30 + (noise(x / 3, y / 14, 113) - 0.5) * 1.4)
    a.im.save(f"{MAPS}/cianwood_house.png")


# ---------------------------------------------------------------- a crista da enxurrada e os miúdos

def froth(a, balls, v=3.0):
    """Rolos de espuma juntos: um contorno só em volta do conjunto."""
    for (x, y, rx, ry) in balls:
        a.ball(x, y, rx, ry, FOAM, v)
    for (x, y, rx, ry) in balls:
        a.ball(x, y, rx, ry, FOAM, v, False)


def crest_down(a, ox, oy, f):
    """Onda de frente (96 × 48), 4 quadros: três lombos que rolam, espuma que cai e respingos."""
    base = oy + 40
    hs = []
    for x in range(96):
        u = x / 95
        side = math.sin(min(1, max(0, u)) * math.pi) ** 0.35
        h = 18 + 7 * math.sin(x * 0.17 + f * math.pi / 2) + 4 * math.sin(x * 0.41 - f * math.pi)
        hs.append(h * side)
    for x in range(8, 88):
        h = hs[x]
        for y in range(int(base - h), base + 1):
            v = (base - y) / max(h, 1)
            if v > 0.80:
                t = 3.7
            elif v > 0.62:
                t = 3.0 + math.sin(x * 0.6 + f * 2) * 0.8
            else:
                t = 1.0 + v * 2.0 + (0.9 if math.sin(x * 0.42 + math.sin(y * 0.3 + f * 1.6) * 1.6) > 0.72 else 0)
            a.tone(ox + x, y, FOAM, t)
        a.put(ox + x, int(base - h) - 1, INK)
    rnd = random.Random(60 + f)
    froth(a, [(ox + 11 + k * 9 + (f % 2) * 3, base + 1, 6 + rnd.random() * 2, 4 + (k + f) % 3) for k in range(9)])
    for k in range(9):
        x, y = ox + rnd.uniform(10, 86), base - 22 - rnd.uniform(0, 14)
        a.ball(x, y, 1.5 + rnd.random(), 1.5 + rnd.random(), FOAM, 3.3)


def crest_side(a, ox, oy, f):
    """Onda de lado, correndo para a direita (64 × 96): a parede d'água dobra para a frente."""
    for y in range(10, 90):
        side = math.sin((y - 10) / 80 * math.pi) ** 0.3
        lean = 24 + 6 * math.sin(y * 0.16 + f * math.pi / 2) + 3 * math.sin(y * 0.45 - f * math.pi)
        x1 = int(ox + 14 + (lean + 10) * side)
        for x in range(ox + 2, x1 + 1):
            v = (x1 - x) / max(1, x1 - ox - 2)
            if v < 0.16:
                t = 3.7
            elif v < 0.36:
                t = 3.0 + math.sin(y * 0.6 + f * 2) * 0.8
            else:
                if bayer(x, y) < (v - 0.7) * 3.2:
                    continue  # a cauda some no corpo da água
                t = 2.4 - v * 1.2 + (0.9 if math.sin(y * 0.42 + math.sin(x * 0.3 - f * 1.6) * 1.6) > 0.72 else 0)
            a.tone(x, oy + y - 8, FOAM, t)
        a.put(x1 + 1, oy + y - 8, INK)
    rnd = random.Random(80 + f)
    froth(a, [(ox + 42 + (k + f) % 3 * 3, oy + 12 + k * 8 + (f % 2) * 3, 4.6 + (k + f) % 3, 4.6 + rnd.random()) for k in range(9)])
    for k in range(8):
        a.ball(ox + rnd.uniform(48, 61), oy + rnd.uniform(4, 84), 1.4 + rnd.random(), 1.4 + rnd.random(), FOAM, 3.3)


def paint_wave():
    """Linha 0 (y 0): 4 quadros de frente, 96 × 48. Linha 1 (y 48): 4 quadros de lado, 64 × 88, com os respingos."""
    a = Art(384, 140)
    for f in range(4):
        b = Art(96, 48)
        crest_down(b, 0, 0, f)
        a.im.paste(b.im, (f * 96, 0))
        b = Art(64, 92)
        crest_side(b, 0, 0, f)
        a.im.paste(b.im, (f * 64, 48))
    a.im.save(f"{MAPS}/cianwood_wave.png")


def berry(a, x, y):
    """Sitrus num trançado de bambu."""
    a.ball(x, y, 9, 8, BRASS, 2.5)
    a.ball(x - 3, y - 3, 2, 1.6, BRASS, 4, False)
    a.poly([(x, y - 8), (x + 7, y - 13), (x + 5, y - 7)], BAMB, 2.6)
    a.line([(x, y - 7), (x - 1, y - 12)], 1.6, CEDAR[1])


def paint_bits():
    """Células de 32 × 32. Linha 0: carga na água (baú, fruta, cristais), respingo em 3 quadros, alga que dobra na margem (2).
    Linha 1: os mesmos três como ícone (24 × 24 no meio), gota do reservatório cheia e vazia, seta da água, ícone do bambu e da rocha."""
    a = Art(256, 64)
    # baú numa jangada de bambus
    a.poly([(3, 24), (29, 24), (27, 29), (5, 29)], BAMB, 2.2)
    for x in (9, 15, 21):
        a.rect(x, 24, x, 28, BAMB[0])
    a.box(8, 11, 24, 23, CEDAR, 2.2)
    a.rect(7, 16, 25, 17, BRASS[2])
    a.box(14, 14, 18, 19, BRASS, 3.0)
    a.poly([(33 + 2, 23), (61, 23), (58, 29), (38, 29)], CEDAR, 2.0)
    berry(a, 48, 16)
    a.poly([(67, 23), (93, 23), (90, 29), (70, 29)], CEDAR, 2.0)
    for (x, y, k) in ((75, 17, 1.0), (85, 18, 0.9), (80, 11, 1.2)):
        a.poly([(x, y - 8 * k), (x + 5 * k, y - 1), (x, y + 6 * k), (x - 5 * k, y - 1)], ramp("0c5a54 1c9484 40d0ac a0f4d4 ffffff"), 2.3)
    for f in range(3):
        cx = 112 + f * 32
        for k in range(7):
            t = math.pi * (1.08 + k * 0.14)
            r = 7 + f * 4
            a.ball(cx + math.cos(t) * r, 26 + math.sin(t) * r * (1.3 - f * 0.25), 2.6 - f * 0.5, 2.8 - f * 0.5, FOAM, 3.4)
        a.ball(cx, 27, 8 + f * 3, 2.6, FOAM, 2.6 - f * 0.4, f < 2)
    for f in range(2):
        for k in range(5):
            x = 200 + f * 32 + k * 4
            a.line([(x, 30), (x + 1 + f * 4, 22), (x + 3 + f * 8, 15 + k % 2 * 3 + f * 3)], 1.6, BAMB[1 + k % 3])
    # ícones
    a.im.alpha_composite(a.im.crop((0, 0, 96, 32)), (0, 32))
    for k in range(2):
        cx = 112 + k * 32
        r = SEA if k else FOAM
        a.poly([(cx, 36), (cx + 8, 49), (cx + 7, 56), (cx, 60), (cx - 7, 56), (cx - 8, 49)], r, 1.0 if k else 2.4)
        if not k:
            a.ball(cx - 3, 51, 2, 3, FOAM, 4, False)
    a.poly([(164, 40), (176, 48), (164, 56), (168, 48)], FOAM, 3.4)
    for x in (201, 208, 215):
        a.rect(x, 35, x + 2, 60, BAMB[2])
        a.rect(x, 35, x, 60, BAMB[4])
        for y in (42 + x % 3, 51 + x % 4):
            a.rect(x, y, x + 2, y, BAMB[0])
    leaf(a, 205, 44, 0.4, 13, 2.4)
    leaf(a, 212, 52, 2.8, 13, 2.8)
    a.poly([(227, 59), (231, 44), (238, 47), (244, 37), (253, 59)], CLIFF, 2.4)
    a.poly([(238, 47), (244, 38), (246, 50)], CLIFF, 3.4, False)
    a.im.save(f"{MAPS}/cianwood_bits.png")


# ---------------------------------------------------------------- arena

def paint_arena():
    """Poste da alavanca (64 × 88, pé em 32, 80): pronta, puxada e travada. E a insígnia Tempestade no tatame."""
    a = Art(192, 88)
    for k in range(3):
        b = Art(64, 88)
        b.box(16, 58, 47, 80, ROCK, 2.2)
        for x in (24, 32, 40):
            b.rect(x, 60, x, 79, ROCK[1])
        b.rect(17, 69, 46, 69, ROCK[1])
        b.box(18, 50, 45, 57, CEDAR, 2.5)
        b.ball(32, 44, 11, 10, IRON, 2.0 if k < 2 else 1.2)
        for q in range(8):
            t = q * math.tau / 8 + k * 0.4
            b.rect(32 + math.cos(t) * 10 - 1, 44 + math.sin(t) * 9 - 1, 32 + math.cos(t) * 10, 44 + math.sin(t) * 9, IRON[3 if k < 2 else 2])
        b.ball(32, 44, 4.6, 4, BRASS, 2.8 if k == 0 else 1.6)
        tip = [(44, 11), (57, 38), (55, 28)][k]
        b.line([(32, 44), tip], 5.4, INK)
        b.line([(32, 44), tip], 3.2, IRON[3 if k < 2 else 1])
        b.line([(31, 43), (tip[0] - 1, tip[1] - 1)], 1.1, IRON[4 if k < 2 else 2])
        b.ball(tip[0], tip[1], 5.4, 5.4, RED if k < 2 else IRON, 2.8 if k == 0 else 1.8)
        if k == 0:
            b.ball(tip[0] - 1.6, tip[1] - 1.8, 1.8, 1.6, PAPER, 4, False)
        if k == 2:  # corda enrolada: descansando
            for y in range(24, 40, 4):
                b.line([(36 + (40 - y) * 0.2, y + 6), (44 + (40 - y) * 0.2, y + 2)], 2.4, PAPER[2])
        a.im.paste(b.im, (k * 64, 0))
    os.makedirs(ARENA, exist_ok=True)
    a.im.save(f"{ARENA}/post.png")
    c = Art(120, 120)  # Insígnia Tempestade: o punho no meio da onda redonda
    c.ball(60, 60, 53, 53, INDIGO, 1.4)
    c.ball(60, 60, 47, 47, STRAW, 2.6)
    ring = []
    for k in range(270):  # nove ondas que quebram para o mesmo lado
        t, u = k * math.tau / 270, k % 30 / 30
        r = 31 + 15 * u ** 1.5
        ring.append((60 + math.cos(t + 0.10 * u * u) * r, 60 + math.sin(t + 0.10 * u * u) * r))
    c.poly(ring, SEA, 2.6)
    for k in range(9):
        t = k * math.tau / 9
        c.line([(60 + math.cos(t + q * 0.066) * (30 + 15 * (q / 10) ** 1.5), 60 + math.sin(t + q * 0.066) * (30 + 15 * (q / 10) ** 1.5)) for q in range(3, 11)], 3.4, FOAM[3])
    c.ball(60, 60, 27, 27, RED, 1.9)
    fist(c, 60, 55, 1.6)
    c.im.save(f"{ARENA}/crest.png")


# ---------------------------------------------------------------- cartão

def paint_card():
    """Fundo do cartão, 480 × 270: a cachoeira entre os costões, o mar ao lado e o tatame molhado na frente."""
    a = Art(480, 270)
    for y in range(270):
        for x in range(480):
            if y < 178:
                a.tone(x, y, ramp("3c6c9c 5c98bc 8cc4d4 c8e8e0 f8f8e4"), 1.0 + y / 178 * 2.0 + (noise(x / 40, y / 9, 3) - 0.5) * 1.6)
            elif y < 206:
                a.tone(x, y, SEA, 2.0 + (noise(x / 16, y / 2, 4) - 0.5) * 2.2 - (y - 178) / 30)
            else:
                k = (y - 196) / 74
                u = (x - 240) / (0.4 + k) + 1000
                t = 2.2 + (0.4 if y % 2 else 0) + (noise(x / 14, y / 5, 5) - 0.5)
                line = int(u // 46) != int((u - 1.6 / (0.4 + k)) // 46) or int(math.log(0.4 + k) * 9) != int(math.log(0.4 + k - 1 / 74) * 9)
                a.tone(x, y, STRAW, 0.3 if line else t - 0.3 + k * 0.6)
    for (pts, v) in (([(0, 0), (150, 0), (140, 40), (158, 90), (146, 140), (164, 206), (0, 214)], 2.0), ([(330, 0), (480, 0), (480, 60), (468, 214), (316, 206), (332, 150), (318, 90), (336, 40)], 1.6)):
        a.poly(pts, CLIFF, v, True, 1.0)
    for k in range(70):
        x, y = h2(k, 1) * 480, h2(k, 2) * 200
        if a.px[int(x), int(y)][:3] in CLIFF:
            a.line([(x, y), (x + 14 + 20 * h2(k, 3), y + 3)], 2, CLIFF[1 if k % 2 else 3])
    for y in range(0, 206):  # a queda
        for x in range(150, 336):
            edge = 5 * math.sin(y * 0.07) + 3 * math.sin(y * 0.19)
            if 156 + edge < x < 328 - edge:
                t = 2.5 + (noise(x / 4, y / 34, 6) - 0.5) * 3.4 - (1.2 if x < 162 + edge or x > 322 - edge else 0)
                a.tone(x, y, FOAM, t)
    froth(a, [(148 + k * 7.4, 206 + 4 * math.sin(k * 1.7), 11 + 4 * h2(k, 5), 8) for k in range(26)])

    def put(im, x, foot, k=1):
        im = im.resize((im.width * k, im.height * k), 0)
        a.im.alpha_composite(im, (int(x - 48 * k), int(foot - 58 * k)))
    put(bamboo(2).im, 26, 224, 2)
    put(bamboo(5).im, 452, 222, 2)
    put(sack().im, 122, 262, 2)
    put(gong().im, 392, 258, 2)
    os.makedirs(ARENA, exist_ok=True)
    a.im.convert("RGB").save(f"{ARENA}/card.png")


JOBS = {k[6:]: v for k, v in list(globals().items()) if k.startswith("paint_") and callable(v)}
if __name__ == "__main__":
    for job in sys.argv[1:] or ["pieces", "house", "wave", "bits", "arena", "card"]:
        JOBS[job]()
        print(job)
