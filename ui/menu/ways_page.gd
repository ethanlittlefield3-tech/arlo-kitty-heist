class_name MenuWays
extends MenuPage
## Every way there is to beat a robot: the ones this player ever did stand out, the others are there to be tried.

const SIZE := 25
const WIDE := 446.0                  ## a column
const ROW := 35.0
const FROM := 356.0

var rows: Array[Dictionary] = []     ## text, done
var _pegs: MenuPegs

## The line on another page that leads here, with how many are done.
static func line(on: MenuPage) -> MenuItem:
	return on.say("Ways to win", func() -> void:
		Sfx.ui(&"pick")
		Menu.go(func() -> MenuPage: return MenuWays.new()), "%d of %d" % [WaysBook.count(), Ways.WAYS.size()])

func build() -> void:
	heading = "Ways to win"
	for id: StringName in Ways.WAYS:
		rows.append({text = Ways.WAYS[id], done = WaysBook.has(id), new = WaysBook.fresh.has(id)})
	top = 996.0
	say("Back", Menu.back).size = 34
	if depth >= 0:                       # the holes are drilled into the wall, so there has to be one
		_pegs = MenuPegs.new(rows.size())
		_pegs.position = Vector2(X - 16.0, 182.0)
		_pegs.show_behind_parent = true
		add_child(_pegs)
		var fresh := WaysBook.fresh.size()
		for i in WaysBook.count():
			_pegs.drive(i, i >= WaysBook.count() - fresh, true)

func shade() -> float:
	return 1.15

func deep() -> float:
	return 0.88

func _heading_y() -> float:
	return 152.0

func _over_words() -> void:
	Look.write(self, "%d of %d" % [WaysBook.count(), rows.size()], Vector2(X + Look.width(heading, 64, true) + 34.0, _heading_y()), 40, Look.STONE, 0.0, true)
	var high := ceili(rows.size() / 2.0)
	for i in rows.size():
		var r := rows[i]
		var into := 1.0 - pow(1.0 - clampf((_t - 0.05 - (i % high) * 0.014) / 0.2, 0.0, 1.0), 3.0)
		var p := Vector2(X + (i / high) * WIDE - (1.0 - into) * 24.0, FROM + (i % high) * ROW)
		var col := Look.HOT if r.new else (Look.INK if r.done else Color(Look.STONE, 0.55))
		Look.write(self, r.text, p, SIZE, Color(col, col.a * into))
