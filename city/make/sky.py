"""The evening sky, made ready for the game from Poly Haven's `evening_road_01_puresky` (CC0).
    python3 sky.py <evening_road_01_puresky_4k.hdr> <out.exr>
Only the half above the horizon is kept: 4096 x 1024, the sun in the middle of the picture. The glow of
the sun is lifted from 16.4 to 21.7 degrees, where the game's sun stands (CityLayout.SUN_FROM), and the
whole is graded from a white afternoon to a golden one."""
import sys, numpy as np, cv2, OpenEXR
W, H, U, E0, E1 = 4096, 1024, 0.6187, 16.4, 21.74

def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)

src = cv2.imread(sys.argv[1], cv2.IMREAD_UNCHANGED)[..., ::-1].astype(np.float32)
src = np.roll(src, int(round((0.5 - U) * W)), 1)
e = (H - np.arange(H) - .5) / H * 90                      # what each row of the new picture looks up to
x = e / 90; k = (E1 - E0) / ((E1 / 90) * (1 - E1 / 90) ** 2)
s = e - k * x * (1 - x) ** 2                              # and where the photograph has that
my = np.repeat(((90 - s) / 90 * H - .5)[:, None], W, 1).astype(np.float32); mx = np.repeat(np.arange(W, dtype=np.float32)[None], H, 0)
pad = 8; a = np.concatenate([src[:, -pad:], src, src[:, :pad]], 1)
a = cv2.remap(a, mx + pad, my, cv2.INTER_CUBIC, borderMode=cv2.BORDER_REPLICATE); a = np.maximum(a, 0.0)

az = (np.arange(W) + .5) / W * 2 * np.pi - np.pi; el = np.radians(e)
sun = np.array([np.sin(np.radians(E1)), np.cos(np.radians(E1))])
c = np.sin(el)[:, None] * sun[0] + np.cos(el)[:, None] * sun[1] * np.cos(az)[None]          # cosine to the sun
side = np.cos(az)[None] * .5 + .5; up = np.sin(el)[:, None]
lum = a @ np.array([.2126, .7152, .0722], np.float32)
cloud = 1 - smooth(.10, .48, (a.max(-1) - a.min(-1)) / np.maximum(a.max(-1), 1e-4))           # white is cloud, blue is sky

near = smooth(.55, 1.0, c) ** 1.4; low = np.exp(-up * 5.0)
blue = np.stack([.74 - .10 * up + 0 * lum, .86 - .05 * up + 0 * lum, 1.0 + 0 * lum], -1) * .72
gold = np.array([1.24, .74, .37], np.float32); cream = np.array([1.05, .85, .70], np.float32); rose = np.array([.94, .80, .79], np.float32)
t = np.clip(near * 1.0 + low * side ** 2 * .75, 0, 1)[..., None]
warm = (rose * (1 - side[..., None]) + cream * side[..., None]) * (1 - t) + gold * t
g = blue * (1 - cloud[..., None]) + warm * cloud[..., None]
g = g * (1 - (low * side)[..., None] * .55) + warm * (low * side)[..., None] * .55
out = a * g
# contrast in the clouds, softly; the glow keeps its strength
l2 = out @ np.array([.2126, .7152, .0722], np.float32); f = np.where(l2 > 0, (np.maximum(l2, 1e-4) / .8) ** .14, 1); out = out * np.clip(f, .7, 1.45)[..., None]
# the brightest part keeps its gold on the screen only if it does not burn out
m = out.max(-1); out = out * (np.where(m > 2.6, 2.6 + (m - 2.6) * .38, m) / np.maximum(m, 1e-4))[..., None]
out = np.minimum(out, 24.0).astype(np.float16)
with OpenEXR.File({"compression": OpenEXR.PIZ_COMPRESSION, "type": OpenEXR.scanlineimage}, {"RGB": out}) as f: f.write(sys.argv[2])
if len(sys.argv) > 3:
    o = cv2.resize(out.astype(np.float32), (1800, 450), interpolation=cv2.INTER_AREA) * float(sys.argv[4] if len(sys.argv) > 4 else .6); o = o * (1 + o / 16) / (1 + o)
    cv2.imwrite(sys.argv[3], (np.clip(o, 0, 1) ** (1 / 2.2) * 255).astype(np.uint8)[..., ::-1], [1, 90])
