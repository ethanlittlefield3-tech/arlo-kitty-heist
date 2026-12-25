class_name RouteLine
extends MultiMeshInstance3D
## The way from ring to ring, drawn as small darts of light that run along it. One draw call.
## `passed` hides what lies behind the player.

const GAP := 2.6

var length := 0.0
var _curve := Curve3D.new()
var _mat: ShaderMaterial

static var _shader: Shader

## A soft curve through all the points. `ways` are the directions it has there.
static func through(points: PackedVector3Array, ways: PackedVector3Array) -> Curve3D:
	var c := Curve3D.new()
	c.bake_interval = 1.0
	for i in points.size():
		var w := ways[i].normalized()
		var back := points[i].distance_to(points[i - 1]) * 0.36 if i > 0 else 0.0
		var on := points[i].distance_to(points[i + 1]) * 0.36 if i < points.size() - 1 else 0.0
		c.add_point(points[i], -w * back, w * on)
	return c

func _init(points: PackedVector3Array, ways: PackedVector3Array) -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_curve = through(points, ways)
	length = _curve.get_baked_length()
	if _shader == null:
		_shader = Shader.new()
		_shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;
uniform float gone = 0.0;       // metres of the way that lie behind
uniform float ahead = 70.0;     // how far ahead it shows
uniform vec3 tint : source_color = vec3(1.0, 0.50, 0.16);
varying float lit;
void vertex() {
	float at = INSTANCE_CUSTOM.x;
	float d = at - gone;
	float wave = pow(0.5 + 0.5 * sin(at * 0.35 - TIME * 9.0), 6.0);
	lit = smoothstep(1.0, 5.0, d) * (1.0 - smoothstep(ahead * 0.4, ahead, d)) * (0.18 + wave);
	VERTEX *= step(0.004, lit);
}
void fragment() {
	ALBEDO = tint * 2.2 * lit;
	ALPHA = clamp(lit, 0.0, 1.0);
}
"""
	_mat = ShaderMaterial.new()
	_mat.shader = _shader
	var dart := PrismMesh.new()
	dart.size = Vector3(0.22, 0.7, 0.05)
	var st := SurfaceTool.new()
	st.append_from(dart, 0, Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3.ZERO))
	st.append_from(dart, 0, Transform3D(Basis(Vector3.BACK, PI * 0.5) * Basis(Vector3.RIGHT, -PI * 0.5), Vector3.ZERO))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = st.commit()
	var n := int(length / GAP)
	mm.instance_count = n
	for i in n:
		var s := i * GAP
		var at := _curve.sample_baked(s, true)
		var to := _curve.sample_baked(minf(s + 0.5, length), true)
		var b := Basis.IDENTITY
		if to.distance_to(at) > 0.05:
			var way := (to - at).normalized()
			b = Basis.looking_at(way, Vector3.UP if absf(way.y) < 0.95 else Vector3.FORWARD)
		mm.set_instance_transform(i, Transform3D(b, at))
		mm.set_instance_custom_data(i, Color(s, 0, 0, 0))
	multimesh = mm
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## How far along the way a point is, looked for near `from` so that a crossing never confuses it.
func along(at: Vector3) -> float:
	return _curve.get_closest_offset(at)

func passed(metres: float) -> void:
	_mat.set_shader_parameter(&"gone", metres)
