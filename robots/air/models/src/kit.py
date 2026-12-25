"""Blender kit for BREACH robots: chunky bevelled shapes, one shared atlas of baked masks, one GLB.

Run with Blender's Python module (pip install bpy) or `blender -b -P <model>.py`.
Model with the nose along +Y and up along +Z: in Godot that is -Z forward and +Y up. 1 unit = 1 m.

Every face carries a paint slot and a glow amount in the vertex colour (see PAINT); `finish` unwraps all
parts into one atlas and bakes a mask texture: R = ambient occlusion, G = worn edges, B = grime from above.
robots/air/robot_skin.gdshader reads both.
"""
import math
import os
import sys

import bpy  # first: it brings bmesh and mathutils along

import bmesh
from mathutils import Matrix, Vector

# Paint slots (vertex colour red = slot / 7). The shader holds the colours.
HULL, PLATE, STEEL, RUBBER, ACCENT, CLOTH, MARK, GLOW = range(8)

_parts = {}


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _parts.clear()


def _mat():
    m = bpy.data.materials.get("Robot")
    if not m:
        m = bpy.data.materials.new("Robot")
        m.use_nodes = True
    return m


def _emit(bm, name, paint=HULL, glow=0.0, group=0.0, smooth=35.0):
    """bmesh -> object with paint slot, glow and glow group in the vertex colour."""
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    layer = bm.loops.layers.float_color.get("Col") or bm.loops.layers.float_color.new("Col")
    pl = bm.faces.layers.int.get("paint")
    gl = bm.faces.layers.float.get("glow")
    for f in bm.faces:
        p = paint if pl is None or f[pl] < 0 else f[pl]
        g = glow if gl is None else max(glow, f[gl])
        if g > 0 and pl is None:
            p = GLOW
        for l in f.loops:
            l[layer] = (p / 7.0, g, group, 1.0)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(_mat())
    for poly in me.polygons:
        poly.use_smooth = True
    me.set_sharp_from_angle(angle=math.radians(smooth))
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def _place(ob, loc=(0, 0, 0), rot=(0, 0, 0), scale=None):
    m = Matrix.Translation(Vector(loc)) @ (
        Matrix.Rotation(math.radians(rot[2]), 4, "Z")
        @ Matrix.Rotation(math.radians(rot[1]), 4, "Y")
        @ Matrix.Rotation(math.radians(rot[0]), 4, "X")
    )
    if scale is not None:
        m = m @ Matrix.Diagonal(Vector((*scale, 1.0)))
    ob.data.transform(m)
    if scale is not None and scale[0] * scale[1] * scale[2] < 0:
        ob.data.flip_normals()
    return ob


def _bevel(bm, width, seg=2, angle=28.0, edges=None):
    if width <= 0:
        return
    if edges is None:
        edges = [e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0) > math.radians(angle)]
    bmesh.ops.bevel(bm, geom=edges, offset=width, segments=seg, profile=0.6, affect="EDGES", clamp_overlap=True)


# --- Shapes -------------------------------------------------------------------------------------------------


def box(size, loc=(0, 0, 0), rot=(0, 0, 0), bevel=0.05, seg=2, taper=(1, 1), shift=(0, 0), paint=HULL, glow=0.0,
        group=0.0, name="box"):
    """A bevelled box. `taper` scales the top face (x, y) and `shift` slides it."""
    bm = bmesh.new()
    x, y, z = size[0] / 2, size[1] / 2, size[2] / 2
    v = []
    for sz in (-1, 1):
        tx, ty = (taper if sz > 0 else (1, 1))
        ox, oy = (shift if sz > 0 else (0, 0))
        for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            v.append(bm.verts.new((sx * x * tx + ox, sy * y * ty + oy, sz * z)))
    for f in ((3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)):
        bm.faces.new([v[i] for i in f])
    _bevel(bm, bevel, seg)
    return _place(_emit(bm, name, paint, glow, group), loc, rot)


def plate(points, depth, loc=(0, 0, 0), rot=(0, 0, 0), bevel=0.03, seg=2, top=1.0, paint=PLATE, glow=0.0, group=0.0,
          name="plate"):
    """A flat outline (list of x, y) pushed up by `depth`; `top` scales the upper face for a chamfered plate."""
    bm = bmesh.new()
    cx = sum(p[0] for p in points) / len(points)
    cy = sum(p[1] for p in points) / len(points)
    lo = [bm.verts.new((p[0], p[1], 0)) for p in points]
    hi = [bm.verts.new((cx + (p[0] - cx) * top, cy + (p[1] - cy) * top, depth)) for p in points]
    n = len(points)
    bm.faces.new(lo[::-1])
    bm.faces.new(hi)
    for i in range(n):
        bm.faces.new((lo[i], lo[(i + 1) % n], hi[(i + 1) % n], hi[i]))
    _bevel(bm, bevel, seg)
    return _place(_emit(bm, name, paint, glow, group), loc, rot)


def cyl(r, h, loc=(0, 0, 0), rot=(0, 0, 0), r2=None, sides=20, bevel=0.03, seg=2, paint=HULL, glow=0.0, group=0.0,
        name="cyl"):
    """A cylinder or cone along Z, centred."""
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=sides, radius1=r, radius2=r if r2 is None else r2, depth=h)
    rim = [e for e in bm.edges if len(e.link_faces) == 2 and any(len(f.verts) > 4 for f in e.link_faces)]
    _bevel(bm, bevel, seg, edges=rim)
    return _place(_emit(bm, name, paint, glow, group), loc, rot)


def lathe(profile, sides=24, loc=(0, 0, 0), rot=(0, 0, 0), paint=HULL, glow=0.0, group=0.0, closed=False,
          bevel=0.0, seg=2, smooth=35.0, name="lathe"):
    """Turn a profile (list of radius, z) round the Z axis. `closed` joins the ends (a ring)."""
    bm = bmesh.new()
    rings = []
    for r, z in profile:
        if r < 1e-5:
            rings.append([bm.verts.new((0, 0, z))])
        else:
            rings.append([bm.verts.new((r * math.cos(2 * math.pi * i / sides), r * math.sin(2 * math.pi * i / sides), z))
                          for i in range(sides)])
    pairs = list(zip(rings, rings[1:]))
    if closed:
        pairs.append((rings[-1], rings[0]))
    for a, b in pairs:
        for i in range(sides):
            j = (i + 1) % sides
            if len(a) == 1 and len(b) == 1:
                continue
            if len(a) == 1:
                bm.faces.new((a[0], b[i], b[j]))
            elif len(b) == 1:
                bm.faces.new((a[i], a[j], b[0]))
            else:
                bm.faces.new((a[i], a[j], b[j], b[i]))
    if not closed:
        for ring, up in ((rings[0], False), (rings[-1], True)):
            if len(ring) > 1:
                bm.faces.new(ring if up else ring[::-1])
    _bevel(bm, bevel, seg, angle=40)
    return _place(_emit(bm, name, paint, glow, group, smooth), loc, rot)


def ball(r, loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1), sides=20, rings=12, paint=HULL, glow=0.0, group=0.0,
         name="ball"):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=sides, v_segments=rings, radius=r)
    ob = _emit(bm, name, paint, glow, group, 60)
    _place(ob, scale=scale)
    return _place(ob, loc, rot)


def loft(sections, loc=(0, 0, 0), rot=(0, 0, 0), caps=True, bevel=0.03, seg=2, groove=0.0, depth=0.012, paint=HULL,
         glow=0.0, group=0.0, angle=28.0, smooth=35.0, name="loft"):
    """A hull through cross-sections: each is (y, [(x, z), ...]) with the same number of points.
    `groove` > 0 sinks a panel line round every face of the hull."""
    bm = bmesh.new()
    rings = [[bm.verts.new((x, y, z)) for x, z in pts] for y, pts in sections]
    n = len(rings[0])
    faces = []
    for a, b in zip(rings, rings[1:]):
        for i in range(n):
            j = (i + 1) % n
            faces.append(bm.faces.new((a[i], b[i], b[j], a[j])))
    if caps:
        bm.faces.new(rings[0])
        bm.faces.new(rings[-1][::-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    _bevel(bm, bevel, seg, angle)
    if groove > 0:
        big = [f for f in bm.faces if f.calc_area() > groove * groove * 40]
        r = bmesh.ops.inset_individual(bm, faces=big, thickness=groove, depth=0.0, use_even_offset=True)
        bmesh.ops.inset_individual(bm, faces=[f for f in big if f.is_valid], thickness=groove * 0.35, depth=depth,
                                   use_even_offset=True)
    return _place(_emit(bm, name, paint, glow, group, smooth), loc, rot)


def rrect(w, h, r=0.3, n=3, cx=0.0, cz=0.0):
    """Cross-section points of a rounded rectangle, for `loft`. `r` is the corner radius."""
    r = min(r, w / 2 - 1e-4, h / 2 - 1e-4)
    out = []
    for qx, qz, a0 in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)):
        for i in range(n):
            a = math.radians(a0 + 90.0 * i / max(1, n - 1)) if n > 1 else math.radians(a0 + 45)
            out.append((cx + qx * (w / 2 - r) + r * math.cos(a), cz + qz * (h / 2 - r) + r * math.sin(a)))
    return out


def octa(w, h, cut=0.3, cx=0.0, cz=0.0):
    """Cross-section of a box with cut corners (8 points): the chunky robot look."""
    x, z, c = w / 2, h / 2, min(cut, w / 2 - 1e-3, h / 2 - 1e-3)
    return [(cx + px, cz + pz) for px, pz in (
        (x, z - c), (x - c, z), (-x + c, z), (-x, z - c), (-x, -z + c), (-x + c, -z), (x - c, -z), (x, -z + c))]


def pipe(points, r=0.03, sides=8, paint=RUBBER, glow=0.0, group=0.0, bend=6, name="pipe"):
    """A hose through points, rounded with a Catmull-Rom curve."""
    pts = [Vector(p) for p in points]
    path = []
    if len(pts) == 2:
        path = pts
    else:
        ext = [pts[0] * 2 - pts[1]] + pts + [pts[-1] * 2 - pts[-2]]
        for i in range(1, len(ext) - 2):
            p0, p1, p2, p3 = ext[i - 1:i + 3]
            for k in range(bend):
                t = k / bend
                path.append(0.5 * ((2 * p1) + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t
                                   + (3 * p1 - p0 - 3 * p2 + p3) * t * t * t))
        path.append(pts[-1])
    bm = bmesh.new()
    rings = []
    up = Vector((0, 0, 1))
    for i, p in enumerate(path):
        d = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
        s = d.cross(up)
        if s.length < 0.05:
            s = d.cross(Vector((1, 0, 0)))
        s.normalize()
        u = s.cross(d).normalized()
        rings.append([bm.verts.new(p + (s * math.cos(2 * math.pi * k / sides) + u * math.sin(2 * math.pi * k / sides)) * r)
                      for k in range(sides)])
    for a, b in zip(rings, rings[1:]):
        for i in range(sides):
            j = (i + 1) % sides
            bm.faces.new((a[i], a[j], b[j], b[i]))
    bm.faces.new(rings[0][::-1])
    bm.faces.new(rings[-1])
    return _emit(bm, name, paint, glow, group, 60)


def bolts(points, r=0.03, h=0.02, axis="Z", paint=STEEL):
    """Hex bolt heads at points, facing an axis ('X', 'Y', 'Z', '-X', ...)."""
    rot = {"Z": (0, 0, 0), "-Z": (180, 0, 0), "X": (0, 90, 0), "-X": (0, -90, 0), "Y": (-90, 0, 0), "-Y": (90, 0, 0)}[axis]
    return join([cyl(r, h, p, rot, sides=6, bevel=r * 0.2, seg=1, paint=paint) for p in points], "bolts")


def vent(size, n=4, loc=(0, 0, 0), rot=(0, 0, 0), paint=RUBBER, frame=PLATE, glow=0.0):
    """A framed louvre facing +Z: size is (x, y, depth)."""
    x, y, d = size
    t = min(x, y) * 0.1
    obs = [box((x, t, d), (0, y / 2 - t / 2, 0), bevel=t * 0.25, seg=1, paint=frame),
           box((x, t, d), (0, -y / 2 + t / 2, 0), bevel=t * 0.25, seg=1, paint=frame),
           box((t, y, d), (x / 2 - t / 2, 0, 0), bevel=t * 0.25, seg=1, paint=frame),
           box((t, y, d), (-x / 2 + t / 2, 0, 0), bevel=t * 0.25, seg=1, paint=frame),
           box((x - t, y - t, d * 0.3), (0, 0, -d * 0.35), bevel=0, paint=paint, glow=glow)]
    for i in range(n):
        yy = -y / 2 + t + (y - 2 * t) * (i + 0.5) / n
        obs.append(box((x - t, (y - 2 * t) / n * 0.55, d * 0.18), (0, yy, d * 0.05), (32, 0, 0), bevel=0.0, paint=frame))
    return _place(join(obs, "vent"), loc, rot)


# --- Working with objects -----------------------------------------------------------------------------------


def copy(ob, loc=(0, 0, 0), rot=(0, 0, 0), scale=None):
    o = ob.copy()
    o.data = ob.data.copy()
    bpy.context.scene.collection.objects.link(o)
    return _place(o, loc, rot, scale)


def move(ob, loc=(0, 0, 0), rot=(0, 0, 0), scale=None):
    return _place(ob, loc, rot, scale)


def mirror(ob, axis="X"):
    """A mirrored copy."""
    return copy(ob, scale=(-1, 1, 1) if axis == "X" else ((1, -1, 1) if axis == "Y" else (1, 1, -1)))


def both(ob, axis="X"):
    """The object and its mirror image, joined."""
    return join([ob, mirror(ob, axis)], ob.name)


def ring_of(ob, n, start=0.0):
    """n copies round the Z axis, joined."""
    name = ob.name  # gone with the object
    obs = [copy(ob, rot=(0, 0, start + 360.0 * i / n)) for i in range(n)]
    drop(ob)
    return join(obs, name)


def drop(ob):
    bpy.data.objects.remove(ob, do_unlink=True)


def join(obs, name=None):
    obs = [o for o in obs if o is not None]
    bm = bmesh.new()
    bm.loops.layers.float_color.new("Col")
    for o in obs:
        bm.from_mesh(o.data)
    me = bpy.data.meshes.new(name or obs[0].name)
    # Sharp edges travel with from_mesh.
    bm.to_mesh(me)
    bm.free()
    me.materials.append(_mat())
    out = bpy.data.objects.new(name or obs[0].name, me)
    bpy.context.scene.collection.objects.link(out)
    for o in obs:
        drop(o)
    return out


def part(name, obs, origin=(0, 0, 0), parent=None):
    """A named, separately moving piece of the robot. Its origin (hinge or centre) is `origin` in model space."""
    ob = join(obs if isinstance(obs, (list, tuple)) else [obs], name)
    ob.data.transform(Matrix.Translation(-Vector(origin)))
    ob.name = name
    ob.data.name = name
    ob["at"] = list(origin)
    _parts[name] = (ob, Vector(origin), parent)
    return ob


def tris():
    return {n: sum(len(p.vertices) - 2 for p in o.data.polygons) for n, (o, _, _) in _parts.items()}


# --- Bake and export ----------------------------------------------------------------------------------------


def _bake_mat(img, ao=0.6, edge=0.025):
    m = bpy.data.materials["Robot"]
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    em = nt.nodes.new("ShaderNodeEmission")
    comb = nt.nodes.new("ShaderNodeCombineColor")
    a = nt.nodes.new("ShaderNodeAmbientOcclusion")
    a.samples = 12
    a.inputs["Distance"].default_value = ao
    bev = nt.nodes.new("ShaderNodeBevel")
    bev.samples = 8
    bev.inputs["Radius"].default_value = edge
    geo = nt.nodes.new("ShaderNodeNewGeometry")
    dot = nt.nodes.new("ShaderNodeVectorMath")
    dot.operation = "DOT_PRODUCT"
    # Worn edges: where a rounded normal leaves the true one, and the surface is convex there.
    sub = nt.nodes.new("ShaderNodeMath")
    sub.operation = "SUBTRACT"
    sub.inputs[0].default_value = 1.0
    mul = nt.nodes.new("ShaderNodeMath")
    mul.operation = "MULTIPLY"
    mul.inputs[1].default_value = 7.0
    inv = nt.nodes.new("ShaderNodeAmbientOcclusion")
    inv.inside = True
    inv.samples = 8
    inv.inputs["Distance"].default_value = edge * 2.5
    conv = nt.nodes.new("ShaderNodeMath")
    conv.operation = "SUBTRACT"
    conv.inputs[0].default_value = 1.0
    edge_mul = nt.nodes.new("ShaderNodeMath")
    edge_mul.operation = "MULTIPLY"
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    up = nt.nodes.new("ShaderNodeMapRange")
    up.inputs["From Min"].default_value = -0.2
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = img
    nt.links.new(bev.outputs["Normal"], dot.inputs[0])
    nt.links.new(geo.outputs["Normal"], dot.inputs[1])
    nt.links.new(dot.outputs["Value"], sub.inputs[1])
    nt.links.new(sub.outputs[0], mul.inputs[0])
    nt.links.new(inv.outputs["AO"], conv.inputs[1])
    nt.links.new(mul.outputs[0], edge_mul.inputs[0])
    nt.links.new(conv.outputs[0], edge_mul.inputs[1])
    nt.links.new(geo.outputs["Normal"], sep.inputs[0])
    nt.links.new(sep.outputs["Z"], up.inputs["Value"])
    nt.links.new(a.outputs["AO"], comb.inputs[0])
    nt.links.new(edge_mul.outputs[0], comb.inputs[1])
    nt.links.new(up.outputs[0], comb.inputs[2])
    nt.links.new(comb.outputs[0], em.inputs["Color"])
    nt.links.new(em.outputs[0], out.inputs["Surface"])
    nt.nodes.active = tex
    return m


def _place_parts(world=True):
    for name, (ob, at, parent) in _parts.items():
        ob.parent = None
        ob.location = at if world else (at - _parts[parent][1] if parent else at)


def unwrap(margin=0.004):
    obs = [o for o, _, _ in _parts.values()]
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs:
        while o.data.uv_layers:
            o.data.uv_layers.remove(o.data.uv_layers[0])
        o.data.uv_layers.new(name="UVMap")
        o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=margin, area_weight=0.0, correct_aspect=True,
                             scale_to_bounds=False)
    bpy.ops.object.mode_set(mode="OBJECT")


def smooth_normals():
    for o, _, _ in _parts.values():
        md = o.modifiers.new("wn", "WEIGHTED_NORMAL")
        md.keep_sharp = True
        md.weight = 60


def finish(name, out_dir=None, size=1024, samples=24, ao=0.6, edge=0.025, bake=True):
    """Unwrap, bake the masks and write <name>.glb and <name>_mask.png next to the models folder."""
    out_dir = out_dir or os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
    os.makedirs(out_dir, exist_ok=True)
    unwrap()
    smooth_normals()
    _place_parts(world=True)
    sc = bpy.context.scene
    if bake:
        img = bpy.data.images.new("mask", size, size, alpha=False, float_buffer=False)
        img.colorspace_settings.name = "Non-Color"
        _bake_mat(img, ao, edge)
        sc.render.engine = "CYCLES"
        sc.cycles.device = "CPU"
        sc.cycles.samples = samples
        sc.render.bake.margin = 6
        sc.render.bake.use_clear = True
        bpy.ops.object.select_all(action="DESELECT")
        for o, _, _ in _parts.values():
            o.select_set(True)
        bpy.context.view_layer.objects.active = next(iter(_parts.values()))[0]
        bpy.ops.object.bake(type="EMIT")
        img.filepath_raw = os.path.join(out_dir, name + "_mask.png")
        img.file_format = "PNG"
        img.save()
    m = bpy.data.materials["Robot"]
    m.node_tree.nodes.clear()
    o = m.node_tree.nodes.new("ShaderNodeOutputMaterial")
    b = m.node_tree.nodes.new("ShaderNodeBsdfPrincipled")
    m.node_tree.links.new(b.outputs[0], o.inputs[0])
    for n, (ob, at, parent) in _parts.items():
        if parent:
            ob.parent = _parts[parent][0]
            ob.location = at - _parts[parent][1]
        else:
            ob.location = at
        if "at" in ob:
            del ob["at"]
    bpy.ops.object.select_all(action="DESELECT")
    for ob, _, _ in _parts.values():
        ob.select_set(True)
        ob.data.color_attributes.active_color_index = 0
    bpy.ops.export_scene.gltf(filepath=os.path.join(out_dir, name + ".glb"), export_format="GLB", use_selection=True,
                              # By name and nothing else: "ACTIVE" puts a plain white one in front, and Godot reads only the first.
                              export_vertex_color="NAME", export_vertex_color_name="Col", export_all_vertex_colors=False,
                              export_apply=True, export_yup=True,
                              export_animations=False, export_materials="EXPORT", export_tangents=False)
    t = tris()
    print("EXPORTED", name, sum(t.values()), "tris", t)
    _place_parts(world=True)


# --- Preview ------------------------------------------------------------------------------------------------

PALETTE = {HULL: (0.030, 0.034, 0.042), PLATE: (0.10, 0.108, 0.12), STEEL: (0.42, 0.42, 0.43), RUBBER: (0.012, 0.012, 0.014),
           ACCENT: (0.22, 0.045, 0.02), CLOTH: (0.055, 0.05, 0.055), MARK: (0.62, 0.60, 0.54), GLOW: (0.02, 0.9, 0.75)}


def preview(path, view=(1.0, 1.3, 0.55), size=(960, 640), samples=24, zoom=1.0, lens=50, target=None, glow=(0.05, 1.0, 0.82)):
    """A quick Cycles picture in golden light, to judge the shape. `view` is the direction the camera sits in."""
    sc = bpy.context.scene
    m = bpy.data.materials["Robot"]
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    b = nt.nodes.new("ShaderNodeBsdfPrincipled")
    col = nt.nodes.new("ShaderNodeVertexColor")
    col.layer_name = "Col"
    sep = nt.nodes.new("ShaderNodeSeparateColor")
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.interpolation = "CONSTANT"
    els = ramp.color_ramp.elements
    while len(els) > 1:
        els.remove(els[-1])
    for s in range(8):
        e = els[0] if s == 0 else els.new(max(0.0, (s - 0.5) / 7.0))
        e.position = 0.0 if s == 0 else (s - 0.5) / 7.0
        e.color = (*PALETTE[s], 1)
    nt.links.new(col.outputs[0], sep.inputs[0])
    nt.links.new(sep.outputs[0], ramp.inputs[0])
    nt.links.new(ramp.outputs[0], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 0.42
    b.inputs["Metallic"].default_value = 0.35
    b.inputs["Emission Color"].default_value = (*glow, 1)
    mul = nt.nodes.new("ShaderNodeMath")
    mul.operation = "MULTIPLY"
    mul.inputs[1].default_value = 6.0
    nt.links.new(sep.outputs[1], mul.inputs[0])
    nt.links.new(mul.outputs[0], b.inputs["Emission Strength"])
    nt.links.new(b.outputs[0], out.inputs[0])
    lo = Vector((1e9, 1e9, 1e9))
    hi = -lo
    bpy.context.view_layer.update()
    for o, at, _ in _parts.values():
        for c in o.bound_box:
            w = o.matrix_world @ Vector(c)
            lo = Vector(map(min, lo, w))
            hi = Vector(map(max, hi, w))
    mid = Vector(target) if target else (lo + hi) / 2
    rad = (hi - lo).length / 2
    for o in list(sc.objects):
        if o.type in ("LIGHT", "CAMERA"):
            bpy.data.objects.remove(o)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    cam.data.lens = lens
    d = Vector(view).normalized()
    fov = 2 * math.atan(18.0 / lens)
    cam.location = mid + d * (rad / math.sin(fov / 2) * 0.72 / zoom)
    cam.rotation_euler = (mid - cam.location).to_track_quat("-Z", "Y").to_euler()
    sc.camera = cam
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 4.5
    sun.data.color = (1.0, 0.78, 0.55)
    sun.data.angle = 0.03
    sun.rotation_euler = (math.radians(58), 0, math.radians(125))
    sc.collection.objects.link(sun)
    w = sc.world or bpy.data.worlds.new("w")
    sc.world = w
    w.use_nodes = True
    w.node_tree.nodes.clear()
    bg = w.node_tree.nodes.new("ShaderNodeBackground")
    bg.inputs[0].default_value = (0.42, 0.52, 0.72, 1)
    bg.inputs[1].default_value = 0.75
    wo = w.node_tree.nodes.new("ShaderNodeOutputWorld")
    w.node_tree.links.new(bg.outputs[0], wo.inputs[0])
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = samples
    sc.cycles.use_denoising = True
    sc.render.resolution_x, sc.render.resolution_y = size
    sc.render.film_transparent = False
    sc.view_settings.view_transform = "AgX"
    sc.render.image_settings.file_format = "PNG"
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)
