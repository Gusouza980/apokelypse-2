#!/usr/bin/env python3
"""Sons da entrada do Lugia (plano docs/plans/2026-12-24-johto.md, "J14 (entrada e arena)"), só com a biblioteca padrão:
- assets/audio/whirl/song.wav (2,4 s): o canto que se ouve antes de se ver. Uma frase de cinco notas, original, em voz de ocarina
  funda (seno com vibrato, um harmônico e o eco comprido de água);
- assets/audio/whirl/cry.wav (1,6 s): o grito com o bater de asas: dois tons que sobem e descem juntos, com o sopro do ar.
Mono, 16 bits, 32 kHz. Uso: python3 tools/gen_whirl_audio.py; depois godot --headless --import
"""
import math
import os
import random
import struct
import wave

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets/audio/whirl")
RATE = 32000


def save(name, data, peak):
    top = max(abs(v) for v in data)
    with wave.open(os.path.join(OUT, name), "wb") as w:
        w.setparams((1, 2, RATE, len(data), "NONE", ""))
        w.writeframes(b"".join(struct.pack("<h", int(v / top * peak * 32767)) for v in data))
    print(name, "%.2f s" % (len(data) / RATE))


def echo(data, taps):
    out = list(data)
    for delay, gain in taps:
        d = int(delay * RATE)
        for i in range(d, len(out)):
            out[i] += out[i - d] * gain
    return out


def song():
    n = int(RATE * 2.4)
    # (início, duração, de Hz, até Hz)
    notes = [(0.0, 0.50, 440.0, 440.0), (0.46, 0.30, 349.2, 349.2), (0.74, 0.32, 392.0, 392.0), (1.04, 0.62, 293.7, 293.7), (1.62, 0.70, 440.0, 523.3)]
    out = [0.0] * n
    for start, dur, f0, f1 in notes:
        ph = 0.0
        for i in range(int(dur * RATE)):
            t = i / RATE
            u = t / dur
            f = f0 + (f1 - f0) * u * u
            vib = 1.0 + 0.008 * math.sin(math.tau * 5.2 * t) * min(1.0, t / 0.2)
            ph += math.tau * f * vib / RATE
            env = min(1.0, t / 0.07) * min(1.0, (dur - t) / 0.16)
            j = int(start * RATE) + i
            if j < n:
                out[j] += (math.sin(ph) + 0.22 * math.sin(2 * ph) + 0.06 * math.sin(3 * ph)) * env
    out = echo(out, [(0.19, 0.34), (0.37, 0.2)])
    for i in range(n):
        out[i] *= min(1.0, (n - i) / (0.3 * RATE))
    save("song.wav", out, 0.5)


def cry():
    n = int(RATE * 1.6)
    rnd = random.Random(249)
    out = []
    ph = ph2 = air = 0.0
    for i in range(n):
        t = i / RATE
        u = t / 1.6
        f = 300.0 + 620.0 * math.sin(math.pi * min(1.0, u * 1.25)) ** 1.5 - 90.0 * u
        ph += math.tau * f / RATE
        ph2 += math.tau * f * 1.498 / RATE
        air += ((rnd.random() * 2 - 1) - air) * 0.25
        env = min(1.0, t / 0.05) * min(1.0, (1.6 - t) / 0.5)
        gust = math.exp(-((t - 0.12) / 0.16) ** 2)
        out.append((math.sin(ph) * 0.7 + math.sin(ph2) * 0.4 + 0.15 * math.sin(ph * 2.0)) * env + air * 1.6 * gust)
    save("cry.wav", echo(out, [(0.23, 0.25)]), 0.6)


os.makedirs(OUT, exist_ok=True)
song()
cry()
