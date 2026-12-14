#!/usr/bin/env python3
"""Atlas de motivos em pixel art dos golpes da Erika (plano docs/plans/2026-12-14-lideres-padrao-elite.md, fatia E1v).

Gera assets/vfx/gym_erika_motifs.png no formato dos atlas da Liga (tools/make_elite_bruno_motifs.py: células de 64×64
pixels de arte, 8 por linha, índice de cor × 16 no vermelho). As primeiras células são AS MESMAS da Agatha, na mesma
ordem: a bola de lodo, o respingo, a gota, as bolhas e a fumaça servem aqui sem cópia (o Ácido e a poça do Victreebel
usam os desenhos de veneno dela). Depois vêm os desenhos só da Erika: a folha-navalha (2 giros e a pequena), a ponta do
chicote e o tufo de vinhas da Tangela, a flor e o botão, a pétala do Vileplume (2 quadros), brilhos, o sol (2 tamanhos,
2 quadros), a boca do Victreebel e a cruz da cura.

A ordem das células novas é a dos ES_* de shaders/gym_erika.gdshaderinc (--consts imprime). Uso:
  python3 tools/make_gym_erika_motifs.py [--preview arquivo.png] [--consts]
Depois: godot --headless --path . --import
"""
import math
import os
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_elite_agatha_motifs as agatha  # noqa: E402
import make_elite_bruno_motifs as base  # noqa: E402

Cell = base.Cell
C, COLS = base.C, base.COLS
O, S, M, L, W, A, B = base.O, base.S, base.M, base.L, base.W, base.A, base.B


def rot(pts, a, cx=16.0, cy=16.0):
    ca, sa = math.cos(a), math.sin(a)
    return [(cx + (x - cx) * ca - (y - cy) * sa, cy + (x - cx) * sa + (y - cy) * ca) for (x, y) in pts]


def leaf(k, a=0.0):
    """Folha-navalha apontada para +x (girada `a` rad): lâmina em amêndoa de duas pontas, fio claro em cima (acento A),
    nervura no meio (acento B) e a sombra embaixo."""
    c = Cell(k)
    m = c.poly(rot([(9.0, 16.0), (12.0, 13.2), (17.5, 12.6), (23.0, 16.0), (17.5, 19.4), (12.0, 18.8)], a))
    c.shade(m, -0.2, 0.35)
    p0, p1 = rot([(10.0, 16.0), (22.0, 16.0)], a)
    c.line(p0[0], p0[1], p1[0], p1[1], B, m)
    for (x, y) in m:
        if (x, y - 1) not in m:
            c.raw(x, y, A)
    c.outline(m)
    return c


def vine_tip(k):
    """Ponta do chicote de vinha, apontada para +x: a vinha engrossa, dobra para cima e fecha num caracol."""
    c = Cell(k)
    pts = [(3, 16), (11, 16), (17, 15.2), (21.5, 12.6), (23.2, 9.2), (21.6, 6.6), (18.6, 6.8), (17.6, 9.4), (19.4, 10.8)]
    m = set()
    for i in range(len(pts) - 1):
        m |= c.thick(pts[i][0], pts[i][1], pts[i + 1][0], pts[i + 1][1], 1.45 - 0.08 * i)
    c.shade(m, -0.3, 0.2)
    for (x, y) in m:
        if (x, y - 1) not in m and (x, y - 2) not in m:
            c.raw(x, y, L)
    c.outline(m)
    return c


def tuft(k):
    """Tufo de vinhas da Tangela saindo do chão: três laços de vinha enrolada lado a lado (vazados, como nós) e dois
    caracóis que sobem."""
    c = Cell(k)
    m = set()
    holes = set()
    for (x, y, r) in ((10.0, 19.5, 4.6), (22.0, 19.5, 4.6), (16.0, 17.6, 5.4)):
        ring = c.ellipse(x, y, r, r * 0.9)
        hole = c.ellipse(x, y + 0.4, r - 2.6, (r - 2.6) * 0.8)
        m = (m - hole) | (ring - hole)
        holes = (holes - ring) | hole
    for pts in ([(8, 15.5), (6, 12), (7.5, 9), (10, 9.5), (9.6, 11.6)], [(24, 15.5), (26, 12), (24.5, 9), (22, 9.5), (22.4, 11.6)]):
        for i in range(len(pts) - 1):
            m |= c.thick(pts[i][0], pts[i][1], pts[i + 1][0], pts[i + 1][1], 1.2)
    m = {(x, y) for (x, y) in m if y <= c.tx(23.0)}
    c.shade(m, -0.25, 0.2)
    for (x, y) in m:
        if (x, y - 1) not in m and (x, y - 2) not in m:
            c.raw(x, y, L)
    c.outline(m)
    return c


def flower(k, petals=5):
    """Flor de cinco pétalas redondas com o miolo no acento A."""
    c = Cell(k)
    m = set()
    for i in range(petals):
        a = -math.pi / 2 + math.tau * i / petals
        p = c.ellipse(16 + math.cos(a) * 4.4, 16 + math.sin(a) * 4.4, 3.3, 3.3)
        c.shade(p, -0.25, 0.3)
        m |= p
    core = c.ellipse(16, 16, 2.4, 2.4)
    for i in range(petals):  # o vinco entre as pétalas
        a = -math.pi / 2 + math.tau * (i + 0.5) / petals
        c.line(16 + math.cos(a) * 2.5, 16 + math.sin(a) * 2.5, 16 + math.cos(a) * 5.4, 16 + math.sin(a) * 5.4, S, m)
    c.fill(core, A)
    c.fill(c.ellipse(15.4, 15.4, 0.9, 0.9), W)
    c.outline(m | core)
    return c


def bud():
    """Botão fechado: gota em pé com duas sépalas (acento B)."""
    c = Cell()
    m = c.poly([(16, 11), (18.6, 14.5), (18.4, 18), (16, 19.6), (13.6, 18), (13.4, 14.5)])
    c.shade(m, -0.2, 0.3)
    sep = c.poly([(13, 17.4), (16, 19), (19, 17.4), (17.6, 20.6), (14.4, 20.6)])
    c.fill(sep, B)
    c.outline(m | sep)
    return c


def petal(frame, k):
    """Pétala do Vileplume apontada para +x. Quadro 0: de frente, gota larga com as pintas brancas (acento A); quadro 1:
    de lado (ela tomba no ar), fina, com uma pinta."""
    c = Cell(k)
    if frame == 0:
        m = c.poly([(9, 16), (11.5, 12.6), (16.5, 11.4), (21.5, 13.2), (23.6, 16), (21.5, 18.8), (16.5, 20.6), (11.5, 19.4)])
        c.shade(m, -0.25, 0.3)
        for (x, y, r) in ((14.0, 14.4, 1.0), (18.6, 17.4, 1.2), (19.4, 13.8, 0.7), (13.4, 18.0, 0.7)):
            c.fill(c.ellipse(x, y, r, r) & m, A)
    else:
        m = c.poly([(9, 16.4), (13, 14.2), (19, 13.6), (23.6, 15.6), (19, 17.8), (13, 18.2)])
        c.shade(m, -0.15, 0.35)
        c.fill(c.ellipse(17.0, 15.8, 1.0, 0.8) & m, A)
    c.outline(m)
    return c


def spark(r, edge):
    """Brilho de 4 pontas: cruz fina de miolo branco e pontas no acento A; o grande leva contorno."""
    c = Cell()
    m = set()
    for d in range(-r, r + 1):
        v = W if abs(d) <= r // 2 else A
        c.raw(32 + d, 32, v)
        c.raw(32, 32 + d, v)
        m |= {(32 + d, 32), (32, 32 + d)}
    if r >= 3:
        for (dx, dy) in ((1, 1), (-1, 1), (1, -1), (-1, -1)):
            c.raw(32 + dx, 32 + dy, A)
            m.add((32 + dx, 32 + dy))
    if edge:
        c.outline(m)
    return c


def sun(frame, k):
    """Sol: disco claro com oito raios, quatro longos e quatro curtos, que trocam de lugar entre os dois quadros."""
    c = Cell(k)
    disc = c.ellipse(16, 16, 5.2, 5.2)
    rays = set()
    for i in range(8):
        a = math.tau * i / 8 + (math.pi / 8 if frame else 0.0)
        long = (i % 2 == 0)
        r0, r1 = 7.2, (11.4 if long else 9.4)
        rays |= c.thick(16 + math.cos(a) * r0, 16 + math.sin(a) * r0, 16 + math.cos(a) * r1, 16 + math.sin(a) * r1, 0.8 if long else 0.6)
    c.fill(rays, M)
    c.fill(disc, L)
    for (x, y) in disc:
        if (x + 1, y) not in disc or (x, y + 1) not in disc or (x + 1, y + 1) not in disc:
            c.raw(x, y, M)
    c.fill(c.ellipse(14.8, 14.8, 2.6, 2.6), W)
    c.outline(disc)
    c.outline(rays)
    return c


def maw(k):
    """Boca do Victreebel escancarada, de frente: lábios vermelhos em aro, a garganta escura (acento B) com dois arcos
    de fundo, duas presas grandes em cima e duas embaixo (acento A)."""
    c = Cell(k)
    outer = c.ellipse(16, 16, 12.0, 10.4)
    inner = c.ellipse(16, 16.4, 9.4, 7.6)
    lips = outer - inner
    c.shade(lips, -0.3, 0.25)
    for (x, y) in lips:
        if (x, y - 1) not in outer and y < C / 2:
            c.raw(x, y, L)
    c.fill(inner, B)
    for (rx, ry) in ((6.4, 4.8), (3.2, 2.2)):  # o fundo da garganta: arcos mais claros
        ring = c.ellipse(16, 17.2, rx, ry) - c.ellipse(16, 17.2, rx - 0.8, ry - 0.8)
        c.fill({(x, y) for (x, y) in ring if y > c.tx(17.2)}, S)
    fangs = set()
    for (x0, x1, y0, y1) in ((9.6, 13.6, 9.4, 16.6), (18.4, 22.4, 9.4, 16.6)):
        fangs |= c.poly([(x0, y0), (x1, y0), ((x0 + x1) / 2, y1)])
    for (x0, x1, y0, y1) in ((12.0, 14.8, 23.6, 19.2), (17.2, 20.0, 23.6, 19.2)):
        fangs |= c.poly([(x0, y0), (x1, y0), ((x0 + x1) / 2, y1)])
    fangs &= inner
    c.fill(fangs, A)
    for (x, y) in fangs:
        if (x + 1, y) not in fangs:
            c.raw(x, y, W)
    c.outline(outer)
    for (x, y) in inner - fangs:
        for dx, dy in ((1, 0), (-1, 0)):
            if (x + dx, y) in fangs:
                c.raw(x, y, O)
    return c


def cross():
    """Cruz da cura: braços grossos claros, com contorno."""
    c = Cell()
    m = c.rect(14, 11, 17, 20) | c.rect(11, 14, 20, 17)
    c.fill(m, L)
    for (x, y) in m:
        if (x + 1, y) not in m or (x, y + 1) not in m:
            c.raw(x, y, M)
    c.fill(c.rect(15, 15, 16, 16), W)
    c.outline(m)
    return c


SPRITES = list(agatha.SPRITES) + [
    ("LEAF", lambda: leaf(1.0)), ("LEAF_B", lambda: leaf(1.0, math.pi / 4)), ("LEAF_S", lambda: leaf(0.62)),
    ("VTIP", lambda: vine_tip(1.25)), ("TUFT", lambda: tuft(1.1)),
    ("FLOWER", lambda: flower(1.0)), ("BUD", bud),
    ("PETAL_A", lambda: petal(0, 1.0)), ("PETAL_B", lambda: petal(1, 1.0)),
    ("SPARK", lambda: spark(4, True)), ("SPARK_S", lambda: spark(2, False)),
    ("SUN_A", lambda: sun(0, 1.0)), ("SUN_B", lambda: sun(1, 1.0)),
    ("SUN_L_A", lambda: sun(0, 1.7)), ("SUN_L_B", lambda: sun(1, 1.7)),
    ("MAW", lambda: maw(1.45)), ("CROSS", cross),
]


def main():
    rows = (len(SPRITES) + COLS - 1) // COLS
    img = Image.new("RGBA", (C * COLS, C * rows), (0, 0, 0, 0))
    pre = Image.new("RGBA", (C * COLS, C * rows), (58, 104, 58, 255))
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
    out = os.path.join(root, "assets/vfx/gym_erika_motifs.png")
    img.save(out)
    print("salvo", out, img.size, len(SPRITES), "motivos")
    if "--consts" in sys.argv:
        for i, (name, _fn) in enumerate(SPRITES[len(agatha.SPRITES):]):
            print("const int ES_%s = %d;" % (name, i + len(agatha.SPRITES)))
    if "--preview" in sys.argv:
        p = sys.argv[sys.argv.index("--preview") + 1]
        pre.crop((0, C * 5, C * COLS, C * rows)).resize((C * COLS * 3, C * (rows - 5) * 3), Image.NEAREST).save(p)
        print("prévia", p)


if __name__ == "__main__":
    main()
