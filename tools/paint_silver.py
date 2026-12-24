#!/usr/bin/env python3
"""Arte do Monte Prateado (plano docs/plans/2026-12-24-johto.md, J15): as peças dos quatro trechos e dos acampamentos, os chãos cobertos
e a rocha de baixo, as faces, os golpes da equipe do Red, o Red no cume e o fundo da entrada. Tudo desenhado aqui, em px de arte
(1 px = 2 px de mundo), com luz de cima-esquerda e a classe Art de paint_goldenrod. Só PIL.
Uso: python3 tools/paint_silver.py [house|pieces|moves|red|sheet]...; depois godot --headless --import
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
MAPS, ARENA = os.path.join(ROOT, "assets/maps"), os.path.join(ROOT, "assets/arena/silver")
INK = g.INK = (26, 20, 40)

# Neve de cada trecho: noite na mata, prata na gruta, alvorada na encosta, sol no cume, fogueira no acampamento.
SNOW = [ramp("475a8c 6d84b6 94abd4 bccfea e4eefa"), ramp("55505f 79747f a09aa0 c8c2c0 f2ede2"),
    ramp("7a6c9c a88fb6 d0adc2 ecccc8 fdecdc"), ramp("8a6e98 bd8ea2 e6b09c f8d2a6 fff1cc"), ramp("5e5878 877e96 b3a5b0 dccabf f9ecd6")]
BARE = [ramp("1f1b28 332a34 4c3e42 6a5750 8c7664"), ramp("15131f 232031 363247 4f4a62 736d86"),
    ramp("2a1c26 472c32 6b4340 8e6050 b48468"), ramp("30202c 553238 804c42 a96e50 d29a6c"), ramp("241c26 3a2c30 57423e 785c4c 9c7c60")]
SILVER = ramp("4a4c60 7d8298 b4bccc e2e8ee ffffff")
FIR = ramp("10202e 1a3640 2a5450 467a64 74a47e")
BARK = ramp("241820 40282a 64403a 8c6050 b88c70")
CAP = SNOW[0]
STONE = BARE[0]
WARM = BARE[2]
RED = ramp("4c1020 8c1c2c cc3038 f0645c ffb0a0")
CLOTH = ramp("3c2050 643480 9c54a8 d088cc f4c8ec")
CANVAS = ramp("5c3c20 946030 cc9444 f0c870 fff0b8")
FIRE = ramp("7a1c1c c83c20 f88428 ffc848 fff6b4")
LEAF = ramp("14402c 1f6c3c 3ca04c 84d064 d4f4a0")
SEA = ramp("143060 1f58a0 3490d8 7cd0f4 e0faff")
FROST = ramp("3a5a92 5c90c8 90c8ec c8ecfa ffffff")
BOLT = ramp("8c4a10 d88c10 ffd020 fff078 ffffff")


def wn(x, y, sx, sy, s, n=128):
    """Ruído que se repete a cada `n` px."""
    x, y = x / sx, y / sy
    px, py = max(1, round(n / sx)), max(1, round(n / sy))
    x, y = x * px * sx / n, y * py * sy / n
    i, j = math.floor(x), math.floor(y)
    f, k = x - i, y - j
    f, k = f * f * (3 - 2 * f), k * k * (3 - 2 * k)
    a = h2(i % px, j % py, s) * (1 - f) + h2((i + 1) % px, j % py, s) * f
    b = h2(i % px, (j + 1) % py, s) * (1 - f) + h2((i + 1) % px, (j + 1) % py, s) * f
    return a + (b - a) * k


def snow_h(x, y, z):
    if z == 1:  # poeira de prata: rasa, em manchas
        return wn(x, y, 32, 21, 11) * 6 + wn(x, y, 11, 9, 12) * 3 + wn(x, y, 4, 4, 13) * 1.3
    if z in (2, 3):  # vento: cristas compridas, tortas
        u = y + 9 * wn(x, y, 42, 42, 21) + 4 * wn(x, y, 16, 16, 22)
        k = (u % 16) / 16
        saw = k / 0.72 if k < 0.72 else (1 - k) / 0.28
        return saw * (2.0 + 3.0 * wn(x, y, 32, 18, 23)) + wn(x, y, 64, 32, 24) * 8 + wn(x, y, 5, 3, 25)
    return wn(x, y, 42, 32, 31) * 13 + wn(x, y, 18, 14, 32) * 5 + wn(x, y, 6, 5, 33) * 1.6


def ground(a, z):
    x0 = z * 128
    H = [[snow_h(x, y, z) for x in range(128)] for y in range(128)]
    pal = SNOW[z]
    for y in range(128):
        for x in range(128):
            d = H[y][x] - H[y - 2][x - 1]  # subindo para longe da luz: sombra
            v = 2.55 + d * (0.62 if z != 1 else 0.7) + (H[y][x] - H[(y + 5) % 128][(x + 4) % 128]) * 0.10
            v = max(0.9 if z != 1 else 0.6, min(3.9, v))
            c = pal[max(0, min(4, int(math.floor(v + 0.5 + (bayer(x, y) - 0.5) * 0.8))))]
            a.put(x0 + x, 48 + y, c)
    rng = random.Random(40 + z)
    for _ in range((46, 90, 34, 40, 30)[z]):  # brilhos e covinhas
        x, y = rng.randrange(128), rng.randrange(128)
        if rng.random() < 0.55:
            a.put(x0 + x, 48 + y, pal[4])
            if z == 1 and rng.random() < 0.4:
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    a.put(x0 + (x + dx) % 128, 48 + (y + dy) % 128, pal[3])
        else:
            a.put(x0 + x, 48 + y, pal[1])
            a.put(x0 + (x + 1) % 128, 48 + y, pal[1])
            a.put(x0 + x, 48 + (y + 1) % 128, pal[4])
    if z == 0:  # agulhas de pinheiro e galhinhos
        for _ in range(26):
            x, y = rng.randrange(4, 122), rng.randrange(4, 122)
            for k in range(rng.randrange(2, 5)):
                a.put(x0 + x + k, 48 + y + (k // 2 if rng.random() < 0.5 else 0), FIR[1])
    if z == 1:  # rachaduras da laje que a poeira não cobre
        for _ in range(7):
            x, y = rng.randrange(128), rng.randrange(128)
            ang = rng.random() * math.tau
            for k in range(rng.randrange(14, 30)):
                ang += rng.uniform(-0.5, 0.5)
                x, y = (x + math.cos(ang)) % 128, (y + math.sin(ang) * 0.8) % 128
                a.put(x0 + int(x), 48 + int(y), BARE[1][2])
                a.put(x0 + int(x), 48 + (int(y) + 1) % 128, pal[4] if k % 3 else pal[3])
    if z == 4:  # neve pisada
        for _ in range(60):
            x, y = rng.randrange(128), rng.randrange(128)
            for dx, dy, c in ((0, 0, 1), (1, 0, 1), (0, 1, 1), (1, 1, 2), (0, 2, 4), (1, 2, 4)):
                a.put(x0 + (x + dx) % 128, 48 + (y + dy) % 128, pal[c])
    # A rocha de baixo: placas rachadas em degraus.
    pal = BARE[z]
    seeds = [(rng.uniform(0, 128), rng.uniform(0, 128), rng.uniform(-0.5, 0.6)) for _ in range(26)]
    for y in range(128):
        for x in range(128):
            wx, wy = x + 5 * wn(x, y, 11, 11, 51 + z), y + 5 * wn(x, y, 11, 11, 61 + z)
            ds = sorted((math.hypot(min(abs(wx - sx), 128 - abs(wx - sx)), min(abs(wy - sy), 128 - abs(wy - sy)) * 1.35), i) for i, (sx, sy, _) in enumerate(seeds))
            e = ds[1][0] - ds[0][0]
            s = seeds[ds[0][1]]
            v = 2.0 + s[2] + 1.1 * (wn(x, y, 9, 7, 71 + z) - 0.5) + 0.7 * (wn(x, y, 3, 3, 72) - 0.5)
            dx, dy = (wx - s[0] + 64) % 128 - 64, (wy - s[1] + 64) % 128 - 64
            if e < 1.3:
                v = 0.0
            elif e < 3.2:
                v += 0.9 if dx + dy < 0 else -0.8
            a.put(x0 + x, 176 + y, pal[max(0, min(4, int(math.floor(v + 0.5 + (bayer(x, y) - 0.5) * 0.6))))])
    for _ in range((10, 26, 12, 12, 8)[z]):  # cascalho; na gruta, lascas de prata
        x, y = rng.randrange(126), rng.randrange(125)
        p = SILVER if z == 1 else pal
        for dx, dy, c in ((0, 0, 4), (1, 0, 3), (0, 1, 2), (1, 1, 1), (0, 2, -1), (1, 2, -1)):
            a.put(x0 + x + dx, 176 + y + dy, INK if c < 0 else p[c])


def face(a, z):
    """Face da parede, 128 × 48: a linha 47 é o pé, a 0 é a beira de cima."""
    x0 = z * 128
    pal, sn = BARE[z], SNOW[z]
    rng = random.Random(90 + z)
    for y in range(48):
        for x in range(128):
            if z == 1:  # tubos de órgão da gruta
                u = x + 3 * wn(x, y, 32, 24, 81)
                k = (u % 16) / 16
                r = h2(int(u // 16) % 8, 0, 82)
                v = 1.3 + 1.7 * (1 - abs(k - 0.35) / 0.65) + r * 0.6 - y / 48 * 0.6 + 0.5 * (wn(x, y, 5, 9, 83) - 0.5)
                if k < 0.07:
                    v = 0
            else:  # estratos tortos, com ressaltos
                u = y + 5 * wn(x, 0, 32, 9, 84 + z) + 2.5 * wn(x, 0, 9, 9, 85 + z)
                band = int(u // 9)
                k = (u % 9) / 9
                off = 18 * h2(band, z, 86)
                joint = abs(((x + off) % (22 + 0)) - 0) < 1.0
                v = 1.9 + 0.9 * h2(band, z, 87) - 1.5 * k + 1.0 * (wn(x, y, 7, 5, 88) - 0.5)
                if k > 0.88 or joint:
                    v = 0.2
            v -= max(0, (y - 38) / 10) * 1.1
            a.put(x0 + x, y, pal[max(0, min(4, int(math.floor(v + 0.5 + (bayer(x, y) - 0.5) * 0.6))))])
    if z == 1:  # veio de prata, ramificado
        for s in range(5):
            x, y = 12 + s * 26 + rng.randrange(8), 4 + rng.randrange(8)
            for k in range(46):
                x += rng.choice((-1, 0, 0, 1, 1)) * (1 if s % 2 else -1)
                y += 1 if rng.random() < 0.8 else 0
                if y > 42:
                    break
                w = 2 if k % 9 < 6 else 1
                for q in range(w):
                    a.put(x0 + (x + q) % 128, y, SILVER[3 if (x + y) % 5 else 4])
                a.put(x0 + (x + w) % 128, y, SILVER[1])
                a.put(x0 + (x - 1) % 128, y, INK)
                if k % 11 == 7:
                    for q in range(rng.randrange(3, 7)):
                        a.put(x0 + (x + q + 2) % 128, y - q // 2, SILVER[2 if q % 2 else 3])
    else:  # neve nos ressaltos
        for _ in range(17 if z != 4 else 9):
            x, y, w = rng.randrange(128), rng.randrange(8, 42), rng.randrange(7, 22)
            for q in range(w):
                t = int(2.6 * math.sin((q + 0.5) / w * math.pi) + 0.6)
                for r in range(-t, 1):
                    a.put(x0 + (x + q) % 128, y + r, sn[4 if r == -t else 3])
                a.put(x0 + (x + q) % 128, y + 1, sn[1])
                if h2(x + q, y, 5) < 0.18:
                    a.put(x0 + (x + q) % 128, y + 2, sn[2])
    # beira de cima: beiral de neve (na gruta, dentes de pedra)
    for x in range(128):
        t = 4 + int(3.5 * wn(x, 0, 14, 9, 92 + z) + 2 * wn(x, 0, 5, 9, 93))
        if z == 1:
            for y in range(0, t + 2):
                a.put(x0 + x, y, pal[1] if y < t else INK)
            continue
        for y in range(t):
            a.put(x0 + x, y, sn[4] if y < 2 else sn[3] if y < t - 1 else sn[2])
        a.put(x0 + x, t, sn[0])
        a.put(x0 + x, t + 1, INK)


def paint_house():
    a = Art(640, 304)
    for z in range(5):
        ground(a, z)
        face(a, z)
    a.im.save(os.path.join(MAPS, "silver_house.png"))
    print("silver_house", a.im.size)


# ---------------------------------------------------------------- peças

def lump(a, pts, w, pal=CAP, v=3.2):
    """Neve assentada sobre uma linha de pontos: rolo claro em cima, sombra azul embaixo."""
    seq = []
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        n = max(1, int(math.hypot(x1 - x0, y1 - y0) * 1.5))
        seq += [(x0 + (x1 - x0) * k / n, y0 + (y1 - y0) * k / n) for k in range(n)]
    seq.append(pts[-1])
    m = {}
    for i, (x, y) in enumerate(seq):
        u = i / max(1, len(seq) - 1)
        r = w * (0.55 + 0.45 * math.sin(u * math.pi)) * (0.86 + 0.28 * noise(x / 4, y / 4, 7))
        for yy in range(int(y - r) - 1, int(y + r * 0.8) + 2):
            for xx in range(int(x - r) - 1, int(x + r) + 2):
                d = (yy + 0.5 - y) / r
                if ((xx + 0.5 - x) / r) ** 2 + d * d * (1 if d < 0 else 1.5) <= 1:
                    m[(xx, yy)] = min(m.get((xx, yy), 9), d)
    for (x, y), d in m.items():
        edge = (x, y + 1) not in m
        top = (x, y - 1) not in m or (x - 1, y) not in m
        a.tone(x, y, pal, v + 0.9 if top else v - 1.9 if edge else v - 0.9 * max(0, d))
    for (x, y) in m:
        for q in ((x, y + 1), (x - 1, y), (x + 1, y), (x, y - 1)):
            if q not in m and not a.solid(*q):
                a.put(q[0], q[1], INK)


def foot(a, cx, w, h=5, pal=CAP):
    """Neve juntada no pé: o que prende a peça no chão."""
    for x in range(int(cx - w), int(cx + w) + 1):
        u = (x + 0.5 - cx) / w
        t = h * math.sqrt(max(0, 1 - u * u)) * (0.6 + 0.6 * noise(x / 5, cx, 3))
        for y in range(int(round(59 - t)), 60):
            a.tone(x, y, pal, 3.4 - (y - 59 + t) * 0.5 - u * 0.5)


def fir(a, cx, base, h, w, seed=0, tiers=5, load=1.0, pal=CAP):
    rng = random.Random(seed)
    a.poly([(cx - 3, base), (cx - 2, base - 12), (cx + 2, base - 12), (cx + 3, base)], BARK, 2.0)
    top = base - h
    for t in range(tiers):
        u = t / (tiers - 1)
        y1 = base - 6 - u * (h - 17)
        hw = w * (1 - u * 0.80)
        y0 = max(top, y1 - h / tiers * 1.7)
        n = max(4, int(hw / 3.2))
        low = [(cx - hw + 2 * hw * k / n, y1 + (3.5 if k % 2 else -1) + 3.0 * (1 - abs(k / n - 0.5) * 2) + rng.uniform(-1, 1)) for k in range(n + 1)]
        a.poly([(cx + 0.5, y0)] + low[::-1], FIR, 2.0 - 0.2 * u, True, 1.3)
        for k in range(1, n, 2):  # galhos
            x, y = low[k]
            for q in range(5):
                a.put(x + (cx - x) * q * 0.06, y - 3 - q, FIR[0] if q % 2 else FIR[3])
        if load > 0:
            for s in (-1, 1):
                e = rng.uniform(0.62, 0.84) * hw * load
                lump(a, [(cx + s * hw * 0.12, y0 + (y1 - y0) * 0.36), (cx + s * e * 0.55, y0 + (y1 - y0) * 0.66), (cx + s * e, y1 - 2)], 2.7 + 1.5 * (1 - u), pal, 3.3 if s < 0 else 2.5)
    if load > 0:
        lump(a, [(cx - 0.5, top + 1), (cx + 0.5, top + 6)], 2.6, pal, 3.6)
    else:
        a.line([(cx + 0.5, top - 1), (cx + 0.5, top + 6)], 1.4, FIR[3])


def boulder(a, cx, base, w, h, pal, seed=0, snow=CAP, cap=True):
    rng = random.Random(seed)
    pts = [(cx - w, base), (cx - w * 1.02, base - h * 0.42), (cx - w * 0.62, base - h * 0.86), (cx - w * 0.08, base - h), (cx + w * 0.5, base - h * 0.88), (cx + w * 0.96, base - h * 0.45), (cx + w, base)]
    pts = [(x + rng.uniform(-1, 1), y + rng.uniform(-1, 1)) for x, y in pts]
    a.poly(pts, pal, 2.1, True, 1.6)
    a.flat([(cx + w * 0.10, base - h * 0.82), (cx + w * 0.92, base - h * 0.42), (cx + w * 0.95, base), (cx + w * 0.30, base)], pal[1])
    for k in range(3):
        x = cx + w * rng.uniform(-0.7, 0.6)
        y = base - h * rng.uniform(0.25, 0.75)
        a.line([(x, y), (x + rng.uniform(2, 5), y + rng.uniform(3, 7))], 1, pal[0])
        a.line([(x + 1, y), (x + 5, y + 4)], 1, pal[3])
    if cap:
        lump(a, [(cx - w * 0.85, base - h * 0.66), (cx - w * 0.45, base - h * 0.92), (cx, base - h * 1.02), (cx + w * 0.5, base - h * 0.90), (cx + w * 0.82, base - h * 0.60)], h * 0.17 + 1.6, snow)


def p_pine():
    a = Art(96, 80)
    a.shadow(53, 58, 27, 8)
    fir(a, 48, 58, 56, 24, 3)
    foot(a, 48, 13)
    return a


def p_twin():
    a = Art(96, 80)
    a.shadow(52, 58, 37, 8)
    fir(a, 64, 56, 44, 19, 8, 4)
    fir(a, 36, 58, 54, 21, 5)
    foot(a, 36, 12)
    foot(a, 65, 10)
    return a


def p_snag():
    """Pinheiro morto, com o galho quebrado e neve só de um lado."""
    a = Art(96, 80)
    a.shadow(52, 58, 24, 7)
    a.poly([(42, 58), (44, 30), (43, 14), (47, 6), (49, 16), (51, 32), (55, 58)], BARK, 2.3, True, 0.9)
    for p in ([(45, 34), (34, 26), (28, 27)], [(49, 26), (60, 18), (63, 12)], [(50, 40), (62, 35), (70, 38)], [(45, 20), (37, 14)]):
        a.line(p, 4.4, INK)
        a.line(p, 2.4, BARK[2])
        lump(a, [(x, y - 2.4) for x, y in p[1:]] if len(p) > 2 else [(41, 15), (37, 12)], 1.9)
    a.line([(47, 20), (47, 50)], 1, BARK[0])
    lump(a, [(45, 7), (48, 6)], 2.2)
    foot(a, 48, 12)
    return a


def p_log():
    a = Art(96, 80)
    a.shadow(50, 58, 38, 7)
    a.poly([(14, 46), (70, 40), (76, 54), (18, 60)], BARK, 2.2, True, 1.5)
    a.ball(74, 48, 6, 7.4, BARK, 2.6)
    for r in (4.2, 2.2):
        for k in range(30):
            t = k / 30 * math.tau
            a.put(74 + math.cos(t) * r * 0.8, 48 + math.sin(t) * r, BARK[1])
    for x in range(20, 66, 9):
        a.line([(x, 52), (x + 6, 51)], 1, BARK[0])
    a.line([(30, 46), (24, 34), (20, 32)], 4, INK)
    a.line([(30, 46), (24, 34), (20, 32)], 2.2, BARK[2])
    lump(a, [(17, 45), (34, 43), (52, 41), (68, 40)], 4.4)
    foot(a, 26, 13, 4)
    foot(a, 62, 12, 4)
    return a


def p_boulder(z, seed, w=26, h=28):
    a = Art(96, 80)
    a.shadow(52, 58, w + 6, 8)
    if w > 22:
        boulder(a, 48 + w * 0.62, 58, w * 0.5, h * 0.55, BARE[z], seed + 1, SNOW[z])
    boulder(a, 44, 58, w, h, BARE[z], seed, SNOW[z])
    foot(a, 40, w * 0.8, 4, SNOW[z])
    return a


def p_sign():
    """Placa soterrada: só a tábua de cima e a seta para o norte."""
    a = Art(96, 80)
    a.shadow(50, 58, 17, 5)
    a.poly([(45, 58), (45, 34), (50, 33), (51, 58)], BARK, 2.2)
    a.poly([(32, 36), (33, 26), (63, 23), (65, 33)], BARK, 2.9, True, 0.8)
    a.line([(48, 33), (48, 27)], 1.6, CAP[4])
    a.line([(45, 29), (48, 26), (51, 28)], 1.4, CAP[4])
    lump(a, [(33, 25), (48, 23), (63, 21)], 2.4)
    foot(a, 48, 14, 6)
    return a


def p_cairn():
    a = Art(96, 80)
    a.shadow(51, 58, 18, 6)
    for x, y, rx, ry, v in ((48, 53, 15, 6.4, 2.0), (47, 43, 11.5, 5.4, 2.3), (49, 34, 9, 4.6, 2.2), (47, 26, 6, 3.8, 2.6)):
        a.ball(x, y, rx, ry, WARM, v)
    a.line([(50, 24), (60, 14)], 3.4, INK)
    a.line([(50, 24), (60, 14)], 1.6, BARK[3])
    a.poly([(59, 14), (74, 12), (70, 18), (76, 23), (60, 21)], CANVAS, 2.6)
    lump(a, [(44, 22), (49, 21)], 2.0, SNOW[2])
    foot(a, 47, 15, 4, SNOW[2])
    return a


def p_ore():
    """Pilar com o veio de prata à mostra."""
    a = Art(96, 80)
    a.shadow(52, 58, 24, 7)
    a.poly([(28, 58), (31, 34), (37, 16), (45, 7), (54, 10), (61, 26), (66, 44), (68, 58)], BARE[1], 2.5, True, 1.2)
    a.flat([(52, 12), (60, 28), (66, 46), (67, 57), (56, 57)], BARE[1][1])
    rng = random.Random(4)
    for x, y, d in ((44, 12, 1), (40, 26, -1), (53, 26, 1), (46, 38, -1)):
        p = [(x, y)]
        for _ in range(5):
            x += d * rng.uniform(1, 4)
            y += rng.uniform(3, 6)
            d = -d if rng.random() < 0.6 else d
            p.append((x, y))
        p = [(q[0], min(q[1], 53)) for q in p]
        a.line(p, 4.4, INK)
        a.line(p, 2.6, SILVER[2])
        a.line([(q[0] - 0.7, q[1] - 0.5) for q in p], 1, SILVER[4])
    foot(a, 46, 20, 4, SNOW[1])
    return a


def p_stalag(tall):
    a = Art(96, 80)
    a.shadow(52, 58, 30 if not tall else 24, 7)
    items = ((27, 9, 22), (68, 9, 27), (46, 13, 40)) if not tall else ((62, 10, 32), (43, 13, 52))
    for x, w, h in items:
        a.poly([(x - w, 58), (x - w * 0.6, 58 - h * 0.45), (x - w * 0.22, 58 - h), (x + w * 0.2, 58 - h + 2), (x + w * 0.62, 58 - h * 0.4), (x + w, 58)], BARE[1], 2.7, True, 1.3)
        a.flat([(x + w * 0.15, 58 - h + 4), (x + w * 0.58, 58 - h * 0.4), (x + w * 0.9, 57), (x + w * 0.35, 57)], BARE[1][1])
        for k in range(1, int(h // 7)):  # anéis de depósito
            y = 58 - h + k * 7 + 2
            hw = w * (0.15 + 0.85 * k * 7 / h)
            for q in range(int(-hw * 0.8), int(hw * 0.4)):
                a.put(x + q, y + abs(q) // 5, SILVER[2 if (q + k) % 3 else 3])
    foot(a, 46, 24, 4, SNOW[1])
    return a


def p_column():
    a = Art(96, 80)
    a.shadow(52, 58, 23, 7)
    a.poly([(27, 58), (35, 44), (38, 28), (36, 12), (30, 1), (66, 1), (60, 12), (58, 28), (61, 44), (68, 58)], BARE[1], 2.5, True, 0.5)
    for x in (41, 47, 53):
        a.line([(x, 3), (x + (x - 47) * -0.1, 28), (x + (x - 47) * 0.3, 56)], 1.2, BARE[1][0 if x != 41 else 4])
    for y, w in ((14, 11), (30, 10), (43, 13)):
        for q in range(-w, w + 1):
            a.put(48 + q, y + (abs(q) // 4), SILVER[3 if q < 0 else 2])
            a.put(48 + q, y + 1 + (abs(q) // 4), BARE[1][0])
    foot(a, 47, 19, 4, SNOW[1])
    return a


def p_tent():
    a = Art(96, 80)
    a.shadow(50, 58, 37, 8)
    a.poly([(14, 57), (40, 22), (68, 17), (86, 54)], CANVAS, 2.5, True, 1.4)
    a.poly([(14, 57), (40, 22), (52, 58)], CANVAS, 3.3, True, 1.0)
    a.poly([(26, 57), (40, 30), (45, 58)], ramp("2a1c2c 3a2634 4c3040"), 0.8, True)
    a.poly([(40, 30), (45, 58), (50, 58)], CANVAS, 2.0)
    a.line([(40, 24), (40, 14)], 3.4, INK)
    a.line([(40, 24), (40, 14)], 1.4, BARK[3])
    a.line([(52, 30), (72, 27)], 1, CANVAS[1])
    a.line([(58, 44), (78, 40)], 1, CANVAS[1])
    lump(a, [(44, 21), (56, 19), (68, 17), (74, 28)], 3.4, SNOW[4])
    foot(a, 70, 17, 5, SNOW[4])
    foot(a, 17, 8, 4, SNOW[4])
    return a


def p_pack():
    """Esquis cravados e a mochila de alguém que não voltou."""
    a = Art(96, 80)
    a.shadow(50, 58, 25, 6)
    for x, t in ((30, 5), (38, 8)):
        a.poly([(x - 2, 58), (x - 1, t + 4), (x + 1, t - 1), (x + 3, t + 4), (x + 2, 58)], RED if x == 30 else CLOTH, 2.8, True, 0.6)
        a.rect(x - 1, 34, x + 1, 37, INK)
    a.ball(58, 47, 13, 12, CANVAS, 2.3)
    a.box(50, 33, 66, 38, SEA, 2.4)
    a.box(52, 47, 64, 55, CANVAS, 2.9)
    a.rect(56, 40, 59, 50, INK)
    a.rect(57, 41, 58, 49, CANVAS[4])
    lump(a, [(51, 32), (58, 31), (65, 32)], 2.6, SNOW[4])
    foot(a, 56, 17, 4, SNOW[4])
    foot(a, 34, 9, 4, SNOW[4])
    return a


def p_flag():
    """Mastro com panos de oração."""
    a = Art(96, 80)
    a.shadow(50, 58, 13, 5)
    a.poly([(46, 58), (47, 2), (50, 2), (51, 58)], BARK, 2.5)
    rope = [(49, 5), (62, 13), (76, 26), (87, 44)]
    a.line(rope, 1.4, INK)
    for (x, y), pal in zip(((55, 9), (64, 15), (72, 23), (80, 34)), (RED, CANVAS, LEAF, SEA)):
        a.poly([(x, y), (x + 7, y + 5), (x + 5, y + 16), (x - 2, y + 11)], pal, 2.7)
    a.ball(48.5, 3, 3, 3, SILVER, 3)
    foot(a, 48, 12, 6, SNOW[4])
    return a


def p_spire(z, lean):
    """Agulha de pedra talhada pelo vento, com a neve do lado que não venta."""
    a = Art(96, 80)
    a.shadow(54, 58, 25, 7)
    a.poly([(24, 58), (33, 40), (35 + lean, 22), (46 + lean * 2, 3), (55 + lean * 2, 8), (57 + lean, 26), (66, 42), (70, 58)], BARE[z], 2.6, True, 1.2)
    a.flat([(53 + lean * 2, 9), (56 + lean, 27), (65, 43), (69, 57), (55, 57), (51 + lean, 30)], BARE[z][1])
    for k in range(5):
        y = 16 + k * 9
        a.line([(max(36 + lean * (1 - k / 5) - k, 37 + min(lean, 0) - k * 2 + (3 if lean < 0 else 0)), y), (50 + lean * (1 - k / 5), y + 3), (min(60 + k, 53 + lean + k * 3), y)], 1.2, BARE[z][0])
        a.line([(37 + lean * (1 - k / 5) - k, y + 1), (48 + lean * (1 - k / 5), y + 4)], 1, BARE[z][4])
    lump(a, [(44 + lean * 2, 5), (50 + lean * 2, 4), (55 + lean * 2, 9)], 3, SNOW[z])
    lump(a, [(29, 46), (36, 41)], 2.4, SNOW[z])
    foot(a, 48, 23, 6, SNOW[z])
    return a


def p_windrock():
    a = Art(96, 80)
    a.shadow(50, 58, 38, 8)
    a.poly([(20, 58), (24, 44), (14, 34), (26, 24), (52, 20), (78, 27), (84, 36), (66, 45), (68, 58)], WARM, 2.5, True, 1.6)
    a.flat([(25, 46), (64, 47), (66, 57), (23, 57)], WARM[1])
    for y in (30, 36):
        a.line([(22, y), (48, y + 3), (78, y)], 1.2, WARM[1])
    lump(a, [(18, 32), (30, 24), (52, 20), (76, 26)], 5, SNOW[2])
    foot(a, 45, 25, 5, SNOW[2])
    return a


def p_flagtree():
    """Pinheiro torto: o vento só deixou galho de um lado."""
    a = Art(96, 80)
    a.shadow(54, 58, 24, 6)
    trunk = [(42, 58), (45, 42), (42, 28), (48, 12)]
    a.line(trunk, 6.4, INK)
    a.line(trunk, 4.2, BARK[2])
    a.line([(x - 1, y) for x, y in trunk], 1.2, BARK[4])
    for y, l in ((38, 30), (29, 33), (20, 28), (12, 20)):
        a.poly([(44, y - 4), (44 + l * 0.6, y - 6), (44 + l, y), (44 + l * 0.8, y + 3), (44 + l * 0.5, y + 2), (44 + l * 0.3, y + 5), (46, y + 3)], FIR, 2.0, True, 1.0)
        lump(a, [(48, y - 5), (44 + l * 0.6, y - 6), (44 + l * 0.9, y - 1)], 2.4, SNOW[2])
    foot(a, 43, 13, 5, SNOW[2])
    return a


def p_fire(f=0):
    """Fogueira no círculo de pedra, com a panela: abrigo, nunca perigo."""
    a = Art(96, 80)
    a.shadow(49, 58, 27, 7)
    for k in range(9):
        t = math.tau * k / 9 + 0.3
        a.ball(48 + math.cos(t) * 20, 54 + math.sin(t) * 6, 5, 4, BARE[4], 2.6)
    a.line([(36, 55), (58, 49)], 5, INK)
    a.line([(38, 49), (60, 55)], 5, INK)
    a.line([(36, 55), (58, 49)], 3, BARK[2])
    a.line([(38, 49), (60, 55)], 3, BARK[3])
    s = (0, 2, -2)[f]
    a.poly([(38, 52), (37 + s * 0.5, 42), (42, 34 + abs(s)), (43 + s, 40), (47 + s, 26 + f), (52, 38), (56 + s, 33 - s), (59, 44), (57, 52)], FIRE, 2.0, True, -1.4)
    a.poly([(43, 52), (43, 45), (48 + s, 36 + f), (52, 46), (52, 52)], FIRE, 3.6, False, 0.2, False)
    a.poly([(28 + 12 + s, 27 - f * 4), (41 + s, 24 - f * 4), (42 + s, 27 - f * 4)], FIRE, 3.0, False, 0, False)
    return a


def p_low(kind):
    a = Art(96, 80)
    rng = random.Random(kind * 7 + 1)
    if kind == 0:  # monte de neve soprada
        for x in range(12, 86):
            u = (x - 49) / 37
            t = 9 * math.sqrt(max(0, 1 - u * u)) * (0.7 + 0.5 * noise(x / 9, 3, 9))
            for y in range(int(58 - t), 60):
                a.tone(x, y, CAP, 3.7 - (y - 58 + t) * 0.24 - u * 0.7)
        a.shadow(56, 60, 34, 4, 70)
    elif kind == 1:  # galhos e pinhas
        for _ in range(6):
            x, y, t = rng.randrange(26, 68), rng.randrange(46, 62), rng.random() * 3
            a.line([(x, y + 2), (x + math.cos(t) * 12, y + 2 + math.sin(t) * 4)], 1.6, CAP[1])
            a.line([(x, y), (x + math.cos(t) * 12, y + math.sin(t) * 4)], 1.8, BARK[1])
            a.line([(x, y), (x + math.cos(t) * 9, y + math.sin(t) * 3)], 1, BARK[3])
        for x, y in ((36, 56), (58, 50), (66, 60)):
            a.ball(x, y, 3.4, 2.6, BARK, 2.4)
    elif kind == 2:  # seixos com a sombra deles
        for _ in range(9):
            x, y, r = rng.randrange(24, 74), rng.randrange(46, 63), rng.uniform(2, 5)
            a.shadow(x + 2, y + r * 0.6, r + 1.5, r * 0.6, 90)
            a.ball(x, y, r, r * 0.72, WARM, 2.4)
    elif kind == 3:  # lascas de prata
        for _ in range(9):
            x, y, r = rng.randrange(24, 74), rng.randrange(46, 62), rng.uniform(2, 5)
            a.shadow(x + 1, y + 2, r + 1, r * 0.6, 100)
            a.poly([(x - r, y + 1), (x - r * 0.2, y - r), (x + r, y), (x + r * 0.3, y + r * 0.6)], SILVER, 2.6)
    elif kind == 4:  # flor de geada
        for k in range(9):
            t = math.tau * k / 9
            for q in range(3, 22):
                x, y = 48 + math.cos(t) * q * 1.2, 54 + math.sin(t) * q * 0.55
                if q % 5 != 4:
                    a.put(x, y, SILVER[3 if q < 14 else 2], 210)
                if q % 6 == 3:
                    for s in (-1, 1):
                        a.put(x + math.cos(t + s) * 3, y + math.sin(t + s) * 2, SILVER[3], 190)
                        a.put(x + math.cos(t + s) * 2, y + math.sin(t + s) * 1.3, SILVER[2], 190)
    elif kind == 5:  # a única linha de pegadas do cume (norte)
        for k, y in enumerate((40, 50, 60, 70)):
            x = 43 if k % 2 else 51
            for yy in range(-3, 4):
                for xx in range(-2, 3):
                    if abs(xx) + abs(yy) * 0.6 < 3.2:
                        a.put(x + xx, y + yy, SNOW[3][0] if yy < 2 else SNOW[3][1])
            for xx in range(-2, 3):
                a.put(x + xx, y + 4, SNOW[3][4])
    elif kind == 6:  # rocha que o vento descobriu
        for y in range(38, 72):
            for x in range(12, 84):
                d = ((x - 48) / 34) ** 2 + ((y - 55) / 15) ** 2 + (noise(x / 6, y / 4, 5) - 0.5) * 0.8
                if d < 0.8:
                    v = 2.2 + 1.8 * (noise(x / 7, y / 4, 8) - 0.5) - (1.0 if noise(x / 7, y / 4, 8) - noise((x - 1) / 7, (y - 1) / 4, 8) > 0.08 else 0)
                    a.tone(x, y, WARM, v)
                elif d < 0.95:
                    a.put(x, y, SNOW[2][4] if y > 55 else SNOW[2][0])
    elif kind == 7:  # marcas de patas
        for k in range(5):
            x, y = 20 + k * 14, 62 - k * 4 + (3 if k % 2 else -3)
            for dx, dy in ((0, 0), (1, 0), (0, 1), (1, 1), (-2, -2), (0, -3), (3, -2)):
                a.put(x + dx, y + dy, CAP[0])
            a.put(x, y + 2, CAP[4])
            a.put(x + 1, y + 2, CAP[4])
    return a


def pieces():
    return [p_pine(), p_twin(), p_snag(), p_log(), p_boulder(0, 2), p_boulder(0, 9, 17, 20), p_sign(), p_cairn(),
        p_ore(), p_stalag(False), p_stalag(True), p_column(), p_tent(), p_pack(), p_flag(), p_spire(2, 5),
        p_spire(2, -4), p_windrock(), p_flagtree(), p_boulder(2, 5), p_boulder(1, 6, 22, 24), p_spire(3, 3), p_boulder(3, 8, 24, 24), p_fire(0), p_fire(1), p_fire(2)] + [p_low(k) for k in range(8)]


def paint_pieces():
    items = pieces()
    out = Image.new("RGBA", (384, 80 * ((len(items) + 3) // 4)), (0, 0, 0, 0))
    for i, a in enumerate(items):
        out.paste(a.im, (i % 4 * 96, i // 4 * 80))
    out.save(os.path.join(MAPS, "silver.png"))
    print("silver", out.size)


# ---------------------------------------------------------------- golpes, cume e entrada

def cell(fn, *args):
    a = Art(48, 48)
    fn(a, *args)
    return a


def clod(a, k):
    s = (12, 9, 6)[k]
    pts = [(24 + math.cos(t) * s * (0.8 + 0.35 * h2(i, k, 3)), 25 + math.sin(t) * s * 0.82 * (0.8 + 0.35 * h2(i, k, 4))) for i, t in enumerate([math.tau * q / 8 for q in range(8)])]
    a.poly(pts, CAP, 2.9, True, 1.6)
    a.flat([(24, 26), (24 + s * 0.8, 24), (24 + s * 0.6, 25 + s * 0.7), (24, 25 + s * 0.7)], CAP[1])


def clump(a):
    a.ball(24, 24, 18, 14, CAP, 2.7)
    for x, y, r in ((13, 14, 6), (31, 12, 7), (36, 27, 6)):
        a.ball(x, y, r, r * 0.8, CAP, 3.0, False)
    a.line([(18, 34), (12, 41)], 2, FIR[2])
    a.line([(31, 35), (36, 42)], 2, FIR[2])


def spike(a):
    a.poly([(12, 2), (36, 2), (30, 20), (25, 46), (21, 24)], BARE[1], 2.6, True, 1.0)
    a.flat([(27, 4), (35, 3), (29, 20), (25, 44)], BARE[1][1])
    for y in (8, 16, 24):
        a.line([(16, y), (24, y + 2)], 1.2, SILVER[3])


def crater(a, pal):
    for y in range(48):
        for x in range(48):
            d = ((x - 23.5) / 21) ** 2 + ((y - 26) / 14) ** 2 + (noise(x / 5, y / 4, 6) - 0.5) * 0.4
            if d < 0.55:
                a.tone(x, y, pal, 1.2 + (noise(x / 4, y / 3, 8) - 0.5) * 1.6)
            elif d < 0.85:
                a.put(x, y, CAP[4] if y > 26 else CAP[0], 230)


def maw(a, k):
    """A boca do Snorlax: lábio creme, dentes de baixo, garganta."""
    cream = ramp("7a5a48 b89478 e4c8a4 f8e8c8 fffaf0")
    o = (19, 11, 3)[k]
    a.ball(24, 24, 21, o + 4, cream, 2.4)
    if k < 2:
        a.ball(24, 24, 17, o, ramp("30101c 5c1c30 942c40 c05058 e08880"), 1.2)
        a.ball(24, 24 + o * 0.45, 9, o * 0.42, ramp("7c2840 b84860 e07888 f8a8a8 ffd0c8"), 2.4, False)
        for s in (-1, 1):
            a.poly([(24 + s * 14, 24 + o * 0.8), (24 + s * 11, 24 + o * 0.8 - 8), (24 + s * 7, 24 + o)], cream, 3.8)
    else:
        a.line([(5, 24), (14, 27), (34, 27), (43, 24)], 1.6, INK)
        for s in (-1, 1):
            a.poly([(24 + s * 12, 26), (24 + s * 10, 19), (24 + s * 7, 26)], cream, 3.8)


def zed(a, s=1.0):
    p = [(12, 11), (36, 11), (36, 18), (22, 31), (36, 31), (36, 38), (11, 38), (11, 31), (26, 18), (12, 18)]
    a.poly([(24 + (x - 24) * s, 24 + (y - 24) * s) for x, y in p], ramp("28306c 4858a8 8094e0 b8c8ff ffffff"), 2.8)


def note(a, k):
    pal = (SEA, CLOTH, ramp("8c5414 d09020 ffd040 fff08c ffffe0"))[k]
    if k == 1:
        for x in (13, 32):
            a.ball(x, 36, 6.5, 5, pal, 2.8)
            a.box(x + 3, 11, x + 5, 35, pal, 2.6)
        a.poly([(16, 8), (38, 6), (38, 14), (16, 16)], pal, 3.0)
    else:
        a.ball(19, 36, 8.5, 6.5, pal, 2.8)
        a.box(24, 8, 27, 35, pal, 2.6)
        a.poly([(27, 7), (38, 15), (38, 25), (33, 18), (27, 16)], pal, 3.0)


def crest(a, f):
    a.poly([(2, 46), (4, 28), (12, 12 + f), (26, 4 + f), (40, 8), (45, 17), (36, 15), (30, 21), (31, 32), (40, 46)], SEA, 2.2, True, 0.4)
    for k in range(3):
        a.line([(9 + k * 6, 42), (10 + k * 5, 26), (19 + k * 4, 13)], 1.4, SEA[3 if k % 2 == 0 else 1])
    for x, y, r in ((26, 5 + f, 5), (36, 8, 5), (43, 16, 4), (14, 11 + f, 4)):
        a.ball(x, y, r, r * 0.8, FROST, 3.6)
    a.shadow(24, 45, 22, 3)


def shard(a, k):
    h = (14, 28, 42)[k]
    a.shadow(25, 44, 16, 4)
    for x, w, t, d in ((14, 5, 0.62, -5), (34, 6, 0.72, 5), (24, 8, 1.0, 0)):
        top = 45 - h * t
        a.poly([(x - w, 45), (x - w * 0.8 + d * 0.5, top + 8), (x + d, top), (x + w * 0.8 + d * 0.5, top + 7), (x + w, 45)], FROST, 2.8, True, 1.0)
        a.flat([(x + d * 0.8, top + 3), (x + w * 0.7 + d * 0.5, top + 8), (x + w * 0.8, 44), (x + 1, 44)], FROST[1])


def seed(a):
    a.ball(24, 25, 9, 11, CANVAS, 2.2)
    a.line([(24, 14), (24, 36)], 1.4, CANVAS[0])
    a.poly([(24, 15), (16, 8), (26, 10)], LEAF, 3)


def sprout(a, f):
    a.shadow(24, 42, 17, 4)
    s = (0, 2, -2)[f]
    for d, h in ((-1, 26), (1, 30), (-0.35, 38), (0.45, 36)):
        p = [(24 + d * 4, 43), (24 + d * 13 + s, 43 - h * 0.45), (24 + d * 15 + s * 2, 43 - h * 0.85), (24 + d * 8 + s * 2, 43 - h)]
        a.line(p, 5.2, INK)
        a.line(p, 3, LEAF[2])
        a.line([(x - 0.8, y) for x, y in p], 1, LEAF[4])
        for q in (1, 2):
            a.poly([(p[q][0], p[q][1]), (p[q][0] + (6 if d > 0 else -6), p[q][1] - 4), (p[q][0], p[q][1] - 4)], RED, 3)


def bloom(a, k):
    """A flor do Venusaur juntando sol: abre pétala por pétala."""
    n = (4, 6, 8)[k]
    for q in range(n):
        t = math.tau * q / n
        a.poly([(24 + math.cos(t - 0.3) * 8, 24 + math.sin(t - 0.3) * 8), (24 + math.cos(t - 0.2) * 17, 24 + math.sin(t - 0.2) * 17), (24 + math.cos(t) * 22, 24 + math.sin(t) * 22),
            (24 + math.cos(t + 0.2) * 17, 24 + math.sin(t + 0.2) * 17), (24 + math.cos(t + 0.3) * 8, 24 + math.sin(t + 0.3) * 8)], ramp("8c2048 c84070 f07c98 ffb4bc ffe8e0"), 2.6)
    a.ball(24, 24, 9, 9, BOLT, 2.8)


def leaf(a):
    a.poly([(4, 24), (16, 13), (32, 14), (45, 24), (32, 33), (16, 34)], LEAF, 2.5)
    a.line([(7, 24), (41, 24)], 1.4, LEAF[4])
    for x in (16, 24, 32):
        a.line([(x, 24), (x - 5, 18)], 1, LEAF[1])
        a.line([(x, 24), (x - 5, 30)], 1, LEAF[1])


def spout(a, f):
    a.poly([(15, 46), (17, 26 + f), (12, 14 + f * 2), (24, 3 + f), (35, 13), (31, 26), (34, 46)], SEA, 2.6, True, 0.3)
    a.line([(21, 44), (22, 14)], 2, SEA[4])
    for k in range(7):
        t = math.pi * (1 + k / 6)
        a.ball(24 + math.cos(t) * 17, 14 + math.sin(t) * 9 + f, 3.4, 3, FROST, 3.4)
    a.ball(24, 45, 16, 3.4, FROST, 2.8)


def flame(a, f, k=1.0):
    s = (0, 3, -3)[f]
    for m, pal, v in ((1.0, FIRE, 1.4), (0.62, FIRE, 3.4)):
        w = 17 * k * m
        h = 40 * k * m
        a.poly([(24 - w * 0.7, 45), (24 - w, 45 - h * 0.35), (24 - w * 0.55 + s * 0.4, 45 - h * 0.62), (24 - w * 0.4, 45 - h * 0.42), (24 + s, 45 - h), (24 + w * 0.42, 45 - h * 0.5), (24 + w * 0.7 + s * 0.4, 45 - h * 0.72), (24 + w, 45 - h * 0.3), (24 + w * 0.7, 45)], pal, v, m == 1.0, -1.0, m == 1.0)


def bolt(a, f):
    p = [(20, 0), (31, 0), (26, 17), (36, 17), (21, 47), (24, 26), (13, 26)] if f == 0 else [(26, 0), (36, 0), (25, 15), (31, 17), (18, 47), (19, 29), (11, 27)]
    a.poly(p, BOLT, 2.8, True, 0.6)


def ball(a, f):
    a.ball(24, 24, 13, 13, BOLT, 2.6)
    for q in range(6):
        t = math.tau * (q + f * 0.5) / 6
        m = [(24 + math.cos(t) * 13, 24 + math.sin(t) * 13), (24 + math.cos(t + 0.25) * 18, 24 + math.sin(t + 0.25) * 18), (24 + math.cos(t) * 22, 24 + math.sin(t) * 22)]
        a.line(m, 4, INK)
        a.line(m, 2, BOLT[3])


def tail(a):
    """A cauda do Pikachu em aço."""
    p = [(6, 45), (10, 32), (19, 34), (16, 21), (27, 24), (23, 4), (45, 9), (40, 24), (34, 21), (35, 33), (24, 32), (25, 42), (15, 41), (13, 46)]
    a.poly(p, SILVER, 2.7, True, 1.2)
    a.line([(26, 7), (41, 11)], 1.6, SILVER[4])


def star(a):
    a.poly(g.star(24, 24, 9, 22, 11), FIRE, 3.4, True, 0.0)
    a.poly(g.star(24, 24, 9, 12, 6), CAP, 4.0, False, 0.0, False)


def print_(a):
    for x, y in ((24, 28), (17, 18), (24, 15), (31, 18)):
        a.ball(x, y, 6 if y > 20 else 3.2, 5 if y > 20 else 3.4, BOLT, 3.0)


def i_broth(a):
    a.ball(24, 30, 17, 12, RED, 2.4)
    a.ball(24, 23, 17, 6, CANVAS, 3.4)
    for x, y in ((17, 23), (26, 22), (31, 25)):
        a.ball(x, y, 2.6, 1.8, LEAF, 3, False)
    for x in (16, 24, 32):
        a.line([(x, 14), (x + 3, 9), (x, 4)], 1.8, CAP[4])


def i_claw(a):
    a.ball(24, 32, 14, 11, BARK, 2.4)
    for x, d in ((13, -4), (24, 0), (35, 4)):
        a.poly([(x - 5, 27), (x + d - 1, 5), (x + 5, 27)], CAP, 3.4)


def i_wind(a):
    for y, w, c in ((12, 24, 4), (22, 34, 3), (32, 26, 4), (40, 16, 3)):
        p = [(5, y), (5 + w, y), (9 + w, y - 5), (4 + w, y - 8)]
        a.line(p, 5.4, INK)
        a.line(p, 2.8, FROST[c])
    a.poly([(33, 30), (45, 41), (41, 45), (30, 34)], RED, 3)


def i_boot(a):
    a.poly([(12, 5), (27, 5), (27, 26), (41, 30), (43, 40), (12, 40)], CANVAS, 2.4)
    a.box(11, 40, 43, 44, BARK, 2)
    a.box(11, 4, 28, 10, CAP, 3)


def i_clock(a):
    a.ball(24, 25, 18, 18, SILVER, 2.4)
    a.ball(24, 25, 13, 13, CAP, 3.6)
    a.line([(24, 25), (24, 15)], 2.4, INK)
    a.line([(24, 25), (32, 28)], 2.4, INK)


def paint_moves():
    blank = lambda a: None
    rows = [
        [(clod, 0), (clod, 1), (clod, 2), (clump,), (spike,), (crater, BARE[0]), (crater, BARE[1]), (print_,)],
        [(maw, 0), (maw, 1), (maw, 2), (zed,), (note, 0), (note, 1), (note, 2), (star,)],
        [(crest, 0), (crest, 2), (shard, 0), (shard, 1), (shard, 2), (seed,), (leaf,), (blank,)],
        [(sprout, 0), (sprout, 1), (sprout, 2), (bloom, 0), (bloom, 1), (bloom, 2), (spout, 0), (spout, 3)],
        [(flame, 0), (flame, 1), (flame, 2), (bolt, 0), (bolt, 1), (ball, 0), (ball, 1), (tail,)],
        [(i_broth,), (i_claw,), (i_wind,), (i_boot,), (i_clock,), (blank,), (blank,), (blank,)]]
    out = Image.new("RGBA", (384, 48 * len(rows)), (0, 0, 0, 0))
    for y, row in enumerate(rows):
        for x, item in enumerate(row):
            out.paste(cell(*item).im, (x * 48, y * 48))
    out.save(os.path.join(ARENA, "moves.png"))
    print("moves", out.size)


def red(a, view, step=0, look=0):
    """O Red do cume, 24 × 32: boné vermelho, colete, mochila amarela. `view`: 0 de costas, 1 de frente. A brisa mexe a barra do colete."""
    skin = ramp("7c4030 b87050 e8a880 fcd0a8 ffe8cc")
    jean = ramp("182848 284878 4070a8 6c9ccc a8cce8")
    black = ramp("18141c 2c2834 484250 6c6474 9890a0")
    x0 = 12
    a.shadow(x0 + 1, 30, 9, 2.6, 120)
    for s in (-1, 1): # pernas
        a.box(x0 + (-5 if s < 0 else 1), 22, x0 + (-2 if s < 0 else 4), 28, jean, 2.3)
        a.box(x0 + (-5 if s < 0 else 1), 28, x0 + (-2 if s < 0 else 4), 29, RED, 2.2)
    a.box(x0 - 6, 14, x0 + 5, 22, RED, 2.5) # colete
    a.box(x0 - 8, 15, x0 - 6, 21, black, 2.4)
    a.box(x0 + 5, 15, x0 + 7, 21, black, 2.0)
    a.put(x0 - 7, 22, skin[3])
    a.put(x0 + 6, 22, skin[2])
    if view == 0:
        a.box(x0 - 4, 13, x0 + 3, 21, CANVAS, 2.8) # mochila
        a.rect(x0 - 3, 17, x0 + 2, 17, CANVAS[1])
        a.put(x0 - 1, 19, INK)
        a.put(x0, 19, INK)
    else:
        a.box(x0 - 2, 14, x0 + 1, 21, black, 2.2)
        a.rect(x0 - 6, 21, x0 + 5, 21, CANVAS[2])
    if step: # a barra do colete ao vento
        a.box(x0 + 6, 19, x0 + 8, 22, RED, 2.0)
    a.ball(x0, 9, 7, 6, skin if view else BARK, 2.6) # cabeça
    if view == 0:
        a.rect(x0 - 5, 10, x0 + 4, 13, BARK[1])
        for q in range(-5, 5, 2):
            a.put(x0 + q, 14, BARK[1])
    else:
        for s in (-1, 1):
            a.rect(x0 + (-4 if s < 0 else 2), 9 if look == 0 else 10, x0 + (-3 if s < 0 else 3), 11, INK)
            a.put(x0 + s * 7 - (1 if s > 0 else 0), 10, BARK[1])
            a.put(x0 + s * 7 - (1 if s > 0 else 0), 11, BARK[1])
    a.poly([(x0 - 8, 8), (x0 - 7, 3), (x0 - 2, 0.6), (x0 + 3, 0.8), (x0 + 7, 4), (x0 + 8, 8)], RED, 2.9)
    if view == 1:
        a.rect(x0 - 3, 2, x0 + 2, 6, CAP[4])
        a.put(x0 - 1, 4, LEAF[2])
        a.put(x0, 4, LEAF[2])
        a.rect(x0 - 8, 7, x0 + 7, 8, RED[1])
        a.rect(x0 - 7, 8, x0 + 6, 8, INK)
    else:
        a.rect(x0 - 2, 5, x0 + 1, 7, INK)
        a.rect(x0 - 1, 5, x0, 6, BARK[1])
        a.rect(x0 - 8, 8, x0 + 7, 8, INK)
    a.put(x0 - 3, 1, CAP[4])
    a.put(x0 - 2, 0, CAP[4])


def paint_red():
    out = Image.new("RGBA", (120, 32), (0, 0, 0, 0))
    for i, args in enumerate(((0, 0), (0, 1), (1, 0), (1, 1), (1, 0, 1))):
        a = Art(24, 32)
        red(a, *args)
        out.paste(a.im, (i * 24, 0))
    out.save(os.path.join(ARENA, "red.png"))
    print("red", out.size)


if __name__ == "__main__":
    todo = sys.argv[1:] or ["house", "pieces", "moves", "red"]
    os.makedirs(ARENA, exist_ok=True)
    for name in todo:
        globals()["paint_" + name]()
