extends TestCase
## The effects: everything may be called at any moment, by anybody, as often as they like.

func run() -> void:
	await yard()
	for i in 3:
		await get_tree().physics_frame
	var here := Vector3(0, 1, -6)
	for cue: StringName in Fx._does:
		Fx.play(cue, here, 1.0, Vector3.FORWARD)
		Fx.play(cue, here, 8.0, Vector3.ZERO)
	check(true, "Every effect can be played, also with a great power and with no direction")
	var most: int = Fx.PUFFS
	check(Fx.puffs.alive <= most and Fx.chips.alive <= Fx.CHIPS and Fx.sparks.alive <= Fx.SPARKS, "However much happens, there are never more clouds, chips and sparks than the card can draw")
	Fx.clear()
	for i in 4:
		await get_tree().process_frame
	var t := Time.get_ticks_usec()
	for i in 40:
		Fx.play(&"wall_break", here + Vector3(i * 0.3, 0, 0), 1.0, Vector3.BACK)
	var ms := (Time.get_ticks_usec() - t) / 1000.0
	print("  40 pieces of wall in one picture: %.1f ms (with their sounds)" % ms)
	check(ms < 40.0, "Forty pieces of wall may break in one picture")
	for of: Variant in [&"concrete", &"brick", &"metal", &"glass", &"asphalt", &"dirt", &"wood", &"plaster", &"water", &"robot", &"field", &"car", null, 5, self]:
		Fx.hit(here, Vector3.UP, 1.0, of)
		Fx.thud(here, 500.0, 8.0, of)
	check(true, "Every surface can be struck, and something that is no surface at all")
	var n := Node3D.new()
	add_child(n)
	var going: Array = []
	for cue: StringName in [&"fire", &"smoke", &"robot_burn", &"water_pour", &"live_wire", &"rocket_fly", &"thrust", &"haul", &"nothing_known"]:
		going.append(Fx.loop(cue, n))
	for i in 20:
		await get_tree().process_frame
	check(Fx.puffs.alive > 0, "Fire and smoke go on by themselves")
	for l: Object in going:
		l.call(&"stop")
	await get_tree().process_frame
	await get_tree().process_frame
	check(Fx._loops.is_empty(), "A loop that is stopped is gone")
	var l2: Object = Fx.loop(&"smoke", n)
	n.queue_free()
	for i in 3:
		await get_tree().process_frame
	check(Fx._loops.is_empty(), "A loop ends by itself when the thing it hangs on is gone")
	l2.call(&"stop")
	Fx.shake(1.0)
	check(Fx.shake_transform() != Transform3D.IDENTITY, "A blast shakes the view")
	for i in 200:
		await get_tree().process_frame
	check(Fx.shake_transform() == Transform3D.IDENTITY, "and it stands still again soon after")
