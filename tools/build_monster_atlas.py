#!/usr/bin/env python3
"""Monta o atlas de uma vista de um monstro autoral a partir das tiras geradas (uma PNG por ação).

Uso: python3 tools/build_monster_atlas.py <pasta com idle/walk/attack/hurt/faint.png> <nome da vista> [--height=N] [--ref=<pasta da vista de frente>] [--uniform] [--preview]
`--height` é a altura do monstro em px de atlas na escala de referência (padrão HEIGHT); a célula e a linha do
chão acompanham (CELL = 1,5 × altura, múltiplo de 8). Sem `--ref`, a escala é a do Lumepega (REF_*). Para
outro monstro passe `--ref=<pasta das tiras da vista de frente>` em TODAS as vistas dele: o quadro 1 do idle
de frente passa a ter `--height` px e as outras vistas e ações seguem a mesma escala (pela régua do contorno).
Com `--uniform` a régua do contorno não é usada: toda ação e vista sai na mesma escala (`--height` / altura do
idle de frente na origem). Serve para monstros gerados como folhas inteiras por vista, em que o gerador já manteve
o tamanho do pixel entre ações e vistas (a régua erra uns ±15% e desproporciona as vistas).
Saída na mesma pasta: <vista>_atlas.png (linhas = ações, colunas = quadros, célula CELL x CELL) e
<vista>_atlas.json (durações em ms, âncora dos pés, quadros por ação).

O que faz: recorta os quadros pelas faixas de alpha, normaliza a escala entre as imagens (a espessura do
contorno serve de régua: cada imagem foi gerada numa escala), reduz para a grade do jogo, endurece a
borda (alfa 0/255) e junta a paleta de todos os quadros (uma só, PALETTE cores). Os quadros de uma tira
mantêm a posição vertical relativa (o corpo que sobe no andar continua subindo); o ponto mais baixo da tira
fica na linha do chão (BASELINE). Na horizontal o quadro se centra no corpo (centroide da metade de baixo).
Só precisa do Pillow.
"""
import json
import sys
from pathlib import Path

from PIL import Image

HEIGHT = 96  # altura padrão do monstro, em px de atlas
REF_OUTLINE = 9.8  # espessura de contorno de referência (px de origem), a do andar de frente
REF_SOURCE_HEIGHT = 443  # altura do monstro nas tiras de origem na escala de referência (px)
PALETTE = 40
CELL = BASELINE = CENTER_X = 0  # definidos em main() a partir da altura
ATLAS_SCALE = 0.0
ALPHA_MIN = 20  # abaixo disso o pixel é fundo
GAP = 25  # espaço vazio mínimo entre quadros (px de origem)

# Ordem das linhas, quadros esperados, duração de cada quadro (ms) e se repete.
ANIMS = [
    ("idle", 4, [220, 160, 220, 160], True),
    ("walk", 4, [120, 120, 120, 120], True),
    ("attack", 4, [160, 90, 110, 160], False),
    ("hurt", 2, [110, 150], False),
    ("faint", 3, [220, 220, 500], False),
]


def frame_boxes(img: Image.Image, expected: int) -> list[tuple[int, int, int, int]]:
    alpha = img.getchannel("A").point(lambda v: 255 if v > ALPHA_MIN else 0)
    cols = list(alpha.resize((img.width, 1), Image.BOX).getdata())
    # Quadros que quase se tocam (golpe esticado) só se separam com um espaço menor: tenta GAP e vai baixando.
    for gap in (GAP, 12, 6, 3, 1):
        bands, start, last = [], None, None
        for x, v in enumerate(cols):
            if v > 0:
                start = x if start is None else start
                last = x
            elif start is not None and x - last > gap:
                bands.append((start, last))
                start = None
        if start is not None:
            bands.append((start, last))
        if len(bands) == expected:
            break
    if len(bands) != expected:
        sys.exit(f"esperava {expected} quadros e achei {len(bands)}")
    boxes = []
    for x0, x1 in bands:
        bb = alpha.crop((x0, 0, x1 + 1, img.height)).getbbox()
        boxes.append((x0 + bb[0], bb[1], x0 + bb[2], bb[3]))
    return boxes


def outline_width(img: Image.Image) -> float:
    """Espessura do contorno em px de origem, a régua de escala de cada imagem: média dos percentis 10 a 30 das corridas de
    pixels bem escuros, na horizontal e na vertical juntas (só uma direção superestima o contorno em vistas
    de lado, onde as bordas são quase horizontais)."""
    px = img.load()
    runs = []
    for y in range(0, img.height, 6):
        run = 0
        for x in range(img.width):
            p = px[x, y]
            if p[3] > 200 and p[0] + p[1] + p[2] < 150:
                run += 1
            else:
                if 2 <= run <= 45:
                    runs.append(run)
                run = 0
    for x in range(0, img.width, 6):
        run = 0
        for y in range(img.height):
            p = px[x, y]
            if p[3] > 200 and p[0] + p[1] + p[2] < 150:
                run += 1
            else:
                if 2 <= run <= 45:
                    runs.append(run)
                run = 0
    runs.sort()
    n = len(runs)
    low = runs[n // 10 : 3 * n // 10]
    return sum(low) / len(low)


def body_center_x(frame: Image.Image) -> float:
    """Centro horizontal do corpo: centroide do alfa da metade de baixo (a cauda e as pontas não puxam)."""
    lower = frame.getchannel("A").crop((0, frame.height // 2, frame.width, frame.height))
    weights = list(lower.resize((frame.width, 1), Image.BOX).getdata())
    total = sum(weights)
    return sum(i * w for i, w in enumerate(weights)) / total + 0.5


def main() -> None:
    folder, view = Path(sys.argv[1]), sys.argv[2]
    height = next((int(a.split("=")[1]) for a in sys.argv if a.startswith("--height=")), HEIGHT)
    global CELL, BASELINE, CENTER_X, ATLAS_SCALE, REF_OUTLINE
    ref = next((a.split("=", 1)[1] for a in sys.argv if a.startswith("--ref=")), None)
    ref_source_height = REF_SOURCE_HEIGHT
    if ref:  # calibra pela vista de frente do próprio monstro
        ref_img = Image.open(Path(ref) / "idle.png").convert("RGBA")
        ref_source_height = frame_boxes(ref_img, 4)[0][3] - frame_boxes(ref_img, 4)[0][1]
        REF_OUTLINE = outline_width(ref_img)
    CELL = -(-round(height * 3 / 2) // 8) * 8
    BASELINE = round(CELL * 0.92)  # linha do chão na célula (ponto mais baixo da tira)
    CENTER_X = CELL // 2
    ATLAS_SCALE = height / ref_source_height  # px de atlas por px de origem na escala de referência
    # Ajuste fino opcional por ação (a régua do contorno erra uns ±8%): <pasta>/scale_overrides.json,
    # por exemplo {"walk": 0.92} multiplica a escala do andar.
    overrides_file = folder / "scale_overrides.json"
    overrides = json.loads(overrides_file.read_text()) if overrides_file.exists() else {}
    rows: list[list[Image.Image]] = []
    meta = {"cell": CELL, "anchor": [CENTER_X, BASELINE], "anims": {}}
    for name, count, durations, loop in ANIMS:
        img = Image.open(folder / f"{name}.png").convert("RGBA")
        ruler = 1.0 if "--uniform" in sys.argv else REF_OUTLINE / outline_width(img)
        scale = ATLAS_SCALE * ruler * float(overrides.get(name, 1.0))
        boxes = frame_boxes(img, count)
        lowest = max(b[3] for b in boxes)
        frames = []
        for box in boxes:
            crop = img.crop(box)
            size = (max(1, round(crop.width * scale)), max(1, round(crop.height * scale)))
            small = crop.resize(size, Image.LANCZOS)
            cell = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
            left = round(CENTER_X - body_center_x(small))
            top = round(BASELINE - (lowest - box[3]) * scale - small.height)
            if left < 0 or top < 0 or left + small.width > CELL:
                sys.exit(f"{name}: quadro fora da célula ({left}, {top}, {small.width}x{small.height})")
            cell.alpha_composite(small, (left, top))
            frames.append(cell)
        rows.append(frames)
        meta["anims"][name] = {"row": len(rows) - 1, "frames": count, "ms": durations, "loop": loop}
    # Paleta única de todos os quadros, e borda dura (alfa 0 ou 255).
    opaque = [p[:3] for fr in rows for f in fr for p in f.getdata() if p[3] >= 128]
    mosaic = Image.new("RGB", (len(opaque), 1))
    mosaic.putdata(opaque)
    palette = mosaic.quantize(colors=PALETTE, method=Image.MEDIANCUT, dither=Image.NONE)
    atlas = Image.new("RGBA", (CELL * 4, CELL * len(rows)), (0, 0, 0, 0))
    for r, frames in enumerate(rows):
        for c, f in enumerate(frames):
            alpha = f.getchannel("A").point(lambda v: 255 if v >= 128 else 0)
            rgb = f.convert("RGB").quantize(palette=palette, dither=Image.NONE).convert("RGB")
            rgb.putalpha(alpha)
            atlas.paste(rgb, (c * CELL, r * CELL))
    atlas.save(folder / f"{view}_atlas.png")
    (folder / f"{view}_atlas.json").write_text(json.dumps(meta, indent=1) + "\n")
    print(f"{view}_atlas.png {atlas.size}, {sum(len(r) for r in rows)} quadros, paleta {PALETTE} cores")
    if "--preview" in sys.argv:
        scale = 3
        sheet = Image.new("RGBA", (atlas.width * scale, atlas.height * scale), (26, 40, 30, 255))
        big = atlas.resize((atlas.width * scale, atlas.height * scale), Image.NEAREST)
        sheet.alpha_composite(big)
        sheet.save(folder / f"{view}_preview.png")


if __name__ == "__main__":
    main()
