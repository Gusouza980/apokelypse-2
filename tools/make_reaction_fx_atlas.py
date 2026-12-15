#!/usr/bin/env python3
"""Atlas em pixel art das reações com companheiros e do golpe combinado
(plano docs/plans/2026-12-14-reacoes-implementacao.md; método do atlas de motivos de 2026-12-12-elite-quatro-ataques §17).

Gera:
  assets/vfx/reaction_fx_atlas.png    1024 px de largura; o canal vermelho guarda o ÍNDICE de cor × 16 (0 = vazio).
      Animações grandes (células de 64×64, 8 quadros lado a lado, 2 por faixa) e, abaixo, as pequenas (32×32, 8
      quadros, 4 por faixa). A ordem é a dos enums BIG_* e SM_* de scripts/reaction_fx.gd (--consts imprime).
  assets/vfx/reaction_fx_palette.png  16 × 34: uma paleta de 15 cores por linha (0–15 reações, 16–33 tipos, na ordem
      de Mastery.TYPES). O shader (shaders/reaction_fx.gdshader) troca o índice pela cor da linha da instância.

Os desenhos ficam em tools/reaction_fx_art_main.py (reações), reaction_fx_art_small.py (satélites) e
reaction_fx_art_combo.py (golpe combinado e motivos dos 18 tipos). Tudo desenhado no tamanho final (1 px de arte = 2 px
de mundo), sem ampliar.

Uso:
  python3 tools/make_reaction_fx_atlas.py [--preview pasta] [--consts]
Depois: godot --headless --path . --import
"""
import os
import sys

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

from reaction_fx_kit import Cv  # noqa: E402
from reaction_fx_art_main import BIG, REACTION_PALS  # noqa: E402
from reaction_fx_art_small import SMALL  # noqa: E402
from reaction_fx_art_combo import COMBO_BIG, COMBO_SMALL, TYPE_MOTIFS, TYPE_PALS  # noqa: E402

FRAMES = 8
W = 1024
UNIT = 32


def rgba(h):
    h = h.lstrip("#")
    if len(h) == 6:
        h += "ff"
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4, 6))


def render(fn, n):
    out = []
    for f in range(FRAMES):
        cv = Cv(n)
        fn(cv, f)
        out.append(cv)
    return out


def main():
    # (nome, função, paleta de prévia)
    bigs = [(name, fn, i if i < 16 else 14) for i, (name, fn) in enumerate(BIG)]
    bigs += [(name, fn, 16 + pal) for (name, fn, pal) in COMBO_BIG]
    smalls = [(name, fn, pal) for (name, fn, pal) in SMALL]
    smalls += [(name, fn, 16 + pal) for (name, fn, pal) in COMBO_SMALL]
    smalls += [("type_%02d_%s" % (i, name), fn, 16 + i) for i, (name, fn) in enumerate(TYPE_MOTIFS)]
    big_rows = (len(bigs) + 1) // 2
    small_rows = (len(smalls) + 3) // 4
    height = big_rows * 64 + small_rows * 32
    atlas = Image.new("RGB", (W, height), (0, 0, 0))
    px = atlas.load()
    pals = [[rgba(c) for c in row] for row in REACTION_PALS + TYPE_PALS]
    previews = []
    for k, (name, fn, pal) in enumerate(bigs):
        frames = render(fn, 64)
        ox, oy = (k % 2) * 512, (k // 2) * 64
        for f, cv in enumerate(frames):
            for y in range(64):
                for x in range(64):
                    if cv.g[y][x]:
                        px[ox + f * 64 + x, oy + y] = (cv.g[y][x] * 16, 0, 0)
        previews.append((name, frames, pal, 64))
    for k, (name, fn, pal) in enumerate(smalls):
        frames = render(fn, 32)
        ox, oy = (k % 4) * 256, big_rows * 64 + (k // 4) * 32
        for f, cv in enumerate(frames):
            for y in range(32):
                for x in range(32):
                    if cv.g[y][x]:
                        px[ox + f * 32 + x, oy + y] = (cv.g[y][x] * 16, 0, 0)
        previews.append((name, frames, pal, 32))
    root = os.path.dirname(HERE)
    atlas.save(os.path.join(root, "assets/vfx/reaction_fx_atlas.png"))
    pal_img = Image.new("RGBA", (16, len(pals)), (0, 0, 0, 0))
    pp = pal_img.load()
    for r, row in enumerate(pals):
        assert len(row) == 15, (r, len(row))
        for i, c in enumerate(row):
            pp[i + 1, r] = c
    pal_img.save(os.path.join(root, "assets/vfx/reaction_fx_palette.png"))
    print("atlas %dx%d: %d grandes, %d pequenas, %d paletas" % (W, height, len(bigs), len(smalls), len(pals)))

    if "--consts" in sys.argv:
        print("const BIG_ROWS := %d" % big_rows)
        print("enum { " + ", ".join("BIG_" + n.upper() for (n, _, _) in bigs) + " }")
        print("enum { " + ", ".join("SM_" + n.upper() for (n, _, _) in smalls if not n.startswith("type_")) + ", SM_TYPE }")

    if "--preview" in sys.argv:
        out = sys.argv[sys.argv.index("--preview") + 1]
        os.makedirs(out, exist_ok=True)
        only = sys.argv[sys.argv.index("--only") + 1].split(",") if "--only" in sys.argv else None
        z = 3
        bg = (74, 112, 62, 255)
        sheets = {"big": [p for p in previews if p[3] == 64], "small": [p for p in previews if p[3] == 32]}
        for key, items in sheets.items():
            if only:
                items = [p for p in items if any(o in p[0] for o in only)]
            if not items:
                continue
            n = items[0][3]
            per = 6 if n == 64 else 12
            for s in range(0, len(items), per):
                chunk = items[s:s + per]
                img = Image.new("RGBA", (FRAMES * n, len(chunk) * n), bg)
                for r, (name, frames, pal, _) in enumerate(chunk):
                    for f, cv in enumerate(frames):
                        tile = Image.new("RGBA", (n, n), (0, 0, 0, 0))
                        tp = tile.load()
                        for y in range(n):
                            for x in range(n):
                                if cv.g[y][x]:
                                    tp[x, y] = pals[pal][cv.g[y][x] - 1]
                        img.alpha_composite(tile, (f * n, r * n))
                img = img.resize((img.width * z, img.height * z), Image.NEAREST)
                img.save(os.path.join(out, "%s_%02d.png" % (key, s // per)))
                print(key, s // per, [c[0] for c in chunk])


if __name__ == "__main__":
    main()
