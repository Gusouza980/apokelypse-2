#!/usr/bin/env python3
"""Gera todos os sons do plano docs/plans/2026-12-08-som.md e mede cada arquivo.

Síntese original, seeds fixas: rodar de novo gera os mesmos arquivos. Precisa de numpy (não vem no Python do
sistema). Sem venv com pip disponível, instale numa pasta fora do projeto e aponte o PYTHONPATH:

    python3 -m pip install --target /tmp/audio-pylib numpy
    PYTHONPATH=/tmp/audio-pylib python3 tools/audio/gen_all.py            # tudo
    PYTHONPATH=/tmp/audio-pylib python3 tools/audio/gen_all.py --only camp_music,thunder_0
    PYTHONPATH=/tmp/audio-pylib python3 tools/audio/gen_all.py --check    # só mede o que já existe

Saída em assets/audio/{music,ambient,weather,elite}/ (WAV 16 bits; o Godot importa com QOA). Loops levam o bloco
`smpl` (loop do quadro 0 ao fim) e o AudioDirector também liga o loop ao carregar. A medição imprime pico, RMS,
quadros cortados (|x| ≥ 0,999), degrau na emenda (|x[0] − x[n−1]| comparado à mediana de |Δx|) e DC.
"""

import argparse
import os
import sys
import time
import wave

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import gen_ambience as A  # noqa: E402
import gen_music as M  # noqa: E402
import gen_scream as G  # noqa: E402
import gen_sfx as X  # noqa: E402
import synth as S  # noqa: E402

ROOT = os.path.normpath(os.path.join(HERE, "..", ".."))
OUT = os.path.join(ROOT, "assets", "audio")

# nome: (pasta, função que devolve (sinal, sr), loop?, nível). Nível: ("rms", dBFS) para camadas contínuas ou
# ("peak", dBFS) para sons de uma vez. O equilíbrio entre camadas mora aqui (fácil de ajustar) e nos volumes do
# AudioDirector (AudioDirector.LAYER_DB).
_cache = {}


def _run_pair():
    if "run" not in _cache:
        _cache["run"] = M.run_music()
    return _cache["run"]


JOBS = {
    "camp_music": ("music", lambda: (M.camp_music(sr=22050)[0], 22050), True, ("rms", -19.0)),
    "run_music": ("music", lambda: (_run_pair()[0], 32000), True, ("rms", -17.0)),
    "run_boss": ("music", lambda: (mono(M.run_boss(_run_pair()[1])), 32000), True, ("rms", -21.0)),
    "camp_crickets": ("ambient", lambda: (A.crickets(), A.SR), True, ("rms", -31.0)),
    "camp_leaves": ("ambient", lambda: (A.leaves(), A.SR), True, ("rms", -28.0)),
    "camp_fire": ("ambient", lambda: (mono(A.fire()), A.SR), True, ("rms", -27.0)),
    "camp_water": ("ambient", lambda: (mono(A.water()), A.SR), True, ("rms", -32.0)),
    "forest_insects": ("ambient", lambda: (mono(A.forest_insects()), A.SR), True, ("rms", -30.0)),
    "owl_0": ("ambient", lambda: (A.owl(variant=0), A.SR), False, ("peak", -9.0)),
    "owl_1": ("ambient", lambda: (A.owl(variant=1), A.SR), False, ("peak", -9.0)),
    "rain_light": ("weather", lambda: (A.rain(heavy=False), A.SR), True, ("rms", -27.0)),
    "rain_heavy": ("weather", lambda: (A.rain(seed=22, heavy=True), A.SR), True, ("rms", -20.0)),
    "thunder_0": ("weather", lambda: (A.thunder(variant=0), A.SR), False, ("peak", -1.0)),
    "thunder_1": ("weather", lambda: (A.thunder(variant=1), A.SR), False, ("peak", -2.5)),
    "thunder_2": ("weather", lambda: (A.thunder(variant=2), A.SR), False, ("peak", -5.0)),
    "wind": ("weather", lambda: (A.wind(), A.SR), True, ("rms", -23.0)),
    "snow": ("weather", lambda: (mono(A.snow()), A.SR), True, ("rms", -29.0)),
    "heat": ("weather", lambda: (mono(A.heat()), A.SR), True, ("rms", -31.0)),
    "sand": ("weather", lambda: (mono(A.sand()), A.SR), True, ("rms", -25.0)),
    "fog": ("weather", lambda: (mono(A.fog()), A.SR), True, ("rms", -27.0)),
    "bell_far": ("weather", lambda: (A.bell_far(), A.SR), False, ("peak", -10.0)),
}
# Grito dos elites: cry de cada tipo (2 variações) + a onda de energia (3 variações), tocados juntos pelo AudioDirector.
for _k in G.TYPES:
    for _v in (0, 1):
        JOBS["cry_%s_%d" % (_k, _v)] = ("elite", (lambda k=_k, v=_v: (G.elite_cry(k, v), G.SR)), False, ("peak", -1.0))
# Efeitos de combate e de jogo (gen_sfx.py): o nível já sai do gerador ("keep").
for _k in X.KINDS:
    for _t in X.TYPES:
        for _v in (0, 1, 2):
            JOBS["shot_%s_%s_%d" % (_k, _t, _v)] = ("sfx", (lambda k=_k, t=_t, v=_v: X.shot(k, t, v)), False, ("keep", 0.0))
for _n, (_f, _count, _p) in X.SFX_DEFS.items():
    for _v in range(_count):
        JOBS["%s_%d" % (_n, _v)] = ("sfx", (lambda n=_n, v=_v: X.sfx(n, v)), False, ("keep", 0.0))
for _v in (0, 1, 2):
    JOBS["scream_waves_%d" % _v] = ("elite", (lambda v=_v: (G.scream_waves(v), G.SR)), False, ("peak", -3.0))


def mono(x):
    return x.mean(axis=1) if x.ndim == 2 else x


def level(x, sr, loop, target):
    """Tira DC/subgrave inútil (< 20 Hz), leva ao nível alvo e segura os picos com o limitador sem memória."""
    n = x.shape[0]
    x = S.highpass(x, sr, 20.0, 2, circular=loop)[:n]
    kind, val = target
    if kind == "keep":
        return x
    if kind == "rms":
        x = x * (10 ** (val / 20.0) / (np.sqrt(np.mean(x ** 2)) + 1e-12))
        return S.soft_limit(x, 0.8, 0.95)
    return S.normalize(x, 10 ** (val / 20.0))


def read_wav(path):
    with wave.open(path, "rb") as w:
        ch, sr, n = w.getnchannels(), w.getframerate(), w.getnframes()
        x = np.frombuffer(w.readframes(n), dtype="<i2").astype(float) / 32767.0
    return x.reshape(-1, ch), sr


def measure(path, loop):
    x, sr = read_wav(path)
    mono = x.mean(axis=1)
    peak = np.max(np.abs(x))
    rms = np.sqrt(np.mean(x ** 2))
    clipped = int(np.sum(np.abs(x) >= 0.999))
    dx = np.abs(np.diff(x, axis=0))
    med = float(np.median(dx)) + 1e-9
    p999 = float(np.percentile(dx, 99.9)) + 1e-9
    seam = float(np.max(np.abs(x[0] - x[-1])))
    head = float(np.max(np.abs(x[:16]))) if not loop else 0.0
    tail = float(np.max(np.abs(x[-64:]))) if not loop else 0.0
    return {
        "file": os.path.relpath(path, ROOT), "sr": sr, "ch": x.shape[1], "secs": x.shape[0] / sr, "frames": x.shape[0],
        "kb": os.path.getsize(path) // 1024, "peak_db": S.db(peak), "rms_db": S.db(rms), "clipped": clipped,
        "dc": float(np.mean(mono)), "seam": seam, "seam_vs_med": seam / med, "seam_vs_p999": seam / p999,
        "tail": tail, "head": head, "loop": loop,
    }


def report(rows):
    print("%-34s %6s %2s %7s %6s %7s %7s %4s %9s %8s" % ("arquivo", "Hz", "ch", "s", "KB", "pico", "RMS", "clip", "emenda/med", "emenda/p99.9"))
    total = 0
    bad = []
    for r in rows:
        total += r["kb"]
        seam = "%9.2f %8.2f" % (r["seam_vs_med"], r["seam_vs_p999"]) if r["loop"] else "  (fim %.4f)" % r["tail"]
        print("%-34s %6d %2d %7.2f %6d %7.1f %7.1f %4d %s" % (r["file"], r["sr"], r["ch"], r["secs"], r["kb"], r["peak_db"], r["rms_db"], r["clipped"], seam))
        if r["clipped"] > 0 or r["peak_db"] > -0.1:
            bad.append(r["file"] + ": corte")
        if r["loop"] and r["seam_vs_p999"] > 1.0:
            bad.append(r["file"] + ": degrau na emenda maior que o Δ de 99,9% do arquivo")
        if not r["loop"] and r["tail"] > 0.01:
            bad.append(r["file"] + ": não termina em silêncio")
        if abs(r["dc"]) > 0.005:
            bad.append(r["file"] + ": DC %.4f" % r["dc"])
    print("total %.1f MB" % (total / 1024.0))
    for b in bad:
        print("PROBLEMA", b)
    return not bad


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", default="")
    ap.add_argument("--check", action="store_true")
    args = ap.parse_args()
    names = []
    for s in [s for s in args.only.split(",") if s] or list(JOBS):
        names += [k for k in JOBS if k.startswith(s[:-1])] if s.endswith("*") else [s]
    rows = []
    for name in names:
        folder, fn, loop, target = JOBS[name]
        d = os.path.join(OUT, folder)
        os.makedirs(d, exist_ok=True)
        path = os.path.join(d, name + ".wav")
        if not args.check:
            t0 = time.time()
            x, sr = fn()
            x = level(x, sr, loop, target)
            if not loop and target[0] != "keep":
                x = S.fade(x, sr, 0.0, 0.05)
            S.write_wav(path, x, sr, loop=loop, seed=sum(map(ord, name)))
            print("gerado %s (%.1f s)" % (name, time.time() - t0), flush=True)
        if os.path.exists(path):
            rows.append(measure(path, loop))
    ok = report(rows)
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
