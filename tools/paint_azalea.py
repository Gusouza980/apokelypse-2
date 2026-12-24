#!/usr/bin/env python3
"""Arte do Ginásio de Azalea (plano docs/plans/2026-12-24-johto.md, J4): a estufa de vidro quebrado tomada por casulos e teias, o
casulo solto e, da arena do Bugsy, os postes, o tronco, o emblema da colmeia, os motivos dos golpes e o fundo do cartão. Em px de
arte (1 px = 2 px de mundo), com luz de cima-esquerda. Usa as ferramentas de tools/paint_alph.py. Só PIL.
Uso: python3 tools/paint_azalea.py [pieces|loose|arena|moves|card]...; depois godot --headless --import
"""
import math
import random
import sys
from PIL import Image, ImageDraw
from paint_alph import Art, MAPS, ROOT, bayer, h2, mask, noise, poly, rect, rgb

ARENA = ROOT + "/assets/arena/azalea"
W, H, FX, FY = 96, 80, 48, 58
IRON = [rgb(c) for c in ("0c1a1c", "163336", "245450", "3b7a6c", "66a68c", "a4d6ae")]
PALE = [rgb(c) for c in ("1c2828", "384a46", "566c60", "7b9280", "a5b89e", "d2dfbe")]
SILK = [rgb(c) for c in ("30384c", "596682", "8898b2", "b8c6d6", "e0eaee", "ffffff")]
COCO = [rgb(c) for c in ("33262e", "64505a", "97807e", "c6b39e", "e6d9be", "fdf7e4")]
WOOD = [rgb(c) for c in ("20130e", "422919", "6a4428", "946339", "bb8a52", "deb87e")]
LEAF = [rgb(c) for c in ("0e2216", "1c4425", "2e6a30", "4f9440", "86bf55", "c9ea8c")]
VIO = [rgb(c) for c in ("220e34", "4a2070", "7c3cb0", "b36fe0", "e8bcff", "fff0ff")]
CLAY = [rgb(c) for c in ("28130f", "50291f", "7c4431", "a56349", "cb8e6c", "e8bd9a")]
RED = [rgb(c) for c in ("2c0a12", "6c1420", "b02430", "e2483c", "ff8a68", "ffd8c0")]
GOLD = [rgb(c) for c in ("2c1a08", "6a4410", "b07c20", "e8b83c", "ffe070", "fffad0")]
INK = rgb("0c1416")


def fill(a, m, ox, oy, tone, ramp, seed=0, rough=1.0):
    """Art.stone com os 6 tons da rampa, contando o mais escuro."""
    a.stone(m, ox, oy, tone, seed, ramp, rough)


def box(a, x, y, w, h, tone, ramp, seed=0, rough=0.6):
    fill(a, rect(w, h), x, y, tone if callable(tone) else (lambda i, j: tone), ramp, seed, rough)


def cyl(a, x, y, w, h, ramp, seed=0, tone=4.6, rough=0.4):
    box(a, x, y, w, h, lambda i, j: tone - 3.8 * abs((i + 0.5) / w - 0.3) ** 1.1, ramp, seed, rough)


def oval(w, h):
    return mask((w, h), poly(("e", (0, 0, w, h))))


def ball(a, x, y, w, h, ramp, seed=0, top=5.0, rough=0.6):
    fill(a, oval(w, h), x, y, lambda i, j: top - 4.2 * math.hypot((i / w - 0.36), (j / h - 0.28)) ** 1.15, ramp, seed, rough)


def line(a, x0, y0, x1, y1, c, sag=0.0, w=1, al=255):
    n = int(max(abs(x1 - x0), abs(y1 - y0), 1))
    for i in range(n + 1):
        u = i / n
        x, y = round(x0 + (x1 - x0) * u), round(y0 + (y1 - y0) * u + sag * 4 * u * (1 - u))
        for k in range(w):
            a.put(x + k, y, c, al)


def shadow(a, cx, cy, rx, ry):
    a.shadow(cx, cy, rx, ry, 112)


def leaf(a, x, y, ang, size, ramp=LEAF, hi=4):
    """Folha: gota com nervura clara."""
    for t in range(size):
        u = t / max(1, size - 1)
        w = math.sin(math.pi * min(1, u * 0.9 + 0.12)) * size * 0.27
        cx, cy = x + math.cos(ang) * t, y + math.sin(ang) * t
        for s in range(-int(w + 0.5), int(w + 0.5) + 1):
            px, py = round(cx - math.sin(ang) * s), round(cy + math.cos(ang) * s)
            a.put(px, py, ramp[hi if s == 0 else hi - 1 if s < 0 else hi - 2])


def tuft(a, x, y, n, seed, size=8, ramp=LEAF):
    rnd = random.Random(seed)
    for k in range(n):
        ang = -math.pi * (0.12 + 0.76 * (k + rnd.random() * 0.6) / n)
        leaf(a, x + rnd.randint(-3, 3), y, ang, size + rnd.randint(-2, 3), ramp, 4 if k % 2 else 3)


def silk_foot(a, x0, x1, y, seed, tall=6):
    """Seda que sobe do chão e abraça o pé da peça."""
    for x in range(x0, x1):
        u = (x - x0) / (x1 - x0)
        top = tall * (0.35 + 0.65 * abs(math.sin(u * math.pi * 3.2 + seed))) * math.sin(math.pi * u) ** 0.4
        low = 2.5 * math.sin(math.pi * u) ** 0.5
        for d in range(-int(top), int(low) + 1):
            if bayer(x, y + d) < 0.86 - (d < -top + 2) * 0.35:
                a.put(x, y + d, SILK[4 if d == -int(top) else 3 if (x + d) % 5 else 2])


def cocoon_body(a, x, y, w, h, seed, ramp=COCO, veins=None):
    m = mask((w, h), lambda pen, k: (pen.ellipse((0, h * 0.10 * k, w * k, h * k), fill=255), pen.ellipse((w * 0.17 * k, 0, w * 0.83 * k, h * 0.7 * k), fill=255)))
    mp = m.load()
    for j in range(h):
        for i in range(w):
            if not mp[i, j]:
                continue
            u, v = i / w, j / h
            t = 4.9 - 4.4 * math.hypot(u - 0.34, (v - 0.30) * 0.8) ** 1.2
            wrap = math.sin((j + (i - w * 0.35) ** 2 * 0.045 * (1 if (seed % 2) else -0.6) + i * 0.32) * 1.12)
            t += 0.75 * (wrap > 0.45) - 0.9 * (wrap < -0.72)
            t += (bayer(x + i, y + j) - 0.5) * 0.7
            c = ramp[max(1, min(5, int(round(t))))]
            if veins:
                g = noise(i / 4.2, j / 6.0, seed + 9)
                if abs(g - 0.5) < 0.055:
                    c = veins[4]
                elif abs(g - 0.5) < 0.11:
                    c = veins[3]
            a.put(x + i, y + j, c)


def cocoon(kind="shut", seed=1):
    a = Art(W, H)
    # Galho curvo de ferro e raiz de onde o casulo pende, atrás dele.
    for t in range(70):
        ang = math.pi * (0.02 + t / 70 * 0.86)
        x, y = FX + 3 + math.cos(ang) * 22, FY - 30 - math.sin(ang) * 24
        for k in range(4):
            a.put(int(x) + k, int(y), WOOD[[4, 3, 2, 1][k]])
    cyl(a, FX + 23, FY - 31, 5, 30, WOOD, seed)
    a.outline(INK)
    for k, (x1, sg) in enumerate(((-30, 4), (-24, 6), (33, 4), (-27, 2), (30, 6))):  # tirantes de seda até o chão
        line(a, FX + (-10 if x1 < 0 else 10), FY - 26 + k * 4, FX + x1, FY + 1, SILK[3 if k % 2 else 2], sg)
    cocoon_body(a, FX - 15, FY - 49, 31, 48, seed, COCO if kind != "ripe" else [rgb(c) for c in ("2a1430", "5a2c66", "96589e", "cf98c8", "f0cce2", "fff2fa")], VIO if kind == "ripe" else None)
    if kind == "ripe":  # vultos lá dentro
        for ex, ey in ((-6, -32), (3, -24), (-3, -14)):
            for d in (0, 5):
                for q in range(4):
                    a.put(FX + ex + d + q % 2, FY + ey + q // 2, VIO[5])
    if kind == "open":  # rasgão, com a seda virada para fora
        for y in range(FY - 40, FY - 8):
            u = (y - FY + 40) / 32
            w = 9 * math.sin(math.pi * u) ** 0.7 * (0.8 + 0.4 * h2(y, 3, seed))
            for x in range(int(FX - w), int(FX + w) + 1):
                edge = abs(x - FX) > w - 2
                a.put(x, y, COCO[5 if x < FX else 3] if edge else (COCO[0] if y < FY - 13 else COCO[1]))
        for q in range(7):
            line(a, FX - 8 + q * 3, FY - 14, FX - 14 + q * 5, FY - 3, SILK[4 if q % 2 else 3], 3)
    a.outline(INK)
    silk_foot(a, FX - 30, FX + 32, FY, seed, 8)
    shadow(a, FX + 6, FY + 2, 33, 7)
    return a


def post():
    """Poste das teias: ferro com verdete, base de tijolo, seda enrolada e a fita roxa que marca a teia de verdade."""
    a = Art(W, H)
    box(a, FX - 11, FY - 7, 22, 9, lambda i, j: 4.6 - i * 0.11 - (j > 5) * 0.8, CLAY, 3)
    for i in (4, 11, 17):
        for j in range(3):
            a.put(FX - 11 + i, FY - 6 + j, CLAY[1])
            a.put(FX - 7 + i - 4, FY - 2 + j, CLAY[1])
    for i in range(22):
        a.put(FX - 11 + i, FY - 3, CLAY[1])
    cyl(a, FX - 5, FY - 46, 10, 39, IRON, 5)
    cyl(a, FX - 7, FY - 48, 14, 4, IRON, 6, 5.2)
    ball(a, FX - 6, FY - 58, 12, 12, IRON, 7, 5.4)
    for y, tall in ((FY - 42, 5), (FY - 31, 5), (FY - 20, 6)):  # voltas de seda onde a teia prende
        for j in range(tall):
            for i in range(-7, 8):
                a.put(FX + i, y + j, SILK[max(1, min(5, int(4.6 - abs(i + 2) * 0.35 + (j % 2) * 0.8)))])
    for j in range(5):  # fita
        for i in range(-6, 7):
            a.put(FX + i, FY - 37 + j, VIO[max(1, min(4, int(4.2 - abs(i + 2) * 0.42)))])
    for j in range(13):
        a.put(FX + 6 + j // 4, FY - 34 + j, VIO[3])
        a.put(FX + 7 + j // 4, FY - 34 + j, VIO[2])
        if j < 9:
            a.put(FX + 9 + j // 3, FY - 35 + j, VIO[2])
    a.outline(INK)
    silk_foot(a, FX - 18, FX + 15, FY + 1, 2, 4)
    shadow(a, FX + 7, FY + 2, 21, 6)
    return a


def pot(a, cx, foot, w, h, seed, ramp=CLAY):
    m = mask((w, h), lambda pen, k: pen.polygon([(0, 0), (w * k, 0), (w * 0.82 * k, h * k), (w * 0.18 * k, h * k)], fill=255))
    fill(a, m, cx - w // 2, foot - h, lambda i, j: 4.4 - 3.0 * abs(i / w - 0.3), ramp, seed, 0.4)
    for i in range(-1, w + 1):
        a.put(cx - w // 2 + i, foot - h, ramp[5 if i < w * 0.6 else 3])
        a.put(cx - w // 2 + i, foot - h + 1, ramp[3 if i < w * 0.7 else 2])
        a.put(cx - w // 2 + i, foot - h + 2, ramp[1])


def table():
    a = Art(W, H)
    for x in (-36, 30):
        cyl(a, FX + x, FY - 18, 6, 18, WOOD, 4)
    box(a, FX - 34, FY - 8, 66, 4, 2.6, WOOD, 5)
    box(a, FX - 40, FY - 26, 80, 5, lambda i, j: 4.8 - i * 0.012, WOOD, 6)
    box(a, FX - 40, FY - 21, 80, 5, 2.6, WOOD, 7)
    for i in (-14, 12):
        for j in range(5):
            a.put(FX + i, FY - 26 + j, WOOD[1])
    tuft(a, FX - 27, FY - 38, 7, 11, 11)
    pot(a, FX - 27, FY - 25, 15, 13, 8)
    tuft(a, FX + 25, FY - 35, 5, 12, 9)
    pot(a, FX + 25, FY - 25, 13, 10, 9)
    # Terrário de vidro com um casulo dentro.
    for j in range(24):
        for i in range(24):
            e = i in (0, 23) or j in (0, 23)
            a.put(FX - 12 + i, FY - 49 + j, IRON[4 if j == 0 or i == 0 else 2] if e else (IRON[3] if (i + j) % 24 in (6, 7, 11) else rgb("1e4744")), 255)
    cocoon_body(a, FX - 6, FY - 43, 12, 17, 5)
    a.outline(INK)
    line(a, FX - 38, FY - 21, FX - 14, FY - 21, SILK[2], 7)
    line(a, FX + 14, FY - 21, FX + 38, FY - 21, SILK[2], 9)
    shadow(a, FX + 6, FY + 1, 44, 7)
    return a


def shelf():
    """Estante de degraus com mudas; metade enrolada em seda."""
    a = Art(W, H)
    for k, (y, x0, x1) in enumerate(((FY - 8, -38, 38), (FY - 24, -34, 34), (FY - 40, -30, 30))):
        box(a, FX + x0, y, x1 - x0, 4, lambda i, j: 5.0 if j == 0 else 3.4, IRON, 20 + k)
        box(a, FX + x0, y + 4, x1 - x0, 5, 1.4, IRON, 23 + k, 0.2)
        for q in range(5):
            x = FX + x0 + 7 + q * (x1 - x0 - 14) // 4
            if (q * 7 + k * 3) % 5 == 0:
                cocoon_body(a, x - 5, y - 15, 11, 16, q + k)
            else:
                tuft(a, x, y - 8, 4, q * 5 + k, 7 + (q + k) % 3)
                pot(a, x, y + 1, 11, 9, q + k * 5)
    for x in (-39, 35):
        cyl(a, FX + x, FY - 42, 4, 43, IRON, 25)
    a.outline(INK)
    for q in range(5):
        line(a, FX - 39 + q * 3, FY - 42 + q * 7, FX - 8 + q * 5, FY - 40 + q * 9, SILK[3 if q % 2 else 2], 5)
    silk_foot(a, FX - 44, FX - 8, FY + 1, 3, 8)
    shadow(a, FX + 6, FY + 1, 44, 7)
    return a


def fern():
    """Canteiro octogonal com uma samambaia-gigante; seda em metade das frondes."""
    a = Art(W, H)
    cyl(a, FX - 5, FY - 36, 10, 26, WOOD, 31, 4.0, 1.4)
    for k in range(13):
        ang = -math.pi * (0.5 + (k - 6) * 0.105)
        n = 28 + (k % 3) * 4
        for t in range(n):
            u = t / n
            x = FX + math.cos(ang) * t
            y = FY - 36 + math.sin(ang) * t * 0.85 + u * u * 26
            for s in (-1, 1):
                w = int(5 * math.sin(math.pi * min(1, u + 0.12)))
                for q in range(w):
                    a.put(round(x + q * 0.4 * (1 if math.cos(ang) >= 0 else -1)), round(y + s * q), LEAF[4 if s < 0 and q < 2 else 3 if s < 0 else 2 if (t + q) % 3 else 1])
            a.put(round(x), round(y), LEAF[5 if u < 0.6 else 4])
    m = mask((52, 17), lambda pen, k: pen.polygon([(0, 3 * k), (8 * k, 0), (44 * k, 0), (52 * k, 3 * k), (52 * k, 13 * k), (44 * k, 17 * k), (8 * k, 17 * k), (0, 13 * k)], fill=255))
    fill(a, m, FX - 26, FY - 14, lambda i, j: (4.9 if j < 5 else 3.6) - i * 0.03, PALE, 32)
    for i in range(6, 46):
        for j in range(3):
            a.put(FX - 26 + i, FY - 13 + j, WOOD[1 + (h2(i, j, 4) > 0.6)])
    for i in (8, 26, 44):
        for j in range(5, 17):
            a.put(FX - 26 + i, FY - 14 + j, PALE[1])
    a.outline(INK)
    shadow(a, FX + 6, FY + 2, 33, 7)
    return a


def truss():
    """Pedaço do telhado que caiu: arco de ferro com caixilhos, vidro em alguns, encostado no chão."""
    a = Art(W, H)
    glass = (rgb("2c6a66"), rgb("4b9a8e"), rgb("bdf2dc"))
    for i in range(-40, 41):
        top = FY - 44 + int((i / 40) ** 2 * 30) + int(i * 0.10)
        for y in range(top, FY + 1):
            j = y - top
            bar = (i + 40) % 16 < 2 or j < 3 or (y - FY) % 14 == 0
            if bar:
                a.put(FX + i, y, IRON[4 if j == 0 or (i + 40) % 16 == 0 else 2 if j < 3 else 3])
                continue
            cell = ((i + 40) // 16, (y - FY) // 14)
            k = h2(cell[0], cell[1], 41)
            if k < 0.42:
                sh = (i * 1.0 + j) % 17
                a.put(FX + i, y, glass[2] if sh < 1.2 else glass[1] if sh < 5 else glass[0])
            elif k < 0.75:  # caco preso no caixilho
                lx, ly = (i + 40) % 16, (y - FY) % 14
                if lx + ly < 9 + 3 * h2(i, 1, 2) or (15 - lx) + (13 - ly) < 6:
                    a.put(FX + i, y, glass[1] if lx + ly < 5 else glass[0])
    a.outline(INK)
    for q in range(4):
        line(a, FX - 38, FY - 12 - q * 6, FX - 16 + q * 4, FY - 34 + q * 9, SILK[2], 4)
    tuft(a, FX + 30, FY + 1, 6, 42, 9)
    tuft(a, FX - 34, FY + 1, 5, 43, 7)
    shadow(a, FX + 6, FY + 1, 45, 7)
    return a


def trunk():
    """Árvore da mata que entrou pelo vidro: tronco grosso tombado, oco, com raiz e cogumelos."""
    a = Art(W, H)
    m = mask((84, 30), lambda pen, k: (pen.rectangle((8 * k, 3 * k, 74 * k, 28 * k), fill=255), pen.ellipse((62 * k, 1 * k, 84 * k, 30 * k), fill=255), pen.polygon([(0, 30 * k), (10 * k, 3 * k), (20 * k, 30 * k)], fill=255)))
    fill(a, m, FX - 42, FY - 29, lambda i, j: 4.8 - j * 0.13 - 0.7 * (math.sin(j * 1.3 + noise(i / 9, j / 3, 4) * 4) > 0.55), WOOD, 51, 0.8)
    ring = oval(18, 25)
    mp = ring.load()
    for j in range(25):
        for i in range(18):
            if mp[i, j]:
                d = math.hypot((i - 8.5) / 9, (j - 12) / 12.5)
                a.put(FX + 22 + i, FY - 27 + j, WOOD[5] if d > 0.86 else WOOD[4 if int(d * 9) % 2 else 3] if d > 0.5 else WOOD[0] if d < 0.42 else WOOD[2])
    for i in range(-36, 22):  # musgo no lombo
        d = int(5 * noise(i / 6, 1, 52) + 2)
        for j in range(d):
            a.put(FX + i, FY - 26 + j, LEAF[4 if j == 0 else 3 if j < 3 else 2])
    for x, y, s in ((-20, -10, 5), (-14, -7, 4), (6, -9, 5)):  # cogumelos orelha
        for i in range(-s, s + 1):
            for j in range(3):
                a.put(FX + x + i, FY + y + j, GOLD[4 if j == 0 else 3 if j == 1 else 2])
    a.outline(INK)
    tuft(a, FX - 38, FY + 1, 6, 53, 8)
    tuft(a, FX + 10, FY + 2, 5, 54, 7)
    for q in range(5):
        line(a, FX - 30 + q * 4, FY - 26, FX - 26 + q * 5, FY, SILK[3 if q % 2 else 2], 0)
    shadow(a, FX + 6, FY + 1, 46, 7)
    return a


def well():
    """O poço dos Slowpoke: anel de pedra, telhadinho e a cauda que pinga pendurada."""
    a = Art(W, H)
    for x in (-25, 20):
        cyl(a, FX + x, FY - 44, 5, 34, WOOD, 61)
    ring = mask((62, 24), lambda pen, k: (pen.ellipse((0, 0, 62 * k, 16 * k), fill=255), pen.rectangle((0, 8 * k, 62 * k, 15 * k), fill=255), pen.ellipse((0, 7 * k, 62 * k, 24 * k), fill=255)))
    fill(a, ring, FX - 31, FY - 21, lambda i, j: 4.6 - 3.0 * abs(i / 62 - 0.32) - (j > 14) * 0.5, PALE, 62)
    for i in range(62):
        for j in range(24):
            if ring.getpixel((i, j)) and j > 9 and ((j - 10) % 6 == 0 or (i + ((j - 10) // 6) * 6) % 12 == 0):
                a.put(FX - 31 + i, FY - 21 + j, PALE[1])
    hole = oval(50, 11)
    for j in range(11):
        for i in range(50):
            if hole.getpixel((i, j)):
                a.put(FX - 25 + i, FY - 19 + j, rgb("0b2a34") if j < 6 else rgb("2f9ab0") if (i + j) % 9 < 5 else rgb("8fe4e8"))
    roof = mask((70, 20), lambda pen, k: pen.polygon([(10 * k, 0), (60 * k, 0), (70 * k, 20 * k), (0, 20 * k)], fill=255))
    fill(a, roof, FX - 35, FY - 58, lambda i, j: 4.6 - (j % 5 == 4) * 1.8 - i * 0.02, CLAY, 63, 0.6)
    line(a, FX, FY - 38, FX, FY - 28, WOOD[4])
    for t in range(13):  # cauda cor-de-rosa com a ponta clara
        w = 3 if t < 8 else 4 - abs(t - 10)
        for i in range(-w, w + 1):
            a.put(FX + i + int(math.sin(t * 0.5) * 2), FY - 29 + t, rgb("fff0dc") if t > 8 else rgb("f49ab0") if i < 1 else rgb("c86488"))
    a.outline(INK)
    tuft(a, FX - 30, FY + 2, 5, 64, 7)
    tuft(a, FX + 28, FY + 2, 6, 65, 8)
    shadow(a, FX + 7, FY + 2, 38, 8)
    return a


def barrel():
    """Caixa-d'água com cano e regador."""
    a = Art(W, H)
    cyl(a, FX - 22, FY - 34, 28, 34, WOOD, 71, 5.0, 0.7)
    for y in (FY - 30, FY - 18, FY - 6):
        cyl(a, FX - 23, y, 30, 3, IRON, 72, 5.0)
    for i in (-15, -8, 0):
        for y in range(FY - 34, FY):
            if (y - FY) % 12 not in (6, 7, 8):
                a.put(FX + i, y, WOOD[1])
    top = oval(28, 9)
    for j in range(9):
        for i in range(28):
            if top.getpixel((i, j)):
                a.put(FX - 22 + i, FY - 38 + j, rgb("2f9ab0") if 1 < i < 26 and 1 < j < 8 else WOOD[5])
    cyl(a, FX - 6, FY - 56, 4, 20, IRON, 73)
    box(a, FX - 6, FY - 57, 14, 4, 4.4, IRON, 74)
    ball(a, FX + 13, FY - 14, 18, 15, IRON, 75, 5.6)  # regador
    line(a, FX + 30, FY - 6, FX + 38, FY - 16, IRON[4], 0, 2)
    for t in range(14):
        a.put(FX + 15 + t, FY - 15 - int(5 * math.sin(t / 13 * math.pi)), IRON[5])
    a.outline(INK)
    shadow(a, FX + 6, FY + 1, 34, 7)
    return a


def topiary():
    """Emblema do ginásio: Heracross podado em arbusto, num pedestal, já meio preso na seda."""
    a = Art(W, H)
    box(a, FX - 20, FY - 10, 40, 11, lambda i, j: (5.0 if j < 3 else 3.6) - i * 0.03, PALE, 81)
    ball(a, FX - 17, FY - 36, 34, 29, LEAF, 82, 5.0, 2.4)
    ball(a, FX - 11, FY - 47, 22, 18, LEAF, 83, 5.2, 2.4)
    for t in range(8):  # chifre bifurcado
        for i in range(3):
            a.put(FX - 1 + i, FY - 45 - t, LEAF[4 - i])
    for t in range(8):
        for s in (-1, 1):
            for i in range(2):
                a.put(FX + s * t + i, FY - 52 - t // 2, LEAF[5 - i])
    for s in (-1, 1):
        for t in range(9):
            for i in range(3):
                a.put(FX + s * (16 + t) + i, FY - 28 + abs(t - 4), LEAF[3 if i else 4])
        for q in range(4):
            a.put(FX + s * 5 + q % 2 - 1, FY - 40 + q // 2, GOLD[4])
    a.outline(INK)
    for q in range(6):
        line(a, FX - 18 + q * 2, FY - 34 + q * 4, FX + 17 - q, FY - 30 + q * 4, SILK[3 if q % 2 else 2], 4)
    silk_foot(a, FX - 26, FX + 26, FY + 1, 4, 5)
    shadow(a, FX + 6, FY + 2, 30, 7)
    return a


def lamp(frame):
    """Pote de vaga-lumes num gancho de ferro. A luz (alfa 217) anda em três quadros."""
    a = Art(W, H)
    box(a, FX - 9, FY - 5, 18, 6, lambda i, j: 4.4 - i * 0.1, PALE, 91)
    cyl(a, FX - 2, FY - 52, 4, 48, IRON, 92)
    for t in range(15):
        ang = math.pi * t / 14
        for k in range(2):
            a.put(FX + 9 - int(9 * math.cos(ang)), FY - 52 - int(7 * math.sin(ang)) + k, IRON[4 - k])
    line(a, FX + 18, FY - 52, FX + 18, FY - 47, IRON[3])
    box(a, FX + 12, FY - 47, 13, 3, 4.6, IRON, 93)
    for j in range(17):
        for i in range(17):
            if j in (0, 16) and i in (0, 1, 15, 16):
                continue
            e = i in (0, 16) or j == 16
            a.put(FX + 10 + i, FY - 44 + j, IRON[4] if e else rgb("3f6a28"), 255 if e else 217)
    rnd = random.Random(94 + frame)
    for _ in range(6):
        x, y = FX + 13 + rnd.randint(0, 10), FY - 41 + rnd.randint(0, 10)
        for dx, dy in ((0, 0), (1, 0), (0, 1), (1, 1), (-1, 0), (0, -1), (2, 1), (1, 2)):
            a.put(x + dx, y + dy, rgb("f8ffb0") if dx in (0, 1) and dy in (0, 1) else rgb("b4e84e"), 217)
    a.outline(INK)
    for _ in range(4):
        a.put(FX + rnd.randint(4, 32), FY - rnd.randint(22, 50), rgb("d8ff70"), 217)
    shadow(a, FX + 6, FY + 1, 18, 5)
    return a


def pile():
    a = Art(W, H)
    for x, y, w, h, s in ((-30, -26, 20, 26, 3), (12, -28, 21, 28, 6), (-12, -36, 24, 35, 5), (-19, -15, 17, 17, 8), (4, -14, 16, 17, 9)):
        cocoon_body(a, FX + x, FY + y, w, h, s)
    a.outline(INK)
    silk_foot(a, FX - 40, FX + 40, FY + 1, 5, 8)
    shadow(a, FX + 5, FY + 2, 42, 7)
    return a


def sign():
    """Quadro do ginásio: puxar, mirar, soltar, em três desenhos."""
    a = Art(W, H)
    for x in (-34, 29):
        cyl(a, FX + x, FY - 50, 5, 50, WOOD, 101)
    box(a, FX - 41, FY - 54, 82, 36, lambda i, j: 4.6 - (j in (0, 35)) * 2.6, WOOD, 102)
    paper, ink = rgb("e8e2c4"), rgb("2a3a3a")
    for n in range(3):
        x0, y0 = FX - 39 + n * 27, FY - 52
        for j in range(32):
            for i in range(24):
                a.put(x0 + i, y0 + j, paper if (i + j * 3 + n) % 29 else rgb("cfc8a4"))
        put = lambda i, j, c: a.put(x0 + i, y0 + j, c)
        web = 9
        for i in range(2, 22):  # a teia, puxada nos dois primeiros quadros
            dip = 0 if n == 2 else int((9 if n == 1 else 5) * (1 - abs(i - 11.5) / 10))
            put(i, web + dip, VIO[2]); put(i, web + dip + 1, VIO[2])
        for j in range(6):
            for i in (1, 2, 21, 22):
                put(i, web - 3 + j, rgb("2f6a5c"))
        cy = [18, 22, 4][n]
        for j in range(-3, 4):  # o corredor
            for i in range(-3, 4):
                if i * i + j * j < 11:
                    put(11 + i, cy + j, rgb("e2703a"))
        if n == 0:
            for t in range(5):
                put(11, 24 + t, ink); put(12, 24 + t, ink)
            for t in range(4):
                put(11 - t, 28 - t, ink); put(12 + t, 28 - t, ink)
        elif n == 1:
            for t in range(0, 8, 3):
                put(11, 6 - t + 2, ink); put(12, 6 - t + 2, ink)
            for t in range(4):
                put(11 - t, 1 + t, ink); put(12 + t, 1 + t, ink)
        else:
            for k in (-6, 0, 6):
                for t in range(8 + (k == 0) * 6):
                    put(11 + k, 13 + t, ink if t % 4 else paper)
    a.outline(INK)
    silk_foot(a, FX - 42, FX - 18, FY + 1, 6, 5)
    shadow(a, FX + 6, FY + 1, 44, 6)
    return a


def low(kind):
    a = Art(W, H)
    rnd = random.Random(kind)
    if kind in ("shards", "shards2"):
        for _ in range(15 if kind == "shards" else 9):
            x, y, r = FX + rnd.randint(-30, 30), FY + rnd.randint(-13, 10), rnd.randint(2, 6)
            t0 = rnd.random() * 6
            pts = [(x + r * math.cos(t0 + t), y + r * 0.7 * math.sin(t0 + t)) for t in (0, 1.7 + rnd.random(), 3.9)]
            m = mask((W, H), lambda pen, k: pen.polygon([(q[0] * k, q[1] * k) for q in pts], fill=255), 4).load()
            for j in range(y - 7, y + 8):
                for i in range(x - 7, x + 8):
                    if m[i, j]:
                        up = not m[i, j - 1]
                        a.put(i, j, rgb("e6fff4") if up else rgb("7cc4b4") if (i + j) % 5 else rgb("a8e4d2"))
                    elif m[i, j - 1] and a.px[i, j][3] == 0:
                        a.put(i, j, rgb("142224"), 120)
    elif kind in ("rug", "rug2"):  # seda fosca no chão: fios soltos, sem postes nem orvalho
        for y in range(-17, 18):
            for x in range(-40, 41):
                d = math.hypot(x / 40, y / 17) + (noise((x + 60) / 9, (y + 40) / 6, 111 + len(kind)) - 0.5) * 0.7
                if d < 0.94 and bayer(x + 100, y + 100) > (d - 0.42) * 1.7:
                    v = 1.5 + 1.0 * (math.sin(x * 0.55 + y * 1.4 + 4 * noise((x + 60) / 14, y / 8 + 9, 112)) > 0.5)
                    a.put(FX + x, FY + y, SILK[int(v)], 235)
    elif kind == "pots":
        for x, y, w in ((-20, -2, 14), (14, 3, 12)):
            pot(a, FX + x, FY + y, w, 9, x + 50)
        for _ in range(10):
            x, y = FX + rnd.randint(-28, 28), FY + rnd.randint(-8, 9)
            for i in range(rnd.randint(2, 4)):
                a.put(x + i, y, CLAY[4]); a.put(x + i, y + 1, CLAY[2])
        for i in range(-14, 12):
            for j in range(3):
                if h2(i + 20, j, 7) > 0.4:
                    a.put(FX + i, FY + 3 + j, WOOD[1 + (j == 0)])
        a.outline(INK)
    elif kind == "leaves":
        for _ in range(26):
            leaf(a, FX + rnd.randint(-32, 28), FY + rnd.randint(-13, 11), rnd.random() * 6.28, rnd.randint(4, 8), [LEAF, LEAF, GOLD][rnd.randint(0, 2)], rnd.choice((3, 4)))
    elif kind == "puddle":  # poça de orvalho com o céu refletido
        for y in range(-13, 14):
            for x in range(-32, 33):
                d = math.hypot(x / 32, y / 13) + (noise((x + 60) / 9, (y + 30) / 6, 121) - 0.5) * 0.55
                if d < 0.80:
                    v = noise((x + 40) / 13, (y + 20) / 4, 122)
                    a.put(FX + x, FY + y, rgb("1c4a4c") if d > 0.72 else rgb("bff4dc") if v > 0.70 else rgb("4c9c92") if v > 0.5 else rgb("2f7470"), 240)
                elif d < 0.88 and bayer(x + 100, y + 100) > 0.4:
                    a.put(FX + x, FY + y, PALE[1], 200)
    elif kind == "hose":
        for t in range(260):
            u = t / 260
            x = FX - 34 + u * 66
            y = FY + math.sin(u * 13) * 9 * (0.5 + u * 0.5)
            a.put(round(x), round(y), rgb("c8582c")); a.put(round(x), round(y) + 1, rgb("8a3418")); a.put(round(x), round(y) + 2, INK, 110)
    elif kind == "grate":  # ralo de ferro
        for y in range(-13, 14):
            for x in range(-26, 27):
                e = abs(x) > 23 or abs(y) > 10
                a.put(FX + x, FY + y, IRON[4 if y == -13 or x == -26 else 3] if e else IRON[3] if (x + 26) % 6 < 2 else IRON[0])
        tuft(a, FX + 21, FY + 12, 4, 131, 6)
    elif kind == "pane":  # caixilho caído, chato
        for y in range(-16, 17):
            for x in range(-34, 35):
                lx = x + y * 0.35
                if abs(lx) > 28:
                    continue
                bar = abs(lx) > 25.5 or abs(y) > 13 or abs(lx) < 1.6 or y == 0
                if bar:
                    a.put(FX + x, FY + y, IRON[4 if y < -13 or lx < -26 else 2])
                elif h2(int(lx > 0), int(y > 0), 143) > 0.35 and (lx + y) % 27 > 3:
                    a.put(FX + x, FY + y, rgb("bdf2dc") if (x + y) % 19 < 2 else rgb("3f857c"), 205)
        a.outline(INK, 10 ** 6)
    elif kind == "vine":
        for q in range(3):
            y = FY - 8 + q * 8
            for t in range(66):
                x = FX - 33 + t
                yy = round(y + math.sin(t * 0.16 + q * 2) * 4)
                a.put(x, yy, LEAF[2]); a.put(x, yy + 1, LEAF[1])
                if t % 7 == 3:
                    leaf(a, x, yy, (-1 if (t // 7) % 2 else 1) * 1.1, 6, LEAF, 4)
    elif kind == "moss":
        for y in range(-14, 15):
            for x in range(-34, 35):
                d = math.hypot(x / 34, y / 14) + (noise((x + 60) / 7, (y + 30) / 5, 151) - 0.5) * 0.8
                if d < 0.86 and bayer(x + 100, y + 100) > (d - 0.6) * 3:
                    v = 2 + 2.2 * noise((x + 50) / 4, (y + 40) / 3, 152)
                    a.put(FX + x, FY + y, LEAF[max(1, min(4, int(v)))])
    elif kind == "husk":  # casca de ovo de inseto, aberta
        for x, y, s in ((-16, -3, 1), (6, 3, 2), (20, -5, 3)):
            m = oval(17, 11).load()
            for j in range(11):
                for i in range(17):
                    if m[i, j]:
                        inn = math.hypot((i - 9) / 6, (j - 5) / 3) < 1
                        a.put(FX + x - 8 + i, FY + y - 5 + j, COCO[1] if inn else COCO[4 if j < 5 else 2])
        a.outline(INK)
        shadow(a, FX + 3, FY + 1, 30, 8)
    return a


LOWS = ("shards", "rug", "pots", "leaves", "puddle", "hose", "grate", "pane", "vine", "moss", "husk", "rug2")
ORDER = [post, cocoon, lambda: cocoon("ripe", 1), lambda: cocoon("open", 1),
    table, shelf, fern, truss,
    trunk, well, barrel, topiary,
    lambda: lamp(0), lambda: lamp(1), lambda: lamp(2), pile,
    sign] + [lambda k=k: low(k) for k in LOWS]


def paint_pieces():
    rows = (len(ORDER) + 3) // 4
    out = Image.new("RGBA", (W * 4, H * rows), (0, 0, 0, 0))
    for i, f in enumerate(ORDER):
        out.paste(f().im, (i % 4 * W, i // 4 * H))
    out.save(f"{MAPS}/azalea.png")


def paint_loose():
    """Casulo solto (bola de seda) em 4 quadros de rolamento, 32 × 32, com o pé em (16, 26)."""
    out = Image.new("RGBA", (128, 32), (0, 0, 0, 0))
    for f in range(4):
        a = Art(32, 32)
        m = oval(24, 23).load()
        for j in range(23):
            for i in range(24):
                if m[i, j]:
                    ang = f * math.pi / 4
                    u, v = (i - 11.5) * math.cos(ang) + (j - 11) * math.sin(ang), -(i - 11.5) * math.sin(ang) + (j - 11) * math.cos(ang)
                    t = 5.0 - 4.6 * math.hypot(i / 24 - 0.36, j / 23 - 0.28) ** 1.15 + 0.8 * (math.sin(v * 1.2 + u * u * 0.05) > 0.4) - 0.9 * (math.sin(v * 1.2 + u * u * 0.05) < -0.75)
                    c = COCO[max(1, min(5, int(round(t + (bayer(i, j) - 0.5) * 0.6))))]
                    if abs(v) < 2.2:
                        c = VIO[max(1, min(4, int(round(t))))]
                    a.put(4 + i, 4 + j, c)
        a.outline(INK)
        a.shadow(18, 26, 14, 4, 112)
        out.paste(a.im, (f * 32, 0))
    out.save(f"{MAPS}/azalea_loose.png")


def pointy(size, pts):
    return mask(size, lambda pen, k: pen.polygon([(x * k, y * k) for x, y in pts], fill=255))


CELL = 48


def turned(draw, frames, size=CELL, ss=6):
    """`draw(pen, k, cx, cy)` em cores numa tela grande, girada em `frames` passos e reduzida sem borrão."""
    big = Image.new("RGBA", (size * ss, size * ss), (0, 0, 0, 0))
    draw(ImageDraw.Draw(big), ss, size / 2, size / 2)
    out = []
    for f in range(frames):
        im = big.rotate(-360.0 * f / frames, resample=Image.Resampling.NEAREST)
        small = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        src, dst = im.load(), small.load()
        for y in range(size):
            for x in range(size):
                got = {}
                for j in range(0, ss, 2):
                    for i in range(0, ss, 2):
                        c = src[x * ss + i, y * ss + j]
                        got[c] = got.get(c, 0) + 1
                dst[x, y] = max(got, key=got.get)
        a = Art(size, size)
        a.im, a.px = small, small.load()
        a.outline(INK)
        out.append(a.im)
    return out


def glove(pen, k, cx, cy):
    """Punho enluvado do Ledian, soco para a direita."""
    e = lambda x0, y0, x1, y1, c: pen.ellipse(((cx + x0) * k, (cy + y0) * k, (cx + x1) * k, (cy + y1) * k), fill=c)
    r = lambda x0, y0, x1, y1, c: pen.rectangle(((cx + x0) * k, (cy + y0) * k, (cx + x1) * k, (cy + y1) * k), fill=c)
    r(-20, -6, -8, 6, SILK[3]); r(-20, 2, -8, 6, SILK[2]); r(-11, -9, -6, 9, GOLD[3])
    e(-8, -13, 17, 13, SILK[4]); e(-6, -2, 16, 13, SILK[3])
    for y in (-11, -5, 1, 7):
        e(8, y - 1, 20, y + 6, SILK[2]); e(8, y - 1, 19, y + 4, SILK[5])
    e(-4, 2, 9, 12, SILK[2]); e(-4, 1, 8, 9, SILK[5])


def star(pen, k, cx, cy):
    for r, c in ((19, GOLD[2]), (15, GOLD[4]), (8, GOLD[5])):
        pen.polygon([((cx + (r if i % 2 == 0 else r * 0.46) * math.cos(i * math.pi / 5)) * k, (cy + (r if i % 2 == 0 else r * 0.46) * math.sin(i * math.pi / 5)) * k) for i in range(10)], fill=c)


def blade(pen, k, cx, cy):
    """Lâmina da dança: foice de aço com fio branco e cabo vermelho."""
    pts = [(cx + 20 * math.cos(t), cy + 20 * math.sin(t)) for t in [math.radians(d) for d in range(-120, 41, 8)]]
    inn = [(cx + 5 + 13 * math.cos(t), cy + 5 + 13 * math.sin(t)) for t in [math.radians(d) for d in range(40, -121, -8)]]
    pen.polygon([(x * k, y * k) for x, y in pts + inn], fill=SILK[3])
    mid = [(cx + 1.5 + 17.5 * math.cos(t), cy + 1.5 + 17.5 * math.sin(t)) for t in [math.radians(d) for d in range(40, -121, -8)]]
    pen.polygon([(x * k, y * k) for x, y in pts + mid], fill=SILK[5])
    pen.ellipse(((cx + 9) * k, (cy + 9) * k, (cx + 16) * k, (cy + 16) * k), fill=RED[3])
    pen.ellipse(((cx + 10) * k, (cy + 10) * k, (cx + 13) * k, (cy + 13) * k), fill=RED[4])


def horns(pen, k, cx, cy):
    """Os dois chifres do Pinsir, abertos para a direita, com espinhos para dentro."""
    for s in (-1, 1):
        out = [(cx - 20 + 40 * t, cy + s * (8 + 13 * math.sin(math.pi * min(1, t * 1.15)) - 6 * t)) for t in [i / 14 for i in range(15)]]
        inn = [(cx - 20 + 40 * t, cy + s * (2 + 11 * math.sin(math.pi * min(1, t * 1.15)) - 0 * t)) for t in [i / 14 for i in range(14, -1, -1)]]
        pen.polygon([(x * k, y * k) for x, y in out + inn], fill=COCO[4])
        mid = [(x, y + (cy + s * 4 - y) * 0.16) for x, y in out]
        pen.polygon([(x * k, y * k) for x, y in mid + inn], fill=COCO[3])
        for x in (-8, 1, 10):
            pen.polygon([((cx + x - 3) * k, (cy + s * 13) * k), ((cx + x + 3) * k, (cy + s * 13) * k), ((cx + x) * k, (cy + s * 5) * k)], fill=COCO[5])


def paint_moves():
    """Motivos dos golpes, células de 48 × 48 (azalea_moves.gd): 0 punho ×8, 1 estrela ×4 (giro de 72°) + ferrão ×3, 2 lâmina ×8,
    3 tora ×4 + pata ×3, 4 chifres ×8. À parte: jaw.png (chifre do Pinsir, 56 × 88), slash.png (corte em diagonal, 2 fases) e orb.png (teia)."""
    out = Image.new("RGBA", (CELL * 8, CELL * 5), (0, 0, 0, 0))
    for f, im in enumerate(turned(glove, 8)):
        out.paste(im, (f * CELL, 0))
    for f, im in enumerate(turned(star, 20)[:4]):
        out.paste(im, (f * CELL, CELL))
    for f, im in enumerate(turned(blade, 8)):
        out.paste(im, (f * CELL, CELL * 2))
    for f, im in enumerate(turned(horns, 8)):
        out.paste(im, (f * CELL, CELL * 4))
    for f in range(3):  # ferrão que sai do chão
        a = Art(CELL, CELL)
        tall = (14, 30, 38)[f]
        m = pointy((18, tall), [(9, 0), (14, tall * 0.55), (17, tall), (1, tall), (4, tall * 0.55)])
        fill(a, m, 15, 42 - tall, lambda i, j: 5.2 - abs(i - 6) * 0.42 - (j > tall - 5) * 1.2, VIO, 160 + f, 0.4)
        for y in range(42 - tall + 6, 42, 7):
            for i in range(18):
                if a.solid(15 + i, y):
                    a.put(15 + i, y, GOLD[3 if i < 9 else 2])
        a.outline(INK)
        for x in range(8, 41):  # terra levantada
            h = int(4 * (0.4 + 0.6 * h2(x, f, 9)) * math.sin((x - 8) / 33 * math.pi))
            for y in range(42 - h, 44):
                a.put(x, y, PALE[3 if y == 42 - h else 1])
        out.paste(a.im, ((4 + f) * CELL, CELL))
    for f in range(4):  # tora rolando (deitada na horizontal)
        a = Art(CELL, CELL)
        for i in range(44):
            for j in range(18):
                v = j + f * 4.5
                t = 4.9 - 3.6 * abs(j / 18 - 0.25) + (0.5 if math.sin(v * 1.4) > 0 else -0.6) + (noise(i / 6, v / 2, 171) - 0.5)
                a.put(2 + i, 15 + j, WOOD[max(1, min(5, int(round(t))))])
        for s in (0, 38):
            for j in range(18):
                for i in range(8):
                    d = math.hypot((i - 3.5) / 4, (j - 8.5) / 9)
                    if d < 1:
                        a.put(1 + s + i, 15 + j, WOOD[5 if d > 0.75 else 4 if int(d * 8) % 2 else 2])
        a.outline(INK)
        out.paste(a.im, (f * CELL, CELL * 3))
    for f in range(3):  # pata do Ariados que crava
        a = Art(CELL, CELL)
        up = (22, 8, 0)[f]
        for t in range(38):
            y = 42 - t - up
            w = 1 + min(5, t // 5)
            for i in range(-w, w + 1):
                if 0 <= y:
                    a.put(24 + i + (t * t) // 220, y, (GOLD if (t // 7) % 2 == 0 else VIO)[max(1, 4 - (i + w) // 2)])
        a.outline(INK)
        out.paste(a.im, ((4 + f) * CELL, CELL * 3))
    out.save(f"{ARENA}/moves.png")

    # Chifre do Pinsir (esquerdo; o direito é espelho): curvo, com espinhos para dentro.
    a = Art(56, 88)
    pts_o = [(6 + 40 * (1 - math.sin(t)) * 0.9, 44 - 42 * math.cos(t)) for t in [math.pi * i / 24 for i in range(25)]]
    pts_i = [(24 + 26 * (1 - math.sin(t)), 44 - 32 * math.cos(t)) for t in [math.pi * i / 24 for i in range(24, -1, -1)]]
    m = pointy((56, 88), pts_o + pts_i)
    for y0, s in ((22, 1), (36, 1), (52, 1), (66, 1)):
        sp = pointy((56, 88), [(16, y0 - 5), (40, y0), (16, y0 + 5)])
        m.paste(255, (0, 0), sp)
    fill(a, m, 0, 0, lambda i, j: 5.2 - i * 0.075 - (abs(j - 44) / 44) * 0.8, COCO, 180, 0.7)
    a.outline(INK)
    a.im.save(f"{ARENA}/jaw.png")

    # Corte da tesoura: crescente em diagonal, para cima (\\) — o outro é espelho. Fases: cheio e se desfazendo.
    size = 200
    out = Image.new("RGBA", (size * 2, size), (0, 0, 0, 0))
    for f in range(2):
        a = Art(size, size)
        for y in range(size):
            for x in range(size):
                u, v = (x + y) / 2 / size, (x - y) / math.sqrt(2)
                bow = 9 * math.sin(math.pi * u) - 4
                w = 8.5 * math.sin(math.pi * min(1, max(0, (u - 0.02) / 0.96))) ** 0.75
                d = v - bow
                if abs(d) >= w:
                    continue
                if f == 1 and (abs(d) > w * 0.55 or noise((x + y) / 14, v / 2 + 20, 190) > 0.62):
                    continue
                k = d / w
                a.put(x, y, SILK[5] if -0.55 < k < 0.25 else RED[4] if k <= -0.55 else RED[3] if k < 0.7 else RED[2])
        a.outline(RED[1])
        out.paste(a.im, (f * size, 0))
    out.save(f"{ARENA}/slash.png")

    # Teia do Ariados: fios onde fere (AzaleaMoves.ORB_*). Frame 0: risco pontilhado; 1: fio esticado com orvalho roxo.
    r = 112
    out = Image.new("RGBA", (r * 4, r * 2), (0, 0, 0, 0))
    for f in range(2):
        a = Art(r * 2, r * 2)
        for y in range(r * 2):
            for x in range(r * 2):
                dx, dy = x - r + 0.5, y - r + 0.5
                d = math.hypot(dx, dy)
                if d > r - 2:
                    continue
                ang = math.atan2(dy, dx)
                sector = (ang / (math.pi / 4)) % 1.0
                spoke = min(sector, 1 - sector) * (math.pi / 4) * d
                mid = (sector - 0.5) * math.pi / 4
                # Cada anel é uma corda reta entre raios.
                ring = min(abs(d * math.cos(mid) - q) for q in (56, 100))
                n = min(spoke, ring)
                if f == 0:
                    if n < 2.1 and (int(d if spoke < ring else (ang + 4) * 30) // 5) % 2:
                        a.put(x, y, VIO[4] if n < 1.1 else VIO[1])
                elif n < 1.6:
                    a.put(x, y, SILK[5])
                elif n < 3.0:
                    a.put(x, y, VIO[3])
                elif n < 4.0:
                    a.put(x, y, VIO[1])
        out.paste(a.im, (f * r * 2, 0))
    out.save(f"{ARENA}/orb.png")


def paint_arena():
    # Poste: inteiro e com a teia cortada. Célula 64 × 88, pé em (32, 80); área sólida de 32 × 32.
    out = Image.new("RGBA", (128, 88), (0, 0, 0, 0))
    src = post().im
    for f in range(2):
        im = Image.new("RGBA", (64, 88), (0, 0, 0, 0))
        a = Art(64, 88)
        fill(a, mask((36, 32), poly(("e", (0, 0, 36, 32)))), 14, 49, lambda i, j: (4.6 if j < 20 else 3.0) - i * 0.03, PALE, 201)
        for i in range(36):
            for j in range(3):
                if a.solid(14 + i, 71 + j):
                    a.put(14 + i, 71 + j, CLAY[3 if j == 0 else 2])
        a.outline(INK)
        a.shadow(40, 76, 24, 8, 112)
        im.alpha_composite(a.im)
        im.alpha_composite(src.crop((16, 0, 80, 80)), (0, 12))
        if f:
            px = im.load()
            for y in range(88):
                for x in range(64):
                    c = px[x, y][:3]
                    if px[x, y][3] > 200 and (c in SILK or c in VIO):
                        px[x, y] = tuple(int(v * 0.55) for v in c) + (255,)
        out.paste(im, (f * 64, 0))
    out.save(f"{ARENA}/post.png")
    # Tronco onde o Scizor se quebra: célula 144 × 112, pé em (72, 100), sólido 96 × 32 (6 × 2 tiles). Inteiro e rachado.
    out = Image.new("RGBA", (288, 112), (0, 0, 0, 0))
    for f in range(2):
        a = Art(144, 112)
        m = mask((104, 78), lambda pen, k: pen.polygon([(x * k, y * k) for x, y in ((0, 78), (12, 58), (18, 20), (24, 4), (34, 9), (44, 0), (56, 7), (68, 2), (80, 8), (86, 22), (92, 58), (104, 78))], fill=255))
        fill(a, m, 20, 22, lambda i, j: 5.0 - 3.4 * abs(i / 104 - 0.32) - 1.1 * (math.sin(i * 0.75 + noise(i / 5, j / 14, 210) * 5) > 0.5), WOOD, 211, 0.9)
        for j in range(34):  # oco em forma de porta, com seda
            w = int(13 * math.sqrt(1 - (1 - min(1, j / 17)) ** 2))
            for i in range(-w, w + 1):
                a.put(72 + i, 64 + j, WOOD[0] if abs(i) < w - 2 else WOOD[5 if i < 0 else 1])
        for q in range(6):
            line(a, 60 + q, 68 + q * 4, 84, 66 + q * 5, SILK[3 if q % 2 else 2], 3)
        for i in range(-46, 47):  # musgo na borda de cima
            top = next((y for y in range(112) if a.solid(72 + i, y)), None)
            if top is not None:
                for j in range(int(3 + 6 * noise(i / 5 + 20, 3, 212))):
                    a.put(72 + i, top + j, LEAF[5 if j == 0 else 4 if j < 3 else 3 if j < 5 else 2])
        ty = 48  # alvo talhado: anéis claros
        for j in range(-13, 14):
            for i in range(-14, 15):
                d = math.hypot(i / 14, j / 13)
                if d < 1:
                    a.put(72 + i, ty + j, (RED[3] if int(d * 3.5) % 2 == 0 else COCO[4]))
        if f:
            for s in range(5):
                x, y = 72 + (s - 2) * 3, 38
                for _ in range(46):
                    a.put(int(x), y, WOOD[0]); a.put(int(x) + 1, y, WOOD[0]); a.put(int(x) + 2, y, WOOD[5])
                    x += (s - 2) * 0.35 + (h2(y, s, 5) - 0.5) * 3
                    y += 1
        a.outline(INK)
        silk = Art(144, 112)
        silk_foot(a, 22, 60, 100, 7, 7)
        tuft(a, 112, 101, 7, 214, 10)
        tuft(a, 26, 101, 5, 215, 8)
        a.shadow(80, 101, 60, 9, 112)
        out.paste(a.im, (f * 144, 0))
    out.save(f"{ARENA}/trunk.png")
    # Emblema do piso: a Insígnia Colmeia em ladrilho (joaninha vermelha de asas pintadas dentro do hexágono).
    s = 128
    a = Art(s, s)
    for y in range(s):
        for x in range(s):
            dx, dy = x - 63.5, y - 63.5
            hexd = max(abs(dx), abs(dx) * 0.5 + abs(dy) * 0.866)
            if hexd > 60:
                continue
            n = (noise(x / 5, y / 5, 221) - 0.5) * 1.2 + (bayer(x, y) - 0.5) * 0.7
            if hexd > 55:
                c = GOLD[max(1, min(3, int(round(2.0 + n))))]
            elif hexd > 53:
                c = INK
            else:
                c = PALE[max(1, min(4, int(round(2.4 + n))))]
                d = math.hypot(dx / 36, (dy - 5) / 38)
                if d < 1.05:
                    c = INK
                if d < 1:
                    c = RED[max(1, min(3, int(round(2.3 + n - d * 0.7))))]
                    if abs(dx) < 1.5 and dy > -18:
                        c = INK
                    for px_, py_, pr in ((-17, -4, 7), (17, -4, 7), (-13, 20, 6), (13, 20, 6)):
                        if math.hypot(dx - px_, dy - py_) < pr:
                            c = INK
                    if dy < -18:
                        c = PALE[1]
                        if math.hypot(abs(dx) - 11, dy + 24) < 4.5:
                            c = PALE[4]
            if (x + y * 0) % 16 == 0 or y % 16 == 0:  # é ladrilho
                c = tuple(int(v * 0.74) for v in c)
            if noise(x / 9 + 7, y / 8, 222) > 0.80:
                continue
            a.put(x, y, c)
    a.im.save(f"{ARENA}/crest.png")


def paint_card():
    """Fundo do cartão: a rotunda de noite, cúpula de vidro quebrada, teias com orvalho nos cantos e casulos pendurados."""
    w, h = 320, 180
    a = Art(w, h)
    sky = [rgb(c) for c in ("07181c", "0c2a2c", "134240", "1f5f54", "3a8468", "76b684", "c4e6a4")]
    cx, cy = 200, 150
    for y in range(h):
        for x in range(w):
            r = math.hypot(x - cx, (y - cy) * 1.05)
            g = 4.9 - r / 42 + (noise(x / 22, y / 14, 231) - 0.5) * 1.6 + (bayer(x, y) - 0.5) * 0.9
            c = sky[max(0, min(6, int(round(g))))]
            ang = math.atan2(cy - y, x - cx)
            rib = abs(((ang / math.pi * 12) % 1.0) - 0.5) * 2
            ring = r % 46
            if y < cy:
                if (1 - rib) * math.pi / 24 * r < 1.6 or ring < 2.4:
                    c = IRON[1] if (1 - rib) * math.pi / 24 * r < 0.9 or ring < 1.2 else IRON[3]
                elif h2(int(ang / math.pi * 12 + 0.5), int(r // 46), 232) > 0.6:
                    c = tuple(min(255, int(v * 1.25) + 8) for v in c)
                    if (x + y) % 23 < 2:
                        c = tuple(min(255, v + 50) for v in c)
            else:
                k = (y - cy) / 30
                u = (x - cx) / (0.4 + k)
                c = PALE[2 if (int(u // 26) + int(k * 4)) % 2 else 1]
                if bayer(x, y) < 0.3 + abs(x - cx) / 300:
                    c = PALE[1 if c == PALE[2] else 0]
            a.put(x, y, c)
    for bx, sx in ((0, 1), (w - 1, -1)):  # teias de canto
        for k in range(7):
            ang = k / 6 * math.pi / 2
            line(a, bx, 0, bx + sx * math.cos(ang) * 96, math.sin(ang) * 96, SILK[2])
        for q in range(1, 6):
            for k in range(6):
                a0, a1, rr = k / 6 * math.pi / 2, (k + 1) / 6 * math.pi / 2, q * 17
                line(a, bx + sx * math.cos(a0) * rr, math.sin(a0) * rr, bx + sx * math.cos(a1) * rr, math.sin(a1) * rr, SILK[3 if q % 2 else 2], -0.9 * q * 0.5)
                a.put(int(bx + sx * math.cos(a0) * rr), int(math.sin(a0) * rr), rgb("a8fff0"))
    for x, y0, cw, ch, s in ((118, 26, 20, 30, 3), (284, 40, 26, 40, 5), (150, 8, 14, 22, 6)):
        line(a, x + cw // 2, 0, x + cw // 2, y0, SILK[3])
        cocoon_body(a, x, y0, cw, ch, s)
    for x in range(0, w):  # folhagem escura na frente
        t = int(8 + 14 * noise(x / 13, 2, 233) + 10 * abs(x - w / 2) / w * 2)
        for y in range(h - t, h):
            a.put(x, y, LEAF[0 if y > h - t + 3 or bayer(x, y) < 0.4 else 1])
    a.im.save(f"{ARENA}/card.png")


if __name__ == "__main__":
    jobs = {"pieces": paint_pieces, "loose": paint_loose, "arena": paint_arena, "moves": paint_moves, "card": paint_card}
    for name in sys.argv[1:] or jobs:
        jobs[name]()
        print("ok", name)
