"""Músicas do acampamento e da run (plano docs/plans/2026-12-08-som.md). Composição ORIGINAL deste arquivo.

- camp_music: folk em Sol maior, 3/4, violão dedilhado, flauta, violino suave, tambor de moldura e chocalho.
  Forma (40 compassos, ~86 s): introdução de violão, A (flauta), A' (+ violino), B (violino em Mi menor),
  A'' (flauta na oitava de cima no fim) e coda de violão que volta para a introdução.
- run_music: marcha heroica em Ré maior a 160 bpm, polifônica: melodia (quadrada retrô → cordas → metais),
  contracanto por condução de vozes, baixo, arpejo, power chords, percussão. Forma (32 compassos, 48 s):
  A (verso leve) → B (subida, caixa em rufo) → C (refrão cheio, 16 compassos), com dinâmica crescente.
  É uma peça NOVA "no espírito" de aberturas de anime de aventura dos anos 90; não transcreve nenhuma melodia.
- run_boss: camada extra do mesmo tamanho (tambores graves, tímpanos, tons e ostinato), tocada em sincronia
  quando há chefe ou elite (AudioStreamSynchronized no AudioDirector).

Notas: (início em tempos, duração em tempos, nome). Os loops são renderizados em modo circular (synth.place).
"""

import numpy as np

import instruments as I
import synth as S

NOTE = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
QUAL = {"": [0, 4, 7], "m": [0, 3, 7], "7": [0, 4, 7, 10], "add9": [0, 4, 7, 14], "m7": [0, 3, 7, 10], "sus4": [0, 5, 7]}


def nm(s):
    """'F#4' → 66."""
    pc = NOTE[s[0]]
    i = 1
    while i < len(s) and s[i] in "#b":
        pc += 1 if s[i] == "#" else -1
        i += 1
    return pc + 12 * (int(s[i:]) + 1)


def chord(sym):
    """'D/F#' → (raiz pc, [intervalos], baixo pc)."""
    bass = None
    if "/" in sym:
        sym, b = sym.split("/")
        bass = nm(b + "0") % 12
    i = 1
    while i < len(sym) and sym[i] in "#b":
        i += 1
    root = nm(sym[:i] + "0") % 12
    ivs = QUAL[sym[i:]]
    return root, ivs, root if bass is None else bass


def tones_in(sym, lo, hi):
    root, ivs, _ = chord(sym)
    pcs = {(root + v) % 12 for v in ivs}
    return [m for m in range(lo, hi + 1) if m % 12 in pcs]


def parse(bars):
    """Lista de compassos, cada um 'ini dur nota; ...' → [(compasso, ini, dur, midi)]."""
    out = []
    for b, txt in enumerate(bars):
        for item in txt.split(";"):
            item = item.strip()
            if not item:
                continue
            a, d, n = item.split()
            out.append((b, float(a), float(d), nm(n)))
    return out


class Song:
    def __init__(self, sr, bpm, beats_per_bar, bars, seed):
        self.sr = sr
        self.spb = int(round(sr * 60.0 / bpm)) # quadros por tempo (inteiro: o loop fecha exato)
        self.bpb = beats_per_bar
        self.bars = bars
        self.n = self.spb * beats_per_bar * bars
        self.rng = np.random.default_rng(seed)
        self.tracks = {}

    def tr(self, name, gain=1.0, send=0.2):
        if name not in self.tracks:
            self.tracks[name] = {"buf": np.zeros((self.n, 2)), "gain": gain, "send": send}
        return self.tracks[name]["buf"]

    def at(self, bar, beat, jitter=0.0):
        j = self.rng.normal(0.0, jitter) if jitter > 0 else 0.0
        return int(round((bar * self.bpb + beat + j) * self.spb))

    def secs(self, beats):
        return beats * self.spb / self.sr

    def mix(self, ir, master_eq=None, peak=0.89, names=None):
        dry = np.zeros((self.n, 2))
        wet = np.zeros((self.n, 2))
        for k, t in self.tracks.items():
            if names is not None and k not in names:
                continue
            dry += t["buf"] * t["gain"]
            wet += t["buf"] * t["gain"] * t["send"]
        rev = np.zeros((self.n, 2))
        for c in range(2):
            rev[:, c] = S.convolve(wet[:, c], ir[:, c], circular=True)
        out = dry + rev
        if master_eq:
            out = master_eq(out)
        return out


def voice_lead(song, chords_per_bar, melody, lo, hi, step_beats, prev=None, avoid_unison=True):
    """Contracanto por condução de vozes: a cada `step_beats`, o tom do acorde mais perto do anterior, sem bater
    na mesma classe de altura da melodia daquele instante e de preferência uma 3ª/6ª abaixo dela."""
    mel_at = {}
    for b, a, d, m in melody:
        k = 0.0
        while k < d:
            mel_at[round((b * song.bpb + a + k) * 4)] = m
            k += 0.25
    out = []
    cur = prev if prev is not None else (lo + hi) // 2
    total = len(chords_per_bar) * song.bpb
    beat = 0.0
    while beat < total - 1e-6:
        bar = int(beat // song.bpb)
        sym = chords_per_bar[bar]
        cands = tones_in(sym, lo, hi)
        m = mel_at.get(round(beat * 4))
        best, score = cands[0], 1e9
        for c in cands:
            s = abs(c - cur)
            if m is not None:
                gap = m - c
                if avoid_unison and gap % 12 == 0:
                    s += 8
                if gap < 2:
                    s += 6
                if gap in (3, 4, 8, 9):
                    s -= 2
            if s < score:
                best, score = c, s
        out.append((bar, beat - bar * song.bpb, step_beats, best))
        cur = best
        beat += step_beats
    return out


# ================================================================== acampamento


def camp_music(sr=24000, seed=2026):
    song = Song(sr, 84.0, 3, 40, seed)
    rng = song.rng
    intro = ["G", "Cadd9", "Em", "D"]
    a = ["G", "D/F#", "Em", "C", "G", "Am", "D", "G"]
    b = ["Em", "C", "G", "D", "Em", "C", "Am", "D"]
    outro = ["G", "C", "Am", "D"]
    chords = intro + a + a + b + a + outro # 4 + 8 + 8 + 8 + 8 + 4 = 40
    flute_a = [
        "0 2 D5; 2 1 B4", "0 1.5 A4; 1.5 .5 B4; 2 1 A4", "0 1 G4; 1 1 B4; 2 1 E5", "0 2 E5; 2 1 D5",
        "0 1 D5; 1 1.5 G5; 2.5 .5 F#5", "0 1 E5; 1 1 C5; 2 1 A4", "0 1 C5; 1 .5 B4; 1.5 1.5 A4", "0 3 G4",
    ]
    flute_a2 = flute_a[:4] + ["0 1 D6; 1 1.5 G6; 2.5 .5 F#6", "0 1 E6; 1 1 C6; 2 1 A5", "0 1 C6; 1 .5 B5; 1.5 1.5 A5", "0 3 G5"]
    violin_b = [
        "0 1 G4; 1 2 B4", "0 1.5 C5; 1.5 .5 B4; 2 1 A4", "0 3 B4", "0 1 A4; 1 1 F#4; 2 1 D4",
        "0 1 E4; 1 1 G4; 2 1 B4", "0 2 E5; 2 1 D5", "0 1 C5; 1 1 B4; 2 1 A4", "0 2 A4; 2 1 F#4",
    ]
    # --- violão dedilhado (todos os compassos): baixo, médio, agudo, médio, baixo alternado, agudo
    gtr = song.tr("guitar", 0.55, 0.22)
    for bar, sym in enumerate(chords):
        root, ivs, bass_pc = chord(sym)
        bass = 40 + (bass_pc - 40) % 12 # Mi2..Ré#3
        fifth = bass + 7 if bass + 7 <= 52 else bass - 5
        mids = tones_in(sym, 55, 72)
        seq = [bass, mids[1], mids[-1], mids[2 % len(mids)], fifth, mids[-2]]
        vel = [1.0, 0.55, 0.7, 0.5, 0.8, 0.6]
        if bar >= len(chords) - 1:
            seq[-2:] = [fifth, mids[1]]
        for e, m in enumerate(seq):
            low = m < 53
            s = I.pluck(S.midi_hz(m), 2.6 if low else 1.8, sr, rng, bright=0.4 if low else 0.55, decay=1.4 if low else 1.0)
            S.place(gtr, s, song.at(bar, e * 0.5, 0.012), vel[e] * rng.uniform(0.85, 1.05), pan=-0.22 + (0.0 if low else 0.08))
    # corpo do violão
    for c in range(2):
        gtr[:, c] = S.eq(gtr[:, c], sr, [(110, 2.0, 4.0), (220, 2.5, 2.5), (2600, 1.0, -2.0)], lo=60, hi=7000)
    # --- flauta (A, A'' ; contracanto esparso em B)
    fl = song.tr("flute", 0.36, 0.3)
    for start, lines in ((4, flute_a), (12, flute_a), (28, flute_a2)):
        for bar, a0, d, m in parse(lines):
            s = I.flute(S.midi_hz(m), song.secs(d) + 0.12, sr, rng)
            S.place(fl, s, song.at(start + bar, a0, 0.008), rng.uniform(0.85, 1.0), pan=0.18)
    # nota final da flauta na coda (puxa de volta para o começo)
    S.place(fl, I.flute(S.midi_hz(nm("B5")), song.secs(5.5), sr, rng), song.at(37, 0.0), 0.55, pan=0.18)
    # --- violino: contracanto em A' e A'', melodia em B
    vn = song.tr("violin", 0.28, 0.38)
    mel_a = parse(flute_a)
    cnt = voice_lead(song, a, mel_a, 55, 69, 3.0)
    for start in (12, 28):
        for bar, a0, d, m in cnt:
            s = I.bowed(S.midi_hz(m), song.secs(d) + 0.25, sr, rng, bright=0.45, vib=0.005, attack=0.35)
            S.place(vn, s, song.at(start + bar, a0), 0.8, pan=0.38)
    for bar, a0, d, m in parse(violin_b):
        s = I.bowed(S.midi_hz(m), song.secs(d) + 0.2, sr, rng, bright=0.55, vib=0.006, attack=0.18)
        S.place(vn, s, song.at(20 + bar, a0, 0.006), 1.0, pan=0.3)
    flb = voice_lead(song, b, parse(violin_b), 72, 84, 3.0)
    for bar, a0, d, m in flb:
        if bar % 2 == 1:
            continue
        S.place(fl, I.flute(S.midi_hz(m), song.secs(d * 1.6), sr, rng, breath=0.09), song.at(20 + bar, a0), 0.42, pan=0.12)
    for c in range(2):
        vn[:, c] = S.eq(vn[:, c], sr, [(290, 1.5, 3.0), (480, 2.0, 2.0), (1200, 1.2, 1.5), (2800, 1.5, 3.0)], lo=180, hi=6500)
    # --- percussão leve: tambor de moldura e chocalho em A', B e A''
    dr = song.tr("drum", 0.5, 0.16)
    sh = song.tr("shaker", 0.12, 0.1)
    for bar in range(12, 36):
        S.place(dr, I.frame_drum(sr, rng), song.at(bar, 0.0, 0.006), 0.8 * rng.uniform(0.9, 1.0), pan=-0.05)
        if bar >= 20:
            S.place(dr, I.frame_drum(sr, rng, f0=96.0, decay=0.22, slap=0.45), song.at(bar, 2.0, 0.008), 0.45, pan=-0.05)
            if bar % 2 == 1:
                S.place(dr, I.frame_drum(sr, rng, f0=96.0, decay=0.2, slap=0.5), song.at(bar, 1.5, 0.008), 0.3, pan=-0.05)
        for e in range(6):
            acc = 1.0 if e in (0, 3) else 0.55
            S.place(sh, I.shaker(sr, rng), song.at(bar, e * 0.5, 0.01), acc * rng.uniform(0.75, 1.0), pan=0.45)
    ir = S.reverb_ir(np.random.default_rng(seed + 1), sr, t60=1.9, pre=0.02, damp=0.6, early=8, size=1.4)
    out = song.mix(ir)
    out = S.eq(out, sr, [(180, 1.0, 1.0), (3500, 0.6, 3.0)], lo=35) # +3 dB de presença: flauta e cordas no ar
    out = S.soft_limit(S.normalize(out, 0.83), 0.8, 0.95)
    return out, song


# ================================================================== run


RUN_CHORDS = (
    ["D", "D", "G", "A", "Bm", "G", "E", "A"]
    + ["Bm", "G", "D", "A", "Bm", "G", "Em", "A"]
    + ["D", "A", "Bm", "G", "D", "A", "G", "A", "D", "A", "Bm", "F#m", "G", "A", "G", "A"]
)
MEL_A = [
    "0 1.5 D4; 1.5 .5 F#4; 2 1 A4; 3 .5 A4; 3.5 .5 B4", "0 2 A4; 2 1 F#4; 3 1 D4",
    "0 1 G4; 1 1 B4; 2 1.5 D5; 3.5 .5 C#5", "0 1 B4; 1 1 A4; 2 2 E4",
    "0 1.5 F#4; 1.5 .5 B4; 2 1 D5; 3 1 C#5", "0 1 B4; 1 .5 A4; 1.5 .5 G4; 2 2 B4",
    "0 1 G#4; 1 1 B4; 2 1.5 E5; 3.5 .5 D5", "0 2 C#5; 2 1 A4; 3 1 E4",
]
MEL_B = [
    "0 2 F#5; 2 2 D5", "0 2 D5; 2 1 B4; 3 1 D5", "0 3 F#5; 3 1 E5", "0 2 E5; 2 1 C#5; 3 1 A4",
    "0 1 B4; 1 1 D5; 2 2 F#5", "0 2 G5; 2 2 D5", "0 1 E5; 1 1 G5; 2 2 B5", "0 3 A5",
]
MEL_C = [
    "0 1 D5; 1 .5 A4; 1.5 .5 D5; 2 1 F#5; 3 1 A5", "0 1.5 E5; 1.5 .5 C#5; 2 1 A4; 3 1 E5",
    "0 .5 D5; .5 .5 C#5; 1 1 B4; 2 1.5 F#5; 3.5 .5 E5", "0 1 D5; 1 1 B4; 2 2 G5",
    "0 1.5 F#5; 1.5 .5 E5; 2 1 D5; 3 1 A4", "0 1 C#5; 1 1 E5; 2 2 A5",
    "0 1 G5; 1 .5 F#5; 1.5 .5 E5; 2 1 D5; 3 1 B4", "0 1 C#5; 1 1 D5; 2 2 E5",
    "0 1 D5; 1 .5 A4; 1.5 .5 D5; 2 1 F#5; 3 1 A5", "0 1.5 E5; 1.5 .5 C#5; 2 1 A4; 3 1 E5",
    "0 .5 D5; .5 .5 E5; 1 1 F#5; 2 2 B5", "0 1 A5; 1 1 F#5; 2 2 C#5",
    "0 .5 B4; .5 .5 D5; 1 1 G5; 2 2 B5", "0 1.5 A5; 1.5 .5 G5; 2 1 F#5; 3 1 E5",
    "0 1 D5; 1 1 E5; 2 1 F#5; 3 1 G5", "0 2 A5; 2 1 E5; 3 1 C#5",
]


def section_gain(bar):
    """Dinâmica crescente: verso 0,72, subida de 0,8 a 1,0, refrão 1,0."""
    if bar < 8:
        return 0.72
    if bar < 16:
        return 0.8 + 0.2 * (bar - 8) / 7.0
    return 1.0


def run_music(sr=32000, seed=160):
    song = Song(sr, 160.0, 4, 32, seed)
    rng = song.rng
    ch = RUN_CHORDS
    mel_a, mel_b, mel_c = parse(MEL_A), parse(MEL_B), parse(MEL_C)
    # --- melodia: quadrada no verso, cordas na subida, metais (2 vozes) no refrão
    lead = song.tr("lead", 0.34, 0.2)
    for bar, a0, d, m in mel_a:
        S.place(lead, I.square_lead(S.midi_hz(m), song.secs(d) * 0.92, sr, rng), song.at(bar, a0, 0.004), 0.75, pan=0.05)
    strings = song.tr("strings", 0.3, 0.32)
    for bar, a0, d, m in mel_b:
        S.place(strings, I.bowed(S.midi_hz(m), song.secs(d) + 0.08, sr, rng, bright=0.75, voices=3, attack=0.06), song.at(8 + bar, a0), section_gain(8 + bar), pan=0.0)
    brass = song.tr("brass", 0.4, 0.22)
    for bar, a0, d, m in mel_c:
        s = I.brass(S.midi_hz(m), song.secs(d) * 0.95, sr, rng, bright=0.9, voices=2)
        S.place(brass, s, song.at(16 + bar, a0, 0.003), 1.0, pan=-0.05)
        # dobra uma oitava abaixo nas notas longas (peso heroico)
        if d >= 2:
            S.place(brass, I.brass(S.midi_hz(m - 12), song.secs(d) * 0.95, sr, rng, bright=0.6), song.at(16 + bar, a0), 0.45, pan=0.1)
    # --- contracanto: trompa/cordas graves por condução de vozes
    counter = song.tr("counter", 0.3, 0.28)
    cb = voice_lead(song, ch[8:16], mel_b, 57, 72, 1.0)
    for bar, a0, d, m in cb:
        S.place(counter, I.square_lead(S.midi_hz(m), song.secs(d) * 0.6, sr, rng, vib=0.0), song.at(8 + bar, a0), 0.55 * section_gain(8 + bar), pan=0.35)
    cc = voice_lead(song, ch[16:32], mel_c, 55, 69, 2.0)
    for bar, a0, d, m in cc:
        S.place(counter, I.bowed(S.midi_hz(m), song.secs(d) + 0.05, sr, rng, bright=0.55, voices=3, attack=0.05), song.at(16 + bar, a0), 0.9, pan=0.3)
        S.place(counter, I.brass(S.midi_hz(m), song.secs(d) * 0.9, sr, rng, bright=0.5), song.at(16 + bar, a0), 0.35, pan=0.3)
    # --- baixo: oom-pah no verso, colcheias na subida, oitavas no refrão
    bass = song.tr("bass", 0.62, 0.05)
    for bar, sym in enumerate(ch):
        root, ivs, _ = chord(sym)
        r = 38 + (root - 38) % 12 # Ré2..Dó#3
        g = section_gain(bar)
        if bar < 8:
            hits = [(0, r, 0.9), (2, r + 7 if r + 7 < 52 else r - 5, 0.9)]
        elif bar < 16:
            hits = [(e * 0.5, r + (12 if (bar >= 14 and e % 2 == 1) else 0), 0.45) for e in range(8)]
        else:
            hits = [(e * 0.5, r + (12 if e in (2, 6) else 0), 0.45) for e in range(8)]
        for a0, m, d in hits:
            S.place(bass, I.bass_pluck(S.midi_hz(m), song.secs(d), sr, rng, decay=0.5), song.at(bar, a0, 0.003), g * rng.uniform(0.9, 1.0), pan=0.0)
    # --- acordes: contratempos no verso; arpejo em semicolcheias na subida e no refrão; power chords no refrão
    comp = song.tr("comp", 0.22, 0.25)
    arp = song.tr("arp", 0.16, 0.3)
    chug = song.tr("chug", 0.2, 0.08)
    for bar, sym in enumerate(ch):
        mids = tones_in(sym, 62, 74)[:3]
        if bar < 8:
            for a0 in (1.0, 3.0):
                for m in mids:
                    S.place(comp, I.pluck(S.midi_hz(m), song.secs(0.5), sr, rng, bright=0.8, decay=0.25), song.at(bar, a0, 0.003), 0.55, pan=-0.3)
            continue
        ar = tones_in(sym, 64, 88)
        pat = [0, 1, 2, 3, 4, 3, 2, 1, 0, 1, 2, 3, 4, 5, 4, 2]
        for e in range(16):
            m = ar[pat[e] % len(ar)]
            S.place(arp, I.mallet(S.midi_hz(m), 0.4, sr, rng, decay=0.22), song.at(bar, e * 0.25), section_gain(bar) * (1.0 if e % 4 == 0 else 0.7), pan=0.45 if e % 2 else -0.15)
        if bar >= 16:
            root, ivs, _ = chord(sym)
            r = 40 + (root - 40) % 12
            fr = [S.midi_hz(r), S.midi_hz(r + 7), S.midi_hz(r + 12)]
            for e in range(8):
                long_ = e in (0, 3, 6)
                s = I.power_chord(fr, song.secs(0.5 if not long_ else 1.0), sr, rng, mute=0.22 if long_ else 0.09)
                S.place(chug, s, song.at(bar, e * 0.5, 0.002), 1.0 if long_ else 0.65, pan=-0.5 if e % 2 else 0.5)
    # --- bateria
    drums = song.tr("drums", 0.5, 0.12)
    cymb = song.tr("cymbals", 0.2, 0.15)
    for bar in range(32):
        g = section_gain(bar)
        if bar < 8:
            kicks, snares, ghost = [0, 2], [1, 3], []
        elif bar < 16:
            kicks = [0, 1, 2, 3] if bar >= 12 else [0, 2, 2.5]
            snares = [1, 3]
            ghost = [1.75, 3.75] if bar < 14 else []
        else:
            kicks = [0, 1.5, 2, 2.5] if bar % 2 else [0, 2, 2.5]
            snares, ghost = [1, 3], [3.75]
        for k in kicks:
            S.place(drums, I.kick(sr, rng), song.at(bar, k), g, pan=0.0)
        for s0 in snares:
            S.place(drums, I.snare(sr, rng), song.at(bar, s0, 0.002), 0.75 * g, pan=0.05)
        for s0 in ghost:
            S.place(drums, I.snare(sr, rng, decay=0.08), song.at(bar, s0), 0.25 * g, pan=0.05)
        # rufo de marcha nos dois últimos compassos da subida e virada no fim do refrão (volta para o verso)
        if bar in (14, 15):
            steps = 16 if bar == 14 else 32
            for e in range(steps):
                pos = e * 4.0 / steps
                cres = 0.25 + 0.75 * ((bar - 14) * 4 + pos) / 8.0
                S.place(drums, I.snare(sr, rng, decay=0.07), song.at(bar, pos), 0.6 * cres, pan=0.05)
        if bar in (23, 31):
            for e, (f0, pan) in enumerate([(180, -0.3), (180, -0.3), (140, 0.0), (140, 0.0), (105, 0.3), (105, 0.3), (80, 0.4), (80, 0.4)]):
                S.place(drums, I.tom(f0, sr, rng), song.at(bar, 2.0 + e * 0.25), 0.7, pan=pan)
        hat_g = 0.4 if bar < 8 else (0.55 if bar < 16 else 0.65)
        for e in range(8):
            open_ = bar >= 16 and e == 7
            S.place(cymb, I.hat(sr, rng, open_=open_), song.at(bar, e * 0.5, 0.003), hat_g * (1.0 if e % 2 == 0 else 0.7), pan=0.25)
        if bar in (0, 16, 20, 24, 28) or (bar == 8):
            S.place(cymb, I.crash(sr, rng), song.at(bar, 0.0), 0.8 if bar >= 16 else 0.5, pan=-0.35)
    ir = S.reverb_ir(np.random.default_rng(seed + 1), sr, t60=1.25, pre=0.015, damp=0.45, early=8)
    out = song.mix(ir)
    out = S.eq(out, sr, [(90, 1.2, 1.5), (3000, 0.8, 1.0)], lo=30)
    gain = 0.85 / np.max(np.abs(out))
    out = S.soft_limit(out * gain * 1.12, 0.78, 0.95)
    return out, song


def run_boss(song_ref, sr=32000, seed=161):
    """Camada de chefe: tambores graves, tímpanos, tons em semicolcheias e ostinato de metais graves."""
    song = Song(sr, 160.0, 4, 32, seed)
    assert song.n == song_ref.n
    rng = song.rng
    perc = song.tr("perc", 0.55, 0.18)
    low = song.tr("low", 0.35, 0.15)
    for bar, sym in enumerate(RUN_CHORDS):
        root, ivs, _ = chord(sym)
        r = 38 + (root - 38) % 12
        for a0 in (0.0, 2.5):
            S.place(perc, I.timpani(S.midi_hz(r), sr, rng), song.at(bar, a0), 0.8, pan=-0.1)
        S.place(perc, I.kick(sr, rng, f_hi=90.0, f_lo=38.0, decay=0.5, click=0.1), song.at(bar, 0.0), 0.9, pan=0.0)
        S.place(perc, I.kick(sr, rng, f_hi=90.0, f_lo=38.0, decay=0.4, click=0.1), song.at(bar, 1.5), 0.6, pan=0.0)
        for e in range(16):
            if e % 4 == 0:
                continue
            f0 = (160, 120, 90)[(e // 2) % 3]
            S.place(perc, I.tom(f0, sr, rng, decay=0.18), song.at(bar, e * 0.25, 0.002), 0.28 + 0.12 * (e % 2 == 1), pan=(-0.4, 0.0, 0.4)[(e // 2) % 3])
        for e, off in enumerate((0, 0, 7, 0, 12, 0, 7, 10 if bar % 2 else 7)):
            m = r - 12 + 12 + off
            S.place(low, I.brass(S.midi_hz(m), song.secs(0.4), sr, rng, bright=0.55), song.at(bar, e * 0.5), 0.55 if e % 2 else 0.8, pan=-0.2)
    ir = S.reverb_ir(np.random.default_rng(seed + 1), sr, t60=1.1, pre=0.012, damp=0.5, early=6)
    out = song.mix(ir)
    out = S.eq(out, sr, [(70, 1.0, 2.0)], lo=28, hi=9000)
    return S.soft_limit(S.normalize(out, 0.8), 0.78, 0.95)
