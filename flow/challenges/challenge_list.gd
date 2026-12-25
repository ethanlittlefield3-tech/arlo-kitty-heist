class_name ChallengeList
## Every challenge, in the order the menu shows them: its words, its script and what earns which
## medal. `rows()` is all the menu needs.

## marks: bronze, silver, gold. less: a smaller score is better. unit: how a score is written.
const ROWS: Array[Dictionary] = [
	{id = &"swing", title = "Swing line", line = "Through every ring. Be fast.",
		script = "res://flow/challenges/swing_line.gd", unit = &"time", less = true, marks = [125.0, 70.0, 52.0]},
	{id = &"strike", title = "Strike", line = "Throw cars. Drop every barrel.",
		script = "res://flow/challenges/strike.gd", unit = &"time", less = true, marks = [120.0, 75.0, 45.0]},
	{id = &"give_back", title = "Give it back", line = "Catch barrels. Hit the signs.",
		script = "res://flow/challenges/give_back.gd", unit = &"count", less = false, marks = [8.0, 15.0, 24.0]},
	{id = &"never_land", title = "Never land", line = "Fly as far as you can.",
		script = "res://flow/challenges/never_land.gd", unit = &"metres", less = false, marks = [150.0, 400.0, 800.0]},
	{id = &"bring_down", title = "Bring it down", line = "One minute. Break the most.",
		script = "res://flow/challenges/bring_down.gd", unit = &"tonnes", less = false, marks = [400.0, 1500.0, 3000.0]},
	{id = &"off_rails", title = "Off the rails", line = "Derail the train. Be fast.",
		script = "res://flow/challenges/off_rails.gd", unit = &"time", less = true, marks = [85.0, 50.0, 20.0]},
	{id = &"hands_off", title = "Hands off", line = "Only the city may hurt it.",
		script = "res://flow/challenges/hands_off.gd", unit = &"time", less = true, marks = [150.0, 80.0, 40.0]},
]

const MEDALS: Array[String] = ["", "Bronze", "Silver", "Gold"]

## For the menu: id, title, line, best ("0:52.3" or ""), medal (0 none, 1 bronze, 2 silver,
## 3 gold), next ("Gold 0:45.0", "" once gold is won).
static func rows() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r in ROWS:
		var b := Bests.best(r.id)
		var m := medal(r, b)
		out.append({
			id = r.id, title = r.title, line = r.line, medal = m,
			best = "" if is_nan(b) else text(r, b),
			next = next_mark(r, m),
		})
	return out

static func find(id: StringName) -> Dictionary:
	for r in ROWS:
		if r.id == id:
			return r
	return {}

static func better(row: Dictionary, a: float, b: float) -> bool:
	return a < b if row.less else a > b

## 0 none, 1 bronze, 2 silver, 3 gold.
static func medal(row: Dictionary, score: float) -> int:
	if is_nan(score):
		return 0
	var m := 0
	for i in 3:
		var mark: float = row.marks[i]
		if score <= mark if row.less else score >= mark:
			m = i + 1
	return m

static func next_mark(row: Dictionary, m: int) -> String:
	return "" if m >= 3 else "%s %s" % [MEDALS[m + 1], text(row, row.marks[m])]

static func text(row: Dictionary, score: float) -> String:
	match row.unit:
		&"time": return clock(score)
		&"tonnes": return "%d t" % roundi(score)
		&"metres": return "%d m" % roundi(score)
	return str(roundi(score))

## 72.34 is "1:12.3".
static func clock(seconds: float) -> String:
	var tenths := int(floorf(seconds * 10.0 + 0.0001))
	return "%d:%02d.%d" % [tenths / 600, tenths / 10 % 60, tenths % 10]
