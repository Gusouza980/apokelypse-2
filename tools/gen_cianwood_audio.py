#!/usr/bin/env python3
"""Som do Ginásio de Cianwood (plano docs/plans/2026-12-24-johto.md, J8): a represa ronca e a água desce.

Gera assets/audio/sfx/flood_roar_0.wav (mono, 16 bits, 32 kHz), só com a biblioteca padrão.
Uso: python3 tools/gen_cianwood_audio.py; depois godot --headless --import
"""
import math
import os
import random
import struct
import wave

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets/audio/sfx/flood_roar_0.wav")
RATE = 32000
SECS = 2.48
N = int(RATE * SECS)

rnd = random.Random(8)
deep = rush = 0.0
out = []
for i in range(N):
    t = i / RATE
    n = rnd.random() * 2 - 1
    deep += (n - deep) * 0.018  # ronco
    rush += (n - rush) * (0.05 + 0.22 * min(1, t / 1.5))  # chiado que abre quando a frente chega
    grow = min(1.0, t / 1.5) ** 1.8
    fade = min(1.0, (SECS - t) / 0.8)
    gate = math.sin(math.tau * (88 - 30 * t) * t) * math.exp(-t * 5) * 0.5  # a tranca que solta
    gargle = 1 + 0.35 * math.sin(math.tau * 11 * t + 3 * math.sin(t * 7))
    out.append((deep * 5.0 * (0.35 + 0.65 * grow) * gargle + rush * 0.55 * grow + gate) * fade)
top = max(abs(v) for v in out)
with wave.open(OUT, "wb") as w:
    w.setparams((1, 2, RATE, N, "NONE", ""))
    w.writeframes(b"".join(struct.pack("<h", int(v / top * 0.55 * 32767)) for v in out))
