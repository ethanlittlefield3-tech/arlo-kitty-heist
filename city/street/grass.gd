class_name CityGrass extends RefCounted
## Grass that stands up from the lawns, and weeds along the edges of the bare lots. One draw call a
## tile, and only for the tiles near the player.

const TILE := 12.0
const SEEN := 44.0
const Y := 0.14
const BLADES := 12
const GREEN := [Color(0.20, 0.27, 0.065), Color(0.27, 0.30, 0.08), Color(0.40, 0.34, 0.12), Color(0.15, 0.22, 0.06)]
## Where weeds grow: x, z, width, depth.
const WEEDS := [[-117.6, -33.6, 59.0, 0.9], [-117.6, 0.6, 59.0, 1.0], [-118, -33, 1.0, 34], [-59.2, -33, 0.9, 34], [-101.0, 12.0, 47.5, 0.8], [-101.3, 12, 0.9, 37], [-101, 48.6, 47, 0.9]]

static var _mat: ShaderMaterial

static func mat() -> ShaderMaterial:
	if _mat == null: _mat = ShaderMaterial.new(); _mat.shader = preload("res://city/street/grass.gdshader"); _mat.resource_name = &"grass"
	return _mat

static func grow(lawns: Array[Rect2], parent: Node3D) -> void:
	CityWind.join(mat()); var root := Node3D.new(); root.name = &"Grass"; parent.add_child(root); var tuft := _tuft(); var r := RandomNumberGenerator.new(); r.seed = 77
	for lawn in lawns:
		var nx := ceili(lawn.size.x / TILE); var nz := ceili(lawn.size.y / TILE); var s := Vector2(lawn.size.x / nx, lawn.size.y / nz)
		for i in nx: for k in nz: _tile(Rect2(lawn.position + Vector2(i, k) * s, s), roundi(s.x * s.y * 2.6), tuft, r, root)
	for w in WEEDS:
		var strip := Rect2(w[0], w[1], w[2], w[3]); var n := ceili(maxf(strip.size.x, strip.size.y) / (TILE * 1.5)); var part := strip.size / Vector2(n if strip.size.x > strip.size.y else 1, n if strip.size.y >= strip.size.x else 1)
		for i in n: _tile(Rect2(strip.position + (Vector2(part.x * i, 0) if strip.size.x > strip.size.y else Vector2(0, part.y * i)), part), roundi(part.x * part.y * 2.0), tuft, r, root)

static func _tile(a: Rect2, n: int, tuft: Mesh, r: RandomNumberGenerator, root: Node3D) -> void:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = tuft; mm.instance_count = n; var mid := a.get_center()
	for i in n:
		var p := Vector2(r.randf_range(a.position.x + 0.2, a.end.x - 0.2), r.randf_range(a.position.y + 0.2, a.end.y - 0.2)); var dry := 0.5 + 0.5 * sin(p.x * 0.31 + 1.7 * sin(p.y * 0.23)) * cos(p.y * 0.37)
		var tall := r.randf_range(0.75, 1.25) * lerpf(1.15, 0.8, dry); var c: Color = (GREEN[r.randi() % 4] as Color).lerp(GREEN[2], dry * 0.7) * r.randf_range(0.85, 1.15)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(1.0, tall, 1.0)), Vector3(p.x - mid.x, 0, p.y - mid.y))); mm.set_instance_color(i, c)
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = mat(); mi.position = Vector3(mid.x, Y, mid.y); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = SEEN + a.size.length() * 0.5; mi.extra_cull_margin = 0.6; root.add_child(mi)

static func _tuft() -> ArrayMesh:
	var r := RandomNumberGenerator.new(); r.seed = 3; var v := PackedVector3Array(); var n := PackedVector3Array(); var uv := PackedVector2Array(); var c := PackedColorArray()
	for i in BLADES:
		var a := TAU * i / BLADES + r.randf_range(-0.3, 0.3); var foot := Vector3(cos(a), 0, sin(a)) * r.randf_range(0.03, 0.30); var side := Vector3(-sin(a + 0.8), 0, cos(a + 0.8)) * r.randf_range(0.014, 0.024)
		var tip := foot + Vector3(cos(a), 0, sin(a)) * r.randf_range(0.02, 0.14) + Vector3.UP * r.randf_range(0.15, 0.36); var t := r.randf_range(0.8, 1.15)
		for q in [[foot - side, 0.0], [foot + side, 0.0], [tip, 1.0]]: v.append(q[0]); n.append(Vector3.UP); uv.append(Vector2(0.5, q[1])); c.append(Color(t, t, t))
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = n; arr[Mesh.ARRAY_TEX_UV] = uv; arr[Mesh.ARRAY_COLOR] = c
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); return m
