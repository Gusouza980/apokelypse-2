#!/usr/bin/env python3
"""Arte da arena final das Ilhas Redemoinho, o Leito do Guardião (plano docs/plans/2026-12-24-johto.md, "J14 (entrada e arena)").
Em px de arte (1 px = 2 px de mundo), luz de cima-esquerda. Só PIL.
- floor.png (864 × 864, o disco com o meio em 432, 432): não é cor, é índice. R = tom (0 a 5, × 51); G = material (0 laje, 64 areia,
  128 rocha, 192 água de canal ou poça, 255 concha); B = marca (50, 100 e 150: miolo da pena gravada 0, 1 e 2, que acende; 200: limo
  que brilha); A = dentro do disco. O shader (shaders/whirl_floor.gdshader) veste os tons com as rampas e põe luz, água e fúria.
- surge.png: a Ressaca que vem de lado, vista de cima: células de 64 × 16 que se empilham ao longo da onda. Colunas: 4 quadros;
  linhas: 4 trechos, ponta de cima, ponta de baixo; depois as mesmas seis viradas para a esquerda. A crista fica em x = 57 a 62 (indo
  para a direita): a frente do golpe é o x = 50 da célula.
- wings.png (522 × 290, branco: a cena dá a cor): a sombra do Lugia de asas abertas, vista de baixo, para a entrada.
Uso: python3 tools/paint_whirl_floor.py [floor|surge|wings]...; depois godot --headless --import
"""
import math
import sys
from PIL import Image, ImageDraw
from paint_alph import ROOT, bayer, h2, noise, rgb

OUT = ROOT + "/assets/arena/whirl"
N, C = 864, 432
WHIRLS = [(-196, -128), (196, -128), (196, 128), (-196, 128)]  # arena_whirl.gd SPOTS / 2
BED, CURB = 84, 96
LAJE, AREIA, ROCHA, AGUA, CONCHA = 0, 64, 128, 192, 255
FEATHER_A = [-math.pi / 2, math.pi * 5 / 6, math.pi / 6]  # tempestade (norte), geada (sudoeste), chama (sudeste)
LIGHT = (-0.707, -0.707)


def fbm(x, y, s):
    return noise(x, y, s) * 0.6 + noise(x * 2.1, y * 2.1, s + 1) * 0.28 + noise(x * 4.3, y * 4.3, s + 2) * 0.12


def seg_dist(px, py, ax, ay, bx, by):
    dx, dy = bx - ax, by - ay
    t = max(0.0, min(1.0, ((px - ax) * dx + (py - ay) * dy) / (dx * dx + dy * dy)))
    return math.hypot(px - ax - dx * t, py - ay - dy * t)


def feather(x, y):
    """Pena gravada: (k, parte) com parte 0 miolo, 1 beira, 2 cálamo, 3 corte das barbas; ou None."""
    for k, a in enumerate(FEATHER_A):
        u = x * math.cos(a) + y * math.sin(a)
        v = -x * math.sin(a) + y * math.cos(a)
        if not 15 < u < 77:
            continue
        q = (u - 15) / 62
        w = 11.5 * math.sin(math.pi * min(1.0, 0.08 + q * 0.94)) ** 0.7 if q > 0.16 else 1.6
        vv = v - 2.0 * math.sin(q * 3.0)  # leve curva
        if abs(vv) > w:
            continue
        if abs(vv) > w - 1.3 or u < 16.2 or u > 75.8:
            return k, 1
        if abs(vv) < 0.9:
            return k, 2
        if q > 0.18 and (u * 1.0 + abs(vv) * 1.4) % 9 < 1.0:
            return k, 3
        return k, 0
    return None


CHANNELS = []
for wx, wy in WHIRLS:
    d = math.hypot(wx, wy)
    CHANNELS.append((wx / d * (CURB + 1), wy / d * (CURB + 1), wx - wx / d * 71, wy - wy / d * 71))


def paint_floor():
    im = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    px = im.load()
    for Y in range(N):
        for X in range(N):
            x, y = X + 0.5 - C, Y + 0.5 - C
            r = math.hypot(x, y)
            if r > 431:
                continue
            ang = math.atan2(y, x)
            lit = -(x * LIGHT[0] + y * LIGHT[1]) / max(r, 1.0)  # 1 no sudeste (virado para a luz por dentro), -1 no noroeste
            mat, mark = LAJE, 0
            v = 2.5
            dw, wk = 1e9, 0
            for k, (wx, wy) in enumerate(WHIRLS):
                d = math.hypot(x - wx, y - wy)
                if d < dw:
                    dw, wk = d, k
            ch = min(seg_dist(x, y, *c) for c in CHANNELS)
            if dw < 72:  # colar de pedras do redemoinho (o miolo é do shader)
                mx, my = x - WHIRLS[wk][0], y - WHIRLS[wk][1]
                a2 = math.atan2(my, mx)
                seg = (a2 / math.tau * 22) % 1.0
                key = h2(int(a2 / math.tau * 22 + 40), wk, 71)
                v = 3.3 + (key - 0.5) * 0.7 - (mx * LIGHT[0] + my * LIGHT[1]) / max(dw, 1) * -0.9 + (noise(x / 3, y / 3, 72) - 0.5) * 0.5
                if seg < 0.07 or dw > 70.6:
                    v = 0.6
                elif dw > 68.8:
                    v -= 0.9
                elif dw < 58.5:
                    v += 0.5
            elif r < 11:  # o selo do meio: espiral
                arm = (ang / math.tau - math.log(max(r, 0.5)) * 0.42) % 1.0
                v = 3.7 + lit * -0.5
                if arm < 0.22 and r > 2.2:
                    v = 1.6
                if r > 9.6:
                    v = 0.9
            elif r < BED:
                f = feather(x, y)
                if f:
                    k, part = f
                    mark = 50 * (k + 1) if part == 0 else 0
                    v = (3.1, 0.9, 1.3, 2.0)[part] + (noise(x / 4, y / 4, 60) - 0.5) * (0.5 if part == 0 else 0.0)
                else:  # areia de prata penteada em anéis pela corrente
                    mat = AREIA
                    wob = (noise(math.cos(ang) * 3.1 + 9, math.sin(ang) * 3.1 + 9, 61) - 0.5) * 5.0
                    ph = (r + wob) % 7.0
                    v = 2.7 + (fbm(x / 30, y / 30, 62) - 0.5) * 1.0
                    if ph < 1.0:
                        v -= 1.0
                    elif ph < 2.0:
                        v += 0.55
                    if r > BED - 7 and lit < -0.15:  # a sombra da borda sobre a areia, do lado da luz
                        v -= 1.1 if r > BED - 4 else 0.6
                    if h2(X, Y, 63) > 0.992:
                        v += 1.6
            elif r < CURB:  # borda do leito: duas fiadas
                course = 0 if r < BED + 6 else 1
                parts = 26 if course == 0 else 30
                seg = (ang / math.tau * parts + course * 0.5) % 1.0
                key = h2(int(ang / math.tau * parts + course * 0.5 + 60), course, 64)
                v = 3.5 + (key - 0.5) * 0.7 - lit * 0.8 + (noise(x / 3, y / 3, 65) - 0.5) * 0.5
                if seg < 0.06 or abs(r - (BED + 6)) < 0.6 or r > CURB - 1.0 or r < BED + 0.9:
                    v = 0.7
                elif r < BED + 2.2 or (course == 1 and r < BED + 7.8):
                    v += 0.6
            else:
                ringw = 26.0
                ring = int((r - CURB) // ringw)
                rmid = CURB + (ring + 0.5) * ringw
                parts = max(8, round(math.tau * rmid / 46))
                sidx = math.floor(ang / math.tau * parts + (ring % 2) * 0.5)
                seg = ang / math.tau * parts + (ring % 2) * 0.5 - sidx
                amid = (sidx + 0.5 - (ring % 2) * 0.5) / parts * math.tau
                brk = 304 + (noise(math.cos(amid) * 2.3 + 5, math.sin(amid) * 2.3 + 5, 66) - 0.5) * 70
                key = h2(sidx, ring, 67)
                gone = h2(sidx, ring, 68) < 0.065 and r > 150
                in_ring = r - CURB - ring * ringw
                px_seg = seg * math.tau * r / parts
                near_joint = min(in_ring, px_seg)
                if rmid < brk and not gone:  # laje do templo
                    v = 2.55 + (key - 0.5) * 0.75 + (fbm(x / 40, y / 40, 69) - 0.5) * 0.7
                    stain = fbm(x / 22 + 4, y / 22, 70)
                    if stain > 0.62:
                        v -= 0.5
                    if near_joint < 1.0:
                        v = 0.8
                    elif near_joint < 2.0:
                        v += 0.55
                    elif min(ringw - in_ring, math.tau * r / parts - px_seg) < 1.2:
                        v -= 0.35
                    if key > 0.86 and abs(noise(x / 9 + key * 50, y / 9, 73) - 0.5) < 0.022 and near_joint > 2:
                        v -= 1.2  # uma trinca
                elif rmid < brk:  # laje que falta: areia no encaixe
                    mat = AREIA
                    v = 1.9 + (noise(x / 5, y / 3, 74) - 0.5) * 1.2
                    if near_joint < 1.6:
                        v = 0.6
                    if h2(X, Y, 75) > 0.985:
                        mat, v = CONCHA, 4.0
                else:  # rocha lavada da beira
                    mat = ROCHA
                    big = fbm(x / 46, y / 34, 76)
                    v = 1.5 + big * 2.2 + (noise(x / 6, y / 4, 77) - 0.5) * 0.9
                    crack = abs(noise(x / 19, y / 19 + 9, 78) - noise(y / 19 + 5, x / 19, 79))
                    if crack < 0.03:
                        v -= 1.4
                    pool = fbm(x / 26 + 20, y / 20 + 20, 80)
                    if pool > 0.66 and r < 408:
                        mat = AGUA
                        v = 0.6 + min(2.0, (pool - 0.66) * 30)
                        if pool < 0.672:
                            mat, v = ROCHA, 4.2 if lit < 0 else 0.8
                    elif pool > 0.63 and h2(X, Y, 81) > 0.86:
                        mat, v = CONCHA, 3.0 + h2(X, Y, 82) * 2.0
                    elif big > 0.55 and h2(X // 2, Y // 2, 83) > 0.975:
                        mark, v = 200, 4.0
                    if in_ring < 1.2 and ring > 0 and rmid - ringw < brk + 26 and not (mat == AGUA):
                        v -= 0.9  # a sombra do degrau da última laje
            if ch < 4.3 and dw >= 72 and r >= CURB:  # canais do leito aos redemoinhos
                if ch < 2.6:
                    mat, mark, v = AGUA, 0, 1.4 + (noise(x / 5, y / 5, 84) - 0.5) * 1.0
                else:
                    mat, mark, v = LAJE, 0, 0.7 if ch < 3.5 else 3.6
            if r > 424:
                mat, mark, v = ROCHA, 0, min(v, 1.0)
            tone = max(0, min(5, int(round(v + (bayer(X, Y) - 0.5) * 0.7))))
            px[X, Y] = (tone * 51, mat, mark, 255)
    im.save(OUT + "/floor.png")
    print("floor.png", im.size)
    # Prévia em cor (não entra no jogo): as rampas de WhirlArenaArt.
    ramps = {LAJE: ("191a34", "282c4e", "3a4268", "505a84", "6d78a0", "939dbd"), AREIA: ("2a3150", "3d4769", "546083", "6f7c9d", "8e9ab5", "b0bbcc"),
             ROCHA: ("14132a", "211f3e", "322f56", "47436f", "615c8a", "8782a8"), AGUA: ("061426", "0a2238", "0e3348", "1f5c69", "4d999e", "8fd0cc"),
             CONCHA: ("3a3556", "575178", "7a7497", "a5a0b8", "c9c4d4", "ece8ee")}
    prev = Image.new("RGB", (N, N), rgb("0a1626"))
    pp = prev.load()
    for Y in range(N):
        for X in range(N):
            t, m, _, a = px[X, Y]
            if a:
                pp[X, Y] = rgb(ramps[m][t // 51])
    return prev


# ---------------------------------------------------------------- Ressaca de lado

W6 = [rgb(c) for c in ("0b1d3a", "16406a", "2473a0", "46a8c8", "93dbe4", "e6fbfb")]
INK = rgb("0a0a1c")


def surge_cell(frame, row):
    """Trecho de 64 × 16 indo para a direita. row 0 a 3: trechos; 4: ponta de cima; 5: ponta de baixo."""
    im = Image.new("RGBA", (64, 16))
    px = im.load()
    var = row if row < 4 else 0
    for y in range(16):
        yy = y + 0.5
        taper = 0.0
        if row == 4:
            taper = ((16 - yy) / 16) ** 1.7 * 30
        elif row == 5:
            taper = (yy / 16) ** 1.7 * 30
        lobe = abs(math.sin(math.pi * (yy + (0.0, 0.0, 0.0, 0.0)[var]) / 16.0)) ** (0.55, 0.8, 0.45, 0.65)[var]
        small = abs(math.sin(math.pi * yy / 8.0)) * (0.0, 1.4, 0.0, 1.0)[var]
        crest = 56.5 + (4.6, 3.6, 5.2, 4.0)[var] * lobe + small - taper + (0.7 if (frame + var) % 2 and 3 < y < 13 else 0.0)
        tail = 6.0 + taper * 1.5
        for x in range(64):
            xx = x + 0.5
            d = crest - xx  # px atrás da crista
            if d < -1.0:
                # Respingos à frente.
                if d > -4.5 and taper < 6 and h2(x + frame * 17, y + var * 31, 90) > 0.93:
                    px[x, y] = W6[5] + (255,)
                continue
            if d < 0.0:
                px[x, y] = INK + (255,)
                continue
            if xx < tail:
                continue
            fade = (xx - tail) / 16.0  # a esteira some pontilhada
            if fade < 1.0 and bayer(x, y) > fade:
                continue
            wob = (noise(yy / 5.0 + var * 9, d / 9.0 + frame * 0.6, 91) - 0.5) * 5.0
            dd = d + wob
            fleck = h2(x // 3 + frame * 5, y + var * 13, 92) > 0.90  # riscos de espuma deitados
            if d < 3.0 + 1.0 * lobe:  # espuma da crista
                t = 5
            elif dd < 6.5:
                t = 5 if bayer(x, y) > 0.55 else 4
            elif dd < 14:
                t = 4 if dd < 12 or bayer(x, y) > 0.5 else 3
                if fleck:
                    t = 5
            elif dd < 24:
                t = 3 if dd < 21 or bayer(x, y) > 0.5 else 2
                if fleck:
                    t = 4
            elif dd < 36:
                t = 2 if dd < 32 or bayer(x, y) > 0.5 else 1
                if fleck and d < 40:
                    t = 3
            else:
                t = 1
                if fleck and (y + var) % 3 == 0:
                    t = 2
            px[x, y] = W6[t] + (255,)
    if row >= 4:  # beira escura na ponta que afina
        edge = []
        rng = range(16)
        for y in rng:
            for x in range(64):
                if px[x, y][3] == 0:
                    ny = y + (1 if row == 4 else -1)
                    if 0 <= ny < 16 and px[x, ny][3] == 255 and px[x, ny][:3] in (W6[4], W6[5], W6[3]):
                        edge.append((x, y))
        for x, y in edge:
            px[x, y] = INK + (255,)
    return im


def paint_surge():
    im = Image.new("RGBA", (256, 192))
    for row in range(6):
        for f in range(4):
            cell = surge_cell(f, row)
            im.paste(cell, (f * 64, row * 16))
            im.paste(cell.transpose(Image.Transpose.FLIP_LEFT_RIGHT), (f * 64, 96 + row * 16))
    im.save(OUT + "/surge.png")
    print("surge.png", im.size)
    return im


# ---------------------------------------------------------------- a sombra do Lugia

def paint_wings():
    k = 1.45  # maior que a tela de ponta a ponta: é a escala que conta
    w, h = int(360 * k), int(200 * k)
    m = Image.new("L", (w, h), 0)
    pen = ImageDraw.Draw(m)
    cx = 180

    def sc(pts):
        return [(x * k, y * k) for x, y in pts]

    def both(pts):
        pen.polygon(sc(pts), fill=255)
        pen.polygon(sc([(2 * cx - x, y) for x, y in pts]), fill=255)

    pen.ellipse(((cx - 25) * k, 52 * k, (cx + 25) * k, 138 * k), fill=255)  # corpo
    pen.polygon(sc([(cx - 12, 130), (cx + 12, 130), (cx + 7, 172), (cx - 7, 172)]), fill=255)  # pescoço
    pen.ellipse(((cx - 10) * k, 164 * k, (cx + 10) * k, 192 * k), fill=255)  # cabeça (rumo sul)
    both([(cx + 6, 172), (cx + 22, 158), (cx + 12, 180)])  # as barbatanas dos olhos
    pen.polygon(sc([(cx - 14, 62), (cx + 14, 62), (cx + 5, 14), (cx - 5, 14)]), fill=255)  # cauda
    both([(cx + 2, 24), (cx + 15, 4), (cx + 9, 30)])
    for i in range(5):  # as placas das costas saem um pouco da silhueta
        both([(cx + 20, 70 + i * 13), (cx + 31, 64 + i * 13), (cx + 22, 80 + i * 13)])
    both([(cx + 16, 122), (cx + 62, 146), (cx + 112, 150), (cx + 150, 138), (cx + 174, 116),
          (cx + 178, 92), (cx + 163, 96), (cx + 168, 66), (cx + 148, 82), (cx + 148, 50), (cx + 128, 72), (cx + 122, 42), (cx + 106, 68),
          (cx + 96, 46), (cx + 84, 74), (cx + 52, 80), (cx + 20, 82)])
    src = m.load()
    im = Image.new("RGBA", (w, h))
    px = im.load()
    for y in range(h):
        for x in range(w):
            if not src[x, y]:
                continue
            near = any(not (0 <= x + a < w and 0 <= y + b < h and src[x + a, y + b]) for a, b in ((3, 0), (-3, 0), (0, 3), (0, -3), (2, 2), (-2, 2), (2, -2), (-2, -2)))
            if near and (x + y) % 2:
                continue
            px[x, y] = (255, 255, 255, 255)
    im.save(OUT + "/wings.png")
    print("wings.png", im.size)
    return im


if __name__ == "__main__":
    which = sys.argv[1:] or ["floor", "surge", "wings"]
    prev = sys.argv[sys.argv.index("--preview") + 1] if "--preview" in sys.argv else ""
    for name in which:
        if name in ("floor", "surge", "wings"):
            out = {"floor": paint_floor, "surge": paint_surge, "wings": paint_wings}[name]()
            if prev:
                out.save("%s/%s.png" % (prev, name))
