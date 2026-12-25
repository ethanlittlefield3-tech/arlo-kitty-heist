extends HandsCase
## Two hands, two buttons: what a press does is decided by what you look at and what you hold.

func run() -> void:
	await _guard()
	await _throw_from_hand()
	await _hook_and_throw()
	await _tear()
	await _full_hand()
	await _finish()
	await _press_once()

func _guard() -> void:
	await start()
	down(&"guard")
	await ticks(2)
	check(exo.plate.up, "guard held: the plate is up at once")
	check(exo.belt.palm.on, "and the palm behind it is open, with the same button")
	check(exo.hands.left == Hands.GUARD, "the left hand guards")
	up(&"guard")
	await ticks(2)
	check(not exo.plate.up and not exo.belt.palm.on, "guard let go: the plate is down and the palm closed")
	check(exo.hands.left == &"", "the left hand is free")

	var t := target(Vector3(0, 1.5, -3.2))
	await ticks(4)
	await press(&"pile")
	await ticks(20)
	check(t.of(Hit.PILE).size() == 1, "hands empty, left click hits (%d)" % t.of(Hit.PILE).size())

func _throw_from_hand() -> void:
	await start()
	var a := crate(Vector3(0.6, 0.5, -6.0), 200.0)
	var b := crate(Vector3(-0.6, 0.5, -6.0), 200.0)
	await ticks(10)
	aim_at(Vector3(0, 0.6, -6.0))
	down(&"guard")
	await ticks(70)
	check(exo.belt.palm.held.size() == 2, "guard held: what lies loose where you look comes into the hand (%d)" % exo.belt.palm.held.size())
	exo.eye.pitch = 0.05
	await press(&"pile")
	await ticks(6)
	check(exo.belt.palm.held.size() == 1, "left click throws one piece")
	check(exo.pile.state == PileDriver.State.READY, "and does not strike with the same press")
	var fast := maxf(a.linear_velocity.length(), b.linear_velocity.length())
	check(fast > 25.0, "it leaves fast (%.0f m/s)" % fast)
	await ticks(20)
	up(&"guard")
	await ticks(12)
	check(exo.belt.palm.held.is_empty(), "guard let go: the rest flies too")
	check(a.global_position.z < -12.0 and b.global_position.z < -12.0, "both flew where you look (%.0f and %.0f m)" % [-a.global_position.z, -b.global_position.z])

	# Holding the button goes on throwing.
	await start()
	for i in 3:
		crate(Vector3(-1.0 + i, 0.5, -6.0), 150.0, 0.6)
	await ticks(10)
	aim_at(Vector3(0, 0.6, -6.0))
	down(&"guard")
	await ticks(90)
	var had: int = exo.belt.palm.held.size()
	exo.eye.pitch = 0.05
	down(&"pile")
	await ticks(75)
	check(had == 3 and exo.belt.palm.held.is_empty(), "left click held: piece after piece, until the hand is empty (%d, then %d)" % [had, exo.belt.palm.held.size()])
	check(exo.pile.state == PileDriver.State.READY, "then it is still the same press: no blow follows")
	up(&"pile")
	up(&"guard")
	await ticks(20)

func _hook_and_throw() -> void:
	await start()
	var car := crate(Vector3(0, 0.9, -18.0), 1400.0, 1.8)
	await ticks(10)
	aim_at(car.global_position)
	down(&"grapple")
	await ticks(80)
	check(exo.belt.haul.is_active(), "the hook brings a car")
	exo.eye.pitch = 0.06
	await ticks(20)
	await press(&"pile", 4)
	await ticks(2)
	check(not exo.belt.haul.is_active(), "a tap throws it, with the hook's button still held")
	check(car.linear_velocity.length() > 20.0, "at once, without a round first (%.0f m/s)" % car.linear_velocity.length())
	check(exo.pile.state == PileDriver.State.READY, "and the pile stays quiet")
	await ticks(30)
	check(exo.grapple.state == ExoGrapple.State.READY, "the hook is back in the arm")
	check(not exo.belt.haul.is_active(), "and does not fire again by itself")
	up(&"grapple")

	# Hold: it winds up; let go: it flies.
	await start()
	car = crate(Vector3(0, 0.9, -15.0), 1400.0, 1.8)
	await ticks(10)
	aim_at(car.global_position)
	down(&"grapple")
	await ticks(70)
	exo.eye.pitch = 0.04
	down(&"pile")
	await ticks(80)
	check(exo.belt.haul.speed > 15.0, "left click held: it goes round, faster and faster (%.0f m/s)" % exo.belt.haul.speed)
	up(&"pile")
	var far := 0.0
	for i in 170:
		await ticks(1)
		far = maxf(far, -car.global_position.z)
	check(far > 25.0, "let go: it flies down the street (%.0f m)" % far)
	up(&"grapple")

	# Hook and click in one go: it is thrown the moment it arrives.
	await start()
	car = crate(Vector3(0, 0.9, -30.0), 1000.0, 1.6)
	await ticks(10)
	aim_at(car.global_position)
	down(&"grapple")
	await ticks(1)
	await press(&"pile", 4)
	check(exo.pile.state == PileDriver.State.READY, "a click while the hook flies to a car is meant for the car")
	exo.eye.pitch = 0.05
	var most := 0.0
	for i in 160:
		await ticks(1)
		if not exo.belt.haul.is_active():
			most = maxf(most, -car.linear_velocity.z)
	check(most > 20.0, "it is thrown as soon as it is there (%.0f m/s)" % most)
	up(&"grapple")
	await ticks(10)

func _tear() -> void:
	await start()
	with_moves()
	var arm := crate(Vector3(2.0, 0.5, -3.0), 120.0, 0.5)
	moves.offers[&"left"] = {what = Hands.TEAR, body = arm, at = arm.global_position, name = "Arm"}
	await ticks(6)
	check(exo.hands.mark.left == Hands.TEAR, "the mark at the crosshair says that a part can be torn off")
	down(&"guard")
	await ticks(2)
	check(moves.went.size() == 1 and exo.hands.left == Hands.TEAR, "guard on a part that can come off tears it off")
	check(not exo.plate.up and not exo.belt.palm.on, "plate and palm keep out of it")
	down(&"pile")
	await ticks(3)
	check(exo.pile.state == PileDriver.State.READY, "and so does the pile")
	up(&"pile")
	moves.offers.clear()
	exo.belt.palm.take(arm)
	await ticks(26)
	check(exo.hands.left == Hands.GUARD and exo.plate.up, "torn off, with the button still down: it is a shield now, and the plate is up")
	check(exo.belt.palm.has(arm), "the part is in the hand")
	exo.eye.pitch = 0.05
	up(&"guard")
	await ticks(8)
	check(arm.linear_velocity.length() > 20.0, "let go, and it flies (%.0f m/s)" % arm.linear_velocity.length())

	# A short press: it stays in the hand until it is thrown.
	await start()
	with_moves()
	arm = crate(Vector3(2.0, 0.5, -3.0), 120.0, 0.5)
	moves.offers[&"left"] = {what = Hands.TEAR, body = arm, at = arm.global_position, name = "Arm"}
	await press(&"guard", 2)
	moves.offers.clear()
	exo.belt.palm.take(arm)
	await ticks(40)
	check(exo.belt.palm.has(arm) and not exo.plate.up, "a short press is enough: the part stays in the hand")
	exo.eye.pitch = 0.05
	await press(&"pile")
	await ticks(4)
	check(not exo.belt.palm.has(arm) and arm.linear_velocity.length() > 20.0, "and left click throws it (%.0f m/s)" % arm.linear_velocity.length())

	# Guard held while a robot starts to reel.
	await start()
	with_moves()
	down(&"guard")
	await ticks(30)
	moves.offers[&"left"] = {what = Hands.TEAR, body = null, at = Vector3.ZERO, name = "Door"}
	await ticks(10)
	check(moves.went.is_empty() and exo.plate.up, "a car's door does not come off only because the shield passes it")
	exo.plate.stored = 60.0
	moves.offers[&"left"] = {what = Hands.TEAR, body = null, at = Vector3.ZERO, name = "Arm", held = true}
	await ticks(3)
	check(moves.went.size() == 1, "the arm of a robot that reels does, with guard still held")
	check(exo.plate.stored > 50.0, "and the plate keeps what it has stored (%.0f)" % exo.plate.stored)
	up(&"guard")
	await ticks(30)

## What the left hand has caught is not lost to something that comes under the crosshair.
func _full_hand() -> void:
	await start()
	with_moves()
	var car := crate(Vector3(0, 0.9, -7.0), 1300.0, 1.8)
	await ticks(10)
	aim_at(car.global_position)
	await ticks(4)
	var door := {what = Hands.TEAR, body = car, at = car.global_position, name = "Door"}
	down(&"guard")
	await ticks(4)
	check(exo.belt.palm.has(car), "guard takes the car in sight at once")
	moves.offers[&"left"] = door
	await ticks(3)
	check(moves.went.is_empty() and exo.belt.palm.has(car), "a door that comes under the crosshair a moment later does not cost him the car in his hand")
	check(exo.hands.mark.left != Hands.TEAR, "and the mark does not promise the door")
	door["held"] = true
	await ticks(30)
	check(moves.went.is_empty() and exo.belt.palm.has(car), "with a car in the hand, not even the arm of a robot that reels")
	moves.offers.clear()
	up(&"guard")
	await ticks(8)
	check(car.linear_velocity.length() > 20.0, "let go, the car flies as always (%.0f m/s)" % car.linear_velocity.length())

	await start()
	with_moves()
	var stone := crate(Vector3(0, 0.5, -6.0), 120.0, 0.5)
	await ticks(10)
	aim_at(stone.global_position)
	down(&"guard")
	await ticks(40)
	check(exo.belt.palm.has(stone), "a stone in the hand")
	moves.offers[&"left"] = {what = Hands.TEAR, body = stone, at = stone.global_position, name = "Arm", held = true}
	await ticks(3)
	moves.offers.clear()
	check(moves.went.size() == 1, "is worth less than the arm of a robot that reels: the arm comes")
	var fast := 0.0
	for i in 12:
		await ticks(1)
		fast = maxf(fast, Vector2(stone.linear_velocity.x, stone.linear_velocity.z).length())
	check(not exo.belt.palm.has(stone) and fast < 6.0, "and the stone falls, it is not thrown (%.0f m/s)" % fast)
	up(&"guard")
	await ticks(30)

func _finish() -> void:
	await start()
	with_moves()
	moves.offers[&"right"] = {what = Hands.FINISH, body = null, at = Vector3(0, 1.5, -3), name = "Bulwark"}
	await ticks(6)
	check(exo.hands.mark.right == Hands.FINISH, "the mark says that a robot can be finished")
	await press(&"pile")
	await ticks(4)
	check(moves.went.size() == 1 and exo.pile.state == PileDriver.State.READY, "left click on a robot at its end finishes it, and is no jab")
	# A press that comes while the hands are busy.
	moves.offers.clear()
	while moves.busy():
		if moves.until - Engine.get_physics_frames() == 6:
			Input.action_press(&"pile")
		if moves.until - Engine.get_physics_frames() == 3:
			Input.action_release(&"pile")
		await ticks(1)
	await ticks(3)
	check(exo.pile.state != PileDriver.State.READY, "a click a tenth of a second too early still hits")
	await ticks(30)

	# A torn-off door in the fist is thrown by the finishing moves themselves.
	await start()
	with_moves()
	moves.offers[&"right"] = {what = Hands.THROW, body = null, at = Vector3.ZERO, name = "Door"}
	await ticks(6)
	check(exo.hands.mark.right == Hands.THROW, "with a torn-off part in the fist the mark says throw")
	await press(&"pile", 4)
	await ticks(30)
	check(moves.went.size() == 1 and exo.pile.state == PileDriver.State.READY, "and one click throws it once, without a blow after it")

## For a player who would rather not hold a button down. Needs settings that remember something.
func _press_once() -> void:
	Settings.set_value(&"plate_hold", false)
	if Controls.setting(&"plate_hold", true):
		return
	await start()
	await press(&"guard")
	await ticks(20)
	check(exo.plate.up and exo.belt.palm.on, "plate_hold off: one press, and the guard stays up")
	await press(&"guard")
	await ticks(4)
	check(not exo.plate.up and not exo.belt.palm.on, "one more press lets go")
	await press(&"guard")
	await ticks(4)
	exo.respawn(Transform3D.IDENTITY)
	await ticks(4)
	check(not exo.plate.up, "a new start begins with the guard down")
	Settings.set_value(&"plate_hold", true)
