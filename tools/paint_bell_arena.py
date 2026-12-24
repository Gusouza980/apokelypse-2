#!/usr/bin/env python3
"""Arte da luta com o Ho-Oh na Torre Sino (plano docs/plans/2026-12-24-johto.md, J13): assets/arena/bell/moves.png, células de 64 × 64
(linhas de BellMoves.R_*: fogo sagrado, penas em 16 rumos, montes de cinza) e plinth.png, a base de pedra dos sinos da arena.
Em px de arte (1 px = 2 px de mundo). Só PIL.
Uso: python3 tools/paint_bell_arena.py; depois godot --headless --import
"""
import math
import os
from PIL import Image
from paint_alph import Art, bayer, h2, noise, rgb
from paint_azalea import box
from paint_bell import BRASS, GOLD, INK, LACQ, STONE, ramp

C = 64
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "arena", "bell")
# Fogo sagrado: miolo branco, corpo magenta, pontas turquesa. Nada de laranja: a decoração da torre é quente.
SACRED = ramp("2b1038 6e1f6b c23a8f f07fb8 ffd9ea ffffff")
TURQ = ramp("0d3340 146a78 28a9ad 77e0d2 d8fff2 ffffff")
ASH = ramp("201d26 3d3a45 5f5c66 85828a adaaae d6d4d2")
SYMBOL = [("..####.", ".##.##.", "##...#.", "..####.", "....##.", "...##..", "..#...."),  # raio
          ("#..#..#", "##.#.##", ".#####.", "..###..", ".#####.", "##.#.##", "#..#..#"),  # brasa em estrela
          ("...#...", ".#.#.#.", "..###..", "#######", "..###..", ".#.#.#.", "...#...")]  # cristal


def petal(a, cx, cy, ang, ln, wide, r, k):
    for t in range(int(ln * 2)):
        u = t / (ln * 2)
        w = wide * math.sin(math.pi * min(1, u * 0.86 + 0.14)) ** 0.8 * (1 - u * 0.35)
        x, y = cx + math.cos(ang) * t / 2, cy + math.sin(ang) * t / 2
        nx, ny = -math.sin(ang), math.cos(ang)
        for q in range(-int(w), int(w) + 1):
            e = abs(q) / max(1, w)
            v = 5 - e * 2.6 - u * 2.2 + (0.4 if q < 0 else -0.3) + (h2(int(x), int(y), k) - 0.5) * 0.6
            a.put(int(round(x + nx * q)), int(round(y + ny * q)), r[max(1, min(5, int(round(v))))])


def lotus(f):
    """Chama em forma de lótus: três pétalas de trás (turquesa), três da frente (magenta), o miolo branco."""
    a = Art(C, C)
    sw = math.sin(f / 4 * math.tau)
    for k, (d, ln) in enumerate(((-0.75, 25), (0.75, 25), (0.0, 38))):
        petal(a, 32, 54, -math.pi / 2 + d + sw * 0.05 * (1 if k % 2 else -1), ln + (f + k * 2) % 4 * 1.6, 7.5, TURQ, k)
    for k, (d, ln) in enumerate(((-1.05, 21), (1.05, 21), (-0.36, 28), (0.36, 28))):
        petal(a, 32, 56, -math.pi / 2 + d - sw * 0.06, ln + (f + k) % 4 * 1.4, 6.5, SACRED, k + 9)
    petal(a, 32, 57, -math.pi / 2, 15 + f % 2 * 2, 5, ramp("ffd9ea ffd9ea ffffff ffffff ffffff ffffff"), 5)
    for k in range(3):  # fagulhas soltas
        y = 22 - (f * 4 + k * 9) % 18
        a.put(20 + k * 11 + int(sw * 2), y + 4, TURQ[3]); a.put(20 + k * 11 + int(sw * 2), y + 5, SACRED[3])
    a.outline(rgb("1a0a22"))
    return a


def small(f):
    a = Art(C, C)
    petal(a, 32, 56, -math.pi / 2 + (f - 1.5) * 0.08, 19 + f % 2 * 4, 6, TURQ if f % 2 else SACRED, f)
    petal(a, 27, 57, -math.pi / 2 - 0.45, 11 + (f + 1) % 2 * 3, 4, SACRED, f + 3)
    petal(a, 37, 57, -math.pi / 2 + 0.45, 11 + f % 3 * 2, 4, SACRED, f + 5)
    petal(a, 32, 57, -math.pi / 2, 8, 3, ramp("ffffff ffffff ffffff ffffff ffffff ffffff"), 7)
    a.outline(rgb("1a0a22"))
    return a


def feather(k):
    """Pena clara (o jogo a tinge com uma das sete cores): ponta no rumo, raque, barbas, cálamo."""
    a = Art(C, C)
    ang = math.tau * k / 16
    dx, dy = math.cos(ang), math.sin(ang)
    for y in range(C):
        for x in range(C):
            px, py = x + 0.5 - 32, y + 0.5 - 32
            u, v = px * dx + py * dy, -px * dy + py * dx
            s = (u + 22) / 44
            if not 0 <= s <= 1:
                continue
            w = 8.5 * math.sin(math.pi * min(1, s ** 0.8 * 0.93 + 0.05)) ** 0.6 if s > 0.2 else 1.3
            if abs(v) > w:
                continue
            cut = s > 0.3 and (u + abs(v) * 0.9) % 9 < 1.0 and abs(v) > 2.5
            t = 5 if abs(v) < 0.9 else (4 if v < 0 else 3)
            if cut:
                t = 1
            if abs(v) > w - 1.3:
                t = min(t, 3 if v < 0 else 2)
            a.put(x, y, [rgb(c) for c in ("302c38", "6c6874", "9c98a2", "c8c5cb", "eceaec", "ffffff")][t])
    a.outline(INK)
    return a


def pile(k, blown):
    """Monte de cinza com o sinal da besta cravado; soprado, só a mancha rala."""
    a = Art(C, C)
    for y in range(26, 62):
        for x in range(6, 58):
            u, v = (x - 32) / 25, (y - 54) / (24 if y < 54 else 7)
            d = abs(u) ** 1.5 + abs(v) ** (1.1 if y < 54 else 2) + (noise(x / 4, y / 3, 200 + k) - 0.5) * 0.16
            if blown:
                d = abs(u) ** 2 + ((y - 54) / 7) ** 2 + (h2(x, y, k) - 0.3) * 1.1
            if d > 1:
                continue
            t = 3.4 - u * 1.5 - (y - 38) * 0.05 + (noise(x / 3, y / 2, 210 + k) - 0.5) * 1.6 + (bayer(x, y) - 0.5) * 0.7
            a.put(x, y, ASH[max(1, min(5 if not blown else 3, int(round(t))))])
    if not blown:
        c = [ramp("7a5a10 ffe25a ffffff"), ramp("7a1c4a ff7ab0 ffffff"), ramp("1c5a80 7fe6f4 ffffff")][k]
        for y, row in enumerate(SYMBOL[k]):
            for x, ch in enumerate(row):
                if ch == "#":
                    for i in range(2):
                        for j in range(2):
                            a.put(25 + x * 2 + i, 36 + y * 2 + j, c[1])
                    a.put(25 + x * 2, 36 + y * 2, c[2])
                    a.put(25 + x * 2 + 1, 38 + y * 2, INK) if y == 6 or SYMBOL[k][y + 1][x] != "#" else None
        a.outline(INK)
    return a


def smoke(f):
    a = Art(C, C)
    for k in range(4):
        x0, y0, r = 32 + math.sin(k * 2.1 + f) * 8, 50 - k * 11 - f * 2, 9 - k * 1.4
        for y in range(int(y0 - r), int(y0 + r) + 1):
            for x in range(int(x0 - r), int(x0 + r) + 1):
                if math.hypot(x - x0, y - y0) < r * (0.8 + 0.4 * noise(x / 3, y / 3, k + f)):
                    a.put(x, y, ASH[max(1, min(5, int(3.6 - (x - x0 + y - y0) / r * 1.2)))], 220)
    return a


def plinth():
    """Base de pedra e laca, 48 × 32 px de arte de planta (a colisão), com 7 px de face ao sul; o sino pisa no meio."""
    a = Art(64, 52)
    for y in range(32):
        for x in range(48):
            e = min(x, 47 - x, y, 31 - y)
            t = 3.0 + (noise(x / 5, y / 4, 230) - 0.5) * 1.1 + (bayer(x, y) - 0.5) * 0.6 - x * 0.012
            r = STONE
            if e < 2:
                t = 4.8 if x < 24 and y < 30 else 4.0
            elif e == 2:
                t = 1.2
            elif e == 5:
                r, t = BRASS, 3.6 if (x + y) % 9 else 2.2
            elif e > 5:
                r = LACQ
                t -= 0.4
            a.put(8 + x, 4 + y, r[max(0, min(5, int(round(t))))])
    for y in range(7):
        for x in range(48):
            a.put(8 + x, 36 + y, STONE[max(0, min(5, int(round(2.7 - y * 0.22 - x * 0.012 - (x % 16 == 0) * 1.4))))])
    a.outline(INK)
    for x in range(4, 62):
        for y in range(30, 50):
            if not a.solid(x, y) and (x - 34) ** 2 / 28 ** 2 + (y - 40) ** 2 / 8 ** 2 < 1 and bayer(x, y) > 0.35:
                a.put(x, y, INK, 120)
    return a


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    sheet = Image.new("RGBA", (C * 8, C * 4))
    cells = {(0, f): lotus(f) for f in range(4)} | {(0, 4 + f): small(f) for f in range(4)}
    cells |= {(1 + k // 8, k % 8): feather(k) for k in range(16)}
    cells |= {(3, k): pile(k, False) for k in range(3)} | {(3, 3 + k): pile(k, True) for k in range(3)} | {(3, 6 + k): smoke(k) for k in range(2)}
    for (r, c), art in cells.items():
        sheet.paste(art.im, (c * C, r * C))
    sheet.save(f"{OUT}/moves.png", optimize=True)
    # plinth.png (o estrado dos sinos) passou a ser de tools/paint_bell_top.py, com o desenho final da arena.
