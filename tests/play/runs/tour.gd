extends PlayRun
## Pictures of the block from set places, with what each view costs: draw calls, triangles,
## texture memory. These numbers are the same on any machine; the time is not. Needs a window
## (tests/play/play.sh does that). --fight: robots in it. --eyes: only from the exo's height.

func play() -> void:
	bot.on = false
	Game.exo.set(&"no_harm", true)
	await wait(0.8)              # the cover of the loading picture fades
	var cam := Camera3D.new()
	cam.fov = 75.0
	cam.far = 900.0
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	get_tree().current_scene.add_child(cam)
	if Game.args.has("fight"):
		for k in kinds():
			Game.spawn(k, spot_for(k))
		await wait(1.0)
	var views: Array[Array] = []
	if not Game.args.has("eyes"):
		views.append(["high", Vector3(105, 62, 105), Vector3(0, 8, 0)])
		views.append(["high2", Vector3(-110, 40, 90), Vector3(0, 10, 0)])
	for p: String in ["start", "warmup_1", "ground_1", "ground_3", "ground_5", "boss"]:
		var at := Vector3(0, 0, 40)
		if in_city():
			at = (Game.city.call(&"spawn_point", StringName(p)) as Transform3D).origin
		views.append([p, at + Vector3.UP * 2.1, Vector3(0, 9, 0) if Vector2(at.x, at.z).length() > 12.0 else Vector3(40, 12, -40)])
	for i in views.size():
		if i % parts != part:
			continue
		var v: Array = views[i]
		cam.global_position = v[1]
		cam.look_at(v[2])
		cam.make_current()
		for k in 3:
			await get_tree().process_frame
		await shot("tour-%s" % v[0])
		var draws := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		var tris := int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		var mb := int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0)
		result(draws < 2000 and tris < 1500000 and mb < 1536, "The view '%s' stays inside the limits" % v[0], {"draws": draws, "tris": tris,
			"objects": int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)), "vram_mb": mb})
	cam.queue_free()
