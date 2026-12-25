class_name SceneGlass
extends CanvasLayer
## What a scene lays over the picture (scene_glass.gdshader), and the small line that says that
## any key skips it. Costs nothing while no scene runs: it is hidden then.

const LAYER := 70

var _rect := ColorRect.new()
var _hint := Label.new()
var _mat := ShaderMaterial.new()

func _init() -> void:
	layer = LAYER
	visible = false
	_mat.shader = preload("res://flow/scenes/scene_glass.gdshader")
	_rect.material = _mat
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rect)
	_hint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_hint.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hint.offset_right = -44.0
	_hint.offset_bottom = -34.0
	_hint.add_theme_font_size_override(&"font_size", 22)
	_hint.add_theme_color_override(&"font_color", Color(1.0, 0.96, 0.9))
	_hint.modulate.a = 0.0
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hint)

## One of the shader's numbers.
func put(what: StringName, value: float) -> void:
	_mat.set_shader_parameter(what, value)

func clear() -> void:
	for n: StringName in [&"bars", &"dark", &"lids", &"leak", &"lamps", &"wake", &"glare", &"dust", &"cut", &"smear"]:
		put(n, 0.0)
	hint(0.0)

func hint(a: float) -> void:
	_hint.modulate.a = a * 0.62
	if a > 0.0:
		_hint.text = "Any button skips" if Controls.pad else "Any key skips"

func tick(t: float) -> void:
	put(&"t", t)
	var s := _rect.size
	if s.y > 0.0:
		put(&"aspect", s.x / s.y)
