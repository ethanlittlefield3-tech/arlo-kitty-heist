#!/usr/bin/env python3
"""Looks at finished files, for ears that are not here: python3 audio/make/sheet.py OUT_DIR [name ...]

Writes sheets of waveforms and spectrograms (one variation of each set) and a table of numbers for every file:
loudest and average loudness, peak, crest, how much goes missing on a small speaker, where the energy sits, and warnings.
"""
import os
import sys
from multiprocessing import Pool

os.environ.setdefault("OMP_NUM_THREADS", "1")
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import numpy as np
import soundfile as sf
from scipy import signal
from synth import ROLES, SOUNDS, SR, loud, loud_all, hp, role_of
from render import OUT, files_of

COLS, ROWS = 6, 4


def read(path):
    x, sr = sf.read(os.path.join(OUT, path), always_2d=True)
    assert sr == SR, path
    return x.T


def numbers(job):
    name, s, path = job
    d = SOUNDS[name]
    x = read(path)
    m = x.mean(0)
    peak = np.max(np.abs(x)) + 1e-9
    f, p = signal.welch(m, SR, nperseg=min(8192, len(m)))
    tot = p.sum() + 1e-20
    band = lambda a, b: 100 * p[(f >= a) & (f < b)].sum() / tot
    # the ear's view: the same bands weighted as loudness is
    small = hp(m, 190, 4)
    lost = loud(m) - loud(small)
    cen = np.exp((np.log(np.maximum(f, 20)) * p * f).sum() / ((p * f).sum() + 1e-20))
    warn = []
    dc = abs(m.mean())
    if dc > 0.003:
        warn.append("DC %.3f" % dc)
    if peak > 0.995:
        warn.append("PEAK")
    role = ROLES[role_of(d, s)]
    if not d["loop"]:
        if abs(m[0]) > 0.08 * peak:
            warn.append("START %.2f" % (abs(m[0]) / peak))
        if np.max(np.abs(m[-32:])) > 0.004 * peak:
            warn.append("END %.3f" % (np.max(np.abs(m[-32:])) / peak))
        if abs(loud(x) - role) > 1.6:
            warn.append("LOUD %+.1f" % (loud(x) - role))
        # dead time before the sound begins to matter
        e = np.abs(m)
        on = np.argmax(e > 0.1 * peak) / SR * 1000
        if on > 25 and role_of(d, s) in ("huge", "big", "hit", "step", "tick"):
            warn.append("LATE %d ms" % on)
    else:
        # a click at the seam would stand out above 3 kHz: compare the seam with the loudest moments elsewhere
        y = np.abs(hp(np.concatenate([m[-4096:], m[:4096]]), 3000, 4))
        at = np.max(y[4096 - 24:4096 + 40])
        z = np.sort(np.abs(hp(m, 3000, 4))[200:])
        seam = at / (z[int(len(z) * 0.999)] + 1e-5)
        if seam > 1.6:
            warn.append("SEAM %.1f" % seam)
        if x.shape[1] % 1024:
            warn.append("LEN")
        # level steady over the loop?
        k = SR // 4
        r = np.sqrt([np.mean(m[i:i + k] ** 2) for i in range(0, len(m) - k, k)])
        if name not in ("birds", "car_alarm", "wires", "hull_low") and 20 * np.log10(r.max() / (np.median(r) + 1e-9)) > 9:
            warn.append("UNEVEN %.0f dB" % (20 * np.log10(r.max() / (np.median(r) + 1e-9))))
    if lost > 5.0:
        warn.append("LOW %.1f" % lost)
    return dict(name=name, set=s, path=path, role=role_of(d, s), loop=d["loop"], dur=x.shape[1] / SR, loud=loud(x), avg=loud_all(x), peak=20 * np.log10(peak),
                crest=20 * np.log10(peak / (np.sqrt(np.mean(m ** 2)) + 1e-9)), lost=lost, cen=cen, b0=band(0, 60), b1=band(60, 120), b2=band(120, 400), b3=band(400, 2000),
                b4=band(2000, 6000), b5=band(6000, 22050), warn=" ".join(warn))


def cell(ax, bx, n):
    x = read(n["path"]).mean(0)
    t = np.arange(len(x)) / SR
    k = max(1, len(x) // 1200)
    m = len(x) // k * k
    y = x[:m].reshape(-1, k)
    ax.fill_between(t[:m:k], y.min(1), y.max(1), lw=0, color="#222")
    ax.set_ylim(-1, 1)
    ax.set_xlim(0, t[-1])
    ax.axis("off")
    ax.set_title("%s  %.2fs  L%.0f lost%.1f" % (n["path"].rsplit(".", 1)[0], n["dur"], n["loud"], n["lost"]), fontsize=7, pad=1, loc="left", color="#b00" if n["warn"] else "#000")
    # constant-ish Q view: a short window for the top, a long one for the bottom
    F = np.geomspace(30, 16000, 150)
    cols = 220
    at = np.linspace(0, len(x) - 1, cols)
    pic = np.zeros((len(F), cols))
    for win, lo, hi in ((8192, 0, 160), (2048, 160, 900), (512, 900, 20000)):
        pad = np.pad(x, win)
        w = np.hanning(win)
        S = np.abs(np.fft.rfft(np.stack([pad[int(a) + win // 2:int(a) + win // 2 + win] for a in at]) * w, axis=1)) / w.sum() * 2
        fr = np.fft.rfftfreq(win, 1 / SR)
        for i, f in enumerate(F):
            if lo <= f < hi:
                pic[i] = [np.interp(f, fr, s) for s in S]
    pic = 20 * np.log10(pic + 1e-7)
    bx.pcolormesh(np.linspace(0, t[-1], cols), F, pic, vmin=pic.max() - 62, vmax=pic.max(), cmap="magma", shading="nearest", rasterized=True)
    bx.set_yscale("log")
    bx.set_yticks([60, 120, 400, 2000, 6000])
    bx.set_yticklabels(["60", "120", "400", "2k", "6k"], fontsize=5)
    bx.minorticks_off()
    bx.tick_params(axis="x", labelsize=5, length=2, pad=1)
    bx.tick_params(axis="y", length=2, pad=1)


def sheet(job):
    path, cells = job
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt
    fig = plt.figure(figsize=(19, 12.5), dpi=100)
    g = fig.add_gridspec(ROWS * 3, COLS, height_ratios=[1, 2.6, 0.45] * ROWS, left=0.02, right=0.995, top=0.98, bottom=0.01, wspace=0.12, hspace=0.12)
    for i, n in enumerate(cells):
        r, c = divmod(i, COLS)
        cell(fig.add_subplot(g[r * 3, c]), fig.add_subplot(g[r * 3 + 1, c]), n)
    fig.savefig(path)
    plt.close(fig)
    return path


if __name__ == "__main__":
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    want = sys.argv[2:] or list(SOUNDS)
    jobs = [(n, s, f) for n in want for s, fs in files_of(n).items() for f in fs]
    with Pool(4) as p:
        rows = p.map(numbers, jobs, chunksize=4)
        with open(os.path.join(out, "numbers.txt"), "w") as f:
            f.write("%-26s %-5s %5s %6s %6s %5s %5s %5s %6s | %4s %4s %4s %4s %4s %4s  %s\n" % ("file", "role", "sec", "loud", "avg", "peak", "crest", "lost", "centre", "<60", "-120", "-400", "-2k", "-6k", ">6k", "warnings"))
            for n in rows:
                f.write("%-26s %-5s %5.2f %6.1f %6.1f %5.1f %5.1f %5.1f %6.0f | %4.0f %4.0f %4.0f %4.0f %4.0f %4.0f  %s\n" % (
                    n["path"], n["role"], n["dur"], n["loud"], n["avg"], n["peak"], n["crest"], n["lost"], n["cen"], n["b0"], n["b1"], n["b2"], n["b3"], n["b4"], n["b5"], n["warn"]))
        first = {}
        for n in rows:
            first.setdefault((n["name"], n["set"]), n)
        cells = list(first.values())
        k = COLS * ROWS
        sheets = [(os.path.join(out, "sheet_%02d.png" % (i // k + 1)), cells[i:i + k]) for i in range(0, len(cells), k)]
        if os.environ.get("NOPICS") is None:
            for s in p.imap(sheet, sheets):
                print(s)
    bad = [n for n in rows if n["warn"]]
    print("%d files, %d with something to look at (numbers.txt)" % (len(rows), len(bad)))
