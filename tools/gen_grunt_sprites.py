"""Folhas dos recrutas da Equipe Rocket (plano docs/plans/2026-12-09-kanto.md, fatia K6).

Pixel art original, desenhada aqui em código (sem referência baixada): um recruta (`m`) e uma recruta (`f`) com o
uniforme preto, o boné com a aba, o R vermelho no peito, cinto, luvas e botas cinza-claras. Saída no formato das folhas
SpriteCollab que o port já desenha (PmdSprite): colunas = quadros, 8 linhas = direções (baixo, baixo-direita, direita,
cima-direita, cima, cima-esquerda, esquerda, baixo-esquerda), pés no (ax, ay), contorno preto de 1 px, cores chapadas.
Gera assets/trainers/rocket_grunt_<v>/Idle.png, Walk.png, Run.png, Trip.png e meta.json (quadros, durações em 1/60 s e
âncora). Run = corrida afobada (braços para cima, gotas de suor); Trip = o tropeço (plano mapas-secretos, S0): perde o pé,
voa, bate no chão com poeira, fica caído, levanta a cabeça, apoia as mãos e agacha pondo o boné. O Trip só existe de lado
(direita e o espelho) e tem o corpo centrado na âncora.

Vistas desenhadas: frente, lado (direita) e costas; as diagonais saem delas (a frente com o rosto virado 1 px, as costas
com a nuca virada), e a esquerda é o espelho da direita. Uso: python3 tools/gen_grunt_sprites.py (só PIL).
"""

import json
import os

from PIL import Image

W, H = 24, 32
AX, AY = 11.5, 28.5
ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "trainers"))

PAL = {
    "k": (8, 8, 12),        # contorno
    "B": (28, 28, 36),      # uniforme (sombra)
    "b": (46, 46, 58),      # uniforme
    "l": (72, 72, 90),      # uniforme (luz)
    "R": (200, 32, 43),     # R vermelho
    "r": (130, 18, 26),     # R (sombra)
    "w": (226, 222, 214),   # luva, bota, cinto
    "g": (150, 146, 140),   # luva/bota (sombra)
    "s": (240, 196, 160),   # pele
    "S": (198, 146, 112),   # pele (sombra)
    "e": (24, 20, 30),      # olho
    "h": (120, 32, 64),     # cabelo da recruta
    "H": (78, 18, 42),      # cabelo (sombra)
    "N": (58, 44, 46),      # cabelo do recruta (só aparece sem o boné)
    "n": (38, 28, 32),      # cabelo do recruta (sombra)
    "c": (150, 214, 240),   # suor
    "D": (176, 168, 182),   # poeira (luz)
    "d": (118, 110, 128),   # poeira (sombra)
    "y": (255, 214, 74),    # estrelinha da tontura
}


def blank(w=W, h=H):
    return [[None] * w for _ in range(h)]


def put(c, x, y, k):
    if 0 <= y < len(c) and 0 <= x < len(c[0]):
        c[y][x] = k


def rect(c, x0, y0, x1, y1, k):
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            put(c, x, y, k)


def figure(view, step, breath, female, turn):
    """view: 'front' | 'side' | 'back'. step: -1, 0, 1 (perna da frente). breath: 0/1 (ombros sobem). turn: -1/0/1 (rosto
    virado 1 px nas diagonais)."""
    c = blank()
    cx = 11
    foot = 28
    top = 4 - breath  # alto da cabeça
    # Pernas e botas.
    if view == "side":
        fwd = step
        rect(c, cx - 1 + fwd * 2, foot - 6, cx + 1 + fwd * 2, foot - 2, "B")
        rect(c, cx - 1 - fwd * 2, foot - 6, cx + 1 - fwd * 2, foot - 2, "b")
        rect(c, cx - 1 + fwd * 2, foot - 2, cx + 2 + fwd * 2, foot - 1, "w")
        rect(c, cx - 1 - fwd * 2, foot - 2, cx + 2 - fwd * 2, foot - 1, "g")
    else:
        ll = -1 if step < 0 else 0
        rl = -1 if step > 0 else 0
        rect(c, cx - 3, foot - 6, cx - 1, foot - 2 + ll, "b")
        rect(c, cx + 1, foot - 6, cx + 3, foot - 2 + rl, "B")
        rect(c, cx - 3, foot - 2 + ll, cx - 1, foot - 1 + ll, "w")
        rect(c, cx + 1, foot - 2 + rl, cx + 3, foot - 1 + rl, "g")
    # Tronco.
    t0 = top + 9
    t1 = foot - 7
    if view == "side":
        rect(c, cx - 2, t0, cx + 2, t1, "b")
        rect(c, cx - 2, t0, cx - 2, t1, "B")
        rect(c, cx + 2, t0, cx + 2, t1 - 1, "l")
        rect(c, cx - 2, t1, cx + 2, t1, "w")  # cinto
        # Braço balançando (oposto à perna).
        sw = -step
        rect(c, cx - 1 + sw, t0 + 1, cx + 0 + sw, t1 - 1, "l")
        put(c, cx - 1 + sw, t0 + 1, "b")
        rect(c, cx - 1 + sw, t1, cx + 0 + sw, t1 + 1, "w")
        put(c, cx + 2, t0 + 2, "R")
    else:
        rect(c, cx - 4, t0, cx + 4, t1, "b")
        rect(c, cx - 4, t0, cx - 4, t1, "l")
        rect(c, cx + 4, t0, cx + 4, t1, "B")
        rect(c, cx - 4, t1, cx + 4, t1, "w")  # cinto
        put(c, cx, t1, "g")
        # Braços com as luvas (balançam ao andar).
        la = step
        ra = -step
        rect(c, cx - 6, t0 + 1, cx - 5, t1 - 1 + la, "b")
        rect(c, cx + 5, t0 + 1, cx + 6, t1 - 1 + ra, "B")
        rect(c, cx - 6, t1 + la, cx - 5, t1 + 1 + la, "w")
        rect(c, cx + 5, t1 + ra, cx + 6, t1 + 1 + ra, "g")
        if view == "front":
            # O R vermelho no peito (5 × 5).
            glyph = ["RRRR.", "R...R", "RRRR.", "R..R.", "R...R"]
            for gy, row in enumerate(glyph):
                for gx, ch in enumerate(row):
                    if ch != ".":
                        put(c, cx - 2 + gx + turn, t0 + 1 + gy, ch)
    # Cabeça.
    h0 = top
    if view == "back":
        rect(c, cx - 3, h0 + 2, cx + 3, h0 + 8, "B" if not female else "h")
        rect(c, cx - 3, h0 + 8, cx + 3, h0 + 8, "S")
    elif view == "side":
        rect(c, cx - 2, h0 + 2, cx + 3, h0 + 8, "s")
        rect(c, cx - 2, h0 + 2, cx - 1, h0 + 8, "S")
        put(c, cx + 2, h0 + 5, "e")
        put(c, cx + 3, h0 + 7, "S")
    else:
        rect(c, cx - 3, h0 + 2, cx + 3, h0 + 8, "s")
        rect(c, cx + 3, h0 + 3, cx + 3, h0 + 8, "S")
        put(c, cx - 1 + turn, h0 + 5, "e")
        put(c, cx + 1 + turn, h0 + 5, "e")
        put(c, cx + turn, h0 + 7, "S")
    # Cabelo da recruta: rabo de cavalo atrás (lado e costas) e franja nas laterais.
    if female:
        if view == "side":
            rect(c, cx - 4, h0 + 3, cx - 3, h0 + 10, "h")
            rect(c, cx - 5, h0 + 6, cx - 5, h0 + 11, "H")
        elif view == "back":
            rect(c, cx - 1, h0 + 6, cx + 1, h0 + 12, "H")
        else:
            put(c, cx - 4, h0 + 4, "h")
            put(c, cx + 4, h0 + 4, "H")
            rect(c, cx - 4, h0 + 5, cx - 4, h0 + 9, "h")
            rect(c, cx + 4, h0 + 5, cx + 4, h0 + 9, "H")
    # Boné preto com a aba (e o R pequeno na frente).
    rect(c, cx - 3, h0, cx + 3, h0 + 2, "b")
    rect(c, cx - 2, h0 - 1, cx + 2, h0 - 1, "b")
    put(c, cx - 2, h0, "l")
    if view == "front":
        rect(c, cx - 4, h0 + 3, cx + 4, h0 + 3, "B")
        put(c, cx + turn, h0 + 1, "R")
    elif view == "side":
        rect(c, cx + 1, h0 + 3, cx + 5, h0 + 3, "B")
        put(c, cx + 1, h0 + 1, "R")
    else:
        rect(c, cx - 3, h0 + 3, cx + 3, h0 + 3, "B")
    return c


def outline(c):
    out = [row[:] for row in c]
    h, w = len(c), len(c[0])
    for y in range(h):
        for x in range(w):
            if c[y][x] is not None:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and c[ny][nx] is not None and c[ny][nx] != "k":
                    out[y][x] = "k"
                    break
    return out


def mirror(c):
    return [list(reversed(row)) for row in c]


def to_image(frames_by_dir):
    n = len(frames_by_dir[0])
    h, w = len(frames_by_dir[0][0]), len(frames_by_dir[0][0][0])
    img = Image.new("RGBA", (w * n, h * 8), (0, 0, 0, 0))
    px = img.load()
    for d, frames in enumerate(frames_by_dir):
        for f, c in enumerate(frames):
            for y in range(h):
                for x in range(w):
                    k = c[y][x]
                    if k is not None:
                        px[f * w + x, d * h + y] = PAL[k] + (255,)
    return img


# ---------------------------------------------------------------- corrida afobada e tropeço

def stamp(c, rows, x0, y0):
    for y, row in enumerate(rows):
        for x, k in enumerate(row):
            if k != ".":
                put(c, x0 + x, y0 + y, k)


# De lado, inclinado para a frente: passada larga e os braços jogados para cima.
RUN_SIDE = [
    [
        "......bbbbb....",
        ".....blbbRbb...",
        ".....bbbbbbbb..",
        ".....SSssBBBBB.",
        ".....SSsses....",
        ".....SSssss.ww.",
        ".....Sssssk.wl.",
        ".ww..SSssS.ll..",
        ".wl.bblllllll..",
        "..lbbbbblll....",
        "...bbbbbbR.....",
        "...Bbbbbl......",
        "...Bbbbbl......",
        "...Bbbbbl......",
        "...Bbbbl.......",
        "...wwwww.......",
        "..BBBBbbb......",
        "..BBBBbbbb.....",
        ".BBBB..bbbb....",
        "gBBB....bbbb...",
        "gg........www..",
        ".g........wwww.",
    ],
    [
        "......bbbbb....",
        ".....blbbRbb...",
        ".....bbbbbbbb..",
        ".....SSssBBBBB.",
        ".....SSsses....",
        "..ww.SSssss....",
        "..wl.Sssssk....",
        "...l.SSssS.....",
        "...lbbllll.ww..",
        "....bbbblllll..",
        "....bbbblRl....",
        "...Bbbbbl......",
        "...Bbbbbl......",
        "...Bbbbbl......",
        "...Bbbbl.......",
        "...wwwww.......",
        "...BBbbb.......",
        "...BBbbb.......",
        "..gBBbbb.......",
        "..ggBbbb.......",
        ".....www.......",
        ".....wwww......",
    ],
]


def run_figure(view, k, female, turn):
    """Quadro k (0..3) da corrida: `figure` com os braços erguidos (frente e costas) ou RUN_SIDE (lado), e o suor voando."""
    step = (1, 0, -1, 0)[k]
    hop = 1 if step == 0 else 0
    c = blank()
    if view == "side":
        stamp(c, RUN_SIDE[0 if step != 0 else 1], 4, 7 - hop)
        if step < 0:  # a outra perna na frente: troca os tons
            for y in range(24, H):
                for x in range(W):
                    c[y][x] = {"b": "B", "B": "b", "w": "g", "g": "w"}.get(c[y][x], c[y][x])
        if female:
            stamp(c, ["..hhh", ".hhh.", "hHH..", "HH..."] if step else ["...hh", "..hhh", ".hHh.", ".HH.."], 4, 10 - hop)
    else:
        base = figure(view, step, 0, female, turn)
        for y in range(H):
            for x in (5, 6, 16, 17):  # tira os braços caídos
                if y >= 14:
                    base[y][x] = None
        for y in range(H):
            for x in range(W):
                if base[y][x] is not None:
                    put(c, x, y - hop, base[y][x])
        up_l, up_r = (7, 3) if step >= 0 else (3, 7)
        if step == 0:
            up_l = up_r = 5
        for x0, up, tone, glove in ((5, up_l, "b", "w"), (16, up_r, "B", "g")):
            rect(c, x0, 14 - up - hop, x0 + 1, 16 - hop, tone)
            rect(c, x0, 12 - up - hop, x0 + 1, 13 - up - hop, glove)
        if view == "front":  # boca aberta
            put(c, 11 + turn, 11 - hop, "e")
            put(c, 11 + turn, 12 - hop, "e")
    c = outline(c)
    drops = ((2, 8), (0, 12)) if k % 2 == 0 else ((1, 5), (3, 10))
    for x, y in drops:
        put(c, x, y, "c")
        put(c, x, y + 1, "c")
        if view != "side":
            put(c, W - 1 - x, y + 1, "c")
    return c


TW, TH = 56, 34
TAX, TAY = 27.5, 30.5
CAP = [
    ".bbbb...",
    "blbRbb..",
    "bbbbbBBB",
]
# (corpo, x, y da base do corpo, (x, y) do boné solto ou None)
TRIP = [
    ([  # perde o pé
        "..........NNNN....",
        ".........NNNssss..",
        ".........NNSsses.w",
        ".........SSssssSlw",
        ".........SsssekSl.",
        ".ww.......Sssslll.",
        ".wlb...bbbblllll..",
        "...bbbbbbbblRb....",
        "......Bbbbbbb.....",
        "......Bbbbbl......",
        ".....Bbbbbbl......",
        ".....Bbbbbl.......",
        ".....wwwwww.......",
        "....BBBbbbb.......",
        "...BBB.bbbb.......",
        "..BBB...bbbb......",
        ".BBB.....bbb......",
        "gBB......bbb......",
        "gg.......wwww.....",
        ".g.......gggg.....",
    ], 19, 30, (28, 8)),
    ([  # no ar, esticado
        "......................NNNN......",
        "ww......llllllllll...NNNsss..www",
        "gwbbbb.wlbbbbbbbbbblNNSsseslllww",
        ".gbbbbbwbbbbbbbbbbblSSssssllll..",
        "...bBBBwbbbbbbbbbRbb.Ssseklb....",
        "..BBBBBwBBBBBBBBBBB...SSS.......",
        "wwBBB...........................",
        "gwB.............................",
        ".g..............................",
    ], 12, 25, (37, 4)),
    ([  # bate no chão de barriga, as pernas sobem
        ".ww............................",
        ".gwb...........................",
        "..gbb..................NNN.....",
        "...bbb...............NNNNNN....",
        "ww..bbb..lllllllll..NNNNsss....",
        "gwBBBbbwlbbbbbbbbbblNNSSsss....",
        ".gBBBBBwbbbbbbbbbbbbbSSsSS..ww.",
        "....BBBwBbbbbbbbbbbblllllllllww",
        ".......wBBBBBBBBBBBB.BBBBBBBlww",
    ], 12, 30, (45, 17)),
    ([  # caído, cara no chão
        ".....................NNNN......",
        ".........lllllllll..NNNNNNN....",
        "wwbbbbbwlbbbbbbbbbblNNNNSss....",
        "gwbbbbbwbbbbbbbbbbbbbNSSSsS.ww.",
        "ggBBBBBwbbbbbbbbbbbblllllllllww",
        "ggBBBBBwBBBBBBBBBBBB.BBBBBBBlww",
    ], 12, 30, (45, 30)),
    ([  # levanta a cabeça, tonto
        ".....................NNNN......",
        "....................NNNssss....",
        "....................NNSesess...",
        ".........llllllll...NSSsssss...",
        "wwbbbbbwlbbbbbbbbbbl.SSsekS....",
        "gwbbbbbwbbbbbbbbbbbbblSSSS..ww.",
        "ggBBBBBwbbbbbbbbbbbblllllllllww",
        "ggBBBBBwBBBBBBBBBBBB.BBBBBBBlww",
    ], 12, 30, (45, 30)),
    ([  # de quatro
        "..............NNNN......",
        ".............NNNssss....",
        "....lllllll..NNSsses....",
        "..lbbbbbbbbblSSsssss....",
        ".wbbbbbbbbbbbbSssSS.....",
        ".wbbbbbbbbbbRbl.........",
        ".wBBBBBBBBBBbll.........",
        ".BBBb......bbl..........",
        ".BBbb......Bbl..........",
        ".BBbbbbb...Bbl..........",
        ".gBBBBBbw..wwww.........",
        "..gg..gww..gggww........",
    ], 16, 30, (45, 30)),
    ([  # agachado, a mão põe o boné
        "....bbbbb....",
        "...blbbRbbww.",
        "...bbbbbbbwl.",
        "...NNssBBBBll",
        "...NSsses..l.",
        "...SSssss.ll.",
        "...SSsssS.l..",
        "...bbblllll..",
        "..Bbbbbbll...",
        "..BbbbbR.....",
        "..Bbbbbl.....",
        "..Bbbbbl.....",
        "..wwwwww.....",
        ".BBBbbbbb....",
        ".BBBBBbbb....",
        "..BB..bbb....",
        "gggg..wwww...",
    ], 21, 30, None),
]
TRIP_D = [7, 9, 6, 18, 14, 9, 7]
# Poeira por quadro (x, y, raio), desenhada depois do contorno: levanta na batida e se desfaz.
PUFFS = {
    0: [(17, 29, 1)],
    1: [(15, 29, 2), (20, 30, 1)],
    2: [(6, 28, 3), (11, 30, 2), (47, 28, 3), (51, 25, 2), (3, 24, 1), (43, 30, 2)],
    3: [(3, 25, 2), (8, 29, 1), (52, 25, 2), (49, 21, 1)],
}


def puff(c, cx, cy, r):
    if r == 1:
        rect(c, cx, cy - 1, cx + 1, cy - 1, "D")
        rect(c, cx, cy, cx + 1, cy, "d")
        return
    for y in range(-r, r + 1):
        for x in range(-r, r + 1):
            if x * x + y * y <= r * r + (1 if r > 1 else 0) and cy + y <= TH - 2:
                put(c, cx + x, cy + y, "D" if x + y * 2 < 1 else "d")


def trip_figure(k, female):
    rows, x0, base, cap = TRIP[k]
    c = blank(TW, TH)
    if female:  # cabelo longo da recruta: cobre a nuca e escorre para trás
        rows = [r.replace("N", "h") for r in rows]
        hy = next(i for i, r in enumerate(rows) if "h" in r)
        hx = rows[hy + 1].index("h") if "h" in rows[hy + 1] else rows[hy].index("h")
        top = base - len(rows) + 1
        if k == 6:
            hy, hx = 3, 3
        tail = {0: ["hhh", "Hhh", "HH."], 1: ["hhhhh", "HHHH."], 2: ["hhh", "Hhh"], 3: ["hhhh", "HHHH"], 4: ["hh", "hh", "HH"]}.get(k, ["hh", "hh", "Hh", "HH"])
        stamp(c, tail, x0 + hx - len(tail[0]), top + hy + (1 if k in (0, 5, 6) else 0))
    stamp(c, rows, x0, base - len(rows) + 1)
    c = outline(c)
    if cap is not None:
        hat = blank(TW, TH)
        stamp(hat, CAP, cap[0], cap[1] - 2 if cap[1] > 10 else cap[1])
        hat = outline(hat)
        for y in range(TH):
            for x in range(TW):
                if hat[y][x] is not None:
                    c[y][x] = hat[y][x]
    for p in PUFFS.get(k, []):
        puff(c, *p)
    if k == 4:  # estrelinhas da tontura
        for x, y in ((31, 19), (38, 18)):
            for dx, dy in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)):
                put(c, x + dx, y + dy, "y")
    return c


def sheet(female, anim):
    if anim == "Trip":
        right = [trip_figure(k, female) for k in range(len(TRIP))]
        left = [mirror(c) for c in right]
        return to_image([right, right, right, right, right, left, left, left])
    if anim == "Run":
        views = [("front", 0, 0), ("front", 1, 0), ("side", 0, 0), ("back", 1, 0), ("back", 0, 0), ("back", 1, 1), ("side", 0, 1),
                 ("front", -1, 0)]
        rows = []
        for view, turn, flip in views:
            frames = [run_figure(view, k, female, turn) for k in range(4)]
            rows.append([mirror(c) for c in frames] if flip else frames)
        return to_image(rows)
    # (passo, fôlego) de cada quadro.
    if anim == "Idle":
        poses = [(0, 0), (0, 0), (0, 1), (0, 1)]
    else:
        poses = [(1, 0), (0, 0), (-1, 0), (0, 0)]
    rows = []
    for d in range(8):
        frames = []
        for step, breath in poses:
            if d == 0:
                c = figure("front", step, breath, female, 0)
            elif d == 1:
                c = figure("front", step, breath, female, 1)
            elif d == 2:
                c = figure("side", step, breath, female, 0)
            elif d == 3:
                c = figure("back", step, breath, female, 1)
            elif d == 4:
                c = figure("back", step, breath, female, 0)
            elif d == 5:
                c = mirror(figure("back", step, breath, female, 1))
            elif d == 6:
                c = mirror(figure("side", step, breath, female, 0))
            else:
                c = figure("front", step, breath, female, -1)
            frames.append(outline(c))
        rows.append(frames)
    return to_image(rows)


def main():
    meta = {
        "_doc": "Recruta da Equipe Rocket (plano kanto, fatia K6; tools/gen_grunt_sprites.py). Formato das folhas SpriteCollab (PmdSprite).",
        "Idle": {"w": W, "h": H, "n": 4, "r": 8, "d": [14, 10, 14, 10], "ax": AX, "ay": AY},
        "Walk": {"w": W, "h": H, "n": 4, "r": 8, "d": [7, 7, 7, 7], "ax": AX, "ay": AY},
        "Run": {"w": W, "h": H, "n": 4, "r": 8, "d": [4, 4, 4, 4], "ax": AX, "ay": AY},
        "Trip": {"w": TW, "h": TH, "n": len(TRIP), "r": 8, "d": TRIP_D, "ax": TAX, "ay": TAY},
    }
    for v, female in (("m", False), ("f", True)):
        d = os.path.join(ROOT, "rocket_grunt_" + v)
        os.makedirs(d, exist_ok=True)
        for anim in ("Idle", "Walk", "Run", "Trip"):
            sheet(female, anim).save(os.path.join(d, anim + ".png"))
        with open(os.path.join(d, "meta.json"), "w") as f:
            json.dump(meta, f, ensure_ascii=False, indent="\t")
            f.write("\n")
        print("gerado", d)


if __name__ == "__main__":
    main()
