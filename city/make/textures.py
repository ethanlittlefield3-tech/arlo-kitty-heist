"""Makes every surface of the city: a 4 x 7 sheet of tileable textures, 2048 pixels each.
arch_alb: color (sRGB). arch_nrm: normal x, y. arch_orm: shade in cracks (AO), roughness, bare-metal/edge mask.
Some are drawn here from nothing, some begin as photographs (photos.py, which says where to put them).
    PACKS=/tmp/packs python3 textures.py <folder> [names,of,layers]
With names it writes only those, one picture each, to look at. The numbers of the layers are a promise
to every mesh in the game: new ones go to the end."""
import numpy as np, sys, os
from PIL import Image
from scipy.ndimage import gaussian_filter
from concurrent.futures import ProcessPoolExecutor
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import photos as P
N = int(os.environ.get('N', 2048))
PX = N / 1024                 # sizes given in pixels were chosen on a 1024 sheet
OUT = sys.argv[1]
ONLY = sys.argv[2].split(',') if len(sys.argv) > 2 else None

def rng(s): return np.random.default_rng(s)
FX = np.fft.fftfreq(N)[:, None] * N
FY = np.fft.rfftfreq(N)[None, :] * N
def noise(seed, lo, hi, beta=1.0, ax=1.0, ay=1.0):
    """Tileable noise with waves between lo and hi per tile; ax, ay stretch it. About -1..1."""
    r = rng(seed)
    if hi >= 400: hi *= PX
    f = np.sqrt((FX * ay) ** 2 + (FY * ax) ** 2)
    a = np.where((f >= lo) & (f <= hi), np.maximum(f, 1e-3) ** -beta, 0.0)
    a = a * np.clip((f - lo * 0.7) / (lo * 0.6 + 1e-6), 0, 1)
    n = np.fft.irfft2(a * np.exp(2j * np.pi * r.random(a.shape)) * r.rayleigh(1, a.shape), s=(N, N))
    return (n / (n.std() + 1e-9) / 2.5).astype(np.float32)
def grid(tile):
    c = (np.arange(N) + 0.5) / N * tile
    return np.meshgrid(c, c)          # x (right), y (down), metres
def h2(i, j, s=0):
    """A steady random number for each cell."""
    v = np.sin(i * 127.1 + j * 311.7 + s * 74.7) * 43758.5453
    return v - np.floor(v)
def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def blur(a, s): return gaussian_filter(a, s * PX, mode='wrap')
def dots(seed, n, rmin, rmax, tile, power=2.0):
    """Round pits: 1 in the middle, 0 outside; wraps round."""
    r = rng(seed); out = np.zeros((N, N), np.float32); px = N / tile
    for _ in range(n):
        x, y = r.random(2) * N; R = (rmin + (rmax - rmin) * r.random() ** 3) * px
        k = int(np.ceil(R)) + 1
        xs = np.arange(int(x) - k, int(x) + k + 1); ys = np.arange(int(y) - k, int(y) + k + 1)
        d = np.hypot(xs[None, :] + .5 - x, ys[:, None] + .5 - y) / R
        v = np.clip(1 - d ** power, 0, 1)
        ix = np.ix_(ys % N, xs % N); out[ix] = np.maximum(out[ix], v)
    return out
def cells(tile, n, seed, jitter=0.9):
    """Nearest and second nearest point of a scattered grid (n x n per tile): distance 1, distance 2, id."""
    X, Y = grid(n)
    ci, cj = np.floor(X), np.floor(Y)
    d1 = np.full((N, N), 9.0); d2 = np.full((N, N), 9.0); idn = np.zeros((N, N))
    for a in (-1, 0, 1):
        for b in (-1, 0, 1):
            i, j = (ci + a) % n, (cj + b) % n
            px = ci + a + 0.5 + (h2(i, j, seed) - .5) * jitter; py = cj + b + 0.5 + (h2(i, j, seed + 1) - .5) * jitter
            d = np.hypot(X - px, Y - py); idv = h2(i, j, seed + 2)
            near = d < d1
            d2 = np.where(near, d1, np.minimum(d2, d)); idn = np.where(near, idv, idn); d1 = np.where(near, d, d1)
    return d1, d2, idn
def line(x, period, half, soft):
    """1 on lines each `period` metres, `half` wide, fading over `soft`."""
    d = np.abs((x + period / 2) % period - period / 2); return 1 - smooth(half, half + soft, d)
def mix(a, b, t): return a + (b - a) * (t[..., None] if np.ndim(a) == 3 or np.ndim(b) == 3 or np.ndim(a) == 1 else t)
def col(r, g, b): return np.array([r, g, b], np.float32)
def full(c): return np.broadcast_to(np.asarray(c, np.float32), (N, N, 3)).copy()
def finish(alb, height, rough, tile, mask=None, strength=1.0, ao_r=(6, 24), ao_k=1.0):
    """height in metres -> normal, shade in the cracks."""
    px = tile / N; height = height.astype(np.float32)
    gx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) / (2 * px) * strength
    gy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) / (2 * px) * strength
    l = np.sqrt(gx * gx + gy * gy + 1)
    nx, ny = -gx / l, gy / l                       # y up in the picture = green up (Godot, OpenGL)
    ao = np.ones_like(height)
    for r in ao_r:
        ao -= np.clip((blur(height, r) - height) / (r * PX * px) * 1.1 * ao_k, 0, 0.45)
    if mask is None: mask = np.zeros_like(height)
    return np.clip(alb, 0, 1), np.stack([nx * .5 + .5, ny * .5 + .5], -1), np.stack([np.clip(ao, 0.15, 1), np.clip(rough, 0.03, 1), np.clip(mask, 0, 1)], -1)

def concrete(seed=1, base=(0.625, 0.628, 0.622)):
    T = 4.8; X, Y = grid(T); pw, ph = 2.4, 1.2
    i, j = np.floor(X / pw), np.floor(Y / ph)
    lum = 0.055 * noise(seed, 1, 9, 1.1) + 0.03 * noise(seed + 1, 8, 60, 1.0) + 0.018 * noise(seed + 2, 60, 500, .4)
    lum += (h2(i, j, seed) - .5) * 0.055
    streak = noise(seed + 3, 3, 200, 1.0, ax=1.0, ay=14.0); lum += np.minimum(streak, 0) * 0.05
    pits = dots(seed + 4, 1500, .0025, .012, T); seam = np.maximum(line(X, pw, .004, .006), line(Y, ph, .004, .006))
    tx, ty = X % pw, Y % ph
    tie = np.zeros_like(X); ring = np.zeros_like(X)
    for ax in (.45, 1.95):
        for ay in (.3, .9):
            d = np.hypot(tx - ax, ty - ay); tie = np.maximum(tie, 1 - smooth(.026, .034, d)); ring = np.maximum(ring, (1 - smooth(.034, .055, d)))
    hgt = 0.0012 * noise(seed + 5, 2, 20, 1) + 0.0005 * noise(seed + 6, 40, 400, .6) + (h2(i, j, seed + 9) - .5) * .003
    hgt = blur(hgt, .8) - seam * .006 - tie * .02 - pits * .005
    lum -= pits * .10 + seam * .11 + tie * .20 + ring * .03
    drip = blur(tie, 1); drip = np.zeros_like(drip) + sum(np.roll(drip, int(k * PX), 0) * (1 - k / 90) for k in range(4, 90, 4)) / 22; lum -= drip * .22
    alb = full(base) * (1 + lum[..., None] * 1.25); alb += (noise(seed + 7, 1, 5, 1)[..., None] * col(.006, .002, -.005))
    return finish(alb, hgt, .80 + .08 * noise(seed + 8, 4, 80, .8) + pits * .1, T)
def board(seed=11):
    T = 2.4; X, Y = grid(T); w = .15; i = np.floor(X / w); u = (X % w) / w
    off = (h2(i, 3, seed) - .5); tone = (h2(i, 9, seed) - .5)
    grain = noise(seed + 1, 8, 420, .75, ax=1.0, ay=26.0); knots = dots(seed + 2, 26, .012, .03, T, 1.4)
    shift = (h2(i, 5, seed) * T)
    rows = ((Y + shift) % T); joint = 1 - smooth(.004, .009, np.abs(rows - 1.1))
    edge = 1 - smooth(0.0, .07, np.minimum(u, 1 - u)); fin = (1 - smooth(.0, .035, np.minimum(u, 1 - u))) * (h2(i, 7, seed) > .45)
    hgt = off * .0045 + grain * .0006 + knots * .0008 - edge * .0016 + fin * .0022 - joint * .003
    lum = tone * .035 + grain * .016 + .055 * noise(seed + 3, 1, 8, 1) - knots * .02 - joint * .05 - edge * .025
    lum += np.minimum(noise(seed + 4, 2, 120, 1, ax=1.0, ay=12.0), 0) * .05
    pits = dots(seed + 6, 700, .002, .008, T); lum -= pits * .10; hgt -= pits * .003
    return finish(full((.575, .585, .590)) * (1 + 1.2 * lum[..., None]), hgt, .86 + .05 * grain, T, ao_k=.8)
def plaster(seed=21):
    T = 2.0
    n = noise(seed, 30, 420, .55); b = noise(seed + 1, 1, 9, 1.1); tro = noise(seed + 2, 6, 60, 1.2, ax=1, ay=2.4)
    lum = .02 * b + .012 * n; scuff = np.clip(noise(seed + 3, 4, 200, .8, ax=5, ay=1) - .75, 0, 1)
    return finish(full((.80, .785, .76)) * (1 + lum[..., None] - .12 * scuff[..., None]), .0004 * n + .0010 * tro, .88 + .04 * n, T, ao_k=.4)
def brick(seed=31):
    T = 2.4; bw, bh = .30, .10; X, Y = grid(T); r = np.floor(Y / bh); xs = X + (r % 2) * bw / 2
    c = np.floor(xs / bw) % round(T / bw); u, v = (xs % bw), (Y % bh)
    wob = .0022 * noise(seed, 20, 200, .8)
    d = np.minimum(np.minimum(u, bw - u), np.minimum(v, bh - v)) + wob; m = 1 - smooth(.0045, .0085, d); rnd = 1 - smooth(.004, .018, d)
    a, b2, c3 = h2(c, r, seed), h2(c, r, seed + 1), h2(c, r, seed + 2)
    g = noise(seed + 1, 40, 450, .5); lo = noise(seed + 2, 1, 8, 1)
    pal = np.stack([.50 + .11 * (a - .5) - .10 * (b2 > .86), .268 + .075 * (a - .5) - .075 * (b2 > .86), .195 + .05 * (a - .5) + .03 * (c3 - .5) - .04 * (b2 > .86)], -1)
    pal = pal * (1 + (.09 * g + .06 * lo)[..., None])
    chips = dots(seed + 3, 420, .004, .016, T); pal = pal * (1 - .18 * chips[..., None])
    mort = full((.60, .565, .51)) * (1 + (.07 * g + .05 * lo)[..., None]); sett = (h2(c, r, seed + 4) - .5) * .004
    hgt = (1 - m) * (.008 + sett + .0009 * g) - rnd * .003 * (1 - m) - chips * .004 * (1 - m) + m * .0006 * g
    return finish(mix(pal, mort, m), hgt, .84 + .05 * g + .05 * m, T, ao_k=.8)
def stone(seed=41):
    T = 2.4; bw, bh = 1.2, .60; X, Y = grid(T); r = np.floor(Y / bh); xs = X + (r % 2) * bw / 2; c = np.floor(xs / bw) % 2
    u, v = xs % bw, Y % bh; d = np.minimum(np.minimum(u, bw - u), np.minimum(v, bh - v)); m = 1 - smooth(.005, .011, d); rnd = 1 - smooth(.006, .03, d)
    g = noise(seed, 30, 420, .55); lo = noise(seed + 1, 1, 10, 1.1); vein = np.abs(noise(seed + 2, 2, 30, 1.3, ax=1, ay=3.0)); pores = dots(seed + 3, 1100, .002, .009, T)
    lum = (h2(c, r, seed) - .5) * .09 + .04 * lo + .022 * g - pores * .12 - .03 * smooth(0, .12, .12 - vein)
    hgt = (1 - m) * .009 - rnd * .004 + .0006 * g - pores * .003 + .0012 * noise(seed + 4, 3, 30, 1)
    return finish(mix(full((.735, .672, .575)) * (1 + 1.1 * lum[..., None]), full((.50, .46, .40)), m), hgt, .78 + .06 * g, T, ao_k=.8)
def metal(seed=51):
    T = 2.0; g = noise(seed, 60, 500, .3); lo = noise(seed + 1, 1, 10, 1); peel = noise(seed + 2, 50, 160, .6)
    scr = np.zeros((N, N), np.float32); r = rng(seed + 3)
    for _ in range(70):
        x, y, a, l = r.random() * N, r.random() * N, r.normal(0, .5), PX * (20 + 150 * r.random() ** 2)
        t = np.arange(int(l)); xs = (x + t * np.cos(a)).astype(int) % N; ys = (y + t * np.sin(a)).astype(int) % N; scr[ys, xs] = .35 + .65 * r.random()
    chip = np.clip(noise(seed + 4, 6, 90, .7) - .93, 0, .12) / .12
    lum = .028 * lo + .008 * g - scr * .05
    alb = mix(full((.80, .80, .80)) * (1 + lum[..., None]), full((.33, .30, .27)), chip * .85)
    return finish(alb, .00022 * peel - scr * .0003 - chip * .0008, .46 + .07 * lo + .20 * chip + .1 * scr, T, mask=chip * .75, ao_k=.4)
def steel(seed=61):
    T = 1.5; br = noise(seed, 10, 500, .35, ax=1, ay=30.0); lo = noise(seed + 1, 1, 14, 1.0); d1, d2, idn = cells(T, 14, seed)
    lum = .05 * br + .04 * lo + (idn - .5) * .06
    return finish(full((.60, .61, .62)) * (1 + lum[..., None]), .00012 * br + .0004 * lo, .40 + .07 * br + .10 * lo + (idn - .5) * .10, T, mask=np.ones((N, N)), ao_k=.3)
def rust(seed=71):
    T = 2.0; a = noise(seed, 2, 40, 1.0); b = noise(seed + 1, 20, 400, .6); fl = np.clip(noise(seed + 2, 5, 80, .9) - .25, 0, 1)
    t = np.clip(.5 + .42 * a + .18 * b, 0, 1)
    alb = mix(full((.215, .115, .075)), full((.50, .245, .105)), t); alb = mix(alb, full((.60, .36, .19)), np.clip(fl * .8, 0, 1)); pit = dots(seed + 3, 900, .003, .014, T)
    return finish(alb * (1 - .25 * pit[..., None]), .0014 * a + .0011 * b - pit * .002 + fl * .0015, .88 + .06 * b, T, mask=np.clip(.10 - t * .3, 0, 1), ao_k=.6)
def corrugated(seed=81):
    T = 1.2; X, Y = grid(T); p = .20; u = (X % p) / p
    prof = smooth(.08, .22, u) - smooth(.58, .72, u); lo = noise(seed, 1, 10, 1); st = np.minimum(noise(seed + 1, 4, 200, .9, ax=1, ay=16), 0)
    chip = np.clip(noise(seed + 2, 5, 70, .8) - .95, 0, .1) / .1
    lum = .035 * lo + .06 * st - .10 * (1 - prof)
    return finish(mix(full((.78, .78, .77)) * (1 + lum[..., None]), full((.36, .22, .14)), chip * .8), .034 * prof, .52 + .06 * lo + .25 * chip, T, mask=chip * .3, ao_k=.35)
def asphalt(seed=91):
    T = 4.0; d1, d2, idn = cells(T, 128, seed, 1.0); lo = noise(seed, 1, 8, 1.1); mid = noise(seed + 1, 8, 60, .9); fine = noise(seed + 2, 150, 510, .2)
    st = 1 - smooth(.18, .62, d1); light = (idn > .80) * st
    d1b, d2b, _ = cells(T, 5, seed + 5, 1.0); w = noise(seed + 6, 4, 40, 1.0) * .10
    crack = (1 - smooth(.006, .022, np.abs(d2b - d1b + w * .35))) * smooth(.10, .5, noise(seed + 7, 1, 5, 1) + .1)
    crack = np.clip(crack, 0, 1); lum = .10 * lo + .06 * mid + .07 * fine
    alb = full((.225, .220, .222)) * (1 + lum[..., None]) + light[..., None] * col(.13, .125, .115); alb *= (1 - .55 * crack[..., None])
    return finish(alb, .0035 * st + .0012 * mid - crack * .012, .86 - .10 * np.clip(lo, 0, 1) - .06 * st, T, ao_k=.7, ao_r=(3, 14))
def paving(seed=101):
    T = 2.4; s = .60; X, Y = grid(T); i, j = np.floor(X / s), np.floor(Y / s); u, v = X % s, Y % s
    d = np.minimum(np.minimum(u, s - u), np.minimum(v, s - v)); m = 1 - smooth(.004, .008, d); rnd = 1 - smooth(.005, .016, d)
    g = noise(seed, 60, 500, .4); lo = noise(seed + 1, 1, 9, 1.1); sp = dots(seed + 2, 1300, .002, .007, T); gum = dots(seed + 3, 22, .012, .025, T, 6)
    lum = (h2(i, j, seed) - .5) * .13 + .04 * lo + .03 * g - sp * .10 - gum * .16
    tilt = (h2(i, j, seed + 3) - .5) * (u - s / 2) * .010 + (h2(i, j, seed + 4) - .5) * (v - s / 2) * .010
    hgt = (1 - m) * .010 + tilt - rnd * .003 + .0005 * g
    return finish(mix(full((.520, .518, .510)) * (1 + 1.35 * lum[..., None]), full((.25, .245, .235)), m), hgt, .80 + .05 * g + .06 * lo, T, ao_k=.8)
def gravel(seed=111):
    T = 2.0; d1, d2, idn = cells(T, 34, seed, 1.0); e = d2 - d1; dome = smooth(0, .55, e); g = noise(seed, 60, 500, .4)
    tone = .27 + .33 * idn; alb = np.stack([tone * 1.02, tone * .97, tone * .90], -1) * (.45 + .55 * dome[..., None]) * (1 + .10 * g[..., None])
    return finish(alb, .017 * dome + .008 * idn + .0006 * g, .90 + .04 * g, T, ao_k=.8, ao_r=(4, 12))
def tiles(seed=121):
    T = 2.4; s = .60; X, Y = grid(T); i, j = np.floor(X / s), np.floor(Y / s); u, v = X % s, Y % s
    d = np.minimum(np.minimum(u, s - u), np.minimum(v, s - v)); m = 1 - smooth(.002, .005, d)
    d1, d2, idn = cells(T, 90, seed, 1.0); fleck = (1 - smooth(.20, .42, d1)); lo = noise(seed, 1, 8, 1)
    t = np.where(idn > .82, -.28, np.where(idn > .60, .10, np.where(idn < .12, -.12, 0))) * fleck
    lum = t + .025 * lo + (h2(i, j, seed) - .5) * .035
    return finish(mix(full((.70, .672, .625)) * (1 + lum[..., None]), full((.34, .32, .30)), m), (1 - m) * .003 + .0002 * noise(seed + 1, 2, 20, 1), .30 + .05 * lo + .5 * m, T, ao_k=.5)
def wood(seed=131):
    T = 2.4; w = .20; X, Y = grid(T); i = np.floor(X / w); u = (X % w); d = np.minimum(u, w - u); ysh = h2(i, 2, seed) * T
    seam = 1 - smooth(.002, .006, d); jn = 1 - smooth(.002, .006, np.abs(((Y + ysh) % T) - 1.2))
    warp = noise(seed + 5, 1, 7, 1.2, ax=1, ay=3); gr = np.sin((X / w * 5 + h2(i, 4, seed) * 9 + warp * 2.2) * 6.28 * .8); fine = noise(seed, 30, 510, .45, ax=1, ay=36.0)
    kn = dots(seed + 3, 16, .012, .035, T, 1.2); lum = (h2(i, 6, seed) - .5) * .22 + .06 * gr + .09 * fine - .30 * kn - .45 * np.maximum(seam, jn)
    return finish(full((.565, .405, .255)) * (1 + lum[..., None]), .0009 * fine + .0006 * gr - .006 * np.maximum(seam, jn) + (h2(i, 8, seed) - .5) * .003, .74 + .06 * fine, T, ao_k=.6)
def carpet(seed=141):
    T = 1.0; X, Y = grid(T); s = .5; i, j = np.floor(X / s), np.floor(Y / s); loop = noise(seed, 120, 510, .1); lo = noise(seed + 1, 1, 10, 1)
    rib = np.where((i + j) % 2 > 0, np.sin(X * 6.2832 * 64), np.sin(Y * 6.2832 * 64)) * .5
    lum = .13 * loop + .05 * lo + .06 * rib + ((i + j) % 2 - .5) * .05
    return finish(full((.56, .56, .57)) * (1 + lum[..., None]), .0012 * loop + .0009 * rib, .96 + 0 * lo, T, ao_k=.5, ao_r=(3, 8))
def rubble(seed=151, brickish=False):
    T = 1.5; big = noise(seed, 2, 40, 1.35); mid = noise(seed + 1, 20, 160, .9); fine = noise(seed + 2, 120, 510, .3)
    d1, d2, idn = cells(T, 22, seed, 1.0); peb = (1 - smooth(.22, .48, d1)) * (idn > .35)
    lum = .10 * big + .07 * mid + .05 * fine; base = full((.60, .575, .54)) * (1 + 1.1 * lum[..., None]); tone = .36 + .34 * h2(np.floor(idn * 997), 1, seed)
    alb = mix(base, np.stack([tone * 1.02, tone * .98, tone * .92], -1), peb * .85)
    if brickish: alb = mix(full((.47, .235, .165)) * (1 + 1.4 * lum[..., None]), full((.60, .56, .50)), (noise(seed + 9, 3, 30, 1) > .42) * .9)
    return finish(alb, .020 * big + .006 * mid + .0012 * fine + peb * .009, .93 + .04 * fine, T, ao_k=.8)
def dirt(seed=161):
    T = 4.0; big = noise(seed, 1, 20, 1.3); mid = noise(seed + 1, 15, 140, .9); fine = noise(seed + 2, 120, 510, .3); d1, d2, idn = cells(T, 44, seed, 1.0); peb = (1 - smooth(.20, .42, d1)) * (idn > .72)
    alb = full((.375, .295, .215)) * (1 + (.16 * big + .10 * mid + .08 * fine)[..., None]); alb = mix(alb, full((.50, .455, .39)), peb * .8)
    return finish(alb, .022 * big + .007 * mid + .0015 * fine + peb * .012, .95 - .06 * np.clip(-big, 0, 1), T, ao_k=.7)
def roof(seed=171):
    T = 3.0; X, Y = grid(T); g = noise(seed, 150, 510, .2); lo = noise(seed + 1, 1, 9, 1.1); seam = line(X, 1.0, .010, .012); lap = smooth(0, .10, X % 1.0); pud = smooth(.35, .75, noise(seed + 2, 1, 6, 1.3))
    lum = .10 * lo + .10 * g - .20 * seam - .12 * pud
    return finish(full((.315, .305, .300)) * (1 + lum[..., None]), .0009 * g + .004 * (1 - lap) + .003 * seam, .92 - .32 * pud, T, ao_k=.4)
def leaves(seed=181):
    T = 1.0; X, Y = grid(1.0); hgt = np.zeros((N, N), np.float32); tone = np.full((N, N), .25, np.float32); r = rng(seed)
    for k in range(1500):
        cx, cy = r.random(2) * N; L = r.uniform(28, 54) * PX; W = L * r.uniform(.42, .6); a = r.random() * 6.283; z = k / 1500 + r.random() * .15; q = int(L) + 2
        xs = np.arange(int(cx) - q, int(cx) + q + 1); ys = np.arange(int(cy) - q, int(cy) + q + 1); dx, dy = np.meshgrid(xs - cx, ys - cy)
        p = dx * np.cos(a) + dy * np.sin(a); s = -dx * np.sin(a) + dy * np.cos(a); t = p / L
        w = W * np.sqrt(np.clip(1 - t * t, 0, 1)) * (1 - .35 * t); ins = np.abs(s) < w
        rib = 1 - np.clip(np.abs(s) / (2.0 * PX), 0, 1); hh = z + .16 * (1 - (s / (w + 1e-3)) ** 2) + .1 * t - rib * .05; ix = np.ix_(ys % N, xs % N)
        cur = hgt[ix]; put = ins & (hh > cur); cur[put] = hh[put]; hgt[ix] = cur
        tt = tone[ix]; tv = .55 + .40 * r.random() + 0 * dx - .10 * rib; tt[put] = tv[put]; tone[ix] = tt
    alb = np.stack([tone * .92, tone * .88, tone * .60], -1) * (.45 + .55 * np.clip(hgt, 0, 1))[..., None]
    return finish(alb, hgt * .035, .72 + 0 * hgt, T, ao_k=.7, ao_r=(5, 16))
def tread(seed=191):
    T = 1.0; X, Y = grid(T); p = .10; i, j = np.floor(X / p), np.floor(Y / p); u, v = X % p - p / 2, Y % p - p / 2; s = np.where((i + j) % 2 > 0, 1, -1)
    a = (u + s * v) * .7071; b = (u - s * v) * .7071; bump = (1 - smooth(.0065, .0105, np.abs(b))) * (1 - smooth(.034, .042, np.abs(a))); lo = noise(seed, 1, 14, 1); g = noise(seed + 1, 40, 500, .4); wear = np.clip(bump * (.6 + .4 * lo), 0, 1)
    return finish(full((.40, .405, .41)) * (1 + (.10 * lo + .05 * g)[..., None]) + wear[..., None] * .20, .0035 * bump + .0002 * g, .52 + .10 * lo - .18 * wear, T, mask=.85 + 0 * lo, ao_k=.5, ao_r=(3, 10))

# ---- surfaces that begin as photographs

def concrete_photo(seed=1):
    """Cast concrete with the marks of its formwork: 3.6 m, boards of 0.9 x 1.8 m, tie holes."""
    c, n, r, h = P.read('concrete_wall_008', N)
    lum = .050 * noise(seed, 1, 9, 1.1) + .030 * noise(seed + 1, 8, 60, 1.0) + .055 * np.minimum(noise(seed + 3, 3, 200, 1.0, ax=1.0, ay=14.0), 0)
    lum += .012 * noise(seed + 2, 90, 500, .3); pits = dots(seed + 4, 1500, .002, .008, 3.6); lum -= pits * .10
    return P.done(P.grade(c, (.612, .614, .608), .25, 1.75) * (1 + lum[..., None]), n, .79 + .07 * noise(seed + 8, 3, 60, .9) + pits * .1, P.shade(h * .4, .8) - pits * .25, bump=2.4)
def slab_photo(seed=201):
    """The top of a concrete floor: worn, with fine cracks."""
    c, n, r, h = P.read('cracked_concrete_02', N); lo = noise(seed, 1, 9, 1.1)
    return P.done(P.grade(c, (.505, .505, .498), .22, 1.05) * (1 + .05 * lo[..., None]), n, .80 + .08 * lo + (r - r.mean()) * 1.2, P.shade(h * .5, .8), bump=1.8)
def brick_photo(seed=31):
    c, n, r, h = P.read('red_bricks_04', N); top, low = c.max(-1), c.min(-1); sat = (top - low) / np.maximum(top, .02)
    clay = smooth(.34, .56, cv2_blur(sat, 1.2)); g = c.mean(-1); lo = noise(seed + 2, 1, 7, 1.1)
    warm = c - g[..., None]                                       # keeps every brick's own hue
    a = np.array([.470, .300, .238], np.float32) * (g / g[clay > .5].mean())[..., None] ** .85 + warm * .12
    m = np.array([.520, .492, .450], np.float32) * (g / g[clay < .5].mean())[..., None] ** .7
    return P.done(mix(m, a, clay) * (1 + .05 * lo[..., None]), n, .80 + .06 * (1 - clay) + .05 * lo, P.shade(h * .6, .9), bump=1.5)
def rubble_photo(seed=151):
    """The inside of a broken concrete wall: small stones in cement, over a rough break."""
    c, n, r, h = P.read('gravel_embedded_concrete', N); big = noise(seed, 2, 26, 1.35); _, n2, _, h2_ = P.read('concrete_debris', N)
    lump = np.stack([blur(n2[..., k], 5) for k in (0, 1)], -1) * 1.7
    return P.done(P.grade(c, (.575, .560, .535), .55, 1.25) * (1 + .13 * big[..., None]), n * 1.0 + lump, .90 + .05 * noise(seed + 2, 40, 500, .4), np.minimum(P.shade(h, .6), P.shade(blur(h2_, 4), 1.2, (12, 30))), bump=1.0)
def gravel_photo(seed=111):
    """Loose broken stones."""
    c, n, r, h = P.read('concrete_debris', N); red = smooth(.06, .16, c[..., 0] - c[..., 2] - .09); g = c.mean(-1); lo = noise(seed, 1, 8, 1)
    alb = mix(P.grade(c, (.455, .448, .432), .30, 1.35), full((.36, .355, .345)) * (g / g.mean())[..., None], red * .85)
    return P.done(alb * (1 + .07 * lo[..., None]), n, .90 + (r - r.mean()), P.shade(h, 1.1), bump=1.15)
def rubble_brick_photo(seed=211):
    c, n, r, h = P.read('concrete_debris', N); big = noise(seed, 2, 26, 1.35); g = c.mean(-1); rel = g / g.mean(); t = noise(seed + 9, 3, 40, 1.1)
    alb = mix(full((.480, .292, .228)), full((.60, .570, .52)), smooth(.22, .60, t)) * rel[..., None] ** 1.5
    return P.done(alb * (1 + .12 * big[..., None]), n, .90 + .05 * noise(seed + 2, 40, 500, .4), P.shade(h, 1.0), bump=1.15)
def asphalt_photo(seed=91):
    c, n, r, h = P.read('worn_asphalt', N); lo = noise(seed, 1, 8, 1.1)
    return P.done(P.grade(c, (.232, .228, .230), .10, 1.15) * (1 + .09 * lo[..., None]), n, .87 - .09 * np.clip(lo, 0, 1) + (r - r.mean()), P.shade(h, .8, (3, 14)), bump=.85)
def cracked_photo(seed=221):
    """A second asphalt with long cracks; the streets take turns between the two."""
    c, n, r, h = P.read('asphalt_02', N)
    return P.done(P.grade(c, (.238, .235, .235), .3, 1.1), n, .86 + (r - r.mean()) * .8, P.shade(h, .8, (3, 14)), bump=.9)
def corrugated_photo(seed=81):
    """Painted sheet with rust running down it. The paint is pale here: the mesh gives it its color."""
    c, n, r, h = P.read('rusty_painted_metal', N); g = c.mean(-1); red = c[..., 0] - c[..., 2]
    paint = smooth(.13, .22, cv2_blur(red, 1.0)); rel = g / np.median(g[paint > .5])
    alb = mix(np.array([.230, .150, .105], np.float32) * (g / g[paint < .5].mean())[..., None], np.array([.770, .765, .750], np.float32) * np.clip(rel, .4, 1.35)[..., None], paint)
    return P.done(alb, n, r - r.mean() + .55 + .30 * (1 - paint), P.shade(h * .5, .5), mask=(1 - paint) * .15, bump=.9)
def panels_photo(seed=231):
    """Old ribbed concrete panels, with rain marks."""
    c, n, r, h = P.read('concrete_panels', N)
    return P.done(P.grade(c, (.590, .575, .550), .45, 1.05), n, .84 + (r - r.mean()) * 1.5, P.shade(h * .7, 1.0), bump=1.0)
def metal_photo(seed=51):
    """Painted steel: pale here, the mesh gives the color. Worn, scratched, a few chips down to the metal."""
    c, n, r, h = P.read('blue_metal_plate', N); g = c.mean(-1); rel = g / np.median(g); peel = noise(seed + 2, 50, 160, .6); lo = noise(seed + 1, 1, 10, 1)
    chip = smooth(1.75, 2.5, rel); chip = np.maximum(chip, np.clip(noise(seed + 4, 8, 120, .7) - 1.02, 0, .1) / .1)
    alb = mix(full((.795, .795, .790)) * np.clip(rel, .6, 1.3)[..., None] ** .42 * (1 + .02 * lo[..., None]), full((.36, .33, .30)), chip * .85)
    a, m, o = finish(alb, .00020 * peel - chip * .0009, .40 + (r - r.mean()) * 1.7 + .05 * lo + .25 * chip, 2.0, mask=chip * .75, ao_k=.4)
    return a, m, o
def rust_photo(seed=71):
    c, n, r, h = P.read('rust_coarse_01', N); fl = noise(seed + 1, 20, 500, .55); pit = dots(seed + 3, 900, .003, .012, 2.0)
    a, m, o = finish(P.grade(c, (.425, .245, .150), .95, 1.1) * (1 + .07 * fl[..., None]) * (1 - .22 * pit[..., None]), .0007 * fl - pit * .0016, r + .06 + .05 * fl, 2.0, mask=np.full((N, N), .06), ao_k=.6)
    return a, over(m, n, 2.2), o
def dirt_photo(seed=161):
    c, n, r, h = P.read('dirt_floor', N); lo = noise(seed, 1, 7, 1.2)
    return P.done(P.grade(c, (.420, .340, .258), .85, 1.25) * (1 + .13 * lo[..., None]), n, .94 - .05 * np.clip(-lo, 0, 1), P.shade(h * .7, 1.0), bump=1.5)
def roof_photo(seed=171):
    c, n, r, h = P.read('bitumen', N); lo = noise(seed + 1, 1, 9, 1.1); pud = smooth(.35, .75, noise(seed + 2, 1, 6, 1.3)); g = noise(seed, 150, 500, .2)
    return P.done(P.grade(c, (.305, .298, .295), .5, 1.25) * (1 + (.08 * lo + .05 * g - .12 * pud)[..., None]), n, .90 - .30 * pud, P.shade(h * .4, .7), bump=2.6)
def plaster_photo(seed=21):
    c, n, r, h = P.read('white_stucco', N); b = noise(seed + 1, 1, 9, 1.1); scuff = np.clip(noise(seed + 3, 4, 200, .8, ax=5, ay=1) - .75, 0, 1)
    return P.done(P.grade(c, (.795, .780, .755), .6, 1.2) * (1 + (.022 * b - .12 * scuff)[..., None]), n, .87 + (r - r.mean()), P.shade(h * .3, .6), bump=1.3)
def old_plaster_photo(seed=241):
    """Plaster that has come off the bricks in places."""
    c, n, r, h = P.read('damaged_plaster', N)
    return P.done(P.grade(c, (.600, .555, .508), .80, 1.0), n, .88 + (r - r.mean()) * 1.4, P.shade(h * .8, 1.0), bump=1.0)
def tiles_photo(seed=121):
    c, n, r, h = P.read('interior_tiles', N); lo = noise(seed, 1, 8, 1)
    return P.done(P.grade(c, (.655, .622, .575), .65, 1.05), n, .24 + (r - r.min()) / (np.ptp(r) + 1e-6) * .45 + .05 * lo, P.shade(h * .4, .7), bump=1.0)
def wood_photo(seed=131):
    """Oak planks, each with its own piece of the photograph."""
    c, n, r, h = P.read('oak_veneer_01', N); T = 2.4; w = .20; X, Y = grid(T); i = np.floor(X / w); u = X % w; ysh = h2(i, 2, seed) * T
    j = np.floor(((Y + ysh) % T) / 1.2); seam = np.maximum(1 - smooth(.0015, .005, np.minimum(u, w - u)), 1 - smooth(.0015, .005, np.abs(((Y + ysh + .6) % 1.2) - .6)))
    c2 = lay(c, i, j, seed); tone = (h2(i, j + 5, seed) - .5) * .24
    a, m, o = finish(P.grade(c2, (.540, .395, .258), .9, 1.35) * (1 + (tone - .55 * seam)[..., None]), -.004 * seam + (h2(i, j, seed + 8) - .5) * .002, .62 + .5 * (lay(r, i, j, seed) - r.mean()) + .2 * seam, T, ao_k=.6)
    return a, over(m, lay(n, i, j, seed), 1.0), o
def grass_photo(seed=251):
    c, n, r, h = P.read('grass_ground', N); lo = noise(seed, 1, 7, 1.2)
    return P.done(P.grade(c, (.335, .345, .200), 1.0, 1.25) * (1 + .10 * lo[..., None]), n, .92 + 0 * lo, P.shade(h * .7, 1.0), bump=1.2)
def herringbone_photo(seed=261):
    c, n, r, h = P.read('herringbone_concrete_tile_03', N)
    return P.done(P.grade(c, (.470, .458, .440), .55, .95), n, .74 + (r - r.mean()) * 1.2, P.shade(h * .7, 1.0), bump=1.1)
def linoleum_photo(seed=271):
    c, n, r, h = P.read('linoleum_brown', N); lo = noise(seed, 1, 9, 1.1)
    return P.done(P.grade(c, (.530, .515, .480), .45, 1.1) * (1 + .03 * lo[..., None]), n, .34 + .10 * lo, P.shade(h * .3, .5), bump=.8)
def paving_photo(seed=101):
    """Concrete slabs of 0.6 m, each cut from its own place in a photograph of old concrete."""
    a, m, o = paving(seed); c, n, r, h = P.read('cracked_concrete_02', N); X, Y = grid(2.4); i, j = np.floor(X / .60), np.floor(Y / .60)
    g = c.mean(-1); rel = lay(g / g.mean(), i, j, seed); return a * np.clip(rel, .45, 1.5)[..., None] ** .85, over(m, lay(n, i, j, seed), 1.7), o + np.stack([0 * rel, (1 - rel) * .10, 0 * rel], -1)
def stone_photo(seed=41):
    """Sandstone blocks."""
    a, m, o = stone(seed); c, n, r, h = P.read('gravel_embedded_concrete', N); X, Y = grid(2.4); row = np.floor(Y / .60); i = np.floor((X + (row % 2) * .6) / 1.2) % 2
    g = c.mean(-1); rel = lay(g / g.mean(), i, row, seed); return a * rel[..., None] ** .55, over(m, lay(n, i, row, seed), .55), o
def board_photo(seed=11):
    a, m, o = board(seed); c, n, r, h = P.read('concrete_wall_008', N); g = c.mean(-1); X, _ = grid(2.4); i = np.floor(X / .15); rel = lay(g / g.mean(), i, 0 * i, seed)
    return a * np.clip(rel, .6, 1.4)[..., None] ** 1.3, over(m, lay(n, i, 0 * i, seed), 1.2), o
def lay(a, i, j, seed):
    """Gives every slab, plank or block (i, j) its own piece of the picture."""
    y, x = np.indices((N, N)); return a[(y + (h2(i, j, seed + 11) * N).astype(int)) % N, (x + (h2(i, j, seed + 12) * N).astype(int)) % N]
def over(m, nxy, k):
    """Adds a photograph's bumps to those of a drawn surface."""
    n = (m * 2 - 1) + nxy * k; l = np.sqrt((n ** 2).sum(-1, keepdims=True)); return n * np.minimum(1.0, .92 / np.maximum(l, 1e-6)) * .5 + .5
def cv2_blur(a, s):
    import cv2; return cv2.GaussianBlur(a, (0, 0), s * PX)

LAYERS = ['concrete', 'board', 'plaster', 'brick', 'stone', 'metal', 'steel', 'rust', 'corrugated', 'asphalt', 'paving', 'gravel', 'tiles', 'wood', 'carpet', 'rubble', 'dirt', 'roof', 'leaves', 'tread',
          'rubble_brick', 'slab', 'panels', 'cracked', 'old_plaster', 'grass', 'herringbone', 'linoleum']
DRAWN = ['steel', 'carpet', 'leaves', 'tread']           # everything else begins as a photograph
COLS, ROWS = 4, 7
def make(name):
    a, n, o = globals()[name if name in DRAWN else name + '_photo']()
    q = lambda v: (np.clip(v, 0, 1) * 255 + .5).astype(np.uint8)
    return name, q(a), q(n), q(o)
def lit(a, n, o, S):
    """What it looks like with light from the upper left."""
    a, n, o = [v.astype(np.float32) / 255 for v in (a, n, o)]; nx, ny = n[..., 0] * 2 - 1, n[..., 1] * 2 - 1; nz = np.sqrt(np.clip(1 - nx * nx - ny * ny, 0, 1))
    l = np.clip(nx * -.55 + ny * .45 + nz * .70, 0, 1); im = (a ** 2.2 * (.25 + 1.0 * l[..., None]) * o[..., :1]) ** (1 / 2.2)
    return np.array(Image.fromarray((np.clip(im, 0, 1) * 255).astype(np.uint8)).resize((S, S), Image.LANCZOS))

if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True); names = ONLY or LAYERS
    with ProcessPoolExecutor(4) as ex: done = {r[0]: r[1:] for r in ex.map(make, names)}
    if ONLY:
        for k, (a, n, o) in done.items(): Image.fromarray(lit(a, n, o, 1024)).save(f'{OUT}/{k}.jpg', quality=90)
        sys.exit()
    A = np.zeros((ROWS * N, COLS * N, 3), np.uint8); B = np.full_like(A, 128); C = A.copy()
    for k, nm in enumerate(LAYERS):
        y, x = (k // COLS) * N, (k % COLS) * N; a, n, o = done[nm]; A[y:y + N, x:x + N] = a; B[y:y + N, x:x + N, :2] = n; C[y:y + N, x:x + N] = o
    def save(job): Image.fromarray(job[0]).save(f'{OUT}/{job[1]}', quality=job[2], method=2)
    from concurrent.futures import ThreadPoolExecutor
    with ThreadPoolExecutor(3) as ex: list(ex.map(save, [(A, 'arch_alb.webp', 80), (B, 'arch_nrm.webp', 78), (C, 'arch_orm.webp', 76)]))
    S = 512; sheet = np.zeros((4 * S, 7 * S, 3), np.uint8)
    for k, nm in enumerate(LAYERS): sheet[(k // 7) * S:(k // 7 + 1) * S, (k % 7) * S:(k % 7 + 1) * S] = lit(*done[nm], S)
    Image.fromarray(sheet).save(f'{OUT}/look.jpg', quality=88)
