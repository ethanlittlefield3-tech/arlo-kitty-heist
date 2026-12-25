"""The small synthesis kit every BREACH sound is made with. No recordings: only numbers.

Layers are plain float arrays at 44.1 kHz. A sound is a Mix of layers; `master` brings it to its role's loudness.
Loops are made in a circle (noise, filters, grains and oscillators all wrap), so they have no seam to hide.
"""
import numpy as np
from scipy import signal
from scipy import fft as sfft
from scipy.ndimage import map_coordinates, minimum_filter1d, uniform_filter1d

SR = 44100
TAU = 2 * np.pi
SOUNDS = {}


def sound(name, n=1, role="hit", loop=False, stereo=False, sets=None, wav=False, tone="", room=None):
    """Registers a recipe: fn(r, v, s) with a seeded Rand, the variation's number and the size set ('s', 'm', 'l' or '').
    tone: which balance of lows and highs it is brought towards (TONES; None = leave it), room: how much of a place is around it."""
    first = role if isinstance(role, str) else "big"
    if tone == "":
        tone = None if loop else {"huge": "blast", "big": "blow", "hit": "blow", "step": "step"}.get(first)
    if room is None:
        room = 0.0 if loop or first in ("ui", "tick") else 1.0

    def deco(fn):
        SOUNDS[name] = dict(fn=fn, n=n, role=role, loop=loop, stereo=stereo, sets=sets or ("",), wav=wav, tone=tone, room=room)
        return fn
    return deco


# ---------------------------------------------------------------- basics

def N(sec):
    return max(1, int(round(sec * SR)))


def LN(sec):
    """A loop's length: a multiple of 1024 samples."""
    return max(1024, int(round(sec * SR / 1024)) * 1024)


def T(n):
    return np.arange(n) / SR


def dB(x):
    return 10.0 ** (x / 20.0)


def role_of(d, s):
    """A sound's role; a dict when its sizes play different parts."""
    return d["role"][s] if isinstance(d["role"], dict) else d["role"]


def norm(x, peak=1.0):
    m = np.max(np.abs(x)) if len(x) else 0
    return x * (peak / m) if m > 1e-12 else x


def rms(x):
    return float(np.sqrt(np.mean(x * x) + 1e-20))


class Rand:
    def __init__(self, seed):
        self.g = np.random.default_rng(seed)

    def u(self, a, b):
        return float(self.g.uniform(a, b))

    def lu(self, a, b):
        return float(np.exp(self.g.uniform(np.log(a), np.log(b))))

    def near(self, x, part=0.06):
        return x * (1 + self.u(-part, part))

    def i(self, a, b):
        return int(self.g.integers(a, b + 1))

    def pick(self, seq):
        return seq[int(self.g.integers(len(seq)))]

    def white(self, n):
        return self.g.standard_normal(n)


class Mix:
    def __init__(self, dur=0.1, n=None, loop=False):
        self.x = np.zeros(n if n else N(dur))
        self.loop = loop

    def add(self, y, db=0.0, at=0.0):
        i = int(round(at * SR))
        y = np.asarray(y) * dB(db)
        if self.loop:
            idx = (i + np.arange(len(y))) % len(self.x)
            np.add.at(self.x, idx, y)
            return self
        if i < 0:
            y = y[-i:]
            i = 0
        if i + len(y) > len(self.x):
            self.x = np.concatenate([self.x, np.zeros(i + len(y) - len(self.x))])
        self.x[i:i + len(y)] += y
        return self


def seg(n, *pts):
    """Straight lines through (seconds, value) points."""
    t, v = zip(*pts)
    return np.interp(T(n), t, v)


def segx(n, *pts):
    """The same, but even in ratio (for pitches and cutoffs)."""
    t, v = zip(*pts)
    return np.exp(np.interp(T(n), t, np.log(np.maximum(v, 1e-6))))


def ad(n, att, t60):
    """Fast rise, exponential fall (60 dB in t60 seconds)."""
    t = T(n)
    return (1 - np.exp(-t / max(att, 1e-5))) * 10 ** (-3 * t / t60)


def bump(n, top, a=2.0, b=2.0):
    """A swell with its top at `top` seconds, zero at both ends."""
    t = T(n) / (n / SR)
    p = np.clip(top / (n / SR), 0.02, 0.98)
    x = np.where(t < p, t / p, (1 - t) / (1 - p))
    return np.where(t < p, np.sin(x * np.pi / 2) ** a, np.sin(x * np.pi / 2) ** b)


def drift(r, n, rate, lo=0.0, hi=1.0):
    """A slow random curve between lo and hi, about `rate` moves a second. Wraps."""
    f = sfft.rfftfreq(n, 1 / SR)
    x = sfft.irfft(sfft.rfft(r.white(n)) * np.exp(-(f / rate) ** 2) * (f > 0), n)
    x = x / (np.std(x) + 1e-12)
    from scipy.special import ndtr
    return lo + (hi - lo) * ndtr(x)


# ---------------------------------------------------------------- noise and filters

def noise(r, n, lo=None, hi=None, tilt=0.0, order=2):
    """Noise with a slope (dB per octave) and soft edges, rms 1. Wraps."""
    f = sfft.rfftfreq(n, 1 / SR)
    ff = np.maximum(f, 8.0)
    g = (ff / 1000.0) ** (tilt / 6.0206)
    if lo:
        g = g / np.sqrt(1 + (lo / ff) ** (2 * order))
    if hi:
        g = g / np.sqrt(1 + (ff / hi) ** (2 * order))
    g[0] = 0
    x = sfft.irfft(sfft.rfft(r.white(n)) * g, n)
    return x / rms(x)


def _sos(kind, f, order):
    return signal.butter(order, np.clip(np.asarray(f) / (SR / 2), 1e-4, 0.98), kind, output="sos")


def lp(x, f, order=2, loop=False):
    return _run(_sos("low", f, order), x, loop)


def hp(x, f, order=2, loop=False):
    return _run(_sos("high", f, order), x, loop)


def bp(x, lo, hi, order=2, loop=False):
    return _run(_sos("band", [lo, hi], order), x, loop)


def _run(sos, x, loop):
    if loop:
        return signal.sosfilt(sos, np.tile(x, 2))[len(x):]
    return signal.sosfilt(sos, x)


def eq(x, f, gain_db, q=1.0, loop=False):
    """One bell of an equaliser."""
    a = 10 ** (gain_db / 40)
    w = TAU * f / SR
    al = np.sin(w) / (2 * q)
    b = np.array([1 + al * a, -2 * np.cos(w), 1 - al * a])
    c = np.array([1 + al / a, -2 * np.cos(w), 1 - al / a])
    if loop:
        return signal.lfilter(b / c[0], c / c[0], np.tile(x, 2))[len(x):]
    return signal.lfilter(b / c[0], c / c[0], x)


def shape(x, gain, win=1024, loop=False):
    """A filter that moves: gain(f, t) gives the loudness of each frequency at each moment."""
    n = len(x)
    hop = win // 4
    w = np.sqrt(signal.windows.hann(win, sym=False))
    y = np.pad(x, (win, win), mode="wrap" if loop else "constant")
    starts = np.arange(0, n + win, hop)
    idx = starts[:, None] + np.arange(win)
    X = sfft.rfft(y[idx] * w, axis=1)
    f = np.maximum(sfft.rfftfreq(win, 1 / SR), 10.0)[None, :]
    t = ((starts - win / 2) / SR)[:, None]
    if loop:
        t = np.mod(t, n / SR)
    else:
        t = np.clip(t, 0, n / SR)
    Y = sfft.irfft(X * gain(f, t), win, axis=1) * w
    out = np.zeros(len(y) + win)
    for k in range(4):
        # every fourth frame does not overlap, so they can be laid down in one go
        rows = Y[k::4]
        s = starts[k]
        out[s:s + rows.size] += rows.reshape(-1)[:len(out) - s]
    return out[win:win + n] / 2.0


def curve(*pts):
    """A function of time through points, even in ratio: for the moving filters."""
    t, v = zip(*pts)
    lv = np.log(np.asarray(v, float))
    return lambda x: np.exp(np.interp(x, t, lv))


def sweep_lp(x, fc, order=2, loop=False, win=1024):
    return shape(x, lambda f, t: 1 / np.sqrt(1 + (f / fc(t)) ** (2 * order)), win, loop)


def sweep_bp(x, fc, q=2.0, loop=False, win=1024, order=1.0):
    return shape(x, lambda f, t: (1 / (1 + (q * (f / fc(t) - fc(t) / f)) ** 2)) ** (0.5 * order), win, loop)


def formants(x, tracks, loop=False, floor=0.02, win=2048):
    """Vowel-like resonances: tracks = [(fc(t), width in Hz, gain)]."""
    def g(f, t):
        out = np.full(np.broadcast_shapes(f.shape, t.shape), floor)
        for fc, bw, a in tracks:
            c = fc(t) if callable(fc) else fc
            out = out + a / np.sqrt(1 + ((f - c) / (bw / 2)) ** 2) ** 2
        return out
    return shape(x, g, win, loop)


# ---------------------------------------------------------------- saturation, speed

def drive(x, g=2.0, bias=0.0):
    """Warm overload, four times oversampled so it does not hiss. Input is taken at peak 1."""
    p = np.max(np.abs(x)) + 1e-12
    k = min(128, len(x))
    y = np.concatenate([x[-k:], x, x[:k]]) / p            # goes round, so a loop keeps its seam closed
    y = signal.resample_poly(y, 4, 1)
    y = np.tanh(g * y + bias) - np.tanh(bias)
    y = signal.resample_poly(y, 1, 4)[k:k + len(x)]
    return y / (np.max(np.abs(y)) + 1e-12)


def warp(x, rate):
    """Plays x at a speed that changes (rate: one number per output sample): bends everything's pitch at once."""
    pos = np.cumsum(rate)
    pos = pos[pos < len(x) - 2]
    return map_coordinates(x, [pos], order=3, mode="nearest")


def speed(x, k):
    return map_coordinates(x, [np.arange(0, len(x) - 2, k)], order=3, mode="nearest")


def bass_up(x, amount=0.5, f=115):
    """Lets small speakers feel a low sound: overtones of the deep part, laid over it."""
    low = lp(x, f, 4)
    p = np.max(np.abs(low)) + 1e-12
    h = bp(drive(low, 5.0, 0.25), 120, 430, 2)
    return x + norm(h) * p * amount


# ---------------------------------------------------------------- struck things

def strike(r, ms=0.3, dirt=0.35, n=None):
    """What a hammer does to a surface: a short push (hard things push for less long) with some roughness."""
    k = max(3, N(ms / 1000.0))
    n = n or k * 4
    x = np.zeros(max(n, k + 1))
    x[:k] = np.sin(np.linspace(0, np.pi, k)) ** 2
    e = np.exp(-np.arange(len(x)) / (k * 0.8))
    return x + dirt * r.white(len(x)) * e


def modes(exc, freqs, t60, amps=None, n=None, loop=False):
    """Rings a set of resonances with an exciter. t60 is a list or a function of frequency."""
    freqs = np.asarray(freqs, float)
    keep = freqs < SR * 0.46
    freqs = freqs[keep]
    d = np.array([t60(f) for f in freqs]) if callable(t60) else np.broadcast_to(np.asarray(t60, float), keep.shape)[keep]
    a = np.ones(len(freqs)) if amps is None else np.asarray(amps, float)[keep]
    n = n or len(exc)
    x = np.zeros(n)
    m = min(n, len(exc))
    x[:m] = exc[:m]
    if loop:
        x = np.tile(x, 2)
    y = np.zeros(len(x))
    for f, t, g in zip(freqs, d, a):
        w = TAU * f / SR
        q = 10 ** (-3 / (max(t, 1e-3) * SR))
        y += g * signal.lfilter([np.sin(w)], [1, -2 * q * np.cos(w), q * q], x)
    return y[-n:] if loop else y


def plate(r, f0, count=24, ratio=1.45, loose=0.03):
    """Resonances of a flat steel plate, lowest at f0."""
    k = np.arange(1, 14)
    g = (k[:, None] / ratio) ** 2 + k[None, :] ** 2
    f = np.sort(g.reshape(-1))
    f = f / f[0] * f0
    return f[:count] * (1 + r.g.uniform(-loose, loose, count))


def bar(f0, count=8):
    """Resonances of a free steel beam: far apart, so it rings like a rail."""
    k = np.arange(1, count + 1)
    f = (2 * k + 1.0) ** 2
    return f / f[0] * f0


def skin(f0):
    """Resonances of a round membrane."""
    return f0 * np.array([1, 1.594, 2.136, 2.296, 2.653, 2.918, 3.156, 3.501, 3.600, 3.652, 4.060, 4.154])


def dense(r, lo, hi, count):
    """Many unrelated resonances: a heap, a car body, a machine."""
    return np.sort(np.exp(r.g.uniform(np.log(lo), np.log(hi), count)))


def damp(at1k, slope=0.5):
    """How long each resonance rings: seconds at 1 kHz, less above."""
    return lambda f: at1k * (1000.0 / max(f, 30.0)) ** slope


def clang(r, f0, count=24, ring=0.5, hard=0.25, slope=0.55, dur=None, ratio=1.45, tilt=-0.35, dirt=0.35):
    """A struck steel plate. Low f0 and much ring = big; hard = contact time in ms."""
    f = plate(r, f0, count, ratio)
    a = (f / f0) ** tilt * r.g.uniform(0.35, 1.0, count)
    n = N(dur or min(3.5, ring * 1.6 * max(1.0, (1000 / f0) ** slope * 0.55) + 0.05))
    return norm(modes(strike(r, hard, dirt), f, damp(ring, slope), a, n))


def beam(r, f0, ring=0.9, hard=0.2, count=9, dur=None):
    """A struck beam or rail."""
    f = bar(f0, count) * (1 + r.g.uniform(-0.01, 0.01, count))
    f = np.concatenate([f, f * r.u(1.006, 1.02)])
    a = (f / f0) ** -0.25 * r.g.uniform(0.4, 1.0, len(f))
    return norm(modes(strike(r, hard), f, damp(ring, 0.45), a, N(dur or ring * 1.8 + 0.1)))


def thump(r, f0, f1, tau, t60, g=2.0, att=0.0012, dur=None, body=0.8):
    """The body of a blow: a tone that falls fast from f0 to f1 (Hz) and dies in t60, pushed into overload, and around it
    what a pure tone lacks: the dull resonances of the thing that was struck, and a puff of noise."""
    n = N(dur or t60 * 1.15)
    t = T(n)
    f = f1 + (f0 - f1) * np.exp(-t / tau)
    x = np.sin(np.cumsum(TAU * f / SR)) * ad(n, att, t60)
    x = norm(drive(x, g))
    if body:
        fr = dense(r, f1 * 1.7, min(f1 * 16, 2800), 18)
        k = modes(strike(r, min(3.0, max(0.4, 105 / f1)), 0.6), fr, lambda q: t60 * 0.6 * (f1 * 2 / q) ** 0.62, (fr / fr[0]) ** -0.35 * r.g.uniform(0.35, 1, 18), n)
        puff = bp(r.white(n), f1 * 2.5, min(f1 * 16, 7000), 1) * ad(n, 0.0008, min(0.12, t60 * 0.3))
        x = norm(drive(x + body * norm(k) + 0.45 * body * norm(puff), 1.4))
    return x * np.minimum(1, (n - np.arange(n)) / 300)


def snap(r, ms=6.0, lo=1500, hi=9000, att=0.00005):
    """A crack: a splinter of noise."""
    n = N(ms * 5 / 1000)
    return norm(bp(r.white(n), lo, hi, 2) * ad(n, att, ms * 3 / 1000))


def shock(r, ms=1.2, tail=0.02):
    """The front of a pressure wave: up, down, gone; then torn air."""
    n = N(tail * 2)
    t = T(n) - ms / 1000
    w = ms / 1000 / 2.2
    x = -(t / w) * np.exp(-(t / w) ** 2 / 2)
    x = x / np.max(np.abs(x))
    return norm(x + 0.55 * hp(r.white(n), 900) * ad(n, 0.0002, tail) * 0.5)


def boom(r, t60=1.2, f_hi=5000, f_lo=90, tau=0.10, g=3.0, tilt=-3.0, att=0.001, dur=None, lo=26):
    """The body of a blast: noise whose top falls away, driven hard."""
    n = N(dur or t60 * 1.1)
    x = noise(r, n, lo=lo, tilt=tilt)
    x = sweep_lp(x, lambda t: f_lo + (f_hi - f_lo) * np.exp(-t / tau), 1.5)
    x = x / (rms(x[:N(0.1)]) * 2.2 + 1e-9) * ad(n, att, t60)
    return drive(np.clip(x, -3, 3), g)


# ---------------------------------------------------------------- grains: rubble, glass, scrap

_banks = {}


def _bank(kind):
    """A shelf of small impacts, sorted from high and light to low and heavy. Made once per process."""
    if kind in _banks:
        return _banks[kind]
    r = Rand(hash_name(kind))
    out = []
    count = 72
    for k in range(count):
        s = k / (count - 1)          # 0 light .. 1 heavy
        if kind == "stone":
            f = 5200 * (170 / 5200) ** s * r.u(0.85, 1.2)
            d = 0.010 + 0.055 * s ** 1.3
            y = modes(strike(r, 0.08 + 0.9 * s, 0.7), [f, f * r.u(1.4, 1.8), f * r.u(2.1, 2.9), f * r.u(3.2, 4.4)],
                      [d, d * 0.7, d * 0.5, d * 0.35], [1, 0.8, 0.6, 0.4], N(d * 2.4 + 0.004))
            m = len(y)
            y = norm(y) + 0.5 * norm(bp(r.white(m), f * 0.6, min(f * 3, 16000), 1)) * ad(m, 0.0002, d * 0.6)
        elif kind == "metal":
            f = 4200 * (190 / 4200) ** s * r.u(0.8, 1.25)
            d = r.lu(0.03, 0.22) * (0.6 + 0.9 * s)
            fs = f * np.array([1, r.u(1.3, 1.6), r.u(1.9, 2.4), r.u(2.7, 3.3), r.u(3.8, 5.0), r.u(5.5, 7)])
            y = modes(strike(r, 0.06 + 0.4 * s, 0.4), fs, d * (fs / f) ** -0.6, r.g.uniform(0.3, 1, 6), N(d * 1.3 + 0.01))
        elif kind == "glass":
            f = 9800 * (1500 / 9800) ** s * r.u(0.85, 1.15)
            d = r.lu(0.02, 0.10) * (0.7 + 1.2 * s)
            fs = f * np.array([1, r.u(1.25, 1.5), r.u(1.7, 2.1), r.u(2.3, 2.9)])
            y = modes(strike(r, 0.03, 0.5), fs, d * (fs / f) ** -0.4, [1, 0.7, 0.5, 0.35], N(d * 1.3 + 0.004))
        else:                         # water: bubbles, pitch rising as they shrink
            f = 2600 * (260 / 2600) ** s * r.u(0.85, 1.2)
            d = 0.012 + 0.05 * s
            m = N(d * 2.5)
            t = T(m)
            y = np.sin(TAU * np.cumsum(f * (1 + 2.2 * t / d * 0.12)) / SR) * ad(m, 0.0008, d * 1.6)
        y = norm(y)
        y[-min(60, len(y)):] *= np.linspace(1, 0, min(60, len(y)))
        out.append(y)
    _banks[kind] = out
    return out


def hash_name(name):
    h = 2166136261
    for c in name.encode():
        h = ((h ^ c) * 16777619) & 0xFFFFFFFF
    return h


def grains(r, n, rate, kind="stone", heavy=0.35, lo=0.0, hi=1.0, amp=None, loop=False, spread=7.0):
    """Hundreds of small impacts. rate(t) = how many a second; heavy = how often big ones come (0..1);
    lo, hi = which part of the shelf; amp(t) = loudness over time."""
    bank = _bank(kind)
    dur = n / SR
    grid = np.linspace(0, dur, 400)
    rr = np.array([max(0.0, float(rate(t))) for t in grid]) if callable(rate) else np.full(400, float(rate))
    total = np.trapezoid(rr, grid)
    count = r.g.poisson(total)
    if count == 0:
        return np.zeros(n)
    cdf = np.concatenate([[0], np.cumsum((rr[1:] + rr[:-1]) / 2 * np.diff(grid))])
    times = np.interp(r.g.uniform(0, cdf[-1], count), cdf, grid)
    size = r.g.uniform(0, 1, count) ** (1.0 / max(heavy, 0.02) * 0.6)
    size = lo + (hi - lo) * size
    level = dB(np.clip(r.g.normal(0, spread, count), -3 * spread, 1.1 * spread)) * (0.25 + 0.75 * size) ** 1.2    # no lone giant
    out = np.zeros(n + N(1.0))
    last = len(bank) - 1
    for t, s, a in zip(times, size, level):
        g = bank[int(s * last)]
        i = int(t * SR)
        if amp is not None:
            a = a * float(amp(t))
        out[i:i + len(g)] += a * g[:len(out) - i]
    if loop:
        out[:len(out) - n] += out[n:]
    return out[:n]


def rubble(r, dur, rate=300, heavy=0.35, fall=None, kind="stone", lo=0.0, hi=1.0, g=1.6):
    """A pour of broken stuff that thins out."""
    n = N(dur)
    fall = fall or dur * 0.4
    x = grains(r, n, lambda t: rate * np.exp(-t / fall), kind, heavy, lo, hi)
    x *= np.minimum(1, (n - np.arange(n)) / N(min(0.15, dur * 0.2)))
    return drive(x, g)


def grit(r, dur, lo=1800, hi=8000):
    """Sand under a boot."""
    n = N(dur)
    x = np.maximum(0, r.white(n)) ** 3
    return norm(bp(x - x.mean(), lo, hi, 1) * ad(n, 0.003, dur))


# ---------------------------------------------------------------- air

def whoosh(r, dur, f=((0, 300), (0.5, 1200), (1, 300)), q=1.6, top=0.45, a=2.0, b=1.5, tilt=-2.0):
    """Something going past. f = pitch of the air through time, given in parts of dur."""
    n = N(dur)
    fc = curve(*[(t * dur, v) for t, v in f])
    x = sweep_bp(noise(r, n, lo=40, tilt=tilt), fc, q)
    return norm(x * bump(n, top * dur, a, b))


def hiss(r, dur, lo=2200, hi=10000, att=0.002, drop=0.6):
    """Compressed air let go."""
    n = N(dur)
    x = noise(r, n, lo=lo, hi=hi, tilt=-1.0)
    x = sweep_lp(x, lambda t: hi * (1 - drop) + hi * drop * np.exp(-t / (dur * 0.25)), 1)
    return norm(x * ad(n, att, dur))


def jet(r, n, f=420, rough=0.55, tilt=-3.5, loop=False, g=1.8, top=9000):
    """The roar of a nozzle: a wide band with a torn, crackling edge."""
    x = noise(r, n, lo=60, hi=top, tilt=tilt)
    x = eq(x, f, 9, 0.9, loop)
    x = eq(x, f * 4.2, 5, 0.8, loop)
    slow = noise(r, n, lo=18, hi=95)
    x = x * (1 + rough * slow)
    x = x + 0.22 * (x * x - np.mean(x * x))
    return drive(np.clip(x / (rms(x) * 3), -1.4, 1.4), g)


def tail(r, x, t60=0.6, hi=3500, lo=120, pre=0.012, wet=0.25, dur=None, dark=0.5):
    """Puts a sound into a space: a wash behind it that loses its top as it goes."""
    n = N(dur or t60 * 1.2)
    ir = noise(r, n, lo=lo, hi=hi, tilt=-1.0)
    ir = sweep_lp(ir, lambda t: hi * np.exp(-t / (t60 * dark)) + 180, 1)
    ir *= ad(n, 0.004, t60)
    ir = np.concatenate([np.zeros(N(pre)), ir])
    y = signal.fftconvolve(x, ir)
    y = y / (np.max(np.abs(y)) + 1e-12) * np.max(np.abs(x)) * wet
    y[:len(x)] += x
    return y


def street(r, x, wet=0.3, far=0.0):
    """Slaps off the fronts across the street, then a dull wash."""
    p = np.max(np.abs(x))
    out = np.zeros(len(x) + N(1.6))
    out[:len(x)] = x
    for k, d in enumerate([0.071, 0.128, 0.193, 0.287, 0.402]):
        d *= r.u(0.93, 1.07)
        y = lp(x, 2600 / (1 + k * 0.6), 1) * wet * 0.75 ** k
        i = N(d)
        out[i:i + len(y)] += y[:len(out) - i]
    return tail(r, out, 1.3, 1800, 90, 0.03, wet * 0.5)[:len(out)] * (p / (np.max(np.abs(out)) + 1e-9))


def swell_into(x, r, dur=0.6, t60=0.9, hi=4000):
    """A sound heard backwards before it comes."""
    y = tail(r, x[:N(0.12)], t60, hi, 60, 0.0, 1.0, dur=dur)
    y = y[::-1]
    return norm(y * np.linspace(0, 1, len(y)) ** 1.6)


# ---------------------------------------------------------------- cables, motors, voices

def zing(r, dur=0.7, lo=260, hi=9000, stretch=0.02, echoes=5, gap=0.05, keep=0.62, tilt=-0.25):
    """A long steel cable struck: the high notes run ahead of the low ones."""
    n = N(dur * 1.5)
    f = np.maximum(sfft.rfftfreq(n, 1 / SR), 1.0)
    mag = (f / 1000) ** tilt / np.sqrt(1 + (lo / f) ** 6) / np.sqrt(1 + (f / hi) ** 6)
    c = stretch * np.sqrt(1000.0)
    X = np.zeros(len(f), complex)
    for k in range(echoes):
        far = 2 * k + 1
        X += mag * (-keep) ** k * np.exp(-(f / 6000) * k * 0.4) * np.exp(-1j * TAU * (2 * c * far * np.sqrt(f) + k * gap * f + 0.0004 * f))
    x = sfft.irfft(X, n)[:N(dur)]
    x[-400:] *= np.linspace(1, 0, 400)
    return norm(x)


def phase(f, loop=False):
    """Turns a pitch curve into an angle; in a loop it comes out whole."""
    total = np.sum(f) / SR
    k = max(1, round(total)) / total if loop else 1.0
    return TAU * np.cumsum(f) * k / SR


def stack(ph, amps, r=None):
    """A tone out of overtones."""
    y = np.zeros(len(ph))
    top = np.max(np.diff(ph)) / TAU * SR if len(ph) > 1 else 0
    for k, a in enumerate(amps, 1):
        if a and top * k < SR * 0.46:
            y += a * np.sin(k * ph + (r.u(0, TAU) if r else 0))
    return y


def saw(ph, fall=1.0, count=60, r=None):
    """A buzzing tone: overtone k at k ** -fall."""
    return stack(ph, [k ** -fall for k in range(1, count + 1)], r)


def servo(r, dur, f0, f1, grit_=0.15, teeth=7, loop=False, n=None, hi=4200):
    """A geared motor turning a heavy joint."""
    n = n or N(dur)
    f = segx(n, (0, f0), (n / SR * 0.35, f1), (n / SR, f1 * r.u(0.9, 1.0))) if not loop else np.full(n, f0) * drift(r, n, 3, 0.985, 1.015)
    ph = phase(f, loop)
    x = stack(ph, [1, 0.45, 0.6, 0.25, 0.3, 0.12, 0.16, 0.08, 0.06], r)
    x = x * (1 + 0.35 * np.sin(ph / teeth) if not loop else 1 + 0.3 * np.sin(np.round(ph[-1] / teeth / TAU) * TAU * np.arange(n) / n))
    x = x / rms(x) + grit_ * noise(r, n, lo=600, hi=5000) * 2
    x = lp(x, hi, 2, loop)
    if not loop:
        x = x * bump(n, dur * 0.3, 1, 1.2)
    return norm(x)


def fm(ph, ratio, index, extra=None):
    m = np.sin(ratio * ph)
    if extra is not None:
        m = m + extra
    return np.sin(ph + index * m)


def growl(r, n, f, ratio=0.5, index=3.0, rough=0.6, tracks=None, breath=0.25, loop=False, g=2.5):
    """A machine's voice: a torn low tone through moving resonances. f = pitch curve."""
    ph = phase(f, loop)
    if loop:
        ratio = max(1, round(ratio * ph[-1] / TAU)) / (ph[-1] / TAU)
    tear = lp(noise(r, n), 160, 2, loop) * rough
    x = fm(ph, ratio, index, tear) + 0.6 * fm(ph * 2, ratio, index * 0.6, tear)
    x = drive(x, g)
    x = x + breath * noise(r, n, lo=200, hi=6000, tilt=-2) * (0.4 + 0.6 * np.abs(x))
    tracks = tracks or [(300, 140, 1.0), (850, 220, 0.7), (2100, 500, 0.35)]
    return norm(formants(x, tracks, loop))


def horn(r, n, pipes, fall=1.1, breath=0.06, bend=0.04, wander=0.004, body=((180, 120, 1.0), (430, 220, 0.8), (900, 400, 0.5)), rise=0.12):
    """Big air horns: several pipes that never quite agree."""
    out = np.zeros(n)
    for p in pipes:
        for d in (1.0, r.u(1.002, 1.006)):
            f = p * d * (1 - bend * np.exp(-T(n) / (rise * 0.8))) * drift(r, n, 2.0, 1 - wander, 1 + wander)
            out += saw(phase(f), fall, 46, r) * r.u(0.7, 1.0)
    out = drive(out, 1.8)
    out = out + breath * noise(r, n, lo=300, hi=5000, tilt=-2)
    return norm(formants(out, [(c, w, a) for c, w, a in body], floor=0.10))


def groan(r, dur, f, count=18, lo=120, hi=2400, ring=0.35, loose=0.35, g=2.2, bow=0.5, loop=False, n=None):
    """Steel bent slowly: it sticks and slips, and every slip rings the whole beam. f = slips a second."""
    n = n or N(dur)
    base = f if isinstance(f, np.ndarray) else np.full(n, float(f))
    k = base * np.exp(np.log(1 + loose) * (drift(r, n, 5, -1, 1)))
    ph = phase(k, loop)
    c = np.floor(ph / TAU)
    hits = np.concatenate([[0], np.diff(c)]) > 0
    exc = np.zeros(n)
    exc[hits] = r.g.lognormal(0, 0.55, int(hits.sum()))
    exc = exc - 0.4 * np.roll(exc, 9)
    exc = lp(exc, 5200, 1, loop) + bow * 0.02 * noise(r, n, lo=200, hi=4000)
    fr = dense(r, lo, hi, count)
    y = modes(exc, fr, damp(ring, 0.4), (fr / fr[0]) ** -0.35 * r.g.uniform(0.3, 1, count), n, loop)
    y = y * drift(r, n, 2.2, 0.35, 1.0)
    return drive(y, g)


def arc(r, dur, rate=90, lo=1800, hi=11000, n=None, loop=False):
    """Electricity jumping: a ragged row of sparks."""
    n = n or N(dur)
    x = np.zeros(n)
    t = 0.0
    end = n / SR
    while t < end:
        i = int(t * SR)
        k = min(n - i, N(r.u(0.001, 0.008)))
        x[i:i + k] += r.white(k) * np.exp(-np.arange(k) / (k * 0.25)) * r.u(0.2, 1.0) ** 1.5
        t += r.g.exponential(1.0 / rate)
    x = bp(x, lo, hi, 1, loop)
    return norm(x)


def rattle(r, dur, rate=26, kind="metal", fall=0.4, lo=0.2, hi=0.8, sway=0.25):
    """Loose plates shaking to a stop."""
    n = N(dur)
    out = np.zeros(n + N(0.5))
    bank = _bank(kind)
    t, k = 0.0, 0
    picks = [int((lo + (hi - lo) * r.u(0, 1)) * 71) for _ in range(4)]
    while t < dur:
        g = bank[picks[k % 4]]
        i = int(t * SR)
        a = np.exp(-t / fall) * r.u(0.4, 1.0)
        out[i:i + len(g)] += g[:len(out) - i] * a
        t += (1 / rate) * (1 + 0.8 * t / dur) * r.u(1 - sway, 1 + sway)
        k += 1
    return norm(out[:n])


def clicks(r, *marks, f=1800, ring=0.03, kind="metal"):
    """Latches and pawls: marks = (seconds, dB, pitch factor)."""
    m = Mix(0.05)
    for at, level, k in marks:
        c = clang(r, f * k, 9, ring, 0.05, 0.4, dur=ring * 2 + 0.01, dirt=0.6)
        m.add(c, level, at)
    return m.x


# ---------------------------------------------------------------- finishing

def _kweight(x):
    b = np.array([1.5308412300498355, -2.6509799951536985, 1.1690790799210682])
    a = np.array([1.0, -1.6636551132560204, 0.7125954280732254])
    x = signal.lfilter(b, a, x)
    b2 = np.array([0.9994500000, -1.99890, 0.99945])
    a2 = np.array([1.0, -1.9891696736297957, 0.9891990357870394])
    return signal.lfilter(b2, a2, x)


def loud(x, win=0.1):
    """The loudest tenth of a second, weighted the way ears weigh it, in dB."""
    y = _kweight(x if x.ndim == 1 else x.mean(0))
    k = min(len(y), N(win))
    e = np.convolve(y * y, np.ones(k) / k, "full")
    return 10 * np.log10(np.max(e) + 1e-12)


def loud_all(x):
    y = _kweight(x if x.ndim == 1 else x.mean(0))
    return 10 * np.log10(np.mean(y * y) + 1e-12)


def limit(x, ceiling=-1.0, rel=0.07):
    """Holds peaks under the ceiling: sees them coming, lets go slowly."""
    c = dB(ceiling)
    step = 32
    p = np.abs(x) if x.ndim == 1 else np.max(np.abs(x), 0)
    n = p.shape[0]
    m = -(-n // step)
    top = np.pad(p, (0, m * step - n)).reshape(m, step).max(1)
    need = np.minimum(0.0, 20 * np.log10(c / (top + 1e-12)))
    keep = np.exp(-step / (rel * SR))
    g, out = 0.0, np.empty(m)
    for i, v in enumerate(need):
        g = min(v, g * keep)
        out[i] = g
    out = minimum_filter1d(out, 5)
    lg = uniform_filter1d(np.interp(np.arange(n), (np.arange(m) + 0.5) * step, out), step)
    return np.clip(x * dB(lg), -c, c)


ROLES = {                    # loudest 0.1 s in dB (K weighted), ceiling; loops: the average
    "huge": -7.0, "big": -8.5, "hit": -11.0, "step": -12.0, "soft": -16.0, "voice": -11.0,
    "tick": -15.0, "ui": -17.0, "loop": -19.0, "bed": -23.0,
}


def trim(x, floor=-62.0, fade=0.02):
    """Cuts a dead tail and lets the end go to nothing."""
    p = np.abs(x) if x.ndim == 1 else np.max(np.abs(x), 0)
    top = np.max(p) + 1e-12
    env = np.convolve(p, np.ones(441) / 441, "same")
    alive = np.nonzero(env > top * dB(floor) * 0.5)[0]
    end = min(p.shape[0], (alive[-1] if len(alive) else 0) + N(fade) + 1)
    x = x[..., :end].copy()
    k = min(N(fade * 2), end)
    x[..., -k:] *= np.cos(np.linspace(0, np.pi / 2, k)) ** 2
    return x


# Where the energy of a sound sits, in dB for each octave around 45, 90, 180, 355, 710, 1400, 2800, 5600 and 11200 Hz:
# what recordings of such things look like once a film mixer is done with them.
OCTAVES = np.array([45, 90, 180, 355, 710, 1400, 2800, 5600, 11200.0])
TONES = {
    "blast":  (-1, 0, -1, -3, -6, -9, -13, -18, -26),
    "blow":   (-5, 0, -1, -3, -6, -9, -12, -17, -25),
    "step":   (-9, -1, 0, -2, -5, -8, -11, -16, -24),
    "stone":  (-7, -1, 0, -2, -4, -6, -9, -14, -22),
    "steel":  (-9, -3, -1, -1, -3, -5, -8, -13, -21),
    "shot":   (-7, -1, 0, -1, -3, -4, -7, -11, -18),
    "gust":   (-7, -2, -1, -1, -3, -5, -8, -13, -20),
    "field":  (-5, 0, 0, -2, -5, -9, -14, -20, -28),
    "engine": (-6, 0, -1, -2, -5, -9, -14, -20, -29),
}


def octaves(x):
    """The sound's own energy in each of those octaves (dB)."""
    m = x if x.ndim == 1 else x.mean(0)
    n = max(len(m), 16384)
    p = np.abs(sfft.rfft(m, n)) ** 2
    f = np.maximum(sfft.rfftfreq(n, 1 / SR), 1.0)
    w = np.exp(-0.5 * (np.log2(f[None, :] / OCTAVES[:, None]) / 0.42) ** 2)
    return 10 * np.log10(w @ p + 1e-20)


def filter_like(gain_db, loop_n=0):
    """A smooth filter through those nine gains; without a delay (or, for a loop, laid out in a circle)."""
    n = loop_n or 8192
    f = np.maximum(sfft.rfftfreq(n, 1 / SR), 1.0)
    g = np.interp(np.log2(f), np.log2(OCTAVES), gain_db)
    if loop_n:
        return dB(g)
    c = sfft.irfft(g * np.log(10) / 20, n)
    c[1:n // 2] *= 2
    c[n // 2 + 1:] = 0
    h = sfft.irfft(np.exp(sfft.rfft(c)), n)[:3000]
    h[-600:] *= np.linspace(1, 0, 600)
    return h


def balance(x, tone, loop=False, pull=0.7, most=10.0):
    """Pulls a sound most of the way towards the balance of its kind."""
    want = np.array(TONES[tone], float)
    have = octaves(x)
    w = np.array([0.4, 1, 1, 1, 1, 1, 1, 0.6, 0.1])
    off = np.sum(w * (have - want)) / np.sum(w)
    g = np.clip(pull * (want + off - have), -most, most)
    if loop:
        G = filter_like(g, x.shape[-1])
        return sfft.irfft(sfft.rfft(x, axis=-1) * G, x.shape[-1], axis=-1)
    h = filter_like(g)
    if x.ndim == 1:
        return signal.fftconvolve(x, h)[:len(x) + 1200]
    return np.stack([signal.fftconvolve(c, h)[:len(c) + 1200] for c in x])


def place(r, x, much=1.0):
    """The ground and the walls right around it: a few early echoes and a breath of room. In stereo (the cockpit) closer and boxier."""
    def ir(times, level, top, wash, t60):
        n = N(t60 * 1.2 + 0.07)
        h = np.zeros(n)
        for k, t in enumerate(times):
            h[N(t * r.u(0.85, 1.15))] += r.pick((-1, 1)) * dB(level - 2.2 * k) * r.u(0.7, 1.1)
        h = lp(h, top, 1)
        w = noise(r, n, lo=150, hi=top, tilt=-1.0) * ad(n, 0.008, t60)
        return (h + w / np.sqrt(np.sum(w ** 2)) * dB(wash)) * much
    if x.ndim == 1:
        h = ir((0.0055, 0.013, 0.021, 0.034, 0.052), -11, 3400, -17, r.u(0.24, 0.32))
        y = signal.fftconvolve(x, h)
        y[:len(x)] += x
        return y
    out = []
    t60 = r.u(0.13, 0.17)
    for c in x:
        h = ir((0.0017, 0.0031, 0.0052, 0.0083, 0.0127), -10, 3000, -17, t60)
        y = signal.fftconvolve(c, h)
        y[:len(c)] += c
        out.append(y)
    return np.stack(out)


def squash(x, ceiling=-1.0, knee=0.5):
    """Rounds the tips off: what a loud thing does to a microphone. Four times oversampled."""
    c = dB(ceiling)
    y = signal.resample_poly(x, 4, 1, axis=-1) / c
    a = np.abs(y)
    y = np.where(a > knee, np.sign(y) * (knee + (1 - knee) * np.tanh((a - knee) / (1 - knee))), y)
    return signal.resample_poly(y, 1, 4, axis=-1)[..., :x.shape[-1]] * c


def master(x, role="hit", loop=False, tone=None, room=0.0, r=None):
    x = np.asarray(x, float)
    if x.ndim == 1:
        x = x - (np.mean(x) if loop else 0)
        x = hp(x, 24, 2, loop)
    else:
        x = np.stack([hp(c, 24, 2, loop) for c in x])
    if room and r:
        x = place(r, x, room)
    if tone:
        x = balance(x, tone, loop)
    want = ROLES[role]
    if not loop:
        x = trim(x)
        k = min(24, x.shape[-1])
        x[..., :k] *= np.linspace(0, 1, k)
    for _ in range(6):
        have = loud_all(x) if loop else loud(x)
        x = x * dB(want - have)
        peak = np.max(np.abs(x))
        if peak <= dB(-1.0 if loop else -1.4):
            break
        if loop:
            y = np.tile(x, 3) if x.ndim == 1 else np.tile(x, (1, 3))
            n = x.shape[-1]
            x = limit(y)[..., n:2 * n]
        else:
            x = squash(limit(x, 4.0, 0.05), -1.5)
    return np.clip(x, -0.98, 0.98)


def wide(r, x, amount=0.35, lo=350):
    """Mono to stereo that folds back to mono without a hole."""
    n = N(0.018)
    ir = r.white(n) * np.exp(-np.arange(n) / (n * 0.35))
    s = signal.fftconvolve(hp(x, lo, 2), ir / np.sqrt(np.sum(ir ** 2)))[:len(x)]
    return np.stack([x + amount * s, x - amount * s])


def wide_loop(r, x, amount=0.35, lo=350):
    n = len(x)
    k = N(0.018)
    ir = np.zeros(n)
    ir[:k] = r.white(k) * np.exp(-np.arange(k) / (k * 0.35))
    ir /= np.sqrt(np.sum(ir ** 2))
    s = sfft.irfft(sfft.rfft(hp(x, lo, 2, True)) * sfft.rfft(ir), n)
    return np.stack([x + amount * s, x - amount * s])
