#!/usr/bin/env python3
"""Atlas de motivos dos golpes da equipe do Morty, no Ginásio de Ecruteak (plano docs/plans/2026-12-24-johto.md, J7).

Gera assets/vfx/ecruteak_motifs.png no formato dos atlas da Liga (células de 64×64 px de arte, 8 por linha, índice de cor × 16 no
vermelho). As 75 primeiras são as do Ancião Li, na mesma ordem, porque o shader inclui as peças comuns de gym_sprout. Depois, só
daqui: a máscara que chora, a pérola, o fogo-fátuo, a mão, a marca de mão, a cabeça do Haunter, a gema, a garra, a cara do Sableye,
a bola sombria, meia arcada do sorriso do Gengar, a mão que sai do chão e as três sombras chinesas.

A ordem é a dos EK_* de shaders/gym_ecruteak.gdshaderinc (--consts imprime). Uso:
  python3 tools/make_ecruteak_motifs.py [--preview arquivo.png] [--consts]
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


def face(k):
    """Máscara de teatro que chora: sobrancelhas caídas, olhos em arco, boca aberta e duas lágrimas."""
    c = Cell(k)
    m = c.ellipse(16, 13, 11, 11) | c.poly([(5.4, 14), (26.6, 14), (22, 25), (16, 30.4), (10, 25)])
    c.shade(m, -0.3, 0.3)
    lit(c, m)
    for s in (-1, 1):
        c.fill(c.poly([(16 + s * 2.4, 11), (16 + s * 8.6, 13.4), (16 + s * 8, 16.4), (16 + s * 3, 14.4)]), O)
        c.line(16 + s * 2.6, 6.8, 16 + s * 8, 9.6, O, m)
        t = c.thick(16 + s * 6, 17.6, 16 + s * 6.4, 22, 0.9)
        c.fill(t & m, A)
    mouth = c.ellipse(16, 22.4, 3.4, 4.2)
    c.fill(mouth, O)
    c.fill(c.ellipse(16, 24.6, 2, 1.4), B)
    c.outline(m)
    return c


def pearl(k):
    c = Cell(k)
    m = c.ellipse(16, 16, 11, 11)
    c.shade(m, -0.4, 0.3)
    c.fill(c.ellipse(12, 11.4, 3.6, 2.8), W)
    for (x, y) in m:
        if (x + 1, y + 1) not in m:
            c.raw(x, y, A)
    c.outline(m)
    st = c.star(25, 6, 4, 5, 1.2, 0)
    c.fill(st, W)
    c.outline(st)
    return c


def wisp(k, turn):
    """Fogo-fátuo de pé: chama lilás de miolo claro, com dois olhos e a cauda para cima."""
    c = Cell(k)
    d = -1 if turn else 1
    m = c.ellipse(16, 21, 8.4, 8.4) | c.poly([(8, 19), (10, 11), (16 + d * 5, 1), (18 + d * 2, 9), (23.4, 14), (24, 21)])
    c.shade(m, -0.2, 0.3)
    core = c.ellipse(16, 23, 5, 5) | c.poly([(12, 21), (16 + d * 2, 11), (20, 21)])
    c.fill(core & m, W)
    for x in (13.6, 18.4):
        c.fill(c.rect(x - 0.5, 21, x + 0.5, 23.4), O)
    sp = c.ellipse(16 - d * 8, 6, 1.6, 2.2)
    c.fill(sp, L)
    c.outline(m)
    c.outline(sp)
    return c


def hand(k):
    """Mão solta do Haunter, de palma para +x: três dedos grossos com garra."""
    c = Cell(k)
    palm = c.ellipse(11, 16, 9, 10)
    c.shade(palm, -0.3, 0.3)
    every = set(palm)
    for (y0, y1) in ((9, 5.4), (16, 16), (23, 26.6)):
        f = c.thick(15, y0, 24, y1, 3.0)
        c.shade(f, -0.3, 0.3)
        nail = c.poly([(24, y1 - 2.8), (31.4, y1 + (16 - y1) * 0.12), (24, y1 + 2.8)])
        c.fill(nail, W)
        every |= f | nail
    c.fill(c.ellipse(10, 16, 4, 5), S)
    c.outline(every)
    return c


def handprint(k):
    """Marca de mão no piso."""
    c = Cell(k)
    m = c.ellipse(11, 16, 7, 7.6)
    for (y0, y1) in ((10, 5), (14.6, 13), (19, 21), (22, 27)):
        m |= c.thick(14, y0, 26 - abs(16 - y1) * 0.3, y1, 1.9)
    c.fill(m, S)
    for (x, y) in m:
        if (x, y - 1) not in m:
            c.raw(x, y, L)
    c.outline(m)
    return c


def haunter(k):
    """Cabeça do Haunter de perfil para +x: espinhos atrás, olho em triângulo e a boca aberta com dentes."""
    c = Cell(k)
    spikes = c.poly([(12, 6), (1, 3), (6, 10), (0, 15), (6, 19), (1, 28), (13, 25)])
    c.fill(spikes, S)
    head = c.poly([(8, 8), (16, 3), (25, 5), (31, 11), (28, 15), (18, 16), (27, 21), (25, 27), (15, 29), (8, 24)])
    c.shade(head, -0.3, 0.3)
    lit(c, head, L)
    mouth = c.poly([(17, 14.6), (30, 13), (27.6, 22), (20, 20)])
    c.fill(mouth, A)
    for (x, y, d) in ((20, 14.6, 4), (25, 14, 4), (23, 21, -3.4)):
        c.fill(c.poly([(x - 2, y), (x + 2, y), (x, y + d)]), W)
    eye = c.poly([(16, 7.4), (25, 9.6), (18, 12.4)])
    c.fill(eye, W)
    c.fill(c.rect(20, 9.4, 21, 10.8), O)
    c.line(15, 6, 25.6, 8.6, O)
    c.outline(spikes | head)
    return c


def gem(k):
    """Gema lapidada de ponta para +x."""
    c = Cell(k)
    m = c.poly([(3, 16), (9, 6), (20, 6), (30, 16), (20, 26), (9, 26)])
    c.fill(m, M)
    c.fill(c.poly([(9, 6), (20, 6), (17, 12), (11, 12)]) & m, W)
    c.fill(c.poly([(20, 6), (30, 16), (21, 16), (17, 12)]) & m, L)
    c.fill(c.poly([(30, 16), (20, 26), (17, 20), (21, 16)]) & m, S)
    c.fill(c.poly([(3, 16), (9, 6), (11, 12), (8, 16)]) & m, L)
    c.fill(c.poly([(9, 26), (20, 26), (17, 20), (11, 20)]) & m, S)
    for (a, b, d, e) in ((9, 6, 11, 12), (20, 6, 17, 12), (30, 16, 21, 16), (20, 26, 17, 20), (9, 26, 11, 20), (3, 16, 8, 16)):
        c.line(a, b, d, e, O, m)
    c.outline(m)
    return c


def claw(k):
    """Três rasgos curvos de garra, abrindo para +x."""
    c = Cell(k)
    every = set()
    for (y, b) in ((6, -3.4), (16, 0), (26, 3.4)):
        m = c.poly([(2, y - b), (12, y - 3.0 + b * 0.2), (22, y - 2.6 + b * 0.7), (31, y + b), (22, y + 2.6 + b * 0.8), (12, y + 2.4 + b * 0.2)])
        c.fill(m, L)
        c.fill(c.poly([(5, y - b * 0.7), (13, y - 1.2), (28, y + b * 0.9), (13, y + 1.0)]) & m, W)
        for (px, py) in m:
            if (px, py + 1) not in m or (px, py + 2) not in m:
                c.raw(px, py, M)
        every |= m
    c.outline(every)
    return c


def sableye(k):
    """Cara do Sableye: orelhas, os dois olhos de cristal e o sorriso de serra."""
    c = Cell(k)
    ears = c.poly([(8, 12), (2, 0.6), (14, 6)]) | c.poly([(24, 12), (30, 0.6), (18, 6)])
    c.fill(ears, S)
    m = c.ellipse(16, 16, 13, 12.4)
    c.shade(m, -0.35, 0.25)
    for s in (-1, 1):
        eye = c.poly([(16 + s * 2.4, 13), (16 + s * 6, 8.6), (16 + s * 11, 11), (16 + s * 10.4, 16.4), (16 + s * 5.4, 18)])
        c.fill(eye, A)
        c.fill(c.poly([(16 + s * 4, 13), (16 + s * 6, 9.8), (16 + s * 9, 11.6), (16 + s * 6, 14)]), W)
        c.outline(eye)
    mouth = c.poly([(7.4, 20), (24.6, 20), (20, 26.4), (12, 26.4)])
    c.fill(mouth, O)
    for x in range(5):
        c.fill(c.poly([(8.6 + x * 3.2, 20), (11.6 + x * 3.2, 20), (10.1 + x * 3.2, 23)]), W)
    c.fill(c.star(16, 6.6, 4, 2.8, 1.8, 0), B)
    c.outline(ears | m)
    return c


def ball(k):
    """Bola Sombria: esfera escura com redemoinho e farpas."""
    c = Cell(k)
    sp = set()
    for i in range(7):
        a = i * math.tau / 7 + 0.2
        sp |= c.poly([(16 + math.cos(a - 0.3) * 10, 16 + math.sin(a - 0.3) * 10), (16 + math.cos(a + 0.35) * 15.4, 16 + math.sin(a + 0.35) * 15.4), (16 + math.cos(a + 0.3) * 9, 16 + math.sin(a + 0.3) * 9)])
    c.fill(sp, M)
    m = c.ellipse(16, 16, 10.8, 10.8)
    c.shade(m, -0.6, 0.0)
    for i in range(26):
        a, r = i * 0.42, 1.0 + i * 0.36
        c.fill(c.ellipse(16 + math.cos(a) * r, 16 + math.sin(a) * r, 0.9, 0.9) & m, L if i % 6 else W)
    c.fill(c.ellipse(12, 10.6, 2, 1.4), W)
    c.outline(m | sp)
    return c


def grin(k):
    """Meia boca do Gengar, de dentes retos para +y; o shader espelha a outra."""
    c = Cell(k)
    lip = c.poly([(0, 8), (5, 13), (16, 16.4), (27, 13), (32, 8), (30, 19), (16, 25.4), (2, 19)])
    c.shade(lip, -0.3, 0.3)
    gum = c.poly([(3, 13.6), (16, 18), (29, 13.6), (28, 18), (16, 22.6), (4, 18)])
    c.fill(gum, A)
    teeth = c.poly([(3.6, 16), (16, 20.4), (28.4, 16), (27, 25), (16, 30), (5, 25)])
    c.fill(teeth, W)
    for x in (7.6, 11.8, 16, 20.2, 24.4):
        c.line(x, 15, x, 31, O, teeth)
    for (x, y) in teeth:
        if (x, y + 1) not in teeth or (x, y + 2) not in teeth:
            c.raw(x, y, B)
    c.outline(lip | gum | teeth)
    return c


def reach(k):
    """Mão de sombra que sai do chão, dedos para cima, aberta."""
    c = Cell(k)
    arm = c.poly([(11, 32), (12, 22), (20, 22), (21, 32)])
    palm = c.ellipse(16, 20, 7, 6)
    m = arm | palm
    for (x0, x1, y1) in ((10.6, 4, 9), (13.6, 11.4, 3), (18.4, 20.4, 2.6), (21.4, 27.6, 8)):
        m |= c.thick(x0, 18, x1, y1, 2.0)
    c.shade(m, -0.5, 0.1)
    for (x, y) in m:
        if (x - 1, y) not in m:
            c.raw(x, y, L)
    for (x, y) in ((4, 8), (11.4, 2), (20.4, 1.8), (27.6, 7)):
        n = c.ellipse(x, y, 1.6, 1.8)
        c.fill(n, W)
        m |= n
    eye = c.ellipse(16, 20, 3.4, 2.2)
    c.fill(eye, A)
    c.fill(c.rect(15.4, 18.4, 16.6, 21.6) & eye, O)
    c.outline(m)
    return c


def flat(c, m):
    """Sombra chinesa: chapada, com um fio de luz em cima."""
    c.fill(m, S)
    lit(c, m, M)
    c.outline(m)
    return c


def dog(k):
    c = Cell(k)
    m = c.poly([(0, 14), (8, 8), (10, 1), (15, 7), (22, 9), (31, 12), (30, 16), (20, 17), (29, 19), (27, 23), (18, 24), (12, 31), (0, 32)])
    flat(c, m)
    c.fill(c.ellipse(15.6, 11.8, 1.3, 1.1), W)
    return c


def bird(k):
    c = Cell(k)
    m = c.poly([(31, 15), (24, 12), (20, 13), (13, 3), (0, 1), (5, 8), (3, 10), (10, 16), (3, 22), (5, 24), (0, 31), (13, 29), (20, 19), (25, 18)])
    flat(c, m)
    c.fill(c.ellipse(24.6, 15, 1.1, 1.0), W)
    return c


def rabbit(k):
    c = Cell(k)
    m = c.ellipse(20, 20, 9, 8) | c.poly([(14, 15), (3, 2), (8, 1), (20, 13)]) | c.poly([(18, 13), (13, 0), (18, 0.6), (24, 14)]) | c.poly([(13, 24), (22, 27), (12, 32), (2, 32)])
    flat(c, m)
    c.fill(c.ellipse(22.6, 18, 1.4, 1.3), W)
    c.fill(c.rect(27, 21, 29, 22) & m, M)
    return c


def spark(k):
    c = Cell(k)
    m = c.star(16, 16, 4, 15, 3.6, 0)
    c.fill(m, L)
    c.fill(c.star(16, 16, 4, 8, 2.4, 0), W)
    c.outline(m)
    return c


NEW = [("FACE", lambda: face(1.5)), ("PEARL", lambda: pearl(0.95)), ("WISP", lambda: wisp(1.15, False)), ("WISP_B", lambda: wisp(1.15, True)),
    ("HAND", lambda: hand(1.45)), ("PRINT", lambda: handprint(0.95)), ("HAUNT", lambda: haunter(1.9)), ("GEM", lambda: gem(1.1)),
    ("CLAW", lambda: claw(1.95)), ("SABLE", lambda: sableye(1.6)), ("BALL", lambda: ball(1.45)), ("GRIN", lambda: grin(1.95)),
    ("REACH", lambda: reach(1.6)), ("DOG", lambda: dog(1.35)), ("BIRD", lambda: bird(1.35)), ("RABBIT", lambda: rabbit(1.35)), ("SPARK", lambda: spark(0.8))]


def main():
    cells = list(erika.SPRITES)
    cells += [("", None)] * (sprout.FIRST - len(cells)) + sprout.NEW + NEW
    rows = (len(cells) + COLS - 1) // COLS
    img = Image.new("RGBA", (C * COLS, C * rows), (0, 0, 0, 0))
    pre = Image.new("RGBA", (C * COLS, C * rows), (70, 60, 90, 255))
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
    out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../assets/vfx/ecruteak_motifs.png")
    img.save(out)
    print("salvo", out, img.size, len(NEW), "motivos novos")
    if "--consts" in sys.argv:
        for i, (name, _fn) in enumerate(NEW):
            print("const int EK_%s = %d;" % (name, FIRST + i))
    if "--preview" in sys.argv:
        top = FIRST // COLS * C
        pre.crop((0, top, pre.width, pre.height)).resize((pre.width * 3, (pre.height - top) * 3), Image.NEAREST).save(sys.argv[sys.argv.index("--preview") + 1])


if __name__ == "__main__":
    main()
