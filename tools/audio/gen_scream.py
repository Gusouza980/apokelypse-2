"""Grito dos elites = CRY de Pokémon no estilo dos jogos originais + tratamento "elite" (plano docs/plans/2026-12-08-som.md).

Nada é gravação: os cries são sintetizados aqui, à moda do chip do Game Boy — dois canais de pulso (duty 12,5/25/50%)
com afinação em degraus de 1/60 s (como os quadros do jogo), vibrato e "wobble" de duty, um canal de onda em triângulo
de 4 bits, canal de ruído LFSR (15 bits = chiado, 7 bits = zumbido metálico), FM leve para os etéreos/metálicos e
formantes que dão a cara de "voz"/rosnado. Cada TIPO tem um arquétipo (ARCH: tom, contorno, sílabas, duty, ruído…) e
2 variações; o AudioDirector escolhe pelo tipo do elite e dá a cada espécie (nº da Pokédex) um tom próprio e fixo.

Tratamento elite (dentro de cada cry_<tipo>_<v>.wav): o cry, a mesma voz uma oitava abaixo, um sub-grave que segue o
contorno, saturação e reverb curto. A onda de energia (3 ondas de data/elite.json `entrance`: 0,12 / 0,54 / 0,96 s,
viagem 0,62 s) é outro arquivo, scream_waves_<v>.wav (baques graves, sopro que sobe e um "tchum" de ruído de chip),
tocado junto. O rugido genérico antigo saiu.
"""

import numpy as np

import synth as S

SR = 22050
OS = 4 # sobreamostragem do chip (pulsos ingênuos a 88,2 kHz, depois filtro e dizimação: sem serrilhado)
FRAME = 1.0 / 60.0 # passo da afinação e do volume, como nos quadros do Game Boy
WAVES = (0.12, 0.54, 0.96)
TYPES = ["normal", "fire", "water", "grass", "electric", "ice", "fighting", "poison", "ground", "flying", "psychic",
         "bug", "rock", "ghost", "dragon", "dark", "steel", "fairy"]

# Arquétipos. f0 = tom do canal 1 (Hz); contour = [(fração do tempo, razão do tom)]; syl = sílabas [(início, fim)] em
# fração da duração; duty = (base, profundidade do wobble, Hz do wobble); vib = (Hz, profundidade); ch2 = razão do canal 2
# (1,0x = coro, 0,5 = oitava abaixo, 1,5 = quinta); tri / fm = mistura da onda triangular / FM (fm_ratio); noise =
# (quantidade, "w" chiado ou "m" metálico, Hz do relógio do LFSR); vowel = formantes "a", "o", "i" ou None; growl =
# sub-harmônico áspero; dur em s; attack em s (etéreos entram devagar); chop = Hz de picote de volume (inseto).
ARCH = {
    "normal":   dict(f0=330, contour=[(0, .8), (.25, 1.25), (1, .7)], syl=[(0, .35), (.42, 1)], duty=(.25, .1, 6), vib=(7, .02), ch2=1.0, tri=0, fm=0, noise=(.15, "w", 9000), vowel="a", growl=.25, dur=.8, attack=.01),
    "fire":     dict(f0=380, contour=[(0, .7), (.2, 1.3), (.6, 1.1), (1, .6)], syl=[(0, 1)], duty=(.5, .25, 9), vib=(9, .03), ch2=1.0, tri=0, fm=0, noise=(.35, "w", 6000), vowel="a", growl=.35, dur=.9, attack=.01),
    "water":    dict(f0=300, contour=[(0, 1.0), (.3, 1.4), (.5, 1.0), (1, .8)], syl=[(0, .28), (.33, .6), (.66, 1)], duty=(.125, .05, 5), vib=(6, .04), ch2=1.0, tri=.5, fm=0, noise=(.05, "w", 4000), vowel="o", growl=0, dur=.9, attack=.015),
    "grass":    dict(f0=420, contour=[(0, .9), (.4, 1.2), (1, .95)], syl=[(0, .45), (.52, 1)], duty=(.25, .08, 4), vib=(5, .02), ch2=1.0, tri=.3, fm=0, noise=(.1, "w", 8000), vowel="i", growl=0, dur=.8, attack=.02),
    "electric": dict(f0=520, contour=[(0, .6), (.15, 1.5), (.3, 1.2), (.5, 1.6), (1, 1.0)], syl=[(0, .22), (.27, .5), (.55, .75), (.8, 1)], duty=(.125, .35, 14), vib=(18, .04), ch2=1.5, tri=0, fm=0, noise=(.25, "m", 3000), vowel=None, growl=0, dur=.8, attack=.005),
    "ice":      dict(f0=600, contour=[(0, 1.2), (.5, 1.5), (1, 1.0)], syl=[(0, .45), (.5, 1)], duty=(.125, .05, 3), vib=(6, .015), ch2=1.0, tri=.4, fm=.3, fm_ratio=3.5, noise=(.1, "m", 9000), vowel="i", growl=0, dur=1.0, attack=.01),
    "fighting": dict(f0=260, contour=[(0, .8), (.15, 1.3), (.35, 1.0), (.5, 1.35), (1, .7)], syl=[(0, .38), (.45, 1)], duty=(.5, .1, 8), vib=(6, .02), ch2=.5, tri=0, fm=0, noise=(.3, "w", 5000), vowel="a", growl=.45, dur=.7, attack=.005),
    "poison":   dict(f0=340, contour=[(0, 1.0), (.4, .8), (.7, 1.2), (1, .7)], syl=[(0, 1)], duty=(.25, .3, 5), vib=(4, .06), ch2=1.0, tri=.2, fm=0, noise=(.2, "w", 3000), vowel="o", growl=.2, dur=.9, attack=.02),
    "ground":   dict(f0=170, contour=[(0, .9), (.3, 1.2), (1, .6)], syl=[(0, 1)], duty=(.5, .15, 5), vib=(5, .02), ch2=.5, tri=0, fm=0, noise=(.45, "w", 2500), vowel="o", growl=.6, dur=1.0, attack=.01),
    "flying":   dict(f0=700, contour=[(0, .8), (.2, 1.4), (.35, 1.1), (.55, 1.5), (1, .9)], syl=[(0, .4), (.45, 1)], duty=(.125, .1, 7), vib=(8, .03), ch2=1.0, tri=0, fm=0, noise=(.15, "w", 12000), vowel="i", growl=0, dur=.9, attack=.005),
    "psychic":  dict(f0=480, contour=[(0, 1.0), (.5, 1.3), (1, .85)], syl=[(0, 1)], duty=(.25, .15, 3), vib=(5, .05), ch2=1.0, tri=.3, fm=.6, fm_ratio=1.5, noise=(.05, "w", 6000), vowel="i", growl=0, dur=1.0, attack=.04),
    "bug":      dict(f0=600, contour=[(0, 1.0), (.6, 1.15), (1, 1.05)], syl=[(0, 1)], duty=(.125, .4, 25), vib=(25, .03), ch2=1.0, tri=0, fm=0, noise=(.3, "m", 7000), vowel=None, growl=0, dur=.8, attack=.005, chop=24),
    "rock":     dict(f0=150, contour=[(0, 1.0), (.3, 1.3), (1, .6)], syl=[(0, .5), (.56, 1)], duty=(.5, .1, 4), vib=(4, .015), ch2=.5, tri=0, fm=0, noise=(.5, "m", 1800), vowel="o", growl=.6, dur=1.0, attack=.008),
    "ghost":    dict(f0=400, contour=[(0, .7), (.5, 1.4), (1, .5)], syl=[(0, 1)], duty=(.25, .2, 2), vib=(4, .08), ch2=1.0, tri=.7, fm=.8, fm_ratio=.5, noise=(.1, "w", 3000), vowel="o", growl=0, dur=1.0, attack=.15),
    "dragon":   dict(f0=200, contour=[(0, .7), (.25, 1.3), (.5, 1.15), (1, .6)], syl=[(0, 1)], duty=(.5, .2, 6), vib=(6, .03), ch2=.5, tri=0, fm=0, noise=(.4, "w", 4000), vowel="a", growl=.7, dur=1.0, attack=.01),
    "dark":     dict(f0=230, contour=[(0, 1.1), (.3, .8), (.6, 1.2), (1, .55)], syl=[(0, .3), (.36, 1)], duty=(.25, .15, 5), vib=(5, .03), ch2=.5, tri=0, fm=0, noise=(.3, "w", 3500), vowel="o", growl=.5, dur=1.0, attack=.01),
    "steel":    dict(f0=280, contour=[(0, 1.0), (.3, 1.25), (1, .8)], syl=[(0, 1)], duty=(.125, .1, 6), vib=(6, .01), ch2=1.0, tri=0, fm=.7, fm_ratio=1.41, noise=(.35, "m", 2200), vowel=None, growl=.2, dur=1.0, attack=.005),
    "fairy":    dict(f0=750, contour=[(0, .9), (.3, 1.3), (.5, 1.1), (.7, 1.4), (1, 1.0)], syl=[(0, .45), (.5, 1)], duty=(.25, .1, 5), vib=(7, .03), ch2=1.0, tri=.5, fm=0, noise=(.05, "w", 10000), vowel="i", growl=0, dur=.8, attack=.01),
}
FORMANTS = {
    "a": [(780, 4.0, 1.0), (1180, 5.0, 0.6), (2600, 6.0, 0.25)],
    "o": [(450, 4.0, 1.0), (820, 5.0, 0.55), (2600, 6.0, 0.15)],
    "i": [(320, 4.0, 0.6), (2300, 5.0, 0.8), (3000, 6.0, 0.4)],
}
# Tratamento elite: mistura da oitava abaixo, sub-grave, saturação e reverb. Fácil de ajustar.
ELITE = dict(octave=0.55, sub=0.35, drive=1.4, reverb=0.28, t60=0.75, tail=0.8)

_LFSR = {}


def _lfsr(bits):
    """Sequência do gerador de ruído do Game Boy: 15 bits (chiado) ou 7 bits (zumbido metálico periódico)."""
    if bits not in _LFSR:
        n = (1 << bits) - 1
        reg = (1 << bits) - 1
        seq = np.empty(n)
        for i in range(n):
            b = (reg ^ (reg >> 1)) & 1
            reg = (reg >> 1) | (b << (bits - 1))
            seq[i] = 1.0 if reg & 1 else -1.0
        _LFSR[bits] = seq
    return _LFSR[bits]


def _curve(points, n):
    x = np.linspace(0.0, 1.0, n)
    return np.interp(x, [p[0] for p in points], [p[1] for p in points])


def _steps(x, sr):
    """Segura o valor em degraus de FRAME (afinação/volume do chip mudam por quadro)."""
    k = max(1, int(FRAME * sr))
    idx = (np.arange(x.shape[0]) // k) * k
    return x[np.minimum(idx, x.shape[0] - 1)]


def _variant(a, v, rng):
    """Variação 1: tom um pouco abaixo, contorno levemente torto e um passo a mais de wobble."""
    a = dict(a)
    if v == 1:
        a["f0"] = a["f0"] * 0.9
        a["contour"] = [(t, r * (1.0 + rng.uniform(-0.08, 0.08))) for t, r in a["contour"]]
        d = a["duty"]
        a["duty"] = (d[0], min(0.45, d[1] + 0.1), d[2] * 1.3)
        a["dur"] = a["dur"] * 1.08
    return a


def cry_voice(a, rng, pitch_mul=1.0):
    """A voz do chip (mono, SR): dois pulsos, triângulo de 4 bits, FM, ruído LFSR, sílabas, formantes e rosnado."""
    sr = SR * OS
    dur = min(1.0, a["dur"])
    n = int(dur * sr)
    t = np.arange(n) / sr
    f = a["f0"] * pitch_mul * _curve(a["contour"], n)
    vr, vd = a["vib"]
    f = f * (1.0 + vd * np.sin(S.TAU * vr * t) * np.clip(t / 0.08, 0, 1))
    f = _steps(f, sr)
    ph = np.cumsum(f) / sr # fase em ciclos
    db_, dw, dr = a["duty"]
    duty = _steps(np.clip(db_ + dw * 0.5 * (1 + np.sin(S.TAU * dr * t)), 0.06, 0.5), sr)
    p1 = np.where(np.mod(ph, 1.0) < duty, 1.0, -1.0)
    p1 -= np.mean(p1)
    ph2 = np.cumsum(f * a["ch2"] * 1.004) / sr + 0.13
    p2 = np.where(np.mod(ph2, 1.0) < (0.5 if a["ch2"] < 1.0 else 0.25), 1.0, -1.0)
    p2 -= np.mean(p2)
    tri = np.round((1.0 - 4.0 * np.abs(np.mod(ph, 1.0) - 0.5)) * 7.5) / 7.5 # canal de onda: 16 níveis
    fm = np.sin(S.TAU * ph + a["fm"] * 2.5 * np.sin(S.TAU * ph * a.get("fm_ratio", 1.0)))
    tone = p1 * 0.55 + p2 * 0.3 + a["tri"] * tri * 0.8 + a["fm"] * fm * 0.6
    if a["growl"] > 0: # sub-harmônico: meio tom de f, pulso largo (o "rrr" do rosnado)
        tone += a["growl"] * 0.45 * np.where(np.mod(ph * 0.5, 1.0) < 0.5, 1.0, -1.0)
    amt, mode, nclk = a["noise"]
    seq = _lfsr(7 if mode == "m" else 15)
    clk = np.floor(np.cumsum(np.full(n, nclk * pitch_mul ** 0.5) / sr)).astype(np.int64)
    nz = seq[clk % seq.shape[0]]
    # volume: sílabas com ataque/queda, picote (inseto), degraus de quadro e 16 níveis (envelope do chip)
    env = np.zeros(n)
    att = max(a["attack"], 0.004)
    for s0, s1 in a["syl"]:
        a0, a1 = s0 * dur, s1 * dur
        e = np.clip((t - a0) / att, 0, 1) * np.clip((a1 - t) / 0.06, 0, 1)
        e *= np.where(t >= a0, np.exp(-np.maximum(t - a0, 0) / max(0.25, (a1 - a0) * 1.6)), 0.0)
        env = np.maximum(env, e)
    if a.get("chop"):
        env *= 0.55 + 0.45 * (np.sin(S.TAU * a["chop"] * t) > 0)
    env = np.round(_steps(env, sr) * 15.0) / 15.0
    hit = np.exp(-t / 0.035) # ruído de ataque de cada sílaba principal
    x = env * (tone + nz * amt) + nz * 0.35 * hit * np.clip(t / 0.002, 0, 1)
    # dizima para SR com passa-baixa
    x = S.lowpass(x, sr, SR * 0.45, 4, circular=False)[:n][::OS]
    if a["vowel"]:
        fm_ = FORMANTS[a["vowel"]]
        v = S.spec(x, SR, lambda fr: sum(g * S._gain_bp(fr, fc, q) for fc, q, g in fm_), circular=False)[:x.shape[0]]
        x = 0.55 * x + 0.9 * v / (np.max(np.abs(v)) + 1e-9) * np.max(np.abs(x))
    return x, f[::OS] * 1.0


def elite_cry(kind, v, seed=400):
    """Cry do tipo `kind`, variação `v`, com o tratamento elite. Mono, SR."""
    rng = np.random.default_rng(seed + TYPES.index(kind) * 7 + v)
    a = _variant(ARCH[kind], v, rng)
    hi, f = cry_voice(a, np.random.default_rng(seed + 1000 + v))
    lo, _ = cry_voice(a, np.random.default_rng(seed + 2000 + v), 0.5)
    n = hi.shape[0]
    env = np.abs(hi)
    env = S.lowpass(env, SR, 25.0, 1, circular=False)[:n]
    env /= np.max(env) + 1e-9
    fs = np.clip(f[:n] * 0.25, 38.0, 90.0)
    sub = np.sin(S.TAU * np.cumsum(fs) / SR) * env
    x = hi / (np.max(np.abs(hi)) + 1e-9) + ELITE["octave"] * lo / (np.max(np.abs(lo)) + 1e-9) + ELITE["sub"] * sub
    x = np.tanh(x * ELITE["drive"])
    m = n + int(ELITE["tail"] * SR)
    y = np.zeros(m)
    y[:n] = x
    ir = S.reverb_ir(rng, SR, t60=ELITE["t60"], pre=0.008, damp=0.5, stereo=False, early=6, size=0.6)
    y = y + S.convolve(y, ir, circular=False)[:m] * ELITE["reverb"]
    return S.fade(y, SR, 0.0, 0.3)


def scream_waves(v, seed=500):
    """Onda de energia do grito (estéreo): em cada uma das 3 ondas um baque grave, um sopro que sobe acompanhando a
    viagem de 0,62 s e um 'tchum' descendente de ruído de chip (LFSR 7 bits); rumor grave por baixo do grito todo."""
    rng = np.random.default_rng(seed + v)
    dur = 2.9
    n = int(dur * SR)
    t = np.arange(n) / SR
    out = np.zeros((n, 2))
    rumble = S.lowpass(S.noise(rng, n, "brown"), SR, 120, 2, circular=False)[:n]
    rumble *= np.clip(t / 0.05, 0, 1) * np.clip((1.9 - t) / 0.8, 0, 1) * 0.25
    out += rumble[:, None]
    seq = _lfsr(7)
    for i, w0 in enumerate(WAVES):
        k = 1.0 - 0.15 * i
        m = int(1.1 * SR)
        tt = np.arange(m) / SR
        fb = 34.0 + (70.0 + 10 * v) * np.exp(-tt / 0.06)
        boom = np.sin(S.TAU * np.cumsum(fb) / SR) * np.exp(-tt / 0.3) * np.clip(tt / 0.002, 0, 1)
        S.place(out, boom, int(w0 * SR), k, pan=0.0, circular=False)
        wl = int(0.75 * SR)
        tw = np.arange(wl) / SR
        nz = rng.standard_normal((wl, 2))
        lo_b = S.bandpass(nz, SR, 250, 900, 2, circular=False)[:wl]
        hi_b = S.bandpass(nz, SR, 1200, 4500, 2, circular=False)[:wl]
        sweep = np.clip(tw / 0.62, 0, 1)[:, None]
        env = (np.clip(tw / 0.03, 0, 1) * np.exp(-tw / 0.28))[:, None]
        wv = (lo_b * (1 - sweep) + hi_b * sweep) * env
        wv /= np.max(np.abs(wv)) + 1e-9
        S.place(out, wv, int(w0 * SR), 0.3 * k, circular=False)
        cl = int(0.35 * SR)
        tc = np.arange(cl) / SR
        clk = np.floor(np.cumsum(2600.0 * np.exp(-tc / 0.12) + 300.0) / SR).astype(np.int64)
        chip = seq[clk % seq.shape[0]] * np.exp(-tc / 0.1) * np.clip(tc / 0.002, 0, 1)
        chip = S.lowpass(chip, SR, 6000, 2, circular=False)[:cl]
        S.place(out, chip, int(w0 * SR), 0.18 * k, pan=(-0.4, 0.4, 0.0)[i], circular=False)
    ir = S.reverb_ir(rng, SR, t60=0.9, pre=0.01, damp=0.55)
    out = out + np.stack([S.convolve(out[:, c], ir[:, c], circular=False)[:n] for c in range(2)], axis=1) * 0.25
    return S.fade(out, SR, 0.0, 0.5)
