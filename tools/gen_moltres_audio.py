#!/usr/bin/env python3
"""Sons e música da entrada do Moltres (docs/plans/2026-12-04-moltres-ultima-volta-da-chama.md).

Síntese própria, só com a biblioteca padrão do Python, com seed fixa (146): rodar de novo gera os
mesmos arquivos, byte a byte. Reaproveita as peças de síntese de tools/gen_mew_audio.py (filtros,
reverb, ruídos, osciladores, tambores). Nada é amostrado nem copiado: a música é composição deste
arquivo (ré menor cerimonial, metais e percussão sintetizados), sem melodia de Pokémon.

Uso:
    python3 tools/gen_moltres_audio.py [--out assets/audio/moltres] [--only nome,nome]

Saída: WAV PCM 16 bits. Efeitos mono 44,1 kHz (as palmas e o estalo das bandeirolas em estéreo);
música estéreo 32 kHz com introdução + trecho em loop (moltres_theme.json guarda o quadro onde o
loop começa e termina). O loop é a segunda volta de uma renderização dupla (a emenda não tem degrau).
"""

import argparse
import json
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gen_mew_audio as M  # noqa: E402  (peças de síntese compartilhadas)

SEED = 146
SR = M.SR
MSR = M.MSR
TAU = M.TAU
OnePole, Biquad = M.OnePole, M.Biquad
noise_burst, whoosh, chime, env_ad = M.noise_burst, M.whoosh, M.chime, M.env_ad
mix_into, normalize, fade_edges, reverb = M.mix_into, M.normalize, M.fade_edges, M.reverb


def blank(dur):
    return [0.0] * int(dur * SR)


def loop_seam(out, cross_s=0.25):
    """Fecha um loop: os últimos `cross_s` cruzam com o começo e saem do arquivo."""
    n = len(out)
    cross = int(cross_s * SR)
    for i in range(cross):
        k = i / cross
        out[i] = out[i] * k + out[n - cross + i] * (1.0 - k)
    return out[: n - cross]


def crackle(rng, dur, rate_hz, gain=1.0, lo=2200.0, hi=6000.0):
    """Estalos de fogo: grãos curtíssimos de ruído em passa-faixa, densidade `rate_hz` por segundo."""
    out = blank(dur)
    n = int(dur * rate_hz)
    for _ in range(n):
        at = rng.uniform(0, dur)
        g = noise_burst(rng, 0.012, SR, rng.uniform(lo, hi), 900.0, 0.0004, rng.uniform(0.002, 0.006))
        mix_into(out, g, int(at * SR), gain * rng.uniform(0.3, 1.0))
    return out


def roar(rng, dur, cutoff=380.0, amp_of=None):
    """Ronco de fogo: ruído grave com respiração lenta."""
    lo = OnePole(cutoff, SR)
    lo2 = OnePole(cutoff * 0.5, SR)
    out = []
    for i in range(int(dur * SR)):
        t = i / SR
        x = rng.uniform(-1, 1)
        a = amp_of(t) if amp_of else 1.0
        out.append((lo.lp(x) * 2.2 + lo2.lp(x) * 1.6) * a * (0.8 + 0.2 * math.sin(TAU * 3.1 * t)))
    return out


def thump(dur, f0, f1, decay):
    out = []
    ph = 0.0
    for i in range(int(dur * SR)):
        t = i / SR
        ph += TAU * (f1 + (f0 - f1) * math.exp(-t * 18.0)) / SR
        out.append(math.sin(ph) * env_ad(t, 0.002, decay))
    return out


# ------------------------------------------------------------------ efeitos

def sfx_wind(rng):
    """Vento de montanha, 8 s em loop: sopro largo, rajadas lentas e um assobio fino nas frestas."""
    dur = 8.25
    n = int(dur * SR)
    lo = OnePole(420.0, SR)
    hp = OnePole(90.0, SR)
    whistle = Biquad('bp', 1150.0, 14.0, SR)
    out = [0.0] * n
    for i in range(n):
        t = i / SR
        gust = 0.6 + 0.22 * math.sin(TAU * t / 8.0 + 0.4) + 0.12 * math.sin(TAU * t / 2.75 + 1.9)
        if i % 64 == 0:
            whistle.set(1050.0 + 220.0 * math.sin(TAU * t / 8.0 + 2.0))
        x = rng.uniform(-1, 1)
        body = hp.hp(lo.lp(x)) * 2.0
        out[i] = body * gust * 0.6 + whistle.run(x) * 0.5 * max(0.0, gust - 0.62)
    return normalize(loop_seam(out), 0.62)


def sfx_gust(rng):
    """A rajada que arranca a brasa: sopro que cresce e passa."""
    out = blank(1.6)
    mix_into(out, whoosh(rng, 1.5, SR, 260.0, 1900.0, 0.8, 0.35), 0, 1.0)
    mix_into(out, whoosh(rng, 0.9, SR, 900.0, 3200.0, 1.6, 0.3), int(0.12 * SR), 0.35)
    return fade_edges(normalize(out, 0.8), SR)


def _cloth_crack(rng):
    c = noise_burst(rng, 0.05, SR, 3200.0, 700.0, 0.0005, 0.012)
    return [s * 1.6 for s in c]


def _flutter(rng, dur, rate, f):
    bp = Biquad('bp', f, 1.2, SR)
    out = []
    for i in range(int(dur * SR)):
        t = i / SR
        am = 0.5 + 0.5 * math.sin(TAU * rate * t + 0.3 * math.sin(TAU * 3.0 * t))
        out.append(bp.run(rng.uniform(-1, 1)) * am * am * env_ad(t, 0.02, dur * 0.4))
    return out


def sfx_flag_snap(rng):
    """Todas as bandeirolas estalam na rajada (estéreo: estalos espalhados)."""
    dur = 1.1
    L = blank(dur)
    R = blank(dur)
    for k in range(9):
        at = rng.uniform(0.0, 0.45)
        pan = rng.uniform(-1, 1)
        c = _cloth_crack(rng)
        mix_into(L, c, int(at * SR), 0.5 * (1.0 - pan) * rng.uniform(0.5, 1.0))
        mix_into(R, c, int(at * SR), 0.5 * (1.0 + pan) * rng.uniform(0.5, 1.0))
    fl = _flutter(rng, 0.9, 17.0, 1300.0)
    mix_into(L, fl, int(0.05 * SR), 0.45)
    mix_into(R, _flutter(rng, 0.9, 15.0, 1500.0), int(0.08 * SR), 0.45)
    peak = max(max(abs(v) for v in L), max(abs(v) for v in R))
    k = 0.85 / peak
    inter = []
    for i in range(len(L)):
        inter.append(L[i] * k)
        inter.append(R[i] * k)
    return inter, 2


def sfx_flag_flap(rng):
    """Uma bandeirola que se ergue: um estalo e o tecido tremulando."""
    out = blank(0.9)
    mix_into(out, _cloth_crack(rng), 0, 0.8)
    mix_into(out, _flutter(rng, 0.85, 16.0, 1250.0), int(0.02 * SR), 0.9)
    mix_into(out, _cloth_crack(rng), int(0.18 * SR), 0.4)
    return fade_edges(normalize(out, 0.7), SR)


def sfx_ring_clink(rng):
    """A argola de metal batendo no mastro: duas batidas, a segunda mais fraca (quique)."""
    out = blank(1.6)
    for at, g in ((0.0, 1.0), (0.17, 0.45), (0.29, 0.18)):
        mix_into(out, chime(SR, 1460.0, 1.2, 1.0, 0.42, 1.3), int(at * SR), g)
        mix_into(out, chime(SR, 2390.0, 0.6, 0.5, 0.2, 1.0), int(at * SR), g * 0.5)
        mix_into(out, noise_burst(rng, 0.01, SR, 8000.0, 2500.0, 0.0003, 0.002), int(at * SR), g * 0.4)
    out = reverb(out, SR, 1.6, 0.45, 0.3)
    return fade_edges(normalize(out, 0.6), SR)


def sfx_ember_pluck(rng):
    """O pavio solta a brasa: um estalo e um chiado curto."""
    out = blank(0.4)
    mix_into(out, noise_burst(rng, 0.02, SR, 6000.0, 1500.0, 0.0004, 0.004), 0, 1.0)
    mix_into(out, crackle(rng, 0.35, 40, 0.5), int(0.01 * SR), 1.0)
    return fade_edges(normalize(out, 0.6), SR)


def sfx_ember_bounce(rng):
    """A brasa quica: um tique claro, um baque mínimo e um chiado."""
    out = blank(0.3)
    mix_into(out, noise_burst(rng, 0.03, SR, 5500.0, 2500.0, 0.0003, 0.006), 0, 1.0)
    mix_into(out, thump(0.08, 420.0, 220.0, 0.02), 0, 0.4)
    mix_into(out, crackle(rng, 0.25, 50, 0.4), int(0.01 * SR), 1.0)
    return fade_edges(normalize(out, 0.6), SR)


def sfx_ember_run(rng):
    """A brasa correndo rente ao chão: crepitar miúdo e um sopro leve, 1,5 s em loop."""
    dur = 1.75
    out = crackle(rng, dur, 70, 0.8, 2600.0, 7000.0)
    hiss = OnePole(4000.0, SR)
    hp = OnePole(1800.0, SR)
    for i in range(len(out)):
        out[i] += hp.hp(hiss.lp(rng.uniform(-1, 1))) * 0.08
    return normalize(loop_seam(out), 0.55)


def sfx_leaves(rng):
    """Folhas secas levadas pelo vento: grãos de papel seco num redemoinho."""
    out = blank(1.6)
    mix_into(out, whoosh(rng, 1.5, SR, 1200.0, 3600.0, 1.0, 0.35), 0, 0.4)
    for _ in range(170):
        at = rng.uniform(0.0, 1.3)
        g = noise_burst(rng, 0.03, SR, rng.uniform(4000, 8000), 1500.0, 0.001, rng.uniform(0.004, 0.012))
        mix_into(out, g, int(at * SR), 0.5 * math.sin(math.pi * at / 1.3) * rng.uniform(0.3, 1.0))
    return fade_edges(normalize(out, 0.6), SR)


def _clap(rng):
    bp = Biquad('bp', rng.uniform(950.0, 1700.0), 1.4, SR)
    n = int(0.045 * SR)
    out = []
    for i in range(n):
        t = i / SR
        out.append(bp.run(rng.uniform(-1, 1)) * env_ad(t, 0.0004, rng.uniform(0.008, 0.014)))
    return out


def sfx_applause(rng):
    """Palmas espaçadas que crescem até uma arquibancada inteira aplaudindo (estéreo, 3,6 s; o
    diretor corta quando a brasa cai na pira)."""
    dur = 3.6
    L = blank(dur)
    R = blank(dur)
    # primeiro, umas poucas palmas espaçadas (uma pessoa aqui, outra ali)
    t = 0.0
    gap = 0.42
    while t < 1.2:
        pan = rng.uniform(-0.8, 0.8)
        c = _clap(rng)
        mix_into(L, c, int(t * SR), 0.6 * (1.0 - pan))
        mix_into(R, c, int(t * SR), 0.6 * (1.0 + pan))
        t += gap * rng.uniform(0.7, 1.3)
        gap *= 0.82
    # depois a arquibancada: densidade sobe e fica
    for _ in range(1400):
        at = rng.uniform(0.6, dur)
        u = min(1.0, (at - 0.6) / 1.3)
        if rng.random() > u * u:
            continue
        pan = rng.uniform(-1, 1)
        c = _clap(rng)
        g = 0.28 * rng.uniform(0.4, 1.0)
        mix_into(L, c, int(at * SR), g * (1.0 - pan))
        mix_into(R, c, int(at * SR), g * (1.0 + pan))
    L = reverb(L, SR, 1.7, 0.4, 0.32)
    R = reverb(R, SR, 1.8, 0.4, 0.32)
    peak = max(max(abs(v) for v in L), max(abs(v) for v in R))
    k = 0.8 / peak
    inter = []
    for i in range(len(L)):
        inter.append(L[i] * k)
        inter.append(R[i] * k)
    return inter, 2


def sfx_ember_drop(rng):
    """A brasa cai no fundo da taça de bronze: um tim e um chiado."""
    out = blank(1.2)
    mix_into(out, chime(SR, 1980.0, 1.1, 1.0, 0.32, 1.2), 0, 0.7)
    mix_into(out, chime(SR, 990.0, 1.1, 1.0, 0.5, 0.8), 0, 0.35)
    mix_into(out, crackle(rng, 0.6, 60, 0.5), int(0.02 * SR), 1.0)
    return fade_edges(normalize(reverb(out, SR, 1.2, 0.4, 0.25), 0.6), SR)


def sfx_flame_catch(rng):
    """A chama pega: um sopro grave que acende e cresce."""
    out = blank(1.3)
    mix_into(out, roar(rng, 1.2, 420.0, lambda t: min(1.0, t / 0.25) * math.exp(-max(0.0, t - 0.3) / 0.6)), 0, 1.0)
    mix_into(out, whoosh(rng, 0.7, SR, 200.0, 1400.0, 0.9, 0.45), 0, 0.6)
    mix_into(out, crackle(rng, 1.1, 30, 0.6), int(0.15 * SR), 1.0)
    return fade_edges(normalize(out, 0.8), SR)


def sfx_tail_fire(rng):
    """A cauda de fogo desce a escadaria: oito lufadas em cascata e o ronco que fica."""
    out = blank(1.6)
    for k in range(8):
        at = 0.075 * k
        mix_into(out, roar(rng, 0.3, 700.0 - 40.0 * k, lambda t: env_ad(t, 0.015, 0.09)), int(at * SR), 0.9)
    mix_into(out, roar(rng, 1.5, 380.0, lambda t: min(1.0, t / 0.4) * math.exp(-max(0.0, t - 0.6) / 0.5)), 0, 0.6)
    mix_into(out, crackle(rng, 1.4, 45, 0.5), 0, 1.0)
    return fade_edges(normalize(out, 0.75), SR)


def sfx_moltres_song(rng):
    """O canto do Moltres: uma nota longa e alta, de ave grande, que volta em eco das montanhas
    (três ecos cada vez mais escuros e distantes)."""
    dur = 1.9

    def pitch(t):
        u = t / dur
        rise = 560.0 + 260.0 * min(1.0, u / 0.12) + 50.0 * math.sin(math.pi * min(1.0, u * 1.4))
        fall = -180.0 * max(0.0, (u - 0.78) / 0.22) ** 1.5
        return (rise + fall) * (1.0 + 0.018 * math.sin(TAU * 5.8 * t) * min(1.0, t / 0.4))

    def f2(t):
        return 1900.0 - 500.0 * min(1.0, t / dur)

    def amp(t):
        u = t / dur
        return min(1.0, t / 0.06) * (0.85 + 0.15 * math.sin(TAU * 2.0 * t)) * (1.0 - max(0.0, u - 0.82) / 0.18) ** 1.2

    call = M.voice(rng, dur, pitch, f2, amp, f1=760.0, breath=0.09)
    # aspereza de ave grande: um pouco de saturação
    call = [math.tanh(s * 2.2) for s in call]
    total = blank(dur + 3.4)
    mix_into(total, call, 0, 1.0)
    for delay, g, cut in ((0.62, 0.42, 2600.0), (1.31, 0.25, 1500.0), (2.05, 0.13, 900.0)):
        lp = OnePole(cut, SR)
        echo = [lp.lp(s) for s in call]
        mix_into(total, echo, int(delay * SR), g)
    total = reverb(total, SR, 1.9, 0.5, 0.28)
    return fade_edges(normalize(total, 0.85), SR, 0.004, 0.4)


def sfx_eruption(rng):
    """A pira vira vulcão (2,9 s): ronco grave que cresce, tremor, fogo rugindo, pedaços caindo e
    estalando; o diretor corta na antecipação."""
    dur = 3.1
    out = blank(dur)
    rumble = []
    lo = OnePole(90.0, SR)
    lo2 = OnePole(45.0, SR)
    for i in range(int(dur * SR)):
        t = i / SR
        u = t / dur
        x = rng.uniform(-1, 1)
        trem = 0.7 + 0.3 * math.sin(TAU * 7.0 * t + 2.0 * math.sin(TAU * 1.3 * t))
        rumble.append((lo.lp(x) * 6.0 + lo2.lp(x) * 5.0) * (0.15 + 0.85 * u ** 1.4) * trem)
    mix_into(out, rumble, 0, 1.0)
    mix_into(out, roar(rng, dur, 520.0, lambda t: 0.1 + 0.9 * (t / dur) ** 1.6), 0, 0.8)
    mix_into(out, whoosh(rng, dur, SR, 180.0, 1600.0, 0.7, 0.98), 0, 0.5)
    mix_into(out, crackle(rng, dur, 70, 0.6), 0, 1.0)
    for _ in range(26):
        at = rng.uniform(0.9, dur - 0.2)
        mix_into(out, thump(0.15, rng.uniform(160.0, 260.0), 90.0, 0.04), int(at * SR), 0.25 * (at / dur))
        mix_into(out, crackle(rng, 0.2, 60, 0.5), int(at * SR), 1.0)
    return fade_edges(normalize(out, 0.9), SR, 0.05, 0.05)


def sfx_erupt_pulse(rng):
    """Um pulso da erupção: estrondo grave, lufada de fogo e pedras estalando."""
    out = blank(1.4)
    mix_into(out, thump(0.9, 75.0, 32.0, 0.3), 0, 1.0)
    mix_into(out, roar(rng, 1.0, 480.0, lambda t: env_ad(t, 0.01, 0.3)), 0, 0.8)
    mix_into(out, whoosh(rng, 0.7, SR, 300.0, 2000.0, 0.9, 0.15), 0, 0.5)
    mix_into(out, crackle(rng, 1.0, 80, 0.5), int(0.02 * SR), 1.0)
    return fade_edges(normalize(reverb(out, SR, 1.5, 0.45, 0.22), 0.9), SR)


def sfx_bomb_land(rng):
    """Uma bomba incandescente cai na pedra: baque seco, estilhaço e chiado."""
    out = blank(0.8)
    mix_into(out, thump(0.25, 190.0, 70.0, 0.06), 0, 1.0)
    mix_into(out, noise_burst(rng, 0.06, SR, 5000.0, 600.0, 0.0005, 0.02), 0, 0.7)
    mix_into(out, crackle(rng, 0.7, 60, 0.6), int(0.01 * SR), 1.0)
    return fade_edges(normalize(out, 0.7), SR)


def sfx_suck(rng):
    """Antecipação: o fogo é sugado para dentro (um inspirar que sobe e para de uma vez)."""
    dur = 0.55
    out = blank(dur)
    w = whoosh(rng, 0.5, SR, 500.0, 3600.0, 1.1, 0.97)
    mix_into(out, w, 0, 1.0)
    mix_into(out, roar(rng, 0.5, 700.0, lambda t: (t / 0.5) ** 2), 0, 0.5)
    n = len(out)
    cut = int(0.5 * SR)
    for i in range(cut, n):
        out[i] = 0.0
    for i in range(int(0.008 * SR)):
        out[cut - 1 - i] *= i / (0.008 * SR)
    return normalize(out, 0.75)


def sfx_wing_burst(rng):
    """As asas se abrem com força: estrondo grave, o fogo rasgado para os lados, a onda de choque."""
    out = blank(2.4)
    mix_into(out, thump(1.2, 95.0, 30.0, 0.42), 0, 1.0)
    mix_into(out, noise_burst(rng, 0.08, SR, 3000.0, 200.0, 0.0005, 0.03), 0, 0.9)
    mix_into(out, roar(rng, 1.8, 420.0, lambda t: env_ad(t, 0.01, 0.45)), 0, 1.0)
    mix_into(out, whoosh(rng, 1.1, SR, 2600.0, 300.0, 0.8, 0.08), 0, 0.9)
    mix_into(out, whoosh(rng, 0.9, SR, 1800.0, 500.0, 1.2, 0.1), int(0.03 * SR), 0.6)
    mix_into(out, crackle(rng, 1.6, 90, 0.6), 0, 1.0)
    return fade_edges(normalize(reverb(out, SR, 1.7, 0.45, 0.24), 0.95), SR)


def sfx_ash_sweep(rng):
    """Duas frentes de cinza varrem o piso; o mosaico aparece com um brilho de pedras lavadas."""
    out = blank(1.9)
    mix_into(out, whoosh(rng, 1.1, SR, 3000.0, 700.0, 0.9, 0.3), 0, 0.9)
    for _ in range(220):
        at = rng.uniform(0.0, 1.0)
        g = noise_burst(rng, 0.02, SR, rng.uniform(3000, 7000), 1500.0, 0.0008, 0.004)
        mix_into(out, g, int(at * SR), 0.25 * rng.uniform(0.3, 1.0))
    # brilho das pedras: notas soltas de uma escala pentatônica (ré)
    scale = [1174.7, 1318.5, 1480.0, 1760.0, 1975.5, 2349.3]
    for k in range(9):
        at = 0.25 + 0.11 * k + rng.uniform(-0.03, 0.03)
        mix_into(out, chime(SR, rng.choice(scale), 0.9, 0.18, 0.4, 0.8), int(at * SR), 1.0)
    return fade_edges(normalize(reverb(out, SR, 1.4, 0.4, 0.25), 0.7), SR)


def sfx_dive(rng):
    """O mergulho: ar que desce de tom e cresce."""
    out = blank(0.9)
    mix_into(out, whoosh(rng, 0.85, SR, 2400.0, 450.0, 1.1, 0.8), 0, 1.0)
    mix_into(out, roar(rng, 0.85, 500.0, lambda t: (t / 0.85) ** 2), 0, 0.5)
    return fade_edges(normalize(out, 0.75), SR)


def sfx_flyby(rng):
    """O voo rasante: o fogo passa rugindo (sobe e desce de tom, como um carro passando)."""
    dur = 1.5
    bp = Biquad('bp', 600.0, 0.9, SR)
    lo = OnePole(500.0, SR)
    out = []
    for i in range(int(dur * SR)):
        t = i / SR
        u = t / dur
        if i % 32 == 0:
            f = 700.0 + 900.0 * math.exp(-((u - 0.32) / 0.14) ** 2) - 260.0 * max(0.0, u - 0.32)
            bp.set(f)
        a = math.exp(-((u - 0.32) / 0.2) ** 2)
        x = rng.uniform(-1, 1)
        out.append((bp.run(x) * 1.2 + lo.lp(x) * 1.5) * a)
    mix_into(out, crackle(rng, dur, 60, 0.5), 0, 1.0)
    return fade_edges(normalize(out, 0.9), SR)


def sfx_relight(rng):
    """O pavio volta a acender: uma lufada pequena e o crepitar."""
    out = blank(0.9)
    mix_into(out, roar(rng, 0.6, 650.0, lambda t: env_ad(t, 0.02, 0.18)), 0, 0.9)
    mix_into(out, whoosh(rng, 0.4, SR, 400.0, 2200.0, 1.1, 0.4), 0, 0.5)
    mix_into(out, crackle(rng, 0.8, 50, 0.6), int(0.05 * SR), 1.0)
    return fade_edges(normalize(out, 0.7), SR)


def sfx_torch_crackle(rng):
    """O crepitar da tocha (e, mais grave, da pira): 3 s em loop."""
    dur = 3.25
    out = crackle(rng, dur, 26, 0.9, 1800.0, 6000.0)
    r = roar(rng, dur, 260.0)
    for i in range(len(out)):
        out[i] += r[i] * 0.12
    return normalize(loop_seam(out), 0.5)


# ------------------------------------------------------------------ música: ré menor cerimonial

BPM = 96.0
BEAT = 60.0 / BPM
BAR = BEAT * 4

CHORDS = [
    ['D2', 'D3', 'F3', 'A3'], ['Bb1', 'Bb2', 'D3', 'F3'], ['C2', 'C3', 'E3', 'G3'], ['D2', 'D3', 'F3', 'A3'],
    ['D2', 'D3', 'F3', 'A3'], ['Bb1', 'Bb2', 'D3', 'F3'], ['G1', 'G2', 'Bb2', 'D3'], ['A1', 'A2', 'C#3', 'E3'],
    ['Bb1', 'Bb2', 'D3', 'F3'], ['C2', 'C3', 'E3', 'G3'], ['D2', 'D3', 'F3', 'A3'], ['F1', 'F2', 'A2', 'C3'],
    ['G1', 'G2', 'Bb2', 'D3'], ['Bb1', 'Bb2', 'D3', 'F3'], ['A1', 'A2', 'C#3', 'E3'], ['A1', 'A2', 'C#3', 'E3'],
]

# Melodia original dos metais (nota, início em tempos, duração em tempos), por compasso.
MELODY = [
    [('A4', 0, 1.5), ('D5', 1.5, 0.5), ('F5', 2, 1), ('A5', 3, 1)],
    [('Bb5', 0, 2), ('A5', 2, 1), ('F5', 3, 1)],
    [('G5', 0, 1.5), ('E5', 1.5, 0.5), ('C5', 2, 1), ('E5', 3, 1)],
    [('D5', 0, 3)],
    [('A4', 0, 1.5), ('D5', 1.5, 0.5), ('F5', 2, 1), ('A5', 3, 1)],
    [('D6', 0, 2), ('C6', 2, 1), ('Bb5', 3, 1)],
    [('Bb5', 0, 1.5), ('A5', 1.5, 0.5), ('G5', 2, 1), ('Bb5', 3, 1)],
    [('A5', 0, 3.5)],
    [('F5', 0, 1), ('Bb5', 1, 1), ('D6', 2, 2)],
    [('E6', 0, 1), ('D6', 1, 0.5), ('C6', 1.5, 0.5), ('G5', 2, 2)],
    [('A5', 0, 1.5), ('D6', 1.5, 0.5), ('F6', 2, 2)],
    [('E6', 0, 1), ('C6', 1, 1), ('A5', 2, 2)],
    [('G5', 0, 1), ('Bb5', 1, 1), ('D6', 1.99, 1), ('G6', 3, 1)],
    [('F6', 0, 2), ('D6', 2, 1), ('Bb5', 3, 1)],
    [('C#6', 0, 1.5), ('E6', 1.5, 0.5), ('A5', 2, 2)],
    [('A5', 0, 2), ('E5', 2, 1), ('C#5', 3, 1)],
]

INTRO = [('D4', 0, 1), ('A4', 1, 1), ('D5', 2, 2), ('F5', 4, 1.5), ('E5', 5.5, 0.5), ('D5', 6, 2)]


def inst_brass(f, dur, rng, bright=1.0):
    """Metal sintetizado: três serras desafinadas, filtro que abre no ataque (o "blat") e assenta."""
    n = int((dur + 0.25) * MSR)
    a = M.osc(M.SAW, f * 1.004, n, MSR, rng.random(), 0.004, 5.0)
    b = M.osc(M.SAW, f * 0.996, n, MSR, rng.random(), 0.004, 5.3)
    c = M.osc(M.SAW, f * 0.5, n, MSR, rng.random())
    f1 = OnePole(f * 3.0, MSR)
    f2 = OnePole(f * 3.0, MSR)
    out = [0.0] * n
    for i in range(n):
        t = i / MSR
        if i % 48 == 0:
            cut = f * (2.2 + (5.5 * bright) * math.exp(-t / 0.09) + 1.6 * bright)
            f1.set(min(cut, MSR * 0.4), MSR)
            f2.set(min(cut, MSR * 0.4), MSR)
        e = min(1.0, t / 0.035) if t < dur else math.exp(-(t - dur) / 0.07)
        out[i] = f2.lp(f1.lp((a[i] + b[i]) * 0.5 + c[i] * 0.15)) * e
    return out


def drum_timpani(rng, f):
    n = int(1.3 * MSR)
    out = []
    ph = 0.0
    lo = OnePole(600.0, MSR)
    for i in range(n):
        t = i / MSR
        ph += TAU * f * (1.0 + 0.06 * math.exp(-t * 20.0)) / MSR
        s = math.sin(ph) + 0.35 * math.sin(ph * 1.5) * math.exp(-t * 6.0)
        s += lo.lp(rng.uniform(-1, 1)) * math.exp(-t * 40.0) * 2.0
        out.append(s * env_ad(t, 0.003, 0.55))
    return out


def drum_taiko(rng):
    n = int(0.9 * MSR)
    out = []
    ph = 0.0
    lo = OnePole(300.0, MSR)
    for i in range(n):
        t = i / MSR
        ph += TAU * (48.0 + 70.0 * math.exp(-t * 22.0)) / MSR
        out.append((math.sin(ph) + lo.lp(rng.uniform(-1, 1)) * 1.4 * math.exp(-t * 25.0)) * env_ad(t, 0.002, 0.28))
    return out


def cymbal_swell(rng, dur):
    hp = OnePole(5000.0, MSR)
    out = []
    for i in range(int(dur * MSR)):
        t = i / MSR
        out.append(hp.hp(rng.uniform(-1, 1)) * (t / dur) ** 2.2)
    return out


def render_loop(track, t0):
    """Os 16 compassos a partir de t0. Cada volta usa a mesma sequência aleatória: as duas voltas são
    idênticas e a cauda de uma casa com o começo da outra."""
    rng = random.Random(SEED + 7)
    taiko = drum_taiko(rng)
    snare = M.drum_snare(rng)
    for b in range(16):
        bt = t0 + b * BAR
        ch = CHORDS[b]
        part_b = b >= 8
        root = M.hz(ch[0])
        # cordas graves em ostinato de colcheias (o pulso da cerimônia)
        for s in range(8):
            f = root * (2.0 if s in (3, 6) else 1.0) * 2.0
            track.put(M.inst_stacc(f, BEAT * 0.32, rng), bt + s * BEAT * 0.5, 0.12 if s % 2 == 0 else 0.08, -0.3)
        # pad de cordas (acorde)
        for k, nm in enumerate(ch[1:]):
            track.put(M.inst_pad(M.hz(nm) * 2.0, BAR * 0.98, rng), bt, 0.05 if not part_b else 0.065, -0.5 + 0.5 * k)
        # tímpanos: tônica e quinta; o bumbo grande no tempo 1
        track.put(drum_timpani(rng, root * 2.0), bt, 0.32, -0.15)
        track.put(drum_timpani(rng, root * 3.0), bt + 2 * BEAT, 0.22, 0.15)
        track.put(taiko, bt, 0.42, 0.0)
        if part_b:
            # caixa de marcha e trompas na harmonia
            for beat in (1, 2.5, 3, 3.5):
                track.put(snare, bt + beat * BEAT, 0.12, 0.2)
            track.put(taiko, bt + 2.5 * BEAT, 0.3, 0.0)
            track.put(inst_brass(M.hz(ch[2]) * 2.0, BAR * 0.9, rng, 0.5), bt, 0.06, -0.35)
            track.put(inst_brass(M.hz(ch[3]) * 2.0, BAR * 0.9, rng, 0.5), bt, 0.06, 0.35)
        # melodia nos metais (uma oitava de reforço grave na parte B)
        for (nm, beat, dur) in MELODY[b]:
            f = M.hz(nm)
            track.put(inst_brass(f, dur * BEAT * 0.94, rng), bt + beat * BEAT, 0.15, 0.08)
            if part_b:
                track.put(inst_brass(f * 0.5, dur * BEAT * 0.94, rng, 0.7), bt + beat * BEAT, 0.08, -0.1)
        # viradas: rufo de caixa e prato que cresce no fim de cada metade
        if b in (7, 15):
            for k in range(16):
                track.put(snare, bt + (2 + k * 0.125) * BEAT, 0.04 + 0.1 * k / 15.0, 0.1)
            track.put(cymbal_swell(rng, BEAT * 2.0), bt + 2 * BEAT, 0.2, 0.0)


def music(rng):
    intro_bars = 2
    intro_len = intro_bars * BAR
    loop_len = 16 * BAR
    n = int((intro_len + 2 * loop_len + 3.0) * MSR)
    tr = M.Track(n)
    # introdução: rufo de tímpano que cresce e a chamada dos metais
    for k in range(24):
        tr.put(drum_timpani(rng, M.hz('D3')), k * BEAT * 0.25, 0.05 + 0.12 * k / 23.0, -0.1)
    for (nm, beat, dur) in INTRO:
        tr.put(inst_brass(M.hz(nm), dur * BEAT * 0.94, rng), beat * BEAT, 0.16, 0.05)
        tr.put(inst_brass(M.hz(nm) * 0.5, dur * BEAT * 0.94, rng, 0.6), beat * BEAT, 0.08, -0.1)
    tr.put(cymbal_swell(rng, BAR), BAR, 0.22, 0.0)
    render_loop(tr, intro_len)
    render_loop(tr, intro_len + loop_len)
    L = reverb(tr.l, MSR, 1.35, 0.4, 0.24)
    R = reverb(tr.r, MSR, 1.41, 0.4, 0.24)
    ai = int(intro_len * MSR)
    b0 = int((intro_len + loop_len) * MSR)
    b1 = int((intro_len + 2 * loop_len) * MSR)
    outl = L[0:ai] + L[b0:b1]
    outr = R[0:ai] + R[b0:b1]
    peak = max(max(abs(v) for v in outl), max(abs(v) for v in outr))
    k = 0.88 / peak
    inter = []
    for i in range(len(outl)):
        inter.append(M.soft(outl[i] * k * 1.1) / M.soft(1.1) * 0.95)
        inter.append(M.soft(outr[i] * k * 1.1) / M.soft(1.1) * 0.95)
    return inter, ai, ai + (b1 - b0)


EFFECTS = {
    'wind': sfx_wind, 'gust': sfx_gust, 'flag_snap': sfx_flag_snap, 'flag_flap': sfx_flag_flap,
    'ring_clink': sfx_ring_clink, 'ember_pluck': sfx_ember_pluck, 'ember_bounce': sfx_ember_bounce,
    'ember_run': sfx_ember_run, 'leaves': sfx_leaves, 'applause': sfx_applause, 'ember_drop': sfx_ember_drop,
    'flame_catch': sfx_flame_catch, 'eruption': sfx_eruption, 'erupt_pulse': sfx_erupt_pulse,
    'bomb_land': sfx_bomb_land, 'suck': sfx_suck,
    'tail_fire': sfx_tail_fire, 'moltres_song': sfx_moltres_song, 'wing_burst': sfx_wing_burst,
    'ash_sweep': sfx_ash_sweep, 'dive': sfx_dive, 'flyby': sfx_flyby,
    'relight': sfx_relight, 'torch_crackle': sfx_torch_crackle,
}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--out', default=os.path.join(os.path.dirname(__file__), '..', 'assets', 'audio', 'moltres'))
    ap.add_argument('--only', default='')
    args = ap.parse_args()
    os.makedirs(args.out, exist_ok=True)
    only = set(x for x in args.only.split(',') if x)
    for k, (name, fn) in enumerate(sorted(EFFECTS.items())):
        if only and name not in only:
            continue
        rng = random.Random(SEED * 1000 + k)
        res = fn(rng)
        channels = 1
        if isinstance(res, tuple):
            res, channels = res
        M.write_wav(os.path.join(args.out, name + '.wav'), res, SR, channels)
        print('%-14s %.2f s' % (name, len(res) / channels / SR))
        sys.stdout.flush()
    if not only or 'moltres_theme' in only:
        rng = random.Random(SEED)
        inter, begin, end = music(rng)
        M.write_wav(os.path.join(args.out, 'moltres_theme.wav'), inter, MSR, 2)
        meta = {
            '_fonte': 'tools/gen_moltres_audio.py (síntese própria, seed %d)' % SEED,
            'rate': MSR, 'bpm': BPM, 'loop_begin': begin, 'loop_end': end,
            'intro_s': round(begin / MSR, 4), 'loop_s': round((end - begin) / MSR, 4),
        }
        with open(os.path.join(args.out, 'moltres_theme.json'), 'w', encoding='utf-8') as f:
            json.dump(meta, f, ensure_ascii=False, indent=1)
        print('moltres_theme  %.2f s (loop %d..%d)' % (len(inter) / 2 / MSR, begin, end))


if __name__ == '__main__':
    main()
