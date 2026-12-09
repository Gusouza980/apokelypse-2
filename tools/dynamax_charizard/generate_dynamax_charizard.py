#!/usr/bin/env python3
"""
Master-level PMD SpriteCollab Pixel Art Generator for Gigantamax / Dynamax Charizard (v2).
Matches the exact /assets/pokemon/<dex>/Idle.png format & palette conventions of Apokelypse 2:
- Cell: 96 x 104 px (multiples of 8, ax = 47.5, ay = 55.5)
- Grid: 4 columns (4 idle frames) x 8 rows (8 directions: S, SE, E, NE, N, NW, W, SW)
- Total sheet: 384 x 832 px, RGBA with crisp binary 0/255 alpha
- Strict 14-color canonical PMD palette derived directly from #6 Charizard, #146 Moltres,
  #429 Mismagius, and #1005 Roaring Moon.
"""
import os
import json
import math
from collections import Counter
from PIL import Image, ImageOps

OUT_DIR = os.path.dirname(os.path.abspath(__file__))
CELL_W = 96
CELL_H = 104
N_FRAMES = 4
N_ROWS = 8
AX = 47.5
AY = 55.5
DURS = [14, 11, 14, 11]  # 1/60s ticks (~0.83s full heavy kaiju breathing & roaring fire cycle)

# Canonical 14-color PMD Palette
PAL = {
    ".": (0, 0, 0, 0),
    "K": (0, 0, 0, 255),         # #000000 Pure black 1px body outline
    "u": (95, 0, 0, 255),        # #5f0000 Deep draconic umber-crimson occlusion/neck shadow
    "r": (159, 0, 0, 255),       # #9f0000 Charizard/Moltres crimson-orange shadow & outer fire
    "O": (215, 63, 0, 255),      # #d73f00 Charizard vibrant red-orange midtone & mid fire
    "H": (255, 135, 95, 255),    # #ff875f Charizard coral-orange highlight & fire rim light
    "a": (167, 111, 0, 255),     # #a76f00 Charizard/Moltres amber-gold shadow / thigh diamond
    "Y": (223, 183, 0, 255),     # #dfb700 Charizard/Moltres golden flame & belly diamond mid
    "G": (255, 247, 0, 255),     # #fff700 Charizard/Moltres blazing yellow flame & diamond glow
    "C": (255, 231, 159, 255),   # #ffe79f Moltres warm incandescent cream (belly & inner fire)
    "W": (255, 255, 255, 255),   # #ffffff Pure white (claws, fangs, glowing belly & flame heart)
    "w": (191, 207, 247, 255),   # #bfcff7 Charizard cool lavender-white shadow (claws & belly rim)
    "m": (138, 0, 38, 255),      # #8a0026 Dynamax cloud deep crimson-magenta shadow (#1005)
    "M": (231, 63, 103, 255),    # #e73f67 Dynamax cloud vibrant pink-crimson midtone (#429)
    "P": (255, 135, 191, 255),   # #ff87bf Dynamax cloud bright magenta-pink swirl (#146)
}


class PixelCanvas:
    """Integer-grid pixel canvas with clean PMD outlining, unified volume shading & jaggy cleanup."""

    def __init__(self, w=CELL_W, h=CELL_H):
        self.w = w
        self.h = h
        self.grid = [["." for _ in range(w)] for _ in range(h)]

    def set_px(self, x, y, c):
        ix, iy = int(round(x)), int(round(y))
        if 0 <= ix < self.w and 0 <= iy < self.h and c != ".":
            self.grid[iy][ix] = c

    def clear_px(self, x, y):
        ix, iy = int(round(x)), int(round(y))
        if 0 <= ix < self.w and 0 <= iy < self.h:
            self.grid[iy][ix] = "."

    def get_px(self, x, y):
        ix, iy = int(round(x)), int(round(y))
        if 0 <= ix < self.w and 0 <= iy < self.h:
            return self.grid[iy][ix]
        return "."

    def composite(self, other):
        for y in range(self.h):
            ro = other.grid[y]
            rs = self.grid[y]
            for x in range(self.w):
                if ro[x] != ".":
                    rs[x] = ro[x]

    def fill_ellipse(self, cx, cy, rx, ry, c, angle_deg=0.0):
        if rx <= 0 or ry <= 0:
            return
        ang = math.radians(angle_deg)
        ca, sa = math.cos(ang), math.sin(ang)
        rmax = int(math.ceil(max(rx, ry))) + 2
        for y in range(max(0, int(cy - rmax)), min(self.h, int(cy + rmax + 1))):
            for x in range(max(0, int(cx - rmax)), min(self.w, int(cx + rmax + 1))):
                dx = x - cx
                dy = y - cy
                rx_p = dx * ca + dy * sa
                ry_p = -dx * sa + dy * ca
                if (rx_p / rx) ** 2 + (ry_p / ry) ** 2 <= 1.0:
                    self.grid[y][x] = c

    def fill_poly(self, pts, c):
        if len(pts) < 3:
            return
        ys = [p[1] for p in pts]
        y_min = max(0, int(math.floor(min(ys))))
        y_max = min(self.h - 1, int(math.ceil(max(ys))))
        n = len(pts)
        for y in range(y_min, y_max + 1):
            py = y + 0.5
            xs = []
            for i in range(n):
                x1, y1 = pts[i]
                x2, y2 = pts[(i + 1) % n]
                if (y1 <= py < y2) or (y2 <= py < y1):
                    t = (py - y1) / (y2 - y1)
                    xs.append(x1 + t * (x2 - x1))
            xs.sort()
            for i in range(0, len(xs) - 1, 2):
                x_start = max(0, int(math.ceil(xs[i] - 0.5)))
                x_end = min(self.w - 1, int(math.floor(xs[i + 1] - 0.5)))
                for x in range(x_start, x_end + 1):
                    self.grid[y][x] = c

    def fill_tube(self, pts, radii, c):
        if len(pts) < 2:
            return
        total_steps = 56
        n = len(pts) - 1
        for s in range(total_steps + 1):
            t_all = s / total_steps * n
            seg = min(n - 1, int(t_all))
            lt = t_all - seg
            p0 = pts[max(0, seg - 1)]
            p1 = pts[seg]
            p2 = pts[seg + 1]
            p3 = pts[min(n, seg + 2)]
            lt2 = lt * lt
            lt3 = lt2 * lt
            cx = 0.5 * ((2 * p1[0]) + (-p0[0] + p2[0]) * lt +
                        (2 * p0[0] - 5 * p1[0] + 4 * p2[0] - p3[0]) * lt2 +
                        (-p0[0] + 3 * p1[0] - 3 * p2[0] + p3[0]) * lt3)
            cy = 0.5 * ((2 * p1[1]) + (-p0[1] + p2[1]) * lt +
                        (2 * p0[1] - 5 * p1[1] + 4 * p2[1] - p3[1]) * lt2 +
                        (-p0[1] + 3 * p1[1] - 3 * p2[1] + p3[1]) * lt3)
            r = radii[seg] * (1.0 - lt) + radii[seg + 1] * lt
            self.fill_ellipse(cx, cy, r, r, c)

    def draw_line_1px(self, x0, y0, x1, y1, c):
        x0, y0, x1, y1 = int(round(x0)), int(round(y0)), int(round(x1)), int(round(y1))
        dx = abs(x1 - x0)
        dy = -abs(y1 - y0)
        sx = 1 if x0 < x1 else -1
        sy = 1 if y0 < y1 else -1
        err = dx + dy
        while True:
            self.set_px(x0, y0, c)
            if x0 == x1 and y0 == y1:
                break
            e2 = 2 * err
            if e2 >= dy:
                err += dy
                x0 += sx
            if e2 <= dx:
                err += dx
                y0 += sy

    def stamp(self, ox, oy, pattern):
        ox, oy = int(round(ox)), int(round(oy))
        for dy, row in enumerate(pattern):
            for dx, ch in enumerate(row):
                if ch != ".":
                    self.set_px(ox + dx, oy + dy, ch)

    def add_1px_outline(self, outline_char="K"):
        out = PixelCanvas(self.w, self.h)
        out.composite(self)
        for y in range(self.h):
            for x in range(self.w):
                if self.grid[y][x] == ".":
                    for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                        if 0 <= nx < self.w and 0 <= ny < self.h and self.grid[ny][nx] not in (".", outline_char):
                            out.grid[y][x] = outline_char
                            break
        return out

    def shade_region(self, cx, cy, rx, ry, light_dx=-0.55, light_dy=-0.72, fire_rim_y=None):
        """Shades 'O' pixels around a local anatomical volume center with crisp PMD clusters."""
        x0 = max(0, int(cx - rx - 3))
        x1 = min(self.w, int(cx + rx + 4))
        y0 = max(0, int(cy - ry - 3))
        y1 = min(self.h, int(cy + ry + 4))
        updates = []
        for y in range(y0, y1):
            for x in range(x0, x1):
                if self.grid[y][x] != "O":
                    continue
                nx = (x - cx) / max(1.0, rx)
                ny = (y - cy) / max(1.0, ry)
                if nx * nx + ny * ny > 1.35:
                    continue
                dot = nx * light_dx + ny * light_dy
                col = "O"
                if dot > 0.44:
                    col = "H"
                elif dot < -0.60:
                    col = "u"
                elif dot < -0.18:
                    col = "r"
                if fire_rim_y is not None and abs(y - fire_rim_y) <= 3 and dot > -0.35:
                    col = "H" if col == "O" else ("O" if col == "r" else col)
                updates.append((x, y, col))
        for x, y, col in updates:
            self.grid[y][x] = col

    def to_image(self):
        im = Image.new("RGBA", (self.w, self.h), (0, 0, 0, 0))
        px = im.load()
        for y in range(self.h):
            row = self.grid[y]
            for x in range(self.w):
                ch = row[x]
                if ch != ".":
                    px[x, y] = PAL[ch]
        return im


# ==============================================================================
# TRUE 45-DEGREE GEOMETRIC DIAMONDS, CLAWS, AND MOLTRES-STYLE PMD FIRE WINGS
# ==============================================================================

def draw_sharp_diamond(canvas, cx, cy, kind="solid_lg", c_main="G", c_shade="Y"):
    """
    Draws razor-sharp 45-degree geometric PMD diamond scales (never looking like round '0's!).
    kind:
      - 'solid_lg': 5x5 sharp diamond (G upper-left, Y lower-right facet)
      - 'hollow_lg': 5x5 crisp 1px diamond ring (Y/G border, glowing W inside!)
      - 'solid_sm': 3x3 sharp plus-diamond
      - 'thigh_lg': 3x5 / 5x5 dark amber/umber thigh diamond
      - 'thigh_sm': 3x3 dark thigh diamond
    """
    cx, cy = int(round(cx)), int(round(cy))
    if kind == "solid_lg":
        for dy in range(-2, 3):
            hw = 2 - abs(dy)
            for dx in range(-hw, hw + 1):
                col = c_shade if (dx + dy >= 1) else c_main
                canvas.set_px(cx + dx, cy + dy, col)
    elif kind == "hollow_lg":
        for dy in range(-2, 3):
            hw = 2 - abs(dy)
            for dx in range(-hw, hw + 1):
                if abs(dx) + abs(dy) == 2:
                    canvas.set_px(cx + dx, cy + dy, c_shade if dy >= 0 else c_main)
                else:
                    canvas.set_px(cx + dx, cy + dy, "W")
    elif kind == "solid_sm":
        for dy in range(-1, 2):
            hw = 1 - abs(dy)
            for dx in range(-hw, hw + 1):
                canvas.set_px(cx + dx, cy + dy, c_shade if (dx + dy > 0) else c_main)
    elif kind == "thigh_lg":
        for dy in range(-2, 3):
            hw = 2 - abs(dy)
            for dx in range(-hw, hw + 1):
                if abs(dx) + abs(dy) == 2:
                    canvas.set_px(cx + dx, cy + dy, "u")
                else:
                    canvas.set_px(cx + dx, cy + dy, "a" if dy <= 0 else "r")
    elif kind == "thigh_sm":
        for dx, dy in ((0, -1), (-1, 0), (0, 0), (1, 0), (0, 1)):
            canvas.set_px(cx + dx, cy + dy, "u" if (dx + dy >= 0) else "r")


def make_claw(cx, cy, dx, dy, length=5.0, width=2.4):
    c = PixelCanvas()
    px_perp = -dy
    py_perp = dx
    b1 = (cx + px_perp * width * 0.5, cy + py_perp * width * 0.5)
    b2 = (cx - px_perp * width * 0.5, cy - py_perp * width * 0.5)
    tip = (cx + dx * length, cy + dy * length)
    c.fill_poly([b1, b2, tip], "W")
    for y in range(max(0, int(cy - 8)), min(CELL_H, int(cy + 9))):
        for x in range(max(0, int(cx - 8)), min(CELL_W, int(cx + 9))):
            if c.get_px(x, y) == "W":
                if (x - cx) * 0.35 + (y - cy) * 0.82 > 1.05:
                    c.set_px(x, y, "w")
    c.draw_line_1px(cx, cy, tip[0], tip[1], "W")
    return c.add_1px_outline("K")


def add_heat_curve(heat, pts, radii, intensity=1.0, tip_fade=0.58):
    steps = 52
    n = len(pts) - 1
    for s in range(steps + 1):
        t_all = s / steps * n
        seg = min(n - 1, int(t_all))
        lt = t_all - seg
        p0 = pts[max(0, seg - 1)]
        p1 = pts[seg]
        p2 = pts[seg + 1]
        p3 = pts[min(n, seg + 2)]
        lt2 = lt * lt
        lt3 = lt2 * lt
        cx = 0.5 * ((2 * p1[0]) + (-p0[0] + p2[0]) * lt +
                    (2 * p0[0] - 5 * p1[0] + 4 * p2[0] - p3[0]) * lt2 +
                    (-p0[0] + 3 * p1[0] - 3 * p2[0] + p3[0]) * lt3)
        cy = 0.5 * ((2 * p1[1]) + (-p0[1] + p2[1]) * lt +
                    (2 * p0[1] - 5 * p1[1] + 4 * p2[1] - p3[1]) * lt2 +
                    (-p0[1] + 3 * p1[1] - 3 * p2[1] + p3[1]) * lt3)
        rad = max(0.75, radii[seg] * (1.0 - lt) + radii[seg + 1] * lt)
        prog = s / steps
        local_int = intensity * (1.02 - tip_fade * (prog ** 1.25))
        ri = int(math.ceil(rad)) + 1
        for y in range(max(0, int(cy - ri)), min(CELL_H, int(cy + ri + 1))):
            for x in range(max(0, int(cx - ri)), min(CELL_W, int(cx + ri + 1))):
                d = math.hypot(x - cx, y - cy) / rad
                if d <= 1.0:
                    val = local_int * (1.0 - (d ** 1.85) * 0.86)
                    if val > heat[y][x]:
                        heat[y][x] = val


def carve_heat_notch(heat, pts, radii):
    """Carves scalloped fire notches into the trailing/outer edge so wings look like billowing dragon flames!"""
    steps = 24
    n = len(pts) - 1
    for s in range(steps + 1):
        t_all = s / steps * n
        seg = min(n - 1, int(t_all))
        lt = t_all - seg
        cx = pts[seg][0] * (1 - lt) + pts[seg + 1][0] * lt
        cy = pts[seg][1] * (1 - lt) + pts[seg + 1][1] * lt
        rad = radii[seg] * (1 - lt) + radii[seg + 1] * lt
        ri = int(math.ceil(rad)) + 1
        for y in range(max(0, int(cy - ri)), min(CELL_H, int(cy + ri + 1))):
            for x in range(max(0, int(cx - ri)), min(CELL_W, int(cx + ri + 1))):
                d = math.hypot(x - cx, y - cy) / max(0.5, rad)
                if d < 1.0:
                    heat[y][x] *= d * d * 0.55


def render_moltres_style_fire(heat):
    """
    Authentic #146 Moltres PMD fire ramp:
    Rich crimson-orange outer tongues ('r' -> 'O'), warm golden mid ('Y'),
    blazing yellow core ('G'), and only a tight incandescent heart ('C'/'W')!
    """
    c = PixelCanvas()
    for y in range(CELL_H):
        for x in range(CELL_W):
            h = heat[y][x]
            if h < 0.16:
                continue
            if h >= 1.06:
                c.grid[y][x] = "W"
            elif h >= 0.94:
                c.grid[y][x] = "C"
            elif h >= 0.72:
                c.grid[y][x] = "G"
            elif h >= 0.53:
                c.grid[y][x] = "Y"
            elif h >= 0.32:
                c.grid[y][x] = "O"
            else:
                c.grid[y][x] = "r"
    # Remove isolated 1px noise
    cleaned = PixelCanvas()
    cleaned.composite(c)
    for y in range(1, CELL_H - 1):
        for x in range(1, CELL_W - 1):
            if c.grid[y][x] != ".":
                nb = sum(
                    1 for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1), (-1, -1), (1, -1), (-1, 1), (1, 1))
                    if c.grid[y + dy][x + dx] != "."
                )
                if nb == 0:
                    cleaned.grid[y][x] = "."
    return cleaned


def build_dragon_fire_wing(root_x, root_y, side_sign, span, lift, frame, scale=1.0):
    """
    Sculpts an authentic S-CURVED Gigantamax Charizard dragon wing of roaring fire!
    Rises from the shoulder to an arched dragon-wing crest ("elbow"), sweeps sinuously
    outward & upward into undulating flame tongues, with scalloped trailing fire lobes
    and noticeable 4-frame wing-surge & rolling wave motion!
    """
    heat = [[0.0 for _ in range(CELL_W)] for _ in range(CELL_H)]
    ph = (frame / 4.0) * math.tau
    # Strong, readable 4-frame wing beat / surge!
    beat_y = [0.0, -3.2, -1.8, 2.0][frame] * scale
    flare_x = [0.0, 1.5, 3.0, -0.8][frame] * side_sign * scale
    w_sin = math.sin(ph) * 2.2 * scale
    w_cos = math.cos(ph) * 2.2 * scale

    sx = side_sign * span * scale
    ly = lift * scale

    # 1. Arched S-curve leading dragon-wing ridge (shoulder -> high arch elbow -> sweeping curling apex!)
    add_heat_curve(
        heat,
        [
            (root_x, root_y + 1),
            (root_x + sx * 0.24, root_y - ly * 0.58 + beat_y * 0.5),
            (root_x + sx * 0.58, root_y - ly * 0.88 + beat_y * 0.85 + w_sin * 0.5),
            (root_x + sx * 0.86 + flare_x * 0.7, root_y - ly * 0.78 + beat_y - w_cos * 0.7),
            (root_x + sx * 1.06 + flare_x, root_y - ly * 1.04 + beat_y + w_sin),
        ],
        [4.8 * scale, 6.2 * scale, 5.8 * scale, 3.8 * scale, 1.2],
        intensity=1.04,
        tip_fade=0.62,
    )

    # 2. Soaring upper elbow flame crown (the tall jagged fire lick rising from the wing arch!)
    add_heat_curve(
        heat,
        [
            (root_x + sx * 0.36, root_y - ly * 0.68 + beat_y * 0.6),
            (root_x + sx * 0.50, root_y - ly * 1.06 + beat_y * 0.9 - w_cos * 0.6),
            (root_x + sx * 0.64 + flare_x * 0.4, root_y - ly * 1.24 + beat_y + w_sin * 0.8),
        ],
        [4.0 * scale, 2.6 * scale, 1.0],
        intensity=0.90,
        tip_fade=0.66,
    )

    # 3. Broad billowing mid-wing fire membrane & sweeping outer tongue
    add_heat_curve(
        heat,
        [
            (root_x + sx * 0.16, root_y + 2),
            (root_x + sx * 0.46, root_y - ly * 0.36 + beat_y * 0.6),
            (root_x + sx * 0.78 + flare_x * 0.6, root_y - ly * 0.42 + beat_y * 0.9 + w_cos * 0.8),
            (root_x + sx * 1.10 + flare_x, root_y - ly * 0.56 + beat_y - w_sin * 0.9),
        ],
        [5.2 * scale, 6.5 * scale, 4.6 * scale, 1.2],
        intensity=1.00,
        tip_fade=0.60,
    )

    # 4. Scalloped lower trailing dragon-wing fire plumes (3 distinct curved trailing tongues!)
    add_heat_curve(
        heat,
        [
            (root_x + sx * 0.22, root_y + 3),
            (root_x + sx * 0.50, root_y - ly * 0.06 + beat_y * 0.5),
            (root_x + sx * 0.78 + flare_x * 0.5, root_y - ly * 0.10 + beat_y * 0.7 - w_sin * 0.7),
            (root_x + sx * 0.96 + flare_x * 0.7, root_y - ly * 0.22 + beat_y + w_cos * 0.8),
        ],
        [4.5 * scale, 4.8 * scale, 3.2 * scale, 1.1],
        intensity=0.88,
        tip_fade=0.62,
    )
    add_heat_curve(
        heat,
        [
            (root_x + sx * 0.28, root_y + 2),
            (root_x + sx * 0.44, root_y + 4 + beat_y * 0.4),
            (root_x + sx * 0.62 + flare_x * 0.3, root_y + 3 + beat_y * 0.6 + w_cos * 0.6),
        ],
        [3.6 * scale, 2.8 * scale, 1.1],
        intensity=0.80,
        tip_fade=0.62,
    )

    # Carve 2 subtle scalloped notches along outer/lower edge so individual flame tongues pop!
    carve_heat_notch(
        heat,
        [(root_x + sx * 1.02 + flare_x, root_y - ly * 0.78 + beat_y), (root_x + sx * 0.86 + flare_x * 0.6, root_y - ly * 0.62 + beat_y)],
        [2.2 * scale, 1.4 * scale],
    )
    carve_heat_notch(
        heat,
        [(root_x + sx * 0.96 + flare_x * 0.8, root_y - ly * 0.36 + beat_y), (root_x + sx * 0.76 + flare_x * 0.5, root_y - ly * 0.26 + beat_y)],
        [2.0 * scale, 1.3 * scale],
    )

    c = render_moltres_style_fire(heat)

    # Animated rising pixel embers detaching and floating upward across frames 0..3!
    emb1_t = (frame / 4.0)
    ex1 = int(round(root_x + sx * (0.68 + 0.08 * emb1_t) + flare_x * 0.5))
    ey1 = int(round(root_y - ly * 1.18 - emb1_t * 6.0 + beat_y * 0.5))
    c.set_px(ex1, ey1, "G" if frame < 2 else ("O" if frame == 2 else "r"))
    if frame < 2:
        c.set_px(ex1, ey1 + 1, "O")

    emb2_t = ((frame + 2) % 4) / 4.0
    ex2 = int(round(root_x + sx * (1.02 + 0.08 * emb2_t) + flare_x * 0.8))
    ey2 = int(round(root_y - ly * 0.88 - emb2_t * 5.0 + beat_y * 0.5))
    c.set_px(ex2, ey2, "G" if emb2_t < 0.5 else "O")

    return c


def build_curved_shoulder_mantle(cx, cy, rx, dip_y, frame):
    """
    Organic U-curved shoulder fire mantle:
    curves naturally down across the spine/neck base and sweeps up into the left & right wing roots!
    """
    heat = [[0.0 for _ in range(CELL_W)] for _ in range(CELL_H)]
    ph = (frame / 4.0) * math.tau
    # Continuous fiery saddle across center spine / collar dip
    add_heat_curve(
        heat,
        [(cx - rx * 0.45, cy + dip_y * 0.6), (cx, cy + dip_y + 0.6), (cx + rx * 0.45, cy + dip_y * 0.6)],
        [2.8, 2.5, 2.8],
        intensity=0.88,
        tip_fade=0.15,
    )
    # Left & right curved shoulder fire arcs
    for side in (-1, 1):
        add_heat_curve(
            heat,
            [
                (cx + side * 1.5, cy + dip_y),
                (cx + side * rx * 0.55, cy + dip_y * 0.35 - 1.5),
                (cx + side * rx, cy - 3.5 + math.sin(ph + side) * 1.2),
            ],
            [2.6, 3.6, 3.0],
            intensity=0.96,
            tip_fade=0.35,
        )
        # 2 organic diagonal flame licks curving outward toward wings
        for k, frac in enumerate((0.45, 0.82)):
            bx = cx + side * rx * frac
            by = cy + dip_y * (1.0 - frac) - 0.5
            h_lick = (5.0 + k * 2.2) + math.sin(ph + side * 1.4 + k * 2.1) * 1.6
            add_heat_curve(
                heat,
                [(bx, by), (bx + side * 2.0, by - h_lick * 0.55), (bx + side * 3.5, by - h_lick)],
                [2.5, 1.8, 0.85],
                intensity=0.94,
                tip_fade=0.60,
            )
    return render_moltres_style_fire(heat)


def build_sinuous_horn_flame(hx, hy, dir_x, dir_y, length, frame, phase_offset=0.0):
    """S-curved streaming flame trailing organically from Charizard's physical horn tips!"""
    heat = [[0.0 for _ in range(CELL_W)] for _ in range(CELL_H)]
    ph = (frame / 4.0) * math.tau + phase_offset
    perp_x, perp_y = -dir_y, dir_x
    w1 = math.sin(ph) * 1.4
    w2 = -math.cos(ph) * 1.8
    add_heat_curve(
        heat,
        [
            (hx, hy),
            (hx + dir_x * length * 0.42 + perp_x * w1 * 0.6, hy + dir_y * length * 0.42 + perp_y * w1 * 0.6 - 0.8),
            (hx + dir_x * length * 0.78 + perp_x * w2 * 0.7, hy + dir_y * length * 0.78 + perp_y * w2 * 0.7 - 1.5),
            (hx + dir_x * length + perp_x * w1 * 0.9, hy + dir_y * length + perp_y * w1 * 0.9 - 2.4),
        ],
        [2.0, 1.8, 1.3, 0.75],
        intensity=0.98,
        tip_fade=0.58,
    )
    return render_moltres_style_fire(heat)


def build_tail_flame_and_dynamax_clouds(tx, ty, frame, tilt_x=0.0):
    """
    Roaring vertical tail flame + clean 3-cloud swirling crimson-magenta Dynamax ring
    wrapping in 3D around the base/mid of the tail flame (zero dark stray pixels inside fire core!).
    """
    ph = (frame / 4.0) * math.tau
    heat = [[0.0 for _ in range(CELL_W)] for _ in range(CELL_H)]
    wob = math.sin(ph) * 1.8
    wob2 = math.cos(ph) * 1.6
    h_boost = [0.0, -2.5, -1.5, 1.0][frame]

    add_heat_curve(
        heat,
        [
            (tx, ty + 1),
            (tx + tilt_x * 0.35 + wob * 0.5, ty - 6 + h_boost * 0.4),
            (tx + tilt_x * 0.75 - wob2 * 0.8, ty - 13 + h_boost * 0.8),
            (tx + tilt_x + wob * 0.9, ty - 19 + h_boost),
        ],
        [4.0, 4.6, 3.0, 1.0],
        intensity=1.06,
        tip_fade=0.55,
    )
    add_heat_curve(
        heat,
        [(tx - 1, ty - 2), (tx - 4.2 + wob2 * 0.5, ty - 8 + h_boost * 0.5), (tx - 3.2, ty - 13 + h_boost * 0.6)],
        [2.6, 2.0, 0.85],
        intensity=0.88,
        tip_fade=0.60,
    )
    add_heat_curve(
        heat,
        [(tx + 1, ty - 3), (tx + 4.2 - wob2 * 0.5, ty - 9 + h_boost * 0.5), (tx + 3.2, ty - 14 + h_boost * 0.6)],
        [2.6, 2.0, 0.85],
        intensity=0.88,
        tip_fade=0.60,
    )
    flame_canvas = render_moltres_style_fire(heat)

    # Orbiting 3-cloud crimson-pink Dynamax ring around (tx, ty - 4.5)
    ring_cx = tx + tilt_x * 0.25
    ring_cy = ty - 4.5 + h_boost * 0.25
    rx_orbit = 8.4
    ry_orbit = 2.6

    back_clouds = PixelCanvas()
    front_clouds = PixelCanvas()

    # Crisp swirling magenta-crimson energy arc
    for step in range(32):
        ang = (step / 32.0) * math.tau
        px = ring_cx + math.cos(ang) * rx_orbit
        py = ring_cy + math.sin(ang) * ry_orbit
        if math.sin(ang) >= 0.15:
            front_clouds.set_px(px, py, "M")
            front_clouds.set_px(px, py + 1, "m")
        elif math.sin(ang) <= -0.15:
            back_clouds.set_px(px, py, "m")

    # 3 orbiting Dynamax cloud puffs advancing 1/3 revolution over 4 frames for a 100% seamless loop!
    base_angle = 0.25 + (frame / 4.0) * (math.tau / 3.0)
    for k in range(3):
        ang = base_angle + k * (math.tau / 3.0)
        cx = ring_cx + math.cos(ang) * rx_orbit
        cy = ring_cy + math.sin(ang) * ry_orbit
        is_front = math.sin(ang) >= 0.0
        target = front_clouds if is_front else back_clouds
        r_puff = 2.6 if is_front else 2.0
        target.fill_ellipse(cx, cy, r_puff + 0.8, r_puff * 0.78 + 0.6, "m")
        target.fill_ellipse(cx, cy - 0.3, r_puff, r_puff * 0.68, "M")
        if is_front:
            target.set_px(cx - 1, cy - 1, "P")
            target.set_px(cx, cy - 1, "P")
            target.set_px(cx + 1, cy, "P")

    out = PixelCanvas()
    out.composite(back_clouds)
    out.composite(flame_canvas)
    out.composite(front_clouds)
    return out


def build_foot(cx, cy, spread_dir=0.0, claw_angles=((-0.45, 0.9), (0.0, 1.0), (0.45, 0.9))):
    foot = PixelCanvas()
    foot.fill_ellipse(cx, cy - 2, 6.2, 3.2, "O")
    foot.shade_region(cx, cy - 2, 6.2, 3.2)
    foot_out = foot.add_1px_outline("K")
    for idx, (cdx, cdy) in enumerate(claw_angles):
        ox = cx + (idx - 1) * 3.6 + spread_dir * 0.7
        oy = cy - 0.5 + (0.6 if idx == 1 else 0.0)
        mag = math.hypot(cdx, cdy)
        cl = make_claw(ox, oy, cdx / mag, cdy / mag, length=4.8 if idx == 1 else 4.2, width=2.4)
        foot_out.composite(cl)
    return foot_out


def build_hand_with_claws(hx, hy, aim_dx, aim_dy, scale=1.0):
    hand = PixelCanvas()
    hand.fill_ellipse(hx, hy, 3.7 * scale, 3.1 * scale, "O")
    hand.shade_region(hx, hy, 3.7 * scale, 3.1 * scale)
    out = hand.add_1px_outline("K")
    base_ang = math.atan2(aim_dy, aim_dx)
    for k in (-1, 0, 1):
        ang = base_ang + k * 0.36
        ox = hx + math.cos(ang) * 2.3 * scale - math.sin(base_ang) * k * 1.1 * scale
        oy = hy + math.sin(ang) * 2.3 * scale + math.cos(base_ang) * k * 1.1 * scale
        cl = make_claw(ox, oy, math.cos(ang), math.sin(ang), length=(4.3 if k == 0 else 3.7) * scale, width=2.0 * scale)
        out.composite(cl)
    return out


def paint_glowing_belly(canvas, bx, by, rx, ry, diamond_shift_x=0.0, angle_deg=0.0, frame=0, side_clip=False):
    """
    Paints Gigantamax Charizard's iconic glowing pale white-cream pear belly reaching smoothly
    up to the upper chest, with razor-sharp 45° golden-yellow diamond scale markings!
    """
    ang = math.radians(angle_deg)
    ca, sa = math.cos(ang), math.sin(ang)
    rmax = int(math.ceil(max(rx, ry))) + 4
    for y in range(max(0, int(by - rmax)), min(CELL_H, int(by + rmax + 1))):
        for x in range(max(0, int(bx - rmax)), min(CELL_W, int(bx + rmax + 1))):
            if canvas.get_px(x, y) == ".":
                continue
            dx = x - bx
            dy = y - by
            px = dx * ca + dy * sa
            py = -dx * sa + dy * ca
            # Pear-shaped taper: narrower toward upper chest (py < 0), broad & round below (py > 0)
            taper = 1.0 + 0.26 * (py / max(1.0, ry))
            d2 = (px / (rx * max(0.50, taper))) ** 2 + (py / ry) ** 2
            if d2 <= 1.0:
                if py / ry > 0.74 or (d2 > 0.85 and py > 1):
                    canvas.set_px(x, y, "w")  # Cool PMD white shadow at under-belly curve
                elif py / ry < -0.52 or (d2 > 0.78 and py < 0):
                    canvas.set_px(x, y, "C")  # Warm incandescent cream near chest fire
                else:
                    canvas.set_px(x, y, "W")  # Pure glowing pale-white belly!

    # Pulse brightness on frame 1 & 2 (roar peak!)
    c_hi = "G"
    c_mid = "G" if frame == 2 else "Y"

    dcx = bx + diamond_shift_x
    dcy = by + ry * 0.25
    if side_clip:
        # Side profile view of the diamond cluster along the curved front belly!
        draw_sharp_diamond(canvas, dcx + 1, dcy - 3, "hollow_lg", c_hi, "Y")
        draw_sharp_diamond(canvas, dcx - 2, dcy + 2, "solid_lg", c_hi, c_mid)
        draw_sharp_diamond(canvas, dcx + 2, dcy + 4, "solid_sm", c_hi, "Y")
        draw_sharp_diamond(canvas, dcx - 3, dcy - 2, "solid_sm", "Y", "Y")
    else:
        # Iconic V/arc cluster of sharp 45-deg geometric diamonds matching the official artwork!
        draw_sharp_diamond(canvas, dcx + 3, dcy - 3, "hollow_lg", c_hi, "Y")
        draw_sharp_diamond(canvas, dcx - 3, dcy - 2, "solid_lg", c_hi, c_mid)
        draw_sharp_diamond(canvas, dcx + 1, dcy + 3, "solid_lg", c_hi, c_mid)
        draw_sharp_diamond(canvas, dcx - 5, dcy + 3, "solid_sm", "Y", "Y")
        draw_sharp_diamond(canvas, dcx + 6, dcy + 1, "solid_sm", c_hi, "Y")
        draw_sharp_diamond(canvas, dcx - 2, dcy + 6, "solid_sm", "Y", "Y")

    # Tiny glowing diamond flecks near upper chest border (exact reference artwork detail!)
    canvas.set_px(bx - 2 + diamond_shift_x * 0.4, by - ry * 0.78, "C")
    canvas.set_px(bx + 2 + diamond_shift_x * 0.4, by - ry * 0.84, "W")


# ==============================================================================
# UNIFIED DIRECTIONAL RENDERERS (ROWS 0..4)
# ==============================================================================

def render_row0_south(frame):
    """Row 0: South / Front view — Unified silhouette, fierce draconic snout, S-curved fire wings!"""
    breathe_y = [0, -1, -2, 0][frame]
    belly_swell = [0.0, 0.5, 0.8, 0.0][frame]
    arm_dy = [0, -1, -1, 1][frame]
    arm_dx = [0, 1, 1, 0][frame]
    jaw_open = 1 if frame == 2 else 0
    out = PixelCanvas()

    # 1. Back Layer: Curved Tail + Roaring Tail Flame & 3 Orbiting Dynamax Clouds + S-Curved Fire Wings!
    tail = PixelCanvas()
    tail.fill_tube([(55, 51), (67, 50), (74, 44 + breathe_y)], [5.0, 3.6, 2.3], "O")
    tail.shade_region(65, 48, 11, 6)
    tail_fx = build_tail_flame_and_dynamax_clouds(75, 42 + breathe_y, frame, tilt_x=1.4)

    wing_l = build_dragon_fire_wing(40, 33 + breathe_y, -1, span=34, lift=22, frame=frame)
    wing_r = build_dragon_fire_wing(55, 33 + breathe_y, +1, span=34, lift=22, frame=(frame + 1) % 4)

    out.composite(wing_l)
    out.composite(wing_r)
    out.composite(tail.add_1px_outline("K"))
    out.composite(tail_fx)

    # 2. Streaming sinuous horn flames (behind horns/head)
    out.composite(build_sinuous_horn_flame(42, 10 + breathe_y, -1.0, -0.30, 9.0, frame, 0.0))
    out.composite(build_sinuous_horn_flame(53, 10 + breathe_y, +1.0, -0.30, 9.0, frame, 1.8))

    # 3. UNIFIED Body Silhouette (Thighs + Pear Torso + Chest + Arched Neck + Horn Stubs merged cleanly!)
    body = PixelCanvas()
    # Thighs (keep hip centers dynamic while feet stay planted!)
    body.fill_ellipse(34.5, 50 + breathe_y * 0.4, 7.0, 7.8, "O", angle_deg=14)
    body.fill_ellipse(60.5, 50 + breathe_y * 0.4, 7.0, 7.8, "O", angle_deg=-14)
    # Pear lower torso & upper chest
    body.fill_ellipse(47.5, 45 + breathe_y, 14.5 + belly_swell, 14.2, "O")
    body.fill_ellipse(47.5, 34 + breathe_y, 10.8, 8.8, "O")
    # Arched draconic neck seamlessly attached to chest!
    body.fill_tube([(47.5, 31 + breathe_y), (47.5, 23 + breathe_y), (47.5, 16 + breathe_y)], [5.2, 4.0, 3.6], "O")
    # Crown & twin physical horn bases
    body.fill_ellipse(47.5, 13.5 + breathe_y, 5.2, 4.2, "O")
    body.draw_line_1px(44, 11 + breathe_y, 41, 9 + breathe_y, "O")
    body.draw_line_1px(44, 12 + breathe_y, 42, 10 + breathe_y, "H")
    body.draw_line_1px(51, 11 + breathe_y, 54, 9 + breathe_y, "O")
    body.draw_line_1px(51, 12 + breathe_y, 53, 10 + breathe_y, "O")

    # Volume shading by anatomical region
    body.shade_region(34.5, 50 + breathe_y * 0.4, 7.0, 7.8)
    body.shade_region(60.5, 50 + breathe_y * 0.4, 7.0, 7.8)
    body.shade_region(47.5, 43 + breathe_y, 14.8, 15.0, fire_rim_y=29 + breathe_y)
    # Dramatic upward-lit neck shadow under chin (matching official artwork!)
    body.fill_ellipse(47.5, 22 + breathe_y, 2.8, 3.8, "r")
    body.fill_ellipse(47.5, 20.5 + breathe_y, 2.0, 2.2, "u")

    # Thigh diamond scale markings
    draw_sharp_diamond(body, 31, 49 + breathe_y * 0.4, "thigh_sm")
    draw_sharp_diamond(body, 34, 52 + breathe_y * 0.4, "thigh_lg")
    draw_sharp_diamond(body, 64, 49 + breathe_y * 0.4, "thigh_sm")
    draw_sharp_diamond(body, 61, 52 + breathe_y * 0.4, "thigh_lg")

    # Glowing pale cream-white pear belly reaching high up chest + sharp 45-deg golden diamonds!
    paint_glowing_belly(body, 47.5, 43.5 + breathe_y, 10.6 + belly_swell * 0.6, 13.5, 0.0, 0.0, frame)

    body_out = body.add_1px_outline("K")

    # Partial PMD inner thigh crease lines (4px crisp separation instead of closed black circles!)
    for dy_c in range(4):
        body_out.set_px(37, 46 + dy_c + breathe_y, "K")
        body_out.set_px(58, 46 + dy_c + breathe_y, "K")

    # Fierce Sculpted Front Dragon Head: angry '\ /' dragon brow, eyes INSIDE skull, tapered muzzle & fangs!
    hy = int(9 + breathe_y)
    front_face_14 = [
        ".KK........KK.",
        ".KHK.KKKK.KHK.",
        "..KHOOOOOOHK..",
        "..KHKOOOOOKHK.",
        "..KWGOOOOGWK..",
        "..KOKHOOOHKOK.",
        "...KOKOOOKOK..",
        "...KOWGGGWOK..",
    ]
    front_chin_normal = [
        "...KuurrruuK..",
        "....KOOOOOK...",
        ".....KKKKK....",
    ]
    front_chin_roar = [
        "...KWGGGGGWK..",
        "....KWCCCWK...",
        "....KOOOOOK...",
        ".....KKKKK....",
    ]

    # 4. Rock-solid Planted Feet (y=60.0 NEVER shifts -> heavy grounded kaiju feel!)
    foot_l = build_foot(33.5, 60.0, spread_dir=-1.0, claw_angles=((-0.55, 0.85), (-0.15, 1.0), (0.30, 0.95)))
    foot_r = build_foot(61.5, 60.0, spread_dir=+1.0, claw_angles=((-0.30, 0.95), (0.15, 1.0), (0.55, 0.85)))

    # Compose curved shoulder fire mantle around neck base!
    mantle = build_curved_shoulder_mantle(47.5, 28.5 + breathe_y, rx=11.0, dip_y=1.4, frame=frame)

    out.composite(body_out)
    out.composite(foot_l)
    out.composite(foot_r)
    out.composite(mantle)

    # Re-stamp upper neck & head over mantle center so neck emerges cleanly out of the shoulder flames!
    neck_over = PixelCanvas()
    neck_over.fill_tube([(47.5, 25 + breathe_y), (47.5, 17 + breathe_y)], [3.9, 3.5], "r")
    neck_over.fill_ellipse(47.5, 21.5 + breathe_y, 2.2, 3.0, "u")
    neck_over_out = neck_over.add_1px_outline("K")
    for x_clear in range(43, 53):
        for y_clear in range(25 + breathe_y, 30 + breathe_y):
            if neck_over_out.get_px(x_clear, y_clear) == "K":
                neck_over_out.clear_px(x_clear, y_clear)
    out.composite(neck_over_out)
    out.stamp(41, hy, front_face_14)
    if jaw_open:
        out.stamp(41, hy + 8, front_chin_roar)
        out.set_px(53, hy + 7, "G")
        out.set_px(54, hy + 6, "O")
    else:
        out.stamp(41, hy + 8, front_chin_normal)

    # 5. Fierce Forward Arms & 3 Giant White Claws
    arm_l = PixelCanvas()
    arm_l.fill_tube([(38, 33 + breathe_y), (32 - arm_dx, 36 + breathe_y + arm_dy), (31 - arm_dx, 39 + breathe_y + arm_dy)], [3.6, 3.2, 2.8], "O")
    arm_l.shade_region(34, 36 + breathe_y, 5, 5)
    arm_l_out = arm_l.add_1px_outline("K")
    # Remove inner shoulder seam pixel for smooth join
    arm_l_out.set_px(39, 33 + breathe_y, "O")
    arm_l_out.set_px(39, 34 + breathe_y, "r")
    out.composite(arm_l_out)
    out.composite(build_hand_with_claws(31 - arm_dx, 40 + breathe_y + arm_dy, -0.35, 0.92, scale=0.96))

    arm_r = PixelCanvas()
    arm_r.fill_tube([(57, 33 + breathe_y), (63 + arm_dx, 36 + breathe_y + arm_dy), (64 + arm_dx, 39 + breathe_y + arm_dy)], [3.6, 3.2, 2.8], "O")
    arm_r.shade_region(61, 36 + breathe_y, 5, 5)
    arm_r_out = arm_r.add_1px_outline("K")
    arm_r_out.set_px(56, 33 + breathe_y, "O")
    arm_r_out.set_px(56, 34 + breathe_y, "r")
    out.composite(arm_r_out)
    out.composite(build_hand_with_claws(64 + arm_dx, 40 + breathe_y + arm_dy, +0.35, 0.92, scale=0.96))

    return out


def render_row1_southeast(frame):
    """
    Row 1: South-East / 3/4 Front-Right view (and mirrored -> Row 7 South-West, matching the
    EXACT angle & composition of the uploaded Gigantamax Charizard reference artwork!).
    """
    breathe_y = [0, -1, -2, 0][frame]
    belly_swell = [0.0, 0.5, 0.8, 0.0][frame]
    arm_dy = [0, -1, -1, 1][frame]
    arm_thrust = [0, 1, 1, 0][frame]
    jaw_open = 1 if frame == 2 else 0
    out = PixelCanvas()

    # 1. Colossal S-Curved Blazing Fire Wings (Far right wing + Massive sweeping near-left wing!)
    wing_far = build_dragon_fire_wing(57, 32 + breathe_y, +1, span=30, lift=19, frame=(frame + 2) % 4, scale=0.88)
    wing_near = build_dragon_fire_wing(42, 31 + breathe_y, -1, span=36, lift=25, frame=frame, scale=1.04)
    out.composite(wing_far)
    out.composite(wing_near)

    # 2. Thick Curved Tail + Pale Underside + Roaring Tail Flame & 3 Dynamax Crimson Clouds!
    tail = PixelCanvas()
    tail.fill_tube(
        [(39, 53), (28, 52), (22, 46 + breathe_y * 0.5), (21, 39 + breathe_y)],
        [5.6, 4.4, 3.3, 2.3],
        "O",
    )
    tail.shade_region(30, 48, 12, 8)
    for ty_u in range(47, 56):
        for tx_u in range(21, 37):
            if tail.get_px(tx_u, ty_u) in ("r", "u") and tail.get_px(tx_u, ty_u + 1) == ".":
                tail.set_px(tx_u, ty_u, "W")
                if tail.get_px(tx_u, ty_u - 1) in ("r", "u", "O"):
                    tail.set_px(tx_u, ty_u - 1, "C")
    out.composite(tail.add_1px_outline("K"))
    out.composite(build_tail_flame_and_dynamax_clouds(21, 37 + breathe_y, frame, tilt_x=-1.0))

    # 3. Far Leg, Planted Far Foot & Far Forearm
    far_foot = build_foot(63.5, 58.5, spread_dir=+1.0, claw_angles=((0.2, 0.98), (0.6, 0.8), (0.85, 0.55)))
    far_arm = PixelCanvas()
    far_arm.fill_tube([(58, 35 + breathe_y), (66, 37 + breathe_y + arm_dy), (70 + arm_thrust, 38 + breathe_y + arm_dy)], [3.2, 2.7, 2.3], "O")
    far_arm.shade_region(64, 36 + breathe_y, 7, 4)
    out.composite(far_arm.add_1px_outline("K"))
    out.composite(build_hand_with_claws(71 + arm_thrust, 39 + breathe_y + arm_dy, 0.85, 0.52, scale=0.82))

    # 4. Streaming S-curved horn flames trailing top-left from dragon horns
    out.composite(build_sinuous_horn_flame(47, 8 + breathe_y, -1.0, -0.15, 11.0, frame, 0.0))
    out.composite(build_sinuous_horn_flame(50, 7 + breathe_y, -0.95, -0.35, 9.0, frame, 1.6))

    # 5. UNIFIED 3/4 Body (Far Thigh + Massive Pear Torso + Near Muscular Thigh + Arched Neck!)
    body = PixelCanvas()
    body.fill_ellipse(61, 49 + breathe_y * 0.4, 6.0, 7.2, "O", angle_deg=-15)
    body.fill_ellipse(49.5, 45 + breathe_y, 14.8 + belly_swell, 14.2, "O", angle_deg=-10)
    body.fill_ellipse(47.5, 34 + breathe_y, 10.5, 8.5, "O")
    body.fill_ellipse(41.5, 50 + breathe_y * 0.4, 7.8, 8.8, "O", angle_deg=14)
    body.fill_tube(
        [(48, 30 + breathe_y), (49, 22 + breathe_y), (50.5, 15 + breathe_y), (52, 11 + breathe_y)],
        [5.0, 3.9, 3.4, 3.1],
        "O",
    )

    body.shade_region(61, 49 + breathe_y * 0.4, 6.0, 7.2)
    body.shade_region(50, 43 + breathe_y, 15.0, 15.0, fire_rim_y=28 + breathe_y)
    body.shade_region(41.5, 50 + breathe_y * 0.4, 7.8, 8.8)

    # Dramatic dark throat/neck shadow lit from below by shoulder flames!
    for ny in range(12 + breathe_y, 26 + breathe_y):
        for nx in range(47, 56):
            if body.get_px(nx, ny) != "." and nx >= 50:
                body.set_px(nx, ny, "r" if ny > 19 + breathe_y else "u")

    # Glowing 3/4 Pale Belly reaching high up chest + sharp 45-deg golden diamond cluster!
    paint_glowing_belly(body, 53.5, 43.8 + breathe_y, 10.0 + belly_swell * 0.6, 13.5, 1.2, -8, frame)

    # Re-assert near muscular thigh overlap over left edge of belly + 4 thigh diamond markings!
    near_thigh_mask = PixelCanvas()
    near_thigh_mask.fill_ellipse(41.5, 50 + breathe_y * 0.4, 7.6, 8.6, "O", angle_deg=14)
    near_thigh_mask.shade_region(41.5, 50 + breathe_y * 0.4, 7.6, 8.6)
    draw_sharp_diamond(near_thigh_mask, 38, 48 + breathe_y * 0.4, "thigh_sm")
    draw_sharp_diamond(near_thigh_mask, 42, 49 + breathe_y * 0.4, "thigh_sm")
    draw_sharp_diamond(near_thigh_mask, 37, 52 + breathe_y * 0.4, "thigh_sm")
    draw_sharp_diamond(near_thigh_mask, 41, 53 + breathe_y * 0.4, "thigh_lg")
    body.composite(near_thigh_mask)

    body_out = body.add_1px_outline("K")
    # Crisp partial inner thigh contour separating near thigh from glowing white belly!
    for dy_c in range(7):
        body_out.set_px(48 + (1 if dy_c > 3 else 0), 46 + dy_c + breathe_y, "K")

    out.composite(far_foot)
    out.composite(body_out)
    # Planted Near Giant Foot (locked at y=61.0!)
    out.composite(build_foot(40.0, 61.0, spread_dir=-0.3, claw_angles=((-0.45, 0.9), (0.05, 1.0), (0.48, 0.88))))

    # 6. Curved Shoulder Fire Mantle + Seamless Long-Snouted 3/4 Open-Jaw Charizard Head!
    out.composite(build_curved_shoulder_mantle(48.0, 28.5 + breathe_y, rx=9.5, dip_y=1.3, frame=frame))

    # Seamless head->neck flow (NO internal vertical black line!) + projecting hooked Charizard snout!
    hy = int(5 + breathe_y)
    if not jaw_open:
        head_se = [
            "..KK..KK..........",
            "..KHOOHKK.........",
            "...KHOOOOOOHKK....",
            "...KOOOOKGWHOOOHK.",
            "....KOOOOKOOOOOKHK",
            "....KOOOrruWWOOOWK",
            "....KOOruuuGGGWK..",
            "....KOrruuuWOOOK..",
            "....KOrruuKKKKK...",
        ]
    else:
        head_se = [
            "..KK..KK..........",
            "..KHOOHKK.........",
            "...KHOOOOOOHKK....",
            "...KOOOOKGWHOOOHK.",
            "....KOOOOKOOOOOKHK",
            "....KOOOrruWWOOOWK",
            "....KOOruuuGGGGY..",
            "....KOrruuuGGC....",
            "....KOrruuKWGWWK..",
            "....KOrru..KOOOK..",
            "............KKK...",
        ]
    out.stamp(45, hy, head_se)
    # Smooth back-of-neck transition where stamp meets outlined neck tube
    for ny_fix in range(hy + 4, hy + 9):
        if out.get_px(49, ny_fix) == "K":
            out.set_px(49, ny_fix, "O")
    if jaw_open:
        out.set_px(63, hy + 6, "G")
        out.set_px(64, hy + 5, "O")

    # 7. Fierce Foreground Near Arm & 3 Giant White Claws thrust forward (matching reference pose!)
    near_arm = PixelCanvas()
    near_arm.fill_tube(
        [(43, 33 + breathe_y), (39, 35 + breathe_y + arm_dy), (40 + arm_thrust, 38 + breathe_y + arm_dy)],
        [4.2, 3.6, 3.2],
        "O",
    )
    near_arm.shade_region(40, 35 + breathe_y, 5, 5)
    near_arm_out = near_arm.add_1px_outline("K")
    near_arm_out.set_px(44, 33 + breathe_y, "H")
    near_arm_out.set_px(44, 34 + breathe_y, "O")
    out.composite(near_arm_out)
    out.composite(build_hand_with_claws(41 + arm_thrust, 39 + breathe_y + arm_dy, 0.25, 0.95, scale=1.05))

    return out


def render_row2_east(frame):
    """Row 2: East / Side Profile facing Right (mirrored -> Row 6 West)."""
    breathe_y = [0, -1, -2, 0][frame]
    belly_swell = [0.0, 0.5, 0.8, 0.0][frame]
    arm_dy = [0, -1, -1, 1][frame]
    arm_thrust = [0, 1, 1, 0][frame]
    jaw_open = 1 if frame == 2 else 0
    out = PixelCanvas()

    # 1. Twin Sweeping Side Dragon Fire Wings
    wing_far = build_dragon_fire_wing(48, 29 + breathe_y, -1, span=29, lift=23, frame=(frame + 2) % 4, scale=0.84)
    wing_near = build_dragon_fire_wing(45, 32 + breathe_y, -1, span=35, lift=24, frame=frame, scale=1.04)
    out.composite(wing_far)
    out.composite(wing_near)

    # 2. Far Foot slightly offset
    out.composite(build_foot(57.5, 58.5, spread_dir=+1.0, claw_angles=((0.55, 0.82), (0.78, 0.62), (0.92, 0.38))))

    # 3. Streaming S-curved horn flames trailing left from dragon horns
    out.composite(build_sinuous_horn_flame(51, 8 + breathe_y, -1.0, -0.12, 12.0, frame, 0.0))

    # 4. UNIFIED Side Profile Body (Sweeping Tail + Pear Torso + Muscular Thigh + S-Curved Neck!)
    body = PixelCanvas()
    body.fill_tube(
        [(42, 51), (28, 53), (19, 48 + breathe_y * 0.5), (16, 40 + breathe_y)],
        [6.2, 4.8, 3.6, 2.4],
        "O",
    )
    body.fill_ellipse(50.5, 45 + breathe_y, 13.5 + belly_swell, 14.0, "O", angle_deg=-14)
    body.fill_ellipse(49.5, 34 + breathe_y, 9.8, 8.5, "O", angle_deg=-10)
    body.fill_tube(
        [(49, 30 + breathe_y), (51.5, 22 + breathe_y), (54, 15 + breathe_y), (55.5, 11 + breathe_y)],
        [5.0, 3.9, 3.4, 3.1],
        "O",
    )

    body.shade_region(29, 49, 14, 8)
    body.shade_region(50.5, 43 + breathe_y, 14.0, 15.0, fire_rim_y=28 + breathe_y)

    # Pale underside of curved tail
    for ty_u in range(48, 58):
        for tx_u in range(17, 40):
            if body.get_px(tx_u, ty_u) in ("r", "u") and body.get_px(tx_u, ty_u + 1) == ".":
                body.set_px(tx_u, ty_u, "W")
                if body.get_px(tx_u, ty_u - 1) in ("r", "u", "O"):
                    body.set_px(tx_u, ty_u - 1, "C")

    # Side Profile Glowing Pale Belly + Sharp Golden Diamonds!
    paint_glowing_belly(body, 57.5, 44.0 + breathe_y, 7.2 + belly_swell * 0.5, 13.2, -0.5, -10, frame, side_clip=True)

    # Near muscular hind thigh + diamond markings
    near_thigh = PixelCanvas()
    near_thigh.fill_ellipse(46.5, 50 + breathe_y * 0.4, 7.8, 8.6, "O", angle_deg=10)
    near_thigh.shade_region(46.5, 50 + breathe_y * 0.4, 7.8, 8.6)
    draw_sharp_diamond(near_thigh, 44, 48 + breathe_y * 0.4, "thigh_sm")
    draw_sharp_diamond(near_thigh, 48, 49 + breathe_y * 0.4, "thigh_sm")
    draw_sharp_diamond(near_thigh, 45, 53 + breathe_y * 0.4, "thigh_lg")
    body.composite(near_thigh)

    # Dramatic neck shading
    for ny in range(12 + breathe_y, 26 + breathe_y):
        for nx in range(49, 59):
            if body.get_px(nx, ny) != "." and nx >= 54:
                body.set_px(nx, ny, "r" if ny > 19 + breathe_y else "u")

    body_out = body.add_1px_outline("K")
    # Crisp partial thigh separation arc in front of thigh
    for dy_c in range(7):
        body_out.set_px(53 + (1 if dy_c > 3 else 0), 46 + dy_c + breathe_y, "K")

    out.composite(body_out)
    out.composite(build_tail_flame_and_dynamax_clouds(16, 38 + breathe_y, frame, tilt_x=-1.2))
    out.composite(build_foot(48.5, 61.0, spread_dir=+0.8, claw_angles=((0.35, 0.92), (0.68, 0.72), (0.90, 0.44))))

    # 5. Curved Shoulder Fire Mantle + Seamless Long-Snouted Side Profile Charizard Head!
    out.composite(build_curved_shoulder_mantle(49.5, 28.5 + breathe_y, rx=7.5, dip_y=1.2, frame=frame))

    hy = int(5 + breathe_y)
    if not jaw_open:
        head_e = [
            ".KK.................",
            ".KHOOHKK............",
            "..KHOOOOOOHKK.......",
            "...KOOOOKGWHOOOHKK..",
            "...KOOOOOKOOOOOOKHK.",
            "...KOOOrruuWWOOOOWK.",
            "...KOOruuuuGGGGWK...",
            "...KOrruuuuWOOOOK...",
            "...KOrruuuKKKKKK....",
        ]
    else:
        head_e = [
            ".KK.................",
            ".KHOOHKK............",
            "..KHOOOOOOHKK.......",
            "...KOOOOKGWHOOOHKK..",
            "...KOOOOOKOOOOOOKHK.",
            "...KOOOrruuWWOOOOWK.",
            "...KOOruuuuGGGGGY...",
            "...KOrruuuuGGCC.....",
            "...KOrruuuKWGWWWK...",
            "...KOrruu..KOOOOK...",
            "............KKKK....",
        ]
    out.stamp(49, hy, head_e)
    for ny_fix in range(hy + 4, hy + 9):
        if out.get_px(52, ny_fix) == "K":
            out.set_px(52, ny_fix, "O")
    if jaw_open:
        out.set_px(69, hy + 6, "G")
        out.set_px(70, hy + 5, "O")

    # 6. Near Side Forearm & 3 Sharp White Claws reaching right!
    near_arm = PixelCanvas()
    near_arm.fill_tube(
        [(50, 34 + breathe_y), (57, 36 + breathe_y + arm_dy), (63 + arm_thrust, 37 + breathe_y + arm_dy)],
        [3.8, 3.3, 2.8],
        "O",
    )
    near_arm.shade_region(56, 36 + breathe_y, 7, 4)
    near_arm_out = near_arm.add_1px_outline("K")
    near_arm_out.set_px(49, 34 + breathe_y, "O")
    near_arm_out.set_px(49, 35 + breathe_y, "r")
    out.composite(near_arm_out)
    out.composite(build_hand_with_claws(64 + arm_thrust, 38 + breathe_y + arm_dy, 0.88, 0.46, scale=0.96))

    return out


def render_row3_northeast(frame):
    """Row 3: North-East / 3/4 Back-Right view (mirrored -> Row 5 North-West)."""
    breathe_y = [0, -1, -2, 0][frame]
    arm_dy = [0, -1, -1, 1][frame]
    out = PixelCanvas()

    # 1. Streaming S-curved horn flames & Far Forearm
    out.composite(build_sinuous_horn_flame(48, 9 + breathe_y, -1.0, -0.25, 10.5, frame, 0.0))

    far_arm = PixelCanvas()
    far_arm.fill_tube([(56, 35 + breathe_y), (64, 37 + breathe_y + arm_dy)], [3.2, 2.6], "O")
    far_arm.shade_region(60, 36 + breathe_y, 5, 4)
    out.composite(far_arm.add_1px_outline("K"))
    out.composite(build_hand_with_claws(65, 38 + breathe_y + arm_dy, 0.9, 0.4, scale=0.82))
    out.composite(build_foot(60.5, 58.0, spread_dir=+1.0, claw_angles=((0.5, 0.85), (0.8, 0.6), (0.95, 0.3))))

    # 2. Unified Dorsal Body + Thighs + Neck + Back-3/4 Head
    body = PixelCanvas()
    body.fill_ellipse(38.5, 51 + breathe_y * 0.4, 7.2, 8.2, "O", angle_deg=12)
    body.fill_ellipse(57.5, 49 + breathe_y * 0.4, 6.6, 7.6, "O", angle_deg=-12)
    body.fill_ellipse(47.5, 45 + breathe_y, 14.2, 14.0, "O", angle_deg=8)
    body.fill_ellipse(48.0, 34 + breathe_y, 10.6, 8.6, "O")
    body.fill_tube([(48.5, 30 + breathe_y), (50.5, 22 + breathe_y), (52.5, 14 + breathe_y)], [4.8, 3.8, 3.3], "O")

    body.shade_region(38.5, 51 + breathe_y * 0.4, 7.2, 8.2)
    body.shade_region(57.5, 49 + breathe_y * 0.4, 6.6, 7.6)
    body.shade_region(47.5, 43 + breathe_y, 14.5, 15.0, fire_rim_y=29 + breathe_y)
    body.shade_region(50.5, 21 + breathe_y, 5.0, 9.0)

    draw_sharp_diamond(body, 36, 50 + breathe_y * 0.4, "thigh_sm")
    draw_sharp_diamond(body, 39, 53 + breathe_y * 0.4, "thigh_lg")
    draw_sharp_diamond(body, 60, 49 + breathe_y * 0.4, "thigh_sm")

    # Fuse 3/4-back dragon head & snout directly into body BEFORE outlining so there is ZERO neck seam!
    hy = int(7 + breathe_y)
    body.fill_ellipse(53.5, hy + 4.5, 5.2, 3.6, "O", angle_deg=10)
    body.fill_ellipse(57.5, hy + 5.5, 3.6, 2.4, "O")
    body.shade_region(54.0, hy + 4.5, 6.0, 4.0)
    body.draw_line_1px(50, hy + 2, 48, hy, "H")
    body.draw_line_1px(53, hy + 2, 52, hy, "O")

    body_out = body.add_1px_outline("K")
    # Add glimpse of glowing eye & fiery corner of jaw on far-right of 3/4-back snout!
    body_out.set_px(58, hy + 4, "G")
    body_out.set_px(59, hy + 4, "W")
    body_out.set_px(59, hy + 6, "G")
    out.composite(body_out)

    out.composite(build_foot(38.5, 60.5, spread_dir=-0.5, claw_angles=((-0.3, 0.95), (0.2, 0.98), (0.6, 0.8))))

    # 3. Colossal S-Curved Dorsal Fire Wings & Organic Curved Shoulder Mantle (NO rectangular block!)
    wing_l = build_dragon_fire_wing(42, 32 + breathe_y, -1, span=35, lift=23, frame=frame, scale=1.02)
    wing_r = build_dragon_fire_wing(54, 32 + breathe_y, +1, span=32, lift=21, frame=(frame + 1) % 4, scale=0.95)
    out.composite(wing_l)
    out.composite(wing_r)
    out.composite(build_curved_shoulder_mantle(48.5, 29.5 + breathe_y, rx=10.5, dip_y=1.2, frame=frame))

    # 4. Prominent Foreground Sweeping Dorsal Tail + Roaring Tail Flame & 3 Dynamax Clouds!
    tail = PixelCanvas()
    tail.fill_tube(
        [(46, 52), (33, 55), (23, 50 + breathe_y * 0.5), (19, 42 + breathe_y)],
        [6.4, 5.0, 3.6, 2.4],
        "O",
    )
    tail.shade_region(33, 50, 15, 8)
    tail_out = tail.add_1px_outline("K")
    # Smooth dorsal tail root join into lower back
    for x_join in range(44, 51):
        for y_join in range(48, 53):
            if tail_out.get_px(x_join, y_join) == "K":
                tail_out.set_px(x_join, y_join, "O" if y_join < 51 else "r")
    out.composite(tail_out)
    out.composite(build_tail_flame_and_dynamax_clouds(19, 40 + breathe_y, frame, tilt_x=-1.0))

    return out


def render_row4_north(frame):
    """Row 4: North / Back view — Majestic dorsal boss silhouette with curved fire collar & sweeping tail."""
    breathe_y = [0, -1, -2, 0][frame]
    arm_dx = [0, 1, 1, 0][frame]
    arm_dy = [0, -1, -1, 1][frame]
    out = PixelCanvas()

    # 1. Twin S-curved horn flames
    out.composite(build_sinuous_horn_flame(42, 10 + breathe_y, -1.0, -0.32, 9.0, frame, 0.0))
    out.composite(build_sinuous_horn_flame(53, 10 + breathe_y, +1.0, -0.32, 9.0, frame, 1.8))

    # 2. Side-reaching arms & Planted Feet
    arm_l = PixelCanvas()
    arm_l.fill_tube([(37, 34 + breathe_y), (30 - arm_dx, 37 + breathe_y + arm_dy)], [3.6, 2.8], "O")
    arm_l.shade_region(33, 35 + breathe_y, 5, 4)
    out.composite(arm_l.add_1px_outline("K"))
    out.composite(build_hand_with_claws(29 - arm_dx, 38 + breathe_y + arm_dy, -0.8, 0.5, scale=0.85))

    arm_r = PixelCanvas()
    arm_r.fill_tube([(58, 34 + breathe_y), (65 + arm_dx, 37 + breathe_y + arm_dy)], [3.6, 2.8], "O")
    arm_r.shade_region(62, 35 + breathe_y, 5, 4)
    out.composite(arm_r.add_1px_outline("K"))
    out.composite(build_hand_with_claws(66 + arm_dx, 38 + breathe_y + arm_dy, +0.8, 0.5, scale=0.85))

    out.composite(build_foot(33.5, 59.5, spread_dir=-1.0, claw_angles=((-0.7, 0.7), (-0.35, 0.9), (0.0, 1.0))))
    out.composite(build_foot(61.5, 59.5, spread_dir=+1.0, claw_angles=((0.0, 1.0), (0.35, 0.9), (0.7, 0.7))))

    # 3. Unified Dorsal Body + Thighs + Neck + Back Crown & Horns
    body = PixelCanvas()
    body.fill_ellipse(34.5, 50 + breathe_y * 0.4, 7.0, 7.8, "O", angle_deg=12)
    body.fill_ellipse(60.5, 50 + breathe_y * 0.4, 7.0, 7.8, "O", angle_deg=-12)
    body.fill_ellipse(47.5, 45 + breathe_y, 14.5, 14.0, "O")
    body.fill_ellipse(47.5, 34 + breathe_y, 11.0, 9.0, "O")
    body.fill_tube([(47.5, 30 + breathe_y), (47.5, 21 + breathe_y), (47.5, 14 + breathe_y)], [5.0, 4.0, 3.6], "O")

    body.shade_region(34.5, 50 + breathe_y * 0.4, 7.0, 7.8)
    body.shade_region(60.5, 50 + breathe_y * 0.4, 7.0, 7.8)
    body.shade_region(47.5, 43 + breathe_y, 14.8, 15.0, fire_rim_y=30 + breathe_y)
    body.shade_region(47.5, 20 + breathe_y, 5.5, 10.0)

    draw_sharp_diamond(body, 32, 50 + breathe_y * 0.4, "thigh_sm")
    draw_sharp_diamond(body, 63, 50 + breathe_y * 0.4, "thigh_sm")

    # Fuse wider dorsal dragon skull & twin horn cones BEFORE outlining so head flares wider than neck!
    hy = int(8 + breathe_y)
    body.fill_ellipse(47.5, hy + 4.2, 5.8, 3.6, "O")
    body.shade_region(47.5, hy + 4.2, 5.8, 3.6)
    body.draw_line_1px(44, hy + 2, 41, hy, "H")
    body.draw_line_1px(44, hy + 3, 42, hy + 1, "O")
    body.draw_line_1px(51, hy + 2, 54, hy, "O")
    body.draw_line_1px(51, hy + 3, 53, hy + 1, "r")

    body_out = body.add_1px_outline("K")
    out.composite(body_out)

    # 4. Colossal S-Curved Dorsal Fire Wings & Organic Curved U-Collar Mantle!
    wing_l = build_dragon_fire_wing(40, 33 + breathe_y, -1, span=35, lift=23, frame=frame)
    wing_r = build_dragon_fire_wing(55, 33 + breathe_y, +1, span=35, lift=23, frame=(frame + 1) % 4)
    out.composite(wing_l)
    out.composite(wing_r)
    out.composite(build_curved_shoulder_mantle(47.5, 29.5 + breathe_y, rx=11.5, dip_y=1.3, frame=frame))

    # 5. Foreground Sweeping Dorsal Tail curving up-right + Roaring Tail Flame & 3 Dynamax Clouds!
    tail = PixelCanvas()
    tail.fill_tube(
        [(47.5, 52), (53, 57), (60, 53 + breathe_y * 0.5), (63, 45 + breathe_y)],
        [6.4, 5.0, 3.7, 2.4],
        "O",
    )
    tail.shade_region(55, 52, 10, 8)
    tail_out = tail.add_1px_outline("K")
    for x_join in range(43, 52):
        for y_join in range(47, 52):
            if tail_out.get_px(x_join, y_join) == "K":
                tail_out.set_px(x_join, y_join, "O" if x_join < 48 else "r")
    out.composite(tail_out)
    out.composite(build_tail_flame_and_dynamax_clouds(63, 43 + breathe_y, frame, tilt_x=1.0))

    return out


def generate_sheet():
    sheet = Image.new("RGBA", (CELL_W * N_FRAMES, CELL_H * N_ROWS), (0, 0, 0, 0))
    row_builders = {
        0: render_row0_south,
        1: render_row1_southeast,
        2: render_row2_east,
        3: render_row3_northeast,
        4: render_row4_north,
    }

    cells = {}
    for r in range(5):
        for f in range(N_FRAMES):
            im = row_builders[r](f).to_image()
            cells[(r, f)] = im
            sheet.paste(im, (f * CELL_W, r * CELL_H))

    # Exact PMD SpriteCollab mirror symmetry for rows 5 (NW), 6 (W), 7 (SW) around ax = w/2 - 0.5!
    mirror_map = {5: 3, 6: 2, 7: 1}
    for dst_r, src_r in mirror_map.items():
        for f in range(N_FRAMES):
            mir = ImageOps.mirror(cells[(src_r, f)])
            cells[(dst_r, f)] = mir
            sheet.paste(mir, (f * CELL_W, dst_r * CELL_H))

    idle_path = os.path.join(OUT_DIR, "Idle.png")
    sheet.save(idle_path)

    # Audit report
    cols = Counter(p for p in sheet.getdata() if p[3] > 0)
    alphas = set(p[3] for p in sheet.getdata())
    bboxes = {f"r{r}_f{f}": cells[(r, f)].getbbox() for r in range(N_ROWS) for f in range(N_FRAMES)}
    meta = {
        "Idle": {
            "w": CELL_W,
            "h": CELL_H,
            "n": N_FRAMES,
            "r": N_ROWS,
            "d": DURS,
            "ax": AX,
            "ay": AY,
        },
        "audit": {
            "sheet_size": [sheet.width, sheet.height],
            "opaque_color_count": len(cols),
            "strict_binary_alpha": sorted(list(alphas)) == [0, 255],
            "palette_hex": [f"#{c[0]:02x}{c[1]:02x}{c[2]:02x}" for c, _ in cols.most_common()],
            "palette_counts": {f"#{c[0]:02x}{c[1]:02x}{c[2]:02x}": cnt for c, cnt in cols.most_common()},
            "sample_bboxes": {k: bboxes[k] for k in ["r0_f0", "r1_f0", "r2_f0", "r3_f0", "r4_f0", "r7_f0"]},
        },
    }
    with open(os.path.join(OUT_DIR, "sprites_meta_dynamax_charizard.json"), "w") as fp:
        json.dump(meta, fp, indent=2)

    print(f"Saved {idle_path} ({sheet.size}), colors={len(cols)}, alphas={sorted(list(alphas))}")
    return sheet, cells, meta


if __name__ == "__main__":
    generate_sheet()
