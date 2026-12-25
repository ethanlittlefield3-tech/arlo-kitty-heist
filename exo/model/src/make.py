"""python make.py [--size=2048] [--look] [--no-bake]   ->  exo/model/exo_parts.glb and its textures"""
import math
import os
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from mathutils import Matrix, Vector

import kit

args = dict((a.lstrip("-").split("=") + ["1"])[:2] for a in sys.argv[1:])
OUT = args.get("out", os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
SIZE = int(args.get("size", 2048))
t0 = time.time()
kit.reset()
import arms

arms.build()
if os.path.exists(os.path.join(os.path.dirname(os.path.abspath(__file__)), "body.py")):
    import body

    body.build()

obs = kit.objects()
tris = {}
for o in obs.values():
    o.data.calc_loop_triangles()
    tris[o.name] = len(o.data.loop_triangles)
print("parts", len(obs), "triangles", sum(tris.values()), "%.1fs" % (time.time() - t0))

groups = sorted({kit.Part.all[n].group for n in obs})
for g in groups:
    mine = [o for n, o in obs.items() if kit.Part.all[n].group == g]
    kit.atlas(mine)
print("atlas %.1fs" % (time.time() - t0))


def show(name, at, rot=(0, 0, 0)):
    obs[name].matrix_world = kit._xf(at, rot)


if "look" in args:
    # rest poses set out side by side, then the pilot's own view
    home = {n: o.matrix_world.copy() for n, o in obs.items() if o.parent is None}
    for n in home:
        obs[n].location = (0, 50, 0)
    show("forearm_r", (0.0, 0, 0))
    show("hand_r", (0.0, 0.60, 0))
    show("rail_spike", (0.45, 0.3, 0.1))
    show("forearm_l", (-0.75, 0, 0))
    show("hand_l", (-0.75, 0.60, 0))
    for i in range(6):
        col, row = i % 3, i // 3
        show("slab_%d" % (i + 1), (-1.35, 0.29 * (col - 1) + 0.3, 0.12 - 0.24 * row))
    bpy.context.view_layer.update()
    kit.bake_mode("look")
    if "body" in sys.modules and "bodyonly" in args:
        pass
    kit.picture(args["look"] + "_a.png", (-0.85, -0.55, 0.75), (-0.05, 0.30, 0.10), 45)
    kit.picture(args["look"] + "_b.png", (-0.05, -0.62, 0.62), (-0.80, 0.30, 0.08), 45)
    kit.picture(args["look"] + "_c.png", (-0.75, 0.10, 0.45), (-1.35, 0.30, 0.0), 50)
    for n, m in home.items():
        obs[n].matrix_world = m
    print("pictures %.1fs" % (time.time() - t0))

if "no-bake" not in args:
    for g in groups:
        mine = [o for n, o in obs.items() if kit.Part.all[n].group == g]
        # far apart, so nothing shades anything else
        k = 0
        for o in mine:
            if o.parent is None:
                o.location = (4.0 * k, 0, 0)
                k += 1
        bpy.context.view_layer.update()
        kit.bake(mine, SIZE if g == "view" else SIZE // 2, OUT, "exo_" + g, int(args.get("spp", 12)))
        for o in mine:
            if o.parent is None:
                o.location = (0, 0, 0)
        print("baked", g, "%.1fs" % (time.time() - t0))
kit.export(list(obs.values()), os.path.join(OUT, "exo_parts.glb"))
print("exported %.1fs" % (time.time() - t0))
for n in sorted(tris, key=tris.get, reverse=True)[:8]:
    print("  ", n, tris[n])
