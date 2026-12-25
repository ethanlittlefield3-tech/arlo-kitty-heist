"""How the game lights a sheet: python3 look.py tex/dust_burst out/look.png [kind=dust|smoke|fire] [frames=0,2,4,...] [zoom=1]"""
import sys, numpy as np
from PIL import Image
base, out = sys.argv[1], sys.argv[2]; opt = dict(a.split('=') for a in sys.argv[3:]); kind = opt.get('kind', 'dust'); S = int(opt.get('px', 256)); wide = float(opt.get('aspect', 1))
a = np.asarray(Image.open(base + '_a.png')).astype(np.float32) / 255; b = np.asarray(Image.open(base + '_b.png')).astype(np.float32) / 255
fr = [int(x) for x in opt.get('frames', '0,1,2,3,4,6,8,11,15,20,26,32,38,45,52,60').split(',')]; cols = int(opt.get('cols', 4)); rows = (len(fr) + cols - 1) // cols
sun = np.array([1.0, 0.70, 0.42]) * float(opt.get('sun', 2.6)); sky = np.array([0.42, 0.50, 0.66]) * 0.62; bounce = np.array([0.55, 0.42, 0.33]) * 0.30
d = np.array([0.62, 0.36, -0.70]); d /= np.linalg.norm(d)      # towards the sun: right, a little up, behind the cloud
alb = {'dust': np.array([0.80, 0.75, 0.69]), 'smoke': np.array([0.30, 0.29, 0.29]), 'fire': np.array([0.16, 0.15, 0.15]), 'water': np.array([0.95, 0.97, 1.0])}[kind]
def ramp(h):
	k = np.array([0, .18, .38, .58, .78, 1.0]); c = np.array([[0, 0, 0], [.35, .03, .0], [1.6, .28, .03], [4.2, 1.25, .18], [7, 3.6, 1.0], [10, 8, 5]]); return np.stack([np.interp(h, k, c[:, i]) for i in range(3)], -1)
def shade(i):
	r, c = divmod(i, 8); s = np.s_[r * S:(r + 1) * S, c * S:(c + 1) * S]; p, q = a[s], b[s]
	w = d * d; L = w[0] * (p[..., 0] if d[0] > 0 else q[..., 0]) + w[1] * (p[..., 1] if d[1] > 0 else q[..., 1]) + w[2] * (p[..., 2] if d[2] < 0 else q[..., 2])
	amb = (p[..., 0] + q[..., 0] + p[..., 2] + q[..., 2]) / 4
	col = alb * (sun * L[..., None] + sky * (0.45 * p[..., 1] + 0.55 * amb)[..., None] + bounce * q[..., 1][..., None]); return col + ramp(q[..., 3]), p[..., 3:4]
def tone(x): x = np.maximum(x, 0); return np.clip((x * (2.51 * x + .03)) / (x * (2.43 * x + .59) + .14), 0, 1) ** (1 / 2.2)
def sheet(bg):
	im = np.zeros((rows * S, cols * S, 3))
	for n, i in enumerate(fr):
		c, al = shade(i); y, x = divmod(n, cols); g = bg(S); im[y * S:(y + 1) * S, x * S:(x + 1) * S] = tone(c * al * 0.55 + g * (1 - al) * 0.55)
	return im
grey = lambda S: np.full((S, S, 3), 0.20); t = np.linspace(0, 1, S)[:, None, None]
gold = lambda S: np.broadcast_to(np.array([.20, .30, .52]) * (1 - t) + np.array([1.5, .85, .42]) * t, (S, S, 3))
im = np.concatenate([sheet(grey), sheet(gold)], 1); im = Image.fromarray((im * 255).astype(np.uint8)); 
if wide != 1: im = im.resize((int(im.width * wide), im.height))
z = float(opt.get('zoom', 1)); im = im.resize((int(im.width * z), int(im.height * z)), Image.LANCZOS) if z != 1 else im; im.save(out)
