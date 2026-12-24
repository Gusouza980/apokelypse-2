#!/usr/bin/env python3
"""Arte da arena do Moltres, final da Estrada Vitória (plano docs/plans/2026-12-22-kanto-mapas-secretos.md, S4f).

O Relógio do Cume: o último patamar da Via dos Desafiantes, no alto da montanha, a céu aberto. É o marco das oito insígnias
do mapa (a estela de oito encaixes) em tamanho de terraço: um sol de cobre no meio, oito encaixes de insígnia em volta e,
para fora de cada um, a laje comprida da hora dele. Os encaixes são as bocas por onde a montanha responde (as colunas de
lava) e as lajes são onde a sombra de cada coluna cai quando o sol desce. Tudo em pixels de arte (1 = 2 px de mundo), com
o centro da arena no meio da imagem. Lê as colunas e a sombra de data/legend_finales.json e recorta as peças de
assets/maps/victory.png (tools/paint_victory.gd), para a arena ter a mesma mão do mapa.
Uso: python3 tools/paint_pyre_arena.py [--preview pasta] [--only floor,sprites] e depois godot --headless --path . --import
Saída em assets/arena/pyre/:
- floor.png   3 painéis de SIZE px lado a lado (shaders/pyre_arena_floor.gdshader): [inteiro | consumido | meta].
    meta: R = classe (0 chão, 1 fixo: borda e encosta, 2 longe: vira nuvem), G = limiar do consumo (a fase da luta troca o
    inteiro pelo consumido de onde o calor sai para fora), B = ordem da junta (0 = miolo da laje; 1..255: as juntas acendem
    nessa ordem no aviso do fogo), A = 255.
- flames.png  línguas de fogo: 4 quadros x 3 alturas, 16 x 16 cada;
- column.png  a coluna de lava: 3 quadros quente, 1 esfriando, 3 afundando; COL_W x COL_H cada (ArenaBlock, "lavacol");
- socket.png  o chão de cada encaixe, sem volume, SOCK px: aviso (3), de pé quente, de pé fria (sol), crosta quente, crosta fria;
- ember.png   a brasa do renascimento: 4 tamanhos x 2 quadros + batida, EMB px; e as penas-chama do relógio;
- bits.png    peças soltas da entrada e do desfecho: pena caindo (4), pena no chão, pena queimando (4), sombra das asas (3 tamanhos).
"""
import json
import math
import os
import sys
from multiprocessing import Pool

from PIL import Image

SIZE = 1088
C = SIZE // 2
R = 416.0  # raio da arena em px de arte
WALK = R - 14.0  # ArenaGrid.RING = 28 px de mundo
SIDE = 26
CELL = 32
OUT = "assets/arena/pyre"
INK = (14, 10, 12)
SLATE = [(25, 20, 22), (43, 35, 36), (64, 53, 52), (89, 74, 69), (123, 106, 95)]
VIA = [(70, 61, 54), (105, 93, 80), (139, 126, 106), (179, 165, 136)]
GOLD = [(74, 55, 31), (143, 108, 51), (219, 181, 97)]
COPPER = [(58, 32, 26), (112, 58, 40), (160, 92, 56), (206, 140, 84)]
HOT = [(74, 22, 16), (158, 48, 21), (237, 115, 36), (255, 204, 102)]
# Brasa morta: o bronze e as juntas do chão consumido. Fica abaixo de qualquer aviso (que começa em HOT[1]).
DEAD = [(40, 17, 16), (58, 22, 18), (76, 30, 22)]
PIT = (16, 9, 10)
HAZE = [(13, 14, 22), (22, 24, 36), (34, 38, 54)]
_B = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]

DATA = json.load(open("data/legend_finales.json"))
_W = DATA["leaders"]["victory_road"]["arena"]["walls"]
# Ordem horária a partir do sudoeste: é a ordem das insígnias (1 a 8). Centro de cada encaixe em px de arte.
ORDER = "EFAGBCDH"
COLS = [(_W[k][0] * 16 + 8, _W[k][1] * 16 + 8) for k in ORDER]
SH_W = DATA["arenas"]["pyre"]["shadow_w"] / 4.0  # meia largura da sombra, em px de arte
SH_L = 16.0 + DATA["arenas"]["pyre"]["shadow_len"] / 2.0
DAIS = 56.0
SUN = 21.0
VIA_X = -4.0
VIA_W = 22.0
COLLAR = 25.0
WELL = 17.0
DIAL = 330.0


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
    return ramp[max(0, min(len(ramp) - 1, int(math.floor(i))))]


def mix(a, b, k):
    return (a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k)


def mul(a, k):
    return (a[0] * k, a[1] * k, a[2] * k)


def tint(a, t):
    return (a[0] * t[0], a[1] * t[1], a[2] * t[2])


# ------------------------------------------------------------------------------------------------ planta

def col_frame(x, y, i):
    """(ao longo, de lado) do ponto em relação ao encaixe i: 'ao longo' aponta para fora do centro."""
    cx, cy = COLS[i]
    l = math.hypot(cx, cy)
    ox, oy = cx / l, cy / l
    dx, dy = x - cx, y - cy
    return dx * ox + dy * oy, dx * oy - dy * ox


def near_col(x, y):
    best, bd = 0, 1e9
    for i, (cx, cy) in enumerate(COLS):
        d = (x - cx) ** 2 + (y - cy) ** 2
        if d < bd:
            best, bd = i, d
    return best, math.sqrt(bd)


def feature(x, y):
    """O que é o ponto do terraço: ('sun'|'dais'|'well'|'collar'|'hour'|'ray'|'via'|'dial'|'', índice, a, b)."""
    r = math.hypot(x, y)
    i, d = near_col(x, y)
    if d < WELL:
        return "well", i, d, 0.0
    if d < COLLAR:
        return "collar", i, d, 0.0
    if r < SUN + 27.0:
        return "sun", 0, r, 0.0
    if r < DAIS:
        return "dais", 0, r, 0.0
    for k in range(8):
        al, cr = col_frame(x, y, k)
        if 0.0 < al < SH_L and abs(cr) < SH_W:
            return "hour", k, al, cr
    # O raio de bronze do sol até o encaixe.
    for k in range(8):
        cx, cy = COLS[k]
        l = math.hypot(cx, cy)
        al = (x * cx + y * cy) / l
        cr = (x * cy - y * cx) / l
        if DAIS <= al < l and abs(cr) < 2.6:
            return "ray", k, al, cr
    if y > 0 and abs(x - VIA_X) < VIA_W and r < WALK + 40:
        return "via", 0, x - VIA_X, y
    if abs(r - DIAL) < 4.0:
        return "dial", 0, r - DIAL, 0.0
    return "", 0, 0.0, 0.0


RW = 15.0


def slab(x, y):
    """Laje do calçamento em anéis: (anel, índice, borda em px, meio x, meio y)."""
    r = math.hypot(x, y)
    k = int((r - DAIS) / RW) if r >= DAIS else -1
    r0 = DAIS + k * RW
    rm = r0 + RW * 0.5
    n = max(8, int(round(math.tau * rm / (19.0 + 7.0 * h2(k, 0, 401)))))
    off = h2(k, 1, 402)
    a = (math.atan2(y, x) / math.tau + off) % 1.0
    i = int(a * n)
    fa = a * n - i
    arc = math.tau * r / n
    edge = min(r - r0, r0 + RW - r, fa * arc, (1 - fa) * arc)
    am = ((i + 0.5) / n - off) * math.tau
    return k, i, edge, rm * math.cos(am), rm * math.sin(am)


def bedrock(mx, my):
    """A montanha de volta: manchas de rocha viva onde o calçamento cedeu."""
    r = math.hypot(mx, my)
    if r < DAIS + 26:
        return False
    n = fbm(mx / 74.0 + 5.3, my / 74.0 - 2.1, 411)
    n += 0.10 * max(0.0, (r - 250.0) / 150.0)
    return n > 0.60


def heat(x, y):
    """Limiar do consumo, 0..1: o calor sai das bocas e do sol, e corre pelas juntas."""
    r = math.hypot(x, y)
    _, d = near_col(x, y)
    base = min(d / 150.0, max(0.0, r - SUN) / 210.0, max(0.0, (WALK + 30 - r)) / 260.0 + 0.25)
    n = fbm(x / 46.0 + 9, y / 46.0 + 4, 421)
    return max(0.02, min(0.98, base * 0.85 + (n - 0.5) * 0.55 + 0.12))


# ------------------------------------------------------------------------------------------------ símbolos das insígnias

def emblem(i, u, v):
    """Desenho gravado no tampão do encaixe i (u, v a partir do meio, px de arte): True onde é bronze."""
    au, av = abs(u), abs(v)
    r = math.hypot(u, v)
    if i == 0:  # Rocha: octógono
        return max(au, av) < 8 and au + av < 11.5 and not (max(au, av) < 5 and au + av < 7)
    if i == 1:  # Cascata: gota
        if v < -1:
            return au < (v + 10) * 0.55 and v > -10
        return r < 6.6 and not (math.hypot(u + 1.5, v - 1.5) < 2.2)
    if i == 2:  # Trovão: sol de oito pontas
        a = math.atan2(v, u)
        return r < 3.6 or (4.6 <= r < 5.4 + 4.4 * max(0.0, math.cos(a * 8.0)) ** 2 and abs(math.sin(a * 4.0)) < 0.62)
    if i == 3:  # Arco-íris: flor de quatro pétalas
        return r < 2.6 or min(math.hypot(au - 5, av), math.hypot(au, av - 5)) < 3.4
    if i == 4:  # Alma: coração
        return (math.hypot(au - 3.4, v + 2.6) < 4.0 or (v >= -2.6 and au < 7.4 - (v + 2.6) * 0.82 and v < 7.5)) and not r < 1.4
    if i == 5:  # Pântano: círculos
        return 7.0 <= r < 9.0 or 3.2 <= r < 5.0 or r < 1.4
    if i == 6:  # Vulcão: chama
        if v > 2:
            return math.hypot(u, v - 2) < 6.4 and not math.hypot(u, v - 4) < 2.4
        w = 6.4 * (1.0 - (2 - v) / 11.5) ** 0.8 if v > -9.5 else 0
        return abs(u - math.sin(v * 0.5) * 1.6) < w
    # Terra: folha com nervura
    if abs(u + v) < 0.8 and abs(u - v) < 17:
        return False
    p, q = (u - v) * 0.7071, (u + v) * 0.7071
    return (p / 9.5) ** 2 + (q / 4.6) ** 2 < 1.0


# ------------------------------------------------------------------------------------------------ encosta e borda

CRAG_FROM, CRAG_TO = 196.0, 344.0  # arco do norte onde o cume continua para cima (graus; 270 = norte)


def crag_col(x):
    """Faceta do paredão do norte em x: (índice, x dentro dela 0..1, largura)."""
    k = int(math.floor(x / 34.0))
    best = None
    for j in (k - 1, k, k + 1):
        x0 = j * 34.0 + h2(j, 0, 431) * 20.0
        x1 = (j + 1) * 34.0 + h2(j + 1, 0, 431) * 20.0
        mid = x0 + (x1 - x0) * (0.3 + 0.4 * h2(j, 1, 432))
        if x0 <= x < mid:
            best = (j * 2, (x - x0) / (mid - x0), mid - x0)
        elif mid <= x < x1:
            best = (j * 2 + 1, (x - mid) / (x1 - mid), x1 - mid)
    return best or (0, 0.5, 10.0)


def crag_h(x):
    """Altura do paredão do norte (px de arte) na coluna de x: o cume sobe atrás do parapeito, mais alto no meio."""
    if abs(x) > 372.0:
        return 0.0
    f, u, w = crag_col(x)
    env = min(1.0, (372.0 - abs(x)) / 90.0)
    tall = 26.0 + 50.0 * h2(f >> 1, 2, 433) + (0.0 if f & 1 else 10.0)
    slope = (u - 0.5) * w * (0.55 if f & 1 else -0.35)
    return max(0.0, env * (tall + slope))


def outside(x, y, b):
    """Fora do terraço: (cor, classe). Parapeito, patamar de fora, encosta em cristas e o longe."""
    r = math.hypot(x, y)
    ang = math.degrees(math.atan2(y, x)) % 360.0
    north = y < 0
    # Parapeito: blocos da pedra da via, com falhas. Ao norte vê-se a face de dentro; ao sul, só o topo e a queda.
    seg = int(ang / 3.4)
    gap = h2(seg, 0, 441) < 0.16 or (80.0 < ang < 100.0)
    blk = (ang / 3.4) % 1.0
    if r < R + 1.0:
        if gap:
            col = pick(SLATE, 1.0 + 1.6 * h2(int(x) >> 1, int(y) >> 1, 442))
            return col, 1
        tone = 1.2 + h2(seg, 1, 443) * 1.2
        top = r < WALK + 8.5 if north else True
        if blk < 0.07 or blk > 0.93:
            return INK, 1
        if top:
            col = pick(VIA, tone + (0.9 if r < WALK + 2.0 else 0.0))
            if r > R - 1.2:
                col = mul(pick(VIA, tone), 0.6)
            return mul(col, 0.84), 1
        return mul(pick(VIA, tone - 1.0), 0.72), 1
    # Paredão do norte: o cume sobe atrás do parapeito em facetas de pedra (colunas na tela, como os penhascos do mapa).
    ch = 0.0
    if north and abs(x) < R:
        foot = -math.sqrt(R * R - x * x)
        ch = crag_h(x)
        up = foot - y
        if ch > 0.0 and 0.0 <= up < ch:
            f, u, w = crag_col(x)
            tone = (2.9 if f & 1 == 0 else 1.5) + h2(f, 3, 451) * 0.7 - (0.7 if up < 7 else 0.0) + (b - 0.5) * 0.5
            strata = noise(x / 14.0 + f * 3.1, (up + u * 9.0) / 5.0, 452)
            if strata > 0.7:
                tone += 0.8
            elif strata < 0.24:
                tone -= 0.8
            col = pick(SLATE, tone)
            if u * w < 1.0:
                col = INK if f & 1 == 0 else mul(SLATE[0], 0.9)
            if up > ch - 1.5:
                col = SLATE[4]
            elif up > ch - 3.0 and f & 1 == 0:
                col = SLATE[3]
            if up < 1.5:
                col = INK
            return tint(col, (0.93, 0.92, 1.0)), 1
        ch = max(0.0, ch) * (foot - y > 0)
    out = r - R if ch <= 0.0 else (-math.sqrt(R * R - x * x) - ch - y) * 0.9
    # Patamar de fora: prateleira de rocha onde ficam as estátuas.
    shelf = 26.0 + 10.0 * noise(ang / 9.0, 1.0, 461)
    if ch > 0.0:
        shelf = 20.0 + 16.0 * noise(x / 40.0, 2.0, 463)
    if out < shelf:
        n = fbm(x / 21.0, y / 21.0, 462)
        tone = 1.2 + n * 2.0 + (b - 0.5) * 0.5
        col = pick(SLATE, tone)
        ledge = (n * 7.0) % 1.0
        if ledge < 0.12:
            col = SLATE[0]
        elif ledge < 0.24:
            col = pick(SLATE, tone + 1)
        if out < 2.0 and ch <= 0.0:
            col = SLATE[0]
        if out > shelf - 1.6:
            col = SLATE[3]
        return tint(col, (0.96, 0.93, 0.97)), 1
    # Encosta: cristas radiais que descem para o escuro, em degraus de luz; depois o longe.
    down = out - shelf
    rid = noise(ang / 5.2 + down * 0.006, down / 150.0, 471) * 0.65 + noise(ang / 1.9, down / 46.0, 472) * 0.35
    lit = (noise((ang + 1.2) / 5.2 + down * 0.006, down / 150.0, 471) * 0.65 + noise((ang + 1.2) / 1.9, down / 46.0, 472) * 0.35) - rid
    fall = down / 118.0
    tone = 2.7 - fall * 2.6 + (0.9 if lit < -0.03 else (-0.8 if lit > 0.03 else 0.0)) + (b - 0.5) * 0.7
    if down < 3.0:
        tone = 0.0
    col = tint(pick(SLATE, tone), (0.86, 0.86, 1.0))
    if abs((rid * 9.0) % 1.0 - 0.5) < 0.06 and fall < 0.8:
        col = mul(col, 0.7)
    far = fall + (b - 0.5) * 0.3 + (rid - 0.5) * 0.4
    if far > 0.92:
        return HAZE[0], 2
    if far > 0.74:
        col = HAZE[0] if b < (far - 0.74) / 0.18 else mix(col, HAZE[0], 0.5)
    return col, 1


# ------------------------------------------------------------------------------------------------ terraço

def floor_px(X, Y):
    """(inteiro, consumido, classe, limiar 0..255, ordem da junta)."""
    x, y = X - C + 0.5, Y - C + 0.5
    b = bayer(X, Y)
    r = math.hypot(x, y)
    if r >= WALK:
        col, cls = outside(x, y, b)
        th = heat(x, y)
        burnt = col
        if cls == 1 and r < R + 1.0:
            # o parapeito chamusca e algumas pedras caem
            burnt = mul(col, 0.62) if h2(int(math.degrees(math.atan2(y, x)) % 360.0 / 3.4), 2, 481) < 0.75 else PIT
        return col, burnt, cls, 255 if cls == 2 else int(60 + th * 150), 0
    what, i, a, c2 = feature(x, y)
    th = heat(x, y)
    seam = 0
    whole = None
    burnt = None
    if what == "well":
        # Tampão do encaixe: pedra clara com a insígnia gravada em bronze. Consumido: a boca aberta, lava lá no fundo.
        cx, cy = COLS[i]
        u, v = x - cx, y - cy
        tone = 1.5 + (0.6 if u + v < -6 else (-0.5 if u + v > 8 else 0.0)) + (b - 0.5) * 0.5
        whole = mul(pick(VIA, tone), 0.86)
        if emblem(i, u, v):
            whole = GOLD[1] if not emblem(i, u - 1, v - 1) else (GOLD[0] if not emblem(i, u + 1, v + 1) else mul(GOLD[1], 0.82))
        elif emblem(i, u - 1, v - 1):
            whole = mul(VIA[0], 0.7)
        if a > WELL - 1.5:
            whole = INK
        depth = WELL - a
        burnt = PIT
        if depth < 1.5:
            burnt = INK
        elif depth < 4.5:
            burnt = mul(VIA[0], 0.55) if v < 0 else DEAD[2]
        elif h2(int(u) >> 1, int(v) >> 1, 491) < 0.3 + 0.3 * (a / WELL):
            burnt = DEAD[1]
        th = 0.03
    elif what == "collar":
        cx, cy = COLS[i]
        u, v = x - cx, y - cy
        ang = math.atan2(v, u)
        seg = int((ang / math.tau + 0.5) * 12.0)
        fa = (ang / math.tau + 0.5) * 12.0 - seg
        tone = 1.6 + h2(i, seg, 492) * 1.0 + (0.5 if u + v < -4 else (-0.4 if u + v > 6 else 0.0))
        whole = mul(pick(VIA, tone), 0.9)
        if a < WELL + 2.6:
            whole = GOLD[1] if u + v < 0 else GOLD[0]
        elif a > COLLAR - 1.3:
            whole = INK if u + v > -4 else mul(VIA[0], 0.6)
            seam = 1 + int(h2(i, 3, 493) * 60)
        elif fa < 0.09 or fa > 0.91:
            whole = mul(VIA[0], 0.62)
            seam = 20 + int(h2(i, seg, 494) * 120)
        burnt = mul(whole, 0.6)
        if a < WELL + 2.6:
            burnt = DEAD[2] if u + v < 0 else DEAD[0]
        elif h2(i, seg, 495) < 0.3:
            burnt = mul(whole, 0.36)
        th = min(th, 0.12 + 0.1 * h2(i, seg, 496))
    elif what == "sun":
        # O sol de cobre: disco gravado e dezesseis raios em chama, embutidos na pedra clara do último degrau.
        ang = math.atan2(y, x)
        k16 = (ang / math.tau * 16.0) % 1.0
        long = int(ang / math.tau * 16.0 + 16) % 2 == 0
        reach = SUN + (23.0 if long else 13.0)
        wav = abs(k16 - 0.5) * 2.0
        tip = (a - SUN) / (reach - SUN)
        tone = 1.6 + (b - 0.5) * 0.6 + (0.5 if x + y < -8 else 0.0)
        whole = mul(pick(VIA, tone), 0.84)
        if a < SUN:
            ring = int(a / 4.2)
            whole = COPPER[2] if (x + y) < -3 + ring % 2 * 4 else COPPER[1]
            if abs(a % 4.2 - 0.6) < 0.7:
                whole = COPPER[0]
            if a < 3.4:
                whole = COPPER[3]
            if a > SUN - 1.4:
                whole = INK
        elif a < reach and wav < (1.0 - tip) * 0.62 + 0.04:
            edge_k = wav > (1.0 - tip) * 0.62 - 0.14
            whole = COPPER[0] if edge_k else (COPPER[2] if k16 < 0.5 else COPPER[1])
        elif abs(a - (SUN + 27.0)) < 1.0:
            whole = mul(VIA[0], 0.7)
        burnt = mul(whole, 0.58)
        if a < SUN and abs(a % 4.2 - 0.6) < 0.7:
            burnt = DEAD[1]
        elif a < 3.4:
            burnt = DEAD[2]
        elif a < reach and wav < (1.0 - tip) * 0.62 - 0.14 and a >= SUN:
            burnt = DEAD[1] if k16 < 0.5 else DEAD[0]
        th = 0.05 + 0.2 * (a / (SUN + 27.0))
    elif what == "dais":
        # Beira do último degrau: anel de blocos claros, com a quina iluminada a noroeste e a sombra a sudeste.
        ang = math.atan2(y, x)
        seg = int((ang / math.tau + 0.5) * 22.0)
        fa = (ang / math.tau + 0.5) * 22.0 - seg
        tone = 1.5 + h2(seg, 5, 501) * 1.2
        whole = mul(pick(VIA, tone), 0.88)
        if fa < 0.06 or fa > 0.94:
            whole = mul(VIA[0], 0.6)
            seam = 30 + int(h2(seg, 6, 502) * 150)
        if a > DAIS - 1.5:
            whole = pick(VIA, 3) if x + y < -10 else INK
            seam = 1 + int(h2(seg, 7, 503) * 40)
        burnt = mul(whole, 0.55)
        if seam and h2(seg, 8, 504) < 0.6:
            burnt = DEAD[0]
    elif what == "hour":
        # A laje da hora: onde a sombra da coluna cai. Pedra clara fosca com filete de bronze e os entalhes do número.
        al, cr = a, c2
        half = 0 if cr < 0 else 1
        tone = 1.1 + (b - 0.5) * 0.5 + 0.9 * h2(int(al / 19.0) * 2 + half, i, 511)
        whole = mul(pick(VIA, tone), 0.6)
        if abs(cr) > SH_W - 1.2 or al > SH_L - 1.2:
            whole = INK
            seam = 5 + int(h2(i, int(al / 19.0), 512) * 90)
        elif abs(cr) > SH_W - 3.4 or al > SH_L - 3.4:
            whole = GOLD[1] if (cr < 0) == (COLS[i][0] > 0) else GOLD[0]
        elif al % 19.0 < 1.0 or abs(cr) < 0.6:
            whole = mul(VIA[0], 0.5)
            seam = 60 + int(h2(i, int(al / 19.0), 513) * 150)
        elif al % 19.0 < 2.0:
            whole = mul(pick(VIA, tone + 1.0), 0.6)
        else:
            # entalhes: i + 1 riscos atravessados perto da ponta
            for n in range(i + 1):
                at = SH_L - 12.0 - n * 5.0
                if abs(al - at) < 1.0 and abs(cr) < 9.0:
                    whole = mul(VIA[0], 0.5) if al < at else mul(VIA[2], 0.8)
        burnt = mul(whole, 0.56)
        if abs(cr) > SH_W - 3.4 or al > SH_L - 3.4:
            burnt = DEAD[1] if whole != INK else INK
    elif what == "ray":
        cr = c2
        whole = INK if abs(cr) > 1.6 else (GOLD[1] if cr < 0 else GOLD[0])
        if int(a / 3.0) % 9 == 0 and abs(cr) <= 1.6:
            whole = GOLD[2]
        burnt = INK if abs(cr) > 1.6 else (DEAD[2] if cr < 0 else DEAD[0])
        seam = 0 if abs(cr) <= 1.6 else 2 + int(h2(i, int(a / 14.0), 521) * 50)
        th = min(th, 0.1 + 0.5 * (a - DAIS) / 200.0)
    elif what == "via":
        # O último lance da via: degraus largos, afundados no meio por quem subiu.
        u, v = a, c2
        step = v / 16.0
        fs = step - math.floor(step)
        worn = 1.0 - min(1.0, abs(u) / 13.0)
        tone = 1.5 + h2(int(step), int((u + 40) / 15.0 + int(step) * 0.5), 531) * 1.1 - worn * 0.7 + (b - 0.5) * 0.4
        whole = mul(pick(VIA, tone), 0.8)
        jx = (u + 40 + (int(step) % 2) * 7.5) % 15.0
        if fs < 0.07:
            whole = mul(VIA[0], 0.55)
            seam = 40 + int(h2(int(step), 0, 532) * 160)
        elif fs < 0.14:
            whole = pick(VIA, tone + 1.4)
        elif jx < 1.0:
            whole = mul(VIA[0], 0.62)
            seam = 60 + int(h2(int(step), int((u + 40) / 15.0), 533) * 180)
        if abs(u) > VIA_W - 1.3:
            whole = INK
            seam = 10 + int(h2(int(step), 9, 534) * 60)
        elif abs(u) > VIA_W - 3.2:
            whole = GOLD[1] if u < 0 else GOLD[0]
        burnt = mul(whole, 0.54)
        if VIA_W - 3.2 < abs(u) <= VIA_W - 1.3:
            burnt = DEAD[1]
    elif what == "dial":
        # O aro do relógio: filete de bronze com um traço a cada hora.
        ang = math.degrees(math.atan2(y, x)) % 360.0
        whole = INK if abs(a) > 2.6 else (GOLD[1] if a < 0 else GOLD[0])
        if abs(a) <= 2.6 and (ang % 7.5) < 0.6:
            whole = GOLD[2]
        if h2(int(ang / 6.0), 0, 541) < 0.14:
            whole = None  # trecho arrancado: fica a laje
        else:
            burnt = INK if abs(a) > 2.6 else (DEAD[2] if a < 0 else DEAD[0])
            seam = 0 if abs(a) <= 2.6 else 8 + int(h2(int(ang / 6.0), 1, 542) * 80)
    if whole is None:
        k, si, e, mx, my = slab(x, y)
        rock = bedrock(mx, my)
        if rock:
            # Rocha viva: a montanha de volta, em degraus baixos (a mesma do chão dos salões).
            n = fbm(x / 44.0 + 2, y / 15.0 + 8, 551)
            tone = 0.9 + n * 2.2 + (b - 0.5) * 0.5
            whole = pick(SLATE, tone)
            ledge = (n * 8.0) % 1.0
            if ledge < 0.1:
                whole = SLATE[0]
                seam = 40 + int(h2(int(n * 8.0), int(x / 40.0) + int(y / 40.0) * 7, 552) * 200)
            elif ledge < 0.22:
                whole = pick(SLATE, tone + 1.0)
            if e < 1.6 and not bedrock(*slab(x + (x - mx) * 0.4, y + (y - my) * 0.4)[3:5]):
                whole = SLATE[0]
            burnt = mul(whole, 0.66)
            if seam:
                burnt = DEAD[1] if h2(int(n * 8.0), 3, 553) < 0.45 else mul(SLATE[0], 0.6)
        else:
            # Laje do calçamento em anéis: ardósia escura de fuligem, quina clara a noroeste, junta escura.
            hh = h2(k, si, 561)
            tone = 1.55 + hh * 1.15 + (b - 0.5) * 0.45
            soot = fbm(x / 60.0, y / 60.0, 562)
            if soot > 0.62:
                tone -= 0.5
            whole = pick(SLATE, tone)
            k2 = slab(x - 1.2, y - 1.2)
            k3 = slab(x + 1.2, y + 1.2)
            if e < 0.75:
                whole = mul(SLATE[0], 0.8)
                seam = 30 + int(h2(k, si, 563) * 220)
            elif (k2[0], k2[1]) != (k, si):
                whole = pick(SLATE, tone + 1.0)
            elif (k3[0], k3[1]) != (k, si):
                whole = pick(SLATE, tone - 0.8)
            # rachas e lascas em algumas lajes
            if hh > 0.86 and e >= 0.75:
                d = abs((x - mx) * math.cos(hh * 40.0) + (y - my) * math.sin(hh * 40.0) + math.sin((x + y) * 0.7) * 0.8)
                if d < 0.6:
                    whole = SLATE[0]
                    seam = 90 + int(hh * 150) % 160
            if hh < 0.014 and e >= 0.75:
                whole = mul(SLATE[1], 0.8) if e > 2.2 else SLATE[0]
            burnt = tint(mul(whole, 0.62), (1.0, 0.92, 0.96))
            if seam:
                hj = h2(k, si, 564)
                burnt = DEAD[1] if hj < 0.30 else (DEAD[2] if hj < 0.36 else mul(SLATE[0], 0.6))
            elif hh < 0.10 + 0.14 * (1.0 - th):
                # laje que cedeu: afunda e mostra o vermelho por baixo
                burnt = PIT if e > 2.0 else DEAD[2]
            elif e < 2.0 and h2(X >> 1, Y >> 1, 565) < 0.08:
                burnt = DEAD[0]
    if burnt is None:
        burnt = mul(whole, 0.6)
    # Sombra curta ao pé do último degrau e dos colares, do lado de lá da luz.
    if what == "" or what == "via" or what == "hour":
        if r < DAIS + 3.0 and x + y > 0:
            whole = mul(whole, 0.62)
        j, d = near_col(x, y)
        if d < COLLAR + 3.0 and (x - COLS[j][0]) + (y - COLS[j][1]) > 6:
            whole = mul(whole, 0.66)
        if r > WALK - 3.0:
            whole = mul(whole, 0.6 if y < 0 else 0.8)
    return whole, burnt, 0, int(max(1, min(254, th * 255))), seam


def row(Y):
    return [floor_px(X, Y) for X in range(SIZE)]


# ------------------------------------------------------------------------------------------------ peças do mapa

PIECES = ["TRAINER", "TRAINER_BROKEN", "STANDARD", "STANDARD_TORN", "BRAZIER", "BRAZIER_2", "BRAZIER_3", "STELE", "SHORING", "CRAG", "CRAG_B",
          "BOULDERS", "TRAINER_B", "TENT", "DUMMY", "CART", "SIGNPOST", "BLOCK", "COLUMN", "OBSIDIAN", "OBSIDIAN_B", "MELTED", "PLUME",
          "PERCH", "ASH_POLE", "PLAQUES", "RUBBLE", "OFFERINGS", "CLAWS", "SCORCH", "CRATER", "FALLEN_BANNER", "HEAD", "BEAMS", "VENT",
          "CHIPS", "FOSSIL_A", "FOSSIL_B", "DRUM", "WEIGHTS", "CAMPFIRE", "BEDROLL", "TOOLS", "PLUME_LOW", "CAPITAL", "WHEEL", "SLAG",
          "SCREE", "TALONS", "FORGE", "ANVIL", "JARS", "SKULL"]
# Na borda (ângulo em graus com 90 = sul, além de R, peça, espelho): fora de onde se anda.
ON_RIM = [(64, 20, "MELTED", False), (116, 20, "MELTED", True), (36, 22, "TRAINER_BROKEN", False), (144, 22, "MELTED", False),
          (12, 20, "ASH_POLE", False), (168, 20, "ASH_POLE", True), (78, 30, "BRAZIER", False), (102, 30, "BRAZIER", False), (68, 36, "COLUMN", False), (112, 36, "COLUMN", True),
          (-10, 22, "MELTED", True), (190, 22, "TRAINER_BROKEN", True), (50, 40, "BOULDERS", False), (130, 44, "BOULDERS", True),
          (24, 30, "PERCH", False), (156, 32, "PLUME", False), (90, 62, "STELE", False),
          (270, 84, "PERCH", False), (258, 78, "BEAMS", False), (283, 80, "BEAMS", True), (250, 92, "PLUME", False), (291, 94, "PLUME", True),
          (270, 70, "SLAG", False), (232, 70, "OBSIDIAN", False), (310, 72, "OBSIDIAN_B", True), (212, 52, "CRAG_B", False), (330, 54, "CRAG_B", True)]
# No terraço, sem volume (x, y em px de arte a partir do centro).
ON_FLOOR = [(-150, 60, "PLUME_LOW"), (236, -150, "PLUME_LOW"), (70, 300, "CHIPS"), (130, 80, "CHIPS"),
            (-60, -250, "SCREE"), (300, 130, "CLAWS"), (-250, 250, "SCREE"), (60, -330, "CHIPS"), (-340, 70, "CHIPS"), (190, 330, "SCREE"),
            (-56, 150, "OFFERINGS")]


def piece(name):
    atlas = Image.open("assets/maps/victory.png").convert("RGBA")
    i = PIECES.index(name)
    return atlas.crop((i % 4 * 96, i // 4 * 80, i % 4 * 96 + 96, i // 4 * 80 + 80))


def stamp(panels, art, fx, fy, flip, on_floor, top=0):
    """Carimba a peça com o pé (48, 58) em (fx, fy). No terraço, só onde é chão; consumida, ela fica chamuscada.
    `top`: primeira linha da peça que entra (o braseiro vem sem o fogo: quem acende é a vitória)."""
    if flip:
        art = art.transpose(Image.FLIP_LEFT_RIGHT)
    whole, burnt, meta = panels
    for v in range(top, 80):
        for u in range(96):
            r, g, b, a = art.getpixel((u, v))
            X, Y = int(fx) - 48 + u, int(fy) - 58 + v
            if a < 16 or not (0 <= X < SIZE and 0 <= Y < SIZE):
                continue
            m = meta.getpixel((X, Y))
            if on_floor and m[0] != 0:
                continue
            k = a / 255.0
            for img, dim in ((whole, 1.0), (burnt, 0.5 if on_floor else 0.78)):
                d0 = img.getpixel((X, Y))
                img.putpixel((X, Y), tuple(int(d0[i] + ((r, g, b)[i] * dim - d0[i]) * k) for i in range(3)) + (255,))
            if not on_floor:
                meta.putpixel((X, Y), (1, m[1], 0, 255))
            elif a > 200:
                meta.putpixel((X, Y), (m[0], m[1], 0, 255))


def paint_floor(preview):
    with Pool() as pool:
        rows = pool.map(row, range(SIZE), 8)
    whole = Image.new("RGBA", (SIZE, SIZE))
    burnt = Image.new("RGBA", (SIZE, SIZE))
    meta = Image.new("RGBA", (SIZE, SIZE))
    for Y in range(SIZE):
        for X in range(SIZE):
            w, bn, cls, th, seam = rows[Y][X]
            whole.putpixel((X, Y), (int(w[0]), int(w[1]), int(w[2]), 255))
            burnt.putpixel((X, Y), (int(bn[0]), int(bn[1]), int(bn[2]), 255))
            meta.putpixel((X, Y), (cls, th, seam, 255))
    for a, d, name, flip in ON_RIM:
        rad = math.radians(a)
        stamp((whole, burnt, meta), piece(name), C + (R + d) * math.cos(rad), C + (R + d) * math.sin(rad), flip, False, 21 if name == "BRAZIER" else 0)
    for x, y, name in ON_FLOOR:
        stamp((whole, burnt, meta), piece(name), C + x, C + y, h2(x, y, 130) < 0.5, True)
    sheet = Image.new("RGBA", (SIZE * 3, SIZE))
    sheet.paste(whole, (0, 0))
    sheet.paste(burnt, (SIZE, 0))
    sheet.paste(meta, (SIZE * 2, 0))
    sheet.save(os.path.join(OUT, "floor.png"))
    if preview:
        whole.convert("RGB").save(os.path.join(preview, "whole.png"))
        burnt.convert("RGB").save(os.path.join(preview, "burnt.png"))
        meta.convert("RGB").save(os.path.join(preview, "meta.png"))
    print("pyre arena: floor %dx%d" % (sheet.width, sheet.height))


def main():
    os.makedirs(OUT, exist_ok=True)
    preview = sys.argv[sys.argv.index("--preview") + 1] if "--preview" in sys.argv else ""
    only = sys.argv[sys.argv.index("--only") + 1].split(",") if "--only" in sys.argv else []
    if preview:
        os.makedirs(preview, exist_ok=True)
    if not only or "floor" in only:
        paint_floor(preview)
    if not only or "sprites" in only:
        import paint_pyre_sprites
        paint_pyre_sprites.paint_all(OUT, preview)


if __name__ == "__main__":
    main()
