#!/usr/bin/env python3
"""Arte do Estádio das Cinzas, a arena do Moltres na fenda
(docs/plans/2026-12-04-moltres-ultima-volta-da-chama.md).

Tudo gerado por código, com seed fixa (146): rodar de novo dá os mesmos arquivos. Precisa do Pillow
(o mesmo dos outros scripts de arte em tools/). Nada é copiado do jogo web nem de outra arte.

Uso:
    python3 tools/gen_moltres_art.py [--out assets/arena/moltres] [--only mosaic,stadium,...]

Saída (PNG):
- mosaic.png    o mosaico de Moltres em voo que ocupa o campo (1 texel = 2 px de mundo; disco de
                raio FIELD_R). Ladrilhos de verdade: contornos em fileiras que seguem a figura
                (andamento), fileira clara em volta da ave, fundo em anéis concêntricos com raios de
                sol, borda de ondas. Cada pedra tem uma cor chapada da paleta e o rejunte tem 1 texel.
                A cinza por cima é do shader (moltres_mosaic.gdshader).
- stadium.png   piso de terracota, pista escura, três degraus de arquibancada com assentos e capim,
                parapeito, escadaria ao norte, estrado da pira, entrada ao sul, platô de pedra e o
                paredão do penhasco (1 texel = 2 px de mundo; alfa 0 onde fica o vazio do vale).
- pira_back.png / pira_front.png  a pira de bronze (parte de trás com o fundo da taça; borda da frente).
- torch.png     a tocha de revezamento deitada.
- pole.png      mastro com argola (bronze escurecido, volume por sombreamento).
- pennant.png   bandeirola índigo desbotada (o shader a faz tremular).
- leaves.png    folhas secas (3 silhuetas: carvalho, oval com cabinho, bordo), atlas.
- puff.png / puff_big.png  lufada de pixel art (6 quadros de 12 × 12 e de 24 × 24 texels, branca): nasce pequena, enche, a
                beirada vira pontilhado e ela se desfaz em grãos. As partículas da cena (fogo, fumaça,
                cinza) tocam a folha uma vez na vida e levam a cor da rampa em degraus.

Revisão pixel art (2026-12-11): tudo em 1 texel = 2 px de mundo e preso a uma paleta curta
(`pixelize`): faixas chapadas, pontilhado 2 × 2 só na beirada entre duas faixas, alfa em tudo ou nada.
"""

import argparse
import math
import os
import random

from PIL import Image, ImageDraw

SEED = 146
TAU = math.pi * 2.0

# ------------------------------------------------------------------ geometria da arena (px de mundo)
# Mesmos números de scripts/moltres_stadium.gd (lá eles são a fonte para o jogo; aqui, para a arte).
FIELD_R = 288.0       # campo (o mosaico)
TRACK_R = 352.0       # fim da pista escura
STEP_R = [(360.0, 404.0), (404.0, 448.0), (448.0, 492.0)]
STEP_H = [14.0, 28.0, 42.0]
WALL_R = (492.0, 506.0)
WALL_H = 56.0
PLATEAU_R = 600.0
CLIFF_H = 120.0
GATE_HALF = 58.0      # meia largura da entrada sul
STAIR_HALF = 54.0     # meia largura da escadaria norte
STAIR_Y = (-356.0, -440.0)
DAIS = (-104.0, -440.0, 104.0, -548.0)  # x0, y_frente, x1, y_fundo
PIRA_AT = (0.0, -495.0)  # centro da base da pira no estrado
DAIS_H = 56.0
SUN = (-0.82, -0.36)  # direção de onde vem a luz (oeste, um pouco ao norte), fim de tarde


def clamp(v, a, b):
    return a if v < a else b if v > b else v


def lerp(a, b, t):
    return a + (b - a) * t


def mixc(c1, c2, t):
    return (lerp(c1[0], c2[0], t), lerp(c1[1], c2[1], t), lerp(c1[2], c2[2], t))


def shade(c, k):
    return (c[0] * k, c[1] * k, c[2] * k)


def hexc(h):
    h = h.lstrip('#')
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


def to8(c, a=255):
    return (int(clamp(round(c[0]), 0, 255)), int(clamp(round(c[1]), 0, 255)), int(clamp(round(c[2]), 0, 255)), a)


def smooth(u):
    u = clamp(u, 0.0, 1.0)
    return u * u * (3.0 - 2.0 * u)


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
    return lerp(lerp(a, b, u), lerp(c, d, u), v)


def fbm(x, y, s=0):
    return vnoise(x, y, s) * 0.55 + vnoise(x * 2.1 + 5.3, y * 2.1 - 3.1, s + 1) * 0.3 + vnoise(x * 4.3 + 1.1, y * 4.3 + 9.7, s + 2) * 0.15


# ------------------------------------------------------------------ mosaico

# Paleta de pedras (tesselas): vermelhos, ocres e dourados de terracota, nada saturado demais.
T_DARK = hexc('#3b1e15')
T_UMBER = hexc('#5e2e1c')
T_RED_DEEP = hexc('#8c2a1b')
T_RED = hexc('#b6402a')
T_ORANGE = hexc('#d66c2c')
T_AMBER = hexc('#e2953b')
T_GOLD = hexc('#eabf57')
T_PALE = hexc('#f2dc98')
T_IVORY = hexc('#f4ead2')
T_CREAM = hexc('#e2cfa8')
T_SAND = hexc('#d4b884')
T_OCHRE = hexc('#c48a46')
T_TERRA = hexc('#a5533a')
T_ROSE = hexc('#c9775a')
T_GROUT = hexc('#6f5e4c')

MS = 2  # supersample do desenho
MW = 576  # lado do mosaico em px de mundo (= texels)
MC = MW / 2.0
MR = 286.0  # raio do disco do mosaico
ART_PX = 2  # 1 texel de arte = 2 px de mundo (PX do jogo): o mosaico sai em MW / 2 texels
TILE_K = 1.5  # tesselas 1,5× o desenho original (~3 texels de pedra + 1 de rejunte)
GROUT_PX = 1.5  # rejunte: onde a 2ª pedra mais próxima está a menos disto (px de mundo; ~1 texel)
MOSAIC_PAL = [T_DARK, T_UMBER, T_RED_DEEP, T_RED, T_ORANGE, T_AMBER, T_GOLD, T_PALE, T_IVORY, T_CREAM, T_SAND, T_OCHRE,
              T_TERRA, T_ROSE]


def _bezier(p0, p1, p2, p3, n):
    out = []
    for i in range(n + 1):
        t = i / n
        a = (1 - t) ** 3
        b = 3 * (1 - t) ** 2 * t
        c = 3 * (1 - t) * t * t
        d = t ** 3
        out.append((a * p0[0] + b * p1[0] + c * p2[0] + d * p3[0], a * p0[1] + b * p1[1] + c * p2[1] + d * p3[1]))
    return out


def feather(base, tip, w, curl=0.0, lick=0.0, n=28, blunt=0.0):
    """Pena-chama: gota alongada de `base` a `tip`, meia-largura `w`. `curl` curva a pena; `lick`
    torce a ponta como uma língua de fogo. Devolve (polígono, eixo)."""
    bx, by = base
    tx, ty = tip
    dx, dy = tx - bx, ty - by
    L = math.hypot(dx, dy)
    ux, uy = dx / L, dy / L
    nx, ny = -uy, ux
    axis = []
    left = []
    right = []
    for i in range(n + 1):
        u = i / n
        off = curl * L * 0.14 * math.sin(math.pi * u) + lick * L * 0.1 * math.sin(u * math.pi * 1.6) * u * u
        cx = bx + dx * u + nx * off
        cy = by + dy * u + ny * off
        axis.append((cx, cy))
        prof = (min(1.0, u / 0.18) ** 0.6) * ((1.0 - u) ** (0.75 - 0.4 * blunt)) * 1.25
        hw = w * prof
        left.append((cx + nx * hw, cy + ny * hw))
        right.append((cx - nx * hw, cy - ny * hw))
    return left + right[::-1], axis


def blob(points_fn, n=48):
    return [points_fn(i / n) for i in range(n)]


class Shape:
    def __init__(self, poly, fill, outline=True, grad=None, axis=None, rows=0, z=0, shaft=None, inner=True):
        self.poly = poly
        self.fill = fill
        self.outline = outline
        self.grad = grad  # (p0, p1, [cores]) gradiente linear
        self.axis = axis
        self.rows = rows  # fileiras internas extras que seguem o contorno
        self.shaft = shaft  # cor da raque (fileira no eixo)
        self.inner = inner


def _catmull(pts, n=6, closed=True):
    """Curva suave que passa pelos pontos (Catmull-Rom)."""
    out = []
    m = len(pts)
    rng_ = range(m) if closed else range(m - 1)
    for i in rng_:
        p0 = pts[(i - 1) % m] if closed or i > 0 else pts[0]
        p1 = pts[i]
        p2 = pts[(i + 1) % m]
        p3 = pts[(i + 2) % m] if closed or i + 2 < m else pts[-1]
        for k in range(n):
            t = k / n
            t2, t3 = t * t, t * t * t
            out.append(tuple(0.5 * ((2 * p1[j]) + (-p0[j] + p2[j]) * t + (2 * p0[j] - 5 * p1[j] + 4 * p2[j] - p3[j]) * t2 + (-p0[j] + 3 * p1[j] - 3 * p2[j] + p3[j]) * t3) for j in (0, 1)))
    if not closed:
        out.append(pts[-1])
    return out


def mosaic_shapes():
    """A ave em voo vista de cima, no estilo de emblema: corpo de frente, asas abertas de uma
    arquibancada à outra, cabeça de perfil para oeste com o penacho de fogo para trás, cauda de
    chamas ao sul. O peito fica em (0, 56), onde o parceiro para na cena."""
    shapes = []
    fire = [T_GOLD, T_AMBER, T_ORANGE, T_RED, T_RED, T_RED_DEEP]
    # cauda: sete plumas de fogo que se abrem para o sul (atrás de tudo)
    rump = (0.0, 132.0)
    for (ang, ln, w, lick) in [(-44, 104, 12, -1.0), (44, 104, 12, 1.0), (-30, 128, 14, -0.9), (30, 128, 14, 0.9),
                               (-14, 150, 15, -0.8), (14, 150, 15, 0.8), (0, 160, 16, 0.6)]:
        a = math.radians(90 + ang)
        tip = (rump[0] + math.cos(a) * ln, rump[1] + math.sin(a) * ln)
        poly, axis = feather(rump, tip, w, curl=0.5 * (1 if ang >= 0 else -1), lick=lick)
        shapes.append(Shape(poly, T_ORANGE, grad=(rump, tip, [T_GOLD, T_AMBER, T_ORANGE, T_RED, T_RED_DEEP]), axis=axis, shaft=T_PALE))
    for side in (-1.0, 1.0):
        # secundárias: penas que pendem do braço; as pontas viram línguas de fogo
        for k in range(9):
            u = k / 8.0
            base = (side * lerp(36, 156, u), lerp(34, -46, u))
            ang = math.radians(lerp(84, 34, u))
            ln = lerp(84, 116, u)
            tip = (base[0] + side * math.cos(ang) * ln, base[1] + math.sin(ang) * ln)
            poly, axis = feather(base, tip, lerp(13, 15, u), curl=-0.3 * side, lick=0.9 * side)
            shapes.append(Shape(poly, T_ORANGE, grad=(base, tip, fire), axis=axis, shaft=T_PALE))
        # primárias: o leque da mão até a borda do campo
        for k in range(8):
            u = k / 7.0
            base = (side * lerp(150, 206, u), lerp(-44, -74, u))
            ang = math.radians(lerp(30, -30, u))
            ln = lerp(112, 104, u) + 18 * math.sin(u * math.pi)
            tip = (base[0] + side * math.cos(ang) * ln, base[1] + math.sin(ang) * ln)
            poly, axis = feather(base, tip, lerp(14, 12, u), curl=-0.35 * side, lick=1.0 * side)
            shapes.append(Shape(poly, T_ORANGE, grad=(base, tip, fire), axis=axis, shaft=T_PALE))
        # coberteiras médias: uma fileira de penas curtas sobre a base das grandes
        for k in range(10):
            u = k / 9.0
            base = (side * lerp(30, 206, u), lerp(18, -78, u) + 10 * math.sin(u * math.pi) - 8)
            ang = math.radians(lerp(80, 8, u))
            ln = lerp(46, 52, u)
            tip = (base[0] + side * math.cos(ang) * ln, base[1] + math.sin(ang) * ln)
            poly, axis = feather(base, tip, 11, curl=-0.2 * side, lick=0.4 * side, blunt=0.6)
            shapes.append(Shape(poly, T_AMBER, grad=(base, tip, [T_PALE, T_GOLD, T_AMBER, T_ORANGE]), axis=None))
        # bordo de ataque: a faixa dourada do braço e da mão
        top = _bezier((side * 18, 6), (side * 70, -70), (side * 160, -108), (side * 238, -92), 26)
        low = _bezier((side * 226, -76), (side * 160, -82), (side * 80, -44), (side * 24, 30), 26)
        shapes.append(Shape(top + low, T_GOLD, grad=((side * 60, -96), (side * 70, -20), [T_PALE, T_GOLD, T_AMBER]), rows=1))
    # corpo e pescoço numa peça só: peito largo, ventre afinando, pescoço em S que curva para oeste
    torso = [(0, 150), (14, 138), (30, 110), (42, 78), (46, 50), (40, 24), (26, 6), (16, -14), (14, -44), (8, -74),
             (-4, -98), (-14, -112), (-30, -112), (-26, -92), (-22, -66), (-22, -36), (-28, -12), (-40, 12),
             (-46, 44), (-42, 78), (-30, 110), (-14, 138)]
    shapes.append(Shape(_catmull(torso, 5), T_GOLD, grad=((0, -100), (0, 150), [T_PALE, T_GOLD, T_GOLD, T_AMBER, T_ORANGE]), rows=3))
    # penacho: línguas de fogo longas que saem da nuca para trás (leste) e para cima
    nape = (-22, -132)
    for (ang, ln, w) in [(-74, 70, 10), (-52, 92, 12), (-30, 104, 12), (-10, 92, 11), (10, 70, 9)]:
        a = math.radians(ang)
        tip = (nape[0] + math.cos(a) * ln, nape[1] + math.sin(a) * ln)
        poly, axis = feather(nape, tip, w, curl=0.6, lick=1.3)
        shapes.append(Shape(poly, T_ORANGE, grad=(nape, tip, [T_GOLD, T_AMBER, T_ORANGE, T_RED, T_RED_DEEP]), axis=axis, shaft=T_PALE))
    # cabeça de rapina, de perfil (olha para oeste)
    head = [(-12, -122), (-18, -138), (-32, -146), (-46, -142), (-56, -132), (-54, -120), (-40, -112), (-24, -110)]
    shapes.append(Shape(_catmull(head, 5), T_GOLD, grad=((-34, -146), (-34, -110), [T_IVORY, T_PALE, T_GOLD]), rows=1))
    # bico adunco
    beak = _catmull([(-50, -138), (-70, -136), (-86, -130), (-94, -120), (-90, -114), (-82, -122), (-66, -122), (-52, -120)], 4)
    shapes.append(Shape(beak, T_OCHRE, grad=((-50, -130), (-94, -118), [T_AMBER, T_OCHRE, T_UMBER])))
    # olho: amêndoa escura com brilho; a listra atrás dele
    eye = [(-46, -130), (-40, -134), (-33, -131), (-38, -127)]
    shapes.append(Shape(eye, T_DARK, outline=False, inner=False))
    stripe = [(-34, -131), (-20, -128), (-18, -125), (-32, -128)]
    shapes.append(Shape(stripe, T_RED, outline=False, inner=False))
    # garras recolhidas sob o ventre
    for side in (-1.0, 1.0):
        claw = [(side * 8, 120), (side * 24, 132), (side * 20, 138), (side * 6, 128)]
        shapes.append(Shape(claw, T_UMBER, outline=False, inner=False))
    return shapes


def _grad_color(shape, x, y):
    if shape.grad is None:
        return shape.fill
    (x0, y0), (x1, y1), cols = shape.grad
    dx, dy = x1 - x0, y1 - y0
    t = clamp(((x - x0) * dx + (y - y0) * dy) / max(1e-6, dx * dx + dy * dy), 0.0, 0.999)
    k = t * (len(cols) - 1)
    i = int(k)
    return mixc(cols[i], cols[min(i + 1, len(cols) - 1)], k - i)


def _resample(poly, step, closed=True):
    pts = list(poly) + ([poly[0]] if closed else [])
    out = []
    carry = 0.0
    for i in range(len(pts) - 1):
        ax, ay = pts[i]
        bx, by = pts[i + 1]
        L = math.hypot(bx - ax, by - ay)
        if L < 1e-6:
            continue
        nx, ny = (by - ay) / L, -(bx - ax) / L
        d = carry
        while d < L:
            u = d / L
            out.append((ax + (bx - ax) * u, ay + (by - ay) * u, nx, ny))
            d += step
        carry = d - L
    return out


class SeedGrid:
    def __init__(self, cell):
        self.cell = cell
        self.buckets = {}
        self.pts = []

    def near(self, x, y, r):
        cx, cy = int(math.floor(x / self.cell)), int(math.floor(y / self.cell))
        rr = r * r
        span = int(math.ceil(r / self.cell))
        for gx in range(cx - span, cx + span + 1):
            for gy in range(cy - span, cy + span + 1):
                for i in self.buckets.get((gx, gy), ()):
                    px, py = self.pts[i][0], self.pts[i][1]
                    if (px - x) ** 2 + (py - y) ** 2 < rr:
                        return True
        return False

    def add(self, x, y, color, kind, min_d):
        if self.near(x, y, min_d):
            return False
        key = (int(math.floor(x / self.cell)), int(math.floor(y / self.cell)))
        self.buckets.setdefault(key, []).append(len(self.pts))
        self.pts.append((x, y, color, kind))
        return True


def mosaic(out_dir, rng):
    shapes = mosaic_shapes()
    S = MS
    N = MW * S
    # mapa de ids (qual forma está por cima em cada ponto) e cores do desenho
    ids = Image.new('I', (N, N), 0)
    di = ImageDraw.Draw(ids)
    for k, sh in enumerate(shapes):
        di.polygon([((x + MC) * S, (y + MC) * S) for (x, y) in sh.poly], fill=k + 1)
    idpx = ids.load()

    def shape_at(x, y):
        ix, iy = int((x + MC) * S), int((y + MC) * S)
        if ix < 0 or iy < 0 or ix >= N or iy >= N:
            return 0
        return idpx[ix, iy]

    def bg_color(x, y):
        r = math.hypot(x, y)
        a = math.atan2(y, x)
        # borda de ondas (voluta corrente) entre 262 e MR
        if r > 258.0:
            if r < 261.5 or r > MR - 3.5:
                return T_TERRA
            u = (a / TAU) * 44.0
            ph = (u - math.floor(u))
            v = (r - 261.5) / (MR - 3.5 - 261.5)
            # dentes de serra (ondas quebrando), terracota sobre creme
            return T_TERRA if v < ph * 0.9 + 0.05 else T_CREAM
        if r > 252.0:
            return T_CREAM
        if r > 248.0:
            return T_OCHRE
        # sol atrás da ave: halo dourado em volta do peito, raios alternados no fundo creme
        if r < 178.0:
            hal = math.hypot(x, y - 40)
            if hal < 150 and hal > 143:
                return T_OCHRE
            if hal < 143:
                return mixc(T_PALE, T_CREAM, smooth((hal - 60) / 80))
        ray = math.sin(a * 16.0)
        return T_SAND if ray > 0.15 else T_CREAM

    def design(x, y):
        k = shape_at(x, y)
        if k:
            return _grad_color(shapes[k - 1], x, y), k
        return bg_color(x, y), 0

    K = TILE_K
    grid = SeedGrid(6.0 * K)
    # 1. contornos: fileira escura sobre a borda visível de cada forma; fileira clara (halo) fora da ave
    halos = []
    inner_rows = []
    for k, sh in enumerate(shapes):
        if not sh.outline:
            continue
        for (x, y, nx, ny) in _resample(sh.poly, 4.3 * K):
            # normal para fora do polígono: confere pelo lado em que fica a forma
            if shape_at(x + nx * 2.5 * K, y + ny * 2.5 * K) == k + 1:
                nx, ny = -nx, -ny
            if shape_at(x - nx * 1.6 * K, y - ny * 1.6 * K) != k + 1:
                continue
            if x * x + y * y > (MR - 2) ** 2:
                continue
            grid.add(x, y, T_DARK, 'line', 3.3 * K)
            out_k = shape_at(x + nx * 5.0 * K, y + ny * 5.0 * K)
            if out_k == 0:
                halos.append((x + nx * 4.6 * K, y + ny * 4.6 * K))
            if sh.inner:
                for row in range(1 + sh.rows):
                    d = 4.6 * K * (row + 1)
                    inner_rows.append((x - nx * d, y - ny * d, k + 1))
    # raque das penas: fileira clara no eixo
    for k, sh in enumerate(shapes):
        if sh.axis and sh.shaft:
            pts = sh.axis[3:-4]
            for (x, y, _nx, _ny) in _resample(pts, 4.2 * K, closed=False):
                if shape_at(x, y) == k + 1 and x * x + y * y < (MR - 2) ** 2:
                    grid.add(x, y, mixc(sh.shaft, _grad_color(sh, x, y), 0.45), 'line', 3.3 * K)
    for (x, y) in halos:
        if x * x + y * y < (MR - 3) ** 2:
            grid.add(x, y, T_IVORY, 'halo', 3.6 * K)
    for (x, y, k) in inner_rows:
        if shape_at(x, y) == k:
            grid.add(x, y, None, 'fill', 3.6 * K)
    # 2. miolo das formas: grade com jitter
    step = 4.6 * K
    y = -MC
    while y < MC:
        x = -MC
        while x < MC:
            jx = x + rng.uniform(-1.1, 1.1) * K
            jy = y + rng.uniform(-1.1, 1.1) * K
            if shape_at(jx, jy) and jx * jx + jy * jy < (MR - 2) ** 2:
                grid.add(jx, jy, None, 'fill', 3.7 * K)
            x += step
        y += step
    # 3. fundo e borda: fileiras em anéis concêntricos (andamento do fundo)
    r = MR - 2.6 * K
    while r > 3.0 * K:
        n = max(6, int(TAU * r / (5.6 * K)))
        off = rng.random()
        for i in range(n):
            a = TAU * (i + off) / n
            x, y = math.cos(a) * r, math.sin(a) * r
            if shape_at(x, y) == 0:
                grid.add(x, y, None, 'bg', 4.0 * K)
        r -= 5.4 * K
    # cor de cada tessela: a cor do desenho com a variação da pedra, presa à paleta do mosaico (o
    # degradê das penas vira mistura de pedras de dois tons, como num mosaico de verdade)
    tiles = []
    for (x, y, col, kind) in grid.pts:
        if col is None:
            col, _k = design(x, y)
        jitter = rng.uniform(0.9, 1.07)
        warm = rng.uniform(-6, 6)
        col = (col[0] * jitter + warm, col[1] * jitter, col[2] * jitter - warm * 0.5)
        missing = kind == 'bg' and rng.random() < 0.012
        tiles.append((x, y, nearest(col, MOSAIC_PAL), missing))
    # rasteriza por texel de arte (2 px de mundo): Voronoi por grade (texel -> tessela mais próxima),
    # rejunte de 1 texel onde a 2ª está perto. Cor chapada por pedra, sem chanfro nem ruído.
    MT = MW // ART_PX
    img = Image.new('RGBA', (MT, MT), (0, 0, 0, 0))
    px = img.load()
    cell = 6.0 * K
    buckets = {}
    for i, (x, y, _c, _m) in enumerate(tiles):
        buckets.setdefault((int(math.floor(x / cell)), int(math.floor(y / cell))), []).append(i)
    grout_missing = nearest(mixc(T_GROUT, T_SAND, 0.35), MOSAIC_PAL)
    for iy in range(MT):
        wy = (iy + 0.5) * ART_PX - MC
        for ix in range(MT):
            wx = (ix + 0.5) * ART_PX - MC
            rr = wx * wx + wy * wy
            if rr > MR * MR:
                continue
            cx, cy = int(math.floor(wx / cell)), int(math.floor(wy / cell))
            d1 = d2 = 1e9
            best = -1
            for gx in (cx - 1, cx, cx + 1):
                for gy in (cy - 1, cy, cy + 1):
                    for i in buckets.get((gx, gy), ()):
                        t = tiles[i]
                        d = (t[0] - wx) ** 2 + (t[1] - wy) ** 2
                        if d < d1:
                            d2 = d1
                            d1 = d
                            best = i
                        elif d < d2:
                            d2 = d
            if best < 0:
                continue
            gap = math.sqrt(d2) - math.sqrt(d1)
            _tx, _ty, col, missing = tiles[best]
            if missing:
                px[ix, iy] = to8(grout_missing)
            elif gap < GROUT_PX or rr > (MR - ART_PX) ** 2:
                px[ix, iy] = to8(T_GROUT)
            else:
                px[ix, iy] = to8(col)
    img.save(os.path.join(out_dir, 'mosaic.png'))
    return img


# ------------------------------------------------------------------ paleta curta (pixel art)

def nearest(c, pal):
    """A cor da paleta mais próxima de `c` (distância ponderada pelo olho)."""
    best = pal[0]
    bd = 1e18
    for p in pal:
        d = 2.0 * (c[0] - p[0]) ** 2 + 4.0 * (c[1] - p[1]) ** 2 + 3.0 * (c[2] - p[2]) ** 2
        if d < bd:
            bd = d
            best = p
    return best


BAYER2 = [[0.125, 0.625], [0.875, 0.375]]
# pedra e areia (platô, degraus, estrado), pista e terracota, capim
PAL_STONE = [hexc(h) for h in ['#2f2026', '#422a2c', '#4f3b31', '#5e4836', '#7a6241', '#967751', '#b48c66', '#cd9f75', '#e3bd8e']]
PAL_TRACK = [hexc(h) for h in ['#4e2c28', '#6b3526', '#905236', '#b25531']]
PAL_GRASS = [hexc(h) for h in ['#55602a', '#78822f', '#9aa040']]
# bronze da pira, da tocha e dos mastros (com a pátina), o índigo das bandeirolas, as folhas secas
PAL_BRONZE = [hexc(h) for h in ['#1c1110', '#2d201b', '#4a2c1a', '#7a4b26', '#a46c34', '#cf9a52', '#f4d79a', '#4f7d6a']]
PAL_CLOTH = [hexc(h) for h in ['#2b2d52', '#3c3f7c', '#5c5d8e', '#8f845f', '#cdbf9e']]
PAL_LEAF = [hexc(h) for h in ['#5e3418', '#7a3e1f', '#8a5a2b', '#b55d2c', '#c48a46', '#d1a547']]


def pixelize(img, pal, band=0.14):
    """Prende a imagem a uma paleta curta: cada texel vira a cor mais próxima; só onde ele fica quase a
    meio caminho de duas cores entra o pontilhado 2 × 2 (faixas chapadas com a beirada pontilhada, sem
    degradê). Alfa em tudo ou nada."""
    px = img.load()
    w, h = img.size
    cache = {}
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a < 128:
                px[x, y] = (0, 0, 0, 0)
                continue
            e = cache.get((r, g, b))
            if e is None:
                ds = sorted((2.0 * (r - p[0]) ** 2 + 4.0 * (g - p[1]) ** 2 + 3.0 * (b - p[2]) ** 2, i) for i, p in enumerate(pal))
                d1, d2 = math.sqrt(ds[0][0]), math.sqrt(ds[1][0])
                e = (ds[0][1], ds[1][1], d1 / max(d1 + d2, 1e-6))
                cache[(r, g, b)] = e
            c = pal[e[1]] if e[2] > 0.5 - band * BAYER2[y & 1][x & 1] else pal[e[0]]
            px[x, y] = (int(c[0]), int(c[1]), int(c[2]), 255)
    return img


# ------------------------------------------------------------------ estádio (piso assado, 1 texel = 2 px)

SW = 720  # texels (1440 px de mundo)
SC = SW / 2.0
POLE_ANGLES = [0, 30, 60, 120, 150, 180, 210, 240, 300, 330]  # graus (0 leste, 90 sul)
POLE_R = 499.0

M_VOID, M_CLIFF, M_PLATEAU, M_FIELD, M_TRACK, M_CURB, M_SEAT, M_RISER, M_WALL, M_WALLF, M_TREAD, M_STEPR, M_DAIS, M_DAISF, M_PATH, M_CHEEK = range(16)


def stadium(out_dir, rng):
    mat = Image.new('L', (SW, SW), M_VOID)
    hgt = Image.new('F', (SW, SW), 0.0)
    dm = ImageDraw.Draw(mat)
    dh = ImageDraw.Draw(hgt)

    def P(x, y, h):
        return ((x / 2.0) + SC, ((y - h) / 2.0) + SC)

    def poly(pts, m, h):
        dm.polygon(pts, fill=m)
        dh.polygon(pts, fill=float(h))

    def ring_pt(r, a, h):
        return P(math.cos(a) * r, math.sin(a) * r, h)

    def gap(a, r):
        x, y = math.cos(a) * r, math.sin(a) * r
        if y > 0 and abs(x) < GATE_HALF:
            return True
        if y < 0 and abs(x) < STAIR_HALF + 12:
            return True
        return False

    SEG = 720
    da = TAU / SEG
    # 1. paredão do penhasco (só a face que olha para o sul aparece) e o platô por cima
    for i in range(SEG):
        a = i * da
        if math.sin(a + da * 0.5) <= -0.05:
            continue
        r0 = PLATEAU_R + 10 * fbm(math.cos(a) * 3, math.sin(a) * 3, 11)
        r1 = PLATEAU_R + 10 * fbm(math.cos(a + da) * 3, math.sin(a + da) * 3, 11)
        poly([ring_pt(r0, a, 0), ring_pt(r1, a + da, 0), ring_pt(r1, a + da, -CLIFF_H), ring_pt(r0, a, -CLIFF_H)], M_CLIFF, -CLIFF_H * 0.5)
    pts = []
    for i in range(SEG):
        a = i * da
        r = PLATEAU_R + 10 * fbm(math.cos(a) * 3, math.sin(a) * 3, 11)
        pts.append(ring_pt(r, a, 0))
    poly(pts, M_PLATEAU, 0)
    # 2. entrada sul, pista, meio-fio e campo
    poly([P(-GATE_HALF, 300, 0), P(GATE_HALF, 300, 0), P(GATE_HALF, PLATEAU_R + 20, 0), P(-GATE_HALF, PLATEAU_R + 20, 0)], M_PATH, 0)
    poly([ring_pt(TRACK_R + 8, i * da, 0) for i in range(SEG)], M_CURB, 0)
    poly([ring_pt(TRACK_R, i * da, 0) for i in range(SEG)], M_TRACK, 0)
    poly([ring_pt(FIELD_R, i * da, 0) for i in range(SEG)], M_FIELD, 0)
    # 3. arquibancada: três degraus largos (espelho e assento), depois o parapeito
    prev_h = 0.0
    for k in range(3):
        r0, r1 = STEP_R[k]
        h = STEP_H[k]
        for i in range(SEG):
            a = i * da
            if gap(a + da * 0.5, r0 + 4):
                continue
            poly([ring_pt(r0, a, prev_h), ring_pt(r0, a + da, prev_h), ring_pt(r0, a + da, h), ring_pt(r0, a, h)], M_RISER, (prev_h + h) * 0.5)
            poly([ring_pt(r0, a, h), ring_pt(r1, a, h), ring_pt(r1, a + da, h), ring_pt(r0, a + da, h)], M_SEAT, h)
        prev_h = h
    for i in range(SEG):
        a = i * da
        if gap(a + da * 0.5, WALL_R[0]):
            continue
        poly([ring_pt(WALL_R[0], a, prev_h), ring_pt(WALL_R[0], a + da, prev_h), ring_pt(WALL_R[0], a + da, WALL_H), ring_pt(WALL_R[0], a, WALL_H)], M_WALLF, (prev_h + WALL_H) * 0.5)
        poly([ring_pt(WALL_R[0], a, WALL_H), ring_pt(WALL_R[1], a, WALL_H), ring_pt(WALL_R[1], a + da, WALL_H), ring_pt(WALL_R[0], a + da, WALL_H)], M_WALL, WALL_H)
    for i in range(SEG):
        a = i * da
        if math.sin(a + da * 0.5) <= 0.0 or gap(a + da * 0.5, WALL_R[1]):
            continue
        poly([ring_pt(WALL_R[1], a, WALL_H), ring_pt(WALL_R[1], a + da, WALL_H), ring_pt(WALL_R[1], a + da, 0), ring_pt(WALL_R[1], a, 0)], M_WALLF, WALL_H * 0.5)
    # 4. escadaria ao norte (do fundo para a frente) e o estrado da pira
    y0, y1 = STAIR_Y
    n = 8
    x0, _yf, x1, yb = DAIS
    poly([P(x0, yb, DAIS_H), P(x1, yb, DAIS_H), P(x1, y1, DAIS_H), P(x0, y1, DAIS_H)], M_DAIS, DAIS_H)
    poly([P(x0, y1, DAIS_H), P(x1, y1, DAIS_H), P(x1, y1, 0), P(x0, y1, 0)], M_DAISF, DAIS_H * 0.5)
    for i in range(n - 1, -1, -1):
        ya = lerp(y0, y1, i / n)
        yb2 = lerp(y0, y1, (i + 1) / n)
        h = DAIS_H * (i + 1) / n
        hp = DAIS_H * i / n
        poly([P(-STAIR_HALF, yb2, h), P(STAIR_HALF, yb2, h), P(STAIR_HALF, ya, h), P(-STAIR_HALF, ya, h)], M_TREAD, h)
        poly([P(-STAIR_HALF, ya, h), P(STAIR_HALF, ya, h), P(STAIR_HALF, ya, hp), P(-STAIR_HALF, ya, hp)], M_STEPR, (h + hp) * 0.5)
    for side in (-1, 1):
        xa, xb = side * STAIR_HALF, side * (STAIR_HALF + 12)
        poly([P(xa, y1, DAIS_H + 8), P(xb, y1, DAIS_H + 8), P(xb, y0, 8), P(xa, y0, 8)], M_CHEEK, DAIS_H * 0.5)
        poly([P(xa, y0, 8), P(xb, y0, 8), P(xb, y0, 0), P(xa, y0, 0)], M_STEPR, 4)
    # 5. textura e luz, por texel
    img = Image.new('RGBA', (SW, SW), (0, 0, 0, 0))
    px = img.load()
    mp = mat.load()
    hp_ = hgt.load()
    sl = math.hypot(*SUN)
    lx, ly = SUN[0] / sl, SUN[1] / sl
    poles = [(math.cos(math.radians(a)) * POLE_R, math.sin(math.radians(a)) * POLE_R) for a in POLE_ANGLES]
    STONE = hexc('#a99179')
    STONE_D = hexc('#7d6655')
    TRACK = hexc('#4a2c25')
    TERRA = hexc('#a95a3a')
    GRASS = hexc('#7d8240')
    GRASS_D = hexc('#56602e')
    ROCK = hexc('#7b6a5a')
    DUST = hexc('#9c8467')
    for iy in range(SW):
        for ix in range(SW):
            m = mp[ix, iy]
            if m == M_VOID:
                continue
            h = hp_[ix, iy]
            sx = (ix + 0.5 - SC) * 2.0
            sy = (iy + 0.5 - SC) * 2.0
            wx, wy = sx, sy + h
            r = math.hypot(wx, wy)
            a = math.atan2(wy, wx)
            nz = fbm(wx * 0.05, wy * 0.05, 1)
            fine = hash2(ix, iy, 5)
            alpha = 255
            if m == M_CLIFF:
                depth = clamp(-(sy - math.sin(a) * PLATEAU_R) / CLIFF_H, -1.0, 0.0) * -1.0
                band = math.sin(sy * 0.21 + fbm(sx * 0.03, sy * 0.06, 4) * 6.0)
                c = mixc(hexc('#6c5548'), hexc('#3c2c2a'), depth)
                c = shade(c, 0.86 + 0.14 * band + 0.1 * (fine - 0.5))
                lit = max(0.0, -(math.cos(a) * lx + math.sin(a) * ly))
                c = shade(c, 0.75 + 0.35 * lit)
                c = mixc(c, hexc('#4a3550'), smooth((depth - 0.35) / 0.65) * 0.8)
                alpha = int(255 * (1.0 - smooth((depth - 0.55) / 0.45)))
            elif m == M_PLATEAU:
                c = mixc(ROCK, DUST, nz)
                g = fbm(wx * 0.03 + 7, wy * 0.03, 9)
                if g > 0.55:
                    c = mixc(c, mixc(GRASS_D, GRASS, fine), clamp((g - 0.55) * 5, 0, 0.85))
                if hash2(int(wx // 6), int(wy // 6), 13) > 0.93:
                    c = shade(c, 0.78)
                edge = smooth((r - PLATEAU_R + 40) / 40)
                c = shade(c, 1.0 - 0.1 * edge)
                c = shade(c, 0.9 + 0.14 * (fine - 0.5))
            elif m == M_FIELD:
                c = shade(TERRA, 0.9 + 0.15 * nz + 0.06 * (fine - 0.5))
            elif m == M_TRACK:
                c = shade(TRACK, 0.88 + 0.2 * nz + 0.14 * (fine - 0.5))
                for lane in (309.0, 330.0):
                    if abs(r - lane) < 1.1:
                        c = mixc(c, hexc('#cdbfa8'), 0.42 * (0.7 + 0.3 * nz))
                if r > TRACK_R - 4:
                    c = shade(c, 0.8)
            elif m == M_CURB:
                c = shade(hexc('#bba68b'), 0.92 + 0.1 * nz)
                if (a * TRACK_R / 16.0) % 1.0 < 0.08:
                    c = shade(c, 0.7)
            elif m in (M_SEAT, M_WALL, M_TREAD, M_DAIS, M_PATH, M_CHEEK):
                base = STONE if m != M_WALL else hexc('#b7a083')
                if m == M_DAIS:
                    base = hexc('#9d8774')
                c = shade(base, 0.9 + 0.16 * nz + 0.08 * (fine - 0.5))
                if m == M_SEAT:
                    k = 0 if r < 404 else 1 if r < 448 else 2
                    r0 = STEP_R[k][0]
                    lip = r - r0
                    if lip < 3:
                        c = shade(c, 1.22)
                    elif lip < 6:
                        c = shade(c, 1.08)
                    elif lip < 8:
                        c = shade(c, 0.84)
                    # assentos: cortes ao longo do degrau
                    if (a * r / 30.0 + k * 0.37) % 1.0 < 0.07:
                        c = shade(c, 0.7)
                    # capim entre os assentos
                    g = fbm(wx * 0.06, wy * 0.06, 21 + k)
                    if g > 0.62 and lip > 8 and hash2(ix, iy, 31) > 0.3:
                        c = mixc(GRASS, hexc('#a3a352'), fine) if hash2(ix // 1, iy // 2, 33) > 0.5 else GRASS_D
                    # sombra que o espelho do degrau de cima faz (fundo do assento, lado do sol)
                    if r > STEP_R[k][1] - 7:
                        c = shade(c, 0.72 + 0.04 * (STEP_R[k][1] - r))
                elif m == M_WALL:
                    if (a * r / 22.0) % 1.0 < 0.06:
                        c = shade(c, 0.74)
                elif m == M_TREAD:
                    c = shade(c, 1.05 - 0.12 * abs(wx) / STAIR_HALF)
                elif m == M_DAIS:
                    # lajes grandes com rejunte, borda de bronze na frente, sombra da pira
                    bx = (wx - DAIS[0]) % 34
                    by = (wy - DAIS[3]) % 30
                    if bx < 1.5 or by < 1.5:
                        c = shade(c, 0.74)
                    c = shade(c, 0.94 + 0.1 * hash2(int((wx - DAIS[0]) // 34), int((wy - DAIS[3]) // 30), 17))
                    if wy > DAIS[1] - 5:
                        c = mixc(c, BRONZE[3], 0.7)
                    if abs(wx - DAIS[0]) < 4 or abs(wx - DAIS[2]) < 4 or wy < DAIS[3] + 4:
                        c = shade(c, 1.12)
                    d = math.hypot((wx - PIRA_AT[0] - 18) * 0.9, (wy - PIRA_AT[1] - 6) * 1.6)
                    c = shade(c, 0.62 + 0.38 * smooth(d / 70.0))
                elif m == M_PATH:
                    bx = (wx + (13 if int(wy // 18) % 2 else 0)) % 26
                    if bx < 1.5 or wy % 18 < 1.5:
                        c = shade(c, 0.72)
                    c = shade(c, 0.94)
                elif m == M_CHEEK:
                    c = shade(c, 1.08)
            else:
                # faces verticais: espelhos, parapeito, frente do estrado, espelhos da escada
                base = STONE_D if m != M_STEPR else hexc('#8a725f')
                if m in (M_RISER, M_WALLF):
                    nxv, nyv = -math.cos(a), -math.sin(a)
                    if m == M_WALLF and r > WALL_R[0] + 4:
                        nxv, nyv = -nxv, -nyv
                else:
                    nxv, nyv = 0.0, 1.0
                lit = max(0.0, nxv * -lx + nyv * -ly) if False else max(0.0, -(nxv * lx + nyv * ly))
                c = shade(base, 0.5 + 0.5 * lit + 0.1 * nz + 0.06 * (fine - 0.5))
                # junta de argamassa no meio do espelho e sombra no pé
                if m == M_RISER and hash2(int(a * 400), 0, 2) > 0.0 and abs(((sy + h) % 7.0) - 3.5) < 0.5:
                    c = shade(c, 0.85)
                if m == M_WALLF and r > WALL_R[0] + 4:
                    c = shade(c, 0.9)
            # sombra comprida dos mastros (o sol baixo vem do oeste-noroeste)
            if m in (M_WALL, M_PLATEAU, M_SEAT):
                for (px0, py0) in poles:
                    vx, vy = wx - px0, wy - py0
                    along = -(vx * lx + vy * ly)
                    if 0 < along < 150:
                        side = abs(vx * ly - vy * lx)
                        if side < 2.4 + along * 0.012:
                            c = shade(c, 0.66 + 0.2 * along / 150.0)
            # luz de fim de tarde: quente no claro, arroxeada no escuro
            lum = (c[0] * 0.3 + c[1] * 0.59 + c[2] * 0.11) / 255.0
            warm = (1.08, 0.97, 0.86)
            c = (c[0] * warm[0], c[1] * warm[1], c[2] * warm[2])
            c = mixc(c, shade(hexc('#4b3a5c'), 1.0), (1.0 - smooth(lum / 0.45)) * 0.25)
            px[ix, iy] = to8(c, alpha)
    pixelize(img, PAL_STONE + PAL_TRACK + PAL_GRASS).save(os.path.join(out_dir, 'stadium.png'))


# ------------------------------------------------------------------ peças (pixel art, 1 texel = 2 px)

BRONZE = [hexc('#24140e'), hexc('#4a2c1a'), hexc('#7a4b26'), hexc('#a46c34'), hexc('#cf9a52'), hexc('#f4d79a')]
PATINA = hexc('#4f7d6a')


def bronze(u, v=0.5):
    """Tom de bronze num cilindro: u 0..1 da esquerda (lado do sol) para a direita."""
    lit = 0.95 - 0.85 * u + 0.55 * math.exp(-((u - 0.26) / 0.08) ** 2) + 0.18 * math.exp(-((u - 0.9) / 0.06) ** 2)
    lit = clamp(lit * (0.85 + 0.25 * v), 0.0, 1.0)
    k = lit * (len(BRONZE) - 1)
    i = int(min(k, len(BRONZE) - 2))
    return mixc(BRONZE[i], BRONZE[i + 1], k - i)


def pira(out_dir, rng):
    """Taça de bronze sobre um pé curto. Âncora: centro da base, no estrado (ver PIRA_* no .gd)."""
    W, H = 90, 80  # texels
    cx = W / 2.0
    base_y = H - 2.0
    rim_y = 24.0       # centro da elipse da borda
    wall = 30.0        # altura da parede de fora da taça
    stem = 12.0        # coluna curta
    rim_a, rim_b = 38.0, 11.0
    back = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    front = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    bp = back.load()
    fp = front.load()
    for y in range(H):
        for x in range(W):
            fx = x + 0.5 - cx
            fy = y + 0.5
            col = None
            target = fp
            # interior da taça (fundo de cinza escura) e metade de trás da borda
            e = (fx / rim_a) ** 2 + ((fy - rim_y) / rim_b) ** 2
            if e <= 1.0:
                lip = (fx / (rim_a - 4.5)) ** 2 + ((fy - rim_y) / (rim_b - 2.6)) ** 2
                if lip > 1.0 and fy < rim_y:
                    u = (fx + rim_a) / (2 * rim_a)
                    col = bronze(u, 1.0)
                    col = mixc(col, BRONZE[5], 0.25 * max(0.0, 1.0 - abs(fy - (rim_y - rim_b + 1.5)) / 1.5))
                    target = bp
                elif lip <= 1.0:
                    depth = clamp(1.0 - lip, 0.0, 1.0)
                    col = mixc(hexc('#3a2a24'), hexc('#1c1210'), depth)
                    if (fy - rim_y) > 2 and hash2(x, y, 3) > 0.6:
                        col = mixc(col, hexc('#6d6058'), 0.35)
                    target = bp
            # parede de fora da taça (abaixo da borda, afunilando) e a borda da frente
            if col is None or (e <= 1.0 and fy >= rim_y):
                if fy >= rim_y:
                    t = (fy - rim_y) / wall
                    half = rim_a * (1.0 - 0.7 * t ** 1.3) if t <= 1.0 else 0.0
                    lipf = (fx / rim_a) ** 2 + ((fy - rim_y) / rim_b) ** 2
                    inner = (fx / (rim_a - 4.5)) ** 2 + ((fy - rim_y) / (rim_b - 2.6)) ** 2
                    if lipf <= 1.0 and inner > 1.0:
                        u = (fx + rim_a) / (2 * rim_a)
                        col = bronze(u, 1.1)
                        if abs(fy - (rim_y + rim_b - 1.5)) < 1.0:
                            col = shade(col, 0.6)
                        target = fp
                    elif t <= 1.0 and abs(fx) <= half and lipf > 1.0:
                        u = (fx + half) / (2 * half)
                        col = bronze(u, 0.75 - 0.25 * t)
                        # frisos e chamas gravadas na taça
                        band = fy - rim_y - rim_b
                        if 3 < band < 5 or 17 < band < 18.5:
                            col = shade(col, 0.72)
                        if 6 < band < 16:
                            wave = math.sin(fx * 0.5 + band * 0.25)
                            if wave > 0.6:
                                col = shade(col, 1.12)
                        if hash2(x, y, 9) > 0.93 and u > 0.55:
                            col = mixc(col, PATINA, 0.5)
                        target = fp
                    else:
                        # pé: coluna curta e base larga
                        if fy >= rim_y + wall - 2:
                            sh = (fy - rim_y - wall + 2)
                            half2 = 10.0 + 3.0 * math.sin(sh / stem * math.pi)
                            if sh >= stem:
                                half2 = 20.0 + (sh - stem) * 2.2
                            if sh >= stem + 4:
                                half2 = 30.0
                            if abs(fx) <= half2 and fy <= base_y:
                                u = (fx + half2) / (2 * half2)
                                col = bronze(u, 0.55)
                                if sh >= stem + 4:
                                    col = mixc(shade(hexc('#8d7a66'), 1.0 - 0.5 * u), col, 0.25)
                                if abs(sh - stem) < 1 or abs(sh - stem - 4) < 1:
                                    col = shade(col, 0.65)
                                target = fp
            if col is not None:
                target[x, y] = to8(col)
    pixelize(back, PAL_BRONZE).save(os.path.join(out_dir, 'pira_back.png'))
    pixelize(front, PAL_BRONZE).save(os.path.join(out_dir, 'pira_front.png'))


# A tocha repousa no primeiro degrau, a leste da entrada sul, deitada ao longo da curva do degrau
# (eixo = tangente do degrau em TORCH_POLAR). Mesmos números de scripts/moltres_stadium.gd.
TORCH_POLAR = 70.0   # graus (0 leste, 90 sul)
TORCH_R = 383.0      # no meio do primeiro degrau (360–404)
TORCH_W, TORCH_H = 60, 40  # texels; o centro da imagem fica no centro da tocha


def torch(out_dir, rng):
    """Tocha de revezamento deitada no degrau, já na orientação da curva: cabo com empunhadura de
    couro, haste de bronze, anel, taça metálica aberta para o lado do pavio. Volume cilíndrico com a
    luz baixa do oeste, sombra de contato, mancha de fuligem e cinza sob a taça, um calço de pedra."""
    a = math.radians(TORCH_POLAR)
    d = (-math.sin(a), math.cos(a))          # eixo: do cabo para a taça (para o lado da entrada)
    nperp = (-d[1], d[0])                    # para cima na tela (o lado do sol)
    if nperp[1] > 0:
        nperp = (-nperp[0], -nperp[1])
    img = Image.new('RGBA', (TORCH_W, TORCH_H), (0, 0, 0, 0))
    px = img.load()
    cx, cy = TORCH_W / 2.0, TORCH_H / 2.0
    LEATHER = (hexc('#2a160d'), hexc('#5a321b'), hexc('#8a5532'))
    sun = (0.8, 0.36)  # a sombra cai para leste-sudeste

    def radius(sp):
        if sp < -34:
            return 5.6        # remate
        if sp < -14:
            return 5.0        # empunhadura
        if sp < 16:
            return 4.0        # haste
        if sp < 20:
            return 6.6        # anel
        if sp <= 36:
            return 5.4 + 5.6 * ((sp - 20) / 16.0) ** 1.4  # taça que se abre
        return 0.0

    def over(c, a_):
        return (c[0], c[1], c[2], a_)

    for ty in range(TORCH_H):
        for tx in range(TORCH_W):
            p = ((tx + 0.5 - cx) * 2.0, (ty + 0.5 - cy) * 2.0)
            col = None
            alpha = 0
            # chão: fuligem sob a taça, cinza acumulada, sombra de contato
            sp0 = p[0] * d[0] + p[1] * d[1]
            wick_ground = (d[0] * 36 + 4, d[1] * 36 + 3)
            dw = math.hypot(p[0] - wick_ground[0], (p[1] - wick_ground[1]) * 1.6)
            if dw < 20:
                k = (1.0 - dw / 20) ** 1.5
                col, alpha = (20, 12, 10), int(150 * k)
            if dw < 9 and hash2(tx, ty, 41) > 0.72:
                g = 150 + int(60 * hash2(tx, ty, 42))
                col, alpha = (g, g - 6, g - 12), 210
            sh = (p[0] - sun[0] * 7.0, p[1] - sun[1] * 7.0)
            ssp = sh[0] * d[0] + sh[1] * d[1]
            sc = sh[0] * nperp[0] + sh[1] * nperp[1]
            rr = radius(ssp)
            if rr > 0 and abs(sc) < rr * 0.95 and -37 < ssp < 37:
                col, alpha = (18, 10, 12), max(alpha, 130)
            # calço de pedra do lado de baixo, perto do cabo
            ck = (-d[0] * 20 - nperp[0] * 7, -d[1] * 20 - nperp[1] * 7 + 2)
            if math.hypot(p[0] - ck[0], (p[1] - ck[1]) * 1.3) < 4.2:
                lit_k = 1.0 if (p[1] - ck[1]) < -0.5 else 0.7
                col, alpha = shade(hexc('#8f8173'), lit_k), 255
            # o corpo: cilindro deitado; o eixo fica erguido (a tocha toca o degrau por baixo)
            q = (p[0], p[1] + 6.0)
            sp = q[0] * d[0] + q[1] * d[1]
            r = radius(sp)
            c = q[0] * nperp[0] + q[1] * nperp[1]
            if r > 0 and abs(c) <= r and -36.5 <= sp <= 36.5:
                u = c / r  # 1 = lado do sol (alto), -1 = embaixo, na sombra
                lit = 0.45 + 0.4 * u + 0.4 * math.exp(-((u - 0.45) / 0.2) ** 2) - 0.2 * max(0.0, -u - 0.5)
                band = 3 if lit > 0.95 else 2 if lit > 0.62 else 1 if lit > 0.3 else 0
                if -34 <= sp < -14:
                    base = [LEATHER[0], LEATHER[1], mixc(LEATHER[1], LEATHER[2], 0.5), LEATHER[2]][band]
                    if (sp * 0.9 + c * 0.8) % 6.0 < 1.6:
                        base = shade(base, 0.6)  # a tira de couro enrolada
                    col = base
                else:
                    col = [BRONZE[1], BRONZE[2], BRONZE[3], BRONZE[4]][band]
                    if band == 3 and abs(u - 0.45) < 0.12:
                        col = BRONZE[5]
                    if 16 <= sp < 20 or sp < -34:
                        col = shade(col, 1.1)
                alpha = 255
                # a boca da taça vira para a entrada e um pouco para a câmera: elipse escura com
                # cinza, aro claro em volta
                if sp > 31.0:
                    e = ((sp - 34.4) / 3.6) ** 2 + (c / (r * 0.84)) ** 2
                    if e <= 1.0:
                        col = mixc(hexc('#1a100c'), hexc('#3d2f29'), 0.3 + 0.3 * hash2(tx, ty, 9))
                    elif e <= 1.9:
                        col = BRONZE[4] if u > -0.2 else BRONZE[3]
            if col is not None and alpha > 0:
                px[tx, ty] = to8(col, alpha)
    pixelize(img, PAL_BRONZE + PAL_TRACK[2:]).save(os.path.join(out_dir, 'torch.png'))


def pole(out_dir, rng):
    """Mastro de ferro escurecido com remate e argola."""
    W, H = 12, 60
    img = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    p = img.load()
    cx = W / 2.0
    iron = [hexc('#1d1a1c'), hexc('#3a3436'), hexc('#6b5f5a'), hexc('#a89282'), hexc('#d9c3a7')]
    for y in range(H):
        for x in range(W):
            fx = x + 0.5 - cx
            fy = y + 0.5
            col = None
            if fy > 5 and abs(fx) <= 1.6:
                u = (fx + 1.6) / 3.2
                k = clamp(0.95 - 0.9 * u + 0.5 * math.exp(-((u - 0.3) / 0.15) ** 2), 0, 1) * 4
                i = int(min(k, 3))
                col = mixc(iron[i], iron[i + 1], k - i)
            if fy <= 5.5 and (fx ** 2 + (fy - 3.2) ** 2) <= 6.5:
                u = (fx + 2.5) / 5.0
                col = bronze(u, 1.0)
            if fy > H - 4 and abs(fx) <= 3.2:
                col = mixc(hexc('#5d5048'), hexc('#2a2422'), (fx + 3.2) / 6.4)
            # argola presa logo abaixo do topo
            d = math.hypot(fx - 2.6, fy - 11.5)
            if 1.6 < d < 2.8:
                col = bronze(clamp((fx - 0.5) / 4.5, 0, 1), 0.9)
            if col is not None:
                p[x, y] = to8(col)
    pixelize(img, PAL_BRONZE).save(os.path.join(out_dir, 'pole.png'))


def pennant(out_dir, rng):
    """Bandeirola índigo desbotada: faixa clara junto ao mastro, pano liso que clareia para a ponta
    (sol), barra escura e ponta esfiapada (u ao longo do comprimento)."""
    W, H = 30, 14
    img = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    p = img.load()
    for x in range(W):
        for y in range(H):
            u = (x + 0.5) / W
            half = (1.0 - u) * H * 0.5 + 0.6
            d = abs(y + 0.5 - H * 0.5)
            if d > half:
                continue
            if u > 0.86 and hash2(x, y, 4) > 0.55:
                continue
            col = mixc(hexc('#3c3f7c'), hexc('#5c5d8e'), fbm(x * 0.3, y * 0.3, 2) * 0.6 + u * 0.4)
            if x < 3:
                col = hexc('#cdbf9e') if x < 2 else hexc('#8f845f')
            if d > half - 0.9 and x >= 3:
                col = shade(col, 0.72)
            p[x, y] = to8(col)
    pixelize(img, PAL_CLOTH).save(os.path.join(out_dir, 'pennant.png'))


LEAF_MASKS = [
    # carvalho (lobado)
    [
        "....##....",
        "...####...",
        "..######..",
        ".#######..",
        "..######..",
        ".########.",
        "..######..",
        "...####...",
        "....##....",
        "....#.....",
    ],
    # oval pontuda com cabinho
    [
        ".....#....",
        "....###...",
        "...#####..",
        "...#####..",
        "..######..",
        "..#####...",
        "..#####...",
        "...###....",
        "...#......",
        "..#.......",
    ],
    # bordo (cinco pontas)
    [
        "....#.....",
        ".#..#..#..",
        ".##.#.##..",
        "..#####...",
        "#########.",
        ".#######..",
        "..#####...",
        "...###....",
        "....#.....",
        "....#.....",
    ],
]


def leaves(out_dir, rng):
    """Folhas secas para a rajada: três silhuetas reconhecíveis, nervura central, tons de outono."""
    S = 10
    img = Image.new('RGBA', (S * 3, S), (0, 0, 0, 0))
    p = img.load()
    tones = [(hexc('#8a5a2b'), hexc('#c48a46')), (hexc('#7a3e1f'), hexc('#b55d2c')), (hexc('#8c6a26'), hexc('#d1a547'))]
    for k, mask in enumerate(LEAF_MASKS):
        dark, light = tones[k]
        for y, row in enumerate(mask):
            for x, ch in enumerate(row):
                if ch != '#':
                    continue
                col = mixc(light, dark, clamp((x + y) / 16.0, 0, 1))
                # nervura central e contorno mais escuro
                if x == 4 and k != 1 or (k == 1 and abs(x - (6 - y * 0.45)) < 0.6):
                    col = shade(col, 0.7)
                left = x == 0 or row[x - 1] != '#'
                right = x == len(row) - 1 or row[x + 1] != '#'
                if left or right:
                    col = shade(col, 0.82)
                p[k * S + x, y] = to8(col)
    pixelize(img, PAL_LEAF, 0.0).save(os.path.join(out_dir, 'leaves.png'))


PUFF_FRAMES = 6
BAYER4 = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]


def puff(out_dir, rng):
    """Lufadas (12 e 24 texels de lado): (raio, raio do miolo cheio, cobertura do pontilhado fora do
    miolo) por quadro, em fração do meio lado."""
    frames = [(0.43, 0.43, 1.0), (0.75, 0.75, 1.0), (0.95, 0.7, 0.5), (0.95, 0.5, 0.3), (0.85, 0.3, 0.2), (0.7, 0.0, 0.12)]
    for name, side in (('puff', 12), ('puff_big', 24)):
        half = side / 2.0
        img = Image.new('RGBA', (side * PUFF_FRAMES, side), (0, 0, 0, 0))
        p = img.load()
        for k, (rad, core, cover) in enumerate(frames):
            for y in range(side):
                for x in range(side):
                    # contorno torto (lobos), para não parecer um disco perfeito
                    dx, dy = x + 0.5 - half, y + 0.5 - half
                    a = math.atan2(dy, dx)
                    d = (math.hypot(dx, dy) - 0.5 * math.sin(a * 3.0 + k * 1.3) - 0.3 * math.sin(a * 5.0 + 1.0)) / half
                    if d > rad:
                        continue
                    # beirada: xadrez enquanto está cheia; depois, grãos soltos (hash) que rareiam
                    grain = (BAYER4[y & 3][x & 3] + 0.5) / 16.0 if cover >= 0.5 else hash2(x, y, 11 + k)
                    if d <= core or grain < cover:
                        p[k * side + x, y] = (255, 255, 255, 255)
        img.save(os.path.join(out_dir, name + '.png'))


# ------------------------------------------------------------------ main

PARTS = ['mosaic', 'stadium', 'pira', 'torch', 'pole', 'pennant', 'leaves', 'puff']


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--out', default=os.path.join(os.path.dirname(__file__), '..', 'assets', 'arena', 'moltres'))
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
