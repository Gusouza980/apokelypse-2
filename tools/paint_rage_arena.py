#!/usr/bin/env python3
"""Arte da luta do Lago da Fúria (plano docs/plans/2026-12-24-johto.md, J10): os abrigos da arena (cover.png) e os golpes do Gyarados
vermelho (moves.png, em células de 64 × 64; as linhas são as constantes de scripts/rage_moves.gd). Em px de arte (1 px = 2 px de
mundo), luz de cima-esquerda. Só PIL.
Uso: python3 tools/paint_rage_arena.py [cover|moves]...; depois godot --headless --import
"""
import math
import os
import sys
from PIL import Image, ImageDraw
from paint_alph import Art, bayer, h2, noise, rgb
from paint_azalea import ball, box, cyl, line, shadow
from paint_rage import GRASS, INK, PALE, RED, SAND, STONE, WOOD, crate, silt

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "arena", "rage")
C = 64
WATER = [rgb(c) for c in ("0f2b3a", "1d4f63", "34788a", "5fa9b0", "a5d9d4", "f1fbf6")]
HYPER = [rgb(c) for c in ("3a0d18", "8c1f24", "d8442f", "f58a4a", "ffd27a", "fff4d2")]
DRAGON = [rgb(c) for c in ("1c1240", "3a2580", "6147bd", "8f78ea", "c3b4ff", "f3efff")]
GUM = [rgb(c) for c in ("22060d", "4d0f1a", "86202a", "b93a3a", "de6a58")]
TOOTH = [rgb(c) for c in ("8f8f80", "cfcdb6", "fbf7e4")]


def cover():
    w, h, fx, fy = 56, 72, 28, 64
    sheet = Image.new("RGBA", (w * 4, h))
    for k in range(4):
        a = Art(96, 80)  # as ferramentas do mapa pintam nesta tela; o recorte vem no fim
        x, y = 48, 58
        if k == 0:  # pedra partida, com o risco da cheia
            ball(a, x - 18, y - 33, 25, 35, STONE, 3, 5.0)
            ball(a, x - 5, y - 41, 21, 42, STONE, 5, 5.2)
            ball(a, x - 12, y - 16, 23, 18, STONE, 7, 4.8)
            for i in range(96):
                for q in range(2):
                    if a.solid(i, y - 13 + q) and noise(i / 4, 1, 9) > 0.3:
                        a.put(i, y - 13 + q, GRASS[1 + q])
        elif k == 1:  # três tocos de pinheiro afogado, amarrados pela raiz
            for dx, top, ww, s in ((-14, 34, 11, 1), (4, 44, 12, 2), (-5, 26, 13, 3)):
                cyl(a, x + dx, y - top, ww, top - 1, PALE, s, 4.6)
                for i in range(ww):  # o alto lascado
                    cut = int(6 * h2(i // 2, s, 4))
                    for q in range(cut):
                        a.px[x + dx + i, y - top + q] = (0, 0, 0, 0)
                for q in range(4, top - 4, 7):
                    line(a, x + dx + 2, y - q, x + dx + ww - 4, y - q - 1, PALE[1])
            line(a, x + 14, y - 30, x + 22, y - 36, PALE[3], w=2)
            line(a, x - 14, y - 22, x - 21, y - 27, PALE[2], w=2)
        elif k == 2:  # caixas da Rocket
            crate(a, x - 18, y - 21, 20, 21, 81)
            crate(a, x + 1, y - 18, 17, 18, 83, False)
            crate(a, x - 11, y - 37, 19, 18, 87)
        else:  # proa de barco espetada na areia
            for j in range(44):
                half = 3 + (j / 44) ** 0.6 * 14
                for i in range(-int(half), int(half) + 1):
                    u = i / half
                    row = j % 7
                    t = 3.9 - u * 1.9 - (row == 6) * 1.7 + (row == 0) * 0.7 + (bayer(i, j) - 0.5) * 0.7
                    ramp = RED if 9 < j < 16 else WOOD
                    if noise((i + 20) / 5, j / 4, 12) > 0.86:
                        t = 0
                    a.put(x + i + int((44 - j) * 0.16), y - 44 + j, ramp[max(0, min(5, int(round(t))))])
            line(a, x + 7, y - 44, x + 1, y - 2, WOOD[5], w=2)
        silt(a, x - 21, x + 22, y - 1, 90 + k, 6)
        a.outline(INK)
        shadow(a, x + 5, y - 1, 26, 8)
        sheet.alpha_composite(a.im.crop((x - fx, y - fy, x - fx + w, y - fy + h)) if y >= fy else
                              pad(a.im, x - fx, y - fy, w, h), (k * w, 0))
    sheet.save(os.path.join(OUT, "cover.png"), optimize=True)


def pad(im, x, y, w, h):
    out = Image.new("RGBA", (w, h))
    out.paste(im, (-x, -y))
    return out


def cell():
    return Art(C, C)


def poly(a, pts, c):
    ImageDraw.Draw(a.im).polygon([(round(x), round(y)) for x, y in pts], fill=c + (255,))


def turn(pts, ang, cx=32, cy=32):
    c, s = math.cos(ang), math.sin(ang)
    return [(cx + x * c - y * s, cy + x * s + y * c) for x, y in pts]


def gob(ramp, r, f, seed):
    """Bolha do jato: disco com fios que giram; em corrente, vira o corpo do jato."""
    a = cell()
    for y in range(C):
        for x in range(C):
            dx, dy = x - 31.5, y - 31.5
            d = math.hypot(dx, dy)
            rr = r + 1.6 * math.sin(math.atan2(dy, dx) * 5 + f * 1.57 + seed)
            if d < rr:
                sw = math.sin(math.atan2(dy, dx) * 3 + d * 0.55 - f * 1.57)
                v = 4.9 - (d / r) ** 2 * 3.4 + sw * 0.9 - (dx + dy) / r * 0.35 + (bayer(x, y) - 0.5) * 0.7
                a.put(x, y, ramp[max(0, min(5, int(round(v))))])
    a.outline(INK)
    return a.im


def burst(ramp, f, seed):
    """Batida do jato: coroa de pontas e gotas que abre em três quadros."""
    a = cell()
    r = (13, 20, 25)[f]
    pts = []
    for k in range(18):
        ang = math.tau * k / 18 + f * 0.2
        q = r * (1.0 if k % 2 else 0.5) * (0.8 + 0.4 * h2(k, seed, f))
        pts.append((q * math.cos(ang), q * math.sin(ang) * 0.85))
    poly(a, turn(pts, 0), ramp[2])
    poly(a, turn([(x * 0.72, y * 0.72) for x, y in pts], 0), ramp[4])
    if f < 2:
        poly(a, turn([(x * 0.42, y * 0.42) for x, y in pts], 0), ramp[5])
    else:
        for k in range(18):
            ang = math.tau * k / 18
            x, y = int(32 + 27 * math.cos(ang)), int(32 + 23 * math.sin(ang))
            box(a, x, y, 2, 2, 4.0, ramp)
    a.outline(INK)
    return a.im


def jaw(lower):
    """Metade da boca: gengiva em arco e presas. A de cima desce, a de baixo sobe do chão."""
    a = cell()
    s = -1 if lower else 1
    for x in range(4, 60):
        u = (x - 31.5) / 28
        arc = math.sqrt(max(0, 1 - u * u))
        top, low = 32 - s * int(23 * arc), 32 - s * int(9 * arc + 1)
        for y in range(min(top, low), max(top, low) + 1):
            depth = abs(y - top) / max(1, abs(low - top))
            v = 3.6 - depth * 2.6 - u * 1.1 + (bayer(x, y) - 0.5) * 0.8 + (0.9 if (x + y * s) % 9 == 0 else 0)
            a.put(x, y, GUM[max(0, min(4, int(round(v))))])
    n = 6
    for k in range(n):
        cx = 31.5 + (k - (n - 1) / 2) * 9.4
        u = (cx - 31.5) / 28
        base = 32 - s * int(10 * math.sqrt(max(0, 1 - u * u)) + 1)
        tall = (15 if k in (1, 4) else 9)
        for q in range(tall):
            half = 3.6 * (1 - q / tall) ** 0.8
            for i in range(-int(half), int(half) + 1):
                a.put(int(cx) + i, base + s * q, TOOTH[2 if i <= 0 else 1] if abs(i) < half - 0.4 or q > tall - 3 else TOOTH[0])
    a.outline(INK)
    return a.im


def crest(f):
    """Onda em pé, com a crista enrolada para a frente e espuma que escorre."""
    a = cell()
    tall = (24, 27, 29, 26)[f]
    for x in range(12, 52):
        u = (x - 32) / 20
        top = 56 - tall * (1 - abs(u) ** 2.4) - 2 * math.sin(x * 0.7 + f * 1.57)
        for y in range(int(top), 57):
            d = (y - top) / max(1, 56 - top)
            v = 4.4 - d * 3.4 + 1.0 * math.sin((x + d * 11) * 0.9 + f * 1.2) + (bayer(x, y) - 0.5) * 0.6
            if d < 0.16:
                v = 5
            a.put(x, y, WATER[max(0, min(5, int(round(v))))])
    for k in range(6):  # rolos de espuma que tombam na crista
        x = 15 + k * 7
        y = 56 - tall * (1 - min(1, abs((x - 32) / 20)) ** 2.4)
        r = 4 + (k + f) % 2
        ball(a, x - r, int(y) - r, r * 2, r * 2, WATER[1:] + WATER[-1:], k, 5.4)
        for q in range(3):  # gola escura embaixo do rolo: a crista enrola
            a.put(x - 1 + q, int(y) + r, WATER[1])
    for k in range(5):  # gotas soltas
        a.put(16 + (k * 9 + f * 3) % 34, 56 - tall - 5 - (k * 3 + f) % 4, WATER[4])
    a.outline(INK)
    return a.im


def whirl(f):
    """Redemoinho visto de cima, um pouco achatado: três braços de espuma descendo para o olho."""
    a = Art(C * 2, C + 32)
    for y in range(a.h):
        for x in range(a.w):
            dx, dy = x - 63.5, (y - 47.5) * 1.35
            d = math.hypot(dx, dy)
            if d > 42 + 2.4 * math.sin(math.atan2(dy, dx) * 6 + f * 1.57):
                continue
            arm = math.sin(math.atan2(dy, dx) * 3 - 9.0 * math.log(max(d, 3) / 42) - f * 1.571)
            v = 0.4 + d / 42 * 2.6 + (bayer(x, y) - 0.5) * 0.7
            if arm > 0.62:
                v = 3.6 + (arm - 0.62) * 5
            if d < 8:
                v = 0 if d < 6 else 5
            a.put(x, y, WATER[max(0, min(5, int(round(v))))] if d >= 6 else INK)
    a.outline(INK)
    return a.im


def dragon(ang):
    """Cabeça do dragão de fogo, em 16 rumos: focinho, boca aberta, chifres, olho e crina de chama."""
    a = cell()
    flip = -1 if math.cos(ang) < -0.01 else 1  # virado para a esquerda, segue de cabeça para cima
    p = lambda pts, c: poly(a, turn([(x, y * flip) for x, y in pts], ang), c)
    p([(-6, -13), (-25, -19), (-14, -8), (-29, -3), (-15, 2), (-26, 13), (-4, 12)], DRAGON[2])
    p([(-6, -9), (-19, -13), (-11, -5), (-22, -2), (-10, 3), (-17, 9), (-3, 8)], DRAGON[4])
    p([(-10, -9), (2, -13), (14, -9), (26, -5), (25, 0), (8, 1), (-8, 3)], DRAGON[3])  # crânio e focinho
    p([(-8, -7), (3, -11), (14, -7), (23, -5), (10, -4), (-6, -2)], DRAGON[4])
    p([(-8, 3), (6, 4), (21, 9), (19, 13), (4, 12), (-9, 9)], DRAGON[3])  # queixo
    p([(4, 1), (25, 0), (20, 9), (6, 4)], DRAGON[0])  # boca
    for x, y, s in ((23, 0, 1), (17, 0, 1), (11, 1, 1), (18, 9, -1), (12, 7, -1)):
        p([(x - 2, y), (x + 2, y), (x, y + 5 * s)], DRAGON[5])
    p([(-2, -11), (-13, -24), (4, -13)], DRAGON[5])  # chifres
    p([(4, -12), (-3, -22), (9, -11)], DRAGON[4])
    p([(4, -8), (11, -6), (5, -4)], INK)
    p([(6, -7), (9, -6), (6, -5)], HYPER[4])
    a.outline(INK)
    return a.im


def coil(f, r):
    """Gomo do corpo: chama roxa com escamas claras."""
    a = cell()
    pts = []
    for k in range(20):
        ang = math.tau * k / 20
        q = r * (1.18 if k % 4 == f else (0.92 if k % 2 else 1.04))
        pts.append((q * math.cos(ang), q * math.sin(ang)))
    poly(a, turn(pts, 0), DRAGON[1])
    poly(a, turn([(x * 0.76 - 0.8, y * 0.76 - 0.8) for x, y in pts], 0), DRAGON[3])
    poly(a, turn([(x * 0.42 - 2, y * 0.42 - 2) for x, y in pts], 0), DRAGON[5])
    a.outline(INK)
    return a.im


def moves():
    sheet = Image.new("RGBA", (C * 8, C * 8))
    put = lambda im, x, y: sheet.alpha_composite(im, (x * C, y * C))
    for f in range(4):
        put(gob(WATER, 12, f, 1), f, 0)
        put(gob(HYPER, 15, f, 2), f, 1)
        put(crest(f), f, 3)
        put(coil(f, 11 if f < 3 else 7), 4 + f, 3)
    for f in range(3):
        put(burst(WATER, f, 5), 4 + f, 0)
        put(burst(HYPER, f, 6), 4 + f, 1)
    put(jaw(False), 0, 2)
    put(jaw(True), 1, 2)
    for k in range(16):
        put(dragon(math.tau * k / 16), k % 8, 4 + k // 8)
    for f in range(4):  # 128 × 96 cada
        sheet.alpha_composite(whirl(f).crop((0, 0, 128, 96)), (f * 128, 6 * C))
    sheet.save(os.path.join(OUT, "moves.png"), optimize=True)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for name in sys.argv[1:] or ["cover", "moves"]:
        globals()[name]()
