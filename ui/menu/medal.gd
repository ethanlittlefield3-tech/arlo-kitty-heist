class_name MenuMedal
extends Control
## A medal: a turned steel plate of bronze, silver or gold, held to the wall by a rail spike. One to three holes in
## its rim say which it is without the color. Where none was won there is only the drilled hole, and a ring of chalk.

const ROOM := 1.75                   ## how much more than the plate is drawn: its shadow and the cracks

var grade := 1                       ## 1 bronze, 2 silver, 3 gold
var won := true
var radius := 118.0
var lit := 0.0                       ## a glint runs over it when this grows
var _age := 0.0
var _mat := ShaderMaterial.new()

func _init(which: int, r: float, has_won := true) -> void:
	grade = which
	radius = r
	won = has_won
	size = Vector2.ONE * radius * 2.0 * ROOM
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat.shader = preload("res://ui/menu/medal.gdshader")
	_mat.set_shader_parameter(&"concrete", load("res://ui/menu/concrete.webp"))
	_mat.set_shader_parameter(&"grade", grade)
	_mat.set_shader_parameter(&"won", 1.0 if won else 0.0)
	_mat.set_shader_parameter(&"radius", radius)
	_mat.set_shader_parameter(&"metal", Look.MEDAL[clampi(grade, 0, 3)])
	_mat.set_shader_parameter(&"hot", Look.HOT)
	material = _mat

## `at` is its middle. `age`: seconds since it was struck; it is not there yet below 0.
func put(at: Vector2, age: float, a := 1.0) -> void:
	position = at - size * 0.5
	_age = age
	visible = age >= 0.0 and a > 0.01
	_mat.set_shader_parameter(&"age", age)
	_mat.set_shader_parameter(&"seen", a)
	_mat.set_shader_parameter(&"lit", lit)
	if visible and is_inside_tree():
		_mat.set_shader_parameter(&"fine", maxf(get_global_transform_with_canvas().get_scale().x * get_viewport_transform().get_scale().x, 0.1))
		_mat.set_shader_parameter(&"glance", Menu.wall.glance())
		_mat.set_shader_parameter(&"flashes", Look.flashes())

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color.WHITE)
