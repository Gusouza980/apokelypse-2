#!/usr/bin/env python3
"""Arte do Ginásio de Olivine (plano docs/plans/2026-12-24-johto.md, J9): as peças da sala da lanterna do farol, as faces de parede e os
pisos das salas, o espelho giratório nos oito rumos, a lente que gira, os barcos, a rosa dos ventos, a arena e o fundo do cartão.
Tudo desenhado aqui, em px de arte (1 px = 2 px de mundo), com luz de cima-esquerda e a classe Art de paint_goldenrod. Só PIL.
Uso: python3 tools/paint_olivine.py [pieces|house|mirror|lens|boats|rose|arena|card]...; depois godot --headless --import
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
MAPS, ARENA = os.path.join(ROOT, "assets/maps"), os.path.join(ROOT, "assets/arena/olivine")
INK = g.INK = (14, 18, 38)

SEA = ramp("0a1430 122448 1c3a66 2f6088 6aa4b8")
STONE = ramp("2a3350 4a5874 7488a0 a2b2bc d6dcd2")
BRASS = ramp("4a2a20 8a5228 c48834 ecc25a fff2b8")
IRON = ramp("161c32 2a3452 46567a 7288a2 aabeca")
GLASS = ramp("28526e 4a90a6 88cad0 c6f0e8 ffffff")
WOOD = ramp("2c1c2c 523446 7c5050 a87860 d6ac84")
RED = ramp("481228 8a2436 c84240 ee7a5a ffc09a")
WOOL = ramp("6e5c80 a894a8 d4c4c4 f0e6d8 fffcf0")
TEAL = ramp("10303c 1c5458 34807a 64b09c a8dcc0")
NAVY = ramp("141c44 22346c 385698 5e84c0 a0c0e4")
STRAW = ramp("5a3a2c 90643a c49450 e6c274 fff0b0")
YEL = ramp("8a5a20 d09428 f4c83c fce878 fffbd0")


def gear(a, cx, cy, r, teeth, pal, v=2.4, hole=True, sq=1.0):
    """Engrenagem de frente (sq < 1: deitada)."""
    pts = []
    for k in range(teeth * 4):
        q = r if k % 4 in (0, 1) else r - max(2, r * 0.2)
        t = math.tau * (k + 0.5) / (teeth * 4)
        pts.append((cx + math.cos(t) * q, cy + math.sin(t) * q * sq))
    a.poly(pts, pal, v)
    if hole and r > 6:
        a.ball(cx, cy, r * 0.62, r * 0.62 * sq, [INK, pal[0], pal[0], pal[1], pal[1]], 1.8, False)
        for k in range(4):
            t = math.pi * k / 4
            c, s = math.cos(t) * r * 0.62, math.sin(t) * r * 0.62 * sq
            a.line([(cx - c, cy - s), (cx + c, cy + s)], max(1.4, r * 0.12), pal[2])
    a.ball(cx, cy, max(2, r * 0.22), max(2, r * 0.22 * sq), pal, 3)


# ---------------------------------------------------------------- peças do salão

def mirror():
    """Berço do espelho: tripé de ferro e aro de latão. O disco dentro do aro é do paint_mirror (a silhueta não muda)."""
    a = Art(96, 80)
    a.shadow(50, 58, 23, 7)
    a.cyl(36, 53, 59, 56, STONE, 2.2, 4)
    for s in (-1, 1):
        a.line([(48 + s * 3, 44), (48 + s * 9, 53)], 4.6, INK)
        a.line([(48 + s * 3, 44), (48 + s * 9, 53)], 2.4, IRON[3 if s < 0 else 2])
    a.line([(48, 42), (48, 54)], 5, INK)
    a.line([(48, 42), (48, 54)], 3, BRASS[2])
    a.line([(47, 42), (47, 54)], 1, BRASS[4])
    a.ball(48, 27, 18.5, 18.5, BRASS, 2.3)
    a.ball(48, 27, 14.5, 14.5, [INK, IRON[0], IRON[1], IRON[1], IRON[2]], 1.6)
    for k in range(8):
        t = math.tau * k / 8
        a.ball(48 + math.cos(t) * 16.6, 27 + math.sin(t) * 16.6, 1.5, 1.5, BRASS, 3.4, False)
    for s in (-1, 1):
        a.ball(48 + s * 19, 27, 3, 4, IRON, 2.6)
    return a


def lantern():
    """A lanterna: pedestal de pedra e latão, com o tambor de vidro. O miolo (Ampharos e lente) é animado por cima."""
    a = Art(96, 80)
    a.shadow(50, 60, 40, 9)
    a.cyl(16, 58, 79, 62, STONE, 2.0, 7)
    a.cyl(21, 52, 74, 56, IRON, 2.3, 6)
    for k in range(9):
        x = 23 + k * 6.2
        a.ball(x, 56 + 4.6 * math.sqrt(max(0, 1 - ((x - 48) / 28) ** 2)), 1.6, 1.6, BRASS, 3, False)
    # tambor: o fundo escuro da lente
    for y in range(8, 54):
        for x in range(24, 72):
            u = (x + 0.5 - 48) / 24
            a.tone(x, y, [INK, SEA[0], SEA[1], SEA[2], GLASS[0]], 1.6 + 0.9 * (1 - abs(u)) - 0.8 * (y - 8) / 46)
    for x in (23, 72):
        a.rect(x, 8, x, 53, INK)
    a.cyl(22, 49, 73, 52, BRASS, 2.6, 5)
    # cúpula
    a.poly([(20, 10), (27, 4), (38, 0), (58, 0), (69, 4), (76, 10), (76, 13), (20, 13)], TEAL, 2.5)
    a.rect(19, 12, 77, 13, BRASS[3])
    a.rect(19, 14, 77, 14, INK)
    a.ball(48, 1, 3, 3, BRASS, 3)
    return a


def lens():
    """Painel sobressalente da lente de Fresnel num carrinho."""
    a = Art(96, 80)
    a.shadow(50, 58, 30, 6)
    for x in (26, 68):
        gear(a, x, 55, 5, 6, IRON, 2.2, False)
    a.box(18, 47, 77, 51, WOOD, 2.6)
    a.poly([(24, 47), (22, 8), (74, 8), (72, 47)], BRASS, 2.2)
    a.ball(48, 27.5, 21, 17.5, GLASS, 1.7)
    for r in (18, 14, 10):  # os anéis
        for k in range(70):
            t = math.tau * k / 70
            c = GLASS[4 if t > 3.3 and t < 5.1 else 0 if 0.2 < t < 2 else 1]
            a.put(48 + math.cos(t) * r, 27.5 + math.sin(t) * r * 0.83, c)
    a.ball(48, 27.5, 6, 5, GLASS, 2.8, False)
    a.line([(37, 17), (43, 13)], 1.6, GLASS[4])
    a.poly([(66, 47), (74, 47), (80, 40), (70, 42)], WOOL, 3)  # pano de limpeza
    return a


def gears():
    """O mecanismo do farol: três engrenagens no quadro de ferro, com a corda e o peso."""
    a = Art(96, 80)
    a.shadow(50, 58, 38, 6)
    a.box(12, 52, 83, 57, IRON, 2.0)
    for x in (14, 77):
        a.box(x, 12, x + 4, 52, IRON, 2.6)
    a.box(12, 8, 83, 12, IRON, 3)
    gear(a, 36, 33, 19, 12, BRASS, 2.3)
    gear(a, 62, 24, 11, 8, BRASS, 2.7)
    gear(a, 64, 43, 8, 7, IRON, 3.0)
    a.line([(73, 12), (73, 34)], 1.6, WOOL[2])
    a.box(69, 34, 77, 45, IRON, 1.6)
    a.rect(71, 38, 75, 39, BRASS[3])
    return a


def clock():
    """Relógio de peso do faroleiro."""
    a = Art(96, 80)
    a.shadow(50, 58, 20, 5)
    a.box(34, 10, 61, 57, WOOD, 2.0)
    a.poly([(31, 11), (48, 1), (65, 11)], WOOD, 2.8)
    a.ball(48, 21, 10, 10, WOOL, 3.0)
    for k in range(12):
        t = math.tau * k / 12
        a.put(48 + math.cos(t) * 8, 21 + math.sin(t) * 8, INK)
    a.line([(48, 21), (48, 14)], 1.2, INK)
    a.line([(48, 21), (53, 23)], 1.2, RED[1])
    a.rect(39, 35, 56, 52, INK)
    a.line([(48, 35), (44, 45)], 1.2, BRASS[2])
    a.ball(44, 46, 4, 4, BRASS, 3)
    a.line([(53, 35), (53, 41)], 1, WOOL[2])
    a.rect(52, 41, 54, 47, IRON[3])
    return a


def buoy():
    """Boia de sino, vermelha e branca, fora d'água."""
    a = Art(96, 80)
    a.shadow(51, 58, 24, 7)
    a.cyl(28, 44, 67, 53, RED, 2.2, 6)
    a.rect(28, 48, 67, 50, WOOL[3])
    for x in range(28, 68):
        if x > 58:
            a.put(x, 49, WOOL[1])
    for s in (-1, 1):
        a.line([(48 + s * 14, 43), (48 + s * 5, 16)], 4, INK)
        a.line([(48 + s * 14, 43), (48 + s * 5, 16)], 2, RED[3 if s < 0 else 1])
    a.line([(38, 33), (58, 33)], 2, IRON[2])
    a.poly([(43, 32), (45, 22), (51, 22), (53, 32), (55, 34), (41, 34)], BRASS, 2.6)
    a.ball(48, 36, 2, 2, BRASS, 2)
    a.cyl(43, 12, 52, 16, IRON, 2.4, 2)
    a.ball(48, 9, 4, 4, GLASS, 2.0)
    a.line([(66, 53), (74, 57), (82, 55)], 2.6, IRON[1])
    return a


def desk():
    """Escrivaninha do faroleiro: diário de bordo, tinteiro, luminária e a caneca."""
    a = Art(96, 80)
    a.shadow(50, 58, 38, 6)
    a.box(12, 34, 83, 40, WOOD, 3.0)
    a.box(14, 41, 34, 57, WOOD, 2.0)
    a.box(62, 41, 81, 57, WOOD, 1.8)
    a.rect(35, 41, 61, 52, INK)
    for x, y in ((17, 44), (17, 51), (65, 44), (65, 51)):
        a.rect(x, y, x + 14, y, WOOD[0])
        a.rect(x + 6, y + 2, x + 8, y + 3, BRASS[3])
    a.poly([(34, 35), (38, 26), (48, 28), (58, 26), (62, 35), (48, 37)], WOOL, 3.4)
    a.line([(48, 28), (48, 36)], 1, WOOL[0])
    for k in range(3):
        a.line([(40, 29 + k * 2), (46, 30 + k * 2)], 0.8, NAVY[2])
        a.line([(51, 30 + k * 2), (57, 29 + k * 2)], 0.8, NAVY[2])
    a.line([(72, 34), (72, 20)], 2, BRASS[2])
    a.poly([(64, 21), (68, 13), (76, 13), (80, 21)], TEAL, 2.8)
    a.rect(66, 22, 78, 23, YEL[3])
    a.cyl(19, 27, 26, 33, RED, 2.6, 2, [WOOD[0]] * 5)
    a.line([(27, 28), (30, 30), (27, 32)], 1.2, RED[2])
    return a


def bunk():
    """Beliche de marinheiro com colcha de retalhos."""
    a = Art(96, 80)
    a.shadow(50, 58, 39, 6)
    a.box(10, 6, 14, 57, WOOD, 2.4)
    a.box(81, 6, 85, 57, WOOD, 2.0)
    for y, pal in ((14, NAVY), (40, RED)):
        a.box(15, y, 80, y + 9, WOOL, 2.6)
        for k in range(6):
            q = pal if k % 2 else WOOL
            a.poly([(32 + k * 8, y - 1), (40 + k * 8, y - 1), (40 + k * 8, y + 10), (32 + k * 8, y + 10)], q, 2.4 if k % 2 else 3, False)
        a.ball(22, y, 7, 4, WOOL, 3.4)
        a.box(14, y + 10, 81, y + 13, WOOD, 2.6)
    for y in range(28, 58, 7):
        a.rect(74, y, 80, y + 1, WOOD[3])
    a.rect(73, 27, 73, 57, INK)
    return a


def stove():
    """Fogareiro de ferro com a chaleira. A brasa é parada: não é perigo."""
    a = Art(96, 80)
    a.shadow(50, 58, 24, 6)
    a.cyl(60, 0, 66, 26, IRON, 2.2, 2)
    for x in (32, 62):
        a.rect(x, 52, x + 3, 58, INK)
    a.cyl(28, 28, 69, 52, IRON, 2.0, 5)
    a.box(38, 36, 57, 48, IRON, 1.2)
    a.rect(41, 39, 54, 45, RED[1])
    for x in (44, 48, 52):
        a.rect(x, 38, x, 46, INK)
    a.ball(43, 22, 8, 6, TEAL, 2.8)
    a.line([(36, 21), (31, 17)], 2.4, TEAL[2])
    a.line([(38, 17), (43, 12), (48, 17)], 1.2, BRASS[2])
    return a


def shelf():
    """Prateleira do óleo: latas, funis e vidros de lampião."""
    a = Art(96, 80)
    a.shadow(50, 58, 38, 6)
    a.box(12, 6, 83, 57, WOOD, 1.0)
    for y in (22, 39, 55):
        a.box(12, y, 83, y + 2, WOOD, 3)
    rnd = random.Random(4)
    for y in (22, 39, 55):
        x = 16
        while x < 74:
            k = rnd.randint(0, 3)
            if k == 0:
                a.cyl(x, y - 11, x + 8, y - 2, [BRASS, TEAL, RED][rnd.randint(0, 2)], 2.5, 1)
                a.rect(x + 2, y - 7, x + 6, y - 5, WOOL[3])
                x += 12
            elif k == 1:
                a.poly([(x, y - 1), (x + 1, y - 7), (x + 3, y - 12), (x + 5, y - 12), (x + 7, y - 7), (x + 8, y - 1)], GLASS, 2)
                x += 11
            elif k == 2:
                a.box(x, y - 8, x + 9, y - 1, NAVY, 2.4)
                a.line([(x + 9, y - 6), (x + 12, y - 11)], 1.4, IRON[3])
                x += 14
            else:
                a.ball(x + 4, y - 5, 4, 4, BRASS, 2.6)
                x += 11
    return a


def barrel():
    a = Art(96, 80)
    a.shadow(50, 58, 32, 6)
    for x, y, h in ((22, 34, 21), (46, 30, 26)):
        a.cyl(x, y, x + 21, y + h, WOOD, 2.4, 4)
        for q in (4, h - 4):
            for i in range(22):
                a.put(x + i, y + q + round(3 * math.sqrt(max(0, 1 - ((i - 10.5) / 11) ** 2))), IRON[3 if i < 8 else 1])
    a.box(70, 44, 83, 56, WOOD, 3)
    a.line([(70, 44), (83, 56)], 1.6, WOOD[1])
    for k in range(4):  # maçãs na caixa
        a.ball(72 + k * 3.4, 43 - k % 2, 2.4, 2.4, RED, 3)
    return a


def anchor():
    """Âncora encostada num cepo, com corrente."""
    a = Art(96, 80)
    a.shadow(50, 58, 36, 7)
    a.line([(48, 10), (48, 52)], 8, INK)
    a.line([(48, 10), (48, 52)], 5, IRON[2])
    a.line([(47, 10), (47, 52)], 1.4, IRON[4])
    arc = [(48 + math.cos(t) * 28, 28 + math.sin(t) * 25) for t in [math.pi * (0.06 + 0.88 * k / 12) for k in range(13)]]
    a.line(arc, 9, INK)
    a.line(arc, 6, IRON[2])
    a.line([(x - 1, y - 1) for x, y in arc], 1.6, IRON[4])
    for s in (-1, 1):
        a.poly([(48 + s * 24, 32), (48 + s * 36, 34), (48 + s * 30, 19)], IRON, 2.7)
    a.line([(30, 17), (66, 17)], 7, INK)
    a.line([(30, 17), (66, 17)], 4, WOOD[3])
    ring = [(48 + math.cos(math.tau * k / 14) * 6, 6 + math.sin(math.tau * k / 14) * 5) for k in range(15)]
    a.line(ring, 4, INK)
    a.line(ring, 2, IRON[4])
    for k in range(8):
        a.ball(56 + k * 4, 50 + math.sin(k * 0.9) * 3 + k * 0.6, 2.4, 1.9, IRON, 2.6 + (k % 2) * 0.7)
    return a


def scope():
    """Luneta de latão no tripé, apontada para o mar."""
    a = Art(96, 80)
    a.shadow(50, 58, 24, 6)
    for x in (30, 48, 66):
        a.line([(48, 32), (x, 57)], 4, INK)
        a.line([(48, 32), (x, 57)], 2, WOOD[3 if x < 50 else 2])
    a.line([(40, 47), (57, 47)], 1.4, BRASS[2])
    a.poly([(22, 34), (20, 40), (44, 32), (42, 25)], WOOD, 2.6)
    a.poly([(42, 24), (45, 34), (66, 26), (62, 16)], BRASS, 2.5)
    a.poly([(61, 14), (67, 28), (78, 23), (72, 9)], BRASS, 3)
    a.poly([(72, 9), (78, 23), (80, 22), (74, 8)], GLASS, 3)
    a.ball(48, 32, 4, 4, IRON, 2.8)
    return a


def bell():
    """Sino de neblina no cavalete."""
    a = Art(96, 80)
    a.shadow(50, 58, 32, 6)
    for s in (-1, 1):
        a.line([(48 + s * 20, 12), (48 + s * 27, 57)], 6, INK)
        a.line([(48 + s * 20, 12), (48 + s * 27, 57)], 4, WOOD[3 if s < 0 else 2])
    a.box(23, 8, 72, 13, WOOD, 3)
    a.poly([(38, 17), (58, 17), (62, 38), (68, 46), (28, 46), (34, 38)], BRASS, 2.4)
    a.rect(29, 43, 67, 44, BRASS[1])
    a.line([(40, 20), (37, 38)], 1.8, BRASS[4])
    a.ball(48, 49, 3.4, 3.4, IRON, 2.6)
    a.line([(48, 52), (52, 57)], 1.6, WOOL[2])
    return a


def nest():
    """Ninho do Ampharos: palha e cobertor de lã num estrado redondo, com a bola e a tigela."""
    a = Art(96, 80)
    a.shadow(50, 59, 42, 9)
    a.ball(48, 47, 41, 14, STRAW, 1.7)
    rnd = random.Random(8)
    for _ in range(90):
        t = rnd.random() * math.tau
        r = 0.82 + rnd.random() * 0.2
        x, y = 48 + math.cos(t) * 40 * r, 47 + math.sin(t) * 13 * r
        a.line([(x, y), (x + rnd.randint(-5, 5), y - rnd.randint(1, 4))], 1.1, STRAW[rnd.randint(2, 4)])
    a.ball(48, 45, 30, 8, [WOOD[0], STRAW[0], STRAW[0], STRAW[1], STRAW[1]], 2.2, False)
    a.ball(37, 42, 17, 8, WOOL, 2.5)
    for k in range(9):
        a.ball(24 + k * 3.4, 40 + (k % 3) * 3 - 2, 3.4, 3, WOOL, 3.0, False)
    a.ball(66, 44, 6, 6, RED, 2.7)
    a.line([(60, 44), (72, 44)], 1.6, WOOL[4])
    a.cyl(76, 50, 87, 54, NAVY, 2.6, 2, WOOL)
    return a


def flags():
    """Mastro de sinais: três bandeiras num varal inclinado."""
    a = Art(96, 80)
    a.shadow(50, 58, 20, 5)
    a.cyl(38, 53, 57, 56, STONE, 2.2, 3)
    a.line([(48, 2), (48, 54)], 5, INK)
    a.line([(48, 2), (48, 54)], 3, WOOD[3])
    a.ball(48, 2, 3, 3, BRASS, 3)
    a.line([(48, 8), (84, 14)], 1.4, WOOL[2])
    a.line([(48, 26), (12, 30)], 1.4, WOOL[2])
    for x, y, k in ((52, 9, 0), (68, 12, 1), (18, 30, 2), (33, 28, 3)):
        pts = [(x, y), (x + 13, y + 2), (x + 12, y + 14), (x + 6, y + 12), (x, y + 13)]
        a.poly(pts, [NAVY, RED, YEL, WOOL][k], 2.6)
        if k == 0:
            a.poly([(x + 4, y + 4), (x + 9, y + 5), (x + 9, y + 10), (x + 4, y + 9)], WOOL, 3, False)
        elif k == 1:
            a.line([(x + 1, y + 1), (x + 11, y + 12)], 2.4, WOOL[4])
            a.line([(x + 12, y + 3), (x + 1, y + 11)], 2.4, WOOL[4])
        elif k == 2:
            a.ball(x + 6, y + 7, 3, 3, [INK] * 5, 2, False)
        else:
            a.rect(x + 1, y + 5, x + 11, y + 8, RED[2])
    return a


def lamp():
    """Lampião de latão num poste baixo."""
    a = Art(96, 80)
    a.shadow(50, 58, 14, 5)
    a.cyl(40, 53, 55, 56, IRON, 2.2, 3)
    a.line([(48, 26), (48, 54)], 5, INK)
    a.line([(48, 26), (48, 54)], 3, BRASS[2])
    a.line([(47, 26), (47, 54)], 1, BRASS[4])
    a.box(39, 8, 56, 26, BRASS, 1.4)
    for y in range(10, 25):
        for x in range(41, 55):
            d = math.hypot(x - 47.5, (y - 18) * 0.8)
            a.put(x, y, YEL[4] if d < 2.6 else YEL[3] if d < 4.6 else YEL[2] if d < 6.4 else YEL[1])
    a.rect(47, 9, 48, 14, BRASS[1])
    a.poly([(36, 8), (43, 2), (52, 2), (59, 8)], TEAL, 2.8)
    a.ball(48, 1, 2, 2, BRASS, 3)
    return a


def bench():
    """Bancada do polidor: disco de esmeril, prismas e a lente em andamento."""
    a = Art(96, 80)
    a.shadow(50, 58, 39, 6)
    a.box(11, 36, 84, 42, WOOD, 3)
    for x in (14, 76):
        a.box(x, 43, x + 5, 57, WOOD, 2)
    a.rect(20, 50, 75, 51, WOOD[2])
    a.rect(20, 52, 75, 52, INK)
    a.ball(26, 26, 10, 10, STONE, 2.4)
    a.ball(26, 26, 3, 3, IRON, 3)
    a.line([(36, 34), (40, 24)], 2, IRON[3])
    a.poly([(46, 36), (52, 18), (59, 36)], GLASS, 2.6)
    a.line([(52, 19), (54, 35)], 1, GLASS[4])
    a.poly([(61, 36), (65, 27), (70, 36)], GLASS, 1.9)
    a.ball(76, 31, 6, 5, GLASS, 3)
    return a


def ship():
    """Navio na garrafa, no pedestal."""
    a = Art(96, 80)
    a.shadow(50, 58, 30, 6)
    a.box(22, 44, 73, 57, WOOD, 2.2)
    a.rect(34, 49, 61, 52, BRASS[3])
    for x in (28, 64):
        a.rect(x, 39, x + 3, 43, WOOD[3])
    a.ball(44, 26, 26, 15, [SEA[1], SEA[2], GLASS[0], GLASS[1], GLASS[3]], 2.0)
    a.box(69, 22, 79, 30, [GLASS[0], GLASS[1], GLASS[1], GLASS[2], GLASS[3]], 2)
    a.box(80, 21, 84, 31, WOOD, 2.8)
    a.poly([(26, 32), (62, 32), (57, 38), (31, 38)], WOOD, 3)
    a.line([(44, 14), (44, 32)], 1.4, WOOD[1])
    a.poly([(46, 15), (57, 29), (46, 29)], WOOL, 3.4)
    a.poly([(42, 17), (42, 29), (32, 29)], WOOL, 2.8)
    a.line([(26, 18), (36, 13)], 1.6, GLASS[4])
    return a


def wheel():
    """Roda de leme no pedestal."""
    a = Art(96, 80)
    a.shadow(50, 58, 20, 6)
    a.poly([(42, 30), (54, 30), (59, 57), (37, 57)], WOOD, 2.0)
    for k in range(8):
        t = math.tau * k / 8 + 0.2
        a.line([(48, 27), (48 + math.cos(t) * 24, 27 + math.sin(t) * 24)], 4, INK)
        a.line([(48, 27), (48 + math.cos(t) * 24, 27 + math.sin(t) * 24)], 2, WOOD[3])
        a.ball(48 + math.cos(t) * 23, 27 + math.sin(t) * 23, 2.2, 2.2, WOOD, 3.4)
    ring = [(48 + math.cos(math.tau * k / 28) * 16, 27 + math.sin(math.tau * k / 28) * 16) for k in range(29)]
    a.line(ring, 7, INK)
    a.line(ring, 4.6, WOOD[2])
    a.line([(x - 0.8, y - 0.8) for x, y in ring], 1.4, WOOD[4])
    a.ball(48, 27, 5, 5, BRASS, 3)
    return a


def low(kind):
    a = Art(96, 80)
    cx, cy = 48, 40
    rnd = random.Random(kind)
    if kind == 0:  # corda enrolada
        a.shadow(cx + 2, cy + 3, 20, 11)
        for r in (17, 12, 7):
            pts = [(cx + math.cos(math.tau * k / 24) * r, cy + math.sin(math.tau * k / 24) * r * 0.6) for k in range(25)]
            a.line(pts, 6, INK)
            a.line(pts, 4, STRAW[2])
            for k in range(0, 24, 2):
                a.put(pts[k][0], pts[k][1] - 1, STRAW[4])
                a.put(pts[k][0], pts[k][1] + 1, STRAW[1])
        a.line([(cx + 16, cy + 3), (cx + 27, cy + 9), (cx + 34, cy + 6)], 3, STRAW[2])
    elif kind == 1:  # carta náutica
        a.shadow(cx + 2, cy + 3, 27, 14)
        a.poly([(cx - 26, cy - 9), (cx + 23, cy - 13), (cx + 27, cy + 10), (cx - 22, cy + 14)], WOOL, 3, True, 0.4)
        a.flat([(cx - 18, cy - 5), (cx - 6, cy - 8), (cx - 2, cy + 2), (cx - 13, cy + 8)], TEAL[3])
        a.flat([(cx + 8, cy - 7), (cx + 18, cy - 6), (cx + 15, cy + 4)], TEAL[3])
        for k in range(7):
            a.rect(cx - 5 + k * 3, cy + 5 - k, cx - 4 + k * 3, cy + 5 - k, RED[2])
    elif kind == 2:  # engrenagens soltas
        a.shadow(cx, cy + 3, 22, 11)
        gear(a, cx - 8, cy, 11, 9, BRASS, 2.0, True, 0.7)
        gear(a, cx + 11, cy + 4, 7, 7, IRON, 2.6, True, 0.7)
    elif kind == 3:  # conchas e estrela-do-mar
        a.shadow(cx, cy + 3, 18, 8)
        a.poly(g.star(cx - 6, cy, 5, 9, 4), RED, 2.8)
        a.ball(cx + 9, cy + 3, 5, 4, WOOL, 3)
        for k in (-2, 0, 2):
            a.line([(cx + 9, cy + 6), (cx + 9 + k * 1.6, cy)], 0.8, WOOL[1])
    elif kind == 4:  # poça de maresia
        for y in range(80):
            for x in range(96):
                d = ((x - cx) / 25) ** 2 + ((y - cy) / 12) ** 2 + (noise(x / 8, y / 5, 7) - 0.5) * 0.7
                if d < 0.9:
                    a.put(x, y, GLASS[2] if (y - x // 3) % 13 == 0 and d < 0.5 else SEA[2] if d < 0.75 else SEA[3], 150)
    elif kind == 5:  # tapete redondo de lã
        a.shadow(cx + 1, cy + 2, 33, 17)
        for r, c in ((32, NAVY), (27, WOOL), (22, RED), (12, WOOL)):
            a.ball(cx, cy, r, r * 0.52, [c[1], c[2], c[2], c[3], c[3]], 2.0, r == 32)
        a.poly(g.star(cx, cy, 8, 10, 4), NAVY, 2.2, False)
    elif kind == 6:  # ferramentas
        a.shadow(cx, cy + 3, 21, 8)
        a.line([(cx - 16, cy + 5), (cx + 4, cy - 6)], 5, INK)
        a.line([(cx - 16, cy + 5), (cx + 4, cy - 6)], 3, IRON[3])
        a.ball(cx + 6, cy - 7, 5, 4, IRON, 3)
        a.line([(cx - 2, cy + 8), (cx + 18, cy + 2)], 4, INK)
        a.line([(cx - 2, cy + 8), (cx + 8, cy + 5)], 2.4, RED[2])
        a.line([(cx + 8, cy + 5), (cx + 18, cy + 2)], 2, IRON[4])
    elif kind == 7:  # alçapão da escada
        a.shadow(cx + 1, cy + 2, 33, 19)
        a.box(cx - 28, cy - 14, cx + 27, cy + 14, BRASS, 2.0)
        a.box(cx - 24, cy - 10, cx + 23, cy + 10, WOOD, 2.2)
        for k in range(1, 4):
            a.rect(cx - 24, cy - 10 + k * 5, cx + 23, cy - 10 + k * 5, WOOD[0])
        for x in (cx - 18, cx + 15):
            a.rect(x, cy - 14, x + 3, cy + 6, IRON[2])
        a.ball(cx, cy + 5, 5, 3, IRON, 3)
    elif kind == 8:  # rede de pesca
        for k in range(-7, 8):
            for q in range(40):
                u = q / 39
                x1, y1 = cx - 26 + u * 52, cy + k * 2.6 + math.sin(u * 5 + k) * 3 * (1 - abs(k) / 9)
                if abs(k) < 7 and q % 2 == 0:
                    a.put(x1, y1, TEAL[3])
                x2, y2 = cx + k * 3.7 + math.sin(u * 4) * 3, cy - 17 + u * 34
                if q % 2 == 0:
                    a.put(x2, y2, TEAL[2])
        for k in range(6):
            t = math.tau * k / 6
            a.ball(cx + math.cos(t) * 27, cy + math.sin(t) * 16, 3, 3, RED if k % 2 else WOOL, 3)
    else:  # prismas caídos, com o arco de cor que jogam no chão
        a.shadow(cx, cy + 3, 18, 8)
        for k, c in enumerate((RED[3], YEL[3], TEAL[3], NAVY[3])):
            a.line([(cx + 8, cy + 2 + k * 2), (cx + 28, cy + 6 + k * 3)], 2, c, 120)
        a.poly([(cx - 12, cy + 5), (cx - 3, cy - 9), (cx + 6, cy + 5)], GLASS, 2.6)
        a.poly([(cx - 20, cy + 7), (cx - 14, cy - 1), (cx - 9, cy + 7)], GLASS, 2)
    return a


PIECES = [mirror, lantern, lens, gears, clock, buoy, desk, bunk, stove, shelf, barrel, anchor, scope, bell, nest, flags, lamp, bench, ship, wheel]


def paint_pieces():
    cells = [f() for f in PIECES] + [low(k) for k in range(10)]
    rows = -(-len(cells) // 4)
    im = Image.new("RGBA", (384, rows * 80), (0, 0, 0, 0))
    for i, a in enumerate(cells):
        im.paste(a.im, (i % 4 * 96, i // 4 * 80))
    im.save(f"{MAPS}/olivine.png")


# ---------------------------------------------------------------- faces (48 px) e pisos (64 × 64)

def faces(a):
    def plate(x0, body):
        s = Art(64, 48)
        body(s)
        s.rect(0, 0, 63, 1, BRASS[2])
        s.rect(0, 0, 63, 0, BRASS[4])
        s.rect(0, 2, 63, 2, INK)
        s.rect(0, 44, 63, 47, STONE[1])
        s.rect(0, 44, 63, 44, STONE[3])
        s.rect(0, 43, 63, 43, INK)
        s.rect(0, 47, 63, 47, INK)
        a.im.paste(s.im, (x0 * 64, 0))

    def stone(s, v=2.0, seed=0):
        for y in range(48):
            r = y // 9
            for x in range(64):
                q = (x + (r % 2) * 10) % 64
                i, j = q % 20, y % 9
                k = h2(q // 20, r, seed + 9)
                t = v + (k - 0.5) * 0.8 + (noise(x / 5, y / 3, seed) - 0.5) * 0.7
                t = 0.4 if i == 0 or j == 8 else t + 0.8 if j == 0 or i == 1 else t
                s.tone(x, y, STONE, t - y * 0.012)

    def plain(s):
        stone(s, 2.0, 1)
        s.ball(32, 22, 12, 12, BRASS, 2.4)
        s.ball(32, 22, 8.5, 8.5, [SEA[0], SEA[1], SEA[1], SEA[2], SEA[3]], 2.0)
        for k in range(6):
            t = math.tau * k / 6
            s.ball(32 + math.cos(t) * 10.4, 22 + math.sin(t) * 10.4, 1.1, 1.1, BRASS, 4, False)
        s.line([(28, 18), (31, 16)], 1.2, GLASS[3])
        s.line([(2, 9), (12, 15), (20, 13)], 2, STRAW[2])

    def pegs(s):  # oficina: painel com lentes e ferramentas
        stone(s, 1.6, 2)
        s.box(4, 6, 59, 39, WOOD, 2.2)
        for y in range(9, 38, 4):
            for x in range(8, 58, 4):
                s.put(x, y, WOOD[0])
        s.ball(16, 17, 7, 7, GLASS, 2.3)
        s.ball(16, 17, 3, 3, GLASS, 3, False)
        s.ball(32, 16, 5, 5, GLASS, 1.8)
        s.line([(43, 10), (43, 24)], 2, IRON[3])
        s.poly([(39, 10), (47, 10), (47, 14), (39, 14)], IRON, 3)
        s.line([(53, 10), (53, 26)], 2, RED[2])
        s.line([(10, 33), (26, 33)], 2, IRON[4])
        s.poly([(32, 36), (36, 28), (40, 36)], GLASS, 2.6)
        s.line([(46, 34), (56, 31)], 2, BRASS[3])

    def dials(s):  # máquinas: chapa, mostradores e engrenagem
        for y in range(48):
            for x in range(64):
                s.tone(x, y, IRON, 1.7 - y * 0.012 + (0.9 if x % 32 == 1 else -1.2 if x % 32 == 0 else 0))
        for x in (3, 29, 35, 61):
            for y in range(6, 42, 7):
                s.put(x, y, IRON[4])
        gear(s, 16, 24, 13, 10, BRASS, 2.0)
        for x, y, t in ((45, 14, 0.6), (45, 31, 2.4)):
            s.ball(x, y, 6.5, 6.5, WOOL, 3)
            s.line([(x, y), (x + math.cos(t) * 5, y - math.sin(t) * 5)], 1.3, RED[2])
        s.line([(56, 4), (56, 42)], 3, BRASS[2])
        s.line([(55, 4), (55, 42)], 1, BRASS[4])

    def panel(s):  # quarto: lambri, quadro de barco e boia salva-vidas
        for y in range(48):
            for x in range(64):
                s.tone(x, y, WOOD, 2.1 - y * 0.01 + (1 if x % 8 == 1 else -1.4 if x % 8 == 0 else (noise(x / 2, y / 11, 5) - 0.5) * 0.8))
        s.box(5, 9, 30, 27, BRASS, 2.4)
        s.rect(8, 12, 27, 24, SEA[3])
        s.rect(8, 20, 27, 24, SEA[2])
        s.poly([(12, 20), (23, 20), (21, 23), (14, 23)], RED, 2.6, False)
        s.poly([(18, 13), (24, 19), (18, 19)], WOOL, 4, False)
        s.ball(47, 20, 10, 10, WOOL, 3)
        for k in range(4):
            t = math.pi / 4 + math.pi / 2 * k
            s.ball(47 + math.cos(t) * 7.6, 20 + math.sin(t) * 7.6, 3, 3, RED, 2.6, False)
        s.ball(47, 20, 5, 5, WOOD, 1.6)

    def books(s):  # cartas náuticas enroladas e livros
        s.rect(0, 0, 63, 47, WOOD[0])
        for y in (15, 29, 42):
            s.rect(0, y, 63, y + 1, WOOD[3])
            s.rect(0, y + 2, 63, y + 2, INK)
            x = 1
            while x < 62:
                k = h2(x, y, 3)
                if k < 0.3:
                    s.ball(x + 3, y - 4, 3, 3, WOOL, 3)
                    s.put(x + 3, y - 4, RED[2])
                    x += 7
                else:
                    w, h = 2 + int(k * 3), 7 + int(h2(x, y, 4) * 4)
                    c = [NAVY, RED, TEAL, STRAW][int(h2(x, y, 5) * 4)]
                    s.rect(x, y - h, min(63, x + w), y - 1, c[2])
                    s.rect(x, y - h, x, y - 1, c[3])
                    s.put(x + 1, y - h + 2, BRASS[4])
                    x += w + 1
        s.rect(0, 3, 1, 43, WOOD[2])

    def wool(s):  # ninho: manta pendurada e fotos
        stone(s, 2.2, 6)
        s.line([(2, 7), (62, 7)], 2, WOOD[3])
        for y in range(8, 34):
            for x in range(8, 40):
                b = (y - 8) // 5
                s.tone(x, y, [NAVY, WOOL, YEL, WOOL, NAVY, WOOL][b], 2.7 + math.sin(x * 0.7) * 0.5)
        for x in range(8, 40, 3):
            s.rect(x, 34, x, 37, WOOL[3])
        s.box(46, 13, 58, 25, BRASS, 3)
        s.ball(52, 19, 4, 4, YEL, 2.8, False)
        s.put(50, 18, INK)
        s.put(54, 18, INK)

    def pilaster(s):  # o maciço de pedra, com o brasão do farol
        stone(s, 2.3, 7)
        s.box(18, 7, 45, 40, STONE, 2.8)
        s.poly([(27, 37), (29, 18), (35, 18), (37, 37)], WOOL, 2.8)
        for y in (21, 29):
            s.poly([(28, y), (36, y), (36.6, y + 4), (27.4, y + 4)], RED, 2.5, False)
        s.box(28, 12, 36, 17, YEL, 3)
        s.poly([(26, 12), (32, 8), (38, 12)], TEAL, 2.8)
        for sg in (-1, 1):
            s.poly([(32 + sg * 6, 13), (32 + sg * 12, 10), (32 + sg * 12, 19), (32 + sg * 6, 16)], YEL, 3, False)

    def window(s):  # janela da sala da lanterna: a parte vazada (alfa 0) vira céu e mar no shader
        stone(s, 2.1, 8)
        s.box(4, 5, 59, 41, BRASS, 2.2)
        for y in range(7, 40):
            for x in range(6, 58):
                if (x - 6) % 17 < 15 and (y - 7) % 17 != 16 and not (y < 11 and (x < 6 + 11 - y or x > 57 - 11 + y)):
                    s.im.putpixel((x, y), (0, 0, 0, 0))
        s.px = s.im.load()

    for i, f in enumerate((plain, plain, pegs, dials, panel, books, plain, wool, dials, plain, plain, window, pilaster)):
        plate(i, f)


def floors(a):
    def cell(i, f):
        for y in range(64):
            for x in range(64):
                a.put(i * 64 + x, 48 + y, f(x, y))

    def pick(r, v, x, y, d=0.55):
        return r[max(0, min(len(r) - 1, int(math.floor(v + 0.5 + (bayer(x, y) - 0.5) * d))))]

    def wn(x, y, sx, sy, s):  # ruído que emenda em 64
        u, v = x / 64, y / 64
        f = lambda ax, ay: noise(ax / sx, ay / sy, s)
        return (f(x, y) * (1 - u) + f(x - 64, y) * u) * (1 - v) + (f(x, y - 64) * (1 - u) + f(x - 64, y - 64) * u) * v

    def slab(x, y):  # galeria: lajotas grandes de pedra, em xadrez de dois tons, com a junta rasa
        c, r = x // 32, y // 32
        i, j, k = x % 32, y % 32, h2(c, r, 31)
        t = 1.95 if (c + r) % 2 else 1.55
        t += (wn(x, y, 11, 9, 32) - 0.5) * 0.8 + (k - 0.5) * 0.15
        if i == 0 or j == 0:
            t -= 0.75
        elif i == 1 or j == 1:
            t += 0.3
        if min(i, 32 - i) + min(j, 32 - j) < 4:
            t = 0.6
        if h2(x, y, 33) > 0.988:
            t -= 0.7
        return pick(STONE, t, x, y)

    def dais(x, y):  # sob a rosa dos ventos
        t = 1.4 + (wn(x, y, 11, 8, 34) - 0.5) * 0.8
        return pick(NAVY, t if (x + y) % 32 and (x - y) % 32 else 0.7, x, y)

    def tile(x, y):  # oficina: ladrilho claro miúdo
        i, j = x % 8, y % 8
        k = h2(x // 8, y // 8, 35)
        r = GLASS if k > 0.9 else STONE
        t = 0.9 if i == 0 or j == 0 else 2.4 + (k - 0.5) * 0.8 if k <= 0.9 else 0.6
        return pick(r, t, x, y)

    def plate(x, y):  # máquinas: chapa xadrez
        if x % 32 == 0 or y % 32 == 0:
            return IRON[0]
        i, j = x % 8, y % 8
        hit = (i + j == 5 or i + j == 6) and 1 < i < 5 if (x // 8 + y // 8) % 2 else (i - j in (0, 1)) and 1 < i < 6
        t = 1.3 + (wn(x, y, 12, 9, 36) - 0.5) * 0.8 + (1.0 if hit else 0)
        if (x % 32, y % 32) in ((3, 3), (29, 3), (3, 29), (29, 29)):
            t = 3.4
        return pick(IRON, t, x, y)

    def board(r, s, wide, v):
        def f(x, y):
            n = y // wide
            cut = int(h2(n, 1, s) * 64)
            if y % wide == 0 or (x - cut) % 64 == 0:
                return pick(r, v - 1.3, x, y)
            t = v + (h2(n, 2, s) - 0.5) * 0.7 + (wn(x, y, 14, 1.6, s) - 0.5) * 1.1 + (0.4 if y % wide == 1 else 0)
            if (x - cut) % 64 in (2, 62) and y % wide == wide // 2:
                t = v - 1.4
            return pick(r, t, x, y)
        return f

    def carpet(x, y):  # sala das cartas: tapete azul com âncoras miúdas
        i, j = (x + (y // 16 % 2) * 8) % 16, y % 16
        mark = (i == 8 and 4 < j < 11) or (j == 6 and 5 < i < 11) or (j == 10 and i in (6, 10)) or (j == 11 and 6 < i < 10)
        t = 1.35 + (h2(x, y, 38) - 0.5) * 0.7 + (1.5 if mark else 0)
        return pick(NAVY, t, x, y)

    def straw(x, y):  # ninho: lã trançada
        i, j = x % 16, y % 16
        over = (x // 16 + y // 16) % 2
        t = 1.9 + 0.35 * math.sin((j if over else i) * math.pi / 2) - (0.7 if (j if over else i) == 0 else 0) + (h2(x, y, 39) - 0.5) * 0.5
        return pick(ramp("5c4a5c 86706c b09a80 d0be98 ece0c0"), t, x, y)

    deck = board(ramp("2a2b40 454860 666a7c 8d9098 b8b8b4"), 41, 9, 1.9)  # tábua lavada de sal
    for i, f in enumerate((slab, dais, tile, plate, board(WOOD, 40, 8, 2.0), carpet, deck, straw, plate, slab, deck, None, None)):
        if f:
            cell(i, f)

    def sea(x, y):  # mar de noite: cristas curtas em meia-lua
        t = 0.9 + (wn(x, y, 13, 7, 42) - 0.5) * 1.6
        for k in range(9):
            cx, cy, w = int(h2(k, 0, 43) * 64), int(h2(k, 1, 43) * 64), 5 + int(h2(k, 2, 43) * 5)
            dx = (x - cx + 32) % 64 - 32
            dy = (y - cy + 32) % 64 - 32
            if abs(dx) <= w and dy == -int(3 * (1 - (dx / w) ** 2)):
                t = 3.0 if abs(dx) < w * 0.6 else 2.2
        return pick(SEA, t, x, y)

    def grate(x, y):  # passadiço de ferro
        i, j = x % 6, y % 4
        return IRON[3] if j == 0 else IRON[2] if i == 0 else SEA[0]
    cell(11, sea)
    cell(12, grate)


def paint_house():
    a = Art(832, 112)
    floors(a)
    faces(a)
    a.im.save(f"{MAPS}/olivine_house.png")


# ---------------------------------------------------------------- espelho giratório

def disc(k, lit):
    """O disco do espelho virado para o rumo k (0 leste, 2 sul, 4 oeste, 6 norte), 40 × 40, com o meio em (20, 20)."""
    a = Art(40, 40)
    t = math.pi / 4 * k
    dx, dy = math.cos(t), math.sin(t)
    glow = [BRASS[2], BRASS[3], YEL[3], YEL[4], (255, 255, 255)]
    pal = glow if lit else GLASS
    # disco visto de lado: elipse achatada no rumo, com o fundo de latão do lado de trás
    for y in range(40):
        for x in range(40):
            px, py = x + 0.5 - 20, y + 0.5 - 20
            s, u = px * dx + py * dy, -px * dy + py * dx
            thick = 4.6 + 3.2 * max(0.0, dy) - 1.6 * max(0.0, -dy)
            face_ = ((s - 2.5) / thick) ** 2 + (u / 12.0) ** 2
            back = ((s + 2.0) / 6.8) ** 2 + (u / 12.6) ** 2
            if face_ < 1:
                if face_ > 0.74:
                    a.put(x, y, BRASS[4] if lit else BRASS[3])
                else:
                    ring = int(abs(u) + abs(s - 2.5) * 2) % 4 == 0
                    a.tone(x, y, pal, 2.3 - u * 0.1 * (1 if dx >= 0 else -1) + (0.9 if ring else 0))
            elif back < 1:
                a.tone(x, y, BRASS, 1.3 - py * 0.06)
            elif back < 1.25 or face_ < 1.2:
                if abs(px) < 14.6 and abs(py) < 14.6 and px * px + py * py < 212:
                    a.put(x, y, INK)
    return a


def paint_mirror():
    im = Image.new("RGBA", (320, 80), (0, 0, 0, 0))
    for lit in range(2):
        for k in range(8):
            im.paste(disc(k, lit).im, (k * 40, lit * 40))
    im.save(f"{MAPS}/olivine_mirror.png")


# ---------------------------------------------------------------- a lente que gira na lanterna

def paint_lens():
    """Oito quadros da lente na frente do tambor (48 × 46) e, na linha de baixo, a mesma lente apagada."""
    im = Image.new("RGBA", (48 * 8, 92), (0, 0, 0, 0))
    for lit in range(2):
        for f in range(8):
            a = Art(48, 46)
            for k in range(5):  # montantes de latão que giram
                t = math.tau * (k + f / 8) / 5
                if math.sin(t) > 0.05:
                    x = 24 + math.cos(t) * 23
                    a.line([(x, 0), (x, 45)], 2.6, INK)
                    a.line([(x, 0), (x, 45)], 1.2, BRASS[4 if lit == 0 else 2])
            for j in range(2, 45, 5):  # anéis de Fresnel: cheios nas beiras, só um fio na frente do Ampharos
                for x in range(48):
                    u = (x + 0.5 - 24) / 24
                    y = j + round(2.4 * math.sqrt(max(0, 1 - u * u)))
                    if a.solid(x, y):
                        continue
                    mid = abs(u) < 0.52
                    c = (GLASS[4] if (x + j) % 7 < 3 else YEL[3]) if lit == 0 else GLASS[1]
                    a.put(x, y, c, (60 if mid else 190) if lit == 0 else 110)
                    if not mid and (x + f * 3 + j * 2) % 24 < 7:
                        a.put(x, y + 1, GLASS[3], 150 if lit == 0 else 80)
            im.paste(a.im, (f * 48, (0 if lit == 0 else 46)))
    im.save(f"{MAPS}/olivine_lens.png")


# ---------------------------------------------------------------- barcos

def boat(kind, f):
    a = Art(80, 72)
    bob = f
    y = 50 + bob
    hull = [RED, TEAL, NAVY][kind]
    for x in range(8, 74):  # espuma
        if (x + f * 3) % 7 < 4:
            a.put(x, 60 + (x % 3), SEA[4], 200)
            a.put(x + 1, 62 + (x % 2), GLASS[3], 160)
    a.poly([(8, y - 6), (72, y - 8), (64, y + 9), (16, y + 9)], hull, 2.4)
    a.line([(9, y - 5), (71, y - 7)], 1.6, WOOL[4])
    if kind == 0:  # veleiro de pesca
        a.line([(38, y - 42), (38, y - 7)], 2.4, WOOD[3])
        a.poly([(41, y - 40), (63, y - 12), (41, y - 12)], WOOL, 3)
        a.poly([(35, y - 36), (35, y - 12), (17, y - 12)], WOOL, 2.4)
        a.poly([(38, y - 46), (47, y - 43), (38, y - 40)], RED, 3)
    elif kind == 1:  # rebocador
        a.box(26, y - 21, 50, y - 8, WOOL, 3)
        a.rect(30, y - 17, 36, y - 12, YEL[3])
        a.rect(40, y - 17, 46, y - 12, YEL[3])
        a.cyl(54, y - 30, 61, y - 9, RED, 2.6, 2)
        a.rect(54, y - 27, 61, y - 25, WOOL[4])
        for k in range(3):
            a.ball(60 + k * 5, y - 35 - k * 5, 3 + k, 2.4 + k, STONE, 2.8, False)
    else:  # lancha do remédio: a cruz verde
        a.box(22, y - 19, 54, y - 8, WOOL, 3.2)
        a.rect(34, y - 18, 41, y - 9, TEAL[2])
        a.rect(32, y - 15, 43, y - 12, TEAL[2])
        a.rect(36, y - 17, 39, y - 10, WOOL[4])
        a.rect(33, y - 14, 42, y - 13, WOOL[4])
        a.line([(60, y - 32), (60, y - 8)], 2, IRON[3])
        a.poly([(60, y - 32), (72, y - 29), (60, y - 24)], TEAL, 3)
    a.ball(12, y - 11, 3, 3, YEL, 3)
    return a


def paint_boats():
    im = Image.new("RGBA", (320, 216), (0, 0, 0, 0))
    for kind in range(3):
        for f in range(4):
            im.paste(boat(kind, [0, 1, 2, 1][f]).im, (f * 80, kind * 72))
    im.save(f"{MAPS}/olivine_boat.png")


# ---------------------------------------------------------------- rosa dos ventos e insígnia

def rose(size):
    a = Art(size, size)
    c = size / 2
    R = c - 2
    for y in range(size):
        for x in range(size):
            d = math.hypot(x + 0.5 - c, y + 0.5 - c)
            if d > R:
                continue
            n = noise(x / 6, y / 6, 51)
            if d > R - 3:
                a.tone(x, y, BRASS, 2.4 + n - 0.5)
            elif d > R - 5:
                a.put(x, y, INK)
            elif d > R - 17:  # anel graduado
                deg = (math.degrees(math.atan2(y + 0.5 - c, x + 0.5 - c)) + 360) % 360
                tick = deg % 45 < 1.6 or deg % 45 > 43.4
                small = deg % 9 < 1.1 and d > R - 11
                a.tone(x, y, BRASS if tick or small else NAVY, 3 if tick else 2.2 if small else 1.1 + (n - 0.5) * 0.6)
            elif d > R - 19:
                a.tone(x, y, BRASS, 1.8 + n - 0.5)
            else:
                a.tone(x, y, STONE, 1.55 + (n - 0.5) * 0.7 + (0.35 if d > R * 0.55 else 0))
    for k in range(8):
        t = math.tau * k / 8
        L = (R - 21) * (1 if k % 2 == 0 else 0.72)
        w = 0.36
        tip = (c + math.cos(t) * L, c + math.sin(t) * L)
        for s, v in ((-1, 3.0), (1, 1.4)):
            q = (c + math.cos(t + s * w) * R * 0.26, c + math.sin(t + s * w) * R * 0.26)
            a.poly([(c, c), q, tip], BRASS if k % 2 == 0 else TEAL, v, True, 0.2, False)
    return a


def paint_rose():
    rose(224).im.save(f"{MAPS}/olivine_rose.png")


# ---------------------------------------------------------------- arena

def post():
    """O espelho da arena: a mesma peça sobre um bloco de pedra de 32 × 32 (a colisão). Pé do bloco em (32, 80)."""
    a = Art(64, 88)
    a.shadow(35, 78, 24, 7)
    a.box(17, 41, 46, 70, STONE, 2.4)
    a.box(17, 71, 46, 78, STONE, 1.4)
    a.rect(17, 71, 46, 71, BRASS[3])
    a.rect(20, 44, 43, 44, BRASS[2])
    a.rect(20, 67, 43, 67, BRASS[2])
    for x, y in ((20, 44), (43, 44), (20, 67), (43, 67)):
        a.ball(x + 0.5, y + 0.5, 1.6, 1.6, BRASS, 3.4, False)
    src = mirror().im.crop((24, 4, 72, 58))
    a.im.alpha_composite(src, (8, 4 + 56 - 58))
    a.px = a.im.load()
    return a


def cell_sheet():
    a = Art(48 * 8, 48 * 6)

    def at(col, row, f):
        s = Art(48, 48)
        f(s)
        a.im.paste(s.im, (col * 48, row * 48))

    def magnet(s, down):
        rot = 0.0 if down else 0.35
        c, q = math.cos(rot), math.sin(rot)
        P = lambda x, y: (24 + x * c - y * q, 23 + x * q + y * c)
        arc = [P(math.cos(t) * 10, -3 + math.sin(t) * 10) for t in [math.pi + math.pi * k / 10 for k in range(11)]]
        path = [P(-10, 11)] + arc + [P(10, 11)]
        s.line(path, 11, INK)
        s.line(path, 8, RED[2])
        s.line([(x - 1.4, y - 1.4) for x, y in path], 2, RED[4])
        for sg in (-1, 1):
            s.line([P(sg * 10, 8), P(sg * 10, 13)], 8.4, IRON[4], 255)
            s.line([P(sg * 10 - 2, 8), P(sg * 10 - 2, 13)], 1.6, (255, 255, 255))
        if down:
            for sg in (-1, 1):
                s.line([(24 + sg * 10, 37), (24 + sg * 15, 41), (24 + sg * 12, 43), (24 + sg * 19, 46)], 1.6, YEL[3])
    at(0, 0, lambda s: magnet(s, False))
    at(1, 0, lambda s: magnet(s, True))

    def volt(s, f, big):
        r = 9 if big else 7
        s.ball(24, 24, r, r, YEL, 2.8)
        s.ball(23, 23, r * 0.45, r * 0.45, [(255, 255, 255)] * 5, 2, False)
        rnd = random.Random(f + 7)
        for k in range(6):
            t = math.tau * (k + rnd.random() * 0.6) / 6
            m = r + 4
            pts = [(24 + math.cos(t) * r, 24 + math.sin(t) * r), (24 + math.cos(t + 0.3) * m, 24 + math.sin(t + 0.3) * m), (24 + math.cos(t) * (m + 5), 24 + math.sin(t) * (m + 5))]
            s.line(pts, 3, INK)
            s.line(pts, 1.4, YEL[4])
    for f in range(3):
        at(2 + f, 0, lambda s, f=f: volt(s, f, False))
        at(5 + f, 0, lambda s, f=f: volt(s, f, True))

    def feather(s, d):
        t = math.pi / 4 * d
        c, q = math.cos(t), math.sin(t)
        P = lambda x, y: (24 + x * c - y * q, 24 + x * q + y * c)
        s.poly([P(20, 0), P(6, -7), P(-12, -5), P(-18, 0), P(-12, 5), P(6, 7)], IRON, 3.0)
        s.poly([P(20, 0), P(6, 7), P(-12, 5), P(-14, 0)], RED, 2.4, False)
        s.line([P(-20, 0), P(17, 0)], 1.4, WOOL[4])
        for k in (-8, -2, 4):
            s.line([P(k, 0), P(k - 4, -5)], 1, IRON[1])
    for d in range(8):
        at(d, 1, lambda s, d=d: feather(s, d))

    def spike(s, f):
        s.shadow(25, 33, 11, 4)
        for k, (x, y) in enumerate(((0, -15), (-13, 7), (13, 7), (-6, -4), (7, -2))):
            s.poly([(24 - 4, 26), (24 + x, 26 + y), (24 + 4, 27)], IRON, 2.4 + (k % 2) * 0.6)
        s.ball(24, 26, 6, 5.5, NAVY if f == 0 else RED, 2.6)
        s.put(23, 12, (255, 255, 255))
    at(0, 2, lambda s: spike(s, 0))
    at(1, 2, lambda s: spike(s, 1))

    def mound(s, f):
        s.shadow(25, 32, 20, 7)
        s.ball(24, 30, 18, 9 + f % 2, STONE, 1.9)
        rnd = random.Random(f)
        for k in range(8):
            x, y = 24 + rnd.randint(-15, 15), 26 + rnd.randint(-7, 6)
            s.poly([(x - 4, y + 3), (x - 1, y - 4 - rnd.randint(0, 3)), (x + 4, y + 3)], STONE, 2.8 - (x > 24) * 0.8)
    for f in range(3):
        at(2 + f, 2, lambda s, f=f: mound(s, f))

    def rock(s, f):
        s.shadow(25, 38, 13, 5)
        s.poly([(10, 36), (13, 20), (22, 10 + f * 3), (34, 17), (39, 34), (30, 40), (17, 40)], STONE, 2.5)
        s.line([(22, 14 + f * 3), (25, 26), (20, 36)], 1.2, STONE[0])
    at(5, 2, lambda s: rock(s, 0))
    at(6, 2, lambda s: rock(s, 1))

    def plate(s, d):  # lasca da casca do Forretress, cravada
        t = math.pi / 4 * d
        lean = math.cos(t) * 9
        s.shadow(25, 37, 15, 5)
        s.poly([(9, 37), (13 + lean * 0.5, 22), (24 + lean, 5), (35 + lean * 0.5, 22), (39, 37), (24, 41)], [(58, 28, 52), (98, 48, 78), (142, 80, 112), (186, 128, 150), (232, 190, 196)], 2.4)
        s.line([(24, 39), (24 + lean, 9)], 1.6, (98, 48, 78))
        s.line([(15, 30), (22 + lean * 0.5, 26)], 1.2, (232, 190, 196))
        s.poly([(24 + lean - 3, 9), (24 + lean, 2), (24 + lean + 3, 9)], IRON, 4)
    for d in range(8):
        at(d, 3, lambda s, d=d: plate(s, d))

    def seg(s, k):  # gomo do Steelix
        pal = IRON
        s.ball(24, 24, 16, 14, pal, 2.4)
        s.ball(24, 26, 9, 6, pal, 1.5, False)
        for sg in (-1, 1):
            s.poly([(24 + sg * 13, 20), (24 + sg * 22, 24), (24 + sg * 13, 28)], pal, 3.2)
        s.line([(14, 17), (24, 12), (33, 16)], 1.4, IRON[4])
        if k:  # quente: brasa nas juntas
            for x, y in ((15, 28), (20, 32), (29, 32), (33, 27)):
                s.ball(x, y, 2.6, 2, [RED[2], RED[3], YEL[3], YEL[3], YEL[4]], 2.4, False)
            s.line([(14, 17), (24, 12), (33, 16)], 1.8, RED[4])
    at(0, 4, lambda s: seg(s, 0))
    at(1, 4, lambda s: seg(s, 1))

    def tip(s, k):  # ponta da cauda: três lâminas
        s.ball(24, 27, 11, 10, IRON, 2.4)
        for x, y in ((8, 14), (24, 4), (40, 14)):
            s.poly([(24 + (x - 24) * 0.35 - 4, 24), (x, y), (24 + (x - 24) * 0.35 + 4, 24)], IRON, 3.2)
    at(2, 4, lambda s: tip(s, 0))

    def shade(s, r):
        s.shadow(24, 24, r, r * 0.6, 150)
    at(3, 4, lambda s: shade(s, 20))
    at(4, 4, lambda s: shade(s, 13))

    def crack(s, f):  # laje rachada depois da pancada
        rnd = random.Random(f + 40)
        for k in range(7):
            t = math.tau * (k + rnd.random() * 0.5) / 7
            pts = [(24, 24)]
            for q in range(1, 4):
                pts.append((24 + math.cos(t + rnd.uniform(-0.3, 0.3)) * q * 7, 24 + math.sin(t + rnd.uniform(-0.3, 0.3)) * q * 5))
            s.line(pts, 2.4 if k % 2 else 1.6, STONE[0], 220)
            s.line([(x + 1, y + 1) for x, y in pts], 1, STONE[3], 200)
    at(5, 4, lambda s: crack(s, 0))
    at(6, 4, lambda s: crack(s, 1))
    a.im.save(f"{ARENA}/moves.png")


def crest():
    """Insígnia Mineral: o octógono de aço, com a lapidação."""
    a = Art(96, 96)
    o = lambda r, rot=math.pi / 8: [(48 + math.cos(rot + math.tau * k / 8) * r, 48 + math.sin(rot + math.tau * k / 8) * r) for k in range(8)]
    a.poly(o(46), IRON, 2.2)
    a.poly(o(39), GLASS, 1.6)
    A, B = o(39), o(20)
    for k in range(8):
        a.poly([A[k], A[(k + 1) % 8], B[(k + 1) % 8], B[k]], GLASS, [1.0, 0.6, 0.8, 1.6, 2.6, 3.2, 2.8, 1.8][k], False, 0.2, False)
        a.line([A[k], B[k]], 1.2, IRON[1])
    a.poly(B, GLASS, 2.6, True, 0.9)
    return a


def paint_arena():
    post().im.save(f"{ARENA}/post.png")
    cell_sheet()
    crest().im.save(f"{ARENA}/crest.png")


def paint_card():
    """Fundo do cartão: o farol no penhasco, o facho sobre o mar e os barcos. 320 × 180."""
    a = Art(320, 180)
    for y in range(180):
        for x in range(320):
            if y < 112:
                t = 0.2 + y / 112 * 2.0 + (noise(x / 40, y / 9, 61) - 0.5) * 0.8
                a.tone(x, y, SEA, t)
                if h2(x, y, 62) > 0.9965 and y < 84:
                    a.put(x, y, WOOL[4])
            else:
                a.tone(x, y, SEA, 1.5 - (y - 112) / 68 * 1.1 + (noise(x / 10, y / 2, 63) - 0.5) * 1.5)
    a.ball(236, 34, 13, 13, WOOL, 3.2, False)
    a.ball(231, 31, 3, 2.4, WOOL, 1.6, False)
    for y in range(114, 180, 2):
        w = 4 + (y - 112) // 5
        for x in range(236 - w, 236 + w):
            if h2(x // 3, y, 64) > 0.45:
                a.put(x, y, GLASS[3])
    # facho: três faixas
    for y in range(180):
        for x in range(320):
            dx = x - 88
            if dx > 6:
                v = abs(y - (58 - dx * 0.10)) / (3 + dx * 0.115)
                if v < 1:
                    k = [0.42, 0.26, 0.13][min(2, int(v * 3 + bayer(x, y) * 0.8 - 0.4))]
                    c = a.px[x, y]
                    a.put(x, y, tuple(int(c[i] + (YEL[4][i] - c[i]) * k) for i in range(3)))
            elif dx < -6:
                v = abs(y - (58 + dx * -0.02)) / (3 - dx * 0.14)
                if v < 1:
                    c = a.px[x, y]
                    a.put(x, y, tuple(int(c[i] + (YEL[4][i] - c[i]) * (0.34 if v < 0.5 else 0.16)) for i in range(3)))
    # penhasco e torre
    a.poly([(20, 180), (34, 150), (58, 138), (118, 138), (134, 152), (156, 180)], STONE, 1.2)
    for k in range(26):
        x, y = 30 + h2(k, 0, 65) * 110, 146 + h2(k, 1, 65) * 32
        a.line([(x, y), (x + 9, y + 2)], 1.4, STONE[2 if k % 2 else 0])
    a.poly([(72, 140), (77, 76), (99, 76), (104, 140)], WOOL, 2.6)
    for y0, y1 in ((86, 98), (112, 126)):
        f = lambda y: 72 + (140 - y) / 64 * 5
        a.poly([(f(y1), y1), (f(y0), y0), (176 - f(y0), y0), (176 - f(y1), y1)], RED, 2.4, False)
    a.box(72, 71, 104, 75, IRON, 2.4)
    for x in range(72, 105, 4):
        a.rect(x, 65, x, 71, IRON[3])
    a.rect(71, 64, 105, 64, IRON[4])
    a.box(79, 50, 97, 70, YEL, 3)
    for x in (79, 85, 91, 97):
        a.rect(x, 50, x, 70, BRASS[1])
    a.ball(88, 60, 5, 6, [(255, 255, 255)] * 5, 2, False)
    a.poly([(75, 50), (81, 42), (88, 38), (95, 42), (101, 50)], TEAL, 2.6)
    a.ball(88, 37, 2, 2, BRASS, 3)
    a.rect(85, 128, 91, 140, WOOD[1])
    im = a.im
    for kind, x, y in ((0, 196, 92), (1, 262, 74)):
        b = boat(kind, 0).im
        if kind:
            b = b.crop((4, 8, 76, 68))
        im.alpha_composite(b, (x, y))
    im.save(f"{ARENA}/card.png")


JOBS = {"pieces": paint_pieces, "house": paint_house, "mirror": paint_mirror, "lens": paint_lens, "boats": paint_boats, "rose": paint_rose,
        "arena": paint_arena, "card": paint_card}

if __name__ == "__main__":
    os.makedirs(ARENA, exist_ok=True)
    for name in sys.argv[1:] or JOBS:
        JOBS[name]()
        print("ok", name)
