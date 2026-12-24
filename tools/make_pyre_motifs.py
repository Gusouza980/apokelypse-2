#!/usr/bin/env python3
"""Pixel art dos golpes do Moltres, final da Estrada Vitória (plano docs/plans/2026-12-22-kanto-mapas-secretos.md, S4g).

Gera três arquivos:
- assets/vfx/pyre_motifs.png: atlas de ÍNDICES no formato dos da Liga (tools/make_elite_bruno_motifs.py: células de 64×64
  pixels de arte, 8 por linha, índice × 16 no vermelho). As primeiras 44 células são as do Brock (estrela de impacto,
  poeira, cratera); depois vêm as PM_* de shaders/pyre_moves_common.gdshaderinc. Os desenhos apontam para +x.
- assets/vfx/pyre_signs.png: folha em COR, células de 32×32, 8 por linha, para o que scripts/pyre_moves_art.gd põe reto na
  grade: escudos e setas do abrigo (cinza e sombra), placa de borda.
- assets/vfx/pyre_sun.png: o sol do Sol Descendente em cor, SUN_SIZES tamanhos (colunas) × SUN_FRAMES quadros (linhas).

Uso: python3 tools/make_pyre_motifs.py [--preview pasta] [--consts]; depois godot --headless --path . --import
"""
import math
import os
import random
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_plant_volt_motifs as volt  # noqa: E402

base, brock = volt.base, volt.brock
Cell, C, COLS = base.Cell, base.C, base.COLS
O, S, M, L, W, A, B = base.O, base.S, base.M, base.L, base.W, base.A, base.B
Sign, N, rot = volt.Sign, volt.N, volt.rot


# --- atlas de índices ---

def tongue(c, x0, y0, ang, ln, w, bend=0.0):
    """Língua de fogo: gota larga na base que afina e se curva; devolve a máscara (espaço de 32)."""
    m = set()
    n = max(6, int(ln * 2.2 * c.k))
    x, y, a = x0, y0, ang
    for i in range(n + 1):
        t = i / n
        r = w * (1.0 - t) ** 0.8 * (0.75 + 0.6 * t if t < 0.4 else 1.0)
        m |= c.ellipse(x, y, max(r, 0.32), max(r, 0.32))
        x += math.cos(a) * ln / n
        y += math.sin(a) * ln / n
        a += bend / n
    return m


def bird(k, flap):
    """O Moltres visto de cima, voando para +x: pescoço comprido, topete de fogo, asas largas cuja beira de trás são
    labaredas e a cauda em três línguas. A 2 cauda e as pontas são o que ninguém confunde com a do Articuno."""
    c = Cell(k)
    fire = set()
    sw = 1.0 if flap else 0.0
    for s in (-1, 1):
        for (x, y, a, ln, w, b) in ((18.5, 5, 2.75, 9, 1.7, 0.5), (17.5, 8.5, 2.7, 10, 1.9, 0.6), (16, 12, 2.6, 9.5, 1.8, 0.7),
                                    (16.0 - sw, 14.6, 2.3, 7.0, 1.5, 0.9), (18.5, 2.5, 2.95, 8, 1.5, 0.3)):
            fire |= tongue(c, x - sw * (y / 15.0) * 2.0, 16 + s * y, s * a, ln, w, s * b)
    for (a, ln, b) in ((math.pi, 13, 0.0), (math.pi - 0.28, 11, 0.5), (math.pi + 0.28, 11, -0.5)):
        fire |= tongue(c, 14, 16, a, ln, 1.5, b)
    crest = tongue(c, 26.5, 15.4, math.pi + 0.35, 5.5, 1.1, -0.5) | tongue(c, 26.5, 16.6, math.pi - 0.35, 5.5, 1.1, 0.5)
    arm = set()
    for s in (-1, 1):
        y = lambda v: 16 + s * v  # noqa: E731
        t = -1.6 * sw
        arm |= c.poly([(22.5, y(0.5)), (23, y(4)), (22.6, y(8)), (20 + t, y(12.5)), (16.6 + t, y(15.6)), (17 + t, y(12)), (18.4, y(8)), (18, y(3.5)), (15.5, y(0.5))])
    body = c.ellipse(18, 16, 5.6, 2.2) | c.thick(22, 16, 27.4, 16, 0.95) | c.ellipse(27.4, 16, 1.5, 1.25)
    beak = c.poly([(28.6, 15), (31.6, 16), (28.6, 17)])
    c.fill(fire | crest, M)
    for (x, y) in fire | crest:
        if (x - 2, y) not in fire and (x - 1, y) in fire | crest:
            c.raw(x, y, A)
        if (x - 1, y) not in fire | crest:
            c.raw(x, y, S)
    c.fill(arm | body, L)
    for (x, y) in arm | body:
        if (x + 1, y) not in arm | body:
            c.raw(x, y, W)
        elif (x - 2, y) not in arm | body:
            c.raw(x, y, M)
    c.fill(beak, S)
    c.outline(fire | crest | arm | body | beak)
    return c


def chick(frame):
    """Avezinha de fogo que corre na frente da trilha: corpo em gota, duas asas de labareda e a cauda; 2 quadros."""
    c = Cell(1.0)
    f = set()
    up = 6.4 if frame == 0 else 4.4
    back = 0.0 if frame == 0 else 2.6
    for s in (-1, 1):
        f |= tongue(c, 19, 16 + s * 2.0, s * (1.75 if frame == 0 else 2.2), up + 3.4, 2.2, s * 0.9)
        f |= tongue(c, 16, 16 + s * 1.6, s * (2.2 if frame == 0 else 2.5), up + 1.4, 1.7, s * 0.7)
        f |= tongue(c, 13 - back * 0.4, 16 + s * 0.8, math.pi - s * 0.28, 9, 1.4, s * 0.5)
    f |= tongue(c, 14, 16, math.pi, 12.5, 1.8, 0.4 if frame else -0.4)
    body = c.ellipse(19, 16, 6.2, 3.1) | c.ellipse(24.6, 16, 2.7, 2.3)
    c.fill(f, M)
    for (x, y) in f:
        if (x - 1, y) not in f:
            c.raw(x, y, S)
        elif (x - 2, y) not in f:
            c.raw(x, y, A)
    c.fill(body, L)
    c.fill(c.ellipse(20.5, 16, 4.2, 1.7) | c.ellipse(24.8, 16, 1.6, 1.3), W)
    beak = c.poly([(26.6, 14.8), (30.4, 16), (26.6, 17.2)])
    c.fill(beak, S)
    c.outline(f | body | beak)
    for s in (-1, 1): # olhos
        c.raw(int(c.tx(25.4)), int(c.tx(16 + s * 1.5)), O)
    return c


def blade(k, thin):
    """Lâmina de vento: meia-lua afiada de costas grossas, com o fio branco na frente e dois rasgos de ar atrás."""
    c = Cell(k)
    m = set()
    for i in range(97):
        t = i / 96.0 * 2.0 - 1.0
        a = t * 1.32
        r = 12.4
        cx, cy = 10.5 + math.cos(a) * r, 16 + math.sin(a) * r * 1.02
        w = (0.6 if thin else 2.9) * (1.0 - abs(t) ** 2.2) + 0.35
        for q in range(9):
            d = q / 8.0 * w * 2.0
            m |= c.ellipse(cx - d, cy, 0.42, 0.42)
    c.fill(m, M)
    for (x, y) in m:
        if (x + 1, y) not in m or (x + 2, y) not in m:
            c.raw(x, y, W)
        elif (x + 4, y) not in m:
            c.raw(x, y, L)
        elif (x - 1, y) not in m:
            c.raw(x, y, S)
        elif (x - 2, y) not in m:
            c.raw(x, y, A)
    c.outline(m)
    if not thin:
        for y, x0, x1 in ((13.2, 6, 14), (18.8, 4, 14), (16, 9, 15.5)):
            q = c.thick(x0, y, x1, y, 0.35)
            c.fill(q, L)
            c.outline(q)
    return c


def cut(k):
    """Talho que a lâmina deixa na pedra: fenda escura fina de beira clara."""
    c = Cell(k)
    m = c.poly([(2, 16), (12, 14.6), (30, 16), (20, 17.4)])
    c.fill(m, O)
    for (x, y) in m:
        if (x, y - 1) not in m:
            c.raw(x, y - 1, L)
        if (x, y + 1) not in m:
            c.raw(x, y + 1, S)
    return c


def diver(k):
    """O Moltres de bico para baixo no mergulho (aponta para +x): asas dobradas para trás em V, topete e cauda de fogo."""
    c = Cell(k)
    fire = set()
    for s in (-1, 1):
        for (x, y, ln, w, b) in ((13, 9.4, 11, 1.8, 0.35), (15, 7.2, 13, 2.0, 0.25), (12, 5.0, 12, 1.8, 0.2), (10, 2.2, 10, 1.5, 0.1)):
            fire |= tongue(c, x, 16 + s * y, math.pi - s * 0.16, ln, w, s * b)
        fire |= tongue(c, 26, 16 + s * 1.2, math.pi - s * 0.5, 7, 1.2, s * 0.6)
    arm = set()
    for s in (-1, 1):
        y = lambda v: 16 + s * v  # noqa: E731
        arm |= c.poly([(24, y(1)), (22, y(4.6)), (17, y(8.6)), (9.5, y(11)), (12, y(7.4)), (14, y(4)), (14, y(1))])
    body = c.ellipse(18.5, 16, 7, 2.9) | c.thick(23, 16, 27.6, 16, 1.2) | c.ellipse(27.4, 16, 1.9, 1.6)
    beak = c.poly([(28.8, 14.7), (32.4, 16), (28.8, 17.3)])
    c.fill(fire, M)
    for (x, y) in fire:
        if (x - 1, y) not in fire:
            c.raw(x, y, S)
        elif (x, y - 1) not in fire or (x, y + 1) not in fire:
            c.raw(x, y, A)
    c.fill(arm, L)
    for (x, y) in arm:
        if (x - 2, y) not in arm:
            c.raw(x, y, M)
        elif (x + 1, y) not in arm:
            c.raw(x, y, W)
    c.fill(body, W)
    for (x, y) in body:
        if (x, y + 1) not in body or (x, y + 2) not in body:
            c.raw(x, y, L)
    c.fill(beak, S)
    c.outline(fire | arm | body | beak)
    for s in (-1, 1):
        c.raw(int(c.tx(27.8)), int(c.tx(16 + s * 0.9)), O)
    return c


def comet(frame):
    """Cauda da queda: labaredas longas que se rasgam para trás (a cabeça encosta na borda +x)."""
    c = Cell(1.0)
    m = set()
    for i, (y, ln, w) in enumerate(((16, 46, 5.4), (9, 36, 3.8), (23, 38, 3.8), (3, 24, 2.6), (29, 22, 2.6))):
        ln += (3 if (i + frame) % 2 else -3)
        m |= tongue(c, 44, y, math.pi + (0.05 if (i + frame) % 2 else -0.05), ln, w, 0.12 if (i + frame) % 2 else -0.12)
    c.fill(m, M)
    core = tongue(c, 44, 16, math.pi, 34, 3.4) | tongue(c, 44, 9.6, math.pi, 22, 1.9) | tongue(c, 44, 22.4, math.pi, 24, 1.9)
    c.fill(core & m, L)
    c.fill((tongue(c, 44, 16, math.pi, 22, 2.0)) & m, W)
    for (x, y) in m:
        if ((x, y - 1) not in m or (x, y + 1) not in m) and c.get(x, y) == M:
            c.raw(x, y, S)
    c.outline(m)
    return c


def plume(k, turn):
    """Pena do Moltres: raque clara, vexilo amarelo e a beira em três labaredas rosadas (a ponta vai à frente)."""
    c = Cell(k)
    f = set()
    h = 0.55 if turn else 1.0
    for s in (-1, 1):
        for (x, ln) in ((22, 7.0), (17, 8.0), (12, 7.5)):
            f |= tongue(c, x, 16 + s * 1.6 * h, s * 2.35 if s > 0 else -2.35, ln * h, 1.7, s * 0.5)
    vane = c.poly([(31, 16), (25, 16 - 3.6 * h), (14, 16 - 3.4 * h), (7, 16), (14, 16 + 3.4 * h), (25, 16 + 3.6 * h)])
    c.fill(f, A)
    for (x, y) in f:
        if (x - 1, y) not in f:
            c.raw(x, y, S)
        elif (x - 2, y) not in f:
            c.raw(x, y, M)
    c.fill(vane, L)
    for (x, y) in vane:
        if (x, y + 1) not in vane or (x, y + 2) not in vane:
            c.raw(x, y, M)
    shaft = c.thick(1.5, 16, 28, 16, 0.4)
    c.fill(shaft, W)
    c.outline(f | vane | shaft)
    return c


def wingmark(k):
    """Marca da asa queimada no chão (a outra é o espelho): carvão com o fio de brasa nas penas."""
    c = Cell(k)
    m = c.poly([(20, 17), (19, 12), (15, 7), (9, 3), (3, 1.5), (6, 5.4), (1.5, 6.4), (6, 9.2), (2.5, 11.4), (7.5, 12.6), (5.5, 15.6), (11, 15), (12, 18), (16, 17)])
    c.fill(m, S)
    for (x, y) in m:
        if (x * 3 + y * 5) % 7 < 2:
            c.raw(x, y, M)
    for (x0, y0, x1, y1) in ((17, 13, 6, 4.4), (15.5, 14, 5, 8.2), (15, 15, 6, 12)):
        c.line(x0, y0, x1, y1, A, m)
    c.outline(m)
    return c


def surge(v):
    """Vaga de calor: onda que se enrola para a frente (+x), com garras de espuma branca na crista e o vão escuro embaixo
    dela. Deitada de través: a peça enche o arco."""
    c = Cell(0.66)
    k = 1.0 if v == 0 else 0.86
    m = c.poly([(2, 6), (10, 3.5), (19, 5), (25, 9), (27, 14), (26, 19), (22.5, 22), (23, 26), (12, 29), (3, 27), (6, 21), (1, 17), (5, 12)])
    curl = c.poly([(20, 6), (28 * k + 2, 7), (33 * k + 1, 12), (33 * k + 1, 18), (28, 22.5), (29.5, 18), (27, 14.5), (24, 13)])
    hole = c.ellipse(24.6, 18.6, 3.2, 3.0)
    m = (m | curl) - (hole - curl)
    c.fill(m, M)
    for (x, y) in m:
        fx = (x - 32) / c.k + 16
        if fx < 7:
            c.raw(x, y, S)
        elif fx > 17:
            c.raw(x, y, L)
    # estrias da água de fogo
    for (x0, y0, x1, y1, x2, y2) in ((4, 9, 14, 7, 23, 11), (3, 14.5, 13, 12, 22, 14.5), (5, 24, 13, 21, 20, 20), (4, 19, 12, 16.6, 21, 17)):
        c.line(x0, y0, x1, y1, S, m)
        c.line(x1, y1, x2, y2, A, m)
    foam = set()
    for i, (x, y, r) in enumerate(((21, 5.6, 2.1), (25.4, 6.6, 2.4), (30 * k + 1, 9.6, 2.5), (32.6 * k + 1, 14, 2.4), (31.6 * k + 1, 18.6, 2.0), (28.6, 22.4, 1.5))):
        foam |= c.ellipse(x, y, r, r)
        foam |= c.poly([(x - 0.8, y - 1.6), (x + 4.6, y - 0.4 + (i % 2) * 1.6), (x - 0.6, y + 1.7)])
    c.fill(foam, W)
    for (x, y) in foam:
        if (x - 1, y) not in foam:
            c.raw(x, y, L)
    c.outline(m | foam)
    c.fill(hole - curl - foam, O)
    return c


def shimmer(v):
    """Calor que sobe: três fios ondulados (aponta para +x)."""
    c = Cell(1.0)
    m = set()
    for i, (y, x0, x1) in enumerate(((9, 9, 24), (16, 6, 27), (23, 9, 24))):
        for q in range(61):
            t = q / 60.0
            x = x0 + (x1 - x0) * t
            m |= c.ellipse(x, y + math.sin(t * 9.4 + v * 1.6 + i) * 1.7, 0.75, 0.75)
    c.fill(m, L)
    for (x, y) in m:
        if (x, y + 1) not in m:
            c.raw(x, y, A)
    c.outline(m)
    return c


def coal(v):
    """Brasa que cai: carvão preto em facetas, rachado de luz."""
    c = Cell(1.06)
    rnd = random.Random(11 + v)
    pts = []
    for i in range(9):
        a = math.tau * i / 9 + v * 0.4
        r = 13.6 + rnd.uniform(-2.6, 2.0)
        pts.append((16 + math.cos(a) * r, 16 + math.sin(a) * r))
    m = c.poly(pts)
    c.fill(m, M)
    mid = (14.5, 13.5)
    for i in range(9):
        p, q = pts[i], pts[(i + 1) % 9]
        nx, ny = (p[0] + q[0]) / 2 - 16, (p[1] + q[1]) / 2 - 16
        t = (-nx * 0.55 - ny * 0.85) / 13.0
        c.fill(c.poly([p, q, mid]) & m, L if t > 0.42 else (S if t < -0.15 else M))
    veins = [(mid, (9, 9)), (mid, (21, 8)), (mid, (17, 20)), ((17, 20), (25, 21)), ((17, 20), (12, 27)), (mid, (5, 17)), ((21, 8), (25, 13)), ((9, 9), (12, 4))]
    if v:
        veins = [(mid, (19, 5)), (mid, (24, 16)), (mid, (8, 14)), ((8, 14), (5, 21)), (mid, (13, 22)), ((13, 22), (19, 27)), ((13, 22), (6, 25)), ((24, 16), (26, 22))]
    for (x0, y0), (x1, y1) in veins:
        q = c.thick(x0, y0, x1, y1, 0.95) & m
        c.fill(q, A)
    for (x0, y0), (x1, y1) in veins:
        c.line(x0, y0, x1, y1, W, m)
    c.fill(c.ellipse(mid[0], mid[1], 2.4, 2.1) & m, W)
    c.outline(m)
    return c


def cinder(v):
    """Caco de brasa: metade carvão, metade aceso."""
    c = Cell([1.0, 0.62][v])
    m = c.poly([(10, 13), (16, 9), (23, 13), (22, 20), (14, 23)])
    c.fill(m, M)
    c.fill(c.poly([(10, 13), (16, 9), (23, 13), (16, 15)]) & m, L)
    c.fill(c.poly([(16, 15), (22, 20), (14, 23), (12, 17)]) & m, A)
    c.fill(c.poly([(16, 16), (20, 19), (15, 21)]) & m, W)
    c.outline(m)
    return c


def gust(v):
    """Rajada: três jatos de ar que se juntam numa ponta de seta curva; a volta de vento (caracol) fica na cauda. Lê-se a
    direção parada."""
    c = Cell(1.0)
    m = set()
    rows = ((-9, 0.0), (0, 4.0), (9, 1.5)) if v == 0 else ((-8, 3.0), (1, 0.0), (10, 5.0))
    for i, (dy, dx) in enumerate(rows):
        x1 = 34 - abs(dy) * 0.9
        x0 = -14 + dx * 2.0
        n = 60
        for q in range(n + 1):
            t = q / n
            x = x0 + (x1 - x0) * t
            y = 16 + dy * (1.0 - 0.25 * t) + math.sin(t * 5.0 + i + v) * 1.4 * (1.0 - t)
            r = 0.35 + 1.5 * t
            m |= c.ellipse(x, y, r, r)
    # caracol na cauda do jato de cima
    cx, cy = (2, 2.5) if v == 0 else (4, 29.5)
    s = 1 if v == 0 else -1
    for q in range(46):
        a = q / 45.0 * 4.6
        r = 4.6 - a * 0.75
        m |= c.ellipse(cx + math.cos(-a * s + math.pi / 2 * s) * r, cy + math.sin(-a * s + math.pi / 2 * s) * r, 0.75, 0.75)
    head = c.poly([(47, 16), (31, 2), (35.5, 10.5), (32, 16), (35.5, 21.5), (31, 30)])
    m |= head
    c.fill(m, L)
    for (x, y) in m:
        if (x, y + 1) not in m:
            c.raw(x, y, S if (x, y) not in head else M)
        elif (x, y - 1) not in m:
            c.raw(x, y, W)
    c.fill({q for q in head if (q[0] + 2, q[1]) not in head}, W)
    c.outline(m)
    return c


def chevron(k):
    """Divisa larga e cheia: o empurrão."""
    c = Cell(k)
    m = c.poly([(28, 16), (13, 3), (4, 3), (17, 16), (4, 29), (13, 29)])
    c.fill(m, M)
    for (x, y) in m:
        if (x + 1, y) not in m or (x + 2, y) not in m:
            c.raw(x, y, W)
        elif (x - 1, y) not in m:
            c.raw(x, y, S)
    c.outline(m)
    return c


def wingbeat():
    """O tapa de ar de uma asa: arco largo de vento em três camadas (aponta para +x)."""
    c = Cell(1.0)
    m = set()
    for r0, w, span in ((26, 1.9, 1.0), (19, 1.4, 0.86), (12.5, 1.0, 0.7)):
        for i in range(90):
            t = i / 89.0 * 2.0 - 1.0
            a = t * span
            rr = max(0.4, w * (1.0 - t * t) + 0.2)
            m |= c.ellipse(6 + math.cos(a) * r0 * 1.35, 16 + math.sin(a) * r0 * 1.3, rr, rr)
    c.fill(m, L)
    for (x, y) in m:
        if (x + 1, y) not in m:
            c.raw(x, y, W)
        elif (x - 1, y) not in m:
            c.raw(x, y, S)
    c.outline(m)
    return c


def bow(v):
    """Proa de ar do voo rasante: a ponta branca de pressão que o bico empurra, com as faíscas que ela levanta dos lados."""
    c = Cell(1.0)
    m = set()
    for i in range(121):
        t = i / 120.0 * 2.0 - 1.0
        x = 44 - 30 * abs(t) ** 1.6
        y = 16 + t * 27
        r = 2.4 * (1.0 - abs(t)) + 0.5
        m |= c.ellipse(x, y, r, r)
    c.fill(m, L)
    for (x, y) in m:
        if (x + 1, y) not in m or (x + 2, y) not in m:
            c.raw(x, y, W)
        elif (x - 1, y) not in m:
            c.raw(x, y, A)
    c.outline(m)
    for i, (x, y) in enumerate(((26, -4), (20, 1), (30, 3), (26, 36), (20, 31), (30, 29))):
        q = c.poly([(x - 4 - v, y), (x, y - 1.3), (x + 4 - v, y), (x, y + 1.3)])
        c.fill(q, W if (i + v) % 2 else L)
        c.outline(q)
    return c


def flame(frame):
    """Labareda em pé (aponta para +x = para onde sobe): gota de três línguas."""
    c = Cell(1.0)
    b = 0.5 if frame == 0 else -0.5
    m = tongue(c, 8, 16, 0.0, 22, 6.2, b * 0.6) | tongue(c, 7, 11.5, -0.12, 14 + frame * 3, 3.8, -b) | tongue(c, 7, 20.5, 0.12, 17 - frame * 3, 3.8, b)
    c.fill(m, M)
    inner = tongue(c, 8, 16, 0.0, 15, 4.0, b * 0.6)
    c.fill(inner & m, L)
    c.fill(tongue(c, 7, 16, 0.0, 9, 2.4, b * 0.4) & m, W)
    for (x, y) in m:
        if c.get(x, y) == M and ((x, y - 1) not in m or (x, y + 1) not in m or (x + 1, y) not in m):
            c.raw(x, y, S if (x, y + 1) not in m else A)
    c.outline(m)
    return c


def ray():
    """Raio do sol: lança de luz (o estouro do Sol Descendente)."""
    c = Cell(1.5)
    m = c.poly([(31, 16), (18, 12.6), (5, 14), (2, 16), (5, 18), (18, 19.4)])
    c.fill(m, L)
    c.fill(c.poly([(28, 16), (16, 14.6), (7, 16), (16, 17.4)]) & m, W)
    for (x, y) in m:
        if (x, y + 1) not in m:
            c.raw(x, y, M)
    c.outline(m)
    return c


def smoke(f):
    """Fumaça que sai da asa apagada, em 3 quadros: fio que se enrola, rolo de couve-flor e os restos dele."""
    c = Cell(0.9)
    blobs = [[(16, 21, 2.6), (14, 17, 3.0), (17, 13.4, 2.4), (15, 10.4, 1.5)],
             [(12, 19, 3.4), (18, 20, 3.0), (21, 15.6, 3.2), (15, 13.6, 4.0), (19, 10.4, 2.6), (11, 12, 2.2)],
             [(9, 19, 1.9), (21, 20, 1.5), (23, 13, 2.2), (14, 13, 2.4), (17, 7.6, 1.6)]][f]
    m = set()
    for x, y, r in blobs:
        m |= c.ellipse(x, y, r, r * 0.92)
    c.fill(m, M)
    for x, y, r in blobs: # cada bolha com a sua luz: vapor, não pedra
        c.fill(c.ellipse(x - r * 0.2, y - r * 0.25, r * 0.62, r * 0.55), L)
        c.fill(c.ellipse(x - r * 0.3, y - r * 0.4, r * 0.28, r * 0.24), W)
    for (x, y) in m:
        if (x, y + 1) not in m:
            c.raw(x, y, S)
    c.outline(m)
    return c


def spark():
    c = Cell(1.0)
    m = c.poly([(22, 16), (16, 13.6), (6, 16), (16, 18.4)])
    c.fill(m, L)
    c.fill(c.poly([(20, 16), (16, 15), (11, 16), (16, 17)]) & m, W)
    c.outline(m)
    return c


def mote():
    """Fagulha miúda que o Moltres aspira no Incêndio: pequena demais para parecer projétil."""
    c = Cell(1.0)
    for x, v in ((12, S), (13, S), (14, M), (15, M), (16, L), (17, W)):
        c.raw(int(c.tx(x)), 32, v)
    c.raw(int(c.tx(16)), 31, M)
    c.raw(int(c.tx(16)), 33, S)
    return c


NEW = [
    ("BIRD0", lambda: bird(1.72, 0)), ("BIRD1", lambda: bird(1.72, 1)), ("CHICK0", lambda: chick(0)), ("CHICK1", lambda: chick(1)),
    ("BLADE", lambda: blade(0.86, False)), ("BLADE_T", lambda: blade(0.86, True)), ("BLADE_L", lambda: blade(1.7, False)), ("CUT", lambda: cut(1.3)),
    ("DIVER", lambda: diver(1.9)), ("COMET0", lambda: comet(0)), ("COMET1", lambda: comet(1)), ("PLUME", lambda: plume(1.0, 0)),
    ("PLUME_T", lambda: plume(1.0, 1)), ("WINGMARK", lambda: wingmark(1.9)), ("SURGE0", lambda: surge(0)), ("SURGE1", lambda: surge(1)),
    ("SHIMMER0", lambda: shimmer(0)), ("SHIMMER1", lambda: shimmer(2)), ("COAL0", lambda: coal(0)), ("COAL1", lambda: coal(1)),
    ("CINDER", lambda: cinder(0)), ("CINDER_S", lambda: cinder(1)), ("GUST0", lambda: gust(0)), ("GUST1", lambda: gust(1)),
    ("CHEV", lambda: chevron(1.0)), ("WINGBEAT", wingbeat), ("BOW0", lambda: bow(0)), ("BOW1", lambda: bow(1)),
    ("FLAME0", lambda: flame(0)), ("FLAME1", lambda: flame(1)), ("RAY", ray), ("SMOKE0", lambda: smoke(0)),
    ("SMOKE1", lambda: smoke(1)), ("SMOKE2", lambda: smoke(2)), ("SPARK", spark), ("PLUME_S", lambda: plume(0.6, 0)), ("MOTE", mote),
]
SPRITES = list(brock.SPRITES) + NEW

# --- folha colorida ---

WHITE = (255, 255, 255)
MINT_D = (8, 74, 62)
MINT = (54, 214, 150)
MINT_L = (190, 255, 214)
SAFE_INK = (4, 28, 30)
ASH = (206, 204, 210)
ASH_D = (132, 128, 142)
ROCK = (74, 60, 66)
ROCK_L = (150, 128, 122)
NIGHT = (14, 20, 34)


def emblem(s, m, kind, dim):
    """O abrigo no miolo do escudo: `ash` = montinho de cinza; `shade` = coluna com a sombra deitada."""
    if kind == "ash":
        q = s.poly([(8, 21), (11, 17), (14, 15.5), (16, 12), (19, 15), (22, 17), (24, 21)]) & m
        s.fill(q, ASH if not dim else WHITE)
        s.fill({p for p in q if (p[0], p[1] + 1) not in q or p[0] > 18 and (p[0] + p[1]) % 2 == 0}, ASH_D)
        s.fill({(12, 10), (20, 9), (16, 8)} & m, ASH)
    else:
        s.fill({q for q in m if q[1] > 14}, MINT)
        s.fill(s.poly([(14, 16), (26, 20), (26, 25), (11, 21)]) & m, NIGHT)
        s.fill(s.poly([(11, 8), (16, 7), (17, 20), (10, 20)]) & m, ROCK_L)
        s.fill(s.poly([(14, 8), (16, 7), (17, 20), (14, 20)]) & m, ROCK)


def shield(kind, state):
    s = Sign()
    m = s.poly([(16, 3), (26, 6.4), (26, 15), (23.4, 21.6), (16, 28.4), (8.6, 21.6), (6, 15), (6, 6.4)])
    s.fill(m, MINT_L if state < 2 else WHITE)
    inner = {q for q in m if all((q[0] + dx, q[1] + dy) in m for dx in (-2, 0, 2) for dy in (-2, 0, 2))}
    s.fill(inner, MINT_D if state < 2 else MINT)
    if state < 2:
        emblem(s, inner, kind, state == 1)
    else:
        s.fill(s.path([(11, 15), (15, 19), (21, 10)], 1) & m, SAFE_INK)
    s.outline(SAFE_INK)
    return s


def safe_arrow(i):
    s = Sign()
    a = math.tau * i / 16.0
    for off, col in ((-4.0, MINT), (4.0, MINT_L)):
        s.fill(s.poly(rot([(off + 6, 0), (off - 2, -8), (off - 6, -8), (off + 1.5, 0), (off - 6, 8), (off - 2, 8)], a)), col)
    s.outline(SAFE_INK)
    return s


def edge_arrow(i, kind):
    """Abrigo fora da tela: o emblema dele numa placa com a ponta no rumo."""
    s = Sign()
    a = math.tau * i / 16.0
    s.fill(s.poly(rot([(15, 0), (5, -9.4), (5, 9.4)], a)), MINT_L)
    s.fill(s.disc(16, 16, 10.2), MINT)
    d = s.disc(16, 16, 8.6)
    s.fill(d, MINT_D)
    emblem(s, d, kind, True)
    s.outline(SAFE_INK)
    return s


SIGNS = [("ASH", lambda: shield("ash", 0)), ("ASH", lambda: shield("ash", 1)), ("SHADE", lambda: shield("shade", 0)), ("SHADE", lambda: shield("shade", 1)),
         ("SAFE", lambda: shield("ash", 2)), ("PAD", lambda: Sign()), ("PAD", lambda: Sign()), ("PAD", lambda: Sign())]
SIGNS += [("ARROW", lambda i=i: safe_arrow(i)) for i in range(16)]
SIGNS += [("EDGE_ASH", lambda i=i: edge_arrow(i, "ash")) for i in range(16)]
SIGNS += [("EDGE_SHADE", lambda i=i: edge_arrow(i, "shade")) for i in range(16)]

# --- o sol ---

SUN_CELL = 200
SUN_SIZES = (24, 32, 40, 48, 56)
SUN_FRAMES = 4
SUN_INK = (52, 10, 34)
SUN_RED = (196, 44, 40)
SUN_ORANGE = (246, 122, 40)
SUN_GOLD = (255, 196, 62)
SUN_PALE = (255, 236, 138)
SUN_CORE = (255, 253, 222)


def h2(x, y, s):
    v = math.sin(x * 127.1 + y * 311.7 + s * 74.7) * 43758.5453
    return v - math.floor(v)


def sun(rad, frame):
    """Sol heráldico, o mesmo do disco de cobre do terraço, vivo: oito raios retos e oito ondulados em volta do disco de
    grãos, com o anel gravado e o miolo branco. Os raios ondulados balançam e os grãos trocam de lugar."""
    n = SUN_CELL
    img = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    px = img.load()
    c = n / 2.0
    grid = {}
    cs = 7.0
    def cell(ix, iy):
        key = (ix, iy)
        if key not in grid:
            j = frame * math.tau / SUN_FRAMES
            grid[key] = ((ix + 0.5 + 0.3 * math.cos(j + h2(ix, iy, 1) * 6.28)) * cs, (iy + 0.5 + 0.3 * math.sin(j + h2(ix, iy, 2) * 6.28)) * cs, h2(ix, iy, 3))
        return grid[key]
    mask = {}
    for y in range(n):
        for x in range(n):
            dx, dy = x + 0.5 - c, y + 0.5 - c
            r = math.hypot(dx, dy)
            if r <= rad:
                q = r / rad
                gx, gy = dx / cs, dy / cs
                ds = []
                for iy in range(int(math.floor(gy)) - 1, int(math.floor(gy)) + 2):
                    for ix in range(int(math.floor(gx)) - 1, int(math.floor(gx)) + 2):
                        a, b, v = cell(ix, iy)
                        ds.append((math.hypot(dx - a, dy - b), v))
                ds.sort()
                edge = ds[1][0] - ds[0][0] < 1.3
                tone = 1.0 - q * 0.62 + (ds[0][1] - 0.5) * 0.22
                ring = 0.60 < q < 0.60 + 2.2 / rad
                col = SUN_CORE if tone > 0.8 else (SUN_PALE if tone > 0.62 else (SUN_GOLD if tone > 0.46 else SUN_ORANGE))
                if edge and q > 0.3:
                    col = {SUN_CORE: SUN_PALE, SUN_PALE: SUN_GOLD, SUN_GOLD: SUN_ORANGE, SUN_ORANGE: SUN_RED}[col]
                if ring:
                    col = SUN_RED
                if r > rad - 2.4:
                    col = SUN_RED if dy > -rad * 0.3 else SUN_ORANGE
                mask[(x, y)] = col
            else:
                a = math.atan2(dy, dx)
                k = round(a / (math.tau / 16.0))
                straight = k % 2 == 0
                t = (r - rad) / (rad * (0.66 if straight else 0.54))
                if t > 1.0 or r < rad + 2.0:
                    continue
                off = (a - k * math.tau / 16.0) * r
                if not straight:
                    off += math.sin(t * 5.4 + frame * math.tau / SUN_FRAMES) * rad * 0.055 * (0.35 + t)
                w = rad * (0.155 if straight else 0.13) * (1.0 - t) ** (0.9 if straight else 0.7)
                if abs(off) < w + 0.35:
                    if straight:
                        col = SUN_PALE if off < 0 else SUN_GOLD
                        if t > 0.72:
                            col = SUN_ORANGE
                    else:
                        col = SUN_GOLD if abs(off) < w * 0.45 and t < 0.6 else SUN_ORANGE
                        if t > 0.75:
                            col = SUN_RED
                    mask[(x, y)] = col
    for (x, y), col in mask.items():
        px[x, y] = col + (255,)
    for (x, y) in mask:
        for ex, ey in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            q = (x + ex, y + ey)
            if q not in mask and 0 <= q[0] < n and 0 <= q[1] < n:
                px[q] = SUN_INK + (255,)
    return img


def main():
    root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "vfx")
    rows = (len(SPRITES) + COLS - 1) // COLS
    img = Image.new("RGBA", (C * COLS, C * rows), (0, 0, 0, 0))
    pal = {
        "fire": {O: (41, 8, 18), S: (204, 51, 26), M: (255, 148, 36), L: (255, 219, 97), W: (255, 255, 219), A: (255, 135, 184)},
        "wind": {O: (15, 23, 41), S: (102, 140, 173), M: (178, 214, 230), L: (230, 247, 255), W: (255, 255, 255), A: (92, 214, 235)},
        "coal": {O: (13, 8, 13), S: (36, 26, 33), M: (64, 48, 56), L: (107, 84, 92), W: (255, 242, 178), A: (255, 140, 38)},
        "surge": {O: (38, 5, 23), S: (140, 15, 66), M: (230, 66, 82), L: (255, 184, 102), W: (255, 250, 214), A: (255, 128, 178)},
        "smoke": {O: (18, 13, 20), S: (51, 43, 54), M: (82, 71, 84), L: (117, 107, 120), W: (153, 143, 153), A: (153, 143, 153)},
    }
    def ramp_of(name):
        for key, r in (("BLADE", "wind"), ("CUT", "wind"), ("GUST", "wind"), ("CHEV", "wind"), ("WINGBEAT", "wind"), ("COAL", "coal"), ("CINDER", "coal"), ("SURGE", "surge"),
                       ("SHIMMER", "surge"), ("SMOKE", "smoke"), ("WINGMARK", "coal"), ("BOW", "wind")):
            if name.startswith(key):
                return pal[r]
        return pal["fire"]
    pre = Image.new("RGBA", img.size, (52, 42, 46, 255))
    for i, (name, fn) in enumerate(SPRITES):
        g = fn().g
        ramp = ramp_of(name)
        for y in range(C):
            for x in range(C):
                if g[y][x]:
                    at = ((i % COLS) * C + x, (i // COLS) * C + y)
                    img.putpixel(at, (g[y][x] * 16, 0, 0, 255))
                    pre.putpixel(at, ramp.get(g[y][x], WHITE) + (255,))
    img.save(os.path.join(root, "pyre_motifs.png"))
    sg = Image.new("RGBA", (N * 8, N * ((len(SIGNS) + 7) // 8)), (0, 0, 0, 0))
    for i, (_n, fn) in enumerate(SIGNS):
        for (x, y), col in fn().p.items():
            sg.putpixel(((i % 8) * N + x, (i // 8) * N + y), col + (255,))
    sg.save(os.path.join(root, "pyre_signs.png"))
    sheet = Image.new("RGBA", (SUN_CELL * len(SUN_SIZES), SUN_CELL * SUN_FRAMES), (0, 0, 0, 0))
    for i, r in enumerate(SUN_SIZES):
        for f in range(SUN_FRAMES):
            sheet.paste(sun(r, f), (i * SUN_CELL, f * SUN_CELL))
    sheet.save(os.path.join(root, "pyre_sun.png"))
    print("salvos", img.size, sg.size, sheet.size)
    if "--consts" in sys.argv:
        for i, (n, _f) in enumerate(NEW):
            print("const int PM_%s = %d;" % (n, i + len(brock.SPRITES)))
        seen = set()
        for i, (n, _f) in enumerate(SIGNS):
            if n not in seen:
                print("S_%s := %d" % (n, i))
                seen.add(n)
    if "--preview" in sys.argv:
        out = sys.argv[sys.argv.index("--preview") + 1]
        top = (len(brock.SPRITES) // COLS) * C
        pre.crop((0, top, pre.width, pre.height)).resize((pre.width * 3, (pre.height - top) * 3), Image.NEAREST).save(os.path.join(out, "motifs.png"))
        bg = Image.new("RGBA", sg.size, (52, 42, 46, 255))
        bg.alpha_composite(sg)
        bg.resize((sg.width * 3, sg.height * 3), Image.NEAREST).save(os.path.join(out, "signs.png"))
        bg = Image.new("RGBA", (SUN_CELL * 5, SUN_CELL * 2), (52, 42, 46, 255))
        bg.alpha_composite(sheet.crop((0, 0, SUN_CELL * 5, SUN_CELL * 2)))
        bg.resize((bg.width * 2, bg.height * 2), Image.NEAREST).save(os.path.join(out, "sun.png"))


if __name__ == "__main__":
    main()
