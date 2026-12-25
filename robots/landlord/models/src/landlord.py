"""The Landlord, piece by piece, with the shared robot kit (robots/air/models/src/kit.py).

    python3 robots/landlord/models/src/landlord.py            writes ../landlord.glb and ../landlord_mask.png
    python3 robots/landlord/models/src/landlord.py --look DIR  only pictures of the pieces

The nose is +Y and up is +Z (Godot: -Z and +Y). Every piece has its origin where robots/landlord/landlord.gd
hangs it: hips, knees, ankles, the foot of a support. On a leg the knee points to +Y; a support is pulled
out toward -Y.
"""
import math
import os
import sys

import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "..", "..", "air", "models", "src"))
from kit import *  # noqa: E402,F403

WARM = 1.0  # glow group of lamps and fires; 0 is the weak spots' colour
THIGH, SHIN = 5.7, 6.4


def rivets(x0, x1, y, z, n, axis, r=0.055, h=0.04):
    return bolts([(x0 + (x1 - x0) * i / (n - 1), y, z) for i in range(n)], r, h, axis)


def beam(a, b, w=0.3, h=0.4, paint=HULL, bevel=0.03):
    """A square beam from a to b."""
    a, b = Vector(a), Vector(b)
    d = b - a
    ob = box((w, h, d.length), (0, 0, 0), bevel=bevel, seg=1, paint=paint)
    ob.data.transform(d.to_track_quat("Z", "Y").to_matrix().to_4x4())
    ob.data.transform(Matrix.Translation((a + b) / 2))
    return ob


def piston(a, b, r=0.2, share=0.55):
    """A hydraulic ram from a to b: a dark barrel and a bright rod, an eye at each end."""
    a, b = Vector(a), Vector(b)
    d = b - a
    obs = [cyl(r, d.length * share, (0, 0, d.length * share / 2), sides=16, bevel=0.03, seg=1, paint=HULL),
           cyl(r * 1.14, 0.16, (0, 0, d.length * share - 0.08), sides=16, bevel=0.02, seg=1, paint=PLATE),
           cyl(r * 1.14, 0.16, (0, 0, 0.3), sides=16, bevel=0.02, seg=1, paint=PLATE),
           cyl(r * 0.6, d.length * (1 - share) + 0.1, (0, 0, d.length * (1 + share) / 2 - 0.05), sides=14, bevel=0.0, paint=STEEL),
           cyl(r * 0.9, r * 2.2, (0, 0, 0), (0, 90, 0), sides=14, bevel=0.03, seg=1, paint=STEEL),
           cyl(r * 0.8, r * 2.0, (0, 0, d.length), (0, 90, 0), sides=14, bevel=0.03, seg=1, paint=STEEL)]
    ob = join(obs, "piston")
    ob.data.transform(d.to_track_quat("Z", "X").to_matrix().to_4x4())
    ob.data.transform(Matrix.Translation(a))
    return ob


def hazard(length, w, loc, rot=(0, 0, 0), n=7):
    """A dark strip with slanted pale stripes, facing +Z."""
    obs = [box((length, w, 0.05), (0, 0, 0), bevel=0.0, paint=RUBBER)]
    step = length / n
    for i in range(n):
        x = -length / 2 + step * (i + 0.5)
        s = min(step * 0.26, 0.4)
        obs.append(plate([(x - s, -w / 2), (x + s * 0.3, -w / 2), (x + s, w / 2), (x - s * 0.3, w / 2)], 0.012, (0, 0, 0.025),
                         bevel=0.0, paint=MARK))
    return move(join(obs, "hazard"), loc, rot)


def deck():
    o = []
    # The hull: a barge with cut corners, five sections long.
    w, h = 10.7, 2.1
    o.append(loft([(-6.5, octa(w - 1.6, h - 0.7, 0.35, cz=0.05)), (-5.9, octa(w, h, 0.5)), (-2.1, octa(w, h, 0.5)),
                   (2.1, octa(w, h, 0.5)), (5.9, octa(w, h, 0.5)), (6.5, octa(w - 1.6, h - 0.7, 0.35, cz=0.05))],
                  bevel=0.08, groove=0.09, depth=-0.05, paint=HULL))
    # Deck plates, laid with gaps.
    for ix, x in enumerate((-4.05, -1.35, 1.35, 4.05)):
        for iy, y in enumerate((-5.1, -2.55, 0.0, 2.55, 5.1)):
            o.append(box((2.56, 2.42, 0.12), (x, y, 1.04), bevel=0.035, seg=1, paint=PLATE if (ix + iy) % 3 else HULL))
    # Curb with hazard stripes on both long sides and at the front.
    for s in (-1, 1):
        o.append(box((0.22, 12.0, 0.34), (s * 5.36, 0, 1.0), bevel=0.05, seg=1, paint=ACCENT))
        o.append(hazard(4.6, 0.62, (s * 5.36, 0.0, 0.28), (90, 0, 90 * s), 9))
    o.append(box((9.2, 0.22, 0.3), (0, -6.42, 0.95), bevel=0.05, seg=1, paint=ACCENT))
    # Hip housings.
    for sx in (-1, 1):
        for sy in (-1, 1):
            at = (sx * 4.7, sy * 5.3, -0.5)
            turn = (0, 90, -sx * sy * 25)
            o.append(cyl(1.42, 2.9, at, turn, sides=26, bevel=0.1, paint=HULL))
            o.append(cyl(1.16, 3.1, at, turn, sides=26, bevel=0.06, paint=PLATE))
            o.append(cyl(0.6, 3.3, at, turn, sides=20, bevel=0.06, paint=STEEL))
            o.append(box((2.2, 2.4, 0.5), (sx * 4.2, sy * 5.0, 1.0), bevel=0.12, paint=HULL))
    # The shoes the supports stand in: open to the outside.
    for sx in (-1, 1):
        for sy in (-1, 1):
            a = math.degrees(math.atan2(-sx * 0.75, sy))
            shoe = [box((1.6, 0.34, 0.5), (0, -0.66, 1.28), bevel=0.06, seg=1, paint=PLATE),
                    box((0.32, 1.7, 0.5), (0.66, 0, 1.28), bevel=0.06, seg=1, paint=PLATE),
                    box((0.32, 1.7, 0.5), (-0.66, 0, 1.28), bevel=0.06, seg=1, paint=PLATE),
                    box((1.0, 2.4, 0.07), (0, 0.5, 1.13), bevel=0.0, paint=STEEL)]
            o.append(move(join(shoe, "shoe"), (sx * 3.3, -0.6 + sy * 3.7, 0), (0, 0, a)))
    # The porch: its face, a front door between two lamps.
    y = 7.1
    o.append(loft([(6.3, octa(5.2, 2.5, 0.3, cz=-0.3)), (7.55, octa(4.7, 2.3, 0.35, cz=-0.35)), (7.9, octa(3.7, 1.7, 0.3, cz=-0.4))],
                  bevel=0.08, groove=0.07, depth=-0.04, paint=HULL))
    o.append(box((5.4, 1.7, 0.18), (0, 7.3, 1.05), (-7, 0, 0), bevel=0.06, paint=ACCENT))
    o.append(box((5.0, 0.2, 0.32), (0, 8.1, 0.86), (-7, 0, 0), bevel=0.05, seg=1, paint=PLATE))
    for s in (-1, 1):
        o.append(cyl(0.62, 0.5, (s * 1.32, 7.92, -0.2), (-90, 0, 0), sides=22, bevel=0.08, paint=PLATE))
        o.append(cyl(0.46, 0.1, (s * 1.32, 8.17, -0.2), (-90, 0, 0), sides=22, bevel=0.02, seg=1, paint=GLOW, glow=0.8, group=WARM))
        for k in (-0.22, 0.0, 0.22):
            o.append(box((0.06, 0.05, 1.0), (s * 1.32 + k, 8.25, -0.2), bevel=0.01, seg=1, paint=HULL))
        o.append(pipe([(s * 2.4, 6.8, -0.6), (s * 2.9, 7.5, -0.9), (s * 2.0, 7.9, -1.3)], 0.09))
    o.append(vent((1.3, 1.1, 0.24), 5, (0, 7.95, -0.45), (-90, 0, 0), frame=PLATE))
    o.append(box((3.0, 0.5, 0.3), (0, 7.8, -1.45), bevel=0.08, paint=STEEL))
    # Letter boxes beside the way up.
    for i in range(4):
        o.append(box((0.42, 0.3, 0.5), (-1.95 + i * 0.5, 6.1, 1.45), bevel=0.03, seg=1, paint=PLATE if i % 2 else ACCENT))
        o.append(box((0.26, 0.04, 0.05), (-1.95 + i * 0.5, 6.27, 1.56), bevel=0.0, paint=RUBBER))
    # Belly: keel beams, tanks, hoses.
    for x in (-2.6, 0.0, 2.6):
        o.append(box((0.5, 11.4, 0.5), (x, 0, -1.2), bevel=0.07, seg=1, paint=PLATE))
    for yy in (-4.0, -1.4, 1.4, 4.0):
        o.append(box((8.2, 0.42, 0.34), (0, yy, -1.12), bevel=0.05, seg=1, paint=HULL))
    for s in (-1, 1):
        o.append(cyl(0.62, 4.6, (s * 1.3, 0.0, -1.55), (90, 0, 0), sides=22, bevel=0.18, paint=ACCENT))
        for yy in (-1.6, 0, 1.6):
            o.append(cyl(0.68, 0.16, (s * 1.3, yy, -1.55), (90, 0, 0), sides=22, bevel=0.02, seg=1, paint=STEEL))
        o.append(pipe([(s * 1.3, 2.4, -1.6), (s * 2.0, 3.4, -1.7), (s * 3.2, 4.2, -1.4), (s * 4.0, 4.9, -0.9)], 0.13))
        o.append(pipe([(s * 1.3, -2.4, -1.6), (s * 2.2, -3.3, -1.75), (s * 3.3, -4.3, -1.4), (s * 4.0, -4.9, -0.9)], 0.13))
        o.append(pipe([(s * 3.4, -3.0, -1.05), (s * 3.7, 0, -1.35), (s * 3.4, 3.0, -1.05)], 0.1, paint=STEEL))
    # Machinery on the flanks: a winch, vents, a ladder up.
    for s in (-1, 1):
        for yy in (-3.6, 3.5):
            o.append(vent((1.9, 1.2, 0.3), 5, (s * 5.38, yy, -0.05), (90, 0, 90 * s)))
        o.append(cyl(0.45, 1.6, (s * 5.7, -0.2, -0.75), (90, 0, 0), sides=18, bevel=0.05, paint=STEEL))
        for yy in (-1.1, 0.7):
            o.append(cyl(0.66, 0.16, (s * 5.7, yy, -0.75), (90, 0, 0), sides=20, bevel=0.03, seg=1, paint=PLATE))
        o.append(rivets(-5.0, 5.0, s * 0.0, 1.12, 11, "Z") if s > 0 else None)
    for k in range(6):
        o.append(box((0.9, 0.09, 0.09), (3.0, 6.62, -0.9 + k * 0.36), bevel=0.02, seg=1, paint=STEEL))
    return part("deck", o)


def thigh():
    o = []
    # Bone: two cheeks and a core, thick at the hip.
    o.append(loft([(-0.55, [(x, z) for x, z in octa(1.1, 5.0, 0.2, cz=-2.85)]), (0.55, octa(1.1, 5.0, 0.2, cz=-2.85))],
                  bevel=0.06, paint=HULL))
    for s in (-1, 1):
        cheek = [(-1.0, 0.7), (0.7, 1.0), (1.05, 0.1), (0.95, -2.4), (0.8, -5.2), (0.35, -6.35), (-0.45, -6.35), (-0.75, -5.2),
                 (-0.95, -2.4)]
        o.append(plate(cheek, 0.3, (s * 0.62 - (0.15 if s > 0 else -0.15) + (-0.0), 0, 0), (90, 0, 90), bevel=0.07, top=0.97,
                       paint=HULL))
        # Holes that show the core, and bolts round the joints.
        o.append(plate([(-0.42, -1.5), (0.42, -1.5), (0.36, -3.9), (-0.36, -3.9)], 0.06, (s * 0.80, 0, 0), (90, 0, 90), bevel=0.02, seg=1,
                       paint=RUBBER))
        for zz in (-1.9, -2.7, -3.5):
            o.append(beam((s * 0.86, -0.4, zz), (s * 0.86, 0.4, zz + 0.45), 0.1, 0.14, PLATE, 0.015))
    # Armour on the outer side, in three plates.
    for i, (z0, z1, d) in enumerate(((0.35, -1.6, 0.0), (-1.75, -3.6, 0.05), (-3.75, -5.0, 0.0))):
        ww = 1.9 - 0.12 * i
        o.append(loft([(1.0 + d, [(-ww / 2, z1), (ww / 2, z1), (ww / 2, z0), (-ww / 2, z0)]),
                       (1.32 + d, [(-ww / 2 + 0.2, z1 + 0.18), (ww / 2 - 0.2, z1 + 0.18), (ww / 2 - 0.2, z0 - 0.18), (-ww / 2 + 0.2, z0 - 0.18)])],
                      bevel=0.06, groove=0.06, depth=-0.035, paint=PLATE if i != 1 else ACCENT))
    o.append(hazard(1.2, 0.5, (0, 1.36, -0.55), (-90, 0, 0), 4))
    # Rams behind it.
    for s in (-1, 1):
        o.append(piston((s * 0.42, -1.1, -0.6), (s * 0.42, -0.85, -4.9), 0.23))
    o.append(pipe([(0.0, -0.7, -0.2), (0.1, -1.5, -1.6), (-0.1, -1.4, -3.4), (0.0, -0.7, -5.0)], 0.09))
    # The hip's hub and the knee.
    o.append(cyl(0.95, 2.1, (0, 0, 0), (0, 90, 0), sides=24, bevel=0.08, paint=PLATE))
    o.append(cyl(0.5, 2.35, (0, 0, 0), (0, 90, 0), sides=18, bevel=0.05, paint=STEEL))
    return part("thigh", o)


def shin():
    o = []
    # The knee: a drum with a glowing ring in its caps.
    o.append(cyl(0.98, 1.0, (0, 0, 0), (0, 90, 0), sides=26, bevel=0.06, paint=HULL))
    for s in (-1, 1):
        o.append(cyl(0.94, 0.26, (s * 1.02, 0, 0), (0, 90, 0), sides=26, bevel=0.06, paint=PLATE))
        o.append(lathe([(0.60, -0.03), (0.76, -0.03), (0.76, 0.05), (0.60, 0.05)], 26, (s * 1.15, 0, 0), (0, 90, 0), paint=GLOW, glow=0.55,
                       closed=True))
        o.append(cyl(0.46, 0.2, (s * 1.18, 0, 0), (0, 90, 0), sides=8, bevel=0.05, paint=STEEL))
    # A knee cap.
    o.append(loft([(0.78, octa(1.7, 1.9, 0.4, cz=0.05)), (1.2, octa(1.45, 1.6, 0.4, cz=0.05)), (1.42, octa(0.9, 1.0, 0.3, cz=0.05))],
                  bevel=0.07, paint=ACCENT))
    # Bone and calf.
    n = [(-6.0, 0.95, 1.1, 0.0), (-5.0, 1.0, 1.15, 0.0), (-3.2, 1.35, 1.5, -0.05), (-1.6, 1.45, 1.7, -0.05), (-0.6, 1.1, 1.3, 0.0)]
    ring = [(z, [(x, y + cy) for x, y in octa(w, d, 0.28)]) for z, w, d, cy in n]
    bone = loft(ring, bevel=0.06, groove=0.05, depth=-0.03, paint=HULL)
    # `loft` runs along Y: stand it up.
    move(bone, rot=(90, 0, 0))
    move(bone, scale=(1, -1, 1))
    o.append(bone)
    for i, (z0, z1, ww, d) in enumerate(((-1.35, -3.3, 1.75, 0.92), (-3.45, -5.1, 1.5, 0.80))):
        o.append(loft([(d - 0.2, [(-ww / 2, z1 + 0.1), (ww / 2, z1 + 0.1), (ww / 2 + 0.05, z0), (-ww / 2 - 0.05, z0)]),
                       (d + 0.12, [(-ww / 2 + 0.22, z1 + 0.3), (ww / 2 - 0.22, z1 + 0.3), (ww / 2 - 0.2, z0 - 0.2), (-ww / 2 + 0.2, z0 - 0.2)])],
                      bevel=0.06, groove=0.05, depth=-0.03, paint=PLATE))
    for s in (-1, 1):
        o.append(piston((s * 0.36, -1.05, -1.3), (s * 0.34, -0.75, -5.6), 0.17, 0.5))
        o.append(box((0.12, 0.7, 2.0), (s * 0.82, -0.05, -2.5), bevel=0.04, seg=1, paint=PLATE))
    o.append(pipe([(0.5, -0.6, -0.7), (0.75, -1.05, -2.2), (0.6, -0.9, -4.0), (0.35, -0.6, -5.3)], 0.07))
    # The fork that holds the ankle.
    for s in (-1, 1):
        o.append(plate([(-0.55, 0.3), (0.55, 0.3), (0.62, -0.7), (0.3, -1.05), (-0.3, -1.05), (-0.62, -0.7)], 0.24,
                       (s * 0.66 - 0.12, 0, -5.7), (90, 0, 90), bevel=0.05, paint=PLATE))
        o.append(cyl(0.36, 0.2, (s * 0.84, 0, -SHIN), (0, 90, 0), sides=14, bevel=0.04, paint=STEEL))
    return part("shin", o)


def foot():
    o = []
    o.append(cyl(0.5, 1.0, (0, 0, 0), (0, 90, 0), sides=18, bevel=0.04, paint=STEEL))
    o.append(lathe([(0.0, 0.32), (0.62, 0.26), (1.0, -0.1), (1.25, -0.5), (1.25, -0.62), (0.0, -0.62)], 24, paint=HULL, bevel=0.04, seg=1))
    # The sole: a slab with cut corners, and four toes.
    c = 0.7
    out = [(-1.5 + c, -1.7), (1.5 - c, -1.7), (1.5, -1.7 + c), (1.5, 1.7 - c), (1.5 - c, 1.7), (-1.5 + c, 1.7), (-1.5, 1.7 - c), (-1.5, -1.7 + c)]
    o.append(plate(out, 0.5, (0, 0, -1.08), bevel=0.09, top=0.86, paint=PLATE))
    o.append(plate([(x * 1.03, y * 1.03) for x, y in out], 0.16, (0, 0, -1.2), bevel=0.03, seg=1, paint=RUBBER))
    for sx in (-1, 1):
        for sy in (-1, 1):
            o.append(box((0.85, 1.0, 0.5), (sx * 0.95, sy * 1.18, -0.78), (0, 0, 0), bevel=0.12, taper=(0.75, 0.7), shift=(-sx * 0.08, -sy * 0.1),
                         paint=ACCENT if sy > 0 else HULL))
            o.append(piston((sx * 0.95, sy * 0.95, -0.55), (sx * 0.4, sy * 0.35, 0.15), 0.12, 0.5))
    for sy in (-1, 1):
        o.append(hazard(1.2, 0.3, (0, sy * 1.63, -0.86), (-90 * sy, 0, 0), 5))
    return part("foot", o)


def tray():
    """The frame its house stands on: I-beams, a slab, and a cup over every support."""
    o = [box((8.3, 9.3, 0.24), (0, 0, 0.42), bevel=0.05, seg=1, paint=PLATE)]
    for x in (-4.0, -1.35, 1.35, 4.0):
        for z, w in ((0.3, 0.36), (0.04, 0.36), (0.17, 0.12)):
            o.append(box((w, 9.4, 0.07 if w > 0.2 else 0.3), (x, 0, z), bevel=0.012, seg=1, paint=HULL if abs(x) < 2 else ACCENT))
    for y in (-4.5, -1.5, 1.5, 4.5):
        for z, w in ((0.3, 0.34), (0.05, 0.34), (0.17, 0.12)):
            o.append(box((8.2, w, 0.07 if w > 0.2 else 0.28), (0, y, z), bevel=0.012, seg=1, paint=HULL))
    for sx in (-1, 1):
        for sy in (-1, 1):
            o.append(cyl(0.66, 0.2, (sx * 3.3, sy * 3.7, -0.02), sides=22, bevel=0.04, seg=1, paint=STEEL))
            o.append(bolts([(sx * 3.3 + 0.55 * math.cos(a), sy * 3.7 + 0.55 * math.sin(a), -0.13) for a in [k * math.pi / 3 for k in range(6)]],
                           0.06, 0.05, "-Z"))
        o.append(hazard(3.4, 0.3, (sx * 4.2, 0, 0.17), (90, 0, 90 * sx), 9))
    for s in (-1, 1):
        o.append(pipe([(s * 0.5, 0.4, 0.1), (s * 1.6, 1.0, -0.12), (s * 2.6, 2.6, -0.1), (s * 2.4, 4.3, 0.1)], 0.08))
    # The ceiling of the deck, where the fight is spent: joists, plumbing and four caged lamps.
    for k in range(11):
        y = -4.05 + k * 0.81
        if min(abs(y - b) for b in (-4.5, -1.5, 1.5, 4.5)) > 0.3:
            o.append(box((7.8, 0.13, 0.17), (0, y, 0.23), bevel=0.012, seg=1, paint=ACCENT if k % 3 else PLATE))
    for sx in (-1, 1):
        for sy in (-1, 1):
            at = (sx * 2.65, sy * 2.85)
            o.append(box((0.62, 1.5, 0.16), (at[0], at[1], 0.14), bevel=0.04, seg=1, paint=PLATE))
            o.append(cyl(0.13, 1.16, (at[0], at[1], 0.02), (90, 0, 0), sides=14, bevel=0.03, seg=1, paint=GLOW, glow=0.7, group=WARM))
            for k in (-0.42, -0.14, 0.14, 0.42):
                o.append(pipe([(at[0] - 0.24, at[1] + k, 0.08), (at[0] - 0.2, at[1] + k, -0.14), (at[0] + 0.2, at[1] + k, -0.14), (at[0] + 0.24, at[1] + k, 0.08)],
                              0.022, 5, HULL))
        o.append(pipe([(sx * 0.75, -4.3, 0.02), (sx * 0.75, 2.2, 0.02), (sx * 1.0, 2.7, 0.02), (sx * 1.0, 4.3, 0.02)], 0.1, paint=STEEL))
        for y in (-3.4, -0.4, 1.8):
            o.append(box((0.32, 0.1, 0.3), (sx * 0.75, y, 0.08), bevel=0.02, seg=1, paint=HULL))
    o.append(pipe([(-3.4, -0.5, 0.0), (3.4, -0.5, 0.0)], 0.13, paint=ACCENT))
    o.append(cyl(0.3, 0.1, (0.0, -0.5, -0.12), sides=16, bevel=0.02, seg=1, paint=ACCENT))
    return part("tray", o)


def support():
    """A glass column full of light between two steel shoes, a big ring on its outer side to hook."""
    o = []
    o.append(cyl(0.29, 2.3, (0, 0, 1.5), sides=20, bevel=0.0, paint=GLOW, glow=1.0))
    o.append(lathe([(0.0, 0.05), (0.56, 0.05), (0.56, 0.32), (0.44, 0.5), (0.34, 0.5), (0.0, 0.5)], 20, paint=STEEL, bevel=0.03, seg=1))
    o.append(lathe([(0.0, 2.95), (0.56, 2.95), (0.56, 2.68), (0.44, 2.5), (0.34, 2.5), (0.0, 2.5)], 20, paint=STEEL, bevel=0.03, seg=1))
    for z in (0.95, 1.5, 2.05):
        o.append(lathe([(0.28, -0.05), (0.42, -0.05), (0.42, 0.05), (0.28, 0.05)], 20, (0, 0, z), paint=PLATE, closed=True, bevel=0.015, seg=1))
    for k in range(3):
        a = math.radians(90 + 120 * k)
        o.append(box((0.12, 0.12, 2.3), (0.4 * math.cos(a), 0.4 * math.sin(a), 1.5), (0, 0, math.degrees(a)), bevel=0.02, seg=1, paint=HULL))
    # The ring, painted like something you are meant to pull.
    ring = [(0.44 + 0.085 * math.cos(t), 0.085 * math.sin(t)) for t in [math.pi * 2 * i / 8 for i in range(8)]]
    o.append(lathe(ring, 24, (0, -0.86, 1.5), (0, 90, 0), paint=MARK, closed=True, smooth=60))
    o.append(box((0.3, 0.3, 0.5), (0, -0.44, 1.5), bevel=0.05, seg=1, paint=ACCENT))
    return part("support", o)


def heart():
    """A boiler with a ball of light in a cage."""
    o = [ball(1.02, (0, 0, 1.4), paint=GLOW, glow=1.0, sides=28, rings=16)]
    o.append(lathe([(0.0, 0.0), (1.5, 0.0), (1.5, 0.22), (1.25, 0.36), (0.8, 0.5), (0.0, 0.5)], 28, paint=HULL, bevel=0.04, seg=1))
    for k in range(8):
        pts = []
        for i in range(9):
            t = math.radians(-62 + 124 * i / 8)
            pts.append((1.14 * math.cos(t), 0, 1.4 + 1.14 * math.sin(t)))
        rib = pipe(pts, 0.075, 6, PLATE, bend=1)
        o.append(move(rib, rot=(0, 0, 45 * k + 22.5)))
    o.append(lathe([(0.0, 2.72), (0.42, 2.72), (0.62, 2.5), (0.66, 2.3), (0.4, 2.3), (0.0, 2.3)], 20, paint=STEEL, bevel=0.03, seg=1))
    for k in range(4):
        a = math.radians(45 + 90 * k)
        o.append(pipe([(0.5 * math.cos(a), 0.5 * math.sin(a), 2.5), (1.25 * math.cos(a), 1.25 * math.sin(a), 2.35),
                       (1.62 * math.cos(a), 1.62 * math.sin(a), 1.2), (1.8 * math.cos(a), 1.8 * math.sin(a), 0.1)], 0.1))
    return part("heart", o)


def petal():
    """One of the heart's four shutters: hinged at its foot, bent in over the ball. Its outside looks to -Y."""
    o = []
    for (y0, z0, w0), (y1, z1, w1) in (((0.0, 0.0, 1.7), (-0.12, 1.15, 1.95)), ((-0.12, 1.15, 1.95), (0.5, 2.1, 1.3))):
        a, b = Vector((0, y0, z0)), Vector((0, y1, z1))
        d = (b - a)
        ang = math.degrees(math.atan2(-d.y, d.z))
        p = plate([(-w0 / 2, 0), (w0 / 2, 0), (w1 / 2, d.length), (-w1 / 2, d.length)], 0.16, (0, 0, 0), (90, 0, 0), bevel=0.045, top=0.94,
                  paint=PLATE)
        move(p, rot=(ang, 0, 0))
        o.append(move(p, a))
    o.append(cyl(0.12, 1.5, (0, 0, 0), (0, 90, 0), sides=12, bevel=0.02, seg=1, paint=STEEL))
    o.append(box((0.5, 0.14, 0.9), (0, -0.24, 0.65), (6, 0, 0), bevel=0.04, seg=1, paint=ACCENT))
    return part("petal", o, parent=None)


def chimney():
    """A stack of brick rings in steel bands; the mouth glows like a stove."""
    o = [box((1.7, 1.7, 0.5), (0, 0, 0.25), bevel=0.08, paint=HULL)]
    for k in range(4):
        z = 0.5 + k * 1.22
        r = 0.66 - 0.025 * k
        o.append(cyl(r, 1.14, (0, 0, z + 0.57), sides=18, bevel=0.03, seg=1, paint=ACCENT))
        o.append(cyl(r + 0.06, 0.16, (0, 0, z + 1.17), sides=18, bevel=0.03, seg=1, paint=STEEL))
    o.append(lathe([(0.42, 5.3), (0.7, 5.3), (0.86, 5.62), (0.86, 6.0), (0.6, 6.0), (0.52, 5.5), (0.42, 5.45)], 20, paint=HULL, closed=True,
                   bevel=0.02, seg=1))
    o.append(cyl(0.54, 0.05, (0, 0, 5.52), sides=18, bevel=0, paint=GLOW, glow=0.7, group=WARM))
    o.append(piston((0.95, 0.0, 0.5), (0.72, 0.0, 3.3), 0.11))
    for k in range(9):
        o.append(box((0.5, 0.06, 0.06), (0, -0.78, 0.8 + k * 0.5), bevel=0.01, seg=1, paint=STEEL))
    return part("chimney", o)


def swing_lamp():
    """A work lamp on a short chain. Hangs from its origin, like everything called swing_*."""
    o = chain(0.9)
    o.append(lathe([(0.0, -0.86), (0.12, -0.88), (0.36, -1.12), (0.38, -1.2), (0.0, -1.2)], 16, paint=ACCENT, bevel=0.015, seg=1))
    o.append(ball(0.2, (0, 0, -1.22), scale=(1, 1, 0.8), paint=GLOW, glow=1.0, group=WARM, sides=12, rings=8))
    return part("swing_lamp", o)


def swing_chain():
    """A chain with a hook as big as a man."""
    o = chain(2.6)
    o.append(cyl(0.2, 0.3, (0, 0, -2.7), sides=12, bevel=0.03, seg=1, paint=ACCENT))
    o.append(pipe([(0, 0, -2.8), (0.02, 0, -3.1), (0.3, 0, -3.35), (0.24, 0, -3.72), (-0.1, 0, -3.8), (-0.32, 0, -3.55)], 0.09, 8, STEEL))
    return part("swing_chain", o)


def swing_hose():
    """A slack hose, both ends beside each other along Y."""
    o = [pipe([(0, 0.9, 0), (0, 0.8, -0.7), (0, 0.3, -1.35), (0, -0.3, -1.35), (0, -0.8, -0.7), (0, -0.9, 0)], 0.1)]
    for s in (-1, 1):
        o.append(cyl(0.15, 0.24, (0, s * 0.9, 0.02), sides=12, bevel=0.02, seg=1, paint=STEEL))
    return part("swing_hose", o)


def chain(length, r=0.075):
    out = []
    n = max(int(length / (r * 2.6)), 2)
    for i in range(n):
        ring = [(r * 0.8 + r * 0.3 * math.cos(t), r * 0.3 * math.sin(t)) for t in [math.tau * k / 5 for k in range(5)]]
        out.append(lathe(ring, 8, (0, 0, -(i + 0.5) * length / n), (0, 90, 90 * (i % 2)), paint=STEEL, closed=True, smooth=70))
        move(out[-1], scale=None)
    return out


if __name__ == "__main__":
    reset()
    todo = [deck, thigh, shin, foot, tray, support, heart, petal, chimney, swing_lamp, swing_chain, swing_hose]
    args = sys.argv[1:]
    if args and args[0] == "--look":
        os.makedirs(args[1], exist_ok=True)
        for f in todo:
            if len(args) > 2 and f.__name__ not in args[2:]:
                continue
            reset()
            f()
            preview(os.path.join(args[1], f.__name__ + ".png"), view=(1.0, 1.2, 0.5), size=(640, 480), samples=8, zoom=0.72)
        sys.exit()
    # Each piece is baked beside the others, not inside them.
    from kit import _parts
    x = 0.0
    for f in todo:
        ob = f()
        w = max(v.co.x for v in ob.data.vertices) - min(v.co.x for v in ob.data.vertices)
        d = _parts[ob.name]
        _parts[ob.name] = (d[0], Vector((x + w / 2, 0, 0)), None)
        x += w + 6.0
    finish("landlord", os.path.join(HERE, ".."), size=int(os.environ.get('SIZE', 4096)), samples=int(os.environ.get('SAMPLES', 12)), ao=1.3, edge=0.05,
           bake="BAKE" not in os.environ or os.environ["BAKE"] != "0")
    # Only the paint codes, as the one vertex colour: the default export puts a plain white one before them.
    bpy.ops.export_scene.gltf(filepath=os.path.join(HERE, "..", "landlord.glb"), export_format="GLB", use_selection=True,
                              export_apply=True, export_yup=True, export_vertex_color="NAME", export_vertex_color_name="Col",
                              export_all_vertex_colors=False, export_animations=False, export_materials="EXPORT")
