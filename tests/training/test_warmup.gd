extends TestCase
## The whole warm-up in the real block, from the start roof to the falling crane, by a player who
## only does what he is asked.

func run() -> void:
	var city: Node3D = (load("res://city/city.tscn") as PackedScene).instantiate()
	Game.arena = self
	add_child(city)
	add_child(Yard.new())
	await ticks(4)
	seed(int(Game.args.get("seed", "3")))
	var exo: Exo = (load("res://exo/exo.tscn") as PackedScene).instantiate()
	exo.transform = city.call(&"spawn_point", &"start")
	add_child(exo)
	exo.reset_physics_interpolation()
	exo.cam.make_current()
	await ticks(20)
	var l := Lessons.new()
	var story := {on = true}
	l.go_on = func() -> bool: return story.on
	add_child(l)
	check(exo.no_harm, "Nothing hurts while you learn")
	var bot := LessonBot.new(exo, l)
	var over := [false]
	var go := func() -> void:
		await l.run()
		over[0] = true
	go.call()
	var began := Engine.get_physics_frames()
	var log_at := {}
	l.learned.connect(func(id: StringName) -> void:
		log_at[id] = (Engine.get_physics_frames() - began) / 60.0
		print("  %5.1f s  %-10s at %s" % [log_at[id], id, exo.global_position.snappedf(0.1)]))
	bot.play(200.0)
	while not over[0] and Engine.get_physics_frames() - began < 200 * 60:
		await get_tree().physics_frame
	var secs := (Engine.get_physics_frames() - began) / 60.0
	for id: StringName in [&"jump", &"thrust", &"hook", &"ram", &"haul", &"throw", &"guard", &"give_back", &"tie", &"pull", &"push", &"shake"]:
		check(id in l.done, "The player learns to %s" % str(id).replace("_", " "))
	check(over[0] and secs < 150.0, "All of it takes less than two and a half minutes (%.0f s)" % secs)
	l.queue_free()
	await ticks(3)
	check(not exo.no_harm, "Afterwards hits count again")
	bot.rest()
