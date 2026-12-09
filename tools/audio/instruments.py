"""Instrumentos sintetizados (aditivo + ruído filtrado). Cada função devolve uma nota mono em float.

Parâmetros fáceis de ajustar ficam nos argumentos com padrão (brilho, decaimento, vibrato).
"""

import numpy as np

from synth import TAU, spec, _gain_bp, _gain_hp, _gain_lp, env_ar


def _phase(f_inst, sr):
    return np.cumsum(f_inst) * (TAU / sr)


def _vibrato(n, sr, f0, rate=5.2, depth=0.004, delay=0.25, rng=None):
    t = np.arange(n) / sr
    onset = np.clip((t - delay) / 0.35, 0.0, 1.0)
    ph = 0.0 if rng is None else rng.uniform(0, TAU)
    return f0 * (1.0 + depth * onset * np.sin(TAU * rate * t + ph))


# ------------------------------------------------------------------ cordas dedilhadas


def pluck(f0, dur, sr, rng, bright=0.55, decay=1.6, pos=0.18, inharm=8e-5, kmax=40, body=True):
    """Corda dedilhada (violão, baixo): parciais com decaimento maior nos agudos e um estalo de unha."""
    n = int(dur * sr)
    t = np.arange(n) / sr
    out = np.zeros(n)
    k = 1
    while k <= kmax:
        fk = k * f0 * np.sqrt(1.0 + inharm * k * k)
        if fk > sr * 0.45:
            break
        amp = abs(np.sin(np.pi * k * pos)) / k ** (1.35 - 0.5 * bright)
        tau = decay / (1.0 + (k - 1) ** 1.25 * (0.55 - 0.35 * bright))
        out += amp * np.exp(-t / tau) * np.sin(TAU * fk * t + rng.uniform(0, TAU))
        k += 1
    att = min(n, int(0.003 * sr))
    out[:att] *= np.linspace(0.0, 1.0, att)
    # estalo de unha/palheta: ruído curtíssimo nos médio-agudos
    m = min(n, int(0.02 * sr))
    click = rng.standard_normal(m) * np.exp(-np.arange(m) / (0.003 * sr))
    click = spec(click, sr, lambda f: _gain_bp(f, 2500.0 + 2500.0 * bright, 0.8), circular=False)[:m]
    out[:m] += click * 0.25 * bright
    rel = min(n, int(0.04 * sr))
    out[n - rel:] *= np.linspace(1.0, 0.0, rel)
    return out


# ------------------------------------------------------------------ sopro e arco


def flute(f0, dur, sr, rng, breath=0.07, vib=0.0045):
    """Flauta: fundamental forte, harmônicos poucos, sopro filtrado e vibrato que entra depois do ataque."""
    n = int(dur * sr)
    f = _vibrato(n, sr, f0, 5.0, vib, 0.22, rng)
    ph = _phase(f, sr)
    t = np.arange(n) / sr
    amps = [1.0, 0.32, 0.12, 0.05, 0.025]
    out = sum(a * np.sin((i + 1) * ph + (0.3 * i)) for i, a in enumerate(amps) if (i + 1) * f0 < sr * 0.45)
    flutter = 1.0 + 0.03 * np.sin(TAU * 3.1 * t + rng.uniform(0, TAU))
    env = env_ar(n, sr, 0.07, 0.12) * flutter
    air = rng.standard_normal(n)
    air = spec(air, sr, lambda fr: _gain_bp(fr, f0 * 2.0, 1.2) + 0.4 * _gain_hp(fr, 3000.0) * _gain_lp(fr, 8000.0), circular=False)[:n]
    air /= np.std(air) + 1e-9
    chiff = np.exp(-t / 0.04)
    return env * (out + air * (breath + 0.12 * chiff))


def bowed(f0, dur, sr, rng, bright=0.6, vib=0.006, attack=0.14, voices=1, detune=0.003):
    """Arco (violino, cordas): dente de serra aditivo com vibrato e arcada suave. `voices` > 1 = naipe."""
    n = int(dur * sr)
    t = np.arange(n) / sr
    out = np.zeros(n)
    for v in range(voices):
        d = 1.0 + detune * (v - (voices - 1) / 2.0)
        f = _vibrato(n, sr, f0 * d, 5.4 + 0.3 * v, vib, 0.18, rng)
        ph = _phase(f, sr) + rng.uniform(0, TAU)
        k = 1
        while k * f0 < sr * 0.42 and k <= 28:
            out += np.sin(k * ph) / k ** (1.0 + 0.9 * (1.0 - bright))
            k += 1
    env = env_ar(n, sr, attack, 0.16)
    swell = 0.85 + 0.15 * np.clip(t / max(dur * 0.6, 0.01), 0, 1)
    bow = rng.standard_normal(n) * 0.015
    return env * swell * (out / voices + bow)


def brass(f0, dur, sr, rng, bright=0.8, voices=2, detune=0.0025, vib=0.004):
    """Metal (trompete/trompa): brilho que abre no ataque, leve escorregão de afinação e naipe desafinado."""
    n = int(dur * sr)
    t = np.arange(n) / sr
    b = np.clip(0.35 + 0.65 * (1.0 - np.exp(-t / 0.035)) - 0.25 * np.clip((t - 0.1) / 0.6, 0, 1), 0.2, 1.0) * bright
    out = np.zeros(n)
    for v in range(voices):
        d = 1.0 + detune * (v - (voices - 1) / 2.0)
        scoop = 1.0 - 0.018 * np.exp(-t / 0.03)
        f = _vibrato(n, sr, f0 * d, 5.6, vib, 0.3, rng) * scoop
        ph = _phase(f, sr) + rng.uniform(0, TAU)
        k = 1
        while k * f0 < sr * 0.42 and k <= 24:
            out += np.sin(k * ph) * np.exp(-(k - 1) * (1.15 - b) * 0.55) / k ** 0.75
            k += 1
    env = env_ar(n, sr, 0.018, 0.06)
    return env * out / voices


def square_lead(f0, dur, sr, rng, duty_soft=0.6, vib=0.005):
    """Contracanto 'retrô': ímpar-dominante (quadrada suave) com vibrato."""
    n = int(dur * sr)
    f = _vibrato(n, sr, f0, 5.8, vib, 0.2, rng)
    ph = _phase(f, sr)
    out = np.zeros(n)
    k = 1
    while k * f0 < sr * 0.4 and k <= 15:
        a = (1.0 / k) if k % 2 == 1 else duty_soft * 0.25 / k
        out += a * np.sin(k * ph)
        k += 1
    return env_ar(n, sr, 0.012, 0.05) * out


def bass_pluck(f0, dur, sr, rng, decay=0.9, drive=1.6):
    """Baixo elétrico: corda grave de poucos parciais e saturação leve."""
    s = pluck(f0, dur, sr, rng, bright=0.35, decay=decay, pos=0.12, inharm=2e-5, kmax=14)
    return np.tanh(s * drive) / np.tanh(drive)


def power_chord(freqs, dur, sr, rng, drive=4.0, mute=0.14):
    """Guitarra distorcida abafada (power chord): serras empilhadas, saturação e corte de agudos."""
    n = int(dur * sr)
    t = np.arange(n) / sr
    out = np.zeros(n)
    for f0 in freqs:
        for dv in (-0.004, 0.004):
            ph = TAU * f0 * (1 + dv) * t + rng.uniform(0, TAU)
            k = 1
            while k * f0 < sr * 0.35 and k <= 20:
                out += np.sin(k * ph) / k
                k += 1
    env = np.exp(-t / mute) * env_ar(n, sr, 0.003, 0.02)
    y = np.tanh(out * env * drive / len(freqs))
    return spec(y, sr, lambda f: _gain_lp(f, 3200.0, 2) * _gain_hp(f, 90.0, 2), circular=False)[:n]


def bell(f0, dur, sr, rng, partials=None, decay=3.5):
    """Sino: parciais inarmônicos com decaimentos próprios."""
    n = int(dur * sr)
    t = np.arange(n) / sr
    parts = partials or [(0.5, 0.6, 1.6), (1.0, 1.0, 1.0), (1.183, 0.5, 0.8), (1.506, 0.45, 0.6), (2.0, 0.35, 0.5), (2.514, 0.25, 0.35), (2.662, 0.2, 0.3), (3.011, 0.12, 0.22)]
    out = np.zeros(n)
    for r, a, dk in parts:
        fk = f0 * r
        if fk > sr * 0.45:
            continue
        beat = 1.0 + 0.002 * rng.uniform(-1, 1)
        out += a * np.exp(-t / (decay * dk)) * np.sin(TAU * fk * beat * t + rng.uniform(0, TAU))
    att = min(n, int(0.002 * sr))
    out[:att] *= np.linspace(0, 1, att)
    return out


def mallet(f0, dur, sr, rng, decay=0.5):
    """Celesta/glockenspiel suave para o arpejo."""
    n = int(dur * sr)
    t = np.arange(n) / sr
    out = np.sin(TAU * f0 * t) * np.exp(-t / decay) + 0.25 * np.sin(TAU * f0 * 4.0 * t) * np.exp(-t / (decay * 0.25)) + 0.1 * np.sin(TAU * f0 * 2.0 * t) * np.exp(-t / (decay * 0.6))
    att = min(n, int(0.002 * sr))
    out[:att] *= np.linspace(0, 1, att)
    return out


# ------------------------------------------------------------------ percussão


def kick(sr, rng, f_hi=140.0, f_lo=48.0, decay=0.32, click=0.3):
    n = int((decay * 2.2) * sr)
    t = np.arange(n) / sr
    f = f_lo + (f_hi - f_lo) * np.exp(-t / 0.035)
    out = np.sin(_phase(f, sr)) * np.exp(-t / decay)
    c = rng.standard_normal(n) * np.exp(-t / 0.004) * click
    return np.tanh((out + c) * 1.4) * np.clip(t / 0.001, 0, 1)


def snare(sr, rng, tone=190.0, decay=0.16, snappy=1.0, bright=1.0):
    n = int(decay * 3.0 * sr)
    t = np.arange(n) / sr
    body = (np.sin(TAU * tone * t) + 0.5 * np.sin(TAU * tone * 1.73 * t)) * np.exp(-t / (decay * 0.5))
    w = rng.standard_normal(n)
    w = spec(w, sr, lambda f: _gain_hp(f, 1200.0, 2) * _gain_lp(f, 7000.0 + 3000.0 * bright, 1), circular=False)[:n]
    w /= np.std(w) + 1e-9
    return (0.55 * body + snappy * 0.5 * w * np.exp(-t / decay)) * np.clip(t / 0.001, 0, 1)


def hat(sr, rng, decay=0.05, open_=False):
    n = int((0.35 if open_ else decay * 4) * sr)
    t = np.arange(n) / sr
    ratios = [1.0, 1.342, 1.2312, 1.6532, 1.9523, 2.1523]
    metal = sum(np.sign(np.sin(TAU * 330.0 * r * t + rng.uniform(0, TAU))) for r in ratios)
    w = rng.standard_normal(n) + 0.5 * metal
    w = spec(w, sr, lambda f: _gain_hp(f, 7000.0, 3), circular=False)[:n]
    w /= np.max(np.abs(w)) + 1e-9
    return w * np.exp(-t / (0.12 if open_ else decay))


def crash(sr, rng, decay=1.6):
    n = int(decay * 2.5 * sr)
    t = np.arange(n) / sr
    w = rng.standard_normal(n)
    w = spec(w, sr, lambda f: _gain_hp(f, 3500.0, 2) * (1.0 + 0.8 * _gain_bp(f, 5200.0, 2.0)), circular=False)[:n]
    w /= np.max(np.abs(w)) + 1e-9
    return w * np.exp(-t / decay) * np.clip(t / 0.003, 0, 1)


def tom(f0, sr, rng, decay=0.35):
    n = int(decay * 2.5 * sr)
    t = np.arange(n) / sr
    f = f0 * (1.0 + 0.35 * np.exp(-t / 0.04))
    out = np.sin(_phase(f, sr)) * np.exp(-t / decay)
    hit = rng.standard_normal(n) * np.exp(-t / 0.01) * 0.25
    return (out + spec(hit, sr, lambda fr: _gain_lp(fr, 2500.0), circular=False)[:n]) * np.clip(t / 0.0015, 0, 1)


def timpani(f0, sr, rng, decay=1.3):
    n = int(decay * 2.4 * sr)
    t = np.arange(n) / sr
    out = np.zeros(n)
    for r, a, dk in [(1.0, 1.0, 1.0), (1.5, 0.5, 0.7), (1.98, 0.3, 0.5), (2.44, 0.18, 0.35)]:
        out += a * np.sin(TAU * f0 * r * t + rng.uniform(0, TAU)) * np.exp(-t / (decay * dk))
    hit = rng.standard_normal(n) * np.exp(-t / 0.015)
    hit = spec(hit, sr, lambda fr: _gain_lp(fr, 900.0), circular=False)[:n]
    return (out + 0.6 * hit) * np.clip(t / 0.0015, 0, 1)


def frame_drum(sr, rng, f0=72.0, decay=0.38, slap=0.3):
    """Tambor de moldura (bodhrán) com mão: grave redondo e o toque da pele."""
    n = int(decay * 2.5 * sr)
    t = np.arange(n) / sr
    f = f0 * (1.0 + 0.25 * np.exp(-t / 0.03))
    out = np.sin(_phase(f, sr)) * np.exp(-t / decay)
    skin = rng.standard_normal(n) * np.exp(-t / 0.02)
    skin = spec(skin, sr, lambda fr: _gain_bp(fr, 700.0, 0.9), circular=False)[:n]
    return out + slap * skin / (np.max(np.abs(skin)) + 1e-9)


def shaker(sr, rng, decay=0.06, bright=1.0):
    n = int(decay * 3.5 * sr)
    t = np.arange(n) / sr
    w = rng.standard_normal(n)
    w = spec(w, sr, lambda f: _gain_bp(f, 6500.0 * bright, 1.3), circular=False)[:n]
    w /= np.max(np.abs(w)) + 1e-9
    env = np.clip(t / 0.012, 0, 1) * np.exp(-np.maximum(t - 0.012, 0) / decay)
    return w * env
