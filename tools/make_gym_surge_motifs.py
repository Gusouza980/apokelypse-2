#!/usr/bin/env python3
"""Atlas de motivos em pixel art dos golpes do Lt. Surge (plano docs/plans/2026-12-14-lideres-padrao-elite.md, fatia S1v).

Gera assets/vfx/gym_surge_motifs.png no formato dos atlas da Liga (tools/make_elite_bruno_motifs.py: células de 64×64
pixels de arte, 8 por linha, índice de cor × 16 no vermelho). As primeiras células são AS MESMAS do Brock, na mesma ordem
(que por sua vez repete as do Bruno): estrela de impacto, nuvens de poeira e cratera servem aqui sem cópia. Depois vêm os
desenhos só dele: o Voltorb de lado (2 tamanhos; o shader gira em passos de 90° para ele rolar), a esfera elétrica (2
quadros), faíscas, o raiozinho, o cometa do Ataque Rápido, a nuvem de trovoada, a cauda de aço do Pikachu e a explosão
(clarão e bola de fogo vazada).

A ordem das células novas é a dos SS_* de shaders/gym_surge.gdshaderinc (--consts imprime). Uso:
  python3 tools/make_gym_surge_motifs.py [--preview arquivo.png] [--consts]
Depois: godot --headless --path . --import
"""
import math
import os
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_gym_brock_motifs as brock  # noqa: E402

base = brock.base
Cell = base.Cell
C, COLS = base.C, base.COLS
O, S, M, L, W, A, B = base.O, base.S, base.M, base.L, base.W, base.A, base.B


def voltorb(k):
    """Voltorb de lado: metade de cima vermelha (rampa), metade de baixo branca (W, sombra no acento B) e os olhos
    bravos. O shader gira a célula em passos de 90°: é a bola rolando."""
    c = Cell(k)
    m = c.ellipse(16, 16, 8.2, 8.2)
    seam = c.tx(16.4)
    top = {(x, y) for (x, y) in m if y < seam}
    low = m - top
    c.shade(top, -0.25, 0.3)
    c.fill(low, W)
    for (x, y) in low:
        if (x + 1, y) not in m or (x, y + 1) not in m or (x + 1, y + 1) not in m:
            c.raw(x, y, B)
    for (x, y) in top:
        if (x, y + 1) in low:
            c.raw(x, y, O)  # a junta entre as metades
    for (x0, y0, x1, y1) in ((11.0, 11.4, 14.0, 13.2), (21.0, 11.4, 18.0, 13.2)):
        c.fill(c.thick(x0, y0, x1, y1, 0.75) & top, O)
    c.fill(c.ellipse(11.6, 10.0, 1.5, 0.9) & top, W)
    c.outline(m)
    return c


def eball(frame):
    """Esfera elétrica: bola de 7 pixels de raio (o raio que fere), miolo branco, e quatro arcos curtos que trocam de
    lugar entre os dois quadros."""
    c = Cell()
    m = c.ellipse(16, 16, 6.4, 6.4)
    c.fill(m, S)
    c.fill(c.ellipse(16, 16, 5.0, 5.0), M)
    c.fill(c.ellipse(15.4, 15.4, 3.4, 3.4), L)
    c.fill(c.ellipse(15.0, 15.0, 1.8, 1.8), W)
    rot = 0.3 if frame == 0 else 0.3 + math.pi / 4.0
    for i in range(4):
        a = rot + math.pi * i / 2.0
        ca, sa = math.cos(a), math.sin(a)
        # arco em Z por dentro da bola
        p0 = (16 + ca * 2.0 - sa * 1.5, 16 + sa * 2.0 + ca * 1.5)
        p1 = (16 + ca * 4.0 + sa * 1.5, 16 + sa * 4.0 - ca * 1.5)
        p2 = (16 + ca * 6.0, 16 + sa * 6.0)
        c.line(p0[0], p0[1], p1[0], p1[1], A, m)
        c.line(p1[0], p1[1], p2[0], p2[1], A, m)
    c.outline(m)
    return c


def spark(r):
    """Faísca de 4 pontas: cruz fina com o miolo branco e as pontas no acento A."""
    c = Cell()
    for d in range(-r, r + 1):
        v = W if abs(d) <= r // 2 else A
        c.raw(32 + d, 32, v)
        c.raw(32, 32 + d, v)
    if r >= 3:
        for (dx, dy) in ((1, 1), (-1, 1), (1, -1), (-1, -1)):
            c.raw(32 + dx, 32 + dy, A)
    return c


def zap():
    """Raiozinho que aponta para +x: zigue-zague de 3 dobras, miolo no acento A com a luz em cima, contorno."""
    c = Cell()
    pts = [(7, 16), (13, 12.5), (15, 18.5), (21, 13.5), (26, 16)]
    m = set()
    for i in range(len(pts) - 1):
        m |= c.thick(pts[i][0], pts[i][1], pts[i + 1][0], pts[i + 1][1], 0.9)
    c.fill(m, A)
    for (x, y) in m:
        if (x, y - 1) not in m:
            c.raw(x, y, W)
    c.outline(m)
    return c


def dart(k):
    """Cometa do Ataque Rápido: a ponta em cunha para +x e três riscos de velocidade para trás."""
    c = Cell(k)
    head = c.poly([(29.5, 16), (19, 9.5), (21.5, 14.5), (21.5, 17.5), (19, 22.5)])
    tines = c.thick(4, 11.6, 19.5, 12.4, 0.75) | c.thick(1.5, 16, 21.5, 16, 1.1) | c.thick(4, 20.4, 19.5, 19.6, 0.75)
    m = head | tines
    c.fill(m, W)
    for (x, y) in m:
        if (x, y + 1) not in m:
            c.raw(x, y, M)
    for (x, y) in head:
        if (x - 1, y) not in m:
            c.raw(x, y, L)
    c.outline(m)
    return c


def cloud(k):
    """Nuvem de trovoada: gomos por cima, barriga reta e escura por baixo."""
    c = Cell(k)
    m = (c.ellipse(8.5, 17.5, 5.0, 3.8) | c.ellipse(14.0, 14.2, 6.0, 5.4) | c.ellipse(21.0, 14.8, 5.6, 4.8)
         | c.ellipse(26.0, 18.0, 4.0, 3.2) | c.ellipse(17.0, 18.6, 10.5, 2.8))
    m = {(x, y) for (x, y) in m if y <= c.tx(20.6)}
    c.shade(m, -0.15, 0.45)
    for (x, y) in m:
        if (x, y - 1) not in m and (x, y - 2) not in m:
            c.raw(x, y, W)
    c.outline(m)
    return c


def quad(c, x0, y0, w0, x1, y1, w1):
    """Trecho reto de largura w0 → w1 (meias-larguras) de (x0, y0) a (x1, y1)."""
    dx, dy = x1 - x0, y1 - y0
    n = math.hypot(dx, dy)
    px, py = -dy / n, dx / n
    return c.poly([(x0 + px * w0, y0 + py * w0), (x1 + px * w1, y1 + py * w1), (x1 - px * w1, y1 - py * w1), (x0 - px * w0, y0 - py * w0)])


def tail(k):
    """Cauda do Pikachu em aço, apontada para +x: fina na raiz, dobra em raio e alarga até a ponta chata. Brilho no fio
    de cima e um reflexo."""
    c = Cell(k)
    pts = [(3, 17.5, 1.0), (10, 14.5, 1.5), (10.5, 19.5, 1.8), (19, 13.0, 2.6), (19.5, 20.0, 3.0), (28.5, 14.0, 4.0)]
    m = set()
    for i in range(len(pts) - 1):
        a, b = pts[i], pts[i + 1]
        m |= quad(c, a[0], a[1], a[2], b[0], b[1], b[2])
        m |= c.ellipse(a[0], a[1], a[2], a[2])
    c.shade(m, -0.25, 0.25)
    for (x, y) in m:
        if (x, y - 1) not in m:
            c.raw(x, y, W)
    c.line(21.5, 15.0, 26.5, 12.0, W, m)
    c.line(12.5, 16.5, 16.5, 13.5, L, m)
    c.outline(m)
    return c


def blast(frame, k):
    """Explosão. Quadro 0: clarão em estrela de muitas pontas, vazado em anel (o chão aparece). Quadro 1: bola de fogo em
    gomos, também vazada, com as brasas por dentro."""
    c = Cell(k)
    if frame == 0:
        outer = c.star(16, 16, 12, 14.5, 8.5, 0.15)
        inner = c.star(16, 16, 12, 10.0, 6.0, 0.15)
        ring = outer - inner
        c.fill(ring, L)
        for (x, y) in ring:
            if (x - C / 2) ** 2 + (y - C / 2) ** 2 > (11.0 * k) ** 2:
                c.raw(x, y, M)
        core = c.star(16, 16, 4, 5.5, 2.2, 0.0)
        c.fill(core, W)
        c.outline(outer)
        c.outline(core, S)
    else:
        m = set()
        hole = set()
        for i in range(8):
            a = 0.2 + math.tau * i / 8
            r = 9.2 if i % 2 == 0 else 8.2
            m |= c.ellipse(16 + math.cos(a) * r, 16 + math.sin(a) * r, 4.6, 4.2)
        hole = c.ellipse(16, 16, 5.6, 5.2)
        m -= hole
        c.shade(m, -0.3, 0.2)
        for (x, y) in m:
            if (x, y - 1) not in m and (x, y - 2) not in m and (x, y - 1) not in hole:
                c.raw(x, y, W)
        c.outline(m)
        for i in range(5):
            a = 0.9 + math.tau * i / 5
            c.put(16 + math.cos(a) * 2.6, 16 + math.sin(a) * 2.4, W if i % 2 == 0 else L)
    return c


SPRITES = list(brock.SPRITES) + [
    ("VOLT", lambda: voltorb(1.3)), ("VOLT_L", lambda: voltorb(1.9)),
    ("EBALL_A", lambda: eball(0)), ("EBALL_B", lambda: eball(1)),
    ("SPARK", lambda: spark(4)), ("SPARK_S", lambda: spark(2)), ("ZAP", zap),
    ("DART", lambda: dart(1.4)), ("CLOUD", lambda: cloud(1.6)), ("TAIL", lambda: tail(1.9)),
    ("BLAST0", lambda: blast(0, 2.1)), ("BLAST1", lambda: blast(1, 2.2)),
]


def main():
    rows = (len(SPRITES) + COLS - 1) // COLS
    img = Image.new("RGBA", (C * COLS, C * rows), (0, 0, 0, 0))
    pre = Image.new("RGBA", (C * COLS, C * rows), (86, 92, 104, 255))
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
    out = os.path.join(root, "assets/vfx/gym_surge_motifs.png")
    img.save(out)
    print("salvo", out, img.size, len(SPRITES), "motivos")
    if "--consts" in sys.argv:
        for i, (name, _fn) in enumerate(SPRITES[len(brock.SPRITES):]):
            print("const int SS_%s = %d;" % (name, i + len(brock.SPRITES)))
    if "--preview" in sys.argv:
        p = sys.argv[sys.argv.index("--preview") + 1]
        pre.resize((pre.width * 3, pre.height * 3), Image.NEAREST).save(p)
        print("prévia", p)


if __name__ == "__main__":
    main()
