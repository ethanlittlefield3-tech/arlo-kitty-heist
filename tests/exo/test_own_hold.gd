extends ExoCase
## What the suit holds goes through it, and its own blasts leave that alone. And the blast asks
## nothing of the engine that it cannot answer: each complaint is a line in the log in mid slam.

class Ear extends Logger:
	var heard := PackedStringArray()
	func _log_error(_function: String, _file: String, _line: int, code: String, rationale: String, _editor: bool, _type: int, _traces: Array[ScriptBacktrace]) -> void:
		heard.append(rationale if rationale != "" else code)

func run() -> void:
	await _beside_what_has_lost_a_part()
	await _in_the_palm()
	await _on_the_hook()
	await _when_he_goes_down()
	await _breaks_on_its_last_round()
	await _beside_a_house()

func _beside_what_has_lost_a_part() -> void:
	await start()
	var b := crate(Vector3(2, 0.4, -2), 60.0)
	var gone := crate(Vector3(4, 0.4, -2), 60.0)
	b.add_collision_exception_with(gone)
	await ticks(5)
	gone.free()
	var ear := Ear.new()
	OS.add_logger(ear)
	exo.blast(exo.global_position + Vector3.UP * 0.4, 6.0, 4000.0, 45.0, Hit.SLAM)
	OS.remove_logger(ear)
	await ticks(3)
	check(ear.heard.is_empty(), "a slam beside something that was joined to what is gone meanwhile brings no complaint (%s)" % ", ".join(ear.heard))
	check(b.linear_velocity.length() > 2.0, "and it is thrown like everything else")

func _in_the_palm() -> void:
	await start()
	var b := crate(Vector3(0, 0.4, -6), 60.0)
	await ticks(5)
	exo.belt.palm.take(b)
	await ticks(30)
	check(exo.belt.palm.has(b), "it is in the palm")
	check(exo.has_hold_of(b), "so the suit has hold of it")
	var was := b.linear_velocity
	exo.blast(exo.global_position + Vector3.UP, 6.0, 9000.0, 45.0, Hit.SLAM)
	await get_tree().physics_frame
	check((b.linear_velocity - was).length() < 6.0, "and its own slam does not blow it out of the hand (%.1f m/s)" % (b.linear_velocity - was).length())

func _on_the_hook() -> void:
	await start()
	var b := crate(Vector3(0, 0.6, -12), 300.0, 1.2)
	await ticks(5)
	exo.eye.pitch = asin((b.global_position - exo.eye.eye_now()).normalized().y)
	await ticks(2)
	want.grapple = true
	for i in 90:
		await ticks(1)
		if exo.grapple.hauling():
			break
	await ticks(20)
	check(exo.grapple.hauling() and exo.has_hold_of(b), "what swings on the hook is held too")
	var d := target(Vector3(3, 0, -2))
	await ticks(2)
	check(not exo.has_hold_of(d), "and what stands beside the suit is not")
	want.grapple = false

## Hooks a thing and waits until it hangs still in front of him.
func _hang(b: RigidBody3D) -> void:
	var d := (b.global_position + Vector3.UP * 0.7 - exo.eye.eye_now()).normalized()
	exo.eye.yaw = atan2(-d.x, -d.z)
	exo.eye.pitch = asin(d.y)
	want.grapple = true
	for i in 200:
		await ticks(1)
		if exo.belt.haul.state == Haul.Is.HOLD:
			break
	exo.eye.pitch = 0.0
	await ticks(40)

func _when_he_goes_down() -> void:
	await start()
	var b := crate(Vector3(0, 0.9, -15), 1400.0, 1.8)
	await ticks(5)
	await _hang(b)
	check(exo.belt.haul.state == Haul.Is.HOLD, "a car hangs on the hook")
	var said: Array[StringName] = []
	exo.grapple_let_go.connect(func(k: StringName) -> void: said.append(k))
	var was := b.linear_velocity.length()
	exo.take_hit(Hit.make(Hit.BLAST, 500.0, exo.global_position + Vector3(0, 1, 3), Vector3.ZERO))
	await ticks(2)
	check(not exo.alive and not exo.belt.haul.is_active() and b.linear_velocity.length() < was + 5.0, "a suit that goes down drops what hangs on its hook, it does not throw it (%.1f m/s)" % b.linear_velocity.length())
	check(said == [&"dead"], "and the hook says once that it let go (%s)" % [said])

## Wound up and let go, it flies when it points the right way. When it breaks before that, no button
## is held any more: the piece the hook takes next has to go too.
func _breaks_on_its_last_round() -> void:
	await start()
	var b := crate(Vector3(0, 0.9, -15), 1400.0, 1.8)
	var piece := crate(Vector3(0, 0.9, -15), 300.0, 0.9)      # inside it: what is left when it breaks
	piece.add_collision_exception_with(b)
	piece.add_collision_exception_with(exo)
	var inside := func() -> void:
		piece.global_position = b.global_position
		piece.linear_velocity = b.linear_velocity
	get_tree().physics_frame.connect(inside)
	await ticks(5)
	await _hang(b)
	want.pile = true
	Input.action_press(&"pile")
	await ticks(80)
	var haul: Haul = exo.belt.haul
	check(haul.state == Haul.Is.SPIN, "wound up, it goes round him")
	for i in 400:                                          # let go while it flies away from where he looks
		var go := Vector2(b.linear_velocity.x, b.linear_velocity.z).normalized()
		if go.dot(Vector2(0, -1)) < -0.7:
			break
		await ticks(1)
	want.grapple = false
	want.pile = false
	Input.action_release(&"pile")
	await ticks(2)
	check(haul.state == Haul.Is.SEND, "let go, it has a part of a round to go")
	get_tree().physics_frame.disconnect(inside)
	b.free()
	await ticks(60)
	check(not haul.is_active() and exo.grapple.state == ExoGrapple.State.READY, "it breaks on that round: nothing stays on the hook with no button held")
	await tap(&"pile", 3)
	await ticks(2)
	check(exo.pile.state != PileDriver.State.READY, "and the fist strikes again")

## One house answers the engine's question with a hundred shapes and more.
func _beside_a_house() -> void:
	await start()
	var b := Breakable.build(CityPlans.get_plan(&"halden"), place)
	Wreck.prepare()
	var wall := AABB()
	for p in b.count:
		if b.level[p] == 0 and b.box[p].position.y < 1.0 and b.box[p].end.x > wall.end.x:
			wall = b.box[p]
	var here := Vector3(wall.end.x + 2.5, 0.0, wall.get_center().z)
	exo.put(Transform3D(Basis.IDENTITY, here))
	await ticks(20)
	var them: Array[RigidBody3D] = []
	for i in 6:
		var a := -1.0 + 0.4 * i
		them.append(crate(here + Vector3(cos(a), 0.0, sin(a)) * (3.5 + 0.6 * i) + Vector3.UP * 0.4, 300.0))
	await ticks(20)
	exo.blast(exo.global_position + Vector3.UP * 0.4, 17.0, 6000.0, 1.0, Hit.SLAM)
	await ticks(2)
	var flew := them.filter(func(c: RigidBody3D) -> bool: return c.linear_velocity.length() > 1.0).size()
	check(flew == 6, "his blast beside a big building throws everything in reach (%d of 6)" % flew)
	b.free()
	await ticks(2)
