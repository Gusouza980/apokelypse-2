#!/usr/bin/env python3
"""Arte do Ginásio de Goldenrod (plano docs/plans/2026-12-24-johto.md, J5): as peças da galeria, as fachadas das lojas, os pisos,
as vitrines, a Miltank enrolada, a bola de corda da arena, a coluna de néon e o fundo do cartão. Tudo desenhado aqui, em px de
arte (1 px = 2 px de mundo), com luz de cima-esquerda. Alfa 220 marca o que é néon (o shader faz piscar). Só PIL.
Uso: python3 tools/paint_goldenrod.py [pieces|shop|ball|bits|arena|card]...; depois godot --headless --import
"""
import math
import os
import random
import sys
from PIL import Image, ImageDraw

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
MAPS, ARENA = os.path.join(ROOT, "assets/maps"), os.path.join(ROOT, "assets/arena/goldenrod")


def ramp(s):
    return [tuple(int(c[i:i + 2], 16) for i in (0, 2, 4)) for c in s.split()]


PINK = ramp("5a1f42 a03a6c e0628f ff9cbc ffd3df")
CREAM = ramp("6b4a52 a98a86 d9c2b0 f4e6d2 fffaf0")
BLUE = ramp("1d2a5a 2f4f9c 4f86da 8cc0f4 d6efff")
GOLD = ramp("5a3410 a8681c e2a636 ffd968 fff4c0")
MINT = ramp("124046 1f7a7a 3fbcae 8ceadb dcfff4")
RED = ramp("4a1020 96203a d84050 f87c78 ffc8b8")
PURPLE = ramp("2a1648 52308c 8458c8 b894ec e8d8ff")
WOOD = ramp("3c2018 6c3f28 9c6438 c89050 e8c080")
STEEL = ramp("2c2e48 525a7c 8690b0 bcc6dc eef4ff")
NAVY = ramp("161830 262c56 3c4a86 6c80bc aabce6")
INK = (34, 16, 31)
N_PINK, N_CYAN, N_GOLD, N_WHITE = (255, 92, 178), (96, 232, 255), (255, 222, 92), (255, 246, 250)
BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]


def bayer(x, y):
    return (BAYER[int(y) & 3][int(x) & 3] + 0.5) / 16


def h2(x, y, s=0):
    h = (int(x) * 374761393 ^ int(y) * 668265263 ^ s * 2246822519) & 0xffffffff
    h = ((h ^ (h >> 13)) * 1274126177) & 0xffffffff
    return ((h ^ (h >> 16)) & 0xffffffff) / 4294967296


def noise(x, y, s=0):
    i, j = math.floor(x), math.floor(y)
    f, g = x - i, y - j
    f, g = f * f * (3 - 2 * f), g * g * (3 - 2 * g)
    a = h2(i, j, s) + (h2(i + 1, j, s) - h2(i, j, s)) * f
    b = h2(i, j + 1, s) + (h2(i + 1, j + 1, s) - h2(i, j + 1, s)) * f
    return a + (b - a) * g


def mask(size, draw, k=6):
    big = Image.new("L", (size[0] * k, size[1] * k), 0)
    draw(ImageDraw.Draw(big), k)
    return big.resize(size, Image.Resampling.BOX).point(lambda v: 255 if v > 127 else 0).load()


def star(cx, cy, n, r1, r0, rot=-math.pi / 2):
    return [(cx + math.cos(rot + math.pi * i / n) * (r1 if i % 2 == 0 else r0), cy + math.sin(rot + math.pi * i / n) * (r1 if i % 2 == 0 else r0))
        for i in range(2 * n)]


def heart(cx, cy, r):
    return [(cx + r * 16 * math.sin(t) ** 3 / 17, cy - r * (13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)) / 17)
        for t in [i * math.tau / 28 for i in range(28)]]


class Art:
    def __init__(self, w, h):
        self.im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        self.px = self.im.load()
        self.w, self.h = w, h

    def put(self, x, y, c, a=255):
        x, y = int(x), int(y)
        if 0 <= x < self.w and 0 <= y < self.h:
            self.px[x, y] = (c[0], c[1], c[2], a)

    def solid(self, x, y):
        return 0 <= x < self.w and 0 <= y < self.h and self.px[x, y][3] > 200

    def tone(self, x, y, r, v):
        self.put(x, y, r[max(0, min(len(r) - 1, int(math.floor(v + 0.5 + (bayer(x, y) - 0.5) * 0.55))))])

    def rect(self, x0, y0, x1, y1, c, a=255):
        for y in range(int(y0), int(y1) + 1):
            for x in range(int(x0), int(x1) + 1):
                self.put(x, y, c, a)

    def box(self, x0, y0, x1, y1, r, v=2.0, line=True, fall=0.8):
        """Caixa: gradiente leve para baixo, quina clara em cima e à esquerda, escura do outro lado e contorno."""
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                t = v + 0.3 - fall * (y - y0) / max(1, y1 - y0) - 0.3 * (x - x0) / max(1, x1 - x0)
                if y == y0 or x == x0:
                    t = v + 1.2
                if y == y1 or x == x1:
                    t = v - 1.0
                self.tone(x, y, r, t)
        if line:
            for x in range(x0 - 1, x1 + 2):
                self.put(x, y0 - 1, INK)
                self.put(x, y1 + 1, INK)
            for y in range(y0 - 1, y1 + 2):
                self.put(x0 - 1, y, INK)
                self.put(x1 + 1, y, INK)

    def ball(self, cx, cy, rx, ry, r, v=2.3, line=True):
        for y in range(int(cy - ry) - 2, int(cy + ry) + 3):
            for x in range(int(cx - rx) - 2, int(cx + rx) + 3):
                dx, dy = (x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry
                d = dx * dx + dy * dy
                if d <= 1.0:
                    z = math.sqrt(1 - d)
                    self.tone(x, y, r, v - 0.5 + 1.9 * (z * 0.55 - dx * 0.5 - dy * 0.62) - 0.35)
                elif line and ((abs(x + 0.5 - cx) - 1) / rx) ** 2 * (1 if dx else 0) + (max(0, abs(y + 0.5 - cy)) / ry) ** 2 <= 1.0 \
                        or line and (dx * dx + (max(0, abs(y + 0.5 - cy) - 1) / ry) ** 2) <= 1.0:
                    self.put(x, y, INK)

    def cyl(self, x0, y0, x1, y1, r, v=2.0, cap=2, top=None):
        """Cilindro em pé, com a tampa em elipse de meia altura `cap`."""
        cx, rx = (x0 + x1 + 1) / 2, (x1 - x0 + 1) / 2
        for x in range(x0, x1 + 1):
            u = (x + 0.5 - cx) / rx
            bow = cap * math.sqrt(max(0, 1 - u * u))
            for y in range(int(round(y0 - bow * 0)), int(round(y1 + bow)) + 1):
                self.tone(x, y, r, v + 0.9 - 1.5 * abs(u + 0.35) - (0.7 if x > x1 - 2 else 0))
            self.put(x, round(y1 + bow) + 1, INK)
            for y in range(int(round(y0 - bow)), int(round(y0 + bow)) + 1):
                self.tone(x, y, top or r, v + 1.2)
            self.put(x, round(y0 - bow) - 1, INK)
        for y in range(y0, y1 + 1):
            self.put(x0 - 1, y, INK)
            self.put(x1 + 1, y, INK)

    def poly(self, pts, r, v=2.0, line=True, grad=0.8, rim=True):
        """Polígono em tons de `r`, claro em cima-esquerda, com fio de luz e de sombra; `r` de um tom só: cor chapada."""
        m = mask((self.w, self.h), lambda p, k: p.polygon([(x * k, y * k) for x, y in pts], fill=255))
        g = lambda x, y: 0 <= x < self.w and 0 <= y < self.h and m[x, y] > 0
        ys = [p[1] for p in pts]
        y0, y1 = min(ys), max(ys) + 0.01
        todo = []
        for y in range(max(0, int(y0) - 2), min(self.h, int(y1) + 3)):
            for x in range(self.w):
                if g(x, y):
                    t = v + 0.2 - grad * (y - y0) / (y1 - y0)
                    if rim and not (g(x - 1, y) and g(x, y - 1)):
                        t = v + 1.1
                    elif rim and not (g(x + 1, y) and g(x, y + 1)):
                        t = v - 0.9
                    self.tone(x, y, r, t)
                elif line and (g(x + 1, y) or g(x - 1, y) or g(x, y + 1) or g(x, y - 1)):
                    todo.append((x, y))
        for x, y in todo:
            self.put(x, y, INK)

    def flat(self, pts, c, a=255):
        m = mask((self.w, self.h), lambda p, k: p.polygon([(x * k, y * k) for x, y in pts], fill=255))
        for y in range(self.h):
            for x in range(self.w):
                if m[x, y]:
                    self.put(x, y, c, a)

    def line(self, pts, w, c, a=255):
        def go(p, k):
            q = [(x * k, y * k) for x, y in pts]
            p.line(q, fill=255, width=max(1, int(w * k)), joint="curve")
            for x, y in q:
                p.ellipse((x - w * k / 2, y - w * k / 2, x + w * k / 2, y + w * k / 2), fill=255)
        m = mask((self.w, self.h), go)
        for y in range(self.h):
            for x in range(self.w):
                if m[x, y]:
                    self.put(x, y, c, a)

    def neon(self, pts, c, w=1.4, close=False):
        """Tubo de néon: miolo claro, cor em volta e um fio escuro por fora."""
        if close:
            pts = list(pts) + [pts[0]]
        self.line(pts, w + 3.4, INK)
        self.line(pts, w + 1.4, tuple(int(v * 0.55) for v in c))
        self.line(pts, w, c, 220)

    def shadow(self, cx, cy, rx, ry, a=108):
        for y in range(int(cy - ry) - 2, int(cy + ry) + 3):
            for x in range(int(cx - rx) - 2, int(cx + rx) + 3):
                d = ((x + 0.5 - cx) / rx) ** 2 + ((y + 0.5 - cy) / ry) ** 2
                if 0 <= x < self.w and 0 <= y < self.h and self.px[x, y][3] == 0 and d < 1.0 and (d < 0.62 or bayer(x, y) > (d - 0.62) / 0.38):
                    self.put(x, y, (26, 10, 30), a)

    def shine(self, y0, x0, x1, dens=0.5):
        """Reflexo no piso encerado: o desenho espelhado abaixo de `y0`, em pontilhado que some."""
        for y in range(y0 + 1, min(self.h, y0 + 15)):
            src = y0 - (y - y0) + 1
            k = dens * (1 - (y - y0) / 15)
            for x in range(x0, x1 + 1):
                if self.px[x, y][3] < 200 and self.solid(x, src) and self.px[x, src][:3] != INK and bayer(x, y) < k:
                    c = self.px[x, src]
                    self.put(x, y, tuple(int(v * 0.8) for v in c[:3]), 96)


FONT = {"A": "010101111101101", "B": "110101110101110", "C": "011100100100011", "D": "110101101101110", "E": "111100110100111", "G": "011100101101011",
    "I": "111010010010111", "K": "101101110101101", "L": "100100100100111", "O": "111101101101111", "R": "110101110101101",
    "S": "011100010001110", "T": "111010010010010", "U": "101101101101111", "V": "101101101101010", "Y": "101101010010010", "7": "111001010010010",
    "P": "110101110100100", "H": "101101111101101", "J": "001001001101010", "F": "111100110100100", " ": "000000000000000", "!": "010010010000010"}


WIDE = {"M": "1000111011101011000110001", "N": "10011101101110011001", "W": "1000110001101011101110001", "Q": "01101001100110110111"}


def text_w(s):
    return sum(len(WIDE[c]) // 5 + 1 if c in WIDE else 4 for c in s) - 1


def text(a, s, x, y, c, k=1, alpha=255):
    for ch in s:
        bits = WIDE.get(ch) or FONT[ch]
        w = len(bits) // 5
        for i, bit in enumerate(bits):
            if bit == "1":
                a.rect(x + (i % w) * k, y + (i // w) * k, x + (i % w) * k + k - 1, y + (i // w) * k + k - 1, c, alpha)
        x += (w + 1) * k
    return x


# ---------------------------------------------------------------- peças

def base(a, w, r=CREAM):
    """Pedestal oval baixo sob a peça, no pé."""
    a.cyl(48 - w, 54, 48 + w - 1, 57, r, 2.2, 3)


def face(a, cx, cy, s=1.0):
    for sx in (-1, 1):
        x = cx + sx * 5 * s
        a.rect(x - 1, cy - 1, x, cy + 1, INK)
        a.put(x - 1, cy - 1, (255, 255, 255))
    a.rect(cx - 1, cy + 3, cx, cy + 3, PINK[1])


def plush():
    """Clefairy de pelúcia sentada num pedestal, com laço."""
    a = Art(96, 80)
    base(a, 27)
    a.poly([(24, 26), (30, 6), (39, 17)], PINK, 2.4)
    a.poly([(72, 26), (66, 6), (57, 17)], PINK, 2.4)
    a.poly([(28, 14), (30, 7), (34, 13)], WOOD, 1.0, False)
    a.poly([(68, 14), (66, 7), (62, 13)], WOOD, 1.0, False)
    a.ball(27, 34, 7, 6, PINK, 2.2)
    a.ball(69, 34, 7, 6, PINK, 2.0)
    a.ball(48, 31, 24, 22, PINK, 2.9)
    a.ball(34, 51, 9, 6, PINK, 2.6)
    a.ball(62, 51, 9, 6, PINK, 2.3)
    a.ball(48, 41, 12, 9, CREAM, 2.7, False)
    for sx in (-1, 1):
        x = 48 + sx * 9
        a.rect(x - 1, 23, x + 1, 27, INK)
        a.put(x - 1, 23, (255, 255, 255))
        a.rect(x + sx * 6 - 2, 28, x + sx * 6 + 1, 30, PINK[2])
    a.rect(46, 28, 49, 28, PINK[0])
    a.put(45, 27, PINK[0])
    a.put(50, 27, PINK[0])
    a.line([(48, 10), (53, 7), (56, 11), (51, 14), (47, 12)], 2, PINK[1])
    a.poly([(38, 36), (47, 40), (38, 45)], BLUE, 2.4)
    a.poly([(58, 36), (49, 40), (58, 45)], BLUE, 2.2)
    a.ball(48, 40, 3, 3, BLUE, 2.6)
    for y in range(14, 50, 5):  # costura
        a.put(48, y, PINK[1])
    a.shine(61, 20, 76)
    a.shadow(54, 60, 33, 7)
    return a.im


def teddy():
    """Snorlax de pelúcia, deitado de lado contra um presente."""
    a = Art(96, 80)
    a.poly([(28, 18), (32, 6), (40, 14)], NAVY, 2.2)
    a.poly([(56, 14), (64, 6), (68, 18)], NAVY, 2.2)
    a.ball(48, 38, 30, 21, NAVY, 2.4)
    a.ball(48, 22, 20, 14, NAVY, 2.7)
    a.ball(48, 25, 15, 9, CREAM, 2.5, False)
    a.ball(48, 43, 22, 14, CREAM, 2.5, False)
    a.ball(26, 54, 9, 7, CREAM, 2.3)
    a.ball(70, 54, 9, 7, CREAM, 2.0)
    for x in (22, 26, 30, 66, 70, 74):
        a.put(x, 48, INK)
    a.line([(38, 23), (43, 23)], 1, INK)
    a.line([(53, 23), (58, 23)], 1, INK)
    a.line([(43, 29), (53, 29)], 1, INK)
    a.put(43, 28, (255, 255, 255))
    a.put(52, 28, (255, 255, 255))
    a.poly([(60, 34), (72, 32), (74, 41), (62, 43)], GOLD, 2.6)  # etiqueta
    a.rect(64, 36, 70, 36, RED[2])
    a.rect(65, 39, 70, 39, RED[2])
    a.shine(61, 18, 80)
    a.shadow(54, 59, 38, 8)
    return a.im


def escalator(f):
    """Escada rolante que sobe para o fundo; a cada quadro os degraus andam um terço."""
    a = Art(96, 80)
    a.box(24, 2, 71, 12, NAVY, 1.4)
    for x in range(26, 70, 5):
        a.rect(x, 4, x + 2, 9, GOLD[3] if (x // 5) % 2 else GOLD[2])
    for y in range(13, 59):  # degraus: focinho claro e espelho escuro a cada 6 px
        w = 13 + (y - 13) * 0.16
        q = (y - f * 2) % 6
        for x in range(int(48 - w), int(48 + w) + 1):
            c = STEEL[4] if q == 0 else (STEEL[3] if q == 1 else (STEEL[2] if q < 4 else STEEL[0]))
            if x % 3 == 0 and q in (2, 3):
                c = STEEL[1]
            if q == 0 and abs(x - 48) > w - 3:
                c = GOLD[3]
            a.put(x, y, c)
    for s in (-1, 1):  # corrimão: painel cor-de-rosa com tubo claro
        p = [(48 + s * 14, 9), (48 + s * 21, 9), (48 + s * 30, 58), (48 + s * 22, 58)]
        a.poly(p, PINK, 2.0 if s < 0 else 1.6)
        a.line([(48 + s * 17, 10), (48 + s * 25.5, 55)], 3, INK)
        a.line([(48 + s * 17, 10), (48 + s * 25.5, 55)], 1.2, STEEL[3])
        a.ball(48 + s * 26, 55, 5, 4, STEEL, 2.2)
        for k in range(4):
            y = 18 + k * 10
            a.rect(48 + s * (20 + k * 1.8) - 1, y, 48 + s * (20 + k * 1.8), y + 2, N_CYAN if k % 3 == f else N_WHITE, 220)
    for y in range(59, 66):  # chapa de embarque
        for x in range(28, 69):
            a.put(x, y, GOLD[3] if y in (59, 65) else (STEEL[1] if (x + y) % 4 == 0 else STEEL[2]))
    for k in (0, 1):  # setas para cima
        a.line([(40 + k * 16 - 3, 64), (40 + k * 16, 61), (40 + k * 16 + 3, 64)], 1, GOLD[4])
    a.shadow(54, 58, 36, 7)
    return a.im


def gumball():
    a = Art(96, 80)
    a.poly([(38, 36), (58, 36), (64, 57), (32, 57)], RED, 2.1)
    a.ball(48, 21, 18, 18, BLUE, 3.1)
    rnd = random.Random(5)
    for k in range(60):
        x, y = rnd.uniform(33, 63), rnd.uniform(14, 37)
        if (x - 48) ** 2 + (y - 21) ** 2 < 14.5 ** 2 and y > 15 + 2 * math.sin(x * .7):
            r = rnd.choice((RED, GOLD, MINT, PINK, PURPLE, BLUE))
            a.ball(x, y, 2.5, 2.5, r, 2.4, False)
            a.put(x - 1, y - 1, r[4])
    a.line([(36, 14), (39, 10), (43, 8)], 1.6, (255, 255, 255))
    a.box(40, 2, 55, 5, RED, 2.6)
    a.box(36, 36, 59, 39, GOLD, 2.4)
    a.ball(48, 45, 4, 4, STEEL, 2.8)
    a.rect(47, 42, 48, 48, INK)
    a.box(43, 52, 52, 56, NAVY, 0.6)
    a.ball(48, 55, 2, 2, PINK, 2.8, False)
    a.shine(60, 30, 66)
    a.shadow(53, 58, 23, 6)
    return a.im


def claw():
    """Máquina de garra com pelúcias."""
    a = Art(96, 80)
    a.box(27, 6, 68, 56, PINK, 2.0)
    a.box(31, 14, 64, 38, NAVY, 0.9)
    rnd = random.Random(8)
    for k, (x, y) in enumerate(((36, 35), (44, 36), (52, 35), (60, 36), (40, 32), (56, 32), (48, 32))):
        r = (GOLD, PINK, MINT, BLUE, CREAM, PURPLE, RED)[k]
        a.ball(x, y, 4, 4, r, 2.5)
        a.put(x - 3, y - 4, r[2])
        a.put(x + 2, y - 4, r[2])
        a.put(x - 2, y - 1, INK)
        a.put(x + 1, y - 1, INK)
    a.rect(32, 39, 64, 39, INK)
    a.rect(47, 14, 47, 20, STEEL[3])
    a.line([(47, 20), (43, 23), (44, 27)], 1.3, STEEL[4])
    a.line([(47, 20), (51, 23), (50, 27)], 1.3, STEEL[4])
    a.line([(33, 28), (40, 15)], 1, NAVY[3])
    a.line([(35, 30), (43, 15)], 1, NAVY[2])
    a.box(29, 41, 66, 46, STEEL, 2.2)
    a.rect(38, 37, 38, 42, INK)
    a.ball(38.5, 37, 2.5, 2.5, RED, 2.6)
    a.ball(50, 43, 2, 1.6, GOLD, 2.8)
    a.ball(57, 43, 2, 1.6, MINT, 2.8)
    a.box(33, 49, 45, 55, NAVY, 0.4)
    a.poly(star(57, 51, 5, 5, 2.3), GOLD, 2.8)
    a.box(29, 1, 66, 7, PURPLE, 1.6)
    for k in range(8):
        a.rect(31 + k * 4.6, 3, 32 + k * 4.6, 4, (N_GOLD, N_PINK, N_CYAN)[k % 3], 220)
    a.shine(59, 26, 69)
    a.shadow(53, 57, 28, 7)
    return a.im


def blocks():
    """Torre de cubos de brinquedo."""
    a = Art(96, 80)

    def cube(x, y, s, r, ch):
        a.poly([(x, y), (x + 4, y - 4), (x + s + 4, y - 4), (x + s, y)], r, 3.3)
        a.poly([(x + s, y), (x + s + 4, y - 4), (x + s + 4, y + s - 4), (x + s, y + s)], r, 1.2)
        a.box(x, y, x + s - 1, y + s - 1, r, 2.2)
        a.box(x + 3, y + 3, x + s - 4, y + s - 4, CREAM, 2.8, False)
        text(a, ch, x + s // 2 - text_w(ch), y + s // 2 - 5, r[1], 2)
    cube(23, 40, 17, BLUE, "G")
    cube(56, 40, 17, GOLD, "O")
    cube(40, 41, 16, RED, "L")
    cube(32, 23, 17, MINT, "D")
    cube(50, 24, 16, PURPLE, "E")
    cube(41, 7, 16, PINK, "N")
    a.shine(59, 22, 76)
    a.shadow(54, 57, 33, 7)
    return a.im


def slots():
    """Dois caça-níqueis."""
    a = Art(96, 80)
    for k, r in ((0, RED), (1, PURPLE)):
        x = 17 + k * 32
        a.box(x, 14, x + 26, 56, r, 2.0)
        a.poly([(x, 14), (x + 4, 3), (x + 22, 3), (x + 26, 14)], GOLD, 2.5)
        text(a, "777" if k == 0 else "MOO", x + 8 - 2 * k, 6, INK)
        a.box(x + 3, 17, x + 23, 30, NAVY, 0.6)
        for j in range(3):
            a.rect(x + 5 + j * 6, 19, x + 9 + j * 6, 28, CREAM[3 if j != 1 else 4])
            c = ((RED[2], GOLD[2], RED[2]), (PINK[2], PINK[2], PINK[2]))[k][j]
            a.ball(x + 7.5 + j * 6, 23.5, 2, 2.4, [c] * 5, 2, False)
            a.put(x + 7 + j * 6, 21, MINT[1])
        a.rect(x + 4, 24, x + 4, 24, N_GOLD, 220)
        a.box(x + 3, 34, x + 23, 38, STEEL, 2.4)
        for j in range(3):
            a.rect(x + 6 + j * 6, 35, x + 8 + j * 6, 36, (N_GOLD, N_CYAN, N_PINK)[j], 220)
        a.box(x + 5, 45, x + 21, 51, NAVY, 0.4)
        for j in range(5):
            a.ball(x + 8 + j * 3, 50 - (j % 2), 1.6, 1.4, GOLD, 2.8, False)
        for j in range(5):
            a.rect(x + 2 + j * 5.5, 1, x + 3 + j * 5.5, 2, (N_GOLD, N_WHITE)[j % 2], 220)
        a.line([(x + 28.5, 32), (x + 29.5, 20)], 1.4, STEEL[3])
        a.ball(x + 29.5, 18, 2, 2, PINK, 2.8)
    a.shine(59, 16, 78)
    a.shadow(53, 57, 38, 7)
    return a.im


def mannequin():
    """Dois manequins de vestido e um cabideiro baixo."""
    a = Art(96, 80)
    for x, r, hat in ((32, PINK, GOLD), (60, BLUE, RED)):
        a.cyl(x - 9, 55, x + 8, 57, STEEL, 2.4, 2)
        a.rect(x - 1, 44, x, 55, STEEL[1])
        a.poly([(x - 5, 21), (x + 5, 21), (x + 7, 32), (x + 13, 49), (x - 13, 49), (x - 7, 32)], r, 2.5)
        for y in range(36, 49, 4):
            a.line([(x - 5 - (y - 34) * 0.42, y), (x + 5 + (y - 34) * 0.42, y)], 0.9, r[1])
        a.rect(x - 6, 31, x + 5, 32, hat[3])
        a.line([(x - 6, 22), (x - 10, 32), (x - 8, 38)], 2.4, CREAM[2])
        a.line([(x + 6, 22), (x + 10, 31), (x + 7, 36)], 2.4, CREAM[2])
        a.rect(x - 1, 17, x, 21, CREAM[1])
        a.ball(x, 12, 5, 6, CREAM, 2.4)
        a.poly([(x - 9, 9), (x - 5, 8), (x - 4, 3), (x + 4, 3), (x + 5, 8), (x + 9, 9), (x, 11)], hat, 2.5)
    a.shine(59, 18, 74)
    a.shadow(52, 57, 32, 6)
    return a.im


def perfume():
    """Balcão de perfumes com espelho redondo de lâmpadas."""
    a = Art(96, 80)
    a.ball(48, 18, 15, 15, GOLD, 2.4)
    a.ball(48, 18, 11, 11, BLUE, 3.1)
    a.line([(41, 20), (48, 10)], 1.4, (255, 255, 255))
    for k in range(10):
        an = k * math.tau / 10
        a.rect(48 + math.cos(an) * 13 - 1, 18 + math.sin(an) * 13 - 1, 48 + math.cos(an) * 13, 18 + math.sin(an) * 13, N_WHITE, 220)
    a.box(16, 38, 79, 56, CREAM, 2.5)
    a.box(14, 34, 81, 38, PINK, 2.8)
    for k in range(4):
        a.box(20 + k * 15, 42, 30 + k * 15, 52, PINK, 1.4 + (k % 2) * 0.6)
        a.rect(24 + k * 15, 46, 26 + k * 15, 47, GOLD[3])
    for x, h, r in ((20, 9, PURPLE), (28, 7, MINT), (36, 11, PINK), (58, 10, GOLD), (66, 7, RED), (74, 9, BLUE)):
        a.box(x, 34 - h, x + 4, 33, r, 2.6)
        a.rect(x + 1, 31 - h, x + 3, 33 - h, GOLD[3])
        a.put(x + 1, 36 - h, (255, 255, 255))
    a.shine(59, 14, 81)
    a.shadow(53, 57, 38, 6)
    return a.im


def cans():
    """Latões de leite, com a gota no rótulo."""
    a = Art(96, 80)

    def can(x, y, h):
        a.cyl(x - 9, y - h, x + 8, y, STEEL, 2.3, 3)
        a.poly([(x - 9, y - h), (x - 5, y - h - 7), (x + 5, y - h - 7), (x + 9, y - h)], STEEL, 2.6)
        a.cyl(x - 6, y - h - 10, x + 5, y - h - 8, STEEL, 2.8, 2)
        a.rect(x - 9, y - h + 4, x + 8, y - h + 4, STEEL[1])
        a.rect(x - 9, y - 3, x + 8, y - 3, STEEL[1])
        a.ball(x, y - h / 2 + 2, 6, 6, CREAM, 2.8)
        a.poly([(x, y - h / 2 - 3), (x + 3.5, y - h / 2 + 3), (x, y - h / 2 + 6), (x - 3.5, y - h / 2 + 3)], BLUE, 2.6, False)
        a.line([(x - 9, y - h + 2), (x - 13, y - h + 6), (x - 10, y - h + 11)], 1.4, STEEL[1])
    can(37, 38, 22)
    can(60, 40, 22)
    can(26, 54, 23)
    can(49, 56, 24)
    can(71, 55, 23)
    a.shine(60, 15, 82)
    a.shadow(54, 57, 36, 7)
    return a.im


def records():
    """Estante de discos com capas viradas e um LP em cima."""
    a = Art(96, 80)
    a.ball(48, 14, 12, 12, NAVY, 0.9)
    for r in (9.5, 7.2):
        for k in range(40):
            an = k * math.tau / 40
            if math.sin(an * 2 + 0.8) > 0.2:
                a.put(48 + math.cos(an) * r, 14 + math.sin(an) * r, NAVY[2])
    a.ball(48, 14, 4, 4, PINK, 2.5, False)
    a.put(48, 14, INK)
    a.box(16, 25, 79, 56, WOOD, 1.6)
    for row in (0, 1):
        for k in range(6):
            x, y = 19 + k * 10, 28 + row * 14
            r = (PINK, BLUE, GOLD, MINT, PURPLE, RED, CREAM)[(k * 3 + row * 2) % 7]
            a.box(x, y, x + 7, y + 9, r, 2.2)
            m = (k + row) % 4
            if m == 0:
                a.ball(x + 4, y + 5, 3, 3, NAVY, 1.2, False)
            elif m == 1:
                a.flat(star(x + 4, y + 5, 5, 4, 1.8), r[4])
            elif m == 2:
                a.line([(x + 2, y + 7), (x + 2, y + 3), (x + 6, y + 2), (x + 6, y + 6)], 1, r[4])
            else:
                for q in range(3):
                    a.rect(x + 1, y + 2 + q * 3, x + 6, y + 2 + q * 3, r[4])
        a.rect(17, 39 + row * 14, 78, 40 + row * 14, WOOD[3])
    a.shine(59, 16, 79)
    a.shadow(53, 57, 37, 6)
    return a.im


def jukebox():
    a = Art(96, 80)
    a.poly([(30, 56), (30, 18), (34, 8), (42, 2), (54, 2), (62, 8), (66, 18), (66, 56)], WOOD, 2.0)
    a.neon([(34, 54), (34, 19), (38, 11), (44, 6), (52, 6), (58, 11), (62, 19), (62, 54)], N_PINK)
    a.poly([(38, 26), (38, 18), (43, 11), (53, 11), (58, 18), (58, 26)], NAVY, 1.4)
    a.ball(48, 20, 7, 4, NAVY, 0.6, False)
    a.ball(48, 20, 2, 1.4, GOLD, 2.6, False)
    a.box(39, 30, 57, 35, CREAM, 2.8)
    for k in range(4):
        a.rect(41 + k * 4, 32, 42 + k * 4, 33, (RED, BLUE, MINT, PURPLE)[k][2])
    a.box(39, 40, 57, 54, GOLD, 1.8)
    for k in range(5):
        a.rect(41 + k * 4, 41, 41 + k * 4, 53, GOLD[0])
    a.neon([(44, 47), (48, 43), (52, 47), (48, 51)], N_CYAN, 1.0, True)
    a.shine(59, 28, 68)
    a.shadow(54, 57, 26, 7)
    return a.im


def gifts():
    a = Art(96, 80)

    def box(x, y, w, h, r, b):
        a.box(x, y, x + w, y + h, r, 2.2)
        a.box(x - 1, y - 3, x + w + 1, y + 1, r, 2.8)
        m = x + w // 2
        a.rect(m - 1, y - 3, m + 1, y + h, b[3])
        a.rect(m + 1, y - 3, m + 1, y + h, b[1])
        a.poly([(m, y - 4), (m - 7, y - 9), (m - 8, y - 4)], b, 2.6)
        a.poly([(m, y - 4), (m + 7, y - 9), (m + 8, y - 4)], b, 2.4)
    box(34, 21, 20, 14, PURPLE, GOLD)
    box(18, 40, 26, 16, PINK, CREAM)
    box(49, 38, 28, 18, MINT, RED)
    for k in range(3):
        a.flat(star(23 + k * 8, 49 + (k % 2) * 3, 5, 2.6, 1.2), PINK[4])
        a.ball(54 + k * 9, 48, 1.6, 1.6, MINT, 3.2, False)
    a.shine(59, 16, 80)
    a.shadow(54, 57, 37, 7)
    return a.im


def weights():
    """Suporte de halteres do ginásio, com bola de pilates."""
    a = Art(96, 80)
    a.box(16, 52, 70, 56, STEEL, 1.8)
    for x in (19, 66):
        a.box(x, 22, x + 3, 53, STEEL, 2.4)
    for row, y in enumerate((26, 39)):
        a.box(18, y + 7, 70, y + 9, STEEL, 2.8)
        for k in range(3):
            x = 26 + k * 14
            r = (PINK, BLUE, GOLD)[(k + row) % 3]
            a.rect(x - 3, y + 2, x + 5, y + 3, STEEL[4])
            a.box(x - 5, y - 1, x - 3, y + 5, r, 2.3)
            a.box(x + 5, y - 1, x + 7, y + 5, r, 2.0)
    a.ball(77, 45, 12, 12, MINT, 2.6)
    a.line([(69, 40), (77, 38), (86, 41)], 1, MINT[1])
    a.line([(66, 47), (77, 46), (88, 48)], 1, MINT[1])
    a.shine(59, 14, 88)
    a.shadow(52, 57, 41, 6)
    return a.im


def sign(kind):
    """Totem de néon: estrela, coração ou laço num poste com base."""
    a = Art(96, 80)
    a.cyl(39, 54, 56, 57, NAVY, 1.8, 3)
    a.box(46, 30, 49, 54, STEEL, 2.0)
    a.poly([(28, 3), (68, 3), (72, 8), (72, 30), (68, 35), (28, 35), (24, 30), (24, 8)], PURPLE, 0.8)
    if kind == 0:
        a.neon(star(48, 20, 5, 13, 6), N_GOLD, 1.2, True)
    elif kind == 1:
        a.neon(heart(48, 19, 12), N_PINK, 1.2, True)
    else:  # cabeça de vaca
        a.neon([(38, 12), (34, 7), (32, 12), (38, 16), (39, 25), (44, 30), (52, 30), (57, 25), (58, 16), (64, 12), (62, 7), (58, 12), (48, 11), (38, 12)], N_WHITE, 1.0)
        a.neon([(43, 26), (48, 24), (53, 26)], N_PINK, 1.0)
        a.rect(43, 18, 44, 20, N_CYAN, 220)
        a.rect(52, 18, 53, 20, N_CYAN, 220)
    for k in range(9):
        a.rect(29 + k * 4.6, 5, 30 + k * 4.6, 5, (N_CYAN, N_PINK)[k % 2], 220)
        a.rect(29 + k * 4.6, 33, 30 + k * 4.6, 33, (N_CYAN, N_PINK)[(k + 1) % 2], 220)
    a.shine(60, 38, 58)
    a.shadow(53, 58, 17, 5)
    return a.im


def milkbar():
    """Balcão da Fazenda Moomoo: garrafas, copo com canudo e manchas de vaca."""
    a = Art(96, 80)
    a.box(13, 34, 82, 56, CREAM, 2.7)
    m = [(20, 42, 6, 5), (34, 50, 8, 4), (47, 41, 5, 4), (60, 48, 7, 6), (76, 40, 5, 5), (74, 54, 5, 3)]
    for x, y, rx, ry in m:
        for yy in range(35, 56):
            for xx in range(14, 82):
                if ((xx - x) / rx) ** 2 + ((yy - y) / ry) ** 2 + (noise(xx / 3, yy / 3, 9) - 0.5) * 0.8 < 1:
                    a.put(xx, yy, NAVY[1])
    a.box(11, 30, 84, 34, PINK, 2.8)
    for x in (20, 29, 38):
        a.poly([(x - 1, 29), (x - 1, 19), (x + 1, 16), (x + 1, 12), (x + 5, 12), (x + 5, 16), (x + 7, 19), (x + 7, 29)], CREAM, 3.2)
        a.rect(x + 1, 10, x + 5, 12, PINK[2])
        a.rect(x, 22, x + 6, 25, BLUE[2])
    a.cyl(52, 18, 62, 28, PINK, 2.8, 2, CREAM)
    a.line([(58, 17), (62, 6), (67, 5)], 1.6, RED[2])
    a.ball(56, 13, 5, 4, CREAM, 3.0)
    a.ball(56, 8, 2, 2, RED, 2.6)
    a.cyl(71, 22, 79, 29, GOLD, 2.4, 2, CREAM)
    a.shine(59, 12, 83)
    a.shadow(53, 57, 41, 6)
    return a.im


def carousel():
    """Ponyta de carrossel numa mola."""
    a = Art(96, 80)
    a.cyl(28, 53, 67, 57, PURPLE, 2.2, 4)
    for k in range(6):
        a.rect(31 + k * 7, 57, 33 + k * 7, 58, GOLD[3])
    a.rect(47, 2, 50, 54, INK)
    a.rect(48, 2, 49, 54, GOLD[3])
    for y in range(3, 54, 6):
        a.rect(48, y, 49, y + 1, RED[2])
    for x, y in ((32, 48), (40, 51), (58, 51), (66, 46)):
        a.line([(x if x < 48 else x - 4, 36), (x, y)], 4.6, INK)
        a.line([(x if x < 48 else x - 4, 36), (x, y)], 2.8, CREAM[3])
        a.rect(x - 2, y - 1, x + 1, y + 1, STEEL[1])
    a.ball(48, 33, 19, 9, CREAM, 2.8)
    a.poly([(56, 34), (62, 14), (70, 12), (78, 20), (75, 25), (68, 24), (64, 38)], CREAM, 2.7)
    a.poly([(66, 13), (68, 7), (71, 13)], CREAM, 3)
    a.rect(71, 17, 72, 18, INK)
    a.poly([(65, 11), (57, 10), (59, 16), (52, 18), (57, 23), (51, 28), (58, 33), (62, 22)], RED, 2.8)
    a.poly([(30, 30), (18, 24), (22, 31), (14, 33), (22, 37), (18, 43), (30, 38)], RED, 2.8)
    a.poly([(40, 25), (56, 25), (58, 34), (38, 34)], BLUE, 2.4)
    a.rect(39, 33, 57, 34, GOLD[3])
    a.shine(61, 28, 68)
    a.shadow(54, 59, 27, 6)
    return a.im


def low(kind):
    a = Art(96, 80)
    rnd = random.Random(kind + "g")

    def pat(x, y, w):  # sombra de contato
        a.shadow(x + 1, y, w, max(1.6, w * 0.3), 90)
    if kind == "confetti":
        for _ in range(34):
            x, y = rnd.gauss(48, 17), rnd.gauss(56, 7)
            r = rnd.choice((PINK, GOLD, MINT, BLUE, PURPLE))
            if rnd.random() < 0.3:
                a.line([(x, y), (x + 2, y - 1), (x + 4, y + 1)], 1, r[2])
            else:
                a.rect(x, y, x + 1, y, r[3])
                a.rect(x, y + 1, x + 1, y + 1, r[1])
    elif kind == "tickets":
        for x, y, an in ((34, 52, 0.3), (50, 60, -0.4), (62, 52, 0.1)):
            c, s = math.cos(an), math.sin(an)
            q = lambda u, v: (x + u * c - v * s, y + u * s + v * c)
            a.flat([q(-9, -3), (q(9, -3)), q(9, 5), q(-9, 5)], (60, 26, 56), 110)
            a.flat([q(-9, -4), q(9, -4), q(9, 4), q(-9, 4)], GOLD[3])
            a.line([q(4, -4), q(4, 4)], 0.9, GOLD[1])
            a.flat([q(*p) for p in star(-2, 0, 5, 3.4, 1.5)], RED[2])
    elif kind == "coins":
        for _ in range(11):
            x, y = rnd.gauss(48, 12), rnd.gauss(56, 6)
            pat(x, y + 2, 4)
            a.ball(x, y, 3.2, 2.2, GOLD, 2.7)
    elif kind == "medal":
        a.flat(star(48, 56, 5, 24, 10.5), PINK[1])
        for y in range(80):
            for x in range(96):
                if a.px[x, y][3] == 255 and (a.px[x - 1, y][3] == 0 or a.px[x, y - 1][3] == 0):
                    a.put(x, y, PINK[0], 254)
        a.flat(star(48, 56, 5, 17, 7.4), GOLD[2])
        a.flat(star(48, 56, 5, 11, 5), CREAM[3])
        for y in range(80):
            for x in range(96):
                if a.px[x, y][3] > 200 and noise(x / 3, y / 3, 4) > 0.72:
                    a.px[x, y] = (0, 0, 0, 0)
    elif kind == "track":
        for s in (1, 0):  # trilho oval e trenzinho
            for k in range(120):
                an = k * math.tau / 120
                for r in (0, 4):
                    x, y = 48 + math.cos(an) * (32 - r), 55 + math.sin(an) * (15 - r)
                    if s:
                        a.put(x, y + 1, (40, 18, 40), 130)
                    else:
                        a.put(x, y, STEEL[3])
            if s:
                for k in range(22):
                    an = k * math.tau / 22
                    a.line([(48 + math.cos(an) * 33, 55 + math.sin(an) * 16), (48 + math.cos(an) * 27, 55 + math.sin(an) * 10)], 1.4, WOOD[2])
        for x, r in ((40, RED), (50, BLUE), (60, GOLD)):
            pat(x + 1, 73, 5)
            a.box(x - 3, 64, x + 4, 70, r, 2.4)
            a.rect(x - 2, 71, x - 1, 72, INK)
            a.rect(x + 2, 71, x + 3, 72, INK)
        a.box(38, 59, 40, 63, RED, 2.8)
    elif kind == "bags":
        for x, y, r, h in ((38, 58, PINK, 15), (52, 62, MINT, 13), (63, 56, GOLD, 11)):
            pat(x + 1, y + 1, 9)
            a.poly([(x - 6, y - h), (x + 6, y - h), (x + 7, y), (x - 7, y)], r, 2.4)
            a.line([(x - 3, y - h), (x - 2, y - h - 4), (x + 2, y - h - 4), (x + 3, y - h)], 1, r[1])
            a.flat(heart(x, y - h / 2, 3), r[4])
    elif kind == "dice":
        for x, y, r, ch in ((36, 58, BLUE, "A"), (54, 61, RED, "B"), (62, 53, GOLD, "C")):
            pat(x + 1, y + 1, 8)
            a.poly([(x - 5, y - 10), (x - 2, y - 13), (x + 8, y - 13), (x + 5, y - 10)], r, 3.3)
            a.poly([(x + 5, y - 10), (x + 8, y - 13), (x + 8, y - 3), (x + 5, y)], r, 1.0)
            a.box(x - 5, y - 10, x + 4, y - 1, r, 2.3)
            text(a, ch, x - 2, y - 8, r[4])
    elif kind == "bottles":
        a.box(33, 53, 62, 64, WOOD, 2.2)
        for k in range(4):
            x = 36 + k * 7
            a.poly([(x - 1, 60), (x - 1, 48), (x + 0.5, 46), (x + 0.5, 43), (x + 3.5, 43), (x + 3.5, 46), (x + 5, 48), (x + 5, 60)], CREAM, 3.2)
            a.rect(x + 1, 42, x + 3, 43, (PINK, BLUE)[k % 2][2])
        a.box(33, 56, 62, 64, WOOD, 2.2)
        text(a, "MOO", 41, 58, WOOD[4])
        pat(50, 66, 18)
    elif kind == "arrow":  # tapete de boas-vindas
        a.poly([(24, 48), (72, 48), (76, 66), (20, 66)], RED, 1.8, True, 0.2)
        for x in range(21, 76, 3):
            a.rect(x, 67, x, 69, GOLD[2])
        text(a, "OI!", 38, 53, GOLD[3], 2)
    elif kind == "mat":  # colchonete do ginásio, com a marca de mãos
        a.poly([(20, 46), (76, 46), (78, 67), (18, 67)], BLUE, 1.7, True, 0.3)
        a.line([(48, 47), (48, 66)], 1, BLUE[0])
        for x in (33, 63):
            a.flat(star(x, 57, 5, 6, 2.7), BLUE[3])
        pat(50, 69, 28)
    return a.im


NAMES = ["plush", "teddy", "gumball", "claw", "escalator0", "escalator1", "escalator2", "blocks", "slots", "mannequin", "perfume", "cans",
    "records", "jukebox", "gifts", "weights", "sign0", "sign1", "sign2", "milkbar", "carousel",
    "confetti", "tickets", "coins", "medal", "track", "bags", "dice", "bottles", "arrow", "mat"]


def paint_pieces():
    rows = (len(NAMES) + 3) // 4
    out = Image.new("RGBA", (96 * 4, 80 * rows), (0, 0, 0, 0))
    for i, n in enumerate(NAMES):
        im = globals()[n]() if n in globals() else (escalator(int(n[-1])) if n.startswith("esc") else sign(int(n[-1])) if n.startswith("sign") else low(n))
        out.paste(im, ((i % 4) * 96, (i // 4) * 80))
    out.save(f"{MAPS}/goldenrod.png")


# ---------------------------------------------------------------- fachadas, pisos e vitrines

SHOPS = ["toys", "milk", "games", "boutique", "records", "gym", "gallery", "door"]


def awning(a, x, w, r, y=8):
    """Toldo listrado com a barra em bicos."""
    for u in range(w):
        band = r if (u // 4) % 2 == 0 else CREAM
        drop = 6 + (1 if u % 4 in (1, 2) else 0)
        for v in range(drop):
            a.put(x + u, y + v, band[3 if v < 2 else (2 if v < drop - 2 else 1)])
        a.put(x + u, y + drop, INK)


def front(kind, v):
    """Fachada de 64 × 32: letreiro com néon, toldo, vitrine com o que a loja vende e rodapé. `v` alterna o que se vê."""
    a = Art(64, 32)
    wall = {"toys": BLUE, "milk": CREAM, "games": PURPLE, "boutique": PINK, "records": WOOD, "gym": PINK, "gallery": PINK, "door": PURPLE}[kind]
    sub = {"toys": GOLD, "milk": PINK, "games": GOLD, "boutique": GOLD, "records": MINT, "gym": BLUE, "gallery": MINT, "door": RED}[kind]
    for y in range(32):
        for x in range(64):
            a.tone(x, y, wall, 1.35 + (0.4 if y < 8 else -0.2) + (0.5 if x % 32 == 0 else 0))
    a.rect(0, 0, 63, 0, wall[4])
    a.rect(0, 7, 63, 7, INK)
    a.rect(0, 27, 63, 31, INK)
    a.rect(0, 28, 63, 28, sub[2])
    a.rect(0, 29, 63, 30, sub[1])
    if kind == "gallery":  # parede de néon: faixa que corre, pastilhas e nicho
        for y in range(8, 27):
            for x in range(64):
                g = (x + (y // 4 % 2) * 4) % 8 == 0 or y % 4 == 0
                a.put(x, y, PINK[1] if g else (PINK[2] if h2(x // 8 + (y // 4 % 2) * 7, y // 4, 3) > 0.25 else PINK[3]))
        a.neon([(-2, 4), (66, 4)], N_CYAN if v else N_PINK, 1.0)
        a.box(20, 11, 43, 24, NAVY, 0.9)
        if v:
            a.neon(star(32, 18.5, 5, 5.5, 2.6), N_GOLD, 0.8, True)
        else:
            a.neon(heart(32, 17, 5.2), N_PINK, 0.8, True)
        return a.im
    if kind == "door":  # porta de vidro automática
        a.neon([(6, 4), (58, 4)], N_GOLD, 1.0)
        a.box(8, 9, 55, 27, STEEL, 2.4)
        for x0 in (11, 33):
            a.box(x0, 11, x0 + 19, 26, BLUE, 1.1)
            a.line([(x0 + 3, 24), (x0 + 12, 12)], 1.4, BLUE[3])
            a.rect(x0 + (16 if x0 == 11 else 2), 18, x0 + (17 if x0 == 11 else 3), 21, GOLD[3])
        return a.im
    lab = {"toys": "PELUCIAS", "milk": "MOOMOO", "games": "JOGOS", "boutique": "MODA", "records": "RADIO", "gym": "GINASIO"}[kind]
    w = text_w(lab)
    x0 = 32 - w // 2
    a.rect(x0 - 4, 1, x0 + w + 2, 6, INK)
    text(a, lab, x0, 1, {"toys": N_GOLD, "milk": N_WHITE, "games": N_CYAN, "boutique": N_WHITE, "records": N_CYAN, "gym": N_PINK}[kind], 1, 220)
    a.neon([(1, 4), (x0 - 7, 4)], N_PINK, 0.6)
    a.neon([(x0 + w + 6, 4), (63, 4)], N_PINK, 0.6)
    glass = NAVY
    for x1 in (3, 34):
        a.box(x1, 13, x1 + 26, 25, glass, 0.9)
        for x in range(x1, x1 + 27):  # luz de dentro
            a.put(x, 24, glass[2])
            a.put(x, 25, glass[3])
        k = v * 2 + (x1 > 10)
        c = x1 + 13
        if kind == "toys":
            if k % 2:
                for q, r in ((-8, RED), (0, GOLD), (8, MINT)):
                    a.ball(c + q, 21, 3.4, 3.4, r, 2.5)
            else:
                a.ball(c, 19, 5, 5, PINK, 2.7)
                a.poly([(c - 5, 16), (c - 4, 12), (c - 1, 15)], PINK, 2.2, False)
                a.poly([(c + 5, 16), (c + 4, 12), (c + 1, 15)], PINK, 2.2, False)
                a.put(c - 2, 18, INK)
                a.put(c + 2, 18, INK)
                a.box(c - 12, 20, c - 7, 24, BLUE, 2.4)
                a.box(c + 7, 20, c + 12, 24, RED, 2.4)
        elif kind == "milk":
            for q in range(4):
                x = c - 10 + q * 6
                a.box(x, 18, x + 2, 24, CREAM, 3.0)
                a.rect(x, 16, x + 2, 16, (PINK, BLUE)[(q + k) % 2][2])
        elif kind == "games":
            for q in range(3):
                x = c - 10 + q * 8
                a.box(x, 16, x + 5, 24, (RED, PURPLE, BLUE)[(q + k) % 3], 2.2)
                a.rect(x + 1, 17, x + 4, 19, (N_CYAN, N_GOLD, N_PINK)[(q + k) % 3], 220)
        elif kind == "boutique":
            for q, r in ((-7, PINK), (1, GOLD), (9, BLUE)):
                a.poly([(c + q - 2, 15), (c + q + 2, 15), (c + q + 4, 24), (c + q - 4, 24)], r if k % 2 else MINT if q == 1 else r, 2.6)
        elif kind == "records":
            for q in (-7, 2):
                a.ball(c + q, 19, 4.6, 4.6, STEEL, 0.6)
                a.ball(c + q, 19, 1.6, 1.6, (RED, GOLD, MINT, PINK)[(k + (q > 0)) % 4], 2.6, False)
            a.rect(c + 9, 15, c + 11, 24, GOLD[2])
        else:
            a.line([(c - 8, 20), (c + 8, 20)], 1.4, STEEL[3])
            for q in (-9, 7):
                a.box(c + q, 16, c + q + 3, 24, (RED, BLUE)[k % 2], 2.4)
        a.line([(x1 + 2, 22), (x1 + 8, 14)], 1, glass[3])
    awning(a, 0, 64, sub)
    return a.im


def pillar():
    """Coluna de espelho e néon, 32 × 32 de frente (e o tampo, 32 × 16, em cima)."""
    a = Art(32, 48)
    a.box(1, 1, 30, 15, PINK, 2.6)
    a.box(5, 4, 26, 12, PURPLE, 1.6)
    a.flat(star(16, 8.4, 5, 4.4, 2), GOLD[3])
    a.box(1, 16, 30, 46, PINK, 1.9)
    for x in range(4, 28):
        for y in range(20, 42):
            v = 1.4 + 1.3 * (((x + y) % 17) < 4) - 0.6 * (y > 36)
            a.tone(x, y, PURPLE, v)
    a.neon([(6, 41), (6, 21), (25, 21), (25, 41)], N_PINK, 0.8)
    a.neon([(12, 39), (16, 27), (20, 39)], N_CYAN, 0.8)
    a.rect(1, 43, 30, 43, GOLD[3])
    a.rect(1, 44, 30, 46, GOLD[1])
    a.rect(0, 47, 31, 47, INK)
    return a.im


def kiosk(kind):
    """Quiosque de 96 × 48 (6 × 3 tiles): tampo de 16 e balcão de 32."""
    r, s = ((PINK, "MOO"), (BLUE, "INFO"))[kind]
    a = Art(96, 48)
    a.box(1, 1, 94, 18, CREAM, 2.7)
    for x in range(4, 92, 11):
        c = (GOLD, PINK, MINT, BLUE, RED, PURPLE)[(x // 11 + kind) % 6]
        if (x // 11) % 3 == 0:
            a.box(x, 4, x + 7, 12, c, 2.4)
        elif (x // 11) % 3 == 1:
            a.ball(x + 4, 8, 4, 4, c, 2.6)
        else:
            a.cyl(x + 2, 5, x + 6, 11, c, 2.6, 1)
    a.box(1, 19, 94, 46, r, 1.8)
    for x in range(1, 95):
        if (x // 8) % 2:
            for y in range(20, 45):
                a.put(x, y, CREAM[2 if y > 36 else 3])
    a.rect(26, 24, 69, 40, INK)
    a.box(28, 26, 67, 38, NAVY, 0.9)
    text(a, s, 48 - text_w(s), 27, N_PINK if kind == 0 else N_CYAN, 2, 220)
    a.rect(1, 43, 94, 43, GOLD[3])
    a.rect(1, 44, 94, 46, GOLD[1])
    a.rect(0, 47, 95, 47, INK)
    return a.im


def case(state):
    """Vitrine de 64 × 48 (4 × 3 tiles) com o prêmio dentro: inteira, trincada ou o que sobra no chão."""
    a = Art(64, 48)
    if state < 2:
        for y in range(48):
            for x in range(64):
                a.tone(x, y, BLUE, 1.5 - 0.4 * (y > 18) + 0.5 * (noise(x / 9, y / 9, 6) - 0.5))
        a.box(1, 1, 62, 46, GOLD, 2.2)
        a.box(4, 3, 59, 15, BLUE, 2.6)
        a.box(4, 18, 59, 38, NAVY, 1.4)
        for y in range(30, 39):  # veludo
            a.rect(4, y, 59, y, RED[1 if y > 31 else 2])
        a.box(20, 21, 43, 33, WOOD, 2.2)  # o baú
        a.box(20, 18, 43, 24, WOOD, 2.8)
        for x in (22, 39):
            a.rect(x, 18, x + 2, 33, GOLD[2])
        a.box(29, 22, 34, 28, GOLD, 2.9)
        a.rect(31, 24, 32, 26, INK)
        for x, y in ((12, 22), (51, 21), (10, 31), (53, 31)):
            a.flat(star(x, y, 4, 3.4, 0.9), N_WHITE, 220)
        a.box(4, 41, 59, 45, PINK, 2.0)
        text(a, "PREMIO", 21, 41, N_GOLD, 1, 220)
        for d in (0, 5):
            for y in range(4, 38):
                x = 30 - y * 0.55 + d
                if (y < 15 or y > 18) and bayer(x, y) < 0.62:
                    a.put(x, y, BLUE[4])
                    a.put(x + 26, y, BLUE[4])
        if state == 1:
            rnd = random.Random(4)
            for k in range(11):
                an = k * math.tau / 11 + rnd.random() * 0.4
                x, y, pts = 34.0, 26.0, []
                for q in range(6):
                    pts.append((x, y))
                    x += math.cos(an) * 6
                    y += math.sin(an) * 5
                    an += rnd.uniform(-0.5, 0.5)
                a.line([p for p in pts if 4 < p[0] < 59 and 3 < p[1] < 39], 1, (255, 255, 255))
        a.rect(0, 47, 63, 47, INK)
        return a.im
    for y in range(48):  # base vazia: veludo, moldura caída e cacos
        for x in range(64):
            edge = min(x, y, 63 - x, 47 - y)
            a.tone(x, y, RED, 1.2 + 0.7 * (noise(x / 5, y / 4, 11) - 0.5))
            if edge < 4:
                a.put(x, y, GOLD[2] if edge in (1, 2) and noise(x / 6, y / 6, 12) > 0.3 else (INK if edge in (0, 3) else GOLD[0]))
    rnd = random.Random(7)
    for _ in range(46):
        x, y = rnd.randint(2, 61), rnd.randint(2, 45)
        if 18 < x < 46 and 12 < y < 36 and rnd.random() < 0.7:
            continue
        r = rnd.uniform(1.5, 4)
        an = rnd.random() * 6.28
        a.flat([(x + math.cos(an + q) * r, y + math.sin(an + q) * r * 0.8) for q in (0, 2.0, 3.7)], BLUE[3 if rnd.random() < 0.6 else 4])
    return a.im


def floor(kind):
    """Piso de 64 × 64 que se repete."""
    a = Art(64, 64)
    for y in range(64):
        for x in range(64):
            n = (noise(x / 8 % 8, y / 8 % 8, kind) - 0.5) * 0.2
            if kind == 0:  # galeria: xadrez grande encerado com losango na junta
                q = (x // 32 + y // 32) % 2
                lx, ly = x % 32, y % 32
                r = (FLOOR_A, FLOOR_B)[q]
                v = 2 + n + (0.8 if lx == 1 or ly == 1 else 0) - (0.9 if lx == 31 or ly == 31 else 0)
                a.tone(x, y, r, v + (0.55 if (lx + ly) in range(20, 25) or (lx + ly) in range(28, 30) else 0))
                if lx == 0 or ly == 0:
                    a.put(x, y, FLOOR_A[0])
                d = min(lx, 32 - lx) + min(ly, 32 - ly)
                if d < 7:
                    a.put(x, y, FLOOR_A[0] if d == 6 else (FGOLD[1] if d > 2 else FGOLD[2]))
            elif kind == 1:  # brinquedos: tapete de encaixe
                i, j = x // 32, y // 32
                lx, ly = x % 32, y % 32
                for bx, by, di, dj in ((32, 16, 0, 0), (0, 16, -1, 0), (16, 32, 0, 0), (16, 0, 0, -1)):  # o pino entra no vizinho da direita e de baixo
                    if (lx - bx) ** 2 + (ly - by) ** 2 < 22 and (bx == 0 or by == 0):
                        i, j = i + di, j + dj
                r = (FBLUE, FGOLD2, FMINT, FROSE)[(i % 2) + 2 * (j % 2)]
                a.tone(x, y, r, 2 + n + (0.4 if (x + y) % 8 == 0 and (x - y) % 8 == 0 else 0))
            elif kind == 2:  # leiteria: linóleo claro com manchas de vaca
                m = min(((x - cx + 32) % 64 - 32) ** 2 / rx ** 2 + ((y - cy + 32) % 64 - 32) ** 2 / ry ** 2
                    for cx, cy, rx, ry in ((14, 12, 12, 8), (24, 17, 8, 6), (48, 30, 11, 9), (41, 36, 7, 5), (16, 46, 9, 8), (58, 56, 9, 6)))
                m += (noise(x / 4 % 16, y / 4 % 16, 21) - 0.5) * 0.5
                a.tone(x, y, FCREAM if m > 1 else FPLUM, 2 + n + (-0.9 if x % 32 == 0 or y % 32 == 0 else 0))
            elif kind == 3:  # jogos: carpete com moedas e estrelas
                a.tone(x, y, FPURPLE, 1.6 + (h2(x, y, 5) - 0.5) * 0.9)
            elif kind == 4:  # butique: mármore rosado com filete dourado
                w = abs(noise(x / 16 % 4 + 9, y / 11 % 5.82, 31) - 0.5)
                a.tone(x, y, FMARBLE, 2.6 + n - (1.1 if w < 0.035 else 0) + (0.4 if (x + y) % 64 in range(10, 16) else 0))
                d = abs((x + 32) % 64 - 32) + abs((y + 32) % 64 - 32)
                if d in (31, 32):
                    a.put(x, y, FGOLD[1])
                elif d == 33:
                    a.put(x, y, FMARBLE[0])
            elif kind == 5:  # rádio: taco em cestaria
                b = (x // 16 + y // 16) % 2
                w = x if b else y
                a.tone(x, y, FWOOD, 1.9 + (h2(x // 16 * 4 + (w % 16) // 4, y // 16 * 4 + b, 8) - 0.5) * 1.1 + n - (1.0 if w % 4 == 0 else 0) - (0.8 if (y if b else x) % 16 == 0 else 0))
            elif kind == 6:  # ginásio: lona cor-de-rosa com costura
                a.tone(x, y, FROSE, 2.4 + n + (0.3 if (x // 2 + y // 2) % 4 == 0 else 0))
                if x % 64 in (0, 1) or y % 64 in (0, 1):
                    a.put(x, y, FROSE[1])
                elif (x % 64 in (4, 60) and y % 6 < 3) or (y % 64 in (4, 60) and x % 6 < 3):
                    a.put(x, y, FROSE[4])
            else:  # palco: tábua clara com ponto de luz
                a.tone(x, y, FWOOD, 2.4 + n - (1.3 if y % 8 == 0 else 0) - (0.9 if (x + (y // 8) * 23) % 64 == 0 else 0))
    if kind == 3:
        for x, y, c in ((12, 14, 0), (44, 10, 1), (28, 34, 1), (56, 40, 0), (10, 52, 1), (40, 56, 0)):
            if c:
                a.poly(star(x, y, 5, 5.5, 2.4), FGOLD, 1.4, False)
            else:
                a.ball(x, y, 4.5, 4.5, FROSE, 1.8, False)
                a.rect(x - 4, y, x + 3, y, FPURPLE[0])
                a.rect(x - 1, y - 1, x, y + 1, FCREAM[3])
    if kind == 5:
        for r in (13, 10, 7):  # um disco marchetado
            for k in range(160):
                a.put(32 + math.cos(k * math.tau / 160) * r, 32 + math.sin(k * math.tau / 160) * r, FWOOD[0])
        a.ball(32, 32, 4, 4, FROSE, 2.0, False)
    return a.im


# Pisos: as mesmas cores das lojas, apagadas e escuras, para a horda e os avisos saltarem.
FLOOR_A = ramp("36203a 55324f 6d4364 81546f 9a6d80")
FLOOR_B = ramp("5a3c55 7a586b 93707e a98893 c3a5a8")
FCREAM = ramp("5f4b5c 7f6a76 9a868c b19e9e c8b8b2")
FPLUM = ramp("241a34 33264a 43345e 544472 6a5a88")
FBLUE = ramp("26305a 35467a 46609a 5a78b0 7494c4")
FMINT = ramp("1f4650 2e6468 40807e 589a92 78b4a6")
FROSE = ramp("4e2446 743a5e 95536f b06c82 cc8c9a")
FGOLD = ramp("4a3020 80592e b08a44 d4b466 ecd898")
FGOLD2 = ramp("5a3c30 86603e a5824e bc9c62 d2b680")
FPURPLE = ramp("1e1438 2c1e50 3c2a68 503a82 6a529c")
FMARBLE = ramp("5e4a60 847084 a28c9a b9a4ac cebec0")
FWOOD = ramp("2e1a22 4a2c2c 64403a 7e5648 9a7058")


def paint_shop():
    """512 × 224: fachadas (duas linhas de 8), coluna + quiosques + tampo do muro, oito pisos, vitrines."""
    out = Image.new("RGBA", (512, 224), (0, 0, 0, 0))
    for i, k in enumerate(SHOPS):
        out.paste(front(k, 0), (i * 64, 0))
        out.paste(front(k, 1), (i * 64, 32))
    out.paste(pillar(), (0, 64))
    out.paste(kiosk(0), (32, 64))
    out.paste(kiosk(1), (128, 64))
    for s in range(3):
        out.paste(case(s), (224 + s * 64, 64))
    for k in range(8):
        out.paste(floor(k), (k * 64, 112))
    out.save(f"{MAPS}/goldenrod_shop.png")


# ---------------------------------------------------------------- bola: Miltank enrolada e bola de corda

BALL, SPIN, DIRS = 44, 8, 8


def sphere(skin, r, d, f):
    """Esfera de raio `r` rolando para a direção `d` (0 leste, sentido horário na tela), no quadro `f` de SPIN; luz fixa."""
    a = Art(BALL, BALL)
    an = d * math.tau / DIRS
    ux, uy = math.cos(an), math.sin(an)
    roll = f * math.tau / SPIN
    c = BALL / 2
    for y in range(BALL):
        for x in range(BALL):
            dx, dy = (x + 0.5 - c) / r, (y + 0.5 - c) / r
            q = dx * dx + dy * dy
            if q <= 1.0:
                z = math.sqrt(1 - q)
                along, side = dx * ux + dy * uy, dy * ux - dx * uy
                th = (math.atan2(along, z) - roll) % math.tau  # o topo anda para a frente
                rm, v = skin(th, side)
                tone = v - 0.55 + 1.9 * (z * 0.55 - dx * 0.5 - dy * 0.62) - 0.35
                a.tone(x, y, rm, tone)
            elif q <= ((r + 1.15) / r) ** 2:
                a.put(x, y, INK)
    return a.im


def cow(th, s):
    """Pele da Miltank enrolada: capuz com chifres e orelhas, focinho, barriga com tetas, cascos e o rabo por cima."""
    def near(t0, s0, rt, rs):
        dt = (th - t0 + math.pi) % math.tau - math.pi
        return (dt / rt) ** 2 + ((s - s0) / rs) ** 2 < 1
    if near(1.05, 0.23, 0.10, 0.09) or near(1.05, -0.23, 0.10, 0.09):
        return [INK] * 5, 2
    if near(1.0, 0.25, 0.2, 0.15) or near(1.0, -0.25, 0.2, 0.15):
        return CREAM, 3.4
    if near(1.42, 0.0, 0.2, 0.26):
        return PINK, 3.4 if not (near(1.42, 0.1, 0.06, 0.05) or near(1.42, -0.1, 0.06, 0.05)) else 1
    if near(1.2, 0.0, 0.52, 0.46):
        return PINK, 2.8
    if near(0.36, 0.52, 0.24, 0.13) or near(0.36, -0.52, 0.24, 0.13):
        return CREAM, 3.2  # chifres
    if near(0.85, 0.0, 0.85, 0.66):
        return NAVY, 2.2
    if near(3.0, 0.0, 0.85, 0.55):
        for t0 in (2.75, 3.25):
            for s0 in (-0.2, 0.2):
                if near(t0, s0, 0.11, 0.09):
                    return PINK, 2.0
        return GOLD, 3.4
    for t0 in (2.0, 4.15):
        if near(t0, 0.5, 0.27, 0.2) or near(t0, -0.5, 0.27, 0.2):
            return NAVY, 2.0
    if near(5.2, 0.0, 0.5, 0.05):
        return NAVY, 1.6
    if near(4.72, 0.0, 0.17, 0.14):
        return NAVY, 2.2
    return PINK, 2.6


def windup(th, s):
    """Bola de corda da Whitney: gomos cor-de-rosa e creme, faixa azul e estrela dourada dos dois lados."""
    if abs(s) > 0.80:
        return GOLD, 2.6
    if abs(abs(s) - 0.80) < 0.06:
        return [INK] * 5, 2
    if abs(s) < 0.13:
        return BLUE, 2.4 if int(th / math.tau * 16) % 2 else 3.6
    if abs(abs(s) - 0.16) < 0.03:
        return [INK] * 5, 2
    t = (th / math.tau * 8) % 2
    return (PINK, 2.5) if t < 1 else (CREAM, 2.8)


def paint_ball():
    """goldenrod_ball.png: 8 quadros (colunas) × 8 direções (linhas) de 44 px; goldenrod_toy.png: o mesmo para a bola de corda."""
    for name, skin, r in (("goldenrod_ball", cow, 18.5), ("goldenrod_toy", windup, 15.5)):
        out = Image.new("RGBA", (BALL * SPIN, BALL * DIRS), (0, 0, 0, 0))
        for d in range(DIRS):
            for f in range(SPIN):
                out.paste(sphere(skin, r, d, f), (f * BALL, d * BALL))
        out.save(f"{MAPS}/{name}.png")


# ---------------------------------------------------------------- miudezas do chão e do ar

def paint_bits():
    """goldenrod_bits.png, células de 32 px: garrafa (4 quadros de brilho), casco, estrela de batida 1 a 5, estrela tonta (4), caco (2)."""
    out = Image.new("RGBA", (32 * 16, 32), (0, 0, 0, 0))
    cells = []
    for f in range(4):  # garrafa de leite
        a = Art(32, 32)
        a.poly([(11, 27), (11, 15), (13, 11), (13, 6), (19, 6), (19, 11), (21, 15), (21, 27)], CREAM, 3.4, True, 1.0)
        a.box(13, 4, 18, 6, PINK, 2.6)
        a.rect(11, 17, 20, 23, BLUE[2])
        a.poly(heart(16, 20, 3.4), PINK, 3.2, False)
        a.rect(12, 14, 12, 25, (255, 255, 255))
        k = [(6, 9), (26, 13), (25, 5), (5, 21)][f]
        a.rect(k[0] - 1, k[1], k[0] + 1, k[1], N_WHITE)
        a.rect(k[0], k[1] - 1, k[0], k[1] + 1, N_WHITE)
        a.shadow(17, 28, 8, 3)
        cells.append(a)
    a = Art(32, 32)  # casco: duas metades, apontando para +x
    for sg in (-1, 1):
        a.poly([(24, 16 + sg * 1.6), (22, 16 + sg * 6), (13, 16 + sg * 8.5), (8, 16 + sg * 6), (9, 16 + sg * 2)], [(255, 255, 255)] * 5, 2)
    cells.append(a)
    for n in range(1, 6):  # batida: estrela com tantas pontas de força quantas batidas
        a = Art(32, 32)
        r = [GOLD, GOLD, RED, RED, PURPLE][n - 1]
        a.poly(star(16, 16, 9, 15, 9.5, 0.2), r, 2.4)
        a.poly(star(16, 16, 9, 9.5, 6.5, 0.2), CREAM, 3.4, False)
        for k in range(n):
            x = 16 + (k - (n - 1) / 2) * 3
            a.rect(x - 1, 12 + abs(k - (n - 1) / 2), x, 18 + abs(k - (n - 1) / 2), INK)
        cells.append(a)
    for f in range(4):  # estrelinha da tontura
        a = Art(32, 32)
        a.poly(star(16, 16, 5, 7, 3, -math.pi / 2 + f * 0.31), GOLD, 3)
        cells.append(a)
    for f in range(2):
        a = Art(32, 32)
        a.poly([(10, 18), (17, 9), (23, 20)] if f else [(9, 12), (22, 14), (14, 22)], BLUE, 3.4)
        cells.append(a)
    for i, c in enumerate(cells):
        out.paste(c.im, (i * 32, 0))
    out.save(f"{MAPS}/goldenrod_bits.png")


# ---------------------------------------------------------------- arena

def post(state):
    """Coluna de espelho da arena, 64 × 88, pé em (32, 80): acesa ou trincada e apagada."""
    a = Art(64, 88)
    a.shadow(38, 79, 26, 8)
    a.box(17, 5, 46, 35, PINK, 2.7 if state == 0 else 1.6)
    a.box(21, 9, 42, 31, PURPLE, 1.6 if state == 0 else 0.6)
    a.poly(star(32, 21, 5, 9, 4), GOLD, 2.9 if state == 0 else 0.9)
    a.box(17, 36, 46, 79, PINK, 2.0 if state == 0 else 1.0)
    for x in range(20, 44):
        for y in range(40, 74):
            a.tone(x, y, PURPLE, (1.5 if state == 0 else 0.4) + 1.3 * (((x + y) % 19) < 4) - 0.6 * (y > 66))
    n = lambda c: c if state == 0 else tuple(int(v * 0.35) for v in c)
    a.neon([(22, 72), (22, 42), (41, 42), (41, 72)], n(N_PINK), 1.0)
    a.neon(heart(31.5, 56, 7), n(N_CYAN), 1.0, True)
    a.rect(17, 75, 46, 75, GOLD[3 if state == 0 else 1])
    a.rect(17, 76, 46, 79, GOLD[1 if state == 0 else 0])
    if state:
        for pts in ([(20, 48), (27, 54), (25, 60), (34, 63), (31, 71), (36, 78)], [(46, 44), (38, 50), (34, 63)], [(19, 24), (28, 20), (33, 26), (45, 22)], [(27, 54), (36, 46), (35, 38)]):
            a.line(pts, 2.4, INK)
            a.line([(x + 1, y - 1) for x, y in pts], 0.9, (255, 255, 255))
        for x, y in ((18, 82), (45, 83), (27, 84), (39, 81)):
            a.box(x, y - 1, x + 2, y, PURPLE, 2.6)
    return a.im


def badge(size=128):
    """Insígnia Planície no centro do ringue: losango dourado facetado sobre a roda cor-de-rosa e branca."""
    a = Art(size, size)
    c = size / 2
    for y in range(size):
        for x in range(size):
            d = math.hypot(x + 0.5 - c, y + 0.5 - c)
            an = math.atan2(y - c, x - c)
            if d < c - 1:
                if d > c - 5:
                    a.tone(x, y, CREAM, 2.6)
                elif d > c - 7 or 44 < d < 46:
                    a.put(x, y, PINK[0])
                elif d > 46:
                    a.tone(x, y, PINK if int((an / math.tau + 0.5) * 20) % 2 else CREAM, 2.2 if int((an / math.tau + 0.5) * 20) % 2 else 2.0)
                else:
                    a.tone(x, y, PINK, 1.6)
    R = 36
    v = [(c, c - R), (c + R, c), (c, c + R), (c - R, c)]
    w = [(c, c - R * 0.52), (c + R * 0.52, c), (c, c + R * 0.52), (c - R * 0.52, c)]
    for k, t in enumerate((2.4, 1.0, 1.4, 3.2)):
        a.poly([v[k], v[(k + 1) % 4], w[(k + 1) % 4], w[k]], GOLD, t, True, 0.3, False)
    a.poly(w, GOLD, 2.8, True, 0.8)
    a.line([(c - 9, c - 1), (c - 1, c - 9)], 1.6, (255, 255, 255))
    return a.im


def paint_arena():
    out = Image.new("RGBA", (128, 88), (0, 0, 0, 0))
    out.paste(post(0), (0, 0))
    out.paste(post(1), (64, 0))
    out.save(f"{ARENA}/post.png")
    badge().save(f"{ARENA}/crest.png")


def paint_card():
    """Fundo do cartão, 480 × 270: a galeria à noite, com dois andares de lojas, as escadas rolantes e o letreiro da cidade."""
    a = Art(480, 270)
    for y in range(270):
        for x in range(480):
            a.tone(x, y, PURPLE, 0.5 + y / 270 * 0.5)
    # Vidro do teto: noite da cidade grande.
    for y in range(0, 62):
        for x in range(480):
            a.tone(x, y, NAVY, 0.2 + y / 90)
    rnd = random.Random(3)
    x = 0
    while x < 480:
        w, h = rnd.randint(16, 34), rnd.randint(16, 46)
        a.rect(x, 62 - h, x + w, 61, (26, 20, 54))
        for yy in range(64 - h, 60, 4):
            for xx in range(x + 2, x + w - 1, 4):
                if rnd.random() < 0.42:
                    a.rect(xx, yy, xx + 1, yy + 1, rnd.choice((N_GOLD, N_PINK, N_CYAN, GOLD[2])))
        x += w + rnd.randint(-2, 3)
    for x in range(0, 480, 60):
        a.rect(x, 0, x + 2, 62, STEEL[1])
        a.rect(x, 0, x, 62, STEEL[3])
    a.rect(0, 60, 479, 63, STEEL[2])

    def strip(y, off, first):
        for k in range(9):
            im = front(SHOPS[(k + first) % 7], k % 2)
            a.im.paste(im, (k * 64 - off, y), im)
    strip(64, 20, 4)
    for y in range(96, 112):  # sacada
        for x in range(480):
            a.tone(x, y, PINK, 2.6 if y < 99 else 1.0)
            if y >= 99 and x % 8 < 2:
                a.put(x, y, STEEL[3])
            if y == 111:
                a.put(x, y, INK)
    strip(112, 44, 0)
    for y in range(144, 270):  # piso encerado em perspectiva, com o reflexo das lojas
        k = (y - 140) / 130
        for x in range(480):
            u, v = (x - 240) / (0.25 + k * 1.5), 40 / (k + 0.06)
            q = (int(math.floor(u / 26)) + int(math.floor(v / 26))) % 2
            a.tone(x, y, FLOOR_A if q else FLOOR_B, 1.6 + k)
            src = 143 - (y - 144)
            if src > 64 and bayer(x, y) < 0.55 * (1 - (y - 144) / 80):
                c = a.px[x, src]
                a.put(x, y, tuple(int(c[i] * 0.55 + 40) for i in range(3)))
    def put(im, x, foot, k=1):
        im = im.resize((im.width * k, im.height * k), 0)
        a.im.alpha_composite(im, (x - 48 * k, foot - 58 * k))
    put(escalator(0), 150, 152)
    put(escalator(1), 330, 152)
    for x in (60, 420):
        im = pillar()
        a.im.alpha_composite(im.resize((64, 96), 0), (x - 32, 92))
    put(sign(2), 240, 160)
    put(plush(), 70, 240, 2)
    put(gumball(), 420, 232, 2)
    put(gifts(), 330, 205)
    put(cans(), 172, 206)
    # Letreiro da cidade.
    a.poly([(112, 10), (368, 10), (374, 16), (374, 46), (368, 52), (112, 52), (106, 46), (106, 16)], PURPLE, 0.7)
    w = text_w("GOLDENROD") * 5
    text(a, "GOLDENROD", 241 - w // 2, 21, INK, 5)
    text(a, "GOLDENROD", 240 - w // 2, 19, N_PINK, 5)
    for k in range(43):
        a.rect(112 + k * 6, 13, 113 + k * 6, 14, (N_GOLD, N_CYAN)[k % 2])
        a.rect(112 + k * 6, 48, 113 + k * 6, 49, (N_GOLD, N_CYAN)[(k + 1) % 2])
    a.im.convert("RGB").save(f"{ARENA}/card.png")


JOBS = {k[6:]: v for k, v in list(globals().items()) if k.startswith("paint_")}
if __name__ == "__main__":
    for job in sys.argv[1:] or JOBS:
        JOBS[job]()
        print(job)
