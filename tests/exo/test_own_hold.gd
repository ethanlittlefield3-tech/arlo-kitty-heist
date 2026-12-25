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
