"""Pictures of sounds, for a maker who cannot hear: waveform, spectrogram and numbers.

python3 audio/studio/look.py out.png exo/pile_hit exo/foot ...     (name starts; a path shows a file)
python3 audio/studio/look.py out.png -1 breaking/                  (only the first take of each)
"""
import glob
import os
import sys
import numpy as np
import soundfile as sf
import dsp
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
SOUNDS = os.path.join(HERE, "..", "sounds")


def heat(v):
    v = np.clip(v, 0, 1)[..., None]
    stops = np.array([[8, 8, 20], [50, 20, 90], [160, 40, 90], [240, 120, 40], [255, 240, 170]], float)
    p = v * (len(stops) - 1)
    i = np.minimum(p.astype(int), len(stops) - 2)
    return (stops[i[..., 0]] * (1 - (p - i)) + stops[i[..., 0] + 1] * (p - i)).astype(np.uint8)


def tile(x, w, h, seconds, title):
    m = x.mean(1) if x.ndim == 2 else x
    hop = max(1, int(seconds * dsp.SR / w))
    n = 2048
    pad = np.concatenate([np.zeros(n // 2), m, np.zeros(n)])
    win = np.hanning(n)
    cols = min(w, len(m) // hop + 1)
    S = np.zeros((n // 2 + 1, w))
    for c in range(cols):
        S[:, c] = np.abs(np.fft.rfft(pad[c * hop:c * hop + n] * win))
    f = np.fft.rfftfreq(n, 1 / dsp.SR)
    rows = np.geomspace(20000, 25, h)
    idx = np.clip(np.searchsorted(f, rows), 0, len(f) - 1)
    lv = 20 * np.log10(S[idx] + 1e-5)
    img = heat((lv + 35) / 85)
    im = Image.fromarray(img)
    d = ImageDraw.Draw(im)
    for hz in (100, 1000, 10000):
        y = int(np.interp(np.log(hz), [np.log(25), np.log(20000)], [h, 0]))
        d.line([(0, y), (6, y)], fill=(255, 255, 255))
        d.text((8, y - 5), "%g" % hz, fill=(200, 200, 200))
    wave = Image.new("RGB", (w, 46), (16, 16, 24))
    dw = ImageDraw.Draw(wave)
    for c in range(cols):
        s = m[c * hop:(c + 1) * hop]
        if len(s):
            dw.line([(c, 23 - s.max() * 22), (c, 23 - s.min() * 22)], fill=(120, 200, 255))
    out = Image.new("RGB", (w, h + 46 + 16), (0, 0, 0))
    ImageDraw.Draw(out).text((3, 2), title, fill=(255, 255, 255))
    out.paste(wave, (0, 16))
    out.paste(im, (0, 62))
    return out


def numbers(x):
    m = x.mean(1) if x.ndim == 2 else x
    P = np.abs(np.fft.rfft(m)) ** 2
    f = np.fft.rfftfreq(len(m), 1 / dsp.SR)
    tot = P.sum() + 1e-12
    part = lambda a, b: 100 * P[(f >= a) & (f < b)].sum() / tot
    small = dsp.hp(m, 190, 4)          # what is left on a laptop's speakers
    a = np.abs(m)
    env = np.convolve(a, np.ones(240) / 240, "same")
    t60 = np.nonzero(env > env.max() * 0.03)[0]
    rms = lambda a0, b0: 20 * np.log10(np.sqrt(np.mean(m[int(a0 * dsp.SR):int(b0 * dsp.SR)] ** 2) + 1e-12)) if len(m) > b0 * dsp.SR else -99.0
    return dict(front=max(rms(k * 0.01, k * 0.01 + 0.03) for k in range(4)) - rms(0.25, 0.5), s=len(m) / dsp.SR, lufs=dsp.loud(x), small=dsp.loud(small), peak=20 * np.log10(a.max() + 1e-9),
                sub=part(0, 80), low=part(80, 250), mid=part(250, 2000), high=part(2000, 20000),
                mid_f=np.exp((np.log(np.maximum(f[1:], 1)) * P[1:]).sum() / tot), live=(t60[-1] / dsp.SR if len(t60) else 0))


def fetch(a):
    """The numbers of a recipe's take, made afresh, or of a file."""
    import build
    import maker
    if a[1] is None:
        return sf.read(a[0])[0]
    build.load()
    return maker.make(*a)


if __name__ == "__main__":
    import build
    import maker
    from concurrent.futures import ProcessPoolExecutor
    build.load()
    out, words = sys.argv[1], sys.argv[2:]
    takes = 99
    if words[0].startswith("-"):              # -2: two takes of each
        takes = int(words.pop(0)[1:])
    todo = []
    for w in words:
        if os.path.exists(w):
            todo.append((w, None))
        else:
            todo += [(n, i) for n, s in maker.SOUNDS.items() if n.startswith(w) for i in range(min(takes, s["n"]))]
    with ProcessPoolExecutor(4) as ex:
        seen = list(ex.map(fetch, todo))
    longest = max(len(x) for x in seen) / dsp.SR
    tiles = []
    for (p, i), x in zip(todo, seen):
        k = numbers(x)
        name = os.path.basename(p)[:-4] if i is None else "%s_%d" % (p, i + 1)
        print("%-28s %5.2fs live %4.2f  %6.1f LUFS  small %6.1f  peak %5.1f  sub %3.0f low %3.0f mid %3.0f high %3.0f  middle %5.0f Hz  front %4.1f" % (
            name, k["s"], k["live"], k["lufs"], k["small"], k["peak"], k["sub"], k["low"], k["mid"], k["high"], k["mid_f"], k["front"]))
        tiles.append(tile(x, 420, 200, min(longest, 4.0), "%s  %.2fs %.0f LUFS" % (name, k["s"], k["lufs"])))
    cols = min(4, len(tiles))
    W, H = tiles[0].size
    sheet = Image.new("RGB", (cols * (W + 6), ((len(tiles) + cols - 1) // cols) * (H + 6)), (60, 60, 60))
    for i, t in enumerate(tiles):
        sheet.paste(t, ((i % cols) * (W + 6), (i // cols) * (H + 6)))
    sheet.save(out)
