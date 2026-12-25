class_name Pointer
extends Node3D
## Two arrows of light that come down on the thing the prompt is about. They follow it, grow with
## the distance so that they are found across the yard, and burst when the thing is done. Is it out
## of sight, the same two arrows stand at the edge of the screen and say which way to turn.

static var _mesh: ArrayMesh
static var _shader: Shader

var _where: Callable                 ## answers a Vector3 (or INF when there is nothing to show)
var _mi := MeshInstance3D.new()
var _mat := ShaderMaterial.new()
var _on := 0.0
var _want := 0.0
var _at := Vector3.ZERO
var _edge := CanvasLayer.new()
var _turn := Node2D.new()

func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	top_level = true
	if _mesh == null:
		_build()
	_mat.shader = _shader
	_mi.mesh = _mesh
	_mi.material_override = _mat
	_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mi)
	hide()
	_edge.layer = 4
	for n in 2:
		var a := Polygon2D.new()
		a.polygon = PackedVector2Array([Vector2(26, 0), Vector2(0, 30), Vector2(-15, 30), Vector2(11, 0), Vector2(-15, -30), Vector2(0, -30)])
		a.position.x = -n * 24.0
		a.antialiased = true
		_turn.add_child(a)
	_edge.add_child(_turn)
	_edge.hide()
	add_child(_edge)

## `where`: a point, a node or a Callable that answers a point.
func show_at(where: Variant) -> void:
	if where is Callable:
		_where = where
	elif where is Vector3:
		_where = func() -> Vector3: return where
	else:
		var n: Variant = where
		_where = func() -> Vector3: return (n as Node3D).get_global_transform_interpolated().origin if is_instance_valid(n) else Vector3.INF
	_want = 1.0
	_on = 0.0
	_at = Vector3.INF
	_mat.set_shader_parameter(&"burst", 0.0)
	set_process(true)

func leave(done := false) -> void:
	_want = 0.0
	if done and visible:
		var t := create_tween()
		t.tween_method(func(v: float) -> void: _mat.set_shader_parameter(&"burst", v), 0.0, 1.0, 0.35)

func _process(dt: float) -> void:
	_on = move_toward(_on, _want, dt * (5.0 if _want > 0.0 else 2.8))
	var cam := get_viewport().get_camera_3d()
	var at: Vector3 = _where.call() if _where.is_valid() and _want > 0.0 else _at
	if _on <= 0.0 or cam == null or not at.is_finite():
		hide()
		_edge.hide()
		if _want <= 0.0:
			set_process(false)
		return
	_at = at
	var eye := cam.global_position
	var far := eye.distance_to(at)
	var k := clampf(far * 0.042, 0.55, 3.4)
	var look := eye - at
	look.y = 0.0
	global_position = at + Vector3.UP * k * (0.55 + 0.12 * sin(Time.get_ticks_msec() * 0.006))
	if look.length() > 0.1:
		global_basis = Basis.looking_at(-look.normalized(), Vector3.UP).scaled(Vector3.ONE * k * smoothstep(0.0, 1.0, _on))
	show()
	_mat.set_shader_parameter(&"on", _on)
	_point_the_way(cam, at)

## Out of sight: which way to turn. Behind the player only left or right counts.
func _point_the_way(cam: Camera3D, at: Vector3) -> void:
	var size := get_viewport().get_visible_rect().size
	var l := cam.get_camera_transform().affine_inverse() * at
	var seen := false
	if l.z < -0.5:
		var p := cam.unproject_position(at)
		seen = Rect2(Vector2.ZERO, size).grow(-size.y * 0.06).has_point(p)
	_edge.visible = not seen and _want > 0.0
	if seen:
		return
	var to := Vector2(l.x, -l.y)
	if l.z > -0.5 or absf(to.x) > absf(to.y) * 0.8:
		to = Vector2(1.0 if l.x >= 0.0 else -1.0, clampf(-l.y / maxf(l.length(), 1.0), -0.35, 0.35))
	to = to.normalized()
	var t := Time.get_ticks_msec() * 0.007
	_turn.scale = Vector2.ONE * size.y / 1080.0 * 1.25
	_turn.rotation = to.angle()
	_turn.position = size * 0.5 + Vector2(to.x * size.x * 0.40, to.y * size.y * 0.36) + to * size.y * 0.012 * sin(t)
	for n in 2:
		(_turn.get_child(n) as Polygon2D).color = Color(1.0, 0.46, 0.12, _on * (0.55 + 0.45 * sin(t + n * 1.4)))

static func _build() -> void:
	# one arrow head, thick, its point at the origin; two of them one over the other
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for n in 2:
		var y := n * 0.62
		var out := PackedVector2Array([Vector2(0, y), Vector2(0.72, y + 0.62), Vector2(0.72, y + 0.95), Vector2(0, y + 0.34), Vector2(-0.72, y + 0.95), Vector2(-0.72, y + 0.62)])
		for f: float in [-0.09, 0.09]:
			for t: Array in [[0, 1, 2], [0, 2, 3], [0, 3, 4], [0, 4, 5]]:
				var order: Array = t if f < 0.0 else [t[0], t[2], t[1]]
				for i: int in order:
					st.set_normal(Vector3(0, 0, signf(f)))
					st.set_uv(Vector2(n, 0))
					st.add_vertex(Vector3(out[i].x, out[i].y, f))
		for i in out.size():
			var a := out[i]
			var b := out[(i + 1) % out.size()]
			var nn := Vector3(b.y - a.y, a.x - b.x, 0).normalized()
			for v: Vector3 in [Vector3(a.x, a.y, -0.09), Vector3(b.x, b.y, 0.09), Vector3(b.x, b.y, -0.09), Vector3(a.x, a.y, -0.09), Vector3(a.x, a.y, 0.09), Vector3(b.x, b.y, 0.09)]:
				st.set_normal(nn)
				st.set_uv(Vector2(n, 1))
				st.add_vertex(v)
	_mesh = st.commit()
	_shader = Shader.new()
	_shader.code = """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, fog_disabled;
uniform float on = 1.0;
uniform float burst = 0.0;
uniform vec3 tint : source_color = vec3(1.0, 0.33, 0.05);
varying float n;
void vertex() {
	n = UV.x;
	VERTEX.y -= 0.10 * sin(TIME * 7.0 - n * 1.4);
	VERTEX += vec3(sign(VERTEX.x) * 0.9, 0.5 + n * 0.8, 0.0) * burst * 1.6;
	VERTEX *= 1.0 + burst * 0.5;
}
void fragment() {
	float pulse = 0.62 + 0.38 * sin(TIME * 7.0 - n * 1.4);
	ALBEDO = tint * mix(1.1, 2.6, pulse) * (UV.y > 0.5 ? 0.45 : 1.0) * (1.0 + burst * 3.0);
	ALPHA = on * (1.0 - burst);
}
"""
