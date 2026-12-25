class_name CityLitter extends MultiMeshInstance3D
## Leaves and paper the wind pushes along the streets round the player: one draw call, moved by the
## card alone (litter.gdshader). They fly up behind the exo and from a bang.

const COUNT := 260
const SIDE := 46.0
const LEAF := [Color(0.62, 0.30, 0.06), Color(0.52, 0.16, 0.04), Color(0.40, 0.32, 0.08), Color(0.30, 0.17, 0.07)]

var _m := ShaderMaterial.new()
var _last := Vector3.ZERO
var _rush := 0.0

func _init() -> void:
	name = &"Litter"; _m.shader = preload("res://city/life/litter.gdshader"); var r := RandomNumberGenerator.new(); r.seed = 9
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true; mm.mesh = _leaf(); mm.instance_count = COUNT
	for i in COUNT:
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(r.randf() * SIDE, 0, r.randf() * SIDE))); mm.set_instance_color(i, (LEAF[r.randi() % 4] as Color) * r.randf_range(0.8, 1.2)); mm.set_instance_custom_data(i, Color(r.randf(), r.randf(), r.randf(), r.randf()))
	multimesh = mm; material_override = _m; cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; custom_aabb = AABB(Vector3(-160, -2, -160), Vector3(320, 12, 320)); physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var h := PackedVector4Array()
	for p in CityPlans.all():
		for q in p.insides: var b := p.xf * q; h.append(Vector4(b.position.x - 0.8, b.position.z - 0.8, b.end.x + 0.8, b.end.z + 0.8))
	_m.set_shader_parameter(&"house_n", mini(h.size(), 12)); h.resize(12); _m.set_shader_parameter(&"houses", h); CityWind.join(_m)

func _process(dt: float) -> void:
	if not is_instance_valid(Game.exo): return
	var at := (Game.exo as Node3D).global_position; var v := clampf(at.distance_to(_last) / maxf(dt, 0.001) / 14.0, 0.0, 1.0); _last = at
	_rush = v if v > _rush else move_toward(_rush, v, dt * 1.2)
	_m.set_shader_parameter(&"who", at); _m.set_shader_parameter(&"rush", _rush)

## A leaf 2 long, folded along its middle.
static func _leaf() -> ArrayMesh:
	var v := PackedVector3Array(); var n := PackedVector3Array()
	for s: float in [1.0, -1.0]:
		var a := [Vector3(0, 0, -1), Vector3(s * 0.62, 0.28, -0.15), Vector3(s * 0.40, 0.18, 0.55), Vector3(0, 0, 1)]
		for t in [[0, 1, 2], [0, 2, 3]]:
			for k: int in t: v.append(a[k]); n.append(Vector3(-s * 0.4, 1, 0).normalized())
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = n
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); return m
