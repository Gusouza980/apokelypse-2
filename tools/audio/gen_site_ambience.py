"""Ambientes dos locais especiais da fatia K6 (plano docs/plans/2026-12-09-kanto.md): Monte Lua, Esconderijo Rocket e
Torre Pokémon. Síntese própria, sem amostras baixadas, só com a biblioteca padrão do Python (o gen_all.py usa numpy, que
esta máquina não tem; o formato de saída é o mesmo: WAV PCM 16 bits mono 22,05 kHz com o bloco `smpl` de loop, que o
importador do Godot lê). Seeds fixas: rodar de novo gera os mesmos arquivos.

Emenda: cada loop é renderizado com FADE s a mais e o rabo é misturado (cross-fade de potência igual) no começo, então o
fim emenda no começo sem degrau. Nível: RMS alvo de −30 dBFS (as camadas contínuas do gen_all ficam entre −27 e −32) com o
pico limitado a −1 dBFS.

- cave_drips (Monte Lua): ronco grave da caverna, ar que passa nas fendas (faixa que cresce e some), gotas que caem em
  poças (tom que sobe rápido com o eco da caverna) e estalos de pedra ao longe.
- hideout_hum (Esconderijo Rocket): zumbido elétrico de 60 Hz com harmônicos, ventilação, o tique-taque das esteiras, o
  apito agudo dos servidores e um alarme distante ("uí-ou") de tempos em tempos.
- tower_wind (Torre Pokémon): vento que uiva (ressonância que anda), rangidos de madeira, um sino distante e um lamento
  vocal fraco (formantes) que aparece e some.
- cerulean_river (Caverna Cerúlea, fatia K7): o rio subterrâneo que corre (ruído filtrado com a ondulação da correnteza), o
  zumbido grave psíquico que respira (duas notas quase iguais que batem), sinos de cristal agudos com brilho e eco longo, e
  gotas no rio.

Uso: python3 tools/audio/gen_site_ambience.py [nome ...]
"""

import math
import os
import random
import struct
import sys
import wave

SR = 22050
DUR = 14.0
FADE = 1.5
ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "audio", "ambient"))
TAU = 2.0 * math.pi


def zeros(n):
    return [0.0] * n


def lowpass(x, fc):
    a = 1.0 - math.exp(-TAU * fc / SR)
    y = 0.0
    out = [0.0] * len(x)
    for i, v in enumerate(x):
        y += a * (v - y)
        out[i] = y
    return out


def highpass(x, fc):
    lp = lowpass(x, fc)
    return [a - b for a, b in zip(x, lp)]


def bandpass(x, fc, q, fc_curve=None):
    """Ressonador de 2 polos (biquad de banda); `fc_curve` (lista) faz o centro andar."""
    out = [0.0] * len(x)
    y1 = y2 = 0.0
    x1 = x2 = 0.0
    for i, v in enumerate(x):
        f = fc_curve[i] if fc_curve is not None else fc
        w = TAU * f / SR
        alpha = math.sin(w) / (2.0 * q)
        b0 = alpha
        a0 = 1.0 + alpha
        a1 = -2.0 * math.cos(w)
        a2 = 1.0 - alpha
        y = (b0 * v - b0 * x2 - a1 * y1 - a2 * y2) / a0
        x2, x1 = x1, v
        y2, y1 = y1, y
        out[i] = y
    return out


def noise(rng, n):
    return [rng.uniform(-1.0, 1.0) for _ in range(n)]


def brown(rng, n):
    y = 0.0
    out = [0.0] * n
    for i in range(n):
        y = (y + rng.uniform(-1.0, 1.0) * 0.02) * 0.998
        out[i] = y
    return out


def slow(rng, n, rate, lo, hi):
    """Curva lenta (soma de 3 senos de fase sorteada) entre lo e hi."""
    ph = [rng.uniform(0, TAU) for _ in range(3)]
    fr = [rate * k for k in (1.0, 1.7, 2.9)]
    out = [0.0] * n
    for i in range(n):
        t = i / SR
        v = (math.sin(TAU * fr[0] * t + ph[0]) + 0.6 * math.sin(TAU * fr[1] * t + ph[1]) + 0.3 * math.sin(TAU * fr[2] * t + ph[2])) / 1.9
        out[i] = lo + (hi - lo) * (0.5 + 0.5 * v)
    return out


def place(buf, sig, at, amp):
    n = len(buf)
    for k, v in enumerate(sig):
        j = at + k
        if j >= n:
            break
        buf[j] += v * amp


def echo(x, delays, gain):
    """Eco de caverna: algumas linhas de atraso com realimentação (pente simples)."""
    out = x[:]
    for d, g in zip(delays, gain):
        m = int(d * SR)
        for i in range(m, len(out)):
            out[i] += out[i - m] * g
    return out


def mix(*layers):
    n = len(layers[0])
    return [sum(l[i] for l in layers) for i in range(n)]


def seam(x):
    """Cross-fade do rabo (FADE s) no começo: o loop de DUR s emenda sem degrau."""
    n = int(DUR * SR)
    f = int(FADE * SR)
    out = x[:n]
    for i in range(f):
        k = i / f
        out[i] = x[n + i] * math.cos(k * math.pi * 0.5) + out[i] * math.sin(k * math.pi * 0.5)
    return out


def level(x, rms_db=-30.0, peak_db=-1.0):
    rms = math.sqrt(sum(v * v for v in x) / len(x)) or 1e-9
    g = 10 ** (rms_db / 20.0) / rms
    peak = max(abs(v) for v in x) * g
    lim = 10 ** (peak_db / 20.0)
    if peak > lim:
        g *= lim / peak
    mean = sum(x) / len(x)
    return [(v - mean) * g for v in x]


def write(name, x, seed):
    os.makedirs(ROOT, exist_ok=True)
    path = os.path.join(ROOT, name + ".wav")
    rng = random.Random(seed)
    frames = bytearray()
    for v in x:
        d = (rng.random() - rng.random()) / 32768.0
        q = int(round((v + d) * 32767.0))
        frames += struct.pack("<h", max(-32767, min(32767, q)))
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(bytes(frames))
    n = len(x)
    smpl = struct.pack("<9I", 0, 0, int(1e9 / SR), 60, 0, 0, 0, 1, 0) + struct.pack("<6I", 0, 0, 0, n - 1, 0, 0)
    with open(path, "r+b") as f:
        f.seek(0, 2)
        f.write(b"smpl" + struct.pack("<I", len(smpl)) + smpl)
        size = f.tell()
        f.seek(4)
        f.write(struct.pack("<I", size - 8))
    rms = 20 * math.log10(math.sqrt(sum(v * v for v in x) / n) or 1e-9)
    print("gerado %s: %.1f s, RMS %.1f dB, %d KB" % (name, n / SR, rms, os.path.getsize(path) // 1024))


def drip(rng):
    """Gota numa poça: um tom que sobe rápido (plic) com decaimento curto."""
    d = rng.uniform(0.05, 0.09)
    m = int(d * SR)
    f0 = rng.uniform(900, 1700)
    out = [0.0] * m
    ph = 0.0
    for i in range(m):
        t = i / SR
        f = f0 * (1.0 + 1.4 * t / d)
        ph += TAU * f / SR
        out[i] = math.sin(ph) * math.exp(-t * 55.0)
    return out


def cave_drips(seed=101):
    rng = random.Random(seed)
    n = int((DUR + FADE) * SR)
    rumble = lowpass(lowpass(brown(rng, n), 90.0), 70.0)
    swell = slow(rng, n, 0.07, 0.2, 1.0)
    air = bandpass(noise(rng, n), 420.0, 1.4, slow(rng, n, 0.05, 300.0, 620.0))
    air = [a * s * s * 0.25 for a, s in zip(air, swell)]
    drops = zeros(n)
    t = 0.0
    while t < DUR + FADE:
        t += rng.uniform(0.35, 1.6)
        place(drops, drip(rng), int(t * SR), rng.uniform(0.15, 0.45))
    for _ in range(5):
        at = rng.uniform(0, DUR)
        tick = [rng.uniform(-1, 1) * math.exp(-k / (SR * 0.006)) for k in range(int(SR * 0.04))]
        place(drops, lowpass(tick, 1200.0), int(at * SR), rng.uniform(0.15, 0.3))
    drops = echo(drops, [0.11, 0.23, 0.37], [0.42, 0.3, 0.2])
    return seam(mix([r * 3.0 for r in rumble], air, drops))


def hideout_hum(seed=202):
    rng = random.Random(seed)
    n = int((DUR + FADE) * SR)
    hum = zeros(n)
    wob = slow(rng, n, 0.1, 0.85, 1.0)
    for i in range(n):
        t = i / SR
        hum[i] = (math.sin(TAU * 60 * t) * 0.5 + math.sin(TAU * 120 * t) * 0.3 + math.sin(TAU * 180 * t) * 0.18 + math.sin(TAU * 300 * t) * 0.06) * wob[i]
    vent = lowpass(highpass(noise(rng, n), 200.0), 1800.0)
    vent = [v * 0.28 for v in vent]
    belt = zeros(n)
    t = 0.0
    while t < DUR + FADE:
        t += 0.19 + rng.uniform(-0.01, 0.01)
        tick = [rng.uniform(-1, 1) * math.exp(-k / (SR * 0.004)) for k in range(int(SR * 0.02))]
        place(belt, bandpass(tick, 2600.0, 3.0), int(t * SR), rng.uniform(0.5, 0.9))
    whine = [math.sin(TAU * 2400 * i / SR) * 0.03 for i in range(n)]
    alarm = zeros(n)
    for at in (3.0, 10.5):
        m = int(1.6 * SR)
        sig = [0.0] * m
        ph = 0.0
        for k in range(m):
            tt = k / SR
            f = 700 + 280 * math.sin(TAU * 1.25 * tt)
            ph += TAU * f / SR
            env = math.sin(math.pi * tt / 1.6) ** 2
            sig[k] = (math.sin(ph) + 0.3 * math.sin(2 * ph)) * env
        sig = lowpass(sig, 1400.0)
        place(alarm, sig, int(at * SR), 0.12)
    alarm = echo(alarm, [0.17, 0.31], [0.35, 0.22])
    return seam(mix(hum, vent, belt, whine, alarm))


def tower_wind(seed=303):
    rng = random.Random(seed)
    n = int((DUR + FADE) * SR)
    gust = slow(rng, n, 0.06, 0.15, 1.0)
    howl = bandpass(noise(rng, n), 500.0, 7.0, slow(rng, n, 0.08, 320.0, 820.0))
    howl = [h * g * 0.9 for h, g in zip(howl, gust)]
    hiss = lowpass(highpass(noise(rng, n), 900.0), 3000.0)
    hiss = [h * g * 0.12 for h, g in zip(hiss, gust)]
    creak = zeros(n)
    for _ in range(4):
        at = rng.uniform(0, DUR)
        d = rng.uniform(0.25, 0.5)
        m = int(d * SR)
        sig = [0.0] * m
        f0 = rng.uniform(140, 220)
        ph = 0.0
        for k in range(m):
            tt = k / SR
            f = f0 * (1.0 + 0.3 * math.sin(TAU * 3.0 * tt))
            ph += TAU * f / SR
            pulse = 1.0 if math.sin(TAU * 38.0 * tt) > 0.6 else 0.0
            sig[k] = math.sin(ph) * pulse * math.sin(math.pi * tt / d)
        place(creak, lowpass(sig, 900.0), int(at * SR), 0.12)
    bell = zeros(n)
    at = 6.0
    m = int(3.5 * SR)
    sig = [0.0] * m
    for k in range(m):
        tt = k / SR
        sig[k] = (math.sin(TAU * 392 * tt) + 0.5 * math.sin(TAU * 392 * 2.76 * tt) + 0.25 * math.sin(TAU * 392 * 5.4 * tt)) * math.exp(-tt * 1.3)
    place(bell, sig, int(at * SR), 0.1)
    voice = zeros(n)
    for at, f0 in ((2.0, 220.0), (9.0, 196.0)):
        d = 2.6
        m = int(d * SR)
        sig = [0.0] * m
        ph = 0.0
        for k in range(m):
            tt = k / SR
            f = f0 * (1.0 + 0.012 * math.sin(TAU * 5.0 * tt) - 0.06 * tt / d)
            ph += TAU * f / SR
            sig[k] = sum(math.sin(h * ph) / h for h in range(1, 6)) * math.sin(math.pi * tt / d) ** 2
        sig = bandpass(sig, 600.0, 4.0)
        place(voice, sig, int(at * SR), 0.5)
    voice = echo(voice, [0.21, 0.4], [0.4, 0.25])
    return seam(mix(howl, hiss, creak, bell, voice))


def chime(rng):
    """Sino de cristal: parciais inarmônicas agudas com decaimento lento e um leve tremor."""
    d = rng.uniform(1.6, 2.6)
    m = int(d * SR)
    f0 = rng.choice([1318.5, 1567.98, 1760.0, 2093.0, 2349.3])
    parts = ((1.0, 1.0), (2.76, 0.45), (5.4, 0.18), (8.9, 0.07))
    out = [0.0] * m
    for i in range(m):
        t = i / SR
        trem = 1.0 + 0.003 * math.sin(TAU * 6.0 * t)
        v = 0.0
        for k, a in parts:
            v += a * math.sin(TAU * f0 * k * trem * t) * math.exp(-t * (1.6 + k * 0.6))
        out[i] = v * min(1.0, t * 400.0)
    return out


def cerulean_river(seed=404):
    rng = random.Random(seed)
    n = int((DUR + FADE) * SR)
    swell = slow(rng, n, 0.09, 0.55, 1.0)
    water = bandpass(noise(rng, n), 520.0, 0.9, slow(rng, n, 0.13, 380.0, 760.0))
    water = [w * s * 0.55 for w, s in zip(water, swell)]
    gurgle = bandpass(noise(rng, n), 210.0, 2.2, slow(rng, n, 0.3, 150.0, 300.0))
    gurgle = [g * 0.35 for g in gurgle]
    drone = zeros(n)
    breath = slow(rng, n, 0.05, 0.35, 1.0)
    for i in range(n):
        t = i / SR
        drone[i] = (math.sin(TAU * 55.0 * t) + 0.8 * math.sin(TAU * 55.6 * t) + 0.25 * math.sin(TAU * 110.4 * t)) * breath[i] * 0.33
    bells = zeros(n)
    t = 0.4
    while t < DUR + FADE:
        place(bells, chime(rng), int(t * SR), rng.uniform(0.05, 0.12))
        t += rng.uniform(1.4, 3.4)
    drops = zeros(n)
    t = 0.0
    while t < DUR + FADE:
        t += rng.uniform(0.8, 2.6)
        place(drops, drip(rng), int(t * SR), rng.uniform(0.08, 0.2))
    wet = echo(mix(bells, drops), [0.19, 0.33, 0.52], [0.45, 0.32, 0.22])
    return seam(mix(water, gurgle, drone, wet))


JOBS = {"cave_drips": (cave_drips, 101), "hideout_hum": (hideout_hum, 202), "tower_wind": (tower_wind, 303), "cerulean_river": (cerulean_river, 404)}


def main():
    names = sys.argv[1:] or list(JOBS)
    for name in names:
        fn, seed = JOBS[name]
        write(name, level(fn()), seed)


if __name__ == "__main__":
    main()
