#!/usr/bin/env python3
"""Draws city/street/leaves.png: three twigs full of leaves and one patch of fallen ones, in a 2 x 2 sheet.
Made here, no source pictures. Grey leaves on purpose: each tree brings its own color.
    python3 city/street/make_leaves.py city/street/leaves.png
"""
import math, random, sys
from PIL import Image, ImageDraw, ImageFilter

CELL, SS = 512, 3          # one cell, drawn three times as big and made smaller


def leaf(d, x, y, a, size, light, warm):
    """A pointed leaf from (x, y) towards angle a."""
    n, out, ribs = 9, [], []
    for side in (1, -1):
        for i in range(n + 1):
            t = i / n if side == 1 else 1 - i / n
            w = 0.30 * math.sin(math.pi * t ** 0.8) * (1 - 0.25 * t)
            bend = 0.10 * math.sin(t * 2.2)
            px, py = t * size, side * w * size + bend * size
            out.append((x + px * math.cos(a) - py * math.sin(a), y + px * math.sin(a) + py * math.cos(a)))
    c = lambda k: (min(255, int(k * (1 + warm))), min(255, int(k)), min(255, int(k * (1 - warm))), 255)
    d.polygon(out, fill=c(light))
    half = out[: n + 1] + [(x + t * size * math.cos(a) - 0.10 * math.sin(t * 2.2) * size * math.sin(a), y + t * size * math.sin(a) + 0.10 * math.sin(t * 2.2) * size * math.cos(a)) for t in [1 - i / n for i in range(n + 1)]]
    d.polygon(half, fill=c(light * 0.86))
    tip = (x + 0.96 * size * math.cos(a) - 0.082 * size * math.sin(a), y + 0.96 * size * math.sin(a) + 0.082 * size * math.cos(a))
    d.line([(x, y), tip], fill=c(light * 1.13), width=max(1, int(size * 0.035)))


def twig(kind, rng):
    s = CELL * SS
    im = Image.new("RGBA", (s, s), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    jobs = []
    for k in range(7):                                    # twigs that leave the middle in all directions
        a = k / 7 * math.tau + rng.uniform(-0.3, 0.3) + kind
        x, y, ln = s / 2, s / 2, s * rng.uniform(0.36, 0.43)
        pts = [(x, y)]
        for i in range(9):
            a += rng.uniform(-0.22, 0.22); x += math.cos(a) * ln / 9; y += math.sin(a) * ln / 9; pts.append((x, y))
            for side in (-1, 1):
                if rng.random() < 0.90:
                    jobs.append((rng.random() * 0.7 + i / 9 * 0.5, x, y, a + side * rng.uniform(0.5, 1.15), s * rng.uniform(0.095, 0.135)))
        jobs.append((1.3, x, y, a, s * 0.12))
        d.line(pts, fill=(92, 78, 66, 255), width=int(s * 0.007))
    jobs.sort()                                           # the ones below are darker
    for depth, x, y, a, size in jobs:
        leaf(d, x, y, a, size, 120 + 92 * min(1.0, depth) + rng.uniform(-14, 14), rng.uniform(-0.02, 0.10))
    return im.resize((CELL, CELL), Image.LANCZOS)


def fallen(rng):
    s = CELL * SS
    im = Image.new("RGBA", (s, s), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    for _ in range(95):
        r = s * 0.46 * math.sqrt(rng.random()) * rng.uniform(0.55, 1.0); t = rng.uniform(0, math.tau)
        leaf(d, s / 2 + r * math.cos(t), s / 2 + r * math.sin(t), rng.uniform(0, math.tau), s * rng.uniform(0.030, 0.046), rng.uniform(120, 215), rng.uniform(-0.02, 0.16))
    return im.resize((CELL, CELL), Image.LANCZOS)


def main(path):
    rng = random.Random(11)
    sheet = Image.new("RGBA", (CELL * 2, CELL * 2), (0, 0, 0, 0))
    for k in range(4):
        sheet.paste(twig(k, rng) if k < 3 else fallen(rng), (k % 2 * CELL, k // 2 * CELL))
    # what is not leaf gets the colour of the leaves next to it, so that no dark rim shows from afar
    solid = Image.new("RGB", sheet.size, (165, 160, 150)); near = sheet.filter(ImageFilter.GaussianBlur(6))
    solid.paste(near.convert("RGB"), mask=near.getchannel("A").point(lambda v: 0 if v < 40 else 255))
    solid.paste(sheet.convert("RGB"), mask=sheet.getchannel("A").point(lambda v: 255 if v > 200 else 0))
    solid.putalpha(sheet.getchannel("A")); solid.save(path)


main(sys.argv[1])
