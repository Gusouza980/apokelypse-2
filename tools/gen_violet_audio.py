#!/usr/bin/env python3
"""Som do Ginásio de Violet (plano docs/plans/2026-12-24-johto.md, J2): a rajada que chega.

Gera assets/audio/sfx/wind_gust_0.wav (mono, 16 bits, 32 kHz), só com a biblioteca padrão.
Uso: python3 tools/gen_violet_audio.py; depois godot --headless --import
"""
import math
import os
import random
import struct
import wave

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets/audio/sfx/wind_gust_0.wav")
RATE = 32000
N = int(RATE * 1.9)

rnd = random.Random(5)
low = band = high = 0.0
out = []
for i in range(N):
    t = i / RATE
    u = t / 1.9
    # Ruído num filtro de estado que sobe e desce: o assobio da rajada, com um sopro grave por baixo.
    centre = 260 + 760 * math.sin(math.pi * u) ** 1.4 + 70 * math.sin(t * 23)
    f = 2 * math.sin(math.pi * centre / RATE)
    noise = rnd.random() * 2 - 1
    high = noise - low - 0.16 * band
    band += f * high
    low += f * band
    swell = math.sin(math.pi * min(1.0, u * 1.02)) ** 1.6
    flap = 1.0 + 0.25 * math.sin(t * 61) * (0.4 + 0.6 * math.sin(t * 9) ** 2)
    out.append((band * 0.8 + low * 0.3) * swell * flap)
top = max(abs(v) for v in out)
with wave.open(OUT, "wb") as w:
    w.setparams((1, 2, RATE, N, "NONE", ""))
    w.writeframes(b"".join(struct.pack("<h", int(v / top * 0.5 * 32767)) for v in out))
