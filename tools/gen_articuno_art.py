#!/usr/bin/env python3
"""Arte do Passo das Fitas, a arena do Articuno na fenda
(docs/plans/2026-12-04-articuno-fita-azul-da-nevasca.md).

Tudo gerado por código, com seed fixa (144): rodar de novo dá os mesmos arquivos. Precisa do Pillow.
Reaproveita o ruído e as cores de tools/gen_moltres_art.py. Nada é copiado do jogo web.

Uso:
    python3 tools/gen_articuno_art.py [--out assets/arena/articuno] [--only mirante,stake,...]

Saída (PNG):
- mirante.png   o mirante no alto da serra em projeção oblíqua (1 texel = 2 px de mundo, lado de
                1520 px): terra marrom, cascalho ocre, lajes escuras, a trilha (sul → some no meio →
                norte), o paredão a oeste (face de rocha em estratos, iluminada de leste), a encosta ao
                norte (cascalho e afloramentos), o precipício a leste (alfa 0: ali aparece o fundo) e o
                declive ao sul. Os números de geometria são os de scripts/articuno_pass.gd.
- mirante_mask.png  R = piso (onde a neve e o gelo pegam), G = laje, B = trilha, A = quanto a
                neve se acumula ali (borda, pé do paredão, sombra das pedras).
- drifts.png    montes de neve da borda e do pé do paredão (volume: topo claro, sombra azulada,
                sombra de contato); a arena os faz surgir com a tempestade.
- stake.png     estaca de madeira com o nó da fita vermelha, pedras no pé e sombra de contato.
- flag.png      a fita vermelha curta e desbotada (o shader a dobra e estica).
- peaks.png     os dois picos distantes (neve, rocha, névoa de altitude).
"""

import argparse
import math
import os
import random
import sys

from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gen_moltres_art as G  # noqa: E402  (ruído e utilitários de cor)

SEED = 144
TAU = math.pi * 2.0
clamp, lerp, mixc, shade, hexc, to8, smooth = G.clamp, G.lerp, G.mixc, G.shade, G.hexc, G.to8, G.smooth
hash2, vnoise, fbm = G.hash2, G.vnoise, G.fbm

# ------------------------------------------------------------------ geometria (px de mundo, local à arena)
# Mesmos números de scripts/articuno_pass.gd. A imagem está em coordenadas de tela (y − altura).
HALF = 760.0            # a imagem cobre [-HALF, HALF]
SW = int(HALF)          # texels (1 texel = 2 px)
SC = SW / 2.0
PLATEAU_R = 404.0       # borda do mirante
# O paredão: uma linha de rocha de sudoeste a norte-noroeste; a face olha para sudeste (para a arena e
# para a câmera), por isso aparece inteira em projeção oblíqua. Atrás dela, o maciço (topo de rocha).
WALL_P0 = (-480.0, 90.0)
WALL_P1 = (-110.0, -420.0)
WALL_H = 200.0          # altura no meio (px)
# Ao norte a encosta sobe até x ≈ NORTH_EAST; a nordeste e a leste fica o precipício (o fundo aparece).
NORTH_EAST = 60.0
# A trilha: pontos (x, y) do sul ao norte; perde a definição no meio do mirante.
TRAIL = [(18, 760), (16, 520), (8, 390), (-10, 300), (-40, 220), (-80, 160), (-118, 100), (-140, 30),
         (-138, -60), (-118, -150), (-92, -240), (-70, -330), (-60, -420), (-66, -560), (-90, -760)]
TRAIL_LOST = (-40.0, -200.0)  # trecho (y) onde a trilha some
LIGHT = (0.6, 0.8)  # para onde a luz do dia nublado está (sudeste, alta): a face do paredão fica acesa

EARTH = hexc('#6b4a33')
EARTH_DK = hexc('#4e3424')
EARTH_LT = hexc('#86603f')
OCHRE = hexc('#b88a4c')
OCHRE_LT = hexc('#d4ad6c')
TRAIL_C = hexc('#94714c')
SLAB = hexc('#4b4644')
SLAB_LT = hexc('#6e6763')
ROCK = hexc('#6d655f')
ROCK_DK = hexc('#3a3532')
ROCK_LT = hexc('#a49b90')
GRASS = hexc('#6f7146')

_WD = (WALL_P1[0] - WALL_P0[0], WALL_P1[1] - WALL_P0[1])
WALL_LEN = math.hypot(*_WD)
WALL_D = (_WD[0] / WALL_LEN, _WD[1] / WALL_LEN)      # ao longo do paredão (de sul para norte)
WALL_N = (-WALL_D[1], WALL_D[0])                      # normal da face
if WALL_N[0] < 0:
    WALL_N = (-WALL_N[0], -WALL_N[1])                 # aponta para dentro da arena (sudeste)
_BINS = 1024
_RIM = [PLATEAU_R + 18.0 * (fbm(math.cos(TAU * i / _BINS) * 2.4 + 3.0, math.sin(TAU * i / _BINS) * 2.4, 21) - 0.5) * 2.0 for i in range(_BINS)]
_WALL_OFF = [16.0 * (fbm(i * 0.035, 0.5, 22) - 0.5) * 2.0 + 3.0 * (vnoise(i * 0.08, 3.3, 26) - 0.5) for i in range(-400, 1400)]
_WALL_HT = [None] * 1800


def world(tx, ty):
    return ((tx - SC) * 2.0, (ty - SC) * 2.0)


def tex(x, y):
    return (x / 2.0 + SC, y / 2.0 + SC)


def ang(x, y):
    return math.degrees(math.atan2(y, x))


def rim_r(a_deg):
    return _RIM[int(((a_deg % 360.0) / 360.0) * _BINS) % _BINS]


def wall_along(x, y):
    return (x - WALL_P0[0]) * WALL_D[0] + (y - WALL_P0[1]) * WALL_D[1]


def wall_side(x, y):
    """Distância (px) da face do paredão: > 0 do lado da arena, < 0 dentro do maciço."""
    al = int(wall_along(x, y))
    off = _WALL_OFF[clamp(al + 400, 0, 1799)]
    return (x - WALL_P0[0]) * WALL_N[0] + (y - WALL_P0[1]) * WALL_N[1] - off


def wall_h(al):
    i = int(clamp(al + 400, 0, 1799))
    if _WALL_HT[i] is None:
        u = al / WALL_LEN
        h = WALL_H * (0.62 + 0.38 * math.sin(math.pi * clamp(u * 1.1, 0.0, 1.0)))
        h *= 1.0 - 0.55 * smooth((u - 0.9) / 0.35)  # ao norte desce para a encosta
        h += 24.0 * (fbm(al * 0.012, 3.0, 23) - 0.5)
        _WALL_HT[i] = h
    return _WALL_HT[i]


def massif(x, y):
    return wall_side(x, y) < 0.0


def massif_hit(x, y):
    """Altura (px) da coluna do maciço mais à frente que cobre o pixel de tela (x, y), ou −1."""
    if x > 120.0 or wall_side(x, y) > WALL_H * 0.6 + 40.0:
        return -1.0
    h = WALL_H + 30.0
    while h >= 0.0:
        gy = y + h
        if massif(x, gy) and h <= wall_h(wall_along(x, gy)):
            return h
        h -= 1.0
    return -1.0


def land(x, y):
    """Chão (altura 0) do mirante, da trilha que desce ao sul e da encosta norte."""
    r = math.hypot(x, y)
    if r < rim_r(ang(x, y)):
        return True
    if y > 200:
        w = 150.0 + 0.3 * (y - 200.0) + 40.0 * (vnoise(y * 0.012, 1.0, 27) - 0.5)
        if abs(x - 10.0) < w:
            return True
    if y < -250:
        edge = NORTH_EAST + 0.25 * (-250.0 - y) + 110.0 * (fbm(y * 0.006, 2.0, 28) - 0.5) + 30.0 * (vnoise(y * 0.04, 5.0, 29) - 0.5)
        if x < edge:
            return True
    return False


def seg_dist(px, py, ax, ay, bx, by):
    dx, dy = bx - ax, by - ay
    L = dx * dx + dy * dy
    t = 0.0 if L == 0 else clamp(((px - ax) * dx + (py - ay) * dy) / L, 0.0, 1.0)
    cx, cy = ax + dx * t, ay + dy * t
    return math.hypot(px - cx, py - cy)


def trail_dist(x, y):
    best = 1e9
    for i in range(len(TRAIL) - 1):
        ax, ay = TRAIL[i]
        bx, by = TRAIL[i + 1]
        if abs(y - (ay + by) * 0.5) > abs(ay - by) * 0.5 + 60:
            continue
        best = min(best, seg_dist(x, y, ax, ay, bx, by))
    return best


# ------------------------------------------------------------------ o mirante

def _slabs(rng):
    """Lajes de pedra escura, em grupos (o piso velho do mirante): mais no centro e no lado leste."""
    out = []
    centers = [(70, -40), (180, 60), (-30, -150), (230, -120), (40, 150)]
    for (gx, gy) in centers:
        for _ in range(rng.randint(3, 5)):
            for _try in range(40):
                x = gx + rng.uniform(-80, 80)
                y = gy + rng.uniform(-55, 55)
                if math.hypot(x, y) > PLATEAU_R - 60 or wall_side(x, y) < 60:
                    continue
                if trail_dist(x, y) < 34:
                    continue
                size = rng.uniform(28.0, 48.0)
                if any(math.hypot(x - o[0], (y - o[1]) / 0.62) < o[2] + size + 6 for o in out):
                    continue
                break
            else:
                continue
            n = rng.randint(5, 7)
            rot = rng.uniform(0, TAU)
            pts = []
            for k in range(n):
                t = rot + TAU * k / n + rng.uniform(-0.22, 0.22)
                rr = size * rng.uniform(0.78, 1.05)
                pts.append((x + math.cos(t) * rr, y + math.sin(t) * rr * 0.62))
            out.append((x, y, size, pts))
    return out


def _rocks(rng):
    """Pedras soltas maiores na borda: polígono irregular com topo aceso e sombra de contato."""
    out = []
    for _ in range(16):
        for _try in range(60):
            a = rng.uniform(-180.0, 180.0)
            r = rim_r(a) - rng.uniform(14.0, 44.0)
            x, y = math.cos(math.radians(a)) * r, math.sin(math.radians(a)) * r
            if wall_side(x, y) < 40 or trail_dist(x, y) < 40:
                continue
            if any(math.hypot(x - o[0], y - o[1]) < o[2] + 30 for o in out):
                continue
            break
        out.append((x, y, rng.uniform(8.0, 15.0), rng.random()))
    return out


def mirante(out_dir, rng):
    slabs = _slabs(rng)
    slab_img = Image.new('L', (SW, SW), 0)
    ds = ImageDraw.Draw(slab_img)
    for k, (_x, _y, _s, poly) in enumerate(slabs):
        ds.polygon([tex(px, py) for (px, py) in poly], fill=1 + k)
    slab_px = slab_img.load()
    slab_info = {1 + k: s for k, s in enumerate(slabs)}

    img = Image.new('RGBA', (SW, SW), (0, 0, 0, 0))
    mask = Image.new('RGBA', (SW, SW), (0, 0, 0, 0))
    out = img.load()
    mk = mask.load()
    def px(x, y, tx, ty):
        """Cor, alfa e máscara de um ponto (x, y) de tela; None no vazio."""
        grit = hash2(tx, ty, 33)
        c = None
        alpha = 255
        floor = slab_k = trail_k = acc = 0.0
        # 1. o maciço do paredão: a coluna mais à frente que cobre este pixel
        hit = massif_hit(x, y)
        if hit >= 0.0:
            gy = y + hit
            al = wall_along(x, gy)
            H = wall_h(al)
            n2 = vnoise(x * 0.06, gy * 0.06, 44)
            if hit >= H - 3.0:
                # topo do maciço: rocha mais clara, cascalho; a aresta da frente acesa
                big = fbm(x * 0.008, gy * 0.008, 49)
                c = mixc(ROCK_DK, ROCK_LT, 0.2 + 0.6 * smooth(big * 1.3 - 0.15) + 0.15 * n2)
                ridge = abs(vnoise(x * 0.025, gy * 0.025, 54) - 0.5)
                if ridge < 0.025:
                    c = shade(c, 0.8)
                if hash2(tx // 2, ty // 2, 55) > 0.97:
                    c = mixc(c, hexc('#8d9468'), 0.5)
                c = shade(c, 0.8 + 0.18 * grit - 0.15 * smooth(-wall_side(x, gy) / 500.0))
                if wall_side(x, gy) > -8.0:
                    c = mixc(c, hexc('#cfc6b8'), 0.5)
                acc = 0.9
            else:
                # face: estratos que ondulam, sulcos verticais, fendas, liquens; luz que varia
                # com a orientação local da face; o pé mais escuro (oclusão)
                i0 = int(clamp(al + 400, 1, 1798))
                slope_k = (_WALL_OFF[i0 + 1] - _WALL_OFF[i0 - 1]) * 0.5
                # contrafortes: a normal gira ao longo da face (colunas de rocha com volume)
                ribn = (fbm(al * 0.03, 0.3, 56) - 0.5) * 2.4 + (vnoise(al * 0.11, 1.7, 57) - 0.5) * 0.8
                nx = WALL_N[0] - WALL_D[0] * (slope_k * 1.6 + ribn)
                ny = WALL_N[1] - WALL_D[1] * (slope_k * 1.6 + ribn)
                nl = math.hypot(nx, ny)
                lit = clamp(0.4 + 0.6 * (nx * LIGHT[0] + ny * LIGHT[1]) / nl, 0.05, 1.0)
                e = hit / max(H, 1.0)
                strata = math.sin(hit * 0.22 + fbm(al * 0.015, hit * 0.01, 41) * 7.0)
                rib = vnoise(al * 0.09, hit * 0.006, 45)
                c = mixc(ROCK_DK, ROCK, 0.4 + 0.25 * strata + 0.35 * rib)
                c = mixc(c, ROCK_LT, 0.55 * smooth(lit - 0.3) * (0.55 + 0.45 * rib))
                crack = abs(vnoise(al * 0.05, hit * 0.015, 42) - 0.5)
                if crack < 0.025:
                    c = shade(c, 0.5)
                if hash2(int(al) // 3, int(hit) // 3, 43) > 0.94:
                    c = mixc(c, hexc('#8d9468'), 0.4)
                ledge = strata > 0.88 and e < 0.95
                if ledge:
                    c = mixc(c, ROCK_LT, 0.35)  # saliência dos estratos (a neve pega nelas)
                elif strata < -0.9:
                    c = shade(c, 0.7)  # o recuo logo abaixo da saliência
                c = shade(c, (0.38 + 0.8 * lit) * (0.55 + 0.45 * smooth(e * 2.5)))
                if e > 0.97:
                    c = mixc(c, hexc('#d8d0c4'), 0.55)
                acc = 0.75 if ledge else 0.08 * (1.0 - e)
        elif land(x, y):
            r = math.hypot(x, y)
            a = ang(x, y)
            n1 = fbm(x * 0.012, y * 0.012, 31)
            n2 = vnoise(x * 0.09, y * 0.09, 32)
            c = mixc(EARTH_DK, EARTH, smooth(n1 * 1.4 - 0.1))
            c = mixc(c, EARTH_LT, 0.3 * smooth((n2 - 0.55) * 3.0))
            # cascalho ocre em manchas (não em toda parte): grão claro com sombra embaixo
            patch = vnoise(x * 0.02, y * 0.02, 46)
            g = hash2(tx // 2, ty // 2, 34)
            if g > 0.985 - 0.09 * smooth((patch - 0.5) * 4.0):
                c = mixc(c, OCHRE_LT if g > 0.993 else OCHRE, 0.55)
            elif hash2(tx // 2, (ty - 1) // 2, 34) > 0.985 - 0.09 * smooth((patch - 0.5) * 4.0):
                c = shade(c, 0.8)
            c = shade(c, 0.94 + 0.1 * grit)
            td = trail_dist(x, y)
            lost = smooth((y - TRAIL_LOST[1]) / 50.0) * smooth((TRAIL_LOST[0] - y) / 50.0)
            tw = 20.0 + 6.0 * n2
            tk = (1.0 - smooth((td - tw) / 10.0)) * (1.0 - 0.9 * lost)
            if tk > 0.0:
                # trilha batida: terra mais clara e lisa, sulcos dos passos
                tc = mixc(TRAIL_C, OCHRE, 0.2 * n2)
                tc = shade(tc, 0.93 + 0.07 * math.sin(y * 0.33 + n2 * 3.0))
                c = mixc(c, tc, tk * 0.8)
                trail_k = tk
            sv = slab_px[tx, ty]
            if sv:
                sx, sy, ss, _p = slab_info[sv]
                d = math.hypot(x - sx, (y - sy) / 0.62) / ss
                edge_l = slab_px[min(tx + 1, SW - 1), max(ty - 1, 0)] != sv
                edge_d = slab_px[max(tx - 1, 0), min(ty + 1, SW - 1)] != sv
                c = mixc(SLAB, SLAB_LT, 0.3 * n2 + 0.25 * (1.0 - d))
                if edge_l:
                    c = mixc(c, ROCK_LT, 0.55)
                if edge_d:
                    c = shade(c, 0.55)
                crack = abs(vnoise(x * 0.06 + sv, y * 0.06, 37) - 0.5)
                if crack < 0.02:
                    c = shade(c, 0.62)
                slab_k = 1.0
                trail_k *= 0.3
            elif slab_px[max(tx - 1, 0), max(ty - 1, 0)] or slab_px[max(tx - 2, 0), max(ty - 2, 0)]:
                c = shade(c, 0.74)  # sombra de contato das lajes (a luz vem de sudeste)
            floor = 1.0 if r < rim_r(a) + 4.0 else 0.55
            # borda do vazio: lábio de rocha escura
            near_void = 0.0
            for (ox, oy) in ((16, 0), (-16, 0), (0, 16), (0, -16), (11, 11), (-11, 11)):
                if not land(x + ox, y + oy):
                    near_void = 1.0
                    break
            if near_void > 0.0:
                c = mixc(c, mixc(ROCK_DK, ROCK, 0.3 + 0.5 * n2), 0.75)
                c = shade(c, 0.85 + 0.25 * grit)
                acc = 0.8
            # pé do paredão: oclusão e onde a neve acumula
            ws = wall_side(x, y)
            if ws < 90.0:
                k = 1.0 - smooth(ws / 90.0)
                c = shade(c, 1.0 - 0.38 * k)
                acc = max(acc, k)
            acc = max(acc, 0.6 * smooth((r - (PLATEAU_R - 70.0)) / 60.0))
            if y > 380 or y < -400:
                # declive sul e encosta norte: terra mais escura, capim seco, afloramentos
                far = smooth((abs(y) - 380.0) / 300.0)
                c = shade(c, 1.0 - 0.18 * far)
                if vnoise(x * 0.05, y * 0.05, 35) > 0.62 and hash2(tx, ty, 36) > 0.6:
                    c = mixc(c, GRASS, 0.6)
                if y < -400 and vnoise(x * 0.018, y * 0.03, 38) > 0.64:
                    c = mixc(c, ROCK if hash2(tx, ty - 2, 39) > 0.5 else ROCK_LT, 0.65)
                    if vnoise(x * 0.018, (y + 6) * 0.03, 38) <= 0.64:
                        c = shade(c, 0.6)
                acc = max(acc, 0.4 * far)
        else:
            # vazio: abaixo de uma borda que olha para o sul, a face do penhasco que some na névoa
            if y > -300:
                d = 2.0
                while d <= 220.0:
                    if land(x, y - d):
                        break
                    d += 3.0
                if d <= 220.0:
                    strata = math.sin(y * 0.25 + fbm(x * 0.02, y * 0.01, 41) * 6.0)
                    c = mixc(ROCK_DK, ROCK, 0.45 + 0.3 * strata + 0.2 * vnoise(x * 0.08, y * 0.02, 47))
                    c = shade(c, 0.95 - 0.3 * (d / 220.0))
                    # some na névoa do vale (cor da névoa, opaca: o mapa de baixo não aparece)
                    c = mixc(c, hexc('#b4bfcc'), smooth(d / 170.0))
                    # só sob as bordas que olham para o sul, com transição macia (sem laterais retas)
                    sa = ang(x, y - d)
                    face = smooth((sa - 15.0) / 35.0) * smooth((165.0 - sa) / 35.0)
                    alpha = int(255 * clamp((220.0 - d) / 160.0, 0.0, 1.0) * face)
                    acc = 0.1
        if c is None or alpha <= 0:
            return None
        return (c, alpha, (int(floor * 255), int(slab_k * 255), int(clamp(trail_k, 0, 1) * 255), int(clamp(acc, 0, 1) * 255)))
    # supersample 2×2 onde há bordas (paredão, penhasco, encosta, borda do vazio): sem degraus de pixel
    for ty in range(SW):
        for tx in range(SW):
            x, y = world(tx + 0.5, ty + 0.5)
            r = math.hypot(x, y)
            deep = r < PLATEAU_R - 40.0 and wall_side(x, y) > WALL_H * 0.6 + 60.0
            center = px(x, y, tx, ty)
            if deep:
                if center is not None:
                    out[tx, ty] = to8(center[0], center[1])
                    mk[tx, ty] = center[2]
                continue
            acc_c = [0.0, 0.0, 0.0]
            acc_a = 0.0
            for (ox, oy) in ((-0.5, -0.5), (0.5, -0.5), (-0.5, 0.5), (0.5, 0.5)):
                s = px(x + ox, y + oy, tx, ty)
                if s is None:
                    continue
                a = s[1] / 255.0
                acc_a += a
                for k in range(3):
                    acc_c[k] += s[0][k] * a
            if acc_a <= 0.0:
                continue
            c = (acc_c[0] / acc_a, acc_c[1] / acc_a, acc_c[2] / acc_a)
            out[tx, ty] = to8(c, int(255 * acc_a / 4.0))
            mk[tx, ty] = center[2] if center is not None else (0, 0, 0, 0)
    # pedras soltas na borda: corpo escuro, topo aceso do lado da luz, sombra de contato a noroeste
    d = ImageDraw.Draw(img)
    for (x, y, s, k) in _rocks(rng):
        pts = []
        for j in range(8):
            t = TAU * j / 8 + k
            rr = s * (0.8 + 0.3 * hash2(j, int(x), 48))
            pts.append((x + math.cos(t) * rr, y + math.sin(t) * rr * 0.7))
        d.polygon([tex(px - 4, py - 3) for (px, py) in pts], fill=(24, 16, 12, 120))
        d.polygon([tex(px, py) for (px, py) in pts], fill=to8(ROCK_DK))
        top = [(x + (px - x) * 0.8 + 1.5, y + (py - y) * 0.7 - s * 0.35) for (px, py) in pts]
        d.polygon([tex(px, py) for (px, py) in top], fill=to8(mixc(ROCK, ROCK_LT, 0.3 + 0.4 * k)))
        hi = [(x + (px - x) * 0.45 + 3, y + (py - y) * 0.4 - s * 0.45) for (px, py) in pts]
        d.polygon([tex(px, py) for (px, py) in hi], fill=to8(mixc(ROCK_LT, hexc('#d6cec2'), 0.4)))
    img.save(os.path.join(out_dir, 'mirante.png'))
    mask.save(os.path.join(out_dir, 'mirante_mask.png'))


# ------------------------------------------------------------------ montes de neve

def drifts(out_dir, rng):
    """Montes de neve: ao longo da borda e, mais grossos, no pé do paredão. Volume por sombreamento
    (topo branco, lado sul azulado) e sombra de contato."""
    img = Image.new('RGBA', (SW, SW), (0, 0, 0, 0))
    out = img.load()
    hmap = [[0.0] * SW for _ in range(SW)]
    for ty in range(SW):
        for tx in range(SW):
            x, y = world(tx + 0.5, ty + 0.5)
            if not land(x, y) or massif(x, y) or massif_hit(x, y) >= 0.0:
                continue
            r = math.hypot(x, y)
            a = ang(x, y)
            h = 0.0
            ws = wall_side(x, y)
            if ws < 110.0:
                h = max(h, 30.0 * (1.0 - smooth(ws / 80.0)) * smooth((fbm(x * 0.03, y * 0.03, 50) - 0.25) * 1.8))
            rim = rim_r(a)
            if abs(y) < 420 and r < rim + 4:
                band = 1.0 - smooth(abs(r - (rim - 22.0)) / 24.0)
                h = max(h, 16.0 * band * smooth((fbm(x * 0.03, y * 0.03, 51) - 0.35) * 2.6))
            hmap[ty][tx] = h
    for ty in range(2, SW - 1):
        for tx in range(1, SW - 1):
            h = hmap[ty][tx]
            if h < 0.6:
                if hmap[ty - 2][tx] > 2.0:
                    out[tx, ty] = (40, 52, 80, 70)  # contato logo abaixo do monte
                continue
            gx = hmap[ty][tx + 1] - hmap[ty][tx - 1]
            gy = hmap[ty + 1][tx] - hmap[ty - 1][tx]
            lit = clamp(0.78 + gx * 0.2 - gy * 0.35, 0.0, 1.0)
            base = mixc(hexc('#8ea4c8'), hexc('#f4f8ff'), lit)
            if hash2(tx, ty, 53) > 0.985:
                base = (255, 255, 255)
            out[tx, ty] = to8(base, int(255 * smooth(h / 3.0)))
    img = img.filter(ImageFilter.SMOOTH)
    img.save(os.path.join(out_dir, 'drifts.png'))


# ------------------------------------------------------------------ estaca com o nó

def stake(out_dir, rng):
    """Estaca de madeira (20 × 40 texels; âncora no pé, (10, 36)): veio da madeira, topo cortado em
    bisel, o nó da fita vermelha amarrado perto do topo (o laço do lado do vento), três pedras no pé
    segurando a estaca e a sombra de contato."""
    W, H = 20, 40
    img = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # sombra de contato (para oeste, o lado oposto à luz)
    d.ellipse([1, 33, 15, 39], fill=(18, 12, 8, 120))
    px = img.load()
    wood = hexc('#7a5a3a')
    wood_dk = hexc('#4a3220')
    wood_lt = hexc('#a8845a')
    for y in range(6, 37):
        for x in range(8, 13):
            u = (x - 8) / 4.0
            c = mixc(wood_dk, wood_lt, smooth(1.0 - abs(u - 0.7) * 1.6))
            grain = math.sin(y * 0.9 + x * 2.3 + hash2(x, 0, 61) * 6.0)
            c = shade(c, 0.9 + 0.1 * grain)
            if hash2(x, y, 62) > 0.92:
                c = shade(c, 0.7)
            px[x, y] = to8(c)
    # bisel do topo
    for x in range(8, 13):
        top = 6 - (x - 8) // 2
        for y in range(top, 7):
            px[x, y] = to8(wood_lt if x > 9 else wood)
    px[8, 6] = to8(wood_dk)
    # o nó: faixa de pano vermelho desbotado enrolada (y 10..13), com o laço saindo à esquerda
    red = hexc('#a8483e')
    red_dk = hexc('#6e2a26')
    red_lt = hexc('#c8786a')
    for y in range(10, 14):
        for x in range(7, 14):
            u = (x - 7) / 6.0
            c = mixc(red_dk, red_lt, smooth(1.0 - abs(u - 0.65) * 1.7))
            if y == 13 or (y + x) % 4 == 0:
                c = shade(c, 0.8)
            px[x, y] = to8(c)
    for (x, y, c) in [(6, 11, red), (5, 11, red_dk), (5, 12, red), (6, 12, red_dk), (4, 12, red_dk), (6, 10, red_lt)]:
        px[x, y] = to8(c)
    # pedras no pé
    for (cx, cy, r, k) in [(7, 35, 2.6, 0.4), (13.5, 35.5, 2.2, 0.7), (10.5, 37, 2.4, 0.55)]:
        for y in range(H):
            for x in range(W):
                dd = math.hypot((x + 0.5 - cx) / r, (y + 0.5 - cy) / (r * 0.75))
                if dd < 1.0:
                    lit = clamp(0.6 + 0.5 * ((x + 0.5 - cx) / r * LIGHT[0] + (y + 0.5 - cy) / r * LIGHT[1]) * -1.0 + 0.2 * k, 0.0, 1.0)
                    px[x, y] = to8(mixc(ROCK_DK, ROCK_LT, lit * (1.0 - 0.4 * dd)))
    img.save(os.path.join(out_dir, 'stake.png'))


def flag(out_dir, rng):
    """A fita vermelha (24 × 6 texels): desbotada, com dobras, a ponta desfiada."""
    W, H = 24, 6
    img = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    px = img.load()
    red = hexc('#b2564a')
    red_dk = hexc('#73302b')
    for x in range(W):
        u = x / (W - 1)
        fray = u > 0.82
        for y in range(H):
            v = (y + 0.5) / H
            if fray and hash2(x, y, 71) < (u - 0.82) * 4.0:
                continue
            c = mixc(red_dk, red, smooth(1.0 - abs(v - 0.4) * 1.8))
            c = shade(c, 0.85 + 0.15 * math.sin(x * 1.3))
            c = mixc(c, hexc('#c9a49a'), 0.25 * u)  # desbota para a ponta
            px[x, y] = to8(c)
    img.save(os.path.join(out_dir, 'flag.png'))


# ------------------------------------------------------------------ os dois picos

def peaks(out_dir, rng):
    """Dois picos distantes (360 × 200 texels): um agudo à esquerda, um largo de cume duplo à
    direita; neve nas faces de cima, rocha nas arestas, névoa de altitude na base. Azulados (longe)."""
    W, H = 360, 200
    img = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    px = img.load()

    def ridge_a(x):
        return 18.0 + abs(x - 112.0) * 1.15 + 6.0 * (fbm(x * 0.05, 1.0, 81) - 0.5) * 2.0

    def ridge_b(x):
        p1 = 52.0 + abs(x - 248.0) * 0.82
        p2 = 64.0 + abs(x - 296.0) * 0.95
        return min(p1, p2) + 5.0 * (fbm(x * 0.06, 2.0, 82) - 0.5) * 2.0

    for x in range(W):
        ya = ridge_a(x)
        yb = ridge_b(x)
        for y in range(H):
            far = None
            if y >= yb:
                far = ('b', yb, 296.0 if x > 272 else 248.0)
            if y >= ya:
                far = ('a', ya, 112.0)
            if far is None:
                continue
            kind, top, cx = far
            depth = (y - top) / 160.0
            # lado iluminado (leste do cume) e lado na sombra
            side = 1.0 if x > cx else -1.0
            lit = 0.75 if side > 0 else 0.35
            n = fbm(x * 0.06, y * 0.04, 83 if kind == 'a' else 84)
            gully = abs(vnoise(x * 0.09 + y * 0.03 * side, y * 0.02, 85) - 0.5)
            snow = smooth((0.55 - depth * 1.4 + (n - 0.5) * 0.6 - (0.15 if gully < 0.06 else 0.0)) * 4.0)
            rock = mixc(hexc('#4a5468'), hexc('#7c8698'), lit * (0.6 + 0.4 * n))
            ice = mixc(hexc('#b8c6dc'), hexc('#f2f6ff'), lit)
            c = mixc(rock, ice, snow)
            if kind == 'b':
                c = mixc(c, hexc('#a8b6cc'), 0.25)  # o de trás é mais longe: mais névoa
            haze = smooth((depth - 0.35) / 0.6)
            c = mixc(c, hexc('#c8d4e4'), haze * 0.85)
            a = 255 * (1.0 - smooth((depth - 0.7) / 0.35))
            px[x, y] = to8(c, int(a))
    img.save(os.path.join(out_dir, 'peaks.png'))


PARTS = ['mirante', 'drifts', 'stake', 'flag', 'peaks']


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--out', default=os.path.join(os.path.dirname(__file__), '..', 'assets', 'arena', 'articuno'))
    ap.add_argument('--only', default='')
    args = ap.parse_args()
    os.makedirs(args.out, exist_ok=True)
    only = set(x for x in args.only.split(',') if x)
    for k, name in enumerate(PARTS):
        if only and name not in only:
            continue
        rng = random.Random(SEED * 100 + k)
        globals()[name](args.out, rng)
        print(name, 'ok')


if __name__ == '__main__':
    main()
