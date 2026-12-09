#!/usr/bin/env python3
"""Gera o chão da clareira e os sprites de Ascuas / Giro de Fogo.

Não abre o Godot. Rode na raiz do projeto:

    python3 tools/gen_slice_assets.py

O hash copia G.U.hash de js/core/util.js (o desenho do fogo depende dele).
As formas copiam "fire" e "firearc" de js/entities/vfx.js, paleta fire.
"""

from __future__ import annotations

import json
import math
import struct
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

TILE = 32          # px de mundo; 16 px de arte × escala 2 do jogo web
ART = 16
COLS = 34
ROWS = 22
SPAWN = (17 * TILE + TILE // 2, 11 * TILE + TILE // 2)  # (560, 368)

# Paleta do bioma Bosque Umbrío (js/world/tiles.js).
GRASS = ((0x3E, 0x7A, 0x39), (0x44, 0x81, 0x3D), (0x39, 0x71, 0x34))
GRASS_SPECK = (0x2F, 0x5F, 0x2B)
GRASS_LIGHT = (0x5F, 0x9D, 0x50)
FLOWERS = ((0xF4, 0xD6, 0x5C), (0xF3, 0x9A, 0xC0), (0xEE, 0xF2, 0xFF))
DIRT = ((0x7D, 0x67, 0x42), (0x73, 0x5E, 0x3B), (0x86, 0x70, 0x4A))
WATER = (0x3B, 0x7F, 0xC6)
WATER_DEEP = (0x2C, 0x64, 0xA6)
FOAM = (0xB3, 0xDE, 0xFA)
WALL_TOP = ((0x5D, 0x6E, 0x49), (0x67, 0x7A, 0x50), (0x56, 0x65, 0x44))
WALL_LIGHT = (0x88, 0xA0, 0x6E)
WALL_EDGE = (0x26, 0x30, 0x1F)
WALL_FACE = (0x3E, 0x49, 0x34)
WALL_FACE_DARK = (0x23, 0x2A, 0x1D)
LEAF = ((0x23, 0x5A, 0x2B), (0x2F, 0x75, 0x35), (0x45, 0x94, 0x3F), (0x64, 0xB2, 0x52))
TRUNK = ((0x5B, 0x3B, 0x22), (0x7A, 0x51, 0x30))
ROCK = ((0x5E, 0x66, 0x70), (0x7F, 0x88, 0x93), (0xA1, 0xAA, 0xB4))
FIRE = {
    "o": (0x6B, 0x12, 0x00, 255),
    "d": (0xB8, 0x30, 0x0A, 255),
    "m": (0xFF, 0x6A, 0x1F, 255),
    "l": (0xFF, 0xB2, 0x2E, 255),
    "w": (0xFF, 0xF2, 0xA0, 255),
}

# Lago no canto noroeste. Caminho de terra ao sul, sem furar o muro.
POND = {(x, y) for x in range(6, 11) for y in range(5, 8)}
PATH = {(17, 15), (17, 16), (17, 17), (17, 18), (17, 19), (16, 18), (18, 18), (16, 19), (18, 19)}
FLOWER_CLUSTERS = ((9, 9), (20, 16), (27, 6), (14, 8))
PROPS = (
    {"kind": "tree", "tx": 8, "ty": 15, "variant": 0, "r": 18},
    {"kind": "tree", "tx": 26, "ty": 14, "variant": 1, "r": 18},
    {"kind": "tree", "tx": 21, "ty": 5, "variant": 2, "r": 16},
    {"kind": "tree", "tx": 29, "ty": 9, "variant": 1, "r": 18, "flip": 1},
    {"kind": "tree", "tx": 13, "ty": 17, "variant": 0, "r": 16, "flip": 1},
    {"kind": "rock", "tx": 11, "ty": 10, "variant": 0, "r": 14},
    {"kind": "rock", "tx": 23, "ty": 16, "variant": 1, "r": 14},
    {"kind": "rock", "tx": 16, "ty": 7, "variant": 2, "r": 12},
)


def i32(n: int) -> int:
    n &= 0xFFFFFFFF
    if n >= 0x80000000:
        n -= 0x100000000
    return n


def u32(n: int) -> int:
    return n & 0xFFFFFFFF


def imul(a: int, b: int) -> int:
    return i32(i32(a) * i32(b))


def hash01(x: int, y: int, seed: int = 0) -> float:
    """G.U.hash — inteiros de 32 bits, igual ao JS."""
    h = i32(
        u32(imul(int(x), 374761393))
        ^ u32(imul(int(y), 668265263))
        ^ u32(imul(int(seed), 2246822519))
    )
    h = imul(i32(u32(h) ^ (u32(h) >> 13)), 1274126177)
    h = i32(u32(h) ^ (u32(h) >> 16))
    return u32(h) / 4294967296


def jround(v: float) -> int:
    return int(math.floor(v + 0.5))


def write_png(path: Path, w: int, h: int, rgba: bytes) -> None:
    if len(rgba) != w * h * 4:
        raise SystemExit(f"PNG {path} tamanho {len(rgba)} != {w}*{h}*4")

    def chunk(tag: bytes, data: bytes) -> bytes:
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    rows = [b"\x00" + rgba[y * w * 4:(y + 1) * w * 4] for y in range(h)]
    ihdr = struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(b"".join(rows), 9)) + chunk(b"IEND", b"")
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(png)


def scale2(src_w: int, src_h: int, rgba: bytes) -> bytes:
    out = bytearray(src_w * 2 * src_h * 2 * 4)
    dw = src_w * 2
    for y in range(src_h):
        for x in range(src_w):
            px = rgba[(y * src_w + x) * 4:(y * src_w + x) * 4 + 4]
            for dy in (0, 1):
                for dx in (0, 1):
                    i = ((y * 2 + dy) * dw + (x * 2 + dx)) * 4
                    out[i:i + 4] = px
    return bytes(out)


def blank(w: int, h: int) -> bytearray:
    return bytearray(w * h * 4)


def put(buf: bytearray, w: int, x: int, y: int, rgb, a: int = 255) -> None:
    if x < 0 or y < 0 or x >= w:
        return
    h = len(buf) // (w * 4)
    if y >= h:
        return
    i = (y * w + x) * 4
    buf[i:i + 4] = bytes((rgb[0], rgb[1], rgb[2], a))


class Grid:
    def __init__(self, w: int, h: int) -> None:
        self.w = w
        self.h = h
        self.g = [[None for _ in range(w)] for _ in range(h)]

    def set(self, x: float, y: float, c: str) -> None:
        xi, yi = jround(x), jround(y)
        if 0 <= xi < self.w and 0 <= yi < self.h:
            self.g[yi][xi] = c

    def get(self, x: int, y: int):
        if 0 <= x < self.w and 0 <= y < self.h:
            return self.g[y][x]
        return None

    def fill(self, fn) -> None:
        for y in range(self.h):
            for x in range(self.w):
                c = fn(x, y)
                if c:
                    self.g[y][x] = c

    def outline(self) -> None:
        marks = []
        for y in range(self.h):
            for x in range(self.w):
                if self.g[y][x]:
                    continue
                for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    c = self.get(x + a, y + b)
                    if c and c != "o":
                        marks.append((x, y))
                        break
        for x, y in marks:
            self.g[y][x] = "o"

    def rgba(self) -> bytes:
        raw = bytearray(self.w * self.h * 4)
        for y in range(self.h):
            for x in range(self.w):
                c = self.g[y][x]
                if not c:
                    continue
                raw[(y * self.w + x) * 4:(y * self.w + x) * 4 + 4] = bytes(FIRE[c])
        return bytes(raw)


def shape_fire(frame: int) -> Grid:
    p = Grid(15, 11)
    cx, cy = 10.2, 5.0

    def tongue(y_off: float, length: int, ph: int) -> None:
        for x in range(length + 1):
            t = x / length
            th = 0.35 + t * (2.4 - abs(y_off) * 0.35) + (hash01(x, frame, 3 + ph) - 0.5) * 0.6
            yc = cy + y_off * t + math.sin(x * 1.1 + frame * 2.1 + ph) * 0.9 * (1 - t)
            for y in range(p.h):
                d = abs(y - yc)
                if d > th:
                    continue
                if t < 0.3 and hash01(x + frame * 3, y, 5 + ph) < 0.35:
                    continue
                r = d / max(th, 0.6)
                col = "l" if r < 0.35 and t > 0.45 else "m" if r < 0.72 else "d"
                p.set(x + 1 + (1 if ph else 0), y, col)

    tongue(-2.2, 6, 1)
    tongue(2.2, 6, 2)
    tongue(0, 9, 0)
    for y in range(p.h):
        for x in range(p.w):
            dx, dy = x - cx, (y - cy) * 1.05
            d = math.hypot(dx, dy) + (hash01(x, y + frame * 5, 9) - 0.5) * 0.45
            if d > 3.7:
                continue
            lit = math.hypot(dx + 0.9, dy + 0.5)
            p.set(x, y, "w" if lit < 1.2 else "l" if lit < 2.2 else "m" if d < 2.8 else "d")
    p.set(jround(cx + 3.4), jround(cy - 1), "l")
    p.set(1 + frame, 1 + (frame % 2) * 8, "l")
    p.set(0, 7 - frame * 2, "m")
    p.outline()
    return p


def shape_firearc(frame: int) -> Grid:
    p = Grid(15, 11)
    cx, cy = 11, 5
    for x in range(13):
        t = x / 12
        th = 0.3 + (t ** 0.8) * 2.5 + (hash01(x, frame, 3) - 0.5) * 0.55
        yc = cy + 1.6 * (1 - t) * (1 - t) + math.sin(x * 0.95 + frame * 2.1) * 0.55 * (1 - t)
        for y in range(p.h):
            d = abs(y - yc)
            if d > th:
                continue
            if t < 0.25 and hash01(x + frame * 2, y, 5) < 0.45:
                continue
            r = d / max(th, 0.5)
            if r < 0.3 and t > 0.5:
                col = "w"
            elif r < 0.6 and t > 0.2:
                col = "l"
            elif r < 0.82:
                col = "m"
            else:
                col = "d"
            p.set(x + 1, y, col)

    def head(x: int, y: int):
        d = math.hypot(x - cx, (y - cy) * 1.1)
        if d < 1.1:
            return "w"
        if d < 2.1:
            return "l"
        if d < 3.2 and x >= cx - 1:
            return "m"
        return None

    p.fill(head)
    p.set(2 + frame, 1 + frame, "l")
    p.set(4 - frame, 9, "m")
    p.set(13, 2 + frame, "l")
    p.outline()
    return p


def strip(frames: list[Grid]) -> tuple[int, int, bytes]:
    w, h = frames[0].w, frames[0].h
    raw = blank(w * len(frames), h)
    for i, frame in enumerate(frames):
        src = frame.rgba()
        for y in range(h):
            for x in range(w):
                px = src[(y * w + x) * 4:(y * w + x) * 4 + 4]
                if px[3] == 0:
                    continue
                dst = (y * (w * len(frames)) + (i * w + x)) * 4
                raw[dst:dst + 4] = px
    return w * len(frames), h, bytes(raw)


def is_wall(tx: int, ty: int) -> bool:
    return tx < 2 or ty < 2 or tx >= COLS - 2 or ty >= ROWS - 2


def kind_of(tx: int, ty: int) -> str:
    if is_wall(tx, ty):
        return "wall"
    if (tx, ty) in POND:
        return "water"
    if (tx, ty) in PATH:
        return "dirt"
    return "grass"


def shade(rgb, k: float):
    return tuple(max(0, min(255, int(c * (1.0 - k)))) for c in rgb)


def paint_map() -> bytes:
    aw, ah = COLS * ART, ROWS * ART
    buf = blank(aw, ah)
    for ty in range(ROWS):
        for tx in range(COLS):
            kind = kind_of(tx, ty)
            north = kind_of(tx, ty - 1) if ty else "wall"
            south = kind_of(tx, ty + 1) if ty < ROWS - 1 else "wall"
            west = kind_of(tx - 1, ty) if tx else "wall"
            east = kind_of(tx + 1, ty) if tx < COLS - 1 else "wall"
            ox, oy = tx * ART, ty * ART
            dist = math.hypot((tx + 0.5) - 17.5, (ty + 0.5) - 11.0)
            rim = max(0.0, min(0.16, (dist - 7.0) / 10.0))
            for y in range(ART):
                for x in range(ART):
                    wx, wy = tx * ART + x, ty * ART + y
                    if kind == "grass":
                        # Manchas de 5 px, não um quadrado por tile — o chão não vira xadrez.
                        base = GRASS[int(hash01(wx // 5, wy // 5, 1) * 3) % 3]
                        n = hash01(wx, wy, 2)
                        if n < 0.045:
                            col = GRASS_SPECK
                        elif n > 0.965:
                            col = GRASS_LIGHT
                        else:
                            col = base
                        col = shade(col, rim)
                    elif kind == "dirt":
                        col = DIRT[int(hash01(wx, wy, 4) * 3) % 3]
                        if hash01(wx, wy, 5) < 0.08:
                            col = shade(col, 0.12)
                    elif kind == "water":
                        col = WATER_DEEP if hash01(wx, wy, 6) < 0.45 else WATER
                        if hash01(wx, wy, 7) > 0.92:
                            col = (0x8C, 0xCA, 0xFF)
                        edge = (
                            (y < 2 and north != "water")
                            or (y > 13 and south != "water")
                            or (x < 2 and west != "water")
                            or (x > 13 and east != "water")
                        )
                        if edge:
                            col = FOAM if hash01(wx, wy, 8) > 0.35 else WATER
                    else:
                        top = WALL_TOP[int(hash01(tx, ty, 3) * 3) % 3]
                        col = WALL_LIGHT if hash01(wx, wy, 11) > 0.86 else top
                        floor_s = south != "wall"
                        if floor_s and y >= 11:
                            col = WALL_FACE if y < 14 else WALL_FACE_DARK
                        if floor_s and y == 10:
                            col = WALL_EDGE
                        if north != "wall" and y == 0:
                            col = WALL_EDGE
                        if west != "wall" and x == 0:
                            col = WALL_EDGE
                        if east != "wall" and x == 15:
                            col = WALL_EDGE
                    put(buf, aw, ox + x, oy + y, col)
            if kind == "grass":
                near_spawn = math.hypot(tx - 17, ty - 11) < 2.4
                clustered = any(abs(tx - cx) <= 1 and abs(ty - cy) <= 1 for cx, cy in FLOWER_CLUSTERS)
                sparse = hash01(tx, ty, 9) < 0.10
                if not near_spawn and (clustered or sparse):
                    col = FLOWERS[int(hash01(tx, ty, 10) * 3) % 3]
                    fx = 4 + int(hash01(tx, ty, 12) * 8)
                    fy = 4 + int(hash01(tx, ty, 13) * 8)
                    put(buf, aw, ox + fx, oy + fy, col)
                    put(buf, aw, ox + fx + 1, oy + fy, col)
                    put(buf, aw, ox + fx, oy + fy + 1, shade(col, 0.25))
                    if hash01(tx, ty, 14) > 0.5:
                        put(buf, aw, ox + fx - 2, oy + fy + 3, FLOWERS[1])
    return scale2(aw, ah, bytes(buf))


def outline_rgba(buf: bytearray, w: int, h: int, color) -> None:
    marks = []
    for y in range(h):
        for x in range(w):
            if buf[(y * w + x) * 4 + 3]:
                continue
            for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + a, y + b
                if 0 <= nx < w and 0 <= ny < h and buf[(ny * w + nx) * 4 + 3]:
                    marks.append((x, y))
                    break
    for x, y in marks:
        put(buf, w, x, y, color)


def paint_tree(variant: int) -> tuple[int, int, bytes]:
    w, h = 34, 56
    buf = blank(w, h)
    cx = 16 + (variant - 1)
    cy = 22
    rx, ry = 14, 15
    for y in range(h):
        for x in range(w):
            dx = (x - cx) / rx
            dy = (y - cy) / ry
            if dx * dx + dy * dy > 1:
                continue
            n = hash01(x, y, 20 + variant)
            col = LEAF[0 if n < 0.2 else 1 if n < 0.55 else 2 if n < 0.85 else 3]
            if y < cy - 4 and x < cx:
                col = LEAF[3] if n > 0.6 else LEAF[2]
            put(buf, w, x, y, col)
    for y in range(40, 56):
        half = 3 if y < 52 else 4
        for x in range(cx - half, cx + half + 1):
            col = TRUNK[0 if hash01(x, y, 30) < 0.55 else 1]
            put(buf, w, x, y, col)
    outline_rgba(buf, w, h, (0x14, 0x28, 0x12))
    world = scale2(w, h, bytes(buf))
    return w * 2, h * 2, world


def paint_rock(variant: int) -> tuple[int, int, bytes]:
    w, h = 18, 14
    buf = blank(w, h)
    for y in range(h):
        for x in range(w):
            dx, dy = x - 8.5, y - 6.5
            ang = (math.atan2(dy, dx) + math.pi) / (2 * math.pi) * 5
            i = int(ang) % 5
            rad = 5.2 + hash01(i, variant, 40) * 1.6
            if math.hypot(dx, dy) > rad:
                continue
            lit = (-dx * 0.55 - dy * 0.75) / rad
            col = ROCK[2 if lit > 0.25 else 1 if lit > -0.25 else 0]
            put(buf, w, x, y, col)
    outline_rgba(buf, w, h, (0x2A, 0x30, 0x36))
    world = scale2(w, h, bytes(buf))
    return w * 2, h * 2, world


def check_hash() -> None:
    samples = {
        (3, 5, 1): 0.82870252,
        (0, 0, 0): 0.0,
        (12, 4, 7): 0.98089057,
    }
    for (x, y, s), expect in samples.items():
        got = hash01(x, y, s)
        if abs(got - expect) > 1e-6:
            raise SystemExit(f"hash({x},{y},{s}) = {got} ; esperado {expect}")


def main() -> None:
    check_hash()
    import rich_art
    rich_art.build(ROOT, hash01, write_png, blank, put, kind_of)
    ew, eh, ember = strip([shape_fire(0), shape_fire(1), shape_fire(2)])
    write_png(ROOT / "assets/vfx/ember.png", ew, eh, ember)
    fw, fh, arc = strip([shape_firearc(0), shape_firearc(1), shape_firearc(2)])
    write_png(ROOT / "assets/vfx/firearc.png", fw, fh, arc)
    print(f"tiras de pixel ember {ew}x{eh} firearc {fw}x{fh}")


if __name__ == "__main__":
    main()
