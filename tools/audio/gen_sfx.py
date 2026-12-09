"""Efeitos de combate e de jogo (plano docs/plans/2026-12-08-som.md, seção "sons de combate"). Síntese original.

Mesma lógica do web (js/core/audio.js, SFX): o golpe lançado soa por FORMA (kind reduzido a 7 formas de som pela tabela
SND do web + extensões do port) × TIPO (18), com o tom de cada tipo de SHOT_PITCH; os outros efeitos têm o mesmo papel
e a mesma "cara" dos do web (arpejos do nível, ding da moeda, glissando do xp), só que mais ricos: camadas de ruído
filtrado, transientes, parciais inarmônicos e cauda curta.

Arquivos: shot_<forma>_<tipo>_<v>.wav (3 variações, 24 kHz mono) e <efeito>[_<v>].wav (32 kHz mono).
Ajuste fácil: SHOT_PITCH, KIND_PEAK (nível de cada forma), TEX_MIX (quanto da textura do tipo entra), e cada efeito
em SFX_DEFS (função + variações + pico).
"""

import numpy as np

import synth as S

SR_SHOT = 24000
SR = 32000
TYPES = ["normal", "fire", "water", "grass", "electric", "ice", "fighting", "poison", "ground", "flying", "psychic",
         "bug", "rock", "ghost", "dragon", "dark", "steel", "fairy"]
KINDS = ["projectile", "melee", "beam", "nova", "aura", "buff", "orbit"]
# js/core/audio.js SHOT_PITCH (Hz)
SHOT_PITCH = {"fire": 520, "water": 700, "electric": 1100, "psychic": 800, "grass": 640, "ice": 900, "poison": 400,
              "ghost": 350, "dragon": 300, "fairy": 1200, "normal": 600, "fighting": 450, "rock": 260, "ground": 240,
              "steel": 750, "bug": 980, "dark": 330, "flying": 820}
KIND_PEAK = {"projectile": -10.0, "melee": -8.0, "beam": -9.0, "nova": -6.0, "aura": -12.0, "buff": -11.0, "orbit": -12.0}
KIND_DUR = {"projectile": 0.26, "melee": 0.24, "beam": 0.42, "nova": 0.45, "aura": 0.4, "buff": 0.42, "orbit": 0.3}
TEX_MIX = 0.85
TAU = S.TAU


def _t(dur, sr):
    return np.arange(int(dur * sr)) / sr


def _env(t, a, d):
    """Ataque linear em `a` s e queda exponencial com constante `d` s."""
    return np.clip(t / max(a, 1e-4), 0, 1) * np.exp(-np.maximum(t - a, 0) / d)


def _osc(kind, ph):
    if kind == "sine":
        return np.sin(ph)
    if kind == "tri":
        return 2.0 / np.pi * np.arcsin(np.sin(ph))
    if kind == "square":
        return np.tanh(np.sin(ph) * 6.0) # quadrada macia (sem serrilhado duro)
    if kind == "saw":
        return sum(np.sin(k * ph) / k for k in range(1, 12))
    raise ValueError(kind)


def tone(kind, f0, f1, dur, sr, a=0.004, d=None):
    t = _t(dur, sr)
    if t.shape[0] < 2:
        return np.zeros(1)
    k = np.clip(t / dur, 0, 1)
    f = f0 * (f1 / f0) ** k
    ph = np.cumsum(f) * TAU / sr
    return _osc(kind, ph) * _env(t, a, d or dur * 0.35)


def noise_band(rng, dur, sr, lo, hi, a=0.002, d=None, sweep=None):
    """Ruído em faixa; `sweep` = (lo1, hi1): a faixa desliza (mistura de duas faixas fixas)."""
    t = _t(dur, sr)
    n = t.shape[0]
    w = rng.standard_normal(n)
    x = S.bandpass(w, sr, lo, hi, 2, circular=False)[:n]
    if sweep:
        y = S.bandpass(w, sr, sweep[0], sweep[1], 2, circular=False)[:n]
        k = np.clip(t / dur, 0, 1)
        x = x * (1 - k) + y * k
    x /= np.std(x) + 1e-9
    return x * _env(t, a, d or dur * 0.3)


def clicks(rng, dur, sr, rate, lo, hi, decay=0.002):
    t = _t(dur, sr)
    out = np.zeros(t.shape[0])
    for _ in range(max(1, int(rate * dur))):
        m = int(0.01 * sr)
        g = rng.standard_normal(m) * np.exp(-np.arange(m) / (decay * sr))
        S.place(out, g, int(rng.uniform(0, dur) * sr), rng.uniform(0.3, 1.0) ** 2, circular=False)
    return S.bandpass(out, sr, lo, hi, 2, circular=False)[: t.shape[0]]


def bells(freqs, gap, dur, sr, rng, decay=0.25, ratio=(1.0, 2.76, 5.4)):
    n = int((gap * len(freqs) + dur) * sr)
    out = np.zeros(n)
    t = _t(dur, sr)
    for i, f in enumerate(freqs):
        b = sum(np.sin(TAU * f * r * t + rng.uniform(0, TAU)) * np.exp(-t / (decay / (1 + j * 0.8))) / (1 + j) for j, r in enumerate(ratio))
        b *= np.clip(t / 0.002, 0, 1)
        S.place(out, b, int(i * gap * sr), 1.0, circular=False)
    return out


def arp(kind, freqs, gap, dur, sr, d=None):
    n = int((gap * len(freqs) + dur) * sr)
    out = np.zeros(n)
    for i, f in enumerate(freqs):
        S.place(out, tone(kind, f, f, dur, sr, 0.004, d or dur * 0.4), int(i * gap * sr), 1.0, circular=False)
    return out


def clank(f, dur, sr, rng):
    t = _t(dur, sr)
    return sum(np.sin(TAU * f * r * t + rng.uniform(0, TAU)) * np.exp(-t / (dur / (1 + i * 0.55) * 0.3)) / (1 + i * 0.9)
               for i, r in enumerate((1.0, 2.76, 5.4, 8.93))) * np.clip(t / 0.001, 0, 1)


def thump(f0, f1, dur, sr, d=0.08):
    t = _t(dur, sr)
    f = f1 + (f0 - f1) * np.exp(-t / 0.03)
    return np.sin(np.cumsum(f) * TAU / sr) * _env(t, 0.001, d)


def fit(x, n):
    y = np.zeros(n)
    m = min(n, x.shape[0])
    y[:m] = x[:m]
    return y


def mix(n, *parts):
    out = np.zeros(n)
    for g, x in parts:
        out += g * fit(x, n)
    return out


# ================================================================== texturas por tipo


def texture(typ, kind, dur, sr, rng, f):
    """A cara do tipo: o que faz fogo soar fogo, água soar água… `kind` muda só a intensidade/duração."""
    n = int(dur * sr)
    t = _t(dur, sr)
    long_ = kind in ("beam", "aura", "orbit")
    d = dur * (0.6 if long_ else 0.35)
    if typ == "fire":
        roar = noise_band(rng, dur, sr, 250, 1800, 0.01, d, sweep=(500, 3500))
        crack = clicks(rng, dur, sr, 70, 1500, 7000, 0.0012) * _env(t, 0.001, d)
        return mix(n, (0.7, roar), (1.6, crack), (0.25, noise_band(rng, dur, sr, 3000, 9000, 0.005, d * 0.6)))
    if typ == "water":
        out = np.zeros(n)
        for _ in range(int(10 + 25 * dur)):
            m = int(rng.uniform(0.01, 0.04) * sr)
            tt = np.arange(m) / sr
            f0 = rng.uniform(400, 1600)
            b = np.sin(np.cumsum(f0 * (1 + 2.0 * tt / (m / sr))) * TAU / sr) * np.exp(-tt / (m / sr * 0.4))
            S.place(out, b, int(rng.uniform(0, dur * 0.7) * sr), rng.uniform(0.2, 0.8), circular=False)
        splash = noise_band(rng, dur, sr, 800, 5000, 0.003, d * 0.7, sweep=(400, 2500))
        return mix(n, (1.0, out), (0.55, splash))
    if typ == "electric":
        buzz_f = rng.uniform(70, 120)
        buzz = np.tanh(np.sin(TAU * buzz_f * t) * 8) * (0.5 + 0.5 * np.sign(np.sin(TAU * 13 * t + rng.uniform(0, 6))))
        buzz = S.bandpass(buzz, sr, 150, 4000, 2, circular=False)[:n]
        zap = clicks(rng, dur, sr, 160, 2500, 10000, 0.0008)
        arc = tone("square", f * 2, f * 0.7, dur, sr, 0.002, d * 0.5)
        return mix(n, (0.5, buzz * _env(t, 0.003, d)), (1.4, zap * _env(t, 0.001, d)), (0.35, arc))
    if typ == "grass":
        rustle = clicks(rng, dur, sr, 220, 2000, 7000, 0.003) * _env(t, 0.01, d)
        whip = tone("sine", 3000, 500, min(dur, 0.09), sr, 0.001, 0.03)
        return mix(n, (1.2, rustle), (0.6, whip), (0.3, noise_band(rng, dur, sr, 900, 3000, 0.01, d)))
    if typ == "ice":
        pings = bells(list(rng.uniform(2200, 5200, 4)), 0.03, dur, sr, rng, 0.12, (1.0, 2.41, 3.9))
        glass = noise_band(rng, dur, sr, 5000, 10000 if sr > 22000 else 11000, 0.002, d * 0.5)
        return mix(n, (0.9, pings), (0.25, glass), (0.4, tone("tri", f * 1.2, f * 1.8, dur, sr, 0.005, d)))
    if typ == "psychic":
        lfo = 1 + 0.08 * np.sin(TAU * rng.uniform(6, 11) * t)
        ph = np.cumsum(f * lfo * np.exp(np.log(1.4) * t / dur)) * TAU / sr
        wav = np.sin(ph + 1.5 * np.sin(ph * 2.01)) * _env(t, 0.02, d)
        return mix(n, (0.8, wav), (0.3, np.sin(ph * 1.5) * _env(t, 0.04, d)))
    if typ == "ghost":
        ph = np.cumsum(f * (1 + 0.12 * np.sin(TAU * 4.5 * t)) * np.exp(np.log(0.6) * t / dur)) * TAU / sr
        wail = np.sin(ph) * _env(t, 0.05, d * 1.3)
        breath = noise_band(rng, dur, sr, 400, 1500, 0.06, d * 1.2)
        return mix(n, (0.7, wail), (0.5, breath), (0.25, np.sin(ph * 1.5) * _env(t, 0.08, d)))
    if typ == "dragon":
        ph = np.cumsum(f * 0.5 * (1 + 0.04 * np.sin(TAU * 32 * t)) * np.exp(np.log(0.7) * t / dur)) * TAU / sr
        growl = np.tanh(_osc("saw", ph) * 1.5) * _env(t, 0.008, d)
        growl = S.lowpass(growl, sr, 1800, 2, circular=False)[:n]
        return mix(n, (0.8, growl), (0.5, noise_band(rng, dur, sr, 80, 500, 0.01, d)))
    if typ == "fighting":
        punch = thump(180, 70, dur, sr, 0.05)
        slap = noise_band(rng, dur, sr, 1200, 5000, 0.0005, 0.012)
        cloth = noise_band(rng, dur, sr, 500, 2500, 0.02, 0.05, sweep=(1000, 4000))
        return mix(n, (1.0, punch), (0.9, slap), (0.4, cloth))
    if typ in ("rock", "ground"):
        lo_ = 90 if typ == "rock" else 70
        th = thump(lo_ * 1.8, lo_, dur, sr, 0.1)
        grit = clicks(rng, dur, sr, 120 if typ == "rock" else 60, 300, 2500 if typ == "rock" else 1200, 0.004) * _env(t, 0.002, d)
        dirt = noise_band(rng, dur, sr, 100, 900 if typ == "ground" else 1500, 0.003, d)
        return mix(n, (1.0, th), (1.3, grit), (0.5, dirt))
    if typ == "steel":
        c = clank(f * 0.9, dur, sr, rng)
        ring = tone("sine", f * 2.76, f * 2.7, dur, sr, 0.001, d * 1.5)
        return mix(n, (1.0, c), (0.3, ring), (0.3, noise_band(rng, dur, sr, 3000, 9000, 0.0005, 0.01)))
    if typ == "bug":
        ph = np.cumsum(np.full(n, rng.uniform(170, 260))) * TAU / sr
        buzz = _osc("saw", ph) * (0.6 + 0.4 * np.sin(TAU * rng.uniform(28, 40) * t))
        buzz = S.bandpass(buzz, sr, 300, 5000, 2, circular=False)[:n] * _env(t, 0.01, d)
        return mix(n, (0.7, buzz), (0.4, noise_band(rng, dur, sr, 3000, 8000, 0.005, d * 0.6)))
    if typ == "poison":
        out = np.zeros(n)
        for _ in range(int(8 + 20 * dur)):
            m = int(rng.uniform(0.02, 0.05) * sr)
            tt = np.arange(m) / sr
            f0 = rng.uniform(150, 500)
            b = np.sin(np.cumsum(f0 * (1 + 1.2 * tt / (m / sr))) * TAU / sr) * np.sin(np.pi * tt / (m / sr))
            S.place(out, b, int(rng.uniform(0, dur * 0.8) * sr), rng.uniform(0.3, 0.9), circular=False)
        sizzle = noise_band(rng, dur, sr, 2500, 7000, 0.01, d)
        return mix(n, (1.0, out), (0.35, sizzle))
    if typ == "dark":
        ph = np.cumsum(f * 0.5 * np.exp(np.log(0.75) * t / dur)) * TAU / sr
        swell = np.clip(t / (dur * 0.4), 0, 1) ** 2 * np.exp(-np.maximum(t - dur * 0.4, 0) / (d * 0.5))
        tone_ = (np.sin(ph) + 0.6 * np.sin(ph * 1.06) + 0.3 * np.sin(ph * 0.5)) * swell
        swoosh = noise_band(rng, dur, sr, 200, 1200, 0.03, d, sweep=(600, 200))
        return mix(n, (0.6, tone_), (0.6, swoosh))
    if typ == "fairy":
        sp = bells(list(rng.choice([2093, 2349, 2637, 3136, 3520, 4186], 4)), 0.035, dur, sr, rng, 0.15, (1.0, 2.0, 3.0))
        shimmer = noise_band(rng, dur, sr, 6000, 10000 if sr > 22000 else 11000, 0.01, d)
        return mix(n, (0.8, sp), (0.2, shimmer))
    if typ == "flying":
        wind = noise_band(rng, dur, sr, 400, 1800, 0.02, d, sweep=(900, 4000))
        flutter = wind * (0.7 + 0.3 * np.sin(TAU * rng.uniform(14, 22) * t))
        return mix(n, (1.0, flutter), (0.3, tone("sine", f, f * 1.3, dur, sr, 0.01, d)))
    # normal
    return mix(n, (0.7, noise_band(rng, dur, sr, 600, 3000, 0.005, d, sweep=(1200, 4000))), (0.5, tone("tri", f, f * 0.6, dur, sr, 0.003, d * 0.6)))


# ================================================================== corpo por forma


def body(kind, typ, dur, sr, rng, f):
    n = int(dur * sr)
    if kind == "projectile": # web: triangle f×1,5 → f×0,5 em 0,09 s
        return mix(n, (0.7, tone("tri", f * 1.5, f * 0.5, 0.12, sr, 0.002, 0.05)), (0.3, noise_band(rng, 0.12, sr, 1500, 6000, 0.001, 0.03)))
    if kind == "melee": # web: ruído em banda 600 → 2800 em 0,12 s
        return mix(n, (1.0, noise_band(rng, 0.16, sr, 500, 1500, 0.015, 0.06, sweep=(1500, 4500))), (0.5, thump(160, 70, 0.12, sr, 0.04)))
    if kind == "beam": # web: serra f×0,6 → f×0,35 + chiado em banda
        sw = tone("saw", f * 0.6, f * 0.35, dur, sr, 0.005, dur * 0.5)
        sw = S.lowpass(sw, sr, 3500, 2, circular=False)[: sw.shape[0]]
        return mix(n, (0.6, sw), (0.3, noise_band(rng, dur, sr, f * 1.5, f * 3.0, 0.004, dur * 0.5)))
    if kind == "nova": # web: ruído passa-baixa 2400 → 300 + seno 140 → 60
        return mix(n, (0.9, noise_band(rng, dur, sr, 200, 2400, 0.002, dur * 0.3, sweep=(80, 600))), (1.0, thump(140, 55, dur, sr, 0.12)))
    if kind == "aura": # web: dois senos f×0,5 e f×0,75 suaves
        return mix(n, (0.6, tone("sine", f * 0.5, f * 0.55, dur, sr, 0.06, dur * 0.4)), (0.45, tone("sine", f * 0.75, f * 0.8, dur, sr, 0.08, dur * 0.4)))
    if kind == "buff": # web: arpejo f, f×1,25, f×1,5
        return mix(n, (0.7, arp("sine", [f, f * 1.25, f * 1.5], 0.05, 0.16, sr, 0.07)), (0.25, arp("tri", [f * 2, f * 2.5, f * 3], 0.05, 0.12, sr, 0.04)))
    # orbit — web: triângulo f → f×1,5
    return mix(n, (0.7, tone("tri", f, f * 1.5, 0.2, sr, 0.01, 0.08)), (0.4, noise_band(rng, dur, sr, 800, 2500, 0.03, dur * 0.3, sweep=(2000, 600))))


def shot(kind, typ, v, seed=700):
    rng = np.random.default_rng(seed + KINDS.index(kind) * 100 + TYPES.index(typ) * 5 + v)
    f = SHOT_PITCH[typ] * (0.94, 1.0, 1.06)[v]
    dur = KIND_DUR[kind] * (1.0, 0.92, 1.1)[v]
    sr = SR_SHOT
    n = int(dur * sr)
    b = body(kind, typ, dur, sr, rng, f)
    tex = texture(typ, kind, dur, sr, rng, f)
    if kind == "melee":
        tex = np.concatenate([np.zeros(int(0.04 * sr)), tex])[:n] # a textura é o impacto, logo depois do golpe de ar
    bm = np.max(np.abs(b)) + 1e-9
    tm = np.max(np.abs(tex)) + 1e-9
    x = b / bm + TEX_MIX * fit(tex, n) / tm
    x = S.highpass(x, sr, 40.0, 2, circular=False)[:n]
    x = S.fade(x, sr, 0.0, min(0.05, dur * 0.2))
    return S.normalize(x, 10 ** (KIND_PEAK[kind] / 20.0)), sr


# ================================================================== efeitos


def fx_hit(rng, v):
    n = int(0.09 * SR)
    return mix(n, (1.0, thump(230 + 20 * v, 90, 0.09, SR, 0.03)), (0.5, noise_band(rng, 0.05, SR, 900 + 300 * v, 3500, 0.0005, 0.01)))


def fx_hurt(rng, v):
    n = int(0.24 * SR)
    sq = tone("square", 150 - 10 * v, 70, 0.2, SR, 0.002, 0.08)
    crunch = noise_band(rng, 0.15, SR, 200, 1500, 0.001, 0.05)
    return np.tanh(mix(n, (0.7, sq), (0.8, crunch), (0.9, thump(120, 50, 0.24, SR, 0.08))) * 1.5)


def fx_faint(rng, v):
    n = int(0.18 * SR)
    blip = tone("sine", 720 * (1 + 0.06 * v), 240, 0.12, SR, 0.003, 0.05)
    poof = noise_band(rng, 0.16, SR, 500, 3000, 0.005, 0.05, sweep=(1500, 300))
    return mix(n, (1.0, blip), (0.45, poof))


def fx_boss_down(rng, v):
    n = int(1.6 * SR)
    sweep = noise_band(rng, 1.0, SR, 300, 2500, 0.002, 0.35, sweep=(60, 300))
    fan = arp("tri", [262, 330, 392, 523], 0.09, 0.5, SR, 0.25)
    fan2 = arp("square", [523, 659, 784, 1047], 0.09, 0.4, SR, 0.15)
    return mix(n, (0.8, sweep), (1.0, thump(110, 40, 1.0, SR, 0.3)), (0.5, fan), (0.2, fan2))


def fx_break(rng, v):
    n = int(0.35 * SR)
    crack = noise_band(rng, 0.25, SR, 200, 1800, 0.001, 0.06, sweep=(100, 600))
    bits = clicks(rng, 0.3, SR, 60, 800, 5000, 0.003) * _env(_t(0.3, SR), 0.02, 0.1)
    return mix(n, (0.9, crack), (0.9, bits), (0.9, thump(140, 60, 0.2, SR, 0.06)))


def fx_xp(rng, v):
    n = int(0.11 * SR)
    t = _t(0.11, SR)
    return mix(n, (1.0, np.sin(TAU * 880 * t) * _env(t, 0.002, 0.03)), (0.25, np.sin(TAU * 2640 * t) * _env(t, 0.001, 0.015)))


def fx_coin(rng, v):
    n = int(0.3 * SR)
    a = bells([1320], 0, 0.08, SR, rng, 0.05, (1.0, 2.0, 3.01))
    b = bells([1760], 0, 0.25, SR, rng, 0.12, (1.0, 2.0, 3.01))
    out = np.zeros(n)
    S.place(out, a, 0, 0.8, circular=False)
    S.place(out, b, int(0.05 * SR), 1.0, circular=False)
    return out


def fx_heal(rng, v):
    n = int(0.6 * SR)
    return mix(n, (1.0, arp("tri", [523, 659, 784, 1047], 0.06, 0.25, SR, 0.1)), (0.25, noise_band(rng, 0.5, SR, 3000, 8000, 0.05, 0.2)),
               (0.3, bells([2093, 2637], 0.12, 0.3, SR, rng, 0.2)))


def fx_levelup(rng, v):
    n = int(0.9 * SR)
    return mix(n, (0.6, arp("square", [523, 659, 784, 1047], 0.07, 0.16, SR, 0.07)), (0.8, arp("tri", [1047, 1319, 1568], 0.07, 0.45, SR, 0.2)),
               (0.3, bells([2093, 3136], 0.1, 0.5, SR, rng, 0.3)))


def fx_evolve(rng, v):
    n = int(1.6 * SR)
    return mix(n, (0.5, arp("square", [392, 523, 659, 784, 988, 1175, 1568], 0.09, 0.25, SR, 0.1)),
               (0.6, arp("tri", [784, 988, 1319, 1760], 0.1, 0.6, SR, 0.3)),
               (0.5, noise_band(rng, 1.0, SR, 600, 2000, 0.3, 0.4, sweep=(1500, 6000))))


def fx_chest(rng, v):
    n = int(0.9 * SR)
    return mix(n, (0.8, fx_break(rng, 0)), (0.6, bells([1047, 1319, 1568, 2093], 0.06, 0.35, SR, rng, 0.15)))


def fx_shiny(rng, v):
    return bells([2093, 2637, 3136, 2349, 3520, 4186], 0.07, 0.7, SR, rng, 0.35, (1.0, 2.0, 3.0))


def fx_shiny_get(rng, v):
    n = int(1.3 * SR)
    return mix(n, (0.8, fx_shiny(rng, 0)), (0.5, arp("square", [784, 988, 1175, 1568], 0.1, 0.4, SR, 0.15)))


def fx_ball(rng, v):
    n = int(0.3 * SR)
    return mix(n, (1.0, tone("tri", 220, 70, 0.18, SR, 0.002, 0.07)), (0.6, noise_band(rng, 0.15, SR, 300, 1500, 0.01, 0.05, sweep=(1500, 300))),
               (0.5, noise_band(rng, 0.02, SR, 2000, 7000, 0.0005, 0.004)))


def fx_shake(rng, v):
    n = int(0.1 * SR)
    return mix(n, (1.0, tone("square", 420, 380, 0.07, SR, 0.002, 0.025)), (0.4, noise_band(rng, 0.03, SR, 1500, 5000, 0.0005, 0.006)))


def fx_boss(rng, v):
    n = int(1.8 * SR)
    t = _t(1.6, SR)
    chord = sum(S.lowpass(_osc("saw", TAU * f * 0.995 * t) * _env(t, 0.15, 0.7), SR, 1500, 2, circular=False)[: t.shape[0]] for f in (82, 123, 165))
    return mix(n, (0.5, chord), (1.0, thump(120, 40, 0.8, SR, 0.25)), (0.4, noise_band(rng, 1.2, SR, 60, 400, 0.2, 0.4)))


def fx_legend(rng, v):
    n = int(1.4 * SR)
    return mix(n, (0.6, arp("square", [523, 659, 784, 1047, 1319, 1568], 0.08, 0.35, SR, 0.15)), (0.6, fx_shiny(rng, 0)))


def fx_rift(rng, v):
    n = int(1.6 * SR)
    t = _t(1.4, SR)
    pads = np.zeros(n)
    for i, f in enumerate((196, 233, 277, 330)):
        p = (np.sin(TAU * f * t) + 0.3 * np.sin(TAU * 2 * f * t)) * np.clip(t / 0.3, 0, 1) * np.exp(-t / 0.6)
        S.place(pads, p, int(i * 0.08 * SR), 0.3, circular=False)
    return mix(n, (1.0, pads), (0.5, noise_band(rng, 1.0, SR, 300, 1500, 0.1, 0.4, sweep=(150, 500))))


def fx_surge(rng, v):
    return noise_band(rng, 0.8, SR, 120, 600, 0.05, 0.3, sweep=(80, 250))


def fx_quake(rng, v):
    n = int(2.4 * SR)
    t = _t(2.4, SR)
    rum = S.lowpass(rng.standard_normal(n), SR, 300, 2, circular=False)[:n]
    rum = rum / (np.std(rum) + 1e-9) * _env(t, 0.1, 0.8) * (0.7 + 0.3 * np.sin(TAU * 7 * t))
    return mix(n, (0.6, rum), (1.0, np.sin(np.cumsum(52 - 22 * t / 2.4) * TAU / SR) * _env(t, 0.05, 0.9)))


def fx_land(rng, v):
    n = int(1.4 * SR)
    return mix(n, (0.8, noise_band(rng, 1.2, SR, 100, 2400, 0.002, 0.3, sweep=(50, 400))), (1.0, thump(95, 30, 1.2, SR, 0.35)),
               (0.4, arp("square", [523, 659, 784, 1047, 1319], 0.07, 0.4, SR, 0.15)))


def fx_pause(rng, v):
    return arp("square", [784, 523], 0.06, 0.09, SR, 0.035)


def fx_buy(rng, v):
    n = int(0.5 * SR)
    return mix(n, (0.8, fx_coin(rng, 0)), (0.6, arp("tri", [659, 784, 1047], 0.05, 0.16, SR, 0.06)))


def fx_select(rng, v):
    return mix(int(0.06 * SR), (1.0, tone("square", 990, 1180, 0.05, SR, 0.002, 0.018)), (0.3, tone("sine", 1980, 2360, 0.04, SR, 0.001, 0.01)))


def fx_confirm(rng, v):
    return mix(int(0.3 * SR), (1.0, arp("tri", [784, 988, 1319], 0.05, 0.15, SR, 0.06)), (0.3, bells([2637], 0.1, 0.2, SR, rng, 0.08)))


def fx_click(rng, v):
    return mix(int(0.07 * SR), (1.0, tone("square", 660, 990, 0.06, SR, 0.001, 0.02)), (0.3, noise_band(rng, 0.01, SR, 2000, 8000, 0.0003, 0.003)))


def fx_back(rng, v):
    return tone("square", 880, 520, 0.09, SR, 0.002, 0.03)


def fx_error(rng, v):
    return arp("square", [330, 262], 0.08, 0.11, SR, 0.045)


def fx_hover(rng, v):
    return tone("square", 1400, 1400, 0.03, SR, 0.001, 0.008)


def fx_gameover(rng, v):
    return arp("tri", [523, 440, 349, 262], 0.2, 0.45, SR, 0.2)


# nome: (função, variações, pico dBFS)
SFX_DEFS = {
    "hit": (fx_hit, 3, -14.0), "hurt": (fx_hurt, 2, -6.0), "faint": (fx_faint, 3, -13.0), "boss_down": (fx_boss_down, 1, -3.0),
    "break": (fx_break, 2, -8.0), "xp": (fx_xp, 1, -16.0), "coin": (fx_coin, 1, -14.0), "heal": (fx_heal, 1, -10.0),
    "levelup": (fx_levelup, 1, -6.0), "evolve": (fx_evolve, 1, -5.0), "chest": (fx_chest, 1, -6.0), "shiny": (fx_shiny, 1, -9.0),
    "shiny_get": (fx_shiny_get, 1, -6.0), "ball": (fx_ball, 1, -6.0), "shake": (fx_shake, 1, -10.0), "boss": (fx_boss, 1, -3.0),
    "legend": (fx_legend, 1, -5.0), "rift": (fx_rift, 1, -6.0), "surge": (fx_surge, 1, -8.0), "quake": (fx_quake, 1, -3.0),
    "land": (fx_land, 1, -3.0), "pause": (fx_pause, 1, -14.0), "buy": (fx_buy, 1, -10.0), "select": (fx_select, 1, -18.0),
    "confirm": (fx_confirm, 1, -12.0), "click": (fx_click, 1, -16.0), "back": (fx_back, 1, -16.0), "error": (fx_error, 1, -14.0),
    "hover": (fx_hover, 1, -24.0), "gameover": (fx_gameover, 1, -8.0),
}


def sfx(name, v, seed=900):
    fn, _, peak = SFX_DEFS[name]
    rng = np.random.default_rng(seed + sorted(SFX_DEFS).index(name) * 10 + v)
    x = fn(rng, v)
    n = x.shape[0]
    x = S.highpass(x, SR, 30.0, 2, circular=False)[:n]
    x = S.fade(x, SR, 0.0, min(0.04, n / SR * 0.2))
    return S.normalize(x, 10 ** (peak / 20.0)), SR
