#!/usr/bin/env python3
"""Divide a folha inteira de uma vista (5 linhas: idle, walk, attack, hurt, faint) em uma tira por ação.

Uso: python3 tools/split_monster_sheet.py <folha.png ou .webp> <pasta de saída>
Saída: idle.png, walk.png, attack.png, hurt.png e faint.png na pasta, prontos para
tools/build_monster_atlas.py. Se a folha tiver fundo magenta (#FF00FF) em vez de transparência, ele é
removido (com tolerância para o ruído do gerador). Só precisa do Pillow.
"""
import sys
from pathlib import Path

from PIL import Image

ROWS = ["idle", "walk", "attack", "hurt", "faint"]
ALPHA_MIN = 20
GAP = 14  # linhas vazias mínimas entre duas linhas da folha (px de origem)
PAD = 8


def key_magenta(img: Image.Image) -> None:
    if img.getpixel((2, 2))[3] < 8:
        return  # já é transparente
    px = img.load()
    for y in range(img.height):
        for x in range(img.width):
            r, g, b, _ = px[x, y]
            if r > 180 and b > 180 and g < 130 and abs(r - b) < 70:
                px[x, y] = (0, 0, 0, 0)


def row_bands(img: Image.Image) -> list[tuple[int, int]]:
    alpha = img.getchannel("A").point(lambda v: 255 if v > ALPHA_MIN else 0)
    rows = list(alpha.resize((1, img.height), Image.BOX).getdata())
    bands, start, last = [], None, None
    for y, v in enumerate(rows):
        if v > 0:
            start = y if start is None else start
            last = y
        elif start is not None and y - last > GAP:
            bands.append((start, last))
            start = None
    if start is not None:
        bands.append((start, last))
    return bands


def main() -> None:
    sheet, out = Path(sys.argv[1]), Path(sys.argv[2])
    img = Image.open(sheet).convert("RGBA")
    key_magenta(img)
    bands = row_bands(img)
    if len(bands) != len(ROWS):
        sys.exit(f"esperava {len(ROWS)} linhas na folha e achei {len(bands)}: {bands}")
    out.mkdir(parents=True, exist_ok=True)
    for name, (y0, y1) in zip(ROWS, bands):
        img.crop((0, max(0, y0 - PAD), img.width, min(img.height, y1 + PAD + 1))).save(out / f"{name}.png")
    print(f"{len(ROWS)} tiras em {out}")


if __name__ == "__main__":
    main()
