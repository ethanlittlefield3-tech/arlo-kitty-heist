extends TestCase
## The title's wall: it hides the block while that is built, carries the menu, and gives way when there is
## something to play. It is stepped by hand here, 60 times a second, so it is the same on every machine.

const DT := 1.0 / 60.0

var wall: MenuWall
var heard: Array[String] = []

func run() -> void:
	wall = MenuWall.new()
	add_child(wall)
	for n: String in ["landed", "split", "gave_way"]:
		wall.connect(n, func() -> void: heard.append(n))
	check(not wall.up and not wall.visible, "Nothing stands in the way until somebody asks for the wall")

	wall.stand()
	wall.set_process(false)
	_run(1.0)
	check(wall.up and wall._cut == 0.0, "It stands there whole")
	wall.saw_to(0.3)
	_run(3.0)
	near(wall._cut, 0.3, 0.001, "The saw goes as far as the building is done")
	wall.saw_to(0.2)
	_run(1.0)
	near(wall._cut, 0.3, 0.001, "And never back")
	check(not wall.through(), "Nothing falls out before the saw is through")
	wall.open()
	_run(4.0)
	check(wall.through() and wall._fallen[0] > 1.0 and wall._fallen[5] > 1.0, "The title lets the letters fall")
	check(wall._fallen[0] > wall._fallen[5], "One after the other, the B first")

	var home := wall.to_screen(Vector2(200, 200 + MenuWall.DESIGN.y))
	wall.walk(1)
	_run(1.5)
	near(wall.to_screen(Vector2(200, 200 + MenuWall.DESIGN.y)).y, home.y - MenuWall.DESIGN.y * wall._scale(), 30.0, "A page further down comes up into the picture")
	wall.walk(0)
	_run(1.5)

	wall.ram(Vector2(80, 640))
	check(not wall.going(), "A blow alone does not bring it down")
	_run(0.4)
	check(heard == ["split"], "The cracks run through first")
	wall.give()
	for i in 20:
		wall._process(0.2)                 # the game behind it stutters
	check(wall._burst < 0.0 or wall._giving > MenuWall.PATIENCE, "It waits while the game behind it stutters")
	_run(3.0)
	check(heard == ["split", "gave_way"] and not wall.up and not wall.visible, "Then it breaks and is gone")
	heard.clear()

	wall.come_down()
	wall.set_process(false)
	check(wall.up and wall.coming() and wall._wall.position.y < -wall._wall.size.y, "It comes back from above")
	_run(0.5)
	check(heard == ["landed"] and wall._wall.position.y == 0.0, "And hides the picture before the block is built again")
	wall.give()
	_run(4.0)
	check(heard == ["landed", "split", "gave_way"], "Told to give way without a blow, it cracks and breaks by itself")
	heard.clear()

	wall.come_down(MenuWall.END)
	wall.set_process(false)
	_run(0.5)
	check(heard == ["landed"] and wall.through(), "At the end it comes down as the wall one left: the letters are out of it")
	var card := Vector2(200, 200 + MenuWall.DESIGN.y)
	near(wall.to_screen(card).y, home.y - MenuWall.DESIGN.y * wall._scale(), 40.0, "One looks at the end card at once, not at the title")
	check(_gap() == 1.0, "And beside the card half of the wall is gone, so the block stays in view")
	heard.clear()
	wall.go_up()
	_run(0.1)
	check(heard.is_empty(), "From there it goes back up to the name")
	_run(0.7)
	check(heard == ["landed"] and wall._cut == 0.0 and not wall.through(), "Where nothing is cut out yet, so nobody sees the block being built")
	check(_gap() < 0.0, "And the gap is closed")
	_run(0.6)
	check(heard == ["landed"], "It says so once")
	wall.saw_to(0.3)
	_run(1.0)
	near(wall._cut, 0.3, 0.001, "The saw begins again")
	heard.clear()

	wall.stand()
	wall.set_process(false)
	wall.give()
	for i in 200:
		wall._process(0.2)
	check("gave_way" in heard, "It never stays for good, however slow the machine")

	for size: Vector2 in [Vector2(1920, 1080), Vector2(2520, 1080), Vector2(1920, 1440)]:
		var all := WallPieces.arrays(size, size * Vector2(0.05, 0.6))
		var v: PackedVector2Array = all[Mesh.ARRAY_VERTEX]
		var area := 0.0
		var full := size + Vector2.ONE * size.y * 0.04
		for i in range(0, v.size(), 3):
			area += absf((v[i + 1] - v[i]).cross(v[i + 2] - v[i])) * 0.5
		near(area / (full.x * full.y), 1.0, 0.02, "The pieces fill a picture of %d by %d, without holes" % [size.x, size.y])

func _gap() -> float:
	return wall._mat.get_shader_parameter(&"gap_at")

func _run(seconds: float) -> void:
	for i in int(ceil(seconds / DT)):
		wall._process(DT)
