#!/usr/bin/env python3
"""Arte da Torre Sino (plano docs/plans/2026-12-24-johto.md, J13): as peças do mapa (assets/maps/bell.png, células de 96 × 80, na
ordem de BellArt.Piece). Os golpes e a arena são de tools/paint_bell_arena.py. Em px de arte (1 px = 2 px de mundo), luz de
cima-esquerda. Usa as ferramentas de paint_alph.py e paint_azalea.py. Só PIL.
Uso: python3 tools/paint_bell.py; depois godot --headless --import
"""
import math
import random
from PIL import Image
from paint_alph import Art, MAPS, bayer, h2, mask, noise, rgb
from paint_azalea import ball, box, cyl, fill, line, oval, shadow

W, H, FX, FY = 96, 80, 48, 58


def ramp(s):
    return [rgb(c) for c in s.split()]


GOLD = ramp("3a2412 6c451c a37226 d29d38 f0cb62 fff2ba")
BRASS = ramp("33251a 5b452a 86693c b08d52 d3b577 f1dfae")  # dourado velho, das peças de enfeite
LACQ = ramp("0b181d 142a31 1e4149 2d5d63 4a8583 93c0b2")
MAPLE = ramp("351220 5b1d2c 84303b a84a4c c86f62 e5a187")
GINKGO = ramp("41351a 6b5a26 978238 bda652 d8c67c f0e6b4")
WOOD = ramp("2c2019 4d392a 735840 987858 bb9c77 dcc4a0")
STONE = ramp("22252b 3d4349 5e666b 858c8c abb0a9 d2d4c8")
GLASS = ramp("1e4a5c 34768a 5fa9b8 96d2d6 c8efea ffffff")
MOSS = ramp("26301c 3b4a27 566734 768645 9aa65f bfc78a")
PAPER = ramp("6b6154 978b78 bcb19b d9d0ba eee8d6 fffdf2")
INK = rgb("15110f")
RIBBON = [rgb(c) for c in ("c25a86", "e0b04a", "6fae8c", "5d8fc4", "8d70b8")]


def bed(a, x0, x1, y, seed, what=MOSS, tall=3):
    """O chão que sobe no pé da peça: musgo no pátio, folhas varridas nos andares de cima."""
    n = x1 - x0
    for x in range(x0, x1):
        u = (x - x0) / n
        top = tall * math.sin(math.pi * u) ** 0.6 * (0.4 + 0.9 * noise(x / 5, seed, 5))
        low = 2.4 * math.sin(math.pi * u) ** 0.5 * (0.5 + noise(x / 4, seed, 6))
        for d in range(-int(top), int(low) + 1):
            t = 3.0 - (d + top) * 0.5 + (bayer(x, y + d) - 0.5) * 1.2
            a.put(x, y + d, what[max(1, min(4, int(round(t))))])


def leaves(a, x0, x1, y0, y1, n, seed, r=MAPLE):
    """Folhas soltas, foscas: três px cada."""
    rnd = random.Random(seed)
    for _ in range(n):
        x, y = rnd.randint(x0, x1), rnd.randint(y0, y1)
        c = (r if rnd.random() < 0.7 else GINKGO)[rnd.choice((2, 3, 3, 4))]
        a.put(x, y, c)
        a.put(x + 1, y, c)
        a.put(x + rnd.randint(0, 1), y - 1, r[2] if rnd.random() < 0.5 else c)


def roof(a, cx, y, half, tall, r=LACQ, cap=GOLD, seed=1):
    """Telhadinho de beiral virado para cima: telha vidrada em gomos, cumeeira e pontas de ouro."""
    for x in range(-half, half + 1):
        u = abs(x) / half
        top = -tall * (1 - u) ** 0.55
        eave = 2.0 - 5.0 * u ** 3.2
        for d in range(int(round(top)), int(round(eave)) + 1):
            g = (x + half) % 5
            t = 3.4 - (d - top) / (tall + 2) * 1.3 + (0.9 if g == 1 else -1.4 if g == 4 else 0) - x / half * 0.8
            c = r[max(0, min(5, int(round(t + (bayer(x + 50, d + 50) - 0.5) * 0.5))))]
            if d >= int(round(eave)) - 1:
                c = cap[4 if d < int(round(eave)) else 2]
            a.put(cx + x, y + d, c)
    for x in range(-int(half * 0.34), int(half * 0.34) + 1):
        a.put(cx + x, y - tall - 1, cap[5 if x < 0 else 4])
        a.put(cx + x, y - tall, cap[2])
    for s in (-1, 1):
        for q in range(3):
            a.put(cx + s * (half + q // 2), y - 3 - q, cap[4 - q // 2])


def dome(w, h, r, seed, bands=True, relief=False):
    """Corpo de sino numa tela própria; devolve função tom(i, j) já pintada para poder inclinar."""
    b = Art(w + 8, h + 6)
    cx = (w + 8) / 2
    for j in range(h):
        v = j / (h - 1)
        half = w / 2 * (0.62 * math.sin(min(1, v * 3.2) * math.pi / 2) + 0.24 * v + 0.14 * max(0, (v - 0.78) / 0.22) ** 1.4)
        for i in range(int(cx - half), int(cx + half) + 1):
            u = (i + 0.5 - cx) / max(1, half)
            t = 4.7 - 3.6 * abs(u + 0.34) ** 1.25
            if bands:
                if j in (int(h * 0.36), int(h * 0.74)):
                    t -= 1.7
                elif j in (int(h * 0.36) + 1, int(h * 0.74) + 1):
                    t += 0.6
                if h * 0.14 < j < h * 0.34 and j % 4 == 1 and int(i - cx + 40) % 5 == 0:
                    t += 1.2
                if h * 0.14 < j < h * 0.34 and j % 4 == 2 and int(i - cx + 40) % 5 == 0:
                    t -= 1.0
            if j >= h - 2:
                t = 4.6 - 3.0 * abs(u + 0.3) if j == h - 2 else 1.2
            t += (bayer(i, j) - 0.5) * 0.7 + (noise(i / 4, j / 4, seed) - 0.5) * 0.6
            b.put(i, j + 4, r[max(0, min(5, int(round(t))))])
    if relief:  # a ave de asas abertas, em relevo
        for x, y in BIRD:
            b.put(int(cx) + x, 4 + int(h * 0.54) + y, r[5])
            if not (x + 1, y + 1) in BIRD:
                b.put(int(cx) + x + 1, 4 + int(h * 0.54) + y + 1, r[1])
    for i in range(-3, 4):  # alça
        for q in range(4):
            if abs(i) > 1 or q < 2:
                b.put(int(cx) + i, q + 1, r[4 if i < 0 else 2])
    return b


BIRD = [(x, y) for y, row in enumerate((
    "..#.......#..",
    ".##...#...##.",
    "###..###..###",
    ".####.#.####.",
    "..#######.#..",
    "....###......",
    "...#.#.#.....",
    "..#..#..#....")) for x, v in enumerate(row, -6) if v == "#"]


def hang(a, b, cx, y, lean):
    """Cola a tela `b` pendurada em (cx, y), inclinada: o alto fica, a boca vai para o lado."""
    for j in range(b.h):
        dx = int(round(lean * j / b.h))
        for i in range(b.w):
            p = b.px[i, j]
            if p[3]:
                a.put(cx - b.w // 2 + i + dx, y + j, p[:3], p[3])


def bell_gold(lean):
    a = Art(W, H)
    for x in (-24, 20):
        box(a, FX + x - 2, FY - 4, 9, 6, lambda i, j: 4.2 - i * 0.3 - j * 0.2, STONE, 4)
        cyl(a, FX + x, FY - 40, 5, 37, LACQ, 5, 4.4)
        for j in (6, 30):
            for i in range(5):
                a.put(FX + x + i, FY - 40 + j, GOLD[4 - i // 2])
    box(a, FX - 27, FY - 41, 55, 4, lambda i, j: 4.4 - j * 0.7, LACQ, 6, 0.3)
    roof(a, FX, FY - 44, 34, 8)
    hang(a, dome(26, 25, GOLD, 7), FX, FY - 38, lean)
    if lean:
        for k in (0, 1):  # o badalo aparece
            a.put(FX - (1 if lean > 0 else -1) * 2 + k, FY - 6, GOLD[1])
    a.outline(INK)
    for x in (-22, 22):
        bed(a, FX + x - 8, FX + x + 9, FY + 2, 11 + x, MOSS, 3)
    shadow(a, FX + 4, FY + 3, 34, 6)
    leaves(a, FX - 18, FX + 16, FY, FY + 5, 7, 3)
    return a


def bell_glass(lean):
    a = Art(W, H)
    for x, top in ((-25, 45), (21, 45)):  # armação de bambu
        for j in range(top):
            ring = j % 13 == 6
            for i in range(4):
                a.put(FX + x + i, FY - top + j, MOSS[2] if ring else (GINKGO[(4, 4, 3, 1)[i]]))
    for x in range(-29, 30):
        for j in range(3):
            a.put(FX + x, FY - 46 + j, GINKGO[(4, 3, 1)[j]])
    for s in (-1, 1):
        for q in range(7):
            a.put(FX + s * 23 - s * q, FY - 43 + q // 2, PAPER[3])  # amarras
    for cx, w, h, s in ((0, 25, 18, 1), (-17, 11, 9, 2), (17, 11, 9, 3)):
        k = 1 if cx == 0 else 0.6
        top = FY - 42
        for q in range(5):
            a.put(FX + cx, top + q, PAPER[4])
        b = Art(w + 6, h + 2)
        for j in range(h):
            half = w / 2 * math.sin(min(1.0, (j + 1.2) / h * 0.72 + 0.12) * math.pi) ** 0.6
            for i in range(int(-half), int(half) + 1):
                u = i / max(1, half)
                edge = abs(u) > 0.80 or j == 0 or j == h - 1
                t = 3.0 - u * 1.1 + (1.2 if edge else 0) + (bayer(i + 30, j) - 0.5) * 0.6
                if -0.62 < u < -0.34 and 2 < j < h * 0.6:
                    t = 5
                b.put(w // 2 + 3 + i, j, GLASS[max(1, min(5, int(round(t))))])
        if cx == 0:  # folha de bordo pintada no vidro
            for x, y in ((0, 0), (-1, 1), (0, 1), (1, 1), (-3, 1), (3, 1), (-2, 2), (-1, 2), (0, 2), (1, 2), (2, 2), (-1, 3), (0, 3), (1, 3), (0, 4), (0, 5)):
                b.put(w // 2 + 4 + x, 7 + y, MAPLE[3])
        hang(a, b, FX + cx, top + 4, lean * 0.7 * k)
        dx = int(round(lean * k))
        for q in range(4):
            a.put(FX + cx + dx, top + 4 + h + q, PAPER[3])
        ph, pw = (14, 6) if cx == 0 else (8, 4)  # a tira de papel
        for j in range(ph):
            wave = int(round(lean * (0.7 + j / ph * 0.9) * k))
            for i in range(pw):
                a.put(FX + cx - pw // 2 + i + wave, top + 8 + h + j, PAPER[4 - (i == pw - 1) - (j == ph - 1) * 2])
            if cx == 0 and j in (3, 6, 9):
                for i in (1, 2, 3):
                    a.put(FX - 3 + i + wave + 1, top + 8 + h + j, GLASS[1])
    a.outline(INK)
    for x in (-23, 23):
        bed(a, FX + x - 7, FX + x + 8, FY + 1, 21 + x, MOSS, 4)
    shadow(a, FX + 4, FY + 2, 32, 5)
    return a


def bell_suzu(lean):
    a = Art(W, H)
    box(a, FX - 12, FY - 6, 24, 8, lambda i, j: 4.4 - i * 0.07 - (j > 5) * 1.4, STONE, 31)
    box(a, FX - 8, FY - 10, 16, 5, lambda i, j: 4.4 - i * 0.1, LACQ, 32)
    cyl(a, FX - 2, FY - 54, 5, 46, LACQ, 33, 4.6)
    ball(a, FX - 4, FY - 58, 9, 8, GOLD, 34, 5.2)
    for k, c in enumerate(RIBBON):  # fitas de cinco cores
        s = -1 if k % 2 else 1
        x0 = FX + s * (4 + k * 2)
        for j in range(36 - k * 2):
            sway = int(round(math.sin(j / 7 + k * 1.3) * 2 + lean * (j / 34) * 1.1 + s * j * 0.12))
            for i in range(2):
                a.put(x0 + sway + i, FY - 46 + j, c if i == 0 else tuple(int(v * 0.7) for v in c))
    for row, (y, half, n) in enumerate(((-46, 9, 3), (-34, 15, 4), (-20, 21, 5))):  # três coroas de guizos
        dx = int(round(lean * (row + 1) * 0.35))
        for x in range(-half, half + 1):
            a.put(FX + x + dx, FY + y - 4 + abs(x) // 9, GOLD[3 if x < 0 else 2])
        for i in range(n):
            x = int(-half + 2 * half * i / (n - 1)) + dx
            yy = FY + y - 3 + abs(x - dx) // 9
            ball(a, FX + x - 4, yy, 9, 9, GOLD, 35 + i, 5.4, 0.2)
            for q in range(-2, 3):
                a.put(FX + x + q, yy + 6, GOLD[0])
            a.put(FX + x, yy + 7, GOLD[0])
    a.outline(INK)
    bed(a, FX - 15, FX + 16, FY + 2, 41, MOSS, 3)
    shadow(a, FX + 4, FY + 2, 22, 5)
    return a


def bell_great(lean):
    """O Grande Sino: pavilhão de quatro colunas, telhado de beiral duplo e o sino com a ave em relevo."""
    a = Art(W, H)
    box(a, FX - 41, FY - 6, 82, 9, lambda i, j: 4.4 - i * 0.012 - (j > 1) * 1.0 - (j > 6) * 1.0 - (i % 16 == 0) * 1.4, STONE, 51)
    for x in (-37, -29, 26, 33):
        back = x in (-29, 26)
        cyl(a, FX + x, FY - 40 - (3 if back else 0), 4 if back else 6, 35 - (3 if back else 0), LACQ, 52, 3.4 if back else 4.7)
        if not back:
            for j in (0, 1, 30, 31):
                for i in range(6):
                    a.put(FX + x + i, FY - 40 + j, GOLD[4 - i // 2])
    box(a, FX - 40, FY - 42, 80, 4, lambda i, j: 4.6 - j * 0.8, GOLD, 53, 0.3)
    hang(a, dome(38, 33, GOLD, 57, True, True), FX, FY - 41, lean)
    roof(a, FX, FY - 44, 47, 11)
    for q in range(-1, 2):  # a joia no alto
        a.put(FX + q, FY - 57, GOLD[4])
    a.put(FX, FY - 58, GOLD[5])
    for j in range(3):  # o tronco que bate, preso ao lado
        for i in range(15):
            a.put(FX + 21 + i, FY - 19 + j, WOOD[(5, 3, 2)[j]])
    a.outline(INK)
    bed(a, FX - 45, FX - 20, FY + 3, 55, MOSS, 3)
    bed(a, FX + 18, FX + 45, FY + 3, 56, MOSS, 3)
    shadow(a, FX + 4, FY + 4, 46, 7)
    return a


def tree(r, seed, wide=43, low=0):
    """Bordo: tronco torto que sai do musgo e copa em almofadas com a luz de cima-esquerda."""
    a = Art(W, H)
    rnd = random.Random(seed)
    lean = rnd.choice((-1, 1)) * 5
    for j in range(30):
        u = j / 30
        x = FX - 3 + lean * u + math.sin(u * 4 + seed) * 2
        w = 7 - u * 2.5 + (3 if j < 3 else 0)
        for i in range(int(w)):
            a.put(int(x - w / 2 + 3) + i, FY - j, WOOD[max(0, min(4, int(3.6 - i / w * 3 + (h2(i, j // 3, seed) - 0.5) * 1.4)))])
    for s in (-1, 1):
        line(a, FX + lean * 0.5, FY - 16, FX + s * 18, FY - 30, WOOD[2], w=2)
        line(a, FX + s * 5, FY, FX + s * 10, FY + 2, WOOD[1], w=2)
    pads = []
    for k in range(9):
        ang = math.tau * k / 9 + rnd.random() * 0.5
        rr = 0.45 + 0.55 * rnd.random()
        pads.append((FX + lean + math.cos(ang) * wide * 0.62 * rr, FY - 36 + low + math.sin(ang) * 11 * rr, 13 + rnd.random() * 5))
    pads.append((FX + lean, FY - 41 + low, 17))
    pads.sort(key=lambda p: p[1])
    for x0, y0, rad in pads:
        for y in range(int(y0 - rad * 0.72), int(y0 + rad * 0.72) + 1):
            for x in range(int(x0 - rad), int(x0 + rad) + 1):
                dx, dy = (x - x0) / rad, (y - y0) / (rad * 0.72)
                d = math.hypot(dx, dy) + (noise(x / 2.2, y / 2.2, seed) - 0.5) * 0.42
                if d > 0.96:
                    continue
                t = 3.0 - dx * 1.1 - dy * 1.7 + (noise(x / 2.6, y / 1.9, seed + 1) - 0.5) * 2.6 + (bayer(x, y) - 0.5) * 0.7
                a.put(x, y, r[max(0, min(5, int(round(t))))])
    for y in range(6, FY - 24):  # recortes: céu entre as folhas
        for x in range(4, W - 4):
            if a.solid(x, y) and noise(x / 3.4, y / 2.6, seed + 5) > 0.86:
                a.put(x, y, r[0])
    a.outline(rgb("1c0d14") if r is MAPLE else INK)
    bed(a, FX - 21, FX + 20, FY + 2, seed, MOSS, 4)
    leaves(a, FX - 26, FX + 26, FY - 1, FY + 6, 15, seed + 2, r)
    shadow(a, FX + 5, FY + 2, 36, 8)
    return a


def statue():
    """A ave do arco-íris em bronze dourado: asas erguidas, cauda em leque, no plinto de pedra."""
    a = Art(W, H)
    box(a, FX - 22, FY - 9, 44, 11, lambda i, j: 4.6 - i * 0.03 - (j > 1) * 0.9 - (j > 8) * 1, STONE, 61)
    box(a, FX - 17, FY - 13, 34, 5, lambda i, j: 4.8 - i * 0.05 - j * 0.3, LACQ, 62)
    cx, cy = FX, FY - 26
    for s in (-1, 1):  # asas: sete penas de cada lado
        for k in range(7):
            ang = -math.pi / 2 + s * (0.20 + k * 0.25)
            ln = 28 - k * 2.4
            for t in range(int(ln)):
                x, y = cx + s * 5 + math.cos(ang) * t, cy - 2 + math.sin(ang) * t
                for q in range(3 if t < ln - 3 else 1):
                    v = 4.6 - k * 0.35 - (1.4 if q == 2 else 0) - (0.9 if s > 0 else 0) + (0.7 if t > ln - 6 else 0)
                    a.put(int(round(x)) + q - 1, int(round(y)), BRASS[max(0, min(5, int(round(v))))])
    for k in range(-2, 3):  # cauda
        for t in range(15):
            a.put(int(cx + k * t * 0.42), cy + 4 + t // 1 - abs(k), BRASS[4 - abs(k) - (t > 11)])
            a.put(int(cx + k * t * 0.42) + 1, cy + 4 + t // 1 - abs(k), BRASS[2])
    ball(a, cx - 6, cy - 8, 13, 18, BRASS, 63, 5.2)
    ball(a, cx - 4, cy - 17, 9, 10, BRASS, 64, 5.4)
    for x, y, c in ((-5, -12, 5), (-6, -11, 4), (-5, -11, 3), (3, -19, 4), (4, -20, 4), (1, -20, 4), (1, -21, 5), (-1, -19, 4)):
        a.put(cx + x, cy + y, BRASS[c])
    a.put(cx - 2, cy - 13, INK)
    a.outline(INK)
    bed(a, FX - 25, FX + 26, FY + 2, 65, GINKGO, 2)
    shadow(a, FX + 5, FY + 3, 29, 6)
    return a


def pillar():
    """Coluna laqueada, com cinta de ouro e nuvens; o rodapé de pedra entra no assoalho."""
    a = Art(W, H)
    box(a, FX - 14, FY - 6, 28, 8, lambda i, j: 4.6 - i * 0.06 - (j > 1) * 0.8 - (j > 5) * 1.0, STONE, 71)
    cyl(a, FX - 9, FY - 56, 19, 51, LACQ, 72, 4.7, 0.3)
    for y in (-56, -45, -10):
        for j in range(4):
            for i in range(19):
                a.put(FX - 9 + i, FY + y + j, BRASS[max(0, min(5, int(5 - abs(i - 5) * 0.28 - (j == 3) * 2)))])
    for k, (x, y) in enumerate(((-5, -38), (3, -31), (-6, -24), (2, -18))):  # nuvens
        for i, j in ((0, 0), (1, 0), (2, 0), (3, 0), (1, -1), (2, -1), (4, 1), (3, 1), (-1, 1), (0, 1)):
            a.put(FX + x + i, FY + y + j, BRASS[3 if x + i < 3 else 2])
    a.outline(INK)
    bed(a, FX - 17, FX + 18, FY + 2, 73, MAPLE, 2)
    shadow(a, FX + 4, FY + 2, 20, 5)
    return a


def koro():
    """Queimador de incenso: caldeirão de três pés; só fumaça, sem brasa à vista."""
    a = Art(W, H)
    box(a, FX - 18, FY - 5, 36, 7, lambda i, j: 4.4 - i * 0.05 - (j > 1) * 0.9, STONE, 81)
    for x in (-13, -2, 9):
        cyl(a, FX + x, FY - 13, 4, 10, BRASS, 82, 3.8)
    ball(a, FX - 18, FY - 31, 36, 22, BRASS, 83, 5.2)
    box(a, FX - 20, FY - 32, 40, 4, lambda i, j: 5.2 - i * 0.07 - j * 0.8, BRASS, 84, 0.3)
    for s in (-1, 1):
        for q in range(8):
            for w in range(3):
                a.put(FX + s * 19 + (w if s > 0 else -w), FY - 33 - q, BRASS[4 - w])
    box(a, FX - 16, FY - 33, 32, 2, 3.6, STONE, 85)  # cinza
    for x, t in ((-7, 9), (0, 12), (7, 8)):
        for j in range(t):
            a.put(FX + x, FY - 33 - j, MAPLE[2] if j < t - 2 else PAPER[3])
    a.outline(INK)
    bed(a, FX - 21, FX + 22, FY + 2, 86, MAPLE, 2)
    shadow(a, FX + 4, FY + 2, 24, 5)
    return a


def lantern():
    """Lanterna de pedra com telhadinho e janela de papel."""
    a = Art(W, H)
    box(a, FX - 11, FY - 5, 22, 7, lambda i, j: 4.3 - i * 0.08 - (j > 1) * 0.8, STONE, 91)
    cyl(a, FX - 4, FY - 24, 9, 20, STONE, 92, 4.6)
    box(a, FX - 10, FY - 27, 20, 4, lambda i, j: 4.8 - i * 0.1 - j * 0.5, STONE, 93)
    box(a, FX - 8, FY - 40, 16, 13, lambda i, j: 3.6 - i * 0.1, STONE, 94)
    for i in range(10):
        for j in range(9):
            a.put(FX - 5 + i, FY - 38 + j, STONE[0] if i in (0, 9) or j in (0, 8) or i == 5 else PAPER[4 - (j > 5) - (i > 6)])
    roof(a, FX, FY - 42, 16, 7, STONE, STONE)
    ball(a, FX - 3, FY - 55, 7, 7, STONE, 95, 5.2)
    a.outline(INK)
    bed(a, FX - 14, FX + 15, FY + 2, 96, MOSS, 4)
    shadow(a, FX + 4, FY + 2, 18, 5)
    return a


def altar():
    """Altar do arco-íris: mesa laqueada, espelho dourado e sete penas de cores num leque."""
    a = Art(W, H)
    seven = [rgb(c) for c in ("b8485a", "cf7a48", "d8b750", "6fa56a", "4f95a8", "5a6fb4", "8a5fa6")]
    for k, c in enumerate(seven):
        ang = -math.pi / 2 + (k - 3) * 0.30
        for t in range(12, 34):
            for q in range(-2, 3):
                w = 2.6 * math.sin(min(1, (t - 11) / 22) * math.pi) ** 0.5
                if abs(q) <= w:
                    x, y = FX + math.cos(ang) * t - math.sin(ang) * q, FY - 24 + math.sin(ang) * t + math.cos(ang) * q
                    cc = c if q else tuple(min(255, v + 60) for v in c)
                    a.put(int(round(x)), int(round(y)), cc if q < 2 else tuple(int(v * 0.7) for v in c))
    ball(a, FX - 9, FY - 38, 18, 18, GOLD, 101, 5.4)
    ball(a, FX - 6, FY - 35, 12, 12, GLASS, 102, 5.0, 0.2)
    box(a, FX - 34, FY - 20, 68, 5, lambda i, j: 4.8 - i * 0.02 - j * 0.5, LACQ, 103)
    for i in range(68):
        a.put(FX - 34 + i, FY - 16, BRASS[3 if i % 6 else 5])
    box(a, FX - 30, FY - 15, 60, 13, lambda i, j: 3.0 - i * 0.01, LACQ, 104)
    for k in range(4):
        x = FX - 25 + k * 14
        for i in range(10):
            for j in range(8):
                if i in (0, 9) or j in (0, 7):
                    a.put(x + i, FY - 13 + j, BRASS[3])
        for bx, by in ((4, 2), (3, 3), (4, 3), (5, 3), (2, 4), (4, 4), (6, 4), (4, 5)):
            a.put(x + bx, FY - 13 + by, BRASS[4])
    box(a, FX - 36, FY - 3, 72, 5, lambda i, j: 4.4 - i * 0.02 - (j > 1), STONE, 105)
    for s in (-1, 1):
        cyl(a, FX + s * 27 - 2, FY - 32, 5, 12, BRASS, 106)
        for q in range(5):
            a.put(FX + s * 27, FY - 37 + q, PAPER[4])
    a.outline(INK)
    bed(a, FX - 38, FX + 39, FY + 2, 107, GINKGO, 2)
    shadow(a, FX + 4, FY + 3, 42, 6)
    return a


def vase():
    """Vaso de porcelana com um galho de ginkgo."""
    a = Art(W, H)
    for k, (x1, y1) in enumerate(((-15, -49), (4, -56), (17, -44), (10, -37))):
        line(a, FX, FY - 22, FX + x1, FY + y1, WOOD[2], w=2)
        rnd = random.Random(120 + k)
        for _ in range(16):
            x, y = FX + x1 * (0.45 + rnd.random() * 0.65) + rnd.randint(-5, 5), FY - 22 + (y1 + 22) * (0.5 + rnd.random() * 0.6) + rnd.randint(-3, 3)
            for i, j, t in ((0, 0, 4), (1, 0, 3), (-1, 0, 4), (0, 1, 2), (1, 1, 2), (0, -1, 5)):
                if FY - 57 < y + j:
                    a.put(int(x) + i, int(y) + j, GINKGO[t])
    box(a, FX - 13, FY - 4, 26, 6, lambda i, j: 4.4 - i * 0.07 - (j > 2), LACQ, 111)
    ball(a, FX - 12, FY - 24, 24, 23, PAPER, 112, 5.4, 0.2)
    box(a, FX - 6, FY - 27, 13, 5, lambda i, j: 5.0 - i * 0.2, PAPER, 113, 0.2)
    for i in range(-10, 11):
        y = FY - 13 + int(round(math.sin(i * 0.7) * 2))
        a.put(FX + i, y, GLASS[1]); a.put(FX + i, y + 4, GLASS[1] if i % 3 else GLASS[2])
    a.outline(INK)
    bed(a, FX - 15, FX + 16, FY + 2, 114, GINKGO, 2)
    shadow(a, FX + 4, FY + 2, 19, 5)
    return a


def screen():
    """Biombo de quatro folhas, dourado, com montes e a ave ao longe."""
    a = Art(W, H)
    for k in range(4):
        x0, dy = FX - 36 + k * 18, (0, 4)[k % 2]
        for i in range(18):
            sl = int(round((i / 17) * 4)) if k % 2 == 0 else 4 - int(round((i / 17) * 4))
            for j in range(40):
                y = FY - 40 + j + sl - 2
                t = 3.7 if k % 2 == 0 else 3.0
                c = BRASS[max(0, min(5, int(round(t + (noise((x0 + i) / 6, j / 3, 121) - 0.5) * 1.1 + (bayer(x0 + i, y) - 0.5) * 0.5))))]
                hill = 27 - 9 * math.sin((x0 + i - 10) / 17) - 4 * math.sin((x0 + i) / 6.5)
                if j > hill:
                    c = LACQ[max(1, min(4, int(3.6 - (j - hill) / 6 + bayer(x0 + i, y) * 0.8)))]
                if i in (0, 17) or j in (0, 1, 38, 39):
                    c = LACQ[1 if i == 17 or j > 30 else 2]
                a.put(x0 + i, y, c)
    for x, y in BIRD:
        a.put(FX + 9 + x, FY - 29 + y, MAPLE[1])
    a.outline(INK)
    bed(a, FX - 36, FX + 37, FY + 2, 122, MAPLE, 2)
    shadow(a, FX + 4, FY + 2, 40, 5)
    return a


def finial():
    """Ornamento de cumeeira: peixe dourado de cauda erguida, sobre a telha."""
    a = Art(W, H)
    box(a, FX - 17, FY - 8, 34, 10, lambda i, j: 4.2 - i * 0.05 - (i % 8 == 7) * 1.4 - (j > 7), LACQ, 131)
    box(a, FX - 19, FY - 11, 38, 4, lambda i, j: 4.8 - i * 0.05 - j * 0.6, BRASS, 132)
    for t in range(40):
        u = t / 40
        x, y = FX - 9 + u * 14 + math.sin(u * 3.6) * 8, FY - 14 - t
        w = 9.5 * (1 - u) ** 0.75 + 2
        for i in range(int(-w), int(w) + 1):
            s = math.hypot((i + (t // 4 % 2) * 2) % 5 - 2, t % 4 - 0.5)
            v = 4.4 - (i / w + 0.3) * 1.6 + (0.8 if s < 1.4 else -0.6)
            a.put(int(x + i), int(y), BRASS[max(0, min(5, int(round(v))))])
    for s in (-1, 0, 1):
        for q in range(11):
            a.put(FX + 4 + s * q // 2 + (q // 3), FY - 48 - q // 2 - (s == 0) * 3, BRASS[4])
            a.put(FX + 5 + s * q // 2 + (q // 3), FY - 48 - q // 2 - (s == 0) * 3, BRASS[2])
    ball(a, FX - 20, FY - 27, 21, 17, BRASS, 134, 5.4, 0.3)  # cabeça: focinho, boca aberta, olho, barbatana
    for q in range(8):
        a.put(FX - 20 + q, FY - 15, INK); a.put(FX - 20 + q, FY - 16, BRASS[5])
        a.put(FX - 5 + q, FY - 24 - q, BRASS[5]); a.put(FX - 5 + q, FY - 23 - q, BRASS[2]); a.put(FX - 4 + q, FY - 22 - q, BRASS[3])
    for i, j in ((0, 0), (1, 0), (0, 1), (1, 1)):
        a.put(FX - 14 + i, FY - 22 + j, INK)
    a.put(FX - 15, FY - 23, PAPER[5]); a.put(FX - 14, FY - 24, BRASS[0]); a.put(FX - 13, FY - 24, BRASS[0]); a.put(FX - 12, FY - 24, BRASS[0])
    a.outline(INK)
    bed(a, FX - 20, FX + 21, FY + 2, 133, GINKGO, 2)
    shadow(a, FX + 4, FY + 2, 23, 5)
    return a


def drum():
    """Tambor grande de cerimônia, deitado no cavalete."""
    a = Art(W, H)
    for s in (-1, 1):
        line(a, FX + s * 20, FY, FX + s * 8, FY - 14, LACQ[3], w=4)
    ball(a, FX - 21, FY - 46, 42, 42, WOOD, 141, 5.0)
    ball(a, FX - 17, FY - 43, 34, 35, PAPER, 142, 5.0, 0.3)
    for k in range(20):
        ang = math.tau * k / 20
        a.put(int(FX + math.cos(ang) * 19), int(FY - 25 + math.sin(ang) * 19), BRASS[5 if ang > 3 else 3])
    for ang0 in (0, 2.1, 4.2):  # três vírgulas em redemoinho
        for t in range(12):
            ang = ang0 + t * 0.2
            r = 10 - t * 0.35
            for q in range(max(1, 4 - t // 3)):
                a.put(int(FX + math.cos(ang) * (r - q)), int(FY - 25 + math.sin(ang) * (r - q)), LACQ[2])
    box(a, FX - 24, FY - 5, 48, 6, lambda i, j: 4.2 - i * 0.03 - j * 0.3, LACQ, 143)
    a.outline(INK)
    bed(a, FX - 25, FX + 26, FY + 2, 144, MAPLE, 2)
    shadow(a, FX + 4, FY + 2, 28, 5)
    return a


def low_drift(seed, r):
    """Monte de folhas varridas: baixo, fosco, com a beira rala."""
    a = Art(W, H)
    rnd = random.Random(seed)
    for _ in range(170):
        ang, d = rnd.random() * math.tau, rnd.random() ** 0.7
        x, y = FX + math.cos(ang) * 27 * d, FY - 8 + math.sin(ang) * 9 * d
        rr = r if rnd.random() < 0.72 else (GINKGO if r is MAPLE else MAPLE)
        t = 2 + (rnd.random() < 0.5) + (d < 0.5 and rnd.random() < 0.5)
        for i, j in ((0, 0), (1, 0), (-1, 0), (0, -1)):
            a.put(int(x) + i, int(y) + j, rr[t - (i == -1) * 0 - (j == 0 and i == 1)], 200)
    return a


def low_mat():
    """Esteira de oração, de palha com barra verde-escura."""
    a = Art(W, H)
    for j in range(17):
        for i in range(44):
            x, y = FX - 22 + i + (16 - j) // 5, FY - 20 + j
            edge = j < 2 or j > 14
            v = 3.4 + (1 if (i + j // 2) % 3 == 0 else 0) * -0.8 + (bayer(x, y) - 0.5)
            a.put(x, y, LACQ[2 if (i // 3) % 2 else 1] if edge else GINKGO[max(1, min(4, int(round(v))))], 200)
    return a


def low_rope():
    a = Art(W, H)
    for t in range(150):
        u = t / 150
        ang, r = u * math.tau * 2.4, 5 + 15 * u
        x, y = FX + math.cos(ang) * r, FY - 9 + math.sin(ang) * r * 0.45
        for q in range(2):
            a.put(int(x) + q, int(y), PAPER[(3, 2)[q] - (t % 4 == 0)], 200)
    return a


def low_feather():
    """Pena dourada caída: fosca, chapada no chão."""
    a = Art(W, H)
    for t in range(30):
        w = 4.2 * math.sin(math.pi * min(1, t / 30 * 0.92 + 0.06)) ** 0.7
        x, y = FX - 14 + t, FY - 5 - t * 0.35
        for q in range(-int(w), int(w) + 1):
            c = BRASS[4] if q == 0 else (GINKGO[3] if q < 0 else BRASS[2])
            if t > 20:
                c = MOSS[3] if q else BRASS[4]
            if (t + abs(q) * 2) % 9:
                a.put(int(x), int(y) + q, c, 200)
    return a


def low_tiles():
    """Cacos de telha vidrada."""
    a = Art(W, H)
    rnd = random.Random(151)
    for k in range(9):
        x, y, w = FX + rnd.randint(-24, 20), FY - 10 + rnd.randint(-7, 6), rnd.randint(4, 8)
        for j in range(4):
            for i in range(w - (j == 3)):
                a.put(x + i + j // 2, y + j, LACQ[5 if j == 0 else 3 if j < 3 else 0], 200)
    return a


def low_stones():
    """Pedras de passo cercadas de musgo."""
    a = Art(W, H)
    for k, (x, y, w, h) in enumerate(((-21, -12, 17, 9), (-1, -16, 19, 10), (12, -5, 14, 8))):
        for j in range(-2, h + 2):
            for i in range(-2, w + 2):
                d = math.hypot((i - w / 2) / (w / 2), (j - h / 2) / (h / 2))
                if d < 1:
                    a.put(FX + x + i, FY + y + j, STONE[max(1, min(5, int(round(4.4 - d - (i / w) + (bayer(i, j) - 0.5)))))], 200)
                elif d < 1.35 and h2(i, j, k) > 0.35:
                    a.put(FX + x + i, FY + y + j, MOSS[2 + (h2(i, j, k + 9) > 0.5)], 200)
    return a


def low_petals():
    a = Art(W, H)
    rnd = random.Random(161)
    for _ in range(34):
        x, y = FX + rnd.randint(-34, 34), FY - 8 + rnd.randint(-13, 10)
        r = MAPLE if rnd.random() < 0.6 else GINKGO
        c = r[rnd.choice((2, 3, 4))]
        for i, j in ((0, 0), (1, 0), (0, -1), (-1, 0))[:rnd.randint(2, 4)]:
            a.put(x + i, y + j, c, 200)
    return a


PIECES = [lambda k=k, l=l: k(l) for k in (bell_gold, bell_glass, bell_suzu, bell_great) for l in (0, -6, 6)] + [
    lambda: tree(MAPLE, 1), lambda: tree(MAPLE, 5, 38, 3), lambda: tree(GINKGO, 9, 40), statue,
    pillar, koro, lantern, altar, vase, screen, finial, drum,
    lambda: low_drift(171, MAPLE), lambda: low_drift(172, GINKGO), low_mat, low_rope, low_feather, low_tiles, low_stones, low_petals]

if __name__ == "__main__":
    rows = -(-len(PIECES) // 4)
    sheet = Image.new("RGBA", (W * 4, H * rows))
    for i, make in enumerate(PIECES):
        sheet.paste(make().im, (i % 4 * W, i // 4 * H))
    sheet.save(f"{MAPS}/bell.png", optimize=True)
    print(sheet.size, len(PIECES))
