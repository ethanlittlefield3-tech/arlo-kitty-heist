"""The BULWARK: a walking shield you can't hurt from the front, with its reactor on its back.

    /home/user/tools/bl/bin/python robots/ground/models/src/bulwark.py            the real thing: GLB and baked mask
    /home/user/tools/bl/bin/python robots/ground/models/src/bulwark.py --draft D  no bake, written to folder D

Nose along +Y, up +Z, right +X, 1 unit = 1 m, standing on z = 0 with straight legs and hanging arms.
Everything on the limbs is made once, on the right, and mirrored. The shield is made flat and folded at the end.
"""
import math
import os
import sys

import bpy  # first: it brings bmesh and mathutils along

import bmesh
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.normpath(os.path.join(HERE, "..", "..", "..", "air", "models", "src")))
import kit as K  # noqa: E402
from kit import ACCENT, GLOW, HULL, MARK, PLATE, RUBBER, STEEL  # noqa: E402

# Hinges, in model space (the right side; the left is mirrored).
PELVIS = (0.0, 0.0, 3.55)
REACTOR = (0.0, -1.0, 4.35)
LID = (0.95, -1.0, 4.35)
HEAD = (0.0, 0.75, 5.35)
SHOULDER = (1.35, 0.15, 4.75)
ELBOW = (1.35, 0.15, 3.60)
HIP = (0.85, -0.05, 3.35)
KNEE = (0.85, -0.05, 1.90)
ANKLE = (0.85, -0.05, 0.35)
SHIELD = (0.0, 2.0, 2.95)
MORTAR = (-0.75, -0.25, 5.35)

PIECES = ("core", "reactor", "lid_l", "lid_r", "head", "upperarm_l", "upperarm_r", "forearm_l", "forearm_r", "thigh_l", "thigh_r",
          "shin_l", "shin_r", "foot_l", "foot_r", "shield", "mortar")


# --- Shapes the kit does not have ---------------------------------------------------------------------------


def frame(u, v, w, o=(0, 0, 0)):
    """Where an outline (u, v) and its depth w lie in the model."""
    m = Matrix.Identity(4)
    for i, a in enumerate((u, v, w, o)):
        m.col[i][:3] = a
    return m


UP = frame((1, 0, 0), (0, 1, 0), (0, 0, 1))
FRONT = frame((1, 0, 0), (0, 0, 1), (0, 1, 0))
BACK = frame((1, 0, 0), (0, 0, 1), (0, -1, 0))
RIGHT = frame((0, 1, 0), (0, 0, 1), (1, 0, 0))


def tilted(base, at=(0, 0, 0), rot=(0, 0, 0)):
    """A frame moved to `at` and turned by `rot` degrees round x, y, z."""
    r = Matrix.Rotation(math.radians(rot[2]), 4, "Z") @ Matrix.Rotation(math.radians(rot[1]), 4, "Y") \
        @ Matrix.Rotation(math.radians(rot[0]), 4, "X")
    return Matrix.Translation(Vector(at)) @ r @ base


def inset(pts, d):
    """The outline moved inwards by d, corners mitred."""
    n = len(pts)
    area = sum(pts[i][0] * pts[(i + 1) % n][1] - pts[(i + 1) % n][0] * pts[i][1] for i in range(n))
    s = 1.0 if area > 0 else -1.0
    out = []
    for i in range(n):
        a, b, c = Vector(pts[i - 1]), Vector(pts[i]), Vector(pts[(i + 1) % n])
        e, f = (b - a).normalized(), (c - b).normalized()
        p, q = Vector((-e.y, e.x)) * s, Vector((-f.y, f.x)) * s
        m = p + q
        m = p if m.length < 1e-6 else m.normalized()
        out.append(tuple(b + m * (d / max(0.35, m.dot(p)))))
    return out


def cut_box(x0, x1, z0, z1, c=0.0, corners="abcd"):
    """A rectangle with cut corners: a bottom left, b bottom right, c top right, d top left."""
    out = []
    for name, (x, z), (dx, dz) in (("a", (x0, z0), (0, c)), ("b", (x1, z0), (-c, 0)), ("c", (x1, z1), (0, -c)),
                                   ("d", (x0, z1), (c, 0))):
        if c > 0 and name in corners:
            out.append((x + dx, z + dz))
            ex, ez = {"a": (c, 0), "b": (0, c), "c": (-c, 0), "d": (0, -c)}[name]
            out.append((x + ex, z + ez))
        else:
            out.append((x, z))
    return out


def rings(levels, fr, paint, smooth, bevel=0.0, seg=1, angle=28.0, glow=0.0, name="slab"):
    """A closed body through outlines [(pts, w), ...]."""
    bm = bmesh.new()
    rs = [[bm.verts.new(fr @ Vector((p[0], p[1], w))) for p in pts] for pts, w in levels]
    n = len(rs[0])
    for a, b in zip(rs, rs[1:]):
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((a[i], a[j], b[j], b[i]))
    bm.faces.new(rs[0][::-1])
    bm.faces.new(rs[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    K._bevel(bm, bevel, seg, angle)
    return K._emit(bm, name, paint, glow, 0.0, smooth)


def slab(pts, lo, hi, ch=0.03, back=0.0, fr=FRONT, paint=PLATE, bevel=0.0, seg=1, smooth=35.0, name="slab"):
    """A cut armour plate: an outline from depth `lo` to `hi` with a chamfer `ch` round its face."""
    lv = [(inset(pts, back), lo), (pts, lo + back)] if back > 0 else [(pts, lo)]
    lv += [(pts, hi - ch), (inset(pts, ch), hi)] if ch > 0 else [(pts, hi)]
    return rings(lv, fr, paint, smooth, bevel, seg, name=name)


def hull(secs, fr=UP, paint=HULL, bevel=0.03, seg=1, smooth=50.0, angle=28.0, name="hull"):
    """A body through cross-sections (w, [(u, v), ...])."""
    return rings([(p, w) for w, p in secs], fr, paint, smooth, bevel, seg, angle, name=name)


def block(size, at=(0, 0, 0), rot=(0, 0, 0), bevel=0.03, seg=1, paint=HULL, taper=(1, 1), shift=(0, 0), name="block"):
    """A box with a cheap rounded edge (one chamfer, smooth shading)."""
    x, y, z = size[0] / 2, size[1] / 2, size[2] / 2
    lo = [(-x, -y), (x, -y), (x, y), (-x, y)]
    hi = [(p * taper[0] + shift[0], q * taper[1] + shift[1]) for p, q in lo]
    return hull([(-z, lo), (z, hi)], tilted(UP, at, rot), paint, bevel, seg, name=name)


def aim(ob, a, b):
    """Turns an object that stands on the origin along +Z so that it runs from a to b."""
    a, b = Vector(a), Vector(b)
    q = Vector((0, 0, 1)).rotation_difference(b - a)
    ob.data.transform(Matrix.Translation(a) @ q.to_matrix().to_4x4())
    return ob


def rod(a, b, r, sides=12, bevel=0.012, paint=STEEL, r2=None):
    n = (Vector(b) - Vector(a)).length
    return aim(K.cyl(r, n, (0, 0, n / 2), sides=sides, bevel=bevel, seg=1, paint=paint, r2=r2), a, b)


def turned(profile, at, to, sides=24, paint=HULL, closed=False, glow=0.0, smooth=35.0, name="turned"):
    """A lathed body: profile of (radius, distance from `at` in the direction `to`)."""
    at = Vector(at)
    return aim(K.lathe(profile, sides, paint=paint, closed=closed, glow=glow, smooth=smooth, name=name), at, at + Vector(to))


def ram(a, b, r=0.1, split=0.56, sides=14, eye=True, barrel=PLATE):
    """A hydraulic ram between two pins (pins along x)."""
    n = (Vector(b) - Vector(a)).length
    s, e = n * split, r * 0.7
    obs = [K.lathe([(0, e * 0.4), (r * 0.72, e * 0.4), (r, e + 0.03), (r, s - 0.05), (r * 1.16, s - 0.04), (r * 1.16, s + 0.05),
                    (r * 0.8, s + 0.07), (0, s + 0.07)], sides, paint=barrel),
           K.lathe([(r * 0.58, s + 0.02), (r * 0.58, n - e)], sides - 2, paint=STEEL)]
    if eye:
        for z, k in ((0, 1.0), (n, 0.92)):
            obs.append(K.cyl(r * k, r * 1.5, (0, 0, z), (0, 90, 0), sides=12, bevel=r * 0.14, seg=1, paint=HULL))
    ob = K.join(obs, "ram")
    return aim(ob, a, b)


def arch(profile, a0, a1, n, at, paint=PLATE, axis="X", bevel=0.0, smooth=35.0, name="arch"):
    """A closed profile [(x, radius)] turned round an axis from angle a0 to a1.
    Axis X: 0 is up, 90 is forward. Axis Y: x runs backwards, 0 is up, 90 is right."""
    bm = bmesh.new()
    rs = []
    for i in range(n + 1):
        t = math.radians(a0 + (a1 - a0) * i / n)
        s, c = math.sin(t), math.cos(t)
        rs.append([bm.verts.new((x, r * s, r * c) if axis == "X" else (r * s, -x, r * c)) for x, r in profile])
    m = len(profile)
    for a, b in zip(rs, rs[1:]):
        for i in range(m):
            j = (i + 1) % m
            bm.faces.new((a[i], a[j], b[j], b[i]))
    bm.faces.new(rs[0][::-1])
    bm.faces.new(rs[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    K._bevel(bm, bevel, 1, 40)
    ob = K._emit(bm, name, paint, 0.0, 0.0, smooth)
    return K.move(ob, at)


def around(ob, n, start=0.0):
    """n copies of an object round the Z axis, joined."""
    obs = [ob] + [K.copy(ob, rot=(0, 0, 360.0 * i / n)) for i in range(1, n)]
    return K.move(K.join(obs, "around"), rot=(0, 0, start))


def studs(points, r=0.04, h=0.03, to=(0, 1, 0), sides=6, dome=False, paint=STEEL):
    """Bolt heads sitting on a surface that faces `to`: cheap, no underside."""
    prof = ((1.0, -0.4), (1.0, 0.45), (0.74, 0.86), (0.34, 1.0)) if dome else ((1.0, -0.4), (1.0, 0.7), (0.8, 1.0))
    q = Vector((0, 0, 1)).rotation_difference(Vector(to)).to_matrix()
    bm = bmesh.new()
    for p in points:
        rs = [[bm.verts.new(Vector(p) + q @ Vector((r * f * math.cos(2 * math.pi * k / sides),
                                                     r * f * math.sin(2 * math.pi * k / sides), h * z)))
               for k in range(sides)] for f, z in prof]
        for a, b in zip(rs, rs[1:]):
            for i in range(sides):
                j = (i + 1) % sides
                bm.faces.new((a[i], a[j], b[j], b[i]))
        bm.faces.new(rs[-1])
    return K._emit(bm, "studs", paint, 0.0, 0.0, 50.0 if dome else 30.0)


def shell(path, heights, t, paint=PLATE, at=(0, 0, 0), bevel=0.0, smooth=40.0, name="shell"):
    """A curved upright plate: a path in plan [(x, y)], its low and high edge at every point, thickness t inwards."""
    n = len(path)
    inner = []
    for i in range(n):
        a, b = Vector(path[max(0, i - 1)]), Vector(path[min(n - 1, i + 1)])
        d = (b - a).normalized()
        inner.append(Vector(path[i]) + Vector((-d.y, d.x)) * t)
    bm = bmesh.new()
    rs = []
    for i in range(n):
        lo, hi = heights[i]
        rs.append([bm.verts.new(Vector((*p, z)) + Vector(at)) for p, z in
                   ((path[i], lo), (path[i], hi), (inner[i], hi), (inner[i], lo))])
    for a, b in zip(rs, rs[1:]):
        for i in range(4):
            j = (i + 1) % 4
            bm.faces.new((a[i], a[j], b[j], b[i]))
    bm.faces.new(rs[0][::-1])
    bm.faces.new(rs[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    K._bevel(bm, bevel, 1, 40)
    return K._emit(bm, name, paint, 0.0, 0.0, smooth)


def wrap3(levels, t, paint=PLATE, at=(0, 0, 0), bevel=0.02, sign=1, name="wrap3"):
    """A three-sided plate (front and two slanted sides) standing upright.
    levels: (z, half width of the front, how far the sides go out, how far back, y of the front)."""
    secs = []
    for z, w, s, d, y in levels:
        k = t * 0.42
        secs.append((z, [(-w - s, y - d), (-w, y), (w, y), (w + s, y - d), (w + s - t * 0.92, y - d - t * 0.3),
                         (w - k, y - t), (-w + k, y - t), (-w - s + t * 0.92, y - d - t * 0.3)]))
    fr = tilted(UP, at) if sign > 0 else tilted(frame((1, 0, 0), (0, -1, 0), (0, 0, 1)), at)
    return hull(secs, fr, paint, bevel, 1, smooth=35.0, name=name)


# --- The shield ---------------------------------------------------------------------------------------------

FOLD_AT, FOLD = 1.0, math.tan(math.radians(15.0))
S0 = 2.20  # the back of the slab


def fold(ob):
    """Bends the flat shield: everything beyond x = 1 leans back 15 degrees."""
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    for s in (-1, 1):
        far = any(v.co.x * s > FOLD_AT + 1e-4 for v in bm.verts)
        near = any(v.co.x * s < FOLD_AT - 1e-4 for v in bm.verts)
        if far and near:
            r = bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], dist=1e-4,
                                       plane_co=(s * FOLD_AT, 0, 0), plane_no=(1, 0, 0))
            for e in r["geom_cut"]:
                if isinstance(e, bmesh.types.BMEdge):
                    e.smooth = False
    for v in bm.verts:
        d = abs(v.co.x) - FOLD_AT
        if d > 0:
            v.co.y -= d * FOLD
    bm.to_mesh(ob.data)
    bm.free()
    return ob


def along_x(section, x0, x1, ch=0.0, paint=PLATE, bevel=0.0, smooth=35.0):
    """A section (y, z) run along x."""
    if ch > 0:
        lv = [(inset(section, ch), x0), (section, x0 + ch), (section, x1 - ch), (inset(section, ch), x1)]
    else:
        lv = [(section, x0), (section, x1)]
    return rings(lv, RIGHT, paint, smooth, bevel)


def make_shield():
    half = []  # the right half: mirrored at the end
    whole = []
    out = [(-2.10, 1.0), (2.10, 1.0), (2.10, 4.62), (1.76, 5.06), (1.0, 5.40), (-1.0, 5.40), (-1.76, 5.06), (-2.10, 4.62)]
    inn = inset(out, 0.19)
    # The slab the plates hang on: only seen in the gaps and from behind.
    whole.append(slab(inset(out, 0.05), S0, S0 + 0.20, ch=0.0, paint=HULL))
    # The heavy frame, in lengths with a gap at every joint.
    for i in (1, 2, 3):
        a, b, c, d = out[i], out[i + 1], inn[i + 1], inn[i]
        half.append(slab(inset([a, b, c, d], 0.006), S0 - 0.05, S0 + 0.47, ch=0.05, back=0.02, paint=HULL))
    whole.append(slab(inset([out[4], out[5], inn[5], inn[4]], 0.006), S0 - 0.05, S0 + 0.50, ch=0.055, back=0.02, paint=HULL))
    # Lifting eyes on the top edge.
    half.append(slab([(0.50, 5.34), (0.86, 5.34), (0.80, 5.56), (0.72, 5.62), (0.64, 5.62), (0.56, 5.56)], S0 + 0.12, S0 + 0.26,
                     ch=0.02, back=0.02, paint=HULL))

    # Plates, row by row. x from the ram to the frame.
    x0, x1 = 0.36, 1.90
    # The big quiet plate.
    half.append(slab(cut_box(x0, x1, 2.31, 3.82, 0.10, "bc"), S0 + 0.14, S0 + 0.30, ch=0.02))
    half.append(slab(cut_box(x0 + 0.02, x1 - 0.09, 2.40, 3.73, 0.14, "bc"), S0 + 0.28, S0 + 0.40, ch=0.035))
    # Low row.
    half.append(slab(cut_box(x0, x1, 1.32, 2.05, 0.08, "c"), S0 + 0.14, S0 + 0.36, ch=0.035))
    # Top row, beside the slit.
    half.append(slab([(0.92, 4.11), (x1, 4.11), (x1, 4.56), (1.68, 4.86), (0.92, 5.17)], S0 + 0.14, S0 + 0.36, ch=0.035))
    half.append(slab([(0.0, 4.98), (0.86, 4.98), (0.86, 5.19), (0.0, 5.19)], S0 + 0.14, S0 + 0.30, ch=0.02))
    # The gate's two bands, with their studs.
    for z in (2.18, 3.965):
        half.append(slab(cut_box(x0 - 0.02, 1.97, z - 0.11, z + 0.11), S0 + 0.14, S0 + 0.47, ch=0.035, paint=HULL))
        half.append(studs([(x, S0 + 0.47, z) for x in (0.52, 0.82, 1.18, 1.48, 1.78)], 0.062, 0.05, dome=True, sides=8))

    # The ram down the middle: a ship's bow with a steel nose.
    def bow(z, b, n, y0, y1):
        return z, [(-b, y0), (b, y0), (b, y0 + 0.09), (n, y1), (-n, y1), (-b, y0 + 0.09)]

    y = S0 + 0.18
    whole.append(hull([bow(1.20, 0.36, 0.085, y, S0 + 0.80), bow(2.20, 0.345, 0.075, y, S0 + 0.77)], bevel=0.02, smooth=35))
    whole.append(hull([bow(2.24, 0.345, 0.075, y, S0 + 0.77), bow(3.25, 0.32, 0.07, y, S0 + 0.71)], bevel=0.02, smooth=35, paint=PLATE))
    whole.append(hull([bow(3.29, 0.32, 0.07, y, S0 + 0.71), bow(4.02, 0.30, 0.065, y, S0 + 0.64), bow(4.30, 0.26, 0.06, y, S0 + 0.46)],
                      bevel=0.02, smooth=35))
    for a, b, ya, yb in ((1.24, 2.17, 0.80, 0.77), (2.27, 3.22, 0.77, 0.71), (3.32, 3.98, 0.71, 0.645)):
        whole.append(hull([(a, [(-0.05, S0 + ya - 0.05), (0.05, S0 + ya - 0.05), (0.05, S0 + ya + 0.03), (-0.05, S0 + ya + 0.03)]),
                           (b, [(-0.05, S0 + yb - 0.05), (0.05, S0 + yb - 0.05), (0.05, S0 + yb + 0.03), (-0.05, S0 + yb + 0.03)])],
                          bevel=0.015, smooth=35, paint=STEEL))
    # The ram's shoe over the blade.
    whole.append(hull([bow(0.40, 0.30, 0.10, S0 + 0.40, S0 + 1.02), bow(0.80, 0.42, 0.11, S0 + 0.30, S0 + 0.95),
                       bow(1.18, 0.44, 0.10, S0 + 0.25, S0 + 0.86)], bevel=0.025, smooth=35, paint=STEEL))

    # The viewing slit: sill, cheeks, a heavy brow, the dark behind.
    whole.append(slab(cut_box(-0.86, 0.86, 4.12, 4.52, 0.08, "ab"), S0 + 0.14, S0 + 0.52, ch=0.05, paint=PLATE))
    half.append(slab(cut_box(0.62, 0.86, 4.53, 4.68), S0 + 0.14, S0 + 0.50, ch=0.03, paint=PLATE))
    whole.append(slab(cut_box(-0.60, 0.60, 4.50, 4.70), S0 + 0.14, S0 + 0.28, ch=0.0, paint=RUBBER))
    whole.append(hull([(-0.92, [(S0 + 0.14, 4.69), (S0 + 0.60, 4.69), (S0 + 0.64, 4.73), (S0 + 0.46, 4.95), (S0 + 0.14, 4.95)]),
                       (0.92, [(S0 + 0.14, 4.69), (S0 + 0.60, 4.69), (S0 + 0.64, 4.73), (S0 + 0.46, 4.95), (S0 + 0.14, 4.95)])],
                      RIGHT, HULL, 0.025, smooth=35))
    whole.append(slab(cut_box(-0.60, 0.60, 4.515, 4.545), S0 + 0.2, S0 + 0.53, ch=0.006, paint=STEEL))

    # The dozer blade: a hollow moldboard with a bolted steel cutting edge.
    mold = [(S0 + 0.0, 1.29), (S0 + 0.47, 1.29), (S0 + 0.42, 1.14), (S0 + 0.395, 0.96), (S0 + 0.43, 0.78), (S0 + 0.52, 0.62),
            (S0 + 0.60, 0.52), (S0 + 0.36, 0.50), (S0 + 0.0, 0.78)]
    half.append(along_x(mold, 0.0, 2.07, paint=PLATE, bevel=0.015, smooth=40))
    edge = [(S0 + 0.47, 0.76), (S0 + 0.53, 0.80), (S0 + 0.86, 0.39), (S0 + 0.84, 0.35), (S0 + 0.72, 0.35)]
    for a, b in ((0.32, 0.99), (1.01, 1.55), (1.57, 2.11)):
        half.append(along_x(edge, a, b, ch=0.012, paint=STEEL))
    n = Vector((0, 0.41, 0.33)).normalized()
    half.append(studs([(x, S0 + 0.64, 0.665) for x in (0.52, 0.80, 1.14, 1.42, 1.70, 1.98)], 0.045, 0.03, to=n, paint=HULL))
    end = [(S0 - 0.03, 1.33), (S0 + 0.53, 1.33), (S0 + 0.47, 1.05), (S0 + 0.56, 0.78), (S0 + 0.86, 0.42), (S0 + 0.74, 0.37), (S0 - 0.03, 0.74)]
    half.append(along_x(end, 2.02, 2.13, ch=0.02, paint=HULL))

    # Behind: ribs, cross beams and the two grips.
    for x in (0.36, 1.14):
        half.append(slab(cut_box(x - 0.06, x + 0.06, 0.86, 5.05), 0, 0.17, ch=0.02, fr=tilted(BACK, (0, S0 + 0.02, 0)), paint=HULL))
    half.append(slab(cut_box(1.84, 1.96, 0.95, 4.5), 0, 0.12, ch=0.02, fr=tilted(BACK, (0, S0 + 0.02, 0)), paint=HULL))
    for z in (1.30, 2.18, 3.72, 4.96):
        w = 1.55 if z > 4.9 else 2.0
        whole.append(slab(cut_box(-w, w, z - 0.08, z + 0.08), 0, 0.23, ch=0.025, fr=tilted(BACK, (0, S0 + 0.02, 0)), paint=PLATE))
    for x in (0.38, 1.12):
        half.append(slab([(S0 + 0.02, 2.60), (S0 - 0.12, 2.72), (S0 - 0.28, 2.88), (S0 - 0.28, 3.02), (S0 - 0.12, 3.18), (S0 + 0.02, 3.30)],
                         x - 0.045, x + 0.045, ch=0.015, back=0.015, fr=RIGHT, paint=PLATE))
    half.append(rod((0.36, 2.0, 2.95), (1.14, 2.0, 2.95), 0.06, sides=14))
    whole.append(slab(cut_box(-0.62, 0.62, 4.42, 4.80, 0.05), 0, 0.14, ch=0.03, fr=tilted(BACK, (0, S0 + 0.02, 0)), paint=PLATE))
    whole.append(slab(cut_box(-0.50, 0.50, 4.52, 4.70, 0.03), 0, 0.17, ch=0.01, fr=tilted(BACK, (0, S0 + 0.02, 0)), paint=RUBBER))
    # Diagonal braces out to the wings.
    half.append(slab([(1.20, 2.26), (1.30, 2.26), (1.90, 3.52), (1.90, 3.64), (1.80, 3.64), (1.20, 2.40)], 0, 0.09, ch=0.015,
                     fr=tilted(BACK, (0, S0 + 0.02, 0)), paint=HULL))

    r = K.join(half, "half")
    ob = K.join([r, K.mirror(r)] + whole, "shield")
    return fold(ob)


# --- The body -----------------------------------------------------------------------------------------------


def make_core():
    half, whole = [], []
    # The chest: a hunched mass, the shoulders forward and high.
    whole.append(hull([(-0.74, K.octa(1.80, 1.46, 0.46, 0, 4.30)), (-0.30, K.octa(2.12, 1.62, 0.50, 0, 4.38)),
                       (0.20, K.octa(2.20, 1.56, 0.46, 0, 4.47)), (0.70, K.octa(2.00, 1.16, 0.36, 0, 4.62)),
                       (1.02, K.octa(1.46, 0.66, 0.22, 0, 4.70))], FRONT, HULL, 0.05, 2))
    # The collar round the reactor, and its hood.
    c = (0, 0, REACTOR[2])
    whole.append(turned([(0.70, 0.52), (0.70, 1.00), (0.74, 1.05), (0.84, 1.05), (0.89, 1.00), (0.91, 0.86), (0.99, 0.80),
                         (1.01, 0.62), (0.97, 0.45)], c, (0, -1, 0), 32, PLATE, closed=True))
    whole.append(turned([(0.0, 0.50), (0.72, 0.50), (0.72, 0.66), (0.0, 0.66)], c, (0, -1, 0), 32, RUBBER))
    whole.append(arch([(0.62, 1.00), (0.66, 1.09), (1.20, 1.03), (1.27, 0.96), (1.27, 0.90), (1.02, 0.91), (0.95, 1.00)], -56, 56, 8, c,
                      PLATE, "Y", 0.015))
    for a in (118, 150, 180, 210, 242):
        o = block((0.20, 0.30, 0.13), (0, -0.94, 0.935), bevel=0.025, paint=HULL)
        o2 = studs([(0, -0.99, 1.0)], 0.035, 0.03, (0, 0, 1))
        half_o = K.join([o, o2])
        half_o.data.transform(Matrix.Translation(Vector(c)) @ Matrix.Rotation(math.radians(a), 4, "Y"))
        whole.append(half_o)
    # Hinge lugs for the lids.
    for z in (-0.31, 0.31):
        half.append(block((0.24, 0.20, 0.14), (0.90, -0.98, LID[2] + z), bevel=0.03, paint=HULL))
    half.append(rod((0.95, -1.0, LID[2] - 0.42), (0.95, -1.0, LID[2] + 0.42), 0.045, 10))
    # Shoulder sockets.
    half.append(turned([(0.0, 0.80), (0.54, 0.80), (0.58, 0.88), (0.58, 1.05), (0.53, 1.11), (0.42, 1.11), (0.40, 1.04), (0.0, 1.04)],
                       (0, SHOULDER[1], SHOULDER[2]), (1, 0, 0), 24, PLATE))
    half.append(rod((1.0, SHOULDER[1], SHOULDER[2]), (1.17, SHOULDER[1], SHOULDER[2]), 0.20, 16, 0.02))
    # Yokes over the shoulders.
    half.append(hull([(0.0, [(0.40, -0.34), (1.10, -0.30), (1.10, 0.62), (0.40, 0.78)]),
                      (0.10, [(0.44, -0.30), (1.04, -0.26), (1.04, 0.58), (0.44, 0.72)])],
                     tilted(UP, (0, 0, 5.24), (0, 6, 0)), PLATE, 0.02, smooth=35))
    # Breastplate, two leaves and a keel.
    half.append(slab([(0.10, 4.30), (0.62, 4.36), (0.80, 4.62), (0.74, 5.00), (0.10, 5.08)], 0.0, 0.12, ch=0.035,
                     fr=tilted(FRONT, (0, 1.05, 0), (0, 0, -10)), paint=PLATE))
    whole.append(block((0.16, 0.30, 0.86), (0, 1.04, 4.68), bevel=0.03, paint=HULL))
    # Flank vents under the shoulders.
    half.append(K.vent((0.62, 0.40, 0.10), 4, (1.10, -0.10, 4.02), (0, 90, 0)))
    # Waist, pelvis, hips.
    whole.append(turned([(0.0, 3.55), (0.60, 3.55), (0.66, 3.62), (0.60, 3.68), (0.66, 3.74), (0.60, 3.80), (0.66, 3.86), (0.0, 3.86)],
                        (0, 0.02, 0), (0, 0, 1), 20, RUBBER))
    whole.append(hull([(3.10, K.octa(0.72, 0.62, 0.14, 0, -0.05)), (3.28, K.octa(1.00, 0.96, 0.2, 0, -0.05)),
                       (3.62, K.octa(1.10, 1.04, 0.2, 0, -0.02))], UP, HULL, 0.04, 1))
    half.append(turned([(0.0, 0.40), (0.34, 0.40), (0.38, 0.46), (0.38, 0.58), (0.33, 0.63), (0.0, 0.63)], (0, HIP[1], HIP[2]), (1, 0, 0), 20,
                       PLATE))
    half.append(rod((0.55, HIP[1], HIP[2]), (0.80, HIP[1], HIP[2]), 0.16, 14, 0.02))
    whole.append(slab([(-0.24, 2.86), (0.24, 2.86), (0.36, 3.12), (0.36, 3.60), (-0.36, 3.60), (-0.36, 3.12)], 0, 0.11, ch=0.035,
                      fr=tilted(FRONT, (0, 0.52, 0), (0, 0, 0)), paint=PLATE))
    whole.append(slab([(-0.22, 2.92), (0.22, 2.92), (0.34, 3.14), (0.34, 3.52), (-0.34, 3.52), (-0.34, 3.14)], 0, 0.10, ch=0.03,
                      fr=tilted(BACK, (0, -0.58, 0)), paint=PLATE))
    # Hoses from the reactor to the hips.
    half.append(K.pipe([(0.42, -0.80, 3.62), (0.56, -0.90, 3.42), (0.55, -0.72, 3.22), (0.42, -0.45, 3.20)], 0.055, 8))
    # Neck.
    whole.append(turned([(0.0, 5.0), (0.40, 5.0), (0.40, 5.10), (0.30, 5.14), (0.30, 5.20), (0.0, 5.20)], (0, HEAD[1], 0), (0, 0, 1), 18, HULL))
    # The mortar's cradle, on the left.
    for x in (-0.33, 0.33):
        whole.append(slab([(-0.30, 4.98), (0.28, 4.98), (0.16, 5.44), (0.06, 5.50), (-0.06, 5.50), (-0.16, 5.44)], x - 0.04, x + 0.04, ch=0.015,
                          back=0.015, fr=tilted(RIGHT, (MORTAR[0], MORTAR[1], 0)), paint=PLATE))
    whole.append(rod((MORTAR[0] - 0.42, MORTAR[1], MORTAR[2]), (MORTAR[0] + 0.42, MORTAR[1], MORTAR[2]), 0.06, 12))
    # Exhausts, on the right.
    for x, y in ((0.60, -0.30), (0.86, -0.30)):
        a, b = Vector((x, y, 5.05)), Vector((x, y - 0.17, 5.64))
        whole.append(aim(K.lathe([(0.105, 0.0), (0.105, 0.40), (0.125, 0.42), (0.125, 0.60), (0.095, 0.60), (0.085, 0.44), (0, 0.44)], 12, paint=HULL), a, b))
    r = K.join(half, "half")
    return K.join([r, K.mirror(r)] + whole, "core")


def make_reactor():
    """The weak spot: a glowing drum in a dark cage. Built along +Z, then laid to face backwards."""
    obs = [K.lathe([(0.57, -0.33), (0.57, 0.22), (0.12, 0.22)], 32, paint=GLOW, glow=1.0)]
    obs.append(K.lathe([(0.50, 0.20), (0.54, 0.35), (0.63, 0.35), (0.675, 0.30), (0.675, 0.17), (0.60, 0.15)], 32, paint=PLATE, closed=True))
    obs.append(K.lathe([(0.0, -0.35), (0.675, -0.35), (0.675, -0.22), (0.60, -0.20), (0.0, -0.20)], 32, paint=HULL))
    rib = block((0.14, 0.10, 0.44), (0, 0.615, -0.03), bevel=0.02, paint=HULL)
    obs.append(around(rib, 16, 11.25))
    bar = block((0.075, 0.40, 0.09), (0, 0.34, 0.26), bevel=0.018, paint=HULL)
    obs.append(around(bar, 8, 22.5))
    obs.append(K.lathe([(0.34, 0.20), (0.34, 0.30), (0.39, 0.30), (0.39, 0.20)], 32, paint=HULL, closed=True))
    obs.append(K.lathe([(0.17, 0.18), (0.17, 0.36), (0.13, 0.41), (0.0, 0.41)], 16, paint=HULL))
    obs.append(K.cyl(0.07, 0.05, (0, 0, 0.42), sides=6, bevel=0.012, seg=1, paint=STEEL))
    obs.append(studs([(0.59 * math.cos(math.radians(a)), 0.59 * math.sin(math.radians(a)), 0.35) for a in range(0, 360, 30)], 0.028, 0.02, (0, 0, 1)))
    ob = K.join(obs, "reactor")
    return K.move(ob, REACTOR, (90, 0, 0))


def make_lid():
    """The right shutter, closed over the outer third of the drum."""
    path = [(0.985, -1.06), (0.94, -1.26), (0.80, -1.43), (0.60, -1.52), (0.25, -1.55)]
    z = LID[2]
    hs = [(z - 0.40, z + 0.40), (z - 0.46, z + 0.46), (z - 0.56, z + 0.56), (z - 0.68, z + 0.68), (z - 0.70, z + 0.70)]
    obs = [shell(path, hs, -0.075, PLATE, bevel=0.02)]
    path2 = [(0.30, -1.52), (0.24, -1.525), (0.21, -1.49)]
    obs.append(block((0.10, 0.12, 1.34), (0.255, -1.52, z), bevel=0.025, paint=HULL))
    for dz in (-0.30, 0.0, 0.30):
        obs.append(shell([(1.01, -1.10), (0.965, -1.28), (0.82, -1.465), (0.61, -1.56), (0.29, -1.59)], [(z + dz - 0.05, z + dz + 0.05)] * 5, -0.05, HULL, bevel=0.012))
    obs.append(rod((0.95, -1.0, z - 0.22), (0.95, -1.0, z + 0.22), 0.08, 12, 0.015, HULL))
    return K.join(obs, "lid")


def make_head():
    y, z = HEAD[1], HEAD[2]
    obs = [hull([(-0.38, K.octa(0.62, 0.34, 0.10, 0, z)), (-0.05, K.octa(0.78, 0.44, 0.12, 0, z)), (0.22, K.octa(0.72, 0.36, 0.10, 0, z - 0.02))],
                tilted(FRONT, (0, y, 0)), HULL, 0.025)]
    # Brow, cheeks, jaw round the visor.
    obs.append(hull([(-0.34, [(-0.34, z + 0.18), (0.34, z + 0.18), (0.26, z + 0.27), (-0.26, z + 0.27)]),
                     (0.42, [(-0.40, z + 0.06), (0.40, z + 0.06), (0.36, z + 0.13), (-0.36, z + 0.13)])],
                    tilted(FRONT, (0, y, 0)), PLATE, 0.015, smooth=35))
    obs.append(slab(cut_box(-0.33, 0.33, z - 0.045, z + 0.055), 0.18, 0.27, ch=0.0, fr=tilted(FRONT, (0, y, 0)), paint=RUBBER))
    obs.append(slab(cut_box(-0.37, 0.37, z - 0.075, z - 0.045), 0.18, 0.32, ch=0.008, fr=tilted(FRONT, (0, y, 0)), paint=STEEL))
    obs.append(slab([(-0.24, z - 0.24), (0.24, z - 0.24), (0.38, z - 0.09), (-0.38, z - 0.09)], 0.10, 0.34, ch=0.03, fr=tilted(FRONT, (0, y, 0)),
                    paint=PLATE))
    side = slab([(-0.24, z - 0.16), (0.22, z - 0.18), (0.30, z + 0.02), (0.18, z + 0.12), (-0.24, z + 0.12)], 0.37, 0.43, ch=0.02,
                fr=tilted(RIGHT, (0, y, 0)), paint=PLATE)
    obs += [side, K.mirror(side)]
    return K.join(obs, "head")


# --- The limbs, right side ----------------------------------------------------------------------------------


def make_upperarm():
    x, y, z = SHOULDER
    obs = [turned([(0.0, -0.17), (0.40, -0.17), (0.43, -0.13), (0.43, 0.20), (0.40, 0.24), (0.24, 0.24), (0.22, 0.27), (0.0, 0.27)], SHOULDER, (1, 0, 0),
                  20, HULL)]
    obs.append(hull([(-1.02, K.octa(0.44, 0.44, 0.11, 0.02, 0.0)), (-0.70, K.octa(0.50, 0.56, 0.13, 0.02, 0.0)),
                     (-0.18, K.octa(0.44, 0.60, 0.13, 0.03, 0.0))], tilted(UP, SHOULDER), HULL, 0.03))
    # The guard over the shoulder. The arm swings some 45 degrees forward to hold the shield: the guard leads.
    obs.append(arch([(-0.18, 0.49), (-0.18, 0.60), (0.26, 0.62), (0.40, 0.50), (0.40, 0.20), (0.33, 0.20), (0.33, 0.46), (0.22, 0.52)], -38, 108, 7, SHOULDER,
                    PLATE, "X", 0.02))
    # Arm plate on the outside and the ram behind.
    obs.append(slab([(-0.24, -0.98), (0.24, -0.98), (0.27, -0.60), (0.20, -0.50), (-0.20, -0.50), (-0.27, -0.60)], 0.29, 0.38, ch=0.03,
                    fr=tilted(RIGHT, SHOULDER), paint=PLATE))
    obs.append(ram((x + 0.02, y - 0.36, z - 0.22), (x + 0.02, y - 0.27, z - 1.06), 0.085))
    # Elbow fork.
    for s in (-1, 1):
        obs.append(slab([(-0.22, -0.92), (0.22, -0.92), (0.26, -1.12), (0.18, -1.33), (-0.18, -1.33), (-0.26, -1.12)], 0.02 + s * 0.22 - 0.05, 0.02 + s * 0.22 + 0.05,
                        ch=0.025, back=0.025, fr=tilted(RIGHT, SHOULDER), paint=PLATE))
    obs.append(rod((x - 0.28, y, ELBOW[2]), (x + 0.32, y, ELBOW[2]), 0.11, 12, 0.015))
    return K.join(obs, "upperarm")


def make_forearm():
    x, y, z = ELBOW
    obs = [K.cyl(0.22, 0.30, (x + 0.02, y, z), (0, 90, 0), sides=18, bevel=0.02, seg=1, paint=HULL)]
    obs.append(hull([(-1.20, K.octa(0.40, 0.42, 0.10, 0.0, 0.0)), (-0.55, K.octa(0.52, 0.56, 0.13, 0.0, 0.0)), (-0.12, K.octa(0.26, 0.38, 0.08, 0.02, 0.0))],
                    tilted(UP, ELBOW), HULL, 0.03))
    obs.append(slab([(-0.20, -1.16), (0.18, -1.16), (0.27, -0.62), (0.24, -0.26), (0.10, -0.18), (-0.14, -0.18), (-0.27, -0.42), (-0.27, -0.66)], 0.29, 0.39,
                    ch=0.035, fr=tilted(RIGHT, ELBOW), paint=PLATE))
    obs.append(ram((x, y - 0.32, z - 0.30), (x, y - 0.26, z - 1.18), 0.075))
    obs.append(turned([(0.0, 1.16), (0.23, 1.16), (0.25, 1.20), (0.25, 1.27), (0.20, 1.30), (0.20, 1.36), (0.0, 1.36)], ELBOW, (0, 0, -1), 16, STEEL))
    # The clamp: a palm, two fingers in front and a thumb behind, closed round the grip bar 0.25 below the wrist.
    obs.append(block((0.50, 0.46, 0.17), (x, y, z - 1.44), bevel=0.035, paint=PLATE))
    hook = [(0.23, -1.46), (0.23, -1.62), (0.14, -1.76), (0.02, -1.80), (-0.03, -1.74), (0.06, -1.68), (0.085, -1.60), (0.085, -1.46)]
    for dx in (-0.16, 0.16):
        obs.append(slab(hook, dx - 0.07, dx + 0.07, ch=0.02, back=0.02, fr=tilted(RIGHT, ELBOW), paint=HULL))
    obs.append(slab([(-p, q) for p, q in hook], -0.075, 0.075, ch=0.02, back=0.02, fr=tilted(RIGHT, ELBOW), paint=HULL))
    return K.join(obs, "forearm")


def make_thigh():
    x, y, z = HIP
    obs = [turned([(0.0, -0.19), (0.33, -0.19), (0.36, -0.15), (0.36, 0.18), (0.33, 0.22), (0.20, 0.22), (0.18, 0.26), (0.0, 0.26)], HIP, (1, 0, 0), 20, HULL)]
    obs.append(hull([(-1.22, K.octa(0.46, 0.46, 0.11, 0, 0)), (-0.62, K.octa(0.58, 0.66, 0.15, 0, 0)), (-0.12, K.octa(0.40, 0.58, 0.12, 0, 0))],
                    tilted(UP, HIP), HULL, 0.03))
    obs.append(wrap3([(-1.16, 0.22, 0.10, 0.24, 0.40), (-0.95, 0.25, 0.11, 0.28, 0.45), (-0.45, 0.27, 0.12, 0.30, 0.47), (-0.20, 0.20, 0.10, 0.24, 0.42)], 0.11,
                     PLATE, HIP))
    obs.append(ram((x, y - 0.42, z - 0.20), (x, y - 0.34, z - 1.16), 0.115))
    for s in (-1, 1):
        obs.append(slab([(-0.24, -1.12), (0.24, -1.12), (0.28, -1.42), (0.20, -1.68), (-0.20, -1.68), (-0.28, -1.42)], s * 0.29 - 0.05, s * 0.29 + 0.05, ch=0.025,
                        back=0.025, fr=tilted(RIGHT, HIP), paint=PLATE))
    obs.append(rod((x - 0.38, y, KNEE[2]), (x + 0.38, y, KNEE[2]), 0.13, 12, 0.015))
    return K.join(obs, "thigh")


def make_shin():
    x, y, z = KNEE
    obs = [K.cyl(0.25, 0.44, KNEE, (0, 90, 0), sides=20, bevel=0.02, seg=1, paint=HULL)]
    # The weak spot behind the knee: a glowing band between dark rims.
    obs.append(K.cyl(0.265, 0.15, KNEE, (0, 90, 0), sides=20, bevel=0.0, paint=GLOW, glow=1.0))
    obs.append(hull([(-1.34, K.octa(0.38, 0.42, 0.10, 0, 0)), (-0.60, K.octa(0.54, 0.66, 0.14, 0, -0.03)), (-0.16, K.octa(0.38, 0.40, 0.10, 0, 0.02))],
                    tilted(UP, KNEE), HULL, 0.03))
    obs.append(wrap3([(-1.30, 0.21, 0.10, 0.22, 0.36), (-0.75, 0.27, 0.12, 0.28, 0.46), (-0.20, 0.30, 0.12, 0.28, 0.50), (0.22, 0.22, 0.10, 0.20, 0.44)], 0.12,
                     PLATE, KNEE))
    for s in (-0.14, 0.14):
        obs.append(ram((x + s, y - 0.38, z - 0.52), (x + s, y - 0.24, z - 1.44), 0.07))
    for s in (-1, 1):
        obs.append(slab([(-0.18, -1.24), (0.18, -1.24), (0.21, -1.52), (0.15, -1.70), (-0.15, -1.70), (-0.21, -1.52)], s * 0.22 - 0.04, s * 0.22 + 0.04, ch=0.02,
                        back=0.02, fr=tilted(RIGHT, KNEE), paint=PLATE))
    obs.append(rod((x - 0.29, y, ANKLE[2]), (x + 0.29, y, ANKLE[2]), 0.10, 12, 0.015))
    return K.join(obs, "shin")


def make_foot():
    x, y, z = ANKLE
    obs = [K.cyl(0.19, 0.32, ANKLE, (0, 90, 0), sides=16, bevel=0.02, seg=1, paint=HULL)]
    side = [(-0.52, -0.30), (0.62, -0.30), (0.60, -0.10), (0.24, 0.08), (-0.22, 0.10), (-0.50, -0.06)]
    obs.append(slab(side, -0.40, 0.40, ch=0.06, back=0.06, fr=tilted(RIGHT, ANKLE), paint=HULL))
    for s in (-1, 1):
        toe = [(0.40, -0.33), (0.96, -0.33), (0.98, -0.22), (0.86, -0.08), (0.50, 0.02), (0.40, 0.0)]
        obs.append(slab(toe, s * 0.29 - 0.23, s * 0.29 + 0.23, ch=0.04, back=0.04, fr=tilted(RIGHT, ANKLE, (0, 0, -s * 5)), paint=PLATE))
        claw = [(0.90, -0.30), (0.90, -0.14), (1.06, -0.16), (1.15, -0.26), (1.18, -0.38), (1.08, -0.32)]
        for t in (-0.11, 0.11):
            obs.append(slab(claw, s * 0.29 + t - 0.07, s * 0.29 + t + 0.07, ch=0.02, back=0.02, fr=tilted(RIGHT, ANKLE, (0, 0, -s * 5)), paint=STEEL))
    heel = [(-0.36, -0.33), (-0.36, 0.02), (-0.60, -0.06), (-0.68, -0.20), (-0.64, -0.33)]
    obs.append(slab(heel, -0.20, 0.20, ch=0.04, back=0.04, fr=tilted(RIGHT, ANKLE), paint=PLATE))
    spur = [(-0.58, -0.28), (-0.60, -0.12), (-0.72, -0.18), (-0.80, -0.38), (-0.70, -0.32)]
    obs.append(slab(spur, -0.12, 0.12, ch=0.02, back=0.02, fr=tilted(RIGHT, ANKLE), paint=STEEL))
    obs.append(block((0.74, 0.98, 0.08), (x, y + 0.04, 0.04), bevel=0.0, paint=RUBBER))
    return K.join(obs, "foot")


def make_mortar():
    obs = [turned([(0.0, -0.40), (0.17, -0.40), (0.24, -0.32), (0.26, -0.20), (0.26, 0.12), (0.22, 0.16), (0.22, 0.46), (0.27, 0.49), (0.27, 0.66), (0.24, 0.70),
                   (0.185, 0.70), (0.175, 0.30), (0.0, 0.30)], MORTAR, (0, 1, 0), 20, HULL)]
    obs.append(turned([(0.265, -0.14), (0.285, -0.12), (0.285, 0.04), (0.265, 0.06), (0.25, 0.0), (0.25, -0.08)], MORTAR, (0, 1, 0), 20, PLATE, closed=True))
    obs.append(K.cyl(0.12, 0.60, MORTAR, (0, 90, 0), sides=14, bevel=0.015, seg=1, paint=PLATE))
    return K.join(obs, "mortar")


# --- All of it ----------------------------------------------------------------------------------------------


def pair(name, ob, at):
    """A right-hand piece and its mirror image."""
    left = K.mirror(ob)
    K.part(name + "_r", ob, at)
    K.part(name + "_l", left, (-at[0], at[1], at[2]))


def build():
    K.reset()
    K.part("core", make_core(), PELVIS)
    K.part("reactor", make_reactor(), REACTOR)
    pair("lid", make_lid(), LID)
    K.part("head", make_head(), HEAD)
    pair("upperarm", make_upperarm(), SHOULDER)
    pair("forearm", make_forearm(), ELBOW)
    pair("thigh", make_thigh(), HIP)
    pair("shin", make_shin(), KNEE)
    pair("foot", make_foot(), ANKLE)
    K.part("shield", make_shield(), SHIELD)
    K.part("mortar", make_mortar(), MORTAR)
    # The exporter writes the mesh's *render* colour into COLOR_0, the only one Godot reads. The kit sets the
    # active one, and without this line every piece comes out white: slot 7, all of it glowing.
    for ob in [o for o in bpy.data.objects if o.name in PIECES]:
        ob.data.color_attributes.render_color_index = 0


if __name__ == "__main__":
    build()
    if "--draft" in sys.argv:
        K.finish("bulwark", sys.argv[sys.argv.index("--draft") + 1], bake=False)
    else:
        K.finish("bulwark", os.path.normpath(os.path.join(HERE, "..")), size=2048)
