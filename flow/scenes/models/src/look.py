"""Pictures of the model to look at while working on it."""
import math

import bpy

import kit

SHOTS = {
    "back": ((-1.9, -3.6, 1.9), (0.0, 0.0, 1.30), 34, (-24, 0, 200)),
    "front": ((1.9, 3.4, 1.7), (0.0, 0.0, 1.25), 36, (-52, 0, 150)),
    "side": ((-3.9, 0.2, 1.4), (0.0, 0.0, 1.25), 36, (-50, 0, -60)),
    "open": ((-0.5, -2.2, 2.35), (0.0, 0.0, 1.75), 46, (-40, 0, -30)),
    "in": ((0.0, -0.95, 2.28), (0.0, 0.1, 1.95), 70, (-40, 0, -30)),
    "head": ((0.75, 1.25, 2.25), (0.0, 0.05, 2.05), 38, (-50, 0, 140)),
}


FRAME = {
    "back": ((-2.2, -4.6, 2.2), (0.0, -0.15, 1.35), 36, (-24, 0, 200)),
    "front": ((2.2, 4.2, 2.4), (0.0, 0.0, 1.1), 40, (-52, 0, 150)),
}


def pictures(which, obs, base, only=""):
    kit.bake_mode("look")
    import suit

    for name, (eye, to, fov, sun) in (SHOTS if which == "suit" else FRAME).items():
        if only and name not in only.split(","):
            continue
        k = 1.0 if name in ("open", "in") else 0.0
        if which == "suit":
            for tag, s in (("l", -1), ("r", 1)):
                obs["door_" + tag].rotation_euler = (0, 0, math.radians(112 * k * s))
            obs["helmet_back"].rotation_euler = (math.radians(-98 * k), 0, 0)
        bpy.context.view_layer.update()
        kit.picture("%s_%s_%s.png" % (base, which, name), eye, to, fov, (720, 760), 20, sun, 4.0, 0.7)
