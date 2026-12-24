#!/usr/bin/env python3
"""Pixel art dos golpes do Articuno, final das Ilhas Espuma (plano docs/plans/2026-12-22-kanto-mapas-secretos.md, S3g).

Gera três arquivos:
- assets/vfx/frost_motifs.png: atlas de ÍNDICES no formato dos da Liga (tools/make_elite_bruno_motifs.py: células de 64×64
  pixels de arte, 8 por linha, índice × 16 no vermelho). As primeiras 44 células são as do Brock (estrela de impacto,
  poeira, cratera); depois vêm as FM_* de shaders/frost_moves_common.gdshaderinc.
- assets/vfx/frost_signs.png: folha em COR, células de 32×32, 8 por linha, para o que o scripts/frost_moves_art.gd desenha
  reto na grade: escudo d'água, setas do abrigo, gota de borda, dentes de gelo da junta, batida, estrelas de tontura.
- assets/vfx/frost_fern.png: ladrilho de 256×256 da geada do Zero Absoluto. R = quando o pixel congela (0 primeiro), G =
  tom (0 fundo da placa, 1 placa, 2 haste, 3 fio claro) × 64. As folhas crescem da haste para as pontas; as placas fecham depois.

Uso: python3 tools/make_frost_motifs.py [--preview pasta] [--consts]; depois godot --headless --path . --import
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


# --- atlas de índices (apontam para +x) ---

def facets(c, tip, back, up, down, ridge=0.5):
    """Lasca de gelo facetada: quatro planos que se encontram na aresta do meio (luz em cima, sombra embaixo)."""
    mid = (back[0] + (tip[0] - back[0]) * ridge, tip[1])
    m = c.poly([tip, up, back, down])
    c.fill(m, M)
    c.fill(c.poly([tip, up, mid]) & m, L)
    c.fill(c.poly([up, back, mid]) & m, W)
    c.fill(c.poly([tip, down, mid]) & m, S)
    c.outline(m)
    return m


def crest(frame):
    """Crista de neve que corre: onda deitada de través (enche a faixa de 60 px), com a testa em garras que se dobram para
    a frente e a cauda desfiada para trás."""
    c = Cell()
    body = set()
    fingers = 6
    for y in range(3, 61):
        v = (y - 32) / 29.0
        front = 44 - 17 * v * v
        ph = ((y - 3 + frame * 5) % 58) / 58.0 * fingers
        f = ph % 1.0
        claw = 11.0 * (1.0 - f) ** 1.6 if f > 0.12 else 11.0 * f / 0.12
        back = 25 - 20 * v * v + 5 * math.sin(y * 1.3 + frame)
        x0, x1 = int(back), int(front + claw)
        for x in range(max(1, x0), min(62, x1 + 1)):
            body.add((x, y))
            d = x1 - x
            c.raw(x, y, W if d < 3 or (f < 0.3 and d < 8) else (L if d < 11 else (M if d < 18 else S)))
        # rasgos da cauda
        if y % 5 == (frame * 2) % 5:
            for x in range(max(1, x0 - 9), max(1, x0)):
                c.raw(x, y, L)
                body.add((x, y))
    c.outline(body)
    return c


def splinter(k):
    c = Cell(k)
    facets(c, (25, 16), (8, 16), (13, 13.2), (12, 18.6), 0.3)
    return c


def spear(cracked):
    """Lança de gelo: ponta comprida de quatro faces, colar de cristais e haste que afina atrás (60 × 20 px de arte)."""
    c = Cell(1.95)
    shaft = c.poly([(16, 14.0), (3.0, 14.8), (0.8, 16), (3.0, 17.2), (16, 18.0)])
    c.fill(shaft, M)
    for (x, y) in shaft:
        if y < 31:
            c.raw(x, y, W)
        elif y > 33:
            c.raw(x, y, S)
    c.outline(shaft)
    for s in (-1, 1): # colar
        q = c.poly([(17, 16 + s * 1.0), (10.5, 16 + s * 4.9), (13.2, 16 + s * 1.2)])
        c.fill(q, L if s < 0 else S)
        c.outline(q)
    head = facets(c, (31.6, 16), (12.5, 16), (18.5, 11.2), (18.5, 20.8), 0.42)
    c.line(20, 14.2, 28, 15.4, W, head)
    if cracked:
        for p in ([(27, 16), (24, 14), (22, 16.4), (19, 13.4)], [(24, 14), (23, 12.6)], [(22, 16.4), (20, 19)], [(9, 14), (10, 16), (8.6, 18)]):
            for (x0, y0), (x1, y1) in zip(p, p[1:]):
                c.line(x0, y0, x1, y1, O, head | shaft)
    return c


def bird(k, flap):
    """O Articuno visto de cima, voando para +x: asas largas e arqueadas de pontas em penas, crista e a cauda em duas fitas
    longas que ondulam (a silhueta que ninguém mais tem)."""
    c = Cell(k)
    m = c.ellipse(20, 16, 5.0, 2.1) | c.ellipse(25, 16, 2.4, 1.7) | c.poly([(26.6, 15), (30, 16), (26.6, 17)])
    tip = -2.5 if flap else 0.0
    for s in (-1, 1):
        y = lambda v: 16 + s * v  # noqa: E731
        m |= c.poly([(23.5, y(1)), (24.5, y(5)), (22.5, y(10)), (17 + tip, y(15.4)), (17.5 + tip, y(12.6)), (14 + tip, y(13.2)),
                     (15.5, y(10.2)), (12.5, y(9.6)), (15.5, y(7)), (13.5, y(5)), (17, y(1))])
        prev = None
        for i in range(12):
            x = 16 - i * 1.35
            yy = y(0.8 + 1.7 * math.sin(i * 0.62 + (0.8 if flap else 0.0)) + i * 0.16)
            if prev:
                m |= c.thick(prev[0], prev[1], x, yy, 0.85 if i < 9 else 0.5)
            prev = (x, yy)
    c.fill(m, M)
    for (x, y) in m:
        if (x + 1, y) not in m:
            c.raw(x, y, L)
        elif (x - 1, y) not in m:
            c.raw(x, y, S)
    c.outline(m)
    return c


def feather(k, turn):
    """Pena azul: vexilo cheio com a raque clara e dois cortes."""
    c = Cell(k)
    pts = [(28, 16), (23, 12.4), (15, 11.6), (8, 14), (8, 18), (15, 20.4), (23, 19.6)]
    if turn:
        pts = [(28, 15), (22, 13.4), (15, 13.6), (8, 15), (8, 17.4), (15, 18.2), (23, 17.2)]
    m = c.poly(pts)
    c.fill(m, M)
    for (x, y) in m:
        if y < 31:
            c.raw(x, y, L)
        elif y > 35:
            c.raw(x, y, S)
    for x0 in (11, 18):
        c.line(x0 + 2, 17, x0, 20, O, m)
        c.line(x0 + 4, 15, x0 + 2, 12, O, m)
    shaft = c.thick(3, 16.2, 25, 15.9, 0.4)
    c.fill(shaft, W)
    c.outline(m | shaft)
    return c


def talon(k):
    """Garra de gelo: dedo fino de dois nós e a unha comprida e curva que crava (aponta para +x, curva para +y)."""
    c = Cell(k)
    toe = c.poly([(2, 14.2), (7, 13.4), (9, 12.6), (12, 13.4), (16, 12.2), (19, 13), (19, 17.6), (15, 18.6), (11, 17.6), (8, 18.6), (2, 17.8)])
    c.fill(toe, M)
    c.fill(c.poly([(2, 14), (9, 12), (12, 13), (16, 12), (19, 13), (19, 14.6), (2, 15.6)]) & toe, L)
    for (x, y) in toe:
        if (x, y + 1) not in toe or (x, y + 2) not in toe:
            c.raw(x, y, S)
    c.line(10.6, 12, 10.6, 19, O, toe)
    c.outline(toe)
    claw = c.poly([(17, 12.6), (21, 11.2), (26, 12.0), (30, 15.6), (31.8, 21.6), (27.4, 17.6), (22.6, 16.4), (18, 17.8)])
    c.fill(claw, M)
    c.fill(c.poly([(17, 12), (21, 10.6), (26, 11.4), (30.4, 16), (25, 14.2), (18, 15)]) & claw, W)
    c.fill(c.poly([(18, 18.4), (22.6, 15.4), (27.4, 16.6), (31.8, 22), (27, 18.6)]) & claw, S)
    c.outline(claw)
    return c


def ridge(v):
    """Bloco da crista de pressão: três cristais que rompem o chão e se inclinam para fora (+x)."""
    c = Cell(1.0)
    k = [(0, 1.0), (1, 0.82)][v][1]
    sets = [((27, 8.5), (7, 11), 3.6), ((26, 24), (8, 21), 3.4), ((34, 16.5), (4, 16), 5.2)]
    if v:
        sets = [((29, 23), (7, 21), 4.0), ((25, 7), (8, 11), 3.2), ((31, 14), (5, 16), 4.6)]
    for tip, back, w in sets:
        bx, by = back
        tx, ty = tip[0] * (0.92 + 0.08 * k), tip[1]
        d = math.hypot(tx - bx, ty - by)
        ux, uy = (tx - bx) / d, (ty - by) / d
        mx, my = bx + ux * d * 0.55, by + uy * d * 0.55
        up = (mx + uy * w, my - ux * w)
        dn = (mx - uy * w, my + ux * w)
        q = c.poly([(tx, ty), up, (bx + uy * w * 0.8, by - ux * w * 0.8), (bx - uy * w * 0.8, by + ux * w * 0.8), dn])
        c.fill(q, M)
        c.fill(c.poly([(tx, ty), up, (bx + uy * w * 0.8, by - ux * w * 0.8), (bx, by)]) & q, L)
        c.fill(c.poly([(tx, ty), up, (mx, my)]) & q, W)
        c.fill(c.poly([(tx, ty), dn, (bx - uy * w * 0.8, by + ux * w * 0.8), (bx + ux * d * 0.3, by + uy * d * 0.3)]) & q, S)
        c.outline(q)
    return c


def hailstone(v):
    """Pedra de granizo: bola irregular de camadas de gelo, com caroços e o miolo leitoso em anel."""
    c = Cell(1.0)
    rnd = random.Random(5 + v)
    pts = []
    for i in range(13):
        a = math.tau * i / 13 + v * 0.5
        r = 15.5 + rnd.uniform(-1.8, 2.4)
        pts.append((16 + math.cos(a) * r, 16 + math.sin(a) * r))
    m = c.poly(pts)
    c.shade(m, -0.42, 0.3)
    for i in range(7):
        a = rnd.uniform(0, math.tau)
        r = rnd.uniform(5, 11)
        q = c.ellipse(16 + math.cos(a) * r, 16 + math.sin(a) * r, 2.6, 2.2) & m
        for (x, y) in q:
            c.raw(x, y, L if (x, y - 1) in q else W)
            if (x, y + 1) not in q:
                c.raw(x, y, S)
    ring = (c.ellipse(16, 16, 6.4, 5.8) - c.ellipse(16, 16, 5.0, 4.4)) & m
    c.fill(ring, W)
    c.fill(c.ellipse(10.5, 9, 3.0, 1.8) & m, W)
    c.outline(m)
    return c


def chunk(v):
    c = Cell(0.9 if v else 1.25)
    m = c.poly([[(11, 13), (17, 10), (22, 14), (20, 20), (13, 21)], [(10, 15), (16, 11), (22, 17), (15, 21)]][v])
    c.fill(m, M)
    c.fill(c.poly([[(11, 13), (17, 10), (22, 14), (16, 15.5)], [(10, 15), (16, 11), (22, 17), (15, 16)]][v]) & m, W)
    c.fill(c.poly([[(16, 15.5), (22, 14), (20, 20)], [(15, 16), (22, 17), (15, 21)]][v]) & m, S)
    c.outline(m)
    return c


def flake(k, arms):
    """Floco de seis braços com ramos."""
    c = Cell(k)
    m = set()
    for i in range(6):
        a = math.tau * i / 6 + math.pi / 6
        ca, sa = math.cos(a), math.sin(a)
        p = lambda t, n: (16 + ca * t - sa * n, 16 + sa * t + ca * n)  # noqa: E731
        m |= c.thick(16, 16, *p(13, 0), 0.6)
        if arms:
            for t, n in ((5.5, 3.2), (9, 2.8)):
                for s in (-1, 1):
                    m |= c.thick(*p(t, 0), *p(t + n * 0.7, s * n), 0.45)
    c.fill(m, W)
    c.outline(m)
    return c


def dent():
    """Marca do granizo: cova rasa com beira de geada e rachas curtas."""
    c = Cell(1.0)
    m = c.ellipse(16, 16, 12, 8)
    c.fill(m, S)
    c.fill(c.ellipse(16, 17.4, 9.6, 5.6), O)
    for i in range(9):
        a = math.tau * i / 9 + 0.2
        r = 15 + (i * 5) % 7
        c.line(16 + math.cos(a) * 12, 16 + math.sin(a) * 8, 16 + math.cos(a + 0.12) * r, 16 + math.sin(a + 0.12) * r * 0.72, L if i % 2 else W)
    for (x, y) in m:
        if (x, y - 1) not in m:
            c.raw(x, y, L)
        if (x, y + 1) not in m:
            c.raw(x, y, W)
    return c


def wedge():
    """Proa de gelo da investida: o V de lascas que o peito do Articuno levanta ao rasgar o chão (enche a pista)."""
    c = Cell(1.0)
    for i in (4, 3, 2, 1):
        for s in (-1, 1):
            y0 = 32 + s * i * 5.6
            x0 = 46 - i * 6.2
            ang = s * (0.35 + 0.16 * i)
            ln, w = 15.0 + (i % 2) * 4, 2.9
            ca, sa = math.cos(ang), math.sin(ang)
            q = lambda t, n: ((x0 + ca * t - sa * n - 32) + 16, (y0 + sa * t + ca * n - 32) + 16)  # noqa: E731
            m = c.poly([q(ln * 0.62, 0), q(-2, -w), q(-ln * 0.5, 0), q(-2, w)])
            c.fill(m, L if s < 0 else M)
            c.fill(c.poly([q(ln * 0.62, 0), q(-2, -w), q(-3, 0)]) & m, W)
            c.fill(c.poly([q(ln * 0.62, 0), q(-2, w), q(-3, 0)]) & m, S if s > 0 else M)
            c.outline(m)
    facets(c, (31, 16), (9, 16), (18, 11.5), (18, 20.5), 0.4)
    return c


NEW = [
    ("CREST0", lambda: crest(0)), ("CREST1", lambda: crest(1)), ("SPLINT", lambda: splinter(0.9)), ("SPLINT_S", lambda: splinter(0.55)),
    ("SPEAR", lambda: spear(False)), ("SPEAR_X", lambda: spear(True)), ("BIRD0", lambda: bird(1.35, 0)), ("BIRD1", lambda: bird(1.35, 1)),
    ("BIRD_L0", lambda: bird(1.95, 0)), ("BIRD_L1", lambda: bird(1.95, 1)), ("FEATHER", lambda: feather(1.0, 0)), ("FEATHER1", lambda: feather(1.0, 1)),
    ("TALON", lambda: talon(1.24)), ("RIDGE0", lambda: ridge(0)), ("RIDGE1", lambda: ridge(1)), ("HAIL0", lambda: hailstone(0)), ("HAIL1", lambda: hailstone(1)),
    ("CHUNK0", lambda: chunk(0)), ("CHUNK1", lambda: chunk(1)), ("FLAKE", lambda: flake(0.85, 1)), ("FLAKE_S", lambda: flake(0.36, 0)),
    ("DENT", dent), ("WEDGE", wedge),
]
SPRITES = list(brock.SPRITES) + NEW

# --- folha colorida ---

INK = (12, 24, 40)
ICE_D = (58, 110, 150)
ICE_M = (120, 184, 214)
ICE_L = (190, 232, 244)
WHITE = (255, 255, 255)
MINT_D = (8, 74, 62)
MINT = (54, 214, 150)
MINT_L = (190, 255, 214)
SEA_D = (10, 40, 56)
SEA = (30, 104, 118)
FOAM = (226, 250, 244)
GOLD = (255, 204, 58)
PALE = (255, 246, 176)
EMBER = (240, 92, 34)
ROCK = (74, 68, 82)
ROCK_L = (140, 132, 142)
SAFE_INK = (4, 28, 30)


def drop_pts(k, cx=16.0, cy=16.0):
    return [(cx + x * k, cy + y * k) for (x, y) in ((0, -7), (2.6, -2.2), (4.6, 1.6), (4.0, 4.8), (1.8, 6.6), (-1.8, 6.6), (-4.0, 4.8), (-4.6, 1.6), (-2.6, -2.2))]


def shield(kind):
    """Abrigo: escudo verde-menta com a gota d'água; 0 e 1 à espera, 2 com o jogador dentro (claro, com o visto)."""
    s = Sign()
    m = s.poly([(16, 3), (26, 6.4), (26, 15), (23.4, 21.6), (16, 28.4), (8.6, 21.6), (6, 15), (6, 6.4)])
    s.fill(m, MINT_L if kind < 2 else WHITE)
    inner = {q for q in m if all((q[0] + dx, q[1] + dy) in m for dx in (-2, 0, 2) for dy in (-2, 0, 2))}
    s.fill(inner, SEA_D if kind < 2 else MINT)
    if kind < 2:
        s.fill(s.poly(drop_pts(1.05, 16, 15)) & m, MINT if kind == 0 else MINT_L)
        s.fill(s.path([(14, 16), (15, 19)]), WHITE)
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


def pool_arrow(i):
    """Poça aberta fora da tela: a gota numa placa de água com a ponta no rumo dela."""
    s = Sign()
    a = math.tau * i / 16.0
    s.fill(s.poly(rot([(15, 0), (5, -9.4), (5, 9.4)], a)), MINT_L)
    s.fill(s.disc(16, 16, 10.2), MINT)
    s.fill(s.disc(16, 16, 8.6), SEA_D)
    s.fill(s.poly(drop_pts(0.95)), FOAM)
    s.fill(s.poly(drop_pts(0.95)) & {(x, y) for x in range(16, 32) for y in range(32)}, MINT)
    s.outline(SAFE_INK)
    return s


def tooth(v, h):
    """Blocos de gelo que rompem a junta, os mesmos da muralha (topo cortado de través, face clara e face de sombra), em
    quatro alturas `h`; 0 é só a racha que cospe geada. Base na linha 25, com as lajes de basalto levantadas."""
    s = Sign()
    H = [0, 5, 11, 18][h]
    sets = [[(4, 9, 0.62, 2), (19, 10, 0.72, -3), (10, 12, 1.0, 3)], [(3, 10, 0.8, -3), (20, 8, 0.56, 2), (11, 11, 0.94, -2)]][v]
    for x0, w, k, cut in sets:
        t = H * k
        if t < 2:
            continue
        up = 25 - t
        m = s.poly([(x0, up - cut * 0.5), (x0 + w, up + cut * 0.5), (x0 + w + 0.6, 25), (x0 - 0.6, 25)])
        b = Sign()
        b.fill(m, ICE_M)
        b.fill({q for q in m if q[0] >= x0 + w * 0.62}, ICE_D)
        top = {q for q in m if q[1] < up + 3 + (q[0] - x0 - w * 0.5) / w * cut}
        b.fill(top, WHITE)
        b.fill({q for q in top if q[0] >= x0 + w * 0.62}, ICE_L)
        b.outline(INK)
        s.p.update(b.p)
    slab = s.poly([(3, 25), (12, 23.6), (15, 27), (5, 28.6)]) | s.poly([(18, 26.6), (28, 24), (30, 27), (20, 29)])
    if h:
        s.fill(slab, ROCK)
        s.fill({q for q in slab if (q[0], q[1] - 1) not in slab}, ROCK_L)
        s.outline(INK)
    else:
        s.fill(s.path([(4, 25), (9, 23), (14, 26), (20, 23), (27, 25)]), WHITE)
        s.fill(s.path([(4, 26), (9, 24), (14, 27), (20, 24), (27, 26)]), INK)
    return s


def burst(f):
    """Batida na muralha: estrela de gelo, coroa de lascas e o anel que se parte."""
    s = Sign()
    if f < 2:
        pts = []
        for i in range(18):
            r = (15.4 if f else 13.0) if i % 2 == 0 else (7.0 if f else 5.2)
            if i % 4 == 2:
                r *= 0.74
            pts.append((16 + math.cos(math.tau * i / 18 + 0.2) * r, 16 + math.sin(math.tau * i / 18 + 0.2) * r))
        s.fill(s.poly(pts), ICE_L if f else WHITE)
        s.fill(s.disc(16, 16, 5.4), GOLD if f else PALE)
    else:
        for i in range(9):
            a = math.tau * i / 9 + 0.3
            r0 = 9.0 if f == 2 else 12.0
            e = 5 if f == 2 else 3
            s.fill(s.path([(16 + math.cos(a) * r0, 16 + math.sin(a) * r0), (16 + math.cos(a) * (r0 + e), 16 + math.sin(a) * (r0 + e))]), WHITE if f == 2 else ICE_M)
    s.outline(INK)
    return s


def dizzy(f):
    """Estrela da tontura: de frente e de lado."""
    s = Sign()
    pts = []
    for i in range(10):
        r = 7.5 if i % 2 == 0 else 3.2
        a = math.tau * i / 10 - math.pi / 2
        pts.append((16 + math.cos(a) * r * (0.5 if f else 1.0), 16 + math.sin(a) * r))
    m = s.poly(pts)
    s.fill(m, GOLD)
    s.fill({q for q in m if q[1] < 15}, PALE)
    s.outline((74, 40, 6))
    return s


def chip(i):
    s = Sign()
    m = s.poly([(16 + x, 16 + y) for (x, y) in [[(-7, -1), (-1, -6), (7, -2), (4, 5), (-4, 5)], [(-5, -3), (5, -2), (1, 5)]][i]])
    s.fill(m, ICE_M)
    s.fill({q for q in m if q[1] < 15 and q[0] < 18}, WHITE)
    s.fill({q for q in m if (q[0], q[1] + 1) not in m or (q[0], q[1] + 2) not in m}, ICE_D)
    s.outline(INK)
    return s


SIGNS = ([("SHIELD", lambda i=i: shield(i)) for i in range(3)] + [("DIZZY", lambda i=i: dizzy(i)) for i in range(2)]
         + [("CHIP", lambda i=i: chip(i)) for i in range(2)] + [("SPARE", Sign)]
         + [("SAFE", lambda i=i: safe_arrow(i)) for i in range(16)] + [("POOL", lambda i=i: pool_arrow(i)) for i in range(16)]
         + [("TOOTH", lambda i=i: tooth(i // 4, i % 4)) for i in range(8)] + [("BURST", lambda i=i: burst(i)) for i in range(4)])


# --- ladrilho da geada ---

T = 256


def fern_tile():
    rnd = random.Random(11)
    thr = [[1.0] * T for _ in range(T)]
    tone = [[1] * T for _ in range(T)]
    # focos de tamanhos bem diferentes, afastados: o olho não acha a repetição
    seeds, size = [], []
    for want in [40, 38, 34, 30, 28, 26, 24, 22, 20, 18, 17, 16, 15, 14, 13, 12, 11, 10, 10, 9, 9, 8, 8, 8]:
        for _try in range(400):
            q = (rnd.randrange(T), rnd.randrange(T))
            if all(math.hypot(min(abs(q[0] - p[0]), T - abs(q[0] - p[0])), min(abs(q[1] - p[1]), T - abs(q[1] - p[1]))) > (want + r) * 0.78 + 3 for p, r in zip(seeds, size)):
                seeds.append(q)
                size.append(want)
                break
    # vãos grandes ganham um foco miúdo: nenhuma placa fica longe da haste
    for _k in range(10):
        far = max(((x, y) for x in range(0, T, 4) for y in range(0, T, 4)), key=lambda q: min(
            math.hypot(min(abs(q[0] - p[0]), T - abs(q[0] - p[0])), min(abs(q[1] - p[1]), T - abs(q[1] - p[1]))) - r * 0.4 for p, r in zip(seeds, size)))
        seeds.append(far)
        size.append(9)
    # placas: fecham por último, da haste para a junta; a junta entre duas placas fica escura
    for y in range(T):
        for x in range(T):
            ds = []
            for (sx, sy) in seeds:
                dx = abs(x - sx)
                dy = abs(y - sy)
                ds.append(math.hypot(min(dx, T - dx), min(dy, T - dy)))
            ds.sort()
            thr[y][x] = min(0.99, 0.58 + ds[0] / 52.0 * 0.4)
            tone[y][x] = 0 if ds[1] - ds[0] < 1.6 else 1

    def dot(x, y, t, v):
        x, y = int(round(x)) % T, int(round(y)) % T
        if v == 3 or tone[y][x] < 2:
            tone[y][x] = v
        thr[y][x] = min(thr[y][x], t)

    def arm(x, y, a, ln, t0, deep):
        steps = int(ln)
        for i in range(steps):
            px, py = x + math.cos(a) * i, y + math.sin(a) * i
            t = t0 + i / 40.0 * 0.5
            dot(px, py, t, 3 if deep == 0 or i < ln * 0.5 else 2)
            if deep == 0:
                dot(px - math.sin(a), py + math.cos(a), t + 0.03, 2)
            if deep < 2 and i > 3 and i % (6 if deep == 0 else 4) == 0:
                sub = (ln - i) * (0.62 if deep == 0 else 0.5)
                for s in (-1, 1):
                    arm(px, py, a + s * math.pi / 3, sub, t + 0.02, deep + 1)

    for (sx, sy), ln in zip(seeds, size):
        r0 = rnd.uniform(0, math.pi / 3)
        for i in range(6):
            arm(sx, sy, r0 + math.tau * i / 6, ln * rnd.uniform(0.88, 1.08), 0.02, 0)
    img = Image.new("RGBA", (T, T))
    for y in range(T):
        for x in range(T):
            img.putpixel((x, y), (int(max(0.0, min(1.0, thr[y][x])) * 250), tone[y][x] * 64, 0, 255))
    return img


def main():
    root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "vfx")
    rows = (len(SPRITES) + COLS - 1) // COLS
    img = Image.new("RGBA", (C * COLS, C * rows), (0, 0, 0, 0))
    ramp = {0: None, O: INK, S: ICE_D, M: ICE_M, L: ICE_L, W: WHITE, A: GOLD, B: WHITE}
    pre = Image.new("RGBA", img.size, (70, 62, 68, 255))
    for i, (_n, fn) in enumerate(SPRITES):
        g = fn().g
        for y in range(C):
            for x in range(C):
                if g[y][x]:
                    at = ((i % COLS) * C + x, (i // COLS) * C + y)
                    img.putpixel(at, (g[y][x] * 16, 0, 0, 255))
                    pre.putpixel(at, ramp[g[y][x]] + (255,))
    img.save(os.path.join(root, "frost_motifs.png"))
    srows = (len(SIGNS) + 7) // 8
    sg = Image.new("RGBA", (N * 8, N * srows), (0, 0, 0, 0))
    for i, (_n, fn) in enumerate(SIGNS):
        for (x, y), col in fn().p.items():
            sg.putpixel(((i % 8) * N + x, (i // 8) * N + y), col + (255,))
    sg.save(os.path.join(root, "frost_signs.png"))
    fern = fern_tile()
    fern.save(os.path.join(root, "frost_fern.png"))
    print("salvos", img.size, sg.size, fern.size)
    if "--consts" in sys.argv:
        for i, (n, _f) in enumerate(NEW):
            print("const int FM_%s = %d;" % (n, i + len(brock.SPRITES)))
        seen = set()
        for i, (n, _f) in enumerate(SIGNS):
            if n not in seen:
                print("S_%s := %d" % (n, i))
                seen.add(n)
    if "--preview" in sys.argv:
        out = sys.argv[sys.argv.index("--preview") + 1]
        top = (len(brock.SPRITES) // COLS) * C
        pre.crop((0, top, pre.width, pre.height)).resize((pre.width * 3, (pre.height - top) * 3), Image.NEAREST).save(os.path.join(out, "motifs.png"))
        bg = Image.new("RGBA", sg.size, (70, 62, 68, 255))
        bg.alpha_composite(sg)
        bg.resize((sg.width * 4, sg.height * 4), Image.NEAREST).save(os.path.join(out, "signs.png"))
        strip = Image.new("RGB", (T * 4, T * 2), (70, 62, 68))
        for q, a in enumerate((0.3, 0.6, 0.85, 1.0)):
            for y in range(T * 2):
                for x in range(T):
                    r, g, _b, _a = fern.getpixel((x, y % T))
                    if r / 250.0 <= a:
                        col = [(58, 92, 122), (104, 150, 180), (170, 212, 228), (240, 252, 255)][g // 64]
                        strip.putpixel((q * T + x, y), col)
        strip.save(os.path.join(out, "fern.png"))


if __name__ == "__main__":
    main()
