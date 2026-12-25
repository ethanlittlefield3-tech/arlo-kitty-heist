class_name MenuEnd
extends MenuPage
## The end card, written on the title's wall beside the hole one looks through at what is left of the block: what
## was done, and above all in how many ways. Each way is a rail spike that is driven into the wall. A challenge
## has its result there, and its medal.

const NAMES := 14                    ## no more names than this; the page of ways has the rest
const COLUMN := 446.0
const FIRST := 0.55                  ## seconds until the first spike goes in

var won := false
var n := {}
var driven := 0                      ## how many spikes are in already
var medal: MenuMedal
var _title := ""
var _ways: Array[StringName] = []
var _all := 0
var _pegs: MenuPegs
var _struck := false

func _init(has_won: bool, numbers: Dictionary) -> void:
	super()
	won = has_won
	n = numbers
	_title = str(n.get("title", "")) if n.has("challenge") else ("The block is yours" if won else "Not this time")
	_all = int(n.get("ways_all", 0))
	for title: String in n.get("ways", []):
		var id: Variant = Ways.WAYS.find_key(title)
		if id != null:
			_ways.append(id)
	if _ways.size() > NAMES:             # not every name has room: then the new ones come first
		_ways = _ways.filter(is_fresh) + _ways.filter(func(w: StringName) -> bool: return not is_fresh(w))

func build() -> void:
	top = 786.0 if _all > 0 or n.has("challenge") else 420.0
	say("Again", Menu.again)
	if n.has("challenge"):
		say("Other challenges", func() -> void:
			Sfx.ui(&"pick")
			Menu.go(func() -> MenuPage: return MenuChallenges.new()))
	else:
		say("Free play", func() -> void: Menu.play(&"free"))
	if _all > 0:
		MenuWays.line(self)
	say("Leave to title", Menu.leave_to_title)
	for i in items:
		i.tall = 63.0
	if _all > 0:
		_pegs = MenuPegs.new(_all)
		_pegs.position = Vector2(X - 16.0, 392.0)
		_pegs.show_behind_parent = true
		add_child(_pegs)
	if n.has("challenge"):
		var grade := int(n.get("medal", 0))
		var plate := MenuMedal.new(maxi(grade, 1), 118.0, grade > 0)
		plate.show_behind_parent = true
		add_child(plate)
		_plate = plate
		if grade > 0:
			medal = plate

var _plate: MenuMedal

func shade() -> float:
	return 0.85

## Seconds after the card came until spike `i` is driven in: the first ones one by one, then faster and faster.
static func beat(i: int) -> float:
	var t := FIRST
	for j in i:
		t += maxf(0.05, 0.16 * pow(0.93, j))
	return t

static func is_fresh(way: StringName) -> bool:
	return WaysBook.fresh.has(way)

## Had nobody done the `i`th way of this game before?
func is_new(i: int) -> bool:
	return i < _ways.size() and is_fresh(_ways[i])

static func clock(seconds: float) -> String:
	return "%d:%02d" % [int(seconds) / 60, int(seconds) % 60]

func _process(dt: float) -> void:
	super(dt)
	if _gone:
		return
	while driven < _ways.size() and _t >= beat(driven):
		if _pegs:
			_pegs.drive(driven, is_new(driven))
		Menu.wall.knock(0.30 if is_new(driven) else 0.20)
		Sfx.play(&"spike_set", null, -3.0 if is_new(driven) else -7.0, 0.94 + 0.02 * mini(driven, 12))
		driven += 1
	if _plate:
		_plate.put(Vector2(X + 124.0, 398.0), _t - FIRST if medal else 9.0)
		if medal and not _struck and _t >= FIRST + 0.09:
			_struck = true
			Menu.wall.knock(0.75)
			jolt(0.6)
			Sfx.play(&"wall_crack", null, -2.0, 1.15)

func _over_words() -> void:
	Look.write(self, _title, Vector2(X, 172.0), 88, Look.INK, 0.0, true)
	if n.has("challenge"):
		_write_result()
	else:
		var cols := [[clock(float(n.get("seconds", 0.0))), "time"], [str(n.get("robots", 0)), "robots"], [str(n.get("deaths", 0)), "falls"]]
		var x := X
		for c: Array in cols:
			Look.write(self, c[0], Vector2(x, 264.0), 60, Look.INK, 0.0, true)
			Look.write(self, c[1], Vector2(x, 296.0), 24, Look.STONE)
			x += maxf(Look.width(c[0], 60, true), 90.0) + 64.0
	var lines: Array = n.get("lines", [])
	for i in mini(lines.size(), 5):
		var p := Vector2(X + (560.0 if _all > 0 else 0.0), (204.0 if _all > 0 else 594.0) + i * 36.0)
		Look.write(self, str(lines[i][0]), p, 26, Look.STONE)
		Look.write(self, str(lines[i][1]), p + Vector2(250.0, 0.0), 26, Look.INK)
	if _all > 0:
		_write_ways()

func _write_result() -> void:
	var x := X + 292.0
	Look.write(self, str(n.get("score", "")), Vector2(x, 402.0), 118, Look.INK, 0.0, true)
	var is_best: bool = n.get("new_best", false)
	var best := "New best" if is_best else ("Best %s" % n.best if str(n.get("best", "")) != "" else "")
	Look.write(self, best, Vector2(x + 4.0, 452.0), 32, Look.HOT if is_best else Look.STONE)
	Look.write(self, str(n.get("next", "")), Vector2(x + 4.0, 452.0 if best == "" else 492.0), 28, Look.STONE)

func _write_ways() -> void:
	var head := "%d of %d ways" % [driven, _all]
	Look.write(self, head, Vector2(X, 376.0), 44, Look.INK, 0.0, true)
	var fresh := 0
	for i in driven:
		fresh += int(is_new(i))
	if fresh > 0:
		Look.write(self, "%d new" % fresh, Vector2(X + Look.width(head, 44, true) + 30.0, 376.0), 32, Look.HOT)
	var more := _ways.size() - NAMES
	var rows := ceili(NAMES / 2.0)
	for i in mini(driven, NAMES):
		var into := 1.0 - pow(1.0 - clampf((_t - beat(i)) / 0.18, 0.0, 1.0), 3.0)
		var words: String = Ways.WAYS[_ways[i]]
		if more > 0 and i == NAMES - 1:
			words = "and %d more" % (more + 1)
		var p := Vector2(X + (i / rows) * COLUMN + (1.0 - into) * 16.0, 552.0 + (i % rows) * 33.0)
		Look.write(self, words, p, 25, Color(Look.HOT if is_new(i) and not words.begins_with("and ") else Look.INK, into))
