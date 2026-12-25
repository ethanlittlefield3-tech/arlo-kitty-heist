extends ChallengeCase
## Never land: it begins with the jump off the roof and is over with the first step.

func run() -> void:
	await open(&"never_land")
	var pilot := CoursePilot.new(exo)
	pilot.course(_round())
	pilot.debug = Game.args.has("say")
	exo.brain = pilot.think
	mode.waiting = true
	var had := 0
	var from := Engine.get_physics_frames()
	while (ch.running or mode.waiting) and Engine.get_physics_frames() - from < 110 * 60:
		await get_tree().physics_frame
		if pilot.debug and Engine.get_physics_frames() % 6 == 0:
			print("    %.2f  %s  v %s %.0f  foot %s  hook %s" % [ch.clock, exo.global_position.snappedf(0.1), exo.velocity.snappedf(0.1), exo.velocity.length(), exo.on_foot, "%s at %s rope %.1f far %.1f on %s" % [ExoGrapple.State.keys()[exo.grapple.state], exo.grapple.hook_at.snappedf(0.1), exo.grapple.rope, exo.chest().distance_to(exo.grapple.hook_at), exo.grapple._on]])
		if exo.chest().distance_to(pilot.goals[pilot.next].at) < 7.0 and pilot.next < pilot.goals.size() - 1:
			had += 1
			pilot.passed()
	say_score()
	print("  %d turning points, %.1f s in the air, top %.0f m/s" % [had, ch.clock, ch.top_speed])
	check(ch.score > 150.0, "A pilot gets through the block without landing (%d m)" % roundi(ch.score))
	exo.brain = Callable()
	check(ch.rewind(), "It starts over at once")
	close()

## Round and round over the streets.
func _round() -> Array:
	var out := []
	for lap in 4:
		for q: Vector3 in [Vector3(-44, 24, 20), Vector3(-30, 22, -8), Vector3(0, 24, 4), Vector3(30, 24, 0), Vector3(44, 24, 24), Vector3(44, 24, 50), Vector3(16, 22, 62), Vector3(-20, 22, 62), Vector3(-44, 24, 48)]:
			out.append([q, Vector3.FORWARD, 6.0])
	return out
