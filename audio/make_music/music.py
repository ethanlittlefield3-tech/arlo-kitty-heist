"""Renders the music: python3 audio/make_music/music.py [names]   (title calm fight boss win lose wave task bossin)

Everything is written here, note by note, and played by instruments.py. One small tune goes through all of it:

    D  A  G  Eb  D        up a fifth, and down again past the flat second, which is the thing that hurts

In the title it is a lonely piano. Calm hints at it, the fight throws it about, the Landlord's low brass owns it,
and when the block is won the Eb is an E at last and the last chord is D major.

Pieces that belong together have the same tempo, bars and chords, so the game can lay them over each other.
"""
import os
import sys
import time
from concurrent.futures import ProcessPoolExecutor
import numpy as np
import soundfile as sf
from scipy.fft import irfft, rfft

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, "..", "studio")]          # dsp.py is the studio's
import dsp  # noqa: E402
from dsp import *  # noqa: E402,F403
import instruments as band  # noqa: E402
from instruments import *  # noqa: E402,F403

OUT = os.path.join(HERE, "..", "music")


# ---------------------------------------------------------------- the desk

_halls = {}


def hall(kind):
    """The two rooms of the music: 'hall' is where the players sit, 'deep' is the city behind them."""
    if kind not in _halls:
        if kind == "hall":
            x = room("hall")
        else:
            keep = dsp.rng
            dsp.rng = np.random.default_rng(77)
            n = secs(6.5)
            x = np.zeros((n, 2))
            for c in range(2):
                for lo, hi, t60 in ((25, 140, 4.6), (140, 500, 5.2), (500, 1800, 4.0), (1800, 6000, 2.2), (6000, 14000, 1.0)):
                    x[:, c] += bp(dsp.rng.standard_normal(n), lo, hi, 2) * decay(6.5, t60)
            ramp = np.clip((np.arange(n) / SR - 0.035) / 0.09, 0, 1) ** 1.2
            x = hp(x * ramp[:, None], 60, 1)
            x /= np.sqrt(np.mean(np.sum(x ** 2, 0)))
            dsp.rng = keep
        _halls[kind] = x
    return _halls[kind]


def ring(fn, x, lead=1.5):
    """Runs a filter or a compressor over a loop as if it had always been going round."""
    k = min(secs(lead), len(x))
    return fn(np.concatenate([x[-k:], x]))[k:]


class Desk:
    """Tracks, two rooms and a master. A loop writes past its end into its own beginning."""

    def __init__(self, n, loop=True):
        self.n = n
        self.loop = loop
        self.buf = {}
        self.set = {}

    def track(self, name, gain=0.0, hall=-14.0, deep=None, fn=None):
        self.buf[name] = np.zeros((self.n, 2))
        self.set[name] = (gain, hall, deep, fn)

    def put(self, name, x, at, gain=0.0, pan=0.0):
        """x at `at` seconds; pan -1 left to 1 right."""
        b = self.buf[name]
        i = int(round(at * SR))
        if x.ndim == 1:
            a = (pan + 1) * np.pi / 4
            x = np.stack([x * np.cos(a), x * np.sin(a)], 1) * 1.2
        elif pan:
            x = x * np.array([[1 - max(0, pan), 1 + min(0, pan)]])
        x = x * db(gain)
        if i < 0:
            if self.loop:
                i += self.n
            else:
                x = x[-i:]
                i = 0
        while len(x):
            i %= self.n if self.loop else 1 << 60
            if i >= self.n:
                return
            k = min(self.n - i, len(x))
            b[i:i + k] += x[:k]
            x = x[k:]
            i += k
            if not self.loop:
                return

    def mix(self, glue=2.0, low_mono=140.0, light=2.0, low=0.0, box=-3.2):
        """light: dB above 3 kHz, low: dB below 90 Hz, box: dB around 270 Hz, where the game's own noises live."""
        out = np.zeros((self.n, 2))
        sends = {"hall": np.zeros((self.n, 2)), "deep": np.zeros((self.n, 2))}
        for name, b in self.buf.items():
            gain, h, d, fn = self.set[name]
            x = b
            if fn:
                x = ring(fn, x) if self.loop else fn(x)
            x = x * db(gain)
            out += x
            if h is not None:
                sends["hall"] += x * db(h)
            if d is not None:
                sends["deep"] += x * db(d)
        for kind, s in sends.items():
            if not np.any(s):
                continue
            floor = 150 if kind == "hall" else 90                    # A boomy room eats every beat.
            s = ring(lambda y: hp(y, floor, 2), s) if self.loop else hp(s, floor, 2)
            h = hall(kind)
            m = self.n if self.loop else next_fast_len(self.n + len(h))
            wrapped = np.zeros((m, 2))
            k = min(len(h), m)
            wrapped[:k] = h[:k]
            if len(h) > m:
                wrapped[:len(h) - m] += h[m:]
            y = irfft(rfft(s, m, axis=0) * rfft(wrapped, m, axis=0), m, axis=0)[:self.n]
            out += y

        def master(x):
            mid, side = (x[:, 0] + x[:, 1]) / 2, (x[:, 0] - x[:, 1]) / 2
            side = hp(side, low_mono, 2)
            x = np.stack([mid + side, mid - side], 1)
            x = hp(x, 34, 2)
            if light:
                x = shelf(x, 3000, light)
            if low:
                x = shelf(x, 90, low, False)
            if box:
                x = peak(x, 270, 0.8, box)
            if glue:
                lv = 20 * np.log10(np.sqrt(np.mean(x ** 2)) + 1e-9)
                x = squeeze(x, lv + 5.0, glue, 0.030, 0.28)
            return x
        return ring(master, out) if self.loop else master(out)


def lufs(x):
    """Loudness of a whole piece, quiet parts left out (as BS.1770 does)."""
    y = dsp._k(x)
    p = np.sum(y ** 2, 1)
    w, h = secs(0.4), secs(0.1)
    c = np.cumsum(np.concatenate([[0], p]))
    i = np.arange(0, max(1, len(p) - w), h)
    b = (c[np.minimum(i + w, len(p))] - c[i]) / w
    lv = -0.691 + 10 * np.log10(b + 1e-12)
    keep = lv > -70
    if not keep.any():
        return -99.0
    rel = -0.691 + 10 * np.log10(np.mean(b[keep])) - 10
    return float(-0.691 + 10 * np.log10(np.mean(b[lv > max(rel, -70)])))


def together(stems, target, ceiling=-1.5, loop=True, sums=()):
    """One level and one limiter for stems that will sound at once: what is taken off the sum is taken off each.
    sums: the other ways the game lays them over each other; none of them may be too loud either."""
    for _ in range(3):
        g = db(target - lufs(sum(stems.values())))
        k = _gain(sum(stems.values()) * g, ceiling, loop)
        for some in sums:
            k = np.minimum(k, _gain(sum(stems[s] for s in some) * g, ceiling, loop))
        for s in stems:
            stems[s] = stems[s] * g * k[:, None]
    return stems


def _gain(x, ceiling, loop):
    a = np.max(np.abs(x), 1)
    k = secs(1.0)
    b = np.concatenate([a[-k:], a, a[:k]]) if loop else a
    one = np.stack([b, b], 1)
    y = limit(one, ceiling, 0.12)[:, 0] / np.maximum(b, 1e-9)
    y = np.where(b < 1e-7, 1.0, y)
    return y[k:-k] if loop else y


def save(name, x, q=0.5):
    os.makedirs(OUT, exist_ok=True)
    p = os.path.join(OUT, name + ".ogg")
    with sf.SoundFile(p, "w", SR, 2, format="OGG", subtype="VORBIS", compression_level=1.0 - q) as f:
        for i in range(0, len(x), 24000):
            f.write(x[i:i + 24000].astype(np.float32))
    back = sf.info(p).frames
    print("%-10s %6.2f s  %8d samples%s  %6.1f LUFS  peak %5.1f dB  %4.0f KB" % (
        name, len(x) / SR, len(x), "" if back == len(x) else " (READS BACK %d!)" % back, lufs(x), 20 * np.log10(np.max(np.abs(x)) + 1e-9), os.path.getsize(p) / 1024), flush=True)


# ---------------------------------------------------------------- writing notes down

CHORDS = {"D": ("D", "F", "A"), "D5": ("D", "A"), "Bb": ("Bb", "D", "F"), "Eb": ("Eb", "G", "Bb"), "G": ("G", "Bb", "D"), "F": ("F", "A", "C"),
          "C": ("C", "E", "G"), "A": ("A", "E", "D"), "DM": ("D", "F#", "A"), "GM": ("G", "B", "D"), "AM": ("A", "C#", "E")}


def near(tone, low):
    """The first note of that name at or above `low` (a name with its octave)."""
    f = hz(tone + "0")
    while f < hz(low) * 0.999:
        f *= 2
    return f


def voicing(chord, *lows):
    """One tone of the chord for each lowest note given: the tones take turns."""
    tones = CHORDS[chord]
    return [near(tones[i % len(tones)], low) for i, low in enumerate(lows)]


def steps(text):
    """'X..x.o' -> (step, strength) for each letter: X hard, x plain, o soft, - ghost."""
    power = {"X": 1.0, "x": 0.72, "o": 0.45, "-": 0.26}
    return [(i, power[c]) for i, c in enumerate(text.replace(" ", "")) if c in power]


def pump(n, bar, at, depth=3.0, back=0.13):
    """What sounds on steps aside for a moment on the beats `at` (in bars): the blows stay clear."""
    y = np.zeros(n)
    k = secs(back * 4)
    shape = np.exp(-np.arange(k) / SR / back)
    m = secs(0.006)
    shape = np.concatenate([np.sin(np.linspace(0, np.pi / 2, m)) ** 2, shape])
    for b in range(int(round(n / SR / bar))):
        for a in at:
            i = int(round((b + a) * bar * SR)) - m
            j = np.arange(i, i + len(shape)) % n
            y[j] = np.maximum(y[j], shape)
    g = db(-depth * y)[:, None]

    def fn(x):
        if len(x) == n:
            return x * g
        return x * np.concatenate([g[-(len(x) - n):], g])
    return fn


def human(ms=5.0):
    return float(np.clip(R().normal(0, ms * 0.5), -ms * 1.4, ms * 1.4)) / 1000.0


# ---------------------------------------------------------------- calm and fight: 32 bars, 106.667 beats a minute

STEP = 6750 / SR
BEAT = STEP * 4
BAR = STEP * 16
BARS = 32
FIGHT_N = 6750 * 16 * BARS
#        1    2    3    4    5    6    7     8    9    10   11   12   13   14   15    16    17    18    19   20   21    22    23   24   25   26   27    28   29   30   31    32
GRID = ["D", "D", "D", "D", "D", "D", "Bb", "Eb", "D", "D", "D", "D", "G", "G", "Eb", "Eb", "Bb", "Bb", "F", "G", "Eb", "Eb", "D", "C", "D", "D", "Bb", "C", "D", "G", "Eb", "Eb"]
ROOT = {"D": "D", "Bb": "Bb", "Eb": "Eb", "G": "G", "F": "A", "C": "C"}      # F stands on its third: the bass walks


def low_root(chord, low="Bb1"):
    return near(ROOT[chord], low)


def calm():
    dsp.seed("music/calm")
    band.reset()
    d = Desk(FIGHT_N)
    d.track("piano", -1, -7, -9)
    d.track("pad", -9, -8, -12)
    d.track("metal", -11, -6, -6)
    d.track("bass", -7, -20, None)
    d.track("drum", -10, -9, -9)
    d.track("air", -20, -10, -8)
    # The pad breathes with the chords, two bars at a time.
    b = 0
    while b < BARS:
        m = 1
        while b + m < BARS and GRID[b + m] == GRID[b] and m < 4:
            m += 1
        c = GRID[b]
        for f, g in zip([low_root(c, "D2")] + voicing(c, "A2", "D3", "F3") + [near(CHORDS[c][-1], "A3")], (0, -3, -4, -5, -8)):
            d.put("pad", strings(f, m * BAR + 0.5, 0.46, 1.3, 2.2, 9, 0, 0.9, 0.75, 0.9, 0.55, 0.45), b * BAR - 0.35, g)
        b += m
    # A pulse that is felt more than heard.
    for b in range(BARS):
        c = GRID[b]
        f = low_root(c, "D2") if c != "D" else hz("D2")
        for s, v in steps("X..o..x.......o." if b % 4 != 3 else "X..o..x...o..o.-"):
            d.put("bass", growler(f, 0.24, v * 0.62, 170 + 90 * np.sin(2 * np.pi * b / 16) ** 2, 420, 1.1, 8, 0.8), b * BAR + s * STEP + human(3))
        if b % 2 == 0:
            d.put("drum", drum("low", 0.42), b * BAR + human(4), 0, uni(-0.2, 0.2))
        if b % 8 == 7:
            for s, v in steps("..........o.o.xx"):
                d.put("drum", drum("tom1", v * 0.6), b * BAR + s * STEP + human(6), -3, 0.3)
        if b % 8 == 0:
            d.put("drum", drum("giant", 0.6), b * BAR + human(4))
    # The tune, only its shape, and never finished until the loop comes round.
    tune = [(0, "D4", .48), (6, "A4", .42), (18, "G4", .36), (24, "Eb4", .36), (28, "D4", .30),
            (36, "D4", .40), (42, "A4", .40), (50, "Bb4", .34), (56, "G4", .30),
            (64, "D5", .46), (69, "A4", .38), (76, "G4", .36), (80, "Eb4", .42), (88, "D4", .38),
            (100, "A4", .34), (107, "F4", .30), (112, "A4", .36), (116, "G4", .34), (120, "Eb4", .42)]
    for beat, n, v in tune:
        d.put("piano", felt(hz(n), 6.5, v), beat * BEAT + human(16), 0, uni(-0.15, 0.15))
        if uni(0, 1) < 0.4:
            d.put("piano", felt(hz(n) / 2, 6.0, v * 0.7), beat * BEAT + human(16) + 0.01, -5)
    # The city answers now and then.
    for beat, kind, v, p in ((10, "pipe_d", .4, -.6), (22, "plate", .35, .5), (29, "pipe_eb", .4, .7), (41, "pipe_a", .4, -.5), (53, "pipe_d", .35, .6), (61, "plate", .4, -.7),
                             (74, "pipe_a", .4, .4), (85, "pipe_eb", .42, -.6), (94, "plate", .36, .3), (106, "pipe_d", .4, -.4), (118, "pipe_a", .36, .6), (126, "pipe_eb", .4, -.3)):
        d.put("metal", drum(kind, v), beat * BEAT + human(20), 0, p)
    for beat, n, t in ((4, "A5", 9), (30, "D5", 8), (46, "F5", 9), (62, "Eb5", 7), (78, "D5", 9), (100, "A5", 9), (119, "Eb5", 8)):
        d.put("metal", glassy(hz(n), t, 0.5), beat * BEAT, -6, uni(-0.4, 0.4))
    for k in range(6):
        d.put("air", breath(14, 260, 900, 0.6), k * 12.0)
        d.put("air", breath(11, 2600, 7000, 0.5), k * 12.0 + 5.0, -7)
    return d.mix(1.6, light=5.5, box=-2.2)


def fight_pulse():
    """1: the bass that never lets go, and a heart under it."""
    dsp.seed("music/fight1")
    band.reset()
    d = Desk(FIGHT_N)
    beats = np.zeros(FIGHT_N)

    def dip(x):
        return x * hold[:len(x), None] if len(x) == len(hold) else x * np.concatenate([hold[-(len(x) - len(hold)):], hold])[:, None]

    d.track("bass", 0, -24, None, dip)
    d.track("grit", -5, -14, None, dip)
    d.track("wire", -9, -11, -18, dip)
    d.track("heart", -4, -12, -18)
    d.track("tick", -12, -10, -14)
    d.track("pad", -14, -9, -12, pump(FIGHT_N, BAR, (0, 0.5), 3.0))
    d.track("boom", -7, -20, None)
    for b in (0, 8, 16, 24):
        d.put("boom", drum("boom", 0.9), b * BAR)
    for b in range(BARS):
        c = GRID[b]
        r = low_root(c, "Bb1") if c != "D" else hz("D2")
        up = r * 2
        side = {"D": "A2", "Bb": "F2", "Eb": "Bb2", "G": "D3", "F": "C3", "C": "G2"}[c]
        last = {"D": "Eb3"}.get(c, None) if b % 4 == 3 else None
        a = 0.5 - 0.5 * np.cos(2 * np.pi * (b % 8) / 8)
        cut = 380 + 900 * a
        #        0    1   2    3    4   5    6    7   8    9   10   11   12  13   14    15
        line = [(r, .95), None, (r, .4), (r, .85), None, (r, .4), (up, .8), (r, .32), (r, .9), None, (r, .42), (r, .85), (r, .3), (r, .42), (hz(last) if last else hz(side), .8), (r, .36)]
        for s, e in enumerate(line):
            if b == 23 and s >= 12:
                break                                # Everyone holds their breath before the last eight bars.
            if e is None:
                e = (r, 0.2)
            f, v = e
            v = v * uni(0.92, 1.05)
            d.put("bass", growler(f, STEP * (0.92 if v > 0.7 else 0.7), v, cut, 1500 + 900 * a, 1.5, 11, 0.6), b * BAR + s * STEP + human(1.5))
            if v > 0.7:
                d.put("grit", growler(f * 2, STEP * 0.8, v, cut * 2.4, 3600, 2.2, 17, 0.0), b * BAR + s * STEP + human(1.5), 0, 0.5 if s % 2 else -0.5)
            # A muted string four octaves up, never still: what a laptop hears of the bass.
            h = {0: 4, 3: 6, 6: 8, 8: 4, 11: 6, 14: 8}.get(s, 4)
            if c == "F":
                h = {6: 4.757, 8: 6.35}.get(h, h)
            w = 0.34 + 0.5 * (s in (0, 3, 6, 8, 11, 14)) + 0.12 * a
            d.put("wire", growler(r * h, STEP * 0.55, min(1.0, w * uni(0.9, 1.08)), 500 + 900 * a, 1500, 3.0, 8, 0.0), b * BAR + s * STEP + human(2.5), 0, -0.62 if s % 2 else 0.62)
        for s, v in steps("X.......x......." if b % 2 == 0 else "X.......x..o...."):
            at = b * BAR + s * STEP
            d.put("heart", drum("low", 0.55 + 0.35 * v), at + human(1.5))
            i = int(at * SR)
            k = secs(0.24)
            x = np.arange(k) / SR
            beats[i:i + k] = np.maximum(beats[i:i + k], (np.exp(-x / 0.085) * v)[: len(beats[i:i + k])])
        for s, v in steps("..o...x...o...x." if b % 4 < 2 else "..o.-.x...o.--x."):
            d.put("tick", drum("tick", v), b * BAR + s * STEP + human(3), 0, 0.45 if s % 8 < 4 else -0.45)
        if b % 8 == 0:
            d.put("tick", drum("pipe_d", 0.8), b * BAR, 2, -0.5)
        if b in (7, 15, 21):
            d.put("tick", drum("pipe_eb", 0.8), b * BAR, 1, 0.5)
    w = np.hanning(secs(0.008))
    soft = np.convolve(np.concatenate([beats[-4800:], beats, beats[:4800]]), w / w.sum(), "same")[4800:-4800]
    hold = 1 - 0.55 * np.roll(soft, -secs(0.002))
    b = 0
    while b < BARS:
        m = 1
        while b + m < BARS and GRID[b + m] == GRID[b] and m < 4:
            m += 1
        c = GRID[b]
        for f, g in zip([low_root(c, "D2")] + voicing(c, "D3", "F3", "A3"), (0, -4, -5, -6)):
            d.put("pad", strings(f, m * BAR + 0.2, 0.55, 0.7, 1.4, 9, 0, 0.95, 0.7, 0.8, 0.7, 0.5), b * BAR - 0.15, g)
        b += m
    return d.mix(2.0)


KIT = ("giant", "low", "tom1", "tom2", "brake", "shake", "plate")
DRUMS = {
    #      giant               low                 tom1                tom2                brake               shake               plate
    "a": (("X.......o.......", "...x..x....x..o.", "-.o--.o--.o--.oo", "................", "....x.......x...", "o-x-o-x-o-x-o-x-", "................"),
          ("X.......o.....o.", "...x..x....x..x.", "-.o--.o--.o-o.oo", "..............-o", "....x..-....x...", "o-x-o-x-o-x-o-xx", "................")),
    "b": (("X.....x.X.......", "...x..x..x.x..x.", "o.--o.--o.--o.-o", "....-..o....-.oo", "....X..-....X.-.", "oxo-oxo-oxo-oxo-", "................"),
          ("X.....x.X..x....", "...x..x..x.x..xx", "o.--o.--o.-oo.oo", ".-..-..o....x.xo", "....X..-....X..-", "oxo-oxo-oxo-oxxx", "............x...")),
    "c": (("X.........x.....", "......o.......x.", "............-.oo", "................", "........X.......", "....o.......o...", "................"),
          ("X.........x...o.", "......x...o...x.", "........o.o.oooo", "............o.x.", "........X.....-.", "....o...o...o.o.", "................")),
    "d": (("X.......X.......", "...X..x...oX..x.", "x-ox-ox-x-ox-ooo", "-.o.-o..o.o.-oxx", "....X..-....X.-.", "xoxoxoxoxoxoxoxo", "X..............."),
          ("X.......X.......", "...X..x...oX..xx", "x-ox-ox-x-oxoxxo", "-.o.-o..o.oxxoxx", "....X..-..x.X..x", "xoxoxoxoxoxoxoxx", "................")),
}
SPOT = {"giant": 0.0, "low": -0.12, "tom1": 0.32, "tom2": -0.38, "tom3": 0.5, "plate": 0.45, "shake": -0.55, "brake": 0.2}


def roll(d, at, words, step, first=0.6, last=1.0):
    """Drums running down into the next bar: 'tom3 tom3 tom2 . low', getting louder."""
    words = words.split()
    for i, w in enumerate(words):
        if w == ".":
            continue
        v = first + (last - first) * i / max(1, len(words) - 1)
        d.put("tom" if w.startswith("tom") else w, drum(w, min(1.0, v * uni(0.93, 1.04))), at + i * step + human(4), 0, SPOT[w])


def fight_drums():
    """2: skins and plates."""
    dsp.seed("music/fight2")
    band.reset()
    d = Desk(FIGHT_N)
    d.track("giant", -1, -12, -13)
    d.track("low", -3, -10, -15)
    d.track("tom", -5, -9, -14)
    d.track("brake", -9, -8, -13)
    d.track("plate", -9, -9, -11)
    d.track("shake", -11, -14, None)
    for b in range(BARS):
        part = "aabbccdd"[b // 4]
        rows = DRUMS[part][b % 2]
        fill = {7: 8, 15: 8, 23: 4, 31: 8}.get(b, 16)
        for kind, row in zip(KIT, rows):
            for s, v in steps(row):
                if s >= fill and kind != "shake" or b == 23 and s >= 12:
                    continue
                v = min(1.0, v * uni(0.86, 1.06))
                d.put("tom" if kind.startswith("tom") else kind, drum(kind, v), b * BAR + s * STEP + human(4 if kind != "giant" else 2), 0, SPOT[kind])
    t = STEP
    roll(d, 7 * BAR + 8 * t, "tom3 . tom3 tom2 tom2 . tom1 low", t)
    roll(d, 15 * BAR + 8 * t, "tom3 tom3 tom2 tom3 tom2 tom1 low low", t)
    for i in range(16):                                      # From nowhere to a wall, then silence for one beat.
        d.put("low" if i % 4 == 0 else "tom", drum("low" if i % 4 == 0 else "tom1", 0.35 + 0.6 * i / 15), 22 * BAR + (8 + i * 0.5) * t + human(4), -1, uni(-0.4, 0.4))
    roll(d, 23 * BAR + 4 * t, "tom3 tom2 tom3 tom2 tom1 tom2 tom1 low", t, 0.75)
    roll(d, 31 * BAR + 8 * t, "tom3 tom3 tom3 tom2 tom2 tom2 tom1 tom1 tom2 tom1 low tom1 low low low low", t * 0.5, 0.6)
    return d.mix(2.2, light=1.0)


def fight_strings():
    """3: the strings: a saw under the feet, and long bows over it."""
    dsp.seed("music/fight3")
    band.reset()
    d = Desk(FIGHT_N)
    d.track("celli", 0, -12, -20)
    d.track("violas", -4, -11, -18)
    aside = pump(FIGHT_N, BAR, (0, 0.5), 3.0)
    d.track("long", -7, -9, -13, aside)
    d.track("tune", -5, -8, -12, aside)
    accent = {0, 3, 6, 8, 11, 14}
    figure = {"D": ("D3", "D3", "F3", "D3", "D3", "A3", "D3", "D3", "D3", "D3", "F3", "D3", "D3", "Bb3", "A3", "F3"),
              "Bb": ("Bb2", "Bb2", "D3", "Bb2", "Bb2", "F3", "Bb2", "Bb2", "Bb2", "Bb2", "D3", "Bb2", "Bb2", "F3", "D3", "Bb2"),
              "Eb": ("Eb3", "Eb3", "G3", "Eb3", "Eb3", "Bb3", "Eb3", "Eb3", "Eb3", "Eb3", "G3", "Eb3", "Eb3", "Bb3", "G3", "Eb3"),
              "G": ("G2", "G2", "D3", "G2", "G2", "Bb2", "G2", "G2", "G2", "G2", "D3", "G2", "G2", "Bb2", "A2", "G2"),
              "F": ("A2", "A2", "C3", "A2", "A2", "F3", "A2", "A2", "A2", "A2", "C3", "A2", "A2", "F3", "C3", "A2"),
              "C": ("C3", "C3", "E3", "C3", "C3", "G3", "C3", "C3", "C3", "C3", "E3", "C3", "C3", "G3", "E3", "C3")}
    for b in range(BARS):
        c = GRID[b]
        rise = 0.86 + 0.14 * (b % 8) / 7
        for s in range(16):
            if b == 23 and s >= 12:
                break
            v = min(1.0, (0.95 if s in accent else 0.46) * rise * uni(0.9, 1.06))
            d.put("celli", spicc(hz(figure[c][s]), v, 0.12 if s in accent else 0.085, 8, -0.25, 0.5, 0.95), b * BAR + s * STEP + human(3))
            if s in (0, 6, 8, 14) and b >= 8:                # Basses under the accents.
                d.put("celli", spicc(hz(figure[c][0]) / 2, v * 0.9, 0.16, 5, 0.0, 0.3, 0.8), b * BAR + s * STEP + human(3), -2)
            if b % 16 >= 8 and (s in accent or b % 4 == 3):
                d.put("violas", spicc(hz(figure[c][(s + 5) % 16]) * 2, v * 0.85, 0.10, 8, 0.35, 0.55, 0.95), b * BAR + s * STEP + human(4))
    b = 0
    while b < BARS:
        m = 1
        while b + m < BARS and GRID[b + m] == GRID[b] and m < 4:
            m += 1
        c = GRID[b]
        if not 16 <= b < 24:
            for f, g in zip(voicing(c, "A3", "D4", "F4"), (-2, 0, -2)):
                d.put("long", strings(f, m * BAR + 0.1, 0.7, 0.35, 0.9, 10, 0.15, 0.95, 0.95, 1.0, 0.8, 0.3, 0.55), b * BAR - 0.08, g)
        else:
            for f, g in zip(voicing(c, "D3", "F3", "A3"), (-1, -2, -2)):
                d.put("long", strings(f, m * BAR + 0.1, 0.72, 0.25, 0.8, 10, -0.1, 0.95, 0.9, 1.0, None), b * BAR - 0.06, g)
        b += m
    # The tune, high, over the second half; pieces of it before.
    tune = ((3, 2, 2, "D5", .5), (4, 0, 6, "A5", .52), (5, 2, 2, "G5", .5), (6, 0, 4, "F5", .56), (7, 0, 4, "Eb5", .62),
            (11, 2, 2, "D5", .56), (12, 0, 4, "D5", .6), (13, 0, 4, "Bb5", .64), (14, 0, 7, "G5", .68),
            (16, 0, 4, "D5", .82), (17, 0, 8, "A5", .88), (19, 0, 4, "G5", .86), (20, 0, 8, "Eb5", .92), (22, 0, 4, "D5", .86), (23, 0, 2.7, "E5", .94),
            (24, 0, 2, "D5", .84), (24, 2, 6, "A5", .9), (26, 0, 4, "F5", .87), (27, 0, 4, "G5", .92), (28, 0, 4, "A5", .94), (29, 0, 4, "G5", .92), (30, 0, 7.6, "Eb5", .98))
    notes = [(bar * BAR + beat * BEAT + human(8), long * BEAT, hz(n), v) for bar, beat, long, n, v in tune]
    d.put("tune", bowed(notes, 12, 0.3, 0.8), -0.02)
    d.put("tune", bowed([(a, l, f / 2, v * 0.95) for a, l, f, v in notes], 9, -0.25, 0.75, 1.0, 1.1), -0.02 + human(6), -2)
    return d.mix(1.9, light=2.5)


def fight_full():
    """4: brass, iron, voices and the field drums: only when it is all or nothing."""
    dsp.seed("music/fight4")
    band.reset()
    d = Desk(FIGHT_N)
    aside = pump(FIGHT_N, BAR, (0, 0.5), 3.5)
    d.track("low", -3, -10, -13, lambda x: hp(x, 88, 2))
    d.track("horns", -2.5, -7, -10, aside)
    d.track("snare", -7.5, -9, -17)
    d.track("iron", -8, -8, -10)
    d.track("rise", -9, -9, -11)
    d.track("choir", -10, -6, -8, aside)
    hit = {"D": ("D2", "A2", "D3"), "Bb": ("Bb1", "F2", "Bb2"), "Eb": ("Eb2", "Bb2", "Eb3"), "G": ("G1", "D2", "G2"), "F": ("A1", "F2", "A2"), "C": ("C2", "G2", "C3")}
    for b in range(BARS):
        c = GRID[b]
        half = 16 <= b < 24
        row = {0: "X..x..X.........", 1: "........X..x..X.", 2: "X..x..X...x.....", 3: "X..x..X.X..x..X."}[b % 4] if not half else ("X..............." if b % 2 == 0 else "X.......x..x..x.")
        if b == 23:
            row = "X..x..X.X..x...."
        for s, v in steps(row):
            held = half and s == 0 and b != 23
            for n, g in zip(hit[c], (0, -3, -4)):
                d.put("low", brass(hz(n), 1.7 if held else 0.17, 0.62 + 0.36 * v, 0.022, 0.5 if held else 0.12, 4, -0.2, 0.6, 0.15), b * BAR + s * STEP + human(5), g)
        if half:
            row = "o...X..-..o.X.--" if b % 2 == 0 else "o...X..-o.o.XoXx"
        else:
            row = "x-x-X--xx-x-X-xx" if b % 2 else "x-x-X--xx-x-X--x"
        if b == 23:
            row = "ooxxoxxxxxxX...."
        for s, v in steps(row):
            d.put("snare", drum("snare", v * uni(0.85, 1.0)), b * BAR + s * STEP + human(4), 0, 0.12)
        for s, v in steps("....X.......X..." if b % 4 != 3 else "....X.....x.X.x."):
            if b == 23 and s >= 12:
                break
            d.put("iron", drum("anvil", v), b * BAR + s * STEP + human(3), 0, -0.4)
        if b % 4 == 0:
            d.put("iron", drum("plate", 1.0), b * BAR + human(3), 2, 0.5)
            d.put("iron", drum("chain", 0.8), b * BAR + human(6), -5, -0.6)
    for b, long, g in ((8, 1, -4), (16, 2, 0), (24, 2, 1), (32, 2, 0)):
        x = drum("sweep", 0.9)
        d.put("rise", x, b * BAR - len(x) / SR, g - 5)
        d.put("rise", riser(long * BAR, 73.4, 293.7 if b != 24 else 587.3, 0.9), (b - long) * BAR, g)
    tune = ((4, 0, 6, "D3", .74), (5, 2, 2, "F3", .74), (6, 0, 4, "D3", .76), (7, 0, 3.8, "Eb3", .86),
            (12, 0, 4, "G3", .8), (13, 0, 4, "Bb3", .82), (14, 0, 7, "G3", .9),
            (16, 0, 4, "D3", .92), (17, 0, 8, "A3", .97), (19, 0, 4, "G3", .94), (20, 0, 8, "Eb3", 1.0), (22, 0, 4, "D3", .92), (23, 0, 2.7, "E3", .97),
            (24, 0, 2, "D3", .92), (24, 2, 6, "A3", .97), (26, 0, 4, "F3", .94), (27, 0, 4, "G3", .97), (28, 0, 4, "A3", 1.0), (29, 0, 4, "G3", .97), (30, 0, 7.6, "Eb3", 1.0))
    notes = [(bar * BAR + beat * BEAT + human(8), long * BEAT - 0.04, hz(n), v) for bar, beat, long, n, v in tune]
    d.put("horns", blown(notes, 7, 0.22, 0.7), 0.0)
    d.put("horns", blown([(a, l, f * 2, v * 0.93) for a, l, f, v in notes], 5, -0.3, 0.7), human(6), -3)
    b = 16
    while b < BARS:
        m = 2 if b + 1 < BARS and GRID[b + 1] == GRID[b] else 1
        long = m * BAR - (0.55 if b + m == 24 else 0.0)
        for f, g in zip(voicing(GRID[b], "D3", "F3", "A3", "D4"), (0, -2, -1, -3)):
            d.put("choir", voices(f, long, 0.8, "ah", 0.18, 0.5, 12), b * BAR - 0.05 + human(10), g)
        b += m
    return d.mix(2.0, light=2.5)


# ---------------------------------------------------------------- the title: 16 slow bars

def title():
    """Alone at the piano; then the evening light; then it goes down again, and the last Eb waits for the first D."""
    dsp.seed("music/title")
    band.reset()
    bar = 4.0
    d = Desk(secs(64.0))
    d.track("piano", 1, -6, -7)
    d.track("pad", -5, -7, -10)
    d.track("solo", -5, -5, -8)
    d.track("choir", -11, -5, -6)
    d.track("metal", -12, -6, -5)
    d.track("drum", -6, -8, -7)
    d.track("air", -20, -10, -8)
    d.track("bass", -10, -14, None)
    chords = [("D2", "A2", "D3"), ("D2", "A2", "D3"), ("D2", "Bb2", "Eb3", "G3"), ("D2", "A2", "D3", "F3"),
              ("Bb1", "F2", "D3", "F3"), ("A1", "F2", "C3", "F3"), ("G1", "D2", "Bb2", "G3"), ("A1", "E2", "A2", "D3", "E3"),
              ("F2", "D3", "A3", "D4"), ("Bb1", "F2", "D3", "F3", "Bb3"), ("G1", "D2", "Bb2", "D3", "G3", "Bb3"), ("Eb2", "Bb2", "G3", "Bb3", "Eb4"),
              ("D2", "A2", "D3", "F3", "A3"), ("Bb1", "F2", "D3", "A3"), ("G1", "D2", "G3", "Bb3"), ("D2", "Eb3", "G3", "Bb3")]
    force = [.24, .26, .32, .32, .40, .46, .52, .48, .66, .74, .80, .86, .62, .46, .38, .40]
    for b, (c, v) in enumerate(zip(chords, force)):
        g = 8 * np.log10(v / 0.75)
        for k, n in enumerate(c):
            d.put("pad", strings(hz(n), bar + 0.7, v, 1.1, 2.4, 11, 0, 0.95, 0.85, 1.0, 0.55, 0.55), b * bar - 0.55 + human(30), g + (-1.4 * k if k < 3 else -4.2))
        f = hz(c[0]) if hz(c[0]) > 50 else hz(c[0]) * 2
        d.put("bass", growler(f, 3.6, 0.35 + v * 0.35, 150, 160, 0.8, 9, 0.8), b * bar, g * 0.6)
    tune = [(0, "D4", .56), (2, "A4", .52), (8, "G4", .46), (10, "Eb4", .48), (12, "D4", .42),
            (16, "D4", .52), (18, "A4", .52), (20, "C5", .50), (24, "Bb4", .50), (28, "A4", .46),
            (32, "D5", .62), (34, "A5", .58), (40, "G5", .56), (44, "Eb5", .60), (48, "D5", .52),
            (50, "A4", .36), (54, "F4", .36), (56, "G4", .38), (60, "Eb4", .44)]
    for at, n, v in tune:
        d.put("piano", felt(hz(n), 8.5, v), at + human(22))
        if at in (0, 16, 32, 48):
            d.put("piano", felt(hz("D3"), 8.0, v * 0.7), at + human(22) + 0.012, -3)
            d.put("piano", felt(hz("A2"), 8.0, v * 0.6), at + human(22) + 0.02, -5)
        if at in (24, 40, 56):
            d.put("piano", felt(hz("G2"), 8.0, v * 0.7), at + human(22) + 0.012, -3)
        if at in (10, 44, 60):
            d.put("piano", felt(hz("Bb2"), 8.0, v * 0.6), at + human(22) + 0.012, -3)
    for at, n in ((5.0, "D5"), (5.5, "A4"), (6.0, "D5"), (13.5, "F4"), (14.0, "A4"), (14.5, "D5"), (21.5, "F4"), (22.0, "A4"), (22.5, "C5"), (29.5, "E4"), (30.0, "A4"), (30.5, "D5"), (31.0, "E5"),
                  (36, "D5"), (36.5, "F5"), (37, "Bb5"), (37.5, "F5"), (38, "D5"), (38.5, "F5"), (39, "Bb5"), (41, "D5"), (41.5, "Bb4"), (42, "D5"), (42.5, "G5"), (45, "Bb4"), (45.5, "Eb5"), (46, "G5"), (46.5, "Bb5")):
        d.put("piano", felt(hz(n), 5.0, 0.24 if at < 32 else 0.32), at + human(22), -3)
    low = ((16, 2, "D3", .5), (18, 2, "A3", .58), (20, 4, "C4", .6), (24, 4, "Bb3", .6), (28, 3.4, "A3", .5))
    high = ((32, 2, "D4", .74), (34, 6, "A4", .86), (40, 4, "G4", .84), (44, 4, "Eb4", .9), (48, 4.6, "D4", .6))
    d.put("solo", bowed([(a + human(20), l, hz(n), v) for a, l, n, v in low], 3, -0.22, 0.25, 0.95, 1.6, 0.13, 1.6, 0.12, 0.16), -0.04)
    d.put("solo", bowed([(a + human(20), l, hz(n), v) for a, l, n, v in high], 8, -0.25, 0.5, 1.0, 1.5, 0.12, 1.8, 0.12, 0.13), -0.04)
    d.put("solo", bowed([(a + human(20), l, hz(n) * 2, v * 0.9) for a, l, n, v in high], 12, 0.35, 0.7, 1.0, 1.4, 0.16, 2.2, 0.12, 0.13), -0.04, -2)
    for at, long, notes, vowel, v in ((24, 7, ("G3", "Bb3", "D4"), "oo", .4), (32, 4, ("A3", "D4", "F4"), "oo", .55), (36, 4, ("Bb3", "D4", "F4"), "oo", .6), (40, 4, ("Bb3", "D4", "G4"), "oh", .7), (44, 4, ("Bb3", "Eb4", "G4"), "ah", .8), (48, 6, ("A3", "D4", "F4"), "oo", .5)):
        for n in notes:
            d.put("choir", voices(hz(n), long, v, vowel, 1.2, 2.2, 12), at - 0.4 + human(30))
    for at, n, t, v in ((5, "A5", 10, .5), (13, "D5", 9, .5), (26, "Bb5", 9, .45), (39, "D5", 9, .5), (51, "F5", 9, .5), (57, "Eb5", 9, .6), (28, "G#4", 8, .3), (60, "A4", 7, .3)):
        d.put("metal", glassy(hz(n), t, v), at, 0, uni(-0.5, 0.5))
    for at, kind, v, p in ((6.5, "pipe_a", .35, .6), (15, "plate", .3, -.6), (22.5, "pipe_d", .35, .5), (30.5, "plate", .34, .6), (47, "plate", .4, -.4), (55, "pipe_a", .34, -.6), (62, "pipe_eb", .4, .5)):
        d.put("metal", drum(kind, v), at + human(30), 0, p)
    for at, kind, v in ((0, "giant", .7), (16, "giant", .6), (31, "low", .4), (31.5, "low", .5), (32, "giant", .95), (35, "low", .45), (36, "giant", .75), (39, "low", .5), (39.5, "low", .55), (40, "giant", .95),
                        (43, "low", .5), (43.5, "tom1", .5), (44, "giant", 1.0), (47, "low", .45), (48, "giant", .8), (56, "low", .35)):
        d.put("drum", drum(kind, v), at + human(8))
    for at, n, v in ((32, "D2", .55), (36, "Bb1", .5), (40, "G2", .6), (44, "Eb2", .7), (48, "D2", .5)):
        d.put("drum", timp(hz(n), v), at + human(8), -2)
    for i in range(14):
        d.put("drum", timp(hz("Eb2") if i > 5 else hz("G2"), 0.14 + 0.022 * i), 42.25 + i * 0.125 + human(6), -5)
    for k in range(8):
        d.put("air", breath(12, 240, uni(600, 1100), 0.7), k * 8.0)
        d.put("air", breath(9, 2600, 7000, 0.5), k * 8.0 + 3.0, -8)
    return d.mix(1.7, light=4.5, box=-2.2)


# ---------------------------------------------------------------- the Landlord: 24 bars of twelve, 80 beats a minute

TRI = 12000 / SR
BIG = TRI * 12
BOSS_BARS = 24
BOSS_N = 12000 * 12 * BOSS_BARS
WALK = ["D", "D", "D", "D", "Eb", "Eb", "D", "D", "G", "G", "Bb", "Bb", "D", "D", "D", "Eb", "Bb", "Bb", "F", "G", "Eb", "Eb", "D", "D"]


def boss_step():
    """1: it walks."""
    dsp.seed("music/boss1")
    band.reset()
    d = Desk(BOSS_N)
    d.track("step", 0, -10, -10)
    aside = pump(BOSS_N, BIG, (0, 0.5), 5.0, 0.16)
    d.track("bass", -4, -18, None, aside)
    d.track("edge", -6, -14, None, aside)
    d.track("drone", -10, -8, -10, aside)
    d.track("boom", -6, -20, None)
    for b in (0, 4, 8, 12, 16, 20):
        d.put("boom", drum("boom", 0.95), b * BIG)
    for b in range(BOSS_BARS):
        c = WALK[b]
        r = near(ROOT[c], "Bb1") if c != "D" else hz("D2")
        for s, v, p in ((0, 1.0, -0.22), (6, 0.86, 0.22)):
            d.put("step", drum("step", v), b * BIG + s * TRI + human(4), 0, p)
        for s, v in steps("X.oo.oX.oo.x" if b % 2 == 0 else "X.oo.oX.ooxx"):
            f = r if s != 11 else r * cents(100)
            d.put("bass", growler(f, TRI * 0.86, v, 240 + 260 * (b % 4) / 3, 1300, 1.4, 12, 0.7), b * BIG + s * TRI + human(2))
            if v > 0.4:
                d.put("edge", growler(f * 2, TRI * 0.8, v, 700 + 500 * (b % 4) / 3, 3200, 2.0, 18, 0.0), b * BIG + s * TRI + human(2), 0, 0.45 if s % 2 else -0.45)
        if b % 2 == 0:
            for n, g in ((r, 0), (r * 1.5 if c != "F" else r * 1.189, -5), (r * 2, -5)):
                d.put("drone", strings(n, 2 * BIG + 0.3, 0.6, 0.5, 1.4, 10, 0, 0.9, 0.75, 0.6, 0.5, 0.5), b * BIG - 0.1, g)
    return d.mix(2.0)


def boss_drums():
    """2: what it does to the street."""
    dsp.seed("music/boss2")
    band.reset()
    d = Desk(BOSS_N)
    d.track("low", -2, -10, -14)
    d.track("tom", -4, -9, -14)
    d.track("iron", -8, -8, -9)
    d.track("brake", -8, -8, -12)
    d.track("snare", -9, -9, -16)
    d.track("shake", -13, -14, None)
    #        low             toms            iron            brake           snare           shake
    rows = [("X..o.xx..o..", "o..o..-..o.oo"[:12], "...X.....X..", "...x.....x..", "o..x..o..x.o", "x-ox-ox-ox-o"),
            ("X..o.xx..o.x", "o..o..-..oooo"[:12], "...X.....X..", "...x.....x.-", "o..x..o..xoo", "x-ox-ox-ox-o"),
            ("X..o.xx..x..", "o.oo.-..o.xoo"[:12], "...X.....X..", "...x.....x..", "o..x..o..x.o", "x-ox-ox-ox-o"),
            ("X..x.xX.xxXx", "o.oo.oxoxxxxx"[:12], "...X..x..X..", "...X..x..X.x", "o..x..x.xxxx", "xoxxoxxoxxox")]
    for b in range(BOSS_BARS):
        low, tom, iron, brake, sn, shake = rows[b % 4]
        for s, v in steps(low):
            d.put("low", drum("low", v * uni(0.88, 1.03)), b * BIG + s * TRI + human(4), 0, -0.1)
        for s, v in steps(tom):
            k = "tom1" if s < 6 else ("tom2" if b % 4 != 3 else "tom3")
            d.put("tom", drum(k, v * uni(0.85, 1.05)), b * BIG + s * TRI + human(5), 0, 0.35 if k == "tom1" else -0.35)
        for s, v in steps(iron):
            d.put("iron", drum("anvil" if s < 6 else "plate", v * 0.95), b * BIG + s * TRI + human(4), 0, 0.45 if s < 6 else -0.45)
        for s, v in steps(brake):
            d.put("brake", drum("brake", v), b * BIG + s * TRI + human(4), 0, -0.2)
        for s, v in steps(sn):
            d.put("snare", drum("snare", v * uni(0.8, 1.0)), b * BIG + s * TRI + human(5), 0, 0.1)
        for s, v in steps(shake):
            d.put("shake", drum("shake", v * uni(0.8, 1.0)), b * BIG + s * TRI + human(4), 0, -0.5)
        if b % 2 == 1:
            d.put("iron", drum("chain", 0.8), b * BIG + 9 * TRI + human(8), -3, 0.6)
        if b % 8 == 7:                                   # Four against three: it stumbles into the next eight.
            for i in range(8):
                d.put("low" if i % 2 else "tom", drum("low" if i % 2 else "tom1", 0.55 + 0.055 * i), b * BIG + 6 * TRI + i * 0.75 * TRI + human(4), 0, uni(-0.3, 0.3))
    return d.mix(2.2, light=1.0)


def boss_strings():
    """3: the ones who have to stand in front of it."""
    dsp.seed("music/boss3")
    band.reset()
    d = Desk(BOSS_N)
    aside = pump(BOSS_N, BIG, (0, 0.5), 3.0, 0.16)
    d.track("celli", 0, -12, -20)
    d.track("high", -6, -8, -12, aside)
    d.track("tune", -4, -8, -12, aside)
    fig = {"D": ("D3", "D3", "Eb3", "D3", "D3", "F3", "D3", "D3", "Eb3", "D3", "A2", "C3"), "Eb": ("Eb3", "Eb3", "F3", "Eb3", "Eb3", "G3", "Eb3", "Eb3", "F3", "Eb3", "Bb2", "D3"),
           "G": ("G2", "G2", "A2", "G2", "G2", "Bb2", "G2", "G2", "D3", "G2", "Bb2", "A2"), "Bb": ("Bb2", "Bb2", "C3", "Bb2", "Bb2", "D3", "Bb2", "Bb2", "F3", "D3", "C3", "Bb2"),
           "F": ("A2", "A2", "Bb2", "A2", "A2", "C3", "A2", "A2", "F3", "C3", "Bb2", "A2")}
    for b in range(BOSS_BARS):
        c = WALK[b]
        for s in range(12):
            v = (1.0 if s % 3 == 0 else 0.55) * uni(0.88, 1.04)
            d.put("celli", spicc(hz(fig[c][s]), v, 0.16 if s % 3 == 0 else 0.11, 9, -0.2, 0.6), b * BIG + s * TRI + human(5))
            d.put("celli", spicc(hz(fig[c][s]) * 2, v * 0.8, 0.12, 8, 0.35, 0.5), b * BIG + s * TRI + human(6), -6)
    b = 0
    while b < BOSS_BARS:
        c = WALK[b]
        m = 2 if b % 2 == 0 and WALK[b + 1] == c else 1
        for n in {"D": ("D5", "Eb5", "A5"), "Eb": ("Eb5", "Bb5", "D5"), "G": ("D5", "G5", "Bb5"), "Bb": ("D5", "F5", "A5"), "F": ("C5", "F5", "A5")}[c]:
            d.put("high", strings(hz(n), m * BIG, 0.62, 0.6 * m, 0.8, 9, uni(-0.4, 0.4), 0.8, 1.1, 0.8, 0.85, 0.15, 0.9, 0.3), b * BIG, -2)
        b += m
    tune = ((3, 6, 6, "A4", .7), (4, 0, 24, "Bb4", .75), (6, 0, 24, "A4", .7), (8, 0, 12, "Bb4", .75), (9, 0, 12, "D5", .8), (10, 0, 24, "F5", .87), (12, 0, 24, "D5", .8), (14, 0, 12, "C#5", .82), (15, 0, 11.5, "Eb5", .9),
            (16, 0, 12, "D5", .9), (17, 0, 24, "A5", .96), (19, 0, 12, "G5", .95), (20, 0, 24, "Eb5", 1.0), (22, 0, 22, "D5", .95))
    notes = [(bar * BIG + tri * TRI + human(10), long * TRI, hz(n), v) for bar, tri, long, n, v in tune]
    d.put("tune", bowed(notes, 12, 0.3, 0.8), -0.02)
    d.put("tune", bowed([(a, l, f / 2, v * 0.95) for a, l, f, v in notes], 10, -0.22, 0.75, 1.0, 1.1), -0.02 + human(6), -2)
    for b in range(BOSS_BARS):
        for s in (0, 6):
            d.put("celli", spicc(hz(fig[WALK[b]][0]) / 2, 0.95, 0.24, 6, 0.0, 0.3, 0.8), b * BIG + s * TRI + human(4), -1)
    return d.mix(1.9, light=2.5)


def boss_brass():
    """4: its own voice."""
    dsp.seed("music/boss4")
    band.reset()
    d = Desk(BOSS_N)
    aside = pump(BOSS_N, BIG, (0, 0.5), 2.5, 0.16)
    d.track("braam", 0, -8, -7)
    d.track("tune", -1, -7, -9, aside)
    d.track("under", -4, -9, -12, lambda x: hp(x, 80, 2))
    d.track("choir", -8, -6, -7, aside)
    d.track("iron", -7, -7, -8)
    d.track("rise", -9, -9, -9)
    for b, n, t, v, clash in ((0, "D1", 2.6, 1.0, 1), (2, "D1", 2.2, .9, 0), (4, "Eb1", 2.6, 1.0, 0), (6, "D1", 2.4, .9, 1), (8, "G1", 2.4, .9, 0), (10, "Bb1", 2.4, .9, 0), (12, "D1", 2.6, 1.0, 1), (14, "D1", 2.2, .9, 0), (15, "Eb1", 2.2, 1.0, 0)):
        d.put("braam", braam(hz(n), t, v, clash), b * BIG + human(5))
    tune = ((1, 6, 3, "A2", .74), (1, 9, 2.8, "Bb2", .78), (3, 6, 3, "D3", .84), (3, 9, 2.8, "F3", .86), (5, 6, 5.7, "G3", .82), (7, 6, 5.7, "Eb3", .9), (9, 6, 5.7, "Bb3", .86), (11, 6, 5.7, "D3", .9), (13, 6, 5.7, "A3", .9),
            (16, 0, 12, "D3", .95), (17, 0, 24, "A3", 1.0), (19, 0, 12, "G3", 1.0), (20, 0, 24, "Eb3", 1.0), (22, 0, 22, "D3", 1.0))
    notes = [(bar * BIG + tri * TRI + human(8), long * TRI - 0.03, hz(n), v) for bar, tri, long, n, v in tune]
    for o, g, c, p in ((1.0, 0, 0.2, 7), (0.5, -1, -0.1, 6), (2.0, -5, -0.3, 5)):
        d.put("tune", blown([(a, l, f * o, v) for a, l, f, v in notes], p, c, 0.7, 0.04, 0.6, 0.2), human(5), g)
    chord = {"D": ("D2", "A2"), "Bb": ("Bb1", "F2"), "F": ("A1", "F2"), "G": ("G1", "D2"), "Eb": ("Eb2", "Bb2")}
    for b in range(16, BOSS_BARS):                      # Under the tune the brass walks with it.
        for s, v in steps("X.....X..x.x" if b % 2 else "X.....X....."):
            for n in chord[WALK[b]]:
                d.put("under", brass(hz(n), 0.42 if s % 6 == 0 else 0.18, v * 0.95, 0.025, 0.2, 5, -0.1, 0.7, 0.25), b * BIG + s * TRI + human(5))
    tones = {"D": ("D3", "A3", "D4"), "Bb": ("D3", "Bb3", "D4"), "F": ("C3", "A3", "C4"), "G": ("D3", "Bb3", "D4"), "Eb": ("Eb3", "Bb3", "Eb4")}
    for b in range(0, BOSS_BARS, 2):
        soft = b < 16
        if soft and b % 4 == 0:
            continue
        for half in ((b, 2),) if WALK[b] == WALK[b + 1] else ((b, 1), (b + 1, 1)):
            for n in tones[WALK[half[0]]][: 2 if soft else 3]:
                d.put("choir", voices(hz(n) * (0.5 if soft else 1), half[1] * BIG - 0.1, 0.55 if soft else 0.9, "oh" if soft else "ah", 0.5 if soft else 0.15, 0.7, 14), half[0] * BIG - 0.05 + human(12), -2 if soft else 0)
    for b in range(0, BOSS_BARS, 4):
        d.put("iron", drum("plate", 1.0), b * BIG, 0, -0.4)
        d.put("iron", drum("chain", 1.0), b * BIG + 0.03, -4, 0.5)
    for b, long in ((8, 1), (16, 2), (24, 1)):
        x = drum("sweep", 0.9)
        d.put("rise", x, b * BIG - len(x) / SR, -4)
        d.put("rise", riser(long * BIG, 73.4, 293.7, 0.9), (b - long) * BIG, 0)
    return d.mix(2.0, light=2.5)


# ---------------------------------------------------------------- endings and short figures

def win():
    """The Eb is an E at last, and the last chord is D major."""
    dsp.seed("music/win")
    band.reset()
    b = 0.75
    t = 28.0
    d = Desk(secs(t), False)
    d.track("pad", -5, -7, -10)
    d.track("tune", -3, -7, -9)
    d.track("horns", -5, -7, -9)
    d.track("choir", -8, -5, -6)
    d.track("piano", -1, -6, -7)
    d.track("drum", -4, -9, -10)
    d.track("metal", -9, -7, -7)
    for at, long, notes, v in ((0, 4, ("D2", "A2", "D3", "F#3", "A3", "D4"), .62), (4, 4, ("F#2", "D3", "A3", "D4"), .72), (8, 4, ("G1", "D2", "B2", "D3", "G3", "B3"), .84), (12, 4, ("A1", "E2", "A2", "C#3", "E3", "A3"), .88),
                               (16, 10, ("D2", "A2", "D3", "F#3", "A3", "D4"), .85)):
        for k, n in enumerate(notes):
            d.put("pad", strings(hz(n), long * b + 0.2, v, 0.30, 7.0 if at == 16 else 0.9, 11, 0, 0.95, 1.0, 1.1, 0.12 if at == 16 else None, 0.75), at * b - 0.05 + human(12), -1.2 * k)
    tune = ((0, 2, "D4", .74), (2, 6, "A4", .84), (8, 4, "G4", .9), (12, 4, "E4", .97), (16, 7, "D4", .92))
    notes = [(a * b + human(8), l * b, hz(n), v) for a, l, n, v in tune]
    d.put("tune", bowed(notes, 10, -0.2, 0.8, 1.05, 1.35, 0.06, 4.0), 0.0)
    d.put("tune", bowed([(a, l, f * 2, v) for a, l, f, v in notes], 13, 0.3, 0.85, 1.05, 1.35, 0.06, 4.0), human(6), -1)
    notes = [(a * b + human(8), l * b - 0.04, hz(n), v) for a, l, n, v in ((2, 6, "A3", .8), (8, 4, "G3", .9), (12, 4, "E3", 1.0), (16, 6, "D3", .95))]
    d.put("horns", blown([(a, l, f, v) for a, l, f, v in notes], 7, 0.2, 0.7, 0.05, 2.4, 0.0), 0.0)
    d.put("horns", blown([(a, l, f / 2, v) for a, l, f, v in notes], 5, -0.15, 0.6, 0.05, 2.4, 0.0), 0.0, -2)
    for at, long, notes, v in ((4, 4, ("D3", "A3", "F#4"), .6), (8, 4, ("D3", "B3", "G4"), .8), (12, 4, ("E3", "A3", "C#4", "E4"), .95), (16, 6, ("D3", "A3", "D4", "F#4"), 1.0)):
        for n in notes:
            d.put("choir", voices(hz(n), long * b, v, "ah", 0.25, 4.5 if at == 16 else 0.8, 14), at * b - 0.05 + human(20))
    # Something runs up under it: the first time in the whole game that the music climbs and stays there.
    run_ = {0: ("D4", "F#4", "A4", "D5", "A4", "F#4", "A4", "D5"), 4: ("F#4", "A4", "D5", "F#5", "D5", "A4", "D5", "F#5"), 8: ("G4", "B4", "D5", "G5", "D5", "B4", "D5", "G5"), 12: ("A4", "C#5", "E5", "A5", "E5", "C#5", "E5", "A5")}
    for at, notes in run_.items():
        for i, n in enumerate(notes):
            d.put("piano", felt(hz(n), 4.0, 0.5 + 0.1 * (i % 4 == 0)), (at + i * 0.5) * b + human(9), -4)
    for at, kind, v in ((0, "giant", 1), (0, "low", .9), (3, "low", .6), (3.5, "low", .6), (4, "giant", .9), (6.5, "tom1", .6), (7, "tom1", .7), (7.33, "tom1", .8), (7.66, "low", .9), (8, "giant", 1), (10, "low", .7), (11, "low", .7), (11.5, "tom1", .7),
                        (12, "giant", 1), (14, "low", .8), (14.5, "tom2", .7), (15, "tom1", .85), (15.33, "tom1", .9), (15.66, "low", 1), (16, "giant", 1), (16, "low", .9), (20, "giant", .5), (24, "giant", .35)):
        d.put("drum", drum(kind, v), at * b + human(4))
    for at, n, v in ((0, "D2", .9), (4, "F#2", .7), (7.5, "D2", .6), (8, "G2", .9), (12, "A2", .95), (16, "D2", 1.0)):
        d.put("drum", timp(hz(n), v), at * b + human(4), -2)
    for i in range(16):
        d.put("drum", timp(hz("A2"), 0.25 + 0.045 * i), (14 + i * 0.125) * b + human(4), -7)
        d.put("drum", drum("snare", 0.3 + 0.04 * i), (14 + i * 0.125) * b + human(4), -8)
    x = drum("sweep", 0.9)
    d.put("metal", x, 16 * b - len(x) / SR, -5)
    for at, kind, v, p in ((0, "plate", 1, .4), (8, "plate", .8, -.4), (16, "plate", 1, .3)):
        d.put("metal", drum(kind, v), at * b + human(4), 0, p)
    for at, n, v in ((0, "D4", .8), (0, "A4", .6), (8, "D4", .6), (12, "E4", .7), (16, "D4", .9), (16, "A4", .7), (20, "D5", .4)):
        d.put("metal", bell(hz(n), 6.0, v), at * b + human(4), 1)
    for at, n, v in ((20, "D5", .42), (22, "A5", .40), (25, "G5", .34), (26, "E5", .34), (28, "D5", .32)):
        d.put("piano", felt(hz(n), 8, v), at * b + human(18))
    d.put("piano", felt(hz("D3"), 8, .35), 20 * b + human(18), -3)
    d.put("piano", felt(hz("A3"), 8, .30), 28 * b + human(18), -3)
    y = d.mix(1.8, light=2.5, box=-2.2)
    return y * np.clip((t - np.arange(len(y)) / SR) / 5.0, 0, 1)[:, None] ** 1.5


def lose():
    dsp.seed("music/lose")
    band.reset()
    t = 9.0
    d = Desk(secs(t), False)
    d.track("low", -2, -8, -8)
    d.track("piano", 3, -5, -6)
    d.track("pad", -5, -7, -8)
    d.track("metal", -8, -7, -6)
    d.put("low", drum("giant", 1.0), 0.0)
    d.put("low", timp(hz("D2"), 0.9), 0.0, -2)
    d.put("low", braam(hz("D1"), 2.0, 0.9, 1, fall=2.0), 0.0, -3)
    for n in ("D3", "F3", "A3", "D4"):
        d.put("pad", strings(hz(n), 4.6, 0.6, 0.4, 2.8, 10, 0, 0.95, 0.9, 1.0, 0.25, 0.4, 0.3, 0.0, ((0, 0), (1.4, 0), (5.0, -2.2), (9, -2.6))), 0.1 + human(20))
    for at, n, v in ((1.0, "D4", .56), (1.75, "A4", .52), (3.1, "G4", .46), (4.2, "Eb4", .48)):
        d.put("piano", felt(hz(n), 4.6, v), at + human(20))
    d.put("piano", felt(hz("D3"), 6.0, .42), 1.0, -3)
    d.put("metal", drum("plate", 0.9), 0.0, 0, 0.3)
    d.put("metal", glassy(hz("Eb5"), 5.5, 0.6), 2.6, 1)
    d.put("low", drum("giant", 0.55), 4.2, -2)
    y = d.mix(1.7, light=2.5)
    return y * np.clip((t - np.arange(len(y)) / SR) / 3.0, 0, 1)[:, None] ** 1.3


def wave():
    """They are coming. In the fight's own beat: two beats in, a blow, a second blow a beat later."""
    dsp.seed("music/wave")
    band.reset()
    t = 4.6
    d = Desk(secs(t), False)
    d.track("metal", -4, -8, -8)
    d.track("low", 0, -9, -9)
    d.track("brass", -1, -7, -9)
    at0 = 2 * BEAT
    rev = both(drum("plate", 1.0)[::-1])[-secs(at0):]
    d.put("metal", rev * np.linspace(0.1, 1, len(rev))[:, None], 0.0, 7)
    x = drum("sweep", 0.9)
    d.put("metal", x[-secs(at0):], 0.0, -2)
    d.put("metal", riser(at0, 73.4, 293.7, 0.8), 0.0, 6)
    for s, kind, v in ((4, "low", .55), (5, "low", .62), (6, "tom1", .74), (7, "tom1", .86), (8, "giant", 1.0), (8, "low", 1.0), (12, "giant", 1.0), (12, "low", .95), (13, "tom2", .5), (14, "tom1", .6), (15, "low", .7), (16, "giant", .8)):
        d.put("low", drum(kind, v), s * STEP + human(2))
    d.put("metal", drum("anvil", 1.0), at0, -1, -0.3)
    d.put("metal", drum("brake", 1.0), at0 + BEAT, 1, 0.3)
    for n, g in (("D2", 0), ("A2", -3), ("D3", -2), ("A3", -5)):
        d.put("brass", brass(hz(n), 0.40, 0.97, 0.025, 0.18, 6, 0, 0.8, 0.2), at0 + human(4), g)
    for n, g in (("Eb2", 0), ("Bb2", -3), ("Eb3", -2), ("G3", -5)):
        d.put("brass", brass(hz(n), 1.05, 0.95, 0.025, 0.7, 6, 0, 0.8, 0.25), at0 + BEAT + human(4), g)
    y = d.mix(1.8, light=2.5)
    return y * np.clip((t - np.arange(len(y)) / SR) / 1.4, 0, 1)[:, None] ** 1.3


def task():
    """One thing done: the fifth, struck on the city's own pipes."""
    dsp.seed("music/task")
    band.reset()
    t = 2.8
    d = Desk(secs(t), False)
    d.track("metal", 0, -8, -9)
    d.track("low", -5, -10, -12)
    d.track("str", -6, -8, -10)
    for at, n, v in ((0.0, "D4", .8), (STEP, "A4", .8), (STEP * 2, "D5", .95)):
        k = hz(n)
        d.put("metal", fade(even(struck(1.8, "pipe", k, "alu", 5200, 9, 0.8), 0.6), 0.0006, 0.1) * v, at + human(3), 0, uni(-0.3, 0.3))
        d.put("metal", bell(k, 2.4, 0.45 * v), at + human(3), -3)
        d.put("metal", felt(k, 2.4, 0.6), at + human(3), 0)
    d.put("low", drum("low", 0.8), STEP * 2)
    d.put("low", drum("tom1", 0.6), STEP, -4, 0.3)
    for n in ("D3", "A3", "E4", "A4"):
        d.put("str", strings(hz(n), 0.5, 0.75, 0.05, 1.0, 10, 0, 0.9, 1.0, 1.0), STEP * 2 + human(5), -3)
    y = d.mix(1.5, light=2.0)
    return y * np.clip((t - np.arange(len(y)) / SR) / 1.0, 0, 1)[:, None] ** 1.3


def bossin():
    """The building stands up. Two blows, two bars of its own piece; the piece itself is the third."""
    dsp.seed("music/bossin")
    band.reset()
    t = 7.6
    d = Desk(secs(t), False)
    d.track("braam", 0, -7, -6)
    d.track("step", -1, -9, -9)
    d.track("metal", -7, -7, -6)
    d.track("choir", -9, -5, -5)
    d.put("step", drum("step", 1.0), 0.0)
    d.put("step", drum("boom", 1.0), 0.0, -3)
    d.put("braam", braam(hz("D1"), 2.2, 1.0, 1), 0.0)
    d.put("metal", drum("plate", 1.0), 0.0, 0, 0.4)
    d.put("metal", drum("chain", 1.0), 0.05, -3, -0.5)
    x = drum("sweep", 0.8)
    d.put("metal", x[-secs(2.4):], BIG - 2.4, -5)
    d.put("metal", riser(2.2, 73.4, 155.6, 0.9), BIG - 2.2, 1)
    d.put("step", drum("step", 1.0), BIG)
    d.put("step", drum("boom", 1.0), BIG, -3)
    d.put("braam", braam(hz("Eb1"), 2.6, 1.0, 0, fall=1.0), BIG)
    d.put("metal", drum("plate", 0.9), BIG, 0, -0.4)
    for n in ("Eb3", "Bb3", "Eb4", "G4"):
        d.put("choir", voices(hz(n), 1.9, 0.95, "ah", 0.12, 1.4, 14), BIG + human(10))
    for i in range(12):
        d.put("step", drum("low", 0.35 + 0.045 * i), BIG + 1.5 + i * 0.125 + human(4), -4, uni(-0.3, 0.3))
    y = d.mix(1.8, light=2.5)
    return y * np.clip((t - np.arange(len(y)) / SR) / 1.8, 0, 1)[:, None] ** 1.3


# ---------------------------------------------------------------- what is made of what

SETS = {
    "title": dict(stems={"title": title}, lufs=-17.0, q=0.55),
    "calm": dict(stems={"calm": calm}, lufs=-20.5, q=0.5),
    "fight": dict(stems={"fight_1": fight_pulse, "fight_2": fight_drums, "fight_3": fight_strings, "fight_4": fight_full}, lufs=-15.0, q=0.5,
                  level={"fight_1": -19.0, "fight_2": -19.0, "fight_3": -21.0, "fight_4": -19.5},
                  sums=[("fight_1",), ("fight_1", "fight_2"), ("fight_1", "fight_2", "fight_3")]),
    "boss": dict(stems={"boss_1": boss_step, "boss_2": boss_drums, "boss_3": boss_strings, "boss_4": boss_brass}, lufs=-14.5, q=0.5,
                 level={"boss_1": -19.0, "boss_2": -20.0, "boss_3": -21.0, "boss_4": -19.0},
                 sums=[("boss_1",), ("boss_1", "boss_4"), ("boss_1", "boss_2"), ("boss_1", "boss_2", "boss_3"), ("boss_1", "boss_2", "boss_4")]),
    "win": dict(stems={"win": win}, lufs=-16.0, loop=False, q=0.55),
    "lose": dict(stems={"lose": lose}, lufs=-16.0, loop=False, q=0.5),
    "wave": dict(stems={"sting_wave": wave}, lufs=-14.0, loop=False, q=0.5),
    "task": dict(stems={"sting_task": task}, lufs=-18.0, loop=False, q=0.5),
    "bossin": dict(stems={"sting_boss": bossin}, lufs=-13.0, loop=False, q=0.5),
}


def _one(job):
    fn, level = job
    t = time.time()
    x = fn()
    if level is not None:
        x = x * db(level - lufs(x))
    print("   played %-14s %5.1f s" % (fn.__name__, time.time() - t), flush=True)
    return x


def main():
    words = [w for w in sys.argv[1:] if not w.startswith("--")] or list(SETS)
    todo = [s for s in SETS if s in words]
    jobs = [(s, k, fn) for s in todo for k, fn in SETS[s]["stems"].items()]
    with ProcessPoolExecutor(int(os.environ.get("JOBS", 2))) as ex:
        done = dict(zip([(s, k) for s, k, _ in jobs], ex.map(_one, [(fn, SETS[s].get("level", {}).get(k)) for s, k, fn in jobs])))
    for s in todo:
        o = SETS[s]
        stems = {k: done[(s, k)] for k in o["stems"]}
        stems = together(stems, o["lufs"], loop=o.get("loop", True), sums=o.get("sums", ()))
        for k, x in stems.items():
            if not o.get("loop", True):
                x = np.concatenate([np.zeros((secs(0.03), 2)), x])      # The engine fades every sound in: not over the first blow.
            save(k, x, o["q"])
        if len(stems) > 1:
            total = sum(stems.values())
            print("%-10s all together: %.1f LUFS, peak %.1f dB" % (s, lufs(total), 20 * np.log10(np.max(np.abs(total)))), flush=True)


if __name__ == "__main__":
    main()
