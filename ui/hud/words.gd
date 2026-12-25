class_name HudWords
extends HudPart
## Everything the display says: the task at the top left, one line in the lower middle, one button
## prompt over it, and a challenge's readout at the top. One of each at a time, and short.

const ICON := "res://controls/key_icon.gd"      ## the controls thread's button pictures
const KEY := 58.0

var _task := Look.label(28)
var _task_bar := 0.0
var _task_t := 9.0
var _say := Look.label(28)
var _say_left := 0.0
var _say_in := 0.0
var _ask := Look.label(34, Look.INK, true)
var _ask_in := 0.0
var _action: StringName = &""
var _icon: Control
var _big := Look.label(58, Look.INK, true)
var _small := Look.label(26)
var _noted := 0.0
var _tally_on := false
var _pop := 9.0

func _ready() -> void:
	for l: Label in [_task, _say, _ask, _big, _small]:
		add_child(l)
		l.modulate.a = 0.0
	_say.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_say.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_say.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	for l: Label in [_big, _small]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Controls.device_changed.connect(func(_pad: bool) -> void: _fresh_icon())
	resized.connect(_lay_out)
	_lay_out()

func _lay_out() -> void:
	var wide := minf(1080.0, size.x - 160.0)
	_say.size = Vector2(wide, 90.0)
	_say.position = Vector2((size.x - wide) * 0.5, size.y - 236.0)
	for l: Label in [_big, _small]:
		l.size.x = 700.0
	_big.position = Vector2(size.x * 0.5 - 350.0, 26.0)
	_small.position = Vector2(size.x * 0.5 - 350.0, 100.0)

func task(text: String) -> void:
	if text == _task.text and text != "":
		return
	if text != "":
		_task.text = text
	_task_t = 0.0 if text != "" else -1.0

func say(text: String, seconds: float) -> void:
	_say.text = text
	_say_left = seconds if text != "" else 0.0
	_say_in = 0.0

func prompt(action: StringName, text: String) -> void:
	if action == _action and _ask.text == text:
		return
	_action = action
	_ask.text = text
	_ask_in = 0.0
	_fresh_icon()

func prompt_done() -> void:
	_action = &""

func _fresh_icon() -> void:
	if is_instance_valid(_icon):
		_icon.queue_free()
	_icon = null
	if _action != &"" and ResourceLoader.exists(ICON):
		_icon = (load(ICON) as GDScript).new(_action)
		add_child(_icon)
	queue_redraw()

func tally(big: String, small: String) -> void:
	_tally_on = big != "" or small != ""
	if _tally_on:
		_big.text = big
		if _noted <= 0.0:
			_small.text = small

func tally_note(text: String, good: bool) -> void:
	_noted = 1.5
	_small.text = text
	_small.add_theme_color_override(&"font_color", Look.HOT if good else Look.STONE)

func tally_medal(medal: int) -> void:
	_noted = 9.0
	_pop = 0.0
	_big.add_theme_color_override(&"font_color", Look.MEDAL[clampi(medal, 0, 3)] if medal > 0 else Look.INK)
	_small.text = ["", "Bronze", "Silver", "Gold"][clampi(medal, 0, 3)]

func tick(dt: float, _s: Dictionary) -> void:
	var w: float = hud.woke(0.6)
	# the task: slides in from the left behind a bar
	if _task_t >= 0.0:
		_task_t += dt
	_task_bar = Look.ease_to(_task_bar, 1.0 if _task_t >= 0.0 and _task.text != "" else 0.0, 10.0, dt)
	_task.modulate.a = _task_bar * w
	_task.position = Vector2(64.0 - (1.0 - _task_bar) * 60.0, 44.0)
	# the line
	_say_left -= dt
	_say_in = minf(_say_in + dt / 0.22, 1.0)
	_say.modulate.a = Look.ease_to(_say.modulate.a, w if _say_left > 0.0 else 0.0, 12.0 if _say_left > 0.0 else 6.0, dt)
	_say.position.y = size.y - 236.0 + pow(1.0 - _say_in, 3.0) * 18.0
	# the prompt
	_ask_in = minf(_ask_in + dt / 0.25, 1.0)
	var asked := _action != &""
	_ask.modulate.a = Look.ease_to(_ask.modulate.a, w if asked else 0.0, 14.0, dt)
	var key_wide := _key_width()
	var wide := key_wide + 18.0 + _ask.size.x
	var x := (size.x - wide) * 0.5
	var y := size.y - 306.0 + pow(1.0 - _ask_in, 3.0) * 26.0
	_ask.position = Vector2(x + key_wide + 18.0, y - _ask.size.y * 0.5)
	if is_instance_valid(_icon):
		_icon.size = Vector2(key_wide, 64.0)
		_icon.position = Vector2(x, y - 32.0)
		_icon.modulate.a = _ask.modulate.a
	_ask_spot = Vector2(x, y)
	# the tally
	_noted -= dt
	_pop += dt
	if _noted <= 0.0 and _noted + dt > 0.0:
		_small.remove_theme_color_override(&"font_color")
		_small.add_theme_color_override(&"font_color", Look.INK)
	for l: Label in [_big, _small]:
		l.modulate.a = Look.ease_to(l.modulate.a, w if _tally_on else 0.0, 12.0, dt)
	var pop := maxf(0.0, 1.0 - _pop / 0.35)
	_big.pivot_offset = Vector2(350.0, 40.0)
	_big.scale = Vector2.ONE * (1.0 + 0.3 * pop * pop)
	if _ask.modulate.a > 0.01 or _task_bar > 0.01:
		queue_redraw()

var _ask_spot := Vector2.ZERO

func _key_width() -> float:
	if is_instance_valid(_icon):
		return 64.0
	return maxf(KEY, Look.width(Controls.key(_action), 28, true) + 30.0) if _action != &"" else KEY

func _draw() -> void:
	ink.clear()
	if _task_bar > 0.01:
		ink.box(Rect2(48.0 - (1.0 - _task_bar) * 60.0, 48.0, 6.0, 30.0), 2.0, Color(Look.HOT, _task.modulate.a), 2.0)
	var a := _ask.modulate.a
	if a > 0.01 and _icon == null and _action != &"":
		var r := Rect2(_ask_spot.x, _ask_spot.y - KEY * 0.5, _key_width(), KEY)
		ink.box(r, 10.0, Color(Look.INK, a), 3.0)
		ink.box(Rect2(r.position + Vector2(4, 4), r.size - Vector2(8, 13)), 8.0, Color(Look.SOOT, a))
	ink.put(self)
	if a > 0.01 and _icon == null and _action != &"":
		var c := Vector2(_ask_spot.x + _key_width() * 0.5, _ask_spot.y + 6.0)
		draw_string(Look.big(), c - Vector2(Look.width(Controls.key(_action), 28, true) * 0.5, 0.0), Controls.key(_action), HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(Look.INK, a))
