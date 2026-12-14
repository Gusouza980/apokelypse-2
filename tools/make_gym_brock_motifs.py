#!/usr/bin/env python3
"""Atlas de motivos em pixel art dos golpes do Brock (plano docs/plans/2026-12-14-lideres-padrao-elite.md, fatia B1v).

Gera assets/vfx/gym_brock_motifs.png no mesmo formato do atlas do Bruno (tools/make_elite_bruno_motifs.py: células de
64×64 pixels de arte, 8 por linha, índice de cor × 16 no vermelho). As primeiras células são AS MESMAS do Bruno, na mesma
ordem (pedras, poeira, estrela de impacto, cratera, gomo e ponta da cauda do Onix, punho): assim as peças de
shaders/elite_bruno.gdshaderinc (br_boulder, br_cage, br_quake...) servem ao Brock sem cópia. Depois vêm os desenhos só
dele: braço de pedra do Geodude, cabeça do Onix, foice do Kabutops, corte em meia-lua, gota, respingo e a proa d'água.

A ordem das células novas é a dos GS_* de shaders/gym_brock.gdshaderinc (--consts imprime). Uso:
  python3 tools/make_gym_brock_motifs.py [--preview arquivo.png] [--consts]
Depois: godot --headless --path . --import
"""
import math
import os
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_elite_bruno_motifs as base  # noqa: E402

Cell = base.Cell
C, COLS = base.C, base.COLS
O, S, M, L, W, A, B = base.O, base.S, base.M, base.L, base.W, base.A, base.B


def arm(k):
    """Braço de pedra do Geodude, estendido para +x: ombro, cotovelo marcado e a mão aberta em concha (segura a pedra)."""
    c = Cell(k)
    upper = c.thick(4, 17, 12, 16, 3.6)
    fore = c.thick(12, 16, 21, 16, 3.2)
    palm = c.ellipse(24.0, 16.0, 5.0, 6.2)
    for (x, y) in ((28.6, 11.6), (29.8, 16.0), (28.6, 20.4)):
        palm |= c.ellipse(x, y, 2.1, 2.0)  # três dedos grossos
    m = upper | fore | palm
    c.shade(m, -0.25, 0.3)
    c.line(12, 12.5, 12, 19.5, O, m)  # cotovelo
    c.line(13, 12.5, 13, 19.5, L, m)
    c.line(27, 13.8, 30, 13.8, O, m)
    c.line(27, 18.2, 30, 18.2, O, m)
    c.fill(c.ellipse(7.0, 14.6, 2.0, 0.8) & m, W)
    c.fill(c.ellipse(23.5, 12.6, 1.6, 0.7) & m, W)
    c.outline(m)
    return c


def onix_head(k):
    """Cabeça do Onix virada para +x: pedregulho com o chifre no alto, a testa pesada, o olho e o queixo."""
    c = Cell(k)
    skull = c.ellipse(14.5, 17.0, 9.6, 9.0)
    snout = c.ellipse(22.0, 19.5, 6.0, 5.6)
    horn = c.poly([(9.5, 10.5), (12.0, 1.5), (16.5, 9.5)])
    m = skull | snout | horn
    c.shade(m, -0.3, 0.3)
    c.line(12.5, 4, 13.5, 9, L, horn)
    brow = c.poly([(15, 12.5), (24, 15.5), (24, 17), (15, 15)])
    c.fill(brow & m, S)
    eye = c.rect(19, 16, 21, 17)
    c.fill(eye & m, O)
    c.put(21, 16, W)
    c.line(20, 23, 27, 21.5, O, m)  # boca
    c.line(9, 20, 13, 24, S, m)  # trinca
    for p in ((9, 12), (10, 11), (11, 11)):
        c.put(p[0], p[1], W)
    c.outline(m)
    return c


def scythe(k):
    """Foice do Kabutops: lâmina em meia-lua com o fio para fora (+x na ponta), presa ao antebraço (acento A)."""
    c = Cell(k)
    blade = (c.ellipse(15.0, 19.0, 14.0, 12.0) - c.ellipse(13.0, 22.5, 13.5, 11.0)) & c.rect(5, 4, 31, 22)
    fore = c.thick(3.0, 20.0, 8.0, 14.5, 2.6)
    c.shade(blade, -0.2, 0.25)
    for (x, y) in blade:
        if (x, y - 1) not in blade:
            c.raw(x, y, W)  # o fio
    c.fill(fore - blade, A)
    for (x, y) in fore - blade:
        if (x + 1, y) not in fore or (x, y + 1) not in fore:
            c.raw(x, y, B)
    c.outline(blade | fore)
    return c


def slash(k):
    """Corte: meia-lua fina e clara, com a barriga para +x (o rastro da lâmina)."""
    c = Cell(k)
    m = c.ellipse(11.0, 16.0, 13.0, 14.5) - c.ellipse(7.5, 16.0, 13.5, 15.5)
    c.fill(m, W)
    for (x, y) in m:
        if (x + 1, y) not in m:
            c.raw(x, y, L)
        elif (x - 1, y) not in m:
            c.raw(x, y, A)
    return c


def drop():
    """Gota d'água que voa para +x (a cauda fica para trás)."""
    c = Cell()
    m = c.ellipse(19.0, 16.0, 3.6, 3.4) | c.poly([(8, 16), (18, 13), (18, 19)])
    c.shade(m, -0.2, 0.3)
    c.put(19, 14, W)
    c.outline(m)
    return c


def splash(frame):
    """Respingo: coroa d'água que sobe (quadro 0) e abre em gotas (quadro 1)."""
    c = Cell()
    if frame == 0:
        m = c.ellipse(16, 22, 6.5, 2.6)
        for (x, h) in ((11, 7), (14, 11), (17, 12), (20, 9), (22.5, 5)):
            m |= c.poly([(x - 1.6, 22), (x, 22 - h), (x + 1.6, 22)])
    else:
        m = c.ellipse(16, 23, 9.5, 2.4) - c.ellipse(16, 23, 6.5, 1.2)
        for (x, y) in ((6, 15), (10, 9), (16, 6), (22, 9), (26, 15), (13, 15), (19, 14)):
            m |= c.ellipse(x, y, 1.7, 2.0)
    c.shade(m, -0.3, 0.2)
    for (x, y) in m:
        if (x, y - 1) not in m:
            c.raw(x, y, W)
    c.outline(m)
    return c


def bow(k):
    """Proa d'água do Jato: cunha que aponta para +x, com a crista de espuma nas duas bordas e o miolo vazado."""
    c = Cell(k)
    outer = c.poly([(3, 4), (16, 8), (29, 16), (16, 24), (3, 28), (9, 22), (17, 16), (9, 10)])
    c.shade(outer, -0.3, 0.2)
    for (x, y) in outer:
        if (x + 1, y) not in outer:
            c.raw(x, y, W)
    for p in ((20, 13), (22, 15), (20, 19), (13, 9), (13, 23)):
        c.put(p[0], p[1], W)
    c.outline(outer)
    return c


SPRITES = list(base.SPRITES) + [
    ("ARM", lambda: arm(0.95)), ("HEAD", lambda: onix_head(1.6)), ("SCYTHE", lambda: scythe(1.7)),
    ("SLASH", lambda: slash(2.0)), ("DROP", drop), ("SPLASH0", lambda: splash(0)), ("SPLASH1", lambda: splash(1)),
    ("BOW", lambda: bow(1.6)), ("SCYTHE_S", lambda: scythe(1.0)),
]


def main():
    rows = (len(SPRITES) + COLS - 1) // COLS
    img = Image.new("RGBA", (C * COLS, C * rows), (0, 0, 0, 0))
    pre = Image.new("RGBA", (C * COLS, C * rows), (90, 84, 78, 255))
    for i, (_name, fn) in enumerate(SPRITES):
        cell = fn()
        ox, oy = (i % COLS) * C, (i // COLS) * C
        for y in range(C):
            for x in range(C):
                v = cell.g[y][x]
                if v:
                    img.putpixel((ox + x, oy + y), (v * 16, 0, 0, 255))
                    pre.putpixel((ox + x, oy + y), base.PREVIEW[v])
    root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
    out = os.path.join(root, "assets/vfx/gym_brock_motifs.png")
    img.save(out)
    print("salvo", out, img.size, len(SPRITES), "motivos")
    if "--consts" in sys.argv:
        for i, (name, _fn) in enumerate(SPRITES[len(base.SPRITES):]):
            print("const int GS_%s = %d;" % (name, i + len(base.SPRITES)))
    if "--preview" in sys.argv:
        p = sys.argv[sys.argv.index("--preview") + 1]
        pre.resize((pre.width * 3, pre.height * 3), Image.NEAREST).save(p)
        print("prévia", p)


if __name__ == "__main__":
    main()
