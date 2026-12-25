"""The streets, drawn from above: 260 x 260 m, north up. Same numbers as city/plan/layout.gd.
ground_marks: R white paint, G yellow paint, B tar, patches, tyre marks. ground_kind: R dirt, G puddles, B worn concrete."""
import os, sys, math, numpy as np
os.environ['N'] = '1024'
from PIL import Image, ImageDraw, ImageFont, ImageFilter
sys.argv, OUT = [sys.argv[0], '/tmp'], sys.argv[1]
import textures as T
W, P = 260.0, 8192; S = P / W
white, yellow, tar = (Image.new('L', (P, P), 0) for _ in range(3)); dw, dy, dt = map(ImageDraw.Draw, (white, yellow, tar))
X = lambda x: (x + W / 2) * S
def box(d, x0, z0, x1, z1, v=255): d.rectangle([X(min(x0, x1)), X(min(z0, z1)), X(max(x0, x1)), X(max(z0, z1))], fill=v)
def line(d, x0, z0, x1, z1, w=.14, v=255): d.line([X(x0), X(z0), X(x1), X(z1)], fill=v, width=max(1, round(w * S)))
def dash(d, x0, z0, x1, z1, on=3.0, off=4.5, w=.14, v=255):
    L = math.hypot(x1 - x0, z1 - z0); ux, uz = (x1 - x0) / L, (z1 - z0) / L; t = 0
    while t < L: e = min(t + on, L); line(d, x0 + ux * t, z0 + uz * t, x0 + ux * e, z0 + uz * e, w, v); t += on + off
F = lambda m: ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', round(m * S))
def text(d, x, z, s, h, turn=0, squeeze=.55, v=235):
    f = F(h); b = f.getbbox(s); im = Image.new('L', (b[2] + 8, b[3] + 8), 0); ImageDraw.Draw(im).text((4, 4), s, font=f, fill=v)
    im = im.resize((max(1, round(im.width * squeeze)), im.height)).rotate(turn, expand=True)
    tgt = white if d is dw else yellow; at = (round(X(x) - im.width / 2), round(X(z) - im.height / 2)); tgt.paste(255, (at[0], at[1]), im)
def arrow(d, x, z, a, ln=4.2, kind='s'):
    c, s = math.cos(a), math.sin(a); R = lambda p: (X(x + p[0] * c - p[1] * s), X(z + p[0] * s + p[1] * c))
    d.polygon([R(p) for p in [(-ln / 2, -.09), (ln * .12, -.09), (ln * .12, -.36), (ln / 2, 0), (ln * .12, .36), (ln * .12, .09), (-ln / 2, .09)]], fill=235)
def zebra_x(z0, z1, x0, x1):          # crossing for somebody walking along x
    z = z0
    while z < z1 - .3: box(dw, x0, z, x1, z + .55, 240); z += 1.15
def zebra_z(x0, x1, z0, z1):
    x = x0
    while x < x1 - .3: box(dw, x, z0, x + .55, z1, 240); x += 1.15
AV = [(-55, -33), (33, 55)]; ST = [(-66, -44), (58, 80)]      # avenues (x), streets (z)
cross_z = [(-66, -44), (58, 80), (-41, -19)]
def clear(v, spans, pad): return all(v < a - pad or v > b + pad for a, b in spans)
def runs(a, b, spans, pad):
    out, t = [], a
    for s0, s1 in sorted(spans):
        if s0 - pad > t: out.append((t, min(b, s0 - pad)))
        t = max(t, s1 + pad)
    if t < b: out.append((t, b))
    return out
K = 0.0
for x0, x1 in AV:
    m = (x0 + x1) / 2
    for a, b in runs(-130, 130, ST + ([(-41, -19)] if x0 > 0 else [(-44, -16)]), 4.5):
        line(dy, m - .16, a, m - .16, b, .12); line(dy, m + .16, a, m + .16, b, .12)
        for k in (-1, 1):
            dash(dw, m + k * 3.6, a, m + k * 3.6, b); line(dw, m + k * 7.4, a, m + k * 7.4, b, .12, 210)
        t = a + 1.5
        while t < b - 6:                                     # parking along the kerb
            for k in (-1, 1): line(dw, m + k * 7.4, t, m + k * 9.8, t, .10, 200)
            t += 6.2
        for k, q in ((-1, a), (1, b)):
            pass
        arrow(dw, m - 1.9, (a + b) / 2, math.pi / 2); arrow(dw, m - 5.5, (a + b) / 2 + 3, math.pi / 2); arrow(dw, m + 1.9, (a + b) / 2, -math.pi / 2); arrow(dw, m + 5.5, (a + b) / 2 - 3, -math.pi / 2)
for z0, z1 in ST + [(-41, -19)]:
    m = (z0 + z1) / 2; und = z0 == -41
    for a, b in runs(55 if und else -130, 130, AV, 4.5):
        if und:
            for k in (-1, 1): line(dy, a, m + k * 2.0, b, m + k * 2.0, .14); dash(dw, a, m + k * 5.6, b, m + k * 5.6)
        else:
            line(dy, a, m - .16, b, m - .16, .12); line(dy, a, m + .16, b, m + .16, .12)
            for k in (-1, 1):
                dash(dw, a, m + k * 3.6, b, m + k * 3.6); line(dw, a, m + k * 7.4, b, m + k * 7.4, .12, 210); t = a + 1.5
                while t < b - 6: line(dw, t, m + k * 7.4, t, m + k * 9.8, .10, 200); t += 6.2
        arrow(dw, (a + b) / 2, m + (3.6 if und else 1.9), 0); arrow(dw, (a + b) / 2 + 3, m - (3.6 if und else 1.9), math.pi)
for x0, x1 in AV:                                             # junctions: crossings, stop lines, yellow boxes
    for z0, z1 in ST + [(-41, -19)]:
        if z0 == -41 and x0 < 0: continue
        zebra_z(x0 + 1.2, x1 - 1.0, z0 - 4.0, z0 - 1.0) if z0 != -41 else None
        zebra_z(x0 + 1.2, x1 - 1.0, z1 + 1.0, z1 + 4.0)
        if not (x0 > 0 and False): zebra_x(z0 + 1.2, z1 - 1.0, x1 + 1.0, x1 + 4.0)
        if z0 != -41: zebra_x(z0 + 1.2, z1 - 1.0, x0 - 4.0, x0 - 1.0)
        m, n = (x0 + x1) / 2, (z0 + z1) / 2
        box(dw, x0 + 1, z0 - 4.9, m - .4, z0 - 4.5, 240); box(dw, m + .4, z1 + 4.5, x1 - 1, z1 + 4.9, 240); box(dw, x0 - 4.9, n + .4, x0 - 4.5, z1 - 1, 240); box(dw, x1 + 4.5, z0 + 1, x1 + 4.9, n - .4, 240)
        if z0 == 58 or (z0 == -66 and x0 > 0):
            q = 7.0
            for t in np.arange(-2 * q, 2 * q + .1, 2.0):
                for s in (-1, 1):
                    pts = [(u, s * u + t) for u in np.linspace(-q, q, 200) if -q <= s * u + t <= q]
                    if len(pts) > 2: line(dy, m + pts[0][0], n + pts[0][1], m + pts[-1][0], n + pts[-1][1], .12, 220)
            for a in ((-q, -q, q, -q), (q, -q, q, q), (q, q, -q, q), (-q, q, -q, -q)): line(dy, m + a[0], n + a[1], m + a[2], n + a[3], .16)
text(dw, 44 - 5.4, -4, 'KEEP CLEAR', 2.2, 0, .42); text(dw, -44 + 5.4, 40, 'SLOW', 2.6, 0, .6); text(dw, 44 + 5.4, 34, 'BUS STOP', 2.0, 0, .5); text(dw, -86, -51, 'TAXI', 2.2, 0, .8); text(dw, 0, -51, 'STATION', 2.2, 0, .8)
r = np.random.default_rng(4)                                 # patches, manholes, tyre marks, joints
for _ in range(150):
    x, z = r.uniform(-128, 128, 2); inroad = any(a < x < b for a, b in AV) or any(a < z < b for a, b in ST) or (x > 55 and -41 < z < -19)
    if not inroad: continue
    w, h = r.uniform(.8, 3.6), r.uniform(.8, 5.0); v = int(r.uniform(50, 120)); box(dt, x, z, x + w, z + h, v)
    for e in ((x, z, x + w, z), (x + w, z, x + w, z + h), (x + w, z + h, x, z + h), (x, z + h, x, z)): line(dt, *e, .07, 230)
for _ in range(70):
    x, z = r.uniform(-120, 120, 2); a = r.uniform(0, 6.28) if r.random() < .3 else r.choice([0, math.pi / 2]); L = r.uniform(5, 22); k = r.uniform(-.03, .03); v = int(r.uniform(60, 150))
    for off in (-.85, .85):
        pts = []; ang = a; px, pz = x - math.sin(a) * off, z + math.cos(a) * off
        for _i in range(24): pts.append((X(px), X(pz))); px += math.cos(ang) * L / 24; pz += math.sin(ang) * L / 24; ang += k
        dt.line(pts, fill=v, width=round(.24 * S), joint='curve')
for x0, x1 in AV: dash(dt, x0 + 4.0, -130, x0 + 4.0, 130, 60, .2, .05, 210); dash(dt, x1 - 5.2, -130, x1 - 5.2, 130, 44, .2, .05, 210)
for z0, z1 in ST: dash(dt, -130, z0 + 5.0, 130, z0 + 5.0, 52, .2, .05, 210)
def cover(x, z, R=.42):
    c = [X(x) - R * S, X(z) - R * S, X(x) + R * S, X(z) + R * S]; dt.ellipse(c, fill=255); dt.ellipse([c[0] + 3, c[1] + 3, c[2] - 3, c[3] - 3], fill=150)
    for i in range(-3, 4): line(dt, x - R * .7, z + i * .1, x + R * .7, z + i * .1, .03, 230)
for x0, x1 in AV:
    for z in np.arange(-120, 125, 24): cover((x0 + x1) / 2 + 2.2 * (1 if int(z) % 48 else -1), z + 3)
for z0, z1 in ST:
    for x in np.arange(-118, 125, 26): cover(x, (z0 + z1) / 2 + 2.6)
N = 4096
q = [np.asarray(i.resize((N, N), Image.BOX), np.float32) / 255 for i in (white, yellow, tar)]
def big(seed, lo, hi, beta): return np.asarray(Image.fromarray(T.noise(seed, lo, hi, beta)).resize((N, N), Image.BICUBIC))
wear = big(3, 4, 500, .55); fine = np.tile(T.noise(9, 60, 510, .25), (4, 4)); soft = big(5, 2, 40, 1.1)
paint = np.clip(1.02 + .32 * wear + .42 * fine - .10 * soft, 0, 1); q[0] *= paint; q[1] *= paint
stain = np.clip(big(21, 6, 120, 1.0) - .62, 0, 1) * .55
Image.fromarray((np.clip(np.stack([q[0], q[1], np.clip(q[2] + stain, 0, 1)], -1), 0, 1) * 255).astype(np.uint8)).save(OUT + '/ground_marks.webp', quality=88, method=4)
M = 1024
pud = big(31, 3, 70, 1.25)[::4, ::4]; pud = np.clip((pud - .50) * 3.2, 0, 1)
Image.fromarray((np.stack([np.clip(.5 + .5 * soft[::4, ::4], 0, 1), pud, np.clip(.5 + .5 * wear[::4, ::4], 0, 1)], -1) * 255).astype(np.uint8)).save(OUT + '/ground_kind.png')
Image.open(OUT + '/ground_marks.webp').resize((1400, 1400), Image.LANCZOS).save('/tmp/marks.jpg')
