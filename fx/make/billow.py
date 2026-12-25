"""The inside of the big clouds (fx/shaders/bank.gdshader): a cube of noise that repeats, 64 on a side.
Red: big round billows. Green: small ones. The 64 slices lie in one picture, 8 x 8.

    python3 fx/make/billow.py fx/tex/billow.png
"""
import sys
import numpy as np
from PIL import Image

N = 64
rng = np.random.default_rng(7)


def cells(f):
    """Round heads that touch: 1 in the middle of each, 0 where three meet. f of them along a side, all the way round."""
    pts = rng.random((f, f, f, 3)).astype(np.float32)
    g = (np.arange(N, dtype=np.float32) + 0.5) / N * f
    z, y, x = np.meshgrid(g, g, g, indexing="ij")
    cz, cy, cx = np.floor(z).astype(int), np.floor(y).astype(int), np.floor(x).astype(int)
    best = np.full((N, N, N), 9.0, np.float32)
    for dz in (-1, 0, 1):
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                p = pts[(cz + dz) % f, (cy + dy) % f, (cx + dx) % f]
                d = (cz + dz + p[..., 0] - z) ** 2 + (cy + dy + p[..., 1] - y) ** 2 + (cx + dx + p[..., 2] - x) ** 2
                best = np.minimum(best, d)
    return np.clip(1.0 - best, 0.0, 1.0)


def soft(f):
    """Plain soft noise that repeats, about -1 to 1."""
    grid = rng.normal(size=(f, f, f, 3)).astype(np.float32)
    grid /= np.linalg.norm(grid, axis=-1, keepdims=True)
    g = (np.arange(N, dtype=np.float32) + 0.5) / N * f
    z, y, x = np.meshgrid(g, g, g, indexing="ij")
    iz, iy, ix = np.floor(z).astype(int), np.floor(y).astype(int), np.floor(x).astype(int)
    fz, fy, fx = z - iz, y - iy, x - ix
    s = lambda t: t * t * t * (t * (t * 6 - 15) + 10)
    out = np.zeros((N, N, N), np.float32)
    for dz in (0, 1):
        for dy in (0, 1):
            for dx in (0, 1):
                v = grid[(iz + dz) % f, (iy + dy) % f, (ix + dx) % f]
                dot = v[..., 0] * (fz - dz) + v[..., 1] * (fy - dy) + v[..., 2] * (fx - dx)
                w = (s(fz) if dz else 1 - s(fz)) * (s(fy) if dy else 1 - s(fy)) * (s(fx) if dx else 1 - s(fx))
                out += dot * w
    return out * 1.6


def even(a):
    """Spread over 0 to 1, a few of the lowest and highest cut off."""
    lo, hi = np.percentile(a, [1.0, 99.0])
    return np.clip((a - lo) / (hi - lo), 0.0, 1.0)


big = even(0.62 * cells(3) + 0.26 * cells(6) + 0.12 * cells(12) + 0.22 * soft(3))
small = even(0.66 * cells(6) + 0.34 * cells(12) + 0.18 * soft(6))
out = np.zeros((N * 8, N * 8, 3), np.uint8)
for i in range(N):
    y, x = i // 8 * N, i % 8 * N
    out[y:y + N, x:x + N, 0] = np.round(big[i] * 255)
    out[y:y + N, x:x + N, 1] = np.round(small[i] * 255)
Image.fromarray(out).save(sys.argv[1])
