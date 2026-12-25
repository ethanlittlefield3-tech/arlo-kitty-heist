"""The cracked place in the street where the Landlord comes down: crack.png and crack_normal.png,
and the same burnt, where its shells burst: scorch.png.

    python3 robots/landlord/models/src/crack.py
"""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
S = 1024                    # drawn at twice the size it is saved
rng = np.random.default_rng(7)
deep = Image.new("L", (S * 2, S * 2), 0)
pen = ImageDraw.Draw(deep)
C = S


def crack(x, y, way, length, wide):
    """Breaks in straight runs that keep their way: stone, not a root."""
    keep = way
    while length > 0 and wide > 0.8:
        step = rng.uniform(26, 90)
        way = keep + rng.uniform(-0.42, 0.42)
        nx, ny = x + np.cos(way) * step, y + np.sin(way) * step
        pen.line((x, y, nx, ny), fill=int(min(255, 120 + wide * 14)), width=max(1, int(wide)))
        if rng.random() < 0.2:
            crack(nx, ny, keep + rng.choice([-1, 1]) * rng.uniform(0.6, 1.2), length * 0.35, wide * 0.55)
        x, y, length, wide = nx, ny, length - step, wide * 0.90


for i in range(13):
    a = i / 13 * 2 * np.pi + rng.normal(0, 0.12)
    crack(C + np.cos(a) * 60, C + np.sin(a) * 60, a, rng.uniform(500, 900), rng.uniform(16, 26))
# Rings of broken pieces round the middle, never whole.
for far, wide in ((130, 15), (270, 13), (440, 10), (620, 6)):
    a = rng.uniform(0, 6)
    end = a + 2 * np.pi
    while a < end:
        b = a + rng.uniform(0.12, 0.3)
        if rng.random() < 0.8:
            r0, r1 = far * rng.uniform(0.9, 1.1), far * rng.uniform(0.9, 1.1)
            pen.line((C + np.cos(a) * r0, C + np.sin(a) * r0, C + np.cos(b) * r1, C + np.sin(b) * r1), fill=210, width=wide)
        a = b

line = np.asarray(deep.resize((S, S), Image.LANCZOS)).astype(np.float32) / 255
soft = np.asarray(deep.filter(ImageFilter.GaussianBlur(14)).resize((S, S), Image.LANCZOS)).astype(np.float32) / 255
yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
r = np.hypot(xx - S / 2, yy - S / 2) / (S / 2)
edge = np.clip((0.97 - r) / 0.25, 0, 1)
grain = np.asarray(Image.fromarray((rng.random((S // 8, S // 8)) * 255).astype(np.uint8)).resize((S, S), Image.BICUBIC)).astype(np.float32) / 255
pit = np.clip(0.34 - r, 0, 1) / 0.34                       # ground to powder in the middle
a = np.clip(line * 1.15 + soft * 0.55 + pit * (0.25 + 0.5 * grain), 0, 1) * edge
shade = np.where(line > 0.2, 0.05, 0.13 + 0.10 * grain)
rgb = np.stack([shade * 1.02, shade, shade * 0.98], -1)
Image.fromarray((np.dstack([rgb, a]) * 255).astype(np.uint8), "RGBA").save(os.path.join(OUT, "crack.png"))

# Soot: thick in the middle, thrown out in tongues.
way = np.arctan2(yy - S / 2, xx - S / 2)
tongue = sum(np.sin(way * k + rng.uniform(0, 6)) / (i + 2) for i, k in enumerate((5, 9, 14, 23, 37)))
soot = np.clip(1.05 - r * 1.35 + tongue * 0.16 * np.clip(r * 2, 0, 1) + (grain - 0.5) * 0.25, 0, 1) ** 1.4 * edge
both = np.clip(np.maximum(a, soot * 0.93), 0, 1)
dark = shade * (1 - soot * 0.8)
Image.fromarray((np.dstack([dark * 1.05, dark, dark * 0.95, both]) * 255).astype(np.uint8), "RGBA").save(os.path.join(OUT, "scorch.png"))

h = -(line * 0.7 + soft * 1.6 + pit * grain * 0.5) * edge
gy, gx = np.gradient(h * 9.0)
n = np.dstack([-gx, -gy, np.ones_like(gx)])
n /= np.linalg.norm(n, axis=2, keepdims=True)
n[..., 1] *= -1
Image.fromarray(((n * 0.5 + 0.5) * 255).astype(np.uint8), "RGB").save(os.path.join(OUT, "crack_normal.png"))
