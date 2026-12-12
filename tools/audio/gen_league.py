"""Quatro selos. Tema original de batalha em ré menor, 176 bpm, loop de 32 compassos."""
from pathlib import Path

from gen_music import Song, nm, I, S

sr = 32000
song = Song(sr, 176, 4, 32, 411)
rng = song.rng
drums = song.tr("drums", 0.82, 0.08)
bass = song.tr("bass", 0.62, 0.04)
lead = song.tr("lead", 0.45, 0.24)
strings = song.tr("strings", 0.32, 0.18)
# A célula curta de abertura volta nos metais uma oitava abaixo, contra o arpejo.
verse = [
    "D5 A4 D5 F5 E5 D5", "Bb4 F4 Bb4 D5 C5 Bb4",
    "G4 D5 G5 F5 E5 D5", "C#5 E5 A5 G5 F5 E5",
    "D5 F5 A5 G5 F5 D5", "C5 G4 C5 E5 G5 E5",
    "Bb4 D5 F5 G5 F5 D5", "A4 C#5 E5 F5 E5 C#5",
]
chorus = [
    "F5 A5 D6 C6 A5 F5", "G5 E5 C6 G5 E5 C5",
    "D5 F5 Bb5 A5 G5 F5", "E5 A5 C#6 A5 G5 E5",
    "D5 G5 Bb5 A5 G5 D5", "F5 A5 D6 A5 F5 D5",
    "E5 G5 Bb5 G5 E5 D5", "C#5 E5 A5 Bb5 A5 C#5",
]
for b in range(song.bars):
    hook = b >= 16
    line = (chorus if hook else verse)[b % 8]
    root = nm(("D2 C2 Bb1 A1 G1 D2 E2 A1" if hook else "D2 Bb1 G1 A1 D2 C2 Bb1 A1").split()[b % 8])
    third = 4 if root % 12 in (0, 9, 10) else 3
    fifth = 6 if root == nm("E2") else 7
    for i in range(16):
        at = song.at(b, i / 4)
        if i in (0, 3, 6, 8, 10, 11, 14):
            S.place(drums, I.kick(sr, rng), at, 0.92)
        if i in (4, 12) or (b % 8 == 7 and i > 12):
            S.place(drums, I.snare(sr, rng), at, 0.68)
        if i % 2 == 0:
            S.place(drums, I.hat(sr, rng, open_=i == 14), at, 0.18, -0.38)
            m = root + (12 if i in (6, 14) else 0)
            S.place(bass, I.bass_pluck(S.midi_hz(m), song.secs(0.48), sr, rng), at)
        if b >= 8 or i % 2 == 0:
            m = root + 24 + [0, fifth, third, 12, fifth, 12, third, fifth][i % 8]
            S.place(strings, I.bowed(S.midi_hz(m), song.secs(0.38), sr, rng, attack=0.012), at, 0.68, (-0.55, 0.55)[i % 2])
    if b % 4 == 0:
        S.place(drums, I.crash(sr, rng), song.at(b, 0), 0.35, 0.35)
    for t, dur, name in zip([0, 0.75, 1, 2, 2.75, 3.5], [0.68, 0.24, 0.92, 0.68, 0.68, 0.46], line.split()):
        f = S.midi_hz(nm(name))
        S.place(lead, I.square_lead(f, song.secs(dur), sr, rng), song.at(b, t), 0.55, 0.14)
        if b >= 8:
            S.place(lead, I.brass(f / 2, song.secs(dur), sr, rng), song.at(b, t), 0.85, -0.18)
mix = song.mix(S.reverb_ir(rng, sr, t60=1.15))
path = Path(__file__).resolve().parents[2] / "assets/audio/music/league.wav"
S.write_wav(str(path), S.soft_limit(S.normalize(mix, 1.22)), sr, loop=True)
