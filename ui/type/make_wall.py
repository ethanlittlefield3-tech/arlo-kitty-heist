#!/usr/bin/env python3
"""Bakes the word BREACH as a cut in a concrete wall, for the title (ui/menu/wall.gdshader).

Our own heavy letters (make_type.py), taller and fatter, with bridges like a stencil: what stands in
the middle of a B has to hang on something when the letter is a hole.

Writes  ui/menu/wall_word.png         R   how far a point is from the cut's edge, 0.5 on it, more inside
                                      GB  how far along the saw's way the nearest edge lies, 16 bits
                                      A   which letter: (i + 0.5) / 6
        ui/menu/wall_word.gdshaderinc the same picture's measures
        ui/menu/cut_path.gd           where the saw is at each step of its way
        ui/menu/wall_hole.png         the broken hole beside every other page of the menu
                                      R   how far a point is from its edge, 0.5 on it, more inside
                                      G   how far from the middle of a steel bar, 0 far to 1 on it
                                      B   on which side of that bar, 0.5 the middle

  pip install fonttools shapely numpy scipy pillow
  python3 ui/type/make_wall.py

The idea, the picture's four channels and the wall it is made for are the effects thread's.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy.spatial import cKDTree
from shapely import affinity
from shapely.geometry import Polygon, box

HERE = Path(__file__).resolve().parent
OUT = HERE.parent / "menu"
sys.path.insert(0, str(HERE))
import make_type as mt

WIDE, PAD, REACH = 2048, 96, 96.0
GAP, SLIT = 56, 50
STEPS = 480
mt.CAP = 1000
CUT = mt.Cut(214, 0.86, 130, 100, 50, 130)
# Bridges: where across the letter, from which height to which.
BRIDGES = {"B": [(0.475, 0.0, 1.0)], "R": [(0.465, 0.52, 1.0)], "A": [(0.5, 0.42, 1.0)]}


def letters():
    glyphs, out, x = mt.build(CUT), [], 0.0
    for ch in "BREACH":
        g = glyphs[ch][0]
        x0, _, x1, _ = g.bounds
        for u, low, high in BRIDGES.get(ch, []):
            mid = x0 + (x1 - x0) * u
            g = g.difference(box(mid - SLIT / 2, low * mt.CAP - 1, mid + SLIT / 2, high * mt.CAP + 1))
        out.append(affinity.translate(g, x - x0, 0))
        x += x1 - x0 + GAP
    return out, x - GAP


word, wide = letters()
scale = (WIDE - 2 * PAD) / wide
high = int(np.ceil(mt.CAP * scale + 2 * PAD))
high += -high % 4
rings = []                               # (letter, points in the picture)
for i, g in enumerate(word):
    for p in (g.geoms if hasattr(g, "geoms") else [g]):
        for r in [p.exterior, *p.interiors]:
            rings.append((i, np.array([(x * scale + PAD, (mt.CAP - y) * scale + PAD) for x, y in r.coords[:-1]])))

# Inside or outside, drawn four times too large.
S = 4
odd = np.zeros((high * S, WIDE * S), bool)
for _, r in rings:
    im = Image.new("1", (WIDE * S, high * S))
    ImageDraw.Draw(im).polygon([tuple(p * S) for p in r], fill=1)
    odd ^= np.array(im)
inside = odd.reshape(high, S, WIDE, S).mean((1, 3)) >= 0.5

# Points along every edge in the order a saw would take: letter by letter, from the upper left.
pts, along, which, total = [], [], [], 0.0
for i, r in rings:
    r = np.roll(r, -np.argmin(r.sum(1)), axis=0)
    r = np.vstack([r, r[:1]])
    for a, b in zip(r[:-1], r[1:]):
        n = np.linalg.norm(b - a)
        if n < 1e-6:
            continue
        t = np.arange(max(1, int(n / 0.25))) / max(1, int(n / 0.25))
        pts.append(a + (b - a) * t[:, None]); along.append(total + n * t); which.append(np.full(len(t), i))
        total += n
pts, along, which = np.vstack(pts), np.concatenate(along) / total, np.concatenate(which)

yy, xx = np.mgrid[0:high, 0:WIDE]
d, at = cKDTree(pts).query(np.column_stack([xx.ravel() + 0.5, yy.ravel() + 0.5]), workers=-1)
d, at = d.reshape(high, WIDE), at.reshape(high, WIDE)
way = np.clip(along[at] * 65535, 0, 65535).astype(np.uint32)
out = np.zeros((high, WIDE, 4), np.uint8)
out[..., 0] = np.round(np.clip(np.where(inside, d, -d) / REACH * 0.5 + 0.5, 0, 1) * 255)
out[..., 1], out[..., 2] = way >> 8, way & 255
out[..., 3] = np.round((which[at] + 0.5) / 6 * 255)
Image.fromarray(out, "RGBA").save(OUT / "wall_word.png")

boxes = []
for i in range(6):
    p = np.vstack([r for j, r in rings if j == i])
    boxes.append((*p.min(0), *p.max(0)))
mids = ", ".join(f"vec2({(x0 + x1) / 2:.1f}, {(y0 + y1) / 2:.1f})" for x0, y0, x1, y1 in boxes)
(OUT / "wall_word.gdshaderinc").write_text(
    "// Written by ui/type/make_wall.py: the measures of wall_word.png, in its own pixels.\n"
    f"const vec2 TEX = vec2({WIDE}.0, {high}.0);\nconst float REACH = {REACH};\nconst float PAD = {PAD}.0;\n"
    f"const float LOW = {PAD + mt.CAP * scale:.1f};\nconst vec2 MID[6] = {{{mids}}};\n")
spots = pts[np.searchsorted(along, np.linspace(0, 1, STEPS, endpoint=False))]
rows = ", ".join(f"{int(round(x))}, {int(round(y))}" for x, y in spots)
(OUT / "cut_path.gd").write_text(
    "class_name CutPath\n## Written by ui/type/make_wall.py: x, y of the saw at even steps of its way, in pixels of wall_word.png.\n\n"
    f"const SIZE := Vector2({WIDE}, {high})\nconst PAD := {PAD}.0\nconst STEPS := {STEPS}\nconst XY: Array[int] = [{rows}]\n")

# ------------------------------------------------------------------ the hole

rng = np.random.default_rng(23)
N, DEEP_IN, BAR = 880, 96.0, 40.0


def broken(a, b, amp, depth):
    """Concrete breaks in short straight bits: halves the way again and again, each time a little off."""
    if depth == 0 or np.linalg.norm(b - a) < 7:
        return [a]
    m = (a + b) / 2 + np.array([a[1] - b[1], b[0] - a[0]]) / (np.linalg.norm(b - a) + 1e-6) * rng.normal() * amp
    return broken(a, m, amp * 0.52, depth - 1) + broken(m, b, amp * 0.52, depth - 1)


turns = np.linspace(0, 2 * np.pi, 15)[:-1] + rng.uniform(-0.13, 0.13, 14)
reach_of = np.array([1.0, 0.93, 1.02, 0.86, 0.95, 1.04, 0.9, 1.0, 0.95, 1.03, 0.84, 0.97, 1.05, 0.9])
corner = np.column_stack([np.sign(np.cos(turns)) * np.abs(np.cos(turns)) ** 0.72 * 342 * reach_of + N / 2,
                          np.sign(np.sin(turns)) * np.abs(np.sin(turns)) ** 0.72 * 356 * reach_of + N / 2])
line = []
for i in range(len(corner)):
    line += broken(corner[i], corner[(i + 1) % len(corner)], 25.0, 6)
line = np.array(line)


def densely(pts, step=0.5):
    out, side = [], []
    for a, b in zip(pts[:-1], pts[1:]):
        n = np.linalg.norm(b - a)
        t = np.arange(max(1, int(n / step))) / max(1, int(n / step))
        out.append(a + (b - a) * t[:, None])
        side.append(np.repeat([[-(b - a)[1] / n, (b - a)[0] / n]], len(t), 0))
    return np.vstack(out), np.vstack(side)


im = Image.new("1", (N * S, N * S))
ImageDraw.Draw(im).polygon([tuple(p * S) for p in line], fill=1)
within = np.array(im).reshape(N, S, N, S).mean((1, 3)) >= 0.5
yy, xx = np.mgrid[0:N, 0:N]
grid = np.column_stack([xx.ravel() + 0.5, yy.ravel() + 0.5])
rim, _ = densely(np.vstack([line, line[:1]]))
far, _ = cKDTree(rim).query(grid, workers=-1)
far = np.where(within, 1, -1) * far.reshape(N, N)

# The bars that held it: they come out of the broken edge, are bent by the blow and end in the air.
bars = [
    [(250, 20), (252, 120), (258, 196), (282, 262), (330, 300)],
    [(636, 12), (634, 96), (624, 150), (596, 190)],
    [(20, 610), (110, 612), (190, 604), (246, 574), (276, 520)],
    [(866, 298), (770, 300), (716, 314), (668, 352), (652, 410)],
    [(420, 868), (421, 760), (430, 706), (462, 664), (520, 642)],
    [(690, 870), (690, 772), (700, 722)],
]


def smooth(pts, n=14):
    """Through every point, without corners (Catmull-Rom)."""
    p = [np.array(q, float) for q in pts]
    p = [2 * p[0] - p[1], *p, 2 * p[-1] - p[-2]]
    out = []
    for i in range(1, len(p) - 2):
        for t in np.linspace(0, 1, n, endpoint=False):
            out.append(0.5 * (2 * p[i] + (p[i + 1] - p[i - 1]) * t + (2 * p[i - 1] - 5 * p[i] + 4 * p[i + 1] - p[i + 2]) * t * t
                              + (3 * p[i] - p[i - 1] - 3 * p[i + 1] + p[i + 2]) * t ** 3))
    return np.array(out + [p[-2]])


spots, sides = zip(*[densely(smooth(b)) for b in bars])
spots, sides = np.vstack(spots), np.vstack(sides)
near, which_spot = cKDTree(spots).query(grid, workers=-1)
across = ((grid - spots[which_spot]) * sides[which_spot]).sum(1).reshape(N, N)
hole = np.zeros((N, N, 3), np.uint8)
hole[..., 0] = np.round(np.clip(far / DEEP_IN * 0.5 + 0.5, 0, 1) * 255)
hole[..., 1] = np.round(np.clip(1 - near.reshape(N, N) / BAR, 0, 1) * 255)
hole[..., 2] = np.round(np.clip(across / BAR * 0.5 + 0.5, 0, 1) * 255)
Image.fromarray(hole, "RGB").save(OUT / "wall_hole.png")

print(f"{WIDE} x {high}, letters {mt.CAP * scale:.0f} high, the saw goes {total:.0f} pixels")
