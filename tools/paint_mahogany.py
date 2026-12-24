#!/usr/bin/env python3
"""Arte do Ginásio de Mahogany (plano docs/plans/2026-12-24-johto.md, J11): as peças da loja falsa, da câmara fria, da casa de banho,
do jardim ninja e do salão do mestre; os pisos e as faces; a casca de gelo do jogador e os blocos da horda; os golpes da equipe do
Pryce; o braseiro e a insígnia da arena e o fundo do cartão. Tudo desenhado aqui, em px de arte (1 px = 2 px de mundo), com luz de
cima-esquerda e a classe Art de paint_goldenrod. Só PIL.
Uso: python3 tools/paint_mahogany.py [pieces|house|shell|moves|big|arena|card]...; depois godot --headless --import
"""
import math
import os
import random
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import paint_goldenrod as g  # noqa: E402
from paint_goldenrod import Art, bayer, h2, noise, ramp, text  # noqa: E402

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
MAPS, ARENA = os.path.join(ROOT, "assets/maps"), os.path.join(ROOT, "assets/arena/mahogany")
INK = g.INK = (27, 16, 26)

MOG = ramp("35131a 5e2222 8c3b2c b9603e e6a070")
CEDAR = ramp("3a2420 63402e 906244 bd8e62 e8c494")
SNOW = ramp("5c6c94 8ea4c4 bed0e2 e4eef6 ffffff")
ICE = ramp("1a3a64 2f6c9a 5aaaca a4e0ea f0ffff")
SLATE = ramp("20222e 363c4c 545e6e 7a8692 a8b2b6")
STEEL = ramp("262a3a 465068 74829a a8b8c8 e2ecf2")
GOLD = ramp("4e2c14 90601e cc9634 f0c860 fff4b8")
RED = ramp("4a101c 8c1c2a c83c3c f07a5c ffc090")
NAVY = ramp("14162c 252c50 3e4c80 6c80b4 a8bce0")
STRAW = ramp("46382c 78603c ae8e52 d8bc78 f6e6b0")
TATAMI = ramp("3c402e 5c6640 828c56 a8ae74 d0d29c")
TILE = ramp("234650 3c7480 6ca8a8 a6d2c4 dcf2e2")
PAPER = ramp("70584c a68a70 d6c09a f2e4c0 fffcec")
PINE = ramp("12282c 1c4438 30684a 549060 90bc7c")
FIRE = ramp("8a2414 d8481c f88c28 ffd050 fff8c0")
FUR = ramp("2a1a1c 4a2c26 744834 9c6a48 c89a6c")
EARTH = ramp("28242a 40383a 5c5048 7c6c58 a08e70")


# ---------------------------------------------------------------- miúdos

def snow(a, pts, h=3, seed=1, drip=True):
    """Neve acumulada sobre um topo: `pts` é a linha de cima da peça (x crescente). Beira irregular, barriga azul e fio de luz."""
    for i in range(len(pts) - 1):
        (x0, y0), (x1, y1) = pts[i], pts[i + 1]
        for x in range(int(x0), int(x1) + (1 if i == len(pts) - 2 else 0)):
            y = y0 + (y1 - y0) * (x - x0) / max(1, x1 - x0)
            t = h + (noise(x / 5, 3, seed) - 0.4) * 2.4
            edge = min(x - pts[0][0], pts[-1][0] - x)
            t = min(t, 1 + edge * 0.9)
            top, low = int(round(y - t)), int(round(y + (noise(x / 3, 9, seed + 1) * 2.6 if drip else 0)))
            for q in range(top, low + 1):
                k = (q - top) / max(1, low - top)
                a.tone(x, q, SNOW, 4.2 - 2.6 * k)
            a.put(x, top - 1, INK)


def icicles(a, x0, x1, y, seed=1, long=7, step=3):
    """Pingentes de gelo pendurados numa beira."""
    x = x0
    k = 0
    while x < x1:
        n = int(2 + h2(k, 3, seed) * long)
        w = 1 if n < 4 else 2
        for q in range(n):
            ww = w if q < n * 0.55 else 1
            for u in range(ww):
                a.put(x + u, y + q, ICE[4 if u == 0 else 2])
        a.put(x, y + n, ICE[1])
        x += step + int(h2(k, 5, seed) * 3)
        k += 1


def drift(a, cx, w, y=58, seed=1, h=4):
    """Neve encostada no pé da peça: é o que a prende ao chão."""
    rnd = random.Random(seed)
    n = max(3, int(w / 5))
    for k in range(n):
        x = cx - w + (k + 0.5) * 2 * w / n + rnd.uniform(-1.5, 1.5)
        a.ball(x, y - rnd.uniform(-0.5, 1.5), rnd.uniform(4.5, 7), rnd.uniform(2.0, h * 0.75), SNOW, 2.0 + rnd.uniform(-0.3, 0.4), k % 2 == 0)


def rocket(a, x, y, c=RED, k=1):
    """O R da Equipe Rocket."""
    a.rect(x, y, x + 2 * k, y + 9 * k, c[3])
    a.rect(x, y, x + 6 * k, y + 1 * k, c[3])
    a.rect(x + 5 * k, y + 1 * k, x + 7 * k, y + 4 * k, c[3])
    a.rect(x, y + 4 * k, x + 6 * k, y + 5 * k, c[2])
    a.line([(x + 4 * k, y + 5 * k), (x + 7 * k, y + 9 * k)], 2.2 * k, c[2])


def star4(a, x, y, r, pal=STEEL, rot=0.0, v=2.6):
    """Shuriken de quatro pontas com o furo no meio."""
    a.poly(g.star(x, y, 4, r, r * 0.34, rot), pal, v)
    a.ball(x, y, max(1.0, r * 0.18), max(1.0, r * 0.18), SLATE, 0.2, False)


def flame(a, x, y, k, f=0):
    """Labareda em três línguas."""
    for (dx, h, w, v) in ((-3.5, 7, 3.4, 1.4), (3.5, 8 + f, 3.4, 1.4), (0, 13 - f, 5, 2.2)):
        a.poly([(x + (dx - w) * k, y), (x + (dx - w * 0.7) * k, y - h * 0.5 * k), (x + (dx + (f - 1) * 0.8) * k, y - h * k), (x + (dx + w * 0.8) * k, y - h * 0.45 * k), (x + (dx + w) * k, y)], FIRE, v, dx != 0, 0.2)
    a.ball(x, y - 3 * k, 2.6 * k, 3.4 * k, FIRE, 4.0, False)


# ---------------------------------------------------------------- peças (96 × 80, pé em 48, 58)

def hearth():
    """Fogareiro: caixa de pedra com areia, tripé de ferro e a chaleira pendurada. O fogo é da mecânica."""
    a = Art(96, 80)
    a.shadow(49, 60, 27, 7)
    a.poly([(24, 50), (31, 44), (65, 44), (72, 50), (72, 60), (24, 60)], SLATE, 1.8)
    a.poly([(26, 50), (32, 45), (64, 45), (70, 50), (66, 54), (30, 54)], SLATE, 3.0)
    a.poly([(31, 50), (35, 47), (61, 47), (65, 50), (62, 52), (34, 52)], EARTH, 1.0)
    for x in range(34, 64, 5):
        a.ball(x, 50 + (x % 3) * 0.6, 2.8, 1.8, FUR, 1.2 + (x % 2) * 0.8, x % 2 == 0)
    a.rect(25, 57, 71, 57, SLATE[1])
    for x in (36, 48, 60):
        a.rect(x, 55, x, 60, SLATE[0])
    for (x0, x1) in ((48, 27), (48, 69)):
        a.line([(x0, 15), (x1, 53)], 3.6, INK)
        a.line([(x0, 15), (x1, 53)], 1.8, STEEL[2])
        a.line([(x0 - 1, 15), (x1 - 1, 52)], 0.8, STEEL[3])
    a.ball(48, 15, 3, 2.6, STEEL, 2.4)
    a.rect(47, 18, 48, 25, STEEL[1])
    a.line([(41, 31), (42, 25), (54, 25), (55, 31)], 2.6, INK)
    a.line([(41, 31), (42, 25), (54, 25), (55, 31)], 1.2, STEEL[2])
    a.ball(48, 34, 10, 6.6, STEEL, 1.1)
    a.poly([(57, 32), (63, 29), (62, 33), (57, 36)], STEEL, 1.6)
    a.ball(48, 28, 4, 1.8, GOLD, 2.2)
    a.ball(48, 26, 1.6, 1.4, GOLD, 3.2)
    return a


def ice_block(a, x0, y0, x1, y1, inside):
    """Bloco de gelo com alguma coisa presa dentro."""
    a.shadow((x0 + x1) / 2 + 1, y1 + 2, (x1 - x0) / 2 + 5, 6)
    top = [(x0 + 5, y0), (x1 - 8, y0 - 3), (x1, y0 + 6), (x1 + 1, y1 - 4), (x1 - 7, y1), (x0 + 3, y1 + 1), (x0 - 1, y1 - 7), (x0, y0 + 9)]
    a.poly(top, ICE, 1.5, True, 0.6)
    a.poly([(x0 + 5, y0), (x1 - 8, y0 - 3), (x1 - 1, y0 + 6), (x0 + 12, y0 + 10), (x0 + 1, y0 + 9)], ICE, 3.2, False, 0.3)
    inside(a)
    # véu de gelo por cima do que está preso
    for y in range(int(y0) + 10, int(y1)):
        for x in range(int(x0) + 1, int(x1)):
            if bayer(x, y) < 0.26 and a.solid(x, y):
                a.put(x, y, ICE[2])
    for (p, q) in (((x0 + 6, y0 + 13), (x0 + 3, y1 - 8)), ((x0 + 10, y0 + 12), (x0 + 9, y0 + 24)), ((x1 - 6, y0 + 12), (x1 - 5, y1 - 14))):
        a.line([p, q], 1.6, ICE[4])
    a.line([(x1 - 14, y1 - 3), (x1 - 19, y1 - 12), (x1 - 15, y1 - 17)], 1.0, ICE[4])
    a.line([(x0 + 15, y1 - 2), (x0 + 18, y1 - 8)], 1.0, ICE[4])
    snow(a, [(x0 + 3, y0 + 1), (x0 + 14, y0 - 1), (x1 - 9, y0 - 2)], 3, int(x0))


def loot_chest():
    a = Art(96, 80)

    def chest(b):
        b.box(35, 36, 61, 53, CEDAR, 2.0)
        b.box(35, 29, 61, 37, CEDAR, 2.7)
        b.rect(34, 37, 62, 38, GOLD[2])
        for x in (39, 57):
            b.rect(x, 29, x + 1, 53, GOLD[2])
        b.box(45, 35, 51, 42, GOLD, 3.0)
    ice_block(a, 26, 20, 70, 58, chest)
    drift(a, 48, 24, 59, 5)
    return a


def loot_fruit():
    a = Art(96, 80)

    def fruit(b):
        for (x, y) in ((40, 46), (55, 47), (48, 36)):
            b.ball(x, y, 7.4, 7, GOLD, 2.3)
            b.poly([(x, y - 6), (x + 6, y - 11), (x + 5, y - 5)], PINE, 2.6)
    ice_block(a, 26, 20, 70, 58, fruit)
    drift(a, 47, 24, 59, 6)
    return a


def loot_gems():
    a = Art(96, 80)
    r = ramp("0c5a54 1c9484 40d0ac a0f4d4 ffffff")

    def gems(b):
        for (x, y, k) in ((39, 44, 1.1), (56, 45, 1.0), (48, 36, 1.4)):
            b.poly([(x, y - 9 * k), (x + 6 * k, y - 1), (x, y + 8 * k), (x - 6 * k, y - 1)], r, 2.4)
            b.line([(x, y - 8 * k), (x, y + 7 * k)], 0.8, r[4])
    ice_block(a, 26, 20, 70, 58, gems)
    drift(a, 48, 24, 59, 7)
    return a


def generator(burst):
    """Gerador de frio da Equipe Rocket: tanque deitado, ventoinha, manômetro e o cano. `burst`: rasgado, com o gelo para fora."""
    a = Art(96, 80)
    a.shadow(49, 60, 44, 7)
    for x in (14, 74):
        a.box(x, 50, x + 9, 59, SLATE, 1.6)
    a.box(8, 22, 88, 51, STEEL, 2.0)
    for x in (24, 62):
        a.rect(x, 22, x, 51, STEEL[0])
        a.rect(x + 1, 22, x + 1, 51, STEEL[4])
    for x in range(11, 88, 7):
        a.put(x, 24, STEEL[4])
        a.put(x, 49, STEEL[0])
    a.box(26, 12, 42, 21, STEEL, 1.5)
    a.cyl(29, 4, 39, 12, STEEL, 1.6, 2)
    a.cyl(66, 8, 76, 21, RED, 1.8, 2)
    a.ball(43, 37, 12, 12, SLATE, 0.8)
    for k in range(5):
        t = k * math.tau / 5 + (0.5 if burst else 0)
        a.poly([(43, 37), (43 + math.cos(t) * 10, 37 + math.sin(t) * 10), (43 + math.cos(t + 0.7) * 9, 37 + math.sin(t + 0.7) * 9)], STEEL, 2.4)
    a.ball(43, 37, 3, 3, GOLD, 2.4)
    a.ball(16, 33, 5, 5, PAPER, 3.0)
    a.line([(16, 33), (19 if burst else 13, 30)], 1.2, RED[2])
    a.box(65, 28, 84, 45, SLATE, 0.8)
    rocket(a, 71, 31)
    if burst:
        for (pts, v) in (([(45, 22), (52, 3), (56, 14), (63, 0), (66, 12), (74, 6), (71, 22)], 2.6), ([(80, 40), (95, 34), (88, 44), (95, 50), (82, 50)], 2.2), ([(26, 51), (18, 60), (30, 56), (34, 63), (40, 51)], 2.4)):
            a.poly(pts, ICE, v)
        a.line([(48, 22), (53, 30), (49, 36), (55, 44)], 2.2, INK)
        a.line([(49, 22), (54, 30), (50, 36), (56, 44)], 0.9, ICE[4])
    else:
        snow(a, [(43, 21), (54, 21), (65, 21)], 3, 3)
        icicles(a, 10, 88, 52, 4, 6, 5)
    drift(a, 48, 38, 60, 8)
    return a


def crates():
    """Caixotes da Rocket com geada, um deles entreaberto e a palha para fora."""
    a = Art(96, 80)
    a.shadow(49, 60, 38, 7)

    def crate(x0, y0, x1, y1, v, r):
        a.box(x0, y0, x1, y1, CEDAR, v)
        for y in range(y0 + 7, y1, 7):
            a.rect(x0, y, x1, y, CEDAR[0])
        a.box(x0, y0, x0 + 3, y1, CEDAR, v + 0.6, False)
        a.box(x1 - 3, y0, x1, y1, CEDAR, v + 0.2, False)
        if r:
            a.box((x0 + x1) // 2 - 7, (y0 + y1) // 2 - 7, (x0 + x1) // 2 + 7, (y0 + y1) // 2 + 6, SLATE, 0.6)
            rocket(a, (x0 + x1) // 2 - 4, (y0 + y1) // 2 - 5)
    crate(16, 31, 46, 58, 1.9, True)
    crate(51, 34, 81, 59, 2.1, False)
    crate(29, 6, 58, 31, 2.2, True)
    for k in range(7):
        a.line([(54 + k * 4, 34), (52 + k * 4 + (k % 3) * 2, 28 - k % 2 * 3)], 1.4, STRAW[2 + k % 3])
    snow(a, [(28, 6), (45, 6), (59, 6)], 4, 11)
    snow(a, [(16, 31), (27, 31)], 3, 12)
    icicles(a, 59, 80, 36, 6, 4, 4)
    drift(a, 48, 34, 60, 13)
    return a


def candy():
    """Pilha de caixas de Rage Candy Bar, a lembrança da cidade, com o cartaz do Gyarados vermelho."""
    a = Art(96, 80)
    a.shadow(49, 60, 34, 7)
    a.box(19, 50, 77, 58, CEDAR, 2.0)
    for (row, y, n, x0) in ((0, 38, 4, 21), (1, 26, 3, 28), (2, 14, 2, 35)):
        for k in range(n):
            x = x0 + k * 14
            a.box(x, y, x + 12, y + 11, RED if (k + row) % 2 == 0 else GOLD, 2.0)
            c = PAPER if (k + row) % 2 == 0 else RED
            a.poly([(x + 3, y + 7), (x + 5, y + 3), (x + 9, y + 4), (x + 10, y + 8), (x + 6, y + 9)], c, 2.2, False)
            a.put(x + 8, y + 5, INK)
    a.poly([(66, 8), (88, 4), (91, 31), (69, 34)], PAPER, 2.8)
    a.line([(73, 29), (71, 21), (79, 19), (75, 12), (84, 10)], 5, RED[1])
    a.line([(73, 28), (72, 21), (80, 18), (76, 12), (84, 10)], 2.6, RED[3])
    a.poly([(84, 5), (89, 10), (84, 14), (81, 10)], RED, 2.6)
    a.line([(80, 34), (81, 58)], 3, INK)
    a.line([(80, 34), (81, 58)], 1.4, CEDAR[3])
    return a


def shelf():
    """Estante de lembranças: darumas, máscaras de Sneasel, sinos e a cauda de Slowpoke à venda."""
    a = Art(96, 80)
    a.shadow(49, 60, 38, 6)
    a.box(12, 6, 84, 58, MOG, 0.9)
    for y in (22, 39, 55):
        a.box(13, y, 83, y + 3, MOG, 3.0)
    for x in (12, 81):
        a.box(x, 5, x + 3, 58, MOG, 2.4)
    for k, x in enumerate((22, 34, 46)):
        a.ball(x, 16, 5, 5.4, RED if k % 2 == 0 else GOLD, 2.2)
        a.ball(x, 16, 3, 2.4, PAPER, 3.0, False)
        a.put(x - 1, 16, INK)
        a.put(x + 1, 16, INK)
    a.poly([(56, 10), (60, 14), (68, 14), (72, 10), (71, 20), (57, 20)], NAVY, 2.0)
    a.rect(60, 16, 61, 17, RED[3])
    a.rect(67, 16, 68, 17, RED[3])
    pink = ramp("8a3450 c86484 f0a0b0 ffc8cc fff0e8")
    for k, x in enumerate((20, 34)):
        a.line([(x, 37), (x + 2, 32), (x + 8, 30), (x + 9, 26)], 5, INK)
        a.line([(x, 37), (x + 2, 32), (x + 8, 30), (x + 9, 26)], 3, pink[2])
        a.ball(x + 9, 27, 2, 2, pink, 4, False)
    for k, x in enumerate((52, 61, 70)):
        a.poly([(x - 4, 37), (x - 3, 29), (x + 3, 29), (x + 4, 37)], GOLD, 2.2)
        a.rect(x - 1, 37, x, 38, GOLD[1])
        a.rect(x, 25, x, 28, RED[2])
    for k, x in enumerate((21, 33, 45, 57, 69)):
        a.box(x - 4, 45, x + 4, 54, (NAVY, TILE, RED, PAPER, PINE)[k], 2.0)
        a.rect(x - 4, 49, x + 4, 49, GOLD[3])
    snow(a, [(11, 5), (40, 5), (85, 5)], 2, 31)
    return a


def counter():
    """Balcão de mogno com a caixa registradora e o Meowth da sorte."""
    a = Art(96, 80)
    a.shadow(49, 60, 40, 6)
    a.box(9, 34, 87, 58, MOG, 1.7)
    for x in range(20, 86, 13):
        a.box(x - 8, 40, x + 2, 54, MOG, 1.2, False)
    a.box(7, 29, 89, 34, MOG, 3.2)
    a.box(16, 18, 37, 28, STEEL, 2.0)
    a.poly([(17, 18), (21, 9), (35, 9), (36, 18)], STEEL, 2.7)
    a.box(23, 11, 33, 15, PINE, 1.4)
    for x in range(19, 36, 4):
        a.rect(x, 22, x + 1, 23, RED[3] if x % 3 else GOLD[3])
    a.ball(66, 23, 8, 7, PAPER, 2.6)
    a.ball(66, 12, 8, 7, PAPER, 2.8)
    for s in (-1, 1):
        a.poly([(66 + s * 7, 9), (66 + s * 8, 2), (66 + s * 3, 6)], PAPER, 2.4)
        a.put(66 + s * 3, 12, INK)
    a.ball(66, 6, 2.6, 2.8, GOLD, 3.0)
    a.line([(74, 21), (79, 13)], 4.6, INK)
    a.line([(74, 21), (79, 13)], 3, PAPER[3])
    a.rect(60, 18, 72, 19, RED[2])
    a.ball(66, 21, 2, 2, GOLD, 3.0)
    return a


def noren():
    """Portal da casa de banho: a cortina índigo com o sinal da água quente."""
    a = Art(96, 80)
    a.shadow(49, 60, 42, 5)
    for x in (10, 83):
        a.box(x, 8, x + 5, 58, MOG, 2.0)
        a.box(x - 2, 53, x + 7, 59, SLATE, 2.2)
    a.box(3, 3, 95 - 3, 9, MOG, 2.8)
    for k in range(4):
        x = 17 + k * 17
        a.poly([(x, 10), (x + 15, 10), (x + 14, 38 + k % 2 * 2), (x + 8, 36), (x + 1, 39 - k % 2)], NAVY, 1.9)
    # onsen: a tina e os três fios de vapor
    a.line([(33, 27), (36, 33), (48, 35), (60, 33), (63, 27)], 2.6, PAPER[4])
    for x in (41, 48, 55):
        a.line([(x, 29), (x - 2, 25), (x + 1, 21), (x - 1, 16)], 2.0, PAPER[4])
    snow(a, [(2, 3), (30, 3), (93, 3)], 4, 41)
    icicles(a, 8, 90, 10, 42, 3, 9)
    return a


def wash():
    """Lavatório: espelhos de moldura de cedro, torneiras, tinas e bancos."""
    a = Art(96, 80)
    a.shadow(49, 60, 38, 6)
    a.box(11, 34, 85, 57, TILE, 1.6)
    for x in range(18, 85, 8):
        a.rect(x, 35, x, 57, TILE[0])
    a.rect(11, 45, 85, 45, TILE[0])
    a.box(9, 30, 87, 34, CEDAR, 3.0)
    for k, x in enumerate((13, 38, 63)):
        a.box(x, 5, x + 19, 28, CEDAR, 2.2)
        a.box(x + 3, 8, x + 16, 25, ICE, 2.0)
        a.line([(x + 5, 22), (x + 13, 11)], 1.6, ICE[4])
        a.rect(x + 8, 36, x + 11, 38, GOLD[3])
        a.rect(x + 9, 39, x + 10, 41, GOLD[2])
    a.cyl(16, 48, 28, 56, CEDAR, 2.4, 3)
    a.ball(22.5, 48, 5, 2, ICE, 3.0, False)
    a.cyl(66, 48, 78, 56, CEDAR, 2.4, 3)
    a.box(40, 50, 55, 53, CEDAR, 3.0)
    a.rect(42, 54, 44, 58, CEDAR[1])
    a.rect(51, 54, 53, 58, CEDAR[1])
    return a


def baskets():
    """Estante dos cestos de roupa: toalhas dobradas, um quimono e as sandálias embaixo."""
    a = Art(96, 80)
    a.shadow(49, 60, 34, 6)
    a.box(17, 8, 79, 58, CEDAR, 1.1)
    for y in (8, 25, 42):
        a.box(16, y, 80, y + 2, CEDAR, 3.0)
    for x in (16, 47, 78):
        a.box(x, 8, x + 2, 58, CEDAR, 2.4)
    for r, y in enumerate((13, 30)):
        for c, x in enumerate((21, 52)):
            col = [(TILE, PAPER), (RED, NAVY)][r][c]
            a.poly([(x, y + 4), (x + 23, y + 4), (x + 21, y + 11), (x + 2, y + 11)], STRAW, 1.9)
            for q in range(3, 22, 3):
                a.rect(x + q, y + 5, x + q, y + 10, STRAW[1])
            a.ball(x + 11, y + 3, 8, 3, col, 2.6)
    for x in (23, 34, 55, 66):
        a.ball(x, 54, 4, 2.4, CEDAR, 2.8)
        a.line([(x - 2, 53), (x, 52), (x + 2, 53)], 1, RED[2])
    return a


def lantern():
    """Lanterna de pedra de chapéu largo, com a neve em cima."""
    a = Art(96, 80)
    a.shadow(49, 60, 24, 6)
    for x in (31, 60):
        a.poly([(x, 58), (x + 1, 47), (x + 6, 47), (x + 7, 58)], SLATE, 2.0)
    a.box(34, 42, 63, 47, SLATE, 2.6)
    a.box(38, 27, 59, 41, SLATE, 1.8)
    for x in (41, 50):
        a.rect(x, 30, x + 6, 38, INK)
        a.rect(x + 1, 31, x + 5, 38, GOLD[2])
        a.rect(x + 2, 33, x + 4, 38, GOLD[4])
    a.poly([(22, 28), (32, 18), (48, 14), (65, 18), (75, 28), (64, 26), (33, 26)], SLATE, 2.2)
    a.ball(48, 11, 4, 4, SLATE, 2.4)
    snow(a, [(24, 26), (33, 17), (48, 13), (64, 17), (74, 26)], 4, 51)
    drift(a, 48, 20, 60, 14)
    return a


def pine():
    """Pinheiro torto com as cordas em cone que seguram os galhos contra a neve (yukitsuri)."""
    a = Art(96, 80)
    a.shadow(49, 60, 34, 7)
    pts = [(48, 57), (43, 46), (51, 36), (46, 25), (49, 14)]
    a.line(pts, 7.6, INK)
    a.line(pts, 5.4, CEDAR[1])
    a.line([(x - 1.4, y) for x, y in pts], 1.4, CEDAR[3])
    for (x0, y0, x1, y1) in ((47, 40, 22, 38), (50, 36, 77, 33), (46, 27, 28, 24)):
        a.line([(x0, y0), (x1, y1)], 4.2, INK)
        a.line([(x0, y0), (x1, y1)], 2.2, CEDAR[1])
    pads = ((22, 37, 15, 6), (76, 32, 15, 6), (30, 24, 13, 5.4), (64, 21, 14, 5.6), (48, 13, 14, 6))
    for (x, y, rx, ry) in pads:
        a.ball(x, y, rx, ry, PINE, 1.6)
        for k in range(int(rx)):
            a.put(x - rx * 0.8 + k * 1.6, y + ry * 0.5 - (k % 3), PINE[3 if k % 2 else 0])
        snow(a, [(x - rx * 0.8, y - 1), (x, y - ry * 0.7), (x + rx * 0.8, y - 1)], 3, int(x))
    for (x, y) in ((9, 36), (22, 31), (38, 20), (60, 17), (78, 27), (89, 31)):
        a.line([(48, 0), (x, y)], 1.0, STRAW[3])
    a.rect(47, 0, 49, 8, CEDAR[2])
    a.ball(48, 2, 3, 2.4, STRAW, 3.0)
    drift(a, 48, 26, 60, 15)
    return a


def dummy():
    """Boneco ninja de palha com faixa e kunais cravadas."""
    a = Art(96, 80)
    a.shadow(49, 60, 20, 6)
    a.box(46, 36, 50, 58, CEDAR, 1.8)
    a.line([(26, 27), (70, 27)], 5.6, INK)
    a.line([(26, 27), (70, 27)], 3.6, CEDAR[2])
    for s in (-1, 1):
        a.ball(48 + s * 20, 27, 4, 5.4, STRAW, 2.2)
    a.poly([(38, 22), (58, 22), (60, 44), (55, 48), (41, 48), (36, 44)], STRAW, 2.0)
    for x in range(39, 59, 3):
        a.line([(x, 24), (x + (x - 48) * 0.1, 46)], 0.8, STRAW[1])
    a.rect(36, 34, 60, 37, NAVY[2])
    a.rect(36, 34, 60, 34, NAVY[3])
    a.ball(48, 13, 10, 9.4, STRAW, 2.4)
    a.poly([(38, 8), (58, 8), (58, 13), (38, 13)], NAVY, 2.2)
    a.box(44, 8, 52, 12, STEEL, 3.0, False)
    a.poly([(57, 10), (68, 7), (66, 12), (71, 16), (58, 13)], NAVY, 2.0)
    a.rect(42, 16, 45, 17, INK)
    a.rect(51, 16, 54, 17, INK)
    for (x, y, d) in ((43, 29, 0.6), (55, 42, 0.3)):
        c, s = math.cos(d), math.sin(d)
        a.line([(x, y), (x + 9 * c, y - 9 * s)], 3.6, INK)
        a.line([(x, y), (x + 9 * c, y - 9 * s)], 1.8, STEEL[3])
        a.ball(x + 11 * c, y - 11 * s, 2.2, 2.2, STEEL, 2.2)
    snow(a, [(39, 7), (48, 4), (57, 7)], 3, 61)
    drift(a, 48, 16, 60, 16)
    return a


def target():
    """Alvo de treino: disco de tronco com anéis e três shurikens."""
    a = Art(96, 80)
    a.shadow(49, 60, 26, 6)
    for (x0, x1) in ((40, 27), (56, 70)):
        a.line([(x0, 30), (x1, 58)], 5, INK)
        a.line([(x0, 30), (x1, 58)], 3, CEDAR[2])
    a.ball(48, 28, 24, 23, CEDAR, 1.4)
    a.ball(48, 28, 20, 19, PAPER, 2.4)
    a.ball(48, 28, 14.5, 14, RED, 1.9, False)
    a.ball(48, 28, 9.5, 9, PAPER, 2.6, False)
    a.ball(48, 28, 4.6, 4.4, RED, 2.0, False)
    star4(a, 40, 21, 7, STEEL, 0.3)
    star4(a, 57, 34, 7, STEEL, 0.9)
    star4(a, 50, 13, 6, STEEL, 0.1)
    snow(a, [(28, 12), (38, 6), (48, 4), (60, 6), (68, 12)], 4, 71)
    drift(a, 48, 24, 60, 17)
    return a


def snowninja():
    """Boneco de neve vestido de ninja: faixa, cachecol e a espada de galho nas costas."""
    a = Art(96, 80)
    a.shadow(49, 60, 25, 6)
    a.line([(30, 10), (66, 44)], 4.4, INK)
    a.line([(30, 10), (66, 44)], 2.4, CEDAR[3])
    a.rect(30, 14, 37, 16, GOLD[2])
    a.ball(48, 46, 21, 15, SNOW, 2.2)
    a.ball(48, 23, 14, 13, SNOW, 2.5)
    a.poly([(34, 15), (62, 15), (63, 21), (33, 21)], NAVY, 2.1)
    a.box(43, 15, 53, 20, STEEL, 3.0)
    star4(a, 48, 17.5, 2.6, SLATE, 0.0, 1.0)
    a.poly([(61, 17), (75, 12), (73, 19), (79, 24), (62, 21)], NAVY, 1.8)
    a.rect(41, 24, 43, 26, INK)
    a.rect(53, 24, 55, 26, INK)
    a.poly([(48, 26), (57, 29), (48, 30)], RED, 2.8)
    a.poly([(33, 32), (63, 32), (62, 38), (34, 38)], RED, 2.0)
    a.poly([(57, 36), (65, 37), (67, 51), (59, 50)], RED, 1.8)
    for y in (43, 49):
        a.ball(47, y, 1.8, 1.8, SLATE, 0.6, False)
    drift(a, 48, 20, 60, 18)
    return a


def kotatsu():
    """Kotatsu: a mesa baixa com a colcha quente, o chá e as tangerinas."""
    a = Art(96, 80)
    a.shadow(49, 61, 42, 7)
    a.poly([(16, 38), (80, 38), (92, 57), (84, 61), (70, 57), (56, 62), (40, 57), (25, 62), (11, 60), (5, 56)], NAVY, 2.0)
    for (x, y) in ((20, 50), (33, 47), (47, 51), (61, 47), (76, 51)):
        a.poly([(x, y - 4), (x + 4, y), (x, y + 4), (x - 4, y)], RED, 2.4, False)
        a.put(x, y, GOLD[4])
    a.poly([(14, 33), (24, 25), (73, 25), (82, 33), (82, 38), (14, 38)], CEDAR, 1.7)
    a.poly([(15, 33), (24, 26), (72, 26), (81, 33)], CEDAR, 3.0, False)
    a.ball(36, 28, 9, 3.4, TILE, 2.0)
    for (x, y) in ((32, 25), (39, 25), (36, 21)):
        a.ball(x, y, 4, 3.6, FIRE, 2.0)
        a.put(x, y - 3, PINE[2])
    a.cyl(58, 22, 65, 28, PINE, 2.2, 2)
    a.ball(62, 22, 2.6, 1.0, TATAMI, 3, False)
    a.line([(61, 18), (63, 14), (60, 10)], 1.2, SNOW[3])
    return a


def scroll():
    """Nicho do mestre: o rolo com o mamute na montanha, o vaso com um galho e a bengala."""
    a = Art(96, 80)
    a.shadow(49, 60, 38, 6)
    a.box(12, 4, 84, 58, PAPER, 1.2)
    for x in (11, 81):
        a.box(x, 3, x + 4, 58, MOG, 2.2)
    a.box(9, 1, 87, 6, MOG, 2.9)
    a.box(11, 49, 85, 58, MOG, 1.9)
    a.box(9, 46, 87, 50, MOG, 3.2)
    a.box(28, 8, 58, 43, NAVY, 1.8)
    a.box(31, 11, 55, 40, PAPER, 3.0, False)
    a.poly([(31, 26), (39, 14), (44, 20), (49, 13), (55, 25), (55, 29), (31, 29)], SNOW, 2.0, False)
    a.ball(42, 32, 8, 5.6, FUR, 1.9, False)
    a.ball(49, 30, 4, 4, FUR, 2.4, False)
    a.line([(51, 32), (54, 35), (54, 31)], 1.6, PAPER[4])
    for x in (37, 41, 46):
        a.rect(x, 36, x + 1, 39, FUR[0])
    a.box(27, 7, 59, 9, GOLD, 2.4, False)
    a.box(27, 42, 59, 44, GOLD, 2.0, False)
    a.poly([(66, 45), (64, 36), (67, 32), (74, 32), (77, 36), (75, 45)], TILE, 2.0)
    a.line([(70, 32), (68, 22), (74, 14), (71, 8)], 1.8, CEDAR[1])
    for (x, y) in ((67, 23), (74, 15), (71, 9), (72, 20), (66, 28)):
        a.ball(x, y, 2.2, 2, RED, 3.0, False)
    a.line([(19, 56), (20, 20)], 3.4, INK)
    a.line([(19, 56), (20, 20)], 1.8, GOLD[2])
    a.ball(20, 18, 4.6, 2.6, GOLD, 2.4)
    return a


def screen():
    """Biombo de seis folhas: grous sobre o lago gelado, em ouro velho."""
    a = Art(96, 80)
    a.shadow(49, 60, 43, 5)
    for k in range(4):
        x = 6 + k * 21
        up = 3 if k % 2 else 0
        a.poly([(x, 8 + up), (x + 21, 11 - up), (x + 21, 59 - up), (x, 56 + up)], MOG, 1.6)
        a.poly([(x + 2, 12 + up * 0.8), (x + 19, 14 - up * 0.8), (x + 19, 54 - up * 0.8), (x + 2, 52 + up * 0.8)], GOLD, 2.6 if k % 2 else 2.2, False, 0.4)
    a.poly([(8, 46), (24, 41), (44, 45), (66, 40), (88, 44), (88, 53), (8, 52)], ICE, 2.2, False)
    for (x, y, s) in ((26, 27, 1), (63, 24, -1)):
        a.ball(x, y, 8, 4.4, SNOW, 2.8)
        a.poly([(x - s * 6, y - 2), (x - s * 14, y - 9), (x - s * 3, y - 5)], SNOW, 2.4)
        a.line([(x + s * 6, y - 2), (x + s * 9, y - 9), (x + s * 14, y - 11)], 1.8, SNOW[3])
        a.put(x + s * 14, y - 12, RED[2])
        a.rect(x + s * 15, y - 11, x + s * 17, y - 11, INK)
        a.line([(x, y + 4), (x + 1, y + 15)], 1, INK)
        a.line([(x + 3, y + 4), (x + 4, y + 14)], 1, INK)
    a.ball(80, 21, 5, 5, RED, 2.0, False)
    return a


def pipes():
    """Dutos da câmara fria, cobertos de geada, com a válvula vermelha."""
    a = Art(96, 80)
    a.shadow(49, 60, 40, 6)
    for (x, y0) in ((20, 12), (72, 20)):
        a.cyl(x - 5, y0, x + 5, 56, STEEL, 1.8, 2)
        a.box(x - 8, 53, x + 8, 59, SLATE, 1.7)
    for y in (16, 35):
        a.box(14, y, 82, y + 9, STEEL, 2.2)
        for x in (30, 50, 64):
            a.box(x, y - 1, x + 3, y + 10, STEEL, 2.8)
    a.ball(46, 28, 8, 8, RED, 1.8)
    a.ball(46, 28, 5, 5, SLATE, 0.6)
    a.line([(39, 28), (53, 28)], 1.8, RED[3])
    a.line([(46, 21), (46, 35)], 1.8, RED[3])
    snow(a, [(13, 16), (30, 16), (44, 16)], 3, 81)
    snow(a, [(54, 35), (70, 35), (83, 35)], 3, 82)
    icicles(a, 15, 82, 46, 83, 9, 4)
    icicles(a, 50, 82, 26, 84, 5, 5)
    drift(a, 48, 36, 60, 19)
    return a


# --- de chão ---

def hatch():
    """Alçapão aberto da loja: a luz fria que sobe e a escada."""
    a = Art(96, 80)
    a.poly([(24, 46), (72, 46), (76, 68), (20, 68)], MOG, 2.6)
    a.poly([(28, 49), (68, 49), (71, 65), (25, 65)], ramp("081020 10284c 1c4c78 3484a4 7cc4d0"), 1.0, True, -1.4, False)
    for x in (40, 55):
        a.rect(x, 50, x + 1, 65, CEDAR[2])
    for y in (54, 59, 64):
        a.rect(40, y, 56, y, CEDAR[3])
    a.poly([(24, 45), (72, 45), (70, 33), (26, 33)], MOG, 1.6)
    for x in (38, 50, 60):
        a.line([(x, 34), (x, 44)], 1, MOG[0])
    a.ball(48, 37, 2.4, 1.6, STEEL, 2.8)
    return a


def shurikens():
    a = Art(96, 80)
    for (x, y, t) in ((32, 50, 0.2), (55, 46, 0.7), (63, 62, 0.4), (42, 64, 1.0)):
        a.shadow(x + 1, y + 3, 6, 2.4, 100)
        star4(a, x, y, 6.4, STEEL, t)
    return a


def snowpile():
    a = Art(96, 80)
    a.shadow(49, 62, 26, 6, 80)
    for (x, y, rx, ry) in ((36, 58, 13, 6), (57, 59, 15, 7), (46, 53, 14, 8)):
        a.ball(x, y, rx, ry, SNOW, 2.2)
    for (x, y, rx, ry) in ((36, 58, 13, 6), (57, 59, 15, 7), (46, 53, 14, 8)):
        a.ball(x, y, rx - 1, ry - 1, SNOW, 2.3, False)
    return a


def wrappers():
    """Embalagens de doce amassadas e um pedaço mordido."""
    a = Art(96, 80)
    for (x, y, d, r) in ((34, 50, 0.3, RED), (60, 56, -0.4, GOLD), (46, 65, 0.1, RED)):
        c, s = math.cos(d), math.sin(d)
        q = lambda u, v: (x + u * c - v * s, y + u * s + v * c)
        a.shadow(x + 1, y + 4, 9, 3, 90)
        a.poly([q(-9, -4), q(-6, -2), q(6, -3), q(9, -5), q(8, 3), q(5, 3), q(-6, 3), q(-9, 5)], r, 2.3)
        a.line([q(-4, 0), q(4, 0)], 1.6, PAPER[4])
    a.poly([(68, 44), (76, 42), (77, 48), (73, 47), (71, 50), (68, 49)], CEDAR, 1.4)
    return a


def geta():
    """Pegadas de tamanco na neve e o par largado."""
    a = Art(96, 80)
    for (x, y, d) in ((30, 60, -0.5), (57, 52, -0.4)):
        c, s = math.cos(d), math.sin(d)
        q = lambda u, v: (x + u * c - v * s, y + u * s + v * c)
        a.shadow(x + 1, y + 3, 10, 4, 100)
        a.poly([q(-9, -4), q(9, -4), q(9, 4), q(-9, 4)], CEDAR, 2.8)
        a.line([q(-5, -3), q(2, 0), q(-5, 3)], 1.6, RED[2])
    return a


def cushions():
    """Almofadas zabuton em volta do fogo."""
    a = Art(96, 80)
    for (x, y, r) in ((29, 54, RED), (66, 60, NAVY)):
        a.shadow(x + 1, y + 5, 16, 5, 90)
        a.poly([(x - 14, y - 6), (x + 13, y - 7), (x + 15, y + 5), (x - 13, y + 7)], r, 2.2)
        a.ball(x, y, 2, 1.6, GOLD, 3.0, False)
        for (dx, dy) in ((-14, -6), (13, -7), (15, 5), (-13, 7)):
            a.rect(x + dx, y + dy, x + dx + 1, y + dy + 1, GOLD[3])
    return a


def bucket():
    """Balde de cedro virado, com o sabão e a toalhinha."""
    a = Art(96, 80)
    a.shadow(37, 61, 13, 4, 100)
    a.cyl(27, 50, 46, 57, CEDAR, 2.2, 4)
    a.ball(36.5, 50, 8, 2.6, ICE, 3.0, False)
    a.rect(26, 55, 47, 55, STEEL[2])
    a.shadow(64, 60, 10, 3, 90)
    a.poly([(54, 54), (72, 52), (74, 60), (56, 62)], PAPER, 3.0)
    a.line([(56, 60), (73, 58)], 1.6, TILE[1])
    return a


PIECES = [hearth, loot_chest, loot_fruit, loot_gems, lambda: generator(0), lambda: generator(1), crates, candy, shelf, counter, noren, wash, baskets, lantern, pine,
    dummy, target, snowninja, kotatsu, scroll, screen, pipes, hatch, shurikens, snowpile, wrappers, geta, cushions, bucket]


def paint_pieces():
    rows = (len(PIECES) + 3) // 4
    im = Image.new("RGBA", (384, rows * 80), (0, 0, 0, 0))
    for k, fn in enumerate(PIECES):
        im.paste(fn().im, (k % 4 * 96, k // 4 * 80))
    im.save(f"{MAPS}/mahogany.png")


# ---------------------------------------------------------------- casa: pisos 64 × 64 (y 0), faces 64 × 32 (y 64), telhado 64 × 32 (y 96)

def slabs(a, ox, r, v, seed, cover):
    """Lajes de ardósia encaixadas; `cover`: quanto da neve ficou nas juntas."""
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
            t = v + (h2(best[0][1], 3, seed) - 0.5) * 0.8 + (wrap(x, y, 5, 4, seed + 7) - 0.5) * 0.7
            if gap < 1.6 + cover * 2.4 * wrap(x, y, 9, 9, seed + 9) and wrap(x, y, 8, 8, seed + 8) < cover:
                a.tone(ox + x, y, SNOW, 1.1 + h2(x, y, 2) * 0.7 - (0.8 if gap < 0.8 else 0))
                continue
            if gap < 1.2:
                t = 0.2
            elif gap < 2.8:
                t += 0.6 if best[0][2] + best[0][3] < 0 else -0.5
            a.tone(ox + x, y, r, t)


def wrap(x, y, sx, sy, s):
    """Ruído que dá a volta em 64 px."""
    fx, fy = x / 64, y / 64
    a = noise(x / sx, y / sy, s) * (1 - fx) + noise((x - 64) / sx, y / sy, s) * fx
    b = noise(x / sx, (y - 64) / sy, s) * (1 - fx) + noise((x - 64) / sx, (y - 64) / sy, s) * fx
    return a * (1 - fy) + b * fy


def paint_house():
    """Pisos, na ordem de MahoganyArt.zone: 0 corredor de tábuas escuras, 1 pátio de ardósia, 2 loja, 3 câmara fria, 4 banho, 5 jardim, 6 tatame,
    7 gelo da poça. Faces: 0 e 1 reboco com janela acesa, 2 vitrine de cartazes, 3 aço, 4 mural de azulejo, 5 cerca de bambu, 6 shoji."""
    a = Art(512, 128)
    slabs(a, 64, SLATE, 1.55, 5, 0.40)
    for y in range(64):
        for x in range(64):
            # 0 corredor: tábuas largas deitadas, enceradas
            k = y // 16
            cut = int(h2(k, 1, 11) * 64)
            t = 1.15 + (h2(k, 1, 3) - 0.5) * 0.5 + (wrap(x, y * 2, 13, 2, 21) - 0.5) * 0.8
            t = 0.0 if y % 16 == 0 or (x - cut) % 64 == 0 else t + (0.7 if y % 16 == 1 else 0)
            a.tone(x, y, MOG, t)
            # 2 loja: tacos de mogno em espinha
            u, w = (x + y) % 64, (x - y) % 64
            q = (x // 16 + y // 16) % 2
            p, r = (x % 16, y % 16) if q else (y % 16, x % 16)
            t = 1.75 + (h2(x // 16 * 4 + r // 4, y // 16 * 4 + q, 13) - 0.5) * 0.9 + (wrap(x, y, 7, 7, 23) - 0.5) * 0.6
            a.tone(128 + x, y, MOG, 0.5 if r % 4 == 0 or p == 0 else t + (0.35 if r % 4 == 1 else 0))
            # 3 câmara fria: chapa de aço com losangos e geada
            t = 1.0 + (wrap(x, y, 11, 9, 31) - 0.5) * 0.8
            dx, dy = (x + (8 if (y // 8) % 2 else 0)) % 16 - 8, y % 8 - 4
            if abs(dx) + abs(dy) * 2 < 4 and (abs(dx) < 2 or abs(dy) < 2):
                t += 1.1 if dx + dy < 0 else 0.3
            if x % 32 == 0 or y % 32 == 0:
                t = 0.0
            elif x % 32 == 1 or y % 32 == 1:
                t = 2.4
            a.tone(192 + x, y, STEEL, t)
            # 4 banho: azulejo miúdo com a faixa de ondas
            xx, yy = x % 8, y % 8
            t = 1.9 + (h2(x // 8, y // 8, 41) - 0.5) * 0.7 + (0.5 if xx == 1 or yy == 1 else 0)
            pal = TILE
            if (x // 8 + y // 8) % 8 == 0 and (x // 8) % 2 == 0:
                pal, t = NAVY, t + 0.4
            a.tone(256 + x, y, TILE if xx == 0 or yy == 0 else pal, 0.7 if xx == 0 or yy == 0 else t)
            # 5 jardim: terra batida de treino (musgo e neve são do shader)
            a.tone(320 + x, y, EARTH, 1.7 + (wrap(x, y, 6, 5, 53) - 0.5) * 1.3 + (h2(x // 2, y // 2, 7) - 0.5) * 0.4)
            # 6 tatame: esteiras 32 × 16 com a fita escura
            row = y // 16
            xx = (x + (16 if row % 2 else 0)) % 64
            u, w = xx % 32, y % 16
            t = 1.75 + (0.45 if y % 2 else -0.2) + (wrap(x, y, 9, 7, 61) - 0.5) + (h2(xx // 32, row, 5) - 0.5) * 0.5
            a.tone(384 + x, y, TATAMI, t)
            if w in (0, 15):
                a.put(384 + x, y, MOG[1] if w == 0 else MOG[0])
            elif u == 0:
                a.put(384 + x, y, TATAMI[0])
            # 7 gelo da poça: facetas, bolhas presas
            t = 2.0 + (wrap(x, y, 12, 8, 71) - 0.5) * 1.6
            a.tone(448 + x, y, ICE, t)
    rnd = random.Random(9)
    for _ in range(7):  # riscos do gelo
        x, y, d = rnd.randrange(64), rnd.randrange(64), rnd.uniform(0, math.pi)
        for q in range(rnd.randrange(9, 22)):
            a.put(448 + int(x + math.cos(d) * q + (q // 6 % 2)) % 64, int(y + math.sin(d) * q * 0.7) % 64, ICE[4])
    # faces 64 × 32
    for z in range(7):
        ox, oy = z * 64, 64
        if z < 2:
            a.box(ox, oy, ox + 63, oy + 31, PAPER, 1.7, False)
            for x in (0, 30, 61):
                a.rect(ox + x, oy, ox + x + 2, oy + 31, MOG[2])
                a.rect(ox + x, oy, ox + x, oy + 31, MOG[3])
            for y in (0, 19):
                a.rect(ox, oy + y, ox + 63, oy + y + 2, MOG[2])
                a.rect(ox, oy + y, ox + 63, oy + y, MOG[3])
            for x in range(ox + 3, ox + 61):  # madeira embaixo
                if not ox + 30 <= x <= ox + 32:
                    a.rect(x, oy + 22, x, oy + 31, MOG[0 if x % 5 == 0 else 1])
            if z == 0:
                a.rect(ox + 38, oy + 5, ox + 56, oy + 17, GOLD[3])
                for x in range(38, 58, 4):
                    a.rect(ox + x, oy + 4, ox + x, oy + 17, MOG[1])
                a.rect(ox + 37, oy + 10, ox + 57, oy + 10, MOG[1])
            else:
                star4(a, ox + 47, oy + 11, 6, STEEL, 0.4)
        elif z == 2:
            a.box(ox, oy, ox + 63, oy + 31, MOG, 1.7, False)
            for x in range(0, 64, 8):
                a.rect(ox + x, oy, ox + x, oy + 31, MOG[0])
            a.box(ox + 5, oy + 4, ox + 24, oy + 25, PAPER, 2.8)
            a.line([(ox + 9, oy + 21), (ox + 12, oy + 14), (ox + 18, oy + 13), (ox + 17, oy + 8)], 3.4, RED[2])
            a.box(ox + 32, oy + 5, ox + 58, oy + 16, RED, 2.0)
            text(a, "DOCE", ox + 38, oy + 8, PAPER[4])
            a.box(ox + 34, oy + 20, ox + 56, oy + 28, GOLD, 2.6)
        elif z == 3:
            a.box(ox, oy, ox + 63, oy + 31, STEEL, 1.8, False)
            for x in (0, 31):
                a.rect(ox + x, oy, ox + x, oy + 31, STEEL[0])
                a.rect(ox + x + 1, oy, ox + x + 1, oy + 31, STEEL[3])
            for y in (4, 27):
                for x in range(5, 64, 9):
                    a.put(ox + x, oy + y, STEEL[4])
            rocket(a, ox + 43, oy + 10)
            a.rect(ox, oy + 7, ox + 63, oy + 8, STEEL[0])
            icicles(a, ox + 2, ox + 62, oy + 9, 5, 8, 3)
        elif z == 4:
            for y in range(32):
                for x in range(64):
                    m = 22 - max(0, 15 - abs(x - 32) * 0.7) - (noise(x / 4, 2, 7) * 2)
                    if y > 24 + math.sin(x * math.tau / 16) * 1.6:
                        c, t = NAVY, 2.2
                    elif y > m:
                        c, t = (SNOW, 2.8 if x < 32 else 1.8) if y < m + 6 + (x % 4) else (NAVY, 1.7 if x < 32 else 1.1)
                    else:
                        c, t = TILE, 2.6
                    a.tone(ox + x, oy + y, c, t - (0.9 if x % 8 == 0 or y % 8 == 0 else 0))
        elif z == 5:
            a.rect(ox, oy, ox + 63, oy + 31, STRAW[0])
            for x in range(0, 64, 5):
                a.rect(ox + x, oy, ox + x + 3, oy + 31, STRAW[2])
                a.rect(ox + x, oy, ox + x, oy + 31, STRAW[3])
                a.rect(ox + x, oy + (x * 7) % 23 + 4, ox + x + 3, oy + (x * 7) % 23 + 4, STRAW[1])
            for y in (6, 22):
                a.rect(ox, oy + y, ox + 63, oy + y + 2, STRAW[1])
                a.rect(ox, oy + y, ox + 63, oy + y, STRAW[4])
                for x in range(6, 64, 15):
                    a.line([(ox + x, oy + y - 1), (ox + x + 2, oy + y + 4)], 2, NAVY[1])
        else:
            a.box(ox, oy, ox + 63, oy + 31, PAPER, 3.1, False)
            for x in range(0, 64, 8):
                a.rect(ox + x, oy, ox + x, oy + 24, MOG[2])
            for y in range(0, 25, 8):
                a.rect(ox, oy + y, ox + 63, oy + y, MOG[2])
            for x in (0, 32):
                a.rect(ox + x, oy, ox + x + 2, oy + 31, MOG[1])
            a.rect(ox, oy + 25, ox + 63, oy + 31, MOG[1])
            a.rect(ox, oy + 25, ox + 63, oy + 25, MOG[3])
    # telhado: canais de telha escura (a neve é do shader)
    for y in range(32):
        for x in range(64):
            t = 1.4 + math.cos((x % 8 - 3) * 0.8) * 1.0 - (0.9 if (y + 2) % 11 < 1 else 0)
            a.tone(x, 96 + y, SLATE, t)
    a.im.save(f"{MAPS}/mahogany_house.png")


# ---------------------------------------------------------------- casca de gelo, fogo e golpes

def crystal(a, x, y, h, w, lean=0.0, v=2.4):
    """Cristal com o pé em (x, y): duas faces e o fio de luz."""
    tip = (x + lean * h, y - h)
    a.poly([(x - w, y), (x - w * 0.9 + lean * h * 0.55, y - h * 0.62), tip, (x + w * 0.9 + lean * h * 0.55, y - h * 0.55), (x + w, y)], ICE, v, True, 0.5)
    a.poly([(x, y), (x + lean * h * 0.5, y - h * 0.5), tip, (x + w * 0.8 + lean * h * 0.55, y - h * 0.5), (x + w * 0.8, y)], ICE, v - 1.1, False, 0.2)
    a.line([(x - w * 0.45, y - 2), (x - w * 0.35 + lean * h * 0.6, y - h * 0.62)], 1.0, ICE[4])


def paint_shell():
    """Células de 32: y 0 os cristais que sobem pelo corpo (3 tamanhos, 2 inclinações) e o sopro; y 32 sopro e as chamas do fogareiro;
    y 64 os blocos de gelo da horda (3) e as lascas; y 96 o bloco inteiro do jogador, 48 x 56, são e rachado."""
    a = Art(256, 160)

    def put(b, x, y):
        a.im.paste(b.im, (x, y))
    for k, (h, w) in enumerate(((9, 3.0), (15, 4.0), (23, 5.2))):
        for m, lean in enumerate((-0.16, 0.16)):
            b = Art(32, 32)
            crystal(b, 16, 29, h, w, lean, 2.7)
            crystal(b, 16 - 5 * (1 if lean > 0 else -1), 30, h * 0.55, w * 0.7, -lean, 2.1)
            put(b, (k * 2 + m) * 32, 0)
    for k in range(4):  # sopro: a névoa da respiração, que sobe e se desfaz
        b = Art(32, 32)
        for (x, y, r) in ((10 + k * 2, 22 - k * 2, 3 + k * 0.7), (15 + k * 2, 19 - k * 3, 3.4 + k * 0.6), (20 + k, 21 - k * 3, 2.4 + k * 0.4)):
            b.ball(x, y, r, r * 0.8, SNOW, 3.0 - k * 0.3, k < 2)
        if k > 1:
            for y in range(32):
                for x in range(32):
                    if (x + y) % 2 and k == 3:
                        b.px[x, y] = (0, 0, 0, 0)
        put(b, ((6 + k) % 8) * 32, (6 + k) // 8 * 32)
    for f in range(4):  # chama do fogareiro, pé em (16, 28)
        b = Art(32, 32)
        sway = (0, 1.2, 0, -1.2)[f]
        for (dx, h, w, v) in ((-6, 9 + f % 2 * 2, 3.4, 1.2), (6, 11 - f % 2 * 2, 3.4, 1.2), (0, 20 - f % 2 * 2, 5.4, 1.9)):
            b.poly([(16 + dx - w, 28), (16 + dx - w * 0.8, 28 - h * 0.45), (16 + dx + sway, 28 - h), (16 + dx + w * 0.7, 28 - h * 0.5), (16 + dx + w, 28)], FIRE, v, True, 0.2)
        b.poly([(13, 28), (13.4, 22), (16 + sway * 0.6, 16), (18.6, 22), (19, 28)], FIRE, 3.9, False, 0.1)
        put(b, (4 + f) * 32, 32)
    for k in range(3):  # bloco da horda: pé em (16, 29); o miolo é vazado em xadrez para ver quem está dentro
        b = Art(32, 32)
        o = (0, 1, -1)[k]
        pts = [(5, 11 + o), (10, 4), (21 + o, 3), (27, 9), (28, 24), (24, 29), (8, 30), (4, 25)]
        b.poly(pts, ICE, 2.2, True, 0.6)
        b.poly([(5, 11 + o), (10, 4), (21 + o, 3), (27, 9), (15, 13)], ICE, 3.4, False, 0.2)
        for y in range(7, 28):
            for x in range(7, 26):
                if (x + y) % 2 == 0 and b.solid(x, y):
                    b.px[x, y] = (0, 0, 0, 0)
        b.line([(8, 15), (7, 25)], 1.6, ICE[4])
        b.line([(12, 15), (11, 20)], 1.2, ICE[4])
        b.line([(22, 27), (19 + o, 21), (23, 17)], 1.1, ICE[4])
        put(b, k * 32, 64)
    for k in range(4):  # lascas
        b = Art(32, 32)
        t = k * 0.8 + 0.3
        c, s = math.cos(t), math.sin(t)
        b.poly([(16 + 9 * c, 16 + 9 * s), (16 - 4 * s, 16 + 4 * c), (16 - 6 * c, 16 - 6 * s), (16 + 3 * s, 16 - 3 * c)], ICE, 3.0)
        put(b, (3 + k) * 32, 64)
    for k in range(2):
        b = Art(48, 60)
        pts = [(5, 17), (14, 5), (31, 3), (43, 14), (45, 46), (38, 57), (10, 58), (3, 48)]
        b.poly(pts, ICE, 2.0, True, 0.7)
        b.poly([(5, 17), (14, 5), (31, 3), (43, 14), (24, 21)], ICE, 3.4, False, 0.2)
        for y in range(18, 56):
            for x in range(6, 43):
                if b.solid(x, y) and (x + y) % 2 == 0:
                    b.px[x, y] = (0, 0, 0, 0)
                elif b.solid(x, y) and (x // 2 + y) % 3 == 0:
                    b.px[x, y] = (0, 0, 0, 0)
        for (p, q) in (((9, 22), (7, 44)), ((14, 23), (13, 32)), ((39, 22), (40, 40))):
            b.line([p, q], 1.8, ICE[4])
        if k:
            for pts in ([(24, 21), (20, 30), (28, 38), (22, 50), (27, 57)], [(20, 30), (9, 35)], [(28, 38), (42, 32)], [(24, 21), (30, 10)]):
                b.line(pts, 3.0, INK)
                b.line(pts, 1.2, ICE[4])
        put(b, k * 48, 96)
    a.im.save(f"{MAPS}/mahogany_shell.png")


def turned(pts, cx, cy, t):
    c, s = math.cos(t), math.sin(t)
    return [(cx + x * c - y * s, cy + x * s + y * c) for x, y in pts]


def paint_moves():
    """Golpes, células de 48. Linha 0: estalactite, a base quebrada, beijo (2), torrão de neve (2), casco, presa caída. 1: leque girando
    (8). 2: lasca (8 rumos). 3: presas brotando (3), estalagmite brotando (3), bloco partido (2). 4: chifre (8 rumos). 5: presas do
    mamute (8 rumos)."""
    a = Art(384, 288)

    def put(b, c, r):
        a.im.paste(b.im, (c * 48, r * 48))
    b = Art(48, 48)  # estalactite, ponta em (24, 44)
    b.poly([(13, 4), (35, 4), (31, 20), (27, 32), (24, 45), (20, 32), (16, 18)], ICE, 2.2)
    b.poly([(26, 6), (34, 5), (30, 20), (25, 40)], ICE, 1.0, False)
    b.line([(18, 8), (22, 34)], 2.0, ICE[4])
    snow(b, [(12, 4), (24, 3), (36, 4)], 3, 2, False)
    put(b, 0, 0)
    b = Art(48, 48)
    for (x, h, w, l) in ((14, 13, 4, -0.5), (34, 14, 4, 0.5), (24, 18, 5, 0.05)):
        crystal(b, x, 38, h, w, l)
    drift(b, 24, 15, 40, 3)
    put(b, 1, 0)
    lips = ramp("6a0c34 b81c50 ee4878 ff94ac ffe0e4")
    for f in range(2):  # beijo
        b = Art(48, 48)
        k = 1.0 + f * 0.14
        b.poly([(24 - 17 * k, 23), (24 - 9 * k, 13), (24 - 3 * k, 12), (24, 15), (24 + 3 * k, 12), (24 + 9 * k, 13), (24 + 17 * k, 23), (24, 25)], lips, 2.2)
        b.poly([(24 - 17 * k, 23), (24, 25), (24 + 17 * k, 23), (24 + 9 * k, 34), (24, 37), (24 - 9 * k, 34)], lips, 2.7)
        b.line([(24 - 14 * k, 23.5), (24 - 5, 24.5), (24, 26), (24 + 5, 24.5), (24 + 14 * k, 23.5)], 2.2, INK)
        b.line([(17, 30), (24, 32)], 2.0, lips[4])
        b.put(15, 17, lips[4])
        put(b, 2 + f, 0)
    for f in range(2):  # torrão de neve do pelo
        b = Art(48, 48)
        b.ball(24, 24, 13, 12, SNOW, 2.3)
        b.ball(17 + f * 12, 18, 6, 5, SNOW, 3.0, False)
        for (x, y) in ((18, 31), (30, 29), (27, 15), (13, 24)):
            b.line([(x, y), (x + 5 - f * 8, y + 3)], 1.6, FUR[2])
        put(b, 4 + f, 0)
    b = Art(48, 48)  # casco
    for s in (-1, 1):
        b.poly([(24 + s * 3, 10), (24 + s * 13, 15), (24 + s * 15, 28), (24 + s * 9, 38), (24 + s * 3, 36)], FUR, 1.4)
    put(b, 6, 0)
    b = Art(48, 48)
    b.poly([(8, 36), (20, 40), (34, 34), (42, 18), (37, 16), (30, 28), (18, 32), (9, 29)], PAPER, 2.8)
    put(b, 7, 0)
    for f in range(8):  # leque japonês aberto: varetas, papel com a onda e o cabo
        t = f * math.pi / 4
        b = Art(48, 48)
        rim = [(math.cos(q) * 21, math.sin(q) * 21) for q in [math.radians(v) for v in range(-160, -19, 14)]]
        inn = [(math.cos(q) * 9, math.sin(q) * 9) for q in [math.radians(v) for v in range(-20, -161, -14)]]
        off = lambda pts: turned([(x, y + 8) for x, y in pts], 24, 24, t)
        b.poly(off(rim + inn), RED, 2.3)
        b.line(off([(math.cos(math.radians(v)) * 16, math.sin(math.radians(v)) * 16) for v in range(-156, -23, 12)]), 3.0, PAPER[4])
        for v in range(-160, -19, 28):
            b.line(off([(0, 0), (math.cos(math.radians(v)) * 20, math.sin(math.radians(v)) * 20)]), 1.4, GOLD[3])
        q = off([(0, 1)])[0]
        b.ball(q[0], q[1], 3, 3, GOLD, 2.8)
        put(b, f, 1)
        b = Art(48, 48)  # lasca de gelo
        b.poly(turned([(20, 0), (4, -7), (-14, -4), (-10, 0), (-15, 4), (3, 7)], 24, 24, t), ICE, 2.8)
        b.line(turned([(17, -1), (-9, -2)], 24, 24, t), 1.6, ICE[4])
        put(b, f, 2)
        b = Art(48, 48)  # chifre da Dewgong: cone em espiral
        b.poly(turned([(22, 0), (-10, -9), (-15, 0), (-10, 9)], 24, 24, t), PAPER, 3.0)
        for q in range(-8, 16, 6):
            w = 9 * (22 - q) / 32
            b.line(turned([(q - 2, -w), (q + 2, w)], 24, 24, t), 1.6, STRAW[2])
        put(b, f, 4)
        b = Art(48, 48)  # as duas presas do mamute
        for s in (-1, 1):
            b.poly(turned([(-18, s * 8), (-6, s * 17), (8, s * 18), (21, s * 7), (9, s * 11), (-5, s * 10), (-14, s * 3)], 24, 24, t), PAPER, 3.0)
            b.line(turned([(-10, s * 13), (6, s * 15)], 24, 24, t), 1.4, PAPER[4])
        put(b, f, 5)
    for f, k in enumerate((0.35, 0.7, 1.0)):  # presas brotando do chão
        b = Art(48, 48)
        for s in (-1, 1):
            b.poly([(24 + s * 5, 42), (24 + s * 15, 42), (24 + s * (15 + 2 * k), 42 - 18 * k), (24 + s * (7 + 3 * k), 42 - 36 * k), (24 + s * 8, 42 - 16 * k)], PAPER, 2.7)
        drift(b, 24, 16, 43, 4 + f, 3)
        put(b, f, 3)
        b = Art(48, 48)
        crystal(b, 24, 43, 38 * k, 8, 0.02, 2.6)
        crystal(b, 14, 43, 22 * k, 5, -0.24, 2.2)
        crystal(b, 34, 43, 25 * k, 5, 0.24, 2.0)
        put(b, 3 + f, 3)
    for f in range(2):
        b = Art(48, 48)
        for q in range(5):
            t = q * 1.26 + f * 0.5
            b.poly(turned([(6, 0), (0, -5), (-6, -1), (-1, 5)], 24 + math.cos(t) * (9 + 6 * f), 26 + math.sin(t) * (7 + 5 * f), t), ICE, 2.6)
        put(b, 6 + f, 3)
    os.makedirs(ARENA, exist_ok=True)
    a.im.save(f"{ARENA}/moves.png")


def paint_big():
    """Células de 64. Linha 0: bola de neve em 4 tamanhos x 2 giros. Linha 1: bloco de gelo que cai (são, rachado), avalanche (3 quadros),
    o pedaço de gelo que se abre sob o mamute (3). E o floco gigante (flake.png): 200 x 200, aviso e formado, dois giros."""
    a = Art(512, 128)
    for k, r in enumerate((10, 16, 22, 28)):
        for f in range(2):
            b = Art(64, 64)
            b.shadow(32, 36 + r * 0.72, r, r * 0.26, 110)
            b.ball(32, 34, r, r * 0.96, SNOW, 2.3)
            t = f * 1.4 + k
            for q in range(3):
                u = t + q * 2.1
                x, y = 32 + math.cos(u) * r * 0.5, 34 + math.sin(u) * r * 0.45
                b.line([(x - r * 0.24, y), (x, y + r * 0.12), (x + r * 0.24, y - r * 0.02)], 1.6, SNOW[1])
            if r > 12:  # um galho e a faixa ninja que ela engoliu pelo caminho
                b.line([(32 + r * 0.5 * math.cos(t), 34 + r * 0.5 * math.sin(t)), (32 + r * 1.06 * math.cos(t), 34 + r * 1.02 * math.sin(t))], 2.0, CEDAR[1])
            if r > 18:
                b.poly(turned([(-6, -3), (7, -2), (6, 3), (-7, 2)], 32 - r * 0.3, 34 + r * 0.3, t), NAVY, 2.4)
            a.im.paste(b.im, ((k * 2 + f) * 64, 0))
    for k in range(2):
        b = Art(64, 64)
        b.poly([(8, 20), (18, 8), (45, 5), (57, 17), (58, 46), (48, 58), (15, 59), (5, 47)], ICE, 1.9)
        b.poly([(8, 20), (18, 8), (45, 5), (57, 17), (32, 26)], ICE, 3.4, False)
        b.poly([(57, 17), (32, 26), (34, 58), (48, 58), (58, 46)], ICE, 1.2, False)
        b.line([(13, 27), (12, 45)], 2.6, ICE[4])
        b.line([(19, 30), (18, 38)], 1.6, ICE[4])
        snow(b, [(8, 18), (18, 7), (45, 4), (56, 15)], 3, 5)
        if k:
            for pts in ([(32, 26), (26, 36), (34, 45), (28, 59)], [(26, 36), (7, 40)], [(34, 45), (57, 36)]):
                b.line(pts, 3.4, INK)
                b.line(pts, 1.2, ICE[4])
        a.im.paste(b.im, (k * 64, 64))
    for f in range(3):  # avalanche: rolo de neve com a crista que se dobra para a frente (sul)
        b = Art(64, 64)
        b.shadow(32, 54, 27, 6, 110)
        rnd = random.Random(f)
        for q in range(9):
            b.ball(10 + q * 5.5, 30 + 5 * math.sin(q * 1.9 + f * 2.1), 8, 9, SNOW, 1.7 + (q % 2) * 0.5)
        for q in range(7):
            b.ball(11 + q * 7.0, 44 + 3 * math.sin(q * 2.3 + f * 2.1), 7, 7.5, SNOW, 2.5 + (q % 2) * 0.4)
        for q in range(6):
            x, y = rnd.uniform(6, 58), rnd.uniform(8, 22)
            b.ball(x, y, 2.2, 2, SNOW, 3)
        b.line([(14 + f * 5, 33), (24 + f * 5, 30)], 2.2, CEDAR[1])
        a.im.paste(b.im, ((2 + f) * 64, 64))
    for f in range(3):  # o buraco no gelo fino
        b = Art(64, 64)
        k = 0.6 + f * 0.2
        rim = [(32 + math.cos(q * math.tau / 11) * 29 * k * (1.0 if q % 2 else 0.8), 34 + math.sin(q * math.tau / 11) * 21 * k * (1.0 if q % 3 else 0.82)) for q in range(11)]
        b.poly(rim, ICE, 3.6)
        b.poly([(32 + (x - 32) * 0.84, 35 + (y - 34) * 0.82) for x, y in rim], NAVY, 1.6, True, -1.2, False)
        for q in range(4):
            t = q * 1.7 + f
            b.line([(32 + math.cos(t) * 10 * k - 4, 35 + math.sin(t) * 8 * k), (32 + math.cos(t) * 10 * k + 4, 35 + math.sin(t) * 8 * k)], 1.4, ICE[3])
        a.im.paste(b.im, ((5 + f) * 64, 64))
    os.makedirs(ARENA, exist_ok=True)
    a.im.save(f"{ARENA}/big.png")
    c = Art(800, 200)
    for s in range(4):
        warn, spin = s % 2 == 0, (s // 2) * math.pi / 6
        ox = s * 200 + 100
        for k in range(6):
            t = spin + k * math.pi / 3
            d = (math.cos(t), math.sin(t))
            n = (-d[1], d[0])
            at = lambda u, v: (ox + d[0] * u + n[0] * v, 100 + d[1] * u + n[1] * v)
            twigs = [(at(u, 0), at(u + 15, w * 17)) for u in (44, 66) for w in (-1, 1)]
            if warn:
                for u in range(18, 94, 9):
                    c.line([at(u, 0), at(u + 5, 0)], 4.4, INK)
                    c.line([at(u, 0), at(u + 5, 0)], 2.0, ICE[4])
                for (p, q) in twigs:
                    c.line([p, q], 4.0, INK)
                    c.line([p, q], 1.6, ICE[3])
            else:
                for (p, q) in twigs:
                    c.line([p, q], 8.4, INK)
                for (p, q) in twigs:
                    c.line([p, q], 5.6, ICE[2])
                    c.line([p, q], 2.0, ICE[4])
                c.poly([at(12, -5), at(82, -5), at(96, 0), at(82, 5), at(12, 5)], ICE, 2.6)
                c.line([at(14, 0), at(90, 0)], 2.0, ICE[4])
        c.poly([(ox + math.cos(spin + q * math.pi / 3 + math.pi / 6) * 17, 100 + math.sin(spin + q * math.pi / 3 + math.pi / 6) * 17) for q in range(6)], ICE, 1.6 if warn else 3.2)
        if warn:
            c.poly([(ox + math.cos(spin + q * math.pi / 3 + math.pi / 6) * 10, 100 + math.sin(spin + q * math.pi / 3 + math.pi / 6) * 10) for q in range(6)], NAVY, 1.4)
    c.im.save(f"{ARENA}/flake.png")


def paint_arena():
    """Braseiro da arena (64 x 88, pé em 32, 80): brasa pronta e apagado com gelo; o fogo é da mecânica. E a Insígnia Glacial."""
    a = Art(128, 88)
    for k in range(2):
        b = Art(64, 88)
        b.poly([(17, 80), (20, 71), (44, 71), (47, 80)], SLATE, 2.0)
        b.cyl(26, 58, 38, 71, SLATE, 1.7, 2)
        for x in (15, 45):
            b.line([(x + 2, 60), (x + (3 if x < 30 else -3), 78)], 3.6, INK)
            b.line([(x + 2, 60), (x + (3 if x < 30 else -3), 78)], 1.8, STEEL[2])
        b.poly([(9, 46), (55, 46), (50, 58), (40, 63), (24, 63), (14, 58)], RED if k == 0 else STEEL, 1.8)
        for x in range(16, 50, 8):
            b.ball(x + 0.5, 53, 1.8, 1.8, GOLD, 2.6 if k == 0 else 1.2, False)
        b.ball(32, 46, 24, 6, SLATE, 2.6)
        b.ball(32, 46, 20, 4.4, FUR, 0.6, False)
        for q in range(7):
            b.ball(16 + q * 5.3, 45 + (q % 2) * 2, 3, 2.2, FIRE if k == 0 and q % 2 else SLATE, 1.4, False)
        if k:
            icicles(b, 11, 53, 58, 6, 8, 4)
            snow(b, [(12, 44), (24, 41), (40, 41), (52, 44)], 3, 9)
        b.poly([(17, 80), (20, 74), (44, 74), (47, 80)], SLATE, 2.2, False)
        a.im.paste(b.im, (k * 64, 0))
    os.makedirs(ARENA, exist_ok=True)
    a.im.save(f"{ARENA}/post.png")
    c = Art(120, 120)  # Insígnia Glacial: o cristal de seis lados com a flor de gelo
    hexa = lambda r, o=0.0: [(60 + math.cos(q * math.pi / 3 + math.pi / 6 + o) * r, 60 + math.sin(q * math.pi / 3 + math.pi / 6 + o) * r) for q in range(6)]
    c.poly(hexa(56), NAVY, 1.6)
    c.poly(hexa(50), PAPER, 2.8)
    c.poly(hexa(43), ICE, 1.6)
    for q in range(6):
        p, r = hexa(41)[q], hexa(41)[(q + 1) % 6]
        c.poly([(60, 60), p, r], ICE, (3.4, 2.0, 1.2, 0.9, 1.8, 3.0)[(q + 2) % 6], False, 0.3)
    for q in range(6):
        t = q * math.pi / 3
        d, n = (math.cos(t), math.sin(t)), (-math.sin(t), math.cos(t))
        at = lambda u, v: (60 + d[0] * u + n[0] * v, 60 + d[1] * u + n[1] * v)
        for w, col in ((5.6, INK), (3.0, SNOW[4])):
            c.line([at(4, 0), at(31, 0)], w, col)
            for u in (15, 23):
                c.line([at(u, 0), at(u + 6, 7)], w * 0.8, col)
                c.line([at(u, 0), at(u + 6, -7)], w * 0.8, col)
    c.poly(hexa(9, math.pi / 6), RED, 2.6)
    c.im.save(f"{ARENA}/crest.png")


# ---------------------------------------------------------------- cartão

def paint_card():
    """Fundo do cartão, 480 x 270: noite de neve na vila ninja, a casa de mogno do mestre com a janela acesa e o pátio na frente."""
    a = Art(480, 270)
    sky = ramp("141a3c 28345c 4c5c88 8890ac d8bcb0")
    for y in range(270):
        for x in range(480):
            if y < 150:
                a.tone(x, y, sky, 0.4 + y / 150 * 2.8 + (noise(x / 46, y / 14, 3) - 0.5) * 1.0)
            else:
                k = (y - 150) / 120
                n = noise(x / (12 + 20 * k), y / (4 + 7 * k), 5)
                a.tone(x, y, SNOW, 0.9 + k * 1.2 + (n - 0.5) * 1.6)
    for (r, base, h, seed, v) in ((NAVY, 128, 62, 5, 2.0), (NAVY, 152, 44, 8, 1.1)):
        pts = [(-4, 170)] + [(q * 32, base - noise(q * 0.9, 1, seed) * h) for q in range(17)] + [(486, 170)]
        a.poly(pts, r, v)
        for q in range(16):
            x, y = pts[q + 1]
            a.poly([(x - 13, y + 11), (x, y), (x + 15, y + 9), (x + 5, y + 8), (x - 2, y + 15)], SNOW, 2.2, False)
    a.ball(388, 42, 21, 21, PAPER, 3.6)

    def house(x0, x1, y0, y1, lit):
        a.box(x0, y0, x1, y1, MOG, 1.5)
        for x in range(x0 + 7, x1 - 6, 19):
            a.rect(x, y0 + 7, x + 11, y1 - 9, GOLD[3] if lit(x) else NAVY[1])
            for q in (3, 7):
                a.rect(x + q, y0 + 7, x + q, y1 - 9, MOG[0])
            a.rect(x, (y0 + y1) // 2 - 2, x + 11, (y0 + y1) // 2 - 2, MOG[0])
        m = (x0 + x1) / 2
        a.poly([(x0 - 17, y0 + 4), (x0 + 13, y0 - 24), (m, y0 - 33), (x1 - 13, y0 - 24), (x1 + 17, y0 + 4)], SLATE, 1.6)
        snow(a, [(x0 - 15, y0 + 1), (x0 + 13, y0 - 25), (m, y0 - 34), (x1 - 13, y0 - 25), (x1 + 15, y0 + 1)], 7, x0)
        icicles(a, x0 - 10, x1 + 10, y0 + 5, x0, 6, 7)
    house(20, 128, 126, 174, lambda x: x % 3 == 0)
    house(352, 470, 130, 176, lambda x: x % 2 == 0)
    house(150, 330, 116, 184, lambda x: True)
    a.box(226, 138, 254, 184, NAVY, 1.9)
    a.line([(233, 156), (236, 161), (244, 161), (247, 156)], 1.8, PAPER[4])
    for x in (237, 243):
        a.line([(x, 155), (x - 1, 151), (x + 1, 147)], 1.4, PAPER[4])
    a.poly([(224, 185), (256, 185), (300, 270), (180, 270)], SLATE, 2.0)
    for y in (196, 210, 228, 250):
        k = (y - 185) / 85
        a.line([(224 - 44 * k, y), (256 + 44 * k, y)], 1.6, SLATE[0])

    def put(im, x, foot, k=1):
        im = im.resize((im.width * k, im.height * k), 0)
        a.im.alpha_composite(im, (int(x - 48 * k), int(foot - 58 * k)))
    put(lantern().im, 158, 214)
    put(lantern().im, 322, 214)
    put(pine().im, 42, 246, 2)
    put(snowninja().im, 438, 252, 2)
    for q in range(90):
        x, y = h2(q, 1) * 478, h2(q, 2) * 268
        a.rect(x, y, x + (q % 5 == 0), y + (q % 5 == 0), SNOW[4])
    os.makedirs(ARENA, exist_ok=True)
    a.im.convert("RGB").save(f"{ARENA}/card.png")


JOBS = {}
if __name__ == "__main__":
    os.makedirs(ARENA, exist_ok=True)
    os.makedirs(MAPS, exist_ok=True)
    JOBS = {k[6:]: v for k, v in list(globals().items()) if k.startswith("paint_") and callable(v)}
    for job in sys.argv[1:] or list(JOBS):
        JOBS[job]()
        print(job)
