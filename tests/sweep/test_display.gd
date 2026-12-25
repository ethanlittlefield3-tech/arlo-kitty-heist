extends TestCase
## After the ending the display in the helmet is there again for the next way to play.

func run() -> void:
	yard(false)
	await ticks(2)
	Scenes.forced = true
	var exo: Exo = (load("res://exo/exo.tscn") as PackedScene).instantiate()
	exo.position = Vector3(0, 0.1, 27)
	add_child(exo)
	var scenes := Scenes.new()
	add_child(scenes)
	await ticks(3)
	Hud.call(&"begin", exo, exo.cam)
	await ticks(2)
	check(Hud.visible and Hud.on(), "The display is on when play begins")
	# What main._on_over does: Hud.finish(), then the ending scene.
	Hud.call(&"finish")
	scenes.wreck = Vector3.ZERO
	scenes.ending(true, {})
	var n := 0
	while scenes.now and n < 2000:
		n += 1
		await get_tree().process_frame
	# What main._again does (Hud.finish, reload), then what main._play does for free play.
	Hud.call(&"finish")
	exo.free()
	scenes.free()
	await ticks(2)
	var exo2: Exo = (load("res://exo/exo.tscn") as PackedScene).instantiate()
	exo2.position = Vector3(0, 0.1, 27)
	add_child(exo2)
	await ticks(2)
	Hud.call(&"begin", exo2, exo2.cam)
	await ticks(5)
	check(Hud.on(), "The display was begun for the next play")
	check(Hud.visible, "After the ending and a new start without an opening (free play) the display is visible")
	Hud.visible = true
	Hud.call(&"finish")
	Scenes.forced = false
