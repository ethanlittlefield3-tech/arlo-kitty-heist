class_name MenuChallenges
extends MenuPage

const PLATES := 500.0            ## where the bronze one hangs, from a line's beginning
const APART := 118.0

func build() -> void:
	heading = "Challenges"
	top = 330.0
	var rows: Array[Dictionary] = (load("res://flow/challenges/challenge_list.gd") as GDScript).call(&"rows")
	for r in rows:
		var i := MenuChallengeItem.new(r)
		i.tall = 104.0 if rows.size() <= 6 else 90.0
		i.does = func() -> void: Menu.play(StringName("challenge/" + str(r.id)))
		add(i)
		for p in i.plates:
			p.show_behind_parent = true
			add_child(p)
	MenuWays.line(self)
	say("Back", Menu.back).size = 34

func shade() -> float:
	return 0.72

func _process(dt: float) -> void:
	super(dt)
	for i in items.size():
		if items[i] is MenuChallengeItem:
			(items[i] as MenuChallengeItem).hang(Vector2(X, _line_y(i)), _t - 0.12 - i * 0.05, dt)


## A challenge: its name, what to do, the three plates with what earns each, and the best result so far.
class MenuChallengeItem extends MenuItem:
	var row: Dictionary
	var marks: Array[String] = []
	var plates: Array[MenuMedal] = []
	var _struck := 0

	func _init(r: Dictionary) -> void:
		row = r
		text = r.title
		size = 40
		tall = 124.0
		var about := ChallengeList.find(r.id)
		for k in 3:
			marks.append(ChallengeList.text(about, about.marks[k]))
			plates.append(MenuMedal.new(k + 1, 33.0, r.medal > k))

	func hang(p: Vector2, t: float, dt: float) -> void:
		for k in 3:
			plates[k].lit = move_toward(plates[k].lit, 1.0, dt / 0.55) if lit > 0.5 else 0.0
			plates[k].put(p + Vector2(PLATES + APART * k, -14.0), t - k * 0.07)

	func draw(on: MenuPage, p: Vector2, a: float) -> void:
		var col := Look.STONE.lerp(Look.INK, lit)
		Look.write(on, text, p + Vector2(lit * 8.0, -4.0), size, Color(col, a), 0.0, true)
		Look.write(on, row.line, p + Vector2(lit * 8.0, 32.0), 24, Color(Look.STONE, a))
		if row.best != "":
			Look.write(on, "Best %s" % row.best, p + Vector2(lit * 8.0 + Look.width(text, size, true) + 24.0, -4.0), 26, Color(Look.INK, a))
		for k in 3:
			Look.write(on, marks[k], p + Vector2(PLATES + APART * k, 46.0), 22, Color(Look.INK if row.medal > k else Look.STONE, a), 0.5)
