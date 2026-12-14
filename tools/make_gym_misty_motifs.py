#!/usr/bin/env python3
"""Atlas de motivos em pixel art dos golpes da Misty (plano docs/plans/2026-12-14-lideres-padrao-elite.md, fatia M1v).

Gera assets/vfx/gym_misty_motifs.png no formato dos atlas da Liga (tools/make_elite_bruno_motifs.py: células de 64×64
pixels de arte, 8 por linha, índice de cor × 16 no vermelho). As primeiras células são AS MESMAS do Brock, na mesma ordem
(que por sua vez repete as do Bruno): estrela de impacto, nuvens, gota e respingo servem aqui sem cópia. Depois vêm os
desenhos só dela: estrela amarela (2 giros), estrela ninja do Starmie (2 giros), brilhos, orbe d'água, espiral e raio da
dor de cabeça, a joia vermelha do núcleo, a cruz da cura, a coroa de respingo (2 quadros), bolhas pequenas, a cabeça do jato, a onda
que enrola (2 quadros) e a divisa dourada do vão.

A ordem das células novas é a dos MS_* de shaders/gym_misty.gdshaderinc (--consts imprime). Uso:
  python3 tools/make_gym_misty_motifs.py [--preview arquivo.png] [--consts]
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


def star(rot, k=1.0):
    """Estrela de 5 pontas (Estrelas): miolo claro, pontas na cor, contorno."""
    c = Cell(k)
    m = c.star(16, 16, 5, 5.6, 2.5, rot)
    c.fill(m, M)
    c.fill(c.star(16, 16, 5, 3.0, 1.5, rot) & m, L)
    for (x, y) in m:
        if (x + 1, y) not in m or (x, y + 1) not in m:
            c.raw(x, y, S)
    c.put(15, 15, W)
    c.outline(m)
    return c


def shuriken(rot):
    """Estrela ninja do Starmie: duas estrelas de 5 pontas cruzadas (a de trás mais escura) e a joia no meio (acento A)."""
    c = Cell(1.0)
    back = c.star(16, 16, 5, 12.5, 5.0, rot + math.pi / 5.0)
    front = c.star(16, 16, 5, 14.0, 5.6, rot)
    c.fill(back, S)
    c.shade(front, -0.25, 0.3)
    for i in range(5):
        a = rot + 2.0 * math.pi * i / 5.0
        c.line(16 + math.cos(a) * 5.0, 16 + math.sin(a) * 5.0, 16 + math.cos(a) * 12.0, 16 + math.sin(a) * 12.0, L, front)
    ring = c.ellipse(16, 16, 4.6, 4.6)
    gem = c.ellipse(16, 16, 3.2, 3.2)
    c.fill(ring, B)
    c.fill(gem, A)
    c.put(15, 15, W)
    c.outline(back | front)
    return c


def spark(r):
    """Brilho de 4 pontas (cruz fina com o miolo branco)."""
    c = Cell()
    for d in range(-r, r + 1):
        v = W if abs(d) <= r // 2 else L
        c.raw(32 + d, 32, v)
        c.raw(32, 32 + d, v)
    if r >= 3:
        for (dx, dy) in ((1, 1), (-1, 1), (1, -1), (-1, -1)):
            c.raw(32 + dx, 32 + dy, M)
    return c


def orb(k):
    """Orbe d'água: bola com o brilho em cima, um redemoinho claro por dentro e a sombra embaixo."""
    c = Cell(k)
    m = c.ellipse(16, 16, 6.0, 6.0)
    c.shade(m, -0.25, 0.35)
    c.fill(c.ellipse(13.6, 13.4, 1.6, 1.2) & m, W)
    c.line(13, 18, 16, 19.4, L, m)
    c.line(16, 19.4, 19, 17.6, L, m)
    c.outline(m)
    return c


def swirl():
    """Espiral da confusão (Dor de Cabeça): uma volta e meia, traço de 1 pixel, ponta clara."""
    c = Cell()
    n = 70
    for i in range(n):
        t = i / (n - 1.0)
        a = t * math.pi * 3.2
        r = 1.0 + t * 7.0
        x = int(round(32 + math.cos(a) * r))
        y = int(round(32 + math.sin(a) * r))
        c.raw(x, y, L if t < 0.3 else (M if t < 0.75 else S))
    m = {(x, y) for y in range(C) for x in range(C) if c.g[y][x]}
    c.outline(m)
    return c


def zig():
    """Raio da dor: ziguezague curto que aponta para +x (de fora para a cabeça)."""
    c = Cell()
    pts = [(6, 13), (12, 19), (16, 13), (22, 19), (27, 15)]
    m = set()
    for i in range(len(pts) - 1):
        m |= c.thick(pts[i][0], pts[i][1], pts[i + 1][0], pts[i + 1][1], 1.1)
    c.fill(m, M)
    for (x, y) in m:
        if (x, y - 1) not in m:
            c.raw(x, y, L)
    c.outline(m)
    return c


def gem(k):
    """Núcleo do Starmie: joia vermelha facetada (8 lados) com o brilho em cima à esquerda."""
    c = Cell(k)
    m = c.star(16, 16, 4, 6.0, 5.2, math.pi / 8.0)
    c.shade(m, -0.2, 0.25)
    inner = c.star(16, 16, 4, 3.4, 3.0, math.pi / 8.0)
    c.fill(inner & m, L)
    c.fill(c.ellipse(14.4, 14.2, 1.3, 1.0) & m, W)
    c.outline(m)
    return c


def cross():
    """Cruz da cura (+) de 5×5 com contorno."""
    c = Cell()
    m = c.rect(15, 13, 16, 18) | c.rect(13, 15, 18, 16)
    c.fill(m, L)
    c.fill(c.rect(15, 15, 16, 16), W)
    c.outline(m)
    return c


def wet(c, m):
    """Sombra de água: corpo no meio-tom, luz nas bordas de cima e da esquerda, sombra nas de baixo e da direita."""
    for (x, y) in m:
        v = M
        if (x - 1, y) not in m or (x, y - 1) not in m:
            v = L
        if (x + 1, y) not in m or (x, y + 1) not in m:
            v = S
        c.raw(x, y, v)


def crown(frame, k):
    """Coroa de respingo vista de cima em 3/4: o arco d'água da frente e cinco línguas que abrem em leque, largas no pé
    e finas na ponta, com a gota em cima; atrás, gotas soltas. No quadro 1 o arco alarga, as línguas baixam e as gotas
    se soltam."""
    c = Cell(k)
    cx, cy = 16.0, 20.0
    rx, ry = (10.5, 4.2) if frame == 0 else (12.0, 5.0)
    arc = (c.ellipse(cx, cy, rx, ry) - c.ellipse(cx, cy - 1.2, rx - 1.6, ry - 0.6)) & c.rect(0, int(cy), 31, 31)
    m = set(arc)
    tips = []
    for i in range(5):
        a = math.pi * (i + 0.5) / 5.0  # só a metade da frente
        bx, by = cx + math.cos(a) * (rx - 0.8), cy + math.sin(a) * (ry - 0.6)
        h = (8.0 + 4.0 * math.sin(a)) * (1.0 if frame == 0 else 0.55)
        lean = math.cos(a) * (5.0 if frame == 0 else 5.5)
        tx, ty = bx + lean, by - h
        mx, my = bx + lean * 0.35, by - h * 0.6  # a língua curva para fora
        m |= c.poly([(bx - 2.0, by), (mx - 1.2, my), (tx - 0.5, ty), (tx + 0.5, ty), (mx + 1.2, my), (bx + 2.0, by)])
        dx, dy = (tx, ty) if frame == 0 else (tx + lean * 0.35, ty - 3.0)
        m |= c.ellipse(dx, dy, 1.7, 2.0)
        tips.append((dx, dy))
    for (x, y) in ((9.0, 9.0), (16.0, 6.5), (23.0, 9.0)) if frame == 0 else ((6.5, 6.0), (16.0, 3.0), (25.5, 6.0), (12.0, 9.5), (20.0, 9.5)):
        m |= c.ellipse(x, y, 1.3, 1.6)  # gotas soltas atrás
        tips.append((x, y))
    wet(c, m)
    for (dx, dy) in tips:
        c.put(int(round(dx - 0.6)), int(round(dy - 0.8)), W)
    c.outline(m)
    return c


def wave(frame):
    """Onda de lado que avança para +x: o dorso sobe e a crista enrola na frente, com a espuma em cima e gotas que caem.
    (Surfar: uma fileira delas, em pé, ao longo da muralha.)"""
    c = Cell()
    up = 0.0 if frame == 0 else -1.5
    body = c.poly([(3, 27), (6, 20), (10, 13 + up), (15, 8 + up), (21, 6 + up), (26, 8 + up), (28.5, 12 + up), (26.5, 14.5 + up),
                   (23.5, 12 + up), (20.5, 12 + up), (18.5, 15), (18.5, 20), (20.5, 24), (25, 27)])
    wet(c, body)
    c.line(8, 23, 12, 14 + up, L, body)
    c.line(12, 14 + up, 18, 9.5 + up, L, body)
    c.line(12, 25, 15, 17, S, body)
    foam = set()
    for (x, y) in body:
        if x > 22 and ((x, y - 1) not in body or (x, y - 2) not in body):
            foam.add((x, y))  # a espuma em cima do dorso
    blobs = c.ellipse(27.2, 12.6 + up, 2.4, 2.2) | c.ellipse(24.6, 15.6 + up, 1.5, 1.4)
    drops = c.ellipse(29.5, 17.5 + up * 0.4, 1.0, 1.3) | c.ellipse(27.0, 20.0, 0.9, 1.1)
    if frame == 1:
        drops |= c.ellipse(30.5, 21.5, 0.8, 1.0)
    c.fill(foam | blobs | drops, W)
    for (x, y) in blobs | drops:
        if (x + 1, y) not in (blobs | drops | body) or (x, y + 1) not in (blobs | drops | body):
            c.raw(x, y, L)
    c.outline(body | blobs | drops)
    return c


def arrow():
    """Divisa grossa que aponta para +x (o vão seguro do Surfar): dourada (acento B), com contorno."""
    c = Cell()
    m = c.poly([(9, 8), (13, 8), (22, 16), (13, 24), (9, 24), (18, 16)])
    c.fill(m, B)
    for (x, y) in m:
        if (x, y - 1) not in m and y < 32:
            c.raw(x, y, W)
    c.outline(m)
    return c


def bubble(r):
    """Bolha pequena: aro com o brilho em cima à esquerda e o miolo vazado."""
    c = Cell()
    ring = c.ellipse(16, 16, r, r) - c.ellipse(16, 16, r - 1.0, r - 1.0)
    for (x, y) in ring:
        c.raw(x, y, L if (x - 32) + (y - 32) < 0 else M)
    if r >= 3:
        c.put(16 - int(r * 0.45), 16 - int(r * 0.45), W)
    c.outline(c.ellipse(16, 16, r, r))
    for (x, y) in c.ellipse(16, 16, r - 1.0, r - 1.0):
        if c.g[y][x] == O:
            c.raw(x, y, 0)
    return c


def jet_head(k):
    """Cabeça do jato d'água: a ponta arredondada que avança para +x, com a espuma na frente e dois filetes para trás."""
    c = Cell(k)
    m = c.ellipse(20, 16, 7.0, 6.4) | c.poly([(4, 12.4), (20, 9.6), (20, 22.4), (4, 19.6)])
    c.shade(m, -0.3, 0.25)
    for (x, y) in m:
        if (x + 1, y) not in m or ((x + 2, y) not in m and x > 20 * k):
            c.raw(x, y, W)
    c.line(6, 14, 18, 13, L, m)
    c.line(6, 18, 18, 19, S, m)
    for p in ((22, 13), (24, 16), (21, 19)):
        c.put(p[0], p[1], W)
    c.outline(m)
    return c


SPRITES = list(brock.SPRITES) + [
    ("STAR_A", lambda: star(-math.pi / 2.0)), ("STAR_B", lambda: star(-math.pi / 2.0 + math.pi / 5.0)),
    ("SHURI_A", lambda: shuriken(-math.pi / 2.0)), ("SHURI_B", lambda: shuriken(-math.pi / 2.0 + math.pi / 5.0)),
    ("SPARK", lambda: spark(4)), ("SPARK_S", lambda: spark(2)),
    ("ORB", lambda: orb(1.0)), ("ORB_L", lambda: orb(1.8)),
    ("SWIRL", swirl), ("ZIG", zig), ("GEM", lambda: gem(0.8)), ("CROSS", cross),
    ("CROWN0", lambda: crown(0, 1.5)), ("CROWN1", lambda: crown(1, 1.5)),
    ("BUB", lambda: bubble(4.5)), ("BUB_S", lambda: bubble(2.5)),
    ("JET", lambda: jet_head(1.25)), ("JET_L", lambda: jet_head(1.6)),
    ("WAVE0", lambda: wave(0)), ("WAVE1", lambda: wave(1)), ("ARROW", arrow),
]


def main():
    rows = (len(SPRITES) + COLS - 1) // COLS
    img = Image.new("RGBA", (C * COLS, C * rows), (0, 0, 0, 0))
    pre = Image.new("RGBA", (C * COLS, C * rows), (143, 170, 176, 255))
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
    out = os.path.join(root, "assets/vfx/gym_misty_motifs.png")
    img.save(out)
    print("salvo", out, img.size, len(SPRITES), "motivos")
    if "--consts" in sys.argv:
        for i, (name, _fn) in enumerate(SPRITES[len(brock.SPRITES):]):
            print("const int MS_%s = %d;" % (name, i + len(brock.SPRITES)))
    if "--preview" in sys.argv:
        p = sys.argv[sys.argv.index("--preview") + 1]
        pre.resize((pre.width * 3, pre.height * 3), Image.NEAREST).save(p)
        print("prévia", p)


if __name__ == "__main__":
    main()
