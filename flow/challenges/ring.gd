class_name Ring
extends Node3D
## A hoop to fly through: a glowing ring in four clamps. The next one is bright, the one after it
## dim, the rest are not there yet.

const RADIUS := 3.4

static var _hoop: ArrayMesh
static var _clamps: ArrayMesh
static var _shader: Shader

var radius := RADIUS
var _light: ShaderMaterial
var _hoop_mi := MeshInstance3D.new()
var _clamp_mi := MeshInstance3D.new()
var _t: Tween

## `way`: the direction to fly through it.
static func make(at: Vector3, way: Vector3, r := RADIUS) -> Ring:
	var g := Ring.new()
	g.radius = r
	g.position = at
	var up := Vector3.UP if absf(way.normalized().y) < 0.95 else Vector3.FORWARD
	g.basis = Basis.looking_at(way, up)
	return g

func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if _hoop == null:
		_build()
	_light = ShaderMaterial.new()
	_light.shader = _shader
	_hoop_mi.mesh = _hoop
	_hoop_mi.material_override = _light
	_clamp_mi.mesh = _clamps
	for m: MeshInstance3D in [_hoop_mi, _clamp_mi]:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)

func _ready() -> void:
	_hoop_mi.scale = Vector3.ONE * radius
	_clamp_mi.scale = Vector3.ONE * radius
	set_glow(0.0)
	hide()

## 0 off, about 0.25 the one after the next, 1 the next one.
func set_glow(v: float) -> void:
	_light.set_shader_parameter(&"glow", v)

func light_up(v: float, secs := 0.35) -> void:
	show()
	if _t:
		_t.kill()
	scale = Vector3.ONE * (0.6 if v > 0.9 else 0.85)
	_t = create_tween().set_parallel()
	_t.tween_property(self, "scale", Vector3.ONE, secs).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_t.tween_method(set_glow, 0.0, v, secs)

## Flown through: it bursts outward and is gone.
func burst() -> void:
	if _t:
		_t.kill()
	_clamp_mi.hide()
	_t = create_tween().set_parallel()
	_t.tween_property(self, "scale", Vector3.ONE * 1.9, 0.4).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	_t.tween_method(set_glow, 3.0, 0.0, 0.4)
	_t.chain().tween_callback(hide)

func put_back() -> void:
	if _t:
		_t.kill()
	scale = Vector3.ONE
	_clamp_mi.show()
	set_glow(0.0)
	hide()

## Did something that moved from `a` to `b` go through it?
func passed(a: Vector3, b: Vector3, slack := 0.35) -> bool:
	var n := -global_basis.z.normalized()
	var da := (a - global_position).dot(n)
	var db := (b - global_position).dot(n)
	if (da < 0.0) == (db < 0.0):
		return false
	var p := a.lerp(b, da / (da - db))
	return p.distance_to(global_position) <= radius + slack

## Made once: a hoop of radius 1 and its four clamps.
static func _build() -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = 0.935
	torus.outer_radius = 1.0
	torus.rings = 56
	torus.ring_segments = 8
	var st := SurfaceTool.new()
	st.append_from(torus, 0, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO))
	_hoop = st.commit()
	var white := SurfaceTool.new()
	var orange := SurfaceTool.new()
	for i in 4:
		var turn := Transform3D(Basis(Vector3.BACK, PI * (0.25 + 0.5 * i)), Vector3.ZERO)
		var b := BoxMesh.new()
		b.size = Vector3(0.17, 0.13, 0.15)
		white.append_from(b, 0, turn * Transform3D(Basis.IDENTITY, Vector3(1.02, 0, 0)))
		var o := BoxMesh.new()
		o.size = Vector3(0.05, 0.30, 0.10)
		orange.append_from(o, 0, turn * Transform3D(Basis.IDENTITY, Vector3(1.10, 0, 0)))
	white.set_material(GadgetModels.paint(GadgetModels.WHITE))
	orange.set_material(GadgetModels.paint(GadgetModels.ORANGE))
	_clamps = white.commit()
	orange.commit(_clamps)
	_shader = Shader.new()
	_shader.code = """
shader_type spatial;
render_mode unshaded, blend_mix, cull_back, shadows_disabled, fog_disabled;
uniform float glow = 1.0;
uniform vec3 tint : source_color = vec3(1.0, 0.33, 0.05);
void fragment() {
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.0);
	float run = 0.8 + 0.2 * sin(atan(UV.y, UV.x) * 8.0 + TIME * 5.0);
	ALBEDO = tint * (1.5 + rim) * run * (0.35 + glow);
	ALPHA = clamp(glow * 2.0, 0.0, 1.0);
}
"""
