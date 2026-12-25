"""The BULWARK: a walking shield you can't hurt from the front, with its reactor on its back.

    /home/user/tools/bl/bin/python robots/ground/models/src/bulwark.py            the real thing: GLB and baked mask
    /home/user/tools/bl/bin/python robots/ground/models/src/bulwark.py --draft D  no bake, written to folder D

The idea: a crusader's great helm crossed with a dozer blade. The shield is the face (a brow, a slit, a ram down the
middle, a tower as its coat of arms), the machine behind it is all shoulders, legs and one big glowing drum.

Nose along +Y, up +Z, right +X, 1 unit = 1 m, standing on z = 0 with straight legs and hanging arms.
Everything on the limbs is made once, on the right, and mirrored. The shield is made flat and bent at the end.
"""
import math
import os
import random
import sys

import bpy  # first: it brings bmesh and mathutils along

import bmesh
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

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
    for name, (x, z), a, b in (("a", (x0, z0), (0, c), (c, 0)), ("b", (x1, z0), (-c, 0), (0, c)), ("c", (x1, z1), (0, -c), (-c, 0)),
                               ("d", (x0, z1), (c, 0), (0, -c))):
        if c > 0 and name in corners:
            out += [(x + a[0], z + a[1]), (x + b[0], z + b[1])]
        else:
            out.append((x, z))
    return out


def turn(pts, deg, at=(0, 0)):
    """An outline turned round a point."""
    s, c = math.sin(math.radians(deg)), math.cos(math.radians(deg))
    return [(at[0] + (x - at[0]) * c - (y - at[1]) * s, at[1] + (x - at[0]) * s + (y - at[1]) * c) for x, y in pts]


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


def block(size, at=(0, 0, 0), rot=(0, 0, 0), bevel=0.03, seg=1, paint=HULL, taper=(1, 1), shift=(0, 0), smooth=50.0, name="block"):
    """A box with a cheap rounded edge (one chamfer, smooth shading)."""
    x, y, z = size[0] / 2, size[1] / 2, size[2] / 2
    lo = [(-x, -y), (x, -y), (x, y), (-x, y)]
    hi = [(p * taper[0] + shift[0], q * taper[1] + shift[1]) for p, q in lo]
    return hull([(-z, lo), (z, hi)], tilted(UP, at, rot), paint, bevel, seg, smooth, name=name)


def convex(points, paint=HULL, smooth=35.0):
    """The tightest body round some points."""
    bm = bmesh.new()
    r = bmesh.ops.convex_hull(bm, input=[bm.verts.new(p) for p in points])
    junk = {g for g in r["geom_interior"] + r["geom_unused"] if isinstance(g, bmesh.types.BMVert)}
    bmesh.ops.delete(bm, geom=list(junk), context="VERTS")
    return K._emit(bm, "convex", paint, 0.0, 0.0, smooth)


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


def ram(a, b, r=0.1, split=0.56, sides=14, barrel=PLATE, eye=True):
    """A hydraulic ram between two pins (pins along x)."""
    n = (Vector(b) - Vector(a)).length
    s, e = n * split, r * 0.7
    obs = [K.lathe([(r * 0.72, e * 0.4), (r, e + 0.03), (r, s * 0.55), (r * 1.07, s * 0.55 + 0.01), (r * 1.07, s * 0.55 + r * 0.5),
                    (r, s * 0.55 + r * 0.5 + 0.01), (r, s - r * 0.7), (r * 1.18, s - r * 0.7 + 0.01), (r * 1.18, s),
                    (r * 0.85, s + r * 0.25), (r * 0.6, s + r * 0.25)], sides, paint=barrel),
           K.lathe([(r * 0.56, s + 0.02), (r * 0.56, n - e)], sides - 2, paint=STEEL)]
    if eye:
        for z, k in ((0, 1.0), (n, 0.9)):
            obs.append(K.cyl(r * k, r * 1.5, (0, 0, z), (0, 90, 0), sides=12, bevel=r * 0.14, seg=1, paint=HULL))
    return aim(K.join(obs, "ram"), a, b)


def arch(profile, angles, at, paint=PLATE, axis="X", bevel=0.0, smooth=35.0, glow=0.0, name="arch"):
    """A closed profile [(x, radius)] turned round an axis through a list of angles.
    Axis X: 0 is up, 90 is forward. Axis Y: x runs backwards, 0 is up, 90 is right."""
    bm = bmesh.new()
    rs = []
    for a in angles:
        s, c = math.sin(math.radians(a)), math.cos(math.radians(a))
        rs.append([bm.verts.new((x, r * s, r * c) if axis == "X" else (r * s, -x, r * c)) for x, r in profile])
    m = len(profile)
    for a, b in zip(rs, rs[1:]):
        for i in range(m):
            j = (i + 1) % m
            bm.faces.new((a[i], a[j], b[j], b[i]))
    bm.faces.new(rs[0][::-1])
    bm.faces.new(rs[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    K._bevel(bm, bevel, 1, 24)
    return K.move(K._emit(bm, name, paint, glow, 0.0, smooth), at)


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


def rail(points, r=0.02, paint=STEEL):
    """A grab rail: a thin bent bar."""
    return K.pipe(points, r, 6, paint, bend=2)


def shell(path, heights, t, paint=PLATE, bevel=0.0, smooth=35.0, name="shell"):
    """A bent upright plate: a path in plan [(x, y)], its low and high edge at every point, thickness t to the left."""
    n = len(path)
    inner = []
    for i in range(n):
        d1 = (Vector(path[min(n - 1, i + 1)]) - Vector(path[min(n - 2, i)])).normalized()
        d0 = (Vector(path[max(1, i)]) - Vector(path[max(0, i - 1)])).normalized()
        n0, n1 = Vector((-d0.y, d0.x)), Vector((-d1.y, d1.x))
        m = (n0 + n1).normalized()
        inner.append(Vector(path[i]) + m * (t / max(0.5, m.dot(n0))))
    bm = bmesh.new()
    rs = []
    for i in range(n):
        lo, hi = heights[i]
        rs.append([bm.verts.new((*p, z)) for p, z in ((path[i], lo), (path[i], hi), (inner[i], hi), (inner[i], lo))])
    for a, b in zip(rs, rs[1:]):
        for i in range(4):
            j = (i + 1) % 4
            bm.faces.new((a[i], a[j], b[j], b[i]))
    bm.faces.new(rs[0][::-1])
    bm.faces.new(rs[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    K._bevel(bm, bevel, 1, 50)
    return K._emit(bm, name, paint, 0.0, 0.0, smooth)


def wrap3(levels, t, paint=PLATE, at=(0, 0, 0), bevel=0.022, back=False, name="wrap3"):
    """A three-sided plate standing upright: a flat front and two slanted sides.
    levels: (z, half width of the front, how far the sides go out, how far they go back, y of the front)."""
    secs = []
    for z, w, s, d, y in levels:
        a = Vector((s, d)).normalized()
        nx, ny = a.y * t, a.x * t  # the slanted sides are as thick as the front
        k = t * math.tan(0.5 * math.atan2(d, s))
        secs.append((z, [(-w - s, y - d), (-w, y), (w, y), (w + s, y - d), (w + s - nx, y - d - ny), (w - k, y - t), (-w + k, y - t),
                         (-w - s + nx, y - d - ny)]))
    fr = tilted(frame((1, 0, 0), (0, -1, 0), (0, 0, 1)) if back else UP, at)
    return hull(secs, fr, paint, bevel, 1, smooth=35.0, name=name)


# --- Battle damage, paint marks, faces nobody sees ----------------------------------------------------------


def bounds(ob):
    vs = [v.co for v in ob.data.vertices]
    return [(min(v[i] for v in vs), max(v[i] for v in vs)) for i in range(3)]


def cut(obs, tools):
    """Takes the tools (closed shapes) out of every object they touch. The fresh faces keep the tool's paint."""
    boxes = [(t, bounds(t)) for t in tools]
    for ob in obs:
        mine = bounds(ob)
        near = [t for t, b in boxes if all(b[i][0] < mine[i][1] and b[i][1] > mine[i][0] for i in range(3))]
        if not near:
            continue
        for t in near:
            m = ob.modifiers.new("cut", "BOOLEAN")
            m.object, m.operation, m.solver = t, "DIFFERENCE", "EXACT"
        me = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
        ob.modifiers.clear()
        ob.data = me
        me.set_sharp_from_angle(angle=math.radians(33))
    return obs


def gouge(a, b, y, w=0.06, h=0.035, paint=STEEL):
    """A scratch from a to b (x, z) in a face at depth y that looks forward."""
    a, b = Vector((a[0], y + 0.002, a[1])), Vector((b[0], y + 0.002, b[1]))
    d = b - a
    s = d.normalized().cross(Vector((0, 1, 0))) * w / 2
    rim = [a, a + d * 0.22 + s, a + d * 0.7 + s * 0.85, b, a + d * 0.74 - s * 0.85, a + d * 0.3 - s]
    up, dn = Vector((0, 0.05, 0)), Vector((0, -h, 0))
    return convex(rim + [p + up for p in rim] + [a + d * 0.26 + dn, a + d * 0.7 + dn * 0.8], paint)


def pock(rnd, x, z, y, r=0.07, h=0.03, paint=HULL):
    """A hit that did not get through: a rough shallow hole."""
    n = rnd.randint(6, 8)
    a = rnd.uniform(0, 6.28)
    rim = [Vector((x + r * rnd.uniform(0.72, 1.2) * math.cos(a + 6.28 * i / n), y + 0.002, z + r * rnd.uniform(0.72, 1.2) * math.sin(a + 6.28 * i / n)))
           for i in range(n)]
    pit = [Vector((x + r * rnd.uniform(-0.4, 0.4), y - h * rnd.uniform(0.7, 1.0), z + r * rnd.uniform(-0.4, 0.4))) for _ in range(3)]
    return convex(rim + [p + Vector((0, 0.04, 0)) for p in rim] + pit, paint)


def chips(rnd, x0, x1, z0, z1, y, n, lo, hi):
    """Flakes of paint, to take out of a stencilled mark."""
    out = []
    for _ in range(n):
        x, z, r = rnd.uniform(x0, x1), rnd.uniform(z0, z1), rnd.uniform(lo, hi) * rnd.uniform(0.4, 1.0)
        k = rnd.randint(4, 6)
        a = rnd.uniform(0, 6.28)
        pts = [(x + r * rnd.uniform(0.6, 1.25) * math.cos(a + 6.28 * i / k), z + r * rnd.uniform(0.5, 1.0) * math.sin(a + 6.28 * i / k))
               for i in range(k)]
        out.append(slab(pts, y - 0.03, y + 0.03, ch=0.0, paint=MARK))
    return out


# Stencils: outlines in a box one unit high, middle at x = 0, with the gaps a stencil needs.
TOWER = [[(-0.36, 0.0), (0.36, 0.0), (0.36, 0.13), (-0.36, 0.13)],
         [(-0.30, 0.165), (0.30, 0.165), (0.235, 0.285), (-0.235, 0.285)],
         [(-0.215, 0.32), (-0.035, 0.32), (-0.035, 0.67), (-0.18, 0.67)], [(0.035, 0.32), (0.215, 0.32), (0.18, 0.67), (0.035, 0.67)],
         [(-0.22, 0.705), (0.22, 0.705), (0.32, 0.80), (-0.32, 0.80)],
         [(-0.32, 0.835), (-0.155, 0.835), (-0.155, 1.0), (-0.32, 1.0)], [(-0.08, 0.835), (0.08, 0.835), (0.08, 1.0), (-0.08, 1.0)],
         [(0.155, 0.835), (0.32, 0.835), (0.32, 1.0), (0.155, 1.0)]]
_O = [(-0.035, 0.0), (-0.14, 0.0), (-0.30, 0.16), (-0.30, 0.84), (-0.14, 1.0), (-0.035, 1.0), (-0.035, 0.82), (-0.075, 0.82), (-0.12, 0.77),
      (-0.12, 0.23), (-0.075, 0.18), (-0.035, 0.18)]
DIGIT = {"0": [_O, [(-x, z) for x, z in _O]],
         "7": [[(-0.29, 0.83), (0.30, 0.83), (0.30, 1.0), (-0.29, 1.0)], [(0.10, 0.785), (0.29, 0.785), (0.05, 0.0), (-0.15, 0.0)]]}


def stencil(shapes, at, size, w, fr=FRONT, t=0.004, lean=0.0):
    """Paint on a surface at depth w: thin enough to be a mark, thick enough not to flicker."""
    return [slab(turn([(at[0] + x * size, at[1] + z * size) for x, z in s], lean, at), w - 0.012, w + t, ch=0.0, fr=fr, paint=MARK, name="mark")
            for s in shapes]


def number(text, at, size, w, fr=FRONT, t=0.004):
    out = []
    for i, c in enumerate(text):
        out += stencil(DIGIT[c], (at[0] + (i - (len(text) - 1) / 2) * size * 0.74, at[1]), size, w, fr, t)
    return out


def hidden(ob, rays=160, step=0.06):
    """Takes away the faces nobody can ever see: from anywhere on them every ray ends on the same piece."""
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    tree = BVHTree.FromBMesh(bm)
    dirs = []
    for i in range(rays):  # even over the sphere
        z = 1 - 2 * (i + 0.5) / rays
        a = i * 2.399963
        dirs.append(Vector((math.sqrt(1 - z * z) * math.cos(a), math.sqrt(1 - z * z) * math.sin(a), z)))
    parts = {}
    for t in bm.calc_loop_triangles():
        parts.setdefault(t[0].face, []).append([q.vert.co for q in t])

    def spots(f):
        yield f.calc_center_median()
        for a, b, c in parts[f]:
            n = min(12, 1 + int(max((a - b).length, (b - c).length, (c - a).length) / step))
            for i in range(n + 1):
                for j in range(n + 1 - i):
                    u, v = (i + 0.08) / (n + 0.24), (j + 0.08) / (n + 0.24)
                    yield a * (1 - u - v) + b * u + c * v

    dead = []
    for f in bm.faces:
        out = [d for d in dirs if d.dot(f.normal) > 0.02]
        lift = f.normal * 0.0015
        if not any(tree.ray_cast(p + lift, d)[0] is None for p in spots(f) for d in out):
            dead.append(f)
    bmesh.ops.delete(bm, geom=dead, context="FACES")
    bm.to_mesh(ob.data)
    bm.free()
    return ob


def repaint(ob, paint, test):
    """Gives the faces that pass the test (normal, centre) another paint."""
    col = ob.data.color_attributes[0].data
    for f in ob.data.polygons:
        if test(f.normal, f.center):
            for i in f.loop_indices:
                col[i].color = (paint / 7.0, 0.0, 0.0, 1.0)
    return ob


# --- The shield ---------------------------------------------------------------------------------------------

FOLD_AT = 1.02  # where the wings begin
LEAN = math.tan(math.radians(15.0))  # how the wings fall back
VEE = math.tan(math.radians(7.0))  # how the middle comes forward to the ram
S0 = 2.20  # the back of the slab


def bend(ob, vee=True):
    """Bends a flat piece of the shield: the wings lean back, and with `vee` the middle comes forward."""
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    for at in (-FOLD_AT, 0.0, FOLD_AT) if vee else (-FOLD_AT, FOLD_AT):
        if min(v.co.x for v in bm.verts) < at - 1e-3 and max(v.co.x for v in bm.verts) > at + 1e-3:
            r = bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], dist=1e-4, plane_co=(at, 0, 0),
                                       plane_no=(1, 0, 0))
            for e in r["geom_cut"]:
                if isinstance(e, bmesh.types.BMEdge):
                    e.smooth = False
    for v in bm.verts:
        d = abs(v.co.x) - FOLD_AT
        v.co.y -= d * LEAN if d > 0 else (d * VEE if vee else 0.0)
    bm.to_mesh(ob.data)
    bm.free()
    return ob


def along_x(section, x0, x1, ch=0.0, paint=PLATE, bevel=0.0, smooth=35.0, y0=S0):
    """A section (depth in front of the slab's back, z) run along x."""
    s = [(y0 + d, z) for d, z in section]
    lv = [(inset(s, ch), x0), (s, x0 + ch), (s, x1 - ch), (inset(s, ch), x1)] if ch > 0 else [(s, x0), (s, x1)]
    return rings(lv, RIGHT, paint, smooth, bevel)


def make_shield():
    rnd = random.Random(7)

    def front(pts, d0, d1, ch=0.035, paint=PLATE, back=0.0):
        return slab(pts, S0 + d0, S0 + d1, ch, back, paint=paint)

    def two(ob):
        return [ob, K.mirror(ob)]

    # face: bent into the bow and back along the wings. wing: only the wings lean back. keel: not bent.
    # helm: bent, then lifted towards its ends. bolts go where their plate goes but are never cut.
    face, wing, keel, helm, face_bolts, helm_bolts = [], [], [], [], [], []

    # The slab the plates hang on: seen in the gaps and from behind.
    out = [(-2.06, 1.0), (2.06, 1.0), (2.06, 4.62), (1.76, 4.96), (1.02, 5.22), (-1.02, 5.22), (-1.76, 4.96), (-2.06, 4.62)]
    wing.append(front(out, 0.0, 0.13, 0.0, HULL))
    face.append(front(inset(out, 0.03), 0.10, 0.22, 0.0, HULL))

    # The frame: a beam on top, battlement blocks on the corners, posts at the sides with their clamps.
    face.append(front(cut_box(-0.87, 0.87, 5.04, 5.34), -0.06, 0.54, 0.06, HULL, 0.03))
    for o in (front(cut_box(0.83, 1.23, 4.92, 5.44, 0.09, "cd"), -0.09, 0.64, 0.065, HULL, 0.03),
              front([(1.20, 4.94), (1.86, 4.70), (1.86, 4.94), (1.20, 5.18)], -0.05, 0.44, 0.05, HULL, 0.03),
              front([(1.80, 4.36), (2.14, 4.36), (2.14, 4.84), (2.00, 5.04), (1.80, 5.04)], -0.09, 0.57, 0.065, HULL, 0.03),
              front(cut_box(1.90, 2.12, 1.90, 4.40), -0.06, 0.45, 0.05, HULL, 0.03),
              front(cut_box(1.84, 2.16, 2.50, 2.82, 0.05), -0.09, 0.54, 0.045, HULL, 0.03),
              front(cut_box(1.84, 2.16, 3.56, 3.88, 0.05), -0.09, 0.54, 0.045, HULL, 0.03),
              front([(0.42, 5.28), (0.72, 5.28), (0.68, 5.50), (0.62, 5.57), (0.52, 5.57), (0.46, 5.50)], 0.14, 0.28, 0.02, HULL, 0.02)):
        face += two(o)
    face_bolts += two(studs([(2.0, S0 + 0.54, z) for z in (2.66, 3.72)], 0.062, 0.045, dome=True, sides=8))
    face_bolts += two(studs([(x, S0 + 0.54, 5.19) for x in (0.24, 0.62)], 0.05, 0.035, dome=True, sides=8))
    eyes = [rod((q * 0.57, S0, 5.46), (q * 0.57, S0 + 0.5, 5.46), 0.052, 10, 0.0, HULL) for q in (-1, 1)]

    # The big quiet plates. One whole plate with the coat of arms, one that was hit and patched.
    top = lambda x: 3.95 + 0.10 * x  # they follow the slope of the brow
    for q in (-1, 1):
        face.append(front([(q * 0.30, 1.99), (q * 1.75, 1.99), (q * 1.87, 2.11), (q * 1.87, top(1.87) - 0.12), (q * 1.75, top(1.75)), (q * 0.30, top(0.30))],
                          0.18, 0.30, 0.02))
    arms = front([(0.35, 2.07), (1.58, 2.07), (1.79, 2.28), (1.79, top(1.79) - 0.28), (1.58, top(1.58) - 0.09), (0.35, top(0.35) - 0.09)],
                 0.28, 0.42, 0.045)
    high = front([(-0.35, 3.14), (-1.79, 2.72), (-1.79, top(1.79) - 0.28), (-1.58, top(1.58) - 0.09), (-0.35, top(0.35) - 0.09)], 0.28, 0.42, 0.045)
    low = front([(-0.35, 2.07), (-1.58, 2.07), (-1.79, 2.28), (-1.79, 2.66), (-0.35, 3.08)], 0.28, 0.42, 0.045)
    spot = lambda d: inset(turn(cut_box(-1.70, -1.00, 2.33, 2.93, 0.06), 6, (-1.35, 2.6)), d)
    patch = front(spot(0.0), 0.40, 0.48, 0.02, HULL)
    face += [arms, high, low, patch]
    face_bolts.append(studs([(x, S0 + 0.48, z) for x, z in inset(turn(cut_box(-1.70, -1.00, 2.33, 2.93), 6, (-1.35, 2.6)), 0.08)], 0.034, 0.026))
    # Small plates on the wings, beside the brow.
    face += two(front([(1.39, 4.21), (1.84, 4.24), (1.84, 4.65), (1.39, 4.82)], 0.18, 0.38, 0.035))

    # The helm: a heavy brow over a dark slit, a thick sill under it. It falls towards the middle: an angry look.
    # The player always looks up at it, so what they see in the slit is the brow's underside: that is black too.
    brow = along_x([(0.14, 4.75), (0.74, 4.72), (0.81, 4.78), (0.77, 4.89), (0.44, 5.03), (0.14, 5.05)], -1.34, 1.34, 0.05)
    sill = along_x([(0.14, 4.04), (0.50, 4.04), (0.57, 4.11), (0.57, 4.41), (0.46, 4.53), (0.14, 4.53)], -1.28, 1.28, 0.05)
    helm += [brow, sill]
    helm.append(along_x([(0.10, 4.46), (0.27, 4.46), (0.27, 4.84), (0.10, 4.84)], -1.2, 1.2, 0.0, RUBBER))
    helm.append(along_x([(0.40, 4.52), (0.478, 4.516), (0.478, 4.54), (0.40, 4.545)], -1.10, 1.10, 0.0, STEEL))
    helm += two(front(cut_box(1.10, 1.37, 4.42, 4.83), 0.14, 0.63, 0.045, HULL))
    helm_bolts.append(studs([(q * x, S0 + 0.57, 4.26) for q in (-1, 1) for x in (0.50, 0.83, 1.13)], 0.058, 0.045, dome=True, sides=8))

    # The dozer blade: a hollow moldboard under a square lip, with a bolted cutting edge.
    mold = [(0.0, 1.95), (0.53, 1.95), (0.58, 1.90), (0.58, 1.79), (0.53, 1.74), (0.44, 1.71), (0.385, 1.50), (0.37, 1.27), (0.40, 1.05), (0.47, 0.85),
            (0.58, 0.66), (0.52, 0.55), (0.28, 0.62), (0.0, 0.92)]
    face.append(along_x(mold, -2.08, 2.08, 0.0, PLATE, smooth=38))
    edge = [(0.545, 0.74), (0.595, 0.77), (0.86, 0.41), (0.83, 0.35), (0.72, 0.35)]
    for a, b in ((0.26, 0.98), (0.995, 1.535), (1.55, 2.07)):
        face += two(along_x(edge, a, b, 0.010, STEEL))
    face_bolts += two(studs([(x, S0 + 0.70, 0.62) for x in (0.52, 0.80, 1.13, 1.40, 1.68, 1.93)], 0.044, 0.028, to=(0, 0.816, 0.578), paint=HULL))
    for x in (0.70, 1.28, 1.78):  # gussets under the lip
        face += two(slab([(S0 + 0.36, 1.76), (S0 + 0.54, 1.76), (S0 + 0.50, 1.66), (S0 + 0.375, 1.26), (S0 + 0.34, 1.26)], x - 0.032, x + 0.032, 0.012, 0.012, RIGHT, HULL))
    side = [(-0.05, 2.03), (0.60, 2.03), (0.66, 1.94), (0.52, 1.66), (0.455, 1.30), (0.50, 1.02), (0.64, 0.74), (0.88, 0.44), (0.80, 0.34), (-0.05, 0.92)]
    face += two(along_x(side, 2.05, 2.17, 0.025, HULL))
    face += two(along_x([(0.62, 0.72), (0.69, 0.76), (0.99, 0.42), (0.95, 0.33), (0.77, 0.33)], 2.02, 2.20, 0.02, STEEL))

    # The ram: a ship's bow in lames that lap over each other and grow towards the street.
    def bow(z, b, m, dn, d1=0.55, d0=0.28):
        d2 = d1 + (dn - d1) * 0.62
        return z, [(-b, S0 + d0), (b, S0 + d0), (b, S0 + d1), (m, S0 + d2), (0.05, S0 + dn), (-0.05, S0 + dn), (-m, S0 + d2), (-b, S0 + d1)]

    lames = [((4.62, 0.17, 0.105, 0.80), (3.60, 0.26, 0.155, 0.95)), ((3.72, 0.215, 0.13, 0.865), (2.62, 0.31, 0.185, 1.05)),
             ((2.74, 0.265, 0.16, 0.965), (1.60, 0.37, 0.22, 1.15))]
    for a, b in lames:
        keel.append(hull([bow(*a), bow(*b)], UP, PLATE, 0.024, smooth=24))
        za, zb, da, db = a[0] - 0.13, b[0] + 0.02, a[3], b[3]
        da += (db - da) * 0.13 / (a[0] - b[0])
        keel.append(hull([(z, [(-0.062, S0 + d - 0.06), (0.062, S0 + d - 0.06), (0.05, S0 + d + 0.035), (-0.05, S0 + d + 0.035)]) for z, d in ((za, da), (zb, db))],
                         UP, STEEL, 0.014, smooth=35))
    keel.append(hull([bow(1.72, 0.32, 0.19, 1.05), bow(1.05, 0.42, 0.245, 1.18, 0.60), bow(0.60, 0.41, 0.23, 1.265, 0.80)], UP, HULL, 0.03, smooth=24))
    keel.append(hull([bow(0.64, 0.37, 0.20, 1.29, 0.78, 0.5), bow(0.34, 0.24, 0.12, 1.36, 1.00, 0.7)], UP, STEEL, 0.025, smooth=24))
    # The flange it is bolted down with.
    face += two(front([(0.16, 4.00), (0.37, 4.00), (0.50, 1.97), (0.16, 1.97)], 0.40, 0.475, 0.015, HULL))
    face_bolts += two(studs([(0.315 + 0.063 * (4.0 - z), S0 + 0.475, z) for z in (3.84, 3.43, 3.01, 2.60, 2.18)], 0.034, 0.03))

    # What it has been through.
    y = S0 + 0.42
    marks = stencil(TOWER, (FOLD_AT, 2.44), 1.16, y)
    flakes = chips(rnd, FOLD_AT - 0.44, FOLD_AT + 0.44, 2.40, 3.64, y, 16, 0.03, 0.085)
    scars = [gouge((-0.60 - i * 0.18, 3.84 - i * 0.04), (-1.10 - i * 0.17, 2.52 + i * 0.05), y, 0.08, 0.05) for i in range(3)]  # something big with claws
    scars += [gouge((0.50, 2.60), (1.72, 3.32), y, 0.06, 0.04), gouge((1.22, 3.80), (1.68, 3.04), y, 0.042, 0.028), gouge((0.44, 3.62), (0.76, 3.10), y, 0.035, 0.022),
              gouge((-0.46, 2.26), (-0.92, 2.42), y, 0.045, 0.03), gouge((-0.52, 2.98), (-0.80, 2.18), y, 0.03, 0.02)]
    scars += [gouge((-1.62, 2.52), (-1.10, 2.72), S0 + 0.48, 0.035, 0.022)]
    for x, z, r in ((1.55, 2.44, 0.10), (1.40, 2.29, 0.06), (1.66, 2.62, 0.05), (1.27, 2.20, 0.045), (0.52, 3.40, 0.07), (0.62, 3.30, 0.04), (0.45, 3.24, 0.05), (-1.60, 3.46, 0.09),
                    (-1.46, 3.60, 0.05), (-1.68, 3.30, 0.045), (-0.50, 3.52, 0.05), (-0.62, 2.60, 0.06), (-0.52, 2.70, 0.035)):
        scars.append(pock(rnd, x, z, y, r, r * 0.42))
    scars += [pock(rnd, 1.60, 4.44, S0 + 0.38, 0.07, 0.03), pock(rnd, 1.70, 4.34, S0 + 0.38, 0.04, 0.02)]
    bite = slab([(2.34, 4.62), (2.10, 4.70), (2.05, 4.82), (1.93, 4.80), (1.88, 4.95), (1.76, 4.92), (1.70, 5.05), (1.58, 5.04), (1.52, 5.30), (2.34, 5.34)], S0 - 0.3, S0 + 1.0, 0.0,
                paint=HULL)
    cut(face + marks, scars + [bite] + eyes)
    cut(wing, [bite])
    cut(marks, flakes)
    dents = [pock(rnd, -0.98, 4.16, S0 + 0.57, 0.07, 0.03), pock(rnd, -0.88, 4.33, S0 + 0.57, 0.04, 0.02), gouge((0.98, 4.38), (0.62, 4.14), S0 + 0.57, 0.05, 0.03)]
    for x, z, w in ((0.42, 4.75, 0.07), (0.56, 4.75, 0.04), (-0.86, 4.75, 0.06), (1.12, 4.75, 0.05)):  # notches in the brow
        dents.append(convex([(x - w, S0 + 0.95, z - 0.12), (x + w * 1.2, S0 + 0.95, z - 0.12), (x + w * 0.7, S0 + 0.95, z + 0.16), (x - w * 0.5, S0 + 0.95, z + 0.13),
                             (x, S0 + 0.70, z - 0.12), (x + w * 0.2, S0 + 0.74, z + 0.12)], STEEL))
    cut([brow, sill], dents)
    repaint(brow, RUBBER, lambda n, c: n.z < -0.9)
    nicks = [K.ball(1.0, (sx, S0 + d, z), (0, 0, a), scale=(0.08, 0.05, 0.05), sides=6, rings=4, paint=STEEL)
             for sx, d, z, a in ((0.05, 0.93, 3.98, 20), (-0.06, 1.06, 3.02, -30), (0.05, 1.10, 2.38, 0), (-0.04, 1.17, 1.78, 40), (0.03, 1.40, 0.52, 10))]
    cut(keel, nicks)
    for t in scars + [bite] + eyes + flakes + dents + nicks:
        K.drop(t)
    for o in helm + helm_bolts:
        bend(o)
        for v in o.data.vertices:
            v.co.z += 0.10 * min(abs(v.co.x), 1.37)

    # Behind: ribs of steel section, cross beams, the two grips, the eyepiece of the slit.
    def rear(pts, d0, d1, ch=0.02, paint=HULL):
        return slab(pts, d0, d1, ch, fr=tilted(BACK, (0, S0, 0)), paint=paint)

    for x in (0.40, 1.12):
        wing += two(rear(cut_box(x - 0.04, x + 0.04, 1.0, 5.06), -0.01, 0.16, 0.0))
        wing += two(rear(cut_box(x - 0.09, x + 0.09, 0.98, 5.08), 0.155, 0.20, 0.012))
    wing += two(rear(cut_box(1.86, 2.02, 1.05, 4.55), -0.01, 0.13, 0.02))
    for z, w, h in ((1.34, 2.03, 0.10), (2.16, 2.03, 0.085), (3.78, 2.03, 0.085), (5.08, 1.46, 0.085)):
        wing.append(rear(cut_box(-w, w, z - h, z + h), -0.01, 0.245, 0.035, PLATE))
    for x in (0.44, 1.08):
        keel += two(turned([(0.13, 0.0), (0.13, 0.035), (0.09, 0.07), (0.0, 0.07)], (x, 2.0, 2.95), (1 if x < 0.7 else -1, 0, 0), 12, HULL))
    keel += two(rod((0.42, 2.0, 2.95), (1.10, 2.0, 2.95), 0.06, 14, 0.0))
    for x in (0.40, 1.12):  # cheeks that carry the grip
        wing += two(slab([(S0, 2.62), (S0 - 0.17, 2.68), (S0 - 0.30, 2.86), (S0 - 0.30, 3.04), (S0 - 0.17, 3.22), (S0, 3.28)], x - 0.055, x + 0.055, 0.015, 0.015, RIGHT, PLATE))
    wing.append(rear(cut_box(-0.33, 0.33, 4.36, 4.86, 0.06), -0.01, 0.17, 0.03, PLATE))
    wing.append(rear(cut_box(-0.24, 0.24, 4.52, 4.72, 0.04), 0.16, 0.23, 0.02, RUBBER))
    wing += two(rail([(0.26, S0 - 0.17, 4.44), (0.26, S0 - 0.27, 4.46), (0.26, S0 - 0.27, 4.78), (0.26, S0 - 0.17, 4.80)], 0.022))
    # The rams that hold the wings, and flat braces.
    for z in (1.76, 4.36):
        end = (1.80, S0 - (1.80 - FOLD_AT) * LEAN - 0.12, z)
        keel += two(ram((0.50, S0 - 0.12, z), end, 0.066, 0.6, 12, HULL, False))
        keel += two(block((0.10, 0.20, 0.18), (0.50, S0 - 0.09, z), bevel=0.02, paint=PLATE))
        keel += two(block((0.10, 0.20, 0.18), (end[0], end[1] + 0.03, z), bevel=0.02, paint=PLATE))
    wing += two(rear([(1.18, 2.24), (1.30, 2.24), (1.86, 3.56), (1.86, 3.70), (1.76, 3.70), (1.18, 2.38)], -0.01, 0.05, 0.012))
    wing += number("07", (0.0, 1.50), 0.46, 0.0, tilted(BACK, (0, S0, 0)))

    done = [bend(o) for o in face + face_bolts + marks] + helm + helm_bolts + [bend(o, False) for o in wing] + keel
    return K.join(done, "shield all")


# --- The body -----------------------------------------------------------------------------------------------


def chest(y, wt, wm, wb, zt, zs, zl, zb):
    """A cross-section of the chest: all shoulders, narrower below."""
    return y, [(wm, zl), (wm, zs), (wt, zt), (-wt, zt), (-wm, zs), (-wm, zl), (-wb, zb), (wb, zb)]


def make_core():
    half, whole = [], []
    c = (0, 0, REACTOR[2])
    # The chest: a hunched block, the shoulders forward and high, the back falling away.
    whole.append(hull([chest(-0.88, 0.72, 1.06, 0.60, 5.18, 4.84, 3.94, 3.50), chest(-0.15, 0.80, 1.14, 0.66, 5.40, 5.02, 3.92, 3.46),
                       chest(0.50, 0.74, 1.10, 0.60, 5.34, 5.02, 4.24, 3.82), chest(1.00, 0.50, 0.74, 0.42, 5.08, 4.90, 4.54, 4.34)],
                      FRONT, HULL, 0.055, 1, 12.0))
    # The flange the reactor hangs in: a square plate, a round collar, clamps, a hood.
    whole.append(slab([(-0.62, 3.40), (0.62, 3.40), (1.11, 3.86), (1.11, 4.90), (0.70, 5.31), (-0.70, 5.31), (-1.11, 4.90), (-1.11, 3.86)], 0.80, 0.95,
                      0.045, fr=BACK))
    half.append(studs([(0.80, -0.95, 5.02), (0.90, -0.95, 4.92), (1.00, -0.95, 4.80), (1.00, -0.95, 3.94), (0.88, -0.95, 3.80), (0.76, -0.95, 3.69)], 0.042, 0.035,
                      (0, -1, 0)))
    whole.append(turned([(0.71, 0.62), (0.71, 1.10), (0.75, 1.15), (0.84, 1.15), (0.89, 1.10), (0.89, 1.04), (0.93, 1.01), (0.96, 0.95), (0.96, 0.85),
                         (0.80, 0.62)], c, (0, -1, 0), 36, HULL, closed=True))
    whole.append(turned([(0.0, 0.60), (0.73, 0.60), (0.73, 0.68), (0.0, 0.68)], c, (0, -1, 0), 24, RUBBER))
    for a in (52, 122, 152, 208, 238, 308):
        o = K.join([block((0.22, 0.34, 0.15), (0, -1.03, 0.925), bevel=0.028, paint=PLATE), studs([(0, -1.20, 0.925)], 0.045, 0.035, (0, -1, 0))])
        o.data.transform(Matrix.Translation(Vector(c)) @ Matrix.Rotation(math.radians(a), 4, "Y"))
        whole.append(o)
    whole.append(arch([(0.84, 0.98), (0.90, 1.075), (1.22, 1.035), (1.30, 0.965), (1.30, 0.905), (1.17, 0.90), (1.10, 0.94)], (-42, -16, 16, 42), c,
                      PLATE, "Y", 0.016, 20.0))
    # Hinge lugs for the shutters.
    for z in (-0.34, 0.34):
        half.append(block((0.26, 0.22, 0.15), (0.925, -1.0, LID[2] + z), bevel=0.03, paint=HULL))
    half.append(rod((0.95, -1.0, LID[2] - 0.45), (0.95, -1.0, LID[2] + 0.45), 0.045, 10))

    # Shoulder blocks with their sockets.
    half.append(hull([(0.60, K.octa(1.24, 0.90, 0.24, 0.12, 4.92)), (1.09, K.octa(1.14, 1.06, 0.30, 0.15, 4.76)), (1.17, K.octa(1.02, 0.94, 0.28, 0.15, 4.75))],
                     RIGHT, PLATE, 0.03, smooth=30))
    half.append(turned([(0.0, 1.10), (0.47, 1.10), (0.47, 1.17), (0.43, 1.20), (0.33, 1.20), (0.31, 1.13), (0.0, 1.13)], (0, SHOULDER[1], SHOULDER[2]), (1, 0, 0), 24,
                       HULL))
    half.append(rod((1.10, SHOULDER[1], SHOULDER[2]), (1.22, SHOULDER[1], SHOULDER[2]), 0.20, 16, 0.02))
    half.append(studs([(0.86, 0.15 + 0.36 * s, 5.355 - 0.02) for s in (-1, 1)], 0.05, 0.045, (0, 0, 1), dome=True, sides=8))
    # Vents in the flanks.
    half.append(K.vent((0.34, 0.66, 0.10), 5, (1.13, -0.36, 4.12), (0, 90, 0)))
    # Breastplate: two leaves and a keel, belly lames under it.
    half.append(slab([(0.07, 4.40), (0.50, 4.42), (0.70, 4.62), (0.68, 4.94), (0.46, 5.10), (0.07, 5.12)], 0.0, 0.12, 0.035, fr=tilted(FRONT, (0, 1.02, 0), (0, 0, -9))))
    whole.append(block((0.15, 0.26, 0.80), (0, 1.03, 4.74), bevel=0.03, paint=HULL))
    half.append(slab([(-0.23, -0.20), (0.20, -0.24), (0.24, 0.10), (0.14, 0.24), (-0.23, 0.26)], 0.0, 0.07, 0.025, fr=tilted(FRONT, (0.93, 0.74, 4.66), (0, 0, -54))))
    for i in range(3):
        w = 0.50 - 0.02 * i
        whole.append(slab(cut_box(-w, w, -0.155, 0.155, 0.05, "ab"), -0.05, 0.06 - 0.012 * i, 0.025, fr=tilted(FRONT, (0, 0.90 - 0.215 * i, 4.27 - 0.215 * i), (-45, 0, 0)),
                          paint=PLATE))
    # On top: the gorget round the head, a hatch, the exhausts, the mortar's cradle.
    whole.append(shell([(-0.50, 1.02), (-0.57, 0.62), (-0.40, 0.33), (0.40, 0.33), (0.57, 0.62), (0.50, 1.02)][::-1],
                       [(4.98, 5.26), (5.02, 5.42), (5.12, 5.50), (5.12, 5.50), (5.02, 5.42), (4.98, 5.26)], 0.075, PLATE, 0.015))
    whole.append(turned([(0.0, 5.0), (0.34, 5.0), (0.34, 5.14), (0.27, 5.18), (0.27, 5.24), (0.0, 5.24)], (0, HEAD[1], 0), (0, 0, 1), 16, RUBBER))
    whole.append(turned([(0.30, 0.0), (0.30, 0.05), (0.27, 0.075), (0.0, 0.075)], (0.06, -0.28, 5.375), (0, -0.29, 0.957), 14, PLATE))
    whole.append(rail([(-0.05, -0.30, 5.45), (-0.05, -0.32, 5.52), (0.17, -0.32, 5.52), (0.17, -0.30, 5.45)], 0.018))
    for x in (0.58, 0.84):
        a, b = Vector((x, -0.40, 4.98)), Vector((x, -0.58, 5.60))
        whole.append(aim(K.lathe([(0.085, 0.0), (0.085, 0.30), (0.118, 0.32), (0.118, 0.60), (0.108, 0.625), (0.09, 0.625), (0.08, 0.44), (0, 0.44)], 12, paint=HULL), a, b))
        whole.append(aim(K.lathe([(0.122, 0.40), (0.135, 0.41), (0.135, 0.45), (0.122, 0.46)], 12, paint=STEEL, closed=True), a, b))
    whole.append(block((0.50, 0.24, 0.18), (0.71, -0.43, 5.10), (16, 0, 0), 0.03, paint=PLATE))
    mx, my, mz = MORTAR
    for x in (-0.33, 0.33):
        whole.append(slab([(-0.30, 5.02), (0.28, 5.02), (0.15, mz + 0.09), (0.06, mz + 0.15), (-0.06, mz + 0.15), (-0.15, mz + 0.09)], x - 0.045, x + 0.045, 0.015, 0.015,
                          tilted(RIGHT, (mx, my, 0)), PLATE))
    whole.append(rod((mx - 0.44, my, mz), (mx + 0.44, my, mz), 0.06, 12))
    whole.append(block((0.80, 0.66, 0.16), (mx + 0.02, my, 5.04), bevel=0.03, paint=HULL))

    # Waist, pelvis, hips.
    whole.append(turned([(0.0, 3.52), (0.58, 3.52), (0.64, 3.57), (0.58, 3.62), (0.64, 3.67), (0.58, 3.72), (0.64, 3.77), (0.58, 3.82), (0.0, 3.82)],
                        (0, 0.06, 0), (0, 0, 1), 18, RUBBER))
    whole.append(hull([(3.04, K.octa(0.74, 0.70, 0.16, 0, -0.05)), (3.24, K.octa(1.04, 1.08, 0.24, 0, -0.05)), (3.60, K.octa(1.12, 1.16, 0.24, 0, -0.03))], UP, HULL,
                      0.04))
    half.append(turned([(0.0, 0.40), (0.38, 0.40), (0.43, 0.46), (0.43, 0.55), (0.37, 0.60), (0.0, 0.60)], (0, HIP[1], HIP[2]), (1, 0, 0), 20, PLATE))
    half.append(rod((0.55, HIP[1], HIP[2]), (0.72, HIP[1], HIP[2]), 0.18, 14, 0.02))
    whole.append(slab([(-0.22, 2.78), (0.22, 2.78), (0.36, 3.06), (0.36, 3.58), (-0.36, 3.58), (-0.36, 3.06)], 0, 0.12, 0.04, fr=tilted(FRONT, (0, 0.52, 0)), paint=PLATE))
    whole.append(slab([(-0.24, 2.96), (0.24, 2.96), (0.37, 3.14), (0.37, 3.48), (-0.37, 3.48), (-0.37, 3.14)], 0, 0.11, 0.035, fr=tilted(BACK, (0, -0.60, 0)), paint=PLATE))
    whole += number("07", (0.0, 3.13), 0.25, 0.11, tilted(BACK, (0, -0.60, 0)))
    # A tow hook under the tail: something for a rope.
    whole.append(slab([(-0.60, 3.10), (-0.60, 2.92), (-0.72, 2.80), (-0.88, 2.80), (-0.98, 2.90), (-0.98, 3.04), (-0.90, 3.04), (-0.88, 2.95), (-0.82, 2.90), (-0.75, 2.92),
                       (-0.72, 3.00), (-0.72, 3.10)], -0.05, 0.05, 0.018, 0.018, RIGHT, STEEL))
    # Hoses from the reactor down to the hips.
    half.append(K.pipe([(0.50, -0.93, 3.56), (0.60, -1.03, 3.36), (0.55, -0.86, 3.14), (0.40, -0.52, 3.16)], 0.058, 8, bend=5))
    half.append(aim(K.cyl(0.078, 0.09, bevel=0.012, seg=1, sides=10, paint=STEEL), (0.505, -0.945, 3.535), (0.53, -1.0, 3.42)))
    r = K.join(half, "half")
    return K.join([r, K.mirror(r)] + whole, "core all")


def make_reactor():
    """The weak spot: a glowing drum in a dark cage. Built along +Z, then laid to face backwards."""
    obs = [K.lathe([(0.585, -0.24), (0.585, 0.30), (0.12, 0.30)], 36, paint=GLOW, glow=1.0)]
    obs.append(K.lathe([(0.0, -0.28), (0.675, -0.28), (0.675, -0.10), (0.60, -0.08), (0.0, -0.08)], 36, paint=HULL))
    obs.append(K.lathe([(0.50, 0.28), (0.53, 0.44), (0.635, 0.44), (0.68, 0.395), (0.68, 0.32), (0.60, 0.28)], 36, paint=PLATE, closed=True))
    obs.append(around(block((0.105, 0.11, 0.44), (0, 0.622, 0.10), bevel=0.02, paint=HULL), 18, 10))
    # Cage bars: wide at the rim, narrow at the hub, standing well off the light.
    fr = frame((1, 0, 0), (0, 0, 1), (0, 1, 0))
    bar = hull([(0.12, [(-0.026, 0.27), (0.026, 0.27), (0.020, 0.42), (-0.020, 0.42)]), (0.545, [(-0.052, 0.27), (0.052, 0.27), (0.038, 0.40), (-0.038, 0.40)])], fr, HULL, 0.012)
    obs.append(around(K.join([bar, studs([(0, 0.46, 0.40)], 0.022, 0.018, (0, 0, 1))]), 8, 22.5))
    obs.append(K.lathe([(0.335, 0.315), (0.335, 0.375), (0.372, 0.375), (0.372, 0.315)], 36, paint=HULL, closed=True))
    obs.append(K.lathe([(0.15, 0.24), (0.15, 0.425), (0.125, 0.465), (0.085, 0.465), (0.085, 0.495), (0.0, 0.495)], 16, paint=HULL))
    obs.append(K.cyl(0.062, 0.05, (0, 0, 0.51), sides=6, bevel=0.012, seg=1, paint=STEEL))
    obs.append(studs([(0.585 * math.cos(math.radians(a)), 0.585 * math.sin(math.radians(a)), 0.44) for a in range(0, 360, 30)], 0.03, 0.024, (0, 0, 1)))
    for s in (-1, 1):  # handles to pull it out by
        obs.append(rail([(-0.10, s * 0.585, 0.43), (-0.10, s * 0.60, 0.52), (0.10, s * 0.60, 0.52), (0.10, s * 0.585, 0.43)], 0.022))
    return K.move(K.join(obs, "reactor all"), REACTOR, (90, 0, 0))


def make_lid():
    """The right shutter, closed over the outer third of the drum: an oven door on two strap hinges."""
    z = LID[2]
    path = [(1.02, -1.08), (0.975, -1.36), (0.76, -1.58), (0.25, -1.63)]
    door = shell(path, [(z - 0.36, z + 0.36), (z - 0.46, z + 0.46), (z - 0.56, z + 0.56), (z - 0.56, z + 0.56)], -0.09, PLATE, 0.022)
    slots = [block((0.25, 0.5, 0.062), (0.462, -1.58, z + dz), bevel=0.0, paint=HULL) for dz in (-0.15, 0.0, 0.15)]
    cut([door], slots)
    for t in slots:
        K.drop(t)
    obs = [door, block((0.08, 0.13, 1.08), (0.268, -1.60, z), bevel=0.022, paint=HULL), block((0.03, 0.02, 0.92), (0.268, -1.672, z), bevel=0.0, paint=ACCENT)]
    for dz in (-0.32, 0.32):
        strap = [(1.045, -1.02), (1.02, -1.375), (0.785, -1.63), (0.40, -1.668)]
        obs.append(shell(strap, [(z + dz - 0.065, z + dz + 0.065)] * 3 + [(z + dz - 0.045, z + dz + 0.045)], -0.05, HULL, 0.012))
        obs.append(studs([(0.50, -1.66, z + dz), (0.68, -1.642, z + dz)], 0.03, 0.026, (0.06, -1, 0)))
        obs.append(rod((0.95, -1.0, z + dz * 0.42 - 0.095), (0.95, -1.0, z + dz * 0.42 + 0.095), 0.082, 12, 0.015, HULL))
    obs.append(block((0.10, 0.14, 0.44), (1.0, -1.05, z), bevel=0.02, paint=HULL))
    return K.join(obs, "lid all")


def make_head():
    """Small, low and armoured: a visor with pivots, like a helmet's."""
    fr = tilted(FRONT, (0, HEAD[1], HEAD[2]))
    obs = [hull([(-0.38, K.octa(0.52, 0.30, 0.10, 0, 0.0)), (-0.10, K.octa(0.74, 0.42, 0.13, 0, 0.0)), (0.24, K.octa(0.66, 0.32, 0.10, 0, -0.02))], fr, HULL, 0.025, smooth=30)]
    obs.append(slab(cut_box(-0.30, 0.30, -0.055, 0.045), 0.10, 0.285, 0.0, fr=fr, paint=RUBBER))  # the slit
    # Brow, chin, the steel lips of the slit.
    obs.append(hull([(-0.36, [(-0.27, 0.13), (0.27, 0.13), (0.20, 0.24), (-0.20, 0.24)]), (-0.05, [(-0.39, 0.09), (0.39, 0.09), (0.27, 0.27), (-0.27, 0.27)]),
                     (0.40, [(-0.36, 0.035), (0.36, 0.035), (0.30, 0.12), (-0.30, 0.12)])], fr, PLATE, 0.015, smooth=30))
    obs.append(hull([(0.06, [(-0.39, -0.21), (0.39, -0.21), (0.39, -0.065), (-0.39, -0.065)]), (0.38, [(-0.24, -0.19), (0.24, -0.19), (0.31, -0.07), (-0.31, -0.07)])], fr, PLATE,
                    0.015, smooth=30))
    obs.append(slab(cut_box(-0.315, 0.315, -0.07, -0.05), 0.20, 0.385, 0.006, fr=fr, paint=STEEL))
    obs.append(block((0.07, 0.62, 0.07), (0, HEAD[1] - 0.04, HEAD[2] + 0.255), (-9, 0, 0), 0.015, paint=HULL))
    for s in (-1, 1):
        obs.append(turned([(0.115, 0.0), (0.115, 0.05), (0.09, 0.07), (0.0, 0.07)], (s * 0.355, HEAD[1] - 0.06, HEAD[2] - 0.01), (s, 0, 0), 12, PLATE))
        obs.append(studs([(s * 0.42, HEAD[1] - 0.06, HEAD[2] - 0.01)], 0.045, 0.03, (s, 0, 0)))
    return K.join(obs, "head all")


# --- The limbs, right side ----------------------------------------------------------------------------------


def bolt_ring(at, to, r, n, size=0.034, h=0.028, start=0.0):
    """Bolt heads in a circle on a face that looks along x."""
    s = to[0]
    return studs([(at[0], at[1] + r * math.cos(math.radians(start + 360 * i / n)), at[2] + r * math.sin(math.radians(start + 360 * i / n))) for i in range(n)],
                 size, h, (s, 0, 0))


def make_upperarm():
    x, y, z = SHOULDER
    up, side = tilted(UP, SHOULDER), tilted(RIGHT, SHOULDER)
    obs = [turned([(0.0, -0.13), (0.43, -0.13), (0.46, -0.10), (0.46, 0.22), (0.43, 0.25), (0.31, 0.25), (0.29, 0.21), (0.15, 0.21), (0.13, 0.29), (0.0, 0.29)],
                  SHOULDER, (1, 0, 0), 22, HULL), bolt_ring((x + 0.25, y, z), (1, 0, 0), 0.37, 10)]
    obs.append(hull([(-1.02, K.octa(0.46, 0.50, 0.12, 0.03, 0)), (-0.62, K.octa(0.56, 0.68, 0.16, 0.03, 0)), (-0.14, K.octa(0.46, 0.68, 0.15, 0.04, 0))], up, HULL, 0.03,
                    smooth=30))
    # The guard over the shoulder. The arm swings some 45 degrees forward to hold the shield, so the guard leads it.
    obs.append(arch([(-0.14, 0.60), (-0.14, 0.755), (-0.10, 0.79), (0.37, 0.79), (0.53, 0.65), (0.53, 0.33), (0.435, 0.33), (0.435, 0.57), (0.32, 0.66)],
                    (-22.5, 22.5, 67.5, 112.5), SHOULDER, PLATE, "X", 0.024, 20.0))
    obs.append(arch([(-0.12, 0.54), (-0.12, 0.665), (0.31, 0.665), (0.45, 0.55), (0.45, 0.36), (0.375, 0.36), (0.375, 0.51), (0.28, 0.58)], (-80, -19), SHOULDER, HULL, "X",
                    0.018, 20.0))
    for b in (0, 45, 90):
        s, c = math.sin(math.radians(b)), math.cos(math.radians(b))
        obs.append(studs([(x + 0.28, y + 0.73 * s + t * c * 0.19, z + 0.73 * c - t * s * 0.19) for t in (-1, 1)], 0.042, 0.035, (0, s, c), dome=True, sides=8))
    # Arm plate on the outside, the ram behind.
    obs.append(slab([(-0.24, -1.00), (0.24, -1.00), (0.31, -0.66), (0.24, -0.50), (-0.24, -0.50), (-0.31, -0.66)], 0.29, 0.39, 0.035, fr=side))
    obs.append(ram((x + 0.03, y - 0.44, z - 0.20), (x + 0.03, y - 0.33, z - 1.05), 0.098))
    obs.append(block((0.20, 0.22, 0.20), (x + 0.03, y - 0.34, z - 0.20), bevel=0.03))
    obs.append(block((0.20, 0.18, 0.18), (x + 0.03, y - 0.25, z - 1.04), bevel=0.03))
    # Elbow fork and pin.
    for s in (-1, 1):
        obs.append(slab([(-0.23, -0.90), (0.23, -0.90), (0.30, -1.10), (0.23, -1.37), (-0.21, -1.37), (-0.30, -1.12)], 0.03 + s * 0.245 - 0.05, 0.03 + s * 0.245 + 0.05,
                        0.028, 0.028, side, PLATE))
    obs.append(rod((x - 0.31, y, ELBOW[2]), (x + 0.37, y, ELBOW[2]), 0.125, 14, 0.018))
    obs.append(studs([(x + 0.37, y, ELBOW[2])], 0.075, 0.035, (1, 0, 0), paint=HULL))
    return K.join(obs, "upperarm all")


def make_forearm():
    x, y, z = ELBOW
    up, side = tilted(UP, ELBOW), tilted(RIGHT, ELBOW)
    obs = [K.cyl(0.25, 0.36, (x + 0.03, y, z), (0, 90, 0), sides=20, bevel=0.025, seg=1, paint=HULL)]
    obs.append(hull([(-1.20, K.octa(0.42, 0.44, 0.11, 0.01, 0)), (-0.80, K.octa(0.58, 0.66, 0.16, 0.01, 0)), (-0.38, K.octa(0.58, 0.68, 0.16, 0.02, 0)),
                     (-0.08, K.octa(0.32, 0.44, 0.10, 0.03, 0))], up, HULL, 0.03, smooth=30))
    obs.append(wrap3([(-1.12, 0.12, 0.11, 0.17, 0.33), (-0.80, 0.19, 0.14, 0.22, 0.43), (-0.40, 0.19, 0.14, 0.22, 0.445), (-0.20, 0.12, 0.11, 0.18, 0.37)], 0.09, PLATE, ELBOW))
    obs.append(slab([(-0.18, -1.12), (0.12, -1.12), (0.17, -0.80), (0.16, -0.38), (0.06, -0.27), (-0.16, -0.27), (-0.31, -0.44), (-0.31, -0.80)], 0.31, 0.40, 0.035, fr=side))
    obs.append(arch([(-0.13, 0.27), (-0.13, 0.35), (-0.09, 0.38), (0.15, 0.38), (0.19, 0.35), (0.19, 0.27)], (-142, -100, -58), ELBOW, PLATE, "X", 0.014, 20.0))
    obs.append(ram((x, y - 0.41, z - 0.36), (x, y - 0.27, z - 1.15), 0.085))
    obs.append(block((0.18, 0.16, 0.18), (x, y - 0.33, z - 0.37), bevel=0.028))
    # Wrist: a rubber boot and a steel ring.
    obs.append(turned([(0.0, 1.17), (0.21, 1.17), (0.235, 1.195), (0.21, 1.22), (0.235, 1.245), (0.21, 1.27), (0.0, 1.27)], ELBOW, (0, 0, -1), 14, RUBBER))
    obs.append(turned([(0.0, 1.27), (0.23, 1.27), (0.25, 1.29), (0.25, 1.34), (0.22, 1.37), (0.0, 1.37)], ELBOW, (0, 0, -1), 14, STEEL))
    # The clamp: two fingers in front, a thumb behind, closed round a bar 0.25 below the wrist.
    obs.append(block((0.54, 0.52, 0.17), (x, y, z - 1.435), bevel=0.04, paint=PLATE, smooth=30))
    hook = [(0.27, -1.47), (0.285, -1.63), (0.19, -1.79), (0.04, -1.84), (-0.05, -1.78), (-0.03, -1.71), (0.055, -1.70), (0.09, -1.63), (0.09, -1.47)]
    for dx in (-0.175, 0.175):
        obs.append(slab(hook, dx - 0.08, dx + 0.08, 0.025, 0.025, side, HULL))
        obs.append(rod((x + dx - 0.10, y + 0.185, z - 1.50), (x + dx + 0.10, y + 0.185, z - 1.50), 0.045, 8))
    obs.append(slab([(-p, q) for p, q in hook], -0.085, 0.085, 0.025, 0.025, side, HULL))
    obs.append(rod((x - 0.12, y - 0.185, z - 1.50), (x + 0.12, y - 0.185, z - 1.50), 0.045, 8))
    return K.join(obs, "forearm all")


def make_thigh():
    x, y, z = HIP
    up, side = tilted(UP, HIP), tilted(RIGHT, HIP)
    obs = [turned([(0.0, -0.19), (0.39, -0.19), (0.42, -0.16), (0.42, 0.25), (0.39, 0.28), (0.28, 0.28), (0.26, 0.24), (0.14, 0.24), (0.12, 0.31), (0.0, 0.31)], HIP, (1, 0, 0),
                  22, HULL), bolt_ring((x + 0.28, y, z), (1, 0, 0), 0.335, 10)]
    obs.append(hull([(-1.28, K.octa(0.50, 0.52, 0.13)), (-0.82, K.octa(0.66, 0.78, 0.19, 0, -0.02)), (-0.38, K.octa(0.68, 0.84, 0.19, 0, -0.01)),
                     (-0.06, K.octa(0.42, 0.60, 0.13))], up, HULL, 0.035, smooth=30))
    obs.append(wrap3([(-1.12, 0.24, 0.13, 0.27, 0.43), (-0.86, 0.29, 0.15, 0.33, 0.53), (-0.44, 0.29, 0.15, 0.33, 0.55), (-0.16, 0.20, 0.12, 0.25, 0.47)], 0.12, PLATE, HIP, 0.028))
    obs.append(slab([(-0.28, -1.00), (0.06, -1.00), (0.10, -0.86), (0.10, -0.46), (0.00, -0.34), (-0.26, -0.34), (-0.38, -0.48), (-0.38, -0.86)], 0.355, 0.44, 0.032, fr=side))
    # The big ram behind, between two brackets.
    obs.append(ram((x, y - 0.56, z - 0.14), (x, y - 0.43, z - 1.09), 0.135, 0.58, 18))
    obs.append(block((0.30, 0.34, 0.24), (x, y - 0.42, z - 0.13), bevel=0.04))
    obs.append(block((0.28, 0.26, 0.20), (x, y - 0.31, z - 1.09), bevel=0.035))
    obs.append(K.pipe([(x + 0.20, y - 0.30, z - 0.18), (x + 0.26, y - 0.50, z - 0.36), (x + 0.24, y - 0.50, z - 0.70), (x + 0.16, y - 0.36, z - 0.98)], 0.036, 7, bend=4))
    # Knee fork and pin.
    for s in (-1, 1):
        obs.append(slab([(-0.25, -1.06), (0.26, -1.06), (0.34, -1.32), (0.26, -1.74), (-0.20, -1.74), (-0.34, -1.42)], s * 0.325 - 0.055, s * 0.325 + 0.055, 0.03, 0.03, side,
                        PLATE))
    obs.append(rod((x - 0.42, y, KNEE[2]), (x + 0.42, y, KNEE[2]), 0.15, 14, 0.02))
    obs.append(studs([(x + 0.42, y, KNEE[2])], 0.09, 0.04, (1, 0, 0), paint=HULL))
    return K.join(obs, "thigh all")


def make_shin():
    x, y, z = KNEE
    up, side = tilted(UP, KNEE), tilted(RIGHT, KNEE)
    obs = [K.cyl(0.27, 0.52, KNEE, (0, 90, 0), sides=22, bevel=0.025, seg=1, paint=HULL)]
    # The weak spot behind the knee: a band of light in the same dark cage as the reactor.
    glow = arch([(-0.13, 0.20), (-0.13, 0.29), (0.13, 0.29), (0.13, 0.20)], range(-165, 0, 15), KNEE, GLOW, glow=1.0)
    obs.append(glow)
    for s in (-1, 1):
        a, b = sorted((s * 0.13, s * 0.20))
        obs.append(arch([(a, 0.24), (a, 0.315), (a + 0.02, 0.335), (b - 0.02, 0.335), (b, 0.315), (b, 0.24)], range(-172, 6, 16), KNEE, HULL))
    for a in (-125, -90, -55):
        o = block((0.27, 0.042, 0.05), (0, 0, 0.30), bevel=0.01, paint=HULL)
        o.data.transform(Matrix.Translation(Vector(KNEE)) @ Matrix.Rotation(math.radians(-a), 4, "X"))
        obs.append(o)
    obs.append(hull([(-1.38, K.octa(0.42, 0.46, 0.11)), (-1.00, K.octa(0.58, 0.68, 0.16, 0, -0.02)), (-0.52, K.octa(0.64, 0.82, 0.19, 0, -0.06)), (-0.20, K.octa(0.46, 0.54, 0.13))],
                    up, HULL, 0.035, smooth=30))
    # The greave: from over the knee down to a flared boot.
    obs.append(wrap3([(-1.27, 0.32, 0.15, 0.32, 0.50), (-1.05, 0.32, 0.16, 0.34, 0.54), (-0.58, 0.28, 0.15, 0.31, 0.52), (-0.16, 0.29, 0.15, 0.29, 0.55), (0.20, 0.20, 0.12, 0.22, 0.47)],
                     0.13, PLATE, KNEE, 0.028))
    obs.append(slab([(-0.15, -0.16), (0.15, -0.16), (0.23, 0.02), (0.14, 0.20), (-0.14, 0.20), (-0.23, 0.02)], 0.0, 0.085, 0.035, fr=tilted(FRONT, (x, y + 0.525, z), (-11, 0, 0)),
                    paint=HULL))
    obs.append(studs([(x, y + 0.60, z + 0.0)], 0.06, 0.05, (0, 1, 0.19), dome=True, sides=8))
    for dz in (-0.52, -0.80):
        obs.append(rail([(x - 0.14, y + 0.50, z + dz), (x - 0.14, y + 0.59, z + dz), (x + 0.14, y + 0.59, z + dz), (x + 0.14, y + 0.50, z + dz)], 0.021))
    # Calf plates, twin rams down to the ankle.
    for s in (-1, 1):
        a, b = sorted((s * 0.33, s * 0.40))
        pl = [(-0.44, -0.90), (-0.02, -1.12), (0.06, -0.66), (-0.08, -0.36), (-0.36, -0.34), (-0.50, -0.50)]
        obs.append(slab(pl, a, b, 0.0 if s < 0 else 0.028, 0.028 if s < 0 else 0.0, side, PLATE))
        obs.append(ram((x + s * 0.155, y - 0.50, z - 0.52), (x + s * 0.155, y - 0.30, z - 1.45), 0.082, 0.55, 12))
    obs.append(block((0.50, 0.22, 0.18), (x, y - 0.42, z - 0.52), bevel=0.035))
    obs.append(block((0.42, 0.20, 0.16), (x, y - 0.21, z - 1.42), bevel=0.03))
    # Ankle fork and pin.
    for s in (-1, 1):
        obs.append(slab([(-0.19, -1.18), (0.20, -1.18), (0.26, -1.50), (0.18, -1.76), (-0.18, -1.76), (-0.26, -1.50)], s * 0.255 - 0.045, s * 0.255 + 0.045, 0.025, 0.025, side, PLATE))
    obs.append(rod((x - 0.34, y, ANKLE[2]), (x + 0.34, y, ANKLE[2]), 0.115, 12, 0.016))
    return K.join(obs, "shin all")


def make_foot():
    x, y, z = ANKLE
    side = tilted(RIGHT, ANKLE)
    obs = [K.cyl(0.215, 0.40, ANKLE, (0, 90, 0), sides=18, bevel=0.022, seg=1, paint=HULL)]
    obs.append(slab([(-0.52, -0.30), (0.60, -0.30), (0.60, -0.10), (0.32, 0.06), (-0.22, 0.08), (-0.50, -0.04)], -0.40, 0.40, 0.05, 0.05, side, HULL))
    # Skirts, instep.
    skirt = [(-0.48, -0.28), (0.54, -0.28), (0.50, -0.06), (0.22, 0.10), (-0.24, 0.12), (-0.46, 0.0)]
    obs.append(slab(skirt, 0.40, 0.52, 0.04, 0.0, side, PLATE))
    obs.append(slab(skirt, -0.52, -0.40, 0.0, 0.04, side, PLATE))
    obs.append(hull([(0.24, [(-0.30, -0.1), (0.30, -0.1), (0.30, 0.13), (-0.30, 0.13)]), (0.62, [(-0.36, -0.1), (0.36, -0.1), (0.36, 0.03), (-0.36, 0.03)])], tilted(FRONT, ANKLE), PLATE,
                    0.03, smooth=30))
    # Two toes with knuckles, each with two claws that bite into the street.
    for s in (-1, 1):
        fr = tilted(RIGHT, (x + s * 0.275, y, z), (0, 0, -s * 4))
        obs.append(slab([(0.52, -0.335), (0.98, -0.335), (1.05, -0.22), (0.94, -0.06), (0.66, 0.05), (0.52, 0.04)], -0.245, 0.245, 0.05, 0.05, fr, PLATE))
        for t in (-0.125, 0.125):
            obs.append(slab([(0.88, -0.32), (0.90, -0.11), (1.03, -0.10), (1.13, -0.19), (1.17, -0.37), (1.08, -0.33)], t - 0.075, t + 0.075, 0.028, 0.028, fr, STEEL))
    obs.append(rod((x - 0.54, y + 0.56, z - 0.12), (x + 0.54, y + 0.56, z - 0.12), 0.15, 14, 0.025, HULL))
    # Heel and spur.
    obs.append(slab([(-0.44, -0.335), (-0.44, 0.03), (-0.58, -0.02), (-0.68, -0.18), (-0.66, -0.335)], -0.30, 0.30, 0.05, 0.05, side, PLATE))
    obs.append(slab([(-0.58, -0.31), (-0.60, -0.09), (-0.70, -0.12), (-0.78, -0.24), (-0.80, -0.37), (-0.72, -0.335)], -0.13, 0.13, 0.03, 0.03, side, STEEL))
    # Cleats under it: the player sees them when it steps over.
    for dy in (-0.36, 0.0, 0.36):
        obs.append(block((0.86, 0.16, 0.10), (x, y + dy, 0.048), bevel=0.02, paint=RUBBER))
    return K.join(obs, "foot all")


def make_mortar():
    """A short fat tube on trunnions, a shell drum on its inner side."""
    obs = [turned([(0.0, -0.42), (0.15, -0.42), (0.17, -0.39), (0.22, -0.36), (0.265, -0.22), (0.265, 0.10), (0.225, 0.15), (0.225, 0.42), (0.275, 0.45), (0.275, 0.66), (0.25, 0.70),
                   (0.195, 0.70), (0.18, 0.30), (0.0, 0.30)], MORTAR, (0, 1, 0), 20, HULL)]
    mx, my, mz = MORTAR
    jacket = around(block((0.115, 0.06, 0.24), (0, 0.235, 0.285), bevel=0.012, paint=PLATE), 8, 0)
    obs.append(aim(jacket, MORTAR, (mx, my + 1, mz)))
    obs.append(turned([(0.262, 0.52), (0.285, 0.53), (0.285, 0.60), (0.262, 0.61)], MORTAR, (0, 1, 0), 20, STEEL, closed=True))
    obs.append(K.cyl(0.125, 0.60, MORTAR, (0, 90, 0), sides=14, bevel=0.015, seg=1, paint=PLATE))
    obs.append(turned([(0.0, 0.10), (0.19, 0.10), (0.22, 0.13), (0.22, 0.24), (0.19, 0.27), (0.0, 0.27)], (mx, my - 0.17, mz + 0.16), (1, 0, 0), 14, PLATE))
    obs.append(rail([(mx - 0.09, my - 0.40, mz + 0.06), (mx - 0.09, my - 0.48, mz + 0.08), (mx + 0.09, my - 0.48, mz + 0.08), (mx + 0.09, my - 0.40, mz + 0.06)], 0.02))
    return K.join(obs, "mortar all")


# --- All of it ----------------------------------------------------------------------------------------------


def pair(name, ob, at):
    """A right-hand piece and its mirror image."""
    left = K.mirror(ob)
    K.part(name + "_r", ob, at)
    K.part(name + "_l", left, (-at[0], at[1], at[2]))


def build():
    K.reset()
    K.part("core", hidden(make_core()), PELVIS)
    K.part("reactor", hidden(make_reactor()), REACTOR)
    pair("lid", hidden(make_lid()), LID)
    K.part("head", hidden(make_head()), HEAD)
    pair("upperarm", hidden(make_upperarm()), SHOULDER)
    pair("forearm", hidden(make_forearm()), ELBOW)
    pair("thigh", hidden(make_thigh()), HIP)
    pair("shin", hidden(make_shin()), KNEE)
    pair("foot", hidden(make_foot()), ANKLE)
    K.part("shield", hidden(make_shield()), SHIELD)
    K.part("mortar", hidden(make_mortar()), MORTAR)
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
