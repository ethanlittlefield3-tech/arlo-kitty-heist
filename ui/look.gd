class_name Look
## The colors, the type and the few numbers that the display and the menus share.
##
## Four colors, and each means one thing everywhere: INK is what there is to read, HOT is the exo's
## own orange (what the player has or has picked), WEAK is a robot's weak spot and nothing else,
## HURT is damage to the player and nothing else.

const INK := Color(0.957, 0.937, 0.894)
const SOOT := Color(0.090, 0.075, 0.062)
const HOT := Color(1.0, 0.478, 0.141)
const WEAK := Color(0.435, 0.953, 1.0)
const HURT := Color(1.0, 0.227, 0.165)
const STONE := Color(0.745, 0.703, 0.635)
const MEDAL: Array[Color] = [STONE, Color(0.86, 0.55, 0.33), Color(0.86, 0.90, 0.95), Color(1.0, 0.80, 0.30)]

const EDGE := 3.0               ## The dark edge round everything that lies over the picture.

static var _text: FontFile
static var _heavy: FontFile

## For words. Our own letters, cut from plate (ui/type/make_type.py draws them).
static func font() -> Font:
	if _text == null:
		_text = _type("res://ui/type/breach_text.ttf")
	return _text

## For the name of the game, what can be picked, numbers and what is shouted.
static func big() -> Font:
	if _heavy == null:
		_heavy = _type("res://ui/type/breach_heavy.ttf")
	return _heavy

## A letter ours do not have comes from the engine's font.
static func _type(path: String) -> FontFile:
	var f := load(path) as FontFile
	f.fallbacks = [ThemeDB.fallback_font]
	return f

static func label(size: int, col := INK, big_type := false) -> Label:
	var l := Label.new()
	l.add_theme_font_override(&"font", big() if big_type else font())
	l.add_theme_font_size_override(&"font_size", size)
	l.add_theme_color_override(&"font_color", col)
	l.add_theme_color_override(&"font_outline_color", Color(SOOT, 0.72))
	l.add_theme_constant_override(&"outline_size", 8 if size < 40 else 12)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func width(text: String, size: int, big_type := false) -> float:
	return (big() if big_type else font()).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x

## Words straight onto a canvas, with the dark edge. `at` is the left end of the base line;
## `side` 0 left, 0.5 centred, 1 right.
static func write(on: CanvasItem, text: String, at: Vector2, size: int, col := INK, side := 0.0, big_type := false) -> void:
	if text == "" or col.a < 0.01:
		return
	var f := big() if big_type else font()
	var p := at
	if side > 0.0:
		p.x -= f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x * side
	on.draw_string_outline(f, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 6, Color(SOOT, 0.72 * col.a))
	on.draw_string(f, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

## Goes toward `to` the same way at any frame rate; `speed` 10 is there in about a third of a second.
static func ease_to(from: float, to: float, speed: float, dt: float) -> float:
	return lerpf(from, to, 1.0 - exp(-speed * dt))

## Shown on every flash and shake of the display: the player can turn both down.
static func flashes() -> float:
	return clampf(float(Settings.get_value(&"flashes")), 0.0, 1.0)
