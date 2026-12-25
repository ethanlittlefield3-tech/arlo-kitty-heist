"""The band that plays the music: strings, brass, basses, a felt piano, drums and the city's own metal.

Nothing here is recorded. A string section is eight to twelve saws that each drift, shake and come in a
little on their own; a drum is a skin, a body, a stick and a room; metal is dsp.struck.
Every instrument gives stereo or mono numbers that peak somewhere near 0.5 at full strength.
"""
import numpy as np
from numba import njit
from dsp import *
import dsp

_STEP = {"C": 0, "C#": 1, "Db": 1, "D": 2, "D#": 3, "Eb": 3, "E": 4, "F": 5, "F#": 6, "Gb": 6, "G": 7, "G#": 8, "Ab": 8,
         "A": 9, "A#": 10, "Bb": 10, "B": 11}


def hz(name):
    """'D3' -> 146.83"""
    return 440.0 * 2.0 ** ((_STEP[name[:-1]] + (int(name[-1]) + 1) * 12 - 69) / 12.0)


def cents(c):
    return 2.0 ** (c / 1200.0)


def even(x, top=0.5):
    return x * (top / (np.max(np.abs(x)) + 1e-9))


def both(x):
    return x if x.ndim == 2 else np.stack([x, x], 1)


# ---------------------------------------------------------------- many players

@njit(cache=True, fastmath=True)
def _players(n, f, ratio, start, vr, vd, vp, dr, dd, dp, ph0, gl, gr, vib_in, shape):
    out = np.zeros((n, 2))
    tau = 2 * np.pi
    for p in range(len(ratio)):
        ph = ph0[p]
        m = ratio[p] / 48000.0
        for i in range(start[p], n):
            k = i - start[p]
            if (k & 31) == 0:
                v = vd[p] * min(1.0, k / vib_in) * np.sin(tau * (vr[p] * i / 48000.0 + vp[p]))
                d = dd[p] * np.sin(tau * (dr[p] * i / 48000.0 + dp[p]))
                m = ratio[p] * (1.0 + v + d) / 48000.0
            dt = f[i] * m
            ph += dt
            if ph >= 1.0:
                ph -= 1.0
            y = 2.0 * ph - 1.0
            if ph < dt:
                a = ph / dt
                y -= a + a - a * a - 1.0
            elif ph > 1.0 - dt:
                a = (ph - 1.0) / dt
                y -= a * a + a + a + 1.0
            if shape > 0.0:                      # rounder: a bow does not make a perfect saw
                y -= shape * y * y * y
            out[i, 0] += y * gl[p]
            out[i, 1] += y * gr[p]
    return out


def section(line, players=9, detune=9.0, late=0.03, vib=0.0035, vib_in=0.5, center=0.0, spread=0.9, drift=0.0012, shape=0.25):
    """Several people playing the same line (hertz over time). detune in cents, late in seconds."""
    r = R()
    n = len(line)
    p = players
    det = cents(r.normal(0, detune * 0.6, p))
    start = np.minimum((r.random(p) * late * SR).astype(np.int64), n - 1)
    at = center + spread * (np.linspace(-1, 1, p) if p > 1 else np.zeros(1)) * 0.95
    at = np.clip(at + r.uniform(-0.05, 0.05, p), -1, 1)
    a = (at + 1) * np.pi / 4
    g = r.uniform(0.75, 1.15, p) / np.sqrt(p)
    return _players(n, np.ascontiguousarray(line, float), det, start, r.uniform(4.7, 6.3, p), vib * r.uniform(0.5, 1.3, p), r.random(p),
                    r.uniform(0.13, 0.7, p), drift * r.uniform(0.4, 1.5, p), r.random(p), r.random(p), g * np.cos(a) * 1.2, g * np.sin(a) * 1.2,
                    max(1.0, vib_in * SR), shape)


def arc(n, attack, release, peak_at=None, floor=0.0, curve=1.0):
    """Up, hold, down; with peak_at a swell that grows until then (0..1)."""
    x = np.arange(n) / SR
    t = n / SR
    a = np.clip(x / max(attack, 1e-4), 0, 1)
    a = np.sin(a * np.pi / 2) ** curve
    b = np.clip((t - x) / max(release, 1e-4), 0, 1)
    b = np.sin(b * np.pi / 2) ** 1.5
    y = a * b
    if peak_at is not None:
        s = np.where(x < peak_at * t, x / (peak_at * t), 1 - 0.55 * (x - peak_at * t) / (t - peak_at * t + 1e-9))
        y = y * (floor + (1 - floor) * np.clip(s, 0, 1) ** 1.4)
    return y


def _wood(y, low=230.0):
    """The box of a stringed instrument."""
    y = peak(y, low, 1.0, 3.0)
    y = peak(y, low * 2.1, 1.2, 2.0)
    y = peak(y, 1250, 0.8, -3.5)
    y = peak(y, 2700, 0.9, 2.5)
    return y


def strings(f, t, vel=0.7, attack=0.35, release=0.8, players=10, center=0.0, spread=0.9, bright=1.0, vib=1.0, swell=None, floor=0.35,
            trem=0.0, sul=0.0, slide=None):
    """A bowed section on one long note. trem: how much they tremble the bow. sul: closer to the bridge, glassier."""
    n = secs(t + release)
    line = np.full(n, float(f))
    if slide:
        line *= 2.0 ** (np.interp(np.arange(n) / SR, [a for a, _ in slide], [b for _, b in slide]) / 12.0)
    x = section(line, players, 9.0, min(0.09, attack * 0.4), 0.0034 * vib, 0.6, center, spread)
    e = arc(n, attack, release, swell, floor)
    k = np.maximum(e, 0.02)
    cut = (520 + f * 1.8) + (8200 * vel ** 1.5 * bright) * k ** 1.2
    y = lp(svf(x, cut, 0.55, "lp"), 6800, 1)
    if sul > 0:
        y = y * (1 - sul) + hp(x, f * 3.2, 1) * sul * 0.8
    y = _wood(y, 240 if f < 260 else 300)
    bow = bp(np.stack([white(n / SR), white(n / SR)], 1)[:n], 1800, 9000, 1) * 0.022 * (0.25 + vel ** 1.5) * bright
    y = y + bow
    if trem > 0:
        rate = uni(11.5, 13.0)
        w = np.stack([wobble(n / SR, rate * 2)[:n], wobble(n / SR, rate * 2)[:n]], 1)
        y = y * (1 - trem * 0.5 + trem * 0.5 * w * 1.3)
    return y * e[:, None] * 0.42 * (0.45 + 0.55 * vel)


def spicc(f, vel=0.7, long=0.13, players=8, center=0.0, spread=0.7, bright=1.0):
    """A short, thrown stroke of a whole section."""
    t = long + 0.22
    n = secs(t)
    r = R()
    x = section(np.full(n, float(f) * cents(r.normal(0, 3))), players, 11.0, 0.011, 0.0, 0.5, center, spread, 0.0006)
    s = np.arange(n) / SR
    e = np.clip(s / 0.006, 0, 1) * (np.exp(-s / (long * 0.62)) * 0.82 + 0.18 * np.exp(-s / (long * 1.6)))
    e *= np.clip((t - s) / 0.05, 0, 1)
    cut = f * 2.0 + 260 + 9500 * bright * vel ** 1.6 * np.exp(-s / 0.045) + 2600 * vel * np.exp(-s / 0.14)
    y = _wood(lp(svf(x, cut, 0.7, "lp"), 7500, 1), 230 if f < 260 else 300)
    scratch = np.stack([bp(white(t), 1100, 8000, 1), bp(white(t), 1100, 8000, 1)], 1)[:n] * (np.exp(-s / 0.022) * np.clip(s / 0.002, 0, 1))[:, None]
    return (y * e[:, None] * 0.62 + scratch * 0.12 * vel * bright) * (0.35 + 0.65 * vel)


def brass(f, t, vel=0.8, attack=0.05, release=0.25, players=5, center=0.0, spread=0.55, growl=0.0, bend=None, swell=None, dark=1.0, scoop=0.6):
    """Low brass: it gets brighter as it gets louder, and it starts a hair under the note."""
    n = secs(t + release)
    s = np.arange(n) / SR
    line = f * 2.0 ** (-scoop * np.exp(-s / 0.035) / 12.0)
    if bend:
        line = line * 2.0 ** (np.interp(s, [a for a, _ in bend], [b for _, b in bend]) / 12.0)
    x = section(line, players, 6.0, min(0.02, attack * 0.4), 0.0016, 0.9, center, spread, 0.0012, 0.0)
    e = arc(n, attack, release, swell, 0.25)
    if swell is None:
        e = e * (0.78 + 0.22 * np.exp(-np.maximum(s - attack, 0) / 0.18))
    cut = f * 1.9 + 180 + (7200 * vel ** 2.0) * dark * np.clip(e, 0, 1) ** 1.7
    y = svf(x, cut, 0.95, "lp") * e[:, None]
    if growl > 0:
        g = 1 + growl * sine(np.full(n, 27.0) * (1 + 0.05 * wobble(n / SR, 5)[:n])) * np.clip(e, 0, 1)
        y = y * g[:, None]
    y = drive(y * 0.8, 3 + 9 * vel ** 2, "tube", 2)
    y = peak(y, 430, 1.2, 3.5)
    y = peak(y, 1150, 1.3, 2.0)
    y = peak(y, 2300, 1.0, -3.0)
    return lp(y, 7200, 1) * 0.5 * (0.35 + 0.65 * vel)


def braam(f, t=2.4, vel=1.0, clash=0.0, players=7, growl=0.35, fall=0.0):
    """The horn of the world's end: brass in four octaves, a plate under it, everything pushed too far.
    clash: a second voice that many semitones off. fall: it sinks by so many at the end."""
    b = [(0, 0), (t * 0.55, 0), (t, -fall)] if fall else None
    y = brass(f, t, vel, 0.07, 0.9, players, 0, 0.8, growl, b, None, 1.0, 1.1) * 0.7
    y = add(y, brass(f * 2, t * 0.94, vel * 0.92, 0.05, 0.8, players, 0, 0.95, growl * 0.7, b, None, 1.0, 0.8), 0.0, 0.85)
    y = add(y, brass(f * 3, t * 0.8, vel * 0.8, 0.06, 0.7, players - 2, 0, 0.9, growl * 0.4, b), 0.008, 0.40)
    y = add(y, brass(f * 4, t * 0.7, vel * 0.8, 0.05, 0.7, players - 2, 0, 1.0, growl * 0.6, b), 0.004, 0.34)
    if clash:
        y = add(y, brass(f * 4 * cents(100 * clash), t * 0.6, vel * 0.75, 0.10, 0.7, players - 2, 0, 0.9, growl * 0.6, b), 0.02, 0.22)
    n = len(y)
    s = np.arange(n) / SR
    y = svf(y, 420 + 8800 * np.clip(s / 0.05, 0, 1) * np.exp(-s / (t * 0.42)) + 900 * np.exp(-s / t), 0.75, "lp")
    y = add(y, both(struck(min(t + 0.8, 3.5), "plate", f * 2.0, "iron", 1500, 28, 1.0)), 0.0, 0.32)
    y = add(y, both(knock(1.2, f * 5.2, f * 1.02, 0.05, 0.9)), 0.0, 0.34)
    y = add(y, both(slap(0.6, 700, 6000, 0.22)), 0.0, 0.16)
    y = drive(hp(even(y, 0.9), 38, 2), 8, "tube", 2)
    return even(y, 0.62)


def _drawn(notes, tail, glide_, dip):
    """Pitch and strength of one unbroken line. notes: (seconds, long, hertz, strength); a gap ends the breath."""
    end = max(a + l for a, l, _, _ in notes) + tail
    n = secs(end)
    f = np.empty(n)
    e = np.zeros(n)
    f[:] = notes[0][2]
    x = np.arange(n) / SR
    for k, (a, l, h, v) in enumerate(notes):
        i, j = secs(max(a, 1e-9)) - 1, min(n, secs(a + l))
        joined = k > 0 and a - (notes[k - 1][0] + notes[k - 1][1]) < 0.12
        f[i:] = h
        if joined:                                           # The finger slides a little before the beat.
            g = secs(glide_ * (0.7 + 0.3 * min(2.0, abs(np.log2(h / notes[k - 1][2])) * 2)))
            q = max(0, i - g // 2)
            w = 0.5 - 0.5 * np.cos(np.pi * np.arange(g) / g)
            m = min(g, n - q)
            f[q:q + m] = np.exp(np.log(notes[k - 1][2]) * (1 - w[:m]) + np.log(h) * w[:m])
        # Every long note leans forward: a little more until two thirds of it, then it gives way.
        p = (x[i:j] - a) / l
        shape = 0.84 + 0.16 * np.sin(np.clip(p * 0.75, 0, 1) * np.pi) if l > 0.7 else np.full(j - i, 0.95)
        e[i:j] = v * shape
        if joined and dip > 0:
            m = secs(0.05)
            u = max(0, i - m)
            e[u:i + m] *= 1 - dip * (0.5 + 0.5 * np.cos(np.pi * np.linspace(-1, 1, min(n, i + m) - u)))
    return f, e


def _breathe(e, up, down):
    """Strength cannot jump: it rises in `up` seconds and falls in `down`."""
    y = dsp._limit(e, np.exp(-1.0 / (up * SR)), np.exp(-1.0 / (down * SR)))
    return y


def bowed(notes, players=11, center=0.0, spread=0.85, bright=1.0, vib=1.25, up=0.045, tail=0.8, dip=0.22, porta=0.085):
    """A section playing a whole tune in one breath, sliding from note to note as strings do."""
    f, e = _drawn(notes, tail, porta, dip)
    n = len(f)
    x = section(f, players, 8.0, 0.03, 0.0036 * vib, 0.35, center, spread)
    e = _breathe(e, up, tail / 5.0)
    cut = 560 + f * 1.8 + 8600 * bright * np.clip(e, 0, 1.05) ** 1.6
    y = lp(svf(x, cut, 0.55, "lp"), 7000, 1)
    y = _wood(y, 240 if notes[0][2] < 300 else 300)
    bow = np.stack([bp(white(n / SR), 1800, 9000, 1), bp(white(n / SR), 1800, 9000, 1)], 1)[:n]
    y = y + bow * (0.024 * np.clip(e, 0, 1) ** 1.5)[:, None] * bright
    return y * (e * (0.45 + 0.55 * np.clip(e, 0, 1)))[:, None] * 0.44


def blown(notes, players=6, center=0.0, spread=0.6, up=0.035, tail=0.45, growl=0.08, dark=1.0, dip=0.35):
    """Horns and low brass on one line: each note tongued, the louder the brighter."""
    f, e = _drawn(notes, tail, 0.045, dip)
    n = len(f)
    s = np.arange(n) / SR
    x = section(f, players, 6.0, 0.012, 0.0018, 0.6, center, spread, 0.0012, 0.0)
    e = _breathe(e, up, tail / 5.0)
    cut = f * 1.9 + 180 + 7600 * dark * np.clip(e, 0, 1.05) ** 2.6
    y = svf(x, cut, 0.95, "lp") * e[:, None]
    if growl > 0:
        y = y * (1 + growl * np.sin(2 * np.pi * np.cumsum(27.0 * (1 + 0.05 * wobble(n / SR, 5)[:n])) / SR) * e)[:, None]
    y = drive(y * 0.8, 9, "tube", 2)
    y = peak(y, 430, 1.2, 3.5)
    y = peak(y, 1150, 1.3, 2.0)
    y = peak(y, 2300, 1.0, -2.0)
    return lp(y, 7600, 1) * 0.5 * (0.45 + 0.55 * np.clip(e, 0, 1))[:, None]


def voices(f, t, vel=0.6, vowel="oo", attack=0.6, release=1.4, singers=12, center=0.0, spread=0.95, swell=None):
    """People far away, singing one vowel. Only ever a colour behind the strings."""
    n = secs(t + release)
    x = section(np.full(n, float(f)), singers, 15.0, 0.12, 0.0085, 0.7, center, spread, 0.0022, 0.1)
    x = x + np.stack([bp(white(n / SR), 900, 6000, 1), bp(white(n / SR), 900, 6000, 1)], 1)[:n] * 0.10
    peaks = {"oo": ((330, 5, 6), (780, 6, 0), (2500, 9, -13)), "oh": ((470, 5, 5), (850, 6, 1), (2600, 9, -10)), "ah": ((690, 4.5, 4), (1130, 6, 2), (2750, 9, -6))}[vowel]
    y = sum(svf(x, p, q, "bp") * db(g) for p, q, g in peaks) + lp(x, 300, 2) * 0.25
    return y * arc(n, attack, release, swell, 0.3)[:, None] * 0.6 * (0.4 + 0.6 * vel)


# ---------------------------------------------------------------- basses and keys

def growler(f, t, vel=0.8, cut=900.0, sweep=1800.0, q=1.5, gain=11.0, sub=0.55):
    """The synthetic bass: two saws, a square below, a filter that snaps shut, and drive so that small speakers have it too."""
    n = secs(t + 0.06)
    s = np.arange(n) / SR
    x = saw(f * cents(-7), n / SR)[:n] * 0.5 + saw(f * cents(6), n / SR)[:n] * 0.5 + square(f * 0.5, n / SR, 0.42)[:n] * 0.35
    c = cut + sweep * vel ** 1.5 * np.exp(-s / 0.07)
    y = svf(x, c, q, "lp")
    e = np.clip(s / 0.003, 0, 1) * (0.62 + 0.38 * np.exp(-s / 0.06)) * np.clip((n / SR - s) / 0.045, 0, 1)
    y = drive(y * e * 0.55, gain, "tube", 2)
    y = y + sub * sine(f, n / SR, 0.0)[:n] * e
    return y * 0.42 * (0.3 + 0.7 * vel)


def felt(f, t=6.0, vel=0.5, soft=1.0):
    """An old upright with felt on its strings, played alone in a big room."""
    n = max(5, min(26, int(7000 / f)))
    k = np.arange(1, n + 1)
    fk = f * k * np.sqrt(1 + 0.00042 * k ** 2)
    hammer = 1 / (1 + (fk / (620 + 1900 * vel ** 1.3 / soft)) ** 2)
    amp = hammer * (np.abs(np.sin(np.pi * k / 7.3)) + 0.12) / k ** 0.55
    long = 9.5 * (f / 130.0) ** -0.55
    ff, tt, aa = [], [], []
    for c, a, l in ((-0.7, 0.7, 1.0), (0.0, 1.0, 0.45), (0.9, 0.6, 1.25)):
        ff.append(fk * cents(c + dsp.uni(-0.25, 0.25)))
        tt.append(long * l / (1 + 0.11 * k ** 1.25))
        aa.append(amp * a * dsp.uni(0.8, 1.2, n))
    y = modes(t, np.concatenate(ff), np.concatenate(tt), np.concatenate(aa))
    y = even(y, 0.5) * np.clip(np.arange(secs(t)) / (0.004 * SR), 0, 1) * np.clip((t - np.arange(secs(t)) / SR) / 0.4, 0, 1)
    thump = lp(knock(t, 150, 78, 0.02, 0.10) * 0.10 + bp(white(t), 180, 900, 1) * decay(t, 0.05, 0.002) * 0.05, 1400, 2)
    y = y + thump * vel
    return wide(y, 0.35, int(f)) * (0.3 + 0.7 * vel)


def glassy(f, t=5.0, vel=0.5, bend=0.0):
    """Bowed metal: a plate that sings because something keeps rubbing it."""
    n = secs(t)
    out = np.zeros((n, 2))
    for c in range(2):
        x = pink(t) * (0.6 + 0.4 * wobble(t, 6))
        y = np.zeros(n)
        for m, g in ((1.0, 1.0), (2.003, 0.55), (2.76, 0.30), (4.07, 0.16), (5.42, 0.10)):
            fm_ = f * m * cents(dsp.uni(-4, 4)) * (1 + 0.0015 * wobble(t, 1.3)) * 2.0 ** (bend * np.linspace(0, 1, n) / 12)
            y += svf(x, fm_, 90.0, "bp") * g * (0.7 + 0.3 * wobble(t, 0.9))
        out[:, c] = y
    return even(out, 0.5) * arc(n, t * 0.38, t * 0.5)[:, None] * (0.3 + 0.7 * vel)


def breath(t, f0=300.0, f1=1200.0, vel=0.5):
    """Air through the ruins."""
    n = secs(t)
    out = np.stack([svf(pink(t), glide(t, (0, f0), (t * 0.55, f1 * dsp.uni(0.8, 1.2)), (t, f0)), 1.3, "bp") for _ in range(2)], 1)
    return even(out, 0.5) * arc(n, t * 0.45, t * 0.5)[:, None] * vel


_KETTLE = np.array([1.0, 1.504, 1.742, 2.0, 2.245, 2.494, 2.8, 2.979, 3.462, 3.98])


def timp(f, vel=0.8, t=3.0):
    """A kettle drum: the one skin that has a note."""
    hard = 180 + 900 * vel ** 1.5
    fk = f * _KETTLE * (1 + R().uniform(-0.004, 0.004, len(_KETTLE)))
    amp = np.array([1.0, 0.8, 0.25, 0.6, 0.2, 0.42, 0.12, 0.25, 0.15, 0.1]) / (1 + (fk / hard) ** 2) * np.exp(R().normal(0, 0.18, len(_KETTLE)))
    y = modes(t, fk, 2.6 * (f / fk) ** 0.8, amp, 0.02, 0.06)
    y = even(y, 0.6) + 0.30 * vel * slap(t, 120, 1500, 0.12, 0.002) + 0.10 * vel ** 2 * slap(t, 900, 5000, 0.05)
    return fade(drive(y, 2 + 5 * vel), 0.0008, 0.05) * 0.8 * vel ** 1.2


def bell(f, t=5.0, vel=0.7):
    """A tuned bar of steel, struck once."""
    y = struck(t, "bell", f, "steel", 1200 + 5200 * vel, 12, 1.1)
    return wide(even(y, 0.5), 0.3, int(f)) * vel


def riser(t, f0=110.0, f1=440.0, vel=0.7):
    """Something winds itself up until the next bar."""
    n = secs(t)
    x = np.linspace(0, 1, n)
    f = f0 * (f1 / f0) ** (x ** 1.4)
    tone = section(f, 9, 22.0, 0.01, 0.004, 0.2, 0.0, 0.95, 0.002, 0.0)
    air = np.stack([pink(t), pink(t)], 1)
    y = svf(tone, 300 + 5200 * x ** 2, 0.9, "lp") * 0.5 + svf(air, 500 + 8500 * x ** 2.2, 1.6, "bp") * 0.35
    y *= (x ** 2.2)[:, None] * (1 + 0.35 * np.sin(2 * np.pi * np.cumsum(4 + 12 * x) / SR))[:, None]
    return even(y, 0.5) * vel


# ---------------------------------------------------------------- drums

_SKIN = np.array([1, 1.594, 2.136, 2.296, 2.653, 2.918, 3.156, 3.501, 3.600, 3.652, 4.060, 4.154, 4.601, 4.832, 5.131])


def skin(t, f0, t60, hard, bend=0.25, spread=0.5):
    """A stretched skin; it starts sharp and settles, and it is never hit in the same spot twice."""
    r = R()
    f = f0 * _SKIN * (1 + r.uniform(-0.012, 0.012, len(_SKIN)))
    amp = np.exp(r.normal(0, spread, len(f))) / (1 + (f / hard) ** 2) * np.r_[1.4, 1.1, np.full(len(f) - 2, 0.75)]
    y = modes(t, f, t60 * (f0 / f) ** 0.75, amp, bend, 0.045)
    return y / (np.max(np.abs(y)) + 1e-9)


def _blow(t, body, hand, stick, hard):
    """What every drum has besides its tone: the skin being pressed in, the hand's width of noise, the stick.
    body, hand, stick: (from Hz, to Hz, seconds to fall by 60 dB, dB)."""
    y = zeros(t)
    for (lo, hi, t60, g), more, up in ((body, 3, 0.0025), (hand, 7, 0.0012), (stick, 10, 0.0004)):
        y = add(y, slap(t, lo, hi, t60 * uni(0.85, 1.2), up), 0.0, db(g + more * (hard - 1)))
    return y


def _press(y, push, hold=2.4):
    """Loud, but not broken: the tail is brought up, the first moment keeps its shape, only its very top is rounded."""
    y = squeeze(even(y, 1.0), -15, hold, 0.0008, 0.07)
    return drive(even(y, 1.0), push, "soft")


def _giant(i, hard):
    t = 2.4
    y = mix((skin(t, uni(47, 51), 1.15, 170 + 330 * hard, 0.40), 0), (knock(t, 170, uni(50, 54), 0.045, 0.75), 0), (knock(t, uni(310, 370), 122, 0.022, 0.24), -4 + 2 * hard),
            (_blow(t, (130, 800, 0.30, -2), (600, 3400, 0.16, -5), (2400, 9500, 0.05, -7), hard), 0), (struck(t, "pipe", uni(88, 96), "dead", 900, 10, 2.4), -10))
    return _press(y, 4 + 4 * hard)


def _low(i, hard):
    t = 1.2
    f = uni(68, 73)
    y = mix((skin(t, f, 0.52, 260 + 560 * hard, 0.34), 1), (knock(t, 235, f * 1.02, 0.03, 0.36), -1), (knock(t, uni(370, 440), 155, 0.014, 0.16), -5 + 2 * hard),
            (_blow(t, (170, 1000, 0.22, -3), (800, 4200, 0.12, -4), (2800, 11000, 0.04, -6), hard), 0))
    return _press(y, 5 + 5 * hard)


def _tom(f0):
    def f(i, hard):
        t = 1.1
        k = f0 * uni(0.975, 1.025)
        y = mix((skin(t, k, 0.46 * (100 / f0) ** 0.4, 420 + 1100 * hard, 0.26), 1), (knock(t, k * 2.6, k, 0.018, 0.3), -2),
                (_blow(t, (f0 * 2, 1400, 0.16, -4), (1000, 5200, 0.09, -4), (3200, 12000, 0.03, -6), hard), 0))
        return _press(y, 4 + 5 * hard)
    return f


def _snare(i, hard):
    """Not a kit: a row of field drums, none quite together."""
    t = 0.8
    y = zeros(t)
    for k in range(5):
        a = abs(R().normal(0, 0.006))
        y = add(y, skin(t, uni(168, 215), 0.20, 1700, 0.16), a, 0.42)
        y = add(y, even(bp(white(t), 1300, 11000, 1) * decay(t, uni(0.17, 0.30), 0.0008), 0.5), a, 0.45 + 0.55 * hard)
        y = add(y, slap(t, 900, 5200, 0.06), a, 0.3 + 0.3 * hard)
    return drive(even(y[: secs(t)], 0.8), 4)


def _brake(i, hard):
    """A brake drum off a truck: the city's snare."""
    t = 1.2
    k = uni(0.985, 1.015)
    y = mix((struck(t, "bell", 588 * k, "iron", 7000, 12, 0.32, 0.01), 0), (struck(t, "plate", 330 * k, "sheet", 5200, 26, 0.28), -2),
            (slap(t, 900, 7000, 0.12), -4), (slap(t, 3000, 13000, 0.04), -5), (knock(t, 380, 170, 0.012, 0.10), -4))
    return drive(even(y, 1.0), 6)


def _rim(i, hard):
    t = 0.35
    return mix((struck(t, "bar", uni(820, 940), "wood", 4200, 7, 0.9), 0), (slap(t, 1200, 7000, 0.006), -3), (struck(t, "block", uni(340, 400), "wood", 2200, 8), -5))


def _anvil(i, hard):
    t = 1.6
    y = mix((struck(t, "bar", hz("D5") * uni(0.992, 1.008), "steel", 6500, 12, 0.42, 0.01), 0), (struck(t, "bar", hz("A5") * uni(0.99, 1.01), "steel", 9000, 9, 0.26), -6),
            (slap(t, 2200, 12000, 0.035), -5), (knock(t, 420, 190, 0.01, 0.06), -5))
    return drive(even(y, 1.0), 4)


def _plate(i, hard):
    t = 2.4
    y = mix((struck(t, "plate", hz("D3") * uni(0.985, 1.015), "sheet", 1700 + 2600 * hard, 30, 0.8), 0), (struck(t, "plate", hz("A3") * uni(0.98, 1.02), "iron", 3200, 22, 0.5), -5),
            (slap(t, 900, 9000, 0.09), -9 + 3 * hard), (knock(t, 240, 92, 0.018, 0.18), -2))
    return drive(even(y, 1.0), 6)


def _pipe(note, long=0.45):
    def f(i, hard):
        t = 1.4
        k = hz(note) * uni(0.994, 1.006)
        return mix((struck(t, "pipe", k, "alu", 2600 + 3000 * hard, 10, long), 0), (struck(t, "pipe", k * 2.01, "alu", 6000, 6, long * 0.6), -10), (slap(t, 1500, 8000, 0.03), -12))
    return f


def _tick(i, hard):
    t = 0.16
    return hp(mix((struck(t, "bar", uni(3100, 3900), "sheet", 14000, 6, 0.22), 0), (slap(t, 5000, 15000, 0.004), -2)), 2600, 2)


def _shake(i, hard):
    t = 0.18
    x = bp(crackle(t, 6500, 2.2) + 0.5 * white(t), 4200, 15000, 1) * env(t, (0, 0), (0.016, 1), (0.05, 0.4), (0.11, 0.08), (t, 0))
    return even(x, 0.8)


def _chain(i, hard):
    """Links of a crane's chain dropped on a deck."""
    t = 0.9
    y = zeros(t)
    for k in range(int(uni(9, 15))):
        y = add(y, struck(0.3, "bar", logu(1400, 4200), "sheet", 9000, 5, uni(0.2, 0.5)), abs(R().normal(0.02, 0.09)), uni(0.2, 0.9))
    return hp(even(y[: secs(t)], 0.8), 700, 1)


def _step(i, hard):
    """Two giant drums and a kettle as one blow: a walk, but clearly a drummer's. The rubble belongs to the game."""
    t = 2.8
    y = mix((_giant(i, 1.0), 1), (_low(i, 1.0), -3, uni(0.0, 0.006)), (timp(hz("D2"), 1.0, t), -3), (knock(t, 125, 40, 0.09, 1.1), 0),
            (struck(t, "plate", 73.4, "iron", 700, 24, 0.6), -12), (_blow(t, (200, 1400, 0.36, -5), (900, 4200, 0.18, -5), (2600, 9500, 0.06, -5), 1.0), 0))
    return _press(y, 5, 2.2)


def _sweep(i, hard):
    """A big cymbal rubbed louder and louder."""
    t = 3.4
    x = np.zeros(secs(t))
    for f in logu(1900, 11000, 46):
        x += sine(f, t) * uni(0.2, 1.0) * (0.6 + 0.4 * wobble(t, 7))
    x = even(x, 0.6) + 0.35 * even(hp(white(t), 3500, 1), 0.6)
    e = np.linspace(0, 1, secs(t)) ** 2.4
    return svf(x * e, 1500 + 11000 * e, 0.7, "lp")


def _boom(i, hard):
    """The floor drops away: under a downbeat that matters."""
    t = 3.4
    f = glide(t, (0, 92), (0.12, 61), (1.2, 41), (t, 34))
    y = sine(f) * decay(t, 2.6, 0.003)
    return drive(y, 9) + 0.25 * bp(brown(t), 60, 400, 1) * decay(t, 1.2, 0.004)


KINDS = {
    "giant": (_giant, 4), "low": (_low, 6), "tom1": (_tom(92), 6), "tom2": (_tom(128), 6), "tom3": (_tom(176), 6), "snare": (_snare, 7), "rim": (_rim, 5),
    "anvil": (_anvil, 5), "plate": (_plate, 4), "pipe_d": (_pipe("D4"), 4), "pipe_a": (_pipe("A3"), 4), "pipe_eb": (_pipe("Eb4"), 3), "tick": (_tick, 6),
    "shake": (_shake, 7), "chain": (_chain, 5), "step": (_step, 4), "sweep": (_sweep, 2),
    "brake": (_brake, 6), "boom": (_boom, 2),
}
_bank = {}
_turn = {}


def drum(kind, vel=0.8):
    """A blow, soft or hard: another take every time."""
    level_ = 0 if vel < 0.55 else 1
    key = (kind, level_)
    if key not in _bank:
        keep = dsp.rng
        dsp.seed("drum/%s/%d" % key)
        fn, takes = KINDS[kind]
        _bank[key] = [fade(even(hp(np.asarray(fn(i, 0.25 if level_ == 0 else 1.0), float), 28, 1), 0.8), 0.0006, 0.02) for i in range(takes)]
        dsp.rng = keep
        _turn[key] = 0
    k = _bank[key]
    _turn[key] = (_turn[key] + 1 + (int(R().random() * (len(k) - 1)) if len(k) > 2 else 0)) % len(k)
    return k[_turn[key]] * vel ** 1.25


def reset():
    """The same order of takes whatever was rendered before."""
    for k in _turn:
        _turn[k] = 0
