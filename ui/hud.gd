extends CanvasLayer
## A plain Hud until the real one is merged: aim point, hull, one line of words, one prompt.

var _exo: Node
var _root: Control
var _say: Label
var _ask: Label
var _hull: Label
var _until := 0.0

func begin(player: Node, _camera: Camera3D = null) -> void:
	finish()
	_exo = player
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_root.draw.connect(_draw_aim)
	_hull = _line(26, Control.PRESET_BOTTOM_LEFT, Vector2(48, -80))
	_say = _line(28, Control.PRESET_CENTER_TOP, Vector2(-480, 90))
	_ask = _line(34, Control.PRESET_CENTER_BOTTOM, Vector2(-480, -190))

func _line(size: int, where: Control.LayoutPreset, off: Vector2) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override(&"font_size", size)
	l.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.7))
	l.add_theme_constant_override(&"outline_size", 8)
	l.set_anchors_and_offsets_preset(where)
	l.position += off
	l.custom_minimum_size.x = 960.0
	if where != Control.PRESET_BOTTOM_LEFT:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_root.add_child(l)
	return l

func _draw_aim() -> void:
	var c := _root.size * 0.5
	_root.draw_circle(c, 3.5, Color(0, 0, 0, 0.5))
	_root.draw_circle(c, 2.2, Color(1, 1, 1, 0.95))

func finish() -> void:
	if is_instance_valid(_root):
		_root.queue_free()
	_root = null

func _process(_dt: float) -> void:
	if _root == null:
		return
	if is_instance_valid(_exo) and _exo.get(&"hull") != null:
		_hull.text = "Hull %d" % ceili(_exo.get(&"hull"))
	if Time.get_ticks_msec() / 1000.0 > _until:
		_say.text = ""

func task(_text: String, _where: Variant = null) -> void: pass

func say(text: String, seconds := 4.0) -> void:
	if _root:
		_say.text = text
		_until = Time.get_ticks_msec() / 1000.0 + seconds

func prompt(action: StringName, text := "") -> void:
	if _root:
		_ask.text = "%s   %s" % [Controls.key(action), text]

func prompt_done() -> void:
	if _root:
		_ask.text = ""

func hurt(_from: Vector3, _amount := 0.2) -> void: pass
func boss(_node: Node) -> void: pass
func mark(_node: Node3D, _kind := &"prop", _word := "") -> void: pass
func unmark(_node: Node3D) -> void: pass
