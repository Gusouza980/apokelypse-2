#!/usr/bin/env python3
"""Pinta as folhas dos visuais exclusivos do port (data/skins_port.json): recoloração por paleta e por região das folhas
que o jogo já tem, na mesma geometria. Plano docs/plans/2026-12-22-kanto-mapas-secretos.md, seções 7 e 17.

    python3 tools/paint_port_skins.py            # todos
    python3 tools/paint_port_skins.py aurora     # só os visuais citados
    godot --headless --path . --import           # depois, para o Godot importar

Lê assets/pokemon/<dex>/<anim>.png e grava <dex>/<id>/<anim>.png (normal) e <dex>/<id>/s/<anim>.png (brilhante). As duas
versões saem da folha normal, com paletas diferentes: a brilhante do jogo tem a mesma geometria e só troca cores.
Cada quadro é lido por regiões (manchas de cores vizinhas, separadas pelo contorno preto), porque a mesma cor serve a
partes diferentes: o cinza do Magnemite é corpo e ímã, o do Kangaskhan é capacete e filhote. Contorno, alfa e olhos ficam.
Só usa Pillow. Sem sorteio: rodar de novo dá os mesmos arquivos.
"""
import json
import os
import sys

from PIL import Image

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
MONS = os.path.join(ROOT, "assets", "pokemon")
ANIMS = ("Idle", "Walk", "Shoot", "Charge")
N4 = ((1, 0), (-1, 0), (0, 1), (0, -1))
N8 = N4 + ((1, 1), (1, -1), (-1, 1), (-1, -1))
BLACK = "000000"


def rgb(hexa):
    return tuple(int(hexa[i:i + 2], 16) for i in (0, 2, 4))


class Cell:
    """Um quadro: `px` = {(x, y): hex} só com os pixels visíveis; `out` começa igual e recebe a pintura."""

    def __init__(self, im, w, h):
        data = im.load()
        self.px = {(x, y): "%02x%02x%02x" % data[x, y][:3] for y in range(h) for x in range(w) if data[x, y][3]}
        self.out = dict(self.px)

    def blobs(self, colors, near=N4):
        """Manchas ligadas só com as cores pedidas, em ordem de leitura."""
        left = {p for p, c in self.px.items() if c in colors}
        found = []
        for start in sorted(left, key=lambda p: (p[1], p[0])):
            if start not in left:
                continue
            left.discard(start)
            blob, queue = {start}, [start]
            while queue:
                x, y = queue.pop()
                for dx, dy in near:
                    q = (x + dx, y + dy)
                    if q in left:
                        left.discard(q)
                        blob.add(q)
                        queue.append(q)
            found.append(blob)
        return found

    def reach(self, seeds, colors, steps):
        """Pixels das cores pedidas a até `steps` passos das sementes, sem atravessar o contorno."""
        seen, ring = set(seeds), list(seeds)
        for _ in range(steps):
            nxt = []
            for x, y in ring:
                for dx, dy in N4:
                    q = (x + dx, y + dy)
                    if q not in seen and self.px.get(q) in colors:
                        seen.add(q)
                        nxt.append(q)
            ring = nxt
        return seen

    def paint(self, where, table):
        for p in where:
            c = table.get(self.px[p])
            if c:
                self.out[p] = c

    def count(self, p, colors, near=N4):
        return sum(self.px.get((p[0] + dx, p[1] + dy)) in colors for dx, dy in near)


# ------------------------------------------------------------------ Cobre (81, 82, 462)
# A pátina assenta onde a sombra já está e escorre meio xadrez para o tom médio ao lado. Os ímãs e parafusos são de
# ferro escuro. Na brilhante a pátina tomou o corpo todo e o cobre polido só aparece nas quinas gastas.
COPPER = {
    "cobre": {"hi": "ffe6b8", "lt": "f2a566", "md": "c8683a", "dk": "7e3420", "pat": "3fa08c", "patd": "1f6460",
              "iron": {"ffffff": "e6dcea", "d7dfdf": "b9aec4", "afb7bf": "8f84a0", "7f8f97": "655b78", "47676f": "3a3350"},
              "red": "ff5a2a", "redd": "a81c18", "blue": "38c0e0", "ant": ("e8f0ec", "8fb8b0")},
    "s": {"hi": "e8fff0", "lt": "a4e6cc", "md": "58b8a4", "dk": "2a6e70", "pat": "e88a4c", "patd": "8c3a28",
          "iron": {"ffffff": "fff0c8", "d7dfdf": "f0c878", "afb7bf": "cc9848", "7f8f97": "94642c", "47676f": "583418"},
          "red": "ff5a78", "redd": "a01c48", "blue": "9c7cff", "ant": ("ffc890", "d06a34")},
}
GREYS = ("ffffff", "d7dfdf", "afb7bf", "7f8f97", "47676f")


def patina(cell, body, mid, dark, pal):
    """Sombra vira pátina; o tom médio encostado nela alterna pátina e cobre."""
    x0 = min(p[0] for p in body)
    y0 = min(p[1] for p in body)
    for p in body:
        c = cell.px[p]
        low = cell.px.get((p[0], p[1] + 1)) == BLACK or cell.px.get((p[0], p[1] + 1)) is None
        if c in dark:
            cell.out[p] = pal["patd"] if low or cell.count(p, dark) == 4 else pal["pat"]
        elif c in mid and cell.count(p, dark) >= 1 and (p[0] - x0 + p[1] - y0) % 2 == 0:
            cell.out[p] = pal["pat"]


def cobre_small(cell, pal):
    tips = {p for p, c in cell.px.items() if c in ("d73f00", "0067b7", "1f9fe7", "9f0000")}
    # Bola é onde a silhueta (com o contorno) aceita um disco de 7 px: braço, porca e parafuso são mais finos.
    disk = [(dx, dy) for dx in range(7) for dy in range(7) if (dx - 3) ** 2 + (dy - 3) ** 2 <= 11]
    round_part = set()
    for x in range(-1, max(p[0] for p in cell.px)):
        for y in range(-1, max(p[1] for p in cell.px)):
            at = [(x + dx, y + dy) for dx, dy in disk]
            if all(q in cell.px for q in at):
                round_part.update(at)
    magnets = cell.reach(tips, GREYS, 2)
    blobs = cell.blobs(GREYS)
    # Parafuso do alto e a porca logo abaixo dele: manchas pequenas sem ponta de ímã.
    loose = [b for b in blobs if len(b) < 24 and len(b) > 4 and not any(cell.count(p, ("d73f00", "0067b7", "1f9fe7", "9f0000")) for p in b)]
    screw = set()
    if loose:
        head = min(loose, key=lambda b: min(p[1] for p in b))
        screw |= head
        low = max(p[1] for p in head)
        for b in blobs:
            ys = [p[1] for p in b]
            if low < min(ys) <= low + 3 and max(ys) - min(ys) <= 1:
                screw |= b
        if min(p[1] for p in head) > min(p[1] for p in round_part or head) + 6:
            screw = set()
    grey = {p for b in blobs for p in b}
    part = {p for p in grey if p in round_part} - screw - magnets
    cell.paint(grey - part, pal["iron"])
    cell.paint(part, {"d7dfdf": pal["lt"], "afb7bf": pal["lt"], "7f8f97": pal["md"], "47676f": pal["dk"], "ffffff": "fffaf0"})
    if part:
        patina(cell, part, ("7f8f97",), ("47676f",), pal)
    for p in part:
        if cell.px[p] == "d7dfdf" and cell.count(p, ("ffffff",)) == 0:
            cell.out[p] = pal["hi"]
    cell.paint(tips, {"d73f00": pal["red"], "9f0000": pal["redd"], "0067b7": pal["blue"], "1f9fe7": pal["blue"]})


def cobre_big(cell, pal):
    blue = ("9fb7ff", "778fb7", "efeff7", "bfc7c7")
    cap = ("9f9faf", "7f878f")
    hull = {p for p, c in cell.px.items() if c in blue}
    shade = {p for p, c in cell.px.items() if c == "576f77"}
    # A sombra do casco encosta no azul ou na tampa; a dos ímãs só no contorno.
    near = {p for p in shade if cell.count(p, blue + cap, N8)}
    cell.paint(hull, {"9fb7ff": pal["md"], "778fb7": pal["dk"], "bfc7c7": pal["lt"], "efeff7": pal["hi"]})
    cell.paint(shade - near, {"576f77": pal["iron"]["7f8f97"]})
    cell.paint(near, {"576f77": pal["patd"]})
    cell.paint({p for p, c in cell.px.items() if c in cap}, {"9f9faf": pal["pat"], "7f878f": pal["patd"]})
    for p in hull:
        # Escorrido da tampa e da junta: pátina clara logo abaixo da sombra, coluna sim, coluna não.
        if cell.px[p] in ("778fb7", "9fb7ff") and (p[0], p[1] - 1) in near and p[0] % 2 == 0:
            cell.out[p] = pal["pat"]
    cell.paint({p for p, c in cell.px.items() if c == "47474f"}, {"47474f": pal["iron"]["47676f"]})
    cell.paint(cell.px, {"ffd700": pal["ant"][0], "df9f27": pal["ant"][1]})


# ------------------------------------------------------------------ Savana (115)
SAVANA = {
    "savana": {"fur": {"a75f1f": "d9a83c", "773f00": "a06c22", "df771f": "f6d876"}, "sock": {"a75f1f": "8e4a2a", "773f00": "5c2c1e", "df771f": "b4683a"},
               "bone": {"ffe79f": "fff4d6", "dfaf67": "dcc49a", "bf7727": "a07c50"},
               "helm": {"7f8f97": "b05a36", "47676f": "743220", "afb7bf": "d88a58", "d7dfdf": "f0b888"},
               "cub": {"7f8f97": "8fb060", "47676f": "4c7040", "afb7bf": "b8d488", "d7dfdf": "dcecb0"}},
    "s": {"fur": {"a75f1f": "c4583c", "773f00": "8a3034", "df771f": "f08c4c"}, "sock": {"a75f1f": "6c3450", "773f00": "44203c", "df771f": "985068"},
          "bone": {"ffe79f": "ffe08c", "dfaf67": "e8a850", "bf7727": "a86830"},
          "helm": {"7f8f97": "7c64a8", "47676f": "483a74", "afb7bf": "a890d0", "d7dfdf": "d0c0f0"},
          "cub": {"7f8f97": "8ccad0", "47676f": "3c708c", "afb7bf": "c0ecec", "d7dfdf": "ecffff"}},
}


def savana(cell, pal):
    fur = {p for p, c in cell.px.items() if c in pal["fur"]}
    base = max(p[1] for p in cell.px)
    cell.paint(fur, pal["fur"])
    # Pés e ponta da cauda sujos da terra, com a beirada em xadrez.
    cell.paint({p for p in fur if p[1] >= base - 4 or (p[1] == base - 5 and p[0] % 2 == 0)}, pal["sock"])
    cell.paint(cell.px, pal["bone"])
    grey = cell.blobs(("7f8f97", "47676f", "afb7bf", "d7dfdf"), N8)
    if grey:
        helm = max(grey, key=len)
        for blob in grey:
            cell.paint(blob, pal["helm"] if blob is helm or min(p[1] for p in blob) < max(p[1] for p in helm) - 1 else pal["cub"])


# ------------------------------------------------------------------ Aurora (131)
# A cortina de luz nasce na beira de baixo de cada plano claro do corpo e sobe: verde, verde-água, violeta e noite.
AURORA = {
    "aurora": {"mid": "2c3a86", "dark": "18205a", "veil": ("9cffb4", "3fd8a4", "3a90c0", "6a58cc", "4c48a4"),
               "belly": {"ffe79f": "dcd8fa", "dfaf67": "a49cdc", "bf7727": "685ca8"},
               "shell": {"47676f": "3878a8", "7f8f97": "74bce0", "afb7bf": "b4e8f8", "d7dfdf": "ecfdff"}},
    "s": {"mid": "6a2458", "dark": "3e1440", "veil": ("ffd884", "ff8c7c", "e8508c", "b03c9c", "862f7e"),
          "belly": {"ffe79f": "ffe6e0", "dfaf67": "e4a8b4", "bf7727": "a46480"},
          "shell": {"47676f": "6c5cb0", "7f8f97": "a898e0", "afb7bf": "d8ccfa", "d7dfdf": "faf4ff"}},
}


def aurora(cell, pal):
    light = {p for p, c in cell.px.items() if c == "7fcfff"}
    cell.paint(cell.px, {"1f9fe7": pal["mid"], "0067b7": pal["dark"], **pal["belly"], **pal["shell"]})
    for p in light:
        up = 0
        while (p[0], p[1] + up + 1) in light:
            up += 1
        cell.out[p] = pal["veil"][min(up, len(pal["veil"]) - 1)]


# ------------------------------------------------------------------ Campeão (66, 67, 68)
CHAMP = {
    "campeao": {"lt": "7c9cf0", "md": "4464c4", "dk": "283c86", "dd": "1a2658", "gold": ("fff4b0", "ffd23c", "d8941c", "94560e"),
                "trunk": "a81e34"},
    "s": {"lt": "e0707c", "md": "a83450", "dk": "6a1c40", "dd": "421030", "gold": ("fffbe0", "ffe07c", "e0a83c", "9c6824"),
          "trunk": "2c4cae"},
}


def campeao(cell, pal, dex):
    g = pal["gold"]
    body = {66: ("d7e7df", "8fafb7", "47876f"), 67: ("d7c7ef", "a797c7", "7f6f97"), 68: ("d7e7df", "8fafb7", "47876f")}[dex]
    table = dict(zip(body, (pal["lt"], pal["md"], pal["dk"])))
    table["5f4777"] = pal["dd"]
    if dex == 66:
        table.update({"d7a700": g[1], "a75f1f": g[2], "773f00": g[3]})
    elif dex == 67:
        table.update({"fff700": g[1], "dfb700": g[2], "a76f00": g[3]})
    else:
        table.update({"ffe79f": g[0], "fff700": g[1], "d7a700": g[2], "a75f1f": g[3]})
    cell.paint(cell.px, table)
    if dex == 67:
        # As veias dos braços viram frisos de ouro; olho e boca (perto do branco dos olhos ou com 9f0000) seguem vermelhos.
        eyes = [p for p, c in cell.px.items() if c == "ffffff"]
        for blob in cell.blobs(("d73f00", "ff875f", "9f0000"), N8):
            inside = {cell.px[p] for p in blob}
            face = "ff875f" not in inside and any(abs(p[0] - e[0]) <= 5 and abs(p[1] - e[1]) <= 5 for p in blob for e in eyes)
            if "9f0000" not in inside and not face:
                cell.paint(blob, {"d73f00": g[2], "ff875f": g[1]})
    if dex == 66:
        # O Machop não tem cinto na folha: uma linha de ouro na cintura, com a sombra embaixo e a fivela no meio.
        base = max(p[1] for p in cell.px)
        torso = [x for (x, y), c in cell.px.items() if c in body and base - 14 <= y <= base - 6]
        cx = round(sum(torso) / len(torso))
        best, row = set(), base - 6
        for y in (base - 6, base - 5, base - 7):
            # Das três linhas da cintura, a que o braço e o contorno menos cortam.
            run = {cx} if cell.px.get((cx, y)) in body else set()
            for step in (-1, 1):
                x = cx + step
                while run and cell.px.get((x, y)) in body and abs(x - cx) <= 4:
                    run.add(x)
                    x += step
            if len(run) > len(best) + 1:
                best, row = run, y
        if best:
            run = best
            for x in run:
                cell.out[(x, row)] = g[0] if x == cx else g[1]
                if cell.px.get((x, row + 1)) in body:
                    cell.out[(x, row + 1)] = g[2] if x == cx else pal["dk"]
    if dex in (67, 68):
        # Calção: o preto cheio logo abaixo do ouro do cinto (não o contorno, que tem 1 px).
        belt = {p for p, c in cell.px.items() if c in ("fff700", "d7a700", "dfb700", "a76f00")}
        black = {p for p, c in cell.px.items() if c == BLACK}
        mid = (min(p[1] for p in cell.px) + max(p[1] for p in cell.px)) / 2.0
        for p in black:
            if cell.count(p, (BLACK,), N8) >= 6 and p[1] > mid and any(abs(p[0] - q[0]) <= 6 and 0 <= p[1] - q[1] <= 5 for q in belt):
                cell.out[p] = pal["trunk"]


PAINT = {
    "cobre": (COPPER, lambda c, pal, dex: cobre_big(c, pal) if dex == 462 else cobre_small(c, pal)),
    "savana": (SAVANA, lambda c, pal, dex: savana(c, pal)),
    "aurora": (AURORA, lambda c, pal, dex: aurora(c, pal)),
    "campeao": (CHAMP, campeao),
}


def sheet(path, spec, paint, pal, dex):
    src = Image.open(path).convert("RGBA")
    out = src.copy()
    w, h = spec["w"], spec["h"]
    for row in range(spec["r"]):
        for col in range(spec["n"]):
            at = (col * w, row * h)
            cell = Cell(src.crop((at[0], at[1], at[0] + w, at[1] + h)), w, h)
            if not cell.px:
                continue
            paint(cell, pal, dex)
            for (x, y), c in cell.out.items():
                out.putpixel((at[0] + x, at[1] + y), rgb(c) + (src.getpixel((at[0] + x, at[1] + y))[3],))
    return out


def main():
    meta = json.load(open(os.path.join(ROOT, "data", "sprites_meta.json"), encoding="utf-8"))
    skins = json.load(open(os.path.join(ROOT, "data", "skins_port.json"), encoding="utf-8"))["skins"]
    for sk in skins:
        if sys.argv[1:] and sk["id"] not in sys.argv[1:]:
            continue
        pals, paint = PAINT[sk["id"]]
        for dex in sk["dex"]:
            for sub, key in (("", sk["id"]), ("s", "s")):
                folder = os.path.join(MONS, str(dex), sk["id"], sub)
                os.makedirs(folder, exist_ok=True)
                for anim in ANIMS:
                    sheet(os.path.join(MONS, str(dex), anim + ".png"), meta[str(dex)][anim], paint, pals[key], dex).save(
                        os.path.join(folder, anim + ".png"), optimize=True)
        print(sk["id"], sk["dex"])


if __name__ == "__main__":
    main()
