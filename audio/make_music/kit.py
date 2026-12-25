"""Shared tools for the BREACH music: time grid, oscillators, filters, rooms, loudness, files.
Everything is made from numpy and scipy, no samples. Loops wrap: what rings past the end is added to the start."""
import os
import subprocess

import numpy as np
from scipy import fft as sfft
from scipy import signal

SR = 48000
S16 = 6912                      # samples in a sixteenth note: a whole number, so every stem lines up to the sample
BEAT = 4 * S16
BAR = 16 * S16
BPM = SR * 60 / BEAT            # 104.1667
F = np.float32

NAMES = {'C': 0, 'D': 2, 'E': 4, 'F': 5, 'G': 7, 'A': 9, 'B': 11}


def midi(name):
    """'Bb3' -> 58"""
    n = NAMES[name[0]]
    i = 1
    while name[i] in '#b':
        n += 1 if name[i] == '#' else -1
        i += 1
    return n + 12 * (int(name[i:]) + 1)


def hz(note):
    m = midi(note) if isinstance(note, str) else note
    return 440.0 * 2 ** ((m - 69) / 12)


def rng(*seed):
    h = 2166136261
    for s in seed:
        for ch in str(s):
            h = ((h ^ ord(ch)) * 16777619) & 0xffffffff
    return np.random.default_rng(h)


def tt(seconds):
    return np.arange(int(seconds * SR)) / SR


def db(x):
    return 10 ** (x / 20)


# ---------------------------------------------------------------- oscillators

def phase_of(freq, n, start=0.0):
    if np.isscalar(freq):
        return (start + np.arange(n) * (freq / SR)) % 1.0, np.full(n, freq / SR)
    dt = freq[:n] / SR
    return (start + np.cumsum(dt) - dt[0]) % 1.0, dt


def _blep(ph, dt):
    y = np.zeros_like(ph)
    m = ph < dt
    t = ph[m] / dt[m]
    y[m] = t + t - t * t - 1
    m = ph > 1 - dt
    t = (ph[m] - 1) / dt[m]
    y[m] = t * t + t + t + 1
    return y


def saw(freq, n, start=0.0):
    ph, dt = phase_of(freq, n, start)
    return 2 * ph - 1 - _blep(ph, dt)


def pulse(freq, n, duty=0.5, start=0.0):
    ph, dt = phase_of(freq, n, start)
    ph2 = (ph + 1 - duty) % 1.0
    return (2 * ph - 1 - _blep(ph, dt)) - (2 * ph2 - 1 - _blep(ph2, dt)) - (1 - 2 * duty) * 0


def sine(freq, n, start=0.0):
    ph, _ = phase_of(freq, n, start)
    return np.sin(2 * np.pi * ph)


# ---------------------------------------------------------------- envelopes

def adsr(n, a, d, s, r, curve=3.0):
    """n is the held length in samples; the release comes after it."""
    na, nd, nr = int(a * SR), int(d * SR), int(r * SR)
    total = n + nr
    e = np.full(total, s, dtype=np.float64)
    na = min(na, n)
    if na:
        x = np.linspace(0, 1, na, endpoint=False)
        e[:na] = (1 - np.exp(-curve * x)) / (1 - np.exp(-curve))
    m = min(nd, n - na)
    if m > 0:
        x = np.arange(m) / max(nd, 1)
        e[na:na + m] = s + (1 - s) * np.exp(-4 * x)
        if m == nd:
            pass
    level = e[n - 1] if n > 0 else 0.0
    if nr:
        x = np.linspace(0, 1, nr)
        e[n:] = level * (np.exp(-5 * x) - np.exp(-5)) / (1 - np.exp(-5))
    return e


def fade(x, a=0.002, r=0.01):
    y = np.array(x, dtype=np.float64)
    na, nr = max(int(a * SR), 1), max(int(r * SR), 1)
    y[..., :na] *= np.linspace(0, 1, na)
    y[..., -nr:] *= np.linspace(1, 0, nr)
    return y


# ---------------------------------------------------------------- filters

def biquad(kind, fc, q=0.707, gain=0.0):
    w = 2 * np.pi * min(fc, SR * 0.49) / SR
    c, s = np.cos(w), np.sin(w)
    al = s / (2 * q)
    if kind == 'lp':
        b = [(1 - c) / 2, 1 - c, (1 - c) / 2]
        a = [1 + al, -2 * c, 1 - al]
    elif kind == 'hp':
        b = [(1 + c) / 2, -(1 + c), (1 + c) / 2]
        a = [1 + al, -2 * c, 1 - al]
    elif kind == 'bp':
        b = [al, 0, -al]
        a = [1 + al, -2 * c, 1 - al]
    elif kind == 'peak':
        A = 10 ** (gain / 40)
        b = [1 + al * A, -2 * c, 1 - al * A]
        a = [1 + al / A, -2 * c, 1 - al / A]
    elif kind in ('ls', 'hs'):
        A = 10 ** (gain / 40)
        k = 2 * np.sqrt(A) * al
        sgn = 1 if kind == 'ls' else -1
        b = [A * ((A + 1) - sgn * (A - 1) * c + k), sgn * 2 * A * ((A - 1) - sgn * (A + 1) * c),
             A * ((A + 1) - sgn * (A - 1) * c - k)]
        a = [(A + 1) + sgn * (A - 1) * c + k, -sgn * 2 * ((A - 1) + sgn * (A + 1) * c),
             (A + 1) + sgn * (A - 1) * c - k]
    b, a = np.array(b) / a[0], np.array(a) / a[0]
    return b, a


def filt(x, kind, fc, q=0.707, gain=0.0, times=1):
    b, a = biquad(kind, fc, q, gain)
    for _ in range(times):
        x = signal.lfilter(b, a, x)
    return x


def lp(x, fc, q=0.707, times=1):
    return filt(x, 'lp', fc, q, times=times)


def hp(x, fc, q=0.707, times=1):
    return filt(x, 'hp', fc, q, times=times)


def bp(x, fc, q=1.0, times=1):
    return filt(x, 'bp', fc, q, times=times)


def peak(x, fc, gain, q=0.8):
    return filt(x, 'peak', fc, q, gain)


def sweep(x, cut, q=0.8, kind='lp', times=1, block=64):
    """A filter whose cutoff (array in Hz) moves. State is carried from block to block."""
    n = len(x)
    y = np.empty(n)
    zi = [np.zeros(2) for _ in range(times)]
    for i in range(0, n, block):
        c = cut[min(i + block // 2, n - 1)]
        b, a = biquad(kind, max(c, 20.0), q)
        s = x[i:i + block]
        for k in range(times):
            s, zi[k] = signal.lfilter(b, a, s, zi=zi[k])
        y[i:i + block] = s
    return y


def drive(x, amount, over=2):
    """Saturation with 2x oversampling, level matched for a full-scale input."""
    if over > 1:
        u = signal.resample_poly(x, over, 1)
        u = np.tanh(u * amount) / np.tanh(amount)
        return signal.resample_poly(u, 1, over)[:len(x)]
    return np.tanh(x * amount) / np.tanh(amount)


def tone(x, points):
    """Zero-phase tone shaping on a loop (circular): points = [(Hz, dB), ...], drawn as a smooth curve over log frequency."""
    n = x.shape[-1]
    fr = np.fft.rfftfreq(n, 1 / SR)
    lf = np.log2(np.maximum(fr, 5.0))
    px = np.log2([p[0] for p in points])
    py = np.array([p[1] for p in points], dtype=float)
    from scipy.interpolate import PchipInterpolator
    g = PchipInterpolator(px, py, extrapolate=False)(np.clip(lf, px[0], px[-1]))
    spec = sfft.rfft(x, axis=-1, workers=1) * 10 ** (g / 20)
    return sfft.irfft(spec, n, axis=-1, workers=1)


# ---------------------------------------------------------------- noise

def noise(n, seed, colour=0.0):
    """colour 0 white, -1 pink-ish (3 dB/oct), -2 brown (6 dB/oct)"""
    w = rng(seed).normal(size=n)
    if colour == 0:
        return w
    spec = sfft.rfft(w)
    f = np.maximum(np.fft.rfftfreq(n, 1 / SR), 20.0)
    y = sfft.irfft(spec * (f / 1000.0) ** (colour / 2), n)
    return y / np.std(y)


def slow(n, rate, seed, lo=0.0, hi=1.0):
    """A wandering control curve that joins up at its ends. rate = changes a second."""
    k = max(int(round(n / SR * rate)), 2)
    pts = rng(seed, 'slow').uniform(0, 1, k)
    from scipy.interpolate import CubicSpline
    x = np.arange(k + 1) / k
    cs = CubicSpline(x, np.append(pts, pts[0]), bc_type='periodic')
    m = max(n // 256, 2)
    small = cs(np.arange(m + 1) / m)
    y = np.interp(np.arange(n) / n, np.arange(m + 1) / m, small)
    return lo + (hi - lo) * np.clip(y, 0, 1)


# ---------------------------------------------------------------- rooms

def make_room(seconds, t60, seed, predelay=0.012, early=(), size=1.0, width=1.0, build=0.02):
    """A stereo room out of shaped noise. t60: [(Hz, seconds)...]"""
    n = int(seconds * SR)
    r = rng(seed, 'room')
    out = np.zeros((2, n))
    edges = [p[0] for p in t60]
    t = np.arange(n) / SR
    mid = r.normal(size=n)
    for ch in range(2):
        side = r.normal(size=n)
        w = np.sqrt(1 - 0.5 * width) * mid + np.sqrt(0.5 * width) * side * (1 if ch == 0 else 1)
        spec = sfft.rfft(w)
        f = np.fft.rfftfreq(n, 1 / SR)
        for i, (fc, sec) in enumerate(t60):
            lo = 0 if i == 0 else np.sqrt(edges[i - 1] * fc)
            hi = SR if i == len(t60) - 1 else np.sqrt(fc * edges[i + 1])
            band = np.zeros_like(spec)
            m = (f >= lo) & (f < hi)
            band[m] = spec[m]
            out[ch] += sfft.irfft(band, n) * np.exp(-6.908 * t / sec)
    out *= 1 - np.exp(-t / build)
    k = int(predelay * SR)
    out = np.concatenate([np.zeros((2, k)), out], axis=1)[:, :n]
    out /= np.sqrt(np.sum(out ** 2) / 2)
    for (ms, g, pan) in early:
        i = int(ms * size * SR / 1000)
        if i < n:
            out[0, i] += g * np.cos((pan + 1) * np.pi / 4)
            out[1, i] += g * np.sin((pan + 1) * np.pi / 4)
    return out


def ring(x, room):
    """Circular reverb: the tail of a loop falls onto its own start."""
    n = x.shape[-1]
    h = room
    if h.shape[1] > n:
        k = int(np.ceil(h.shape[1] / n))
        h = np.pad(h, ((0, 0), (0, k * n - h.shape[1]))).reshape(2, k, n).sum(axis=1)
    if x.ndim == 1:
        x = np.stack([x, x])
    return sfft.irfft(sfft.rfft(x, axis=-1) * sfft.rfft(h, n, axis=-1), n, axis=-1)


def reverb_once(x, room):
    """Ordinary reverb for a one-shot: the result is longer than the input."""
    if x.ndim == 1:
        x = np.stack([x, x])
    return np.stack([signal.oaconvolve(x[c], room[c]) for c in range(2)])


# ---------------------------------------------------------------- a tape to place sounds on

class Tape:
    """A stereo loop of a whole number of bars. Sounds that run past the end wrap round to the start."""

    def __init__(self, bars=None, samples=None, wrap=True):
        self.n = samples if samples is not None else int(bars * BAR)
        self.x = np.zeros((2, self.n), dtype=np.float64)
        self.wrap = wrap

    def add(self, snd, at, gain=1.0, pan=0.0):
        """at in samples. pan -1..1 for a mono sound."""
        at = int(round(at))
        s = np.asarray(snd, dtype=np.float64)
        if s.ndim == 1:
            a = (pan + 1) * np.pi / 4
            s = np.stack([s * np.cos(a) * 1.18921, s * np.sin(a) * 1.18921])
        s = s * gain
        if at < 0:
            if self.wrap:
                at %= self.n
            else:
                s = s[:, -at:]
                at = 0
        i = 0
        L = s.shape[1]
        while i < L:
            if at >= self.n:
                if not self.wrap:
                    return
                at -= self.n
            m = min(L - i, self.n - at)
            self.x[:, at:at + m] += s[:, i:i + m]
            i += m
            at += m

    def step(self, snd, bar, s16, gain=1.0, pan=0.0, late=0.0):
        self.add(snd, bar * BAR + s16 * S16 + late * SR, gain, pan)


# ---------------------------------------------------------------- loudness and level

def _kweight(x):
    b1 = [1.53512485958697, -2.69169618940638, 1.19839281085285]
    a1 = [1.0, -1.69065929318241, 0.73248077421585]
    b2 = [1.0, -2.0, 1.0]
    a2 = [1.0, -1.99004745483398, 0.99007225036621]
    return signal.lfilter(b2, a2, signal.lfilter(b1, a1, x))


def loud_blocks(x, win=0.4, hop=0.1):
    if x.ndim == 1:
        x = np.stack([x, x]) / np.sqrt(2)
    k = np.stack([_kweight(c) for c in x])
    p = np.sum(k ** 2, axis=0)
    c = np.concatenate([[0], np.cumsum(p)])
    w, h = int(win * SR), int(hop * SR)
    i = np.arange(0, len(p) - w + 1, h)
    if len(i) == 0:
        return np.array([-0.691 + 10 * np.log10(np.mean(p) + 1e-12)])
    return -0.691 + 10 * np.log10((c[i + w] - c[i]) / w + 1e-12)


def lufs(x):
    b = loud_blocks(x)
    g = b[b > -70]
    if len(g) == 0:
        return -99.0
    m = 10 * np.log10(np.mean(10 ** (g / 10)))
    g = g[g > m - 10]
    return 10 * np.log10(np.mean(10 ** (g / 10)))


def true_peak(x):
    x = np.atleast_2d(x)
    return max(20 * np.log10(np.max(np.abs(signal.resample_poly(c, 4, 1))) + 1e-12) for c in x)


def gain_ride(level, attack, release):
    """Smooth a gain curve (linear, <= 1): quick down, slow up. Worked out on a coarse grid."""
    y = np.empty_like(level)
    g = 1.0
    ca, cr = attack, release
    for i, v in enumerate(level):
        g += (v - g) * (ca if v < g else cr)
        y[i] = g
    return y


def squeeze(x, thresh_db, ratio, attack=0.01, release=0.15, makeup=0.0, loop=True, key=None):
    """A gentle compressor, both channels together. On a loop it runs round twice so the seam matches."""
    k = x if key is None else key
    hop = 48
    p = np.max(np.abs(k), axis=0)
    n = len(p) // hop
    env = np.sqrt(np.mean(k[:, :n * hop].reshape(2, n, hop) ** 2, axis=(0, 2)) * 2 + 1e-12)
    lev = 20 * np.log10(env)
    over = np.maximum(lev - thresh_db, 0)
    want = 10 ** (-(over * (1 - 1 / ratio)) / 20)
    ca, cr = 1 - np.exp(-hop / SR / attack), 1 - np.exp(-hop / SR / release)
    if loop:
        want = np.concatenate([want, want])
    g = gain_ride(want, ca, cr)
    if loop:
        g = g[n:]
    gg = np.interp(np.arange(x.shape[1]), (np.arange(n) + 0.5) * hop, g, period=n * hop if loop else None)
    return x * gg * db(makeup)


def ceiling(x, limit_db=-1.8, loop=True):
    """Look-ahead limiter: never above the ceiling, no pumping of the seam."""
    from scipy.ndimage import minimum_filter1d, uniform_filter1d
    lim = db(limit_db)
    p = np.max(np.abs(x), axis=0)
    if np.max(p) <= lim:
        return x
    want = np.minimum(1.0, lim / np.maximum(p, 1e-9))
    w = int(0.004 * SR)
    mode = 'wrap' if loop else 'nearest'
    g = minimum_filter1d(want, 2 * w + 1, mode=mode)
    # slow release: a running minimum with several longer windows, averaged
    g2 = uniform_filter1d(minimum_filter1d(want, int(0.05 * SR), mode=mode), int(0.05 * SR), mode=mode)
    g = np.minimum(uniform_filter1d(g, 2 * w + 1, mode=mode), np.maximum(g2, 0))
    g = np.minimum(g, uniform_filter1d(minimum_filter1d(want, 2 * w + 1, mode=mode), 2 * w + 1, mode=mode))
    return x * g


# ---------------------------------------------------------------- files

def save_ogg(path, x, q=6):
    x = np.atleast_2d(np.asarray(x))
    os.makedirs(os.path.dirname(path), exist_ok=True)
    raw = (np.clip(x.T, -1, 1).astype('<f4')).tobytes()
    ch = x.shape[0]
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ar', str(SR), '-ac', str(ch), '-i', '-',
                    '-c:a', 'libvorbis', '-q:a', str(q), '-map_metadata', '-1', path], input=raw, check=True)


def load_any(path):
    p = subprocess.run(['ffprobe', '-v', 'error', '-show_entries', 'stream=channels', '-of', 'csv=p=0', path],
                       capture_output=True, text=True)
    ch = int(p.stdout.strip().split('\n')[0])
    r = subprocess.run(['ffmpeg', '-v', 'error', '-i', path, '-f', 'f32le', '-ar', str(SR), '-'], capture_output=True)
    return np.frombuffer(r.stdout, dtype='<f4').reshape(-1, ch).T.astype(np.float64)
