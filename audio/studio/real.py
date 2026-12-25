"""Real recordings, made as big as the game needs them.

The free packs (CC0, see ../CREDITS.md) are small things close to a microphone: a dropped plate, a stone, a
firework. Played at a third of their speed they are three times the size. One speed alone loses the top or the
weight, so `big` lays the same recording over itself at several speeds, all struck at the same instant.
"""
import glob
import os
import shutil
from functools import lru_cache
import numpy as np
import soundfile as sf
import dsp
from dsp import SR, add, bp, db, fade, hp, lp, pitched, secs, uni

HERE = os.path.dirname(os.path.abspath(__file__))
KEPT = os.path.join(HERE, "free")                       # what the recipes use lies here, in the repository
FIRST = os.path.join(HERE, "first")                     # the first set, made by ../make/render.py
PLACES = [p for p in os.environ.get("FREE_SOUNDS", "/tmp/packs:/home/user/ae/assets/library/audio").split(":") if p]


def _find(name):
    here = os.path.join(KEPT, name + ".ogg")
    if os.path.exists(here):
        return here
    for place in PLACES:
        hit = glob.glob(os.path.join(place, "**", name + ".ogg"), recursive=True)
        if hit:
            os.makedirs(KEPT, exist_ok=True)
            shutil.copy(hit[0], here + ".new%d" % os.getpid())
            os.replace(here + ".new%d" % os.getpid(), here)
            return here
    raise FileNotFoundError("the recording %s: name the folder of the free packs in FREE_SOUNDS" % name)


@lru_cache(maxsize=256)
def _raw(name):
    p = _find(name) if not name.startswith("first/") else None
    if p is None:
        base = os.path.join(FIRST, name[6:])
        p = base + ".ogg" if os.path.exists(base + ".ogg") else base + ".wav"
    x, sr = sf.read(p, always_2d=True)
    x = x.mean(1)
    if sr != SR:
        x = pitched(x, sr / SR)
    return x


def rec(name, rate=1.0, trim=True, lo=0.0, hi=0.0, stop=None):
    """One recording at `rate` times its speed, from its first instant, peak at 1."""
    x = _raw(name)
    a = np.abs(x)
    if trim:
        k = int(np.argmax(a > a.max() * 0.06))
        x = x[max(0, k - 48):]
    if stop:
        x = x[: secs(stop)]
    x = pitched(x, rate) if abs(rate - 1) > 1e-4 else x.copy()
    if lo:
        x = hp(x, lo)
    if hi:
        x = lp(x, hi)
    x = fade(x, 0.0004, min(0.05, len(x) / SR * 0.2))
    return x / (np.max(np.abs(x)) + 1e-9)


def big(name, parts=((0.33, 0), (0.6, -3), (1.0, -7)), lo=0.0, hi=0.0):
    """The same thing several sizes at once: ((speed, dB), ...)."""
    out = np.zeros(1)
    for rate, g in parts:
        x = rec(name, rate)
        out = add(out, x / (np.sqrt(np.mean(x[: secs(0.25)] ** 2)) + 1e-9) * 0.16, 0.0, db(g))
    if lo:
        out = hp(out, lo)
    if hi:
        out = lp(out, hi)
    return out / (np.max(np.abs(out)) + 1e-9)


def scatter(t, names, per_second, rates=(0.35, 1.1), stereo=False, loop=False, small=1.8, piece=0.7):
    """Many recordings thrown over t seconds: big slow ones rarely, small quick ones often.
    per_second: a number or a line over time. piece: the most seconds of one recording that are used."""
    n = secs(t)
    rate = np.broadcast_to(np.asarray(per_second, float), n)
    total = rate.sum() / SR
    k = dsp.R().poisson(total)
    pad = secs(4.0)
    out = np.zeros((n + pad, 2)) if stereo else np.zeros(n + pad)
    c = np.cumsum(rate) / max(rate.sum(), 1e-9)
    for _ in range(k):
        at = int(np.searchsorted(c, dsp.R().random()))
        u = dsp.R().random() ** (1.0 / small)              # near 1: small and quick
        r = float(np.exp(np.log(rates[0]) + u * (np.log(rates[1]) - np.log(rates[0]))))
        x = rec(names[int(dsp.R().integers(len(names)))], r, stop=piece)
        g = (rates[0] / r) ** 0.7 * uni(0.3, 1.0)
        e = min(len(out), at + len(x))
        if stereo:
            p = uni(0.08, 0.92) * np.pi / 2
            out[at:e, 0] += x[: e - at] * g * np.cos(p)
            out[at:e, 1] += x[: e - at] * g * np.sin(p)
        else:
            out[at:e] += x[: e - at] * g
    if loop:
        m = min(pad, n)
        out[:m] += out[n:n + m]
        return out[:n]
    return out


def dense(x, push=10, thr=-20.0, ratio=3.0, release=0.10):
    """Drives and squeezes a layer until it is a solid thing instead of a tick with a tail."""
    x = x / (np.max(np.abs(x)) + 1e-9)
    y = dsp.squeeze(dsp.drive(x * 0.7, push), thr, ratio, 0.002, release)
    return y / (np.max(np.abs(y)) + 1e-9)


def felt(x, sub=-6.0, more=-3.0, at=85.0):
    """Weight that a laptop can play: less below `at`, and the overtones of what was there, 120 to 700 Hz.
    The overtones follow the level of the low end, so its tail stays a tail."""
    if x.ndim == 2:
        return np.stack([felt(x[:, c], sub, more, at) for c in range(2)], 1)
    low = lp(x, 125, 4)
    level = np.maximum(lp(np.abs(low), 14, 1), 1e-6) * 1.8
    unit = np.tanh(low / level * 2.2)
    h = bp(unit + 0.35 * unit ** 2, 125, 700, 2) * level
    y = dsp.shelf(x, at, sub, high=False)
    top = np.max(np.abs(low)) + 1e-9
    return y + h / (np.max(np.abs(h)) + 1e-9) * top * db(more)


def cutout(name, start, stop, rate=1.0, soft=0.01):
    """A piece from the middle of a recording (seconds of the recording itself)."""
    x = _raw(name)[secs(start):secs(stop)]
    x = pitched(x, rate) if abs(rate - 1) > 1e-4 else x.copy()
    x = fade(x, soft, soft)
    return x / (np.max(np.abs(x)) + 1e-9)


def pick(names, i):
    return names[i % len(names)]


# What is in the packs, by what it is good for.
STONE = ["bfh1_rock_falling_0%d" % i for i in (1, 2, 3, 4, 5, 6, 7, 8, 9)] + ["bfh1_rock_breaking_0%d" % i for i in (1, 2, 3)] + ["bfh1_rock_hit_01"]
BREAKS = ["bfh1_breaking_01", "bfh1_breaking_02", "bfh1_breaking_03", "bfh1_rock_breaking_01", "bfh1_hit_01", "bfh1_misc_07", "bfh1_misc_01"]
POUR = ["bfh1_falling_04", "bfh1_falling_05", "bfh1_falling_01"]
GLASS = ["bfh1_glass_breaking_0%d" % i for i in (1, 2, 3, 4, 5, 6)]
SHARDS = ["bfh1_glass_falling_0%d" % i for i in (1, 2, 3, 4)] + ["bfh1_glass_hit_01", "bfh1_glass_hit_02"]
CLANG = ["bfh1_metal_hit_0%d" % i for i in (2, 3, 4, 6)] + ["metal_hit_01", "metal_hit_03", "metal_hit_04"]
SHEET = ["metal_sheet_0%d" % i for i in (1, 2, 3, 4, 5, 6)]
JUNK = ["bfh1_metal_falling_0%d" % i for i in (1, 2, 3, 4)] + ["metal_falling_01"]
WOOD = ["wood_breaking_01", "wood_breaking_02", "bfh1_wood_breaking_03", "bfh1_wood_breaking_04", "wood_cracking_01", "wood_cracking_02"]
BLAST = ["bang_06", "bang_09", "cannon_02", "bang_07", "bang_01", "bang_03", "fw_06"]
SHOT = ["shot_01", "shot_02", "shot_03", "cannon_03", "cannon_05", "bang_05"]
DEEP = ["slam_02", "bfh1_hit_07", "weird_05", "bfh1_hit_02", "bfh1_wood_hit_02", "bfh1_hit_06"]
IRON = ["metal_09", "metal_08", "metal_07", "metal_12", "metal_slam_01", "metal_01", "metal_03"]     # heavy, dull
RING = ["gong_02", "gong_01", "metal_04", "metal_05", "metal_10"]                                    # rings on
PANE = ["glass_01", "glass_02", "glass_03", "glass_04", "glass_05"]
CREAK = ["door_01", "door_02", "wood_squeak_01", "wood_squeak_02", "metal_open_01", "door_open_01"]
WATER = ["toilet_01", "toilet_02"]
SPLASH = ["splash_01", "splash_02"]
TWANG = ["spring_01", "spring_02", "spring_06", "spring_08"]
