"""Sons de ambiente: floresta do acampamento e climas da run (plano docs/plans/2026-12-08-som.md).

Loops renderizados em modo circular (ruídos periódicos, eventos com volta, osciladores com ciclos inteiros):
o fim emenda no começo sem degrau nem clique. Sons de uma vez (coruja, sino, trovão) têm cauda e silêncio no fim.
"""

import numpy as np

import instruments as I
import synth as S

SR = 22050


def _grain_bp(rng, sr, dur, fc, q, decay):
    n = max(8, int(dur * sr))
    w = rng.standard_normal(n) * np.exp(-np.arange(n) / (decay * sr))
    return S.spec(w, sr, lambda f: S._gain_bp(f, fc, q), circular=False)[:n]


def _events(rng, buf, sr, rate, make, gain_fn=None, pan_spread=0.0, density=None):
    """Espalha eventos (gotas, estalos) a `rate` por segundo. `density(t)` (0..1) modula a taxa."""
    n = buf.shape[0]
    dur = n / sr
    count = int(rate * dur)
    for _ in range(count):
        t = rng.uniform(0, dur)
        if density is not None and rng.uniform() > density[int(t * sr) % n]:
            continue
        g = make()
        amp = gain_fn() if gain_fn else 1.0
        pan = rng.uniform(-pan_spread, pan_spread) if buf.ndim == 2 else None
        S.place(buf, g, int(t * sr), amp, pan=pan)


# ================================================================== floresta do acampamento


def crickets(seed=11, dur=24.0, sr=SR):
    """Grilos: cada um com seu tom (3,6–5,2 kHz), ritmo de sílabas e lado no estéreo; um fundo de esperanças."""
    rng = np.random.default_rng(seed)
    n = int(dur * sr)
    out = np.zeros((n, 2))
    t = np.arange(n) / sr
    for c in range(6):
        f = S.loop_freq(rng.uniform(3600, 5200), n, sr)
        env = np.zeros(n)
        syl_rate = rng.uniform(28, 55) # sílabas por segundo dentro do canto
        syl_n = int(rng.integers(2, 5))
        period = rng.uniform(0.45, 1.2)
        syl = int(sr * 0.55 / syl_rate)
        win = np.hanning(syl) ** 0.7
        at = rng.uniform(0, period)
        while at < dur:
            if rng.uniform() < 0.92:
                for k in range(syl_n):
                    S.place(env, win, int((at + k / syl_rate) * sr), rng.uniform(0.75, 1.0))
            at += period * rng.uniform(0.94, 1.06)
        drift = S.slow_curve(rng, n, sr, 0.05, 0.35, 1.0) # canta mais e menos ao longo do loop
        sig = env * drift * (np.sin(S.TAU * f * t) + 0.15 * np.sin(S.TAU * 2 * f * t))
        dist = rng.uniform(0.3, 1.0)
        sig = S.lowpass(sig, sr, 9000 - 4000 * (1 - dist))
        S.place(out, sig, 0, 0.16 * dist, pan=rng.uniform(-0.85, 0.85))
    bed = S.noise(rng, n, "white", 2)
    bed = S.bandpass(bed, sr, 6000, 8500, 3)
    am = 0.5 + 0.5 * np.sin(S.TAU * S.loop_freq(42.0, n, sr) * t)
    out += bed * (am ** 2)[:, None] * 0.012
    return out


def leaves(seed=12, dur=30.0, sr=SR):
    """Vento nas folhas: rajadas lentas que abrem o brilho (mistura de bandas) e chiado de folhas por grãos."""
    rng = np.random.default_rng(seed)
    n = int(dur * sr)
    gust = S.slow_curve(rng, n, sr, 0.08, 0.0, 1.0) ** 1.6
    low = S.lowpass(S.noise(rng, n, "pink", 2), sr, 380, 2) * 0.10
    mid = S.bandpass(S.noise(rng, n, "pink", 2), sr, 600, 2400, 2) * 0.07
    hi = S.bandpass(S.noise(rng, n, "white", 2), sr, 2500, 7500, 2) * 0.035
    g = gust[:, None]
    out = low * (0.35 + 0.65 * g) + mid * (0.15 + 0.85 * g) + hi * (g ** 2)
    rustle = np.zeros((n, 2))
    _events(rng, rustle, sr, 160, lambda: _grain_bp(rng, sr, 0.03, rng.uniform(1800, 6500), 1.5, rng.uniform(0.003, 0.012)),
            lambda: rng.uniform(0.2, 1.0), 0.9, density=gust)
    out += rustle * 0.05
    return out


def _crackle(rng, sr, bright):
    """Um estalo: impulso de poucas amostras (sinal sorteado) com rabicho de ruído de 0,2–1,5 ms; `bright` 0..1 decide
    o corte de agudos. Sem filtro de banda fixo: cada estalo tem seu próprio brilho."""
    tau = rng.uniform(0.00015, 0.0015)
    m = max(8, int(tau * 7 * sr))
    k = np.arange(m)
    x = rng.standard_normal(m) * np.exp(-k / (tau * sr))
    x[0] += rng.choice((-1.0, 1.0)) * rng.uniform(1.5, 3.0)
    cut = 1500.0 + 8500.0 * bright
    x = S.spec(x, sr, lambda f: S._gain_lp(f, cut, 1) * S._gain_hp(f, 250.0, 1), circular=False)[:m + 64]
    return x


def _pop(rng, sr):
    """Estouro de bolsa de seiva/nó da madeira: clique forte + 2–3 modos de ressonância da lenha (180–1100 Hz) + baque."""
    m = int(0.12 * sr)
    t = np.arange(m) / sr
    x = np.zeros(m)
    for _ in range(int(rng.integers(2, 4))):
        f = rng.uniform(180, 1100)
        x += rng.uniform(0.3, 1.0) * np.sin(S.TAU * f * t + rng.uniform(0, S.TAU)) * np.exp(-t / rng.uniform(0.008, 0.03))
    x *= np.clip(t / 0.0004, 0, 1)
    x += np.sin(S.TAU * rng.uniform(70, 120) * t) * np.exp(-t / 0.025) * 0.6
    c = _crackle(rng, sr, rng.uniform(0.6, 1.0))
    x[:c.shape[0]] += c * 1.8
    return x


def fire(seed=13, dur=30.0, sr=SR):
    """Fogueira (refeita a pedido do dono): crepitar de estalos individuais em rajadas, estouros com ressonância de
    lenha, rugido grave da chama com respiração irregular e alguns silvos de seiva. Mono (fonte pontual).

    Ajuste fácil: CRACKLE_RATE (estalos/s), CLUSTER (estalos por rajada), POP_RATE, HISS_COUNT, ROAR_DB, abaixo."""
    CRACKLE_RATE, CLUSTER, POP_RATE, HISS_COUNT, ROAR = 9.0, (1, 7), 0.45, 3, 0.3
    rng = np.random.default_rng(seed)
    n = int(dur * sr)
    t = np.arange(n) / sr
    # atividade do fogo: lenta e irregular (lufadas a cada poucos segundos) × tremor rápido da chama
    act = S.slow_curve(rng, n, sr, 0.25, 0.3, 1.0) ** 1.5
    flick = S.slow_curve(rng, n, sr, 4.0, 0.7, 1.0)
    # rugido: grave (marrom < 180 Hz) + sopro da chama (rosa 200–700 Hz), ambos respirando com a atividade
    roar = S.lowpass(S.noise(rng, n, "brown"), sr, 180, 2) * 0.9
    breath = S.bandpass(S.noise(rng, n, "pink"), sr, 200, 700, 2) * 0.12
    out = (roar + breath) * (0.45 + 0.55 * act) * flick * ROAR
    # crepitar: rajadas de estalos (amplitude de cauda pesada: muitos pequenos, poucos fortes)
    crack = np.zeros(n)
    count = int(CRACKLE_RATE * dur)
    for _ in range(count):
        at = rng.uniform(0, dur)
        if rng.uniform() > 0.25 + 0.75 * act[int(at * sr) % n]:
            continue
        base = min(1.0, 0.05 * rng.pareto(1.6) + 0.04)
        bright = rng.uniform(0.2, 1.0)
        pos = at
        for k in range(int(rng.integers(CLUSTER[0], CLUSTER[1] + 1))):
            S.place(crack, _crackle(rng, sr, bright * rng.uniform(0.8, 1.0)), int(pos * sr), base * rng.uniform(0.3, 1.0) * 0.8 ** k)
            pos += rng.exponential(0.018) + 0.002
    out += crack * 4.0
    pops = np.zeros(n)
    for _ in range(int(POP_RATE * dur)):
        S.place(pops, _pop(rng, sr), int(rng.uniform(0, n)), rng.uniform(0.25, 0.7))
    out += pops * 0.5
    # silvos de seiva: chiado estreito que sobe e desce de tom por 1–3 s, com borbulhar de estalinhos
    for _ in range(HISS_COUNT):
        d = rng.uniform(1.0, 3.0)
        m = int(d * sr)
        tt = np.arange(m) / sr
        src = rng.standard_normal(m)
        lo = S.resonate(src, sr, rng.uniform(2800, 4000), 9.0, circular=False)[:m]
        hi = S.resonate(src, sr, rng.uniform(4500, 6000), 9.0, circular=False)[:m]
        sweep = 0.5 + 0.5 * np.sin(S.TAU * rng.uniform(0.3, 0.8) * tt)
        env = np.sin(np.pi * tt / d) ** 2 * (0.7 + 0.3 * np.sin(S.TAU * rng.uniform(6, 11) * tt))
        h = (lo * (1 - sweep) + hi * sweep) * env
        h /= np.max(np.abs(h)) + 1e-9
        S.place(out, h, int(rng.uniform(0, n)), rng.uniform(0.02, 0.04))
    return out


def water(seed=14, dur=30.0, sr=SR):
    """Riacho ao longe: muitas bolhas (senos que sobem de tom), leito de ruído e corte de agudos pela distância."""
    rng = np.random.default_rng(seed)
    n = int(dur * sr)
    out = np.zeros((n, 2))

    def bubble():
        d = rng.uniform(0.008, 0.035)
        m = int(d * sr)
        tt = np.arange(m) / sr
        f0 = rng.uniform(350, 1500)
        f = f0 * (1.0 + 2.5 * tt / d * rng.uniform(0.2, 0.6))
        return np.sin(np.cumsum(f) * S.TAU / sr) * np.exp(-tt / (d * 0.35)) * np.clip(tt / 0.001, 0, 1)

    flow = S.slow_curve(rng, n, sr, 0.15, 0.55, 1.0)
    _events(rng, out, sr, 220, bubble, lambda: rng.uniform(0.1, 1.0) ** 1.5, 0.7, density=flow)
    out = S.lowpass(out, sr, 2600, 2) * 0.18
    bed = S.bandpass(S.noise(rng, n, "pink", 2), sr, 250, 1800, 2) * 0.05 * flow[:, None]
    out += bed
    ir = S.reverb_ir(rng, sr, t60=0.9, pre=0.02, damp=0.7)
    out = np.stack([S.convolve(out[:, c], ir[:, c], True) for c in range(2)], axis=1) * 0.35 + out * 0.8
    return out


def owl(seed=15, variant=0, sr=SR):
    """Coruja (uma vez): 'huu … hu-hu-huu', tom 360–420 Hz com escorregão, sopro e reverb de mata."""
    rng = np.random.default_rng(seed + variant)
    f0 = (400.0, 345.0)[variant]
    pattern = [(0.0, 0.55, 1.0), (0.9, 0.16, 0.6), (1.12, 0.16, 0.65), (1.34, 0.6, 0.95)] if variant == 0 else [(0.0, 0.32, 0.8), (0.42, 0.75, 1.0), (1.45, 0.22, 0.55), (1.75, 0.22, 0.6)]
    n = int(3.8 * sr)
    out = np.zeros(n)
    for at, d, a in pattern:
        m = int(d * sr)
        tt = np.arange(m) / sr
        f = f0 * (0.94 + 0.06 * np.sin(np.pi * np.clip(tt / d, 0, 1))) * (1.0 - 0.04 * tt / d)
        ph = np.cumsum(f) * S.TAU / sr
        env = np.sin(np.pi * np.clip(tt / d, 0, 1)) ** 1.5
        tone = np.sin(ph) + 0.18 * np.sin(2 * ph) + 0.05 * np.sin(3 * ph)
        breath = S.bandpass(rng.standard_normal(m), sr, f0 * 0.8, f0 * 3.0, 2, circular=False)[:m]
        breath /= np.std(breath) + 1e-9
        S.place(out, env * (tone + 0.12 * breath), int(at * sr), a, circular=False)
    ir = S.reverb_ir(rng, sr, t60=1.6, pre=0.03, damp=0.75)
    out = S.add_reverb(out, ir, 0.45, circular=False)[:n]
    out = S.lowpass(out, sr, 2400, 2, circular=False)[:n]
    return S.fade(S.normalize(out, 0.5), sr, 0.0, 0.4)


# ================================================================== Floresta de Viridian (plano kanto, K2)


def forest_insects(seed=17, dur=16.0, sr=SR):
    """Mata de Viridian: chiado de cigarras que cresce e some em ondas, zumbido grave de abelhas que passam (tom
    150–240 Hz com vibrato e pan andando), trinado de pássaros ao longe e estalos de galho. Mono e curto (peso baixo):
    o estéreo da floresta já vem das folhas (camp_leaves), tocadas juntas na run do local."""
    rng = np.random.default_rng(seed)
    n = int(dur * sr)
    t = np.arange(n) / sr
    out = np.zeros(n)
    # Cigarras: ruído em faixa estreita (4,2–6,4 kHz) com pulsação rápida e ondas lentas de volume.
    for k in range(3):
        bed = S.bandpass(S.noise(rng, n, "white", 1), sr, 4200 + 700 * k, 5200 + 600 * k, 3)
        buzz = 0.55 + 0.45 * np.sin(S.TAU * S.loop_freq(rng.uniform(70, 110), n, sr) * t)
        swell = S.slow_curve(rng, n, sr, 0.09, 0.0, 1.0) ** 2.2
        out += bed * buzz * swell * (0.05 - 0.012 * k)
    # Abelhas passando: zumbido serrilhado com vibrato, sobe e desce de volume (Doppler leve no tom).
    for k in range(5):
        at = rng.uniform(0, dur)
        d = rng.uniform(1.6, 3.2)
        m = int(d * sr)
        tt = np.arange(m) / sr
        f0 = rng.uniform(150, 240)
        doppler = 1.0 + 0.05 * np.cos(np.pi * tt / d)
        f = f0 * doppler * (1.0 + 0.02 * np.sin(S.TAU * rng.uniform(5, 8) * tt))
        ph = np.cumsum(f) * S.TAU / sr
        saw = sum(np.sin(h * ph) / h for h in range(1, 7))
        env = np.sin(np.pi * tt / d) ** 2
        hum = S.lowpass(saw * env, sr, 1600, 2, circular=False)[:m]
        S.place(out, hum, int(at * sr), rng.uniform(0.05, 0.09))
    # Pássaros ao longe: trinados curtos (glissando 2,4–4,2 kHz), em grupos.
    for k in range(9):
        at = rng.uniform(0, dur)
        f0 = rng.uniform(2400, 4200)
        for j in range(int(rng.integers(2, 5))):
            d = rng.uniform(0.05, 0.11)
            m = int(d * sr)
            tt = np.arange(m) / sr
            f = f0 * (1.0 + rng.uniform(-0.25, 0.3) * tt / d)
            chirp = np.sin(np.cumsum(f) * S.TAU / sr) * np.sin(np.pi * tt / d) ** 2
            S.place(out, chirp, int((at + j * rng.uniform(0.09, 0.16)) * sr), rng.uniform(0.02, 0.04))
    # Estalos de galho e folhas secas: grãos curtos e graves.
    _events(rng, out, sr, 0.6, lambda: _grain_bp(rng, sr, 0.05, rng.uniform(700, 1600), 2.0, 0.012),
        gain_fn=lambda: rng.uniform(0.04, 0.09))
    ir = S.reverb_ir(rng, sr, t60=1.2, pre=0.02, damp=0.7, stereo=False)
    if ir.ndim == 2:
        ir = ir[:, 0]
    out = S.add_reverb(out, ir, 0.3)
    return out


# ================================================================== clima


def rain(seed=21, heavy=False, dur=20.0, sr=SR):
    """Chuva: leito de ruído + gotas (estalos curtos) + 'plinks' em poças; a forte tem mais grave e rajadas."""
    rng = np.random.default_rng(seed)
    n = int(dur * sr)
    gust = S.slow_curve(rng, n, sr, 0.12, 0.7 if heavy else 0.8, 1.0)
    bed = S.bandpass(S.noise(rng, n, "pink", 2), sr, 500 if not heavy else 250, 9000 if heavy else 7000, 2)
    out = bed * (0.12 if heavy else 0.055) * gust[:, None]
    if heavy:
        out += S.lowpass(S.noise(rng, n, "brown", 2), sr, 220, 2) * 0.08 * gust[:, None]
    drops = np.zeros((n, 2))
    _events(rng, drops, sr, 420 if heavy else 70, lambda: _grain_bp(rng, sr, 0.012, rng.uniform(1800, 7500), 1.0, rng.uniform(0.0008, 0.004)),
            lambda: rng.uniform(0.1, 1.0) ** 2, 0.95, density=gust)
    out += drops * (0.25 if heavy else 0.35)
    plinks = np.zeros((n, 2))

    def plink():
        m = int(0.06 * sr)
        tt = np.arange(m) / sr
        f = rng.uniform(1300, 3200) * (1 + 0.6 * tt / 0.06)
        return np.sin(np.cumsum(f) * S.TAU / sr) * np.exp(-tt / 0.012)

    _events(rng, plinks, sr, 30 if heavy else 9, plink, lambda: rng.uniform(0.05, 0.4), 0.9)
    out += plinks * 0.12
    return out


def thunder(seed=31, variant=0, sr=SR):
    """Trovão (uma vez). 0 = perto (estalo seco + ronco), 1 = médio rolando, 2 = longe (só ronco grave)."""
    rng = np.random.default_rng(seed + variant)
    dur = (6.5, 7.5, 7.0)[variant]
    n = int(dur * sr)
    t = np.arange(n) / sr
    env = np.zeros(n)
    bursts = (14, 22, 10)[variant]
    span = (2.5, 4.0, 3.5)[variant]
    for k in range(bursts):
        at = (rng.uniform(0, 1) ** 1.6) * span + (0.0 if variant == 0 else rng.uniform(0.05, 0.3))
        d = rng.uniform(0.3, 1.4)
        a = rng.uniform(0.3, 1.0) * (1.0 - 0.6 * at / (span + 1))
        tt = t - at
        env += np.where(tt >= 0, a * np.clip(tt / 0.06, 0, 1) * np.exp(-np.maximum(tt, 0) / d), 0.0)
    env = S.lowpass(env, sr, 12.0, 1, circular=False)[:n]
    # ronco audível em alto-falante pequeno: rosa até ~1 kHz (perto) e marrom só como peso; sub-grave discreto
    rum = S.lowpass(S.noise(rng, n, "pink", 2), sr, (900, 650, 380)[variant], 2) * env[:, None] * 0.6
    rum += S.lowpass(S.noise(rng, n, "brown", 2), sr, 200, 2) * env[:, None] * 0.5
    sub = np.sin(S.TAU * 42 * t + 2 * np.sin(S.TAU * 0.7 * t)) * env * 0.12
    out = rum + sub[:, None]
    if variant < 2:
        m = int(0.5 * sr)
        tt = np.arange(m) / sr
        crack = rng.standard_normal((m, 2)) * (np.exp(-tt / (0.05 if variant == 0 else 0.1)) * np.clip(tt / 0.002, 0, 1))[:, None]
        crack = S.bandpass(crack, sr, 500, 7000 if variant == 0 else 3500, 2, circular=False)[:m]
        # rasgo: vários estalos encadeados nos primeiros 300 ms
        for k in range(6 if variant == 0 else 3):
            S.place(out, crack * (0.8 if k == 0 else rng.uniform(0.2, 0.5)), int(rng.uniform(0, 0.3) * sr) if k else int(0.02 * sr), (1.2 if variant == 0 else 0.6), circular=False)
    ir = S.reverb_ir(rng, sr, t60=2.8, pre=0.05, damp=0.8)
    out = np.stack([S.add_reverb(out[:, c], ir[:, c], 0.4, circular=False)[:n] for c in range(2)], axis=1)
    out = S.fade(out, sr, 0.0, 1.2)
    return S.normalize(out, (0.95, 0.85, 0.7)[variant])


def wind(seed=41, dur=30.0, sr=SR):
    """Vento forte: assobio (bandas estreitas que se revezam, soando como um tom que sobe e desce) e rajadas."""
    rng = np.random.default_rng(seed)
    n = int(dur * sr)
    gust = S.slow_curve(rng, n, sr, 0.1, 0.25, 1.0) ** 1.3
    base = S.lowpass(S.noise(rng, n, "pink"), sr, 500, 2) * 0.16 * (0.4 + 0.6 * gust)
    howl = np.zeros(n)
    pitch = S.slow_curve(rng, n, sr, 0.07, 0.0, 1.0) * 0.7 + 0.3 * gust
    centers = np.geomspace(280, 900, 7)
    src = S.noise(rng, n, "white")
    for i, fc in enumerate(centers):
        band = S.resonate(src, sr, fc, 18.0)
        band /= np.std(band) + 1e-9
        pos = i / (len(centers) - 1)
        w = np.exp(-((pitch - pos) / 0.14) ** 2)
        howl += band * w
    out = base + howl * 0.05 * gust
    out += S.bandpass(S.noise(rng, n, "white"), sr, 1500, 5000, 2) * 0.02 * gust ** 2
    return out


def snow(seed=51, dur=24.0, sr=SR):
    """Nevasca/gelo (camada sobre o vento): chiado gelado de grãos de neve e cristais tilintando."""
    rng = np.random.default_rng(seed)
    n = int(dur * sr)
    gust = S.slow_curve(rng, n, sr, 0.15, 0.3, 1.0)
    hiss = S.bandpass(S.noise(rng, n, "white", 2), sr, 4500, 10000, 2) * 0.05 * gust[:, None]
    grains = np.zeros((n, 2))
    _events(rng, grains, sr, 260, lambda: _grain_bp(rng, sr, 0.006, rng.uniform(5000, 9500), 1.2, 0.0012),
            lambda: rng.uniform(0.05, 0.5), 0.95, density=gust)
    tinkle = np.zeros((n, 2))

    def ping():
        f = rng.uniform(4200, 8500)
        m = int(0.25 * SR)
        tt = np.arange(m) / sr
        return (np.sin(S.TAU * f * tt) + 0.3 * np.sin(S.TAU * f * 2.71 * tt)) * np.exp(-tt / 0.05)

    _events(rng, tinkle, sr, 3.0, ping, lambda: rng.uniform(0.04, 0.16), 0.9)
    return hiss + grains * 0.2 + tinkle


def heat(seed=61, dur=24.0, sr=SR):
    """Sol quente: cigarras (trens de pulsos em 4–6 kHz que crescem e somem) e um zumbido de ar bem baixo."""
    rng = np.random.default_rng(seed)
    n = int(dur * sr)
    t = np.arange(n) / sr
    out = np.zeros((n, 2))
    for c in range(3):
        rate = S.loop_freq(rng.uniform(180, 320), n, sr)
        pulses = (0.5 + 0.5 * np.sin(S.TAU * rate * t)) ** 6
        carrier = S.bandpass(S.noise(rng, n, "white"), sr, rng.uniform(3800, 4800), rng.uniform(5500, 7000), 3)
        carrier /= np.std(carrier) + 1e-9
        # cada cigarra canta ~5–9 s, some e volta (curva periódica no loop)
        cyc = S.loop_freq(rng.uniform(0.07, 0.12), n, sr)
        song = np.clip(np.sin(S.TAU * cyc * t + rng.uniform(0, S.TAU)) * 1.6 - 0.3, 0, 1) ** 1.5
        sig = carrier * pulses * song * (0.8 + 0.2 * np.sin(S.TAU * S.loop_freq(7.0, n, sr) * t))
        S.place(out, sig, 0, 0.05 * rng.uniform(0.6, 1.0), pan=rng.uniform(-0.8, 0.8))
    air = S.lowpass(S.noise(rng, n, "pink", 2), sr, 300, 2) * 0.03
    shimmer = np.sin(S.TAU * S.loop_freq(110.0, n, sr) * t) * 0.006 * (0.6 + 0.4 * np.sin(S.TAU * S.loop_freq(0.2, n, sr) * t))
    return out + air + shimmer[:, None]


def sand(seed=71, dur=24.0, sr=SR):
    """Tempestade de areia (camada sobre o vento): grãos batendo e chiado arenoso que segue as rajadas."""
    rng = np.random.default_rng(seed)
    n = int(dur * sr)
    gust = S.slow_curve(rng, n, sr, 0.18, 0.2, 1.0) ** 1.4
    swish = S.bandpass(S.noise(rng, n, "white", 2), sr, 1200, 5500, 2) * 0.07 * gust[:, None]
    grit = np.zeros((n, 2))
    _events(rng, grit, sr, 900, lambda: _grain_bp(rng, sr, 0.004, rng.uniform(2500, 8000), 1.5, 0.0006),
            lambda: rng.uniform(0.05, 0.6), 1.0, density=gust)
    return swish + grit * 0.22


def fog(seed=81, dur=32.0, sr=SR):
    """Névoa: drone abafado (acorde grave que respira e bate devagar) e ar parado."""
    rng = np.random.default_rng(seed)
    n = int(dur * sr)
    t = np.arange(n) / sr
    out = np.zeros((n, 2))
    for i, m in enumerate((50, 57, 62, 65, 69)): # Ré3 Lá3 Ré4 Fá4 Lá4: grave, mas audível em alto-falante pequeno
        f = S.loop_freq(float(S.midi_hz(m)), n, sr)
        for side, det in ((0, -0.18), (1, 0.18)):
            fd = S.loop_freq(f + det, n, sr)
            breath = 0.6 + 0.4 * np.sin(S.TAU * S.loop_freq(rng.uniform(0.05, 0.12), n, sr) * t + rng.uniform(0, S.TAU))
            out[:, side] += (np.sin(S.TAU * fd * t) + 0.2 * np.sin(S.TAU * 2 * fd * t)) * breath * (0.05 if i else 0.07)
    out = S.lowpass(out, sr, 900, 2)
    out += S.lowpass(S.noise(rng, n, "pink", 2), sr, 1200, 2) * 0.03
    ir = S.reverb_ir(rng, sr, t60=3.0, pre=0.04, damp=0.85)
    out = np.stack([S.convolve(out[:, c], ir[:, c], True) for c in range(2)], axis=1) * 0.5 + out * 0.7
    return out


def bell_far(seed=91, sr=SR):
    """Sino distante (uma vez), abafado pela névoa e com reverb longo."""
    rng = np.random.default_rng(seed)
    s = I.bell(260.0, 6.0, sr, rng, decay=2.6)
    ir = S.reverb_ir(rng, sr, t60=3.2, pre=0.06, damp=0.85)
    out = S.add_reverb(s, ir, 0.7, circular=False)[: int(7.5 * sr)]
    out = S.lowpass(out, sr, 1800, 2, circular=False)[: out.shape[0]]
    return S.fade(S.normalize(out, 0.45), sr, 0.0, 1.5)
