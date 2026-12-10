#!/usr/bin/env python3
"""Gerador determinístico em pixel art cartográfica para Apokelypse 2.

Gera duas texturas em pixel art pura (paleta restrita estilo Pokémon GBA/DS
FireRed + HeartGold, dithering Bayer 4x4, relevo sombreado e sem anti-aliasing
borrado nem texto dentro das imagens):
  - assets/maps/world_map.png (616x256 arte -> 1232x512 em 2x)
  - assets/maps/kanto_map.png (400x280 arte -> 800x560 em 2x)
"""

from __future__ import annotations

import math
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
OUT_DIR = ROOT / "assets" / "maps"

# ---------------------------------------------------------------------------
# Paleta restrita estilo Pokémon GBA/DS (FireRed / HeartGold)
# ---------------------------------------------------------------------------

PALETTE_HEX = {
    "OCEAN_ABYSS": "#1676a6",
    "OCEAN_DEEP": "#1c8dc0",
    "OCEAN_MID": "#27a8d4",
    "OCEAN_SHALLOW": "#40c9e3",
    "OCEAN_REEF": "#6ee3ec",
    "FOAM_INNER": "#c4f7f5",
    "FOAM_WHITE": "#eefcfc",
    "COAST_OUTLINE": "#103a52",
    "SAND_LIGHT": "#f7e39c",
    "SAND_MID": "#e6bf65",
    "SAND_DARK": "#c7943e",
    "OCHRE_WARM": "#d6a04a",
    "GRASS_BRIGHT": "#6ecc52",
    "GRASS_MID": "#48ad42",
    "GRASS_SHADE": "#318838",
    "HIGHLAND_OLIVE": "#82b846",
    "HIGHLAND_GOLD": "#b8c24c",
    "FOREST_DARK": "#1a5226",
    "FOREST_MID": "#266e30",
    "FOREST_LITE": "#3e9942",
    "MTN_OUTLINE": "#362b40",
    "MTN_SHADE": "#675770",
    "MTN_MID": "#8c7b91",
    "MTN_LIT": "#b9aab8",
    "SNOW_SHADE": "#b8d6eb",
    "SNOW_BRIGHT": "#f2f8fd",
    "VOLC_DARK": "#42272c",
    "VOLC_ROCK": "#6e3c3c",
    "LAVA_GLOW": "#ff702e",
    "LAVA_CORE": "#ffe25c",
    "RIVER_DARK": "#1c73b5",
    "RIVER_MAIN": "#3ab2f0",
    "RIVER_LITE": "#94e6ff",
    "ROAD_EDGE": "#825229",
    "ROAD_MAIN": "#f5d07a",
    "ROAD_PAVED": "#ebe0be",
    "BRIDGE_WOOD": "#c98740",
    "BRIDGE_RAIL": "#6b3f1c",
    "SEA_DOT": "#fff0a8",
    "SEA_DOT_SHADE": "#145778",
    "TOWN_INK": "#23192b",
    "TOWN_RED": "#e64535",
    "TOWN_BLUE": "#3d88eb",
    "TOWN_PURPLE": "#8a50c7",
    "TOWN_ROOF_LT": "#ff7c69",
    "GOLD_LIGHT": "#ffe478",
    "GOLD_MID": "#d9a241",
    "GOLD_DARK": "#8a5c1d",
    "CLOUD_WHITE": "#f5fcff",
    "CLOUD_SHADE": "#bde3f2",
}

PAL_NAMES = list(PALETTE_HEX.keys())
IDX = {name: i for i, name in enumerate(PAL_NAMES)}


def _hex_rgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


PAL_RGB = [_hex_rgb(PALETTE_HEX[name]) for name in PAL_NAMES]

BAYER_4X4 = (
    (0, 8, 2, 10),
    (12, 4, 14, 6),
    (3, 11, 1, 9),
    (15, 7, 13, 5),
)

# ---------------------------------------------------------------------------
# Ruído determinístico & utilitários
# ---------------------------------------------------------------------------


def ihash(x: int, y: int, seed: int) -> int:
    n = (x * 374761393 + y * 668265263 + seed * 1442695041) & 0xFFFFFFFF
    n = (n ^ (n >> 13)) * 1274126177 & 0xFFFFFFFF
    return n ^ (n >> 16)


def val_noise(x: float, y: float, seed: int) -> float:
    ix = math.floor(x)
    iy = math.floor(y)
    fx = x - ix
    fy = y - iy
    ux = fx * fx * (3.0 - 2.0 * fx)
    uy = fy * fy * (3.0 - 2.0 * fy)
    a = (ihash(ix, iy, seed) & 0xFFFF) / 65535.0
    b = (ihash(ix + 1, iy, seed) & 0xFFFF) / 65535.0
    c = (ihash(ix, iy + 1, seed) & 0xFFFF) / 65535.0
    d = (ihash(ix + 1, iy + 1, seed) & 0xFFFF) / 65535.0
    return a + (b - a) * ux + (c - a) * uy + (a - b - c + d) * ux * uy


def fbm(x: float, y: float, seed: int, octaves: int = 3) -> float:
    total = 0.0
    amp = 0.5
    freq = 1.0
    norm = 0.0
    for i in range(octaves):
        total += amp * val_noise(x * freq, y * freq, seed + i * 101)
        norm += amp
        amp *= 0.5
        freq *= 2.05
    return total / norm


def bayer_pick(x: int, y: int, t: float, c_low: int, c_high: int) -> int:
    if t <= 0.0:
        return c_low
    if t >= 1.0:
        return c_high
    thresh = (BAYER_4X4[y & 3][x & 3] + 0.5) / 16.0
    return c_high if t > thresh else c_low


def chamfer_dist(mask: bytearray, w: int, h: int, target: int) -> list[int]:
    """Distância chamfer (2, 3) aproximando distância euclidiana em O(W*H)."""
    inf = 999999
    dist = [0 if mask[i] == target else inf for i in range(w * h)]
    # Passo frente
    for y in range(h):
        row = y * w
        for x in range(w):
            i = row + x
            d = dist[i]
            if d == 0:
                continue
            if x > 0:
                d = min(d, dist[i - 1] + 2)
            if y > 0:
                up = i - w
                d = min(d, dist[up] + 2)
                if x > 0:
                    d = min(d, dist[up - 1] + 3)
                if x + 1 < w:
                    d = min(d, dist[up + 1] + 3)
            dist[i] = d
    # Passo trás
    for y in range(h - 1, -1, -1):
        row = y * w
        for x in range(w - 1, -1, -1):
            i = row + x
            d = dist[i]
            if d == 0:
                continue
            if x + 1 < w:
                d = min(d, dist[i + 1] + 2)
            if y + 1 < h:
                dn = i + w
                d = min(d, dist[dn] + 2)
                if x > 0:
                    d = min(d, dist[dn - 1] + 3)
                if x + 1 < w:
                    d = min(d, dist[dn + 1] + 3)
            dist[i] = d
    return dist


# ---------------------------------------------------------------------------
# Canvas em pixel art indexada
# ---------------------------------------------------------------------------


class PixelCanvas:
    def __init__(self, w: int, h: int) -> None:
        self.w = w
        self.h = h
        self.buf = bytearray(w * h)
        self.land = bytearray(w * h)
        self.prot_land = bytearray(w * h)
        self.prot_water = bytearray(w * h)
        self.coast_cliff = bytearray(w * h)
        self.reef_boost = bytearray(w * h)

    def in_bounds(self, x: int, y: int) -> bool:
        return 0 <= x < self.w and 0 <= y < self.h

    def set_px(self, x: int, y: int, col: str | int) -> None:
        if 0 <= x < self.w and 0 <= y < self.h:
            self.buf[y * self.w + x] = IDX[col] if isinstance(col, str) else col

    def get_px(self, x: int, y: int) -> int:
        if 0 <= x < self.w and 0 <= y < self.h:
            return self.buf[y * self.w + x]
        return 0

    def is_land(self, x: int, y: int) -> bool:
        return 0 <= x < self.w and 0 <= y < self.h and self.land[y * self.w + x] == 1

    # --- Máscaras de terreno ---

    def _paint_mask_poly(self, mask: bytearray, pts: list[tuple[float, float]], val: int) -> None:
        n = len(pts)
        if n < 3:
            return
        min_y = max(0, int(math.floor(min(p[1] for p in pts))))
        max_y = min(self.h - 1, int(math.ceil(max(p[1] for p in pts))))
        for y in range(min_y, max_y + 1):
            py = y + 0.5
            xs: list[float] = []
            j = n - 1
            for i in range(n):
                xi, yi = pts[i]
                xj, yj = pts[j]
                if (yi > py) != (yj > py):
                    x_int = xi + (py - yi) * (xj - xi) / (yj - yi)
                    xs.append(x_int)
                j = i
            xs.sort()
            row = y * self.w
            for k in range(0, len(xs) - 1, 2):
                x0 = max(0, int(math.floor(xs[k])))
                x1 = min(self.w - 1, int(math.floor(xs[k + 1] - 0.001)))
                for x in range(x0, x1 + 1):
                    mask[row + x] = val

    def _paint_mask_ellipse(
        self, mask: bytearray, cx: float, cy: float, rx: float, ry: float, val: int
    ) -> None:
        x0 = max(0, int(math.floor(cx - rx)))
        x1 = min(self.w - 1, int(math.ceil(cx + rx)))
        y0 = max(0, int(math.floor(cy - ry)))
        y1 = min(self.h - 1, int(math.ceil(cy + ry)))
        inv_rx2 = 1.0 / max(0.25, rx * rx)
        inv_ry2 = 1.0 / max(0.25, ry * ry)
        for y in range(y0, y1 + 1):
            dy = (y + 0.5) - cy
            dy2 = dy * dy * inv_ry2
            if dy2 > 1.0:
                continue
            row = y * self.w
            for x in range(x0, x1 + 1):
                dx = (x + 0.5) - cx
                if dx * dx * inv_rx2 + dy2 <= 1.0:
                    mask[row + x] = val

    def _paint_mask_capsule(
        self, mask: bytearray, x0: float, y0: float, x1: float, y1: float, r: float, val: int
    ) -> None:
        bx0 = max(0, int(math.floor(min(x0, x1) - r)))
        bx1 = min(self.w - 1, int(math.ceil(max(x0, x1) + r)))
        by0 = max(0, int(math.floor(min(y0, y1) - r)))
        by1 = min(self.h - 1, int(math.ceil(max(y0, y1) + r)))
        vx = x1 - x0
        vy = y1 - y0
        len2 = vx * vx + vy * vy
        r2 = r * r
        for y in range(by0, by1 + 1):
            py = y + 0.5
            row = y * self.w
            for x in range(bx0, bx1 + 1):
                px = x + 0.5
                if len2 <= 1e-6:
                    dx, dy = px - x0, py - y0
                else:
                    t = max(0.0, min(1.0, ((px - x0) * vx + (py - y0) * vy) / len2))
                    dx = px - (x0 + t * vx)
                    dy = py - (y0 + t * vy)
                if dx * dx + dy * dy <= r2:
                    mask[row + x] = val

    def add_poly(self, pts: list[tuple[float, float]]) -> None:
        self._paint_mask_poly(self.land, pts, 1)

    def sub_poly(self, pts: list[tuple[float, float]]) -> None:
        self._paint_mask_poly(self.land, pts, 0)

    def add_ellipse(self, cx: float, cy: float, rx: float, ry: float) -> None:
        self._paint_mask_ellipse(self.land, cx, cy, rx, ry, 1)

    def sub_ellipse(self, cx: float, cy: float, rx: float, ry: float) -> None:
        self._paint_mask_ellipse(self.land, cx, cy, rx, ry, 0)

    def add_capsule(self, x0: float, y0: float, x1: float, y1: float, r: float) -> None:
        self._paint_mask_capsule(self.land, x0, y0, x1, y1, r, 1)

    def sub_capsule(self, x0: float, y0: float, x1: float, y1: float, r: float) -> None:
        self._paint_mask_capsule(self.land, x0, y0, x1, y1, r, 0)

    def protect_land_capsule(self, x0: float, y0: float, x1: float, y1: float, r: float) -> None:
        self._paint_mask_capsule(self.prot_land, x0, y0, x1, y1, r, 1)
        self._paint_mask_capsule(self.land, x0, y0, x1, y1, r, 1)

    def protect_land_ellipse(self, cx: float, cy: float, rx: float, ry: float) -> None:
        self._paint_mask_ellipse(self.prot_land, cx, cy, rx, ry, 1)
        self._paint_mask_ellipse(self.land, cx, cy, rx, ry, 1)

    def protect_water_capsule(self, x0: float, y0: float, x1: float, y1: float, r: float) -> None:
        self._paint_mask_capsule(self.prot_water, x0, y0, x1, y1, r, 1)
        self._paint_mask_capsule(self.land, x0, y0, x1, y1, r, 0)

    def protect_water_ellipse(self, cx: float, cy: float, rx: float, ry: float) -> None:
        self._paint_mask_ellipse(self.prot_water, cx, cy, rx, ry, 1)
        self._paint_mask_ellipse(self.land, cx, cy, rx, ry, 0)

    def add_reef_zone(self, cx: float, cy: float, rx: float, ry: float) -> None:
        self._paint_mask_ellipse(self.reef_boost, cx, cy, rx, ry, 1)

    def roughen_coast(self, seed: int, scale: float = 0.16) -> None:
        """Dá recorte orgânico em pixel art nas bordas preservando canais e pontos protegidos."""
        d_water = chamfer_dist(self.land, self.w, self.h, 0)
        d_land = chamfer_dist(self.land, self.w, self.h, 1)
        new_land = bytearray(self.land)
        for y in range(1, self.h - 1):
            row = y * self.w
            for x in range(1, self.w - 1):
                i = row + x
                if self.prot_land[i] or self.prot_water[i]:
                    continue
                n = fbm(x * scale, y * scale, seed, octaves=3)
                if self.land[i] == 1:
                    if d_water[i] <= 4 and n < 0.34 - 0.04 * (d_water[i] - 2):
                        new_land[i] = 0
                else:
                    if d_land[i] <= 4 and n > 0.64 + 0.05 * (d_land[i] - 2):
                        new_land[i] = 1
        # Limpeza celular suave (remove furos 1px e poeira isolada 1px)
        clean = bytearray(new_land)
        for y in range(1, self.h - 1):
            row = y * self.w
            for x in range(1, self.w - 1):
                i = row + x
                if self.prot_land[i] or self.prot_water[i]:
                    continue
                nbr = (
                    new_land[i - 1]
                    + new_land[i + 1]
                    + new_land[i - self.w]
                    + new_land[i + self.w]
                )
                if new_land[i] == 0 and nbr >= 3:
                    clean[i] = 1
                elif new_land[i] == 1 and nbr == 0:
                    clean[i] = 0
        self.land = clean

    # --- Desenho cartográfico base ---

    def paint_ocean_and_coast(self, wave_seed: int = 77) -> tuple[list[int], list[int]]:
        """Pinta oceano em camadas Bayer 4x4, espuma costeira em 2 níveis e contorno 1px."""
        d_land = chamfer_dist(self.land, self.w, self.h, 1)
        d_water = chamfer_dist(self.land, self.w, self.h, 0)

        c_abyss = IDX["OCEAN_ABYSS"]
        c_deep = IDX["OCEAN_DEEP"]
        c_mid = IDX["OCEAN_MID"]
        c_shal = IDX["OCEAN_SHALLOW"]
        c_reef = IDX["OCEAN_REEF"]
        c_foam_in = IDX["FOAM_INNER"]
        c_foam_w = IDX["FOAM_WHITE"]
        c_outline = IDX["COAST_OUTLINE"]

        for y in range(self.h):
            row = y * self.w
            for x in range(self.w):
                i = row + x
                if self.land[i] == 1:
                    # Contorno escuro marinho 1px (4-vizinhos com água)
                    adj_water = (
                        x == 0
                        or y == 0
                        or x == self.w - 1
                        or y == self.h - 1
                        or self.land[i - 1] == 0
                        or self.land[i + 1] == 0
                        or self.land[i - self.w] == 0
                        or self.land[i + self.w] == 0
                    )
                    if adj_water:
                        self.buf[i] = c_outline
                    continue

                dl = d_land[i]
                reef = self.reef_boost[i] == 1
                # Camada 1: espuma clara colada na costa (1 px + brilho em dither)
                if dl <= 2:
                    north_land = y > 0 and self.land[i - self.w] == 1
                    west_land = x > 0 and self.land[i - 1] == 1
                    if (north_land or west_land) and ((x + y) & 1 == 0):
                        self.buf[i] = c_foam_w
                    elif (ihash(x, y, wave_seed) & 7) == 0:
                        self.buf[i] = c_foam_w
                    else:
                        self.buf[i] = c_foam_in
                # Camada 2: espuma dispersa / recife luminoso
                elif dl <= 4:
                    t = 0.65 if reef else 0.35
                    self.buf[i] = bayer_pick(x, y, t, c_shal, c_reef if reef else c_foam_in)
                # Camada 3: água rasa costeira turquesa
                elif dl <= (14 if reef else 10):
                    span = 10.0 if reef else 6.0
                    t = 1.0 - (dl - 4.0) / span
                    self.buf[i] = bayer_pick(x, y, t, c_mid, c_reef if reef else c_shal)
                # Camada 4: mar médio -> fundo com transição Bayer 4x4
                elif dl <= (30 if reef else 22):
                    span = 16.0 if reef else 12.0
                    start = 14.0 if reef else 10.0
                    t = 1.0 - (dl - start) / span
                    self.buf[i] = bayer_pick(x, y, t, c_deep, c_mid)
                elif dl <= 48:
                    t = 1.0 - (dl - 22.0) / 26.0
                    self.buf[i] = bayer_pick(x, y, t, c_abyss, c_deep)
                else:
                    # Mar aberto com sutil variação Bayer
                    n = fbm(x * 0.045, y * 0.045, wave_seed + 19, 2)
                    self.buf[i] = bayer_pick(x, y, max(0.0, (n - 0.42) * 1.4), c_abyss, c_deep)

        # Cristas sutis de ondas em pixel art no mar aberto
        for y in range(6, self.h - 6, 9):
            for x in range(8, self.w - 14, 17):
                ox = x + (ihash(x, y, wave_seed + 3) % 7)
                oy = y + (ihash(x, y, wave_seed + 9) % 4)
                if ox + 6 >= self.w or oy >= self.h:
                    continue
                if d_land[oy * self.w + ox] < 24:
                    continue
                if (ihash(ox, oy, wave_seed + 31) % 100) < 34:
                    self.set_px(ox, oy, c_mid)
                    self.set_px(ox + 1, oy, c_shal)
                    self.set_px(ox + 2, oy, c_shal)
                    self.set_px(ox + 3, oy, c_mid)

        return d_land, d_water

    def draw_road(
        self,
        pts: list[tuple[int, int]],
        width: int = 1,
        color: str = "ROAD_MAIN",
        border: str | None = "ROAD_EDGE",
        land_only: bool = True,
    ) -> None:
        """Desenha estradas nítidas em pixel art sem anti-aliasing."""
        c_main = IDX[color]
        c_edge = IDX[border] if border else None
        road_px: set[tuple[int, int]] = set()
        for idx in range(len(pts) - 1):
            x0, y0 = pts[idx]
            x1, y1 = pts[idx + 1]
            steps = max(1, max(abs(x1 - x0), abs(y1 - y0)))
            for s in range(steps + 1):
                cx = round(x0 + (x1 - x0) * s / steps)
                cy = round(y0 + (y1 - y0) * s / steps)
                if width == 1:
                    road_px.add((cx, cy))
                elif width == 2:
                    road_px.add((cx, cy))
                    road_px.add((cx + 1, cy))
                    road_px.add((cx, cy + 1))
                else:
                    for dy in range(-1, 2):
                        for dx in range(-1, 2):
                            if abs(dx) + abs(dy) <= 1 or width >= 4:
                                road_px.add((cx + dx, cy + dy))
        if c_edge is not None:
            for px, py in road_px:
                for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                    nx, ny = px + dx, py + dy
                    if (nx, ny) in road_px or not self.in_bounds(nx, ny):
                        continue
                    if land_only and not self.is_land(nx, ny):
                        continue
                    if self.get_px(nx, ny) == IDX["COAST_OUTLINE"]:
                        continue
                    self.set_px(nx, ny, c_edge)
        for px, py in road_px:
            if not self.in_bounds(px, py):
                continue
            if land_only and not self.is_land(px, py):
                continue
            if self.get_px(px, py) == IDX["COAST_OUTLINE"]:
                continue
            self.set_px(px, py, c_main)

    def draw_sea_route(self, pts: list[tuple[int, int]], period: int = 5) -> None:
        """Desenha rota marítima pontilhada nítida (estilo Pokémon GBA/DS)."""
        c_dot = IDX["SEA_DOT"]
        c_sh = IDX["SEA_DOT_SHADE"]
        step_idx = 0
        for idx in range(len(pts) - 1):
            x0, y0 = pts[idx]
            x1, y1 = pts[idx + 1]
            steps = max(1, max(abs(x1 - x0), abs(y1 - y0)))
            for s in range(steps + 1):
                cx = round(x0 + (x1 - x0) * s / steps)
                cy = round(y0 + (y1 - y0) * s / steps)
                if (step_idx % period) in (0, 1) and self.in_bounds(cx, cy) and not self.is_land(cx, cy):
                    if self.in_bounds(cx, cy + 1) and not self.is_land(cx, cy + 1):
                        self.set_px(cx, cy + 1, c_sh)
                    self.set_px(cx, cy, c_dot)
                step_idx += 1

    def draw_bridge(
        self, pts: list[tuple[int, int]], deck: str = "BRIDGE_WOOD", rail: str = "BRIDGE_RAIL", wide: bool = True
    ) -> None:
        """Desenha ponte elevada sobre água ou rio com corrimão e sombra."""
        c_deck = IDX[deck]
        c_rail = IDX[rail]
        c_sh = IDX["SEA_DOT_SHADE"]
        for idx in range(len(pts) - 1):
            x0, y0 = pts[idx]
            x1, y1 = pts[idx + 1]
            horiz = abs(x1 - x0) >= abs(y1 - y0)
            steps = max(1, max(abs(x1 - x0), abs(y1 - y0)))
            for s in range(steps + 1):
                cx = round(x0 + (x1 - x0) * s / steps)
                cy = round(y0 + (y1 - y0) * s / steps)
                plank = IDX["SAND_MID"] if (s % 4 == 0) else c_deck
                if horiz:
                    self.set_px(cx, cy - 2, c_rail)
                    self.set_px(cx, cy - 1, plank)
                    self.set_px(cx, cy, c_deck)
                    if wide:
                        self.set_px(cx, cy + 1, plank)
                        self.set_px(cx, cy + 2, c_rail)
                        if not self.is_land(cx, cy + 3):
                            self.set_px(cx, cy + 3, c_sh)
                    else:
                        self.set_px(cx, cy + 1, c_rail)
                else:
                    self.set_px(cx - 2, cy, c_rail)
                    self.set_px(cx - 1, cy, plank)
                    self.set_px(cx, cy, c_deck)
                    if wide:
                        self.set_px(cx + 1, cy, plank)
                        self.set_px(cx + 2, cy, c_rail)
                        if not self.is_land(cx + 3, cy):
                            self.set_px(cx + 3, cy, c_sh)
                    else:
                        self.set_px(cx + 1, cy, c_rail)

    def draw_river(self, pts: list[tuple[int, int]], width: int = 2) -> None:
        c_dk = IDX["RIVER_DARK"]
        c_mn = IDX["RIVER_MAIN"]
        c_lt = IDX["RIVER_LITE"]
        river_px: set[tuple[int, int]] = set()
        for idx in range(len(pts) - 1):
            x0, y0 = pts[idx]
            x1, y1 = pts[idx + 1]
            steps = max(1, max(abs(x1 - x0), abs(y1 - y0)))
            for s in range(steps + 1):
                cx = round(x0 + (x1 - x0) * s / steps)
                cy = round(y0 + (y1 - y0) * s / steps)
                for dy in range(-width // 2, width // 2 + 1):
                    for dx in range(-width // 2, width // 2 + 1):
                        if abs(dx) + abs(dy) <= width // 2 + 1:
                            river_px.add((cx + dx, cy + dy))
        for px, py in river_px:
            if not self.is_land(px, py):
                continue
            if self.get_px(px, py) == IDX["COAST_OUTLINE"]:
                continue
            # Borda superior/esquerda mais escura para sensação de leito escavado
            if (px - 1, py) not in river_px or (px, py - 1) not in river_px:
                self.set_px(px, py, c_dk)
            elif ((px + py) & 3) == 0:
                self.set_px(px, py, c_lt)
            else:
                self.set_px(px, py, c_mn)

    def stamp(
        self,
        cx: int,
        cy: int,
        rows: list[str],
        cmap: dict[str, str],
        land_only: bool = False,
        skip_outline: bool = True,
    ) -> None:
        h = len(rows)
        w = len(rows[0]) if h else 0
        ox = cx - w // 2
        oy = cy - h // 2
        outline_idx = IDX["COAST_OUTLINE"]
        for ry, row in enumerate(rows):
            py = oy + ry
            if not (0 <= py < self.h):
                continue
            for rx, ch in enumerate(row):
                if ch == "." or ch not in cmap:
                    continue
                px = ox + rx
                if not (0 <= px < self.w):
                    continue
                if land_only and not self.is_land(px, py):
                    continue
                if skip_outline and self.get_px(px, py) == outline_idx:
                    continue
                self.set_px(px, py, cmap[ch])

    def save(self, path: Path) -> None:
        path.parent.mkdir(parents=True, exist_ok=True)
        rgb = bytearray(self.w * self.h * 3)
        for i, cidx in enumerate(self.buf):
            r, g, b = PAL_RGB[cidx]
            j = i * 3
            rgb[j] = r
            rgb[j + 1] = g
            rgb[j + 2] = b
        img = Image.frombytes("RGB", (self.w, self.h), bytes(rgb))
        img.save(path, format="PNG", optimize=True)


# ---------------------------------------------------------------------------
# Sprites em pixel art (montanhas, árvores, cidades, marcos, rosa dos ventos)
# ---------------------------------------------------------------------------

MTN_CMAP = {
    "o": "MTN_OUTLINE",
    "L": "MTN_LIT",
    "M": "MTN_MID",
    "s": "MTN_SHADE",
    "W": "SNOW_BRIGHT",
    "I": "SNOW_SHADE",
}

MTN_SM = [
    "...o...",
    "..oLs..",
    ".oLMss.",
    "oLLMMss",
    ".ooooo.",
]

MTN_MD = [
    ".....o.....",
    "....oLs....",
    "...oLLss...",
    "..oLLMMss..",
    ".oLLLMMsss.",
    "oLLLLMMMsss",
    ".ooooooooo.",
]

MTN_MD_SNOW = [
    ".....o.....",
    "....oWI....",
    "...oWWII...",
    "..oLLMMss..",
    ".oLLLMMsss.",
    "oLLLLMMMsss",
    ".ooooooooo.",
]

MTN_LG_SNOW = [
    ".......o.......",
    "......oWI......",
    ".....oWWII.....",
    "....oWWWIII....",
    "...oLLWMMIss...",
    "..oLLLMMMssss..",
    ".oLLLLMMMMssss.",
    "oLLLLLMMMMMssss",
    ".ooooooooooooo.",
]

MTN_LG = [
    ".......o.......",
    "......oLs......",
    ".....oLLss.....",
    "....oLLMMss....",
    "...oLLLMMsss...",
    "..oLLLLMMMsss..",
    ".oLLLLMMMMssss.",
    "oLLLLLMMMMMssss",
    ".ooooooooooooo.",
]

VOLCANO_CMAP = {
    "o": "VOLC_DARK",
    "r": "VOLC_ROCK",
    "m": "MTN_MID",
    "s": "MTN_SHADE",
    "f": "LAVA_GLOW",
    "y": "LAVA_CORE",
}

VOLCANO_SM = [
    "...ooyoo...",
    "..orfffro..",
    ".orrfffrro.",
    "oorrrrrrroo",
    ".ooooooooo.",
]

VOLCANO_LG = [
    ".....oooyyooo.....",
    "....oorffffroo....",
    "...oorrffffrroo...",
    "..ooorrrffrrrooo..",
    ".oorrrrrrrrrrssso.",
    "oorrrrrrrrrsssssso",
    ".oooooooooooooooo.",
]

TREE_CMAP = {
    "k": "FOREST_DARK",
    "d": "FOREST_MID",
    "g": "GRASS_MID",
    "l": "FOREST_LITE",
    "b": "GRASS_BRIGHT",
}

TREE_TINY = [
    ".bl.",
    "lggd",
    "gddk",
    ".kk.",
]

TREE_SM = [
    ".lll.",
    "llggd",
    "lggdd",
    "gdddk",
    ".kkk.",
]

TREE_MD = [
    "..lll..",
    ".lbggl.",
    "llgggdd",
    "lggggdk",
    "gddddkk",
    ".kkkkk.",
]

# Cidades e marcos para o Mapa-Múndi (sem texto!)
WM_TOWN_RED = [
    ".kkk.",
    "krrrk",
    "kpppk",
    ".kkk.",
]

WM_TOWN_BLUE = [
    ".kkk.",
    "kbbbk",
    "kpppk",
    ".kkk.",
]

WM_HUB = [
    "..kkkk..",
    ".krrlrk.",
    "kppppppk",
    "kpbbpbbk",
    ".kkkkkk.",
]

COMPASS_WORLD = [
    ".............kkk.............",
    "............kWWWk............",
    "............kWkWk............",
    "............kWWWk............",
    ".............kkk.............",
    ".............kYk.............",
    "............kYGYk............",
    "...........kYYGYYk...........",
    "......kk...kYGGGYk...kk......",
    ".....kGGk.kYYGGGYYk.kGGk.....",
    "......kGGkkYGGGGGYkkGGk......",
    "...kk..kGGYYGGGGGYGGk..kk....",
    "..kYYk.kGGGGGGYGGGGGGk.kYYk..",
    "kkYYYYkkGGGGYWWWYGGGGkkYYYYkk",
    "kYYYYGGGYGGGWYYYWGGGGGGDDDDDk",
    "kkDDDDkkGGGGYWWWYGGGGkkDDDDkk",
    "..kDDk.kGGGGGGDGGGGGGk.kDDk..",
    "...kk..kGGDDGGGGGDGGk..kk....",
    "......kGGkkDGGGGGDkkGGk......",
    ".....kGGk.kDDGGGDDk.kGGk.....",
    "......kk...kDGGGDk...kk......",
    "...........kDDGDDk...........",
    "............kDGDk............",
    ".............kDk.............",
    ".............kkk.............",
]

COMPASS_KANTO = [
    ".......kkk.......",
    ".......kYk.......",
    "......kYYDk......",
    "...k..kYGDk..k...",
    "..kGk.kYGDk.kGk..",
    "...kkkGGDGGkkk...",
    ".kkYYGGWYWGGDDkk.",
    "kYYYYGWYYYWDDDDDk",
    ".kkDDGGWYWGGDDkk.",
    "...kkkGGDGGkkk...",
    "..kGk.kDGDk.kGk..",
    "...k..kDGDk..k...",
    "......kDDDk......",
    ".......kDk.......",
    ".......kkk.......",
]

COMPASS_CMAP = {
    "k": "TOWN_INK",
    "W": "FOAM_WHITE",
    "Y": "GOLD_LIGHT",
    "G": "GOLD_MID",
    "D": "GOLD_DARK",
}

CLOUD_PUFF = [
    "....kkkk....",
    "..kkWWWWkk..",
    ".kWWWWWWWWk.",
    "kWWSSSSSSWWk",
    ".kkkkkkkkkk.",
]

CLOUD_CMAP = {
    "k": "COAST_OUTLINE",
    "W": "CLOUD_WHITE",
    "S": "CLOUD_SHADE",
}

# ---------------------------------------------------------------------------
# GERADOR 1: MAPA-MÚNDI (616x256 arte -> 1232x512 em 2x)
# ---------------------------------------------------------------------------


def build_world_map() -> PixelCanvas:
    W, H = 616, 256
    c = PixelCanvas(W, H)

    # 1. Massas de terra fiéis à geografia da referência ---------------------

    # GALAR (Noroeste vertical, centro em 78, 59) + Crown Tundra + Isle of Armor
    c.add_poly([
        (46, 22), (62, 14), (80, 20), (88, 34), (82, 50), (84, 68),
        (76, 86), (88, 98), (82, 114), (66, 118), (48, 114), (38, 102),
        (44, 86), (48, 66), (40, 44),
    ])
    c.protect_land_ellipse(78, 59, 6, 6)
    c.protect_land_ellipse(62, 102, 12, 8)
    # Estreito separando Isle of Armor
    c.protect_water_capsule(86, 44, 88, 76, 3.0)
    # Isle of Armor
    c.add_poly([(94, 46), (106, 48), (112, 60), (104, 72), (92, 66), (92, 52)])
    c.protect_land_ellipse(100, 59, 5, 6)
    c.add_reef_zone(98, 59, 22, 18)

    # PALDEA (Oeste extremo, centro em 72, 149 - integrada naturalmente ao oceano)
    c.add_poly([
        (36, 134), (56, 122), (82, 124), (104, 132), (112, 150),
        (106, 174), (86, 186), (56, 184), (34, 172), (28, 152),
    ])
    c.protect_land_ellipse(72, 149, 14, 12)
    # Canal oeste separando Paldea de Galar acima e do continente a leste
    c.protect_water_capsule(26, 120, 116, 120, 3.2)
    c.protect_water_capsule(115, 130, 117, 178, 3.0)

    # RANSEI (Ilha norte estilo Arceus, centro ~222, 33)
    c.add_poly([
        (174, 24), (192, 16), (212, 26), (226, 16), (242, 24), (256, 14),
        (274, 22), (266, 36), (274, 48), (256, 56), (240, 48), (224, 56),
        (206, 48), (186, 52), (170, 42),
    ])
    c.sub_ellipse(202, 18, 8, 6)
    c.sub_ellipse(250, 56, 8, 5)
    c.protect_land_ellipse(224, 34, 12, 8)

    # CONTINENTE CENTRAL (Kalos + White City + Unova + Carmonte + Orre + Holon + Pasio/Tokyo/Ferrum + Hoenn + Johto + Kanto)
    # Kalos (silhueta estrelada, centro 165, 89)
    c.add_poly([
        (124, 84), (144, 76), (156, 62), (174, 68), (196, 64), (212, 74),
        (202, 90), (212, 108), (194, 118), (174, 114), (152, 120), (130, 112),
        (134, 96),
    ])
    c.protect_land_ellipse(165, 89, 12, 10)
    # White City / ponte continental oeste -> Unova
    c.add_poly([
        (120, 118), (150, 116), (188, 116), (212, 122), (226, 148),
        (222, 174), (194, 186), (168, 176), (144, 186), (124, 172), (118, 144),
    ])
    c.protect_land_ellipse(172, 158, 10, 7)
    # Baía central de Unova (Skyarrow Bay)
    c.protect_water_capsule(174, 170, 176, 196, 5.5)

    # Carmonte Island / ligação central -> Orre
    c.add_poly([
        (210, 128), (246, 118), (282, 114), (308, 126), (316, 152),
        (304, 168), (254, 168), (220, 160),
    ])
    # Golfo ao norte de Carmonte
    c.sub_ellipse(230, 114, 14, 14)

    # Holon (península norte-central)
    c.add_poly([(308, 122), (324, 108), (342, 116), (344, 134), (328, 144), (312, 136)])
    c.sub_capsule(305, 118, 312, 132, 3.0)

    # Planície central (Pasio / Tokyo / Ferrum / Milote)
    c.add_poly([
        (302, 138), (338, 136), (368, 132), (402, 120), (432, 124),
        (456, 136), (484, 144), (488, 158), (464, 168), (420, 172),
        (360, 172), (304, 168),
    ])

    # HOENN (península sul-central, centro 272, 184)
    c.add_poly([
        (234, 166), (264, 164), (294, 168), (302, 182), (294, 198),
        (274, 202), (252, 202), (236, 192), (232, 178),
    ])
    c.protect_land_ellipse(272, 184, 10, 7)
    # Baía entre Hoenn e Johto
    c.protect_water_capsule(314, 180, 326, 208, 5.0)
    # Ilhas orientais de Hoenn (Mossdeep / Sootopolis / Pacifidlog)
    c.add_ellipse(308, 176, 5, 4)
    c.add_ellipse(314, 188, 5, 4)
    c.add_ellipse(300, 198, 4, 3)
    c.add_reef_zone(306, 186, 22, 18)

    # JOHTO (centro 360, 189) & KANTO (centro 445, 186)
    c.add_poly([
        (332, 168), (398, 166), (456, 162), (474, 164), (488, 176),
        (486, 198), (468, 206), (456, 194), (442, 194), (434, 206),
        (414, 200), (398, 198), (376, 204), (350, 204), (334, 192),
    ])
    # Cabo de Cerulean + Baía de Vermilion + Baía de Olivine
    c.add_ellipse(464, 164, 7, 5)
    c.protect_water_capsule(448, 195, 450, 210, 4.5)
    c.protect_water_capsule(344, 198, 344, 212, 3.8)
    c.protect_land_ellipse(360, 189, 10, 7)
    c.protect_land_ellipse(445, 186, 10, 7)
    # Cinnabar, Whirl Islands e Pokémon Island
    c.add_ellipse(414, 206, 5, 4)
    c.add_ellipse(330, 198, 4, 4)
    c.add_ellipse(502, 194, 7, 4)

    # ALOLA (Arquipélago tropical ao sul, centro 235, 226)
    c.add_ellipse(210, 220, 9, 6)    # Melemele
    c.add_ellipse(234, 224, 10, 7)   # Akala
    c.add_ellipse(268, 232, 13, 9)   # Ula'ula
    c.add_ellipse(210, 238, 10, 6)   # Poni
    c.add_ellipse(244, 238, 4, 3)    # Aether
    c.protect_land_ellipse(235, 226, 6, 5)
    c.add_reef_zone(238, 229, 52, 24)

    # DECALORE ISLANDS (corrente de ilhas abaixo de Unova)
    for ix, iy, rx, ry in [
        (140, 204, 7, 4), (158, 212, 6, 4), (176, 210, 7, 5),
        (194, 218, 6, 4), (168, 224, 6, 4), (146, 222, 5, 3),
    ]:
        c.add_ellipse(ix, iy, rx, ry)
    c.add_reef_zone(168, 214, 38, 18)

    # GUYANA & FARAWAY ISLAND (pequenas ilhotas sudoeste)
    c.add_ellipse(48, 204, 5, 3)
    c.add_ellipse(74, 208, 6, 4)

    # ORANGE ISLANDS (sul de Johto)
    for ix, iy, rx, ry in [
        (340, 222, 5, 3), (358, 220, 6, 3), (368, 232, 5, 4),
        (358, 244, 6, 3), (340, 242, 5, 3), (334, 232, 4, 3),
    ]:
        c.add_ellipse(ix, iy, rx, ry)
    c.add_reef_zone(352, 232, 28, 20)

    # SEVII ISLANDS (sul de Kanto)
    for ix, iy, rx, ry in [
        (434, 222, 5, 4), (450, 220, 4, 3), (442, 232, 5, 3),
        (456, 236, 4, 3), (434, 242, 5, 4), (448, 246, 5, 3),
    ]:
        c.add_ellipse(ix, iy, rx, ry)
    c.add_reef_zone(444, 233, 24, 20)

    # CONTINENTE ÁRTICO NORDESTE (Fiore / Ryme City / Almia)
    c.add_poly([
        (338, 24), (356, 16), (380, 22), (402, 14), (434, 18), (470, 12),
        (512, 16), (546, 22), (566, 36), (558, 52), (534, 58), (508, 52),
        (488, 62), (464, 54), (448, 72), (424, 68), (406, 54), (398, 68),
        (382, 62), (382, 44), (356, 38),
    ])
    # Cabo de Almia sudeste
    c.add_ellipse(556, 66, 9, 7)
    # Lago interior em Fiore
    c.sub_ellipse(442, 46, 6, 5)

    # OBLIVIA (arquipélago ao sul de Ryme City)
    for ix, iy, rx, ry in [(374, 96, 6, 4), (392, 92, 6, 4), (404, 102, 6, 4), (386, 106, 5, 3)]:
        c.add_ellipse(ix, iy, rx, ry)
    c.add_reef_zone(390, 98, 24, 16)

    # SINNOH (ilha montanhosa nordeste, centro 482, 99)
    c.add_poly([
        (458, 70), (484, 70), (498, 86), (496, 114), (504, 126),
        (484, 132), (460, 128), (452, 112), (462, 92), (452, 78),
    ])
    c.protect_land_ellipse(482, 99, 10, 9)
    # Battle Zone / Stark Mountain (ilha nordeste de Sinnoh)
    c.add_poly([(506, 84), (528, 82), (534, 98), (522, 108), (506, 100)])
    # Iron Island (oeste de Sinnoh)
    c.add_ellipse(444, 96, 4, 3)

    # TCG ISLANDS & LENTAL
    c.add_ellipse(560, 94, 7, 5)
    c.add_ellipse(570, 108, 6, 4)
    c.add_reef_zone(564, 100, 18, 16)
    c.add_ellipse(534, 134, 6, 3)
    c.add_ellipse(548, 132, 4, 3)

    # Contornos orgânicos ---------------------------------------------------
    c.roughen_coast(seed=404, scale=0.16)

    # 2. Oceano em camadas + contornos 1px + espuma costeira ---------------
    _, d_water = c.paint_ocean_and_coast(wave_seed=77)

    # 3. Biomas, relevo e dither Bayer 4x4 nas terras -----------------------
    c_gr_br = IDX["GRASS_BRIGHT"]
    c_gr_md = IDX["GRASS_MID"]
    c_gr_sh = IDX["GRASS_SHADE"]
    c_oliv = IDX["HIGHLAND_OLIVE"]
    c_gold = IDX["HIGHLAND_GOLD"]
    c_snd_lt = IDX["SAND_LIGHT"]
    c_snd_md = IDX["SAND_MID"]
    c_snd_dk = IDX["SAND_DARK"]
    c_ochre = IDX["OCHRE_WARM"]
    c_snow_b = IDX["SNOW_BRIGHT"]
    c_snow_s = IDX["SNOW_SHADE"]
    c_out = IDX["COAST_OUTLINE"]

    for y in range(H):
        row = y * W
        for x in range(W):
            i = row + x
            if c.land[i] == 0 or c.buf[i] == c_out:
                continue
            dw = d_water[i]
            n1 = fbm(x * 0.08, y * 0.08, 101, 3)
            n2 = fbm(x * 0.14, y * 0.14, 202, 2)

            # A) Continente Ártico (Fiore/Almia) -> neve no norte, taiga verde-oliva ao sul
            if x >= 332 and y <= 76:
                snow_t = (52 - y) / 22.0 + (n1 - 0.5) * 0.9
                if x > 496 and y > 40:
                    snow_t -= 0.55  # Almia sul é mais verde
                if snow_t > 0.75:
                    c.buf[i] = bayer_pick(x, y, (snow_t - 0.75) * 2.2, c_snow_s, c_snow_b)
                elif snow_t > 0.25:
                    c.buf[i] = bayer_pick(x, y, (snow_t - 0.25) * 2.0, c_gr_md, c_snow_s)
                else:
                    c.buf[i] = bayer_pick(x, y, n2, c_gr_md, c_gr_br)
                if x > 546 and y > 58:
                    c.buf[i] = bayer_pick(x, y, n1, c_snd_md, c_gold)
                continue

            # B) Galar (Crown Tundra nevada no sul, praias nas bordas, grama viva no norte)
            if x <= 116 and y <= 119:
                if y >= 92 + (n1 - 0.5) * 10:
                    t = (y - 92) / 14.0 + (n2 - 0.5) * 0.6
                    c.buf[i] = bayer_pick(x, y, t, c_snow_s, c_snow_b)
                elif dw <= 2:
                    c.buf[i] = c_snd_lt
                elif 52 <= x <= 72 and 56 <= y <= 74:
                    c.buf[i] = bayer_pick(x, y, n1, c_oliv, c_gold)
                else:
                    c.buf[i] = bayer_pick(x, y, n1 * 1.15, c_gr_md, c_gr_br)
                continue

            # C) Paldea (platô dourado/ocre ensolarado, neve em Glaseado NE, Grande Cratera central!)
            if x <= 116 and y >= 121 and y <= 190:
                dx = x - 72
                dy = y - 151
                r2 = dx * dx + dy * dy
                if r2 <= 20:
                    c.buf[i] = IDX["OCEAN_REEF"] if r2 <= 8 else IDX["OCEAN_MID"]
                elif r2 <= 49:
                    c.buf[i] = IDX["MTN_SHADE"] if dx + dy > 0 else IDX["MTN_LIT"]
                elif x >= 80 and y <= 138 and n1 > 0.35:
                    c.buf[i] = bayer_pick(x, y, n2 + 0.3, c_snow_s, c_snow_b)
                elif dw <= 3:
                    c.buf[i] = bayer_pick(x, y, n2, c_gr_md, c_oliv)
                else:
                    c.buf[i] = bayer_pick(x, y, n1, c_ochre, c_snd_md)
                continue

            # D) Sinnoh (neve ao norte + espinha central Mt. Coronet)
            if x >= 440 and y >= 68 and y <= 135:
                if y <= 84 + (n1 - 0.5) * 8:
                    c.buf[i] = bayer_pick(x, y, (86 - y) / 12.0 + n2 * 0.4, c_snow_s, c_snow_b)
                elif dw <= 2:
                    c.buf[i] = c_snd_lt
                elif x >= 505 and y <= 108:
                    c.buf[i] = bayer_pick(x, y, n1, c_gr_sh, c_oliv)
                else:
                    c.buf[i] = bayer_pick(x, y, n1, c_gr_md, c_gr_br)
                continue

            # E) Deserto de Orre + transição Bayer para planícies ao redor
            d_orre = math.hypot((x - 266) / 36.0, (y - 144) / 22.0)
            if d_orre < 1.35:
                t = max(0.0, 1.0 - d_orre / 1.35) + (n1 - 0.5) * 0.35
                if t > 0.62:
                    c.buf[i] = bayer_pick(x, y, n2 * 1.1, c_snd_md, c_snd_lt)
                elif t > 0.32:
                    c.buf[i] = bayer_pick(x, y, (t - 0.32) * 3.0, c_gold, c_snd_md)
                else:
                    c.buf[i] = bayer_pick(x, y, t * 3.0, c_gr_md, c_oliv)
                continue

            # F) Kalos canto nevado NE
            if 182 <= x <= 212 and 64 <= y <= 84 and n1 > 0.36:
                c.buf[i] = bayer_pick(x, y, n2 + 0.25, c_snow_s, c_snow_b)
                continue

            # G) Praias douradas nas ilhas tropicais (Alola, Hoenn, Orange, Sevii, Decalore, Oblivia, Lental)
            is_trop = (y >= 198) or (232 <= x <= 324 and y >= 164) or (366 <= x <= 412 and 86 <= y <= 112)
            if is_trop and dw <= 2:
                c.buf[i] = bayer_pick(x, y, n2, c_snd_md, c_snd_lt)
                continue
            if dw <= 2 and ((x + y) & 1 == 0):
                c.buf[i] = c_snd_lt
                continue

            # H) Gradiente geral de planícies verdes e colinas verde-oliva
            biome = fbm(x * 0.055, y * 0.055, 505, 3)
            if biome > 0.63:
                c.buf[i] = bayer_pick(x, y, (biome - 0.63) * 2.8, c_oliv, c_gold)
            elif biome > 0.45:
                c.buf[i] = bayer_pick(x, y, (biome - 0.45) * 5.0, c_gr_md, c_oliv)
            elif biome > 0.25:
                c.buf[i] = bayer_pick(x, y, (biome - 0.25) * 5.0, c_gr_sh, c_gr_md)
            else:
                c.buf[i] = bayer_pick(x, y, n2, c_gr_md, c_gr_br)

    # Pequenos lagos interiores cartográficos (Casseroya, Unova, Lake of Rage, Paldea já tem cratera)
    for lx, ly, rx, ry in [(52, 138, 4, 3), (364, 174, 4, 2), (242, 46, 4, 3), (324, 126, 3, 2)]:
        for dy in range(-ry, ry + 1):
            for dx in range(-rx, rx + 1):
                if dx * dx / (rx * rx) + dy * dy / (ry * ry) <= 1.0 and c.is_land(lx + dx, ly + dy):
                    c.set_px(lx + dx, ly + dy, "RIVER_MAIN" if dx + dy <= 0 else "RIVER_DARK")

    # 4. Árvores em pixel art (florestas ordenadas de norte a sul) ----------
    forest_zones = [
        # Galar norte
        (54, 34, 70, 52, 0.45),
        # Kalos oeste e sul
        (134, 82, 158, 108, 0.42),
        # Unova / Carmonte
        (132, 140, 160, 174, 0.40),
        (190, 134, 218, 156, 0.38),
        # Holon & Planícies
        (314, 118, 338, 138, 0.45),
        (378, 132, 424, 158, 0.36),
        (442, 144, 474, 162, 0.38),
        # Johto & Kanto
        (342, 170, 382, 196, 0.35),
        (414, 168, 476, 186, 0.32),
        # Hoenn
        (246, 176, 290, 196, 0.32),
        # Ransei
        (184, 26, 256, 46, 0.35),
        # Almia sul / Fiore
        (498, 46, 550, 62, 0.42),
        # Sinnoh florestas do sul
        (460, 106, 496, 126, 0.36),
    ]
    trees: list[tuple[int, int, int]] = []
    for x0, y0, x1, y1, dens in forest_zones:
        for y in range(y0, y1, 5):
            for x in range(x0, x1, 5):
                px = x + (ihash(x, y, 811) % 4)
                py = y + (ihash(x, y, 823) % 4)
                if not c.is_land(px, py):
                    continue
                if d_water[py * W + px] < 4:
                    continue
                if (ihash(px, py, 839) & 255) < int(dens * 255):
                    trees.append((py, px, ihash(px, py, 853) & 1))
    for py, px, kind in sorted(trees):
        c.stamp(px, py, TREE_SM if kind else TREE_TINY, TREE_CMAP, land_only=True)

    # 5. Cordilheiras e vulcões em pixel art -------------------------------
    mountains: list[tuple[int, int, list[str], dict[str, str]]] = [
        # Continente ártico (Fiore/Almia)
        (410, 26, MTN_MD_SNOW, MTN_CMAP),
        (434, 24, MTN_LG_SNOW, MTN_CMAP),
        (462, 20, MTN_LG_SNOW, MTN_CMAP),
        (488, 24, MTN_LG_SNOW, MTN_CMAP),
        (514, 28, MTN_MD_SNOW, MTN_CMAP),
        (536, 32, MTN_MD_SNOW, MTN_CMAP),
        (388, 30, MTN_MD_SNOW, MTN_CMAP),
        (360, 26, MTN_SM, MTN_CMAP),
        # Crown Tundra (Galar sul)
        (52, 102, MTN_MD_SNOW, MTN_CMAP),
        (68, 104, MTN_MD_SNOW, MTN_CMAP),
        (58, 92, MTN_SM, MTN_CMAP),
        # Kalos pico nevado NE
        (192, 72, MTN_MD_SNOW, MTN_CMAP),
        (202, 78, MTN_SM, MTN_CMAP),
        # Paldea Glaseado
        (88, 130, MTN_MD_SNOW, MTN_CMAP),
        # White City / Serra oeste
        (128, 128, MTN_SM, MTN_CMAP),
        # Ransei
        (224, 30, MTN_MD, MTN_CMAP),
        # Orre mesas
        (272, 132, MTN_MD, MTN_CMAP),
        (256, 136, MTN_SM, MTN_CMAP),
        # Hoenn Mt. Chimney
        (252, 174, VOLCANO_SM, VOLCANO_CMAP),
        # Alola vulcão e pico Ula'ula
        (234, 222, VOLCANO_SM, VOLCANO_CMAP),
        (270, 230, MTN_MD_SNOW, MTN_CMAP),
        # Mt. Silver (entre Johto e Kanto) & Norte Kanto
        (398, 180, MTN_MD, MTN_CMAP),
        (396, 170, MTN_SM, MTN_CMAP),
        (430, 166, MTN_MD, MTN_CMAP),
        (450, 166, MTN_SM, MTN_CMAP),
        # Cinnabar vulcão
        (414, 205, VOLCANO_SM, VOLCANO_CMAP),
        # Sinnoh espinha Mt. Coronet + Stark Mountain
        (476, 78, MTN_MD_SNOW, MTN_CMAP),
        (478, 92, MTN_LG_SNOW, MTN_CMAP),
        (478, 106, MTN_MD_SNOW, MTN_CMAP),
        (478, 118, MTN_MD, MTN_CMAP),
        (520, 92, VOLCANO_SM, VOLCANO_CMAP),
    ]
    for mx, my, spr, cmap in sorted(mountains, key=lambda m: (m[1], m[0])):
        c.stamp(mx, my, spr, cmap, land_only=True)

    # 6. Estradas douradas continentais & rotas marítimas ------------------
    land_roads = [
        # Galar -> Crown Tundra
        [(62, 24), (62, 58), (78, 59), (62, 78), (62, 104)],
        [(62, 58), (82, 58)],
        # Paldea circuito
        [(52, 134), (72, 132), (94, 142), (94, 168), (68, 174), (44, 164), (46, 142)],
        # Kalos estrela
        [(136, 86), (165, 89), (192, 76)],
        [(162, 70), (165, 89), (190, 108)],
        [(142, 108), (165, 89)],
        # Kalos -> Unova -> Orre -> Pasio -> Johto -> Kanto
        [(142, 108), (140, 136), (138, 166), (156, 172), (172, 158), (206, 162)],
        [(165, 89), (200, 110), (202, 142), (242, 142), (266, 148), (304, 152)],
        [(266, 148), (266, 178), (272, 184), (294, 184)],
        [(304, 152), (350, 152), (402, 148), (448, 148), (470, 156)],
        [(350, 152), (356, 174), (360, 189), (384, 188), (420, 188), (445, 186), (472, 184)],
        [(445, 186), (462, 168)],
        # Ransei
        [(184, 34), (222, 34), (260, 32)],
        [(222, 22), (222, 48)],
        # Ártico
        [(352, 26), (398, 28), (438, 30), (484, 34), (528, 42), (552, 62)],
        [(396, 56), (438, 52), (456, 44)],
        # Sinnoh
        [(472, 78), (482, 99), (474, 122)],
        [(464, 104), (492, 104)],
    ]
    for rpts in land_roads:
        c.draw_road(rpts, width=1, color="ROAD_MAIN", border="ROAD_EDGE", land_only=True)

    sea_routes = [
        # Galar <-> Kalos & Paldea <-> Unova
        [(72, 112), (110, 106), (136, 90)],
        [(78, 59), (100, 59)],
        [(98, 150), (138, 150)],
        # Ransei <-> Kalos / Ártico
        [(214, 48), (194, 68)],
        [(266, 36), (344, 28)],
        # Unova <-> Decalore <-> Alola <-> Hoenn
        [(154, 178), (144, 204), (176, 210), (196, 220), (210, 222), (235, 226), (268, 232)],
        [(235, 226), (256, 200)],
        # Johto <-> Orange Islands
        [(360, 189), (358, 220), (364, 240), (340, 242), (340, 222)],
        # Kanto <-> Sevii Islands & Pokémon Island
        [(445, 186), (414, 206), (434, 222), (446, 242)],
        [(472, 184), (500, 194)],
        # Sinnoh <-> Kanto / Ártico / TCG
        [(474, 122), (468, 156)],
        [(482, 99), (518, 94), (558, 96)],
        [(496, 86), (528, 48)],
        [(392, 96), (394, 64)],
    ]
    for spts in sea_routes:
        c.draw_sea_route(spts, period=5)

    # 7. Pequenas cidades em pixel art nos centros regionais e rotas ------
    towns = [
        (78, 59, True), (62, 34, False), (62, 102, False), (100, 59, False),
        (72, 162, True), (50, 144, False), (96, 152, False), (78, 134, False),
        (165, 89, True), (138, 86, False), (190, 106, False),
        (172, 158, True), (142, 168, False), (206, 152, False),
        (234, 224, False), (210, 220, False), (268, 234, False), (210, 238, False),
        (272, 184, True), (244, 182, False), (308, 178, False),
        (360, 189, True), (344, 176, False), (382, 186, False),
        (445, 186, True), (420, 184, False), (464, 166, False), (464, 188, False),
        (486, 104, True), (468, 120, False), (492, 114, False),
        (222, 34, True), (262, 148, True), (394, 58, False), (440, 54, False), (526, 46, False),
    ]
    town_cmap = {
        "k": "TOWN_INK",
        "r": "TOWN_RED",
        "l": "TOWN_ROOF_LT",
        "b": "TOWN_BLUE",
        "p": "ROAD_PAVED",
    }
    for tx, ty, is_hub in towns:
        spr = WM_HUB if is_hub else (WM_TOWN_RED if (tx + ty) % 2 == 0 else WM_TOWN_BLUE)
        c.stamp(tx, ty, spr, town_cmap, land_only=True)

    # 8. Pequenos detalhes atmosféricos (nuvens discretas no mar aberto & Rosa dos Ventos)
    for cx, cy in [(22, 24), (298, 22), (32, 232)]:
        c.stamp(cx, cy, CLOUD_PUFF, CLOUD_CMAP, land_only=False, skip_outline=False)

    # Rosa dos Ventos pixel art no canto inferior direito (arte: 575, 221 -> 2x: 1150, 442)
    c.stamp(575, 221, COMPASS_WORLD, COMPASS_CMAP, land_only=False, skip_outline=False)
    # Pequena letra "N" pixel art 3x5 no topo da Rosa dos Ventos
    n_glyph = [
        "k...k",
        "kk..k",
        "k.k.k",
        "k..kk",
        "k...k",
    ]
    # Borda escura atrás do N + preenchimento ouro claro
    for dy in range(5):
        for dx in range(5):
            if n_glyph[dy][dx] == "k":
                for bx, by in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                    c.set_px(573 + dx + bx, 200 + dy + by, "TOWN_INK")
    for dy in range(5):
        for dx in range(5):
            if n_glyph[dy][dx] == "k":
                c.set_px(573 + dx, 200 + dy, "GOLD_LIGHT")

    return c


# ---------------------------------------------------------------------------
# GERADOR 2: MAPA DE KANTO (400x280 arte -> 800x560 em 2x)
# ---------------------------------------------------------------------------

# Coordenadas exatas (em arte 1x = metade de data/regions.json 800x560):
KANTO_SITES = {
    "viridian_forest": (78, 116),
    "pewter_gym": (78, 61),
    "mt_moon": (162, 54),
    "cerulean_cave": (222, 34),
    "cerulean_gym": (276, 69),
    "saffron_gym": (276, 125),
    "celadon_gym": (186, 122),
    "rocket_hideout": (158, 163),
    "pokemon_tower": (355, 125),
    "vermilion_gym": (276, 187),
    "fuchsia_gym": (218, 234),
    "cinnabar_gym": (78, 248),
    "viridian_gym": (78, 170),
}
PALLET_TOWN = (78, 208)


def build_kanto_map() -> PixelCanvas:
    W, H = 400, 280
    c = PixelCanvas(W, H)

    # 1. Silhueta geográfica fiel de Kanto (FireRed / LeafGreen) -------------

    # Planalto oeste + Cordilheira Norte + Planalto Central + Costa Leste
    c.add_poly([
        (16, 36), (48, 30), (88, 34), (156, 30), (206, 30), (242, 24),
        (260, 44), (296, 32), (308, 18), (330, 18), (336, 40), (374, 48),
        (382, 86), (378, 140), (350, 152), (344, 194), (318, 198),
        (290, 196), (258, 198), (246, 182), (244, 152), (204, 152),
        (182, 172), (144, 172), (112, 158), (94, 186), (92, 218),
        (60, 222), (46, 198), (44, 162), (22, 156), (14, 112),
    ])
    # Cabo Cerúleo (Bill's Cottage no topo nordeste)
    c.add_capsule(288, 34, 318, 22, 10)
    # Baía a noroeste de Cerulean (entre Mt. Moon e Cerulean Cape)
    c.protect_water_ellipse(276, 18, 18, 12)

    # Península de Fuchsia / Safari Zone + Rota 18 (oeste) + Faixa costeira Rota 13-15
    c.add_poly([
        (178, 228), (194, 218), (218, 204), (242, 208), (248, 226), (294, 222),
        (344, 214), (364, 216), (362, 232), (316, 236), (244, 242),
        (218, 246), (178, 240),
    ])

    # Baía de Vermilion (entre Vermilion/Rota 11 e Rota 13-15, abrindo sob a Silence Bridge)
    c.protect_water_capsule(248, 204, 376, 204, 10.0)
    c.protect_water_ellipse(278, 206, 24, 11)
    # Baía Oeste (sob a Cycling Road, leste de Pallet e oeste de Fuchsia)
    c.protect_water_ellipse(140, 212, 36, 26)
    c.protect_water_capsule(100, 180, 146, 200, 14.0)

    # Ilha Cinnabar (vulcânica, centro 78, 248)
    c.add_ellipse(78, 248, 20, 14)
    c.protect_land_ellipse(78, 248, 16, 11)
    # Estreito Rota 21 entre Pallet e Cinnabar
    c.protect_water_capsule(52, 226, 102, 231, 4.5)

    # Ilhas Seafoam (duas ilhotas no mar sul, Rota 20)
    c.add_ellipse(144, 252, 9, 7)
    c.add_ellipse(158, 250, 8, 6)
    c.protect_land_ellipse(150, 251, 8, 4)

    # Proteger TODOS os 13 pontos de locais + marcos para que nenhum ruído os afunde
    for sx, sy in list(KANTO_SITES.values()) + [PALLET_TOWN, (36, 56), (316, 22), (218, 214)]:
        c.protect_land_ellipse(sx, sy, 12, 9)
    c.protect_land_ellipse(204, 234, 10, 6)
    c.protect_land_ellipse(184, 234, 8, 5)

    c.add_reef_zone(150, 250, 32, 22)
    c.add_reef_zone(78, 248, 30, 22)
    c.add_reef_zone(282, 204, 48, 20)
    c.add_reef_zone(356, 184, 26, 44)

    c.roughen_coast(seed=901, scale=0.14)

    # 2. Oceano em camadas, espuma costeira e contorno 1px -----------------
    _, d_water = c.paint_ocean_and_coast(wave_seed=303)

    # 3. Terreno & biomas de Kanto -----------------------------------------
    c_gr_br = IDX["GRASS_BRIGHT"]
    c_gr_md = IDX["GRASS_MID"]
    c_gr_sh = IDX["GRASS_SHADE"]
    c_oliv = IDX["HIGHLAND_OLIVE"]
    c_gold = IDX["HIGHLAND_GOLD"]
    c_snd_lt = IDX["SAND_LIGHT"]
    c_snd_md = IDX["SAND_MID"]
    c_rock_sh = IDX["MTN_SHADE"]
    c_rock_md = IDX["MTN_MID"]
    c_snow_s = IDX["SNOW_SHADE"]
    c_out = IDX["COAST_OUTLINE"]

    for y in range(H):
        row = y * W
        for x in range(W):
            i = row + x
            if c.land[i] == 0 or c.buf[i] == c_out:
                continue
            dw = d_water[i]
            n1 = fbm(x * 0.075, y * 0.075, 117, 3)
            n2 = fbm(x * 0.16, y * 0.16, 229, 2)

            # Seafoam Islands: pedra azulada / gelo
            if 132 <= x <= 170 and 240 <= y <= 264:
                c.buf[i] = bayer_pick(x, y, n1 + 0.15, c_rock_md, c_snow_s)
                continue

            # Cinnabar: areia vulcânica & rocha escura na borda
            if 58 <= x <= 98 and 234 <= y <= 264:
                d_cin = math.hypot(x - 78, y - 248)
                if d_cin > 10:
                    c.buf[i] = bayer_pick(x, y, n2, c_snd_md, c_snd_lt)
                else:
                    c.buf[i] = bayer_pick(x, y, n1, IDX["VOLC_ROCK"], c_rock_sh)
                continue

            # Planalto Índigo / Victory Road (transição orgânica Bayer/ruído)
            dx_ind = max(0.0, (x - 36.0) / 22.0)
            dy_ind = max(0.0, (y - 134.0) / 26.0)
            ind_t = max(0.0, 1.0 - math.hypot(dx_ind, dy_ind)) + (n1 - 0.5) * 0.62
            if ind_t > 0.28:
                if dw <= 5 and y <= 160:
                    c.buf[i] = bayer_pick(x, y, (6.0 - dw) * 0.45 + n2 * 0.3, c_snd_md, c_snd_lt)
                elif ind_t > 0.64:
                    c.buf[i] = bayer_pick(x, y, (ind_t - 0.64) * 2.5, c_rock_sh, c_rock_md)
                else:
                    c.buf[i] = bayer_pick(x, y, (ind_t - 0.28) * 2.7, c_oliv, c_rock_sh)
                continue

            # Faixas sutis de areia costeira (Baía de Vermilion, costa de Fuchsia, Pallet, Leste e Cabo Cerúleo)
            in_vermilion_bay = 238 <= x <= 362 and 184 <= y <= 230
            in_fuchsia_coast = 174 <= x <= 264 and y >= 220
            in_pallet_shore = 44 <= x <= 102 and y >= 192
            in_east_coast = x >= 348 and y >= 106
            in_cape_beach = x >= 254 and y <= 46
            if dw <= 7 and (in_vermilion_bay or in_fuchsia_coast or in_pallet_shore or in_east_coast or in_cape_beach):
                beach_t = (7.5 - dw) / 3.5 + (n2 - 0.5) * 0.55
                if beach_t > 0.65:
                    c.buf[i] = bayer_pick(x, y, (beach_t - 0.65) * 2.8, c_snd_md, c_snd_lt)
                    continue
                if beach_t > 0.25:
                    c.buf[i] = bayer_pick(x, y, (beach_t - 0.25) * 2.5, c_gr_br, c_snd_md)
                    continue

            # Cordilheira norte (Pewter -> Mt. Moon) com transição orgânica Bayer/ruído
            tx_n = max(92.0, min(234.0, float(x)))
            ty_n = 36.0 + (tx_n - 92.0) * (-2.0 / 142.0)
            d_north = math.hypot(x - tx_n, y - ty_n)
            north_t = max(0.0, 1.0 - d_north / 28.0) + (n1 - 0.5) * 0.58
            if north_t > 0.28:
                if north_t > 0.66:
                    c.buf[i] = bayer_pick(x, y, (north_t - 0.66) * 2.6, c_rock_sh, c_rock_md)
                else:
                    c.buf[i] = bayer_pick(x, y, (north_t - 0.28) * 2.6, c_oliv, c_rock_sh)
                continue

            # Colinas do Rock Tunnel & Usina Elétrica (nordeste) com transição orgânica
            d_rt = math.hypot((x - 352.0) / 30.0, (y - 68.0) / 26.0)
            rt_t = max(0.0, 1.0 - d_rt) + (n1 - 0.5) * 0.58
            if rt_t > 0.26:
                if rt_t > 0.62:
                    c.buf[i] = bayer_pick(x, y, (rt_t - 0.62) * 2.5, c_rock_sh, c_rock_md)
                else:
                    c.buf[i] = bayer_pick(x, y, (rt_t - 0.26) * 2.7, c_oliv, c_rock_sh)
                continue

            # Planície central e colinas
            if n1 > 0.62:
                c.buf[i] = bayer_pick(x, y, (n1 - 0.62) * 2.5, c_oliv, c_gold)
            elif n1 > 0.32:
                c.buf[i] = bayer_pick(x, y, (n1 - 0.32) * 3.0, c_gr_md, c_gr_br)
            else:
                c.buf[i] = bayer_pick(x, y, n2, c_gr_sh, c_gr_md)

    # 4. Rio de Cerulean (norte -> oeste de Cerulean -> curva sudeste) ----
    river_pts = [(250, 22), (246, 46), (242, 74), (248, 96), (274, 102), (318, 98), (344, 72)]
    c.draw_river(river_pts, width=3)
    # Lago perto de Fuchsia / Safari Zone & lagos pequenos de Viridian
    for lx, ly, rx, ry in [(218, 212, 6, 4), (70, 178, 4, 3), (328, 70, 5, 3)]:
        for dy in range(-ry, ry + 1):
            for dx in range(-rx, rx + 1):
                if dx * dx / (rx * rx) + dy * dy / (ry * ry) <= 1.0 and c.is_land(lx + dx, ly + dy):
                    c.set_px(lx + dx, ly + dy, "RIVER_MAIN" if dx + dy <= 0 else "RIVER_DARK")

    # 5. Rotas terrestres, pontes icônicas e rotas marítimas ----------------
    # Rotas terrestres principais (borda escura + estrada dourada)
    land_routes = [
        # Rota 1 + Rota 2 (Pallet -> Viridian -> Floresta -> Pewter)
        [PALLET_TOWN, KANTO_SITES["viridian_gym"], KANTO_SITES["viridian_forest"], KANTO_SITES["pewter_gym"]],
        # Rota 22 -> Indigo Plateau
        [KANTO_SITES["viridian_gym"], (46, 168), (38, 138), (36, 56)],
        # Rota 3 & 4 (Pewter -> Mt. Moon -> Cerulean)
        [KANTO_SITES["pewter_gym"], (112, 61), (124, 54), KANTO_SITES["mt_moon"], (214, 54), (232, 69), KANTO_SITES["cerulean_gym"]],
        # Rota 24 & 25 (Cerulean -> Nugget Bridge -> Cerulean Cape)
        [KANTO_SITES["cerulean_gym"], (276, 36), (316, 24)],
        # Acesso Caverna Cerúlea (cruzando o rio)
        [(276, 46), (244, 46), (222, 46), KANTO_SITES["cerulean_cave"]],
        # Rota 5 (Cerulean -> Saffron)
        [KANTO_SITES["cerulean_gym"], KANTO_SITES["saffron_gym"]],
        # Rota 9 & 10 (Cerulean -> Rock Tunnel -> Lavender)
        [KANTO_SITES["cerulean_gym"], (334, 69), (355, 76), KANTO_SITES["pokemon_tower"]],
        # Rota 7 & 8 (Celadon -> Saffron -> Lavender)
        [KANTO_SITES["celadon_gym"], KANTO_SITES["saffron_gym"], KANTO_SITES["pokemon_tower"]],
        # Rota 6 (Saffron -> Vermilion)
        [KANTO_SITES["saffron_gym"], KANTO_SITES["vermilion_gym"]],
        # Rota 11 (Vermilion -> entroncamento Silence Bridge)
        [KANTO_SITES["vermilion_gym"], (354, 187)],
        # Celadon -> Esconderijo Rocket -> entrada da Ciclovia
        [KANTO_SITES["celadon_gym"], (158, 128), KANTO_SITES["rocket_hideout"], (146, 174)],
        # Saída da Ciclovia -> Fuchsia (Rota 18) e Rota 15-13 leste
        [(164, 234), KANTO_SITES["fuchsia_gym"], (286, 234), (354, 222)],
    ]
    for pts in land_routes:
        c.draw_road(pts, width=3, color="ROAD_MAIN", border="ROAD_EDGE", land_only=True)

    # Ponte sobre o Rio de Cerulean (ligando Caverna Cerúlea a Nugget Bridge)
    c.draw_bridge([(238, 46), (254, 46)], wide=False)
    # Nugget Bridge (saindo ao norte de Cerulean)
    c.draw_bridge([(276, 56), (276, 36)], wide=False)

    # Ponte da Ciclovia (Cycling Road: curva do oeste de Celadon/Rocket até Fuchsia pelo mar oeste!)
    cycling_pts = [(146, 172), (132, 186), (132, 220), (150, 234), (178, 234)]
    c.draw_bridge(cycling_pts, deck="ROAD_MAIN", rail="ROAD_EDGE", wide=True)

    # Ponte do Silêncio (Silence Bridge: de Lavender até a península sul de Fuchsia sobre a baía!)
    silence_pts = [(355, 140), (355, 222)]
    c.draw_bridge(silence_pts, deck="BRIDGE_WOOD", rail="BRIDGE_RAIL", wide=True)

    # Rotas Marítimas pontilhadas (Fuchsia -> Seafoam -> Cinnabar -> Pallet)
    c.draw_sea_route([KANTO_SITES["fuchsia_gym"], (218, 252), (162, 252)], period=5)
    c.draw_sea_route([(136, 252), (96, 250)], period=5)
    c.draw_sea_route([(78, 236), (78, 220)], period=4)

    # 6. Florestas densas (especialmente Floresta de Viridian!) --------------
    trees: list[tuple[int, int, str]] = []
    blocked_idx = {
        IDX["ROAD_MAIN"], IDX["ROAD_EDGE"], IDX["RIVER_DARK"],
        IDX["RIVER_MAIN"], IDX["RIVER_LITE"], IDX["BRIDGE_WOOD"], IDX["BRIDGE_RAIL"],
    }

    def near_road_or_river(px: int, py: int, rad: int = 4) -> bool:
        for qy in range(max(0, py - rad), min(H, py + rad + 1)):
            for qx in range(max(0, px - rad), min(W, px + rad + 1)):
                if c.get_px(qx, qy) in blocked_idx:
                    return True
        return False

    def populate_woods(x0: int, y0: int, x1: int, y1: int, density: float, hole: tuple[int, int, int] | None = None) -> None:
        for y in range(y0, y1, 5):
            for x in range(x0, x1, 5):
                px = x + (ihash(x, y, 401) % 4)
                py = y + (ihash(x, y, 409) % 4)
                if not c.is_land(px, py) or d_water[py * W + px] < 4:
                    continue
                if hole is not None and math.hypot(px - hole[0], py - hole[1]) < hole[2]:
                    continue
                if near_road_or_river(px, py, rad=4):
                    continue
                if (ihash(px, py, 419) & 255) < int(density * 255):
                    kind = "md" if (ihash(px, py, 421) % 3 == 0) else "sm"
                    trees.append((py, px, kind))

    # Floresta de Viridian (denso bosque ao redor de (78, 116))
    populate_woods(48, 86, 112, 148, 0.80, hole=(78, 116, 9))
    # Bosques periféricos de Kanto (Rota 25, Celadon sul, Safari Zone, Rota 13)
    populate_woods(296, 28, 332, 44, 0.50)
    populate_woods(208, 100, 238, 146, 0.38, hole=(192, 122, 16))
    populate_woods(196, 204, 240, 226, 0.52, hole=(218, 220, 7))
    populate_woods(290, 220, 342, 238, 0.45)
    populate_woods(308, 128, 344, 166, 0.38)
    populate_woods(48, 178, 63, 214, 0.42)

    for py, px, kind in sorted(trees):
        c.stamp(px, py, TREE_MD if kind == "md" else TREE_SM, TREE_CMAP, land_only=True)

    # 7. Cadeia de Montanhas (Indigo Plateau, Norte, Mt. Moon, Rock Tunnel, Cinnabar)
    kanto_mtns: list[tuple[int, int, list[str], dict[str, str]]] = [
        # Indigo Plateau & Victory Road (noroeste)
        (26, 52, MTN_LG, MTN_CMAP),
        (44, 52, MTN_MD, MTN_CMAP),
        (26, 74, MTN_MD, MTN_CMAP),
        (24, 96, MTN_LG, MTN_CMAP),
        (28, 118, MTN_MD, MTN_CMAP),
        (28, 140, MTN_SM, MTN_CMAP),
        # Cordilheira Norte (Pewter -> Mt. Moon -> Cerulean)
        (98, 42, MTN_MD, MTN_CMAP),
        (118, 40, MTN_LG, MTN_CMAP),
        (138, 42, MTN_MD, MTN_CMAP),
        (154, 42, MTN_LG, MTN_CMAP),
        (170, 42, MTN_LG, MTN_CMAP),
        (188, 40, MTN_MD, MTN_CMAP),
        (206, 38, MTN_MD, MTN_CMAP),
        (215, 29, MTN_SM, MTN_CMAP),
        (229, 29, MTN_SM, MTN_CMAP),
        # Rock Tunnel & Power Plant colinas (nordeste)
        (344, 58, MTN_LG, MTN_CMAP),
        (362, 60, MTN_MD, MTN_CMAP),
        (364, 78, MTN_MD, MTN_CMAP),
        (344, 84, MTN_SM, MTN_CMAP),
        # Ilhas Seafoam (rochas gélidas)
        (144, 250, MTN_MD_SNOW, MTN_CMAP),
        (158, 248, MTN_MD_SNOW, MTN_CMAP),
        # Ilha Cinnabar (vulcão brilhante)
        (78, 242, VOLCANO_LG, VOLCANO_CMAP),
    ]
    for mx, my, spr, cmap in sorted(kanto_mtns, key=lambda m: (m[1], m[0])):
        c.stamp(mx, my, spr, cmap, land_only=True)

    # 8. Marcos urbanos e prédios icônicos de Kanto (pixel art detalhada) --
    b_cmap = {
        "k": "TOWN_INK",
        "r": "TOWN_RED",
        "l": "TOWN_ROOF_LT",
        "b": "TOWN_BLUE",
        "c": "RIVER_LITE",
        "p": "ROAD_PAVED",
        "d": "MTN_SHADE",
        "g": "GOLD_LIGHT",
        "v": "TOWN_PURPLE",
        "m": "MTN_LIT",
    }

    house_red = [
        ".kkkkkk.",
        "kllllrrk",
        "krrrrrrk",
        "kppkpppk",
        "kppppppk",
        ".kkkkkk.",
    ]
    house_blue = [
        ".kkkkkk.",
        "kccccbbk",
        "kbbbbbbk",
        "kppkpppk",
        "kppppppk",
        ".kkkkkk.",
    ]
    gym_building = [
        ".kkkkkkkk.",
        "klllrrrrrk",
        "krrrrrrrrk",
        "kppkggkppk",
        "kppppppppk",
        ".kkkkkkkk.",
    ]

    # A) Pallet Town (3 casinhas fofas ao sul de Viridian!)
    c.stamp(70, 204, house_red, b_cmap)   # Casa do Red
    c.stamp(86, 204, house_red, b_cmap)   # Casa do Blue
    c.stamp(78, 214, [                    # Lab do Prof. Oak
        ".kkkkkkkkkk.",
        "kmmmmmmddddk",
        "kppppppppppk",
        "kppkbbbbkppk",
        ".kkkkkkkkkk.",
    ], b_cmap)

    # B) Viridian City (casas + ginásio)
    c.stamp(64, 166, house_blue, b_cmap)
    c.stamp(92, 174, gym_building, b_cmap)

    # C) Pewter City (Museu ao norte + Ginásio)
    c.stamp(78, 47, [                     # Museu de Pewter
        ".kkkkkkkkkk.",
        "kbbbbbbddddk",
        "kpppmmmmpppk",
        "kppppkkppppk",
        ".kkkkkkkkkk.",
    ], b_cmap)
    c.stamp(64, 64, house_red, b_cmap)
    c.stamp(92, 64, gym_building, b_cmap)

    # D) Monte Lua (boca da caverna escura encravada entre os picos!)
    c.stamp(162, 54, [
        "..kkkkkk..",
        ".kddmmddk.",
        "kdmmkkmmmk",
        "kdmkkkkmdk",
        "kdkkkkkkdk",
        ".kkkkkkkk.",
    ], b_cmap)

    # E) Caverna Cerúlea (caverna de cristal azul-violeta à beira do rio!)
    c.stamp(222, 34, [
        "..kkkkkk..",
        ".kvvccvvk.",
        "kvckkkkcvk",
        "kvkkkkkkvk",
        "kdkkkkkkdk",
        ".kkkkkkkk.",
    ], b_cmap)

    # F) Cerulean City + Farol do Bill no Cabo Cerúleo
    c.stamp(262, 69, house_blue, b_cmap)
    c.stamp(290, 69, gym_building, b_cmap)
    c.stamp(316, 22, house_red, b_cmap)   # Casa do Bill

    # G) Saffron City (quarteirões urbanos em pixel art, avenidas, praça central e Torre Silph Co.)
    for py in range(109, 142):
        for px in range(256, 297):
            if not c.is_land(px, py):
                continue
            dx_s = abs(px - 276)
            dy_s = abs(py - 125)
            # Borda externa do perímetro urbano
            if dx_s == 20 or dy_s == 16:
                c.set_px(px, py, "MTN_OUTLINE")
            # Avenidas principais (N-S, L-O), anel viário e praça central
            elif dx_s <= 2 or dy_s <= 2 or dx_s >= 18 or dy_s >= 14 or (dx_s + dy_s <= 8):
                c.set_px(px, py, "ROAD_PAVED")
            # Calçadas de pedra emoldurando os 4 quarteirões
            elif dx_s == 3 or dy_s == 3 or dx_s == 17 or dy_s == 13:
                c.set_px(px, py, "MTN_MID")
            # Jardins internos dos quarteirões
            else:
                c.set_px(px, py, "GRASS_BRIGHT" if ((px + py) & 1) == 0 else "GRASS_MID")
    # Silph Co. no centro-norte da praça central (visível acima do pino) + prédios dos 4 quarteirões
    c.stamp(276, 111, [                   # Torre Silph Co. central
        "....kkkk....",
        "...kcccck...",
        "..kccbbcck..",
        "..kbbbbbbk..",
        "..kbcbbcbk..",
        "..kbbbbbbk..",
        "..kbcbbcbk..",
        "..kbbbbbbk..",
        "..kppkkppk..",
        "...kkkkkk...",
    ], b_cmap)
    c.stamp(264, 115, house_red, b_cmap)
    c.stamp(288, 115, house_blue, b_cmap)
    c.stamp(264, 134, house_blue, b_cmap)
    c.stamp(288, 134, gym_building, b_cmap)

    # H) Celadon City (Loja de Departamentos + parque + Ginásio)
    c.stamp(174, 114, [                   # Celadon Dept. Store
        ".kkkkkkkkkk.",
        "kccccbbbbbbk",
        "kppbbbbbbppk",
        "kppppkkppppk",
        ".kkkkkkkkkk.",
    ], b_cmap)
    c.stamp(198, 122, gym_building, b_cmap)
    c.stamp(172, 130, house_blue, b_cmap)

    # I) Esconderijo Rocket / Cassino Game Corner (entrada secreta!)
    c.stamp(146, 163, house_blue, b_cmap)
    c.stamp(162, 163, [
        ".kkkkkkkkkk.",
        "kllrrrrvvvvk",
        "krggrrggrggk",
        "kppkkkkkkppk",
        ".kkkkkkkkkk.",
    ], b_cmap)

    # J) Lavender Town & Torre Pokémon (torre roxa alta icônica!)
    c.stamp(342, 130, house_blue, b_cmap)
    c.stamp(368, 118, [                   # Torre Pokémon alta
        "...kkkk...",
        "..kvvvvk..",
        "..kvkkvk..",
        ".kvvvvvvk.",
        ".kvkppkvk.",
        ".kvvvvvvk.",
        ".kvkppkvk.",
        ".kvvvvvvk.",
        ".kvvkkvvk.",
        "..kkkkkk..",
    ], b_cmap)

    # K) Vermilion City + Píer + Navio S.S. Anne na baía!
    c.stamp(262, 182, house_red, b_cmap)
    c.stamp(290, 182, gym_building, b_cmap)
    # Píer de madeira descendo para a baía
    c.draw_bridge([(276, 191), (276, 200)], wide=True)
    # S.S. Anne (navio pixel art atracado em (294, 205))
    c.stamp(294, 205, [
        ".....kk..kk........",
        "....krrkkrrk.......",
        "...kppppppppkk.....",
        "..kpppppppppppk....",
        "kkrrrrrrrrrrrrrkkk.",
        "kmmmmmmmmmmmmmmmk..",
        ".kkkkkkkkkkkkkkk...",
    ], b_cmap)

    # L) Fuchsia City + cerca do Safari Zone ao norte
    c.stamp(204, 234, house_red, b_cmap)
    c.stamp(232, 234, gym_building, b_cmap)
    # Cerca da Safari Zone (204..232, 205..220)
    for fx in range(204, 233, 3):
        c.set_px(fx, 206, "BRIDGE_RAIL")
        c.set_px(fx, 220, "BRIDGE_RAIL")
    c.stamp(218, 220, house_blue, b_cmap)

    # M) Cinnabar Ginásio na lateral do vulcão
    c.stamp(64, 252, house_red, b_cmap)
    c.stamp(92, 252, gym_building, b_cmap)

    # N) Portão da Liga Pokémon no Planalto Índigo
    c.stamp(36, 56, [
        ".kkkkkkkkkk.",
        "kggggggggggk",
        "kppkrrrrkppk",
        "kppkppppkppk",
        ".kkkkkkkkkk.",
    ], b_cmap)

    # 9. Rosa dos ventos discreta no canto inferior direito do mar ----------
    c.stamp(378, 258, COMPASS_KANTO, COMPASS_CMAP, land_only=False, skip_outline=False)

    return c


def main() -> None:
    world = build_world_map()
    world_path = OUT_DIR / "world_map.png"
    world.save(world_path)

    kanto = build_kanto_map()
    kanto_path = OUT_DIR / "kanto_map.png"
    kanto.save(kanto_path)

    # Verificação automática de integridade
    assert (world.w, world.h) == (616, 256)
    assert (kanto.w, kanto.h) == (400, 280)
    for sid, (sx, sy) in KANTO_SITES.items():
        if not kanto.is_land(sx, sy):
            raise AssertionError(f"Local {sid} ({sx}, {sy}) caiu na água!")
    world_markers = {
        "Galar": (78, 59),
        "Paldea": (72, 149),
        "Kalos": (165, 89),
        "Unova": (172, 158),
        "Alola": (235, 226),
        "Hoenn": (272, 184),
        "Johto": (360, 189),
        "Kanto": (445, 186),
        "Sinnoh": (482, 99),
    }
    for rname, (rx, ry) in world_markers.items():
        if not world.is_land(rx, ry):
            raise AssertionError(f"Região {rname} ({rx}, {ry}) caiu na água!")

    print(f"OK: {world_path} ({world.w}x{world.h}) e {kanto_path} ({kanto.w}x{kanto.h})")


if __name__ == "__main__":
    main()
