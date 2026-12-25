class_name Ghost
extends MeshInstance3D
## The best run, flown again next to you: a see-through exo. It writes down where the exo is ten
## times a second and can fly that way later.

const EVERY := 0.1
const NUMBERS := 4              ## x, y, z and which way it looks, for each moment.
const NEAR := 4.0               ## Closer than this it fades, so it is never in the way.

var log_ := PackedFloat32Array()       ## what is being written down now
var _run := PackedFloat32Array()       ## what it flies
var _mat: ShaderMaterial

static var _body: ArrayMesh
static var _shader: Shader

func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _body == null:
		_build()
	mesh = _body
	_mat = ShaderMaterial.new()
	_mat.shader = _shader
	material_override = _mat
	hide()

func load_run(numbers: PackedFloat32Array) -> void:
	_run = numbers if numbers.size() % NUMBERS == 0 and numbers.size() >= NUMBERS * 2 else PackedFloat32Array()
	visible = not _run.is_empty()

func begin() -> void:
	log_.clear()

func note(clock: float, at: Vector3, yaw: float) -> void:
	while log_.size() / NUMBERS * EVERY <= clock:
		log_.append_array([at.x, at.y, at.z, yaw])

## Where it was at that moment.
func fly(clock: float, beside: Vector3) -> void:
	if _run.is_empty():
		return
	var last := _run.size() / NUMBERS - 1
	var f := clampf(clock / EVERY, 0.0, last)
	var i := mini(int(f), last - 1)
	var k := f - i
	var a := _at(maxi(i - 1, 0))
	var b := _at(i)
	var c := _at(i + 1)
	var d := _at(mini(i + 2, last))
	global_position = b.cubic_interpolate(c, a, d, k)
	var v := c - b
	var yaw := lerp_angle(_run[i * NUMBERS + 3], _run[(i + 1) * NUMBERS + 3], k)
	var lean := clampf(Vector2(v.x, v.z).length() / EVERY * 0.012, 0.0, 0.5)
	global_basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -lean)
	_mat.set_shader_parameter(&"seen", smoothstep(NEAR * 0.5, NEAR * 1.6, global_position.distance_to(beside)) * (1.0 if f < last else 0.0))

func _at(i: int) -> Vector3:
	return Vector3(_run[i * NUMBERS], _run[i * NUMBERS + 1], _run[i * NUMBERS + 2])

static func _build() -> void:
	var st := SurfaceTool.new()
	# feet at 0, 2.4 m tall: legs, hips, chest, head, arms, the driver on the right arm.
	for b: Array in [
		[Vector3(-0.24, 0.45, 0.02), Vector3(0.26, 0.9, 0.34)], [Vector3(0.24, 0.45, 0.02), Vector3(0.26, 0.9, 0.34)],
		[Vector3(-0.24, 0.07, -0.1), Vector3(0.3, 0.14, 0.62)], [Vector3(0.24, 0.07, -0.1), Vector3(0.3, 0.14, 0.62)],
		[Vector3(0, 1.0, 0.02), Vector3(0.62, 0.28, 0.4)], [Vector3(0, 1.52, 0.02), Vector3(0.95, 0.78, 0.62)],
		[Vector3(0, 1.58, 0.42), Vector3(0.66, 0.6, 0.3)], [Vector3(0, 2.14, -0.06), Vector3(0.42, 0.42, 0.46)],
		[Vector3(-0.66, 1.3, -0.12), Vector3(0.26, 0.9, 0.3)], [Vector3(0.68, 1.25, -0.3), Vector3(0.32, 0.36, 1.1)],
	]:
		var m := BoxMesh.new()
		m.size = b[1]
		st.append_from(m, 0, Transform3D(Basis.IDENTITY, b[0]))
	_body = st.commit()
	_shader = Shader.new()
	_shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, cull_back, shadows_disabled, fog_disabled, depth_draw_opaque;
uniform float seen = 1.0;
uniform vec3 tint : source_color = vec3(1.0, 0.72, 0.42);
void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.6);
	float lines = 0.8 + 0.2 * sin(FRAGCOORD.y * 0.9 + TIME * 6.0);
	ALBEDO = tint * (0.10 + rim * 0.9) * lines * seen;
	ALPHA = seen;
}
"""
