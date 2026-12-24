#!/usr/bin/env python3
"""Peças do mapa das Ilhas Redemoinho (plano docs/plans/2026-12-24-johto.md, J14): ossada do leviatã, templo afundado, conchas,
algas e o que brilha no fundo. Em px de arte (1 px = 2 px de mundo), luz de cima-esquerda. A arena é de paint_whirl_arena.py.
Uso: python3 tools/paint_whirl.py; depois godot --headless --import
"""
import math
import random
import sys
from PIL import Image
from paint_alph import Art, MAPS, bayer, h2, mask, noise, rgb
from paint_azalea import ball, box, cyl, fill, line, oval, shadow

W, H, FX, FY = 96, 80, 48, 58
BONE = [rgb(c) for c in ("2b2036", "5b4a63", "8d7a86", "bcab a0".replace(" ", ""), "e2d5bb", "fbf4dc")]
ROCK = [rgb(c) for c in ("17122a", "2a2242", "40355c", "5b4d78", "7d6f97", "a99dba")]
MARBLE = [rgb(c) for c in ("1c2036", "39415c", "5d6a83", "8794a3", "b4bfbf", "e4e9dc")]
BRONZE = [rgb(c) for c in ("1a1c24", "33403f", "4c6a5e", "7a9170", "b8a765", "f0d78a")]
KELP = [rgb(c) for c in ("0d1f26", "17393a", "27594a", "458054", "7bab5c", "c0dc7c")]
TEAL = [rgb(c) for c in ("0c2a3a", "13505c", "1e8682", "35c3a6", "86f0c8", "e4fff0")]
PINK = [rgb(c) for c in ("351235", "6b1f5c", "ab3582", "e463a6", "ffa3cc", "ffe3ef")]
LILAC = [rgb(c) for c in ("241840", "4a3373", "7657a8", "a585d6", "d3bcf4", "f7f0ff")]
AMBER = [rgb(c) for c in ("331a1c", "6b3628", "a8622f", "dc983f", "ffcf6d", "fff3bd")]
SILT = [rgb(c) for c in ("2b2744", "3d3859", "554f72", "77708e")]
INK = rgb("0a0816")


def tone(ramp, v):
    return ramp[max(0, min(5, int(round(v))))]


def silt(a, x0, x1, y, seed, tall=4):
    """Lodo e limo encostados no pé, com pontos que brilham."""
    n = max(1, x1 - x0)
    for x in range(x0, x1):
        u = (x - x0) / n
        top = tall * math.sin(math.pi * u) ** 0.6 * (0.35 + 0.9 * noise(x / 6, seed, 5))
        low = 2.6 * math.sin(math.pi * u) ** 0.5 * (0.5 + noise(x / 5, seed, 6))
        for d in range(-int(top), int(low) + 1):
            t = 2.4 - (d + top) * 0.4 + (bayer(x, y + d) - 0.5)
            a.put(x, y + d, SILT[max(0, min(3, int(round(t))))])
        if noise(x / 4, seed, 8) > 0.66:
            a.put(x, y - int(top), TEAL[2 + (x % 3 == 0)])
            if x % 3 == 0:
                a.put(x, y - int(top) - 1, TEAL[3])


def stroke(a, pts, r0, r1, ramp, seed=0, top=4.8):
    """Traço grosso arredondado pela lista de pontos: osso, galho, tentáculo."""
    total = len(pts)
    cells = {}
    for i, (x, y) in enumerate(pts):
        r = r0 + (r1 - r0) * i / max(1, total - 1)
        for yy in range(int(y - r - 1), int(y + r + 2)):
            for xx in range(int(x - r - 1), int(x + r + 2)):
                d = math.hypot(xx - x, yy - y)
                if d <= r:
                    v = top - 2.9 * max(0.0, ((xx - x) * 0.6 + (yy - y) * 0.8) / max(r, 1) + 0.35)
                    cells[(xx, yy)] = max(cells.get((xx, yy), 0), v)
    for (x, y), v in cells.items():
        a.put(x, y, tone(ramp, v + (noise(x / 3, y / 5, seed) - 0.5) * 1.2 + (bayer(x, y) - 0.5) * 0.5))


def bez(p0, p1, p2, n=60):
    return [((1 - t) ** 2 * p0[0] + 2 * t * (1 - t) * p1[0] + t * t * p2[0], (1 - t) ** 2 * p0[1] + 2 * t * (1 - t) * p1[1] + t * t * p2[1]) for t in (i / n for i in range(n + 1))]


def moss(a, seed, ramp=TEAL, p=0.7, y1=80):
    """Limo que brilha no alto do que é sólido."""
    for x in range(W):
        for y in range(H):
            if a.solid(x, y) and y < y1:
                if noise(x / 5, seed, 3) > p:
                    for q in range(1 + int(4 * h2(x, seed, 4))):
                        if a.solid(x, y + q):
                            a.put(x, y + q, ramp[3 if q == 0 else 2])
                break


def ribs():
    a = Art(W, H)
    for k, x in enumerate((-31, -13, 5, 23)):  # par de costelas: a de trás escura, a da frente clara
        back = bez((FX + x + 7, FY - 8), (FX + x + 21, FY - 40), (FX + x + 2, FY - 52 + k % 2 * 3))
        stroke(a, back, 3.0, 1.4, BONE, k, 2.9)
    stroke(a, bez((FX - 38, FY - 46), (FX, FY - 57), (FX + 38, FY - 46)), 3.6, 2.8, BONE, 9, 4.0)
    for x in range(-34, 36, 9):
        ball(a, FX + x - 4, FY - 56 + int(abs(x) * 0.14), 9, 10, BONE, 11 + x, 5.2)
        a.put(FX + x, FY - 50 + int(abs(x) * 0.14), INK)
    for k, x in enumerate((-35, -17, 1, 19)):
        front = bez((FX + x + 9, FY), (FX + x - 16, FY - 28), (FX + x + 6, FY - 50 + k % 2 * 3))
        stroke(a, front, 4.2, 2.0, BONE, 20 + k, 5.2)
    a.outline(INK)
    for x in (-27, -9, 9, 27):
        silt(a, FX + x - 9, FX + x + 9, FY + 1, x + 40, 5)
    moss(a, 7, p=0.74, y1=30)
    shadow(a, FX + 5, FY + 2, 42, 6)
    return a


def skull():
    """Crânio de serpente marinha, de lado: focinho longo à esquerda, órbita funda, dentes."""
    a = Art(W, H)
    for x in range(-40, 38):
        u = (x + 40) / 78
        top = 12 + 27 * math.sin(math.pi * min(1, 0.12 + u * 0.72)) ** 1.3 - (6 if u < 0.12 else 0) * (0.12 - u) / 0.12
        bot = 9 + 3 * math.sin(u * 9)
        for y in range(int(bot), int(top) + 1):
            v = 2.4 + (y - bot) / max(1, top - bot) * 2.9 - (u - 0.3) * 0.9 + (noise(x / 6, y / 5, 31) - 0.5) * 1.5
            v -= 1.5 if abs(noise(x / 9, y / 9, 32) - 0.5) < 0.035 else 0
            a.put(FX + x, FY - y, tone(BONE, v + (bayer(x, y) - 0.5) * 0.5))
    for y in range(-8, 9):  # órbita
        for x in range(-9, 10):
            d = (x / 9) ** 2 + (y / 8) ** 2
            if d < 1:
                a.put(FX + 10 + x, FY - 26 + y, INK if d < 0.72 else BONE[1])
    for x, y in ((8, -26), (9, -26), (8, -27), (11, -24)):  # algo mora ali dentro
        a.put(FX + x, FY + y, TEAL[4])
    for y in range(-2, 3):
        for x in range(-3, 4):
            if x * x / 9 + y * y / 4 < 1:
                a.put(FX - 29 + x, FY - 17 + y, INK)
    for k in range(10):  # dentes
        x = FX - 37 + k * 6
        n = 8 - k // 3
        for q in range(n):
            for w in range(-(n - q) // 3, (n - q) // 3 + 1):
                a.put(x + w, FY - 9 + q, BONE[5 if w <= 0 else 3])
    stroke(a, bez((FX + 34, FY - 6), (FX + 6, FY + 1), (FX - 34, FY - 1)), 4.4, 2.4, BONE, 33, 4.4)  # mandíbula
    a.outline(INK)
    silt(a, FX - 40, FX + 42, FY + 2, 12, 5)
    moss(a, 9, p=0.68)
    shadow(a, FX + 5, FY + 3, 44, 7)
    return a


def spine():
    a = Art(W, H)
    for k in range(6):
        x = FX - 34 + k * 13
        y = FY - 8 - int(5 * math.sin(k * 0.9 + 0.5))
        for q in range(15):  # espinho de cima
            for w in range(-2 + q // 8, 3 - q // 6):
                a.put(x + w + q // 4, y - 6 - q, BONE[(5, 4, 4, 3, 2)[min(4, w + 2)]])
        ball(a, x - 7, y - 8, 14, 16, BONE, 41 + k, 5.0)
        ball(a, x - 2, y - 2, 5, 6, ROCK, 1, 2.0)
    a.outline(INK)
    silt(a, FX - 42, FX + 42, FY + 1, 14, 6)
    shadow(a, FX + 4, FY + 2, 44, 6)
    return a


def drum(a, x, y, w, h, seed, top=5.0):
    """Tambor de coluna canelada."""
    for j in range(h):
        for i in range(w):
            u = (i + 0.5) / w
            t = top - 4.2 * abs(u - 0.3) ** 1.1 - (1.3 if i % 4 == 3 else 0) + (noise(i / 4, (y + j) / 6, seed) - 0.5) * 1.3
            if j == 0:
                t += 0.9
            if j == h - 1:
                t = 0.9
            a.put(x + i, y + j, tone(MARBLE, t + (bayer(i, j) - 0.5) * 0.5))


def column():
    a = Art(W, H)
    for k in range(4):
        drum(a, FX - 9 + (1 if k == 2 else 0), FY - 18 - k * 11, 19, 11, 50 + k)
    box(a, FX - 13, FY - 8, 27, 8, lambda i, j: 4.6 - i * 0.07 - j * 0.16, MARBLE, 55)
    box(a, FX - 14, FY - 57, 29, 6, lambda i, j: 5.2 - i * 0.07 - j * 0.3, MARBLE, 56)
    box(a, FX - 11, FY - 51, 23, 4, lambda i, j: 3.7 - i * 0.07, MARBLE, 57)
    for s in (-1, 1):  # volutas em onda
        for t in range(26):
            r = 1 + t * 0.17
            a.put(FX + s * 11 + round(math.cos(t * 0.5) * r), FY - 50 + round(math.sin(t * 0.5) * r), MARBLE[5 if t % 5 else 2])
    a.outline(INK)
    silt(a, FX - 17, FX + 18, FY + 1, 15, 5)
    moss(a, 11, p=0.6)
    shadow(a, FX + 6, FY + 2, 24, 6)
    return a


def stump():
    a = Art(W, H)
    drum(a, FX - 9, FY - 18, 19, 11, 60)
    for i in range(19):  # topo quebrado
        n = int(9 * noise(i / 3, 2, 61))
        for j in range(n):
            a.put(FX - 9 + i, FY - 19 - j, tone(MARBLE, 4.6 - i * 0.14 - (i % 4 == 3)))
    box(a, FX - 13, FY - 8, 27, 8, lambda i, j: 4.6 - i * 0.07 - j * 0.16, MARBLE, 62)
    for j in range(17):  # tambor tombado ao lado
        for i in range(20):
            if (i - 3) ** 2 / 14 + (j - 8) ** 2 / 72 < 1 or 3 < i < 18:
                t = 4.6 - abs(j - 5) * 0.32 - (j % 4 == 3) * 0.9
                if (i - 3) ** 2 / 14 + (j - 8) ** 2 / 72 < 1:
                    t = 3.0 - ((i - 3) ** 2 / 14 + (j - 8) ** 2 / 72 < 0.3) * 1.2
                a.put(FX + 14 + i, FY - 16 + j, tone(MARBLE, t))
    a.outline(INK)
    silt(a, FX - 17, FX + 36, FY + 1, 16, 5)
    moss(a, 13, p=0.62)
    shadow(a, FX + 8, FY + 2, 32, 6)
    return a


def arch():
    a = Art(W, H)
    for s in (-1, 1):
        x = FX + s * 24 - 8
        for k in range(4):
            box(a, x + (k % 2), FY - 10 - k * 9, 17, 9, lambda i, j: 4.4 - i * 0.11 - (j == 8) * 2.4 + (j == 0) * 0.7, MARBLE, 70 + k + s)
    for k in range(15):  # aduelas
        ang = math.pi * (0.04 + 0.92 * k / 14)
        if k in (4,):  # uma caiu
            continue
        for r in range(17, 32):
            for q in range(-3, 4):
                b = ang + q * 0.030
                x, y = FX + math.cos(b) * r * 1.02, FY - 34 - math.sin(b) * r * 0.75
                t = 4.7 - (q == 3) * 2.8 - (r < 19) * 1.5 + (r > 29) * 0.6 - math.cos(b) * 0.6 + (noise(x / 4, y / 4, 71) - 0.5)
                a.put(round(x), round(y), tone(MARBLE, t))
    for dx, dy in ((0, -58), (-1, -57), (1, -57), (0, -57), (0, -56)):
        a.put(FX + dx, FY + dy, AMBER[4])
    for x in (-19, -13, 12, 17):  # alga pendurada
        for q in range(5 + int(8 * h2(x, 7, 72))):
            a.put(FX + x + (q % 4 > 1), FY - 40 + q + abs(x) // 4, KELP[3 if q % 3 else 4])
    a.outline(INK)
    silt(a, FX - 36, FX - 12, FY + 1, 17, 5)
    silt(a, FX + 13, FX + 38, FY + 1, 18, 5)
    moss(a, 15, p=0.64)
    shadow(a, FX - 21, FY + 2, 15, 5)
    shadow(a, FX + 28, FY + 2, 15, 5)
    return a


def bell():
    """O sino do templo, caído de lado no lodo, com a serpente alada gravada."""
    a = Art(W, H)
    for j in range(40):
        v = j / 39
        half = 9 + 13 * v ** 1.7 + (3 if j > 34 else 0) + 3 * math.sin(min(1, v * 6) * 1.5)
        for i in range(int(-half), int(half) + 1):
            u = i / half
            t = 4.8 - 3.6 * abs(u + 0.3) ** 1.2 + (noise(i / 5, j / 7, 80) - 0.5) * 1.6
            if j in (8, 9, 29, 30, 35):
                t = 1.4 if j in (9, 30, 35) else 5
            x = FX + i + int((39 - j) * 0.28) - 4
            a.put(x, FY - 40 + j, tone(BRONZE, t))
    for t in range(70):  # espiral gravada
        r = 1 + t * 0.09
        a.put(FX + 1 + round(math.cos(t * 0.35) * r), FY - 20 + round(math.sin(t * 0.35) * r), BRONZE[0])
    stroke(a, bez((FX + 3, FY - 40), (FX + 9, FY - 52), (FX + 16, FY - 40)), 2.2, 2.2, BRONZE, 81, 4.6)
    a.outline(INK)
    silt(a, FX - 28, FX + 27, FY + 1, 19, 7)
    moss(a, 17, p=0.7)
    shadow(a, FX + 5, FY + 2, 31, 6)
    return a


def guard():
    """Estátua do guardião do mar: ave de pescoço longo, asas fechadas em volta do corpo, olhos acesos."""
    a = Art(W, H)
    box(a, FX - 18, FY - 9, 37, 10, lambda i, j: 4.3 - i * 0.05 - (j > 7) * 1.5 + (j == 0) * 0.8, MARBLE, 90)
    ball(a, FX - 13, FY - 36, 27, 30, MARBLE, 91, 4.7)
    stroke(a, bez((FX + 2, FY - 28), (FX - 12, FY - 41), (FX + 1, FY - 49)), 6.5, 4.0, MARBLE, 92, 5.0)
    ball(a, FX - 8, FY - 54, 15, 10, MARBLE, 93, 5.2)
    for q in range(9):  # bico
        for w in range(3 - q // 4):
            a.put(FX - 8 - q, FY - 48 + w + q // 5, MARBLE[4 - w])
    for s in (-1, 1):  # placas da cabeça e asas em penas
        for q in range(9):
            a.put(FX + 5 + q, FY - 50 - q // 2 + (s + 1) * 2, MARBLE[4 if s < 0 else 2])
        for k in range(5):
            stroke(a, bez((FX + s * 9, FY - 32 + k * 2), (FX + s * (20 - k), FY - 26 + k * 3), (FX + s * (15 - k * 2), FY - 10)), 2.4, 1.2, MARBLE, 94 + k, 5.0 - k * 0.4 - (s > 0) * 0.8)
    for x in (-4, -3):
        a.put(FX + x, FY - 50, TEAL[4])
    a.put(FX - 4, FY - 49, TEAL[3])
    for t in range(40):  # espiral no peito, acesa
        r = 0.6 + t * 0.12
        a.put(FX + round(math.cos(t * 0.45) * r), FY - 20 + round(math.sin(t * 0.45) * r), TEAL[4 if t > 24 else 3])
    a.outline(INK)
    silt(a, FX - 22, FX + 23, FY + 2, 20, 5)
    moss(a, 19, p=0.66)
    shadow(a, FX + 5, FY + 3, 26, 6)
    return a


def clam(small=False):
    """Concha gigante aberta, com o manto violeta e a pérola acesa."""
    a = Art(W, H)
    r = 21 if small else 34
    hh = 20 if small else 30
    for up in (1, 0):
        for x in range(-r, r + 1):
            u = x / r
            wave = 3.0 * abs(math.sin((u * 3.5) * math.pi))
            edge = math.sqrt(max(0, 1 - u * u))
            if up:  # valva de trás, em pé
                top = int(hh * edge ** 0.8 + 8 - wave)
                for y in range(4, top):
                    v = 1.6 + y / hh * 2.6 - (wave / 3.0) * 1.3 - u * 0.8 + (noise(x / 5, y / 4, 101) - 0.5)
                    inner = y < top - 4
                    a.put(FX + x, FY - 6 - y, tone(LILAC if inner else BONE, v if inner else v + 1.4))
            else:  # valva da frente, deitada
                bot = int(9 * edge ** 0.7 + 1)
                for y in range(-3, bot):
                    v = 4.7 - y * 0.32 - (wave / 3.0) * 1.7 - u * 0.7 + (noise(x / 5, y / 3, 102) - 0.5)
                    a.put(FX + x, FY - 9 + y, tone(BONE, v))
        if up:  # manto e pérola
            for x in range(-r + 3, r - 2):
                y = int(3 * math.sin(x * 0.7))
                for q in range(5):
                    a.put(FX + x, FY - 15 + y // 2 + q, TEAL[3] if q == 0 and x % 4 == 0 else PINK[2 + (q < 2)])
            p = 9 if small else 13
            ball(a, FX - p // 2, FY - 15 - p, p, p, LILAC, 103, 6.4, 0.2)
            a.put(FX - 2, FY - 12 - p + 2, rgb("ffffff")); a.put(FX - 1, FY - 12 - p + 2, rgb("ffffff"))
    a.outline(INK)
    silt(a, FX - r - 2, FX + r + 3, FY + 1, 21, 5)
    shadow(a, FX + 4, FY + 2, r + 5, 6)
    return a


def kelp(b=False):
    """Alga gigante: três talos que ondulam, folhas em lâmina e bexigas de ar."""
    a = Art(W, H)
    rnd = random.Random(8 if b else 3)
    for s, (x0, tall) in enumerate(((-9, 44), (8, 47), (0, 56)) if not b else ((-8, 50), (9, 40), (1, 46))):
        path = [(FX + x0 + math.sin(t / 8.0 + s * 2 + (1.5 if b else 0)) * (2 + t * 0.09), FY - t) for t in range(tall)]
        for t in range(6, tall - 2, 5):
            side = 1 if (t // 5 + s) % 2 else -1
            n = int(rnd.uniform(11, 19) * (1 - t / 90))
            x, y = path[t]
            for q in range(n):
                w = 2.6 * math.sin(math.pi * min(1, (q + 1) / n)) + 0.6
                cx, cy = x + side * q, y - q * 0.35 + (q * q) * 0.030
                for k in range(-int(w), int(w) + 1):
                    a.put(round(cx), round(cy) + k, KELP[max(1, min(5, (4 if k < 0 else 3 if k == 0 else 2) - (s < 2) - (side > 0) + (k == -int(w))))])
            ball(a, int(x + side * 2) - 2, int(y) - 1, 5, 5, KELP, 5, 5.4, 0.1)
        for x, y in path:
            a.put(round(x) - 1, round(y), KELP[4]); a.put(round(x), round(y), KELP[3]); a.put(round(x) + 1, round(y), KELP[1])
    a.outline(INK)
    silt(a, FX - 17, FX + 18, FY + 2, 22, 6)
    shadow(a, FX + 5, FY + 2, 25, 6)
    return a


def fan():
    """Leque-do-mar: renda de galhos rosa que brilha na ponta."""
    a = Art(W, H)

    def grow(x, y, ang, n, w, d):
        for t in range(n):
            x += math.cos(ang) * 1.0
            y -= math.sin(ang) * 1.0
            for k in range(w):
                a.put(round(x) + k, round(y), PINK[max(1, min(5, 5 - d // 2 - k))] if d else PINK[2])
        if d < 6 and n > 3:
            for s in (-1, 1):
                grow(x, y, ang + s * (0.42 - d * 0.03) + (h2(int(x), int(y), 110) - 0.5) * 0.3, int(n * 0.76), max(1, w - 1), d + 1)
        else:
            a.put(round(x), round(y), PINK[5]); a.put(round(x), round(y) - 1, TEAL[4])
    grow(FX, FY + 1, math.pi / 2, 15, 4, 0)
    a.outline(INK)
    silt(a, FX - 13, FX + 14, FY + 2, 23, 5)
    shadow(a, FX + 5, FY + 2, 24, 6)
    return a


def lamp():
    """Coral-lanterna: haste curva e o sino de medusa aceso, com franjas."""
    a = Art(W, H)
    for s, (dx, top, r) in enumerate(((13, 30, 6), (-15, 37, 8), (2, 47, 11))):
        stroke(a, bez((FX + dx * 0.2, FY), (FX - dx * 0.5, FY - top * 0.5), (FX + dx, FY - top + 5)), 2.6, 1.6, LILAC, 120 + s, 3.6)
        x, y = FX + dx, FY - top
        for j in range(-r, 4):
            for i in range(-r, r + 1):
                if i * i + (j * j if j < 0 else j * j * 9) <= r * r:
                    d = math.hypot(i + r * 0.3, j + r * 0.45) / r
                    a.put(x + i, y + j, tone(TEAL, 5.7 - d * 2.2 - (abs(i) > r - 2) * 0.8))
        for i in range(-r + 1, r, 3):  # franjas
            for q in range(3 + (i * 7 + s) % 5):
                a.put(x + i + (q % 4 == 3), y + 4 + q, TEAL[4 if q < 2 else 3])
        for i in (-r // 2, 0, r // 2):
            a.put(x + i, y - 1, PINK[4])
    a.outline(INK)
    silt(a, FX - 14, FX + 15, FY + 2, 24, 5)
    shadow(a, FX + 4, FY + 2, 22, 6)
    return a


def sponge():
    a = Art(W, H)
    for k, (x, h, w) in enumerate(((-19, 24, 12), (12, 20, 12), (-5, 36, 15), (22, 12, 9))):
        ramp = (AMBER, LILAC, AMBER, LILAC)[k]
        for j in range(h):
            bulge = 1.5 * math.sin(j / h * math.pi) + 0.8 * math.sin(j * 1.1)
            for i in range(int(-w / 2 - bulge), int(w / 2 + bulge) + 1):
                t = 4.5 - 3.6 * abs(i / w + 0.18) + (noise(i / 2, j / 2, 130 + k) - 0.5) * 2.0
                a.put(FX + x + i, FY - j, tone(ramp, t))
        m = oval(w + 1, 6)
        for j in range(6):
            for i in range(w + 1):
                if m.load()[i, j]:
                    a.put(FX + x - w // 2 + i, FY - h - 3 + j, INK if 1 < j < 5 and 2 < i < w - 2 else ramp[5])
    a.outline(INK)
    silt(a, FX - 28, FX + 30, FY + 1, 25, 5)
    shadow(a, FX + 5, FY + 2, 32, 6)
    return a


def stalag():
    """Estalagmites de sal, com veios que brilham."""
    a = Art(W, H)
    for k, (x, h, w) in enumerate(((-17, 34, 17), (16, 27, 16), (0, 53, 21))):
        for j in range(h):
            half = w / 2 * (1 - j / h) ** 0.75 + 0.8 + 0.8 * math.sin(j * 0.9 + k)
            for i in range(int(-half), int(half) + 1):
                u = i / max(1, half)
                t = 3.9 - (u + 0.2) * 1.8 + (noise(i / 3, j / 8, 140 + k) - 0.5) * 1.6 - (j % 7 == 0) * 0.8
                a.put(FX + x + i, FY - j, tone(ROCK, t))
        for j in range(3, int(h * 0.86)):  # veio
            i = round(math.sin(j * 0.32 + k) * w * 0.16 * (1 - j / h) - 1)
            if noise(j / 4, k, 141) > 0.3:
                a.put(FX + x + i, FY - j, TEAL[4 if j % 5 else 5]); a.put(FX + x + i + 1, FY - j, TEAL[2])
    a.outline(INK)
    silt(a, FX - 28, FX + 29, FY + 1, 26, 5)
    shadow(a, FX + 5, FY + 2, 32, 6)
    return a


def rocks():
    a = Art(W, H)
    for k, (x, w, h) in enumerate(((-18, 28, 21), (17, 22, 15), (1, 36, 29))):
        for j in range(h):
            for i in range(-w // 2, w // 2 + 1):
                edge = 1 - (abs(i) / (w / 2)) ** 2.4 - (j / h) ** 2.2 + (noise(i / 5, j / 5, 150 + k) - 0.5) * 0.4
                if edge > 0:
                    t = 1.4 + j / h * 3.0 - i / w * 2.2 + (noise(i / 4, j / 4, 151 + k) - 0.5) * 1.6
                    a.put(FX + x + i, FY - j, tone(ROCK, t))
    a.outline(INK)
    silt(a, FX - 32, FX + 32, FY + 1, 27, 5)
    moss(a, 27, p=0.45)
    shadow(a, FX + 5, FY + 2, 36, 6)
    return a


def spiral():
    """Caramujo gigante vazio."""
    a = Art(W, H)
    for t in range(0, 420):
        ang = t * 0.045
        r = 27 * math.exp(-ang * 0.105)
        x, y = FX - 4 + math.cos(ang) * r * 0.62, FY - 21 + math.sin(ang) * r * 0.55
        w = r * 0.52
        ball(a, int(x - w), int(y - w * 0.9), int(2 * w) + 1, int(1.8 * w) + 1, LILAC if int(ang * 2.1) % 2 else BONE, t // 20, 4.7 + t * 0.002, 0.3)
    for j in range(-10, 11):  # boca
        for i in range(-9, 10):
            d = (i / 9) ** 2 + (j / 10) ** 2
            if d < 1:
                a.put(FX + 21 + i, FY - 13 + j, INK if d < 0.55 else BONE[5 if d > 0.78 else 3])
    a.outline(INK)
    silt(a, FX - 25, FX + 34, FY + 1, 28, 5)
    shadow(a, FX + 5, FY + 2, 34, 6)
    return a


def low(kind):
    """Peças rasteiras, deitadas no chão e sem contorno alto."""
    a = Art(W, H)
    rnd = random.Random({"bones": 1, "glow": 2, "slab": 3, "shells": 4, "anemone": 5, "weed": 6}[kind])
    if kind == "bones":
        for x0, y0, x1, y1 in ((-16, -4, 4, 1), (6, -8, 18, -3), (-6, 5, 10, 7)):
            stroke(a, bez((FX + x0, FY + y0), ((2 * FX + x0 + x1) / 2, FY + (y0 + y1) / 2 - 3), (FX + x1, FY + y1), 30), 2.0, 2.0, BONE, 1, 4.6)
            for x, y in ((x0, y0), (x1, y1)):
                ball(a, FX + x - 3, FY + y - 3, 6, 6, BONE, 2, 5.0)
    elif kind == "glow":
        for _ in range(16):
            x, y, r = FX + rnd.randint(-19, 19), FY + rnd.randint(-8, 8), rnd.choice((2, 2, 3, 4))
            for j in range(-r, r + 1):
                for i in range(-r - 1, r + 2):
                    if (i / (r + 1)) ** 2 + (j / r) ** 2 <= 1:
                        a.put(x + i, y + j, TEAL[2 if i + j > 0 else 3])
            a.put(x - 1, y - 1, TEAL[5])
    elif kind == "slab":
        for y in range(-11, 12):  # laje do templo com a onda gravada
            for x in range(-22, 23):
                if noise((x + 40) / 5, (y + 20) / 5, 160) > 0.18 + 0.5 * max(abs(x) / 22, abs(y) / 11) ** 4:
                    t = 3.0 + (noise(x / 5, y / 4, 161) - 0.5) * 1.6
                    if abs(math.hypot(x + 6, y * 1.6) % 6 - 3) < 0.8:
                        t -= 1.7
                    if y == 11 or x == 22 or abs(x) % 22 == 0:
                        t -= 1.5
                    a.put(FX + x, FY + y, MARBLE[max(1, min(4, int(round(t))))])
    elif kind == "shells":
        for k in range(6):
            x, y = FX + rnd.randint(-18, 18), FY + rnd.randint(-7, 8)
            r = rnd.choice((3, 4, 5))
            ramp = (LILAC, BONE, PINK)[k % 3]
            for j in range(-r, 2):
                for i in range(-r, r + 1):
                    if i * i + j * j * 1.4 <= r * r:
                        a.put(x + i, y + j, ramp[4 if (i + r) % 2 else 2])
            a.put(x, y + 2, ramp[1])
    elif kind == "anemone":
        for k in range(4):
            x, y = FX + (-14, 2, 15, -4)[k], FY + (-3, -6, 2, 6)[k]
            for q in range(11):
                ang = math.tau * q / 11 + k
                for t in range(6):
                    a.put(round(x + math.cos(ang) * t), round(y + math.sin(ang) * t * 0.7), PINK[5 if t == 5 else 3 if t > 2 else 2])
            for i in (-1, 0, 1):
                a.put(x + i, y, AMBER[4])
    else:
        for _ in range(15):
            x, y = FX + rnd.randint(-18, 18), FY + rnd.randint(-6, 8)
            n = rnd.randint(5, 11)
            for q in range(n):
                a.put(x + round(math.sin(q * 0.8 + x) * 1.4), y - q, KELP[4 if q > n - 3 else 3 if q > 2 else 2])
    if kind in ("bones", "shells"):
        a.outline(INK)
    if kind in ("bones", "slab"):
        shadow(a, FX + 2, FY + 2, 22, 8)
    return a


def paint_pieces():
    out = Image.new("RGBA", (W * 4, H * 6))
    made = [ribs(), skull(), spine(), column(), stump(), arch(), bell(), guard(), clam(), clam(True), kelp(), kelp(True), fan(), lamp(),
            sponge(), stalag(), rocks(), spiral()] + [low(k) for k in ("bones", "glow", "slab", "shells", "anemone", "weed")]
    for k, a in enumerate(made):
        out.paste(a.im, (k % 4 * W, k // 4 * H))
    out.save((sys.argv[1] if len(sys.argv) > 1 else MAPS) + "/whirl.png")


if __name__ == "__main__":
    paint_pieces()
