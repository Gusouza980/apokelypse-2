#!/usr/bin/env python3
"""Sons e música da entrada do Mew (docs/plans/2026-12-04-mew-jogo-da-imitacao.md).

Síntese própria, só com a biblioteca padrão do Python (sem numpy), com seed fixa: rodar de novo
gera os mesmos arquivos, byte a byte. Nada é amostrado nem copiado: todas as notas da música são
composições deste arquivo (ré dórico com toques lídios), sem melodia de Pokémon.

Uso:
    python3 tools/gen_mew_audio.py [--out assets/audio/mew] [--only nome,nome]

Saída: WAV PCM 16 bits. Efeitos mono 44,1 kHz; música estéreo 32 kHz com introdução + trecho em
loop (mew_theme.json guarda o quadro onde o loop começa e termina, para o AudioStreamWAV).
O loop é tirado da segunda volta de uma renderização dupla: as caudas (reverb, notas longas) da
volta anterior já estão no começo do trecho, então a emenda não tem degrau.
"""

import argparse
import json
import math
import os
import random
import struct
import sys
import wave

SEED = 151
SR = 44100
MSR = 32000
TAU = math.pi * 2.0


# ------------------------------------------------------------------ utilidades

def write_wav(path, samples, rate, channels=1):
    """samples: lista de floats (mono) ou lista intercalada L,R (estéreo), em -1..1."""
    peak = max(1e-9, max(abs(s) for s in samples))
    data = bytearray()
    pack = struct.Struct('<h').pack
    for s in samples:
        v = int(round(max(-1.0, min(1.0, s)) * 32767.0))
        data += pack(v)
    with wave.open(path, 'wb') as w:
        w.setnchannels(channels)
        w.setsampwidth(2)
        w.setframerate(rate)
        w.writeframes(bytes(data))
    return peak


def normalize(buf, peak=0.89):
    m = max(1e-9, max(abs(s) for s in buf))
    k = peak / m
    return [s * k for s in buf]


def soft(x):
    return math.tanh(x)


def fade_edges(buf, rate, fin=0.004, fout=0.02):
    n = len(buf)
    a = max(1, int(fin * rate))
    b = max(1, int(fout * rate))
    for i in range(min(a, n)):
        buf[i] *= i / a
    for i in range(min(b, n)):
        buf[n - 1 - i] *= i / b
    return buf


class OnePole:
    """Filtro de um polo (passa-baixa); hp() devolve o passa-alta complementar."""

    def __init__(self, cutoff, rate):
        self.set(cutoff, rate)
        self.z = 0.0

    def set(self, cutoff, rate):
        self.a = math.exp(-TAU * max(1.0, cutoff) / rate)

    def lp(self, x):
        self.z = x * (1.0 - self.a) + self.z * self.a
        return self.z

    def hp(self, x):
        return x - self.lp(x)


class Biquad:
    """Passa-faixa / passa-baixa (RBJ)."""

    def __init__(self, kind, f, q, rate):
        self.kind = kind
        self.rate = rate
        self.q = q
        self.x1 = self.x2 = self.y1 = self.y2 = 0.0
        self.set(f)

    def set(self, f):
        f = max(20.0, min(self.rate * 0.45, f))
        w = TAU * f / self.rate
        cw, sw = math.cos(w), math.sin(w)
        al = sw / (2.0 * self.q)
        if self.kind == 'bp':
            b0, b1, b2 = al, 0.0, -al
        elif self.kind == 'hp':
            b0, b1, b2 = (1 + cw) / 2, -(1 + cw), (1 + cw) / 2
        else:
            b0, b1, b2 = (1 - cw) / 2, 1 - cw, (1 - cw) / 2
        a0, a1, a2 = 1 + al, -2 * cw, 1 - al
        self.b0, self.b1, self.b2 = b0 / a0, b1 / a0, b2 / a0
        self.a1, self.a2 = a1 / a0, a2 / a0

    def run(self, x):
        y = self.b0 * x + self.b1 * self.x1 + self.b2 * self.x2 - self.a1 * self.y1 - self.a2 * self.y2
        self.x2, self.x1 = self.x1, x
        self.y2, self.y1 = self.y1, y
        return y


def reverb(buf, rate, size=1.0, damp=0.35, wet=0.3):
    """Schroeder simples (4 pentes + 2 passa-tudo). Devolve buffer do mesmo tamanho."""
    combs = [int(rate * t * size) for t in (0.0297, 0.0371, 0.0411, 0.0437)]
    fb = [0.80, 0.79, 0.78, 0.77]
    lines = [[0.0] * c for c in combs]
    idx = [0, 0, 0, 0]
    lp = [0.0, 0.0, 0.0, 0.0]
    aps = [int(rate * 0.005), int(rate * 0.0017)]
    apl = [[0.0] * a for a in aps]
    api = [0, 0]
    out = [0.0] * len(buf)
    for n, x in enumerate(buf):
        acc = 0.0
        for c in range(4):
            line = lines[c]
            i = idx[c]
            y = line[i]
            lp[c] = y * (1.0 - damp) + lp[c] * damp
            line[i] = x + lp[c] * fb[c]
            idx[c] = i + 1 if i + 1 < combs[c] else 0
            acc += y
        acc *= 0.25
        for a in range(2):
            line = apl[a]
            i = api[a]
            d = line[i]
            v = acc + d * 0.5
            line[i] = v
            acc = d - v * 0.5
            api[a] = i + 1 if i + 1 < aps[a] else 0
        out[n] = x * (1.0 - wet) + acc * wet
    return out


def env_ad(t, a, d):
    if t < 0.0:
        return 0.0
    if t < a:
        return t / a
    return math.exp(-(t - a) / d)


def mix_into(dst, src, at, gain=1.0):
    for i, s in enumerate(src):
        j = at + i
        if 0 <= j < len(dst):
            dst[j] += s * gain


# ------------------------------------------------------------------ peças de efeito

def noise_burst(rng, dur, rate, color_lp=6000.0, color_hp=200.0, a=0.002, d=0.05):
    n = int(dur * rate)
    lo = OnePole(color_lp, rate)
    hi = OnePole(color_hp, rate)
    out = []
    for i in range(n):
        t = i / rate
        x = rng.uniform(-1, 1)
        x = hi.hp(lo.lp(x))
        out.append(x * env_ad(t, a, d))
    return out


def whoosh(rng, dur, rate, f0, f1, q=1.2, peak=0.5, gain=1.0):
    """Ruído num passa-faixa que varre de f0 a f1; envelope em sino com o pico em `peak` (0..1)."""
    n = int(dur * rate)
    bp = Biquad('bp', f0, q, rate)
    out = []
    for i in range(n):
        u = i / max(1, n - 1)
        if i % 32 == 0:
            bp.set(f0 * (f1 / f0) ** u)
        e = (u / peak) if u < peak else (1.0 - u) / (1.0 - peak)
        e = max(0.0, e) ** 1.6
        out.append(bp.run(rng.uniform(-1, 1)) * e * gain)
    return out


def tone(dur, rate, f_of, amp_of, harm=(1.0,), phase=0.0):
    """Oscilador por soma de parciais; f_of(t) e amp_of(t) definem altura e volume."""
    n = int(dur * rate)
    out = []
    ph = phase
    for i in range(n):
        t = i / rate
        f = f_of(t)
        ph += TAU * f / rate
        s = 0.0
        for k, h in enumerate(harm):
            if h:
                s += h * math.sin(ph * (k + 1))
        out.append(s * amp_of(t))
    return out


def chime(rate, f, dur, amp=1.0, decay=0.6, bright=1.0):
    """Sino de vidro: parciais inarmônicos com decaimentos diferentes."""
    parts = [(1.0, 1.0, decay), (2.76, 0.42 * bright, decay * 0.55), (5.40, 0.22 * bright, decay * 0.32),
             (8.93, 0.10 * bright, decay * 0.2)]
    n = int(dur * rate)
    out = [0.0] * n
    for ratio, g, d in parts:
        w = TAU * f * ratio / rate
        if f * ratio > rate * 0.45:
            continue
        for i in range(n):
            t = i / rate
            out[i] += math.sin(w * i) * g * env_ad(t, 0.002, d)
    return [s * amp for s in out]


# ------------------------------------------------------------------ efeitos da cena

def sfx_wind(rng):
    """Vento nas folhas, 8 s em loop: ruído grave com rajadas + farfalhar de folhas (estalidos)."""
    dur = 8.0
    n = int(dur * SR)
    lo = OnePole(500.0, SR)
    lo2 = OnePole(1400.0, SR)
    hp = OnePole(120.0, SR)
    rustle_bp = Biquad('bp', 3200.0, 0.8, SR)
    out = [0.0] * n
    # rajadas periódicas no comprimento do loop (senos com períodos que dividem 8 s)
    for i in range(n):
        t = i / SR
        gust = 0.55 + 0.25 * math.sin(TAU * t / 8.0 + 0.7) + 0.15 * math.sin(TAU * t / 4.0 + 2.1) + 0.05 * math.sin(TAU * t / 2.0)
        x = rng.uniform(-1, 1)
        body = hp.hp(lo.lp(x)) * 1.6 + lo2.lp(x) * 0.25
        leaf = rustle_bp.run(rng.uniform(-1, 1)) * (0.15 + 0.5 * max(0.0, gust - 0.6))
        out[i] = body * gust * 0.5 + leaf
    # farfalhar: grãos curtos, densidade segue as rajadas
    for _k in range(520):
        t0 = rng.uniform(0, dur)
        g = 0.55 + 0.25 * math.sin(TAU * t0 / 8.0 + 0.7)
        if rng.random() > g:
            continue
        grain = noise_burst(rng, 0.03, SR, 7000.0, 1800.0, 0.001, 0.008)
        at = int(t0 * SR)
        for i, s in enumerate(grain):
            out[(at + i) % n] += s * 0.35 * rng.uniform(0.4, 1.0)
    # emenda: os últimos 0,25 s cruzam com o começo
    cross = int(0.25 * SR)
    for i in range(cross):
        k = i / cross
        out[i] = out[i] * k + out[n - cross + i] * (1.0 - k)
    out = out[: n - cross]
    return normalize(out, 0.7)


def sfx_step(rng, variant):
    """Pata seca no pólen: estalo curto de grãos + baque macio."""
    dur = 0.16
    n = int(dur * SR)
    out = [0.0] * n
    crunch = noise_burst(rng, 0.09, SR, 5200.0 + variant * 600, 900.0, 0.001, 0.018)
    mix_into(out, crunch, 0, 0.7)
    for _ in range(5 + variant):
        g = noise_burst(rng, 0.02, SR, 8000.0, 2500.0, 0.0005, 0.004)
        mix_into(out, g, int(rng.uniform(0.0, 0.05) * SR), 0.35)
    f = 95.0 + variant * 12
    thump = tone(0.08, SR, lambda t: f * (1.0 - t * 2.5), lambda t: env_ad(t, 0.002, 0.025))
    mix_into(out, thump, 0, 0.5)
    return fade_edges(normalize(out, 0.75), SR)


def sfx_peek(rng):
    """Espiada: um 'fwip' rápido e leve."""
    out = whoosh(rng, 0.22, SR, 900.0, 3800.0, 2.0, 0.35, 1.0)
    return fade_edges(normalize(out, 0.6), SR)


def sfx_scoot(rng):
    """Arrastar alguns pixels: dois raspões curtos no pólen."""
    out = [0.0] * int(0.32 * SR)
    for k, at in enumerate((0.0, 0.14)):
        s = whoosh(rng, 0.1, SR, 2200.0 - k * 300, 1500.0, 1.5, 0.3, 1.0)
        mix_into(out, s, int(at * SR), 0.8)
    return fade_edges(normalize(out, 0.55), SR)


def sfx_tail(rng):
    """Cauda: chicote fino e agudo, uma volta no ar e um brilho de volta."""
    out = [0.0] * int(0.75 * SR)
    mix_into(out, whoosh(rng, 0.28, SR, 2500.0, 6500.0, 3.0, 0.5), 0, 0.7)
    mix_into(out, whoosh(rng, 0.2, SR, 6000.0, 2000.0, 3.0, 0.3), int(0.42 * SR), 0.6)
    mix_into(out, chime(SR, 2637.0, 0.3, 0.18, 0.12), int(0.2 * SR))
    return fade_edges(normalize(out, 0.55), SR)


def sfx_turn(rng):
    """Giro do corpo: farfalhar curto e macio."""
    out = whoosh(rng, 0.2, SR, 700.0, 1600.0, 1.0, 0.45)
    return fade_edges(normalize(out, 0.45), SR)


def sfx_hop(rng):
    """Saltinho: mola curta que sobe."""
    out = tone(0.16, SR, lambda t: 320.0 + 900.0 * (t / 0.16) ** 0.7, lambda t: env_ad(t, 0.004, 0.06), (1.0, 0.3, 0.12))
    mix_into(out, whoosh(rng, 0.14, SR, 1200.0, 3000.0, 1.5, 0.3), 0, 0.25)
    return fade_edges(normalize(out, 0.5), SR)


def sfx_land(rng):
    """Pouso no pólen: baque macio + 'pff' de poeira."""
    out = [0.0] * int(0.4 * SR)
    mix_into(out, tone(0.12, SR, lambda t: 140.0 * (1.0 - t * 3.0), lambda t: env_ad(t, 0.002, 0.03)), 0, 0.9)
    mix_into(out, noise_burst(rng, 0.35, SR, 3000.0, 300.0, 0.01, 0.09), 0, 0.55)
    return fade_edges(normalize(out, 0.7), SR)


def sfx_rise_leaves(rng):
    """Folhas subindo: farfalhar que cresce e fica no ar."""
    dur = 1.6
    n = int(dur * SR)
    out = [0.0] * n
    bp = Biquad('bp', 2500.0, 0.7, SR)
    for i in range(n):
        u = i / n
        if i % 64 == 0:
            bp.set(1800.0 + 2600.0 * u)
        e = min(1.0, u * 2.5) * (1.0 - max(0.0, u - 0.75) / 0.25)
        out[i] = bp.run(rng.uniform(-1, 1)) * e * 0.5
    for _ in range(260):
        t0 = rng.uniform(0, dur - 0.05) ** 1.0
        g = noise_burst(rng, 0.025, SR, 9000.0, 2200.0, 0.0005, 0.006)
        mix_into(out, g, int(t0 * SR), 0.4 * min(1.0, t0 / dur * 2.0))
    return fade_edges(normalize(out, 0.6), SR, 0.01, 0.2)


def sfx_rise_pebbles(rng):
    """Seixos subindo: muitos estalinhos de pedra que se soltam do chão."""
    dur = 1.5
    out = [0.0] * int(dur * SR)
    for k in range(120):
        u = (k / 120.0) ** 0.8
        t0 = u * 0.9 + rng.uniform(0, 0.06)
        f = rng.uniform(1800, 4200)
        click = tone(0.035, SR, lambda t, f=f: f, lambda t: env_ad(t, 0.0005, 0.006), (1.0, 0.0, 0.3))
        mix_into(out, click, int(t0 * SR), rng.uniform(0.15, 0.45))
        mix_into(out, noise_burst(rng, 0.02, SR, 7000.0, 1500.0, 0.0005, 0.004), int(t0 * SR), 0.25)
    return fade_edges(normalize(out, 0.55), SR, 0.002, 0.3)


def sfx_rise_blocks(rng):
    """Blocos enormes saindo do chão: ronco grave, raspar de pedra, terra caindo."""
    dur = 2.4
    n = int(dur * SR)
    out = [0.0] * n
    lo = OnePole(90.0, SR)
    lo2 = OnePole(220.0, SR)
    grind = Biquad('bp', 380.0, 2.0, SR)
    ph = 0.0
    for i in range(n):
        t = i / SR
        u = t / dur
        e = min(1.0, t / 0.35) * (1.0 - max(0.0, u - 0.7) / 0.3)
        rumble = lo.lp(rng.uniform(-1, 1)) * 9.0
        ph += TAU * (38.0 + 6.0 * math.sin(TAU * 0.7 * t)) / SR
        sub = math.sin(ph) * 0.6
        g = grind.run(rng.uniform(-1, 1)) * (0.5 + 0.5 * math.sin(TAU * 7.3 * t) ** 2)
        out[i] = (rumble + sub + lo2.lp(g) * 3.0 + g * 0.25) * e
    for _ in range(90):
        t0 = rng.uniform(0.2, dur - 0.1)
        mix_into(out, noise_burst(rng, 0.05, SR, 3500.0, 400.0, 0.001, 0.012), int(t0 * SR), rng.uniform(0.05, 0.2))
    out = [soft(s * 1.4) for s in out]
    return fade_edges(normalize(out, 0.85), SR, 0.02, 0.3)


def voice(rng, dur, pitch_of, f2_of, amp_of, f1=420.0, breath=0.04):
    """Voz fofa por formantes: pulso glotal (soma de harmônicos) passando por dois passa-faixas."""
    n = int(dur * SR)
    b1 = Biquad('bp', f1, 5.0, SR)
    b2 = Biquad('bp', 2000.0, 7.0, SR)
    b3 = Biquad('bp', 3300.0, 8.0, SR)
    ph = 0.0
    out = []
    for i in range(n):
        t = i / SR
        f0 = pitch_of(t)
        ph += TAU * f0 / SR
        src = 0.0
        for k in range(1, 9):
            if f0 * k > SR * 0.45:
                break
            src += math.sin(ph * k) / k
        src += rng.uniform(-1, 1) * breath
        if i % 32 == 0:
            b2.set(f2_of(t))
        y = b1.run(src) * 1.0 + b2.run(src) * 0.9 + b3.run(src) * 0.25
        out.append(y * amp_of(t))
    return out


def sfx_mew_call(rng):
    """O primeiro "Mew": 'mm' nasal que abre num 'iu' subindo e descendo."""
    dur = 0.62

    def pitch(t):
        u = t / dur
        base = 980.0 + 520.0 * math.sin(math.pi * min(1.0, u * 1.25)) - 260.0 * max(0.0, u - 0.6)
        return base * (1.0 + 0.012 * math.sin(TAU * 6.5 * t))

    def f2(t):
        u = t / dur
        return 2600.0 - 1300.0 * max(0.0, (u - 0.25) / 0.75)

    def amp(t):
        u = t / dur
        a = min(1.0, t / 0.05)
        nasal = 0.45 + 0.55 * min(1.0, max(0.0, (u - 0.1) / 0.12))
        return a * nasal * (1.0 - max(0.0, u - 0.7) / 0.3) ** 1.5

    out = voice(rng, dur, pitch, f2, amp, f1=520.0)
    out = reverb(out + [0.0] * int(0.6 * SR), SR, 1.1, 0.4, 0.22)
    return fade_edges(normalize(out, 0.75), SR)


def sfx_trill(rng):
    """Trinado curto: 'mew-ew-ew' com o tom saltando rápido."""
    dur = 0.55

    def pitch(t):
        return (1250.0 + 240.0 * (1.0 if math.sin(TAU * 13.0 * t) > 0 else -0.2)) * (1.0 + 0.1 * t)

    def f2(t):
        return 2300.0 + 400.0 * math.sin(TAU * 13.0 * t)

    def amp(t):
        u = t / dur
        return min(1.0, t / 0.03) * (0.6 + 0.4 * abs(math.sin(TAU * 6.5 * t))) * (1.0 - u) ** 1.2

    out = voice(rng, dur, pitch, f2, amp, f1=560.0)
    out = reverb(out + [0.0] * int(0.4 * SR), SR, 0.9, 0.4, 0.2)
    return fade_edges(normalize(out, 0.7), SR)


def sfx_somersault(rng):
    """Cambalhota: duas voltas de ar (whoosh que gira)."""
    out = [0.0] * int(0.9 * SR)
    mix_into(out, whoosh(rng, 0.45, SR, 500.0, 2400.0, 1.4, 0.55), 0, 0.8)
    mix_into(out, whoosh(rng, 0.4, SR, 2400.0, 900.0, 1.4, 0.4), int(0.42 * SR), 0.6)
    return fade_edges(normalize(out, 0.55), SR)


def sfx_reveal(rng):
    """Revelação: cascata de sinos em tons inteiros, subindo, com cauda mágica."""
    dur = 2.0
    out = [0.0] * int(dur * SR)
    notes = [1174.66, 1318.51, 1479.98, 1661.22, 1864.66, 2093.0, 2349.3]
    for k, f in enumerate(notes):
        mix_into(out, chime(SR, f, 1.2, 0.35, 0.5 - k * 0.03), int(k * 0.045 * SR))
    # brilho de ar
    mix_into(out, whoosh(rng, 0.9, SR, 3000.0, 9000.0, 1.5, 0.2), 0, 0.12)
    out = reverb(out, SR, 1.3, 0.3, 0.35)
    return fade_edges(normalize(out, 0.6), SR)


def sfx_bubble(rng):
    """Bolha se formando: 'blup' que sobe, com bolhinhas."""
    out = [0.0] * int(0.7 * SR)
    mix_into(out, tone(0.35, SR, lambda t: 300.0 + 1400.0 * (t / 0.35) ** 1.5, lambda t: env_ad(t, 0.02, 0.12), (1.0, 0.0, 0.08)), 0, 0.6)
    for k in range(7):
        f = rng.uniform(700, 1600)
        at = rng.uniform(0.05, 0.45)
        mix_into(out, tone(0.06, SR, lambda t, f=f: f * (1.0 + t * 8.0), lambda t: env_ad(t, 0.002, 0.015)), int(at * SR), 0.25)
    out = reverb(out, SR, 0.8, 0.3, 0.2)
    return fade_edges(normalize(out, 0.5), SR)


def sfx_bounce(rng):
    """A bolha afunda e lança: mola elástica (boing) e um estalinho quando solta."""
    out = [0.0] * int(0.8 * SR)
    mix_into(out, tone(0.5, SR, lambda t: 170.0 + 60.0 * math.sin(TAU * 11.0 * t) * math.exp(-t * 5) + 260.0 * t,
                       lambda t: env_ad(t, 0.01, 0.22), (1.0, 0.25, 0.1)), 0, 0.7)
    mix_into(out, whoosh(rng, 0.35, SR, 600.0, 2600.0, 1.3, 0.6), int(0.18 * SR), 0.5)
    mix_into(out, tone(0.05, SR, lambda t: 2400.0, lambda t: env_ad(t, 0.001, 0.01)), int(0.3 * SR), 0.2)
    return fade_edges(normalize(out, 0.55), SR)


def sfx_crystal_land(rng):
    """Pouso na ponta do cristal: 'tink' de vidro com ressonância rosa."""
    out = [0.0] * int(1.4 * SR)
    mix_into(out, chime(SR, 1567.98, 1.3, 0.6, 0.55, 1.2), 0)
    mix_into(out, chime(SR, 2349.32, 1.0, 0.25, 0.4), int(0.01 * SR))
    out = reverb(out, SR, 1.2, 0.3, 0.3)
    return fade_edges(normalize(out, 0.55), SR)


def sfx_blocks_land(rng):
    """Um único som grave: todos os blocos encaixam ao mesmo tempo."""
    dur = 2.2
    n = int(dur * SR)
    out = [0.0] * n
    ph = 0.0
    lo = OnePole(160.0, SR)
    for i in range(n):
        t = i / SR
        f = 34.0 + 50.0 * math.exp(-t * 14.0)
        ph += TAU * f / SR
        body = math.sin(ph) * env_ad(t, 0.003, 0.55)
        hit = lo.lp(rng.uniform(-1, 1)) * env_ad(t, 0.001, 0.08) * 5.0
        out[i] = body + hit
    mix_into(out, noise_burst(rng, 0.9, SR, 1200.0, 60.0, 0.002, 0.22), 0, 0.35)
    out = reverb(out, SR, 1.4, 0.5, 0.25)
    out = [soft(s * 1.6) for s in out]
    return fade_edges(normalize(out, 0.92), SR, 0.001, 0.3)


def sfx_fall(rng):
    """Queda de costas: ar que desce e uma volta da cauda."""
    out = [0.0] * int(1.0 * SR)
    mix_into(out, whoosh(rng, 0.8, SR, 3200.0, 600.0, 1.3, 0.3), 0, 0.8)
    mix_into(out, whoosh(rng, 0.25, SR, 2000.0, 5000.0, 2.5, 0.5), int(0.25 * SR), 0.35)
    return fade_edges(normalize(out, 0.5), SR)


# ------------------------------------------------------------------ música

class Table:
    """Tabela de um ciclo para osciladores baratos."""

    def __init__(self, harm, size=2048):
        self.size = size
        self.t = [0.0] * size
        for i in range(size):
            p = TAU * i / size
            self.t[i] = sum(h * math.sin(p * (k + 1)) for k, h in enumerate(harm) if h)
        m = max(abs(v) for v in self.t)
        self.t = [v / m for v in self.t]


SAW = Table([1.0 / k for k in range(1, 17)])
SOFT_SAW = Table([1.0 / k ** 1.4 for k in range(1, 12)])
SQUARE = Table([1.0 / k if k % 2 else 0.0 for k in range(1, 14)])
TRI = Table([(1.0 / k ** 2) * (1 if (k // 2) % 2 == 0 else -1) if k % 2 else 0.0 for k in range(1, 12)])
SINE = Table([1.0])

NOTE = {'C': 0, 'C#': 1, 'Db': 1, 'D': 2, 'D#': 3, 'Eb': 3, 'E': 4, 'F': 5, 'F#': 6, 'Gb': 6, 'G': 7,
        'G#': 8, 'Ab': 8, 'A': 9, 'A#': 10, 'Bb': 10, 'B': 11}


def hz(name):
    """'A4' -> 440."""
    pitch = name[:-1]
    octave = int(name[-1])
    midi = 12 * (octave + 1) + NOTE[pitch]
    return 440.0 * 2.0 ** ((midi - 69) / 12.0)


def osc(table, f, n, rate, ph=0.0, vib=0.0, vib_f=5.5):
    out = [0.0] * n
    size = table.size
    tt = table.t
    inc = f * size / rate
    p = ph * size
    for i in range(n):
        if vib:
            p += inc * (1.0 + vib * math.sin(TAU * vib_f * i / rate))
        else:
            p += inc
        out[i] = tt[int(p) % size]
    return out


def inst_box(f, dur, rng):
    """Caixinha de música / celesta."""
    n = int((dur + 1.4) * MSR)
    out = [0.0] * n
    for ratio, g, d in ((1.0, 1.0, 0.9), (2.0, 0.25, 0.4), (4.07, 0.12, 0.18), (6.1, 0.05, 0.1)):
        w = TAU * f * ratio / MSR
        if f * ratio > MSR * 0.45:
            continue
        for i in range(n):
            t = i / MSR
            out[i] += math.sin(w * i) * g * env_ad(t, 0.002, d)
    return out


def inst_pluck(f, dur, rng):
    """Pizzicato do baixo: triângulo com ataque de dedo e queda rápida."""
    n = int((dur + 0.3) * MSR)
    o = osc(TRI, f, n, MSR, rng.random())
    lp = OnePole(f * 6.0, MSR)
    return [lp.lp(o[i]) * env_ad(i / MSR, 0.004, 0.22 + 0.15 * min(1.0, dur)) for i in range(n)]


def inst_pad(f, dur, rng):
    """Pad de cordas suave: duas serras desafinadas, passa-baixa e ataque lento."""
    n = int((dur + 0.9) * MSR)
    a = osc(SOFT_SAW, f * 1.003, n, MSR, rng.random())
    b = osc(SOFT_SAW, f * 0.997, n, MSR, rng.random())
    lp = OnePole(1500.0, MSR)
    out = [0.0] * n
    for i in range(n):
        t = i / MSR
        e = min(1.0, t / 0.45) if t < dur else math.exp(-(t - dur) / 0.35)
        out[i] = lp.lp((a[i] + b[i]) * 0.5) * e
    return out


def inst_stacc(f, dur, rng):
    """Cordas em staccato (a batalha cresce)."""
    n = int((dur + 0.25) * MSR)
    a = osc(SAW, f, n, MSR, rng.random())
    lp = OnePole(2600.0, MSR)
    return [lp.lp(a[i]) * env_ad(i / MSR, 0.006, 0.09) for i in range(n)]


def inst_lead(f, dur, rng):
    """Flauta mágica: quadrada suave + seno, vibrato que entra devagar."""
    n = int((dur + 0.35) * MSR)
    a = osc(SQUARE, f, n, MSR, 0.0, 0.006, 5.2)
    s = osc(SINE, f * 2.0, n, MSR, 0.0, 0.006, 5.2)
    lp = OnePole(3200.0, MSR)
    out = [0.0] * n
    for i in range(n):
        t = i / MSR
        e = min(1.0, t / 0.03) if t < dur else math.exp(-(t - dur) / 0.08)
        out[i] = lp.lp(a[i] * 0.55 + s[i] * 0.2) * e
    return out


def drum_kick(rng):
    n = int(0.35 * MSR)
    out = []
    ph = 0.0
    for i in range(n):
        t = i / MSR
        ph += TAU * (45.0 + 90.0 * math.exp(-t * 30.0)) / MSR
        out.append(math.sin(ph) * env_ad(t, 0.001, 0.12))
    return out


def drum_snare(rng):
    n = int(0.25 * MSR)
    bp = Biquad('bp', 2200.0, 0.7, MSR)
    out = []
    for i in range(n):
        t = i / MSR
        out.append(bp.run(rng.uniform(-1, 1)) * env_ad(t, 0.001, 0.07) * 1.6 + math.sin(TAU * 190.0 * t) * env_ad(t, 0.001, 0.04) * 0.5)
    return out


def drum_shaker(rng):
    n = int(0.08 * MSR)
    hp = OnePole(5000.0, MSR)
    return [hp.hp(rng.uniform(-1, 1)) * env_ad(i / MSR, 0.008, 0.02) for i in range(n)]


def drum_tom(rng, f=110.0):
    n = int(0.4 * MSR)
    out = []
    ph = 0.0
    for i in range(n):
        t = i / MSR
        ph += TAU * f * (1.0 + 0.6 * math.exp(-t * 25.0)) / MSR
        out.append(math.sin(ph) * env_ad(t, 0.001, 0.16))
    return out


def drum_snap(rng):
    n = int(0.06 * MSR)
    bp = Biquad('bp', 1800.0, 2.5, MSR)
    return [bp.run(rng.uniform(-1, 1)) * env_ad(i / MSR, 0.0005, 0.012) * 2.0 for i in range(n)]


BPM = 126.0
BEAT = 60.0 / BPM
BAR = BEAT * 4

# Acordes do loop (16 compassos): A (1-8) misterioso e lúdico, B (9-16) cresce para a luta.
CHORDS = [
    ['D3', 'A3', 'E4', 'F4'], ['Bb2', 'F3', 'A3', 'E4'], ['G2', 'D3', 'A3', 'Bb3'], ['A2', 'E3', 'G3', 'D4'],
    ['D3', 'A3', 'E4', 'F4'], ['Bb2', 'F3', 'A3', 'E4'], ['C3', 'G3', 'E4', 'G4'], ['A2', 'E3', 'G3', 'C#4'],
    ['Bb2', 'F3', 'D4', 'E4'], ['C3', 'G3', 'E4', 'G4'], ['D3', 'A3', 'F4', 'A4'], ['C3', 'G3', 'E4', 'A4'],
    ['Bb2', 'F3', 'D4', 'A4'], ['G2', 'D3', 'Bb3', 'F4'], ['A2', 'E3', 'G3', 'D4'], ['A2', 'E3', 'G3', 'C#4'],
]

# Melodia original (nota, início em tempos, duração em tempos), por compasso.
MELODY = [
    [('A4', 0, 0.5), ('D5', 0.5, 0.5), ('E5', 1, 0.5), ('F5', 1.5, 1.0), ('E5', 2.5, 0.5), ('A5', 3, 1.0)],
    [('G5', 0, 0.75), ('F5', 0.75, 0.25), ('E5', 1, 1.0), ('D5', 2, 0.5), ('E5', 2.5, 1.5)],
    [('D5', 0, 0.5), ('F5', 0.5, 0.5), ('A5', 1, 0.5), ('G5', 1.5, 0.5), ('F5', 2, 0.5), ('D5', 2.5, 0.5), ('Bb4', 3, 1.0)],
    [('C#5', 0, 1.5), ('D5', 1.5, 0.5), ('E5', 2, 2.0)],
    [('A4', 0, 0.5), ('D5', 0.5, 0.5), ('E5', 1, 0.5), ('F5', 1.5, 1.0), ('E5', 2.5, 0.5), ('A5', 3, 1.0)],
    [('B5', 0, 0.5), ('A5', 0.5, 0.5), ('G5', 1, 0.5), ('E5', 1.5, 0.5), ('F5', 2, 1.0), ('E5', 3, 1.0)],
    [('G5', 0, 0.5), ('E5', 0.5, 0.5), ('C5', 1, 0.5), ('E5', 1.5, 0.5), ('G5', 2, 1.0), ('C6', 3, 1.0)],
    [('Bb5', 0, 1.0), ('A5', 1, 1.0), ('G5', 2, 0.5), ('E5', 2.5, 0.5), ('C#5', 3, 1.0)],
    [('D5', 0, 0.5), ('F5', 0.5, 0.5), ('Bb5', 1, 1.0), ('A5', 2, 0.5), ('F5', 2.5, 0.5), ('D5', 3, 1.0)],
    [('E5', 0, 0.5), ('G5', 0.5, 0.5), ('C6', 1, 1.0), ('B5', 2, 0.5), ('G5', 2.5, 0.5), ('E5', 3, 1.0)],
    [('F5', 0, 0.5), ('A5', 0.5, 0.5), ('D6', 1, 1.5), ('C6', 2.5, 0.5), ('A5', 3, 1.0)],
    [('G5', 0, 0.5), ('E5', 0.5, 0.5), ('C6', 1, 0.5), ('B5', 1.5, 0.5), ('A5', 2, 2.0)],
    [('Bb5', 0, 0.5), ('A5', 0.5, 0.5), ('F5', 1, 0.5), ('D5', 1.5, 0.5), ('A5', 2, 1.0), ('Bb5', 3, 1.0)],
    [('A5', 0, 0.5), ('G5', 0.5, 0.5), ('D5', 1, 0.5), ('Bb4', 1.5, 0.5), ('F5', 2, 1.0), ('G5', 3, 1.0)],
    [('E5', 0, 1.0), ('A5', 1, 0.5), ('G5', 1.5, 0.5), ('E5', 2, 1.0), ('D5', 3, 1.0)],
    [('C#5', 0, 0.5), ('E5', 0.5, 0.5), ('G5', 1, 0.5), ('A5', 1.5, 0.5), ('C#6', 2, 1.0), ('E6', 3, 1.0)],
]

# Introdução (2 compassos): caixinha sozinha num arpejo em tons inteiros que pergunta, e uma subida.
INTRO_BOX = [('D6', 0, 0.5), ('E6', 0.5, 0.5), ('F#6', 1, 0.5), ('G#6', 1.5, 0.5), ('A#6', 2, 1.0), ('G#6', 3, 0.5),
             ('E6', 3.5, 0.5), ('D6', 4, 0.5), ('F#6', 4.5, 0.5), ('A#6', 5, 0.5), ('C7', 5.5, 0.5), ('D7', 6, 1.0)]


class Track:
    def __init__(self, n):
        self.l = [0.0] * n
        self.r = [0.0] * n

    def put(self, sig, t, gain, pan=0.0):
        at = int(t * MSR)
        gl = gain * math.cos((pan + 1.0) * math.pi / 4.0) * 1.414
        gr = gain * math.sin((pan + 1.0) * math.pi / 4.0) * 1.414
        L, R = self.l, self.r
        n = len(L)
        for i, s in enumerate(sig):
            j = at + i
            if j >= n:
                break
            if j >= 0:
                L[j] += s * gl
                R[j] += s * gr


def render_loop(rng, track, t0, bars_from=0):
    """Toca os 16 compassos a partir de t0 (s). Cada volta usa a mesma sequência aleatória (fases,
    ruído da percussão): as duas voltas são idênticas e a cauda de uma casa com o começo da outra."""
    rng = random.Random(SEED + 7)
    kick = drum_kick(rng)
    snare = drum_snare(rng)
    snap = drum_snap(rng)
    toms = [drum_tom(rng, f) for f in (98.0, 130.0, 165.0)]
    for b in range(16):
        bt = t0 + b * BAR
        chord = CHORDS[b]
        part_b = b >= 8
        # pad (sempre), mais cheio na parte B
        for k, nm in enumerate(chord[1:]):
            track.put(inst_pad(hz(nm), BAR * 0.98, rng), bt, 0.07 if not part_b else 0.09, -0.4 + 0.4 * k)
        # baixo em pizzicato: fundamental em colcheias pontuadas, lúdico
        root = hz(chord[0])
        for (beat, oct_up, dur) in ((0, 0, 0.75), (1.5, 1, 0.5), (2, 0, 0.75), (3.5, 1, 0.5)):
            track.put(inst_pluck(root * (2.0 if oct_up else 1.0), dur * BEAT, rng), bt + beat * BEAT, 0.32, 0.0)
        # arpejo de celesta em semicolcheias (nas duas partes; na B sobe uma oitava)
        arp = [hz(n) * (2.0 if part_b else 1.0) for n in chord[1:]]
        seq = [0, 1, 2, 1, 0, 2, 1, 2]
        for s in range(8):
            f = arp[seq[s]] * 2.0
            track.put(inst_box(f, 0.2, rng), bt + s * BEAT * 0.5, 0.06 if not part_b else 0.05, 0.55 if s % 2 else -0.55)
        # melodia: caixinha na A; flauta + caixinha na B
        for (nm, beat, dur) in MELODY[b]:
            f = hz(nm)
            if part_b:
                track.put(inst_lead(f, dur * BEAT * 0.92, rng), bt + beat * BEAT, 0.16, 0.1)
                track.put(inst_box(f * 2.0, dur * BEAT, rng), bt + beat * BEAT, 0.07, -0.2)
            else:
                track.put(inst_box(f, dur * BEAT, rng), bt + beat * BEAT, 0.17, 0.05)
        # percussão: estalos de dedo e chocalho na A; bumbo, caixa, tambores e cordas na B
        for s in range(8):
            track.put(drum_shaker(rng), bt + s * BEAT * 0.5, 0.05 if s % 2 else 0.035, 0.6)
        if not part_b:
            track.put(snap, bt + 1 * BEAT, 0.12, -0.3)
            track.put(snap, bt + 3 * BEAT, 0.12, -0.3)
            if b % 2 == 1:
                track.put(kick, bt, 0.3)
        else:
            for beat in (0, 1.5, 2, 3.5 if b % 2 else 3):
                track.put(kick, bt + beat * BEAT, 0.42)
            track.put(snare, bt + 1 * BEAT, 0.2, 0.1)
            track.put(snare, bt + 3 * BEAT, 0.2, 0.1)
            if b in (11, 15):
                for k, tm in enumerate(toms[::-1] + toms[::-1]):
                    track.put(tm, bt + (2 + k * 0.25) * BEAT, 0.3, -0.5 + 0.2 * k)
            for s in range(8):
                f = hz(chord[1]) * (2.0 if s % 4 == 3 else 1.0)
                track.put(inst_stacc(f, BEAT * 0.3, rng), bt + s * BEAT * 0.5, 0.06, -0.15)


def music(rng):
    intro_bars = 2
    intro_len = intro_bars * BAR
    loop_len = 16 * BAR
    tail = 3.0
    n = int((intro_len + 2 * loop_len + tail) * MSR)
    tr = Track(n)
    # introdução: caixinha sozinha, um pad que abre e uma subida de ar
    for (nm, beat, dur) in INTRO_BOX:
        tr.put(inst_box(hz(nm), dur * BEAT, rng), beat * BEAT, 0.16, 0.25 if beat % 1 else -0.25)
    tr.put(inst_pad(hz('D3'), intro_len * 0.95, rng), 0.0, 0.05, -0.3)
    tr.put(inst_pad(hz('G#3'), intro_len * 0.95, rng), 0.0, 0.05, 0.3)
    swell = whoosh(rng, intro_len, MSR, 400.0, 6000.0, 0.9, 0.92)
    tr.put(swell, 0.0, 0.08)
    # duas voltas do loop; a segunda é a que fica (steady state)
    render_loop(rng, tr, intro_len)
    render_loop(rng, tr, intro_len + loop_len)
    L = reverb(tr.l, MSR, 1.25, 0.4, 0.22)
    R = reverb(tr.r, MSR, 1.31, 0.4, 0.22)
    a = 0
    ai = int(intro_len * MSR)
    b0 = int((intro_len + loop_len) * MSR)
    b1 = int((intro_len + 2 * loop_len) * MSR)
    loop_frames = b1 - b0
    # arquivo = introdução + segunda volta
    outl = L[a:ai] + L[b0:b1]
    outr = R[a:ai] + R[b0:b1]
    peak = max(max(abs(v) for v in outl), max(abs(v) for v in outr))
    k = 0.88 / peak
    inter = []
    for i in range(len(outl)):
        inter.append(soft(outl[i] * k * 1.1) / soft(1.1) * 0.95)
        inter.append(soft(outr[i] * k * 1.1) / soft(1.1) * 0.95)
    # o fim da introdução não pode ter degrau: a ponte é a cauda da volta anterior (já no trecho)
    return inter, ai, ai + loop_frames


EFFECTS = {
    'wind_leaves': sfx_wind,
    'step_1': lambda r: sfx_step(r, 0),
    'step_2': lambda r: sfx_step(r, 1),
    'step_3': lambda r: sfx_step(r, 2),
    'peek': sfx_peek,
    'scoot': sfx_scoot,
    'tail': sfx_tail,
    'turn': sfx_turn,
    'hop': sfx_hop,
    'land': sfx_land,
    'rise_leaves': sfx_rise_leaves,
    'rise_pebbles': sfx_rise_pebbles,
    'rise_blocks': sfx_rise_blocks,
    'mew_call': sfx_mew_call,
    'somersault': sfx_somersault,
    'reveal': sfx_reveal,
    'bubble': sfx_bubble,
    'bounce': sfx_bounce,
    'crystal_land': sfx_crystal_land,
    'blocks_land': sfx_blocks_land,
    'trill': sfx_trill,
    'fall': sfx_fall,
}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--out', default=os.path.join(os.path.dirname(__file__), '..', 'assets', 'audio', 'mew'))
    ap.add_argument('--only', default='')
    args = ap.parse_args()
    os.makedirs(args.out, exist_ok=True)
    only = set(x for x in args.only.split(',') if x)
    for k, (name, fn) in enumerate(sorted(EFFECTS.items())):
        if only and name not in only:
            continue
        rng = random.Random(SEED * 1000 + k)
        buf = fn(rng)
        write_wav(os.path.join(args.out, name + '.wav'), buf, SR)
        print('%-14s %.2f s' % (name, len(buf) / SR))
        sys.stdout.flush()
    if not only or 'mew_theme' in only:
        rng = random.Random(SEED)
        inter, begin, end = music(rng)
        write_wav(os.path.join(args.out, 'mew_theme.wav'), inter, MSR, 2)
        meta = {
            '_fonte': 'tools/gen_mew_audio.py (síntese própria, seed %d)' % SEED,
            'rate': MSR, 'bpm': BPM, 'loop_begin': begin, 'loop_end': end,
            'intro_s': round(begin / MSR, 4), 'loop_s': round((end - begin) / MSR, 4),
        }
        with open(os.path.join(args.out, 'mew_theme.json'), 'w', encoding='utf-8') as f:
            json.dump(meta, f, ensure_ascii=False, indent=1)
        print('mew_theme      %.2f s (loop %d..%d)' % (len(inter) / 2 / MSR, begin, end))


if __name__ == '__main__':
    main()
