#!/usr/bin/env python3
"""Atlas de motivos em pixel art dos golpes da Sabrina (plano docs/plans/2026-12-14-lideres-padrao-elite.md, fatia Sa1v).

Gera assets/vfx/gym_sabrina_motifs.png no formato dos atlas da Liga (tools/make_elite_bruno_motifs.py: células de 64×64
pixels de arte, 8 por linha, índice de cor × 16 no vermelho). As primeiras células são AS MESMAS do Koga (que repete as
da Agatha), na mesma ordem: o olho, a espiral, a fumaça, a escama da asa da Venomoth, os brilhos e a estrela servem aqui
sem cópia (os arquivos deles não são regravados). Depois vêm os desenhos só da Sabrina: a colher voando, a colher em pé
que ENTORTA (3 quadros), a mão espalmada do Mr. Mime (pequena e grande), o relógio da Previsão, o caco de vidro, o Z do
sono, a cruz da Recuperação, a moldura do Espelho e o arco do Zumbido.

A ordem das células novas é a dos SS_* de shaders/gym_sabrina.gdshaderinc (--consts imprime). Uso:
  python3 tools/make_gym_sabrina_motifs.py [--preview arquivo.png] [--consts]
Depois: godot --headless --path . --import
"""
import math
import os
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_elite_bruno_motifs as base  # noqa: E402
import make_gym_koga_motifs as koga  # noqa: E402

Cell = base.Cell
C, COLS = base.C, base.COLS
O, S, M, L, W, A, B = base.O, base.S, base.M, base.L, base.W, base.A, base.B


def spoon(k):
    """Colher voando para +x: o cabo fino atrás e a concha na frente, com o brilho."""
    c = Cell(k)
    rod = c.thick(5, 16, 19, 16, 1.1)
    bowl = c.ellipse(23.5, 16, 5.4, 4.0)
    m = rod | bowl
    c.shade(m, -0.3, 0.2)
    c.fill(c.ellipse(22.4, 14.8, 1.6, 1.1), W)
    c.fill(c.ellipse(5.4, 16, 1.5, 1.5), A)
    c.outline(m)
    return c


def spoon_up(frame, k):
    """Colher em pé (a concha em cima) que ENTORTA: reta (0), o cabo dobrando (1) e a concha caída de lado (2), com os
    risquinhos da força."""
    c = Cell(k)
    if frame == 0:
        rod = c.thick(16, 28, 16, 13, 1.2)
        bowl = c.ellipse(16, 8.5, 4.2, 5.6)
        glint = c.ellipse(14.8, 6.8, 1.2, 1.8)
    elif frame == 1:
        rod = c.thick(16, 28, 16, 20, 1.2) | c.thick(16, 20, 19, 14, 1.2)
        bowl = c.ellipse(21.4, 9.6, 4.4, 5.4)
        glint = c.ellipse(20.2, 8.0, 1.2, 1.7)
    else:
        rod = c.thick(16, 28, 16, 21, 1.2) | c.thick(16, 21, 18, 17.6, 1.2) | c.thick(18, 17.6, 21.5, 17, 1.2)
        bowl = c.ellipse(26.0, 17.6, 5.6, 4.2)
        glint = c.ellipse(24.6, 16.2, 1.8, 1.1)
    m = rod | bowl
    c.shade(m, -0.3, 0.2)
    c.fill(glint, W)
    c.fill(c.ellipse(16, 28, 1.6, 1.6), A)
    c.outline(m)
    if frame == 2:
        for (x0, y0, x1, y1) in ((10.5, 18, 8, 16.5), (10.5, 21.5, 7.5, 21.5), (21, 23, 23, 25)):
            c.line(x0, y0, x1, y1, A)
    return c


def hand(k):
    """Mão espalmada do Mr. Mime, de frente (a luva branca apoiada no vidro): a palma, quatro dedos abertos e o polegar,
    com a almofada da palma no acento A."""
    c = Cell(k)
    palm = c.ellipse(16, 20, 6.4, 6.6)
    fingers = set()
    for (x, top) in ((10.6, 7.5), (14.2, 4.5), (17.8, 4.5), (21.4, 7.0)):
        fingers |= c.thick(x, 16, x, top, 1.7)
    thumb = c.thick(11, 21, 5.4, 15.6, 1.8)
    m = palm | fingers | thumb
    c.shade(m, -0.5, 0.05)
    c.fill(c.ellipse(16.4, 21, 3.0, 2.6), A)
    for x in (12.4, 16.0, 19.6):
        c.line(x, 8.5, x, 15, O, m)
    c.outline(m)
    return c


def clock(k):
    """Relógio da Previsão: o aro (vazado: o chão aparece), as doze marcas (as quatro grandes no acento A) e o pino."""
    c = Cell(k)
    ring = c.ellipse(16, 16, 12.0, 12.0) - c.ellipse(16, 16, 10.2, 10.2)
    c.shade(ring, -0.3, 0.3)
    c.outline(ring)
    for i in range(12):
        a = math.tau * i / 12
        big = i % 3 == 0
        r0 = 6.6 if big else 8.2
        c.fill(c.thick(16 + math.cos(a) * r0, 16 + math.sin(a) * r0, 16 + math.cos(a) * 9.2, 16 + math.sin(a) * 9.2, 0.55 if big else 0.4), A if big else M)
    pin = c.ellipse(16, 16, 1.3, 1.3)
    c.fill(pin, W)
    c.outline(pin)
    return c


def shard(k):
    """Caco de vidro: triângulo torto com o fio claro."""
    c = Cell(k)
    m = c.poly([(10, 21), (17, 8), (23, 19), (15, 24)])
    c.shade(m, -0.2, 0.2)
    c.line(11.5, 20, 17, 10, W, m)
    c.outline(m)
    return c


def zed(k):
    """Z do sono."""
    c = Cell(k)
    m = c.thick(11, 10, 21, 10, 1.0) | c.thick(21, 10, 11, 22, 1.0) | c.thick(11, 22, 21, 22, 1.0)
    c.fill(m, L)
    c.outline(m)
    return c


def plus(k):
    """Cruz da Recuperação."""
    c = Cell(k)
    m = c.rect(14, 9, 18, 23) | c.rect(9, 14, 23, 18)
    c.shade(m, -0.3, 0.2)
    c.fill(c.rect(15, 10, 16, 21) | c.rect(10, 15, 21, 15), W)
    c.outline(m)
    return c


def mirror(k):
    """Moldura do Espelho: oval em pé, vazada (a imagem aparece dentro), com dois riscos de reflexo e o pé."""
    c = Cell(k)
    frame = c.ellipse(16, 14.5, 9.6, 13.0) - c.ellipse(16, 14.5, 8.2, 11.6)
    foot = c.rect(13, 28, 19, 29) | c.rect(15, 27, 17, 28)
    m = frame | foot
    c.shade(m, -0.3, 0.3)
    c.outline(m)
    inner = c.ellipse(16, 14.5, 7.6, 11.0)
    c.line(10.5, 12, 14.5, 6, W, inner)
    c.line(12.5, 14.5, 15.5, 10, A, inner)
    return c


def buzz(k):
    """Arco do Zumbido voando para +x: duas ondas de som, a da frente grossa e clara, a de trás fina."""
    c = Cell(k)
    front = {(x, y) for (x, y) in c.ellipse(11, 16, 11.0, 11.0) - c.ellipse(11, 16, 8.6, 8.6)
             if x >= c.tx(17.5)}
    back = {(x, y) for (x, y) in c.ellipse(9, 16, 7.4, 7.4) - c.ellipse(9, 16, 6.0, 6.0) if x >= c.tx(13.0)}
    c.fill(back, A)
    c.fill(front, M)
    for (x, y) in front:
        if (x + 1, y) not in front:
            c.raw(x, y, W)
    c.outline(front)
    return c


SPRITES = list(koga.SPRITES) + [
    ("SPOON", lambda: spoon(0.72)),
    ("SPOON_U0", lambda: spoon_up(0, 1.0)), ("SPOON_U1", lambda: spoon_up(1, 1.0)), ("SPOON_U2", lambda: spoon_up(2, 1.0)),
    ("HAND", lambda: hand(0.78)), ("HAND_L", lambda: hand(2.0)),
    ("CLOCK", lambda: clock(1.5)),
    ("SHARD", lambda: shard(0.7)),
    ("ZED", lambda: zed(0.6)),
    ("PLUS", lambda: plus(0.6)),
    ("MIRROR", lambda: mirror(1.9)),
    ("BUZZ", lambda: buzz(0.8)),
]


def main():
    rows = (len(SPRITES) + COLS - 1) // COLS
    img = Image.new("RGBA", (C * COLS, C * rows), (0, 0, 0, 0))
    pre = Image.new("RGBA", (C * COLS, C * rows), (58, 44, 70, 255))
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
    out = os.path.join(root, "assets/vfx/gym_sabrina_motifs.png")
    img.save(out)
    print("salvo", out, img.size, len(SPRITES), "motivos")
    if "--consts" in sys.argv:
        for i, (name, _fn) in enumerate(SPRITES[len(koga.SPRITES):]):
            print("const int SS_%s = %d;" % (name, i + len(koga.SPRITES)))
    if "--preview" in sys.argv:
        p = sys.argv[sys.argv.index("--preview") + 1]
        pre.crop((0, C * 7, C * COLS, C * rows)).resize((C * COLS * 3, C * (rows - 7) * 3), Image.NEAREST).save(p)
        print("prévia", p)


if __name__ == "__main__":
    main()
