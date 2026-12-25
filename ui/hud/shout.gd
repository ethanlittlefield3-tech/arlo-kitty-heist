class_name HudShout
extends HudPart
## One big line in the upper middle, for what is worth stopping for: a new way to beat a robot, a
## street that is clear. It is stamped in like a plate, and at the end it breaks in two and falls.

const Y := 262.0
const BIG := 76

var _text := ""
var _small := ""
var _t := 0.0
var _for := 2.2
var _next: Array[Array] = []
var _bits: Array[Array] = []     # sparks: at, speed, life
var _halves: Array[Half] = []
var _small_col := Look.HOT

## `quiet`: the small line is there to be read, not to be proud of.
func shout(text: String, small: String, seconds: float, quiet := false) -> void:
	if text == "" or text == _text:
		return
	if _text != "" and _t < _for and _next.size() < 3:      # one after the other, and none twice
		if not _next.any(func(n: Array) -> bool: return n[0] == text):
			_next.append([text, small, seconds, quiet])
			_for = minf(_for, maxf(_t, 1.1))
		return
	_text = text
	_small = small
	_small_col = Look.INK if quiet else Look.HOT
	_for = seconds
	_t = 0.0
	visible = true
	hud.helmet.jolt(Vector2(0, 150.0))
	for h in _halves:
		h.visible = false
		h.queue_redraw()
	var wide := Look.width(text, BIG, true) * 0.5
	for i in 18:
		var side := -1.0 if i % 2 == 0 else 1.0
		var a := randf_range(-0.9, 0.9)
		_bits.append([Vector2(side * wide, randf_range(-26.0, 6.0)), Vector2(side * cos(a), sin(a)) * randf_range(140.0, 620.0), randf_range(0.16, 0.40)])

func tick(dt: float, _s: Dictionary) -> void:
	if _text == "":
		return
	_t += dt
	for b in _bits:
		b[1] = (b[1] as Vector2) * exp(-3.5 * dt) + Vector2(0, 700.0 * dt)
		b[0] += b[1] * dt
		b[2] -= dt
	_bits = _bits.filter(func(b: Array) -> bool: return b[2] > 0.0)
	if _t > _for + 0.75:
		_text = ""
		visible = false
		if not _next.is_empty():
			var n: Array = _next.pop_front()
			shout(n[0], n[1], n[2], n[3])
	queue_redraw()

func _draw() -> void:
	if _text == "":
		return
	var o := Vector2(size.x * 0.5, Y)
	var gone := _t - _for
	if gone <= 0.0:
		var u := clampf(_t / 0.09, 0.0, 1.0)
		var big := lerpf(1.75, 1.0, u * u) * (1.0 - 0.035 * sin(clampf((_t - 0.09) / 0.16, 0.0, 1.0) * PI))
		draw_set_transform(o, 0.0, Vector2.ONE * big)
		Look.write(self, _text, Vector2.ZERO, BIG, Color(Look.INK, u), 0.5, true)
		_ink_bits()
	for i in 2:
		_halves[i].visible = gone > 0.0
		if gone > 0.0:                 # the upper half slides off to the left, the lower one drops
			var s := -1.0 if i == 0 else 1.0
			_halves[i].position = o + Vector2(s * 90.0 * gone, 1200.0 * gone * gone + (-250.0 * gone if i == 0 else 70.0 * gone))
			_halves[i].rotation = s * 0.40 * gone
			_halves[i].modulate.a = 1.0 - clampf((gone - 0.30) / 0.40, 0.0, 1.0)
	if _small != "":
		var into := clampf((_t - 0.12) / 0.15, 0.0, 1.0) * (1.0 - clampf(gone / 0.2, 0.0, 1.0))
		draw_set_transform(o, 0.0, Vector2.ONE)
		Look.write(self, _small, Vector2(0, 48.0), 30, Color(_small_col, into), 0.5, _small_col == Look.HOT)

func _ready() -> void:
	visible = false
	for i in 2:
		var h := Half.new()
		var m := ShaderMaterial.new()
		m.shader = preload("res://ui/hud/cut.gdshader")
		m.set_shader_parameter(&"side", 1.0 if i == 0 else -1.0)
		m.set_shader_parameter(&"line", -BIG * 0.30)
		h.material = m
		h.of = self
		h.visible = false
		add_child(h)
		_halves.append(h)

## The words once more, cut along the crack by a shader.
class Half extends Control:
	var of: HudShout

	func _draw() -> void:
		Look.write(self, of._text, Vector2.ZERO, BIG, Look.INK, 0.5, true)

func _ink_bits() -> void:
	ink.clear()
	for b in _bits:
		var h := clampf(b[2] / 0.25, 0.0, 1.0)
		ink.stroke(b[0], b[0] + (b[1] as Vector2) * 0.024, 2.0 + 2.5 * h, Color(Look.HOT.lerp(Color(1.0, 0.93, 0.76), h), h))
	ink.put(self)
