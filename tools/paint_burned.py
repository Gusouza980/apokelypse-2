#!/usr/bin/env python3
"""Arte da Torre Queimada (plano docs/plans/2026-12-24-johto.md, J6): as peças do salão e do porão, a viga que se derruba (de pé,
caindo e no chão, nos três rumos), o encaixe das vigas da arena e os motivos dos golpes de Raikou, Entei e Suicune. Em px de arte (1 px = 2 px
de mundo), com luz de cima-esquerda. Usa as ferramentas de tools/paint_alph.py e paint_azalea.py. Só PIL.
Uso: python3 tools/paint_burned.py [pieces|beams|arena|moves]...; depois godot --headless --import
"""
import math
import os
import random
import sys
from PIL import Image
from paint_alph import Art, MAPS, ROOT, bayer, h2, mask, noise, poly, rgb
from paint_azalea import ball, box, cyl, fill, line, oval, shadow

ARENA = ROOT + "/assets/arena/burned"
W, H, FX, FY = 96, 80, 48, 58
CHAR = [rgb(c) for c in ("0d0f14", "1b1f27", "2d333d", "46505b", "6b7682", "9ca7ae")]
ASH = [rgb(c) for c in ("3a3e47", "5c626b", "848a90", "acafaf", "d2d1ca", "f2efe6")]
RUST = [rgb(c) for c in ("1c0f0e", "41211c", "6e3425", "9c5033", "c67e4e", "e9b482")]
STONE = [rgb(c) for c in ("181c24", "2e3641", "4a5664", "6e7c89", "98a6ad", "c8d2d0")]
SLATE = [rgb(c) for c in ("0e151e", "1a2938", "2a4256", "426176", "6b8d9d", "a6c2c8")]
PAPER = [rgb(c) for c in ("3a3430", "6b6254", "9c9078", "c6b993", "e6dcb8", "fbf6e2")]
WATER = [rgb(c) for c in ("16242f", "20384a", "2f556b", "4f8098", "90bccb", "dcf0f2")]
INK = rgb("0a0b10")


def char_px(a, x, y, t, seed=0, along=0, across=0):
    """Um px de madeira carbonizada: blocos de carvão rachados, com o brilho prateado em cima."""
    cell_x, cell_y = int(along // 6 + (across // 5) * 0.5), int(across // 5)
    crack = (along + (cell_y % 2) * 3 + int(2 * h2(cell_x, cell_y, seed))) % 6 < 1 or across % 5 < 1
    v = t + (h2(cell_x, cell_y, seed + 1) - 0.5) * 1.3 + (bayer(x, y) - 0.5) * 0.7 - (1.5 if crack else 0)
    a.put(x, y, CHAR[max(0, min(5, int(round(v))))])


def log(a, x0, y0, x1, y1, w, seed=0, lift=0):
    """Tora carbonizada de (x0, y0) a (x1, y1), com `w` px de grossura."""
    n = max(1.0, math.hypot(x1 - x0, y1 - y0))
    ux, uy = (x1 - x0) / n, (y1 - y0) / n
    lo = (int(min(x0, x1) - w), int(min(y0, y1) - w))
    hi = (int(max(x0, x1) + w) + 1, int(max(y0, y1) + w) + 1)
    side = 1 if (-uy * -0.5 + ux * -0.86) > 0 else -1  # lado que olha para a luz
    for y in range(lo[1], hi[1]):
        for x in range(lo[0], hi[0]):
            dx, dy = x + 0.5 - x0, y + 0.5 - y0
            s, d = dx * ux + dy * uy, -dx * uy + dy * ux
            rag = (h2(int(d * 1.3) + 40, int(seed), 7) - 0.5) * 7
            if -rag * 0.4 < s < n + rag and abs(d) < w / 2:
                e = d * side / (w / 2)
                char_px(a, x, y, 2.6 + e * 1.9 - max(0, -e - 0.55) * 2, seed, s, d + w)


def ash(a, x0, x1, y, seed, tall=5):
    """Cinza encostada no pé da peça."""
    n = x1 - x0
    for x in range(x0, x1):
        u = (x - x0) / n
        top = tall * math.sin(math.pi * u) ** 0.7 * (0.45 + 0.85 * noise(x / 6, seed, 5))
        low = 2.6 * math.sin(math.pi * u) ** 0.5 * (0.5 + noise(x / 5, seed, 6))
        for d in range(-int(top), int(low) + 1):
            t = 3.0 - (d + top) * 0.34 + (bayer(x, y + d) - 0.5)
            a.put(x, y + d, ASH[4 if d == -int(top) and top > 1 else max(1, min(3, int(round(t))))])


def soot(a, y0, y1, amount=1.0, seed=3):
    """Fuligem que sobe de baixo: escurece o que já está desenhado."""
    for y in range(y0, y1):
        for x in range(a.w):
            if not a.solid(x, y):
                continue
            u = (y - y0) / (y1 - y0)
            if u * amount + (noise(x / 5, y / 9, seed) - 0.5) * 0.9 > 0.42 + (bayer(x, y) - 0.5) * 0.3:
                c = a.px[x, y]
                a.put(x, y, tuple(int(v * k) for v, k in zip(c[:3], (0.40, 0.42, 0.48))))


def plinth(a, w=48, h=8):
    box(a, FX - w // 2, FY - h, w, h + 1, lambda i, j: (5.2 if j < 4 else 3.4) - i * 0.03, STONE, 3)
    box(a, FX - w // 2 + 4, FY - h - 4, w - 8, 5, lambda i, j: 4.7 - i * 0.03, STONE, 4)
    for i in range(w):
        a.put(FX - w // 2 + i, FY - h + 4, STONE[1])


def bird(a, broken=False):
    """O pássaro da torre em pedra: asas erguidas, crista e cauda em leque."""
    base = FY - 11
    for s in (-1, 1):  # asas: leque de penas cheias
        if broken and s > 0:
            continue
        for y in range(-46, 0):
            for x in range(0, 34):
                r, ang = math.hypot(x, y + 10), math.degrees(math.atan2(-(y + 10), x))
                if not 4 < ang < 84 or r < 5:
                    continue
                k = int((ang - 4) / 13.5)
                n = (19 + k * 2.6) * (0.55 if broken else 1)
                f = ((ang - 4) / 13.5) % 1
                if r > n - 5 * abs(f - 0.5) ** 1.5 * 4:
                    continue
                t = 4.4 - (s > 0) * 0.9 - (f < 0.16) * 2.6 - (r % 9 < 1.3) * 0.9 + (f > 0.8) * 0.5
                a.put(FX + s * (x + 3), base + y, STONE[max(1, min(5, int(round(t))))])
    ball(a, FX - 9, base - 27, 18, 29, STONE, 6, 5.2)  # corpo
    if not broken:
        ball(a, FX - 6, base - 37, 12, 13, STONE, 7, 5.4)
        for k, (dx, n) in enumerate(((-3, 6), (0, 9), (3, 7))):
            for t in range(n):
                a.put(FX + dx + k - 1 + t // 4, base - 36 - t, STONE[5 if k < 2 else 3])
        for t in range(5):
            a.put(FX - 7 - t, base - 30 + t // 2, STONE[4]); a.put(FX - 7 - t, base - 29 + t // 2, STONE[2])
        a.put(FX - 3, base - 32, INK); a.put(FX - 2, base - 32, INK)
    else:
        for i in range(-6, 7):  # corte do pescoço
            for j in range(4):
                if abs(i) + j < 8:
                    a.put(FX + i, base - 27 + j, STONE[5 if j == 0 else 3])
    for k in range(5):  # penas do peito
        for i in range(-6 + k % 2 * 2, 7, 4):
            a.put(FX + i, base - 20 + k * 4, STONE[1]); a.put(FX + i + 1, base - 19 + k * 4, STONE[1])


def statue(broken=False):
    a = Art(W, H)
    bird(a, broken)
    plinth(a)
    soot(a, FY - 48, FY - 2, 0.95, 11 if broken else 12)
    if broken:  # a cabeça e a ponta da asa no chão
        ball(a, FX + 20, FY - 11, 15, 12, STONE, 8, 5.2)
        for t in range(6):
            a.put(FX + 33 + t // 2, FY - 9 + t, STONE[4]); a.put(FX + 34 + t // 2, FY - 9 + t, STONE[2])
        a.put(FX + 25, FY - 6, INK); a.put(FX + 26, FY - 6, INK)
    a.outline(INK)
    ash(a, FX - 32, FX + (42 if broken else 32), FY + 1, 5, 6)
    shadow(a, FX + 6, FY + 2, 36, 7)
    return a


def stump():
    """Pilar do salão que queimou até a metade."""
    a = Art(W, H)
    for x in range(-12, 12):
        top = 34 + int(14 * noise(x / 3.5, 4, 21) + (8 if -8 < x < -1 else 0))
        for y in range(top):
            e = 1 - abs((x + 4) / 12)
            char_px(a, FX + x, FY - y, 1.0 + 3.0 * e - (0.8 if y > top - 3 else 0), 22, y, x + 12)
    for y in (FY - 10, FY - 26):
        cyl(a, FX - 13, y, 26, 3, RUST, 23, 4.6)
    a.outline(INK)
    ash(a, FX - 21, FX + 21, FY + 1, 6, 6)
    shadow(a, FX + 7, FY + 2, 23, 6)
    return a


def rafter():
    """Tesoura do telhado caída: triângulo de vigas encostado no chão."""
    a = Art(W, H)
    log(a, FX - 40, FY - 5, FX + 40, FY - 5, 9, 31)
    log(a, FX - 38, FY - 8, FX - 2, FY - 45, 8, 32)
    log(a, FX + 38, FY - 8, FX + 4, FY - 45, 8, 33)
    log(a, FX, FY - 8, FX + 1, FY - 47, 7, 34)
    log(a, FX - 21, FY - 23, FX, FY - 9, 5, 35)
    log(a, FX + 21, FY - 23, FX, FY - 9, 5, 36)
    for x, y in ((-3, -44), (-3, -11), (-37, -9), (31, -9)):  # chapas de ferro
        box(a, FX + x, FY + y, 8, 7, lambda i, j: 4.2 - i * 0.3, RUST, 37)
        a.put(FX + x + 2, FY + y + 2, RUST[5]); a.put(FX + x + 5, FY + y + 4, RUST[0])
    a.outline(INK)
    ash(a, FX - 44, FX - 8, FY + 1, 7, 6)
    ash(a, FX + 6, FX + 44, FY + 1, 8, 5)
    shadow(a, FX + 5, FY + 1, 44, 7)
    return a


def pile():
    a = Art(W, H)
    for k, (x0, y0, x1, y1, w) in enumerate(((-36, -16, 30, -24, 9), (34, -10, -26, -30, 9), (-38, -5, 38, -7, 10), (-12, -4, 16, -40, 8), (-30, -26, -8, -6, 7))):
        log(a, FX + x0, FY + y0, FX + x1, FY + y1, w, 41 + k)
    for x, y in ((-37, -5), (37, -7)):  # topo serrado das toras, ainda claro por dentro
        ball(a, FX + x - 4, FY + y - 5, 8, 10, RUST, 46, 4.4)
    a.outline(INK)
    ash(a, FX - 42, FX + 42, FY + 1, 9, 9)
    shadow(a, FX + 5, FY + 2, 43, 7)
    return a


def screen():
    """Biombo de quatro folhas: a pintura das três bestas, meio comida pelo fogo."""
    a = Art(W, H)
    tints = (rgb("a8863a"), rgb("8a4a34"), rgb("3f7286"), rgb("8c8058"))
    for n in range(4):
        x0 = FX - 40 + n * 20
        for i in range(20):
            up = (i * 0.32 if n % 2 == 0 else (19 - i) * 0.32)
            burn = 6 + 22 * noise((x0 + i) / 7, 3, 51) * (1.25 if n in (1, 3) else 0.7)
            for j in range(43):
                y = FY - 1 - j - int(up)
                if j > 43 - burn + 6 and n != 0:
                    continue
                frame = i in (0, 1, 18, 19) or j < 3 or j > 39
                near = j > 43 - burn + 1 and n != 0
                t = 4.2 - (0.9 if n % 2 else 0) + (noise((x0 + i) / 6, j / 6, 52) - 0.5) * 1.2
                c = CHAR[3 if i in (0, 18) else 1] if frame else (CHAR[1 if bayer(i, j) < 0.6 else 2] if near else PAPER[max(1, min(5, int(round(t))))])
                if not frame and not near and 7 < j < 31:
                    cx, cy = i - 9.5, j - 17
                    body = (cx / 7.5) ** 2 + ((cy + 2) / 5) ** 2 < 1 or (abs(cx + 5) < 1.4 and -10 < cy < 0) or (abs(cx - 4) < 1.4 and -10 < cy < 0) or ((cx + 5) ** 2 + (cy - 6) ** 2 < 11)
                    if n < 3 and body:
                        c = tints[n] if (cx + cy) % 5 > 1 else tuple(int(v * 0.7) for v in tints[n])
                    elif n == 3 and abs(math.hypot(cx, cy) - 6) < 1.3:
                        c = tints[1]
                a.put(x0 + i, y, c)
    a.outline(INK)
    ash(a, FX - 43, FX + 43, FY + 1, 10, 4)
    shadow(a, FX + 5, FY + 1, 44, 6)
    return a


def lantern():
    """Lanterna de pedra apagada, com fuligem na janela."""
    a = Art(W, H)
    box(a, FX - 12, FY - 7, 24, 8, lambda i, j: (4.9 if j < 3 else 3.2) - i * 0.06, STONE, 61)
    cyl(a, FX - 5, FY - 25, 10, 19, STONE, 62)
    box(a, FX - 11, FY - 29, 22, 5, lambda i, j: 4.8 - i * 0.08 - j * 0.3, STONE, 63)
    box(a, FX - 8, FY - 41, 16, 12, lambda i, j: 4.0 - i * 0.1, STONE, 64)
    for i in range(-4, 4):
        for j in range(8):
            a.put(FX + i, FY - 39 + j, INK if j > 1 else CHAR[1])
    m = mask((32, 12), lambda pen, k: pen.polygon([(16 * k, 0), (22 * k, 4 * k), (32 * k, 9 * k), (30 * k, 12 * k), (2 * k, 12 * k), (0, 9 * k), (10 * k, 4 * k)], fill=255))
    fill(a, m, FX - 16, FY - 52, lambda i, j: 5.0 - i * 0.08 - j * 0.1, STONE, 65)
    ball(a, FX - 4, FY - 58, 8, 8, STONE, 66, 5.0)
    soot(a, FY - 50, FY - 22, 0.8, 67)
    a.outline(INK)
    ash(a, FX - 18, FX + 18, FY + 1, 11, 4)
    shadow(a, FX + 6, FY + 2, 21, 5)
    return a


def stair():
    """Escada quebrada: cinco degraus e o resto no ar."""
    a = Art(W, H)
    for n in range(6):
        y = FY - 6 - n * 8
        x0, x1 = FX - 36 + n * 5, FX + 36
        gone = {4: 34, 5: 22}.get(n, 99)
        for i in range(x1 - x0):
            if i > gone + 5 * h2(i // 3, n, 71):
                continue
            for j in range(4):
                char_px(a, x0 + i, y - 4 + j, 4.4 - j * 0.3 - i * 0.012, 72 + n, i, j + 1)
            for j in range(6):
                if h2(i // 11, n, 73) > 0.22 or n < 2:
                    char_px(a, x0 + i, y + j, 1.7 - i * 0.01, 74 + n, i, j)
    log(a, FX - 40, FY - 2, FX - 10, FY - 50, 6, 78)
    log(a, FX + 38, FY - 1, FX + 38, FY - 27, 6, 79)
    a.outline(INK)
    ash(a, FX - 44, FX + 44, FY + 1, 12, 5)
    shadow(a, FX + 5, FY + 1, 45, 7)
    return a


def tile_rows(a, m, ox, oy, slant, seed, holes=0.18):
    mp = m.load()
    for j in range(m.height):
        for i in range(m.width):
            if not mp[i, j]:
                continue
            row = j // 6
            u = i + row * 4 + int(j * slant)
            cx, ly = u % 8, j % 6
            if h2(u // 8, row, seed) < holes:
                char_px(a, ox + i, oy + j, 0.9, seed, i, j)
                continue
            t = 4.2 - abs(cx - 3) * 0.75 - (1.7 if ly == 5 else 0) + (0.8 if ly == 0 else 0) + (h2(u // 8, row, seed + 1) - 0.5) * 1.2
            a.put(ox + i, oy + j, SLATE[max(0, min(5, int(round(t))))])


def roof():
    """Um pedaço inteiro do telhado no chão: telha azul com a cumeeira virada."""
    a = Art(W, H)
    log(a, FX - 38, FY - 4, FX + 38, FY - 6, 8, 81)
    m = mask((84, 32), lambda pen, k: pen.polygon([(0, 30 * k), (14 * k, 2 * k), (44 * k, 0), (76 * k, 6 * k), (84 * k, 26 * k), (52 * k, 32 * k), (24 * k, 27 * k)], fill=255))
    tile_rows(a, m, FX - 42, FY - 37, 0.35, 82)
    for t in range(62):  # cumeeira
        x, y = FX - 28 + t, FY - 38 + int(t * 0.07)
        for q in range(5):
            a.put(x, y + q, SLATE[[5, 4, 3, 1, 0][q] if t % 9 > 0 else 1])
    ball(a, FX - 35, FY - 43, 11, 11, SLATE, 83, 5.4)
    log(a, FX + 12, FY - 2, FX + 36, FY - 41, 6, 84)
    a.outline(INK)
    ash(a, FX - 44, FX + 44, FY + 1, 13, 7)
    shadow(a, FX + 5, FY + 1, 45, 7)
    return a


def ramp():
    """Rampa do porão: tábuas largas subindo até a claridade; a corda clara diz que se usa."""
    a = Art(W, H)
    for n in range(5):
        x = FX - 23 + n * 10
        for t in range(52):
            u = t / 52
            for q in range(9):
                X, Y = round(x + (FX - x - 4) * u * 0.30 + q * (1 - u * 0.28)), FY - t
                char_px(a, X, Y, 3.0 + u * 2.2 - q * 0.18 - (n % 2) * 0.5, 91 + n, t, q + 1)
    for t in range(7, 52, 11):  # travessas
        w = 26 - t * 0.14
        for i in range(-int(w), int(w) + 1):
            for q in range(3):
                a.put(FX + i, FY - t + q, RUST[4 - q if i < 8 else 3 - min(q, 2)])
    for s in (-1, 1):  # corda com papéis
        for t in range(48):
            x = FX + s * (30 - t * 0.17)
            for q in range(3):
                a.put(round(x) + q - 1, FY - 2 - t, ASH[5 if (t + q) % 4 < 2 else 3])
        for t in (10, 26, 40):
            shide(a, round(FX + s * (30 - t * 0.17)) - 2, FY - t)
    for i in range(-15, 16):  # claridade no alto
        for j in range(4):
            if bayer(i, j) > j * 0.22:
                a.put(FX + i, FY - 53 - j, WATER[5 - (j > 1)])
    a.outline(INK)
    ash(a, FX - 38, FX - 12, FY + 1, 14, 5)
    ash(a, FX + 14, FX + 38, FY + 1, 15, 5)
    shadow(a, FX + 4, FY + 1, 36, 6)
    return a


def shide(a, x, y):
    """Papel branco dobrado em raio: a marca do que se pode usar."""
    for j in range(11):
        s = [0, 0, 0, 3, 3, 3, 1, 1, 1, 4, 4][j]
        for i in range(4):
            a.put(x + s + i, y + j, ASH[5] if j % 3 != 2 else ASH[4] if i < 3 else ASH[2])


def barrel():
    a = Art(W, H)
    for x, h, w, s in ((-24, 27, 21, 1), (1, 32, 23, 2), (25, 18, 20, 3)):
        for i in range(w):
            for j in range(h - (int(6 * noise(i / 4, s, 95)) if s != 2 else 0)):
                bulge = abs(i / w - 0.32)
                char_px(a, FX + x - w // 2 + i, FY - j, 4.3 - bulge * 5.0, 96 + s, j * 0.6, i)
        for y in (6, 15, 24):
            if y < h - 4:
                cyl(a, FX + x - w // 2 - 1, FY - y, w + 2, 2, RUST, 99, 4.8)
    top = oval(23, 8)
    for j in range(8):
        for i in range(23):
            if top.getpixel((i, j)):
                a.put(FX - 10 + i, FY - 35 + j, WATER[4 if (i + j * 2) % 9 < 2 else 2] if 2 < i < 20 and 1 < j < 7 else CHAR[4])
    a.outline(INK)
    ash(a, FX - 38, FX + 38, FY + 1, 16, 6)
    shadow(a, FX + 5, FY + 2, 39, 6)
    return a


def column():
    """Alicerce do porão: pedra encaixada com limo seco e água escorrida."""
    a = Art(W, H)
    for j in range(52):
        w = 15 + (3 if j < 6 else 0) + (2 if j > 46 else 0)
        for i in range(-w, w):
            row = j // 8
            u = i + (row % 2) * 7 + 40
            seam = j % 8 == 0 or u % 14 == 0
            t = 3.9 - 1.6 * abs((i + 5) / 20) - (1.0 if i > 9 else 0) + (0.8 if (j % 8 == 7 or u % 14 == 1) else 0) + (h2(u // 14, row, 101) - 0.5) * 1.3 - (1.8 if seam else 0) + (bayer(i, j) - 0.5) * 0.6
            a.put(FX + i, FY - j, STONE[max(0, min(5, int(round(t))))])
    for x, n in ((-6, 30), (4, 38), (9, 22)):
        for t in range(n):
            a.put(FX + x, FY - 51 + t, WATER[3 if t % 5 else 4])
    a.outline(INK)
    shadow(a, FX + 7, FY + 2, 29, 7)
    return a


# ---------------------------------------------------------------- peças de chão


def low_ash():
    a = Art(W, H)
    for y in range(-12, 13):
        for x in range(-34, 35):
            d = math.hypot(x / 34, y / 12) + (noise(x / 6, y / 4, 111) - 0.5) * 0.7
            if d < 0.86 and (d < 0.7 or bayer(x, y) > 0.5):
                t = 3.7 - d * 2.0 - (y / 12) * 0.8 + (noise(x / 3, y / 2, 112) - 0.5) * 1.6
                a.put(FX + x, FY + y - 4, ASH[max(1, min(4, int(round(t))))])
    return a


def low_planks():
    a = Art(W, H)
    for k, (x, y, ang, n) in enumerate(((-22, -8, 0.3, 40), (-6, 5, -0.22, 38), (4, -13, 0.9, 24))):
        for t in range(n):
            for q in range(6):
                X, Y = round(FX + x + math.cos(ang) * t - math.sin(ang) * q), round(FY + y + math.sin(ang) * t + math.cos(ang) * q)
                if t > n - 4 and h2(q, k, 113) > 0.5:
                    continue
                char_px(a, X, Y, 3.6 - q * 0.35, 114 + k, t, q + 1)
                a.put(X, Y + 1, CHAR[0], 255) if q == 5 else None
    shadow(a, FX + 3, FY + 2, 32, 11)
    return a


def low_tiles():
    """Telhas caídas, chatas: placas giradas, com a beira de cima clara, espessura escura e quinas lascadas."""
    a = Art(W, H)
    rnd = random.Random(121)
    spots = [(-30, -9, .5), (-17, -12, -.35), (-22, 1, .15), (-6, -4, .9), (4, -11, .3), (12, 0, -.6), (24, -8, .45), (30, 3, -.2), (-2, 5, -.1)]
    for x0, y0, ang in spots:
        L, T = rnd.choice((7, 8, 9)), 5
        chip = rnd.choice((-1, 1))
        ca, sa = math.cos(ang), math.sin(ang)
        for lift in (2, 1, 0):  # sombra, espessura, face
            for y in range(-11, 12):
                for x in range(-12, 13):
                    u, v = x * ca + y * 1.5 * sa, -x * sa + y * 1.5 * ca
                    if abs(u) > L or abs(v) > T or u * chip + v > L + T - 5:
                        continue
                    if lift:
                        a.put(FX + x0 + x, FY + y0 + y + lift, INK if lift == 2 else SLATE[0], 130 if lift == 2 else 255)
                    else:
                        t = 3 - (u > L * 0.35) + (v < -T + 1.7) - (abs(u) < 0.6) * 1
                        a.put(FX + x0 + x, FY + y0 + y, SLATE[max(1, min(5, t))])
    for k in range(14):
        a.put(FX + rnd.randint(-38, 38), FY + rnd.randint(-14, 9), SLATE[rnd.choice((1, 3))])
    return a


def low_puddle():
    a = Art(W, H)
    for y in range(-13, 14):
        for x in range(-38, 39):
            d = math.hypot(x / 37, y / 12.5) + (noise(x / 9, y / 5, 131) - 0.5) * 0.55
            if d > 0.86:
                continue
            c = WATER[1]
            if d > 0.78:
                c = CHAR[0] if y < 3 else ASH[1]
            elif (x + y * 2) % 23 < 7 and noise(x / 11, y / 4, 132) > 0.42:
                c = WATER[3 if (x + y * 2) % 23 < 4 else 2]
            elif noise(x / 8, y / 3, 133) > 0.62:
                c = WATER[2]
            a.put(FX + x, FY + y - 4, c)
    for x, y in ((-14, -6), (9, -1), (-2, -10)):  # gotas de chuva: anéis
        for k in range(20):
            ang = k / 20 * math.tau
            a.put(round(FX + x + 5 * math.cos(ang)), round(FY + y + 2 * math.sin(ang)), WATER[4])
    return a


def low_mat(burnt):
    a = Art(W, H)
    for y in range(26):
        for x in range(54):
            d = min(x, 53 - x, y, 25 - y) + (noise(x / 6, y / 5, 141 + burnt) - 0.5) * 8
            hole = noise(x / 8, y / 6, 143 + burnt * 5)
            if d < -1.5 or hole > (0.76 if not burnt else 0.62):
                continue
            edge = y in (0, 1, 24, 25)
            t = 3.1 + (0.7 if (x + y) % 3 == 0 else 0) - (0.8 if y % 2 else 0) + (noise(x / 9, y / 4, 142) - 0.5) * 1.3
            c = RUST[2 if x % 6 < 4 else 3] if edge else PAPER[max(1, min(4, int(round(t))))]
            if hole > (0.70 if not burnt else 0.55) or d < 0.8:
                c = CHAR[1 if bayer(x, y) < 0.7 else 2]
            a.put(FX - 27 + x, FY - 17 + y, c)
    return a


def low_rope():
    a = Art(W, H)
    for t in range(220):
        ang = t * 0.115
        r = 6 + t * 0.075
        x, y = FX - 4 + math.cos(ang) * r, FY - 5 + math.sin(ang) * r * 0.5
        for q in range(3):
            a.put(round(x), round(y) + q, ASH[[4, 2, 1][q] if t % 5 > 1 else [3, 1, 0][q]])
    for t in range(24):
        for q in range(3):
            a.put(FX + 17 + t, FY - 4 + int(3 * math.sin(t / 4)) + q, ASH[[4, 2, 1][q]])
    return a


def low_soot():
    a = Art(W, H)
    for y in range(-16, 17):
        for x in range(-38, 39):
            ang = math.atan2(y * 2.2, x)
            r = math.hypot(x, y * 2.2)
            lim = 23 + 13 * noise(ang * 2.8 + 9, 2, 151)
            if r < lim and bayer(x, y) > (r / lim) ** 2.2 * 0.95:
                a.put(FX + x, FY + y - 4, CHAR[0 if r < lim * 0.55 else 1], 150)
    return a


def low_nest():
    """Cama de uma besta: palha chamuscada em anel, dentro de um círculo de pedras."""
    a = Art(W, H)
    for y in range(-17, 18):
        for x in range(-38, 39):
            d = math.hypot(x / 36, y / 16)
            if d < 0.98:
                ang = math.atan2(y * 2.2, x)
                straw = math.sin(ang * 34 + d * 16 + noise(x / 4, y / 3, 161) * 5)
                if d > 0.55:
                    c = RUST[max(1, min(4, int(round(2.4 + straw * 1.2 - (y > 0) * 0.5))))] if d < 0.9 or straw > 0 else None
                else:
                    c = CHAR[1 if straw < 0.2 else 2]
                if c:
                    a.put(FX + x, FY + y - 4, c)
    for k in range(13):
        ang = k / 13 * math.tau
        x, y = round(FX + 40 * math.cos(ang)), round(FY - 4 + 17.5 * math.sin(ang))
        for i in range(-3, 4):
            for j in range(-3, 3):
                if abs(i) + abs(j) < 5:
                    a.put(x + i, y + j, STONE[max(1, min(5, 4 - (i + j) // 2 - (j > 0)))])
            a.put(x + i, y + 3, INK, 150)
    return a


def low_books():
    a = Art(W, H)
    rnd = random.Random(171)
    for k in range(7):
        x, y = FX + rnd.randint(-30, 18), FY + rnd.randint(-12, 4)
        c = (RUST, SLATE, PAPER)[k % 3]
        for i in range(12):
            for j in range(8):
                a.put(x + i, y + j, c[3 if j < 1 else 2] if j < 6 else PAPER[4 - (i % 3 == 0)])
        for i in range(5):
            a.put(x + 3 + i, y + 2, PAPER[3])
        for i in range(12):
            a.put(x + i, y + 8, INK, 150)
            if h2(i, k, 172) > 0.55:
                a.put(x + i, y + rnd.randint(0, 5), CHAR[1])
    return a


def paint_pieces():
    arts = [statue(), statue(True), stump(), rafter(), pile(), screen(), lantern(), stair(), roof(), ramp(), barrel(), column(),
            low_ash(), low_planks(), low_tiles(), low_puddle(), low_mat(0), low_rope(), low_soot(), low_nest(), low_mat(1), low_books()]
    out = Image.new("RGBA", (W * 4, H * ((len(arts) + 3) // 4)), (0, 0, 0, 0))
    for i, a in enumerate(arts):
        out.paste(a.im, (i % 4 * W, i // 4 * H))
    out.save(f"{MAPS}/burned.png")


# ---------------------------------------------------------------- a viga

BW, BH, BX, BY = 176, 248, 24, 124  # célula e pé
LONG = {"e": 122, "n": 108, "s": 108}


def heap(a, x0, y0, x1, y1, seed):
    """Viga no chão: a tora grossa, duas menores atravessadas e o entulho, ocupando os 2 tiles do vão."""
    n = math.hypot(x1 - x0, y1 - y0)
    ux, uy = (x1 - x0) / n, (y1 - y0) / n
    wx, wy = -uy, ux
    rnd = random.Random(seed)
    for k in range(int(n / 5)):  # entulho embaixo
        t, d = rnd.random() * n, (rnd.random() - 0.5) * 30
        cx, cy = x0 + ux * t + wx * d, y0 + uy * t + wy * d
        ball(a, int(cx) - 5, int(cy) - 4, 11, 9, CHAR if k % 3 else RUST, seed + k, 4.2)
    for t, d0, d1 in ((0.10, -15, 13), (0.32, 14, -14), (0.52, -15, 14), (0.72, 14, -15), (0.92, -14, 13)):
        c = (x0 + ux * n * t, y0 + uy * n * t)
        log(a, c[0] + wx * d0 - ux * 8, c[1] + wy * d0 - uy * 8, c[0] + wx * d1 + ux * 8, c[1] + wy * d1 + uy * 8, 7, seed + int(t * 50))
    log(a, x0, y0, x1, y1, 17, seed)
    for t in (0.1, 0.5, 0.86):  # cintas de ferro
        for d in range(-9, 10):
            for q in range(3):
                a.put(round(x0 + ux * (n * t + q) + wx * d), round(y0 + uy * (n * t + q) + wy * d), RUST[max(1, min(5, int(4.4 - abs(d + 3) * 0.3)))])


def rope_at(a, x, y, w):
    for i in range(-w, w + 1):
        for q in range(4):
            a.put(x + i, y + q, ASH[[5, 4, 3, 2][q] if (i + q) % 5 else 1])
    for i in (-w + 1, w - 6):
        shide(a, x + i - 1, y + 4)


def standing(charred=False):
    """De pé, escorada, com a corda clara e os papéis."""
    a = Art(BW, BH)
    log(a, BX, BY - 2, BX + 1, BY - 84, 17, 201)
    for y in (BY - 14, BY - 74):
        cyl(a, BX - 9, y, 19, 4, RUST, 202, 4.8)
    if not charred:
        rope_at(a, BX, BY - 54, 10)
    a.outline(INK)
    ash(a, BX - 16, BX + 16, BY + 1, 17, 5)
    shadow(a, BX + 6, BY + 2, 19, 6)
    return a


def beam_frame(way, n):
    a = Art(BW, BH)
    if n == 0:
        return standing()
    if n == 5:  # toco: caiu e ainda não voltou
        for x in range(-9, 9):
            for y in range(6 + int(8 * noise(x / 3, 5, 211))):
                char_px(a, BX + x, BY - y, 3.6 - abs(x + 3) * 0.2, 212, y, x + 9)
        a.outline(INK)
        ash(a, BX - 15, BX + 15, BY + 1, 18, 4)
        shadow(a, BX + 5, BY + 2, 16, 5)
        return a
    long_ = LONG[way]
    tips = {"e": ((46, -78), (92, -52), (116, -20)), "n": ((0, -96), (0, -103), (0, -107)), "s": ((0, -58), (0, -6), (0, 62))}[way]
    if n < 4:
        x, y = tips[n - 1]
        foot = 0 if way != "s" else -4 + n * 3
        if way == "s" and n == 2:  # vem na direção da câmera: só se vê a ponta
            log(a, BX, BY + 6, BX, BY - 26, 21, 201)
            ball(a, BX - 11, BY - 30, 22, 22, RUST, 203, 4.4)
        else:
            log(a, BX, BY + foot, BX + x, BY + y, 17, 201)
        for t in (0.5, 0.7):
            px, py = BX + x * t, BY + y * t
            for d in range(-9, 10):
                nn = max(1, math.hypot(x, y))
                for q in range(4):
                    a.put(round(px - y / nn * d + x / nn * q), round(py + x / nn * d + y / nn * q), ASH[5 - q if q < 3 else 2])
        a.outline(INK)
        shadow(a, BX + (x // 2 if way == "e" else 6), BY + 3, 24 + (abs(x) // 3), 7)
        return a
    ends = {"e": (2, -8, long_, -8), "n": (0, -4, 0, -long_ - 2), "s": (0, 2, 0, long_)}[way]
    heap(a, BX + ends[0], BY + ends[1], BX + ends[2], BY + ends[3], 221 + ord(way))
    a.outline(INK)
    # Cinza levantada dos dois lados e a sombra embaixo.
    if way == "e":
        ash(a, BX - 4, BX + long_ + 6, BY + 7, 19, 4)
        shadow(a, BX + long_ // 2 + 4, BY + 7, long_ // 2 + 8, 7)
    else:
        lo, hi = (BY - long_ - 4, BY + 2) if way == "n" else (BY, BY + long_ + 4)
        for y in range(lo, hi):
            for s in (-1, 1):
                w = int(2 + 5 * noise(y / 6, s + 5, 20))
                edge = next((x for x in range(24) if not a.solid(BX + s * x, y)), 14)
                for q in range(w):
                    if q + edge < 21 and bayer(q, y) > q * 0.12:
                        a.put(BX + s * (edge + q), y, ASH[3 - q // 2 if s < 0 else 2 - q // 3])
        for y in range(lo, hi + 3):
            for x in range(BX + 4, BX + 24):
                if a.px[x, y][3] == 0 and x - BX < 20 + bayer(x, y) * 3:
                    a.put(x, y, (18, 16, 22), 112)
    return a


def paint_beams():
    out = Image.new("RGBA", (BW * 6, BH * 3), (0, 0, 0, 0))
    for r, way in enumerate("ens"):
        for n in range(6):
            out.paste(beam_frame(way, n).im, (n * BW, r * BH))
    out.save(f"{MAPS}/burned_beam.png")


# ---------------------------------------------------------------- golpes

VOLT = [rgb(c) for c in ("33260a", "8a6412", "e0a820", "ffe25a", "fff6b8", "ffffff")]
FLAME = [rgb(c) for c in ("33100e", "7a1c10", "c43a18", "ff7a34", "ffc04a", "fff2a8")]
FROST = [rgb(c) for c in ("102840", "1c5a80", "3f9cc0", "7fe6f4", "c8f8fa", "ffffff")]
CELL = 64


def bolt_cell(f):
    """Raio que desce do teto: zigue-zague grosso com dois galhos; não clareia nada em volta."""
    a = Art(CELL, CELL * 2)
    rnd = random.Random(300 + f)
    x, y, pts = 32 + rnd.randint(-7, 7), 2, []
    while y < 118:
        pts.append((x, y))
        y += rnd.randint(11, 17)
        x = 32 + rnd.randint(-10, 10) * (1 if y < 96 else 0)
    pts.append((32, 118))
    def way(ps, w):
        for (x0, y0), (x1, y1) in zip(ps, ps[1:]):
            n = max(abs(x1 - x0), abs(y1 - y0), 1)
            for k in range(n + 1):
                cx, cy = x0 + (x1 - x0) * k / n, y0 + (y1 - y0) * k / n
                for d in range(-w, w + 1):
                    if abs(d) <= w - (f == 2):
                        a.put(round(cx) + d, round(cy), VOLT[5 if d == 0 else 4 if abs(d) == 1 else 3 if abs(d) == 2 else 2])
    way(pts, 3)
    for k, sg in ((2, 1), (4, -1)):
        x0, y0 = pts[k]
        way([(x0, y0), (x0 + sg * 9, y0 + 8), (x0 + sg * 13, y0 + 20)], 1)
    a.outline(VOLT[0])
    return a


def pillar_cell(f):
    """Coluna de lava e fogo que rompe o piso."""
    a = Art(CELL, CELL * 2)
    top = (70, 30, 14, 46)[f]
    for y in range(top, 120):
        u = (y - top) / (120 - top)
        w = (7 + 9 * u ** 0.6 + 3 * math.sin(y * 0.32 + f * 2)) * (0.7 if f == 3 else 1)
        for x in range(-int(w), int(w) + 1):
            e = 1 - abs(x) / (w + 0.5)
            t = e * 5.4 - (1 - u) * 1.2 + (noise(x / 4 + 20, y / 7 + f * 3, 310) - 0.5) * 2.6
            if t > 0.4:
                a.put(32 + x, y, FLAME[max(1, min(5, int(round(t))))])
    rnd = random.Random(320 + f)
    for _ in range(9):
        x, y = 32 + rnd.randint(-22, 22), top + rnd.randint(-8, 60)
        for i in range(3):
            for j in range(3):
                a.put(x + i, y + j, FLAME[4 if i + j < 2 else 2])
    for k in range(15):  # tábuas levantadas em volta
        ang = k / 15 * math.tau
        x, y = 32 + 20 * math.cos(ang), 117 + 7 * math.sin(ang)
        for t in range(9):
            a.put(round(x + math.cos(ang) * t * 0.5), round(y - t), CHAR[4 if t > 6 else 2])
            a.put(round(x + math.cos(ang) * t * 0.5) + 1, round(y - t), CHAR[1])
    a.outline(FLAME[0])
    return a


def spike_cell(f):
    """Lança de gelo de três cristais que sai do chão."""
    a = Art(CELL, CELL * 2)
    grow = (0.45, 1.0, 1.0)[f]
    for cx, h, w, lean in ((-12, 34, 8, -7), (13, 30, 8, 8), (0, 62, 12, 1)):
        h = int(h * grow)
        for j in range(h):
            u = j / h
            half = w * (1 - u) ** 0.75
            for i in range(-int(half), int(half) + 1):
                v = 3.6 - (i / (half + 0.5)) * 1.5 + (1.4 if abs(i + half * 0.25) < 1 else 0) - (0.9 if (i * 2 + j) % 17 < 2 else 0)
                a.put(round(32 + cx + lean * u + i), 119 - j, FROST[max(1, min(5, int(round(v))))])
    if f == 2:
        for k in range(7):
            x = 32 + (k - 3) * 7
            for q in range(3):
                a.put(x + q, 60 + (k * 13) % 40, FROST[5 if q == 0 else 3])
    a.outline(FROST[0])
    return a


def gust_cell(f):
    """Redemoinho de vento e gotas."""
    a = Art(CELL, CELL * 2)
    for j in range(76):
        y = 118 - j
        w = 7 + j * 0.27 + 2 * math.sin(j * 0.4 + f * 1.57)
        off = 3 * math.sin(j * 0.13 + f * 1.57)
        for i in range(-int(w), int(w) + 1):
            band = (j + int(i * 0.35) + f * 3) % 12
            if band < 5:
                t = 3.4 - i / w * 1.4 + (1.2 if band == 0 else 0)
                a.put(round(32 + off + i), y, FROST[max(1, min(5, int(round(t))))])
            elif band < 7 and bayer(i, j) < 0.5:
                a.put(round(32 + off + i), y, FROST[1])
    a.outline(FROST[0])
    return a


def orb_cell(f):
    a = Art(CELL, CELL * 2)
    ball(a, 20, 84, 24, 24, VOLT, 330, 5.6, 0.4)
    rnd = random.Random(331 + f)
    for _ in range(5):
        ang = rnd.random() * math.tau
        x, y = 32 + 11 * math.cos(ang), 96 + 11 * math.sin(ang)
        for t in range(9):
            for q in range(2):
                a.put(round(x) + q, round(y), VOLT[5 if t < 4 else 3])
            x += math.cos(ang) * 1.3 + rnd.choice((-1, 0, 1)); y += math.sin(ang) * 1.3 + rnd.choice((-1, 0, 1))
    a.outline(VOLT[0])
    a.shadow(33, 118, 12, 3, 112)
    return a


def crest_cell(f):
    """Pedaço de crista de onda (32 de passo), vista de frente: parede azul com a espuma que se dobra."""
    a = Art(CELL, CELL * 2)
    for x in range(64):
        u = (x + f * 8) / 32 * math.tau
        top = 72 + 4 * math.sin(u) + 2 * math.sin(u * 2 + 1)
        for y in range(int(top), 120):
            v = (y - top) / (120 - top)
            t = 3.4 - v * 2.4 + 0.9 * (math.sin(x / 32 * math.tau * 2 + y * 0.22 + f) > 0.55)
            if v < 0.14:
                t = 5
            elif v < 0.30:
                t = 4.4 if (x + y + f * 5) % 7 < 4 else 2.4
            elif v > 0.92:
                t = 4.6 if bayer(x, y) < 0.6 else 1
            a.put(x, y, FROST[max(1, min(5, int(round(t))))])
        a.put(x, int(top) - 1, FROST[0])
    return a


def flame_cell(f):
    a = Art(CELL, CELL * 2)
    for cx, h, w in ((-9, 26 + (f * 7) % 9, 7), (9, 24 + (f * 5) % 11, 7), (0, 40 - (f * 6) % 12, 10)):
        for j in range(h):
            u = j / h
            half = w * math.sin(math.pi * min(1, 0.25 + (1 - u) * 0.75)) * (1 - u * 0.5)
            off = 3 * math.sin(u * 4 + f * 2)
            for i in range(-int(half), int(half) + 1):
                t = 4.9 - u * 2.4 - abs(i) / (half + 1) * 2.0
                a.put(round(32 + cx + off + i), 118 - j, FLAME[max(1, min(5, int(round(t))))])
    a.outline(FLAME[0])
    return a


def spark_cell(f):
    """Faísca em pé do anel do Raikou."""
    a = Art(CELL, CELL * 2)
    for cx, h, w in ((-8, 16, 1), (0, 32, 2), (8, 18, 1)):
        sg = 1 if (f + cx // 8) % 2 else -1
        pts = [(cx, 0), (cx + sg * 5, h * 0.32), (cx - sg * 4, h * 0.5), (cx + sg * 3, h)]
        for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
            for k in range(41):
                x, y = x0 + (x1 - x0) * k / 40, y0 + (y1 - y0) * k / 40
                q = max(0, round(w * (1 - y / h * 0.6)))
                for d in range(-q - 1, q + 2):
                    a.put(round(32 + x) + d, round(118 - y), VOLT[5 if abs(d) < q else 3 if abs(d) == q else 2])
    a.outline(VOLT[0])
    return a


def warn_cell(kind, f):
    """Aviso no chão (raio de 48 px de mundo = 24 de arte), com o desenho do que vem: ziguezague, fenda, estrela de gelo.
    f 0: acabou de aparecer; 1: enchendo; 2: vai bater (o miolo fecha)."""
    a = Art(CELL, CELL * 2)
    ramp = (VOLT, FLAME, FROST)[kind]
    for y in range(-26, 27):
        for x in range(-26, 27):
            r = math.hypot(x, y)
            ang = math.degrees(math.atan2(y, x)) % 360
            c = None
            if kind == 0:
                edge = 22.5 + 1.6 * (1 if int(ang / 15) % 2 else -1)
                if abs(r - edge) < 1.5:
                    c = ramp[3]
                elif abs(r - edge) < 2.6:
                    c = ramp[0]
                z = abs(x + y * 0.4 - (4 if -1 < y < 3 else (-3 if y > 0 else 3))) < 2.6 and abs(y) < 14
                if z:
                    c = ramp[4 if f else 2]
            elif kind == 1:
                k = noise(math.cos(math.radians(ang)) * 3 + 8, math.sin(math.radians(ang)) * 3 + 8, 361)
                edge = 21 + k * 4
                if abs(r - edge) < 1.4:
                    c = ramp[3]
                elif abs(r - edge) < 2.6:
                    c = ramp[0]
                n = min((ang + 8 * math.sin(r / 4)) % 60, 60 - (ang + 8 * math.sin(r / 4)) % 60) * math.pi / 180 * r
                if r < edge - 2 and n < (1.0 + f * 0.9) * (1 - r / 30):
                    c = ramp[4 if n < 0.8 and f else 3 if f else 2]
                elif r < 3 + f * 3:
                    c = ramp[4 if f else 2]
            else:
                n = min(ang % 60, 60 - ang % 60) * math.pi / 180 * r
                if n < 1.2 and r < 24:
                    c = ramp[4 if f else 3]
                elif any(abs(r - q) < 5 and abs(n - (r - q + 4) * 0.9) < 1.1 for q in (11, 19)):
                    c = ramp[4 if f else 3]
                elif n < 2.4 and r < 25:
                    c = ramp[0]
                if abs(max(abs(x), abs(x) * 0.5 + abs(y) * 0.866) - 22) < 1:
                    c = ramp[3]
            if c is None and f and r < (13 if f == 1 else 21) and (x + y) % 4 == 0:
                c = ramp[2]
            if c:
                a.put(32 + x, 92 + y, c)
    return a


def paint_moves():
    rows = [[bolt_cell(f) for f in range(3)], [pillar_cell(f) for f in range(4)], [spike_cell(f) for f in range(3)], [gust_cell(f) for f in range(4)],
            [orb_cell(f) for f in range(2)], [crest_cell(f) for f in range(4)], [flame_cell(f) for f in range(3)], [spark_cell(f) for f in range(3)],
            [warn_cell(0, f) for f in range(3)], [warn_cell(1, f) for f in range(3)], [warn_cell(2, f) for f in range(3)]]
    out = Image.new("RGBA", (CELL * 4, CELL * 2 * len(rows)), (0, 0, 0, 0))
    for r, row in enumerate(rows):
        for n, a in enumerate(row):
            out.paste(a.im, (n * CELL, r * CELL * 2))
    out.save(f"{ARENA}/moves.png")


def paint_arena():
    """Encaixe de pedra das vigas da arena: 2 × 2 tiles (32 × 32 de arte de área sólida). Célula 48 × 56, pé em (24, 48)."""
    a = Art(48, 56)
    m = mask((32, 40), lambda pen, k: pen.polygon([(3 * k, 0), (29 * k, 0), (32 * k, 3 * k), (32 * k, 37 * k), (29 * k, 40 * k), (3 * k, 40 * k), (0, 37 * k), (0, 3 * k)], fill=255))
    fill(a, m, 8, 8, lambda i, j: (4.4 - i * 0.03 - (j < 1) * -0.8) if j < 31 else 2.4 - i * 0.02, STONE, 401)
    for i in range(32):
        a.put(8 + i, 39, STONE[1])
    for j in range(10, 34):  # boca do encaixe
        for i in range(13, 35):
            if (i - 24) ** 2 / 110 + (j - 22) ** 2 / 100 < 1:
                a.put(i, j, STONE[1] if j < 15 else INK)
    for x, y in ((11, 12), (35, 12), (11, 34), (35, 34)):
        ball(a, x, y, 4, 4, RUST, 402, 5)
    a.outline(INK)
    ash(a, 5, 43, 48, 21, 4)
    a.shadow(27, 48, 20, 6, 112)
    a.im.save(f"{ARENA}/socket.png")


if __name__ == "__main__":
    os.makedirs(ARENA, exist_ok=True)
    jobs = {"pieces": paint_pieces, "beams": paint_beams, "arena": paint_arena, "moves": paint_moves}
    for name in sys.argv[1:] or jobs:
        jobs[name]()
        print("ok", name)
