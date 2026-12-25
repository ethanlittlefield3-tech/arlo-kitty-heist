class_name MenuChallenges
extends MenuPage

func build() -> void:
	heading = "Challenges"
	top = 330.0
	for r: Dictionary in (load("res://flow/challenges/challenge_list.gd") as GDScript).call(&"rows"):
		var i := MenuChallengeItem.new(r)
		i.does = func() -> void: Menu.play(StringName("challenge/" + str(r.id)))
		add(i)
	say("Back", Menu.back).size = 34

func shade() -> float:
	return 0.72


class MenuChallengeItem extends MenuItem:
	var row: Dictionary

	func _init(r: Dictionary) -> void:
		row = r
		text = r.title
		size = 40
		tall = 104.0

	func draw(on: MenuPage, p: Vector2, a: float) -> void:
		var col := Look.STONE.lerp(Look.INK, lit)
		Look.write(on, text, p + Vector2(lit * 8.0, -4.0), size, Color(col, a), 0.0, true)
		Look.write(on, row.line, p + Vector2(lit * 8.0, 32.0), 24, Color(Look.STONE, a))
		var ink := Ink.new()
		var o := p + Vector2(470.0, 0.0)
		ink.disc(o, 22.0, Color(Look.MEDAL[row.medal], a) if row.medal > 0 else Color(Look.SOOT, 0.7 * a), 2.0, 8)
		ink.put(on)
		Look.write(on, row.best if row.best != "" else "No result yet", o + Vector2(44.0, -2.0 if row.next != "" else 10.0), 30, Color(col, a), 0.0, true)
		Look.write(on, row.next, o + Vector2(44.0, 30.0), 22, Color(Look.STONE, a))
