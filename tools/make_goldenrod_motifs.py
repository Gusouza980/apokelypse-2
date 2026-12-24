#!/usr/bin/env python3
"""Atlas de motivos dos golpes da equipe da Whitney, no Ginásio de Goldenrod (plano docs/plans/2026-12-24-johto.md, J5).

Gera assets/vfx/goldenrod_motifs.png no formato dos atlas da Liga (células de 64×64 px de arte, 8 por linha, índice de cor × 16
no vermelho). As 75 primeiras são as do Ancião Li, na mesma ordem, porque o shader dela inclui as peças comuns de gym_sprout.
Depois, só daqui: notas, lua, punho-estrela, mandíbula, nuvem de briga, pata, a cabeça do Granbull, o anel psíquico, o casco, a
cabeça da cauda do Girafarig, a Miltank de braços abertos, a garrafa, o coração e a estrela.

A ordem é a dos GR_* de shaders/gym_goldenrod.gdshaderinc (--consts imprime). Uso:
  python3 tools/make_goldenrod_motifs.py [--preview arquivo.png] [--consts]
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
    """Fio de luz na beira de cima."""
    for (x, y) in m:
        if (x, y - 1) not in m:
            c.raw(x, y, edge)


def note(k, pair):
    c = Cell(k)
    m = set()
    heads = [(9, 25), (22, 23)] if pair else [(12, 25)]
    for (x, y) in heads:
        m |= c.ellipse(x, y, 4.6, 3.6)
        m |= c.rect(x + 2.6, 7 if pair else 4, x + 4.6, y)
    if pair:
        m |= c.poly([(11.6, 5), (27.6, 2.6), (27.6, 9), (11.6, 11.4)])
    else:
        m |= c.poly([(14.6, 3), (20, 7), (25, 9), (25.4, 16), (22, 12.4), (16.6, 11.6)])
    c.shade(m, -0.3, 0.2)
    lit(c, m)
    for (x, y) in heads:
        c.fill(c.ellipse(x - 1.4, y - 1.2, 1.2, 0.8), W)
    c.outline(m)
    return c


def moon(k):
    """Lua crescente de cara sonolenta, com crateras."""
    c = Cell(k)
    m = c.ellipse(15, 16, 14, 14) - c.ellipse(23.4, 13, 10.4, 11)
    c.shade(m, -0.35, 0.15)
    for (x, y, r) in ((7, 11, 1.8), (6.2, 20, 1.3), (11, 5.6, 1.2), (12, 26, 1.7)):
        q = c.ellipse(x, y, r, r) & m
        c.fill(q, S)
        c.fill(c.ellipse(x + 0.5, y + 0.6, r * 0.6, r * 0.6) & m, M)
    c.line(8.6, 15.6, 11.8, 16.6, O, m)
    c.line(8.4, 15.0, 8.4, 15.4, O, m)
    c.fill(c.ellipse(9.6, 19.4, 1.2, 0.8) & m, A)
    for (x, y) in m:
        if (x - 1, y) not in m or (x, y - 1) not in m:
            c.raw(x, y, W)
    s = c.star(24, 12, 4, 5.4, 1.5, 0)
    c.fill(s, B)
    c.fill(c.star(24, 12, 4, 2.6, 0.9, 0), W)
    c.outline(m | s)
    return c


def fist(k):
    """Punho fechado de luva, visto de frente, com a estrela riscada nas costas."""
    c = Cell(k)
    palm = c.poly([(5, 9), (9, 5), (23, 5), (27, 9), (28, 19), (24, 26), (9, 27), (4, 20)])
    cuff = c.poly([(8, 25), (25, 24.4), (27, 30.6), (6, 31)])
    c.shade(palm, -0.3, 0.3)
    c.fill(cuff, A)
    lit(c, cuff)
    for x in (10.4, 16, 21.6):
        c.line(x, 5.6, x, 12.6, O, palm)
    for x in (6, 11, 16.6, 22.2):
        c.line(x + 1, 7, x + 3, 7, W, palm)
    c.line(5, 13, 27.6, 13, S, palm)
    thumb = c.poly([(6, 17), (17, 15.6), (19.4, 19), (17, 22.6), (7, 23)])
    c.fill(thumb, M)
    c.fold(thumb)
    st = c.star(22, 19.6, 5, 5, 2.2, -math.pi / 2) & palm
    c.fill(st, B)
    c.outline(palm | cuff | thumb)
    return c


def jaw(k):
    """Meia mandíbula do Granbull de perfil, aberta para +y: gengiva, presas grandes e pequenas. O shader espelha a outra."""
    c = Cell(k)
    lip = c.poly([(1, 13), (4, 6), (12, 2.6), (22, 3), (29, 7), (31, 14), (26, 17), (16, 18), (6, 17)])
    c.shade(lip, -0.3, 0.3)
    lit(c, lip, L)
    gum = c.poly([(3, 13), (29, 13), (27, 17.4), (16, 18.4), (5, 17.4)])
    c.fill(gum, A)
    every = lip | gum
    for (x, w, n) in ((6, 4.6, 13.4), (11.6, 2.8, 7), (16, 3.0, 8.4), (20.4, 2.8, 7), (26, 4.6, 13.4)):
        t = c.poly([(x - w / 2, 15.6), (x + w / 2, 15.6), (x + 0.2, 15.6 + n)])
        c.fill(t, W)
        for (px, py) in t:
            if (px + 1, py) not in t or (px + 2, py) not in t:
                c.raw(px, py, B)
        c.outline(t)
        every |= t
    c.outline(every)
    return c


def cloud(k, turn):
    """Nuvem de briga de desenho animado: poeira em gomos, uma pata, uma orelha e um olho em X saindo dela."""
    c = Cell(k)
    puffs = [(9, 12, 6), (17, 8, 6.6), (24, 13, 6), (25, 21, 5.6), (16, 23, 6.8), (7.6, 20.6, 5.8), (16, 16, 8)]
    if turn:
        puffs = [(9.6, 9.6, 6.2), (20, 8, 6.2), (25.4, 16, 6), (21, 23.4, 6.2), (11, 23.6, 6.2), (6.4, 16.4, 5.8), (16, 16, 8)]
    m = set()
    for (x, y, r) in puffs:
        m |= c.ellipse(x, y, r, r * 0.95)
    c.fill(m, L)
    for (x, y, r) in puffs:
        q = c.ellipse(x, y, r, r * 0.95)
        in_ = c.ellipse(x - 0.8, y - 1, r * 0.84, r * 0.8)
        for p in q - in_:
            if p[1] > c.tx(y):
                c.raw(p[0], p[1], M)
    lit(c, m)
    for (x, y) in m:
        if (x, y + 1) not in m or (x, y + 2) not in m:
            c.raw(x, y, S)
    c.outline(m)
    s = -1 if turn else 1
    paw = c.ellipse(16 + s * 11, 8, 3.8, 3.4) | c.thick(16 + s * 7, 11, 16 + s * 11, 8, 2.4)
    c.fill(paw, A)
    for d in (-1.8, 0, 1.8):
        c.line(16 + s * 11 + d, 5, 16 + s * 11 + d, 7, O, paw)
    c.outline(paw)
    for (x, y) in ((16 - s * 5, 14), (16 + s * 2, 13)):
        c.line(x - 1.6, y - 1.6, x + 1.6, y + 1.6, O)
        c.line(x - 1.6, y + 1.6, x + 1.6, y - 1.6, O)
    c.line(13, 20, 20, 19, O)
    for (x, y) in ((16 - s * 12, 9), (16 + s * 11, 25)):
        st = c.star(x, y, 5, 3.6, 1.5, -math.pi / 2)
        c.fill(st, B)
        c.outline(st)
    return c


def paw(k):
    c = Cell(k)
    m = c.poly([(9, 22), (10, 16.6), (16, 13.4), (22, 16.6), (23, 22), (19, 25), (13, 25)])
    for (x, y) in ((6.4, 14), (12, 8.6), (20, 8.6), (25.6, 14)):
        m |= c.ellipse(x, y, 2.9, 3.6)
    c.shade(m, -0.3, 0.3)
    lit(c, m)
    c.outline(m)
    return c


def bulldog(k):
    """Cabeça do Granbull baixada, de testa para +x: orelhas para trás, colar de pintas, presas para fora."""
    c = Cell(k)
    ruff = c.poly([(9, 3), (4, 5), (5, 10), (1, 13), (4, 16), (1, 19), (5, 22), (4, 27), (9, 29), (13, 24), (13, 8)])
    c.fill(ruff, A)
    lit(c, ruff)
    ears = c.poly([(10, 7), (3, 0.6), (15, 3.6)]) | c.poly([(10, 25), (3, 31.4), (15, 28.4)])
    c.fill(ears, S)
    head = c.ellipse(18, 16, 9.8, 10.6)
    c.shade(head, -0.3, 0.3)
    snout = c.poly([(22, 9.4), (28.6, 10.6), (30.6, 16), (28.6, 21.4), (22, 22.6)])
    c.fill(snout, L)
    c.fill(c.rect(28, 14, 30, 18) & snout, O)
    for y in (9, 20.4):
        t = c.poly([(24.6, y), (31.6, y + 1.2), (24.6, y + 2.8)])
        c.fill(t, W)
        c.outline(t)
    for (y, d) in ((11.4, 1), (20.6, -1)):
        c.fill(c.ellipse(19.6, y, 2.1, 1.7), W)
        c.fill(c.rect(20, y - 0.4, 21, y + 0.4), O)
        c.line(16.6, y - d * 0.4, 21.6, y - d * 2.6 + d * 1.4, O)
    c.outline(ruff | ears | head | snout)
    return c


def ring(k):
    """Anel psíquico visto de lado (o feixe passa por dentro): elipse em pé com dois tons e três faíscas."""
    c = Cell(k)
    big = c.ellipse(16, 16, 6.4, 14.4)
    hole = c.ellipse(16.4, 16, 3.2, 10.8)
    m = big - hole
    for (x, y) in m:
        h = (math.atan2(y - 32, x - 32) / math.tau * 6.0) % 1.0
        c.raw(x, y, M if h < 0.5 else A)
    for (x, y) in m:
        if (x - 1, y) not in m and x < 32:
            c.raw(x, y, W)
        elif (x + 1, y) not in m and x > 32:
            c.raw(x, y, S)
    c.outline(m)
    for (x, y, r) in ((25, 6, 3.2), (6.6, 25, 2.6)):
        s = c.star(x, y, 4, r, r * 0.3, 0)
        c.fill(s, B)
        c.outline(s)
    return c


def hoof(k):
    """Marca de casco fendido funda no piso, com a beira levantada."""
    c = Cell(k)
    m = c.poly([(15, 4), (15, 26), (10, 28), (5, 24), (4.4, 15), (8, 7)]) | c.poly([(17, 4), (17, 26), (22, 28), (27, 24), (27.6, 15), (24, 7)])
    c.fill(m, S)
    for (x, y) in m:
        if (x, y - 1) not in m or (x, y - 2) not in m:
            c.raw(x, y, O)
        elif (x, y + 1) not in m or (x + 1, y) not in m:
            c.raw(x, y, L)
        elif (x, y + 2) not in m:
            c.raw(x, y, M)
    c.outline(m)
    return c


def tail(k, shut):
    """A cabeça da ponta da cauda do Girafarig, de boca para +x: bola escura, olho bravo e os dentões quadrados."""
    c = Cell(k)
    neck = c.thick(1.4, 17, 9, 16, 2.2)
    c.fill(neck, A)
    c.line(3.4, 14.4, 3.4, 19.6, S, neck)
    c.line(6.4, 14, 6.4, 19, S, neck)
    head = c.ellipse(17, 15.4, 9.6, 9.8)
    c.shade(head, -0.35, 0.35)
    ears = c.poly([(11, 8), (10, 1.6), (15.4, 6)])
    c.fill(ears, M)
    gape = 0 if shut else 1
    mouth = c.poly([(17, 14.6), (28, 10.6 - gape), (30.4, 16), (28, 21.6 + gape), (17, 18.4)])
    c.fill(mouth, O)
    up = c.poly([(17.6, 13.6), (28.6, 9.4 - gape), (30, 14.6 - gape), (18.6, 16.4 - gape * 0.4)])
    low = c.poly([(18.6, 17 + gape * 0.4), (30, 17.6 + gape), (28.6, 23 + gape), (17.6, 19.6)])
    c.fill(up | low, W)
    for x in (21.4, 25):
        c.line(x, 8, x, 16, S, up)
        c.line(x, 17, x, 24, S, low)
    c.fill(c.ellipse(15.6, 11, 2.5, 2.3), B)
    c.fill(c.rect(15.6, 10.6, 17, 12), O)
    c.line(12, 7.6, 18, 9.8, O)
    c.outline(neck | head | ears | up | low)
    return c


def cow(k):
    """A Miltank de braços e pernas abertos, caindo de barriga: chifres, cara, barriga creme e a cauda de bola."""
    c = Cell(k)
    limbs = set()
    for s in (-1, 1):
        limbs |= c.thick(16 + s * 5, 15, 16 + s * 13, 10.6, 2.5) | c.thick(16 + s * 5, 24, 16 + s * 11, 28.6, 2.7)
    c.fill(limbs, M)
    hoofs = set()
    for s in (-1, 1):
        hoofs |= c.ellipse(16 + s * 13.4, 10, 2.4, 2.6) | c.ellipse(16 + s * 11.6, 29, 2.8, 2.2)
    c.fill(hoofs, S)
    trunk = c.ellipse(16, 20, 8.8, 8.8)
    c.shade(trunk, -0.3, 0.3)
    belly = c.ellipse(16, 22, 6, 5.8)
    c.fill(belly, A)
    lit(c, belly)
    for x in (13.4, 18.6):
        for y in (21, 24):
            c.fill(c.ellipse(x, y, 0.9, 0.9), M)
    ears = c.poly([(9, 8), (2.6, 6), (9.6, 12)]) | c.poly([(23, 8), (29.4, 6), (22.4, 12)])
    c.fill(ears, S)
    horns = c.poly([(10, 5), (7.6, 0.4), (13.4, 3.4)]) | c.poly([(22, 5), (24.4, 0.4), (18.6, 3.4)])
    c.fill(horns, W)
    head = c.ellipse(16, 9, 7.6, 6.8)
    c.shade(head, -0.3, 0.2)
    cap = c.ellipse(16, 5, 5.6, 2.6)
    c.fill(cap, B)
    snout = c.ellipse(16, 12, 4.6, 3)
    c.fill(snout, A)
    c.fill(c.rect(14, 11.4, 14, 12), O)
    c.fill(c.rect(18, 11.4, 18, 12), O)
    for x in (12, 19.4):
        c.fill(c.rect(x, 7, x + 0.6, 9), O)
    c.outline(limbs | hoofs | trunk | ears | horns | head | cap | snout | belly)
    return c


def bottle(k, broken):
    c = Cell(k)
    glass = c.poly([(12.4, 6), (19.6, 6), (19.6, 11), (24, 16), (24, 29), (22.4, 31), (9.6, 31), (8, 29), (8, 16), (12.4, 11)])
    c.fill(glass, W)
    for (x, y) in glass:
        if (x + 1, y) not in glass or (x + 3, y) not in glass:
            c.raw(x, y, L)
        if (x, y + 1) not in glass or (x, y + 2) not in glass:
            c.raw(x, y, M)
    band = c.rect(8, 18, 23, 25) & glass
    c.fill(band, A)
    h = c.ellipse(13.6, 20.6, 2.1, 1.9) | c.ellipse(18, 20.6, 2.1, 1.9) | c.poly([(11.6, 21.2), (20, 21.2), (15.8, 25.4)])
    c.fill(h & band, W)
    lid = c.rect(11, 2, 20, 5)
    c.fill(lid, B)
    lit(c, lid)
    c.outline(glass | lid)
    if broken:
        for (x, y) in list(glass | lid):
            d = abs(x - 32 - 5.0 * (abs((y / 9.0) % 2.0 - 1.0) * 2.0 - 1.0))
            if d < 2.6:
                c.raw(x, y, 0 if d < 1.4 else O)
    return c


def heart(k):
    c = Cell(k)
    m = c.ellipse(10, 11, 7.4, 7.2) | c.ellipse(22, 11, 7.4, 7.2) | c.poly([(3.2, 13.4), (28.8, 13.4), (16, 29.6)])
    c.shade(m, -0.3, 0.25)
    c.fill(c.ellipse(8.6, 8.6, 2.6, 1.9), W)
    c.fill(c.ellipse(6, 12.6, 1.1, 1.3), W)
    for (x, y) in m:
        if (x, y + 1) not in m or (x, y + 2) not in m:
            c.raw(x, y, S)
    c.outline(m)
    return c


def star5(k):
    c = Cell(k)
    m = c.star(16, 17, 5, 14.6, 6.4, -math.pi / 2)
    c.shade(m, -0.3, 0.2)
    lit(c, m)
    for i in range(5):
        a = -math.pi / 2 + i * math.tau / 5
        c.line(16, 17, 16 + math.cos(a) * 13, 17 + math.sin(a) * 13, L if i in (0, 4) else S, m)
    c.outline(m)
    return c


def drop(k):
    c = Cell(k)
    m = c.poly([(16, 3), (22.6, 15.6), (9.4, 15.6)]) | c.ellipse(16, 19.4, 7.6, 8)
    c.fill(m, W)
    for (x, y) in m:
        if (x + 1, y) not in m or (x, y + 1) not in m or (x + 2, y) not in m:
            c.raw(x, y, L)
    c.outline(m)
    return c


NEW = [("NOTE", lambda: note(1.25, False)), ("NOTES", lambda: note(1.35, True)), ("MOON", lambda: moon(1.7)), ("FIST", lambda: fist(1.8)),
    ("JAW", lambda: jaw(1.9)), ("CLOUD", lambda: cloud(1.75, False)), ("CLOUD_B", lambda: cloud(1.75, True)), ("PAW", lambda: paw(0.9)),
    ("HEAD", lambda: bulldog(1.85)), ("RING", lambda: ring(1.55)), ("HOOF", lambda: hoof(1.05)), ("TAIL", lambda: tail(1.35, False)),
    ("TAIL_B", lambda: tail(1.35, True)), ("COW", lambda: cow(1.95)), ("BOTTLE", lambda: bottle(1.5, False)), ("SHARD", lambda: bottle(1.5, True)),
    ("HEART", lambda: heart(1.05)), ("STAR", lambda: star5(1.05)), ("DROP", lambda: drop(0.8))]


def main():
    cells = list(erika.SPRITES)
    cells += [("", None)] * (sprout.FIRST - len(cells)) + sprout.NEW + NEW
    rows = (len(cells) + COLS - 1) // COLS
    img = Image.new("RGBA", (C * COLS, C * rows), (0, 0, 0, 0))
    pre = Image.new("RGBA", (C * COLS, C * rows), (120, 70, 110, 255))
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
    out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../assets/vfx/goldenrod_motifs.png")
    img.save(out)
    print("salvo", out, img.size, len(NEW), "motivos novos")
    if "--consts" in sys.argv:
        for i, (name, _fn) in enumerate(NEW):
            print("const int GR_%s = %d;" % (name, FIRST + i))
    if "--preview" in sys.argv:
        top = FIRST // COLS * C
        pre.crop((0, top, pre.width, pre.height)).resize((pre.width * 3, (pre.height - top) * 3), Image.NEAREST).save(sys.argv[sys.argv.index("--preview") + 1])


if __name__ == "__main__":
    main()
