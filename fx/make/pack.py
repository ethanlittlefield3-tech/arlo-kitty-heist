"""Packs a raw bake from smoke.cpp into the two sheets and a contact sheet.
python3 pack.py out/dust_burst.raw dust_burst W H [fill=0.9] [stretch=0] -> tex/dust_burst_a.png, _b.png, out/dust_burst_look.png"""
import sys, numpy as np
from PIL import Image
from scipy import ndimage as nd

raw, name, W, H = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4])
opt = dict(a.split('=') for a in sys.argv[5:])
fill, cells, S = float(opt.get('fill', 0.92)), int(opt.get('cells', 8)), int(opt.get('px', 256))
stretch = int(opt.get('stretch', 0))      # 1: fit width and height on their own (the cell is not square in the world)
albedo = float(opt.get('albedo', 1.0))
hot, bend = float(opt.get('hot', 1.0)), float(opt.get('bend', 1.0))      # flame: heat = hot * heat ^ bend, to keep the shapes inside the white
foot = float(opt.get('foot', 0.0))        # flame: the lowest part of the cell where it is only starting to burn
f = np.memmap(raw, np.float32, 'r').reshape(-1, H, W, 8)
n = min(len(f), cells * cells)
# what the biggest frame covers
top = np.zeros((H, W), np.float32)
for i in range(n): np.maximum(top, f[i, :, :, 6], out=top)
ys, xs = np.where(top > float(opt.get('thin', 0.02)))   # thin: how faint a wisp still counts for the size (fainter ones may fade at the border)
x0, x1, y0, y1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
if stretch: hx, hy = (x1 - x0) / 2 / fill, (y1 - y0) / 2 / fill
else: hx = hy = max(x1 - x0, y1 - y0) / 2 / fill
print(f'{name}: {n} frames, covers {x1-x0} x {y1-y0} of {W} x {H}, a cell shows {2*hx:.0f} x {2*hy:.0f}; aspect {hx/hy:.2f}; the bottom of the box is {(cy + hy - H) / (2 * hy) * 100:.1f}% up from the lower edge of the cell')
yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
u = cx - hx + (xx + 0.5) / S * 2 * hx - 0.5; v = cy - hy + (yy + 0.5) / S * 2 * hy - 0.5
blur = max(0.0, 0.5 * (2 * hx / S - 1)); blury = max(0.0, 0.5 * (2 * hy / S - 1))
e = np.minimum(np.minimum(xx, S - 1 - xx), np.minimum(yy, S - 1 - yy)); border = np.clip((e - 4) / 10, 0, 1); border = border * border * (3 - 2 * border)
A = np.zeros((S * cells, S * cells, 4), np.uint8); B = A.copy()
def bleed(l, a):
	"""spread the lighting past the edge of the picture (pull the colours down a pyramid, push them back up)"""
	w = np.clip(a / 0.06, 0, 1)[..., None]; pyr = [(l * w, w)]
	while pyr[-1][0].shape[0] > 1:
		c, q = pyr[-1]; k = c.shape[0] // 2; c = c.reshape(k, 2, k, 2, -1).mean((1, 3)); q = q.reshape(k, 2, k, 2, 1).mean((1, 3)); g = np.minimum(1, 2 * q) / np.maximum(q, 1e-6); pyr.append((c * g, q * g))
	c, q = pyr[-1]; up = c / np.maximum(q, 1e-6)
	for c, q in reversed(pyr[:-1]):
		k = c.shape[0]; up = nd.zoom(up, (2, 2, 1), order=1, mode='nearest', grid_mode=True) if k > 2 else np.repeat(np.repeat(up, 2, 0), 2, 1); up = c + (1 - q) * up
	return up
for i in range(n):
	p = np.asarray(f[i]); q = np.empty((S, S, 8), np.float32)
	for c in range(8):
		s = p[..., c]
		if blur > 0.05 or blury > 0.05: s = nd.gaussian_filter(s, (blury, blur))
		q[..., c] = nd.map_coordinates(s, [v, u], order=1, mode='constant')
	a = np.clip(q[..., 6], 0, 1); l = np.concatenate([q[..., :6], q[..., 7:8]], -1) / np.maximum(a, 1e-4)[..., None]
	l = np.clip(bleed(np.clip(l, 0, 1), a), 0, 1) * albedo; a = a * border
	if bend != 1 or hot != 1: l[..., 6] = hot * l[..., 6] ** bend
	if foot > 0: k = np.clip((S - 14 - yy) / (S * foot), 0, 1); k = k * k * (3 - 2 * k); a = a * (0.15 + 0.85 * k); l[..., 6] *= 0.55 + 0.45 * k
	r, c = divmod(i, cells); sl = np.s_[r * S:(r + 1) * S, c * S:(c + 1) * S]
	o = lambda z: (np.clip(z, 0, 1) * 255 + 0.5).astype(np.uint8)
	A[sl] = np.dstack([o(l[..., 0]), o(l[..., 2]), o(l[..., 4]), o(a)]); B[sl] = np.dstack([o(l[..., 1]), o(l[..., 3]), o(l[..., 5]), o(l[..., 6])])
Image.fromarray(A).save(f'tex/{name}_a.png'); Image.fromarray(B).save(f'tex/{name}_b.png')
