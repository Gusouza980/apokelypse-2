#!/usr/bin/env python3
"""Atlas de motivos em pixel art dos golpes do Koga (plano docs/plans/2026-12-14-lideres-padrao-elite.md, fatia K1v).

Gera assets/vfx/gym_koga_motifs.png no formato dos atlas da Liga (tools/make_elite_bruno_motifs.py: células de 64×64
pixels de arte, 8 por linha, índice de cor × 16 no vermelho). As primeiras células são AS MESMAS da Agatha, na mesma
ordem: a bola de lodo, o respingo, a gota, as bolhas, a fumaça e a caveira servem aqui sem cópia (o arquivo dela não é
regravado). Depois vêm os desenhos só do Koga: a caveira pequena do Koffing, a bola de gás em chamas (2 quadros), a
escama da asa da Venomoth (2 quadros), a meia-lua do Vento Prateado, brilhos, a crista da Onda de Lodo, o estrepe
(makibishi), a shuriken (2 giros), o selo ninja, a estrela de impacto e a bola da explosão (2 quadros).

A ordem das células novas é a dos KS_* de shaders/gym_koga.gdshaderinc (--consts imprime). Uso:
  python3 tools/make_gym_koga_motifs.py [--preview arquivo.png] [--consts]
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


def skull(k):
    """Caveira e ossos cruzados do Koffing e do Weezing, pequena: o crânio claro por cima dos dois ossos."""
    c = Cell(k)
    bones = set()
    for (x0, y0, x1, y1) in ((5, 8, 27, 26), (27, 8, 5, 26)):
        bones |= c.thick(x0, y0, x1, y1, 1.6)
        for (x, y) in ((x0, y0), (x1, y1)):
            bones |= c.ellipse(x - 1.5, y, 2.0, 2.0) | c.ellipse(x + 1.5, y, 2.0, 2.0)
    c.fill(bones, M)
    c.outline(bones)
    head = c.ellipse(16.0, 13.5, 8.0, 7.0) | c.rect(12, 18, 20, 23)
    c.shade(head, -0.35, 0.2)
    c.outline(head)
    for x in (12.6, 19.4):
        c.fill(c.ellipse(x, 14.4, 2.4, 2.6), O)
    c.fill(c.ellipse(16.0, 18.4, 1.0, 1.2), O)
    for x in (14, 16, 18):
        c.line(x, 21, x, 23, O)
    return c


def flame(frame, k):
    """Bola de gás em chamas voando para +x: a cabeça redonda (miolo claro) e as três línguas de fogo para trás."""
    c = Cell(k)
    head = c.ellipse(20.0, 16.0, 6.0, 6.0)
    wob = 1.2 if frame else -1.2
    tail = c.poly([(19, 10.4), (11, 9 + wob), (13.5, 13), (5, 14 - wob), (11.5, 16), (4, 19 + wob), (13, 19), (10, 23 - wob), (19, 21.6)])
    c.shade(tail, -0.1, 0.5)
    c.shade(head, -0.3, 0.25)
    c.fill(c.ellipse(20.6, 15.6, 3.0, 3.0), A)
    c.fill(c.ellipse(21.4, 15.0, 1.3, 1.3), W)
    c.outline(head | tail)
    return c


def scale(frame, k):
    """Escama da asa da Venomoth caindo: losango de frente (0), com a nervura e o brilho; de lado (1), uma lasca fina."""
    c = Cell(k)
    if frame == 0:
        m = c.poly([(16, 9), (21, 16), (16, 23), (11, 16)])
        c.shade(m, -0.2, 0.3)
        c.line(16, 11, 16, 21, A, m)
        c.fill(c.ellipse(14.4, 14.0, 0.9, 0.9) & m, W)
    else:
        m = c.poly([(13, 10), (19, 15), (19.5, 22), (13.5, 17)])
        c.shade(m, -0.1, 0.4)
        c.line(14, 12, 19, 20, A, m)
    c.outline(m)
    return c


def crescent(k):
    """Meia-lua do Vento Prateado, com a barriga para +x: lâmina de vento grossa no meio e fina nas pontas, o fio claro
    na frente e a esteira (acento A) atrás."""
    c = Cell(k)
    outer = c.ellipse(11.0, 16.0, 13.0, 14.0)
    inner = c.ellipse(5.4, 16.0, 12.6, 13.2)
    m = {(x, y) for (x, y) in outer - inner if x >= c.tx(11.0)}
    c.fill(m, M)
    for (x, y) in m:
        if (x + 1, y) not in m:
            c.raw(x, y, W)
        elif (x + 2, y) not in m:
            c.raw(x, y, L)
        elif (x - 1, y) not in m:
            c.raw(x, y, A)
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


def caltrop(k):
    """Estrepe ninja (makibishi) de frente: quatro espinhos de aço saindo de um nó, um para cima, com a ponta molhada de
    veneno (acento A) e a sombra no chão."""
    c = Cell(k)
    m = set()
    tips = []
    for (dx, dy) in ((0.0, -9.5), (-9.0, 5.5), (9.0, 5.5), (1.5, 2.0)):
        tx_, ty_ = 16 + dx, 16 + dy
        px, py = -dy, dx
        n = math.hypot(px, py) or 1.0
        px, py = px / n * 3.0, py / n * 3.0
        spike = c.poly([(16 + px, 16 + py), (tx_, ty_), (16 - px, 16 - py)])
        m |= spike
        tips.append(c.ellipse(tx_ - dx * 0.16, ty_ - dy * 0.16, 2.0, 2.0) & spike)
    m |= c.ellipse(16, 16, 3.2, 3.2)
    c.shade(m, -0.45, 0.0)
    for t in tips[:3]:
        c.fill(t, A)
    c.fill(c.ellipse(15.2, 15.2, 1.0, 1.0), W)
    c.outline(m)
    return c


def shuriken(k, a=0.0):
    """Shuriken de quatro pontas curvas (girada `a` rad): lâminas de aço com o fio claro, o furo no meio e o aro
    vermelho (acento B) em volta dele."""
    c = Cell(k)
    m = set()
    edge = set()
    for i in range(4):
        t = a + math.pi / 2 * i
        blade = c.poly(rot([(16, 16), (18.5, 12.0), (28.5, 14.2), (20.0, 18.6)], t))
        m |= blade
        p0, p1 = rot([(19.0, 12.6), (28.0, 14.2)], t)
        edge |= {(int(round(c.tx(p0[0] + (p1[0] - p0[0]) * s / 24.0))), int(round(c.tx(p0[1] + (p1[1] - p0[1]) * s / 24.0)))) for s in range(25)}
    hub = c.ellipse(16, 16, 4.2, 4.2)
    m |= hub
    c.shade(m, -0.25, 0.3)
    c.fill(edge & m, W)
    c.fill(hub, B)
    c.fill(c.ellipse(16, 16, 2.6, 2.6), M)
    c.fill(c.ellipse(16, 16, 1.2, 1.2), O)
    c.outline(m)
    return c


def seal(k):
    """Selo ninja: carimbo quadrado vermelho de cantos cortados, com a moldura e um sinal de três traços e um gancho
    (lembra o ideograma do ninja) no acento A."""
    c = Cell(k)
    m = c.poly([(7, 5), (25, 5), (27, 7), (27, 25), (25, 27), (7, 27), (5, 25), (5, 7)])
    c.fill(m, M)
    for (x, y) in m:
        if (x + 1, y) not in m or (x, y + 1) not in m:
            c.raw(x, y, S)
        elif (x - 1, y) not in m or (x, y - 1) not in m:
            c.raw(x, y, L)
    ink = set()
    for (x0, y0, x1, y1) in ((10, 9, 22, 9), (22, 9, 21.5, 15), (21.5, 15, 19.5, 14.4), (15, 9, 11, 15.5), (16.5, 12, 17.5, 13.6),  # a lâmina
                             (8.5, 20, 9.5, 23), (12.5, 18.6, 13.2, 23.6), (13.2, 23.6, 19.5, 24), (19.5, 24, 20.6, 21.4),  # o coração
                             (16, 18.4, 17, 20.4), (22.4, 18.8, 23.6, 21.4)):
        ink |= c.thick(x0, y0, x1, y1, 0.75)
    c.fill(ink & m, A)
    c.outline(m)
    return c


def star(k, n=8):
    """Estrela de impacto: pontas compridas e curtas alternadas, miolo branco."""
    c = Cell(k)
    pts = []
    for i in range(n * 2):
        r = (13.0 if (i // 2) % 2 == 0 else 9.0) if i % 2 == 0 else 4.6
        a = -math.pi / 2 + math.pi * i / n
        pts.append((16 + math.cos(a) * r, 16 + math.sin(a) * r))
    m = c.poly(pts)
    c.fill(m, M)
    c.fill(c.ellipse(16, 16, 6.0, 6.0) & m, L)
    c.fill(c.ellipse(16, 16, 3.4, 3.4) & m, W)
    c.outline(m)
    return c


def blast(frame, k):
    """Bola da explosão: nuvem de fogo em gomos; no quadro 0 o miolo branco, no 1 o miolo já vazado (o chão aparece) e
    os gomos maiores."""
    c = Cell(k)
    m = set()
    n = 9
    for i in range(n):
        a = 0.2 + math.tau * i / n
        r = 8.4 + frame * 2.2 + (1.2 if i % 2 == 0 else -0.6)
        m |= c.ellipse(16 + math.cos(a) * r, 16 + math.sin(a) * r, 4.2 - frame * 0.5, 4.2 - frame * 0.5)
    core = c.ellipse(16, 16, 9.0, 9.0)
    if frame == 0:
        m |= core
        c.shade(m, -0.3, 0.2)
        c.fill(c.ellipse(16, 16, 7.0, 7.0), A)
        c.fill(c.ellipse(16, 16, 4.6, 4.6), W)
    else:
        m |= core - c.ellipse(16, 16, 6.4, 6.4)
        c.shade(m, -0.3, 0.2)
        for (x, y) in m:
            if (x - c.tx(16)) ** 2 + (y - c.tx(16)) ** 2 < (7.6 * k) ** 2:
                c.raw(x, y, A)
    c.outline(m)
    return c


SPRITES = list(agatha.SPRITES) + [
    ("SKULL", lambda: skull(0.72)),
    ("FLAME_A", lambda: flame(0, 0.9)), ("FLAME_B", lambda: flame(1, 0.9)),
    ("SCALE_A", lambda: scale(0, 0.8)), ("SCALE_B", lambda: scale(1, 0.8)),
    ("CRESC", lambda: crescent(1.5)),
    ("SPARK", lambda: spark(4, True)), ("SPARK_S", lambda: spark(2, False)),
    ("CALTROP", lambda: caltrop(1.1)),
    ("SHUR_A", lambda: shuriken(0.8)), ("SHUR_B", lambda: shuriken(0.8, math.pi / 4)),
    ("SHUR_L", lambda: shuriken(1.9, math.pi / 8)),
    ("SEAL", lambda: seal(0.85)), ("SEAL_L", lambda: seal(1.5)),
    ("STAR", lambda: star(1.5)),
    ("BLAST0", lambda: blast(0, 1.6)), ("BLAST1", lambda: blast(1, 1.6)),
]


def main():
    rows = (len(SPRITES) + COLS - 1) // COLS
    img = Image.new("RGBA", (C * COLS, C * rows), (0, 0, 0, 0))
    pre = Image.new("RGBA", (C * COLS, C * rows), (120, 130, 76, 255))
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
    out = os.path.join(root, "assets/vfx/gym_koga_motifs.png")
    img.save(out)
    print("salvo", out, img.size, len(SPRITES), "motivos")
    if "--consts" in sys.argv:
        for i, (name, _fn) in enumerate(SPRITES[len(agatha.SPRITES):]):
            print("const int KS_%s = %d;" % (name, i + len(agatha.SPRITES)))
    if "--preview" in sys.argv:
        p = sys.argv[sys.argv.index("--preview") + 1]
        pre.crop((0, C * 5, C * COLS, C * rows)).resize((C * COLS * 3, C * (rows - 5) * 3), Image.NEAREST).save(p)
        print("prévia", p)


if __name__ == "__main__":
    main()
