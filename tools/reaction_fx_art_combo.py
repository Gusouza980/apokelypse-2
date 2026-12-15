"""Golpe combinado: peças das 4 formas (na paleta do tipo do jogador) e o motivo de cada um dos 18 tipos (32×32, 8
quadros), na ordem de Mastery.TYPES. Índices da paleta de tipo: 1 contorno · 2-4 rampa A (a cor do tipo) · 5 branco ·
6-8 rampa B · 9-11 rampa C · 12/13 translúcidos · 14 brilho · 15 sombra. As peças apontam para +x."""
import math
import random

from reaction_fx_kit import (arc, ball, blob, bolt, clamp01, dither, disc, ease, ell, flame, grow, halo, kite, lens,
                             lerp, path, pol, poly, rect, ring, rock, scatter, shift, shrink, solid, spark, star, taper,
                             zig)

O = 1
A = (2, 3, 4)
W = 5
B = (6, 7, 8)
C = (9, 10, 11)
T1 = 12
T2 = 13
G = 14
SH = 15
TAU = math.tau
PI = math.pi


# ---------------------------------------------------------------- formas (64×64)

def c_wave(cv, f):
    """Crista da onda, andando para +x. Azuleja na vertical (período 16 px)."""
    s = [0.35, 0.75, 1.0, 1.0, 1.0, 0.9, 0.7, 0.45][f]
    fx = 46

    def front(y):
        return fx - ((y - 32) ** 2) / 300.0

    body = set()
    for y in range(64):
        x1 = front(y)
        for x in range(int(x1 - 30 * s), int(x1) + 1):
            body.add((x, y))
    foam = set()
    for i in range(-1, 9):
        y = i * 8 + 4 + math.sin(f * 0.9 + i * 1.7) * 1.2
        r = (4.2 + 1.2 * math.sin(f * 1.3 + i * 2.1)) * (0.6 + 0.4 * s)
        foam |= disc(front(y) + 1.5, y, r)
    full = body | foam
    lead = {p for p in full if p[0] >= front(p[1]) - 3 * s}
    b1 = {p for p in body if p[0] >= front(p[1]) - 9 * s}
    b2 = {p for p in body if p[0] >= front(p[1]) - 16 * s}
    b3 = {p for p in body if p[0] >= front(p[1]) - 23 * s}
    cv.put(dither(body, 0.3, f, 0), T1)
    cv.put(dither(b3, 0.6, f, 1), T1)
    cv.put(b2, T1)
    cv.put(b1, A[1])
    cv.put({p for p in b1 if p[0] < front(p[1]) - 6 * s}, A[0])
    cv.put(lead | foam, A[2])
    cv.put(foam - shift(foam, 2, 0), G)
    cv.put(shrink(foam) - shift(foam, -3, 0), W)
    edge = {p for p in halo(full) if p[0] > front(p[1])}
    cv.put(edge, O)
    # riscos de corrente atrás da crista
    for i in range(8):
        y = i * 8 + (f * 3 + i * 5) % 8
        x = front(y) - 12 * s - ((i * 7 + f * 2) % 9) * s
        cv.put(rect(x - 4, y, x, y), A[2] if i % 2 else W)
    if f >= 6:
        cv.put(dither(cv.used(), 0.3 if f == 6 else 0.55, f, 0), 0)


def c_burst(cv, f):
    cx, cy = 32, 32
    if f == 0:
        cv.put(disc(cx, cy, 11), G)
        cv.put(disc(cx, cy, 8), W)
        cv.put(halo(disc(cx, cy, 11)), A[1])
        spark(cv, cx, cy, 20, W, G)
        return
    if f <= 3:
        R = [0, 17, 24, 28][f]
        layers = ((1.0, A[0]), (0.86, A[1]), (0.7, A[2]), (0.5, G), (0.3, W))
        for n, (s, col) in enumerate(layers):
            m = blob(cx, cy, R * s, 5 + n, 10, 0.34, 1.0, 0.8)
            if f == 3:
                m -= blob(cx, cy, R * s * (0.45 + 0.1 * n), 9 + n, 7, 0.4)
            if n == 0:
                cv.put(halo(m), O)
            cv.put(m, col)
        for i in range(8):
            a = i * TAU / 8 + f * 0.2
            p1 = pol(cx, cy, a, R * 0.8)
            p2 = pol(cx, cy, a, min(31, R + 6))
            cv.put(taper(p1[0], p1[1], p2[0], p2[1], 1.6, 0.4), G if i % 2 else A[2])
        return
    k = (f - 3) / 4.0
    for i in range(10):
        a = i * TAU / 10 + 0.2
        d = lerp(20, 27, ease(k))
        pr = lerp(7.5, 2.2, k) * (0.8 + 0.2 * (i % 3) / 2.0)
        px, py = pol(cx, cy, a, d)
        m = blob(px, py, pr, i, 5, 0.5) if pr > 4 else disc(px, py, pr)
        if f >= 6:
            m = dither(m, 0.6)
        cv.put(m, T1)
        cv.put(m - shrink(m), A[1])
        cv.put((m - shrink(m)) & (m - shift(m, 1, 1)), A[2])
        if f == 4:
            cv.put(disc(px, py, pr * 0.45), G)
    for i in range(12):
        a = i * TAU / 12 + 0.5
        p = pol(cx, cy, a, lerp(24, 31, k))
        cv.put({(int(p[0]), int(p[1]))}, W if i % 2 else G)


def c_beam(cv, f, cap=False):
    """Meio feixe: o eixo é a borda de baixo (y = 63) e a beirada fica em cima. Azuleja em x (período 32 px).
    `cap`: o trecho da boca, que nasce em ponta arredondada em x = 0."""
    s = [0.12, 0.55, 1.0, 1.0, 1.0, 0.8, 0.45, 0.15][f]
    ph = f * 8

    def yy(d):  # distância ao eixo -> linha
        return 63 - d * s

    for x in range(64):
        wob = math.sin((x + ph) * TAU / 32.0) * 2.5 + math.sin((x - ph * 2) * TAU / 16.0) * 1.2
        edge = 52 + wob
        prof = math.sqrt(max(0.0, 1.0 - ((63.0 - x) / 64.0) ** 2)) if cap else 1.0
        if prof < 0.05:
            continue
        for y in range(64):
            d = (63 - y) / max(s, 0.01) / prof
            if d > edge:
                continue
            if d > edge - 2:
                c = A[2]
            elif d > edge - 8:
                c = T1 if (x + y) % 2 == 0 or d < edge - 5 else 0
            elif d > 34:
                c = T1
            elif d > 22:
                c = A[1]
            elif d > 12:
                c = A[2]
            elif d > 5:
                c = G
            else:
                c = W
            if c:
                cv.g[y][x] = c
        ey = int(63 - (edge + 1) * s * prof)
        if 0 <= ey < 64:
            cv.g[ey][x] = O if s > 0.5 else A[1]
    # riscos de energia correndo
    rng = random.Random(4)
    for i in range(12):
        d = 6 + rng.random() * 40
        x0 = (rng.random() * 64 + ph * (1.0 + (i % 3) * 0.5)) % 64
        ln = 6 + rng.random() * 9
        y = int(yy(d))
        col = W if d > 12 else A[2]
        for x in range(int(x0), int(x0 + ln)):
            if 0 <= y < 64 and (not cap or cv.g[y][x % 64]):
                cv.g[y][x % 64] = col
    # centelhas na beirada
    if s > 0.5:
        for i in range(4):
            x = (i * 16 + ph * 2) % 64
            y = int(yy(55 + (i % 2) * 4))
            if 1 <= y < 63 and not (cap and x < 40):
                cv.put({(x, y), ((x + 1) % 64, y), (x, y - 1)}, G)
    if f >= 6:
        cv.put(dither(cv.used(), 0.3 if f == 6 else 0.55, f, 0), 0)


def c_beamcap(cv, f):
    c_beam(cv, f, True)


COMBO_BIG = [("wave", c_wave, 2), ("burst", c_burst, 1), ("beam", c_beam, 4), ("beamcap", c_beamcap, 14)]


# ---------------------------------------------------------------- peças pequenas (32×32)

def c_foam(cv, f):
    k = f / 7.0
    rng = random.Random(8)
    for i in range(7):
        a = rng.random() * TAU
        d = 2 + ease(k) * (5 + rng.random() * 7)
        p = pol(16, 16, a, d)
        r = (2.6 - k * 1.8) * (0.6 + rng.random() * 0.6)
        if r < 0.6:
            cv.put({(int(p[0]), int(p[1]))}, A[2])
            continue
        m = disc(p[0], p[1] - math.sin(k * PI) * 4, r)
        cv.put(halo(m), A[0])
        cv.put(m, A[2])
        cv.put(m - shift(m, 1, 1), W)


def c_ray(cv, f):
    ln = [8, 18, 24, 24, 22, 18, 14, 9][f]
    r = [1.0, 2.6, 2.8, 2.2, 1.6, 1.2, 0.9, 0.6][f]
    x0 = 30 - ln
    m = taper(30, 16, x0, 16, r, 0.4)
    if f >= 6:
        m = dither(m, 0.6)
    else:
        cv.put(halo(m), A[0])
    cv.put(m, A[2])
    cv.put(taper(30, 16, x0 + ln * 0.4, 16, r * 0.5, 0.3) & m, W)
    cv.put(m - shift(m, 0, -1), A[1])
    if f in (1, 2):
        spark(cv, 28, 16, 3, W, G)


def c_fall(cv, f):
    wob = (f % 2)
    tail = path([(1 + wob * 2, 16), (12, 16), (22, 16)], 0.5, 3.4)
    cv.put(dither(tail, 0.5, f, 0), T1)
    cv.put(path([(8 + wob * 2, 16), (22, 16)], 0.5, 2.6), A[1])
    cv.put(path([(13, 16), (22, 16)], 0.4, 1.6), A[2])
    m = disc(24, 16, 4.6)
    cv.put(halo(m), O)
    cv.put(m, A[1])
    cv.put(m - shift(m, -1, -1), A[0])
    cv.put(disc(25, 15.5, 3.2), A[2])
    cv.put(disc(26, 15.5, 1.8), G)
    cv.put({(26, 15), (27, 15)}, W)
    for i in range(3):
        cv.put({(3 + i * 4 + wob, 12 + ((i * 3 + f) % 3) * 4)}, A[2])


def c_land(cv, f):
    cx, cy = 16, 19
    if f == 0:
        st = star(cx, cy - 1, 6, 9, 3, 0.2)
        cv.put(halo(st), A[2])
        cv.put(st, W)
        return
    k = (f - 1) / 6.0
    rr = lerp(4, 14, ease(k))
    m = ring(cx, cy, rr, lerp(3, 1.2, k), 0.5)
    if f >= 5:
        m = dither(m, [0.7, 0.5, 0.25][f - 5])
    cv.put(m, A[1])
    cv.put(m & shift(m, 0, 1) & ell(cx, cy - 3, 16, 7), A[2])
    cv.put(m - shift(m, 0, -1) - ell(cx, cy - 3, 16, 7), A[0])
    if f <= 2:
        cv.put(ell(cx, cy, rr * 0.6, rr * 0.3), G if f == 1 else T2)
    for i in range(5):
        a = -PI * (i + 0.5) / 5
        p = pol(cx, cy, a, 4 + k * 10, 0.7)
        y = p[1] - math.sin(k * PI) * 7
        if f <= 5:
            cv.put({(int(p[0]), int(y)), (int(p[0]), int(y) - 1)}, G if i % 2 else A[2])


COMBO_SMALL = [("foam", c_foam, 2), ("ray", c_ray, 1), ("fall", c_fall, 5), ("land", c_land, 5)]


# ---------------------------------------------------------------- motivos dos tipos (32×32)

def _fade(cv, f, a=6):
    if f >= a:
        cv.put(dither(cv.used(), 0.35 if f == a else 0.65, f, 0), 0)


def t_normal(cv, f):
    cx, cy = 16, 16
    if f == 0:
        spark(cv, cx, cy, 5, W, B[1])
    elif f <= 2:
        R = 9.5 if f == 1 else 12.5
        m = star(cx, cy, 8, R, R * 0.5, 0.2 * f)
        cv.put(halo(m), O)
        cv.put(m, B[1])
        cv.put(star(cx, cy, 8, R * 0.72, R * 0.36, 0.2 * f), A[2])
        cv.put(star(cx, cy, 8, R * 0.42, R * 0.2, 0.2 * f), W)
    else:
        k = (f - 3) / 4.0
        for i in range(8):
            a = i * TAU / 8 + 0.2
            p1 = pol(cx, cy, a, lerp(7, 12, k))
            p2 = pol(cx, cy, a, lerp(12, 14, k))
            cv.put(taper(p1[0], p1[1], p2[0], p2[1], lerp(1.2, 0.5, k), 0.4), B[1] if i % 2 else A[2])
        if f <= 5:
            cv.put(dither(ring(cx, cy, 4 + (f - 3) * 2, 1.2), 0.75), A[2])


def t_fire(cv, f):
    g = [0.4, 0.75, 1.0, 1.06, 1.0, 1.04, 0.7, 0.4][f]
    sway = math.sin(f * 1.8) * 0.7
    o = flame(16, 28, 6.5 * g, 23 * g, sway, f)
    cv.put(halo(o), O)
    cv.put(o, A[1])
    cv.put(o - shift(o, -1, -1), A[0])
    cv.put(flame(16, 28, 4.6 * g, 16 * g, sway, f) & o, A[2])
    cv.put(flame(16, 28, 2.8 * g, 10 * g, sway, f) & o, B[1])
    cv.put(flame(16, 28, 1.3 * g, 5 * g, sway, f) & o, B[2])
    for i in range(4):
        y = 28 - 23 * g - 1 - ((f * 2 + i * 3) % 6)
        cv.put({(11 + i * 3, int(y))}, B[1] if i % 2 else A[2])


def t_water(cv, f):
    cx, gy = 16, 23
    if f == 0:
        m = disc(cx, 8, 2.6) | poly([(cx - 2, 7), (cx + 2, 7), (cx, 1)])
        solid(cv, m, A, O)
        cv.put({(15, 7)}, W)
        cv.put(ell(cx, gy, 4, 1.5), SH)
        return
    k = (f - 1) / 6.0
    rr = lerp(4, 13, ease(k))
    rg = ring(cx, gy, rr, 2.0 if f < 5 else 1.2, 0.42)
    if f >= 6:
        rg = dither(rg, 0.5)
    cv.put(ell(cx, gy, rr, rr * 0.42), T1) if f < 6 else None
    cv.put(rg, A[1])
    cv.put(rg & ell(cx, gy - 3, 16, 5), A[2])
    if f <= 4:
        h = [0, 9, 14, 12, 7][f]
        for i in range(5):
            u = (i - 2) / 2.0
            x = cx + u * rr * 0.8
            hh = h * (1.0 - 0.35 * abs(u))
            m = taper(x, gy - 1, x + u * 3, gy - hh, 2.0, 0.7)
            cv.put(halo(m), O)
            cv.put(m, A[1])
            cv.put(m - shift(m, 1, 0), A[2])
            cv.put({(int(x + u * 3), int(gy - hh))}, W)
    if f >= 2:
        for i in range(5):
            u = (i - 2) / 2.0
            x = cx + u * (6 + (f - 2) * 2.2)
            y = gy - 12 - math.sin(clamp01((f - 2) / 5.0) * PI) * 8 + abs(u) * 4 + (f - 2) * 1.5
            if f <= 6:
                ball(cv, x, y, 1.6, A, O)
                cv.put({(int(x), int(y) - 1)}, W)


def t_grass(cv, f):
    cx, cy = 16, 16
    r = [3, 6, 8.5, 9.5, 10, 10.5, 11.5, 12.5][f]
    rot = f * 0.75
    for i in range(3):
        a = rot + i * TAU / 3
        tr = arc(cx, cy, r, 1.6, a - 1.3, a - 0.25)
        cv.put(tr, A[2] if f < 6 else T2)
        cv.put(arc(cx, cy, r, 0.8, a - 0.8, a - 0.25), W if f < 5 else A[2])
    for i in range(3):
        a = rot + i * TAU / 3
        p = pol(cx, cy, a, r)
        sz = [0.5, 0.8, 1, 1, 1, 1, 0.85, 0.6][f]
        m = lens(p[0], p[1], 5.2 * sz, 2.4 * sz, a + PI / 2 + 0.3)
        solid(cv, m, A, O)
        q1 = pol(p[0], p[1], a + PI / 2 + 0.3, 4 * sz)
        q2 = pol(p[0], p[1], a + PI / 2 + 0.3, -4 * sz)
        cv.put(taper(q1[0], q1[1], q2[0], q2[1], 0.5) & m, A[0])
    if f <= 4:
        spark(cv, cx, cy, [4, 3, 2, 2, 1][f], W, G)


def t_electric(cv, f):
    gx, gy = 16, 25
    if f <= 3:
        pts = zig(13 + f, 0, gx, gy, 4.5, 5, 20 + f // 2)
        bolt(cv, pts, [0.7, 2.0, 1.5, 0.8][f], A[1], W, O if f in (1, 2) else None)
        if f in (1, 2):
            p = pts[2]
            bolt(cv, zig(p[0], p[1], p[0] + (7 if f == 1 else -7), p[1] + 6, 1.5, 2, f), 0.4, A[1], W)
    if 1 <= f <= 4:
        R = [0, 8, 10, 8, 5][f]
        st = star(gx, gy, 6, R, R * 0.35, f * 0.4)
        cv.put(halo(st), A[1])
        cv.put(st, A[2])
        cv.put(star(gx, gy, 6, R * 0.6, R * 0.2, f * 0.4), W)
    if f >= 3:
        rng = random.Random(f)
        for i in range(4 if f < 6 else 2):
            a = -rng.random() * PI
            p = pol(gx, gy, a, 5 + rng.random() * 8, 0.8)
            bolt(cv, zig(gx, gy, p[0], p[1], 1.8, 3, f * 3 + i), 0.4, A[1], W if f < 6 else A[2])
            cv.put({(int(p[0]), int(p[1]))}, W)


def t_ice(cv, f):
    cx, cy = 16, 16
    r = [2, 5, 8, 11, 12, 12, 12, 12][f]
    m = set()
    core = set()
    for i in range(6):
        a = i * TAU / 6 + PI / 6 + (f * 0.06)
        p = pol(cx, cy, a, r)
        m |= taper(cx, cy, p[0], p[1], 1.1, 0.6)
        core |= taper(cx, cy, p[0], p[1], 0.4)
        if r >= 8:
            for (d, ln) in ((0.55, 3.6), (0.8, 2.4)):
                q = pol(cx, cy, a, r * d)
                for s in (-1, 1):
                    e = pol(q[0], q[1], a + s * 1.0, ln)
                    m |= taper(q[0], q[1], e[0], e[1], 0.6)
    cv.put(halo(m), O)
    cv.put(m, A[1])
    cv.put(m - shift(m, 1, 1), A[2])
    cv.put(core, W)
    cv.put(disc(cx, cy, 2.2), A[2])
    cv.put(disc(cx, cy, 1.2), W)
    if f in (3, 4):
        spark(cv, 10, 8, 3, W, A[2])
    if f == 5:
        spark(cv, 23, 21, 2, W, A[2])
    _fade(cv, f)


def t_fighting(cv, f):
    x = [7, 12, 18, 19, 17, 15, 14, 13][f]
    cy = 16
    if 1 <= f <= 3:
        for (dy, ln) in ((-6, 9), (0, 12), (6, 8)):
            cv.put(rect(x - 9 - ln, cy + dy, x - 9, cy + dy), A[2] if dy else W)
    if 2 <= f <= 5:
        R = [0, 0, 8, 11, 9, 6][f]
        st = star(26, cy, 7, R, R * 0.4, f * 0.3)
        cv.put(halo(st), A[1])
        cv.put(st, C[1])
        cv.put(star(26, cy, 7, R * 0.6, R * 0.25, f * 0.3), C[2])
        cv.put(disc(26, cy, R * 0.2), W)
    # punho: mão fechada com os nós para +x, punho de luva atrás
    cuff = rect(x - 9, cy - 4, x - 6, cy + 4)
    hand = rect(x - 6, cy - 6, x + 3, cy + 5) | disc(x - 1, cy - 5, 2.5) | disc(x - 1, cy + 4, 2.5)
    kn = set()
    for i in range(4):
        kn |= disc(x + 4, cy - 4.5 + i * 3.1, 2.1)
    thumb = ell(x - 1, cy + 5, 4, 2.2)
    m = hand | kn
    cv.put(halo(m | cuff | thumb), O)
    cv.put(cuff, A[1])
    cv.put(cuff - shift(cuff, 0, 1), A[2])
    cv.put(m, B[1])
    cv.put(m - shift(m, -1, -2), B[0])
    cv.put(m - shift(m, 1, 2), B[2])
    for i in range(3):
        cv.put(rect(x + 1, cy - 3 + i * 3, x + 4, cy - 3 + i * 3), B[0])
    cv.put(thumb, B[1])
    cv.put(thumb - shift(thumb, 0, 1), B[2])
    cv.put(halo(thumb) & m, B[0])
    _fade(cv, f)


def t_poison(cv, f):
    cx, gy = 16, 24
    g = [0.5, 0.8, 1, 1, 1, 1, 0.9, 0.75][f]
    pud = blob(cx, gy, 9 * g, 4, 7, 0.4, 0.45, 0.75)
    cv.put(halo(pud), O)
    cv.put(pud, A[1])
    cv.put(pud - shift(pud, -1, -1), A[0])
    cv.put(pud - shift(pud, 1, 1), A[2])
    cv.put(ell(cx - 2, gy - 1, 3 * g, 1), A[2])
    for i, (bx, ph) in enumerate(((9, 0), (16, 3), (22, 5), (13, 6))):
        life = (f + ph) % 8
        y = gy - 3 - life * 2.6
        if life <= 4:
            r = 1.6 + life * 0.5
            b = ring(bx, y, r, 1.0)
            cv.put(disc(bx, y, r), T2)
            cv.put(b, B[1])
            cv.put(b & disc(bx - r, y - r, r * 1.3), B[2])
            cv.put({(int(bx - r * 0.4), int(y - r * 0.4))}, W)
        elif life == 5:
            for j in range(4):
                q = pol(bx, y, j * PI / 2 + 0.7, 3.5)
                cv.put({(int(q[0]), int(q[1]))}, B[2])
    if 2 <= f <= 5:
        # gota escorrendo de cima
        y = 4 + (f - 2) * 5
        m = disc(cx + 5, y, 1.8) | poly([(cx + 3.5, y - 1), (cx + 6.5, y - 1), (cx + 5, y - 6)])
        solid(cv, m, A, O)
    _fade(cv, f)


def t_ground(cv, f):
    gy = 27
    h = [0.25, 0.7, 1.0, 1.0, 1.0, 1.0, 0.8, 0.5][f]
    spikes = ((9, 11, 4.2, -0.25), (23, 12, 4.2, 0.25), (16, 20, 5.5, 0.0))
    for (x, hh, w, lean) in spikes:
        tipx, tipy = x + lean * hh * h, gy - hh * h
        left = poly([(x - w, gy), (tipx, tipy), (x + w * 0.1, gy)])
        right = poly([(x + w * 0.1, gy), (tipx, tipy), (x + w, gy)])
        cv.put(halo(left | right), O)
        cv.put(left, A[2])
        cv.put(right, A[0])
        cv.put(left - shift(left, 2, 0), A[1])
        cv.put(taper(x - w * 0.3, gy - hh * h * 0.4, x + w * 0.2, gy - hh * h * 0.55, 0.5) & left, B[1])
    base = ell(16, gy + 1, 13, 2.6)
    cv.put(base, B[1])
    cv.put(base - shift(base, 0, 1), B[2])
    cv.put(halo(base) - cv.where((A[0], A[1], A[2])), O)
    if f <= 4:
        for i in range(6):
            a = -PI * (i + 0.5) / 6
            p = pol(16, gy - 4, a, 6 + f * 3.2, 0.9)
            y = p[1] + f * f * 0.5
            solid(cv, rock(p[0], y, 1.5, i, 5), B, O)
    if f == 2:
        spark(cv, 16, 6, 3, W, G)
    _fade(cv, f)


def t_flying(cv, f):
    cx = 16
    g = [0.5, 0.8, 1, 1, 1, 1, 0.9, 0.75][f]
    # redemoinho: arcos empilhados que alargam para cima
    for i in range(5):
        y = 27 - i * 5 * g
        rx = (3 + i * 2.3) * g
        a0 = f * 1.1 + i * 1.3
        back = arc(cx + math.sin(f * 0.8 + i) * 1.2, y, rx, 1.2, a0 + PI, a0 + PI + 2.4, 0.38)
        cv.put(back, A[0])
        front = arc(cx + math.sin(f * 0.8 + i) * 1.2, y, rx, 2.0, a0, a0 + 3.4, 0.38)
        cv.put(halo(front), O)
        cv.put(front, A[2])
        cv.put(front - shift(front, 0, 1), W)
        cv.put(front - shift(front, 0, -1), A[1])
    # pena
    a = -0.9 + math.sin(f * 0.9) * 0.5
    px, py = 23 - f * 0.6, 7 + f * 1.2
    m = lens(px, py, 5, 1.8, a)
    cv.put(halo(m), O)
    cv.put(m, B[1])
    cv.put(m - shift(m, 0, -1), B[0])
    q1, q2 = pol(px, py, a, 5.5), pol(px, py, a, -6.5)
    cv.put(taper(q1[0], q1[1], q2[0], q2[1], 0.4), A[0])
    _fade(cv, f)


def t_psychic(cv, f):
    cx, cy = 16, 16
    for (dl, col) in ((0, A[1]), (3, B[1])):
        k = (f - dl) / 5.0
        if 0 <= k <= 1.0:
            m = ring(cx, cy, lerp(6, 14.5, k), 2.0 if k < 0.5 else 1.2)
            if k > 0.6:
                m = dither(m, 0.5)
            cv.put(m, col)
            cv.put(m - shift(m, 1, 1), A[2] if dl == 0 else B[2])
    op = [0.3, 0.7, 1, 1, 1, 1, 0.7, 0.3][f]
    eye = lens(cx, cy, 9, 4.6 * op, 0.0)
    cv.put(halo(eye), O)
    cv.put(eye, W)
    cv.put(eye - shift(eye, 0, -1), A[2])
    iris = disc(cx + math.sin(f * 0.9) * 1.5, cy, 3.4 * op + 0.3) & eye
    cv.put(iris, A[1])
    cv.put(iris - shift(iris, -1, -1), A[0])
    cv.put(disc(cx + math.sin(f * 0.9) * 1.5, cy, 1.5) & eye, O)
    cv.put({(int(cx + math.sin(f * 0.9) * 1.5 - 1), int(cy - 1))}, W)
    for s in (-1, 1):
        cv.put(taper(cx + s * 9, cy, cx + s * 12, cy, 0.6), O)
    if 2 <= f <= 5:
        for i in range(3):
            p = pol(cx, cy, f * 0.8 + i * TAU / 3, 12)
            spark(cv, p[0], p[1], 1, W, B[2])


def t_bug(cv, f):
    cx = 16 + math.sin(f * 0.9) * 2
    cy = 16 + math.cos(f * 1.3) * 1.5
    flap = f % 2
    for s in (-1, 1):
        if flap:
            wing = ell(cx - 1 + s * 1.0, cy - 6, 2.2, 5.5, s * 0.25)
        else:
            wing = ell(cx - 1 + s * 6.5, cy - 4, 6, 2.6, s * 0.35)
        cv.put(halo(wing), O)
        cv.put(wing, C[1])
        cv.put(wing - shift(wing, 1, 1), C[2])
        cv.put(dither(shrink(wing), 0.25, 0, 0), C[0])
    body = ell(cx - 2, cy + 2, 6.5, 4.6)
    head = disc(cx + 5.5, cy + 2, 3.0)
    cv.put(halo(body | head), O)
    cv.put(body, A[1])
    cv.put(body - shift(body, -1, -1), A[0])
    cv.put(body - shift(body, 1, 1), A[2])
    for dx in (-5, -2, 1):
        cv.put({(int(cx + dx), y) for y in range(int(cy - 3), int(cy + 7))} & body, O)
    cv.put(head, B[1])
    cv.put(head - shift(head, 1, 1), B[2])
    cv.put({(int(cx + 7), int(cy + 1))}, W)
    cv.put(taper(cx + 7, cy, cx + 10, cy - 4, 0.5), O)
    cv.put(taper(cx + 6, cy - 0.5, cx + 7, cy - 5, 0.5), O)
    # ferrão e rastro
    cv.put(taper(cx - 8, cy + 2, cx - 12, cy + 3, 1.0, 0.3), B[0])
    for i in range(3):
        cv.put({(int(cx - 13 - i * 2), int(cy + 3 + (i + f) % 2))}, G)
    _fade(cv, f)


def t_rock(cv, f):
    gy = 26
    land = 2
    if f < land:
        y = 17 - (land - f) * 13
        cv.put(ell(16, gy + 1, 4 + f * 3, 1.8), SH)
        m = rock(16, y, 8.5, 5, 8, 0.85)
        solid(cv, m, A, O, 2)
        for dx in (-4, 0, 4):
            cv.put(taper(16 + dx, y - 11, 16 + dx, y - 17, 0.5), C[1])
        return
    k = f - land
    if k <= 1:
        m = rock(16, 17 + (1 if k == 0 else 0), 8.5, 5, 8, 0.72 if k == 0 else 0.85)
        solid(cv, m, A, O, 2)
        cv.put(path(zig(11, 13, 20, 22, 2.0, 4, 3), 0.6) & m, O)
        if k == 1:
            cv.put(path(zig(21, 12, 13, 23, 2.0, 4, 5), 0.6) & m, O)
        if k == 0:
            for s in (-1, 1):
                cv.put(taper(16 + s * 9, gy, 16 + s * 14, gy - 4, 0.7), W)
    else:
        kk = (k - 2) / 3.0
        for i in range(5):
            a = -PI * (i + 0.5) / 5 + 0.1
            p = pol(16, 19, a, 3 + kk * 9 + (i % 2) * 2, 0.9)
            y = p[1] - math.sin(kk * PI) * 4 + kk * 6
            solid(cv, rock(p[0], y, 4.4 - kk * 1.2 - (i % 2), i, 6), A, O)
    if k <= 4:
        for s in (-1, 1):
            m = blob(16 + s * (8 + k * 1.8), gy - 1 - k * 1.6, lerp(4.2, 2, k / 4.0), s + 3, 5, 0.5, 0.85)
            if k >= 3:
                m = dither(m, 0.6)
            cv.put(m, C[1])
            cv.put(m - shift(m, 1, 1), C[2])
    _fade(cv, f, 7)


def t_ghost(cv, f):
    cx = 16 + math.sin(f * 0.9) * 1.5
    cy = 15 - f * 0.5 + 2
    head = disc(cx, cy, 7.5)
    skirt = rect(cx - 7.5, cy, cx + 6.5, cy + 6)
    m = head | skirt
    for i in range(3):
        m |= disc(cx - 5 + i * 5 + (f % 2), cy + 7, 2.6)
    tail = path([(cx + 5, cy + 6), (cx + 9, cy + 10), (cx + 8 + math.sin(f * 1.2) * 2, cy + 14)], 2.4, 0.6)
    m |= tail
    for i in range(2):
        m -= disc(cx - 2.5 + i * 5 + (f % 2), cy + 10, 1.6)
    cv.put(halo(m), O)
    cv.put(m, A[1])
    cv.put(m - shift(m, -2, -2), A[0])
    cv.put(m - shift(m, 2, 2), A[2])
    for s in (-1, 1):
        e = ell(cx + s * 3.2 - 0.5, cy - 1, 1.9, 2.6)
        cv.put(e, W)
        cv.put({(int(cx + s * 3.2 - 0.5), int(cy - 0.5)), (int(cx + s * 3.2 - 0.5), int(cy + 0.5))}, O)
    mouth = ell(cx - 0.5, cy + 4, 2.4, 1.6 + 0.6 * (f % 2))
    cv.put(mouth, B[0])
    cv.put({(int(cx - 1), int(cy + 3))}, C[1])
    if f <= 1:
        cv.put(dither(cv.used(), 0.6 if f == 0 else 0.3, f, 0), 0)
    for i in range(3):
        cv.put({(int(cx - 6 + i * 6), int(cy + 12 + (i + f) % 3))}, G)
    _fade(cv, f)


def t_dragon(cv, f):
    # três garras rasgando em diagonal
    for i in range(3):
        st = i  # quadro em que a garra aparece
        if f < st:
            continue
        k = f - st
        w = [2.6, 3.0, 2.4, 1.8, 1.2, 0.8, 0.6, 0.5][min(k, 7)]
        cx, cy = 9 + i * 7, 16 + (1 - i) * 1.5
        a = PI / 2 - 0.45
        ln = 12 if k > 0 else 8
        m = lens(cx + 2, cy, ln, w, a)
        m |= lens(cx + 1.5, cy, ln, w, a + 0.12)
        if k >= 5:
            m = dither(m, 0.5)
        else:
            cv.put(shift(m, 1, 1), O)
            cv.put(halo(m), A[0])
        cv.put(m, A[1])
        cv.put(lens(cx + 2, cy, ln * 0.9, max(0.5, w * 0.55), a) & m, A[2])
        cv.put(lens(cx + 2, cy, ln * 0.8, max(0.4, w * 0.25), a) & m, W)
        if k <= 2:
            p = pol(cx + 2, cy, a, ln)
            spark(cv, p[0], p[1], 2, B[2], B[1])
            cv.put(disc(p[0], p[1], 1.2), B[1])
    if 3 <= f <= 5:
        for i in range(4):
            cv.put({(6 + i * 6 + (f - 3), 26 + (i % 2) * 2 + (f - 3))}, B[1] if i % 2 else B[2])


def t_dark(cv, f):
    gap = [11, 7, 0.5, 0, 1.5, 4, 6, 8][f]
    cx, cy = 16, 16
    for s in (-1, 1):
        y0 = cy + s * gap
        gum = {p for p in ell(cx, y0 + s * 7, 12.5, 7.5) if (p[1] + 0.5 - y0) * s >= 0}
        cv.put(halo(gum), O)
        cv.put(gum, B[1])
        cv.put(gum - shift(gum, -1, -1), B[0])
        cv.put(gum - shift(gum, 1, 1), A[1])
        cv.put({p for p in gum if abs(p[1] + 0.5 - (y0 + s * 2.5)) < 1.2}, C[0])
        for i in range(5):
            tx = cx - 10 + i * 5 + (2.5 if s > 0 else 0)
            ln = 6.5 if i in (1, 3) or (s > 0 and i in (0, 3)) else 4.5
            tooth = poly([(tx - 2.3, y0 + s * 1.5), (tx + 2.3, y0 + s * 1.5), (tx, y0 - s * ln)])
            cv.put(halo(tooth), O)
            cv.put(tooth, W)
            cv.put({p for p in tooth if p[0] + 0.5 > tx + 0.4}, A[2])
    if f in (2, 3):
        m = lens(cx, cy, 15, 2.0 if f == 2 else 1.2, 0.0)
        cv.put(m, C[1])
        cv.put(lens(cx, cy, 13, 0.7, 0.0), C[2] if f == 2 else C[1])
        for s in (-1, 1):
            spark(cv, cx + s * 13, cy, 3 if f == 2 else 2, W, C[1])
    if f in (3, 4):
        for i in range(6):
            p = pol(cx, cy, i * TAU / 6 + 0.5, 11 + (f - 3) * 3)
            cv.put({(int(p[0]), int(p[1]))}, C[1])
    _fade(cv, f)


def t_steel(cv, f):
    cx, cy = 16, 16
    sc = [0.5, 0.85, 1, 1, 1, 1, 0.9, 0.75][f]
    rot = f * 0.26
    R = 9.5 * sc
    m = disc(cx, cy, R)
    for i in range(8):
        a = rot + i * TAU / 8
        p = pol(cx, cy, a, R + 1.5 * sc)
        c, s = math.cos(a), math.sin(a)
        w = 2.4 * sc
        m |= poly([(p[0] - s * w - c * 3, p[1] + c * w - s * 3), (p[0] - s * w * 0.7 + c * 1.8, p[1] + c * w * 0.7 + s * 1.8),
                   (p[0] + s * w * 0.7 + c * 1.8, p[1] - c * w * 0.7 + s * 1.8), (p[0] + s * w - c * 3, p[1] - c * w - s * 3)])
    hole = disc(cx, cy, 3.4 * sc)
    m -= hole
    cv.put(halo(m), O)
    cv.put(m, A[1])
    cv.put(m - shift(m, -1, -1), A[0])
    cv.put(m - shift(m, 1, 1), A[2])
    rim = ring(cx, cy, 6.3 * sc, 1.2)
    cv.put(rim & m, B[1])
    cv.put(shift(rim, 1, 1) & m & ring(cx, cy, 7.3 * sc, 1.2), A[2])
    # brilho que varre
    sx = -14 + f * 5
    shine = {p for p in m if abs((p[0] - p[1]) - sx) <= 1}
    cv.put(shine, W)
    if 2 <= f <= 4:
        p = pol(cx, cy, -0.8 + f * 0.5, R + 3)
        spark(cv, p[0], p[1], 3, W, C[1])
    for i in range(3):
        p = pol(cx, cy, rot * 3 + i * TAU / 3, R + 5)
        cv.put({(int(p[0]), int(p[1]))}, C[1] if i % 2 else C[2])
    _fade(cv, f)


def t_fairy(cv, f):
    cx, cy = 16, 16
    s = [0.45, 0.85, 1.15, 1.0, 1.05, 1.0, 0.0, 0.0][f]
    if s > 0:
        m = disc(cx - 4.2 * s, cy - 2.5 * s, 5 * s) | disc(cx + 4.2 * s, cy - 2.5 * s, 5 * s)
        m |= poly([(cx - 9 * s, cy - 0.5 * s), (cx + 9 * s, cy - 0.5 * s), (cx, cy + 9.5 * s)])
        cv.put(halo(m), O)
        cv.put(m, A[1])
        cv.put(m - shift(m, -2, -2), A[0])
        cv.put(m - shift(m, 1, 1), A[2])
        cv.put(ell(cx - 4.5 * s, cy - 4 * s, 2.2 * s, 1.4 * s, -0.6), W)
    else:
        k = f - 6
        for i in range(6):
            a = i * TAU / 6 + 0.3
            p = pol(cx, cy, a, 5 + k * 4)
            m = disc(p[0], p[1], 2.2 - k * 0.8)
            cv.put(m, A[1] if i % 2 else A[2])
        spark(cv, cx, cy, 5 - k * 2, W, A[2])
    for i in range(4):
        a = f * 0.7 + i * PI / 2
        p = pol(cx, cy, a, 12.5 + (1.5 if f >= 6 else 0))
        m = star(p[0], p[1], 4, 3.0 if (i + f) % 2 else 2.0, 0.9, 0)
        cv.put(m, B[1])
        cv.put({(int(p[0]), int(p[1]))}, B[2])


TYPE_MOTIFS = [("normal", t_normal), ("fire", t_fire), ("water", t_water), ("grass", t_grass), ("electric", t_electric),
               ("ice", t_ice), ("fighting", t_fighting), ("poison", t_poison), ("ground", t_ground), ("flying", t_flying),
               ("psychic", t_psychic), ("bug", t_bug), ("rock", t_rock), ("ghost", t_ghost), ("dragon", t_dragon),
               ("dark", t_dark), ("steel", t_steel), ("fairy", t_fairy)]

# Paletas dos tipos (ordem de Mastery.TYPES): contorno, A×3, branco, B×3, C×3, T1, T2, brilho, sombra.
TYPE_PALS = [
    ["4a4438", "9a9478", "c8c2a4", "f0ead8", "ffffff", "d08a28", "ffd058", "fff2b0", "6a6a6a", "9a9a9a", "cccccc",
     "c8c2a488", "f0ead8a8", "fff8e0", "00000048"],  # normal
    ["5a1206", "d93a10", "ff7a2a", "ffb040", "ffffff", "ffc93a", "ffe678", "fffbd8", "4a2a20", "7a4a38", "a87860",
     "ff7a2a88", "ffb040a8", "ffe678", "00000048"],  # fire
    ["12325e", "1f6fd0", "3f9fee", "8fd8ff", "ffffff", "5fb8e8", "a8e4ff", "e8faff", "183a8a", "2a56b8", "4a7ae0",
     "3f9fee88", "8fd8ffa8", "c8f0ff", "00000048"],  # water
    ["1d4a26", "2f8a3c", "5fc85a", "b4f08a", "ffffff", "6a4a24", "9a6e3a", "c8a060", "d8508a", "ff8cb8", "ffd0e2",
     "5fc85a88", "b4f08aa8", "d8ffb0", "00000048"],  # grass
    ["5a4406", "d9a514", "ffe14a", "fff7a8", "ffffff", "e87a10", "ffb030", "ffe090", "4a8ad0", "8cc8ff", "d8f0ff",
     "ffe14a88", "fff7a8a8", "fffbd0", "00000048"],  # electric
    ["1f4770", "5aa9d6", "a9e8f7", "e8fbff", "ffffff", "2e6fa8", "4f95cf", "86c8ee", "6f7480", "a0a6b2", "cfd4dc",
     "a9e8f788", "e8fbffa8", "ffffff", "00000048"],  # ice
    ["4a1410", "b8382a", "e8604a", "ffa088", "ffffff", "b87a4a", "f0b888", "ffe0c0", "d89a20", "ffd040", "fff0a0",
     "e8604a88", "ffa088a8", "ffd8c8", "00000048"],  # fighting
    ["2e0e4a", "7a2ab0", "b050e0", "dc98ff", "ffffff", "4a8a1a", "86c83a", "c8f078", "a8a080", "e8e2c8", "ffffff",
     "b050e088", "dc98ffa8", "e8c0ff", "00000048"],  # poison
    ["3a2610", "8a6230", "c89a50", "ecc888", "ffffff", "5a3e1e", "7a5630", "a07840", "a89878", "d4c6a4", "f2ead4",
     "c89a5088", "ecc888a8", "f4dca8", "00000050"],  # ground
    ["3a5a8a", "7aa8e0", "a8ccf8", "dcecff", "ffffff", "aebfd4", "eef4fa", "ffffff", "5a80b8", "86a8d8", "b8d0f0",
     "a8ccf888", "dcecffa8", "ffffff", "00000048"],  # flying
    ["6a1048", "d83a88", "ff6ab0", "ffb0d8", "ffffff", "8a3ad0", "b878f8", "e0c0ff", "4a2a8a", "6a4ab8", "9a7ae0",
     "ff6ab088", "ffb0d8a8", "ffd8ec", "00000048"],  # psychic
    ["2e3a08", "7a9a1a", "a8c82a", "dcf070", "ffffff", "7a4a18", "c08a38", "e8c070", "a8c8d0", "dcf0f8", "ffffff",
     "a8c82a88", "dcf070a8", "eeffa0", "00000048"],  # bug
    ["2e2618", "7a6a4a", "a8966a", "d8c898", "ffffff", "5a4e38", "80705a", "a89878", "a89878", "d4c6a4", "f2ead4",
     "a8966a88", "d8c898a8", "eee0b8", "00000050"],  # rock
    ["1a0e30", "5a3a98", "8a62d0", "c0a0f8", "ffffff", "2a1a50", "402a70", "604a98", "b01838", "ff4060", "ffc0c8",
     "8a62d088", "c0a0f8a8", "d8c0ff", "00000048"],  # ghost
    ["1a1050", "4a3ad0", "7a6aff", "b8b0ff", "ffffff", "d04a2a", "ff8a4a", "ffd098", "2a8a9a", "4ac8d0", "a8f0f0",
     "7a6aff88", "b8b0ffa8", "d0c8ff", "00000048"],  # dragon
    ["0e0a14", "4a3c60", "6e5e8a", "a496c0", "ffffff", "16101e", "2a1e38", "3c2e4c", "9a1030", "e83a50", "ffa8b0",
     "6e5e8a88", "a496c0a8", "c8bce0", "00000050"],  # dark
    ["2a3040", "7a8498", "b0bacc", "e4eaf4", "ffffff", "4a5468", "6a7488", "8e98ac", "e8a020", "ffd860", "fff4c0",
     "b0bacc88", "e4eaf4a8", "ffffff", "00000048"],  # steel
    ["7a1a50", "e860a0", "ff98c8", "ffd0e6", "ffffff", "f0b830", "ffe070", "fff8c8", "b070e0", "d8a8ff", "f0dcff",
     "ff98c888", "ffd0e6a8", "fff0f8", "00000048"],  # fairy
]
