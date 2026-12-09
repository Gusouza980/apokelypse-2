#!/usr/bin/env python3
"""Sons e música da entrada do Articuno (docs/plans/2026-12-04-articuno-fita-azul-da-nevasca.md).

Síntese própria, só com a biblioteca padrão do Python, com seed fixa (144): rodar de novo gera os
mesmos arquivos, byte a byte. Reaproveita as peças de síntese de tools/gen_mew_audio.py (filtros,
reverb, ruídos, osciladores) e de tools/gen_moltres_audio.py (metais, tímpano, tambor grande, prato).
Nada é amostrado nem copiado: a música é composição deste arquivo (mi menor com segundo grau frígio,
sinos de gelo, cordas em ostinato, metais), sem melodia de Pokémon.

Uso:
    python3 tools/gen_articuno_audio.py [--out assets/audio/articuno] [--only nome,nome]

Saída: WAV PCM 16 bits. Efeitos mono 44,1 kHz; música estéreo 32 kHz com introdução + trecho em loop
(articuno_theme.json guarda o quadro onde o loop começa e termina; o loop é a segunda volta de uma
renderização dupla, então a emenda não tem degrau).
"""

import argparse
import json
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gen_mew_audio as M  # noqa: E402
import gen_moltres_audio as F  # noqa: E402  (metais, tímpano, tambor grande, prato, loop_seam)

SEED = 144
SR = M.SR
MSR = M.MSR
TAU = M.TAU
OnePole, Biquad = M.OnePole, M.Biquad
noise_burst, whoosh, chime, env_ad = M.noise_burst, M.whoosh, M.chime, M.env_ad
mix_into, normalize, fade_edges, reverb = M.mix_into, M.normalize, M.fade_edges, M.reverb
blank, loop_seam = F.blank, F.loop_seam


def grains(rng, dur, rate_hz, lo, hi, gain=1.0, d=(0.001, 0.004)):
    """Grãos curtíssimos de ruído (neve granulada, cascalho, gelo estalando)."""
    out = blank(dur)
    for _ in range(int(dur * rate_hz)):
        at = rng.uniform(0, dur)
        g = noise_burst(rng, 0.01, SR, rng.uniform(lo, hi), lo * 0.5, 0.0003, rng.uniform(*d))
        mix_into(out, g, int(at * SR), gain * rng.uniform(0.25, 1.0))
    return out


def wind_body(rng, dur, cut, hp_cut, gust_of, gain=1.0):
    lo = OnePole(cut, SR)
    lo2 = OnePole(cut * 1.8, SR)
    hp = OnePole(hp_cut, SR)
    out = []
    for i in range(int(dur * SR)):
        t = i / SR
        x = rng.uniform(-1, 1)
        g = gust_of(t)
        out.append(hp.hp(lo.lp(x) * 1.6 + lo2.lp(x) * 0.6 * g) * g * gain)
    return out


# ------------------------------------------------------------------ vento (camadas em loop)

def sfx_wind_breeze(rng):
    """Brisa de altitude (8 s, loop): sopro baixo e largo, respiração lenta."""
    dur = 8.25
    out = wind_body(rng, dur, 380.0, 70.0, lambda t: 0.55 + 0.2 * math.sin(TAU * t / 8.0 + 0.3) + 0.1 * math.sin(TAU * t / 2.75))
    return normalize(loop_seam(out), 0.5)


def sfx_wind_storm(rng):
    """A nevasca (8 s, loop): ronco cheio, rajadas que sobem e descem, faixa média viva."""
    dur = 8.25
    bp = Biquad('bp', 700.0, 0.7, SR)
    body = wind_body(rng, dur, 900.0, 60.0, lambda t: 0.65 + 0.25 * math.sin(TAU * t / 8.0 * 2.0 + 1.0) + 0.12 * math.sin(TAU * t / 1.375 + 0.4))
    for i in range(len(body)):
        t = i / SR
        if i % 64 == 0:
            bp.set(600.0 + 350.0 * math.sin(TAU * t / 8.0 * 3.0))
        body[i] += bp.run(rng.uniform(-1, 1)) * 0.35 * (0.6 + 0.4 * math.sin(TAU * t / 4.125))
    return normalize(loop_seam(body), 0.75)


def sfx_wind_whistle(rng):
    """O assobio do vento nas pedras (6 s, loop): dois passa-faixa estreitos que vagueiam."""
    dur = 6.25
    a = Biquad('bp', 1200.0, 22.0, SR)
    b = Biquad('bp', 1700.0, 26.0, SR)
    out = []
    for i in range(int(dur * SR)):
        t = i / SR
        if i % 48 == 0:
            a.set(1150.0 + 260.0 * math.sin(TAU * t / 6.25 * 2.0) + 60.0 * math.sin(TAU * t * 0.9))
            b.set(1650.0 + 200.0 * math.sin(TAU * t / 6.25 * 3.0 + 1.2))
        x = rng.uniform(-1, 1)
        ea = max(0.0, math.sin(TAU * t / 6.25 * 2.0 + 0.5)) ** 2
        eb = max(0.0, math.sin(TAU * t / 6.25 * 3.0 + 2.1)) ** 2
        out.append(a.run(x) * ea * 1.3 + b.run(x) * eb)
    return normalize(loop_seam(out), 0.55)


def sfx_snow_hiss(rng):
    """Neve granulada batendo em tudo (6 s, loop): chuvisco de grãos agudos sobre um chiado."""
    dur = 6.25
    out = grains(rng, dur, 900, 3500.0, 9000.0, 0.5)
    hp = OnePole(4000.0, SR)
    for i in range(len(out)):
        t = i / SR
        out[i] += hp.hp(rng.uniform(-1, 1)) * 0.12 * (0.8 + 0.2 * math.sin(TAU * t / 6.25 * 2.0))
    return normalize(loop_seam(out), 0.45)


def sfx_gust_far(rng):
    """A primeira rajada, ao longe: um sopro grave e abafado que passa."""
    out = blank(2.6)
    mix_into(out, whoosh(rng, 2.4, SR, 160.0, 900.0, 0.7, 0.45), 0, 1.0)
    lp = OnePole(1200.0, SR)
    out = [lp.lp(s) for s in out]
    return fade_edges(normalize(reverb(out, SR, 1.6, 0.5, 0.3), 0.6), SR)


def sfx_gust(rng):
    """Rajada perto: sopro que cresce e passa, com o chiado da neve."""
    out = blank(1.9)
    mix_into(out, whoosh(rng, 1.8, SR, 260.0, 2600.0, 0.8, 0.4), 0, 1.0)
    mix_into(out, whoosh(rng, 1.2, SR, 1800.0, 5200.0, 1.4, 0.35), int(0.25 * SR), 0.3)
    return fade_edges(normalize(out, 0.8), SR)


# ------------------------------------------------------------------ trilha e fitas

def sfx_gravel_step(rng):
    """Passo no cascalho: punhado de grãos secos e um baque baixo."""
    out = blank(0.28)
    mix_into(out, F.thump(0.12, 160.0, 90.0, 0.04), 0, 0.5)
    for _ in range(16):
        g = noise_burst(rng, 0.02, SR, rng.uniform(1500.0, 4500.0), 700.0, 0.0004, rng.uniform(0.003, 0.012))
        mix_into(out, g, int(rng.uniform(0.0, 0.07) * SR), rng.uniform(0.3, 1.0))
    return fade_edges(normalize(out, 0.7), SR)


def sfx_ribbon_tac(rng):
    """A fita frouxa bate na madeira: um toque oco de madeira e o pano roçando."""
    out = blank(0.4)
    knock = []
    for i in range(int(0.2 * SR)):
        t = i / SR
        knock.append((math.sin(TAU * 620.0 * t) * 0.8 + math.sin(TAU * 1310.0 * t) * 0.35 + math.sin(TAU * 2240.0 * t) * 0.12) * env_ad(t, 0.0005, 0.025))
    mix_into(out, knock, 0, 1.0)
    mix_into(out, noise_burst(rng, 0.05, SR, 5000.0, 1200.0, 0.0003, 0.006), 0, 0.6)
    mix_into(out, F._flutter(rng, 0.25, 22.0, 1800.0), int(0.02 * SR), 0.25)
    return fade_edges(normalize(out, 0.75), SR)


def sfx_ribbon_snap(rng):
    """A fita estica de uma vez: estalo do pano e o tremor tenso que fica."""
    out = blank(1.0)
    mix_into(out, F._cloth_crack(rng), 0, 1.0)
    mix_into(out, F._flutter(rng, 0.95, 26.0, 1500.0), int(0.02 * SR), 0.6)
    mix_into(out, F._flutter(rng, 0.8, 31.0, 2300.0), int(0.05 * SR), 0.3)
    return fade_edges(normalize(out, 0.8), SR)


# ------------------------------------------------------------------ o rastro de cristais

def sfx_crystal_lure(rng):
    """O rastro de cristais aparece: tilintar cristalino, delicado e misterioso (sinos de vidro
    minúsculos em grupos, sobre mi–si–fá–ré#: a segunda frígia e a sensível), com reverb longo."""
    out = blank(4.4)
    scale = [1318.5, 1975.5, 1396.9, 1244.5, 2637.0, 2093.0, 2959.9]
    at = 0.0
    for k in range(22):
        f = scale[rng.randrange(len(scale))] * rng.choice((1.0, 1.0, 2.0))
        mix_into(out, chime(SR, f, 1.4, 0.22 * rng.uniform(0.5, 1.0), rng.uniform(0.25, 0.7), 0.9), int(at * SR), 1.0)
        at += rng.uniform(0.05, 0.22) * (1.0 + k / 14.0)
        if at > 3.2:
            break
    mix_into(out, whoosh(rng, 3.4, SR, 2400.0, 5200.0, 4.0, 0.4), 0, 0.05)
    return fade_edges(normalize(reverb(out, SR, 2.2, 0.45, 0.42), 0.6), SR, 0.004, 0.6)


def sfx_crystal_rise(rng):
    """O rastro sobe: arpejo de vidro que sobe, cintilações e um sopro que cresce."""
    out = blank(2.6)
    for k, f in enumerate([987.77, 1318.5, 1567.98, 1975.5, 2637.0, 3135.96]):
        mix_into(out, chime(SR, f, 1.6, 0.35, 0.6, 0.8), int(k * 0.12 * SR), 0.8 - 0.06 * k)
    for _ in range(10):
        mix_into(out, chime(SR, rng.uniform(3000.0, 5200.0), 0.5, 0.12, 0.12, 0.6), int(rng.uniform(0.2, 1.8) * SR), 1.0)
    mix_into(out, whoosh(rng, 1.8, SR, 500.0, 4200.0, 1.6, 0.85), int(0.1 * SR), 0.22)
    return fade_edges(normalize(reverb(out, SR, 2.0, 0.4, 0.4), 0.7), SR, 0.004, 0.4)


# ------------------------------------------------------------------ Articuno

def sfx_articuno_cry(rng):
    """O chamado do Articuno: voz de ave grande, alta e limpa, com parciais de cristal que a seguem e
    o eco da serra."""
    dur = 1.7

    def pitch(t):
        u = t / dur
        p = 980.0 + 420.0 * min(1.0, u / 0.15) - 160.0 * max(0.0, (u - 0.7) / 0.3) ** 1.4
        return p * (1.0 + 0.012 * math.sin(TAU * 6.2 * t) * min(1.0, t / 0.3))

    def f2(t):
        return 3200.0 - 400.0 * t / dur

    def amp(t):
        u = t / dur
        return min(1.0, t / 0.05) * (1.0 - max(0.0, u - 0.8) / 0.2) ** 1.3

    call = M.voice(rng, dur, pitch, f2, amp, f1=900.0, breath=0.05)
    call = [math.tanh(s * 1.6) for s in call]
    # o cristal: duas parciais puras que seguem a voz
    ph1 = ph2 = 0.0
    for i in range(len(call)):
        t = i / SR
        f = pitch(t)
        ph1 += TAU * f * 2.0 / SR
        ph2 += TAU * f * 3.01 / SR
        call[i] += (math.sin(ph1) * 0.16 + math.sin(ph2) * 0.08) * amp(t)
    total = blank(dur + 3.0)
    mix_into(total, call, 0, 1.0)
    for delay, g, cut in ((0.55, 0.38, 3400.0), (1.2, 0.22, 2200.0), (1.95, 0.12, 1300.0)):
        lp = OnePole(cut, SR)
        mix_into(total, [lp.lp(s) for s in call], int(delay * SR), g)
    mix_into(total, chime(SR, 1975.5, 2.4, 0.25, 1.2, 0.8), int(0.05 * SR), 1.0)
    total = reverb(total, SR, 2.2, 0.35, 0.3)
    return fade_edges(normalize(total, 0.85), SR, 0.004, 0.4)


def sfx_wing_burst(rng):
    """As duas asas abrem de uma vez: um golpe seco de ar (sem cauda de reverb), pressão grave."""
    out = blank(1.2)
    mix_into(out, F.thump(0.35, 120.0, 48.0, 0.09), 0, 1.0)
    mix_into(out, noise_burst(rng, 0.25, SR, 3500.0, 120.0, 0.002, 0.05), 0, 1.1)
    mix_into(out, whoosh(rng, 0.9, SR, 2400.0, 300.0, 0.9, 0.12), int(0.01 * SR), 0.55)
    mix_into(out, grains(rng, 0.9, 140, 3000.0, 8000.0, 0.35), int(0.05 * SR), 1.0)
    return fade_edges(normalize(out, 0.95), SR, 0.001, 0.1)


def sfx_shard_ricochet(rng):
    """Lasca de gelo ricocheteando numa laje: tinido de vidro que cai de tom."""
    out = blank(0.6)
    f = rng.uniform(2600.0, 3400.0)
    mix_into(out, chime(SR, f, 0.5, 0.6, 0.18, 1.0), 0, 1.0)
    mix_into(out, chime(SR, f * 0.82, 0.45, 0.4, 0.14, 0.8), int(0.09 * SR), 0.7)
    mix_into(out, noise_burst(rng, 0.02, SR, 8000.0, 3000.0, 0.0002, 0.003), 0, 0.5)
    return fade_edges(normalize(out, 0.6), SR)


def sfx_shard_stick(rng):
    """Lasca se fincando num monte de neve: baque fofo e um estalinho de cristal."""
    out = blank(0.4)
    lp = OnePole(900.0, SR)
    mix_into(out, [lp.lp(s) for s in noise_burst(rng, 0.12, SR, 1800.0, 80.0, 0.001, 0.03)], 0, 1.0)
    mix_into(out, chime(SR, 4100.0, 0.25, 0.25, 0.06, 0.6), 0, 1.0)
    return fade_edges(normalize(out, 0.55), SR)


def sfx_freeze(rng):
    """A terra molhada congela: estalos que correm, o gelo rangendo e um brilho frio que sobe."""
    dur = 2.0
    out = grains(rng, dur, 220, 1200.0, 6000.0, 0.6, (0.002, 0.01))
    for i in range(len(out)):
        out[i] *= min(1.0, i / SR / 0.3) * (1.0 - 0.6 * i / len(out))
    # rangido: atrito em dente de serra que varia
    ph = 0.0
    lp = OnePole(1400.0, SR)
    for i in range(int(1.4 * SR)):
        t = i / SR
        f = 140.0 + 90.0 * math.sin(TAU * 1.3 * t) + 40.0 * math.sin(TAU * 7.0 * t)
        ph += f / SR
        saw = (ph % 1.0) * 2.0 - 1.0
        stick = 1.0 if math.sin(TAU * 23.0 * t) > 0.2 else 0.3
        out[int(0.2 * SR) + i] += lp.lp(saw) * 0.22 * stick * env_ad(t, 0.15, 0.6)
    for k, f in enumerate([1318.5, 1975.5, 2637.0]):
        mix_into(out, chime(SR, f, 1.2, 0.18, 0.7, 0.5), int((0.35 + 0.2 * k) * SR), 1.0)
    return fade_edges(normalize(reverb(out, SR, 1.4, 0.4, 0.25), 0.75), SR, 0.004, 0.3)


def sfx_land(rng):
    """O pouso: um baque macio e o sopro de neve em volta."""
    out = blank(0.9)
    mix_into(out, F.thump(0.3, 140.0, 60.0, 0.08), 0, 0.7)
    mix_into(out, whoosh(rng, 0.8, SR, 1600.0, 500.0, 0.8, 0.15), 0, 0.6)
    return fade_edges(normalize(out, 0.7), SR)


def sfx_ice_step(rng):
    """O passo no piso congelado: estalo limpo e uma ressonância de vidro, sem grão nenhum (o
    contrário do cascalho)."""
    out = blank(0.9)
    mix_into(out, noise_burst(rng, 0.02, SR, 9000.0, 2500.0, 0.0002, 0.002), 0, 0.9)
    for f, g, d in ((2180.0, 0.5, 0.16), (3050.0, 0.35, 0.11), (4420.0, 0.2, 0.07), (1240.0, 0.25, 0.22)):
        ring = [math.sin(TAU * f * i / SR) * env_ad(i / SR, 0.0005, d) for i in range(int(0.6 * SR))]
        mix_into(out, ring, 0, g)
    mix_into(out, F.thump(0.12, 220.0, 120.0, 0.03), 0, 0.3)
    return fade_edges(normalize(reverb(out, SR, 1.1, 0.3, 0.2), 0.7), SR)


def sfx_ice_creak(rng):
    """O gelo rangendo sob o peso (curto)."""
    out = blank(0.7)
    ph = 0.0
    lp = OnePole(1100.0, SR)
    for i in range(int(0.6 * SR)):
        t = i / SR
        ph += (110.0 + 60.0 * math.sin(TAU * 2.0 * t)) / SR
        out[i] = lp.lp((ph % 1.0) * 2.0 - 1.0) * (1.0 if math.sin(TAU * 19.0 * t) > 0.0 else 0.35) * env_ad(t, 0.08, 0.25)
    return fade_edges(normalize(out, 0.5), SR)


# ------------------------------------------------------------------ música: mi menor, altitude

BPM = 104.0
BEAT = 60.0 / BPM
BAR = BEAT * 4

CHORDS = [
    ['E2', 'E3', 'G3', 'B3'], ['E2', 'E3', 'G3', 'B3'], ['C2', 'C3', 'E3', 'G3'], ['D2', 'D3', 'F#3', 'A3'],
    ['E2', 'E3', 'G3', 'B3'], ['F2', 'F3', 'A3', 'C4'], ['E2', 'E3', 'G3', 'B3'], ['B1', 'B2', 'D#3', 'F#3'],
    ['A1', 'A2', 'C3', 'E3'], ['C2', 'C3', 'E3', 'G3'], ['G1', 'G2', 'B2', 'D3'], ['D2', 'D3', 'F#3', 'A3'],
    ['E2', 'E3', 'G3', 'B3'], ['F2', 'F3', 'A3', 'C4'], ['B1', 'B2', 'D#3', 'F#3'], ['B1', 'B2', 'D#3', 'F#3'],
]

# Melodia original dos metais (nota, início em tempos, duração em tempos), por compasso.
MELODY = [
    [('E4', 0, 2), ('B4', 2, 1.5), ('A4', 3.5, 0.5)],
    [('G4', 0, 1), ('F#4', 1, 1), ('E4', 2, 2)],
    [('E5', 0, 1.5), ('D5', 1.5, 0.5), ('C5', 2, 1), ('G4', 3, 1)],
    [('A4', 0, 3), ('F#4', 3, 1)],
    [('E4', 0, 2), ('B4', 2, 1.5), ('C5', 3.5, 0.5)],
    [('C5', 0, 1.5), ('A4', 1.5, 0.5), ('F4', 2, 2)],
    [('G4', 0, 1), ('B4', 1, 1), ('E5', 2, 2)],
    [('D#5', 0, 3), ('B4', 3, 1)],
    [('C5', 0, 1.5), ('E5', 1.5, 0.5), ('A5', 2, 2)],
    [('G5', 0, 1), ('E5', 1, 1), ('C5', 2, 2)],
    [('D5', 0, 1.5), ('B4', 1.5, 0.5), ('G4', 2, 1), ('B4', 3, 1)],
    [('A4', 0, 2), ('D5', 2, 1), ('F#5', 3, 1)],
    [('G5', 0, 1.5), ('F#5', 1.5, 0.5), ('E5', 2, 2)],
    [('F5', 0, 1.5), ('E5', 1.5, 0.5), ('C5', 2, 2)],
    [('B4', 0, 1), ('D#5', 1, 1), ('F#5', 2, 2)],
    [('B5', 0, 2), ('A5', 2, 1), ('F#5', 3, 1)],
]

INTRO = [('B3', 0, 1), ('E4', 1, 1), ('B4', 2, 2), ('C5', 4, 1.5), ('B4', 5.5, 0.5), ('E4', 6, 2)]


def inst_ice(f, dur, rng):
    """Sino de gelo (celesta de vidro) a 32 kHz."""
    return chime(MSR, f, dur + 1.2, 0.6, 0.7, 0.8)


def render_loop(track, t0):
    """Os 16 compassos a partir de t0. Cada volta usa a mesma sequência aleatória (voltas idênticas)."""
    rng = random.Random(SEED + 7)
    taiko = F.drum_taiko(rng)
    snare = M.drum_snare(rng)
    shaker = M.drum_shaker(rng)
    for b in range(16):
        bt = t0 + b * BAR
        ch = CHORDS[b]
        part_b = b >= 8
        root = M.hz(ch[0])
        # cordas graves em semicolcheias: a tensão da subida (fá natural de passagem)
        for s in range(16):
            f = root * 2.0 * (1.0595 if s in (6, 14) else (2.0 if s in (3, 11) else 1.0))
            track.put(M.inst_stacc(f, BEAT * 0.16, rng), bt + s * BEAT * 0.25, 0.085 if s % 4 == 0 else 0.055, -0.35)
        # pad de cordas (acorde), mais largo na parte B
        for k, nm in enumerate(ch[1:]):
            track.put(M.inst_pad(M.hz(nm) * 2.0, BAR * 0.98, rng), bt, 0.05 if not part_b else 0.065, -0.6 + 0.6 * k)
        # sinos de gelo: arpejo do acorde no alto, como cristais caindo
        arp = [ch[1], ch[2], ch[3], ch[2]]
        for k in range(8):
            nm = arp[k % 4]
            track.put(inst_ice(M.hz(nm) * 8.0, 0.3, rng), bt + k * BEAT * 0.5, 0.05 if k % 2 == 0 else 0.032, 0.55 - 0.15 * (k % 4))
        # tímpanos e tambor grande
        track.put(F.drum_timpani(rng, root * 2.0), bt, 0.3, -0.15)
        track.put(taiko, bt, 0.38, 0.0)
        track.put(taiko, bt + 2.5 * BEAT, 0.22, 0.0)
        for k in range(8):
            track.put(shaker, bt + k * BEAT * 0.5 + BEAT * 0.25, 0.05, 0.4)
        if part_b:
            for beat in (1, 3, 3.75):
                track.put(snare, bt + beat * BEAT, 0.1, 0.2)
            track.put(F.inst_brass(M.hz(ch[2]) * 2.0, BAR * 0.9, rng, 0.45), bt, 0.05, -0.35)
            track.put(F.inst_brass(M.hz(ch[3]) * 2.0, BAR * 0.9, rng, 0.45), bt, 0.05, 0.35)
        # melodia nos metais (oitava grave de reforço na parte B)
        for (nm, beat, dur) in MELODY[b]:
            f = M.hz(nm)
            track.put(F.inst_brass(f, dur * BEAT * 0.94, rng, 0.8), bt + beat * BEAT, 0.13, 0.08)
            if part_b:
                track.put(F.inst_brass(f * 0.5, dur * BEAT * 0.94, rng, 0.6), bt + beat * BEAT, 0.07, -0.1)
        if b in (7, 15):
            for k in range(16):
                track.put(snare, bt + (2 + k * 0.125) * BEAT, 0.03 + 0.09 * k / 15.0, 0.1)
            track.put(F.cymbal_swell(rng, BEAT * 2.0), bt + 2 * BEAT, 0.18, 0.0)


def music(rng):
    intro_len = 2 * BAR
    loop_len = 16 * BAR
    n = int((intro_len + 2 * loop_len + 3.0) * MSR)
    tr = M.Track(n)
    # introdução: rufo de tímpano que cresce, sinos e a chamada dos metais
    for k in range(24):
        tr.put(F.drum_timpani(rng, M.hz('E3')), k * BEAT * 0.25, 0.04 + 0.11 * k / 23.0, -0.1)
    for k, nm in enumerate(['E6', 'B5', 'G5', 'E5', 'B5', 'E6', 'G6', 'B6']):
        tr.put(inst_ice(M.hz(nm), 0.4, rng), k * BEAT * 0.5, 0.06, 0.4)
    for (nm, beat, dur) in INTRO:
        tr.put(F.inst_brass(M.hz(nm), dur * BEAT * 0.94, rng), beat * BEAT, 0.15, 0.05)
        tr.put(F.inst_brass(M.hz(nm) * 0.5, dur * BEAT * 0.94, rng, 0.6), beat * BEAT, 0.07, -0.1)
    tr.put(F.cymbal_swell(rng, BAR), BAR, 0.2, 0.0)
    render_loop(tr, intro_len)
    render_loop(tr, intro_len + loop_len)
    L = reverb(tr.l, MSR, 1.6, 0.35, 0.28)
    R = reverb(tr.r, MSR, 1.67, 0.35, 0.28)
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
    'wind_breeze': sfx_wind_breeze, 'wind_storm': sfx_wind_storm, 'wind_whistle': sfx_wind_whistle,
    'snow_hiss': sfx_snow_hiss, 'gust_far': sfx_gust_far, 'gust': sfx_gust, 'gravel_step': sfx_gravel_step,
    'ribbon_tac': sfx_ribbon_tac, 'ribbon_snap': sfx_ribbon_snap, 'crystal_lure': sfx_crystal_lure,
    'crystal_rise': sfx_crystal_rise, 'articuno_cry': sfx_articuno_cry, 'wing_burst': sfx_wing_burst,
    'shard_ricochet': sfx_shard_ricochet, 'shard_stick': sfx_shard_stick, 'freeze': sfx_freeze,
    'land': sfx_land, 'ice_step': sfx_ice_step, 'ice_creak': sfx_ice_creak,
}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--out', default=os.path.join(os.path.dirname(__file__), '..', 'assets', 'audio', 'articuno'))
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
        print('%-15s %.2f s' % (name, len(res) / SR))
        sys.stdout.flush()
    if not only or 'articuno_theme' in only:
        rng = random.Random(SEED)
        inter, begin, end = music(rng)
        M.write_wav(os.path.join(args.out, 'articuno_theme.wav'), inter, MSR, 2)
        meta = {
            '_fonte': 'tools/gen_articuno_audio.py (síntese própria, seed %d)' % SEED,
            'rate': MSR, 'bpm': BPM, 'loop_begin': begin, 'loop_end': end,
            'intro_s': round(begin / MSR, 4), 'loop_s': round((end - begin) / MSR, 4),
        }
        with open(os.path.join(args.out, 'articuno_theme.json'), 'w', encoding='utf-8') as f:
            json.dump(meta, f, ensure_ascii=False, indent=1)
        print('articuno_theme %.2f s (loop %d..%d)' % (len(inter) / 2 / MSR, begin, end))


if __name__ == '__main__':
    main()
