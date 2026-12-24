"""Retratos dos líderes de ginásio de Johto, do ancião Li e do Red: pixel art original, desenhada em código (só PIL, sem
referência baixada nem copiada). Grade de 145 x 256 ampliada em nearest por 4 (580 x 1024, o tamanho do koga.png). O estojo de
insígnias (badge_case_ui._draw_art) mostra só as 122 linhas de cima da grade; a entrada do ginásio, o corpo inteiro.

    python3 tools/paint_johto_leaders.py [nome ...] [--out PASTA]   grava os retratos (padrão assets/trainers/)
    python3 tools/paint_johto_leaders.py --sheet                    e monta as pranchas docs/johto/lideres*.png

Como desenha: cada peça é uma curva fechada rasterizada na grade; o volume sai de uma altura inflada da própria máscara,
iluminada do alto à esquerda e quantizada nos 5 tons do material. Dobras, mechas e sombras projetadas somam ou tiram tons
inteiros, então nenhuma cor sai da paleta. O contorno é a tinta escura do material de cima.
"""
import math, os, sys
from PIL import Image, ImageDraw
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
W, H, K = 145, 256, 4
SS = 8  # subamostras por pixel na rasterização
INK = -1


def ramp(s):
    """Paleta: tinta do contorno e 5 tons, do mais escuro ao mais claro."""
    return [tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) for h in s.split()]


# ------------------------------------------------------------------ geometria

def spline(pts, closed=True, step=0.12):
    """Catmull-Rom pelos pontos; (x, y, 1) é canto vivo."""
    n = len(pts)
    out = []
    for i in range(n if closed else n - 1):
        p1, p2 = pts[i], pts[(i + 1) % n]
        p0 = pts[i - 1] if (closed or i > 0) else p1
        p3 = pts[(i + 2) % n] if (closed or i + 2 < n) else p2
        if len(p1) > 2: p0 = p1
        if len(p2) > 2: p3 = p2
        t = 0.0
        while t < 1.0:
            a, b = t * t, t * t * t
            out.append(tuple(0.5 * (2 * p1[k] + (p2[k] - p0[k]) * t + (2 * p0[k] - 5 * p1[k] + 4 * p2[k] - p3[k]) * a
                                    + (3 * p1[k] - p0[k] - 3 * p2[k] + p3[k]) * b) for k in (0, 1)))
            t += step
    if not closed: out.append(tuple(pts[-1][:2]))
    return out


OFF = [0, 0]  # deslocamento das peças seguintes (para mover a cabeça inteira sem refazer os números)


def raster(draw):
    im = Image.new('L', (W * SS, H * SS))
    draw(ImageDraw.Draw(im))
    if OFF != [0, 0]:
        moved = Image.new('L', im.size); moved.paste(im, (OFF[0] * SS, OFF[1] * SS)); im = moved
    px = im.resize((W, H), Image.BOX).tobytes()
    return {i for i in range(W * H) if px[i] >= 128}


def poly(pts):
    s = [(x * SS, y * SS) for x, y in spline(pts)]
    return raster(lambda d: d.polygon(s, fill=255))


def limb(pts):
    """Membro: linha central com largura (x, y, largura)."""
    step = min(0.05, 0.8 / max(math.dist(a[:2], b[:2]) for a, b in zip(pts, pts[1:])))
    mid = spline([p[:2] for p in pts], False, step)
    wid = spline([(p[2], 0) for p in pts], False, step)

    def go(d):
        for i, (x, y) in enumerate(mid):
            r = max(0.62, wid[min(i, len(wid) - 1)][0] * 0.5)  # abaixo disso o traço sai pontilhado
            d.ellipse([(x - r) * SS, (y - r) * SS, (x + r) * SS, (y + r) * SS], fill=255)
    return raster(go)


def ell(cx, cy, rx, ry):
    return raster(lambda d: d.ellipse([(cx - rx) * SS, (cy - ry) * SS, (cx + rx) * SS, (cy + ry) * SS], fill=255))


def path(pts):
    """Linha de 1 px sem cotovelos dobrados."""
    out = []
    for x, y in spline(pts, False, 0.02):
        q = (math.floor(x) + OFF[0], math.floor(y) + OFF[1])
        if not out or out[-1] != q: out.append(q)
    i = 1
    while i < len(out) - 1:
        a, b, c = out[i - 1], out[i], out[i + 1]
        if abs(a[0] - c[0]) == 1 and abs(a[1] - c[1]) == 1: out.pop(i)
        else: i += 1
    return [y * W + x for x, y in out if 0 <= x < W and 0 <= y < H]


def shifted(m, dx, dy):
    return {i + dx + dy * W for i in m if 0 <= i % W + dx < W and 0 <= i // W + dy < H}


def ring(m):
    out = set()
    for i in m:
        x = i % W
        if x > 0: out.add(i - 1)
        if x < W - 1: out.add(i + 1)
        if i >= W: out.add(i - W)
        if i < W * (H - 1): out.add(i + W)
    return out - m


def place(pts, ox, oy, ang=0.0, flip=False, k=1.0):
    c, s = math.cos(math.radians(ang)), math.sin(math.radians(ang))
    out = []
    for p in pts:
        x, y = p[0] * k * (-1 if flip else 1), p[1] * k
        out.append((ox + x * c - y * s, oy + x * s + y * c) + tuple(p[2:]))
    return out


# ------------------------------------------------------------------ tela

class Art:
    def __init__(s, pals):
        s.pals = {k: ramp(v) for k, v in pals.items()}
        s.px = {}   # índice -> (material, tom)
        s.last = set()

    def part(s, mask, pal, soft=4, gain=1.0, base=2.0, line=True, cast=None, clip=None, lo=0, hi=4, gy=0.0):
        """Peça: contorno, volume e, com cast=(dx, dy), a sombra que ela joga no que está embaixo."""
        if clip is not None: mask = mask & clip
        if not mask: return mask
        if cast:
            for i in shifted(mask, *cast) - mask: s.tone(i, -1)
        if line:
            for i in ring(mask): s.px[i] = (line if isinstance(line, str) else pal, INK)
        x0, x1 = min(i % W for i in mask) - 1, max(i % W for i in mask) + 1
        y0, y1 = min(i // W for i in mask) - 1, max(i // W for i in mask) + 1
        w, h = x1 - x0 + 1 + 2 * soft, y1 - y0 + 1 + 2 * soft
        f = [0.0] * (w * h)
        for i in mask: f[(i // W - y0 + soft) * w + i % W - x0 + soft] = 1.0
        for _ in range(2): f = blur(f, w, h, soft)
        t = {}
        for i in mask:
            j = (i // W - y0 + soft) * w + i % W - x0 + soft
            gx, gyy = f[j + 1] - f[j - 1], f[j + w] - f[j - w]
            v = base + (gx * 0.75 + gyy * 0.65) * soft * 2.2 * gain + gy * ((i // W - y0) / max(1, y1 - y0) - 0.5)
            t[i] = max(lo, min(hi, int(math.floor(v + 0.5))))
        for i in sorted(mask):  # pixel órfão toma o tom do vizinho
            near = [t[j] for j in (i - 1, i + 1, i - W, i + W) if j in t]
            if near and t[i] not in near: t[i] = max(set(near), key=lambda q: (near.count(q), -q))
        for i in mask: s.px[i] = (pal, t[i])
        s.last = mask
        return mask

    def tone(s, i, d):
        p = s.px.get(i)
        if p and p[1] != INK: s.px[i] = (p[0], max(0, min(4, p[1] + d)))

    def shade(s, mask, d, clip=None):
        for i in mask & (s.last if clip is None else clip): s.tone(i, d)

    def fold(s, pts, d=-1, clip=None):
        """Dobra: traço de largura variável que soma d tons, dentro da última peça."""
        s.shade(limb(pts), d, clip)

    def join(s, mask, pal):
        """Apaga o contorno interno na emenda de duas peças do mesmo material (ombro, quadril)."""
        todo = {i for i in mask if s.px.get(i) == (pal, INK) and all(j in s.px for j in (i - 1, i + 1, i - W, i + W))}
        for _ in range(3):
            for i in sorted(todo):
                near = [s.px[j][1] for j in (i - 1, i + 1, i - W, i + W) if s.px[j][0] == pal and j not in todo]
                if near: s.px[i] = (pal, sorted(near)[len(near) // 2]); todo.discard(i)

    def ink(s, pts, pal=None, tone=INK, clip=None):
        """Traço de 1 px dentro da última peça (clip=False: em qualquer lugar)."""
        c = s.last if clip is None else clip
        for i in path(pts):
            if c is False or i in c: s.px[i] = (pal or s.px[i][0], tone)

    def fill(s, mask, pal, tone, clip=None):
        for i in mask & (s.last if clip is None else clip): s.px[i] = (pal, tone)

    def stamp(s, x, y, rows, key, flip=False):
        x, y = x + OFF[0], y + OFF[1]
        for j, r in enumerate(rows):
            for i, k in enumerate(r[::-1] if flip else r):
                if k in key: s.px[(y + j) * W + x + i] = key[k]

    def image(s):
        im = Image.new('RGBA', (W, H))
        for i, (p, t) in s.px.items():
            c = s.pals[p][t + 1]
            if t == INK:
                x, y = i % W, i // W
                edge = any((y + b) * W + x + a not in s.px for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)))
                if edge: c = tuple(int(v * 0.72) for v in c)
            im.putpixel((i % W, i // W), c + (255,))
        return im


def blur(f, w, h, r):
    n = 2 * r + 1
    g = [0.0] * (w * h)
    for y in range(h):
        o = y * w
        acc = sum(f[o:o + r])
        for x in range(w):
            if x + r < w: acc += f[o + x + r]
            if x - r - 1 >= 0: acc -= f[o + x - r - 1]
            g[o + x] = acc / n
    f = [0.0] * (w * h)
    for x in range(w):
        acc = sum(g[x + y * w] for y in range(r))
        for y in range(h):
            if y + r < h: acc += g[x + (y + r) * w]
            if y - r - 1 >= 0: acc -= g[x + (y - r - 1) * w]
            f[x + y * w] = acc / n
    return f


# ------------------------------------------------------------------ anatomia comum

SKIN = '5a2a2c a8604e cf8a68 ecb48c f9d2ac ffe8cc'
SKIN_PALE = '5c3340 b0787a d8a090 f2cbb0 fce2cc fff2e2'
SKIN_TAN = '4c2018 8c4a34 b87048 d99a68 efba86 fbd8a8'
EYE = '1c1420 8890a8 c4cad8 f2f4f8 ffffff ffffff'


def face(c, cx, cy, turn=0.0, jaw=(13, 13, 10, 3.5, 17), skin='skin', top=-19, ears=(1, 1), ear_y=2):
    """Cabeça: (têmpora, maçã, mandíbula, queixo, altura do queixo) em px a partir da linha dos olhos."""
    te, ch, ja, ck, hy = jaw
    s = turn * 2.0
    for side in (-1, 1):
        if ears[(side + 1) // 2]:
            ex = cx + side * (te + 0.8) - turn * 1.5
            c.part(poly([(ex - side * 2, cy + ear_y - 5), (ex + side * 2, cy + ear_y - 5), (ex + side * 2.6, cy + ear_y), (ex + side * .6, cy + ear_y + 5), (ex - side * 2, cy + ear_y + 5)]), skin, 2)
            c.ink([(ex + side * .9, cy + ear_y - 3), (ex + side * .4, cy + ear_y + 2)], skin, 1)
    r = 4 if top < -22 else 2  # calva alta: o crânio arredonda mais
    m = poly([(cx, cy + top), (cx + te - r, cy + top + 5), (cx + te, cy - 5 - r), (cx + ch, cy + 3), (cx + ja + s * .5, cy + hy - 6),
              (cx + ck + s, cy + hy), (cx - ck + s, cy + hy), (cx - ja + s * .5, cy + hy - 6), (cx - ch, cy + 3), (cx - te, cy - 5 - r), (cx - te + r, cy + top + 5)])
    c.part(m, skin, 5, 0.75, 2.75, cast=(1, 4), hi=3, lo=1)
    return m


HAND = {
    'fist': [[(-4, -1), (3.5, -1), (5.5, 3), (5, 9), (0, 10.5), (-5, 9), (-5.5, 3)]],
    'relax': [[(-3.5, -1), (3, -1), (5, 4), (4.5, 10), (2.5, 15), (-1.5, 15.5), (-4, 10), (-4.5, 4)]],
    'flat': [[(-3.5, -1), (3.5, -1), (5, 5), (4, 11), (2.5, 18), (-1.5, 19), (-4, 11), (-5, 5)]],
}


def hand(c, x, y, ang, kind='fist', flip=False, k=1.0, skin='skin', cast=(1, 2)):
    """Punho em (x, y); os dedos apontam para +y girado de ang graus."""
    P = lambda pts: place(pts, x, y, ang, flip, k)
    L = lambda pts: [(a, b, w) for (a, b), w in zip(place([p[:2] for p in pts], x, y, ang, flip, k), [p[2] * k for p in pts])]
    if kind == 'open':
        for f in ([(-3, 6, 3.4), (-6.5, 11, 3), (-8, 15.5, 2.4)], [(-1, 7, 3.4), (-2, 14, 3.2), (-2.4, 19, 2.4)],
                  [(1.5, 7, 3.4), (2.2, 13.5, 3.2), (3, 18, 2.4)], [(3.4, 6, 3.2), (6, 11, 2.8), (7.6, 14.6, 2.2)]):
            c.part(limb(L(f)), skin, 2, .8, 2.6)
        c.part(poly(P([(-3.5, -1), (3.5, -1), (5, 4), (4, 9), (-4, 9), (-5, 4)])), skin, 3, .8, 2.6, cast=cast)
        c.part(limb(L([(4, 2, 4), (8, 4, 3.4), (11, 8, 2.6)])), skin, 2, .8, 2.6)
        return
    m = c.part(poly(P(HAND[kind][0])), skin, 3, .9, 2.5, cast=cast)
    if kind == 'fist':
        for a in (-2.4, 0.4, 3): c.ink(P([(a, 5), (a - .3, 10.5)]), skin, INK, m)
        c.part(limb(L([(-4, 2, 3.6), (-2, 5, 3.6), (2, 5.5, 3)])), skin, 2, .8, 2.6)
    elif kind == 'relax':
        for a in (-1.4, 1.4): c.ink(P([(a * .9, 9), (a * .7, 15)]), skin, INK, m)
        c.part(limb(L([(4, 2, 3.6), (5.6, 6.5, 3.2), (4.6, 10.5, 2.4)])), skin, 2, .8, 2.6)
    else:
        for a in (-1.6, 1.4): c.ink(P([(a, 9), (a * .6, 18)]), skin, 0, m)
        c.part(limb(L([(4, 1, 3.4), (6, 6, 3), (5.4, 10, 2.4)])), skin, 2, .8, 2.6)


def ball(c, x, y, r):
    m = c.part(ell(x, y, r, r), 'ball', 3, 1.0, 2.3)
    low = {i for i in m if i // W >= y + (i % W - x) * .15}
    for i in low: c.px[i] = ('white', max(1, c.px[i][1]))
    c.ink([(x - r, y - 1), (x, y), (x + r, y + 1)], 'white', INK, m)
    c.fill(ell(x, y, 2, 2), 'white', INK, m)
    c.fill(ell(x, y, 1, 1), 'white', 4, m)


EYES = {
    'girl': ['..KKKKK.', '.KKKKKKK', 'KKWDDDDK', 'K.WDDPDW', '..WDPPDW', '..WIPPIW', '..wIiiIw', '...iiii.', '...sSSs.'],
    'boy': ['..KKKKK.', '.KKKKKKK', '.KWDDDDK', '..WDPPDW', '..WDPPDW', '..WIiiIw', '...iiii.', '...sSSs.'],
    'keen': ['KK......', '.KKKKKK.', '.KDDDKKK', '..WDPDWK', '..wIPIWw', '...IiI..', '...SSSs.'],
    'wink': ['........', '........', '........', '..KKKK..', '.KKKKKK.', 'KK....KK', '........'],
    'calm': ['........', '.KKKKKK.', 'KKDDDDKK', '..DDPDWK', '..WIPIW.', '...iii..', '...SSSs.'],
    'old': ['........', '.SSSSS..', 'KKKKKKK.', '.KDPDWKK', '..SSSS..', '.s...s..'],
    'shut': ['........', '........', 'K.......', 'KK...KK.', '.KKKKK..', '..SSS...'],
}


def eyes(c, cx, cy, kind, gap=2, lash='hair', kinds=None, dx=(0, 0), glint=True, skin='skin'):
    """Par de olhos: cy é a linha do topo do desenho; `gap` é a meia distância entre eles. O brilho fica do lado da luz."""
    key = {'K': (lash, INK), 'W': ('eye', 3), 'w': ('eye', 1), 'D': ('iris', 0), 'P': ('iris', INK), 'I': ('iris', 2), 'i': ('iris', 3),
           'S': (skin, 1), 's': (skin, 2)}
    for side in (0, 1):
        k = (kinds or (kind, kind))[side]
        x = cx - gap - 8 + dx[0] if side == 0 else cx + gap + dx[1]
        c.stamp(x, cy, EYES[k], key, side == 1)
        if glint and k in ('girl', 'boy', 'keen', 'calm'):
            y = cy + (2 if k != 'keen' else 3) + OFF[1]
            x += OFF[0] + (1 if side and k in ('girl', 'boy') else 3)
            c.px[y * W + x] = ('eye', 4)
            if k in ('girl', 'boy'): c.px[y * W + x + 1] = c.px[(y + 1) * W + x] = ('eye', 4)


def nose(c, x, y, side=1):
    x, y = x + OFF[0], y + OFF[1]
    c.px[y * W + x] = ('skin', 0); c.px[(y + 1) * W + x + side] = ('skin', 1); c.px[(y - 2) * W + x - side] = ('skin', 4)


BALL = '4a1020 8c1c30 bc2c38 e04848 f47868 ffc0b0'
WHITE = '3c3c58 7c80a4 a8aec8 d4d8e6 f0f2f8 ffffff'


# ------------------------------------------------------------------ retratos

def falkner():
    c = Art({'skin': SKIN, 'eye': EYE, 'hair': '14204c 1e3a78 2c56a4 3e78cc 66a4ea a8d4fc', 'robe': '2c3c6c 6484b4 8cacd2 b8d2ea dcecf8 ffffff',
             'navy': '10142e 1c2450 283672 3a4c94 5670b8 86a0dc', 'iris': '101c40 24509c 3c80d0 70b8f0 b8e4ff ffffff', 'cord': '4a2c10 94602c c88c40 ecbc60 fcdc90 fff4c8',
             'wrap': '4c3a3c 94806c bca688 dccaa8 f0e4c8 fffaea', 'white': WHITE, 'sole': '2c1410 5c3420 845030 a86c40 c89058 e4b880'})
    # hakama
    for x, f in ((58, 0), (100, 1)):
        c.part(poly(place([(-8, 234), (7, 233), (9, 241), (13, 246), (-9, 246), (-10, 240)], x, 0, 0, not f)), 'white', 3)
        c.part(poly(place([(-10, 246, 1), (14, 246, 1), (13, 250, 1), (-10, 250, 1)], x, 0, 0, not f)), 'sole', 2)
        c.ink(place([(3, 236), (9, 243)], x, 0, 0, not f), 'navy', 1, False)
    c.part(poly([(68, 112, 1), (96, 112, 1), (102, 150), (111, 192), (121, 231, 1), (104, 239), (82, 237, 1), (78, 200), (72, 150)]), 'navy', 7, 1.1, 2)
    for a in ([(86, 118, 1), (92, 160, 3), (100, 236, 6)], [(94, 118, 1), (103, 160, 3), (113, 233, 5)], [(79, 130, 1), (82, 180, 3), (86, 237, 5)]):
        c.fold(a, -1); c.fold([(x - 3, y, w * .5) for x, y, w in a], 1)
    c.part(poly([(54, 112, 1), (80, 112, 1), (81, 150), (79, 200), (77, 238, 1), (56, 241), (33, 234, 1), (42, 190), (49, 150)]), 'navy', 7, 1.1, 2.1, cast=(4, 1))
    for a in ([(62, 118, 1), (57, 160, 3), (47, 237, 6)], [(70, 118, 1), (68, 165, 3), (61, 239, 6)], [(77, 120, 1), (76, 170, 3), (72, 239, 4)]):
        c.fold(a, -1); c.fold([(x - 3, y, w * .5) for x, y, w in a], 1)
    # braço direito dele (à esquerda na tela) erguido: pouso de falcoeiro, manga aberta como asa
    c.part(limb([(24, 60, 7), (27, 66, 8.5), (34, 74, 10)]), 'wrap', 3)
    for q in (0, 1, 2): c.ink([(21 + q * 4, 66 + q * 4), (26 + q * 4, 64 + q * 3), (30 + q * 4, 60 + q * 4)], 'wrap', 0)
    hand(c, 24, 61, 168, 'fist')
    # costas da manga (forro escuro)
    c.part(poly([(28, 70, 1), (40, 66), (52, 72), (52, 112), (38, 122, 1), (30, 100)]), 'navy', 5, .8, 1.2)
    hand(c, 109, 124, -4, 'relax')
    # outro braço: manga caída, mão no quadril dentro da faixa
    c.part(poly([(90, 62), (103, 66), (112, 82), (121, 104), (118, 122, 1), (104, 128), (98, 118, 1), (97, 98), (90, 84)]), 'robe', 6, 1.1, 2, cast=(0, 3))
    c.fold([(108, 84, 1), (106, 100, 4), (101, 118, 2)]); c.fold([(114, 98, 1), (112, 110, 3), (108, 122, 1)])
    c.part(poly([(97, 117, 1), (104, 127), (118, 121, 1), (118.6, 125, 1), (104, 132), (96, 121, 1)]), 'navy', 2)
    # tronco
    body = c.part(poly([(66, 55), (84, 55), (98, 61), (102, 74), (97, 94), (96, 114, 1), (54, 114, 1), (54, 94), (50, 74), (54, 61)]), 'robe', 7, 1.0, 2.3)
    c.fold([(92, 72, 1), (88, 88, 5), (80, 104, 2)]); c.fold([(58, 80, 1), (62, 94, 4), (72, 106, 2)]); c.fold([(95, 84, 1), (92, 100, 4), (90, 112, 2)])
    c.fold([(60, 70, 2), (64, 84, 3), (70, 92, 1)], 1)
    # pescoço e golas cruzadas
    c.part(poly([(68, 46, 1), (82, 46, 1), (83, 56), (87, 60), (77, 72, 1), (65, 60), (67, 56)]), 'skin', 4, .8, 2.2, line=False)
    c.ink([(76, 60), (75, 66)], 'skin', 1)
    c.part(poly([(63, 55, 1), (68, 54, 1), (82, 82), (90, 112, 1), (81, 112, 1), (74, 86)]), 'navy', 3, clip=body | c.last)
    c.part(poly([(82, 54, 1), (88, 55, 1), (80, 76), (62, 112, 1), (55, 108, 1), (70, 80)]), 'navy', 3, 1, 2.4, clip=body | c.last, cast=(2, 1))
    c.ink([(83, 57), (74, 76), (59, 107)], 'white', 2)
    # obi e cordão
    c.part(poly([(53, 107, 1), (75, 110), (97, 107, 1), (98, 118, 1), (75, 121), (52, 118, 1)]), 'cord', 4, .8, 2.2, cast=(0, 3))
    c.ink([(53, 112), (75, 115), (97, 112)], 'cord', 0)
    c.part(limb([(80, 116, 5), (84, 126, 4), (83, 138, 5)]), 'cord', 2); c.part(limb([(78, 116, 5), (75, 125, 4), (73, 133, 5)]), 'cord', 2)
    c.part(ell(79, 115, 4.5, 4), 'cord', 2)
    # manga erguida por cima
    sl = c.part(poly([(62, 58), (52, 60), (42, 66), (31, 66, 1), (29, 76), (28, 96), (31, 116, 1), (42, 112), (52, 98), (60, 88), (66, 72)]), 'robe', 6, 1.1, 2.3, cast=(3, 3))
    c.fold([(56, 68, 1), (46, 82, 5), (36, 108, 3)]); c.fold([(60, 74, 1), (54, 88, 4), (46, 104, 2)]); c.fold([(46, 68, 1), (38, 78, 4), (33, 92, 1)]); c.fold([(52, 65, 1), (44, 76, 2), (38, 90, 1)], 1)
    c.part(poly([(33, 65, 1), (29, 65, 1), (26.5, 78), (25.5, 96), (28.5, 118, 1), (33, 116, 1), (31, 96), (31, 78)]), 'navy', 2, 1, 2.3)
    # cabelo de trás
    c.part(poly([(60, 18), (75, 8), (92, 16), (97, 30), (101, 40, 1), (95, 40), (97, 50, 1), (90, 48), (86, 54, 1), (66, 52, 1), (60, 48), (56, 52, 1), (57, 40)]), 'hair', 5, .8, 1)
    face(c, 76, 34, -.6, ears=(0, 1))
    # olho visível, sobrancelha, nariz e boca
    eyes(c, 74, 29, 'keen')
    c.ink([(75, 27), (80, 24), (87, 24)], 'hair', INK, False); c.ink([(76, 27), (81, 25)], 'hair', INK, False)
    c.ink([(71, 36), (70, 41), (72, 42)], 'skin', 0, False)
    c.ink([(70, 46), (74, 46), (78, 45)], 'skin', INK, False); c.ink([(72, 48), (75, 48)], 'skin', 1, False)
    # franja: cobre o olho da esquerda
    fr = c.part(poly([(87, 9), (74, 5), (61, 10), (55, 21), (55, 34), (59, 47, 1), (61, 41), (66, 49, 1), (68, 42), (73, 41, 1), (73, 33), (77, 25), (84, 20), (89, 26), (91, 38, 1), (95, 31), (97, 40, 1), (100, 30), (107, 28, 1), (101, 22), (109, 15, 1), (99, 14), (102, 5, 1), (92, 8), (90, 2, 1), (83, 6), (75, 2, 1), (74, 6), (63, 5, 1)]), 'hair', 5, 1.1, 2.3, cast=(1, 2))
    for a in ([(84, 12), (72, 18), (64, 30), (61, 40)], [(86, 14), (76, 22), (70, 34), (67, 46)], [(80, 9), (66, 15), (59, 28), (58, 42)], [(88, 14), (93, 24), (95, 32)]):
        c.ink(a, 'hair', 0)
    c.fold([(60, 22, 1), (66, 18, 4), (74, 16, 1)], 1); c.fold([(59, 24, 1), (64, 21, 2.4), (70, 18, 1)], 1); c.fold([(90, 17, 1), (92, 22, 3), (94, 27, 1)], 1)
    return c


def chuck():
    c = Art({'skin': SKIN_TAN, 'eye': EYE, 'hair': '241010 3c1c18 5c2e22 7e4630 a06844 cc9868', 'gi': '3a3a5c 8088ac acb4cc d6dae8 f2f4f8 ffffff',
             'belt': '08080e 16161f 24242f 363646 50506a 8080a0', 'white': WHITE, 'wrap': '4a3438 9a8478 c4b09c e2d4bc f6eed8 ffffff'})
    # pés descalços, base aberta
    for x, f in ((34, 1), (112, 0)):
        c.part(poly(place([(-6, 230), (6, 230), (9, 239), (17, 246), (12, 250), (-7, 249), (-9, 241)], x, 0, 0, f == 1)), 'skin', 4)
        for q in (8, 11, 14): c.ink(place([(q, 245), (q - .5, 249)], x, 0, 0, f == 1), 'skin', INK)
    # calças de luta
    c.part(poly([(72, 122, 1), (108, 118, 1), (114, 150), (121, 186), (127, 226, 1), (113, 233), (97, 230, 1), (92, 196), (82, 164), (72, 150, 1)]), 'gi', 8, 1.1, 2)
    for a in ([(104, 130, 1), (108, 160, 5), (112, 190, 2)], [(90, 168, 1), (102, 180, 5), (117, 182, 2)], [(98, 200, 1), (108, 214, 5), (120, 222, 2)], [(82, 140, 1), (92, 156, 5), (100, 170, 1)]): c.fold(a)
    c.fold([(96, 134, 1), (100, 156, 4), (102, 170, 1)], 1)
    c.part(poly([(42, 118, 1), (80, 122, 1), (78, 150), (68, 168), (58, 196), (51, 231, 1), (36, 234), (21, 226, 1), (27, 186), (37, 150)]), 'gi', 8, 1.1, 2.2, cast=(4, 2))
    for a in ([(48, 132, 1), (40, 160, 5), (34, 192, 2)], [(62, 168, 1), (48, 182, 5), (32, 184, 2)], [(54, 204, 1), (42, 216, 5), (27, 222, 2)], [(70, 138, 1), (60, 158, 6), (48, 172, 1)]): c.fold(a)
    c.fold([(54, 134, 1), (46, 158, 4), (40, 178, 1)], 1)
    # braço esquerdo dele: punho cerrado no quadril
    c.part(limb([(107, 70, 19), (119, 84, 17), (123, 97, 14)]), 'skin', 6, 1.1, 2)
    c.part(limb([(123, 98, 14), (117, 109, 14), (105, 117, 10)]), 'skin', 5, 1.1, 1.9)
    c.part(limb([(111, 113, 11.5), (106, 116.5, 11)]), 'wrap', 3)
    hand(c, 104, 117, 66, 'fist', True, 1.15)
    # tronco
    b = c.part(poly([(58, 58), (74, 56), (90, 58), (107, 62), (114, 74), (110, 90), (106, 104), (106, 122, 1), (43, 122, 1), (42, 104), (38, 90), (34, 74), (42, 62)]), 'skin', 8, 1.0, 2.2, lo=1)
    # peitoral, abdome e serrátil
    c.fold([(40, 82, 1), (52, 90, 5), (68, 89, 4), (73, 84, 1)]); c.fold([(75, 84, 1), (82, 89, 5), (97, 90, 5), (108, 80, 2)])
    c.ink([(46, 88), (56, 92), (68, 90), (73, 84), (74, 72)], 'skin', 0); c.ink([(75, 85), (82, 91), (95, 91), (103, 85)], 'skin', 0)
    c.fold([(46, 72, 1), (56, 74, 7), (66, 74, 2)], 1); c.fold([(82, 73, 1), (89, 74, 5), (95, 75, 1)], 1)
    c.ink([(74, 94), (74, 104), (74, 118)], 'skin', 0)
    for y in (100, 109):
        c.ink([(62, y - 1), (67, y + 1), (72, y)], 'skin', 1); c.ink([(77, y), (82, y + 1), (87, y - 1)], 'skin', 1)
        c.fold([(63, y - 5, 1), (67, y - 5, 3), (71, y - 5, 1)], 1); c.fold([(78, y - 5, 1), (81, y - 5, 2.4), (84, y - 5, 1)], 1)
    c.ink([(58, 96), (57, 106), (61, 118)], 'skin', 1); c.ink([(91, 96), (92, 106), (88, 118)], 'skin', 1)
    for y in (92, 97): c.ink([(48, y), (53, y + 3)], 'skin', 1); c.ink([(97, y + 3), (102, y)], 'skin', 1)
    c.ink([(54, 65), (64, 67), (71, 65)], 'skin', 1); c.ink([(78, 65), (86, 67), (96, 65)], 'skin', 1)
    c.fill(ell(55, 84, 1.6, 1.2), 'skin', 0); c.fill(ell(95, 84, 1.6, 1.2), 'skin', 0)
    c.ink([(74, 115), (74, 117)], 'skin', INK)
    # pescoço grosso
    c.part(poly([(62, 44, 1), (86, 44, 1), (87, 55), (95, 61), (74, 66), (53, 61), (61, 55)]), 'skin', 5, .8, 1.8, line=False, lo=1)
    c.ink([(64, 53), (69, 62), (73, 65)], 'skin', 0); c.ink([(84, 53), (79, 62), (75, 65)], 'skin', 0)
    # braço direito dele: erguido, bíceps e punho à frente
    c.part(limb([(22, 82, 15), (20, 68, 15.5), (21, 56, 11)]), 'skin', 5, 1.1, 2.2)
    c.ink([(24, 76), (22, 66), (23, 58)], 'skin', 1)
    c.part(limb([(45, 72, 21), (34, 82, 19), (24, 86, 15)]), 'skin', 6, 1.2, 2.3, cast=(2, 3))
    c.fold([(28, 80, 1), (35, 77, 4), (43, 72, 1)], 1); c.ink([(27, 86), (33, 90), (41, 87)], 'skin', 1)
    c.join(ell(49, 70, 10, 9), 'skin'); c.join(ell(108, 68, 6, 9), 'skin'); c.ink([(52, 74), (50, 80), (44, 86)], 'skin', 0, False)
    c.part(limb([(21, 59, 12), (21, 53, 12)]), 'wrap', 3)
    c.ink([(15, 57), (21, 59), (27, 56)], 'wrap', 0)
    hand(c, 21, 52, 178, 'fist', False, 1.3)
    # faixa preta
    c.part(poly([(41, 116, 1), (74, 121), (108, 115, 1), (109, 125, 1), (74, 131), (41, 126, 1)]), 'belt', 4, 1, 1.8)
    c.part(limb([(72, 126, 7), (64, 140, 6.5), (61, 156, 7)]), 'belt', 3); c.part(limb([(77, 126, 7), (82, 138, 6.5), (81, 150, 7)]), 'belt', 3)
    c.part(poly([(69, 119, 1), (80, 119, 1), (81, 130, 1), (68, 130, 1)]), 'belt', 3, 1, 2.2)
    # cabeça
    c.part(poly([(58, 16), (74, 7), (92, 16), (96, 30), (94, 46), (91, 51, 1), (57, 51, 1), (54, 46), (52, 30)]), 'hair', 5, .8, 1)
    face(c, 74, 32, 0, (14, 14, 12.5, 6, 18), ears=(1, 1))
    key = {'K': ('hair', INK), 'W': ('eye', 3), 'P': ('hair', INK), 'S': ('skin', 1), 'I': ('hair', 1)}
    e = ['KKKKKKK', '.WWPIK.', '..SSS..']
    c.stamp(63, 31, e, key); c.stamp(79, 31, e, key, True)
    # sobrancelhas grossas, vinco, nariz largo
    c.part(poly([(60, 27, 1), (64, 24), (72, 29, 1), (71, 31, 1), (64, 28)]), 'hair', 1, 0, 1); c.part(poly([(89, 27, 1), (85, 24), (77, 29, 1), (78, 31, 1), (85, 28)]), 'hair', 1, 0, 1)
    c.ink([(72, 36), (70, 40), (73, 42), (76, 42), (79, 40), (77, 36)], 'skin', 0, False)
    c.fold([(74, 33, 1), (74, 38, 2.6), (74, 40, 2)], 1, set(c.px))
    c.ink([(64, 38), (62, 42)], 'skin', 1, False); c.ink([(85, 38), (87, 42)], 'skin', 1, False)
    # bigodão
    c.part(poly([(74, 42), (67, 42), (60, 47), (56, 46, 1), (59, 52), (66, 52), (74, 47), (82, 52), (89, 52), (92, 46, 1), (88, 47), (81, 42)]), 'hair', 3, 1.1, 2.2, cast=(0, 2))
    for a in ([(72, 44), (66, 47), (61, 50)], [(76, 44), (82, 47), (87, 50)]): c.ink(a, 'hair', 0)
    c.ink([(74, 43), (74, 47)], 'hair', INK)
    # cabelo espetado, costeletas
    c.part(poly([(57, 41, 1), (58, 27), (62, 21, 1), (68, 24, 1), (72, 19, 1), (79, 23, 1), (85, 19, 1), (90, 27), (91, 41, 1), (97, 41, 1), (96, 32), (102, 33, 1), (98, 25), (105, 20, 1), (98, 16), (100, 8, 1), (90, 8), (84, 2, 1), (78, 5), (66, 1, 1), (63, 6), (53, 5, 1), (54, 12), (45, 13, 1), (50, 20), (45, 28, 1), (51, 30), (51, 41, 1)]), 'hair', 5, 1.2, 2.2, cast=(1, 2))
    for a in ([(67, 4), (74, 10), (72, 18)], [(55, 8), (63, 13), (62, 20)], [(84, 5), (86, 12), (85, 18)], [(48, 14), (56, 20), (57, 30)], [(98, 10), (93, 17), (92, 27)], [(74, 6), (80, 13), (79, 21)]): c.ink(a, 'hair', 0)
    c.fold([(57, 17, 1), (64, 13, 3.4), (71, 12, 1)], 1); c.fold([(77, 10, 1), (82, 12, 3), (87, 13, 1)], 1)
    return c


def bugsy():
    c = Art({'skin': SKIN, 'eye': EYE, 'hair': '2c1a4c 58408c 8064b8 a88cdc ccb6f2 ece0ff', 'shirt': '1c3818 3c6c2c 5c9838 88c04c b4de70 dcf4a4',
             'shorts': '14281c 244a2c 34683a 4c8a4a 70ac60 9ccc84', 'iris': '30184c 583090 8450c4 b080e8 dcbcff ffffff', 'wood': '3c2010 744420 a0662c c88c44 e4b46c f8dc9c',
             'net': '4c5870 8c9cb4 b4c4d4 d4e0ea f0f6fa ffffff', 'red': '501418 98242c cc3c38 ec6048 fc9068 ffc8a0', 'sock': '3c4430 90987c bcc4a0 dce2c4 f2f6e2 ffffff',
             'boot': '2c1810 5c3420 885030 b07444 d09c68 ecc89c', 'white': WHITE, 'ball': BALL})
    # rede de caça a insetos, atrás dele
    hoop, bag = ell(30, 24, 21, 15), poly([(10, 26), (30, 40), (50, 26), (54, 42), (50, 60), (43, 74), (34, 62), (16, 44)])
    lat = {i for i in bag | ell(30, 24, 19, 13) if ((i % W + i // W) % 6 == 0 or (i % W - i // W) % 6 == 0)}
    for i in lat: c.px[i] = ('net', 3 if i % W < 34 else 1)
    for i in ring(bag | hoop) & ring(hoop | set()) | (ring(bag) - hoop): c.px[i] = ('net', 1)
    c.part(hoop - ell(30, 24, 18.6, 12.6), 'wood', 2, .8, 2.4)
    c.part(limb([(31, 40, 4), (30, 100, 4), (27, 200, 4)]), 'wood', 2, 1, 2.2)
    c.part(limb([(31, 39, 6), (31, 46, 6)]), 'red', 2)
    # pernas
    for x, f in ((64, 1), (92, 0)):
        c.part(limb([(x, 152, 15), (x + (0 if f else 1), 176, 12.5), (x + (-1 if f else 2), 190, 12.5), (x + (-2 if f else 3), 214, 10)]), 'skin', 5, 1.1, 2.1)
        c.fold([(x - 3, 178, 1), (x, 181, 2), (x + 4, 178, 1)])
        c.part(poly(place([(-7, 197, 1), (8, 197, 1), (9, 214), (7, 234, 1), (-6, 234, 1), (-7, 214)], x + (-2 if f else 3), 0, 0, f == 1)), 'sock', 4)
        c.part(poly(place([(-8, 196, 1), (9, 196, 1), (9, 202, 1), (-8, 202, 1)], x + (-2 if f else 3), 0, 0, f == 1)), 'shirt', 3)
        c.part(poly(place([(-7, 224, 1), (8, 224, 1), (9, 235), (17, 242), (16, 248, 1), (-8, 248, 1), (-9, 236)], x + (-2 if f else 3), 0, 0, f == 1)), 'boot', 4, 1.1)
        c.ink(place([(-8, 245), (16, 245)], x + (-2 if f else 3), 0, 0, f == 1), 'boot', INK)
        for q in (229, 233, 237): c.ink(place([(3, q), (8, q + 1)], x + (-2 if f else 3), 0, 0, f == 1), 'sock', 3)
    # bermuda
    c.part(poly([(76, 122, 1), (97, 120, 1), (101, 140), (104, 163, 1), (92, 166), (81, 163, 1), (78, 146)]), 'shorts', 5, 1.1, 2)
    c.fold([(97, 130, 1), (92, 145, 4), (95, 162, 2)])
    c.part(poly([(57, 120, 1), (80, 122, 1), (80, 146), (75, 164, 1), (63, 167), (52, 163, 1), (54, 140)]), 'shorts', 5, 1.1, 2.2, cast=(3, 1))
    c.fold([(74, 130, 1), (68, 146, 4), (70, 164, 2)]); c.ink([(52, 160), (63, 163), (75, 161)], 'shorts', 0)
    # braço da direita: mão na cintura
    c.part(limb([(102, 96, 9.5), (110, 107, 9), (103, 118, 8)]), 'skin', 4, 1.1, 2)
    hand(c, 104, 116, 62, 'fist', True, .85)
    # camisa de escoteiro
    b = c.part(poly([(66, 76), (76, 74), (86, 76), (97, 80), (100, 92), (97, 106), (98, 124, 1), (56, 124, 1), (57, 106), (55, 92), (57, 80)]), 'shirt', 7, 1.1, 2.2)
    c.fold([(94, 92, 1), (90, 104, 4), (93, 120, 2)]); c.fold([(60, 108, 1), (66, 114, 4), (74, 120, 1)])
    c.ink([(77, 88), (77, 122)], 'shirt', 0)
    for y in (99, 109): c.fill(ell(79, y, 1.1, 1.1), 'wood', 4)
    for x in (61, 83):
        c.ink([(x, 95), (x + 11, 95), (x + 11, 105), (x + 5, 107), (x, 105), (x, 95)], 'shirt', 0); c.ink([(x, 98), (x + 5, 100), (x + 11, 98)], 'shirt', 0)
    c.part(limb([(94, 84, 14), (102, 95, 13)]), 'shirt', 5, 1.1, 2, cast=(0, 2)); c.ink([(96, 100), (103, 97), (107, 91)], 'shirt', 4)
    c.part(poly([(56, 118, 1), (77, 120), (98, 118, 1), (98, 125, 1), (77, 127), (56, 125, 1)]), 'boot', 3)
    c.part(poly([(73, 118, 1), (82, 118, 1), (82, 128, 1), (73, 128, 1)]), 'wood', 2, 1, 3)
    # pescoço, gola e lenço
    c.part(poly([(70, 64, 1), (83, 64, 1), (83, 76), (77, 82), (70, 76)]), 'skin', 3, .8, 1.6, line=False)
    c.part(poly([(68, 73, 1), (77, 82, 1), (69, 89, 1), (60, 79, 1)]), 'shirt', 3, 1, 2.8, cast=(1, 2)); c.part(poly([(86, 73, 1), (78, 82, 1), (86, 89, 1), (94, 79, 1)]), 'shirt', 3, 1, 2.4, cast=(1, 2))
    c.part(poly([(76, 84, 1), (81, 84, 1), (87, 101, 1), (79, 97, 1), (71, 103, 1)]), 'red', 3, 1, 2.2, cast=(1, 2))
    c.part(poly([(66, 74, 1), (77, 80), (88, 74, 1), (88, 79, 1), (78, 87), (66, 79, 1)]), 'red', 3, 1, 2.3); c.part(ell(78, 85, 3, 3), 'wood', 2, 1, 3)
    # braço da esquerda segurando o cabo
    c.part(limb([(49, 96, 9.5), (41, 104, 9), (33, 98, 7.5)]), 'skin', 4, 1.1, 2.3)
    c.part(limb([(60, 84, 14), (50, 95, 13)]), 'shirt', 5, 1.1, 2.3, cast=(2, 2)); c.ink([(43, 92), (48, 99), (55, 101)], 'shirt', 4)
    hand(c, 36, 99, 104, 'fist', True, .92)
    # cabeça
    OFF[1] = 2
    c.part(poly([(76, 22), (94, 28), (102, 44), (103, 60), (107, 70, 1), (97, 68), (92, 73, 1), (76, 70), (61, 73, 1), (57, 68), (47, 70, 1), (51, 58), (51, 44), (59, 28)]), 'hair', 5, .8, 1)
    face(c, 77, 50, 0, (13, 13.5, 10.5, 3.5, 14.5), ears=(0, 0))
    eyes(c, 77, 47, 'boy', 2)
    c.ink([(65, 44), (70, 43), (73, 44)], 'hair', INK, False); c.ink([(81, 44), (85, 43), (89, 44)], 'hair', INK, False)
    nose(c, 76, 56); c.ink([(73, 59), (76, 61), (79, 61), (82, 59)], 'skin', INK, False)
    c.part(poly([(77, 22), (63, 25), (52, 36), (49, 50), (49, 62), (45, 70, 1), (55, 67), (59, 71, 1), (62, 60), (62, 48), (66, 44, 1), (69, 47, 1), (74, 38), (78, 34, 1), (82, 43), (87, 47, 1), (91, 44, 1), (92, 58), (94, 71, 1), (99, 67), (109, 69, 1), (104, 60), (104, 46), (100, 34), (90, 25)]), 'hair', 5, 1.15, 2.4, cast=(1, 2))
    for a in ([(78, 24), (66, 34), (58, 48), (55, 64)], [(78, 26), (72, 36), (68, 45)], [(79, 25), (90, 32), (97, 46), (98, 64)], [(79, 27), (85, 36), (88, 45)], [(70, 25), (58, 35), (53, 50)]): c.ink(a, 'hair', 0)
    c.fold([(57, 40, 1), (64, 34, 4), (74, 31, 1)], 1); c.fold([(82, 31, 1), (89, 35, 3), (95, 42, 1)], 1)
    OFF[1] = 0
    return c


def whitney():
    c = Art({'skin': SKIN, 'eye': EYE, 'hair': '581438 a03468 d45c90 f48cb4 ffbcd4 ffe6f0', 'top': '4c3c60 9088b0 bcb8d4 e2e0f0 f8f8fe ffffff', 'pink': '58143c a82c64 d84c84 f47ca4 ffacc4 ffdce8',
             'denim': '141c44 28407c 3c60ac 5c88d0 8cb4ec c0dcff', 'iris': '4c1030 902858 cc4880 f080b0 ffc0dc ffffff', 'white': WHITE, 'gold': '4c2c10 9c6c24 cc9834 f0c450 fce48c fffad0', 'ball': BALL, 'mouth': '501020 902038 c84858 f08080 ffb0a8 ffffff'})
    # pernas: peso numa só, joelho da outra dobrado
    c.part(limb([(84, 136, 20), (90, 165, 16), (92, 184, 13.5), (97, 206, 13), (99, 230, 8.5)]), 'skin', 6, 1.1, 1.9)
    c.part(limb([(63, 136, 21), (60, 165, 17), (61, 185, 14), (59, 206, 13.5), (60, 230, 9)]), 'skin', 6, 1.1, 2.2, cast=(3, 0))
    c.fold([(57, 184, 1), (61, 187, 2), (65, 184, 1)]); c.fold([(89, 183, 1), (92, 186, 2), (96, 183, 1)])
    for x, f in ((60, 1), (99, 0)):
        c.part(poly(place([(-7, 208, 1), (7, 208, 1), (6, 222), (5, 236, 1), (-5, 236, 1), (-6, 222)], x, 0, 0, f == 1)), 'white', 4)
        c.ink(place([(-7, 211), (7, 211)], x, 0, 0, f == 1), 'pink', 2); c.ink(place([(-7, 214), (7, 214)], x, 0, 0, f == 1), 'pink', 2)
        c.part(poly(place([(-6, 230, 1), (0, 234), (6, 230, 1), (9, 238), (16, 243), (15, 249, 1), (-7, 249, 1), (-8, 238)], x, 0, 0, f == 1)), 'pink', 4, 1.1)
        c.ink(place([(-7, 246), (15, 246)], x, 0, 0, f == 1), 'white', 3); c.ink(place([(3, 234), (7, 237)], x, 0, 0, f == 1), 'white', 4); c.ink(place([(5, 238), (9, 239)], x, 0, 0, f == 1), 'white', 4)
    # short
    c.part(poly([(56, 112, 1), (73, 114), (90, 112, 1), (96, 128), (97, 146, 1), (86, 149), (76, 145, 1), (74, 138, 1), (72, 146, 1), (61, 150), (50, 146, 1), (51, 128)]), 'denim', 6, 1.1, 2.2)
    c.ink([(74, 118), (74, 138)], 'denim', 0); c.fold([(90, 122, 1), (84, 134, 4), (78, 142, 1)]); c.fold([(56, 124, 1), (64, 134, 4), (71, 140, 1)])
    c.ink([(50, 143), (61, 147), (72, 143)], 'denim', 4); c.ink([(76, 142), (86, 146), (97, 143)], 'denim', 4); c.ink([(54, 121), (59, 125), (65, 121)], 'denim', 0)
    # barriga e blusa
    c.part(poly([(60, 98, 1), (87, 98, 1), (87, 108), (90, 115, 1), (56, 115, 1), (60, 108)]), 'skin', 6, 1, 2.1)
    c.ink([(73, 107), (73, 109)], 'skin', 0)
    c.part(poly([(55, 111, 1), (73, 114), (91, 111, 1), (91.5, 118, 1), (73, 121), (54.5, 118, 1)]), 'white', 3, 1, 2.2); c.part(ell(73, 117, 4, 3.6), 'gold', 2, 1, 2.6)
    # braço da direita erguido: V de vitória
    c.part(limb([(92, 68, 11), (108, 84, 10), (115, 88, 9)]), 'skin', 4, 1.1, 1.9)
    c.part(limb([(115, 88, 9.5), (116, 72, 9), (113, 59, 7)]), 'skin', 4, 1.1, 2.2)
    b = c.part(poly([(63, 61), (73, 59), (83, 61), (91, 65), (93, 74), (90, 84), (90, 101, 1), (73, 104), (57, 101, 1), (57, 84), (53, 74), (55, 65)]), 'top', 6, 1.2, 2.3)
    c.fold([(58, 88, 1), (66, 91, 4), (73, 88, 1)]); c.fold([(75, 88, 1), (82, 91, 4), (89, 86, 2)]); c.fold([(86, 90, 1), (82, 96, 3), (84, 101, 1)]); c.fold([(61, 74, 1), (65, 77, 5), (70, 77, 1)], 1)
    c.fill(poly([(55, 95, 1), (73, 98), (92, 95, 1), (92, 105, 1), (55, 105, 1)]), 'pink', 2, b); c.ink([(57, 98), (73, 101), (90, 98)], 'white', 3, b)
    for i in b:
        if c.px[i] == ('pink', 2) and i % W > 80: c.px[i] = ('pink', 1)
        elif c.px[i] == ('pink', 2) and i % W < 64: c.px[i] = ('pink', 3)
    c.part(limb([(88, 67, 14), (97, 74, 13.5)]), 'pink', 4, 1.1, 2, cast=(0, 2)); c.ink([(92, 80), (98, 78), (102, 71)], 'white', 4)
    # pescoço, gola e laço
    c.part(poly([(67, 48, 1), (79, 48, 1), (79, 59), (84, 63), (73, 70), (62, 63), (67, 59)]), 'skin', 4, .8, 1.9, line=False)
    c.part(poly([(62, 60, 1), (73, 70, 1), (68, 77, 1), (56, 66, 1)]), 'pink', 3, 1, 2.6, cast=(1, 2)); c.part(poly([(84, 60, 1), (73, 70, 1), (79, 77, 1), (90, 66, 1)]), 'pink', 3, 1, 2.2, cast=(1, 2))
    c.part(poly([(73, 73, 1), (64, 69, 1), (64, 79, 1)]), 'gold', 2, 1, 2.6); c.part(poly([(73, 73, 1), (82, 69, 1), (82, 79, 1)]), 'gold', 2, 1, 2.2); c.part(ell(73, 74, 2.4, 2.8), 'gold', 2, 1, 3)
    # braço da esquerda: mão no quadril
    c.part(limb([(50, 80, 10.5), (36, 98, 10)]), 'skin', 4, 1.1, 2.3, cast=(2, 1)); c.part(limb([(36, 98, 9.5), (45, 108, 8.5), (53, 113, 7)]), 'skin', 4, 1.1, 2); c.join(ell(37, 98, 6, 6), 'skin')
    hand(c, 51, 112, -58, 'flat', False, .78)
    c.part(limb([(58, 67, 14), (49, 77, 13.5)]), 'pink', 4, 1.1, 2.4, cast=(2, 2)); c.ink([(41, 74), (47, 82), (55, 84)], 'white', 4)
    c.part(limb([(47, 109, 9), (49, 111, 9)]), 'pink', 2)
    OFF[1] = 3
    # cabelo: massa de trás e as duas mechas presas
    c.part(poly([(73, 10), (91, 17), (96, 32), (94, 47), (97, 55, 1), (87, 52), (73, 54), (59, 52), (49, 55, 1), (52, 47), (50, 32), (55, 17)]), 'hair', 5, .8, 1)
    c.part(poly([(56, 22), (48, 14), (38, 14, 1), (43, 19), (31, 22, 1), (38, 27), (27, 33, 1), (36, 35), (30, 44, 1), (39, 41), (37, 51, 1), (45, 44), (53, 36)]), 'hair', 4, 1.2, 2.4)
    for a in ([(54, 26), (44, 21), (38, 18)], [(53, 29), (43, 28), (33, 25)], [(52, 32), (42, 36), (34, 41)], [(52, 34), (45, 40), (40, 47)]): c.ink(a, 'hair', 0)
    c.part(poly([(90, 22), (97, 13), (107, 12, 1), (103, 18), (115, 20, 1), (107, 25), (118, 32, 1), (109, 34), (114, 44, 1), (106, 41), (107, 51, 1), (100, 44), (93, 36)]), 'hair', 4, 1.2, 2)
    for a in ([(92, 26), (101, 20), (106, 16)], [(93, 29), (103, 27), (112, 23)], [(94, 32), (104, 36), (111, 40)], [(94, 34), (101, 40), (105, 47)]): c.ink(a, 'hair', 0)
    face(c, 73, 36, 0, (13, 13, 10, 3, 14.5), ears=(0, 0))
    eyes(c, 73, 32, 'girl', 2, kinds=('girl', 'wink'))
    c.ink([(62, 29), (66, 27), (70, 28)], 'hair', INK, False); c.ink([(77, 28), (81, 27), (85, 30)], 'hair', INK, False)
    for x in (62, 81): c.ink([(x, 41), (x + 3, 41)], 'mouth', 3, False)
    nose(c, 72, 41)
    c.stamp(69, 44, ['K.....K', 'KMMMMMK', '.KRRRK.', '..KKK..'], {'K': ('mouth', INK), 'M': ('mouth', 0), 'R': ('mouth', 3)})
    c.part(poly([(73, 8), (59, 11), (51, 22), (50, 36), (48, 50, 1), (56, 46), (60, 38), (61, 30, 1), (64, 33, 1), (69, 24), (71, 29, 1), (78, 20), (82, 26), (85, 31, 1), (87, 28, 1), (88, 38), (91, 46), (99, 50, 1), (96, 36), (96, 22), (87, 11)]), 'hair', 5, 1.15, 2.4, cast=(1, 2))
    for a in ([(75, 10), (64, 18), (57, 30), (55, 44)], [(76, 12), (69, 18), (66, 28)], [(78, 11), (86, 18), (91, 30), (93, 44)], [(77, 14), (82, 19), (86, 28)]): c.ink(a, 'hair', 0)
    c.fold([(56, 22, 1), (63, 17, 4), (71, 15, 1)], 1); c.fold([(81, 16, 1), (87, 20, 3), (91, 27, 1)], 1)
    c.part(ell(54, 25, 3.8, 4.4), 'gold', 2, 1, 2.6); c.part(ell(92, 25, 3.8, 4.4), 'gold', 2, 1, 2.2)
    OFF[1] = 0
    # mão em V
    c.part(limb([(112, 50, 4.2), (107, 34, 4)]), 'skin', 2, .9, 2.6); c.part(limb([(115, 49, 4.2), (120, 33, 4)]), 'skin', 2, .9, 2.4)
    c.part(poly([(108, 48), (118, 47), (120, 55), (117, 61, 1), (109, 61, 1), (107, 54)]), 'skin', 3, .9, 2.4); c.join(ell(112, 48, 3, 2), 'skin'); c.join(ell(116, 48, 2, 2), 'skin')
    c.part(limb([(109, 57, 3.6), (113, 54, 3.8), (117, 54, 3.4)]), 'skin', 2, .9, 2.6); c.part(limb([(110, 63, 8), (115, 63, 8)]), 'pink', 2)
    return c


def morty():
    c = Art({'skin': SKIN_PALE, 'eye': EYE, 'hair': '50300c 98682c c89444 ecc468 fce49c fff8d4', 'knit': '0c0c20 1a1a38 282a54 3c4074 5a609c 848cc4', 'scarf': '2c1044 542480 7c3cb0 a45cd4 c890f0 ecccff',
             'red': '481024 8c2440 c04058 e46c78 f8a0a0 ffd4c8', 'pants': '44383c 98866c c0ae8c dcd0ac f0e8cc fffcec', 'iris': '241c50 403c90 6860c4 9c94e8 d4ccff ffffff',
             'shoe': '100c18 28202c 443846 66566a 8c7a90 b8a8bc', 'white': WHITE, 'wisp': '4018a0 6c34d8 9c60f8 c898ff ecd8ff ffffff'})
    # calça e sapatos
    for x, f in ((55, 1), (95, 0)):
        c.part(poly(place([(-8, 234), (7, 232), (11, 240), (18, 245), (17, 250, 1), (-8, 250, 1), (-9, 240)], x, 0, 0, f == 1)), 'shoe', 4, 1.2, 2); c.ink(place([(-8, 247), (17, 247)], x, 0, 0, f == 1), 'white', 1)
    c.part(poly([(72, 122, 1), (95, 120, 1), (99, 150), (101, 190), (107, 236, 1), (96, 239), (84, 236, 1), (82, 196), (76, 156)]), 'pants', 7, 1.1, 1.9)
    for a in ([(92, 134, 1), (87, 150, 4), (80, 160, 1)], [(99, 176, 1), (92, 188, 5), (84, 192, 1)], [(103, 214, 1), (95, 226, 5), (86, 230, 2)]): c.fold(a)
    c.part(poly([(52, 120, 1), (79, 122, 1), (78, 156), (72, 192), (68, 236, 1), (56, 240), (43, 236, 1), (48, 190), (50, 150)]), 'pants', 7, 1.1, 2.2, cast=(4, 1))
    for a in ([(75, 134, 1), (68, 150, 4), (56, 158, 1)], [(71, 180, 1), (62, 190, 5), (50, 194, 1)], [(66, 216, 1), (57, 228, 5), (46, 230, 2)]): c.fold(a)
    # ponta do cachecol solta ao vento, atrás
    t = c.part(poly([(86, 62, 1), (102, 66), (114, 62), (128, 66), (136, 60, 1), (140, 76, 1), (128, 82), (114, 78), (102, 82), (84, 74, 1)]), 'scarf', 5, 1.2, 2)
    c.fill(poly([(124, 55, 1), (129, 55, 1), (131, 90, 1), (126, 90, 1)]) | poly([(133, 55, 1), (145, 55, 1), (145, 90, 1), (135, 90, 1)]), 'red', 2, t)
    c.fold([(88, 68, 1), (104, 74, 3), (126, 72, 1)])
    # braço da direita: mão no bolso
    c.part(limb([(94, 70, 15), (107, 94, 14), (110, 102, 13)]), 'knit', 5, 1.1, 1.9); c.part(limb([(110, 102, 13), (104, 118, 12), (97, 130, 10)]), 'knit', 5, 1.1, 1.8); c.join(ell(110, 102, 7, 7), 'knit')
    c.part(limb([(100, 125, 11), (97, 130, 10.5)]), 'red', 3, 1, 1.9)
    c.ink([(88, 130), (94, 134), (102, 135)], 'pants', INK, False)
    # suéter
    b = c.part(poly([(62, 60), (74, 58), (86, 60), (98, 64), (101, 76), (97, 96), (97, 126, 1), (74, 129), (51, 126, 1), (52, 96), (47, 76), (51, 64)]), 'knit', 7, 1.2, 2.2)
    c.fill(poly([(48, 118, 1), (74, 121), (100, 118, 1), (100, 130, 1), (48, 130, 1)]), 'red', 2, b)
    for i in b:
        if c.px[i] == ('red', 2):
            c.px[i] = ('red', 3 if i % W < 60 else 1 if i % W > 86 else 2)
            if i % 3 == 0 and i // W > 121: c.px[i] = ('red', 0 if i % W > 86 else 1)
    c.fold([(94, 86, 1), (88, 100, 4), (92, 116, 2)]); c.fold([(56, 90, 1), (62, 104, 4), (74, 114, 1)]); c.fold([(60, 80, 1), (64, 88, 4), (70, 94, 1)], 1)
    # braço da esquerda: palma para cima, com o fogo-fátuo
    c.part(limb([(54, 70, 15.5), (42, 92, 14), (40, 98, 13)]), 'knit', 5, 1.2, 2.3, cast=(3, 1)); c.part(limb([(40, 98, 13), (33, 97, 12), (26, 93, 10)]), 'knit', 5, 1.2, 2.2); c.join(ell(41, 97, 7, 7), 'knit')
    c.ink([(37, 88), (42, 91), (46, 98)], 'knit', 0, False)
    c.part(limb([(29, 95, 11), (26, 93, 10.5)]), 'red', 3, 1, 2.4)
    c.part(poly([(28, 88), (22, 85), (13, 84, 1), (7, 81), (6, 84), (13, 90), (21, 96), (27, 96)]), 'skin', 3, .9, 2.4); c.part(limb([(22, 87, 3.6), (19, 81, 3), (20, 77, 2.4)]), 'skin', 2, .9, 2.6); c.ink([(8, 84), (15, 88), (21, 90)], 'skin', 0, False)
    w = c.part(poly([(16, 80), (6, 76), (4, 64), (9, 56), (8, 47, 1), (15, 53), (18, 43), (15, 34, 1), (25, 44), (28, 54), (32, 50, 1), (31, 66), (26, 77)]), 'wisp', 4, .6, 1.6)
    c.fill(poly([(16, 77), (10, 72), (10, 64), (15, 60), (18, 51, 1), (23, 62), (25, 68), (22, 75)]), 'wisp', 3, w); c.fill(poly([(16, 75), (13, 70), (17, 64, 1), (21, 70), (19, 74)]), 'wisp', 4, w)
    c.part(ell(35, 42, 1.6, 2), 'wisp', 1, 0, 3); c.part(ell(5, 40, 1.4, 1.8), 'wisp', 1, 0, 3)
    # cabeça
    c.part(poly([(74, 12), (90, 17), (96, 32), (97, 46, 1), (91, 46), (88, 54, 1), (74, 54), (61, 54, 1), (58, 46), (51, 47, 1), (52, 32), (58, 17)]), 'hair', 5, .8, 1)
    c.part(poly([(68, 46, 1), (81, 46, 1), (81, 62, 1), (68, 62, 1)]), 'skin', 4, .8, 1.6, line=False)
    face(c, 74, 36, -.3, (12.5, 12, 9.5, 3, 16))
    eyes(c, 74, 33, 'calm', 2, dx=(0, -1))
    c.ink([(73, 38), (72, 41), (74, 42)], 'skin', 0, False); c.ink([(70, 46), (74, 47), (79, 45)], 'skin', INK, False); c.ink([(73, 49), (75, 49)], 'skin', 1, False)
    # faixa e pontas dela
    c.part(poly([(90, 23, 1), (101, 24), (109, 33, 1), (103, 34), (105, 41, 1), (92, 29, 1)]), 'scarf', 3, 1, 1.8)
    # franja por baixo e por cima da faixa
    h = c.part(poly([(76, 4), (62, 7), (53, 16), (51, 30), (47, 45, 1), (55, 40), (57, 48, 1), (59, 37), (61, 29, 1), (64, 32, 1), (68, 26), (70, 31, 1), (74, 26), (78, 30, 1), (82, 26), (87, 30, 1), (89, 40), (92, 48, 1), (94, 39), (102, 44, 1), (97, 30), (99, 17, 1), (93, 14), (92, 5, 1), (85, 7), (79, 1, 1)]), 'hair', 5, 1.2, 2.4, cast=(1, 1))
    for a in ([(78, 5), (66, 12), (58, 20)], [(80, 5), (76, 12), (74, 18)], [(90, 9), (87, 14), (87, 18)], [(66, 25), (65, 29)], [(74, 25), (72, 29)], [(57, 30), (54, 38)], [(92, 28), (95, 38)]): c.ink(a, 'hair', 0)
    c.fold([(58, 14, 1), (66, 10, 3.6), (74, 9, 1)], 1)
    c.part(poly([(52, 18, 1), (62, 15), (74, 14), (87, 15), (96, 19, 1), (97, 26, 1), (87, 23), (74, 22), (62, 23), (51, 26, 1)]), 'scarf', 3, 1, 2.3, cast=(0, 1))
    c.part(poly([(72, 8, 1), (78, 6, 1), (77, 16), (71, 27, 1), (70, 16)]), 'hair', 2, 1, 2.6); c.part(poly([(81, 9, 1), (87, 9, 1), (88, 18), (84, 25, 1), (80, 17)]), 'hair', 2, 1, 2.2)
    c.join(ell(75, 7, 5, 3), 'hair'); c.join(ell(84, 9, 5, 3), 'hair')
    # cachecol: volta no pescoço e a ponta da frente
    c.part(poly([(66, 62, 1), (80, 64, 1), (80, 84), (76, 108, 1), (61, 106, 1), (64, 84)]), 'scarf', 4, 1.1, 2.3, cast=(3, 2)); f = c.last
    c.fill(poly([(58, 92, 1), (82, 95, 1), (82, 100, 1), (58, 97, 1)]) | poly([(58, 101, 1), (82, 104, 1), (82, 112, 1), (58, 112, 1)]), 'red', 2, f); c.fold([(72, 70, 1), (70, 86, 3), (68, 104, 2)])
    c.part(poly([(56, 56, 1), (66, 54), (74, 57), (83, 54), (92, 56, 1), (96, 64), (90, 72), (74, 75), (58, 72), (52, 64)]), 'scarf', 5, 1.2, 2.3, cast=(1, 3))
    c.fold([(56, 62, 1), (70, 68, 4), (88, 66, 1)]); c.fold([(62, 57, 1), (74, 62, 3), (84, 60, 1)]); c.ink([(54, 66), (68, 71), (88, 69)], 'scarf', 0); c.fold([(56, 59, 1), (64, 63, 2), (72, 65, 1)], 1)
    return c


def jasmine():
    c = Art({'skin': SKIN_PALE, 'eye': EYE, 'hair': '34180c 6c3c20 985c34 c08450 e0ac78 f8d8ac', 'dress': '3c4c5c 88a4ac b0c8cc d4e6e4 eef8f4 ffffff', 'trim': '18485c 34788c 54a0b0 84c8cc b8e8e4 e4fffa',
             'clip': '5c2408 b45014 e47c20 fca840 ffd078 fff0c0', 'iris': '34180c 6c3c1c a86434 dc9c60 ffd8a8 ffffff', 'white': WHITE, 'shoe': '4c2410 8c4c24 b87038 dc9850 f4c07c ffe4b4'})
    # cabelo longo, atrás de tudo
    c.part(poly([(72, 12), (90, 18), (97, 36), (98, 66), (104, 96), (108, 122), (103, 140, 1), (98, 132), (92, 144, 1), (72, 138), (53, 144, 1), (48, 132), (41, 140, 1), (37, 122), (41, 96), (47, 66), (48, 36), (55, 18)]), 'hair', 6, 1.1, 1.6)
    for a in ([(94, 50), (98, 90), (103, 130)], [(90, 60), (93, 96), (94, 136)], [(51, 50), (46, 90), (42, 130)], [(55, 60), (51, 96), (51, 136)]): c.ink(a, 'hair', 0)
    c.fold([(44, 92, 1), (44, 106, 4), (43, 120, 1)], 1)
    # pés
    for x, f in ((62, 1), (83, 0)):
        c.part(limb([(x, 208, 9), (x, 232, 7.5)]), 'skin', 3, 1, 2); c.part(poly(place([(-5, 236), (0, 238, 1), (5, 236), (8, 242), (11, 246), (10, 250, 1), (-6, 250, 1), (-7, 243)], x, 0, 0, f == 1)), 'shoe', 3, 1.1); c.ink(place([(-4, 232), (5, 233)], x, 0, 0, f == 1), 'shoe', 1, False)
    # saia longa
    s = c.part(poly([(58, 104, 1), (87, 104, 1), (95, 130), (102, 168), (110, 214, 1), (98, 219), (86, 215), (73, 221), (60, 215), (48, 219), (35, 214, 1), (43, 168), (50, 130)]), 'dress', 9, 1.2, 2.3)
    for a in ([(64, 110, 1), (56, 150, 4), (47, 217, 8)], [(73, 114, 1), (72, 160, 4), (66, 217, 7)], [(82, 110, 1), (89, 156, 5), (97, 218, 9)], [(78, 122, 1), (81, 170, 3), (84, 214, 5)]): c.fold(a)
    for a in ([(60, 118, 1), (50, 160, 3), (41, 212, 5)], [(74, 130, 1), (76, 170, 3), (76, 216, 5)]): c.fold(a, 1)
    e = [(35, 205), (48, 211), (60, 207), (73, 213), (86, 207), (98, 211), (110, 205)]
    for k, q in ((0, 2), (1, 2), (2, 1)): c.ink([(x, y + k) for x, y in e], 'trim', q, s)
    # corpete
    b = c.part(poly([(64, 60), (72, 59), (81, 60), (89, 64), (90, 74), (86, 86), (87, 106, 1), (58, 106, 1), (59, 86), (55, 74), (56, 64)]), 'dress', 6, 1.1, 2.4)
    c.fold([(60, 84, 1), (66, 86, 3), (72, 83, 1)]); c.fold([(74, 83, 1), (79, 86, 3), (86, 82, 1)])
    c.part(poly([(67, 48, 1), (78, 48, 1), (78, 59), (82, 63), (73, 70), (63, 63), (67, 59)]), 'skin', 4, .8, 1.9, line=False)
    c.part(poly([(62, 60, 1), (73, 69), (84, 60, 1), (88, 65), (73, 77), (57, 65)]), 'trim', 3, 1, 2.3, cast=(1, 2))
    c.part(poly([(57, 102, 1), (73, 104), (88, 102, 1), (89, 110, 1), (73, 113), (56, 110, 1)]), 'trim', 3, 1, 2, cast=(0, 2))
    # braços: mangas compridas, mãos juntas no peito
    c.part(limb([(88, 70, 12.5), (97, 88, 12.5), (97, 95, 12)]), 'dress', 5, 1.2, 2.1, cast=(1, 2)); c.part(limb([(97, 95, 12), (88, 97, 12), (80, 91, 11)]), 'dress', 5, 1.2, 1.9); c.join(ell(97, 95, 9, 9), 'dress')
    c.part(limb([(58, 70, 12.5), (48, 88, 12.5), (48, 95, 12)]), 'dress', 5, 1.2, 2.5, cast=(3, 1)); c.part(limb([(48, 95, 12), (57, 98, 12), (65, 92, 11)]), 'dress', 5, 1.2, 2.3); c.join(ell(48, 95, 9, 9), 'dress')
    c.fold([(54, 78, 1), (52, 88, 3), (54, 94, 1)]); c.fold([(94, 78, 1), (95, 86, 3), (92, 93, 1)])
    c.part(limb([(63, 93, 11.5), (65, 91.5, 11)]), 'trim', 2, 1, 2.4); c.part(limb([(82, 92.5, 11.5), (80, 91, 11)]), 'trim', 2, 1, 2)
    c.part(poly([(79, 86), (74, 80), (70, 82), (70, 90), (76, 95), (81, 94)]), 'skin', 3, .9, 2); m = c.part(poly([(66, 87), (71, 80), (77, 79), (80, 83), (77, 90), (70, 96), (66, 95)]), 'skin', 3, .9, 2.5, cast=(1, 1))
    for q in (0, 3, 6): c.ink([(72 + q * .6, 83 + q), (79 - q * .3, 82 + q)], 'skin', 0, m)
    # laço laranja da gola
    c.part(poly([(73, 72, 1), (63, 67, 1), (62, 78, 1)]), 'clip', 2, 1, 2.5); c.part(poly([(73, 72, 1), (83, 67, 1), (84, 78, 1)]), 'clip', 2, 1, 2); c.part(ell(73, 72.5, 2.6, 3), 'clip', 2, 1, 2.8)
    # cabeça
    OFF[1] = 2
    face(c, 73, 36, 0, (13, 13, 9.5, 2.5, 14.5), ears=(0, 0))
    eyes(c, 73, 32, 'girl', 2)
    c.ink([(62, 29), (66, 28), (70, 27)], 'hair', INK, False); c.ink([(76, 27), (80, 28), (84, 29)], 'hair', INK, False)
    nose(c, 72, 41); c.ink([(70, 45), (72, 46), (75, 46), (77, 45)], 'skin', INK, False)
    for x in (62, 81): c.ink([(x, 41), (x + 3, 41)], 'skin', 2, False)
    # tufos presos dos lados
    c.part(poly([(56, 18), (47, 12), (36, 16, 1), (40, 20), (31, 27, 1), (38, 29), (33, 39, 1), (43, 36), (54, 28)]), 'hair', 4, 1.2, 2.5); c.ink([(53, 21), (43, 18), (38, 17)], 'hair', 0); c.ink([(53, 25), (43, 26), (35, 27)], 'hair', 0); c.ink([(53, 28), (44, 32), (37, 36)], 'hair', 0)
    c.part(poly([(90, 18), (99, 12), (110, 16, 1), (106, 20), (115, 27, 1), (108, 29), (113, 39, 1), (103, 36), (92, 28)]), 'hair', 4, 1.2, 2.1); c.ink([(93, 21), (103, 18), (108, 17)], 'hair', 0); c.ink([(93, 25), (103, 26), (111, 27)], 'hair', 0); c.ink([(93, 28), (102, 32), (109, 36)], 'hair', 0)
    c.part(poly([(73, 8), (59, 11), (51, 21), (49, 36), (49, 56), (46, 74), (50, 88, 1), (56, 72), (58, 54), (59, 42), (61, 32, 1), (66, 31), (72, 21, 1), (79, 30), (85, 32, 1), (87, 42), (88, 54), (90, 72), (96, 88, 1), (100, 74), (97, 56), (97, 36), (95, 21), (87, 11)]), 'hair', 5, 1.15, 2.4, cast=(1, 2))
    for a in ([(73, 9), (72, 20)], [(72, 11), (61, 20), (55, 36), (53, 56), (50, 78)], [(72, 14), (66, 21), (63, 30)], [(74, 11), (85, 20), (91, 36), (93, 56), (96, 78)], [(74, 14), (80, 21), (83, 30)]): c.ink(a, 'hair', 0)
    c.fold([(55, 22, 1), (62, 17, 4), (70, 14, 1)], 1); c.fold([(77, 14, 1), (84, 18, 3), (90, 25, 1)], 1)
    c.part(ell(53, 23, 5, 5.4), 'clip', 3, 1.1, 2.6); c.part(ell(93, 23, 5, 5.4), 'clip', 3, 1.1, 2.2)
    OFF[1] = 0
    return c


def pryce():
    c = Art({'skin': SKIN, 'eye': EYE, 'hair': '484c64 888ea8 b0b8cc d2d8e4 eef0f8 ffffff', 'coat': '101c3c 20386c 305498 4c78bc 7ca4dc b4d0f4', 'fur': '4c4c60 9498ac bcc0cc dcdee4 f4f4f6 ffffff',
             'scarf': '3c1020 74203c a83450 cc5468 ec8c8c ffc8bc', 'pants': '2c2420 54483c 74685a 988a78 bcae9a dcd2c0', 'wood': '2c140c 5c2c18 844424 b06838 d49458 f0c48c', 'iris': '1c2848 304878 5078b0 88b0dc c8e4ff ffffff',
             'shoe': '180c0c 38201c 58342c 7c5040 a47860 ccac90', 'white': WHITE, 'gold': '4c2c10 9c6c24 cc9834 f0c450 fce48c fffad0'})
    for x, f in ((56, 1), (92, 0)):
        c.part(poly(place([(-8, 233), (7, 232), (10, 240), (17, 244), (16, 250, 1), (-8, 250, 1), (-9, 240)], x, 0, 0, f == 1)), 'shoe', 4, 1.2)
    c.part(poly([(74, 178, 1), (100, 178, 1), (102, 210), (103, 237, 1), (92, 240), (81, 237, 1), (79, 210)]), 'pants', 6, 1.1, 1.8); c.part(poly([(48, 178, 1), (76, 178, 1), (71, 210), (68, 238, 1), (57, 241), (45, 238, 1), (46, 210)]), 'pants', 6, 1.1, 2.1)
    c.fold([(98, 196, 1), (90, 212, 4), (84, 222, 1)]); c.fold([(70, 192, 1), (60, 212, 4), (50, 222, 1)])
    # casaco comprido
    b = c.part(poly([(60, 68), (76, 66), (93, 69), (107, 78), (112, 96), (107, 118), (110, 150), (115, 194, 1), (96, 200), (76, 197), (56, 201), (34, 195, 1), (40, 150), (44, 118), (37, 96), (43, 78)]), 'coat', 9, 1.2, 2.1)
    for a in ([(104, 118, 1), (98, 146, 5), (104, 196, 8)], [(92, 128, 1), (90, 160, 4), (92, 196, 5)], [(50, 120, 1), (56, 150, 5), (50, 196, 7)], [(64, 130, 1), (66, 160, 4), (62, 196, 5)]): c.fold(a)
    c.fold([(46, 130, 1), (45, 160, 4), (42, 190, 3)], 1)
    e = [(34, 190), (56, 196), (76, 192), (96, 195), (115, 189)]
    c.part(limb([(x, y + 3, 8) for x, y in e]), 'fur', 3, 1.1, 2.3); c.part(limb([(76, 88, 7), (77, 140, 7.5), (76, 192, 8)]), 'fur', 3, 1.1, 2.3)
    # braços: ombros caídos, as duas mãos na bengala
    c.part(limb([(100, 82, 19), (110, 100, 18), (98, 113, 16.5), (83, 111, 13.5)]), 'coat', 6, 1.2, 1.9, cast=(0, 3))
    c.fold([(104, 92, 1), (102, 102, 4), (94, 110, 1)]); c.part(limb([(87, 105, 6), (85, 112, 6.5), (86, 119, 6)]), 'fur', 3, 1, 2.2)
    c.part(limb([(66, 112, 5), (65, 180, 4.6), (64, 247, 4)]), 'wood', 2, 1, 2.2, cast=(4, 1)); c.part(limb([(64, 243, 5), (64, 248, 5)]), 'gold', 2)
    c.part(limb([(49, 82, 19), (39, 100, 18), (44, 112, 16.5), (54, 112, 13.5)]), 'coat', 6, 1.2, 2.3, cast=(3, 1))
    c.fold([(46, 90, 1), (46, 102, 4), (52, 110, 1)])
    c.part(limb([(54, 106, 6), (54, 112, 6.5), (53, 119, 6)]), 'fur', 3, 1, 2.5)
    c.part(poly([(56, 100, 1), (62, 96), (76, 97), (80, 101), (75, 105), (58, 106)]), 'wood', 3, 1.1, 2.4)
    hand(c, 83, 109, 82, 'fist', False, .95); hand(c, 57, 108, -80, 'fist', True, 1.0)
    # pescoço enterrado no cachecol
    c.part(poly([(82, 78, 1), (94, 76, 1), (98, 98), (98, 122, 1), (86, 123, 1), (86, 100)]), 'scarf', 4, 1.1, 2, cast=(2, 2))
    for q in (88, 91, 94): c.ink([(q, 118), (q, 123)], 'scarf', 0)
    c.ink([(86, 111), (98, 110)], 'fur', 3); c.ink([(86, 114), (98, 113)], 'fur', 3)
    # cabeça
    c.part(poly([(74, 21), (88, 24), (95, 36), (93, 46), (90, 52, 1), (58, 52, 1), (55, 46), (55, 36), (60, 24)]), 'hair', 5, 1, 1.4)
    face(c, 74, 48, 0, (14, 13.5, 11.5, 4.5, 18), top=-25)
    c.fold([(64, 30, 2), (68, 27, 4), (75, 26, 1)], 1)
    c.ink([(66, 33), (74, 32), (82, 33)], 'skin', 1); c.ink([(65, 37), (74, 36), (83, 37)], 'skin', 1)
    eyes(c, 74, 46, 'old', 2, glint=False)
    c.part(poly([(57, 47, 1), (61, 42), (67, 41), (73, 45, 1), (71, 47, 1), (65, 45)]), 'hair', 2, 1, 2.8); c.part(poly([(91, 47, 1), (87, 42), (81, 41), (75, 45, 1), (77, 47, 1), (83, 45)]), 'hair', 2, 1, 2.4)
    c.fold([(74, 48, 1), (74, 53, 3), (74, 55, 2)], 1, set(c.px)); c.ink([(73, 47), (71, 53), (70, 56), (74, 58), (78, 56), (77, 53)], 'skin', 0, False)
    c.ink([(67, 56), (65, 60), (66, 63)], 'skin', 0, False); c.ink([(81, 56), (83, 60), (82, 63)], 'skin', 0, False); c.ink([(61, 53), (64, 55)], 'skin', 1, False); c.ink([(84, 55), (87, 53)], 'skin', 1, False)
    c.ink([(69, 62), (74, 61), (79, 62)], 'skin', INK, False); c.ink([(72, 64), (76, 64)], 'skin', 1, False)
    c.part(poly([(73, 20), (63, 21), (56, 28), (53, 37), (51, 43, 1), (54, 44), (52, 50, 1), (56, 50), (57, 54, 1), (60, 48), (59, 40), (60, 33, 1), (64, 27), (72, 24, 1)]), 'hair', 4, 1.2, 2.5, cast=(1, 1))
    c.ink([(67, 22), (59, 29), (56, 40), (56, 48)], 'hair', 1)
    c.part(poly([(75, 20), (85, 21), (92, 28), (95, 37), (97, 43, 1), (94, 44), (96, 50, 1), (92, 50), (91, 54, 1), (88, 48), (89, 40), (88, 33, 1), (84, 27), (76, 24, 1)]), 'hair', 4, 1.2, 2, cast=(0, 1))
    c.ink([(81, 22), (89, 29), (92, 40), (92, 48)], 'hair', 0)
    for q in (68, 74, 80): c.ink([(q, 22), (74 + (q - 74) * .5, 27)], 'hair', 3, False)
    c.part(poly([(52, 68, 1), (62, 64), (74, 69), (86, 64), (97, 68, 1), (102, 77), (94, 86), (76, 89), (56, 86), (47, 77)]), 'scarf', 5, 1.2, 2.3, cast=(1, 3))
    c.fold([(52, 75, 1), (70, 80, 4), (94, 77, 1)]); c.ink([(50, 79), (68, 84), (92, 81)], 'scarf', 0); c.fold([(58, 69, 1), (74, 74, 3), (88, 70, 1)]); c.fold([(54, 71, 1), (62, 75, 2.4), (72, 77, 1)], 1)
    return c


def clair():
    c = Art({'skin': SKIN_PALE, 'eye': EYE, 'hair': '103050 1c5c8c 2c88b8 4cb4dc 88dcf4 d0f8ff', 'suit': '10143c 1c2c6c 2c4498 4468c0 7098e4 acccff', 'plate': '102c44 285c84 4488b0 70b4d0 a8dcec e4fcff',
             'cape': '08081c 14142c 202046 303064 4a4c8c 7074b8', 'lining': '34081c 64142c 942840 bc4454 dc7074 f8a8a0', 'gold': '4c2c10 9c6c24 cc9834 f0c450 fce48c fffad0', 'iris': '0c2c4c 1c5c94 3090c8 6cc8f0 bcf0ff ffffff', 'white': WHITE, 'lip': '501028 8c2848 c04868 e07890 f8b0b8 ffffff'})
    # rabo de cavalo alto, atrás
    c.part(poly([(76, 14), (86, 3), (100, 3), (112, 12), (118, 28), (115, 42), (112, 52), (107, 64, 1), (103, 56), (102, 44), (98, 28), (88, 20)]), 'hair', 6, 1.2, 2.1)
    for a in ([(86, 12), (100, 14), (109, 28), (109, 46)], [(90, 9), (104, 11), (113, 26), (114, 44)], [(88, 16), (99, 22), (104, 38), (106, 58)]): c.ink(a, 'hair', 0)
    c.fold([(94, 7, 1), (104, 11, 4), (110, 20, 1)], 1)
    # capa por trás: forro à mostra
    c.part(poly([(56, 60, 1), (92, 60, 1), (112, 76), (126, 104), (132, 140), (138, 190), (142, 232, 1), (128, 226), (116, 236, 1), (102, 228), (72, 234), (46, 228), (32, 236, 1), (22, 226), (10, 230, 1), (17, 180), (24, 130), (34, 90)]), 'lining', 9, 1.1, 1.6)
    for a in ([(106, 90, 1), (114, 150, 6), (118, 232, 10)], [(120, 110, 1), (128, 170, 4), (134, 226, 6)], [(38, 100, 1), (32, 160, 6), (30, 232, 9)], [(56, 110, 1), (50, 170, 5), (48, 226, 8)], [(88, 120, 1), (90, 180, 6), (92, 230, 8)]): c.fold(a)
    # pernas e botas
    c.part(limb([(83, 132, 21), (89, 164, 17), (90, 184, 14), (94, 206, 13), (96, 236, 9)]), 'suit', 6, 1.2, 1.9); c.part(limb([(62, 132, 22), (58, 164, 18), (57, 184, 14.5), (54, 206, 14), (52, 236, 9)]), 'suit', 6, 1.2, 2.3, cast=(3, 0))
    for x, f, y in ((56, 1, 0), (92, 0, 0)):
        d = -4 if f else 4
        c.part(poly([(x - 8.5, 186, 1), (x, 181, 1), (x + 8.5, 186, 1), (x + 8 + d * .5, 208), (x + 5.5 + d, 232), (x + (4 if f else 10) + d, 240), (x + (4 if f else 17) + d, 250, 1), (x - (17 if f else 4) + d, 250, 1), (x - (10 if f else 4) + d, 240), (x - 5.5 + d, 232), (x - 8 + d * .5, 208)]), 'plate', 5, 1.2, 2.1 if f else 1.8)
        c.ink([(x - 8, 189), (x, 184), (x + 8, 189)], 'gold', 3); c.ink([(x, 190), (x + d * .4, 208), (x + d, 234)], 'plate', 0)
        c.ink([(x - 14 + d, 247), (x + 14 + d, 247)], 'plate', 0)
    # corpo
    b = c.part(poly([(64, 60), (74, 58), (84, 60), (94, 65), (95, 75), (90, 86), (87, 100), (91, 116), (95, 134), (84, 146), (73, 150, 1), (62, 146), (51, 134), (55, 116), (60, 100), (57, 86), (52, 75), (54, 65)]), 'suit', 7, 1.2, 2.2)
    c.fill(poly([(68, 66, 1), (79, 66, 1), (82, 84), (78, 104), (80, 124), (73, 148, 1), (66, 124), (69, 104), (65, 84)]), 'plate', 2)
    for i in b:
        if c.px[i] == ('plate', 2): c.px[i] = ('plate', 3 if i % W < 71 else 2 if i % W < 77 else 1)
    for y in range(74, 140, 7): c.ink([(66, y - 2), (73, y + 1), (81, y - 2)], 'plate', 0, {i for i in b if c.px[i][0] == 'plate'})
    c.fold([(56, 84, 1), (62, 88, 4), (68, 86, 1)]); c.fold([(80, 86, 1), (86, 88, 4), (92, 82, 1)]); c.fold([(58, 74, 1), (61, 77, 4), (64, 78, 1)], 1); c.fold([(83, 74, 1), (86, 76, 3), (88, 77, 1)], 1)
    c.part(poly([(56, 113, 1), (73, 121), (90, 113, 1), (92, 119, 1), (73, 129), (54, 119, 1)]), 'gold', 3, 1, 2.2, cast=(0, 2)); c.part(poly([(73, 118, 1), (79, 124, 1), (73, 132, 1), (67, 124, 1)]), 'lining', 2, 1, 2.6)
    # braço da esquerda: mão na cintura, luva comprida
    c.part(limb([(54, 71, 12), (42, 88, 10.5), (37, 97, 10)]), 'suit', 4, 1.2, 2.3, cast=(2, 2)); c.part(limb([(37, 97, 11), (45, 107, 10), (52, 112, 8)]), 'plate', 4, 1.2, 2.3); hand(c, 50, 111, -60, 'flat', False, .8, 'plate')
    c.part(limb([(34, 93, 5), (39, 96, 5), (43, 99, 4)]), 'gold', 2, 1, 2.4)
    # pescoço e gola
    c.part(poly([(67, 48, 1), (80, 48, 1), (80, 66, 1), (67, 66, 1)]), 'skin', 4, .8, 1.7, line=False)
    c.part(poly([(66, 57, 1), (73, 60), (81, 57, 1), (83, 66), (73, 71), (64, 66)]), 'plate', 3, 1, 2.2)
    # capa sobre os ombros, gola alta
    c.part(poly([(60, 54, 1), (52, 60), (42, 68), (36, 80), (27, 108), (20, 160), (13, 226, 1), (24, 220), (29, 160), (40, 104), (50, 84), (66, 74, 1)]), 'cape', 5, 1.3, 2.3, cast=(3, 1)); c.fold([(56, 66, 1), (44, 82, 4), (34, 110, 2)]); c.fold([(28, 120, 1), (23, 160, 3), (19, 220, 3)])
    c.part(poly([(87, 54, 1), (95, 60), (106, 67), (124, 71, 1), (118, 80), (100, 82), (81, 74, 1)]), 'cape', 5, 1.3, 2, cast=(0, 3))
    c.part(poly([(119, 70, 1), (131, 69, 1), (135, 108), (137, 160), (143, 226, 1), (133, 222), (127, 160), (123, 108)]), 'cape', 4, 1.2, 1.8); hand(c, 125, 72, 186, 'fist', True, .95, 'plate')
    c.part(poly([(60, 54, 1), (57, 46, 1), (66, 58), (72, 70, 1), (62, 72, 1), (54, 62)]), 'cape', 3, 1.2, 2.6); c.part(poly([(87, 54, 1), (91, 46, 1), (81, 58), (75, 70, 1), (85, 72, 1), (94, 62)]), 'cape', 3, 1.2, 2)
    c.part(ell(64, 71, 4, 4), 'gold', 2, 1, 2.6); c.part(ell(84, 71, 4, 4), 'gold', 2, 1, 2.2); c.ink([(68, 73), (74, 76), (80, 73)], 'gold', 3, False)
    # cabeça
    c.part(poly([(74, 12), (89, 18), (94, 34), (90, 50, 1), (58, 50, 1), (53, 34), (58, 18)]), 'hair', 5, .8, 1)
    face(c, 74, 36, -.4, (12.5, 12, 8.5, 2.5, 16), ears=(0, 1))
    eyes(c, 74, 31, 'keen', 2, dx=(0, -1))
    c.ink([(62, 27), (66, 27), (71, 30)], 'hair', INK, False); c.ink([(76, 30), (80, 27), (86, 26)], 'hair', INK, False)
    c.ink([(72, 39), (71, 42), (73, 43)], 'skin', 0, False); c.ink([(69, 47), (73, 47), (78, 46)], 'lip', 0, False); c.ink([(71, 48), (75, 48)], 'lip', 2, False)
    c.part(ell(88, 44, 1.8, 2.4), 'gold', 1, 0, 3)
    c.part(poly([(78, 8), (64, 9), (54, 18), (50, 32), (50, 50), (46, 66), (49, 82, 1), (54, 70), (57, 56), (59, 40), (63, 30), (70, 22, 1), (76, 19, 1), (83, 24), (88, 32), (90, 44), (92, 58), (98, 74, 1), (101, 62), (97, 46), (97, 30), (92, 16)]), 'hair', 5, 1.2, 2.4, cast=(1, 2))
    for a in ([(80, 10), (66, 18), (57, 34), (54, 54), (50, 74)], [(80, 12), (71, 17), (62, 28)], [(82, 11), (90, 24), (94, 44), (97, 66)], [(81, 12), (84, 19), (88, 28)]): c.ink(a, 'hair', 0)
    c.fold([(56, 23, 1), (63, 16, 4), (72, 12, 1)], 1)
    c.part(limb([(76, 11, 6), (82, 9, 7), (88, 12, 6)]), 'gold', 2, 1, 2.4)
    return c


def elder_li():
    c = Art({'skin': SKIN_TAN, 'eye': EYE, 'hair': '50506c 9094ac b8bccc dadce6 f4f4f8 ffffff', 'robe': '4c200c 8c4414 bc6c1c e4983c f8c068 ffe4a4', 'sash': '28101c 54202c 7c3438 a45048 c87860 e8ac8c', 'under': '40302c 887860 b4a484 d8caa8 f0e8cc fffcec',
             'bead': '20100c 48241c 6c3c2c 985c40 c48c64 ecc49c', 'straw': '3c2810 7c5c28 a88440 ccac60 e8d090 fcf0c0', 'iris': '20100c 40241c 6c4434 a07858 d4b08c ffffff', 'white': WHITE})
    for x, f in ((58, 1), (90, 0)):
        c.part(poly(place([(-7, 230), (6, 230), (9, 240), (13, 246), (-8, 246), (-9, 240)], x, 0, 0, f == 1)), 'skin', 4); c.part(poly(place([(-10, 245, 1), (15, 245, 1), (15, 250, 1), (-10, 250, 1)], x, 0, 0, f == 1)), 'straw', 2); c.ink(place([(1, 234), (9, 245)], x, 0, 0, f == 1), 'sash', 2, False); c.ink(place([(6, 234), (9, 245)], x, 0, 0, f == 1), 'sash', 1, False)
    c.part(poly([(48, 214, 1), (100, 214, 1), (104, 236, 1), (88, 240), (74, 237), (60, 241), (43, 237, 1)]), 'under', 6, 1, 1.8)
    for x in (54, 64, 75, 86, 96): c.fold([(x, 224, 1), (x, 240, 3)])
    # manto
    c.part(poly([(58, 64), (74, 61), (91, 64), (104, 76), (106, 120), (110, 170), (117, 222, 1), (100, 229), (82, 225), (66, 230), (48, 226), (31, 222, 1), (38, 170), (42, 120), (44, 76)]), 'robe', 9, 1.2, 2.2)
    for a in ([(58, 130, 1), (52, 170, 5), (46, 226, 8)], [(74, 136, 1), (72, 180, 4), (66, 228, 7)], [(92, 130, 1), (96, 176, 5), (102, 228, 9)], [(83, 140, 1), (84, 180, 3), (84, 224, 5)]): c.fold(a)
    for a in ([(52, 134, 1), (45, 176, 3), (39, 220, 4)], [(78, 150, 1), (78, 190, 3), (76, 224, 4)]): c.fold(a, 1)
    # faixa do manto sobre o ombro
    k = c.part(poly([(88, 63, 1), (103, 72), (104, 82), (90, 112), (62, 150), (46, 172), (38, 180, 1), (41, 140, 1), (54, 122), (72, 96)]), 'sash', 6, 1.1, 2.1, cast=(2, 3))
    for a in ([(94, 70), (78, 100), (56, 132), (41, 158)], [(99, 74), (84, 106), (60, 142), (40, 170)]): c.ink(a, 'sash', 0)
    c.fold([(90, 70, 1), (74, 98, 3), (54, 126, 1)], 1); c.ink([(88, 65), (71, 95), (53, 121), (42, 140)], 'straw', 3)
    # gola
    c.part(poly([(62, 60, 1), (87, 60, 1), (82, 74), (74, 84, 1), (66, 74)]), 'under', 4, 1, 2.2); c.part(poly([(65, 56, 1), (84, 56, 1), (82, 66), (74, 74, 1), (67, 66)]), 'skin', 4, .8, 1.6, line=False)
    # mãos postas, saindo das mangas que se encontram no peito
    c.part(poly([(76, 78, 1), (80, 82), (82, 96), (84, 112, 1), (75, 114, 1), (75, 82)]), 'skin', 3, 1, 1.8, cast=(2, 2)); c.part(poly([(74, 78, 1), (70, 82), (67, 96), (65, 112, 1), (75, 114, 1), (76, 82)]), 'skin', 3, 1, 2.6)
    c.ink([(72, 84), (71, 96)], 'skin', 1); c.part(limb([(68, 104, 3.8), (71, 98, 3.4), (74, 94, 3)]), 'skin', 2, 1, 2.6)
    c.part(poly([(93, 65), (107, 71), (118, 90), (126, 116), (129, 150, 1), (117, 158), (101, 152), (86, 134), (78, 120, 1), (79, 102, 1), (94, 99), (98, 88)]), 'robe', 8, 1.2, 2, cast=(0, 4))
    for a in ([(106, 88, 1), (104, 108, 5), (88, 114, 1)], [(112, 100, 1), (110, 128, 5), (104, 150, 3)], [(119, 104, 1), (122, 130, 4), (122, 152, 3)], [(100, 116, 1), (96, 128, 3), (92, 138, 1)]): c.fold(a)
    c.fold([(103, 80, 1), (112, 100, 3), (117, 124, 1)], 1)
    c.part(poly([(55, 65), (41, 71), (30, 90), (22, 116), (19, 150, 1), (31, 158), (47, 152), (62, 134), (71, 120, 1), (70, 102, 1), (55, 99), (50, 88)]), 'robe', 8, 1.2, 2.4, cast=(3, 4))
    for a in ([(43, 88, 1), (45, 108, 5), (62, 114, 1)], [(37, 100, 1), (39, 128, 5), (45, 150, 3)], [(30, 108, 1), (27, 130, 3), (28, 152, 2)], [(50, 116, 1), (53, 128, 3), (56, 138, 1)]): c.fold(a)
    c.fold([(46, 76, 1), (35, 98, 4), (28, 124, 1)], 1)
    c.part(poly([(66, 100, 1), (71, 101, 1), (72, 121, 1), (67, 124, 1)]), 'under', 2, 1, 2.5); c.part(poly([(78, 101, 1), (83, 100, 1), (82, 124, 1), (77, 121, 1)]), 'under', 2, 1, 1.9)
    c.ink([(19, 147), (31, 155), (47, 149), (63, 130)], 'under', 3, False); c.ink([(129, 147), (117, 155), (101, 149), (86, 130)], 'under', 1, False)
    # terço pendendo das mãos
    for q in range(13):
        a = math.pi * (q + .5) / 13; c.part(ell(74.5 + math.cos(a) * 13, 112 + math.sin(a) * 32, 2.7, 2.7), 'bead', 2, 1.2, 2.4)
    c.part(poly([(74, 146, 1), (78, 155, 1), (76, 164, 1), (73, 164, 1), (71, 155, 1)]), 'straw', 2, 1, 2.4)
    # cabeça calva
    face(c, 74, 36, 0, (14, 13.5, 11.5, 5, 18), top=-27)
    c.fold([(63, 20, 2), (67, 15, 5), (74, 13, 2)], 1); c.fold([(65, 18, 1), (68, 15, 2), (71, 14, 1)], 1)
    for y in (24, 28): c.ink([(66, y), (74, y - 1), (82, y)], 'skin', 1)
    for x, y in ((70, 15), (77, 15), (70, 19), (77, 19)): c.fill(ell(x + .5, y + .5, .8, .8), 'skin', 0)
    eyes(c, 74, 32, 'shut', 2, 'bead')
    c.part(poly([(58, 38, 1), (57, 32), (63, 28), (72, 32, 1), (70, 34, 1), (63, 33)]), 'hair', 2, 1, 2.8, cast=(0, 1)); c.part(poly([(90, 38, 1), (91, 32), (85, 28), (76, 32, 1), (78, 34, 1), (85, 33)]), 'hair', 2, 1, 2.3, cast=(0, 1))
    c.ink([(73, 36), (71, 41), (74, 44), (78, 41), (76, 37)], 'skin', 0, False); c.fold([(74, 35, 1), (74, 39, 2.4), (74, 41, 2)], 1, set(c.px)); c.ink([(61, 40), (63, 43)], 'skin', 1, False); c.ink([(85, 43), (88, 40)], 'skin', 1, False)
    # barba longa
    d = c.part(poly([(60, 42, 1), (64, 47), (74, 45), (84, 47), (88, 42, 1), (90, 52), (87, 63), (82, 71), (78, 76), (75, 83, 1), (70, 76), (66, 71), (61, 63), (58, 52)]), 'hair', 5, 1.2, 2.3, cast=(2, 3))
    for a in ([(66, 52), (68, 66), (72, 77)], [(74, 54), (74, 70), (74, 80)], [(82, 52), (80, 66), (77, 75)], [(62, 50), (65, 64)], [(86, 50), (83, 64)]): c.ink(a, 'hair', 1)
    c.part(poly([(74, 44), (67, 44), (60, 50), (57, 60, 1), (64, 55), (72, 50), (74, 48), (76, 50), (84, 55), (91, 60, 1), (88, 50), (81, 44)]), 'hair', 3, 1.2, 2.6, cast=(0, 2)); c.ink([(72, 52), (74, 53), (77, 52)], 'skin', INK, False)
    return c


def red():
    c = Art({'skin': SKIN, 'eye': EYE, 'hair': '140c14 2c1c1c 442c28 64443a 8c6650 b89478', 'red': '3c0c18 841824 b82830 e04440 f47c68 ffb8a0', 'white': WHITE, 'tee': '08080e 16161f 262630 3a3a48 545468 8080a0',
             'jean': '101c3c 24407c 3860a4 5484c4 80acdc b8d8f8', 'iris': '180c10 3c1c1c 6c3028 a45840 dca080 ffffff', 'glove': '08080e 16161f 262630 3c3c4a 5c5c70 8c8ca4', 'pack': '4c300c 98681c c89428 ecc044 fce080 fff8c4', 'ball': BALL})
    # mochila aparecendo atrás
    c.part(poly([(54, 64), (94, 64), (104, 76), (104, 112), (94, 120), (54, 120), (44, 112), (44, 76)]), 'pack', 5, 1, 1.4)
    # tênis e jeans
    for x, f in ((50, 1), (99, 0)):
        c.part(poly(place([(-8, 230), (7, 229), (11, 237), (19, 242), (19, 250, 1), (-9, 250, 1), (-10, 238)], x, 0, 0, f == 1)), 'red', 4, 1.2); c.ink(place([(-9, 247), (19, 247)], x, 0, 0, f == 1), 'white', 3); c.ink(place([(-9, 246), (19, 246)], x, 0, 0, f == 1), 'white', 2); c.part(poly(place([(9, 238), (18, 241), (19, 246, 1), (10, 246, 1)], x, 0, 0, f == 1)), 'white', 3); c.ink(place([(4, 234), (8, 237)], x, 0, 0, f == 1), 'white', 4, False)
    c.part(poly([(72, 124, 1), (95, 121, 1), (100, 150), (104, 188), (112, 234, 1), (100, 238), (87, 235, 1), (84, 196), (76, 158)]), 'jean', 7, 1.2, 1.9)
    for a in ([(93, 136, 1), (88, 150, 4), (79, 160, 1)], [(102, 176, 1), (94, 186, 5), (86, 190, 1)], [(108, 214, 1), (98, 224, 5), (88, 228, 2)]): c.fold(a)
    c.part(poly([(51, 121, 1), (79, 124, 1), (77, 158), (70, 194), (63, 236, 1), (51, 239), (37, 235, 1), (45, 188), (48, 150)]), 'jean', 7, 1.2, 2.2, cast=(4, 1))
    for a in ([(74, 136, 1), (67, 152, 4), (54, 160, 1)], [(69, 178, 1), (59, 188, 5), (47, 192, 1)], [(62, 212, 1), (52, 224, 5), (40, 228, 2)]): c.fold(a)
    c.fold([(56, 134, 1), (52, 160, 4), (50, 176, 1)], 1); c.ink([(76, 128), (77, 146)], 'jean', 0)
    # camiseta preta
    c.part(poly([(62, 60, 1), (86, 60, 1), (92, 90), (94, 122, 1), (74, 125), (54, 122, 1), (56, 90)]), 'tee', 6, 1.1, 2); c.fold([(68, 96, 1), (74, 108, 4), (84, 116, 1)]); c.fold([(66, 78, 1), (70, 84, 4), (76, 88, 1)], 1)
    c.part(poly([(52, 118, 1), (74, 121), (96, 118, 1), (96, 126, 1), (74, 129), (52, 126, 1)]), 'pack', 3, 1, 1.7, cast=(0, 2)); c.part(poly([(69, 119, 1), (80, 119, 1), (80, 130, 1), (69, 130, 1)]), 'white', 2, 1, 2.4)
    # braço da direita: mão na aba do boné (o antebraço passa na frente do ombro)
    c.part(limb([(104, 78, 11), (115, 72, 11), (118, 66, 10)]), 'skin', 4, 1.1, 1.9)
    # jaqueta aberta
    c.part(poly([(82, 59, 1), (92, 62), (101, 68), (104, 80), (99, 98), (101, 120, 1), (89, 123, 1), (86, 98), (84, 78)]), 'red', 6, 1.2, 2.1, cast=(-2, 2)); c.fold([(98, 88, 1), (92, 102, 4), (96, 116, 2)]); c.ink([(84, 62), (86, 80), (88, 100), (91, 121)], 'white', 3)
    c.part(poly([(66, 59, 1), (56, 62), (47, 68), (45, 80), (50, 98), (47, 120, 1), (61, 123, 1), (64, 98), (65, 78)]), 'red', 6, 1.2, 2.4, cast=(3, 2)); c.fold([(52, 88, 1), (56, 102, 4), (51, 116, 2)]); c.fold([(61, 70, 1), (60, 84, 3), (62, 98, 1)]); c.ink([(65, 62), (64, 80), (62, 100), (59, 121)], 'white', 4)
    c.ink([(48, 113), (54, 115), (61, 116)], 'white', 3, False); c.ink([(89, 116), (95, 115), (100, 113)], 'white', 2, False)
    # mangas brancas curtas
    c.part(limb([(96, 70, 16), (107, 77, 15)]), 'white', 5, 1.2, 1.9, cast=(-1, 3)); c.fold([(94, 74, 1), (100, 78, 4), (106, 82, 1)]); c.fold([(104, 68, 1), (108, 74, 3), (109, 80, 1)]); c.ink([(108, 85), (113, 80), (114, 71)], 'red', 2)
    # braço da esquerda estendido com a bola
    c.part(limb([(44, 86, 11), (34, 97, 10.5), (24, 97, 8.5)]), 'skin', 4, 1.1, 2.3)
    c.part(limb([(54, 70, 16), (45, 84, 15)]), 'white', 5, 1.2, 2.4, cast=(2, 3)); c.fold([(59, 72, 1), (54, 80, 4), (49, 88, 1)]); c.fold([(50, 66, 1), (47, 76, 2.6), (42, 82, 1)]); c.ink([(36, 83), (43, 91), (52, 92)], 'red', 2)
    c.part(limb([(28, 97, 10), (24, 96.5, 9.5)]), 'glove', 3, 1.1, 2.4)
    ball(c, 14, 87, 10)
    c.part(poly([(25, 92), (20, 95), (12, 97), (8, 100), (14, 104), (23, 102)]), 'glove', 3, 1.1, 2.4)
    for a in ([(12, 98, 4), (5, 96, 3.6), (3, 91, 3)], [(16, 97, 4), (22, 90, 3.6), (22, 84, 3)], [(12, 100, 4), (10, 94, 3.4), (10, 90, 2.6)]): c.part(limb(a), 'skin', 2, 1, 2.5)
    # cabeça
    c.part(poly([(74, 14), (91, 20), (97, 34), (103, 42, 1), (95, 43), (98, 52, 1), (88, 50), (74, 54), (60, 50), (50, 52, 1), (53, 43), (45, 42, 1), (51, 34), (57, 20)]), 'hair', 4, 1, 1.4)
    c.part(poly([(68, 48, 1), (81, 48, 1), (81, 59), (85, 62), (74, 69), (63, 62), (68, 59)]), 'skin', 4, .8, 1.5, line=False)
    f = face(c, 74, 38, -.3, (12.5, 12, 9.5, 3, 15.5))
    eyes(c, 74, 35, 'keen', 2, dx=(0, -1))
    c.ink([(72, 42), (71, 44), (73, 45)], 'skin', 0, False); c.ink([(70, 48), (74, 48), (78, 47)], 'skin', INK, False)
    # sombra da aba sobre os olhos
    c.shade(poly([(58, 18, 1), (92, 18, 1), (90, 42, 1), (80, 40), (72, 43), (58, 41, 1)]), -1, set(c.px)); c.shade(poly([(58, 18, 1), (92, 18, 1), (90, 40, 1), (72, 41), (58, 40, 1)]), -1, f)
    for a in ([(57, 34, 1), (62, 34, 1), (60, 48, 1), (56, 54, 1), (54, 44)], [(87, 33, 1), (92, 34, 1), (95, 44), (91, 54, 1), (88, 46)]): c.part(poly(a), 'hair', 2, 1, 2.2)
    # boné
    cap = c.part(poly([(74, 5), (61, 8), (52, 18), (51, 31, 1), (74, 27), (97, 31, 1), (96, 18), (87, 8)]), 'red', 6, 1.2, 2.2)
    c.part(poly([(74, 9), (65, 12), (61, 21), (62, 30, 1), (86, 30, 1), (87, 21), (83, 12)]), 'white', 5, 1, 2.6); c.ink([(74, 6), (74, 9)], 'red', 0, cap)
    c.part(ell(74, 5, 3, 1.8), 'red', 1, 1, 2.4)
    c.part(ell(74, 18, 4.6, 4.4), 'red', 2, 1, 2.2)
    c.part(poly([(50, 30, 1), (60, 26), (74, 25), (89, 26), (98, 30, 1), (99, 34), (88, 34), (72, 33), (58, 37), (45, 42), (41, 39)]), 'red', 4, 1.3, 2.3, cast=(0, 3)); c.ink([(43, 40), (58, 34), (73, 31), (88, 32), (97, 33)], 'red', 0)
    # mão na aba, por cima
    c.part(limb([(118, 67, 10.5), (113, 52, 9.5), (106, 42, 8.5)]), 'skin', 4, 1.1, 2.1); c.join(ell(118, 67, 5, 5), 'skin')
    c.part(limb([(110, 49, 10.5), (107, 44, 10)]), 'glove', 3, 1.1, 2.1); c.part(poly([(111, 42), (107, 33), (100, 30), (96, 34), (98, 42), (104, 47)]), 'glove', 3, 1.1, 2.1)
    for a in ([(102, 32, 4), (95, 28, 3.8), (90, 30, 3)], [(100, 35, 4), (93, 33, 3.8), (89, 35, 3)], [(100, 39, 4), (95, 39, 3.6), (91, 40, 3)]): c.part(limb(a), 'skin', 2, 1, 2.5)
    return c



CAST = [falkner, bugsy, whitney, morty, chuck, jasmine, pryce, clair, elder_li, red]


# ------------------------------------------------------------------ saída

def zoom(im, k): return im.resize((im.width * k, im.height * k), Image.NEAREST)


INFO = {'falkner': 'flying', 'bugsy': 'bug', 'whitney': 'normal', 'morty': 'ghost', 'chuck': 'fighting', 'jasmine': 'steel', 'pryce': 'ice', 'clair': 'dragon',
        'elder_li': None, 'red': None}


def type_color(t):
    import json
    h = json.load(open(os.path.join(ROOT, 'data/type_color.json'))).get(t, '#b0a99f').lstrip('#')
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def badge(k):
    """Insígnia k (ordem dos cartões) tirada da captura do estojo (docs/johto/estojo.png), desfazendo o escurecido."""
    shot = Image.open(os.path.join(ROOT, 'docs/johto/estojo.png')).convert('RGB')
    x0, y0 = 24 + (k % 4) * 215 + 8 + 141, 84 + (k // 4) * 312 + 8 + 104
    im = Image.new('RGB', (20, 20))
    for y in range(20):
        for x in range(20):
            p = shot.getpixel((int((x0 + x * 2 + 1) * 1.5), int((y0 + y * 2 + 1) * 1.5)))
            im.putpixel((x, y), tuple(min(255, int(v / m)) for v, m in zip(p, (.22, .27, .24))))
    return im


def window(tex, name, k, won, s=1.5):
    """A conta de badge_case_ui._draw_art: janela de 187 x 150 (aqui em 1080p, x1,5), recorte, silhueta e insígnia."""
    w, h = int(187 * s), int(150 * s)
    col = type_color(INFO[name])
    top, bot = ([int(v * .45) for v in col], [int(v * .85) for v in col]) if won else ((24, 34, 27), (34, 48, 38))
    im = Image.new('RGB', (w, h))
    d = ImageDraw.Draw(im)
    for y in range(h): d.line([(0, y), (w, y)], fill=tuple(int(a + (b - a) * y / h) for a, b in zip(top, bot)))
    src = min(tex.height, tex.width * 150 / 187 * 1.05)
    dw = round(tex.width * h / src)
    cut = tex.transform((dw, h), Image.EXTENT, (0, 0, tex.width, src), Image.NEAREST)
    if not won: cut = Image.merge('RGBA', [Image.new('L', cut.size, v) for v in (8, 13, 10)] + [cut.getchannel('A').point(lambda v: int(v * .92))])
    im.paste(cut, ((w - dw) // 2, 0), cut)
    if INFO[name]:
        x, y, r = 141 * s, 104 * s, 40 * .56 * s
        dark = Image.new('L', im.size); ImageDraw.Draw(dark).ellipse([x + 20 * s - r, y + 20 * s - r, x + 20 * s + r, y + 20 * s + r], fill=140)
        im.paste((0, 0, 0), (0, 0), dark)
        b = badge(k)
        if not won: b = Image.merge('RGB', [c.point(lambda v, m=m: int(v * m)) for c, m in zip(b.split(), (.22, .27, .24))])
        b = b.resize((int(40 * s),) * 2, Image.NEAREST)
        m = Image.new('L', b.size); ImageDraw.Draw(m).ellipse([1, 1, b.width - 2, b.height - 2], fill=255)
        im.paste(b, (int(x), int(y)), m)
    return im


def sheets(folder):
    tex = {n: Image.open(os.path.join(folder, n + '.png')) for n in INFO}
    a = Image.new('RGB', (5 * 320 + 20, 2 * 540 + 20), (74, 92, 86))
    b = Image.new('RGB', (5 * 292 + 12, 4 * 237 + 12), (12, 19, 15))
    for k, n in enumerate(INFO):
        im = tex[n].resize((W * 2, H * 2), Image.NEAREST)
        a.paste(im, (25 + (k % 5) * 320, 20 + (k // 5) * 540), im)
        for r, won in enumerate((True, False)): b.paste(window(tex[n], n, k, won), (12 + (k % 5) * 292, 12 + (k // 5 + r * 2) * 237))
    a.save(os.path.join(ROOT, 'docs/johto/lideres.png'), optimize=True)
    b.save(os.path.join(ROOT, 'docs/johto/lideres-estojo.png'), optimize=True)


def main():
    a = sys.argv[1:]
    out = os.path.join(ROOT, 'assets/trainers')
    if '--out' in a:
        i = a.index('--out'); out = a[i + 1]; del a[i:i + 2]
    names = [n for n in a if not n.startswith('--')]
    for f in CAST:
        if names and f.__name__ not in names: continue
        zoom(f().image(), K).save(os.path.join(out, f.__name__ + '.png'), optimize=True)
    if '--sheet' in a: sheets(out)


if __name__ == '__main__': main()
