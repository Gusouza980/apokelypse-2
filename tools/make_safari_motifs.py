#!/usr/bin/env python3
"""Pixel art dos golpes dos cinco raros da Zona Safari (plano docs/plans/2026-12-22-kanto-mapas-secretos.md, S2v).

Gera assets/vfx/safari_motifs.png: atlas de ÍNDICES no formato dos da Liga (tools/make_elite_bruno_motifs.py: células de
64×64 pixels de arte, 8 por linha, índice × 16 no vermelho). As primeiras células são as do Brock (que repetem as do Bruno:
estrela de impacto, poeira, pedras, cratera); depois vêm as ZS_* de shaders/safari_common.gdshaderinc. A manada do Estouro
usa o próprio Tauros do jogo (Walk, oito direções, dois quadros), com as cores passadas para os índices.
Uso: python3 tools/make_safari_motifs.py [--preview pasta] [--consts]; depois godot --headless --path . --import
"""
import json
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
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")


def curve(c, pts, r0, r1, n=60):
    """Faixa ao longo de uma curva de Bézier quadrática ou cúbica, afinando de r0 a r1."""
    m = set()
    for i in range(n + 1):
        t = i / n
        q = [tuple(p) for p in pts]
        while len(q) > 1:
            q = [(a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t) for a, b in zip(q, q[1:])]
        r = max(0.32, r0 + (r1 - r0) * t)
        m |= c.ellipse(q[0][0], q[0][1], r, r)
    return m


def tube(c, m, lit=-1):
    """Volume de chifre: fio claro no lado da luz (cima), sombra embaixo."""
    for (x, y) in m:
        up = next(k for k in range(1, 40) if (x, y + k * lit) not in m)
        dn = next(k for k in range(1, 40) if (x, y - k * lit) not in m)
        h = up + dn - 1
        v = W if up == 1 and h > 3 else (L if up <= max(2, h * 0.45) else (M if dn > max(1, h * 0.28) else S))
        c.raw(x, y, v)


# --- Tauros ---

def horns(k):
    """Cabeça baixa em carga, vista de cima: o topete castanho e os dois chifres que abrem e apontam para +x."""
    c = Cell(k)
    left = curve(c, [(8, 12), (8, 1.5), (20, 0.5), (29.5, 6)], 2.9, 0.4)
    right = curve(c, [(8, 20), (8, 30.5), (20, 31.5), (29.5, 26)], 2.9, 0.4)
    head = c.ellipse(8.5, 16, 6.0, 6.6) | c.poly([(8, 11), (17, 13), (19, 16), (17, 19), (8, 21)])
    tube(c, left)
    tube(c, right)
    c.outline(left | right)
    c.fill(head, A)
    for (x, y) in head:
        if (x, y - 1) not in head or (x, y - 2) not in head:
            c.raw(x, y, B)
    for i in range(5):  # mechas
        c.line(4 + i * 2.6, 12.5 + (i % 2), 6 + i * 2.6, 19.5 - (i % 2), O, head)
    c.outline(head)
    return c


def hoof(k):
    """Casco fendido apontado para +x: duas unhas em gota, com o lábio de terra."""
    c = Cell(k)
    for s in (-1, 1):
        m = c.poly([(27, 16 + s * 2.2), (22, 16 + s * 8.0), (13, 16 + s * 9.8), (6, 16 + s * 8.0), (5, 16 + s * 2.4), (14, 16 + s * 1.4)])
        c.fill(m, S)
        for (x, y) in m:
            if (x, y - 1) not in m or (x - 1, y) not in m:
                c.raw(x, y, O)
            elif (x, y + 1) not in m or (x, y + 2) not in m:
                c.raw(x, y, L)
        c.outline(m, M)
        dew = c.ellipse(2.6, 16 + s * 6.0, 1.8, 1.5)
        c.fill(dew, O)
        c.outline(dew, M)
    return c


def leg(k):
    """Pata do Tauros que desce (+x = para baixo): canela com o joelho, tufo no tornozelo e o casco fendido. Em cima ela se
    desfaz em xadrez, sem corte reto."""
    c = Cell(k)
    fur = c.poly([(0, 11.2), (5, 11.4), (8.5, 10.4), (11.5, 11.6), (15, 12.4), (21, 12.2), (21, 19.8), (15, 19.6), (11.5, 20.6), (8, 21.4), (5, 20.4), (0, 20.8)])
    c.shade(fur, -0.3, 0.3)
    knee = c.ellipse(8.4, 15.4, 2.2, 3.0) & fur
    c.fill(knee, L)
    c.line(6.4, 18.6, 10.6, 18.6, S, fur)
    for s in (-1, 1):
        m = c.poly([(20.6, 16 + s * 0.5), (20.6, 16 + s * 4.6), (24, 16 + s * 6.6), (29, 16 + s * 7.6), (31, 16 + s * 6.4), (31.2, 16 + s * 1.2)])
        c.fill(m, A)
        for (x, y) in m:
            if (x, y + 1) not in m or (x, y + 2) not in m:
                c.raw(x, y, W)
            elif (x, y - 1) not in m or (x, y - 2) not in m or (x, y - 3) not in m:
                c.raw(x, y, B)
        c.outline(m)
    tuft = c.poly([(17, 11.4), (20.4, 10.6), (23.4, 11.0), (22, 13), (24.6, 14.6), (22.6, 16), (24.8, 17.8), (22.2, 19), (23.6, 21.4), (20.4, 21.4), (17, 20.6)])
    c.fill(tuft, B)
    c.outline(fur | tuft)
    for y in range(C):
        for x in range(C):
            if x < 14 and (x + 2 * (y % 2)) % 4 >= x // 3:
                c.g[y][x] = 0
    return c


def slab(k, flip):
    """Laje de terra levantada: face clara em cima, corte escuro embaixo, capim na beira."""
    c = Cell(k)
    top = c.poly([(6, 18), (10, 8), (21, 5), (27, 13), (17, 19)] if not flip else [(5, 13), (11, 5), (22, 8), (26, 18), (15, 19)])
    side = c.poly([(6, 18), (17, 19), (27, 13), (26, 19), (16, 26), (8, 23)] if not flip else [(5, 13), (15, 19), (26, 18), (24, 23), (16, 26), (6, 19)])
    c.fill(side, S)
    for (x, y) in side:
        if (x * 3 + y) % 7 == 0:
            c.raw(x, y, O)
    c.fill(top, M)
    for (x, y) in top:
        if (x, y - 1) not in top or (x, y - 2) not in top:
            c.raw(x, y, L)
        elif (x + y * 2) % 11 == 0:
            c.raw(x, y, S)
    c.outline(top | side)
    return c


def tauros(row, frame):
    """O próprio Tauros do jogo em índices: contorno, castanhos, creme e o cinza dos chifres (acento A)."""
    meta = json.load(open(os.path.join(ROOT, "data/sprites_meta.json")))["128"]["Walk"]
    im = Image.open(os.path.join(ROOT, "assets/pokemon/128/Walk.png")).convert("RGBA")
    w, h = meta["w"], meta["h"]
    fr = im.crop((frame * w, row * h, frame * w + w, row * h + h))
    c = Cell()
    ox, oy = 32 - round(meta["ax"]), 32 - round(meta["ay"]) + 10  # o meio do corpo no centro da célula
    for y in range(h):
        for x in range(w):
            r, g, b, a = fr.getpixel((x, y))
            if a < 128:
                continue
            lum = r * 0.3 + g * 0.59 + b * 0.11
            grey = max(r, g, b) - min(r, g, b) < 40
            v = O if lum < 40 else (W if lum > 225 else (A if grey else (B if lum < 70 else (S if lum < 112 else (M if lum < 165 else L)))))
            c.raw(ox + x, oy + y, v)
    return c


# --- Kangaskhan ---

def paw_fist(k):
    """Punho da Kangaskhan: bloco castanho fechado, três garras creme na frente e o antebraço com escamas."""
    c = Cell(k)
    arm = c.poly([(0.5, 11), (10, 9.5), (10, 22.5), (0.5, 21)])
    hand = c.ellipse(15.5, 16, 9.2, 9.4) | c.rect(12, 8, 21, 23)
    c.shade(arm, -0.2, 0.4)
    c.shade(hand)
    for x in (3, 6.5):
        c.line(x, 11, x + 1.2, 21, O, arm)
    for y in (12.6, 18.6):
        c.line(15, y, 24, y, O, hand)
    thumb = c.ellipse(13.5, 22.0, 5.4, 2.6) & hand
    c.fill(thumb, L)
    c.fold(thumb)
    c.fill(c.ellipse(12.4, 9.6, 3.0, 1.0) & hand, W)
    c.outline(arm | hand)
    for y in (10.0, 16.0, 22.0):
        claw = c.poly([(22.4, y - 2.4), (26, y - 1.8), (28.6, y + 0.8), (25.4, y + 2.3), (22.4, y + 2.4)])
        c.fill(claw, A)
        for (x, yy) in claw:
            if (x, yy - 1) not in claw:
                c.raw(x, yy, W)
        c.outline(claw)
    return c


def foot3(k):
    """Pegada de três dedos com garra (a da mãe; pequena, a do filhote), apontada para +x."""
    c = Cell(k)
    sole = c.ellipse(9.5, 16, 7.6, 6.2)
    toes = [c.thick(13, 16 + s * 4.0, 21.5, 16 + s * 8.0, 2.6) for s in (-1, 0, 1)]
    m = sole.union(*toes)
    c.fill(m, S)
    for (x, y) in m:
        if (x, y - 1) not in m or (x - 1, y) not in m:
            c.raw(x, y, O)
        elif (x, y + 1) not in m:
            c.raw(x, y, L)
    c.outline(m, M)
    for s in (-1, 0, 1):
        claw = c.poly([(24.2, 16 + s * 9.4 - 1.3), (29.4, 16 + s * 11.0), (24.2, 16 + s * 9.4 + 1.3)])
        c.fill(claw, O)
        c.outline(claw, M)
    return c


def anger():
    """A veia de raiva dos quadrinhos: quatro ganchos que se encontram."""
    c = Cell(1.0)
    m = set()
    for i in range(4):
        a = math.pi / 2 * i + math.pi / 4
        p = lambda r, d: (16 + math.cos(a + d) * r, 16 + math.sin(a + d) * r)  # noqa: E731
        m |= curve(c, [p(13, -0.42), p(3.2, 0.0), p(13, 0.42)], 1.7, 1.7)
    c.fill(m, M)
    for (x, y) in m:
        if (x, y - 1) not in m:
            c.raw(x, y, L)
    c.outline(m)
    return c


# --- Chansey ---

def egg(k, mad):
    """Ovo em pé (a ponta para −y), rachado; `mad`: a rachadura abre dois olhos vermelhos e a boca em serra."""
    c = Cell(k)
    m = {(x, y) for y in range(C) for x in range(C)
         if ((x - C / 2 + 0.5) / (10.4 * k * (1.0 - 0.20 * ((C / 2 - y) / (13.0 * k)))))**2 + ((y - C / 2 + 0.5) / (13.0 * k))**2 <= 1.0}
    c.shade(m, -0.42, 0.10)
    c.fill(c.ellipse(11.6, 9.8, 2.1, 3.0) & m, W)
    if mad:
        jag = [(5, 15), (8.5, 12.4), (11.5, 15.4), (14.5, 12.6), (17, 15.6), (20.5, 12.4), (23, 15.2), (27, 13.0)]
        low = [(27, 16.6), (23, 20.0), (20, 17.6), (16, 20.6), (12, 17.6), (9, 20.0), (5, 17.0)]
        slot = c.poly(jag + low) & m
        c.fill(slot, B)
        for (x, y) in slot:
            if (x, y - 1) not in slot or (x, y + 1) not in slot:
                c.raw(x, y, O)
        for s in (-1, 1):
            eye = c.poly([(16 + s * 1.6, 17.4), (16 + s * 7.2, 13.8), (16 + s * 7.0, 17.0), (16 + s * 4.0, 18.6)])
            c.fill(eye & m, A)
            c.fill(c.rect(16 + s * 4.6, 15.8, 16 + s * 4.6, 16.4) & m, W)
        c.line(13, 20.4, 11.6, 24.5, O, m)
        c.line(19.6, 11.8, 21.4, 7.6, O, m)
        c.line(21.4, 7.6, 20.0, 5.4, O, m)
        for i in range(5):  # sorriso em serra
            c.line(11.6 + i * 2, 22.4 + (i % 2) * 1.6, 13.6 + i * 2, 22.4 + ((i + 1) % 2) * 1.6, O, m)
    c.outline(m)
    return c


def shell(k, top):
    """Meia casca: a tampa (ponta) ou o fundo, com a quebra em serra e o lado de dentro escuro."""
    c = Cell(k)
    e = {(x, y) for (x, y) in c.ellipse(16, 16, 11, 12)}
    cut = lambda x: C / 2 + (((x // 3) % 2) * 3 - 1.5) * (1 if top else -1)  # noqa: E731
    m = {(x, y) for (x, y) in e if (y < cut(x) if top else y > cut(x))}
    c.shade(m, -0.4, 0.05)
    for (x, y) in m:
        near = (x, y + 1) not in m or (x, y + 2) not in m if top else (x, y - 1) not in m or (x, y - 2) not in m
        if near and abs(y - C / 2) < 4:
            c.raw(x, y, A if False else W)
    c.outline(m)
    return c


def yolk(k):
    """Ovo estourado no chão: clara espalhada em gotas e a gema no meio, com o brilho."""
    c = Cell(k)
    m = c.ellipse(16, 16, 10.4, 7.6)
    if k > 1:  # respingo torto: braços de tamanho e rumo desiguais (iguais, viravam pétalas de margarida) e gotas soltas
        for r, q, a in ((14.6, 2.6, 0.25), (9.4, 4.6, 1.2), (13.2, 1.7, 2.0), (10.0, 4.9, 2.9), (14.6, 2.1, 3.65), (9.0, 4.8, 4.7), (12.6, 1.9, 5.45)):
            m |= c.thick(16, 16, 16 + math.cos(a) * r, 16 + math.sin(a) * r * 0.8, q)
        for x, y, q in ((28.6, 9.0, 1.5), (3.4, 23.6, 1.7), (20.4, 28.6, 1.3)):
            m |= c.ellipse(x, y, q, q * 0.8)
    c.fill(m, A)
    for (x, y) in m:
        if (x, y + 1) not in m or (x, y + 2) not in m:
            c.raw(x, y, B)
        elif (x, y - 1) not in m:
            c.raw(x, y, W)
    y0 = c.ellipse(16, 15.4, 5.4, 4.3)
    c.shade(y0, -0.3, 0.3)
    c.fill(c.ellipse(14.0, 13.6, 1.5, 0.9), W)
    c.outline(y0, S)
    c.outline(m)
    return c


def belly(k):
    """Encontrão: a barriga que empurra o ar, dois arcos grossos com pontas de choque para +x."""
    c = Cell(k)
    for r, w, v in ((14.0, 3.0, M), (8.2, 2.2, L)):
        m = set()
        for i in range(-34, 35):
            a = i / 34 * 1.12
            t = w * (1.0 - (abs(i) / 34.0) ** 2) + 0.4
            m |= c.ellipse(13 + math.cos(a) * r, 16 + math.sin(a) * r, t * 0.8, t * 0.8)
        c.fill(m, v)
        for (x, y) in m:
            if (x + 1, y) not in m or (x + 2, y) not in m:
                c.raw(x, y, W)
            elif (x - 1, y) not in m:
                c.raw(x, y, S)
        c.outline(m)
    return c


def plus(k):
    c = Cell(k)
    m = c.rect(13, 7, 18, 24) | c.rect(7, 13, 24, 18)
    c.fill(m, M)
    for (x, y) in m:
        if (x, y - 1) not in m:
            c.raw(x, y, W)
        elif (x, y + 1) not in m:
            c.raw(x, y, S)
    c.outline(m)
    return c


# --- Scyther ---

def scythe(k):
    """Lâmina do Scyther: o antebraço verde e a foice creme que se curva para +x."""
    c = Cell(k)
    arm = c.thick(3, 24, 9, 17, 2.8)
    outer = c.poly([(6, 18), (7, 9), (13, 3.5), (22, 3.0), (31, 8.5), (23, 7.8), (17, 10.5), (13.5, 15.5), (12.5, 21)])
    c.fill(outer, M)
    for (x, y) in outer:
        if (x, y - 1) not in outer or (x, y - 2) not in outer:
            c.raw(x, y, W)
        elif (x, y + 1) not in outer or (x, y + 2) not in outer or (x + 1, y) not in outer:
            c.raw(x, y, S)
        elif (x, y - 3) not in outer or (x, y - 4) not in outer:
            c.raw(x, y, L)
    c.fill(arm, A)
    for (x, y) in arm:
        if (x + 1, y) not in arm or (x, y + 1) not in arm:
            c.raw(x, y, B)
    knob = c.ellipse(9, 17.5, 3.4, 3.2)
    c.fill(knob, A)
    c.fill(c.ellipse(8.2, 16.4, 1.4, 1.0), L)
    c.outline(outer | arm | knob)
    return c


def crescent(k):
    """Corte de ar: meia-lua fina com a barriga para +x."""
    c = Cell(k)
    m = {(x, y) for (x, y) in c.ellipse(13, 16, 14, 14) if (x, y) not in c.ellipse(7.5, 16, 14, 13.2)}
    c.fill(m, M)
    for (x, y) in m:
        if (x + 1, y) not in m or (x + 2, y) not in m:
            c.raw(x, y, W)
        elif (x + 3, y) not in m or (x + 4, y) not in m:
            c.raw(x, y, L)
        elif (x - 1, y) not in m:
            c.raw(x, y, S)
    c.outline(m)
    return c


def grassbit():
    """Tufo cortado que voa: três folhas juntas."""
    c = Cell(1.0)
    m = c.thick(10, 20, 17, 12, 0.9) | c.thick(12, 20, 21, 15, 0.9) | c.thick(11, 20, 12, 11, 0.8)
    c.fill(m, M)
    for (x, y) in m:
        if (x, y - 1) not in m:
            c.raw(x, y, L)
    c.outline(m)
    return c


# --- Pinsir ---

def pincers(k, half):
    """O par de pinças visto de cima, aberto (`half` 1) ou fechado (0), com os espinhos por dentro, apontado para +x."""
    c = Cell(k)
    bulge = 5.0 + 8.6 * half
    tip = 0.8 + 8.0 * half
    both = set()
    for s in (-1, 1):
        y = lambda v: 16 + s * v  # noqa: E731
        m = curve(c, [(3, y(3.6)), (8, y(bulge + 2.0)), (22, y(bulge + 2.6)), (30, y(tip))], 3.0, 0.7)
        for i, t in enumerate((0.34, 0.56, 0.78)):
            bx = 3 * (1 - t) ** 3 + 24 * (1 - t) ** 2 * t + 66 * (1 - t) * t * t + 30 * t ** 3
            by = 3.6 * (1 - t) ** 3 + 3 * (bulge + 2.0) * (1 - t) ** 2 * t + 3 * (bulge + 2.6) * (1 - t) * t * t + tip * t ** 3
            m |= c.poly([(bx - 1.8, y(by - 0.6)), (bx + 1.0, y(max(0.6, by - 5.2 + i * 0.5))), (bx + 1.8, y(by - 0.6))])
        tube(c, m)
        both |= m
    brow = c.ellipse(3.2, 16, 3.6, 6.4)
    c.fill(brow, A)
    c.fill(c.ellipse(3.0, 13.4, 1.8, 2.0), B)
    c.outline(both | brow)
    return c


def boulder(k):
    """Pedregulho arrancado do chão: facetas grandes, terra e capim presos embaixo."""
    c = Cell(k)
    m = c.poly([(7, 8), (14, 3.6), (22, 5), (28, 11), (27.4, 20), (21, 26.4), (11, 26), (4.6, 19), (4.4, 12)])
    c.shade(m, -0.28, 0.24)
    c.line(14, 4, 12, 12, S, m)
    c.line(12, 12, 5, 15, S, m)
    c.line(12, 12, 20, 15, O, m)
    c.line(20, 15, 27, 12, S, m)
    c.line(20, 15, 18, 25, S, m)
    c.fill(c.ellipse(10.4, 8.4, 2.4, 1.2) & m, W)
    dirt = c.poly([(8, 23), (24, 23), (22, 28), (18, 26.6), (15, 29.5), (12, 26.8), (9, 28)])
    c.fill(dirt, B)
    c.outline(m | dirt)
    return c


NEW = [("BULL_%d_%d" % (f, r), lambda r=r, f=f: tauros(r, (1, 4)[f])) for f in range(2) for r in range(8)] + [
    ("HORNS_X", lambda: horns(1.95)),
    ("HOOF_S", lambda: hoof(0.42)), ("HOOF", lambda: hoof(0.8)), ("HOOF_X", lambda: hoof(1.95)),
    ("LEG", lambda: leg(1.9)), ("SLAB_A", lambda: slab(0.95, False)), ("SLAB_B", lambda: slab(0.95, True)),
    ("FIST", lambda: paw_fist(1.75)), ("FIST_X", lambda: paw_fist(1.98)),
    ("FOOT_S", lambda: foot3(0.38)), ("FOOT", lambda: foot3(0.85)), ("FOOT_X", lambda: foot3(1.6)), ("ANGER", anger),
    ("EGG", lambda: egg(1.5, True)), ("EGG_S", lambda: egg(0.52, False)), ("EGG_M", lambda: egg(0.9, True)),
    ("SHELL_T", lambda: shell(1.1, True)), ("SHELL_B", lambda: shell(1.1, False)), ("YOLK", lambda: yolk(1.75)),
    ("YOLK_S", lambda: yolk(0.5)), ("BELLY", lambda: belly(1.8)), ("PLUS", lambda: plus(0.62)),
    ("SCYTHE", lambda: scythe(1.6)), ("SCYTHE_X", lambda: scythe(1.98)), ("AIR", lambda: crescent(0.6)),
    ("CUT", grassbit),
    ("PINCER_O", lambda: pincers(1.9, 1.0)), ("PINCER_M", lambda: pincers(1.9, 0.45)),
    ("BOULDER", lambda: boulder(1.7)),
]
SPRITES = list(brock.SPRITES) + NEW


def main():
    rows = (len(SPRITES) + COLS - 1) // COLS
    img = Image.new("RGBA", (C * COLS, C * rows), (0, 0, 0, 0))
    pre = Image.new("RGBA", (C * COLS, C * rows), (124, 78, 52, 255))
    first = len(brock.SPRITES)
    for i, (_name, fn) in enumerate(SPRITES):
        cell = fn()
        ox, oy = (i % COLS) * C, (i // COLS) * C
        for y in range(C):
            for x in range(C):
                v = cell.g[y][x]
                if v:
                    img.putpixel((ox + x, oy + y), (v * 16, 0, 0, 255))
                    pre.putpixel((ox + x, oy + y), base.PREVIEW[v])
    out = os.path.join(ROOT, "assets/vfx/safari_motifs.png")
    img.save(out)
    print("salvo", out, img.size, len(SPRITES), "motivos")
    if "--consts" in sys.argv:
        for i, (name, _fn) in enumerate(NEW):
            print("const int ZS_%s = %d;" % (name, first + i))
    if "--preview" in sys.argv:
        p = sys.argv[sys.argv.index("--preview") + 1]
        top = first // COLS * C
        pre.crop((0, top, pre.width, pre.height)).resize((pre.width * 3, (pre.height - top) * 3), Image.NEAREST).save(os.path.join(p, "motifs.png"))


if __name__ == "__main__":
    main()
