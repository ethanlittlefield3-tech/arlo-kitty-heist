class_name KeyIcon
extends Control
## The button of an action, drawn: a key cap, a mouse with the right button lit, or the controller's
## own button, whatever the player has in hand. It plays how to press it, so a prompt needs no
## sentence for that.
##   add_child(KeyIcon.make(&"guard", KeyIcon.HOLD, 44.0))
## Others that draw by themselves call `KeyIcon.paint(canvas, middle, height, &"pile", ...)`.

enum { STILL, TAP, HOLD, LET_GO }      ## how to press: just shown, a tap, hold, hold and let go

const INK := Color(0.09, 0.075, 0.06)
const PAPER := Color(0.957, 0.937, 0.894)
const HOT := Color(1.0, 0.478, 0.141)

## The four colours every player knows from the controller itself.
const FACE := {
	JOY_BUTTON_A: Color(0.42, 0.80, 0.33), JOY_BUTTON_B: Color(0.93, 0.33, 0.28),
	JOY_BUTTON_X: Color(0.33, 0.62, 0.95), JOY_BUTTON_Y: Color(0.97, 0.79, 0.25),
}
const SHORT := {
	KEY_SPACE: "Space", KEY_SHIFT: "Shift", KEY_CTRL: "Ctrl", KEY_ESCAPE: "Esc", KEY_TAB: "Tab",
	KEY_ENTER: "Enter", KEY_ALT: "Alt",
}

var action: StringName = &"":
	set(v):
		action = v
		_fit()
var how := STILL
var tall := 44.0:
	set(v):
		tall = v
		_fit()

var _t := 0.0

static var _boxes := {}


static func make(what: StringName, press := STILL, height := 44.0) -> KeyIcon:
	var k := KeyIcon.new()
	k.how = press
	k.tall = height
	k.action = what
	return k


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	Controls.device_changed.connect(func(_pad: bool) -> void: _fit())
	_fit()


func _fit() -> void:
	custom_minimum_size = Vector2(width(action, tall), tall * 1.12)
	update_minimum_size()
	queue_redraw()


func _process(dt: float) -> void:
	if how != STILL and is_visible_in_tree():
		_t += dt / maxf(Engine.time_scale, 0.02)
		queue_redraw()


## Whoever lays it out may make it bigger or smaller: it fills what it gets.
func _draw() -> void:
	var h := minf(size.y / 1.12, tall * size.x / maxf(width(action, tall), 1.0)) if size.y > 1.0 else tall
	paint(self, size * 0.5 - Vector2(0, h * 0.02), h, action, how, _t)


# ------------------------------------------------------------ for everybody

## How a button is pressed most of the time: held for the hook and the left hand, tapped for the rest.
static func usual(what: StringName) -> int:
	match what:
		&"grapple", &"guard", &"plate", &"palm": return HOLD
		&"move", &"look": return STILL
	return TAP


## How a prompt wants it pressed, by its first word: "Ram the wall" and "Let go" are a button held
## and then let go, "Hold" is what it says, and everything else is pressed as usual.
static func for_words(what: StringName, words: String) -> int:
	var first := words.to_lower()
	if first.begins_with("ram") or first.begins_with("let go") or first.begins_with("wind"):
		return LET_GO
	return HOLD if first.begins_with("hold") else usual(what)


## How wide the icon is at this height.
static func width(what: StringName, height: float) -> float:
	var b := _button(what)
	match b.kind:
		&"key": return maxf(height, _word(b.text, height * 0.5).x + height * 0.62)
		&"mouse": return height * 0.72
		&"bumper": return height * 1.36
		&"trigger": return height * 1.04
		&"arrows": return height * 3.2
	return height


## Draws it with its middle at `at`. `time` in seconds makes the press play; `alpha` fades it.
static func paint(on: CanvasItem, at: Vector2, height: float, what: StringName, press := STILL, time := 0.0, alpha := 1.0) -> void:
	if alpha <= 0.01 or what == &"":
		return
	var b := _button(what)
	var p := _pressed(press, time)
	var down: float = p.x
	var w := width(what, height)
	var c := at + Vector2(0, down * height * 0.055)
	match b.kind:
		&"key": _key(on, c, w, height, b.text, down, alpha)
		&"mouse": _mouse(on, c, height, b.button, down, alpha)
		&"face": _face(on, c, height, b.text, FACE.get(b.button, PAPER), down, alpha)
		&"stick": _stick(on, c, height, b.text, down, alpha)
		&"bumper", &"trigger": _shoulder(on, c, w, height, b.text, b.kind == &"trigger", down, alpha)
		&"dpad": _dpad(on, c, height, b.button, alpha)
		&"arrows": _arrows(on, c, height, alpha)
	if press == HOLD or press == LET_GO:
		_bar(on, at + Vector2(0, height * 0.62), maxf(w * 0.62, height * 0.6), height * 0.07, p.y, press == LET_GO and p.y >= 1.0 and down < 0.5, alpha)


## x: how far the button is down, y: how full the bar under it is.
static func _pressed(press: int, time: float) -> Vector2:
	match press:
		TAP:
			var t := fmod(time, 1.15)
			return Vector2(smoothstep(0.0, 0.05, t) * (1.0 - smoothstep(0.16, 0.26, t)), 0.0)
		HOLD:
			var t := fmod(time, 1.9)
			return Vector2(smoothstep(0.0, 0.07, t) * (1.0 - smoothstep(1.5, 1.6, t)), clampf(t / 1.1, 0.0, 1.0) * (1.0 - smoothstep(1.5, 1.7, t)))
		LET_GO:
			var t := fmod(time, 1.9)
			return Vector2(smoothstep(0.0, 0.07, t) * (1.0 - smoothstep(0.95, 1.0, t)), clampf(t / 0.9, 0.0, 1.0) * (1.0 - smoothstep(1.45, 1.6, t)))
	return Vector2.ZERO


## Which button it is on the device in hand: {kind, text, button}.
static func _button(what: StringName) -> Dictionary:
	var a: Dictionary = Controls.ACTIONS.get(String(what), {})
	if what == &"move":
		return {kind = &"stick", text = "L", button = -1} if Controls.pad else {kind = &"arrows", text = "", button = -1}
	if what == &"look":
		return {kind = &"stick", text = "R", button = -1} if Controls.pad else {kind = &"mouse", text = "", button = 0}
	if Controls.pad:
		for b: JoyButton in a.get("pad", []):
			match b:
				JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER:
					return {kind = &"bumper", text = Controls.PAD_NAMES[b], button = b}
				JOY_BUTTON_LEFT_STICK, JOY_BUTTON_RIGHT_STICK:
					return {kind = &"stick", text = Controls.PAD_NAMES[b], button = b}
				JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT:
					return {kind = &"dpad", text = "", button = b}
			return {kind = &"face", text = Controls.PAD_NAMES.get(b, "?"), button = b}
		if a.has("axis"):
			var ax: int = a.axis[0]
			if ax == JOY_AXIS_TRIGGER_LEFT or ax == JOY_AXIS_TRIGGER_RIGHT:
				return {kind = &"trigger", text = "LT" if ax == JOY_AXIS_TRIGGER_LEFT else "RT", button = ax}
			return {kind = &"stick", text = "L" if ax <= JOY_AXIS_LEFT_Y else "R", button = -1}
	for k: Key in a.get("keys", []):
		return {kind = &"key", text = SHORT.get(k, OS.get_keycode_string(DisplayServer.keyboard_get_keycode_from_physical(k) if DisplayServer.get_name() != "headless" else k)), button = k}
	for m: MouseButton in a.get("mouse", []):
		return {kind = &"mouse", text = "", button = m}
	return {kind = &"key", text = "?", button = 0}


# ------------------------------------------------------------ the shapes

static func _font() -> Font:
	return ThemeDB.fallback_font


static func _word(text: String, px: float) -> Vector2:
	return _font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(px))


static func _text(on: CanvasItem, at: Vector2, text: String, px: float, tint: Color) -> void:
	var f := _font()
	var s := _word(text, px)
	var base := at + Vector2(-s.x * 0.5, (f.get_ascent(int(px)) - f.get_descent(int(px))) * 0.5)
	on.draw_string(f, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(px), tint)
	# A second time a hair beside it: the plain font becomes a bold one.
	on.draw_string(f, base + Vector2(px * 0.035, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(px), tint)


## A rounded box; the four corners are top left, top right, bottom right, bottom left.
static func _box(on: CanvasItem, r: Rect2, corners: Vector4, fill: Color, edge: Color, line: float) -> void:
	var key := [corners.round(), fill, edge, snappedf(line, 0.5)]
	var sb: StyleBoxFlat = _boxes.get(key)
	if sb == null:
		sb = StyleBoxFlat.new()
		sb.bg_color = fill
		sb.border_color = edge
		sb.set_border_width_all(int(roundf(line)))
		sb.corner_radius_top_left = int(corners.x)
		sb.corner_radius_top_right = int(corners.y)
		sb.corner_radius_bottom_right = int(corners.z)
		sb.corner_radius_bottom_left = int(corners.w)
		sb.corner_detail = 6
		sb.anti_aliasing = true
		if _boxes.size() > 240:
			_boxes.clear()
		_boxes[key] = sb
	on.draw_style_box(sb, r)


static func _fade(c: Color, alpha: float) -> Color:
	return Color(c, snappedf(c.a * alpha, 0.05))


static func _key(on: CanvasItem, c: Vector2, w: float, h: float, text: String, down: float, alpha: float) -> void:
	var r := Rect2(c - Vector2(w, h) * 0.5, Vector2(w, h))
	var round_by := Vector4.ONE * h * 0.2
	# The side of the cap: it gets thinner as the key goes down.
	_box(on, Rect2(r.position + Vector2(0, h * 0.1 * (1.0 - down)), r.size), round_by, _fade(PAPER, 0.5 * alpha), Color.TRANSPARENT, 0.0)
	var lit := down > 0.5
	_box(on, r, round_by, _fade(PAPER if lit else INK, alpha if lit else 0.94 * alpha), _fade(PAPER, alpha), maxf(h * 0.05, 1.5))
	_text(on, c, text, h * (0.56 if text.length() == 1 else 0.42), _fade(INK if lit else PAPER, alpha))


static func _mouse(on: CanvasItem, c: Vector2, h: float, button: int, down: float, alpha: float) -> void:
	var w := h * 0.68
	var r := Rect2(c - Vector2(w, h) * 0.5, Vector2(w, h))
	var line := maxf(h * 0.05, 1.5)
	var big := w * 0.5
	_box(on, r, Vector4.ONE * big, _fade(INK, 0.94 * alpha), _fade(PAPER, alpha), line)
	var tint := _fade(HOT.lerp(PAPER, down * 0.5), alpha)
	var gap := line * 1.6
	var half := Vector2(w * 0.5 - gap * 1.25, h * 0.38)
	match button:
		MOUSE_BUTTON_LEFT:
			_box(on, Rect2(r.position + Vector2(gap, gap), half), Vector4(big * 0.8, 1, 1, 1), tint, Color.TRANSPARENT, 0.0)
		MOUSE_BUTTON_RIGHT:
			_box(on, Rect2(r.position + Vector2(w - gap - half.x, gap), half), Vector4(1, big * 0.8, 1, 1), tint, Color.TRANSPARENT, 0.0)
		MOUSE_BUTTON_XBUTTON1, MOUSE_BUTTON_XBUTTON2:
			var y := h * (0.5 if button == MOUSE_BUTTON_XBUTTON1 else 0.36)
			_box(on, Rect2(r.position + Vector2(-line * 0.8, y), Vector2(w * 0.24, h * 0.17)), Vector4.ONE * 2.0, tint, Color.TRANSPARENT, 0.0)
	var cut := r.position.y + h * 0.42
	on.draw_line(Vector2(r.position.x + line, cut), Vector2(r.end.x - line, cut), _fade(PAPER, 0.7 * alpha), line * 0.6, true)
	on.draw_line(Vector2(c.x, r.position.y + line), Vector2(c.x, cut), _fade(PAPER, 0.7 * alpha), line * 0.6, true)
	var wheel := button in [MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]
	_box(on, Rect2(c.x - w * 0.09, r.position.y + h * 0.13, w * 0.18, h * 0.2), Vector4.ONE * w * 0.09, _fade(HOT if wheel else PAPER, alpha), Color.TRANSPARENT, 0.0)


static func _face(on: CanvasItem, c: Vector2, h: float, text: String, tint: Color, down: float, alpha: float) -> void:
	var lit := down > 0.5
	on.draw_circle(c, h * 0.5, _fade(tint, alpha), true, -1.0, true)
	if not lit:
		on.draw_circle(c, h * 0.43, _fade(INK, 0.96 * alpha), true, -1.0, true)
	var ink := _fade(INK if lit else tint, alpha)
	var line := maxf(h * 0.06, 1.5)
	match text:
		"Menu":
			for i in 3:
				on.draw_line(c + Vector2(-0.17, (i - 1) * 0.13) * h, c + Vector2(0.17, (i - 1) * 0.13) * h, ink, line)
		"View":
			on.draw_rect(Rect2(c + Vector2(-0.2, -0.17) * h, Vector2(0.27, 0.22) * h), ink, false, line)
			on.draw_rect(Rect2(c + Vector2(-0.07, -0.05) * h, Vector2(0.27, 0.22) * h), ink, true)
		_:
			_text(on, c, text, h * 0.58, ink)


static func _stick(on: CanvasItem, c: Vector2, h: float, text: String, down: float, alpha: float) -> void:
	var line := maxf(h * 0.05, 1.5)
	on.draw_circle(c, h * 0.5, _fade(INK, 0.94 * alpha), true, -1.0, true)
	on.draw_arc(c, h * 0.5 - line * 0.5, 0.0, TAU, 40, _fade(PAPER, alpha), line, true)
	on.draw_circle(c, h * 0.31, _fade(PAPER if down > 0.5 else PAPER.darkened(0.12), alpha), true, -1.0, true)
	_text(on, c, text, h * (0.42 if text.length() == 1 else 0.34), _fade(INK, alpha))


static func _shoulder(on: CanvasItem, c: Vector2, w: float, h: float, text: String, trigger: bool, down: float, alpha: float) -> void:
	var tall := h if trigger else h * 0.72
	var r := Rect2(c - Vector2(w, tall) * 0.5, Vector2(w, tall))
	var left := text.begins_with("L")
	var big := tall * (0.55 if trigger else 0.6)
	var small := tall * 0.18
	var corners := Vector4(big, small, small, small) if left else Vector4(small, big, small, small)
	if trigger:
		corners = Vector4(big, big * 0.7, small, small) if left else Vector4(big * 0.7, big, small, small)
	var lit := down > 0.5
	_box(on, r, corners, _fade(PAPER if lit else INK, alpha if lit else 0.94 * alpha), _fade(PAPER, alpha), maxf(h * 0.05, 1.5))
	_text(on, c + Vector2(0, tall * 0.04 if trigger else 0.0), text, h * 0.42, _fade(INK if lit else PAPER, alpha))


static func _dpad(on: CanvasItem, c: Vector2, h: float, button: int, alpha: float) -> void:
	var a := h * 0.17
	var b := h * 0.5
	var cross := PackedVector2Array([Vector2(-a, -b), Vector2(a, -b), Vector2(a, -a), Vector2(b, -a), Vector2(b, a), Vector2(a, a),
		Vector2(a, b), Vector2(-a, b), Vector2(-a, a), Vector2(-b, a), Vector2(-b, -a), Vector2(-a, -a), Vector2(-a, -b)])
	for i in cross.size():
		cross[i] += c
	on.draw_colored_polygon(cross, _fade(INK, 0.94 * alpha))
	on.draw_polyline(cross, _fade(PAPER, alpha), maxf(h * 0.05, 1.5), true)
	var way: Vector2 = {JOY_BUTTON_DPAD_UP: Vector2.UP, JOY_BUTTON_DPAD_DOWN: Vector2.DOWN, JOY_BUTTON_DPAD_LEFT: Vector2.LEFT, JOY_BUTTON_DPAD_RIGHT: Vector2.RIGHT}[button]
	var m := c + way * h * 0.32
	on.draw_rect(Rect2(m - Vector2.ONE * a * 0.62, Vector2.ONE * a * 1.24), _fade(HOT, alpha))


## W, A, S and D as they lie on the keyboard.
static func _arrows(on: CanvasItem, c: Vector2, h: float, alpha: float) -> void:
	var s := h * 0.54
	var step := s * 1.12
	for k in [["W", Vector2(0, -0.5)], ["A", Vector2(-1, 0.5)], ["S", Vector2(0, 0.5)], ["D", Vector2(1, 0.5)]]:
		_key(on, c + (k[1] as Vector2) * step, s, s, k[0], 0.0, alpha)


## The bar under a button that is held. `gone` is the moment of letting go.
static func _bar(on: CanvasItem, at: Vector2, w: float, h: float, full: float, gone: bool, alpha: float) -> void:
	var r := Rect2(at - Vector2(w * 0.5, h * 0.5), Vector2(w, h))
	on.draw_rect(r, _fade(INK, 0.6 * alpha))
	on.draw_rect(Rect2(r.position, Vector2(w * full, h)), _fade(HOT if gone or full < 1.0 else PAPER, alpha))
