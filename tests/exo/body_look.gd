extends Node3D
## Not a test: the suit's body in a plain yard, from outside and through its own eye.
##   bash tests/exo/body_look.sh /tmp/out run            one of the takes below, or `all`
## Every picture is two: outside on the left, the pilot's eye on the right.

var exo: Exo
var want := ExoInput.new()
var out := "/tmp/body"
var pics := 0
var side_cam: Camera3D
var from := Vector3(-3.6, 0.2, -1.2)       ## the outside camera, in the suit's own axes, from its chest

func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	out = str(Game.args.get("out", out))
	DirAccess.make_dir_recursive_absolute(out)
	var y: Node3D = (load("res://core/standins/yard.gd") as GDScript).new()
	y.set(&"with_exo", false)
	add_child(y)
	var grid := (y.get_child(2).get_child(1) as MeshInstance3D).mesh as PlaneMesh
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = "shader_type spatial; varying vec3 w; void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; } void fragment() { vec2 g = abs(fract(w.xz) - 0.5); float l = step(0.47, max(g.x, g.y)); ALBEDO = mix(vec3(0.36, 0.34, 0.31), vec3(0.22), l); ROUGHNESS = 0.9; }"
	grid.material = m
	exo = (load("res://exo/exo.tscn") as PackedScene).instantiate()
	exo.process_mode = Node.PROCESS_MODE_PAUSABLE       # this scene runs on while it takes a picture
	add_child(exo)
	exo.brain = func(i: ExoInput, _dt: float) -> void:
		for p: StringName in [&"move", &"jump", &"thrust", &"grapple", &"pile", &"plate", &"turn"]:
			i.set(p, want.get(p))
	side_cam = Camera3D.new()
	side_cam.fov = 46
	add_child(side_cam)
	await ticks(20)
	var which := str(Game.args.get("take", "all"))
	for t in ["cost", "stand", "feet", "run", "back", "strafe", "jump", "dash", "slam", "swing", "fall", "dead"]:
		if which == "all" or which == t:
			await call("take_" + t)
	print("LOOK done")
	get_tree().quit()

func ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func again(at := Vector3.ZERO) -> void:
	want.clear()
	exo.respawn(Transform3D(Basis.IDENTITY, at))
	await ticks(50)

## The same moment through both cameras.
func snap(name: String) -> void:
	var sheet := Image.create(1, 1, false, Image.FORMAT_RGB8)
	var paused := get_tree().paused
	get_tree().paused = true
	for i in 2:
		if i == 0:
			var mid := exo.suit.lap.global_position + Vector3.UP * 0.1
			var b := Basis(Vector3.UP, exo.eye.yaw)
			side_cam.global_position = mid + b * from
			side_cam.look_at(mid)
			side_cam.make_current()
			exo.suit.outside = true
			exo.suit._show_as(true)
			exo.suit._draw_body(exo.suit._body, 1.0)
		else:
			exo.cam.make_current()
			exo.suit.outside = false
			exo.suit._show_as(false)
			exo.suit._find_sun()
			exo.suit._draw_body(exo.suit._body, 1.0)
		RenderingServer.render_loop_enabled = true
		for k in 2:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		RenderingServer.render_loop_enabled = false
		if i == 0:
			sheet = Image.create(img.get_width() * 2, img.get_height(), false, Image.FORMAT_RGB8)
		sheet.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(img.get_width() * i, 0))
	sheet.save_jpg("%s/%02d_%s.jpg" % [out, pics, name], 0.9)
	pics += 1
	get_tree().paused = paused
	print("LOOK ", name)

func look(pitch_deg: float) -> void:
	exo.eye.pitch = deg_to_rad(pitch_deg)

func take_stand() -> void:
	await again()
	await snap("stand")
	look(-60)
	await ticks(20)
	await snap("stand_down60")
	look(-80)
	await ticks(20)
	await snap("stand_down80")

## Your own feet, looking further and further down.
func take_feet() -> void:
	await again()
	for deg in [-45, -60, -75, -88]:
		look(deg)
		await ticks(25)
		await snap("feet_%d" % -deg)
	want.move = Vector2(0, 1)
	look(-80)
	await ticks(50)
	for i in 4:
		await snap("feet_run_%d" % i)
		await ticks(7)

## What the body adds to a frame: things drawn, in the picture and in the sun's shadow.
func take_cost() -> void:
	await again()
	look(-50)
	RenderingServer.render_loop_enabled = true
	for on in [true, false]:
		exo.suit.set_process(on)
		exo.suit.visible = on
		for i in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var v := get_viewport()
		var n := []
		for type in [Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_TYPE_SHADOW]:
			for what in [Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME]:
				n.append(v.get_render_info(type, what))
		print("LOOK %s: picture %d calls %d triangles, shadow %d calls %d triangles" % ["with the body" if on else "without it", n[0], n[1], n[2], n[3]])
	exo.suit.set_process(true)
	RenderingServer.render_loop_enabled = false

func take_run() -> void:
	await again()
	want.move = Vector2(0, 1)
	look(-50)
	await ticks(50)
	for i in 6:
		await snap("run_%d" % i)
		await ticks(5)

func take_back() -> void:
	await again()
	want.move = Vector2(0, -1)
	look(-50)
	await ticks(50)
	for i in 4:
		await snap("back_%d" % i)
		await ticks(7)

func take_strafe() -> void:
	await again()
	want.move = Vector2(1, 0)
	from = Vector3(0.6, 0.3, -4.0)
	look(-50)
	await ticks(50)
	for i in 4:
		await snap("strafe_%d" % i)
		await ticks(7)
	from = Vector3(-3.6, 0.2, -1.2)

func take_jump() -> void:
	await again()
	want.move = Vector2(0, 1)
	look(-45)
	await ticks(40)
	want.jump = true
	for i in 7:
		await ticks(9)
		await snap("jump_%d" % i)
	want.jump = false

func take_dash() -> void:
	await again(Vector3(0, 30, 0))
	exo.put(Transform3D(Basis.IDENTITY, Vector3(0, 40, 0)))
	look(-40)
	await ticks(5)
	exo.eye.pitch = 0.0
	want.thrust = true
	for i in 4:
		await ticks(6)
		await snap("dash_%d" % i)
	want.thrust = false

func take_slam() -> void:
	await again()
	exo.put(Transform3D(Basis.IDENTITY, Vector3(0, 9, 0)))
	look(-70)
	await ticks(3)
	want.pile = true
	await ticks(14)
	want.pile = false
	for i in 5:
		await ticks(6)
		await snap("slam_%d" % i)

func take_swing() -> void:
	await again()
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(6, 6, 6)
	c.shape = s
	b.collision_layer = Layers.WORLD
	b.add_child(c)
	b.position = Vector3(0, 36, -26)
	add_child(b)
	exo.put(Transform3D(Basis.IDENTITY, Vector3(0, 16, 0)))
	exo.eye.pitch = 0.6
	want.grapple = true
	await ticks(16)
	look(-35)
	for i in 5:
		await ticks(9)
		await snap("swing_%d" % i)
	want.grapple = false
	b.queue_free()

func take_fall() -> void:
	await again()
	exo.put(Transform3D(Basis.IDENTITY, Vector3(0, 26, 0)))
	look(-60)
	for i in 6:
		await ticks(14)
		await snap("fall_%d" % i)

func take_dead() -> void:
	await again()
	exo.take_hit(Hit.make(Hit.SHOT, 500.0, exo.chest(), Vector3.BACK))
	for i in 4:
		await ticks(25)
		await snap("dead_%d" % i)
