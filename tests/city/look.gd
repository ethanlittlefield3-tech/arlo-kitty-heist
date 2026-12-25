extends Node3D
## Pictures of the block from many places in one go (slow machines: one start, many views).
##   ... res://tests/city/look.tscn -- --views=square,start --out=/tmp/look --size=960x540
## A view is a name below, or x,y,z:x,y,z:fov joined with ; in --cams=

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
}

func _ready() -> void:
	var a: Dictionary = Game.args
	var city: City = (load("res://city/city.tscn") as PackedScene).instantiate()
	city.still = not a.has("live")
	add_child(city)
	var cam := Camera3D.new(); cam.far = 1500.0; cam.near = 0.08; cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(cam); cam.make_current()
	var list := []
	for v in str(a.get("views", "")).split(",", false): list.append([v] + VIEWS[v])
	var n := 0
	if a.has("touch"):                                       # --touch=x,y,z: a ring on the field there
		var q := str(a.touch).split_floats(","); city.field.touch(Vector3(q[0], q[1], q[2]), 1.6)
		for i in 3: await get_tree().process_frame
	if a.has("open"): city.field.open(float(a.open))
	if a.has("scare"):                                       # --scare=1.5: the birds go up, the pictures begin after so many seconds
		for f in (city.find_child("Life", true, false) as CityLife).flocks: f.scare(f._mid, 60.0)
		await get_tree().create_timer(float(a.scare)).timeout
	var no := str(a.get("no", "")).split(",", false)         # --no=shadow,Cars,Things,street: what to leave out, for counting
	for x in no:
		if x == "shadow":
			for l in city.find_children("*", "DirectionalLight3D", true, false): (l as DirectionalLight3D).shadow_enabled = false
		elif city.get_node_or_null(NodePath(x)): (city.get_node(NodePath(x)) as Node3D).visible = false
	for c in str(a.get("cams", "")).split(";", false):
		var p := c.split(":"); var f := p[0].split_floats(","); var t := p[1].split_floats(",")
		list.append(["cam%d" % n, Vector3(f[0], f[1], f[2]), Vector3(t[0], t[1], t[2]), float(p[2]) if p.size() > 2 else 80.0]); n += 1
	for v in list:
		cam.global_position = v[1]; cam.fov = v[3]
		var up := Vector3.UP if absf((v[2] - v[1]).normalized().y) < 0.99 else Vector3.FORWARD
		cam.look_at(v[2], up); cam.reset_physics_interpolation()
		for i in int(a.get("frames", "2")): await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s_%s.jpg" % [a.get("out", "/tmp/look"), v[0]], 0.9)
		print(v[0], "  draw calls ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), "  triangles ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), "  at ", Time.get_ticks_msec() / 1000.0)
	get_tree().quit()
