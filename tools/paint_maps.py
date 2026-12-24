#!/usr/bin/env python3
"""Gerador determinístico em pixel art cartográfica para Apokelypse 2.

Gera duas texturas em pixel art pura (paleta restrita estilo Pokémon GBA/DS
FireRed + HeartGold, dithering Bayer 4x4, relevo sombreado e sem anti-aliasing
borrado nem texto dentro das imagens):
  - assets/maps/world_map.png (616x256 arte -> 1232x512 em 2x)
  - assets/maps/kanto_map.png (400x280 arte -> 800x560 em 2x)
e data/map_trails.json (o caminho pela estrada entre os locais de Kanto, para a tela do mapa).
Lê os pontos e os requisitos dos locais de data/regions.json.
"""

from __future__ import annotations

import json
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
    # Mapa-múndi (plano 2026-12-11): cores novas sempre no FIM, para não mudar os índices
    # usados pelo mapa de Kanto. Nenhuma delas cai nas regras de água/lava do shader
    # pixel_map (ver wm_shader_water / wm_shader_lava), menos CRYSTAL, que é de propósito.
    "SNOW_SOFT": "#d6e2ea",
    "SNOW_BLUE": "#b9c3cf",
    "TUNDRA_MOSS": "#9cc48c",
    "DUNE_SHADE": "#cf9a5a",
    "CANYON_LITE": "#e0b070",
    "CANYON_RED": "#b5653f",
    "CANYON_DARK": "#8a4a35",
    "CLIFF_TAN": "#a88562",
    "MTN_DEEP": "#4a3d55",
    "PINE_DARK": "#17463a",
    "PINE_MID": "#226052",
    "PINE_LITE": "#4a8a5a",
    "JUNGLE_LITE": "#8fd94f",
    "AUTUMN_DARK": "#7a3524",
    "AUTUMN_MID": "#b5552e",
    "AUTUMN_LITE": "#e0a04e",
    "GLOOM_DARK": "#1c3a3a",
    "GLOOM_MID": "#2d5a4e",
    "GLOOM_LITE": "#5a8a6a",
    "GLOOM_GLOW": "#e58fd0",
    "SWAMP_MID": "#3f7a4a",
    "VOLC_LIT": "#9a5a4c",
    "ROOF_RED": "#b43c3a",
    "WALL_CREAM": "#f0e6c8",
    "STONE_GREY": "#9aa0a8",
    "STONE_DARK": "#5c6068",
    "GOLD_SAFE": "#d9a44c",
    "FLOWER_PINK": "#f08fb0",
    "CRYSTAL": "#7ef0e0",
    # Mapa de Kanto (plano 2026-12-11-mapa-kanto): trilhas, pontes, calçamento e telhados por cidade.
    # Nenhuma cai nas regras de água/lava do shader (a auditoria confere a cada geração).
    "PATH_LITE": "#ecd9a0",
    "PATH_SHADE": "#c9a86a",
    "PLANK_LITE": "#c99458",
    "PLANK_DARK": "#8a5a34",
    "PAVE_LITE": "#d8ceb0",
    "PAVE_MID": "#bfb394",
    "ROOF_RED_LT": "#d86858",
    "ROOF_GREEN": "#2f7f4f",
    "ROOF_GREEN_LT": "#58a860",
    "ROOF_SLATE": "#8c97a2",
    "ROOF_SLATE_DK": "#5f6873",
    "ROOF_ORANGE": "#e8804c",
    "ROOF_ORANGE_DK": "#b0563c",
    "ROOF_LILAC": "#a88bb5",
    "ROOF_PLUM": "#6e4f7c",
    "ROOF_MINT": "#a8d890",
    "ROOF_MINT_DK": "#6fa860",
    "ROOF_PINK_DK": "#c0607f",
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

    def paint_ocean_and_coast(self, wave_seed: int = 77, edge_outline: bool = True) -> tuple[list[int], list[int]]:
        """Pinta oceano em camadas Bayer 4x4, espuma costeira em 2 níveis e contorno 1px.
        : a terra que encosta na borda do quadro não ganha contorno (ela continua para fora)."""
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
                    at_edge = x == 0 or y == 0 or x == self.w - 1 or y == self.h - 1
                    if at_edge:
                        adj_water = edge_outline or (
                            (x > 0 and self.land[i - 1] == 0)
                            or (x < self.w - 1 and self.land[i + 1] == 0)
                            or (y > 0 and self.land[i - self.w] == 0)
                            or (y < self.h - 1 and self.land[i + self.w] == 0)
                        )
                    else:
                        adj_water = (
                            self.land[i - 1] == 0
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
# Sprites em pixel art (rosa dos ventos, nuvens)
# ---------------------------------------------------------------------------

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


# ---------------------------------------------------------------------------
# GERADOR 1: MAPA-MÚNDI (616x256 arte -> 1232x512 em 2x)
# Plano: docs/plans/2026-12-11-mapa-mundi.md. Sem estradas nem pontos de cidade:
# biomas pintados por zonas com borda de ruído, cordilheiras procedurais (cada
# pico com silhueta própria, face clara a oeste e sombra a leste) e marcos.
# ---------------------------------------------------------------------------

# Pinos das regiões em px de arte (= world_pos de data/regions.json / 2).
WORLD_PINS = {
    "Galar": (78, 59),
    "Paldea": (72, 172),
    "Kalos": (165, 100),
    "Unova": (172, 152),
    "Alola": (235, 226),
    "Hoenn": (272, 170),
    "Johto": (360, 189),
    "Kanto": (462, 178),
    "Sinnoh": (468, 114),
}

# Biomas do mapa-múndi
(
    WB_GRASS, WB_FOREST, WB_JUNGLE, WB_TAIGA, WB_AUTUMN, WB_GLOOM, WB_DESERT, WB_BADLAND,
    WB_SNOW, WB_TUNDRA, WB_SWAMP, WB_HIGHLAND, WB_FIELDS, WB_VOLCANIC, WB_MEADOW, WB_PLAZA,
    WB_SUNFIELD, WB_PAVED,
) = range(18)

# Copas: (clara, média, escura, clara alternativa)
WM_CANOPY = {
    WB_FOREST: ("FOREST_LITE", "FOREST_MID", "FOREST_DARK", "GRASS_MID"),
    WB_JUNGLE: ("JUNGLE_LITE", "GRASS_SHADE", "FOREST_DARK", "GRASS_BRIGHT"),
    WB_TAIGA: ("PINE_LITE", "PINE_MID", "PINE_DARK", "PINE_LITE"),
    WB_AUTUMN: ("AUTUMN_LITE", "AUTUMN_MID", "AUTUMN_DARK", "GOLD_LIGHT"),
    WB_GLOOM: ("GLOOM_LITE", "GLOOM_MID", "GLOOM_DARK", "GLOOM_LITE"),
}

# Paletas de rocha: (contorno, face clara, meio-tom, sombra, sombra funda)
WM_ROCK_GREY = ("MTN_OUTLINE", "MTN_LIT", "MTN_MID", "MTN_SHADE", "MTN_DEEP")
WM_ROCK_BROWN = ("VOLC_DARK", "CANYON_LITE", "OCHRE_WARM", "CANYON_RED", "CANYON_DARK")
WM_ROCK_GREEN = ("FOREST_DARK", "GRASS_BRIGHT", "HIGHLAND_OLIVE", "GRASS_SHADE", "FOREST_MID")

# Um degrau mais escuro de cada cor de chão (sombra projetada das montanhas)
WM_DARKEN = {
    "GRASS_BRIGHT": "GRASS_MID", "GRASS_MID": "GRASS_SHADE", "GRASS_SHADE": "FOREST_MID",
    "HIGHLAND_GOLD": "HIGHLAND_OLIVE", "HIGHLAND_OLIVE": "GRASS_SHADE",
    "SAND_LIGHT": "SAND_MID", "SAND_MID": "DUNE_SHADE", "DUNE_SHADE": "CANYON_RED",
    "SNOW_BRIGHT": "SNOW_SOFT", "SNOW_SOFT": "SNOW_BLUE", "TUNDRA_MOSS": "PINE_LITE",
    "CANYON_LITE": "OCHRE_WARM", "OCHRE_WARM": "CANYON_RED", "CANYON_RED": "CANYON_DARK",
    "FOREST_LITE": "FOREST_MID", "FOREST_MID": "FOREST_DARK", "JUNGLE_LITE": "GRASS_SHADE",
    "PINE_LITE": "PINE_MID", "PINE_MID": "PINE_DARK", "SWAMP_MID": "FOREST_MID",
    "VOLC_LIT": "VOLC_ROCK", "VOLC_ROCK": "VOLC_DARK",
}

WM_LANDMARK_CMAP = {
    "k": "TOWN_INK", "w": "WALL_CREAM", "g": "STONE_GREY", "d": "STONE_DARK", "r": "ROOF_RED",
    "y": "GOLD_LIGHT", "o": "GOLD_SAFE", "W": "CLOUD_WHITE", "s": "SNOW_SOFT", "p": "FLOWER_PINK",
    "f": "FOAM_WHITE", "c": "FOAM_INNER",
}

WM_PRISM_TOWER = [
    "..y..",
    "..w..",
    "..g..",
    ".kwk.",
    "..g..",
    ".kwk.",
    ".wgw.",
    "kdgdk",
]
WM_PAGODA = [
    "..y..",
    ".rrr.",
    "..w..",
    "rrrrr",
    ".kwk.",
]
WM_LIGHTHOUSE = [
    ".y.",
    ".w.",
    ".r.",
    ".w.",
    "kwk",
]
WM_TOWER = [
    ".w.",
    ".g.",
    ".w.",
    ".g.",
    "kdk",
]
WM_SKYLINE = [
    "....g....",
    ".g..wd.g.",
    ".wd.gd.wd",
    "gwdgwdgwd",
    "wgdwgdwgd",
    "kkkkkkkkk",
]
WM_CASTLE = [
    "g.g.g",
    "wgwgw",
    "wdkdw",
]
WM_AETHER = [
    "...WWWWW...",
    ".WWsWWWsWW.",
    "WWWWWgWWWWW",
    ".sWWWWWWWs.",
    "...sgggs...",
]
WM_DOME = [
    ".W.",
    "WWs",
    "kgk",
]
WM_WHIRLPOOL = [
    ".fff.",
    "f..cf",
    "f.f.f",
    "fc..f",
    ".fff.",
]
WM_WORLD_CLOUD_CMAP = {"k": "COAST_OUTLINE", "W": "CLOUD_WHITE", "S": "SNOW_SOFT"}
WM_COMPASS_CMAP = dict(COMPASS_CMAP, G="GOLD_SAFE")


def wm_shader_water(rgb: tuple[int, int, int]) -> bool:
    """Regra de água de shaders/pixel_map.gdshader (brilho de ondas)."""
    r, g, b = rgb[0] / 255.0, rgb[1] / 255.0, rgb[2] / 255.0
    return b > r + 0.10 and b > 0.35


def wm_shader_lava(rgb: tuple[int, int, int]) -> bool:
    """Regra de lava de shaders/pixel_map.gdshader (pulso vulcânico)."""
    r, g, b = rgb[0] / 255.0, rgb[1] / 255.0, rgb[2] / 255.0
    return r > 0.72 and 0.20 < g < 0.75 and b < 0.28


class WorldPainter:
    """Pinta biomas, água doce, relevo e marcos do mapa-múndi sobre um PixelCanvas."""

    def __init__(self, c: PixelCanvas, d_water: list[int]) -> None:
        self.c = c
        self.w = c.w
        self.h = c.h
        self.dw = d_water
        n = c.w * c.h
        self.bio = bytearray(n)
        self.beachy = bytearray(n)
        self.fx_ok = bytearray(n)  # pixels de terra que PODEM cair nas regras do shader
        self.mtn = bytearray(n)
        self.fresh = bytearray(n)  # lagos e rios
        self.peaks: list[tuple] = []
        self.out = IDX["COAST_OUTLINE"]
        # Relevo suave: mapa de altura e inclinação (luz de noroeste)
        hm = [0.0] * n
        for y in range(c.h):
            row = y * c.w
            for x in range(c.w):
                if c.land[row + x]:
                    hm[row + x] = fbm(x * 0.055, y * 0.055, 6101, 3)
        self.hm = hm
        sl = [0.0] * n
        for y in range(1, c.h - 1):
            row = y * c.w
            for x in range(1, c.w - 1):
                i = row + x
                if c.land[i] and c.land[i - c.w - 1] and c.land[i + c.w + 1]:
                    sl[i] = hm[i - c.w - 1] - hm[i + c.w + 1]
        self.sl = sl

    # --- Zonas de bioma (borda orgânica por ruído, franja em dithering) ---

    def _zone(self, biome: int, bbox: tuple[float, float, float, float], sfunc, amp: float, soft: float,
              seed: int, mask: bytearray | None = None) -> None:
        c = self.c
        x0 = max(0, int(bbox[0]))
        y0 = max(0, int(bbox[1]))
        x1 = min(c.w - 1, int(bbox[2]) + 1)
        y1 = min(c.h - 1, int(bbox[3]) + 1)
        target = self.bio if mask is None else mask
        for y in range(y0, y1 + 1):
            row = y * c.w
            for x in range(x0, x1 + 1):
                i = row + x
                if not c.land[i]:
                    continue
                s = sfunc(x + 0.5, y + 0.5)
                if s < -amp * 1.6:
                    continue
                v = s + (fbm(x * 0.12, y * 0.12, seed, 3) - 0.5) * amp * 3.0
                if v <= 0.0:
                    continue
                if soft > 0.0 and v < soft:
                    thresh = (BAYER_4X4[y & 3][x & 3] + 0.5) / 16.0
                    if v / soft <= thresh:
                        continue
                target[i] = biome

    def zone(self, biome: int, cx: float, cy: float, rx: float, ry: float, amp: float = 0.35,
             soft: float = 0.0, seed: int = 0, mask: bytearray | None = None) -> None:
        pad = 1.0 + amp * 1.7

        def sfunc(px: float, py: float) -> float:
            dx = (px - cx) / rx
            dy = (py - cy) / ry
            return 1.0 - math.sqrt(dx * dx + dy * dy)

        sd = seed or (int(cx) * 31 + int(cy) * 17 + biome * 7)
        self._zone(biome, (cx - rx * pad, cy - ry * pad, cx + rx * pad, cy + ry * pad), sfunc, amp, soft, sd, mask)

    def zone_cap(self, biome: int, x0: float, y0: float, x1: float, y1: float, r: float, amp: float = 0.35,
                 soft: float = 0.0, seed: int = 0) -> None:
        vx, vy = x1 - x0, y1 - y0
        len2 = vx * vx + vy * vy
        pad = r * (1.0 + amp * 1.7)

        def sfunc(px: float, py: float) -> float:
            t = 0.0 if len2 < 1e-6 else max(0.0, min(1.0, ((px - x0) * vx + (py - y0) * vy) / len2))
            dx = px - (x0 + t * vx)
            dy = py - (y0 + t * vy)
            return 1.0 - math.sqrt(dx * dx + dy * dy) / r

        sd = seed or (int(x0) * 31 + int(y1) * 17 + biome * 7)
        self._zone(biome, (min(x0, x1) - pad, min(y0, y1) - pad, max(x0, x1) + pad, max(y0, y1) + pad),
                   sfunc, amp, soft, sd)

    def snow(self, cx: float, cy: float, rx: float, ry: float, amp: float = 0.4) -> None:
        """Neve com anel de tundra: as duas bordas são de ruído + dithering, nunca retas."""
        self.zone(WB_TUNDRA, cx, cy, rx * 1.3 + 1.5, ry * 1.3 + 1.5, amp, 0.45)
        self.zone(WB_SNOW, cx, cy, rx, ry, amp, 0.35)

    def beach(self, cx: float, cy: float, rx: float, ry: float, thin: bool = False) -> None:
        """Litoral de areia: faixa larga, ou (thin) só um anel de 1 px em ilhotas."""
        self.zone(2 if thin else 1, cx, cy, rx, ry, 0.3, 0.0, 0, self.beachy)

    # --- Cores de cada bioma ---

    def _grass(self, x: int, y: int, i: int) -> int:
        v = 0.5 + self.sl[i] * 7.0 + (self.hm[i] - 0.5) * 0.9
        if self.dw[i] <= 7:
            v += 0.10
        if v > 0.50:
            return bayer_pick(x, y, (v - 0.50) / 0.08, IDX["GRASS_MID"], IDX["GRASS_BRIGHT"])
        if v > 0.27:
            if (ihash(x, y, 4441) % 31) == 0:
                return IDX["GRASS_BRIGHT"]
            return IDX["GRASS_MID"]
        return bayer_pick(x, y, (v - 0.17) / 0.10, IDX["GRASS_SHADE"], IDX["GRASS_MID"])

    def _canopy(self, x: int, y: int, biome: int, snowy: bool) -> int:
        lite, mid, dark, lite2 = WM_CANOPY[biome]
        ty = y // 3
        xo = (ty & 1) * 2
        tx = (x + xo) >> 2
        ch = "MLLMLMMKMMKK"[(y % 3) * 4 + ((x + xo) & 3)]
        hsh = ihash(tx, ty, 977 + biome)
        if ch == "L":
            if snowy and hsh % 3 != 0:
                return IDX["SNOW_BRIGHT"]
            return IDX[lite2] if hsh % 4 == 0 else IDX[lite]
        if ch == "M":
            if biome == WB_GLOOM and (ihash(x, y, 7717) % 41) == 0:
                return IDX["GLOOM_GLOW"]
            return IDX[dark] if hsh % 7 == 0 else IDX[mid]
        return IDX[dark]

    def _is_tree(self, x: int, y: int) -> bool:
        if not self.c.is_land(x, y):
            return False
        return self.bio[y * self.w + x] in WM_CANOPY

    def _color(self, x: int, y: int, i: int) -> int:
        b = self.bio[i]
        hm = self.hm[i]
        sl = self.sl[i]
        if b == WB_GRASS:
            return self._grass(x, y, i)
        if b in WM_CANOPY:
            # Borda da mata: sul/leste escuro (volume), norte claro
            lite, mid, dark, _ = WM_CANOPY[b]
            if not self._is_tree(x, y + 1) or not self._is_tree(x + 1, y):
                return IDX[dark]
            if not self._is_tree(x, y - 1):
                return IDX[lite]
            snowy = b == WB_TAIGA and (
                self.bio[i - self.w] in (WB_SNOW, WB_TUNDRA) or self.bio[i - 3 * self.w] in (WB_SNOW, WB_TUNDRA)
                or self.bio[i + 3 * self.w] in (WB_SNOW, WB_TUNDRA) or self.bio[i - 4] in (WB_SNOW, WB_TUNDRA)
                or self.bio[i + 4] in (WB_SNOW, WB_TUNDRA)
            )
            return self._canopy(x, y, b, snowy)
        if b == WB_DESERT:
            d = x * 0.55 + y * 1.05 + 7.0 * fbm(x * 0.06, y * 0.06, 3301, 2)
            ph = d % 6.0
            if ph < 1.0:
                return IDX["SAND_LIGHT"]
            if ph < 2.1:
                return IDX["DUNE_SHADE"]
            return bayer_pick(x, y, 0.5 + sl * 8.0, IDX["SAND_MID"], IDX["SAND_LIGHT"])
        if b == WB_BADLAND:
            d = (y * 0.9 + 5.0 * fbm(x * 0.09, y * 0.05, 3407, 2) + x * 0.12) % 7.0
            if d < 1.0:
                return IDX["CANYON_RED"]
            if d < 3.0:
                return bayer_pick(x, y, 0.4 + sl * 8.0, IDX["OCHRE_WARM"], IDX["CANYON_LITE"])
            if d < 4.0:
                return IDX["CANYON_LITE"]
            return IDX["OCHRE_WARM"] if (ihash(x, y, 3413) % 9) else IDX["CANYON_DARK"]
        if b == WB_SNOW:
            v = 0.55 + sl * 9.0 + (hm - 0.5) * 0.5
            if v > 0.46:
                return IDX["SNOW_BRIGHT"]
            if v > 0.26:
                return bayer_pick(x, y, (v - 0.26) / 0.20, IDX["SNOW_SOFT"], IDX["SNOW_BRIGHT"])
            return bayer_pick(x, y, (v - 0.10) / 0.16, IDX["SNOW_BLUE"], IDX["SNOW_SOFT"])
        if b == WB_TUNDRA:
            v = fbm(x * 0.2, y * 0.2, 3511, 2)
            if v > 0.56:
                return IDX["SNOW_SOFT"]
            if v > 0.44:
                return bayer_pick(x, y, (v - 0.44) / 0.12, IDX["TUNDRA_MOSS"], IDX["SNOW_SOFT"])
            return IDX["TUNDRA_MOSS"] if (ihash(x, y, 3517) % 7) else IDX["PINE_LITE"]
        if b == WB_SWAMP:
            hsh = ihash(x, y, 3613) % 13
            if hsh == 0 or (hsh == 1 and (ihash(x - 1, y, 3613) % 13) == 0):
                self.fx_ok[i] = 1
                return IDX["RIVER_DARK"]
            if hsh == 2:
                return IDX["HIGHLAND_OLIVE"]
            return bayer_pick(x, y, 0.5 + sl * 8.0, IDX["GRASS_SHADE"], IDX["SWAMP_MID"])
        if b == WB_HIGHLAND:
            v = 0.5 + sl * 7.0 + (hm - 0.5) * 0.9
            if (ihash(x, y, 3719) % 23) == 0:
                return IDX["GRASS_SHADE"]
            if v > 0.55:
                return bayer_pick(x, y, (v - 0.55) / 0.10, IDX["HIGHLAND_OLIVE"], IDX["HIGHLAND_GOLD"])
            return bayer_pick(x, y, (v - 0.30) / 0.10, IDX["GRASS_MID"], IDX["HIGHLAND_OLIVE"])
        if b == WB_FIELDS:
            # Lavouras em retalhos com cercas-vivas escuras
            fy = y // 3
            fxo = ihash(fy, 0, 3821) % 5
            fx = (x + fxo) // 5
            pick = ihash(fx, fy, 3823) % 6
            if pick == 0:
                return IDX["HIGHLAND_GOLD"]
            if pick == 1:
                return IDX["HIGHLAND_OLIVE"]
            if pick == 2:
                return IDX["HIGHLAND_GOLD"] if (y & 1) else IDX["HIGHLAND_OLIVE"]
            if pick == 3:
                return IDX["GRASS_MID"] if (x & 1) else IDX["GRASS_BRIGHT"]
            if pick == 4:
                return IDX["GRASS_MID"]
            return IDX["GRASS_BRIGHT"]
        if b == WB_SUNFIELD:
            if (x + y * 2) % 4 == 0:
                return IDX["GOLD_LIGHT"]
            return IDX["HIGHLAND_GOLD"] if (x + y) & 1 else IDX["GRASS_MID"]
        if b == WB_VOLCANIC:
            v = 0.5 + sl * 8.0 + (fbm(x * 0.3, y * 0.3, 3911, 2) - 0.5) * 0.8
            if v > 0.62:
                return IDX["VOLC_LIT"]
            if v > 0.36:
                return IDX["VOLC_ROCK"]
            return IDX["VOLC_DARK"]
        if b == WB_MEADOW:
            hsh = ihash(x, y, 4013) % 17
            if hsh == 0:
                return IDX["FLOWER_PINK"]
            if hsh == 1:
                return IDX["GOLD_LIGHT"]
            if hsh == 2:
                return IDX["CLOUD_WHITE"]
            return IDX["GRASS_BRIGHT"]
        if b == WB_PLAZA:
            hsh = ihash(x >> 1, y >> 1, 4111) % 8
            if hsh < 3:
                return IDX["WALL_CREAM"]
            if hsh < 5:
                return IDX["STONE_GREY"]
            if hsh == 5:
                return IDX["ROOF_RED"]
            if hsh == 6:
                return IDX["GOLD_SAFE"]
            return IDX["STONE_DARK"]
        if b == WB_PAVED:
            # Calçamento de cidade (mapa de Kanto): lajotas claras com juntas
            hsh = ihash(x >> 1, y >> 1, 4211) % 6
            return IDX["PAVE_MID"] if hsh == 1 else IDX["PAVE_LITE"]
        return self._grass(x, y, i)

    def paint_terrain(self) -> None:
        c = self.c
        w = self.w
        no_beach = (WB_SNOW, WB_TUNDRA, WB_VOLCANIC, WB_SWAMP, WB_TAIGA, WB_GLOOM, WB_PLAZA)
        for y in range(c.h):
            row = y * w
            for x in range(w):
                i = row + x
                if not c.land[i] or c.buf[i] == self.out:
                    continue
                b = self.bio[i]
                dwv = self.dw[i]
                # Praias: onde a zona é praiana ou o ruído deixa; o resto do litoral é falésia
                if dwv <= 6 and b not in no_beach:
                    bn = fbm(x * 0.09, y * 0.09, 5501, 2)
                    lim = 6 if self.beachy[i] == 1 else 4
                    if dwv <= lim and (self.beachy[i] or bn > 0.60 or b in (WB_DESERT, WB_BADLAND)):
                        c.buf[i] = IDX["SAND_LIGHT"] if dwv <= 4 or (x + y) & 1 else IDX["SAND_MID"]
                        self.bio[i] = WB_GRASS if b in WM_CANOPY else b
                        continue
                c.buf[i] = self._color(x, y, i)
        # Falésias: 1 px de rocha nas costas voltadas para o sul (dá altura à terra)
        for y in range(1, c.h - 2):
            row = y * w
            for x in range(w):
                i = row + x
                if not c.land[i] or c.buf[i] == self.out:
                    continue
                if c.buf[i + w] == self.out and not c.land[i + 2 * w]:
                    b = self.bio[i]
                    if c.buf[i] in (IDX["SAND_LIGHT"], IDX["SAND_MID"]):
                        continue
                    if b in (WB_SNOW, WB_TUNDRA):
                        c.buf[i] = IDX["SNOW_BLUE"]
                    elif b in (WB_DESERT, WB_BADLAND):
                        c.buf[i] = IDX["CANYON_RED"]
                    elif b == WB_VOLCANIC:
                        c.buf[i] = IDX["VOLC_DARK"]
                    else:
                        c.buf[i] = IDX["CLIFF_TAN"]

    # --- Água doce ---

    def lake(self, cx: float, cy: float, rx: float, ry: float, seed: int = 0, frozen: bool = False) -> None:
        c = self.c
        sd = seed or int(cx * 13 + cy * 7)
        inside: set[tuple[int, int]] = set()
        for y in range(int(cy - ry - 2), int(cy + ry + 3)):
            for x in range(int(cx - rx - 2), int(cx + rx + 3)):
                if not c.is_land(x, y) or c.get_px(x, y) == self.out:
                    continue
                dx = (x + 0.5 - cx) / rx
                dy = (y + 0.5 - cy) / ry
                if math.sqrt(dx * dx + dy * dy) + (fbm(x * 0.3, y * 0.3, sd, 2) - 0.5) * 0.7 <= 1.0:
                    inside.add((x, y))
        for x, y in inside:
            i = y * self.w + x
            self.fresh[i] = 1
            if frozen:
                c.buf[i] = IDX["SNOW_SOFT"] if (x + 2 * y) % 5 else IDX["SNOW_BRIGHT"]
                if (x, y - 1) not in inside:
                    c.buf[i] = IDX["SNOW_BLUE"]
                continue
            self.fx_ok[i] = 1
            if (x, y - 1) not in inside or (x - 1, y) not in inside:
                c.buf[i] = IDX["RIVER_DARK"]
            elif (x, y + 1) not in inside:
                c.buf[i] = IDX["RIVER_LITE"]
            else:
                c.buf[i] = IDX["RIVER_LITE"] if (ihash(x, y, sd) % 6) == 0 else IDX["RIVER_MAIN"]

    def river(self, pts: list[tuple[int, int]], seed: int = 0) -> None:
        """Rio de 1 px com meandro leve; margem norte/oeste mais escura."""
        c = self.c
        sd = seed or (pts[0][0] * 11 + pts[0][1] * 5)
        px_list: list[tuple[int, int]] = []
        for idx in range(len(pts) - 1):
            x0, y0 = pts[idx]
            x1, y1 = pts[idx + 1]
            steps = max(1, max(abs(x1 - x0), abs(y1 - y0)))
            horiz = abs(x1 - x0) > abs(y1 - y0)
            for s in range(steps + 1):
                fx = x0 + (x1 - x0) * s / steps
                fy = y0 + (y1 - y0) * s / steps
                wob = (fbm(fx * 0.25, fy * 0.25, sd, 2) - 0.5) * 3.2 * math.sin(math.pi * s / steps)
                if horiz:
                    fy += wob
                else:
                    fx += wob
                p = (int(round(fx)), int(round(fy)))
                if not px_list or px_list[-1] != p:
                    # Fecha saltos diagonais para o rio ficar contínuo (4-conexo)
                    if px_list and px_list[-1][0] != p[0] and px_list[-1][1] != p[1]:
                        px_list.append((p[0], px_list[-1][1]))
                    px_list.append(p)
        for k, (x, y) in enumerate(px_list):
            if not c.is_land(x, y) or c.get_px(x, y) == self.out:
                continue
            i = y * self.w + x
            if self.fresh[i]:
                continue
            self.fresh[i] = 1
            self.fx_ok[i] = 1
            c.buf[i] = IDX["RIVER_LITE"] if k % 5 == 2 else IDX["RIVER_MAIN"]

    # --- Relevo ---

    def _shade_ground(self, x: int, y: int) -> None:
        c = self.c
        if not c.is_land(x, y):
            return
        i = y * self.w + x
        if self.mtn[i] or self.fresh[i] or c.buf[i] == self.out:
            return
        name = PAL_NAMES[c.buf[i]]
        if name in WM_DARKEN:
            c.buf[i] = IDX[WM_DARKEN[name]]

    def peak(self, cx: int, by: int, h: int, wl: float, wr: float, pal: tuple[str, ...], snow_rows: int = 0,
             seed: int = 0, sharp: float = 1.0) -> None:
        """Um pico com silhueta própria: encostas irregulares, crista que serpenteia,
        face oeste clara, face leste em sombra, base que se desfaz no terreno."""
        c = self.c
        out, lit, mid, sh, deep = (IDX[n] for n in pal)
        snow_b, snow_s = IDX["SNOW_BRIGHT"], IDX["SNOW_BLUE"]
        hl_prev = 0
        hr_prev = 0
        drift = ((ihash(cx, by, seed) % 5) - 2) * 0.13
        for r in range(h):
            t = (r + 0.6) / h
            jl = ((ihash(r, seed, 11) % 3) - 1) * 0.6 if r > 1 else 0.0
            jr = ((ihash(r, seed, 23) % 3) - 1) * 0.6 if r > 1 else 0.0
            hl = max(hl_prev, int(round(wl * t ** sharp + jl)))
            hr = max(hr_prev, int(round(wr * t ** sharp + jr)))
            if r == 0:
                hl = hr = 0
            hl = min(hl, hl_prev + 2)
            hr = min(hr, hr_prev + 2)
            hl_prev, hr_prev = hl, hr
            y = by - h + 1 + r
            ridge = cx + int(round(drift * r + (((ihash(r // 2, seed, 37) % 3) - 1) * 0.6 if r > 2 else 0.0)))
            ridge = max(cx - hl + 1, min(cx + hr, ridge))
            last = r == h - 1
            for x in range(cx - hl, cx + hr + 1):
                if not c.is_land(x, y) or c.get_px(x, y) == self.out:
                    continue
                i = y * self.w + x
                if last and ((x + y) & 1):
                    continue
                snow_here = r < snow_rows + (ihash(x, seed, 5) & 1)
                if r == 0 or (x == cx - hl and not last):
                    col = out
                elif x == cx + hr and not last:
                    col = deep
                elif x < ridge:
                    col = lit
                    if r >= h - 2 or (r > h * 0.55 and ((x + y) & 1)) or ((x - cx) + r) % 4 == seed % 4:
                        col = mid
                    if snow_here and (r < snow_rows - 1 or col == lit):
                        col = snow_b
                else:
                    col = sh
                    if ((x - cx) - r) % 5 == seed % 5:
                        col = deep
                    # Na face de sombra a neve só cobre o alto: a rocha aparece e dá volume
                    if r < (snow_rows + 1) // 2 + (ihash(x, seed, 7) & 1):
                        col = snow_s
                c.buf[i] = col
                self.mtn[i] = 1
            if r >= h // 2:
                self._shade_ground(cx + hr + 1, y)
                if r >= h - 2:
                    self._shade_ground(cx + hr + 2, y)

    def sierra(self, pts: list[tuple[float, float]], n: int, hmin: int, hmax: int, pal: tuple[str, ...] = WM_ROCK_GREY,
              snowline: int = 99, seed: int = 0, spread: float = 1.5, sharp: float = 1.0, wide: float = 1.0) -> None:
        """Enfileira `n` picos ao longo da linha: altura maior no meio da serra, larguras
        e posições variadas. Desenhados depois de norte a sul (os da frente cobrem os de trás)."""
        seg: list[float] = []
        total = 0.0
        for k in range(len(pts) - 1):
            d = math.hypot(pts[k + 1][0] - pts[k][0], pts[k + 1][1] - pts[k][1])
            seg.append(d)
            total += d
        for k in range(n):
            u = (k + 0.5 + ((ihash(k, seed, 1) % 100) / 100.0 - 0.5) * 0.6) / n
            dist = u * total
            px, py = pts[-1]
            for s, d in enumerate(seg):
                if dist <= d or s == len(seg) - 1:
                    f = 0.0 if d < 1e-6 else min(1.0, dist / d)
                    px = pts[s][0] + (pts[s + 1][0] - pts[s][0]) * f
                    py = pts[s][1] + (pts[s + 1][1] - pts[s][1]) * f
                    break
                dist -= d
            px += ((ihash(k, seed, 2) % 100) / 100.0 - 0.5) * 2.0 * spread
            py += ((ihash(k, seed, 3) % 100) / 100.0 - 0.5) * 2.0 * spread
            env = 0.5 + 0.5 * math.sin(math.pi * u)
            hh = hmin + (hmax - hmin) * env * (0.35 + 0.65 * (ihash(k, seed, 4) % 100) / 100.0)
            hgt = max(3, int(round(hh)))
            wl = hgt * (0.50 + 0.55 * (ihash(k, seed, 5) % 100) / 100.0) * wide
            wr = hgt * (0.50 + 0.55 * (ihash(k, seed, 6) % 100) / 100.0) * wide
            shp = sharp * (0.8 + 0.5 * (ihash(k, seed, 7) % 100) / 100.0)
            self.peaks.append((int(round(py)), int(round(px)), hgt, wl, wr, pal, max(0, hgt - snowline),
                               seed * 31 + k, shp))

    def flush_peaks(self) -> None:
        for by, cx, hgt, wl, wr, pal, snow_rows, sd, shp in sorted(self.peaks, key=lambda p: (p[0], p[1])):
            self.peak(cx, by, hgt, wl, wr, pal, snow_rows, sd, shp)
        self.peaks = []

    def volcano(self, cx: int, by: int, h: int, w: int, seed: int = 0, lava: bool = True) -> None:
        """Cone truncado com cratera, fio de lava e fumaça em poucos pixels."""
        c = self.c
        tw = max(1, w // 4)
        for r in range(h):
            t = r / max(1, h - 1)
            hw = int(round(tw + (w - tw) * t ** 1.25))
            y = by - h + 1 + r
            for x in range(cx - hw, cx + hw + 1):
                if not c.is_land(x, y) or c.get_px(x, y) == self.out:
                    continue
                i = y * self.w + x
                if r == h - 1 and ((x + y) & 1):
                    continue
                if r == 0:
                    if abs(x - cx) < tw and lava:
                        col = "LAVA_CORE"
                        self.fx_ok[i] = 1
                    else:
                        col = "VOLC_DARK"
                elif x == cx - hw or x == cx + hw:
                    col = "VOLC_DARK"
                elif x < cx - hw * 0.25:
                    col = "VOLC_LIT" if ((x + r) % 4) else "VOLC_ROCK"
                elif x <= cx + hw * 0.3:
                    col = "VOLC_ROCK"
                else:
                    col = "VOLC_DARK" if ((x - r) % 3) else "VOLC_ROCK"
                if lava and 0 < r <= int(h * 0.6) and x == cx + ((ihash(r, seed, 3) % 3) - 1 if r > 1 else 0):
                    col = "LAVA_GLOW"
                    self.fx_ok[i] = 1
                c.buf[i] = IDX[col]
                self.mtn[i] = 1
            if r >= h // 2:
                self._shade_ground(cx + hw + 1, y)
        # Fumaça: sobe e deriva para leste
        top = by - h
        for k, (dx, dy, col) in enumerate([(0, 0, "MTN_LIT"), (1, -1, "CLOUD_WHITE"), (1, -2, "MTN_LIT"),
                                            (2, -3, "CLOUD_WHITE"), (3, -3, "CLOUD_WHITE"), (3, -4, "MTN_LIT")]):
            if k >= 3 + h // 3:
                break
            c.set_px(cx + dx, top + dy, col)

    def mesa(self, cx: int, by: int, hw: int, h: int, seed: int = 0) -> None:
        """Mesa de arenito: topo plano claro, paredão em estratos."""
        c = self.c
        for r in range(h):
            y = by - h + 1 + r
            w2 = hw + (1 if r >= h - 2 else 0) - (1 if r == 0 else 0)
            for x in range(cx - w2, cx + w2 + 1):
                if not c.is_land(x, y) or c.get_px(x, y) == self.out:
                    continue
                i = y * self.w + x
                if r == h - 1 and ((x + y) & 1):
                    continue
                if r == 0:
                    col = "VOLC_DARK" if abs(x - cx) == w2 else "CANYON_LITE"
                elif r == 1:
                    col = "SAND_LIGHT" if x < cx else "CANYON_LITE"
                elif x == cx - w2:
                    col = "VOLC_DARK"
                elif x < cx - w2 * 0.3:
                    col = "OCHRE_WARM" if r % 2 else "CANYON_LITE"
                else:
                    col = "CANYON_RED" if ((x + ihash(r, seed, 1)) % 3) else "CANYON_DARK"
                c.buf[i] = IDX[col]
                self.mtn[i] = 1
            if r >= 1:
                self._shade_ground(cx + w2 + 1, y)

    def crater(self, cx: int, cy: int, rx: float, ry: float, inner: str, seed: int,
               pal: tuple[str, ...] = WM_ROCK_GREY, hmin: int = 4, hmax: int = 7) -> None:
        """Anel de montanhas com um vão no meio (Grande Cratera de Paldea, Abismo Gigante)."""
        c = self.c
        n = max(8, int((rx + ry) * 1.1))

        def ring(lo: float, hi: float) -> None:
            pk = []
            for k in range(n):
                a = 2.0 * math.pi * (k + 0.5) / n
                sa = math.sin(a)
                if not (lo <= sa < hi):
                    continue
                hgt = hmin + ihash(k, seed, 1) % (hmax - hmin + 1)
                pk.append((int(round(cy + ry * sa)) + 2, int(round(cx + rx * math.cos(a))), hgt, k))
            for by, px, hgt, k in sorted(pk):
                wl = hgt * (0.45 + 0.35 * (ihash(k, seed, 2) % 100) / 100.0)
                wr = hgt * (0.45 + 0.35 * (ihash(k, seed, 3) % 100) / 100.0)
                self.peak(px, by, hgt, wl, wr, pal, max(0, hgt - 6), seed * 13 + k)

        ring(-1.01, 0.15)
        irx, iry = rx - 3.0, ry - 2.2
        for y in range(int(cy - iry - 1), int(cy + iry + 2)):
            for x in range(int(cx - irx - 1), int(cx + irx + 2)):
                dx = (x + 0.5 - cx) / irx
                dy = (y + 0.5 - cy) / iry
                q = dx * dx + dy * dy
                if q > 1.0 or not c.is_land(x, y):
                    continue
                i = y * self.w + x
                self.mtn[i] = 1
                if inner == "mist":
                    # Parede do fundo iluminada, abismo escuro e um mar de nuvens no meio
                    mq = q + (fbm(x * 0.3, y * 0.45, seed + 5, 2) - 0.5) * 0.7
                    if mq < 0.40:
                        col = "SNOW_SOFT" if dy > 0.12 and mq > 0.22 else "CLOUD_WHITE"
                    elif dy < -0.45:
                        col = "MTN_MID" if dx < 0.25 else "MTN_SHADE"
                    else:
                        col = "MTN_DEEP" if (q > 0.72 or dy < -0.2) else "MTN_OUTLINE"
                        if (ihash(x, y, seed + 9) % 9) == 0 and mq < 0.8:
                            col = "CRYSTAL"
                            self.fx_ok[i] = 1
                elif inner == "forest":
                    col = "PINE_DARK" if dy < -0.3 else ("PINE_MID" if (x + y) & 1 else "PINE_LITE")
                    if q < 0.25:
                        col = "SNOW_BRIGHT" if dx < 0 else "SNOW_SOFT"
                else:
                    col = "RIVER_DARK" if dy < -0.4 else "RIVER_MAIN"
                    self.fx_ok[i] = 1
                c.buf[i] = IDX[col]
        ring(0.15, 1.01)

    def audit_shader_rules(self) -> None:
        """Garante que só água de verdade cai na regra de ondas do shader e só lava na de pulso."""
        c = self.c
        bad: dict[str, int] = {}
        for i, cidx in enumerate(c.buf):
            rgb = PAL_RGB[cidx]
            if c.land[i]:
                if (wm_shader_water(rgb) or wm_shader_lava(rgb)) and not self.fx_ok[i]:
                    bad["terra:" + PAL_NAMES[cidx]] = bad.get("terra:" + PAL_NAMES[cidx], 0) + 1
            elif wm_shader_lava(rgb) and not self.fx_ok[i]:
                bad["mar:" + PAL_NAMES[cidx]] = bad.get("mar:" + PAL_NAMES[cidx], 0) + 1
        if bad:
            raise AssertionError(f"Cores do mapa-múndi nas regras do shader fora de água/lava: {bad}")


def _wm_landmasses(c: PixelCanvas) -> None:
    """Contornos. Os pinos (WORLD_PINS) ficam protegidos do recorte de ruído."""
    # GALAR: comprida de sul a norte; Isle of Armor a leste; Crown Tundra ao sul
    c.add_poly([
        (70, 8), (80, 10), (86, 18), (90, 28), (88, 38), (93, 48), (92, 60), (88, 70), (90, 80),
        (84, 90), (72, 93), (60, 90), (54, 80), (56, 68), (50, 58), (52, 46), (56, 36), (54, 24), (60, 14),
    ])
    c.add_ellipse(105, 49, 7, 8)
    c.add_ellipse(109, 44, 4, 4)
    c.add_poly([(46, 101), (60, 98), (78, 99), (92, 102), (97, 110), (88, 117), (70, 119), (52, 117), (44, 110)])
    c.protect_water_capsule(42, 95.5, 100, 95.5, 1.6)
    c.protect_water_capsule(95, 40, 96, 60, 1.6)
    c.add_reef_zone(104, 50, 18, 16)

    # PALDEA: quadrada e recortada, com a Grande Cratera no centro
    c.add_poly([
        (34, 134), (40, 126), (52, 124), (60, 128), (70, 124), (84, 123), (98, 126), (108, 124), (114, 132),
        (110, 142), (116, 152), (114, 164), (108, 172), (110, 180), (100, 186), (88, 184), (78, 190),
        (64, 188), (52, 190), (42, 184), (34, 178), (28, 166), (30, 154), (26, 146), (30, 140),
    ])
    c.protect_water_capsule(24, 121, 118, 121, 1.4)
    for ix, iy, rx, ry in [(21, 176, 2.5, 2), (119, 177, 3, 2), (97, 192, 3, 2)]:
        c.add_ellipse(ix, iy, rx, ry)

    # KALOS: estrela de cinco pontas
    c.add_poly([
        (166, 56), (176, 72), (198, 68), (214, 74), (203, 90), (208, 104), (202, 122), (186, 112),
        (168, 116), (150, 112), (136, 122), (134, 104), (138, 94), (120, 82), (140, 76), (154, 72),
    ])
    c.add_ellipse(186, 61, 2.5, 2)
    c.add_ellipse(193, 63, 2, 1.5)
    c.add_reef_zone(186, 62, 16, 9)
    c.protect_water_capsule(128, 124, 214, 124, 1.6)

    # UNOVA: bloco com duas baías ao sul e a península de Castelia entre elas
    c.add_poly([
        (124, 132), (138, 128), (156, 130), (176, 127), (196, 129), (212, 127), (224, 132), (228, 144),
        (224, 154), (228, 164), (220, 174), (206, 180), (198, 188), (186, 184), (172, 193), (160, 184),
        (148, 190), (134, 188), (126, 180), (122, 168), (118, 154), (122, 142),
    ])
    c.protect_water_capsule(158, 180, 156, 196, 3.2)
    c.protect_water_capsule(187, 180, 189, 196, 3.6)
    c.add_reef_zone(232, 156, 10, 14)

    # CONTINENTE CENTRAL (Orre, Holon e planícies): liga Unova a Johto/Kanto
    c.add_poly([
        (224, 134), (238, 122), (260, 114), (284, 112), (304, 118), (314, 108), (330, 104), (344, 110),
        (348, 124), (366, 128), (386, 122), (404, 116), (424, 120), (438, 130), (440, 144), (430, 152),
        (420, 158), (410, 170), (340, 170), (328, 166), (318, 156), (300, 150), (270, 148), (250, 146),
        (240, 142), (232, 140),
    ])
    c.sub_ellipse(308, 110, 5, 7)

    # JOHTO (a oeste) e o maciço do Monte Prateado na divisa
    c.add_poly([
        (328, 170), (336, 162), (350, 158), (370, 160), (390, 158), (410, 156), (420, 160), (424, 190),
        (418, 198), (404, 202), (392, 198), (380, 204), (366, 202), (352, 206), (340, 200), (332, 192),
        (326, 182),
    ])
    for ix, iy, rx, ry in [(323, 203, 2.5, 2), (328, 209, 2.5, 1.8), (319, 209, 2, 1.5)]:
        c.add_ellipse(ix, iy, rx, ry)  # Ilhas Redemoinho

    # KANTO: mesma silhueta do mapa regional (build_kanto_map), reduzida
    def kt(x: float, y: float) -> tuple[float, float]:
        return (414.0 + x * 0.225, 148.0 + y * 0.225)

    kanto_main = [
        (16, 36), (48, 30), (88, 34), (156, 30), (206, 30), (242, 24), (260, 44), (296, 32), (308, 18),
        (330, 18), (336, 40), (374, 48), (382, 86), (378, 140), (350, 152), (344, 194), (318, 198),
        (290, 196), (258, 198), (246, 182), (244, 152), (204, 152), (182, 172), (144, 172), (112, 158),
        (94, 186), (92, 218), (60, 222), (46, 198), (44, 162), (22, 156), (14, 112),
    ]
    c.add_poly([kt(x, y) for x, y in kanto_main])
    c.add_capsule(*kt(288, 34), *kt(318, 22), 2.4)
    c.add_poly([kt(x, y) for x, y in [
        (178, 228), (194, 218), (218, 204), (242, 208), (248, 226), (294, 222), (344, 214), (364, 216),
        (362, 232), (316, 236), (244, 242), (218, 246), (178, 240),
    ]])
    c.protect_water_capsule(*kt(252, 206), *kt(376, 204), 1.9)
    c.protect_water_ellipse(*kt(140, 212), 7.5, 5.0)
    c.protect_water_capsule(*kt(104, 184), *kt(146, 200), 2.6)
    c.protect_water_ellipse(*kt(276, 16), 4.0, 2.4)
    c.add_ellipse(430, 209, 9, 5.5)     # Cinnabar
    c.protect_water_capsule(424, 201, 437, 202, 1.2)
    c.add_ellipse(446, 209, 3.2, 2.4)   # Ilhas Espuma
    c.add_ellipse(453, 208, 2.8, 2.2)
    c.add_reef_zone(446, 207, 12, 8)
    c.add_reef_zone(478, 196, 20, 8)

    # HOENN: ilha larga com o mar de ilhas a leste
    c.add_poly([
        (236, 172), (244, 164), (258, 162), (272, 163), (284, 161), (292, 165), (296, 173), (292, 181),
        (296, 189), (288, 197), (278, 195), (268, 201), (256, 199), (246, 201), (238, 193), (234, 183),
    ])
    c.add_ellipse(308, 167, 5, 3)       # Mossdeep
    c.add_ellipse(305, 181, 5, 4)       # Sootopolis
    c.add_ellipse(314, 192, 5, 3.5)     # Ever Grande
    c.add_ellipse(243, 205, 3, 2)       # Dewford
    c.add_ellipse(288, 204, 2.2, 1.8)   # Pilar Celeste
    c.add_reef_zone(306, 184, 20, 20)
    c.add_reef_zone(262, 204, 26, 6)

    # SINNOH: losango com o Coronet no meio; Zona de Batalha a nordeste
    c.add_poly([
        (470, 64), (482, 62), (490, 70), (500, 74), (508, 84), (520, 90), (524, 100), (516, 108),
        (510, 120), (498, 128), (482, 132), (466, 130), (454, 124), (446, 114), (440, 104), (446, 96),
        (456, 94), (458, 84), (464, 74),
    ])
    c.add_poly([(524, 62), (536, 58), (546, 64), (548, 74), (540, 81), (528, 79), (522, 71)])
    c.protect_water_capsule(512, 80, 524, 86, 1.6)
    c.add_ellipse(438, 87, 3, 2.2)      # Ilha de Ferro
    c.add_ellipse(447, 73, 2, 1.6)      # Ilha da Lua Cheia
    c.add_ellipse(532, 99, 3, 2)        # Liga Pokémon

    # ALOLA: quatro ilhas e a plataforma Aether no meio
    c.add_ellipse(204, 216, 11, 6)
    c.add_ellipse(212, 213, 5, 4)       # Melemele
    c.add_ellipse(254, 216, 11, 7)
    c.add_ellipse(248, 221, 6, 4)       # Akala
    c.add_ellipse(274, 239, 15, 10)
    c.add_ellipse(266, 233, 8, 6)       # Ula'ula
    c.add_ellipse(200, 240, 11, 6)
    c.add_ellipse(193, 237, 5, 4)       # Poni
    c.add_ellipse(235, 226, 6.5, 3.5)   # Aether
    c.add_ellipse(185, 247, 2, 1.6)
    c.add_reef_zone(238, 229, 58, 26)

    # Terras menores, sem pino ------------------------------------------------
    # Ransei
    c.add_poly([
        (194, 26), (206, 18), (222, 22), (236, 16), (252, 20), (262, 30), (256, 42), (242, 48), (228, 44),
        (214, 50), (200, 44), (192, 36),
    ])
    # Continente frio do nordeste (Fiore / Almia)
    c.add_poly([
        (346, 22), (362, 14), (386, 18), (408, 12), (440, 14), (474, 10), (512, 14), (544, 20), (560, 32),
        (552, 44), (530, 50), (506, 46), (486, 54), (462, 48), (446, 56), (424, 54), (408, 46), (396, 54),
        (380, 48), (376, 36), (356, 34),
    ])
    c.sub_ellipse(430, 56, 5, 5)
    islets = [
        # Oblivia
        (376, 92, 6, 4), (392, 88, 5, 3), (402, 98, 6, 4), (386, 102, 4, 3),
        # Ilhas a leste (TCG / Lental)
        (562, 94, 6, 4), (571, 108, 5, 3), (536, 136, 6, 3), (549, 133, 4, 3), (512, 208, 5, 3),
        # Ilhas Laranja
        (340, 224, 5, 3), (358, 221, 6, 3), (368, 233, 5, 4), (358, 245, 6, 3), (340, 243, 5, 3), (334, 233, 4, 3),
        # Ilhas Sevii
        (432, 224, 5, 4), (450, 222, 4, 3), (442, 233, 5, 3), (457, 237, 4, 3), (434, 243, 5, 4), (449, 247, 5, 3),
        # Decolore e ilhotas do sudoeste
        (132, 206, 5, 3), (149, 214, 6, 4), (165, 207, 5, 3), (140, 223, 5, 3), (48, 207, 5, 3), (75, 211, 6, 4),
    ]
    for ix, iy, rx, ry in islets:
        c.add_ellipse(ix, iy, rx, ry)
    for zx, zy, rx, ry in [(390, 96, 24, 16), (566, 101, 16, 16), (352, 233, 28, 20), (444, 235, 24, 20),
                           (148, 214, 28, 16), (542, 135, 16, 8)]:
        c.add_reef_zone(zx, zy, rx, ry)

    for px, py in WORLD_PINS.values():
        c.protect_land_ellipse(px, py, 5, 4)


def _wm_biomes(p: WorldPainter) -> None:
    """Biomas por região. Fonte de cada escolha: notas de pesquisa do plano."""
    z = p.zone

    # Matas espontâneas: manchas de ruído em toda terra (taiga no norte frio, selva no sul quente)
    c = p.c
    for y in range(c.h):
        for x in range(c.w):
            i = y * c.w + x
            if c.land[i] and fbm(x * 0.085, y * 0.085, 7001, 3) > 0.635:
                if y < 58 and x > 340:
                    p.bio[i] = WB_TAIGA
                else:
                    p.bio[i] = WB_JUNGLE if y > 203 else WB_FOREST

    # --- GALAR ---
    p.snow(77, 22, 12, 9)                         # Circhester e Rota 10
    z(WB_GLOOM, 57, 43, 5, 5)                     # Glimwood Tangle
    z(WB_BADLAND, 54, 57, 3.5, 4)                 # Stow-on-Side
    z(WB_HIGHLAND, 64, 60, 7, 5, soft=0.3)        # Wild Area: campos secos
    z(WB_FOREST, 74, 46, 4, 3)
    z(WB_FOREST, 86, 52, 3, 4)
    z(WB_MEADOW, 70, 54, 4, 2, soft=0.3)
    z(WB_FIELDS, 72, 80, 12, 7)                   # fazendas do sul
    z(WB_GLOOM, 65, 88, 8, 3)                     # Slumbering Weald
    z(WB_JUNGLE, 104, 48, 5, 5)                   # Isle of Armor
    p.beach(105, 49, 12, 12)
    p.snow(70, 108, 30, 12, 0.2)                  # Crown Tundra inteira
    z(WB_TAIGA, 60, 114, 7, 3)
    z(WB_TAIGA, 86, 104, 4, 2)

    # --- PALDEA ---
    p.snow(82, 132, 15, 6)                        # Monte Glaseado
    z(WB_TAIGA, 72, 139, 6, 2)
    z(WB_BADLAND, 59, 131, 5, 3)                  # Trilha Socarrat
    z(WB_DESERT, 41, 153, 11, 9, 0.3)             # Deserto de Asado
    z(WB_HIGHLAND, 43, 176, 10, 6, soft=0.3)      # planalto de Alfornada
    z(WB_HIGHLAND, 57, 169, 6, 4, soft=0.4)       # olivais de Cortondo
    z(WB_FOREST, 56, 177, 4, 2)
    z(WB_MEADOW, 86, 178, 8, 4, soft=0.3)         # Província Sul
    z(WB_SUNFIELD, 97, 169, 6, 4)                 # girassóis de Artazon
    z(WB_FOREST, 100, 136, 8, 5)                  # Tagtree Thicket
    z(WB_JUNGLE, 108, 129, 4, 3)                  # bambuzal do nordeste
    z(WB_FOREST, 90, 160, 5, 4)
    z(WB_PLAZA, 72, 173, 4, 2.5, 0.15)            # Mesagoza
    p.beach(66, 189, 30, 6)
    p.beach(29, 160, 6, 14)
    p.beach(112, 160, 5, 10)

    # --- KALOS ---
    p.snow(200, 77, 10, 6)                        # Dendemille e Caverna Gelada
    p.snow(196, 111, 7, 6)                        # Snowbelle
    z(WB_TAIGA, 193, 108, 6, 4)                   # Bosque Sinuoso
    z(WB_BADLAND, 184, 82, 9, 5)                  # Badlands de Lumiose
    z(WB_FOREST, 155, 106, 8, 5)                  # Floresta de Santalune
    z(WB_FIELDS, 147, 93, 8, 5)                   # vinhedos e campos do oeste
    z(WB_MEADOW, 177, 73, 6, 3, soft=0.3)         # pastos da Rota 12
    z(WB_MEADOW, 169, 113, 5, 2, soft=0.3)
    z(WB_FOREST, 160, 66, 4, 3)
    z(WB_PLAZA, 165, 85, 6, 3.5, 0.12)            # Lumiose
    p.beach(136, 112, 8, 10)
    p.beach(126, 84, 6, 6)

    # --- UNOVA ---
    z(WB_SWAMP, 159, 136, 6, 3)                   # Charneca de Icirrus
    z(WB_DESERT, 156, 158, 8, 6, 0.3)             # Resort do Deserto
    z(WB_TAIGA, 212, 137, 9, 6)                   # mata em volta do Abismo Gigante
    z(WB_VOLCANIC, 215, 157, 6, 4)                # Montanha Reversa
    z(WB_FOREST, 206, 169, 7, 5)                  # Floresta Branca
    z(WB_FOREST, 200, 181, 6, 4)                  # Floresta Pinwheel
    z(WB_FOREST, 187, 147, 4, 3)                  # Floresta Lostlorn
    z(WB_FIELDS, 136, 180, 8, 5)                  # Rancho Floccesy
    z(WB_HIGHLAND, 132, 160, 7, 6, soft=0.4)
    z(WB_PLAZA, 172, 186, 4, 3, 0.15)             # Castelia
    p.beach(226, 152, 5, 12)                      # Undella

    # --- CONTINENTE CENTRAL ---
    z(WB_HIGHLAND, 270, 131, 32, 15, soft=0.5)    # cerrado em volta de Orre
    z(WB_DESERT, 268, 131, 22, 9, 0.3)
    z(WB_BADLAND, 286, 126, 9, 6)
    z(WB_FOREST, 243, 130, 5, 6)
    z(WB_JUNGLE, 330, 114, 11, 7)                 # Holon
    z(WB_FOREST, 368, 142, 13, 7)
    z(WB_FOREST, 408, 134, 9, 5)
    z(WB_FIELDS, 414, 148, 8, 5)
    z(WB_MEADOW, 350, 150, 7, 4, soft=0.3)
    z(WB_FOREST, 330, 150, 6, 4)
    z(WB_SWAMP, 304, 142, 5, 3)

    # --- JOHTO ---
    z(WB_FOREST, 384, 168, 9, 5)                  # mata do Lago da Fúria
    z(WB_AUTUMN, 356, 174, 4, 2.5)                  # Ecruteak
    z(WB_FOREST, 344, 195, 8, 5)                  # Bosque de Ilex
    z(WB_MEADOW, 349, 183, 4, 3, soft=0.3)        # Parque Nacional
    z(WB_FIELDS, 377, 193, 7, 4)
    z(WB_FOREST, 398, 195, 4, 3)
    p.beach(372, 204, 14, 4)

    # --- KANTO ---
    z(WB_FOREST, 431, 173, 5, 5)                  # Floresta de Viridian
    z(WB_FOREST, 440, 165, 5, 3)
    z(WB_FOREST, 484, 186, 5, 4)
    z(WB_FOREST, 464, 201, 5, 2)                  # Zona do Safári
    z(WB_HIGHLAND, 420, 166, 4, 8, soft=0.4)      # Planalto Índigo
    z(WB_MEADOW, 448, 172, 5, 3, soft=0.3)
    z(WB_PLAZA, 477, 177, 4, 2.5, 0.12)           # Saffron
    p.beach(430, 209, 12, 8)                      # Cinnabar
    z(WB_SNOW, 449, 208, 8, 4, 0.1)               # Ilhas Espuma
    p.beach(430, 196, 5, 4)
    p.beach(478, 198, 18, 5)

    # --- HOENN ---
    z(WB_VOLCANIC, 252, 172, 6, 4)                # cinzas do Monte Chaminé
    z(WB_DESERT, 261, 166, 5, 3, 0.3)             # deserto da Rota 111
    z(WB_JUNGLE, 285, 170, 8, 7)                  # floresta de Fortree
    z(WB_JUNGLE, 290, 190, 4, 4)
    z(WB_FOREST, 240, 186, 5, 5)                  # Bosque de Petalburg
    z(WB_FOREST, 255, 194, 6, 3)
    z(WB_MEADOW, 314, 192, 5, 3)                  # Ever Grande
    z(WB_JUNGLE, 308, 167, 3, 2)
    p.beach(266, 200, 22, 5)
    p.beach(308, 180, 16, 18)
    p.beach(243, 205, 4, 3)

    # --- SINNOH ---
    p.snow(478, 74, 19, 12)                       # norte nevado até Snowpoint
    z(WB_TAIGA, 468, 82, 5, 3)
    z(WB_TAIGA, 492, 80, 4, 3)
    z(WB_FOREST, 463, 92, 6, 4)                   # Floresta de Eterna
    z(WB_SWAMP, 498, 121, 6, 4)                   # Grande Pântano
    z(WB_FIELDS, 499, 102, 6, 4)                  # fazendas de Solaceon
    z(WB_FOREST, 510, 104, 3, 3)
    z(WB_FOREST, 452, 118, 4, 3)
    z(WB_MEADOW, 486, 126, 5, 2, soft=0.3)
    z(WB_VOLCANIC, 536, 68, 7, 5)                 # Monte Stark
    z(WB_JUNGLE, 530, 76, 5, 3)
    z(WB_HIGHLAND, 438, 87, 4, 3, 0.1)
    p.beach(470, 130, 14, 4)
    p.beach(520, 102, 4, 6)

    # --- ALOLA ---
    for cx, cy, rx, ry in [(206, 216, 16, 9), (253, 217, 14, 10), (273, 238, 18, 13), (199, 240, 15, 9)]:
        p.beach(cx, cy, rx, ry)
    z(WB_JUNGLE, 200, 215, 5, 3)
    z(WB_MEADOW, 210, 213, 3, 2)
    z(WB_JUNGLE, 248, 219, 5, 3)                  # Selva Exuberante
    z(WB_VOLCANIC, 258, 214, 5, 3)                # Vulcão Wela
    p.snow(270, 232, 5, 3)                        # Monte Lanakila
    z(WB_DESERT, 282, 243, 6, 3, 0.3)             # Deserto Haina
    z(WB_MEADOW, 263, 241, 4, 3, soft=0.3)        # Jardim de Malie
    z(WB_JUNGLE, 275, 247, 5, 2)
    z(WB_BADLAND, 198, 239, 7, 4)                 # Cânion de Poni
    z(WB_MEADOW, 208, 242, 3, 2)
    z(WB_PLAZA, 235, 226, 8, 5, 0.05)             # plataforma Aether

    # --- Terras menores ---
    z(WB_FOREST, 206, 30, 7, 5)                   # Ransei
    z(WB_FIELDS, 247, 35, 6, 4)
    z(WB_AUTUMN, 232, 41, 4, 3)
    p.snow(382, 20, 20, 7)                        # continente frio: neve em manchas, não em faixa
    p.snow(432, 22, 28, 13)
    p.snow(482, 17, 26, 9)
    p.snow(526, 24, 20, 8)
    z(WB_TAIGA, 400, 40, 14, 6)
    z(WB_TAIGA, 470, 42, 12, 5)
    z(WB_TAIGA, 362, 26, 8, 4)
    z(WB_FOREST, 532, 42, 9, 4)
    for cx, cy in [(376, 92), (392, 88), (402, 98), (358, 221), (368, 233), (340, 243), (149, 214), (75, 211),
                   (536, 136), (442, 233), (434, 243)]:
        z(WB_JUNGLE, cx, cy, 3.5, 2)
    for cx, cy in [(562, 94), (571, 108), (512, 208), (132, 206), (48, 207)]:
        z(WB_FOREST, cx, cy, 3.5, 2)
    for cx, cy, rx, ry in [(390, 96, 26, 16), (352, 233, 28, 20), (444, 235, 24, 20), (148, 214, 28, 16),
                           (60, 209, 26, 8), (542, 135, 16, 8), (566, 101, 16, 16)]:
        p.beach(cx, cy, rx, ry, thin=True)


def _wm_water_and_relief(p: WorldPainter) -> None:
    rg = p.sierra
    grey, brown, green = WM_ROCK_GREY, WM_ROCK_BROWN, WM_ROCK_GREEN

    # --- Lagos e rios ---
    p.lake(64, 50, 5, 3)                          # Galar: lagos da Wild Area
    p.lake(82, 43, 4, 2)
    p.lake(80, 85, 3, 1.6)
    p.lake(84, 113, 4, 2, frozen=True)            # Crown Tundra
    p.lake(46, 136, 8, 5)                         # Paldea: Lago Casseroya
    p.river([(38, 137), (31, 139)])
    p.river([(92, 139), (101, 145), (112, 147)])
    p.river([(170, 71), (174, 84), (180, 94), (184, 104), (187, 114)])   # Kalos
    p.river([(150, 131), (146, 146), (150, 162), (157, 177)])           # Unova: dois rios
    p.river([(194, 130), (200, 146), (194, 162), (188, 177)])
    p.lake(256, 135, 3, 2)                        # oásis de Orre
    p.lake(390, 143, 6, 3)
    p.river([(392, 140), (396, 130), (392, 121)])
    p.lake(384, 167, 5, 3)                        # Johto: Lago da Fúria
    p.river([(384, 170), (382, 180), (386, 192), (384, 203)])
    p.river([(405, 192), (404, 201)])
    p.river([(474, 156), (472, 164), (476, 171)])                       # Kanto: rio de Cerulean
    p.river([(286, 163), (283, 176), (287, 188), (284, 197)])           # Hoenn: Rota 119
    p.lake(466, 76, 3, 2, frozen=True)            # Sinnoh: Acuity, Verity e Valor
    p.lake(451, 110, 3.2, 2.2)
    p.lake(506, 111, 3.2, 2.2)
    p.river([(490, 100), (498, 107), (503, 110)])
    p.lake(216, 38, 3, 2)                         # Ransei
    p.lake(444, 40, 5, 3, frozen=True)            # continente frio
    p.lake(266, 245, 2, 1.4)

    # --- Cordilheiras ---
    # Galar
    rg([(60, 25), (72, 21), (84, 26), (89, 35)], 7, 5, 10, grey, 3, seed=11)
    rg([(57, 71), (66, 67)], 3, 4, 6, grey, seed=12)
    rg([(104, 47), (108, 50)], 2, 5, 7, green, seed=13)
    rg([(52, 109), (64, 104), (78, 106), (91, 109)], 7, 5, 10, grey, 4, seed=14, spread=2.2)
    # Paldea
    rg([(66, 134), (78, 130), (92, 133), (101, 137)], 8, 6, 12, grey, 4, seed=21)
    rg([(54, 146), (56, 159)], 3, 4, 6, brown, seed=22)
    rg([(37, 175), (48, 181)], 3, 4, 6, brown, seed=23, wide=1.2)
    rg([(96, 149), (104, 157)], 3, 4, 6, grey, seed=24)
    # Kalos
    rg([(189, 75), (199, 73), (208, 79)], 5, 5, 9, grey, 3, seed=31)
    rg([(192, 89), (202, 96), (203, 104)], 5, 5, 9, grey, 6, seed=32)
    rg([(130, 81), (143, 78), (154, 75)], 5, 4, 7, grey, seed=33)
    # Unova
    rg([(126, 139), (136, 135), (147, 137)], 5, 5, 9, grey, 5, seed=41)
    rg([(124, 151), (128, 161)], 3, 4, 6, grey, seed=42)
    rg([(180, 131), (188, 133)], 2, 4, 5, green, seed=43)
    # Continente central
    rg([(350, 133), (374, 128), (400, 128), (430, 137)], 10, 4, 9, grey, 7, seed=51)
    rg([(326, 111), (336, 116)], 3, 5, 8, green, seed=52)
    rg([(300, 124), (308, 134)], 3, 4, 7, brown, seed=53)
    # Johto / divisa
    rg([(334, 167), (352, 162), (372, 163), (396, 161), (414, 159)], 9, 4, 7, green, seed=61)
    rg([(366, 176), (376, 174)], 2, 5, 6, grey, seed=62)
    rg([(392, 172), (397, 182)], 3, 5, 8, grey, 6, seed=63)
    rg([(402, 180), (410, 190)], 4, 7, 13, grey, 6, seed=64, spread=2.0)   # Monte Prateado
    # Kanto
    rg([(434, 160), (450, 159), (466, 160)], 6, 4, 7, grey, seed=71)       # Monte Lua
    rg([(420, 162), (421, 178)], 4, 4, 7, grey, seed=72)                   # Estrada Vitória
    rg([(492, 162), (495, 171)], 3, 4, 6, grey, seed=73)                   # Túnel de Pedra
    # Hoenn
    rg([(239, 178), (243, 170), (248, 166)], 4, 4, 7, grey, seed=81)        # Cachoeira do Meteoro
    rg([(292, 184), (293, 185)], 1, 6, 6, grey, seed=82)                   # Monte Pyre
    # Sinnoh: o Coronet corta a região de norte a sul
    rg([(477, 71), (481, 83), (486, 96), (485, 110), (481, 124)], 11, 6, 14, grey, 4, seed=91)
    rg([(511, 94), (516, 98)], 2, 4, 5, grey, seed=92)
    rg([(437, 87), (439, 88)], 1, 4, 4, brown, seed=93)
    # Alola
    rg([(207, 215), (209, 216)], 1, 5, 5, green, seed=101)                 # Colina Dez Quilates
    rg([(267, 235), (274, 232)], 3, 8, 11, grey, 4, seed=102, spread=1.0)  # Lanakila
    rg([(283, 235), (284, 236)], 1, 6, 6, grey, seed=103)                  # Hokulani
    rg([(193, 239), (203, 239)], 4, 4, 7, brown, seed=104)                 # Cânion de Poni
    # Terras menores
    rg([(224, 27), (240, 35)], 4, 5, 8, grey, 6, seed=111)
    rg([(370, 27), (390, 20), (410, 25)], 5, 5, 9, grey, 4, seed=112, spread=2.0)
    rg([(428, 30), (446, 21), (466, 25), (480, 34)], 7, 6, 12, grey, 4, seed=116, spread=2.5)
    rg([(498, 21), (516, 26), (532, 23), (546, 31)], 6, 5, 9, grey, 4, seed=117, spread=2.0)
    rg([(402, 98), (403, 99)], 1, 4, 4, green, seed=113)
    rg([(562, 94), (563, 95)], 1, 4, 4, grey, seed=114)
    rg([(358, 221), (359, 222)], 1, 4, 4, green, seed=115)
    p.flush_peaks()

    # --- Mesas, vulcões e crateras (peças únicas) ---
    p.mesa(54, 58, 2, 4, 1)                       # Stow-on-Side
    p.mesa(183, 83, 3, 4, 2)                      # Badlands de Lumiose
    p.mesa(190, 85, 2, 3, 3)
    p.mesa(262, 128, 4, 5, 4)                     # Orre
    p.mesa(276, 126, 3, 4, 5)
    p.mesa(284, 134, 3, 4, 6)
    p.mesa(250, 132, 2, 3, 7)
    p.volcano(252, 173, 8, 7, 1)                  # Monte Chaminé
    p.volcano(430, 210, 6, 4, 2)                  # Cinnabar
    p.volcano(536, 69, 8, 7, 3)                   # Monte Stark
    p.volcano(258, 215, 6, 5, 4)                  # Vulcão Wela
    p.volcano(216, 158, 6, 5, 5)                  # Montanha Reversa
    p.volcano(291, 121, 6, 5, 6, lava=False)      # Monte Batalha (Orre)
    p.volcano(432, 225, 4, 2, 7)                  # Monte Brasa (Sevii)
    p.crater(72, 150, 12, 8, "mist", 771, hmin=4, hmax=6)         # Grande Cratera de Paldea
    p.crater(212, 137, 7, 5, "forest", 772, hmin=3, hmax=5)   # Abismo Gigante
    # Sootopolis: anel de rocha branca com o lago dentro
    c = p.c
    for y in range(177, 186):
        for x in range(299, 312):
            if not c.is_land(x, y) or c.get_px(x, y) == p.out:
                continue
            dx = (x + 0.5 - 305) / 5.0
            dy = (y + 0.5 - 181) / 4.0
            q = dx * dx + dy * dy
            i = y * c.w + x
            if q < 0.22:
                c.buf[i] = IDX["RIVER_MAIN"] if dy > -0.1 else IDX["RIVER_DARK"]
                p.fx_ok[i] = 1
            elif q < 0.95:
                c.buf[i] = IDX["CLOUD_WHITE"] if dx + dy < -0.1 else (IDX["SNOW_SOFT"] if dx + dy < 0.6 else IDX["STONE_GREY"])


def _wm_landmarks(p: WorldPainter) -> None:
    c = p.c
    lm = WM_LANDMARK_CMAP

    def put(cx: int, cy: int, rows: list[str]) -> None:
        c.stamp(cx, cy, rows, lm, land_only=False, skip_outline=False)

    put(165, 81, WM_PRISM_TOWER)                  # Torre Prisma (Lumiose)
    put(166, 63, WM_TOWER)                        # Torre da Maestria (Shalour)
    put(172, 185, WM_SKYLINE)                     # Castelia
    put(160, 131, WM_TOWER)                       # Torre Dragonspiral
    put(356, 169, WM_PAGODA)                      # Torre do Sino (Ecruteak)
    put(331, 178, WM_LIGHTHOUSE)                  # Farol de Olivine
    put(477, 175, WM_TOWER)                       # Silph (Saffron)
    put(494, 177, WM_TOWER)                       # Torre Pokémon (Lavender)
    put(423, 161, WM_CASTLE)                      # Planalto Índigo
    put(70, 39, WM_CASTLE)                        # Hammerlocke
    put(74, 13, WM_SKYLINE[2:])                   # Wyndon
    put(100, 55, WM_TOWER)                        # Torre dos Dois Punhos
    put(81, 186, WM_LIGHTHOUSE)                   # farol do Caminho Poco
    put(521, 101, WM_LIGHTHOUSE)                  # Farol Vista (Sunyshore)
    put(532, 98, WM_TOWER)                        # Liga de Sinnoh
    put(288, 203, WM_TOWER)                       # Pilar Celeste
    put(308, 166, WM_DOME)                        # Centro Espacial de Mossdeep
    put(284, 233, WM_DOME)                        # Observatório Hokulani
    put(235, 226, WM_AETHER)                      # Paraíso Aether
    # Ponte Skyarrow: fio claro sobre a baía, com pilares
    for k in range(13):
        x = 177 + k
        y = 186 - (k // 5)
        if not c.is_land(x, y):
            c.set_px(x, y, "WALL_CREAM")
            if k % 4 == 1:
                c.set_px(x, y + 1, "STONE_DARK")
    # Pedras: Geosenge (Kalos), Ruínas de Alph (Johto), Templo de Snowpoint (Sinnoh)
    for sx, sy in [(141, 88), (144, 90), (139, 91), (371, 186), (374, 187), (482, 67), (484, 67)]:
        if c.is_land(sx, sy):
            c.set_px(sx, sy, "STONE_GREY")
            c.set_px(sx, sy + 1, "STONE_DARK")
    # Árvore Dyna (Crown Tundra)
    for dx, dy, col in [(0, 0, "FLOWER_PINK"), (1, 0, "FLOWER_PINK"), (0, -1, "FLOWER_PINK"), (0, 1, "VOLC_ROCK")]:
        c.set_px(70 + dx, 115 + dy, col)


def _wm_sea_details(p: WorldPainter, d_land: list[int]) -> None:
    c = p.c
    lm = WM_LANDMARK_CMAP
    # Redemoinhos das Ilhas Redemoinho
    for wx, wy in [(318, 202), (325, 214)]:
        c.stamp(wx, wy, WM_WHIRLPOOL, lm, land_only=False, skip_outline=False)
    # Pacifidlog: casinhas flutuantes
    for dx, dy in [(0, 0), (3, 1), (1, 3), (5, 3)]:
        if not c.is_land(297 + dx, 200 + dy):
            c.set_px(297 + dx, 200 + dy, "WALL_CREAM")
            c.set_px(297 + dx, 201 + dy, "STONE_DARK")
    # Banquisa no mar do norte: placas de gelo de formas diferentes
    for k in range(46):
        fx = 300 + ihash(k, 1, 8801) % 300
        fy = 3 + ihash(k, 2, 8801) % 9
        if fx > 520:
            fy += 10 + ihash(k, 5, 8801) % 30
        fw = 1 + ihash(k, 3, 8801) % 4
        if d_land[fy * c.w + fx] < 7:
            continue
        for dx in range(-fw, fw + 1):
            top = (ihash(k, dx, 8803) % 2) if abs(dx) < fw else 1
            for dy in range(top, 2 + (1 if abs(dx) < fw - 1 else 0)):
                x, y = fx + dx, fy + dy
                if c.in_bounds(x, y) and not c.is_land(x, y) and d_land[y * c.w + x] >= 5:
                    c.set_px(x, y, "SNOW_BRIGHT" if dy <= 1 else "SNOW_BLUE")


def build_world_map() -> PixelCanvas:
    W, H = 616, 256
    c = PixelCanvas(W, H)

    # 1. Contornos e recorte orgânico da costa
    _wm_landmasses(c)
    c.roughen_coast(seed=404, scale=0.16)

    # 2. Oceano em camadas, espuma e contorno de 1 px
    d_land, d_water = c.paint_ocean_and_coast(wave_seed=77)

    # 3. Biomas, água doce, relevo e marcos (sem estradas nem pontos de cidade)
    p = WorldPainter(c, d_water)
    _wm_biomes(p)
    p.paint_terrain()
    _wm_water_and_relief(p)
    _wm_landmarks(p)
    _wm_sea_details(p, d_land)

    # 4. Nuvens discretas no mar aberto e rosa dos ventos
    for cx, cy in [(22, 24), (294, 84), (30, 234)]:
        c.stamp(cx, cy, CLOUD_PUFF, WM_WORLD_CLOUD_CMAP, land_only=False, skip_outline=False)
    c.stamp(575, 221, COMPASS_WORLD, WM_COMPASS_CMAP, land_only=False, skip_outline=False)
    n_glyph = ["k...k", "kk..k", "k.k.k", "k..kk", "k...k"]
    for dy in range(5):
        for dx in range(5):
            if n_glyph[dy][dx] == "k":
                for bx, by in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                    c.set_px(573 + dx + bx, 200 + dy + by, "TOWN_INK")
    for dy in range(5):
        for dx in range(5):
            if n_glyph[dy][dx] == "k":
                c.set_px(573 + dx, 200 + dy, "GOLD_LIGHT")

    p.audit_shader_rules()
    return c


# ---------------------------------------------------------------------------
# GERADOR 2: MAPA DE KANTO (400x280 arte -> 800x560 em 2x)
# Plano: docs/plans/2026-12-11-mapa-kanto.md. Mesmas técnicas do mapa-múndi
# (WorldPainter: biomas por zona, serras procedurais, litoral, auditoria do
# shader), mais uma malha de estradas em curva, cidades com cor própria e
# marcos. Os pontos dos locais vêm de data/regions.json (pos / 2); a malha
# também gera data/map_trails.json (caminho pela estrada entre cada local e os
# que ele exige), que a tela usa para acender a estrada do local escolhido.
# ---------------------------------------------------------------------------

REGIONS_JSON = ROOT / "data" / "regions.json"
TRAILS_JSON = ROOT / "data" / "map_trails.json"

# Nós da malha que não são locais (px de arte). Os locais entram pelo id.
KT_NODES = {
    "pallet": (78, 208),
    "r22": (50, 169),
    "vr_south": (43, 100),
    "vr_north": (37, 64),
    "moon_w": (146, 59),
    "moon_e": (178, 59),
    "nugget_s": (276, 51),
    "nugget_n": (276, 31),
    "bill": (326, 23),
    "rt_north": (328, 70),
    "rt_south": (349, 106),
    "r12_shore": (355, 151),
    "r12_land": (354, 180),
    "j12": (351, 187),
    "r13": (354, 216),
    "cyc_n": (150, 175),
    "cyc_s": (178, 238),
    "seafoam": (150, 262),
}

# Malha: (de, para, tipo, pontos de controle no meio). Tipos: dirt (trilha de terra), plank (passarela de
# madeira sobre a água), cycle (ponte da Rota de Bicicleta), sea (rota de mar: pontilhado na água, trilha na
# areia) e tunnel (por dentro da montanha: não aparece; só as bocas).
KT_EDGES = [
    ("pallet", "viridian_gym", "dirt", [(76, 197), (80, 184)]),                       # Rota 1
    ("viridian_gym", "viridian_forest", "dirt", [(81, 154), (75, 138), (79, 126)]),  # Rota 2
    ("viridian_forest", "pewter_gym", "dirt", [(81, 100), (75, 82)]),
    ("viridian_gym", "r22", "dirt", [(64, 172)]),                                    # Rota 22
    ("r22", "vr_south", "dirt", [(43, 152), (47, 126)]),                             # Rota 23
    ("vr_south", "vr_north", "tunnel", []),                                          # Estrada Vitória
    ("vr_north", "elite_four", "dirt", [(35, 56)]),
    ("pewter_gym", "moon_w", "dirt", [(100, 64), (124, 57)]),                        # Rota 3
    ("moon_w", "mt_moon", "tunnel", []),
    ("mt_moon", "moon_e", "tunnel", []),
    ("moon_e", "cerulean_gym", "dirt", [(198, 64), (224, 71), (252, 73)]),           # Rota 4
    ("cerulean_gym", "nugget_s", "dirt", [(278, 60)]),                               # Rota 24
    ("nugget_s", "nugget_n", "plank", []),                                           # Ponte Pepita
    ("nugget_n", "bill", "dirt", [(284, 25), (306, 24)]),                            # Rota 25
    ("nugget_s", "cerulean_cave", "sea", [(266, 44), (250, 42), (238, 40)]),         # travessia até a caverna
    ("cerulean_gym", "saffron_gym", "dirt", [(273, 86), (279, 105)]),                # Rota 5
    ("saffron_gym", "vermilion_gym", "dirt", [(279, 146), (273, 166)]),              # Rota 6
    ("saffron_gym", "celadon_gym", "dirt", [(250, 123), (226, 119), (206, 124)]),    # Rota 7
    ("saffron_gym", "pokemon_tower", "dirt", [(300, 127), (328, 130)]),              # Rota 8
    ("cerulean_gym", "rt_north", "dirt", [(296, 66), (314, 69)]),                    # Rota 9
    ("rt_north", "rt_south", "tunnel", []),                                          # Túnel de Pedra
    ("rt_south", "pokemon_tower", "dirt", [(353, 115)]),                             # Rota 10
    ("celadon_gym", "rocket_hideout", "dirt", [(173, 128), (163, 138)]),
    ("rocket_hideout", "cyc_n", "dirt", [(152, 163)]),                               # Rota 16
    ("cyc_n", "cyc_s", "cycle", [(140, 190), (137, 210), (147, 229), (164, 238)]),   # Rota 17
    ("cyc_s", "fuchsia_gym", "dirt", [(198, 239)]),                                  # Rota 18
    ("vermilion_gym", "j12", "dirt", [(298, 190), (320, 187), (338, 189)]),          # Rota 11
    ("pokemon_tower", "r12_shore", "dirt", [(357, 140)]),                            # Rota 12
    ("r12_shore", "r12_land", "plank", [(357, 166)]),
    ("r12_land", "j12", "dirt", []),
    ("j12", "r13", "dirt", [(356, 201)]),
    ("r13", "fuchsia_gym", "dirt", [(332, 223), (302, 228), (270, 234), (244, 236)]),  # Rotas 13 a 15
    ("fuchsia_gym", "seafoam", "sea", [(221, 250), (204, 264), (176, 265)]),         # Rotas 19 e 20
    ("seafoam", "cinnabar_gym", "sea", [(128, 263), (108, 257)]),
    ("cinnabar_gym", "pallet", "sea", [(82, 238), (79, 226)]),                       # Rota 21
]

KT_CMAP = {
    "k": "TOWN_INK", "w": "WALL_CREAM", "g": "STONE_GREY", "d": "STONE_DARK", "r": "ROOF_RED", "R": "ROOF_RED_LT",
    "y": "GOLD_LIGHT", "o": "GOLD_SAFE", "p": "ROOF_LILAC", "P": "ROOF_PLUM", "s": "ROOF_SLATE", "S": "ROOF_SLATE_DK",
    "W": "CLOUD_WHITE", "l": "MTN_LIT", "m": "MTN_MID", "M": "MTN_OUTLINE", "b": "PLANK_LITE", "B": "PLANK_DARK",
    "f": "FOAM_WHITE", "c": "SNOW_SOFT",
}

KT_CAVE_MOUTH = [
    ".lll.",
    "lMkMl",
    "lkkkl",
]
KT_POKEMON_TOWER = [
    "...y...",
    "..kpk..",
    "..kPk..",
    ".kpppk.",
    ".kpkPk.",
    ".kpPPk.",
    "kpppppk",
    "kpkPkPk",
    "kpPPPPk",
    "kpkPkPk",
    "kPPkPPk",
]
KT_MUSEUM = [
    "....kkkkk....",
    "..kkgggggkk..",
    "kkgggggggggkk",
    "kwwwwwwwwwwwk",
    "kwdwdwkwdwdwk",
    "kwdwdwkwdwdwk",
]
KT_LEAGUE = [
    "......kyk......",
    ".....krRrk.....",
    "..kkkrRRRrkkk..",
    ".krRRRRRRRRRrk.",
    "krrrrrrrrrrrrrk",
    "kwwdwwwywwwdwwk",
    "kwwdwwkkkwwdwwk",
    "kgggggkkkgggggk",
]
KT_POWER_PLANT = [
    ".d...d.....",
    ".g...g..kk.",
    "kgkkkgkkSsk",
    "kssssssssSk",
    "kgygggygggk",
    "kgggkkgggdk",
]
KT_SHIP = [
    "......kk..kk.....",
    ".....krk..krk....",
    "...kkkwkkkkwkkk..",
    "..kwwdwdwdwdwwwk.",
    "kkwwwwwwwwwwwwwkk",
    "krrrrrrrrrrrrrrk.",
    ".kkkkkkkkkkkkkk..",
]
KT_SAILBOAT = [
    "..k..",
    ".kWk.",
    ".kWWk",
    "kbbbk",
    ".kkk.",
]

# Telhados por cidade (cor da cidade nos jogos): (claro, base)
KT_ROOFS = {
    "pallet": ("ROOF_RED_LT", "ROOF_RED"),
    "viridian": ("ROOF_GREEN_LT", "ROOF_GREEN"),
    "pewter": ("MTN_LIT", "STONE_GREY"),
    "cerulean": ("ROOF_SLATE", "ROOF_SLATE_DK"),
    "vermilion": ("ROOF_ORANGE", "ROOF_ORANGE_DK"),
    "lavender": ("ROOF_LILAC", "ROOF_PLUM"),
    "celadon": ("ROOF_MINT", "ROOF_MINT_DK"),
    "fuchsia": ("FLOWER_PINK", "ROOF_PINK_DK"),
    "saffron": ("GOLD_LIGHT", "GOLD_SAFE"),
    "cinnabar": ("ROOF_RED_LT", "ROOF_RED"),
    "dark": ("STONE_DARK", "MTN_OUTLINE"),
}


def load_region_sites(region_id: str) -> tuple[dict[str, tuple[int, int]], dict[str, list[str]]]:
    """Pontos dos locais em px de arte (pos / 2) e os locais que cada um exige, de data/regions.json."""
    data = json.loads(REGIONS_JSON.read_text(encoding="utf-8"))
    region = next(r for r in data["regions"] if r["id"] == region_id)
    # Local secreto (requires.keys) não entra: sem estrada nem clareira, para o mapa não o entregar antes da hora.
    open_sites = [s for s in region["sites"] if not s["requires"].get("keys")]
    pos = {s["id"]: (int(s["pos"][0]) // 2, int(s["pos"][1]) // 2) for s in open_sites}
    req = {s["id"]: [str(x) for x in s["requires"]["sites"]] for s in open_sites}
    return pos, req


def smooth_path(pts: list[tuple[float, float]], step: float = 0.5) -> list[tuple[float, float]]:
    """Curva Catmull-Rom pelos pontos de controle, amostrada a cada ~`step` px."""
    if len(pts) < 2:
        return list(pts)
    ext = [pts[0]] + list(pts) + [pts[-1]]
    out: list[tuple[float, float]] = []
    for k in range(1, len(ext) - 2):
        p0, p1, p2, p3 = ext[k - 1], ext[k], ext[k + 1], ext[k + 2]
        n = max(2, int(math.hypot(p2[0] - p1[0], p2[1] - p1[1]) / step))
        for s in range(n):
            t = s / n
            t2, t3 = t * t, t * t * t
            out.append(tuple(
                0.5 * (2.0 * p1[a] + (p2[a] - p0[a]) * t + (2.0 * p0[a] - 5.0 * p1[a] + 4.0 * p2[a] - p3[a]) * t2
                       + (3.0 * p1[a] - p0[a] - 3.0 * p2[a] + p3[a]) * t3)
                for a in (0, 1)
            ))
    out.append((float(pts[-1][0]), float(pts[-1][1])))
    return out


class KantoRoads:
    """Malha de estradas de Kanto: curvas, pixels de cada trecho, desenho por tipo e o grafo das trilhas."""

    def __init__(self, sites: dict[str, tuple[int, int]], nodes: dict | None = None, edges: list | None = None) -> None:
        self.nodes: dict[str, tuple[int, int]] = dict(KT_NODES if nodes is None else nodes)
        self.nodes.update(sites)
        self.edges: list[tuple[str, str, str, list[tuple[float, float]]]] = []
        for a, b, kind, mid in (KT_EDGES if edges is None else edges):
            ctrl = [self.nodes[a]] + list(mid) + [self.nodes[b]]
            self.edges.append((a, b, kind, smooth_path(ctrl)))

    @staticmethod
    def pixels(dense: list[tuple[float, float]]) -> list[tuple[int, int]]:
        """Pincel 2×2 ao longo da curva (2 px de largura, na ordem do caminho, sem repetir)."""
        seen: set[tuple[int, int]] = set()
        out: list[tuple[int, int]] = []
        for fx, fy in dense:
            bx, by = int(round(fx - 0.5)), int(round(fy - 0.5))
            for q in ((bx, by), (bx + 1, by), (bx, by + 1), (bx + 1, by + 1)):
                if q not in seen:
                    seen.add(q)
                    out.append(q)
        return out

    def carve(self, p: WorldPainter) -> None:
        """Abre a mata 1 px em volta das trilhas (antes de pintar o terreno)."""
        for _, _, kind, dense in self.edges:
            if kind == "tunnel":
                continue
            for x, y in self.pixels(dense):
                for dy in (-1, 0, 1):
                    for dx in (-1, 0, 1):
                        if p.c.is_land(x + dx, y + dy) and p.bio[(y + dy) * p.w + x + dx] in WM_CANOPY:
                            p.bio[(y + dy) * p.w + x + dx] = WB_GRASS

    def draw(self, p: WorldPainter) -> None:
        for _, _, kind, dense in self.edges:
            if kind in ("dirt", "sea"):
                self._draw_dirt(p, dense)
        for _, _, kind, dense in self.edges:
            if kind == "sea":
                self._draw_sea(p, dense)
            elif kind == "plank":
                self._draw_deck(p, dense, "PLANK_LITE", "PLANK_DARK", "BRIDGE_RAIL", 3)
            elif kind == "cycle":
                self._draw_deck(p, dense, "WALL_CREAM", "STONE_GREY", "STONE_DARK", 5)

    def _draw_dirt(self, p: WorldPainter, dense: list[tuple[float, float]]) -> None:
        """Trilha de terra de 2 px: claro em cima, sombra embaixo/à direita; some dentro da montanha (túnel) e
        vira pinguela onde cruza um riacho."""
        c = p.c
        px = [q for q in self.pixels(dense) if c.is_land(q[0], q[1]) and c.get_px(q[0], q[1]) != p.out
              and not p.mtn[q[1] * p.w + q[0]]]
        road = set(px)
        for x, y in px:
            i = y * p.w + x
            if p.fresh[i]:
                c.buf[i] = IDX["PLANK_LITE"] if (x + y) & 1 else IDX["PLANK_DARK"]
                p.fx_ok[i] = 0
                continue
            edge = (x, y + 1) not in road or ((x + 1, y) not in road and (x, y - 1) in road)
            c.buf[i] = IDX["PATH_SHADE"] if edge else IDX["PATH_LITE"]
        for x, y in px:
            if (x, y + 1) not in road:
                p._shade_ground(x, y + 1)

    def _draw_sea(self, p: WorldPainter, dense: list[tuple[float, float]]) -> None:
        """Rota de mar: tracinhos claros com sombra, só sobre a água."""
        c = p.c
        dist = 0.0
        last = dense[0]
        done: set[tuple[int, int]] = set()
        for fx, fy in dense:
            dist += math.hypot(fx - last[0], fy - last[1])
            last = (fx, fy)
            x, y = int(round(fx)), int(round(fy))
            if (dist % 6.0) >= 2.6 or (x, y) in done or not c.in_bounds(x, y) or c.is_land(x, y):
                continue
            done.add((x, y))
            if c.in_bounds(x, y + 1) and not c.is_land(x, y + 1) and (x, y + 1) not in done:
                c.set_px(x, y + 1, "SEA_DOT_SHADE")
            c.set_px(x, y, "SEA_DOT")

    def _draw_deck(self, p: WorldPainter, dense: list[tuple[float, float]], lite: str, mark: str, rail: str,
                   every: int) -> None:
        """Ponte: tabuleiro de 2 px com marcas regulares, guarda-corpo de 1 px e sombra na água."""
        c = p.c
        px = self.pixels(dense)
        deck = set(px)
        for x, y in px:
            for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                q = (x + dx, y + dy)
                if q not in deck and c.in_bounds(q[0], q[1]) and not c.is_land(q[0], q[1]):
                    c.set_px(q[0], q[1], rail)
                    if dy == 1 and c.in_bounds(q[0], q[1] + 1) and not c.is_land(q[0], q[1] + 1) and (q[0], q[1] + 1) not in deck:
                        c.set_px(q[0], q[1] + 1, "SEA_DOT_SHADE")
        for k, (x, y) in enumerate(px):
            if c.in_bounds(x, y):
                c.set_px(x, y, mark if (k // 4) % every == 0 and (k % 4) < 2 else lite)

    def trails(self, requires: dict[str, list[str]]) -> dict[str, dict[str, list[int]]]:
        """Para cada local, o caminho pela malha desde cada local exigido: lista plana [x0, y0, x1, y1, ...] em px
        do quadro 2× (o de `pos` em data/regions.json)."""
        adj: dict[str, list[tuple[str, float, list[tuple[float, float]]]]] = {}
        for a, b, _, dense in self.edges:
            length = sum(math.hypot(dense[k + 1][0] - dense[k][0], dense[k + 1][1] - dense[k][1])
                         for k in range(len(dense) - 1))
            adj.setdefault(a, []).append((b, length, dense))
            adj.setdefault(b, []).append((a, length, dense[::-1]))
        out: dict[str, dict[str, list[int]]] = {}
        for site in sorted(requires):
            for need in requires[site]:
                best: dict[str, float] = {need: 0.0}
                prev: dict[str, tuple[str, list[tuple[float, float]]]] = {}
                todo = [need]
                while todo:
                    todo.sort(key=lambda n: (best[n], n))
                    cur = todo.pop(0)
                    for nxt, length, dense in adj.get(cur, []):
                        d = best[cur] + length
                        if d < best.get(nxt, 1e18) - 1e-9:
                            best[nxt] = d
                            prev[nxt] = (cur, dense)
                            if nxt not in todo:
                                todo.append(nxt)
                if site not in prev:
                    raise AssertionError(f"Sem estrada entre {need} e {site}")
                chain: list[list[tuple[float, float]]] = []
                cur = site
                while cur != need:
                    cur, dense = prev[cur]
                    chain.append(dense)
                flat: list[int] = []
                for dense in reversed(chain):
                    for k in range(0, len(dense), 6):
                        flat += [int(round(dense[k][0] * 2.0)), int(round(dense[k][1] * 2.0))]
                end = self.nodes[site]
                flat += [end[0] * 2, end[1] * 2]
                out.setdefault(site, {})[need] = flat
        return out


def _kt_house(p: WorldPainter, x: int, by: int, w: int, floors: int, roof: str, lit: bool = False,
              emblem: bool = False) -> None:
    """Casa ou prédio com contorno: `x` = borda esquerda, `by` = linha do chão, `w` = largura total.
    1 andar = casa (telhado de 2 linhas, parede de 2); mais andares = prédio com fileiras de janelas."""
    c = p.c
    hi, base = KT_ROOFS[roof]
    house = floors == 1
    roof_rows = 2 if house else 1
    walls = 2 if house else floors + 1
    top = by - walls - roof_rows
    for xx in range(x + 1, x + w - 1):
        c.set_px(xx, top, "TOWN_INK")
    for r in range(roof_rows):
        y = top + 1 + r
        c.set_px(x, y, "TOWN_INK")
        c.set_px(x + w - 1, y, "TOWN_INK")
        for xx in range(x + 1, x + w - 1):
            c.set_px(xx, y, hi if (r == 0 and xx < x + w - 2) else base)
    door = x + w // 2
    for f in range(walls):
        y = by - walls + 1 + f
        c.set_px(x, y, "TOWN_INK")
        c.set_px(x + w - 1, y, "TOWN_INK")
        ground = f == walls - 1
        for xx in range(x + 1, x + w - 1):
            col = "WALL_CREAM"
            k = xx - x - 1
            if ground:
                if xx == door:
                    col = "TOWN_INK"
                elif emblem and xx in (door - 2, door + 2):
                    col = "GOLD_LIGHT"
            elif house:
                if xx == x + 2 and w >= 7 and not emblem:
                    col = "STONE_DARK"
            elif k & 1:
                col = "GOLD_LIGHT" if (lit and ihash(xx, y, 5) % 3 == 0) else "STONE_DARK"
            c.set_px(xx, y, col)
    for xx in range(x + 1, x + w + 1):
        p._shade_ground(xx, by + 1)


def _kt_landmasses(c: PixelCanvas, sites: dict[str, tuple[int, int]]) -> None:
    """Kanto é a ponta leste de um continente: a terra segue para fora do quadro a oeste (serra da divisa
    com Johto) e ao norte; mar a nordeste, a leste e ao sul."""
    c.add_poly([
        (-6, -6), (300, -6), (312, 6), (336, 8), (352, 17), (350, 28), (334, 33), (314, 33), (314, 49),
        (330, 50), (356, 53), (374, 64), (383, 84), (381, 108), (376, 128), (373, 142), (363, 150),
        (351, 152), (344, 160), (345, 172), (353, 180), (365, 190), (369, 206), (363, 222), (342, 233),
        (302, 240), (264, 247), (240, 253), (214, 255), (192, 249), (180, 240), (183, 226), (196, 215),
        (214, 206), (232, 209), (246, 219), (266, 228), (298, 226), (326, 216), (338, 204),
        (334, 199), (318, 201), (298, 199), (288, 203), (262, 201), (249, 193), (245, 175), (240, 158),
        (214, 157), (196, 167), (176, 174), (152, 180), (128, 174), (112, 162), (105, 184), (101, 206),
        (97, 223), (74, 229), (52, 223), (30, 211), (8, 207), (-6, 205),
    ])
    # Enseada de Cerulean: braço de mar a oeste da Ponte Pepita, até o paredão da Caverna Cerúlea
    c.protect_water_capsule(243, 40, 320, 41, 7.0)
    c.protect_water_ellipse(246, 39, 9, 8)
    # Baía de Vermilion e o mar a oeste da Rota de Bicicleta
    c.protect_water_capsule(262, 211, 322, 209, 5.5)
    c.protect_water_capsule(140, 194, 150, 222, 10.0)
    # Lagoa da Rota 12 (a passarela passa por cima)
    c.protect_water_ellipse(357, 166, 7, 10)
    # Cinnabar e Ilhas Espuma
    c.add_ellipse(76, 250, 25, 15)
    c.protect_land_ellipse(76, 250, 21, 11)
    c.protect_water_capsule(46, 231, 108, 232, 2.5)
    c.add_ellipse(141, 255, 9, 6)
    c.add_ellipse(160, 253, 8, 5)
    c.protect_land_ellipse(141, 255, 6, 3)
    c.protect_land_ellipse(160, 253, 5, 3)
    c.protect_water_capsule(128, 264, 176, 266, 2.0)
    # Ilhotas e rochedos
    for ix, iy, rx, ry in [(380, 176, 5, 4), (118, 208, 4, 3), (298, 262, 6, 3), (24, 236, 6, 4), (388, 232, 5, 6)]:
        c.add_ellipse(ix, iy, rx, ry)
    # Locais, nós da malha e marcos ficam a salvo do recorte de ruído
    for sx, sy in sites.values():
        c.protect_land_ellipse(sx, sy, 13, 10)
    for name in ("pallet", "bill", "j12", "r13", "cyc_n", "cyc_s", "nugget_s", "nugget_n", "r12_shore", "r12_land"):
        nx, ny = KT_NODES[name]
        c.protect_land_ellipse(nx, ny, 5, 4)
    c.protect_water_capsule(276, 36, 276, 46, 4.0)
    for cx, cy, rx, ry in [(78, 250, 30, 20), (150, 256, 30, 16), (290, 210, 44, 12), (372, 180, 20, 44),
                           (270, 42, 34, 10), (140, 208, 22, 30)]:
        c.add_reef_zone(cx, cy, rx, ry)


def _kt_biomes(p: WorldPainter, roads: KantoRoads, sites: dict[str, tuple[int, int]]) -> None:
    z = p.zone
    c = p.c
    # Matas espontâneas por ruído; pinheiros no alto da serra do oeste
    for y in range(c.h):
        for x in range(c.w):
            i = y * c.w + x
            if c.land[i] and fbm(x * 0.07, y * 0.07, 7301, 3) > 0.615:
                p.bio[i] = WB_TAIGA if x < 44 or y < 20 else WB_FOREST

    # Serras: chão de planalto por baixo dos picos
    p.zone_cap(WB_HIGHLAND, 16, 0, 20, 196, 22, 0.3, 0.4)          # divisa com Johto
    p.zone_cap(WB_HIGHLAND, 40, 12, 240, 12, 16, 0.3, 0.4)         # serra do norte
    z(WB_HIGHLAND, 162, 50, 30, 16, soft=0.4)                      # Monte Lua
    z(WB_HIGHLAND, 342, 80, 18, 30, soft=0.4)                      # Túnel de Pedra
    z(WB_TAIGA, 22, 150, 12, 30)
    z(WB_TAIGA, 60, 30, 14, 8)
    z(WB_TAIGA, 206, 22, 12, 6)

    # Matas com nome
    z(WB_FOREST, 78, 116, 25, 24, 0.3)                             # Floresta de Viridian
    z(WB_FOREST, 112, 92, 10, 8)
    z(WB_FOREST, 318, 22, 12, 6)                                   # Rota 25
    z(WB_FOREST, 232, 96, 12, 9)                                   # entre Cerulean e Celadon
    z(WB_FOREST, 318, 150, 14, 10)                                 # sul de Lavender
    z(WB_FOREST, 216, 172, 10, 5)
    z(WB_FOREST, 300, 233, 16, 4)                                  # Rotas 14 e 15
    z(WB_JUNGLE, 218, 214, 15, 6, 0.2)                             # Zona do Safári
    z(WB_GLOOM, 368, 112, 7, 7)                                    # bosque sombrio de Lavender

    # Campos, flores e lavouras
    z(WB_MEADOW, 100, 196, 8, 7, soft=0.4)                         # campos de Pallet
    z(WB_MEADOW, 206, 140, 10, 5, soft=0.4)                        # jardins de Celadon
    z(WB_MEADOW, 300, 104, 9, 5, soft=0.4)
    z(WB_MEADOW, 250, 60, 7, 4, soft=0.4)
    z(WB_FIELDS, 110, 150, 12, 8)                                  # lavouras de Viridian
    z(WB_FIELDS, 250, 164, 9, 8)                                   # Rota 6
    z(WB_FIELDS, 312, 172, 10, 5)                                  # Rota 11
    z(WB_HIGHLAND, 232, 138, 10, 6, soft=0.5)
    z(WB_HIGHLAND, 310, 84, 9, 6, soft=0.5)

    # Ilhas
    z(WB_VOLCANIC, 66, 247, 13, 9, 0.2)                            # Cinnabar
    p.beach(76, 250, 30, 20)
    z(WB_SNOW, 141, 255, 12, 8, 0.05)                              # Ilhas Espuma
    z(WB_SNOW, 160, 253, 11, 7, 0.05)
    # Praias
    p.beach(78, 224, 26, 6)                                        # Pallet
    p.beach(292, 201, 44, 4)                                       # Vermilion
    p.beach(222, 252, 30, 6)                                       # Fuchsia
    p.beach(330, 232, 34, 8)                                       # Rotas 13 a 15
    p.beach(336, 24, 20, 12)                                       # Cabo de Cerulean
    p.beach(376, 120, 8, 30)
    p.beach(196, 162, 26, 6)
    for ix, iy in [(380, 176), (118, 208), (298, 262), (24, 236), (388, 232)]:
        p.beach(ix, iy, 8, 7, thin=True)
        z(WB_JUNGLE, ix, iy, 2.5, 1.5)

    # Clareiras das cidades e calçamento
    for name, (sx, sy) in sorted(sites.items()):
        if name in ("viridian_forest", "mt_moon", "cerulean_cave"):
            continue
        z(WB_GRASS, sx, sy, 17, 13, 0.2)
    z(WB_GRASS, 78, 208, 15, 11, 0.2)
    z(WB_GRASS, 31, 44, 12, 8, 0.2)
    z(WB_GRASS, 366, 88, 8, 6, 0.2)
    for name, rx, ry in [("pewter_gym", 7, 5), ("viridian_gym", 7, 5), ("cerulean_gym", 8, 6),
                         ("saffron_gym", 19, 13), ("celadon_gym", 13, 7), ("rocket_hideout", 6, 4),
                         ("pokemon_tower", 7, 5), ("vermilion_gym", 8, 5), ("fuchsia_gym", 8, 5),
                         ("cinnabar_gym", 6, 4)]:
        z(WB_PAVED, sites[name][0], sites[name][1], rx, ry, 0.18)
    z(WB_PAVED, 78, 209, 7, 5, 0.18)
    z(WB_PAVED, 31, 45, 10, 5, 0.15)
    roads.carve(p)


def _kt_water_and_relief(p: WorldPainter) -> None:
    rg = p.sierra
    grey, green = WM_ROCK_GREY, WM_ROCK_GREEN
    p.lake(63, 181, 4, 2.5)                                        # lago de Viridian
    p.lake(229, 213, 5, 2.5)                                       # Zona do Safári
    p.lake(203, 109, 3.5, 2)                                       # Celadon
    p.lake(302, 148, 4, 2.5)
    p.river([(250, 2), (253, 14), (249, 24), (251, 33)])           # riacho que desce para a enseada
    p.river([(182, 64), (190, 80), (204, 94), (203, 107)])         # do Monte Lua a Celadon
    p.river([(204, 111), (212, 128), (222, 142), (226, 157)])
    p.river([(352, 72), (362, 80), (372, 86), (382, 90)])          # rio da Usina

    rg([(8, 4), (14, 40), (9, 80), (15, 118), (10, 156), (17, 196)], 17, 8, 16, grey, 13, seed=301, spread=4.5)
    rg([(30, 14), (48, 26)], 3, 7, 11, grey, seed=302, spread=2.0)
    rg([(33, 76), (40, 96)], 4, 10, 15, grey, 13, seed=303, spread=2.5)        # Estrada Vitória
    rg([(60, 15), (96, 11), (132, 16), (170, 12), (206, 15), (238, 10)], 15, 7, 14, grey, seed=304, spread=3.5)
    rg([(144, 55), (153, 50), (162, 46), (171, 50), (180, 55)], 7, 14, 24, grey, 21, seed=305, spread=1.2)  # Monte Lua
    rg([(120, 38), (134, 44)], 3, 7, 11, grey, seed=306)
    rg([(190, 40), (200, 46)], 3, 6, 10, grey, seed=307)
    rg([(213, 31), (228, 29)], 3, 7, 11, grey, seed=308, spread=1.0)             # paredão da Caverna Cerúlea
    rg([(331, 64), (339, 82), (348, 102)], 7, 9, 14, grey, seed=309, spread=3.0)  # Túnel de Pedra
    rg([(97, 84), (98, 85)], 1, 6, 6, grey, seed=310)                           # Caverna Diglett (Rota 2)
    rg([(320, 179), (321, 180)], 1, 6, 6, grey, seed=311)                       # Caverna Diglett (Rota 11)
    rg([(232, 146), (240, 150)], 2, 4, 6, green, seed=312)
    rg([(108, 124), (114, 130)], 2, 4, 6, green, seed=313)
    rg([(300, 92), (308, 96)], 2, 4, 6, green, seed=314)
    rg([(141, 256), (142, 257)], 1, 8, 8, grey, 3, seed=315)                    # Ilhas Espuma
    rg([(160, 254), (161, 255)], 1, 7, 7, grey, 3, seed=316)
    p.flush_peaks()
    p.volcano(63, 249, 12, 9, 9)                                   # vulcão de Cinnabar


def _kt_landmarks(p: WorldPainter, sites: dict[str, tuple[int, int]]) -> None:
    c = p.c

    def put(cx: int, cy: int, rows: list[str]) -> None:
        c.stamp(cx, cy, rows, KT_CMAP, land_only=False, skip_outline=False)

    def at(site: str, dx: int, dy: int) -> tuple[int, int]:
        return sites[site][0] + dx, sites[site][1] + dy

    # Bocas de caverna e túnel
    for nx, ny in [(146, 56), (178, 56), (43, 97), (37, 67), (328, 67), (349, 103), (97, 84), (320, 179)]:
        put(nx, ny, KT_CAVE_MOUTH)
    cx, cy = sites["cerulean_cave"]
    put(cx + 7, cy + 4, KT_CAVE_MOUTH)
    for dx, dy in [(-9, 7), (-6, 9), (11, 8), (2, 10), (-11, 3)]:
        if c.is_land(cx + dx, cy + dy):
            c.set_px(cx + dx, cy + dy, "CRYSTAL")
            p.fx_ok[(cy + dy) * p.w + cx + dx] = 1

    # Pallet: duas casas e o laboratório
    _kt_house(p, 63, 206, 7, 1, "pallet")
    _kt_house(p, 83, 204, 7, 1, "pallet")
    _kt_house(p, 82, 217, 11, 1, "pewter")
    # Viridian
    x, y = at("viridian_gym", 0, 0)
    _kt_house(p, x - 20, y - 5, 7, 1, "viridian")
    _kt_house(p, x + 10, y - 3, 9, 1, "viridian", emblem=True)
    _kt_house(p, x + 11, y + 9, 7, 1, "viridian")
    # Pewter: museu ao norte
    x, y = at("pewter_gym", 0, 0)
    put(x - 14, y - 10, KT_MUSEUM)
    _kt_house(p, x + 10, y - 4, 9, 1, "pewter", emblem=True)
    _kt_house(p, x - 19, y + 9, 7, 1, "pewter")
    _kt_house(p, x + 11, y + 11, 7, 1, "pewter")
    # Cerulean
    x, y = at("cerulean_gym", 0, 0)
    _kt_house(p, x - 18, y - 4, 7, 1, "cerulean")
    _kt_house(p, x + 10, y - 6, 9, 1, "cerulean", emblem=True)
    _kt_house(p, x - 17, y + 12, 7, 1, "cerulean")
    _kt_house(p, x + 11, y + 10, 7, 1, "cerulean")
    _kt_house(p, 323, 19, 7, 1, "pallet")                          # chalé do Cabo de Cerulean
    # Saffron: quarteirões e a torre da Silph
    x, y = at("saffron_gym", 0, 0)
    _kt_house(p, x - 21, y - 4, 7, 2, "saffron")
    _kt_house(p, x - 13, y - 10, 6, 3, "saffron", lit=True)
    _kt_house(p, x + 10, y - 4, 9, 9, "cerulean", lit=True)        # Silph
    _kt_house(p, x + 20, y - 3, 6, 2, "saffron")
    _kt_house(p, x - 22, y + 11, 8, 1, "saffron", emblem=True)
    _kt_house(p, x - 12, y + 13, 6, 2, "saffron")
    _kt_house(p, x + 10, y + 12, 7, 3, "saffron", lit=True)
    _kt_house(p, x + 18, y + 9, 7, 1, "saffron")
    # Celadon: loja de departamentos e mansão
    x, y = at("celadon_gym", 0, 0)
    _kt_house(p, x - 22, y - 3, 11, 5, "celadon", lit=True)
    _kt_house(p, x - 9, y - 10, 7, 1, "celadon")
    _kt_house(p, x + 10, y - 4, 8, 3, "celadon")
    _kt_house(p, x + 9, y + 11, 7, 1, "celadon")
    # Esconderijo Rocket: o cassino por cima
    x, y = at("rocket_hideout", 0, 0)
    _kt_house(p, x - 22, y + 2, 12, 1, "fuchsia", emblem=True)
    for k in range(5):
        c.set_px(x - 20 + k * 2, y - 2, "GOLD_LIGHT")
    _kt_house(p, x + 10, y + 3, 7, 1, "dark")
    # Lavender e a Torre Pokémon
    x, y = at("pokemon_tower", 0, 0)
    put(x + 13, y - 5, KT_POKEMON_TOWER)
    _kt_house(p, x - 17, y - 4, 7, 1, "lavender")
    _kt_house(p, x - 15, y + 12, 7, 1, "lavender")
    # Vermilion: porto, píer e navio
    x, y = at("vermilion_gym", 0, 0)
    _kt_house(p, x - 20, y - 2, 9, 1, "vermilion", emblem=True)
    _kt_house(p, x + 10, y - 6, 7, 1, "vermilion")
    _kt_house(p, x - 14, y - 12, 7, 1, "vermilion")
    for yy in range(y + 12, y + 21):
        for xx in (x + 5, x + 6):
            if not c.is_land(xx, yy):
                c.set_px(xx, yy, "PLANK_DARK" if yy % 3 == 0 else "PLANK_LITE")
    put(x + 18, y + 19, KT_SHIP)
    # Fuchsia e a Zona do Safári
    x, y = at("fuchsia_gym", 0, 0)
    _kt_house(p, x - 19, y - 5, 7, 1, "fuchsia")
    _kt_house(p, x + 10, y - 6, 9, 1, "fuchsia", emblem=True)
    _kt_house(p, x + 12, y + 10, 7, 1, "fuchsia")
    for fx in range(203, 236, 2):
        for fy in (207, 221):
            if c.is_land(fx, fy) and not p.fresh[fy * p.w + fx]:
                c.set_px(fx, fy, "BRIDGE_RAIL")
    for fy in range(207, 222, 2):
        for fx in (203, 235):
            if c.is_land(fx, fy):
                c.set_px(fx, fy, "BRIDGE_RAIL")
    # Cinnabar: laboratório e a mansão queimada
    x, y = at("cinnabar_gym", 0, 0)
    _kt_house(p, x + 9, y - 1, 7, 1, "cerulean")
    _kt_house(p, x - 6, y + 9, 8, 2, "dark")
    # Planalto Índigo e Usina
    put(31, 41, KT_LEAGUE)
    put(366, 88, KT_POWER_PLANT)
    c.set_px(363, 83, "CLOUD_WHITE")
    c.set_px(367, 82, "CLOUD_WHITE")
    c.set_px(368, 81, "MTN_LIT")


def _kt_sea_details(p: WorldPainter, d_land: list[int]) -> None:
    c = p.c
    for bx, by in [(196, 196), (52, 252), (330, 256), (386, 140)]:
        if d_land[by * c.w + bx] > 8:
            c.stamp(bx, by, KT_SAILBOAT, KT_CMAP, land_only=False, skip_outline=False)
    # Pedras à flor d'água
    for k in range(40):
        rx = 10 + ihash(k, 1, 9101) % 380
        ry = 150 + ihash(k, 2, 9101) % 124
        if 6 <= d_land[ry * c.w + rx] <= 16 and not c.is_land(rx + 1, ry):
            c.set_px(rx, ry, "STONE_GREY")
            c.set_px(rx + 1, ry, "STONE_DARK")
            c.set_px(rx, ry + 1, "FOAM_WHITE")
    c.stamp(376, 258, COMPASS_KANTO, WM_COMPASS_CMAP, land_only=False, skip_outline=False)


def build_kanto_map() -> tuple[PixelCanvas, dict[str, dict[str, list[int]]]]:
    W, H = 400, 280
    c = PixelCanvas(W, H)
    sites, requires = load_region_sites("kanto")
    roads = KantoRoads(sites)

    # 1. Contorno, recorte orgânico e mar (a terra sai do quadro a oeste e ao norte, sem contorno na borda)
    _kt_landmasses(c, sites)
    c.roughen_coast(seed=901, scale=0.14)
    d_land, d_water = c.paint_ocean_and_coast(wave_seed=303, edge_outline=False)

    # 2. Biomas, água doce e relevo (as mesmas rotinas do mapa-múndi)
    p = WorldPainter(c, d_water)
    _kt_biomes(p, roads, sites)
    p.paint_terrain()
    _kt_water_and_relief(p)

    # 3. Estradas, cidades, marcos e mar
    roads.draw(p)
    _kt_landmarks(p, sites)
    _kt_sea_details(p, d_land)

    p.audit_shader_rules()
    for sid, (sx, sy) in sites.items():
        if not c.is_land(sx, sy):
            raise AssertionError(f"Local {sid} ({sx}, {sy}) caiu na água!")
    return c, roads.trails(requires)


# ---------------------------------------------------------------------------
# Mapa de Johto (plano 2026-12-24-johto, J0): as mesmas rotinas do de Kanto, com litoral, matas de outono,
# lagos e marcos próprios.
# ---------------------------------------------------------------------------

JT_NODES = {
    "new_bark": (296, 186), "cherry": (252, 186), "r30": (240, 160), "r32": (212, 200), "well": (182, 226),
    "ilex": (140, 222), "park": (118, 128), "r38": (100, 104), "moomoo": (82, 104), "r42": (206, 96),
    "ice_w": (270, 84), "ice_e": (292, 82), "r45": (322, 134), "r27": (338, 178), "r28": (356, 160),
    "sea_40": (52, 150), "sea_41": (44, 172),
}
JT_EDGES = [
    ("new_bark", "cherry", "dirt", [(276, 189)]),
    ("cherry", "r30", "dirt", [(248, 174)]),
    ("r30", "violet_gym", "dirt", [(230, 152)]),
    ("violet_gym", "sprout_tower", "dirt", [(230, 136)]),
    ("violet_gym", "ruins_of_alph", "dirt", [(206, 162)]),
    ("violet_gym", "r32", "dirt", [(220, 168), (216, 184)]),
    ("r32", "well", "dirt", [(204, 216), (194, 225)]),
    ("well", "azalea_gym", "dirt", []),
    ("azalea_gym", "ilex", "dirt", [(152, 228)]),
    ("ilex", "goldenrod_gym", "dirt", [(126, 210), (118, 192)]),
    ("goldenrod_gym", "park", "dirt", [(114, 150)]),
    ("park", "ecruteak_gym", "dirt", [(136, 120), (150, 110)]),
    ("ecruteak_gym", "burned_tower", "dirt", [(144, 90)]),
    ("ecruteak_gym", "bell_tower", "dirt", [(174, 88), (184, 80)]),
    ("ecruteak_gym", "r38", "dirt", [(130, 106)]),
    ("r38", "moomoo", "dirt", []),
    ("moomoo", "olivine_gym", "dirt", [(76, 110)]),
    ("olivine_gym", "sea_40", "sea", [(64, 138)]),
    ("sea_40", "sea_41", "sea", []),
    ("sea_41", "cianwood_gym", "sea", [(40, 186)]),
    ("ecruteak_gym", "r42", "dirt", [(184, 98)]),
    ("r42", "mahogany_gym", "dirt", [(228, 92)]),
    ("mahogany_gym", "lake_of_rage", "dirt", [(256, 70), (248, 56)]),
    ("mahogany_gym", "ice_w", "dirt", []),
    ("ice_w", "ice_e", "tunnel", []),
    ("ice_e", "blackthorn_gym", "dirt", []),
    ("blackthorn_gym", "r45", "dirt", [(322, 108)]),
    ("r45", "new_bark", "dirt", [(318, 158), (308, 176)]),
    ("new_bark", "r27", "dirt", [(318, 184)]),
    ("r27", "r28", "dirt", []),
    ("r28", "mt_silver", "dirt", [(364, 146)]),
]
JT_LIGHTHOUSE = ["..kyk..", "..kyk..", ".kkkkk.", "..kwk..", "..krk..", "..kwk..", ".kwwwk.", ".krrrk.", ".kwwwk.", "kwwwwwk"]
JT_BELL = [
    "......y......", "......k......", "....kkkkk....", "..kkRRRRRkk..", "....kwdwk....", "...kkkkkkk...", ".kkRRRRRRRkk.",
    "...kwdwdwk...", "..kkkkkkkkk..", "kkRRRRRRRRRkk", "..kwdwkwdwk..", "..kwdwkwdwk..",
]
JT_SPROUT = ["....k....", "..kkbkk..", "kkbbbbbkk", "..kwdwk..", ".kkkkkkk.", "kbbbbbbbk", ".kwdkdwk.", ".kwwkwwk."]
JT_BURNED = ["..k...k..", ".kSk.kSk.", ".kSkkkSk.", "kSkSSSkSk", "kSSkdkSSk", "kSkSSSkSk", "kSSkkkSSk"]
JT_RUIN = [".kkk.kkk.", "kglk.kglk", "kgdkkkgdk", "kggggggdk", "kgkgkgkdk"]
JT_RADIO = ["...y...", "...k...", "..kkk..", "..kpk..", ".kpppk.", ".kpWpk.", ".kpppk.", ".kpWpk.", "kpppppk", "kpWpWpk", "kpppppk"]
JT_SWIRL = [".fff..", "f...f.", "f.ff.f", ".f..f.", "..ff.."]
JT_WHIRL_ISLES = [(56, 234, 9, 6), (80, 228, 8, 5), (52, 252, 8, 5), (78, 250, 9, 6)]


def _jt_landmasses(c: PixelCanvas, sites: dict[str, tuple[int, int]]) -> None:
    """Johto é a parte oeste do continente: a terra segue para fora do quadro ao norte e a leste (Kanto); mar a oeste e ao sul."""
    c.add_poly([
        (22, -6), (406, -6), (406, 190), (392, 196), (372, 190), (352, 194), (330, 196), (310, 202), (288, 202), (266, 198),
        (250, 202), (236, 212), (222, 224), (208, 236), (186, 244), (160, 244), (136, 238), (122, 226), (108, 208),
        (98, 190), (92, 172), (90, 154), (94, 140), (86, 134), (66, 132), (54, 122), (52, 104), (44, 86), (30, 70), (24, 40),
    ])
    c.add_ellipse(36, 198, 21, 16)
    c.protect_land_ellipse(36, 198, 17, 12)
    for ix, iy, rx, ry in JT_WHIRL_ISLES:
        c.add_ellipse(ix, iy, rx, ry)
        c.protect_land_ellipse(ix, iy, rx - 2, ry - 2)
    for ix, iy, rx, ry in [(150, 264, 5, 4), (250, 238, 6, 4), (318, 236, 7, 5), (380, 238, 5, 4), (12, 130, 5, 4), (14, 250, 4, 4)]:
        c.add_ellipse(ix, iy, rx, ry)
    for sid, (sx, sy) in sites.items():
        if sid != "lake_of_rage":
            c.protect_land_ellipse(sx, sy, 13, 10)
    for name, (nx, ny) in JT_NODES.items():
        if not name.startswith("sea"):
            c.protect_land_ellipse(nx, ny, 5, 4)
    for cx, cy, rx, ry in [(36, 200, 32, 24), (66, 242, 36, 24), (96, 168, 14, 30), (250, 226, 60, 16), (330, 214, 40, 12)]:
        c.add_reef_zone(cx, cy, rx, ry)


def _jt_biomes(p: WorldPainter, roads: KantoRoads, sites: dict[str, tuple[int, int]]) -> None:
    z, c = p.zone, p.c
    for y in range(c.h):
        for x in range(c.w):
            i = y * c.w + x
            if c.land[i] and fbm(x * 0.07, y * 0.07, 8207, 3) > 0.6:
                p.bio[i] = WB_TAIGA if y < 40 or x > 290 else WB_FOREST
    p.zone_cap(WB_HIGHLAND, 30, 6, 400, 6, 20, 0.3, 0.4)
    z(WB_HIGHLAND, 280, 80, 24, 30, soft=0.4)
    z(WB_HIGHLAND, 366, 110, 40, 50, soft=0.4)
    z(WB_SNOW, 366, 104, 26, 24, 0.3)
    z(WB_SNOW, 282, 66, 14, 14, 0.3)
    z(WB_AUTUMN, 160, 92, 44, 28, 0.3)                             # Ecruteak: a mata sempre de outono
    z(WB_AUTUMN, 189, 58, 20, 16, 0.2)
    z(WB_FOREST, 140, 220, 24, 15, 0.2)                            # Floresta Ilex
    z(WB_FOREST, 238, 116, 20, 14, 0.2)
    z(WB_FOREST, 190, 200, 14, 12)
    z(WB_TAIGA, 250, 44, 28, 22, 0.25)
    z(WB_MEADOW, 118, 134, 10, 7, soft=0.3)                        # Parque Nacional
    z(WB_MEADOW, 280, 180, 12, 7, soft=0.4)
    z(WB_FIELDS, 84, 96, 13, 8)                                    # Fazenda Moomoo
    z(WB_FIELDS, 232, 178, 9, 7)
    p.beach(74, 128, 24, 9)
    p.beach(290, 200, 50, 5)
    p.beach(180, 242, 40, 6)
    p.beach(36, 198, 26, 20)
    for ix, iy, rx, ry in JT_WHIRL_ISLES:
        z(WB_HIGHLAND, ix, iy, rx, ry, 0.1)
    for ix, iy in [(150, 264), (250, 238), (318, 236), (380, 238), (12, 130), (14, 250)]:
        p.beach(ix, iy, 9, 7, thin=True)
        z(WB_JUNGLE, ix, iy, 3, 2)
    for name, (sx, sy) in sorted(sites.items()):
        if name in ("lake_of_rage", "mt_silver"):
            continue
        z(WB_GRASS, sx, sy, 16, 12, 0.2)
    for name in ("new_bark", "cherry"):
        z(WB_GRASS, *JT_NODES[name], 14, 10, 0.2)
        z(WB_PAVED, *JT_NODES[name], 6, 4, 0.18)
    for name, rx, ry in [("violet_gym", 8, 5), ("azalea_gym", 7, 5), ("goldenrod_gym", 16, 12), ("ecruteak_gym", 10, 6),
                         ("olivine_gym", 8, 5), ("cianwood_gym", 6, 4), ("mahogany_gym", 7, 5), ("blackthorn_gym", 8, 5),
                         ("ruins_of_alph", 8, 5), ("burned_tower", 5, 4), ("sprout_tower", 5, 4), ("bell_tower", 5, 4)]:
        z(WB_PAVED, sites[name][0], sites[name][1], rx, ry, 0.18)
    roads.carve(p)


def _jt_water_and_relief(p: WorldPainter) -> None:
    rg, grey = p.sierra, WM_ROCK_GREY
    p.lake(250, 34, 15, 7)                                         # Lago da Fúria
    p.lake(210, 86, 5, 2.5)
    p.lake(168, 214, 4, 2)
    p.lake(300, 74, 4, 2)                                          # Covil do Dragão
    p.river([(262, 36), (272, 48), (268, 60)])
    p.river([(208, 90), (200, 110), (204, 130), (198, 150), (202, 180), (216, 206), (222, 226)])
    p.river([(330, 92), (334, 120), (330, 150), (336, 198)])
    rg([(34, 8), (90, 12), (140, 8), (196, 12)], 13, 7, 14, grey, seed=401, spread=3.5)
    rg([(292, 10), (340, 14), (396, 8)], 11, 8, 16, grey, 13, seed=402, spread=4.0)
    rg([(216, 74), (226, 78)], 4, 8, 13, grey, seed=403, spread=2.0)              # Monte Mortar
    rg([(276, 70), (284, 78)], 5, 11, 17, grey, 12, seed=404, spread=2.5)         # Caminho de Gelo
    rg([(262, 118), (290, 122), (296, 148)], 9, 7, 13, grey, seed=405, spread=4.0)
    rg([(376, 80), (392, 110), (388, 150), (394, 180)], 13, 9, 17, grey, 12, seed=406, spread=4.0)
    rg([(346, 96), (344, 122)], 5, 8, 13, grey, seed=407, spread=2.5)
    rg([(356, 116), (366, 114), (376, 118)], 5, 18, 30, grey, 14, seed=408, spread=1.2)   # Monte Prateado
    rg([(194, 236), (202, 230)], 2, 6, 8, grey, seed=409)
    for k, (ix, iy, _, _) in enumerate(JT_WHIRL_ISLES):
        rg([(ix, iy), (ix + 1, iy + 1)], 1, 8, 9, grey, seed=410 + k)
    p.flush_peaks()


def _jt_landmarks(p: WorldPainter, sites: dict[str, tuple[int, int]]) -> None:
    c = p.c

    def put(cx: int, cy: int, rows: list[str]) -> None:
        c.stamp(cx, cy, rows, KT_CMAP, land_only=False, skip_outline=False)

    def house(site: str, dx: int, dy: int, w: int, floors: int, roof: str, lit: bool = False, emblem: bool = False) -> None:
        x, y = sites[site] if site in sites else JT_NODES[site]
        _kt_house(p, x + dx, y + dy, w, floors, roof, lit, emblem)

    for nx, ny in [(270, 81), (292, 79), (182, 222), (214, 82), (330, 130)]:
        put(nx, ny, KT_CAVE_MOUTH)
    house("new_bark", -18, -4, 7, 1, "pallet"); house("new_bark", 9, -3, 11, 1, "pewter")
    house("cherry", -17, -5, 7, 1, "fuchsia"); house("cherry", 9, 9, 7, 1, "fuchsia")
    house("violet_gym", -20, -4, 9, 1, "lavender", emblem=True); house("violet_gym", 10, 9, 7, 1, "lavender")
    house("violet_gym", -17, 11, 7, 1, "lavender")
    put(sites["sprout_tower"][0] + 13, sites["sprout_tower"][1] - 4, JT_SPROUT)
    put(sites["ruins_of_alph"][0] - 13, sites["ruins_of_alph"][1] - 3, JT_RUIN)
    put(sites["ruins_of_alph"][0] + 12, sites["ruins_of_alph"][1] + 8, JT_RUIN)
    house("azalea_gym", -19, -4, 7, 1, "viridian"); house("azalea_gym", 9, -5, 9, 1, "viridian", emblem=True)
    house("azalea_gym", 8, 10, 7, 1, "pewter")
    put(sites["goldenrod_gym"][0] + 14, sites["goldenrod_gym"][1] - 7, JT_RADIO)
    for dx, dy, w, f, roof in [(-20, -4, 7, 3, "saffron"), (-12, -11, 6, 2, "vermilion"), (-21, 10, 8, 2, "saffron"),
                               (-11, 13, 6, 3, "vermilion"), (10, 12, 9, 5, "saffron")]:
        house("goldenrod_gym", dx, dy, w, f, roof, lit=True)
    put(sites["burned_tower"][0] - 12, sites["burned_tower"][1] - 3, JT_BURNED)
    put(sites["bell_tower"][0] + 14, sites["bell_tower"][1] - 6, JT_BELL)
    house("ecruteak_gym", -20, -3, 7, 1, "cinnabar"); house("ecruteak_gym", 10, -4, 9, 1, "lavender", emblem=True)
    house("ecruteak_gym", 11, 10, 7, 1, "cinnabar"); house("ecruteak_gym", -14, 12, 7, 1, "cinnabar")
    put(sites["olivine_gym"][0] - 15, sites["olivine_gym"][1] - 2, JT_LIGHTHOUSE)
    house("olivine_gym", 9, -4, 9, 1, "cerulean", emblem=True); house("olivine_gym", 8, 9, 7, 1, "cerulean")
    put(sites["olivine_gym"][0] - 2, sites["olivine_gym"][1] + 20, KT_SHIP)
    house("cianwood_gym", -14, -5, 7, 1, "vermilion"); house("cianwood_gym", 7, 8, 7, 1, "vermilion")
    house("mahogany_gym", -18, -4, 7, 1, "dark"); house("mahogany_gym", 9, 10, 9, 1, "cerulean", emblem=True)
    house("blackthorn_gym", -18, 10, 7, 1, "dark"); house("blackthorn_gym", 9, -4, 9, 1, "cerulean", emblem=True)
    house("moomoo", -14, 9, 9, 1, "cinnabar")
    for x, y in [(66, 243), (91, 239), (40, 244), (66, 259)]:
        c.stamp(x, y, JT_SWIRL, KT_CMAP, land_only=False, skip_outline=False)


def build_johto_map() -> tuple[PixelCanvas, dict[str, dict[str, list[int]]]]:
    c = PixelCanvas(400, 280)
    sites, requires = load_region_sites("johto")
    roads = KantoRoads(sites, JT_NODES, JT_EDGES)
    _jt_landmasses(c, sites)
    c.roughen_coast(seed=2207, scale=0.14)
    d_land, d_water = c.paint_ocean_and_coast(wave_seed=509, edge_outline=False)
    p = WorldPainter(c, d_water)
    _jt_biomes(p, roads, sites)
    p.paint_terrain()
    _jt_water_and_relief(p)
    roads.draw(p)
    _jt_landmarks(p, sites)
    for bx, by in [(110, 256), (290, 226), (18, 160), (350, 244)]:
        if d_land[by * c.w + bx] > 6:
            c.stamp(bx, by, KT_SAILBOAT, KT_CMAP, land_only=False, skip_outline=False)
    c.stamp(20, 262, COMPASS_KANTO, WM_COMPASS_CMAP, land_only=False, skip_outline=False)
    p.audit_shader_rules()
    for sid, (sx, sy) in sites.items():
        if not c.is_land(sx, sy):
            raise AssertionError(f"Local {sid} ({sx}, {sy}) caiu na água!")
    return c, roads.trails(requires)


def main() -> None:
    world = build_world_map()
    world_path = OUT_DIR / "world_map.png"
    world.save(world_path)
    assert (world.w, world.h) == (616, 256)
    for rname, (rx, ry) in WORLD_PINS.items():
        if not world.is_land(rx, ry):
            raise AssertionError(f"Região {rname} ({rx}, {ry}) caiu na água!")

    kanto, kanto_trails = build_kanto_map()
    kanto_path = OUT_DIR / "kanto_map.png"
    kanto.save(kanto_path)
    assert (kanto.w, kanto.h) == (400, 280)
    johto, johto_trails = build_johto_map()
    johto.save(OUT_DIR / "johto_map.png")
    trails = {
        "_doc": "Gerado por tools/paint_maps.py (não editar à mão). Por região: local -> local exigido -> caminho "
                "pela estrada desenhada no mapa regional, do exigido até o local, como lista plana [x0, y0, x1, y1, "
                "...] em px do quadro de map_size (o mesmo de pos em data/regions.json). A tela do mapa "
                "(scripts/region_map_ui.gd) acende esse trecho quando o local é escolhido.",
        "kanto": kanto_trails,
        "johto": johto_trails,
    }
    TRAILS_JSON.write_text(json.dumps(trails, ensure_ascii=False, sort_keys=True, separators=(",", ":")) + "\n",
                           encoding="utf-8")

    print(f"OK: {world_path} ({world.w}x{world.h}), {kanto_path} ({kanto.w}x{kanto.h}) e {TRAILS_JSON}")


if __name__ == "__main__":
    main()
