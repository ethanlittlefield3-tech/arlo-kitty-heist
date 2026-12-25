class_name CityBirds extends MultiMeshInstance3D
## A flock. Pigeons (`rest` places on the ground) fly up when something fast or loud comes near and
## come back after a while; gulls (no places) circle for good. One draw call, all movement on the card.

const AWAY := 26.0

var rest := PackedVector3Array()
var _t0 := PackedFloat32Array()
var _mat: ShaderMaterial
var _now := 1.0
var _look := 0.0
var _mid := Vector3.ZERO
var _wide := 0.0

static func pigeons(at: Vector3, spread: float, n: int, seed_: int, parent: Node) -> CityBirds:
	var b := CityBirds.new(); var r := RandomNumberGenerator.new(); r.seed = seed_
	for i in n: var a := r.randf() * TAU; var d := sqrt(r.randf()) * spread; b.rest.append(at + Vector3(cos(a) * d, 0, sin(a) * d))
	b._make(at + Vector3.UP * 17.0, 17.0, 1.0, Color(0.20, 0.21, 0.24), 0.42, r); b.name = &"Pigeons"; b._mid = at; b._wide = spread
	parent.add_child(b, true)
	return b

static func gulls(centre: Vector3, reach: float, n: int, seed_: int, parent: Node) -> CityBirds:
	var b := CityBirds.new(); var r := RandomNumberGenerator.new(); r.seed = seed_
	b._make(centre, reach, 2.1, Color(0.86, 0.86, 0.84), 0.16, r, n); b.name = &"Gulls"
	parent.add_child(b, true)
	return b

func _make(centre: Vector3, reach: float, size: float, tint: Color, speed: float, r: RandomNumberGenerator, n := 0) -> void:
	_mat = ShaderMaterial.new(); _mat.shader = load("res://city/life/birds.gdshader")
	_mat.set_shader_parameter(&"centre", centre); _mat.set_shader_parameter(&"reach", reach); _mat.set_shader_parameter(&"away", AWAY); _mat.set_shader_parameter(&"turn_speed", speed)
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true; mm.mesh = _bird(); mm.instance_count = maxi(n, rest.size())
	_t0.resize(mm.instance_count)
	for i in mm.instance_count:
		_t0[i] = 100000.0 if i < rest.size() else -1.0
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, rest[i] if i < rest.size() else centre)); mm.set_instance_color(i, tint * r.randf_range(0.75, 1.25)); mm.set_instance_custom_data(i, Color(_t0[i], r.randf(), size * r.randf_range(0.85, 1.12), 0))
	multimesh = mm; material_override = _mat; cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	custom_aabb = AABB(centre - Vector3(reach * 1.3, 24, reach * 1.3), Vector3(reach * 2.6, 40, reach * 2.6)); visibility_range_end = 260.0 if n > 0 else 130.0

static func _bird() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tri := func(a: Vector3, b: Vector3, c: Vector3, wa := 0.0, wb := 0.0, wc := 0.0) -> void:
		var n := (b - a).cross(c - a).normalized()
		if n.y < 0.0 and wa + wb + wc > 0.0: n = -n
		for q in [[a, wa], [b, wb], [c, wc]]: st.set_normal(n); st.set_uv2(Vector2(q[1], 0)); st.set_color(Color.WHITE * (0.55 if (q[0] as Vector3).z < -0.12 else (1.0 if q[1] == 0.0 else 1.35))); st.add_vertex(q[0])
	var nose := Vector3(0, 0.10, -0.19); var tail := Vector3(0, 0.02, 0.17); var ring := [Vector3(0.075, 0.01, -0.03), Vector3(0, 0.085, -0.05), Vector3(-0.075, 0.01, -0.03), Vector3(0, -0.075, -0.01)]
	for i in 4: tri.call(nose, ring[i], ring[(i + 1) % 4]); tri.call(tail, ring[(i + 1) % 4], ring[i])
	tri.call(Vector3(0, 0.02, 0.10), Vector3(0.06, 0.02, 0.27), Vector3(-0.06, 0.02, 0.27))
	for s: float in [-1.0, 1.0]:
		var a := Vector3(s * 0.04, 0.03, -0.09); var b := Vector3(s * 0.04, 0.03, 0.08); var c := Vector3(s * 0.20, 0.04, -0.12); var d := Vector3(s * 0.20, 0.04, 0.07); var e := Vector3(s * 0.40, 0.03, 0.03)
		tri.call(a, c, b, 0.05, 0.5, 0.05); tri.call(b, c, d, 0.05, 0.5, 0.5); tri.call(c, e, d, 0.5, 1.0, 0.5)
	return st.commit()

## Something loud at `at`: everyone within `reach` goes up.
func scare(at: Vector3, reach: float) -> void:
	for i in rest.size():
		var d := rest[i].distance_to(at)
		if d > reach or (_now > _t0[i] and _now < _t0[i] + AWAY + 2.0): continue
		_t0[i] = _now + d * 0.035 + fmod(i * 0.37, 0.25)
		var c := multimesh.get_instance_custom_data(i); c.r = _t0[i]; multimesh.set_instance_custom_data(i, c)

func _process(dt: float) -> void:
	_now += dt; _mat.set_shader_parameter(&"now", _now)
	if rest.is_empty(): return
	_look -= dt
	if _look > 0.0: return
	_look = 0.12
	var who := Game.exo if is_instance_valid(Game.exo) else null
	if who and who.global_position.distance_to(_mid) < _wide + 14.0: scare(who.global_position, 7.0 + Phys.velocity_at(who, who.global_position).length() * 0.5)
