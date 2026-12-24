#!/usr/bin/env python3
"""Atlas de motivos dos golpes da equipe do Ancião Li, na Torre Sprout (plano docs/plans/2026-12-24-johto.md, J1).

Gera assets/vfx/sprout_motifs.png no formato dos atlas da Liga (células de 64×64 px de arte, 8 por linha, índice de cor × 16
no vermelho). As 64 primeiras são as da Erika, na mesma ordem: o Bellsprout e o Victreebel usam o chicote, a cerca, a folha, o
ácido e a boca dela. Depois, só daqui: a raiz do Pisão, a semente e o broto, a garra, o olho e a pena do Noctowl.

A ordem é a dos SO_* de shaders/gym_sprout.gdshaderinc (--consts imprime). Uso:
  python3 tools/make_sprout_motifs.py [--preview arquivo.png] [--consts]
Depois: godot --headless --path . --import
"""
import math
import os
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_elite_bruno_motifs as base  # noqa: E402
import make_gym_erika_motifs as erika  # noqa: E402

Cell = base.Cell
C, COLS = base.C, base.COLS
O, S, M, L, W, A, B = base.O, base.S, base.M, base.L, base.W, base.A, base.B
FIRST = 64


def root(k, lean):
    """Raiz grossa que rompe o assoalho: três dedos torcidos, a casca com nós e as lascas de tábua no pé."""
    c = Cell(k)
    arms = [[(16, 28), (15 - lean, 21), (17 + lean, 14), (14 + lean * 2, 8), (16 + lean * 3, 3)],
            [(12, 28), (9, 23), (9.5, 18), (6, 13.5)], [(20, 28), (23, 23.5), (22, 19), (25.4, 15.4)]]
    m = set()
    for j, pts in enumerate(arms):
        n = len(pts) - 1
        for i in range(n):
            m |= c.thick(pts[i][0], pts[i][1], pts[i + 1][0], pts[i + 1][1], (3.0 if j == 0 else 2.0) * (1.0 - 0.72 * i / n))
    c.shade(m, -0.25, 0.30)
    for (x, y) in m:
        if (x - 1, y) not in m:
            c.raw(x, y, L)
        elif (x + 1, y) not in m or (x + 2, y) not in m:
            c.raw(x, y, S)
        elif (y + x // 3) % 7 == 0:
            c.raw(x, y, S)
    c.outline(m)
    chips = c.poly([(3, 29), (8, 24.6), (10.4, 29.6)]) | c.poly([(12.6, 30), (16, 25.6), (19, 30)]) | c.poly([(21.6, 29.6), (25.6, 24.2), (29, 29)])
    c.fill(chips, A)
    for (x, y) in chips:
        if (x - 1, y) not in chips:
            c.raw(x, y, B)
    c.outline(chips)
    return c


def seed(k):
    """Semente do Bellsprout, pontuda para baixo, com a listra e o brilho."""
    c = Cell(k)
    m = c.poly([(16, 6), (21.6, 10), (23, 16), (20, 22), (16, 27.4), (12, 22), (9, 16), (10.4, 10)])
    c.shade(m, -0.25, 0.25)
    c.line(16, 8, 16, 25, S, m)
    c.line(19.4, 11, 18.2, 22, S, m)
    c.fill(c.ellipse(12.6, 12.6, 1.5, 2.6) & m, W)
    cap = c.poly([(11, 9.6), (16, 4.4), (21, 9.6), (16, 11.4)])
    c.fill(cap, A)
    c.outline(m | cap)
    return c


def bud(k):
    """O broto que a semente abre no chão: duas folhas grandes, o talo e a casca partida."""
    c = Cell(k)
    left = c.poly([(16, 17), (11, 9.6), (4, 9), (2.4, 14.4), (8, 18.6)])
    right = c.poly([(16, 17), (20, 8), (27, 6.4), (29.8, 12), (24.4, 17.4)])
    for m in (left, right):
        c.shade(m, -0.2, 0.2)
    c.line(15, 17, 5, 12.4, S, left)
    c.line(17, 16, 27, 10.4, S, right)
    stalk = c.thick(16, 17, 15.4, 26, 1.2)
    c.fill(stalk, M)
    husk = c.poly([(9, 24), (13, 26.4), (18.6, 26.4), (22.6, 23.6), (20.4, 29.4), (11.4, 29.4)])
    c.fill(husk, A)
    c.outline(left | right | stalk | husk)
    return c


def talon(k):
    """Pata do Noctowl aberta para +x: três garras à frente, o esporão e as penas da canela."""
    c = Cell(k)
    pad = c.ellipse(11.4, 16, 4.4, 4.0)
    toes = set()
    claws = set()
    for (dy, a) in ((-6.4, -0.36), (0.0, 0.0), (6.4, 0.36)):
        x1, y1 = 11 + 9.4 * math.cos(a), 16 + dy * 0.9
        toes |= c.thick(12, 16 + dy * 0.2, x1, y1, 1.9)
        claws |= c.poly([(x1 - 0.6, y1 - 2.0), (x1 + 4, y1 - 1.6), (x1 + 8.6, y1 + dy * 0.12 + 1.4), (x1 + 3.4, y1 + 1.6), (x1 - 0.6, y1 + 2.0)])
    back = c.poly([(8, 14.4), (3, 13.4), (0.8, 17.6), (4.6, 16.8), (8, 18)])
    m = pad | toes
    c.shade(m, -0.3, 0.2)
    for (x, y) in m:
        if x % 5 == 0:
            c.raw(x, y, S)
    c.fill(claws | back, A)
    for (x, y) in claws | back:
        if (x, y - 1) not in claws | back:
            c.raw(x, y, W)
    c.outline(m | claws | back)
    return c


def eye(k, half):
    """Olho vidrado do Noctowl: aro de penas em bico, íris em anéis e a pupila; `half` é a pálpebra caída."""
    c = Cell(k)
    ruff = c.star(16, 16, 12, 14.4, 11.0, 0.13)
    c.fill(ruff, S)
    c.fill(c.ellipse(16, 16, 10.6, 10.6), A)
    c.fill(c.ellipse(16, 16, 8.6, 8.6), M)
    c.fill(c.ellipse(16, 16, 6.8, 6.8), L)
    c.fill(c.ellipse(16, 16, 5.2, 5.2), M)
    c.fill(c.ellipse(16, 16, 3.6, 3.6), O)
    c.fill(c.ellipse(13.4, 12.8, 1.5, 1.5), W)
    if half:
        lid = c.ellipse(16, 16, 10.6, 10.6) & c.rect(4, 4, 28, 14)
        c.fill(lid, S)
        c.line(5.6, 15, 26.4, 15, O, c.ellipse(16, 16, 10.6, 10.6))
    c.outline(ruff)
    return c


def feather(k):
    """Pena de coruja apontada para +x: a haste, as barbas partidas e as faixas."""
    c = Cell(k)
    m = c.poly([(3.6, 16), (7, 12.4), (15, 10.6), (23, 12), (29.6, 16), (23, 19.6), (15, 21.0), (7, 19.4)])
    m -= c.poly([(9.4, 10), (12.4, 14.6), (13.4, 10)]) | c.poly([(16.8, 22), (18.8, 17.6), (21.4, 22)])
    c.shade(m, -0.3, 0.2, 0.0, -1.0)
    for x0 in (10.4, 16.6, 22.4):
        c.fill(c.poly([(x0, 9), (x0 + 2.2, 9), (x0 + 3.6, 16), (x0 + 2.2, 23), (x0, 23), (x0 + 1.4, 16)]) & m, S)
    c.line(0.8, 16, 28.6, 16, A)
    c.outline(m | c.rect(1, 16, 3, 16))
    return c


def quill(k):
    """A mesma pena fincada no assoalho, com a ponta enterrada e a farpa levantada."""
    c = Cell(k)
    src = feather(1.6)
    for y in range(C):
        for x in range(C):
            v = src.g[y][x]
            if v and x < 58:
                c.raw(y + (32 - x) // 7, 60 - x if x < 58 else 0, v)
    chips = c.poly([(8, 30.6), (12.6, 26.6), (15, 30.8)]) | c.poly([(17, 30.8), (20.6, 26), (24.6, 30.4)])
    c.fill(chips, B)
    c.outline(chips)
    return c


NEW = [("ROOT_A", lambda: root(1.0, 0.7)), ("ROOT_B", lambda: root(1.0, -0.9)), ("ROOT_X", lambda: root(1.75, 0.5)),
    ("SEED", lambda: seed(1.1)), ("SPROUT", lambda: bud(1.45)), ("TALON", lambda: talon(1.8)), ("EYE", lambda: eye(1.2, False)),
    ("LID", lambda: eye(1.2, True)), ("EYE_X", lambda: eye(1.95, False)), ("FEATHER", lambda: feather(1.0)), ("QUILL", lambda: quill(1.0))]


def main():
    total = FIRST + len(NEW)
    rows = (total + COLS - 1) // COLS
    img = Image.new("RGBA", (C * COLS, C * rows), (0, 0, 0, 0))
    pre = Image.new("RGBA", (C * COLS, C * rows), (110, 66, 42, 255))
    cells = list(erika.SPRITES)
    assert len(cells) <= FIRST
    cells += [("", None)] * (FIRST - len(cells)) + NEW
    for i, (_name, fn) in enumerate(cells):
        if fn is None:
            continue
        cell = fn()
        ox, oy = (i % COLS) * C, (i // COLS) * C
        for y in range(C):
            for x in range(C):
                v = cell.g[y][x]
                if v:
                    img.putpixel((ox + x, oy + y), (v * 16, 0, 0, 255))
                    pre.putpixel((ox + x, oy + y), base.PREVIEW[v])
    out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../assets/vfx/sprout_motifs.png")
    img.save(out)
    print("salvo", out, img.size, len(NEW), "motivos novos")
    if "--consts" in sys.argv:
        for i, (name, _fn) in enumerate(NEW):
            print("const int SO_%s = %d;" % (name, FIRST + i))
    if "--preview" in sys.argv:
        top = FIRST // COLS * C
        pre.crop((0, top, pre.width, pre.height)).resize((pre.width * 2, (pre.height - top) * 2), Image.NEAREST).save(sys.argv[sys.argv.index("--preview") + 1])


if __name__ == "__main__":
    main()
