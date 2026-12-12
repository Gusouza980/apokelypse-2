#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Traz do SpriteCollab (PMDCollab/SpriteCollab, CC BY-NC 4.0) o que o jogo ainda não tem
(plano 2026-12-12-sprites-novos-spritecollab):

  megas     folhas Idle/Walk/Shoot/Charge (+ brilhante em mega/s/) em assets/pokemon/<dex>/mega/,
            quadros em data/mega_sprites.json, espécie e pedra em data/mega.json, ícone da pedra
            (PokeAPI/sprites) em assets/items/mega/<slug>.png
  shinies   folhas brilhantes de espécies que ainda não têm, em assets/pokemon/<dex>/s/, e
            data/shiny_species.json. A folha brilhante só entra se for idêntica em tamanho à normal.

Uso:  python3 tools/import_collab.py megas|shinies|all
Sem aleatoriedade: o resultado só depende do estado do repositório remoto.
"""
import io
import json
import os
import re
import sys
import urllib.error
import urllib.request

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RAW = 'https://raw.githubusercontent.com/PMDCollab/SpriteCollab/master/sprite'
ITEM_URL = 'https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/items/%s.png'
MON = os.path.join(ROOT, 'assets', 'pokemon')

# (dex no jogo, pasta no SpriteCollab, sufixo X/Y/'' , slug da pedra no PokeAPI)
# Floette (670) fica de fora: só a última forma da linha megaevolui (Florges) e o sprite seria o da Floette.
# Zygarde: a forma "Mega" (0005); a "Mega_Skytemple" (0007) fica de variante, sem espaço no modelo de dados.
NEW_MEGAS = [
    (227, '0001', '', 'skarmorite'),
    (254, '0001', '', 'sceptilite'),
    (491, '0002', '', 'darkranite'),
    (530, '0001', '', 'excadrite'),
    (560, '0001', '', 'scraftinite'),
    (604, '0001', '', 'eelektrossite'),
    (691, '0001', '', 'dragalgite'),
    (701, '0001', '', 'hawluchanite'),
    (718, '0005', '', 'zygardite'),
    (780, '0001', '', 'drampanite'),
    (807, '0001', '', 'zeraorite'),
    (978, '0003', '', 'tatsugirinite'),
]
ANIMS = ['Idle', 'Walk', 'Shoot', 'Charge']
FALLBACK = {'Idle': ['Walk'], 'Walk': ['Idle'], 'Shoot': ['Attack', 'Strike', 'Idle'], 'Charge': ['DeepBreath', 'Idle']}
REQUIRED = ('Idle', 'Walk')


def fetch(url: str):
    last = None
    for _ in range(4):
        try:
            req = urllib.request.Request(url, headers={'User-Agent': 'apokelypse-2-import/1.0'})
            with urllib.request.urlopen(req, timeout=60) as r:
                return r.read()
        except urllib.error.HTTPError as e:
            if e.code == 404:
                return None
            last = e
        except Exception as e:  # noqa: BLE001 - rede: tenta de novo
            last = e
    print('    ! %s -> %s' % (url, last))
    return None


def parse_animdata(xml: str):
    anims = {}
    for blk in re.findall(r'<Anim>(.*?)</Anim>', xml, re.S):
        name = re.search(r'<Name>(\w+)</Name>', blk)
        if not name:
            continue
        copy = re.search(r'<CopyOf>(\w+)</CopyOf>', blk)
        if copy:
            anims[name.group(1)] = {'copyOf': copy.group(1)}
            continue
        fw = re.search(r'<FrameWidth>(\d+)</FrameWidth>', blk)
        fh = re.search(r'<FrameHeight>(\d+)</FrameHeight>', blk)
        if fw and fh:
            durs = [int(x) for x in re.findall(r'<Duration>(\d+)</Duration>', blk)]
            anims[name.group(1)] = {'w': int(fw.group(1)), 'h': int(fh.group(1)), 'n': len(durs), 'd': durs}
    return anims


def resolve(anims, name, seen=None):
    seen = seen or set()
    if name not in anims or name in seen:
        return None, None
    seen.add(name)
    a = anims[name]
    return resolve(anims, a['copyOf'], seen) if 'copyOf' in a else (name, a)


def ground_anchor(png: bytes, w: int, h: int):
    im = Image.open(io.BytesIO(png)).convert('RGBA')
    px = im.crop((0, 0, w, h)).load()
    xs = ys = n = 0
    for y in range(h):
        for x in range(w):
            if px[x, y][3] > 40:
                xs += x
                ys += y
                n += 1
    return (round(xs / n, 1), round(ys / n, 1)) if n else None


def save_png(png: bytes, path: str):
    """PNG com paleta exata (sem perda). Devolve (largura, altura)."""
    im = Image.open(io.BytesIO(png)).convert('RGBA')
    os.makedirs(os.path.dirname(path), exist_ok=True)
    cols = im.getcolors(256)
    if cols is None:
        im.save(path, 'PNG', optimize=True)
        return im.size
    colors = sorted((c for _, c in cols), key=lambda c: c[3])
    idx = {c: i for i, c in enumerate(colors)}
    pim = Image.new('P', im.size)
    pim.putdata([idx[p] for p in im.getdata()])
    flat = []
    for c in colors:
        flat += c[:3]
    pim.putpalette(flat + [0] * (768 - len(flat)))
    pim.save(path, 'PNG', optimize=True, transparency=bytes(c[3] for c in colors))
    return im.size


def pixels(png: bytes):
    im = Image.open(io.BytesIO(png)).convert('RGBA')
    return im.size, im.tobytes()


def download_set(base: str, out_dir: str, anims: dict, ref=None):
    """Baixa Idle/Walk/Shoot/Charge (com a mesma cadeia de reserva do web). Devolve {anim: meta}."""
    meta = {}
    for want in ANIMS:
        src = geom = None
        for cand in [want] + FALLBACK[want]:
            src, geom = resolve(anims, cand)
            if geom:
                break
        if not geom:
            continue
        png = fetch('%s/%s-Anim.png' % (base, src))
        if not png:
            continue
        w, h = save_png(png, os.path.join(out_dir, want + '.png'))
        cols, rows = w // geom['w'], h // geom['h']
        if cols < 1 or rows < 1:
            os.remove(os.path.join(out_dir, want + '.png'))
            continue
        r = ref.get(want) if ref else None
        if r and r['w'] == geom['w'] and r['h'] == geom['h']:
            ax, ay = r['ax'], r['ay']
        else:
            sh = fetch('%s/%s-Shadow.png' % (base, src))
            anchor = ground_anchor(sh, geom['w'], geom['h']) if sh else None
            ax, ay = anchor if anchor else (geom['w'] / 2, geom['h'] * 0.78)
        meta[want] = {'w': geom['w'], 'h': geom['h'], 'n': min(geom['n'], cols), 'r': rows,
                      'd': geom['d'][:cols], 'ax': ax, 'ay': ay}
    return meta


def load(path):
    with open(os.path.join(ROOT, path), encoding='utf-8') as f:
        return json.load(f)


def dump(path, data, indent=None):
    with open(os.path.join(ROOT, path), 'w', encoding='utf-8', newline='\n') as f:
        json.dump(data, f, ensure_ascii=False, indent=indent, separators=(',', ':') if indent is None else None)
        f.write('\n')


def import_megas():
    mega = load('data/mega.json')
    ms = load('data/mega_sprites.json')
    have = {int(r['dex']) for r in mega['species']}
    added = []
    for dex, sub, suf, slug in NEW_MEGAS:
        if dex in have:
            print('já existe', dex)
            continue
        base = '%s/%04d/%s' % (RAW, dex, sub)
        xml = fetch(base + '/AnimData.xml')
        if not xml:
            print('FALHOU AnimData', dex)
            continue
        anims = parse_animdata(xml.decode('utf-8', 'replace'))
        out = os.path.join(MON, str(dex), 'mega')
        normal = download_set(base, out, anims)
        if not all(a in normal for a in REQUIRED):
            print('FALHOU Idle/Walk', dex)
            continue
        ms['sheets'][str(dex)] = normal
        sbase = base + '/0000/0001'
        sxml = fetch(sbase + '/AnimData.xml')
        sanims = parse_animdata(sxml.decode('utf-8', 'replace')) if sxml else anims
        shiny = download_set(sbase, os.path.join(out, 's'), sanims, normal)
        same = all(a in shiny for a in REQUIRED) and all(
            shiny[a]['w'] == normal[a]['w'] and shiny[a]['h'] == normal[a]['h'] and shiny[a]['n'] == normal[a]['n']
            for a in shiny if a in normal)
        if same and set(shiny) == set(normal):
            ms['shiny'].append(dex)
        else:
            sdir = os.path.join(out, 's')
            if os.path.isdir(sdir):
                for f in os.listdir(sdir):
                    os.remove(os.path.join(sdir, f))
                os.rmdir(sdir)
        icon = fetch(ITEM_URL % slug)
        if icon:
            os.makedirs(os.path.join(ROOT, 'assets', 'items', 'mega'), exist_ok=True)
            with open(os.path.join(ROOT, 'assets', 'items', 'mega', slug + '.png'), 'wb') as f:
                f.write(icon)
        else:
            print('sem ícone da pedra', slug)
        mega['species'].append({'dex': dex, 'suf': suf, 'stone': slug})
        added.append(dex)
        print('mega ok', dex, sorted(normal), 'brilhante' if dex in ms['shiny'] else 'sem brilhante')
    ms['shiny'] = sorted(set(ms['shiny']))
    dump('data/mega.json', mega, indent=1)
    dump('data/mega_sprites.json', ms)
    print('megas novas:', added)


def import_shinies():
    shiny = set(load('data/shiny_species.json'))
    meta = load('data/sprites_meta.json')
    added = []
    for dex_s in sorted(meta, key=int):
        dex = int(dex_s)
        if dex in shiny:
            continue
        base = '%s/%04d/0000/0001' % (RAW, dex)
        nbase = '%s/%04d' % (RAW, dex)
        xml = fetch(base + '/AnimData.xml')
        nxml = fetch(nbase + '/AnimData.xml')
        if not xml or not nxml:
            continue
        sanims = parse_animdata(xml.decode('utf-8', 'replace'))
        nanims = parse_animdata(nxml.decode('utf-8', 'replace'))
        staged = {}
        ok = True
        for a in ANIMS:
            local = os.path.join(MON, dex_s, a + '.png')
            if not os.path.exists(local):
                continue
            with open(local, 'rb') as f:
                lpix = pixels(f.read())
            found = None
            for cand in [a] + FALLBACK[a]:
                nsrc, ngeom = resolve(nanims, cand)
                ssrc, sgeom = resolve(sanims, cand)
                if not ngeom or not sgeom:
                    continue
                npng = fetch('%s/%s-Anim.png' % (nbase, nsrc))
                if npng and pixels(npng) == lpix:
                    spng = fetch('%s/%s-Anim.png' % (base, ssrc))
                    if spng and pixels(spng)[0] == lpix[0]:
                        found = spng
                    break
            if found is None:
                ok = False
                break
            staged[a] = found
        if ok and all(a in staged for a in REQUIRED):
            for a, png in staged.items():
                save_png(png, os.path.join(MON, dex_s, 's', a + '.png'))
            shiny.add(dex)
            added.append(dex)
            print('brilhante ok', dex)
        else:
            print('sem brilhante utilizável', dex)
    dump('data/shiny_species.json', sorted(shiny))
    print('brilhantes novos:', added)


if __name__ == '__main__':
    what = sys.argv[1] if len(sys.argv) > 1 else 'all'
    if what in ('megas', 'all'):
        import_megas()
    if what in ('shinies', 'all'):
        import_shinies()
