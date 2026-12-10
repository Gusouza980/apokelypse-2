"""Folhas dos recrutas da Equipe Rocket (plano docs/plans/2026-12-09-kanto.md, fatia K6).

Pixel art original, desenhada aqui em código (sem referência baixada): um recruta (`m`) e uma recruta (`f`) com o
uniforme preto, o boné com a aba, o R vermelho no peito, cinto, luvas e botas cinza-claras. Saída no formato das folhas
SpriteCollab que o port já desenha (PmdSprite): colunas = quadros, 8 linhas = direções (baixo, baixo-direita, direita,
cima-direita, cima, cima-esquerda, esquerda, baixo-esquerda), pés no (ax, ay), contorno preto de 1 px, cores chapadas.
Gera assets/trainers/rocket_grunt_<v>/Idle.png, Walk.png e meta.json (quadros, durações em 1/60 s e âncora).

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
}


def blank():
    return [[None] * W for _ in range(H)]


def put(c, x, y, k):
    if 0 <= x < W and 0 <= y < H:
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
    for y in range(H):
        for x in range(W):
            if c[y][x] is not None:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < W and 0 <= ny < H and c[ny][nx] is not None and c[ny][nx] != "k":
                    out[y][x] = "k"
                    break
    return out


def mirror(c):
    return [list(reversed(row)) for row in c]


def to_image(frames_by_dir):
    n = len(frames_by_dir[0])
    img = Image.new("RGBA", (W * n, H * 8), (0, 0, 0, 0))
    px = img.load()
    for d, frames in enumerate(frames_by_dir):
        for f, c in enumerate(frames):
            for y in range(H):
                for x in range(W):
                    k = c[y][x]
                    if k is not None:
                        px[f * W + x, d * H + y] = PAL[k] + (255,)
    return img


def sheet(female, anim):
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
    }
    for v, female in (("m", False), ("f", True)):
        d = os.path.join(ROOT, "rocket_grunt_" + v)
        os.makedirs(d, exist_ok=True)
        for anim in ("Idle", "Walk"):
            sheet(female, anim).save(os.path.join(d, anim + ".png"))
        with open(os.path.join(d, "meta.json"), "w") as f:
            json.dump(meta, f, ensure_ascii=False, indent="\t")
            f.write("\n")
        print("gerado", d)


if __name__ == "__main__":
    main()
