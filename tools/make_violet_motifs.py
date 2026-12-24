#!/usr/bin/env python3
"""Atlas de motivos dos golpes da equipe do Falkner, no Ginásio de Violet (plano docs/plans/2026-12-24-johto.md, J2).

Gera assets/vfx/violet_motifs.png no formato dos atlas da Liga (células de 64×64 px de arte, 8 por linha, índice de cor × 16
no vermelho). As 75 primeiras são as do Ancião Li, na mesma ordem: o Noctowl usa a garra e o olho dele e a equipe toda, a pena.
Depois, só daqui: o pio, a broca, a cabeça do Fearow, a lâmina de vento, a asa e o estrepe de aço, a rajada, o funil e a ave.

A ordem é a dos VI_* de shaders/gym_violet.gdshaderinc (--consts imprime). Uso:
  python3 tools/make_violet_motifs.py [--preview arquivo.png] [--consts]
Depois: godot --headless --path . --import
"""
import math
import os
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_elite_bruno_motifs as base  # noqa: E402
import make_gym_erika_motifs as erika  # noqa: E402
import make_sprout_motifs as sprout  # noqa: E402

Cell = base.Cell
C, COLS = base.C, base.COLS
O, S, M, L, W, A, B = base.O, base.S, base.M, base.L, base.W, base.A, base.B
FIRST = sprout.FIRST + len(sprout.NEW)


def hoot(k):
    """Onda do pio: dois arcos grossos, abertos para trás, com a crista serrilhada, e a nota no meio."""
    c = Cell(k)
    every = set()
    for r, w, tone in ((13.6, 2.6, M), (7.6, 1.9, A)):
        big = c.ellipse(13.0, 16, r, r * 1.02) - c.ellipse(13.0 - w * 1.25, 16, r - 0.4, r * 0.98)
        big &= c.rect(14, 1, 31, 31)
        c.fill(big, tone)
        for (x, y) in big:
            if (x + 1, y) not in big:
                c.raw(x, y, W)
            elif (x - 1, y) not in big:
                c.raw(x, y, S)
        every |= big
    note = c.ellipse(8.2, 18.4, 2.4, 1.9) | c.rect(9, 10, 10, 18) | c.poly([(10, 9.6), (14, 12), (13.6, 15), (10.6, 13)])
    c.fill(note, L)
    c.outline(every | note)
    return c


def drill(k):
    """Bico do Fearow girando como broca: cone comprido com o filete em espiral e as lascas de ar."""
    c = Cell(k)
    cone = c.poly([(6, 10.2), (12, 9.6), (22, 13.4), (31.4, 16), (22, 18.6), (12, 22.4), (6, 21.8)])
    c.shade(cone, -0.2, 0.3, 0.0, -1.0)
    for x0 in (8, 13.2, 18.2, 23):
        c.fill(c.poly([(x0, 8), (x0 + 1.9, 8), (x0 + 4.6, 24), (x0 + 2.6, 24)]) & cone, S)
        c.fill(c.poly([(x0 + 1.9, 8), (x0 + 2.8, 8), (x0 + 5.5, 24), (x0 + 4.6, 24)]) & cone, W)
    ruff = c.poly([(7, 8.4), (1, 6), (3.4, 11.4), (0.4, 14), (3.4, 16), (0.4, 18.4), (3.4, 20.8), (1, 26), (7, 23.6)])
    c.fill(ruff, A)
    c.line(6, 10, 6, 22, S)
    for (dy, x) in ((-10.5, 13), (10.5, 13), (-7, 21), (7, 21)):
        air = c.poly([(x, 16 + dy), (x + 7, 16 + dy * 0.62), (x + 1, 16 + dy * 0.86)])
        c.fill(air, B)
        c.outline(air)
    c.outline(cone | ruff)
    return c


def beak(k):
    """Cabeça do Fearow de perfil, bico comprido entreaberto para +x, com a crista e o olho bravo."""
    c = Cell(k)
    crest = c.poly([(12, 9), (2, 3), (5, 9), (0.6, 10.4), (5, 14), (1.4, 18), (7, 19), (12, 22)])
    head = c.ellipse(11.6, 15, 6.4, 6.6)
    c.shade(crest, -0.2, 0.4)
    c.shade(head, -0.3, 0.25)
    up = c.poly([(14, 9.6), (20, 10.6), (31.4, 15.4), (20, 15.4), (15, 15.2)])
    low = c.poly([(14.6, 17.2), (20, 17.4), (28, 18.8), (19, 20.8), (14, 20.6)])
    c.fill(up | low, A)
    for (x, y) in up:
        if (x, y - 1) not in up:
            c.raw(x, y, W)
    for (x, y) in low:
        if (x, y + 1) not in low:
            c.raw(x, y, B)
    c.fill(c.ellipse(12.6, 12.8, 2.1, 1.9), W)
    c.fill(c.rect(12, 12, 13, 13), O)
    c.line(9.4, 9.4, 14.6, 11.4, O)
    c.outline(crest | head | up | low)
    return c


def blade(k):
    """Lâmina de vento: a meia-lua fina com o fio branco e dois riscos que ela arrasta."""
    c = Cell(k)
    m = c.ellipse(13, 16, 13.4, 14.4) - c.ellipse(7.4, 16, 14.0, 14.0)
    m &= c.rect(11, 0, 31, 31)
    c.fill(m, M)
    for (x, y) in m:
        if (x + 1, y) not in m or (x + 2, y) not in m:
            c.raw(x, y, W)
        elif (x - 1, y) not in m or (x - 2, y) not in m:
            c.raw(x, y, S)
    tails = c.poly([(20, 12.4), (6, 11), (20, 14)]) | c.poly([(20, 18.2), (3, 20), (20, 20)])
    c.fill(tails - m, L)
    c.outline(m | tails)
    return c


def steel(k):
    """Asa do Skarmory: cinco penas de metal em leque, afiadas, com o miolo vermelho e o rebite."""
    c = Cell(k)
    every = set()
    for i, (a, n) in enumerate(((1.30, 17), (0.92, 21), (0.56, 24.6), (0.24, 26.4), (-0.06, 26.8))):
        ux, uy = math.cos(a), math.sin(a)
        x0, y0 = 4.6, 7.0
        px, py = -uy, ux
        m = c.poly([(x0 + px * 2.0, y0 + py * 2.0), (x0 + ux * n * 0.72 + px * 3.0, y0 + uy * n * 0.72 + py * 3.0), (x0 + ux * n, y0 + uy * n),
            (x0 + ux * n * 0.8 - px * 1.6, y0 + uy * n * 0.8 - py * 1.6), (x0 - px * 1.4, y0 - py * 1.4)])
        c.fill(m, M if i % 2 else S)
        c.outline(m - every)
        core = c.poly([(x0 + ux * 7, y0 + uy * 7), (x0 + ux * n * 0.66 + px * 1.6, y0 + uy * n * 0.66 + py * 1.6), (x0 + ux * n * 0.74, y0 + uy * n * 0.74), (x0 + ux * 8 - px * 0.4, y0 + uy * 8 - py * 0.4)])
        c.fill(core & m, A)
        c.line(x0 + ux * 5 - px * 0.9, y0 + uy * 5 - py * 0.9, x0 + ux * (n - 1), y0 + uy * (n - 1), W, m)
        for (x, y) in m:
            if any((x + dx, y + dy) not in m for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))) and (x, y) in every:
                c.raw(x, y, O)
        every |= m
    hub = c.ellipse(5.4, 7.4, 3.6, 3.6)
    c.shade(hub, -0.3, 0.2)
    c.fill(c.ellipse(4.8, 6.8, 1.1, 1.1), W)
    c.outline(every | hub)
    return c


def caltrop(k):
    """Estrepe de aço: três pontas no chão e uma em pé, com brilho e a sombra fina embaixo."""
    c = Cell(k)
    legs = c.poly([(16, 15), (3, 24.6), (6, 26.4), (17.6, 20)]) | c.poly([(16, 15), (29, 24.6), (26, 26.4), (14.4, 20)]) | c.poly([(13.6, 18), (16, 30.4), (18.4, 18)])
    up = c.poly([(12.6, 19), (16, 1.6), (19.4, 19)])
    c.fill(legs, S)
    for (x, y) in legs:
        if (x, y - 1) not in legs:
            c.raw(x, y, L)
    c.fill(up, M)
    for (x, y) in up:
        if (x - 1, y) not in up or (x - 2, y) not in up:
            c.raw(x, y, W)
        elif (x + 1, y) not in up or (x + 2, y) not in up:
            c.raw(x, y, S)
    band = c.poly([(12.4, 15.4), (19.6, 15.4), (20.2, 19.4), (11.8, 19.4)])
    c.fill(band, A)
    c.outline(legs | up | band)
    return c


def gale(k):
    """Rajada: três correntes que se enrolam em voluta na ponta."""
    c = Cell(k)
    every = set()

    def curl(x0, y, x1, r, up, w):
        out = c.thick(x0, y, x1, y, w)
        s = -1 if up else 1
        for i in range(34):
            a = i / 33.0 * 4.7
            q = r * (1.0 - 0.15 * a)
            out |= c.ellipse(x1 + math.sin(a) * q, y + s * (r - math.cos(a) * q), w * (1.0 - 0.08 * a), w * (1.0 - 0.08 * a))
        return out

    for (x0, y, x1, r, up, w) in ((2.4, 12.6, 20, 4.8, True, 1.5), (0.8, 17.2, 23.6, 3.6, False, 1.5), (6, 22.4, 14.6, 3.2, False, 1.2)):
        m = curl(x0, y, x1, r, up, w)
        c.fill(m, L)
        for (x, yy) in m:
            if (x, yy - 1) not in m:
                c.raw(x, yy, W)
            elif (x, yy + 1) not in m:
                c.raw(x, yy, M)
        every |= m
    c.outline(every)
    return c


def funnel(k, turn):
    """Funil do Furacão: seis voltas que alargam para cima, cada uma deslocada, com a palha que ele levanta."""
    c = Cell(k)
    every = set()
    for i in range(6):
        y = 28.0 - i * 4.5
        rx = 2.8 + i * 2.25
        ox = math.sin(i * 1.15 + turn * math.pi) * 2.2
        m = c.ellipse(16 + ox, y, rx, 2.7)
        c.fill(m, S if i % 2 else M)
        hole = c.ellipse(16 + ox, y - 0.9, rx * 0.72, 1.2)
        c.fill(hole, S)
        lip = {(x, yy) for (x, yy) in m if (x, yy + 1) not in m or (x, yy + 2) not in m}
        c.fill(lip, W if i % 2 == turn else L)
        c.outline(m)
        every |= m
    for (x, y) in ((4, 20), (27.4, 23), (6.6, 10.6), (28.6, 14)):
        q = c.poly([(x - 1.6, y), (x + 1.4, y - 1.4), (x + 0.8, y + 1.4)])
        c.fill(q, A)
        c.outline(q)
    return c


def bird(k, tuck):
    """O Pidgeot visto de cima, de bico para +x: asas abertas ou recolhidas, a crista comprida e a cauda em leque."""
    c = Cell(k)
    wings = set()
    for s in (-1, 1):
        if tuck:
            pts = [(23, 16), (18, 16 + s * 4.6), (8, 16 + s * 9.4), (1.4, 16 + s * 8.6), (5, 16 + s * 6), (3, 16 + s * 4.8), (9, 16 + s * 2)]
        else:
            pts = [(22, 16), (21.6, 16 + s * 7), (17, 16 + s * 15.2), (13.6, 16 + s * 14.8), (13.4, 16 + s * 12), (10.2, 16 + s * 12.4), (10.6, 16 + s * 9),
                (7.6, 16 + s * 8.4), (10, 16 + s * 2)]
        w = c.poly(pts)
        c.shade(w, -0.2, 0.25, 0.75, -0.55)
        for (x, y) in w:
            if (x - 1, y) not in w or (x - 2, y) not in w:
                c.raw(x, y, S)
        wings |= w
        for t in (0.35, 0.6, 0.85):
            c.line(20 - 9 * t, 16 + s * (3 + 10 * t), 13 - 5 * t, 16 + s * (2 + 9 * t), S, w)
    tail = c.poly([(9, 13.8), (0.8, 10.4), (2.4, 14), (0.2, 16), (2.4, 18), (0.8, 21.6), (9, 18.2)])
    c.fill(tail, A)
    c.line(8, 16, 1, 16, S, tail)
    trunk = c.ellipse(17, 16, 9.6, 3.5)
    c.shade(trunk, -0.3, 0.2, 0.2, -0.9)
    crest = c.poly([(26, 14.4), (15, 12.6), (11, 14.6), (15, 15.4), (10, 17), (16, 17.6), (26, 17.8)])
    c.fill(crest, A)
    c.line(24, 15, 13, 14.2, B, crest)
    nose = c.poly([(25.4, 14.2), (31.6, 16), (25.4, 17.8)])
    c.fill(nose, W)
    c.outline(wings | tail | trunk | crest | nose)
    return c


NEW = [("HOOT", lambda: hoot(1.35)), ("DRILL", lambda: drill(1.9)), ("BEAK", lambda: beak(1.5)), ("BLADE", lambda: blade(0.92)),
    ("STEEL", lambda: steel(1.75)), ("CALTROP", lambda: caltrop(1.15)), ("GALE", lambda: gale(1.55)), ("FUNNEL_A", lambda: funnel(1.95, 0)),
    ("FUNNEL_B", lambda: funnel(1.95, 1)), ("BIRD", lambda: bird(1.95, False)), ("BIRD_T", lambda: bird(1.95, True))]


def main():
    cells = list(erika.SPRITES)
    cells += [("", None)] * (sprout.FIRST - len(cells)) + sprout.NEW + NEW
    rows = (len(cells) + COLS - 1) // COLS
    img = Image.new("RGBA", (C * COLS, C * rows), (0, 0, 0, 0))
    pre = Image.new("RGBA", (C * COLS, C * rows), (204, 170, 128, 255))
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
    out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../assets/vfx/violet_motifs.png")
    img.save(out)
    print("salvo", out, img.size, len(NEW), "motivos novos")
    if "--consts" in sys.argv:
        for i, (name, _fn) in enumerate(NEW):
            print("const int VI_%s = %d;" % (name, FIRST + i))
    if "--preview" in sys.argv:
        top = FIRST // COLS * C
        pre.crop((0, top, pre.width, pre.height)).resize((pre.width * 3, (pre.height - top) * 3), Image.NEAREST).save(sys.argv[sys.argv.index("--preview") + 1])


if __name__ == "__main__":
    main()
