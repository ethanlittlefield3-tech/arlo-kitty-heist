class_name CityShade extends MultiMeshInstance3D
## What the sun sees of a house: one plain cube for every block its pieces are made of, all in one
## draw call. Their real meshes have bevels, bars and lamps that no shadow shows, and the sun draws
## up to four pictures of everything, so this is most of what a street costs to draw.
## A cube carries the same four numbers as its piece (moving.gdshaderinc): it falls with the piece,
## and it is gone when the piece is cut up or hidden.

static var _cube: ArrayMesh
static var _bodies := {}

var _first := PackedInt32Array()          # part -> its first cube; the next part's first is the end
var _buf := PackedFloat32Array()          # what the card was last given, 16 numbers a cube
var _new := false                         # changed since then

## `rest`: where each part is. `blocks`: for each part the places of a unit cube, in the part's space.
static func of(rest: Array[Transform3D], blocks: Array, slot: int, area: AABB) -> CityShade:
	var s := CityShade.new(); s.name = &"Shade"; s._first.resize(rest.size() + 1); var n := 0
	for i in rest.size(): s._first[i] = n; n += (blocks[i] as Array).size()
	s._first[rest.size()] = n
	if n == 0: return s
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = cube(); mm.instance_count = n
	var buf := PackedFloat32Array(); buf.resize(n * 16); var o := 0
	for i in rest.size():
		for q: Transform3D in blocks[i]:
			var t := rest[i] * q
			buf[o] = t.basis.x.x; buf[o + 1] = t.basis.y.x; buf[o + 2] = t.basis.z.x; buf[o + 3] = t.origin.x
			buf[o + 4] = t.basis.x.y; buf[o + 5] = t.basis.y.y; buf[o + 6] = t.basis.z.y; buf[o + 7] = t.origin.y
			buf[o + 8] = t.basis.x.z; buf[o + 9] = t.basis.y.z; buf[o + 10] = t.basis.z.z; buf[o + 11] = t.origin.z
			buf[o + 12] = slot; o += 16
	mm.buffer = buf; s._buf = buf; mm.physics_interpolation_quality = MultiMesh.INTERP_QUALITY_FAST
	s.multimesh = mm; s.top_level = true; s.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	s.custom_aabb = area; s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	return s

## The same four numbers the part's own row gets. Only noted: `hand_over` gives them to the card once
## a picture. (`MultiMesh.set_instance_*` would read everything back from the card first, and wait for it.)
func show_part(p: int, c: Color) -> void:
	for i in range(_first[p], _first[p + 1]):
		var o := i * 16 + 12
		_buf[o] = c.r; _buf[o + 1] = c.g; _buf[o + 2] = c.b; _buf[o + 3] = c.a; _new = true

func hand_over() -> void:
	if _new:
		_new = false
		multimesh.buffer = _buf

static func cube() -> ArrayMesh:
	if _cube: return _cube
	_cube = ArrayMesh.new(); var a := BoxMesh.new().get_mesh_arrays(); var b := []; b.resize(Mesh.ARRAY_MAX)
	for k in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_INDEX]: b[k] = a[k]
	_cube.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b)
	var m := ShaderMaterial.new(); m.shader = preload("res://city/kit/shade.gdshader"); _cube.surface_set_material(0, m)
	return _cube

## The same for one thing that moves by itself (a car, a barrel): a child that only throws a shadow.
## `boxes`: [[size, middle, turn] ...], about where the thing is solid. Shared by all with the same `key`.
## Only the far sides are drawn, so that a rounded thing does not lie in the shadow of its own box.
static func body(key: StringName, boxes: Array, reach := 90.0) -> MeshInstance3D:
	if not _bodies.has(key):
		var a := BoxMesh.new().get_mesh_arrays(); var v := PackedVector3Array(); var n := PackedVector3Array(); var i := PackedInt32Array()
		for q in boxes:
			var t := Transform3D((q[2] if q.size() > 2 else Basis.IDENTITY) * Basis.from_scale(q[0]), q[1]); var o := v.size()
			for k in (a[Mesh.ARRAY_VERTEX] as PackedVector3Array): v.append(t * k)
			for k in (a[Mesh.ARRAY_NORMAL] as PackedVector3Array): n.append((t.basis.orthonormalized() * k).normalized())
			for k in (a[Mesh.ARRAY_INDEX] as PackedInt32Array): i.append(o + k)
		var b := []; b.resize(Mesh.ARRAY_MAX); b[Mesh.ARRAY_VERTEX] = v; b[Mesh.ARRAY_NORMAL] = n; b[Mesh.ARRAY_INDEX] = i
		var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b)
		var mt := StandardMaterial3D.new(); mt.cull_mode = BaseMaterial3D.CULL_FRONT; mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.surface_set_material(0, mt); _bodies[key] = m
	var s := MeshInstance3D.new(); s.name = &"Shade"; s.mesh = _bodies[key]; s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY; s.visibility_range_end = reach
	return s

## [[size, middle, turn] ...] from physics shapes: [[shape, place] ...].
static func boxes_of(shapes: Array) -> Array:
	var out := []
	for q in shapes:
		var s: Shape3D = q[0]; var t: Transform3D = q[1]
		if s is BoxShape3D: out.append([(s as BoxShape3D).size, t.origin, t.basis])
		elif s is CylinderShape3D:
			var c := s as CylinderShape3D; var w := c.radius * 1.5
			for k in 2: out.append([Vector3(w, c.height, w), t.origin, t.basis * Basis(Vector3.UP, PI / 4 * k)])
		elif s is SphereShape3D:
			var r := (s as SphereShape3D).radius * 1.24
			for k in 3: out.append([Vector3.ONE * r, t.origin, Basis(Vector3(1, 1, 0).normalized(), 0.6 * k)])
	return out
