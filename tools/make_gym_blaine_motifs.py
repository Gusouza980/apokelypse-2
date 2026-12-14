#!/usr/bin/env python3
"""Atlas de motivos em pixel art dos golpes do Blaine (plano docs/plans/2026-12-14-lideres-padrao-elite.md, fatia Bl1v).

Gera assets/vfx/gym_blaine_motifs.png no formato dos atlas da Liga (tools/make_elite_bruno_motifs.py: células de 64×64
pixels de arte, 8 por linha, índice de cor × 16 no vermelho). As primeiras células são AS MESMAS do Bruno, na mesma ordem
(chama pequena, pedras, poeira, estrela de impacto, cratera): a poça de fogo dele (`br_pool`) e as outras peças servem
aqui sem cópia (o arquivo dele não é regravado). Depois vêm os desenhos só do Blaine: a brasa cuspida, a mandíbula em
chamas, a labareda grande em pé (2 quadros), a língua de fogo deitada (2 quadros), a ferradura, o casco que pisa, o
chifre do Rapidash, o 大 da Explosão de Fogo, o Rapidash a galope (2 quadros), a pegada do Arcanine, o cone do vulcão e
a coroa do Rei do Vulcão.

A ordem das células novas é a dos BS_* de shaders/gym_blaine.gdshaderinc (--consts imprime). Uso:
  python3 tools/make_gym_blaine_motifs.py [--preview arquivo.png] [--consts]
Depois: godot --headless --path . --import
"""
import os
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_elite_bruno_motifs as base  # noqa: E402

Cell = base.Cell
C, COLS = base.C, base.COLS
O, S, M, L, W, A, B = base.O, base.S, base.M, base.L, base.W, base.A, base.B


def ember(k):
    """Brasa cuspida voando para +x: o carvão aceso na frente e a cauda de chama atrás."""
    c = Cell(k)
    tail = c.poly([(19, 10.5), (12, 12), (9, 10), (9, 14), (3, 16), (9, 18), (9, 22), (12, 20), (19, 21.5)])
    coal = c.ellipse(21.5, 16, 5.6, 5.6)
    c.fill(tail, S)
    c.fill(c.poly([(19, 13), (12, 14.5), (8, 16), (12, 17.5), (19, 19)]), M)
    c.fill(coal, M)
    c.fill(c.ellipse(21.5, 16, 3.8, 3.8), L)
    c.fill(c.ellipse(22.5, 15, 1.6, 1.6), W)
    c.outline(tail | coal)
    return c


def jaw(k):
    """Mandíbula de cima, com os dentes para baixo (+y): a gengiva em arco (acento A), dois caninos grandes, quatro dentes
    pequenos e as línguas de fogo em cima (acento B). A de baixo é a mesma, virada."""
    c = Cell(k)
    gum = c.ellipse(16, 13, 13.6, 6.2) - c.ellipse(16, 16.2, 12.2, 5.4)
    teeth = set()
    for x in (5.4, 26.6):
        teeth |= c.poly([(x - 2.4, 11.5), (x + 2.4, 11.5), (x, 22.5)])
    for x in (10.6, 14.2, 17.8, 21.4):
        teeth |= c.poly([(x - 1.5, 10.5), (x + 1.5, 10.5), (x, 15.6)])
    fire = set()
    for (x, top) in ((6, 3.5), (11, 1.6), (16, 2.8), (21, 1.2), (26, 3.8)):
        fire |= c.poly([(x - 2.6, 9), (x + 2.6, 9), (x + 0.9, top)])
    c.fill(fire, B)
    c.fill(gum, A)
    c.shade(teeth - gum, -0.2, 0.3)
    c.outline(gum | teeth | fire)
    for x in (5.4, 26.6):
        c.line(x - 0.6, 13, x - 0.6, 18, W, teeth)
    return c


def flame_big(frame, k):
    """Labareda grande em pé: a língua principal (que troca de lado no 2º quadro) e uma menor ao lado."""
    c = Cell(k)
    lean = -3 if frame == 0 else 3
    side = 1 if frame == 0 else -1
    m = c.poly([(16 + lean, 1.5), (20.5, 9), (24, 16), (23, 24), (17.5, 29), (10.5, 27.5), (8, 20.5), (10, 13), (13, 8)])
    m |= c.poly([(16 + side * 7, 10), (16 + side * 9.5, 18), (16 + side * 6, 24), (16 + side * 3, 18)])
    mid = c.poly([(16 + lean * 0.6, 9), (20, 16), (20, 23), (16.5, 27), (12.5, 25), (11.5, 19), (13.5, 13)])
    core = c.poly([(16 + lean * 0.3, 16), (18.5, 21), (17.5, 25.5), (15, 26), (13.5, 22.5)])
    c.fill(m, S)
    c.fill(mid & m, M)
    c.fill(core & m, L)
    c.fill(c.ellipse(15.8, 24, 1.3, 1.5), W)
    c.outline(m)
    return c


def flare(frame, k):
    """Língua de fogo deitada, apontada para +x (o jato do Lança-Chamas, o rastro da corrida)."""
    c = Cell(k)
    wob = -2.0 if frame == 0 else 2.0
    m = c.poly([(3, 16), (7, 11), (13, 8.5), (20, 9.5), (26, 13 + wob * 0.5), (30.5, 16 + wob), (25, 18.5 + wob * 0.4),
                (20, 22.5), (13, 23.5), (7, 21)])
    mid = c.poly([(5.5, 16), (9, 12.5), (14, 11), (20, 12.5), (26, 16 + wob * 0.6), (20, 19.5), (14, 21), (9, 19.5)])
    core = c.poly([(7, 16), (11, 13.8), (16, 14), (21, 16 + wob * 0.3), (16, 18), (11, 18.2)])
    c.fill(m, S)
    c.fill(mid & m, M)
    c.fill(core & m, L)
    c.fill(c.ellipse(9.5, 16, 1.8, 1.3), W)
    c.outline(m)
    return c


def shoe(k):
    """Ferradura em brasa: a marca do casco, aberta para trás (o casco ia para +x)."""
    c = Cell(k)
    m = (c.ellipse(16, 16, 9.5, 8.5) - c.ellipse(14.5, 16, 6.2, 5.0)) - c.rect(0, 0, 10, 31)
    c.fill(m, M)
    c.fill(m & c.ellipse(17.5, 16, 8.4, 7.2), L)
    for (x, y) in ((22, 11), (24.5, 16), (22, 21)):
        c.put(x, y, W)
    c.outline(m)
    return c


def hoof(k):
    """Perna do Ponyta de lado, descendo: a canela clara e fina com o joelho, o tufo de fogo atrás do boleto (acentos A
    e B) e o casco escuro, inclinado para a frente, com o brilho e a ferradura clara embaixo."""
    c = Cell(k)
    leg = c.poly([(13.5, 1), (18, 1), (17.5, 8), (18.8, 11.5), (17.5, 15), (17.5, 19), (13, 19), (13.5, 15), (13, 11.5), (14, 8)])
    tuft = c.poly([(13, 20.5), (9.5, 18.5), (10.5, 15.5), (6.5, 14), (10, 11.5), (8.5, 8), (13, 10.5), (13.5, 18)])
    foot = c.poly([(12.5, 19.5), (18.5, 19.5), (23, 27.5), (10, 27.5)])
    c.fill(leg, M)
    c.fill(leg & c.rect(14, 1, 15, 19), L)
    c.fill(tuft, A)
    c.fill(c.poly([(12.5, 18.5), (10.5, 16.5), (11.5, 14), (9.5, 12.5), (12.5, 12.5)]), B)
    c.fill(foot, S)
    c.line(13.5, 21, 12, 26, M, foot)
    c.fill(c.rect(10, 27, 23, 27) & foot, L)
    c.outline(leg | tuft | foot)
    return c


def horn(k):
    """Chifre do Rapidash apontado para +x: cone com os sulcos em espiral."""
    c = Cell(k)
    m = c.poly([(3, 10.5), (3, 21.5), (30.5, 16)])
    c.shade(m, -0.25, 0.25, -0.2, -0.95)
    for x in (7, 11.5, 16, 20.5, 25):
        c.line(x, 21.5, x + 3.0, 10.5, O, m)
    c.outline(m)
    c.put(29, 16, W)
    return c


def dai(k):
    """O 大 da Explosão de Fogo: o traço de cima, a barra e as duas pernas, com o miolo claro."""
    c = Cell(k)
    strokes = [((16, 3.5), (16, 12)), ((5, 12), (27, 12)), ((16, 12), (13.5, 20)), ((13.5, 20), (6, 28.5)),
               ((16, 12), (18.5, 20)), ((18.5, 20), (26, 28.5))]
    m = set()
    core = set()
    for ((x0, y0), (x1, y1)) in strokes:
        m |= c.thick(x0, y0, x1, y1, 2.3)
        core |= c.thick(x0, y0, x1, y1, 0.9)
    c.fill(m, M)
    c.fill(core, L)
    for (x, y) in ((16, 3.5), (5, 12), (27, 12), (6, 28.5), (26, 28.5)):
        c.fill(c.ellipse(x, y, 1.2, 1.2), W)
    c.outline(m)
    return c


def horse(frame, k):
    """Rapidash a galope para +x: pernas esticadas (0) ou recolhidas (1), o chifre, a crina e a cauda de fogo (A e B)."""
    c = Cell(k)
    body = c.ellipse(15, 15, 8.2, 4.3) | c.ellipse(21.5, 14, 4.2, 4.6) | c.thick(22.5, 12.5, 26, 7.5, 2.5)
    body |= c.ellipse(27.6, 6.6, 3.0, 2.3) | c.thick(28, 7.2, 31, 8.8, 1.5)
    legs = set()
    if frame == 0:
        segs = (((22.5, 17), (29, 21.5)), ((20, 18), (26.5, 23.5)), ((9, 17), (2.5, 21.5)), ((11, 18.5), (5, 23.5)))
    else:
        segs = (((22, 18), (23, 24.5)), ((23, 24.5), (20, 26)), ((19, 18.5), (17.5, 25)), ((9.5, 18), (12.5, 25)),
                ((12, 18.5), (16, 23.5)))
    for ((x0, y0), (x1, y1)) in segs:
        legs |= c.thick(x0, y0, x1, y1, 1.15)
    mane = c.poly([(27.5, 4.4), (22, 1.5), (23, 5.5), (17, 3.5), (19.5, 8.5), (13, 7.5), (17, 12), (23, 11)])
    tail = c.poly([(8.5, 12.5), (2, 8), (4, 12.5), (0.6, 14.5), (5, 16), (8.5, 16.5)])
    hornp = c.poly([(28, 4.6), (29.8, 5.2), (31.6, 0.6)])
    c.fill(legs, M)
    c.shade(body, -0.25, 0.3)
    c.fill(mane | tail, A)
    c.fill(c.poly([(24.5, 5.5), (20.5, 5), (21, 8), (16.5, 8.5), (18.5, 10.5), (22.5, 9.5)]) | c.poly([(7.5, 13.5), (3.5, 12), (5, 14.5), (7.5, 15.5)]), B)
    c.fill(hornp, L)
    c.outline(body | legs | mane | tail | hornp)
    c.put(28.4, 6.2, O)
    for ((_x0, _y0), (x1, y1)) in (segs if frame == 0 else (segs[1], segs[2], segs[3], segs[4])):
        c.fill(c.ellipse(x1, y1, 1.2, 1.0), S)
    return c


def paw(k):
    """Pegada do Arcanine (ele ia para +x): a almofada e três dedos."""
    c = Cell(k)
    m = c.ellipse(13, 16, 5.0, 4.6)
    for (x, y) in ((20.5, 10), (23, 16), (20.5, 22)):
        m |= c.ellipse(x, y, 2.4, 2.4)
    c.fill(m, M)
    c.fill(c.ellipse(13, 16, 3.0, 2.6), L)
    c.outline(m)
    return c


def mound(k):
    """Cone do vulcão: o monte de rocha com a boca acesa (A) e duas fendas de brasa (B) na encosta."""
    c = Cell(k)
    m = c.poly([(2.5, 27.5), (10.5, 14.5), (13, 12), (19, 12), (21.5, 14.5), (29.5, 27.5)])
    c.shade(m, -0.2, 0.35)
    c.fill(c.ellipse(16, 12.6, 3.4, 1.5), A)
    c.line(14.5, 14, 12, 21, B, m)
    c.line(12, 21, 13.5, 25, B, m)
    c.line(18.5, 15, 21, 20, B, m)
    c.line(21, 20, 19.5, 24, B, m)
    c.outline(m)
    return c


def crown(k):
    """Coroa do Rei do Vulcão: três pontas, a faixa e as pedras."""
    c = Cell(k)
    m = c.poly([(6.5, 23), (5.5, 11), (11, 17), (16, 7.5), (21, 17), (26.5, 11), (25.5, 23)])
    c.shade(m, -0.25, 0.25)
    c.fill(c.rect(7, 20, 25, 22) & m, S)
    for (x, y) in ((5.5, 11), (16, 7.5), (26.5, 11)):
        c.fill(c.ellipse(x, y, 1.3, 1.3), W)
    for x in (10, 16, 22):
        c.put(x, 21, A)
    c.outline(m | c.ellipse(5.5, 11, 1.3, 1.3) | c.ellipse(16, 7.5, 1.3, 1.3) | c.ellipse(26.5, 11, 1.3, 1.3))
    return c


SPRITES = list(base.SPRITES) + [
    ("EMBER", lambda: ember(0.9)),
    ("JAW", lambda: jaw(1.5)),
    ("FLAME_L0", lambda: flame_big(0, 1.15)), ("FLAME_L1", lambda: flame_big(1, 1.15)),
    ("FLARE0", lambda: flare(0, 0.95)), ("FLARE1", lambda: flare(1, 0.95)),
    ("SHOE", lambda: shoe(0.8)),
    ("HOOF", lambda: hoof(1.3)),
    ("HORN", lambda: horn(1.25)),
    ("DAI", lambda: dai(1.5)),
    ("HORSE0", lambda: horse(0, 1.45)), ("HORSE1", lambda: horse(1, 1.45)),
    ("PAW", lambda: paw(0.75)),
    ("MOUND", lambda: mound(1.3)),
    ("CROWN", lambda: crown(0.75)),
]

PREVIEW = {0: (0, 0, 0, 0), O: (18, 8, 6, 255), S: (255, 108, 16, 255), M: (255, 200, 40, 255), L: (255, 248, 178, 255),
           W: (255, 255, 255, 255), A: (220, 40, 12, 255), B: (255, 226, 80, 255)}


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
    out = os.path.join(root, "assets/vfx/gym_blaine_motifs.png")
    img.save(out)
    print("salvo", out, img.size, len(SPRITES), "motivos")
    if "--consts" in sys.argv:
        for i, (name, _fn) in enumerate(SPRITES[len(base.SPRITES):]):
            print("const int BS_%s = %d;" % (name, i + len(base.SPRITES)))
    if "--preview" in sys.argv:
        p = sys.argv[sys.argv.index("--preview") + 1]
        first = len(base.SPRITES) // COLS
        pre.crop((0, C * first, C * COLS, C * rows)).resize((C * COLS * 3, C * (rows - first) * 3), Image.NEAREST).save(p)
        print("prévia", p)


if __name__ == "__main__":
    main()
