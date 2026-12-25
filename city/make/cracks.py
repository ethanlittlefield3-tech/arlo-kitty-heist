#!/usr/bin/env python3
"""Draws cracks.png: the cracks that run through a part of a building that is about to go.

    python3 cracks.py out.png [seed]

One tile is 2 m of wall, 1024 pixels, and it repeats without a seam.
  R  how far it is to the nearest crack: 0 on the line, 1 at 6 cm or more
  G  when that crack opens there: 0 first, about 0.85 last. A crack grows from where it began,
     so its tip opens later than its root, and a branch later than the crack it left
  B  the same as R for a second, finer net: hairlines round the cracks for the last moments

Broken concrete, not dried mud: a few long cracks that wander and fork, cracks that leave them at
a wide angle and stop where they meet another, short ones last. Nothing is cut into equal cells.
Made with numpy and scipy only, so the picture is our own. Needs: pip install numpy scipy pillow
"""
import sys
import numpy as np
from scipy import ndimage
from PIL import Image

N = 1024                 # pixels a tile
TILE = 2.0               # metres a tile
REACH = 0.06 / TILE * N  # 6 cm in pixels
STEP = 2.5               # pixels a crack grows at a time
PAD = 96                 # the tile is laid round itself this far, so distances run over the seam
CM = N / TILE / 100.0    # pixels a centimetre


class Net:
    """A net of cracks on a tile that repeats."""

    def __init__(self) -> None:
        self.own = np.zeros((N, N), np.int32)            # which crack lies on a pixel, 0 for none
        self.step = np.zeros((N, N), np.int32)           # the how-manieth step of that crack
        self.when = np.full((N, N), np.inf, np.float32)  # when that stretch opens
        self.runs: list[dict] = []                       # every crack: points, headings, times

    def _near(self, x: float, y: float):
        i, j = int(round(y)) % N, int(round(x)) % N
        return ((i, j), ((i + 1) % N, j), ((i - 1) % N, j), (i, (j + 1) % N), (i, (j - 1) % N))

    def grow(self, rng, at, heading, length, t0, rate, *, seg=5.0, rough=0.30, drift=0.10,
             kink=0.10, fork=0.0, forks=None, free=5) -> dict:
        """One crack from `at`, until its length is used up or it meets another crack.

        It runs in short straight stretches (`seg` cm on average), each a little off the way it
        is going (`rough`), and that way wanders slowly (`drift`). Now and then it steps round a
        stone (`kink`), and where it does it may fork.
        """
        me = len(self.runs) + 1
        p = np.array(at, float)
        th = home = heading
        run = {"p": [p.copy()], "th": [th], "t": [t0]}
        self.runs.append(run)
        n = 0
        s = 0.0
        left = rng.uniform(0.5, 1.0) * seg * CM
        while s < length:
            if left <= 0.0:                                     # a new stretch
                home += rng.normal(0.0, drift)
                off = rng.normal(0.0, rough)
                if rng.random() < kink:
                    off = rng.choice((-1.0, 1.0)) * rng.uniform(0.55, 1.05)
                    if forks is not None and rng.random() < fork and length - s > 14 * CM:
                        forks.append((p.copy(), home - 0.7 * off, (length - s) * rng.uniform(0.25, 0.7),
                                      t0 + s * rate))
                th = home + off
                left = float(np.clip(rng.exponential(seg), 0.25 * seg, 3.5 * seg)) * CM
            th += rng.normal(0.0, 0.03)                         # the grain of the concrete
            q = p + STEP * np.array((np.cos(th), np.sin(th)))
            t = t0 + (s + STEP) * rate
            met = False
            for k in range(1, 6):                               # look before every half pixel
                x, y = p + (q - p) * (k / 5.0)
                if n >= free:
                    for ij in self._near(x, y):
                        o = self.own[ij]
                        if o and (o != me or self.step[ij] < n - 10):
                            met = True
                if not met or k == 1:
                    ij = (int(round(y)) % N, int(round(x)) % N)
                    if not self.own[ij]:
                        self.own[ij], self.step[ij], self.when[ij] = me, n, t
                if met:
                    q = np.array((x, y))
                    break
            p = q
            s += STEP
            left -= STEP
            n += 1
            run["p"].append(p.copy()); run["th"].append(th); run["t"].append(t)
            if met:
                break
        return run

    def far(self) -> np.ndarray:
        """How far every pixel is from the nearest crack, in pixels, over the seam."""
        big = np.pad(self.own == 0, PAD, mode="wrap")
        return ndimage.distance_transform_edt(big)[PAD:-PAD, PAD:-PAD]


def branches(net, rng, runs, every, reach, wait, rate, *, angle=(0.7, 1.57), **how):
    """Cracks that leave the cracks in `runs` to one side: about one every `every` pixels."""
    out = []
    for run in list(runs):
        pts = run["p"]
        k = int(rng.exponential(every) / STEP) + 3
        while k < len(pts) - 2:
            side = rng.choice((-1.0, 1.0))
            th = run["th"][k] + side * rng.uniform(*angle)
            out.append(net.grow(rng, pts[k], th, rng.uniform(*reach), run["t"][k] + rng.uniform(*wait),
                                rate, **how))
            k += int(rng.exponential(every) / STEP) + 3
    return out


def main_net(rng) -> Net:
    net = Net()
    # The long ones first: five, begun well apart, each running both ways from where it began.
    first, forks = [], []
    spots = [((i % 3 + rng.uniform(0.2, 0.8)) / 3.0 * N, (i // 3 * 0.5 + rng.uniform(0.15, 0.45)) * N)
             for i in range(5)]
    lean = rng.uniform(0.0, np.pi)
    for i, at in enumerate(spots):
        th = lean + i * np.pi * 0.382 + rng.normal(0.0, 0.2)     # no two the same way
        t0 = 0.16 * i
        for way in (0.0, np.pi):
            first.append(net.grow(rng, at, th + way, rng.uniform(0.55, 1.25) * N, t0, 0.5 / N,
                                  seg=5.5, rough=0.28, drift=0.09, kink=0.10, fork=0.55, forks=forks))
    second = list(first)
    for at, th, length, t0 in forks:                             # the other prong of a fork
        second.append(net.grow(rng, at, th, length, t0 + 0.03, 0.6 / N, seg=4.5, rough=0.32, drift=0.11))
    # Cracks that leave them at a wide angle, and run until they meet something.
    side = branches(net, rng, second, 34 * CM, (10 * CM, 55 * CM), (0.10, 0.34), 0.8 / N,
                    seg=4.0, rough=0.34, drift=0.12, kink=0.12)
    # The widest empty places get a crack of their own, or the last moments look untouched there.
    for i in range(7):
        far = net.far()
        far *= 0.75 + 0.25 * rng.random(far.shape)
        y, x = np.unravel_index(int(np.argmax(far)), far.shape)
        th = rng.uniform(0.0, np.pi)
        t0 = 0.55 + 0.07 * i
        for way in (0.0, np.pi):
            side.append(net.grow(rng, (x, y), th + way, rng.uniform(18 * CM, 45 * CM), t0, 0.8 / N,
                                 seg=4.0, rough=0.34, drift=0.12, kink=0.12))
    # Short ones last.
    branches(net, rng, second + side, 26 * CM, (4 * CM, 20 * CM), (0.22, 0.6), 1.2 / N,
             seg=2.6, rough=0.42, drift=0.16, kink=0.14)
    return net


def fine_net(rng, main: Net) -> Net:
    """Hairlines: thick round the cracks, where the concrete is crushed; thin elsewhere."""
    net = Net()
    net.own[:] = main.own                                         # they stop at the cracks too
    net.step[:] = -1000
    net.runs = [None] * len(main.runs)
    far = main.far()
    lines = np.argwhere(main.own > 0)
    made = 0
    while made < 520:
        if rng.random() < 0.72:                                   # off a crack
            i, j = lines[rng.integers(len(lines))]
            net.grow(rng, (j, i), rng.uniform(0.0, 2.0 * np.pi), rng.uniform(2.5 * CM, 11 * CM),
                     0.0, 0.0, seg=1.3, rough=0.55, drift=0.25, kink=0.15, free=3)
        else:                                                     # by itself, both ways
            x, y = rng.uniform(0.0, N, 2)
            if far[int(y), int(x)] < 2.5 * CM:
                continue
            th = rng.uniform(0.0, np.pi)
            for way in (0.0, np.pi):
                net.grow(rng, (x, y), th + way, rng.uniform(2 * CM, 9 * CM), 0.0, 0.0,
                         seg=1.3, rough=0.55, drift=0.25, kink=0.15, free=2)
        made += 1
    net.own[main.own > 0] = 0                                     # only its own lines
    return net


def reach_of(own: np.ndarray):
    """Distance to the nearest line in units of 6 cm, and which pixel that line is."""
    big = np.pad(own == 0, PAD, mode="wrap")
    far, (iy, ix) = ndimage.distance_transform_edt(big, return_indices=True)
    cut = (slice(PAD, -PAD), slice(PAD, -PAD))
    return np.clip(far[cut] / REACH, 0.0, 1.0), (iy[cut] - PAD) % N, (ix[cut] - PAD) % N


def draw(seed: int = 7) -> np.ndarray:
    rng = np.random.default_rng(seed)
    main = main_net(rng)
    fine = fine_net(rng, main)

    r, iy, ix = reach_of(main.own)
    b, _, _ = reach_of(fine.own)

    # When: spread so that the same length of crack opens with every step of the damage,
    # and all of it is open at 0.85.
    on = main.own > 0
    t = main.when[on]
    order = np.argsort(np.argsort(t, kind="stable"), kind="stable") / max(len(t) - 1, 1)
    when = np.zeros((N, N), np.float32)
    when[on] = 0.85 * order
    g = when[iy, ix]
    # Where a young crack meets an old one the old one wins, or the old line gets a nick.
    big = np.pad(g, 8, mode="wrap")
    g = ndimage.minimum_filter(big, footprint=np.hypot(*np.mgrid[-4:5, -4:5]) <= 4.2)[8:-8, 8:-8]

    out = np.stack((r, g, b), axis=-1)
    return np.round(np.clip(out, 0.0, 1.0) * 255.0).astype(np.uint8)


if __name__ == "__main__":
    path = sys.argv[1] if len(sys.argv) > 1 else "cracks.png"
    Image.fromarray(draw(int(sys.argv[2]) if len(sys.argv) > 2 else 7), "RGB").save(path)
    print("wrote", path)
