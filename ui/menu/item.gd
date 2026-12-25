class_name MenuItem
extends RefCounted
## One line of a menu page: words that do something. The kinds below also hold a value.

var text := ""
var note := ""                   ## small words after it
var does := Callable()
var lit := 0.0                   ## 0 to 1: it is the picked one
var size := 44
var tall := 66.0
var off := false                 ## shown, but nothing to pick

func can_pick() -> bool:
	return not off

func high() -> float:
	return tall

func press(_page: MenuPage) -> void:
	if does.is_valid():
		does.call()

func turn(_by: int, _page: MenuPage) -> void:
	pass

func click(_x: float, page: MenuPage) -> void:
	press(page)

func drag(_x: float, _page: MenuPage) -> void:
	pass

func draw(on: MenuPage, p: Vector2, a: float) -> void:
	var col := Look.STONE.lerp(Look.INK, lit)
	Look.write(on, text, p + Vector2(lit * 8.0, size * 0.34), size, Color(col, a * (0.45 if off else 1.0)), 0.0, true)
	if note != "":
		var x := Look.width(text, size, true) + 26.0 + lit * 8.0
		Look.write(on, note, p + Vector2(x, size * 0.34), 26, Color(Look.STONE, a))


## Words that only stand there: the name of a group.
class Head extends MenuItem:
	func _init(t: String) -> void:
		text = t
		size = 26
		tall = 58.0
		off = true

	func draw(on: MenuPage, p: Vector2, a: float) -> void:
		Look.write(on, text, p + Vector2(0, 20.0), size, Color(Look.HOT, a), 0.0, true)


## A setting that slides.
class Slide extends MenuItem:
	const WIDE := 300.0
	const VALUE_X := 400.0
	var name: StringName
	var from := 0.0
	var to := 1.0
	var step := 0.05
	var written := Callable()        ## value -> words
	var shown := Callable()          ## lets the player feel the new value at once

	func _init(t: String, setting: StringName, a: float, b: float, s: float, words := Callable()) -> void:
		text = t
		name = setting
		from = a
		to = b
		step = s
		written = words
		size = 30
		tall = 50.0

	func value() -> float:
		return float(Settings.get_value(name))

	func turn(by: int, _page: MenuPage) -> void:
		var v := clampf(snappedf(value() + step * by, step), from, to)
		if not is_equal_approx(v, value()):
			_choose(v)
			Sfx.ui(&"move")

	func _choose(v: float) -> void:
		if is_equal_approx(v, value()):
			return
		Settings.set_value(name, v)
		if shown.is_valid():
			shown.call()

	func press(_page: MenuPage) -> void:
		if shown.is_valid():
			shown.call()

	func click(x: float, page: MenuPage) -> void:
		drag(x, page)

	func drag(x: float, _page: MenuPage) -> void:
		var u := (x - MenuPage.X - VALUE_X) / WIDE
		if u > -0.12 and u < 1.12:
			_choose(clampf(snappedf(lerpf(from, to, clampf(u, 0.0, 1.0)), step), from, to))

	func draw(on: MenuPage, p: Vector2, a: float) -> void:
		super(on, p, a)
		var u := inverse_lerp(from, to, value())
		var o := p + Vector2(VALUE_X, 0)
		var ink := Ink.new()
		ink.box(Rect2(o + Vector2(0, -5), Vector2(WIDE, 10)), 4.0, Color(Look.SOOT, 0.8 * a))
		ink.box(Rect2(o + Vector2(0, -5), Vector2(maxf(WIDE * u, 8.0), 10)), 4.0, Color(Look.STONE.lerp(Look.HOT, lit), a))
		ink.box(Rect2(o + Vector2(WIDE * u - 7.0, -14), Vector2(14, 28)), 4.0, Color(Look.INK, a), 2.0)
		ink.put(on)
		var w: String = written.call(value()) if written.is_valid() else "%d %%" % roundi(u * 100.0)
		Look.write(on, w, o + Vector2(WIDE + 30.0, 9.0), 26, Color(Look.STONE.lerp(Look.INK, lit), a))


## A setting with a few answers, one after the other.
class Choice extends MenuItem:
	const VALUE_X := 400.0
	var name: StringName
	var values: Array
	var words: Array
	var titled := Callable()        ## says the answer itself, when it is more than the word

	func _init(t: String, setting: StringName, v: Array, w: Array) -> void:
		text = t
		name = setting
		values = v
		words = w
		size = 30
		tall = 50.0

	func at() -> int:
		return maxi(values.find(Settings.get_value(name)), 0)

	func turn(by: int, _page: MenuPage) -> void:
		Settings.set_value(name, values[posmod(at() + by, values.size())])
		Sfx.ui(&"move")

	func press(page: MenuPage) -> void:
		turn(1, page)

	func draw(on: MenuPage, p: Vector2, a: float) -> void:
		super(on, p, a)
		var w := str(titled.call()) if titled.is_valid() else str(words[at()])
		var o := p + Vector2(VALUE_X, 0)
		Look.write(on, w, o + Vector2(30.0, 10.0), 28, Color(Look.STONE.lerp(Look.INK, lit), a), 0.0, true)
		if lit > 0.05:
			var ink := Ink.new()
			ink.wedge(o + Vector2(2.0 - lit * 4.0, 0), Vector2.LEFT, 13.0, 20.0, Color(Look.HOT, a * lit), 2.0)
			ink.wedge(o + Vector2(58.0 + Look.width(w, 28, true) + lit * 4.0, 0), Vector2.RIGHT, 13.0, 20.0, Color(Look.HOT, a * lit), 2.0)
			ink.put(on)
