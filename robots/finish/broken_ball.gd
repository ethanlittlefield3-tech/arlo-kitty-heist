class_name BrokenBall
extends Node3D
## A hole knocked into a robot's big glass ball: the glass is really gone there, its broken edge is
## as thick as a hand, cracks run from it, and inside is a dark room with whatever burns in it.
## The robot's own paint stays what it is; it only gets a gap (see `_with_gap`).

const N := 13
const DEEP := 0.075                        ## metres, how thick the glass is
const EDGE := Color(0.62, 1.25, 1.35)      ## it catches the light where it broke
const CRACK := Color(0.02, 0.10, 0.115)

static var _rim := PackedVector2Array()    ## the hole's corners, seen from outside, in metres
static var _edges := {}                    ## a ball's radius -> its rim and cracks, one mesh
static var _gaps := {}                     ## a robot's paint -> the same paint with a gap
static var _room: ShaderMaterial

var _inside: MeshInstance3D


## Breaks the ball that is part of `skin` (its middle and radius in the mesh's own space), seen
## from where `way_in` comes from.
static func open(skin: MeshInstance3D, middle: Vector3, radius: float, way_in: Vector3) -> BrokenBall:
	var b := BrokenBall.new()
	b.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	skin.add_child(b)
	b.transform = Transform3D(Basis.looking_at(way_in, Vector3.UP if absf(way_in.y) < 0.95 else Vector3.BACK), middle)
	b._build(radius)
	var paint := skin.get_active_material(0) as ShaderMaterial
	var gap := _with_gap(paint)
	if gap != null:
		gap.set_shader_parameter(&"gap", Projection(b.transform.affine_inverse()))
		skin.material_override = gap
	return b


## What burns in there, for the light on the walls: where it is (in the world) and how bright.
func fire(at: Vector3, power: float) -> void:
	_inside.set_instance_shader_parameter(&"fire", to_local(at))
	_inside.set_instance_shader_parameter(&"power", power)


func _build(radius: float) -> void:
	var e := MeshInstance3D.new()
	e.mesh = edge(radius)
	e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(e)
	var s := SphereMesh.new()
	s.radius = radius - DEEP
	s.height = s.radius * 2.0
	s.radial_segments = 24
	s.rings = 12
	s.flip_faces = true
	s.material = room()
	_inside = MeshInstance3D.new()
	_inside.mesh = s
	_inside.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_inside)


static func rim() -> PackedVector2Array:
	if _rim.is_empty():
		var rng := RandomNumberGenerator.new()
		rng.seed = 11
		for i in N:
			_rim.append(Vector2.from_angle(TAU * (i + rng.randf_range(-0.3, 0.3)) / N) * rng.randf_range(0.38, 0.58))
	return _rim


static func room() -> ShaderMaterial:
	if _room == null:
		_room = ShaderMaterial.new()
		_room.shader = preload("res://robots/finish/broken_ball.gdshader")
	return _room


## The same paint, but nothing is drawn of the glass inside the rim.
static func _with_gap(paint: ShaderMaterial) -> ShaderMaterial:
	if paint == null or paint.shader == null:
		return null
	if not _gaps.has(paint):
		var code := paint.shader.code
		if not fits(code):
			push_warning("The paint of this ball has no v_code and v_at any more: it breaks without a gap.")
			return null
		var sh := Shader.new()
		sh.code = code.replace("void fragment() {", GAP)
		var m := paint.duplicate() as ShaderMaterial
		m.shader = sh
		m.set_shader_parameter(&"rim", rim())
		_gaps[paint] = m
	return _gaps[paint]


## The gap is cut with two things the robots' paint hands over: its code (what glows) and its place.
static func fits(code: String) -> bool:
	return code.contains("vec3 v_code;") and code.contains("vec3 v_at;") and code.contains("void fragment() {")

const GAP := "uniform vec2 rim[13];
uniform mat4 gap;

bool gone(vec3 at) {
	vec3 p = (gap * vec4(at, 1.0)).xyz;
	bool inside = false;
	int j = 12;
	for (int i = 0; i < 13; i++) {
		vec2 a = rim[i];
		vec2 b = rim[j];
		if ((a.y > p.y) != (b.y > p.y) && p.x < (b.x - a.x) * (p.y - a.y) / (b.y - a.y) + a.x) {
			inside = !inside;
		}
		j = i;
	}
	return inside && p.z > 0.0;
}

void fragment() {
	if (v_code.g > 0.5 && v_code.b < 0.5 && gone(v_at)) {
		discard;
	}
"


## The broken edge, as thick as the glass, and the cracks that run from it. +Z is outside.
static func edge(radius: float) -> ArrayMesh:
	if _edges.has(radius):
		return _edges[radius]
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var points := PackedVector3Array()
	var colors := PackedColorArray()
	var tri := func(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
		for p: Vector3 in [a, b, c]:
			points.append(p)
			colors.append(color)
	var on := func(p: Vector2, up: float) -> Vector3:
		return Vector3(p.x, p.y, sqrt(maxf(radius * radius - p.length_squared(), 0.0)) + up)
	var crack := func(a: Vector2, b: Vector2, wide_a: float, wide_b: float) -> void:
		var side := (b - a).orthogonal().normalized()
		tri.call(on.call(a - side * wide_a, 0.006), on.call(b + side * wide_b, 0.006), on.call(a + side * wide_a, 0.006), CRACK)
		tri.call(on.call(a - side * wide_a, 0.006), on.call(b - side * wide_b, 0.006), on.call(b + side * wide_b, 0.006), CRACK)
	var corners := rim()
	# The inner side of the edge: broken off a little further in or out at every corner.
	var inner: Array[Vector3] = []
	for c in corners:
		inner.append(on.call(c * rng.randf_range(0.86, 0.99), -DEEP * rng.randf_range(0.8, 1.2)))
	for i in N:
		var a := corners[i]
		var b := corners[(i + 1) % N]
		var shine := EDGE * (0.3 + 0.7 * maxf((a + b).normalized().dot(Vector2(-0.45, -0.89)), 0.0))
		tri.call(inner[i], inner[(i + 1) % N], on.call(b, 0.004), shine)
		tri.call(inner[i], on.call(b, 0.004), on.call(a, 0.004), shine * 0.65)
	for i in N:
		var from := corners[i]
		var turn := rng.randf_range(-0.3, 0.3)
		var mid := from + from.normalized().rotated(turn) * rng.randf_range(0.12, 0.24)
		var end := mid + from.normalized().rotated(-turn * 1.6) * rng.randf_range(0.10, 0.34)
		crack.call(from, mid, 0.016, 0.009)
		crack.call(mid, end, 0.009, 0.001)
		if i % 2 == 0:
			var next := corners[(i + 1) % N]
			crack.call(mid, next + next.normalized() * rng.randf_range(0.06, 0.2), 0.006, 0.004)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0, m)
	_edges[radius] = mesh
	return mesh
