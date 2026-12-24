#!/usr/bin/env python3
"""Arte do Terraço das Sete Cores, a arena final do Ho-Oh, e da entrada dele (plano docs/plans/2026-12-24-johto.md, "J13 (entrada e
arena)"): assets/arena/bell/top.png (regiões em BellArenaArt.R_*) e plinth.png, o estrado de laca dos sinos. O piso é do shader
(shaders/bell_floor.gdshader). Em px de arte (1 px = 2 px de mundo), luz de cima-esquerda. Só PIL.
Uso: python3 tools/paint_bell_top.py; depois godot --headless --import
"""
import math
import os
from PIL import Image
from paint_alph import Art, bayer, h2, noise, rgb
from paint_azalea import ball, box, cyl, shadow
from paint_bell import BRASS, GINKGO, GOLD, INK, LACQ, MAPLE, PAPER, STONE, bed, leaves, ramp

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "arena", "bell")
RED = ramp("3a1214 5f1c18 8c2b1f b3432a d46a3f f0a070")  # laca vermelha: só no que é da torre, fosca
HAZE = ramp("4a3550 624561 7d5870 9a6f7c b98b84 d9ac8e")  # a torre queimada, longe, na névoa da tarde
CLOUD = ramp("8f5a66 c67f68 eaa772 f6cf93")
SEVEN = [rgb(c) for c in ("f0566e", "f7924a", "f9d55a", "7fd06f", "58c8d8", "6f8cf0", "b67be8")]  # BellMoves.SEVEN
ENAMEL = [rgb(c) for c in ("b8485a", "c47a3e", "c9ab4a", "6aa860", "4aa0b0", "5a72c4", "9462bc")]


def plinth():
    """Estrado de 48 × 32 px de arte de planta (a colisão), degrau de pedra, tampo de laca vermelha com filete e cantoneiras de ouro,
    7 px de face ao sul. O sino pisa no meio; as folhas juntam no pé."""
    a = Art(64, 52)
    for y in range(32):
        for x in range(48):
            e = min(x, 47 - x, y, 31 - y)
            t = 3.1 + (noise(x / 5, y / 4, 230) - 0.5) * 0.9 + (bayer(x, y) - 0.5) * 0.6 - x * 0.012
            r = STONE
            if e < 2:
                t = 4.7 if x < 24 and y < 30 else 3.9
            elif e == 2:
                t = 1.4
            elif e == 4:
                r, t = GOLD, 3.4 if (x + y) % 7 else 2.0
            elif e > 4:
                r = RED
                t = 3.0 + (bayer(x, y) - 0.5) * 0.5 - x * 0.016 - y * 0.012 + (0.9 if e == 5 and (y < 16 and x < 40 or x < 8) else 0) + (0.8 if 9 < y - x * 0.3 < 12 else 0)
            if e in (3, 4, 5, 6) and min(x, 47 - x) < 9 and min(y, 31 - y) < 9 and min(x, 47 - x) + min(y, 31 - y) < 13:
                r, t = GOLD, 4.2 - (x > 24) * 0.9 - (y > 16) * 0.6  # cantoneira
            a.put(8 + x, 4 + y, r[max(0, min(5, int(round(t))))])
    for y in range(7):
        for x in range(48):
            stud = x % 12 == 5 and y in (2, 3)
            t = 2.6 - y * 0.25 - x * 0.012
            a.put(8 + x, 36 + y, (GOLD[4 if y == 2 else 2] if stud else (STONE if y < 2 else RED)[max(0, min(5, int(round(t if y >= 2 else 3.6 - y))))]))
    a.outline(INK)
    for x in range(4, 62):
        for y in range(30, 50):
            if not a.solid(x, y) and (x - 34) ** 2 / 28 ** 2 + (y - 41) ** 2 / 8 ** 2 < 1 and bayer(x, y) > 0.35:
                a.put(x, y, INK, 120)
    leaves(a, 6, 22, 43, 47, 9, 61)
    leaves(a, 40, 58, 43, 47, 8, 62)
    return a


def post(tall, lean=0):
    """Balaústre de laca com a cebola de ouro; o alto leva um sininho de vento com a tira de papel (`lean`: para onde o vento o leva)."""
    a = Art(32, 64)
    fx, fy = 16, 56
    top = 14 if tall else 38
    box(a, fx - 7, fy - 5, 14, 7, lambda i, j: 4.3 - i * 0.07 - (j > 1) * 1.1 - (j > 5), STONE, 301)
    cyl(a, fx - 3, top + 6, 6, fy - 5 - top - 6, RED, 302, 4.8)
    for j in (0, 1, fy - 13 - top, fy - 12 - top):
        for i in range(6):
            a.put(fx - 3 + i, top + 6 + j, GOLD[4 - i // 2])
    ball(a, fx - 4, top - 2, 8, 8, GOLD, 303, 5.4, 0.3)
    a.put(fx - 1, top - 3, GOLD[5]); a.put(fx, top - 3, GOLD[3]); a.put(fx - 1, top - 4, GOLD[4])
    if tall:
        for i in range(10):  # o braço
            a.put(fx + 3 + i, top + 10, GOLD[4]); a.put(fx + 3 + i, top + 11, GOLD[2])
        bx = fx + 11
        for j in range(3):  # o fio
            a.put(bx + (lean * j) // 6, top + 12 + j, PAPER[2])
        cx = bx + lean // 2
        for j in range(5):  # o sininho
            w = (1, 2, 2, 3, 3)[j]
            for i in range(-w, w):
                a.put(cx + i, top + 15 + j, GOLD[5 if i == -w + 1 else (4 if i < 0 else 2)])
        px = cx + lean
        for j in range(8):  # a tira de papel
            q = px + (lean * j) // 8 + (1 if lean == 0 and j > 5 else 0)
            a.put(q - 1, top + 21 + j, PAPER[5]); a.put(q, top + 21 + j, PAPER[3])
        a.put(px - 1, top + 24, RED[3])
    a.outline(INK)
    bed(a, fx - 10, fx + 11, fy + 2, 304 + tall, MAPLE if tall else GINKGO, 2)
    shadow(a, fx + 3, fy + 2, 11, 4)
    return a


def far_tower():
    """A Torre Queimada, longe: três andares de telhado partido saindo do mar de nuvens. Sem contorno forte: está na névoa."""
    a = Art(96, 112)
    cx = 46

    def tier(y, half, tall, broke, seed):
        for j in range(tall):  # corpo
            for i in range(-half + 4, half - 3):
                hole = broke and noise((cx + i) / 5, (y + j) / 6, seed) > 0.63
                if hole:
                    continue
                t = 2.7 - (i + half) / (2 * half) * 1.6 + (noise((cx + i) / 3, (y + j) / 7, seed + 1) - 0.5) * 1.2 + (bayer(cx + i, y + j) - 0.5) * 0.6
                if (i + half) % 7 == 0:
                    t -= 1.0
                a.put(cx + i, y + j, HAZE[max(0, min(4, int(round(t))))])
        for i in range(-half - 5, half + 6):  # beiral
            u = abs(i) / (half + 5)
            lift = int(round(3.5 * u ** 3))
            gone = broke and noise((cx + i) / 6, seed * 3.1, seed + 2) > 0.58 and abs(i) > 4
            for j in range(4):
                if gone and j < 3:
                    continue
                t = 3.6 - j * 0.9 - (i + half) / (2 * half) * 1.0 + (bayer(cx + i, y + j) - 0.5) * 0.5
                a.put(cx + i, y - 4 + j - lift, HAZE[max(0, min(5, int(round(t))))])

    tier(74, 30, 34, False, 11)
    tier(48, 24, 24, True, 12)
    tier(26, 17, 20, True, 13)
    for i, top in ((-13, 12), (-4, 4), (6, 9), (12, 17)):  # o que sobrou do telhado: vigas e pontas
        for j in range(top, 26):
            a.put(cx + i, j, HAZE[1 if (i + j) % 5 else 0]); a.put(cx + i + 1, j, HAZE[2])
    for q in range(15):
        a.put(cx - 4 + q, 4 + q // 2, HAZE[1]); a.put(cx - 4 + q, 5 + q // 2, HAZE[0])
    for wx, wy in WINDOWS:  # as janelas onde as bestas acordam
        for i in range(3):
            for j in range(4):
                a.put(wx + i, wy + j, HAZE[0])
    for y in range(80, 112):  # um banco de nuvens cobre o pé; a beira some em pontilhado sobre as nuvens do céu
        for x in range(96):
            n = noise(x / 13, y / 5, 21) * 0.7 + noise(x / 5, y / 3, 22) * 0.3
            d = ((x - 48) / 47) ** 2 + ((y - 99) / 12.5) ** 2 + (n - 0.5) * 0.7
            if d < 0.78 + (bayer(x, y) - 0.5) * 0.3:
                a.put(x, y, CLOUD[max(0, min(3, int(1.4 + n * 3.2 - (y - 88) / 16 + (bayer(x, y) - 0.5) * 0.8)))])
    return a


WINDOWS = [(34, 58), (50, 82), (58, 34)]  # px de arte na célula da torre: raio, brasa, cristal (BellArenaArt.FAR_WINDOWS)


def wing(k):
    """A Asa Arco-Íris: pena curva com as sete cores ao longo, raque clara. Quatro quadros de balanço na queda."""
    a = Art(32, 32)
    ang = math.radians((-52, -18, 18, 52)[k]) + math.pi / 2
    for t in range(52):
        u = t / 51
        bend = math.sin(u * math.pi) * 3.0 * (1 if k < 2 else -1)
        x = 16 + math.cos(ang) * (u - 0.5) * 25 + math.cos(ang + math.pi / 2) * bend
        y = 16 + math.sin(ang) * (u - 0.5) * 25 + math.sin(ang + math.pi / 2) * bend
        w = 4.6 * math.sin(math.pi * min(1.0, 0.1 + u * 0.95)) ** 0.7 if u > 0.16 else 0.6
        nx, ny = math.cos(ang + math.pi / 2), math.sin(ang + math.pi / 2)
        for q in range(-int(round(w)), int(round(w)) + 1):
            c = SEVEN[min(6, int((1 - u) * 7.4))] if u > 0.16 else PAPER[4]
            if q == 0:
                c = PAPER[5]
            elif abs(q) >= round(w) and w > 1.5:
                c = tuple(int(v * 0.72) for v in c)
            a.put(int(round(x + nx * q)), int(round(y + ny * q)), c)
    a.outline(rgb("241420"))
    return a


LEAF = [("..#..", "#.#.#", "#####", ".###.", "..#.."), (".#...", ".##.#", "####.", ".###.", "...#."), ("..#..", ".###.", "#####", "#.#.#", "..#.."), (".#...", ".###.", ".####", "#.##.", "...#.")]
FAN = [(".###.", "#####", ".###.", "..#.."), ("..##.", ".###.", "####.", "...#."), ("..#..", ".###.", "#####", ".###."), (".#...", ".####", ".###.", ".##..")]


def leaf(k):
    a = Art(8, 8)
    rows, r = (LEAF[k], MAPLE) if k < 4 else (FAN[k - 4], GINKGO)
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch == "#":
                a.put(1 + x, 1 + y, r[4 if x + y < 3 else (3 if x + y < 6 else 2)])
    return a


def spark(k):
    a = Art(8, 8)
    for d in range(-k, k + 1):
        a.put(4 + d, 4, PAPER[5]); a.put(4, 4 + d, PAPER[5])
    if k > 1:
        for s in (-1, 1):
            for q in (-1, 1):
                a.put(4 + s, 4 + q, GOLD[4])
    return a


def far_bird(f):
    """Ele, longe: um risco de ouro com o corpo vermelho. Dois quadros de asa."""
    a = Art(24, 16)
    for i in range(8):
        y = 8 - (i * 5) // 8 if f == 0 else 8 + (i * 3) // 8
        for s in (-1, 1):
            a.put(12 + s * (i + 1), y, GOLD[5 if i < 6 else 4]); a.put(12 + s * (i + 1), y + 1, GOLD[3])
    for i, j, c in ((0, 0, "e0523a"), (-1, 0, "e0523a"), (0, 1, "c23a2e"), (-1, 1, "c23a2e"), (0, -1, "f0cb62"), (-1, 2, "7fd06f"), (0, 2, "f9d55a"), (-1, 3, "f0cb62")):
        a.put(12 + i, 8 + j, rgb(c))
    return a


BEAST = [ramp("5a2f7a f0c838 fff2a0"), ramp("7a6a66 a5452c f2ead8"), ramp("7a4aa8 4aa4d8 f4fbff")]  # juba, corpo, luz


def far_beast(k, f):
    """As três bestas, longe, correndo sobre as nuvens: corpo na cor, juba, e a luz que as marca. Dois quadros de galope."""
    a = Art(16, 12)
    mane, body, light = BEAST[k]
    for x in range(3, 12):
        for y in (5, 6, 7):
            if (x, y) not in ((3, 5), (11, 7)):
                a.put(x, y, body)
    for x, y in ((11, 4), (12, 4), (12, 5), (13, 5), (12, 6)):  # cabeça
        a.put(x, y, body)
    for x, y in ((5, 4), (6, 4), (7, 3), (8, 4), (9, 3), (10, 4)):  # juba
        a.put(x, y, mane)
    a.put(13, 4, light)
    for x, y in (((2, 4), (1, 3), (0, 3)) if k != 2 else ((2, 5), (1, 4), (0, 5), (1, 6))):  # cauda
        a.put(x, y, light if k != 1 else mane)
    legs = ((2, 8), (1, 9), (5, 8), (10, 8), (13, 8), (14, 9)) if f == 0 else ((4, 8), (5, 9), (6, 8), (9, 8), (10, 9), (11, 8))
    for x, y in legs:
        a.put(x, y, body)
    a.outline(rgb("2a1c30"))
    return a


def medal(lit):
    """O sol de bronze do meio do terraço: raio 30. Aceso (fase final e depois da Asa), o ouro vivo e as sete cores nas pontas."""
    a = Art(64, 64)
    r = GOLD if lit else BRASS
    for y in range(64):
        for x in range(64):
            px, py = x + 0.5 - 32, y + 0.5 - 32
            d = math.hypot(px, py)
            if d > 30:
                continue
            ang = math.atan2(py, px)
            t = 2.4 - (px + py) * 0.022 + (bayer(x, y) - 0.5) * 0.7 + (noise(x / 5, y / 5, 71) - 0.5) * 0.7
            c = None
            if d > 26.5:
                c = r[max(1, min(5, int(round(t + 1.0 - (d > 29) * 1.6 + (0.9 if d < 27.6 and px + py < 0 else 0)))))]
                if int((ang + math.pi) / math.tau * 28) % 2 == 0 and 27.5 < d < 29:
                    c = r[1]
            elif d < 7.5:
                c = r[max(2, min(5, int(round(4.6 - math.hypot(px + 2.2, py + 2.2) * 0.42 + (bayer(x, y) - 0.5) * 0.6))))]
                if d > 6.4:
                    c = r[1]
            else:
                fan = (ang + math.pi) / math.tau * 14
                idx = int(fan)
                off = (fan - idx - 0.5) * math.tau / 14 * d
                long_one = idx % 2 == 0
                tip = 24.5 if long_one else 18.5
                w = min((d - 6.5) * 0.42, math.sqrt(max(tip - d, 0)) * 1.35)
                if d < tip and abs(off) < w:
                    c = r[max(1, min(5, int(round(t + 0.9 + (0.7 if off < 0 else -0.6)))))]
                    if abs(off) > w - 0.9:
                        c = r[1]
                    if lit and long_one and d > tip - 6.5 and abs(off) < w - 0.9:
                        c = SEVEN[idx // 2]
                    elif long_one and d > tip - 6.5 and abs(off) < w - 0.9:
                        c = ENAMEL[idx // 2]
                else:
                    c = LACQ[max(0, min(2, int(round(1.0 + (noise(x / 4, y / 4, 72) - 0.5) * 1.6 + (bayer(x, y) - 0.5) * 0.8))))]
            a.put(x, y, c)
    a.outline(INK)
    return a


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    sheet = Image.new("RGBA", (224, 192))
    for i, art in enumerate((post(True, 0), post(True, -3), post(True, 3), post(False))):
        sheet.paste(art.im, (i * 32, 0))
    sheet.paste(far_tower().im, (128, 0))
    for k in range(4):
        sheet.paste(wing(k).im, (k * 32, 64))
    for k in range(8):
        sheet.paste(leaf(k).im, (k * 8, 96))
    for k in range(4):
        sheet.paste(spark(k).im, (k * 8, 104))
    for f in range(2):
        sheet.paste(far_bird(f).im, (64 + f * 24, 96))
    for k in range(3):
        for f in range(2):
            sheet.paste(far_beast(k, f).im, ((k * 2 + f) * 16, 112))
    for k in range(2):
        sheet.paste(medal(k == 1).im, (k * 64, 128))
    sheet.save(f"{OUT}/top.png", optimize=True)
    plinth().im.save(f"{OUT}/plinth.png", optimize=True)
    print("top.png", sheet.size)
