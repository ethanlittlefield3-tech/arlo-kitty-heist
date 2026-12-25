"""What the ground and the roofs went through before the evening: rain, sun and trucks. 260 x 260 m from
above, north up. ground_kind: R damp (how long the houses have kept the sun off it), G how low it lies
(over one half: a puddle), B mud and dust, A how high the topmost thing stands there, 80 m = 1: only that
got wet. city/shaders/wet.gdshaderinc reads it.
    tools/godot/godot --headless --path . res://tests/look/views.tscn -- --boxes=/tmp/boxes.json
    python3 city/make/wet.py /tmp/boxes.json city/textures"""
import json, math, re, sys, os
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter, distance_transform_edt
from scipy.spatial import ConvexHull

BOXES, OUT = sys.argv[1], sys.argv[2]
W, N = 260.0, 2048                      # worked out at 13 cm, written at 25
S = N / W
c = (np.arange(N) + 0.5) / S - W / 2
X, Z = np.meshgrid(c, c)
here = os.path.dirname(os.path.abspath(__file__))

def noise(seed, lo, hi, beta=1.0):
    """Waves between lo and hi metres long. About -1..1."""
    r = np.random.default_rng(seed)
    f = np.hypot(np.fft.fftfreq(N)[:, None] * N, np.fft.rfftfreq(N)[None, :] * N) / W
    a = np.where((f >= 1 / hi) & (f <= 1 / lo), np.maximum(f, 1e-6) ** -beta, 0.0)
    n = np.fft.irfft2(a * np.exp(2j * np.pi * r.random(a.shape)) * r.rayleigh(1, a.shape), s=(N, N))
    return n / n.std() / 2.5
def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)

# ---------------------------------------------------------------- the houses: what they keep off the ground
plans = json.load(open(BOXES))
rows = np.array([b for k, v in plans.items() for b in v])
moves = np.array([k == 'crane' for k, v in plans.items() for b in v])
print({k: len(v) for k, v in plans.items()})
at, axes, half = rows[:, :3], rows[:, 3:12].reshape(-1, 3, 3), rows[:, 12:] / 2
corner = np.array([[x, y, z] for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)], float)
pts = at[:, None, :] + np.einsum('kj,nj,nji->nki', corner, half, axes)            # box, corner, xyz
def cast(which, way):
    """Everything in `which`, thrown onto the ground along `way`."""
    im = Image.new('L', (N, N), 0); d = ImageDraw.Draw(im)
    p = pts[which] - way * (pts[which][:, :, 1:2] / way[1])
    p = (p[:, :, [0, 2]] + W / 2) * S
    for q in p:
        if q[:, 0].max() < 0 or q[:, 1].max() < 0 or q[:, 0].min() > N or q[:, 1].min() > N: continue
        try: h = q[ConvexHull(q).vertices]
        except Exception: continue
        d.polygon([tuple(v) for v in h], fill=255)
    return np.asarray(im, np.float32) / 255
top, foot = pts[:, :, 1].max(1), pts[:, :, 1].min(1)
wide = np.sort(pts.max(1)[:, [0, 2]] - pts.min(1)[:, [0, 2]], axis=1)[:, 0]
keeps = (top > 2.4) & (wide > 0.9) & ~moves
roof = gaussian_filter(cast(keeps, np.array([0.0, 1.0, 0.0])), 0.45 * S)          # rain blows in a little
im = Image.new('L', (N // 2, N // 2), 0); d = ImageDraw.Draw(im)                   # the lie of everything, lowest first
for i in np.argsort(top):
    if not keeps[i]: continue
    q = (pts[i][:, [0, 2]] + W / 2) * S / 2
    try: d.polygon([tuple(v) for v in q[ConvexHull(q).vertices]], fill=int(round(min(top[i], 80) / 80 * 255)))
    except Exception: pass
height = np.asarray(im)
stands = cast(foot < 0.3, np.array([0.0, 1.0, 0.0]))
sunny = np.zeros((N, N), np.float32)
for hour, (turn, up, much) in enumerate([(149.6, 21.7, 0.8), (137, 31, 1.0), (122, 38, 1.0), (106, 43, 0.8), (90, 45, 0.5)]):
    t, u = math.radians(turn), math.radians(up)
    way = np.array([math.cos(t) * math.cos(u), math.sin(u), math.sin(t) * math.cos(u)])
    sunny += much * (1 - gaussian_filter(cast(top > 0.5, way), 0.5 * S))
sunny /= 4.1

# ---------------------------------------------------------------- the lie of the land
pads = [tuple(float(v) for v in m) for m in re.findall(r'^\t\[(-?[\d.]+), (-?[\d.]+), (-?[\d.]+), (-?[\d.]+), [\d.]+, &"paving"',
    open(os.path.join(here, '../street/ground.gd')).read(), re.M)]
lots = [tuple(float(v) for v in m[:4]) + (m[4],) for m in re.findall(r'^\t\[(-?[\d.]+), (-?[\d.]+), (-?[\d.]+), (-?[\d.]+), &"(\w+)"',
    open(os.path.join(here, '../street/ground.gd')).read(), re.M)]
print(len(pads), 'pavements', len(lots), 'lots')
pad = np.zeros((N, N), bool)
for x, z, w, d in pads: pad |= (X > x) & (X < x + w) & (Z > z) & (Z < z + d)
off_kerb = distance_transform_edt(~pad) / S                                       # metres from the kerb, on the street
on_kerb = distance_transform_edt(pad) / S
low = 0.34 * noise(31, 3.2, 30, 1.5) + 0.05 * noise(32, 0.6, 3.0, 0.8)
street = ~pad
gutter = np.exp(-(off_kerb / 0.55) ** 2) * smooth(-0.5, 0.9, noise(33, 6, 40, 1.0))
low += np.where(street, 0.34 * gutter - 0.06 * smooth(2.0, 6.0, off_kerb), 0.0)
low += np.where(pad, 0.02 - 0.30 * np.exp(-(on_kerb / 0.7) ** 2), 0.0)
def pool(x, z, rx, rz, turn=0.0, much=0.5):
    """A place where water always stood: these are for the picture."""
    global low
    t = math.radians(turn); dx, dz = X - x, Z - z
    u, v = (dx * math.cos(t) + dz * math.sin(t)) / rx, (-dx * math.sin(t) + dz * math.cos(t)) / rz
    low = np.maximum(low, 0.62 * np.exp(-(u * u + v * v) * 0.8) + 0.12 * noise(41, 1.2, 8, 1.2) - 0.12)
# Foundry Square: the station, the crane and the water tower in it, from wherever one walks in
for q in [(6, 2, 4.4, 2.2, 12), (-13, 9, 3.2, 2.0, -20), (-4, 34, 4.0, 2.4, 25), (13, 26, 3.0, 2.0, 70), (-22, 27, 3.4, 2.0, 10), (22, 8, 3.0, 1.8, -35), (4, 50, 3.6, 2.0, 5), (-17, 47, 3.0, 2.2, 40)]: pool(*q)
# the streets: at the corners, where the drains gave up
for q in [(66, -50, 7.0, 3.0, 8), (-44, -72, 4.5, 2.4, 80), (-37, 4, 1.6, 5.0, 0), (36.5, 12, 1.5, 6.0, 0), (47, 48, 3.2, 2.2, 30), (-10, 72, 6.0, 2.2, -6), (-46, 61, 3.4, 2.0, 40), (40, -52, 3.5, 2.0, 15), (0, -62, 5.0, 1.6, 0), (96, -47, 5.0, 1.5, 0), (-90, -47, 6.0, 1.6, 0), (62, 77, 5.0, 1.6, 0)]: pool(*q)
low = 0.24 + low + 0.05 * ((X > -33) & (X < 33) & (Z > -14) & (Z < 58))
flat = 0.20 + 0.36 * noise(35, 2.6, 22, 1.5) + 0.05 * noise(36, 0.6, 3.0, 0.8)       # a roof: it only has to be a little uneven
low = np.where(roof > 0.5, flat, low * (1 - 0.6 * roof))

# ---------------------------------------------------------------- mud and dust
mud = np.zeros((N, N))
lot9 = next(l for l in lots if l[4] == 'dirt' and l[0] == -101.5)
def beside(r, reach):
    dx = np.maximum(np.maximum(r[0] - X, X - r[0] - r[2]), 0); dz = np.maximum(np.maximum(r[1] - Z, Z - r[1] - r[3]), 0)
    return np.exp(-np.hypot(dx, dz) / reach)
mud += 0.75 * beside(lot9, 3.5) + 0.45 * beside((-30.5, -117.5, 61, 48.5), 3.0) + 0.35 * beside((-118, -34, 60, 36), 1.5)
im = Image.new('L', (N, N), 0); d = ImageDraw.Draw(im)
def tracks(line, wide=1.05, much=200):
    """A truck's two double tyres along a line of points."""
    p = np.array(line, float); t = np.linspace(0, 1, 80); k = np.linspace(0, 1, len(p))
    q = np.stack([gaussian_filter(np.interp(t, k, p[:, i]), 5, mode='nearest') for i in (0, 1)], 1)
    n = np.gradient(q, axis=0); n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-9; n = np.stack([-n[:, 1], n[:, 0]], 1)
    for side in (-1, 1):
        for i in range(len(q) - 1):
            fade = 1 - 0.75 * i / len(q)
            a, b = (q[i] + n[i] * wide * side + W / 2) * S, (q[i + 1] + n[i + 1] * wide * side + W / 2) * S
            d.line([tuple(a), tuple(b)], fill=int(much * fade), width=max(2, round(0.55 * S)))
tracks([(-78, 44), (-78, 56), (-76, 63), (-66, 66.5), (-40, 67), (-10, 67)])
tracks([(-79, 44), (-79, 58), (-82, 66), (-92, 72), (-118, 72.5)], much=150)
tracks([(-85, 14), (-85, 4), (-80, -4)], much=170)
tracks([(-56, 30), (-50, 29), (-46, 22), (-46.5, 0), (-46.5, -26)], much=150)
tracks([(-20, -72), (-20, -64), (-14, -58.5), (6, -58), (34, -58)], much=130)
tr = gaussian_filter(np.asarray(im, np.float32) / 255, 0.10 * S)
mud += tr * (0.75 + 0.5 * noise(51, 0.4, 5, 0.6))
walls = np.exp(-distance_transform_edt(stands < 0.5) / S / 0.35)                  # what blows up against a wall
mud += 0.45 * walls * smooth(-0.6, 0.8, noise(52, 1.0, 9, 0.8))
mud += 0.35 * np.where(street, np.exp(-(off_kerb / 0.45) ** 2), 0) * smooth(-0.2, 0.9, noise(53, 2.0, 16, 0.9))
mud *= 0.75 + 0.45 * noise(54, 0.6, 7, 0.7)

damp = np.where(roof > 0.5, 0.12, 1 - smooth(0.05, 0.62, sunny))
damp = np.clip(damp * (0.86 + 0.34 * noise(61, 1.5, 18, 1.0)), 0, 1)
pic = np.stack([damp, np.clip(low, 0, 1), np.clip(mud, 0, 1)], -1)
pic = pic.reshape(N // 2, 2, N // 2, 2, 3).mean((1, 3))
pic = np.dstack([(pic * 255 + 0.5).astype(np.uint8), height])
Image.fromarray(pic, 'RGBA').save(os.path.join(OUT, 'ground_kind.png'))
open_ = roof < 0.3
inside = (abs(X) < 118) & (abs(Z) < 118) & open_
sq = (X > -33) & (X < 33) & (Z > -14) & (Z < 58)
print('water: %.1f%% of the square, %.1f%% of the streets, %.1f%% of the other pavements' % tuple(100 * (low[m] > 0.5).mean() for m in (sq & inside, street & inside, pad & ~sq & inside)))
Image.fromarray((np.clip(np.stack([1 - damp * 0.5 - 0.5 * roof, 1 - 0.7 * (low > 0.5) - 0.5 * roof - 0.2 * mud, 1 - 0.0 * damp - 0.6 * mud - 0.5 * roof], -1), 0, 1) * 255).astype(np.uint8)).resize((1200, 1200)).save('/tmp/wet.jpg')
