#!/usr/bin/env python3
"""Pixel art dos golpes da luta final da Usina (plano docs/plans/2026-12-22-kanto-mapas-secretos.md, S1g).

Gera dois arquivos:
- assets/vfx/plant_volt_motifs.png: atlas de ÍNDICES no formato dos da Liga (tools/make_elite_bruno_motifs.py: células de
  64×64 pixels de arte, 8 por linha, índice × 16 no vermelho). As primeiras células são as do Brock (que repetem as do
  Bruno: estrela de impacto, poeira, cratera); depois vêm as PV_* de shaders/plant_volt_common.gdshaderinc.
- assets/vfx/plant_volt_signs.png: folha em COR de verdade, células de 32×32, 8 por linha, para o que o
  scripts/plant_moves_art.gd desenha reto na grade: seta de borda (16 rumos), olhos no escuro, escudo do abrigo, seta do
  abrigo (16 rumos), batida no pilar, cacos, lâmpada que estoura, raio do pilar que vai carregar e curto no corpo.

Uso: python3 tools/make_plant_volt_motifs.py [--preview pasta] [--consts]; depois godot --headless --path . --import
"""
import math
import os
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_gym_surge_motifs as surge  # noqa: E402

base = surge.base
brock = surge.brock
Cell = base.Cell
C, COLS = base.C, base.COLS
O, S, M, L, W, A, B = base.O, base.S, base.M, base.L, base.W, base.A, base.B


# --- atlas de índices (apontam para +x) ---

def bird(k):
    """Sombra de ave de rapina em mergulho, vista de cima: asas abertas com as pontas em dedos e a cauda em leque. Só a
    silhueta (o shader pinta em pontilhado)."""
    c = Cell(k)
    m = c.ellipse(16, 16, 7.0, 2.4) | c.poly([(22, 15), (26, 16), (22, 17)])
    for s in (-1, 1):
        y = lambda v: 16 + s * v  # noqa: E731
        m |= c.poly([(20, y(1)), (19, y(7)), (15, y(12)), (10, y(15)), (12, y(11)), (8, y(12)), (11, y(8.5)), (8, y(8)), (13, y(5)), (13, y(1))])
        m |= c.poly([(11, y(0)), (4, y(4.5)), (6, y(1.5)), (3, y(1)), (10, y(-1))])
    c.fill(m, M)
    c.outline(m)
    return c


def gashes(k):
    """Três talhos de garra em arco, grossos no meio e finos nas pontas, com o fio claro por dentro."""
    c = Cell(k)
    for i, off in enumerate((-7.5, 0.0, 7.5)):
        ln = 12.5 if i == 1 else 10.5
        m = set()
        for t in range(41):
            u = t / 40.0 * 2.0 - 1.0
            m |= c.ellipse(16 + u * ln, 16 + off + 3.2 * u * u - 1.4, 0.7, max(0.35, 2.0 * (1.0 - u * u)))
        c.fill(m, M)
        for (x, y) in m:
            if (x, y - 1) in m and (x, y + 1) in m:
                c.raw(x, y, L)
            if all((x, y + d) in m for d in (-2, -1, 1, 2)):
                c.raw(x, y, W)
        c.outline(m)
    return c


def drill(frame, k):
    """Broca de aço que aponta para +x: cone com o sulco em espiral (3 quadros: o sulco anda um terço de passo) e o
    colar de cobre na base."""
    c = Cell(k)
    m = c.poly([(30.5, 16), (24, 12.2), (15, 9.0), (7, 7.4), (7, 24.6), (15, 23.0), (24, 19.8)])
    collar = c.rect(3, 9, 6, 22)
    c.shade(m, -0.2, 0.3, 0.0, -1.0)
    for (x, y) in m:
        # sulco: diagonal que se fecha na ponta
        u = (x - c.tx(7)) / (c.tx(30.5) - c.tx(7))
        half = max(1.0, (1.0 - u) * 8.6 * k)
        v = (y - C / 2) / half
        ph = (u * 4.6 + v * 0.42 - frame / 3.0) % 1.0
        if ph < 0.2:
            c.raw(x, y, O)
        elif ph < 0.34:
            c.raw(x, y, A)
        elif ph > 0.86 and v < 0.2:
            c.raw(x, y, W)
    c.fill(collar, A)
    for x in (4, 6):
        c.line(x, 9, x, 22, S, collar)
    c.outline(m | collar)
    return c


def quill(k):
    """Pena elétrica que aponta para +x: a haste é um raio e as barbas são farpas inclinadas para trás."""
    c = Cell(k)
    vane = c.poly([(27, 16), (21, 11.6), (12, 10.8), (6, 13.4), (6, 18.6), (12, 21.2), (21, 20.4)])
    c.fill(vane, M)
    for (x, y) in vane:
        if y < C / 2:
            c.raw(x, y, L)
    # cortes entre as barbas
    for i in range(4):
        x0 = 9 + i * 4.4
        for s in (-1, 1):
            c.line(x0 + 2.6, 16 + s * 1.5, x0, 16 + s * 5.4, O, vane)
    pts = [(1, 16), (8, 15.0), (12, 17.2), (17, 14.8), (22, 16.8), (28, 16)]
    shaft = set()
    for i in range(5):
        shaft |= c.thick(pts[i][0], pts[i][1], pts[i + 1][0], pts[i + 1][1], 0.7)
    c.fill(shaft, W)
    c.outline(vane | shaft)
    return c


def bolt(k):
    """Raio-lâmina: o raio clássico em Z, cheio, pesado, com a ponta para +x."""
    c = Cell(k)
    m = c.poly([(1, 13.0), (15.5, 9.6), (13.2, 14.6), (22.5, 12.4), (31.2, 18.6), (15.0, 21.4), (17.6, 16.8), (5.0, 20.0)])
    c.fill(m, M)
    for (x, y) in m:
        if (x, y - 1) not in m or (x, y - 2) not in m:
            c.raw(x, y, W)
        elif (x, y + 1) not in m or (x, y + 2) not in m:
            c.raw(x, y, S)
        elif (x, y - 3) not in m or (x, y - 4) not in m:
            c.raw(x, y, L)
    c.outline(m)
    return c


def spear(k):
    """Ponta de lança do Raio: cabeça em seta farpada com duas farpas menores atrás."""
    c = Cell(k)
    m = c.poly([(31, 16), (19, 7.5), (21.5, 13), (12, 10), (15, 14.4), (3, 14.6), (3, 17.4), (15, 17.6), (12, 22), (21.5, 19), (19, 24.5)])
    c.fill(m, L)
    core = c.poly([(28, 16), (20, 12), (22, 15), (4, 15.4), (4, 16.6), (22, 17), (20, 20)])
    c.fill(core & m, W)
    for (x, y) in m:
        if (x, y + 1) not in m:
            c.raw(x, y, M)
    c.outline(m)
    return c


def curl():
    """Apara de metal: um cacho em C que a broca arranca."""
    c = Cell()
    m = {(x, y) for (x, y) in c.ellipse(16, 16, 4.6, 4.0) if (x, y) not in c.ellipse(16.4, 16.2, 2.4, 2.0) and not (x > 33 and y > 31)}
    c.fill(m, M)
    for (x, y) in m:
        if (x, y - 1) not in m:
            c.raw(x, y, W)
    c.outline(m)
    return c


def glyph(plus, k=1.0):
    """Marca de polaridade gravada na chapa: disco com o sinal vazado, fresado (luz embaixo, sombra em cima)."""
    c = Cell(k)
    disc = c.ellipse(15.5, 15.5, 8.2, 8.2)
    c.fill(disc, S)
    ring = disc - c.ellipse(15.5, 15.5, 6.8, 6.8)
    c.fill(ring, M)
    bar = c.rect(11, 14, 20, 17)
    if plus:
        bar |= c.rect(14, 11, 17, 20)
    c.fill(bar, L)
    for (x, y) in bar:
        if (x, y - 1) not in bar:
            c.raw(x, y, W)
    c.outline(disc)
    return c


NEW = [
    ("BIRD", lambda: bird(1.4)), ("BIRD_L", lambda: bird(2.0)), ("GASH", lambda: gashes(1.9)),
    ("DRILL0", lambda: drill(0, 1.75)), ("DRILL1", lambda: drill(1, 1.75)), ("DRILL2", lambda: drill(2, 1.75)),
    ("QUILL", lambda: quill(0.82)), ("QUILL_L", lambda: quill(1.25)),
    ("BOLT", lambda: bolt(1.9)), ("BOLT_S", lambda: bolt(0.7)), ("SPEAR", lambda: spear(1.15)),
    ("SPARK", lambda: surge.spark(4)), ("SPARK_S", lambda: surge.spark(2)), ("ZAP", surge.zap), ("CURL", curl),
    ("PLUS", lambda: glyph(True)), ("MINUS", lambda: glyph(False)), ("PLUS_L", lambda: glyph(True, 1.7)),
]
SPRITES = list(brock.SPRITES) + NEW


# --- folha colorida ---

N = 32
INK = (22, 12, 6)
AMBER = (232, 130, 26)
GOLD = (255, 204, 58)
PALE = (255, 242, 150)
WHITE = (255, 255, 255)
SAFE_D = (10, 62, 68)
SAFE = (46, 190, 184)
SAFE_L = (170, 255, 236)
CLAY_D = (120, 104, 86)
CLAY = (206, 194, 168)
SMOKE = (74, 74, 84)
SMOKE_L = (120, 120, 132)


class Sign:
    def __init__(self):
        self.p = {}

    def poly(self, pts):
        out = set()
        n = len(pts)
        for y in range(N):
            for x in range(N):
                px, py = x + 0.5, y + 0.5
                inside = False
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

    def disc(self, cx, cy, rx, ry=None):
        ry = ry or rx
        return {(x, y) for y in range(N) for x in range(N) if ((x + 0.5 - cx) / rx) ** 2 + ((y + 0.5 - cy) / ry) ** 2 <= 1.0}

    def path(self, pts, r=0):
        out = set()
        for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
            n = int(max(abs(x1 - x0), abs(y1 - y0))) + 1
            for i in range(n + 1):
                x = int(round(x0 + (x1 - x0) * i / n))
                y = int(round(y0 + (y1 - y0) * i / n))
                out |= {(x + dx, y + dy) for dx in range(-r, r + 1) for dy in range(-r, r + 1)}
        return out

    def fill(self, mask, col):
        for q in mask:
            if 0 <= q[0] < N and 0 <= q[1] < N:
                self.p[q] = col

    def outline(self, col=INK):
        for (x, y) in list(self.p):
            for d in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                q = (x + d[0], y + d[1])
                if q not in self.p and 0 <= q[0] < N and 0 <= q[1] < N:
                    self.p[q] = col


def rot(pts, a, cx=16.0, cy=16.0):
    ca, sa = math.cos(a), math.sin(a)
    return [(cx + x * ca - y * sa, cy + x * sa + y * ca) for (x, y) in pts]


Z = [(1.5, -6), (-3.5, 0.6), (-0.4, 0.6), (-1.8, 6), (3.8, -1.2), (0.6, -1.2), (3.2, -6)]  # raio pequeno em pé


def boss_arrow(i):
    """Seta de borda: placa em gota com a ponta no rumo e o raio em pé no miolo."""
    s = Sign()
    a = math.tau * i / 16.0
    s.fill(s.poly(rot([(14.5, 0), (5, -9.2), (5, 9.2)], a)), GOLD)
    s.fill(s.disc(16, 16, 9.6), AMBER)
    s.fill(s.disc(16, 16, 8.4), INK)
    s.fill(s.poly(rot([(14.0, 0), (9.4, -4.0), (9.4, 4.0)], a)), PALE)
    s.fill(s.poly([(16 + x, 16 + y) for (x, y) in Z]), GOLD)
    s.outline()
    return s


def eyes(kind):
    """Dois olhos acesos no breu: 0 e 1 de frente (brilho que respira), 2 de lado, 3 fechando, 4 tontos."""
    s = Sign()
    if kind in (0, 1):
        for sx in (-1, 1):
            pts = [(16 + sx * 1.6, 17.6), (16 + sx * 3.4, 14.8), (16 + sx * 8.6, 12.4), (16 + sx * 7.4, 16.4), (16 + sx * 4.2, 18.6)]
            s.fill(s.poly(pts), PALE)
            s.fill(s.poly([(16 + sx * 3, 17.2), (16 + sx * 4.2, 15.6), (16 + sx * 6.4, 14.8), (16 + sx * 5.4, 17.2)]), WHITE)
            if kind == 1:
                s.fill({(16 + (sx * 9 if sx > 0 else -10), 11), (16 + (sx * 10 if sx > 0 else -11), 10)}, GOLD)
    elif kind == 2:
        s.fill(s.poly([(12.4, 17.4), (13.6, 14.6), (20.8, 12.4), (19.6, 16.6), (15, 18.6)]), PALE)
        s.fill(s.poly([(14.4, 17), (15.4, 15.4), (18.4, 14.6), (17, 17.2)]), WHITE)
    elif kind == 3:
        for sx in (-1, 1):
            s.fill(s.path([(16 + sx * 2, 17), (16 + sx * 7, 15)]), GOLD)
    else:
        for sx in (-1, 1):
            cx = 16 + sx * 5
            s.fill(s.path([(cx - 2, 13), (cx + 2, 17)]) | s.path([(cx + 2, 13), (cx - 2, 17)]), GOLD)
    s.outline((92, 40, 6))
    return s


def shield(kind):
    """Escudo do abrigo: 0 e 1 à espera (o brilho atravessa), 2 com o jogador dentro (claro, com o visto)."""
    s = Sign()
    m = s.poly([(16, 3), (26, 6.4), (26, 15), (23.4, 21.6), (16, 28.4), (8.6, 21.6), (6, 15), (6, 6.4)])
    s.fill(m, SAFE_L if kind < 2 else WHITE)
    inner = {q for q in m if all((q[0] + dx, q[1] + dy) in m for dx in (-2, -1, 0, 1, 2) for dy in (-2, 0, 2))}
    s.fill(inner, SAFE if kind < 2 else SAFE_L)
    s.fill({q for q in inner if q[0] >= 16}, SAFE_D if kind < 2 else SAFE)
    if kind == 1:
        s.fill({q for q in inner if 0 <= (q[0] + q[1] - 26) < 4}, SAFE_L)
    if kind == 2:
        s.fill(s.path([(11, 15), (15, 19), (21, 10)], 1) & m, INK)
    else:
        s.fill(s.poly([(16 + x * 1.05, 14.8 + y * 1.05) for (x, y) in Z]) & m, WHITE)
    s.outline((4, 20, 24))
    return s


def safe_arrow(i):
    """Seta do abrigo: duas divisas no rumo."""
    s = Sign()
    a = math.tau * i / 16.0
    for off, col in ((-4.0, SAFE), (4.0, SAFE_L)):
        s.fill(s.poly(rot([(off + 6, 0), (off - 2, -8), (off - 6, -8), (off + 1.5, 0), (off - 6, 8), (off - 2, 8)], a)), col)
    s.outline((4, 20, 24))
    return s


def burst(f):
    """Batida no pilar carregado: clarão, coroa de raios e anel que se parte."""
    s = Sign()
    if f < 2:
        pts = []
        for i in range(20):
            r = (15.4 if f == 1 else 12.5) if i % 2 == 0 else (7.0 if f == 1 else 5.0)
            if i % 4 == 2:
                r *= 0.78
            pts.append((16 + math.cos(math.tau * i / 20 + 0.2) * r, 16 + math.sin(math.tau * i / 20 + 0.2) * r))
        s.fill(s.poly(pts), GOLD if f == 1 else WHITE)
        s.fill(s.disc(16, 16, 5.6), PALE if f == 1 else WHITE)
        s.fill(s.disc(16, 16, 3.2), WHITE)
    else:
        for i in range(9):
            a = math.tau * i / 9 + 0.3
            r0 = 9.0 if f == 2 else 12.0
            p = [(16 + math.cos(a) * r0, 16 + math.sin(a) * r0),
                 (16 + math.cos(a + 0.16) * (r0 + 2), 16 + math.sin(a + 0.16) * (r0 + 2)),
                 (16 + math.cos(a - 0.1) * (r0 + (5 if f == 2 else 3)), 16 + math.sin(a - 0.1) * (r0 + (5 if f == 2 else 3)))]
            s.fill(s.path(p), PALE if f == 2 else AMBER)
    s.outline()
    return s


def shard(i):
    """Caco de porcelana do isolador."""
    s = Sign()
    pts = [[(-5, -2), (1, -4), (5, 0), (2, 4), (-3, 3)], [(-4, -3), (4, -1), (0, 4)]][i]
    m = s.poly([(16 + x, 16 + y) for (x, y) in pts])
    s.fill(m, CLAY)
    s.fill({q for q in m if (q[0], q[1] + 1) not in m or (q[0], q[1] + 2) not in m}, CLAY_D)
    s.fill({q for q in m if (q[0], q[1] - 1) not in m}, WHITE)
    s.outline()
    return s


def lamp_pop(f):
    """Lâmpada que estoura no Apagão: estalo, vidro voando, fio em brasa."""
    s = Sign()
    if f == 0:
        s.fill(s.poly([(16, 6), (18, 13), (26, 16), (18, 19), (16, 26), (14, 19), (6, 16), (14, 13)]), PALE)
        s.fill(s.disc(16, 16, 3), WHITE)
    elif f == 1:
        for i in range(8):
            a = math.tau * i / 8 + 0.2
            x, y = 16 + math.cos(a) * 9, 16 + math.sin(a) * 9
            s.fill(s.path([(x, y), (x + math.cos(a) * 3, y + math.sin(a) * 3)]), WHITE if i % 2 == 0 else GOLD)
        s.fill(s.disc(16, 16, 2.4), GOLD)
    else:
        s.fill(s.path([(13, 17), (15, 14), (17, 18), (19, 15)]), AMBER)
        for i in range(5):
            s.fill({(8 + i * 4, 22 + (i * 3) % 5)}, GOLD)
    s.outline()
    return s


def charge(f):
    """O pilar do fim do circuito vai carregar: raio em pé num losango; pisca."""
    s = Sign()
    s.fill(s.poly([(16, 3.5), (28.5, 16), (16, 28.5), (3.5, 16)]), GOLD if f == 0 else WHITE)
    s.fill(s.poly([(16, 6.5), (25.5, 16), (16, 25.5), (6.5, 16)]), INK if f == 0 else AMBER)
    s.fill(s.poly([(16 + x * 1.15, 16 + y * 1.15) for (x, y) in Z]), PALE if f == 0 else WHITE)
    s.outline()
    return s


def short(f):
    """Curto que corre pelo corpo derrubado: dois arcos em Z que trocam de lugar."""
    s = Sign()
    sets = [
        [[(3, 20), (8, 16), (10, 21), (15, 15)], [(20, 9), (24, 13), (25, 8), (29, 12)]],
        [[(4, 10), (9, 13), (11, 8), (16, 12)], [(17, 22), (22, 18), (24, 23), (29, 19)]],
        [[(8, 26), (12, 21), (15, 25), (19, 20)], [(12, 6), (16, 10), (19, 5), (23, 10)]],
    ][f]
    for p in sets:
        s.fill(s.path(p, 0) | {(x, y + 1) for (x, y) in s.path(p, 0)}, GOLD)
        s.fill(s.path(p, 0), WHITE)
    s.outline()
    return s


def smoke(f):
    s = Sign()
    r = [4.0, 6.0, 7.0][f]
    m = s.disc(16, 17, r, r * 0.85) | s.disc(16 - r * 0.8, 19, r * 0.6) | s.disc(16 + r * 0.8, 18, r * 0.65)
    s.fill(m, SMOKE)
    s.fill({q for q in m if (q[0], q[1] - 1) not in m or (q[0], q[1] - 2) not in m}, SMOKE_L)
    s.outline((24, 24, 30))
    if f == 2:
        s.p = {q: v for q, v in s.p.items() if (q[0] + q[1]) % 2 == 0}
    return s


SIGNS = ([("ARROW", lambda i=i: boss_arrow(i)) for i in range(16)] + [("EYES", lambda i=i: eyes(i)) for i in range(5)]
         + [("SHIELD", lambda i=i: shield(i)) for i in range(3)] + [("SAFE", lambda i=i: safe_arrow(i)) for i in range(16)]
         + [("BURST", lambda i=i: burst(i)) for i in range(4)] + [("SHARD", lambda i=i: shard(i)) for i in range(2)]
         + [("POP", lambda i=i: lamp_pop(i)) for i in range(3)] + [("CHARGE", lambda i=i: charge(i)) for i in range(2)]
         + [("SHORT", lambda i=i: short(i)) for i in range(3)] + [("SMOKE", lambda i=i: smoke(i)) for i in range(3)])


def main():
    root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
    rows = (len(SPRITES) + COLS - 1) // COLS
    img = Image.new("RGBA", (C * COLS, C * rows), (0, 0, 0, 0))
    pre = Image.new("RGBA", (C * COLS, C * rows), (44, 66, 62, 255))
    for i, (_n, fn) in enumerate(SPRITES):
        g = fn().g
        for y in range(C):
            for x in range(C):
                if g[y][x]:
                    img.putpixel(((i % COLS) * C + x, (i // COLS) * C + y), (g[y][x] * 16, 0, 0, 255))
                    pre.putpixel(((i % COLS) * C + x, (i // COLS) * C + y), base.PREVIEW[g[y][x]])
    img.save(os.path.join(root, "assets/vfx/plant_volt_motifs.png"))
    srows = (len(SIGNS) + 7) // 8
    sg = Image.new("RGBA", (N * 8, N * srows), (0, 0, 0, 0))
    for i, (_n, fn) in enumerate(SIGNS):
        for (x, y), col in fn().p.items():
            sg.putpixel(((i % 8) * N + x, (i // 8) * N + y), col + (255,))
    sg.save(os.path.join(root, "assets/vfx/plant_volt_signs.png"))
    print("salvos", img.size, sg.size)
    if "--consts" in sys.argv:
        for i, (n, _f) in enumerate(NEW):
            print("const int PV_%s = %d;" % (n, i + len(brock.SPRITES)))
        seen = set()
        for i, (n, _f) in enumerate(SIGNS):
            if n not in seen:
                print("SG_%s := %d" % (n, i))
                seen.add(n)
    if "--preview" in sys.argv:
        out = sys.argv[sys.argv.index("--preview") + 1]
        top = (len(brock.SPRITES) // COLS) * C
        pre.crop((0, top, pre.width, pre.height)).resize((pre.width * 2, (pre.height - top) * 2), Image.NEAREST).save(os.path.join(out, "motifs.png"))
        bg = Image.new("RGBA", sg.size, (44, 66, 62, 255))
        bg.alpha_composite(sg)
        bg.resize((sg.width * 4, sg.height * 4), Image.NEAREST).save(os.path.join(out, "signs.png"))


if __name__ == "__main__":
    main()
