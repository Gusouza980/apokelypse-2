#!/usr/bin/env python3
"""
Builds ALL 4 complete 8-direction PMD spritesheets for Wynaut (#360)
in the approved "Vovo Noel Confeiteira" Christmas skin:
  - Idle.png   (192x320:  6 cols x 8 dirs @ 32x40)
  - Walk.png   (256x320:  8 cols x 8 dirs @ 32x40)
  - Charge.png (320x320: 10 cols x 8 dirs @ 32x40)
  - Shoot.png  (384x384: 12 cols x 8 dirs @ 32x48)

Design guarantees:
- 100% preservation of original #360 pose, ears/arms, tail with eyes, smile, and feet.
- Compact baby-proportioned 3D baker mob cap (bun + red ribbon + bow + holly) matching Wobbuffet (#202).
- Continuous white apron over red dress (front/3/4/profile) & tied white back bow (back/3/4-back).
- Walk.png reuses the exact dressed poses of Idle.png for 100% animation consistency.
- Strict pixel-by-pixel audit across all 288 frames.
"""
import os
from collections import Counter
from PIL import Image, ImageDraw

OUT_DIR = os.path.dirname(os.path.abspath(__file__))
PROJ_ROOT = os.path.abspath(os.path.join(OUT_DIR, "..", ".."))
SHEET_OUT = os.path.join(OUT_DIR, "spritesheets", "360")
os.makedirs(SHEET_OUT, exist_ok=True)

PALETTE = {
    ".": (0, 0, 0, 0),
    "K": (0, 0, 0, 255),         # #000000 PMD outline
    # Wynaut/Wobbuffet blue ramp (#360 exact)
    "b": (0, 103, 183, 255),     # #0067b7
    "B": (31, 159, 231, 255),    # #1f9fe7
    "L": (127, 207, 255, 255),   # #7fcfff
    # Wynaut tail gray ramp (#360 exact)
    "1": (71, 103, 111, 255),    # #47676f
    "2": (127, 143, 151, 255),   # #7f8f97
    "3": (175, 183, 191, 255),   # #afb7bf
    "4": (215, 223, 223, 255),   # #d7dfdf
    # Festive red ramp (harmonized with Wobbuffet Baker)
    "r": (159, 0, 0, 255),       # #9f0000
    "R": (215, 31, 39, 255),     # #d71f27
    "H": (255, 111, 103, 255),   # #ff6f67
    # Blush pink
    "P": (255, 159, 183, 255),   # #ff9fb7
    # PMD white / mob cap / apron ramp
    "s": (103, 135, 175, 255),   # #6787af
    "w": (191, 207, 247, 255),   # #bfcff7
    "W": (255, 255, 255, 255),   # #ffffff
    # PMD holly green ramp
    "g": (55, 103, 0, 255),      # #376700
    "V": (71, 143, 0, 255),      # #478f00
    "v": (95, 183, 39, 255),     # #5fb727
}
# Map original #360 RGBA colors onto our harmonized char palette
ORIG_RGBA_TO_CHAR = {
    (0, 0, 0, 0): ".",
    (0, 0, 0, 255): "K",
    (0, 103, 183, 255): "b",
    (31, 159, 231, 255): "B",
    (127, 207, 255, 255): "L",
    (71, 103, 111, 255): "1",
    (127, 143, 151, 255): "2",
    (175, 183, 191, 255): "3",
    (215, 223, 223, 255): "4",
    (159, 0, 0, 255): "r",
    (215, 63, 0, 255): "R",
    (255, 135, 95, 255): "H",
    (255, 255, 255, 255): "W",
}

TAIL_CHARS = {"1", "2", "3", "4"}
BLUE_CHARS = {"b", "B", "L"}


def load_frame_grid(anim, fw, fh_in, fh_out, row, col, dx, dy):
    im = Image.open(os.path.join(PROJ_ROOT, "assets", "pokemon", "360", f"{anim}.png")).convert("RGBA")
    fr = im.crop((col * fw, row * fh_in, (col + 1) * fw, (row + 1) * fh_in))
    grid = [["." for _ in range(32)] for _ in range(fh_out)]
    for y in range(fh_in):
        for x in range(fw):
            p = fr.getpixel((x, y))
            if p[3] > 0:
                nx, ny = x + dx, y + dy
                if 0 <= nx < 32 and 0 <= ny < fh_out:
                    grid[ny][nx] = ORIG_RGBA_TO_CHAR[p]
    return grid


def grid_to_image(grid):
    fh = len(grid)
    im = Image.new("RGBA", (32, fh), (0, 0, 0, 0))
    px = im.load()
    for y in range(fh):
        for x in range(32):
            px[x, y] = PALETTE[grid[y][x]]
    return im


def hflip_grid(grid, pivot_x=15.5):
    fh = len(grid)
    out = [["." for _ in range(32)] for _ in range(fh)]
    s = int(round(2 * pivot_x))
    for y in range(fh):
        for x in range(32):
            nx = s - x
            if 0 <= nx < 32:
                out[y][nx] = grid[y][x]
    return out


def stamp_patch(grid, patch, ox, oy, preserve_chars=()):
    fh = len(grid)
    for py, row in enumerate(patch):
        ny = oy + py
        if not (0 <= ny < fh):
            continue
        for px, ch in enumerate(row):
            if ch == ".":
                continue
            nx = ox + px
            if 0 <= nx < 32:
                if grid[ny][nx] in preserve_chars:
                    continue
                grid[ny][nx] = ch


def fix_outline_integrity(grid):
    fh = len(grid)
    to_k = []
    for y in range(fh):
        for x in range(32):
            ch = grid[y][x]
            if ch == "." or ch == "K":
                continue
            for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                if 0 <= nx < 32 and 0 <= ny < fh and grid[ny][nx] == ".":
                    to_k.append((nx, ny))
    for nx, ny in to_k:
        grid[ny][nx] = "K"


# =============================================================================
# COMPACT BABY-PROPORTIONED 3D BAKER MOB CAPS FOR WYNAUT (16 wide x 9 tall)
# Anchor: col 7 = head center hx, row 3 = ribbon row (head dome sits at rows 3..8)
# =============================================================================
WYNAUT_CAP_0 = [
    ".....KKKKK......", # 0 (bun top)
    "...KKWWWWWKK....", # 1
    "..KwwWWWWWwwK...", # 2
    ".KKHRrrRrrvVKK..", # 3 (red ribbon + bow left + holly right)
    "KRHRKRRRRRKvgVK.", # 4
    "KrrWWWWWWWWWgKK.", # 5 (pleated mob cap)
    "KWWwWWWWWWWwWWK.", # 6
    "KwwWWwWWWwWWwwK.", # 7
    ".KsswwwwwwwssK..", # 8 (soft cap brim)
]

WYNAUT_CAP_1 = [
    "......KKKKK.....", # 0 (bun slightly turned right)
    "....KKWWWWWKK...", # 1
    "...KwwWWWWWwwK..", # 2
    ".KKHRrrRrrvVKK..", # 3
    "KRHRKRRRRRKvgVK.", # 4
    "KrrWWWWWWWWWgKK.", # 5
    "KWWwWWWWWWWwWWK.", # 6
    "KwwWWwWWWwWWwwK.", # 7
    ".KsswwwwwwwssK..", # 8
]

WYNAUT_CAP_2 = [
    "......KKKKK.....", # 0 (profile right)
    "....KKWWWWWKK...", # 1
    "...KwwWWWWWwwK..", # 2
    "..KKrrRRRrvVKK..", # 3
    "..KRRRRRRKvgVK..", # 4
    ".KWWWWWWWWWWgK..", # 5
    "KWWwWWWWWWWwWK..", # 6
    "KwwWWwWWWwWWwwK.", # 7
    ".KsswwwwwwwssK..", # 8
]

WYNAUT_CAP_3 = [
    ".....KKKKK......", # 0 (3/4 back-right)
    "...KKWWWWWKK....", # 1
    "..KwwWWWWWwwK...", # 2
    ".KKHRrrRRRrvKK..", # 3
    "KRHKRRRRRRRKvgK.", # 4
    "KrrWWWWWWWWWgKK.", # 5
    "KWWwWWWWWWWwWWK.", # 6
    "KwwWWwWWWwWWwwK.", # 7
    ".KsswwwwwwwssK..", # 8
]

WYNAUT_CAP_4 = [
    ".....KKKKK......", # 0 (symmetric back)
    "...KKWWWWWKK....", # 1
    "..KwwWWWWWwwK...", # 2
    ".KKrrRRHRRrrKK..", # 3
    ".KRRRRrRrRRRRK..", # 4
    "KWWWWWWWWWWWWWK.", # 5
    "KWWwWWWWWWWwWWK.", # 6
    "KwwWWwWWWwWWwwK.", # 7
    ".KsswwwwwwwssK..", # 8
]

WYNAUT_CAPS = {0: WYNAUT_CAP_0, 1: WYNAUT_CAP_1, 2: WYNAUT_CAP_2, 3: WYNAUT_CAP_3, 4: WYNAUT_CAP_4}


def find_wynaut_landmarks(grid, d):
    """
    Robustly find Wynaut's head dome (hx, hy_top) and torso belly center (tx, ty_top, ty_bot)
    without getting fooled by raised ears in Shoot or the tail in back/side views!
    """
    fh = len(grid)
    # 1. Identify rows with wide blue body mass (head is widest continuous blue cluster in upper half!)
    # Find all blue-pixel rows
    blue_rows = []
    for y in range(fh):
        xs = [x for x in range(32) if grid[y][x] in BLUE_CHARS | {"R", "r", "H", "W"}]
        if xs:
            # Find largest contiguous blue span on this row
            spans = []
            s = xs[0]
            e = xs[0]
            for x in xs[1:]:
                if x <= e + 2:
                    e = x
                else:
                    spans.append((e - s + 1, s, e))
                    s = e = x
            spans.append((e - s + 1, s, e))
            best = max(spans, key=lambda t: t[0])
            blue_rows.append((y, best[0], best[1], best[2]))

    # Head center row: the highest row with contiguous blue span >= 7 (the round head, ignoring thin 2-3px ears!)
    head_wide = [r for r in blue_rows if r[1] >= 7]
    if not head_wide:
        head_wide = blue_rows[:3]
    head_y_mid = head_wide[0][0]
    head_cx = int(round((head_wide[0][2] + head_wide[0][3]) / 2.0))

    # Top of head dome: trace upward from head_y_mid within [head_cx-5..head_cx+5]
    hy_top = head_y_mid
    for y in range(head_y_mid, max(-1, head_y_mid - 7), -1):
        xs = [x for x in range(max(0, head_cx - 5), min(32, head_cx + 6)) if grid[y][x] != "."]
        if xs:
            hy_top = y
        else:
            break

    # Belly/torso sits roughly 8..13px below head_y_mid (or bottom-most blue mass above feet!)
    # Find lowest blue pixel (excluding tail chars 1,2,3,4!)
    blue_only_ys = [y for y in range(fh) for x in range(32) if grid[y][x] in BLUE_CHARS]
    y_feet_bot = max(blue_only_ys) if blue_only_ys else head_y_mid + 12

    # Belly region: roughly y_feet_bot - 5 to y_feet_bot - 1!
    belly_y = y_feet_bot - 3
    # Find torso center x at belly_y (closest blue cluster to head_cx!)
    bxs = [x for x in range(max(0, head_cx - 6), min(32, head_cx + 7)) if grid[belly_y][x] in BLUE_CHARS]
    if bxs:
        # Take largest cluster near center (excluding hanging ears separated by gaps)
        spans = []
        s = e = bxs[0]
        for x in bxs[1:]:
            if x == e + 1:
                e = x
            else:
                spans.append((e - s + 1, s, e))
                s = e = x
        spans.append((e - s + 1, s, e))
        # Prefer span closest to head_cx with width >= 4
        best_span = max(spans, key=lambda t: (t[0] >= 4, t[0], -abs((t[1] + t[2]) / 2.0 - head_cx)))
        tx = int(round((best_span[1] + best_span[2]) / 2.0))
        tw = best_span[0]
    else:
        tx = head_cx
        tw = 6

    return head_cx, hy_top, head_y_mid, tx, y_feet_bot, tw


def find_torso_span(grid, y, tx_hint):
    """Return (left_x, right_x) of the continuous blue torso span on row y nearest tx_hint."""
    fh = len(grid)
    if not (0 <= y < fh):
        return None
    xs = [x for x in range(32) if grid[y][x] in BLUE_CHARS]
    if not xs:
        return None
    spans = []
    s = e = xs[0]
    for x in xs[1:]:
        if x == e + 1:
            e = x
        else:
            spans.append((s, e))
            s = e = x
    spans.append((s, e))
    # Pick span whose center is closest to tx_hint (and within 5px)
    best = min(spans, key=lambda sp: abs((sp[0] + sp[1]) / 2.0 - tx_hint))
    if abs((best[0] + best[1]) / 2.0 - tx_hint) > 5:
        return None
    return best


def dress_wynaut_frame(grid, d, anim="Idle", col=0):
    """
    Dress ANY Wynaut (#360) pose cleanly in the approved Vovo Noel Confeiteira skin!
    - Preserves 100% of ears/arms, smile, eyes, tail (with eyes), and feet!
    - Uses exact hand-crafted poses for Idle dir 0 (F0..F5) and anatomical 3D dressing for all other dirs/anims.
    """
    # Special exact hand-crafted override for Idle dir 0 (our approved pixel-perfect v2!)
    if anim in ("Idle", "Walk") and d == 0:
        from generate_sprites import WYNAUT_BAKER_F0, WYNAUT_BAKER_F1, WYNAUT_BAKER_F5, shift_grid_up
        # Determine which exact pose this frame corresponds to by checking original bbox
        # Idle cols: 0=F0, 1=F1, 2=F1↑1, 3=F0↑4, 4=F5↑1, 5=F5
        # Walk cols: 0=F0, 1=F1↓1, 2=F1, 3=F1↓1, 4=F0, 5=F5↓1, 6=F5, 7=F5↓1 (with dy=+6 vs dy=+5 -> shift down 1!)
        def shift_down(g, n):
            if n == 0: return [list(r) for r in g]
            if n > 0: return [list("." * 32) for _ in range(n)] + [list(r) for r in g[:-n]]
            return [list(r) for r in g[-n:]] + [list("." * 32) for _ in range(-n)]
        if anim == "Idle":
            mapping = {
                0: (WYNAUT_BAKER_F0, +1),
                1: (WYNAUT_BAKER_F1, +1),
                2: (WYNAUT_BAKER_F1,  0),
                3: (WYNAUT_BAKER_F0, -3),
                4: (WYNAUT_BAKER_F5,  0),
                5: (WYNAUT_BAKER_F5, +1),
            }
        else:  # Walk (8 cols, dy=+6)
            mapping = {
                0: (WYNAUT_BAKER_F0, +1),
                1: (WYNAUT_BAKER_F1, +2),
                2: (WYNAUT_BAKER_F1, +1),
                3: (WYNAUT_BAKER_F1, +2),
                4: (WYNAUT_BAKER_F0, +1),
                5: (WYNAUT_BAKER_F5, +2),
                6: (WYNAUT_BAKER_F5, +1),
                7: (WYNAUT_BAKER_F5, +2),
            }
        base_g, dy_adj = mapping[col]
        res = shift_down(base_g, dy_adj)
        for y in range(len(grid)):
            grid[y] = res[y]
        return

    hx, hy_top, head_y_mid, tx, y_feet_bot, tw = find_wynaut_landmarks(grid, d)

    # 1. Stamp 3D Compact Baker Mob Cap on top of Wynaut's head dome!
    cap = WYNAUT_CAPS[d]
    cap_oy = head_y_mid - 7
    cap_ox = hx - 7
    if anim != "Charge":
        if d == 2:
            cap_ox = hx - 8
            cap_oy = head_y_mid - 6
        elif d == 3:
            cap_ox = hx - 8
            cap_oy = head_y_mid - 6
    fh = len(grid)
    stamp_patch(grid, cap, cap_ox, cap_oy, preserve_chars=TAIL_CHARS)

    # 2. Subtle rosy cheek on front/3/4/profile faces (dirs 0, 1, 2)
    if d in (0, 1, 2):
        # Find red mouth pixel to place blush 1px above-left/right of mouth!
        mouth_pts = [(x, y) for y in range(head_y_mid, y_feet_bot) for x in range(32) if grid[y][x] in ("R", "r", "H")]
        if mouth_pts:
            my = min(y for _, y in mouth_pts)
            mx_min = min(x for x, _ in mouth_pts)
            mx_max = max(x for x, _ in mouth_pts)
            for cx_p in ((mx_min - 1, mx_max + 1) if d == 0 else (mx_min - 1,)):
                if 0 <= cx_p < 32 and 0 <= my - 1 < fh and grid[my - 1][cx_p] == "L":
                    grid[my - 1][cx_p] = "P"

    # 3. Dress the belly/torso while keeping feet, ears, and tail 100% intact!
    # Anchor dress bottom 2px above the lowest foot pixel (or 1px for upright S/N), preventing dress from
    # bleeding onto feet during tilted jumps (e.g. NE/NW F1/F2)!
    dress_base_y = y_feet_bot - 1 if (d == 3 and anim in ("Idle", "Walk") and col != 0) else y_feet_bot

    # Special handling for N (dir 4) Charge where the black tail sits centered in the lower back:
    if d == 4 and anim == "Charge":
        for rel_y in (-5, -4, -3, -2, -1):
            y = y_feet_bot + rel_y
            if not (0 <= y < fh):
                continue
            for x in range(max(0, tx - 5), min(32, tx + 6)):
                if grid[y][x] in BLUE_CHARS:
                    if rel_y == -5:
                        if abs(x - tx) >= 2:
                            grid[y][x] = "R"
                    elif rel_y == -4:
                        grid[y][x] = "W" if abs(x - tx) <= 1 else "R"
                    elif rel_y in (-3, -2):
                        grid[y][x] = "R"
                    else:
                        grid[y][x] = "r"
        fix_outline_integrity(grid)
        return

    for rel_y in (-5, -4, -3, -2, -1):
        y = dress_base_y + rel_y
        span = find_torso_span(grid, y, tx)
        if not span:
            continue
        sx, ex = span
        w = ex - sx + 1
        if w < 3:
            continue

        if d == 0:
            # Frontal (Charge / Shoot): symmetric curved neckline + continuous white apron!
            if rel_y == -5:
                # Only color outer 1px shoulders red so blue neck dips naturally!
                grid[y][sx] = "R"
                grid[y][ex] = "R"
            elif rel_y == -4:
                for x in range(sx, ex + 1):
                    if x == sx or x == ex:
                        grid[y][x] = "R"
                    elif x == sx + 1 or x == ex - 1:
                        grid[y][x] = "w"
                    else:
                        grid[y][x] = "W"
            elif rel_y == -3:
                mid = (sx + ex) // 2
                for x in range(sx, ex + 1):
                    if x == sx or x == ex:
                        grid[y][x] = "r"
                    elif x == mid:
                        grid[y][x] = "R"
                    elif x == sx + 1 or x == ex - 1:
                        grid[y][x] = "w" if w >= 6 else "W"
                    else:
                        grid[y][x] = "W"
            elif rel_y == -2:
                for x in range(sx, ex + 1):
                    if x <= sx + 1 or x >= ex - 1:
                        grid[y][x] = "R" if w >= 6 or (x == sx or x == ex) else "w"
                    elif x == sx + 2 or x == ex - 2:
                        grid[y][x] = "w"
                    else:
                        grid[y][x] = "W"
            elif rel_y == -1:
                for x in range(sx, ex + 1):
                    grid[y][x] = "r" if (x == sx or x == ex) else "R"

        elif d == 1:
            # 3/4 Front-Right: red dress on left/back flank, white apron facing front-right!
            if rel_y == -5:
                grid[y][sx] = "R"
                if w >= 4:
                    grid[y][ex] = "R"
            elif rel_y == -4:
                for x in range(sx, ex + 1):
                    if x <= sx + 1:
                        grid[y][x] = "R"
                    elif x == ex:
                        grid[y][x] = "w"
                    else:
                        grid[y][x] = "W"
            elif rel_y == -3:
                for x in range(sx, ex + 1):
                    if x <= sx + 1:
                        grid[y][x] = "r"
                    elif x == ex - 1:
                        grid[y][x] = "R"
                    else:
                        grid[y][x] = "W"
            elif rel_y == -2:
                for x in range(sx, ex + 1):
                    if x <= sx + 1:
                        grid[y][x] = "R"
                    elif x == ex:
                        grid[y][x] = "w"
                    else:
                        grid[y][x] = "W"
            elif rel_y == -1:
                for x in range(sx, ex + 1):
                    grid[y][x] = "r" if (x == sx or x == ex) else "R"

        elif d == 2:
            # Profile Right: red dress covering back/side + white apron strip along front right edge!
            if rel_y == -5:
                grid[y][sx] = "R"
                if w >= 4:
                    grid[y][sx + 1] = "r"
            elif rel_y in (-4, -3, -2):
                for x in range(sx, ex + 1):
                    if x >= ex - 1:
                        grid[y][x] = "W" if x == ex else "w"
                    else:
                        grid[y][x] = "r" if (rel_y == -3 and x == sx) else "R"
            elif rel_y == -1:
                for x in range(sx, ex + 1):
                    grid[y][x] = "r" if x == sx else "R"

        elif d == 3:
            # 3/4 Back-Right: red dress back + tied white apron bow in center!
            mid = (sx + ex) // 2
            if rel_y == -5:
                grid[y][sx] = "R"
                grid[y][ex] = "R"
            elif rel_y == -4:
                for x in range(sx, ex + 1):
                    grid[y][x] = "w" if (x == mid - 1 or x == mid + 1) else "R"
            elif rel_y == -3:
                for x in range(sx, ex + 1):
                    if abs(x - mid) <= 1:
                        grid[y][x] = "W" if x != mid else "w"
                    else:
                        grid[y][x] = "R"
            elif rel_y == -2:
                for x in range(sx, ex + 1):
                    grid[y][x] = "H" if x == mid else ("r" if x == sx or x == ex else "R")
            elif rel_y == -1:
                for x in range(sx, ex + 1):
                    grid[y][x] = "r" if (x == sx or x == ex) else "R"

        elif d == 4:
            # Back (North): symmetric red dress back + crisp white tied apron bow above tail!
            mid = (sx + ex) // 2
            if rel_y == -5:
                grid[y][sx] = "R"
                grid[y][ex] = "R"
            elif rel_y == -4:
                for x in range(sx, ex + 1):
                    grid[y][x] = "w" if (x == mid - 1 or x == mid + 1) else "R"
            elif rel_y == -3:
                for x in range(sx, ex + 1):
                    if x == mid - 1 or x == mid + 1:
                        grid[y][x] = "W"
                    elif x == mid:
                        grid[y][x] = "s"
                    else:
                        grid[y][x] = "R"
            elif rel_y == -2:
                for x in range(sx, ex + 1):
                    grid[y][x] = "w" if (x == mid - 1 or x == mid + 1) else "R"
            elif rel_y == -1:
                for x in range(sx, ex + 1):
                    grid[y][x] = "r" if (x == sx or x == ex) else "R"

    fix_outline_integrity(grid)


def audit_frame(grid):
    fh = len(grid)
    issues = []
    used = Counter()
    for y in range(fh):
        for x in range(32):
            if grid[y][x] != ".":
                used[grid[y][x]] += 1
    if len(used) > 19:
        issues.append(f"colors={len(used)}")
    for y in range(fh):
        for x in range(32):
            ch = grid[y][x]
            if ch == "." or ch == "K":
                continue
            for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                if nx < 0 or nx >= 32 or ny < 0 or ny >= fh or grid[ny][nx] == ".":
                    issues.append(f"unoutlined({x},{y},{ch})")
                    break
            if len(issues) >= 5:
                break
        if len(issues) >= 5:
            break
    vis = set()
    comps = 0
    for y in range(fh):
        for x in range(32):
            if grid[y][x] != "." and (x, y) not in vis:
                comps += 1
                st = [(x, y)]
                vis.add((x, y))
                while st:
                    cx, cy = st.pop()
                    for dx in (-1, 0, 1):
                        for dy in (-1, 0, 1):
                            if dx == 0 and dy == 0: continue
                            nx, ny = cx + dx, cy + dy
                            if 0 <= nx < 32 and 0 <= ny < fh and grid[ny][nx] != "." and (nx, ny) not in vis:
                                vis.add((nx, ny))
                                st.append((nx, ny))
    if comps != 1:
        issues.append(f"components={comps}")
    return len(used), issues


def build_wynaut_sheet(anim, fw_in, fh_in, fh_out, cols, dx, dy, pose_cache=None):
    sheet = Image.new("RGBA", (cols * 32, 8 * fh_out), (0, 0, 0, 0))
    dir_grids = {}
    total_issues = 0
    max_colors = 0

    for d in range(5):
        dir_grids[d] = []
        for c in range(cols):
            raw_g = load_frame_grid(anim, fw_in, fh_in, fh_out, d, c, dx, dy)
            # Check bbox-normalized pose cache so Walk reuses exact dressed poses of Idle!
            orig_pts = [(x, y) for y in range(fh_out) for x in range(32) if raw_g[y][x] != "."]
            min_x, min_y = min(x for x, _ in orig_pts), min(y for _, y in orig_pts)
            max_x, max_y = max(x for x, _ in orig_pts), max(y for _, y in orig_pts)
            sig = (d, tuple("".join(raw_g[y][min_x:max_x+1]) for y in range(min_y, max_y + 1)))

            if pose_cache is not None and sig in pose_cache:
                cached_g, c_min_x, c_min_y = pose_cache[sig]
                sdx, sdy = min_x - c_min_x, min_y - c_min_y
                g = [["." for _ in range(32)] for _ in range(fh_out)]
                for y in range(len(cached_g)):
                    for x in range(32):
                        if cached_g[y][x] != ".":
                            nx, ny = x + sdx, y + sdy
                            if 0 <= nx < 32 and 0 <= ny < fh_out:
                                g[ny][nx] = cached_g[y][x]
            else:
                g = [list(r) for r in raw_g]
                dress_wynaut_frame(g, d, anim=anim, col=c)
                if pose_cache is not None:
                    pose_cache[sig] = ([list(r) for r in g], min_x, min_y)

            nc, iss = audit_frame(g)
            max_colors = max(max_colors, nc)
            if iss:
                total_issues += 1
                print(f"  WARN 360/{anim} d={d} c={c}: {iss}")
            dir_grids[d].append(g)
            sheet.paste(grid_to_image(g), (c * 32, d * fh_out))

    pivot = 16.0 if fw_in == 32 else 15.5
    for d_dst, d_src in ((5, 3), (6, 2), (7, 1)):
        for c in range(cols):
            fg = hflip_grid(dir_grids[d_src][c], pivot_x=pivot)
            nc, iss = audit_frame(fg)
            if iss:
                total_issues += 1
                print(f"  WARN 360/{anim} d={d_dst} c={c}: {iss}")
            sheet.paste(grid_to_image(fg), (c * 32, d_dst * fh_out))

    out_path = os.path.join(SHEET_OUT, f"{anim}.png")
    sheet.save(out_path)
    print(f"Saved 360/{anim}.png ({sheet.size[0]}x{sheet.size[1]}, {cols}x8 @ 32x{fh_out}) | max_colors={max_colors} | issues={total_issues}")
    return sheet


def make_visual_review(idle_s, walk_s, charge_s, shoot_s):
    scale = 4
    cw, ch = 32 * scale + 12, 48 * scale + 12
    W = 5 * cw + 24
    H = 8 * ch + 40
    rev = Image.new("RGBA", (W, H), (28, 34, 46, 255))
    draw = ImageDraw.Draw(rev)
    headers = ["Idle (F0)", "Idle Jump (F1)", "Walk (F2)", "Charge (F0)", "Shoot Ears-Up (F2)"]
    for ci, htxt in enumerate(headers):
        draw.text((16 + ci * cw, 10), htxt, fill=(245, 248, 255, 255))
    dir_names = ["S", "SE", "E", "NE", "N", "NW", "W", "SW"]
    for d in range(8):
        samples = [
            (idle_s.crop((0, d*40, 32, (d+1)*40)), 40),
            (idle_s.crop((32, d*40, 64, (d+1)*40)), 40),
            (walk_s.crop((2*32, d*40, 3*32, (d+1)*40)), 40),
            (charge_s.crop((0, d*40, 32, (d+1)*40)), 40),
            (shoot_s.crop((2*32, d*48, 3*32, (d+1)*48)), 48),
        ]
        for ci, (im, fh) in enumerate(samples):
            ox = 12 + ci * cw + 6
            oy = 30 + d * ch + 6
            draw.rectangle([ox, oy, ox + 32*scale, oy + 48*scale], fill=(104, 156, 98, 255))
            y_pad = (48 - fh) * scale // 2
            rev.alpha_composite(im.resize((32*scale, fh*scale), Image.NEAREST), (ox, oy + y_pad))
            if ci == 0:
                draw.text((ox + 4, oy + 4), dir_names[d], fill=(255, 255, 255, 255))
    rev.save(os.path.join(OUT_DIR, "wynaut_8dir_review.png"))
    print("Saved wynaut_8dir_review.png")


def main():
    pose_cache = {}
    idle_s   = build_wynaut_sheet("Idle",   24, 40, 40,  6, dx=4, dy=6, pose_cache=pose_cache)
    walk_s   = build_wynaut_sheet("Walk",   24, 40, 40,  8, dx=4, dy=6, pose_cache=pose_cache)
    charge_s = build_wynaut_sheet("Charge", 32, 40, 40, 10, dx=0, dy=6, pose_cache=None)
    shoot_s  = build_wynaut_sheet("Shoot",  24, 48, 48, 12, dx=4, dy=6, pose_cache=pose_cache)
    make_visual_review(idle_s, walk_s, charge_s, shoot_s)


if __name__ == "__main__":
    main()
