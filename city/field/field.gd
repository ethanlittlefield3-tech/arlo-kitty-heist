class_name CityField extends Node3D
## The border of the block: a force field. Solid for the exo, robots and loose things (layer
## FIELD); the train goes through. `touch(at, power)` makes a ring run over it, `open(k)` takes it
## down from the top (0 whole, 1 gone).

const E := CityLayout.EDGE
const TOP := CityLayout.FIELD_TOP
const SLOPE := 14.0                       # the walls lean in for the last metres below the roof

var mat: ShaderMaterial
var body: StaticBody3D
var _now := 0.0
var _next := 0
var _at := PackedVector4Array()
var _power := PackedFloat32Array()
var _shut := 0.0
var _hum: Node3D
var _hum_loop: Object
var _knock := 0.0

func _ready() -> void:
	name = &"Field"; add_to_group(&"field")
	_at.resize(8); _power.resize(8)
	for i in 8: _at[i] = Vector4(0, -999, 0, -99)
	mat = ShaderMaterial.new(); mat.shader = load("res://city/field/field.gdshader"); mat.set_shader_parameter(&"top", TOP)
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var i0 := E - SLOPE; var y0 := TOP - SLOPE; var sl := SLOPE * sqrt(2.0)
	for q in 4:
		var b := Basis(Vector3.UP, PI / 2 * q); var u0 := q * 300.0
		_quad(st, b * Vector3(-E, 0, -E), b * Vector3(E, 0, -E), b * Vector3(E, y0, -E), b * Vector3(-E, y0, -E), Vector2(u0 - E, 0), Vector2(u0 + E, 0), Vector2(u0 + E, y0), Vector2(u0 - E, y0), b * Vector3(0, 0, 1))
		_quad(st, b * Vector3(-E, y0, -E), b * Vector3(E, y0, -E), b * Vector3(i0, TOP, -i0), b * Vector3(-i0, TOP, -i0), Vector2(u0 - E, y0), Vector2(u0 + E, y0), Vector2(u0 + i0, y0 + sl), Vector2(u0 - i0, y0 + sl), b * Vector3(0, -1, 1).normalized())
	_quad(st, Vector3(-i0, TOP, -i0), Vector3(i0, TOP, -i0), Vector3(i0, TOP, i0), Vector3(-i0, TOP, i0), Vector2(-i0, -i0), Vector2(i0, -i0), Vector2(i0, i0), Vector2(-i0, i0), Vector3.DOWN)
	var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = mat; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.sorting_offset = -400.0; mi.name = &"Skin"; add_child(mi)
	body = StaticBody3D.new(); body.collision_layer = Layers.FIELD; body.collision_mask = 0; body.set_meta(&"surface", &"field"); body.add_to_group(&"field"); body.name = &"Wall"
	for q in 4:
		var b := Basis(Vector3.UP, PI / 2 * q)
		_box(b, b * Vector3(0, TOP / 2, -E - 5.0), Vector3(E * 2 + 20, TOP + 20, 10))
		_box(b * Basis(Vector3.RIGHT, PI / 4), b * (Vector3(0, TOP - SLOPE / 2, -E + SLOPE / 2) + Vector3(0, 1, -1).normalized() * 5.0), Vector3(E * 2, 10, sl + 4))
	_box(Basis.IDENTITY, Vector3(0, TOP + 5.0, 0), Vector3(E * 2, 10, E * 2))
	add_child(body)
	_posts()
	_hum = Node3D.new(); _hum.name = &"Hum"; _hum.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; add_child(_hum)
	if not Game.headless: _hum_loop = Fx.loop(&"field_hum", _hum)

func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, ud: Vector2, n: Vector3) -> void:
	for q in [[a, ua], [b, ub], [c, uc], [a, ua], [c, uc], [d, ud]]: st.set_normal(n); st.set_uv(q[1]); st.add_vertex(q[0])

func _box(b: Basis, at: Vector3, size: Vector3) -> void:
	var o := body.create_shape_owner(body); var s := BoxShape3D.new(); s.size = size
	body.shape_owner_set_transform(o, Transform3D(b, at)); body.shape_owner_add_shape(o, s)

## The posts the field stands on, and the strip of light along the ground.
func _posts() -> void:
	var m := CityMesher.new(); m.mat(&"concrete", CityKit.PALE).box(Vector3(0, 0.35, 0), Vector3(1.5, 0.9, 1.5), 0.1)
	m.mat(&"metal", Color(0.20, 0.21, 0.24)).box(Vector3(0, 2.3, 0), Vector3(0.7, 3.4, 0.7), 0.1)
	for s in [-1.0, 1.0]: m.mat(&"metal", Color(0.20, 0.21, 0.24)).push(Transform3D(Basis(Vector3.BACK, s * 0.32), Vector3(s * 0.55, 4.6, 0))); m.box(Vector3.ZERO, Vector3(0.28, 1.9, 0.5), 0.05); m.pop()
	m.mat(&"plaster", Color(0.42, 0.46, 1.0), 3.2).box(Vector3(0, 2.4, 0.36), Vector3(0.12, 2.8, 0.03), 0.0).box(Vector3(0, 4.35, 0), Vector3(0.34, 0.34, 0.34), 0.08)
	var spots: Array[Transform3D] = []
	for q in 4:
		var b := Basis(Vector3.UP, PI / 2 * q)
		for x in [-100.0, -72.0, -24.0, 0.0, 24.0, 66.0, 92.0]: spots.append(Transform3D(b, b * Vector3(x, 0, -E + 0.2)))
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = m.mesh(); mm.instance_count = spots.size()
	for i in spots.size(): mm.set_instance_transform(i, spots[i]); mm.set_instance_color(i, Color.WHITE)
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.name = &"Posts"; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)
	var blocks: Array = []; blocks.resize(spots.size()); blocks.fill(m._shade())
	add_child(CityShade.of(spots, blocks, 0, AABB(Vector3(-E - 2, -1, -E - 2), Vector3(2 * E + 4, 9, 2 * E + 4))))
	var ln := CityMesher.new(); ln.mat(&"plaster", Color(0.42, 0.46, 1.0), 2.4)
	for q in 4: ln.push(Transform3D(Basis(Vector3.UP, PI / 2 * q), Vector3.ZERO)); ln.box(Vector3(0, 0.08, -E), Vector3(E * 2, 0.16, 0.22), 0.0); ln.pop()
	var li := MeshInstance3D.new(); li.mesh = ln.mesh(); li.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; li.name = &"Line"; add_child(li)

## Something touched the field at `at`: a ring of light runs out from there.
func touch(at: Vector3, power := 1.0) -> void:
	_at[_next] = Vector4(at.x, at.y, at.z, _now); _power[_next] = clampf(power, 0.1, 3.0); _next = (_next + 1) % 8
	mat.set_shader_parameter(&"touches", _at); mat.set_shader_parameter(&"powers", _power)

## 0 whole, 1 gone. It comes down from the top.
func open(k: float) -> void:
	_shut = clampf(k, 0.0, 1.0); mat.set_shader_parameter(&"open", _shut)
	body.collision_layer = 0 if _shut > 0.9 else Layers.FIELD
	for n in [&"Skin", &"Line"]: (get_node(NodePath(n)) as Node3D).visible = _shut < 0.999

## The nearest point on the field to `p`, seen from inside.
static func nearest(p: Vector3) -> Vector3:
	var gx := E - absf(p.x); var gz := E - absf(p.z); var gy := TOP - p.y
	if gy < gx and gy < gz: return Vector3(p.x, TOP, p.z)
	return Vector3(signf(p.x) * E, p.y, p.z) if gx < gz else Vector3(p.x, p.y, signf(p.z) * E)

static func inward(p: Vector3) -> Vector3:
	var n := nearest(p) - p
	return -n.normalized() if n.length() > 0.001 else Vector3.UP

func _process(dt: float) -> void:
	_now += dt; mat.set_shader_parameter(&"now", _now)
	var who := Game.exo if is_instance_valid(Game.exo) else null
	var p: Vector3 = who.global_position + Vector3.UP * 1.5 if who else Vector3(0, -999, 0)
	mat.set_shader_parameter(&"player", p)
	if not who: return
	var at := nearest(p); _hum.global_position = at
	if _hum_loop: _hum_loop.set(&"level", (1.0 - _shut) * smoothstep(45.0, 4.0, p.distance_to(at)))
	_knock = maxf(0.0, _knock - dt)
	if _shut < 0.9 and _knock <= 0.0 and p.distance_to(at) < 1.9:
		var v := Phys.velocity_at(who, p).dot(at - p)
		if v > 1.0 or p.distance_to(at) < 1.3: _knock = 0.45; var pw := clampf(0.4 + v / 14.0, 0.4, 2.4); touch(at, pw); Fx.play(&"field_touch", at, pw, inward(p))
