class_name MenuPanel
extends MenuPage
## Free play: put a robot in, take the harm away, build the block again.

const ROBOTS: Array[StringName] = [&"bulwark", &"paver", &"hive_truck", &"landlord", &"kites", &"balloonist", &"hornet", &"magpie"]

const COLUMN := 500.0            ## from one column to the next
const LOW := 1010.0              ## no line goes below this

static var _no_harm := false
var groups: Array
var _col := PackedInt32Array()   ## line -> its column

func _init(some: Array) -> void:
	super()
	groups = some

func build() -> void:
	heading = "Free play"
	top = 236.0
	if groups.is_empty():
		for r in ROBOTS:
			_small(String(r).capitalize(), func() -> void:
				Sfx.ui(&"pick")
				Menu.spawn.emit(r))
		var i := _small("", Callable())
		i.does = func() -> void:
			_no_harm = not _no_harm
			i.text = "Nothing hurts: on" if _no_harm else "Nothing hurts: off"
			Sfx.ui(&"pick")
			Menu.no_harm.emit(_no_harm)
		i.text = "Nothing hurts: on" if _no_harm else "Nothing hurts: off"
		_small("Build the block again", func() -> void:
			Menu.close()
			Menu.reset_block.emit())
	for g: Dictionary in groups:
		add(MenuItem.Head.new(g.title))
		for it: Dictionary in g.items:
			var i := _small(it.title, Callable())
			if it.get("kind", &"button") == &"switch":
				i.set_meta(&"on", bool(it.get("on", false)))
				i.note = "on" if it.get("on", false) else "off"
				i.does = func() -> void:
					var on: bool = not i.get_meta(&"on")
					i.set_meta(&"on", on)
					it.on = on
					i.note = "on" if on else "off"
					Sfx.ui(&"pick")
					Menu.pick.emit(it.id, on)
			else:
				i.does = func() -> void:
					Sfx.ui(&"pick")
					Menu.pick.emit(it.id, true)
	_small("Back to it", Menu.back)
	_lay_out()

## A group that would reach below the picture begins a new column.
func _lay_out() -> void:
	_col.clear()
	reach = COLUMN - 90.0
	var col := 0
	var y := top
	var i := 0
	while i < items.size():
		var n := i + 1
		var high := items[i].high()
		while n < items.size() and not items[n] is MenuItem.Head:
			high += items[n].high()
			n += 1
		if y + high > LOW and y > top:
			col += 1
			y = top
		for j in range(i, n):
			_col.append(col)
		y += high
		i = n

## Dark enough behind the last column to read it.
func shade() -> float:
	return 0.52 + 0.24 * (_col[-1] if not _col.is_empty() else 0)

func _line_x(i: int) -> float:
	return X + (_col[i] if i < _col.size() else 0) * COLUMN

func _line_y(i: int) -> float:
	var y := top
	for j in mini(i, _col.size()):
		if _col[j] == _col[i]:
			y += items[j].high()
	return y + items[i].high() * 0.5

## Left and right go to the line beside this one.
func turn(by: int) -> void:
	var to := -1
	for i in items.size():
		if _col[i] == _col[at] + by and items[i].can_pick() and (to < 0 or absf(_line_y(i) - _line_y(at)) < absf(_line_y(to) - _line_y(at))):
			to = i
	if to >= 0:
		at = to
		Sfx.ui(&"move")

func _small(t: String, does: Callable) -> MenuItem:
	var i := say(t, does)
	i.size = 32
	i.tall = 50.0
	return i
