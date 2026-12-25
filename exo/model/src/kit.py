"""A small kit for hard-surface parts in Blender's Python (bpy 5.3): beveled boxes, tubes, hoses,
bolts and letters are joined into named parts, unwrapped into one atlas, painted by nodes (edge wear,
dust in the corners, stripes) and baked into two textures. Forward is +Y, up is +Z, right is +X; the
glTF export turns that into Godot's -Z forward, +Y up.
"""
import math
import os

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

# color (linear), roughness, metal, what shows on worn edges (color, roughness, metal), wear amount
MATS = {
    "white": ((0.70, 0.665, 0.59), 0.50, 0.0, ((0.20, 0.19, 0.18), 0.45, 0.6), 0.75),
    "orange": ((0.93, 0.215, 0.022), 0.46, 0.0, ((0.24, 0.20, 0.17), 0.42, 0.7), 0.8),
    "dark": ((0.050, 0.053, 0.060), 0.52, 0.55, ((0.30, 0.29, 0.28), 0.36, 1.0), 0.55),
    "gun": ((0.155, 0.152, 0.150), 0.40, 1.0, ((0.48, 0.46, 0.43), 0.30, 1.0), 0.7),
    "steel": ((0.52, 0.505, 0.48), 0.27, 1.0, ((0.75, 0.73, 0.70), 0.2, 1.0), 0.4),
    "rubber": ((0.020, 0.020, 0.022), 0.82, 0.0, ((0.06, 0.06, 0.06), 0.7, 0.0), 0.3),
    "brass": ((0.68, 0.40, 0.13), 0.34, 1.0, ((0.9, 0.62, 0.3), 0.25, 1.0), 0.5),
    "stripe": ((0.93, 0.27, 0.022), 0.5, 0.0, ((0.24, 0.20, 0.17), 0.42, 0.7), 0.9),
    "ink": ((0.03, 0.03, 0.034), 0.6, 0.0, ((0.60, 0.57, 0.50), 0.5, 0.0), 0.5),
    "glow": ((1.0, 1.0, 1.0), 0.5, 0.0, ((1, 1, 1), 0.5, 0.0), 0.0),
}


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def _xf(at, rot):
    return Matrix.Translation(Vector(at)) @ Euler([math.radians(a) for a in rot], "XYZ").to_matrix().to_4x4()


AXIS = {"Z": (0, 0, 0), "Y": (-90, 0, 0), "X": (0, 90, 0), "-Y": (90, 0, 0), "-X": (0, -90, 0), "-Z": (180, 0, 0)}


class Part:
    """One piece that moves as a whole. Its origin is its joint."""

    all = {}

    def __init__(self, name, parent=None, at=(0, 0, 0), rot=(0, 0, 0), group="view"):
        self.name, self.parent, self.at, self.rot, self.group = name, parent, at, rot, group
        self.bm = bmesh.new()
        self.mats = []
        Part.all[name] = self

    def _slot(self, mat):
        if mat not in self.mats:
            self.mats.append(mat)
        return self.mats.index(mat)

    def _take(self, bm, mat, m, smooth=True):
        slot = self._slot(mat)
        for f in bm.faces:
            f.material_index = slot
            f.smooth = smooth
        bmesh.ops.transform(bm, matrix=m, verts=bm.verts)
        if m.determinant() < 0:
            bmesh.ops.reverse_faces(bm, faces=bm.faces)
        me = bpy.data.meshes.new("t")
        bm.to_mesh(me)
        bm.free()
        self.bm.from_mesh(me)
        bpy.data.meshes.remove(me)
        return self

    def box(self, size, at=(0, 0, 0), mat="white", bev=0.008, seg=2, rot=(0, 0, 0), taper=None, slide=(0, 0), cuts=()):
        """`taper` = (x, z) scale of the +Y end, `slide` = (x, z) shift of it. `cuts` = boxes taken out."""
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1.0)
        for v in bm.verts:
            v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
            if v.co.y > 0:
                if taper:
                    v.co.x *= taper[0]
                    v.co.z *= taper[1]
                v.co.x += slide[0]
                v.co.z += slide[1]
        if cuts:
            bm = _cut(bm, cuts)
        if bev > 0:
            _bevel(bm, bev, seg)
        return self._take(bm, mat, _xf(at, rot))

    def prism(self, pts, depth, at=(0, 0, 0), axis="X", mat="white", bev=0.008, seg=2, rot=(0, 0, 0), cuts=()):
        """A flat outline given depth. With axis X the outline is (y, z); with Z it is (x, y); with Y (x, z)."""
        bm = bmesh.new()
        lo, hi = [], []
        for a, b in pts:
            for side, bag in ((-0.5, lo), (0.5, hi)):
                d = side * depth
                co = {"X": (d, a, b), "Y": (a, d, b), "Z": (a, b, d)}[axis]
                bag.append(bm.verts.new(co))
        n = len(pts)
        bm.faces.new(lo)
        bm.faces.new(list(reversed(hi)))
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((lo[j], lo[i], hi[i], hi[j]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        if cuts:
            bm = _cut(bm, cuts)
        if bev > 0:
            _bevel(bm, bev, seg)
        return self._take(bm, mat, _xf(at, rot))

    def cyl(self, r, h, at=(0, 0, 0), axis="Y", mat="gun", bev=0.004, seg=2, sides=24, r2=None, rot=None):
        bm = bmesh.new()
        bmesh.ops.create_cone(bm, cap_ends=True, segments=sides, radius1=r, radius2=r if r2 is None else r2, depth=h)
        if bev > 0:
            _bevel(bm, bev, seg, angle=40)
        return self._take(bm, mat, _xf(at, rot or AXIS[axis]))

    def lathe(self, profile, at=(0, 0, 0), axis="Y", mat="gun", sides=28, rot=None):
        """`profile` = [(radius, along the axis)], closed at both ends when the radius is 0."""
        bm = bmesh.new()
        rings = []
        for r, h in profile:
            if r <= 1e-6:
                rings.append([bm.verts.new((0, 0, h))])
            else:
                rings.append([bm.verts.new((r * math.cos(math.tau * i / sides), r * math.sin(math.tau * i / sides), h)) for i in range(sides)])
        for a, b in zip(rings, rings[1:]):
            for i in range(sides):
                j = (i + 1) % sides
                if len(a) == 1 and len(b) == 1:
                    continue
                if len(a) == 1:
                    bm.faces.new((a[0], b[j], b[i]))
                elif len(b) == 1:
                    bm.faces.new((a[i], a[j], b[0]))
                else:
                    bm.faces.new((a[i], a[j], b[j], b[i]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        return self._take(bm, mat, _xf(at, rot or AXIS[axis]))

    def hose(self, pts, r=0.012, mat="rubber", sides=10, steps=10, rings=False):
        """A soft tube through the points."""
        path = _smooth(pts, steps)
        bm = bmesh.new()
        prev, up = None, Vector((0, 0, 1))
        for i, p in enumerate(path):
            t = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
            side = t.cross(up)
            if side.length < 0.05:
                side = t.cross(Vector((1, 0, 0)))
            side.normalize()
            nup = side.cross(t).normalized()
            up = nup
            rr = r * (1.13 if rings and i % 2 else 1.0)
            ring = [bm.verts.new(p + (side * math.cos(math.tau * k / sides) + nup * math.sin(math.tau * k / sides)) * rr) for k in range(sides)]
            if prev:
                for k in range(sides):
                    j = (k + 1) % sides
                    bm.faces.new((prev[k], prev[j], ring[j], ring[k]))
            else:
                bm.faces.new(ring)
            prev = ring
        bm.faces.new(list(reversed(prev)))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        return self._take(bm, mat, Matrix.Identity(4))

    def bolt(self, at, axis="Z", r=0.009, mat="gun", rot=None):
        self.cyl(r * 1.35, 0.003, at, axis, mat, 0.001, 1, 14, rot=rot)
        m = _xf(at, rot or AXIS[axis])
        top = m @ Vector((0, 0, 0.004))
        return self.cyl(r, 0.007, top, axis, mat, 0.0012, 1, 6, rot=rot)

    def bolts(self, ats, axis="Z", r=0.009, mat="gun", rot=None):
        for a in ats:
            self.bolt(a, axis, r, mat, rot)
        return self

    def words(self, text, size, at, rot, mat="ink", thick=0.0006):
        cu = bpy.data.curves.new("w", "FONT")
        cu.body = text
        cu.size = size
        cu.align_x = "CENTER"
        cu.align_y = "CENTER"
        cu.extrude = thick
        cu.resolution_u = 3
        ob = bpy.data.objects.new("w", cu)
        bpy.context.scene.collection.objects.link(ob)
        dg = bpy.context.evaluated_depsgraph_get()
        me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
        bm = bmesh.new()
        bm.from_mesh(me)
        bpy.data.objects.remove(ob)
        bpy.data.meshes.remove(me)
        return self._take(bm, mat, _xf(at, rot), smooth=False)

    def mirrored(self, name, parent=None, at=None, group=None):
        """The same part for the other side."""
        p = Part(name, parent, at if at is not None else (-self.at[0], self.at[1], self.at[2]), self.rot, group or self.group)
        p.mats = list(self.mats)
        p.bm = self.bm.copy()
        bmesh.ops.transform(p.bm, matrix=Matrix.Scale(-1, 4, (1, 0, 0)), verts=p.bm.verts)
        bmesh.ops.reverse_faces(p.bm, faces=p.bm.faces)
        return p


def _bevel(bm, w, seg, angle=25):
    lim = math.radians(angle)
    edges = [e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0) > lim]
    if edges:
        bmesh.ops.bevel(bm, geom=edges, offset=w, offset_type="OFFSET", segments=seg, profile=0.62, affect="EDGES", clamp_overlap=True)


def _smooth(pts, steps):
    pts = [Vector(p) for p in pts]
    pts = [pts[0] * 2 - pts[1]] + pts + [pts[-1] * 2 - pts[-2]]
    out = []
    for i in range(1, len(pts) - 2):
        a, b, c, d = pts[i - 1 : i + 3]
        for s in range(steps):
            t = s / steps
            out.append(0.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t * t * t))
    out.append(pts[-2])
    return out


def _cut(bm, cuts):
    """Takes boxes (size, at, rot) out of a mesh."""
    me = bpy.data.meshes.new("a")
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new("a", me)
    bpy.context.scene.collection.objects.link(ob)
    knives = []
    for c in cuts:
        size, at = c[0], c[1]
        rot = c[2] if len(c) > 2 else (0, 0, 0)
        k = bmesh.new()
        if isinstance(size, (int, float)) or len(size) == 2:       # (radius, height): a round hole
            r, h = size
            bmesh.ops.create_cone(k, cap_ends=True, segments=24, radius1=r, radius2=r, depth=h)
        else:
            bmesh.ops.create_cube(k, size=1.0)
            for v in k.verts:
                v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
        bmesh.ops.transform(k, matrix=_xf(at, rot), verts=k.verts)
        kme = bpy.data.meshes.new("k")
        k.to_mesh(kme)
        k.free()
        ko = bpy.data.objects.new("k", kme)
        bpy.context.scene.collection.objects.link(ko)
        mod = ob.modifiers.new("b", "BOOLEAN")
        mod.operation = "DIFFERENCE"
        mod.solver = "EXACT"
        mod.object = ko
        knives.append(ko)
    dg = bpy.context.evaluated_depsgraph_get()
    done = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    out = bmesh.new()
    out.from_mesh(done)
    for o in knives + [ob]:
        bpy.data.objects.remove(o)
    bpy.data.meshes.remove(done)
    bmesh.ops.dissolve_limit(out, angle_limit=0.01, verts=out.verts, edges=out.edges)
    return out


# --- paint --------------------------------------------------------------------

def _material(name):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    color, rough, metal, (wc, wr, wm), wear = MATS[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    t = m.node_tree
    n, l = t.nodes, t.links
    n.clear()

    def add(kind, **kw):
        x = n.new(kind)
        for k, v in kw.items():
            setattr(x, k, v)
        return x

    def math_(op, a, b=None, clamp=False):
        x = add("ShaderNodeMath", operation=op, use_clamp=clamp)
        for i, v in enumerate((a, b)):
            if v is None:
                continue
            if isinstance(v, (int, float)):
                x.inputs[i].default_value = v
            else:
                l.new(v, x.inputs[i])
        return x.outputs[0]

    def mix(f, a, b):
        x = add("ShaderNodeMix", data_type="RGBA")
        for sock, v in ((x.inputs[0], f), (x.inputs[6], a), (x.inputs[7], b)):
            if hasattr(v, "is_output"):
                l.new(v, sock)
            elif isinstance(v, (int, float)):
                sock.default_value = v
            else:
                sock.default_value = (*v, 1)
        return x.outputs[2]

    def mixf(f, a, b):
        x = add("ShaderNodeMix", data_type="FLOAT")
        for sock, v in ((x.inputs[0], f), (x.inputs[2], a), (x.inputs[3], b)):
            if hasattr(v, "is_output"):
                l.new(v, sock)
            else:
                sock.default_value = v
        return x.outputs[0]

    def noise(scale, detail=4.0, rough_=0.6, stretch=None):
        co = add("ShaderNodeTexCoord").outputs["Object"]
        if stretch:
            mp = add("ShaderNodeMapping")
            mp.inputs["Scale"].default_value = stretch
            l.new(co, mp.inputs[0])
            co = mp.outputs[0]
        x = add("ShaderNodeTexNoise")
        x.inputs["Scale"].default_value = scale
        x.inputs["Detail"].default_value = detail
        x.inputs["Roughness"].default_value = rough_
        l.new(co, x.inputs["Vector"])
        return x.outputs[0]

    def ramp(v, lo, hi):
        x = add("ShaderNodeMapRange", interpolation_type="SMOOTHSTEP")
        l.new(v, x.inputs[0])
        x.inputs[1].default_value = lo
        x.inputs[2].default_value = hi
        return x.outputs[0]

    geo = add("ShaderNodeNewGeometry")
    bev = add("ShaderNodeBevel", samples=8)
    bev.inputs[0].default_value = 0.0075
    dot = add("ShaderNodeVectorMath", operation="DOT_PRODUCT")
    l.new(bev.outputs[0], dot.inputs[0])
    l.new(geo.outputs["True Normal"], dot.inputs[1])
    edge = ramp(math_("SUBTRACT", 1.0, dot.outputs["Value"]), 0.015, 0.16)
    ao = add("ShaderNodeAmbientOcclusion", samples=16, only_local=True)
    ao.inputs["Distance"].default_value = 0.16
    aov = ao.outputs["AO"]

    base = color
    if name == "stripe":
        co = add("ShaderNodeTexCoord").outputs["Object"]
        sep = add("ShaderNodeSeparateXYZ")
        l.new(co, sep.inputs[0])
        s = math_("ADD", math_("ADD", sep.outputs[0], sep.outputs[1]), sep.outputs[2])
        s = math_("FRACT", math_("MULTIPLY", s, 17.0))
        s = math_("GREATER_THAN", s, 0.5)
        base = mix(s, color, (0.028, 0.028, 0.03))

    # worn edges: paint chips off where the noise says so, plus long thin scratches
    chips = math_("MULTIPLY", edge, ramp(noise(26, 5), 0.46, 0.60))
    scr = math_("MULTIPLY", ramp(noise(9, 6, 0.75, (6, 1, 6)), 0.655, 0.70), 0.35)
    w = math_("MULTIPLY", math_("ADD", chips, scr, True), wear, True)
    # dust sits in the corners, a slow stain runs over everything
    dust = math_("MULTIPLY", math_("SUBTRACT", 1.0, ramp(aov, 0.25, 0.92)), 0.55)
    stain = ramp(noise(3.2, 5, 0.65), 0.35, 0.75)
    c1 = mix(math_("MULTIPLY", stain, 0.16), base, (0.13, 0.115, 0.095))
    c2 = mix(math_("MULTIPLY", edge, 0.22), c1, (0.95, 0.90, 0.82)) if name in ("white", "orange", "stripe") else c1
    c3 = mix(w, c2, wc)
    c4 = mix(dust, c3, (0.055, 0.047, 0.040))
    rv = mixf(w, math_("ADD", rough, math_("MULTIPLY", math_("SUBTRACT", noise(14, 4), 0.5), 0.22)), wr)
    rv = mixf(dust, rv, 0.85)
    mv = mixf(w, metal, wm)
    mv = mixf(dust, mv, math_("MULTIPLY", metal, 0.4))
    orm = add("ShaderNodeCombineColor")
    l.new(ramp(aov, 0.0, 0.95), orm.inputs[0])
    l.new(rv, orm.inputs[1])
    l.new(mv, orm.inputs[2])

    out = add("ShaderNodeOutputMaterial")
    look = add("ShaderNodeBsdfPrincipled")
    if name == "glow":
        look.inputs["Emission Color"].default_value = (1.0, 0.35, 0.06, 1)
        look.inputs["Emission Strength"].default_value = 5.0
    l.new(c4, look.inputs["Base Color"])
    l.new(rv, look.inputs["Roughness"])
    l.new(mv, look.inputs["Metallic"])
    l.new(look.outputs[0], out.inputs[0])
    em = add("ShaderNodeEmission", name="BakeOut", label="BakeOut")
    img = add("ShaderNodeTexImage", name="BakeTo", label="BakeTo")
    m["color"] = "x"
    m.node_tree.nodes["BakeOut"]["_"] = 1
    _socks[name] = (c4, orm.outputs[0], look.outputs[0], out.inputs[0], em, img)
    return m


_socks = {}


def bake_mode(which):
    """Switches every material: "look" (to render), "color" or "orm" (to bake)."""
    for name, (c, orm, look, surf, em, _img) in _socks.items():
        t = bpy.data.materials[name].node_tree
        if which == "look":
            t.links.new(look, surf)
        else:
            t.links.new(c if which == "color" else orm, em.inputs[0])
            t.links.new(em.outputs[0], surf)


# --- objects, atlas, export ---------------------------------------------------

def objects(group=None):
    """Turns the parts into objects, children under their parents."""
    obs = {}
    for p in Part.all.values():
        if group and p.group != group:
            continue
        me = bpy.data.meshes.new(p.name)
        bmesh.ops.remove_doubles(p.bm, verts=p.bm.verts, dist=1e-6)
        p.bm.to_mesh(me)
        for m in p.mats:
            me.materials.append(_material(m))
        ob = bpy.data.objects.new(p.name, me)
        ob.matrix_local = _xf(p.at, p.rot)
        bpy.context.scene.collection.objects.link(ob)
        wn = ob.modifiers.new("wn", "WEIGHTED_NORMAL")
        wn.mode = "FACE_AREA_WITH_ANGLE"
        wn.weight = 60
        wn.keep_sharp = True
        obs[p.name] = ob
    for p in Part.all.values():
        if p.name in obs and p.parent in obs:
            obs[p.name].parent = obs[p.parent]
    bpy.context.view_layer.update()
    return obs


def atlas(obs, margin=0.0016):
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs:
        o.select_set(True)
        if not o.data.uv_layers:
            o.data.uv_layers.new(name="Atlas")
    bpy.context.view_layer.objects.active = obs[0]
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.0, area_weight=0.0, scale_to_bounds=False)
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.average_islands_scale()
    bpy.ops.uv.pack_islands(udim_source="CLOSEST_UDIM", rotate=True, margin_method="FRACTION", margin=margin, shape_method="AABB")
    bpy.ops.object.mode_set(mode="OBJECT")


def bake(obs, size, out, name, spp=12):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = spp
    sc.cycles.use_denoising = False
    sc.render.bake.margin = 6
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    files = []
    for which in ("color", "orm"):
        im = bpy.data.images.new("%s_%s" % (name, which), size, size, alpha=False, float_buffer=False)
        im.colorspace_settings.name = "sRGB" if which == "color" else "Non-Color"
        for _c, _o, _l, _s, _e, node in _socks.values():
            node.image = im
            node.id_data.nodes.active = node
        bake_mode(which)
        bpy.ops.object.bake(type="EMIT", use_clear=True)
        im.filepath_raw = os.path.join(out, "%s_%s.png" % (name, which))
        im.file_format = "PNG"
        im.save()
        files.append(im.filepath_raw)
    bake_mode("look")
    return files


def export(obs, path):
    """One file with every part. What glows gets a slot of its own ("light"), the rest is "hull"."""
    bpy.ops.object.select_all(action="DESELECT")
    plain = bpy.data.materials.get("hull") or bpy.data.materials.new("hull")
    glow = bpy.data.materials.get("light") or bpy.data.materials.new("light")
    for o in obs:
        o.select_set(True)
        me = o.data
        names = [m.name for m in me.materials]
        lit = [names[p.material_index] == "glow" for p in me.polygons]
        me.materials.clear()
        if not all(lit):
            me.materials.append(plain)
        if any(lit):
            me.materials.append(glow)
        me.polygons.foreach_set("material_index", [1 if x and not all(lit) else 0 for x in lit])
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_apply=True, export_yup=True,
                              export_image_format="NONE", export_animations=False, export_tangents=False, export_extras=False)


def picture(path, eye, look, fov=50, size=(960, 600), spp=24, sun=(-55, 0, 35), power=4.0, fill=0.55):
    sc = bpy.context.scene
    cam = bpy.data.objects.get("cam")
    if cam is None:
        cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
        sc.collection.objects.link(cam)
        s = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
        sc.collection.objects.link(s)
        s.data.energy = power
        s.data.angle = 0.03
        s.data.color = (1.0, 0.80, 0.58)
        w = bpy.data.worlds.new("w")
        sc.world = w
        w.use_nodes = True
        w.node_tree.nodes["Background"].inputs[0].default_value = (0.50, 0.60, 0.80, 1)
        w.node_tree.nodes["Background"].inputs[1].default_value = fill
    bpy.data.objects["sun"].rotation_euler = [math.radians(a) for a in sun]
    cam.data.angle = math.radians(fov)
    cam.data.clip_start = 0.01
    cam.location = eye
    cam.rotation_euler = (Vector(look) - Vector(eye)).to_track_quat("-Z", "Y").to_euler()
    sc.camera = cam
    sc.render.engine = "CYCLES"
    sc.cycles.samples = spp
    sc.cycles.use_denoising = True
    sc.render.resolution_x, sc.render.resolution_y = size
    sc.view_settings.view_transform = "AgX"
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)
