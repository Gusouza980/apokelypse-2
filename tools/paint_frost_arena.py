#!/usr/bin/env python3
"""Arte da arena do Articuno, final das Ilhas Espuma (plano docs/plans/2026-12-22-kanto-mapas-secretos.md, S3f).

O Sorvedouro: o fundo de um anfiteatro de colunas de basalto onde os três canais do mapa acabam e a maré larga o que
carrega (cascos, mastro, ossada). Tudo em pixels de arte (1 = 2 px de mundo), com o centro da arena no meio da imagem.
Lê poças, zonas de gelo e muralhas de data/legend_finales.json e recorta as peças de assets/maps/seafoam.png
(tools/paint_seafoam.gd), para a arena ter a mesma mão do mapa.
Uso: python3 tools/paint_frost_arena.py [--preview pasta] e depois godot --headless --path . --import
Saída em assets/arena/frost/:
- floor.png  2 x 2 painéis de SIZE px (shaders/frost_arena_floor.gdshader):
    [seco | gelo]   o mesmo lugar sem gelo (água aberta nas poças) e congelado;
    [meta1 | meta2] meta1: R = classe * 32 + fase, G = limiar da neve, B = coluna da célula de 64 px que manda neste pixel,
                    A = 128 + linha dela. meta2: R, G = célula do outro lado da junta (borda do gelo), B = 255 na junta.
  O gelo segue as colunas de basalto: cada hexágono pertence à célula onde cai o meio dele, então a borda desenhada anda
  no máximo meia coluna (6 px de arte) em volta da célula de verdade, e a água das poças também.
  Classes: 0 chão, 1 a 3 fio d'água do canal 0 a 2 (norte, leste, oeste), 4 água de poça, 5 fixo (borda e breu).
- wall.png   muralhas (crista de gelo do mar que rompe a junta): 2 quadros deitada (160 x 78: inteira, rachada) em cima e
             2 de pé (48 x 190) embaixo, com folga em volta da área sólida; ver ArenaBlock, estilo "tidewall";
- pools.png  a água de cada poça em 144 x 144 (meio = centro da poça): em cima pontilhada, embaixo cheia com contorno;
- rubble.png o chão de cada muralha, sem volume, em 3 quadros (de pé: geada, lajes levantadas e sombra; quebrada; derretendo).
"""
import json
import math
import os
import sys
from multiprocessing import Pool

from PIL import Image, ImageDraw

SIZE = 1088
C = SIZE // 2
R = 416.0  # raio da arena em px de arte
WALK = R - 14.0  # ArenaGrid.RING
SIDE = 26  # células de 64 px por lado
CELL = 32
HEX = 13.0
HMAX = 72
OUT = "assets/arena/frost"
INK = (14, 13, 20)
HALL = (7, 11, 20)
BAS = [(23, 21, 30), (46, 43, 55), (73, 68, 80), (107, 99, 107), (150, 140, 136)]
SAND = [(38, 34, 42), (52, 45, 50), (66, 57, 60), (84, 73, 74), (110, 98, 97)]
ICE = [(63, 107, 126), (92, 141, 160), (125, 174, 189), (167, 208, 217), (232, 249, 250)]
SEA = [(7, 21, 33), (10, 34, 48), (16, 51, 65), (31, 81, 93), (82, 142, 146)]
FOAM = (227, 246, 241)
ALGA = (35, 50, 37)
SALT = (195, 188, 174)
BEACH = [(96, 86, 84), (124, 112, 104), (150, 139, 126), (176, 166, 150), (200, 192, 176)]
RUST = [(52, 34, 32), (74, 44, 36), (98, 58, 42), (124, 76, 52), (150, 98, 66)]
FLAT = [(70, 62, 62), (92, 82, 78), (116, 105, 98), (140, 130, 120), (168, 160, 148)]
CRUST = [(107, 42, 63), (140, 66, 84), (95, 62, 116), (124, 88, 142)]
_B = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]

CFG = json.load(open("data/legend_finales.json"))["leaders"]["seafoam_islands"]["arena"]
POOLS = [(p[0] * 16.0, p[1] * 16.0, p[2] * 16.0) for p in CFG["pools"]]
ZONES = [(z[0] * 16.0, z[1] * 16.0, z[2] * 16.0) for z in CFG["ice_zones"]]
WALLS = [(w[0] * 16 - 8, w[1] * 16 - 8, w[2] * 16, w[3] * 16) for w in CFG["walls"].values()]


def bayer(x, y):
    return _B[y & 3][x & 3] / 16.0 + 1 / 32


def h2(x, y, s):
    h = ((int(x) * 374761393) ^ (int(y) * 668265263) ^ (s * 2246822519)) & 0xFFFFFFFF
    h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
    return (h ^ (h >> 16)) / 4294967296.0


def noise(x, y, s):
    ix, iy = math.floor(x), math.floor(y)
    fx, fy = x - ix, y - iy
    ux, uy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    a, b, c, d = h2(ix, iy, s), h2(ix + 1, iy, s), h2(ix, iy + 1, s), h2(ix + 1, iy + 1, s)
    return (a + (b - a) * ux) * (1 - uy) + (c + (d - c) * ux) * uy


def fbm(x, y, s):
    return noise(x, y, s) * 0.65 + noise(x * 2.13 + 17, y * 2.13 - 9, s + 1) * 0.35


def pick(ramp, i):
    return ramp[max(0, min(len(ramp) - 1, math.floor(i)))]


def mix(a, b, k):
    return (a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k)


def mul(a, k):
    return (a[0] * k, a[1] * k, a[2] * k)


_S3 = 1.7320508
_HEXC = {}


def hexa(x, y):
    """Hexágono deitado (o do chão do mapa, fo_hex): (lx, ly, idx, idy, borda em px)."""
    qx, qy = x / HEX, y * 1.22 / HEX
    c1x, c1y = math.floor(qx) + 0.5, math.floor(qy / _S3) + 0.5
    c2x, c2y = math.floor(qx - 0.5) + 0.5, math.floor((qy - 0.8660254) / _S3) + 0.5
    h1x, h1y = qx - c1x, qy - c1y * _S3
    h2x, h2y = qx - 0.5 - c2x, qy - 0.8660254 - c2y * _S3
    if h1x * h1x + h1y * h1y < h2x * h2x + h2y * h2y:
        lx, ly, ix, iy = h1x, h1y, int(c1x * 2), int(c1y * 2)
    else:
        lx, ly, ix, iy = h2x, h2y, int(c2x * 2) + 1, int(c2y * 2) + 1
    mx, my = abs(lx), abs(ly)
    edge = (0.5 - max(mx * 0.5 + my * 0.8660254, mx)) * HEX
    return lx * HEX, ly * HEX, ix, iy, edge


def hex_mid(x, y, lx, ly):
    return x - lx, y - ly / 1.22


DRAIN = 66.0  # raio do ralo do centro, em px de arte
RING = 9.5  # largura de cada anel dele


def tile(x, y):
    """Peça do calçamento em (x, y): hexágono do mapa ou, no ralo, coluna de um anel em espiral.
    (lx, ly, idx, idy, borda, meio x, meio y); idx >= 1000 = anel idx - 1000."""
    r = math.hypot(x, y)
    if r >= DRAIN:
        lx, ly, ix, iy, e = hexa(x, y)
        mx, my = hex_mid(x, y, lx, ly)
        return lx, ly, ix, iy, e, mx, my
    k = int(r / RING)
    if k == 0:
        return x, y * 1.22, 1000, 0, min(4.0, RING - r), 0.0, 0.0
    n = max(6, round(math.tau * (k + 0.5) * RING / 11.0))
    twist = k * 0.83
    a = (math.atan2(y, x) + twist) % math.tau
    i = int(a / math.tau * n)
    rc = (k + 0.5) * RING
    ac = (i + 0.5) / n * math.tau - twist
    mx, my = rc * math.cos(ac), rc * math.sin(ac)
    arc = math.tau * r / n
    e = min(RING / 2 - abs(r - rc), arc / 2 - abs((a / math.tau * n - i - 0.5) * arc))
    return x - mx, (y - my) * 1.22, 1000 + k, i, e, mx, my


def cell_of(x, y):
    return int(math.floor((x + SIDE * CELL / 2) / CELL)), int(math.floor((y + SIDE * CELL / 2) / CELL))


def cell_mid(cx, cy):
    return (cx + 0.5) * CELL - SIDE * CELL / 2, (cy + 0.5) * CELL - SIDE * CELL / 2


def pool_of(cx, cy):
    mx, my = cell_mid(cx, cy)
    for k, (px, py, pr) in enumerate(POOLS):
        if (mx - px) ** 2 + (my - py) ** 2 < pr * pr:
            return k
    return -1


_POOLC = {}
# Para onde cada poça afunda depressa (o lado oposto é um degrau largo de colunas afogadas): uma forma para cada uma.
POOL_DEEP = [200, 320, 90, 30, 150]


def pool_cells(k):
    if k not in _POOLC:
        _POOLC[k] = {(a, b) for a in range(SIDE) for b in range(SIDE) if pool_of(a, b) == k}
    return _POOLC[k]


def box_dist(x, y, cx, cy):
    x0, y0 = cx * CELL - SIDE * CELL / 2, cy * CELL - SIDE * CELL / 2
    return math.hypot(max(x0 - x, 0.0, x - x0 - CELL), max(y0 - y, 0.0, y - y0 - CELL))


def pool_sdf(x, y):
    """(poça, px de arte para dentro da água, célula dona). A margem é a borda das células da poça com as quinas
    arredondadas (raio 5 a 10) e uma ondulação de até 3,5 px: a água vista fica a no máximo ~8 px de arte da célula real."""
    for k, (px, py, pr) in enumerate(POOLS):
        if abs(x - px) > pr + 26 or abs(y - py) > pr + 26:
            continue
        cells = pool_cells(k)
        c = cell_of(x, y)
        own = c
        if c in cells:
            d = 1e9
            for dx in range(-2, 3):
                for dy in range(-2, 3):
                    q = (c[0] + dx, c[1] + dy)
                    if q not in cells:
                        d = min(d, box_dist(x, y, *q))
            x0, y0 = c[0] * CELL - SIDE * CELL / 2, c[1] * CELL - SIDE * CELL / 2
            for n, (sx, sy) in enumerate(((-1, -1), (1, -1), (-1, 1), (1, 1))):
                if (c[0] + sx, c[1]) not in cells and (c[0], c[1] + sy) not in cells:
                    a = (x - x0) if sx < 0 else (x0 + CELL - x)
                    bb = (y - y0) if sy < 0 else (y0 + CELL - y)
                    rc = 5.0 + 5.0 * h2(k * 4 + n, c[0] * 31 + c[1], 301)
                    if a < rc and bb < rc:
                        d = min(d, rc - math.hypot(rc - a, rc - bb))
        else:
            d, own = 1e9, c
            for q in cells:
                dq = box_dist(x, y, *q)
                if dq < d:
                    d, own = dq, q
            d = -d
            if d < -8:
                continue
        wob = max(-3.5, min(3.5, (fbm(x / 12.0 + k * 7, y / 12.0, 300 + k) - 0.5) * 11.0))
        return k, d + wob, own
    return -1, -99.0, (0, 0)


def zone_of(cx, cy):
    mx, my = cell_mid(cx, cy)
    for k, (zx, zy, zr) in enumerate(ZONES):
        if math.hypot(mx - zx, my - zy) < zr:
            return k
    return -1


# ------------------------------------------------------------------------------------------------ borda

MOUTH = [math.atan2(z[1], z[0]) for z in ZONES]
# Patamares para os destroços: ângulo (graus), distância além de R, raio, altura das colunas ali.
SHELF = [(-128, 46, 46, 30), (-150, 40, 26, 22), (-52, 44, 44, 26), (-30, 40, 30, 20), (-106, 40, 18, 40), (-74, 40, 18, 44),
         (132, 84, 44, 10), (48, 84, 40, 10), (92, 88, 34, 8), (158, 60, 26, 14), (20, 58, 24, 14), (-168, 48, 22, 26), (-12, 48, 22, 26)]
_SHELF = [((R + d) * math.cos(math.radians(a)), (R + d) * math.sin(math.radians(a)), rr, h) for a, d, rr, h in SHELF]


def mouth_at(x, y):
    """Canal cuja boca passa aqui (-1: nenhum) e a distância ao eixo dele."""
    r = math.hypot(x, y)
    for k, a in enumerate(MOUTH):
        ax, ay = math.cos(a), math.sin(a)
        along = x * ax + y * ay
        if along < R - 40:
            continue
        off = -x * ay + y * ax + 5.0 * math.sin(along / 13.0 + k)
        if abs(off) < 11 + (along - R) * 0.07:
            return k, off
    return -1, 0.0


def col_h(ix, iy, mx, my):
    """Altura (px de arte) da coluna cujo meio está em (mx, my). 0 = chão da arena."""
    key = (ix, iy)
    if key in _HEXC:
        return _HEXC[key]
    r = math.hypot(mx, my)
    t = r - (R - 8)
    h = 0.0
    if t > 0:
        ang = math.atan2(my, mx)
        amp = 0.55 + 0.9 * fbm(math.cos(ang) * 2.3 + 5, math.sin(ang) * 2.3 + 5, 41)
        front = max(0.0, min(1.0, (my / r + 0.25) / 0.6))  # o lado do sul é baixo: não tampa o chão nem quem anda
        cliff = (24 + 12 * math.floor(t / 22.0)) * amp + h2(ix, iy, 42) * 12
        low = 3 + h2(ix, iy, 42) * 5 + (3 if t < 14 else 0)
        h = cliff * (1.0 - front) + low * front
        h = min(h, 66.0)
        if front > 0.5 and h2(ix, iy, 52) < (t - 26) / 44.0:
            h = -1.0  # ao sul as colunas rareiam e descem para o mar parado
        for sx, sy, sr, sh in _SHELF:
            d = math.hypot(mx - sx, my - sy)
            if d < sr:
                h = sh + (h2(ix, iy, 43) * 3 if d > sr - 12 else 0)
        k, off = mouth_at(mx, my)
        if k >= 0:
            h = min(h, 1.0 + abs(off) * 0.25)
        h = max(2.0, h) if h >= 0 else 0.0
    _HEXC[key] = h
    return h


def rim_px(X, Y):
    """Pixel da borda: (cor, classe, fase, neve) ou None se aqui é chão."""
    x, y = X - C, Y - C
    r = math.hypot(x, y)
    if r < WALK - HMAX:
        return None
    best = None
    d = HMAX
    while d >= 0:
        qx, qy = x, y + d
        if qx * qx + qy * qy > (R - 22) ** 2:
            lx, ly, ix, iy, e = hexa(qx, qy)
            mx, my = hex_mid(qx, qy, lx, ly)
            h = col_h(ix, iy, mx, my)
            if h > 0 and h >= d:
                best = (d, ix, iy, h, lx, mx, my)
                break
        d -= 1
    if best is None:
        if r > R - 8:
            # Mar parado ao sul: água preta com as cristas de espuma congeladas no lugar, sumindo no breu.
            t = r - R
            swell = math.sin(r * 0.21 + 11.0 * noise(x / 34.0, y / 34.0, 53) + y * 0.05)
            col = SEA[1] if swell > 0.1 else SEA[0]
            if swell > 0.95 and h2(X // 3, Y >> 1, 54) < 0.55 and noise(x / 21.0, y / 21.0, 55) > 0.35:
                col = FOAM if t < 60 else SEA[4]
            elif swell > 0.86 and h2(X >> 2, Y >> 1, 56) < 0.7:
                col = SEA[2]
            far = max(0.0, (t - 70) / 46.0)
            col = mix(col, HALL, min(1.0, math.floor(far * 4 + bayer(X, Y)) / 4.0))
            return col, 5, 0, 255
        return None
    d, ix, iy, h, lx, mx, my = best
    hh = int(round(h))
    tx, ty, jx, jy, te = hexa(x, y + hh)
    rr = math.hypot(mx, my)
    far = max(0.0, (rr - (R + 88)) / 40.0)  # some no breu
    tone = 1.0 + h2(ix, iy, 44) * 1.6
    k, off = mouth_at(mx, my)
    cls, ph, snow = 5, 0, 255
    if (jx, jy) == (ix, iy):
        # Topo da coluna.
        col = pick(BAS, tone + (0.8 if tx + ty * 1.2 < -3 else 0.0) - (0.7 if tx + ty * 1.2 > 4 else 0.0))
        if te < 1.0:
            col = BAS[0]
        elif te < 2.2 and tx + ty < 0:
            col = pick(BAS, tone + 1.6)
        snow = int(70 + 120 * h2(X >> 1, Y >> 1, 45) + (40 if te < 2.5 else 0)) if te >= 1.0 else 255
        if k >= 0 and abs(off) < 7 + (rr - R) * 0.05 and te >= 1.0:
            cls, ph = 1 + k, int(rr) & 31
            col = mix(col, SAND[1], 0.55)
            if h2(X >> 1, Y, 46) < 0.16:
                col = SALT if h2(X, Y, 47) < 0.4 else SAND[3]
    else:
        # Frente: cilindro com luz da esquerda, juntas deitadas, linha de cracas e limo perto do pé.
        u = lx / HEX + 0.5
        base = tone - 0.9 + (1.2 if u < 0.24 else (0.5 if u < 0.5 else (-0.5 if u > 0.8 else 0.0)))
        up = h - d
        if int(up + h2(ix, iy, 48) * 9) % 11 == 0:
            base -= 1.0
        col = pick(BAS, base)
        if u < 0.07 or u > 0.93:
            col = BAS[0]
        if d < 2:
            col = mul(BAS[0], 0.8)
        elif 3 <= d <= 6 and h > 9:
            sp = h2(X, Y, 49)
            col = SALT if sp < 0.22 else (mix(ALGA, col, 0.3) if sp < 0.6 else col)
        if up < 1.2:
            col = pick(BAS, tone + 1.8)  # quina de cima
        elif up < 7 and h > 18 and h2(ix, iy, 50) < 0.3 and my < 0:
            # Pingentes em feixe sob a quina.
            n = int(u * 5)
            if up < 2 + h2(ix * 7 + n, iy, 51) * 5 and (n & 1) == 0:
                col = ICE[4] if up < 2.2 else ICE[2]
    if far > 0:
        steps = min(1.0, math.floor(far * 4 + bayer(X, Y)) / 4.0)
        col = mix(col, HALL, steps)
    return col, cls, ph, snow


# ------------------------------------------------------------------------------------------------ chão

def wall_seam(x, y):
    """0 fora; 1 laje ao lado da junta; 2 o veio de gelo de onde a muralha sobe."""
    for wx, wy, ww, wh in WALLS:
        if wx - 1 <= x < wx + ww + 1 and wy - 1 <= y < wy + wh + 1:
            if ww > wh:
                t = y - (wy + wh / 2) - 3.0 * math.sin(x / 9.0 + wy) - (2 if int(x / 17) & 1 else -1)
            else:
                t = x - (wx + ww / 2) - 3.0 * math.sin(y / 9.0 + wx) - (2 if int(y / 17) & 1 else -1)
            return 2 if abs(t) < 1.6 else 1
    return 0


def floor_px(X, Y):
    """(seco, gelo, classe, fase, neve, cx, cy, ncx, ncy, junta)."""
    x, y = X - C, Y - C
    b = bayer(X, Y)
    lx, ly, ix, iy, e, mx, my = tile(x, y)
    cx, cy = cell_of(mx, my)
    # A célula do outro lado da junta mais próxima (a borda do gelo passa por ela).
    ncx, ncy, joint = cx, cy, 0
    if e < 1.3:
        l = math.hypot(lx, ly) or 1.0
        ox, oy = x + lx / l * 3.2, y + ly / l * 3.2 / 1.22
        t2 = tile(ox, oy)
        ncx, ncy = cell_of(t2[5], t2[6])
        joint = 255
    r = math.hypot(x, y)
    rm = math.hypot(mx, my)
    pk, ps, pown = pool_sdf(x, y)
    pool = pk if ps > 0 else -1
    seam = wall_seam(mx, my)
    if seam and wall_seam(x, y) == 2:
        seam = 2
    elif seam:
        seam = 1
    sandy = fbm(mx / 95.0 + 3, my / 95.0 + 7, 61) > 0.57 and rm > 96
    zone = zone_of(cx, cy)
    amx = math.degrees(math.atan2(my, mx)) + (fbm(mx / 60.0, my / 60.0, 92) - 0.5) * 50
    # As poças têm meio-fio de colunas: nada de areia encostada na água.
    for dx in (-1, 0, 1):
        for dy in (-1, 0, 1):
            if pool_of(cx + dx, cy + dy) >= 0:
                sandy = False
    if seam:
        sandy = False
    flat = zone >= 0 and not seam and pool < 0
    cls, ph, snow = 0, 0, 255
    if pool >= 0:
        # Água aberta. O calçamento continua por baixo dela e desce em degraus: colunas afogadas claras na margem, mais
        # fundas depois, e o poço escuro. Cada poça afunda depressa para um lado e tem o degrau largo do outro.
        px, py, pr = POOLS[pool]
        dd = math.hypot(x - px, y - py)
        da = math.radians(POOL_DEEP[pool])
        side = max(0.0, min(1.0, 0.5 + ((x - px) * math.cos(da) + (y - py) * math.sin(da)) / (1.6 * pr)))
        eff = ps * (0.4 + 1.5 * side)
        lit = lx + ly * 1.3
        cx, cy = pown
        stub = 3.0 < eff < 10.0 and h2(ix, iy, 302) < 0.16 and ix < 1000
        if stub and e >= 1.0:
            # Coluna que ainda põe a cabeça para fora: pedra molhada, do chão comum (congela junto com a poça).
            dry = BAS[3] if lit < -4 else (BAS[1] if lit > 4 else BAS[2])
            ice = mix(ICE[3], dry, 0.2)
            return dry, ice, 0, 0, 255, cx, cy, cx, cy, 0
        cls, ph = 4, int(dd * 2.0) & 31
        if eff < 1.4 or (stub and e < 1.0):
            dry = FOAM if h2(X >> 1, Y >> 1, 64) < 0.72 else SEA[4]
        elif eff < 7.5 + b * 1.5:
            dry = SEA[4] if lit < -4.5 else SEA[3]
            if e < 1.0:
                dry = SEA[2]
            elif h2(X >> 1, Y >> 1, 65) < 0.06:
                dry = FOAM
        elif eff < 16.0 + b * 3.0:
            dry = SEA[3] if lit < -5.5 and h2(ix, iy, 303) < 0.6 else SEA[2]
            if e < 1.0:
                dry = SEA[1]
        else:
            dry = SEA[0] if eff > 22 and fbm(X / 11.0, Y / 11.0, 62) > 0.5 + b * 0.1 else SEA[1]
            if h2(X // 3, Y, 63) < 0.04:
                dry = SEA[2]
        # Congelada: gelo escuro e vidrado, com estrela de rachaduras e bolhas presas; a margem fica mais clara.
        ice = ICE[1] if fbm(X / 16.0, Y / 16.0, 66) > 0.42 + b * 0.16 else ICE[0]
        ang = math.atan2(y - py, x - px)
        ray = abs(((ang * 7 / math.tau + h2(pool, 0, 67)) % 1.0) - 0.5) * dd * math.tau / 7
        if ray < 0.75 and dd > 4 and h2(int(dd / 5), pool, 68) < 0.8:
            ice = ICE[4] if dd < pr * 0.6 else ICE[3]
        elif abs(dd - pr * 0.42) < 0.7 and h2(int(ang * 9), pool, 69) < 0.55:
            ice = ICE[3]
        elif h2(X, Y, 70) < 0.012:
            ice = ICE[4]
        if eff < 1.4:
            ice = ICE[4]
        elif eff < 6.0:
            ice = ICE[2] if e >= 1.0 else ICE[1]
        return dry, ice, cls, ph, 255, cx, cy, cx, cy, 0
    if flat:
        # Leito da maré de cada canal: lama clara rachada em placas, sal na beira. Com o canal aberto, o gelo cobre isto.
        zx, zy, zr = ZONES[zone]
        gx, gy = x / 11.0 + noise(x / 9.0, y / 9.0, 93) * 0.9, y / 9.0 + noise(x / 9.0 + 7, y / 9.0, 94) * 0.9
        fx, fy = gx - math.floor(gx), gy - math.floor(gy)
        crack = min(fx, fy, 1 - fx, 1 - fy)
        tone = 1.2 + h2(math.floor(gx), math.floor(gy), 95) * 1.8 + (b - 0.5) * 0.4
        dry = pick(FLAT, tone)
        if crack < 0.09:
            dry = FLAT[0] if h2(X, Y, 96) < 0.85 else SAND[0]
        elif crack < 0.2 and fx + fy < 1:
            dry = pick(FLAT, tone + 1)
        nb = zone_of(ncx, ncy)
        if joint and nb != zone:
            dry = SALT
        elif e < 3.0 and h2(X >> 1, Y >> 1, 97) < 0.3 and (zone_of(cx + 1, cy) < 0 or zone_of(cx - 1, cy) < 0 or zone_of(cx, cy + 1) < 0 or zone_of(cx, cy - 1) < 0):
            dry = SALT
        snow = int(60 + 150 * fbm(X / 11.0, Y / 8.0, 74))
        under = mix(ICE[3], dry, 0.10)
    elif sandy:
        # Areia preta com ondinhas da maré, cascalho e sal.
        wave = math.sin(y * 0.95 + noise(x / 23.0, y / 9.0, 71) * 7.0 + x * 0.07)
        tone = 1.0 + fbm(X / 40.0, Y / 27.0, 72) * 1.5 + (b - 0.5) * 0.5
        if wave > 0.86:
            tone += 0.9
        elif wave < -0.9:
            tone -= 0.8
        wob = (fbm(mx / 38.0, my / 38.0, 117) - 0.5) * 150
        near_bones = math.hypot(mx - 236, my + 262) < 170 + wob
        near_hull = min(math.hypot(mx + 300, my - 300), math.hypot(mx - 310, my - 290), math.hypot(mx + 330, my + 250)) < 120 + wob
        ramp = BEACH if near_bones else (RUST if near_hull else SAND)
        dry = pick(ramp, tone - (0.6 if ramp is BEACH else 0.0))
        if ramp is RUST:
            dry = mix(dry, pick(SAND, tone), 0.4)
        sp = h2(X, Y, 73)
        if sp < 0.004:
            dry = SALT
        elif sp < 0.012:
            dry = SAND[0]
        snow = int(40 + 170 * fbm(X / 13.0, Y / 9.0, 74) + (30 if wave < 0 else 0))
        under = mix(ICE[3], dry, 0.10)
    else:
        # Calçada de colunas: cada hexágono no seu tom, luz em cima à esquerda, junta escura.
        ring = 0.7 * math.exp(-((rm - 44) / 16.0) ** 2) + 0.6 * math.exp(-(rm / 22.0) ** 2)  # roseta do centro
        tone = 1.45 + h2(ix, iy, 75) * 1.9 + ring + (fbm(mx / 70.0, my / 70.0, 76) - 0.5) * 1.6
        if ix >= 1000:
            tone = 3.0 - (6 - (ix - 1000)) * 0.36 + h2(ix, iy, 75) * 0.8  # cada anel mais fundo, mais escuro
        if seam == 1:
            tone -= 0.7
        lit = lx + ly * 1.3
        dry = pick(BAS, tone + (0.75 if lit < -4.5 else (-0.6 if lit > 5.0 else 0.0)) + (b - 0.5) * 0.35)
        if e < 1.0:
            dry = BAS[0]
        elif e < 2.0 and lit < 0:
            dry = pick(BAS, tone + 1.4)
        if ix >= 1000:
            # O ralo do Sorvedouro: anéis de colunas em espiral que descem para o meio. Cada degrau tem a face clara do
            # lado de onde vem a luz (sudeste da bacia) e sombra do outro; sal seco nas beiras; a boca é uma grade escura.
            k = ix - 1000
            lr = r - (k + 0.5) * RING
            ang = math.atan2(y, x)
            if k == 0:
                dry = BAS[1] if r > 3.5 and abs(math.sin(ang * 3.0)) < 0.38 else INK
                if r > RING - 1.2:
                    dry = BAS[0]
            elif e >= 0.7:
                if lr < -2.3:
                    dry = pick(BAS, tone + 1.7) if x + y > 0 else BAS[0]
                elif lr < 0.4 and x + y < 0 and b < 0.55:
                    dry = mul(dry, 0.66)
                elif lr > 2.1 and k in (2, 4, 6) and noise(ang * 2.2 + k, k, 304) > 0.42 and h2(X, Y, 305) < 0.62:
                    dry = SALT if h2(X >> 1, Y >> 1, 306) < 0.6 else SAND[4]
                elif k == 1 and h2(X, Y, 307) < 0.22:
                    dry = SALT
        elif 35 < amx < 135 and rm > 230 and fbm(mx / 34.0, my / 34.0, 114) > 0.62 and h2(ix, iy, 100) < 0.6 and e >= 1.0:
            # Crosta de alga rosa e roxa do jardim de coral, ao sul.
            k = 0 if h2(ix, iy, 115) < 0.55 else 2
            dry = mix(CRUST[k + 1] if lit < -3 or h2(X >> 1, Y >> 1, 116) < 0.25 else CRUST[k], BAS[1], 0.35)
        if h2(ix, iy, 77) < 0.10 and e >= 1.0 and ix < 1000:
            # Coluna afundada com areia dentro.
            dry = SAND[1] if e > 3.0 else BAS[0]
        elif h2(X, Y, 78) < 0.010 and e > 2:
            dry = pick(BAS, tone - 1)
        # A neve pousa primeiro no canto de cima de cada coluna e cresce em capa, com a beira picotada.
        snow = int(66 + (lit + 7.5) * 9.5 + 34 * h2(X >> 1, Y >> 1, 79) + (50 if e < 2.0 and lit > 0 else 0)) if e >= 1.0 else 255
        under = mix(ICE[3], dry, 0.16)
        if e < 1.0:
            under = ICE[2]
    if seam == 2:
        dry = ICE[3] if h2(X, Y, 80) < 0.8 else ICE[4]
        snow = 255
    elif seam == 1 and h2(X >> 1, Y >> 1, 81) < 0.10 and e > 1.5:
        dry = ICE[1]
    if r < 120 and r > RING:
        # Sulcos por onde a água de cada canal escorre para o ralo: entram retos e torcem com a espiral.
        ang = math.atan2(y, x)
        for k, a in enumerate(MOUTH):
            ag = a + 1.9 * max(0.0, 1.0 - r / DRAIN)
            da = (ang - ag + math.pi) % math.tau - math.pi
            dist = abs(da) * r
            if dist < 1.3 and (r < DRAIN + 6 or int(r / 5) % 3 != 0):
                dry = mix(SEA[0], BAS[0], 0.5)
                snow = 255
            elif dist < 2.6 and da > 0 and h2(X >> 1, Y >> 1, 308) < 0.45:
                dry = SALT
    if pk >= 0 and ps > -2.4:
        dry = mul(dry, 0.55) if ps > -1.2 else mul(dry, 0.8)  # pedra molhada na linha d'água
        snow = 255
    # Bacia: o chão escurece para a borda, em degraus pontilhados.
    bowl = max(0.0, (r - (WALK - 46)) / 46.0)
    if bowl > 0:
        dry = mul(dry, 1.0 - 0.30 * min(1.0, math.floor(bowl * 3 + b) / 3.0))
    # Gelo por cima do mesmo chão: placas leitosas, riscos de brilho, o chão adivinhado embaixo.
    plate = fbm(X / 26.0 + 9, Y / 20.0, 82)
    ice = under if plate > 0.38 + b * 0.14 else mix(ICE[2], under, 0.45)
    g = h2((X + Y) // 9, (X - Y + 4096) // 9, 83)
    if g < 0.11 and (X + Y) % 9 < 5 and (X - Y) % 9 == int(g * 80) % 9:
        ice = ICE[4]
    elif abs(noise(X / 30.0, Y / 30.0, 84) - 0.5) < 0.007 and noise(X / 44.0, Y / 44.0, 88) > 0.6:
        ice = ICE[4] if h2(X >> 1, Y >> 1, 85) < 0.75 else ICE[1]
    # Fio d'água do canal, da boca até o meio da zona dele.
    for k, a in enumerate(MOUTH):
        ax, ay = math.cos(a), math.sin(a)
        along = x * ax + y * ay
        zr = math.hypot(ZONES[k][0], ZONES[k][1])
        if along > zr - 20:
            off = -x * ay + y * ax + 5.0 * math.sin(along / 13.0 + k)
            wide = 2.6 + max(0.0, along - (R - 70)) * 0.07
            if abs(off) < wide:
                cls, ph, snow = 1 + k, int(along) & 31, 255
                dry = SAND[0] if abs(off) > wide - 1.0 else (SALT if h2(X, Y, 86) < 0.10 else SAND[2])
                ice = ICE[4] if abs(off) > wide - 1.0 else (ICE[3] if h2(X >> 1, Y, 87) < 0.6 else ICE[2])
    return dry, ice, cls, ph, max(0, min(255, snow)), cx, cy, ncx, ncy, joint


def row(Y):
    out = []
    for X in range(SIZE):
        rim = rim_px(X, Y)
        if rim is not None:
            col, cls, ph, snow = rim
            x, y = X - C, Y - C
            if cls == 5:
                out.append((col, col, 5, 0, snow, 0, 0, 0, 0, 0))
            else:
                # Calha da boca: seca de um lado, língua de gelo do outro.
                ice = ICE[3] if h2(X >> 1, Y, 90) < 0.55 else (ICE[4] if h2(X, Y >> 1, 91) < 0.4 else ICE[2])
                out.append((col, ice, cls, ph, 255, 0, 0, 0, 0, 0))
        else:
            out.append(floor_px(X, Y))
    return out


# ------------------------------------------------------------------------------------------------ peças do mapa

PIECES = ["COLUMNS", "STEPS", "ICE_COLUMN", "PENDANTS", "PROW", "RIBS", "MAST", "CORAL", "ANCHOR", "BOULDER", "ORGAN", "COLUMNS_B",
          "STACK", "STEPS_B", "TOPPLED", "ICE_PAIR", "PENDANTS_B", "STERN", "HULL", "GORGON", "BRAIN", "CLAM", "SKULL", "WHALE_RIBS",
          "SHELLS", "POOL", "SHARDS", "PLANKS", "KELP", "FALLEN", "DAM_ACROSS", "DAM_DOWN", "SLABS", "SLABS_B", "CORAL_BED",
          "FOAM_HEAP", "BONES", "NET", "SPLASH"]
# Em cima dos patamares da borda (ângulo, além de R, peça, espelho): fora de onde se anda.
ON_RIM = [(-128, 50, "STERN", False), (-150, 44, "MAST", False), (-52, 48, "WHALE_RIBS", False), (-30, 44, "SKULL", True),
          (-106, 42, "ICE_PAIR", False), (-74, 42, "PENDANTS", False), (132, 90, "HULL", False), (48, 90, "PROW", True),
          (92, 94, "GORGON", False), (158, 64, "ANCHOR", False), (20, 62, "CORAL", False), (-168, 52, "ICE_COLUMN", False),
          (-12, 52, "PENDANTS_B", False)]
# No chão, sem volume (x, y em px de arte a partir do centro).
ON_FLOOR = [(-96, 150, "PLANKS"), (150, 118, "BONES"), (-150, -150, "SHELLS"), (120, -260, "KELP"), (-250, 110, "NET"),
            (250, 250, "SHELLS"), (-150, 246, "BONES"), (300, -120, "PLANKS"), (-330, -40, "KELP"), (40, -180, "SHELLS"),
            (-180, 330, "KELP"), (200, -330, "BONES")]


def piece(name):
    atlas = Image.open("assets/maps/seafoam.png").convert("RGBA")
    i = PIECES.index(name)
    return atlas.crop((i % 4 * 96, i // 4 * 80, i % 4 * 96 + 96, i // 4 * 80 + 80))


def stamp(panels, art, fx, fy, flip, on_floor):
    """Carimba a peça com o pé (48, 58) em (fx, fy). No chão, só onde é chão comum; no gelo ela fica presa embaixo."""
    if flip:
        art = art.transpose(Image.FLIP_LEFT_RIGHT)
    dry, ice, m1 = panels
    for v in range(80):
        for u in range(96):
            r, g, b, a = art.getpixel((u, v))
            X, Y = int(fx) - 48 + u, int(fy) - 58 + v
            if a < 16 or not (0 <= X < SIZE and 0 <= Y < SIZE):
                continue
            code = m1.getpixel((X, Y))[0] >> 5
            if on_floor and code != 0:
                continue
            k = a / 255.0
            d0 = dry.getpixel((X, Y))
            col = tuple(int(d0[i] + ((r, g, b)[i] - d0[i]) * k) for i in range(3))
            dry.putpixel((X, Y), col + (255,))
            if on_floor:
                i0 = ice.getpixel((X, Y))
                ice.putpixel((X, Y), tuple(int(i0[i] + (col[i] - i0[i]) * 0.3 * k) for i in range(3)) + (255,))
                if a > 200:
                    m = m1.getpixel((X, Y))
                    m1.putpixel((X, Y), (m[0], 255 if "PLANK" in name_now[0] else m[1], m[2], m[3]))
            else:
                ice.putpixel((X, Y), col + (255,))
                m = m1.getpixel((X, Y))
                m1.putpixel((X, Y), (5 << 5, 200 if a > 200 and v < 40 else 255, m[2], m[3]))


name_now = [""]


# ------------------------------------------------------------------------------------------------ muralhas

class Rnd:
    """Sorteio reproduzível em sequência."""

    def __init__(self, seed):
        self.s, self.k = seed, 0

    def __call__(self, a=0.0, b=1.0):
        self.k += 1
        return a + (b - a) * h2(self.k, self.k * 7 + 3, self.s)


def rgb(c):
    return (int(c[0]), int(c[1]), int(c[2]), 255)


DARK = rgb(mix(SEA[0], INK, 0.4))
LYING = (160, 78)  # quadro da muralha deitada: 8 px de folga dos lados, o pé sul na linha 72
STANDING = (48, 190)  # de pé: o pé sul na linha 184
FOOT = 6  # linhas abaixo do pé


def ice_block(d, x0, x1, y0, y1, hl, hr, cracked, rnd):
    """Bloco de gelo do mar: base (x0..x1, y0..y1), alturas à esquerda e à direita. Topo nevado, frente em duas facetas,
    pé esverdeado de água presa, contorno."""
    x0, x1, y0, y1, hl, hr = int(x0), int(x1), int(y0), int(y1), int(hl), int(hr)
    xm = x0 + max(2, int((x1 - x0) * rnd(0.5, 0.78)))
    hm = hl + (hr - hl) * (xm - x0) / max(1, x1 - x0)
    d.polygon([(x0, y1 - hl), (x1, y1 - hr), (x1, y1), (x0, y1)], fill=rgb(ICE[2] if not cracked else mix(ICE[2], ICE[1], 0.5)))
    d.polygon([(xm, y1 - hm), (x1, y1 - hr), (x1, y1), (xm, y1)], fill=rgb(ICE[1]))
    low = max(2, int(min(hl, hr) * 0.32))
    d.polygon([(x0, y1 - low), (xm, y1 - low - 2), (x1, y1 - low + 1), (x1, y1), (x0, y1)], fill=rgb(mix(ICE[0], SEA[2], 0.45)))
    d.polygon([(x0, y0 - hl), (x1, y0 - hr), (x1, y1 - hr), (x0, y1 - hl)], fill=rgb(ICE[3]))
    if not cracked and x1 - x0 > 6:
        d.polygon([(x0 + 1, y0 - hl + 1), (x1 - 3, y0 - hr + 1), (x1 - 5, y1 - hr - 3), (x0 + 1, y1 - hl - 2)], fill=rgb(ICE[4]))
    if y1 - y0 > 5:
        # O topo também tem faceta: o lado que cai fica na sombra.
        d.polygon([(xm, y0 - hm), (x1, y0 - hr), (x1, y1 - hr), (xm, y1 - hm)], fill=rgb(ICE[2] if hr <= hl else ICE[3]))
        if not cracked and hr > hl:
            d.polygon([(xm + 1, y0 - hm + 1), (x1 - 1, y0 - hr + 1), (x1 - 2, y1 - hr - 2), (xm + 1, y1 - hm - 2)], fill=rgb(ICE[4]))
        d.line([(xm, y0 - hm), (xm, y1 - hm)], fill=rgb(ICE[1]))
    d.line([(x0 + 2, y1 - hl + 3), (xm - 1, y1 - low - 1)], fill=rgb(ICE[3]))
    d.line([(x0, y1 - hl), (x1, y1 - hr)], fill=rgb(ICE[4]))
    d.line([(x0, y0 - hl), (x1, y0 - hr), (x1, y1), (x0, y1), (x0, y0 - hl)], fill=DARK)
    if cracked:
        # Racha escura de cima a baixo, com a quina clara ao lado.
        cx = x0 + int((x1 - x0) * rnd(0.25, 0.7))
        pts = [(cx, y0 - min(hl, hr)), (cx + 2, y1 - hm + 1), (cx - 1, y1 - hm // 2), (cx + 1, y1)]
        d.line(pts, fill=rgb(SEA[0]))
        d.line([(a + 1, b) for a, b in pts[1:]], fill=rgb(ICE[4]))


def shard(d, x, y, w, h, lean, rnd):
    """Coluna de basalto arrancada da calçada, tombada de lado."""
    x, y, w, h, lean = int(x), int(y), int(w), int(h), int(lean)
    d.polygon([(x, y), (x + w, y), (x + w + lean, y - h), (x + lean, y - h)], fill=rgb(BAS[2]))
    d.polygon([(x + w * 2 // 3, y), (x + w, y), (x + w + lean, y - h), (x + w * 2 // 3 + lean, y - h)], fill=rgb(BAS[1]))
    d.polygon([(x + lean, y - h), (x + w + lean, y - h), (x + w + lean - 1, y - h - 2), (x + lean + 1, y - h - 2)], fill=rgb(BAS[3] if rnd() < 0.6 else BAS[4]))
    d.line([(x, y), (x + lean, y - h), (x + lean + 1, y - h - 2), (x + w + lean - 1, y - h - 2), (x + w + lean, y - h), (x + w, y), (x, y)], fill=rgb(BAS[0]))


def wall_frame(lying, cracked):
    """A muralha: crista de pressão de gelo do mar que rompe a junta do basalto. Blocos de alturas diferentes, colunas de
    basalto arrancadas no pé. Rachada: blocos mais baixos e baços, rachas escuras, pedaços caídos."""
    w, h = LYING if lying else STANDING
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    rnd, bad = Rnd(7 if lying else 11), Rnd(23 if lying else 29)
    ys = h - FOOT
    yn = ys - (32 if lying else 144)
    blocks = []
    if lying:
        for row, (a, b, lo, hi) in enumerate(((yn + 1, yn + 17, 20, 34), (yn + 14, ys - 1, 9, 21))):
            x = 9 + (0 if row == 0 else 3)
            while x < w - 14:
                bw = rnd(13, 25) if row == 0 else rnd(10, 21)
                x1 = min(w - 9, x + bw)
                edge = min(x - 8, w - 8 - x1) < 10
                hh = rnd(lo, hi) * (0.55 if edge else 1.0)
                tilt = rnd(-4, 4)
                gap = row == 1 and rnd() < 0.16
                if not gap:
                    blocks.append([x, x1, a, b, hh + tilt, hh - tilt])
                x = x1 - rnd(0, 2) + (rnd(3, 7) if gap else 0)
    else:
        # Vista de ponta: blocos curtos, largos e estreitos, altos e baixos alternados, para a frente de cada um aparecer.
        y, k = yn + 1, 0
        while y < ys - 5:
            dep = rnd(9, 17)
            y1 = min(ys - 1, y + dep)
            hh = rnd(10, 18) + (14 if k % 2 == 1 else 0) - (5 if y - yn < 6 else 0)
            tilt = rnd(-6, 6)
            blocks.append([8 + rnd(-3, 8), 40 - rnd(-3, 8), y, y1, hh + tilt, hh - tilt])
            y = y1 + rnd(0, 3)
            k += 1
    fallen = []
    for bl in blocks:
        if cracked:
            drop = bad(2, 7) if bad() < 0.7 else 0
            bl[4] -= drop
            bl[5] -= drop * bad(0.4, 1.3)
            bl[0] += round(bad(-1, 1))
            if bad() < 0.22:
                fallen.append((bl[0] + 2, bl[3]))
                bl[4] *= 0.5
                bl[5] *= 0.5
        ice_block(d, bl[0], bl[1], bl[2], bl[3], max(4, bl[4]), max(4, bl[5]), cracked, rnd)
    # No pé: basalto arrancado e lascas de gelo.
    n = 9 if lying else 4
    for k in range(n):
        if lying:
            shard(d, 8 + rnd(0, w - 24), ys + rnd(0, 4), rnd(4, 6), rnd(5, 10), rnd(-3, 3), rnd)
        else:
            shard(d, 4 + rnd(0, w - 14), ys + rnd(0, 4), rnd(4, 6), rnd(5, 9), rnd(-3, 3), rnd)
    if not lying:
        for k in range(10):
            side = k % 2
            shard(d, (2 + rnd(0, 4)) if side == 0 else (w - 9 - rnd(0, 3)), yn + 14 + k * 13 + rnd(0, 6), rnd(4, 5), rnd(5, 9), rnd(-2, 2), rnd)
    else:
        for x in (3, w - 9):
            shard(d, x, ys - 8 - rnd(0, 10), 5, rnd(6, 10), 2 if x < 20 else -2, rnd)
    for fx, fy in fallen:
        ice_block(d, fx, fx + bad(5, 9), fy + 1, fy + 5, 3, 4, True, bad)
    for k in range(10 if lying else 8):
        cx, cy = int(rnd(4, w - 4)), int(ys + rnd(-2, 5)) if lying else int(rnd(yn, ys + 4))
        if img.getpixel((cx, min(h - 1, cy)))[3] == 0:
            d.rectangle([cx, cy, cx + 1, cy + 1], fill=rgb(ICE[4] if k % 2 else ICE[3]))
    return img


def walls():
    """wall.png: em cima 2 quadros deitada (inteira, rachada); embaixo 2 de pé."""
    img = Image.new("RGBA", (LYING[0] * 2, LYING[1] + STANDING[1]), (0, 0, 0, 0))
    for f in range(2):
        img.paste(wall_frame(True, f == 1), (f * LYING[0], 0))
        img.paste(wall_frame(False, f == 1), (f * STANDING[0], LYING[1]))
    return img


RUB_L = (176, 60)  # chão em volta da muralha deitada: a área sólida de 144 x 32 no meio
RUB_S = (60, 176)


def ground_frame(lying, f):
    """O chão da muralha, sem volume. 0: de pé (geada que se espalha da junta, lajes de basalto levantadas, lascas e a
    sombra de contato). 1: quebrada (cacos baixos, basalto solto, água do degelo). 2: os cacos derretendo."""
    w, h = RUB_L if lying else RUB_S
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    fw, fh = (144, 32) if lying else (32, 144)
    x0, y0 = (w - fw) // 2, (h - fh) // 2
    reach = (9, 9, 5)[f]
    for v in range(h):
        for u in range(w):
            du = max(x0 - u, 0, u - (x0 + fw - 1))
            dv = max(y0 - v, 0, v - (y0 + fh - 1))
            dist = math.hypot(du, dv) + (noise(u / 4.0, v / 4.0, 140 + f) - 0.5) * 6
            b = bayer(u, v)
            inside = du == 0 and dv == 0
            if f > 0 and inside and min(u - x0, x0 + fw - 1 - u, v - y0, y0 + fh - 1 - v) < 7 * noise(u / 5.0, v / 5.0, 150 + f):
                inside = False  # a poça do degelo não é um retângulo
            col = None
            if f == 0:
                # Sombra de contato, para baixo e à direita, por cima da geada.
                sdu = max(x0 + 4 - u, 0, u - (x0 + fw + 5))
                sdv = max(y0 + 6 - v, 0, v - (y0 + fh + 4))
                if inside:
                    col = ICE[0] if b < 0.7 else SEA[1]
                elif sdu == 0 and sdv == 0 and b < 0.62:
                    col = INK
                elif dist < 2.5:
                    col = ICE[3] if h2(u, v, 141) < 0.8 else ICE[4]
                elif dist < reach and b < 0.75 - dist / reach * 0.7:
                    col = ICE[2] if dist < 5 else ICE[1]
            else:
                wet = dist < reach + (2 if inside else 0)
                if inside and b < (0.8 if f == 1 else 0.55):
                    col = SEA[2] if h2(u >> 1, v >> 1, 142) < 0.5 else ICE[0]
                elif wet and b < (0.6 if f == 1 else 0.35) - dist / reach * 0.4:
                    col = ICE[1] if f == 1 else SEA[3]
            if col:
                img.putpixel((u, v), rgb(col))
    d = ImageDraw.Draw(img)
    rnd = Rnd(31 + f + (0 if lying else 5))
    # Lajes de basalto levantadas em volta da junta.
    for k in range(12 if lying else 11):
        t = rnd()
        out = rnd(1, 7 if f < 2 else 4)
        if lying:
            px, py = x0 + t * fw, (y0 - out - 3) if k % 2 == 0 else (y0 + fh + out)
        else:
            px, py = (x0 - out - 5) if k % 2 == 0 else (x0 + fw + out), y0 + t * fh
        px, py = int(px), int(py)
        s2 = int(rnd(2, 4))
        pts = [(px, py + 1), (px + s2, py), (px + s2 + 3, py + 1), (px + s2 + 2, py + 3), (px + 1, py + 4)]
        d.polygon(pts, fill=rgb(BAS[3] if rnd() < 0.5 else BAS[2]))
        d.line(pts + [pts[0]], fill=rgb(BAS[0]))
        d.line([(px + 1, py + 5), (px + s2 + 2, py + 4)], fill=rgb(INK))
    if f > 0:
        # Cacos: blocos baixos espalhados pela área e para fora dela.
        for k in range((22 if lying else 20) if f == 1 else 9):
            bx = x0 - 6 + rnd(0, fw + 6)
            by = y0 - 2 + rnd(0, fh + 6)
            bw = rnd(4, 11) if f == 1 else rnd(3, 6)
            bh = rnd(3, 8) if f == 1 else rnd(2, 4)
            ice_block(d, bx, min(w - 2, bx + bw), by, min(h - 2, by + rnd(3, 6)), bh, bh + rnd(-2, 2), f == 2, rnd)
        for k in range(4):
            shard(d, x0 + rnd(0, fw - 6), y0 + 6 + rnd(0, fh - 6), 5, rnd(3, 5), rnd(-4, 4), rnd)
    for k in range(14):
        cx, cy = int(rnd(2, w - 3)), int(rnd(2, h - 3))
        if img.getpixel((cx, cy))[3] == 0 or f > 0:
            d.rectangle([cx, cy, cx + 1, cy + 1], fill=rgb(ICE[4] if k % 3 else ICE[3]))
    return img


def rubble():
    """rubble.png: o chão da muralha em 3 quadros (de pé, quebrada, derretendo): deitada em cima, de pé embaixo."""
    img = Image.new("RGBA", (RUB_L[0] * 3, RUB_L[1] + RUB_S[1]), (0, 0, 0, 0))
    for f in range(3):
        img.paste(ground_frame(True, f), (f * RUB_L[0], 0))
        img.paste(ground_frame(False, f), (f * RUB_S[0], RUB_L[1]))
    return img


# ------------------------------------------------------------------------------------------------ montagem

def main():
    os.makedirs(OUT, exist_ok=True)
    preview = sys.argv[sys.argv.index("--preview") + 1] if "--preview" in sys.argv else ""
    with Pool() as pool:
        rows = pool.map(row, range(SIZE), 8)
    dry = Image.new("RGBA", (SIZE, SIZE))
    ice = Image.new("RGBA", (SIZE, SIZE))
    m1 = Image.new("RGBA", (SIZE, SIZE))
    m2 = Image.new("RGBA", (SIZE, SIZE))
    for Y in range(SIZE):
        for X in range(SIZE):
            d, i, cls, ph, snow, cx, cy, ncx, ncy, joint = rows[Y][X]
            dry.putpixel((X, Y), (int(d[0]), int(d[1]), int(d[2]), 255))
            ice.putpixel((X, Y), (int(i[0]), int(i[1]), int(i[2]), 255))
            m1.putpixel((X, Y), (cls * 32 + ph, snow, max(0, min(SIDE - 1, cx)), 128 + max(0, min(SIDE - 1, cy))))
            m2.putpixel((X, Y), (max(0, min(SIDE - 1, ncx)), max(0, min(SIDE - 1, ncy)), joint, 255))
    for a, d, name, flip in ON_RIM:
        rad = math.radians(a)
        px, py = (R + d) * math.cos(rad), (R + d) * math.sin(rad)
        lx, ly, ix, iy, _ = hexa(px, py)
        h = col_h(ix, iy, *hex_mid(px, py, lx, ly))
        name_now[0] = name
        stamp((dry, ice, m1), piece(name), C + px, C + py - h, flip, False)
    for x, y, name in ON_FLOOR:
        name_now[0] = name
        stamp((dry, ice, m1), piece(name), C + x, C + y, h2(x, y, 130) < 0.5, True)
    # pools.png: a água de cada poça, para aparecer por cima da nevasca. Em cima, pontilhada; embaixo, cheia e contornada.
    pc = 144
    pools = Image.new("RGBA", (pc * len(POOLS), pc * 2), (0, 0, 0, 0))
    for k, (px, py, pr) in enumerate(POOLS):
        def wet(u, v):
            X, Y = int(C + px) - pc // 2 + u, int(C + py) - pc // 2 + v
            return 0 <= u < pc and 0 <= v < pc and rows[Y][X][2] == 4
        for v in range(pc):
            for u in range(pc):
                if wet(u, v):
                    rimmed = not (wet(u - 1, v) and wet(u + 1, v) and wet(u, v - 1) and wet(u, v + 1))
                    inner = not (wet(u - 3, v) and wet(u + 3, v) and wet(u, v - 3) and wet(u, v + 3))
                    if ((u >> 1) + (v >> 1)) % 2 == 0 or rimmed:
                        pools.putpixel((k * pc + u, v), SEA[1] + (255,))
                    pools.putpixel((k * pc + u, pc + v), (SEA[4] if rimmed else (SEA[2] if inner and ((u + v) >> 1) % 2 == 0 else SEA[0])) + (255,))
                elif wet(u - 1, v) or wet(u + 1, v) or wet(u, v - 1) or wet(u, v + 1):
                    pools.putpixel((k * pc + u, pc + v), FOAM + (255,))
    pools.save(os.path.join(OUT, "pools.png"))
    sheet = Image.new("RGBA", (SIZE * 2, SIZE * 2))
    sheet.paste(dry, (0, 0))
    sheet.paste(ice, (SIZE, 0))
    sheet.paste(m1, (0, SIZE))
    sheet.paste(m2, (SIZE, SIZE))
    sheet.save(os.path.join(OUT, "floor.png"))
    w = walls()
    w.save(os.path.join(OUT, "wall.png"))
    rb = rubble()
    rb.save(os.path.join(OUT, "rubble.png"))
    if preview:
        os.makedirs(preview, exist_ok=True)
        dry.convert("RGB").save(os.path.join(preview, "dry.png"))
        ice.convert("RGB").save(os.path.join(preview, "ice.png"))
        w.resize((w.width * 3, w.height * 3), Image.NEAREST).save(os.path.join(preview, "wall.png"))
        rb.resize((rb.width * 3, rb.height * 3), Image.NEAREST).save(os.path.join(preview, "rubble.png"))
    print("frost arena: floor %dx%d, wall %dx%d, rubble %dx%d" % (sheet.width, sheet.height, w.width, w.height, rb.width, rb.height))


if __name__ == "__main__":
    main()
