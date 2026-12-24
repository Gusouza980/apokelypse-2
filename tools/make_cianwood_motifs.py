#!/usr/bin/env python3
"""Atlas de motivos dos golpes da equipe do Chuck, no Ginásio de Cianwood (plano docs/plans/2026-12-24-johto.md, J8).

Gera assets/vfx/cianwood_motifs.png no formato dos atlas da Liga (células de 64×64 px de arte, 8 por linha, índice de cor × 16 no
vermelho). As 75 primeiras são as do Ancião Li, na mesma ordem, porque o shader inclui as peças comuns de gym_sprout. Depois, só
daqui: a mão de lâmina, a tábua inteira e partida, o pedregulho, os braços cruzados, o pião, o Hitmontop de ponta-cabeça, o pé, a
agulha, o chifre, o punho-d'água, a bolha, o couro do tambor, o gêiser, a coroa de respingo e o estalo.

A ordem é a dos CN_* de shaders/gym_cianwood.gdshaderinc (--consts imprime). Uso:
  python3 tools/make_cianwood_motifs.py [--preview arquivo.png] [--consts]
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


def lit(c, m, edge=W):
    for (x, y) in m:
        if (x, y - 1) not in m:
            c.raw(x, y, edge)


def chop(k):
    """Mão de lâmina do Primeape, de gume para +x: quatro dedos juntos, polegar dobrado e a algema no pulso."""
    c = Cell(k)
    arm = c.poly([(0, 10), (9, 11), (9, 22), (0, 23)])
    c.shade(arm, -0.3, 0.3)
    for y in (12, 15, 18, 21):  # pelo
        c.fill(c.poly([(0, y), (6, y - 1.4), (3, y + 1.6)]), W)
    cuff = c.poly([(7, 8.4), (12, 9.4), (12, 23.4), (7, 24.4)])
    c.fill(cuff, A)
    c.line(8.6, 9, 8.6, 24, B, cuff)
    palm = c.poly([(12, 10), (20, 7.4), (22, 24), (12, 22.6)])
    c.shade(palm, -0.4, 0.2)
    every = arm | cuff | palm
    for i, (y, x1) in enumerate(((9.4, 28), (13.4, 31), (17.4, 30.4), (21.4, 27.4))):
        f = c.thick(19, y, x1 - 2, y + 0.4, 2.1)
        c.shade(f, -0.3, 0.4)
        c.line(18, y + 2.1, x1 - 2, y + 2.3, O, f | palm)
        every |= f
    thumb = c.thick(14, 23, 20, 25, 2.0)
    c.shade(thumb)
    c.fold(thumb)
    every |= thumb
    c.outline(every)
    return c


def grain(c, m, y0):
    for (y, x0, x1) in ((y0 + 2, 4, 18), (y0 + 5, 14, 29), (y0 + 8, 3, 12), (y0 + 10, 17, 26)):
        c.line(x0, y, x1, y, S, m)


def board(k):
    """Tábua de pé, atravessada no caminho, com o nó e a trinca no meio."""
    c = Cell(k)
    m = c.rect(8, 1, 23, 30)
    c.fill(m, M)
    lit(c, m, W)
    for (x, y0, y1) in ((11, 3, 16), (14.6, 12, 29), (18, 2, 12), (21, 15, 28)):
        c.line(x, y0, x, y1, S, m)
    c.fill(c.ellipse(18, 21, 2.2, 3.2), S)
    c.fill(c.ellipse(18, 21, 1, 1.6), O)
    c.fill(c.rect(8, 1, 9, 30), L)
    for (x0, y0, x1, y1) in ((8, 14, 12, 17), (12, 17, 15, 14), (15, 14, 19, 17.6), (19, 17.6, 23.6, 15)):
        c.line(x0, y0, x1, y1, O, m)
    c.outline(m)
    return c


def broken(k):
    """As duas metades, que saltam com lascas."""
    c = Cell(k)
    a = c.poly([(6, 1), (21, 0), (20, 9), (17, 12), (14, 9), (11, 13), (8, 10)])
    b = c.poly([(9, 31), (24, 30), (25, 21), (21, 19), (18, 23), (14, 19), (10, 22)])
    for m in (a, b):
        c.shade(m, -0.4, 0.1)
        lit(c, m, W)
    for (x0, y0, x1, y1) in ((10, 3, 11, 9), (15, 2, 15, 8), (14, 23, 14, 30), (20, 22, 20, 29)):
        c.line(x0, y0, x1, y1, S, a | b)
    chips = set()
    for (x, y, d) in ((3, 15, 0.3), (28, 14, 2.6), (24, 17, 1.4), (6, 19, 4.4), (1, 6, 3.4), (30, 25, 0.6)):
        chips |= c.poly([(x + math.cos(d) * 3.4, y + math.sin(d) * 3.4), (x + math.cos(d + 2.4) * 2.2, y + math.sin(d + 2.4) * 2.2), (x + math.cos(d - 2.4) * 2.2, y + math.sin(d - 2.4) * 2.2)])
    c.fill(chips, W)
    c.outline(a | b | chips)
    return c


def boulder(k):
    c = Cell(k)
    m = c.poly([(4, 18), (7, 8), (16, 3), (25, 7), (29, 16), (26, 25), (16, 29), (7, 26)])
    c.fill(m, M)
    c.fill(c.poly([(7, 8), (16, 3), (20, 9), (12, 14)]) & m, W)
    c.fill(c.poly([(4, 18), (7, 8), (12, 14), (10, 22)]) & m, L)
    c.fill(c.poly([(20, 9), (16, 3), (25, 7), (29, 16), (22, 17)]) & m, L)
    c.fill(c.poly([(10, 22), (22, 17), (29, 16), (26, 25), (16, 29), (7, 26)]) & m, S)
    for (x0, y0, x1, y1) in ((12, 14, 20, 9), (12, 14, 10, 22), (20, 9, 22, 17), (22, 17, 10, 22), (22, 17, 26, 25), (10, 22, 15, 29)):
        c.line(x0, y0, x1, y1, O, m)
    c.outline(m)
    return c


def crossed(k):
    """Braços cruzados em X, de frente, com os punhos fechados em cima e as algemas."""
    c = Cell(k)
    every = set()
    for s in (1, -1):
        arm = c.poly([(16 - s * 13, 32), (16 - s * 7, 32), (16 + s * 9.6, 10), (16 + s * 4, 7.6)])
        c.shade(arm, -0.35, 0.25)
        for q in range(5):  # pelo na borda
            x, y = 16 - s * (12 - q * 3.4), 29 - q * 4.4
            t = c.poly([(x, y), (x - s * 3.4, y - 1), (x + s * 1.4, y - 3)])
            c.fill(t, L)
            arm |= t
        cuff = c.poly([(16 + s * 1.2, 11), (16 + s * 4, 7), (16 + s * 10, 11), (16 + s * 7.2, 15)])
        c.fill(cuff, A)
        c.line(16 + s * 2.6, 9, 16 + s * 8.6, 13, B, cuff)
        fst = c.ellipse(16 + s * 10, 6, 5.6, 5.4)
        c.shade(fst, -0.3, 0.3)
        for q in range(3):
            c.line(16 + s * (7.4 + q * 2.6), 1.4, 16 + s * (7 + q * 2.6), 5.4, O, fst)
        part = arm | cuff | fst
        c.outline(part)
        if s == -1:  # o de cima ganha contorno por dentro
            for (x, y) in part:
                if any((x + dx, y + dy) not in part and (x + dx, y + dy) in every for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    c.raw(x, y, O)
        every |= part
    return c


def top(k, f):
    """Pião de pé, com faixa que gira."""
    c = Cell(k)
    cone = c.poly([(3, 12), (29, 12), (24, 20), (17.4, 28), (16, 31.4), (14.6, 28), (8, 20)])
    c.shade(cone, -0.3, 0.3)
    lid = c.ellipse(16, 11, 13, 4.6)
    c.fill(lid, L)
    lit(c, lid, W)
    c.fill(c.ellipse(16, 11, 7.6, 2.6), A)
    stem = c.rect(14.6, 3, 17.4, 10)
    c.fill(stem, B)
    for q in range(4):
        x = 4 + (q * 7 + (3.5 if f else 0))
        c.fill(c.poly([(x, 13.4), (x + 3.4, 14.4), (x + 1.4 + (16 - x) * 0.35, 21), (x - 1 + (16 - x) * 0.35, 20)]) & cone, W if q % 2 else A)
    c.fill(c.poly([(14.6, 26), (17.4, 26), (16, 31.4)]), B)
    c.outline(cone | lid | stem)
    return c


def spinner(k, f):
    """Hitmontop de ponta-cabeça: o ferrão no chão, o corpo e as três pernas abertas que giram."""
    c = Cell(k)
    every = set()
    legs = [((16, 9), (2, 6), (0, 1)), ((16, 9), (30, 6), (32, 1)), ((16, 8), (16, 2), (20, 0))]
    if f:
        legs = [((16, 9), (6, 3), (3, 0)), ((16, 9), (27, 9), (32, 7)), ((16, 9), (5, 11), (0, 10))]
    for (a, b, d) in legs:
        leg = c.thick(a[0], a[1], b[0], b[1], 2.3)
        c.shade(leg, -0.3, 0.3)
        foot = c.thick(b[0], b[1], d[0], d[1], 2.6)
        c.fill(foot, A)
        c.outline(leg | foot)
        every |= leg | foot
    body = c.ellipse(16, 14, 6.4, 7)
    c.shade(body, -0.3, 0.3)
    head = c.ellipse(16, 22.4, 7, 5.4)
    c.shade(head, -0.3, 0.3)
    for s in (-1, 1):
        eye = c.poly([(16 + s * 1.6, 21), (16 + s * 5.4, 23), (16 + s * 2, 24.4)])
        c.fill(eye, W)
        c.fill(c.rect(16 + s * 3 - 0.4, 22, 16 + s * 3 + 0.4, 23), O)
        horn = c.poly([(16 + s * 5, 19), (16 + s * 10, 17), (16 + s * 6.4, 22)])
        c.fill(horn, B)
        every |= horn
    spike = c.poly([(12.4, 26), (19.6, 26), (16, 32)])
    c.shade(spike)
    every |= body | head | spike
    c.line(10, 18, 22, 18, O, body | head)
    c.outline(every)
    return c


def foot(k):
    """Pé do Hitmontop em chute, sola para +x."""
    c = Cell(k)
    leg = c.poly([(0, 9), (12, 12), (12, 21), (0, 23)])
    c.shade(leg, -0.3, 0.3)
    shoe = c.poly([(11, 10), (20, 7), (26, 2), (31, 4), (31, 26), (26, 28), (19, 23), (11, 23)])
    c.shade(shoe, -0.4, 0.2)
    sole = c.poly([(27.6, 3), (31.4, 4), (31.4, 26), (27.6, 27.6)])
    c.fill(sole, A)
    for y in (8, 13, 18, 23):
        c.line(28, y, 31, y, O, sole)
    c.line(20, 8, 20, 23, O, shoe)
    c.outline(leg | shoe | sole)
    return c


def needle(k):
    """Agulha de inseto: ponta de metal, haste com anéis e asinhas atrás."""
    c = Cell(k)
    m = c.poly([(6, 13.4), (22, 12.6), (32, 16), (22, 19.4), (6, 18.6)])
    c.shade(m, -0.3, 0.2)
    c.fill(c.poly([(20, 12.6), (32, 16), (20, 19.4)]) & m, W)
    for x in (9, 13, 17):
        c.line(x, 13, x, 19, O, m)
    wings = c.poly([(8, 13), (1, 5), (0, 12), (5, 15)]) | c.poly([(8, 19), (1, 27), (0, 20), (5, 17)])
    c.fill(wings, A)
    c.fill(c.poly([(6, 12), (2, 7), (2, 11)]) | c.poly([(6, 20), (2, 25), (2, 21)]), B)
    c.outline(m | wings)
    return c


def horn(k):
    """Chifre do Heracross para +x: haste grossa, dois ganchos e a ponta em forquilha."""
    c = Cell(k)
    shaft = c.poly([(0, 9), (10, 11), (20, 13), (20, 19), (10, 21), (0, 23)])
    fork = c.poly([(18, 13), (24, 8), (27, 3), (31.6, 2), (30, 8), (25, 13), (24, 16), (25, 19), (30, 24), (31.6, 30), (27, 29), (24, 24), (18, 19)])
    hooks = c.poly([(8, 11), (9, 4), (13, 2), (12, 8), (14, 12)]) | c.poly([(8, 21), (9, 28), (13, 30), (12, 24), (14, 20)])
    m = shaft | fork | hooks
    c.shade(m, -0.25, 0.2)
    for (x, y) in m:
        if (x, y - 1) not in m:
            c.raw(x, y, W)
    c.line(2, 13, 19, 14.6, W, m)
    c.outline(m)
    return c


def bigfist(k):
    """Punho enluvado do Poliwrath feito de água, para +x: nós, polegar e a espuma no pulso."""
    c = Cell(k)
    m = c.poly([(8, 6), (20, 3), (28, 6), (30, 14), (29, 24), (22, 28), (9, 27)])
    c.shade(m, -0.35, 0.25)
    for (x, y, rx, ry) in ((26, 7.6, 4.6, 3.8), (28, 14, 4, 3.6), (27.6, 20.4, 4, 3.4), (24, 26, 4, 3)):
        kn = c.ellipse(x, y, rx, ry)
        c.shade(kn, -0.3, 0.2)
        c.fold(kn)
        m |= kn
    thumb = c.thick(12, 20, 22, 17.4, 3.4)
    c.shade(thumb, -0.3, 0.2)
    c.fold(thumb)
    for i in range(12):  # correnteza
        t = i / 11
        c.fill(c.ellipse(9 + t * 14, 9 + math.sin(t * 7) * 1.6, 0.8, 0.6) & m, W)
    foam = set()
    for (x, y, r) in ((7, 6, 4), (4, 11, 4), (6, 16, 4.4), (3, 21, 4), (7, 26, 4)):
        foam |= c.ellipse(x, y, r, r)
    c.fill(foam, A)
    for (x, y) in foam:
        if (x + 1, y + 1) not in foam:
            c.raw(x, y, B)
    c.outline(m | thumb | foam)
    return c


def bubble(k):
    """Bolha com a espiral do Poliwrath dentro."""
    c = Cell(k)
    m = c.ellipse(16, 16, 12.6, 12.6)
    c.fill(m, S)
    for (x, y) in m:
        if any((x + d * dx, y + d * dy) not in m for d in (1, 2) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
            c.raw(x, y, L)
    for i in range(56):
        a, r = i * 0.24 + 0.6, 0.8 + i * 0.145
        c.fill(c.ellipse(16 + math.cos(a) * r, 16 + math.sin(a) * r, 1.0, 1.0) & m, M if i % 9 else L)
    c.fill(c.ellipse(11, 9.4, 3.2, 2), W)
    c.fill(c.ellipse(21.6, 22.6, 1.4, 1.2), W)
    c.outline(m)
    return c


def drum(k):
    """Barriga-tambor: o couro claro com a espiral preta, o aro de tachas."""
    c = Cell(k)
    rim = c.ellipse(16, 16, 15.4, 15.4)
    c.shade(rim, -0.3, 0.3)
    for i in range(12):
        a = i * math.tau / 12
        c.fill(c.ellipse(16 + math.cos(a) * 13.6, 16 + math.sin(a) * 13.6, 1.1, 1.1), W)
    skin = c.ellipse(16, 16, 11.4, 11.4)
    c.fill(skin, A)
    for (x, y) in skin:
        if (x - 2, y - 2) not in skin:
            c.raw(x, y, B)
    for i in range(70):
        a, r = i * 0.2 + 2.0, 0.6 + i * 0.13
        c.fill(c.ellipse(16 + math.cos(a) * r, 16 + math.sin(a) * r, 1.15, 1.15) & skin, O)
    c.outline(rim)
    for (x, y) in rim:
        if (x, y) not in skin and any((x + dx, y + dy) in skin for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
            c.raw(x, y, O)
    return c


def geyser(k, f):
    """Coluna d'água de pé, com a copa de espuma que cai para os lados."""
    c = Cell(k)
    d = 1 if f else -1
    col = c.poly([(9, 32), (11, 20), (10 + d, 9), (22 + d, 9), (21, 20), (23, 32)])
    c.shade(col, -0.4, 0.2)
    for x in (12.6, 15.4, 18.6):
        c.line(x + d, 9, x, 31, L if x < 16 else W, col)
    crown = set()
    for (x, y, r) in ((16, 5, 5), (9, 7, 4.4), (23, 7, 4.4), (4, 11, 3.4), (28, 11, 3.4)):
        crown |= c.ellipse(x + d * 0.8, y + (d if x < 16 else -d) * 0.8, r, r * 0.9)
    c.fill(crown, A)
    for (x, y) in crown:
        if (x + 1, y + 1) not in crown or (x, y + 2) not in crown:
            c.raw(x, y, B)
    drops = c.ellipse(2, 18 + d, 1.4, 2) | c.ellipse(30, 19 - d, 1.4, 2) | c.ellipse(6, 16, 1, 1.4)
    c.fill(drops, W)
    c.outline(col | crown | drops)
    return c


def crown(k):
    """Coroa de respingo vista de cima-frente: seis línguas d'água abertas."""
    c = Cell(k)
    every = set()
    for (x0, x1, y1) in ((8, 1, 9), (11.6, 8, 2), (16, 16, 0), (20.4, 24, 2), (24, 31, 9)):
        t = c.poly([(x0 - 2.6, 24), (x0 + 2.6, 24), (x1 + 0.6, y1), (x1 - 0.6, y1)])
        c.shade(t, -0.3, 0.2)
        dr = c.ellipse(x1, y1 + 0.6, 1.8, 2)
        c.fill(dr, W)
        every |= t | dr
    ring = c.ellipse(16, 24, 13, 5)
    c.shade(ring, -0.2, 0.4)
    hole = c.ellipse(16, 23.4, 8.4, 2.4)
    c.fill(hole, S)
    lit(c, hole, O)
    c.outline(every | ring)
    return c


def burst(k):
    """Estalo de pancada, com cinco pontas tortas."""
    c = Cell(k)
    pts = []
    for i in range(14):
        a, r = i * math.tau / 14 + 0.12, (15.4 if i % 4 == 0 else 12.4) if i % 2 == 0 else 6.6
        pts.append((16 + math.cos(a) * r, 16 + math.sin(a) * r))
    m = c.poly(pts)
    c.fill(m, M)
    c.fill(c.poly([(16 + (x - 16) * 0.68, 16 + (y - 16) * 0.68) for (x, y) in pts]), L)
    c.fill(c.poly([(16 + (x - 16) * 0.38, 16 + (y - 16) * 0.38) for (x, y) in pts]), W)
    c.outline(m)
    return c


NEW = [("CHOP", lambda: chop(1.7)), ("BOARD", lambda: board(1.35)), ("BROKEN", lambda: broken(1.45)), ("STONE", lambda: boulder(1.15)),
    ("CROSS", lambda: crossed(1.9)), ("TOP", lambda: top(1.2, 0)), ("TOP_B", lambda: top(1.2, 1)), ("SPIN", lambda: spinner(1.9, 0)), ("SPIN_B", lambda: spinner(1.9, 1)),
    ("FOOT", lambda: foot(1.25)), ("PIN", lambda: needle(1.1)), ("HORN", lambda: horn(1.95)), ("FIST", lambda: bigfist(1.95)), ("BUBBLE", lambda: bubble(1.25)),
    ("DRUM", lambda: drum(1.6)), ("JET", lambda: geyser(1.9, 0)), ("JET_B", lambda: geyser(1.9, 1)), ("CROWN", lambda: crown(1.9)), ("POP", lambda: burst(0.95))]


def main():
    cells = list(erika.SPRITES)
    cells += [("", None)] * (sprout.FIRST - len(cells)) + sprout.NEW + NEW
    rows = (len(cells) + COLS - 1) // COLS
    img = Image.new("RGBA", (C * COLS, C * rows), (0, 0, 0, 0))
    pre = Image.new("RGBA", (C * COLS, C * rows), (120, 112, 90, 255))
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
    out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../assets/vfx/cianwood_motifs.png")
    img.save(out)
    print("salvo", out, img.size, len(NEW), "motivos novos")
    if "--consts" in sys.argv:
        for i, (name, _fn) in enumerate(NEW):
            print("const int CN_%s = %d;" % (name, FIRST + i))
    if "--preview" in sys.argv:
        t = FIRST // COLS * C
        pre.crop((0, t, pre.width, pre.height)).resize((pre.width * 3, (pre.height - t) * 3), Image.NEAREST).save(sys.argv[sys.argv.index("--preview") + 1])


if __name__ == "__main__":
    main()
