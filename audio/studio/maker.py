"""Writes the sound files. A recipe is a function with a name on it:

    @sound("exo/foot", n=6)              # six takes of it: exo/foot_1.res to foot_6.res
    def foot(i): ... return numbers      # i counts the takes from 0

python3 audio/studio/build.py            makes everything that changed
python3 audio/studio/build.py exo hit    only names that start with these
"""
import hashlib
import inspect
import json
import os
import sys
import numpy as np
import soundfile as sf
import dsp

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "sounds")
NOTES = os.path.join(HERE, "made.json")
FORMAT = "qoa 1"                 # part of every stamp: change it when pack.gd makes something else
SOUNDS = {}


def sound(name, n=1, lufs=-16.0, peak=-1.0, loop=False, plain=False, cut=25.0, fade=(0.0005, 0.02), push=5.0):
    """lufs: how loud the file is made. push: how many dB the limiter may take off the peaks for that.
    plain: kept as it is, five times larger (small clear tones, where the packing would be heard as a hiss)."""
    def wrap(fn):
        SOUNDS[name] = dict(name=name, fn=fn, n=n, lufs=lufs, peak=peak, loop=loop, plain=plain, cut=cut, fade=fade, push=push)
        return fn
    return wrap


def level(x, lufs, peak, push, loop=False):
    now = dsp.loud(x, 0.4 if len(x) > dsp.secs(0.4) else len(x) / dsp.SR)
    g = lufs - now
    top = 20 * np.log10(np.max(np.abs(x)) + 1e-12)
    g = min(g, peak - top + push)
    y = x * dsp.db(g)
    if np.max(np.abs(y)) > dsp.db(peak):
        y = dsp.limit(np.concatenate([y, y, y]), peak)[len(y): 2 * len(y)] if loop else dsp.limit(y, peak)
    return y


def make(name, i):
    s = SOUNDS[name]
    dsp.seed("%s/%d" % (name, i))
    x = np.asarray(s["fn"](i) if s["n"] > 1 or len(inspect.signature(s["fn"]).parameters) else s["fn"](), float)
    x = np.nan_to_num(x)
    if s["loop"]:
        # Filters run over three rounds and the middle one is kept, so the seam is as smooth as the rest.
        m = len(x)
        x = dsp.hp(np.concatenate([x, x, x]), s["cut"], 1)[m:2 * m]
    else:
        x = dsp.hp(x, s["cut"], 1)
        a = np.max(np.abs(x), 1) if x.ndim == 2 else np.abs(x)
        live = np.nonzero(a > np.max(a) * 10 ** (-62 / 20))[0]
        if len(live):
            x = x[: min(len(x), live[-1] + dsp.secs(0.02))]
        x = dsp.fade(x, *s["fade"])
    return level(x, s["lufs"], s["peak"], s["push"], s["loop"])


def path_of(name, i):
    s = SOUNDS[name]
    return os.path.join(OUT, name + ("_%d" % (i + 1) if s["n"] > 1 else "") + ".res")


def write(name, i, into):
    """Makes one take as a WAV file in the folder `into`; pack.gd turns it into the game's file."""
    x = make(name, i)
    w = os.path.join(into, os.path.relpath(path_of(name, i), OUT)[:-4].replace(os.sep, "__") + ".wav")
    sf.write(w, x, dsp.SR, subtype="PCM_16")
    s = SOUNDS[name]
    row = "\t".join([w, os.path.abspath(path_of(name, i)), str(int(s["loop"])), str(int(s["plain"])), str(len(x))])
    return name, i, len(x) / dsp.SR, float(dsp.loud(x)), float(np.max(np.abs(x))), 1 if x.ndim == 1 else 2, row


def free(name, rate=1.0):
    """A free recording (CC0), as numbers at SR, played `rate` times as fast."""
    import real
    x = real._raw(name)
    return dsp.pitched(x, rate) if abs(rate - 1) > 1e-6 else x


def leans(fn, seen):
    """The source of everything of the studio's that a recipe calls, and the lists it reads."""
    codes, names = [fn.__code__], set()
    while codes:
        c = codes.pop()
        names |= set(c.co_names)
        codes += [k for k in c.co_consts if inspect.iscode(k)]
    for n in sorted(names):
        g = fn.__globals__.get(n)
        if n in seen or g is None:
            continue
        if inspect.isfunction(g) and g.__module__ not in ("dsp", "real") and getattr(g, "__code__", None):
            if os.path.dirname(os.path.abspath(g.__code__.co_filename)) == HERE:
                seen[n] = inspect.getsource(g)
                leans(g, seen)
        elif isinstance(g, (int, float, str, tuple, list, dict)):
            seen[n] = repr(g)
    return seen


def stamp(name):
    """Changes when the recipe, what it calls or the tools change."""
    s = SOUNDS[name]
    h = hashlib.sha1()
    h.update(inspect.getsource(s["fn"]).encode())
    h.update(repr(sorted(leans(s["fn"], {}).items())).encode())
    h.update((FORMAT + repr([s[k] for k in ("n", "lufs", "peak", "loop", "plain", "cut", "fade", "push")])).encode())
    for f in ("dsp.py", "real.py"):
        h.update(open(os.path.join(HERE, f), "rb").read())
    return h.hexdigest()[:12]


def notes():
    try:
        return json.load(open(NOTES))
    except Exception:
        return {}
