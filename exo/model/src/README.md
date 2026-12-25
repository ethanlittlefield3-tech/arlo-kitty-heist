# The suit's model, by script

    pip install bpy==5.3.1 numpy pillow
    python make.py                        both pictures and exo_parts.glb (about 5 minutes on 4 cores)
    python make.py --no-bake              only the shapes (4 seconds; the paint stays right as long as no part changed)
    python make.py --no-bake --look=/tmp/a   pictures to look at

`kit.py` is the workshop: `Part("name", parent, at, rot)` with `box`, `prism`, `cyl`, `lathe`, `hose`, `bolts`, `words`, one paint with worn edges and dust, one atlas, the bake and the export. `arms.py` is the arms with everything on them. A `body.py` with a `build()` next to it is built into the same file.

In Blender +Y is forward and +Z up; in Godot that is -Z and +Y. A part's origin is its joint, and it points forward.
