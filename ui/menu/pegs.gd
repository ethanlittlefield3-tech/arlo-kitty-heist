class_name MenuPegs
extends Control
## A seam of drilled holes in the wall, two rows, one hole for each way there is. A rail spike is driven into one
## for every way that was done: painted in the exo's orange when nobody had done it before, else bare steel.

const WIDE := 880.0
const HIGH := 116.0
const MOST := 48                     ## the shader has room for no more
const SWING := 0.07                  ## seconds a spike is seen before it is home

var holes := 0
var _age := PackedFloat32Array()     # seconds since it began, below 0: an empty hole
var _new := PackedFloat32Array()
var _mat := ShaderMaterial.new()

func _init(count: int) -> void:
	holes = mini(count, MOST)
	size = Vector2(WIDE, HIGH)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_age.resize(MOST)
	_age.fill(-1.0)
	_new.resize(MOST)
	_mat.shader = preload("res://ui/menu/pegs.gdshader")
	_mat.set_shader_parameter(&"concrete", load("res://ui/menu/concrete.webp"))
	_mat.set_shader_parameter(&"holes", holes)
	_mat.set_shader_parameter(&"pace", minf(47.0, (WIDE - 34.0) / maxf(ceilf(holes / 2.0), 1.0)))
	_mat.set_shader_parameter(&"hot", Look.HOT)
	material = _mat
	_send()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size).grow(40.0), Color.WHITE)      # room for the shadow of one that comes down

## `now`: it is in already.
func drive(i: int, is_new: bool, now := false) -> void:
	if i < holes:
		_age[i] = 9.0 if now else 0.0
		_new[i] = 1.0 if is_new else 0.0
		_send()

func _process(dt: float) -> void:
	var moved := false
	for i in holes:
		if _age[i] >= 0.0 and _age[i] < 9.0:
			_age[i] = minf(_age[i] + dt, 9.0)
			moved = true
	if moved:
		_send()

func _send() -> void:
	_mat.set_shader_parameter(&"age", _age)
	_mat.set_shader_parameter(&"fresh", _new)
	if is_inside_tree():
		_mat.set_shader_parameter(&"fine", maxf(get_global_transform_with_canvas().get_scale().x * get_viewport_transform().get_scale().x, 0.1))
		_mat.set_shader_parameter(&"flashes", Look.flashes())
