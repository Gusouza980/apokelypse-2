#!/usr/bin/env python3
"""Arte da Câmara Funda das Ilhas Espuma, a arena do Articuno na fenda
(roteiro "Articuno — O Gelo que Respira" em docs/plans/2026-12-11-articuno-pixel-art.md).

Tudo gerado por código, com seed fixa (144): rodar de novo dá os mesmos arquivos. Precisa do Pillow.
Pixel art de verdade: cada texel é 1 px de arte (= 2 px de mundo, PmdSprite.ART), cores só da paleta
abaixo (12 cores de cenário + as 2 luzes, que só aparecem nos efeitos e nas rachaduras), volume por
bandas, xadrez e Bayer; nada de degradê liso nem antisserrilhado.

Uso:
    python3 tools/gen_articuno_art.py [--out assets/arena/articuno] [--only grotto,frost,...]

Saída (PNG, 1 texel = 2 px de mundo):
- grotto.png      640 × 640 (cobre ±640 px): o lago congelado (gelo escuro, água por baixo, bolhas presas,
                  o oval de luz do buraco do teto), o anel de rocha com geada nas fendas, montes de neve e
                  poças de gelo, as paredes com a face sul e a franja de pingentes, o canal do mar com
                  espuma, a rampa molhada e as 2 pedras de Força. Opaca até a borda (rocha e abismo).
- frost.png       352 × 352 (cobre ±352 px), dados do shader do chão (articuno_ice.gdshader), sem cor:
                  R = quando a geada chega (0–1 na janela FROST_T, com os saltos das expirações e das
                  batidas gravados), G = desenho das penas (0, 1/3, 2/3, 1), B = lago (1) ou rocha (0),
                  A = 0 fora do disco da arena; 1 no disco sem corrente; 64–255 nas duas faixas da
                  corrente sob o gelo (posição através da faixa).
- falls.png       5 quadros × 160 × 128: a face da cachoeira congelada (0 inteira, 1–3 rachaduras,
                  4 aberta). O gelo diante do Articuno é uma retícula (texels opacos e vazados em xadrez).
- falls_back.png  160 × 128: a alcova atrás da cachoeira (transparente fora da cavidade).
- pillar.png      4 quadros × 32 × 64: coluna de gelo (0 limpa, 1 com geada, 2 rachada, 3 quebrada); pé em (16, 60).
- shard.png       6 quadros × 8 × 8: lasca de gelo em 6 poses de giro.
"""

import argparse
import math
import os
import random

from PIL import Image

SEED = 144
TAU = math.pi * 2.0


# ------------------------------------------------------------------ paleta (12 cores + 2 luzes)
def hexc(h):
    h = h.lstrip('#')
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), 255)


ABYSS = hexc('#070b16')    # 1 abismo: água funda, alcova, sombra mais escura
ROCK0 = hexc('#121a2e')    # 2 rocha escura
ROCK1 = hexc('#1f2c45')    # 3 rocha
ROCK2 = hexc('#33476a')    # 4 rocha clara, gelo velho na sombra
FROST0 = hexc('#4f6a94')   # 5 geada na sombra
ICE0 = hexc('#2a5578')     # 6 gelo fundo (lago)
ICE1 = hexc('#3f7ea6')     # 7 gelo
ICE2 = hexc('#6fa9cc')     # 8 gelo claro
FROST1 = hexc('#a8d2e8')   # 9 geada
SNOW = hexc('#dcecf6')     # 10 neve
SEA = hexc('#3a6b6a')      # 11 mar do canal sul
FOAM = hexc('#8fc1b8')     # 12 espuma do mar
LIGHT_A = hexc('#f2fbff')  # luz A: branco gelado
LIGHT_B = hexc('#9ff3ff')  # luz B: ciano frio
CLEAR = (0, 0, 0, 0)
# do mais escuro ao mais claro (a luz do teto sobe um ou dois degraus nesta escada)
LADDER = [ABYSS, ROCK0, ROCK1, ICE0, ICE1, ICE2, FROST1, SNOW]

# ------------------------------------------------------------------ geometria (px de ARTE, centro da arena em 0,0)
# Mesmos números de scripts/articuno_grotto.gd (lá em px de mundo = 2 × estes).
HALF = 320            # grotto.png cobre ±HALF de arte (±640 de mundo)
LAKE_R = 116.0        # lago congelado (232 px de mundo)
RING_R = 176.0        # borda do anel de rocha (352 px de mundo: o raio da arena da fenda)
FACE_H = 48           # altura (de tela) da face das paredes ao norte
FALLS_W, FALLS_H = 160, 128
FALLS_BASE = (0, -186)  # pé da cachoeira (0, −372 de mundo)
OVAL_C = (12.0, -20.0)  # oval de luz do buraco do teto ((24, −40) de mundo)
OVAL_R = (60.0, 42.0)   # 240 × 168 px de mundo
RAMP_Y = (160, 240)     # a rampa do sul
SEA_Y0 = 236
BOULDERS = [(-52, 174), (56, 180)]  # pedras de Força ((−104, 348) e (112, 360) de mundo)
# Janela do Articuno dentro do gelo (coordenadas do quadro de falls.png): o corpo dormindo (Idle, linha 0,
# quadro 3, pés em (0, −392) de mundo e 40 de altura) ocupa x 62–101, y 64–107.
SLEEP_SHEET = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'pokemon', '144', 'Idle.png')
SLEEP_FRAME = (3, 0, 88, 88)   # coluna, linha, largura e altura do quadro
SLEEP_ANCHOR = (43, 47)        # floor(ax), floor(ay) de data/sprites_meta.json
SLEEP_AT = (80, 98)            # onde a âncora cai no quadro de falls.png (pés em (0, −392), 40 px de altura)
WINDOW_GROW = 3                # texels de folga da retícula em volta do corpo
# Chegada da geada (s): progresso `s` (0 no norte do anel, ~1,2 no sul) → instante. Os degraus são os
# saltos das expirações (6,0 e 7,4) e das batidas (7,7 e 8,25) de scripts/articuno_cue.gd.
FROST_T = (4.3, 8.4)
FROST_KEYS = [(0.0, 4.3), (0.40, 5.4), (0.46, 6.0), (0.56, 6.15), (0.62, 6.6), (0.76, 7.0), (0.80, 7.4),
              (0.86, 7.55), (0.88, 7.7), (0.98, 7.8), (1.03, 8.25), (1.14, 8.33), (1.22, 8.4)]


def clamp(v, a, b):
    return a if v < a else b if v > b else v


def hash2(x, y, s=0):
    h = (int(x) * 374761393 + int(y) * 668265263 + s * 2147483647) & 0xFFFFFFFF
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


BAYER4 = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]


def bayer(x, y):
    return (BAYER4[y & 3][x & 3] + 0.5) / 16.0


def band(v, colors, x, y, soft=0.3):
    """Cor de `colors` (escura → clara) para o valor 0..1: faixas chapadas, com Bayer só numa beirada
    estreita (`soft`) entre uma faixa e a outra."""
    f = clamp(v, 0.0, 0.999) * (len(colors) - 1)
    i = int(f)
    frac = f - i
    lo, hi = 0.5 - soft * 0.5, 0.5 + soft * 0.5
    if frac > hi or (frac > lo and (frac - lo) / max(hi - lo, 1e-6) > bayer(x, y)):
        if i + 1 < len(colors):
            i += 1
    return colors[i]


def lighter(c, steps=1):
    if c not in LADDER:
        return c
    return LADDER[min(LADDER.index(c) + steps, len(LADDER) - 1)]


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


class Canvas:
    """Imagem com origem no centro: (x, y) em px de arte, y para baixo."""

    def __init__(self, w, h, ox, oy):
        self.img = Image.new('RGBA', (w, h), CLEAR)
        self.px = self.img.load()
        self.w, self.h = w, h
        self.ox, self.oy = ox, oy

    def put(self, x, y, c):
        tx, ty = x + self.ox, y + self.oy
        if 0 <= tx < self.w and 0 <= ty < self.h:
            self.px[tx, ty] = c

    def get(self, x, y):
        tx, ty = x + self.ox, y + self.oy
        if 0 <= tx < self.w and 0 <= ty < self.h:
            return self.px[tx, ty]
        return CLEAR


# ------------------------------------------------------------------ formas da gruta

def lake_edge(a):
    return LAKE_R + 2.5 * math.sin(a * 5.0 + 0.6) + 1.8 * math.sin(a * 9.0 + 2.0) + 1.2 * math.sin(a * 17.0 + 1.0)


def ring_edge(a):
    return RING_R + 3.0 * math.sin(a * 4.0 + 1.3) + 2.0 * math.sin(a * 7.0 + 0.2) + 1.5 * math.sin(a * 13.0 + 2.2)


def ramp_half(y):
    return 24.0 + max(0.0, 176.0 - y) * 0.9 + 1.5 * math.sin(y * 0.33)


def is_lake(x, y):
    return math.hypot(x, y) < lake_edge(math.atan2(y, x))


def in_disc(x, y):
    return math.hypot(x, y) < ring_edge(math.atan2(y, x))


def is_floor(x, y):
    if in_disc(x, y):
        return True
    if RAMP_Y[0] <= y < RAMP_Y[1] and abs(x) < ramp_half(y):
        return True
    if (x / 86.0) ** 2 + ((y - 170.0) / 22.0) ** 2 < 1.0:  # a boca da gruta, onde ficam as pedras de Força
        return True
    if (x / 88.0) ** 2 + ((y + 176.0) / 16.0) ** 2 < 1.0:  # o chão sob a cachoeira
        return True
    return False


def is_sea(x, y):
    if y < SEA_Y0:
        return False
    half = 62.0 + (y - SEA_Y0) * 0.95 + 6.0 * math.sin(y * 0.21)
    return abs(x - 4.0 * math.sin(y * 0.09)) < half


def oval_e(x, y):
    return ((x + 0.5 - OVAL_C[0]) / OVAL_R[0]) ** 2 + ((y + 0.5 - OVAL_C[1]) / OVAL_R[1]) ** 2


def voronoi(x, y, cell_n, aspect, seed):
    """Célula de Voronoi (grade com jitter) do ponto: (cx, cy, distância até a borda da célula).
    `aspect` > 1 achata as células na vertical (lajes vistas em 3/4); < 1 as estica (colunas de rocha)."""
    cx, cy = math.floor(x / cell_n), math.floor(y / cell_n)
    best = (1e9, 0, 0)
    second = 1e9
    for j in range(-1, 2):
        for i in range(-1, 2):
            sx = (cx + i) * cell_n + 1.5 + hash2(cx + i, cy + j, seed) * (cell_n - 3)
            sy = (cy + j) * cell_n + 1.5 + hash2(cx + i, cy + j, seed + 2) * (cell_n - 3)
            d = (x - sx) ** 2 + ((y - sy) * aspect) ** 2
            if d < best[0]:
                second = best[0]
                best = (d, cx + i, cy + j)
            elif d < second:
                second = d
    return best[1], best[2], math.sqrt(second) - math.sqrt(best[0])


# ------------------------------------------------------------------ grotto.png

WALL, FLOOR, SEA_K = 0, 1, 2


def make_grotto(rng):
    n = HALF * 2
    cv = Canvas(n, n, HALF, HALF)
    kind = [[WALL] * n for _ in range(n)]
    for ty in range(n):
        for tx in range(n):
            x, y = tx - HALF + 0.5, ty - HALF + 0.5
            if is_floor(x, y):
                kind[ty][tx] = FLOOR
            elif is_sea(x, y):
                kind[ty][tx] = SEA_K
    # face das paredes (vista 3/4): parede com chão ou mar até FACE_H texels abaixo
    face = [[0] * n for _ in range(n)]
    for tx in range(n):
        for ty in range(n):
            if kind[ty][tx] != WALL:
                continue
            for k in range(1, FACE_H + 1):
                if ty + k < n and kind[ty + k][tx] != WALL:
                    face[ty][tx] = k
                    break
    # distância (chamfer) do topo das paredes até o espaço aberto ou a face
    big = 10 ** 6
    dist = [[0 if (kind[ty][tx] != WALL or face[ty][tx]) else big for tx in range(n)] for ty in range(n)]
    for ty in range(n):
        for tx in range(n):
            d = dist[ty][tx]
            if d == 0:
                continue
            if tx > 0:
                d = min(d, dist[ty][tx - 1] + 3)
            if ty > 0:
                d = min(d, dist[ty - 1][tx] + 3)
                if tx > 0:
                    d = min(d, dist[ty - 1][tx - 1] + 4)
                if tx < n - 1:
                    d = min(d, dist[ty - 1][tx + 1] + 4)
            dist[ty][tx] = d
    for ty in range(n - 1, -1, -1):
        for tx in range(n - 1, -1, -1):
            d = dist[ty][tx]
            if d == 0:
                continue
            if tx < n - 1:
                d = min(d, dist[ty][tx + 1] + 3)
            if ty < n - 1:
                d = min(d, dist[ty + 1][tx] + 3)
                if tx < n - 1:
                    d = min(d, dist[ty + 1][tx + 1] + 4)
                if tx > 0:
                    d = min(d, dist[ty + 1][tx - 1] + 4)
            dist[ty][tx] = d

    # --- paredes
    for ty in range(n):
        for tx in range(n):
            if kind[ty][tx] != WALL:
                continue
            x, y = tx - HALF, ty - HALF
            h = face[ty][tx]
            if h:
                # face sul: colunas irregulares de rocha, aresta clara em cima, sombra de contato embaixo
                sx, sy, edge = voronoi(x, y, 15, 0.62, 51)
                tone = hash2(sx, sy, 53)
                c = ROCK1 if tone < 0.74 else ROCK2
                if edge < 1.25:
                    c = ROCK0
                else:
                    sx2, sy2, _ = voronoi(x - 1, y - 1, 15, 0.62, 51)
                    if (sx2, sy2) != (sx, sy):
                        c = ROCK2 if c == ROCK1 else FROST0  # aresta de cima/esquerda do bloco
                    elif hash2(x, y, 55) > 0.95:
                        c = ROCK0
                if h < 30 and c != FROST0:
                    # a face escurece para baixo (2 degraus)
                    if c == ROCK2:
                        c = ROCK1
                    elif c == ROCK1 and (h < 15 or (x + y) & 1):
                        c = ROCK0
                    elif c == ROCK0 and h < 15 and (x + y) & 1:
                        c = ABYSS
                if h <= 4:
                    c = ROCK0 if (h < 3 or (x + y) & 1) else c
                if h >= FACE_H - 1:
                    c = ROCK2 if h == FACE_H - 1 else FROST0  # aresta de cima da parede
                elif edge >= 1.25 and fbm(x * 0.06, y * 0.11, 57) > 0.68 and (x + y) & 1:
                    c = FROST0  # geada escorrida na rocha (manchas)
                cv.put(x, y, c)
                continue
            d = dist[ty][tx] / 3.0
            v = 1.0 - d / 96.0
            c = band(v, [ABYSS, ABYSS, ROCK0, ROCK0], x, y, 0.7)
            if d < 64.0 and c == ROCK0:
                # blocos do topo: juntas escuras e alguma aresta clara perto da borda
                sx, sy, edge = voronoi(x, y, 17, 1.3, 61)
                if edge < 1.2:
                    c = ABYSS
                elif d < 12.0 and hash2(sx, sy, 62) > 0.6:
                    c = ROCK1 if (d < 6.0 or (x + y) & 1) else ROCK0
            if d < 1.6:
                c = ROCK1 if hash2(x, y, 63) > 0.25 else ROCK2  # a aresta junto ao chão
            cv.put(x, y, c)

    # --- anel de rocha (lajes irregulares)
    def slab(x, y):
        return voronoi(x, y, 11, 1.5, 71)

    for ty in range(n):
        for tx in range(n):
            if kind[ty][tx] != FLOOR:
                continue
            x, y = tx - HALF, ty - HALF
            if is_lake(x + 0.5, y + 0.5):
                continue
            sx, sy, edge = slab(x, y)
            tone = hash2(sx, sy, 75)
            wet = fbm(x * 0.03, y * 0.03, 77)
            c = ROCK1
            if tone > 0.86 and wet > 0.4:
                c = ROCK2
            elif wet < 0.32:
                c = ROCK0 if ((x + y) & 1 or tone < 0.3) else ROCK1
            if edge < 1.2:
                # fenda entre as lajes: escura, com geada em manchas
                c = FROST0 if fbm(x * 0.05 + 3.0, y * 0.05, 79) > 0.62 and hash2(x, y, 81) > 0.3 else ROCK0
            elif c == ROCK2:
                sx2, sy2, _ = slab(x - 1, y - 1)
                if (sx2, sy2) != (sx, sy):
                    c = FROST0  # aresta de cima/esquerda da laje clara
            elif hash2(x, y, 83) > 0.985:
                c = ROCK0
            cv.put(x, y, c)

    # --- a rampa do sul: degraus de pedra molhada
    for y in range(RAMP_Y[0] + 6, RAMP_Y[1]):
        half = int(ramp_half(y + 0.5))
        for x in range(-half, half):
            if in_disc(x + 0.5, y + 0.5) and y < 172:
                continue
            step = (y - RAMP_Y[0]) % 6
            c = ROCK2 if step in (1, 2) else ROCK1
            if step == 0:
                c = FROST0 if hash2(x // 3, y, 85) > 0.25 else ROCK2  # o lábio molhado do degrau
            elif step == 5:
                c = ROCK0
            elif hash2(x, y, 87) > 0.9:
                c = ROCK0 if step > 2 else FROST0
            if abs(x) >= half - 2 or x == -half:
                c = ROCK0
            if y >= SEA_Y0 - 6 and step in (0, 1) and hash2(x // 2, y, 89) > 0.5:
                c = ICE2 if step == 0 else FROST0  # brilho de água perto do mar
            cv.put(x, y, c)

    # --- o lago congelado
    for ty in range(n):
        for tx in range(n):
            x, y = tx - HALF, ty - HALF
            xf, yf = x + 0.5, y + 0.5
            r = math.hypot(xf, yf)
            if r > LAKE_R + 8.0:
                continue
            le = lake_edge(math.atan2(yf, xf))
            if r >= le:
                if r < le + 1.5 and kind[ty][tx] == FLOOR:
                    cv.put(x, y, ROCK0 if hash2(x, y, 91) > 0.3 else FROST0)  # a margem
                continue
            shallow = (r / le) ** 3
            deep = fbm(xf * 0.022 + 2.0, yf * 0.03, 93)
            v = 0.2 + 0.5 * shallow + 0.5 * (deep - 0.45)
            c = band(v, [ROCK0, ROCK1, ICE0, ICE0, ICE1], x, y, 0.45)
            if le - r < 1.6:
                c = FROST1 if hash2(x, y, 95) > 0.45 else ICE2
            elif le - r < 4.0:
                c = ICE1 if c != ICE1 else ICE2
            cv.put(x, y, c)
    # rachaduras do gelo: passeios longos de segmentos retos, com ramos
    def crack(x, y, d, steps, tone):
        for _ in range(steps):
            seg = rng.randint(6, 16)
            x1, y1 = int(round(x + math.cos(d) * seg)), int(round(y + math.sin(d) * seg))
            for (px_, py_) in line_pts(int(round(x)), int(round(y)), x1, y1):
                if math.hypot(px_, py_) < lake_edge(math.atan2(py_, px_)) - 3.0:
                    cur = cv.get(px_, py_)
                    cv.put(px_, py_, lighter(cur, 1) if cur in (ROCK0, ROCK1, ICE0) else cur)
                    if tone and hash2(px_, py_, 97) > 0.7:
                        cv.put(px_, py_, ICE2)
            x, y = x1, y1
            if rng.random() < 0.3 and steps > 2:
                crack(x, y, d + rng.choice((-1.0, 1.0)) * rng.uniform(0.7, 1.2), steps // 2, False)
            d += rng.uniform(-0.5, 0.5)

    for _ in range(9):
        a = rng.uniform(0, TAU)
        r0 = rng.uniform(20.0, 100.0)
        crack(math.cos(a) * r0, math.sin(a) * r0, rng.uniform(0, TAU), rng.randint(4, 8), True)
    # bolhas presas no gelo: colunas de 3–7 bolhas, a de cima mais clara
    for _ in range(96):
        a = rng.uniform(0, TAU)
        r0 = math.sqrt(rng.random()) * (LAKE_R - 10.0)
        bx, by = int(math.cos(a) * r0), int(math.sin(a) * r0)
        count = rng.randint(3, 7)
        lean = rng.choice((-1, 0, 0, 1))
        for i in range(count):
            px_, py_ = bx + (lean * i) // 2 + rng.choice((0, 0, 1)), by + i * rng.choice((2, 2, 3))
            if not is_lake(px_ + 0.5, py_ + 2.5) or math.hypot(px_, py_) > LAKE_R - 6.0:
                break
            c = SNOW if i == 0 else (FROST1 if i < 2 else (ICE2 if i < 4 else ICE1))
            cv.put(px_, py_, c)
            if i == 0 and rng.random() < 0.45:
                cv.put(px_ + 1, py_, FROST1)
                cv.put(px_, py_ + 1, ICE2)
    # o oval de luz do buraco do teto: núcleo (+1 e +2 em xadrez), meio (+1), borda (+1 em xadrez)
    for y in range(int(OVAL_C[1] - OVAL_R[1]) - 1, int(OVAL_C[1] + OVAL_R[1]) + 2):
        for x in range(int(OVAL_C[0] - OVAL_R[0]) - 1, int(OVAL_C[0] + OVAL_R[0]) + 2):
            e = oval_e(x, y)
            if e >= 1.0:
                continue
            c = cv.get(x, y)
            odd = (x + y) & 1
            if e < 0.36:
                c = lighter(c, 2 if odd else 1)
            elif e < 0.74:
                c = lighter(c, 1)
            elif odd:
                c = lighter(c, 1)
            cv.put(x, y, c)

    # --- poças de gelo e montes de neve no anel
    for (px_, py_, rw) in [(-150, -30, 7), (138, 62, 6), (-96, 126, 6), (60, -146, 5), (150, -58, 5), (-128, -92, 5), (104, 122, 5)]:
        for yy in range(-3, 4):
            half = int(rw * math.sqrt(max(0.0, 1.0 - (yy / 3.4) ** 2)))
            for xx in range(-half, half + 1):
                c = ICE0
                if yy == -3 or abs(xx) == half:
                    c = ROCK0
                elif yy == -2 and abs(xx) < half - 1:
                    c = ICE1
                cv.put(px_ + xx, py_ + yy, c)
        cv.put(px_ - rw // 2, py_ - 2, ICE2)
        cv.put(px_ - rw // 2 + 1, py_ - 2, FROST1)

    def mound(mx, my, w, h):
        for yy in range(-h, 1):
            half = int(w * math.sqrt(max(0.0, 1.0 - (yy / (h + 0.5)) ** 2)))
            for xx in range(-half, half + 1):
                if kind[my + yy + HALF][mx + xx + HALF] != FLOOR:
                    continue
                c = FROST1
                if yy <= -h + 1 or (xx < -half // 3 and yy < -h // 2):
                    c = SNOW
                elif xx > half * 0.55 or yy == 0:
                    c = FROST0
                cv.put(mx + xx, my + yy, c)

    for k in range(15):
        a = -math.pi * (0.04 + 0.92 * (k + rng.uniform(0.1, 0.9)) / 15.0)  # arco norte, encostados na parede
        r0 = ring_edge(a) - rng.uniform(1.0, 5.0)
        if abs(math.cos(a) * r0) < 84 and math.sin(a) < -0.8:
            continue  # o pé da cachoeira fica livre
        mound(int(math.cos(a) * r0), int(math.sin(a) * r0) + 4, rng.randint(7, 14), rng.randint(3, 5))
    for a in (0.3, 0.75, 2.5, 2.9, 0.05, 3.1):
        r0 = ring_edge(a) - 4.0
        mound(int(math.cos(a) * r0), int(math.sin(a) * r0), rng.randint(6, 10), rng.randint(3, 4))

    # --- franja de pingentes na borda de cima da face
    for tx in range(n):
        for ty in range(1, n):
            if face[ty][tx] != FACE_H:
                continue
            x, y = tx - HALF, ty - HALF
            if abs(x) < 60 and y < -150:
                break  # atrás da cachoeira
            g = hash2(x // 2, 0, 101)
            if g < 0.3:
                break
            length = 4 + int(hash2(x // 2, 1, 103) * 15.0 * (0.35 + fbm(x * 0.05, 0.0, 105)))
            for k in range(length):
                c = ICE2 if (x & 1) == 0 else ICE1
                if k == 0:
                    c = FROST1
                elif k >= length - 2:
                    c = FROST1 if (x & 1) == 0 and k == length - 1 else ICE1
                if (x & 1) == 1 and k >= length - 2:
                    continue  # ponta fina
                cv.put(x, y + k, c)
            break

    # --- o canal do mar: água escura, ondas e espuma
    for ty in range(n):
        for tx in range(n):
            if kind[ty][tx] != SEA_K:
                continue
            x, y = tx - HALF, ty - HALF
            depth = (y - SEA_Y0) / 84.0
            v = 1.0 - depth * 0.85 + 0.25 * (fbm(x * 0.05, y * 0.12, 111) - 0.5)
            c = band(v, [ABYSS, ROCK0, ROCK1, SEA, SEA], x, y, 0.6)
            wave = hash2((x + (y // 3) * 5) // 7, y // 3, 113)
            if y % 3 == 0 and wave > 0.62 and (x + (y // 3) * 5) % 7 < 2 + int(wave * 4.0) and depth < 0.8:
                c = FOAM if depth < 0.5 or (x + y) & 1 else c
            near = False
            for k in (1, 2, 3):
                if kind[ty][max(tx - k, 0)] != SEA_K or kind[ty][min(tx + k, n - 1)] != SEA_K or kind[max(ty - k, 0)][tx] != SEA_K:
                    near = True
            if near and depth < 0.9 and hash2(x, y // 2, 115) > 0.35:
                c = FOAM if hash2(x, y, 117) > 0.25 else SNOW
            cv.put(x, y, c)
    # espuma ao pé da rampa
    for x in range(-34, 35):
        thick = 2 + int(2.5 * fbm(x * 0.2, 0.0, 119))
        for k in range(thick):
            y = RAMP_Y[1] - 3 + k + int(1.5 * math.sin(x * 0.5))
            if hash2(x, y, 121) > 0.18:
                cv.put(x, y, SNOW if k == 0 and hash2(x, y, 123) > 0.4 else FOAM)

    # --- as 2 pedras de Força, com o sulco de quando foram empurradas e o buraco onde pararam
    for (bx, by) in BOULDERS:
        side = -1 if bx < 0 else 1
        for (px_, py_) in line_pts(side * 22, by + 3, bx - side * 9, by + 3) + line_pts(side * 22, by - 4, bx - side * 9, by - 4):
            if kind[py_ + HALF][px_ + HALF] == FLOOR and hash2(px_, py_, 125) > 0.12:
                cv.put(px_, py_, ROCK0)
                if hash2(px_, py_, 127) > 0.55:
                    cv.put(px_, py_ + 1, ROCK2)
        for yy in range(-3, 6):
            half = int(13 * math.sqrt(max(0.0, 1.0 - ((yy - 1) / 4.5) ** 2)))
            for xx in range(-half, half + 1):
                cv.put(bx + xx, by + yy + 2, ABYSS if abs(xx) < half - 1 else ROCK0)
        rad = 10.5
        for yy in range(-11, 11):
            for xx in range(-11, 12):
                dd = math.hypot(xx, yy * 1.08)
                if dd > rad:
                    continue
                lit = (-xx * 0.55 - yy * 0.8) / rad + 0.15 * (hash2(bx + xx, by + yy, 129) - 0.5)
                c = band(0.55 + 0.6 * lit, [ROCK0, ROCK1, ROCK2, FROST0, ICE2], bx + xx, by + yy - 5, 0.25)
                if dd > rad - 1.0:
                    c = ABYSS if yy > -3 else ROCK2
                cv.put(bx + xx, by + yy - 5, c)
        # a rachadura da pedra e a geada no alto
        for (px_, py_) in line_pts(bx - 2, by - 12, bx + 2, by - 6) + line_pts(bx + 2, by - 6, bx - 1, by + 1):
            cv.put(px_, py_, ROCK0)
        for xx in range(-5, 4):
            if hash2(bx + xx, by, 131) > 0.3:
                cv.put(bx + xx, by - 15, SNOW if xx < 0 else FROST1)
                cv.put(bx + xx, by - 14, FROST1 if xx < 0 else FROST0)

    # --- a borda da arte some no abismo
    for ty in range(n):
        for tx in range(n):
            x, y = tx - HALF, ty - HALF
            m = max(abs(x + 0.5), abs(y + 0.5))
            if m > HALF - 22 and (m > HALF - 8 or (m - (HALF - 22)) / 14.0 > bayer(x, y)):
                cv.put(x, y, ABYSS)
    return cv.img


# ------------------------------------------------------------------ frost.png

HEX = [(1.0, 0.0), (0.5, 0.866), (-0.5, 0.866), (-1.0, 0.0), (-0.5, -0.866), (0.5, -0.866)]


def frost_time(x, y):
    """Instante (s) em que a geada chega ao texel (x, y) de arte."""
    s = (y + RING_R) / (RING_R * 2.0) + 0.2 * math.exp(-(x / 55.0) ** 2) + 0.07 * (fbm(x * 0.04, y * 0.04, 141) - 0.5)
    s = clamp(s, 0.0, FROST_KEYS[-1][0])
    for i in range(len(FROST_KEYS) - 1):
        s0, t0 = FROST_KEYS[i]
        s1, t1 = FROST_KEYS[i + 1]
        if s <= s1:
            return t0 + (t1 - t0) * (s - s0) / (s1 - s0)
    return FROST_KEYS[-1][1]


def current_v(x, y):
    """Posição (0–1) através de uma das duas faixas da corrente sob o gelo, ou −1 fora delas."""
    if math.hypot(x, y) > LAKE_R - 9.0:
        return -1.0
    for (yc, amp, k, ph, half) in ((-50.0, 13.0, 0.016, 0.5, 19.0), (46.0, 11.0, 0.019, 2.1, 15.0)):
        c = yc + amp * math.sin(x * k * TAU / 2.0 + ph)
        if abs(y - c) < half:
            return (y - c + half) / (half * 2.0)
    return -1.0


def make_frost(rng):
    n = int(RING_R) * 2
    half = n // 2
    level = [[0] * n for _ in range(n)]
    cell = 5
    occ = set()

    def ok(x, y):
        return in_disc(x + 0.5, y + 0.5) and math.hypot(x, y) < RING_R - 2.0

    def mark(x, y, lv):
        tx, ty = x + half, y + half
        if 0 <= tx < n and 0 <= ty < n and ok(x, y):
            level[ty][tx] = max(level[ty][tx], lv)

    def frond(x0, y0, d, length, on_rock):
        dx, dy = HEX[d]
        stem = line_pts(x0, y0, int(round(x0 + dx * length)), int(round(y0 + dy * length)))
        stem = [p for p in stem if ok(*p)]
        if len(stem) < 6:
            return None
        hits = sum(1 for (px_, py_) in stem[3:] if (px_ // cell, py_ // cell) in occ)
        if hits > len(stem) * 0.3:
            return None
        for (px_, py_) in stem:
            occ.add((px_ // cell, py_ // cell))
            mark(px_, py_, 2 if on_rock else 3)
        tips = []
        for i in range(2, len(stem) - 1, 3):
            u = i / len(stem)
            for side in (-1, 1):
                if rng.random() < 0.12:
                    continue
                bd = (d + side) % 6
                bl = (2.0 + (0.5 + 0.5 * rng.random()) * length * 0.42 * (1.0 - u) ** 0.7)
                bx, by = HEX[bd]
                sx, sy = stem[i]
                barb = line_pts(sx, sy, int(round(sx + bx * bl)), int(round(sy + by * bl)))
                for j, (px_, py_) in enumerate(barb[1:]):
                    mark(px_, py_, 1 if on_rock else 2)
                    occ.add((px_ // cell, py_ // cell))
                    if j % 3 == 2 and bl > 6.0:
                        for s2 in (-1, 1):
                            nx, ny = HEX[(bd + s2) % 6]
                            for (qx, qy) in line_pts(px_, py_, int(round(px_ + nx * 2.4)), int(round(py_ + ny * 2.4)))[1:]:
                                mark(qx, qy, 1)
                if bl > 7.0 and bd in (0, 1, 2, 3):
                    tips.append((barb[-1][0], barb[-1][1], bd))
        return stem[-1], tips

    queue = []
    for x in range(-156, 157, 12):
        y = -int(math.sqrt(max(RING_R ** 2 - x * x, 0.0))) + 3
        queue.append((x + rng.randint(-3, 3), y, rng.choice((1, 2))))
    guard = 0
    while guard < 40:
        guard += 1
        while queue:
            x, y, d = queue.pop(0)
            rock = not is_lake(x + 0.5, y + 0.5)
            if rock and rng.random() < 0.3:
                continue
            res = frond(x, y, d, rng.randint(10, 17) if rock else rng.randint(15, 30), rock)
            if res is None:
                continue
            tip, tips = res
            nd = {1: 2, 2: 1}.get(d, rng.choice((1, 2)))
            if rng.random() < 0.18:
                nd = rng.choice((0, 3))
            queue.append((tip[0], tip[1], nd))
            rng.shuffle(tips)
            for t in tips[:2]:
                queue.append(t)
        # vãos: semeia onde ainda não há pena (de norte para sul)
        free = []
        for cy in range(-half // cell, half // cell):
            for cx in range(-half // cell, half // cell):
                x, y = cx * cell + 2, cy * cell + 2
                if not ok(x, y) or (cx, cy) in occ:
                    continue
                if all((cx + i, cy + j) not in occ for i in (-1, 0, 1) for j in (-1, 0, 1)):
                    free.append((x, y))
        if not free:
            break
        for (x, y) in free[::3]:
            queue.append((x, y, rng.choice((1, 2, 1, 2, 0, 3))))

    img = Image.new('RGBA', (n, n), (0, 0, 0, 0))  # alfa 0 = fora do disco
    px = img.load()
    span = FROST_T[1] - FROST_T[0]
    for ty in range(n):
        for tx in range(n):
            x, y = tx - half, ty - half
            if not in_disc(x + 0.5, y + 0.5):
                continue
            lv = level[ty][tx]
            # os ramos chegam um pouco depois do eixo da pena
            t = frost_time(x, y) + (0.0, 0.14, 0.06, 0.0)[lv]
            r = int(round(clamp((t - FROST_T[0]) / span, 0.0, 1.0) * 255.0))
            lake = is_lake(x + 0.5, y + 0.5)
            v = current_v(x + 0.5, y + 0.5) if lake else -1.0
            a = 1 if v < 0.0 else 64 + int(v * 191.0)
            px[tx, ty] = (r, lv * 85, 255 if lake else 0, a)
    return img


# ------------------------------------------------------------------ falls.png / falls_back.png

TONES = [ROCK2, ICE0, ICE1, ICE2, FROST1, SNOW]


def falls_base(rng):
    """Quadro 0: a cachoeira inteira. Devolve a grade de cores (None = vazado)."""
    w, h = FALLS_W, FALLS_H
    grid = [[None] * w for _ in range(h)]
    # fitas verticais de gelo escorrido
    x = 12
    ribs = []
    while x < w - 12:
        rw = rng.randint(4, 8)
        ribs.append((x, min(rw, w - 12 - x)))
        x += rw
    for (rx, rw) in ribs:
        cx = rx + rw * 0.5 - w * 0.5
        t = abs(cx) / (w * 0.5 - 12.0)
        end = h - 1
        if t > 0.78:
            end = rng.randint(26, 74)
        elif t > 0.6:
            end = rng.randint(70, 112)
        tone = 2 if t < 0.45 else 3
        if rng.random() < 0.3:
            tone += rng.choice((-1, 1))
        drips = sorted(rng.randint(8, h - 6) for _ in range(rng.randint(2, 5)))
        top = rng.randint(0, 16)  # cada fita some no escuro do teto numa altura
        for y in range(top, end + 1):
            taper = 0
            if end < h - 1 and y > end - 7:
                taper = (y - (end - 7) + 1) // 2  # ponta de pingente
            for i in range(taper, rw - taper):
                k = tone
                if i == taper:
                    k += 1
                elif i == rw - 1 - taper:
                    k -= 1
                for dy_ in drips:
                    if y in (dy_, dy_ + 1):
                        k += 1
                    elif y == dy_ + 2:
                        k -= 1
                if y < top + 12:
                    k -= 2
                elif y < top + 26:
                    k -= 1
                k = clamp(k, 0, len(TONES) - 1)
                gx = rx + i
                # some no escuro do teto (Bayer)
                if y < top + 26 and (top + 26 - y) / 26.0 * 0.95 > bayer(gx, y):
                    continue
                grid[y][gx] = TONES[k]
    # o monte de gelo ao pé
    for y in range(h - 20, h):
        for gx in range(w):
            dx = (gx + 0.5 - w * 0.5) / 76.0
            top = h - 1 - 17.0 * math.sqrt(max(0.0, 1.0 - dx * dx)) * (0.75 + 0.25 * fbm(gx * 0.12, 0.0, 151))
            if y < top or abs(dx) >= 1.0:
                continue
            k = 3
            if y - top < 1.5:
                k = 5
            elif y - top < 4.0:
                k = 4
            elif y > h - 4:
                k = 2
            if hash2(gx, y, 153) > 0.9:
                k -= 1
            grid[y][gx] = TONES[clamp(k, 0, 5)]
    # a retícula diante do Articuno: xadrez opaco/vazado sobre a silhueta dele (com folga), beirada em Bayer
    near = sleep_distance()
    for y in range(h):
        for gx in range(w):
            if grid[y][gx] is None or y > h - 16:
                continue
            d = near[y][gx]
            if d <= WINDOW_GROW:
                if (gx + y) & 1:
                    grid[y][gx] = None
                elif grid[y][gx] in (FROST1, SNOW):
                    grid[y][gx] = ICE2
            elif d <= WINDOW_GROW + 3 and bayer(gx, y) < 0.26:
                grid[y][gx] = None
    return grid


def sleep_distance():
    """Distância (em texels, até 8) de cada texel do quadro de falls.png ao corpo do Articuno dormindo."""
    w, h = FALLS_W, FALLS_H
    sheet = Image.open(SLEEP_SHEET).convert('RGBA')
    col, row, fw, fh = SLEEP_FRAME
    frame = sheet.crop((col * fw, row * fh, col * fw + fw, row * fh + fh)).load()
    far = 9
    dist = [[far] * w for _ in range(h)]
    for fy in range(fh):
        for fx in range(fw):
            if frame[fx, fy][3] > 127:
                x, y = SLEEP_AT[0] - SLEEP_ANCHOR[0] + fx, SLEEP_AT[1] - SLEEP_ANCHOR[1] + fy
                if 0 <= x < w and 0 <= y < h:
                    dist[y][x] = 0
    for _ in range(far - 1):
        nxt = [r[:] for r in dist]
        for y in range(1, h - 1):
            for x in range(1, w - 1):
                m = min(dist[y][x - 1], dist[y][x + 1], dist[y - 1][x], dist[y + 1][x]) + 1
                if m < nxt[y][x]:
                    nxt[y][x] = m
        dist = nxt
    return dist


def crack_lines(stage):
    """Polilinhas (vértices inteiros) das rachaduras até o estágio 1–3."""
    lines = [[(66, 34), (71, 46), (68, 55), (76, 68), (74, 80)]]
    if stage >= 2:
        lines += [[(76, 68), (88, 74), (93, 86), (104, 94)], [(71, 46), (60, 52), (55, 62)], [(74, 80), (80, 92), (78, 104)]]
    if stage >= 3:
        lines += [[(104, 94), (110, 106), (107, 118)], [(88, 74), (97, 66), (106, 64), (113, 54)], [(55, 62), (48, 74), (51, 88), (44, 100)],
                  [(78, 104), (70, 112), (72, 124)], [(93, 86), (90, 98)], [(66, 34), (62, 24), (66, 14)], [(60, 52), (52, 48)], [(97, 66), (99, 56)]]
    return lines


def falls_frame(base, stage):
    w, h = FALLS_W, FALLS_H
    grid = [row[:] for row in base]
    if stage in (1, 2, 3):
        pts = []
        for line in crack_lines(stage):
            for i in range(len(line) - 1):
                pts += line_pts(line[i][0], line[i][1], line[i + 1][0], line[i + 1][1])
        for (x, y) in pts:
            for (ox, oy) in ((-1, 0), (1, 0), (0, -1), (0, 1), (2, 0)):
                if 0 <= x + ox < w and 0 <= y + oy < h:
                    grid[y + oy][x + ox] = ICE2
        for (x, y) in pts:
            grid[y][x] = LIGHT_A
            if x + 1 < w:
                grid[y][x + 1] = LIGHT_A
    elif stage == 4:
        # aberta: o miolo estourou; sobra a moldura quebrada (colunas dos lados, dentes em cima, cacos no pé)
        def hole_half(y):
            jag = 5.0 * hash2(y // 4, 0, 161) + 2.0 * hash2(y // 2, 1, 163)
            if y < 26:
                return -1.0
            if y < 44:
                return (y - 26) / 18.0 * 44.0 + jag - 3.0
            return 44.0 + jag + max(0.0, y - 104) * 0.5

        for y in range(h):
            for gx in range(w):
                side = 0 if gx < w // 2 else 1
                hh = hole_half(y) + (3.0 * hash2(y // 3, side, 165))
                d = abs(gx + 0.5 - w * 0.5)
                if d < hh and y < h - 5 - int(3.0 * hash2(gx // 5, 0, 167)):
                    grid[y][gx] = None
                elif grid[y][gx] is None and d < hh + 14.0 and y > 30 and y < h - 12:
                    grid[y][gx] = ICE1 if (gx + y) & 1 else ICE0  # a retícula que sobrou fecha (gelo partido)
        # dentes pendurados em cima e a aresta de fratura clara
        for gx in range(w // 2 - 40, w // 2 + 40, 5):
            ln = 3 + int(9.0 * hash2(gx, 0, 169))
            y0 = 26 + int(abs(gx - w // 2) * 0.42)
            for k in range(ln):
                for i in range(max(1, 3 - k // 3)):
                    if 0 <= y0 + k < h and grid[y0 + k][gx + i] is None:
                        grid[y0 + k][gx + i] = ICE2 if i == 0 else ICE1
        for y in range(1, h - 1):
            for gx in range(1, w - 1):
                if grid[y][gx] is None:
                    continue
                if (grid[y][gx - 1] is None or grid[y][gx + 1] is None or grid[y + 1][gx] is None) and abs(gx - w // 2) < 62 and 26 < y < h - 6:
                    if abs(gx - w // 2) > 30 or y < 60:
                        grid[y][gx] = LIGHT_A if hash2(gx, y, 171) > 0.45 else FROST1
        # cacos no pé
        for k in range(9):
            cx = w // 2 - 40 + k * 10 + int(4.0 * hash2(k, 0, 173))
            ch = 3 + int(5.0 * hash2(k, 1, 175))
            for yy in range(ch):
                for xx in range(-(ch - yy) // 2 - 1, (ch - yy) // 2 + 2):
                    y = h - 6 - yy
                    if 0 <= cx + xx < w:
                        grid[y][cx + xx] = (FROST1 if xx < 0 else ICE2) if yy < ch - 1 else SNOW
    return grid


def make_falls(rng):
    base = falls_base(rng)
    img = Image.new('RGBA', (FALLS_W * 5, FALLS_H), CLEAR)
    px = img.load()
    for f in range(5):
        grid = falls_frame(base, f)
        for y in range(FALLS_H):
            for x in range(FALLS_W):
                if grid[y][x] is not None:
                    px[f * FALLS_W + x, y] = grid[y][x]
    return img


def make_falls_back(rng):
    w, h = FALLS_W, FALLS_H
    img = Image.new('RGBA', (w, h), CLEAR)
    px = img.load()
    cx = w * 0.5
    for y in range(h):
        for x in range(w):
            dx = abs(x + 0.5 - cx)
            if y >= 58:
                half = 54.0
            else:
                half = 54.0 * math.sqrt(max(0.0, 1.0 - ((58 - y) / 50.0) ** 2))
            half += 2.0 * (hash2(y // 3, 0 if x < cx else 1, 181) - 0.5)
            if dx >= half or y < 8 or y > h - 8:
                continue
            inner = half - dx
            c = ABYSS
            if inner < 1.5:
                c = ROCK1
            elif inner < 5.0:
                c = ROCK0
            elif inner < 9.0 and bayer(x, y) < 0.5:
                c = ROCK0
            elif hash2(x // 11, y // 9, 183) > 0.9 and (x + y) & 1 and x % 11 < 6 and y % 9 < 3:
                c = ROCK0  # juntas da rocha do fundo
            px[x, y] = c
    # o degrau de gelo velho onde ele dorme
    for y in range(108, h - 8):
        for x in range(w):
            if px[x, y][3] == 0:
                continue
            dx = abs(x + 0.5 - cx)
            if dx > 46.0 - (y - 108) * 0.2:
                continue
            c = ROCK2 if y > 110 else (ICE1 if y == 108 else ICE0)
            if y > 112 and (x + y) & 1:
                c = ROCK1
            if y == 108 and hash2(x // 3, 0, 185) > 0.7:
                c = ICE2
            px[x, y] = c
    # gelo velho escorrido do alto da cavidade
    for x in range(int(cx) - 44, int(cx) + 45, 3):
        if hash2(x, 0, 187) < 0.4:
            continue
        y0 = 10
        while y0 < h and px[x, y0][3] == 0:
            y0 += 1
        ln = 4 + int(16.0 * hash2(x, 1, 189))
        for k in range(ln):
            if y0 + k < 100 and px[x, y0 + k][3] != 0:
                px[x, y0 + k] = ROCK2 if k < ln - 2 else ICE0
                if k < ln // 2 and px[x + 1, y0 + k][3] != 0:
                    px[x + 1, y0 + k] = ROCK1
    return img


# ------------------------------------------------------------------ pillar.png / shard.png

def make_pillar(rng):
    fw, fh = 32, 64
    img = Image.new('RGBA', (fw * 4, fh), CLEAR)
    px = img.load()
    foot_y = 60

    def column(state):
        g = [[None] * fw for _ in range(fh)]
        top = 8 if state < 3 else 40

        def half_at(y):
            u = (y - 8) / float(foot_y - 8)
            return 5.0 + 5.5 * u ** 0.8 + (1.0 if hash2(y // 4, 0, 195) > 0.55 else 0.0)

        for y in range(top, foot_y - 2):
            half = half_at(y)
            if state < 3 and y < 14:
                half *= (y - 7) / 7.0  # ponta
            if state == 3 and y < top + 6:
                # ponta em estilhaço: dentes
                half_l = half * (1.0 if y > top + 3 else 0.55)
                jag = [(-half_l, -half_l * 0.3), (half * 0.1, half * 0.95)] if y < top + 3 else [(-half, half)]
            else:
                jag = [(-half, half)]
            for (a, b) in jag:
                for x in range(int(round(16 + a)), int(round(16 + b))):
                    u = (x - (16 + a)) / max(b - a, 1.0)
                    # miolo escuro, bordas claras; a luz vem do alto-esquerda
                    if state == 0:
                        c = ICE0 if 0.3 < u < 0.8 else ICE1
                        if u < 0.14:
                            c = ICE2
                        elif u > 0.9:
                            c = ROCK2
                        if 0.42 < u < 0.62 and hash2(y // 2, 1, 197) > 0.2:
                            c = ROCK1  # o miolo
                    else:
                        c = ICE1 if 0.3 < u < 0.8 else ICE2
                        if u < 0.14:
                            c = FROST1
                        elif u > 0.9:
                            c = ICE0
                        if 0.42 < u < 0.62 and hash2(y // 2, 1, 197) > 0.2:
                            c = ICE0
                        # geada: pontilhado claro e faixas
                        if hash2(x, y, 191) > 0.84 or (hash2(y, 2, 199) > 0.86 and u < 0.7):
                            c = FROST1 if u < 0.6 else ICE2
                    g[y][x] = c
        if state < 3:
            # pingentes no alto: um colar de gelo com pontas
            for x in range(9, 23):
                d = abs(x - 15.5)
                if d < 6.5:
                    g[15][x] = (FROST1 if state else ICE2) if x < 16 else (ICE2 if state else ICE1)
                    if x % 3 == 0:
                        for k in range(1, 3 + (x // 3) % 2 * 2):
                            g[15 + k][x] = ICE2 if state else ICE1
            if state:
                for (x, y) in ((15, 8), (16, 8), (14, 9), (15, 9), (16, 9), (17, 9), (15, 10), (14, 10)):
                    g[y][x] = SNOW
        # base de rocha e neve
        for y in range(foot_y - 6, foot_y + 3):
            half = 12.5 * math.sqrt(max(0.0, 1.0 - ((y - (foot_y - 1)) / 4.6) ** 2))
            for x in range(int(round(16 - half)), int(round(16 + half))):
                c = ROCK1
                if y <= foot_y - 5 or x < 16 - half + 2:
                    c = ROCK2
                elif y >= foot_y + 1 or x > 16 + half - 3:
                    c = ROCK0
                if state and y < foot_y - 2 and hash2(x, y, 193) > 0.35 and abs(x - 16) > 5:
                    c = SNOW if x < 14 else FROST1
                if abs(x - 16) < half_at(foot_y - 3) - 1 and y < foot_y - 2:
                    continue
                g[y][x] = c
        if state == 2:
            # rachadura branca diagonal e uma lasca solta no pé
            pts = line_pts(11, 20, 17, 30) + line_pts(17, 30, 14, 39) + line_pts(14, 39, 21, 50) + line_pts(17, 30, 21, 27)
            for (x, y) in pts:
                if g[y][x] is not None:
                    g[y][x] = LIGHT_A
                    if g[y][x + 1] is not None:
                        g[y][x + 1] = ICE0
            for (x, y, c) in ((26, 60, FROST1), (27, 60, ICE2), (26, 61, ICE2), (27, 61, ICE1), (28, 61, ICE0), (27, 59, SNOW)):
                g[y][x] = c
        if state == 3:
            # a fratura clara e os cacos no chão
            for x in range(fw):
                for y in range(top, top + 7):
                    if g[y][x] is not None and (g[y - 1][x] is None):
                        g[y][x] = LIGHT_A if x < 16 else FROST1
            for (cx, cy, s) in ((5, 59, 2), (25, 61, 3), (28, 57, 2), (9, 62, 2), (21, 62, 1), (2, 61, 1)):
                for yy in range(s):
                    for xx in range(s + 1 - yy):
                        if 0 <= cx + xx < fw and cy - yy < fh:
                            g[cy - yy][cx + xx] = (FROST1 if xx == 0 else ICE2) if yy else ICE1
        return g

    for state in range(4):
        g = column(state)
        for y in range(fh):
            for x in range(fw):
                if g[y][x] is not None:
                    px[state * fw + x, y] = g[y][x]
    return img


SHARDS = [
    ["........", "...A....", "..AB....", "..ABC...", ".ABBC...", ".ABCC...", "..CC....", "........"],
    ["........", "........", "....AA..", "..AABBC.", ".ABBCC..", ".CCC....", "........", "........"],
    ["........", "........", ".AAA....", ".ABBBA..", "..CBBBC.", "....CCC.", "........", "........"],
    ["........", "....A...", "....BA..", "...CBA..", "...CBBA.", "...CCBA.", "....CC..", "........"],
    ["........", "........", "..AA....", ".CBBAA..", "..CCBBA.", "....CCC.", "........", "........"],
    ["........", "........", "....AAA.", "..ABBBC.", ".CBBBC..", ".CCC....", "........", "........"],
]


def make_shard():
    img = Image.new('RGBA', (48, 8), CLEAR)
    px = img.load()
    key = {'A': SNOW, 'B': ICE2, 'C': ICE1}
    for f, rows in enumerate(SHARDS):
        for y, row in enumerate(rows):
            for x, ch in enumerate(row):
                if ch in key:
                    px[f * 8 + x, y] = key[ch]
    return img


# ------------------------------------------------------------------ montagem

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--out', default=os.path.join(os.path.dirname(__file__), '..', 'assets', 'arena', 'articuno'))
    ap.add_argument('--only', default='')
    args = ap.parse_args()
    os.makedirs(args.out, exist_ok=True)
    only = set(x for x in args.only.split(',') if x)
    jobs = [
        ('grotto', lambda: make_grotto(random.Random(SEED))),
        ('frost', lambda: make_frost(random.Random(SEED + 1))),
        ('falls', lambda: make_falls(random.Random(SEED + 2))),
        ('falls_back', lambda: make_falls_back(random.Random(SEED + 3))),
        ('pillar', lambda: make_pillar(random.Random(SEED + 4))),
        ('shard', make_shard),
    ]
    for name, fn in jobs:
        if only and name not in only:
            continue
        fn().save(os.path.join(args.out, name + '.png'))
        print(name + '.png')


if __name__ == '__main__':
    main()
