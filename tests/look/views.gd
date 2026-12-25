extends Node3D
## Pictures of the block for judging light and materials: many places and many settings in one start.
##   ... res://tests/look/views.tscn -- --views=square,street --out=/tmp/look --size=960x540
## --try="soft:sun.light_angular_distance=0.2,env.ssil_enabled=false;hard:sun.shadow_blur=0.3"
##     draws every view once for each named setting (sun., env., eye., vp., solid., glass., sky., air., global.)
## --cams=x,y,z:x,y,z:fov;...   places of your own.  --live  with breaking buildings.  --frames=3
## --near=40   works the light out only so far round the places (quick);  --rounds=3 of it
## --light="lamps=3.0;bounce=1.2"   other numbers for look/light_volume.gd
## --put=exo/exo.tscn@72,12.2,30@60;...   something to stand in the picture: the scene, where, turned how
## far. What brings eyes of its own (the exo) is a place too: "eye".
## --break=x,y,z:radius:points;...   a second picture (_broken) after these blasts (with --live)
## --again   a third one (_again) after starting over
## --boxes=/tmp/boxes.json   no pictures: writes down every box of the buildings, for city/make/wet.py

const VIEWS := {
	"square": [Vector3(0, 2.2, 56), Vector3(-10, 16, -30), 80.0],
	"start": [Vector3(72.5, 25.6, -70.5), Vector3(-60, 22, 30), 80.0],
	"sun": [Vector3(26, 2.2, 0), Vector3(-83, 26, 44), 80.0],
	"tower": [Vector3(-38, 2.2, -50), Vector3(-80, 30, -86), 85.0],
	"halden": [Vector3(20, 2.2, 18), Vector3(66, 20, 22), 85.0],
	"garage": [Vector3(48, 2.2, -50), Vector3(80, 12, -80), 85.0],
	"exchange": [Vector3(6, 2.2, 14), Vector3(0, 14, -30), 85.0],
	"railhall": [Vector3(-17, 12.4, -25), Vector3(20, 13, -32), 85.0],
	"street": [Vector3(-17, 2.2, -26), Vector3(20, 4, -30), 85.0],
	"lobby": [Vector3(-78, 2.2, -75), Vector3(-84, 5, -92), 85.0],
	"office": [Vector3(-92, 20.6, -78), Vector3(-66, 20, -95), 85.0],
	"flat": [Vector3(60, 13.2, 44), Vector3(72, 12.4, 30), 85.0],
	"deck": [Vector3(74, 11.4, -72), Vector3(104, 10, -100), 85.0],
	"site": [Vector3(-72, 11.4, 41), Vector3(-90, 11, 20), 85.0],
	"top": [Vector3(110, 120, 130), Vector3(0, 0, 0), 55.0],
	"map": [Vector3(0, 330, 0.1), Vector3(0, 0, 0), 45.0],
	"crane": [Vector3(-56, 61.5, 33.5), Vector3(30, 10, 20), 85.0],
	"water": [Vector3(4, 2.2, 30), Vector3(24, 16, 47), 85.0],
	"under": [Vector3(44, 2.2, -8), Vector3(20, 5, -36), 80.0],
	"far": [Vector3(44, 2.2, 90), Vector3(44, 6, -60), 70.0],
	"wall": [Vector3(-14, 2.2, -9), Vector3(-6, 3.4, -18), 70.0],
	"concrete": [Vector3(47, 2.2, 14), Vector3(56, 3.4, 20), 70.0],
}

var city: City
var cam: Camera3D
var eye_of: Camera3D

func _ready() -> void:
	var a: Dictionary = Game.args
	if a.has("boxes"):
		_boxes(str(a.boxes))
		return
	city = (load("res://city/city.tscn") as PackedScene).instantiate()
	city.still = not a.has("live")
	add_child(city)
	cam = Camera3D.new(); cam.far = 1500.0; cam.near = 0.08; cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(cam); cam.make_current()
	var list := []
	for v in str(a.get("views", "")).split(",", false): list.append([v] + VIEWS[v])
	var n := 0
	for c in str(a.get("cams", "")).split(";", false):
		var p := c.split(":"); var f := p[0].split_floats(","); var t := p[1].split_floats(",")
		list.append(["cam%d" % n, Vector3(f[0], f[1], f[2]), Vector3(t[0], t[1], t[2]), float(p[2]) if p.size() > 2 else 80.0]); n += 1
	for one in str(a.get("put", "")).split(";", false):
		var thing := (load("res://" + one.get_slice("@", 0)) as PackedScene).instantiate() as Node3D
		var f := one.get_slice("@", 1).split_floats(",")
		thing.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(float(one.get_slice("@", 2)))), Vector3(f[0], f[1], f[2]))
		add_child(thing)
		thing.reset_physics_interpolation()
		var eye := thing.get(&"cam") as Camera3D
		if eye:
			for i in 6: await get_tree().physics_frame
			cam.current = true
			var e := eye.global_transform
			list.append(["eye", e.origin, e.origin - e.basis.z * 5.0, eye.fov])
			eye_of = eye
	for i in int(a.get("warm", "0")): await get_tree().process_frame
	await _light(list, int(a.get("rounds", "3")), float(a.get("near", "0")), int(a.get("batch", "1500")))
	var tries: PackedStringArray = str(a.get("try", "")).split(";", false)
	if tries.is_empty(): tries = [""]
	for one in tries:
		var tag := one.get_slice(":", 0) if one != "" else ""
		for s in (one.get_slice(":", 1).split(",", false) if one != "" else PackedStringArray()): _tweak(s)
		for v in list: await _take(v, tag, int(a.get("frames", "2")))
	if a.has("break"):
		for b in str(a["break"]).split(";", false):
			var f := b.get_slice(":", 0).split_floats(",")
			Wreck.blast(Vector3(f[0], f[1], f[2]), float(b.get_slice(":", 1)), float(b.get_slice(":", 2)), 8.0)
		for i in int(a.get("after", "20")): await get_tree().physics_frame
		var light := LightVolume.now
		var n0 := 0
		while light and light.is_processing() and (not light.quiet or not light._torn.is_empty()) and n0 < 200:
			n0 += 1
			await get_tree().process_frame
		print("light quiet again after %d frames" % n0)
		for v in list: await _take(v, "broken", int(a.get("frames", "2")))
	if a.has("again"):
		await _again()
		for v in list: await _take(v, "again", int(a.get("frames", "2")))
	get_tree().quit()

## By building: twelve numbers for where a box stands, three for its size.
func _boxes(file: String) -> void:
	var all := {}
	for plan: CityPlan in CityPlans.all():
		var out := []
		all[plan.id] = out
		for part: CityPart in plan.parts:
			var p := CityKit.piece(part.piece)
			var t := plan.xf * part.xf
			for i in p.box_size.size():
				var q := t * p.box_xf[i]
				var b := q.basis.orthonormalized()
				var z := p.box_size[i]
				out.append([q.origin.x, q.origin.y, q.origin.z, b.x.x, b.x.y, b.x.z, b.y.x, b.y.y, b.y.z, b.z.x, b.z.y, b.z.z, z.x, z.y, z.z])
	FileAccess.open(file, FileAccess.WRITE).store_string(JSON.stringify(all))
	get_tree().quit()

## Starting over, as the game does it: the block goes away and is built again.
func _again() -> void:
	city.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	city = (load("res://city/city.tscn") as PackedScene).instantiate()
	add_child(city)
	var t0 := Time.get_ticks_msec()
	await LightVolume.wait()
	print("light right again after %.1f s (%d blocks)" % [(Time.get_ticks_msec() - t0) / 1000.0, LightVolume.now._moved.size()])

func _take(v: Array, tag: String, frames: int) -> void:
	(eye_of if v[0] == "eye" else cam).make_current()
	cam.global_position = v[1]; cam.fov = v[3]
	cam.look_at(v[2], Vector3.UP if absf((v[2] - v[1]).normalized().y) < 0.99 else Vector3.FORWARD); cam.reset_physics_interpolation()
	for i in frames: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s_%s%s.jpg" % [Game.args.get("out", "/tmp/look"), v[0], "" if tag == "" else "_" + tag], 0.92)
	print(v[0], " ", tag, "  draw calls ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), "  at ", Time.get_ticks_msec() / 1000.0)

## The light volume works itself out over some frames: waits for so many rounds of it.
func _light(list: Array, rounds: int, r: float, batch: int) -> void:
	await get_tree().process_frame
	var light := LightVolume.now
	if light == null or not light.is_processing(): return
	var t0 := Time.get_ticks_msec()
	light._measure = false
	if Game.args.has("light"):
		for one in str(Game.args.light).split(";", false) if str(Game.args.light).contains("=") else []: light.set(one.get_slice("=", 0), str_to_var(one.get_slice("=", 1)))
		var world := light._world()
		RenderingServer.call_on_render_thread(func() -> void: light._rd.buffer_update(light._buf[&"world"], 0, world.size(), world))
	light._batch = batch
	light._per_frame = batch
	if r <= 0.0:
		while light._sweep_round < rounds: await get_tree().process_frame
	else:
		light._sweep_round = 99
		for v: Array in list:
			for b in LightVolume._blocks_in(AABB(v[1] - Vector3.ONE * r, Vector3.ONE * r * 2.0)):
				light._rounds[b] = 0
				light._line_up(b, 0)             # its place in the queue is how many rounds it has had
		await get_tree().process_frame
		while range(rounds).any(func(i: int) -> bool: return not light._queue[i].is_empty()): await get_tree().process_frame
		if not Game.args.has("live"):
			for i in LightVolume.RINGS: light._queue[i] = PackedInt32Array()
			light._waits.fill(0)
	light.settled = true
	light._show(1.0)
	print("light: %d rounds in %.1f s" % [rounds, (Time.get_ticks_msec() - t0) / 1000.0])

func _tweak(s: String) -> void:
	var key := s.get_slice("=", 0).strip_edges(); var v: Variant = str_to_var(s.get_slice("=", 1).replace("|", ","))
	var where := key.get_slice(".", 0); var what := key.substr(where.length() + 1)
	match where:
		"sun": (get_tree().get_first_node_in_group(&"sun") as Node).set(what, v)
		"env": _env().set(what, v)
		"vp": get_viewport().set(what, v)
		"sky": (_env().sky.sky_material as ShaderMaterial).set_shader_parameter(what, v)
		"air": ((city.find_children("DustyAir", "FogVolume", true, false)[0] as FogVolume).material as ShaderMaterial).set_shader_parameter(what, v)
		"solid": CityMats.solid().set_shader_parameter(what, v)
		"glass": CityMats.glass().set_shader_parameter(what, v)
		"atlas": RenderingServer.directional_shadow_atlas_set_size(int(v), true)
		"filter": RenderingServer.directional_soft_shadow_filter_set_quality(int(v))
		"global": RenderingServer.global_shader_parameter_set(what, v)
		"eye": _eye().set(what, v)

func _eye() -> CameraAttributesPractical:
	var w := city.find_children("*", "WorldEnvironment", true, false)[0] as WorldEnvironment
	if w.camera_attributes == null: w.camera_attributes = CameraAttributesPractical.new()
	return w.camera_attributes

func _env() -> Environment:
	return (city.find_children("*", "WorldEnvironment", true, false)[0] as WorldEnvironment).environment
