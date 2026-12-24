#!/usr/bin/env python3
"""Arte do Ginásio de Blackthorn (plano docs/plans/2026-12-24-johto.md, J12): a Toca dos Dragões. As peças do templo do clã, os pisos e
as faces das salas, a lava, a água e a casca (folha de índices que o shader anima), os selos dos elementos, os ovos, os jatos das
estátuas, os golpes, a estátua da arena, a insígnia e o fundo do cartão. Tudo desenhado aqui, em px de arte (1 px = 2 px de mundo),
com luz de cima-esquerda e a classe Art de paint_goldenrod. Só PIL.
Uso: python3 tools/paint_blackthorn.py [pieces|house|liquid|glyphs|eggs|jets|arena|card]...; depois godot --headless --import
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
MAPS, ARENA = os.path.join(ROOT, "assets/maps"), os.path.join(ROOT, "assets/arena/blackthorn")
INK = g.INK = (28, 18, 38)

ROCK = ramp("3a3348 5c526a 847a8c aea4aa dcd0c6")  # calcário lilás do templo
CAVE = ramp("241d33 382e4a 524664 6f6480 968ca0")  # rocha bruta da toca
JADE = ramp("10383a 1c5e58 3a8e7c 78c0a0 c8eecc")
WINE = ramp("3c1028 6a1c38 a03048 cc5458 f09a84")  # forro da capa da Clair
CAPE = ramp("1c1838 2e2a5c 4a4a8c 7474b8 a8a8e0")
IVORY = ramp("6a5458 a08a7c d0bc9c f0e4c4 fffcec")
GOLD = ramp("5a3418 9a6420 dca83a f8da70 fff8c4")
SKY = ramp("16405e 2a7aa0 4cb4d8 90e0f4 e0fcff")  # o cabelo dela, os ovos
STRAW = ramp("5c4238 8c6c4a bc9860 dcc488 f4e8bc")
WOOD = ramp("33202c 553544 7e5250 aa7a5e d6ac80")
LAVA = ramp("4a0e26 94162e dc382c ff802e ffd45c fff8bc")
WATER = ramp("0a2c42 0e4a60 147482 30a8a6 8ae0d2 f2fffa")


def scales(a, pts, pal, v, step=6):
    """Polígono coberto de escamas: meias-luas em fiadas alternadas."""
    a.poly(pts, pal, v)
    m = g.mask((a.w, a.h), lambda p, k: p.polygon([(x * k, y * k) for x, y in pts], fill=255))
    y0 = min(p[1] for p in pts)
    for y in range(a.h):
        for x in range(a.w):
            if not m[x, y] or not (0 < x < a.w - 1 and m[x - 1, y] and m[x + 1, y]):
                continue
            r = int((y - y0) // (step * 0.7))
            i = (x + (r % 2) * step // 2) % step
            j = (y - y0) % (step * 0.7)
            arc = step * 0.35 * (1 - ((i - step / 2 + 0.5) / (step / 2)) ** 2)
            if abs(j - arc - 0.8) < 0.55:
                a.tone(x, y, pal, v - 1.2)
            elif abs(j - arc + 0.4) < 0.5:
                a.tone(x, y, pal, v + 0.7)


def tube(a, pts, w0, w1, pal, v=2.4, belly=None):
    """Corpo de serpente: discos que afinam, com contorno, barriga clara e escamas nas costas."""
    n = len(pts)
    seq = []
    for k in range(n - 1):
        (x0, y0), (x1, y1) = pts[k], pts[k + 1]
        m = max(1, int(math.hypot(x1 - x0, y1 - y0) * 1.2))
        for q in range(m):
            u = q / m
            seq.append((x0 + (x1 - x0) * u, y0 + (y1 - y0) * u, (k + u) / (n - 1)))
    for x, y, u in seq:
        r = (w0 + (w1 - w0) * u) / 2 + 1.1
        for yy in range(int(y - r) - 1, int(y + r) + 2):
            for xx in range(int(x - r) - 1, int(x + r) + 2):
                if (xx + .5 - x) ** 2 + (yy + .5 - y) ** 2 <= r * r:
                    a.put(xx, yy, INK)
    for i, (x, y, u) in enumerate(seq):
        r = (w0 + (w1 - w0) * u) / 2
        for yy in range(int(y - r) - 1, int(y + r) + 2):
            for xx in range(int(x - r) - 1, int(x + r) + 2):
                dx, dy = (xx + .5 - x) / r, (yy + .5 - y) / r
                if dx * dx + dy * dy <= 1:
                    t = v + 0.9 * (-dx * 0.5 - dy * 0.9)
                    if belly and dy > 0.35:
                        a.tone(xx, yy, belly, 2.6 - (1.0 if i % 5 == 0 else 0) - dx * 0.4)
                    else:
                        a.tone(xx, yy, pal, t - (0.9 if (i // 2 + int(dy * 3)) % 4 == 0 else 0))


def horn(a, x, y, dx, dy, w, pal=IVORY, v=2.8):
    n = math.hypot(dx, dy)
    nx, ny = -dy / n * w / 2, dx / n * w / 2
    a.poly([(x + nx, y + ny), (x + dx * 0.55 + nx * 0.7 + abs(dy) * 0.10, y + dy * 0.5 + ny * 0.7), (x + dx, y + dy),
        (x + dx * 0.5 - nx * 0.6, y + dy * 0.55 - ny * 0.6), (x - nx, y - ny)], pal, v)


def eye(a, x, y, w=3, flip=False):
    a.rect(x - 1, y - 1, x + w, y + 2, INK)
    a.rect(x, y, x + w - 1, y + 1, JADE[3])
    a.put(x + (w - 1 if flip else 0), y, JADE[4])
    a.put(x + (0 if flip else w - 1), y + 1, INK)


# ---------------------------------------------------------------- estátuas que cospem

def base(a, half=22, y=50):
    """Pedestal: dois degraus, com o friso de escamas."""
    a.shadow(51, 59, half + 6, 6)
    a.box(48 - half, y + 3, 47 + half, y + 8, ROCK, 1.7)
    a.box(48 - half + 3, y - 4, 47 + half - 3, y + 2, ROCK, 2.6)
    for x in range(48 - half + 5, 48 + half - 5, 5):
        a.ball(x + 1.5, y - 0.5, 1.9, 1.5, JADE, 2.4, False)


def head_front(a, cy=24, pal=ROCK, trim=JADE):
    """Cabeça de dragão de frente, com a boca aberta."""
    for s in (-1, 1):
        horn(a, 48 + s * 11, cy - 9, s * 15, -13, 7)
        horn(a, 48 + s * 15, cy - 1, s * 12, -4, 5)
        a.poly([(48 + s * 13, cy + 2), (48 + s * 24, cy + 5), (48 + s * 19, cy + 10), (48 + s * 23, cy + 15), (48 + s * 12, cy + 14)], trim, 2.3)  # barbatana
    scales(a, [(35, cy - 6), (41, cy - 13), (55, cy - 13), (61, cy - 6), (63, cy + 6), (58, cy + 18), (38, cy + 18), (33, cy + 6)], pal, 2.5, 6)
    a.poly([(45, cy - 14), (51, cy - 14), (50, cy - 2), (46, cy - 2)], trim, 2.9)  # crista
    for s in (-1, 1):
        a.line([(48 + s * 4, cy - 1), (48 + s * 12, cy - 6)], 2.6, INK)
        a.line([(48 + s * 4, cy - 2), (48 + s * 12, cy - 7)], 1.4, pal[4])
        eye(a, 48 + (4 if s > 0 else -8), cy - 1, 4, s < 0)
        a.ball(48 + s * 4, cy + 5, 2.2, 1.8, pal, 3.0)
    a.poly([(38, cy + 9), (58, cy + 9), (56, cy + 22), (40, cy + 22)], [INK] * 5, 2)  # boca
    a.poly([(41, cy + 12), (55, cy + 12), (53, cy + 21), (43, cy + 21)], [(12, 8, 20)] * 5, 2, False)
    for x in (39, 43, 50, 54):
        a.poly([(x, cy + 9), (x + 3, cy + 9), (x + 1.5, cy + 14)], IVORY, 3.4, False)
    a.poly([(38, cy + 20), (58, cy + 20), (55, cy + 25), (41, cy + 25)], pal, 2.7)
    for x in (41, 53):
        a.poly([(x, cy + 21), (x + 3, cy + 21), (x + 1.5, cy + 16)], IVORY, 3.2, False)


def statue_s():
    a = Art(96, 80)
    base(a, 23)
    for s in (-1, 1):  # patas na beira do pedestal
        a.poly([(48 + s * 16, 34), (48 + s * 23, 42), (48 + s * 20, 50), (48 + s * 9, 50), (48 + s * 9, 38)], ROCK, 2.3 - s * 0.2)
        for k in range(3):
            a.poly([(48 + s * (10 + k * 4) - 1.5, 47), (48 + s * (10 + k * 4) + 1.5, 47), (48 + s * (10 + k * 4), 52)], IVORY, 3.2)
    head_front(a, 21)
    return a


def statue_n():
    """De costas: a nuca, a crista e as asas dobradas; o jato sai para cima."""
    a = Art(96, 80)
    base(a, 23)
    for s in (-1, 1):
        a.poly([(48 + s * 8, 24), (48 + s * 25, 14), (48 + s * 28, 30), (48 + s * 22, 47), (48 + s * 8, 48)], JADE, 2.0 - s * 0.2)
        for k in range(3):
            a.line([(48 + s * 9, 26 + k * 4), (48 + s * (26 - k * 2), 20 + k * 10)], 1.3, JADE[0])
        horn(a, 48 + s * 9, 14, s * 13, -12, 6)
    scales(a, [(37, 14), (43, 7), (53, 7), (59, 14), (60, 28), (57, 48), (39, 48), (36, 28)], ROCK, 2.3, 6)
    for k in range(5):
        a.poly([(45, 14 + k * 7), (48, 7 + k * 7), (51, 14 + k * 7)], JADE, 3.0)
    return a


def head_side(a, d, cx=48, cy=22, pal=ROCK, trim=JADE):
    """Cabeça de perfil virada para o lado d (1 leste, −1 oeste)."""
    X = lambda x: cx + d * x
    v = 2.5 if d > 0 else 2.7
    horn(a, X(-6), cy - 9, -d * 17, -9, 6)
    horn(a, X(-9), cy - 3, -d * 15, -2, 5)
    a.poly([(X(-8), cy), (X(-19), cy + 5), (X(-13), cy + 9), (X(-17), cy + 15), (X(-5), cy + 13)], trim, 2.4)
    a.poly([(X(-2), cy + 5), (X(22), cy + 10), (X(24), cy + 14), (X(8), cy + 19), (X(-7), cy + 15)], pal, v - 0.4)  # queixo
    a.poly([(X(2), cy + 4), (X(21), cy + 6), (X(20), cy + 11), (X(4), cy + 11)], [(12, 8, 20)] * 5, 2, False)
    scales(a, [(X(-12), cy + 4), (X(-9), cy - 8), (X(-1), cy - 12), (X(9), cy - 8), (X(20), cy - 3), (X(26), cy), (X(25), cy + 5), (X(10), cy + 6), (X(2), cy + 8), (X(-8), cy + 14)], pal, v, 6)
    for k in (8, 13, 18, 22):
        a.poly([(X(k - 1.6), cy + 5), (X(k + 1.6), cy + 5), (X(k), cy + 10)], IVORY, 3.4, False)
    for k in (11, 17):
        a.poly([(X(k - 1.5), cy + 13), (X(k + 1.5), cy + 13), (X(k), cy + 9)], IVORY, 3.0, False)
    a.ball(X(22), cy, 2, 1.6, pal, 3.2)
    a.line([(X(0), cy - 6), (X(9), cy - 4)], 2.4, INK)
    eye(a, X(4) - (3 if d < 0 else 0), cy - 3, 4, d < 0)
    a.poly([(X(-3), cy - 11), (X(1), cy - 19), (X(6), cy - 9)], trim, 2.8)


def statue_side(d):
    a = Art(96, 80)
    base(a, 23)
    X = lambda x: 48 + d * x
    a.poly([(X(-18), 24), (X(-29), 10), (X(-27), 30), (X(-20), 47), (X(-8), 46)], JADE, 2.0)
    for k in range(3):
        a.line([(X(-16), 30 + k * 4), (X(-27 + k), 16 + k * 9)], 1.3, JADE[0])
    scales(a, [(X(-14), 26), (X(-4), 20), (X(8), 28), (X(10), 48), (X(-18), 48), (X(-20), 38)], ROCK, 2.4 if d > 0 else 2.6, 6)
    a.poly([(X(2), 34), (X(12), 36), (X(14), 48), (X(4), 48)], IVORY, 2.2)
    for k in range(3):
        a.line([(X(4), 38 + k * 4), (X(12), 38 + k * 4)], 1, IVORY[1])
    for k in range(3):
        a.poly([(X(8 + k * 4) - 1.6, 46), (X(8 + k * 4) + 1.6, 46), (X(9 + k * 4), 52)], IVORY, 3.2)
    head_side(a, d, 48, 20)
    return a


# ---------------------------------------------------------------- templo

def shrine():
    """O santuário: dois dragões trançados sustentam a pérola (o relógio da troca, animado por cima)."""
    a = Art(96, 80)
    a.shadow(51, 62, 42, 8)
    a.cyl(12, 58, 83, 63, ROCK, 1.8, 7)
    a.cyl(19, 52, 76, 56, ROCK, 2.5, 6)
    for k in range(10):
        x = 22 + k * 5.7
        a.ball(x, 55.5 + 4.6 * math.sqrt(max(0, 1 - ((x - 48) / 29) ** 2)), 2.2, 1.6, JADE, 2.6, False)
    for d, pal, belly in ((-1, CAPE, IVORY), (1, WINE, IVORY)):  # um de cada lado, corpos cruzados
        P = lambda x, y: (48 + d * x, y)
        tube(a, [P(-20, 53), P(-6, 55), P(10, 50), P(22, 42), P(25, 32), P(20, 24)], 9, 8, pal, 2.4, belly)
    for d, pal in ((-1, CAPE), (1, WINE)):
        X = lambda x: 48 + d * x
        horn(a, X(24), 16, d * 9, -12, 5)
        horn(a, X(27), 20, d * 11, -5, 4)
        a.poly([(X(28), 20), (X(26), 13), (X(18), 12), (X(9), 17), (X(8), 21), (X(16), 23), (X(24), 27)], pal, 2.7)
        a.poly([(X(9), 21), (X(18), 23), (X(22), 27), (X(14), 27)], pal, 2.0)
        eye(a, X(20) - (2 if d < 0 else 0), 16, 3, d > 0)
        a.poly([(X(24), 24), (X(33), 26), (X(28), 30), (X(31), 35), (X(23), 32)], JADE, 2.5)
    a.poly([(40, 53), (43, 36), (53, 36), (56, 53)], ROCK, 2.4)  # o pé da pérola
    a.box(41, 33, 54, 36, GOLD, 2.5)
    return a


def nest():
    """O ninho: bacia de pedra com palha e escamas. O ovo é animado por cima."""
    a = Art(96, 80)
    a.shadow(51, 58, 36, 8)
    a.ball(48, 47, 35, 14, ROCK, 1.9)
    for k in range(11):
        t = math.pi * (0.05 + 0.9 * k / 10)
        x, y = 48 + math.cos(t) * 33, 47 + math.sin(t) * 12
        horn(a, x, y, math.cos(t) * 4, -8, 5, IVORY, 2.4 + 0.5 * (x < 48))
    a.ball(48, 43, 28, 8, [STRAW[0], STRAW[0], STRAW[1], STRAW[1], STRAW[2]], 2.0)
    rnd = random.Random(3)
    for _ in range(80):
        t = rnd.random() * math.tau
        r = 0.55 + rnd.random() * 0.45
        x, y = 48 + math.cos(t) * 27 * r, 43 + math.sin(t) * 7.5 * r
        a.line([(x, y), (x + rnd.randint(-5, 5), y - rnd.randint(0, 3))], 1.1, STRAW[rnd.randint(2, 4)])
    for k in range(5):
        a.ball(26 + k * 11, 48 + (k % 2) * 2, 2.6, 2, [CAPE, WINE, JADE][k % 3], 3, True)
    return a


def pillar():
    """Coluna com a serpente enrolada."""
    a = Art(96, 80)
    a.shadow(51, 58, 23, 6)
    a.cyl(29, 52, 66, 56, ROCK, 1.9, 4)
    a.cyl(36, 6, 59, 51, ROCK, 2.1, 4)
    for x in (41, 47, 53):
        a.line([(x, 11), (x, 50)], 1, ROCK[1])
    for k, y in enumerate((44, 31, 18)):
        tube(a, [(34, y - 2), (41, y + 3), (50, y + 2), (61, y - 5)], 8, 7, JADE, 2.4, IVORY)
    a.box(31, 1, 64, 5, ROCK, 2.8)
    head_side_small(a, 58, 10)
    return a


def head_side_small(a, x, y, d=1, pal=JADE):
    a.poly([(x - d * 5, y - 4), (x + d * 3, y - 6), (x + d * 13, y - 1), (x + d * 12, y + 3), (x + d * 2, y + 5), (x - d * 5, y + 4)], pal, 2.7)
    a.line([(x + d * 3, y + 3), (x + d * 12, y + 2)], 1.2, INK)
    a.rect(min(x + d * 1, x + d * 3), y - 2, max(x + d * 1, x + d * 3), y - 1, GOLD[3])
    a.poly([(x - d * 2, y - 5), (x - d * 9, y - 10), (x + d * 1, y - 6)], IVORY, 3)


def lantern():
    """Lanterna de jade: pedra acesa por dentro, pendurada numa garra. Luz verde-clara, que não se confunde com lava."""
    a = Art(96, 80)
    a.shadow(51, 58, 14, 5)
    a.cyl(39, 53, 56, 56, ROCK, 2.1, 3)
    a.line([(48, 54), (47, 30), (50, 12), (58, 6), (66, 9)], 5.4, INK)
    a.line([(48, 54), (47, 30), (50, 12), (58, 6), (66, 9)], 3.2, IVORY[2])
    a.line([(47, 52), (46, 30), (49, 12), (57, 5)], 1.1, IVORY[4])
    a.line([(66, 9), (66, 15)], 1.4, GOLD[2])
    a.poly([(59, 18), (63, 14), (69, 14), (73, 18), (71, 31), (61, 31)], JADE, 3.2)
    a.poly([(62, 19), (70, 19), (69, 29), (63, 29)], [(200, 246, 214)] * 5, 2, False)
    for x in (64, 68):
        a.line([(x, 16), (x, 30)], 1, JADE[1])
    a.box(61, 31, 71, 33, GOLD, 2.4)
    a.line([(66, 34), (66, 40)], 2, WINE[2])
    return a


def capes():
    """Cabides com as capas do clã, roxas de forro vinho."""
    a = Art(96, 80)
    a.shadow(51, 58, 34, 6)
    for cx in (30, 66):
        a.cyl(cx - 8, 54, cx + 7, 56, WOOD, 2.2, 3)
        a.line([(cx, 12), (cx, 54)], 4, INK)
        a.line([(cx, 12), (cx, 54)], 2, WOOD[3])
        a.poly([(cx - 9, 16), (cx + 9, 16), (cx + 17, 48), (cx + 8, 53), (cx, 49), (cx - 9, 53), (cx - 17, 47)], CAPE, 2.3)
        a.poly([(cx - 2, 17), (cx + 3, 17), (cx + 7, 48), (cx, 48), (cx - 6, 50)], WINE, 2.3)
        for s in (-1, 1):
            a.poly([(cx + s * 2, 17), (cx + s * 13, 9), (cx + s * 12, 19), (cx + s * 5, 22)], CAPE, 2.9)
            a.ball(cx + s * 5, 21, 2.6, 2.6, GOLD, 3)
        for k in (-11, 11):
            a.line([(cx + k * 0.8, 24), (cx + k * 1.2, 46)], 1.2, CAPE[1])
        a.ball(cx, 10, 4, 4, WOOD, 3)
    return a


def egg(a, cx, cy, rx, ry, pal, seed=0, spots=True):
    a.ball(cx, cy, rx, ry, pal, 2.6)
    if spots:
        for k in range(5):
            t = h2(k, seed, 5) * math.tau
            r = h2(k, seed, 6) * 0.6
            x, y = cx + math.cos(t) * rx * r, cy + math.sin(t) * ry * r
            w = max(1, rx * 0.2)
            a.poly([(x, y - w * 1.3), (x + w, y), (x, y + w * 1.3), (x - w, y)], [pal[1]] * 5, 2, False)


def shelf():
    """Berçário: prateleira de pedra com ovos em almofadas."""
    a = Art(96, 80)
    a.shadow(51, 58, 38, 6)
    a.box(12, 8, 83, 57, ROCK, 1.1)
    for y in (27, 43, 55):
        a.box(12, y, 83, y + 2, ROCK, 3)
    pals = [SKY, WINE, JADE, CAPE, IVORY, GOLD]
    for r, y in enumerate((27, 43)):
        for k in range(4):
            cx = 22 + k * 17
            a.ball(cx, y - 3, 7, 3, [WINE, CAPE][(k + r) % 2], 2.4)
            egg(a, cx, y - 9, 4.6, 6, pals[(k * 2 + r) % 6], k + r * 4)
    a.poly([(12, 8), (20, 1), (76, 1), (84, 8)], JADE, 2.5)
    for x in range(18, 80, 8):
        a.ball(x, 51, 2.8, 2, JADE, 2.4)
    return a


def skull():
    """A caveira do dragão ancião, meio enterrada: chifres para trás e a fileira de dentes no chão."""
    a = Art(96, 80)
    a.shadow(51, 58, 38, 7)
    for s in (-1, 1):
        a.poly([(48 + s * 16, 26), (48 + s * 30, 17), (48 + s * 37, 3), (48 + s * 40, 20), (48 + s * 30, 34), (48 + s * 18, 38)], IVORY, 2.4 - s * 0.3)
    a.poly([(28, 32), (34, 18), (48, 13), (62, 18), (68, 32), (62, 44), (58, 55), (38, 55), (34, 44)], IVORY, 2.7)
    for s in (-1, 1):
        a.poly([(48 + s * 6, 31), (48 + s * 16, 25), (48 + s * 16, 35), (48 + s * 9, 38)], [INK] * 5, 2)
        a.poly([(48 + s * 2, 42), (48 + s * 5, 41), (48 + s * 5, 47)], [INK] * 5, 2, False)
        a.line([(48 + s * 18, 23), (48 + s * 5, 27)], 1.4, IVORY[4])
    a.line([(48, 15), (47, 24), (49, 30)], 1.2, IVORY[1])
    for k in range(6):
        x = 38 + k * 4
        a.poly([(x - 1.8, 53), (x + 1.8, 53), (x, 60)], IVORY, 3.4)
    for s in (-1, 1):
        a.ball(48 + s * 25, 56, 9, 4, CAVE, 2.4)
    return a


def banner():
    """Estandarte do clã: o dragão enrolado em jade sobre vinho."""
    a = Art(96, 80)
    a.shadow(51, 58, 20, 5)
    a.cyl(37, 53, 58, 56, ROCK, 2.1, 3)
    a.line([(48, 1), (48, 54)], 4.6, INK)
    a.line([(48, 1), (48, 54)], 2.6, WOOD[3])
    a.line([(29, 6), (67, 6)], 4, INK)
    a.line([(29, 6), (67, 6)], 2.2, GOLD[2])
    a.poly([(32, 8), (64, 8), (64, 44), (56, 39), (48, 47), (40, 39), (32, 44)], WINE, 2.2)
    a.line([(35, 10), (35, 38)], 1, GOLD[2])
    a.line([(61, 10), (61, 38)], 1, GOLD[2])
    sp = [(48 + math.cos(0.4 + k * 0.42) * (3 + k * 0.62), 24 + math.sin(0.4 + k * 0.42) * (3 + k * 0.62)) for k in range(14)]
    a.line(sp, 4.4, INK)
    a.line(sp, 2.6, JADE[3])
    x, y = sp[-1]
    a.poly([(x - 4, y + 1), (x, y - 5), (x + 4, y + 1)], JADE, 3.4)
    for x in (29, 67):
        a.ball(x, 6, 2.4, 2.4, GOLD, 3)
    return a


def table():
    """Mesa de oferendas: tigelas, frutas e incenso apagado sobre pano vinho."""
    a = Art(96, 80)
    a.shadow(51, 58, 34, 6)
    a.box(16, 34, 79, 39, WOOD, 3)
    for x in (18, 72):
        a.poly([(x, 40), (x + 7, 40), (x + 9, 57), (x + 1, 57)], WOOD, 2.2)
    a.poly([(34, 33), (62, 33), (62, 48), (48, 55), (34, 48)], WINE, 2.5)
    a.poly([(48, 38), (53, 44), (48, 50), (43, 44)], JADE, 3)
    for cx, pal in ((24, SKY), (72, SKY)):
        a.poly([(cx - 7, 27), (cx + 7, 27), (cx + 4, 33), (cx - 4, 33)], pal, 2.5)
        for k in range(4):
            a.ball(cx - 4 + k * 2.8, 25 - k % 2 * 2, 2.6, 2.6, [WINE, GOLD, JADE][k % 3], 3)
    a.cyl(43, 25, 52, 32, GOLD, 2.4, 2, [WOOD[1]] * 5)
    for x in (45, 48, 50):
        a.line([(x, 25), (x + (x - 48) * 0.6, 13)], 1, WOOD[1])
        a.put(x + (x - 48) * 0.6, 12, IVORY[4])
    return a


def fang():
    """Presas colossais fincadas no chão, a maior amarrada com corda de oração."""
    a = Art(96, 80)
    a.shadow(51, 58, 26, 7)
    a.poly([(30, 57), (27, 36), (34, 14), (45, 1), (43, 22), (52, 57)], IVORY, 2.6)
    a.line([(35, 18), (32, 36), (35, 54)], 1.6, IVORY[4])
    a.poly([(52, 58), (52, 42), (60, 27), (68, 22), (65, 40), (70, 58)], IVORY, 2.2)
    a.line([(28, 38), (47, 38)], 4.4, INK)
    a.line([(28, 38), (47, 38)], 2.6, STRAW[3])
    for x in (31, 38, 45):
        a.poly([(x - 2, 40), (x + 2, 40), (x + 1, 48), (x - 3, 47)], [IVORY[4], IVORY[4], IVORY[4], IVORY[4], IVORY[4]], 3)
    for x, y in ((26, 57), (38, 60), (54, 60), (69, 58)):
        a.ball(x, y, 5, 3, CAVE, 2.7)
    return a


def stele():
    """Laje entalhada com o voo do primeiro dragão."""
    a = Art(96, 80)
    a.shadow(51, 58, 29, 6)
    a.box(20, 52, 75, 57, ROCK, 1.8)
    a.poly([(24, 51), (24, 14), (32, 5), (48, 2), (64, 5), (72, 14), (72, 51)], ROCK, 2.5)
    a.poly([(28, 48), (28, 17), (35, 9), (48, 6), (61, 9), (68, 17), (68, 48)], ROCK, 1.7)
    for s in (-1, 1):  # asas abertas, em baixo-relevo
        a.poly([(48 + s * 2, 24), (48 + s * 10, 13), (48 + s * 18, 17), (48 + s * 17, 28), (48 + s * 11, 25), (48 + s * 6, 32)], JADE, 2.4)
    tube(a, [(48, 14), (45, 22), (51, 30), (45, 38), (50, 44)], 6, 3, JADE, 2.8)
    a.poly([(43, 14), (48, 8), (53, 14), (48, 17)], JADE, 3.2)
    a.put(46, 13, GOLD[4])
    a.put(50, 13, GOLD[4])
    a.line([(62, 40), (66, 48), (63, 52)], 1.3, INK)
    return a


def rocks():
    """Estalagmites da toca com cristais de jade."""
    a = Art(96, 80)
    a.shadow(51, 58, 34, 7)
    for x, w, h in ((28, 9, 26), (42, 12, 46), (60, 10, 34), (72, 8, 18)):
        a.poly([(x - w, 57), (x - w * 0.5, 57 - h * 0.6), (x, 57 - h), (x + w * 0.45, 57 - h * 0.5), (x + w, 57)], CAVE, 2.6)
        a.line([(x - w * 0.3, 55), (x - 1, 57 - h * 0.7)], 1.2, CAVE[4])
    for x, y in ((50, 50), (56, 53), (34, 53)):
        a.poly([(x - 3, y + 5), (x - 2, y - 6), (x + 1, y - 10), (x + 3, y - 4), (x + 3, y + 5)], JADE, 3)
    return a


def urns():
    a = Art(96, 80)
    a.shadow(51, 58, 28, 6)
    for x, y, s, pal in ((34, 56, 1.0, SKY), (56, 57, 1.25, CAPE), (72, 58, 0.7, WINE)):
        P = lambda u, v: (x + u * s, y - v * s)
        a.poly([P(-6, 0), P(-11, 12), P(-10, 22), P(-5, 28), P(5, 28), P(10, 22), P(11, 12), P(6, 0)], pal, 2.5)
        a.poly([P(-6, 28), P(6, 28), P(7, 32), P(-7, 32)], pal, 3)
        a.line([P(-9, 19), P(9, 19)], 1.4, GOLD[3])
        a.line([P(-9, 10), P(-5, 14), P(-1, 10), P(3, 14), P(8, 10)], 1.4, IVORY[4])
    return a


def throne():
    """O assento da matriarca: encosto de asas e chifres."""
    a = Art(96, 80)
    a.shadow(51, 59, 34, 6)
    for s in (-1, 1):
        a.poly([(48 + s * 10, 42), (48 + s * 14, 14), (48 + s * 33, 3), (48 + s * 30, 20), (48 + s * 34, 28), (48 + s * 24, 34), (48 + s * 26, 44)], CAPE, 2.4 - s * 0.2)
        for k in range(3):
            a.line([(48 + s * 13, 38 - k * 7), (48 + s * (28 + k), 30 - k * 9)], 1.2, CAPE[0])
    a.poly([(32, 50), (33, 12), (48, 4), (63, 12), (64, 50)], ROCK, 2.4)
    a.poly([(37, 40), (38, 16), (48, 10), (58, 16), (59, 40)], WINE, 2.3)
    a.poly([(48, 17), (53, 24), (48, 31), (43, 24)], GOLD, 2.8)
    a.box(26, 40, 69, 47, WINE, 2.8)
    a.box(24, 48, 71, 57, ROCK, 2.2)
    for s in (-1, 1):
        a.box(48 + s * 24 - 4, 32, 48 + s * 24 + 3, 47, ROCK, 2.6)
        a.ball(48 + s * 24, 32, 4.5, 3.5, JADE, 3)
    return a


# --- peças de chão: sem volume

def floor_scales():
    a = Art(96, 80)
    rnd = random.Random(12)
    for _ in range(11):
        x, y = 48 + rnd.randint(-24, 24), 54 + rnd.randint(-10, 10)
        a.shadow(x + 1, y + 2, 5, 2.4, 80)
        a.poly([(x - 4, y), (x, y - 3), (x + 4, y), (x + 1, y + 4), (x - 1, y + 4)], [JADE, CAPE, SKY][rnd.randint(0, 2)], 2.8)
    return a


def shells():
    a = Art(96, 80)
    a.shadow(50, 56, 20, 7, 70)
    a.poly([(33, 50), (37, 45), (40, 49), (44, 44), (47, 50), (45, 59), (36, 59)], SKY, 2.8)
    a.poly([(37, 50), (44, 49), (43, 54), (38, 54)], [SKY[0]] * 5, 2, False)
    for x, y, s in ((56, 58, 5), (62, 50, 4), (51, 63, 3), (28, 60, 3)):
        a.poly([(x - s, y), (x, y - s), (x + s, y - 1), (x + 1, y + s * 0.6)], SKY, 3.0)
    return a


def rug(pal, mark):
    def f():
        a = Art(96, 80)
        for x in range(8, 88):
            for y in (30, 79):
                if x % 3 == 0:
                    a.rect(x, y - 1, x, y, IVORY[2])
        a.poly([(8, 31), (87, 31), (87, 78), (8, 78)], pal, 1.8, True, 0.2)
        a.poly([(12, 35), (83, 35), (83, 74), (12, 74)], [GOLD[1]] * 5, 2, False, 0, False)
        a.poly([(14, 37), (81, 37), (81, 72), (14, 72)], pal, 1.4, False, 0.2, False)
        for k in range(12):  # fiadas de escamas nas pontas
            for s in (0, 1):
                x, y = 17 + k * 5.6, 41 if s == 0 else 68
                a.poly([(x - 2.4, y - 1.5), (x + 2.4, y - 1.5), (x, y + 2.4)], mark, 2.2, False)
        sp = [(48 + math.cos(0.3 + k * 0.45) * (2 + k * 1.0), 55 + math.sin(0.3 + k * 0.45) * (2 + k * 0.62)) for k in range(17)]
        a.line(sp, 3, mark[2])
        a.poly([(sp[-1][0] - 5, sp[-1][1] + 2), (sp[-1][0], sp[-1][1] - 5), (sp[-1][0] + 5, sp[-1][1] + 2)], mark, 3, False)
        return a
    return f


def offerings():
    a = Art(96, 80)
    a.shadow(50, 58, 16, 5, 90)
    a.ball(48, 56, 14, 5.5, WOOD, 2.6)
    a.ball(48, 54.6, 11, 3.6, [WOOD[0], WOOD[1], WOOD[1], WOOD[2], WOOD[2]], 2, False)
    for x, y, p in ((42, 52, WINE), (48, 50, GOLD), (54, 52, JADE), (47, 55, SKY)):
        a.ball(x, y, 3.6, 3.4, p, 2.8)
    return a


def bones():
    a = Art(96, 80)
    for (x0, y0), (x1, y1) in (((34, 58), (52, 48)), ((44, 62), (62, 58))):
        a.line([(x0 + 1, y0 + 2), (x1 + 1, y1 + 2)], 4, INK, 90)
        a.line([(x0, y0), (x1, y1)], 5, INK)
        a.line([(x0, y0), (x1, y1)], 3, IVORY[3])
        for x, y in ((x0, y0), (x1, y1)):
            a.ball(x, y - 1.4, 2.4, 2.2, IVORY, 3)
            a.ball(x, y + 1.6, 2.4, 2.2, IVORY, 2.6)
    return a


def claws():
    """Marcas de garra na laje."""
    a = Art(96, 80)
    for k in range(3):
        x = 38 + k * 9
        pts = [(x + 8, 42 + k), (x + 3, 51), (x - 3, 62 + k)]
        a.line([(u + 1, v + 1) for u, v in pts], 2, ROCK[4], 150)
        a.line(pts, 2.4, CAVE[0], 220)
    return a


def crack():
    a = Art(96, 80)
    rnd = random.Random(9)
    for k in range(5):
        t = math.tau * k / 5 + 0.4
        pts = [(48, 55)]
        for q in range(1, 5):
            pts.append((48 + math.cos(t + rnd.uniform(-0.4, 0.4)) * q * 7, 55 + math.sin(t + rnd.uniform(-0.4, 0.4)) * q * 4.4))
        a.line(pts, 1.8, CAVE[0], 210)
    return a


def mat():
    """Esteira trançada para meditar, com a almofada."""
    a = Art(96, 80)
    a.poly([(24, 40), (72, 40), (72, 72), (24, 72)], STRAW, 1.9, True, 0.3)
    for y in range(42, 71):
        for x in range(26, 71):
            if (x // 4 + y // 2) % 2 == 0:
                a.tone(x, y, STRAW, 1.3)
    a.shadow(50, 58, 13, 6, 90)
    a.ball(48, 56, 12, 6, WINE, 2.6)
    a.ball(48, 55, 1.6, 1.2, GOLD, 3, False)
    return a


PIECES = [shrine, statue_s, statue_n, lambda: statue_side(1), lambda: statue_side(-1), nest, pillar, lantern, capes, shelf, skull, banner,
    table, fang, stele, rocks, urns, throne,
    floor_scales, shells, rug(WINE, JADE), rug(CAPE, SKY), offerings, bones, claws, crack, mat]


def paint_pieces():
    rows = (len(PIECES) + 3) // 4
    im = Image.new("RGBA", (96 * 4, 80 * rows), (0, 0, 0, 0))
    for i, f in enumerate(PIECES):
        im.paste(f().im, (i % 4 * 96, i // 4 * 80))
    im.save(f"{MAPS}/blackthorn.png")


# ---------------------------------------------------------------- faces e pisos

def pick(r, v, x, y, d=0.55):
    return r[max(0, min(len(r) - 1, int(math.floor(v + 0.5 + (bayer(x, y) - 0.5) * d))))]


def wn(x, y, sx, sy, s, n=64):
    """Ruído que emenda em n."""
    u, v = x / n, y / n
    f = lambda ax, ay: noise(ax / sx, ay / sy, s)
    return (f(x, y) * (1 - u) + f(x - n, y) * u) * (1 - v) + (f(x, y - n) * (1 - u) + f(x - n, y - n) * u) * v


def scale_cell(x, y, w, h):
    """Escama (coluna, fiada) do ponto e a posição nela: fiadas de meias-luas que se cobrem, a de baixo por cima. Emenda em 64."""
    for r in (int(y // h) + 1, int(y // h), int(y // h) - 1):
        ox = (r % 2) * w / 2
        i = (x + ox) % w
        dx = (i - w / 2 + 0.5) / (w / 2)
        top = r * h - h
        dy = (y - top) / (2 * h)
        edge = math.sqrt(max(0, 1 - dx * dx))
        if 0 <= dy and dy <= 0.42 + 0.58 * edge and dy >= 0:
            if r == int(y // h) + 1 and y < top + h * (1 - edge * 0.0) - h * 0.0 and dy < 0:
                continue
            c = int((x + ox) // w)
            return c % max(1, int(64 // w)), r % max(1, int(64 // h)), dx, dy, 0.42 + 0.58 * edge - dy
    return 0, 0, 0, 0, 1


def floors(a):
    def cell(i, f):
        for y in range(64):
            for x in range(64):
                a.put(i * 64 + x, 48 + y, f(x, y))

    def flag(x, y):  # caminho do templo: lajes grandes em forma de escama, gastas
        c, r, dx, dy, m = scale_at(x, y, 32, 16)
        t = 2.6 + (h2(c, r, 71) - 0.5) * 0.6 + (wn(x, y, 9, 7, 72) - 0.5) * 0.8
        if m < 0.055:
            t = 0.7
        elif m < 0.12:
            t -= 0.55
        elif dy < 0.3 and m > 0.2:
            t -= 0.0
        if 0.12 <= m < 0.19:
            t += 0.55
        if h2(x, y, 73) > 0.985:
            t -= 0.8
        return pick(ROCK, t, x, y)

    def mosaic(x, y):  # santuário: escamas miúdas de jade e marfim
        c, r, dx, dy, m = scale_at(x, y, 16, 8)
        k = (c + r * 2) % 4
        pal = JADE if k != 0 else IVORY
        t = (1.5 if k != 0 else 1.7) + (h2(c, r, 74) - 0.5) * 0.7 + (0.5 if m > 0.75 else 0)
        if m < 0.12:
            return CAVE[1]
        return pick(pal, t, x, y)

    def weave(x, y):  # berçário: palha trançada
        i, j = x % 16, y % 16
        over = (x // 16 + y // 16) % 2
        q = j if over else i
        t = 1.75 + 0.4 * math.sin(q * math.pi / 2) - (0.9 if q == 0 else 0) + (h2(x, y, 75) - 0.5) * 0.5
        return pick(STRAW, t, x, y)

    def carpet(x, y):  # salão das capas: tapete vinho com escamas bordadas
        c, r, dx, dy, m = scale_at(x, y, 16, 16)
        t = 1.55 + (h2(x, y, 76) - 0.5) * 0.6
        if m < 0.07:
            t += 1.0
        return pick(WINE, t, x, y)

    def slab(x, y):  # assento do clã: pedra polida violeta, com veio
        i, j = x % 32, y % 32
        v = abs(wn(x, y, 15, 11, 77) - 0.5)
        t = 1.5 + (0.9 if v < 0.018 else 0) + (h2(x // 32, y // 32, 78) - 0.5) * 0.3
        if i == 0 or j == 0:
            t = 0.4
        elif i == 1 or j == 1:
            t += 0.8
        return pick(CAPE, t, x, y)

    def raw(x, y):  # rocha da toca, nas beiras
        n = wn(x, y, 10, 7, 79)
        t = 1.7 + (n - 0.5) * 1.9 + (wn(x, y, 3, 2.5, 80) - 0.5) * 0.7
        return pick(CAVE, t, x, y)

    def curb(x, y):  # meio-fio das bacias: uma pedra a cada 16 px
        t = 2.6 + (wn(x, y, 6, 6, 81) - 0.5) * 0.7
        return pick(ROCK, t, x, y)

    for i, f in enumerate((flag, mosaic, weave, carpet, slab, raw, curb)):
        cell(i, f)


def scale_at(x, y, w, h):
    """Escamas que emendam: fiadas de altura h, cada escama com 2h de comprimento, pontas para baixo, a fiada de cima por cima."""
    best = None
    r0 = int(y // h)
    for r in (r0 - 1, r0):  # a de cima cobre a de baixo
        ox = (r % 2) * w / 2
        i = (x + ox) % w
        dx = (i + 0.5 - w / 2) / (w / 2)
        dy = (y + 0.5 - r * h) / (2 * h)
        lim = 0.5 + 0.5 * math.sqrt(max(0, 1 - dx * dx))
        if dy <= lim:
            c = int((x + ox) // w) % (64 // w)
            return c, r % (64 // h), dx, dy, lim - dy
    return 0, 0, 0, 0.5, 0


def faces(a):
    """Faces de parede, 64 × 48 cada."""
    def plate(x0, f):
        s = Art(64, 48)
        f(s)
        s.rect(0, 0, 63, 2, IVORY[2])
        s.rect(0, 0, 63, 0, IVORY[4])
        s.rect(0, 2, 63, 2, INK)
        for k in range(8):  # friso de escamas por baixo da cornija
            s.poly([(k * 8, 3), (k * 8 + 7, 3), (k * 8 + 6, 6), (k * 8 + 3.5, 8), (k * 8 + 1, 6)], JADE, 2.3, True)
        s.rect(0, 43, 63, 47, ROCK[1])
        s.rect(0, 43, 63, 43, ROCK[3])
        s.rect(0, 42, 63, 42, INK)
        s.rect(0, 47, 63, 47, INK)
        a.im.paste(s.im, (x0 * 64, 0))

    def stone(s, v=1.7, seed=0):
        for y in range(48):
            r = y // 11
            for x in range(64):
                q = (x + (r % 2) * 12) % 64
                i, j = q % 32, y % 11
                k = h2(q // 32, r, seed + 90)
                t = v + (k - 0.5) * 0.6 + (noise(x / 6, y / 3, seed + 91) - 0.5) * 0.9 - y * 0.008
                t = 0.4 if i == 0 or j == 10 else t + 0.7 if j == 0 or i == 1 else t
                s.tone(x, y, ROCK, t)

    def relief(s):  # dragão correndo pela parede
        stone(s, 1.6, 1)
        pts = [(x, 25 + math.sin(x / 64 * math.tau) * 8) for x in range(-2, 68, 3)]
        s.line([(x, y + 2) for x, y in pts], 9, INK)
        s.line(pts, 7, JADE[1])
        s.line([(x, y - 1) for x, y in pts], 4, JADE[2])
        s.line([(x, y - 2.4) for x, y in pts], 1.2, JADE[4])
        for k in range(8):
            x = 4 + k * 8
            y = 25 + math.sin(x / 64 * math.tau) * 8
            s.poly([(x - 3, y - 4), (x + 1, y - 10), (x + 3, y - 3)], IVORY, 2.8)

    def eggs_(s):  # nichos com ovos
        stone(s, 1.8, 2)
        for k in range(2):
            x = 16 + k * 32
            s.poly([(x - 9, 39), (x - 9, 20), (x - 5, 13), (x, 11), (x + 5, 13), (x + 9, 20), (x + 9, 39)], [INK, CAVE[0], CAVE[0], CAVE[1], CAVE[1]], 2)
            s.ball(x, 37, 8, 3, STRAW, 2.4)
            egg(s, x, 29, 5, 7, [SKY, WINE][k], k)

    def drape(s):  # cortinas de capa
        stone(s, 1.5, 3)
        for y in range(9, 40):
            for x in range(64):
                w = math.sin(x / 64 * math.tau * 3)
                lim = 36 + 3 * w
                if y < lim:
                    s.tone(x, y, WINE if (x // 32) % 2 else CAPE, 1.9 + w * 0.9 - (y - 9) * 0.01)
                elif y < lim + 2:
                    s.put(x, y, GOLD[2])

    def bones_(s):  # assento: costelas de dragão na rocha
        for y in range(48):
            for x in range(64):
                s.tone(x, y, CAVE, 1.7 + (noise(x / 7, y / 5, 95) - 0.5) * 1.8 - y * 0.01)
        for k in range(4):
            x = 8 + k * 16
            s.line([(x - 5, 11), (x + 3, 17), (x + 4, 28), (x - 1, 39)], 6, INK)
            s.line([(x - 5, 11), (x + 3, 17), (x + 4, 28), (x - 1, 39)], 3.6, IVORY[2])
            s.line([(x - 5, 10), (x + 2, 16), (x + 3, 27)], 1.2, IVORY[4])

    def rough(s):
        for y in range(48):
            for x in range(64):
                n = noise((x % 64) / 8, y / 6, 96) * (1 - x / 64) + noise((x - 64) / 8, y / 6, 96) * (x / 64)
                s.tone(x, y, CAVE, 1.9 + (n - 0.5) * 2.4 - y * 0.014)
        for k in range(5):
            x = 6 + k * 13
            s.poly([(x, 8), (x + 7, 8), (x + 3, 20 + k % 3 * 5)], CAVE, 2.7)

    def head(s):  # pilastra com a cara do dragão, no meio do trecho
        stone(s, 1.9, 7)
        s.box(12, 9, 51, 40, ROCK, 1.6)
        t = Art(96, 80)
        head_front(t, 24)
        s.im.alpha_composite(t.im.crop((16, 0, 80, 48)), (0, 0), (0, 0))
        s.px = s.im.load()

    # Coluna = zona do piso; a 7 é a pilastra e a 8, a rocha bruta de fora
    for i, f in enumerate((relief, relief, eggs_, drape, bones_, rough, rough, head, rough)):
        plate(i, f)


def paint_house():
    a = Art(576, 112)
    floors(a)
    faces(a)
    a.im.save(f"{MAPS}/blackthorn_house.png")


# ---------------------------------------------------------------- lava, água e casca (folha de índices)

def paint_liquid():
    """Três quadros de 128 × 128: lava, água e casca. R = tom (0 a 7), G = fase do brilho (0 a 255). Só matéria: a cor é do shader."""
    im = Image.new("RGB", (384, 128))
    px = im.load()
    # Lava: placas largas em forma de escama, tortas, com a junta em brasa entre elas; cada placa pulsa na própria fase.
    pts = []
    rnd = random.Random(41)
    for r in range(6):
        for c in range(5):
            pts.append(((c + (r % 2) * 0.5 + rnd.uniform(-0.16, 0.16)) * 25.6, (r + rnd.uniform(-0.14, 0.14)) * 21.33, rnd.randint(0, 255)))
    for y in range(128):
        for x in range(128):
            wx = x + (wn(x, y, 9, 9, 42, 128) - 0.5) * 9
            wy = y + (wn(x, y, 9, 9, 43, 128) - 0.5) * 9
            d = []
            for qx, qy, ph in pts:
                ex = (wx - qx + 64) % 128 - 64
                ey = (wy - qy + 64) % 128 - 64
                d.append((math.hypot(ex, ey * 1.18), ph, ex, ey))
            d.sort()
            m = d[1][0] - d[0][0]
            _, ph, ex, ey = d[0]
            m += max(0, wn(x, y, 17, 15, 49, 128) - 0.52) * 26  # juntas que se fecham em trechos: a crosta não é uma colmeia
            if m < 2.0:
                tone = 7
            elif m < 4.2:
                tone = 6
            elif m < 6.4:
                tone = 5
            elif m < 8.2:
                tone = 4
            else:  # dorso da placa, com a luz em cima e uma dobra
                v = 1.6 - ey * 0.10 - ex * 0.05 + (wn(x, y, 4, 3, 44, 128) - 0.5) * 1.5
                tone = max(0, min(3, int(math.floor(v + 0.5 + (bayer(x, y) - 0.5) * 0.7))))
            px[x, y] = (tone * 32 + 8, ph, 0)
    # Água: massa lisa com cristas finas em arco, deitadas, e a malha de luz bem aberta no fundo.
    for y in range(128):
        for x in range(128):
            n = wn(x, y, 22, 10, 45, 128)
            v = 1.0 + (n - 0.5) * 2.0
            tone = max(0, min(2, int(math.floor(v + 0.5 + (bayer(x, y) - 0.5) * 0.6))))
            px[128 + x, y] = (tone * 32 + 8, int(n * 255), 0)
    for k in range(34):
        cx, cy = rnd.randint(0, 127), rnd.randint(0, 127)
        w = rnd.randint(5, 13)
        ph = rnd.randint(0, 255)
        for dx in range(-w, w + 1):
            y = cy - int(round(3.2 * (1 - (dx / w) ** 2)))
            for q, tn in ((0, 5 if abs(dx) < w * 0.6 else 4), (1, 3)):
                px[128 + (cx + dx) % 128, (y + q) % 128] = (tn * 32 + 8, ph, 0)
    # Casca: a lava que esfriou, em escamas miúdas de pedra, com fiapos de vapor saindo das juntas.
    for y in range(128):
        for x in range(128):
            c, r, dx, dy, m = scale_at(x % 64, y % 64, 16, 8)
            v = 2.2 + (h2(c, r, 46) - 0.5) * 1.3 + (wn(x, y, 7, 5, 47, 128) - 0.5) * 1.4
            if m < 0.12:
                v = 0.4
            elif m < 0.24:
                v += 1.0
            tone = max(0, min(4, int(math.floor(v + 0.5 + (bayer(x, y) - 0.5) * 0.6))))
            px[256 + x, y] = (tone * 32 + 8, int(h2(c + x // 64 * 4, r + y // 64 * 8, 48) * 255), 0)
    im.save(f"{MAPS}/blackthorn_liquid.png")


# ---------------------------------------------------------------- selos dos elementos

FLAME = ["......#.........", "......##........", ".....###........", ".....####..#....", "....#####..##...", "...######.###...", "...##.#######...", "..##...######...",
    "..##...###.##...", "..##....##..##..", "..##........##..", "...##......##...", "....########....", ".....######....."]
DROP = [".......#........", "......###.......", "......###.......", ".....#####......", "....##.####.....", "....#..####.....", "...##..#####....", "...#...#####....",
    "...##.######....", "...#########....", "....#######.....", ".....#####......", "................", "................"]


def seal(kind, on, size=24):
    """Pedra do meio-fio com o selo: triângulo com a chama, ou disco com a gota. A silhueta já separa os dois."""
    a = Art(size, size)
    c = size / 2
    if kind == 0:
        a.poly([(c, 0.5), (size - 1, size - 3), (1, size - 3)], [INK, LAVA[0], LAVA[1], LAVA[2], LAVA[3]] if on else ROCK, 2.4)
    else:
        a.ball(c, c, c - 1.5, c - 1.5, [INK, WATER[0], WATER[1], WATER[2], WATER[3]] if on else ROCK, 2.4)
    art = FLAME if kind == 0 else DROP
    for y, row in enumerate(art):
        for x, ch in enumerate(row):
            if ch == "#":
                col = (LAVA[5] if on else CAVE[0]) if kind == 0 else (WATER[5] if on else CAVE[0])
                a.put(x + size // 2 - 8, y + (size // 2 - 5 if kind == 0 else size // 2 - 6), col)
    return a


def paint_glyphs():
    """Selos 24 × 24: chama e gota, acesos e apagados; laje de pisar 40 × 28 em três estados; onda e brasa no pé (24 × 12, 3 quadros)."""
    a = Art(160, 96)
    for k in range(2):
        for on in range(2):
            a.im.paste(seal(k, on).im, (k * 24 + (1 - on) * 48, 0))
    for st in range(3):  # laje: descansando, pronta, pisada
        s = Art(40, 28)
        pal = [CAVE, JADE, GOLD][st]
        dy = 2 if st == 2 else 0
        if st < 2:
            s.poly([(1, 13), (20, 26.5), (39, 13), (39, 11), (1, 11)], CAVE, 1.0)
        s.poly([(1, 11 + dy), (8, 3 + dy), (20, 1 + dy), (32, 3 + dy), (39, 11 + dy), (30, 19 + dy), (20, 24 + dy), (10, 19 + dy)], pal, 2.4)
        s.line([(8, 11 + dy), (13, 6 + dy), (27, 6 + dy), (32, 11 + dy), (20, 19 + dy), (8, 11 + dy)], 1.2, pal[0])
        for k in (-6, 0, 6):  # três garras
            s.poly([(20 + k - 1.6, 9 + dy), (20 + k + 1.6, 9 + dy), (20 + k * 0.7, 15 + dy)], pal, 4, False)
        a.im.paste(s.im, (st * 40, 24))
    for k, pal in enumerate((LAVA, WATER)):
        for f in range(3):
            s = Art(24, 12)
            w = 7 + f * 1.8
            for q in range(60):
                t = math.tau * q / 60
                if (q // 5 + f) % 4 != 3:
                    s.put(12 + math.cos(t) * w, 5.5 + math.sin(t) * w * 0.42, pal[5] if math.sin(t) > 0 else pal[4])
                    if math.sin(t) > 0.1:
                        s.put(12 + math.cos(t) * w, 6.5 + math.sin(t) * w * 0.42, pal[3])
            if k == 0:
                for q in range(3):
                    s.poly([(6 + q * 6 - 2, 9), (6 + q * 6 + (f - 1), 2 + (q + f) % 2 * 2), (6 + q * 6 + 2, 9)], [LAVA[3], LAVA[3], LAVA[4], LAVA[4], LAVA[5]], 2.5, False)
            a.im.paste(s.im, (k * 72 + f * 24, 60))
    a.im.save(f"{MAPS}/blackthorn_glyphs.png")


# ---------------------------------------------------------------- ovos

def paint_eggs():
    """Quadros de 40 × 48: dormindo, acordado (2), com a chama, com a gota, rachando (2), aberto. Linha de baixo: o brilho da pérola."""
    a = Art(320, 88)
    for f in range(8):
        s = Art(40, 48)
        if f < 7:
            dx = [0, -1, 1, 0, 0, -2, 2][f]
            s.ball(20 + dx, 28, 13, 16.5, SKY if f else [ROCK[0], ROCK[1], SKY[1], ROCK[3], ROCK[4]], 2.7 if f else 2.2)
            for x, y, w in ((14, 21, 3), (25, 25, 4), (17, 34, 3.4), (26, 37, 2.4), (21, 15, 2.2)):
                s.poly([(x + dx, y - w), (x + dx + w, y), (x + dx, y + w), (x + dx - w, y)], CAPE if f else CAVE, 2.4, False)
            if f in (3, 4):
                pal = LAVA if f == 3 else WATER
                for q in range(46):
                    t = math.tau * q / 46
                    if q % 4 < 3:
                        s.put(20 + math.cos(t) * 15.5, 28 + math.sin(t) * 18.6, pal[4])
            if f >= 5:
                s.line([(8, 25), (13, 29), (17, 23), (22, 30), (27, 24), (32, 28)], 2, INK)
                s.line([(17, 23), (18, 15), (22, 12)], 1.4, INK)
        else:
            s.poly([(7, 29), (12, 24), (16, 29), (21, 23), (26, 29), (33, 25), (32, 38), (26, 44), (14, 44), (8, 38)], SKY, 2.6)
        a.im.paste(s.im, (f * 40, 0))
    for f in range(8):  # pérola: a metade de fogo e a de água giram
        s = Art(40, 40)
        for y in range(40):
            for x in range(40):
                dx, dy = x + 0.5 - 20, y + 0.5 - 20
                d = math.hypot(dx, dy)
                if d < 13:
                    t = math.pi / 4 * f * 0.5 * 2
                    u, v = dx * math.cos(t) + dy * math.sin(t), -dx * math.sin(t) + dy * math.cos(t)
                    s1 = v + 6.5 * math.sin(max(-13, min(13, u)) / 13 * math.pi) * 0.62
                    pal = LAVA if s1 > 0 else WATER
                    z = math.sqrt(max(0, 1 - (d / 13) ** 2))
                    s.tone(x, y, pal, 2.4 + z * 1.1 - dx * 0.05 - dy * 0.07)
                    if abs(s1) < 0.8:
                        s.put(x, y, IVORY[4])
                elif d < 14.2:
                    s.put(x, y, INK)
        s.ball(15.5, 14.5, 2.6, 2, [(255, 255, 255)] * 5, 2, False)
        a.im.paste(s.im, (f * 40, 48))
    a.im.save(f"{MAPS}/blackthorn_eggs.png")


# ---------------------------------------------------------------- jatos das estátuas

def paint_jets():
    """Jato para leste, 64 × 48 por gomo, 4 quadros, e a cabeça do jato (4 quadros). Linhas: lava, água. Os outros rumos giram o desenho."""
    im = Image.new("RGBA", (512, 96), (0, 0, 0, 0))
    for k, pal in enumerate((LAVA, WATER)):
        for f in range(4):
            s = Art(64, 48)
            for y in range(48):
                for x in range(64):
                    u = (x + f * 16) % 64
                    if k == 0:  # lava: grossa, com gomos e placas escuras
                        lim = 15 + 3 * math.sin(u / 64 * math.tau * 2) + 1.5 * math.sin(u / 64 * math.tau * 5)
                        d = abs(y - 24 - 1.5 * math.sin(u / 64 * math.tau))
                        if d < lim:
                            m = wn(u, y, 8, 5, 51)
                            t = 4.6 - d / lim * 2.6 + (m - 0.5) * 2.2
                            s.tone(x, y, pal, t)
                            if m < 0.30 and d < lim - 4:
                                s.put(x, y, pal[1])
                        elif d < lim + 1.2:
                            s.put(x, y, INK)
                    else:  # água: duas cordas que se trançam, com espuma nas beiras
                        a1 = 24 + 10 * math.sin(u / 64 * math.tau)
                        a2 = 24 - 10 * math.sin(u / 64 * math.tau)
                        d = min(abs(y - a1), abs(y - a2))
                        front = abs(y - a1) < abs(y - a2)
                        if d < 7:
                            s.tone(x, y, pal, (3.8 if front else 2.7) - d * 0.32 + (0.9 if d < 1.6 else 0))
                            if d > 5.4:
                                s.put(x, y, pal[5] if h2(u // 2, y, 52) > 0.35 else pal[4])
                        elif abs(y - 24) < 10:
                            s.tone(x, y, pal, 1.2)
                        elif d < 8.2:
                            s.put(x, y, INK)
            im.paste(s.im, (f * 64, k * 48))
            s = Art(64, 48)
            rnd = random.Random(60 + f)
            if k == 0:
                s.poly([(0, 10), (16, 6), (34, 9), (48, 20), (46, 32), (30, 40), (12, 41), (0, 38)], pal[1:], 2.6)
                s.poly([(0, 17), (20, 15), (36, 22), (30, 32), (0, 32)], pal[2:], 2.6, False)
                for q in range(6):
                    s.ball(40 + rnd.randint(0, 18), 8 + rnd.randint(0, 32), 2.4, 2.4, pal[2:], 2)
            else:
                s.poly([(0, 12), (20, 9), (38, 16), (44, 24), (38, 33), (20, 39), (0, 36)], pal[1:], 2.4)
                for q in range(15):
                    t = -1.35 + 2.7 * q / 14
                    s.ball(30 + math.cos(t) * 17, 24 + math.sin(t) * 18, 3.6, 3.6, [pal[3], pal[4], pal[5], pal[5], pal[5]], 2.6, q % 3 == 0)
                for q in range(6):
                    s.ball(48 + rnd.randint(0, 12), 6 + rnd.randint(0, 36), 1.8, 1.8, pal[3:], 2)
            im.paste(s.im, (256 + f * 64, k * 48))
    im.save(f"{MAPS}/blackthorn_jets.png")


# ---------------------------------------------------------------- arena

def turned_pts(pts, a, cx=24, cy=24):
    c, s = math.cos(a), math.sin(a)
    return [(cx + x * c - y * s, cy + x * s + y * c) for x, y in pts]


def post(d):
    """Estátua da arena num bloco de 32 px de arte (o pé da área sólida em y = 79): pedestal alto e a cabeça de perfil."""
    a = Art(64, 88)
    a.shadow(35, 80, 20, 5)
    a.box(16, 62, 47, 79, ROCK, 1.7)
    a.box(16, 47, 47, 61, ROCK, 2.7)
    a.rect(16, 61, 47, 61, ROCK[1])
    for k in range(5):
        a.ball(20.5 + k * 6, 70, 2.6, 3.4, JADE, 2.4)
    X = lambda x: 32 + d * x
    a.poly([(X(-15), 30), (X(-24), 16), (X(-23), 34), (X(-17), 52), (X(-6), 52)], JADE, 2.0)
    for k in range(3):
        a.line([(X(-13), 36 + k * 4), (X(-22 + k), 21 + k * 9)], 1.3, JADE[0])
    scales(a, [(X(-12), 32), (X(-4), 26), (X(7), 34), (X(9), 55), (X(-14), 55), (X(-15), 44)], ROCK, 2.4 if d > 0 else 2.6, 6)
    for k in range(3):
        a.poly([(X(3 + k * 4) - 1.6, 53), (X(3 + k * 4) + 1.6, 53), (X(4 + k * 4), 59)], IVORY, 3.2)
    head_side(a, d, 32, 25)
    return a


def profile(pal, trim):
    """Cabeça de dragão de perfil, para leste: o jogo gira e espelha."""
    a = Art(48, 48)
    head_side(a, 1, 21, 23, pal, trim)
    return a


def cells(out, row, items, size=48):
    for i, it in enumerate(items):
        if it is not None:
            out.im.paste(it.im, (i * size, row * size))


def jaws(gap):
    a = Art(48, 48)
    for s, v in ((-1, 2.8), (1, 2.2)):
        y = 24 + s * gap
        a.poly([(5, y), (5, y + s * 9), (13, y + s * 15), (35, y + s * 15), (43, y + s * 9), (43, y)], WATER[1:], v)
        a.line([(8, y + s * 7), (15, y + s * 11), (33, y + s * 11), (40, y + s * 7)], 1.4, WATER[4])
        for k in range(6):
            x = 8 + k * 6.4
            n = 9 if k in (0, 5) else 6
            a.poly([(x - 2.8, y), (x + 2.8, y), (x, y - s * n)], IVORY, 3.4)
    return a


def fin(f):
    a = Art(48, 48)
    a.poly([(6, 38), (12, 22), (26, 7), (37, 5), (33, 16), (36, 24), (35, 32), (41, 38)], WATER[1:], 2.4)
    for q in ((15, 34, 30, 11), (22, 35, 33, 20), (29, 36, 35, 29)):
        a.line([(q[0], q[1]), (q[2], q[3])], 1.4, WATER[1])
    a.line([(9, 34), (15, 21), (27, 9)], 1.4, WATER[5])
    for k in range(8):
        a.ball(3 + k * 6 + f * 2, 39 + (k + f) % 2 * 2, 4, 3, [WATER[3], WATER[4], WATER[5], WATER[5], WATER[5]], 2.6, k % 3 == 0)
    return a


def fire_pillar(f):
    a = Art(48, 48)
    w = [0, 2, -2][f]
    a.poly([(10, 44), (7, 30), (13, 33), (12 + w, 17), (19, 24), (24 + w, 2), (28, 20), (35 - w, 13), (34, 31), (41, 27), (37, 44)], LAVA[1:], 1.8)
    a.poly([(15, 43), (14, 34), (20, 36), (23 + w, 15), (28, 33), (33, 30), (32, 43)], LAVA[2:], 2.4, False)
    a.poly([(20, 43), (20, 37), (24 + w * 0.5, 26), (28, 37), (28, 43)], [LAVA[5]] * 5, 2, False)
    a.ball(24, 43, 15, 3, LAVA[1:], 1.4)
    return a


def cyclone(f):
    a = Art(48, 48)
    a.shadow(25, 45, 10, 3)
    for k in range(7):
        y = 43 - k * 6
        w = 5 + k * 2.6
        x = 24 + math.sin(k * 1.1 + f * math.tau / 3) * 2.4
        a.ball(x, y, w, 3.6, [CAPE[1], CAPE[3], SKY[3], SKY[4], (255, 255, 255)], 2.0 + (k % 2) * 0.7)
        for q in range(3):
            t = math.tau * (q + f / 3) / 3 + k * 0.7
            if math.sin(t) > -0.2:
                a.line([(x + math.cos(t) * w * 0.8, y + math.sin(t) * 2.4), (x + math.cos(t + 0.7) * w * 0.8, y + math.sin(t + 0.7) * 2.4)], 1.2, (255, 255, 255))
    return a


def bead(pal, belly):
    a = Art(48, 48)
    a.ball(24, 24, 14, 12, pal, 2.6)
    a.ball(24, 30, 10, 5, belly, 2.6, False)
    for x in (17, 24, 31):
        a.poly([(x - 2.5, 16), (x + 2.5, 16), (x, 20)], [pal[1]] * 5, 2, False)
    return a


def pearl_(f):
    a = Art(48, 48)
    a.ball(24, 24, 12, 12, SKY, 2.7)
    t = f * math.tau / 6
    pts = [(24 + math.cos(t + k * 0.5) * (2 + k * 1.1), 24 + math.sin(t + k * 0.5) * (2 + k * 1.1)) for k in range(7)]
    a.line(pts, 2.2, CAPE[2])
    a.ball(19, 18, 3, 2.4, [(255, 255, 255)] * 5, 2, False)
    return a


def meteor():
    a = Art(48, 48)
    for q, (x, w) in enumerate(((-13, 5), (0, 8), (12, 5))):
        a.poly([(24 + x - w, 26), (24 + x - 1, 0 + abs(q - 1) * 7), (24 + x + w, 26)], [CAPE[1], CAPE[2], WINE[3], GOLD[3], GOLD[4]], 2.4)
    a.ball(24, 32, 13, 12, CAPE, 2.4)
    for x, y in ((17, 28), (25, 26), (32, 30), (20, 36), (29, 37)):
        a.poly([(x - 3.5, y - 2), (x + 3.5, y - 2), (x, y + 3)], [CAPE[4]] * 5, 2, True)
    return a


def crater(pal):
    a = Art(48, 48)
    for k in range(9):
        t = math.tau * k / 9 + 0.2
        a.line([(24, 26), (24 + math.cos(t) * 11, 26 + math.sin(t) * 7), (24 + math.cos(t + 0.2) * (17 + k % 3 * 3), 26 + math.sin(t + 0.2) * (11 + k % 2 * 3))], 1.8, INK, 220)
    a.ball(24, 26, 7, 4, [INK] * 5, 2, False)
    for k in range(5):
        t = math.tau * k / 5
        x, y = 24 + math.cos(t) * 13, 26 + math.sin(t) * 9
        a.poly([(x - 3, y), (x, y - 3), (x + 3, y), (x, y + 2)], pal, 2.8)
    return a


def blade(t, pal):
    """Escama de dragão: escudo largo com a ponta para a frente e três nervuras."""
    a = Art(48, 48)
    a.poly(turned_pts([(-11, -8), (-8, 0), (-11, 8), (-2, 12), (8, 8), (16, 0), (8, -8), (-2, -12)], t), pal, 2.4)
    for y in (-6, 0, 6):
        a.line(turned_pts([(-7, y), (11 - abs(y), y * 0.4)], t), 1.4, pal[0])
    a.line(turned_pts([(-2, -10), (7, -7), (14, 0), (7, 7), (-2, 10)], t), 1.6, IVORY[4])
    return a


def spout_(pal, f):
    """Gêiser: a coluna que sobe do chão."""
    a = Art(48, 48)
    a.poly([(17, 44), (15, 26), (9, 14 + f * 3), (15, 11), (18, 3 + f * 2), (24, 9), (31, 2 + f * 3), (33, 12), (40, 15 - f * 2), (33, 26), (31, 44)], pal, 2.5)
    a.line([(21, 42), (20, 20)], 2, pal[4])
    a.line([(28, 42), (29, 24)], 1.4, pal[1])
    a.ball(24, 43, 14, 4, [pal[1], pal[2], pal[4], pal[4], pal[4]], 2.6)
    return a


def paint_arena():
    a = Art(128, 88)
    a.im.paste(post(1).im, (0, 0))
    a.im.paste(post(-1).im, (64, 0))
    a.im.save(f"{ARENA}/post.png")
    out = Art(384, 288)
    rage = [CAPE[0], CAPE[1], CAPE[2], CAPE[3], SKY[3]]
    red = [LAVA[0], LAVA[1], LAVA[2], LAVA[3], LAVA[4]]
    sea = [WATER[0], WATER[1], WATER[2], WATER[3], WATER[4]]
    cells(out, 0, [jaws(9), jaws(4), jaws(0), crater(SKY), fin(0), fin(1), crater(CAPE), crater(IVORY)])
    cells(out, 1, [profile(rage, WINE), profile(SKY, CAPE), profile(red, GOLD), profile(sea, SKY)])
    cells(out, 2, [fire_pillar(0), fire_pillar(1), fire_pillar(2), crater([LAVA[1], LAVA[2], LAVA[3], LAVA[4], LAVA[5]]), cyclone(0), cyclone(1), cyclone(2), None])
    cells(out, 3, [bead(SKY, IVORY), bead(red, IVORY), bead(sea, IVORY), pearl_(0), pearl_(1), pearl_(2), meteor(), None])
    cells(out, 4, [blade(k * math.pi / 4, CAPE) for k in range(8)])
    cells(out, 5, [None, None, spout_(red, 0), spout_(red, 1), spout_(sea, 0), spout_(sea, 1), None, None])
    out.im.save(f"{ARENA}/moves.png")
    # Insígnia Ascensão: asas abertas, chifre e a gema no meio.
    a = Art(150, 96)
    c = 75
    for s in (-1, 1):
        a.poly([(c + s * 8, 46), (c + s * 24, 18), (c + s * 66, 6), (c + s * 58, 26), (c + s * 64, 40), (c + s * 46, 44), (c + s * 48, 60), (c + s * 30, 56), (c + s * 16, 72)], CAPE, 2.5 - s * 0.2)
        for k in range(3):
            a.line([(c + s * 14, 48 + k * 5), (c + s * (56 - k * 10), 22 + k * 14)], 1.6, CAPE[1])
        horn(a, c + s * 7, 22, s * 10, -17, 8, IVORY, 3)
    a.poly([(c, 14), (c + 13, 30), (c + 10, 58), (c, 88), (c - 10, 58), (c - 13, 30)], JADE, 2.6)
    a.poly([(c, 28), (c + 7, 40), (c, 58), (c - 7, 40)], WINE, 3)
    a.line([(c - 3, 36), (c, 32)], 1.6, WINE[4])
    a.im.save(f"{ARENA}/crest.png")


def paint_card():
    """Fundo do cartão: a toca por dentro, metade lava e metade água, com os dois dragões do santuário no alto da escada."""
    W, H = 320, 180
    a = Art(W, H)
    for y in range(H):
        for x in range(W):
            n = noise(x / 26, y / 18, 201) * 0.6 + noise(x / 8, y / 6, 202) * 0.4
            glow = max(0, 1 - math.hypot((x - 160) / 150, (y - 78) / 80))
            a.tone(x, y, CAVE, 0.2 + n * 1.3 + glow * 1.7)
    rnd = random.Random(8)
    for k in range(20):  # estalactites
        x = k * 17 + rnd.randint(-5, 5)
        n = rnd.randint(14, 44) - int(20 * max(0, 1 - abs(x - 160) / 90))
        a.poly([(x - 8, -2), (x + 9, -2), (x + 1, max(4, n))], CAVE, 1.5)
    for y in range(112, H):  # as duas bacias
        for x in range(W):
            d = abs(x - 160) - (26 + (y - 112) * 0.55)
            if d < 0:
                continue
            u = (x - 160) / (1 + (y - 100) * 0.02)
            if x < 160:
                m = abs(noise(u / 9, (y * 2) / 9, 203) - 0.5)
                t = 5.4 if m < 0.035 else 4.2 if m < 0.08 else 1.2 + noise(u / 5, y / 3, 204) * 1.2
                a.tone(x, y, LAVA, t)
            else:
                m = noise(u / 14, y / 2.2, 205)
                a.tone(x, y, WATER, 4.6 if m > 0.72 else 1.4 + m * 1.6)
            if d < 3:
                a.put(x, y, INK if d < 1 else ROCK[4])
    for k in range(9):  # a escadaria
        y = 108 + k * 8
        w = int(24 + (y - 112) * 0.55)
        a.box(160 - w, y, 160 + w, y + 8, ROCK, 2.9 - (k % 2) * 0.5)
    s = Art(96, 80)
    s.im = shrine().im
    big = s.im.resize((192, 160), Image.NEAREST)
    a.im.alpha_composite(big, (64, -12))
    e = Image.open(f"{MAPS}/blackthorn_eggs.png").crop((0, 48, 40, 88)).resize((80, 80), Image.NEAREST)
    a.im.alpha_composite(e, (120, 4))
    for q, im in ((-14, statue_side(1).im), (238, statue_side(-1).im)):
        a.im.alpha_composite(im, (max(0, q), 58), (max(0, -q), 0))
    a.im.convert("RGB").save(f"{ARENA}/card.png")


JOBS = {"pieces": paint_pieces, "house": paint_house, "liquid": paint_liquid, "glyphs": paint_glyphs, "eggs": paint_eggs, "jets": paint_jets,
        "arena": paint_arena, "card": paint_card}

if __name__ == "__main__":
    os.makedirs(ARENA, exist_ok=True)
    for name in sys.argv[1:] or JOBS:
        JOBS[name]()
        print("ok", name)
