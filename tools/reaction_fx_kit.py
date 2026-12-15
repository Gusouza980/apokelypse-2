"""Caixa de ferramentas do atlas das reações (tools/make_reaction_fx_atlas.py): máscaras de pixels (conjuntos de
(x, y)), formas, luz de cima à esquerda e contorno de 1 pixel. Só Python puro, sem dependência além do Pillow no
gerador. As coordenadas são pixels de arte da célula (0,0 em cima à esquerda)."""
import math
import random

BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]


class Cv:
    """Célula n×n de índices de cor (0 = vazio)."""

    def __init__(self, n):
        self.n = n
        self.g = [[0] * n for _ in range(n)]

    def put(self, m, i):
        n, g = self.n, self.g
        for (x, y) in m:
            if 0 <= x < n and 0 <= y < n:
                g[y][x] = i

    def under(self, m, i):
        """Pinta só onde está vazio."""
        n, g = self.n, self.g
        for (x, y) in m:
            if 0 <= x < n and 0 <= y < n and g[y][x] == 0:
                g[y][x] = i

    def used(self):
        return {(x, y) for y in range(self.n) for x in range(self.n) if self.g[y][x]}

    def where(self, idx):
        return {(x, y) for y in range(self.n) for x in range(self.n) if self.g[y][x] in idx}


def _box(x0, y0, x1, y1, f):
    return {(x, y) for y in range(int(math.floor(y0)) - 1, int(math.ceil(y1)) + 2)
            for x in range(int(math.floor(x0)) - 1, int(math.ceil(x1)) + 2) if f(x + 0.5, y + 0.5)}


def disc(cx, cy, r):
    if r <= 0:
        return set()
    return _box(cx - r, cy - r, cx + r, cy + r, lambda x, y: (x - cx) ** 2 + (y - cy) ** 2 <= r * r)


def ell(cx, cy, rx, ry, rot=0.0):
    if rx <= 0 or ry <= 0:
        return set()
    c, s = math.cos(rot), math.sin(rot)
    r = max(rx, ry)

    def f(x, y):
        dx, dy = x - cx, y - cy
        u, v = dx * c + dy * s, -dx * s + dy * c
        return (u / rx) ** 2 + (v / ry) ** 2 <= 1.0
    return _box(cx - r, cy - r, cx + r, cy + r, f)


def ring(cx, cy, r, w, sy=1.0):
    """Anel (elipse achatada por sy) de raio r e espessura w."""
    def f(x, y):
        d = math.hypot(x - cx, (y - cy) / sy)
        return abs(d - r) <= w * 0.5
    return _box(cx - r - w, cy - (r + w) * sy, cx + r + w, cy + (r + w) * sy, f)


def arc(cx, cy, r, w, a0, a1, sy=1.0):
    """Pedaço de anel entre os ângulos a0 e a1 (rad, a1 > a0)."""
    span = a1 - a0

    def f(x, y):
        dx, dy = x - cx, (y - cy) / sy
        if abs(math.hypot(dx, dy) - r) > w * 0.5:
            return False
        a = (math.atan2(dy, dx) - a0) % math.tau
        return a <= span
    return _box(cx - r - w, cy - (r + w) * sy, cx + r + w, cy + (r + w) * sy, f)


def taper(x0, y0, x1, y1, r0, r1=None):
    """Cápsula de (x0,y0) a (x1,y1) com raio r0 no começo e r1 no fim."""
    if r1 is None:
        r1 = r0
    dx, dy = x1 - x0, y1 - y0
    l2 = dx * dx + dy * dy
    rm = max(r0, r1)

    def f(x, y):
        t = 0.0 if l2 == 0 else max(0.0, min(1.0, ((x - x0) * dx + (y - y0) * dy) / l2))
        px, py = x0 + dx * t, y0 + dy * t
        rr = r0 + (r1 - r0) * t
        return (x - px) ** 2 + (y - py) ** 2 <= rr * rr
    return _box(min(x0, x1) - rm, min(y0, y1) - rm, max(x0, x1) + rm, max(y0, y1) + rm, f)


def path(pts, r0, r1=None):
    """Linha grossa por vários pontos, afinando de r0 a r1."""
    if r1 is None:
        r1 = r0
    out = set()
    n = len(pts) - 1
    for i in range(n):
        a = r0 + (r1 - r0) * i / n
        b = r0 + (r1 - r0) * (i + 1) / n
        out |= taper(pts[i][0], pts[i][1], pts[i + 1][0], pts[i + 1][1], a, b)
    return out


def poly(pts):
    xs = [p[0] for p in pts]
    ys = [p[1] for p in pts]
    n = len(pts)

    def f(x, y):
        inside = False
        j = n - 1
        for i in range(n):
            xi, yi = pts[i]
            xj, yj = pts[j]
            if (yi > y) != (yj > y) and x < (xj - xi) * (y - yi) / (yj - yi) + xi:
                inside = not inside
            j = i
        return inside
    return _box(min(xs), min(ys), max(xs), max(ys), f)


def rect(x0, y0, x1, y1):
    return {(x, y) for y in range(int(y0), int(y1) + 1) for x in range(int(x0), int(x1) + 1)}


def star(cx, cy, n, r_out, r_in, rot=0.0):
    pts = []
    for i in range(n * 2):
        r = r_out if i % 2 == 0 else r_in
        a = rot + math.pi * i / n
        pts.append((cx + math.cos(a) * r, cy + math.sin(a) * r))
    return poly(pts)


def kite(cx, cy, length, width, ang, back=0.3):
    """Lasca/losango apontando para `ang`: ponta em +length, cauda em -length*back."""
    c, s = math.cos(ang), math.sin(ang)
    pts = [(cx + c * length, cy + s * length), (cx - s * width, cy + c * width),
           (cx - c * length * back, cy - s * length * back), (cx + s * width, cy - c * width)]
    return poly(pts)


def lens(cx, cy, length, width, ang):
    """Folha: lente pontuda nas duas pontas."""
    c, s = math.cos(ang), math.sin(ang)
    pts = []
    for i in range(9):
        t = i / 8.0
        w = math.sin(t * math.pi) * width
        px, py = cx + c * length * (t - 0.5) * 2, cy + s * length * (t - 0.5) * 2
        pts.append((px - s * w, py + c * w))
    for i in range(8, -1, -1):
        t = i / 8.0
        w = math.sin(t * math.pi) * width
        px, py = cx + c * length * (t - 0.5) * 2, cy + s * length * (t - 0.5) * 2
        pts.append((px + s * w, py - c * w))
    return poly(pts)


def blob(cx, cy, r, seed, lumps=6, lump=0.55, sy=1.0, spread=0.6):
    """Nuvem: disco central mais gomos em volta."""
    rng = random.Random(seed)
    out = ell(cx, cy, r * 0.75, r * 0.75 * sy)
    a0 = rng.random() * math.tau
    for i in range(lumps):
        a = a0 + math.tau * i / lumps + rng.uniform(-0.2, 0.2)
        d = r * spread * rng.uniform(0.8, 1.1)
        rr = r * lump * rng.uniform(0.75, 1.15)
        out |= ell(cx + math.cos(a) * d, cy + math.sin(a) * d * sy, rr, rr * sy)
    return out


def rock(cx, cy, r, seed, n=7, sy=0.9):
    rng = random.Random(seed)
    a0 = rng.random() * math.tau
    pts = []
    for i in range(n):
        a = a0 + math.tau * i / n
        rr = r * rng.uniform(0.75, 1.1)
        pts.append((cx + math.cos(a) * rr, cy + math.sin(a) * rr * sy))
    return poly(pts)


def flame(cx, by, w, h, sway=0.0, seed=0):
    """Língua de fogo com a base em (cx, by), largura w e altura h; `sway` entorta a ponta."""
    pts = []
    k = 10
    for i in range(k + 1):
        t = i / k
        ww = w * (math.sin(min(1.0, t * 1.25 + 0.18) * math.pi) ** 0.8) * (1.0 - 0.55 * t)
        ww = max(ww, 0.0)
        off = sway * t * t * w + math.sin(t * 5.0 + seed) * w * 0.12 * t
        pts.append((cx + off - ww, by - h * t))
    for i in range(k, -1, -1):
        t = i / k
        ww = w * (math.sin(min(1.0, t * 1.25 + 0.18) * math.pi) ** 0.8) * (1.0 - 0.55 * t)
        ww = max(ww, 0.0)
        off = sway * t * t * w + math.sin(t * 5.0 + seed) * w * 0.12 * t
        pts.append((cx + off + ww, by - h * t))
    return poly(pts) | ell(cx, by - w * 0.3, w * 0.8, w * 0.55)


def zig(x0, y0, x1, y1, amp, n, seed):
    """Pontos de um raio em zigue-zague de (x0,y0) a (x1,y1)."""
    rng = random.Random(seed)
    dx, dy = x1 - x0, y1 - y0
    ln = math.hypot(dx, dy) or 1.0
    nx, ny = -dy / ln, dx / ln
    pts = [(x0, y0)]
    for i in range(1, n):
        t = i / n
        o = amp * (1 if i % 2 else -1) * rng.uniform(0.5, 1.0)
        pts.append((x0 + dx * t + nx * o, y0 + dy * t + ny * o))
    pts.append((x1, y1))
    return pts


def shift(m, dx, dy):
    return {(x + dx, y + dy) for (x, y) in m}


def grow(m):
    out = set(m)
    for (x, y) in m:
        out.add((x + 1, y))
        out.add((x - 1, y))
        out.add((x, y + 1))
        out.add((x, y - 1))
    return out


def shrink(m):
    return {(x, y) for (x, y) in m if (x + 1, y) in m and (x - 1, y) in m and (x, y + 1) in m and (x, y - 1) in m}


def halo(m):
    return grow(m) - m


def dither(m, level, ox=0, oy=0):
    """Mantém a fração `level` (0..1) dos pixels, em padrão ordenado."""
    lv = level * 16.0
    return {(x, y) for (x, y) in m if BAYER[(y + oy) % 4][(x + ox) % 4] < lv}


def scatter(m, level, seed):
    rng = random.Random(seed)
    return {p for p in sorted(m) if rng.random() < level}


def solid(cv, m, ramp, ol=1, k=1):
    """Forma cheia com luz de cima à esquerda: ramp = (sombra, meio, luz); contorno `ol` por fora (None = sem)."""
    sh, mid, li = ramp
    cv.put(m, mid)
    cv.put(m - shift(m, -k, -k), sh)
    cv.put(m - shift(m, k, k), li)
    if ol is not None:
        cv.put(halo(m), ol)


def ball(cv, cx, cy, r, ramp, ol=1, spec=None, sy=1.0):
    sh, mid, li = ramp
    m = ell(cx, cy, r, r * sy)
    cv.put(m, mid)
    cv.put(m - ell(cx - r * 0.22, cy - r * 0.22 * sy, r * 0.92, r * 0.92 * sy), sh)
    cv.put(m & ell(cx - r * 0.32, cy - r * 0.32 * sy, r * 0.48, r * 0.48 * sy), li)
    if spec is not None and r >= 3:
        cv.put({(int(cx - r * 0.4), int(cy - r * 0.4 * sy))}, spec)
    if ol is not None:
        cv.put(halo(m), ol)
    return m


def bolt(cv, pts, r, glow, core, ol=None):
    """Raio: caminho com brilho `glow` e miolo `core`."""
    g = path(pts, r + 1.0, max(0.6, r * 0.4 + 0.6))
    c = path(pts, max(0.55, r), 0.55)
    if ol is not None:
        cv.put(halo(g), ol)
    cv.put(g, glow)
    cv.put(c, core)


def spark(cv, cx, cy, r, core, ray):
    """Brilho de 4 pontas."""
    cx, cy = int(cx), int(cy)
    r = int(r)
    m = set()
    for i in range(-r, r + 1):
        m.add((cx + i, cy))
        m.add((cx, cy + i))
    cv.put(m, ray)
    h = max(0, r // 2)
    c = {(cx + i, cy) for i in range(-h, h + 1)} | {(cx, cy + i) for i in range(-h, h + 1)}
    if r >= 3:
        c |= {(cx - 1, cy - 1), (cx + 1, cy - 1), (cx - 1, cy + 1), (cx + 1, cy + 1)}
        cv.put({(cx - 1, cy - 1), (cx + 1, cy - 1), (cx - 1, cy + 1), (cx + 1, cy + 1)}, ray)
    cv.put({(cx + i, cy) for i in range(-h, h + 1)} | {(cx, cy + i) for i in range(-h, h + 1)}, core)


def ease(t):
    t = max(0.0, min(1.0, t))
    return 1.0 - (1.0 - t) * (1.0 - t)


def lerp(a, b, t):
    return a + (b - a) * t


def clamp01(t):
    return max(0.0, min(1.0, t))


def pol(cx, cy, a, r, sy=1.0):
    return (cx + math.cos(a) * r, cy + math.sin(a) * r * sy)
