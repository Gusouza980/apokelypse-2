"""Desenhos grandes (64×64, 8 quadros) das 16 reações e da Execução. Ver tools/make_reaction_fx_atlas.py.
Índices da paleta de reação: 1 contorno · 2-4 rampa A · 5 branco · 6-8 rampa B · 9-11 rampa C · 12/13 translúcidos ·
14 brilho · 15 sombra."""
import math
import random

from reaction_fx_kit import (Cv, arc, ball, blob, bolt, clamp01, dither, disc, ease, ell, flame, grow, halo, kite, lens,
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


def r_conducao(cv, f):
    t = f / 7.0
    cx, cy = 32, 44
    rx = lerp(9, 27, ease(t * 1.3))
    sy = 0.42
    pud = ell(cx, cy, rx, rx * sy)
    rim = ring(cx, cy, rx - 1, 2.2, sy)
    if f >= 6:
        rim = dither(rim, 0.5 if f == 6 else 0.25)
        pud = dither(pud, 0.5 if f == 6 else 0.2)
    cv.put(pud, T1)
    cv.put(ring(cx, cy, rx * 0.55, 1.2, sy) & pud, T2)
    cv.put(rim, A[1])
    cv.put(rim & shift(rim, 0, 1) & ell(cx, cy - 2, rx, rx * sy), A[2])
    cv.put(halo(rim) - pud, O) if f < 6 else None
    # coroa de gotas
    k = clamp01((f - 1) / 4.0)
    if 1 <= f <= 5:
        for i in range(7):
            a = i * TAU / 7 + 0.3
            h = math.sin(PI * k) * (9 + (i % 3) * 3)
            px, py = pol(cx, cy, a, rx * 0.85, sy)
            ball(cv, px, py - h, 1.8, A, O)
            cv.put({(int(px), int(py - h - 1))}, W)
    # arcos correndo na poça
    if 1 <= f <= 6:
        for i in range(5):
            if (i + f) % 3 == 0:
                continue
            a = i * TAU / 5 + f * 0.9
            p1 = pol(cx, cy, a, rx * 0.2, sy)
            p2 = pol(cx, cy, a + 0.5, rx * 0.98, sy)
            bolt(cv, zig(p1[0], p1[1], p2[0], p2[1], 2.5, 4, f * 10 + i), 0.5, B[1], W if f < 5 else B[2])
            spark(cv, p2[0], p2[1], 2 if f < 5 else 1, W, B[1])
    # o raio que cai
    if f <= 2:
        pts = zig(30 + f * 2, 0, cx, cy - 2, 5.0, 6, 40 + f)
        bolt(cv, pts, [0.6, 2.0, 0.9][f], B[1], W, B[0] if f == 1 else None)
    if f <= 1:
        spark(cv, cx, cy - 2, 5 + f * 3, W, B[2])


def r_vapor(cv, f):
    t = f / 7.0
    cx = 32
    cy = 42 - 12 * ease(t)
    r = lerp(9, 21, ease(t * 1.4))
    if f <= 2:
        # chiado na base: faíscas quentes
        for i in range(6):
            a = -PI * (i + 0.5) / 6
            d = 6 + f * 5
            p = pol(32, 54, a, d, 0.6)
            cv.put(taper(p[0], p[1], p[0] + math.cos(a) * 2, p[1] + math.sin(a) * 2, 0.7), B[1] if i % 2 else B[2])
        cv.put(ell(32, 55, 9 - f * 2, 2), B[0])
    if f < 5:
        m = blob(cx, cy, r, 3, 7, 0.5, 0.85)
    else:
        m = set()
        k = (f - 4) / 3.0
        for i in range(7):
            a = i * TAU / 7 + 0.4
            p = pol(cx, cy, a, r * (0.55 + 0.3 * k), 0.85)
            m |= disc(p[0], p[1] - (i % 3) * 2 * k, lerp(8, 2.6, k) * (0.8 + 0.15 * (i % 3)))
        if f < 7:
            m |= disc(cx, cy, lerp(9, 4, k))
    cv.put(m, A[1])
    cv.put(m - shift(m, -2, -2), A[0])
    cv.put(m - shift(m, 2, 2), A[2])
    cv.put((m - shift(m, 1, 1)) & m, W)
    cv.put(halo(m), O)
    if f < 5:
        # caracóis de vapor
        for (ox, oy, rr, a0) in ((-6, 1, 4.5, 0.6), (6, -3, 3.5, 3.4), (1, 6, 3.0, 2.0)):
            g = r / 21.0
            cv.put(arc(cx + ox * g, cy + oy * g, rr * g, 1.2, a0 + f * 0.5, a0 + f * 0.5 + 3.6) & shrink(m), A[0])
    if f >= 6:
        cv.put(dither(cv.used(), 0.35 if f == 6 else 0.6, f, 0), 0)


def _vine(base, ang, length, curl, n=12):
    pts = []
    x, y = base
    a = ang
    for i in range(n + 1):
        pts.append((x, y))
        x += math.cos(a) * length / n
        y += math.sin(a) * length / n
        a += curl / n * (0.3 + 1.4 * i / n)
    return pts


def r_brotacao(cv, f):
    base = (32, 55)
    g = ease(f / 5.0)
    # terra revolvida
    cv.put(ell(32, 56, 13, 3.5), B[0])
    cv.put(ell(31, 55, 10, 2.2), B[1])
    cv.put(halo(ell(32, 56, 13, 3.5)), O)
    if f <= 2:
        for i in range(5):
            a = -PI * (i + 0.5) / 5
            p = pol(32, 54, a, 8 + f * 5, 0.8)
            solid(cv, rock(p[0], p[1], 2.2 - f * 0.4, i), B, O)
    vines = (((30, 55), -2.25, 30, -2.4), ((32, 55), -1.5, 40, 0.9), ((34, 55), -0.85, 30, 2.6))
    leaves = []
    tips = []
    for vi, (b, ang, ln, curl) in enumerate(vines):
        pts = _vine(b, ang, ln, curl)
        k = max(1, int(round(12 * g)))
        seg = pts[:k + 1]
        m = path(seg, 2.4, 1.0)
        solid(cv, m, A, O)
        root = path(seg[:max(2, int(len(seg) * 0.35))], 2.4, 1.9)
        cv.put(root, B[1])
        cv.put(root - shift(root, 1, 1), B[2])
        cv.put(root - shift(root, -1, -1), B[0])
        tips.append(seg[-1])
        for li in (4, 7, 10):
            if k >= li + 1:
                leaves.append((pts[li], li + vi, min(1.0, (k - li) / 3.0)))
    for (p, s, grown) in leaves:
        a = (0.4 if s % 2 else PI - 0.4) + (s % 3) * 0.25 - 0.6
        d = 4.0 * grown
        m = lens(p[0] + math.cos(a) * d, p[1] + math.sin(a) * d, 4.2 * grown, 2.0 * grown, a)
        solid(cv, m, A, O)
        cv.put(taper(p[0], p[1], p[0] + math.cos(a) * d * 1.6, p[1] + math.sin(a) * d * 1.6, 0.5) & m, A[0])
    if f >= 5:
        # flor na ponta do meio e botões nas outras
        tx, ty = tips[1]
        pr = 2.6 if f >= 6 else 1.6
        for i in range(5):
            a = i * TAU / 5 - PI / 2
            p = pol(tx, ty, a, pr + 0.6)
            ball(cv, p[0], p[1], pr, C, O)
        cv.put(disc(tx, ty, 1.6), G)
        for (tx, ty) in (tips[0], tips[2]):
            ball(cv, tx, ty, 2.0, C, O)
    if 2 <= f <= 6:
        rng = random.Random(f)
        for i in range(4):
            spark(cv, 14 + rng.random() * 36, 14 + rng.random() * 30, 1, W, T2)


def r_estilhaco(cv, f):
    spikes = ((32, 52, 32, 12, 7.5), (26, 52, 17, 26, 5.5), (38, 52, 47, 28, 5.5), (30, 53, 23, 40, 4.0),
              (35, 53, 42, 42, 4.0))
    if f <= 1:
        cv.put(ell(32, 54, 16, 3), SH)
        for n, (bx, by, tx, ty, w) in enumerate(spikes[1:] + spikes[:1]):
            dx, dy = tx - bx, ty - by
            ln = math.hypot(dx, dy)
            nx, ny = -dy / ln, dx / ln
            mx, my = bx + dx * 0.3, by + dy * 0.3
            left = poly([(bx, by), (mx + nx * w, my + ny * w), (tx, ty)])
            right = poly([(bx, by), (mx - nx * w, my - ny * w), (tx, ty)])
            base = poly([(bx - w * 0.7, by), (mx + nx * w, my + ny * w), (mx - nx * w, my - ny * w), (bx + w * 0.7, by)])
            cv.put(halo(left | right | base), O)
            cv.put(base, B[1])
            cv.put(right, A[1])
            cv.put(left, B[2] if n % 2 else B[1])
            cv.put(taper(bx, by, tx, ty, 0.6), A[2])
            cv.put(taper(mx - nx * w * 0.5, my - ny * w * 0.5, tx, ty, 0.5), W)
        spark(cv, 24, 16, 3, W, A[2])
        if f == 1:
            for (x0, y0, x1, y1) in ((32, 18, 30, 50), (22, 30, 34, 40), (44, 32, 33, 44)):
                cv.put(path(zig(x0, y0, x1, y1, 2.5, 5, x0), 0.6), O)
            cv.put(halo(grow(cv.used())) , W)
        return
    k = (f - 1) / 6.0
    puff = blob(32, 38, lerp(13, 6, k), 4, 7, 0.4)
    if f <= 4:
        cv.put(dither(puff, 0.75 - 0.2 * (f - 2)), T2)
        cv.put(dither(shrink(shrink(puff)), 0.5), W)
    for i in range(10):
        a = i * TAU / 10 + 0.3 + (i % 3) * 0.12
        d = lerp(5, 27, ease(k)) * (0.75 + 0.25 * ((i * 7) % 4) / 3.0)
        ln = lerp(9.5, 3.5, k) * (0.7 + 0.3 * (i % 3) / 2.0)
        px, py = pol(32, 36, a, d)
        py += k * k * 6
        m = kite(px, py, ln, ln * 0.42, a + k * (1.5 if i % 2 else -1.5), 0.6)
        solid(cv, m, B if i % 3 == 0 else A, O)
        if i % 4 == f % 4 and f < 7:
            spark(cv, px - 1, py - 1, 2, W, A[2])
    for i in range(8):
        a = i * TAU / 8 + 0.9
        px, py = pol(32, 36, a, lerp(8, 30, k))
        cv.put({(int(px), int(py))}, W if i % 2 else A[2])


def r_nevoa(cv, f):
    g = [0.5, 0.8, 1.0, 1.0, 1.0, 1.0, 0.9, 0.7][f]
    bands = ((21, 1, 20, 5), (33, -1, 27, 9), (46, 1, 18, 13))
    for n, (y, d, rx, sd) in enumerate(bands):
        rng = random.Random(sd)
        x = 32 + d * (f - 3.5) * 2.4
        m = set()
        for i in range(7):
            u = (i / 6.0 - 0.5) * 2.0
            rr = (6.8 - abs(u) * 3.8) * g * rng.uniform(0.85, 1.15)
            m |= ell(x + u * rx * g, y + rng.uniform(-1.5, 1.5) + math.sin(f * 0.9 + i) * 0.8, rr * 1.5, rr * 0.82)
        fr = grow(grow(m)) - m
        cv.put(dither(fr, 0.5, f, n), T1)
        cv.put(m, T1)
        cv.put(m - shift(m, 0, 3), T2)
        cv.put(m - shift(m, 0, 1), A[2])
        cv.put(dither(m - shift(m, 0, -2), 0.5, f, 0), B[2])
        # fiapo em caracol
        hx = x + d * rx * 0.55 * g
        cv.put(arc(hx, y, 3.2 * g, 1.2, f * 0.7, f * 0.7 + 4.2) & shrink(m), A[2])
        cv.put(arc(x - d * rx * 0.4 * g, y + 1, 2.4 * g, 1.2, 2 + f * 0.7, 6 + f * 0.7) & shrink(m), B[2])
    if f >= 6:
        cv.put(dither(cv.used(), 0.35 if f == 6 else 0.6, 1, f), 0)
    # setas para baixo: ataque mais fraco
    if 2 <= f <= 6:
        for (x, y0) in ((20, 26), (44, 36)):
            y = y0 + (f - 2) * 2
            ch = path([(x - 4, y - 3), (x, y + 1), (x + 4, y - 3)], 1.3)
            cv.put(halo(ch), B[0])
            cv.put(ch, A[2] if f < 6 else A[1])
            cv.put(shift(path([(x - 3, y - 3), (x, y), (x + 3, y - 3)], 0.5), 0, -1), W)


def r_sobrecarga(cv, f):
    cx, cy = 32, 34
    if f == 0:
        cv.put(disc(cx, cy, 9), B[1])
        cv.put(disc(cx, cy, 6.5), W)
        cv.put(halo(disc(cx, cy, 9)), A[1])
        spark(cv, cx, cy, 15, W, B[1])
        return
    if f <= 2:
        R = 15 if f == 1 else 21
        layers = ((1.0, A[0]), (0.84, A[1]), (0.66, A[2]), (0.46, B[1]), (0.26, W))
        for n, (s, col) in enumerate(layers):
            m = blob(cx, cy, R * s, 5 + n, 9, 0.36, 1.0, 0.78)
            if n == 0:
                cv.put(halo(m), O)
            cv.put(m, col)
        for i in range(7):
            a = i * TAU / 7 + f * 0.45
            p1 = pol(cx, cy, a, R * 0.45)
            p2 = pol(cx, cy, a + 0.12, R + 7 + (i % 2) * 3)
            bolt(cv, zig(p1[0], p1[1], p2[0], p2[1], 3.0, 4, i + f * 9), 0.8, B[1], W, B[0])
        return
    k = (f - 3) / 4.0
    if f == 3:
        cv.put(dither(disc(cx, cy, 13), 0.5), A[2])
        cv.put(dither(disc(cx, cy, 8), 0.5, 1, 1), B[1])
    for i in range(9):
        a = i * TAU / 9 + 0.2
        d = lerp(15, 27, ease(k)) * (0.9 + 0.1 * (i % 2))
        pr = lerp(8.5, 2.4, k) * (0.8 + 0.2 * (i % 3) / 2.0)
        px, py = pol(cx, cy, a, d)
        py -= k * 4
        m = blob(px, py, pr, i, 5, 0.5) if pr > 4 else disc(px, py, pr)
        solid(cv, m, C, O)
        if f <= 4:
            cv.put(disc(px - math.cos(a) * 2, py - math.sin(a) * 2, pr * 0.5), A[1] if f == 3 else A[0])
            cv.put(disc(px - math.cos(a) * 2, py - math.sin(a) * 2, pr * 0.25), A[2] if f == 3 else A[1])
    for i in range(10):
        a = i * TAU / 10 + 0.7
        px, py = pol(cx, cy, a, lerp(20, 31, k))
        cv.put({(int(px), int(py)), (int(px) + 1, int(py))} if f < 6 else {(int(px), int(py))}, B[1] if i % 2 else A[2])
    if f <= 4:
        for i in range(3):
            a = i * TAU / 3 + f
            p1 = pol(cx, cy, a, 6)
            p2 = pol(cx, cy, a + 0.3, 20)
            bolt(cv, zig(p1[0], p1[1], p2[0], p2[1], 2.5, 4, i + f * 5), 0.5, B[1], W)


def r_curto(cv, f):
    cx, cy = 32, 38
    # laço de cipó com espinhos
    base = ring(cx, cy + 8, 19, 3.0, 0.42)
    arch1 = path([pol(cx, cy + 8, PI + 0.15 + i * (PI - 0.3) / 10, 19, 1.25) for i in range(11)], 1.7)
    arch2 = path([(cx - 9 + i * 1.8, cy + 13 - math.sin(i * PI / 10) * 30) for i in range(11)], 1.5)
    arch3 = path([(cx + 15 - i * 3.0, cy + 2 - math.sin(i * PI / 10) * 12 - i * 0.6) for i in range(11)], 1.4)
    parts = [base] if f == 0 else [arch3, arch1, arch2, base]
    for m in parts:
        solid(cv, m, A, O)
    if f >= 1:
        for i in range(9):
            a = PI + 0.3 + i * (PI - 0.6) / 8
            p = pol(cx, cy + 8, a, 19, 1.25)
            q = pol(cx, cy + 8, a, 23, 1.25)
            cv.put(taper(p[0], p[1], q[0], q[1], 1.1, 0.4), A[2])
    nodes = [pol(cx, cy + 8, PI + 0.35 + i * (PI - 0.7) / 4, 19, 1.25) for i in range(5)] + [(cx, cy + 14), (cx - 6, cy - 2),
                                                                                         (cx + 8, cy + 2)]
    rng = random.Random(100 + f)
    n_arcs = [0, 2, 4, 4, 3, 4, 3, 1][f]
    for i in range(n_arcs):
        p, q = rng.sample(nodes, 2)
        bolt(cv, zig(p[0], p[1], q[0], q[1], 3.2, 5, f * 7 + i), 0.75, B[1], W, B[0])
        spark(cv, q[0], q[1], 3 if i % 2 else 2, W, B[2])
        spark(cv, p[0], p[1], 2, W, B[2])
    if f in (1, 5):
        spark(cv, cx, cy - 4, 8, W, B[2])
    for i in range(5):
        a = rng.random() * TAU
        p = pol(cx, cy, a, 22 + rng.random() * 7)
        cv.put({(int(p[0]), int(p[1]))}, B[2] if i % 2 else W)


def r_colapso(cv, f):
    cx, gy = 32, 46
    # rachaduras no chão
    crack_len = [8, 15, 19, 20, 20, 20, 20, 20][f]
    cr = set()
    for i in range(6):
        a = i * TAU / 6 + 0.35
        p = pol(cx, gy, a, crack_len * (0.8 + 0.2 * (i % 2)), 0.5)
        cr |= path(zig(cx, gy, p[0], p[1], 1.6, 4, i), 1.0, 0.5)
    if f >= 6:
        cr = dither(cr, 0.5 if f == 6 else 0.25)
    cv.put(halo(cr), C[0])
    cv.put(cr, O)
    if f <= 1:
        m = star(cx, gy - 2, 8, 17 - f * 3, 7 - f * 2, 0.2)
        cv.put(halo(m), A[1])
        cv.put(m, W)
        for i in range(8):
            a = i * TAU / 8 + 0.2
            p1 = pol(cx, gy - 2, a, 19)
            p2 = pol(cx, gy - 2, a, 24 + f * 3)
            cv.put(taper(p1[0], p1[1], p2[0], p2[1], 0.7), A[2])
    if f >= 1:
        oy = 22
        sc = [0, 0.6, 1, 1, 1, 1, 0.85, 0.6][f]
        order = []
        for i in range(5):
            a = i * TAU / 5 + f * 0.6
            order.append((math.sin(a), a))
        order.sort()
        swirl_done = False
        for (s, a) in order:
            if s >= 0 and not swirl_done:
                swirl_done = True
                # espiral de tontura no meio
                pts = []
                for j in range(14):
                    aa = j * 0.75 + f * 0.8
                    pts.append(pol(cx, oy + 3, aa, 0.8 + j * 0.55, 0.7))
                cv.put(path(pts, 0.8), A[1])
                cv.put(path(pts[:8], 0.5), W)
            px, py = pol(cx, oy, a, 21, 0.36)
            r = (3.3 if s < 0 else 5.2) * sc
            m = star(px, py, 5, r, r * 0.45, -PI / 2 + f * 0.5)
            # rastro
            tr = arc(cx, oy, 21, 1.4, a - 0.75, a - 0.2, 0.36)
            cv.put(tr, B[0] if s < 0 else B[2])
            if s < 0:
                cv.put(m, B[0])
                cv.put(halo(m), O)
            else:
                solid(cv, m, B, O)
                cv.put({(int(px) - 1, int(py) - 1)}, W)


def r_pesadelo(cv, f):
    cx, cy = 32, 36
    g = [0.4, 0.72, 0.95, 1.0, 1.0, 1.0, 0.92, 0.8][f]
    body = blob(cx, cy + 3, 17 * g, 8, 8, 0.5, 0.85)
    fl = set()
    for n, (ox, w, h, ph) in enumerate(((-11, 5.5, 15, 0.0), (0, 6.5, 21, 1.5), (11, 5.5, 16, 3.0), (-5, 4, 11, 4.0),
                                         (6, 4, 12, 5.2))):
        sway = math.sin(f * 1.6 + ph) * 0.9
        fl |= flame(cx + ox * g, cy - 4 * g, w * g, h * g, sway, f + n)
    m = body | fl
    cv.put(m, B[1])
    cv.put(m - shift(m, -2, -2), B[0])
    edge = m - shrink(m)
    cv.put(edge & (m - shift(m, 1, 1)), A[1])
    cv.put((m - shift(m, 2, 2)) - edge, B[2])
    cv.put(halo(m), O)
    cv.put(halo(grow(m)) , A[0]) if 2 <= f <= 5 else None
    if 2 <= f <= 6:
        op = [0, 0, 0.4, 1.0, 1.0, 1.0, 0.5][f]
        for s in (-1, 1):
            ex = cx + s * 7
            eye = poly([(ex - s * 5, cy - 1 - 3.2 * op), (ex + s * 4.5, cy + 1.5 - 1.2 * op), (ex + s * 4, cy + 1.5 + 1.5 * op),
                        (ex - s * 4, cy + 1 + 1.2 * op)])
            eye |= taper(ex - s * 5, cy - 1, ex + s * 4, cy + 2, 0.6)
            cv.put(halo(eye), O)
            cv.put(eye, C[1])
            cv.put(eye - shift(eye, 0, 1), C[2])
            if op > 0.6:
                cv.put({(int(ex), int(cy + 1)), (int(ex), int(cy))}, O)
                cv.put({(int(ex - s * 2), int(cy - 1))}, W)
    if 3 <= f <= 5:
        pts = [(cx - 9, cy + 8), (cx - 6, cy + 11), (cx - 3, cy + 8), (cx, cy + 11), (cx + 3, cy + 8), (cx + 6, cy + 11),
               (cx + 9, cy + 8)]
        mouth = poly(pts + [(cx + 7, cy + 13), (cx, cy + 14.5), (cx - 7, cy + 13)])
        cv.put(mouth, O)
        cv.put(path(pts, 0.6), A[2])
    if f >= 6:
        cv.put(scatter(cv.used(), 0.3 if f == 6 else 0.6, f), 0)
    # fiapos que se soltam
    for i in range(6):
        a = i * TAU / 6 + 0.5
        p = pol(cx, cy, a, 20 * g + f * 1.2, 0.9)
        cv.put(disc(p[0], p[1] - f, 1.3 if f < 6 else 0.8), B[1] if i % 2 else A[0])


def r_incendio(cv, f):
    g = [0.45, 0.8, 1.0, 1.06, 1.0, 1.04, 0.72, 0.4][f]
    by = 55
    # folhas queimadas na base
    for (x, a) in ((20, 0.3), (44, -0.3), (30, 0.0)):
        m = lens(x, by, 6, 2.2, a)
        cv.put(m, C[0])
        cv.put(halo(m), O)
        cv.put(m - shift(m, 0, 1), C[1] if f < 3 else A[0])
    tongues = ((-12, 7.5, 23, 0.0), (12, 7.5, 25, 2.1), (0, 10, 37, 4.0))
    shapes = []
    for (off, w, h, ph) in tongues:
        sway = math.sin(f * 1.7 + ph) * 0.7
        shapes.append((off, w * g, h * g, sway, f * 1.3 + ph))
    outer = set()
    for (off, w, h, sway, sd) in shapes:
        outer |= flame(32 + off, by, w, h, sway, sd)
    cv.put(halo(outer), O)
    cv.put(outer, A[1])
    cv.put(outer - shift(outer, -2, -1), A[0])
    for (s, col) in ((0.7, A[2]), (0.45, B[1]), (0.22, B[2])):
        m = set()
        for (off, w, h, sway, sd) in shapes:
            m |= flame(32 + off, by, w * s, h * s * (0.95 if s > 0.5 else 0.85), sway, sd)
        cv.put(m & outer, col)
    # línguas soltas e brasas
    rng = random.Random(5)
    for i in range(9):
        x = 12 + rng.random() * 40
        sp = 2.5 + rng.random() * 3
        y = by - 10 - ((f + i * 3) % 8) * sp - rng.random() * 8
        if y < 4:
            continue
        if i % 3 == 0 and f < 6:
            m = flame(x, y + 3, 1.8, 5, math.sin(f + i), i)
            cv.put(m, A[1])
            cv.put(shift(m, 0, 1) & m, A[2])
        else:
            cv.put({(int(x), int(y))}, B[1] if i % 2 else A[2])
    if f >= 6:
        for i in range(3):
            m = disc(22 + i * 10, by - 30 * g - 8 - i * 3, 3.5 - i * 0.5)
            cv.put(dither(m, 0.6), C[0])


def _crack_x(y):
    ph = (y % 8)
    return 32 + (ph - 2 if ph < 4 else 6 - ph) * 1.2


def r_fratura(cv, f):
    pts = [(18, 14), (25, 12), (32, 15), (39, 12), (46, 14), (46, 32), (41, 44), (32, 52), (23, 44), (18, 32)]
    m = poly(pts)
    d = [0, 0, 2, 5, 8, 11, 13, 14][f]
    drop = [0, 0, 0, 1, 3, 6, 10, 15][f]
    if f >= 2:
        # estouro vermelho na fenda
        k = f - 2
        if k <= 2:
            R = 13 + k * 5
            st = star(32, 32, 7, R, R * 0.38, 0.3 + k * 0.2)
            cv.put(halo(st), O)
            cv.put(st, A[1] if k < 2 else A[0])
            cv.put(star(32, 32, 7, R * 0.68, R * 0.26, 0.3 + k * 0.2), A[2] if k < 2 else A[1])
            if k == 0:
                cv.put(star(32, 32, 7, R * 0.4, R * 0.15, 0.3), W)
        else:
            for i in range(7):
                a = i * TAU / 7 + 0.3
                p1 = pol(32, 32, a, 12 + k * 3)
                p2 = pol(32, 32, a, 17 + k * 3.5)
                cv.put(taper(p1[0], p1[1], p2[0], p2[1], 1.0, 0.4), A[1] if k < 5 else A[0])
    for s in (-1, 1):
        half = {(x, y) for (x, y) in m if (x + 0.5 < _crack_x(y)) == (s < 0)}
        half = shift(half, s * d, drop + (0 if s < 0 else d // 4))
        if not half:
            continue
        cv.put(halo(half), O)
        cv.put(half, B[1])
        cv.put(half - shift(half, -2, -2), B[0])
        cv.put(half - shift(half, 2, 2), B[2])
        inner = shrink(shrink(shrink(half)))
        cv.put(inner - shrink(inner), B[0])
        cv.put(shift(inner - shrink(inner), 1, 1) & inner, B[2])
        if f >= 6:
            cv.put(dither(half | halo(half), 0.4 if f == 6 else 0.7, f, 0), 0)
    if f == 0:
        spark(cv, 23, 18, 4, W, B[2])
        cv.put(taper(22, 22, 30, 40, 1.2), B[2])
    if f == 1:
        ck = {(int(_crack_x(y)), y) for y in range(13, 53)}
        cv.put(grow(ck) & m, A[1])
        cv.put(ck & m, O)
        cv.put(halo(m), W)
    if f >= 2:
        rng = random.Random(2)
        for i in range(7):
            a = rng.random() * TAU
            dd = 6 + (f - 2) * (3.5 + rng.random() * 2)
            px, py = pol(32, 32, a, dd)
            py += (f - 2) ** 2 * 0.5
            sz = 2.6 - (f - 2) * 0.25
            if sz > 0.8:
                solid(cv, rock(px, py, sz, i, 5), B, O)


def _skull(cv, cx, cy, s=1.0):
    cr = ell(cx, cy - 1, 7.5 * s, 6.5 * s)
    jaw = rect(cx - 4 * s, cy + 3 * s, cx + 3 * s, cy + 8 * s)
    m = cr | jaw
    cv.put(halo(m), O)
    cv.put(m, C[1])
    cv.put(m - shift(m, -2, -2), C[0])
    cv.put(m - shift(m, 1, 1), C[2])
    for sx in (-1, 1):
        e = ell(cx + sx * 3.2 * s - 0.5, cy + 0.5, 2.3 * s, 2.6 * s)
        cv.put(e, O)
        cv.put({(int(cx + sx * 3.2 * s - 0.5), int(cy + 0.5))}, A[2])
    cv.put({(int(cx - 1), int(cy + 4 * s)), (int(cx), int(cy + 4 * s)), (int(cx - 1), int(cy + 3 * s))}, O)
    if s >= 0.9:
        for x in (-3, -1, 1):
            cv.put({(int(cx + x), int(cy + 7)), (int(cx + x), int(cy + 8))}, O)


def r_praga(cv, f):
    cx, cy = 32, 34
    g = ease(f / 3.0)
    R = lerp(9, 23, g)
    cloud = blob(cx, cy + 2, R, 11, 9, 0.42, 0.82)
    if f >= 6:
        cloud = dither(cloud, 0.6 if f == 6 else 0.3, f, 1)
    cv.put(cloud, T1)
    rim = cloud - shrink(shrink(cloud))
    cv.put(rim, A[1])
    cv.put(rim & (cloud - shift(cloud, 1, 1)), A[2])
    cv.put(rim & (cloud - shift(cloud, -1, -1)), A[0])
    cv.put(dither(shrink(shrink(shrink(cloud))), 0.25, f, 0), T2)
    if f < 6:
        cv.put(halo(cloud), O)
    if 2 <= f <= 6:
        if f == 2:
            cv.put(disc(cx, cy, 10), W)
        _skull(cv, cx, cy - (f - 2), 0.75 if f == 2 else 1.0)
        if f == 6:
            cv.put(dither(cv.where((O, C[0], C[1], C[2])), 0.5), T1)
    rng = random.Random(9)
    for i in range(8):
        a = rng.random() * TAU
        dd = R * (0.7 + rng.random() * 0.5)
        px, py = pol(cx, cy, a, dd, 0.85)
        py -= f * (0.8 + rng.random())
        life = (f + i * 3) % 8
        if life < 5:
            rr = 1.6 + life * 0.45
            b = ring(px, py, rr, 1.0)
            cv.put(disc(px, py, rr), T2)
            cv.put(b, B[1])
            cv.put(b & disc(px - rr, py - rr, rr * 1.2), B[2])
            cv.put({(int(px - rr * 0.4), int(py - rr * 0.4))}, W)
        elif life == 5:
            for j in range(4):
                q = pol(px, py, j * PI / 2 + 0.7, 4)
                cv.put({(int(q[0]), int(q[1]))}, B[2])


def r_soterramento(cv, f):
    gy = 53
    rocks = ((23, 45, 9.5, 1, 1), (41, 46, 8.5, 2, 2), (32, 34, 11, 3, 3))
    for (x, y, r, land, sd) in rocks:
        if f < land:
            cv.put(ell(x, gy + 1, r * (0.4 + 0.25 * f), 2.2), SH)
    # poeira atrás
    for (x, y, r, land, sd) in rocks:
        k = f - land
        if 0 <= k <= 4:
            for s in (-1, 1):
                px = x + s * (r + 1 + k * 4.5)
                py = gy - 2 - k * 2.2
                pr = lerp(6.5, 2.5, k / 4.0)
                m = blob(px, py, pr, sd + s, 5, 0.5, 0.85)
                if k >= 3:
                    m = dither(m, 0.6)
                cv.put(m, C[1])
                cv.put(m - shift(m, 1, 1), C[2])
                cv.put(m - shift(m, -1, -1), C[0])
    for (x, y, r, land, sd) in rocks:
        yy = y if f >= land else y - (land - f) * 24
        if f == land:
            yy = y + 1
        if yy < -r:
            continue
        m = rock(x, yy, r, sd + 20, 8, 0.82 if f != land else 0.72)
        solid(cv, m, A, O, 2)
        # facetas
        cv.put(path(zig(x - r * 0.5, yy - r * 0.1, x + r * 0.3, yy + r * 0.5, 1.5, 3, sd), 0.5) & shrink(m), A[0])
        cv.put(path([(x - r * 0.1, yy - r * 0.6), (x + r * 0.2, yy - r * 0.1)], 0.5) & shrink(m), B[1])
        if f < land:
            for dx in (-r * 0.5, 0, r * 0.5):
                cv.put(taper(x + dx, yy - r - 3, x + dx, yy - r - 11, 0.6), C[1])
        if f == land:
            for s in (-1, 1):
                cv.put(taper(x + s * (r + 1), gy, x + s * (r + 6), gy - 4, 0.8), W)
                cv.put(taper(x + s * (r - 2), gy + 1, x + s * (r + 7), gy + 1, 0.7), W)
    # pedrinhas que saltam
    for i in range(6):
        k = f - 1 - (i % 3)
        if 0 <= k <= 4:
            s = -1 if i % 2 else 1
            px = 32 + s * (10 + k * 4 + (i % 3) * 3)
            py = gy - 3 - math.sin(k / 4.0 * PI) * (8 + i)
            solid(cv, rock(px, py, 2.0, i, 5), B, O)


def r_colheita(cv, f):
    px, py = 32, 40
    a0 = -2.75
    th = lerp(a0, 0.45, ease(f / 3.0))
    R = 23
    # rastro em meia-lua
    if f <= 5:
        w = [5, 8, 9, 8, 5, 2.5][f]
        end = th if f <= 3 else 0.45
        start = a0 if f <= 2 else lerp(a0, 0.45, (f - 2) / 4.0)
        sw = arc(px, py, R - 2, w, start, end + 0.01)
        sw2 = arc(px, py, R + w * 0.5 - 2.5, 2.0, start + 0.1, end + 0.01)
        if f >= 4:
            sw = dither(sw, 0.6)
        cv.put(sw, T1)
        cv.put(sw2, A[2])
        cv.put(sw & shift(sw2, 1, 1), W)
    if f <= 4:
        # foice: cabo e lâmina curva
        hx, hy = pol(px, py, th, 5)
        gx, gy = pol(px, py, th, 17)
        handle = taper(hx, hy, gx, gy, 1.6, 1.4)
        bx, by = pol(px, py, th + 0.42, 22)
        blade = disc(bx, by, 10.5) - disc(bx - math.cos(th + 0.1) * 4.2, by - math.sin(th + 0.1) * 4.2, 9.8)
        blade = {p for p in blade if (p[0] + 0.5 - px) * math.cos(th + 0.42 - PI / 2) + (p[1] + 0.5 - py) * math.sin(
            th + 0.42 - PI / 2) < 12}
        if f == 4:
            handle = dither(handle, 0.5)
            blade = dither(blade, 0.5)
        solid(cv, handle, B, O if f < 4 else None)
        cv.put(halo(blade), O) if f < 4 else None
        cv.put(blade, C[1])
        cv.put(blade - shift(blade, 1, 1), C[2])
        cv.put(blade - shift(blade, -1, -1), C[0])
        if f in (1, 2):
            tx, ty = pol(bx, by, th + 1.2, 9)
            spark(cv, tx, ty, 3, W, C[2])
    # o que foi colhido: folhas e grãos subindo
    if f >= 2:
        k = f - 2
        for i in range(7):
            a = a0 + 0.25 + i * 0.47
            if a > th + 0.2 and f <= 3:
                continue
            qx, qy = pol(px, py, a, R - 4 + (i % 3) * 3)
            qy -= k * (2.2 + (i % 3) * 0.8)
            qx += math.sin(k * 1.3 + i) * 2
            if i % 2 == 0:
                m = lens(qx, qy, 3.6, 1.8, a + k * 0.8)
                solid(cv, m, A, O)
            else:
                ball(cv, qx, qy, 1.9, B, O)
                cv.put({(int(qx), int(qy) - 1)}, W)
            if (i + f) % 3 == 0:
                spark(cv, qx + 4, qy - 3, 1, W, A[2])
    if 3 <= f <= 6:
        r = [0, 0, 0, 5, 8, 6, 3][f]
        spark(cv, px, py - 4, r, W, A[2])


def _slash(cv, x0, y0, x1, y1, w):
    a = math.atan2(y1 - y0, x1 - x0)
    cx, cy = (x0 + x1) * 0.5, (y0 + y1) * 0.5
    ln = math.hypot(x1 - x0, y1 - y0) * 0.5
    m = lens(cx, cy, ln, w, a)
    sh = shift(m, 1, 2)
    cv.put(sh, B[1])
    cv.put(halo(m), B[0])
    cv.put(m, A[1])
    cv.put(lens(cx, cy, ln * 0.92, max(0.5, w * 0.55), a), W)
    cv.put(m - shift(m, -1, -1), A[0])


def r_execucao(cv, f):
    s1 = (11, 11, 53, 53)
    s2 = (53, 11, 11, 53)
    if f == 0:
        cv.put(taper(11, 11, 34, 34, 0.5, 1.2), W)
        spark(cv, 11, 11, 3, W, A[1])
    if f == 1:
        _slash(cv, *s1, 5.0)
        cv.put(taper(53, 11, 44, 20, 0.5, 1.0), W)
    if f == 2:
        _slash(cv, *s1, 3.2)
        _slash(cv, *s2, 5.0)
    if f == 3:
        _slash(cv, *s1, 2.0)
        _slash(cv, *s2, 3.0)
    if f == 4:
        for s in (s1, s2):
            m = lens(32, 32, 29, 1.4, math.atan2(s[3] - s[1], s[2] - s[0]))
            cv.put(dither(m, 0.75), A[1])
            cv.put(dither(shrink(m), 0.75), W)
    if f == 5:
        for s in (s1, s2):
            a = math.atan2(s[3] - s[1], s[2] - s[0])
            for d in (-24, 24):
                p = pol(32, 32, a, d)
                cv.put(taper(p[0], p[1], p[0] + math.cos(a) * 6 * (1 if d > 0 else -1),
                             p[1] + math.sin(a) * 6 * (1 if d > 0 else -1), 0.9, 0.4), A[1])
    if 2 <= f <= 4:
        R = [0, 0, 9, 13, 9][f]
        st = star(32, 32, 4, R, R * 0.3, PI / 4 + 0.4)
        cv.put(halo(st), B[0])
        cv.put(st, C[1])
        cv.put(star(32, 32, 4, R * 0.6, R * 0.2, PI / 4 + 0.4), C[2])
        cv.put(disc(32, 32, R * 0.22), W)
    if f >= 3:
        k = f - 3
        rng = random.Random(4)
        for i in range(9):
            a = rng.random() * TAU
            d = 5 + k * (2.5 + rng.random() * 2.5)
            qx, qy = pol(32, 32, a, d)
            qy += k * k * 0.7
            r = 2.0 - k * 0.3
            if r > 0.5:
                m = disc(qx, qy, r) | taper(qx, qy, qx - math.cos(a) * 3, qy - math.sin(a) * 3 - k, r * 0.8, 0.3)
                cv.put(halo(m), B[0])
                cv.put(m, C[1])
                cv.put({(int(qx), int(qy) - 1)}, C[2])
    if f >= 5:
        for i in range(4):
            a = i * PI / 2 + PI / 4
            p = pol(32, 32, a, 18 + (f - 5) * 4)
            spark(cv, p[0], p[1], 2 if f < 7 else 1, W, A[1])


def r_blade(cv, f):
    """Execução de um inimigo: a espada desce e crava."""
    tip = [16, 36, 54, 53, 53, 53, 53, 53][f]
    gy = 54
    if f < 2:
        cv.put(ell(32, gy, 5 + f * 3, 2), SH)
    if f >= 2:
        k = f - 2
        if k <= 3:
            rr = 6 + k * 5
            rg = ring(32, gy, rr, 2.0 if k < 2 else 1.2, 0.4)
            cv.put(rg, C[1] if k < 3 else C[0])
            cv.put(rg & shift(rg, 0, 1), C[2]) if k < 2 else None
        if k == 0:
            st = star(32, gy - 1, 6, 15, 5, 0.2)
            cv.put(st, W)
            cv.put(halo(st), C[1])
    blade = poly([(28.5, tip - 27), (35.5, tip - 27), (35.5, tip - 6), (32, tip), (28.5, tip - 6)])
    guard = rect(24, tip - 30, 39, tip - 28) | disc(24, tip - 28.5, 1.8) | disc(40, tip - 28.5, 1.8)
    grip = rect(30, tip - 38, 33, tip - 31)
    pommel = disc(32, tip - 40, 2.4)
    if f >= 2:
        blade = {p for p in blade if p[1] < gy}
    parts = blade | guard | grip | pommel
    cv.put(halo(parts), O)
    cv.put(blade, A[1])
    cv.put({p for p in blade if p[0] < 32}, A[2])
    cv.put({p for p in blade if p[0] == 31 or p[0] == 32}, A[0])
    cv.put({p for p in blade if p[0] == 29}, W)
    cv.put(guard, B[2])
    cv.put(guard - shift(guard, 0, 1), A[1])
    cv.put(guard - shift(guard, 0, -1), B[0])
    cv.put(grip, B[1])
    cv.put({p for p in grip if p[1] % 2 == 0}, B[0])
    cv.put(pommel, C[1])
    cv.put({(31, int(tip - 41))}, C[2])
    if f < 2:
        for (dx, ln) in ((-6, 12), (6, 12), (-2, 18), (3, 16)):
            top = tip - 44
            cv.put(taper(32 + dx, top, 32 + dx, top - ln, 0.6), A[2] if dx % 4 else W)
    if 2 <= f <= 5:
        k = f - 2
        for i in range(6):
            a = -PI * (i + 0.5) / 6
            p = pol(32, gy - 2, a, 8 + k * 5, 0.8)
            m = disc(p[0], p[1] + k * k * 0.6, 1.6 - k * 0.3)
            cv.put(m, C[1])
        if f == 3:
            spark(cv, 27, tip - 22, 4, W, A[2])
    if f >= 6:
        cv.put(dither(cv.used(), 0.4 if f == 6 else 0.7, f, 0), 0)


def r_impacto(cv, f):
    cx, cy = 32, 32
    if f == 0:
        m = star(cx, cy, 8, 11, 4, 0.2)
        cv.put(halo(m), B[1])
        cv.put(m, W)
    elif f in (1, 2):
        R = 21 if f == 1 else 27
        m = star(cx, cy, 11, R, R * 0.55, 0.15 * f)
        cv.put(halo(grow(m)), O)
        cv.put(grow(m) - m, B[0])
        cv.put(m, B[1])
        m2 = star(cx, cy, 11, R * 0.78, R * 0.42, 0.15 * f)
        cv.put(m2, A[1])
        cv.put(m2 - shift(m2, -2, -2), B[2])
        m3 = star(cx, cy, 11, R * 0.5, R * 0.26, 0.15 * f)
        cv.put(m3, W)
        if f == 2:
            cv.put(disc(cx, cy, 6), 0)
            cv.put(halo(disc(cx, cy, 6)) & m3, A[1])
    else:
        k = (f - 3) / 4.0
        for i in range(12):
            a = i * TAU / 12 + 0.1
            r0 = lerp(16, 26, ease(k)) + (i % 2) * 3
            ln = lerp(9, 2, k)
            p1 = pol(cx, cy, a, r0)
            p2 = pol(cx, cy, a, r0 + ln)
            m = taper(p1[0], p1[1], p2[0], p2[1], lerp(1.6, 0.6, k), 0.4)
            if f < 6:
                cv.put(halo(m), B[0])
            cv.put(m, B[1] if i % 2 else A[1])
            cv.put(taper(p1[0], p1[1], (p1[0] + p2[0]) / 2, (p1[1] + p2[1]) / 2, 0.5), W)
        if f <= 4:
            rg = ring(cx, cy, 8 + (f - 3) * 5, 2.0 - (f - 3) * 0.8)
            cv.put(dither(rg, 0.75), A[1])
    for i in range(5):
        a = i * TAU / 5 + 0.6
        p = pol(cx, cy, a, 12 + f * 2.2)
        if 1 <= f <= 5:
            spark(cv, p[0], p[1], 2 if f < 4 else 1, W, B[1])


BIG = [("conducao", r_conducao), ("vapor", r_vapor), ("brotacao", r_brotacao), ("estilhaco", r_estilhaco),
       ("nevoa", r_nevoa), ("sobrecarga", r_sobrecarga), ("curto", r_curto), ("colapso", r_colapso),
       ("pesadelo", r_pesadelo), ("incendio", r_incendio), ("fratura", r_fratura), ("praga", r_praga),
       ("soterramento", r_soterramento), ("colheita", r_colheita), ("execucao", r_execucao), ("impacto", r_impacto),
       ("blade", r_blade)]

# Paletas das reações (id = ordem em data/reactions.json). 15 cores: contorno, A×3, branco, B×3, C×3, T1, T2, G, SH.
REACTION_PALS = [
    # conducao: água, raio amarelo
    ["12325e", "1f6fd0", "3fa6ee", "8fe0ff", "ffffff", "d9a514", "ffe14a", "fff7a8", "2a8fb8", "5fd6ff", "c8f4ff",
     "3fa6ee80", "8fe0ffa0", "ffffff", "00000048"],
    # vapor: branco azulado, laranja quente
    ["6f93a8", "9fbccb", "d6eaf2", "f4fbff", "ffffff", "e8703a", "ffb46a", "ffe6a8", "5a9fd0", "8cc8ec", "c8ecff",
     "d6eaf2a0", "f4fbffa0", "ffffff", "00000040"],
    # brotacao: verde, raiz marrom, flor rosa
    ["1d4a26", "2f8a3c", "5fc85a", "b4f08a", "ffffff", "5e3a1e", "8f5f32", "c4925a", "d8508a", "ff8cb8", "ffd0e2",
     "5fc85a80", "c8ffd0c0", "ffe14a", "00000048"],
    # estilhaco: gelo claro, gelo fundo
    ["1f4770", "5aa9d6", "a9e8f7", "e8fbff", "ffffff", "2e6fa8", "4f95cf", "86c8ee", "6f7480", "a0a6b2", "cfd4dc",
     "a9e8f780", "e8fbffb0", "ffffff", "00000048"],
    # nevoa: lavanda e violeta escuro
    ["2a2658", "6a6ab8", "9c9ce0", "cfcff6", "f0f0ff", "3a3570", "544c98", "7a70c0", "5a8ab8", "8cc0e0", "c8e8f8",
     "8f88ecc0", "c6c2ffd0", "ffffff", "00000040"],
    # sobrecarga: fogo laranja, raio, fumaça
    ["5c1d0c", "e0541a", "ffb23d", "ffe58a", "ffffff", "c89010", "fff06a", "fffbd0", "5a2a20", "8a4a38", "b87a60",
     "ffb23d80", "ffe58aa0", "ffffff", "00000048"],
    # curto: cipó verde, amarelo elétrico
    ["173a1c", "24602c", "459a3e", "86d070", "ffffff", "c9a40e", "f4ee5c", "fffcc0", "3a8ad0", "7ad0ff", "d0f0ff",
     "f4ee5c80", "fffcc0a0", "ffffff", "00000048"],
    # colapso: lilás, estrela dourada
    ["3c2466", "a47ad8", "e8c9ff", "faf0ff", "ffffff", "c8841a", "ffd84a", "fff4b0", "5a4a78", "8a7aa8", "c0b4d8",
     "e8c9ff80", "faf0ffa0", "ffffff", "00000048"],
    # pesadelo: roxo, quase preto, olho vermelho
    ["0e0718", "7a34b8", "c06cff", "e6b8ff", "ffffff", "1c1030", "32204f", "4d3478", "9a1030", "ff3a58", "ffb0bc",
     "c06cff80", "e6b8ffa0", "ffffff", "00000048"],
    # incendio: fogo, miolo amarelo, folha queimada
    ["5a1206", "d93a10", "ff6a2a", "ffa838", "ffffff", "ffc93a", "ffe678", "fffbd8", "241810", "4a3220", "7a5a30",
     "ff6a2a80", "ffa838a0", "ffffff", "00000048"],
    # fratura: vermelho, placa de aço
    ["2a0e14", "a82a2a", "e0554a", "ff9a88", "ffffff", "5a6274", "98a2b6", "dfe6f0", "b8b0a0", "e0d8c8", "fffaf0",
     "e0554a80", "ff9a88a0", "ffffff", "00000048"],
    # praga: verde doente, bolha roxa, osso
    ["2a3808", "6a8a1a", "a8c23a", "dcec7a", "ffffff", "5a2a7a", "9a55c0", "d09cf0", "a8a080", "e8e2c8", "ffffff",
     "a8c23a88", "dcec7a90", "ffffff", "00000048"],
    # soterramento: rocha, terra escura, poeira
    ["2e1e10", "7a5a34", "c99a5b", "ecc890", "ffffff", "4a3420", "6e4e2e", "94683c", "a89878", "d4c6a4", "f2ead4",
     "c99a5b80", "ecc890a0", "ffffff", "00000050"],
    # colheita: menta, dourado, lâmina
    ["165c3c", "3fb878", "8ff0a8", "d8ffe0", "ffffff", "9a6a18", "f0c040", "fff2a8", "6a7890", "c0cade", "ffffff",
     "8ff0a878", "d8ffe0b0", "ffffff", "00000048"],
    # execucao: prata, violeta escuro, vermelho
    ["14101e", "8a8aa0", "d8d8e8", "ffffff", "ffffff", "2a2440", "44395f", "6a5c8c", "8a1020", "e03848", "ff9aa0",
     "d8d8e880", "ffffffa0", "ffffff", "00000050"],
    # impacto: creme, amarelo-laranja
    ["4a3a20", "c8b888", "f0ead8", "ffffff", "ffffff", "d87a18", "ffc838", "fff0a0", "7a7468", "aaa498", "d8d4c8",
     "f0ead880", "ffffffa0", "ffffff", "00000048"],
]
