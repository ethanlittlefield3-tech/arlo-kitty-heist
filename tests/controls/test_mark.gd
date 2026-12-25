extends HandsCase
## The mark at the crosshair: what it shows, and when it stops explaining.

var mark: AimMark

func run() -> void:
	await _signs()
	await _dashes()
	await _learns()
	Controls.pad = false

func begin() -> void:
	await start()
	if is_instance_valid(mark):
		mark.free()
	mark = AimMark.new()
	mark.book = "user://test_hands.cfg"
	add_child(mark)
	mark.forget()
	await ticks(20)

func _signs() -> void:
	await begin()
	exo.eye.pitch = 0.5
	await ticks(20)
	check(mark.shows(&"go") == 0.0 and mark.shows(&"bring") == 0.0 and mark.shows(Hands.HIT) == 0.0, "nothing but sky: only the point")
	box(Vector3(0, 14, -20), Vector3(20, 28, 1))
	await ticks(20)
	check(mark.shows(&"go") > 0.9, "a wall in reach of the hook: the ring says that it gets you there")
	check(mark.button_for() == &"go", "with the hook's button beside it")
	exo.eye.pitch = 0.0
	var c := crate(Vector3(0, 1.0, -9.0), 900.0, 1.6)
	await ticks(30)
	aim_at(c.global_position)
	await ticks(20)
	check(mark.shows(&"bring") > 0.9 and mark.shows(&"go") == 0.0, "a loose thing: corners round it say that it can come to you")
	down(&"grapple")
	await ticks(80)
	check(mark.shows(Hands.THROW) > 0.9, "it hangs on the hook: the arrow says that it will fly")
	check(mark.button_for() == Hands.THROW, "with the right hand's button beside it")
	await press(&"pile")
	up(&"grapple")
	await ticks(40)
	var t := target(Vector3(0, 1.6, -3.4))
	exo.eye.pitch = 0.0
	await ticks(20)
	check(mark.shows(Hands.HIT) > 0.9, "a robot in reach: the wedge says that a blow lands")
	exo.global_position.z += 6.0
	await ticks(20)
	check(mark.shows(&"ram") > 0.9 and mark.shows(Hands.HIT) == 0.0, "further away: a hollow wedge, only a ram gets there")
	exo.global_position.z -= 6.0
	exo.eye.yaw = PI * 0.5
	box(Vector3(-9.0, 5, 0), Vector3(1, 10, 20))
	await ticks(20)
	check(mark.shows(&"ram") == 0.0, "a wall that far away: no wedge, or it would always be there")
	exo.eye.yaw = 0.0
	await ticks(20)
	with_moves()
	moves.offers[&"right"] = {what = Hands.FINISH, body = t, at = t.global_position, name = "Bulwark"}
	await ticks(20)
	check(mark.shows(Hands.FINISH) > 0.9 and mark.shows(Hands.HIT) == 0.0 and mark.button_for() == Hands.FINISH, "a robot at its end: the sign to finish it, and nothing else")

	await begin()
	c = crate(Vector3(0, 1.0, -4.0), 900.0, 1.6)
	await ticks(20)
	with_moves()
	moves.offers[&"left"] = {what = Hands.TEAR, body = c, at = c.global_position, name = "Door"}
	aim_at(c.global_position)
	await ticks(20)
	check(mark.shows(Hands.TEAR) > 0.9 and mark.shows(&"bring") == 0.0, "a door that comes off: a claw on it, and no corners round the car as well")
	check(mark.button_for() == Hands.TEAR, "with the left hand's button beside it")

## Three dashes: how many are left is told where the eye is, and only when it matters.
func _dashes() -> void:
	await begin()
	check(mark.dashes() == 0.0, "nobody has dashed: no lights under the point")
	exo.global_position.y = 60.0
	exo.eye.pitch = 0.0
	await ticks(2)
	await press(&"thrust", 2)
	await ticks(6)
	check(mark.dashes() > 0.9 and is_equal_approx(exo.charges, 2.0), "a dash: three lights show under the point, and one of them is out")
	await ticks(75)
	check(mark.dashes() == 0.0, "a second later they are gone again")
	for i in 2:
		await press(&"thrust", 2)
		await ticks(24)
	await ticks(75)
	check(mark.dashes() == 0.0 and exo.charges < 1.0 and mark.no_dash() == 0.0, "all three are used, up in the air")
	await press(&"thrust", 2)
	await ticks(3)
	check(mark.dashes() > 0.9 and mark.no_dash() > 0.4, "a press with none left: the lights show, all out, and shake")
	await ticks(75)
	check(mark.dashes() == 0.0, "and go again")

func _learns() -> void:
	await begin()
	target(Vector3(0, 1.6, -3.4))
	exo.eye.pitch = 0.0
	await ticks(30)
	check(mark.button_for() == Hands.HIT, "a new player sees which button hits")
	for i in 3:
		await press(&"pile", 3)
		await ticks(35)
	check(mark.knows(Hands.HIT) and mark.button_for() != Hands.HIT, "three hits later the button is gone")
	check(mark.shows(Hands.HIT) > 0.9, "the sign stays")
	var again := AimMark.new()
	again.book = mark.book
	add_child(again)
	check(again.knows(Hands.HIT), "and it is still known the next time the game starts")
	again.free()
	mark.quiet = true
	check(mark.button_for() == &"", "while a prompt is up, no second button is shown")
	mark.forget()
	mark.free()
