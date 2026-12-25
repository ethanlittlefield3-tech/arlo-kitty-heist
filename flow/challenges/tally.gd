class_name Tally
extends CanvasLayer
## The readout of a challenge: a big line at the top of the screen, a small one under it.

const INK := Color(0.97, 0.95, 0.90)
const MEDAL: Array[Color] = [INK, Color(0.86, 0.55, 0.33), Color(0.86, 0.90, 0.95), Color(1.0, 0.80, 0.30)]

var _big := Label.new()
var _small := Label.new()
var _flash: Tween
var _noted := 0             ## A note stays until this moment (ms).

func _init() -> void:
	layer = 20
	add_to_group(&"tally")
	for l: Label in [_big, _small]:
		l.set_anchors_preset(Control.PRESET_CENTER_TOP)
		l.grow_horizontal = Control.GROW_DIRECTION_BOTH
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_color_override(&"font_color", INK)
		l.add_theme_color_override(&"font_outline_color", Color(0.05, 0.05, 0.06, 0.75))
		add_child(l)
	_big.add_theme_font_size_override(&"font_size", 54)
	_big.add_theme_constant_override(&"outline_size", 12)
	_big.offset_top = 26.0
	_small.add_theme_font_size_override(&"font_size", 26)
	_small.add_theme_constant_override(&"outline_size", 9)
	_small.offset_top = 96.0

func show_it(lines: Array[String]) -> void:
	_big.text = lines[0]
	if Time.get_ticks_msec() > _noted:
		_small.text = lines[1]

## A short word in color over the small line (ahead of the best run, behind it).
func note(text: String, good: bool) -> void:
	_noted = Time.get_ticks_msec() + 1300
	_small.text = text
	_small.modulate = Color(0.62, 1.0, 0.66) if good else Color(1.0, 0.62, 0.45)
	if _flash:
		_flash.kill()
	_flash = create_tween()
	_flash.tween_interval(1.1)
	_flash.tween_property(_small, "modulate", Color.WHITE, 0.4)

func shine(medal: int) -> void:
	_big.add_theme_color_override(&"font_color", MEDAL[medal])
	_noted = Time.get_ticks_msec() + 9000
	_small.text = ChallengeList.MEDALS[medal]
	_big.pivot_offset = _big.size * 0.5
	var t := create_tween()
	t.tween_property(_big, "scale", Vector2.ONE * 1.25, 0.12)
	t.tween_property(_big, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
