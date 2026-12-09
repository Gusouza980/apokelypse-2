"""Peças de síntese do som do jogo (plano docs/plans/2026-12-08-som.md).

Tudo vetorizado com numpy. Duas ideias seguram os loops sem emenda:
- Renderização CIRCULAR: um loop tem N quadros exatos; nota, estalo ou gota que passa do fim volta pelo começo
  (`place`), e reverb e filtros são feitos por FFT do tamanho N (convolução circular). O sinal é periódico de
  verdade, então o último quadro emenda no primeiro sem degrau.
- Osciladores contínuos de um loop (grilo, zumbido, drone) usam `loop_freq`: a frequência é arredondada para um
  número inteiro de ciclos em N quadros.

Sons de uma vez só (trovão, grito, coruja) usam os mesmos filtros com folga de zeros no fim (`circular=False`).
"""

import struct
import wave

import numpy as np

TAU = 2.0 * np.pi


# ------------------------------------------------------------------ utilidades


def midi_hz(m):
    return 440.0 * 2.0 ** ((np.asarray(m, dtype=float) - 69.0) / 12.0)


def db(x):
    return 20.0 * np.log10(max(float(x), 1e-12))


def loop_freq(f, n, sr):
    """Frequência mais próxima de `f` com número inteiro de ciclos em `n` quadros."""
    return max(1.0, round(f * n / sr)) * sr / n


def env_ar(n, sr, attack, release):
    """Envelope linear: sobe em `attack` s, fica, e desce nos últimos `release` s dos n quadros."""
    t = np.arange(n) / sr
    a = np.clip(t / max(attack, 1e-5), 0.0, 1.0)
    r = np.clip((n / sr - t) / max(release, 1e-5), 0.0, 1.0)
    return a * r


def place(buf, sig, start, gain=1.0, pan=None, circular=True):
    """Soma `sig` em `buf` a partir do quadro `start`; com `circular`, o que passa do fim volta pelo começo.
    `buf` mono (n,) ou estéreo (n, 2). `pan` em -1..1 (lei de potência constante) para buf estéreo e sig mono."""
    n = buf.shape[0]
    s = np.asarray(sig, dtype=float) * gain
    if buf.ndim == 2 and s.ndim == 1:
        p = 0.0 if pan is None else float(pan)
        ang = (p + 1.0) * np.pi / 4.0
        s = np.stack([s * np.cos(ang), s * np.sin(ang)], axis=1)
    start = int(start)
    if circular:
        start %= n
        m = s.shape[0]
        pos = 0
        while pos < m:
            at = (start + pos) % n
            k = min(m - pos, n - at)
            buf[at:at + k] += s[pos:pos + k]
            pos += k
    else:
        if start >= n:
            return
        k = min(s.shape[0], n - start)
        if start < 0:
            s = s[-start:]
            k = min(s.shape[0], n)
            start = 0
        buf[start:start + k] += s[:k]


# ------------------------------------------------------------------ filtros por FFT


def _gain_lp(f, fc, order=2):
    return 1.0 / np.sqrt(1.0 + (f / fc) ** (2 * order))


def _gain_hp(f, fc, order=2):
    with np.errstate(divide="ignore"):
        g = 1.0 / np.sqrt(1.0 + (fc / np.maximum(f, 1e-6)) ** (2 * order))
    return g


def _gain_peak(f, fc, q, gain_db):
    """Pico (ou vale) em fc, largura pelo Q, em dB."""
    with np.errstate(divide="ignore", invalid="ignore"):
        x = np.maximum(f, 1e-6) / fc
        shape = 1.0 / (1.0 + (q * (x - 1.0 / x)) ** 2)
    return 10.0 ** (gain_db * shape / 20.0)


def _gain_bp(f, fc, q):
    with np.errstate(divide="ignore", invalid="ignore"):
        x = np.maximum(f, 1e-6) / fc
        return 1.0 / np.sqrt(1.0 + (q * (x - 1.0 / x)) ** 2)


def spec(x, sr, gain_fn, circular=True, pad=0.0):
    """Aplica um filtro de fase zero dado como ganho(f) por FFT. Sem `circular`, acolchoa `pad` s de zeros."""
    x = np.asarray(x, dtype=float)
    n = x.shape[0]
    m = n if circular else n + int(pad * sr) + 1024
    X = np.fft.rfft(x, m, axis=0)
    f = np.fft.rfftfreq(m, 1.0 / sr)
    g = gain_fn(f)
    if X.ndim == 2:
        g = g[:, None]
    y = np.fft.irfft(X * g, m, axis=0)
    return y if not circular else y[:n]


def lowpass(x, sr, fc, order=2, circular=True):
    return spec(x, sr, lambda f: _gain_lp(f, fc, order), circular)


def highpass(x, sr, fc, order=2, circular=True):
    return spec(x, sr, lambda f: _gain_hp(f, fc, order), circular)


def bandpass(x, sr, lo, hi, order=2, circular=True):
    return spec(x, sr, lambda f: _gain_hp(f, lo, order) * _gain_lp(f, hi, order), circular)


def eq(x, sr, peaks, lo=None, hi=None, circular=True):
    """Equalização: lista de (fc, Q, dB) mais corte de graves (`lo`) e agudos (`hi`) opcionais."""
    def g(f):
        out = np.ones_like(f)
        for fc, q, gdb in peaks:
            out *= _gain_peak(f, fc, q, gdb)
        if lo:
            out *= _gain_hp(f, lo, 2)
        if hi:
            out *= _gain_lp(f, hi, 2)
        return out
    return spec(x, sr, g, circular)


def resonate(x, sr, fc, q, circular=True):
    return spec(x, sr, lambda f: _gain_bp(f, fc, q), circular)


# ------------------------------------------------------------------ ruídos (periódicos por construção)


def noise(rng, n, color="white", channels=1):
    """Ruído periódico em n quadros: branco, rosa (1/f) ou marrom (1/f²), normalizado a RMS 1."""
    shape = (n,) if channels == 1 else (n, channels)
    w = rng.standard_normal(shape)
    if color == "white":
        return w / (np.std(w) + 1e-12)
    X = np.fft.rfft(w, axis=0)
    k = np.arange(X.shape[0], dtype=float)
    k[0] = 1.0
    p = 0.5 if color == "pink" else 1.0
    g = 1.0 / k ** p
    g[0] = 0.0
    if X.ndim == 2:
        g = g[:, None]
    y = np.fft.irfft(X * g, n, axis=0)
    return y / (np.std(y) + 1e-12)


def slow_curve(rng, n, sr, rate_hz, lo=0.0, hi=1.0):
    """Curva lenta e aleatória (ruído passa-baixa em `rate_hz`), periódica, mapeada em lo..hi."""
    w = rng.standard_normal(n)
    y = spec(w, sr, lambda f: np.exp(-(f / rate_hz) ** 2))
    y = (y - y.min()) / (y.max() - y.min() + 1e-12)
    return lo + (hi - lo) * y


# ------------------------------------------------------------------ espaço


def reverb_ir(rng, sr, t60=1.6, pre=0.012, damp=0.5, stereo=True, early=6, size=1.0):
    """Resposta ao impulso sintética: reflexões iniciais + cauda de ruído decaindo, mais curta nos agudos."""
    n = int((t60 * 1.15 + pre) * sr)
    ch = 2 if stereo else 1
    t = np.arange(n) / sr
    tail = np.zeros((n, ch))
    bands = [(0, 400, 1.0), (400, 2500, 0.8), (2500, 6000, 0.55 + 0.25 * (1 - damp)), (6000, sr / 2, 0.3 + 0.3 * (1 - damp))]
    for lo, hi, k in bands:
        w = rng.standard_normal((n, ch))
        w = spec(w, sr, lambda f, lo=lo, hi=hi: ((f >= lo) & (f < hi)).astype(float))
        tail += w * np.exp(-6.9 * t / (t60 * k))[:, None]
    tail *= np.clip((t - pre) / 0.02, 0.0, 1.0)[:, None]
    for _ in range(early):
        at = int((pre + rng.uniform(0.003, 0.045) * size) * sr)
        if at < n:
            tail[at] += rng.uniform(-1, 1, ch) * 2.5
    tail /= np.sqrt(np.sum(tail ** 2) / ch) + 1e-12
    return tail if stereo else tail[:, 0]


def convolve(x, ir, circular=True):
    """Convolução por FFT. `x` mono ou estéreo; `ir` estéreo (m, 2) espalha um sinal mono em estéreo."""
    x = np.asarray(x, dtype=float)
    n = x.shape[0]
    m = n if circular else n + ir.shape[0]
    size = m
    if x.ndim == 1 and ir.ndim == 2:
        X = np.fft.rfft(x, size)[:, None]
    else:
        X = np.fft.rfft(x, size, axis=0)
    if circular and ir.shape[0] > n:
        ir = ir[:n]
    H = np.fft.rfft(ir, size, axis=0)
    if X.ndim == 2 and H.ndim == 1:
        H = H[:, None]
    return np.fft.irfft(X * H, size, axis=0)


def add_reverb(x, ir, wet, circular=True):
    """Mistura seco + molhado. Mono com IR estéreo vira estéreo."""
    y = convolve(x, ir, circular) * wet
    dry = np.asarray(x, dtype=float)
    if dry.ndim == 1 and y.ndim == 2:
        dry = np.stack([dry, dry], axis=1)
    n = y.shape[0]
    out = np.zeros_like(y)
    out[:dry.shape[0]] += dry
    out += y
    return out[:n]


def soft_limit(x, thresh=0.85, ceil=0.97):
    """Limitador sem memória (curva suave acima de `thresh`): não quebra a periodicidade do loop."""
    a = np.abs(x)
    over = a > thresh
    y = x.copy()
    k = ceil - thresh
    y[over] = np.sign(x[over]) * (thresh + k * np.tanh((a[over] - thresh) / k))
    return y


def normalize(x, peak=0.89):
    m = np.max(np.abs(x))
    return x * (peak / m) if m > 0 else x


def fade(x, sr, fin=0.0, fout=0.0):
    y = x.copy()
    n = y.shape[0]
    a = min(int(fin * sr), n)
    b = min(int(fout * sr), n // 2)
    if a > 0:
        r = np.linspace(0.0, 1.0, a)
        y[:a] *= r if y.ndim == 1 else r[:, None]
    if b > 0:
        r = np.linspace(1.0, 0.0, b)
        y[n - b:] *= r if y.ndim == 1 else r[:, None]
    return y


# ------------------------------------------------------------------ gravação


def write_wav(path, x, sr, loop=False, seed=0):
    """WAV PCM 16 bits com pontilhado TPDF de seed fixa. `loop`: grava o bloco `smpl` (loop do quadro 0 ao fim),
    que o importador do Godot lê no modo "Detect From WAV"."""
    x = np.asarray(x, dtype=float)
    if x.ndim == 1:
        x = x[:, None]
    ch = x.shape[1]
    r = np.random.default_rng(seed)
    d = (r.random(x.shape) - r.random(x.shape)) / 32768.0
    q = np.clip(np.round((x + d) * 32767.0), -32767, 32767).astype("<i2")
    n = q.shape[0]
    with wave.open(path, "wb") as w:
        w.setnchannels(ch)
        w.setsampwidth(2)
        w.setframerate(sr)
        w.writeframes(q.tobytes())
    if loop:
        smpl = struct.pack("<9I", 0, 0, int(1e9 / sr), 60, 0, 0, 0, 1, 0)
        smpl += struct.pack("<6I", 0, 0, 0, n - 1, 0, 0)
        with open(path, "r+b") as f:
            f.seek(0, 2)
            f.write(b"smpl" + struct.pack("<I", len(smpl)) + smpl)
            size = f.tell()
            f.seek(4)
            f.write(struct.pack("<I", size - 8))
    return n
