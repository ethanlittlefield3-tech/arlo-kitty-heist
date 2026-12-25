class_name DangerRing
extends MeshInstance3D
## Where something is about to come down: a red ring on the ground that fills up, full when it lands.
## A low wall of light stands on the ring, because a flat one is a thin line from inside the suit.

const WALL := 0.7
const SIDES := 48

static var _shape: ArrayMesh
static var _paint: ShaderMaterial

var radius := 1.0
## Seconds until it lands.
var left := 1.0

var _all := 1.0


## `seconds` until what comes down is there. The ring goes by itself soon after.
static func show_at(at: Vector3, how_wide: float, seconds: float) -> DangerRing:
	var r := DangerRing.new()
	r.radius = how_wide
	r.left = maxf(seconds, 0.05)
	r._all = r.left
	r.mesh = _made()
	r.material_override = _paint
	r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	r.scale = Vector3(how_wide, 1.0, how_wide)
	r.add_to_group(&"danger_rings")
	Game.home().add_child(r)
	r.move_to(at)
	r._draw_it()
	return r


func move_to(at: Vector3) -> void:
	global_position = at + Vector3.UP * 0.07


## It landed, or it will not come any more.
func done() -> void:
	left = minf(left, 0.0)


func _physics_process(dt: float) -> void:
	left -= dt
	if left < -0.25:
		queue_free()
		return
	_draw_it()


func _draw_it() -> void:
	set_instance_shader_parameter(&"full", clampf(1.0 - left / _all, 0.0, 1.0))
	set_instance_shader_parameter(&"fade", clampf(1.0 + left * 4.0, 0.0, 1.0) * clampf((_all - left) * 8.0, 0.15, 1.0))
	set_instance_shader_parameter(&"wide", radius)


## A disc of one metre with the wall on its rim. UV: how far from the middle; UV2.x: how high up.
static func _made() -> ArrayMesh:
	if _shape:
		return _shape
	_paint = ShaderMaterial.new()
	_paint.shader = load("res://robots/air/danger_ring.gdshader")
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var put := func(p: Vector3, out: float, up: float) -> void:
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(out, 0.0))
		st.set_uv2(Vector2(up, 0.0))
		st.add_vertex(p)
	for i in SIDES:
		var a := Vector3(cos(TAU * i / SIDES), 0, sin(TAU * i / SIDES))
		var b := Vector3(cos(TAU * (i + 1) / SIDES), 0, sin(TAU * (i + 1) / SIDES))
		var h := Vector3.UP * WALL
		put.call(Vector3.ZERO, 0.0, 0.0)
		put.call(b, 1.0, 0.0)
		put.call(a, 1.0, 0.0)
		put.call(a, 1.0, 0.0001)
		put.call(b, 1.0, 0.0001)
		put.call(b + h, 1.0, 1.0)
		put.call(a, 1.0, 0.0001)
		put.call(b + h, 1.0, 1.0)
		put.call(a + h, 1.0, 1.0)
	_shape = st.commit()
	return _shape
