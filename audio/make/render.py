#!/usr/bin/env python3
"""Makes every sound in the game: python3 audio/make/render.py [name ...]   (no names: all of them)

Writes audio/sfx/*.ogg (and .wav for the shortest) and audio/sfx_files.gd, the list the game reads.
The same names always give the same sounds: every file has its own seed.
"""
import os
import subprocess
import sys
import time
from multiprocessing import Pool

os.environ.setdefault("OMP_NUM_THREADS", "1")
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
OUT = os.path.join(os.path.dirname(HERE), "sfx")

import numpy as np
import soundfile as sf
from synth import SOUNDS, SR, Rand, dB, hash_name, loud, loud_all, master, role_of
import exo, gadgets, breaking, robots, city, game  # noqa: F401,E401  (they fill SOUNDS)


def files_of(name):
    d = SOUNDS[name]
    out = {}
    for s in d["sets"]:
        out[s] = ["%s%s%s" % (name, "_" + s if s else "", "_%d" % (v + 1) if d["n"] > 1 else "") + (".wav" if d["wav"] else ".ogg") for v in range(d["n"])]
    return out


def make(job):
    name, s, v, path = job
    d = SOUNDS[name]
    t = time.time()
    r = Rand(hash_name("%s/%s/%d" % (name, s, v)))
    x = master(d["fn"](r, v, s), role_of(d, s), d["loop"], d["tone"], d["room"], r)
    data = (x if x.ndim == 1 else x.T).astype(np.float32)
    full = os.path.join(OUT, path)
    if path.endswith(".wav"):
        sf.write(full, data, SR, subtype="PCM_16")
    else:
        # ffmpeg's libvorbis keeps the exact length, which the loops need
        p = subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1" if x.ndim == 1 else "2", "-i", "-",
                            "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact", "-c:a", "libvorbis", "-q:a", "5", full], input=data.tobytes())
        if p.returncode:
            raise RuntimeError(path)
    return path, x.shape[-1] / SR, loud(x), loud_all(x), 20 * np.log10(np.max(np.abs(x)) + 1e-9), time.time() - t


def write_list():
    lines = ["class_name SfxFiles", "## Written by audio/make/render.py: every sound's files, by size set (\"\" when it has only one).", "", "const FILES := {"]
    for name in sorted(SOUNDS):
        sets = files_of(name)
        lines.append('\t&"%s": {%s},' % (name, ", ".join('"%s": [%s]' % (s, ", ".join('"%s"' % f for f in fs)) for s, fs in sets.items())))
    lines.append("}")
    lines.append("")
    lines.append("const LOOPS := [%s]" % ", ".join('&"%s"' % n for n in sorted(SOUNDS) if SOUNDS[n]["loop"]))
    with open(os.path.join(os.path.dirname(HERE), "sfx_files.gd"), "w") as f:
        f.write("\n".join(lines) + "\n")


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    want = sys.argv[1:] or list(SOUNDS)
    unknown = [n for n in want if n not in SOUNDS]
    if unknown:
        sys.exit("No such sound: " + ", ".join(unknown))
    jobs = [(n, s, v, f) for n in want for s, fs in files_of(n).items() for v, f in enumerate(fs)]
    t0 = time.time()
    with Pool(4) as p:
        for path, d, a, b, peak, dt in p.imap_unordered(make, jobs, chunksize=2):
            if "-v" in os.environ.get("SHOW", ""):
                print("%-28s %5.2f s  loudest %6.1f  average %6.1f  peak %5.1f  (%.1f s)" % (path, d, a, b, peak, dt))
    write_list()
    size = sum(os.path.getsize(os.path.join(OUT, f)) for f in os.listdir(OUT))
    print("%d files in %.0f s, %.1f MB" % (len(jobs), time.time() - t0, size / 1e6))
