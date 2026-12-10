#!/usr/bin/env python3
"""Arte da Usina da Ilha do Trovão, a arena do Zapdos na fenda
(roteiro "Zapdos — A Carga do Raio" em docs/plans/2026-12-11-correcoes-2.md, item 4).

Tudo gerado por código, com seed fixa (145): rodar de novo dá os mesmos arquivos. Precisa do Pillow.
Pixel art de verdade: cada texel é 1 px de arte (= 2 px de mundo, PmdSprite.ART), cores só da paleta
abaixo (12 cores de cenário + as luzes, que só aparecem nos efeitos), volume por bandas e dither 2×2,
nada de degradê liso nem antisserrilhado.

Uso:
    python3 tools/gen_zapdos_art.py [--out assets/arena/zapdos] [--only plant,circuit,...]

Saída (PNG, 1 texel = 2 px de mundo):
- plant.png    a ilha de rocha (com o paredão por baixo), a sala de turbinas em ruínas ao norte, o
               transformador, os postes caídos com os cabos soltos, a laje de concreto rachada, a grelha
               enferrujada, a borda de aço, a fiação morta no piso (calhas, nós e os sulcos do emblema),
               o altar e a passarela do sul. Alfa 0 onde fica o mar de nuvens (o shader do céu usa a máscara).
- circuit.png  a fiação para o shader do piso (zapdos_circuit.gdshader), sem cor: R = quando a carga chega
               naquele texel (fração da janela do tipo), G = tipo (60 lado da calha, 120 meio da calha,
               180 nó, 240 emblema), A = 255 onde há fiação. Cobre o disco da plataforma (±352 px).
- rod.png      o pára-raios: haste de ferro, bobina de cobre, isoladores, base de concreto e a lâmpada de aviso
               apagada (a acesa é desenhada pelo jogo em ROD_LAMP).
- orb.png      a esfera do trovão no engaste, 3 quadros lado a lado: apagada, acendendo, acesa.
"""

import argparse
import math
import os
import random

from PIL import Image

SEED = 145
TAU = math.pi * 2.0

# ------------------------------------------------------------------ paleta (12 cores de cenário)
def hexc(h):
    h = h.lstrip('#')
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), 255)


VOID = hexc('#0e1220')     # vão, sombra funda
SLATE0 = hexc('#1b2334')   # rocha escura
SLATE1 = hexc('#2a3548')   # rocha
STEEL0 = hexc('#3d4c62')   # aço azulado escuro
STEEL1 = hexc('#5b6d86')   # aço
STEEL2 = hexc('#8a9bb2')   # brilho do aço, vidro
CONC0 = hexc('#4b4f58')    # concreto escuro, rejunte
CONC1 = hexc('#676b74')    # concreto
RUST0 = hexc('#5c3024')    # ferrugem escura, tijolo na sombra
RUST1 = hexc('#8e4c2c')    # ferrugem, tijolo
COPPER = hexc('#c07a3e')   # cobre
AMBER = hexc('#7d6a3c')    # esfera apagada, latão fosco
# luzes (só nos efeitos; aqui só na esfera acesa)
YELLOW = hexc('#ffe14d')
WHITE = hexc('#e8f4ff')
CLEAR = (0, 0, 0, 0)

# ------------------------------------------------------------------ geometria (px de mundo, local à arena)
# Mesmos números de scripts/zapdos_stadium.gd (lá são a fonte para o jogo; aqui, para a arte).
HALF = 640            # plant.png cobre ±HALF
PLAT_R = 352.0        # plataforma (11 tiles, o raio da arena da fenda)
GRATE_R = (300.0, 336.0)  # anel de grelha
RIM_R = 336.0         # borda de aço até PLAT_R
RINGS = [264.0, 200.0, 136.0, 72.0]  # calhas de cabo, de fora para dentro
ALTAR_RING = 48.0
ROD_R = 340.0         # pára-raios nos pontos cardeais
SPOKES = 8
HALL = (-260.0, -500.0, 260.0, -412.0)  # fachada da sala de turbinas: x0, topo, x1, pé
HALL_ROOF = -584.0    # fundo do telhado (face de cima)
TRANSFORMER = (300.0, -452.0)
CATWALK_X = -80.0     # a passarela do sul (o parceiro entra por ela)
CATWALK_HALF = 26.0
ISLAND_R = 478.0
# Tempos da carga no piso (zapdos_cue.gd: CHARGE0/RING_T/...; a janela de codificação é CODE_T)
CODE_T = (3.1, 6.1)
EMBLEM_T = (5.9, 7.0)
FEED_N = (3.2, 3.35)
OUTER_T = (3.35, 4.35)   # o anel de fora acende no sentido horário a partir do norte
RING_T = [4.45, 4.95, 5.45]  # anéis 2, 3 e 4 (chegam pelos raios)
SPREAD = 0.25            # do nó até o meio do caminho entre dois nós
INNER_T = (5.65, 5.85)   # raios do último anel até o anel do altar
EMBLEM_LIT = (6.0, 6.85)


def clamp(v, a, b):
    return a if v < a else b if v > b else v


def hash2(x, y, s=0):
    h = (x * 374761393 + y * 668265263 + s * 2147483647) & 0xFFFFFFFF
    h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((h ^ (h >> 16)) & 0xFFFFFFFF) / 4294967296.0


def vnoise(x, y, s=0):
    xi, yi = math.floor(x), math.floor(y)
    fx, fy = x - xi, y - yi
    u, v = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    a, b = hash2(xi, yi, s), hash2(xi + 1, yi, s)
    c, d = hash2(xi, yi + 1, s), hash2(xi + 1, yi + 1, s)
    return (a + (b - a) * u) * (1 - v) + (c + (d - c) * u) * v


def fbm(x, y, s=0):
    return vnoise(x, y, s) * 0.55 + vnoise(x * 2.1 + 5.3, y * 2.1 - 3.1, s + 1) * 0.3 + vnoise(x * 4.3 + 1.1, y * 4.3 + 9.7, s + 2) * 0.15


BAYER = [[0.125, 0.625], [0.875, 0.375]]


def band(v, colors, x, y, soft=0.3):
    """Escolhe a cor de `colors` (escura → clara) para o valor 0..1: faixas chapadas, com dither 2×2 só
    numa beirada estreita (`soft`) entre uma faixa e a outra."""
    f = clamp(v, 0.0, 0.999) * (len(colors) - 1)
    i = int(f)
    frac = f - i
    lo, hi = 0.5 - soft * 0.5, 0.5 + soft * 0.5
    if frac > hi or (frac > lo and (frac - lo) / max(hi - lo, 1e-6) > BAYER[y & 1][x & 1]):
        if i + 1 < len(colors):
            i += 1
    return colors[i]


class Canvas:
    def __init__(self, w, h, half):
        self.img = Image.new('RGBA', (w, h), CLEAR)
        self.px = self.img.load()
        self.w, self.h = w, h
        self.half = half  # px de mundo do centro até a borda

    def tex(self, wx, wy):
        return int(math.floor((wx + self.half) / 2.0)), int(math.floor((wy + self.half) / 2.0))

    def world(self, tx, ty):
        return tx * 2.0 - self.half + 1.0, ty * 2.0 - self.half + 1.0

    def put(self, tx, ty, c):
        if 0 <= tx < self.w and 0 <= ty < self.h:
            self.px[tx, ty] = c

    def get(self, tx, ty):
        if 0 <= tx < self.w and 0 <= ty < self.h:
            return self.px[tx, ty]
        return CLEAR

    def rect(self, x0, y0, x1, y1, c):
        """Retângulo em texels, x1/y1 exclusivos."""
        for y in range(y0, y1):
            for x in range(x0, x1):
                self.put(x, y, c)


def line_pts(x0, y0, x1, y1):
    """Bresenham: os texels de (x0, y0) a (x1, y1), inteiros."""
    pts = []
    dx, dy = abs(x1 - x0), -abs(y1 - y0)
    sx, sy = (1 if x0 < x1 else -1), (1 if y0 < y1 else -1)
    err = dx + dy
    while True:
        pts.append((x0, y0))
        if x0 == x1 and y0 == y1:
            break
        e2 = 2 * err
        if e2 >= dy:
            err += dy
            x0 += sx
        if e2 <= dx:
            err += dx
            y0 += sy
    return pts


# ------------------------------------------------------------------ ilha, paredão e plataforma

def island_r(a):
    """Raio da ilha no ângulo `a` (rad, y para baixo): irregular, mais funda ao norte (sala de turbinas)."""
    r = ISLAND_R + 26.0 * math.sin(a * 3.0 + 0.7) + 18.0 * math.sin(a * 5.0 + 2.1) + 10.0 * math.sin(a * 11.0 + 0.3)
    north = max(0.0, -math.sin(a))  # 1 no norte
    return r + 210.0 * north ** 3


def inside_island(wx, wy):
    r = math.hypot(wx, wy)
    if r < PLAT_R + 30.0:
        return True
    return r < island_r(math.atan2(wy, wx))


def paint_rock(cv, rng):
    w = cv.w
    inside = [[False] * w for _ in range(w)]
    for ty in range(w):
        for tx in range(w):
            wx, wy = cv.world(tx, ty)
            inside[ty][tx] = inside_island(wx, wy)
    for ty in range(w):
        for tx in range(w):
            wx, wy = cv.world(tx, ty)
            if inside[ty][tx]:
                n = fbm(wx * 0.012, wy * 0.012, 3)
                fine = hash2(tx, ty, 7)
                v = n * 1.05 + fine * 0.08
                c = band(v - 0.16, [VOID, SLATE0, SLATE1, STEEL0], tx, ty, 0.2)
                # veios de rocha: linhas finas mais escuras
                if abs(fbm(wx * 0.02 + 4.0, wy * 0.02, 9) - 0.5) < 0.012:
                    c = VOID
                cv.put(tx, ty, c)
                continue
            # paredão: abaixo de uma borda da ilha (vista 3/4), faixas verticais de rocha
            depth = 0
            for k in range(1, 34):
                if ty - k >= 0 and inside[ty - k][tx]:
                    depth = k
                    break
            if depth:
                strata = (fbm(wx * 0.05, 3.0, 11) + 0.25 * hash2(tx, 0, 5))
                lit = 1.0 - depth / 34.0
                v = 0.25 + 0.45 * lit * strata
                c = band(v, [VOID, SLATE0, SLATE1], tx, ty)
                if depth == 1:
                    c = STEEL0  # aresta de cima do paredão
                if (tx * 7 + depth * 3) % 17 == 0 and depth > 3:
                    c = VOID
                cv.put(tx, ty, c)
    # cascalho e entulho de concreto na rocha
    for _ in range(900):
        wx = rng.uniform(-HALF + 20, HALF - 20)
        wy = rng.uniform(-HALF + 20, HALF - 20)
        r = math.hypot(wx, wy)
        if r < PLAT_R + 8.0 or not inside_island(wx, wy):
            continue
        if not inside_island(wx, wy + 16.0):
            continue
        tx, ty = cv.tex(wx, wy)
        size = rng.choice([1, 1, 1, 2, 2, 3])
        base = rng.choice([CONC0, CONC1, SLATE1, STEEL0])
        for yy in range(size):
            for xx in range(size + (1 if size > 1 else 0)):
                cv.put(tx + xx, ty + yy, base)
        if size > 1:
            for xx in range(size + 1):
                cv.put(tx + xx, ty + size, VOID)  # sombra
            cv.put(tx, ty, CONC1 if base != CONC1 else STEEL1)
    # poças de chuva: aço escuro com um reflexo claro
    for (px_, py_, rw) in [(-430, -40, 9), (408, 210, 7), (-300, 300, 6), (150, -380, 8), (-160, -392, 6), (380, -260, 7)]:
        if not inside_island(px_, py_):
            continue
        tx, ty = cv.tex(px_, py_)
        for yy in range(-2, 3):
            half = int(rw * math.sqrt(max(0.0, 1.0 - (yy / 2.6) ** 2)))
            for xx in range(-half, half + 1):
                cv.put(tx + xx, ty + yy, STEEL0)
        for xx in range(-rw // 2, rw // 2 - 1):
            cv.put(tx + xx, ty - 1, STEEL1)
        cv.put(tx - rw // 2 + 1, ty - 1, STEEL2)


def paint_platform(cv, rng):
    w = cv.w
    plat_t = PLAT_R / 2.0
    for ty in range(w):
        for tx in range(w):
            wx, wy = cv.world(tx, ty)
            r = math.hypot(wx, wy)
            if r >= PLAT_R:
                # face lateral da laje (vista 3/4): 4 texels sob a borda da frente
                for k in range(1, 5):
                    wy2 = wy - k * 2.0
                    if math.hypot(wx, wy2) < PLAT_R:
                        cv.put(tx, ty, STEEL0 if k == 1 else (SLATE1 if k < 4 else VOID))
                        break
                continue
            if r >= RIM_R:
                # borda de aço: aresta clara em cima, rebites
                ring = (r - RIM_R) / (PLAT_R - RIM_R)
                c = STEEL1 if ring < 0.75 else STEEL0
                if ring < 0.2:
                    c = STEEL2 if wy < 0 else STEEL1
                ang = math.atan2(wy, wx)
                if 0.3 < ring < 0.62 and int((ang + math.pi) / TAU * 180.0) % 6 == 0 and int((ang + math.pi) / TAU * 360.0) % 2 == 0:
                    c = STEEL2
                cv.put(tx, ty, c)
                continue
            if r >= GRATE_R[0]:
                # grelha: barras de aço e furos escuros; manchas de ferrugem
                gx, gy = tx % 3, ty % 3
                rust = fbm(wx * 0.03, wy * 0.03, 21)
                if gx == 0 or gy == 0:
                    c = STEEL0 if rust < 0.6 else (RUST0 if rust < 0.7 else RUST1)
                    if gx == 0 and gy == 0 and rust < 0.45:
                        c = STEEL1
                else:
                    c = VOID if hash2(tx, ty, 3) > 0.15 else SLATE0
                # anéis de borda da grelha
                if r < GRATE_R[0] + 3.0 or r > GRATE_R[1] - 3.0:
                    c = STEEL0
                cv.put(tx, ty, c)
                continue
            # laje de concreto: placas de 1 tile, rejunte, desgaste e manchas
            n = fbm(wx * 0.02, wy * 0.02, 31)
            fine = hash2(tx, ty, 33)
            v = 0.62 + (n - 0.5) * 0.9 + (fine - 0.5) * 0.12
            c = band(v, [CONC0, CONC1], tx, ty, 0.12)
            if fine > 0.985:
                c = STEEL1
            elif fine < 0.012:
                c = SLATE1
            # rejunte das placas (tile = 32 px = 16 texels)
            if (tx - cv.w // 2) % 16 == 0 or (ty - cv.h // 2) % 16 == 0:
                c = CONC0 if hash2(tx // 16, ty // 16, 41) > 0.2 else SLATE1
            # manchas de água escorrida e ferrugem
            stain = fbm(wx * 0.008 + 7.0, wy * 0.008, 43)
            if stain > 0.66:
                c = band((stain - 0.66) * 3.0, [c, SLATE1], tx, ty) if c != SLATE1 else c
            cv.put(tx, ty, c)
    # rachaduras: passeios aleatórios de 1 texel
    for k in range(26):
        a = rng.uniform(0, TAU)
        r = rng.uniform(60.0, GRATE_R[0] - 20.0)
        x, y = cv.tex(math.cos(a) * r, math.sin(a) * r)
        d = rng.uniform(0, TAU)
        for step in range(rng.randint(10, 34)):
            wx, wy = cv.world(x, y)
            if math.hypot(wx, wy) > GRATE_R[0] - 4.0:
                break
            cv.put(x, y, SLATE0)
            if step % 3 == 0:
                cv.put(x + 1, y + 1, CONC0)  # lábio da rachadura
            d += rng.uniform(-0.7, 0.7)
            x += int(round(math.cos(d)))
            y += int(round(math.sin(d)))
            if rng.random() < 0.08:
                # ramo curto
                bx, by, bd = x, y, d + rng.choice([-1.2, 1.2])
                for _ in range(rng.randint(3, 7)):
                    bx += int(round(math.cos(bd)))
                    by += int(round(math.sin(bd)))
                    cv.put(bx, by, SLATE1)


# ------------------------------------------------------------------ fiação (calhas, nós, emblema)

def spoke_angle(i):
    return -math.pi / 2.0 + i * TAU / SPOKES  # 0 = norte, sentido horário na tela


def ring_arrival(k, ang):
    """Quando a carga chega ao anel `k` no ângulo `ang` (rad, y para baixo)."""
    if k == 0:
        phi = (ang + math.pi / 2.0) % TAU  # 0 no norte, horário
        return OUTER_T[0] + phi / TAU * (OUTER_T[1] - OUTER_T[0])
    step = TAU / SPOKES
    rel = (ang - spoke_angle(0)) % step
    delta = min(rel, step - rel) / (step * 0.5)  # 0 no nó, 1 no meio entre dois nós
    if k <= 3:
        return RING_T[k - 1] + delta * SPREAD
    return INNER_T[1] + delta * 0.15  # anel do altar


def spoke_arrival(i, r):
    """Quando a carga chega ao raio `i` na distância `r` do centro."""
    ang = spoke_angle(i)
    if r > RINGS[0]:
        # cabo do pára-raios (só nos cardeais): do norte para dentro; nos outros, do anel para fora
        if i == 0:
            return FEED_N[0] + (ROD_R - r) / (ROD_R - RINGS[0]) * (FEED_N[1] - FEED_N[0])
        return ring_arrival(0, ang) + (r - RINGS[0]) / (ROD_R - RINGS[0]) * 0.1
    for k in range(1, 4):
        if r > RINGS[k]:
            t1 = RING_T[k - 1]
            return t1 - 0.2 + (RINGS[k - 1] - r) / (RINGS[k - 1] - RINGS[k]) * 0.2
    return INNER_T[0] + (RINGS[3] - r) / (RINGS[3] - ALTAR_RING) * (INNER_T[1] - INNER_T[0])


def circuit_texels():
    """Texels da fiação no espaço de circuit.png (352 × 352, centro em 176): {(x, y): (tipo, chegada)}.
    tipo: 1 lado da calha, 2 meio da calha, 3 nó."""
    out = {}
    n = 352
    c = n // 2
    for ty in range(n):
        for tx in range(n):
            x = tx - c + 0.5
            y = ty - c + 0.5
            r_t = math.hypot(x, y)
            r = r_t * 2.0
            if r > ROD_R + 1.0:
                continue
            ang = math.atan2(y, x)
            best = None
            # anéis
            for k, R in enumerate(RINGS + [ALTAR_RING]):
                d = abs(r_t - R / 2.0)
                if d < 1.5:
                    kind = 2 if d < 0.5 else 1
                    arr = ring_arrival(k, ang)
                    if best is None or kind > best[0]:
                        best = (kind, arr)
            # raios
            for i in range(SPOKES):
                a = spoke_angle(i)
                along = x * math.cos(a) + y * math.sin(a)
                perp = abs(-x * math.sin(a) + y * math.cos(a))
                reach = ROD_R if i % 2 == 0 else RINGS[0]
                if along * 2.0 < ALTAR_RING or along * 2.0 > reach:
                    continue
                if perp < 1.5:
                    kind = 2 if perp < 0.5 else 1
                    arr = spoke_arrival(i, along * 2.0)
                    if best is None or kind > best[0] or (kind == best[0] and arr < best[1]):
                        best = (kind, arr)
            if best:
                out[(tx, ty)] = best
    # nós quadrados (7 × 7) nos cruzamentos e no pé de cada pára-raios
    for i in range(SPOKES):
        a = spoke_angle(i)
        radii = RINGS + [None] + ([ROD_R - 14.0] if i % 2 == 0 else [])
        for k, R in enumerate(radii):
            if R is None:
                continue
            nx = int(round(c + math.cos(a) * R / 2.0 - 0.5))
            ny = int(round(c + math.sin(a) * R / 2.0 - 0.5))
            if k < 5:
                arr = ring_arrival(k, a) if k < 4 else INNER_T[1]
                if k == 0 and i == 0:
                    arr = FEED_N[1]
            else:
                arr = spoke_arrival(i, R)
            for yy in range(-3, 4):
                for xx in range(-3, 4):
                    out[(nx + xx, ny + yy)] = (3, arr)
    return out


EMBLEM_UNIT = 1.75  # texels por unidade do desenho do emblema (1 unidade = 3,5 px de mundo)


def emblem_strokes():
    """O emblema da ave de raios (unidades relativas ao centro da arena; y para baixo): listas de vértices.
    A ordem de cada traço é a ordem em que a carga o desenha (do corpo para fora)."""
    right_wing = [(6, -2), (18, -14), (15, -6), (34, -26), (29, -9), (52, -36), (44, -12), (70, -32), (54, -2),
                  (40, 2), (50, 9), (27, 8), (33, 15), (9, 8)]
    left_wing = [(-x, y) for (x, y) in right_wing]
    body = [(0, -9), (7, 0), (0, 11), (-7, 0), (0, -9)]
    crest = [(0, -9), (-5, -17), (-1, -15), (-3, -27), (2, -17), (6, -21), (3, -9)]
    tail = [(0, 11), (-7, 20), (2, 21), (-5, 34), (7, 22), (1, 21), (6, 12)]
    return [body, right_wing, left_wing, crest, tail]


def emblem_texels():
    """{(x, y) em circuit.png: fração do traço (0 no corpo, 1 na ponta)}; linhas de 2 texels."""
    out = {}
    c = 176
    for s in emblem_strokes():
        verts = [(c + int(round(x * EMBLEM_UNIT)), c + int(round(y * EMBLEM_UNIT))) for (x, y) in s]
        pts = []
        for i in range(len(verts) - 1):
            seg = line_pts(verts[i][0], verts[i][1], verts[i + 1][0], verts[i + 1][1])
            pts.extend(seg if i == 0 else seg[1:])
        total = max(1, len(pts) - 1)
        for j, (x, y) in enumerate(pts):
            u = j / total
            for (dx, dy) in ((0, 0), (0, 1)):
                key = (x + dx, y + dy)
                if key not in out or out[key] > u:
                    out[key] = u
    return out


def paint_wiring(cv, circ, emb):
    """A fiação apagada no plant.png (calhas de aço, nós, sulcos do emblema)."""
    off = cv.w // 2 - 176  # circuit.png → plant.png
    for (x, y), (kind, _arr) in circ.items():
        tx, ty = x + off, y + off
        wx, wy = cv.world(tx, ty)
        if math.hypot(wx, wy) > RIM_R:
            continue
        if kind == 2:
            c = STEEL1
        elif kind == 1:
            # a borda de cima da calha pega luz; a de baixo fica no escuro
            above = circ.get((x, y - 1))
            c = STEEL2 if (above is None) else STEEL0
            below = circ.get((x, y + 1))
            if below is None:
                c = SLATE0
        else:
            c = STEEL0
        cv.put(tx, ty, c)
    # nós: borda clara, rebite no meio
    for (x, y), (kind, _arr) in circ.items():
        if kind != 3:
            continue
        tx, ty = x + off, y + off
        n_up = circ.get((x, y - 1), (0, 0))[0] == 3
        n_dn = circ.get((x, y + 1), (0, 0))[0] == 3
        n_lf = circ.get((x - 1, y), (0, 0))[0] == 3
        n_rt = circ.get((x + 1, y), (0, 0))[0] == 3
        if not n_up or not n_lf:
            cv.put(tx, ty, STEEL2)
        elif not n_dn or not n_rt:
            cv.put(tx, ty, SLATE0)
    for i in range(SPOKES):
        a = spoke_angle(i)
        radii = RINGS + ([ROD_R - 14.0] if i % 2 == 0 else [])
        for R in radii:
            nx = int(round(176 + math.cos(a) * R / 2.0 - 0.5)) + off
            ny = int(round(176 + math.sin(a) * R / 2.0 - 0.5)) + off
            cv.put(nx, ny, STEEL2)
            cv.put(nx + 1, ny + 1, SLATE0)
    # sulcos do emblema (1 texel, escuros: só aparecem de perto)
    for (x, y) in emb:
        tx, ty = x + off, y + off
        if circ.get((x, y)) is None:
            cv.put(tx, ty, SLATE1)


def under_altar(x, y):
    """O altar (paint_altar) cobre o meio da fiação: nada de fiação acesa por cima dele."""
    return abs(x - 176) <= 21 and -12 <= y - 176 <= 18


def make_circuit(circ, emb):
    img = Image.new('RGBA', (352, 352), CLEAR)
    px = img.load()
    t0, t1 = CODE_T
    for (x, y), (kind, arr) in circ.items():
        if not (0 <= x < 352 and 0 <= y < 352) or under_altar(x, y):
            continue
        r = int(round(clamp((arr - t0) / (t1 - t0), 0.0, 1.0) * 254)) + 1
        g = {1: 60, 2: 120, 3: 180}[kind]
        px[x, y] = (r, g, 0, 255)
    e0, e1 = EMBLEM_T
    for (x, y), u in emb.items():
        if not (0 <= x < 352 and 0 <= y < 352):
            continue
        if (x, y) in circ or under_altar(x, y):
            continue
        arr = EMBLEM_LIT[0] + u * (EMBLEM_LIT[1] - EMBLEM_LIT[0])
        r = int(round(clamp((arr - e0) / (e1 - e0), 0.0, 1.0) * 254)) + 1
        px[x, y] = (r, 240, 0, 255)
    return img


# ------------------------------------------------------------------ altar, passarela, sala de turbinas, postes

def paint_altar(cv):
    """Altar baixo de pedra no centro (vista 3/4): tampo octogonal e face da frente com degrau."""
    cx, cy = cv.tex(0, 0)
    top_hw, top_hh = 18, 9      # meia largura/altura do tampo (texels)
    face = 6                    # altura da face da frente
    for y in range(-top_hh - 2, top_hh + face + 3):
        for x in range(-top_hw - 3, top_hw + 4):
            # tampo: octógono achatado
            ax, ay = abs(x), abs(y)
            in_top = ax <= top_hw and ay <= top_hh and ax + ay * 1.4 <= top_hw + 5
            # face: o mesmo contorno puxado para baixo
            in_face = False
            for k in range(1, face + 1):
                yy = y - k
                if abs(x) <= top_hw and abs(yy) <= top_hh and abs(x) + abs(yy) * 1.4 <= top_hw + 5 and yy > 0:
                    in_face = True
            # degrau da base, um pouco mais largo
            in_step = False
            for k in range(face - 1, face + 3):
                yy = y - k
                if abs(x) <= top_hw + 3 and 0 < yy <= top_hh + 2 and abs(x) + abs(yy) * 1.4 <= top_hw + 9:
                    in_step = True
            tx, ty = cx + x, cy + y
            if in_top:
                ring = max(ax / top_hw, ay / top_hh)
                c = CONC1 if ring < 0.8 else STEEL1
                if (ax + ay) % 7 == 0 and ring < 0.7:
                    c = CONC0
                if y == -top_hh or (ax + ay * 1.4 >= top_hw + 4 and y < 0):
                    c = STEEL2
                cv.put(tx, ty, c)
            elif in_face:
                c = CONC0 if (x + y) % 5 else SLATE1
                if x < -top_hw + 4:
                    c = CONC1  # face do oeste pega a luz
                cv.put(tx, ty, c)
            elif in_step:
                cv.put(tx, ty, SLATE1 if y < top_hh + face + 1 else VOID)
    # engaste de metal no meio do tampo (a esfera fica por cima, orb.png)
    for y in range(-3, 3):
        for x in range(-6, 7):
            if abs(x) + abs(y) * 2 <= 7:
                cv.put(cx + x, cy - 1 + y, STEEL0 if y > -2 else SLATE0)
    # runas de raio gravadas na face
    for (x, y) in [(-8, 10), (-7, 11), (-8, 12), (-7, 13), (7, 10), (8, 11), (7, 12), (8, 13)]:
        cv.put(cx + x, cy + y, AMBER)


def paint_catwalk(cv):
    """Passarela de grelha no sul: da borda da plataforma até a beira da ilha."""
    x0, _ = cv.tex(CATWALK_X - CATWALK_HALF, 0)
    x1, _ = cv.tex(CATWALK_X + CATWALK_HALF, 0)
    for ty in range(cv.h):
        wx, wy = cv.world(x0, ty)
        if wy < PLAT_R - 6.0:
            continue
        if not inside_island(CATWALK_X, wy - 30.0):
            break
        for tx in range(x0, x1 + 1):
            if tx in (x0, x1):
                c = STEEL1
            elif tx in (x0 + 1, x1 - 1):
                c = STEEL0
            else:
                c = STEEL0 if (ty % 3 == 0 or (tx - x0) % 3 == 0) else VOID
                if c == STEEL0 and hash2(tx, ty, 61) > 0.7:
                    c = RUST0
            cv.put(tx, ty, c)
        # pilares a cada 24 texels
        if ty % 24 == 0:
            for tx in (x0 + 2, x1 - 2):
                cv.put(tx, ty, STEEL2)


def brick(cv, tx, ty, x, y, lit):
    """Um texel de parede de tijolo (fiadas de 3 texels, tijolos de 7)."""
    row = y // 3
    if y % 3 == 2:
        return CONC0
    if (x + (row % 2) * 4) % 7 == 6:
        return CONC0
    k = hash2(row, (x + (row % 2) * 4) // 7, 71)
    if k < 0.18:
        return RUST0
    return RUST1 if lit or k > 0.6 else RUST0


def paint_hall(cv, rng):
    """Sala de turbinas em ruínas ao norte: telhado desabado (face de cima), fachada de tijolo com janelas
    quebradas, porta arrombada com a turbina lá dentro, e o transformador a leste."""
    x0, top = cv.tex(HALL[0], HALL[1])
    x1, foot = cv.tex(HALL[2], HALL[3])
    _, roof = cv.tex(0, HALL_ROOF)
    # telhado: face de cima, com buracos que mostram o escuro de dentro e vigas de aço
    for ty in range(roof, top):
        for tx in range(x0, x1):
            n = fbm(tx * 0.09, ty * 0.09, 81)
            if n > 0.62:
                c = VOID if n > 0.68 else SLATE0
                if (tx - x0) % 14 == 0:
                    c = RUST0  # viga exposta
            else:
                c = band(0.3 + (n - 0.3) * 0.8, [SLATE1, STEEL0], tx, ty)
                if (ty - roof) % 6 == 0:
                    c = SLATE1  # chapas do telhado
            if ty == top - 1:
                c = STEEL1  # beiral
            cv.put(tx, ty, c)
        # beirada irregular (paredes quebradas no topo)
    for tx in range(x0, x1):
        bite = int(fbm(tx * 0.2, 3.0, 83) * 6) - 2
        for k in range(max(0, bite)):
            cv.put(tx, roof + k, CLEAR if not inside_island(*cv.world(tx, roof + k)) else SLATE0)
    # fachada de tijolo
    for ty in range(top, foot):
        for tx in range(x0, x1):
            c = brick(cv, tx, ty, tx - x0, ty - top, (tx - x0) < (x1 - x0) * 0.35)
            cv.put(tx, ty, c)
    # cinta de concreto no alto e no pé, pilastras
    for tx in range(x0, x1):
        cv.put(tx, top, CONC1)
        cv.put(tx, top + 1, CONC0)
        cv.put(tx, foot - 1, SLATE0)
        cv.put(tx, foot - 2, CONC0)
    for px_ in range(x0, x1, 26):
        for ty in range(top, foot):
            cv.put(px_, ty, CONC0)
            cv.put(px_ + 1, ty, CONC1)
            cv.put(px_ + 2, ty, CONC0)
    # janelas altas, quebradas (vidro com cacos)
    for wx_ in (-200, -132, 108, 176):
        wx0, wy0 = cv.tex(wx_, HALL[1] + 16)
        for y in range(0, 16):
            for x in range(0, 12):
                c = VOID
                if x in (0, 11) or y in (0, 15):
                    c = STEEL0
                elif x == 6 or y == 7:
                    c = STEEL0  # caixilho
                elif hash2(wx_ + x, y, 91) > 0.82:
                    c = STEEL2  # caco
                elif hash2(wx_ + x, y, 92) > 0.7:
                    c = SLATE1
                cv.put(wx0 + x, wy0 + y, c)
        for x in range(-1, 13):
            cv.put(wx0 + x, wy0 + 16, CONC1)  # peitoril
    # porta grande arrombada: o vão escuro com a turbina dentro
    dx0, dy0 = cv.tex(-48, HALL[1] + 10)
    dx1, dy1 = cv.tex(48, HALL[3] - 2)
    for ty in range(dy0, dy1):
        for tx in range(dx0, dx1):
            edge = int(hash2(tx, 0, 95) * 3) if ty < dy0 + 3 else 0
            if ty < dy0 + edge:
                continue
            cv.put(tx, ty, VOID)
    # a turbina: carcaça redonda de aço vista de lado, com o eixo
    tcx, tcy = cv.tex(0, -440)
    for y in range(-11, 12):
        for x in range(-18, 19):
            d = (x / 18.0) ** 2 + (y / 11.0) ** 2
            if d <= 1.0:
                c = band(0.5 - x / 50.0 - y / 30.0, [SLATE0, STEEL0, STEEL1], tcx + x, tcy + y)
                if d > 0.82:
                    c = SLATE0 if y > 0 else STEEL1
                if abs(y) <= 1 and abs(x) < 15:
                    c = STEEL2 if y == -1 else SLATE0
                cv.put(tcx + x, tcy + y, c)
    # entulho na soleira
    for k in range(40):
        x = rng.randint(dx0 - 6, dx1 + 6)
        y = dy1 + rng.randint(-2, 6)
        cv.put(x, y, rng.choice([RUST0, RUST1, CONC0, CONC1]))
    # lâmpada de emergência (apagada) acima da porta: o jogo acende em EMERGENCY_AT
    lx, ly = cv.tex(-150, -492)
    cv.rect(lx - 3, ly - 2, lx + 3, ly + 2, SLATE0)
    cv.rect(lx - 2, ly - 1, lx + 2, ly + 1, RUST0)
    # transformador: caixa de aço com aletas e três isoladores de cobre
    tx0, ty0 = cv.tex(TRANSFORMER[0] - 30, TRANSFORMER[1] - 30)
    for y in range(0, 30):
        for x in range(0, 30):
            if y < 8:
                c = STEEL1 if y > 0 else STEEL2  # tampo
            else:
                c = STEEL0 if (x % 4) else SLATE1  # aletas
                if x < 2:
                    c = STEEL1
                if y == 29:
                    c = VOID
            if hash2(x, y, 97) > 0.86 and y >= 8:
                c = RUST0
            cv.put(tx0 + x, ty0 + y, c)
    for k in range(3):
        ix = tx0 + 6 + k * 9
        for y in range(-8, 2):
            c = COPPER if y % 2 == 0 else RUST1
            cv.put(ix, ty0 + y, c)
            cv.put(ix + 1, ty0 + y, RUST0 if y % 2 == 0 else COPPER)
        cv.put(ix, ty0 - 9, STEEL2)


def paint_poles(cv, rng):
    """Postes de concreto caídos na rocha, com os cabos soltos até a borda da plataforma."""
    poles = [((392, 236), (452, 96), (362, 168)), ((-380, 250), (-446, 120), (-358, 190))]
    for (a, b, cable_end) in poles:
        ax, ay = cv.tex(*a)
        bx, by = cv.tex(*b)
        pts = line_pts(ax, ay, bx, by)
        for (x, y) in pts:
            for k in range(-1, 3):
                c = CONC1 if k <= 0 else (CONC0 if k == 1 else VOID)
                if k == -1:
                    c = STEEL1
                cv.put(x, y + k, c)
        # travessa e isoladores na ponta
        for k in range(-5, 6):
            cv.put(bx + k, by - 1, RUST0)
            cv.put(bx + k, by, RUST1)
        for k in (-4, 0, 4):
            cv.put(bx + k, by - 2, COPPER)
        # o cabo solto: catenária em texels, até perto da borda
        ex, ey = cv.tex(*cable_end)
        n = 24
        last = None
        for i in range(n + 1):
            u = i / n
            x = int(round(bx + (ex - bx) * u))
            y = int(round(by + (ey - by) * u + math.sin(u * math.pi) * 9))
            if last:
                for (px_, py_) in line_pts(last[0], last[1], x, y):
                    cv.put(px_, py_, VOID)
            last = (x, y)
        cv.put(ex, ey, COPPER)  # a ponta descascada


# ------------------------------------------------------------------ pára-raios e esfera

def make_rod():
    """Pára-raios: 16 × 60 texels, base no pé (8, 59)."""
    w, h = 16, 60
    img = Image.new('RGBA', (w, h), CLEAR)
    cv = Canvas(w, h, 0)
    # base de concreto
    cv.rect(2, 52, 14, 57, CONC1)
    cv.rect(2, 52, 14, 53, STEEL1)
    cv.rect(2, 56, 14, 60, CONC0)
    cv.rect(2, 59, 14, 60, VOID)
    cv.rect(2, 52, 3, 60, CONC1)
    # haste de ferro (2 texels, luz a oeste)
    for y in range(6, 52):
        cv.put(7, y, STEEL1)
        cv.put(8, y, STEEL0)
    # isoladores (discos) e bobina de cobre
    for y in (40, 44, 48):
        for x in range(5, 11):
            cv.put(x, y, STEEL2 if x < 8 else STEEL1)
        for x in range(5, 11):
            cv.put(x, y + 1, SLATE0)
    for y in range(14, 30):
        for x in range(4, 12):
            c = COPPER if (y % 2 == 0) else RUST1
            if x == 4 or x == 11:
                c = RUST0
            if x == 5 and y % 2 == 0:
                c = YELLOW if False else COPPER
            cv.put(x, y, c)
    for x in range(4, 12):
        cv.put(x, 13, STEEL1)
        cv.put(x, 30, STEEL0)
    # caixa da lâmpada de aviso (apagada: vermelho fosco)
    cv.rect(5, 33, 11, 38, SLATE0)
    cv.rect(6, 34, 10, 37, RUST0)
    cv.put(6, 34, RUST1)
    # ponta
    for y in range(1, 6):
        cv.put(7, y, STEEL2 if y < 3 else STEEL1)
        cv.put(8, y, STEEL0)
    cv.put(7, 0, STEEL2)
    for x in (6, 9):
        cv.put(x, 5, STEEL0)
    return cv.img


def make_orb():
    """A esfera do trovão (14 × 14 texels por quadro): apagada, acendendo, acesa."""
    s = 14
    img = Image.new('RGBA', (s * 3, s), CLEAR)
    px = img.load()
    for f in range(3):
        for y in range(s):
            for x in range(s):
                dx, dy = x - 6.5, y - 6.0
                d = math.hypot(dx, dy)
                if d > 5.6 or y > 12:
                    continue
                lit = (-dx * 0.5 - dy * 0.8) / 5.6  # luz do alto, à esquerda
                if f == 0:
                    c = band(0.45 + lit * 0.5, [RUST0, AMBER, COPPER], x, y)
                    if d > 4.8:
                        c = RUST0
                elif f == 1:
                    core = d < 3.0
                    c = YELLOW if core else band(0.5 + lit * 0.5, [AMBER, COPPER, YELLOW], x, y)
                    if d > 4.8:
                        c = AMBER
                else:
                    c = WHITE if d < 2.2 else (YELLOW if d < 4.8 else COPPER)
                px[f * s + x, y] = c
        # brilho especular e as garras do engaste na frente
        px[f * s + 4, 3] = WHITE if f else (STEEL2)
        for (x, y) in [(2, 10), (3, 11), (11, 10), (10, 11), (6, 12), (7, 12), (6, 13), (7, 13)]:
            px[f * s + x, y] = STEEL1 if y < 12 else STEEL0
    return img


# ------------------------------------------------------------------ montagem

def make_plant(rng, circ, emb):
    cv = Canvas(HALF, HALF, HALF)  # 640 texels = ±640 px
    paint_rock(cv, rng)
    paint_hall(cv, rng)
    paint_poles(cv, rng)
    paint_platform(cv, rng)
    paint_wiring(cv, circ, emb)
    paint_altar(cv)
    paint_catwalk(cv)
    return cv.img


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--out', default=os.path.join(os.path.dirname(__file__), '..', 'assets', 'arena', 'zapdos'))
    ap.add_argument('--only', default='')
    args = ap.parse_args()
    os.makedirs(args.out, exist_ok=True)
    only = set(x for x in args.only.split(',') if x)
    circ = circuit_texels()
    emb = emblem_texels()

    def want(name):
        return not only or name in only

    if want('plant'):
        make_plant(random.Random(SEED), circ, emb).save(os.path.join(args.out, 'plant.png'))
        print('plant.png')
    if want('circuit'):
        make_circuit(circ, emb).save(os.path.join(args.out, 'circuit.png'))
        print('circuit.png')
    if want('rod'):
        make_rod().save(os.path.join(args.out, 'rod.png'))
        print('rod.png')
    if want('orb'):
        make_orb().save(os.path.join(args.out, 'orb.png'))
        print('orb.png')


if __name__ == '__main__':
    main()
