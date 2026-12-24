#!/usr/bin/env python3
"""Ilhas Redemoinho (plano docs/plans/2026-12-24-johto.md, J14): os golpes do Lugia (assets/arena/whirl/moves.png), o vulto dele
debaixo d'água (shade.png) e as medusas que passam no mapa (assets/maps/whirl_jelly.png). Cada desenho sai já virado em 16 rumos:
nada é girado no jogo. Em px de arte, luz de cima-esquerda. Uso: python3 tools/paint_whirl_arena.py; depois godot --headless --import
"""
import math
import os
import sys
from PIL import Image
from paint_alph import MAPS, ROOT, bayer, h2, noise, rgb

ARENA = ROOT + "/assets/arena/whirl"
C = 64
SILVER = [rgb(c) for c in ("2a3358", "56689a", "8fa6cf", "c3d4ec", "eaf3fb", "ffffff")]
WATER = [rgb(c) for c in ("0b1d3a", "16406a", "2473a0", "46a8c8", "93dbe4", "e6fbfb")]
NAVY = [rgb(c) for c in ("10183a", "22306b", "3a509c", "6480c8", "9fb8ea", "dbe7fb")]
GOLD = [rgb(c) for c in ("4a2a10", "8c5a1c", "d49a34", "ffd76a", "fff0b0", "ffffff")]
INK = rgb("0a0a1c")


def cell(w, h, f):
    """`f(x, y)` devolve (rampa, tom) ou None, com x e y a partir do meio; contorno escuro por fora."""
    im = Image.new("RGBA", (w, h))
    px = im.load()
    for y in range(h):
        for x in range(w):
            v = f(x - w / 2 + 0.5, y - h / 2 + 0.5)
            if v:
                ramp, t = v
                px[x, y] = ramp[max(0, min(5, int(round(t + (bayer(x, y) - 0.5) * 0.6))))] + (255,)
    edge = [(x, y) for y in range(h) for x in range(w) if not px[x, y][3] and any(
        0 <= x + a < w and 0 <= y + b < h and px[x + a, y + b][3] == 255 and px[x + a, y + b][:3] != INK for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)))]
    for x, y in edge:
        px[x, y] = INK + (255,)
    return im


def turned(f, a):
    c, s = math.cos(a), math.sin(a)
    return lambda x, y: f(x * c + y * s, -x * s + y * c)


def aero(u, v):
    """Lâmina de ar do Aeroblasto: três crescentes encaixados, com o miolo de prata."""
    for k, (off, r, th) in enumerate(((8, 23, 6.5), (-5, 18, 5), (-15, 12, 4))):
        d = math.hypot(u - off + r * 0.72, v)
        if abs(v) < r * 0.98 and u > off - r * 0.72 and r - th * (1 - (abs(v) / r) ** 1.6) - 0.6 < d < r:
            return (SILVER, 5.3 - k * 0.7 - (r - d) * 0.33 - (v > 0) * 0.6)
    if abs(v) < 3.2 - abs(u) * 0.06 and -20 < u < 12:
        return (NAVY, 4.6 - abs(v))
    return None


def feather(u, v):
    """Pena de prata: cálamo, barbas com cortes e a ponta azul do Lugia."""
    if not -27 < u < 27:
        return None
    k = (u + 27) / 54
    w = 9.5 * math.sin(math.pi * min(1, 0.10 + k * 0.93)) ** 0.75 * (1.0 if k > 0.22 else 0.35)
    v2 = v - 4 * (k - 0.5) ** 2 * 3 + 1.2
    if abs(v2) > w and not (abs(v2) < 1.3 and k < 0.3):
        return None
    if abs(v2) > w * 0.45 and (u * 0.9 + abs(v2) * 1.3) % 13 < 1.6 and k > 0.25:
        return None
    if abs(v2) < 1.1:
        return (GOLD if k < 0.24 else SILVER, 3.4 if k < 0.24 else 1.0)
    ramp = NAVY if k > 0.72 + abs(v2) * 0.01 else SILVER
    return (ramp, 4.8 - (v2 > 0) * 1.7 - ((u * 0.9 + abs(v2) * 1.3) % 4 < 1) * 0.7)


def impact(f):
    def go(x, y):
        r = math.hypot(x, y * 1.25)
        a = math.atan2(y, x)
        size = 12 + f * 6
        spike = size * (0.72 + 0.34 * math.cos(a * 7 + f) + 0.14 * math.cos(a * 13))
        if r < spike and r > (f - 1) * 7:
            return (SILVER if r < spike * 0.62 else WATER, 5.2 - r / spike * 1.8)
        return None
    return go


def crest(f):
    """Crista de onda de frente: parede que se dobra, com veios e espuma no alto."""
    def go(x, y):
        top = -17 + 2.4 * math.sin((x + f * 8) * 0.39) + 1.4 * math.sin((x - f * 4) * 0.785)
        if y < top or y > 26 + 1.5 * math.sin((x + f * 8) * 0.39 + 1):
            return None
        k = (y - top) / 43
        if y < top + 7 + 4 * noise((x % 32) / 3 + f * 7, 1, 3):
            return (WATER, 5.2 - (y - top) * 0.12)
        vein = math.sin((x + f * 8) * 0.785 + k * 5) > 0.75
        return (WATER, 3.6 - k * 3.0 + vein * 1.0 + (0.9 if k > 0.9 else 0))
    return go


def spout(f):
    """Tromba d'água: funil torcido com faixas em espiral (64 × 128)."""
    def go(x, y):
        k = (y + 62) / 122  # 0 no alto
        if not 0 <= k <= 1 or k < 0.13 and noise(x / 4 + f * 9, y / 3, 11) > k / 0.13 + 0.25:
            return None
        mid = 5 * math.sin(k * 5 + f * 1.571)
        half = 27 * (1 - k) ** 1.5 + 6 + (10 * max(0, k - 0.88) / 0.12)
        u = (x - mid) / half
        if abs(u) > 1:
            return None
        band = (k * 9 + u * 0.55 - f / 4) % 1
        t = 3.8 - (u + 0.25) * 1.9
        if band < 0.20:
            return (SILVER, 5.2 - (u + 0.2) * 1.0)
        if band < 0.30:
            return (WATER, 1.0)
        return (WATER, t)
    return go


def column(f):
    """Coroa de água do bote que sai do mergulho: abre para cima em línguas, com gotas soltas (64 × 128)."""
    def go(x, y):
        k = (62 - y) / 122  # 0 no chão
        tall = (0.30, 0.62, 0.80, 0.66)[f]
        if k < 0:
            return None
        half = 10 + 20 * min(1, k / tall) ** 1.5 + (13 if k < 0.05 else 0)
        tongue = tall * (0.62 + 0.38 * abs(math.sin(x * 0.29 + f * 0.9)))
        if abs(x) < half and k < tongue and not (f == 3 and noise(x / 4, y / 7, 7) > 0.52):
            hollow = k > tall * 0.42 and abs(x) < half * 0.42 * (k / tall)
            s = noise(x / 2.6, y / 15 + f * 2, 9)
            if hollow:
                return (WATER, 1.2)
            return (SILVER if s > 0.6 or k > tongue - 0.05 else WATER, 4.9 if s > 0.6 else 3.9 - (x / half + 0.2) * 1.7)
        for q in range(9):
            dx, dy = (h2(q, 1, 5) - 0.5) * 58, tall + 0.02 + h2(q, 2, 5) * 0.16
            if f and math.hypot(x - dx, (k - dy) * 122) < 2.6:
                return (SILVER, 4.6)
        return None
    return go


def note(k):
    """Onda de canto: a voz em concha (duas curvas e um sino pequeno)."""
    def go(x, y):
        if k == 0:
            head = (x + 7) ** 2 / 45 + (y - 11) ** 2 / 26 < 1
            stem = 0 < x < 3.4 and -16 < y < 11
            flag = 0 < x < 14 and -16 + x * 0.6 < y < -9 + x * 0.9
        elif k == 1:
            head = (x + 11) ** 2 / 32 + (y - 11) ** 2 / 20 < 1 or (x - 9) ** 2 / 32 + (y - 8) ** 2 / 20 < 1
            stem = -6.5 < x < -3.4 and -14 < y < 11 or 13 < x < 16 and -17 < y < 8
            flag = -6.5 < x < 16 and -15 - x * 0.14 < y < -8 - x * 0.14
        else:
            r = math.hypot(x, y)
            head = r < 5
            stem = 9 < r < 12.5 and abs(math.atan2(y, x)) < 1.0
            flag = 16 < r < 20 and abs(math.atan2(y, x)) < 0.8
        if head or stem or flag:
            return (NAVY if k == 2 else SILVER, 5.2 - (x + y) * 0.03 - (0 if head else 0.4))
        return None
    return go


def feather_key(k):
    """As penas das aves de Kanto, grandes: raio, geada, chama."""
    ramp = ([rgb(c) for c in ("4a3410", "8f6a12", "d8a81e", "ffe45e", "fff6b4", "ffffff")], [rgb(c) for c in ("143a5c", "2a74a4", "5cb8de", "a9ecff", "e2fbff", "ffffff")],
            [rgb(c) for c in ("5a1412", "a82c18", "e8602a", "ff9a4d", "ffd98a", "fff6d8")])[k]
    base = turned(feather, -1.05)

    def go(x, y):
        v = base(x * 1.15, y * 1.15)
        return (ramp, v[1]) if v else None
    return go


def shade_of(u, v, flap):
    """Lugia visto de cima, só o vulto: pescoço, asas em mão, dorso com placas e cauda. `u` para a frente."""
    body = (u / 19) ** 2 + (v / 9.5) ** 2 < 1
    neck = 10 < u < 32 and abs(v - 2 * math.sin(u * 0.2)) < 4.6 - (u - 10) * 0.07
    head = (u - 34) ** 2 / 40 + v * v / 17 < 1 or 36 < u < 44 and abs(v) < 2.6 - (u - 36) * 0.3
    tail = -42 < u < -12 and abs(v - 2.5 * math.sin(u * 0.17)) < 4.4 + u * 0.075 or -46 < u < -37 and abs(abs(v) - 4) < 3
    s = abs(v)
    lead = 9 - (s - 8) * (0.42 - flap * 0.52)
    wing = 7 < s < 41 and lead - 17 + (s - 8) * 0.10 + 3 * math.sin(s * 0.62) < u < lead
    if head or body or neck or tail or wing:
        if (body or tail) and s < 2.2 and u < 14 and int(u + 60) % 7 < 4:
            return 4
        if head and 33 < u < 36 and 1.6 < s < 3.6:
            return 5
        return 2 if wing and int(s) % 8 < 2 else (1 if body or neck or head else 0)
    return None


def paint_moves():
    out = Image.new("RGBA", (C * 8, C * 8))
    for k in range(16):
        a = math.tau * k / 16
        out.paste(cell(C, C, turned(aero, a)), (k % 8 * C, k // 8 * C))
        out.paste(cell(C, C, turned(feather, a)), (k % 8 * C, (2 + k // 8) * C))
    for f in range(4):
        out.paste(cell(C, C, impact(f)), (f * C, 4 * C))
        out.paste(cell(C, C, crest(f)), (f * C, 5 * C))
        out.paste(cell(C, C * 2, spout(f)), (f * C, 6 * C))
        out.paste(cell(C, C * 2, column(f)), ((4 + f) * C, 6 * C))
    for k in range(3):
        out.paste(cell(C, C, note(k)), ((4 + k) * C, 4 * C))
        out.paste(cell(C, C, feather_key(k)), ((4 + k) * C, 5 * C))
    out.save(DIR + "/moves.png")


def paint_shade():
    """16 rumos × 2 batidas, células de 96 × 96."""
    n = 96
    tones = [(12, 18, 46), (20, 32, 74), (34, 54, 108), (0, 0, 0), (96, 132, 196), (190, 240, 250)]
    out = Image.new("RGBA", (n * 8, n * 4))
    for flap in (0, 1):
        for k in range(16):
            f = turned(lambda u, v: shade_of(u, v, flap), math.tau * k / 16)
            im = Image.new("RGBA", (n, n))
            for y in range(n):
                for x in range(n):
                    t = f(x - 47.5, (y - 47.5) * 1.18)
                    if t is not None:
                        im.putpixel((x, y), tones[t] + (225 if bayer(x, y) < 0.9 else 150,))
            src = im.copy()
            for y in range(1, n - 1):
                for x in range(1, n - 1):
                    if not src.getpixel((x, y))[3] and any(src.getpixel((x + a, y + b))[3] for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                        im.putpixel((x, y), (126, 196, 216, 255))
            out.paste(im, (k % 8 * n, (flap * 2 + k // 8) * n))
    out.save(DIR + "/shade.png")


def paint_jelly():
    ramp = [rgb(c) for c in ("2a6a80", "3fa8a8", "72e0c8", "c8fff0", "ff9fd4", "ffffff")]
    out = Image.new("RGBA", (60, 28))
    for f in range(3):
        r, h = (9, 9), (0, 0)
        w = (9.0, 7.6, 8.4)[f]
        tall = (8.0, 10.0, 9.0)[f]
        for y in range(28):
            for x in range(20):
                dx, dy = x - 9.5, y - 11
                if dy <= 0 and (dx / w) ** 2 + (dy / tall) ** 2 < 1:
                    t = 3 if dx < -1 and dy < -4 else (1 if abs(dx) > w - 2.4 or dy > -2 else 2)
                    if -5 < dy < -2 and abs(abs(dx) - 3) < 1.2:
                        t = 4
                    out.putpixel((f * 20 + x, y), ramp[t] + (255,))
                elif dy > 0 and int(x - 1) % 3 == 0 and abs(dx) < w and y < 17 + (x * 7 + f * 3) % 10:
                    sx = x + round(math.sin(y * 0.7 + x + f * 2) * 0.8)
                    if 0 <= sx < 20:
                        out.putpixel((f * 20 + sx, y), ramp[2 if y < 18 else 1] + (230 if y < 20 else 150,))
    out.save(MDIR + "/whirl_jelly.png")


if __name__ == "__main__":
    DIR = MDIR = sys.argv[1] if len(sys.argv) > 1 else ""
    if not DIR:
        DIR, MDIR = ARENA, MAPS
        os.makedirs(DIR, exist_ok=True)
    paint_moves()
    paint_shade()
    paint_jelly()
