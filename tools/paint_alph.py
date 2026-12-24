#!/usr/bin/env python3
"""Arte das Ruínas de Alph (plano docs/plans/2026-12-24-johto.md, J3): o alfabeto Unown, as lajes de letra, as peças do salão, as
portas com mural, o obelisco e o brasão da arena, o núcleo do Enxame e o fundo do cartão. Tudo desenhado aqui, em px de arte
(1 px = 2 px de mundo), com luz de cima-esquerda. Só PIL.
Uso: python3 tools/paint_alph.py [gaze|glyphs|slab|pieces|door|arena|swarm|card]...; depois godot --headless --import
"""
import math
import os
import random
import sys
from PIL import Image, ImageDraw

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
MAPS, ARENA = os.path.join(ROOT, "assets/maps"), os.path.join(ROOT, "assets/arena/alph")


def rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


SAND = [rgb(c) for c in ("2a1a18", "4a3026", "6e4a34", "946a45", "b98c5a", "d8b27a", "f0d6a2")]
DUST = [rgb(c) for c in ("8f6a40", "b48b52", "d2ab6a", "ecce90")]
BLUE = [rgb(c) for c in ("0f1f46", "1f4fa8", "3f9cf0", "8fdcff", "eafcff")]
VIOLET = [rgb(c) for c in ("1c1030", "43246e", "7c46c0", "c08cff", "f2e0ff")]
INK = SAND[0]
BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]


def bayer(x, y):
    return (BAYER[y & 3][x & 3] + 0.5) / 16


def h2(x, y, s=0):
    h = (x * 374761393 ^ y * 668265263 ^ s * 2246822519) & 0xffffffff
    h = ((h ^ (h >> 13)) * 1274126177) & 0xffffffff
    return ((h ^ (h >> 16)) & 0xffffffff) / 4294967296


def noise(x, y, s=0):
    i, j = math.floor(x), math.floor(y)
    f, g = x - i, y - j
    f, g = f * f * (3 - 2 * f), g * g * (3 - 2 * g)
    a = h2(i, j, s) + (h2(i + 1, j, s) - h2(i, j, s)) * f
    b = h2(i, j + 1, s) + (h2(i + 1, j + 1, s) - h2(i, j + 1, s)) * f
    return a + (b - a) * g


def mask(size, draw, k=8, at=0.5):
    """Máscara nítida: desenha k vezes maior e corta no limiar. `draw(pen, k)`."""
    big = Image.new("L", (size[0] * k, size[1] * k), 0)
    draw(ImageDraw.Draw(big), k)
    return big.resize(size, Image.Resampling.BOX).point(lambda v: 255 if v > 255 * at else 0)


class Art:
    def __init__(self, w, h):
        self.im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        self.px = self.im.load()
        self.w, self.h = w, h

    def put(self, x, y, c, a=255):
        if 0 <= x < self.w and 0 <= y < self.h:
            self.px[x, y] = (c[0], c[1], c[2], a)

    def solid(self, x, y):
        return 0 <= x < self.w and 0 <= y < self.h and self.px[x, y][3] > 200

    def stone(self, m, ox, oy, tone, seed=0, ramp=SAND, rough=1.0):
        """Preenche a máscara `m` (em ox, oy) com pedra: `tone(x, y)` dá o tom contínuo (0 a 6); grão, mancha e pontilhado."""
        mp = m.load()
        for y in range(m.height):
            for x in range(m.width):
                if not mp[x, y]:
                    continue
                X, Y = ox + x, oy + y
                v = tone(x, y) + (noise(X / 7, Y / 4, seed) - 0.5) * 1.1 * rough + (h2(X >> 1, Y, seed + 3) - 0.5) * 0.5 * rough
                v += (bayer(X, Y) - 0.5) * 0.7
                self.put(X, Y, ramp[max(1, min(len(ramp) - 1, int(round(v))))])

    def outline(self, c=INK, y1=10 ** 6):
        """Contorno escuro por fora do que é sólido."""
        add = []
        for y in range(self.h):
            for x in range(self.w):
                if not self.solid(x, y) and y <= y1 and any(self.solid(x + a, y + b) for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    add.append((x, y))
        for x, y in add:
            self.put(x, y, c)

    def carve(self, m, ox, oy, deep=1, fill=None):
        """Sulco: fundo mais escuro, sombra na beira de cima-esquerda e fio de luz na de baixo-direita."""
        mp = m.load()
        g = lambda x, y: 0 <= x < m.width and 0 <= y < m.height and mp[x, y]
        for y in range(-1, m.height + 1):
            for x in range(-1, m.width + 1):
                X, Y = ox + x, oy + y
                if not self.solid(X, Y):
                    continue
                if g(x, y):
                    c = fill if fill else shade(self.px[X, Y], -deep)
                    if not (g(x - 1, y) and g(x, y - 1)):
                        c = shade(c, -1)
                    self.put(X, Y, c)
                elif g(x - 1, y - 1) or g(x, y - 1) or g(x - 1, y):
                    self.put(X, Y, shade(self.px[X, Y], 1))

    def raise_(self, m, ox, oy, up=1):
        """Relevo: corpo mais claro, fio de luz em cima-esquerda e sombra em baixo-direita."""
        mp = m.load()
        g = lambda x, y: 0 <= x < m.width and 0 <= y < m.height and mp[x, y]
        for y in range(m.height + 2):
            for x in range(m.width + 2):
                X, Y = ox + x, oy + y
                if not self.solid(X, Y):
                    continue
                if g(x, y):
                    c = shade(self.px[X, Y], up)
                    if not (g(x - 1, y) and g(x, y - 1)):
                        c = shade(c, 1)
                    elif not (g(x + 1, y) and g(x, y + 1)):
                        c = shade(c, -1)
                    self.put(X, Y, c)
                elif g(x - 1, y) or g(x, y - 1) or g(x - 1, y - 1) or g(x - 2, y - 2):
                    self.put(X, Y, shade(self.px[X, Y], -2))

    def shadow(self, cx, cy, rx, ry, a=108):
        """Sombra de contato: elipse para a direita, pontilhada na beira. Alfa baixo: o relevo não a conta como volume."""
        for y in range(int(cy - ry) - 2, int(cy + ry) + 3):
            for x in range(int(cx - rx) - 2, int(cx + rx) + 3):
                d = ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2
                if 0 <= x < self.w and 0 <= y < self.h and self.px[x, y][3] == 0 and d < 1.0 and (d < 0.62 or bayer(x, y) > (d - 0.62) / 0.38):
                    self.put(x, y, (30, 17, 20), a)

    def drift(self, x0, x1, y, seed, tall=5):
        """Areia encostada no pé: monte baixo com crista clara, por cima da pedra."""
        n = x1 - x0
        for x in range(x0, x1):
            u = (x - x0) / n
            top = tall * math.sin(math.pi * u) ** 0.7 * (0.55 + 0.75 * noise(x / 7, seed, 5))
            low = 2.4 * math.sin(math.pi * u) ** 0.5 * (0.5 + noise(x / 5, seed, 6))
            for d in range(-int(top), int(low) + 1):
                t = 2.4 - (d + top) * 0.32 + (bayer(x, y + d) - 0.5)
                self.put(x, y + d, DUST[3 if d == -int(top) and top > 1 else max(0, min(2, int(round(t))))])

    def crumbs(self, x0, x1, y0, y1, n, seed):
        rnd = random.Random(seed)
        for _ in range(n):
            x, y = rnd.randint(x0, x1), rnd.randint(y0, y1)
            w = rnd.choice((1, 2, 2, 3))
            for i in range(w):
                self.put(x + i, y, SAND[5 if i == 0 else 4])
                self.put(x + i, y + 1, SAND[2])
            self.put(x + w, y + 1, INK, 120)


def shade(c, d):
    """Sobe ou desce `d` tons na rampa mais próxima."""
    ramp = min((SAND, DUST, BLUE, VIOLET), key=lambda r: min(dist(c, q) for q in r))
    i = min(range(len(ramp)), key=lambda k: dist(c, ramp[k]))
    return ramp[max(0, min(len(ramp) - 1, i + d))]


def dist(a, b):
    return sum((a[i] - b[i]) ** 2 for i in range(3))


# ---------------------------------------------------------------- alfabeto

# Traços em grade de 24 × 24 e o olho (cx, cy, raio). Cada letra é um corpo de linha com um olho só, como nas ruínas.
GLYPHS = {
    "A": ([[(12, 1), (12, 6)], [(9, 14), (6, 21), (2, 21)], [(15, 14), (18, 21), (22, 21)]], (12, 10, 5)),
    "B": ([[(6, 2), (6, 22)], [(6, 2), (14, 2), (18, 5)], [(6, 22), (14, 22), (18, 19)], [(4, 12), (8, 12)]], (13, 12, 5)),
    "C": ([[(20, 6), (17, 2), (10, 2), (5, 7)], [(5, 17), (10, 22), (17, 22), (20, 18)]], (7, 12, 5)),
    "D": ([[(4, 2), (4, 22)], [(4, 2), (12, 3), (17, 7)], [(4, 22), (12, 21), (17, 17)]], (15, 12, 5)),
    "E": ([[(7, 8), (9, 3), (21, 3)], [(13, 12), (20, 12)], [(7, 16), (9, 21), (21, 21)]], (8, 12, 5)),
    "F": ([[(7, 6), (9, 2), (21, 2)], [(13, 10), (19, 11)], [(8, 15), (8, 23)]], (8, 10, 5)),
    "G": ([[(20, 6), (16, 2), (9, 2), (4, 7), (3, 14), (6, 20), (11, 22)], [(20, 15), (22, 15), (22, 22)]], (15, 15, 5)),
    "H": ([[(3, 2), (3, 22)], [(21, 2), (21, 22)], [(3, 12), (7, 12)], [(17, 12), (21, 12)]], (12, 12, 5)),
    "I": ([[(12, 7), (12, 2)], [(8, 2), (16, 2)], [(12, 17), (12, 22)], [(8, 22), (16, 22)]], (12, 12, 5)),
    "J": ([[(11, 2), (21, 2)], [(16, 13), (16, 18), (12, 22), (6, 21), (3, 17)]], (16, 8, 5)),
    "K": ([[(4, 2), (4, 22)], [(14, 9), (21, 2)], [(14, 15), (21, 22)]], (10, 12, 5)),
    "L": ([[(8, 11), (8, 21), (20, 21), (20, 17)]], (8, 7, 5)),
    "M": ([[(8, 8), (3, 3), (3, 22)], [(16, 8), (21, 3), (21, 22)], [(12, 16), (12, 19)]], (12, 11, 5)),
    "N": ([[(3, 22), (3, 3), (9, 9)], [(15, 15), (21, 21), (21, 2)]], (12, 12, 5)),
    "O": ([[(12, 1), (19, 4), (23, 12), (19, 20), (12, 23), (5, 20), (1, 12), (5, 4), (12, 1)]], (12, 12, 5)),
    "P": ([[(5, 2), (5, 23)], [(5, 2), (13, 2)], [(5, 14), (12, 14)]], (15, 8, 5)),
    "Q": ([[(10, 1), (17, 4), (20, 10), (17, 16), (10, 19), (3, 16), (1, 10), (3, 4), (10, 1)], [(16, 16), (22, 23)]], (10, 10, 4)),
    "R": ([[(5, 2), (5, 23)], [(5, 2), (12, 2)], [(13, 13), (20, 23)], [(5, 13), (10, 13)]], (14, 8, 5)),
    "S": ([[(20, 6), (17, 2), (8, 2), (4, 6), (8, 10)], [(16, 14), (20, 18), (16, 22), (7, 22), (4, 18)]], (12, 12, 5)),
    "T": ([[(2, 6), (2, 2), (22, 2), (22, 6)], [(12, 15), (12, 23)]], (12, 10, 5)),
    "U": ([[(3, 1), (3, 12), (7, 17)], [(21, 1), (21, 12), (17, 17)]], (12, 17, 5)),
    "V": ([[(2, 2), (8, 14)], [(22, 2), (16, 14)]], (12, 18, 5)),
    "W": ([[(2, 2), (3, 19), (8, 16)], [(22, 2), (21, 19), (16, 16)], [(12, 8), (12, 4)]], (12, 13, 5)),
    "X": ([[(2, 2), (8, 8)], [(22, 2), (16, 8)], [(2, 22), (8, 16)], [(22, 22), (16, 16)]], (12, 12, 5)),
    "Y": ([[(2, 1), (8, 6)], [(22, 1), (16, 6)], [(12, 14), (12, 23)]], (12, 9, 5)),
    "Z": ([[(3, 6), (3, 2), (20, 2), (15, 8)], [(9, 16), (4, 22), (21, 22), (21, 18)]], (12, 12, 5)),
}
LETTERS = "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
CELL = 32


def glyph(ch, size=CELL, fat=3.0):
    """Corpo, branco do olho e pupila da letra, em máscaras size × size."""
    lines, (ex, ey, er) = GLYPHS[ch]
    k0 = size / CELL
    off, s = 4 * k0, k0
    p = lambda q, k: ((q[0] * s + off) * k, (q[1] * s + off) * k)

    def body(pen, k):
        w = fat * k0 * k
        for ln in lines:
            pts = [p(q, k) for q in ln]
            pen.line(pts, fill=255, width=int(w), joint="curve")
            for x, y in pts:
                pen.ellipse((x - w / 2, y - w / 2, x + w / 2, y + w / 2), fill=255)
        x, y = p((ex, ey), k)
        r = (er + 0.9) * s * k
        pen.ellipse((x - r, y - r, x + r, y + r), fill=255)

    def disc(rad):
        def go(pen, k):
            x, y = p((ex, ey), k)
            r = rad * s * k
            pen.ellipse((x - r, y - r, x + r, y + r), fill=255)
        return go
    return mask((size, size), body), mask((size, size), disc(er - 1.3)), mask((size, size), disc(1.7))


# Linhas da folha de letras: entalhada na pedra, acesa (jogador), apagada (gasta), maldita, Unown vivo, Unown piscando, sombra.
ROWS = ["carved", "lit", "ember", "alive", "blink", "shadow"]


def paint_glyphs():
    out = Image.new("RGBA", (CELL * 26, CELL * len(ROWS)), (0, 0, 0, 0))
    for i, ch in enumerate(LETTERS):
        body, eye, pupil = (m.load() for m in glyph(ch))
        for row, kind in enumerate(ROWS):
            for y in range(CELL):
                for x in range(CELL):
                    b = lambda a, c: 0 <= a < CELL and 0 <= c < CELL and body[a, c]
                    near = any(b(x + a, y + c) for a in (-1, 0, 1) for c in (-1, 0, 1))
                    col = None
                    if kind == "carved":
                        if b(x, y):
                            col = INK if not (b(x - 1, y) and b(x, y - 1)) else (52, 34, 30)
                            if eye[x, y]:
                                col = SAND[3] if not pupil[x, y] else INK
                        elif b(x - 1, y) or b(x, y - 1) or b(x - 1, y - 1):
                            col = SAND[6]
                    elif kind in ("lit", "ember"):
                        r = BLUE if kind == "lit" else [rgb(c) for c in ("3a0a18", "a01830", "f04040", "ffb060", "fff2c8")]
                        if b(x, y):
                            col = r[3] if b(x - 1, y) and b(x, y - 1) and b(x + 1, y) and b(x, y + 1) else r[2]
                            if eye[x, y]:
                                col = r[4] if not pupil[x, y] else r[0]
                        elif near:
                            col = r[0]
                    elif kind in ("alive", "blink"):
                        if b(x, y):
                            col = (24, 20, 34)
                            if not b(x - 1, y) or not b(x, y - 1):
                                col = (86, 84, 116)
                            elif not (b(x + 1, y) and b(x, y + 1)):
                                col = (12, 9, 20)
                            if eye[x, y]:
                                col = (240, 244, 255) if y > 0 and eye[x, y - 1] else (176, 186, 216)
                                if pupil[x, y]:
                                    col = (16, 12, 28)
                                if kind == "blink":
                                    ey = GLYPHS[ch][1][1] + 4
                                    col = (240, 244, 255) if y == ey else (24, 20, 34)
                        elif near:
                            col = (196, 176, 255)
                    elif b(x, y):
                        col = (24, 14, 22)
                    if col:
                        out.putpixel((i * CELL + x, row * CELL + y), col + (255,))
    out.save(f"{MAPS}/alph_glyphs.png")


# ---------------------------------------------------------------- lajes

SLAB = 56  # célula; a laje tem 46 px e o resto é o encaixe no chão


def oct_mask(size, r, cut, cx=None, cy=None):
    cx = size / 2 if cx is None else cx
    cy = size / 2 if cy is None else cy
    pts = [(-r + cut, -r), (r - cut, -r), (r, -r + cut), (r, r - cut), (r - cut, r), (-r + cut, r), (-r, r - cut), (-r, -r + cut)]
    return mask((size, size), lambda pen, k: pen.polygon([((cx + x) * k, (cy + y) * k) for x, y in pts], fill=255))


def paint_slab():
    """Colunas: laje solta, laje acesa, laje maldita e 4 degraus de areia que cobrem a laje. Linha 2: 3 variações da laje."""
    out = Image.new("RGBA", (SLAB * 7, SLAB * 2), (0, 0, 0, 0))
    outer, rim, face, inner = oct_mask(SLAB, 25, 9), oct_mask(SLAB, 23, 8), oct_mask(SLAB, 21, 7), oct_mask(SLAB, 18.5, 6)
    o, r, f, n = outer.load(), rim.load(), face.load(), inner.load()

    def base(kind, seed):
        a = Art(SLAB, SLAB)
        for y in range(SLAB):
            for x in range(SLAB):
                if f[x, y]:
                    v = 4.3 + (noise(x / 9, y / 9, seed) - 0.5) * 1.6 + (h2(x, y, seed + 1) - 0.5) * 0.7 + (bayer(x, y) - 0.5) * 0.6
                    c = SAND[max(2, min(5, int(round(v))))]
                    if not f[x, y - 1] or not f[x - 1, y]:
                        c = SAND[6]
                    elif not f[x, y + 1] or not f[x + 1, y]:
                        c = SAND[2]
                    elif not n[x, y] and (n[x + 1, y] or n[x - 1, y] or n[x, y + 1] or n[x, y - 1]):
                        c = {"stone": SAND[2], "lit": BLUE[3], "ember": rgb("f04040")}[kind]
                    a.put(x, y, c)
                elif r[x, y]:  # junta funda em volta da laje
                    a.put(x, y, INK if kind == "stone" else (BLUE[1] if kind == "lit" else rgb("a01830")))
                elif o[x, y] and bayer(x, y) > 0.3 + 0.5 * noise(x / 5, y / 5, seed + 5):  # o piso cede e junta pó em volta
                    a.put(x, y, SAND[2], 150)
        rnd = random.Random(seed)
        for _ in range(3):  # lasca e trinca
            x, y = rnd.randint(12, 42), rnd.randint(10, 44)
            for _ in range(rnd.randint(4, 9)):
                if f[max(0, min(SLAB - 1, x)), max(0, min(SLAB - 1, y))]:
                    a.put(x, y, SAND[2])
                    a.put(x + 1, y + 1, SAND[5])
                x += rnd.choice((0, 1, 1))
                y += rnd.choice((-1, 0, 1, 1))
        return a.im

    out.paste(base("stone", 11), (0, 0))
    out.paste(base("lit", 11), (SLAB, 0))
    out.paste(base("ember", 11), (SLAB * 2, 0))
    for v in range(3):
        out.paste(base("stone", 21 + v * 7), (SLAB * v, SLAB))
    for lvl in range(4):  # areia: língua que cresce de baixo-direita para cima, com ondas do vento
        a = Art(SLAB, SLAB)
        cover = (0.26, 0.46, 0.68, 0.98)[lvl]
        for y in range(SLAB):
            for x in range(SLAB):
                d = math.hypot(x - 28, y - 28) / 25
                if d > 1.0:
                    continue
                front = (56 - y + (28 - x) * 0.35) / 62 + (noise(x / 8, y / 8, 77) - 0.5) * 0.36
                if front > cover or (d > 0.9 and bayer(x, y) < 0.5):
                    continue
                wave = math.sin((y * 1.25 + x * 0.35 + 3 * noise(x / 10, y / 10, 78)) * 0.95)
                t = 1.5 + wave * 0.9 + (bayer(x, y) - 0.5) * 0.8
                if cover - front < 0.035:
                    t = 3
                a.put(x, y, DUST[max(0, min(3, int(round(t))))])
        out.paste(a.im, (SLAB * (3 + lvl), 0))
    out.save(f"{MAPS}/alph_slab.png")


# ---------------------------------------------------------------- murais

def poly(*groups):
    def go(pen, k):
        for g in groups:
            kind, pts = g[0], g[1]
            if kind == "p":
                pen.polygon([(x * k, y * k) for x, y in pts], fill=255)
            elif kind == "l":
                w = g[2] * k
                pen.line([(x * k, y * k) for x, y in pts], fill=255, width=int(w), joint="curve")
                for x, y in pts:
                    pen.ellipse((x * k - w / 2, y * k - w / 2, x * k + w / 2, y * k + w / 2), fill=255)
            elif kind == "e":
                pen.ellipse([v * k for v in pts], fill=255)
            elif kind == "x":
                pen.ellipse([v * k for v in pts], fill=0)
            elif kind == "xp":
                pen.polygon([(x * k, y * k) for x, y in pts], fill=0)
    return go


def mural_masks(which):
    """Fóssil do mural, em 64 × 36: (relevo, sulcos por cima)."""
    s = (64, 36)
    if which == "kabuto":
        up = poly(("p", [(12, 22), (14, 12), (21, 5), (32, 2), (43, 5), (50, 12), (52, 22), (46, 25), (40, 22), (32, 25), (24, 22), (18, 25)]),
            ("l", [(22, 25), (17, 33)], 3), ("l", [(28, 26), (26, 34)], 3), ("l", [(36, 26), (38, 34)], 3), ("l", [(42, 25), (47, 33)], 3))
        cut = poly(("e", (17, 15, 23, 20)), ("e", (41, 15, 47, 20)), ("l", [(24, 9), (32, 6), (40, 9)], 1.4), ("l", [(27, 18), (32, 20), (37, 18)], 1.4),
            ("l", [(32, 6), (32, 18)], 1.2))
    elif which == "omanyte":
        spiral = [(34 + (13.5 - a * 1.55) * math.cos(a), 15 + (13.5 - a * 1.55) * math.sin(a) * 0.94) for a in [i * 0.25 for i in range(0, 34)]]
        up = poly(("e", (20, 1, 48, 29)), ("l", [(22, 22), (12, 24), (7, 20)], 3), ("l", [(23, 25), (14, 30), (6, 29)], 3), ("l", [(27, 27), (21, 34), (13, 35)], 3),
            ("l", [(33, 28), (31, 35)], 3), ("l", [(39, 27), (43, 34), (50, 34)], 3))
        cut = poly(("l", spiral, 1.5), *[("l", [(34 + 10 * math.cos(a), 15 + 9.4 * math.sin(a)), (34 + 13.4 * math.cos(a), 15 + 12.6 * math.sin(a))], 1.2) for a in [j * 0.52 for j in range(12)]],
            ("e", (22, 19, 27, 24)))
    elif which == "aerodactyl":
        up = poly(("p", [(32, 12), (22, 7), (12, 1), (1, 3), (5, 9), (3, 16), (10, 15), (12, 22), (18, 18), (24, 24), (29, 19)]),
            ("p", [(32, 12), (42, 7), (52, 1), (63, 3), (59, 9), (61, 16), (54, 15), (52, 22), (46, 18), (40, 24), (35, 19)]),
            ("p", [(28, 11), (36, 11), (37, 22), (32, 28), (27, 22)]), ("p", [(26, 3), (32, 0), (38, 3), (37, 10), (32, 14), (27, 10)]),
            ("l", [(32, 26), (34, 31), (40, 34), (45, 32)], 2.4), ("l", [(29, 24), (25, 31)], 2.6), ("l", [(35, 24), (39, 30)], 2.6))
        cut = poly(("l", [(27, 13), (12, 4)], 1.2), ("l", [(26, 15), (8, 12)], 1.2), ("l", [(37, 13), (52, 4)], 1.2), ("l", [(38, 15), (56, 12)], 1.2),
            ("e", (28, 3, 31, 6)), ("e", (33, 3, 36, 6)), ("l", [(29, 10), (32, 8), (35, 10)], 1.2))
    else:  # ho-oh
        up = poly(("p", [(31, 16), (24, 9), (14, 4), (2, 1), (5, 7), (3, 10), (8, 13), (7, 17), (13, 18), (15, 22), (21, 20), (27, 23)]),
            ("p", [(33, 16), (40, 9), (50, 4), (62, 1), (59, 7), (61, 10), (56, 13), (57, 17), (51, 18), (49, 22), (43, 20), (37, 23)]),
            ("p", [(28, 12), (36, 12), (37, 22), (32, 26), (27, 22)]), ("e", (28, 5, 36, 13)), ("p", [(31, 7), (26, 1), (32, 4), (33, 0), (35, 4), (40, 2), (35, 8)]),
            ("p", [(28, 22), (36, 22), (44, 35), (38, 31), (36, 36), (32, 30), (28, 36), (26, 31), (20, 35)]))
        cut = poly(("l", [(27, 15), (10, 6)], 1.2), ("l", [(26, 18), (12, 13)], 1.2), ("l", [(37, 15), (54, 6)], 1.2), ("l", [(38, 18), (52, 13)], 1.2),
            ("e", (30, 8, 34, 11)), ("l", [(30, 24), (26, 32)], 1.1), ("l", [(34, 24), (38, 32)], 1.1), ("l", [(30, 17), (32, 19), (34, 17)], 1.1))
    return mask(s, up), mask(s, cut)


def rect(w, h):
    return Image.new("L", (w, h), 255)


def panel(a, x, y, w, h, seed, which=None, frame=5):
    """Laje de pé com moldura, topo iluminado e o fóssil em relevo no campo rebaixado."""
    a.stone(rect(w, h), x, y, lambda i, j: 4.4 - 1.4 * j / h, seed)
    for i in range(w):
        a.put(x + i, y, SAND[6])
        a.put(x + i, y + 1, SAND[5])
        a.put(x + i, y + h - 1, SAND[1])
    for j in range(1, h):
        a.put(x, y + j, SAND[5])
        a.put(x + w - 1, y + j, SAND[2])
    a.carve(rect(w - frame * 2, h - frame * 2 + 1), x + frame, y + frame, 1)
    if which:
        up, cut = mural_masks(which)
        ox, oy = x + (w - 64) // 2, y + frame + (h - frame * 2 - 36) // 2 + 1
        a.raise_(up, ox, oy, 2)
        a.carve(cut, ox, oy, 2)
    for k in range(4):  # cravos da moldura
        cx, cy = x + (2 if k % 2 == 0 else w - 4), y + (2 if k < 2 else h - 5)
        for i, j, c in ((0, 0, 6), (1, 0, 5), (0, 1, 4), (1, 1, 1)):
            a.put(cx + i, cy + j, SAND[c])


def chip(a, seed, x0, x1, y0, y1, n):
    """Quinas quebradas: come pixels da silhueta e ilumina a quebra."""
    rnd = random.Random(seed)
    for _ in range(n):
        x, y = rnd.randint(x0, x1), rnd.randint(y0, y1)
        r = rnd.uniform(1.5, 3.5)
        for j in range(-4, 5):
            for i in range(-4, 5):
                if math.hypot(i, j * 1.2) < r and a.solid(x + i, y + j):
                    a.put(x + i, y + j, (0, 0, 0), 0)


def cracks(a, seed, spots):
    rnd = random.Random(seed)
    for x, y, n in spots:
        for _ in range(n):
            if a.solid(x, y):
                a.put(x, y, SAND[1])
                if a.solid(x + 1, y):
                    a.put(x + 1, y, shade(a.px[x + 1, y], 1))
            x += rnd.choice((-1, 0, 0, 1))
            y += 1


# ---------------------------------------------------------------- peças do salão

W, H = 96, 80
FX, FY = 48, 58


def drum(a, x, y, w, h, seed, tone=4.2):
    """Tambor redondo: luz a um terço da esquerda, borda direita na sombra."""
    a.stone(rect(w, h), x, y, lambda i, j: tone + 1.3 - 3.6 * abs((i + 0.5) / w - 0.32) ** 1.25 - (0.8 if j == h - 1 else 0), seed)


def column(broken=False, seed=1):
    a = Art(W, H)
    drum(a, FX - 16, FY - 6, 32, 7, seed)
    drum(a, FX - 14, FY - 10, 28, 4, seed + 1, 5.0)
    top = FY - (30 if broken else 49)
    y, k = FY - 10, 0
    while y > top:
        h = min(11, y - top)
        drum(a, FX - 11, y - h, 22, h, seed + 2 + k)
        for i in range(22):
            a.put(FX - 11 + i, y - 1, SAND[1])
        y -= h
        k += 1
    if broken:
        for i in range(22):
            cut = int(3 + 8 * noise(i / 4.5, seed, 9))
            for j in range(cut):
                a.put(FX - 11 + i, top + j, (0, 0, 0), 0)
            for j in range(2):
                a.put(FX - 11 + i, top + cut + j, SAND[6 - j])
    else:
        drum(a, FX - 13, top - 3, 26, 4, seed + 8, 4.8)
        drum(a, FX - 15, top - 6, 30, 4, seed + 9, 5.2)
        body, _, _ = glyph("O", 16, 3.4)
        a.carve(body, FX - 12, FY - 36, 2)
    cracks(a, seed, [(FX - 4, FY - 26, 12), (FX + 5, FY - 18, 8)])
    a.outline()
    a.drift(FX - 24, FX + 12, FY + 1, seed)
    a.crumbs(FX - 26, FX + 26, FY + 1, FY + 5, 7, seed)
    a.shadow(FX + 7, FY + 2, 26, 7)
    return a


def obelisk():
    a = Art(W, H)
    a.stone(rect(30, 7), FX - 15, FY - 6, lambda i, j: 4.6 - i * 0.05 - j * 0.12, 31)
    a.stone(rect(24, 5), FX - 12, FY - 11, lambda i, j: 5.0 - i * 0.05, 32)
    m = mask((24, 46), lambda pen, k: pen.polygon([(q[0] * k, q[1] * k) for q in [(12, 0), (18, 7), (21, 46), (3, 46), (6, 7)]], fill=255))
    a.stone(m, FX - 12, FY - 56, lambda i, j: (4.9 if i < 13 else 2.6) - j * 0.012, 33)
    for j in range(7, 46):
        a.put(FX + 1, FY - 56 + j, SAND[6] if j % 5 else SAND[4])
    for n, ch in enumerate("ALPH"):
        b, _, _ = glyph(ch, 12, 3.6)
        a.carve(b, FX - 11, FY - 46 + n * 9, 2)
    a.outline()
    a.drift(FX - 24, FX + 8, FY + 1, 4)
    a.crumbs(FX - 22, FX + 26, FY + 1, FY + 5, 6, 35)
    a.shadow(FX + 8, FY + 2, 25, 7)
    return a


def brazier(frame):
    a = Art(W, H)
    drum(a, FX - 11, FY - 5, 22, 6, 41)
    drum(a, FX - 6, FY - 16, 12, 11, 42, 3.8)
    bowl = mask((30, 11), lambda pen, k: pen.polygon([(q[0] * k, q[1] * k) for q in [(0, 0), (30, 0), (27, 6), (20, 11), (10, 11), (3, 6)]], fill=255))
    a.stone(bowl, FX - 15, FY - 27, lambda i, j: 5.2 - i * 0.09 - j * 0.1, 43)
    b, _, _ = glyph("O", 10, 3.2)
    a.carve(b, FX - 5, FY - 27, 2)
    a.outline()
    for i in range(26):  # brasas na boca
        a.put(FX - 13 + i, FY - 28, BLUE[2 if (i + frame) % 3 else 4], 217)
        a.put(FX - 13 + i, FY - 27, BLUE[1], 217)
    for i in range(-11, 12):  # línguas de fogo azul
        tall = (17 - abs(i) * 1.15) * (0.62 + 0.62 * noise(i / 3.2 + frame * 5.1, frame * 1.7, 44))
        for j in range(int(tall)):
            u = j / max(1, tall)
            sway = int(round(math.sin(j * 0.45 + frame * 2.1) * u * 2.2))
            c = 4 if u < 0.30 and abs(i) < 6 else (3 if u < 0.62 and abs(i) < 9 else 2)
            a.put(FX + i + sway, FY - 29 - j, BLUE[c], 217)
    rnd = random.Random(50 + frame)
    for _ in range(4):
        a.put(FX + rnd.randint(-9, 9), FY - rnd.randint(46, 56), BLUE[3], 217)
    for x in range(FX - 17, FX + 18):  # o fogo lambe a borda
        if a.solid(x, FY - 26) and bayer(x, 1) > 0.35:
            a.put(x, FY - 26, BLUE[3])
    a.shadow(FX + 6, FY + 1, 20, 6)
    return a




ICONS = {
    # LUZ: sol; PESO: bigorna que desce; ECO: arcos que se repetem (11 × 11)
    "LUZ": ["....#.#....", ".#..#.#..#.", "..#.....#..", "....###....", "##.#####.##", "...#####...", "##.#####.##", "....###....", "..#.....#..", ".#..#.#..#.", "....#.#...."],
    "PESO": ["....###....", "...#...#...", "...#...#...", "..#######..", ".#########.", ".#########.", "###########", "###########", "###########", "###########", "..........."],
    "ECO": ["...........", "#..#....#..", ".#..#....#.", ".#..#.....#", ".#...#....#", ".#...#....#", ".#...#....#", ".#..#.....#", ".#..#....#.", "#..#....#..", "..........."],
}


def icon_mask(name):
    m = Image.new("L", (11, 11), 0)
    for y, row in enumerate(ICONS[name]):
        for x, c in enumerate(row):
            if c == "#":
                m.putpixel((x, y), 255)
    return m


def stele():
    """O mural das palavras: uma linha por palavra, com o sinal do que ela faz."""
    a = Art(W, H)
    a.stone(rect(76, 7), FX - 38, FY - 6, lambda i, j: 4.4 - j * 0.15, 61)
    m = mask((70, 52), lambda pen, k: pen.polygon([(q[0] * k, q[1] * k) for q in [(0, 52), (0, 7), (7, 0), (63, 0), (70, 7), (70, 52)]], fill=255))
    a.stone(m, FX - 35, FY - 57, lambda i, j: 4.5 - j * 0.02, 62)
    for n, word in enumerate(("LUZ", "PESO", "ECO")):
        y = FY - 54 + n * 16
        a.carve(rect(62, 15), FX - 31, y, 1)
        ic = icon_mask(word).load()
        for j in range(11):
            for i in range(11):
                if ic[i, j]:
                    a.put(FX - 29 + i, y + 2 + j, BLUE[3 if j < 5 else 2], 217)
        for q, ch in enumerate(word):
            b, e, _ = glyph(ch, 14, 4.2)
            a.carve(b, FX - 16 + q * 12, y, 3)
    a.outline()
    chip(a, 63, FX - 36, FX - 33, FY - 57, FY - 50, 2)
    a.outline()
    a.drift(FX - 44, FX - 6, FY + 1, 6, 6)
    a.drift(FX + 14, FX + 42, FY + 1, 7, 4)
    a.shadow(FX + 6, FY + 2, 44, 8)
    return a


def mural(which, seed):
    a = Art(W, H)
    a.stone(rect(84, 6), FX - 42, FY - 5, lambda i, j: 4.2 - j * 0.15, seed)
    panel(a, FX - 39, FY - 55, 78, 50, seed + 1, which)
    cracks(a, seed, [(FX - 20 + seed % 9, FY - 54, 16), (FX + 22, FY - 40, 22)])
    chip(a, seed, FX + 34, FX + 39, FY - 56, FY - 48, 2)
    chip(a, seed + 4, FX - 39, FX - 35, FY - 30, FY - 12, 1)
    a.outline()
    a.drift(FX - 46, FX - 4, FY + 1, seed, 7)
    a.drift(FX + 18, FX + 46, FY + 1, seed + 1, 4)
    a.crumbs(FX - 40, FX + 42, FY + 2, FY + 6, 8, seed)
    a.shadow(FX + 5, FY + 2, 46, 8)
    return a


def idol():
    """Guardião das ruínas: bloco agachado de um olho só, com chifres quebrados."""
    a = Art(W, H)
    a.stone(rect(44, 8), FX - 22, FY - 7, lambda i, j: 4.4 - i * 0.03, 81)
    m = mask((40, 46), lambda pen, k: (pen.polygon([(q[0] * k, q[1] * k) for q in [(4, 46), (2, 24), (6, 12), (3, 0), (12, 7), (20, 5), (28, 7), (37, 0), (34, 12), (38, 24), (36, 46)]], fill=255)))
    a.stone(m, FX - 20, FY - 52, lambda i, j: 5.3 - i * 0.085 - j * 0.02, 82)
    ring = mask((26, 26), poly(("e", (0, 0, 26, 26)), ("x", (4, 4, 22, 22))))
    a.raise_(ring, FX - 13, FY - 43, 1)
    a.carve(mask((18, 18), poly(("e", (0, 0, 18, 18)))), FX - 9, FY - 39, 3)
    for y in range(18):
        for x in range(18):
            d = math.hypot(x - 8.5, y - 8.5)
            if d < 5.6:
                a.put(FX - 9 + x, FY - 39 + y, BLUE[4] if d > 2.2 else BLUE[0], 217)
    a.carve(poly_mask((30, 9), ("l", [(1, 1), (5, 7), (10, 1), (15, 7), (20, 1), (25, 7), (29, 1)], 1.6)), FX - 15, FY - 16, 2)
    cracks(a, 83, [(FX + 11, FY - 40, 18), (FX - 14, FY - 24, 10)])
    a.outline()
    a.drift(FX - 32, FX + 4, FY + 1, 9, 6)
    a.crumbs(FX - 26, FX + 30, FY + 1, FY + 5, 7, 84)
    a.shadow(FX + 8, FY + 2, 32, 8)
    return a


def poly_mask(size, *g):
    return mask(size, poly(*g))


def altar():
    a = Art(W, H)
    a.stone(rect(64, 15), FX - 32, FY - 14, lambda i, j: 3.8 - j * 0.06, 91)
    a.stone(rect(72, 8), FX - 36, FY - 22, lambda i, j: 5.4 if j < 5 else 3.4, 92)
    for n, ch in enumerate("FOSSIL"[:6]):
        b, _, _ = glyph(ch, 12, 4)
        a.carve(b, FX - 31 + n * 10, FY - 13, 2)
    am = mask((26, 20), poly(("e", (0, 0, 26, 20))))
    a.stone(am, FX - 28, FY - 36, lambda i, j: 5.0 - i * 0.07 - j * 0.06, 93)
    sp = [(13 + (11 - t * 1.3) * math.cos(t), 10 + (8.6 - t * 1.0) * math.sin(t)) for t in [i * 0.3 for i in range(27)]]
    a.carve(poly_mask((26, 20), ("l", sp, 1.6)), FX - 28, FY - 36, 2)
    for k, (x, w, h) in enumerate(((6, 11, 17), (19, 9, 13))):  # vasos de oferenda
        drum(a, FX + x, FY - 22 - h + 4, w, h - 4, 94 + k, 3.6)
        drum(a, FX + x + 2, FY - 22 - h, w - 4, 4, 96 + k, 4.6)
        for i in range(w):
            a.put(FX + x + i, FY - 22 - h // 2, BLUE[2 if i % 3 else 3])
    a.outline()
    a.drift(FX - 42, FX - 8, FY + 1, 11, 6)
    a.crumbs(FX - 34, FX + 38, FY + 2, FY + 6, 8, 97)
    a.shadow(FX + 6, FY + 2, 42, 7)
    return a


def urns():
    a = Art(W, H)
    def jar(cx, foot, w, h, seed, broken=False):
        m = mask((w, h), lambda pen, k: (pen.ellipse((0, h * 0.22 * k, w * k, h * 0.92 * k), fill=255), pen.rectangle((w * 0.3 * k, 0, w * 0.7 * k, h * 0.4 * k), fill=255),
            pen.rectangle((w * 0.28 * k, h * 0.8 * k, w * 0.72 * k, h * k), fill=255), pen.rectangle((w * 0.2 * k, 0, w * 0.8 * k, h * 0.09 * k), fill=255)))
        x, y = cx - w // 2, foot - h
        a.stone(m, x, y, lambda i, j: 4.9 - 3.4 * abs(i / w - 0.32) ** 1.2, seed, rough=0.6)
        mp = m.load()
        for i in range(w):
            for j, c in ((int(h * 0.42), BLUE[1]), (int(h * 0.70), BLUE[1]), (int(h * 0.42) + 1, SAND[1])):
                if mp[i, j]:
                    a.put(x + i, y + j, c)
        ey = y + int(h * 0.56)
        for j in range(-2, 3):
            for i in range(-3, 4):
                if (i / 3.4) ** 2 + (j / 2.4) ** 2 <= 1:
                    a.put(cx - 1 + i, ey + j, SAND[6] if abs(i) > 1 or abs(j) > 1 else INK)
    jar(FX - 16, FY - 3, 20, 28, 101)
    jar(FX + 14, FY - 2, 17, 23, 102)
    jar(FX - 1, FY + 1, 14, 17, 103)
    a.outline()
    a.drift(FX - 30, FX + 2, FY + 2, 13, 4)
    a.crumbs(FX - 26, FX + 30, FY + 2, FY + 6, 9, 104)
    a.shadow(FX + 6, FY + 1, 32, 7)
    return a


def rubble():
    """Bloco do teto que caiu: aduelas tombadas, uma com letra."""
    a = Art(W, H)
    rnd = random.Random(111)
    for x, y, w, h, tilt in ((-32, -15, 26, 16, 0.10), (6, -13, 28, 14, -0.12), (-14, -30, 30, 17, 0.16), (-20, -9, 20, 10, -0.06), (14, -25, 15, 12, 0.3)):
        m = mask((w + 6, h + 8), lambda pen, k: pen.polygon([((3 + px * math.cos(tilt) - py * math.sin(tilt) * 0.6) * k, (4 + py * math.cos(tilt) + px * math.sin(tilt) * 0.6) * k) for px, py in ((0, 0), (w, 0), (w, h), (0, h))], fill=255))
        a.stone(m, FX + x - 3, FY + y - 4, lambda i, j: (5.5 if j < 7 + i * tilt * 0.6 else 3.5) - i * 0.03, rnd.randint(1, 999))
        g = m.load()
        for j in range(m.height):
            for i in range(m.width):
                if g[i, j] and (j == 0 or not g[i, j - 1]):
                    a.put(FX + x - 3 + i, FY + y - 4 + j, SAND[6])
                if g[i, j] and (j == m.height - 1 or not g[i, j + 1] or i == m.width - 1 or not g[i + 1, j]):
                    a.put(FX + x - 3 + i, FY + y - 4 + j, INK)
    b, _, _ = glyph("K", 15, 3.6)
    a.carve(b, FX - 7, FY - 24, 2)
    a.outline()
    a.drift(FX - 42, FX - 10, FY + 2, 15, 6)
    a.drift(FX + 4, FX + 42, FY + 2, 16, 5)
    a.crumbs(FX - 40, FX + 40, FY + 2, FY + 7, 14, 112)
    a.shadow(FX + 6, FY + 1, 42, 8)
    return a


def camp():
    """Caixotes e tripé da equipe de escavação, com lampião."""
    a = Art(W, H)
    wood = [rgb(c) for c in ("22140f", "3f2618", "5e3a22", "7d5230", "9d6d40", "bd8d56", "d8ad74")]
    def crate(x, y, w, h, top, seed):
        a.stone(rect(w, h), x, y, lambda i, j: (4.8 if j < top else 3.4), seed, wood, 0.5)
        for i in range(w):
            for j in (0, top - 1, top + 5, h - 1):
                a.put(x + i, y + j, wood[1 if j else 6])
        for j in range(h):
            for i in (0, w - 1, w // 2):
                a.put(x + i, y + j, wood[1])
    crate(FX - 34, FY - 22, 28, 22, 7, 121)
    crate(FX - 30, FY - 38, 20, 17, 6, 122)
    crate(FX - 4, FY - 16, 22, 16, 6, 123)
    for i in range(12):  # mapa enrolado e pincéis
        a.put(FX - 2 + i, FY - 18, SAND[6])
        a.put(FX - 2 + i, FY - 17, SAND[5])
    for t in range(30):  # tripé
        for ox in (-8, 0, 8):
            a.put(FX + 28 + int(ox * t / 30), FY - 32 + t, wood[3 if ox < 8 else 2])
    for y in range(9):
        for x in range(8):
            a.put(FX + 24 + x, FY - 28 + y, (rgb("ffe9a0") if 1 < x < 6 and 1 < y < 7 else wood[1]), 217 if 1 < x < 6 and 1 < y < 7 else 255)
    a.outline()
    a.drift(FX - 42, FX - 16, FY + 1, 17, 4)
    a.shadow(FX + 4, FY + 1, 40, 7)
    return a


def low(kind):
    a = Art(W, H)
    rnd = random.Random(kind)
    if kind == "shards":
        for _ in range(9):
            x, y, r = FX + rnd.randint(-26, 26), FY + rnd.randint(-10, 8), rnd.randint(2, 5)
            pts = [(x + r * math.cos(t) * rnd.uniform(0.7, 1.3), y + r * 0.7 * math.sin(t) * rnd.uniform(0.7, 1.3)) for t in (0.2, 1.5, 2.9, 4.4)]
            m = mask((W, H), lambda pen, k: pen.polygon([(q[0] * k, q[1] * k) for q in pts], fill=255), 4)
            a.stone(m, 0, 0, lambda i, j: 5.0 - (i - x) * 0.2, 5, rough=0.4)
            a.put(x, y, BLUE[1])
        a.outline()
    elif kind in ("ammonite", "kabuto", "wing"):
        # Fóssil preso na laje: relevo raso dentro de um rebaixo irregular.
        m = mask((W, H), lambda pen, k: pen.ellipse(((FX - 24) * k, (FY - 17) * k, (FX + 24) * k, (FY + 15) * k), fill=255), 4)
        g = m.load()
        for y in range(H):
            for x in range(W):
                if g[x, y] and noise(x / 6, y / 5, 7) + (1 - math.hypot((x - FX) / 24, (y - FY + 1) / 16)) * 1.4 > 0.62:
                    t = 2.4 + (noise(x / 8, y / 4, 8) - 0.5) * 1.8 + (bayer(x, y) - 0.5) * 0.8
                    a.put(x, y, SAND[max(1, min(4, int(round(t))))])
        if kind == "ammonite":
            up = mask((32, 26), poly(("e", (0, 0, 32, 26))))
            sp = [(16 + (14 - t * 1.6) * math.cos(t), 13 + (11 - t * 1.25) * math.sin(t)) for t in [i * 0.28 for i in range(31)]]
            a.raise_(up, FX - 16, FY - 14, 2)
            a.carve(poly_mask((32, 26), ("l", sp, 1.5), *[("l", [(16 + 11 * math.cos(q), 13 + 8.6 * math.sin(q)), (16 + 15 * math.cos(q), 13 + 12 * math.sin(q))], 1.1) for q in [j * 0.45 for j in range(14)]]), FX - 16, FY - 14, 2)
        elif kind == "kabuto":
            up, cut = mural_masks("kabuto")
            a.raise_(up.crop((10, 0, 54, 36)).resize((34, 27), Image.Resampling.NEAREST), FX - 17, FY - 14, 2)
        else:
            up, cut = mural_masks("aerodactyl")
            a.raise_(up.crop((0, 0, 34, 27)), FX - 18, FY - 14, 2)
            a.carve(cut.crop((0, 0, 34, 27)), FX - 18, FY - 14, 2)
    elif kind == "dune":
        for x in range(FX - 40, FX + 40):
            u = (x - FX + 40) / 80
            top = 11 * math.sin(math.pi * u) ** 0.8 * (0.7 + 0.5 * noise(x / 13, 2, 3))
            low_ = 5 * math.sin(math.pi * u) ** 0.6
            for d in range(-int(top), int(low_) + 1):
                y = FY + d
                wave = math.sin((d * 1.1 + x * 0.22 + 2.4 * noise(x / 11, d / 5, 4)) * 1.25)
                t = 1.7 + wave * 0.8 - (d + top) * 0.04 + (bayer(x, y) - 0.5) * 0.9
                edge = d == -int(top) and top > 2
                if (d > low_ - 1.5 or u < 0.07 or u > 0.93) and bayer(x, y) < 0.5:
                    continue
                a.put(x, y, DUST[3 if edge else max(0, min(3, int(round(t))))])
    elif kind == "tools":
        for i in range(20):  # caderno
            for j in range(13):
                c = SAND[6] if 1 < i < 18 and 0 < j < 11 else rgb("7a2f2a")
                if i in (9, 10):
                    c = SAND[4]
                if j in (3, 5, 7) and (3 < i < 8 or 12 < i < 17):
                    c = SAND[3]
                a.put(FX - 24 + i, FY - 8 + j, c)
        for t in range(22):  # pincel e picareta
            a.put(FX + 4 + t, FY - 4 + t // 3, rgb("9d6d40"))
            a.put(FX + 4 + t, FY - 3 + t // 3, rgb("5e3a22"))
        for i in range(6):
            for j in range(4):
                a.put(FX + 24 + i, FY + 2 + j, SAND[6 if j < 2 else 4])
        for t in range(-9, 10):
            y = FY - 14 + int(t * t / 16)
            a.put(FX + 14 + t, y, rgb("b8c0c8"))
            a.put(FX + 14 + t, y + 1, rgb("5a6270"))
        a.outline()
        a.shadow(FX + 2, FY + 2, 30, 8, 90)
    elif kind == "pebbles":
        a.crumbs(FX - 30, FX + 28, FY - 12, FY + 10, 22, 5)
    elif kind == "grid":  # quadrícula de barbante da escavação
        for gx in range(4):
            for y in range(FY - 24, FY + 17):
                if y % 4:
                    a.put(FX - 36 + gx * 24, y, SAND[6], 230)
        for gy in range(3):
            for x in range(FX - 36, FX + 37):
                if x % 4:
                    a.put(x, FY - 24 + gy * 20, SAND[6], 230)
        for gx in range(4):
            for gy in range(3):
                x, y = FX - 36 + gx * 24, FY - 24 + gy * 20
                for j in range(-3, 2):
                    a.put(x, y + j, rgb("d85a30") if j < 0 else rgb("7d2f1c"))
                    a.put(x + 1, y + j, rgb("7d2f1c"))
        a.crumbs(FX - 30, FX + 28, FY - 18, FY + 10, 12, 8)
    elif kind == "medal":  # medalhão gasto com o olho
        for y in range(-20, 21):
            for x in range(-27, 28):
                d = math.hypot(x / 27, y / 20)
                if d > 1:
                    continue
                t = 3.4 + (noise(x / 6, y / 5, 12) - 0.5) * 1.6 + (bayer(x + 100, y + 100) - 0.5) * 0.6
                if d > 0.93 or 0.70 < d < 0.76:
                    t = 1.4
                elif 0.76 <= d < 0.82 or d > 0.88:
                    t += 1
                if noise(x / 9 + 5, y / 7, 13) > 0.72:
                    continue
                a.put(FX + x, FY - 4 + y, SAND[max(1, min(6, int(round(t))))])
        b, e, p = glyph("O", 32, 3)
        a.carve(b, FX - 16, FY - 20, 2)
    elif kind == "ripple":  # areia que escorreu, em leque raso
        for y in range(-13, 14):
            for x in range(-34, 35):
                d = math.hypot(x / 34, y / 13) + (noise((x + 50) / 7, y / 4, 14) - 0.5) * 0.5
                if d > 1 or (d > 0.72 and bayer(x + 100, y + 100) < (d - 0.72) * 3.4):
                    continue
                wave = math.sin((y * 1.5 + 3 * noise((x + 50) / 12, y / 9, 15)) * 1.1)
                a.put(FX + x, FY + y, DUST[max(0, min(3, int(round(1.5 + wave * 0.9 + (bayer(x + 100, y + 100) - 0.5) * 0.7))))])
    elif kind == "chunk":  # plaquinha com letra, caída
        for n, (x, y, ch) in enumerate(((-22, -8, "N"), (2, -2, "U"), (-6, -20, "W"))):
            m = mask((19, 19), lambda pen, k: pen.polygon([(q[0] * k, q[1] * k) for q in ((2, 1), (17, 0), (19, 16), (4, 19), (0, 12))], fill=255))
            a.stone(m, FX + x, FY + y - 4, lambda i, j: 4.8 - i * 0.04, 200 + n)
            b, _, _ = glyph(ch, 15, 3.8)
            a.carve(b, FX + x + 2, FY + y - 2, 3)
        a.outline()
        a.shadow(FX - 2, FY + 2, 28, 10, 90)
    elif kind == "drum":  # tambor de coluna tombado e meio enterrado
        m = mask((46, 20), lambda pen, k: (pen.rectangle((8 * k, 2 * k, 38 * k, 18 * k), fill=255), pen.ellipse((0, 2 * k, 14 * k, 18 * k), fill=255), pen.ellipse((32 * k, 2 * k, 46 * k, 18 * k), fill=255)))
        a.stone(m, FX - 23, FY - 12, lambda i, j: 5.4 - j * 0.2, 141)
        ring = mask((14, 16), poly(("e", (0, 0, 14, 16)), ("x", (3, 3, 11, 13))))
        a.carve(ring, FX + 9, FY - 10, 1)
        a.outline()
        a.drift(FX - 30, FX + 30, FY + 6, 21, 8)
    return a


ORDER = [column, lambda: column(True, 21), obelisk, lambda: brazier(0),
    lambda: brazier(1), lambda: brazier(2), stele, lambda: mural("kabuto", 71),
    lambda: mural("aerodactyl", 73), lambda: mural("omanyte", 75), lambda: mural("ho-oh", 77), idol,
    altar, urns, rubble, camp] + [lambda k=k: low(k) for k in
    ("shards", "ammonite", "kabuto", "wing", "dune", "tools", "pebbles", "grid", "medal", "ripple", "chunk", "drum")]


def paint_pieces():
    out = Image.new("RGBA", (W * 4, H * 7), (0, 0, 0, 0))
    for i, fn in enumerate(ORDER):
        out.paste(fn().im, ((i % 4) * W, (i // 4) * H))
    out.save(f"{MAPS}/alph.png")


# ---------------------------------------------------------------- portas com mural

DOOR = (96, 60)


def paint_door():
    """As quatro portas seladas (80 px entre os batentes), uma por fóssil."""
    out = Image.new("RGBA", (DOOR[0] * 4, DOOR[1]), (0, 0, 0, 0))
    for i, which in enumerate(("kabuto", "aerodactyl", "omanyte", "ho-oh")):
        a = Art(*DOOR)
        panel(a, 8, 4, 80, 54, 150 + i * 5, which, 6)
        for j in range(8, 56, 8):
            for x in (10, 84):
                a.put(x, j, INK)
                a.put(x + 1, j, SAND[6])
        a.outline()
        out.paste(a.im, (i * DOOR[0], 0))
    out.save(f"{MAPS}/alph_door.png")


# ---------------------------------------------------------------- arena

def paint_arena():
    os.makedirs(ARENA, exist_ok=True)
    # Obelisco da arena: base de 2 × 2 tiles, 64 × 100, inteiro e com o olho aceso.
    cw, ch = 64, 100
    out = Image.new("RGBA", (cw * 2, ch), (0, 0, 0, 0))
    for f in range(2):
        a = Art(cw, ch)
        foot, mid = 92, 32
        a.stone(rect(34, 11), mid - 17, foot - 11, lambda i, j: 3.8 - i * 0.02, 161)
        a.stone(rect(34, 19), mid - 17, foot - 30, lambda i, j: 5.0 - j * 0.02, 162)
        for i in range(34):
            a.put(mid - 17 + i, foot - 11, SAND[6])
        a.stone(rect(26, 7), mid - 13, foot - 21, lambda i, j: 3.6 - i * 0.03, 163)
        a.stone(rect(26, 9), mid - 13, foot - 30, lambda i, j: 5.2, 164)
        m = mask((24, 64), lambda pen, k: pen.polygon([(q[0] * k, q[1] * k) for q in [(12, 0), (19, 9), (22, 64), (2, 64), (5, 9)]], fill=255))
        a.stone(m, mid - 12, foot - 88, lambda i, j: (4.9 if i < 13 else 2.6) - j * 0.01, 165)
        for j in range(9, 64):
            a.put(mid + 1, foot - 88 + j, SAND[6] if j % 6 else SAND[4])
        for n, c in enumerate("WORD"):
            b, _, _ = glyph(c, 12, 3.6)
            a.carve(b, mid - 10, foot - 60 + n * 9, 2)
        eye = BLUE if f == 0 else VIOLET
        for y in range(-6, 7):
            for x in range(-6, 7):
                d = math.hypot(x, y)
                if d < 6.4 and a.solid(mid - 1 + x, foot - 70 + y):
                    a.put(mid - 1 + x, foot - 70 + y, INK if d > 5 or d < 1.9 else (eye[4] if f else eye[3]))
        a.outline()
        a.drift(mid - 24, mid - 2, foot + 1, 31, 5)
        a.crumbs(mid - 22, mid + 24, foot + 1, foot + 4, 6, 166)
        a.shadow(mid + 7, foot, 24, 7)
        out.paste(a.im, (f * cw, 0))
    out.save(f"{ARENA}/post.png")

    # Brasão do chão: o olho do núcleo dentro do anel com as 26 letras (tons da pedra).
    s = 232
    a = Art(s, s)
    c = s / 2
    for y in range(s):
        for x in range(s):
            d = math.hypot(x - c + 0.5, y - c + 0.5)
            if d > c - 2:
                continue
            t = 3.0 + (noise(x / 13, y / 11, 171) - 0.5) * 1.5 + (bayer(x, y) - 0.5) * 0.7
            for r in (c - 4, c - 40, 46):
                if abs(d - r) < 1.0:
                    t = 0.8
                elif 1.0 <= d - r < 2.0:
                    t += 1.4
            if d < 46:
                t += 0.5
            a.put(x, y, SAND[max(1, min(5, int(round(t))))])
    for i, chh in enumerate(LETTERS):
        ang = -math.pi / 2 + math.tau * i / 26
        b, _, _ = glyph(chh, 22, 3.2)
        a.carve(b, int(c + math.cos(ang) * (c - 22) - 11), int(c + math.sin(ang) * (c - 22) - 11), 2)
    for k in range(24):  # raios entre os anéis
        ang = math.tau * k / 24
        for q in range(52, int(c - 46)):
            if k % 2 == 0 or q > 60:
                a.put(int(c + math.cos(ang) * q), int(c + math.sin(ang) * q), SAND[1])
                a.put(int(c + math.cos(ang) * q) + 1, int(c + math.sin(ang) * q), SAND[4])
    eye = mask((92, 60), lambda pen, k: pen.polygon([((46 + 44 * math.cos(t)) * k, (30 + 26 * math.sin(t) * abs(math.sin(t)) ** 0.4) * k) for t in [i * math.tau / 60 for i in range(60)]], fill=255))
    a.raise_(eye, int(c - 46), int(c - 30), 1)
    a.carve(mask((40, 40), poly(("e", (0, 0, 40, 40)), ("x", (6, 6, 34, 34)), ("e", (13, 13, 27, 27)))), int(c - 20), int(c - 20), 2)
    a.im.save(f"{ARENA}/crest.png")

    # Núcleo do Enxame, 64 × 64: 0 olho aberto, 1 mirando, 2 exposto (rachado), 3 piscando.
    cs = 64
    out = Image.new("RGBA", (cs * 4, cs), (0, 0, 0, 0))
    for f in range(4):
        a = Art(cs, cs)
        for y in range(cs):
            for x in range(cs):
                dx, dy = x - 31.5, y - 31.5
                d, ang = math.hypot(dx, dy), math.atan2(dy, dx)
                edge = 21 + 3.4 * max(0.0, math.cos(ang * 8)) ** 3 * (1 if f != 2 else 0.3)
                if d > edge:
                    continue
                if d > 17.5:
                    col = VIOLET[0] if d > edge - 1.6 else ((20, 14, 34) if (dx + dy) > -6 else (92, 74, 138))
                elif d > 16:
                    col = VIOLET[2 if f != 2 else 3]
                elif f == 3 and abs(dy) > 2.5:
                    col = (30, 22, 48) if dy > 0 else (58, 44, 88)
                else:
                    pr = {0: 7.5, 1: 4.5, 2: 10.0, 3: 7.5}[f]
                    col = (238, 236, 255) if d > pr + 4 else (VIOLET[3] if d > pr + 2 else (VIOLET[2] if d > pr else VIOLET[0]))
                    if d > 13.5 and dy < -4:
                        col = (188, 180, 224)
                    if f == 2 and abs(math.sin(ang * 3.5 + d * 0.35)) < 0.16 and d > 5:
                        col = (255, 120, 90)
                    if math.hypot(dx + 4, dy + 5) < 2.6:
                        col = (255, 255, 255)
                a.put(x, y, col)
        a.outline((206, 186, 255) if f != 2 else (255, 214, 140))
        out.paste(a.im, (f * cs, 0))
    out.save(f"{ARENA}/core.png")


def paint_swarm():
    """Retrato do cartão: o núcleo com as letras em volta."""
    a = Image.new("RGBA", (128, 112), (0, 0, 0, 0))
    sheet = Image.open(f"{MAPS}/alph_glyphs.png")
    core = Image.open(f"{ARENA}/core.png").crop((0, 0, 64, 64))
    for ring, (n, rx, ry) in enumerate(((16, 50, 41), (9, 32, 27))):
        if ring:
            a.alpha_composite(core, (32, 24))
        for i in range(n):
            ang = math.tau * (i + 0.3 * ring) / n
            k = (i if ring == 0 else 16 + i)
            a.alpha_composite(sheet.crop((k * CELL, 3 * CELL, k * CELL + CELL, 4 * CELL)).resize((26, 26), Image.Resampling.NEAREST), (int(64 + math.cos(ang) * rx - 13), int(56 + math.sin(ang) * ry - 13))) if not (ring and math.sin(ang) < 0.2) else None
    a.save(f"{ARENA}/swarm.png")


def paint_card():
    """Fundo da entrada: a câmara funda, colunas, tochas azuis e areia que cai da fresta."""
    w, h = 320, 180
    a = Art(w, h)
    for y in range(h):
        for x in range(w):
            if y > 132:  # piso em perspectiva
                row = (y - 132) / 48
                gx = (x - 160) / (0.35 + row * 1.2)
                t = 1.5 + row * 1.4 + (noise(gx / 9, row * 14, 181) - 0.5)
                if abs((gx % 34) - 17) > 16.4 or int(row * 6 + row * row * 3) != int((row + 0.02) * 6 + (row + 0.02) ** 2 * 3):
                    t = 0.4
            else:
                bx, by = x + (13 if (y // 14) % 2 else 0), y
                t = 1.9 + (noise(x / 21, y / 13, 182) - 0.5) * 1.6 + (h2(bx // 26, by // 14, 183) - 0.5) * 0.8
                if by % 14 == 0 or bx % 26 == 0:
                    t -= 1.1
                elif by % 14 == 1:
                    t += 0.6
            glow = max(0.0, 1 - math.hypot((x - 62) / 80, (y - 92) / 70)) + max(0.0, 1 - math.hypot((x - 258) / 80, (y - 92) / 70)) + 0.7 * max(0.0, 1 - math.hypot((x - 160) / 30, (y - 40) / 110))
            t += glow * 1.7 - 0.7 + (bayer(x, y) - 0.5) * 0.7
            c = SAND[max(0, min(6, int(round(t))))]
            k = min(1.0, glow)
            a.put(x, y, (int(c[0] * (0.42 + 0.34 * k)), int(c[1] * (0.46 + 0.44 * k)), int(c[2] * (0.72 + 0.60 * k)) if c[2] * (0.72 + 0.6 * k) < 255 else 255))
    for n, which in ((0, "aerodactyl"), (1, "ho-oh")):
        up, cut = mural_masks(which)
        ox, oy = 88 + n * 82, 34
        a_ = Art(80, 48)
        panel(a_, 0, 0, 80, 48, 190 + n, which)
        for y in range(48):
            for x in range(80):
                c = a_.px[x, y]
                a.put(ox + x - (6 if n == 0 else -6), oy + y, (int(c[0] * 0.55), int(c[1] * 0.62), int(min(255, c[2] * 1.05))))
    for cx in (20, 300):
        col = column(False, 5 if cx < 100 else 9).im.crop((30, 0, 68, 62)).resize((76, 124), Image.Resampling.NEAREST)
        for y in range(124):
            for x in range(76):
                c = col.getpixel((x, y))
                if c[3] > 200:
                    a.put(cx - 38 + x, 22 + y, (int(c[0] * 0.5), int(c[1] * 0.56), int(min(255, c[2] * 0.95))))
    for cx, f in ((62, 0), (258, 1)):
        b = brazier(f).im
        for y in range(H):
            for x in range(W):
                c = b.getpixel((x, y))
                if c[3] > 200:
                    a.put(cx - 48 + x, 90 + y, c[:3] if c[2] > c[0] + 30 else (int(c[0] * 0.62), int(c[1] * 0.68), int(min(255, c[2] * 1.05))))
    for y in range(0, 142):  # areia da fresta
        for x in range(152, 169):
            v = noise(x / 2.0, y / 16, 184) - abs(x - 160) / 13
            if v > 0.12 and bayer(x, y) < v * 2.4:
                a.put(x, y, DUST[3 if v > 0.42 else 2])
    a.drift(134, 188, 143, 41, 9)
    a.im.convert("RGB").save(f"{ARENA}/card.png")


EYE, WINK = (128, 80), (28, 20)


def paint_gaze():
    """O olhar do OLHO projetado no chão: em cima, o olho grande (4 aberturas e o golpe); embaixo, os pequenos (fechado, meio,
    aberto, golpe). Sem branco chapado: entre a pálpebra e a íris fica o chão, com veias em pontilhado."""
    a = Image.new("RGBA", (EYE[0] * 5, EYE[1] + WINK[1]), (0, 0, 0, 0))
    ink, dark, mid, pink, pale = VIOLET[0], VIOLET[1], VIOLET[2], rgb("ff8ad8"), rgb("ffe8ff")

    def lid(x, half, high):
        return high * max(0.0, 1 - (x / half) ** 2) ** 0.85

    for f, wide in enumerate((3, 12, 21, 28, 25)):
        fire = f == 4
        for y in range(EYE[1]):
            for x in range(EYE[0]):
                dx, dy = x - 63.5, y - 41.5
                h = lid(dx, 59, wide)
                gap = abs(dy) - h
                r, ang = math.hypot(dx, dy), math.atan2(dy, dx)
                c = None
                if abs(dx) < 59 and gap <= 0:
                    if r < 24:  # íris: fibras com vãos, pupila que se estreita
                        slit = abs(dx) < (4.5 if fire else 9) * max(0.0, 1 - (dy / (22 if fire else 10)) ** 2) ** 0.5
                        fib = h2(int((ang + math.pi) * 9), 0, 77)
                        if slit:
                            c = ink
                        elif r > 21.5:
                            c = ink
                        elif r > 19:
                            c = pink if fire else mid
                        elif r > 10 and fib < 0.62:
                            c = (pale if fib < 0.2 and r < 17 else pink) if fire else (VIOLET[3] if fib < 0.2 else mid)
                        else:
                            c = dark
                    elif bayer(x, y) < 0.34 or (h2(int(dy / 2) + 40, 0, 5) < 0.3 and (x + int(dy)) % 5 < 2):
                        c = dark if not fire else mid
                if abs(dx) < 61 and 0 < gap <= 2:
                    c = pink if dy < 0 or fire else VIOLET[3]
                elif abs(dx) < 63 and 2 < gap <= 4 and abs(dx) < 61:
                    c = ink
                if c:
                    a.putpixel((f * EYE[0] + x, y), c[:3] + (255,))
        for k in range(-4, 5):  # cílios
            x0 = k * 12
            y0 = -lid(x0, 59, wide) - 3
            for q in range(9 - abs(k) // 2):
                px, py = int(63.5 + x0 + k * 0.32 * q), int(41.5 + y0 - q)
                if 0 <= py:
                    for e in (0, 1):
                        a.putpixel((f * EYE[0] + px + e, py), (pink if fire else mid)[:3] + (255,))
    for f, wide in enumerate((0.6, 3.2, 6, 6.4)):
        for y in range(WINK[1]):
            for x in range(WINK[0]):
                dx, dy = x - 13.5, y - 10.5
                gap = abs(dy) - lid(dx, 11.5, wide)
                c = None
                if abs(dx) < 11.5 and gap <= 0 and f:
                    r = math.hypot(dx, dy)
                    c = pale if f == 3 and r > 3 and r < 4.6 else (pink if f == 3 else VIOLET[3]) if r < 5 else ink
                elif abs(dx) < 12 and gap <= 1.4:
                    c = pink if f == 3 or dy < 0 else mid
                elif abs(dx) < 13 and gap <= 2.8:
                    c = ink
                if c:
                    a.putpixel((f * WINK[0] + x, EYE[1] + y), c[:3] + (255,))
        for k in (-1, 0, 1):
            y0 = int(10.5 - lid(k * 6, 11.5, wide) - 3)
            for q in range(2):
                a.putpixel((f * WINK[0] + 13 + k * 6 + k * q, EYE[1] + y0 - q), (pink if f == 3 else mid)[:3] + (255,))
    a.save(f"{ARENA}/gaze.png")


JOBS = {"gaze": paint_gaze, "glyphs": paint_glyphs, "slab": paint_slab, "pieces": paint_pieces, "door": paint_door, "arena": paint_arena, "swarm": paint_swarm, "card": paint_card}
if __name__ == "__main__":
    for job in sys.argv[1:] or JOBS:
        JOBS[job]()
        print(job)
