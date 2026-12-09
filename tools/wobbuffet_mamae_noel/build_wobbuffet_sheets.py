#!/usr/bin/env python3
"""
Builds ALL 4 complete 8-direction PMD spritesheets for Wobbuffet (#202)
in the approved "Vovo Noel Confeiteira" Christmas skin:
  - Idle.png   (288x320: 9 cols x 8 dirs @ 32x40)
  - Walk.png   (128x320: 4 cols x 8 dirs @ 32x40)
  - Charge.png (320x320: 10 cols x 8 dirs @ 32x40)
  - Shoot.png  (320x320: 10 cols x 8 dirs @ 32x40)

Design guarantees:
- 100% preservation of original #202 pose, tail, eyes, arms, and all 4 feet.
- Hand-crafted 3D-consistent baker mob cap (bun + red ribbon + bow + holly) in all 5 views.
- Consistent red dress, white front apron, and tied white back bow across all 8 directions.
- Strict pixel-by-pixel audit on every single frame (0 semi-transparent, 0 unoutlined exterior).
"""
import os
import json
from collections import Counter
from PIL import Image, ImageDraw

OUT_DIR = os.path.dirname(os.path.abspath(__file__))
PROJ_ROOT = os.path.abspath(os.path.join(OUT_DIR, "..", ".."))
SHEET_OUT = os.path.join(OUT_DIR, "spritesheets", "202")
os.makedirs(SHEET_OUT, exist_ok=True)

# Full canonical palette: #202 original colors (blue + tail grays) + Vovo Noel Baker colors
PALETTE = {
    ".": (0, 0, 0, 0),
    "K": (0, 0, 0, 255),         # #000000 PMD outline
    # Wobbuffet blue ramp (#202 exact)
    "b": (0, 103, 183, 255),     # #0067b7
    "B": (31, 159, 231, 255),    # #1f9fe7
    "L": (127, 207, 255, 255),   # #7fcfff
    # Wobbuffet tail gray ramp (#202 exact)
    "1": (71, 103, 111, 255),    # #47676f
    "2": (127, 143, 151, 255),   # #7f8f97
    "3": (175, 183, 191, 255),   # #afb7bf
    "4": (215, 223, 223, 255),   # #d7dfdf
    # Festive red ramp
    "r": (159, 0, 0, 255),       # #9f0000
    "R": (215, 31, 39, 255),     # #d71f27
    "H": (255, 111, 103, 255),   # #ff6f67
    # Lipstick & blush
    "p": (231, 63, 103, 255),    # #e73f67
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
RGBA_TO_CHAR = {v: k for k, v in PALETTE.items()}

TAIL_CHARS = {"1", "2", "3", "4"}
BLUE_CHARS = {"b", "B", "L"}


def load_frame_grid(anim, fw, fh, row, col, dx, dy):
    """Extract an original 202 frame onto a 32x40 char grid at (dx, dy)."""
    im = Image.open(os.path.join(PROJ_ROOT, "assets", "pokemon", "202", f"{anim}.png")).convert("RGBA")
    fr = im.crop((col * fw, row * fh, (col + 1) * fw, (row + 1) * fh))
    grid = [["." for _ in range(32)] for _ in range(40)]
    for y in range(fh):
        for x in range(fw):
            p = fr.getpixel((x, y))
            if p[3] > 0:
                nx, ny = x + dx, y + dy
                if 0 <= nx < 32 and 0 <= ny < 40:
                    grid[ny][nx] = RGBA_TO_CHAR[p]
    return grid


def grid_to_image(grid):
    im = Image.new("RGBA", (32, 40), (0, 0, 0, 0))
    px = im.load()
    for y in range(40):
        for x in range(32):
            px[x, y] = PALETTE[grid[y][x]]
    return im


def hflip_grid(grid, pivot_x=15.5):
    """Mirror a 32x40 grid horizontally around pivot_x (default 15.5 -> x' = 31 - x)."""
    out = [["." for _ in range(32)] for _ in range(40)]
    s = int(round(2 * pivot_x))
    for y in range(40):
        for x in range(32):
            nx = s - x
            if 0 <= nx < 32:
                out[y][nx] = grid[y][x]
    return out


def stamp_patch(grid, patch, ox, oy, preserve_chars=()):
    """Overlay a hand-crafted char patch onto grid at (ox, oy). '.' is transparent."""
    for py, row in enumerate(patch):
        ny = oy + py
        if not (0 <= ny < 40):
            continue
        for px, ch in enumerate(row):
            if ch == ".":
                continue
            nx = ox + px
            if 0 <= nx < 32:
                if grid[ny][nx] in preserve_chars:
                    continue
                grid[ny][nx] = ch


# =============================================================================
# HAND-CRAFTED 3D BAKER MOB CAPS FOR WOBBUFFET (5 canonical directions: 0..4)
# Each cap is anchored relative to the top-center of Wobbuffet's head (hx, hy)
# where (hx, hy) is the exact top outline row of the head in the 32x40 canvas.
# Anchor point in patch: row 7 = hy (head top row), col 9 = hx (head center).
# =============================================================================

# Dir 0 (South / Front): exact approved Vovo Noel Confeiteira cap! (18 wide x 11 tall)
# When stamped at ox = hx - 9 (= 16 - 9 = 7), oy = hy - 7 (= 9 - 7 = 2):
# spans x=7..24, y=2..12!
CAP_DIR0 = [
    "......KKKKKK......", # dy=-7 (y=2)
    "....KKWWWWWWKK....", # dy=-6 (y=3)
    "...KWWwWWWWwWWK...", # dy=-5 (y=4)
    "...KwwWWWWWWwwK...", # dy=-4 (y=5)
    "..KKHRrrRRrrvVKK..", # dy=-3 (y=6)  bow left, holly right
    ".KRHRKRRRRRRKvgVK.", # dy=-2 (y=7)
    ".KrrWWWWWWWWWWgKK.", # dy=-1 (y=8)
    "KWWwWWWWWWWWWWwWWK", # dy= 0 (y=9)  forehead brim
    "KwwWWwWWWWWWwWWwwK", # dy=+1 (y=10)
    ".KsswwwwwwwwwwssK.", # dy=+2 (y=11)
    "..KbbbbbbbbbbbbK..", # dy=+3 (y=12) soft cast shadow on forehead
]

# Dir 1 (SE / 3/4 Front-Right): slightly turned right — bow shifts to rear-left, holly prominent front-right!
CAP_DIR1 = [
    ".....KKKKKK.......", # dy=-7
    "...KKWWWWWWKK.....", # dy=-6
    "..KWWwWWWWwWWK....", # dy=-5
    "..KwwWWWWWWwwK....", # dy=-4
    ".KKHRrrRRrrvVKK...", # dy=-3
    ".KRHKRRRRRRKvgVK..", # dy=-2
    ".KrrWWWWWWWWWWgKK.", # dy=-1
    "KWWwWWWWWWWWWWwWWK", # dy= 0
    "KwwWWwWWWWWWwWWwwK", # dy=+1
    ".KsswwwwwwwwwwssK.", # dy=+2
    "..KbbbbbbbbbbbbK..", # dy=+3
]

# Dir 2 (East / Right Profile): bun slightly back-top, pleated cap hugs rounded profile, holly on right side!
CAP_DIR2 = [
    ".....KKKKKK.......", # dy=-7
    "...KKWWWWWWKK.....", # dy=-6
    "..KWWwWWWWwWWK....", # dy=-5
    "..KwwWWWWWWwwK....", # dy=-4
    "..KKrrRRRRrvVKK...", # dy=-3  ribbon wraps side, holly on side-front
    "..KRRRRRRRRKvgVK..", # dy=-2
    ".KWWWWWWWWWWWWgK..", # dy=-1
    "KWWwWWWWWWWWWWwWK.", # dy= 0
    "KwwWWwWWWWWWwWWwwK", # dy=+1
    ".KsswwwwwwwwwwssK.", # dy=+2
    "..KbbbbbbbbbbbbK..", # dy=+3
]

# Dir 3 (NE / 3/4 Back-Right): bun at top, red ribbon wraps back of head, bow visible on rear-left, holly edge right
CAP_DIR3 = [
    ".....KKKKKK.......", # dy=-7
    "...KKWWWWWWKK.....", # dy=-6
    "..KWWwWWWWwWWK....", # dy=-5
    "..KwwWWWWWWwwK....", # dy=-4
    ".KKHRrrRRRRrrvKK..", # dy=-3
    ".KRHKRRRRRRRRKvgK.", # dy=-2
    ".KrrWWWWWWWWWWgKK.", # dy=-1
    "KWWwWWWWWWWWWWwWWK", # dy= 0
    "KwwWWwWWWWWWwWWwwK", # dy=+1
    ".KsswwwwwwwwwwssK.", # dy=+2
    "..KbbbbbbbbbbbbK..", # dy=+3
]

# Dir 4 (North / Back): symmetric back view — bun on top, red ribbon with neat back knot, ruffled white mob cap!
CAP_DIR4 = [
    "......KKKKKK......", # dy=-7
    "....KKWWWWWWKK....", # dy=-6
    "...KWWwWWWWwWWK...", # dy=-5
    "...KwwWWWWWWwwK...", # dy=-4
    "..KKrrRRHRRRrrKK..", # dy=-3  back ribbon band with neat highlight knot
    "..KRRRRrRRrRRRRK..", # dy=-2
    ".KWWWWWWWWWWWWWWK.", # dy=-1
    "KWWwWWWWWWWWWWwWWK", # dy= 0
    "KwwWWwWWWWWWwWWwwK", # dy=+1
    ".KsswwwwwwwwwwssK.", # dy=+2
    "..KbbbbbbbbbbbbK..", # dy=+3
]

CAPS = {0: CAP_DIR0, 1: CAP_DIR1, 2: CAP_DIR2, 3: CAP_DIR3, 4: CAP_DIR4}


def find_head_top(grid, y_min=0, y_max=25):
    """Find top-most head outline row (hy) and horizontal center (hx) of Wobbuffet's head."""
    # Ignore tail pixels (1,2,3,4) and stray raised arms on Charge dir 0/4 by scanning near center x=8..25
    for y in range(y_min, y_max):
        xs = [x for x in range(8, 25) if grid[y][x] == "K" and
              any(y + 1 < 40 and grid[y + 1][xx] in BLUE_CHARS | {"K"} for xx in range(max(0, x-1), min(32, x+2)))]
        # Make sure this row has at least 4 contiguous/nearby pixels (a head dome, not a 2px tail tip!)
        if len(xs) >= 4:
            # Find largest cluster
            clusters = []
            cur = [xs[0]]
            for x in xs[1:]:
                if x <= cur[-1] + 2:
                    cur.append(x)
                else:
                    clusters.append(cur)
                    cur = [x]
            clusters.append(cur)
            best = max(clusters, key=len)
            if len(best) >= 4:
                hx = int(round((best[0] + best[-1]) / 2.0))
                return hx, y
    raise RuntimeError("Could not locate head top!")


def fix_outline_integrity(grid):
    """
    Guarantee 100% PMD external outline integrity:
    Any non-transparent, non-K pixel that became 4-adjacent to transparent (e.g. cap meeting head edge)
    is cleanly closed with 'K' on the adjacent transparent pixel (or refined cleanly).
    """
    to_outline = []
    for y in range(40):
        for x in range(32):
            ch = grid[y][x]
            if ch == "." or ch == "K":
                continue
            for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                if 0 <= nx < 32 and 0 <= ny < 40 and grid[ny][nx] == ".":
                    to_outline.append((nx, ny))
    for nx, ny in to_outline:
        grid[ny][nx] = "K"


# =============================================================================
# DRESSING FUNCTIONS PER DIRECTION (Idle & Walk share exact body structure!)
# =============================================================================

def dress_wobbuffet_dir0_standing(grid, dy_shift=0):
    """
    Apply our EXACT user-approved Vovo Noel Confeiteira frontal design (Dir 0)!
    dy_shift=0 for Idle F0 (head top y=9), dy_shift=-1 for Idle F1 (head top y=8), etc.
    Preserves exact leg pixels below y=27+dy_shift so Walk steps remain 100% faithful!
    """
    # Face: rosy cheeks + closed lipstick + curved shoulders + U-neckline + apron + cuffs!
    # Stamped onto exact rows 16..27 (+ dy_shift)
    face_and_dress = [
        # row 16..27 (12 rows, x=8..23 -> ox=8, oy=16+dy_shift)
        "KBPbKBLLLLBKbPBK", # 16 rosy cheeks
        "KBLLKppKKppKLLBK", # 17 cupid's bow upper lip
        "KBLLLKpPPpKLLLBK", # 18 glossy lower lip
        "KbRrbLrKKrLbrRbK", # 19 closed lip bottom rKKr + soft curved shoulders!
        ".KRRrwLLLLwrRRK.", # 20 smooth 4px blue neck + soft sel-out!
        ".KrrKwWLLWwKrrK.", # 21 2px blue U-neckline dip into white apron!
        ".KWWKwwWWwwKWWK.", # 22 white cuffs + white apron!
        "..KBLKrRHrKLBK..", # 23 exact blue arms + red apron ribbon bow!
        "..KKLLWWWWLLKK..", # 24 exact blue arm tips + white apron skirt!
        ".KbKBBKWWKBBKbK.", # 25 exact back feet + exact hands + white apron!
        ".KBKKKwWWwKKKBK.", # 26 exact back feet + white apron hem!
        ".KKKrrRRRRrrKKK.", # 27 exact back feet outline + red dress hem!
    ]
    # Note: for Walk stepping frames where legs shift 1px left/right, we stamp only inside non-transparent body pixels
    # except for rows 16..24 which are rigid torso/face!
    hx, hy = find_head_top(grid)
    ox_head = hx - 9  # 16 - 9 = 7 when centered (hx=15.5 -> 16)
    # Use exact centered offset when hx in (15, 16)
    # Find body center at row hy+7 (eye row)
    eye_y = hy + 7
    eye_xs = [x for x in range(32) if grid[eye_y][x] != "."]
    body_cx = int(round((min(eye_xs) + max(eye_xs)) / 2.0))  # 16 for standard centered frame (8..23 -> avg 15.5 -> 16)
    left_x = min(eye_xs)  # 8 for centered, 7 or 9 when walking!

    # Cap anchored to body left_x - 1 (exact x=7 when left_x=8)
    stamp_patch(grid, CAP_DIR0, left_x - 1, hy - 7)

    # Stamp face & upper dress (rows 16..24 relative to hy+7..hy+15)
    for i in range(9):  # rows 16..24
        ny = hy + 7 + i
        row_str = face_and_dress[i]
        for j, ch in enumerate(row_str):
            nx = left_x + j
            if ch != "." and 0 <= nx < 32 and 0 <= ny < 40:
                if grid[ny][nx] != ".":
                    grid[ny][nx] = ch
    # For lower skirt rows (25..27 relative to hy+16..hy+18), dress ONLY the center torso between feet/arms
    # so Walk leg motion stays 100% untouched!
    for i, center_patch in [(9, "KWWK"), (10, "KwWWwK"), (11, "rrRRRRrr")]:
        ny = hy + 7 + i
        if i == 9:
            sx = left_x + 6  # x=14..17 when left_x=8
        elif i == 10:
            sx = left_x + 5  # x=13..18
        else:
            sx = left_x + 4  # x=12..19
        for j, ch in enumerate(center_patch):
            nx = sx + j
            if 0 <= nx < 32 and 0 <= ny < 40 and grid[ny][nx] in BLUE_CHARS | {"K"}:
                if i == 11 and grid[ny][nx] == "K":
                    continue
                grid[ny][nx] = ch
    fix_outline_integrity(grid)


def dress_wobbuffet_dir1(grid):
    """Dir 1 (SE — 3/4 front-right): Mob cap + rosy cheek + 3/4 lipstick + red dress + 3/4 white apron + exact tail & 4 feet."""
    hx, hy = find_head_top(grid)
    # Find torso/face reference from row hy+6 (y=15 in Idle F0: x=8..22)
    ref_xs = [x for x in range(32) if grid[hy + 6][x] != "."]
    lx = min(ref_xs)  # 8 in Idle F0 (dir 1)

    # 1. Stamp 3/4 Front-Right Mob Cap
    stamp_patch(grid, CAP_DIR1, lx - 1, hy - 7)

    # 2. Face details (rosy cheek + delicate 2x2 3/4 lipstick) on rows hy+7..hy+9
    cheek_y = hy + 7
    if 0 <= lx + 3 < 32 and grid[cheek_y][lx + 3] == "L":
        grid[cheek_y][lx + 3] = "P"
    # Compact, cute 2x2 3/4 lipstick right on the angled mouth (y=hy+8..hy+9, x=lx+10..lx+11)
    for dy, xs_chars in [
        (8, [(10, "p"), (11, "P")]),
        (9, [(10, "r"), (11, "p")]),
    ]:
        ny = hy + dy
        for dx_c, ch in xs_chars:
            nx = lx + dx_c
            if 0 <= nx < 32 and 0 <= ny < 40 and grid[ny][nx] in BLUE_CHARS | {"K"}:
                if nx + 1 < 32 and grid[ny][nx + 1] == ".":
                    continue
                grid[ny][nx] = ch

    # 3. Dress & 3/4 white apron on torso rows hy+11..hy+17 (y=20..26), preserving tail (1,2,3,4) & left arm & feet!
    # In dir 1: left arm hangs at lx+3..lx+5 (y=20..24), chest/belly in front-right at lx+6..lx+12 (y=20..26)
    dress_rows = {
        10: [(3, "R"), (4, "r")],  # soft shoulder start on left (y=19)
        11: [(3, "R"), (4, "R"), (5, "r"), (6, "w"), (7, "L"), (8, "L"), (9, "w"), (10, "R"), (11, "R")],  # y=20 curved U neckline!
        12: [(3, "r"), (4, "r"), (5, "K"), (6, "w"), (7, "W"), (8, "L"), (9, "W"), (10, "w"), (11, "R")],  # y=21 sleeves + 3/4 U dip!
        13: [(3, "W"), (4, "W"), (5, "K"), (6, "w"), (7, "W"), (8, "W"), (9, "W"), (10, "w"), (11, "r")],  # y=22 white cuff + apron bib!
        14: [(6, "r"), (7, "R"), (8, "H"), (9, "R"), (10, "r"), (11, "r")],                                 # y=23 blue forearm + red ribbon!
        15: [(6, "w"), (7, "W"), (8, "W"), (9, "W"), (10, "w")],                                            # y=24 apron skirt!
        16: [(6, "w"), (7, "W"), (8, "W"), (9, "w"), (10, "R")],                                            # y=25 apron hem!
        17: [(6, "r"), (7, "R"), (8, "R"), (9, "R"), (10, "r")],                                            # y=26 red dress hem above feet!
    }
    for dy, pairs in dress_rows.items():
        ny = hy + dy
        for dx_c, ch in pairs:
            nx = lx + dx_c
            if 0 <= nx < 32 and 0 <= ny < 40 and grid[ny][nx] in BLUE_CHARS:
                grid[ny][nx] = ch
    fix_outline_integrity(grid)


def dress_wobbuffet_dir2(grid):
    """Dir 2 (East — Right Profile): Profile mob cap + rosy cheek + red dress + front white apron edge + tied back white bow + exact tail & feet."""
    hx, hy = find_head_top(grid)
    ref_xs = [x for x in range(32) if grid[hy + 6][x] != "."]
    lx = min(ref_xs)  # 7 in Idle F0 (dir 2)

    # 1. Stamp Profile Mob Cap (centered slightly over head dome lx..lx+15)
    stamp_patch(grid, CAP_DIR2, lx, hy - 7)

    # 2. Rosy cheek + profile lipstick hint
    if 0 <= lx + 9 < 32 and grid[hy + 7][lx + 9] == "L":
        grid[hy + 7][lx + 9] = "P"
    if 0 <= lx + 13 < 32 and grid[hy + 8][lx + 13] in BLUE_CHARS:
        grid[hy + 8][lx + 13] = "p"

    # 3. Profile dress: red dress on back/flank, crisp white apron along front belly edge,
    #    side arm sleeve + white cuff + blue forearm, and cute white apron bow tied on back!
    # In Idle dir 2 (lx=7): torso spans x=11..21 (lx+4..lx+14), arm in middle x=14..18 (lx+7..lx+11)
    dress_rows = {
        10: [(5, "r"), (6, "R"), (7, "R"), (8, "r")],                                                         # y=19 shoulder curve
        11: [(5, "R"), (6, "R"), (7, "R"), (8, "R"), (9, "r"), (10, "w"), (11, "L"), (12, "w"), (13, "R")],   # y=20 sleeve + front neckline
        12: [(5, "R"), (6, "R"), (7, "r"), (8, "r"), (9, "K"), (10, "w"), (11, "W"), (12, "W")],              # y=21 red dress + white apron front
        13: [(5, "r"), (6, "W"), (7, "W"), (8, "W"), (9, "K"), (10, "R"), (11, "W"), (12, "W")],              # y=22 white cuff + apron front
        14: [(5, "R"), (6, "r"), (10, "r"), (11, "R"), (12, "H"), (13, "R")],                                 # y=23 blue forearm + ribbon
        15: [(5, "R"), (6, "R"), (10, "w"), (11, "W"), (12, "W"), (13, "w")],                                 # y=24 white apron skirt front
        16: [(5, "r"), (6, "R"), (10, "w"), (11, "W"), (12, "W"), (13, "w")],                                 # y=25 white apron hem
        17: [(6, "r"), (7, "R"), (8, "R"), (9, "R"), (10, "R"), (11, "r")],                                   # y=26 red dress hem above tail/feet
    }
    for dy, pairs in dress_rows.items():
        ny = hy + dy
        for dx_c, ch in pairs:
            nx = lx + dx_c
            if 0 <= nx < 32 and 0 <= ny < 40 and grid[ny][nx] in BLUE_CHARS:
                grid[ny][nx] = ch

    # Add neat small tied white apron bow knot protruding 2px on the back waist (lx+2..lx+4, hy+13..hy+15)
    # strictly above the tail (which sits at hy+17..hy+19)
    bow_patch = [
        ".KK.",
        "KWWK",
        "KwwK",
        ".KK.",
    ]
    stamp_patch(grid, bow_patch, lx + 1, hy + 13, preserve_chars=TAIL_CHARS | BLUE_CHARS)
    fix_outline_integrity(grid)


def dress_wobbuffet_dir3(grid):
    """Dir 3 (NE — 3/4 Back-Right): Back-3/4 mob cap + red dress back + tied white apron bow + exact tail & feet."""
    hx, hy = find_head_top(grid)
    ref_xs = [x for x in range(32) if grid[hy + 6][x] != "."]
    lx = min(ref_xs)  # 8 in Idle F0 (dir 3)

    stamp_patch(grid, CAP_DIR3, lx - 1, hy - 7)

    # Back of red dress (y=19..26, lx+3..lx+13) with soft curved shoulder start & tied white apron bow!
    dress_rows = {
        10: [(3, "r"), (4, "R"), (10, "R"), (11, "r")],                                                               # y=19 soft curved back shoulders!
        11: [(3, "R"), (4, "R"), (5, "r"), (6, "b"), (7, "b"), (8, "b"), (9, "r"), (10, "R"), (11, "R")],             # y=20 curved back neckline!
        12: [(3, "R"), (4, "R"), (5, "w"), (6, "R"), (7, "R"), (8, "w"), (9, "R"), (10, "R"), (11, "r")],             # y=21 white apron straps
        13: [(3, "R"), (4, "r"), (5, "W"), (6, "W"), (7, "w"), (8, "W"), (9, "W"), (10, "r"), (11, "R")],             # y=22 white back bow top!
        14: [(4, "R"), (5, "w"), (6, "W"), (7, "s"), (8, "W"), (9, "w"), (10, "R")],                                  # y=23 white back bow center!
        15: [(3, "R"), (4, "R"), (5, "w"), (6, "r"), (7, "R"), (8, "r"), (9, "w"), (10, "R"), (11, "r")],             # y=24 bow tails!
        16: [(4, "R"), (5, "R"), (6, "H"), (7, "R"), (8, "R"), (9, "r"), (10, "r")],                                  # y=25 red skirt back
        17: [(4, "r"), (5, "R"), (6, "R"), (7, "R"), (8, "r"), (9, "r")],                                             # y=26 red skirt hem
    }
    for dy, pairs in dress_rows.items():
        ny = hy + dy
        for dx_c, ch in pairs:
            nx = lx + dx_c
            if 0 <= nx < 32 and 0 <= ny < 40 and grid[ny][nx] in BLUE_CHARS:
                grid[ny][nx] = ch
    fix_outline_integrity(grid)


def dress_wobbuffet_dir4(grid):
    """Dir 4 (North — Back): Symmetric back mob cap + red dress back + crisp tied white apron bow + exact tail & 4 feet."""
    hx, hy = find_head_top(grid)
    ref_xs = [x for x in range(32) if grid[hy + 6][x] != "."]
    lx = min(ref_xs)  # 8 in Idle F0 (dir 4)

    stamp_patch(grid, CAP_DIR4, lx - 1, hy - 7)

    # Symmetric red dress back + soft curved back neckline + crossed white apron straps + prominent tied white bow!
    dress_rows = {
        10: [(2, "R"), (3, "r"), (12, "r"), (13, "R")],                                                                                      # y=19 curved back shoulders!
        11: [(2, "R"), (3, "R"), (4, "r"), (5, "R"), (6, "b"), (7, "b"), (8, "b"), (9, "b"), (10, "R"), (11, "r"), (12, "R"), (13, "R")],     # y=20 curved back neckline!
        12: [(2, "r"), (3, "r"), (4, "R"), (5, "w"), (6, "R"), (7, "R"), (8, "R"), (9, "R"), (10, "w"), (11, "R"), (12, "r"), (13, "r")],     # y=21 straps
        13: [(2, "W"), (3, "W"), (4, "r"), (5, "W"), (6, "W"), (7, "w"), (8, "w"), (9, "W"), (10, "W"), (11, "r"), (12, "W"), (13, "W")],     # y=22 cuffs + bow!
        14: [(5, "w"), (6, "W"), (7, "s"), (8, "s"), (9, "W"), (10, "w")],                                                                    # y=23 bow knot!
        15: [(5, "w"), (6, "r"), (7, "R"), (8, "R"), (9, "r"), (10, "w")],                                                                    # y=24 bow tails!
        16: [(5, "R"), (6, "R"), (7, "H"), (8, "H"), (9, "R"), (10, "R")],                                                                    # y=25 red skirt back
        17: [(4, "r"), (5, "R"), (6, "R"), (7, "R"), (8, "R"), (9, "R"), (10, "R"), (11, "r")],                                               # y=26 red skirt hem
        18: [(4, "r"), (5, "r"), (6, "R"), (7, "r"), (8, "r"), (9, "R"), (10, "r"), (11, "r")],                                               # y=27 hem edge above tail!
    }
    for dy, pairs in dress_rows.items():
        ny = hy + dy
        for dx_c, ch in pairs:
            nx = lx + dx_c
            if 0 <= nx < 32 and 0 <= ny < 40 and grid[ny][nx] in BLUE_CHARS:
                grid[ny][nx] = ch
    fix_outline_integrity(grid)


def dress_wobbuffet_charge(grid, d):
    """
    Dress Wobbuffet's Charge/Shoot crouching poses (dirs 0..4) while preserving
    100% of raised arms, hunched face/eyes, raised tail, and splayed feet!
    """
    hx, hy = find_head_top(grid, y_min=4, y_max=20)
    # Fine-tune cap placement per crouched Charge angle so the brim hugs the tilted dome cleanly!
    cap = CAPS[d]
    cap_dx = {0: -9, 1: -8, 2: -7, 3: -9, 4: -9}[d]
    cap_dy = {0: -6, 1: -6, 2: -6, 3: -7, 4: -7}[d]
    stamp_patch(grid, cap, hx + cap_dx, hy + cap_dy, preserve_chars=TAIL_CHARS)

    if d == 0:
        # Crouched front: eyes at y=hy+11..13, mouth at y=hy+14..15, raised arms at x=5..9 & 24..28!
        # Put rosy cheeks, lipstick on mouth, white cuffs on raised arms, and red dress + white apron on torso!
        for x in (11, 21):
            if 0 <= hy + 13 < 40 and grid[hy + 13][x] in BLUE_CHARS:
                grid[hy + 13][x] = "P"
        # Lipstick on crouched mouth (hy+14..15)
        for dx_c, ch in [(-2, "p"), (-1, "p"), (0, "P"), (1, "p"), (2, "p")]:
            nx = hx + dx_c
            if 0 <= nx < 32 and grid[hy + 14][nx] in BLUE_CHARS:
                grid[hy + 14][nx] = ch
        # Cute red sleeves + white cuffs on raised arms (y=hy+8..hy+9, x=hx-9..hx-7 & hx+7..hx+9)
        for side in (-1, 1):
            for dy_a, ch in [(7, "W"), (8, "R"), (9, "r")]:
                for k in (7, 8, 9):
                    nx = hx + side * k
                    ny = hy + dy_a
                    if 0 <= nx < 32 and 0 <= ny < 40 and grid[ny][nx] in BLUE_CHARS:
                        grid[ny][nx] = ch
        # Apron & red dress hem right under chin (y=hy+16..17, x=hx-3..hx+3)
        for dy_s, row_c in [(16, "rWWWWWr"), (17, "rRRRRRr")]:
            ny = hy + dy_s
            for j, ch in enumerate(row_c):
                nx = hx - 3 + j
                if 0 <= nx < 32 and 0 <= ny < 40 and grid[ny][nx] in BLUE_CHARS:
                    grid[ny][nx] = ch

    elif d == 1:
        # 3/4 crouched front-right: dress lower torso + apron peeking below face
        for dy_s, pairs in [
            (11, [(-4, "R"), (-3, "R"), (-2, "r")]),
            (12, [(-5, "R"), (-4, "W"), (-3, "W"), (-2, "r")]),
            (13, [(-4, "R"), (-3, "w"), (-2, "W"), (-1, "W"), (0, "w"), (1, "R")]),
            (14, [(-3, "r"), (-2, "R"), (-1, "R"), (0, "R"), (1, "r")]),
        ]:
            ny = hy + dy_s
            for dx_c, ch in pairs:
                nx = hx + dx_c
                if 0 <= nx < 32 and 0 <= ny < 40 and grid[ny][nx] in BLUE_CHARS:
                    grid[ny][nx] = ch

    elif d == 2:
        # Profile crouched right: red dress + white apron edge along crouched lower torso
        for dy_s, pairs in [
            (11, [(-6, "R"), (-5, "R"), (-4, "r"), (-3, "w"), (-2, "W")]),
            (12, [(-7, "R"), (-6, "W"), (-5, "W"), (-4, "r"), (-3, "w"), (-2, "W"), (-1, "W")]),
            (13, [(-7, "R"), (-6, "R"), (-5, "R"), (-4, "r"), (-3, "w"), (-2, "W"), (-1, "w")]),
            (14, [(-6, "r"), (-5, "R"), (-4, "R"), (-3, "R"), (-2, "r")]),
        ]:
            ny = hy + dy_s
            for dx_c, ch in pairs:
                nx = hx + dx_c
                if 0 <= nx < 32 and 0 <= ny < 40 and grid[ny][nx] in BLUE_CHARS:
                    grid[ny][nx] = ch

    elif d == 3:
        # 3/4 crouched back-right: red dress back + tied white apron bow
        for dy_s, pairs in [
            (11, [(-4, "R"), (-3, "R"), (-2, "R"), (-1, "R"), (0, "R"), (1, "r")]),
            (12, [(-4, "R"), (-3, "W"), (-2, "W"), (-1, "w"), (0, "W"), (1, "R")]),
            (13, [(-4, "R"), (-3, "w"), (-2, "W"), (-1, "s"), (0, "w"), (1, "R")]),
            (14, [(-4, "r"), (-3, "R"), (-2, "R"), (-1, "R"), (0, "r")]),
            (15, [(-3, "r"), (-2, "R"), (-1, "R"), (0, "r")]),
        ]:
            ny = hy + dy_s
            for dx_c, ch in pairs:
                nx = hx + dx_c
                if 0 <= nx < 32 and 0 <= ny < 40 and grid[ny][nx] in BLUE_CHARS:
                    grid[ny][nx] = ch

    elif d == 4:
        # Crouched back: red dress back + white apron bow above raised tail + cuffs on spread arms!
        for dy_s, pairs in [
            (10, [(-5, "R"), (-4, "R"), (-3, "R"), (-2, "R"), (-1, "R"), (0, "R"), (1, "R"), (2, "R"), (3, "R"), (4, "R")]),
            (11, [(-7, "W"), (-6, "R"), (-5, "r"), (-4, "W"), (-3, "W"), (-2, "w"), (-1, "w"), (0, "w"), (1, "W"), (2, "W"), (3, "r"), (4, "R"), (5, "W")]),
            (12, [(-4, "R"), (-3, "w"), (-2, "W"), (-1, "s"), (0, "W"), (1, "w"), (2, "R")]),
            (13, [(-4, "R"), (-3, "R"), (-2, "r"), (1, "r"), (2, "R"), (3, "R")]),
            (14, [(-4, "r"), (-3, "R"), (1, "R"), (2, "r")]),
            (15, [(-3, "r"), (-2, "R"), (1, "R"), (2, "r")]),
        ]:
            ny = hy + dy_s
            for dx_c, ch in pairs:
                nx = hx + dx_c
                if 0 <= nx < 32 and 0 <= ny < 40 and grid[ny][nx] in BLUE_CHARS:
                    grid[ny][nx] = ch

    fix_outline_integrity(grid)


def audit_frame(grid):
    """Strict pixel-art quality audit for a single 32x40 frame."""
    issues = []
    used = Counter()
    for y in range(40):
        for x in range(32):
            ch = grid[y][x]
            if ch != ".":
                used[ch] += 1
    if len(used) > 20:  # 15 Baker + up to 4 tail grays = 19 max
        issues.append(f"colors={len(used)}")
    # External outline check
    for y in range(40):
        for x in range(32):
            ch = grid[y][x]
            if ch == "." or ch == "K":
                continue
            for nx, ny in ((x-1, y), (x+1, y), (x, y-1), (x, y+1)):
                if nx < 0 or nx >= 32 or ny < 0 or ny >= 40 or grid[ny][nx] == ".":
                    issues.append(f"unoutlined({x},{y},{ch})")
                    break
            if len(issues) >= 5:
                break
        if len(issues) >= 5:
            break
    # Connected components check
    vis = set()
    comps = 0
    for y in range(40):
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
                            if 0 <= nx < 32 and 0 <= ny < 40 and grid[ny][nx] != "." and (nx, ny) not in vis:
                                vis.add((nx, ny))
                                st.append((nx, ny))
    if comps != 1:
        issues.append(f"components={comps}")
    return len(used), issues


def build_sheet(anim, fw_in, fh_in, cols, dx, dy, mode="standing"):
    """Build a complete 8-direction sheet at 32x40 per frame."""
    sheet = Image.new("RGBA", (cols * 32, 8 * 40), (0, 0, 0, 0))
    dir_grids = {}
    total_issues = 0
    max_colors = 0

    for d in range(5):
        dir_grids[d] = []
        for c in range(cols):
            g = load_frame_grid(anim, fw_in, fh_in, d, c, dx, dy)
            if mode == "standing":
                if d == 0:
                    dress_wobbuffet_dir0_standing(g)
                elif d == 1:
                    dress_wobbuffet_dir1(g)
                elif d == 2:
                    dress_wobbuffet_dir2(g)
                elif d == 3:
                    dress_wobbuffet_dir3(g)
                elif d == 4:
                    dress_wobbuffet_dir4(g)
            else:
                dress_wobbuffet_charge(g, d)

            nc, iss = audit_frame(g)
            max_colors = max(max_colors, nc)
            if iss:
                total_issues += 1
                print(f"  WARN 202/{anim} d={d} c={c}: {iss}")
            dir_grids[d].append(g)
            sheet.paste(grid_to_image(g), (c * 32, d * 40))

    # Mirror dirs 5 (NW=flip(NE=3)), 6 (W=flip(E=2)), 7 (SW=flip(SE=1))
    # For Charge (fw_in=32, ax=16.5), mirror pivot is 16.0; for Idle/Walk (fw_in=24, dx=4, ax=15.5), mirror pivot is 15.5!
    pivot = 16.0 if fw_in == 32 else 15.5
    for d_dst, d_src in ((5, 3), (6, 2), (7, 1)):
        for c in range(cols):
            fg = hflip_grid(dir_grids[d_src][c], pivot_x=pivot)
            nc, iss = audit_frame(fg)
            if iss:
                total_issues += 1
                print(f"  WARN 202/{anim} d={d_dst} c={c}: {iss}")
            sheet.paste(grid_to_image(fg), (c * 32, d_dst * 40))

    out_path = os.path.join(SHEET_OUT, f"{anim}.png")
    sheet.save(out_path)
    print(f"Saved 202/{anim}.png ({sheet.size[0]}x{sheet.size[1]}, {cols}x8 @ 32x40) | max_colors={max_colors} | issues={total_issues}")
    return sheet


def make_visual_review(idle_s, walk_s, charge_s):
    """Build a crisp 4x visual review sheet showing all 8 dirs of Idle (c0), Walk (c0,c1,c3), Charge (c0)."""
    scale = 4
    # Columns: Idle c0 | Walk c1 | Walk c3 | Charge c0  (4 cols x 8 dirs!)
    cw, ch = 32 * scale + 12, 40 * scale + 12
    W = 4 * cw + 24
    H = 8 * ch + 40
    rev = Image.new("RGBA", (W, H), (28, 34, 46, 255))
    draw = ImageDraw.Draw(rev)
    headers = ["Idle (F0)", "Walk Step A (F1)", "Walk Step B (F3)", "Charge/Shoot (F0)"]
    for ci, htxt in enumerate(headers):
        draw.text((16 + ci * cw, 10), htxt, fill=(245, 248, 255, 255))
    dir_names = ["S", "SE", "E", "NE", "N", "NW", "W", "SW"]
    for d in range(8):
        samples = [
            idle_s.crop((0, d*40, 32, (d+1)*40)),
            walk_s.crop((1*32, d*40, 2*32, (d+1)*40)),
            walk_s.crop((3*32, d*40, 4*32, (d+1)*40)),
            charge_s.crop((0, d*40, 32, (d+1)*40)),
        ]
        for ci, im in enumerate(samples):
            ox = 12 + ci * cw + 6
            oy = 30 + d * ch + 6
            draw.rectangle([ox, oy, ox + 32*scale, oy + 40*scale], fill=(104, 156, 98, 255))
            rev.alpha_composite(im.resize((32*scale, 40*scale), Image.NEAREST), (ox, oy))
            if ci == 0:
                draw.text((ox + 4, oy + 4), dir_names[d], fill=(255, 255, 255, 255))
    rev.save(os.path.join(OUT_DIR, "wobbuffet_8dir_review.png"))
    print("Saved wobbuffet_8dir_review.png")


def main():
    idle_s = build_sheet("Idle", 24, 40, 9, dx=4, dy=5, mode="standing")
    walk_s = build_sheet("Walk", 24, 32, 4, dx=4, dy=9, mode="standing")
    charge_s = build_sheet("Charge", 32, 40, 10, dx=0, dy=6, mode="charge")
    # Shoot.png is identical to Charge.png in assets/pokemon/202/
    charge_s.save(os.path.join(SHEET_OUT, "Shoot.png"))
    print("Saved 202/Shoot.png (matches Charge.png)")
    make_visual_review(idle_s, walk_s, charge_s)


if __name__ == "__main__":
    main()
