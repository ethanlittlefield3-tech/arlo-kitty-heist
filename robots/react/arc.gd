class_name Arc
extends MeshInstance3D
## A flash of current from one place to another: a jagged line of light that jumps twice and is gone.

const LIFE := 0.22
const JOINTS := 9

static var _mat: StandardMaterial3D
static var _halo: StandardMaterial3D

var _a := Vector3.ZERO
var _b := Vector3.ZERO
var _t := 0.0
var _drawn := -1
var _lines := ImmediateMesh.new()


static func between(a: Vector3, b: Vector3) -> void:
	var home := Game.home()
	if home == null or a.distance_to(b) < 0.3:
		return
	var s := Arc.new()
	s._a = a
	s._b = b
	home.add_child(s)


## Called while the loading picture is up, so that nothing compiles at the first flash.
static func look() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat.albedo_color = Color(0.75, 0.93, 1.0)
		_mat.emission_enabled = true
		_mat.emission = Color(0.45, 0.8, 1.0)
		_mat.emission_energy_multiplier = 9.0
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _mat


## The blue light round it, that makes it show in the sun.
static func halo() -> StandardMaterial3D:
	if _halo == null:
		_halo = StandardMaterial3D.new()
		_halo.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_halo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_halo.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_halo.vertex_color_use_as_albedo = true
		_halo.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _halo


func _ready() -> void:
	mesh = _lines
	top_level = true
	global_transform = Transform3D.IDENTITY
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_draw_it()


func _process(dt: float) -> void:
	_t += dt
	if _t >= LIFE:
		queue_free()
		return
	visible = fmod(_t, 0.09) < 0.065
	if int(_t / 0.045) != _drawn:
		_draw_it()


## Two flat ribbons across each other: seen from every side, and only a few triangles.
func _draw_it() -> void:
	_drawn = int(_t / 0.045)
	var way := _b - _a
	var far := way.length()
	var side := way.cross(Vector3.UP if absf(way.y) < far * 0.9 else Vector3.RIGHT).normalized()
	var up := side.cross(way).normalized()
	var at := PackedVector3Array()
	for i in JOINTS + 1:
		var k := float(i) / JOINTS
		var wild := sin(k * PI) * minf(far * 0.11, 0.9)
		at.append(_a + way * k + side * randf_range(-wild, wild) + up * randf_range(-wild, wild))
	var fade := 1.0 - _t / LIFE * 0.6
	var thick := clampf(far * 0.009, 0.04, 0.1) * fade
	_lines.clear_surfaces()
	_lines.surface_begin(Mesh.PRIMITIVE_TRIANGLES, look())
	for i in JOINTS:
		for w: Vector3 in [side * thick, up * thick]:
			for v: Vector3 in [at[i] - w, at[i] + w, at[i + 1] + w, at[i] - w, at[i + 1] + w, at[i + 1] - w]:
				_lines.surface_add_vertex(v)
	_lines.surface_end()
	var wide := thick * 7.0
	var lit := Color(0.16, 0.42, 1.0, 0.75 * fade)
	var dark := Color(0.0, 0.05, 0.3, 0.0)
	_lines.surface_begin(Mesh.PRIMITIVE_TRIANGLES, halo())
	for i in JOINTS:
		for w: Vector3 in [side * wide, up * wide]:
			for s: float in [-1.0, 1.0]:
				for v: Array in [[at[i], lit], [at[i] + w * s, dark], [at[i + 1] + w * s, dark], [at[i], lit], [at[i + 1] + w * s, dark], [at[i + 1], lit]]:
					_lines.surface_set_color(v[1])
					_lines.surface_add_vertex(v[0])
	_lines.surface_end()
