#!/usr/bin/env python3
"""Folhas soltas da arena do Moltres (S4f): chamadas por tools/paint_pyre_arena.py, que explica cada arquivo.
Tudo em px de arte, pintado ponto a ponto com sorteio reproduzível."""
import math
import os

from PIL import Image

INK = (14, 10, 12)
SLATE = [(25, 20, 22), (43, 35, 36), (64, 53, 52), (89, 74, 69), (123, 106, 95)]
VIA = [(70, 61, 54), (105, 93, 80), (139, 126, 106), (179, 165, 136)]
GOLD = [(74, 55, 31), (143, 108, 51), (219, 181, 97)]
HOT = [(74, 22, 16), (158, 48, 21), (237, 115, 36), (255, 204, 102)]
WHITE = (255, 244, 206)
CRUST = [(22, 15, 18), (40, 27, 28), (62, 42, 38), (92, 62, 50)]
ASH = [(92, 88, 94), (132, 128, 134), (176, 172, 176), (214, 211, 212)]
PLUME = [(88, 30, 22), (150, 58, 28), (214, 110, 44), (246, 176, 84)]
_B = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]

FLAME = 16
FLAME_H = 24
COL_W, COL_H = 56, 128
COL_TALL = 62.0  # altura do corpo no desenho (a área sólida e a sombra da regra são as dos dados)
COL_FOOT = 8  # linhas abaixo do pé da área sólida
SOCK = 80
EMB = 64
BIT = 32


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


def mul(a, k):
    return (int(a[0] * k), int(a[1] * k), int(a[2] * k))


class Cv:
    """Tela de um quadro: pontos (r, g, b) ou None."""

    def __init__(self, w, h):
        self.w, self.h = w, h
        self.p = [[None] * w for _ in range(h)]

    def put(self, x, y, c):
        x, y = int(x), int(y)
        if 0 <= x < self.w and 0 <= y < self.h:
            self.p[y][x] = c

    def get(self, x, y):
        x, y = int(x), int(y)
        return self.p[y][x] if 0 <= x < self.w and 0 <= y < self.h else None

    def outline(self, col=INK, only_below=False):
        add = []
        for y in range(self.h):
            for x in range(self.w):
                if self.p[y][x] is None:
                    near = [self.get(x - 1, y), self.get(x + 1, y), self.get(x, y - 1)] + ([] if only_below else [self.get(x, y + 1)])
                    if any(n is not None for n in near):
                        add.append((x, y))
        for x, y in add:
            self.p[y][x] = col

    def paste(self, img, ox, oy, alpha=255):
        for y in range(self.h):
            for x in range(self.w):
                c = self.p[y][x]
                if c is not None:
                    a = c[3] if len(c) > 3 else alpha
                    img.putpixel((ox + x, oy + y), (int(c[0]), int(c[1]), int(c[2]), a))


# ------------------------------------------------------------------------------------------------ línguas de fogo

def flame(height, f, seed):
    """Uma chama: pé escuro e estreito na brasa, barriga laranja, ponta clara que balança; solta um pedaço no alto."""
    cv = Cv(FLAME, FLAME_H)
    base = FLAME_H - 1
    wide = 2.5 + height * 0.16
    for y in range(FLAME_H):
        t = (base - y) / float(height)
        if t < 0 or t > 1.0:
            continue
        sway = math.sin(t * 2.6 + f * math.pi * 0.5 + seed) * t * (0.9 + height * 0.09)
        # gota: pé estreito, barriga cheia a um quarto da altura e ponta que afina em curva
        if t < 0.26:
            belly = 0.55 + 0.45 * (t / 0.26)
        else:
            u = (t - 0.26) / 0.74
            belly = max(0.0, 1.0 - u ** 1.7) ** 0.8
        lick = 1.0 if (f + int(t * 6)) % 4 != 3 or t < 0.55 else 0.7
        w = max(0.7, wide * belly * (0.88 + 0.12 * math.cos(t * 6.0 + f * 1.7 + seed)) * lick)
        sway = math.sin(t * 2.2 + f * math.pi * 0.5 + seed) * t * t * (1.6 + height * 0.11)
        for x in range(FLAME):
            d = abs(x + 0.5 - (8.0 + sway))
            if d < w:
                c = HOT[1]
                if t > 0.16 and d < w - 0.9:
                    c = HOT[2]
                if t > 0.34 and d < w * 0.55:
                    c = HOT[3]
                if 0.5 < t < 0.82 and d < w * 0.28 and height >= 12:
                    c = WHITE
                if t < 0.1:
                    c = HOT[0] if d > w * 0.5 else HOT[1]
                if t > 0.9:
                    c = HOT[3] if height >= 12 else HOT[2]
                cv.put(x, y, c)
    # pedaço solto e faísca acima da ponta
    if height >= 12:
        ty = base - height - 2 - (f % 2)
        tx = 8.0 + math.sin(2.6 + f * math.pi * 0.5 + seed) * (0.9 + height * 0.09)
        if f in (1, 2) and ty >= 0:
            cv.put(tx, ty, HOT[3])
            cv.put(tx, ty + 1, HOT[2])
        if f == 3 and ty - 1 >= 0:
            cv.put(tx + 1, ty - 1, HOT[2])
    return cv


FIELD_W, FIELD_H, FIELD_FRAMES = 192, 144, 8


def flames():
    """Campo de chamas que se repete (FIELD_W x FIELD_H), em FIELD_FRAMES quadros lado a lado: as chamas nascem em
    moitas, com vazios, cada uma no seu quadro e no seu passo (metade troca a cada quadro, metade a cada dois), e a de
    baixo fica na frente. Embaixo de cada quadro vai o dado de cada ponto: R = 32 * altura (0 a 2) + linhas até o pé da
    chama, G = 8 + colunas até o meio do pé. O piso usa isso para só mostrar chama com o pé em célula acesa e para
    escolher as baixas perto da beira (shaders/pyre_arena_floor.gdshader)."""
    img = Image.new("RGBA", (FIELD_W * FIELD_FRAMES, FIELD_H * 2), (0, 0, 0, 0))
    heights = (8, 14, 21)
    art = [[flame(heights[v], f, v * 1.3) for f in range(4)] for v in range(3)]
    for rw in range(FIELD_H // 12):
        off = (rw & 1) * 4
        for ix in range(FIELD_W // 8):
            h = h2(ix, rw, 1982)
            clump = (h2(ix // 3, rw // 2, 1983) + h2((ix // 3 + 1) % (FIELD_W // 24), rw // 2, 1983) * 0.5) / 1.5
            if h > 0.10 + clump * 0.86:
                continue
            variant = 2 if clump > 0.5 and h < 0.42 else (1 if clump > 0.28 or h < 0.1 else 0)
            ax, ay = ix * 8 + off, rw * 12 + 11
            phase, slow = int(h * 53.0), h > 0.4
            for fr in range(FIELD_FRAMES):
                cv = art[variant][((fr // 2 if slow else fr) + phase) & 3]
                for v in range(FLAME_H):
                    for u in range(FLAME):
                        c = cv.get(u, v)
                        if c is None:
                            continue
                        X, Y = (ax - 8 + u) % FIELD_W, (ay - FLAME_H + 1 + v) % FIELD_H
                        img.putpixel((fr * FIELD_W + X, Y), (c[0], c[1], c[2], 255))
                        img.putpixel((fr * FIELD_W + X, FIELD_H + Y), (variant * 32 + (FLAME_H - 1 - v), 8 + (8 - u), 0, 255))
    return img


# ------------------------------------------------------------------------------------------------ coluna de lava

def column(f, cool):
    """Coluna de lava: toco alto de basalto fresco que sai do encaixe. Coroa de lava viva que transborda, com labaredas;
    três fios grossos que descem em passos e empoçam em manchas no pé; gomos de crosta com a luz à esquerda.
    O pé da área sólida fica em COL_H - COL_FOOT; a boca tem 32 px de fundo e o corpo, COL_TALL."""
    cv = Cv(COL_W, COL_H)
    cx = COL_W / 2.0
    foot = COL_H - COL_FOOT
    by = foot - 16.0  # meio da boca
    ty = by - COL_TALL  # meio da coroa
    rb, rt = 16.5, 13.5
    streams = ((-8.0, 1.7, 1.0), (1.5, 2.4, 0.70), (9.0, 1.3, 0.42))
    for y in range(COL_H):
        for x in range(COL_W):
            px, py = x + 0.5, y + 0.5
            t = min(1.0, max(0.0, (py - ty) / COL_TALL))
            seg = (py - ty) / 13.0
            bulge = 1.5 * abs(math.sin(seg * math.pi)) + noise(py / 5.0, 0.0, 601) * 1.8 - 0.9
            rr = rt + (rb - rt) * t ** 1.6 + bulge
            lump = noise(px / 4.0, 3.0, 613) * 2.6
            in_top = ((px - cx) / rt) ** 2 + ((py - ty) / (rt * 0.56)) ** 2 < 1.0
            in_base = ((px - cx) / (rb - 1.0 + lump * 0.4)) ** 2 + ((py - by) / (rb * 0.56 + lump * 0.5)) ** 2 < 1.0
            in_body = ty <= py <= by and abs(px - cx) < rr
            if not (in_top or in_base or in_body):
                continue
            if in_top:
                # coroa: lava viva no meio, placas de crosta soltas na borda
                rim = ((px - cx) / rt) ** 2 + ((py - ty) / (rt * 0.56)) ** 2
                gx, gy = (px - cx) / 4.6 + noise(px / 4.0, py / 4.0, 602) * 0.8, (py - ty) / 3.0 + noise(px / 4.0 + 9, py / 4.0, 603) * 0.8
                fx, fy = gx - math.floor(gx), gy - math.floor(gy)
                crack = min(fx, fy, 1 - fx, 1 - fy)
                plate = h2(math.floor(gx), math.floor(gy), 604)
                if cool:
                    c = CRUST[2] if plate > 0.5 else CRUST[1]
                    if crack < 0.1:
                        c = HOT[0]
                    if rim > 0.78:
                        c = CRUST[3] if px < cx else CRUST[0]
                else:
                    c = HOT[3] if rim < 0.5 else HOT[2]
                    if rim < 0.22 + 0.06 * (f % 2):
                        c = WHITE
                    if plate > 0.62 - 0.3 * rim and crack > 0.14 and rim > 0.2:
                        c = CRUST[2] if px < cx else CRUST[1]
                    if rim > 0.86:
                        c = HOT[2] if h2(x >> 1, y, 605 + f) < 0.5 else CRUST[2]
                cv.put(x, y, c)
                continue
            # corpo: gomos de crosta, luz à esquerda, sombra à direita e sob cada gomo
            side = (px - cx) / rr
            tone = 1.9 - side * 1.5 + (noise(px / 5.0, py / 8.0, 606) - 0.5) * 1.3
            c = CRUST[max(0, min(3, int(tone)))]
            if seg - math.floor(seg) > 0.9 or (in_base and not in_body and py > by + 6):
                c = CRUST[0]
            for k, (sx, sw, reach) in enumerate(streams):
                lx = cx + sx + round(math.sin(py / 11.0 + k * 2.1) * 1.4)
                start = ty + 1
                run = ty + (by + 5 - ty) * reach
                thick = sw * (1.0 if py < run - 8 else 0.7)
                if start < py < run:
                    d = abs(px - lx)
                    if d < thick:
                        drop = int(py / 4.0 - f * 1.34 + k * 1.3) % 3
                        if cool:
                            c = HOT[0] if h2(k, int(py / 4), 610) < 0.6 else CRUST[0]
                        else:
                            c = (WHITE if d < thick * 0.4 and drop == 0 else HOT[3]) if d < thick * 0.6 else HOT[2]
                    elif d < thick + 0.8 and not cool:
                        c = HOT[1]
                elif not cool and run <= py < run + 3.5 and abs(px - lx) < sw + 2.2 - (py - run) * 0.5:
                    c = HOT[2] if (x + f) % 2 else HOT[3]  # a poça onde o fio acaba
            cv.put(x, y, c)
    cv.outline()
    if not cool:
        # labaredas na coroa: três línguas que trocam de altura a cada quadro, e respingos
        for k, ox in enumerate((-6, 0, 6)):
            tall = (5, 9, 6, 8, 4, 7, 9, 5, 7)[(k * 3 + f) % 9]
            for j in range(tall):
                w = max(0.6, 2.4 * (1.0 - j / float(tall)))
                sway = round(math.sin(j * 0.6 + f * 2.1 + k) * 1.1)
                for dx in range(-3, 4):
                    if abs(dx + 0.5 - 0.5) <= w:
                        col = HOT[2] if abs(dx) > w - 1.0 else (HOT[3] if j > 1 else WHITE)
                        cv.put(cx + ox + dx + sway, ty - rt * 0.4 - j, col)
        for k in range(5):
            a = h2(k, f, 611) * math.tau
            cv.put(cx + math.cos(a) * 13, ty - 12 - h2(k, f + 5, 612) * 8, HOT[2 + (k + f) % 2])
    return cv


def columns():
    img = Image.new("RGBA", (COL_W * 4, COL_H), (0, 0, 0, 0))
    for f in range(3):
        column(f, False).paste(img, f * COL_W, 0)
    column(0, True).paste(img, 3 * COL_W, 0)
    return img


# ------------------------------------------------------------------------------------------------ chão do encaixe

def squircle(u, v, half, rad):
    """Distância (negativa dentro) à borda de um quadrado de meia largura `half` com quinas de raio `rad`."""
    qx, qy = abs(u) - (half - rad), abs(v) - (half - rad)
    return math.hypot(max(qx, 0.0), max(qy, 0.0)) + min(max(qx, qy), 0.0) - rad


def socket(kind, f):
    """Chão do encaixe (meio do quadro = meio da boca). kind: 'warn' (f 0..2), 'hot', 'cold', 'plug' (f 0 quente, 1 fria)."""
    cv = Cv(SOCK, SOCK)
    c0 = SOCK / 2.0
    well = 17.0
    reach = 26.0  # até onde queima quem encosta: a área sólida (16) + 10 px de arte
    for y in range(SOCK):
        for x in range(SOCK):
            u, v = x + 0.5 - c0, y + 0.5 - c0
            r = math.hypot(u, v)
            b = bayer(x, y)
            ang = math.atan2(v, u)
            c = None
            a = 255
            sq = squircle(u, v, reach, 11.0)
            if kind == "warn":
                # o tampão racha de dentro para fora e a lava sobe pelas rachas
                if r < well - 1.5:
                    ray = abs(((ang * 5 / math.tau + h2(0, 0, 621) + math.sin(r * 0.5) * 0.08) % 1.0) - 0.5) * r * math.tau / 5
                    grow = (5.0, 11.0, 16.0)[f]
                    if ray < (0.7, 1.0, 1.5)[f] and r < grow:
                        c = HOT[3] if f == 2 and ray < 0.6 else HOT[2]
                    elif ray < (1.4, 1.9, 2.6)[f] and r < grow + 1:
                        c = HOT[1] if f > 0 else HOT[0]
                    elif f == 2 and h2(x >> 1, y >> 1, 622) < 0.25:
                        c = HOT[1]
                    if r < (2.0, 3.5, 5.5)[f]:
                        c = HOT[3] if f < 2 else WHITE
                elif r < well + 2.6 and f >= 1:
                    c = HOT[2] if (int((ang + math.pi) * 9) + f) % 2 == 0 else HOT[1]
                elif sq < 0.0 and r >= 25.0:
                    # aviso da área quente: beira pontilhada que fecha
                    if sq > -1.6 and (int((ang + math.pi) * 14) % 2 == 0 or f == 2):
                        c = HOT[2] if f < 2 else HOT[3]
                    elif f >= 1 and b < 0.16 * f:
                        c = HOT[1]
                        a = 200
            elif kind in ("hot", "cold"):
                hot = kind == "hot"
                if r < well + 2.6:
                    # o aro em pedaços: brasa aqui e ali, sem arco contínuo
                    c = (HOT[1] if hot and h2(int((ang + math.pi) * 2.2), 1, 631) < 0.4 else CRUST[1]) if r > well else INK
                    if r <= well - 1.5:
                        # a boca em volta do pé da coluna: crosta escura com rachas acesas
                        web = abs(((ang * 7 / math.tau) % 1.0) - 0.5) * r * math.tau / 7
                        c = (HOT[2] if web < 0.8 else CRUST[1]) if hot else CRUST[0]
                elif sq < 0.0:
                    # sombra de contato a sudeste e o chão quente em volta: rachas acesas até a beira da área que queima
                    if 4.0 < u + v and r < 31.0 and u > -6 and v > -8 and b < 0.75:
                        c = (10, 7, 9)
                        a = 150
                    if hot:
                        web = abs(((ang * 9 / math.tau + noise(r / 5.0, 2.0, 623) * 0.25) % 1.0) - 0.5) * r * math.tau / 9
                        ring = abs((r + noise(ang * 3.0, 4.0, 624) * 4.0) % 7.0 - 3.5)
                        if web < 0.7 or (ring < 0.6 and h2(int(ang * 4), int(r / 7), 625) < 0.6):
                            c = HOT[2] if (int(r) + f) % 4 == 0 else HOT[1]
                            a = 255
                        elif sq > -1.4:
                            c = HOT[1] if int((ang + math.pi) * 14) % 2 == 0 else HOT[0]
                            a = 255
                        elif r < 25.0 and c is None:
                            c = HOT[0]
                            a = 120 if b < 0.5 else 60
                        elif b < 0.22 and c is None:
                            c = HOT[0]
                            a = 150
                    elif sq > -1.2 and int((ang + math.pi) * 14) % 2 == 0:
                        c = CRUST[2]
            elif kind == "lit":
                # a insígnia reconhecida: o aro de bronze do encaixe acende (f 0 dourado, 1 em brasa) com oito brilhos
                ramp = (GOLD[2], (255, 236, 170)) if f == 0 else (HOT[2], HOT[3])
                if well <= r < well + 2.6:
                    c = ramp[1] if u + v < 0 else ramp[0]
                elif well + 2.6 <= r < well + 4.0 and int((ang + math.pi) / math.tau * 16.0 + 0.5) % 2 == 0:
                    c = ramp[0]
                elif 26.0 <= r < 29.0 and abs(((ang + math.pi) / math.tau * 8.0) % 1.0 - 0.5) < 0.07:
                    c = ramp[1]
            elif kind == "plug":
                hot = f == 0
                if r < well - 0.5:
                    gx, gy = u / 5.6 + noise(u / 4.0, v / 4.0, 626) * 0.8, v / 5.0 + noise(u / 4.0 + 5, v / 4.0, 627) * 0.8
                    fx, fy = gx - math.floor(gx), gy - math.floor(gy)
                    crack = min(fx, fy, 1 - fx, 1 - fy)
                    plate = h2(math.floor(gx), math.floor(gy), 628)
                    c = CRUST[2] if plate > 0.6 else (CRUST[1] if plate > 0.25 else CRUST[0])
                    if crack < 0.12:
                        c = (HOT[2] if crack < 0.05 else HOT[1]) if hot else (HOT[0] if plate > 0.5 else CRUST[0])
                    if u + v < -12 and crack >= 0.12:
                        c = CRUST[3]
                    if r > well - 2.0:
                        c = INK
                elif r < 30.0 and h2(x >> 1, y >> 1, 629) < 0.07 * (1.0 - (r - well) / 13.0):
                    c = CRUST[2] if h2(x, y, 630) < 0.5 else CRUST[0]
            if c is not None:
                cv.put(x, y, (c[0], c[1], c[2], a))
    return cv


def sockets():
    img = Image.new("RGBA", (SOCK * 9, SOCK), (0, 0, 0, 0))
    socket("lit", 0).paste(img, 7 * SOCK, 0)
    socket("lit", 1).paste(img, 8 * SOCK, 0)
    for f in range(3):
        socket("warn", f).paste(img, f * SOCK, 0)
    socket("hot", 0).paste(img, 3 * SOCK, 0)
    socket("cold", 0).paste(img, 4 * SOCK, 0)
    socket("plug", 0).paste(img, 5 * SOCK, 0)
    socket("plug", 1).paste(img, 6 * SOCK, 0)
    return img


# ------------------------------------------------------------------------------------------------ brasa do renascimento

def ember(size, f, hit):
    """Monte de brasas onde ele caiu: carvões com o miolo aceso que pulsa; encolhe conforme apanha. O pé fica em (32, 46)."""
    cv = Cv(EMB, EMB)
    cx, cy = EMB / 2.0, 46.0
    rad = (21.0, 17.0, 13.0, 9.0)[size]
    for y in range(EMB):
        for x in range(EMB):
            u, v = x + 0.5 - cx, y + 0.5 - cy
            # monte: meia elipse com gomos
            lump = noise(x / 4.5, y / 4.5, 641 + size) * 3.4 - 1.2
            top = -rad * 0.86 * math.sqrt(max(0.0, 1.0 - (u / rad) ** 2)) - lump
            if abs(u) < rad and top < v < rad * 0.3 * math.sqrt(max(0.0, 1.0 - (u / rad) ** 2)) + 1:
                if hit:
                    cv.put(x, y, WHITE if (x + y) % 5 else HOT[3])
                    continue
                gx, gy = x / 5.0 + noise(x / 3.0, y / 3.0, 642) * 0.9, y / 4.4 + noise(x / 3.0 + 4, y / 3.0, 643) * 0.9
                fx, fy = gx - math.floor(gx), gy - math.floor(gy)
                crack = min(fx, fy, 1 - fx, 1 - fy)
                coal = h2(math.floor(gx), math.floor(gy), 644)
                core = math.hypot(u, (v + rad * 0.3) * 1.25) / rad
                c = CRUST[3] if (fx + fy < 0.8 and coal > 0.4) else (CRUST[2] if coal > 0.3 else CRUST[1])
                glow = 0.62 + 0.12 * f
                if crack < 0.2 and core < glow + 0.3:
                    c = HOT[3] if core < glow * 0.55 else (HOT[2] if core < glow else HOT[1])
                if core < 0.22 + 0.08 * f:
                    c = WHITE if core < 0.12 + 0.05 * f else HOT[3]
                elif coal < 0.2 and core < glow:
                    c = HOT[2]
                cv.put(x, y, c)
    cv.outline()
    if not hit:
        # saia de cinza e brasas soltas no chão
        for k in range(26):
            a = h2(k, size, 645) * math.tau
            d = rad * (0.95 + h2(k, 1, 646) * 0.5)
            px, py = cx + math.cos(a) * d, cy + 1 + math.sin(a) * d * 0.34
            if cv.get(px, py) is None:
                cv.put(px, py, ASH[1 + k % 3] if k % 4 else HOT[1 + (k + f) % 2])
        # duas penas espetadas
        for side in (-1, 1):
            for t in range(int(rad * 0.7)):
                px = cx + side * (rad * 0.5 + t * 0.45)
                py = cy - rad * 0.55 - t * 0.9
                cv.put(px, py, PLUME[2 if t % 3 else 3])
                cv.put(px - side, py, PLUME[1])
                if t == int(rad * 0.7) - 1:
                    cv.put(px, py - 1, PLUME[3])
    return cv


def tick(lit, f):
    """Pena-chama do relógio do renascimento, 12 x 16: apagada (cinza) ou acesa (2 quadros)."""
    cv = Cv(12, 16)
    for y in range(16):
        t = (15 - y) / 15.0
        w = 3.4 * math.sin(min(1.0, t * 1.25 + 0.12) * math.pi) ** 0.8
        sway = math.sin(t * 2.6 + f * 2.0) * t * 1.2 if lit else 0.0
        for x in range(12):
            d = abs(x + 0.5 - (6.0 + sway))
            if d < w:
                if lit:
                    c = HOT[2] if d > w * 0.5 else (HOT[3] if d > w * 0.2 or t > 0.5 else WHITE)
                    if t > 0.82:
                        c = HOT[1]
                else:
                    c = ASH[0] if d > 0.6 else SLATE[1]
                cv.put(x, y, c)
    cv.outline(INK if lit else SLATE[0])
    return cv


def embers():
    img = Image.new("RGBA", (EMB * 4, EMB * 3 + 16), (0, 0, 0, 0))
    for s in range(4):
        ember(s, 0, False).paste(img, s * EMB, 0)
        ember(s, 1, False).paste(img, s * EMB, EMB)
        ember(s, 0, True).paste(img, s * EMB, EMB * 2)
    tick(False, 0).paste(img, 0, EMB * 3)
    tick(True, 0).paste(img, 12, EMB * 3)
    tick(True, 1).paste(img, 24, EMB * 3)
    return img


# ------------------------------------------------------------------------------------------------ penas

def plume(angle, burn):
    """Pena dele, BIT px: `angle` em voltas (caindo, gira); `burn` 0 inteira, 1..3 queimando até virar risco de cinza."""
    cv = Cv(BIT, BIT)
    c0 = BIT / 2.0
    ca, sa = math.cos(angle * math.tau), math.sin(angle * math.tau)
    for y in range(BIT):
        for x in range(BIT):
            u, v = x + 0.5 - c0, y + 0.5 - c0
            p, q = u * ca + v * sa, -u * sa + v * ca  # ao longo e de lado
            t = (p + 12.0) / 24.0
            if t < 0 or t > 1:
                continue
            w = 4.6 * math.sin(min(1.0, t * 1.15 + 0.08) * math.pi) ** 0.7 * (1.0 if t > 0.16 else 0.25)
            if abs(q) < w:
                barb = int(p * 1.5 + abs(q) * 0.9) % 3
                if burn == 0:
                    c = PLUME[3] if abs(q) < 0.6 else (PLUME[2] if barb else PLUME[1])
                    if t > 0.82:
                        c = PLUME[3] if abs(q) < w * 0.5 else PLUME[2]
                    if abs(q) > w - 0.9:
                        c = PLUME[0]
                elif burn == 1:
                    c = HOT[3] if abs(q) < 0.6 else (HOT[2] if barb else HOT[1])
                    if t > 0.6 and barb == 0:
                        c = WHITE
                elif burn == 2:
                    c = CRUST[0] if barb else HOT[1]
                    if abs(q) < 0.6:
                        c = HOT[2]
                    if h2(x, y, 651) < 0.25:
                        continue
                else:
                    if abs(q) > 0.7 and h2(x, y, 652) < 0.6:
                        continue
                    c = CRUST[0] if abs(q) < 0.7 else ASH[0]
                cv.put(x, y, c)
    if burn == 0:
        cv.outline()
    return cv


def bits():
    img = Image.new("RGBA", (BIT * 8, BIT), (0, 0, 0, 0))
    for k, a in enumerate((0.21, 0.29, 0.21, 0.13)):  # caindo: balança em volta de quase em pé
        plume(a, 0).paste(img, k * BIT, 0)
    plume(0.04, 0).paste(img, 4 * BIT, 0)  # no chão
    for k in range(3):
        plume(0.04, k + 1).paste(img, (5 + k) * BIT, 0)
    return img


def paint_all(out, preview):
    sheets = {"flames": flames(), "column": columns(), "socket": sockets(), "ember": embers(), "bits": bits()}
    for name, img in sheets.items():
        img.save(os.path.join(out, name + ".png"))
        if preview:
            bg = Image.new("RGBA", img.size, (58, 48, 48, 255))
            bg.alpha_composite(img)
            bg.resize((img.width * 4, img.height * 4), Image.NEAREST).save(os.path.join(preview, name + ".png"))
    print("pyre arena: " + ", ".join("%s %dx%d" % (n, i.width, i.height) for n, i in sheets.items()))
