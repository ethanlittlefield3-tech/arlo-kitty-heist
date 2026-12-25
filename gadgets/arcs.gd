class_name GadgetArcs
extends MultiMeshInstance3D
## Lines of force from one place to many things: one mesh, one draw, however many there are.
##   arcs.clear();  arcs.add(palm, piece, 0.8, 3);  arcs.done()      # every frame

const MOST := 40
const PARTS := 12

static var _ribbon: ArrayMesh

var _n := 0
var _low := Vector3.ZERO
var _high := Vector3.ZERO


func _init() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = _strip()
	multimesh.instance_count = MOST
	multimesh.visible_instance_count = 0
	visible = false


func clear() -> void:
	_n = 0


## `lines` bows from `a` to `b`, spread round the straight way between them.
func add(a: Vector3, b: Vector3, power: float, lines := 3, turn := 0.0) -> void:
	var d := b - a
	var far := d.length()
	if far < 0.1 or power <= 0.01:
		return
	var side := d.cross(Vector3.UP if absf(d.y) < far * 0.95 else Vector3.RIGHT).normalized()
	for i in lines:
		if _n >= MOST:
			return
		var bow := side.rotated(d / far, turn + TAU * i / lines) * far * (0.10 + 0.05 * (i % 2))
		multimesh.set_instance_transform(_n, Transform3D(Basis(d, bow, Vector3.ZERO), a))
		multimesh.set_instance_custom_data(_n, Color(fposmod(turn * 0.37 + i * 0.41, 1.0), power, 0.0, 0.0))
		if _n == 0:
			_low = a
			_high = a
		for p: Vector3 in [a, b, (a + b) * 0.5 + bow]:
			_low = _low.min(p)
			_high = _high.max(p)
		_n += 1


func done() -> void:
	multimesh.visible_instance_count = _n
	visible = _n > 0
	if visible:
		global_transform = Transform3D.IDENTITY
		custom_aabb = AABB(_low, _high - _low).grow(0.3)


static func _strip() -> ArrayMesh:
	if _ribbon:
		return _ribbon
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	for i in PARTS + 1:
		for s: float in [-1.0, 1.0]:
			verts.append(Vector3(s, 0.0, float(i) / PARTS))
			uvs.append(Vector2(s, float(i) / PARTS))
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = verts
	a[Mesh.ARRAY_TEX_UV] = uvs
	_ribbon = ArrayMesh.new()
	_ribbon.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP, a)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://gadgets/arcs.gdshader")
	_ribbon.surface_set_material(0, mat)
	return _ribbon
