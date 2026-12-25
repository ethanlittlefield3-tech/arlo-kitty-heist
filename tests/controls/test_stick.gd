extends HandsCase
## The controller: what the sticks do, the help over a target, and what the hands feel.

func run() -> void:
	await start()
	await _dead_zone()
	await _speeds()
	await _walking()
	await _help()
	await _rumble()
	await stick(JOY_AXIS_RIGHT_X, 0.0)
	Controls.pad = false

## Moves a stick for real: the event goes the same way as one from a controller.
func stick(axis: JoyAxis, to: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = 0
	e.axis = axis
	e.axis_value = to
	Input.parse_input_event(e)
	await ticks(2)

## Degrees the eye turns in so many frames.
func turned(n: int) -> float:
	var was := exo.eye.yaw
	var sum := 0.0
	for i in n:
		await get_tree().process_frame
		sum += absf(angle_difference(exo.eye.yaw, was))
		was = exo.eye.yaw
	return rad_to_deg(sum)

func _dead_zone() -> void:
	await stick(JOY_AXIS_RIGHT_X, 0.09)
	await stick(JOY_AXIS_RIGHT_Y, -0.06)
	var a := await turned(20)
	check(a < 0.01, "a worn stick that rests a little off its middle turns nothing (%.2f)" % a)
	await stick(JOY_AXIS_RIGHT_Y, 0.0)
	await stick(JOY_AXIS_RIGHT_X, 0.6)
	check(Controls.pad, "moving a stick makes it the device in hand")
	check(Controls.key(&"guard") == "RB", "and prompts name its buttons")

func _speeds() -> void:
	await stick(JOY_AXIS_RIGHT_X, 0.35)
	var fine := await turned(30)
	await stick(JOY_AXIS_RIGHT_X, 0.0)
	await stick(JOY_AXIS_RIGHT_X, 1.0)
	var half := 0
	var sum := 0.0
	while sum < 180.0 and half < 120:
		sum += await turned(1)
		half += 1
	check(half / 60.0 < 0.85, "at the rim, half a turn takes %.2f s" % (half / 60.0))
	check(fine < 25.0, "a third of the way is fine enough to aim: %.0f degrees in half a second" % fine)
	await stick(JOY_AXIS_RIGHT_X, 0.0)

func _walking() -> void:
	await stick(JOY_AXIS_LEFT_X, 0.72)
	await stick(JOY_AXIS_LEFT_Y, -0.72)
	var v := PadFeel.move()
	check(v.length() > 0.98 and v.x > 0.6 and v.y > 0.6, "a stick pushed to the rim on the slant runs at full speed (%.2f)" % v.length())
	await stick(JOY_AXIS_LEFT_X, 0.1)
	await stick(JOY_AXIS_LEFT_Y, -0.1)
	check(PadFeel.move() == Vector2.ZERO, "at rest it does not creep")
	await stick(JOY_AXIS_LEFT_X, 0.0)
	await stick(JOY_AXIS_LEFT_Y, 0.0)

func _help() -> void:
	await start()
	var t := target(Vector3(0, 1.6, -14.0), Vector3(2, 3, 2))
	await ticks(5)
	exo.eye.yaw = 0.0
	exo.eye.pitch = -0.03
	await stick(JOY_AXIS_RIGHT_X, 0.4)
	await stick(JOY_AXIS_RIGHT_X, 0.0)
	exo.eye.yaw = 0.0
	await ticks(16)
	check(Controls.stick.over > 0.9, "the crosshair is on a robot: the stick knows it (%.2f)" % Controls.stick.over)
	await stick(JOY_AXIS_RIGHT_X, 0.4)
	exo.eye.yaw = 0.05
	var on := await turned(6)
	exo.eye.yaw = 2.0
	await ticks(16)
	var off := await turned(6)
	check(on < off * 0.72 and on > off * 0.4, "over it the eye turns slower (%.2f against %.2f degrees)" % [on, off])
	await stick(JOY_AXIS_RIGHT_X, 0.0)

	# A target that walks past while the player stands still and steers nothing.
	exo.eye.yaw = 0.0
	await ticks(16)
	for i in 20:
		t.position.x += 0.08
		await ticks(1)
	check(absf(exo.eye.yaw) < 0.001, "hands off the stick: the eye never moves by itself")
	t.position = Vector3(0, 1.6, -14.0)
	exo.eye.yaw = 0.0
	await stick(JOY_AXIS_RIGHT_X, 0.14)
	var began := exo.eye.yaw
	await ticks(12)
	var drift := absf(angle_difference(exo.eye.yaw, began))
	began = exo.eye.yaw
	for i in 12:
		t.position.x += 0.08
		await ticks(1)
	var with := absf(angle_difference(exo.eye.yaw, began))
	check(with > drift + 0.01 and with < 0.068, "while steering, it goes along with a share of the target's way (%.3f of 0.068)" % with)
	await stick(JOY_AXIS_RIGHT_X, 0.0)

	# Behind a wall it is no target.
	t.position = Vector3(0, 1.6, -14.0)
	box(Vector3(0, 4, -8), Vector3(12, 8, 0.6))
	exo.eye.yaw = 0.0
	await ticks(40)
	check(Controls.stick.over < 0.1, "behind a wall it is no target (%.2f)" % Controls.stick.over)

	# The mouse gets none of it.
	var e := InputEventMouseMotion.new()
	e.relative = Vector2(30, 0)
	Input.parse_input_event(e)
	await ticks(3)
	check(not Controls.pad and Controls.stick.over == 0.0, "with the mouse in hand there is no help at all")

func _rumble() -> void:
	await start()
	var r := Controls.rumble
	r.still()
	await get_tree().process_frame
	check(r.low == 0.0 and r.high == 0.0, "nothing happens: the controller is still")
	exo.pile_hit.emit(Hit.make(Hit.PILE, 120.0, Vector3.ZERO, Vector3.FORWARD, exo, exo))
	await ticks(2)
	check(r.low > 0.8, "a full ram shakes it hard (%.2f)" % r.low)
	await ticks(40)
	check(r.low == 0.0, "and it is over in half a second")
	exo.pile_hit.emit(Hit.make(Hit.PILE, 20.0, Vector3.ZERO, Vector3.FORWARD, exo, exo))
	await ticks(2)
	check(r.low < 0.5 and r.low > 0.1, "a jab is a tap (%.2f)" % r.low)
	await ticks(30)
	down(&"pile")
	await ticks(50)
	check(r.high > 0.1, "a ram that charges hums (%.2f)" % r.high)
	up(&"pile")
	await ticks(60)
	check(r.high < 0.02, "and stops humming when it is let go")
	exo.charges = 0.0
	exo.thrust_changed.emit(0.0)
	down(&"thrust")
	var felt := await _felt(10)
	up(&"thrust")
	check(felt.x > 0.1 and felt.x < 0.3 and felt.y == 0.0, "a press with no dash left is a short, dull knock (%.2f)" % felt.x)
	check(r.low == 0.0, "and no more than that")
	while exo.charges < 1.0:
		await ticks(1)
	felt = await _felt(6)
	check(felt.y > 0.1 and felt.x == 0.0, "the first dash that is back is a light tick (%.2f)" % felt.y)
	while exo.charges < 2.0:
		await ticks(1)
	felt = await _felt(6)
	check(felt == Vector2.ZERO, "the ones after it are not felt: there is one to use already")

## The most the two motors did in so many ticks: x the heavy one, y the light one.
func _felt(n: int) -> Vector2:
	var most := Vector2.ZERO
	for i in n:
		most = most.max(Vector2(Controls.rumble.low, Controls.rumble.high))
		await ticks(1)
	return most
