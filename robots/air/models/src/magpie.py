"""The Magpie: a mechanical bird, 7 m across, that steals rubble. Black, with off-white wings, shoulders and belly.

Every piece has its origin at its hinge. Weak spots (the only glow): the collar round each shoulder, and the cell
in the chest that shows when the belly doors open.
"""
import json
import math
import os
import struct
import sys

import kit
from kit import *

SHOULDER = (0.44, 0.20, 0.24)
WRIST = (1.92, 0.36, 0.27)
NECK = (0.0, 1.00, 0.22)
JAW = (0.0, 1.50, 0.115)
TAIL = (0.0, -0.98, 0.10)
HIP = (0.25, -0.16, -0.30)
ANKLE = (0.29, -0.30, -0.70)
FOOT = (0.30, -0.10, -1.06)
DOOR = (0.205, 0.20, -0.42)


def horn(points, r0, r1, sides=7, paint=STEEL, flat=1.0, name="horn"):
    """A curved, tapering spike through points: claws and small spurs. `flat` squeezes it sideways."""
    import bmesh
    from mathutils import Vector
    pts = [Vector(p) for p in points]
    ext = [pts[0] * 2 - pts[1]] + pts + [pts[-1] * 2 - pts[-2]]
    path = []
    for i in range(1, len(ext) - 2):
        p0, p1, p2, p3 = ext[i - 1:i + 3]
        for k in range(4):
            t = k / 4
            path.append(0.5 * ((2 * p1) + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t
                               + (3 * p1 - p0 - 3 * p2 + p3) * t * t * t))
    path.append(pts[-1])
    bm = bmesh.new()
    rings = []
    n = len(path)
    for i, p in enumerate(path):
        d = (path[min(i + 1, n - 1)] - path[max(i - 1, 0)]).normalized()
        s = d.cross(Vector((0, 0, 1)))
        if s.length < 0.05:
            s = d.cross(Vector((0, 1, 0)))
        s.normalize()
        u = s.cross(d).normalized()
        r = r0 + (r1 - r0) * (i / (n - 1)) ** 1.15
        rings.append([bm.verts.new(p + s * (math.cos(2 * math.pi * k / sides) * r * flat)
                                   + u * (math.sin(2 * math.pi * k / sides) * r)) for k in range(sides)])
    for a, b in zip(rings, rings[1:]):
        for i in range(sides):
            j = (i + 1) % sides
            bm.faces.new((a[i], a[j], b[j], b[i]))
    bm.faces.new(rings[0][::-1])
    bm.faces.new(rings[-1])
    return kit._emit(bm, name, paint, 0.0, 0.0, 50)


def feather(length, w0, w1, thick=0.036, paint=HULL, tip=None, tip_at=0.7, rib=True, step=0.0, bevel=0.011):
    """A blade of a feather along +Y from its root, `thick` metres thick: a plate, a darker tip plate and a steel quill."""
    def outline(a, b):
        def w(t):
            return w0 + (w1 - w0) * min(1.0, t / 0.45) if t < 0.45 else w1
        pts = []
        lo, hi = a * length, b * length
        if b >= 0.999:
            pts = [(-w(a) / 2, lo), (w(a) / 2, lo), (w1 / 2, length * max(a, 0.62)), (w1 * 0.47, length * 0.88),
                   (w1 * 0.16, length), (-w1 * 0.20, length * (0.985 - step)), (-w1 / 2, length * (0.84 - step))]
            if a < 0.45:
                pts.insert(2, (w1 / 2, length * 0.45))
                pts.append((-w1 / 2, length * 0.45))
        else:
            pts = [(-w(a) / 2, lo), (w(a) / 2, lo), (w1 / 2, length * 0.45), (w1 / 2, hi), (-w1 / 2, hi - w1 * 0.35),
                   (-w1 / 2, length * 0.45)]
        return pts
    obs = []
    if tip is None:
        obs.append(plate(outline(0, 1.0), thick, (0, 0, -thick / 2), bevel=bevel, seg=1, paint=paint))
    else:
        obs.append(plate(outline(0, tip_at), thick, (0, 0, -thick / 2), bevel=bevel, seg=1, paint=paint))
        obs.append(plate(outline(tip_at - 0.10, 1.0), thick * 1.5, (0, 0, -thick * 0.75), bevel=bevel, seg=1, paint=tip))
    if rib:
        obs.append(box((0.034, length * 0.80, thick + 0.034), (0, length * 0.42, 0.0), bevel=0.008, seg=1,
                       taper=(0.6, 1.0), paint=STEEL))
    return join(obs, "feather")


def under(w, h, cut, cz, e, top):
    """The lower half of `kit.octa`, `e` metres outside it. `top` > 0: how far up the side it reaches;
    below 0: how far down the slanted face it starts (share of that face)."""
    x, z, k = w / 2, h / 2, 0.7071 * e
    if top >= 0:
        a, b = (x + e, -z + cut + top), (x + e, -z + cut - 0.41 * e)
    else:
        a = (x - cut * -top + k, -z + cut * (1 + top) - k)
        f = -top + (1 + top) * 0.5
        b = (x - cut * f + k, -z + cut * (1 - f) - k)
    c = (x - cut + 0.41 * e, -z - e)
    return [(px, pz + cz) for px, pz in (a, b, c, (-c[0], c[1]), (-b[0], b[1]), (-a[0], a[1]))]


def build(preview_only=False):
    reset()

    # --- Body ---------------------------------------------------------------------------------------------
    hull = loft([
        (-1.02, octa(0.24, 0.20, 0.06, 0, 0.11)),
        (-0.66, octa(0.46, 0.40, 0.12, 0, 0.09)),
        (-0.18, octa(0.74, 0.66, 0.20, 0, 0.03)),
        (0.30, octa(0.88, 0.84, 0.24, 0, 0.00)),
        (0.68, octa(0.76, 0.76, 0.22, 0, 0.05)),
        (0.96, octa(0.46, 0.48, 0.14, 0, 0.18)),
    ], bevel=0.035, seg=2, groove=0.03, depth=0.010, paint=HULL)
    # The white belly: four plates laid 3 cm proud of the hull's own underside, with a gap between them.
    keys = [(-0.82, (0.36, 0.31, 0.09, 0.10, 0.022, -0.45)), (-0.62, (0.485, 0.42, 0.127, 0.085, 0.030, -0.05)),
            (-0.18, (0.74, 0.66, 0.20, 0.03, 0.034, 0.055)), (0.30, (0.88, 0.84, 0.24, 0.00, 0.034, 0.070)),
            (0.54, (0.805, 0.787, 0.227, 0.032, 0.032, -0.02)), (0.74, (0.700, 0.70, 0.204, 0.072, 0.024, -0.50))]

    def belly_at(y):
        for (y0, a), (y1, b) in zip(keys, keys[1:]):
            if y <= y1:
                t = (y - y0) / (y1 - y0)
                return y, under(*[p + (q - p) * t for p, q in zip(a, b)])
        return y, under(*keys[-1][1])
    belly = join([loft([belly_at(y) for y in ys], bevel=0.012, seg=2, paint=MARK, angle=20)
                  for ys in ((-0.82, -0.62, -0.47), (-0.45, -0.18, -0.06), (-0.04, 0.30, 0.345), (0.365, 0.54, 0.74))],
                 "belly")
    obs = [hull, belly]
    # Back plates, laid like tiles from the tail up to the neck.
    for i, (y, w, l, z, tilt) in enumerate(((-0.60, 0.30, 0.46, 0.27, -13), (-0.22, 0.44, 0.50, 0.365, -9),
                                            (0.20, 0.54, 0.54, 0.425, -4), (0.60, 0.50, 0.48, 0.435, 6))):
        pts = [(-w / 2, l * 0.40), (-w * 0.30, l / 2), (w * 0.30, l / 2), (w / 2, l * 0.40), (w * 0.42, -l * 0.30),
               (0.0, -l / 2), (-w * 0.42, -l * 0.30)][::-1]
        obs.append(plate(pts, 0.055, (0, y, z), (tilt, 0, 0), bevel=0.018, seg=2, top=0.90, paint=PLATE))
        obs.append(bolts([(sx * w * 0.33, y + l * 0.26, z + 0.055) for sx in (-1, 1)], r=0.018, h=0.02))
    # White shoulder patches, the magpie's mark.
    sh = plate([(-0.15, -0.36), (0.10, -0.40), (0.17, 0.02), (0.10, 0.30), (-0.08, 0.34), (-0.17, 0.04)], 0.05,
               (0.355, 0.16, 0.335), (0, 33, 4), bevel=0.018, top=0.9, paint=MARK)
    obs.append(both(sh))
    # Shoulder sockets.
    sock = cyl(0.225, 0.10, (0.425, 0.20, 0.235), (0, 90, 0), sides=12, bevel=0.022, paint=PLATE)
    obs.append(both(sock))
    # Intakes beside the neck, a grille on the chest and two small vents at the rump.
    inlet = box((0.15, 0.34, 0.20), (0.335, 0.70, 0.20), (0, 0, -16), bevel=0.03, taper=(0.8, 0.9), paint=PLATE)
    mouth = box((0.10, 0.05, 0.13), (0.383, 0.862, 0.205), (0, 0, -16), bevel=0.012, seg=1, paint=RUBBER)
    obs += [both(inlet), both(mouth)]
    v = vent((0.17, 0.26, 0.05), n=4, loc=(0.245, -0.50, 0.20), rot=(0, 52, 8))
    obs.append(both(v))
    # Tail root and hips.
    obs.append(cyl(0.115, 0.26, (0, -1.02, 0.10), (0, 90, 0), sides=14, bevel=0.02, paint=STEEL))
    obs.append(box((0.34, 0.20, 0.17), (0, -0.92, 0.10), bevel=0.035, taper=(0.8, 0.9), paint=PLATE))
    hip = cyl(0.14, 0.12, (0.315, -0.16, -0.26), (0, 90, 0), sides=14, bevel=0.022, paint=PLATE)
    obs.append(both(hip))
    # The cell: a glowing drum in a steel cage under the chest, behind the doors.
    obs.append(box((0.36, 0.60, 0.10), (0, 0.20, -0.455), bevel=0.02, seg=1, paint=RUBBER))
    obs.append(cyl(0.112, 0.46, (0, 0.20, -0.525), (90, 0, 0), sides=16, bevel=0.015, seg=1, glow=1.0))
    for y in (-0.05, 0.10, 0.30, 0.45):
        obs.append(cyl(0.132, 0.035, (0, y, -0.525), (90, 0, 0), sides=16, bevel=0.008, seg=1, paint=STEEL))
    # Neck bellows.
    for i in range(3):
        obs.append(cyl(0.185 - 0.010 * i, 0.075, (0, 0.935 + 0.062 * i, 0.195 + 0.012 * i), (80, 0, 0), sides=16,
                       bevel=0.022, seg=2, paint=RUBBER))
    # Hoses from the chest to the neck.
    hose = pipe([(0.20, 0.64, 0.40), (0.23, 0.86, 0.43), (0.15, 1.02, 0.36)], 0.022)
    obs.append(both(hose))
    part("Body", obs)

    # --- Head ---------------------------------------------------------------------------------------------
    skull = loft([
        (0.99, octa(0.32, 0.32, 0.09, 0, 0.23)),
        (1.14, octa(0.47, 0.44, 0.13, 0, 0.27)),
        (1.36, octa(0.46, 0.42, 0.13, 0, 0.27)),
        (1.56, octa(0.29, 0.27, 0.08, 0, 0.21)),
    ], bevel=0.03, seg=2, groove=0.022, depth=0.008, paint=HULL)
    head = [skull]
    # Brow: two heavy plates that slant down to the middle, over the eye; cheek plates with a bolt.
    brow = plate([(-0.10, -0.24), (0.09, -0.22), (0.135, 0.02), (0.115, 0.17), (-0.075, 0.245), (-0.10, 0.20)], 0.060,
                 (0.115, 1.285, 0.452), (-9, -15, 0), bevel=0.018, top=0.88, paint=PLATE)
    head.append(both(brow))
    cheek = plate([(-0.16, -0.10), (0.15, -0.085), (0.21, 0.03), (0.07, 0.13), (-0.15, 0.115)], 0.05,
                  (0.222, 1.27, 0.235), (0, 90, 0), bevel=0.018, top=0.86, paint=PLATE)
    move(cheek)
    head.append(both(cheek))
    head.append(both(bolts([(0.278, 1.24, 0.235)], r=0.032, h=0.022, axis="X")))
    # One big eye above the beak.
    ex, ey, ez, tilt = 0.0, 1.560, 0.330, -72
    head.append(cyl(0.148, 0.13, (ex, ey - 0.045, ez - 0.012), (tilt, 0, 0), sides=20, bevel=0.022, paint=PLATE))
    head.append(lathe([(0.134, 0.0), (0.134, 0.042), (0.106, 0.052), (0.093, 0.028), (0.093, 0.0)], 24,
                      (ex, ey, ez + 0.006), (tilt, 0, 0), paint=STEEL))
    head.append(lathe([(0.093, 0.018), (0.088, 0.030), (0.078, 0.030), (0.074, 0.018)], 24, (ex, ey, ez + 0.006),
                      (tilt, 0, 0), glow=0.07))
    eye = ball(0.09, scale=(1, 1, 0.45), sides=20, rings=10, paint=RUBBER)
    head.append(move(eye, (ex, ey, ez + 0.006), (tilt, 0, 0)))
    # Pickaxe beak: a square steel pick with a dark ridge, drooping to a point.
    beak = loft([
        (1.50, octa(0.27, 0.19, 0.045, 0, 0.205)),
        (1.70, octa(0.19, 0.165, 0.04, 0, 0.185)),
        (1.92, octa(0.115, 0.125, 0.028, 0, 0.130)),
        (2.12, octa(0.055, 0.070, 0.014, 0, 0.045)),
        (2.21, octa(0.016, 0.022, 0.004, 0, -0.020)),
    ], bevel=0.010, seg=1, groove=0.0, paint=STEEL)
    head.append(beak)
    ridge = loft([
        (1.50, octa(0.12, 0.08, 0.02, 0, 0.305)),
        (1.70, octa(0.075, 0.07, 0.018, 0, 0.268)),
        (1.90, octa(0.040, 0.05, 0.010, 0, 0.197)),
        (2.02, octa(0.014, 0.02, 0.004, 0, 0.140)),
    ], bevel=0.008, seg=1, paint=PLATE)
    head.append(ridge)
    head.append(both(box((0.03, 0.12, 0.028), (0.108, 1.63, 0.215), (0, 0, 10), bevel=0.008, seg=1, paint=RUBBER)))
    # Crest: three swept blades.
    for i, (x, l, a) in enumerate(((0.0, 0.46, 24), (0.085, 0.36, 18), (-0.085, 0.36, 18))):
        b = plate([(0.0, -0.045), (l * 0.55, -0.06), (l, 0.015), (l * 0.5, 0.045), (0.0, 0.06)], 0.030, (0, 0, -0.015),
                  bevel=0.009, seg=1, paint=HULL if i else PLATE)
        # Stand it on edge, pointing back and up.
        move(b, rot=(90, 0, 0))
        move(b, rot=(0, 0, -90))
        move(b, (x, 1.20, 0.50 if i == 0 else 0.475), (-a, 0, (-7 if x > 0 else 7) if i else 0))
        head.append(b)
    part("Head", head, NECK, "Body")
    jaw = loft([
        (1.47, octa(0.20, 0.085, 0.022, 0, 0.085)),
        (1.68, octa(0.145, 0.075, 0.02, 0, 0.070)),
        (1.88, octa(0.075, 0.050, 0.012, 0, 0.030)),
        (2.00, octa(0.022, 0.020, 0.004, 0, -0.010)),
    ], bevel=0.009, seg=1, paint=STEEL)
    hinge = cyl(0.045, 0.25, (0, 1.50, 0.105), (0, 90, 0), sides=12, bevel=0.01, seg=1, paint=PLATE)
    part("Jaw", [jaw, hinge], JAW, "Head")

    # --- Wings --------------------------------------------------------------------------------------------
    sx, sy, sz = SHOULDER
    wx, wy, wz = WRIST
    wing = []
    # The collar that glows, between two steel rings.
    wing.append(cyl(0.150, 0.16, (sx + 0.10, sy, sz), (0, 90, 0), sides=18, bevel=0.02, seg=1, paint=RUBBER))
    wing.append(lathe([(0.150, -0.045), (0.192, -0.040), (0.200, 0.0), (0.192, 0.040), (0.150, 0.045)], 24,
                      (sx + 0.105, sy, sz), (0, 90, 0), glow=1.0))
    for dx in (0.045, 0.165):
        wing.append(cyl(0.205, 0.035, (sx + dx, sy, sz), (0, 90, 0), sides=20, bevel=0.010, seg=1, paint=STEEL))
    # Upper arm to the elbow, forearm to the wrist, drawn along Y and turned to the side.
    arm = loft([
        (0.00, octa(0.26, 0.26, 0.07)),
        (0.18, octa(0.30, 0.24, 0.07)),
        (0.78, octa(0.24, 0.19, 0.055)),
        (1.30, octa(0.19, 0.15, 0.045)),
    ], bevel=0.02, seg=2, groove=0.020, depth=0.007, paint=PLATE)
    turn = math.degrees(math.atan2(wy - sy, wx - sx - 0.18))
    wing.append(move(arm, (sx + 0.18, sy, sz), (0, 0, -90 + turn)))
    # Leading-edge armour in two plates.
    for x0, l, w in ((0.70, 0.62, 0.26), (1.34, 0.56, 0.22)):
        p = plate([(-l / 2, -w * 0.5), (l / 2, -w * 0.42), (l / 2 + 0.03, w * 0.30), (l * 0.30, w * 0.52),
                   (-l / 2, w * 0.52)], 0.05, (x0 + 0.02, sy + 0.045 + (x0 - 0.62) * 0.118, sz + 0.095),
                  (-10, 0, turn), bevel=0.016, top=0.9, paint=HULL)
        wing.append(p)
    # Muscle: two hydraulic rams under the arm.
    for k, (a, b) in enumerate((((0.70, 0.10, 0.10), (1.24, 0.20, 0.16)), ((0.66, 0.24, 0.08), (1.02, 0.28, 0.15)))):
        mid = tuple((p + q) / 2 for p, q in zip(a, b))
        wing.append(pipe([a, mid], 0.042, sides=10, paint=PLATE))
        wing.append(pipe([mid, b], 0.024, sides=8, paint=STEEL))
    # Broad arm feathers: five long ones, a shorter layer on top, and the white shoulder feather.
    n = 5
    for i in range(n):
        t = i / (n - 1)
        x = 0.80 + t * 1.02
        y = sy + 0.02 + (x - sx) * 0.10
        ang = 180 + 2 + t * 13
        f = feather(1.02 - 0.05 * t, 0.24, 0.31, 0.040, HULL, tip=PLATE, tip_at=0.74, step=0.02)
        wing.append(move(f, (x, y, sz - 0.035 + 0.013 * i), (-3.0, 0, ang)))
    for i in range(n):
        t = i / (n - 1)
        x = 0.74 + t * 1.04
        y = sy + 0.03 + (x - sx) * 0.105
        f = feather(0.56 - 0.03 * t, 0.22, 0.27, 0.040, PLATE if i % 2 else HULL, rib=False)
        wing.append(move(f, (x, y, sz + 0.045 + 0.012 * i), (-5.0, 0, 180 + 2 + t * 13)))
    f = feather(0.86, 0.27, 0.36, 0.045, MARK, rib=True)
    wing.append(move(f, (0.665, sy + 0.04, sz + 0.055), (-5.5, 0, 177)))
    f = feather(0.62, 0.22, 0.28, 0.045, MARK, rib=False)
    wing.append(move(f, (0.80, sy + 0.06, sz + 0.088), (-6.0, 0, 184)))
    part("Wing_R", wing, SHOULDER, "Body")

    tip = []
    tip.append(cyl(0.115, 0.20, (wx, wy, wz), sides=14, bevel=0.02, paint=STEEL))
    tip.append(cyl(0.060, 0.235, (wx, wy, wz), sides=10, bevel=0.012, seg=1, paint=PLATE))
    hand = loft([
        (0.02, octa(0.22, 0.15, 0.045)),
        (0.30, octa(0.21, 0.13, 0.04)),
        (0.62, octa(0.13, 0.09, 0.03)),
    ], bevel=0.016, seg=2, groove=0.016, depth=0.006, paint=HULL)
    tip.append(move(hand, (wx, wy, wz), (0, 0, -92)))
    # The hand feathers: five long white blades with black tips, fanned with gaps between them.
    blades = ((0.08, -157, 0.98), (0.21, -139, 1.16), (0.34, -122, 1.34), (0.46, -106, 1.36), (0.55, -91, 1.20))
    for i, (dx, ang, l) in enumerate(blades):
        f = feather(l, 0.16, 0.215, 0.040, MARK, tip=HULL, tip_at=0.70, step=0.03)
        tip.append(move(f, (wx + dx, wy - 0.02 + 0.006 * i, wz - 0.028 + 0.017 * i), (-2.0 + i * 0.6, 0, ang)))
    for i, (dx, ang, l) in enumerate(((0.10, -150, 0.46), (0.26, -128, 0.52), (0.42, -106, 0.52))):
        f = feather(l, 0.17, 0.20, 0.036, HULL if i != 1 else PLATE, rib=False)
        tip.append(move(f, (wx + dx, wy + 0.0, wz + 0.060 + 0.012 * i), (-4.0, 0, ang)))
    # The little thumb feather on the leading edge.
    f = feather(0.42, 0.11, 0.13, 0.036, PLATE, rib=False)
    tip.append(move(f, (wx + 0.03, wy + 0.10, wz + 0.02), (0, 0, -66)))
    part("Tip_R", tip, WRIST, "Wing_R")

    # --- Tail: a long middle feather and two stepped fans -----------------------------------------------------
    tx, ty, tz = TAIL
    mid = [box((0.20, 0.26, 0.085), (0, ty - 0.12, tz), bevel=0.022, taper=(0.85, 0.95), paint=PLATE)]
    f = feather(2.18, 0.17, 0.27, 0.046, HULL, tip=PLATE, tip_at=0.80, step=0.015, bevel=0.014)
    mid.append(move(f, (0, ty - 0.08, tz + 0.045), (1.0, 0, 180)))
    f = feather(1.0, 0.15, 0.20, 0.042, PLATE, rib=False)
    mid.append(move(f, (0, ty - 0.06, tz + 0.090), (0.0, 0, 180)))
    part("Tail_1", mid, TAIL, "Body")
    fan = []
    for i, (l, a, w) in enumerate(((1.86, 5.0, 0.25), (1.48, 10.5, 0.24), (1.10, 16.5, 0.23))):
        f = feather(l, 0.13, w, 0.042, HULL if i != 1 else PLATE, tip=STEEL if i == 1 else PLATE, tip_at=0.80, step=0.03, bevel=0.013)
        fan.append(move(f, (0.045 + 0.030 * i, ty - 0.08, tz + 0.020 - 0.024 * i), (1.0, 0, 180 + a)))
    fan.append(box((0.10, 0.20, 0.06), (0.075, ty - 0.10, tz - 0.015), (0, 0, 8), bevel=0.016, seg=1, paint=STEEL))
    part("Tail_R", fan, TAIL, "Body")

    # --- Legs ---------------------------------------------------------------------------------------------
    hx, hy, hz = HIP
    ax, ay, az = ANKLE
    fx, fy, fz = FOOT
    from mathutils import Vector
    leg = []
    d = Vector(ANKLE) - Vector(HIP)
    thigh = loft([(0.0, octa(0.24, 0.30, 0.07)), (0.20, octa(0.25, 0.32, 0.075)), (0.40, octa(0.15, 0.17, 0.045)),
                  (0.47, octa(0.12, 0.12, 0.035))], bevel=0.022, seg=2, groove=0.018, depth=0.007, paint=HULL)
    # The loft runs along +Y: turn it to run down the thigh.
    pitch = math.degrees(math.atan2(d.z, d.y))
    leg.append(move(thigh, HIP, (pitch, 0, -3)))
    guard = plate([(-0.09, -0.02), (0.09, -0.02), (0.10, 0.22), (0.0, 0.34), (-0.10, 0.22)], 0.045, bevel=0.015, top=0.88, paint=PLATE)
    move(guard, (0, 0, 0), (0, 90, 0))
    leg.append(move(guard, (hx + 0.115, hy, hz), (pitch, 0, -3)))
    leg.append(cyl(0.085, 0.22, ANKLE, (0, 90, 0), sides=14, bevel=0.018, paint=STEEL))
    leg.append(cyl(0.045, 0.25, ANKLE, (0, 90, 0), sides=8, bevel=0.010, seg=1, paint=PLATE))
    part("Leg_R", leg, HIP, "Body")
    claw = []
    d = Vector(FOOT) - Vector(ANKLE)
    pitch = math.degrees(math.atan2(d.z, d.y))
    shin = loft([(0.03, octa(0.115, 0.125, 0.03)), (0.20, octa(0.095, 0.105, 0.028)), (0.38, octa(0.12, 0.13, 0.03))],
                bevel=0.014, seg=2, paint=STEEL)
    claw.append(move(shin, ANKLE, (pitch, 0, 0)))
    ram = pipe([(ax - 0.055, ay - 0.06, az - 0.02), (fx - 0.055, fy - 0.085, fz + 0.10)], 0.022, paint=PLATE)
    claw.append(ram)
    claw.append(box((0.25, 0.22, 0.13), (fx, fy, fz - 0.01), bevel=0.032, taper=(0.72, 0.75), paint=PLATE))
    claw.append(cyl(0.048, 0.30, (fx, fy + 0.085, fz - 0.025), (0, 90, 0), sides=10, bevel=0.010, seg=1, paint=STEEL))
    claw.append(cyl(0.048, 0.17, (fx, fy - 0.095, fz - 0.025), (0, 90, 0), sides=10, bevel=0.010, seg=1, paint=STEEL))
    part("Claw_R", claw, ANKLE, "Leg_R")
    # Three toes in front, open; one behind. Each toe is a jointed finger and a steel hook.
    front = []
    for dx, a in ((-0.105, 15), (0.0, 0), (0.105, -15)):
        toe = [box((0.085, 0.20, 0.085), (0, 0.10, 0.0), (-8, 0, 0), bevel=0.018, taper=(0.8, 0.95), paint=HULL),
               cyl(0.047, 0.095, (0, 0.205, -0.012), (0, 90, 0), sides=10, bevel=0.010, seg=1, paint=STEEL),
               horn([(0, 0.20, -0.012), (0, 0.34, -0.030), (0, 0.45, -0.115), (0, 0.485, -0.235)], 0.050, 0.008, flat=0.72)]
        front.append(move(join(toe), (fx + dx, fy + 0.085, fz - 0.025), (0, 0, a)))
    part("Toes_R", front, (fx, fy + 0.085, fz - 0.025), "Claw_R")
    back = [box((0.085, 0.16, 0.085), (0, -0.08, 0.0), (8, 0, 0), bevel=0.018, taper=(0.8, 0.95), paint=HULL),
            cyl(0.047, 0.095, (0, -0.165, -0.012), (0, 90, 0), sides=10, bevel=0.010, seg=1, paint=STEEL),
            horn([(0, -0.16, -0.012), (0, -0.28, -0.030), (0, -0.37, -0.105), (0, -0.395, -0.21)], 0.050, 0.008, flat=0.72)]
    part("Thumb_R", [move(join(back), (fx, fy - 0.095, fz - 0.025))], (fx, fy - 0.095, fz - 0.025), "Claw_R")

    # --- Belly doors ----------------------------------------------------------------------------------------
    dx, dy, dz = DOOR
    pts = [(0.225, -0.40), (0.215, -0.565), (0.004, -0.690), (0.004, -0.650), (0.180, -0.548), (0.185, -0.40)]
    door = loft([(-0.17, [(x * 0.80, -0.40 + (z + 0.40) * 0.22) for x, z in pts]), (-0.03, pts), (0.42, pts),
                 (0.60, [(x * 0.74, -0.40 + (z + 0.40) * 0.16) for x, z in pts])], bevel=0.012, seg=2, paint=MARK, angle=24)
    hingepin = cyl(0.026, 0.50, (0.215, 0.20, -0.415), (90, 0, 0), sides=8, bevel=0.006, seg=1, paint=STEEL)
    rib = box((0.03, 0.42, 0.03), (0.125, 0.20, -0.632), (0, 31, 0), bevel=0.008, seg=1, paint=PLATE)
    part("Door_R", [door, hingepin, rib], DOOR, "Body")

    # The left side is the right one in a mirror.
    for name, parent in (("Wing", "Body"), ("Tip", "Wing_L"), ("Tail", "Body"), ("Leg", "Body"), ("Claw", "Leg_L"),
                         ("Toes", "Claw_L"), ("Thumb", "Claw_L"), ("Door", "Body")):
        ob, at, _ = kit._parts[name + "_R"]
        m = mirror(ob)
        at = (-at.x, at.y, at.z)
        # `part` takes model space: put it there first.
        move(m, at)
        part(name + "_L", [m], at, parent)


def paint_first(path):
    """Blender 5.3 writes a white COLOR_0 and puts the painted colours second. Godot reads only the first: swap."""
    d = open(path, "rb").read()
    n = struct.unpack("<I", d[12:16])[0]
    j = json.loads(d[20:20 + n])
    for m in j["meshes"]:
        for p in m["primitives"]:
            if "COLOR_1" in p["attributes"]:
                p["attributes"]["COLOR_0"] = p["attributes"].pop("COLOR_1")
    t = json.dumps(j, separators=(",", ":")).encode()
    t += b" " * (-len(t) % 4)
    rest = d[20 + n:]
    open(path, "wb").write(d[:8] + struct.pack("<II", 20 + len(t) + len(rest), len(t)) + b"JSON" + t + rest)


if __name__ == "__main__":
    a = sys.argv[1:]
    build()
    t = tris()
    print("TRIS", sum(t.values()), t)
    if "look" in a:
        kit._place_parts(world=True)
        out = a[a.index("look") + 1]
        views = {"front": ((0.75, 1.3, -0.35), 1.15), "below": ((0.25, 0.35, -1.0), 1.05), "side": ((1.0, 0.12, 0.10), 1.1),
                 "top": ((-0.5, -0.9, 0.8), 1.1), "close": ((0.55, 1.0, 0.25), 2.6)}
        want = a[a.index("look") + 2].split(",") if len(a) > a.index("look") + 2 else views
        for v in want:
            d, z = views[v]
            preview("%s_%s.png" % (out, v), view=d, zoom=z, size=(900, 560), samples=14,
                    target=(0, 1.0, 0.1) if v == "close" else None)
    else:
        finish("magpie", samples=24, ao=0.5, edge=0.02)
        paint_first(os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "magpie.glb")))
