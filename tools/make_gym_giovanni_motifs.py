#!/usr/bin/env python3
"""Atlas de motivos em pixel art dos golpes do Giovanni (plano docs/plans/2026-12-14-lideres-padrao-elite.md, fatia G1v).

Gera assets/vfx/gym_giovanni_motifs.png no formato dos atlas da Liga (tools/make_elite_bruno_motifs.py: células de 64×64
pixels de arte, 8 por linha, índice de cor × 16 no vermelho). As primeiras células são AS MESMAS do Bruno, na mesma ordem
(pedras, poeira, estrela de impacto, lasca, chama pequena, cratera): as peças dele servem aqui sem cópia (o arquivo dele
não é regravado). Depois vêm os desenhos do Giovanni. Reaproveitados de outros geradores, sem mudança: a bola de lodo, o
respingo, as bolhas e a gota da Agatha, a caveira do Koga e a labareda grande do Blaine. Novos: o chifre e a pata do
Rhyhorn, a cabeça de toupeira do Dugtrio e o monte de terra, o ferrão e o espinho da Nidoqueen, o megachifre e a garra do
Nidoking, a veia de raiva, a broca do Rhydon (2 quadros) e a lâmina de pedra.

A ordem das células novas é a dos VS_* de shaders/gym_giovanni.gdshaderinc (--consts imprime). Uso:
  python3 tools/make_gym_giovanni_motifs.py [--preview arquivo.png] [--consts]
Depois: godot --headless --path . --import
"""
import os
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_elite_agatha_motifs as agatha  # noqa: E402
import make_elite_bruno_motifs as base  # noqa: E402
import make_gym_blaine_motifs as blaine  # noqa: E402
import make_gym_koga_motifs as koga  # noqa: E402

Cell = base.Cell
C, COLS = base.C, base.COLS
O, S, M, L, W, A, B = base.O, base.S, base.M, base.L, base.W, base.A, base.B


def rhorn(k):
    """Chifre do Rhyhorn apontado para +x: a placa de pedra do focinho (duas saliências) e o chifre curto e grosso."""
    c = Cell(k)
    plate = c.poly([(2, 8), (9, 6), (13, 9), (13, 23), (9, 26), (2, 24)])
    horn = c.poly([(11, 10.5), (18, 11.5), (30.5, 16), (18, 20.5), (11, 21.5)])
    c.shade(plate, -0.25, 0.25)
    c.shade(horn, -0.2, 0.3, -0.2, -0.95)
    c.line(5, 9, 6, 15, O, plate)
    c.line(6, 15, 4, 22, O, plate)
    c.line(16, 12, 15, 20, S, horn)
    c.line(21, 13.5, 20.5, 18.5, S, horn)
    c.outline(plate | horn)
    c.put(28, 15, W)
    c.put(24, 14, W)
    return c


def rfoot(k):
    """Pata do Rhyhorn descendo: a perna grossa de placas e o pé largo com três unhas claras (acento B)."""
    c = Cell(k)
    leg = c.poly([(10, 1), (22, 1), (23, 9), (22, 17), (10, 17), (9, 9)])
    foot = c.poly([(8, 16), (24, 16), (27, 26), (5, 26)])
    c.shade(leg, -0.25, 0.3)
    c.shade(foot, -0.2, 0.3)
    c.line(9.5, 9, 22.5, 9, O, leg)
    c.line(14, 2, 13.5, 8, S, leg)
    c.line(18, 10, 18.5, 16, S, leg)
    nails = set()
    for x in (8.5, 16, 23.5):
        nails |= c.poly([(x - 2.6, 24), (x + 2.6, 24), (x + 1.6, 28.5), (x - 1.6, 28.5)])
    c.fill(nails, B)
    c.outline(leg | foot | nails)
    return c


def mole(k):
    """Cabeça do Dugtrio saindo do chão: a cúpula marrom, os dois olhos em pé, o nariz rosa grande (acento A) e os
    torrões de terra em volta do pescoço (acento B)."""
    c = Cell(k)
    head = c.ellipse(16, 13, 8.2, 9.2) | c.rect(8, 13, 24, 24)
    head -= c.rect(0, 25, 31, 31)
    c.shade(head, -0.3, 0.25)
    for x in (12.3, 19.7):
        c.fill(c.ellipse(x, 11.0, 1.15, 2.5), O)
        c.put(x - 0.4, 9.5, W)
    nose = c.ellipse(16, 16.6, 4.3, 2.3)
    c.fill(nose, A)
    c.fill(c.ellipse(15, 15.9, 1.8, 0.8), W)
    clods = set()
    for (x, y, rx, ry) in ((6, 24.5, 3.6, 2.6), (11.5, 26, 3.4, 2.6), (17, 25.6, 3.6, 2.8), (22.5, 26, 3.4, 2.6), (26.6, 24.4, 3.2, 2.4)):
        clods |= c.ellipse(x, y, rx, ry)
    c.fill(clods, B)
    for (x, y) in ((6, 25.5), (12, 27), (18, 27), (23, 27), (27, 25)):
        c.fill(c.ellipse(x + 0.6, y + 0.6, 2.0, 1.2) & clods, S)
    c.outline(head | clods)
    return c


def mound(k):
    """Monte de terra revolvida (a toupeira passando embaixo): três torrões empilhados e uma trinca."""
    c = Cell(k)
    m = c.ellipse(16, 21, 11, 5.5) | c.ellipse(12, 17.5, 6, 4.6) | c.ellipse(20, 17, 5.6, 4.4) | c.ellipse(16, 14.5, 4.6, 3.6)
    m -= c.rect(0, 25, 31, 31)
    c.shade(m, -0.25, 0.3)
    c.line(16, 12, 14.5, 17, O, m)
    c.line(14.5, 17, 17, 21, O, m)
    c.line(21, 15, 22.5, 20, S, m)
    c.outline(m)
    for (x, y) in ((4, 26), (27.5, 26.5), (9, 28)):
        c.put(x, y, M)
    return c


def sting(k):
    """Ferrão venenoso voando para +x: a agulha clara com a ponta molhada de veneno (acento A) e a base."""
    c = Cell(k)
    needle = c.poly([(6, 12.6), (14, 13.6), (30.5, 16), (14, 18.4), (6, 19.4)])
    bulb = c.ellipse(6.5, 16, 4.2, 4.6)
    c.shade(bulb, -0.25, 0.25)
    c.fill(needle, M)
    c.fill(needle & c.rect(6, 12, 31, 15), L)
    c.fill(c.poly([(22, 14.6), (30.5, 16), (22, 17.4)]), A)
    c.outline(needle | bulb)
    c.put(11, 14, W)
    c.put(16, 15, W)
    return c


def thorn(k):
    """Espinho da Nidoqueen em pé, curvado, com a gota de veneno na ponta (acento A) e o pé largo."""
    c = Cell(k)
    m = c.poly([(8, 28), (10.5, 19), (14, 10), (19.5, 2), (19, 11), (22, 20), (24, 28)])
    c.shade(m, -0.25, 0.25, -0.8, -0.4)
    c.line(15, 11, 14.5, 20, S, m)
    c.line(14.5, 20, 17, 27, S, m)
    c.outline(m)
    drop = c.ellipse(21.6, 4.6, 1.7, 2.1)
    c.fill(drop, A)
    c.outline(drop)
    c.put(13, 16, W)
    c.put(12.5, 18, W)
    return c


def khorn(k):
    """Megachifre do Nidoking apontado para +x: chifre longo e curvo, com as estrias e o fio de luz (acento B)."""
    c = Cell(k)
    m = c.poly([(2, 10), (9, 9.5), (18, 11), (26, 14), (31, 18.5), (25, 18.5), (17, 19.5), (9, 21.5), (2, 22)])
    c.shade(m, -0.2, 0.3, -0.25, -0.95)
    for x in (6, 10.5, 15, 19.5):
        c.line(x, 21.5, x + 2.2, 10, O, m)
    c.line(4, 12, 24, 15, B, m)
    c.outline(m)
    c.put(29, 17.5, W)
    c.put(27, 16.5, W)
    return c


def claw(k):
    """Garra do Nidoking apontada para +x: a mão fechada e três unhas curvas (acento B)."""
    c = Cell(k)
    palm = c.ellipse(9, 16, 7, 7.6)
    nails = set()
    for (y0, y1) in ((9.5, 6.5), (16, 16), (22.5, 25.5)):
        nails |= c.poly([(13, y0 - 2.4), (22, y0 - 1.6 + (y1 - y0) * 0.5), (30, y1), (21.5, y0 + 1.8 + (y1 - y0) * 0.3), (13, y0 + 2.4)])
    c.shade(palm, -0.3, 0.25)
    c.fill(nails, B)
    c.fill(nails & c.rect(13, 0, 21, 31), L)
    c.line(10, 11, 12, 16, S, palm)
    c.line(12, 16, 10, 21, S, palm)
    c.outline(palm | nails)
    return c


def anger(k):
    """Veia de raiva: quatro cantos curvos em cruz."""
    c = Cell(k)
    m = set()
    for (sx, sy) in ((-1, -1), (1, -1), (-1, 1), (1, 1)):
        m |= c.thick(16 + sx * 3, 16 + sy * 9, 16 + sx * 3.6, 16 + sy * 4.5, 1.5)
        m |= c.thick(16 + sx * 3.6, 16 + sy * 4.5, 16 + sx * 9, 16 + sy * 3, 1.5)
    c.fill(m, M)
    c.outline(m)
    return c


def drill(frame, k):
    """Broca do Rhydon apontada para +x: o cone do chifre com a rosca em espiral (os sulcos andam meio passo no 2º
    quadro) e o colar na base."""
    c = Cell(k)
    cone = c.poly([(6, 7.5), (12, 8), (31, 16), (12, 24), (6, 24.5)])
    collar = c.poly([(2, 6), (7, 5), (7, 27), (2, 26)])
    c.shade(cone, -0.2, 0.3, -0.2, -0.95)
    c.shade(collar, -0.25, 0.25)
    off = 0.0 if frame == 0 else 2.6
    x = 7.0 + off
    while x < 30:
        c.line(x, 25, x + 3.6, 7, O, cone)
        c.line(x + 1.0, 25, x + 4.6, 7, S, cone)
        x += 5.2
    c.outline(cone | collar)
    c.put(29, 15.5, W)
    c.put(27, 15, W)
    for y in (9, 15, 21):
        c.put(4, y, W)
    return c


def blade(k):
    """Lâmina de pedra que brota do chão: lasca alta e fina, facetada, com o fio claro de um lado e o entulho no pé."""
    c = Cell(k)
    m = c.poly([(15.5, 1), (19.5, 9), (21.5, 18), (23, 28), (9, 28), (11.5, 19), (13, 9)])
    c.shade(m, -0.2, 0.2, -0.95, -0.2)
    c.line(15.5, 2, 16.5, 14, O, m)
    c.line(16.5, 14, 15, 27, O, m)
    c.line(14, 6, 12.5, 18, W, m)
    c.line(19, 12, 21, 24, S, m)
    rub = c.ellipse(8.5, 27, 3.2, 2.2) | c.ellipse(23.5, 27.4, 3.0, 2.0)
    c.fill(rub, S)
    c.outline(m | rub)
    return c


SPRITES = list(base.SPRITES) + [
    ("RHORN", lambda: rhorn(0.8)),
    ("RFOOT", lambda: rfoot(0.9)),
    ("MOLE", lambda: mole(0.85)),
    ("MOUND", lambda: mound(1.0)),
    ("MUD", lambda: agatha.sludge(1.15)),
    ("SPLAT0", lambda: agatha.splat(0, 1.5)), ("SPLAT1", lambda: agatha.splat(1, 1.5)),
    ("BUB0", lambda: agatha.bubble(0)), ("BUB1", lambda: agatha.bubble(1)), ("BUB2", lambda: agatha.bubble(2)),
    ("DROP", agatha.drop),
    ("STING", lambda: sting(0.8)),
    ("THORN", lambda: thorn(1.15)),
    ("KHORN", lambda: khorn(1.05)),
    ("CLAW", lambda: claw(1.1)),
    ("ANGER", lambda: anger(0.7)),
    ("DRILL0", lambda: drill(0, 1.15)), ("DRILL1", lambda: drill(1, 1.15)),
    ("BLADE", lambda: blade(1.6)),
    ("FLAME_L0", lambda: blaine.flame_big(0, 1.15)), ("FLAME_L1", lambda: blaine.flame_big(1, 1.15)),
    ("SKULL", lambda: koga.skull(0.72)),
]

PREVIEW = {0: (0, 0, 0, 0), O: (18, 12, 8, 255), S: (110, 84, 60, 255), M: (170, 140, 104, 255), L: (226, 204, 168, 255),
           W: (255, 255, 255, 255), A: (240, 120, 160, 255), B: (120, 230, 200, 255)}


def main():
    rows = (len(SPRITES) + COLS - 1) // COLS
    img = Image.new("RGBA", (C * COLS, C * rows), (0, 0, 0, 0))
    pre = Image.new("RGBA", (C * COLS, C * rows), (52, 46, 46, 255))
    for i, (_name, fn) in enumerate(SPRITES):
        cell = fn()
        ox, oy = (i % COLS) * C, (i // COLS) * C
        for y in range(C):
            for x in range(C):
                v = cell.g[y][x]
                if v:
                    img.putpixel((ox + x, oy + y), (v * 16, 0, 0, 255))
                    pre.putpixel((ox + x, oy + y), PREVIEW[v])
    root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
    out = os.path.join(root, "assets/vfx/gym_giovanni_motifs.png")
    img.save(out)
    print("salvo", out, img.size, len(SPRITES), "motivos")
    if "--consts" in sys.argv:
        for i, (name, _fn) in enumerate(SPRITES[len(base.SPRITES):]):
            print("const int VS_%s = %d;" % (name, i + len(base.SPRITES)))
    if "--preview" in sys.argv:
        p = sys.argv[sys.argv.index("--preview") + 1]
        first = len(base.SPRITES) // COLS
        pre.crop((0, C * first, C * COLS, C * rows)).resize((C * COLS * 3, C * (rows - first) * 3), Image.NEAREST).save(p)
        print("prévia", p)


if __name__ == "__main__":
    main()
