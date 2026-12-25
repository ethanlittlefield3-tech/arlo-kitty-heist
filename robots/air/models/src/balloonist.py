"""The Balloonist: a one-eyed cab with bombs under a fat patched gas bag.  python balloonist.py [--fast] [--shot]

Model space: the origin is the middle of the cab, nose +Y, up +Z. The bag hangs the cab from PIVOT.
"""
import json
import math
import os
import struct
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *  # noqa: F401,F403,E402
from kit import _emit  # noqa: E402



def ring_of(ob, n, start=0.0):
    """n copies round the Z axis, joined."""
    obs = [copy(ob, rot=(0, 0, start + 360.0 * i / n)) for i in range(n)]
    drop(ob)
    return join(obs, "ring")


FAST = "--fast" in sys.argv
SHOT = "--shot" in sys.argv
D = math.radians

# --- The bag's surface ----------------------------------------------------------------------------------------
LY, RX, RZ, CZ = 4.75, 3.1, 2.9, 5.35
PIVOT = (0, 0, 1.5)
GORES = 12
HOOPS = (-0.50, 0.03, 0.55)


def prof(t):
    return max(0.0, 1 - abs(t) ** 2.5) ** (1 / 2.1)


def bag(t, a, bulge=1.0):
    """A point of the bag: t -1 (tail) .. 1 (nose), a = angle from the underside, in radians."""
    r = prof(t)
    seam = abs(math.sin(GORES * a / 2 + math.pi / 2 * (GORES % 2)))
    k = 1 - bulge * 0.085 * (1 - seam ** 0.7) * min(1.0, r * 1.5)
    for h in HOOPS:
        k *= 1 - 0.05 * math.exp(-((t - h) / 0.05) ** 2)
    return Vector((math.sin(a) * RX * r * k, t * LY, CZ - math.cos(a) * RZ * r * k))


def out(t, a, off, bulge=1.0):
    e = 1e-3
    t = max(-0.9985, min(0.9985, t))
    n = (bag(t, a + e, 0) - bag(t, a - e, 0)).cross(bag(t + e, a, 0) - bag(t - e, a, 0)).normalized()
    p = bag(t, a, bulge)
    if n.dot(p - Vector((0, t * LY * 0.6, CZ))) < 0:
        n = -n
    return p + n * off


def shell(grid, thick, base=-0.03, paint=PLATE, wrap=False, bulge=1.0, smooth=50, glow=0.0, name="shell"):
    """A thick skin that lies on the bag. grid[i][j] = (t, a). `wrap` joins the last j to the first."""
    bm = bmesh.new()
    top = [[bm.verts.new(out(t, a, thick, bulge)) for t, a in row] for row in grid]
    low = [[bm.verts.new(out(t, a, base, bulge)) for t, a in row] for row in grid]
    ni, nj = len(grid), len(grid[0])
    mid = Vector((0, 0, CZ))

    def face(vs, away=None):
        vs = [v for i, v in enumerate(vs) if all((v.co - w.co).length > 1e-5 for w in vs[:i])]
        if len(vs) < 3:
            return
        f = bm.faces.new(vs)
        f.normal_update()
        ref = away if away is not None else sum((v.co for v in vs), Vector()) / len(vs) - mid
        if f.normal.dot(ref) < 0:
            f.normal_flip()

    js = range(nj) if wrap else range(nj - 1)
    centre = sum((v.co for r in top for v in r), Vector()) / (ni * nj)
    for i in range(ni - 1):
        for j in js:
            k = (j + 1) % nj
            face([top[i][j], top[i + 1][j], top[i + 1][k], top[i][k]])
    for i, s in ((0, 0), (ni - 1, 1)):
        for j in js:
            k = (j + 1) % nj
            m = (top[i][j].co + top[i][k].co) / 2
            inner = top[1 if i == 0 else ni - 2][j].co
            face([low[i][j], top[i][j], top[i][k], low[i][k]], m - inner)
    if not wrap:
        for j in (0, nj - 1):
            for i in range(ni - 1):
                m = (top[i][j].co + top[i + 1][j].co) / 2
                inner = top[i][1 if j == 0 else nj - 2].co
                face([low[i][j], top[i][j], top[i + 1][j], low[i + 1][j]], m - inner)
    layer = bm.loops.layers.float_color.new("Col")
    for f in bm.faces:
        for l in f.loops:
            l[layer] = (paint / 7.0, glow, 0.0, 1.0)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    from kit import _mat
    me.materials.append(_mat())
    for p in me.polygons:
        p.use_smooth = True
    me.set_sharp_from_angle(angle=D(smooth))
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def span(a, b, n):
    return [a + (b - a) * i / (n - 1) for i in range(n)]


def at_bag(ob, t, a, off=0.0, spin=0.0):
    """Stands an object (made round the origin, facing +Z) on the bag."""
    p = out(t, a, off, 0)
    n = (out(t, a, 0.5, 0) - out(t, a, 0.0, 0)).normalized()
    q = n.to_track_quat("Z", "Y").to_matrix().to_4x4()
    ob.data.transform(Matrix.Translation(p) @ q @ Matrix.Rotation(D(spin), 4, "Z"))
    return ob


def make_bag():
    obs = []
    # Cloth, painted gore by gore.
    nt = 27
    per = 5
    na = GORES * per
    ts = [math.sin(u * math.pi / 2) for u in span(-1, 1, nt)]
    bm = bmesh.new()
    pl = bm.faces.layers.int.new("paint")
    rows = [[bm.verts.new(bag(t, 2 * math.pi * j / na)) for j in range(na)] for t in ts[1:-1]]
    a0 = bm.verts.new(bag(-1, 0))
    a1 = bm.verts.new(bag(1, 0))
    for i in range(len(rows) - 1):
        for j in range(na):
            k = (j + 1) % na
            f = bm.faces.new((rows[i][j], rows[i][k], rows[i + 1][k], rows[i + 1][j]))
            g = j // per
            f[pl] = ACCENT if g % 3 == 1 else CLOTH
    for j in range(na):
        k = (j + 1) % na
        for v, row in ((a0, rows[0]), (a1, rows[-1])):
            f = bm.faces.new((v, row[j], row[k]))
            f[pl] = CLOTH
    obs.append(_emit(bm, "cloth", CLOTH, smooth=75))

    # Steel hoops and the webbing over the seams.
    for h in HOOPS:
        obs.append(shell([[(h + d, 2 * math.pi * j / 36) for j in range(36)] for d in (-0.024, 0.024)], 0.085,
                         paint=PLATE, wrap=True, bulge=0.35, name="hoop"))
        obs.append(shell([[(h + d, 2 * math.pi * j / 36) for j in range(36)] for d in (-0.008, 0.008)], 0.125,
                         paint=STEEL, wrap=True, bulge=0.35, name="hoop"))
        for j in range(GORES):
            b = box((0.24, 0.36, 0.13), bevel=0.0, taper=(0.75, 0.8), paint=HULL)
            obs.append(at_bag(b, h, 2 * math.pi * j / GORES, 0.06))
    for j in range(GORES):
        a = 2 * math.pi * j / GORES
        wide = 0.026
        obs.append(shell([[(t, a - wide / max(0.35, prof(t))), (t, a + wide / max(0.35, prof(t)))] for t in
                          [0.93 * math.sin(u * 1.35) / math.sin(1.35) for u in span(-1, 1, 13)]], 0.035, base=-0.05, paint=RUBBER, name="web"))

    # A painted grin on the nose, low, where it is seen from the street.
    def lip(f):
        """f -1..1 across the mouth -> (middle t, half height)."""
        return 0.735 - 0.235 * f * f, 0.105 * max(0.0, 1 - abs(f) ** 2.6) ** 0.5

    wide = D(74)
    fs = span(-0.985, 0.985, 25)
    obs.append(shell([[(lip(f)[0] + s * lip(f)[1], f * wide) for s in span(-1, 1, 4)] for f in fs], 0.014, base=0.0,
                     paint=RUBBER, name="mouth"))
    teeth = 9
    for side in (-1, 1):
        for i in range(teeth):
            f0 = -0.86 + 1.72 * i / teeth
            f1 = -0.86 + 1.72 * (i + 1) / teeth
            if side < 0:
                f0, f1 = f0 + 0.05, f1 + 0.05
                if f1 > 0.9:
                    continue
            m = (f0 + f1) / 2
            grid = []
            for d in span(0, 1, 3):  # 0 at the gum, 1 at the tip
                row = []
                for e in span(-1, 1, 3):
                    f = m + (f1 - f0) * 0.47 * e * (1 - d) + 1e-4 * e
                    c, h = lip(f)
                    row.append((c + side * h * (1.02 - 1.02 * d), f * wide))
                grid.append(row)
            obs.append(shell(grid, 0.034, base=0.0, paint=MARK, smooth=60, name="tooth"))
    # Eyes to the grin.
    for s in (-1, 1):
        for r, p, h in ((0.115, MARK, 0.022), (0.05, RUBBER, 0.034)):
            c = (0.60 - (0.012 if p == RUBBER else 0), D(103) - (D(3) if p == RUBBER else 0))
            n = 14
            grid = [[(c[0] + r * k * math.cos(2 * math.pi * j / n) * (0.75 if p == MARK else 1),
                      s * (c[1] + r * k * 1.9 * math.sin(2 * math.pi * j / n))) for j in range(n)] for k in (0.02, 0.55, 1)]
            obs.append(shell(grid, h, base=0.0, paint=p, wrap=True, name="eye"))
        # An angry brow of steel over it.
        grid = [[(0.60 + 0.17 * e, s * (D(103) + D(15) + D(9) * (e * -0.9) + D(5) * d)) for d in (0, 1)] for e in span(-1, 1, 6)]
        obs.append(shell(grid, 0.09, base=-0.02, paint=HULL, name="brow"))

    # Patches with stitches.
    for t, a, dt, da, p in ((0.28, 74, 0.080, 10.5, PLATE), (-0.24, -76, 0.100, 9.5, MARK), (-0.70, 45, 0.055, 12, PLATE),
                            (0.27, 165, 0.080, 10, PLATE), (-0.25, 135, 0.090, 10, MARK), (0.27, -134, 0.075, 10.5, PLATE),
                            (-0.23, -44, 0.070, 9.5, PLATE), (0.30, 16, 0.05, 9, ACCENT)):
        obs.append(shell([[(t + u * dt, D(a) + v * D(da)) for v in span(-1, 1, 5)] for u in span(-1, 1, 5)], 0.03,
                         base=0.0, paint=p, name="patch"))
        for k in range(8):
            e = k / 8.0 * 4
            u, v = ((-1 + 2 * (e % 1) + 0.5, -1) if e < 1 else ((1, -1 + 2 * (e % 1) + 0.5) if e < 2 else (
                (1 - 2 * (e % 1) - 0.5, 1) if e < 3 else (-1, 1 - 2 * (e % 1) - 0.5))))
            st = box((0.035, 0.17, 0.03), bevel=0, paint=STEEL)
            obs.append(at_bag(st, t + u * dt, D(a) + v * D(da), 0.03, 90 if int(e) % 2 else 0))

    # Nose cap and tail cone.
    obs.append(shell([[(t, 2 * math.pi * j / 28) for j in range(28)] for t in (0.945, 0.962, 0.978, 0.990, 0.9975)], 0.07,
                     paint=PLATE, wrap=True, bulge=0.0, name="cap"))
    obs.append(shell([[(t, 2 * math.pi * j / 28) for j in range(28)] for t in (0.951, 0.957)], 0.12, paint=STEEL, wrap=True,
                     bulge=0.0, name="cap"))
    for k in range(10):
        obs.append(at_bag(cyl(0.055, 0.06, sides=6, bevel=0.0, paint=STEEL), 0.974, 2 * math.pi * (k + 0.5) / 10, 0.09))
    obs.append(lathe([(0.0, 4.86), (0.16, 4.84), (0.20, 4.74), (0.44, 4.72), (0.44, 4.55), (0, 4.5)][::-1], 16, (0, 0, CZ),
                     (-90, 0, 0), STEEL))
    obs.append(lathe([(0.17, 0.05), (0.23, 0.0), (0.17, -0.05), (0.11, 0.0)], 14, (0, 5.02, CZ), (0, 90, 0), STEEL,
                     closed=True))
    obs.append(shell([[(t, 2 * math.pi * j / 28) for j in range(28)] for t in (-0.9975, -0.988, -0.97, -0.94)], 0.07,
                     paint=PLATE, wrap=True, bulge=0.0, name="cap"))
    obs.append(cyl(0.42, 0.5, (0, -4.95, CZ), (90, 0, 0), r2=0.26, sides=16, paint=HULL))
    # Tail fins: chunky boxes with a striped edge.
    for a in (45, 135, 225, 315):
        fin = plate([(0.55, -4.5), (2.35, -5.55), (3.15, -5.45), (3.35, -4.55), (2.55, -3.2), (1.2, -2.6)], 0.2, (0, 0, -0.1),
                    bevel=0.05, seg=1, paint=HULL)
        rib = box((0.16, 2.5, 0.28), (2.0, -4.2, 0), (0, 0, 33), bevel=0.04, seg=1, paint=PLATE)
        rib2 = box((0.14, 1.9, 0.26), (1.55, -4.35, 0), (0, 0, 70), bevel=0.04, seg=1, paint=PLATE)
        stripes = [plate([(3.02 + 0.03 * k, -5.35 + 0.42 * k), (3.24 + 0.03 * k, -5.33 + 0.42 * k),
                          (3.27 + 0.03 * k, -5.12 + 0.42 * k), (3.05 + 0.03 * k, -5.14 + 0.42 * k)], 0.23, (0, 0, -0.115),
                         bevel=0.0, paint=MARK) for k in range(2)]
        f = join([fin, rib, rib2] + stripes, "fin")
        obs.append(move(f, (0, 0, CZ), (0, a, 0)))
    # Seats for the three valves.
    for t, a in VALVES.values():
        seat = lathe([(0.78, -0.12), (0.78, 0.05), (0.66, 0.13), (0.46, 0.13), (0.46, -0.12)], 20, paint=PLATE, bevel=0.0)
        nuts = bolts([(0.62 * math.cos(k * math.pi / 4), 0.62 * math.sin(k * math.pi / 4), 0.15) for k in range(8)], 0.045,
                     0.05)
        obs.append(at_bag(join([seat, nuts]), t, a, 0.0))
    part("Bag", obs, origin=(0, 0, CZ))


VALVES = {"Valve_T": (0.05, math.pi), "Valve_L": (-0.70, D(-112)), "Valve_R": (-0.70, D(112))}


def make_valves():
    for name, (t, a) in VALVES.items():
        dome = lathe([(0.40, 0.0), (0.40, 0.10), (0.33, 0.24), (0.18, 0.33), (0.0, 0.36)], 18, paint=GLOW, glow=1.0, smooth=60)
        cage = [box((0.07, 0.95, 0.07), (0, 0, 0.42), (0, 0, k * 60), bevel=0.015, seg=1, paint=HULL) for k in range(3)]
        posts = [cyl(0.035, 0.45, (0.44 * math.cos(D(k * 60)), 0.44 * math.sin(D(k * 60)), 0.2), sides=6, bevel=0,
                     paint=STEEL) for k in range(6)]
        wheel = lathe([(0.46, 0.0), (0.51, 0.05), (0.46, 0.10), (0.41, 0.05)], 18, (0, 0, 0.42), paint=STEEL, closed=True)
        hub = cyl(0.1, 0.14, (0, 0, 0.46), sides=8, bevel=0.02, seg=1, paint=PLATE)
        v = join([dome] + cage + posts + [wheel, hub])
        at_bag(v, t, a, 0.08)
        part(name, v, origin=tuple(out(t, a, 0.1, 0)), parent="Bag")


def make_frame():
    """Keel, ropes, load ring and burner: they belong to the bag, the cab swings from the ring."""
    obs = [box((0.42, 4.6, 0.28), (0, 0, 2.42), bevel=0.06, paint=HULL),
           box((0.9, 0.3, 0.2), (0, 1.9, 2.4), bevel=0.05, seg=1, paint=PLATE),
           box((0.9, 0.3, 0.2), (0, -1.9, 2.4), bevel=0.05, seg=1, paint=PLATE),
           box((0.9, 0.3, 0.2), (0, 0.0, 2.4), bevel=0.05, seg=1, paint=PLATE)]
    ring = 0.62
    obs.append(lathe([(ring + 0.1, 0), (ring + 0.05, 0.1), (ring - 0.05, 0.1), (ring - 0.1, 0), (ring - 0.05, -0.1),
                      (ring + 0.05, -0.1)], 20, (0, 0, 1.62), paint=PLATE, closed=True, smooth=20))
    for sx in (-1, 1):
        for t, y in ((0.55, 0.55), (0.03, 0.0), (-0.50, -0.55)):
            for a in (62, 31):
                p = out(t, sx * D(a), 0.08, 0.35)
                q = Vector((sx * math.sqrt(max(0.02, ring * ring - y * y)) * (1.0 if y == 0 else 0.62), y * 0.95, 1.64))
                obs.append(pipe([p, q], 0.032, 6, paint=STEEL))
                obs.append(box((0.12, 0.12, 0.16), tuple(q), bevel=0.02, seg=1, paint=HULL))
    # The burner: can, ring of nozzles, dark cone.
    obs.append(cyl(0.34, 0.34, (0, 0, 1.92), sides=16, paint=ACCENT))
    obs.append(lathe([(0.20, 0), (0.42, 0.36), (0.47, 0.36), (0.26, -0.03)], 16, (0, 0, 2.08), paint=RUBBER, closed=True))
    obs.append(ring_of(cyl(0.05, 0.26, (0.38, 0, 1.95), sides=6, bevel=0, paint=STEEL), 8))
    obs.append(pipe([(0.34, 0.1, 1.9), (0.62, 0.35, 1.95), (0.55, 0.8, 2.2), (0.2, 1.1, 2.36)], 0.055, 7))
    # King pin.
    obs.append(cyl(0.16, 0.5, (0, 0, 1.55), sides=10, paint=STEEL))
    obs.append(both(box((0.62, 0.16, 0.14), (0.33, 0, 1.62), bevel=0.03, seg=1, paint=PLATE)))
    part("Frame", obs, origin=(0, 0, CZ), parent="Bag")


def make_cab():
    obs = []
    body = loft([(-1.38, octa(1.5, 1.15, 0.30, 0, 0.12)), (-1.02, octa(2.15, 1.95, 0.42, 0, 0.12)),
                 (0.12, octa(2.42, 2.22, 0.48, 0, 0.06)), (0.88, octa(2.20, 1.86, 0.42, 0, -0.10)),
                 (1.28, octa(1.62, 1.34, 0.32, 0, -0.18))], bevel=0.06, groove=0.05, depth=-0.022, paint=HULL)
    obs.append(body)
    # Shoulders over the arm joints, a hump and a collar for the king pin.
    obs.append(both(box((0.62, 1.05, 0.85), (1.27, 0.10, 0.42), (0, 14, 0), bevel=0.13, taper=(0.62, 0.8), paint=PLATE)))
    obs.append(both(cyl(0.30, 0.34, (1.42, 0.12, 0.18), (0, 90, 0), sides=14, bevel=0.04, paint=STEEL)))
    obs.append(box((1.35, 1.15, 0.42), (0, -0.55, 1.22), (-8, 0, 0), bevel=0.12, taper=(0.74, 0.74), paint=PLATE))
    obs.append(lathe([(0.46, 1.08), (0.46, 1.24), (0.32, 1.36), (0.20, 1.36), (0.20, 1.08)], 16, (0, 0.05, 0), paint=STEEL,
                     bevel=0.02, seg=1))
    # The porthole eye with its bolts, the brow that frowns over it, and a grille of a mouth.
    ex, ey, ez = 0, 1.26, -0.02
    obs.append(lathe([(0.50, -0.05), (0.50, 0.20), (0.56, 0.27), (0.70, 0.27), (0.78, 0.18), (0.78, -0.05)], 24, (ex, ey, ez),
                     (-90, 0, 0), PLATE, bevel=0.02, seg=1))
    obs.append(bolts([(ex + 0.63 * math.cos(D(22.5 + 45 * k)), ey + 0.29, ez + 0.63 * math.sin(D(22.5 + 45 * k))) for k in
                      range(8)], 0.05, 0.05, "Y"))
    obs.append(ball(0.52, (ex, ey + 0.02, ez), scale=(1, 0.42, 1), sides=18, rings=8, paint=RUBBER))
    obs.append(both(box((1.02, 0.62, 0.20), (0.49, 1.36, 0.60), (-16, -19, -6), bevel=0.055, taper=(0.92, 0.72), paint=HULL)))
    obs.append(both(box((0.52, 0.30, 0.10), (0.56, 1.44, 0.76), (-16, -19, -6), bevel=0.03, seg=1, paint=PLATE)))
    obs.append(box((0.26, 0.46, 0.26), (0, 1.42, 0.47), (-16, 0, 0), bevel=0.06, taper=(0.7, 0.8), paint=PLATE))
    obs.append(vent((1.15, 0.36, 0.14), 5, (0, 1.30, -0.76), (-62, 0, 0), paint=RUBBER, frame=STEEL))
    # Basket: a rail with posts, and sandbags hung on it.
    obs.append(pipe([(1.36, 0.95, -0.52), (1.42, 0.0, -0.50), (1.32, -1.1, -0.50), (0.7, -1.62, -0.50), (-0.7, -1.62, -0.50),
                     (-1.32, -1.1, -0.50), (-1.42, 0.0, -0.50), (-1.36, 0.95, -0.52)], 0.055, 6, paint=STEEL, bend=3))
    for sx in (-1, 1):
        for i, y in enumerate((0.55, 0.02, -0.52, -1.05)):
            z = -0.86 - 0.05 * (i % 2)
            obs.append(ball(0.21, (sx * (1.42 - 0.02 * i), y, z), (0, 0, 12 * i), (0.8, 1.0, 1.35), 9, 6, CLOTH))
            obs.append(cyl(0.075, 0.12, (sx * (1.42 - 0.02 * i), y, z + 0.30), sides=7, bevel=0.0, paint=ACCENT))
    # Gas bottles, chimney, levers, lamp bracket.
    for s in (-1, 1):
        obs.append(lathe([(0, -0.72), (0.16, -0.68), (0.27, -0.55), (0.27, 0.50), (0.16, 0.64), (0.07, 0.66), (0.07, 0.80),
                          (0, 0.80)], 14, (s * 0.72, -1.52, 0.30), (0, 0, 0), ACCENT if s > 0 else PLATE, smooth=40))
        for z in (0.0, 0.62):
            obs.append(cyl(0.30, 0.09, (s * 0.72, -1.52, z), sides=14, bevel=0.0, paint=STEEL))
        obs.append(pipe([(s * 0.72, -1.52, 1.08), (s * 0.70, -1.30, 1.30), (s * 0.45, -0.75, 1.36)], 0.045, 7))
    obs.append(lathe([(0.13, 0), (0.13, 0.62), (0.18, 0.64), (0.18, 0.74), (0.11, 0.74), (0.11, 0.05)], 12, (-0.78, -0.55, 1.05),
                     (6, -10, 0), HULL, bevel=0.0))
    obs.append(cyl(0.24, 0.07, (-0.92, -0.62, 1.90), (6, -10, 0), sides=12, bevel=0.02, seg=1, paint=STEEL))
    for k in range(3):
        obs.append(cyl(0.022, 0.42, (0.62 + 0.13 * k, 0.72, 1.02), (18 - 14 * k, 8, 0), sides=6, bevel=0, paint=STEEL))
        obs.append(ball(0.055, (0.65 + 0.13 * k, 0.65 + 0.055 * k, 1.24), sides=8, rings=6, paint=MARK if k else ACCENT))
    obs.append(box((0.62, 0.34, 0.16), (0.75, 0.72, 0.86), (-14, 0, 0), bevel=0.04, seg=1, paint=PLATE))
    # Hazard stripes on the chest.
    for s in (-1, 1):
        for k in range(3):
            obs.append(plate([(0, 0), (0.13, 0), (0.30, 0.42), (0.17, 0.42)], 0.02, (s * (1.215 - 0.0 * k), -0.20 - 0.26 * k,
                             -0.34), (90, 0, 90), bevel=0.0, paint=MARK))
    # The hatch the new bombs slide out of.
    obs.append(box((1.0, 1.2, 0.16), (0, -0.15, -1.07), bevel=0.04, seg=1, paint=PLATE))
    part("Cab", obs)

    # Its light: balloonist_eye.gdshader draws the iris on it.
    pupil = join([lathe([(0.0, 0.12), (0.13, 0.105), (0.22, 0.06), (0.26, 0.0), (0, -0.02)][::-1], 20, paint=MARK, smooth=60)])
    move(pupil, (0, 0, 0), (-90, 0, 0))
    move(pupil, (ex, ey + 0.20, ez))
    part("Pupil", pupil, origin=(ex, ey + 0.20, ez), parent="Cab")


CLAMPS = [(sx * 0.70, y, -1.36) for y in (0.86, -0.86) for sx in (-1, 1)]


def make_rack():
    obs = [both(box((0.24, 3.5, 0.20), (0.70, 0, -1.22), bevel=0.04, paint=HULL)),
           both(box((0.38, 3.3, 0.05), (0.70, 0, -1.32), bevel=0.01, seg=1, paint=STEEL))]
    for y in (1.45, 0.0, -1.45):
        obs.append(box((1.5, 0.18, 0.14), (0, y, -1.18), bevel=0.03, seg=1, paint=PLATE))
    for x, y, z in CLAMPS:
        s = 1 if x > 0 else -1
        obs.append(box((0.36, 0.42, 0.24), (x, y, z + 0.0), bevel=0.05, seg=1, paint=PLATE))
        obs.append(both(box((0.07, 0.16, 0.26), (0.13, 0, 0), (0, 14, 0), bevel=0.02, seg=1, paint=STEEL)))
        move(obs[-1], (x, y, z - 0.20))
        obs.append(cyl(0.095, 0.07, (x + s * 0.20, y, z + 0.01), (0, 90, 0), sides=12, bevel=0.015, seg=1, paint=GLOW, glow=1.0))
        obs.append(lathe([(0.10, 0.0), (0.15, 0.0), (0.15, 0.08), (0.10, 0.08)], 12, (x + s * 0.17, y, z + 0.01), (0, s * 90, 0),
                         HULL, closed=True))
    part("Rack", obs, origin=(0, 0, -1.2), parent="Cab")


SHOULDER, UPPER, FORE = (1.62, 0.12, 0.18), 1.55, 1.45


def make_arms():
    """Both arms are drawn hanging straight down from their hinge, so the code can aim them."""
    x, y, z = SHOULDER
    up = [cyl(0.25, 0.36, (x, y, z), (0, 90, 0), sides=14, bevel=0.03, seg=1, paint=PLATE),
          box((0.30, 0.42, UPPER - 0.2), (x, y, z - UPPER / 2), bevel=0.06, taper=(1.0, 1.0), paint=HULL),
          box((0.34, 0.26, 0.62), (x, y + 0.16, z - 0.55), bevel=0.05, seg=1, paint=PLATE),
          cyl(0.055, 0.85, (x, y - 0.27, z - 0.62), sides=8, bevel=0.01, seg=1, paint=STEEL),
          cyl(0.085, 0.45, (x, y - 0.27, z - 0.42), sides=8, bevel=0.01, seg=1, paint=ACCENT),
          cyl(0.19, 0.40, (x, y, z - UPPER), (0, 90, 0), sides=12, bevel=0.03, seg=1, paint=STEEL)]
    up = join(up)
    ez = z - UPPER
    fo = [box((0.24, 0.30, FORE - 0.5), (x, y, ez - (FORE - 0.35) / 2), bevel=0.05, paint=HULL, taper=(1.15, 1.2)),
          box((0.28, 0.12, 0.55), (x, y + 0.15, ez - 0.45), bevel=0.03, seg=1, paint=MARK),
          cyl(0.16, 0.20, (x, y, ez - FORE + 0.42), sides=12, bevel=0.03, seg=1, paint=STEEL),
          cyl(0.25, 0.14, (x, y, ez - FORE + 0.28), sides=12, bevel=0.03, seg=1, paint=PLATE),
          pipe([(x - 0.12, y - 0.12, ez - 0.05), (x - 0.2, y - 0.24, ez - 0.4), (x - 0.12, y - 0.14, ez - 0.85)], 0.035, 6)]
    for k in range(3):
        a = D(90 + 120 * k)
        f1 = box((0.13, 0.10, 0.34), (0.24, 0, -0.08), (0, 40, 0), bevel=0.025, seg=1, paint=PLATE)
        f2 = box((0.11, 0.09, 0.36), (0.33, 0, -0.34), (0, -16, 0), bevel=0.02, seg=1, taper=(1.2, 1.1), paint=STEEL)
        f = join([f1, f2])
        move(f, (0, 0, 0), (0, 0, math.degrees(a)))
        fo.append(move(f, (x, y, ez - FORE + 0.22)))
    fo = join(fo)
    ul, fl = mirror(up), mirror(fo)
    part("Upper_R", up, origin=(x, y, z), parent="Cab")
    part("Fore_R", fo, origin=(x, y, ez), parent="Upper_R")
    part("Upper_L", ul, origin=(-x, y, z), parent="Cab")
    part("Fore_L", fl, origin=(-x, y, ez), parent="Upper_L")


def make_fans():
    c = (1.95, -1.35, 0.55)
    duct = [lathe([(0.52, -0.22), (0.62, -0.22), (0.68, -0.08), (0.66, 0.20), (0.56, 0.24), (0.50, 0.10)], 24, paint=HULL,
                  closed=True, smooth=32),
            lathe([(0.685, -0.03), (0.70, 0.0), (0.70, 0.08), (0.685, 0.11)], 24, paint=MARK, closed=True)]
    duct += [box((1.02, 0.08, 0.14), (0, 0, -0.08), (0, 0, 60 * k), bevel=0.02, seg=1, paint=PLATE) for k in range(3)]
    duct += [cyl(0.15, 0.30, (0, 0, -0.06), sides=12, bevel=0.03, seg=1, paint=PLATE)]
    d = join(duct)
    move(d, (0, 0, 0), (-90, 0, 0))
    arm = box((0.75, 0.16, 0.18), (-0.90, 0.05, -0.05), (0, -8, 0), bevel=0.04, seg=1, paint=PLATE)
    d = join([d, arm])
    move(d, c)
    blade = plate([(0.10, -0.05), (0.48, -0.11), (0.47, 0.10), (0.10, 0.06)], 0.025, (0, 0, 0.10), (24, 0, 0), bevel=0.0,
                  paint=STEEL)
    pr = join([ring_of(blade, 5), cyl(0.11, 0.12, (0, 0, 0.12), r2=0.05, sides=10, bevel=0.02, seg=1, paint=STEEL)])
    move(pr, (0, 0, 0), (-90, 0, 0))
    move(pr, c)
    dl, pl = mirror(d), mirror(pr)
    part("Fan_R", d, origin=c, parent="Cab")
    part("Prop_R", pr, origin=c, parent="Fan_R")
    m = (-c[0], c[1], c[2])
    part("Fan_L", dl, origin=m, parent="Cab")
    part("Prop_L", pl, origin=m, parent="Fan_L")


def make_bomb():
    """A fat iron egg that hangs by its lug. Its origin is its middle, far off to the side while it is baked."""
    o = (7.5, 0, -1.0)
    obs = [lathe([(0.0, -0.60), (0.10, -0.60), (0.12, -0.52), (0.30, -0.45), (0.46, -0.27), (0.53, -0.02), (0.50, 0.20),
                  (0.38, 0.38), (0.24, 0.46), (0.20, 0.50), (0.0, 0.50)], 16, paint=HULL, smooth=45),
           lathe([(0.52, -0.10), (0.575, -0.08), (0.575, 0.08), (0.52, 0.10)], 16, paint=MARK, closed=True),
           lathe([(0.40, -0.36), (0.45, -0.38), (0.50, -0.26), (0.45, -0.24)], 16, paint=STEEL, closed=True),
           lathe([(0.0, -0.70), (0.07, -0.69), (0.10, -0.62), (0.10, -0.55), (0, -0.55)], 8, paint=STEEL),
           lathe([(0.10, 0.48), (0.15, 0.50), (0.15, 0.58), (0.10, 0.60)], 10, paint=STEEL, closed=True)]
    for k in range(4):
        f = plate([(0.20, 0.0), (0.46, 0.10), (0.46, 0.40), (0.30, 0.40), (0.14, 0.26)], 0.05, (0, 0, 0), bevel=0.012, seg=1,
                  paint=PLATE)
        move(f, (0, 0.025, 0.26), (90, 0, 0))
        obs.append(move(f, rot=(0, 0, 45 + 90 * k)))
    # The lug it hangs by, and the seat of its red lamp.
    lug = lathe([(0.10, 0.03), (0.16, 0.03), (0.16, -0.03), (0.10, -0.03)], 12, paint=STEEL, closed=True)
    obs.append(move(lug, (0, 0, 0.66), (90, 0, 0)))
    obs.append(bolts([(0.575 * math.cos(D(60 * k)), 0.575 * math.sin(D(60 * k)), 0) for k in range(6)], 0.04, 0.05, "Z"))
    seat = lathe([(0.075, 0.0), (0.135, 0.0), (0.115, 0.07), (0.075, 0.07)], 12, paint=STEEL, closed=True)
    obs.append(move(seat, (0, 0.42, 0.26), (-60, 0, 0)))
    lamp = lathe([(0.0, 0.11), (0.05, 0.10), (0.085, 0.05), (0.085, 0.0)][::-1], 10, paint=GLOW, glow=1.0, smooth=60)
    obs.append(move(lamp, (0, 0.42, 0.26), (-60, 0, 0)))
    b = join(obs)
    move(b, o)
    part("Bomb", b, origin=o)


def fix_colors(path):
    """The exporter puts a plain white COLOR_0 in front of ours, and Godot reads only the first."""
    d = open(path, "rb").read()
    n = struct.unpack("<I", d[12:16])[0]
    j = json.loads(d[20:20 + n])
    rest = d[20 + n:]
    for m in j["meshes"]:
        for p in m["primitives"]:
            a = p["attributes"]
            if "COLOR_1" in a:
                a["COLOR_0"] = a.pop("COLOR_1")
    t = json.dumps(j, separators=(",", ":")).encode()
    t += b" " * (-len(t) % 4)
    open(path, "wb").write(struct.pack("<4sII", b"glTF", 2, 20 + len(t) + len(rest))
                           + struct.pack("<I4s", len(t), b"JSON") + t + rest)


reset()
make_bag()
make_valves()
make_frame()
make_cab()
make_rack()
make_arms()
make_fans()
make_bomb()
if "--count" in sys.argv:
    from kit import tris
    print("TRIS", sum(tris().values()), tris())
elif SHOT:
    from kit import _place_parts, _parts
    from kit import tris
    _place_parts(world=True)
    t = tris()
    print("TRIS", sum(t.values()), t)
    d = "/tmp/bal"
    os.makedirs(d, exist_ok=True)
    # Arms bent the way the game holds them, bombs on their clamps (for the picture only).
    bo, _, _ = _parts["Bomb"]
    for i, (x, y, z) in enumerate(CLAMPS):
        o = bo.copy()
        bpy.context.scene.collection.objects.link(o)
        o.location = (x, y, z - 0.90)
    bo.hide_render = True
    for s, n in ((1, "R"), (-1, "L")):
        u, at, _ = _parts["Upper_" + n]
        f, fat, _ = _parts["Fore_" + n]
        u.rotation_euler = (D(48), 0, D(-s * 14))
        bpy.context.view_layer.update()
        f.location = u.matrix_world @ Vector((0, 0, -UPPER))
        f.rotation_euler = (D(118), 0, D(s * 26))
    v = {"front": ((0.75, 1.5, -0.35), 1.0), "side": ((1.6, 0.15, -0.05), 1.0), "below": ((0.35, 0.8, -1.3), 1.0),
         "rear": ((-0.9, -1.4, 0.55), 1.0)}
    only = [a for a in sys.argv if a in v] or list(v)
    for n in only:
        preview(d + "/" + n + ".png", v[n][0], (900, 760), 20, v[n][1])
    if "cab" in sys.argv or len(only) == 4:
        preview(d + "/cab.png", (0.9, 1.5, -0.25), (900, 760), 24, 2.4, target=(0, 0, -0.35))
else:
    finish("balloonist", size=512 if FAST else 1024, samples=8 if FAST else 24, ao=0.9, edge=0.03)
    fix_colors(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "balloonist.glb"))
