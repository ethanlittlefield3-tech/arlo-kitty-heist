extends Node
## Takes several pictures of tests/landlord/stage.tscn in one go, drawing only those moments.
## -- --out=/tmp/x --times=1,1.5,2 --at=x,y,z --look=x,y,z --do=slam ... (see stage.gd)
## --when=slam counts the times from the moment it begins one; --eyes looks at it from where the
## player stands; --follow keeps the camera's place beside it.

func _ready() -> void:
	var a: Dictionary = Game.args
	var s := (load(str(a.get("scene", "res://tests/landlord/stage.tscn"))) as PackedScene).instantiate()
	add_child(s)
	await get_tree().physics_frame
	var cam := Camera3D.new()
	cam.fov = float(a.get("fov", "60"))
	cam.far = 900.0
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(cam)
	cam.make_current()
	var at := _v(a.get("at", "-22,9,-26"))
	var to := _v(a.get("look", "0,11,0"))
	RenderingServer.render_loop_enabled = false
	if a.has("when"):
		while not is_instance_valid(s.get(&"r")) or s.r.act_name() != StringName(str(a.when)):
			await get_tree().physics_frame
	# The pilot's own arms are drawn in front of every camera.
	for arms in s.find_children("Arms", "Node3D", true, false):
		(arms as Node3D).visible = false
	var t := 0
	var n := 0
	for when: String in str(a.get("times", "2")).split(","):
		while t < int(float(when) * 60.0):
			await get_tree().physics_frame
			t += 1
		var mid := Vector3.ZERO
		if a.has("follow") and is_instance_valid(s.get(&"r")):
			mid = s.r.global_position * Vector3(1, 0, 1)
		cam.global_position = at + mid
		cam.look_at(to + mid)
		if a.has("eyes"):
			cam.global_position = s.exo.global_position + Vector3.UP * 2.1
			cam.look_at(s.r.core.global_position + Vector3.DOWN * float(a.get("low", "4")))
		RenderingServer.render_loop_enabled = true
		for i in int(a.get("frames", "2")):
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%d.png" % [a.out, n])
		RenderingServer.render_loop_enabled = false
		n += 1
	get_tree().quit()


func _v(t: String) -> Vector3:
	var p := t.split_floats(",")
	return Vector3(p[0], p[1], p[2])
