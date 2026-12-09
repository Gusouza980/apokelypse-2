"""Clareira pintada e texturas macias dos ataques.

Chamado por tools/gen_slice_assets.py. Mantém tile, muro, lago e colisão.
O desenho deixa de ser um xadrez de tiles e passa a ser terreno contínuo.
"""

from __future__ import annotations

import json
import math
from pathlib import Path


TILE = 32
COLS = 34
ROWS = 22
W = COLS * TILE
H = ROWS * TILE
SPAWN = (560, 368)

DEEP = (22, 58, 28)
MID = (48, 104, 42)
SUN = (132, 168, 72)
DRY = (118, 124, 58)
DIRT = (122, 86, 48)
DIRT_DARK = (78, 54, 32)
MUD = (86, 68, 40)
WATER_DEEP = (10, 42, 72)
WATER = (28, 108, 148)
WATER_SHALLOW = (78, 168, 186)
FOAM = (214, 236, 232)
STONE = (78, 86, 68)
STONE_DARK = (42, 46, 40)
MOSS = (58, 92, 48)
LEAF_LIT = (168, 214, 96)
LEAF = (46, 122, 48)
LEAF_DARK = (16, 58, 28)
TRUNK = (92, 62, 36)
TRUNK_DARK = (48, 32, 22)


def lerp(a: float, b: float, t: float) -> float:
    return a + (b - a) * t


def smooth(t: float) -> float:
    return t * t * (3.0 - 2.0 * t)


def mix(a, b, t: float):
    t = 0.0 if t < 0.0 else 1.0 if t > 1.0 else t
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def noise(hash01, x: float, y: float, seed: int) -> float:
    x0 = math.floor(x)
    y0 = math.floor(y)
    fx, fy = x - x0, y - y0
    sx, sy = smooth(fx), smooth(fy)
    ix, iy = int(x0), int(y0)

    def h(px: int, py: int) -> float:
        return hash01(px, py, seed)

    return lerp(lerp(h(ix, iy), h(ix + 1, iy), sx), lerp(h(ix, iy + 1), h(ix + 1, iy + 1), sx), sy)


def fbm(hash01, x: float, y: float, seed: int, octaves: int = 4) -> float:
    amp = 1.0
    freq = 1.0
    total = 0.0
    norm = 0.0
    for i in range(octaves):
        total += noise(hash01, x * freq, y * freq, seed + i * 17) * amp
        norm += amp
        amp *= 0.5
        freq *= 2.05
    return total / norm


def tile_kind(tx: int, ty: int) -> str:
    if tx < 2 or ty < 2 or tx >= COLS - 2 or ty >= ROWS - 2:
        return "wall"
    if 6 <= tx <= 10 and 5 <= ty <= 7:
        return "water"
    return "grass"


def pond_sdf(px: float, py: float) -> float:
    left, top, right, bot = 6 * TILE, 5 * TILE, 11 * TILE, 8 * TILE
    dx = max(left - px, 0.0, px - right)
    dy = max(top - py, 0.0, py - bot)
    if left <= px < right and top <= py < bot:
        return -min(px - left, right - px, py - top, bot - py)
    return math.hypot(dx, dy)


def path_mask(px: float, py: float) -> float:
    """Trilha gasta do sul até o meio da clareira. 1 = terra, 0 = grama."""
    y0, y1 = 14.2 * TILE, 20.0 * TILE
    along = (py - y0) / (y1 - y0)
    if along < -0.15 or along > 1.05:
        band = 0.0
    else:
        half = lerp(14.0, 36.0, max(0.0, min(1.0, along)))
        half += math.sin(py * 0.045) * 4.0
        d = abs(px - 560.0) - half
        band = 1.0 - max(0.0, min(1.0, (d + 6.0) / 14.0))
    plaza = math.hypot(px - 560.0, py - 608.0)
    pad = 1.0 - max(0.0, min(1.0, (plaza - 34.0) / 16.0))
    return max(band, pad * 0.85)


def paint_ground(hash01, blank, put) -> bytes:
    buf = blank(W, H)
    for y in range(H):
        for x in range(W):
            tx, ty = x // TILE, y // TILE
            kind = tile_kind(tx, ty)
            if kind == "wall":
                col = _wall_pixel(hash01, x, y, tx, ty)
            else:
                col = _floor_pixel(hash01, x, y)
            put(buf, W, x, y, col)
    _stamp_shadows(buf, put)
    return bytes(buf)


def _wall_pixel(hash01, x: int, y: int, tx: int, ty: int):
    n = fbm(hash01, x / 22.0, y / 18.0, 4, 3)
    col = mix(STONE_DARK, STONE, n)
    south = tile_kind(tx, ty + 1) if ty + 1 < ROWS else "wall"
    local_y = y - ty * TILE
    if south != "wall" and local_y > 18:
        col = mix(col, (28, 30, 26), (local_y - 18) / 14.0)
    elif south != "wall" and 14 <= local_y <= 18:
        col = (18, 20, 16)
    if n > 0.62 and local_y < 16:
        col = mix(col, MOSS, (n - 0.62) * 1.6)
    if hash01(x, y, 11) > 0.992:
        col = mix(col, (150, 146, 120), 0.45)
    # Junta entre blocos, leve, para o muro não parecer uma massa lisa.
    if x % TILE in (0, TILE - 1) or y % TILE in (0, TILE - 1):
        col = mix(col, STONE_DARK, 0.35)
    return col


def _floor_pixel(hash01, x: int, y: int):
    sdf = pond_sdf(x + 0.5, y + 0.5)
    if sdf < 10.0:
        return _water_pixel(hash01, x, y, sdf)
    broad = fbm(hash01, x / 140.0, y / 140.0, 2, 4)
    fine = fbm(hash01, x / 28.0, y / 28.0, 6, 3)
    sun = 1.0 - max(0.0, min(1.0, (math.hypot(x - 560, y - 360) - 70.0) / 260.0))
    col = mix(DEEP, MID, broad)
    col = mix(col, SUN, sun * 0.55 + fine * 0.18)
    col = mix(col, DRY, max(0.0, fine - 0.62) * 0.8)
    # Sombra da copa, perto do muro interno.
    rim = _inner_rim(x, y)
    col = mix(col, DEEP, rim * 0.45)
    trail = path_mask(x, y)
    if trail > 0.0:
        grain = fbm(hash01, x / 12.0, y / 12.0, 9, 2)
        dirt = mix(DIRT_DARK, DIRT, grain)
        col = mix(col, dirt, trail)
    if sdf < 26.0:
        mud = 1.0 - (sdf - 10.0) / 16.0
        col = mix(col, MUD, max(0.0, mud) * 0.85)
    if hash01(x // 3, y // 3, 21) > 0.97 and trail < 0.2 and sdf > 18:
        col = mix(col, (92, 96, 84), 0.55)
    if hash01(x, y, 22) > 0.996 and trail < 0.15:
        col = mix(col, (150, 72, 48), 0.7)
    return col


def _water_pixel(hash01, x: int, y: int, sdf: float):
    if sdf > 2.5:
        foam = 0.5 + 0.5 * math.sin(x * 0.35 + y * 0.2)
        return mix(MUD, FOAM, foam * (1.0 - sdf / 10.0))
    depth = max(0.0, min(1.0, -sdf / 48.0))
    col = mix(WATER_SHALLOW, WATER, depth)
    col = mix(col, WATER_DEEP, max(0.0, depth - 0.45))
    glint = math.sin(x * 0.18 + y * 0.07) * math.sin(y * 0.22)
    if glint > 0.72:
        col = mix(col, (186, 230, 236), (glint - 0.72) * 2.2)
    if hash01(x, y, 8) > 0.985:
        col = mix(col, FOAM, 0.35)
    if sdf > -3.0:
        col = mix(col, FOAM, 0.55)
    return col


def _inner_rim(x: int, y: int) -> float:
    left = x - 2 * TILE
    right = (COLS - 2) * TILE - x
    top = y - 2 * TILE
    bot = (ROWS - 2) * TILE - y
    d = min(left, right, top, bot)
    if d >= 28:
        return 0.0
    return 1.0 - max(0.0, d) / 28.0


def _stamp_shadows(buf: bytearray, put) -> None:
    spots = ((272, 496, 46), (848, 464, 46), (688, 176, 40), (944, 304, 46), (432, 560, 40))
    for cx, cy, rad in spots:
        for y in range(int(cy - 10), int(cy + 14)):
            for x in range(int(cx - rad), int(cx + rad)):
                if not (0 <= x < W and 0 <= y < H):
                    continue
                if tile_kind(x // TILE, y // TILE) != "grass":
                    continue
                nx = (x - cx) / rad
                ny = (y - cy) / 9.0
                d = nx * nx + ny * ny
                if d > 1.0:
                    continue
                i = (y * W + x) * 4
                k = (1.0 - d) * 0.38
                for c in range(3):
                    buf[i + c] = int(buf[i + c] * (1.0 - k))


def _ellipse(buf, w, h, put_a, cx, cy, rx, ry, rgb, alpha, light=0.0) -> None:
    x0 = max(0, int(cx - rx - 1))
    x1 = min(w - 1, int(cx + rx + 1))
    y0 = max(0, int(cy - ry - 1))
    y1 = min(h - 1, int(cy + ry + 1))
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            nx = (x - cx) / rx
            ny = (y - cy) / ry
            d = nx * nx + ny * ny
            if d > 1.0:
                continue
            edge = 1.0 - max(0.0, (d - 0.82) / 0.18)
            lit = max(0.0, min(1.0, 0.55 - nx * 0.35 - ny * 0.45 + light))
            col = mix((rgb[0] // 3, rgb[1] // 3, rgb[2] // 3), rgb, lit)
            put_a(buf, w, x, y, col, int(alpha * edge))


def paint_tree(hash01, blank, put_a, variant: int) -> tuple[int, int, bytes]:
    w, h = 120, 176
    buf = blank(w, h)
    cx = 60 + (variant - 1) * 4
    # Sombra no chão, na base da imagem.
    _ellipse(buf, w, h, put_a, cx, 164, 40, 9, (10, 16, 10), 90, 0.2)
    trunk_top = 78 + variant * 4
    for y in range(trunk_top, 166):
        sway = math.sin((y - trunk_top) * 0.08 + variant) * 1.4
        half = lerp(7, 11, (y - trunk_top) / 80.0)
        for x in range(int(cx - half + sway), int(cx + half + sway)):
            lit = (x - (cx + sway)) / half
            col = mix(TRUNK_DARK, TRUNK, 0.5 - lit * 0.45)
            if hash01(x, y, 30 + variant) > 0.82:
                col = mix(col, (40, 26, 18), 0.4)
            put_a(buf, w, x, y, col, 255)
    blobs = (
        (cx, 58, 40, 34, LEAF_DARK, 230),
        (cx - 18, 70, 28, 24, LEAF, 240),
        (cx + 20, 66, 26, 22, LEAF, 240),
        (cx + 4, 40, 24, 20, LEAF_LIT, 220),
        (cx - 8, 48, 18, 14, LEAF_LIT, 180),
    )
    shift = variant * 3
    for bx, by, rx, ry, rgb, alpha in blobs:
        _ellipse(buf, w, h, put_a, bx + shift * 0.3, by, rx, ry, rgb, alpha, 0.15 * variant)
    # Furos de luz na copa.
    for i in range(18):
        fx = int(cx + (hash01(i, variant, 70) - 0.5) * 50)
        fy = int(46 + hash01(i, variant, 71) * 40)
        _ellipse(buf, w, h, put_a, fx, fy, 4, 3, LEAF_LIT, 140, 0.8)
    return w, h, bytes(buf)


def paint_rock(hash01, blank, put_a) -> tuple[int, int, bytes]:
    w, h = 64, 44
    buf = blank(w, h)
    _ellipse(buf, w, h, put_a, 32, 36, 22, 6, (12, 16, 12), 80, 0.2)
    for y in range(h):
        for x in range(w):
            dx, dy = (x - 32) / 22.0, (y - 20) / 14.0
            ang = math.atan2(dy, dx)
            rad = 0.82 + 0.16 * math.sin(ang * 3 + 0.4) + 0.06 * math.sin(ang * 7)
            d = math.hypot(dx, dy)
            if d > rad:
                continue
            lit = max(0.0, min(1.0, 0.5 - dx * 0.4 - dy * 0.55))
            col = mix((58, 60, 56), (168, 166, 150), lit)
            if hash01(x, y, 40) > 0.78 and dy < 0.1:
                col = mix(col, MOSS, 0.55)
            edge = 1.0 - max(0.0, (d / rad - 0.86) / 0.14)
            put_a(buf, w, x, y, col, int(255 * edge))
    return w, h, bytes(buf)


def paint_bush(blank, put_a) -> tuple[int, int, bytes]:
    w, h = 84, 58
    buf = blank(w, h)
    _ellipse(buf, w, h, put_a, 42, 50, 28, 7, (10, 16, 10), 70, 0.2)
    _ellipse(buf, w, h, put_a, 42, 32, 30, 18, LEAF_DARK, 230, 0.1)
    _ellipse(buf, w, h, put_a, 28, 34, 16, 12, LEAF, 230, 0.3)
    _ellipse(buf, w, h, put_a, 56, 30, 15, 11, LEAF_LIT, 200, 0.6)
    return w, h, bytes(buf)


def paint_tuft(blank, put_a, tall: bool) -> tuple[int, int, bytes]:
    w, h = (48, 58) if tall else (52, 36)
    buf = blank(w, h)
    blades = 5 if tall else 6
    for i in range(blades):
        bx = w * (0.18 + 0.64 * i / max(1, blades - 1))
        ry = (h - 10) * (0.46 if tall else 0.32)
        cy = h - 6 - ry
        col = LEAF_LIT if i % 2 == 0 else LEAF
        _ellipse(buf, w, h, put_a, bx, cy, 4.5, ry, col, 235, 0.35)
        _ellipse(buf, w, h, put_a, bx - 1, cy - ry * 0.35, 2.2, ry * 0.45, LEAF_LIT, 180, 0.7)
    return w, h, bytes(buf)


def paint_flower(blank, put_a, rgb) -> tuple[int, int, bytes]:
    w, h = 28, 36
    buf = blank(w, h)
    for y in range(16, 34):
        put_a(buf, w, 14, y, LEAF_DARK, 230)
    _ellipse(buf, w, h, put_a, 14, 14, 8, 7, rgb, 230, 0.4)
    _ellipse(buf, w, h, put_a, 14, 14, 3, 3, (255, 236, 170), 240, 0.8)
    return w, h, bytes(buf)


def paint_fern(blank, put_a) -> tuple[int, int, bytes]:
    w, h = 64, 52
    buf = blank(w, h)
    for i, ang in enumerate((-1.05, -0.45, 0.15, 0.7)):
        col = LEAF if i % 2 else LEAF_LIT
        for t in range(7):
            u = t / 6.0
            x = 32 + math.cos(ang) * (6 + u * 22)
            y = 46 - u * 34
            _ellipse(buf, w, h, put_a, x, y, lerp(5, 2, u), lerp(3.2, 1.4, u), col, 230, 0.4)
    return w, h, bytes(buf)


def paint_reed(blank, put_a) -> tuple[int, int, bytes]:
    w, h = 18, 52
    buf = blank(w, h)
    for y in range(8, 50):
        x = 8 + int(math.sin(y * 0.18) * 2)
        put_a(buf, w, x, y, (40, 90, 48), 230)
    _ellipse(buf, w, h, put_a, 8, 8, 5, 3, (186, 168, 96), 220, 0.5)
    return w, h, bytes(buf)


def paint_soft(blank, put_a, kind: str) -> tuple[int, int, bytes]:
    if kind == "glow":
        w = h = 64
    elif kind == "smoke":
        w = h = 48
    elif kind == "spark":
        w = h = 16
    else:
        w, h = 40, 56
    buf = blank(w, h)
    cx, cy = (w - 1) / 2.0, (h - 1) / 2.0
    for y in range(h):
        for x in range(w):
            dx = (x - cx) / (w * 0.5)
            dy = (y - cy) / (h * 0.5)
            if kind == "flame":
                dy = (y - h * 0.62) / (h * 0.55)
                dx = dx / max(0.25, 0.45 + dy * 0.5)
            d = math.hypot(dx, dy)
            if d > 1.0:
                continue
            a = (1.0 - d) ** (1.4 if kind != "spark" else 0.7)
            if kind == "smoke":
                col = (186, 186, 186)
                a *= 0.55
            elif kind == "spark":
                col = (255, 236, 170)
            elif kind == "flame":
                hot = max(0.0, 1.0 - d * 1.4)
                col = mix((255, 90, 16), (255, 246, 210), hot)
            else:
                col = (255, 244, 220)
            put_a(buf, w, x, y, col, int(255 * a))
    return w, h, bytes(buf)


def paint_shaft(blank, put_a) -> tuple[int, int, bytes]:
    w, h = 48, 180
    buf = blank(w, h)
    for y in range(h):
        fade = 1.0 - y / h
        for x in range(w):
            dx = abs(x - w / 2) / (w / 2)
            a = (1.0 - dx) ** 1.6 * fade
            put_a(buf, w, x, y, (255, 236, 196), int(150 * a))
    return w, h, bytes(buf)


def paint_water(blank, put) -> tuple[int, int, bytes]:
    w, h = 160, 96
    buf = blank(w, h)
    for y in range(h):
        for x in range(w):
            depth = min(x, y, w - 1 - x, h - 1 - y) / 28.0
            depth = max(0.0, min(1.0, depth))
            col = mix(WATER_SHALLOW, WATER_DEEP, depth)
            if depth < 0.18:
                col = mix(FOAM, col, depth / 0.18)
            put(buf, w, x, y, col, 210 if depth > 0.08 else 160)
    return w, h, bytes(buf)


def _decals(hash01) -> list:
    out = []
    props = ((272, 496, 50), (848, 464, 50), (688, 176, 44), (944, 304, 50), (432, 560, 44),
             (368, 336, 28), (752, 528, 28), (528, 240, 26))
    for i in range(70):
        tx = 2 + int(hash01(i, 3, 80) * (COLS - 4))
        ty = 2 + int(hash01(i, 4, 80) * (ROWS - 4))
        if tile_kind(tx, ty) != "grass":
            continue
        x = (tx + 0.35 + hash01(i, 5, 80) * 0.3) * TILE
        y = (ty + 0.35 + hash01(i, 6, 80) * 0.3) * TILE
        if math.hypot(x - SPAWN[0], y - SPAWN[1]) < 54:
            continue
        if any(math.hypot(x - px, y - py) < rad for px, py, rad in props):
            continue
        roll = hash01(i, 7, 80)
        if roll < 0.38:
            tex = "grass_a" if hash01(i, 8, 80) < 0.5 else "grass_b"
        elif roll < 0.58:
            tex = "bush"
        elif roll < 0.74:
            tex = "fern"
        elif roll < 0.9:
            tex = "flower_y" if hash01(i, 9, 80) < 0.5 else "flower_p"
        else:
            tex = "reed"
            if pond_sdf(x, y) > 36:
                tex = "fern"
        out.append({
            "tex": tex,
            "x": round(x, 1),
            "y": round(y, 1),
            "flip": 1 if hash01(i, 10, 80) > 0.5 else 0,
            "scale": round(0.85 + hash01(i, 11, 80) * 0.4, 2),
        })
    return out


def build(root: Path, hash01, write_png, blank, put, kind_of) -> None:
    def put_a(buf, w, x, y, rgb, a: int) -> None:
        if a <= 0 or x < 0 or y < 0 or x >= w:
            return
        hh = len(buf) // (w * 4)
        if y >= hh:
            return
        i = (y * w + x) * 4
        sa = a / 255.0
        da = buf[i + 3] / 255.0
        out_a = sa + da * (1.0 - sa)
        if out_a <= 0.0:
            return
        for c in range(3):
            buf[i + c] = int((rgb[c] * sa + buf[i + c] * da * (1.0 - sa)) / out_a)
        buf[i + 3] = int(out_a * 255)

    write_png(root / "assets/maps/clearing.png", W, H, paint_ground(hash01, blank, put))
    for name, variant in (("tree_a", 0), ("tree_b", 1), ("tree_c", 2)):
        tw, th, raw = paint_tree(hash01, blank, put_a, variant)
        write_png(root / "assets/props" / f"{name}.png", tw, th, raw)
    rw, rh, rock = paint_rock(hash01, blank, put_a)
    write_png(root / "assets/props/rock.png", rw, rh, rock)
    for name, painter in (
        ("bush", lambda: paint_bush(blank, put_a)),
        ("grass_a", lambda: paint_tuft(blank, put_a, False)),
        ("grass_b", lambda: paint_tuft(blank, put_a, True)),
        ("fern", lambda: paint_fern(blank, put_a)),
        ("flower_y", lambda: paint_flower(blank, put_a, (232, 196, 72))),
        ("flower_p", lambda: paint_flower(blank, put_a, (214, 120, 156))),
        ("reed", lambda: paint_reed(blank, put_a)),
    ):
        pw, ph, raw = painter()
        write_png(root / "assets/props" / f"{name}.png", pw, ph, raw)
    for kind in ("glow", "flame", "smoke", "spark"):
        sw, sh, raw = paint_soft(blank, put_a, kind)
        write_png(root / "assets/vfx" / f"{kind}.png", sw, sh, raw)
    bw, bh, shaft = paint_shaft(blank, put_a)
    write_png(root / "assets/vfx/shaft.png", bw, bh, shaft)
    ww, wh, water = paint_water(blank, put)
    write_png(root / "assets/maps/pond.png", ww, wh, water)

    blocked = []
    for ty in range(ROWS):
        for tx in range(COLS):
            if kind_of(tx, ty) in ("wall", "water"):
                blocked.append([tx, ty])
    props = []
    layout = (
        {"kind": "tree", "tx": 8, "ty": 15, "variant": 0, "r": 18},
        {"kind": "tree", "tx": 26, "ty": 14, "variant": 1, "r": 18},
        {"kind": "tree", "tx": 21, "ty": 5, "variant": 2, "r": 16},
        {"kind": "tree", "tx": 29, "ty": 9, "variant": 1, "r": 18, "flip": 1},
        {"kind": "tree", "tx": 13, "ty": 17, "variant": 2, "r": 16, "flip": 1},
        {"kind": "rock", "tx": 11, "ty": 10, "variant": 0, "r": 14},
        {"kind": "rock", "tx": 23, "ty": 16, "variant": 1, "r": 14},
        {"kind": "rock", "tx": 16, "ty": 7, "variant": 2, "r": 12},
    )
    names = {0: "tree_a", 1: "tree_b", 2: "tree_c"}
    for prop in layout:
        tex = "rock" if prop["kind"] == "rock" else names[prop["variant"]]
        props.append({
            "kind": prop["kind"],
            "tex": tex,
            "x": (prop["tx"] + 0.5) * TILE,
            "y": (prop["ty"] + 0.5) * TILE,
            "r": prop["r"],
            "flip": prop.get("flip", 0),
        })
    data = {
        "tile": TILE,
        "cols": COLS,
        "rows": ROWS,
        "spawn": [SPAWN[0], SPAWN[1]],
        "blocked": blocked,
        "props": props,
        "decals": _decals(hash01),
        "pond": [6 * TILE, 5 * TILE, 160, 96],
    }
    (root / "data/clearing.json").write_text(json.dumps(data) + "\n", encoding="utf-8")
    print(f"clareira rica {W}x{H} decals {len(data['decals'])} blocked {len(blocked)}")
