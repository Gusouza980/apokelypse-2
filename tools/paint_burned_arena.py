#!/usr/bin/env python3
"""Arte da arena final da Torre Queimada, o Topo sem Teto (plano docs/plans/2026-12-24-johto.md, "J6 (entrada e arena)").
Em px de arte (1 px = 2 px de mundo), luz de cima-esquerda. Só PIL.
- floor.png (832 × 832, o disco com o meio em 416, 416): não é cor, é índice. R = tom (0 a 5, × 51), G = material (0 tábua,
  85 travessa, 170 pedra do medalhão, 255 cinza), B = gomo do tomoe (64 Raikou, 128 Entei, 192 Suicune), A = dentro do disco.
  O shader (shaders/burned_floor.gdshader) troca os tons pelas rampas da besta: cada uma tem a sua madeira, pedra e cinza.
- detail.png: R = poça (255 miolo, 200 reflexo de estrela, 128 e 64 beira; 1 a 39 = halo por fora, onde a geada pega),
  G = cicatriz de raio (255 na raiz, cai ao longo do ramo), B = brasa nas juntas (quanto maior, mais cedo acende).
- puddles.png: as poças em alfa, para o reflexo da entrada do Suicune (recorte por clip_children).
- rim.png: os tocos das colunas de fora (4 peças de 40 × 96, pé em 20, 84) e as coroas da fase final (3 bestas × 3 quadros de 16 × 24).
- intro.png: o monte de carvão do Entei (4 quadros de 64 × 48, pé em 32, 40) e o vapor (4 quadros de 16 × 16).
Uso: python3 tools/paint_burned_arena.py [floor|rim|intro]...; depois godot --headless --import
"""
import math
import os
import random
import sys
from PIL import Image
from paint_alph import Art, ROOT, bayer, h2, noise, rgb

OUT = ROOT + "/assets/arena/burned"
N, C = 832, 416
EDGE = 370  # onde o corpo para (raio 384 - 14)
JOISTS = (96, 198, 318)  # meia-largura dos quadros de travessas
## Poças desenhadas (a entrada do Suicune usa as três primeiras): meio (px de arte a partir do centro) e raios.
PUDDLES = [(0, -80, 46, 22), (-200, -66, 32, 22), (200, -66, 32, 22)]
## Encaixes das vigas: meio em px de arte (legend_finales.json, `pillars`: (tile + 1) * 16 - 8).
SOCKETS = [(-152, -136), (136, -136), (136, 120), (-152, 120), (-8, -264), (248, -8), (-8, 248), (-264, -8)]
CHAR = [rgb(c) for c in ("0d0f14", "1b1f27", "2d333d", "46505b", "6b7682", "9ca7ae")]
ASH = [rgb(c) for c in ("3a3e47", "5c626b", "848a90", "acafaf", "d2d1ca", "f2efe6")]
INK = rgb("0a0b10")


def fbm(x, y, s):
    return noise(x, y, s) * 0.6 + noise(x * 2.1, y * 2.1, s + 1) * 0.28 + noise(x * 4.3, y * 4.3, s + 2) * 0.12


def tomoe(x, y):
    """Gomo do tomoe em (x, y) a partir do centro: 0 nenhum, 1 a 3; e se é a beira dele."""
    r = math.hypot(x, y)
    if r > 41:
        return 0, False
    th = math.atan2(y, x)
    best, deep = 0, 9.0
    for k in range(3):
        a = -math.pi / 2 + k * math.tau / 3
        d = math.hypot(x - math.cos(a) * 20, y - math.sin(a) * 20) - 12.0  # cabeça
        ph = (th - a) % math.tau  # cauda no sentido horário, afinando contra o aro
        if 0.25 < ph < 2.45:
            u = (ph - 0.25) / 2.2
            d = min(d, max(10 + 30 * u ** 0.75 - r, r - 40))
        if d < deep:
            best, deep = k + 1, d
    return (best, deep > -1.5) if deep < 0 else (0, False)


def paint_floor():
    rnd = random.Random(2706)
    floor = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    detail = Image.new("RGBA", (N, N), (0, 0, 0, 255))
    fp, dp = floor.load(), detail.load()
    joint = bytearray(N * N)
    # Poças: as três desenhadas e as sorteadas, longe dos encaixes, das travessas e do medalhão.
    puddles = list(PUDDLES)
    while len(puddles) < 17:
        a, r = rnd.random() * math.tau, 110 + rnd.random() * 235
        x, y, rx, ry = math.cos(a) * r, math.sin(a) * r, 15 + rnd.random() * 20, 10 + rnd.random() * 12
        m = max(abs(x), abs(y))
        if any(abs(m - j) < ry + 9 for j in JOISTS) or any(math.hypot(x - sx, y - sy) < rx + 34 for sx, sy in SOCKETS):
            continue
        if any(math.hypot(x - px, y - py) < rx + prx + 26 for px, py, prx, _ in puddles):
            continue
        puddles.append((x, y, rx, ry))
    wet = bytearray(N * N)
    for k, (px, py, rx, ry) in enumerate(puddles):
        for y in range(int(py - ry - 8), int(py + ry + 9)):
            for x in range(int(px - rx - 8), int(px + rx + 9)):
                dx, dy = (x + 0.5 - px) / rx, (y + 0.5 - py) / ry
                f = 1.0 - math.hypot(dx, dy) + (noise(x / 9, y / 7, 40 + k) - 0.5) * 0.5
                if f > 0 and math.hypot(x, y) < EDGE - 12:
                    wet[(y + C) * N + x + C] = 1
    for Y in range(N):
        for X in range(N):
            x, y = X + 0.5 - C, Y + 0.5 - C
            r = math.hypot(x, y)
            if r > 386:
                continue
            ax, ay = abs(x), abs(y)
            side = ax > ay  # quadrante leste/oeste: tábuas correm no eixo y
            along, across = (y, ax) if side else (x, ay)
            row = int(across // 10)
            quad = (0 if x > 0 else 1) if side else (2 if y > 0 else 3)
            if r > 373 + int(h2(row, quad, 11) * 11):  # cada tábua quebra num comprimento
                continue
            ly = across - row * 10
            off = h2(row, quad, 5) * 64
            cut = math.floor((along + off) / 64)
            lx = along + off - cut * 64
            key = h2(cut, row * 4 + quad, 3)
            m = max(ax, ay)
            mat, lobe = 0, 0
            v = 2.9 + (key - 0.5) * 1.0 + (noise(along / 17 + key * 30, ly / 2.2 + row, 4) - 0.5) * 0.9
            is_joint = ly < 1.0 or lx < 1.0
            if is_joint:
                v -= 1.5
            elif ly < 2.0:
                v += 0.45
            elif ly > 8.8:
                v -= 0.4
            # Queimado: manchas grandes de fuligem, mais fortes para a beira; o miolo fica limpo.
            burn = fbm(x / 70, y / 52, 20) - 0.5 + max(0.0, (r - 210) / 330)
            if burn > 0.12:
                v -= min(1.3, (burn - 0.12) * 4.0)
            ash = fbm(x / 34 + 9, y / 21, 30) + max(0.0, (r - 250) / 420) + min(0.16, max(0.0, 0.2 - min(abs(m - j) for j in JOISTS) / 60))
            for sx, sy in SOCKETS:  # a cinza junta no pé dos encaixes
                ash += max(0.0, 0.22 - math.hypot(x - sx, (y - sy - 12) * 1.5) / 150)
            if r > 120 and ash + (bayer(X, Y) - 0.5) * 0.08 > 0.83:
                mat = 255
                v = 2.2 + (noise(x / 3.3, y / 2.1, 31) - 0.3) * 2.6 - (0.9 if is_joint else 0)
                is_joint = False
            # Travessas: três quadros e as quatro meias-esquadrias.
            jd = min((m - j for j in JOISTS), key=lambda d: abs(d - 3))
            if 0 <= jd < 6 and r > 60:
                mat, is_joint = 85, False
                v = 2.4 - (1.4 if jd < 1 or jd >= 5 else 0) + (0.9 if 1 <= jd < 2 else 0) + (noise(along / 21, m, 6) - 0.5)
                if int(along) % 48 in (0, 1) and 1 <= jd < 5:  # grampo de ferro
                    v = 4.4 if jd < 3 else 3.2
            elif abs(ax - ay) < 2.0 and r > 60:
                mat, is_joint = 85, False
                v = 1.0 if abs(ax - ay) > 1.0 else 2.3 + (noise(m / 15, quad, 7) - 0.5)
            # Medalhão: laje redonda com o tomoe das três bestas.
            if r < 58:
                mat, is_joint = 170, False
                lobe, rim = tomoe(x, y)
                seg = (math.atan2(y, x) / math.tau + 0.5) * 12
                if lobe:
                    v = 1.0 if rim else 2.2 + (noise(x / 5, y / 5, 8) - 0.5)
                    lobe *= 64
                elif r > 46:
                    v = 3.3 + (h2(int(seg), 0, 9) - 0.5) * 1.3 + (noise(x / 5, y / 5, 8) - 0.5) * 1.1
                    if abs(r - 46.5) < 0.9 or r > 56.6 or (seg % 1.0) * r * 0.52 < 0.9:
                        v = 0.6
                    elif r < 48.4:
                        v += 0.8
                else:
                    v = 2.9 + (noise(x / 6, y / 6, 8) - 0.5) * 1.2 + (0.6 if (x + y) < -30 else 0)
            if r > EDGE - 3:
                v -= 1.2
            if is_joint:
                joint[Y * N + X] = 1
            tone = max(0, min(5, int(math.floor(v + (bayer(X, Y) - 0.5) * 0.6 + 0.5))))
            fp[X, Y] = (tone * 51, mat, lobe, 255)
            # Brasa nas juntas: bolsões de calor, mais cedo perto das travessas e do medalhão.
            if is_joint and mat == 0:
                heat = fbm(x / 46 + 3, y / 46, 50) - 0.44
                if heat > 0:
                    dp[X, Y] = (0, 0, max(24, min(255, int(40 + heat * 1500))), 255)
    # Fendas largas de brasa: poucas, tortas, saindo do meio.
    for k in range(9):
        a = k * math.tau / 9 + rnd.random() * 0.4
        x, y, n = math.cos(a) * 70, math.sin(a) * 70, 0
        while math.hypot(x, y) < EDGE - 30 and n < 240:
            a += (rnd.random() - 0.5) * 0.7
            a += (math.atan2(y, x) - a) * 0.08
            x, y, n = x + math.cos(a), y + math.sin(a), n + 1
            X, Y = int(x) + C, int(y) + C
            if n % 37 < 22 and fp[X, Y][1] == 0 and not wet[Y * N + X]:
                dp[X, Y] = (0, dp[X, Y][1], 255 - (n % 37) * 6, 255)
    # Cicatrizes de raio: figuras de Lichtenberg queimadas na madeira.
    def branch(x, y, a, length, depth, value):
        for i in range(int(length)):
            a += (rnd.random() - 0.5) * 0.55
            x, y = x + math.cos(a), y + math.sin(a)
            X, Y = int(x) + C, int(y) + C
            if math.hypot(x, y) > EDGE - 8 or math.hypot(x, y) < 62:
                return
            v = max(30, int(value - i * 2.2))
            if fp[X, Y][3] and fp[X, Y][1] != 170:
                dp[X, Y] = (dp[X, Y][0], max(dp[X, Y][1], v), dp[X, Y][2], 255)
            if depth < 3 and i > 5 and rnd.random() < 0.05:
                branch(x, y, a + rnd.choice((-1, 1)) * (0.5 + rnd.random() * 0.6), length * 0.6, depth + 1, v)

    for sx, sy in ((165, -205), (-250, -40), (-95, 215), (255, 150), (20, -330), (-215, -250)):
        for k in range(4):
            branch(sx, sy, k * math.tau / 4 + rnd.random(), 60 + rnd.random() * 34, 0, 255)
    # Poças: beira, miolo, reflexos e o halo por fora.
    mirror = Image.new("RGBA", (N, N), (255, 255, 255, 0))
    mp = mirror.load()
    w = lambda X, Y: 0 <= X < N and 0 <= Y < N and wet[Y * N + X]
    for Y in range(2, N - 2):
        for X in range(2, N - 2):
            if not fp[X, Y][3]:
                continue
            g, b = dp[X, Y][1], dp[X, Y][2]
            if w(X, Y):
                if not (w(X - 1, Y) and w(X + 1, Y) and w(X, Y - 1) and w(X, Y + 1)):
                    v = 64
                elif not (w(X - 2, Y) and w(X + 2, Y) and w(X, Y - 2) and w(X, Y + 2)):
                    v = 128
                else:
                    v = 200 if h2(X, Y, 60) < 0.012 else 255
                    mp[X, Y] = (255, 255, 255, 255)
                dp[X, Y] = (v, 0, 0, 255)
            else:
                near = 99
                for d in range(1, 13):
                    if w(X - d, Y) or w(X + d, Y) or w(X, Y - d) or w(X, Y + d) or w(X - d, Y - d) or w(X + d, Y + d) or w(X - d, Y + d) or w(X + d, Y - d):
                        near = d
                        break
                dp[X, Y] = (max(0, 39 - near * 3) if near < 13 else 0, g, b, 255)
    floor.save(OUT + "/floor.png")
    detail.save(OUT + "/detail.png")
    mirror.save(OUT + "/puddles.png")
    # Prévia em cinza, só para conferir (fora do projeto).
    if len(sys.argv) > 2 and sys.argv[-1].startswith("/"):
        pre = Image.new("RGB", (N, N), (8, 10, 16))
        pp = pre.load()
        for Y in range(N):
            for X in range(N):
                t, mat, lobe, al = fp[X, Y]
                if not al:
                    continue
                c = (ASH if mat == 255 else CHAR)[t // 51]
                d = dp[X, Y]
                if d[0] >= 64:
                    c = (20, 34, 60) if d[0] > 128 else (120, 160, 190)
                if d[1]:
                    c = (255, 226, 90)
                if d[2]:
                    c = (200, 70, 30) if d[2] > 150 else (110, 40, 24)
                if lobe:
                    c = ((255, 226, 90), (255, 122, 52), (127, 230, 244))[lobe // 64 - 1]
                pp[X, Y] = c
        pre.save(sys.argv[-1] + "/floor_pre.png")
    print("floor", floor.size, len(puddles), "poças")


# ---------------------------------------------------------------- tocos da beira

PW, PH, PFX, PFY = 40, 96, 20, 84


def char_col(a, x0, y0, w, h, seed, lean=0.0, top="break"):
    """Coluna carbonizada de pé: blocos de carvão rachados, luz à esquerda, topo quebrado."""
    for j in range(h):
        y = y0 + j
        sh = int(round(lean * (h - j)))
        for i in range(w):
            x = x0 + i + sh
            if top == "break" and j < 7 and j < 7 * h2(i // 2, seed, 12) + (2 if i in (0, w - 1) else 0):
                continue
            u = (i + 0.5) / w
            t = 4.3 - 3.4 * abs(u - 0.28) ** 0.9 - (1.2 if u > 0.8 else 0)
            cx, cy = (i + (j // 6 % 2) * 3) // 5, j // 6
            crack = (i + (j // 6 % 2) * 3) % 5 == 0 or j % 6 == 0
            v = t + (h2(cx, cy, seed) - 0.5) * 1.2 + (bayer(x, y) - 0.5) * 0.6 - (1.4 if crack else 0)
            a.put(x, y, CHAR[max(0, min(5, int(round(v))))])


def foot_ash(a, x0, x1, y, seed, tall=5):
    n = x1 - x0
    for x in range(x0, x1):
        u = (x - x0) / n
        top = tall * math.sin(math.pi * u) ** 0.7 * (0.45 + 0.85 * noise(x / 6, seed, 5))
        low = 2.6 * math.sin(math.pi * u) ** 0.5 * (0.5 + noise(x / 5, seed, 6))
        for d in range(-int(top), int(low) + 1):
            t = 3.0 - (d + top) * 0.34 + (bayer(x, y + d) - 0.5)
            a.put(x, y + d, ASH[4 if d == -int(top) and top > 1 else max(1, min(3, int(round(t))))])


def post(kind):
    a = Art(PW, PH)
    # Sombra de contato nas telhas, para baixo e à direita.
    for y in range(PFY - 3, PFY + 6):
        for x in range(PFX - 12, PFX + 19):
            if ((x - PFX - 3) / 15) ** 2 + ((y - PFY - 1) / 4) ** 2 < 1 and bayer(x, y) < 0.8:
                a.put(x, y, INK, 150)
    if kind == 0:  # alta, com o resto do consolo do beiral
        char_col(a, PFX - 7, PFY - 72, 14, 72, 3)
        for i in range(12):  # consolo que sobra, para a esquerda
            for j in range(4):
                a.put(PFX - 8 - i, PFY - 58 + j + i // 3, CHAR[3 if j == 0 else 1 if j == 3 else 2])
        for i in range(16):  # cinta de ferro
            a.put(PFX - 8 + i, PFY - 30, CHAR[5 if i < 6 else 3])
            a.put(PFX - 8 + i, PFY - 29, CHAR[1])
    elif kind == 1:  # média, torta
        char_col(a, PFX - 7, PFY - 50, 13, 50, 5, lean=0.06)
    elif kind == 2:  # toco baixo
        char_col(a, PFX - 8, PFY - 22, 15, 22, 7)
    else:  # toco com a corda e os papéis que sobraram
        char_col(a, PFX - 7, PFY - 34, 14, 34, 9)
        for i in range(16):
            a.put(PFX - 8 + i, PFY - 20 + (1 if 4 < i < 11 else 0), rgb("d2d1ca") if i % 3 else rgb("848a90"))
        for k in (2, 9):
            for j in range(6):
                a.put(PFX - 6 + k + (j // 2) % 2, PFY - 18 + j, rgb("f2efe6") if j < 5 else rgb("acafaf"))
    a.outline(INK, PFY + 1)
    foot_ash(a, PFX - 13, PFX + 13, PFY, 20 + kind, 4)
    return a.im


def cap(kind, f):
    """Coroa da fase final no alto das vigas e colunas: fogo de santelmo, labareda, cristal de gelo. 16 × 24, pé em 8, 22."""
    a = Art(16, 24)
    if kind == 0:
        ramp = [rgb(c) for c in ("2a3a8a", "4f7ae0", "9fd0ff", "fff7b0", "ffffff")]
        tall = (13, 16, 11)[f]
        for j in range(tall):
            u = j / tall
            w = 1 + int(3.2 * math.sin(math.pi * min(1, u * 1.15)) + 0.5)
            cx = 8 + (1, -1, 0)[f] * (1 if u > 0.6 else 0)
            for i in range(-w, w + 1):
                a.put(cx + i, 21 - j, ramp[4 if abs(i) < w - 2 else 3 if abs(i) < w - 1 else 2 if abs(i) < w else 1])
        for k in range(3):  # faíscas soltas
            a.put(8 + ((k * 5 + f * 3) % 11) - 5, 6 + (k * 7 + f * 5) % 9, ramp[3])
    elif kind == 1:
        ramp = [rgb(c) for c in ("6b1d10", "c2401a", "ed7324", "ffb347", "fff0b4")]
        tall = (14, 18, 12)[f]
        for j in range(tall):
            u = j / tall
            w = int(4.4 * (1 - u) ** 0.7 + 0.5)
            cx = 8 + int(round(math.sin(j * 0.7 + f * 2.1) * 1.6 * u))
            for i in range(-w, w + 1):
                a.put(cx + i, 21 - j, ramp[4 if abs(i) < w - 3 else 3 if abs(i) < w - 2 else 2 if abs(i) < w - 0 else 1])
        a.put(4 + f * 3, 3 + f, ramp[3])
        a.put(11 - f * 2, 6 - f, ramp[2])
    else:
        ramp = [rgb(c) for c in ("2f6f8f", "5fb0cf", "a6e0ee", "e8fbff", "ffffff")]
        for k, (dx, h) in enumerate(((-4, 9), (0, 15), (4, 11), (-2, 6), (2, 7))):
            for j in range(h):
                w = max(0, int((1 - j / h) * 2.2))
                for i in range(-w, w + 1):
                    a.put(8 + dx + i, 21 - j, ramp[3 if i < 0 else 2 if i == 0 else 1])
        a.put(8 + (-3, 1, 4)[f], (5, 9, 12)[f], ramp[4])  # brilho que anda
        a.put(8 + (-3, 1, 4)[f], (5, 9, 12)[f] - 1, ramp[3])
    a.outline(INK if kind == 2 else rgb("141a3a") if kind == 0 else rgb("2a0d0a"))
    return a.im


def paint_rim():
    im = Image.new("RGBA", (PW * 4, PH + 24 * 3), (0, 0, 0, 0))
    for k in range(4):
        im.alpha_composite(post(k), (k * PW, 0))
    for kind in range(3):
        for f in range(3):
            im.alpha_composite(cap(kind, f), (f * 16, PH + kind * 24))
    im.save(OUT + "/rim.png")
    print("rim", im.size)


# ---------------------------------------------------------------- entrada

def heap(f):
    """Monte de carvão do Entei: frio com uma brasa; rachando; aberto; espalhado. 64 × 48, pé em 32, 40."""
    a = Art(64, 48)
    rnd = random.Random(77)
    hot = [rgb(c) for c in ("6b1d10", "c2401a", "ed7324", "ffb347", "fff0b4")]
    for y in range(37, 45):
        for x in range(8, 58):
            if ((x - 33) / 24) ** 2 + ((y - 41) / 4) ** 2 < 1 and bayer(x, y) < 0.8:
                a.put(x, y, INK, 150)
    lumps = [(32 + rnd.randint(-17, 17), 38 - rnd.randint(0, 5), rnd.randint(4, 7)) for _ in range(11)] + [(32, 30, 9), (25, 33, 7), (39, 33, 7)]
    if f == 3:  # espalhado: só os de baixo, mais longe
        lumps = [(32 + int((x - 32) * 1.5), y + 2, max(3, r - 2)) for x, y, r in lumps[:9]]
    for k, (cx, cy, r) in enumerate(lumps):
        for y in range(cy - r, cy + r + 1):
            for x in range(cx - r, cx + r + 1):
                d = math.hypot(x - cx, (y - cy) * 1.25) / r
                if d < 1 and y <= 41:
                    t = 4.0 - 3.6 * math.hypot((x - cx) / r + 0.35, (y - cy) / r + 0.4) + (h2(x // 3, y // 3, k) - 0.5) * 1.4 + (bayer(x, y) - 0.5) * 0.6
                    a.put(x, y, CHAR[max(0, min(4, int(round(t))))])
    a.outline(INK, 42)
    if f == 0:
        a.put(31, 33, hot[1])
    if f in (1, 2):  # rachas acesas
        for k in range(5 if f == 1 else 9):
            x, y, ang = 32, 33, -math.pi / 2 + (k - (2 if f == 1 else 4)) * 0.62
            for i in range(11 if f == 1 else 15):
                ang += (h2(i, k, 5) - 0.5) * 0.8
                x, y = x + math.cos(ang) * 1.2, y + math.sin(ang) * 0.9
                if a.solid(int(x), int(y)):
                    a.put(int(x), int(y), hot[3 if i < 3 else 2 if i < 8 else 1])
        for x in range(29, 36):
            for y in range(31, 36):
                if abs(x - 32) + abs(y - 33) < (3 if f == 1 else 4):
                    a.put(x, y, hot[4 if abs(x - 32) + abs(y - 33) < 2 else 3])
    if f == 3:
        for k in range(8):
            a.put(14 + k * 5 + (k % 2), 39 - (k * 3) % 4, hot[1 + k % 2])
    return a.im


def steam(f):
    a = Art(16, 16)
    pale = [rgb(c) for c in ("6b7682", "9ca7ae", "d2d1ca")]
    r = (3, 5, 6, 6)[f]
    for y in range(16):
        for x in range(16):
            d = math.hypot(x - 7.5, y - 8.5 + f)
            if d < r and (f < 2 or bayer(x, y) < (0.7 if f == 2 else 0.38)):
                a.put(x, y, pale[2 if d < r - 2.5 and x < 9 else 1 if d < r - 1 else 0])
    return a.im


def paint_intro():
    im = Image.new("RGBA", (256, 64), (0, 0, 0, 0))
    for f in range(4):
        im.alpha_composite(heap(f), (f * 64, 0))
        im.alpha_composite(steam(f), (f * 16, 48))
    im.save(OUT + "/intro.png")
    print("intro", im.size)


if __name__ == "__main__":
    jobs = {"floor": paint_floor, "rim": paint_rim, "intro": paint_intro}
    for name in [n for n in sys.argv[1:] if n in jobs] or jobs:
        jobs[name]()
