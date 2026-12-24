#!/usr/bin/env python3
"""Arte do Lago da Fúria (plano docs/plans/2026-12-24-johto.md, J10): as peças do mapa e o mastro das antenas da Equipe Rocket.
Os golpes e a arena são de tools/paint_rage_arena.py. Em px de arte (1 px = 2 px de mundo), luz de cima-esquerda. Usa as
ferramentas de paint_alph.py e paint_azalea.py. Só PIL.
Uso: python3 tools/paint_rage.py [pieces|mast|shade]...; depois godot --headless --import
"""
import math
import random
import sys
from PIL import Image
from paint_alph import Art, MAPS, bayer, h2, mask, noise, rgb
from paint_azalea import ball, box, cyl, fill, line, oval, shadow

W, H, FX, FY = 96, 80, 48, 58
WOOD = [rgb(c) for c in ("1a1415", "332724", "54433a", "7a6352", "a08871", "c8b497")]
PALE = [rgb(c) for c in ("22262a", "42484a", "686f6c", "8f9690", "b6bbb0", "dadccd")]  # madeira morta, lavada
BLUE = [rgb(c) for c in ("10202c", "1d3c50", "2f5f77", "4d8699", "7fb0b8", "bfdcd8")]
TEAL = [rgb(c) for c in ("0f2624", "1c4540", "2f6a60", "4f9182", "82b8a4", "c2dfca")]
OCHRE = [rgb(c) for c in ("2a1c12", "543819", "86602a", "b78a40", "dcb765", "f3dfa0")]
ROOF = [rgb(c) for c in ("14191f", "262f38", "3c4852", "56656e", "7a8a8f", "a6b3b2")]
IRON = [rgb(c) for c in ("0e1218", "232a33", "3b4550", "5b6874", "8794a0", "bcc7cd")]
RED = [rgb(c) for c in ("2a0b10", "5c141c", "94222a", "cf3a35", "ee6a55", "ffb49a")]
STONE = [rgb(c) for c in ("161b20", "2b343a", "46525a", "68767c", "939f9f", "c4cbc4")]
SAND = [rgb(c) for c in ("564c41", "766854", "988768", "bba983")]
GRASS = [rgb(c) for c in ("1b2a26", "283c31", "385241", "4e6d4f", "718c63")]
PAPER = rgb("f0ece0")
INK = rgb("0a0d12")


def silt(a, x0, x1, y, seed, tall=4, ramp=SAND):
    """Areia e lama encostadas no pé: monte baixo por cima da peça, com tufo de alga."""
    n = x1 - x0
    for x in range(x0, x1):
        u = (x - x0) / n
        top = tall * math.sin(math.pi * u) ** 0.6 * (0.35 + 0.9 * noise(x / 6, seed, 5))
        low = 2.6 * math.sin(math.pi * u) ** 0.5 * (0.5 + noise(x / 5, seed, 6))
        for d in range(-int(top), int(low) + 1):
            t = 2.3 - (d + top) * 0.4 + (bayer(x, y + d) - 0.5)
            a.put(x, y + d, ramp[max(0, min(3, int(round(t))))])
        if noise(x / 4, seed, 8) > 0.68:
            for q in range(int(2 + 3 * h2(x, seed, 9))):
                a.put(x, y - int(top) - q, GRASS[1 + (q > 1) + (x % 2)])


def planks(a, x, y, w, h, ramp, seed, step=5, tone=3.4, up=False, holes=0.0):
    """Parede de tábuas: deitadas, ou em pé com `up`."""
    for j in range(h):
        for i in range(w):
            k, r = (i // step, i % step) if up else (j // step, j % step)
            key = h2(k, seed, 1)
            t = tone + (key - 0.5) * 1.6 + (noise((j if up else i) / 7, k * 3.1 + seed, 2) - 0.5) * 1.5 - i / w * 1.1
            t += 0.8 if r == 1 else (-2.2 if r == 0 else 0)
            if holes and noise(i / 5, j / 4, seed + 7) > 1 - holes:
                continue
            a.put(x + i, y + j, ramp[max(0, min(5, int(round(t + (bayer(x + i, y + j) - 0.5) * 0.6))))])


def slope(a, pts, ramp, seed, tone, course=5, tile=6):
    """Água de telhado: polígono coberto de telhas de madeira em fiadas."""
    m = mask((W, H), lambda pen, k: pen.polygon([(x * k, y * k) for x, y in pts], fill=255))
    y0, y1 = min(p[1] for p in pts), max(p[1] for p in pts)
    mp = m.load()
    for y in range(H):
        for x in range(W):
            if not mp[x, y]:
                continue
            r = int(y - y0) // course
            u = x + r * 3
            key = h2(u // tile, r, seed)
            t = tone + (key - 0.5) * 1.7 - (int(y - y0) % course == course - 1) * 1.9 + (int(y - y0) % course == 0) * 0.7 - (u % tile == 0) * 1.0
            a.put(x, y, ramp[max(0, min(5, int(round(t + (bayer(x, y) - 0.5) * 0.5))))])


def rmark(a, cx, cy, s=1, c=PAPER):
    """O R da Equipe Rocket."""
    rows = ("####.", "#...#", "#...#", "####.", "#.#..", "#..#.", "#...#")
    for y, row in enumerate(rows):
        for x, v in enumerate(row):
            if v == "#":
                for p in range(s):
                    for q in range(s):
                        a.put(cx - 5 * s // 2 + x * s + p, cy - 7 * s // 2 + y * s + q, c)


def antenna():
    """Base da antena: laje de concreto, treliça larga vermelha e branca e a prancheta do gerador."""
    a = Art(W, H)
    box(a, FX - 30, FY - 7, 60, 9, lambda i, j: (4.8 if j < 2 else 3.0) - i * 0.025, STONE, 1)
    for i in range(0, 60, 15):
        for j in range(5):
            a.put(FX - 30 + i, FY - 3 + j, STONE[1])
    legs = ((-23, -7), (23, 7))
    for y in range(47):
        u = y / 47
        band = RED if (y // 9) % 2 == 0 else [rgb(c) for c in ("3a3c40", "6c7074", "9ea3a4", "c8ccc8", "e6e8e0", "ffffff")]
        for s, (x0, x1) in enumerate(legs):
            x = x0 + (x1 - x0) * u
            for i in range(4):
                a.put(int(FX + x) - 2 + i, FY - 7 - y, band[(4, 3, 3, 1)[i] if s == 0 else (3, 2, 2, 1)[i]])
    for y0, y1 in ((0, 16), (16, 31), (31, 45)):
        w0, w1 = 23 - 16 * y0 / 47, 23 - 16 * y1 / 47
        line(a, FX - w0, FY - 7 - y0, FX + w1, FY - 7 - y1, IRON[4], w=2)
        line(a, FX + w0, FY - 7 - y0, FX - w1, FY - 7 - y1, IRON[2], w=2)
        for x in range(int(-w1), int(w1) + 1):
            a.put(FX + x, FY - 7 - y1, IRON[4]); a.put(FX + x, FY - 6 - y1, IRON[1])
    box(a, FX - 15, FY - 24, 30, 18, lambda i, j: 3.0 - i * 0.03 + (j < 2) * 1.2, IRON, 5)  # caixa do sinal
    box(a, FX - 12, FY - 21, 24, 12, lambda i, j: 2.6 - j * 0.05, RED, 6, 0.2)
    rmark(a, FX, FY - 15)
    for x, y in ((-14, -23), (13, -23), (-14, -8), (13, -8)):
        a.put(FX + x, FY + y, IRON[5])
    for k in range(3):  # cabos que descem para o painel
        line(a, FX - 8 + k * 8, FY - 6, FX - 6 + k * 6, FY + 6, IRON[0], 1, 2)
    a.outline(INK)
    silt(a, FX - 34, FX - 14, FY + 2, 3, 4)
    silt(a, FX + 16, FX + 35, FY + 2, 4, 4)
    shadow(a, FX + 7, FY + 3, 38, 7)
    return a


def cabin():
    """Cabana de pesca sobre estacas curtas: tábua azul-esverdeada gasta, telhado de telha de madeira, janela acesa e boias."""
    a = Art(W, H)
    for x in (-36, -12, 12, 32):
        cyl(a, FX + x, FY - 9, 5, 10, WOOD, 11)
    planks(a, FX - 38, FY - 34, 76, 28, TEAL, 12, 5, 3.3)
    box(a, FX - 40, FY - 8, 80, 3, lambda i, j: 4.6 - i * 0.02, WOOD, 13)
    for x in (-38, 34):
        cyl(a, FX + x, FY - 35, 4, 28, WOOD, 14, 4.8)
    planks(a, FX - 8, FY - 29, 15, 22, WOOD, 15, 4, 3.0, True)  # porta
    a.put(FX + 4, FY - 18, OCHRE[5]); a.put(FX + 4, FY - 17, OCHRE[3])
    for x0 in (-29, 14):  # janelas: lampião aceso na esquerda
        box(a, FX + x0 - 1, FY - 28, 16, 14, 1.2, WOOD, 16)
        for j in range(11):
            for i in range(14):
                lit = x0 < 0
                c = OCHRE[5 if (i - 6) ** 2 + (j - 6) ** 2 < 14 else 4 if j > 2 else 3] if lit else BLUE[2 if (i + j) % 7 < 2 else 1]
                a.put(FX + x0 + i, FY - 27 + j, WOOD[1] if i in (6, 7) or j == 5 else c)
    slope(a, [(FX - 45, FY - 30), (FX - 30, FY - 53), (FX + 32, FY - 53), (FX + 46, FY - 30)], ROOF, 17, 3.0)
    for x in range(FX - 31, FX + 34):  # cumeeira
        a.put(x, FY - 54, ROOF[5]); a.put(x, FY - 53, ROOF[4 if x % 7 else 2])
    cyl(a, FX + 16, FY - 58, 7, 11, IRON, 18)  # chaminé
    ball(a, FX - 24, FY - 14, 7, 7, RED, 19)
    ball(a, FX - 18, FY - 13, 6, 6, OCHRE, 20)
    line(a, FX - 21, FY - 19, FX - 21, FY - 14, INK)
    a.outline(INK)
    silt(a, FX - 42, FX + 42, FY + 1, 5, 3)
    shadow(a, FX + 6, FY + 2, 46, 7)
    return a


def ruin():
    """Cabana que o lago derrubou: o telhado caído de lado, paredes abertas, alga pendurada."""
    a = Art(W, H)
    planks(a, FX - 34, FY - 26, 30, 24, TEAL, 21, 5, 2.7, False, 0.24)
    planks(a, FX + 4, FY - 19, 28, 17, TEAL, 22, 5, 2.4, False, 0.30)
    for x, t in ((-36, 36), (-6, 30), (30, 24)):
        for y in range(t):
            for i in range(4):
                a.put(FX + x + i + y // 14, FY - 1 - y, WOOD[(4, 3, 2, 1)[i]])
    slope(a, [(FX - 42, FY - 24), (FX - 22, FY - 44), (FX + 22, FY - 30), (FX + 40, FY - 6), (FX + 6, FY - 14)], ROOF, 23, 2.7)
    rnd = random.Random(8)
    for _ in range(6):  # rombos com o caibro à mostra
        x, y = FX + rnd.randint(-26, 22), FY - rnd.randint(16, 34)
        for i in range(8):
            for j in range(5):
                if a.solid(x + i, y + j) and (i - 3.5) ** 2 / 14 + (j - 2) ** 2 / 5 < 1:
                    a.put(x + i, y + j, WOOD[4] if i % 5 == 2 else INK)
    for x in range(-40, 38, 5):  # alga
        y = next((y for y in range(H) if a.solid(FX + x, y)), None)
        if y:
            for q in range(3 + int(5 * h2(x, 3, 24))):
                a.put(FX + x + (q % 3 == 2), y + 3 + q, GRASS[2 if q % 2 else 1])
    a.outline(INK)
    silt(a, FX - 40, FX + 38, FY + 1, 6, 6)
    shadow(a, FX + 5, FY + 2, 44, 7)
    return a


def boat():
    """Barco de pesca emborcado: o casco para cima, com a quilha, as tábuas do costado e um rombo."""
    a = Art(W, H)
    for x in range(-42, 43):
        u = x / 42
        top = 31 * (1 - abs(u) ** 2.6) ** 0.7 + 1
        for y in range(int(top)):
            v = y / 31
            plank = int((v + 0.10 * u * u) * 6.2)
            seam = (v + 0.10 * u * u) * 6.2 - plank < 0.17
            t = 1.7 + v * 3.1 - (u + 0.2) * 0.9 + (h2(plank, (x + plank * 9) // 23, 31) - 0.5) * 1.0 + (noise(x / 6, plank * 2.0, 32) - 0.5) * 1.5
            ramp = RED if 1 <= plank < 3 and noise(x / 8, y / 5, 33) > 0.30 else (PALE if plank < 1 else BLUE if noise(x / 7, y / 4, 34) > 0.36 else WOOD)
            a.put(FX + x, FY - y, ramp[max(0, min(5, int(round(t - 1.9 * seam + (bayer(x, y) - 0.5) * 0.6))))])
    for x in range(-37, 38):  # quilha
        y = FY - int(31 * (1 - abs(x / 42) ** 2.6) ** 0.7) - 1
        for j in range(4):
            a.put(FX + x, y - 2 + j, WOOD[(5, 4, 3, 1)[j]])
    for y in range(-6, 7):  # rombo
        for x in range(-9, 10):
            d = (x / 9) ** 2 + (y / 6) ** 2 + (h2(x // 2, y // 2, 35) - 0.5) * 0.5
            if d < 0.8:
                a.put(FX + 15 + x, FY - 13 + y, INK if d < 0.55 else WOOD[4])
    for x in (12, 18):
        for y in range(9):
            a.put(FX + x, FY - 17 + y, WOOD[3])
    a.outline(INK)
    silt(a, FX - 44, FX + 44, FY + 1, 9, 5)
    shadow(a, FX + 5, FY + 2, 46, 7)
    return a


def boat_b():
    """Barco adernado: a proa empinada, a cabine torta e o mastro partido com o resto da vela."""
    a = Art(W, H)
    for x in range(-42, 42):
        u = (x + 42) / 84
        base = FY - 1 - int(3 * u)
        top = base - int(13 + 13 * u ** 2.2 + 5 * (1 - u) ** 3)
        for y in range(top, base + 1):
            v = (base - y) / max(1, base - top)
            keel = v < 0.10 + 0.5 * max(0.0, u - 0.86) * 7 and u > 0.86
            if keel:
                continue
            row = int(v * 4.6)
            t = 1.6 + v * 2.8 - u * 0.9 + (noise(x / 7, row * 2, 41) - 0.5) * 1.5 - (v * 4.6 - row < 0.2) * 1.8
            ramp = PALE if row >= 4 else OCHRE if row == 3 else BLUE
            a.put(FX + x, y, ramp[max(0, min(5, int(round(t))))])
    planks(a, FX - 26, FY - 36, 26, 18, WOOD, 42, 5, 3.6)
    box(a, FX - 29, FY - 40, 32, 5, lambda i, j: 4.7 - i * 0.05 - j * 0.3, ROOF, 43)
    box(a, FX - 21, FY - 32, 11, 8, lambda i, j: 1.6 + (i + j) % 6 // 5, BLUE, 44, 0.1)
    for t in range(40):  # mastro partido
        x, y = FX + 10 + t * 0.34, FY - 20 - t * 0.92
        for i in range(3):
            a.put(int(x) + i, int(y), WOOD[(5, 3, 1)[i]])
    for y in range(17):  # vela rasgada
        w = 15 - y * 0.55 - 5 * noise(y / 3, 5, 45)
        for x in range(int(w)):
            t = 4.4 - x * 0.12 + (noise(x / 4, y / 3, 46) - 0.5) * 1.5
            a.put(FX + 21 - y // 3 - x, FY - 51 + y, PALE[max(1, min(5, int(round(t))))])
    line(a, FX + 22, FY - 55, FX + 38, FY - 27, INK, 2)
    a.outline(INK)
    silt(a, FX - 44, FX + 34, FY + 1, 10, 6)
    shadow(a, FX + 5, FY + 2, 45, 7)
    return a


def pine(broken=False):
    """Pinheiro afogado: tronco nu e lavado, com os tocos dos galhos em camadas e barba de musgo."""
    a = Art(W, H)
    tall = 31 if broken else 57
    for y in range(tall):
        w = 6.2 * (1 - y / (74 if broken else 66)) + (3.4 * max(0, 1 - y / 6))
        top_rag = broken and y > tall - 7
        for x in range(int(-w), int(w) + 1):
            if top_rag and h2(x // 2, 3, 51) * 7 > tall - y:
                continue
            t = 3.9 - (x / w + 0.35) * 1.7 + (noise(x / 2.0, y / 9, 52) - 0.5) * 1.8
            a.put(FX + x, FY - y, PALE[max(0, min(5, int(round(t))))])
    rnd = random.Random(4 if broken else 9)
    y = 12
    while y < tall - 3:
        for s in (-1, 1):
            n = int((1 - y / 66) * rnd.uniform(16, 27))
            sag = rnd.uniform(0.05, 0.4)
            for t in range(n):
                px, py = FX + s * (3 + t), FY - y - int(t * 0.28 - sag * t * t / 14)
                a.put(px, py, PALE[(4 if s < 0 else 3) if t < n * 0.7 else 2])
                if t < n * 0.75:
                    a.put(px, py + 1, PALE[1])
                if t % 4 == 1 and rnd.random() < 0.6:  # musgo pendurado
                    for q in range(rnd.randint(2, 6)):
                        a.put(px, py + 2 + q, GRASS[3 if q < 2 else 2])
                if t % 5 == 3 and t < n - 3:  # raminho
                    for q in range(1, 4):
                        a.put(px + s * q, py - q, PALE[3])
        y += rnd.randint(6, 9)
    if broken:  # a ponta tombada
        for t in range(24):
            for w in range(4):
                a.put(FX + 12 + t, FY - 1 - w - t // 9, PALE[(1, 2, 3, 4)[w]])
    a.outline(INK)
    for s in (-1, 1):  # raízes
        for t in range(10):
            for q in range(max(1, 4 - t // 3)):
                a.put(FX + s * (6 + t), FY - 2 + t // 4 + q - 1, PALE[3 - min(2, q)])
    silt(a, FX - 15, FX + 16, FY + 2, 12, 3)
    shadow(a, FX + 8, FY + 2, 25, 6)
    return a


def crate(a, x, y, w, h, seed, mark=True):
    """Caixa da Equipe Rocket: tábua escura, cantoneira de ferro e o R vermelho."""
    planks(a, x, y, w, h, WOOD, seed, 6, 3.5)
    for i in range(w):
        for j in range(h):
            if i < 2 or i >= w - 2 or j < 2 or j >= h - 2:
                a.put(x + i, y + j, IRON[4 if i < 2 or j < 2 else 2])
    for i, j in ((0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1)):
        a.put(x + i, y + j, IRON[5])
    if mark:
        cx, cy = x + w // 2, y + h // 2
        for j in range(-6, 7):
            for i in range(-6, 7):
                if i * i + j * j < 40:
                    a.put(cx + i, cy + j, RED[3 if i + j < 2 else 2])
        rmark(a, cx + 1, cy + 1)


def crates():
    a = Art(W, H)
    crate(a, FX - 25, FY - 22, 25, 23, 61)
    crate(a, FX + 2, FY - 20, 23, 21, 62, False)
    crate(a, FX - 14, FY - 44, 24, 22, 63)
    for x in range(25):  # tampa solta, com palha
        for j in range(3):
            a.put(FX + 2 + x, FY - 23 + j + x // 9, WOOD[4 - j])
        if x % 3 == 0:
            a.put(FX + 3 + x, FY - 25 + x // 9, OCHRE[4])
    a.outline(INK)
    silt(a, FX - 29, FX + 29, FY + 1, 13, 4)
    shadow(a, FX + 6, FY + 2, 34, 6)
    return a


def barrel(a, x, w, h, ramp, seed):
    for j in range(h):
        b = 1.5 * math.sin(math.pi * j / h)
        for i in range(int(-w / 2 - b), int(w / 2 + b) + 1):
            t = 4.3 - abs(i / w + 0.16) * 5.2 + (noise(i / 2, j / 6, seed) - 0.5) * 0.9
            hoop = j in (3, 4, h - 5, h - 4)
            a.put(FX + x + i, FY - j, (IRON if hoop else ramp)[max(0, min(5, int(round(t + 0.5 * hoop))))])
    m = oval(w, 7)
    for j in range(7):
        for i in range(w):
            if m.getpixel((i, j)):
                a.put(FX + x - w // 2 + i, FY - h - 3 + j, IRON[4] if j < 2 or i < 2 else IRON[1])


def crate_one():
    a = Art(W, H)
    crate(a, FX - 21, FY - 21, 23, 22, 71)
    barrel(a, 12, 17, 23, RED, 72)
    a.outline(INK)
    silt(a, FX - 24, FX + 24, FY + 1, 14, 4)
    shadow(a, FX + 6, FY + 2, 29, 6)
    return a


def gauge():
    """Régua da maré: duas tábuas pregadas num poste grosso, com faixas pintadas e números de traço."""
    a = Art(W, H)
    cyl(a, FX - 3, FY - 57, 7, 58, WOOD, 81, 4.6)
    for j in range(50):
        for i in range(17):
            band = j // 6
            low = band >= 6
            base = [rgb(c) for c in ("3a3f3d", "8b8f80", "d9d8c4")] if band % 2 == 0 else ([rgb(c) for c in ("241012", "7c2228", "c23a38")] if not low else [rgb(c) for c in ("10232b", "1f5062", "3a8194")])
            t = 2 if i < 13 else 1
            if j % 6 == 0:
                t = max(0, t - 1)
            if noise(i / 3, j / 4, 82) > 0.77:
                a.put(FX - 8 + i, FY - 56 + j, WOOD[2])
                continue
            if i in (0, 16):
                t = 0
            a.put(FX - 8 + i, FY - 56 + j, base[t])
        if j % 6 == 3:
            for i in range(6 if j % 12 == 3 else 3):
                a.put(FX - 7 + i, FY - 56 + j, INK)
    a.outline(INK)
    ball(a, FX - 14, FY - 7, 11, 8, STONE, 83)
    ball(a, FX + 3, FY - 6, 12, 8, STONE, 84)
    ball(a, FX - 6, FY - 5, 11, 7, STONE, 85)
    silt(a, FX - 17, FX + 18, FY + 2, 15, 3)
    shadow(a, FX + 6, FY + 3, 22, 5)
    return a


def nets():
    """Varal de redes: três estacas, a rede em malha com boias e dois peixes secando."""
    a = Art(W, H)
    for x in (-40, -1, 37):
        cyl(a, FX + x, FY - 41, 5, 42, WOOD, 91 + x, 4.4)
    for x in range(-40, 42):
        u = (x + 40) / 41 % 1.0
        sag = int(4 * 4 * u * (1 - u))
        y = FY - 37 + sag
        a.put(FX + x, y, WOOD[5]); a.put(FX + x, y + 1, WOOD[2])
        if x < 2 or x > 4:
            for j in range(2, 27 - int(6 * noise(x / 6, 3, 92))):
                if (x + j) % 5 == 0 or (x - j) % 5 == 0:
                    a.put(FX + x, y + j, TEAL[4 if (x + j) % 5 == 0 else 3])
        if x % 9 == 0:
            ball(a, FX + x - 2, y - 1, 5, 5, OCHRE, 93)
    for x in (12, 24):  # peixes
        for j in range(13):
            w = 3 * math.sin(math.pi * min(1, j / 10)) + (2 if j > 10 else 0)
            for i in range(int(-w), int(w) + 1):
                a.put(FX + x + i, FY - 30 + j, PALE[4 if i < 0 else 3])
    a.outline(INK)
    for x in (-40, -1, 37):
        silt(a, FX + x - 6, FX + x + 11, FY + 1, 16 + x, 3)
    shadow(a, FX + 4, FY + 2, 45, 5)
    return a


def tent():
    """Barraca da Equipe Rocket: lona preta em duas águas, barra vermelha e o R na aba."""
    a = Art(W, H)
    top = (FX - 6, FY - 45)
    ramp = [rgb(c) for c in ("0c0e13", "1a1f28", "2a313d", "3d4755", "586474", "8592a0")]
    m = mask((W, H), lambda pen, k: pen.polygon([(top[0] * k, top[1] * k), ((FX - 42) * k, FY * k), ((FX + 18) * k, FY * k)], fill=255))
    s = mask((W, H), lambda pen, k: pen.polygon([(top[0] * k, top[1] * k), ((FX + 22) * k, (FY - 41) * k), ((FX + 43) * k, (FY - 4) * k), ((FX + 18) * k, FY * k)], fill=255))
    for y in range(H):
        for x in range(W):
            if s.getpixel((x, y)):
                fold = math.sin((x - (y - FY) * 0.45) * 0.55) * 0.5
                a.put(x, y, ramp[max(0, min(5, int(round(1.8 + fold + (bayer(x, y) - 0.5) * 0.7))))] if FY - y > 9 or FY - y < 5 else RED[2])
            if m.getpixel((x, y)):
                fold = math.sin((x + (y - FY) * 0.5) * 0.42) * 0.5
                c = ramp[max(0, min(5, int(round(2.9 + fold + (bayer(x, y) - 0.5) * 0.7))))]
                if 5 <= FY - y <= 9:
                    c = RED[3]
                a.put(x, y, c)
    for y in range(30):  # entrada aberta
        for x in range(-int(y * 0.36), int(y * 0.36) + 1):
            a.put(FX - 11 + x, FY - 30 + y, INK if abs(x) < y * 0.36 - 1.5 else ramp[4])
    for j in range(-7, 8):
        for i in range(-7, 8):
            if i * i + j * j < 54:
                a.put(FX + 24 + i, FY - 22 + j, RED[3 if i + j < 3 else 2])
    rmark(a, FX + 25, FY - 21)
    line(a, top[0], top[1], top[0] - 1, top[1] - 6, WOOD[4], w=2)
    line(a, FX + 22, FY - 41, FX + 46, FY - 1, WOOD[5])
    a.outline(INK)
    silt(a, FX - 44, FX - 18, FY + 1, 17, 3)
    silt(a, FX + 2, FX + 46, FY + 1, 18, 3)
    shadow(a, FX + 5, FY + 2, 46, 7)
    return a


def rocks():
    a = Art(W, H)
    for x, y, w, h, s in ((-26, -20, 32, 22, 1), (0, -31, 32, 33, 2), (24, -13, 21, 15, 3), (-6, -11, 21, 13, 4)):
        ball(a, FX + x - (w - 20) // 2, FY + y, w, h, STONE, 100 + s, 5.2, 1.7)
    for x in range(-34, 46):  # linha de alga na altura da cheia
        for y in range(FY - 14, FY - 8):
            if a.solid(FX + x, y) and noise(x / 3, y / 2, 104) > 0.5:
                a.put(FX + x, y, GRASS[2 if y % 2 else 1])
    a.outline(INK)
    silt(a, FX - 34, FX + 46, FY + 2, 19, 3)
    shadow(a, FX + 8, FY + 2, 41, 6)
    return a


def generator():
    """Gerador da Equipe Rocket: bloco em patins, grade, tambor e bobina."""
    a = Art(W, H)
    for y in (FY - 3, FY):
        box(a, FX - 38, y - 1, 76, 2, 4.2 if y < FY else 1.8, IRON, 111)
    box(a, FX - 34, FY - 28, 44, 25, lambda i, j: 3.2 - i * 0.02 + (j < 2) * 1.3, IRON, 112)
    for i in range(18):  # grade
        for j in range(13):
            a.put(FX - 30 + i, FY - 22 + j, IRON[0] if j % 3 else IRON[4])
    box(a, FX - 8, FY - 24, 15, 11, 2.9, RED, 113, 0.2)
    rmark(a, FX, FY - 18)
    cyl(a, FX + 13, FY - 24, 20, 21, RED, 114, 4.6)
    for y in (FY - 20, FY - 9):
        cyl(a, FX + 12, y, 22, 3, IRON, 115, 5)
    cyl(a, FX - 27, FY - 39, 6, 11, IRON, 116)
    ball(a, FX - 30, FY - 43, 12, 7, IRON, 117)
    for k, c in ((0, OCHRE[4]), (5, RED[4]), (10, TEAL[4])):
        a.put(FX - 7 + k, FY - 10, c); a.put(FX - 6 + k, FY - 10, c)
    a.outline(INK)
    silt(a, FX - 40, FX + 40, FY + 2, 20, 3)
    shadow(a, FX + 6, FY + 2, 44, 6)
    return a


def lamp():
    """Lampião do cais: poste curvo com a chama amarela, para achar a passagem na chuva."""
    a = Art(W, H)
    cyl(a, FX - 3, FY - 44, 6, 45, WOOD, 121, 4.5)
    for t in range(16):
        ang = math.pi * (1 - t / 16)
        x, y = FX + 8 + math.cos(ang) * 8, FY - 44 - math.sin(ang) * 6
        for k in range(3):
            a.put(int(x), int(y) + k, IRON[(4, 3, 1)[k]])
    box(a, FX + 11, FY - 43, 11, 3, 3.6, IRON, 122)
    for j in range(10):
        for i in range(9):
            d = (i - 4) ** 2 / 9 + (j - 5) ** 2 / 16
            a.put(FX + 12 + i, FY - 40 + j, IRON[2] if i in (0, 8) else OCHRE[5 if d < 0.6 else 4 if d < 1.2 else 3])
    box(a, FX + 11, FY - 30, 11, 2, 3.0, IRON, 123)
    for y in (FY - 30, FY - 28, FY - 26):  # corda enrolada
        cyl(a, FX - 4, y, 8, 2, OCHRE, 124, 4.4)
    a.outline(INK)
    ball(a, FX - 9, FY - 6, 10, 7, STONE, 125)
    silt(a, FX - 12, FX + 13, FY + 1, 21, 3)
    shadow(a, FX + 6, FY + 2, 19, 5)
    return a


def woodpile():
    a = Art(W, H)
    for r, (n, y) in enumerate(((5, 0), (4, 9), (3, 18))):
        for k in range(n):
            x = FX - n * 7 + k * 14
            ball(a, x, FY - 13 - y, 14, 13, WOOD, 130 + r * 7 + k, 5.4)
            for q in range(26):
                ang = q / 26 * math.tau
                a.put(int(x + 7 + math.cos(ang) * 3.4), int(FY - 6.5 - y + math.sin(ang) * 3.2), WOOD[2])
            a.put(x + 7, FY - 7 - y, WOOD[1])
    for t in range(18):  # machado
        a.put(FX + 24 + t // 5, FY - 24 - 14 + t, WOOD[5]); a.put(FX + 25 + t // 5, FY - 38 + t, WOOD[3])
    box(a, FX + 21, FY - 26, 9, 6, lambda i, j: 5 - i * 0.3, IRON, 140)
    a.outline(INK)
    silt(a, FX - 38, FX + 38, FY + 1, 22, 3)
    shadow(a, FX + 5, FY + 2, 42, 6)
    return a


# ---------------------------------------------------------------- peças de chão


def low_drift():
    a = Art(W, H)
    for x0, y0, x1, y1, w in ((-27, 3, 20, -4, 5), (4, -2, 27, 7, 4), (-14, 0, -23, -9, 3)):
        n = int(math.hypot(x1 - x0, y1 - y0))
        for t in range(n):
            for k in range(w):
                x, y = FX + x0 + (x1 - x0) * t / n, FY + y0 + (y1 - y0) * t / n + k
                a.put(int(x), int(y), PALE[max(1, 4 - k + int(noise(t / 5, k, 150) * 1.6 - 0.6))])
    a.outline(INK)
    shadow(a, FX + 2, FY + 4, 32, 6)
    return a


def low_net():
    a = Art(W, H)
    for y in range(-11, 12):
        for x in range(-30, 31):
            d = math.hypot(x / 30, y / 11) + (noise(x / 7, y / 5, 151) - 0.5) * 0.6
            if d < 0.92:
                wx = x + int(3 * noise(y / 4, 2, 152)); wy = y + int(3 * noise(x / 5, 3, 153))
                if (wx + wy) % 5 == 0 or (wx - wy) % 5 == 0:
                    a.put(FX + x, FY + y, TEAL[4 if (wx + wy) % 5 == 0 else 3])
                elif d < 0.8:
                    a.put(FX + x, FY + y, (20, 28, 30), 70)
    for x, y in ((-24, -5), (-9, 9), (13, -9), (24, 4)):
        ball(a, FX + x, FY + y, 6, 6, OCHRE if x < 0 else RED, 154)
    return a


def low_shells():
    a = Art(W, H)
    rnd = random.Random(16)
    for k in range(15):
        x, y = FX + rnd.randint(-25, 24), FY + rnd.randint(-8, 8)
        if k % 5 == 0:  # concha em leque
            for j in range(4):
                for i in range(-j - 1, j + 2):
                    a.put(x + i, y + j, PALE[5 if (i + 9) % 2 else 3])
            a.put(x, y + 4, PALE[2])
        else:
            w = rnd.choice((4, 5, 7))
            ball(a, x, y, w, max(3, w - 2), STONE if k % 3 else SAND_BALL, 160 + k, 5.0)
    shadow(a, FX, FY + 3, 26, 9)
    return a


SAND_BALL = [rgb(c) for c in ("3c342c", "564c41", "766854", "988768", "bba983", "dccca4")]


def low_cable():
    a = Art(W, H)
    for k in range(3):
        for t in range(74):
            x = FX - 37 + t
            y = FY - 5 + k * 4 + 4 * math.sin(t / 9 + k * 0.8)
            a.put(x, int(y), IRON[4 if t % 9 < 2 else 2]); a.put(x, int(y) + 1, IRON[0])
            if k == 1 and t % 14 < 5:
                a.put(x, int(y), RED[3])
    box(a, FX - 5, FY - 7, 11, 13, lambda i, j: 3.4 - i * 0.1, IRON, 171)
    return a


def low_reeds():
    a = Art(W, H)
    rnd = random.Random(22)
    for k in range(26):
        x, y = FX + rnd.randint(-19, 19), FY + rnd.randint(-5, 5)
        n, d = rnd.randint(9, 20), rnd.uniform(-0.1, 0.55)  # deitados pelo vento
        for t in range(n):
            a.put(int(x + d * t * t / 16), y - t, GRASS[min(4, 1 + t * 4 // n)])
        if k % 5 == 0:
            for t in range(5):
                for q in range(2):
                    a.put(int(x + d * n * n / 16) + q, y - n - t + 2, WOOD[3 - q])
    shadow(a, FX, FY + 4, 22, 6)
    return a


def low_buoy():
    a = Art(W, H)
    for r in (15, 11, 7):
        for t in range(110):
            ang = t / 110 * math.tau
            a.put(int(FX - 8 + math.cos(ang) * r * 1.35), int(FY + math.sin(ang) * r * 0.62), OCHRE[(4, 3, 2)[t % 3]])
    for t in range(26):
        a.put(FX + 11 + t // 2, FY + 4 + int(2 * math.sin(t / 3)), OCHRE[3])
    ball(a, FX + 14, FY - 8, 15, 14, RED, 181)
    for x in range(15):
        for j in range(3):
            if a.solid(FX + 14 + x, FY - 3 + j):
                a.put(FX + 14 + x, FY - 3 + j, PALE[5 if x < 9 else 3])
    a.outline(INK)
    shadow(a, FX + 3, FY + 4, 29, 8)
    return a


def low_planks():
    a = Art(W, H)
    for k, (x, y, w, s) in enumerate(((-28, -7, 34, 0), (-8, 0, 38, 1), (-22, 6, 28, 0), (8, -10, 17, 1))):
        for i in range(w):
            for j in range(5):
                if (i < 2 or i > w - 3) and h2(i, j, 190 + k) > 0.5:
                    continue
                t = 3.7 - j * 0.35 + (noise(i / 6, k * 3 + j / 3, 191) - 0.5) * 1.8
                a.put(FX + x + i, FY + y + j + (i // 9 if s else -(i // 11)), WOOD[max(1, min(5, int(round(t))))])
        a.put(FX + x + 3, FY + y + 2, INK); a.put(FX + x + w - 5, FY + y + 2 + ((w - 5) // 9 if s else -((w - 5) // 11)), INK)
    a.outline(INK)
    shadow(a, FX + 2, FY + 3, 34, 9)
    return a


def low_puddle():
    """Poça decorativa: rasa, fechada por pedrinhas e com capim em volta; nada nela lembra a água que sobe."""
    a = Art(W, H)
    for y in range(-9, 10):
        for x in range(-24, 25):
            d = math.hypot(x / 24, y / 9) + (noise(x / 6, y / 4, 201) - 0.5) * 0.45
            if d < 0.80:
                a.put(FX + x, FY + y, (92, 112, 104) if (x + y * 3) % 17 < 3 else (62, 80, 76) if d < 0.62 else (48, 58, 52))
            elif d < 0.98 and h2(x // 3, y // 2, 202) > 0.45:
                a.put(FX + x, FY + y, STONE[4 if (y & 1) == 0 else 2])
    return a


def paint_pieces():
    arts = [antenna(), cabin(), ruin(), boat(), boat_b(), pine(), pine(True), crates(), crate_one(), gauge(), nets(), tent(), rocks(), generator(), lamp(), woodpile(),
            low_drift(), low_net(), low_shells(), low_cable(), low_reeds(), low_buoy(), low_planks(), low_puddle()]
    out = Image.new("RGBA", (W * 4, H * ((len(arts) + 3) // 4)), (0, 0, 0, 0))
    for i, a in enumerate(arts):
        out.paste(a.im, (i % 4 * W, i // 4 * H))
    out.save(f"{MAPS}/rage.png")


def paint_mast():
    """Mastro da antena, por cima da base: treliça fina, prato e lâmpada. Quadros: aceso, aceso claro, morto (torto)."""
    w, h, cx, foot = 48, 72, 24, 71
    out = Image.new("RGBA", (w * 3, h), (0, 0, 0, 0))
    for f in range(3):
        a = Art(w, h)
        lean = (lambda y: int(y * y / 260)) if f == 2 else (lambda y: 0)
        for y in range(54):
            half = 7 - y * 5 / 54
            band = RED if (y // 9) % 2 else PALE
            for s in (-1, 1):
                x = cx + lean(y) + s * half
                a.put(int(x), foot - y, band[4 if s < 0 else 3]); a.put(int(x) + 1, foot - y, band[2 if s < 0 else 1])
            q = int(half * math.sin(y * 0.55))
            a.put(cx + lean(y) + q, foot - y, IRON[4 if q < 0 else 3])
            if y % 9 == 0:
                for i in range(int(-half), int(half) + 1):
                    a.put(cx + lean(y) + i, foot - y, IRON[3])
        for s, yy in ((-1, 26), (1, 36)):  # pratos
            d = lean(yy)
            ball(a, cx + d + (s * 9 if s > 0 else -21), foot - yy - 7, 13, 15, PALE, 5, 5.2)
            for i in range(5):
                a.put(cx + d + s * (4 + i), foot - yy, IRON[2])
            a.put(cx + d + s * 14 + (1 if s < 0 else 1), foot - yy, RED[3 if f < 2 else 1])
        x = cx + lean(56)
        for y in range(54, 60):
            a.put(x, foot - y, IRON[4]); a.put(x + 1, foot - y, IRON[2])
        ball(a, x - 3, foot - 66, 9, 9, RED if f < 2 else IRON, 7, (4.4, 6.0, 3.2)[f])
        if f == 1:
            for px, py in ((-7, -62), (9, -62), (1, -70)):
                a.put(x + px, foot + py, RED[4]); a.put(x + px + 1, foot + py, RED[4])
        a.outline(INK)
        out.paste(a.im, (f * w, 0))
    out.save(f"{MAPS}/rage_mast.png")


def paint_shade():
    """Vulto do Gyarados debaixo d'água, visto de cima: gomo com escamas, gomo com barbatana, cabeça e cauda (56 × 48 cada)."""
    im = Image.new("RGBA", (56 * 4, 48))
    for k in range(4):
        r = (17, 17, 20, 11)[k]
        for y in range(48):
            for x in range(56):
                dx, dy = x - 27.5, (y - 23.5) * 1.25
                d = math.hypot(dx, dy)
                fin = k == 1 and abs(dx) < 27 - abs(dy) * 1.8 and abs(dx) > 14
                if d > r and not fin:
                    continue
                row = int(dy + 30) // 5
                scale = math.hypot((x + (row % 2) * 4) % 8 - 4, (dy + 30) % 5 - 0) < 3.0
                t = 1 if fin else (2 if d < r * 0.35 else (1 if scale else 0))
                if k == 2 and abs(abs(dx) - 8) < 2 and -8 < dy < -3:
                    t = 4
                if d > r - 1.6 and not fin:
                    t = 3
                c = ((74, 20, 30), (108, 30, 36), (150, 52, 46), (24, 12, 24), (240, 190, 120))[t]
                if bayer(x, y) < 0.86 or t == 4:
                    im.putpixel((x, y), c + (225,))
    im.save(f"{MAPS}/rage_shade.png")


if __name__ == "__main__":
    for job in sys.argv[1:] or ["pieces", "mast", "shade"]:
        {"pieces": paint_pieces, "mast": paint_mast, "shade": paint_shade}[job]()
