class_name Arc
extends MultiMeshInstance3D
## Flashes of current from one place to another: jagged lines of light that jump a few times and
## are gone. One node draws all of them in one call, and the graphics card does the jagging.

const LIFE := 0.22
const JOINTS := 9
## More than this many at once nobody can tell apart: the oldest makes room.
const MOST := 32

static var _one: Arc
static var _mat: ShaderMaterial
static var _strip: ArrayMesh

var _now := 0.0
var _dark := 0.0         # when the last of them is gone
var _next := 0


static func between(a: Vector3, b: Vector3) -> void:
	if a.distance_to(b) >= 0.3:
		_put(a, b, 0.0)


## Called while the loading picture is up, so that nothing compiles at the first flash: one flash
## that stays on for a second, where nobody sees it.
static func warm(at: Vector3) -> void:
	_put(at, at + Vector3.UP * 3.0, 1.0)


static func _put(a: Vector3, b: Vector3, stays: float) -> void:
	var home := Game.home()
	if home == null:
		return
	if not is_instance_valid(_one) or _one.is_queued_for_deletion() or not _one.is_inside_tree():
		_one = Arc.new()
		home.add_child(_one)
	_one._add(a, b, stays)


## How many of them are to be seen right now.
static func lit() -> int:
	return _one.multimesh.visible_instance_count if is_instance_valid(_one) and _one.visible else 0


func _init() -> void:
	name = &"Arcs"
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = preload("res://robots/react/arc.gdshader")
		_mat.set_shader_parameter(&"life", LIFE)
		_mat.set_shader_parameter(&"joints", float(JOINTS))
		_strip = _ribbons()
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = _strip
	multimesh.instance_count = MOST
	multimesh.visible_instance_count = 0
	material_override = _mat
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	custom_aabb = AABB(Vector3.ONE * -600.0, Vector3.ONE * 1200.0)
	visible = false


func _ready() -> void:
	global_transform = Transform3D.IDENTITY
	set_process(visible)


func _process(dt: float) -> void:
	_now += dt
	if _now >= _dark:
		visible = false
		multimesh.visible_instance_count = 0
		set_process(false)
		return
	_mat.set_shader_parameter(&"now", _now)


func _add(a: Vector3, b: Vector3, stays: float) -> void:
	if not visible:
		_now = 0.0
		_dark = 0.0
		_next = 0
		visible = true
		set_process(true)
		_mat.set_shader_parameter(&"now", 0.0)
	var way := b - a
	var far := way.length()
	var side := way.cross(Vector3.UP if absf(way.y) < far * 0.9 else Vector3.RIGHT).normalized()
	var i := _next % MOST
	_next += 1
	multimesh.visible_instance_count = mini(_next, MOST)
	multimesh.set_instance_transform(i, Transform3D(Basis(side, side.cross(way).normalized(), way), a))
	multimesh.set_instance_custom_data(i, Color(randf(), _now + stays, clampf(far * 0.009, 0.04, 0.1), minf(far * 0.11, 0.9)))
	_dark = maxf(_dark, _now + stays + LIFE)


## Two flat ribbons across each other: seen from every side, and only a few triangles. The shader
## finds the joint in z (0..1) and how far a point lies off the line in x or y.
static func _ribbons() -> ArrayMesh:
	var at := PackedVector3Array()
	var uv := PackedVector2Array()
	var tri := PackedInt32Array()
	for r in 2:
		var first := at.size()
		for i in JOINTS + 1:
			for s: float in [-1.0, 1.0]:
				at.append(Vector3(s if r == 0 else 0.0, s if r == 1 else 0.0, float(i) / JOINTS))
				uv.append(Vector2(s, float(i) / JOINTS))
		for i in JOINTS:
			var n := first + i * 2
			tri.append_array([n, n + 1, n + 3, n, n + 3, n + 2])
	var all := []
	all.resize(Mesh.ARRAY_MAX)
	all[Mesh.ARRAY_VERTEX] = at
	all[Mesh.ARRAY_TEX_UV] = uv
	all[Mesh.ARRAY_INDEX] = tri
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all)
	return m
