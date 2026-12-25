"""The Hive Truck, piece by piece, with the shared robot kit (robots/air/models/src/kit.py).

    python3 robots/ground/models/src/hive_truck.py             writes ../hive_truck.glb and ../hive_truck_mask.png
    python3 robots/ground/models/src/hive_truck.py --look DIR  only pictures of it, put together

A truck that something has moved into: honeycomb grows in its box and shines through every hole. The nose
is +Y and up is +Z (Godot: -Z and +Y), the street is at 0. Every piece has its origin where
robots/ground/hive_truck.gd has it (`AT`), here with y and z swapped.
"""
import math
import os
import random
import sys

import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from paver import *  # noqa: E402,F403
from kit import _emit, _parts, _place  # noqa: E402
import bmesh  # noqa: E402

AT = {
    "chassis": (0, 0, 1.3), "hive": (0, -1.35, 1.6), "door": (0, -4.47, 1.75), "nest": (0, -3.65, 3.0), "plow": (0, 4.9, 0.95),
    "grille": (0, 4.72, 2.25), "engine": (0, 4.0, 2.2), "jack": (1.25, 1.2, 1.3), "eye": (0, 3.0, 3.5), "wheel": (1.45, 3.3, 0.78),
}
AXLES = (3.3, -1.5, -3.3)
RING = [(1.6, 2.02), (1.6, 3.98), (1.06, 4.36), (-1.06, 4.36), (-1.6, 3.98), (-1.6, 2.02), (-1.06, 1.64), (1.06, 1.64)]
rnd = random.Random(7)


# ------------------------------------------------------------------------------------------------ shapes of its own


def cell(r, deep, at, look, glow=0.0, wall=0.045, paint=PLATE, floor=0.35, sides=6, turn=0.0):
    """A cell of the comb: a six-sided tube that opens towards `look`, light at its bottom."""
    o = [lathe([(r - wall, 0.0), (r, 0.0), (r, deep), (r - wall, deep)], sides, paint=paint, closed=True)]
    o.append(cyl(r - wall * 0.5, 0.03, (0, 0, deep * floor), sides=sides, bevel=0, paint=GLOW if glow > 0 else RUBBER, glow=glow))
    ob = join(o, "cell")
    ob.data.transform(Matrix.Rotation(math.radians(turn), 4, "Z"))
    ob.data.transform(Vector(look).to_track_quat("Z", "Y").to_matrix().to_4x4())
    return move(ob, at)


def comb(cols, rows, r, at, look, across_, up, deep=0.3, glow=(0.12, 0.5), gone=0.12):
    """Cells side by side on a wall. `at` is its middle, `across_` and `up` lie in the wall. A few are shut, a few broken out."""
    at, a, u = Vector(at), Vector(across_).normalized(), Vector(up).normalized()
    o = []
    dx, dy = r * math.sqrt(3), r * 1.5
    for j in range(rows):
        for i in range(cols):
            if rnd.random() < gone:
                continue
            p = at + a * ((i - (cols - 1) / 2 + 0.5 * (j % 2) - 0.25) * dx) + u * ((j - (rows - 1) / 2) * dy)
            d = deep * rnd.uniform(0.75, 1.15)
            g = 0.0 if rnd.random() < 0.22 else rnd.uniform(*glow)
            c = lathe([(r * 0.87, 0.0), (r * 0.98, 0.0), (r * 0.98, d), (r * 0.87, d)], 6, paint=PLATE if rnd.random() < 0.7 else HULL, closed=True)
            f = cyl(r * 0.93, 0.02, (0, 0, d * 0.4), sides=6, bevel=0, paint=GLOW if g else RUBBER, glow=g)
            c = join([c, f], "cell")
            m = Matrix((a, u, a.cross(u))).transposed().to_4x4()
            if a.cross(u).dot(Vector(look)) < 0:
                m = Matrix((-a, u, (-a).cross(u))).transposed().to_4x4()
            c.data.transform(Matrix.Rotation(math.radians(30), 4, "Z"))
            c.data.transform(m)
            o.append(move(c, p))
    return o


def pillow(corners, nx, ny, puff, thick=0.05, paint=PLATE, inset=0.03):
    """A sheet of steel over four corners (in order round it), pushed out from inside: a cushion."""
    p = [Vector(c) for c in corners]
    mid = sum(p, Vector()) / 4
    p = [c + (mid - c).normalized() * inset for c in p]
    n = (p[1] - p[0]).cross(p[3] - p[0]).normalized()
    bm = bmesh.new()
    top, low = [], []
    for j in range(ny + 1):
        for i in range(nx + 1):
            u, v = i / nx, j / ny
            q = (p[0] * (1 - u) + p[1] * u) * (1 - v) + (p[3] * (1 - u) + p[2] * u) * v
            top.append(bm.verts.new(q + n * (thick + puff * (math.sin(math.pi * u) * math.sin(math.pi * v)) ** 0.6)))
            low.append((i, j, q))
    w = nx + 1
    for j in range(ny):
        for i in range(nx):
            k = j * w + i
            bm.faces.new((top[k], top[k + 1], top[k + 1 + w], top[k + w]))
    rim = [(i, 0) for i in range(nx)] + [(nx, j) for j in range(ny)] + [(i, ny) for i in range(nx, 0, -1)] + [(0, j) for j in range(ny, 0, -1)]
    base = [bm.verts.new(low[j * w + i][2]) for i, j in rim]
    m = len(rim)
    for k in range(m):
        i, j = rim[k]
        i2, j2 = rim[(k + 1) % m]
        bm.faces.new((base[k], base[(k + 1) % m], top[j2 * w + i2], top[j * w + i]))
    bm.faces.new(base[::-1])
    return _emit(bm, "pillow", paint, smooth=50)


def hoop(y, wide=0.2, thick=0.13, paint=HULL, out=0.05, only=range(8)):
    """A rib round the box: eight beams on the corners of RING."""
    o = []
    k = 1.0 + out / 1.6
    pts = [(x * k, y, 3.0 + (z - 3.0) * k) for x, z in RING]
    for i in only:
        a, b = Vector(pts[i]), Vector(pts[(i + 1) % 8])
        d = (b - a).normalized() * thick * 0.28
        o.append(beam(a - d, b + d, wide, thick, paint, 0.03))
    # beam() lays its width along the machine only where the piece stands upright; that is true for all eight here.
    return o


# ------------------------------------------------------------------------------------------------ the pieces


def chassis():
    o = []
    # Two rails, cross members, a shaft down to the axles.
    for s in (-1, 1):
        o.append(box((0.16, 8.9, 0.34), (s * 0.62, -0.1, 1.24), bevel=0.025, seg=1, paint=HULL))
        o.append(box((0.26, 8.9, 0.05), (s * 0.62, -0.1, 1.42), bevel=0.012, seg=1, paint=PLATE))
        o.append(box((0.26, 8.9, 0.05), (s * 0.62, -0.1, 1.06), bevel=0.012, seg=1, paint=PLATE))
        o.append(bolts([(s * 0.71, y, 1.24) for y in row(12, -4.2, 2.4)], 0.03, 0.03, "X" if s > 0 else "-X"))
    for y in (-4.3, -2.4, -0.4, 0.9, 2.3, 4.2):
        o.append(box((1.3, 0.2, 0.22), (0, y, 1.24), bevel=0.03, seg=1, paint=PLATE))
    for y in AXLES:
        o.append(cyl(0.13, 2.5, (0, y, 0.78), (0, 90, 0), sides=12, bevel=0.0, paint=STEEL))
        o.append(ball(0.3, (0.0, y, 0.78), scale=(1, 0.9, 1), sides=14, rings=8, paint=HULL))
        for s in (-1, 1):
            # Leaf springs and a damper.
            for k in range(3):
                o.append(box((0.12, 1.2 - 0.3 * k, 0.04), (s * 0.84, y, 0.92 + 0.05 * k), bevel=0.0, paint=STEEL))
            o.append(piston((s * 0.98, y + 0.18, 0.84), (s * 0.8, y + 0.42, 1.4), 0.055, 0.5))
    o.append(cyl(0.08, 6.4, (0, 0.1, 0.92), (90, 0, 0), sides=10, bevel=0.0, paint=STEEL))
    # The bed the box lies on: five saddles.
    for y in (-4.0, -2.7, -1.35, 0.0, 1.2):
        o.append(box((1.7, 0.22, 0.13), (0, y, 1.5), bevel=0.025, seg=1, paint=STEEL))

    # The cab: a dark block, open in front for the engine, a brow over a row of narrow windows.
    o.append(loft([(1.98, octa(2.7, 1.8, 0.28, cz=2.42)), (2.2, octa(2.94, 2.02, 0.3, cz=2.42)), (3.42, octa(2.94, 2.02, 0.3, cz=2.42))],
                  bevel=0.05, groove=0.05, depth=-0.025, paint=HULL))
    for s in (-1, 1):
        cheek = [(3.4, 1.42), (4.62, 1.42), (4.74, 1.6), (4.74, 2.5), (4.5, 2.96), (3.4, 2.96)]
        o.append(side(cheek, 0.44, s * 1.23 - 0.22, bevel=0.05, paint=HULL))
        # Door of the cab: red, with a slit, a handle, a number of dents.
        o.append(side([(2.34, 1.7), (3.3, 1.7), (3.3, 2.86), (3.1, 3.04), (2.34, 3.04)], 0.07, s * 1.49 - 0.035, bevel=0.025, seg=1, paint=ACCENT))
        o.append(box((0.03, 0.58, 0.13), (s * 1.53, 2.84, 2.76), bevel=0.0, paint=GLOW, glow=0.34, group=WARM))
        o.append(box((0.09, 0.7, 0.05), (s * 1.53, 2.84, 2.87), (0, s * 18, 0), bevel=0.012, seg=1, paint=HULL))
        o.append(pipe([(s * 1.52, 2.44, 2.2), (s * 1.6, 2.44, 2.2), (s * 1.6, 2.44, 2.5), (s * 1.52, 2.44, 2.5)], 0.022, 6, MARK, bend=1))
        o.append(bolts([(s * 1.54, y, z) for y in (2.44, 3.2) for z in (1.8, 2.34)], 0.032, 0.03, "X" if s > 0 else "-X"))
        # Cheek armour with stripes, and two lamps, one over the other.
        o.append(side([(3.5, 1.56), (4.56, 1.56), (4.62, 1.72), (4.62, 2.42), (4.44, 2.8), (3.5, 2.8)], 0.06, s * 1.48 - 0.03, bevel=0.025, seg=1, paint=PLATE))
        o.append(hazard(0.86, 0.2, (s * 1.522, 4.02, 1.74), (90, 0, 90 * s), 4))
        o.append(lamp((s * 1.23, 4.72, 2.3), 0.16))
        o.append(lamp((s * 1.23, 4.76, 1.88), 0.13))
        # Fenders: five plates bent over the front wheels.
        for k, a in enumerate((-64, -32, 0, 32, 64)):
            r = 1.02
            y, z = 3.3 + r * math.sin(math.radians(a)), 0.78 + r * math.cos(math.radians(a))
            if z < 0.95 and y > 3.9:
                continue
            o.append(box((0.6, 0.6, 0.06), (s * 1.62, y, z), (-a, 0, 0), bevel=0.02, seg=1, paint=PLATE if k % 2 else HULL))
        # Steps, a grab bar.
        for z in (0.98, 1.3):
            o.append(box((0.34, 0.5, 0.05), (s * 1.5, 2.12, z), bevel=0.012, seg=1, paint=STEEL))
        o.append(pipe([(s * 1.5, 2.2, 1.9), (s * 1.6, 2.2, 1.95), (s * 1.6, 2.2, 2.9), (s * 1.5, 2.2, 2.95)], 0.024, 6, MARK, bend=1))
        # Exhausts up the back of the cab, in a guard with holes.
        o.append(pipe([(s * 0.8, 2.0, 1.5), (s * 1.18, 1.82, 1.7), (s * 1.3, 1.8, 2.2), (s * 1.3, 1.8, 3.9)], 0.085, 10, STEEL, bend=4))
        o.append(cyl(0.15, 1.3, (s * 1.3, 1.8, 2.9), sides=12, bevel=0.02, seg=1, paint=PLATE))
        for z in (2.45, 2.75, 3.05, 3.35):
            for a in range(0, 360, 60):
                o.append(box((0.02, 0.07, 0.12), (s * 1.3 + 0.15 * math.cos(math.radians(a)), 1.8 + 0.15 * math.sin(math.radians(a)), z), (0, 0, a), bevel=0.0, paint=RUBBER))
        o.append(cyl(0.12, 0.36, (s * 1.3, 1.74, 4.02), (22, 0, 0), sides=12, bevel=0.015, seg=1, paint=STEEL))
        # Fuel tanks in bands, a tool box behind them.
        o.append(cyl(0.31, 1.24, (s * 1.36, 0.18, 1.02), (90, 0, 0), sides=16, bevel=0.07, paint=ACCENT if s > 0 else PLATE))
        for y in (-0.22, 0.56):
            o.append(cyl(0.33, 0.08, (s * 1.36, y, 1.02), (90, 0, 0), sides=16, bevel=0.012, seg=1, paint=STEEL))
            o.append(box((0.5, 0.08, 0.1), (s * 0.95, y, 1.2), bevel=0.012, seg=1, paint=PLATE))
        o.append(cyl(0.07, 0.08, (s * 1.36, 0.17, 1.36), sides=10, bevel=0.012, seg=1, paint=MARK))
        # The well a jack slides in.
        o.append(box((0.46, 0.5, 0.62), (s * 1.12, 1.2, 1.3), bevel=0.04, seg=1, paint=HULL))
        o.append(box((0.5, 0.54, 0.1), (s * 1.12, 1.2, 1.52), bevel=0.02, seg=1, paint=PLATE))
        # Mud flaps' beam, tail lamps.
        o.append(box((0.62, 0.1, 0.12), (s * 1.42, -4.24, 1.5), bevel=0.02, seg=1, paint=PLATE))
        o.append(box((0.34, 0.07, 0.16), (s * 1.3, -4.73, 1.08), bevel=0.02, seg=1, paint=GLOW, glow=0.6, group=WARM))
    # Back wall of the engine's bay, its sill, the brow, the windows.
    o.append(box((2.1, 0.1, 1.5), (0, 3.43, 2.2), bevel=0.0, paint=RUBBER))
    o.append(box((2.2, 1.26, 0.18), (0, 4.0, 1.5), bevel=0.03, seg=1, paint=HULL))
    o.append(loft([(3.3, octa(2.9, 0.62, 0.16, cz=3.16)), (4.3, octa(2.86, 0.56, 0.16, cz=3.12)), (4.68, octa(2.6, 0.3, 0.12, cz=3.0))], bevel=0.04, paint=HULL))
    for x, w in ((-0.86, 0.66), (0.0, 0.86), (0.86, 0.66)):
        o.append(box((w, 0.05, 0.14), (x, 4.60, 3.14), (-38, 0, 0), bevel=0.0, paint=GLOW, glow=0.5, group=WARM))
    o.append(box((2.56, 0.36, 0.07), (0, 4.56, 3.33), (-12, 0, 0), bevel=0.02, seg=1, paint=ACCENT))
    for x in (-1.24, -0.47, 0.47, 1.24):
        o.append(box((0.09, 0.2, 0.3), (x, 4.6, 3.16), (-38, 0, 0), bevel=0.015, seg=1, paint=HULL))
    # Its roof: a shelf for the eye, a rack with spare tins, a horn on each side.
    o.append(box((1.5, 0.95, 0.09), (0, 2.95, 3.46), bevel=0.03, seg=1, paint=PLATE))
    o.append(cyl(0.34, 0.12, (0, 3.0, 3.53), sides=18, bevel=0.02, seg=1, paint=STEEL))
    for s in (-1, 1):
        o.append(lathe([(0.03, 0.0), (0.05, 0.3), (0.13, 0.5), (0.11, 0.5), (0.03, 0.28)], 12, (s * 1.08, 3.2, 3.56), (-90, 0, 0), paint=STEEL, closed=True))
        o.append(box((0.08, 0.1, 0.12), (s * 1.08, 3.3, 3.48), bevel=0.01, seg=1, paint=PLATE))
        o.append(box((0.36, 0.5, 0.26), (s * 1.02, 2.4, 3.56), bevel=0.035, seg=1, paint=ACCENT if s < 0 else PLATE))
    o.append(pipe([(-0.62, 2.3, 3.44), (-0.62, 2.3, 4.9)], 0.014, 5, STEEL))
    # Thick ribbed hoses from the cab into the box: what is in there drinks from the engine.
    for x, z in ((-0.55, 2.7), (0.0, 2.95), (0.55, 2.62)):
        o.append(pipe([(x, 2.06, z), (x * 1.05, 1.92, z - 0.12), (x * 0.95, 1.78, z)], 0.13, 10, bend=3))
        for y in (2.02, 1.94, 1.86):
            o.append(cyl(0.15, 0.035, (x, y, z - 0.07), (90, 0, 0), sides=12, bevel=0.0, paint=PLATE))
    # The tail: a beam in stripes, a tow hook, a chain's eye.
    o.append(box((3.1, 0.22, 0.3), (0, -4.58, 1.08), bevel=0.04, seg=1, paint=PLATE))
    o.append(hazard(1.9, 0.2, (0, -4.695, 1.08), (90, 0, 0), 8))
    o.append(lathe([(0.07 + 0.03 * math.cos(t), 0.03 * math.sin(t)) for t in [math.tau * k / 6 for k in range(6)]], 12, (0.0, -4.75, 0.9), (0, 90, 0),
                   paint=STEEL, closed=True, smooth=60))
    return part("chassis", o, AT["chassis"])


def hive():
    """The box. Its sheets are blown up like cushions between the ribs; the skin makes it swell further."""
    o = []
    bays = [1.6, 0.12, -1.36, -2.84, -4.2]
    colors = {0: [PLATE, ACCENT, PLATE, HULL], 1: [HULL, PLATE, PLATE, ACCENT], 2: [PLATE, PLATE, HULL, PLATE]}
    for b in range(4):
        y1, y0 = bays[b] - 0.09, bays[b + 1] + 0.09
        for i in range(8):
            (xa, za), (xb, zb) = RING[i], RING[(i + 1) % 8]
            face = {0: "side", 4: "side", 1: "slant", 3: "slant", 2: "top"}.get(i, "low")
            if face == "low":
                o.append(pillow([(xa, y0, za), (xa, y1, za), (xb, y1, zb), (xb, y0, zb)], 2, 1, 0.0, paint=HULL))
                continue
            puff = {"side": 0.13, "slant": 0.05, "top": 0.1}[face]
            p = colors[{"side": 0 if i == 0 else 1, "slant": 2, "top": 2}[face]][b]
            c = [(xa, y0, za), (xa, y1, za), (xb, y1, zb), (xb, y0, zb)]
            o.append(pillow(c, 6, 4 if face == "side" else 2, puff, paint=p))
    for y in bays:
        o += hoop(y, 0.17, 0.13)
    # Its front wall, with three flanges for the hoses from the cab.
    o.append(plate([(x * 0.99, z) for x, z in RING], 0.08, (0, 1.72, 0), (90, 0, 0), bevel=0.02, seg=1, paint=PLATE))
    for x, z in ((-0.55, 2.7), (0.0, 2.95), (0.55, 2.62)):
        o.append(cyl(0.2, 0.08, (x * 0.95, 1.75, z), (90, 0, 0), sides=14, bevel=0.015, seg=1, paint=STEEL))
    for x in (-1.2, 1.2):
        o.append(box((0.12, 0.08, 1.9), (x, 1.75, 3.0), bevel=0.02, seg=1, paint=HULL))
    # Rivets along the ribs.
    for y in bays[:-1]:
        for s in (-1, 1):
            o.append(bolts([(s * 1.74, y, z) for z in row(5, 2.15, 3.85)], 0.035, 0.03, "X" if s > 0 else "-X"))
    # Six-sided holes in its sides, barred, light behind.
    for s in (-1, 1):
        for b, spots in ((1, ((0.0, 0.18), (0.36, -0.03), (-0.0, -0.24))), (2, ((0.18, 0.1), (-0.2, 0.1)))):
            ym = (bays[b] + bays[b + 1]) / 2
            for dy, dz in spots:
                at = (s * 1.70, ym + dy, 3.05 + dz * 1.15)
                o.append(cell(0.21, 0.16, at, (s, 0, 0), 0.55, 0.05, STEEL, 0.2, turn=0))
                for k in (-0.07, 0.07):
                    o.append(box((0.03, 0.022, 0.36), (s * 1.83, at[1] + k, at[2]), bevel=0.0, paint=STEEL))
    # Inside: a dark lining, a grated floor.
    o.append(box((0.05, 5.6, 1.9), (-1.42, -1.4, 3.0), bevel=0, paint=RUBBER))
    o.append(box((0.05, 5.6, 1.9), (1.42, -1.4, 3.0), bevel=0, paint=RUBBER))
    o.append(box((2.2, 5.6, 0.05), (0, -1.4, 4.2), bevel=0, paint=RUBBER))
    o.append(box((2.5, 5.7, 0.08), (0, -1.45, 1.76), bevel=0, paint=STEEL))
    for y in row(9, -4.2, -1.8):
        o.append(box((2.3, 0.05, 0.05), (0, y, 1.82), bevel=0.0, paint=PLATE))
    # Comb on both walls, on the ceiling and at the back.
    for s in (-1, 1):
        o += comb(7, 5, 0.235, (s * 1.4, -3.0, 3.0), (-s, 0, 0), (0, 1, 0), (0, 0, 1), 0.3)
    o += comb(6, 7, 0.235, (0, -1.35, 3.0), (0, -1, 0), (1, 0, 0), (0, 0, 1), 0.34, (0.2, 0.7), 0.04)
    o.append(box((2.9, 0.06, 2.5), (0, -1.3, 3.0), bevel=0, paint=RUBBER))
    # Strands from the ceiling to the nest.
    for x, y, r in ((-0.5, -3.3, 0.06), (0.45, -3.2, 0.07), (0.05, -3.9, 0.05), (-0.75, -3.9, 0.04), (0.8, -3.85, 0.045)):
        o.append(pipe([(x * 1.35, y, 4.2), (x * 1.1, y - 0.03, 3.9), (x * 0.7, y * 0.3 - 3.65 * 0.7, 3.5)], r, 7, bend=4))
    # The door's frame: posts, a lintel in stripes, a sill, the hooks its edge falls into.
    for s in (-1, 1):
        o.append(box((0.4, 0.3, 2.9), (s * 1.38, -4.4, 3.0), bevel=0.05, paint=HULL))
        o.append(box((0.18, 0.1, 2.3), (s * 1.42, -4.57, 2.95), bevel=0.03, seg=1, paint=PLATE))
        o.append(piston((s * 1.32, -4.6, 3.2), (s * 1.3, -4.62, 2.1), 0.065, 0.55))
        o.append(box((0.2, 0.18, 0.16), (s * 0.98, -4.44, 4.08), bevel=0.03, seg=1, paint=STEEL))
        o.append(cyl(0.11, 0.2, (s * 1.26, -4.47, 1.75), (0, 90, 0), sides=12, bevel=0.02, seg=1, paint=STEEL))
    o.append(box((3.14, 0.32, 0.36), (0, -4.4, 4.2), bevel=0.05, paint=HULL))
    o.append(hazard(2.4, 0.22, (0, -4.565, 4.24), (90, 0, 0), 9))
    o.append(box((2.4, 0.2, 0.16), (0, -4.34, 1.62), bevel=0.03, seg=1, paint=STEEL))
    # Its roof: two breathing holes, a hatch, a bundle of pipes, a ladder at the back.
    for y in (0.84, -0.62):
        o.append(lathe([(0.36, 0.0), (0.5, 0.0), (0.5, 0.2), (0.44, 0.26), (0.36, 0.2)], 20, (0, y, 4.42), paint=STEEL, closed=True, bevel=0.012, seg=1))
        o.append(cyl(0.38, 0.03, (0, y, 4.46), sides=18, bevel=0, paint=GLOW, glow=0.22))
        for a in range(0, 180, 45):
            o.append(box((0.8, 0.035, 0.035), (0, y, 4.63), (0, 0, a), bevel=0, paint=STEEL))
    o.append(box((0.9, 0.8, 0.1), (0.0, -2.1, 4.52), bevel=0.03, seg=1, paint=ACCENT))
    o.append(pipe([(-0.2, -2.1, 4.58), (-0.2, -2.1, 4.66), (0.2, -2.1, 4.66), (0.2, -2.1, 4.58)], 0.024, 6, MARK, bend=1))
    for k, x in enumerate((-0.82, -0.68, -0.54)):
        o.append(pipe([(x, 1.5, 4.46 + 0.02 * k), (x, -1.2, 4.5), (x - 0.1, -2.9, 4.48), (x - 0.24, -3.6, 4.4)], 0.045, 7, STEEL if k == 1 else RUBBER, bend=3))
    for z in row(6, 2.1, 3.9):
        o.append(rung(-1.74, -3.55, z, 0.4))
    # Lifting eyes on its shoulders.
    for s in (-1, 1):
        for y in (1.0, -3.4):
            o.append(lathe([(0.08 + 0.035 * math.cos(t), 0.035 * math.sin(t)) for t in [math.tau * k / 6 for k in range(6)]], 12,
                           (s * 1.42, y, 4.3), (90, 0, 0), paint=STEEL, closed=True, smooth=60))
    return part("hive", o, AT["hive"])


def door():
    """The ramp, shut: its hinge is below, its outside looks back (-Y)."""
    y = -4.47
    o = [box((2.34, 0.14, 2.2), (0, y - 0.0, 2.88), bevel=0.03, seg=1, paint=ACCENT)]
    # Outside: a frame of beams, a cross, a wheel, a barred window of five cells.
    for s in (-1, 1):
        o.append(box((0.2, 0.12, 2.26), (s * 1.1, y - 0.11, 2.88), bevel=0.03, seg=1, paint=HULL))
        o.append(box((0.16, 0.1, 1.0), (s * 0.56, y - 0.1, 2.16), (0, s * 32, 0), bevel=0.025, seg=1, paint=PLATE))
        o.append(cyl(0.12, 0.5, (s * 0.72, y, 1.75), (0, 90, 0), sides=12, bevel=0.02, seg=1, paint=STEEL))
        o.append(box((0.3, 0.12, 0.44), (s * 0.72, y - 0.05, 1.94), bevel=0.03, seg=1, paint=STEEL))
        o.append(hazard(0.9, 0.16, (s * 1.1, y - 0.182, 2.9), (90, 90, 0), 5))
    for z in (1.98, 3.9):
        o.append(box((2.3, 0.13, 0.2), (0, y - 0.11, z), bevel=0.03, seg=1, paint=HULL))
    for dx, dz in ((0, 0), (0.4, 0), (-0.4, 0), (0.2, 0.34), (-0.2, 0.34)):
        o.append(cell(0.225, 0.14, (dx, y - 0.06, 3.1 + dz), (0, -1, 0), 0.75, 0.045, STEEL, 0.2, turn=30))
    for dx in (-0.45, -0.15, 0.15, 0.45):
        o.append(box((0.04, 0.04, 0.95), (dx, y - 0.22, 3.26), bevel=0.0, paint=STEEL))
    # What you take hold of.
    o.append(pipe([(-0.42, y - 0.14, 3.82), (-0.42, y - 0.3, 3.82), (0.42, y - 0.3, 3.82), (0.42, y - 0.14, 3.82)], 0.04, 8, MARK, bend=1))
    # Inside: cleats to climb, scratches down to the steel.
    o.append(box((2.1, 0.04, 2.0), (0, y + 0.08, 2.9), bevel=0.012, seg=1, paint=STEEL))
    for z in row(7, 2.05, 3.75):
        for s in (-1, 1):
            o.append(box((0.9, 0.07, 0.07), (s * 0.5, y + 0.12, z), (0, s * -10, 0), bevel=0.015, seg=1, paint=PLATE))
    # The latches on its edge.
    for s in (-1, 1):
        o.append(box((0.22, 0.2, 0.2), (s * 0.98, y, 3.98), bevel=0.03, seg=1, paint=STEEL))
    return part("door", o, AT["door"])


def nest():
    """The weak spot: a ball of comb that hangs in the doorway."""
    c = Vector(AT["nest"])
    o = [ball(0.5, tuple(c), sides=16, rings=10, paint=GLOW, glow=0.5)]
    n = 46
    for i in range(n):
        z = 1 - 2 * (i + 0.5) / n
        a = i * math.pi * (3 - math.sqrt(5))
        r = math.sqrt(1 - z * z)
        d = Vector((r * math.cos(a), r * math.sin(a), z))
        if d.y > 0.55:
            continue
        deep = 0.3 * rnd.uniform(0.85, 1.25)
        o.append(cell(0.2, deep, tuple(c + d * 0.46), tuple(d), rnd.uniform(0.75, 1.0), 0.035, PLATE if i % 4 else ACCENT, 0.55, turn=rnd.uniform(0, 60)))
    # What holds it.
    for d in ((-0.8, 0.3, 0.8), (0.8, 0.3, 0.8), (0.0, 0.4, 0.95), (-0.9, 0.35, -0.2), (0.9, 0.35, -0.2)):
        v = Vector(d)
        o.append(pipe([tuple(c + v * 0.45), tuple(c + v * 0.75 + Vector((0, 0.05, 0.05))), tuple(c + v * 1.0)], 0.07, 7, bend=3))
    return part("nest", o, AT["nest"])


def plow():
    """A wedge of thick plate with teeth: what it meets goes up and aside."""
    o = []
    for s in (-1, 1):
        # Two blades meet in the middle, bent like a real one.
        prof = [(0.0, 0.3), (0.16, 0.62), (0.18, 1.0), (0.06, 1.42), (-0.12, 1.72)]
        bm = bmesh.new()
        a, b = [], []
        for y, z in prof:
            a.append(((0.0, 5.42 + y, z), (0.0, 5.42 + y - 0.13, z)))
            b.append(((s * 1.84, 4.98 + y, z), (s * 1.84, 4.98 + y - 0.13, z)))
        va = [[bm.verts.new(p) for p in q] for q in a]
        vm = [[bm.verts.new(((Vector(p) + Vector(q)) / 2)) for p, q in zip(m, n_)] for m, n_ in zip(a, b)]
        vb = [[bm.verts.new(p) for p in q] for q in b]
        for u, v in ((va, vm), (vm, vb)):
            for i in range(len(prof) - 1):
                bm.faces.new((u[i][0], v[i][0], v[i + 1][0], u[i + 1][0]))
                bm.faces.new((u[i][1], u[i + 1][1], v[i + 1][1], v[i][1]))
            bm.faces.new((u[0][0], u[0][1], v[0][1], v[0][0]))
            bm.faces.new((u[-1][0], v[-1][0], v[-1][1], u[-1][1]))
        for w in (va, vb):
            bm.faces.new([w[i][0] for i in range(len(prof))] + [w[i][1] for i in range(len(prof) - 1, -1, -1)])
        o.append(_emit(bm, "blade", ACCENT, smooth=30))
        # Its cutting edge with teeth, ribs, a rail on top, stripes.
        o.append(beam((s * 0.02, 5.44, 0.34), (s * 1.84, 5.0, 0.34), 0.1, 0.2, STEEL, 0.02))
        for k in range(6):
            t = (k + 0.5) / 6
            o.append(box((0.2, 0.3, 0.14), (s * 1.84 * t, 5.5 - 0.44 * t, 0.3), (0, 0, -s * 13.4), bevel=0.02, seg=1, taper=(0.7, 0.5), shift=(0, 0.0), paint=STEEL))
        o.append(beam((s * 0.02, 5.36, 1.72), (s * 1.86, 4.9, 1.72), 0.16, 0.14, HULL, 0.03))
        for t in (0.3, 0.62, 0.93):
            x = s * 1.84 * t
            yy = 5.42 - 0.44 * t
            o.append(side([(yy + 0.0, 0.42), (yy + 0.24, 0.66), (yy + 0.26, 1.0), (yy + 0.13, 1.42), (yy - 0.04, 1.68), (yy - 0.1, 1.68), (yy - 0.06, 0.42)], 0.09, x - 0.045, bevel=0.02, seg=1, paint=HULL))
        # Struts back to the frame, with a ram.
        o.append(beam((s * 0.62, 4.56, 1.2), (s * 0.9, 5.08, 1.0), 0.22, 0.26, HULL, 0.03))
        o.append(piston((s * 0.62, 4.6, 1.46), (s * 1.1, 5.0, 1.42), 0.075, 0.5))
        # Skin of a car it has met, torn.
        o.append(box((0.5, 0.03, 0.26), (s * 0.95 - 0.1, 5.42 - 0.23 + 0.17, 1.12), (6, 8 * s, -s * 13), bevel=0.0, taper=(0.5, 1), paint=MARK if s > 0 else PLATE))
    # The keel in the middle: a ram of solid steel.
    o.append(side([(5.36, 0.28), (5.66, 0.5), (5.7, 0.98), (5.5, 1.56), (5.3, 1.8), (5.2, 1.8), (5.22, 0.28)], 0.2, -0.1, bevel=0.03, seg=1, paint=STEEL))
    return part("plow", o, AT["plow"])


def grille():
    """Bars like teeth over the engine, and a round badge with a cell in it."""
    y = 4.72
    o = []
    o.append(box((1.98, 0.14, 0.14), (0, y, 2.86), bevel=0.03, seg=1, paint=PLATE))
    o.append(box((1.98, 0.14, 0.14), (0, y, 1.66), bevel=0.03, seg=1, paint=PLATE))
    for s in (-1, 1):
        o.append(box((0.14, 0.14, 1.34), (s * 0.94, y, 2.26), bevel=0.03, seg=1, paint=PLATE))
        o.append(bolts([(s * 0.94, y + 0.08, z) for z in (1.72, 2.26, 2.8)], 0.035, 0.03, "Y"))
    for x in row(7, -0.72, 0.72):
        o.append(box((0.1, 0.1, 1.16), (x, y + 0.02, 2.26), (0, 0, 45), bevel=0.012, seg=1, paint=STEEL))
    o.append(box((1.8, 0.06, 0.1), (0, y - 0.06, 2.5), bevel=0.012, seg=1, paint=HULL))
    o.append(box((1.8, 0.06, 0.1), (0, y - 0.06, 2.02), bevel=0.012, seg=1, paint=HULL))
    o.append(cell(0.24, 0.1, (0, y + 0.06, 2.26), (0, 1, 0), 0.0, 0.05, ACCENT, 0.4, turn=30))
    return part("grille", o, AT["grille"])


def engine():
    """Behind the grille: a block, a hot pipe on each side, belts. Its fan is `fan`, turned by code."""
    y = 3.95
    o = [box((0.86, 0.9, 0.74), (0, y, 2.12), bevel=0.06, seg=1, paint=PLATE), box((0.62, 0.86, 0.2), (0, y, 2.58), bevel=0.04, seg=1, paint=ACCENT)]
    for k in row(4, 3.62, 4.26):
        for s in (-1, 1):
            o.append(pipe([(s * 0.4, k, 2.3), (s * 0.58, k, 2.28), (s * 0.62, k, 2.02)], 0.055, 8, GLOW, glow=0.8, bend=3))
    for s in (-1, 1):
        o.append(cyl(0.09, 0.92, (s * 0.62, y, 1.96), (90, 0, 0), sides=10, bevel=0.02, seg=1, paint=GLOW, glow=0.6))
        o.append(cyl(0.13, 0.3, (s * 0.36, 4.42, 1.86), (90, 0, 0), sides=14, bevel=0.02, seg=1, paint=STEEL))
    o.append(cyl(0.1, 0.2, (0, 4.48, 2.2), (90, 0, 0), sides=12, bevel=0.02, seg=1, paint=STEEL))
    o.append(box((0.2, 0.2, 0.18), (0.18, 3.8, 2.74), bevel=0.03, seg=1, paint=STEEL))
    o.append(pipe([(0.3, 3.7, 2.66), (0.5, 3.75, 2.72), (0.66, 3.9, 2.5), (0.7, 4.1, 2.2)], 0.04, 7))
    return part("engine", o, AT["engine"])


def jack():
    """A leg that comes down on the street: a square post, a foot with a rubber sole. The stretch that its sleeve
    hides glows: you see it only while the truck stands on its jacks, and there it is weak."""
    x, y = AT["jack"][0], AT["jack"][1]
    o = [box((0.22, 0.24, 0.42), (x, y, 0.81), bevel=0.03, seg=1, paint=STEEL),
         box((0.17, 0.19, 0.62), (x - 0.01, y, 1.3), bevel=0.02, seg=1, paint=GLOW, glow=0.9),
         box((0.22, 0.24, 0.42), (x, y, 1.8), bevel=0.03, seg=1, paint=STEEL),
         box((0.3, 0.32, 0.12), (x, y, 1.98), bevel=0.03, seg=1, paint=ACCENT),
         box((0.5, 0.56, 0.1), (x, y, 0.6), bevel=0.03, seg=1, paint=PLATE),
         box((0.46, 0.52, 0.06), (x, y, 0.53), bevel=0.01, seg=1, paint=RUBBER),
         cyl(0.12, 0.2, (x, y, 0.72), sides=12, bevel=0.03, seg=1, paint=HULL)]
    for z in row(5, 0.95, 1.8):
        o.append(box((0.24, 0.1, 0.05), (x, y, z), bevel=0.0, paint=HULL))
    return part("jack", o, AT["jack"])


def eye():
    """A searchlight as big as a barrel, that looks for you."""
    o = [cyl(0.27, 0.12, (0, 3.0, 3.6), sides=16, bevel=0.02, seg=1, paint=PLATE)]
    for s in (-1, 1):
        o.append(side([(2.86, 3.6), (3.14, 3.6), (3.1, 3.98), (2.98, 4.04), (2.9, 3.98)], 0.07, s * 0.4 - 0.035, bevel=0.02, seg=1, paint=HULL))
        o.append(cyl(0.08, 0.1, (s * 0.45, 3.0, 3.9), (0, 90, 0), sides=10, bevel=0.015, seg=1, paint=STEEL))
    o.append(cyl(0.34, 0.4, (0, 2.98, 3.9), (90, 0, 0), r2=0.28, sides=20, bevel=0.03, seg=1, paint=HULL))
    o.append(lathe([(0.30, 0.0), (0.38, 0.0), (0.4, 0.16), (0.36, 0.2), (0.30, 0.1)], 20, (0, 3.14, 3.9), (-90, 0, 0), paint=ACCENT, closed=True, bevel=0.01, seg=1))
    o.append(ball(0.3, (0, 3.18, 3.9), scale=(1, 0.32, 1), sides=18, rings=8, paint=GLOW, glow=1.0, group=WARM))
    for a in (0, 60, 120):
        o.append(box((0.7, 0.025, 0.03), (0, 3.32, 3.9), (0, a, 0), bevel=0, paint=STEEL))
    for k in range(4):
        o.append(box((0.5, 0.03, 0.34), (0, 2.72 - 0.05 * k, 3.9), bevel=0.0, paint=PLATE))
    return part("eye", o, AT["eye"])


def wheel():
    """Tyre with deep lugs, a steel rim, a red hub. Its outside looks to +X."""
    x, y, z = AT["wheel"]
    o = [lathe([(0.44, -0.3), (0.62, -0.32), (0.72, -0.27), (0.735, 0.0), (0.72, 0.27), (0.62, 0.32), (0.44, 0.3)], 28, (x, y, z), (0, 90, 0), paint=RUBBER, closed=True, bevel=0.0)]
    lug = box((0.32, 0.13, 0.09), (0, 0, 0), bevel=0.0, taper=(0.86, 0.7), paint=RUBBER)
    for k in range(18):
        for s in (-1, 1):
            c = copy(lug, rot=(0, 0, s * 20))
            c.data.transform(Matrix.Translation(Vector((s * 0.15, 0, 0.745))))
            c.data.transform(Matrix.Rotation(math.radians(20 * k + (10 if s > 0 else 0)), 4, "X"))
            o.append(move(c, (x, y, z)))
    drop(lug)
    o.append(lathe([(0.0, 0.02), (0.16, 0.02), (0.36, 0.12), (0.4, 0.3), (0.47, 0.32), (0.47, -0.3), (0.0, -0.3)], 24, (x, y, z), (0, 90, 0), paint=PLATE, bevel=0.012, seg=1))
    for k in range(6):
        c = box((0.05, 0.1, 0.16), (0.1, 0, 0.27), (0, -24, 0), bevel=0.012, seg=1, paint=STEEL)
        c.data.transform(Matrix.Rotation(math.radians(60 * k), 4, "X"))
        o.append(move(c, (x, y, z)))
    o.append(cyl(0.15, 0.16, (x + 0.1, y, z), (0, 90, 0), r2=0.11, sides=12, bevel=0.02, seg=1, paint=ACCENT))
    o.append(bolts([(x + 0.075, y + 0.2 * math.cos(a), z + 0.2 * math.sin(a)) for a in [math.tau * k / 6 + 0.5 for k in range(6)]], 0.028, 0.04, "X"))
    return part("wheel", o, AT["wheel"])


# ---------------------------------------------------------------------------- pieces that code sets out


def fan():
    """The engine's fan. It turns round X like everything the skin turns; code lays it across."""
    o = [cyl(0.1, 0.12, (0, 0, 0), (0, 90, 0), sides=10, bevel=0.02, seg=1, paint=ACCENT)]
    for k in range(6):
        b = box((0.03, 0.16, 0.3), (0, 0, 0.23), (0, 0, 32), bevel=0.0, taper=(1, 1.3), paint=STEEL)
        b.data.transform(Matrix.Rotation(math.radians(60 * k), 4, "X"))
        o.append(b)
    return part("fan", o)


def swing_flap():
    """A mud flap: rubber in a steel clip, hanging from its upper edge."""
    o = [box((0.58, 0.03, 0.62), (0, 0, -0.36), bevel=0.0, paint=RUBBER), box((0.6, 0.06, 0.08), (0, 0, -0.03), bevel=0.012, seg=1, paint=STEEL),
         box((0.4, 0.035, 0.1), (0, 0, -0.56), bevel=0.0, paint=MARK)]
    return part("swing_flap", o)


WHOLE = [chassis, hive, door, nest, plow, grille, engine, jack, eye, wheel]
SMALL = [fan, swing_flap, swing_chain]


def dress(open_=0.0):
    """For the pictures: what code sets out in the game."""
    from kit import _place_parts
    out = []
    fan()
    swing_flap()
    swing_chain()
    w = _parts["wheel"][0]
    for s in (-1, 1):
        for y in AXLES:
            if s > 0 and y == AXLES[0]:
                continue
            out.append((copy(w, rot=(0, 0, 0 if s > 0 else 180)), (s * 1.45, y, 0.78)))
        out.append((copy(_parts["swing_flap"][0]), (s * 1.42, -4.24, 1.46)))
        out.append((copy(_parts["swing_chain"][0]), (s * 0.5, -4.7, 1.0)))
    out.append((copy(_parts["jack"][0], rot=(0, 0, 180)), (-1.25, 1.2, 1.3)))
    out.append((copy(_parts["fan"][0], rot=(0, 0, 90)), (0, 4.58, 2.2)))
    for name in ("fan", "swing_flap", "swing_chain"):
        drop(_parts[name][0])
        del _parts[name]
    if open_:
        _parts["door"][0].data.transform(Matrix.Rotation(open_ * 2.39, 4, "X"))
    for i, (ob, at) in enumerate(out):
        _parts["extra%d" % i] = (ob, Vector(at), None)
    _place_parts(True)


VIEWS = {
    "front": dict(view=(0.75, 1.3, 0.42)), "back": dict(view=(-0.8, -1.3, 0.35)), "side": dict(view=(1.6, 0.1, 0.12)),
    "eye": dict(view=(0.35, 1.5, -0.02)), "top": dict(view=(0.25, 0.5, 1.4)), "open": dict(view=(-0.45, -1.5, 0.1)),
}

if __name__ == "__main__":
    reset()
    args = sys.argv[1:]
    if args and args[0] == "--look":
        os.makedirs(args[1], exist_ok=True)
        for f in WHOLE:
            f()
        print(sum(tris().values()), tris())
        dress(1.0 if "open" in args[2:] else 0.0)
        for name in (args[2:] or VIEWS):
            preview(os.path.join(args[1], "truck_" + name + ".png"), size=(960, 640), samples=int(os.environ.get("SAMPLES", 6)), zoom=0.82, **VIEWS[name])
        sys.exit()
    x = 0.0
    for f in WHOLE + SMALL:
        # Each piece is baked beside the others, not inside them.
        ob = f()
        w = max(v.co.x for v in ob.data.vertices) - min(v.co.x for v in ob.data.vertices)
        _parts[ob.name] = (ob, Vector((x + w / 2, 0, 0)), None)
        x += w + 3.0
    finish("hive_truck", os.path.join(HERE, ".."), size=int(os.environ.get("SIZE", 2048)), samples=int(os.environ.get("SAMPLES", 12)), ao=0.7, edge=0.03)
    bpy.ops.export_scene.gltf(filepath=os.path.join(HERE, "..", "hive_truck.glb"), export_format="GLB", use_selection=True, export_apply=True, export_yup=True,
                              export_vertex_color="NAME", export_vertex_color_name="Col", export_all_vertex_colors=False, export_animations=False,
                              export_materials="EXPORT")
