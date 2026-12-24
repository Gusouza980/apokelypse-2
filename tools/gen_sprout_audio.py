#!/usr/bin/env python3
"""Sons da Torre Sprout (plano docs/plans/2026-12-24-johto.md, J1): sino de bronze e rangido de madeira.

Gera assets/audio/sfx/temple_bell_0.wav e temple_creak_0.wav (mono, 16 bits, 32 kHz), só com a biblioteca padrão.
Uso: python3 tools/gen_sprout_audio.py; depois godot --headless --import
"""
import math
import os
import random
import struct
import wave

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets/audio/sfx")
RATE = 32000


def save(name, buf, peak):
    top = max(abs(v) for v in buf)
    with wave.open(os.path.join(OUT, name), "wb") as w:
        w.setparams((1, 2, RATE, len(buf), "NONE", ""))
        w.writeframes(b"".join(struct.pack("<h", int(v / top * peak * 32767)) for v in buf))


def bell():
    """Sino de templo: parciais inarmônicas, a grave dura mais e bate devagar; o badalo é um estalo curto."""
    rnd = random.Random(7)
    parts = [(196, 1.0, 1.7), (197.6, 0.7, 1.7), (393, 0.75, 1.2), (518, 0.6, 0.9), (671, 0.45, 0.7), (1043, 0.35, 0.45), (1580, 0.22, 0.3), (2310, 0.14, 0.2)]
    n = int(RATE * 2.1)
    out = []
    for i in range(n):
        t = i / RATE
        v = sum(a * math.exp(-t / d * 2.4) * math.sin(math.tau * f * t) for f, a, d in parts)
        v += (rnd.random() * 2 - 1) * 0.8 * math.exp(-t * 160)
        out.append(v * min(1.0, t * 900) * min(1.0, (n - i) / 3200))
    return out


def creak():
    """Rangido do pilar: trancos de madeira cada vez mais juntos, cada um excitando duas ressonâncias."""
    rnd = random.Random(11)
    n = int(RATE * 1.5)
    out = [0.0] * n
    t = 0.02
    while t < 1.25:
        u = t / 1.25
        f1 = 150 + 130 * math.sin(u * 2.6) + rnd.uniform(-8, 8)
        amp = math.sin(math.pi * u) ** 0.7 * rnd.uniform(0.6, 1.0)
        s = int(t * RATE)
        for i in range(int(RATE * 0.05)):
            if s + i < n:
                x = i / RATE
                out[s + i] += amp * math.exp(-x * 90) * (math.sin(math.tau * f1 * x) + 0.55 * math.sin(math.tau * f1 * 3.1 * x) + 0.12 * (rnd.random() * 2 - 1))
        t += rnd.uniform(0.7, 1.3) * (0.030 - 0.017 * math.sin(math.pi * u))
    return out


save("temple_bell_0.wav", bell(), 0.62)
save("temple_creak_0.wav", creak(), 0.6)
