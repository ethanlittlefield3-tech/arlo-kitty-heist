extends Node3D
## Loads a scene, waits some frames, saves a picture and quits. See scripts/shot.sh.
## --scene, --out, --at=x,y,z, --look=x,y,z, --fov, --frames=N (default 12), --ticks (seconds of
## play first: --play=2.5)

func _ready() -> void:
	var a: Dictionary = Game.args
	var s := (load(str(a.scene)) as PackedScene).instantiate()
	add_child(s)
	await get_tree().process_frame
	if a.has("at"):
		var cam := Camera3D.new()
		cam.fov = float(a.get("fov", "60"))
		cam.far = 1200.0
		cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(cam)
		cam.global_position = _v(a.at)
		var to := _v(a.get("look", "0,0,0"))
		if to.distance_to(cam.global_position) > 0.01:
			cam.look_at(to, Vector3.UP if absf((to - cam.global_position).normalized().y) < 0.99 else Vector3.FORWARD)
		cam.make_current()
	if a.has("play"):
		var n := int(float(a.play) * 60.0)
		for i in n:
			await get_tree().physics_frame
	for i in int(a.get("frames", "12")):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(str(a.out))
	print("saved ", a.out)
	get_tree().quit()

func _v(t: String) -> Vector3:
	var p := t.split_floats(",")
	return Vector3(p[0], p[1], p[2])
