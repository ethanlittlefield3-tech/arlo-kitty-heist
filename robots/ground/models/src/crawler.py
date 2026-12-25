"""The CRAWLER: a biter on six legs, no higher than a knee.

    /home/user/tools/bl/bin/python robots/ground/models/src/crawler.py [--draft D]

The idea: a tick with a bear trap for a face. Two humped plates with a glowing seam between them, three eyes in a row
under a brow, a pair of steel fangs, and a drum that glows at the back.

Nose along +Y, up +Z, right +X, 1 unit = 1 m, the middle of the body on the origin. The one leg stands out to the
right; the game sets it six times and moves it in a shader (robots/ground/crawler_look.gd has the same hinges).
"""
import math
import os
import sys

import bpy  # first: it brings bmesh and mathutils along

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import bulwark as B  # noqa: E402
import kit as K  # noqa: E402
from kit import ACCENT, GLOW, HULL, PLATE, RUBBER, STEEL  # noqa: E402

HIP = (0.24, 0.0, 0.02)
KNEE = (0.60, 0.0, 0.26)
FOOT = (0.86, 0.0, -0.44)
ALONG = (0.27, 0.0, -0.27)
YAW = (38, 0, -38)


def hump(w, z0, z1):
    """A section of the back: straight sides, a flat crown."""
    h = z1 - z0
    return [(-w, z0), (w, z0), (w * 1.02, z0 + h * 0.34), (w * 0.72, z0 + h * 0.84), (w * 0.26, z1), (-w * 0.26, z1), (-w * 0.72, z0 + h * 0.84),
            (-w * 1.02, z0 + h * 0.34)]


def make_body():
    F = B.FRONT
    obs = [
        # The tub.
        B.hull([(-0.43, K.octa(0.26, 0.13, 0.3, 0, 0.02)), (-0.27, K.octa(0.44, 0.24, 0.3, 0, 0.0)), (0.10, K.octa(0.47, 0.26, 0.3, 0, 0.0)),
                (0.31, K.octa(0.36, 0.21, 0.3, 0, -0.01)), (0.42, K.octa(0.24, 0.14, 0.3, 0, -0.01))], F, HULL, 0.012),
        # Its back: two humps, with the works showing between them.
        B.hull([(-0.50, hump(0.13, 0.05, 0.12)), (-0.42, hump(0.23, 0.045, 0.21)), (-0.22, hump(0.305, 0.04, 0.275)),
                (-0.045, hump(0.29, 0.04, 0.265))], F, PLATE, 0.014),
        B.hull([(0.0, hump(0.285, 0.045, 0.25)), (0.17, hump(0.265, 0.04, 0.235)), (0.32, hump(0.19, 0.045, 0.175)),
                (0.40, hump(0.13, 0.05, 0.125))], F, PLATE, 0.014),
        B.rings([(hump(0.262, 0.045, 0.238), -0.06), (hump(0.262, 0.045, 0.234), 0.02)], F, GLOW, 50.0, glow=0.55),
        # The spine.
        B.block((0.075, 0.33, 0.05), (0, -0.235, 0.275), (4, 0, 0), 0.012, paint=HULL, taper=(0.6, 0.86)),
        B.block((0.06, 0.22, 0.04), (0, 0.13, 0.247), (-8, 0, 0), 0.01, paint=HULL, taper=(0.6, 0.86)),
        # Head and brow.
        B.hull([(0.38, K.octa(0.27, 0.14, 0.25, 0, 0.0)), (0.475, K.octa(0.23, 0.115, 0.25, 0, -0.005))], F, HULL, 0.01),
        B.block((0.27, 0.11, 0.03), (0, 0.46, 0.082), (-10, 0, 0), 0.008, paint=PLATE, taper=(0.86, 0.8)),
        # The drum at the back.
        B.turned([(0.0, 0.0), (0.085, 0.0), (0.10, 0.02), (0.10, 0.075), (0.082, 0.09), (0.066, 0.09), (0.062, 0.05), (0.0, 0.05)],
                 (0, -0.45, 0.045), (0, -1, 0), 14, STEEL),
        B.turned([(0.0, 0.052), (0.058, 0.052), (0.05, 0.07), (0.0, 0.076)], (0, -0.45, 0.045), (0, -1, 0), 12, GLOW, glow=1.0),
    ]
    # Stripes on the hind plate, the way a wasp says it.
    for s in (-1, 1):
        obs.append(B.block((0.018, 0.25, 0.012), (s * 0.158, -0.2, 0.2585), (3, s * 40, 0), 0.003, paint=ACCENT))
        # Vents along its flanks.
        for y in (-0.33, -0.27, -0.21):
            obs.append(B.block((0.03, 0.022, 0.085), (s * 0.295, y, 0.10), (0, s * -8, 0), 0.004, paint=RUBBER))
        # The jaws: steel, thick at the root.
        fang = [(0.045, 0.40), (0.135, 0.40), (0.185, 0.50), (0.172, 0.615), (0.095, 0.715), (0.028, 0.745), (0.088, 0.645), (0.106, 0.56),
                (0.080, 0.50)]
        teeth = K.plate(fang, 0.052, (0, 0, -0.088), bevel=0.007, seg=1, top=0.92, paint=STEEL)
        obs.append(teeth if s > 0 else K.move(teeth, scale=(-1, 1, 1)))
        obs.append(B.turned([(0.0, 0.0), (0.05, 0.0), (0.05, 0.085), (0.0, 0.085)], (s * 0.10, 0.425, -0.105), (0, 0, 1), 9, HULL))
        obs.append(K.pipe([(s * 0.06, 0.36, -0.085), (s * 0.13, 0.30, -0.125), (s * 0.13, 0.05, -0.145), (s * 0.08, -0.25, -0.12)], 0.013, 5, RUBBER))
        obs.append(B.rod((s * 0.09, 0.42, 0.10), (s * 0.17, 0.16, 0.40), 0.006, 4, 0.0, STEEL, 0.002))
        for y, yaw in zip(ALONG, YAW):
            a = math.radians(yaw)
            to = (s * math.cos(a), math.sin(a), 0.06)
            obs.append(B.turned([(0.0, 0.0), (0.088, 0.0), (0.088, 0.05), (0.066, 0.075), (0.0, 0.075)], (s * 0.19, y * 0.98, 0.012), to, 10, HULL))
    for x, r in ((-0.075, 0.024), (0.0, 0.031), (0.075, 0.024)):
        obs.append(B.turned([(r + 0.012, 0.0), (r + 0.012, 0.022), (r, 0.024), (r, 0.0)], (x, 0.468, 0.02), (0, 1, 0), 10, STEEL, closed=True))
        obs.append(B.turned([(0.0, 0.008), (r, 0.008), (r * 0.7, 0.024), (0.0, 0.028)], (x, 0.468, 0.02), (0, 1, 0), 10, GLOW, glow=1.0))
    return K.join(obs, "body")


def make_thigh():
    n = math.dist(HIP, KNEE)
    obs = [
        B.block((0.082, 0.082, n - 0.06), (0, 0, n / 2), bevel=0.012, paint=HULL, taper=(0.72, 0.8)),
        B.block((0.026, 0.118, n - 0.13), (-0.052, 0, n / 2 + 0.01), (0, 3, 0), 0.007, paint=PLATE, taper=(1, 0.68)),
        B.turned([(0.0, -0.06), (0.058, -0.06), (0.058, 0.06), (0.0, 0.06)], (0, 0, 0), (0, 1, 0), 10, STEEL),
        B.turned([(0.0, -0.066), (0.05, -0.066), (0.05, 0.066), (0.0, 0.066)], (0, 0, n), (0, 1, 0), 10, STEEL),
    ]
    return B.aim(K.join(obs, "thigh"), HIP, KNEE)


def make_shin():
    n = math.dist(KNEE, FOOT)

    def q(a, b, x=0.0):
        return [(x - a, -b), (x + a, -b), (x + a, b), (x - a, b)]

    obs = [
        B.hull([(-0.045, q(0.028, 0.034)), (0.03, q(0.045, 0.042)), (0.27, q(0.040, 0.038)), (0.48, q(0.024, 0.025))], B.UP, HULL, 0.008),
        B.hull([(0.46, q(0.027, 0.028)), (0.53, q(0.030, 0.026)), (n, q(0.005, 0.006))], B.UP, STEEL, 0.004),
        B.hull([(0.015, q(0.012, 0.036, -0.054)), (0.13, q(0.014, 0.056, -0.057)), (0.37, q(0.010, 0.026, -0.044))], B.UP, PLATE, 0.005),
        B.rod((0.052, 0, 0.02), (0.034, 0, 0.36), 0.014, 6, 0.0, STEEL),
    ]
    return B.aim(K.join(obs, "shin"), KNEE, FOOT)


def build():
    K.reset()
    K.part("body", make_body(), (0, 0, 0))
    K.part("thigh", make_thigh(), HIP)
    K.part("shin", make_shin(), KNEE)
    for name in ("body", "thigh", "shin"):
        bpy.data.objects[name].data.color_attributes.render_color_index = 0


if __name__ == "__main__":
    build()
    draft = sys.argv[sys.argv.index("--draft") + 1] if "--draft" in sys.argv else None
    K.finish("crawler", draft or os.path.normpath(os.path.join(HERE, "..")), size=1024, samples=12, ao=0.25, edge=0.012)
