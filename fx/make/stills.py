"""The still textures: python3 stills.py [name ...] -> tex/*.png"""
import sys, os, numpy as np
from PIL import Image
from scipy import ndimage as nd
os.makedirs('tex', exist_ok=True)
want = sys.argv[1:]
def on(n): return not want or n in want
def save(n, a): Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)).save(f'tex/{n}.png'); print(n, a.shape)
def smooth(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def mix(a, b, t): return a + (b - a) * t

def lattice(rng, per, k=1): return rng.random((per, per, k)).astype(np.float32)
def grad(S, per, rng, X=None, Y=None):
	"""tiling gradient noise, about -1..1"""
	if X is None: Y, X = np.mgrid[0:S, 0:S].astype(np.float32) / S
	x, y = X * per, Y * per; i, j = np.floor(x).astype(int), np.floor(y).astype(int); fx, fy = x - i, y - j; a = rng.random((per, per)) * 2 * np.pi; gx, gy = np.cos(a), np.sin(a)
	q = lambda t: t * t * t * (t * (t * 6 - 15) + 10); u, v = q(fx), q(fy)
	def g(di, dj): I, J = (i + di) % per, (j + dj) % per; return gx[J, I] * (fx - di) + gy[J, I] * (fy - dj)
	return 1.45 * mix(mix(g(0, 0), g(1, 0), u), mix(g(0, 1), g(1, 1), u), v)
def fbm(S, per, rng, octv=5, gain=0.5, X=None, Y=None):
	s, a, t = 0, 1, 0
	for o in range(octv): s = s + a * grad(S, per << o, rng, X, Y); t += a; a *= gain
	return s / t * 1.6
def cells(S, per, rng, X=None, Y=None, wrap=True):
	"""distance to the nearest and second nearest point, and who that is"""
	if X is None: Y, X = np.mgrid[0:S, 0:S].astype(np.float32) / S
	x, y = X * per, Y * per; i, j = np.floor(x).astype(int), np.floor(y).astype(int); px, py = rng.random((per, per)), rng.random((per, per)); d1 = np.full(x.shape, 9.0, np.float32); d2 = d1.copy(); who = np.zeros(x.shape, int)
	for dj in (-1, 0, 1):
		for di in (-1, 0, 1):
			I, J = (i + di) % per, (j + dj) % per; d = np.hypot(i + di + px[J, I] - x, j + dj + py[J, I] - y); n = d < d1; d2 = np.where(n, d1, np.minimum(d2, d)); who = np.where(n, J * per + I, who); d1 = np.where(n, d, d1)
	return d1, d2, who
def normal(h, k):
	gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * k; gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * k; n = np.dstack([-gx, gy, np.ones_like(h)]); n /= np.linalg.norm(n, axis=2, keepdims=True); return n * 0.5 + 0.5   # OpenGL, Y up
def polar(S): y, x = np.mgrid[0:S, 0:S].astype(np.float32); x = (x + 0.5) / S * 2 - 1; y = (y + 0.5) / S * 2 - 1; return x, y, np.hypot(x, y), np.arctan2(y, x)
def loop1(a, n, rng, octv=4):
	"""a wobble round a circle"""
	s = 0
	for o in range(octv):
		k = n << o; v = rng.random(k) * 2 - 1; t = (a / (2 * np.pi) % 1) * k; i = np.floor(t).astype(int); f = t - i; f = f * f * (3 - 2 * f); s = s + 0.5 ** o * mix(v[i % k], v[(i + 1) % k], f)
	return s
def grid(cells_, n):
	S = cells_[0].shape[0]; ch = cells_[0].shape[2]; o = np.zeros((S * n, S * n, ch), np.float32)
	for i, c in enumerate(cells_): r, q = divmod(i, n); o[r * S:(r + 1) * S, q * S:(q + 1) * S] = c
	return o
def edge(S, m=3, w=6): y, x = np.mgrid[0:S, 0:S]; return smooth(m, m + w, np.minimum(np.minimum(x, S - 1 - x), np.minimum(y, S - 1 - y)).astype(np.float32))

if on('noise_tile'):
	S = 512; r = np.random.default_rng(3); a = fbm(S, 4, r, 6) * 0.5 + 0.5; d1, d2, _ = cells(S, 8, r); e1, e2, _ = cells(S, 17, r); b = 1 - np.clip(0.65 * d1 + 0.35 * e1, 0, 1)
	Y, X = np.mgrid[0:S, 0:S].astype(np.float32) / S; w = fbm(S, 5, r, 3); c = 1 - np.abs(fbm(S, 5, r, 6, X=X + 0.035 * w, Y=Y + 0.035 * grad(S, 4, r))) * 1.5; h = r.random((S, S)).astype(np.float32); h = nd.gaussian_filter(h, 0.6, mode='wrap'); h = (h - h.min()) / (h.max() - h.min())
	save('noise_tile', np.dstack([a, (b - b.min()) / (b.max() - b.min()), np.clip(c, 0, 1) ** 2, h]))    # clouds, round bumps, ridges, grain
if on('curl_tile'):
	S = 256; r = np.random.default_rng(5); p = grad(S, 4, r) + 0.45 * grad(S, 9, r) + 0.2 * grad(S, 19, r); u = np.roll(p, -1, 0) - np.roll(p, 1, 0); v = -(np.roll(p, -1, 1) - np.roll(p, 1, 1)); m = np.percentile(np.hypot(u, v), 99.5); save('curl_tile', np.dstack([u / m * 0.5 + 0.5, v / m * 0.5 + 0.5, np.zeros_like(u)]))
if on('gradient_heat'):
	k = np.array([0, .10, .26, .42, .60, .80, 1.0]); c = np.array([[0, 0, 0], [.10, .006, .0], [.52, .055, .004], [.92, .26, .02], [1, .56, .10], [1, .84, .42], [1, .97, .86]]); t = np.linspace(0, 1, 256); g = np.stack([np.interp(t, k, c[:, i]) for i in range(3)], -1); save('gradient_heat', np.repeat(g[None], 4, 0))
if on('sparks'):
	out = []; r = np.random.default_rng(8); S = 256
	for n in range(4):
		y, x = np.mgrid[0:S, 0:S].astype(np.float32); x = (x + .5) / S * 2 - 1; t = (y + .5) / S            # t: 0 head (top), 1 tail
		wob = [0, 0.02, 0.05, 0.035][n] * np.sin(t * [0, 5, 9, 14][n] + n) * smooth(0.05, 0.6, t); head = [0.07, 0.10, 0.06, 0.12][n]; w = [0.055, 0.04, 0.035, 0.05][n] * (1 - 0.75 * t); d = np.abs(x - wob)
		body = np.exp(-(d / w) ** 2) * smooth(0.02, head, t) * (1 - smooth(0.25, 0.97, t)) ** [1.2, 1.7, 1.0, 2.2][n]; core = np.exp(-(d / (w * 0.42)) ** 2) * smooth(0.03, head, t) * (1 - smooth(0.10, 0.7, t)); halo = 0.22 * np.exp(-(d / 0.20) ** 2) * smooth(0.0, head, t) * (1 - smooth(0.1, 0.9, t)) ** 2
		if n == 3:   # one that breaks up into beads
			body *= 0.45 + 0.55 * (np.sin(t * 46 + 3 * np.sin(t * 9)) > -0.1) * 1.0; body = nd.gaussian_filter(body, 1.2)
		a = np.clip(body + halo, 0, 1) * edge(S, 2, 8); out.append(np.dstack([np.clip(0.75 * body + core, 0, 1), np.clip(core, 0, 1), np.zeros_like(a), a]))
	g = grid(out, 2); save('sparks', np.dstack([np.maximum(g[..., 0], 0.35 * g[..., 3]), np.maximum(g[..., 1], 0.35 * g[..., 3]), np.maximum(g[..., 1], 0.3 * g[..., 3]), g[..., 3]]))   # R body, G and B core
if on('flash'):
	out = []; r = np.random.default_rng(11); S = 256; x, y, d, a = polar(S)
	for n in range(4):
		k = [5, 9, 7, 13][n]; sp = np.zeros_like(d)
		for i in range(k):
			th = (i + r.uniform(-.35, .35)) * 2 * np.pi / k + n; L = r.uniform(0.35, 0.95); w = r.uniform(0.035, 0.09); u = x * np.cos(th) + y * np.sin(th); v = -x * np.sin(th) + y * np.cos(th); q = np.clip(u / L, 0, 1); sp = np.maximum(sp, (u > 0) * np.exp(-(v / (w * (1 - q) ** 1.3 + 0.004)) ** 2) * (1 - q) ** 0.6)
		puff = np.exp(-(d / (0.23 + 0.05 * loop1(a, 7, r))) ** 2); glow = 0.45 * np.exp(-(d / 0.42) ** 2); jag = 0.5 + 0.5 * loop1(a, 21, r); sp = sp * (0.72 + 0.28 * jag); al = np.clip(1.25 * puff + sp + glow * 0.6, 0, 1) * (1 - smooth(0.86, 0.99, d)); hot = np.clip(1.4 * puff + 0.55 * sp ** 1.5, 0, 1); out.append(np.dstack([al, np.clip(0.55 * al + hot, 0, 1) * al, hot * al, al]))
	save('flash', grid(out, 2))
def shard(S, r, n0=5, n1=8, thin=1.0):
	"""a convex broken piece: outline distance (inside > 0), and the angles of its facets"""
	x, y, d, a = polar(S); k = r.integers(n0, n1); th = np.sort((np.arange(k) + r.uniform(-.33, .33, k)) * 2 * np.pi / k) + r.uniform(0, 6.28); R = r.uniform(0.45, 0.82, k); rot = r.uniform(0, 3.14); X = x * np.cos(rot) + y * np.sin(rot); Y = (-x * np.sin(rot) + y * np.cos(rot)) / thin; e = [R[i] - (X * np.cos(th[i]) + Y * np.sin(th[i])) for i in range(k)]; return np.min(e, 0), np.argmin(e, 0), th, X, Y
if on('chips'):
	out = []; r = np.random.default_rng(21); S = 128
	for n in range(16):
		e, w, th, X, Y = shard(S, r, 5, 9, r.uniform(0.45, 1.0)); q = r.normal(size=(9, 2)) * 0.25; f = fbm(S, 5, r, 4) * 0.10 + fbm(S, 13, r, 3) * 0.05; e = e + f * 0.55; a = smooth(0.0, 0.035, e); split = r.uniform(0.10, 0.30)
		tx = np.cos(th[w]) * 0.75 * (e < split) + q[0, 0]; ty = np.sin(th[w]) * 0.75 * (e < split) + q[0, 1]; tx = nd.gaussian_filter(tx, 1.0) + 1.6 * f; ty = nd.gaussian_filter(ty, 1.0) - 1.6 * np.roll(f, 9, 0); nz = 1 / np.sqrt(1 + tx * tx + ty * ty); out.append(np.dstack([tx * nz * .5 + .5, -ty * nz * .5 + .5, np.clip(0.62 + 0.5 * f / 0.12 * 0.3 + 0.18 * (e > split), 0, 1), a * edge(S, 2, 3)]))
	save('chips', grid(out, 4))    # RG: normal x and y (Y up), B: how light the stone is
if on('glass'):
	out = []; r = np.random.default_rng(33); S = 128
	for n in range(16):
		e, w, th, X, Y = shard(S, r, 3, 6, r.uniform(0.22, 0.75)); a = smooth(0, 0.02, e); rim = np.exp(-((e - 0.03) / 0.03) ** 2) * a; band = smooth(0.35, 0.5, np.sin(X * 3 + Y * 5 + n)) * 0.35; face = 0.20 + band + 0.12 * (w % 2); out.append(np.dstack([np.clip(rim + face, 0, 1), np.clip(rim, 0, 1), np.clip(0.5 + 0.5 * np.sin(n * 2.4 + X * 2), 0, 1), np.clip(a * (0.30 + 0.70 * rim + band), 0, 1) * edge(S, 2, 3)]))
	save('glass', grid(out, 4))    # R: brightness, G: bright edge, B: which way it tilts (for glints), A
if on('ring'):
	S = 512; r = np.random.default_rng(41); x, y, d, a = polar(S); R = 0.80 + 0.018 * loop1(a, 9, r); q = d - R; outer = np.exp(-(q / 0.018) ** 2) * (q > 0) + np.exp(-(q / 0.10) ** 2) * (q <= 0); st = 0.70 + 0.30 * loop1(a, 60, r); al = np.clip(outer * st, 0, 1) * (1 - smooth(0.93, 0.99, d)); nx = np.where(d > 0, x / np.maximum(d, 1e-4), 0) * outer; ny = np.where(d > 0, y / np.maximum(d, 1e-4), 0) * outer; save('ring', np.dstack([nx * .5 + .5, -ny * .5 + .5, np.exp(-(q / 0.02) ** 2), al]))    # RG: push outwards (for bending the air), B: sharp line, A: soft ring

# ---------------------------------------------------------------- marks on walls and streets (for Decal nodes)
from PIL import ImageDraw
def cracks(S, r, n, r0, r1, w0, branch=0.10, arcs=0, wander=0.16):
	"""radial cracks as a picture 0..1, drawn at twice the size"""
	Z = 2 * S; im = Image.new('L', (Z, Z), 0); dr = ImageDraw.Draw(im); at = lambda rr, th: (Z / 2 * (1 + rr * np.cos(th)), Z / 2 * (1 + rr * np.sin(th))); made = []
	def run(rr, th, end, w, depth):
		p = at(rr, th); lean = 0; path = [(rr, th)]; L = max(end - rr, 1e-3); s0 = rr
		while rr < end:
			step = r.uniform(0.010, 0.034); lean = 0.55 * lean + r.normal() * wander; rr += step; th += lean * step / max(rr, 0.08); f = min((rr - s0) / L, 1.0); q = at(rr, th); ww = max(1.0, w * (1 - f) ** 0.9 * r.uniform(0.7, 1.2)); dr.line([p, q], fill=255, width=int(round(ww))); 
			if ww > 3: dr.ellipse([q[0] - ww / 2, q[1] - ww / 2, q[0] + ww / 2, q[1] + ww / 2], fill=255)
			p = q; path.append((rr, th))
			if depth < 3 and r.random() < branch * (1 - 0.6 * f): run(rr, th + r.choice([-1, 1]) * r.uniform(0.10, 0.30), rr + (end - rr) * r.uniform(0.35, 0.8), ww * 0.62, depth + 1)
		made.append(path)
	base = r.uniform(0, 6.28)
	for i in range(n): run(r0 * r.uniform(0.75, 1.05), base + (i + r.uniform(-.38, .38)) * 2 * np.pi / n, r0 + (r1 - r0) * r.uniform(0.45, 1.0), w0 * r.uniform(0.6, 1.1), 0)
	for _ in range(arcs):   # pieces of rings between the spokes
		rr = r0 + (r1 - r0) * r.uniform(0.06, 0.55); th = r.uniform(0, 6.28); e = th + r.uniform(0.18, 0.55); p = at(rr, th); g0 = r.normal() * 0.010; w = w0 * r.uniform(0.25, 0.5)
		while th < e: th += r.uniform(0.015, 0.045); rr += g0 + r.normal() * 0.007; q = at(rr, th); dr.line([p, q], fill=255, width=max(1, int(w))); p = q
	return np.asarray(im.resize((S, S), Image.LANCZOS)).astype(np.float32) / 255
def bite(S, r, R, per, deep=1.0, wob=0.05, bevel=0.10):
	"""a hole broken out in pieces: height (0 at the surface, down to -deep), how much of the surface is gone, how loose the rim is"""
	x, y, d, a = polar(S); Y, X = np.mgrid[0:S, 0:S].astype(np.float32) / S; wx, wy = fbm(S, 7, r, 4) * 0.018, fbm(S, 7, r, 4) * 0.018; edge_ = R + wob * loop1(a, 6, r) + 0.02 * loop1(a, 23, r)
	h = np.zeros((S, S), np.float32); gone = h.copy()
	for q, (p, weight) in enumerate(((per, 0.62), (per * 2 + 1, 0.38))):
		px, py = r.random((p, p)), r.random((p, p)); d1, d2, who = cells(S, p, np.random.default_rng(100 + q), X=(X + wx) % 1, Y=(Y + wy) % 1); rg = np.random.default_rng(100 + q); cx, cy = rg.random((p, p)), rg.random((p, p)); J, I = np.divmod(np.arange(p * p), p); ux = ((I + cx.ravel()) / p) * 2 - 1; uy = ((J + cy.ravel()) / p) * 2 - 1; ud = np.hypot(ux, uy); tilt = r.normal(size=(p * p, 2)) * 2.6; lv = r.uniform(0.45, 1.2, p * p)
		cell_in = ud[who] < edge_ * (1.04 if q == 0 else 0.96); prof = np.sqrt(np.clip(1 - (ud[who] / (R * 1.12)) ** 2, 0, 1)); lay = -(0.22 + 0.78 * prof) * lv[who] + (tilt[who, 0] * (x - ux[who]) + tilt[who, 1] * (y - uy[who])) * 0.55; h += weight * np.where(cell_in, np.minimum(lay, -0.02), 0); gone = np.maximum(gone, cell_in * 1.0)
	g = nd.gaussian_filter(gone, S / 1024 * 1.2); return h * deep, g, d, a, x, y, X, Y
def stones(S, r, per, X, Y):
	"""gravel showing in broken concrete: lumpy, of all sizes, many places without any"""
	wx, wy = fbm(S, per, r, 2) * 0.22 / per, fbm(S, per, r, 2) * 0.22 / per; d1, d2, who = cells(S, per, r, X=(X + wx) % 1, Y=(Y + wy) % 1); size = (r.uniform(0.10, 0.52, per * per) * (r.random(per * per) > 0.38))[who] + 1e-3; return np.clip(1 - (d1 / size) ** 2, 0, 1) ** 0.6 * np.minimum(1, size * 2.6), r.uniform(0, 1, per * per)[who]
CON = np.array([0.56, 0.53, 0.49])

if on('crater_a') or on('crater_n'):
	S = 1024; r = np.random.default_rng(52); h, g, d, a, x, y, X, Y = bite(S, r, 0.44, 11, 1.0); st, tone = stones(S, r, 46, X, Y); f = fbm(S, 9, r, 6); fine = fbm(S, 60, r, 3); ck = cracks(S, r, 12, 0.40, 0.97, 15, 0.20, 3); ck2 = nd.gaussian_filter(ck, 1.0); inner = nd.gaussian_filter(g, 10)
	H = h * 84 + g * (4.2 * st + 9.0 * f + 2.2 * fine) - ck2 * 16 * (1 - 0.7 * g); H = nd.gaussian_filter(H, 0.9); n = normal(H, 0.36); lip = nd.gaussian_filter(g, 16) * (1 - g); occ = np.clip(1 + (H - nd.gaussian_filter(H, 18)) * 0.030 + (H - nd.gaussian_filter(H, 5)) * 0.03, 0.12, 1.3)
	col = CON * (0.80 + 0.20 * f[..., None]); col = col * mix(1, 0.62 + 0.6 * tone, smooth(0.05, 0.3, st) * g)[..., None]; col = col * mix(1, 0.25 + 0.75 * occ, g)[..., None] * (1 - 0.42 * np.clip(-h, 0, 1.1))[..., None]; dust = np.clip(lip * 2.4 + 0.6 * np.exp(-((d - 0.52) / 0.13) ** 2) * (0.6 + 0.7 * f), 0, 1); outc = CON * 1.22; col = mix(col, np.broadcast_to(outc, col.shape), (dust * (1 - g))[..., None]); col = col * (1 - 0.80 * ck2 * (1 - 0.7 * g))[..., None]
	al = np.clip(np.maximum(g, np.maximum(ck2 * 1.15 * (1 - smooth(0.80, 0.98, d)), 0.62 * dust * (1 - smooth(0.62, 0.95, d)))), 0, 1); save('crater_a', np.dstack([col, al])); k = np.clip(np.maximum(g, nd.gaussian_filter(ck, 2.5) * 2), 0, 1)[..., None]; save('crater_n', mix(np.array([.5, .5, 1.0]), n, k))
if on('crack_a') or on('crack_n'):
	S = 1024; r = np.random.default_rng(71); h, g, d, a, x, y, X, Y = bite(S, r, 0.13, 23, 0.8, 0.03); f = fbm(S, 9, r, 5); ck = np.maximum(cracks(S, r, 10, 0.05, 0.98, 15, 0.26, 4), 0.8 * cracks(S, r, 15, 0.08, 0.50, 6, 0.16, 5)); c1 = nd.gaussian_filter(ck, 0.9); H = nd.gaussian_filter(h * 30 + g * 4 * fbm(S, 40, r, 3) - c1 * 20, 0.9); n = normal(H, 0.36); chipped = np.clip(nd.gaussian_filter(ck, 5) * 1.6 - c1, 0, 1) * smooth(-0.1, 0.5, f)
	col = np.broadcast_to(CON * 0.95, (S, S, 3)) * (0.85 + 0.2 * f[..., None]); col = mix(col, np.broadcast_to(CON * 1.3, col.shape), (0.7 * chipped)[..., None]); col = col * (1 - 0.86 * c1 * (1 - 0.6 * g))[..., None] * (1 - 0.35 * np.clip(-h, 0, 1))[..., None]; al = np.clip(np.maximum(np.maximum(g, c1 * 1.2), 0.65 * chipped), 0, 1) * (1 - smooth(0.88, 0.99, d)); save('crack_a', np.dstack([col, al])); k = np.clip(np.maximum(g, nd.gaussian_filter(ck, 2.5) * 2), 0, 1)[..., None]; save('crack_n', mix(np.array([.5, .5, 1.0]), n, k))
if on('chip_a') or on('chip_n'):
	S = 512; r = np.random.default_rng(83); h, g, d, a, x, y, X, Y = bite(S, r, 0.40, 9, 0.9, 0.09); st, tone = stones(S, r, 30, X, Y); f = fbm(S, 7, r, 5); ck = cracks(S, r, 7, 0.34, 0.95, 9, 0.22, 1); c1 = nd.gaussian_filter(ck, 0.8); H = nd.gaussian_filter(h * 40 + g * (3 * st + 5 * f) - c1 * 9 * (1 - g), 0.8); n = normal(H, 0.36); occ = mix(1, np.clip(0.45 + 0.55 * (1 + (H - nd.gaussian_filter(H, 9)) * 0.05), 0.15, 1.25), g); dust = np.exp(-((d - 0.5) / 0.15) ** 2) * (0.55 + 0.7 * f) * (1 - g)
	col = CON * (0.90 + 0.22 * f[..., None]) * mix(1, 0.7 + 0.5 * tone, smooth(0.05, 0.3, st) * g)[..., None] * (occ * (1 - 0.40 * np.clip(-h, 0, 1)))[..., None]; col = mix(col, np.broadcast_to(CON * 1.25, col.shape), np.clip(dust, 0, 1)[..., None]) * (1 - 0.8 * c1 * (1 - g))[..., None]; al = np.clip(np.maximum(np.maximum(g, c1 * 1.1), 0.55 * dust), 0, 1) * (1 - smooth(0.85, 0.98, d)); save('chip_a', np.dstack([col, al])); save('chip_n', mix(np.array([.5, .5, 1.0]), n, np.clip(np.maximum(g, nd.gaussian_filter(ck, 2) * 2), 0, 1)[..., None]))
if on('spike_hole_a'):
	S = 512; r = np.random.default_rng(97); x, y, d, a = polar(S); f = fbm(S, 8, r, 5); hexa = np.max([x * np.cos(k * np.pi / 3) + y * np.sin(k * np.pi / 3) for k in range(6)], 0); hole = 1 - smooth(0.165, 0.185, hexa + 0.008 * f); crush = 1 - smooth(0.24, 0.42, d + 0.07 * loop1(a, 9, r) + 0.03 * f); ck = nd.gaussian_filter(cracks(S, r, 9, 0.18, 0.93, 11, 0.24, 2), 0.8); rim = np.exp(-((hexa - 0.205) / 0.022) ** 2)
	col = CON * (0.75 + 0.35 * f[..., None]); col = mix(col, np.broadcast_to(CON * 1.35, col.shape), (0.5 * rim * smooth(-0.2, 0.4, f))[..., None]); col = col * (1 - 0.8 * ck)[..., None]; depth = np.clip((0.19 - hexa) / 0.12, 0, 1); col = mix(col, np.broadcast_to(np.array([.035, .030, .028]), col.shape), np.maximum(hole * (0.55 + 0.45 * depth), 0)[..., None]); al = np.clip(np.maximum(np.maximum(hole, 0.92 * crush), ck * 1.1), 0, 1) * (1 - smooth(0.85, 0.98, d)); save('spike_hole_a', np.dstack([col, al]))
if on('scorch_a'):
	S = 1024; r = np.random.default_rng(113); x, y, d, a = polar(S); f = fbm(S, 5, r, 6); g_ = fbm(S, 23, r, 4); reach = 0.60 + 0.16 * loop1(a, 7, r) + 0.08 * loop1(a, 31, r); st = 0.5 + 0.5 * loop1(a + 0.05 * f, 90, r, 3); soot = np.clip(1.25 * (1 - smooth(0.10, 1.0, d / reach)) + 0.10 * f, 0, 1); rays = np.clip(1 - d / (reach * 1.42), 0, 1) ** 0.7 * smooth(0.48, 0.95, st) * smooth(0.12, 0.35, d); spots = smooth(0.50, 0.62, fbm(S, 40, r, 3) * 0.7 + 0.35 * f + 0.2) * np.clip(1.25 - d / (reach * 1.35), 0, 1); al = np.clip(np.maximum(np.maximum(soot * (0.82 + 0.25 * f + 0.10 * g_), 0.75 * rays), 0.8 * spots), 0, 0.97) * (1 - smooth(0.82, 0.985, d)); ash = np.clip(1 - d / 0.26, 0, 1) * smooth(-0.1, 0.5, g_ + 0.4 * f)
	col = mix(np.broadcast_to(np.array([.050, .040, .034]), (S, S, 3)), np.broadcast_to(np.array([.30, .27, .245]), (S, S, 3)), (0.55 * ash)[..., None]) * (0.85 + 0.35 * g_[..., None]); save('scorch_a', np.dstack([col, al]))
