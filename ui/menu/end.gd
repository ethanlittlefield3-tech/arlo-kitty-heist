class_name MenuEnd
extends MenuPage
## The end card: what was done, and above all in how many ways.

var won := false
var n := {}
var _title := ""

func _init(has_won: bool, numbers: Dictionary) -> void:
	super()
	won = has_won
	n = numbers

func build() -> void:
	_title = str(n.get("title", "")) if n.has("challenge") else ("The block is yours" if won else "Not this time")
	top = 700.0
	say("Again", Menu.again)
	if n.has("challenge"):
		say("Other challenges", func() -> void:
			Sfx.ui(&"pick")
			Menu.go(func() -> MenuPage: return MenuChallenges.new()))
	else:
		say("Free play", func() -> void: Menu.play(&"free"))
	say("Leave to title", Menu.leave_to_title)

func shade() -> float:
	return 0.85

static func clock(seconds: float) -> String:
	return "%d:%02d" % [int(seconds) / 60, int(seconds) % 60]

func _over_words() -> void:
	var y := 250.0
	Look.write(self, _title, Vector2(X, y), 88, Look.INK, 0.0, true)
	y += 66.0
	if n.has("challenge"):
		Look.write(self, str(n.get("score", "")), Vector2(X, y + 50.0), 96, Look.MEDAL[int(n.get("medal", 0))] if int(n.get("medal", 0)) > 0 else Look.INK, 0.0, true)
		var best := "New best" if n.get("new_best", false) else ("Best %s" % n.best if str(n.get("best", "")) != "" else "")
		Look.write(self, best, Vector2(X, y + 100.0), 30, Look.HOT if n.get("new_best", false) else Look.STONE)
		Look.write(self, str(n.get("next", "")), Vector2(X, y + 140.0), 26, Look.STONE)
	else:
		var cols := [[clock(float(n.get("seconds", 0.0))), "time"], [str(n.get("robots", 0)), "robots"], [str(n.get("deaths", 0)), "falls"]]
		var cx := X
		for i in cols.size():
			Look.write(self, cols[i][0], Vector2(cx, y + 44.0), 60, Look.INK, 0.0, true)
			Look.write(self, cols[i][1], Vector2(cx, y + 78.0), 24, Look.STONE)
			cx += maxf(Look.width(cols[i][0], 60, true), 90.0) + 64.0
	var lines: Array = n.get("lines", [])
	for i in mini(lines.size(), 6):
		Look.write(self, str(lines[i][0]), Vector2(X, y + 190.0 + i * 34.0), 24, Look.STONE)
		Look.write(self, str(lines[i][1]), Vector2(X + 260.0, y + 190.0 + i * 34.0), 24, Look.INK)
	var ways: Array = n.get("ways", [])
	if int(n.get("ways_all", 0)) > 0:
		var x := maxf(size.x * 0.5, X + 700.0)
		Look.write(self, "%d of %d ways" % [ways.size(), n.ways_all], Vector2(x, 250.0), 48, Look.INK, 0.0, true)
		for i in mini(ways.size(), 14):
			var into := clampf((_t - 0.4 - i * 0.09) / 0.16, 0.0, 1.0)
			Look.write(self, str(ways[i]), Vector2(x + (1.0 - into) * 30.0, 306.0 + i * 38.0), 28, Color(Look.INK, into))
