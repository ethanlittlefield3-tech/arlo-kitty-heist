"""python lap.py [--no-bake] [--look=/tmp/a]   ->  exo/model/exo_lap.glb and its pictures
What the pilot sees of the suit's own waist when looking down. The real hips have a flat, wide top,
because the chest stands on it; from the eye that is a dark slab with the legs hidden under it. This one
is only for the eye (exo_suit.gd): narrow, the soft rings of the waist in the middle, a drum over each leg."""
import math
import os
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(1, os.path.join(HERE, "../../../flow/scenes/models/src"))
import bpy

import kit
import suit
from kit import Part
from suit import At, HIPS


def build():
    h = At(Part("lap", None, HIPS, group="lap"), HIPS)
    h.box((0.200, 0.240, 0.190), (0, -0.015, 1.110), "dark", 0.030, 3)
    # the waist: soft rings, each smaller than the one under it
    for i in range(5):
        w, d, z = 0.262 - 0.028 * i, 0.236 - 0.024 * i, 1.214 + 0.031 * i
        h.box((w, d, 0.029), (0, -0.050, z), "rubber", 0.0135, 3)
        h.box((w - 0.030, d - 0.030, 0.012), (0, -0.050, z + 0.0165), "gun", 0.003, 1)
    h.box((0.104, 0.094, 0.020), (0, -0.050, 1.360), "dark", 0.008, 2)
    h.cyl(0.030, 0.010, (0, -0.050, 1.373), "Z", "orange", 0.003, 2, 24)
    h.cyl(0.018, 0.016, (0, -0.050, 1.374), "Z", "gun", 0.003, 2, 18)
    # the plate over the belly, and the one between the legs
    h.top([(-0.108, 0.068), (0.108, 0.068), (0.132, 0.104), (0.082, 0.182), (-0.082, 0.182), (-0.132, 0.104)], 0.052, 1.198, "white", 0.016, 3,
          cuts=[((0.070, 0.010, 0.020), (0.0, 0.128 + 0.020 * i, 0.104)) for i in range(2)])
    h.top([(-0.112, 0.060), (0.112, 0.060), (0.112, 0.076), (-0.112, 0.076)], 0.062, 1.200, "orange", 0.005, 2)
    h.face([(-0.082, 1.180), (0.082, 1.180), (0.060, 1.010), (0.0, 0.970), (-0.060, 1.010)], 0.060, 0.160, "white", 0.016, 3)
    h.bolts([(0.098 * s, 0.108, 1.225) for s in (-1, 1)], "Z", 0.0085)
    for s in (-1, 1):
        # the drum a leg turns on
        h.cyl(0.099, 0.236, (0.245 * s, 0.0, 1.080), "X", "gun", 0.014, 3, 36)
        h.cyl(0.1035, 0.026, (0.180 * s, 0.0, 1.080), "X", "dark", 0.004, 2, 36)
        h.cyl(0.1035, 0.030, (0.262 * s, 0.0, 1.080), "X", "orange", 0.004, 2, 36)
        h.bolts([(0.222 * s, y, 1.080 + math.sqrt(0.099 ** 2 - y * y) - 0.002) for y in (-0.034, 0.034)], "Z", 0.0075)
        # the plate over its end
        h.side([(-0.110, 1.215), (0.110, 1.215), (0.140, 1.115), (0.070, 0.985), (-0.070, 0.985), (-0.140, 1.115)], 0.046, 0.378 * s, "white", 0.016, 3)
        h.box((0.014, 0.130, 0.012), (0.378 * s, 0.0, 1.216), "orange", 0.003, 1)
        h.cyl(0.052, 0.060, (0.382 * s, 0.0, 1.100), "X", "orange", 0.008, 2, 28)
        h.cyl(0.030, 0.070, (0.383 * s, 0.0, 1.100), "X", "gun", 0.005, 2, 20)
        # what goes down into the leg
        h.hose([(0.095 * s, -0.110, 1.235), (0.165 * s, -0.155, 1.255), (0.245 * s, -0.140, 1.205), (0.290 * s, -0.090, 1.130)], 0.015, "rubber", 10, 10, True)
        h.hose([(0.090 * s, -0.075, 1.265), (0.170 * s, -0.110, 1.290), (0.262 * s, -0.095, 1.215), (0.312 * s, -0.050, 1.150)], 0.009, "orange", 8, 10)


if __name__ == "__main__":
    args = dict((a.lstrip("-").split("=") + ["1"])[:2] for a in sys.argv[1:])
    out = args.get("out", os.path.join(HERE, ".."))
    t0 = time.time()
    kit.reset()
    build()
    if "look" in args:
        for tag, s in (("l", -1), ("r", 1)):
            suit.leg(tag, s)
            Part.all["thigh_" + tag].parent = "lap"
    obs = kit.objects()
    lap = obs["lap"]
    lap.data.calc_loop_triangles()
    print("lap", len(lap.data.loop_triangles), "triangles")
    if "look" in args:
        lap.location = HIPS
        bpy.context.view_layer.update()
        kit.bake_mode("look")
        for i, (down, fov) in enumerate(((60, 75), (88, 75))):
            a = math.radians(down)
            kit.picture("%s_%d.png" % (args["look"], down), (0, 0, 2.12), (0, math.cos(a), 2.12 - math.sin(a)), fov, (640, 480), 16, (-62, 0, 150), 4.0, 0.7)
        kit.picture("%s_side.png" % args["look"], (1.1, 1.2, 1.9), (0, 0.0, 1.0), 45, (640, 480), 16, (-62, 0, 150), 4.0, 0.7)
        print("pictures %.1fs" % (time.time() - t0))
        sys.exit()
    kit.atlas([lap])
    if "no-bake" not in args:
        bpy.context.view_layer.update()
        kit.bake([lap], 1024, out, "exo_lap", 16)
    kit.export([lap], os.path.join(out, "exo_lap.glb"))
    print("exported %.1fs" % (time.time() - t0))
