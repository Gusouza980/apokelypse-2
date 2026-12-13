#!/usr/bin/env python3
"""Atlas de motivos em pixel art dos golpes da Agatha (plano docs/plans/2026-12-12-elite-quatro-ataques.md §19, método
do §17).

Gera dois arquivos:
- assets/vfx/elite_agatha_motifs.png: células de 64×64 pixels de arte, 8 por linha, índice de cor × 16 no vermelho
  (0 vazio, 1 contorno, 2 sombra, 3 meio, 4 luz, 5 brilho, 6 acento A, 7 acento B), lido por
  shaders/elite_agatha.gdshaderinc (ag_put troca o índice pela rampa do golpe). Desenhos: punho espectral, olho que
  abre (3 quadros), língua, espiral, bola das sombras, chama-fantasma, presas, mandíbula, morcego (2 quadros), bolhas,
  caveira, lodo, lixo, cabeça/gomo/ponta de cobra, lasca de pele, escudo rachado (dano fixo), fantasma, fumaça, gota.
- assets/vfx/elite_agatha_signs.png: células de 32×32 em cor de verdade, desenhadas pelo GymMon no corpo (sem shader):
  fumaça roxa do sumiço (4 quadros), números 1 a 5 do Desfile Fantasma, os olhos do Gengar no escuro do Pesadelo
  (2 quadros), a cabeça da cobra do Bote (2 quadros) e, na última linha, a sombra elíptica do verdadeiro (4 tamanhos,
  células de 64 × 32).

Os desenhos apontam para +x; o shader gira. A classe Cell e a fumaça vêm de make_elite_bruno_motifs.py.
Uso: python3 tools/make_elite_agatha_motifs.py [--preview arquivo.png] [--consts]
Depois: godot --headless --path . --import
"""
import math
import os
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_elite_bruno_motifs import A, B, C, COLS, L, M, O, S, W, Cell, dust  # noqa: E402


def fist(k):
    """Punho espectral: bloco de dedos fechado apontando para +x e o pulso que se desfaz em três línguas de sombra."""
    c = Cell(k)
    hand = c.poly([(13, 7), (23, 6), (28, 9), (29, 16), (28, 23), (23, 26), (13, 25), (11, 21), (11, 11)])
    tail = c.poly([(13, 9), (6, 6), (8.5, 11), (1, 11.5), (7, 15.5), (0, 19), (8, 20), (5, 26), (13, 23)])
    c.shade(tail, -0.1, 0.6)
    c.shade(hand)
    for y in (11.5, 16.0, 20.5):
        c.line(20, y, 29, y, O, hand)
    c.line(20, 8, 20, 24, S, hand)
    c.fill(c.rect(27, 9, 28, 23) & hand, A)  # os nós acesos
    thumb = c.ellipse(16.0, 21.5, 4.6, 2.5) & hand
    c.fill(thumb, L)
    c.fold(thumb)
    c.fill(c.ellipse(15.0, 9.0, 2.4, 0.9) & hand, W)
    c.outline(hand | tail)
    return c


def eye(openness, k):
    """Olho malvado (o esquerdo de quem olha; o shader espelha o outro): amêndoa inclinada, pálpebra de cima grossa e
    reta (carranca), íris no acento A com a pupila em fenda (acento B). `openness` 0 fechado, 1 meio, 2 aberto."""
    c = Cell(k)
    hh = (0.0, 4.2, 8.5)[openness]
    up, lo = [], []
    for i in range(27):
        t = i / 26.0
        x = 3 + 26 * t
        slant = 5.0 * (t - 0.5)  # o canto de dentro (à direita) fica mais baixo
        s = math.sin(math.pi * t) ** 0.7
        up.append((x, 15.5 + slant - hh * 0.75 * s))
        lo.append((x, 15.5 + slant + hh * s))
    if openness == 0:
        for (x, y) in up:
            c.put(round(x), round(y), O)
            c.put(round(x), round(y) + 1, O)
        for x in (7, 13, 19, 25):
            c.put(x, round(15.5 + 5.0 * ((x - 3) / 26.0 - 0.5)) + 2, O)
        return c
    ball = c.poly(up + lo[::-1])
    c.fill(ball, L)
    for (x, y) in ball:
        if (x, y + 1) not in ball or (x, y + 2) not in ball:
            c.raw(x, y, M)
    iris = c.ellipse(17.0, 17.0, 6.0, 6.0) & ball
    c.fill(iris, A)
    c.fill(c.ellipse(17.0, 17.0, 6.0, 6.0) - c.ellipse(17.0, 17.0, 4.6, 4.6) & ball, S)
    c.fill(iris & c.ellipse(17.0, 17.0, 6.0, 6.0) - c.ellipse(17.0, 17.0, 4.6, 4.6), S)
    c.fill(c.ellipse(17.0, 17.0, 1.5, 5.4) & ball, B)
    c.fill(c.ellipse(14.6, 14.6, 1.1, 1.1) & ball, W)
    c.outline(ball)
    for (x, y) in up:  # pálpebra grossa
        for d in (0, -1, -2):
            c.raw(int(round(c.tx(x))), int(round(c.tx(y))) + d, O)
        if k > 1.2:
            c.raw(int(round(c.tx(x))) + 1, int(round(c.tx(y))) - 1, O)
    return c


def tongue_tip(k):
    """Ponta da língua: larga e redonda, sulco no meio, brilho molhado e baba pingando."""
    c = Cell(k)
    m = c.rect(0, 11, 19, 21) | c.ellipse(21.0, 16.0, 9.0, 7.6)
    c.shade(m, -0.3, 0.3)
    c.line(0, 16, 25, 16, B, m)
    c.line(0, 17, 22, 17, S, m)
    c.fill(c.ellipse(21.0, 11.6, 3.4, 1.1) & m, W)
    c.fill(c.ellipse(9.0, 12.6, 3.0, 0.8) & m, W)
    c.outline(m)
    for y in range(C):  # sem contorno na raiz: emenda com a faixa da língua (e4_limb)
        for x in range(0, int(c.tx(0)) + 1):
            if c.g[y][x] == O and c.get(x + 1, y) != O:
                c.raw(x, y, 0)
    for (x, y) in ((24, 25), (18, 26), (27, 22)):
        d = c.ellipse(x, y, 1.1, 1.5)
        c.fill(d, A)
    return c


def tongue_curl(k):
    """Língua enrolada dentro da boca aberta (o aviso da Lambida): caracol rosa."""
    c = Cell(k)
    pts = []
    for i in range(60):
        th = i / 59.0 * 3.6 * math.pi
        r = 1.5 + 0.95 * th
        pts.append((16 + math.cos(th) * r, 16 + math.sin(th) * r * 0.9))
    m = set()
    for (x, y) in pts:
        m |= c.ellipse(x, y, 2.3, 2.3)
    c.shade(m, -0.3, 0.3)
    inner = set()
    for (x, y) in pts:
        inner |= c.ellipse(x, y, 0.6, 0.6)
    c.fill(inner & m, B)
    c.outline(m)
    return c


def swirl(k, turns=2.6):
    """Espiral hipnótica: duas voltas e meia em duas cores alternadas."""
    c = Cell(k)
    n = int(90 * turns)
    m = set()
    alt = set()
    for i in range(n):
        th = i / float(n - 1) * turns * math.tau
        r = 1.2 + 11.5 * i / float(n - 1)
        blob = c.ellipse(15.5 + math.cos(th) * r, 15.5 + math.sin(th) * r, 1.5, 1.5)
        m |= blob
        if int(th / (math.pi * 0.5)) % 2 == 0:
            alt |= blob
    c.fill(m, L)
    c.fill(alt & m, A)
    c.outline(m)
    return c


def orb(frame):
    """Bola das sombras: esfera escura, redemoinho claro por dentro e faíscas do acento em volta."""
    c = Cell(1.0)
    m = c.ellipse(15.5, 15.5, 9.4, 9.4)
    c.shade(m, -0.2, 0.45)
    a0 = 0.6 + frame * 1.5
    for i in range(22):
        th = a0 + i * 0.22
        r = 1.0 + i * 0.3
        c.put(round(15.5 + math.cos(th) * r), round(15.5 + math.sin(th) * r), A if i % 5 < 3 else W)
    c.fill(c.ellipse(12.0, 10.6, 2.2, 1.1) & m, W)
    c.outline(m)
    for i in range(4):
        th = a0 * 0.7 + i * math.tau / 4
        c.put(round(15.5 + math.cos(th) * 12.5), round(15.5 + math.sin(th) * 12.5), A)
    return c


def wisp(frame, k):
    """Chama-fantasma: gota de fogo com a ponta torta (um lado em cada quadro) e dois olhinhos."""
    c = Cell(k)
    lean = -5 if frame == 0 else 5
    m = c.ellipse(16.0, 20.0, 7.0, 7.4) | c.poly([(10, 17), (13, 10), (16 + lean, 2), (18, 9), (22, 17)])
    c.fill(m, M)
    c.fill(m - c.ellipse(15.0, 18.0, 5.4, 8.0), S)
    c.fill(c.ellipse(16.0, 21.0, 3.6, 4.0) & m, L)
    c.fill(c.ellipse(16.0, 23.0, 1.6, 1.6) & m, W)
    c.outline(m)
    for x in (13, 19):
        c.fill(c.ellipse(x, 19.0, 1.0, 1.5), O)
    return c


def fangs(shut):
    """Presas (Presa Venenosa): a dentadura de vampiro de frente, gengiva em cima e embaixo, duas presas compridas em
    cima e duas embaixo, pingando veneno. Aberta, ou fechada (morde enquanto voa)."""
    c = Cell(1.0)
    gap = 0 if shut else 5
    top = c.poly([(4, 9 - gap), (7, 5 - gap), (16, 4 - gap), (25, 5 - gap), (28, 9 - gap), (28, 11 - gap), (4, 11 - gap)])
    bot = c.poly([(5, 22 + gap), (27, 22 + gap), (27, 24 + gap), (24, 27 + gap), (16, 28 + gap), (8, 27 + gap), (5, 24 + gap)])
    c.fill(top | bot, B)
    for (x, y) in top | bot:
        if (x, y - 1) not in (top | bot):
            c.raw(x, y, S)
    teeth = set()
    for (x0, x1, ln) in ((6, 10, 10), (11, 14, 4), (15, 17, 3), (18, 21, 4), (22, 26, 10)):
        t = c.poly([(x0, 11 - gap), (x1 + 0.9, 11 - gap), ((x0 + x1) / 2.0 + 0.4, 11 - gap + ln)])
        c.shade(t, -0.4, 0.1)
        teeth |= t
    for (x0, x1, ln) in ((7, 10, 5), (11, 14, 4), (18, 21, 4), (22, 25, 5)):
        t = c.poly([(x0, 22 + gap), (x1 + 0.9, 22 + gap), ((x0 + x1) / 2.0 + 0.4, 22 + gap - ln)])
        c.shade(t, -0.4, 0.1)
        teeth |= t
    c.outline(top | bot | teeth)
    for x in (8, 24):
        c.put(x, 22 - gap + (0 if shut else 3), A)
    return c


def jaw(k):
    """Arcada de cima (Comedor de Sonhos): gengiva em arco, duas presas compridas e dentes entre elas, para baixo. A de
    baixo é esta espelhada."""
    c = Cell(k)
    gum = c.poly([(1, 10), (4, 5), (12, 3), (20, 3), (28, 5), (31, 10), (29, 12), (16, 9), (3, 12)])
    c.fill(gum, B)
    for (x, y) in gum:
        if (x, y - 1) not in gum or (x, y - 2) not in gum:
            c.raw(x, y, A)
    teeth = set()
    for (x0, x1, ln) in ((3, 8, 15), (9, 12.5, 6), (13.5, 15.6, 5), (16.4, 18.5, 5), (19.5, 23, 6), (24, 29, 15)):
        t = c.poly([(x0, 10), (x1, 10), ((x0 + x1) / 2.0, 10 + ln)])
        c.shade(t, -0.4, 0.1)
        teeth |= t
    c.outline(gum | teeth)
    return c


def bat(frame):
    """Morcego (Zubat) de frente: corpo azul sem olhos, orelhas, boca com presas e as asas (acento A) para cima ou
    para baixo."""
    c = Cell(1.0)
    body = c.ellipse(16.0, 17.0, 3.8, 4.8)
    ears = c.poly([(12.5, 14), (12, 7), (15.5, 12.5)]) | c.poly([(19.5, 14), (20, 7), (16.5, 12.5)])
    if frame == 0:
        wl = [(13, 15), (7, 9), (2, 4), (4, 11), (0, 12), (5, 15), (3, 19), (8, 18), (12, 20)]
    else:
        wl = [(13, 14), (7, 13), (2, 17), (1, 24), (4, 21), (6, 26), (8, 21), (11, 24), (13, 19)]
    wr = [(32 - x, y) for (x, y) in wl]
    wings = c.poly(wl) | c.poly(wr)
    c.fill(wings, A)
    for (x, y) in wings:
        if (x, y + 1) not in wings:
            c.raw(x, y, S)
    for pts in (wl, wr):  # ossos da asa
        c.line(pts[0][0], pts[0][1], pts[2][0], pts[2][1], M, wings)
        c.line(pts[0][0], pts[0][1], pts[4][0], pts[4][1], M, wings)
    c.shade(body | ears, -0.3, 0.3)
    c.fill(c.rect(14, 18, 17, 19) & body, O)
    c.put(14, 19, W)
    c.put(17, 19, W)
    c.outline(wings | body | ears)
    return c


def bubble(frame):
    c = Cell(1.0)
    if frame == 2:  # estouro
        for i in range(6):
            a = math.tau * i / 6 + 0.3
            c.put(round(15.5 + math.cos(a) * 5.5), round(15.5 + math.sin(a) * 5.5), L)
            c.put(round(15.5 + math.cos(a) * 3.5), round(15.5 + math.sin(a) * 3.5), M)
        return c
    r = 2.6 if frame == 0 else 4.6
    m = c.ellipse(15.5, 15.5, r, r)
    c.fill(m, M)
    c.fill(m - c.ellipse(15.0, 15.0, r - 0.9, r - 0.9), S)
    c.put(14 if frame == 0 else 13, 14 if frame == 0 else 13, W)
    if frame == 1:
        c.put(14, 13, W)
        c.put(13, 14, L)
    c.outline(m)
    return c


def skull(k):
    """Caveira com ossos cruzados (Tóxico)."""
    c = Cell(k)
    bones = set()
    for (x0, y0, x1, y1) in ((4, 6, 28, 27), (28, 6, 4, 27)):
        bones |= c.thick(x0, y0, x1, y1, 1.5)
        for (x, y) in ((x0, y0), (x1, y1)):
            bones |= c.ellipse(x - 1.4, y, 1.9, 1.9) | c.ellipse(x + 1.4, y, 1.9, 1.9)
    c.fill(bones, M)
    c.outline(bones)
    head = c.ellipse(16.0, 13.0, 8.4, 7.4) | c.rect(12, 18, 20, 23)
    c.shade(head, -0.35, 0.2)
    c.outline(head)
    for x in (12.6, 19.4):
        c.fill(c.ellipse(x, 14.0, 2.3, 2.6), O)
    c.put(16, 18, O)
    c.put(15, 18, O)
    for x in (14, 16, 18):
        c.line(x, 21, x, 23, O)
    return c


def sludge(k):
    """Bola de lodo caindo: gota grossa com a cauda para cima, bolhas e brilho."""
    c = Cell(k)
    m = c.ellipse(16.0, 20.0, 8.6, 8.2) | c.poly([(10, 16), (13, 8), (15, 1), (18, 8), (22, 16)])
    m |= c.ellipse(23.5, 9.0, 1.8, 2.4) | c.ellipse(8.0, 7.0, 1.4, 1.9)
    c.shade(m, -0.3, 0.3)
    for (x, y, r) in ((13, 22, 1.7), (19, 18, 1.2), (17, 25, 1.0)):
        b = c.ellipse(x, y, r, r)
        c.fill(b, A)
    c.fill(c.ellipse(12.4, 15.6, 2.2, 1.0) & m, W)
    c.outline(m)
    return c


def splat(frame, k):
    """Respingo: coroa de lodo que abre (0) e desmancha em gotas (1)."""
    c = Cell(k)
    m = set()
    n = 9
    for i in range(n):
        a = 0.35 + math.tau * i / n
        r = (9.5 if i % 2 == 0 else 6.5) + frame * 2.5
        if frame == 0:
            m |= c.thick(15.5, 15.5, 15.5 + math.cos(a) * r, 15.5 + math.sin(a) * r * 0.8, 2.0)
        m |= c.ellipse(15.5 + math.cos(a) * (r + 2.5), 15.5 + math.sin(a) * (r + 2.5) * 0.8, 1.7, 1.5)
    if frame == 0:
        m |= c.ellipse(15.5, 15.5, 6.5, 5.2)
        m -= c.ellipse(15.5, 15.5, 3.4, 2.6)
    c.shade(m, -0.3, 0.3)
    c.outline(m)
    return c


def gunk(k):
    """Lixo Tóxico: saco de lixo amarrado, com uma espinha de peixe e uma gota fedida."""
    c = Cell(k)
    bag = c.ellipse(15.0, 20.0, 9.5, 7.6) | c.ellipse(18.0, 15.0, 6.5, 6.0) | c.ellipse(11.0, 15.5, 5.0, 4.6)
    knot = c.poly([(14, 10), (11, 4), (15, 6), (18, 3), (18, 10)])
    c.shade(bag, -0.3, 0.3)
    c.fill(knot, M)
    c.line(12, 18, 16, 24, S, bag)
    c.line(19, 14, 21, 21, S, bag)
    c.outline(bag | knot)
    c.line(18, 21, 29, 12, W)  # espinha
    for i in range(4):
        x, y = 20.5 + i * 2.2, 19.0 - i * 1.8
        c.line(x - 1.6, y - 1.6, x + 1.6, y + 1.6, W)
    c.fill(c.poly([(27, 9), (31, 9), (31, 14)]), W)
    for (x, y) in ((5, 9), (25, 4)):
        c.fill(c.ellipse(x, y, 1.3, 1.7), A)
    return c


def snake_head(k):
    """Cabeça da Arbok de cima, para +x: capelo largo com as duas manchas de olho (acentos), focinho em cunha, olhos e
    a língua bifurcada."""
    c = Cell(k)
    hood = c.poly([(2, 16), (5, 8), (11, 4), (18, 6), (22, 12), (22, 20), (18, 26), (11, 28), (5, 24)])
    head = c.poly([(19, 11), (25, 11.5), (29, 14), (30, 16), (29, 18), (25, 20.5), (19, 21)])
    c.shade(hood, -0.3, 0.3)
    for y in (10.5, 21.5):
        c.fill(c.ellipse(12.0, y, 3.4, 2.4) & hood, A)
        c.fill(c.ellipse(12.5, y, 1.4, 1.1) & hood, B)
    c.fill(c.poly([(6, 14.5), (17, 15.2), (17, 16.8), (6, 17.5)]) & hood, B)
    c.shade(head, -0.3, 0.3)
    c.outline(hood | head)
    for y in (13, 19):
        c.put(25, y, A)
        c.put(26, y, O)
    c.line(30.5, 16, 31.5, 16, B)
    return c


def snake_seg():
    """Gomo do corpo da Arbok: redondo, com a faixa clara da barriga."""
    c = Cell(1.0)
    m = c.ellipse(15.5, 15.5, 7.6, 7.6)
    c.shade(m, -0.3, 0.3)
    c.fill(c.rect(14, 8, 17, 23) & m, A)
    c.fill(c.rect(17, 8, 17, 23) & m, S)
    c.put(11, 11, W)
    c.put(12, 10, W)
    c.outline(m)
    return c


def snake_tail():
    c = Cell(1.0)
    m = c.poly([(3, 9), (14, 10), (23, 13), (30, 16), (23, 19), (14, 22), (3, 23)])
    c.shade(m, -0.3, 0.3)
    for x in (9, 17):
        c.line(x, 9, x, 23, A, m)
    c.outline(m)
    return c


def flake():
    """Lasca de pele trocada: caco fino com escamas."""
    c = Cell(1.0)
    m = c.poly([(9, 13), (17, 9), (24, 13), (22, 20), (13, 22)])
    c.fill(m, L)
    for (x, y) in m:
        if (x + 1, y) not in m or (x, y + 1) not in m:
            c.raw(x, y, M)
    c.line(12, 16, 21, 14, S, m)
    c.line(15, 19, 19, 12, S, m)
    c.outline(m)
    return c


def shield():
    """Escudo rachado: nenhuma defesa ajuda (dano fixo da Sombra Noturna)."""
    c = Cell(1.0)
    m = c.poly([(9, 8), (16, 6), (23, 8), (23, 17), (16, 25), (9, 17)])
    c.shade(m, -0.3, 0.3)
    c.outline(m)
    for (a, b) in (((17, 6), (14, 12)), ((14, 12), (18, 15)), ((18, 15), (15, 25))):
        c.line(a[0], a[1], b[0], b[1], O)
        c.line(a[0] + 1, a[1], b[0] + 1, b[1], A)
    return c


def ghost(k):
    """Fantasma do Desfile: a silhueta do Gengar (corpo redondo, espinhos nas costas, orelhas), olhos vermelhos
    inclinados e o sorriso."""
    c = Cell(k)
    body = c.ellipse(16.0, 18.0, 10.5, 9.6)
    ears = c.poly([(8, 12), (6, 2), (13, 9)]) | c.poly([(24, 12), (26, 2), (19, 9)])
    spikes = set()
    for (x, y) in ((12.5, 9), (16, 8), (19.5, 9)):
        spikes |= c.poly([(x - 2, y + 1.5), (x, y - 4), (x + 2, y + 1.5)])
    limbs = c.ellipse(5.0, 19.0, 2.6, 2.2) | c.ellipse(27.0, 19.0, 2.6, 2.2) | c.ellipse(11.0, 27.0, 3.0, 2.0) \
        | c.ellipse(21.0, 27.0, 3.0, 2.0)
    m = body | ears | spikes | limbs
    c.shade(m, -0.3, 0.35)
    c.outline(m)
    for (pts) in ([(9, 13), (14.5, 16), (14.5, 18), (10, 17)], [(23, 13), (17.5, 16), (17.5, 18), (22, 17)]):
        c.fill(c.poly(pts), A)
    grin = c.poly([(8, 20), (24, 20), (22, 24.5), (16, 26), (10, 24.5)])
    c.fill(grin, W)
    for x in (11, 14, 17, 20):
        c.line(x, 20, x, 25, S, grin)
    c.line(8, 20, 24, 20, O)
    return c


def drop():
    c = Cell(1.0)
    m = c.ellipse(15.5, 18.0, 2.6, 3.0) | c.poly([(13.5, 17), (15.5, 10), (17.5, 17)])
    c.fill(m, M)
    c.put(14, 17, W)
    c.outline(m)
    return c


SPRITES = [
    ("FIST", lambda: fist(1.0)), ("FIST_2", lambda: fist(1.7)),
    ("EYE0", lambda: eye(0, 1.5)), ("EYE1", lambda: eye(1, 1.5)), ("EYE2", lambda: eye(2, 1.5)),
    ("EYES0", lambda: eye(0, 0.8)), ("EYES1", lambda: eye(1, 0.8)), ("EYES2", lambda: eye(2, 0.8)),
    ("TONGUE", lambda: tongue_tip(1.3)), ("CURL", lambda: tongue_curl(0.9)),
    ("SWIRL", lambda: swirl(1.3)), ("SWIRL_S", lambda: swirl(0.78, 2.0)),
    ("ORB0", lambda: orb(0)), ("ORB1", lambda: orb(1)),
    ("WISP0", lambda: wisp(0, 0.7)), ("WISP1", lambda: wisp(1, 0.7)),
    ("WISPB0", lambda: wisp(0, 1.6)), ("WISPB1", lambda: wisp(1, 1.6)),
    ("FANGS", lambda: fangs(False)), ("JAW", lambda: jaw(2.0)),
    ("BAT0", lambda: bat(0)), ("BAT1", lambda: bat(1)),
    ("BUB0", lambda: bubble(0)), ("BUB1", lambda: bubble(1)), ("BUB2", lambda: bubble(2)),
    ("SKULL", lambda: skull(1.0)), ("SLUDGE", lambda: sludge(1.5)),
    ("SPLAT0", lambda: splat(0, 1.7)), ("SPLAT1", lambda: splat(1, 1.7)),
    ("GUNK", lambda: gunk(1.4)),
    ("HEAD", lambda: snake_head(1.3)), ("SEG", snake_seg), ("TAIL", snake_tail),
    ("FLAKE", flake), ("SHIELD", shield), ("GHOST", lambda: ghost(1.3)),
    ("PUFF0", lambda: dust(0)), ("PUFF1", lambda: dust(1)), ("PUFF2", lambda: dust(2)),
    ("DROP", drop), ("GHOST_2", lambda: ghost(1.9)), ("FANGS_SHUT", lambda: fangs(True)),
]

PREVIEW = {0: (0, 0, 0, 0), O: (14, 8, 20, 255), S: (70, 40, 110, 255), M: (140, 100, 200, 255), L: (192, 154, 255, 255),
           W: (255, 250, 255, 255), A: (255, 79, 160, 255), B: (140, 255, 106, 255)}

# --- Sinais do corpo (cor de verdade, células de 32) ---

SC = 32
INK = (14, 8, 20, 255)
FONT = {
    1: ["..#..", ".##..", "..#..", "..#..", "..#..", "..#..", ".###."],
    2: [".###.", "#...#", "....#", "...#.", "..#..", ".#...", "#####"],
    3: ["####.", "....#", "....#", ".###.", "....#", "....#", "####."],
    4: ["...#.", "..##.", ".#.#.", "#..#.", "#####", "...#.", "...#."],
    5: ["#####", "#....", "####.", "....#", "....#", "#...#", ".###."],
}


def sign_shadow(rx):
    """Sombra elíptica no chão (célula de 64 × 32): xadrez escuro de 50% com a borda fechada (a mesma do shader,
    ag_shadow)."""
    g = {}
    ry = rx * 0.37
    for y in range(SC):
        for x in range(SC * 2):
            d = ((x - 31.5) / rx) ** 2 + ((y - 15.5) / ry) ** 2
            if d <= 1.0 and ((x + y) % 2 == 0 or d > 0.72):
                g[(x, y)] = (10, 5, 16, 215)
    return g


def sign_smoke(frame):
    """Fumaça roxa do sumiço em pixels: a nuvem de poeira do Bruno em 3 quadros e um 4º só de fiapos."""
    pal = {O: INK, S: (74, 44, 120, 255), M: (130, 92, 190, 255), L: (192, 154, 255, 255), W: (236, 222, 255, 255)}
    cell = dust(min(frame, 2))
    g = {}
    for y in range(SC):
        for x in range(SC):
            v = cell.g[y + 16][x + 16]
            if v and (frame < 3 or (x + y) % 4 == 1):
                g[(x, y - (3 if frame == 3 else 0))] = pal.get(v, pal[M])
    return g


def sign_digit(n):
    """Número do clone: 5×7 em blocos de 2, claro com contorno escuro."""
    g = {}
    rows = FONT[n]
    ox, oy = 11, 9
    for j, row in enumerate(rows):
        for i, ch in enumerate(row):
            if ch == "#":
                for dy in range(2):
                    for dx in range(2):
                        g[(ox + i * 2 + dx, oy + j * 2 + dy)] = (255, 244, 200, 255) if j < 3 else (255, 214, 120, 255)
    for (x, y) in list(g.keys()):
        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1):
                g.setdefault((x + dx, y + dy), INK)
    return g


def sign_eyes(frame):
    """Olhos do Gengar no escuro: dois olhos vermelhos inclinados e o sorriso de dentes."""
    g = {}
    red, hot = (255, 60, 90, 255), (255, 190, 200, 255)
    for side in (-1, 1):
        for i in range(7):
            x = 15.5 + side * (3 + i)
            top = 9 + i * 0.0 - i * 0.6
            h = (3 if frame == 0 else 1) if i < 6 else 1
            for d in range(h):
                g[(int(round(x)), int(round(top + 3 + d)))] = hot if (i in (2, 3) and d == 0) else red
    for i in range(-8, 9):
        y = 21 + int(abs(i) * -0.35 + 2)
        g[(15 + i, y)] = (245, 240, 255, 255)
        if i % 3 != 0:
            g[(15 + i, y + 1)] = (245, 240, 255, 255)
    for (x, y) in list(g.keys()):
        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1):
                g.setdefault((x + dx, y + dy), INK)
    return g


def sign_jaw(frame):
    """Cabeça da cobra dando o bote (Bote), de lado, para +x: boca escancarada com duas presas, ou fechada."""
    g = {}
    dark, mid, lit = (84, 50, 122, 255), (143, 97, 184, 255), (194, 153, 224, 255)
    gum, bone, eye = (214, 60, 100, 255), (250, 248, 255, 255), (245, 209, 89, 255)
    half = math.radians(38 if frame == 0 else 4)
    for y in range(SC):
        for x in range(SC):
            dx, dy = x - 13.5, y - 15.5
            r = math.hypot(dx, dy)
            a = math.atan2(dy, dx)
            if r <= 11.5:
                if abs(a) < half and r > 2.0:
                    g[(x, y)] = gum if r < 8.5 else None
                else:
                    g[(x, y)] = lit if dy < -4 else (dark if dy > 5 else mid)
    g = {k: v for k, v in g.items() if v is not None}
    for s in (-1, 1):  # presas na beira da boca
        for i in range(5 if frame == 0 else 0):
            r = 11.0 - i * 0.2
            a = s * (half - 0.08)
            x, y = 13.5 + math.cos(a) * r, 15.5 + math.sin(a) * r - s * i
            g[(int(round(x)), int(round(y)))] = bone
            if i < 3:
                g[(int(round(x)) - 1, int(round(y)))] = bone
    g[(12, 9)] = eye
    g[(13, 9)] = eye
    g[(13, 10)] = INK
    for (x, y) in list(g.keys()):
        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1):
                g.setdefault((x + dx, y + dy), INK)
    if frame == 0:  # a boca aberta não ganha contorno por dentro
        for (x, y) in list(g.keys()):
            dx, dy = x - 13.5, y - 15.5
            if g[(x, y)] == INK and abs(math.atan2(dy, dx)) < half - 0.25 and math.hypot(dx, dy) > 8.5:
                del g[(x, y)]
    return g


SIGNS = [
    ("SMOKE0", lambda: sign_smoke(0)), ("SMOKE1", lambda: sign_smoke(1)), ("SMOKE2", lambda: sign_smoke(2)),
    ("SMOKE3", lambda: sign_smoke(3)),
    ("N1", lambda: sign_digit(1)), ("N2", lambda: sign_digit(2)), ("N3", lambda: sign_digit(3)),
    ("N4", lambda: sign_digit(4)), ("N5", lambda: sign_digit(5)),
    ("EYES_A", lambda: sign_eyes(0)), ("EYES_B", lambda: sign_eyes(1)),
    ("JAW_A", lambda: sign_jaw(0)), ("JAW_B", lambda: sign_jaw(1)),
]
SHADOWS = [14.0, 18.0, 22.0, 27.0]  # meio-eixo em pixels de arte (GymMon.AG_SHADOW_RX, em px de mundo); linha 2 da folha


def main():
    root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
    rows = (len(SPRITES) + COLS - 1) // COLS
    img = Image.new("RGBA", (C * COLS, C * rows), (0, 0, 0, 0))
    pre = Image.new("RGBA", (C * COLS, C * rows + SC * 3), (90, 74, 58, 255))
    for i, (_name, fn) in enumerate(SPRITES):
        cell = fn()
        ox, oy = (i % COLS) * C, (i // COLS) * C
        for y in range(C):
            for x in range(C):
                v = cell.g[y][x]
                if v:
                    img.putpixel((ox + x, oy + y), (v * 16, 0, 0, 255))
                    pre.putpixel((ox + x, oy + y), PREVIEW[v])
    out = os.path.join(root, "assets/vfx/elite_agatha_motifs.png")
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
    out2 = os.path.join(root, "assets/vfx/elite_agatha_signs.png")
    sg.save(out2)
    print("salvo", out2, sg.size, len(SIGNS), "sinais")
    if "--consts" in sys.argv:
        for i, (name, _fn) in enumerate(SPRITES):
            print("const int G_%s = %d;" % (name, i))
    if "--preview" in sys.argv:
        p = sys.argv[sys.argv.index("--preview") + 1]
        pre.alpha_composite(sg, (0, C * rows))
        pre.resize((pre.width * 3, pre.height * 3), Image.NEAREST).save(p)
        print("prévia", p)


if __name__ == "__main__":
    main()
