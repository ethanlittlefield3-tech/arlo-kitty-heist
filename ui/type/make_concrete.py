"""Bakes ui/menu/concrete.webp (made by the effects thread for the title wall): one square of cast concrete that repeats without a seam.
R, G = the slope of the surface (a normal map's x and y), B = tone. The shader shuffles it for every panel.
Run: python3 ui/type/make_concrete.py   (needs numpy, scipy, pillow)"""
import numpy as np
from scipy import ndimage as nd
from PIL import Image
from pathlib import Path

N = 1024
rng = np.random.default_rng(41)
fy = np.fft.fftfreq(N)[:, None] * N
fx = np.fft.fftfreq(N)[None, :] * N

def noise(slope, low, high, ax=1.0, ay=1.0):
    """Noise that wraps round: random phases, a chosen fall-off, only the waves between low and high per side."""
    f = np.sqrt((fx * ax) ** 2 + (fy * ay) ** 2)
    amp = np.where((f >= low) & (f <= high), 1.0 / np.maximum(f, 1e-6) ** slope, 0.0)
    z = np.fft.ifft2(np.fft.fft2(rng.standard_normal((N, N))) * amp).real
    return z / z.std()

grain = noise(0.35, 60, 512)                       # sand
rough = noise(1.1, 6, 180)                         # the hand of the pour
cloud = noise(1.5, 1, 14)                          # tone blotches
ply = noise(1.15, 5, 150, ax=0.07, ay=1.0)          # faint wood grain of the formwork, lying down
run = noise(1.7, 1, 12, ax=1.0, ay=0.10)           # water marks, hanging down, broad

# air bubbles against the form: many small, few large
height = 0.11 * grain + 0.30 * rough + 0.05 * ply
pits = np.zeros((N, N))
yy, xx = np.mgrid[-14:15, -14:15]
for _ in range(1500):
    r = min(9.0, 0.9 / rng.random() ** 0.62)
    cx, cy = rng.integers(0, N, 2)
    sq = 1.0 + 0.5 * (rng.random() - 0.5)
    d = np.sqrt((xx * sq) ** 2 + (yy / sq) ** 2)
    hole = np.clip(1.0 - d / r, 0, 1) ** 0.6
    ys, xs = (cy + yy) % N, (cx + xx) % N
    pits[ys, xs] = np.maximum(pits[ys, xs], hole * min(1.0, 0.35 + r / 6))

# two hair cracks that wander and meet their own start
crack = np.zeros((N, N))
for sx, sy, amp in ((180, 0, 70), (720, 500, 46)):
    t = np.arange(4 * N) / (4 * N)
    w = np.zeros_like(t)
    for k in range(1, 60):
        w += amp / k ** 1.15 * np.sin(2 * np.pi * (k * t + rng.random()))
    ys = ((t * N + sy) % N).astype(int); xs = ((sx + w) % N).astype(int)
    keep = (np.sin(2 * np.pi * (t * 1.0 + rng.random())) > -0.35)
    crack[ys[keep], xs[keep]] = 1.0
crack = np.clip(nd.gaussian_filter(crack, 0.7, mode="wrap") * 2.4, 0, 1)

height = height - 3.4 * pits - 1.6 * crack
soft = nd.gaussian_filter(height, 0.8, mode="wrap")
gx = (np.roll(soft, -1, 1) - np.roll(soft, 1, 1)) * 0.5
gy = (np.roll(soft, -1, 0) - np.roll(soft, 1, 0)) * 0.5
k = 0.85
nx, ny = np.tanh(-gx * k), np.tanh(-gy * k)
tone = 0.5 + 0.055 * cloud + 0.030 * run + 0.012 * ply + 0.032 * grain + 0.036 * rough - 0.30 * pits ** 1.5 - 0.20 * crack
out = np.stack([nx * 0.5 + 0.5, ny * 0.5 + 0.5, np.clip(tone, 0, 1)], -1)
img = Image.fromarray(np.round(np.clip(out, 0, 1) * 255).astype(np.uint8), "RGB")
here = Path(__file__).resolve().parent.parent / "menu"
img.save(here / "concrete.webp", quality=90, method=6)
print((here / "concrete.webp").stat().st_size // 1024, "KB")
