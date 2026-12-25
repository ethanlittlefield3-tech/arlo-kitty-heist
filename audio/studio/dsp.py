"""The sound maker's tools: noise, tones, struck things, rubble, rooms and the last polish.

Every sound in the game is worked out here from plain sums (a few use short recordings that are
free for everyone, see CREDITS.md). Sounds are float arrays at SR samples a second: one row of
numbers for a mono sound, two columns for a stereo one.
"""
import hashlib
import numpy as np
from numba import njit
from scipy import signal as sg
from scipy.fft import irfft, next_fast_len, rfft

SR = 48000
rng = np.random.default_rng(1)


def seed(name):
    """The same name always gives the same sound, whatever was made before it."""
    global rng
    rng = np.random.default_rng(int(hashlib.sha1(str(name).encode()).hexdigest()[:12], 16))
    return rng


def R():
    return rng


def secs(t):
    return max(1, int(round(t * SR)))


def zeros(t):
    return np.zeros(secs(t))


def t_axis(n):
    return np.arange(n) / SR


def db(x):
    return 10.0 ** (x / 20.0)


def uni(lo, hi, n=None):
    return rng.uniform(lo, hi, n)


def logu(lo, hi, n=None):
    """Evenly spread by octaves, the way pitches and sizes are."""
    return np.exp(rng.uniform(np.log(lo), np.log(hi), n))


def add(a, b, at=0.0, gain=1.0):
    """Puts b into a at `at` seconds. Makes a longer when it has to."""
    i = int(round(at * SR))
    if i < 0:
        b = b[-i:]
        i = 0
    need = i + len(b)
    if a.ndim < b.ndim:
        a = np.stack([a, a], 1)
    if b.ndim < a.ndim:
        b = np.stack([b, b], 1)
    if need > len(a):
        a = np.concatenate([a, np.zeros((need - len(a),) + a.shape[1:])])
    a[i:need] += b * gain
    return a


def mix(*parts):
    """mix((sound, dB), (sound, dB, at seconds), ...)"""
    out = np.zeros(1)
    for p in parts:
        x, g = p[0], p[1]
        out = add(out, x, p[2] if len(p) > 2 else 0.0, db(g))
    return out


def fit(x, t):
    """Cuts or fills to t seconds."""
    n = secs(t)
    if len(x) >= n:
        return x[:n].copy()
    return np.concatenate([x, np.zeros((n - len(x),) + x.shape[1:])])


# ---------------------------------------------------------------- noise

def white(t):
    return rng.standard_normal(secs(t))


def tilt(t, slope, lo=20.0):
    """Noise that falls by `slope` dB an octave: 0 white, -3 pink, -6 brown."""
    n = secs(t)
    m = next_fast_len(n)
    X = rfft(rng.standard_normal(m))
    f = np.fft.rfftfreq(m, 1 / SR)
    g = np.power(np.maximum(f, lo) / 1000.0, slope / 6.0206)
    g[f < 12] = 0
    y = irfft(X * g, m)[:n]
    return y / (np.std(y) + 1e-12)


def pink(t):
    return tilt(t, -3)


def brown(t):
    return tilt(t, -6)


def crackle(t, density, power=1.6):
    """Single ticks at random moments; a few loud ones, many small ones."""
    n = secs(t)
    y = np.zeros(n)
    k = rng.poisson(density * t)
    if k:
        at = rng.integers(0, n, k)
        amp = rng.pareto(power, k) + 0.2
        amp = np.minimum(amp, 12.0)
        np.add.at(y, at, amp * rng.choice([-1.0, 1.0], k))
    return y


# ---------------------------------------------------------------- shapes over time

def env(t, *pts, bend=0.0):
    """Straight lines through (seconds, value) points. bend > 0 rounds them (power curve)."""
    n = secs(t)
    p = sorted(pts)
    x = np.interp(t_axis(n), [a for a, _ in p], [b for _, b in p])
    return x if bend == 0 else np.sign(x) * np.abs(x) ** (1 + bend)


def glide(t, *pts):
    """Like env, but in octaves: for pitches and cut-offs."""
    n = secs(t)
    p = sorted(pts)
    return np.exp(np.interp(t_axis(n), [a for a, _ in p], [np.log(max(b, 1e-9)) for _, b in p]))


def decay(t, t60, attack=0.0):
    """Falls by 60 dB in t60 seconds."""
    n = secs(t)
    y = np.power(10.0, -3.0 * t_axis(n) / t60)
    if attack > 0:
        k = min(n, secs(attack))
        y[:k] *= 0.5 - 0.5 * np.cos(np.pi * np.arange(k) / k)
    return y


def fade(x, inn=0.002, out=0.01):
    x = x.copy()
    a, b = min(len(x), secs(inn)), min(len(x), secs(out))
    w = 0.5 - 0.5 * np.cos(np.pi * np.arange(a) / a)
    v = 0.5 + 0.5 * np.cos(np.pi * np.arange(b) / b)
    if x.ndim == 2:
        w, v = w[:, None], v[:, None]
    x[:a] *= w
    x[-b:] *= v
    return x


def wobble(t, rate, depth=1.0, smooth=1.0):
    """A slow random line between -depth and depth: nothing real holds still."""
    n = secs(t)
    k = max(4, int(t * rate) + 4)
    pts = rng.uniform(-1, 1, k)
    x = np.linspace(0, k - 1.001, n)
    i = x.astype(int)
    f = x - i
    f = f * f * (3 - 2 * f) if smooth else f
    return depth * (pts[i] * (1 - f) + pts[np.minimum(i + 1, k - 1)] * f)


# ---------------------------------------------------------------- filters

def _sos(x, sos):
    return sg.sosfilt(sos, x, axis=0)


def lp(x, f, order=2):
    return _sos(x, sg.butter(order, min(f, SR * 0.49), "lp", fs=SR, output="sos"))


def hp(x, f, order=2):
    return _sos(x, sg.butter(order, max(f, 5.0), "hp", fs=SR, output="sos"))


def bp(x, lo, hi, order=2):
    return hp(lp(x, hi, order), lo, order)


def _biquad(b0, b1, b2, a0, a1, a2):
    return np.array([[b0 / a0, b1 / a0, b2 / a0, 1.0, a1 / a0, a2 / a0]])


def peak(x, f, q, gain):
    A = 10 ** (gain / 40)
    w = 2 * np.pi * f / SR
    al = np.sin(w) / (2 * q)
    c = np.cos(w)
    return _sos(x, _biquad(1 + al * A, -2 * c, 1 - al * A, 1 + al / A, -2 * c, 1 - al / A))


def shelf(x, f, gain, high=True):
    A = 10 ** (gain / 40)
    w = 2 * np.pi * f / SR
    c, s = np.cos(w), np.sin(w)
    al = s / 2 * np.sqrt(2.0)
    r = 2 * np.sqrt(A) * al
    if high:
        k = (A * ((A + 1) + (A - 1) * c + r), -2 * A * ((A - 1) + (A + 1) * c), A * ((A + 1) + (A - 1) * c - r),
             (A + 1) - (A - 1) * c + r, 2 * ((A - 1) - (A + 1) * c), (A + 1) - (A - 1) * c - r)
    else:
        k = (A * ((A + 1) - (A - 1) * c + r), 2 * A * ((A - 1) - (A + 1) * c), A * ((A + 1) - (A - 1) * c - r),
             (A + 1) + (A - 1) * c + r, -2 * ((A - 1) + (A + 1) * c), (A + 1) + (A - 1) * c - r)
    return _sos(x, _biquad(*k))


@njit(cache=True)
def _svf(x, f, q, mode):
    y = np.empty_like(x)
    ic1 = 0.0
    ic2 = 0.0
    for i in range(len(x)):
        g = np.tan(np.pi * min(max(f[i], 8.0), 22000.0) / 48000.0)
        k = 1.0 / q[i]
        a1 = 1.0 / (1.0 + g * (g + k))
        a2 = g * a1
        a3 = g * a2
        v3 = x[i] - ic2
        v1 = a1 * ic1 + a2 * v3
        v2 = ic2 + a2 * ic1 + a3 * v3
        ic1 = 2 * v1 - ic1
        ic2 = 2 * v2 - ic2
        if mode == 0:
            y[i] = v2
        elif mode == 1:
            y[i] = v1 * k
        else:
            y[i] = x[i] - k * v1 - v2
    return y


def svf(x, f, q=0.7, kind="lp"):
    """A filter whose cut-off may move: f and q are numbers or arrays."""
    if x.ndim == 2:
        return np.stack([svf(x[:, c], f, q, kind) for c in range(2)], 1)
    n = len(x)
    f = np.broadcast_to(np.asarray(f, float), n) if np.ndim(f) == 0 else np.asarray(f, float)[:n]
    if len(f) < n:
        f = np.concatenate([f, np.full(n - len(f), f[-1])])
    q = np.broadcast_to(np.asarray(q, float), n) if np.ndim(q) == 0 else np.asarray(q, float)[:n]
    if len(q) < n:
        q = np.concatenate([q, np.full(n - len(q), q[-1])])
    return _svf(np.ascontiguousarray(x, float), np.ascontiguousarray(f), np.ascontiguousarray(q), {"lp": 0, "bp": 1, "hp": 2}[kind])


def formant(x, peaks):
    """Several ringing bands side by side: [(hertz, q, gain dB), ...]. Gives a thing a throat."""
    return sum(svf(x, f, q, "bp") * db(g) for f, q, g in peaks)


# ---------------------------------------------------------------- tones

def turn(f, start=0.0):
    """Phase in turns for a pitch line f (hertz)."""
    return start + np.cumsum(f) / SR


def sine(f, t=None, start=0.0):
    if np.ndim(f) == 0:
        f = np.full(secs(t), float(f))
    return np.sin(2 * np.pi * turn(f, start))


def _blep(ph, dt):
    y = np.zeros_like(ph)
    m = ph < dt
    a = ph[m] / dt[m]
    y[m] = a + a - a * a - 1.0
    m = ph > 1.0 - dt
    a = (ph[m] - 1.0) / dt[m]
    y[m] = a * a + a + a + 1.0
    return y


def saw(f, t=None, start=None):
    if np.ndim(f) == 0:
        f = np.full(secs(t), float(f))
    ph = np.mod(turn(f, rng.random() if start is None else start), 1.0)
    dt = np.clip(f / SR, 1e-7, 0.49)
    return 2.0 * ph - 1.0 - _blep(ph, dt)


def square(f, t=None, width=0.5, start=None):
    if np.ndim(f) == 0:
        f = np.full(secs(t), float(f))
    s = rng.random() if start is None else start
    return (saw(f, start=s) - saw(f, start=s + width)) * 0.5


def fm(fc, ratio, index, start=0.0):
    """One tone bending another: bells, sirens, engines. fc an array, index a number or an array."""
    return np.sin(2 * np.pi * turn(fc, start) + index * np.sin(2 * np.pi * turn(fc * ratio)))


def pulses(f, width=0.0012):
    """A puff at every turn: engines, rotors, ratchets. f = puffs a second (an array)."""
    ph = turn(f, rng.random())
    k = np.floor(ph)
    at = np.nonzero(np.diff(k, prepend=k[0]))[0]
    y = np.zeros(len(f))
    m = secs(width)
    shape = np.sin(np.pi * np.arange(m) / m) ** 2
    for i in at:
        e = min(len(y), i + m)
        y[i:e] += shape[: e - i]
    return y, at


# ---------------------------------------------------------------- drive

def drive(x, gain_db, kind="tube", up=4):
    """Pushes a sound into its limits: fuller, dirtier, louder on small speakers."""
    n = len(x)
    y = sg.resample_poly(x, up, 1, axis=0) * db(gain_db)
    if kind == "tube":
        y = np.tanh(y + 0.22) - np.tanh(0.22)
    elif kind == "soft":
        y = np.tanh(y)
    elif kind == "hard":
        y = np.clip(y, -1, 1)
    elif kind == "fold":
        y = np.sin(np.clip(y, -8, 8) * np.pi / 2)
    elif kind == "arc":
        y = np.arctan(y) * 2 / np.pi
    return sg.resample_poly(y, 1, up, axis=0)[:n]


def crush(x, bits=8, hold=6):
    """Coarse steps in time and size: broken electronics."""
    q = 2.0 ** (bits - 1)
    k = np.repeat(x[::hold], hold)[: len(x)]
    if len(k) < len(x):
        k = np.pad(k, (0, len(x) - len(k)))
    return np.round(k * q) / q


# ---------------------------------------------------------------- struck things

@njit(cache=True)
def _modes(n, f, t60, amp, ph, bend, bend_t):
    y = np.zeros(n)
    for m in range(len(f)):
        if f[m] >= 22500.0 or f[m] < 12.0:
            continue
        r = 10.0 ** (-3.0 / (t60[m] * 48000.0))
        w0 = 2 * np.pi * f[m] / 48000.0
        a = amp[m]
        p = ph[m]
        if bend == 0.0:
            c = 2 * r * np.cos(w0)
            y1 = a * np.sin(p - w0) / r
            y2 = a * np.sin(p - 2 * w0) / (r * r)
            for i in range(n):
                y0 = c * y1 - r * r * y2
                y[i] += y0
                y2 = y1
                y1 = y0
        else:
            k = np.exp(-1.0 / (bend_t * 48000.0))
            b = bend
            for i in range(n):
                y[i] += a * np.sin(p)
                p += w0 * (1.0 + b)
                b *= k
                a *= r
                if a < 1e-7:
                    break
    return y


def modes(t, f, t60, amp, bend=0.0, bend_t=0.03):
    """A thing that rings: each of its tones with its own length. bend: it starts sharp (a hard blow)."""
    f, t60, amp = (np.atleast_1d(np.asarray(v, float)) for v in (f, t60, amp))
    t60 = np.broadcast_to(t60, f.shape).copy()
    amp = np.broadcast_to(amp, f.shape).copy()
    # Starting phases near zero: a struck thing starts from rest, and the blow stays sharp.
    return _modes(secs(t), f, np.maximum(t60, 1e-3), amp, rng.uniform(-0.5, 0.5, len(f)), bend, bend_t)


def tones_of(kind, f0, count=24, aspect=1.6):
    """Where a shape rings, from its lowest tone f0."""
    if kind == "bar":        # a free steel bar: girder, pile, spike
        k = np.arange(count)
        r = ((2 * k + 3) / 3.0112) ** 2
        r[0] = 1.0
    elif kind == "plate":    # a sheet or panel: dense and clangy
        i, j = np.meshgrid(np.arange(1, 14), np.arange(1, 14))
        r = np.sort(((i ** 2) + (j * aspect) ** 2).ravel())[:count]
        r = r / r[0]
    elif kind == "pipe":     # a hollow: rounder, with pairs
        k = np.arange(2, count + 2)
        r = (k * (k ** 2 - 1)) / np.sqrt(k ** 2 + 1)
        r = r / r[0]
    elif kind == "bell":
        base = np.array([0.5, 1.0, 1.183, 1.506, 2.0, 2.514, 2.662, 3.011, 4.166, 5.433, 6.796, 8.215])
        r = np.concatenate([base, base[-1] * 1.19 ** np.arange(1, max(1, count - 11))])[:count]
    elif kind == "string":
        r = np.arange(1, count + 1).astype(float)
        r *= np.sqrt(1 + 0.0004 * r ** 2)
    elif kind == "glass":
        k = np.arange(count)
        r = (1 + 0.62 * k + 0.11 * k ** 2)
    else:                    # a block: closely packed, no clear tone
        r = 1 + np.sort(rng.random(count)) * (count * 0.35)
    r = r * (1 + rng.uniform(-0.012, 0.012, len(r)))
    return f0 * r


# How quickly each stuff swallows its tones: seconds at 100 Hz, and how much faster high tones die.
STUFF = {
    "steel": (2.2, 0.45), "iron": (1.1, 0.6), "sheet": (1.3, 0.55), "alu": (0.9, 0.5), "robot": (0.55, 0.55),
    "glass": (1.6, 0.35), "concrete": (0.10, 0.65), "brick": (0.07, 0.6), "wood": (0.12, 0.55),
    "plaster": (0.05, 0.6), "stone": (0.14, 0.6), "dead": (0.05, 0.5),
}


def struck(t, kind, f0, stuff="steel", hard=2000.0, count=24, long=1.0, bend=0.0, spread=0.6, aspect=1.6):
    """A thing of that shape and stuff, hit by something `hard` (Hz: where the blow stops exciting it)."""
    f = tones_of(kind, f0, count, aspect)
    base, damp = STUFF[stuff]
    t60 = long * base * (np.maximum(f, 40) / 100.0) ** (-damp)
    amp = 1.0 / (1.0 + (f / hard) ** 2) * (f / f0) ** (-0.25)
    amp *= np.exp(rng.normal(0, spread, len(f)))        # where it was hit
    y = modes(t, f, t60, amp, bend)
    return y / (np.max(np.abs(y)) + 1e-9)


def knock(t, f0, f1, drop=0.03, t60=0.25, click=0.0):
    """The body of a blow: a tone that falls from f0 to f1."""
    n = secs(t)
    f = f1 + (f0 - f1) * np.exp(-t_axis(n) / drop)
    y = np.sin(2 * np.pi * np.cumsum(f) / SR) * decay(t, t60, 0.0008)
    if click:
        y[: secs(0.002)] += click * rng.standard_normal(secs(0.002)) * np.linspace(1, 0, secs(0.002))
    return y


def slap(t, lo, hi, t60=0.05, attack=0.0004, slope=-1.5):
    """A burst of noise in a band: the touch of two surfaces."""
    y = bp(tilt(t, slope), lo, hi, 2)
    y *= decay(t, t60, attack)
    return y / (np.max(np.abs(y)) + 1e-9)


# ---------------------------------------------------------------- rubble

def chip(stuff, size):
    """One piece landing. size 0.05 (a crumb) to 1 (a block)."""
    if stuff in ("concrete", "stone", "brick", "plaster"):
        f = {"concrete": 520, "stone": 640, "brick": 760, "plaster": 420}[stuff] / (0.25 + size * 1.6) * uni(0.75, 1.35)
        t = 0.05 + 0.22 * size
        y = struck(t, "block", f, stuff if stuff != "stone" else "stone", 3800 / (0.5 + size), 14, uni(0.7, 1.3))
        y = y + slap(t, 900 / (0.4 + size), 9000, 0.012 + 0.05 * size) * uni(0.35, 0.8)
        if size > 0.45:
            y = y + knock(t, 150, 62 / (0.6 + size * 0.5), 0.012, 0.10 + 0.12 * size) * size * 1.3
        return y
    if stuff == "glass":
        f = logu(1900, 5200) / (0.55 + size)
        t = 0.09 + 0.35 * size
        return struck(t, "glass", f, "glass", 14000, 10, uni(0.25, 0.7), spread=0.9) + 0.25 * slap(t, 5000, 16000, 0.01)
    if stuff in ("metal", "steel", "robot", "sheet"):
        f = logu(260, 900) / (0.3 + size)
        t = 0.12 + 0.6 * size
        return struck(t, "plate" if rng.random() < 0.6 else "bar", f, "robot" if stuff == "robot" else "sheet", 5200, 20, uni(0.3, 0.8)) + 0.4 * slap(t, 1800, 11000, 0.012)
    if stuff == "wood":
        f = logu(220, 700) / (0.4 + size)
        return struck(0.06 + 0.2 * size, "bar", f, "wood", 2600, 9) + 0.5 * slap(0.06 + 0.2 * size, 700, 6000, 0.012)
    return slap(0.05 + 0.1 * size, 400, 4000, 0.03)


_heaps = {}


def heap(stuff, count=48):
    """A box of ready pieces to scatter: drawing thousands one by one would take minutes."""
    if stuff not in _heaps:
        keep = globals()["rng"]
        globals()["rng"] = np.random.default_rng(len(stuff) * 131 + ord(stuff[0]))
        sizes = np.exp(np.linspace(np.log(0.05), np.log(1.0), count))
        _heaps[stuff] = (sizes, [fade(chip(stuff, s), 0.0002, 0.004) for s in sizes])
        globals()["rng"] = keep
    return _heaps[stuff]


def rubble(t, stuff, per_second, sizes=(0.05, 1.0), slope=1.9, stereo=False, loop=False):
    """Pieces coming down for t seconds. per_second: a number or a line over time.
    slope: how rare the big ones are. loop: pieces past the end land at the start."""
    n = secs(t)
    rate = np.broadcast_to(np.asarray(per_second, float), n)
    total = rate.sum() / SR
    k = rng.poisson(total)
    out = np.zeros((n + SR, 2) if stereo else n + SR)
    if k == 0:
        return out[:n]
    c = np.cumsum(rate) / rate.sum()
    at = np.searchsorted(c, rng.random(k))
    lo, hi = sizes
    u = rng.random(k)
    a = 1.0 - slope
    size = (lo ** a + u * (hi ** a - lo ** a)) ** (1.0 / a)
    box, pieces = heap(stuff)
    for i in range(k):
        j = int(np.clip(np.searchsorted(box, size[i]) + rng.integers(-2, 3), 0, len(pieces) - 1))
        p = pieces[j]
        g = (0.06 + size[i]) ** 0.85 * uni(0.35, 1.0)
        s = uni(0.82, 1.22)
        m = int(len(p) / s)
        q = np.interp(np.arange(m) * s, np.arange(len(p)), p) * g
        e = min(len(out), at[i] + m)
        if stereo:
            pan_ = uni(0.08, 0.92)
            out[at[i]:e, 0] += q[: e - at[i]] * np.cos(pan_ * np.pi / 2)
            out[at[i]:e, 1] += q[: e - at[i]] * np.sin(pan_ * np.pi / 2)
        else:
            out[at[i]:e] += q[: e - at[i]]
    if loop:
        out[: SR] += out[n:n + SR]
        return out[:n]
    return out


def scrape(t, speed, f0=300.0, stuff="steel", rough=1.0, count=26):
    """One surface dragged over another. speed: a line 0..1 over time."""
    n = secs(t)
    v = np.broadcast_to(np.asarray(speed, float), n)
    x = rng.standard_normal(n) * 0.35
    bumps = crackle(t, 900 * rough, 2.2)
    x = (x + bumps * 1.4) * v
    x = svf(x, 500 + 7500 * np.clip(v, 0, 1), 0.7, "lp")
    f = tones_of("plate", f0, count)
    base, damp = STUFF[stuff]
    y = np.zeros(n)
    for fi in f:
        if fi > 12000:
            break
        q = float(np.clip(fi * base * (fi / 100) ** (-damp) / 7.0, 3, 90))
        y += svf(x, fi, q, "bp") * uni(0.3, 1.0)
    y = y / (np.std(y) + 1e-9) * 0.25 + x * 0.35
    return y / (np.max(np.abs(y)) + 1e-9)


# ---------------------------------------------------------------- bangs

def bang(t, size=1.0, bright=1.0, long=1.0):
    """An explosion seen from close by: the front, the fire behind it, the ground."""
    n = secs(t)
    tt = t_axis(n)
    front = np.zeros(n)
    k = secs(0.0009 * size ** 0.33 * 3)
    x = np.arange(k * 5) / k
    front[: min(n, k * 5)] = ((1 - x) * np.exp(-1.4 * x))[: min(n, k * 5)]
    cut = 90 + (7500 * bright) * np.exp(-tt / (0.035 * size ** 0.4)) + 900 * np.exp(-tt / (0.28 * long * size ** 0.4))
    fire = svf(tilt(t, -2.0), cut, 0.75, "lp") * (np.exp(-tt / (0.16 * long * size ** 0.45)) * 0.9 + 0.35 * np.exp(-tt / (0.55 * long * size ** 0.45)))
    roll = svf(brown(t), 60 + 240 * np.exp(-tt / (0.5 * long)), 0.8, "lp") * np.exp(-tt / (0.7 * long * size ** 0.4))
    roll *= 1 + 0.6 * wobble(t, 9)
    low = knock(t, 120 / size ** 0.25, 34 / size ** 0.2, 0.06 * size ** 0.3, 0.9 * long * size ** 0.3)
    y = front * 1.4 + fire * 0.55 + roll * 0.42 + low * 0.95
    return y / (np.max(np.abs(y)) + 1e-9)


def crunch(t, density=2600, lo=250, hi=6500, t60=0.35, wet=0.5):
    """Something solid giving way: thousands of tiny breaks close together."""
    x = crackle(t, density, 1.5) * decay(t, t60)
    y = bp(x, lo, hi, 1)
    y = y + wet * bp(crackle(t, density / 6, 1.3) * decay(t, t60 * 1.3), lo * 0.4, hi * 0.35, 1) * 2.0
    y = drive(y / (np.max(np.abs(y)) + 1e-9), 12, "tube")
    return y / (np.max(np.abs(y)) + 1e-9)


def hiss(t, f=4200, q=0.6, breath=0.15):
    """Air let out of a valve."""
    x = svf(rng.standard_normal(secs(t)), f * (1 + breath * wobble(t, 14)), q, "bp")
    return x / (np.max(np.abs(x)) + 1e-9)


def whoosh(t, f0, f1, f2, q=1.1, peak_at=0.4, sharp=2.0):
    """Air being cut: the band rises to f1 at peak_at (0..1 of t) and falls to f2."""
    p = peak_at * t
    f = glide(t, (0, f0), (p, f1), (t, f2))
    a = np.where(t_axis(secs(t)) < p, (t_axis(secs(t)) / p) ** sharp, ((t - t_axis(secs(t))) / (t - p)) ** sharp)
    y = svf(pink(t), f, q, "bp") * np.maximum(a, 0)
    return y / (np.max(np.abs(y)) + 1e-9)


# ---------------------------------------------------------------- rooms

_rooms = {}


def room(kind):
    """How a place answers: a stereo impulse response."""
    if kind in _rooms:
        return _rooms[kind]
    keep = globals()["rng"]
    globals()["rng"] = np.random.default_rng(sum(map(ord, kind)))
    #        length, t60 low, t60 high, first echoes (count, from, to), diffuse from, bright
    spec = {
        "street": (2.6, 1.9, 0.55, (9, 0.028, 0.24), 0.05, 5200),    # hard fronts on both sides
        "square": (3.2, 2.3, 0.6, (7, 0.07, 0.42), 0.11, 4200),      # the open middle of the block
        "inside": (1.9, 1.5, 0.7, (14, 0.006, 0.06), 0.012, 6500),   # a bare concrete storey
        "small": (0.5, 0.32, 0.22, (8, 0.002, 0.018), 0.004, 8500),  # the suit itself
        "far": (4.0, 3.2, 0.5, (6, 0.12, 0.7), 0.16, 1500),          # across the city
        "hall": (4.5, 3.6, 1.8, (16, 0.012, 0.11), 0.03, 7000),      # for music
    }[kind]
    length, low, high, (count, a, b), start, bright = spec
    n = secs(length)
    out = np.zeros((n, 2))
    for c in range(2):
        bands = [(20, 160, low * 1.05), (160, 700, low), (700, 2600, low * 0.62 + high * 0.38), (2600, 18000, high)]
        tail = np.zeros(n)
        for lo_, hi_, t60 in bands:
            x = bp(rng.standard_normal(n), lo_, min(hi_, 20000), 2)
            tail += x * decay(length, t60)
        k = secs(start)
        ramp = np.clip(np.arange(n) / max(1, k) - 0.4, 0, 1) ** 1.5
        tail = lp(tail * ramp, bright, 1)
        out[:, c] = tail / np.sqrt(np.sum(tail ** 2)) * 0.8
    for _ in range(count):
        at = secs(logu(a, b))
        g = 0.42 * (a / (at / SR)) ** 0.55 * rng.choice([-1, 1])
        p = uni(0.1, 0.9)
        m = secs(0.004)
        bounce = lp(np.concatenate([[1.0], np.zeros(m)]) + 0.35 * np.concatenate([np.zeros(1), rng.standard_normal(m) * np.exp(-np.arange(m) / (m / 5))]), bright * 0.9, 1)
        e = min(n, at + len(bounce))
        out[at:e, 0] += bounce[: e - at] * g * np.cos(p * np.pi / 2)
        out[at:e, 1] += bounce[: e - at] * g * np.sin(p * np.pi / 2)
    out = hp(out, 30, 1)
    _rooms[kind] = out / np.sqrt(np.mean(np.sum(out ** 2, 0)))
    globals()["rng"] = keep
    return _rooms[kind]


def conv(x, h):
    if x.ndim == 1 and h.ndim == 2:
        x = np.stack([x, x], 1)
    return sg.fftconvolve(x, h, axes=0) if x.ndim == h.ndim else sg.fftconvolve(x, h[:, None], axes=0)


def in_room(x, kind="street", wet=-12.0, dry=0.0, stereo=None, tail=None):
    """The sound with its place around it. wet and dry in dB."""
    stereo = x.ndim == 2 if stereo is None else stereo
    h = room(kind)
    y = conv(x, h)
    if not stereo:
        y = y.mean(1)
    y = y * db(wet)
    d = x if (x.ndim == 2) == stereo else np.stack([x, x], 1)
    y[: len(d)] += d * db(dry)
    return y if tail is None else fade(y[: secs(tail)], 0.0, tail * 0.35)


def wide(x, amount=0.5, seed_=3):
    """Mono to stereo: the two ears hear the same thing a little differently."""
    g = np.random.default_rng(seed_)
    m = secs(0.011)
    out = []
    for _ in range(2):
        h = g.standard_normal(m) * np.exp(-np.arange(m) / (m / 4.5))
        h = h / np.sqrt(np.sum(h ** 2))
        out.append(x + amount * hp(sg.fftconvolve(x, h)[: len(x)], 180, 1))
    return np.stack(out, 1) / np.sqrt(1 + amount ** 2)


def pan(x, p):
    """p from -1 (left) to 1 (right)."""
    a = (p + 1) * np.pi / 4
    return np.stack([x * np.cos(a), x * np.sin(a)], 1) * np.sqrt(2)


# ---------------------------------------------------------------- the last polish

@njit(cache=True)
def _limit(level, up, down):
    g = np.empty_like(level)
    e = 0.0
    for i in range(len(level)):
        v = level[i]
        k = up if v > e else down
        e = v + (e - v) * k
        g[i] = e
    return g


def limit(x, ceiling=-1.0, release=0.06):
    """No sample above the ceiling, and no click where it holds back."""
    c = db(ceiling)
    a = np.max(np.abs(x), 1) if x.ndim == 2 else np.abs(x)
    need = np.maximum(a / c, 1.0)
    m = secs(0.0025)
    from scipy.ndimage import maximum_filter1d, uniform_filter1d
    need = maximum_filter1d(need, 2 * m + 1)
    need = _limit(need, 0.0, np.exp(-1.0 / (release * SR)))
    need = np.maximum(uniform_filter1d(need, m), np.maximum(a / c, 1.0))
    return x / (need[:, None] if x.ndim == 2 else need)


def squeeze(x, thr=-18.0, ratio=3.0, attack=0.004, release=0.09, make=0.0):
    """A compressor: evens out a sound so that its quiet end is heard too."""
    a = np.max(np.abs(x), 1) if x.ndim == 2 else np.abs(x)
    e = _limit(a, np.exp(-1 / (attack * SR)), np.exp(-1 / (release * SR)))
    lv = 20 * np.log10(np.maximum(e, 1e-6))
    g = db(np.minimum(0.0, (thr - lv) * (1 - 1 / ratio)) + make)
    return x * (g[:, None] if x.ndim == 2 else g)


def punch(x, front=4.0, body=0.0):
    """More (or less) of the first instant against the rest, in dB."""
    a = np.max(np.abs(x), 1) if x.ndim == 2 else np.abs(x)
    fast = _limit(a, np.exp(-1 / (0.0006 * SR)), np.exp(-1 / (0.02 * SR)))
    slow = _limit(a, np.exp(-1 / (0.018 * SR)), np.exp(-1 / (0.05 * SR)))
    k = np.clip((fast - slow) / (fast + 1e-6), 0, 1)
    g = db(front * k + body * (1 - k))
    return x * (g[:, None] if x.ndim == 2 else g)


def _k(x):
    x = shelf(x, 1500, 4.0)
    return hp(x, 38, 2)


def loud(x, window=0.4):
    """How loud it is to an ear, in LUFS, at its loudest moment."""
    y = _k(x)
    p = np.sum(y ** 2, 1) if y.ndim == 2 else y ** 2 * 1.0
    n = min(len(p), secs(window))
    c = np.cumsum(np.concatenate([[0], p]))
    m = np.max(c[n:] - c[:-n]) / secs(window)
    return -0.691 + 10 * np.log10(m + 1e-12)


def loop_of(x, fade_s=0.4):
    """Joins the end to the start: the tail is laid over the beginning."""
    k = secs(fade_s)
    n = len(x) - k
    w = np.sin(np.linspace(0, np.pi / 2, k))
    v = np.cos(np.linspace(0, np.pi / 2, k))
    if x.ndim == 2:
        w, v = w[:, None], v[:, None]
    y = x[:n].copy()
    y[:k] = x[:k] * w + x[n:n + k] * v
    return y


def turns(f, t):
    """The pitch nearest to f that fits a whole number of times into a loop of t seconds."""
    return max(1, round(f * t)) / t


def pitched(x, r):
    """Played r times as fast."""
    m = int(len(x) / r)
    at = np.arange(m) * r
    if r > 1:
        x = lp(x, SR * 0.47 / r, 4)
    if x.ndim == 2:
        return np.stack([np.interp(at, np.arange(len(x)), x[:, c]) for c in range(2)], 1)
    return np.interp(at, np.arange(len(x)), x)


def bent(x, rate):
    """Played at a speed that changes: rate is a line (1 = as it is)."""
    at = np.cumsum(rate)
    at = at[at < len(x) - 2]
    return np.interp(at, np.arange(len(x)), x)
