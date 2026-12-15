"""Satélites das reações (32×32, 8 quadros). Mesmos índices de paleta de tools/reaction_fx_art_main.py; o terceiro
campo de SMALL é a paleta usada só na prévia (no jogo cada reação usa a sua)."""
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


def s_zap(cv, f):
    n = [4, 4, 3, 4, 3, 3, 2, 1][f]
    rng = random.Random(30 + f)
    for i in range(n):
        a = rng.random() * TAU
        p = pol(16, 16, a, 4 + rng.random() * 8)
        bolt(cv, zig(16, 16, p[0], p[1], 2.0, 3, f * 5 + i), 0.5 if f else 0.9, B[1], W, B[0] if f < 2 else None)
        cv.put({(int(p[0]), int(p[1]))}, W)
    spark(cv, 16, 16, [6, 4, 3, 3, 2, 2, 1, 1][f], W, B[2])


def s_bolt(cv, f):
    r = [0.5, 1.6, 1.2, 0.9, 0.7, 0.5, 0.5, 0.5][f]
    pts = zig(-1, 16, 33, 16, 4.5, 6, 60 + (f // 2))
    if f < 6:
        bolt(cv, pts, r, B[1], W, B[0] if f in (1, 2) else None)
        if f in (1, 2):
            p = pts[2 + f]
            q = (p[0] + 5, p[1] + (6 if f == 1 else -6))
            bolt(cv, zig(p[0], p[1], q[0], q[1], 1.5, 2, f), 0.4, B[1], W)
    else:
        m = path(pts, 0.8)
        cv.put(dither(m, 0.5 if f == 6 else 0.25, f, 0), B[1])


def s_ripple(cv, f):
    k = f / 7.0
    for (dl, col) in ((0.0, A[1]), (0.3, A[2])):
        kk = k - dl
        if kk < 0:
            continue
        m = ring(16, 18, lerp(2, 14, ease(kk * 1.2)), 1.6 if kk < 0.5 else 1.1, 0.45)
        if kk > 0.55:
            m = dither(m, 0.5)
        cv.put(m, col)
        cv.put(m & shift(m, 0, 1) & ell(16, 14, 16, 6), W if dl == 0 and kk < 0.4 else A[2])
    if f < 3:
        cv.put(ell(16, 18, 3 + f, 1.5), T1)


def s_puff(cv, f):
    k = f / 7.0
    r = lerp(3.5, 8.5, ease(k * 1.5))
    if f < 5:
        m = blob(16, 17, r, 2, 6, 0.5, 0.9)
    else:
        m = set()
        for i in range(5):
            p = pol(16, 16, i * TAU / 5 + 0.3, r * 0.8)
            m |= disc(p[0], p[1], lerp(4.5, 1.5, (f - 4) / 3.0))
    if f >= 6:
        m = dither(m, 0.6 if f == 6 else 0.35)
    cv.put(m, A[1])
    cv.put(m - shift(m, -1, -1), A[0])
    cv.put(m - shift(m, 1, 1), A[2])
    if f < 6:
        cv.put(halo(m), O)


def s_sprout(cv, f):
    g = ease(f / 4.0)
    cv.put(ell(16, 27, 5, 1.6), B[0])
    cv.put(ell(16, 26.5, 3.5, 1), B[1])
    pts = []
    x, y, a = 16.0, 26.0, -PI / 2 - 0.3
    n = max(1, int(round(9 * g)))
    for i in range(n + 1):
        pts.append((x, y))
        x += math.cos(a) * 1.9
        y += math.sin(a) * 1.9
        a += 0.22 + (0.03 * math.sin(f * 1.5) if f > 4 else 0)
    solid(cv, path(pts, 1.5, 0.8), A, O)
    cv.put(path(pts[:3], 1.4), B[1])
    if n >= 4:
        for (i, s) in ((3, -1), (6, 1)):
            if n > i:
                p = pts[i]
                a2 = -PI / 2 + s * 1.2 + (0.2 * math.sin(f * 1.5 + i) if f > 4 else 0)
                gl = min(1.0, (n - i) / 3.0)
                m = lens(p[0] + math.cos(a2) * 3.2 * gl, p[1] + math.sin(a2) * 3.2 * gl, 3.6 * gl, 1.7 * gl, a2)
                solid(cv, m, A, O)
    if f >= 5:
        ball(cv, pts[-1][0], pts[-1][1], 1.8, C, O)
    if f <= 2:
        for s in (-1, 1):
            solid(cv, rock(16 + s * (5 + f * 2), 25 - f * 2 + f * f, 1.3, f), B, O)


def s_leaf(cv, f):
    a = f * TAU / 8
    w = 1.2 + 1.6 * abs(math.cos(f * PI / 4))
    m = lens(16, 16, 6.5, w, a)
    solid(cv, m, A, O)
    cv.put(taper(16 - math.cos(a) * 5, 16 - math.sin(a) * 5, 16 + math.cos(a) * 5, 16 + math.sin(a) * 5, 0.5) & m, A[0])


def s_shard(cv, f):
    ln = [6, 9, 9.5, 9, 8.5, 7.5, 6, 4][f]
    m = kite(15, 16, ln, ln * 0.4, 0.0, 0.7)
    up = {p for p in m if p[1] < 16}
    cv.put(halo(m), O)
    cv.put(m, B[1])
    cv.put(up, A[1])
    cv.put(up - shift(up, 1, 1), A[2])
    cv.put({p for p in m if p[1] == 16}, W)
    if f % 3 == 1:
        spark(cv, 15 + ln * 0.5, 13, 2, W, A[2])
    # rastro
    for i in range(3):
        cv.put({(int(15 - ln * 0.7 - 2 - i * 2), 16 + (i % 2))}, A[2] if i else W)


def s_glint(cv, f):
    r = [1, 3, 5, 6, 5, 3, 2, 1][f]
    spark(cv, 16, 16, r, W, A[2])
    if r >= 5:
        for (dx, dy) in ((-2, -2), (2, -2), (-2, 2), (2, 2)):
            cv.put({(16 + dx, 16 + dy)}, A[2])


def s_wisp(cv, f):
    g = [0.5, 0.8, 1, 1, 1, 1, 0.9, 0.8][f]
    m = ell(16, 17, 10 * g, 3.6 * g) | ell(12, 15, 5 * g, 3 * g) | ell(21, 16, 4 * g, 2.6 * g)
    cv.put(dither(grow(m) - m, 0.5, f, 0), T1)
    cv.put(m, T1)
    cv.put(m - shift(m, 0, 2), T2)
    cv.put(m - shift(m, 0, 1), A[2])
    cv.put(arc(19, 16, 2.6, 1.1, f * 0.8, f * 0.8 + 4.0) & shrink(m), A[2])
    if f >= 5:
        cv.put(dither(cv.used(), [0.3, 0.5, 0.7][f - 5], f, 1), 0)


def s_star(cv, f):
    r = [2, 4.5, 6.5, 6.5, 6, 5.5, 4, 2.5][f]
    m = star(16, 16, 5, r, r * 0.46, -PI / 2 + f * 0.45)
    solid(cv, m, B, O)
    if r > 4:
        cv.put({(15, 14)}, W)
    if f in (1, 2):
        for i in range(5):
            p = pol(16, 16, i * TAU / 5 + 0.3, r + 3)
            cv.put({(int(p[0]), int(p[1]))}, B[2])


def s_crack(cv, f):
    ln = [4, 8, 11, 12, 12, 12, 12, 12][f]
    m = set()
    for i in range(4):
        a = i * TAU / 4 + 0.5 + (i % 2) * 0.3
        p = pol(16, 17, a, ln * (0.75 + 0.25 * (i % 2)), 0.55)
        m |= path(zig(16, 17, p[0], p[1], 1.4, 3, i + 3), 0.9, 0.45)
    if f >= 5:
        m = dither(m, [0.7, 0.5, 0.25][f - 5])
    if f <= 3:
        cv.put(halo(m), A[1] if f < 2 else A[0])
    cv.put(m, O)
    if f == 0:
        spark(cv, 16, 17, 4, W, A[2])


def s_ghostfire(cv, f):
    g = [0.5, 0.8, 1, 1, 1, 1, 0.8, 0.55][f]
    m = flame(16, 24, 5.5 * g, 16 * g, math.sin(f * 1.5) * 0.9, f) | disc(16, 22 - 2 * g, 5 * g)
    cv.put(m, B[1])
    cv.put(m - shift(m, -1, -1), B[0])
    cv.put(m - shrink(m), A[1])
    cv.put((m - shrink(m)) & (m - shift(m, 1, 1)), A[2])
    cv.put(halo(m), O)
    if 1 <= f <= 6:
        for s in (-1, 1):
            cv.put({(16 + s * 2, int(22 - 2 * g)), (16 + s * 2 + (0 if s < 0 else -1) + (1 if s < 0 else 0), int(21 - 2 * g))}, C[1])
            cv.put({(16 + s * 2, int(22 - 2 * g))}, C[2])
    if f >= 6:
        cv.put(scatter(cv.used(), 0.3 if f == 6 else 0.55, f), 0)


def s_flame(cv, f):
    g = [0.35, 0.7, 1.0, 1.05, 1.0, 0.95, 0.65, 0.35][f]
    sway = math.sin(f * 1.8) * 0.7
    o = flame(16, 26, 5.5 * g, 19 * g, sway, f)
    cv.put(halo(o), O)
    cv.put(o, A[1])
    cv.put(o - shift(o, -1, -1), A[0])
    cv.put(flame(16, 26, 3.8 * g, 13 * g, sway, f) & o, A[2])
    cv.put(flame(16, 26, 2.2 * g, 7.5 * g, sway, f) & o, B[1])
    cv.put(flame(16, 26, 1.0 * g, 3.5 * g, sway, f) & o, B[2])
    for i in range(3):
        y = 26 - 19 * g - 2 - ((f * 2 + i * 3) % 7)
        cv.put({(13 + i * 3, int(y))}, B[1] if i % 2 else A[2])


def s_chip(cv, f):
    a = f * 0.8
    r = [4.5, 5, 5, 5, 4.5, 4, 3.2, 2.2][f]
    pts = [pol(16, 16, a + d, r * k) for (d, k) in ((0, 1.2), (1.5, 0.7), (2.6, 1.0), (4.0, 0.8), (5.2, 0.6))]
    m = poly(pts)
    solid(cv, m, B, O)
    if f % 4 == 1:
        spark(cv, 14, 14, 2, W, B[2])
    for i in range(2):
        p = pol(16, 16, a + 3 + i * 2.5, r + 3)
        cv.put({(int(p[0]), int(p[1]))}, A[1])


def s_bubble(cv, f):
    if f <= 4:
        r = 2.5 + f * 0.9
        cv.put(disc(16, 16, r), T2)
        b = ring(16, 16, r, 1.2)
        cv.put(b, B[1])
        cv.put(b & disc(16 - r, 16 - r, r * 1.3), B[2])
        cv.put(b & disc(16 + r, 16 + r, r * 1.1), B[0])
        cv.put({(int(16 - r * 0.45), int(16 - r * 0.45)), (int(16 - r * 0.45) + 1, int(16 - r * 0.45))}, W)
    else:
        k = f - 5
        for i in range(6):
            a = i * TAU / 6 + 0.4
            p1 = pol(16, 16, a, 6 + k * 2.5)
            p2 = pol(16, 16, a, 8 + k * 3)
            cv.put(taper(p1[0], p1[1], p2[0], p2[1], 0.7 if k < 2 else 0.5), B[2] if k == 0 else B[1])
        if k == 0:
            cv.put(dither(ring(16, 16, 6, 1.2), 0.5), B[2])


def s_spore(cv, f):
    wob = math.sin(f * 1.6) * 1.2
    tail = path([(3, 16), (9, 16 - wob), (15, 16 + wob), (21, 16)], 0.6, 2.6)
    cv.put(dither(tail, 0.6, f, 0), T1)
    cv.put(dither(path([(9, 16 - wob), (15, 16 + wob), (21, 16)], 0.5, 1.8), 0.75, f, 1), A[1])
    m = blob(22, 16, 4.6, 3 + f % 2, 5, 0.45)
    solid(cv, m, A, O)
    cv.put({(21, 14), (20, 15)}, W)
    cv.put(disc(23, 17, 1.2), B[1])
    for i in range(3):
        cv.put({(6 + i * 4 - (f % 4), 12 + (i * 5 + f) % 9)}, A[2])


def s_rock(cv, f):
    gy = 25
    land = 2
    y = 20 if f >= land else 20 - (land - f) * 11
    if f < land:
        cv.put(ell(16, gy + 1, 3 + f * 1.5, 1.4), SH)
    k = f - land
    if 0 <= k <= 4:
        for s in (-1, 1):
            m = blob(16 + s * (6 + k * 2.2), gy - 1 - k * 1.5, lerp(4, 1.8, k / 4.0), s + 2, 5, 0.5, 0.85)
            if k >= 3:
                m = dither(m, 0.6)
            cv.put(m, C[1])
            cv.put(m - shift(m, 1, 1), C[2])
            cv.put(m - shift(m, -1, -1), C[0])
    m = rock(16, y + (1 if f == land else 0), 6.2, 7, 7, 0.82 if f != land else 0.7)
    solid(cv, m, A, O)
    cv.put(path([(13, y - 1), (16, y + 1), (18, y - 1)], 0.5) & shrink(m), A[0])
    if f < land:
        for dx in (-3, 0, 3):
            cv.put(taper(16 + dx, y - 9, 16 + dx, y - 14, 0.5), C[1])
    if f == land:
        for s in (-1, 1):
            cv.put(taper(16 + s * 7, gy, 16 + s * 11, gy - 3, 0.6), W)
    if f >= 6:
        cv.put(dither(cv.used(), 0.4 if f == 6 else 0.7, f, 0), 0)


def s_orb(cv, f):
    r = [1.5, 2.6, 3.2, 3.4, 3.2, 3.4, 2.6, 1.6][f]
    cv.put(dither(disc(16, 16, r + 2.5), 0.5, f, 0), T1)
    cv.put(disc(16, 16, r + 1), A[1])
    cv.put(disc(16, 16, r), A[2])
    cv.put(disc(15.5, 15.5, r * 0.5), W)
    if f % 2 == 0:
        spark(cv, 16, 16, int(r + 3), W, A[2])
        cv.put(disc(16, 16, r * 0.7), W)
    for i in range(3):
        cv.put({(16 + (i - 1) * 2, int(16 + r + 3 + i * 2 + (f % 2)))}, A[2] if i else W)


def s_plus(cv, f):
    s = [0.4, 0.8, 1.15, 1.0, 1.0, 1.0, 0.8, 0.5][f]
    h = 6.5 * s
    t = 2.2 * s
    m = rect(16 - t, 16 - h, 16 + t - 1, 16 + h - 1) | rect(16 - h, 16 - t, 16 + h - 1, 16 + t - 1)
    cv.put(halo(m), O)
    cv.put(m, A[1])
    cv.put(m - shift(m, -1, -1), A[0])
    cv.put(m - shift(m, 1, 1), A[2])
    cv.put({(int(16 - t + 1), int(16 - h + 1))}, W)
    if 2 <= f <= 6:
        for i in range(4):
            p = pol(16, 16, i * PI / 2 + PI / 4 + f * 0.25, 9 + (f - 2) * 1.0)
            spark(cv, p[0], p[1], 1 if (i + f) % 2 else 2, W, A[2])


def s_cut(cv, f):
    w = [0.6, 3.0, 2.4, 1.8, 1.2, 0.8, 0.6, 0.5][f]
    ln = [7, 13, 13, 13, 12, 11, 10, 8][f]
    a = -PI / 4
    m = lens(16, 16, ln, w, a)
    if f >= 5:
        m = dither(m, [0.75, 0.5, 0.25][f - 5])
    else:
        cv.put(shift(m, 1, 1), B[1])
        cv.put(halo(m), B[0])
    cv.put(m, A[1])
    cv.put(lens(16, 16, ln * 0.9, max(0.5, w * 0.5), a) & m, W)
    if f in (1, 2):
        p = pol(16, 16, a, ln - 1)
        spark(cv, p[0], p[1], 2, W, A[2])


SMALL = [("zap", s_zap, 0), ("bolt", s_bolt, 0), ("ripple", s_ripple, 0), ("puff", s_puff, 1), ("sprout", s_sprout, 2),
         ("leaf", s_leaf, 2), ("shard", s_shard, 3), ("glint", s_glint, 3), ("wisp", s_wisp, 4), ("star", s_star, 7),
         ("crack", s_crack, 7), ("ghostfire", s_ghostfire, 8), ("flame", s_flame, 9), ("chip", s_chip, 10),
         ("bubble", s_bubble, 11), ("spore", s_spore, 11), ("rock", s_rock, 12), ("orb", s_orb, 13),
         ("plus", s_plus, 13), ("cut", s_cut, 14)]
