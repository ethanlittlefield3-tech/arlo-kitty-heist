#!/usr/bin/env python3
"""Draws the two pictures the helmet's glass needs: smear.png (dust and wiped smears) and crack.png (four fractures).
Run from the project root: python3 ui/hud/make_glass.py"""
import math, random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = "ui/hud/"

def noise(w, h, cell, rng):
    gw, gh = max(2, w // cell + 2), max(2, h // cell + 2)
    g = (rng.random((gh, gw)) * 255).astype(np.uint8)
    im = Image.fromarray(g).resize((gw * cell, gh * cell), Image.BICUBIC).crop((0, 0, w, h))
    return np.asarray(im, np.float32) / 255.0

def smear(w=1024, h=576, seed=7):
    """R: dust specks, G: wiped smears, B: a soft film that is thicker toward the edges."""
    rng = np.random.default_rng(seed)
    random.seed(seed)
    S = 2
    im = Image.new("L", (w * S, h * S), 0)
    d = ImageDraw.Draw(im)
    for _ in range(1500):
        x, y = random.random() * w * S, random.random() * h * S
        # more dust toward the rim, where nobody wipes
        ex = abs(x / (w * S) - 0.5) * 2; ey = abs(y / (h * S) - 0.5) * 2
        if random.random() > 0.18 + 0.82 * max(ex, ey) ** 2.2:
            continue
        r = abs(random.gauss(0, 0.9)) + 0.5
        v = int(60 + 195 * random.random() ** 2)
        d.ellipse((x - r * S, y - r * S, x + r * S, y + r * S), fill=v)
    for _ in range(26):      # fibres, never in the middle of the view
        x, y = random.random() * w * S, random.random() * h * S
        if math.hypot((x / (w * S) - 0.5) * 1.78, y / (h * S) - 0.5) < 0.42:
            continue
        a = random.random() * math.tau
        pts = [(x, y)]
        for _ in range(9):
            a += random.gauss(0, 0.35)
            x += math.cos(a) * 5 * S; y += math.sin(a) * 5 * S
            pts.append((x, y))
        d.line(pts, fill=random.randint(50, 120), width=S)
    specks = np.asarray(im.resize((w, h), Image.LANCZOS), np.float32) / 255.0
    # smears: long wiped arcs, as a glove leaves them
    im = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(im)
    for _ in range(9):
        cx, cy = random.uniform(-0.1, 1.1) * w, random.uniform(0.9, 2.0) * h
        r0 = random.uniform(0.6, 1.7) * h
        a0 = random.uniform(200, 300); a1 = a0 + random.uniform(16, 46)
        for k in range(26):
            r = r0 + k * 2.4 + random.uniform(-1, 1)
            v = int(random.uniform(10, 95) * math.sin(math.pi * (k + 0.5) / 26))
            d.arc((cx - r, cy - r, cx + r, cy + r), a0 + random.uniform(-2, 2), a1 + random.uniform(-3, 3), fill=v, width=2)
    sm = np.asarray(im.filter(ImageFilter.GaussianBlur(1.2)), np.float32) / 255.0
    sm *= 0.35 + 0.9 * noise(w, h, 64, rng)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    ex = np.abs(xx / w - 0.5) * 2; ey = np.abs(yy / h - 0.5) * 2
    edge = np.clip(np.maximum(ex, ey) ** 3, 0, 1)
    film = edge * (0.35 + 0.65 * noise(w, h, 48, rng)) * 0.8 + 0.12 * noise(w, h, 128, rng)
    out = np.stack([specks, np.clip(sm, 0, 1), np.clip(film, 0, 1)], -1)
    Image.fromarray((out * 255).astype(np.uint8)).save(OUT + "smear.png")

def fracture(n, seed):
    """One impact on a hard visor: R the lines, G when each bit appears (0 middle, 1 tips), B the tint of each shard.
    Long, nearly straight cracks that fork at a narrow angle; rings only close to the impact."""
    random.seed(seed)
    S = 3; N = n * S; c = N / 2
    line = Image.new("L", (N, N), 0); grow = Image.new("L", (N, N), 255)
    dl, dg = ImageDraw.Draw(line), ImageDraw.Draw(grow)
    order = []; spokes = []

    def run(x, y, a, length, strong, depth):
        """One crack: a few long straight pieces, each a little off the last."""
        gone = 0.0; pts = [(x, y)]
        while gone < length:
            step = random.uniform(0.10, 0.26) * c
            step = min(step, length - gone + 1)
            nx, ny = x + math.cos(a) * step, y + math.sin(a) * step
            g0, g1 = math.dist((x, y), (c, c)) / c, math.dist((nx, ny), (c, c)) / c
            if g1 > 0.97:
                break
            k = 6                                     # thinner as it goes
            for i in range(k):
                p = (x + (nx - x) * i / k, y + (ny - y) * i / k); q = (x + (nx - x) * (i + 1) / k, y + (ny - y) * (i + 1) / k)
                g = g0 + (g1 - g0) * (i + 1) / k
                order.append((g, p, q, strong * (1.0 - 0.72 * g)))
            gone += step; x, y = nx, ny; pts.append((x, y))
            if depth < 2 and random.random() < (0.55 if depth == 0 else 0.3):
                run(x, y, a + random.choice((-1, 1)) * random.uniform(0.28, 0.62), (length - gone) * random.uniform(0.35, 0.9), strong * 0.62, depth + 1)
            a += random.gauss(0, 0.10)
        return pts

    count = random.randint(6, 9)
    base = random.random() * math.tau
    for i in range(count):
        a = base + i * math.tau / count + random.gauss(0, 0.22)
        spokes.append((a % math.tau, run(c, c, a, random.uniform(0.30, 0.98) * c, random.uniform(0.7, 1.0), 0)))
    for _ in range(random.randint(9, 14)):            # short ones round the impact
        a = random.random() * math.tau
        run(c, c, a, random.uniform(0.04, 0.12) * c, 0.7, 2)
    # rings close to the impact: pieces that run from one long crack to the next and nowhere else
    def on(pts, r):
        for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
            d0, d1 = math.dist((x0, y0), (c, c)), math.dist((x1, y1), (c, c))
            if d0 <= r <= d1:
                k = (r - d0) / max(d1 - d0, 1e-6)
                return x0 + (x1 - x0) * k, y0 + (y1 - y0) * k
    ordered = [s[1] for s in sorted(spokes, key=lambda s: s[0])]
    for ring, often in ((0.055, 0.9), (0.115, 0.75), (0.20, 0.45), (0.33, 0.16)):
        for i in range(count):
            if random.random() > often:
                continue
            p = on(ordered[i], ring * c * random.uniform(0.86, 1.16)); q = on(ordered[(i + 1) % count], ring * c * random.uniform(0.86, 1.16))
            if p and q:
                order.append((ring * 1.25, p, q, 0.62 - ring))
    for g, p, q, v in sorted(order, key=lambda o: -o[0]):
        dg.line((p, q), fill=int(np.clip(g, 0, 1) * 250), width=8 * S)
    for g, p, q, v in sorted(order, key=lambda o: o[3]):
        dl.line((p, q), fill=int(255 * np.clip(v, 0, 1)), width=max(2, int(round(S * (0.75 + 1.15 * v * (1 - g) ** 2)))))
    for k in range(20):                               # crushed middle
        a = random.random() * math.tau; r = random.random() ** 2 * 9 * S
        x, y = c + math.cos(a) * r, c + math.sin(a) * r
        z = random.uniform(0.6, 1.7) * S
        dl.polygon([(x + math.cos(b) * z, y + math.sin(b) * z) for b in (random.random() * 2, 2 + random.random() * 2, 4 + random.random() * 2)], fill=random.randint(110, 255))
        dg.ellipse((x - 5 * S, y - 5 * S, x + 5 * S, y + 5 * S), fill=2)
    ln = line.resize((n, n), Image.LANCZOS); gr = grow.resize((n, n), Image.BILINEAR)
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
    ang = np.arctan2(yy - n / 2, xx - n / 2) % math.tau; rad = np.hypot(yy - n / 2, xx - n / 2) / (n / 2)
    angs = np.array(sorted(s[0] for s in spokes), np.float32)
    k = np.searchsorted(angs, ang) % count + (rad > 0.14) * 17
    tint = np.random.default_rng(seed).random(4096)[k.astype(int)] * np.clip(0.95 - rad * 1.7, 0, 1)
    return np.stack([np.asarray(ln), np.asarray(gr), (tint * 255).astype(np.uint8)], -1)

def cracks(n=512):
    sheet = np.concatenate([np.concatenate([fracture(n, 5), fracture(n, 12)], 1),
                            np.concatenate([fracture(n, 28), fracture(n, 47)], 1)], 0)
    Image.fromarray(sheet).save(OUT + "crack.png")

smear(); cracks()
