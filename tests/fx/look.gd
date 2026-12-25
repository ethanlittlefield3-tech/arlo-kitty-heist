extends Node3D
## Draws the effects one after the other in the city's own light, for looking at them:
##   bash tests/fx/look.sh <out folder> hit,thud,collapse            one picture strip for each name
## Command line: --show=a,b --shots=folder --times=0.1,0.4,1,2,4 --power=1 --at=x,y,z --look=x,y,z

const SETS := {
	"hit": [Vector3(0, 1.7, 5.0), Vector3(0, 1.4, 0)], "thud": [Vector3(-3, 1.8, 13), Vector3(0, 1.2, 0)],
	"collapse": [Vector3(-10, 2.2, 42), Vector3(0, 5, 0)], "landlord_slam": [Vector3(-8, 2.2, 30), Vector3(0, 4, 0)],
	"blow": [Vector3(0.5, 1.9, -2.3), Vector3(0, 1.6, -5)],
	"blast": [Vector3(-4, 2.0, 24), Vector3(0, 3.0, 0)], "car_blast": [Vector3(-4, 2.0, 24), Vector3(0, 3.0, 0)],
}
var cam := Camera3D.new()
var _all := false          # --all: every picture is drawn, not only those that are kept

func _ready() -> void:
	var sky := CitySky.new()
	add_child(sky)
	_box(Vector3(0, -0.5, 0), Vector3(400, 1, 400), Color(0.13, 0.13, 0.135))
	_box(Vector3(0, 6, -7), Vector3(26, 12, 4), Color(0.45, 0.43, 0.40))
	_box(Vector3(24, 14, 4), Vector3(14, 28, 14), Color(0.45, 0.43, 0.40))
	_box(Vector3(-34, 11, 16), Vector3(12, 22, 12), Color(0.45, 0.43, 0.40))    # throws its shade towards the middle
	for x in [-6.0, 6.0]:
		var ball := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 0.6; s.height = 1.2
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.50, 0.47, 0.43).linear_to_srgb(); m.roughness = 1.0
		s.material = m
		ball.mesh = s
		ball.position = Vector3(x, 0.6, 2)
		add_child(ball)
	cam.fov = 75.0
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(cam)
	cam.make_current()
	_go()

func _box(at: Vector3, size: Vector3, c: Color) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = Layers.WORLD
	var sh := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	sh.shape = bs
	b.add_child(sh)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	var m := StandardMaterial3D.new()
	m.albedo_color = c; m.roughness = 0.95
	bm.material = m
	mi.mesh = bm
	b.add_child(mi)
	b.position = at
	add_child(b)

func _go() -> void:
	var a := Game.args
	_all = a.has("all")
	var to := str(a.get("shots", "/tmp/fx"))
	DirAccess.make_dir_recursive_absolute(to)
	var times := PackedFloat64Array()
	for s in str(a.get("times", "0.05,0.25,0.7,1.6,3.5")).split(","):
		times.append(float(s))
	for i in 3:
		await get_tree().process_frame
	await Fx.warm_up()
	while not Fx.sunlight.ready_once:        # the map of shade is made in the first second
		await get_tree().process_frame
	for what in str(a.get("show", "hit")).split(","):
		var set_: Array = SETS.get(what, [Vector3(-2, 1.8, 12), Vector3(0, 1.8, 0)])
		cam.position = _v(a.get("at", ""), set_[0])
		cam.look_at(_v(a.get("look", ""), set_[1]))
		await get_tree().process_frame
		var p := float(a.get("power", 1.0))
		var l: Object = null
		var node := Node3D.new()
		add_child(node)
		if what.begins_with("hit_"):
			Fx.hit(Vector3(0, 1.5, 0), Vector3.BACK, p, StringName(what.trim_prefix("hit_")))
		elif what == "hit":
			var k := 0
			for of: StringName in [&"concrete", &"brick", &"metal", &"glass"]:
				Fx.hit(Vector3(-2.4 + 1.6 * k, 1.5, 0), Vector3.BACK, p, of)
				k += 1
		elif what == "blow":                    # the piledriver on a wall, from where the player stands
			Fx.play(&"driver_hit", Vector3(0, 1.6, -4.98), p, Vector3.BACK)
			Fx.hit(Vector3(0, 1.6, -4.98), Vector3.BACK, p, &"concrete")
		elif what == "thud":
			Fx.thud(Vector3(-4, 0, 0), 300.0, 8.0)
			Fx.thud(Vector3(1, 0, 0), 4000.0 * p, 11.0)
		elif what.begins_with("loop_"):
			node.position = Vector3(0, 0.6, 0)
			l = Fx.loop(StringName(what.trim_prefix("loop_")), node)
		else:
			Fx.play(StringName(what), Vector3(0, 0.05 if what in ["collapse", "landlord_slam", "landlord_step", "robot_step", "land", "crane_fall"] else 2.0, 0), p, _v(a.get("dir", ""), Vector3.BACK if what in ["wall_break", "glass_break", "plate_release", "robot_hit", "driver_hit", "plate_catch"] else Vector3.UP))
		var t := 0.0
		RenderingServer.render_loop_enabled = _all
		for i in times.size():
			while t < times[i] - 0.001:
				await get_tree().process_frame
				t += get_process_delta_time()
			RenderingServer.render_loop_enabled = true
			await RenderingServer.frame_post_draw
			var im := get_viewport().get_texture().get_image()
			im.save_jpg("%s/%s_%d.jpg" % [to, what, i], 0.92)
			RenderingServer.render_loop_enabled = _all
		RenderingServer.render_loop_enabled = true
		print("%s: left at the end: clouds %d chips %d sparks %d glows %d" % [what, Fx.puffs.alive, Fx.chips.alive, Fx.sparks.alive, Fx.glows.alive])
		if l:
			l.call(&"stop")
		node.queue_free()
		Fx.clear()
	get_tree().quit()

func _v(s: Variant, other: Vector3) -> Vector3:
	var p := str(s).split(",")
	return Vector3(float(p[0]), float(p[1]), float(p[2])) if p.size() == 3 else other
