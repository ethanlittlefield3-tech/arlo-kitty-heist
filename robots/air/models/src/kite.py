"""One kite of the KITES swarm: a small armoured manta that flies on a cable. Nose +Y, up +Z, 2.4 m across.
Pieces: Body, Flap_L, Flap_R (hinged at the trailing edge), Crest (only the leader wears it)."""
import json
import os
import struct
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *  # noqa: F401,F403


def wing():
    """The right wing (+X): a swept slab with cut corners, an armour plate on top and a spar below."""
    out = [(0.30, 0.52), (0.62, 0.40), (1.06, 0.02), (1.17, -0.14), (1.17, -0.40), (1.06, -0.50), (0.86, -0.46),
           (0.30, -0.42)]
    obs = [plate(out, 0.085, (0, 0, -0.055), bevel=0.018, top=0.985, paint=HULL)]
    # Folded armour: two plates that overlap like a beetle's back.
    obs.append(plate([(0.34, 0.41), (0.60, 0.31), (0.76, 0.165), (0.70, -0.33), (0.34, -0.33)], 0.055,
                     (0, 0, 0.022), (0, 3.5, 0), bevel=0.016, top=0.93, paint=PLATE))
    obs.append(plate([(0.72, 0.215), (1.03, -0.045), (1.10, -0.16), (1.10, -0.35), (0.99, -0.41), (0.67, -0.34)], 0.05,
                     (0, 0, 0.018), (0, 1.0, 0), bevel=0.015, top=0.92, paint=HULL))
    # Its mark: an off-white chevron across the outer plate.
    obs.append(plate([(0.80, 0.115), (0.88, 0.05), (0.955, -0.185), (0.855, -0.365), (0.765, -0.365), (0.865, -0.18)],
                     0.012, (0, 0, 0.066), bevel=0.003, seg=1, paint=MARK))
    # Leading edge guard, bare steel.
    obs.append(box((0.62, 0.05, 0.075), (0.845, 0.205, -0.012), (0, 0, -40.5), bevel=0.014, paint=STEEL))
    # Under the wing: a spar with bolts, a hose.
    obs.append(box((0.74, 0.11, 0.06), (0.68, -0.13, -0.075), (0, 0, -6), bevel=0.015, taper=(1, 0.7), paint=PLATE))
    obs.append(bolts([(0.44, -0.10, -0.112), (0.62, -0.12, -0.112), (0.80, -0.14, -0.112), (0.98, -0.16, -0.112)], 0.02,
                     0.014, "-Z"))
    obs.append(pipe([(0.33, 0.12, -0.08), (0.50, 0.10, -0.11), (0.72, 0.02, -0.08)], 0.017, sides=6, bend=4))
    # Wingtip fin, leaning out.
    fin = plate([(-0.24, 0.0), (0.05, 0.0), (0.02, 0.09), (-0.11, 0.27), (-0.24, 0.27)], 0.045, bevel=0.012, top=0.9,
                paint=HULL)
    move(fin, rot=(90, 0, 0))
    move(fin, rot=(0, 0, 90))
    obs.append(move(fin, (1.135, -0.19, 0.0), (0, 16, 0)))
    fin2 = plate([(-0.20, 0.0), (0.02, 0.0), (-0.06, 0.12), (-0.20, 0.12)], 0.035, bevel=0.01, top=0.9, paint=PLATE)
    move(fin2, rot=(-90, 0, 0))
    move(fin2, rot=(0, 0, 90))
    obs.append(move(fin2, (1.13, -0.36, -0.04), (0, -14, 0)))
    return join(obs, "wing")


def intake():
    obs = [loft([(-0.20, octa(0.15, 0.10, 0.03)), (0.0, octa(0.20, 0.15, 0.04)), (0.16, octa(0.19, 0.16, 0.035))],
                bevel=0.012, paint=PLATE),
           box((0.14, 0.03, 0.105), (0, 0.158, 0), bevel=0.0, paint=RUBBER)]
    for i in (-1, 0, 1):
        obs.append(box((0.145, 0.05, 0.012), (0, 0.155, i * 0.033), (18, 0, 0), bevel=0, paint=STEEL))
    return join(obs, "intake")


def eye(z, up):
    """The core seen from above or below: a glowing lens behind an iris in a bolted ring."""
    s = 1 if up else -1
    ring = lathe([(0.285, 0.0), (0.285, 0.045), (0.255, 0.07), (0.205, 0.07), (0.185, 0.03), (0.185, 0.0)], 24, closed=True,
                 bevel=0.006, seg=1, paint=PLATE)
    lens = lathe([(0.192, 0.012), (0.15, 0.040), (0.085, 0.056), (0.0, 0.060)], 20, paint=GLOW, glow=1.0, smooth=60)
    blades = []
    for i in range(6):
        b = plate([(0.115, -0.045), (0.20, -0.075), (0.20, 0.075), (0.145, 0.03)], 0.014, (0, 0, 0.05), bevel=0.003, seg=1,
                  paint=STEEL)
        blades.append(move(b, rot=(0, 0, 60 * i)))
    screws = bolts([(0.232 * math.cos(math.radians(a)), 0.232 * math.sin(math.radians(a)), 0.074) for a in range(30, 390, 60)],
                   0.018, 0.012)
    ob = join([ring, lens, screws] + blades, "eye")
    if not up:
        move(ob, rot=(180, 0, 0))
    return move(ob, (0, 0.02, z))


def body():
    hull = loft([
        (-0.80, octa(0.20, 0.16, 0.05, cz=-0.01)),
        (-0.62, octa(0.44, 0.27, 0.08, cz=0.0)),
        (-0.30, octa(0.70, 0.40, 0.12, cz=0.0)),
        (0.20, octa(0.74, 0.42, 0.13, cz=0.0)),
        (0.52, octa(0.56, 0.35, 0.11, cz=0.0)),
        (0.74, octa(0.34, 0.24, 0.07, cz=-0.01)),
    ], bevel=0.02, groove=0.022, depth=-0.008, paint=HULL)
    obs = [hull]
    # Brow: a heavy plate over the nose with a dark slit under it.
    obs.append(plate([(-0.20, -0.17), (0.20, -0.17), (0.235, 0.05), (0.12, 0.27), (-0.12, 0.27), (-0.235, 0.05)], 0.07,
                     (0, 0.56, 0.085), (-13, 0, 0), bevel=0.018, top=0.88, paint=PLATE))
    obs.append(box((0.30, 0.10, 0.045), (0, 0.735, 0.055), (-10, 0, 0), bevel=0.01, paint=RUBBER))
    # Spine ridge behind the core and shoulder blocks.
    obs.append(loft([(-0.70, octa(0.08, 0.10, 0.02, cz=0.10)), (-0.34, octa(0.16, 0.12, 0.03, cz=0.215)),
                     (-0.27, octa(0.14, 0.08, 0.025, cz=0.205))], bevel=0.01, paint=PLATE))
    obs.append(both(box((0.12, 0.46, 0.10), (0.335, -0.02, 0.085), (0, 18, 0), bevel=0.022, taper=(0.75, 0.85), paint=PLATE)))
    obs.append(both(vent((0.10, 0.17, 0.04), 4, (0.20, -0.44, 0.165), (0, 24, 0))))
    # Keel plates below.
    obs.append(both(box((0.10, 0.40, 0.07), (0.27, -0.03, -0.165), (0, 160, 0), bevel=0.016, taper=(0.8, 0.85), paint=PLATE)))
    # MARK arrow on the nose plate.
    obs.append(plate([(-0.055, -0.06), (0.0, -0.02), (0.055, -0.06), (0.055, 0.02), (0.0, 0.07), (-0.055, 0.02)], 0.01,
                     (0, 0.60, 0.150), (-13, 0, 0), bevel=0.002, seg=1, paint=MARK))
    # Tow ring in the nose.
    fork = both(box((0.035, 0.15, 0.07), (0.052, 0.80, -0.04), bevel=0.01, paint=STEEL))
    ring = lathe([(0.062 + 0.02 * math.cos(math.radians(a)), 0.02 * math.sin(math.radians(a))) for a in range(0, 360, 45)], 16,
                 closed=True, paint=STEEL, smooth=60)
    obs += [fork, move(ring, (0, 0.905, -0.04), (0, 90, 0)), cyl(0.018, 0.15, (0, 0.85, -0.04), (0, 90, 0), sides=8, bevel=0.003, paint=STEEL)]
    # Reel cradle in the tail.
    for s in (-1, 1):
        obs.append(plate([(-0.10, -0.10), (0.13, -0.075), (0.13, 0.075), (-0.10, 0.10), (-0.145, 0.05), (-0.145, -0.05)], 0.035,
                         (s * 0.125 - 0.0175, -0.86, -0.005), (90, 0, 90), bevel=0.01, paint=PLATE))
    obs.append(both(cyl(0.035, 0.03, (0.155, -0.86, -0.005), (0, 90, 0), sides=6, bevel=0.006, paint=STEEL)))
    # Hoses from the core to the reel.
    obs.append(both(pipe([(0.13, -0.46, -0.17), (0.15, -0.62, -0.17), (0.13, -0.76, -0.10)], 0.018, sides=6, bend=4)))
    obs.append(both(move(intake(), (0.40, 0.36, -0.015), (0, 0, -14))))
    obs += [eye(0.205, True), eye(-0.205, False)]
    w = wing()
    obs += [mirror(w), w]
    return obs


def flap():
    """Right flap, hinge along X at its front edge."""
    obs = [plate([(0.33, 0.0), (0.84, -0.035), (0.80, -0.26), (0.70, -0.31), (0.33, -0.28)], 0.05, (0, 0, -0.03), bevel=0.012,
                 top=0.95, paint=PLATE),
           plate([(0.40, -0.10), (0.77, -0.12), (0.745, -0.21), (0.40, -0.20)], 0.01, (0, 0, 0.018), bevel=0.002, seg=1, paint=MARK),
           cyl(0.024, 0.50, (0.585, -0.005, -0.008), (0, 90, -4), sides=8, bevel=0.004, paint=STEEL)]
    return join(obs, "flap")


def reel():
    obs = [cyl(0.075, 0.17, sides=16, bevel=0.0, paint=RUBBER),
           cyl(0.108, 0.022, (0, 0, 0.082), sides=16, bevel=0.006, seg=1, paint=STEEL),
           cyl(0.108, 0.022, (0, 0, -0.082), sides=16, bevel=0.006, seg=1, paint=STEEL)]
    for i in range(5):
        obs.append(lathe([(0.075 + 0.012 * math.cos(math.radians(a)), 0.012 * math.sin(math.radians(a))) for a in range(0, 360, 120)],
                         12, (0, 0, -0.054 + i * 0.027), closed=True, paint=STEEL, smooth=60))
    return move(join(obs, "reel"), rot=(0, 90, 0))


def crest():
    """What only the leader wears: horns, a heavy brow and a mast for the streamer."""
    obs = [plate([(-0.27, -0.24), (0.27, -0.24), (0.31, 0.02), (0.15, 0.30), (0.0, 0.24), (-0.15, 0.30), (-0.31, 0.02)], 0.06,
                 (0, 0.555, 0.150), (-13, 0, 0), bevel=0.018, top=0.86, paint=HULL)]
    horn = loft([(0.0, octa(0.15, 0.13, 0.036)), (0.16, octa(0.135, 0.115, 0.034, cz=0.045)), (0.33, octa(0.10, 0.08, 0.024, cz=0.075)),
                 (0.52, octa(0.032, 0.028, 0.008, cz=0.07))], bevel=0.009, paint=HULL)
    band = loft([(0.10, octa(0.155, 0.136, 0.038, cz=0.03)), (0.17, octa(0.147, 0.127, 0.036, cz=0.047))], bevel=0.004, paint=MARK)
    h = move(join([horn, band], "horn"), (0.245, 0.50, 0.175), (30, 0, -148))
    obs += [h, mirror(h)]
    obs.append(both(cyl(0.075, 0.09, (0.24, 0.505, 0.17), (60, 0, -148), sides=10, bevel=0.014, paint=STEEL)))
    # Second row of plates down the back.
    for i, (y, s) in enumerate(((-0.34, 1.0), (-0.47, 0.82), (-0.59, 0.66))):
        obs.append(plate([(-0.055 * s, -0.09 * s), (0.055 * s, -0.09 * s), (0.02 * s, 0.09 * s), (-0.02 * s, 0.09 * s)], 0.17 * s,
                         (0, y, 0.20 - i * 0.045), (24, 0, 0), bevel=0.012, top=0.35, paint=HULL if i % 2 else PLATE))
    obs.append(cyl(0.022, 0.34, (0, -0.78, 0.17), (-32, 0, 0), sides=8, bevel=0.005, paint=STEEL))
    obs.append(ball(0.038, (0, -0.872, 0.315), sides=10, rings=6, paint=STEEL))
    return obs


def colours_first(path):
    """This Blender writes a white COLOR_0 and puts the real paint in COLOR_1: make the paint the first one."""
    with open(path, "rb") as f:
        data = f.read()
    n = struct.unpack("<I", data[12:16])[0]
    j = json.loads(data[20:20 + n])
    rest = data[20 + n:]
    changed = False
    for m in j["meshes"]:
        for p in m["primitives"]:
            if "COLOR_1" in p["attributes"]:
                p["attributes"]["COLOR_0"] = p["attributes"].pop("COLOR_1")
                changed = True
    if changed:
        text = json.dumps(j, separators=(",", ":")).encode()
        text += b" " * (-len(text) % 4)
        with open(path, "wb") as f:
            f.write(struct.pack("<4sII", b"glTF", 2, 20 + len(text) + len(rest)))
            f.write(struct.pack("<I4s", len(text), b"JSON") + text + rest)


if __name__ == "__main__":
    out = os.environ.get("KITE_OUT")
    reset()
    part("Body", body() + [move(reel(), (0, -0.86, -0.005))])
    f = flap()
    fl = mirror(f)
    hinge = (0.0, -0.445, -0.012)
    part("Flap_R", move(f, hinge), hinge, "Body")
    part("Flap_L", move(fl, hinge), hinge, "Body")
    part("Crest", crest(), (0, 0, 0), "Body")
    print("TRIS", tris())
    finish("kite", out, size=1024, samples=24, ao=0.35, edge=0.012, bake="--nobake" not in sys.argv)
    colours_first(os.path.join(out or os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."), "kite.glb"))
    if "--look" in sys.argv:
        for n, v, z in (("front", (0.7, 1.35, -0.28), 0.8), ("back", (-0.8, -1.2, 0.7), 0.8), ("below", (0.25, 0.35, -1.0), 0.75), ("top", (0.02, 0.1, 1.0), 0.75)):
            preview("/tmp/kite/%s.png" % n, view=v, size=(720, 460), samples=14, zoom=z)
