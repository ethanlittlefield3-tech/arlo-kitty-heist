"""python make.py [--no-bake] [--look=/tmp/a] [--only=suit|frame] [--size=2048]
Builds the suit from outside and the frame that holds it: flow/scenes/models/suit.glb, frame.glb and
their pictures. The workshop is the exo's own (exo/model/src/kit.py), so it is one suit."""
import math
import os
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "../../../../exo/model/src"))
sys.path.insert(1, HERE)
import bpy

import kit

kit.MATS["pad"] = ((0.055, 0.050, 0.047), 0.88, 0.0, ((0.16, 0.15, 0.14), 0.8, 0.0), 0.35)
kit.MATS["belt"] = ((0.72, 0.17, 0.02), 0.85, 0.0, ((0.35, 0.12, 0.04), 0.9, 0.0), 0.5)
kit.MATS["glass"] = ((0.012, 0.012, 0.014), 0.10, 0.0, ((0.05, 0.05, 0.05), 0.2, 0.0), 0.15)
kit.MATS["zinc"] = ((0.30, 0.31, 0.32), 0.46, 0.85, ((0.55, 0.54, 0.52), 0.32, 1.0), 0.6)

args = dict((a.lstrip("-").split("=") + ["1"])[:2] for a in sys.argv[1:])
OUT = args.get("out", os.path.join(HERE, ".."))
SIZE = int(args.get("size", 2048))
t0 = time.time()


def arms():
    """The exo's own arms, hung on the shoulders for the pictures only."""
    import arms as a

    a.build()
    for n, p in kit.Part.all.items():
        if p.group == "view":
            p.group = "arms"
    P = kit.Part.all
    for tag, s in (("l", -1), ("r", 1)):
        P["upperarm_" + tag].parent = "torso"
        P["upperarm_" + tag].at, P["upperarm_" + tag].rot = (0.535 * s, 0.0, 0.50), (-78, 0, 5 * s)
        P["forearm_" + tag].parent, P["forearm_" + tag].at, P["forearm_" + tag].rot = "upperarm_" + tag, (0, 0.44, 0), (34, 0, -4 * s)
        P["hand_" + tag].parent, P["hand_" + tag].at, P["hand_" + tag].rot = "forearm_" + tag, (0, 0.60, 0), (-8, 0, 0)


def run(which):
    kit.reset()
    kit.Part.all.clear()
    kit._socks.clear()
    module = __import__(which)
    module.build()
    group = "body" if which == "suit" else "frame"
    if "look" in args:
        if which == "frame":                    # with the suit in it
            import frame
            import suit

            suit.build()
            kit.Part.all["hips"].at = (0, 0, suit.HIPS[2] + frame.LIFT)
        arms()
        for n in ("rail_spike",) + tuple("slab_%d" % i for i in range(1, 7)):
            kit.Part.all.pop(n, None)
    obs = kit.objects()
    mine = [o for n, o in obs.items() if kit.Part.all[n].group == group]
    tris = {}
    for o in mine:
        o.data.calc_loop_triangles()
        tris[o.name] = len(o.data.loop_triangles)
    print(which, "parts", len(mine), "triangles", sum(tris.values()), "%.1fs" % (time.time() - t0), sorted(tris.items(), key=lambda a: -a[1])[:5])
    if "look" in args:
        import look

        look.pictures(which, obs, args["look"], args.get("shots", ""))
        print("pictures %.1fs" % (time.time() - t0))
        return
    kit.atlas(mine)
    if "no-bake" not in args:
        bpy.context.view_layer.update()
        kit.bake(mine, SIZE if which == "suit" else SIZE // 2, OUT, which, int(args.get("spp", 12)))
        print("baked", which, "%.1fs" % (time.time() - t0))
    kit.export(mine, os.path.join(OUT, which + ".glb"))
    print("exported", which, "%.1fs" % (time.time() - t0))


for which in ("suit", "frame"):
    if args.get("only", which) == which:
        run(which)
