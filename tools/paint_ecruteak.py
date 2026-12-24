#!/usr/bin/env python3
"""Arte do Ginásio de Ecruteak (plano docs/plans/2026-12-24-johto.md, J7): as peças do teatro abandonado, os biombos pintados, as
faces de parede e os pisos das salas, os miúdos das velas, o castiçal e o miolo do palco giratório da arena e o fundo do cartão.
Tudo desenhado aqui, em px de arte (1 px = 2 px de mundo), com luz de cima-esquerda e a classe Art de paint_goldenrod. Só PIL.
Uso: python3 tools/paint_ecruteak.py [pieces|house|bits|arena|card]...; depois godot --headless --import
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
MAPS, ARENA = os.path.join(ROOT, "assets/maps"), os.path.join(ROOT, "assets/arena/ecruteak")
INK = g.INK = (16, 13, 32)

NIGHT = ramp("1b1c3a 2b3158 414c7c 6474a4 98a8cc")
WOOD = ramp("241d38 3b2f4c 5a4760 80677a ab8f98")
OLD = ramp("33221f 573a30 805844 aa7e5c d2aa7c")
CRIM = ramp("3c0f24 6c1a30 a02c3c cc5050 ee8a74")
GOLD = ramp("4c3018 86561e c08c30 e8c05c fff0b0")
WAX = ramp("77646c a8968e d6c6ac f2e8cc fffbea")
IRON = ramp("171628 2a2a42 474a66 737a96 aab4c8")
PAPER = ramp("6a5868 98868c c4b4a8 e6dac2 fbf4de")
TEAL = ramp("12283c 1e4656 34707c 5ca09c 9cd0bc")
LILAC = ramp("34245c 57409a 8468c8 b49cec e2d6ff")
GREEN = ramp("182c30 28493e 467050 749c64 aac888")
PINKS = ramp("5c2848 98486c cc7c94 eeb0b8 ffe0dc")


def candle_stick(a, x, y0, y1):
    """Vela grossa de y0 (alto) a y1, com pingos."""
    a.rect(x - 2, y0, x + 2, y1, WAX[3])
    for y in range(y0, y1 + 1):
        a.put(x - 2, y, WAX[4])
        a.put(x + 2, y, WAX[1])
        a.put(x + 1, y, WAX[2])
        a.put(x - 3, y, INK)
        a.put(x + 3, y, INK)
    a.rect(x - 2, y0 - 1, x + 2, y0 - 1, INK)
    a.rect(x - 1, y0, x + 1, y0, WAX[4])
    a.put(x, y0 - 1, IRON[2])
    a.put(x, y0 - 2, INK)
    a.rect(x - 1, y0 + 1, x - 1, y0 + 5, WAX[4])


def candle():
    """Castiçal alto de ferro com três velas apagadas: o pavio do meio em (48, 12), os outros em (38, 20) e (58, 20)."""
    a = Art(96, 80)
    a.shadow(49, 58, 17, 5)
    for s in (-1, 1):
        a.line([(48, 50), (48 + s * 9, 57)], 3.4, INK)
        a.line([(48, 50), (48 + s * 9, 57)], 1.6, IRON[2])
    a.line([(48, 22), (48, 58)], 5, INK)
    a.line([(48, 22), (48, 58)], 3, IRON[2])
    a.line([(47, 22), (47, 58)], 1, IRON[4])
    for y in (30, 42):
        a.ball(48, y, 4, 3, GOLD, 2.2)
    for s in (-1, 1):
        a.line([(48, 38), (48 + s * 7, 36), (48 + s * 10, 30)], 3.6, INK)
        a.line([(48, 38), (48 + s * 7, 36), (48 + s * 10, 30)], 1.6, IRON[3 if s < 0 else 2])
    for (x, y, h) in ((48, 14, 9), (38, 22, 7), (58, 22, 7)):
        a.poly([(x - 6, y + h), (x + 6, y + h), (x + 3, y + h + 3), (x - 3, y + h + 3)], GOLD, 2.4)
        candle_stick(a, x, y, y + h - 1)
    # corda de papel amarrada na haste
    a.line([(44, 46), (52, 48)], 2.4, CRIM[2])
    for x in (45, 51):
        a.poly([(x - 2, 48), (x + 1, 48), (x + 2, 51), (x, 51), (x + 1, 54), (x - 2, 54)], PAPER, 3, True, 0.3, False)
    return a


def painting(kind):
    """A pintura corrida do biombo, 92 × 38."""
    a = Art(92, 38)
    back = {0: TEAL, 1: GOLD, 2: NIGHT}[kind]
    for y in range(38):
        for x in range(92):
            if kind == 1:  # folha de ouro em quadrados
                a.tone(x, y, GOLD, 1.7 + h2(x // 9, y // 9, 7) * 0.9 - (0.7 if x % 9 == 0 or y % 9 == 0 else 0))
            else:
                a.tone(x, y, back, 0.5 + y / 38 * 1.3 + (noise(x / 13, y / 5, 5 + kind) - 0.5) * 1.1)
    if kind == 0:  # lua e grous
        a.ball(24, 13, 9, 9, PAPER, 3.2, False)
        for (x, y, s) in ((44, 14, 1), (62, 22, 1), (78, 11, 0.8)):
            a.flat([(x - 11 * s, y - 5 * s), (x, y), (x + 11 * s, y - 6 * s), (x + 3 * s, y + 3 * s), (x - 3 * s, y + 3 * s)], PAPER[4])
            a.flat([(x - 11 * s, y - 5 * s), (x - 5 * s, y - 1 * s), (x - 7 * s, y - 4 * s)], INK)
            a.flat([(x + 11 * s, y - 6 * s), (x + 5 * s, y - 1 * s), (x + 7 * s, y - 5 * s)], INK)
            a.line([(x - 1, y + 2), (x - 7 * s, y + 7 * s)], 1.1, PAPER[4])
            a.put(x - 7 * s, y + 7 * s, CRIM[3])
            a.put(x - 6 * s, y + 6 * s, CRIM[3])
        for x in range(92):
            h = int(5 + 3 * math.sin(x * 0.16) + 2 * math.sin(x * 0.41))
            for y in range(38 - h, 38):
                a.put(x, y, TEAL[0] if y > 38 - h else TEAL[3])
    elif kind == 1:  # pinheiro torto
        a.line([(8, 38), (18, 28), (32, 27), (44, 18), (60, 17), (80, 9)], 4.4, INK)
        a.line([(8, 38), (18, 28), (32, 27), (44, 18), (60, 17), (80, 9)], 2.6, OLD[1])
        for (x, y, r) in ((20, 20, 9), (36, 17, 8), (50, 9, 9), (66, 11, 8), (80, 5, 8), (60, 25, 7), (30, 33, 6)):
            a.ball(x, y, r, r * 0.45, GREEN, 2.1)
        for k in range(7):
            a.line([(60 + k * 5, 38), (62 + k * 5, 33 - k % 3 * 2)], 1.0, GREEN[1])
    else:  # onda e máscara de demônio
        for (cx, r) in ((16, 17), (40, 13), (66, 19)):
            a.ball(cx, 39, r, r, TEAL, 2.2)
            for k in range(6):
                t = math.pi * (1.05 + k * 0.13)
                a.ball(cx + math.cos(t) * r, 39 + math.sin(t) * r, 2.4, 2.4, PAPER, 3.4, False)
        a.poly([(76, 6), (72, 0), (79, 3)], PAPER, 3)
        a.poly([(88, 6), (91, 0), (85, 3)], PAPER, 3)
        a.ball(82, 12, 8, 8.6, CRIM, 2.4)
        for s in (-1, 1):
            a.rect(82 + s * 4 - 1, 10, 82 + s * 4 + 1, 11, GOLD[4])
            a.put(82 + s * 4, 11, INK)
        a.rect(78, 16, 86, 17, INK)
        a.rect(79, 16, 79, 17, PAPER[4])
        a.rect(85, 16, 85, 17, PAPER[4])
    return a


def screen(kind):
    """Biombo de seis folhas em zigue-zague; o pé vai de y = 54 a 58."""
    a = Art(96, 80)
    art = painting(kind)
    fold = 46 / 3
    for x in range(92):
        k = int(x / fold)
        u = x / fold - k
        down = u if k % 2 == 0 else 1 - u
        foot = int(round(54 + down * 4))
        shade = 0.98 if k % 2 == 0 else 0.70
        px = x + 2
        for y in range(foot - 43, foot + 1):
            v = y - (foot - 43)
            if v < 3 or v > 40 or u * fold < 1:
                c = GOLD[2 if v == 1 else 1] if v in (1, 2) else (OLD[1] if v > 40 else INK if v in (0, 40) or u * fold < 1 else GOLD[1])
            else:
                c = art.px[x, v - 3][:3]
            a.put(px, y, tuple(int(q * shade) for q in c))
        a.put(px, foot + 1, INK)
        for y in range(foot + 2, foot + 9):  # sombra de contato no piso
            if bayer(px, y) > (y - foot - 2) / 7:
                a.put(px, y, (18, 12, 34), 120)
    for y in range(12, 59):
        a.put(1, y - 1, INK)
        a.put(94, y - 1, INK)
    rnd = random.Random(kind)  # papel rasgado
    for _ in range(3):
        x, y = rnd.randint(8, 86), rnd.randint(20, 46)
        a.poly([(x, y), (x + 4, y + 1), (x + 3, y + 5), (x + 1, y + 4)], [INK], 0, False)
        a.put(x - 1, y, PAPER[4])
        a.put(x, y + 5, PAPER[4])
    return a


def taiko():
    a = Art(96, 80)
    a.shadow(49, 58, 30, 6)
    for s in (-1, 1):
        a.poly([(48 + s * 24, 57), (48 + s * 14, 32), (48 + s * 18, 32), (48 + s * 29, 57)], CRIM, 2.2)
    a.box(24, 50, 71, 53, CRIM, 2.0)
    a.ball(48, 28, 23, 22, OLD, 2.0)
    a.ball(48, 28, 19, 18.4, PAPER, 2.9)
    for k in range(20):
        t = k * math.tau / 20
        a.put(48 + math.cos(t) * 21, 28 + math.sin(t) * 20.2, GOLD[4])
        a.put(48 + math.cos(t) * 21 + 1, 28 + math.sin(t) * 20.2, GOLD[1])
    for k in range(3):  # três vírgulas
        t = k * math.tau / 3 - 0.6
        x, y = 48 + math.cos(t) * 7, 28 + math.sin(t) * 7
        a.ball(x, y, 4, 4, CRIM, 1.8, False)
        a.line([(x, y), (x + math.cos(t + 1.9) * 7, y + math.sin(t + 1.9) * 7)], 1.8, CRIM[1])
    a.poly([(56, 14), (64, 18), (60, 22)], [INK], 0, False)
    return a


def drums():
    a = Art(96, 80)
    a.shadow(49, 58, 34, 5)
    for (x, r, y) in ((28, 13, 40), (68, 13, 40)):
        for s in (-1, 1):
            a.line([(x + s * 4, 46), (x + s * 9, 57)], 3.2, INK)
            a.line([(x + s * 4, 46), (x + s * 9, 57)], 1.4, OLD[2])
        a.cyl(x - r, y - 6, x + r, y + 8, CRIM, 2.0, 5, PAPER)
        for k in range(-2, 3):
            a.line([(x + k * 5, y), (x + k * 5 + 3, y + 10)], 1.0, GOLD[3])
    a.cyl(38, 41, 58, 54, OLD, 2.1, 5, PAPER)
    for k in range(-2, 3):
        a.put(48 + k * 4, 50, GOLD[3])
        a.put(48 + k * 4, 45, GOLD[4])
    a.line([(42, 38), (56, 34)], 2.8, INK)
    a.line([(42, 38), (56, 34)], 1.4, OLD[4])
    return a


def noh(a, x, y, kind):
    """Máscara de 13 × 16: 0 mulher, 1 demônio, 2 raposa, 3 velho."""
    r = [PAPER, CRIM, PAPER, OLD][kind]
    if kind == 2:
        for s in (-1, 1):
            a.poly([(x + s * 2, y - 5), (x + s * 7, y - 11), (x + s * 7, y - 2)], PAPER, 3)
            a.put(x + s * 5, y - 6, CRIM[2])
    if kind == 1:
        for s in (-1, 1):
            a.poly([(x + s * 3, y - 6), (x + s * 7, y - 12), (x + s * 6, y - 4)], GOLD, 3)
    a.ball(x, y, 6.6, 8, r, 2.8 if kind != 3 else 2.4)
    for s in (-1, 1):
        a.rect(x + s * 3 - 1, y - 1, x + s * 3 + (0 if kind == 0 else 1), y - 1, INK)
        if kind in (1, 2):
            a.put(x + s * 5, y - 3, INK if kind == 1 else CRIM[2])
            a.put(x + s * 4, y - 2, INK if kind == 1 else CRIM[2])
    if kind == 0:
        a.rect(x - 5, y - 7, x + 4, y - 5, INK)
        a.rect(x - 1, y + 4, x + 1, y + 4, CRIM[2])
    elif kind == 1:
        a.rect(x - 3, y + 3, x + 3, y + 4, INK)
        a.put(x - 3, y + 3, PAPER[4])
        a.put(x + 3, y + 3, PAPER[4])
    elif kind == 2:
        a.poly([(x - 2, y + 2), (x + 2, y + 2), (x, y + 6)], PAPER, 3.4)
        a.put(x, y + 4, INK)
    else:
        a.rect(x - 3, y + 3, x + 2, y + 3, INK)
        a.poly([(x - 3, y + 6), (x + 3, y + 6), (x, y + 13)], PAPER, 3)


def masks():
    """Estante de máscaras: duas fileiras e uma vazia (a silhueta clara de onde ela estava)."""
    a = Art(96, 80)
    a.shadow(49, 58, 37, 5)
    a.box(14, 8, 81, 56, WOOD, 1.0)
    for y in (31, 55):
        a.rect(14, y, 81, y + 1, WOOD[3])
        a.rect(14, y + 2, 81, y + 2, INK)
    for x in (14, 80):
        a.rect(x, 8, x + 1, 57, WOOD[3])
    a.rect(12, 6, 83, 8, WOOD[3])
    a.rect(12, 9, 83, 9, INK)
    for (x, y, k) in ((25, 21, 0), (48, 22, 1), (71, 22, 2), (25, 44, 2), (71, 43, 3)):
        noh(a, x, y, k)
    a.ball(48, 44, 6.6, 8, NIGHT, 0.6, False)
    a.line([(14, 8), (30, 13), (48, 9), (66, 13), (81, 8)], 2, CRIM[2])
    for x in (30, 66):
        a.poly([(x - 2, 13), (x + 1, 13), (x + 2, 16), (x, 16), (x + 1, 19), (x - 2, 19)], PAPER, 3, True, 0.3, False)
    return a


def mirror():
    a = Art(96, 80)
    a.shadow(49, 58, 26, 5)
    a.box(25, 42, 70, 56, CRIM, 1.6)
    for x in (27, 49):
        a.box(x, 45, x + 19, 53, CRIM, 2.0)
        a.rect(x + 8, 49, x + 11, 49, GOLD[4])
    a.box(23, 38, 72, 41, OLD, 2.4)
    a.ball(48, 21, 15, 17, GOLD, 2.0)
    a.ball(48, 21, 12, 14, NIGHT, 1.6)
    a.line([(41, 15), (47, 9)], 1.6, NIGHT[4])
    a.line([(42, 21), (52, 11)], 1.2, NIGHT[3])
    a.line([(48, 22), (53, 28), (50, 33)], 1, INK)  # rachadura
    a.line([(53, 28), (58, 26)], 1, INK)
    a.cyl(29, 33, 33, 37, PINKS, 2.4, 1)
    a.cyl(62, 34, 68, 37, WAX, 2.4, 1)
    a.line([(36, 37), (44, 35)], 1.6, OLD[3])
    return a


def kimono(r, motif):
    a = Art(96, 80)
    a.shadow(49, 58, 32, 5)
    a.rect(16, 9, 80, 11, OLD[2])
    a.rect(16, 9, 80, 9, OLD[4])
    a.rect(16, 12, 80, 12, INK)
    a.rect(16, 8, 80, 8, INK)
    for x in (22, 73):
        a.rect(x, 12, x + 2, 57, OLD[1])
        a.rect(x, 12, x, 57, OLD[3])
        a.rect(x - 4, 56, x + 6, 58, OLD[1])
    a.poly([(20, 12), (76, 12), (79, 40), (64, 41), (62, 28), (63, 53), (33, 53), (34, 28), (32, 41), (17, 40)], r, 2.2)
    a.poly([(42, 12), (54, 12), (50, 27), (46, 27)], PAPER, 2.8)
    a.line([(42, 12), (48, 27), (48, 53)], 1.2, r[0])
    a.rect(34, 30, 62, 35, GOLD[2])
    a.rect(34, 30, 62, 30, GOLD[4])
    a.rect(34, 36, 62, 36, r[0])
    rnd = random.Random(motif)
    for (x, y) in ((25, 34), (71, 33), (39, 46), (57, 48), (28, 22), (68, 21), (38, 22)):
        if motif == 0:
            a.flat(g.star(x, y, 5, 3.6, 1.6), PINKS[4])
            a.put(x, y, GOLD[3])
        else:
            a.flat([(x - 4, y), (x, y - 3), (x + 4, y), (x, y + 1)], GOLD[3 + rnd.randint(0, 1)])
            a.put(x, y - 1, r[0])
    return a


def puppets():
    """Trave de bonecos de corda: três pendurados, um deles com os fios cortados."""
    a = Art(96, 80)
    a.shadow(49, 58, 36, 5)
    for x in (16, 78):
        a.rect(x, 6, x + 2, 57, WOOD[2])
        a.rect(x, 6, x, 57, WOOD[4])
        a.rect(x + 3, 6, x + 3, 57, INK)
        a.rect(x - 1, 6, x - 1, 57, INK)
        a.box(x - 4, 55, x + 6, 58, WOOD, 2)
    a.box(12, 4, 84, 7, WOOD, 2.6)
    for (x, y, r, k) in ((30, 28, CRIM, 0), (49, 34, NIGHT, 3), (67, 27, GREEN, 2)):
        for s in (-1, 0, 1):
            a.line([(x + s * 2, 8), (x + s * 8, y + (4 if s else -8))], 0.8, PAPER[2])
        for s in (-1, 1):
            a.line([(x + s * 4, y + 9), (x + s * 9, y + 5)], 3, INK)
            a.line([(x + s * 4, y + 9), (x + s * 9, y + 5)], 1.6, r[3])
            a.line([(x + s * 3, y + 20), (x + s * 4, y + 26)], 2.6, INK)
            a.line([(x + s * 3, y + 20), (x + s * 4, y + 26)], 1.2, PAPER[2])
        a.poly([(x - 5, y + 6), (x + 5, y + 6), (x + 7, y + 21), (x - 7, y + 21)], r, 2.3)
        a.rect(x - 5, y + 12, x + 5, y + 13, GOLD[3])
        noh(a, x, y, k)
    return a


def lantern():
    """Lanterna de papel alta, apagada e rasgada."""
    a = Art(96, 80)
    a.shadow(49, 58, 20, 5)
    a.box(36, 53, 59, 57, WOOD, 2)
    a.box(38, 14, 57, 17, WOOD, 2.4)
    a.box(38, 48, 57, 51, WOOD, 2)
    for y in range(18, 48):
        w = 9 + 5 * math.sin((y - 17) / 31 * math.pi)
        for x in range(int(48 - w), int(48 + w) + 1):
            a.tone(x, y, PAPER, 2.7 - (x - 40) / 14 - (0.9 if (y - 18) % 5 == 0 else 0))
        a.put(int(48 - w) - 1, y, INK)
        a.put(int(48 + w) + 1, y, INK)
    a.poly([(50, 30), (58, 27), (60, 38), (53, 41)], [NIGHT[0]], 0, False)
    a.line([(50, 30), (55, 33), (53, 41)], 1, PAPER[4])
    for (x0, y0, x1, y1) in ((40, 26, 46, 26), (43, 23, 43, 38), (39, 31, 47, 31), (40, 37, 46, 37)):
        a.rect(x0, y0, x1, y1, CRIM[2])
    a.rect(47, 8, 48, 13, INK)
    a.ball(48, 8, 3, 2, GOLD, 2)
    return a


def biwa():
    """Koto deitado num cavalete e o biwa encostado."""
    a = Art(96, 80)
    a.shadow(49, 58, 31, 5)
    a.poly([(18, 44), (74, 36), (80, 40), (80, 45), (22, 55), (17, 50)], OLD, 2.2)
    for k in range(5):
        a.line([(20, 46 + k * 1.6), (77, 37.6 + k * 1.6)], 0.7, PAPER[3 if k % 2 == 0 else 1])
    for k in range(6):
        a.poly([(28 + k * 8, 47 - k * 1.2), (30 + k * 8, 42 - k * 1.2), (32 + k * 8, 46 - k * 1.2)], PAPER, 3)
    for x in (26, 70):
        a.line([(x, 50), (x, 58)], 3.6, INK)
        a.line([(x, 50), (x, 58)], 1.8, OLD[1])
    a.line([(54, 30), (62, 4)], 4.6, INK)
    a.line([(54, 30), (62, 4)], 2.6, OLD[1])
    a.ball(50, 36, 10, 13, OLD, 2.6)
    a.ball(49, 38, 3, 3, [INK], 0, False)
    a.line([(47, 46), (60, 8)], 0.8, PAPER[4])
    a.line([(50, 46), (62, 8)], 0.8, PAPER[4])
    a.rect(58, 5, 66, 6, CRIM[3])
    return a


def tree():
    """Cerejeira de papelão, de cenário: tronco pintado, copa em recortes e a escora à vista."""
    a = Art(96, 80)
    a.shadow(49, 58, 25, 5)
    a.poly([(62, 34), (66, 34), (74, 57), (70, 57)], WOOD, 2)
    a.box(28, 54, 68, 57, WOOD, 2.2)
    a.poly([(42, 55), (45, 36), (34, 24), (38, 22), (47, 30), (52, 16), (56, 18), (53, 36), (57, 55)], OLD, 2)
    for (x, y, r) in ((27, 22, 13), (46, 12, 13), (66, 19, 14), (36, 32, 9), (62, 32, 9)):
        a.ball(x, y, r, r * 0.8, PINKS, 2.6)
    for k in range(34):
        x, y = 16 + h2(k, 3) * 64, 4 + h2(k, 9) * 34
        if a.solid(x, y) and a.px[int(x), int(y)][:3] in PINKS:
            a.flat(g.star(x, y, 5, 2.6, 1.2), PINKS[4])
            a.put(x, y, CRIM[3])
    return a


def wave():
    """Ondas de cenário em três recortes, um atrás do outro."""
    a = Art(96, 80)
    a.shadow(49, 58, 40, 5)
    a.box(12, 55, 84, 57, WOOD, 2)
    for (y0, off, r, v) in ((22, 0, NIGHT, 2.0), (32, 7, TEAL, 1.8), (42, 1, TEAL, 2.8)):
        pts = [(11, 55)]
        for k in range(5):
            x = 11 + off * 0.6 + k * 15
            pts += [(x, y0 + 9), (x + 5, y0 + 1), (x + 11, y0), (x + 14, y0 + 5), (x + 9, y0 + 5)]
        pts += [(84, y0 + 10), (84, 55)]
        a.poly([(min(84, x), y) for x, y in pts], r, v)
        for k in range(5):
            x = 11 + off * 0.6 + k * 15
            a.line([(x + 1, y0 + 7), (x + 5, y0 + 2), (min(83, x + 11), y0 + 1)], 1.6, PAPER[4])
            a.line([(x + 2, y0 + 12), (x + 7, y0 + 9)], 1, r[4])
    return a


def moon():
    """Lua de papel num poste, com nuvens pintadas."""
    a = Art(96, 80)
    a.shadow(49, 58, 26, 5)
    a.box(30, 54, 66, 57, WOOD, 2.2)
    for x in (39, 56):
        a.line([(x, 38), (x, 55)], 3.4, INK)
        a.line([(x, 38), (x, 55)], 1.6, WOOD[3])
    a.ball(48, 24, 21, 21, GOLD, 3.2)
    a.ball(48, 24, 18.4, 18.4, PAPER, 3.0, False)
    for (x, y, r) in ((40, 17, 4), (55, 14, 2.4), (58, 27, 3.4), (44, 31, 2.6)):
        a.ball(x, y, r, r * 0.8, PAPER, 1.6, False)
    for (x, y, w) in ((29, 36, 15), (63, 32, 17)):
        a.poly([(x - w, y), (x - w + 4, y - 4), (x - 3, y - 4), (x, y - 7), (x + 6, y - 4), (x + w, y), (x + w - 3, y + 3), (x - w + 3, y + 3)], NIGHT, 2.4)
    a.line([(46, 4), (50, 12), (47, 16)], 1, WOOD[1])
    return a


# ---- de chão

def cushions():
    a = Art(96, 80)
    for (x, y, r, t) in ((30, 50, CRIM, 0.1), (57, 46, NIGHT, -0.15), (68, 60, CRIM, 0.3)):
        a.shadow(x + 1, y + 6, 13, 5, 96)
        c, s = math.cos(t), math.sin(t)
        q = [(x + (u * c - v * s) * 12, y + (u * s + v * c) * 7) for u, v in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        a.poly(q, r, 2.4)
        a.put(x, y, GOLD[4])
        a.put(x + 1, y, GOLD[2])
        for (u, v) in q:
            a.put(u, v + 1, GOLD[3])
    return a


def fan():
    a = Art(96, 80)
    a.shadow(49, 62, 20, 5, 90)
    for k in range(10):
        t0, t1 = math.pi * (1.08 + k * 0.084), math.pi * (1.08 + (k + 1) * 0.084)
        a.poly([(48, 64), (48 + math.cos(t0) * 22, 64 + math.sin(t0) * 15), (48 + math.cos(t1) * 22, 64 + math.sin(t1) * 15)], CRIM if k % 2 else GOLD, 2.4, True, 0.3, False)
    a.ball(48, 57, 5, 3.4, PAPER, 3, False)
    a.rect(47, 63, 49, 65, INK)
    return a


def script():
    a = Art(96, 80)
    for (x, y, t) in ((34, 50, 0.3), (54, 58, -0.4), (66, 48, 0.1), (44, 64, 1.0)):
        c, s = math.cos(t), math.sin(t)
        q = [(x + (u * c - v * s), y + (u * s + v * c) * 0.75) for u, v in ((-6, -8), (6, -8), (6, 8), (-6, 8))]
        a.poly(q, PAPER, 2.6, True, 0.4)
        for k in (-3, 0, 3):
            a.line([(x + k * c + 5 * s, y + (k * s - 5 * c) * 0.75), (x + k * c - 4 * s, y + (k * s + 4 * c) * 0.75)], 0.8, WOOD[1])
    return a


def rope():
    """Corda sagrada caída, com os papéis dobrados."""
    a = Art(96, 80)
    pts = [(14 + k * 4, 54 + 5 * math.sin(k * 0.55)) for k in range(18)]
    a.line([(x, y + 2) for x, y in pts], 5, INK, 100)
    a.line(pts, 4.6, INK)
    a.line(pts, 3, CRIM[2])
    for k, (x, y) in enumerate(pts):
        a.put(x, y - 1, CRIM[4])
        a.put(x + 1, y + 1, CRIM[1])
        if k % 5 == 2:
            a.poly([(x - 2, y + 2), (x + 2, y + 2), (x + 4, y + 6), (x + 1, y + 6), (x + 3, y + 11), (x - 1, y + 11), (x, y + 7), (x - 2, y + 7)], PAPER, 3, True, 0.3, False)
    return a


def maskfloor():
    a = Art(96, 80)
    a.shadow(49, 62, 11, 4, 100)
    noh(a, 48, 54, 0)
    a.line([(51, 47), (49, 53), (52, 58)], 1, INK)
    a.line([(41, 55), (34, 58), (37, 63)], 1.2, CRIM[2])
    a.line([(55, 55), (62, 60)], 1.2, CRIM[2])
    return a


def petals():
    a = Art(96, 80)
    for k in range(30):
        t, r = h2(k, 1) * math.tau, math.sqrt(h2(k, 2))
        x, y = 48 + math.cos(t) * r * 30, 54 + math.sin(t) * r * 14
        c = PINKS[2 + int(h2(k, 5) * 3)]
        a.put(x, y, c)
        a.put(x + 1, y, c)
        a.put(x + (k % 2), y + 1, PINKS[1])
    return a


def geta():
    a = Art(96, 80)
    for (x, y, t) in ((40, 54, 0.3), (55, 58, -0.2)):
        a.shadow(x + 1, y + 3, 6, 9, 90)
        c, s = math.cos(t), math.sin(t)
        a.poly([(x + u * c - v * s, y + u * s + v * c) for u, v in ((-4, -8), (4, -8), (4, 8), (-4, 8))], OLD, 2.8)
        a.line([(x + 5 * s, y - 5 * c), (x - 3 * c, y + 1)], 1.4, CRIM[3])
        a.line([(x + 5 * s, y - 5 * c), (x + 3 * c, y + 2)], 1.4, CRIM[3])
    return a


def cloth():
    """Pano de cortina caído, com dobras."""
    a = Art(96, 80)
    a.shadow(49, 58, 36, 13, 80)
    a.poly([(14, 52), (24, 45), (40, 48), (54, 43), (72, 47), (84, 54), (78, 62), (62, 60), (50, 66), (32, 61), (20, 63)], CRIM, 2.0)
    for (x0, y0, x1, y1) in ((26, 47, 24, 60), (42, 50, 36, 60), (55, 46, 52, 63), (70, 49, 66, 58)):
        a.line([(x0, y0), (x1, y1)], 1.8, CRIM[0])
        a.line([(x0 + 2, y0), (x1 + 2, y1)], 1.2, CRIM[3])
    for k in range(12):
        a.rect(22 + k * 5, 61 + int(3 * math.sin(k)), 23 + k * 5, 64 + int(3 * math.sin(k)), GOLD[3 - k % 2])
    return a


PIECES = [candle, lambda: screen(0), lambda: screen(1), lambda: screen(2), taiko, drums, masks, mirror, lambda: kimono(CRIM, 0), lambda: kimono(TEAL, 1), puppets,
    lantern, biwa, tree, wave, moon, cushions, fan, script, rope, maskfloor, petals, geta, cloth]


def paint_pieces():
    rows = (len(PIECES) + 3) // 4
    im = Image.new("RGBA", (384, rows * 80), (0, 0, 0, 0))
    for k, fn in enumerate(PIECES):
        im.paste(fn().im, (k % 4 * 96, k // 4 * 80))
    im.save(f"{MAPS}/ecruteak.png")


# ---------------------------------------------------------------- casa: faces (y 0 a 47) e pisos (y 48 a 111), 64 px por sala

def planks(a, ox, r, v=2.0, wide=8):
    """Tábuas em pé de parede velha."""
    for y in range(48):
        for x in range(64):
            k = x // wide
            t = v + (h2(k, 1, ox) - 0.5) * 0.8 - 0.5 * (y / 48) + (noise(x * 0.9, y / 9, ox) - 0.5) * 0.8
            if x % wide == 0:
                t = -1
            elif x % wide == 1:
                t += 0.7
            a.tone(ox + x, y, r, t)


def rail(a, ox, y, r, h=3):
    for q in range(h):
        for x in range(64):
            a.put(ox + x, y + q, r[3] if q == 0 else r[2 if q < h - 1 else 0])
    a.rect(ox, y + h, ox + 63, y + h, INK)


def drape(a, ox, y0, y1, r, amp=2.4, per=9.0):
    for y in range(y0, y1 + 1):
        for x in range(64):
            f = math.sin(x * math.tau / (64 / round(64 / per)) + math.sin(y * 0.08) * 0.5)
            a.tone(ox + x, y, r, 2.0 + f * 1.3 - (y - y0) / (y1 - y0) * 0.7)
    for x in range(64):
        a.put(ox + x, y1, GOLD[1])
        a.put(ox + x, y1 - 1, GOLD[3] if x % 3 else GOLD[1])
        a.put(ox + x, y1 - 2, GOLD[2])


def garland(a, ox, y, n=4):
    """Corda com papéis dobrados presa na parede."""
    for x in range(64):
        yy = y + int(round(3 * abs(math.sin(x * math.pi * n / 64))))
        a.rect(ox + x, yy, ox + x, yy + 1, CRIM[3 if x % 3 else 1])
        a.put(ox + x, yy + 2, INK)
    for k in range(n):
        x = ox + int((k + 0.5) * 64 / n)
        a.poly([(x - 2, y + 4), (x + 2, y + 4), (x + 3, y + 8), (x + 1, y + 8), (x + 2, y + 12), (x - 2, y + 12), (x - 1, y + 8), (x - 2, y + 8)], PAPER, 3, True, 0.3, False)


def faces(a):
    # 0 plateia: tábuas com frisa e corda
    planks(a, 0, WOOD, 1.9)
    rail(a, 0, 16, OLD)
    garland(a, 0, 20)
    rail(a, 0, 44, WOOD, 3)
    # 1 fundo do palco: cortina
    drape(a, 64, 0, 45, CRIM)
    for x in range(64):
        yy = 5 + int(round(5 * abs(math.sin(x * math.pi * 2 / 64))))
        for y in range(0, yy):
            a.tone(64 + x, y, CRIM, 1.2 + math.sin(x * 0.8))
        a.rect(64 + x, yy, 64 + x, yy + 1, GOLD[3 if x % 2 else 2])
        a.put(64 + x, yy + 2, INK)
    a.rect(64, 46, 127, 47, INK)
    # 2 camarins: papel de parede e ganchos com fitas
    planks(a, 128, NIGHT, 1.7, 16)
    rail(a, 128, 16, WOOD)
    for k in range(4):
        x = 136 + k * 16
        a.rect(x, 21, x + 1, 22, GOLD[3])
        a.rect(x, 23, x + 1, 30 + k % 2 * 5, [CRIM, LILAC, TEAL, GOLD][k][3])
        a.put(x + 1, 31 + k % 2 * 5, INK)
    rail(a, 128, 43, WOOD, 4)
    # 3 tambores: treliça vermelha
    planks(a, 192, CRIM, 1.2)
    rail(a, 192, 16, OLD)
    for x in range(64):
        for y in range(20, 43):
            if x % 16 in (0, 1) or y in (30, 31):
                a.put(192 + x, y, OLD[3 if x % 16 == 0 or y == 30 else 1])
    rail(a, 192, 43, OLD, 4)
    # 4 casa de chá: portas de papel
    a.rect(256, 0, 319, 47, OLD[1])
    for y in range(17, 44):
        for x in range(64):
            grid = x % 32 in (0, 1, 31) or x % 8 == 0 or (y - 17) % 9 == 0
            a.put(256 + x, y, OLD[1] if grid else PAPER[2 + int(noise(x / 7, y / 7, 4) * 1.6)])
    a.poly([(292, 22), (300, 20), (302, 31), (295, 34)], [NIGHT[0]], 0, False)
    rail(a, 256, 14, OLD)
    rail(a, 256, 43, OLD, 4)
    # 5 bonecos: cortininha preta e listrada
    for x in range(64):
        for y in range(48):
            a.tone(320 + x, y, [IRON, GREEN, OLD][x // 8 % 3], 1.6 - y / 60 + (0.7 if x % 8 == 0 else 0))
    rail(a, 320, 16, GOLD)
    rail(a, 320, 43, WOOD, 4)
    # 6 lanternas: tábuas e fila de lanternas apagadas
    planks(a, 384, WOOD, 1.6)
    rail(a, 384, 16, OLD)
    for k in range(4):
        x = 392 + k * 16
        a.rect(x, 20, x, 23, INK)
        a.ball(x, 30, 5, 6.5, CRIM if k % 2 else PAPER, 2.2)
        a.rect(x - 3, 23, x + 2, 23, INK)
        a.rect(x - 2, 28, x + 1, 32, PAPER[3] if k % 2 else CRIM[2])
    rail(a, 384, 43, WOOD, 4)
    # 7 figurinos: cabides com mangas
    planks(a, 448, NIGHT, 1.4, 16)
    rail(a, 448, 16, GOLD)
    for k, r in enumerate([PINKS, TEAL, GOLD, LILAC]):
        x = 449 + k * 16
        a.poly([(x, 20), (x + 14, 20), (x + 14, 32), (x + 11, 32), (x + 11, 42), (x + 3, 42), (x + 3, 32), (x, 32)], r, 1.7)
        a.line([(x + 7, 20), (x + 7, 41)], 1, r[0])
    # 8 saguão: tábuas escuras e cartazes
    planks(a, 512, WOOD, 1.3)
    rail(a, 512, 16, CRIM)
    for k in range(2):
        x = 518 + k * 32
        a.box(x, 21, x + 19, 41, PAPER, 2.6)
        noh(a, x + 10, 32, 1 + k)
    rail(a, 512, 44, WOOD, 3)
    # 9 coluna laqueada, com corda
    for x in range(64):
        for y in range(48):
            a.tone(576 + x, y, CRIM, 2.6 - 2.4 * abs(((x % 32) + 0.5) / 32 - 0.35))
        if x % 32 in (0, 31):
            a.rect(576 + x, 0, 576 + x, 47, INK)
    garland(a, 576, 16, 4)
    for (y, h) in ((0, 5), (41, 7)):
        for x in range(64):
            for q in range(h):
                a.put(576 + x, y + q, GOLD[3 if q == 0 else 1 if q == h - 1 else 2])
    # 10 boca de cena: moldura dourada com máscara
    for x in range(96):
        for y in range(48):
            a.tone(640 + x, y, OLD, 1.9 - y / 60 + (0.7 if x % 16 == 0 else 0) - (0.9 if x % 16 == 15 else 0))
    for (y, h) in ((0, 4), (43, 5)):
        for x in range(96):
            for q in range(h):
                a.put(640 + x, y + q, GOLD[3 if q == 0 else 1 if q == h - 1 else 2])
    noh(a, 640 + 24, 20, 1)
    noh(a, 640 + 72, 20, 0)
    for cx in (24, 72):
        a.line([(640 + cx - 14, 6), (640 + cx - 9, 24), (640 + cx - 12, 41)], 4, CRIM[2])
        a.line([(640 + cx + 14, 6), (640 + cx + 9, 24), (640 + cx + 12, 41)], 4, CRIM[1])


def boards(a, ox, r, v, h=8, long=64, seed=0):
    """Assoalho deitado: tábuas de `h` px, com veio, pregos e emendas."""
    for y in range(64):
        k = y // h
        cut = int(h2(k, seed, 11) * 64)
        for x in range(64):
            t = v + (h2(k, seed, 3) - 0.5) * 0.7 + (noise(x / 11, y * 0.9, seed + 20) - 0.5) * 0.9
            if y % h == 0:
                t = v - 1.7
            elif y % h == 1:
                t += 0.45
            if (x - cut) % 64 == 0 and y % h:
                t = v - 1.5
            if (x - cut) % 64 in (3, 61) and y % h in (3,):
                t = v - 1.4
            a.tone(ox + x, 48 + y, r, t)


def floors(a):
    boards(a, 0, WOOD, 2.0, 8, seed=1)
    boards(a, 64, OLD, 1.7, 16, seed=2)  # palco: tábuas largas
    boards(a, 128, WOOD, 1.6, 8, seed=3)
    boards(a, 192, OLD, 1.4, 8, seed=4)
    for y in range(64):  # 4 tatame
        for x in range(64):
            half = (x // 32 + y // 32) % 2
            u = (y if half else x) % 32
            t = 2.3 + (0.35 if (x if half else y) % 2 else -0.15) + (noise(x / 9, y / 9, 31) - 0.5) * 0.8
            a.tone(256 + x, 48 + y, GREEN, t - 0.4)
            if u in (0, 1, 30, 31):
                a.put(256 + x, 48 + y, NIGHT[1] if u in (1, 30) else INK)
    boards(a, 320, WOOD, 1.8, 8, seed=5)
    for y in range(64):  # 5 oficina: tapete xadrez gasto
        for x in range(64):
            if noise(x / 12, y / 12, 41) > 0.46:
                a.tone(320 + x, 48 + y, GREEN if (x // 8 + y // 8) % 2 else WOOD, 1.7)
    boards(a, 384, WOOD, 1.7, 8, seed=6)
    for y in range(64):  # 7 figurinos: carpete azul com losangos
        for x in range(64):
            q = abs(x % 32 - 16) + abs(y % 32 - 16)
            t = 1.6 + (0.9 if q in (13, 14) else 0) + (0.8 if q < 3 else 0) + (noise(x / 6, y / 6, 51) - 0.5) * 0.9
            a.tone(448 + x, 48 + y, NIGHT, t)
    for y in range(64):  # 8 saguão: passadeira carmim
        for x in range(64):
            q = max(abs(x % 32 - 16), abs(y % 32 - 16))
            t = 0.75 + (0.7 if q == 11 else 0) + (0.8 if abs(x % 32 - 16) + abs(y % 32 - 16) < 4 else 0) + (noise(x / 5, y / 5, 61) - 0.5) * 0.9
            a.tone(512 + x, 48 + y, CRIM, t)


def paint_house():
    a = Art(736, 112)
    faces(a)
    floors(a)
    a.im.save(f"{MAPS}/ecruteak_house.png")


# ---------------------------------------------------------------- miúdos: chamas, fumaça, vela de mão, fendas

def paint_bits():
    """Linha 0: chama em 4 quadros (16 × 20) e em pé de vento (4). Linha 1 (y 20): fumaça em 4 quadros. Linha 2 (y 40): vela de
    mão no suporte, na mão, e as rachaduras em 3 quadros (32 × 32)."""
    a = Art(160, 72)
    fire = ramp("b4361c f07c28 ffc04c fff0a8 ffffff")
    for k in range(8):
        lean = [0, 1, 0, -1, 4, 5, 4, 3][k]
        tall = [12, 14, 13, 11, 8, 7, 9, 7][k]
        x, y = k * 16 + 8, 17
        a.poly([(x - 4, y - 3), (x - 2 + lean * 0.5, y - tall * 0.6), (x + lean, y - tall), (x + 2 + lean * 0.4, y - tall * 0.5), (x + 4, y - 3), (x + 2, y), (x - 2, y)], [fire[1]], 0, False)
        for yy in range(int(y - tall), y + 1):  # contorno que segura a chama sobre qualquer fundo
            for xx in range(x - 7, x + 8):
                if a.px[xx, yy][3] == 0 and any(0 <= xx + d < 160 and a.px[xx + d, yy][:3] == fire[1] for d in (-1, 1)):
                    a.put(xx, yy, fire[0], 254)
        a.flat([(x - 2, y - 2), (x + lean * 0.5, y - tall * 0.62), (x + 2, y - 2), (x, y)], fire[2])
        a.flat([(x - 1, y - 2), (x, y - tall * 0.4), (x + 1, y - 2)], fire[4])
        a.put(x, y, NIGHT[3])
    for k in range(4):
        for j in range(5):
            x, y = k * 16 + 8 + 2.4 * math.sin(j * 1.3 + k), 38 - j * 3 - k
            a.ball(x, y, 2.6 - k * 0.3, 2.2 - k * 0.3, LILAC, 2.8 - k * 0.3, k == 0 and j < 2)
    a.shadow(17, 68, 10, 3)
    a.poly([(8, 67), (12, 58), (22, 58), (26, 67)], WOOD, 2.4)
    a.ball(17, 57, 7, 2.6, GOLD, 2.6)
    candle_stick(a, 17, 50, 56)
    a.ball(48, 62, 6, 2.6, GOLD, 2.6)
    a.line([(53, 62), (58, 60)], 2, GOLD[2])
    candle_stick(a, 48, 54, 61)
    for k in range(3):
        cx, cy = 80 + k * 32, 56
        rnd = random.Random(4)
        for j in range(4 + k * 2):
            t = j * math.tau / (4 + k * 2) + 0.3
            pts = [(cx, cy)]
            for q in range(1, 3 + k):
                r = q * 4.4
                pts.append((cx + math.cos(t + rnd.uniform(-0.4, 0.4)) * r, cy + math.sin(t + rnd.uniform(-0.4, 0.4)) * r * 0.75))
            a.line([(x, y + 1) for x, y in pts], 1.4, PAPER[3])
            a.line(pts, 1.6 + k * 0.3, INK)
    a.im.save(f"{MAPS}/ecruteak_bits.png")


# ---------------------------------------------------------------- arena

def paint_arena():
    """Castiçal grande (64 × 88, pé em 32, 80), dois quadros iguais; e a crista do Morty no palco giratório."""
    a = Art(128, 88)
    for k in range(2):
        ox = k * 64
        b = Art(64, 88)
        b.poly([(16, 64), (48, 64), (48, 80), (16, 80)], CRIM, 1.6)
        b.poly([(16, 56), (48, 56), (48, 64), (16, 64)], CRIM, 2.7)
        for x in (16, 47):
            b.rect(x, 64, x, 80, GOLD[2])
        b.rect(16, 64, 48, 65, GOLD[3])
        b.rect(16, 78, 48, 79, GOLD[1])
        noh(b, 32, 72, 1)
        b.line([(32, 26), (32, 58)], 7, INK)
        b.line([(32, 26), (32, 58)], 4.6, IRON[2])
        b.line([(31, 26), (31, 58)], 1.4, IRON[4])
        b.ball(32, 40, 5, 4, GOLD, 2.4)
        for s in (-1, 1):
            b.line([(32, 46), (32 + s * 11, 43), (32 + s * 15, 35)], 4, INK)
            b.line([(32, 46), (32 + s * 11, 43), (32 + s * 15, 35)], 2, IRON[3])
        for (x, y, h) in ((32, 14, 12), (17, 23, 9), (47, 23, 9)):
            b.poly([(x - 7, y + h), (x + 7, y + h), (x + 4, y + h + 4), (x - 4, y + h + 4)], GOLD, 2.4)
            candle_stick(b, x, y, y + h - 1)
        a.im.paste(b.im, (ox, 0))
    os.makedirs(ARENA, exist_ok=True)
    a.im.save(f"{ARENA}/post.png")
    # Insígnia Névoa: disco com três bolhas de névoa e o olho.
    c = Art(120, 120)
    c.ball(60, 60, 52, 52, LILAC, 1.4)
    c.ball(60, 60, 46, 46, WOOD, 1.6)
    for k in range(3):
        t = -math.pi / 2 + k * math.tau / 3
        c.ball(60 + math.cos(t) * 24, 60 + math.sin(t) * 24, 17, 17, LILAC, 2.6)
        c.ball(60 + math.cos(t) * 24, 60 + math.sin(t) * 24, 8, 8, WOOD, 1.2)
    c.ball(60, 60, 11, 11, CRIM, 2.6)
    c.ball(60, 60, 4, 7, [INK], 0, False)
    c.im.save(f"{ARENA}/crest.png")


# ---------------------------------------------------------------- cartão

def paint_card():
    """Fundo do cartão, 480 × 270: o palco visto da plateia, com as velas da ribalta e a lua de papel."""
    a = Art(480, 270)
    for y in range(270):
        for x in range(480):
            if y < 190:
                a.tone(x, y, NIGHT, 0.6 + 1.2 * max(0, 1 - math.hypot(x - 240, y - 92) / 190) + (noise(x / 30, y / 14, 3) - 0.5) * 0.7)
            else:
                k = (y - 184) / 86
                u = (x - 240) / (0.5 + k)
                a.tone(x, y, OLD, 0.7 + k * 1.5 - (1.2 if int(math.floor(u / 20)) != int(math.floor((u - 1.2) / 20)) else 0) + (h2(math.floor(u / 20), 1) - 0.5) * 0.7)
    a.ball(240, 84, 56, 56, GOLD, 3.1)
    a.ball(240, 84, 51, 51, PAPER, 3.0, False)
    for (x, y, r) in ((218, 64, 9), (262, 58, 6), (268, 96, 9), (226, 104, 6)):
        a.ball(x, y, r, r * 0.8, PAPER, 1.9, False)

    def put(im, x, foot, k=1):
        im = im.resize((im.width * k, im.height * k), 0)
        a.im.alpha_composite(im, (x - 48 * k, foot - 58 * k))
    put(wave().im, 190, 192)
    put(wave().im, 290, 194)
    put(tree().im, 112, 198, 2)
    put(tree().im, 372, 198, 2)
    for y in range(200):  # cortinas dos lados e a sanefa
        for x in range(480):
            d = min(x, 479 - x)
            edge = 74 - 26 * math.sin(min(1, y / 150) * math.pi) + 4 * math.sin(y * 0.09)
            top = 26 + 9 * abs(math.sin(x * math.pi / 60))
            if d < edge or y < top:
                f = math.sin((d if y >= top else x) * 0.42 + math.sin(y * 0.03))
                a.tone(x, y, CRIM, 1.9 + f * 1.2 - (0.5 if y < top else y / 260))
            elif d < edge + 2 or y < top + 3:
                a.put(x, y, GOLD[3] if (x + y) % 3 else GOLD[1])
    for y in range(190, 200):
        for x in range(480):
            a.tone(x, y, CRIM, 2.4 - (y - 190) * 0.25)
        a.put(0, y, INK)
    for x in range(480):
        a.put(x, 189, GOLD[3])
        a.put(x, 200, INK)
    put(candle().im, 44, 262, 3)
    put(candle().im, 436, 262, 3)
    bits = Image.open(f"{MAPS}/ecruteak_bits.png").convert("RGBA")
    for (cx, foot) in ((44, 262), (436, 262)):
        for j, (dx, dy) in enumerate(((0, -46), (-10, -38), (10, -38))):
            fl = bits.crop((j * 16, 0, j * 16 + 16, 20)).resize((48, 60), 0)
            a.im.alpha_composite(fl, (cx + dx * 3 - 24, foot + dy * 3 - 50))
    for k in range(9):  # ribalta
        x = 110 + k * 32
        a.rect(x - 2, 196, x + 2, 203, WAX[3])
        a.rect(x - 3, 203, x + 3, 204, GOLD[2])
        a.im.alpha_composite(bits.crop((k % 4 * 16, 0, k % 4 * 16 + 16, 20)), (x - 8, 178))
    os.makedirs(ARENA, exist_ok=True)
    a.im.convert("RGB").save(f"{ARENA}/card.png")


JOBS = {k[6:]: v for k, v in list(globals().items()) if k.startswith("paint_") and callable(v)}
if __name__ == "__main__":
    for job in sys.argv[1:] or ["pieces", "house", "bits", "arena", "card"]:
        JOBS[job]()
        print(job)
