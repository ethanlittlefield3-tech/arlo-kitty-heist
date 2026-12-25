class_name AirBeam
extends Node3D
## The red aiming laser: a thin line and a dot where it lands. Red means danger, so the player
## reads "it is about to shoot, and at this spot". Call `aim(from, to, level)` every tick while it
## is on, and `off()`.

var on := false
var _line := MeshInstance3D.new()
var _dot := MeshInstance3D.new()


func _init() -> void:
	top_level = true
	visible = false
	var quad := PlaneMesh.new()
	quad.size = Vector2(1, 1)
	quad.material = preload("res://robots/air/beam_streak.tres")
	_line.mesh = quad
	_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_line.extra_cull_margin = 4.0
	add_child(_line)
	var ball := QuadMesh.new()
	ball.size = Vector2(0.5, 0.5)
	ball.material = preload("res://robots/air/beam_dot.tres")
	_dot.mesh = ball
	_dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_dot)


## `level` 0..1: how sure it is. It thickens and brightens just before the shot.
func aim(from: Vector3, to: Vector3, level: float) -> void:
	var z := from - to
	if z.length_squared() < 0.01:
		return
	var x := z.cross(Vector3.UP)
	x = x.normalized() if x.length_squared() > 1e-6 else Vector3.RIGHT
	_line.global_transform = Transform3D(Basis(x, z.cross(x).normalized(), z), (from + to) * 0.5)
	_line.set_instance_shader_parameter(&"level", level)
	_dot.global_position = to + z.normalized() * 0.12
	_dot.scale = Vector3.ONE * (0.6 + level * 1.0)
	_dot.set_instance_shader_parameter(&"level", level)
	if not on:
		on = true
		visible = true
		_line.reset_physics_interpolation()
		_dot.reset_physics_interpolation()


func off() -> void:
	on = false
	visible = false
