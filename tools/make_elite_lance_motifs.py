#!/usr/bin/env python3
"""Atlas de motivos em pixel art dos golpes do Lance (plano docs/plans/2026-12-12-elite-quatro-ataques.md §21, método
do §17).

Gera dois arquivos:
- assets/vfx/elite_lance_motifs.png: células de 64×64 pixels de arte, 8 por linha, índice de cor × 16 no vermelho
  (0 vazio, 1 contorno, 2 sombra, 3 meio, 4 luz, 5 brilho, 6 acento A, 7 acento B), lido por
  shaders/elite_lance.gdshaderinc (la_put troca o índice pela rampa do golpe). Desenhos: as duas mandíbulas do Gyarados
  (a de cima com a crista e o olho, a de baixo creme), orbe de energia que carrega (2 tamanhos × 2 quadros), chama de
  dragão com cara (Fúria do Dragão), funil de tornado (3 quadros), nuvem de tempestade, raio grande (2 formas), faísca,
  ponta da cauda do Dragonair com as pérolas, respingo em coroa, gota, garras (3 talhos, 2 quadros), Aerodactyl visto de
  cima (silhueta da sombra, 2 tamanhos, e o mergulho colorido), pedras, pedra com runa (Poder Ancestral), meteoro com
  cauda de fogo (2 quadros), estrelas de impacto, cratera, fumaça, o Dragonite voando (Velocidade Extrema), folha, pena,
  chama e o escudo rachado (dano fixo).
- assets/vfx/elite_lance_signs.png: células de 32×32 em cor de verdade, desenhadas pelo GymMon no corpo (sem shader):
  fumaça da Recarga e do sumiço (4 quadros; cinza claro, o GymMon tinge), espiral tonta do cambaleio (2 quadros),
  chama azul da Dança do Dragão (2 quadros), asa do Aerodactyl (aberta e recolhida), garras do Ultraje (2 quadros) e,
  na última linha, a sombra elíptica de quem está no ar (4 tamanhos, células de 64 × 32).

Os desenhos apontam para +x; o shader gira. A classe Cell e algumas formas vêm de make_elite_bruno_motifs.py e
make_elite_agatha_motifs.py.
Uso: python3 tools/make_elite_lance_motifs.py [--preview arquivo.png] [--consts]
Depois: godot --headless --path . --import
"""
import math
import os
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_elite_bruno_motifs import (A, B, C, COLS, L, M, O, S, W, Cell, crater, dust, flame, pow_star,  # noqa: E402
                                     rock)
from make_elite_agatha_motifs import drop, shield, sign_shadow, splat  # noqa: E402


def top_light(c, m, v=W):
    """Brilho na borda de cima da máscara."""
    for (x, y) in m:
        if (x, y - 1) not in m and (x, y - 2) not in m:
            c.raw(x, y, v)


def jaw(upper):
    """Meia mandíbula do Gyarados de lado, a dobradiça à esquerda e os dentes para +y (o shader gira e espelha). A de
    cima tem a crista e o olho; a de baixo é lisa (rampa creme)."""
    c = Cell(2.0)
    body = c.poly([(1, 9.5), (9, 7.5), (21, 7.5), (28, 9), (31, 12.5), (30.5, 15.5), (3, 16.5), (1, 14)])
    c.shade(body, -0.25, 0.35)
    gum = c.poly([(3, 14.6), (30.5, 13.6), (30.5, 15.5), (3, 16.5)]) & body
    c.fill(gum, A)
    if upper:
        crest = c.poly([(8, 8), (5, 1), (11, 5), (12, 0.5), (16, 5.5), (19, 2), (20, 8)])
        c.shade(crest, -0.2, 0.5)
        c.outline(crest)
        eye = c.ellipse(22.5, 10.6, 2.3, 1.7) & body
        c.fill(eye, B)
        c.fill(c.ellipse(23.0, 10.8, 0.8, 1.3) & body, O)
        c.line(19.5, 8.6, 25.5, 9.4, O, body)  # sobrancelha brava
        c.fill(c.ellipse(29.0, 11.2, 0.7, 0.5) & body, O)  # narina
    else:
        for x in (7, 12, 17, 22):
            c.line(x, 9.5, x + 1.5, 13, S, body)  # gomos da barriga
    c.outline(body)
    for (x, ln, w) in ((6.5, 4.0, 1.5), (11, 4.6, 1.6), (15.5, 4.2, 1.5), (20, 4.8, 1.6), (24.5, 5.4, 1.7), (28.6, 8.6, 2.0)):
        tooth = c.poly([(x - w, 15.6), (x + 0.3, 16.0 + ln), (x + w, 15.6)])
        c.fill(tooth, W)
        for (px, py) in tooth:
            if (px + 1, py) not in tooth:
                c.raw(px, py, L)
        c.outline(tooth)
    return c


def orb(frame, k):
    """Orbe de energia que carrega na boca: bola clara com raios que alternam."""
    c = Cell(k)
    rays = set()
    for i in range(8):
        a = math.tau * i / 8 + (math.pi / 8 if frame else 0.0)
        r = 14.5 if (i + frame) % 2 == 0 else 10.5
        px, py = -math.sin(a) * 1.5, math.cos(a) * 1.5
        rays |= c.poly([(16 + px * 2, 16 + py * 2), (16 + math.cos(a) * r, 16 + math.sin(a) * r), (16 - px * 2, 16 - py * 2)])
    c.fill(rays, A)
    ball = c.ellipse(16, 16, 7.2, 7.2)
    c.fill(ball, M)
    c.fill(c.ellipse(16, 16, 5.6, 5.6), L)
    c.fill(c.ellipse(15.4, 15.4, 3.4, 3.4), W)
    c.outline(ball | rays)
    return c


def rage(frame):
    """Fúria do Dragão: bola de fogo com cara de dragão (focinho, dois chifres de chama, olho) e cauda em línguas."""
    c = Cell(1.0)
    w = 1.6 if frame else -1.6
    head = c.ellipse(20.5, 16, 7.6, 6.6) | c.poly([(22, 10.5), (30.5, 14.2), (30.5, 17.8), (22, 21.5)])
    horns = c.poly([(18, 11), (10.5, 4 + w * 0.6), (22, 10)]) | c.poly([(18, 21), (10.5, 28 - w * 0.6), (22, 22)])
    tail = c.poly([(16, 10.5), (4, 9 + w), (10, 14), (0.5, 16 - w), (10, 18), (4, 23 + w), (16, 21.5)])
    m = head | horns | tail
    c.shade(m, -0.3, 0.3)
    core = c.ellipse(19.5, 16, 5.2, 4.2) | c.poly([(16, 13.2), (6, 16 - w * 0.4), (16, 18.8)])
    c.fill(core & m, A)
    c.fill(c.ellipse(21.5, 16.2, 3.0, 2.3) & m, B)
    c.put(25, 13, O)
    c.put(26, 13, O)
    c.put(26, 14, O)
    c.put(25, 12, W)
    c.line(26, 18.4, 30, 17, O, m)
    c.outline(m)
    return c


def funnel(frame):
    """Funil de tornado em pé (a base embaixo, no meio): faixas que ondulam e riscos diagonais que sobem girando."""
    c = Cell(2.0)
    m = set()
    cxs = {}
    for y in range(4, 61):
        t = (60 - y) / 56.0
        hw = 3.0 + 20.0 * (t ** 0.75)
        cx = 31.5 + math.sin(y * 0.3 + frame * 2.1) * (1.0 + 2.2 * t)
        cxs[y] = (cx, hw)
        for x in range(int(cx - hw), int(cx + hw) + 1):
            m.add((x, y))
    for (x, y) in m:
        cx, hw = cxs[y]
        u = (x - cx) / hw
        band = (x * 0.5 + y * 1.0 + frame * 3) % 9
        v = M
        if u > 0.45:
            v = S
        elif u < -0.35:
            v = L
        if band < 1.2:
            v = W if u < 0.3 else L
        elif band < 2.4 and u > -0.2:
            v = S
        c.raw(x, y, v)
    c.outline(m)
    for i in range(7):  # entulho girando
        a = i * 2.4 + frame * 1.3
        y = 12 + (i * 7) % 44
        cx, hw = cxs[y]
        x = int(cx + math.cos(a) * (hw + 4))
        for (dx, dy) in ((0, 0), (1, 0), (0, 1)):
            c.raw(x + dx, y + dy, A if i % 2 else B)
    return c


def cloud():
    """Nuvem de tempestade: escura, de fundo chato, com o topo claro."""
    c = Cell(2.0)
    m = (c.ellipse(8.5, 17.5, 6, 5) | c.ellipse(15.5, 13.5, 8, 7.5) | c.ellipse(23, 16.5, 7, 5.6)
         | c.ellipse(12, 20, 9.5, 4) | c.ellipse(21, 20.5, 8.5, 3.6))
    m = {(x, y) for (x, y) in m if y <= c.tx(22.5)}
    c.shade(m, -0.2, 0.45)
    top_light(c, m)
    for (x, y) in m:  # barriga escura
        if y >= c.tx(20.5) and (x + y) % 2 == 0:
            c.raw(x, y, S)
    c.outline(m)
    return c


def big_bolt(var):
    """Raio grande, de cima a baixo da célula: miolo branco, borda amarela, um ramo."""
    c = Cell(2.0)
    pts = [(18, 0), (12, 8), (19, 10.5), (11, 20), (17.5, 21.5), (14.5, 31.5)]
    if var:
        pts = [(14, 0), (20, 7), (13, 10), (20.5, 18), (14, 20.5), (17, 31.5)]
    glow = set()
    core = set()
    for (p, q) in zip(pts[:-1], pts[1:]):
        glow |= c.thick(p[0], p[1], q[0], q[1], 1.9)
        core |= c.thick(p[0], p[1], q[0], q[1], 0.8)
    bx, by = pts[1]
    sgn = -1 if not var else 1
    glow |= c.thick(bx, by, bx + sgn * 6, by + 6, 1.0)
    glow |= c.thick(bx + sgn * 6, by + 6, bx + sgn * 5, by + 10, 0.7)
    c.fill(glow, A)
    for (x, y) in glow:
        if (x + 1, y) not in glow:
            c.raw(x, y, M)
    c.fill(core, W)
    c.outline(glow)
    return c


def spark():
    """Faísca: raiozinho em ziguezague para +x."""
    c = Cell(1.0)
    pts = [(4, 16), (10, 12.5), (14.5, 19), (21, 13), (27.5, 16)]
    m = set()
    for (p, q) in zip(pts[:-1], pts[1:]):
        m |= c.thick(p[0], p[1], q[0], q[1], 1.1)
    c.fill(m, A)
    for (p, q) in zip(pts[:-1], pts[1:]):
        c.line(p[0], p[1], q[0], q[1], W)
    c.outline(m)
    return c


def tail_tip():
    """Ponta da cauda do Dragonair para +x: azul em cima, barriga branca, as duas pérolas azuis perto da ponta. A raiz
    (x = 0) tem a meia largura da faixa do shader (6 pixels)."""
    c = Cell(2.0)
    m = c.poly([(0, 12.9), (13, 13.2), (23, 14.4), (31.5, 16), (23, 17.6), (13, 18.8), (0, 19.1)])
    c.fill(m, M)
    for (x, y) in m:
        if y < c.tx(14.6):
            c.raw(x, y, L)
        elif y > c.tx(16.6):
            c.raw(x, y, A)
    c.outline(m)
    for y in range(C):  # sem contorno na raiz: emenda com a faixa (e4_limb)
        for x in range(0, 2):
            if c.g[y][x] == O and c.get(x + 1, y) != O:
                c.raw(x, y, 0)
    for (x, y, r) in ((14.5, 21.4, 2.9), (22.0, 20.0, 2.2)):
        p = c.ellipse(x, y, r, r)
        c.fill(p, B)
        c.fill(c.ellipse(x - r * 0.3, y - r * 0.35, r * 0.4, r * 0.4), W)
        c.outline(p)
    return c


def claws(frame):
    """Garras de dragão: três talhos em crescente, paralelos, para +x (0 fino, 1 cheio)."""
    c = Cell(2.0)
    w = 1.0 if frame == 0 else 2.1
    glow = set()
    core = set()
    for i in (-1, 0, 1):
        for s in range(40):
            t = s / 39.0
            x = 4 + 24 * t + i * 1.5
            y = 16 + i * 7.2 + (t - 0.5) * 7 - math.sin(math.pi * t) * 2.5
            r = math.sin(math.pi * t) ** 0.8 * w
            if r > 0.2:
                glow |= c.ellipse(x, y, r + 0.7, r + 0.7)
                core |= c.ellipse(x, y, max(r - 0.3, 0.3), max(r - 0.3, 0.3))
    c.fill(glow, A)
    c.fill(core, W)
    c.outline(glow)
    return c


def ptero(k, solid):
    """Aerodactyl visto de cima, a cabeça para +x: asas abertas de bordo serrilhado, cauda com a ponta em seta. `solid`:
    só a silhueta (a sombra no chão); senão, o corpo cinza, a membrana no acento A e o olho."""
    c = Cell(k)
    body = c.ellipse(16.5, 16, 8.5, 2.7)
    head = c.poly([(23, 13.4), (27.5, 13.2), (31, 16), (27.5, 18.8), (23, 18.6)])
    crest = c.poly([(22.5, 14.5), (19.5, 12.2), (24, 13.4)]) | c.poly([(22.5, 17.5), (19.5, 19.8), (24, 18.6)])
    tail = c.thick(9, 16, 2.5, 16, 0.9) | c.poly([(3.5, 13.8), (0.5, 16), (3.5, 18.2)])
    wings = set()
    for s in (-1, 1):
        pts = [(21, 16 + s * 2), (17.5, 16 + s * 8), (13, 16 + s * 14.5), (9.5, 16 + s * 13), (11.5, 16 + s * 10.5),
               (8, 16 + s * 9.5), (10.5, 16 + s * 7), (7.5, 16 + s * 5.5), (11, 16 + s * 2)]
        wings |= c.poly(pts)
    m = body | head | crest | tail | wings
    if solid:
        c.fill(m, M)
        return c
    c.fill(wings, A)
    for s in (-1, 1):  # o osso da asa (bordo de ataque) e os dedos
        c.fill(c.thick(20, 16 + s * 2.5, 13.2, 16 + s * 13.6, 1.0) & m, M)
        c.line(15.5, 16 + s * 9, 9, 16 + s * 9.5, S, wings)
        c.line(17.5, 16 + s * 6, 8.5, 16 + s * 5.8, S, wings)
    c.shade(body | head | crest | tail, -0.3, 0.3)
    c.put(28, 15, B)
    c.put(28, 17, B)
    c.line(29.5, 16, 31, 16, O, m)
    c.outline(m)
    return c


def rune():
    """Pedra do Poder Ancestral: a pedra de facetas com uma runa acesa (acento A)."""
    c = rock(2, 0.72)
    for (a, b) in (((12, 10.5), (20, 10.5)), ((16, 10.5), (16, 21)), ((12.5, 21), (19.5, 21)), ((11, 15.5), (13.5, 15.5)),
                   ((18.5, 15.5), (21, 15.5))):
        c.line(a[0], a[1], b[0], b[1], A)
    return c


def meteor(frame):
    """Meteoro do Dragão para +x: a rocha escura na frente, envolta em fogo, com a cauda em línguas para trás."""
    c = Cell(2.0)
    w = 1.3 if frame else -1.3
    fire = c.ellipse(22.5, 16, 8.4, 7.8) | c.poly([(22, 8.6), (11, 5.5 + w), (14.5, 10.8), (2.5, 8.5 - w), (9.5, 14.4),
                                                    (0, 16 + w), (9.5, 17.6), (2.5, 23.5 + w), (14.5, 21.2), (11, 26.5 - w),
                                                    (22, 23.4)])
    c.fill(fire, A)
    inner = c.ellipse(21.5, 16, 6.6, 6.0) | c.poly([(20, 11.2), (9, 12.5 - w * 0.5), (13, 15), (5, 16 + w * 0.6), (13, 17),
                                                     (9, 19.5 + w * 0.5), (20, 20.8)])
    c.fill(inner & fire, B)
    stone = c.ellipse(23.5, 16, 5.6, 5.3)
    c.shade(stone, -0.3, 0.3)
    c.line(22, 12.5, 24, 16, O, stone)
    c.line(24, 16, 22.5, 19.5, O, stone)
    for (x, y) in stone:  # a frente em brasa
        if (x + 1, y) not in stone or (x + 2, y) not in stone:
            c.raw(x, y, W)
    c.outline(fire)
    return c


def speeder():
    """Dragonite voando deitado para +x (Velocidade Extrema): corpo gordo, barriga clara, antenas, asinha (acento A),
    braço à frente, perna e cauda para trás."""
    c = Cell(2.0)
    body = c.ellipse(15, 17.5, 9.2, 5.6)
    head = c.ellipse(25, 13.2, 4.6, 4.3) | c.ellipse(28.6, 14.6, 2.6, 2.2)
    neck = c.thick(20, 15.5, 24, 14, 3.0)
    arm = c.thick(21.5, 19, 29.5, 20, 1.5)
    leg = c.thick(9, 21, 3.5, 23.5, 2.1) | c.ellipse(3, 24, 2.4, 1.5)
    tail = c.poly([(8, 14.5), (2.5, 10.5), (0.5, 11.5), (2, 14), (7, 19)])
    wing = c.poly([(13.5, 13), (8.5, 3.5), (13.5, 5), (15, 2.5), (19, 6), (20.5, 12.5)])
    m = body | head | neck | arm | leg | tail
    c.shade(m, -0.3, 0.3)
    c.fill(c.ellipse(15.5, 20.4, 7.2, 2.6) & body, L)
    for x in (11, 14, 17, 20):
        c.line(x, 19, x, 22.5, M, c.ellipse(15.5, 20.4, 7.2, 2.6) & body)
    c.fill(wing, A)
    c.line(13.5, 13, 9.5, 4.5, B, wing)
    c.line(16, 12, 15, 4, B, wing)
    c.outline(wing)
    c.outline(m)
    for (x0, y0, x1, y1) in ((24, 9.5, 21.5, 5.5), (26.5, 9.3, 25, 4.8)):
        c.line(x0, y0, x1, y1, O)
    c.put(27, 12, O)
    c.put(27, 13, O)
    c.put(27, 11, W)
    return c


def leaf():
    c = Cell(0.8)
    m = c.poly([(6, 16), (13, 11), (22, 11.5), (27, 16), (22, 20.5), (13, 21)])
    c.fill(m, B)
    c.line(6, 16, 26, 16, O, m)
    c.outline(m)
    return c


def feather():
    c = Cell(0.9)
    m = c.poly([(3, 16.5), (10, 12), (22, 11), (29, 15.5), (22, 20), (10, 20.5)])
    c.shade(m, -0.2, 0.3)
    c.line(3, 16.5, 28, 15.5, O, m)
    for x in (12, 17, 22):
        c.line(x, 12, x - 2, 16, S, m)
    c.outline(m)
    return c


SPRITES = [
    ("JAW_UP", lambda: jaw(True)), ("JAW_LO", lambda: jaw(False)),
    ("ORB0", lambda: orb(0, 0.8)), ("ORB1", lambda: orb(1, 0.8)), ("ORBB0", lambda: orb(0, 1.5)), ("ORBB1", lambda: orb(1, 1.5)),
    ("RAGE0", lambda: rage(0)), ("RAGE1", lambda: rage(1)),
    ("FUNNEL0", lambda: funnel(0)), ("FUNNEL1", lambda: funnel(1)), ("FUNNEL2", lambda: funnel(2)),
    ("CLOUD", cloud), ("BOLT0", lambda: big_bolt(0)), ("BOLT1", lambda: big_bolt(1)), ("SPARK", spark),
    ("TAIL", tail_tip),
    ("SPLASH0", lambda: splat(0, 1.9)), ("SPLASH1", lambda: splat(1, 1.9)), ("DROP", drop),
    ("CLAW0", lambda: claws(0)), ("CLAW1", lambda: claws(1)),
    ("PTERO_SH", lambda: ptero(2.0, True)), ("PTERO_SH_S", lambda: ptero(1.2, True)), ("PTERO", lambda: ptero(2.0, False)),
    ("ROCK_B", lambda: rock(2, 1.5)), ("ROCK_M", lambda: rock(1)), ("ROCK_S", lambda: rock(0)), ("RUNE", rune),
    ("METEOR0", lambda: meteor(0)), ("METEOR1", lambda: meteor(1)),
    ("POW_A", lambda: pow_star(False, 2)), ("POW_B", lambda: pow_star(True, 2.05)), ("CRATER", lambda: crater(2)),
    ("PUFF0", lambda: dust(0)), ("PUFF1", lambda: dust(1)), ("PUFF2", lambda: dust(2)),
    ("SPEEDER", speeder), ("LEAF", leaf), ("FEATHER", feather),
    ("FLAME0", lambda: flame(0)), ("FLAME1", lambda: flame(1)), ("SHIELD", shield),
]

PREVIEW = {0: (0, 0, 0, 0), O: (26, 33, 64, 255), S: (60, 90, 170, 255), M: (100, 140, 230, 255), L: (160, 200, 255, 255),
           W: (255, 250, 240, 255), A: (255, 154, 60, 255), B: (255, 230, 110, 255)}

# --- Sinais do corpo (cor de verdade, células de 32) ---

SC = 32
INK = (26, 33, 64, 255)


def _edge(g):
    for (x, y) in list(g.keys()):
        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1):
                g.setdefault((x + dx, y + dy), INK)
    return g


def sign_smoke(frame):
    """Fumaça cinza da Recarga: a nuvem de poeira em 3 quadros e um 4º só de fiapos."""
    pal = {O: (40, 44, 60, 255), S: (96, 100, 118, 255), M: (150, 154, 170, 255), L: (200, 204, 216, 255),
           W: (240, 242, 248, 255)}
    cell = dust(min(frame, 2))
    g = {}
    for y in range(SC):
        for x in range(SC):
            v = cell.g[y + 16][x + 16]
            if v and (frame < 3 or (x + y) % 4 == 1):
                g[(x, y - (3 if frame == 3 else 0))] = pal.get(v, pal[M])
    return g


def sign_dizzy(frame):
    """Espiral tonta do cambaleio (Ultraje): caracol amarelo, girado meia volta no 2º quadro."""
    g = {}
    for s in range(90):
        th = s / 89.0 * 3.2 * math.pi
        r = 1.0 + 0.95 * th
        a = th + (math.pi if frame else 0.0)
        x, y = 15.5 + math.cos(a) * r, 15.5 + math.sin(a) * r * 0.8
        col = (255, 236, 120, 255) if s % 9 < 6 else (255, 255, 255, 255)
        for dx in (0, 1):
            g[(int(round(x)) + dx, int(round(y)))] = col
    return _edge(g)


def sign_aura(frame):
    """Chama azul da Dança do Dragão (um acúmulo): língua de fogo de dragão com o miolo claro."""
    g = {}
    lean = -2 if frame else 2
    c = Cell(0.62)
    m = c.poly([(16 + lean, 4), (20, 11), (22, 18), (20, 25), (16, 27), (12, 25), (10, 18), (12.5, 12), (14, 9)])
    core = c.poly([(16 + lean * 0.4, 13), (18.5, 19), (17.5, 24), (14.5, 24), (13.5, 19)])
    for (x, y) in m:
        g[(x - 16, y - 16)] = (70, 96, 230, 255)
    for (x, y) in m & c.ellipse(16, 17, 4.2, 9):
        g[(x - 16, y - 16)] = (140, 170, 255, 255)
    for (x, y) in core & m:
        g[(x - 16, y - 16)] = (255, 246, 208, 255)
    return _edge(g)


def sign_wing(folded):
    """Asa do Aerodactyl vista de cima, a raiz à esquerda (x = 2) e a ponta em +x; o bordo de ataque em cima. O GymMon
    gira e espelha para os dois lados. `folded`: recolhida para trás (o preparo)."""
    g = {}
    c = Cell(1.0)
    if folded:
        pts = [(2, 14), (12, 12), (22, 15), (29, 22), (23, 21), (24, 25), (18, 23), (17, 27), (11, 23), (2, 19)]
        bone = ((2, 15), (13, 13.5), (22, 16), (28, 21.5))
    else:
        pts = [(2, 13), (14, 8), (25, 8.5), (31, 11), (26, 13), (28, 17), (21, 16.5), (22, 21), (14, 18.5), (13, 23),
               (7, 19.5), (2, 20)]
        bone = ((2, 14.5), (14, 9.5), (25, 10), (30, 11.2))
    pts = [(x * 0.8, y) for (x, y) in pts]  # a ponta a 25 pixels: a meia largura da faixa que fere (48 px)
    bone = tuple((x * 0.8, y) for (x, y) in bone)
    m = c.poly(pts)
    for (x, y) in m:
        g[(x - 16, y - 16)] = (120, 96, 190, 255) if (x * 2 + y) % 11 > 2 else (92, 70, 160, 255)
    for (p, q) in zip(bone[:-1], bone[1:]):
        for (x, y) in c.thick(p[0], p[1], q[0], q[1], 1.1) & m:
            g[(x - 16, y - 16)] = (176, 172, 204, 255)
    for (x, y) in m:
        if (x, y - 1) not in m:
            g[(x - 16, y - 16)] = (214, 210, 236, 255)
    return _edge(g)


def sign_claws(frame):
    """Garras do Ultraje (cor de verdade): três talhos brancos de borda laranja."""
    c = claws(frame)
    pal = {O: INK, A: (255, 120, 50, 255), W: (255, 246, 208, 255)}
    g = {}
    for y in range(C):
        for x in range(C):
            v = c.g[y][x]
            if v:  # a célula de 64 reduzida à metade (o talho fica de 1 a 2 pixels)
                g.setdefault((x // 2, y // 2), pal.get(v, pal[A]))
                if v == W:
                    g[(x // 2, y // 2)] = pal[W]
    return g


SIGNS = [
    ("SMOKE0", lambda: sign_smoke(0)), ("SMOKE1", lambda: sign_smoke(1)), ("SMOKE2", lambda: sign_smoke(2)),
    ("SMOKE3", lambda: sign_smoke(3)),
    ("DIZZY0", lambda: sign_dizzy(0)), ("DIZZY1", lambda: sign_dizzy(1)),
    ("AURA0", lambda: sign_aura(0)), ("AURA1", lambda: sign_aura(1)),
    ("WING_OPEN", lambda: sign_wing(False)), ("WING_BACK", lambda: sign_wing(True)),
    ("CLAW0", lambda: sign_claws(0)), ("CLAW1", lambda: sign_claws(1)),
]
SHADOWS = [14.0, 18.0, 22.0, 27.0]  # meio-eixo em pixels de arte (GymMon.LA_SHADOW_RX, em px de mundo); linha 2 da folha


def main():
    root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
    rows = (len(SPRITES) + COLS - 1) // COLS
    img = Image.new("RGBA", (C * COLS, C * rows), (0, 0, 0, 0))
    pre = Image.new("RGBA", (C * COLS, C * rows + SC * 3), (104, 86, 62, 255))
    for i, (_name, fn) in enumerate(SPRITES):
        cell = fn()
        ox, oy = (i % COLS) * C, (i // COLS) * C
        for y in range(C):
            for x in range(C):
                v = cell.g[y][x]
                if v:
                    img.putpixel((ox + x, oy + y), (v * 16, 0, 0, 255))
                    pre.putpixel((ox + x, oy + y), PREVIEW[v])
    out = os.path.join(root, "assets/vfx/elite_lance_motifs.png")
    img.save(out)
    print("salvo", out, img.size, len(SPRITES), "motivos")
    sg = Image.new("RGBA", (SC * 8, SC * 3), (0, 0, 0, 0))
    for i, rx in enumerate(SHADOWS):
        for (x, y), col in sign_shadow(rx).items():
            sg.putpixel((i * SC * 2 + x, SC * 2 + y), col)
    for i, (_name, fn) in enumerate(SIGNS):
        ox, oy = (i % 8) * SC, (i // 8) * SC
        for (x, y), col in fn().items():
            if 0 <= x < SC and 0 <= y < SC:
                sg.putpixel((ox + x, oy + y), col)
    out2 = os.path.join(root, "assets/vfx/elite_lance_signs.png")
    sg.save(out2)
    print("salvo", out2, sg.size, len(SIGNS), "sinais")
    if "--consts" in sys.argv:
        for i, (name, _fn) in enumerate(SPRITES):
            print("const int M_%s = %d;" % (name, i))
    if "--preview" in sys.argv:
        p = sys.argv[sys.argv.index("--preview") + 1]
        pre.alpha_composite(sg, (0, C * rows))
        pre.resize((pre.width * 3, pre.height * 3), Image.NEAREST).save(p)
        print("prévia", p)


if __name__ == "__main__":
    main()
