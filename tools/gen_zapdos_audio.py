#!/usr/bin/env python3
"""Sons e música da entrada do Zapdos, "A Carga do Raio" (docs/plans/2026-12-11-correcoes-2.md, item 4).

Síntese própria, só com a biblioteca padrão do Python, com seed fixa (145): rodar de novo gera os mesmos
arquivos, byte a byte. Reaproveita as peças de síntese de tools/gen_mew_audio.py e tools/gen_moltres_audio.py
(filtros, reverb, ruídos, osciladores, tambores). Nada é amostrado nem copiado: a música é composição deste
arquivo (mi menor, baixo em semicolcheias, arpejo de onda quadrada e caixa seca), sem melodia de Pokémon.

Uso:
    python3 tools/gen_zapdos_audio.py [--out assets/audio/zapdos] [--only nome,nome]

Saída: WAV PCM 16 bits. Efeitos mono 44,1 kHz; música estéreo 32 kHz com introdução + trecho em loop
(zapdos_theme.json guarda o quadro onde o loop começa e termina). O loop é a segunda volta de uma
renderização dupla (a emenda não tem degrau).
"""

import argparse
import json
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gen_mew_audio as M  # noqa: E402  (peças de síntese compartilhadas)
import gen_moltres_audio as F  # noqa: E402  (trovão grave, estalos, emenda de loop)

SEED = 145
SR = M.SR
MSR = M.MSR
TAU = M.TAU
OnePole, Biquad = M.OnePole, M.Biquad
noise_burst, whoosh, env_ad = M.noise_burst, M.whoosh, M.env_ad
mix_into, normalize, fade_edges, reverb = M.mix_into, M.normalize, M.fade_edges, M.reverb
blank, loop_seam, crackle, thump = F.blank, F.loop_seam, F.crackle, F.thump


def buzz(dur, f_of, amp_of, bright=3000.0):
    """Zumbido elétrico: serra com o tom dado por f_of(t), passa-baixa em `bright`."""
    lo = OnePole(bright, SR)
    out = []
    ph = 0.0
    for i in range(int(dur * SR)):
        t = i / SR
        ph = (ph + f_of(t) / SR) % 1.0
        out.append(lo.lp(ph * 2.0 - 1.0) * amp_of(t))
    return out


def rumble(rng, dur, cutoff, swell):
    """Ronco de trovão: ruído grave com ondulações lentas (swell(t) dá o envelope)."""
    lo = OnePole(cutoff, SR)
    lo2 = OnePole(cutoff * 0.45, SR)
    out = []
    for i in range(int(dur * SR)):
        t = i / SR
        x = rng.uniform(-1, 1)
        out.append((lo.lp(x) * 2.6 + lo2.lp(x) * 2.2) * swell(t))
    return out


def crack(rng, dur=0.12, lp=9000.0, hp=900.0, d=0.03):
    return noise_burst(rng, dur, SR, lp, hp, 0.0004, d)


def clang(freqs, dur, decay):
    """Metal: senos inarmônicos que decaem rápido."""
    out = []
    for i in range(int(dur * SR)):
        t = i / SR
        s = 0.0
        for k, f in enumerate(freqs):
            s += math.sin(TAU * f * t) * math.exp(-t / (decay * (1.0 - 0.15 * k))) / (1 + k * 0.6)
        out.append(s)
    return out


def echo(buf, delay_s, taps, decay):
    out = buf + [0.0] * int(delay_s * taps * SR)
    for k in range(1, taps + 1):
        mix_into(out, buf, int(delay_s * k * SR), decay ** k)
    return out


# ------------------------------------------------------------------ efeitos

def sfx_rain(rng):
    """Chuva fina, 6 s em loop: chiado agudo e gotas curtas."""
    dur = 6.25
    hp = OnePole(1400.0, SR)
    lp = OnePole(7000.0, SR)
    out = []
    for i in range(int(dur * SR)):
        x = rng.uniform(-1, 1)
        out.append(hp.hp(lp.lp(x)) * 0.5)
    for _ in range(int(dur * 70)):
        at = rng.uniform(0, dur - 0.02)
        mix_into(out, noise_burst(rng, 0.012, SR, rng.uniform(3000, 8000), 1500.0, 0.0003, 0.003), int(at * SR), rng.uniform(0.2, 0.7))
    return normalize(loop_seam(out), 0.5)


def sfx_hum(rng):
    """Zumbido da usina, 4 s em loop: 55 Hz com harmônicos e um batimento lento (ciclos inteiros)."""
    dur = 4.0
    out = []
    lo = OnePole(600.0, SR)
    for i in range(int(dur * SR)):
        t = i / SR
        s = math.sin(TAU * 55.0 * t) + 0.5 * math.sin(TAU * 110.0 * t) + 0.35 * math.sin(TAU * 165.25 * t)
        s += 0.18 * (((55.0 * 4.0 * t) % 1.0) * 2.0 - 1.0)
        out.append(lo.lp(s) * (0.85 + 0.15 * math.sin(TAU * 0.5 * t)))
    return normalize(out, 0.7)


def sfx_thunder_far(rng):
    out = rumble(rng, 3.2, 160.0, lambda t: env_ad(t, 0.35, 0.9) * (0.7 + 0.3 * math.sin(TAU * 1.3 * t)))
    return fade_edges(normalize(out, 0.75), SR, 0.05, 0.4)


def sfx_step_metal(rng):
    out = blank(0.3)
    mix_into(out, clang([620.0, 1330.0, 2110.0, 3170.0], 0.3, 0.05), 0, 0.45)
    mix_into(out, thump(0.12, 160.0, 70.0, 0.04), 0, 0.6)
    mix_into(out, crack(rng, 0.03, 5000.0, 1200.0, 0.006), 0, 0.5)
    return fade_edges(normalize(out, 0.75), SR)


def sfx_alarm_buzz(rng):
    out = blank(0.4)
    mix_into(out, crack(rng, 0.02, 4000.0, 800.0, 0.004), 0, 0.8)
    mix_into(out, buzz(0.3, lambda t: 120.0, lambda t: env_ad(t, 0.01, 0.15), 1400.0), int(0.02 * SR), 0.6)
    return fade_edges(normalize(out, 0.7), SR)


def sfx_strike(rng):
    """O relâmpago no pára-raios: estalo seco e chiado de faíscas."""
    out = blank(1.1)
    mix_into(out, crack(rng, 0.2, 12000.0, 1500.0, 0.05), 0, 1.0)
    mix_into(out, crack(rng, 0.1, 9000.0, 600.0, 0.02), int(0.03 * SR), 0.7)
    mix_into(out, crackle(rng, 0.9, 60.0, 0.6, 2500.0, 9000.0), int(0.05 * SR), 0.5)
    mix_into(out, thump(0.4, 90.0, 40.0, 0.15), 0, 0.5)
    return fade_edges(normalize(out, 0.9), SR)


def sfx_thunder(rng):
    out = blank(3.6)
    mix_into(out, crack(rng, 0.3, 4000.0, 300.0, 0.12), 0, 0.6)
    mix_into(out, rumble(rng, 3.5, 220.0, lambda t: env_ad(t, 0.08, 1.0) * (0.75 + 0.25 * math.sin(TAU * 2.1 * t + 0.5))), 0, 1.0)
    return fade_edges(normalize(out, 0.9), SR, 0.002, 0.5)


def sfx_charge_run(rng):
    """A carga correndo pela fiação: zumbido que sobe de tom e estala."""
    out = buzz(0.7, lambda t: 180.0 + 500.0 * t, lambda t: env_ad(t, 0.02, 0.3) * (0.6 + 0.4 * math.sin(TAU * 30.0 * t)), 2600.0)
    mix_into(out, crackle(rng, 0.6, 40.0, 0.7, 2000.0, 7000.0), 0, 0.6)
    return fade_edges(normalize(out, 0.75), SR)


def sfx_arc_snap(rng):
    out = blank(0.3)
    mix_into(out, crack(rng, 0.08, 10000.0, 2000.0, 0.012), 0, 1.0)
    mix_into(out, buzz(0.12, lambda t: 240.0 - 600.0 * t, lambda t: env_ad(t, 0.002, 0.04), 5000.0), 0, 0.5)
    return fade_edges(normalize(out, 0.85), SR)


def sfx_lamp_on(rng):
    out = blank(0.3)
    mix_into(out, thump(0.1, 220.0, 120.0, 0.03), 0, 0.6)
    mix_into(out, crack(rng, 0.02, 3000.0, 500.0, 0.004), 0, 0.6)
    mix_into(out, buzz(0.25, lambda t: 100.0, lambda t: env_ad(t, 0.03, 0.1), 900.0), int(0.02 * SR), 0.35)
    return fade_edges(normalize(out, 0.6), SR)


def sfx_emblem(rng):
    """O emblema se desenha: estalos densos que sobem e um zumbido largo."""
    out = buzz(1.2, lambda t: 110.0 + 220.0 * t, lambda t: env_ad(t, 0.3, 0.5), 1800.0)
    mix_into(out, crackle(rng, 1.1, 90.0, 0.8, 2500.0, 9000.0), 0, 0.7)
    return fade_edges(normalize(out, 0.75), SR, 0.01, 0.2)


def sfx_orb_charge(rng):
    """A esfera acende: um chiado agudo que sobe e treme."""
    out = []
    ph = 0.0
    for i in range(int(2.3 * SR)):
        t = i / SR
        f = 300.0 + 1100.0 * (t / 2.3) ** 1.6
        ph += TAU * f / SR
        out.append(math.sin(ph) * (0.6 + 0.4 * math.sin(TAU * 11.0 * t)) * min(1.0, t / 0.4))
    mix_into(out, crackle(rng, 2.2, 25.0, 0.5, 3000.0, 9000.0), 0, 0.4)
    return fade_edges(normalize(out, 0.55), SR, 0.01, 0.05)


def sfx_static(rng):
    """Estática no corpo do parceiro, 2 s em loop."""
    out = crackle(rng, 2.25, 70.0, 1.0, 2500.0, 9000.0)
    return normalize(loop_seam(out), 0.5)


def sfx_power_down(rng):
    """Tudo é sugado: um chiado que despenca e corta."""
    out = []
    ph = 0.0
    for i in range(int(0.55 * SR)):
        t = i / SR
        f = 60.0 + 900.0 * math.exp(-t * 7.0)
        ph = (ph + f / SR) % 1.0
        out.append((ph * 2.0 - 1.0) * (1.0 if t < 0.5 else (0.55 - t) / 0.05))
    lo = OnePole(2200.0, SR)
    out = [lo.lp(s) for s in out]
    return fade_edges(normalize(out, 0.8), SR, 0.002, 0.004)


def sfx_thread(rng):
    out = []
    for i in range(int(0.75 * SR)):
        t = i / SR
        out.append((math.sin(TAU * 2400.0 * t) * 0.6 + math.sin(TAU * 3610.0 * t) * 0.3) * min(1.0, t / 0.2) * (0.7 + 0.3 * math.sin(TAU * 17.0 * t)))
    return fade_edges(normalize(out, 0.4), SR, 0.01, 0.05)


def sfx_mega_strike(rng):
    """A descarga colossal no altar: estalo enorme, baque grave e chiado longo."""
    out = blank(2.6)
    mix_into(out, crack(rng, 0.35, 14000.0, 800.0, 0.09), 0, 1.0)
    mix_into(out, crack(rng, 0.2, 8000.0, 200.0, 0.05), int(0.015 * SR), 0.9)
    mix_into(out, thump(1.2, 120.0, 38.0, 0.45), 0, 1.0)
    mix_into(out, crackle(rng, 2.2, 50.0, 0.5, 2000.0, 9000.0), int(0.1 * SR), 0.45)
    mix_into(out, rumble(rng, 2.4, 180.0, lambda t: env_ad(t, 0.02, 0.7)), 0, 0.6)
    return fade_edges(normalize(out, 0.95), SR, 0.0005, 0.3)


def sfx_shock_debris(rng):
    out = blank(1.3)
    for _ in range(60):
        at = rng.uniform(0.05, 1.1) ** 1.5
        g = noise_burst(rng, 0.03, SR, rng.uniform(1200, 4000), 200.0, 0.0005, rng.uniform(0.005, 0.015))
        mix_into(out, g, int(at * SR), rng.uniform(0.2, 0.7))
    mix_into(out, whoosh(rng, 0.6, SR, 200.0, 1200.0, 0.8, 0.3), 0, 0.5)
    return fade_edges(normalize(out, 0.7), SR)


def sfx_wing_snap(rng):
    out = blank(0.5)
    mix_into(out, crack(rng, 0.1, 12000.0, 1800.0, 0.02), 0, 1.0)
    mix_into(out, crack(rng, 0.1, 12000.0, 1800.0, 0.02), int(0.05 * SR), 0.8)
    mix_into(out, whoosh(rng, 0.35, SR, 400.0, 2500.0, 1.0, 0.4), 0, 0.6)
    mix_into(out, crackle(rng, 0.35, 80.0, 0.6, 3000.0, 9000.0), int(0.03 * SR), 0.5)
    return fade_edges(normalize(out, 0.85), SR)


def sfx_zapdos_cry(rng):
    """O grito: agudo e metálico (serra com modulação em anel), com eco curto."""
    dur = 1.15
    out = []
    ph = 0.0
    lo = OnePole(5200.0, SR)
    for i in range(int(dur * SR)):
        t = i / SR
        if t < 0.18:
            f = 1300.0 + 600.0 * (t / 0.18)
        elif t < 0.75:
            f = 1900.0 - 250.0 * ((t - 0.18) / 0.57) + 40.0 * math.sin(TAU * 9.0 * t)
        else:
            f = 1650.0 - 700.0 * ((t - 0.75) / 0.4)
        ph = (ph + f / SR) % 1.0
        saw = ph * 2.0 - 1.0
        ring = math.sin(TAU * f * 1.41 * t)
        env = min(1.0, t / 0.03) * (1.0 if t < 0.8 else max(0.0, (dur - t) / (dur - 0.8)))
        out.append(lo.lp(saw * 0.6 + saw * ring * 0.5) * env)
    out = echo(out, 0.16, 3, 0.4)
    return fade_edges(normalize(reverb(out, SR, 0.6, 0.4, 0.18), 0.85), SR, 0.002, 0.1)


def sfx_thunder_roll(rng):
    out = rumble(rng, 3.2, 200.0, lambda t: env_ad(t, 0.2, 1.1) * (0.7 + 0.3 * math.sin(TAU * 1.7 * t)))
    return fade_edges(normalize(out, 0.85), SR, 0.03, 0.5)


def sfx_zip(rng):
    out = buzz(0.32, lambda t: 900.0 - 2000.0 * t, lambda t: env_ad(t, 0.005, 0.12), 6000.0)
    mix_into(out, whoosh(rng, 0.3, SR, 800.0, 3000.0, 1.2, 0.5), 0, 0.6)
    return fade_edges(normalize(out, 0.75), SR)


def sfx_flyby(rng):
    out = blank(1.0)
    mix_into(out, whoosh(rng, 0.95, SR, 250.0, 2200.0, 0.9, 0.45), 0, 1.0)
    mix_into(out, buzz(0.9, lambda t: 150.0 + 90.0 * math.exp(-((t - 0.45) / 0.15) ** 2), lambda t: math.exp(-((t - 0.45) / 0.2) ** 2), 1800.0), 0, 0.5)
    return fade_edges(normalize(out, 0.8), SR, 0.02, 0.1)


def sfx_ricochet(rng):
    out = blank(0.8)
    mix_into(out, clang([830.0, 1790.0, 2730.0, 4020.0], 0.8, 0.18), 0, 0.6)
    mix_into(out, crack(rng, 0.08, 10000.0, 1500.0, 0.015), 0, 0.9)
    mix_into(out, crackle(rng, 0.4, 70.0, 0.6, 3000.0, 9000.0), int(0.02 * SR), 0.5)
    return fade_edges(normalize(out, 0.8), SR)


def sfx_settle(rng):
    out = buzz(1.1, lambda t: 110.0, lambda t: env_ad(t, 0.05, 0.45), 900.0)
    mix_into(out, crackle(rng, 0.6, 50.0, 0.5, 2500.0, 8000.0), 0, 0.5)
    return fade_edges(normalize(out, 0.6), SR, 0.005, 0.2)


# ------------------------------------------------------------------ música

BPM = 150.0
BEAT = 60.0 / BPM
BAR = BEAT * 4

# 16 compassos: A (1–8) tenso em mi menor, B (9–16) abre e volta ao si (dominante) no fim.
CHORDS = [
    ['E2', 'B3', 'E4', 'G4'], ['E2', 'B3', 'E4', 'G4'], ['C2', 'G3', 'C4', 'E4'], ['D2', 'A3', 'D4', 'F#4'],
    ['E2', 'B3', 'E4', 'G4'], ['E2', 'B3', 'E4', 'G4'], ['C2', 'G3', 'C4', 'E4'], ['B1', 'F#3', 'B3', 'D#4'],
    ['A1', 'E3', 'A3', 'C4'], ['E2', 'B3', 'E4', 'G4'], ['F2', 'C4', 'F4', 'A4'], ['B1', 'F#3', 'B3', 'D#4'],
    ['A1', 'E3', 'A3', 'C4'], ['C2', 'G3', 'C4', 'E4'], ['D2', 'A3', 'D4', 'F#4'], ['B1', 'F#3', 'B3', 'D#4'],
]

# Melodia própria (nota, início em tempos, duração em tempos): saltos curtos e síncopes, como faíscas.
MELODY = [
    [('E5', 0, 0.75), ('G5', 0.75, 0.75), ('B5', 1.5, 0.5), ('A5', 2, 1.0), ('G5', 3, 0.5), ('F#5', 3.5, 0.5)],
    [('E5', 0, 1.5), ('B4', 1.5, 0.5), ('E5', 2, 0.5), ('F#5', 2.5, 0.5), ('G5', 3, 1.0)],
    [('G5', 0, 0.75), ('E5', 0.75, 0.75), ('C6', 1.5, 0.5), ('B5', 2, 1.0), ('G5', 3, 1.0)],
    [('A5', 0, 0.75), ('F#5', 0.75, 0.75), ('D5', 1.5, 0.5), ('E5', 2, 0.5), ('F#5', 2.5, 0.5), ('A5', 3, 1.0)],
    [('B5', 0, 0.75), ('G5', 0.75, 0.75), ('E5', 1.5, 0.5), ('B5', 2, 0.5), ('C6', 2.5, 0.5), ('B5', 3, 1.0)],
    [('G5', 0, 1.0), ('A5', 1, 0.5), ('G5', 1.5, 0.5), ('E5', 2, 2.0)],
    [('C6', 0, 0.75), ('B5', 0.75, 0.75), ('G5', 1.5, 0.5), ('E5', 2, 1.0), ('G5', 3, 1.0)],
    [('F#5', 0, 1.0), ('D#5', 1, 1.0), ('B4', 2, 1.0), ('D#5', 3, 1.0)],
    [('E5', 0, 0.5), ('A5', 0.5, 0.5), ('C6', 1, 1.0), ('B5', 2, 0.5), ('A5', 2.5, 0.5), ('E5', 3, 1.0)],
    [('G5', 0, 0.5), ('B5', 0.5, 0.5), ('E6', 1, 1.0), ('D6', 2, 0.5), ('B5', 2.5, 0.5), ('G5', 3, 1.0)],
    [('A5', 0, 0.5), ('C6', 0.5, 0.5), ('F6', 1, 1.0), ('E6', 2, 0.5), ('C6', 2.5, 0.5), ('A5', 3, 1.0)],
    [('B5', 0, 0.75), ('A5', 0.75, 0.75), ('F#5', 1.5, 0.5), ('D#5', 2, 2.0)],
    [('C6', 0, 0.5), ('B5', 0.5, 0.5), ('A5', 1, 0.5), ('E5', 1.5, 0.5), ('A5', 2, 1.0), ('C6', 3, 1.0)],
    [('B5', 0, 0.5), ('G5', 0.5, 0.5), ('E5', 1, 0.5), ('G5', 1.5, 0.5), ('C6', 2, 1.0), ('E6', 3, 1.0)],
    [('D6', 0, 0.75), ('C6', 0.75, 0.75), ('A5', 1.5, 0.5), ('F#5', 2, 1.0), ('A5', 3, 1.0)],
    [('B5', 0, 0.5), ('D#6', 0.5, 0.5), ('F#6', 1, 1.0), ('D#6', 2, 0.5), ('B5', 2.5, 0.5), ('F#5', 3, 1.0)],
]


def drum_hat(rng):
    hp = OnePole(7000.0, MSR)
    return [hp.hp(rng.uniform(-1, 1)) * math.exp(-(i / MSR) / 0.025) for i in range(int(0.08 * MSR))]


def render_loop(track, t0):
    """Os 16 compassos a partir de t0. Cada volta usa a mesma sequência aleatória: as duas voltas são
    idênticas e a cauda de uma casa com o começo da outra."""
    rng = random.Random(SEED + 7)
    kick = M.drum_kick(rng)
    snare = M.drum_snare(rng)
    hat = drum_hat(rng)
    for b in range(16):
        bt = t0 + b * BAR
        ch = CHORDS[b]
        part_b = b >= 8
        root = M.hz(ch[0])
        # baixo em semicolcheias (a corrente), oitava no fim de cada tempo
        for s in range(16):
            f = root * (2.0 if s % 4 == 3 else 1.0) * 2.0
            track.put(M.inst_stacc(f, BEAT * 0.2, rng), bt + s * BEAT * 0.25, 0.1 if s % 4 == 0 else 0.065, -0.2)
        # arpejo de onda quadrada nas notas do acorde
        notes = [M.hz(n) for n in ch[1:]]
        for s in range(8):
            f = notes[(s * 2 + (1 if s % 4 == 3 else 0)) % 3] * 2.0
            track.put(M.inst_box(f, BEAT * 0.3, rng), bt + s * BEAT * 0.5, 0.035 if not part_b else 0.05, 0.45)
        # pad na parte B
        if part_b:
            for k, nm in enumerate(ch[1:]):
                track.put(M.inst_pad(M.hz(nm), BAR * 0.98, rng), bt, 0.04, -0.5 + 0.5 * k)
        # bateria: bumbo 1 e 3 (+ síncope), caixa 2 e 4, chimbal em colcheias
        for beat in (0, 1.75, 2) if not part_b else (0, 0.75, 1.75, 2, 3.5):
            track.put(kick, bt + beat * BEAT, 0.5, 0.0)
        for beat in (1, 3):
            track.put(snare, bt + beat * BEAT, 0.24, 0.1)
        for s in range(8):
            track.put(hat, bt + s * BEAT * 0.5, 0.08 if s % 2 else 0.12, 0.3)
        # melodia no lead quadrado
        for (nm, beat, dur) in MELODY[b]:
            f = M.hz(nm)
            track.put(M.inst_lead(f, dur * BEAT * 0.9, rng), bt + beat * BEAT, 0.12, -0.05)
            if part_b:
                track.put(M.inst_lead(f * 0.5, dur * BEAT * 0.9, rng), bt + beat * BEAT, 0.05, 0.1)
        if b in (7, 15):
            for k in range(8):
                track.put(snare, bt + (2 + k * 0.25) * BEAT, 0.08 + 0.14 * k / 7.0, 0.1)


def music(rng):
    intro_bars = 2
    intro_len = intro_bars * BAR
    loop_len = 16 * BAR
    n = int((intro_len + 2 * loop_len + 3.0) * MSR)
    tr = M.Track(n)
    # introdução: o baixo sozinho acelerando e um estalo de caixa
    kick = M.drum_kick(rng)
    for k in range(16):
        tr.put(M.inst_stacc(M.hz('E3'), BEAT * 0.2, rng), k * BEAT * 0.5, 0.06 + 0.06 * k / 15.0, -0.2)
    for k in range(4):
        tr.put(kick, (4 + k) * BEAT, 0.45, 0.0)
    snare = M.drum_snare(rng)
    for k in range(8):
        tr.put(snare, (6 + k * 0.25) * BEAT, 0.06 + 0.12 * k / 7.0, 0.1)
    render_loop(tr, intro_len)
    render_loop(tr, intro_len + loop_len)
    L = reverb(tr.l, MSR, 0.9, 0.45, 0.16)
    R = reverb(tr.r, MSR, 0.95, 0.45, 0.16)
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
    'rain': sfx_rain, 'hum': sfx_hum, 'thunder_far': sfx_thunder_far, 'step_metal': sfx_step_metal,
    'alarm_buzz': sfx_alarm_buzz, 'strike': sfx_strike, 'thunder': sfx_thunder, 'charge_run': sfx_charge_run,
    'arc_snap': sfx_arc_snap, 'lamp_on': sfx_lamp_on, 'emblem': sfx_emblem, 'orb_charge': sfx_orb_charge,
    'static': sfx_static, 'power_down': sfx_power_down, 'thread': sfx_thread, 'mega_strike': sfx_mega_strike,
    'shock_debris': sfx_shock_debris, 'wing_snap': sfx_wing_snap, 'zapdos_cry': sfx_zapdos_cry,
    'thunder_roll': sfx_thunder_roll, 'zip': sfx_zip, 'flyby': sfx_flyby, 'ricochet': sfx_ricochet,
    'settle': sfx_settle,
}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--out', default=os.path.join(os.path.dirname(__file__), '..', 'assets', 'audio', 'zapdos'))
    ap.add_argument('--only', default='')
    args = ap.parse_args()
    os.makedirs(args.out, exist_ok=True)
    only = set(x for x in args.only.split(',') if x)
    for k, (name, fn) in enumerate(sorted(EFFECTS.items())):
        if only and name not in only:
            continue
        rng = random.Random(SEED * 1000 + k)
        res = fn(rng)
        M.write_wav(os.path.join(args.out, name + '.wav'), res, SR, 1)
        print('%-14s %.2f s' % (name, len(res) / SR))
        sys.stdout.flush()
    if not only or 'zapdos_theme' in only:
        rng = random.Random(SEED)
        inter, begin, end = music(rng)
        M.write_wav(os.path.join(args.out, 'zapdos_theme.wav'), inter, MSR, 2)
        meta = {
            '_fonte': 'tools/gen_zapdos_audio.py (síntese própria, seed %d)' % SEED,
            'rate': MSR, 'bpm': BPM, 'loop_begin': begin, 'loop_end': end,
            'intro_s': round(begin / MSR, 4), 'loop_s': round((end - begin) / MSR, 4),
        }
        with open(os.path.join(args.out, 'zapdos_theme.json'), 'w', encoding='utf-8') as f:
            json.dump(meta, f, ensure_ascii=False, indent=1)
        print('zapdos_theme   %.2f s (loop %d..%d)' % (len(inter) / 2 / MSR, begin, end))


if __name__ == '__main__':
    main()
