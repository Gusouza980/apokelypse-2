#!/usr/bin/env python3
"""Arte do recinto do raro gigante, final da Zona Safari (plano docs/plans/2026-12-22-kanto-mapas-secretos.md, S2v).

Curral no meio da savana: terra pisada com marcas de casco, capim ralo, cerca de troncos na borda e a savana por trás. Tudo em
pixels de arte (1 = 2 px de mundo), com o pé no centro da arena. Lê raio e rochas de data/legend_finales.json e recorta
árvores, capim e porteira de assets/maps/safari.png (tools/paint_safari.gd), para o recinto ter a mesma mão do mapa.
Uso: python3 tools/paint_paddock_arena.py [--preview pasta] e depois godot --headless --path . --import
Saída em assets/arena/paddock/:
- floor.png  W x H: o chão e tudo que fica atrás de quem anda (cerca do norte, savana);
- fence.png  a cerca do sul, na frente de quem anda (scripts/paddock_arena_art.gd põe no lugar);
- rock.png   8 quadros de 64 x 72 da rocha: 0 livre, 1 a 3 a batida, 4 e 5 caída soltando pó, 6 descansando, 7 voltando;
- card.png   320 x 180: o fundo de savana do cartão (scripts/intro_paddock.gd).
"""
import json
import math
import os
import sys
from multiprocessing import Pool

from PIL import Image

W, H = 1216, 976
CX, CY = W // 2, H // 2
RF = 313.0  # pé da cerca
OUT = "assets/arena/paddock"
INK = (29, 18, 17)
EARTH = [(84, 50, 36), (104, 63, 43), (124, 78, 52), (145, 95, 62), (171, 119, 80)]
STRAW = [(107, 81, 35), (142, 109, 46), (173, 136, 56), (200, 161, 72), (228, 194, 104)]
WOOD = [(58, 36, 28), (92, 60, 42), (128, 88, 58), (164, 120, 80), (200, 158, 108)]
ROCK = [(52, 38, 40), (80, 60, 58), (112, 86, 79), (146, 115, 101), (181, 149, 126), (216, 187, 155)]
DULL = [(44, 38, 40), (66, 57, 57), (88, 77, 74), (110, 98, 92), (132, 119, 110), (152, 139, 128)]
SHADOW = (0.62, 0.55, 0.66)
_B = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]


def bayer(x, y):
    return _B[y & 3][x & 3] / 16.0 + 1 / 32


def h2(x, y, s):
    h = ((int(x) * 374761393) ^ (int(y) * 668265263) ^ (s * 2246822519)) & 0xFFFFFFFF
    h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
    return (h ^ (h >> 16)) / 4294967296.0


def noise(x, y, s):
    ix, iy = math.floor(x), math.floor(y)
    fx, fy = x - ix, y - iy
    ux, uy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    a, b, c, d = h2(ix, iy, s), h2(ix + 1, iy, s), h2(ix, iy + 1, s), h2(ix + 1, iy + 1, s)
    return (a + (b - a) * ux) * (1 - uy) + (c + (d - c) * ux) * uy


def fbm(x, y, s):
    return noise(x, y, s) * 0.65 + noise(x * 2.13 + 17, y * 2.13 - 9, s + 1) * 0.35


class Rnd:
    """Sorteio reproduzível em sequência."""

    def __init__(self, seed):
        self.s, self.k = seed, 0

    def __call__(self, a=0.0, b=1.0):
        self.k += 1
        return a + (b - a) * h2(self.k, self.k * 7 + 3, self.s)


class Buf:
    """Imagem em listas de [r, g, b, a], com a cor em float para sombra e mistura."""

    def __init__(self, w, h, col=(0, 0, 0, 0)):
        self.w, self.h = w, h
        self.p = [[list(col) for _ in range(w)] for _ in range(h)]

    def has(self, x, y):
        return 0 <= x < self.w and 0 <= y < self.h

    def set(self, x, y, col):
        x, y = int(x), int(y)
        if self.has(x, y):
            self.p[y][x] = [col[0], col[1], col[2], 255]

    def mul(self, x, y, f):
        x, y = int(x), int(y)
        if self.has(x, y):
            q = self.p[y][x]
            q[0] *= f[0]; q[1] *= f[1]; q[2] *= f[2]

    def mix(self, x, y, col, k):
        x, y = int(x), int(y)
        if self.has(x, y):
            q = self.p[y][x]
            for i in range(3):
                q[i] += (col[i] - q[i]) * k

    def alpha(self, x, y):
        return self.p[int(y)][int(x)][3] if self.has(int(x), int(y)) else 0


def pick(ramp, i):
    return ramp[max(0, min(len(ramp) - 1, math.floor(i)))]


# ------------------------------------------------------------------------------------------------ chão

def straw_at(x, y):
    lean = x + (y >> 1)
    st = fbm((x + y * 0.35) / 46.0, (y + h2(lean, 3, 6) * 7) / 26.0, 1) * 3.2 - 0.35
    off = math.floor(h2(lean, 7, 3) * 6)
    cy = (y + off) // 6
    k = y + off - cy * 6
    if h2(lean, cy, 4) < 0.10 + 0.24 * noise(x / 19.0, y / 19.0, 7):
        st += 1.7 if k == 0 else (1.0 if k < 3 else (-1.0 if k == 5 else 0.0))
    return pick(STRAW, st), h2(lean, cy, 43)


def ground_px(X, Y):
    x, y = X - CX, Y - CY
    r = math.hypot(x, y)
    b = bayer(X, Y)
    rag = noise(X / 7.0, Y / 7.0, 30) * 0.6 + noise(X / 2.6, Y / 2.6, 31) * 0.4 - 0.5
    gate = abs(x + 9 * math.sin(y / 38.0)) < 24 + rag * 14 and y < 0
    if r + rag * 9 > RF + 5 and not gate:
        return straw_at(X, Y)[0]
    ang = math.atan2(y, x)
    # Terra pisada: placas largas de poeira; a volta junto da cerca e o meio são os mais gastos.
    lap = math.exp(-((r - 262 + 10 * math.sin(ang * 3 + 1)) / 22.0) ** 2)
    tone = fbm(X / 34.0, Y / 22.0, 10) * 2.5 - 0.35 + lap * 0.75 + math.exp(-(r / 120.0) ** 2) * 0.35 + (b - 0.5) * 0.5
    tone += (h2(X >> 1, Y >> 1, 11) - 0.5) * 0.45
    if r > 190:  # riscos finos em arco, do bicho que anda em volta da cerca
        q = math.floor(r / 2.0)
        arc = h2(q, math.floor(ang * r / 26.0 + h2(q, 0, 13) * 9), 12)
        tone += 0.9 if arc < 0.055 else (-0.9 if arc > 0.94 else 0.0)
    col = EARTH[max(0, min(3, math.floor(tone + 0.6)))]
    if noise(X / 60.0, Y / 60.0, 22) > 0.56:  # rachas curtas do chão seco
        if abs(noise(X / 19.0, Y / 13.0, 21) - 0.5) < 0.012:
            col = EARTH[0]
        elif abs(noise(X / 19.0, (Y - 1) / 13.0, 21) - 0.5) < 0.012:
            col = EARTH[3]
    if h2(X >> 2, Y >> 2, 14) < 0.022 and 1 <= (X & 3) <= 2:  # pedrisco
        col = EARTH[4] if (Y & 3) == 1 else (EARTH[0] if (Y & 3) == 2 else col)
    thin = fbm(X / 30.0, Y / 20.0, 41) + rag * 0.35 + max(-0.4, min(0.34, (r - 210) / 260.0)) - 0.42 * lap
    if thin > 0.80:  # capim ralo
        s, k = straw_at(X, Y)
        if k < 0.55:
            col = tuple(c * 0.86 for c in s)
        elif b > 0.6:
            col = EARTH[3]
    return col


def ground_row(Y):
    return [list(ground_px(X, Y)) + [255] for X in range(W)]


def ground():
    img = Buf(1, 1)
    img.w, img.h = W, H
    with Pool() as pool:
        img.p = pool.map(ground_row, range(H), 16)
    return img


def blend_shadow(img, cx, cy, rx, ry):
    for y in range(int(cy - ry) - 2, int(cy + ry) + 3):
        for x in range(int(cx - rx) - 2, int(cx + rx) + 3):
            if ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 + (bayer(x, y) - 0.5) * 0.34 < 0.92:
                img.mul(x, y, SHADOW)


def hoof(img, x, y, a, k=1.0):
    """Casco fendido: duas gotas lado a lado apontadas para `a`, com o lábio de terra empurrado atrás."""
    ca, sa = math.cos(a), math.sin(a)
    for j in range(-5, 6):
        for i in range(-5, 6):
            u, v = i * ca + j * sa, -i * sa + j * ca
            w = abs(v)
            if -3.4 < u < 3.4 and 0.6 < w < 2.7 - max(0.0, u) * 0.45:
                img.mix(x + i, y + j, [c * (0.80 if u > -1.5 else 0.95) for c in EARTH[0]], k)
            elif -4.6 < u <= -3.4 and w < 2.6:
                img.mix(x + i, y + j, EARTH[4], 0.4)


def tracks(img):
    rnd = Rnd(501)
    # Voltas na cerca: passadas em pares, sempre no mesmo sentido.
    for lap in range(5):
        rr = 236 + lap * 13
        a = rnd(0, 6.28)
        for k in range(int(rnd(16, 34))):
            a += 13.0 / rr
            side = 4 if k % 2 == 0 else -4
            hoof(img, CX + math.cos(a) * (rr + side), CY + math.sin(a) * (rr + side), a + math.pi / 2 + rnd(-0.2, 0.2), 0.85)
    # Arrancadas do meio para as rochas.
    for p in ROCKS:
        d = math.hypot(*p)
        a = math.atan2(p[1], p[0]) + rnd(-0.18, 0.18)
        s = rnd(40, 90)
        while s < d - 26:
            side = 5 if int(s) % 2 == 0 else -5
            q = (CX + math.cos(a) * s - math.sin(a) * side, CY + math.sin(a) * s + math.cos(a) * side)
            hoof(img, q[0], q[1], a + rnd(-0.15, 0.15), 0.8)
            s += rnd(11, 17)
    for k in range(70):
        a, rr = rnd(0, 6.28), 250 * math.sqrt(rnd())
        hoof(img, CX + math.cos(a) * rr, CY + math.sin(a) * rr, rnd(0, 6.28), 0.55)
    # Raspadas de pata: três sulcos paralelos, com a terra jogada para trás.
    for k in range(16):
        a, rr, t = rnd(0, 6.28), rnd(60, 250), rnd(0, 6.28)
        x0, y0 = CX + math.cos(a) * rr, CY + math.sin(a) * rr
        for g in range(3):
            for s in range(int(rnd(12, 20))):
                bend = t + s * 0.025
                x = x0 + math.cos(bend) * s - math.sin(t) * (g - 1) * 4
                y = y0 + (math.sin(bend) * s + math.cos(t) * (g - 1) * 4) * 0.8
                img.set(x, y, EARTH[0])
                if s % 3 != 0:
                    img.set(x, y + 1, EARTH[3])


# ------------------------------------------------------------------------------------------------ peças do atlas do mapa

SAFARI = Image.open("assets/maps/safari.png").convert("RGBA")
NAMES = {"acacia": 0, "twin": 1, "young": 2, "dead": 3, "termite": 4, "thorn": 5, "tower": 6, "gate": 7, "log": 13, "rocks": 14, "bush": 15}
FIG = {"baobab": 9, "tent": 10, "jeep": 11, "windpump": 12, "kopje": 13}


def cell(name):
    if name in NAMES:
        i, y0 = NAMES[name], 0
    else:
        i, y0 = FIG[name], 384
    return SAFARI.crop((i % 4 * 96, y0 + i // 4 * 80, i % 4 * 96 + 96, y0 + i // 4 * 80 + 80))


def grass(i):
    return SAFARI.crop((i * 32, 320, i * 32 + 32, 352))


def paste(img, art, x, y, foot, flip=False, tint=(1, 1, 1), hard=False):
    x0, y0 = int(x) - (art.width - 1 - foot[0] if flip else foot[0]), int(y) - foot[1]
    px = art.load()
    for j in range(art.height):
        for i in range(art.width):
            q = px[art.width - 1 - i if flip else i, j]
            if q[3] == 0 or (hard and q[3] < 200):
                continue
            col = (q[0] * tint[0], q[1] * tint[1], q[2] * tint[2])
            if q[3] > 250 or hard:
                img.set(x0 + i, y0 + j, col)
            else:
                img.mix(x0 + i, y0 + j, col, q[3] / 255.0)


# ------------------------------------------------------------------------------------------------ cerca

def solid(img, x, y, col):
    img.set(x, y, col)


def rail(img, a, b, seed):
    """Tronco de 3 px de grossura mais contorno, levemente torto."""
    n = int(max(abs(b[0] - a[0]), abs(b[1] - a[1]))) + 1
    steep = abs(b[1] - a[1]) > abs(b[0] - a[0])
    sag = (float(h2(seed, 3, 77)) - 0.5) * 3
    pts = [(a[0] + (b[0] - a[0]) * k / n, a[1] + (b[1] - a[1]) * k / n + sag * math.sin(math.pi * k / n)) for k in range(n + 1)]
    for x, y in pts:
        for o in (-2, 2):
            solid(img, x + (o if steep else 0), y + (0 if steep else o), INK)
    for k, (x, y) in enumerate(pts):
        grain = h2(k // 5, seed, 78) < 0.25
        for o, t in ((-1, 4), (0, 3), (1, 1)):
            solid(img, x + (o if steep else 0), y + (0 if steep else o), WOOD[max(0, t - (1 if grain else 0))])


def post(img, x, y, tall, seed):
    x, y = int(x), int(y)
    for j in range(tall + 1):
        for i in range(-3, 4):
            edge = abs(i) == 3 or j == tall
            if j == tall and abs(i) == 3:
                continue
            t = {-2: 3, -1: 4, 0: 3, 1: 2, 2: 1}.get(i, 0)
            if j >= tall - 2:
                t = 4 if i < 1 else 3
            elif h2(i, (y - j) // 4, seed) < 0.18:
                t = max(0, t - 1)
            solid(img, x + i, y - j, INK if edge else WOOD[t])
    if h2(seed, 1, 91) < 0.5:  # corda amarrando o tronco
        for i in range(-2, 3):
            solid(img, x + i, y - tall + 6, (212, 176, 84))
            solid(img, x + i, y - tall + 7, (150, 112, 48))
    rnd = Rnd(seed + 900)
    for k in range(5):
        gx, gh = x + int(rnd(-5, 6)), int(rnd(2, 5))
        for j in range(gh):
            solid(img, gx, y - j + 1, STRAW[4 if j == gh - 1 else 2])


def fence_posts():
    n = 92
    out = []
    for k in range(n):
        a = math.tau * (k + 0.5) / n
        x, y = CX + math.cos(a) * RF, CY + math.sin(a) * RF
        if y < CY and abs(x - CX) < 36:
            continue
        out.append((x, y, 21 + int(h2(k, 0, 71) * 4), k))
    return out, n


def fence(back, front):
    posts, n = fence_posts()
    by_k = {p[3]: p for p in posts}
    jobs = []
    for p in posts:
        q = by_k.get((p[3] + 1) % n)
        jobs.append((p[1] + 0.5, "post", p))
        if q is not None:
            jobs.append((min(p[1], q[1]), "rail", p, q))
    for p in posts:  # sombra dos postes, para baixo e à direita
        for s in range(13):
            for i in range(-2, 3):
                back.mul(int(p[0]) + i + s, int(p[1]) + 1 + s // 2, SHADOW)
    for j in sorted(jobs, key=lambda v: (v[0], v[1])):
        img = front if j[0] > CY + 30 else back
        if j[1] == "post":
            post(img, j[2][0], j[2][1], j[2][2], j[2][3])
        else:
            p, q = j[2], j[3]
            for lvl, s in ((8, 1), (16, 2)):
                rail(img, (p[0], p[1] - lvl), (q[0], q[1] - lvl), p[3] * 3 + s)


# ------------------------------------------------------------------------------------------------ savana em volta

def savanna(img):
    rnd = Rnd(77)
    jobs = []

    def clear(x, y, r):
        return all((x - j[1]) ** 2 + ((y - j[2]) * 1.5) ** 2 > r * r for j in jobs if j[0] != "g")

    landmarks = [("tower", -232, -286), ("baobab", 268, -300), ("kopje", -424, -120), ("windpump", 420, -150), ("tent", 430, 160), ("jeep", -430, 150),
                 ("twin", -110, -372), ("acacia", 126, -386), ("acacia", -352, -262), ("twin", 382, -268), ("termite", 338, -196), ("thorn", -372, -40), ("dead", 386, 30)]
    for name, x, y in landmarks:
        jobs.append((name, CX + x, CY + y, x < 0))
    for k in range(900):
        x, y = rnd(0, W), rnd(0, H + 40)
        dx, dy = x - CX, y - CY
        r = math.hypot(dx, dy)
        room = 26 if dy < 0 else 34 + 40 * max(0.0, dy / max(r, 1))
        if r < RF + room or (abs(dx) < 46 and dy < 0) or not clear(x, y, 66):
            continue
        name = ["acacia", "twin", "young", "acacia", "thorn", "termite", "bush", "rocks", "twin"][int(rnd(0, 8.99))]
        jobs.append((name, x, y, rnd() < 0.5))
    patch = lambda x, y: noise(x / 58.0, y / 40.0, 61)
    for gy in range(0, H + 30, 9):
        for gx in range(0, W + 20, 22):
            x, y = gx + rnd(-8, 8), gy + rnd(-3, 3)
            dx, dy = x - CX, y - CY
            r = math.hypot(dx, dy)
            room = 7 if dy < 60 else 12 + 20 * max(0.0, dy / max(r, 1))
            if r < RF + room or (abs(dx) < 34 and dy < 0):
                continue
            if any(j[0] in FIG or j[0] == 'tower' for j in jobs if j[0] != 'g' and abs(x - j[1]) < 40 and -4 < y - j[2] < 30):
                continue
            p = patch(x, y)
            if p > 0.50:
                jobs.append(("g", x, y, int(rnd(0, 4.99))))
            elif p > 0.42:
                jobs.append(("g", x, y, 5 + int(rnd(0, 1.99))))
            elif rnd() < 0.10:
                jobs.append(("g", x, y, 7 + int(rnd(0, 2.99))))
    for j in sorted(jobs, key=lambda v: v[2]):
        if j[0] == "g":
            paste(img, grass(j[3]), j[1], j[2], (16, 31), int(j[1]) % 2 == 0, (0.84, 0.82, 0.84))
        else:
            paste(img, cell(j[0]), j[1], j[2], (48, 58), j[3] and j[0] not in ("tower", "jeep"))


def tufts(img):
    """Capim ralo de dentro: tufos baixos, soltos, mais juntos perto da cerca; e o pé das rochas."""
    rnd = Rnd(207)
    jobs = []
    for k in range(420):
        a, rr = rnd(0, 6.28), 300 * math.sqrt(rnd())
        x, y = math.cos(a) * rr, math.sin(a) * rr
        if rnd() > max(0.05, (rr - 150) / 210.0) or abs(rr - 262) < 14 and rnd() < 0.7:
            continue
        jobs.append((x, y, 8 + int(rnd(0, 1.99))))
    for p in ROCKS:
        for k in range(9):
            a = rnd(0, 6.28)
            jobs.append((p[0] + math.cos(a) * rnd(19, 30), p[1] + 6 + math.sin(a) * rnd(13, 20), 8 + int(rnd(0, 1.99))))
    for x, y, i in sorted(jobs, key=lambda v: v[1]):
        blend_shadow(img, CX + x + 3, CY + y + 1, 7, 2.5)
        paste(img, grass(i), CX + x, CY + y, (16, 31), int(x) % 2 == 0)


# ------------------------------------------------------------------------------------------------ rocha

def boulder(img, cx, cy, rx, ry, seed, ramp, cut=None):
    """Pedra redonda de arenito: luz de cima à esquerda, camadas deitadas, contorno de 1 px. `cut`: (x, lado) parte a pedra."""
    def inside(x, y):
        u, v = (x - cx) / rx, (y - cy) / ry
        a = math.atan2(v, u)
        d = (abs(u) ** 2.5 + abs(v) ** 2.5) ** 0.4 / (1.0 + 0.07 * math.sin(a * 3 + seed) + 0.05 * math.sin(a * 5 + seed * 2.3))
        if cut is not None and (x - cut[0] + (1.2 if (y // 2) % 2 == 0 else -1.2)) * cut[1] <= 0:
            return 9.0
        return d

    for y in range(int(cy - ry) - 2, int(cy + ry) + 3):
        for x in range(int(cx - rx) - 2, int(cx + rx) + 3):
            d = inside(x, y)
            if d >= 1.0:
                continue
            if max(inside(x + 1, y), inside(x - 1, y), inside(x, y + 1), inside(x, y - 1)) >= 1.0:
                img.set(x, y, INK)
                continue
            lum = -(x - cx) / rx * 0.42 - (y - cy) / ry * 0.72 + math.sqrt(1 - d * d) * 0.42
            layer = (noise(x / 13.0, y / 2.6, seed) - 0.5) * 0.36 + (noise(x / 4.0, y / 4.0, seed + 5) - 0.5) * 0.24
            img.set(x, y, pick(ramp, (lum + layer) * 2.6 + 2.35 + (bayer(x, y) - 0.5) * 0.45))


def crackline(img, pts, col, side=None):
    for (ax, ay), (bx, by) in zip(pts, pts[1:]):
        n = max(abs(bx - ax), abs(by - ay), 1)
        for k in range(int(n) + 1):
            x, y = round(ax + (bx - ax) * k / n), round(ay + (by - ay) * k / n)
            if img.alpha(x, y) > 0:
                solid(img, x, y, col)
                if side is not None and img.alpha(x + 1, y) > 0:
                    solid(img, x + 1, y, side)


def puff(img, x, y, r, seed):
    """Nuvem de pó: três bolas juntas, luz de cima à esquerda, base escura e borda recortada."""
    tones = [(140, 102, 74), (184, 146, 108), (218, 186, 146), (240, 216, 178)]
    rnd = Rnd(int(seed * 10) + 3)
    balls = [(0, 0, r * 0.72), (-r * 0.55, r * 0.22, r * rnd(0.40, 0.55)), (r * 0.55, r * 0.18, r * rnd(0.42, 0.58)), (rnd(-0.3, 0.3) * r, -r * 0.5, r * 0.45)]
    for j in range(-int(r) - 2, int(r) + 3):
        for i in range(-int(r) - 3, int(r) + 4):
            best = None
            for bx, by, br in balls:
                d = math.hypot(i - bx, j - by)
                if d <= br:
                    t = 1.9 - ((i - bx) * 0.7 + (j - by) * 1.2) / max(br, 1) * 1.2
                    best = t if best is None else max(best, t)
            if best is not None and img.has(int(x) + i, int(y) + j):
                img.set(int(x) + i, int(y) + j, pick(tones, best + (bayer(int(x) + i, int(y) + j) - 0.5) * 0.4))


def rocks():
    fw, fh, fx, fy = 64, 72, 32, 58
    sheet = Image.new("RGBA", (fw * 8, fh))
    hot = (255, 246, 214)

    def base_grass(im, seed, k=9):
        rnd = Rnd(seed)
        for _ in range(k):
            gx, gh = fx + int(rnd(-21, 21)), int(rnd(2, 6))
            gy = fy + (1 if abs(gx - fx) < 15 else -2)
            for j in range(gh):
                solid(im, gx + (1 if j > 2 else 0), gy - j, STRAW[4 if j == gh - 1 else (3 if j > 1 else 1)])

    for f in range(8):
        im = Buf(fw, fh)
        if f in (0, 1, 2, 7):
            sh = {1: 2, 2: 3}.get(f, 0)
            lift = {2: -5, 7: -6}.get(f, 0)
            boulder(im, fx + 10, fy - 9, 13, 10, 5, ROCK)
            boulder(im, fx - 6, fy - 11, 16, 12, 3, ROCK)
            boulder(im, fx - 3 + sh, fy - 26 + (lift // 2), 17, 7.5, 8, ROCK)
            boulder(im, fx + 3 + sh * 2, fy - 40 + lift, 12, 8.5, 14, ROCK)
            if f in (0, 7):
                for x, y in ((-12, -17), (-11, -17), (-10, -16), (-12, -29), (-11, -29), (0, -44), (1, -44), (1, -43)):  # líquen
                    solid(im, fx + x, fy + y, (206, 146, 62))
            if f == 1:
                crackline(im, [(fx - 4, fy - 46), (fx - 1, fy - 38), (fx - 6, fy - 30), (fx + 2, fy - 22), (fx - 3, fy - 12), (fx + 1, fy - 2)], hot, INK)
                crackline(im, [(fx - 6, fy - 30), (fx - 12, fy - 26)], hot)
                crackline(im, [(fx + 2, fy - 22), (fx + 12, fy - 14)], hot)
            if f == 2:
                crackline(im, [(fx, fy - 38), (fx - 5, fy - 29), (fx + 2, fy - 20), (fx - 3, fy - 10), (fx, fy - 2)], INK, ROCK[5])
            base_grass(im, 31)
        else:
            ramp = ROCK if f == 3 else DULL
            # A de cima no chão, a do meio partida em duas metades caídas, a de baixo rachada de fora a fora.
            boulder(im, fx - 1, fy - 9, 19, 10, 3, ramp)
            crackline(im, [(fx - 3, fy - 19), (fx + 1, fy - 14), (fx - 4, fy - 9), (fx + 1, fy - 5), (fx - 1, fy)], INK, ramp[4])
            crackline(im, [(fx + 1, fy - 14), (fx + 9, fy - 11), (fx + 13, fy - 5)], INK, ramp[4])
            crackline(im, [(fx - 4, fy - 9), (fx - 13, fy - 7)], INK)
            boulder(im, fx - 13, fy - 15, 10, 7, 8, ramp, cut=(fx - 8, -1))
            boulder(im, fx + 14, fy - 5, 9, 7, 9, ramp, cut=(fx + 9, 1))
            boulder(im, fx + 3, fy + 3, 7, 4.6, 13, ramp)
            rnd = Rnd(91)
            for k in range(11):  # cacos em volta
                x, y = fx + int(rnd(-27, 27)), fy + int(rnd(1, 9))
                for i in range(int(rnd(2, 4))):
                    solid(im, x + i, y, ramp[4])
                    solid(im, x + i, y + 1, INK)
        clouds = {1: [(-22, -3, 5), (22, -2, 5)], 2: [(-24, -5, 8), (24, -4, 8), (12, -42, 5), (-12, -30, 4)],
                  3: [(-25, -7, 10), (25, -6, 10), (-10, -22, 8), (12, -26, 9), (0, -36, 6), (0, 3, 6)],
                  4: [(-21, -14, 6), (9, -24, 6), (-3, -36, 4), (24, -9, 5)], 5: [(-23, -20, 5), (11, -31, 5), (-1, -45, 3), (25, -16, 4), (2, -17, 5)],
                  7: [(-20, -1, 6), (20, 0, 6), (0, 3, 5)]}.get(f, [])
        for k, (x, y, r) in enumerate(clouds):
            puff(im, fx + x, fy + y, r, k * 1.7 + f)
        if f in (1, 2):
            rnd = Rnd(40 + f)
            for k in range(12):
                x, y = fx + int(rnd(-30, 30)), fy - int(rnd(6, 48))
                for i in range(2):
                    for j in range(2):
                        solid(im, x + i, y + j, ROCK[5] if j == 0 else ROCK[2])
        sheet.paste(image(im), (f * fw, 0))
    return sheet


# ------------------------------------------------------------------------------------------------ cartão

def card():
    """Fim de tarde na savana: céu em faixas, serra, sol baixo, acácias em contraluz e o capim da frente."""
    w, h = 320, 180
    img = Buf(w, h)
    sky = [(70, 38, 58), (112, 52, 62), (164, 76, 58), (212, 116, 62), (240, 164, 84), (250, 206, 126)]
    for y in range(h):
        for x in range(w):
            b = bayer(x, y)
            col = pick(sky, y / 112.0 * 5.4 + (b - 0.5) * 0.9)
            d = math.hypot(x - 82, y - 92)
            if d < 46 + b * 5:
                col = (255, 236, 178) if d < 31 else (252, 214, 134)
            for s, y0, amp, hill in ((3, 98, 16, (142, 72, 70)), (5, 108, 12, (112, 58, 54))):
                if y > y0 - noise(x / 36.0, 0.5, s) * amp:
                    col = hill
            if y > 113 + noise(x / 9.0, 0.5, 8) * 3:
                q = pick(STRAW, fbm(x / 40.0, y / 9.0, 1) * 3 + (y - 112) / 40.0 - 0.6 + (b - 0.5) * 0.5)
                col = (q[0] * 0.82, q[1] * 0.70, q[2] * 0.72)
            img.set(x, y, col)
    for n, x, y in [("acacia", 210, 119), ("young", 142, 118), ("acacia", 40, 122), ("twin", 268, 126), ("tower", 306, 131)]:
        paste(img, cell(n), x, y, (48, 58), False, (0.42, 0.32, 0.40), True)
    rnd = Rnd(12)
    for y in range(136, 214, 5):
        k = 1.0 - (y - 136) / 78.0 * 0.62
        for x in range(-4, w + 16, 15):
            paste(img, grass(int(rnd(0, 4.99))), x + rnd(-5, 5), y + rnd(-2, 2), (16, 31), rnd() < 0.5, (0.95 * k, 0.80 * k, 0.80 * k))
    return img


def image(b):
    im = Image.new("RGBA", (b.w, b.h))
    im.putdata([tuple(max(0, min(255, round(c))) for c in q) for row in b.p for q in row])
    return im


def save(im, path):
    im.save(path, optimize=True)
    print(path, im.width, im.height, os.path.getsize(path) // 1024, "KB")


arena = json.load(open("data/legend_finales.json"))["leaders"]["safari_zone"]["arena"]
ROCKS = [((p[0] + 0.5) * 16, (p[1] + 0.5) * 16) for p in arena["pillars"]]


def main():
    os.makedirs(OUT, exist_ok=True)
    img = ground()
    tracks(img)
    for p in ROCKS:
        blend_shadow(img, CX + p[0] + 8, CY + p[1] + 14, 28, 10)
    tufts(img)
    savanna(img)
    front = Buf(W, H)
    fence(img, front)
    paste(img, cell("gate"), CX, CY - RF + 4, (48, 58))
    for lvl in (7, 14, 21):  # a porteira fechada: três troncos entre os esteios
        rail(img, (CX - 27, CY - RF + 2 - lvl), (CX + 27, CY - RF + 2 - lvl), 400 + lvl)
    back, front = image(img), image(front)
    box = front.getbbox()
    save(back.convert("RGB"), OUT + "/floor.png")
    print("fence.png: linha", box[1] - CY)
    save(front.crop((0, box[1], W, box[3])), OUT + "/fence.png")
    sheet = rocks()
    save(sheet, OUT + "/rock.png")
    save(image(card()).convert("RGB"), OUT + "/card.png")
    if "--preview" in sys.argv:
        out = sys.argv[sys.argv.index("--preview") + 1]
        full = back.copy()
        full.alpha_composite(front)
        for k, p in enumerate(ROCKS):
            f = [0, 3, 6, 0, 5, 0, 0, 0][k]
            full.alpha_composite(sheet.crop((f * 64, 0, f * 64 + 64, 72)), (int(CX + p[0] - 32), int(CY + p[1] + 16 - 58)))
        full.save(out + "/arena.png")
        full.crop((CX - 160, 120, CX + 290, 440)).resize((1350, 960), 0).save(out + "/arena_n.png")
        full.crop((CX - 100, 660, CX + 350, 976)).resize((1350, 948), 0).save(out + "/arena_s.png")
        bg = Image.new("RGBA", (512, 72), (124, 78, 52, 255))
        bg.alpha_composite(sheet)
        bg.resize((2048, 288), 0).save(out + "/rock.png")


if __name__ == "__main__":
    main()
