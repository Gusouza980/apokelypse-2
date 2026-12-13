#!/usr/bin/env python3
"""Atlas de motivos em pixel art dos golpes do Bruno (plano docs/plans/2026-12-12-elite-quatro-ataques.md §17).

Gera assets/vfx/elite_bruno_motifs.png: células de 64×64 pixels de arte, 8 por linha, cada uma com um desenho
reconhecível (luva, punho, perna com pé, pegada, estrela de impacto, nuvem de poeira, pedras, ponta da cauda, mão aberta,
mão em cutelo, lasca, chama, cristal, raio, gomo do Onix, cratera). Os desenhos grandes são feitos de novo no tamanho
certo (mesmas formas × 2 ou × 2,4, contorno sempre de 1 pixel), não ampliados: nada de pixel dobrado na tela.
O canal vermelho guarda o ÍNDICE de cor × 16 (0 vazio, 1 contorno, 2 sombra, 3 meio, 4 luz, 5 brilho, 6 acento A,
7 acento B); o shader (shaders/elite_bruno.gdshaderinc, br_spr) troca o índice pela rampa do golpe (luva vermelha,
pedra, aço, pele do Hitmonlee, pele do Machamp, fogo, gelo, trovão, poeira, impacto). Os desenhos apontam para +x; o
shader gira para a direção do golpe.

A ordem das células é a dos S_* do shader (--consts imprime). Uso:
  python3 tools/make_elite_bruno_motifs.py [--preview arquivo.png] [--consts]
Depois: godot --headless --path . --import
"""
import math
import os
import sys

from PIL import Image

C = 64
COLS = 8
O, S, M, L, W, A, B = 1, 2, 3, 4, 5, 6, 7


class Cell:
    """Célula de 64×64. As formas são dadas num espaço de 32×32 (centro em 16) e saem × `k` em volta do centro."""

    def __init__(self, k=1.0):
        self.k = k
        self.g = [[0] * C for _ in range(C)]

    def tx(self, v):
        return C / 2 + (v - 16.0) * self.k

    # --- máscaras (conjuntos de pixels da célula) ---

    def ellipse(self, cx, cy, rx, ry):
        cx, cy, rx, ry = self.tx(cx), self.tx(cy), rx * self.k, ry * self.k
        return {(x, y) for y in range(C) for x in range(C) if ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1.0}

    def poly(self, pts):
        pts = [(self.tx(x), self.tx(y)) for (x, y) in pts]
        out = set()
        n = len(pts)
        for y in range(C):
            for x in range(C):
                inside = False
                px, py = x + 0.001, y + 0.001
                j = n - 1
                for i in range(n):
                    xi, yi = pts[i]
                    xj, yj = pts[j]
                    if (yi > py) != (yj > py) and px < (xj - xi) * (py - yi) / (yj - yi) + xi:
                        inside = not inside
                    j = i
                if inside:
                    out.add((x, y))
        return out

    def rect(self, x0, y0, x1, y1):
        a, b = int(round(self.tx(x0))), int(round(self.tx(y0)))
        c, d = int(round(self.tx(x1 + 1))) - 1, int(round(self.tx(y1 + 1))) - 1
        return {(x, y) for y in range(b, d + 1) for x in range(a, c + 1)}

    def thick(self, x0, y0, x1, y1, r):
        out = set()
        n = int(max(abs(x1 - x0), abs(y1 - y0)) * 2) + 1
        for i in range(n + 1):
            t = i / n
            out |= self.ellipse(x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, r, r)
        return out

    def star(self, cx, cy, n, r_out, r_in, rot=0.0):
        pts = []
        for i in range(n * 2):
            r = r_out if i % 2 == 0 else r_in
            a = rot + math.pi * i / n
            pts.append((cx + math.cos(a) * r, cy + math.sin(a) * r))
        return self.poly(pts)

    # --- pintura ---

    def raw(self, x, y, v):
        if 0 <= x < C and 0 <= y < C:
            self.g[y][x] = v

    def get(self, x, y):
        return self.g[y][x] if 0 <= x < C and 0 <= y < C else 0

    def put(self, x, y, v):
        """Um pixel do espaço de 32 (um bloco de k × k na célula)."""
        self.fill(self.rect(x, y, x, y), v)

    def fill(self, mask, v):
        for (x, y) in mask:
            self.raw(x, y, v)

    def shade(self, mask, lo=-0.3, hi=0.3, lx=-0.55, ly=-0.85):
        """Luz de cima à esquerda: luz, meio e sombra pelos limiares; a borda de baixo/direita fica em sombra."""
        if not mask:
            return
        xs = [p[0] for p in mask]
        ys = [p[1] for p in mask]
        cx = (min(xs) + max(xs)) / 2.0
        cy = (min(ys) + max(ys)) / 2.0
        hw = max(1.0, (max(xs) - min(xs)) / 2.0)
        hh = max(1.0, (max(ys) - min(ys)) / 2.0)
        for (x, y) in mask:
            v = (x - cx) / hw * lx + (y - cy) / hh * ly
            c = L if v > hi else (S if v < lo else M)
            if c != S and ((x + 1, y) not in mask or (x, y + 1) not in mask) and v < hi:
                c = S
            self.raw(x, y, c)

    def outline(self, mask, v=O):
        for (x, y) in mask:
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                if (x + dx, y + dy) not in mask and self.get(x + dx, y + dy) == 0:
                    self.raw(x + dx, y + dy, v)

    def line(self, x0, y0, x1, y1, v, only=None):
        x0, y0, x1, y1 = self.tx(x0), self.tx(y0), self.tx(x1), self.tx(y1)
        n = int(max(abs(x1 - x0), abs(y1 - y0)))
        for i in range(n + 1):
            t = i / n if n else 0.0
            x = int(round(x0 + (x1 - x0) * t))
            y = int(round(y0 + (y1 - y0) * t))
            if only is None or (x, y) in only:
                self.raw(x, y, v)

    def fold(self, part, top=O, low=S):
        """Dobra de uma parte por cima de outra (polegar): contorno em cima, sombra embaixo e à direita."""
        for (x, y) in part:
            if (x, y - 1) not in part:
                self.raw(x, y, top)
            elif (x, y + 1) not in part or (x + 1, y) not in part:
                self.raw(x, y, low)


# --- Desenhos (apontam para +x) ---

def glove(k):
    """Luva de boxe de lado: punho redondo, polegar marcado, punho da luva (acento) com cadarço."""
    c = Cell(k)
    mitt = c.ellipse(19.5, 15.5, 9.4, 8.2) | c.ellipse(21.0, 17.0, 8.0, 7.0)
    cuff = c.rect(4, 11, 10, 20)
    c.shade(mitt)
    c.fill(cuff, A)
    for y in (13, 16, 19):
        c.line(5, y, 10, y, B, cuff)
    thumb = c.ellipse(17.5, 20.6, 4.8, 2.4) & mitt
    c.fill(thumb, M)
    c.fold(thumb)
    c.fill(c.ellipse(16.0, 10.2, 2.6, 1.0) & mitt, W)
    c.outline(mitt | cuff)
    return c


def fist(k):
    """Punho nu (Machamp): bloco de quatro dedos com os nós marcados, polegar por baixo e o pulso."""
    c = Cell(k)
    hand = c.poly([(11, 8), (23, 7), (27, 10), (27, 22), (23, 25), (11, 24), (9, 21), (9, 11)])
    wrist = c.rect(3, 11, 9, 21)
    c.shade(hand)
    c.shade(wrist, -0.2, 0.5)
    for y in (12.5, 16.5, 20.5):
        c.line(18, y, 27, y, O, hand)  # dedos
    c.line(18, 9, 18, 23, S, hand)  # nós
    thumb = c.ellipse(15.5, 21.0, 5.0, 2.6) & hand
    c.fill(thumb, L)
    c.fold(thumb)
    c.fill(c.ellipse(13.0, 9.6, 2.0, 0.8) & hand, W)
    c.fill(c.ellipse(21.0, 9.2, 1.2, 0.7) & hand, W)
    c.outline(hand | wrist)
    return c


def foot(k):
    """Perna e pé do Hitmonlee num chute: a canela enfaixada (acento A) vem de −x, o calcanhar redondo e o pé erguido
    para a frente, com três garras claras na ponta (o pé de três dedos dele)."""
    c = Cell(k)
    leg = c.rect(1, 12, 15, 20)
    body = c.ellipse(17.5, 18.5, 5.2, 5.2) | c.thick(18.0, 17.0, 24.5, 10.5, 4.3)
    c.shade(body, -0.3, 0.3)
    c.shade(leg, -0.3, 0.4)
    for x in (4, 9, 14):
        c.fill(c.rect(x, 12, x, 20) & leg, A)
        c.line(x + 1, 12, x + 1, 21, B, leg)
    c.outline(body | leg)
    for ang in (-80, -45, -10):
        a = math.radians(ang)
        bx, by = 25.0 + math.cos(a) * 3.6, 10.0 + math.sin(a) * 3.6
        px, py = -math.sin(a) * 1.5, math.cos(a) * 1.5
        claw = c.poly([(bx - px, by - py), (bx + math.cos(a) * 4.4, by + math.sin(a) * 4.4), (bx + px, by + py)])
        c.fill(claw, A)
        c.outline(claw)
    c.fill(c.ellipse(19.5, 13.0, 1.8, 1.0) & body, W)
    return c


def sole(k):
    """Pegada vista de cima: planta e três garras (marca de onde o pé pousa)."""
    c = Cell(k)
    pad = c.ellipse(13.0, 16.0, 8.5, 5.6) | c.ellipse(6.0, 16.0, 3.6, 3.4)
    c.shade(pad)
    c.outline(pad)
    for (x0, y0) in ((23, 10), (25, 16), (23, 22)):
        toe = c.ellipse(x0, y0, 2.6, 1.9)
        c.shade(toe)
        c.outline(toe)
    return c


def pow_star(big, k):
    """Estrela de impacto de quadrinho: coroa de pontas oca (o chão aparece no meio) e, no quadro 0, o miolo claro."""
    c = Cell(k)
    cx = C / 2 - 0.5
    w = 3.2 / k  # coroa de ~3 pixels em qualquer tamanho
    if not big:
        outer = c.star(15.5, 15.5, 9, 13.5, 7.5, 0.2)
        inner = c.star(15.5, 15.5, 9, 13.5 - w * 1.3, 7.5 - w * 0.75, 0.2)
        ring = outer - inner
        c.fill(ring, L)
        for (x, y) in ring:
            if (x - cx) ** 2 + (y - cx) ** 2 > (9.5 * k) ** 2:
                c.raw(x, y, M)
        c.outline(outer)
        core = c.star(15.5, 15.5, 4, 5.0, 2.0, 0.0)
        c.fill(core, W)
        c.outline(core, S)
    else:
        outer = c.star(15.5, 15.5, 11, 15.4, 9.5, 0.5)
        inner = c.star(15.5, 15.5, 11, 15.4 - w * 0.9, 9.5 - w * 0.55, 0.5)
        c.fill(outer - inner, M)
        c.outline(outer, S)
        for i in range(8):
            a = 0.3 + math.tau * i / 8
            c.put(15.5 + math.cos(a) * 5, 15.5 + math.sin(a) * 5, W)
    return c


def dust(frame):
    """Nuvem de poeira em três quadros: nasce pequena, incha, desmancha em pontilhado."""
    c = Cell()
    if frame == 0:
        m = c.ellipse(13, 18, 4, 3.4) | c.ellipse(18, 17, 4.4, 4) | c.ellipse(16, 14, 3.4, 3)
    elif frame == 1:
        m = (c.ellipse(10, 19, 5, 4.4) | c.ellipse(17, 19, 6, 5) | c.ellipse(22, 18, 4.4, 4) | c.ellipse(14, 13, 5, 4.4)
             | c.ellipse(20, 13, 4, 3.6))
    else:
        m = (c.ellipse(8, 20, 5, 4) | c.ellipse(16, 20, 6.5, 5) | c.ellipse(24, 19, 5, 4) | c.ellipse(12, 12, 5.5, 4.4)
             | c.ellipse(21, 11, 5, 4))
    c.shade(m, -0.5, 0.0)
    for (x, y) in m:
        if (x, y - 1) not in m and (x, y - 2) not in m and frame < 2:
            c.raw(x, y, W)
    if frame == 2:
        for (x, y) in m:
            if (x + y) % 2 == 0 or ((x * 3 + y * 5) % 7 == 0):
                c.raw(x, y, 0)
    else:
        c.outline(m)
    return c


def rock(size, k=1.0):
    """Pedra de facetas: luz em cima à esquerda, sombra embaixo à direita, uma trinca."""
    c = Cell(k)
    if size == 2:
        pts = [(8, 9), (15, 5), (23, 7), (27, 14), (25, 22), (18, 26), (9, 24), (5, 17)]
    elif size == 1:
        pts = [(11, 12), (16, 9), (21, 11), (23, 16), (20, 21), (13, 21), (10, 17)]
    else:
        pts = [(13, 14), (17, 12), (20, 15), (18, 19), (14, 19)]
    m = c.poly(pts)
    c.shade(m, -0.25, 0.25)
    if size == 2:
        c.line(15, 6, 13, 13, O, m)
        c.line(13, 13, 17, 17, O, m)
        c.line(17, 17, 16, 22, S, m)
        if k > 1.5:
            c.line(13, 13, 8, 15, S, m)
            c.line(17, 17, 23, 16, O, m)
        c.fill(c.ellipse(11.0, 10.5, 2.0, 1.0) & m, W)
    elif size == 1:
        c.line(16, 10, 15, 15, O, m)
        c.put(13, 13, W)
    else:
        c.put(15, 14, W)
    c.outline(m)
    return c


def tail_tip():
    """Ponta da cauda do Onix: cone de três gomos que afina para +x."""
    c = Cell()
    m = c.poly([(2, 8), (12, 9), (21, 12), (29, 15.5), (21, 20), (12, 23), (2, 24)])
    c.shade(m, -0.25, 0.3)
    for x, (y0, y1) in ((10, (9, 23)), (19, (11, 21))):
        c.line(x, y0, x - 1, y1, O, m)
        c.line(x + 1, y0, x, y1, L, m)
    for p in ((4, 10), (5, 10), (6, 10), (13, 11), (14, 11), (22, 14)):
        c.put(p[0], p[1], W)
    c.outline(m)
    return c


def open_hand(k):
    """Mão aberta em garra (Submissão): palma e quatro dedos separados que se curvam para +x, polegar por baixo."""
    c = Cell(k)
    m = c.ellipse(9.0, 16.0, 6.4, 7.4)
    for ang in (-58, -20, 20, 58):
        a = math.radians(ang)
        x1, y1 = 9.0 + math.cos(a) * 15.0, 16.0 + math.sin(a) * 13.0
        m |= c.thick(9.0 + math.cos(a) * 4.0, 16.0 + math.sin(a) * 5.0, x1, y1, 2.1)
        m |= c.thick(x1, y1, x1 + 3.4, y1 + (2.6 if ang < 0 else -2.6), 1.7)  # ponta dobrada para dentro
    m |= c.thick(5, 21, 2.5, 26.5, 2.0)
    c.shade(m)
    c.outline(m)
    c.fill(c.ellipse(7.0, 11.6, 1.6, 0.8) & m, W)
    return c


def chop(k):
    """Mão em cutelo (Golpe Cruzado): palma reta de lado, dedos juntos, polegar dobrado."""
    c = Cell(k)
    m = c.poly([(3, 11), (20, 10), (27, 12), (30, 15.5), (27, 19), (20, 21), (3, 20)])
    c.shade(m, -0.25, 0.3)
    c.line(15, 13.5, 28, 14.5, O, m)
    c.line(15, 18, 27, 17, S, m)
    thumb = c.ellipse(11.0, 20.0, 4.6, 2.2)
    c.fill(thumb & m, L)
    c.outline(m | thumb)
    c.fill(thumb - m, M)
    c.fill(c.rect(3, 11, 6, 20) & m, M)  # o pulso
    c.fill(c.rect(7, 11, 7, 20) & m, S)
    c.fill(c.ellipse(11.0, 12.2, 2.0, 0.8) & m, W)
    return c


def spike():
    """Lasca pontuda em pé (Pedras Furtivas)."""
    c = Cell()
    m = c.poly([(16, 2), (21, 11), (22, 22), (17, 29), (11, 23), (10, 12)])
    c.shade(m, -0.2, 0.2, -0.9, -0.3)
    c.line(16, 3, 15, 16, O, m)
    c.line(15, 16, 17, 28, S, m)
    for p in ((13, 10), (13, 11), (12, 13)):
        c.put(p[0], p[1], W)
    c.outline(m)
    return c


def small_star():
    c = Cell()
    m = c.star(15.5, 15.5, 5, 6.0, 2.6, -math.pi / 2)
    c.fill(m, L)
    c.fill(c.ellipse(15.5, 15.5, 1.6, 1.6), W)
    c.outline(m)
    return c


def flame(frame):
    c = Cell(0.6)
    lean = 0 if frame == 0 else 5
    m = c.poly([(16 + lean, 3), (20, 10), (23, 17), (22, 24), (17, 28), (11, 26), (9, 20), (11, 13), (14, 9)])
    core = c.poly([(16 + lean * 0.5, 12), (19, 18), (18, 24), (15, 25), (12, 21), (13, 16)])
    c.fill(m, M)
    c.fill(m - c.ellipse(16, 14, 4.6, 9.5), S)
    c.fill(core & m, L)
    c.fill(c.ellipse(15.5, 22.0, 1.6, 1.6), W)
    c.outline(m)
    return c


def crystal():
    c = Cell(0.6)
    m = c.poly([(16, 2), (22, 9), (22, 22), (16, 30), (10, 22), (10, 9)])
    c.shade(m, -0.2, 0.2, -0.9, -0.3)
    c.line(16, 9, 16, 23, L, m)
    c.line(13.5, 12, 13.5, 18, W, m)
    c.outline(m)
    return c


def bolt(k):
    c = Cell(k)
    m = c.poly([(19, 2), (8, 17), (15, 17), (10, 30), (24, 12), (17, 12), (23, 2)])
    c.fill(m, M)
    for (x, y) in m:
        if (x - 1, y) not in m:
            c.raw(x, y, L)
        if (x + 1, y) not in m:
            c.raw(x, y, S)
    c.outline(m)
    return c


def segment():
    """Gomo do corpo do Onix: pedregulho redondo."""
    c = Cell()
    m = c.ellipse(15.5, 15.5, 8.4, 8.4)
    c.shade(m, -0.3, 0.3)
    for p in ((11, 10), (12, 9), (13, 9), (10, 12)):
        c.put(p[0], p[1], W)
    c.line(17, 12, 19, 16, S, m)
    c.line(19, 16, 17, 20, S, m)
    c.outline(m)
    return c


def crater(k):
    """Cratera: buraco escuro e cinco rachaduras grossas com a borda clara (decalque que fica depois do impacto)."""
    c = Cell(k)
    for i in range(5):
        a = 0.5 + math.tau * i / 5
        x, y = 15.5 + math.cos(a) * 3.0, 15.5 + math.sin(a) * 2.2
        for s in range(3):
            a2 = a + ((i + s) % 2 * 2 - 1) * 0.5
            nx, ny = x + math.cos(a2) * 4.0, y + math.sin(a2) * 3.2
            c.line(x, y - 1.0 / k, nx, ny - 1.0 / k, M)
            c.line(x, y, nx, ny, O)
            if s == 0:
                c.line(x, y + 1.0 / k, nx, ny + 1.0 / k, O)
            x, y = nx, ny
    c.fill(c.ellipse(15.5, 15.5, 4.4, 3.2), O)
    c.fill(c.ellipse(15.5, 16.2, 3.0, 1.8), S)
    return c


XL = 2.4  # o maior que cabe na célula
# Variantes maiores logo depois da base: o shader soma 1 (× 2) ou 2 (× 2,4) ao índice (br_spr).
SPRITES = [
    ("GLOVE", lambda: glove(1)), ("GLOVE_2", lambda: glove(2)), ("GLOVE_X", lambda: glove(XL)),
    ("FIST", lambda: fist(1)), ("FIST_2", lambda: fist(2)),
    ("FOOT", lambda: foot(1)), ("FOOT_2", lambda: foot(2)), ("SOLE_2", lambda: sole(2)),
    ("POW_A", lambda: pow_star(False, 1)), ("POW_A2", lambda: pow_star(False, 2)), ("POW_AX", lambda: pow_star(False, XL)),
    ("POW_B", lambda: pow_star(True, 1)), ("POW_B2", lambda: pow_star(True, 2)), ("POW_BX", lambda: pow_star(True, 2.05)),
    ("DUST0", lambda: dust(0)), ("DUST1", lambda: dust(1)), ("DUST2", lambda: dust(2)),
    ("ROCK_L", lambda: rock(2)), ("ROCK_L2", lambda: rock(2, 1.5)), ("ROCK_M", lambda: rock(1)), ("ROCK_S", lambda: rock(0)),
    ("TAIL", tail_tip), ("HAND", lambda: open_hand(1)), ("HAND_2", lambda: open_hand(2)), ("CHOP_2", lambda: chop(2)),
    ("SPIKE", spike), ("STAR", small_star), ("FLAME0", lambda: flame(0)), ("FLAME1", lambda: flame(1)),
    ("CRYSTAL", crystal), ("BOLT", lambda: bolt(0.62)), ("BOLT_2", lambda: bolt(1.3)), ("SEG", segment),
    ("CRATER_2", lambda: crater(2)), ("CRATER_X", lambda: crater(XL)),
]

PREVIEW = {0: (0, 0, 0, 0), O: (26, 18, 10, 255), S: (150, 60, 40, 255), M: (216, 120, 80, 255), L: (255, 190, 140, 255),
           W: (255, 250, 220, 255), A: (255, 242, 176, 255), B: (190, 160, 110, 255)}


def main():
    rows = (len(SPRITES) + COLS - 1) // COLS
    img = Image.new("RGBA", (C * COLS, C * rows), (0, 0, 0, 0))
    pre = Image.new("RGBA", (C * COLS, C * rows), (90, 74, 58, 255))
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
    out = os.path.join(root, "assets/vfx/elite_bruno_motifs.png")
    img.save(out)
    print("salvo", out, img.size, len(SPRITES), "motivos")
    if "--consts" in sys.argv:
        for i, (name, _fn) in enumerate(SPRITES):
            print("const int S_%s = %d;" % (name, i))
    if "--preview" in sys.argv:
        p = sys.argv[sys.argv.index("--preview") + 1]
        pre.resize((pre.width * 3, pre.height * 3), Image.NEAREST).save(p)
        print("prévia", p)


if __name__ == "__main__":
    main()
