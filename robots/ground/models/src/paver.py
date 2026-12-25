"""The Paver, piece by piece, with the shared robot kit (robots/air/models/src/kit.py).

    python3 robots/ground/models/src/paver.py             writes ../paver.glb and ../paver_mask.png
    python3 robots/ground/models/src/paver.py --look DIR  only pictures of it, put together

The nose is +Y and up is +Z (Godot: -Z and +Y), the street is at 0. Every piece has its origin where
robots/ground/paver.gd has it (`AT`), here with y and z swapped.
"""
import math
import os
import sys

import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
ROBOTS = os.path.normpath(os.path.join(HERE, "..", "..", ".."))
sys.path.insert(0, os.path.join(ROBOTS, "air", "models", "src"))
sys.path.insert(0, os.path.join(ROBOTS, "landlord", "models", "src"))
from kit import *  # noqa: E402,F403
from landlord import WARM, beam, chain, hazard, piston  # noqa: E402

CEMENT = CLOTH  # the skin paints this slot as concrete that has set on it
AT = {
    "hull": (0, 0, 1.9), "track": (1.72, -0.25, 0.95), "fork": (0, 2.2, 1.55), "drum": (0, 4.2, 1.15),
    "wing": (0.95, 1.15, 2.75), "throat": (0, 1.15, 2.65), "mould": (0, -3.2, 2.1), "head": (0, -0.75, 4.45),
    "stack": (1.15, -2.7, 4.35),
}


def side(points, depth, x, **k):
    """A plate that stands along the machine: points are (y, z), it grows from x to the right."""
    return plate(points, depth, (x, 0, 0), (90, 0, 90), **k)


def across(points, depth, y, **k):
    """A plate that stands across the machine: points are (x, z), it grows from y backwards."""
    return plate(points, depth, (0, y, 0), (90, 0, 0), **k)


def row(n, a, b):
    return [a + (b - a) * i / (n - 1) for i in range(n)]


def rung(x, y, z, w=0.42, axis="x"):
    """One step of a ladder on a wall that looks to x or y."""
    d = 0.13
    if axis == "x":
        s = 1 if x > 0 else -1
        return pipe([(x, y - w / 2, z), (x + s * d, y - w / 2, z), (x + s * d, y + w / 2, z), (x, y + w / 2, z)], 0.026, 6, STEEL, bend=1)
    return pipe([(x - w / 2, y, z), (x - w / 2, y - d, z), (x + w / 2, y - d, z), (x + w / 2, y, z)], 0.026, 6, STEEL, bend=1)


def lamp(at, r=0.17, rot=(-90, 0, 0), glow=0.9):
    """A flood lamp in a deep ring, facing +Y."""
    o = [lathe([(r * 0.86, 0.0), (r * 1.18, -0.02), (r * 1.25, 0.16), (r * 1.05, 0.2), (r * 0.98, 0.07), (r * 0.86, 0.06)], 16, paint=HULL, closed=True,
               bevel=0.01, seg=1),
         cyl(r * 1.0, 0.16, (0, 0, -0.04), sides=16, bevel=0.03, seg=1, paint=HULL),
         cyl(r * 0.92, 0.04, (0, 0, 0.07), sides=16, bevel=0, paint=GLOW, glow=glow, group=WARM)]
    for a in (0, 90):
        o.append(box((r * 2.1, 0.022, 0.03), (0, 0, 0.17), (0, 0, a), bevel=0, paint=STEEL))
    return move(join(o, "lamp"), at, rot)


# ------------------------------------------------------------------------------------------------ the pieces


def hull():
    o = []
    # The tub between the tracks.
    o.append(loft([(-3.15, octa(1.7, 1.1, 0.2, cz=1.62)), (-2.8, octa(2.24, 1.5, 0.25, cz=1.52)), (1.9, octa(2.24, 1.5, 0.25, cz=1.52)),
                   (2.55, octa(2.0, 0.9, 0.2, cz=1.72))], bevel=0.05, groove=0.05, depth=-0.03, paint=HULL))
    for y in (-2.2, -0.9, 0.5, 1.6):
        o.append(box((2.34, 0.22, 1.3), (0, y, 1.45), bevel=0.05, seg=1, paint=PLATE))
    # Belly: two pipes and a sump, seen when it lies on its side.
    for s in (-1, 1):
        o.append(pipe([(s * 0.5, -2.9, 0.86), (s * 0.55, -1.5, 0.72), (s * 0.45, 0.6, 0.72), (s * 0.7, 1.9, 1.0)], 0.07, 7, STEEL))
    o.append(box((0.8, 1.1, 0.24), (0, -0.4, 0.74), bevel=0.07, seg=1, paint=PLATE))
    # Where the tracks are bolted on: axle stubs.
    for s in (-1, 1):
        for y in (-2.35, 1.85):
            o.append(cyl(0.3, 0.5, (s * 1.2, y, 0.95), (0, 90, 0), sides=16, bevel=0.04, seg=1, paint=STEEL))
            o.append(cyl(0.42, 0.14, (s * 1.12, y, 0.95), (0, 90, 0), sides=16, bevel=0.03, seg=1, paint=PLATE))
    # The deck: shoulders beside the mouth, a full slab behind it.
    c = 0.32
    for s in (-1, 1):
        pts = [(0.99, -0.2), (0.99, 2.12), (1.1, 2.32), (2.15 - c, 2.32), (2.15, 2.32 - c), (2.15, -0.2)]
        pts = [(s * x, y) for x, y in pts]
        o.append(plate(pts if s < 0 else pts[::-1], 0.42, (0, 0, 2.24), bevel=0.05, paint=HULL))
        # Tread plates on them.
        for y0, y1 in ((-0.12, 0.72), (0.78, 1.55), (1.61, 2.2)):
            o.append(box((1.0, y1 - y0, 0.05), (s * 1.6 - (0.03 * s), (y0 + y1) / 2, 2.68), bevel=0.02, seg=1, paint=PLATE))
        # The slanted cheeks under the deck, over the tracks.
        o.append(side([(-3.2, 2.24), (2.25, 2.24), (2.0, 2.0), (-2.95, 2.0)], 0.1, s * 1.18 - 0.05, bevel=0.02, seg=1, paint=PLATE))
        o.append(hazard(3.0, 0.22, (s * 2.16, 0.85, 2.44), (90, 0, 90 * s), 11))
    o.append(plate([(-2.15, -3.3 + c), (-2.15 + c, -3.3), (-1.02, -3.3), (-1.02, -2.42), (1.02, -2.42), (1.02, -3.3), (2.15 - c, -3.3), (2.15, -3.3 + c), (2.15, -0.2), (-2.15, -0.2)][::-1],
                   0.42, (0, 0, 2.24), bevel=0.05, paint=HULL))
    for s in (-1, 1):
        for y0, y1 in ((-3.0, -2.15), (-2.09, -1.2), (-1.14, -0.26)):
            o.append(box((0.6, y1 - y0, 0.05), (s * 1.82, (y0 + y1) / 2, 2.68), bevel=0.02, seg=1, paint=PLATE))
    # The hopper: steep steel sides, a splash plate, the lip the rubble slides over.
    for s in (-1, 1):
        o.append(side([(-0.22, 2.3), (2.3, 2.3), (2.3, 2.62), (2.1, 2.74), (-0.22, 2.74)], 0.09, s * 0.98 - 0.045, bevel=0.02, seg=1, paint=STEEL))
        o.append(box((0.3, 2.4, 0.06), (s * 0.86, 1.05, 2.52), (0, s * 52, 0), bevel=0.01, seg=1, paint=STEEL))
        for y in (-0.05, 1.15, 2.2):
            o.append(cyl(0.12, 0.3, (s * 0.99, y, 2.75), (90, 0, 0), sides=12, bevel=0.02, seg=1, paint=PLATE))
    o.append(box((1.9, 2.4, 0.1), (0, 1.1, 2.24), bevel=0.0, paint=HULL))
    o.append(box((2.05, 0.16, 0.34), (0, 2.34, 2.33), (18, 0, 0), bevel=0.04, seg=1, paint=ACCENT))
    o.append(across([(-1.0, 2.6), (1.0, 2.6), (1.12, 3.0), (0.95, 3.55), (-0.95, 3.55), (-1.12, 3.0)], 0.16, -0.24, bevel=0.03, seg=1, paint=STEEL))
    for x in (-0.6, 0.0, 0.6):
        o.append(box((0.1, 0.12, 0.8), (x, -0.2, 3.08), bevel=0.02, seg=1, paint=PLATE))
    # The engine house: a block with cut corners, its hood in red, two cheeks that hold the mould between them.
    o.append(loft([(-2.4, octa(3.0, 1.7, 0.3, cz=3.5)), (-0.9, octa(3.0, 1.7, 0.3, cz=3.5)), (-0.42, octa(2.5, 1.3, 0.3, cz=3.42))],
                  bevel=0.06, groove=0.05, depth=-0.03, paint=HULL))
    for s in (-1, 1):
        o.append(box((0.5, 0.95, 1.7), (s * 1.26, -2.85, 3.5), bevel=0.07, paint=HULL))
        o.append(box((0.42, 0.6, 0.14), (s * 1.18, -2.7, 4.36), bevel=0.04, seg=1, paint=STEEL))
        # Louvres in the flanks, and a red shield below them.
        o.append(vent((1.3, 0.72, 0.16), 6, (s * 1.5, -1.52, 3.72), (90, 0, 90 * s)))
        o.append(side([(-2.36, 2.78), (-0.62, 2.78), (-0.72, 3.26), (-2.36, 3.26)], 0.08, s * 1.52 - 0.04, bevel=0.025, seg=1, paint=ACCENT))
        o.append(bolts([(s * 1.57, y, z) for y in (-2.26, -1.5, -0.76) for z in (2.85, 3.19)], 0.032, 0.03, "X" if s > 0 else "-X"))
        o.append(vent((0.62, 1.1, 0.12), 7, (s * 1.51, -2.87, 3.55), (90, 0, 90 * s)))
    # The hood: three red plates with gaps, a round fan grille in the middle one.
    for x, w in ((-1.0, 0.78), (0.0, 1.14), (1.0, 0.78)):
        o.append(box((w, 1.35, 0.1), (x, -1.66, 4.37), bevel=0.035, seg=1, paint=ACCENT if x else PLATE))
    o.append(lathe([(0.34, 0.0), (0.46, 0.0), (0.46, 0.14), (0.40, 0.18), (0.34, 0.14)], 20, (0, -1.72, 4.4), paint=STEEL, closed=True, bevel=0.01, seg=1))
    o.append(cyl(0.36, 0.02, (0, -1.72, 4.43), sides=18, bevel=0, paint=RUBBER))
    for a in range(0, 180, 30):
        o.append(box((0.72, 0.03, 0.03), (0, -1.72, 4.52), (0, 0, a), bevel=0, paint=STEEL))
    # The shelf its head turns on.
    o.append(box((1.3, 0.62, 0.26), (0, -0.78, 4.06), bevel=0.07, seg=1, paint=PLATE))
    o.append(cyl(0.26, 0.24, (0, -0.75, 4.22), sides=16, bevel=0.03, seg=1, paint=STEEL))
    # The slot of the mould: hoses, a feed pipe, guide rails.
    for s in (-1, 1):
        o.append(box((0.08, 0.16, 1.9), (s * 0.95, -2.5, 3.2), bevel=0.02, seg=1, paint=STEEL))
        o.append(pipe([(s * 0.35, -2.36, 4.0), (s * 0.4, -2.55, 3.7), (s * 0.3, -2.5, 3.2), (s * 0.45, -2.42, 2.75)], 0.055, 7))
    o.append(cyl(0.2, 0.3, (0, -2.45, 3.4), (90, 0, 0), sides=14, bevel=0.03, seg=1, paint=STEEL))
    # A gangway on both sides, with a rail; the rail is bent in one place.
    for s in (-1, 1):
        ys = (-3.05, -2.2, -1.3, -0.42)
        for i, y in enumerate(ys):
            k = 0.12 if (s > 0 and i == 1) else 0.0
            o.append(pipe([(s * 2.06, y, 2.62), (s * (2.06 + k), y, 3.38 - k * 0.6)], 0.028, 6, MARK))
        for z in (3.02, 3.38):
            pts = [(s * (2.06 + (0.12 * (z - 2.62) / 0.76 if s > 0 and i == 1 else 0)), y, z - (0.07 if s > 0 and i == 1 else 0)) for i, y in enumerate(ys)]
            o.append(pipe(pts, 0.026, 6, MARK, bend=3))
    # Water tanks on the shoulders, in steel bands; a hose down to the roller.
    for s in (-1, 1):
        o.append(cyl(0.27, 1.75, (s * 1.62, 1.02, 2.98), (90, 0, 0), sides=16, bevel=0.09, paint=ACCENT if s < 0 else PLATE))
        for y in (0.4, 1.62):
            o.append(cyl(0.292, 0.09, (s * 1.62, y, 2.98), (90, 0, 0), sides=16, bevel=0.012, seg=1, paint=STEEL))
            o.append(box((0.5, 0.12, 0.2), (s * 1.62, y, 2.78), bevel=0.02, seg=1, paint=HULL))
        o.append(pipe([(s * 1.62, 1.9, 2.95), (s * 1.62, 2.12, 2.95), (s * 1.5, 2.3, 2.7), (s * 1.3, 2.42, 2.3), (s * 1.1, 2.4, 2.0)], 0.045, 7))
        o.append(cyl(0.06, 0.1, (s * 1.62, 0.7, 3.28), sides=10, bevel=0.01, seg=1, paint=STEEL))
    # Lamps: two pairs at its shoulders, looking ahead; red-hot marker lamps behind.
    for s in (-1, 1):
        o.append(box((0.62, 0.16, 0.36), (s * 1.62, 2.28, 2.5), bevel=0.04, seg=1, paint=PLATE))
        o.append(lamp((s * 1.46, 2.42, 2.5), 0.13))
        o.append(lamp((s * 1.78, 2.40, 2.5), 0.13))
        o.append(box((0.3, 0.08, 0.14), (s * 1.62, -3.32, 2.5), bevel=0.02, seg=1, paint=GLOW, glow=0.6, group=WARM))
        o.append(box((0.38, 0.06, 0.22), (s * 1.62, -3.29, 2.5), bevel=0.02, seg=1, paint=HULL))
    # A ladder up its left side, a tool box and spare shoes on its right.
    for z in (2.86, 3.14, 3.42, 3.7, 3.98):
        o.append(rung(-1.5, -0.72, z, 0.36))
    o.append(box((0.42, 0.9, 0.36), (1.8, -0.75, 2.9), bevel=0.05, seg=1, paint=PLATE))
    o.append(box((0.46, 0.94, 0.08), (1.8, -0.75, 3.1), bevel=0.03, seg=1, paint=ACCENT))
    for y in (-1.0, -0.5):
        o.append(box((0.03, 0.07, 0.12), (2.04, y, 3.05), bevel=0.01, seg=1, paint=STEEL))
    # Lifting eyes at its corners.
    for sx in (-1, 1):
        for y in (-3.1, 2.08):
            o.append(lathe([(0.07 + 0.03 * math.cos(t), 0.03 * math.sin(t)) for t in [math.tau * k / 6 for k in range(6)]], 12,
                           (sx * 2.0, y, 2.78), (90, 0, 0), paint=STEEL, closed=True, smooth=60))
    # Concrete that has set on it: round the lip, under the mould's slot, in runs down the splash plate.
    for x, w in ((-0.7, 0.3), (-0.1, 0.42), (0.55, 0.26)):
        o.append(box((w, 0.05, 0.36), (x, -0.15, 2.86 + w * 0.2), bevel=0.02, seg=1, taper=(0.6, 1), paint=CEMENT))
    for x, w, h in ((-0.75, 0.34, 0.2), (-0.2, 0.5, 0.3), (0.5, 0.4, 0.24), (0.88, 0.2, 0.16)):
        o.append(box((w, 0.07, h), (x, 2.44, 2.3 - h * 0.25), (10, 0, 0), bevel=0.025, seg=1, taper=(1.3, 1), paint=CEMENT))
    return part("hull", o, AT["hull"])


def track(s):
    """The frame of a track with its armour. The shoes, the sprockets and the rollers are pieces of their own."""
    x = s * 1.72
    o = [box((0.44, 3.5, 0.5), (x, -0.25, 1.0), bevel=0.07, seg=1, paint=HULL),
         box((0.7, 3.2, 0.12), (x, -0.25, 1.32), bevel=0.03, seg=1, paint=PLATE)]
    for y in (-2.35, 1.85):
        o.append(cyl(0.2, 1.1, (x, y, 0.95), (0, 90, 0), sides=14, bevel=0.03, seg=1, paint=STEEL))
        o.append(beam((x, y, 0.95), (x, y * 0.55 - 0.1, 1.0), 0.3, 0.34, HULL, 0.03))
    for y in (-1.55, -0.65, 0.25, 1.15):
        o.append(cyl(0.09, 0.9, (x, y, 0.42), (0, 90, 0), sides=10, bevel=0.0, paint=STEEL))
        o.append(beam((x, y, 0.42), (x, y, 0.95), 0.2, 0.26, PLATE, 0.02))
    # The skirt: thick, with cut corners, a red plate and stripes; low enough to hide the belt's upper run.
    a = s * 2.34 - 0.05
    sk = [(-2.95, 1.42), (-2.5, 0.98), (2.0, 0.98), (2.45, 1.42), (2.45, 1.86), (2.18, 2.14), (-2.68, 2.14), (-2.95, 1.86)]
    o.append(side(sk, 0.1, a, bevel=0.03, paint=HULL))
    out = a + (0.1 if s > 0 else 0.0)
    d = 0.05
    e = out - (0.0 if s > 0 else d)
    for (y0, y1), p in (((-2.5, -1.52), PLATE), ((-1.44, -0.3), ACCENT), ((-0.22, 0.92), PLATE), ((1.0, 1.95), PLATE)):
        o.append(side([(y0, 1.1), (y1, 1.1), (y1, 1.98), (y0, 1.98)], d, e, bevel=0.02, seg=1, paint=p))
        o.append(bolts([(out + (d if s > 0 else -d), y, z) for y in (y0 + 0.1, y1 - 0.1) for z in (1.2, 1.88)], 0.035, 0.03, "X" if s > 0 else "-X"))
    o.append(hazard(0.8, 0.2, (out + s * 0.055, 1.47, 1.72), (90, 0, 90 * s), 4))
    for y in (-2.35, 1.85):
        o.append(cyl(0.3, 0.12, (s * 2.42, y, 1.5 if False else 1.42), (0, 90, 0), sides=16, bevel=0.03, seg=1, paint=STEEL))
    # What holds the skirt.
    for y in (-2.0, -0.25, 1.5):
        o.append(box((0.6, 0.16, 0.12), (s * 2.02, y, 1.36), bevel=0.02, seg=1, paint=PLATE))
    # Mud guards at both ends.
    for sy, y in ((1, 2.62), (-1, -3.12)):
        o.append(box((1.0, 0.5, 0.06), (x + s * 0.02, y, 1.98), (-sy * 34, 0, 0), bevel=0.02, seg=1, paint=PLATE))
        o.append(box((0.96, 0.04, 0.34), (x + s * 0.02, y + sy * 0.24, 1.68), (sy * 8, 0, 0), bevel=0.01, seg=1, paint=RUBBER))
    # Cement flung up from the street.
    for y, z, w in ((-2.2, 1.06, 0.5), (0.1, 1.05, 0.7), (1.5, 1.08, 0.4)):
        o.append(box((0.05, w, 0.16), (out + s * 0.05, y, z), bevel=0.02, seg=1, taper=(1, 0.6), paint=CEMENT))
    return part("track_l" if s < 0 else "track_r", o, (x, AT["track"][1], AT["track"][2]))


def fork():
    o = []
    # Two struts from the hull's eyes to the cross beam, the beam, two arms that hold the roller by its ends.
    for s in (-1, 1):
        o.append(cyl(0.24, 0.34, (s * 0.86, 2.2, 1.55), (0, 90, 0), sides=16, bevel=0.03, seg=1, paint=STEEL))
        o.append(beam((s * 0.86, 2.2, 1.55), (s * 0.95, 2.86, 1.88), 0.34, 0.42, HULL, 0.05))
        o.append(piston((s * 0.45, 1.95, 1.95), (s * 0.45, 2.8, 1.86), 0.1, 0.5))
        arm = [(2.62, 1.62), (3.05, 1.52), (3.75, 0.92), (4.55, 0.88), (4.72, 1.15), (4.52, 1.46), (3.9, 1.6), (3.3, 2.12), (2.75, 2.16)]
        o.append(side(arm, 0.24, s * 2.27 - 0.12, bevel=0.05, paint=ACCENT))
        o.append(side([(2.85, 1.74), (3.1, 1.68), (3.72, 1.16), (4.05, 1.12), (3.82, 1.42), (3.25, 1.92), (2.9, 1.96)], 0.05,
                      s * 2.39 - (0.0 if s > 0 else 0.05), bevel=0.015, seg=1, paint=HULL))
        o.append(cyl(0.32, 0.16, (s * 2.4, 4.2, 1.15), (0, 90, 0), sides=18, bevel=0.03, seg=1, paint=STEEL))
        o.append(bolts([(s * 2.48, 4.2 + 0.22 * math.cos(a), 1.15 + 0.22 * math.sin(a)) for a in [math.tau * k / 6 for k in range(6)]], 0.035, 0.03,
                       "X" if s > 0 else "-X"))
        o.append(pipe([(s * 1.1, 2.4, 2.0), (s * 1.6, 2.75, 2.2), (s * 2.1, 3.0, 2.3), (s * 2.36, 3.6, 1.95), (s * 2.4, 4.0, 1.4)], 0.045, 7))
    o.append(box((4.62, 0.5, 0.34), (0, 2.88, 1.9), bevel=0.07, paint=HULL))
    o.append(hazard(3.4, 0.24, (0, 3.14, 1.9), (-90, 0, 0), 11))
    # The hood over the back of the roller: a bent shield in five plates.
    r0, r1 = 1.27, 1.36
    n = 5
    for i in range(n):
        a0, a1 = [math.radians(82 + (152 - 82) * k / n) for k in (i, i + 1)]
        a1 -= 0.012
        pts = [(r0 * math.cos(a0), r0 * math.sin(a0)), (r1 * math.cos(a0), r1 * math.sin(a0)), (r1 * math.cos(a1), r1 * math.sin(a1)),
               (r0 * math.cos(a1), r0 * math.sin(a1))]
        pts = [(4.2 + y, 1.15 + z) for y, z in pts]
        for x0, w in ((-2.1, 1.36), (-0.7, 1.4), (0.74, 1.36)):
            o.append(side(pts, w, x0, bevel=0.018, seg=1, paint=PLATE if i in (1, 3) and x0 > -1 and x0 < 0 else ACCENT if i < 4 else HULL))
    for x in (-2.13, -0.73, 0.71, 2.07):
        pts = [(4.2 + r * math.cos(a), 1.15 + r * math.sin(a)) for r, a in
               [(1.25, math.radians(82)), (1.45, math.radians(84)), (1.45, math.radians(118)), (1.45, math.radians(152)), (1.25, math.radians(154)), (1.25, math.radians(118))]]
        o.append(side(pts, 0.07, x, bevel=0.015, seg=1, paint=HULL))
    # The front edge of the hood: a bar of lamps' brackets and the water spray.
    o.append(pipe([(-2.05, 4.42, 2.52), (2.05, 4.42, 2.52)], 0.05, 8, STEEL))
    for x in row(9, -1.8, 1.8):
        o.append(cyl(0.035, 0.12, (x, 4.46, 2.45), (25, 0, 0), sides=6, bevel=0, paint=STEEL))
    # The scraper that keeps the roller clean, with a crust of concrete.
    o.append(box((3.9, 0.3, 0.07), (0, 3.02, 1.52), (-38, 0, 0), bevel=0.015, seg=1, paint=STEEL))
    for x, w in ((-1.5, 0.6), (-0.3, 0.9), (1.2, 0.7)):
        o.append(box((w, 0.16, 0.1), (x, 3.0, 1.58), (-38, 0, 0), bevel=0.03, seg=1, paint=CEMENT))
    return part("fork", o, AT["fork"])


def drum():
    """The roller: a steel barrel studded with pads, so that you see it turn. Its axle lies along X."""
    o = [cyl(1.03, 4.04, (0, 0, 0), (0, 90, 0), sides=36, bevel=0.05, seg=1, paint=STEEL)]
    rows, n = 7, 13
    pad = box((0.36, 0.26, 0.16), (0, 0, 1.075), bevel=0.0, taper=(0.66, 0.62), paint=STEEL)
    pads = []
    for i in range(rows):
        x = -1.74 + 3.48 * i / (rows - 1)
        for k in range(n):
            a = 360.0 * (k + 0.5 * (i % 2)) / n
            p = copy(pad)
            p.data.transform(Matrix.Rotation(math.radians(a), 4, "X"))
            p.data.transform(Matrix.Translation(Vector((x, 0, 0))))
            pads.append(p)
    drop(pad)
    o += pads
    for s in (-1, 1):
        # Its ends: a sunk disc with six spokes and stripes round the rim.
        o.append(lathe([(0.62, 0.0), (0.98, 0.0), (0.98, 0.07), (0.62, 0.07)], 30, (s * 2.02 - 0.0, 0, 0), (0, 90 * s, 0), paint=ACCENT, closed=True, bevel=0.012, seg=1))
        for k in range(6):
            b = box((0.12, 0.16, 0.74), (0, 0, 0.5), bevel=0.02, seg=1, paint=PLATE)
            b.data.transform(Matrix.Rotation(math.radians(60 * k), 4, "X"))
            b.data.transform(Matrix.Translation(Vector((s * 2.03, 0, 0))))
            o.append(b)
        for k in range(12):
            b = plate([(-0.09, 0.66), (0.05, 0.66), (0.11, 0.94), (-0.03, 0.94)], 0.012, (0, 0, 0), bevel=0, paint=MARK)
            b.data.transform(Matrix.Rotation(math.radians(30 * k), 4, "Z"))
            b.data.transform(Matrix.Rotation(math.radians(90 * s), 4, "Y"))
            b.data.transform(Matrix.Translation(Vector((s * 2.09, 0, 0))))
            o.append(b)
        o.append(cyl(0.3, 0.16, (s * 2.08, 0, 0), (0, 90, 0), sides=16, bevel=0.03, seg=1, paint=STEEL))
    move(o[0])
    ob = part("drum", o)
    # `part` wants the model's own places.
    from kit import _parts
    _parts["drum"] = (ob, Vector(AT["drum"]), None)
    ob["at"] = list(AT["drum"])
    return ob


def wing(s):
    """Half of its jaws: a flap that stands up when the mouth is open. Teeth on its edge fit between those of the other."""
    x = s * 0.95
    t = 0.12
    a = x - t / 2
    o = []
    body = [(-0.2, 2.8), (2.28, 2.8), (2.28, 3.4), (2.46, 3.5), (2.46, 3.72), (-0.2, 3.72)]
    o.append(side(body, t, a, bevel=0.03, paint=ACCENT))
    # Teeth: six on one side, five on the other.
    step = 2.6 / 5.5
    for i in range(6 if s < 0 else 5):
        y = -0.2 + step * (i + (0.0 if s < 0 else 0.5)) + 0.02
        o.append(side([(y, 3.7), (y + step * 0.46, 3.7), (y + step * 0.38, 4.1), (y + step * 0.12, 4.1)], t * 1.15, a - t * 0.075, bevel=0.025, seg=1, paint=STEEL))
    # Outside: thick ribs, a beam along its edge, stripes. Inside: a steel lining, scratched bare.
    out = x + s * t / 2
    for y in (0.02, 0.62, 1.22, 1.82):
        o.append(box((0.13, 0.12, 0.84), (out + s * 0.05, y, 3.28), bevel=0.025, seg=1, paint=HULL))
    o.append(box((0.16, 2.6, 0.14), (out + s * 0.06, 1.12, 3.62), bevel=0.03, seg=1, paint=HULL))
    for y0 in (0.12, 0.72, 1.32):
        o.append(hazard(0.42, 0.34, (out + s * 0.012, y0 + 0.2, 3.32), (90, 0, 90 * s), 3))
    o.append(side([(-0.12, 2.9), (2.2, 2.9), (2.2, 3.62), (-0.12, 3.62)], 0.03, x - s * t / 2 - (0.03 if s > 0 else 0.0), bevel=0.008, seg=1, paint=STEEL))
    # The hinge, and a bar to take hold of.
    for y in (0.35, 0.9, 1.45, 1.95):
        o.append(cyl(0.1, 0.34, (x, y, 2.76), (90, 0, 0), sides=12, bevel=0.02, seg=1, paint=STEEL))
    o.append(pipe([(out + s * 0.08, 0.85, 3.62), (out + s * 0.24, 0.85, 3.72), (out + s * 0.24, 1.45, 3.72), (out + s * 0.08, 1.45, 3.62)], 0.035, 7, MARK, bend=2))
    # The ram that shuts it.
    for y in (0.62, 1.52):
        o.append(piston((out + s * 0.1, y, 2.84), (out + s * 0.12, y, 3.5), 0.055, 0.5))
    return part("wing_l" if s < 0 else "wing_r", o, (x, AT["wing"][1], AT["wing"][2]))


def throat():
    """The weak spot: light under a grate, between two shafts that chew (`mixer`, turned by code)."""
    o = [box((1.62, 2.26, 0.16), (0, 1.12, 2.42), bevel=0.04, seg=1, paint=GLOW, glow=1.0)]
    for s in (-1, 1):
        o.append(box((0.1, 2.36, 0.4), (s * 0.82, 1.12, 2.5), bevel=0.03, seg=1, paint=HULL))
        o.append(box((1.7, 0.1, 0.4), (0, 1.12 + s * 1.16, 2.5), bevel=0.03, seg=1, paint=HULL))
    for y in row(6, 0.3, 1.94):
        o.append(box((1.6, 0.07, 0.1), (0, y, 2.52), bevel=0.015, seg=1, paint=HULL))
    o.append(box((0.12, 2.3, 0.2), (0, 1.12, 2.5), bevel=0.03, seg=1, paint=PLATE))
    return part("throat", o, AT["throat"])


def mixer():
    """One chewing shaft with teeth set in a spiral. Along X, like everything the skin turns; code lays it along the hopper."""
    o = [cyl(0.12, 2.24, (0, 0, 0), (0, 90, 0), sides=12, bevel=0.0, paint=STEEL)]
    for i in range(12):
        t = box((0.12, 0.13, 0.3), (0, 0, 0.21), bevel=0.02, seg=1, taper=(0.6, 0.5), paint=STEEL if i % 3 else ACCENT)
        u = copy(t, rot=(0, 180, 0))
        t = join([t, u], "tooth")
        t.data.transform(Matrix.Rotation(math.radians(38 * i), 4, "X"))
        t.data.transform(Matrix.Translation(Vector((-1.0 + 2.0 * i / 11, 0, 0))))
        o.append(t)
    return part("mixer", o)


def mould():
    """The tower the wall comes out of: a feed bowl on top, a tall slit behind, shakers at its sides."""
    o = []
    y0, y1 = -2.5, -3.85
    # Two side plates, a front wall, a roof: the slit between them is as wide as the wall.
    for s in (-1, 1):
        pts = [(y0, 0.34), (y1 + 0.18, 0.22), (y1, 0.4), (y1, 3.1), (y1 + 0.35, 3.75), (y0, 3.75)]
        o.append(side(pts, 0.26, s * 0.66 - 0.13, bevel=0.045, paint=HULL))
        o.append(side([(y0 - 0.2, 0.7), (y1 + 0.22, 0.7), (y1 + 0.22, 1.7), (y0 - 0.2, 1.7)], 0.07, s * 0.80 - 0.035, bevel=0.02, seg=1, paint=PLATE))
        o.append(side([(y0 - 0.2, 1.86), (y1 + 0.22, 1.86), (y1 + 0.22, 2.9), (y0 - 0.2, 2.9)], 0.07, s * 0.80 - 0.035, bevel=0.02, seg=1, paint=ACCENT))
        o.append(hazard(3.0, 0.2, (s * 0.66, y1 - 0.012, 1.72), (90, -90, 0), 11))
        # Shakers: a drum on each side, on springs.
        for z in (1.2, 2.4):
            o.append(cyl(0.16, 0.5, (s * 0.92, -3.15, z), (90, 0, 0), sides=14, bevel=0.03, seg=1, paint=STEEL))
            o.append(box((0.12, 0.3, 0.4), (s * 0.84, -3.15, z), bevel=0.02, seg=1, paint=HULL))
        o.append(piston((s * 0.86, -2.72, 0.75), (s * 0.86, -2.72, 2.9), 0.075, 0.5))
        o.append(box((0.2, 1.2, 0.12), (s * 0.66, -3.15, 0.2), bevel=0.03, seg=1, paint=STEEL))
    o.append(box((1.3, 0.2, 3.3), (0, y0 - 0.06, 2.05), bevel=0.04, seg=1, paint=PLATE))
    for z in (0.9, 1.7, 2.5, 3.3):
        o.append(box((1.24, 0.16, 0.14), (0, y0 + 0.08, z), bevel=0.02, seg=1, paint=HULL))
    # What is in it: wet concrete, coming.
    o.append(box((1.02, 1.0, 2.7), (0, -3.1, 1.75), bevel=0.05, seg=1, paint=CEMENT))
    for z, w in ((0.62, 0.9), (1.4, 0.96), (2.3, 0.84)):
        o.append(box((w, 0.1, 0.3), (0, -3.62, z), bevel=0.045, seg=1, paint=CEMENT))
    # The bowl: a funnel with a lip, teeth inside, and a hose over its edge.
    o.append(loft([(0.0, rrect(1.24, 0.98, 0.14, 2)), (0.5, rrect(1.82, 1.38, 0.2, 2)), (0.6, rrect(1.82, 1.38, 0.2, 2))], bevel=0.02, seg=1, paint=PLATE))
    move(o[-1], rot=(90, 0, 0))
    move(o[-1], (0, -3.15, 3.68))
    o.append(box((1.6, 1.16, 0.05), (0, -3.15, 4.27), bevel=0, paint=CEMENT))
    for s in (-1, 1):
        o.append(box((0.1, 1.4, 0.12), (s * 0.9, -3.15, 4.26), bevel=0.025, seg=1, paint=ACCENT))
        o.append(box((1.86, 0.1, 0.12), (0, -3.15 + s * 0.68, 4.26), bevel=0.025, seg=1, paint=ACCENT))
    for x, h in ((-0.5, 0.34), (0.1, 0.5), (0.62, 0.26)):
        o.append(box((0.22, 0.05, h), (x, -3.85, 4.12 - h / 2), (14, 0, 0), bevel=0.02, seg=1, taper=(1.4, 1), paint=CEMENT))
    # Rungs up the back, on the right cheek.
    for z in (0.7, 1.1, 1.5, 1.9, 2.3, 2.7):
        o.append(rung(0.66, y1 - 0.02, z, 0.2, "y"))
    return part("mould", o, AT["mould"])


def head():
    """No cab, no driver: a slit with a hard light behind it, two horns, a mast."""
    o = [cyl(0.24, 0.2, (0, -0.75, 4.2), sides=16, bevel=0.03, seg=1, paint=STEEL)]
    o.append(loft([(-1.12, octa(1.2, 0.46, 0.12, cz=4.5)), (-0.98, octa(1.44, 0.58, 0.14, cz=4.5)), (-0.6, octa(1.5, 0.6, 0.14, cz=4.5)),
                   (-0.42, octa(1.4, 0.42, 0.1, cz=4.44))], bevel=0.035, groove=0.03, depth=-0.02, paint=PLATE))
    # The brow hangs over the slit.
    o.append(plate([(-0.78, -0.95), (0.78, -0.95), (0.86, -0.42), (0.6, -0.22), (-0.6, -0.22), (-0.86, -0.42)], 0.1, (0, 0, 4.76), bevel=0.03, paint=ACCENT))
    o.append(box((1.2, 0.08, 0.15), (0, -0.415, 4.5), bevel=0.02, seg=1, paint=GLOW, glow=1.0, group=WARM))
    for x in (-0.36, 0.0, 0.36):
        o.append(box((0.05, 0.06, 0.2), (x, -0.37, 4.5), bevel=0.01, seg=1, paint=HULL))
    o.append(box((1.3, 0.14, 0.12), (0, -0.4, 4.32), bevel=0.03, seg=1, paint=HULL))
    for s in (-1, 1):
        # Horns.
        h = lathe([(0.05, 0.0), (0.07, 0.16), (0.12, 0.28), (0.19, 0.36), (0.16, 0.36), (0.06, 0.2), (0.03, 0.02)], 14, paint=STEEL, closed=True, smooth=50)
        o.append(move(h, (s * 0.88, -0.86, 4.52), (-90, 0, 0)))
        o.append(box((0.18, 0.12, 0.1), (s * 0.78, -0.86, 4.52), bevel=0.02, seg=1, paint=HULL))
        o.append(pipe([(s * 0.4, -1.08, 4.4), (s * 0.45, -1.25, 4.25), (s * 0.3, -1.2, 4.02), (s * 0.2, -0.95, 3.98)], 0.035, 6))
    # A handle at the back, a mast, a beacon.
    o.append(pipe([(-0.3, -1.1, 4.62), (-0.3, -1.22, 4.72), (0.3, -1.22, 4.72), (0.3, -1.1, 4.62)], 0.03, 7, MARK, bend=2))
    o.append(pipe([(0.55, -0.95, 4.8), (0.56, -0.97, 5.2), (0.6, -1.02, 5.62)], 0.018, 5, STEEL))
    o.append(cyl(0.1, 0.16, (-0.5, -0.85, 4.9), sides=12, bevel=0.03, seg=1, paint=GLOW, glow=0.5, group=WARM))
    o.append(cyl(0.13, 0.05, (-0.5, -0.85, 4.83), sides=12, bevel=0.01, seg=1, paint=HULL))
    return part("head", o, AT["head"])


def stack():
    """An exhaust: a burnt pipe in a shield with holes, cut slantwise at the top, with a flap."""
    x, y, z = AT["stack"]
    o = [cyl(0.15, 1.44, (0, 0, 0.02), sides=16, bevel=0.0, paint=STEEL),
         cyl(0.22, 0.16, (0, 0, -0.68), sides=16, bevel=0.03, seg=1, paint=PLATE)]
    for k in range(5):
        a = math.radians(90 + 60 * (k - 2))
        o.append(box((0.17, 0.03, 0.82), (0.21 * math.cos(a), 0.21 * math.sin(a), -0.08), (0, 0, math.degrees(a) + 90), bevel=0.01, seg=1, paint=HULL))
    for zz in (-0.42, 0.24):
        o.append(cyl(0.235, 0.06, (0, 0, zz), sides=16, bevel=0.012, seg=1, paint=STEEL))
    o.append(lathe([(0.12, 0.62), (0.19, 0.62), (0.21, 0.74), (0.17, 0.78), (0.12, 0.74)], 16, paint=HULL, closed=True, bevel=0.0))
    o.append(cyl(0.12, 0.02, (0, 0, 0.68), sides=14, bevel=0, paint=RUBBER))
    o.append(cyl(0.2, 0.03, (0, -0.1, 0.92), (38, 0, 0), sides=14, bevel=0.008, seg=1, paint=PLATE))
    o.append(box((0.06, 0.08, 0.2), (0, -0.2, 0.78), bevel=0.01, seg=1, paint=HULL))
    ob = part("stack", o)
    from kit import _parts
    _parts["stack"] = (ob, Vector((x, y, z)), None)
    ob["at"] = [x, y, z]
    return ob


# ---------------------------------------------------------------------------- pieces that code sets out many times


def shoe():
    """One link of a track, 1.0 wide, 0.40 long, its outside looking down (-Z), its middle at the origin."""
    o = [box((1.0, 0.36, 0.07), (0, 0, 0.0), bevel=0.012, seg=1, paint=PLATE),
         box((1.0, 0.07, 0.1), (0, -0.06, -0.05), bevel=0.015, seg=1, taper=(1, 1.5), paint=STEEL),
         box((0.2, 0.16, 0.13), (0, 0, 0.09), bevel=0.015, seg=1, taper=(0.7, 0.6), paint=STEEL)]
    for s in (-1, 1):
        o.append(cyl(0.045, 0.3, (s * 0.3, 0.19, 0.0), (0, 90, 0), sides=6, bevel=0, paint=STEEL))
    return part("shoe", o)


def sprocket():
    o = []
    for s in (-1, 1):
        o.append(cyl(0.56, 0.12, (s * 0.24, 0, 0), (0, 90, 0), sides=20, bevel=0.025, seg=1, paint=HULL))
        for k in range(10):
            t = box((0.1, 0.16, 0.16), (0, 0, 0.6), bevel=0.02, seg=1, taper=(1, 0.5), paint=STEEL)
            t.data.transform(Matrix.Rotation(math.radians(36 * k), 4, "X"))
            t.data.transform(Matrix.Translation(Vector((s * 0.24, 0, 0))))
            o.append(t)
        for k in range(5):
            t = box((0.05, 0.2, 0.24), (0, 0, 0.36), bevel=0.02, seg=1, paint=ACCENT)
            t.data.transform(Matrix.Rotation(math.radians(72 * k), 4, "X"))
            t.data.transform(Matrix.Translation(Vector((s * 0.31, 0, 0))))
            o.append(t)
        o.append(cyl(0.2, 0.1, (s * 0.36, 0, 0), (0, 90, 0), sides=14, bevel=0.03, seg=1, paint=STEEL))
    o.append(cyl(0.24, 0.5, (0, 0, 0), (0, 90, 0), sides=14, bevel=0.0, paint=PLATE))
    return part("sprocket", o)


def roller():
    o = []
    for s in (-1, 1):
        o.append(cyl(0.29, 0.2, (s * 0.24, 0, 0), (0, 90, 0), sides=16, bevel=0.03, seg=1, paint=RUBBER))
        o.append(cyl(0.2, 0.22, (s * 0.25, 0, 0), (0, 90, 0), sides=12, bevel=0.02, seg=1, paint=PLATE))
        o.append(cyl(0.09, 0.28, (s * 0.26, 0, 0), (0, 90, 0), sides=8, bevel=0.02, seg=1, paint=STEEL))
    return part("roller", o)


def swing_chain():
    o = chain(1.1, 0.05)
    o.append(pipe([(0, 0, -1.1), (0.02, 0, -1.26), (0.17, 0, -1.4), (0.12, 0, -1.58), (-0.07, 0, -1.6), (-0.17, 0, -1.48)], 0.05, 7, STEEL, bend=4))
    return part("swing_chain", o)


def swing_hose():
    """A slack hose, both ends beside each other along Y."""
    o = [pipe([(0, 0.42, 0), (0, 0.4, -0.35), (0, 0.16, -0.66), (0, -0.16, -0.66), (0, -0.4, -0.35), (0, -0.42, 0)], 0.055, 8, bend=4)]
    for s in (-1, 1):
        o.append(cyl(0.085, 0.14, (0, s * 0.42, 0.01), sides=10, bevel=0.015, seg=1, paint=STEEL))
    return part("swing_hose", o)


WHOLE = [hull, lambda: track(-1), lambda: track(1), fork, drum, lambda: wing(-1), lambda: wing(1), throat, mould, head, stack]
SMALL = [mixer, shoe, sprocket, roller, swing_chain, swing_hose]


def loop(i, n=34, r=0.80, half=2.1):
    """Place and turn of a shoe on the belt: `y` along, `z` up from the middle of the track, degrees about X."""
    whole = 4 * half + math.tau * r
    s = (i / n) * whole
    if s < 2 * half:
        return -half + s, -r, 0.0
    s -= 2 * half
    if s < math.pi * r:
        a = s / r
        return half + r * math.sin(a), -r * math.cos(a), math.degrees(a)
    s -= math.pi * r
    if s < 2 * half:
        return half - s, r, 180.0
    s -= 2 * half
    a = s / r
    return -half - r * math.sin(a), r * math.cos(a), 180 + math.degrees(a)


def dress(open_=0.55):
    """For the pictures: what code sets out in the game."""
    from kit import _parts
    out = []
    for f in (shoe, sprocket, roller, mixer):
        f()
    def put(name, at, rot):
        src = _parts[name][0]
        ob = copy(src, rot=rot)
        out.append((ob, at))
    for s in (-1, 1):
        for i in range(34):
            y, z, a = loop(i)
            put("shoe", (s * 1.72, -0.25 + y, 0.95 + z), (a, 0, 0))
        for y in (-2.35, 1.85):
            put("sprocket", (s * 1.72, y, 0.95), (0, 0, 0))
        for y in (-1.55, -0.65, 0.25, 1.15):
            put("roller", (s * 1.72, y, 0.42), (0, 0, 0))
        put("mixer", (s * 0.4, 1.12, 2.78), (0, 0, 90 * s))
        w = _parts["wing_l" if s < 0 else "wing_r"][0]
        w.data.transform(Matrix.Rotation(-s * 1.36 * (1.0 - open_), 4, "Y"))
    k = _parts["stack"][0]
    out.append((copy(k), (-1.15, -2.7, 4.35)))
    for name in ("shoe", "sprocket", "roller", "mixer"):
        drop(_parts[name][0])
        del _parts[name]
    for i, (ob, at) in enumerate(out):
        _parts["extra%d" % i] = (ob, Vector(at), None)
    from kit import _place_parts
    _place_parts(True)


VIEWS = {
    "front": dict(view=(0.75, 1.3, 0.42)), "back": dict(view=(-0.9, -1.2, 0.5)), "side": dict(view=(1.6, 0.1, 0.12)),
    "eye": dict(view=(0.35, 1.5, -0.02)), "top": dict(view=(0.25, 0.5, 1.4)),
}

if __name__ == "__main__":
    reset()
    args = sys.argv[1:]
    if args and args[0] == "--look":
        os.makedirs(args[1], exist_ok=True)
        for f in WHOLE:
            f()
        print(sum(tris().values()), tris())
        dress(float(os.environ.get("OPEN", 0.8)))
        for name in (args[2:] or VIEWS):
            preview(os.path.join(args[1], name + ".png"), size=(960, 640), samples=int(os.environ.get("SAMPLES", 6)), zoom=0.82, **VIEWS[name])
        sys.exit()
    from kit import _parts
    x = 0.0
    for f in WHOLE + SMALL:
        # Each piece is baked beside the others, not inside them.
        ob = f()
        w = max(v.co.x for v in ob.data.vertices) - min(v.co.x for v in ob.data.vertices)
        _parts[ob.name] = (ob, Vector((x + w / 2, 0, 0)), None)
        x += w + 3.0
    finish("paver", os.path.join(HERE, ".."), size=int(os.environ.get("SIZE", 2048)), samples=int(os.environ.get("SAMPLES", 12)), ao=0.7, edge=0.03)
    bpy.ops.export_scene.gltf(filepath=os.path.join(HERE, "..", "paver.glb"), export_format="GLB", use_selection=True, export_apply=True, export_yup=True,
                              export_vertex_color="NAME", export_vertex_color_name="Col", export_all_vertex_colors=False, export_animations=False,
                              export_materials="EXPORT")
