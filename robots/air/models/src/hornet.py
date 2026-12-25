"""The Hornet: a big quadcopter with a turret. python hornet.py [preview folder] [--draft]"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *
from kit import _emit

DRAFT = "--draft" in sys.argv
SHOTS = next((a for a in sys.argv[1:] if not a.startswith("--")), "")


# --- helpers for this model ---------------------------------------------------------------------------------


def beam(a, b, w, h, w2=None, h2=None, bevel=0.03, seg=2, paint=HULL, glow=0.0, up=(0, 0, 1), name="beam"):
    """A bevelled bar from a to b; w across, h along `up`, optionally another size at b."""
    a, b = Vector(a), Vector(b)
    d = b - a
    L = d.length
    ob = box((w, h, L), bevel=bevel, seg=seg, taper=((w2 or w) / w, (h2 or h) / h), paint=paint, glow=glow, name=name)
    z = d.normalized()
    x = z.cross(Vector(up)) * -1.0
    if x.length < 1e-4:
        x = Vector((1, 0, 0))
    x.normalize()
    y = z.cross(x).normalized()
    m = Matrix((x, y, z)).transposed().to_4x4()
    m.translation = (a + b) / 2
    ob.data.transform(m)
    return ob


def arc(r0, r1, a0, a1, h, n=8, loc=(0, 0, 0), bevel=0.02, paint=PLATE, top=1.0, name="arc"):
    """A curved plate round Z between two radii and two angles (degrees)."""
    out = [(r1 * math.cos(math.radians(a0 + (a1 - a0) * i / n)), r1 * math.sin(math.radians(a0 + (a1 - a0) * i / n)))
           for i in range(n + 1)]
    inn = [(r0 * math.cos(math.radians(a0 + (a1 - a0) * i / n)), r0 * math.sin(math.radians(a0 + (a1 - a0) * i / n)))
           for i in range(n, -1, -1)]
    return plate(out + inn, h, loc=(loc[0], loc[1], loc[2] - h / 2), bevel=bevel, seg=2, paint=paint, name=name)


def side_plate(pts, x, t, bevel=0.03, paint=PLATE, tilt=0.0):
    """An outline drawn from the side, as (y, z), standing at x and t thick (outwards)."""
    ob = plate([(-p[1], p[0]) for p in pts], t, bevel=bevel, paint=paint)
    # plate's x is -z of the picture and its y is y; turn it up onto its edge.
    move(ob, rot=(0, 90, 0))
    return move(ob, loc=(x, 0, 0), rot=(0, tilt, 0))


reset()
body = []

# --- chest --------------------------------------------------------------------------------------------------
body.append(loft([
    (-0.42, octa(0.74, 0.58, 0.17, cz=0.06)),
    (-0.08, octa(1.26, 0.94, 0.27, cz=0.03)),
    (0.42, octa(1.50, 1.10, 0.33, cz=0.0)),
    (0.82, octa(1.34, 1.00, 0.30, cz=0.0)),
    (1.02, octa(0.92, 0.72, 0.21, cz=0.0)),
], groove=0.035, depth=0.012, bevel=0.03))
# A keel under the chest that the turret hangs from.
body.append(loft([(-0.10, octa(0.62, 0.20, 0.06, cz=-0.49)), (0.10, octa(0.86, 0.30, 0.08, cz=-0.50)),
                  (0.80, octa(0.86, 0.30, 0.08, cz=-0.49)), (0.98, octa(0.54, 0.18, 0.05, cz=-0.42))], bevel=0.02, paint=PLATE))
# Dorsal spine: big to small blocks, front to back.
for i, (y, s) in enumerate(((0.86, 0.8), (0.60, 1.0), (0.33, 1.0))):
    body.append(box((0.30 * s, 0.22, 0.17 * s), (0, y, 0.585 - 0.05 * (i == 0)), (0, 0, 0), bevel=0.035, taper=(0.62, 0.7),
                    shift=(0, -0.03), paint=PLATE))
# Shoulders the arms grow out of.
for y, z, s in ((0.62, 0.10, 1.0), (-0.02, 0.17, 0.92)):
    body.append(both(box((0.40 * s, 0.50 * s, 0.50 * s), (0.70 if s == 1.0 else 0.62, y, z), (0, 0, 0), bevel=0.07, seg=2,
                         taper=(0.72, 0.8), paint=PLATE)))
# Chest cheeks: a big armour plate each side, with an intake behind it.
cheek = side_plate([(0.92, 0.02), (0.72, -0.30), (0.30, -0.36), (0.22, -0.10), (0.40, 0.02)], 0.0, 0.07, bevel=0.022)
move(cheek, loc=(0.695, 0.0, -0.02), rot=(0, 14, 0))
body.append(both(cheek))
v = vent((0.36, 0.26, 0.10), n=4, frame=PLATE)
move(v, rot=(0, 90, 0))
move(v, loc=(0.66, 0.02, -0.20), rot=(0, 18, -14))
body.append(both(v))

# --- head ---------------------------------------------------------------------------------------------------
# A dark core with an upper and a lower shell: the gap between them is the sensor slit.
body.append(loft([(0.92, octa(0.86, 0.60, 0.16, cz=0.0)), (1.26, octa(0.92, 0.50, 0.16, cz=0.02)),
                  (1.56, octa(0.62, 0.28, 0.10, cz=0.0))], bevel=0.015, paint=RUBBER))
brow = loft([(0.90, octa(0.94, 0.30, 0.13, cz=0.27)), (1.22, octa(1.08, 0.27, 0.12, cz=0.265)),
             (1.58, octa(0.82, 0.15, 0.06, cz=0.17)), (1.72, octa(0.60, 0.08, 0.03, cz=0.125))], bevel=0.022, groove=0.028,
            depth=0.01)
body.append(brow)
jaw = loft([(0.90, octa(0.90, 0.34, 0.14, cz=-0.22)), (1.24, octa(1.02, 0.32, 0.13, cz=-0.21)),
            (1.60, octa(0.74, 0.18, 0.07, cz=-0.15)), (1.80, octa(0.46, 0.09, 0.03, cz=-0.12))], bevel=0.022, groove=0.028, depth=0.01,
           paint=PLATE)
body.append(jaw)
# Mandibles: thick hooked plates that make the head a wasp's.
mand = side_plate([(1.10, -0.10), (1.46, -0.06), (1.80, -0.16), (1.98, -0.36), (1.76, -0.30), (1.50, -0.33), (1.20, -0.36)],
                  0.0, 0.11, bevel=0.028, paint=HULL)
move(mand, loc=(0.40, 0, 0), rot=(0, 8, 7))
body.append(both(mand))
# Sensor slit: a row of small dead lenses in the dark.
for x in (-0.26, 0.0, 0.26):
    body.append(cyl(0.060 if x else 0.075, 0.10, (x, 1.50 if x else 1.545, 0.03), (90, 0, 0), sides=14, bevel=0.012, seg=1, paint=STEEL))
    body.append(cyl(0.040 if x else 0.052, 0.10, (x, 1.515 if x else 1.56, 0.03), (90, 0, 0), sides=14, bevel=0.01, seg=1, paint=RUBBER))
# Two swept sensor blades on top.
blade = side_plate([(1.12, 0.36), (1.02, 0.40), (0.62, 0.74), (0.52, 0.74), (0.70, 0.46), (0.82, 0.34)], 0.0, 0.06, bevel=0.018, paint=HULL)
move(blade, loc=(0.27, 0, 0.0), rot=(0, 16, 0))
body.append(both(blade))
# Off-white flash on the brow, the pattern of the abdomen repeated once.
body.append(both(box((0.30, 0.10, 0.03), (0.30, 1.20, 0.405), (-4, 6, -12), bevel=0.01, seg=1, paint=MARK)))

# --- waist and battery bed ----------------------------------------------------------------------------------
body.append(loft([(-0.66, octa(0.62, 0.50, 0.14, cz=0.02)), (-0.36, octa(0.66, 0.52, 0.14, cz=0.05))], bevel=0.02, paint=RUBBER))
for i in range(3):
    body.append(loft([(-0.62 + i * 0.085, octa(0.70, 0.58, 0.16, cz=0.03)), (-0.575 + i * 0.085, octa(0.70, 0.58, 0.16, cz=0.03))],
                     bevel=0.012, seg=1, paint=STEEL))
bed_y, bed_z = -0.30, 0.50
body.append(box((0.74, 0.98, 0.16), (0, bed_y, bed_z - 0.09), bevel=0.03, paint=HULL))
for sx in (-1, 1):
    body.append(box((0.09, 0.98, 0.20), (sx * 0.345, bed_y, bed_z + 0.02), bevel=0.022, taper=(0.8, 0.96), paint=PLATE))
body.append(box((0.74, 0.09, 0.19), (0, bed_y - 0.46, bed_z + 0.02), bevel=0.022, paint=PLATE))
body.append(box((0.74, 0.10, 0.19), (0, bed_y + 0.45, bed_z + 0.02), bevel=0.022, paint=PLATE))
body.append(both(pipe([(0.36, -0.62, 0.42), (0.52, -0.55, 0.30), (0.50, -0.42, 0.10), (0.42, -0.60, -0.06)], 0.035, bend=5)))
body.append(both(pipe([(0.38, 0.02, 0.50), (0.50, 0.06, 0.58), (0.60, 0.22, 0.52), (0.62, 0.34, 0.40)], 0.028, bend=5)))

# --- abdomen: overlapping rings, dark and off-white ---------------------------------------------------------
rings = [  # y front, length, w, h, centre z, paint: the off-white ones stand proud, so they show from any side
    (-0.62, 0.22, 0.92, 0.72, 0.02, HULL),
    (-0.80, 0.17, 1.02, 0.82, 0.00, MARK),
    (-0.95, 0.24, 1.08, 0.86, -0.02, HULL),
    (-1.15, 0.17, 1.05, 0.84, -0.03, MARK),
    (-1.30, 0.22, 1.00, 0.79, -0.03, HULL),
    (-1.48, 0.15, 0.89, 0.71, -0.02, MARK),
    (-1.61, 0.22, 0.80, 0.63, -0.01, HULL),
]
for y, L, w, h, cz, p in rings:
    c = 0.24 * w
    body.append(loft([(y - L, octa(w * 0.90, h * 0.90, c * 0.9, cz=cz + 0.005)), (y - L * 0.35, octa(w, h, c, cz=cz)),
                      (y, octa(w * 0.965, h * 0.965, c, cz=cz))], bevel=0.022, seg=2, paint=p))
# Tail: a blunt block with vents and a short thick sting.
body.append(loft([(-2.02, octa(0.40, 0.34, 0.09, cz=0.03)), (-1.80, octa(0.62, 0.52, 0.14, cz=0.01))], bevel=0.025, paint=PLATE))
tv = vent((0.30, 0.24, 0.08), n=4, frame=HULL)
move(tv, rot=(90, 0, 0))
body.append(move(tv, loc=(0, -2.02, 0.03)))
body.append(cyl(0.085, 0.42, (0, -2.02, -0.17), (62, 0, 0), r2=0.02, sides=10, bevel=0.01, seg=1, paint=STEEL))
body.append(cyl(0.12, 0.14, (0, -1.86, -0.10), (62, 0, 0), sides=12, bevel=0.02, seg=1, paint=HULL))
# Back fins either side of the tail: they turn a barrel into an insect.
fin = side_plate([(-1.36, 0.26), (-1.66, 0.58), (-1.86, 0.60), (-1.74, 0.30), (-1.62, 0.14)], 0.0, 0.05, bevel=0.016)
move(fin, loc=(0.24, 0, 0), rot=(0, 22, 0))
body.append(both(fin))

# --- arms ---------------------------------------------------------------------------------------------------
PODS = {"FL": (-2.05, 1.28, 0.40), "FR": (2.05, 1.28, 0.40), "BL": (-2.05, -1.38, 0.54), "BR": (2.05, -1.38, 0.54)}


def arm(root, pod):
    """A tapered beam under the duct to the motor, armour on its thick end, a strut and a hose below."""
    r, p = Vector(root), Vector(pod)
    end = Vector((p.x, p.y, p.z - 0.27))
    d = (end - r).normalized()
    tip = end - d * 0.19
    side = d.cross(Vector((0, 0, 1))).normalized()
    obs = [beam(r - d * 0.10, tip, 0.30, 0.25, 0.19, 0.17, bevel=0.03, paint=HULL)]
    obs.append(beam(r + d * 0.02, r + d * 0.50, 0.40, 0.34, 0.31, 0.25, bevel=0.045, paint=PLATE))
    obs.append(beam(r + d * 0.62, r + d * 0.72, 0.30, 0.25, 0.29, 0.24, bevel=0.018, seg=1, paint=STEEL))
    obs.append(beam(r + d * 0.98, r + d * 1.06, 0.265, 0.225, 0.26, 0.22, bevel=0.018, seg=1, paint=STEEL))
    # Lower strut: root low on the chest, up to two thirds of the arm.
    low = r + Vector((-0.10 if r.x > 0 else 0.10, 0, -0.34))
    obs.append(beam(low, r + d * 0.96 + Vector((0, 0, -0.10)), 0.10, 0.10, bevel=0.022, paint=STEEL))
    q0 = r + side * 0.17 + d * 0.05 + Vector((0, 0, 0.10))
    obs.append(pipe([q0, q0 + d * 0.38 + Vector((0, 0, 0.10)), q0 + d * 0.85 - side * 0.04 + Vector((0, 0, -0.03)),
                     tip + side * 0.08 + Vector((0, 0, 0.05))], 0.030, bend=5))
    return obs


for k, p in PODS.items():
    sx = 1 if p[0] > 0 else -1
    body += arm((sx * 0.74, 0.66, 0.10) if k[0] == "F" else (sx * 0.66, -0.06, 0.18), p)

# --- legs: short, thick, folded under -----------------------------------------------------------------------
for y0, fwd in ((0.84, 0.30), (0.02, -0.34)):
    hip = (0.50, y0, -0.40)
    knee = (0.80, y0 + fwd * 0.75, -0.62)
    ank = (0.62, y0 + fwd * 1.75, -0.82)
    toe = (0.50, y0 + fwd * 2.25, -0.80)
    leg = [cyl(0.115, 0.20, hip, (0, 90, 0), sides=14, bevel=0.022, seg=1, paint=STEEL),
           beam(hip, knee, 0.17, 0.17, 0.13, 0.13, bevel=0.03, paint=PLATE),
           cyl(0.085, 0.17, knee, (90, 0, 0), sides=12, bevel=0.018, seg=1, paint=STEEL),
           beam(knee, ank, 0.12, 0.12, 0.08, 0.08, bevel=0.022, paint=HULL),
           beam(ank, toe, 0.09, 0.09, 0.03, 0.03, bevel=0.012, seg=1, paint=STEEL)]
    body.append(both(join(leg, "leg")))

# --- rocket boxes under the rear shoulders ------------------------------------------------------------------
TUBES = []
rb = [box((0.36, 0.74, 0.22), (0.72, -0.16, -0.24), (0, -8, 0), bevel=0.035, paint=HULL)]
for dx in (-0.085, 0.085):
    rb.append(cyl(0.070, 0.08, (0.72 + dx, 0.22, -0.24), (90, 0, 0), sides=14, bevel=0.012, seg=1, paint=PLATE))
    rb.append(cyl(0.052, 0.10, (0.72 + dx, 0.235, -0.24), (90, 0, 0), sides=14, bevel=0.0, seg=1, paint=RUBBER))
rb.append(box((0.38, 0.06, 0.24), (0.72, -0.02, -0.24), (0, -8, 0), bevel=0.014, seg=1, paint=MARK))
body.append(both(join(rb, "rockets")))

# --- side jets: what throws it aside when it dodges ----------------------------------------------------------
jet = [box((0.16, 0.34, 0.24), (0.80, 0.30, 0.05), (0, 0, 0), bevel=0.035, taper=(0.8, 0.86), paint=PLATE)]
for dy in (-0.075, 0.075):
    jet.append(cyl(0.058, 0.10, (0.885, 0.30 + dy, 0.05), (0, 90, 0), r2=0.068, sides=14, bevel=0.01, seg=1, paint=STEEL))
    jet.append(cyl(0.046, 0.02, (0.930, 0.30 + dy, 0.05), (0, 90, 0), sides=12, bevel=0.0, paint=RUBBER))
body.append(both(join(jet, "jets")))

# --- belly: what the player sees most ------------------------------------------------------------------------
# Two chevrons like a wasp's throat, and ribs between the legs.
for y, w in ((1.30, 0.30), (1.16, 0.36)):
    body.append(both(box((w, 0.075, 0.03), (w * 0.42, y - 0.05, -0.382), (4, 5, -24), bevel=0.008, seg=1, paint=MARK)))
body.append(both(box((0.055, 0.62, 0.10), (0.30, 0.44, -0.655), bevel=0.018, seg=1, paint=HULL)))
for y in (0.14, -0.02):
    body.append(box((0.52, 0.05, 0.05), (0, y, -0.655), bevel=0.012, seg=1, paint=STEEL))

# --- small things -------------------------------------------------------------------------------------------
body.append(bolts([(sx * 0.345, bed_y + dy, bed_z + 0.125) for sx in (-1, 1) for dy in (-0.40, -0.13, 0.14, 0.40)], 0.022, 0.02))
body.append(both(bolts([(0.835, y, 0.10) for y in (0.50, 0.74)], 0.026, 0.02, axis="X")))
part("Body", body)

# --- battery and its lid ------------------------------------------------------------------------------------
cells = [box((0.56, 0.78, 0.06), (0, bed_y, bed_z + 0.005), bevel=0.012, seg=1, paint=RUBBER)]
for x in (-0.18, 0.0, 0.18):
    cells.append(cyl(0.080, 0.70, (x, bed_y, bed_z + 0.055), (90, 0, 0), sides=14, bevel=0.02, seg=1, glow=1.0))
for y in (-0.24, 0.0, 0.24):
    cells.append(box((0.58, 0.055, 0.10), (0, bed_y + y, bed_z + 0.085), bevel=0.014, seg=1, paint=STEEL))
part("Battery", cells, origin=(0, bed_y, bed_z))
hinge = (0, bed_y + 0.44, bed_z + 0.135)
lid = [box((0.62, 0.90, 0.075), (0, bed_y - 0.005, bed_z + 0.165), bevel=0.028, taper=(0.86, 0.93), paint=PLATE),
       box((0.34, 0.60, 0.05), (0, bed_y - 0.02, bed_z + 0.215), bevel=0.02, taper=(0.8, 0.9), paint=HULL),
       box((0.60, 0.07, 0.02), (0, bed_y - 0.33, bed_z + 0.205), bevel=0.006, seg=1, paint=MARK),
       cyl(0.045, 0.58, hinge, (0, 90, 0), sides=12, bevel=0.01, seg=1, paint=STEEL)]
part("Hatch", lid, origin=hinge)

# --- one pod and one rotor, used four times (the arm comes in along -X) -------------------------------------
pod = [lathe([(1.020, -0.17), (1.020, 0.09), (1.040, 0.165), (1.085, 0.205), (1.130, 0.185), (1.150, 0.125), (1.150, -0.11),
              (1.110, -0.195), (1.050, -0.205)], sides=40, closed=True, paint=HULL, smooth=50)]
for a0, a1, p in ((-52, 52, PLATE), (68, 128, PLATE), (-128, -68, PLATE), (144, 216, PLATE)):
    pod.append(arc(1.135, 1.205, a0, a1, 0.24, n=max(4, int((a1 - a0) / 11)), loc=(0, 0, -0.01), bevel=0.022, paint=p))
pod.append(arc(1.20, 1.216, -30, 30, 0.10, n=6, loc=(0, 0, 0.0), bevel=0.0, paint=MARK))
for a in (45, 135, 225, 315):
    ca, sa = math.cos(math.radians(a)), math.sin(math.radians(a))
    pod.append(beam((0.18 * ca, 0.18 * sa, -0.12), (1.06 * ca, 1.06 * sa, -0.12), 0.075, 0.13, 0.055, 0.10, bevel=0.018, seg=1, paint=PLATE))
pod.append(lathe([(0.0, -0.44), (0.12, -0.43), (0.19, -0.38), (0.225, -0.30), (0.235, -0.16), (0.225, -0.05), (0.19, 0.0), (0.0, 0.0)],
                 sides=20, paint=HULL, smooth=40))
pod.append(lathe([(0.235, -0.36), (0.262, -0.34), (0.262, -0.20), (0.235, -0.18)], sides=20, closed=True, paint=STEEL, smooth=40))
# The weak spot: a glowing cap above and below the motor, so it shows from the street and from the air.
pod.append(lathe([(0.0, -0.500), (0.075, -0.492), (0.130, -0.462), (0.150, -0.415), (0.0, -0.405)], sides=18, glow=1.0, smooth=50))
pod.append(lathe([(0.185, 0.105), (0.175, 0.165), (0.120, 0.225), (0.055, 0.248), (0.0, 0.252)], sides=18, glow=1.0, smooth=50))
pod.append(cyl(0.10, 0.12, (0, 0, 0.05), sides=14, bevel=0.0, paint=STEEL))
P = (6.0, 0, 0)
move(pod[0], (0, 0, 0))
part("Pod", [move(o, P) for o in pod], origin=P)

rot = []
for i in range(5):
    secs = []
    for y, ch, th, tw in ((0.13, 0.13, 0.050, 34), (0.30, 0.205, 0.040, 27), (0.62, 0.190, 0.028, 18), (0.985, 0.135, 0.016, 11)):
        c, s = math.cos(math.radians(tw)), math.sin(math.radians(tw))
        pts = [(ch * 0.50, 0.0), (ch * 0.22, th * 0.5), (-ch * 0.30, th * 0.42), (-ch * 0.5, 0.0), (-ch * 0.30, -th * 0.42), (ch * 0.22, -th * 0.5)]
        secs.append((y, [(px * c + pz * s, -px * s + pz * c) for px, pz in pts]))
    b = loft(secs, bevel=0.0, paint=STEEL, smooth=50)
    tipb = loft([(0.90, [(q[0] * 1.03, q[1] * 1.25) for q in secs[3][1]]), (0.945, [(q[0] * 1.02, q[1] * 1.25) for q in secs[3][1]])],
                bevel=0.0, paint=MARK, smooth=50)
    rot.append(move(join([b, tipb], "blade"), rot=(0, 0, 72 * i)))
rot.append(cyl(0.165, 0.10, (0, 0, 0.0), sides=18, bevel=0.022, seg=2, paint=PLATE))
R = (6.0, 4.0, 0)
part("Rotor", [move(o, R) for o in rot], origin=R)

# --- turret -------------------------------------------------------------------------------------------------
yaw_at = (0, 0.46, -0.64)
ty = [lathe([(0.0, 0.03), (0.40, 0.03), (0.42, 0.0), (0.42, -0.07), (0.36, -0.12), (0.0, -0.12)], sides=28, loc=yaw_at, paint=HULL, smooth=30),
      lathe([(0.425, 0.0), (0.455, -0.015), (0.455, -0.055), (0.425, -0.07)], sides=28, closed=True, loc=yaw_at, paint=STEEL, smooth=30)]
piv = (0, 0.46, -1.02)
cheekp = side_plate([(0.70, -0.72), (0.72, -0.92), (0.60, -1.16), (0.36, -1.18), (0.22, -0.98), (0.22, -0.72)], 0.0, 0.09, bevel=0.024, paint=PLATE)
ty.append(both(move(cheekp, loc=(0.255, 0, 0))))
ty.append(both(cyl(0.12, 0.05, (0.365, piv[1], piv[2]), (0, 90, 0), sides=18, bevel=0.014, seg=1, paint=STEEL)))
ty.append(box((0.46, 0.44, 0.10), (0, 0.44, -0.775), bevel=0.02, paint=HULL))
part("TurretYaw", ty, origin=yaw_at)

tp = [box((0.40, 0.56, 0.30), (0, 0.43, piv[2]), bevel=0.04, taper=(0.86, 0.9), paint=HULL),
      cyl(0.075, 0.52, piv, (0, 90, 0), sides=16, bevel=0.0, paint=STEEL),
      cyl(0.215, 0.32, (0, 0.18, -1.14), (0, 90, 0), sides=22, bevel=0.025, paint=PLATE),
      cyl(0.225, 0.05, (0, 0.18, -1.14), (0, 90, 0), sides=22, bevel=0.012, seg=1, paint=MARK),
      box((0.44, 0.16, 0.24), (0, 0.72, piv[2]), bevel=0.03, paint=PLATE),
      # The aiming lens sits between the barrels, a little under them.
      box((0.13, 0.22, 0.12), (0, 0.84, -1.13), bevel=0.02, paint=HULL),
      cyl(0.042, 0.05, (0, 0.96, -1.13), (90, 0, 0), sides=14, bevel=0.01, seg=1, paint=STEEL),
      cyl(0.028, 0.05, (0, 0.972, -1.13), (90, 0, 0), sides=12, bevel=0.0, paint=RUBBER)]
part("TurretPitch", tp, origin=piv)

ba = []
for sx in (-1, 1):
    x = 0.12 * sx
    ba.append(cyl(0.080, 0.44, (x, 1.00, -1.00), (90, 0, 0), sides=16, bevel=0.016, seg=1, paint=PLATE))
    for k in range(3):
        ba.append(cyl(0.092, 0.035, (x, 0.88 + 0.115 * k, -1.00), (90, 0, 0), sides=16, bevel=0.010, seg=1, paint=HULL))
    ba.append(cyl(0.046, 1.30, (x, 1.42, -1.00), (90, 0, 0), sides=14, bevel=0.0, paint=STEEL))
    ba.append(cyl(0.070, 0.20, (x, 2.02, -1.00), (90, 0, 0), sides=14, bevel=0.016, seg=1, paint=HULL))
    ba.append(cyl(0.036, 0.02, (x, 2.122, -1.00), (90, 0, 0), sides=12, bevel=0.0, paint=RUBBER))
ba.append(box((0.30, 0.07, 0.09), (0, 1.62, -1.00), bevel=0.018, seg=1, paint=HULL))
part("Barrels", ba, origin=piv)

# --- a rocket ----------------------------------------------------------------------------------------------
K = (6.0, 8.0, 0)
rk = [cyl(0.105, 0.78, rot=(90, 0, 0), sides=16, bevel=0.0, paint=PLATE),
      cyl(0.105, 0.26, (0, 0.52, 0), (-90, 0, 0), r2=0.035, sides=16, bevel=0.012, seg=1, paint=HULL),
      cyl(0.112, 0.07, (0, 0.30, 0), (90, 0, 0), sides=16, bevel=0.01, seg=1, paint=MARK),
      cyl(0.080, 0.08, (0, -0.42, 0), (90, 0, 0), sides=14, bevel=0.012, seg=1, paint=STEEL)]
for i in range(4):
    f = side_plate([(-0.12, 0.09), (-0.30, 0.25), (-0.42, 0.25), (-0.38, 0.09)], -0.014, 0.028, bevel=0.007, paint=HULL)
    rk.append(move(f, rot=(0, 90 * i + 45, 0)))
part("Rocket", [move(o, K) for o in rk], origin=K)

t = tris()
print("TRIS", sum(t.values()), t)
if SHOTS:
    # For the pictures: four pods and rotors where they belong.
    import kit

    keep = dict(kit._parts)
    for n in ("Pod", "Rotor", "Rocket"):
        kit._parts.pop(n)
        keep[n][0].hide_render = True
    for k, p in PODS.items():
        turn = math.degrees(math.atan2(p[1] - (0.66 if k[0] == "F" else -0.06), p[0] - (0.74 if p[0] > 0 else -0.74)))
        for n, dz in (("Pod", 0.0), ("Rotor", 0.06)):
            o = copy(keep[n][0], rot=(0, 0, turn + (20 if n == "Rotor" else 0)))
            o.hide_render = False
            o.location = (p[0], p[1], p[2] + dz)
            kit._parts[n + k] = (o, Vector(o.location), None)
    for n, (o, at, _) in kit._parts.items():
        o.location = at
    os.makedirs(SHOTS, exist_ok=True)
    for nm, vw in (("low", (0.75, 1.25, -0.55)), ("side", (1.0, 0.12, 0.10)), ("top", (-0.8, -0.95, 0.95)), ("front", (0.12, 1.0, -0.12))):
        preview(os.path.join(SHOTS, nm + ".png"), vw, size=(960, 640), samples=12 if DRAFT else 32, zoom=1.25)
    for n in list(kit._parts):
        if n not in keep:
            drop(kit._parts.pop(n)[0])
    kit._parts.clear()
    kit._parts.update(keep)
if not DRAFT:
    finish("hornet", size=int(os.environ.get("MASK", "2048")), samples=24, ao=0.7, edge=0.022)


def colours_first(path):
    """This Blender writes a white COLOR_0 and puts the real paint in COLOR_1: make the paint the first one."""
    import json
    import struct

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


if not DRAFT:
    colours_first(os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "hornet.glb")))
