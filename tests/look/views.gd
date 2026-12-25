extends Node3D
## Pictures of the block for judging light and materials: many places and many settings in one start.
##   ... res://tests/look/views.tscn -- --views=square,street --out=/tmp/look --size=960x540
## --try="soft:sun.light_angular_distance=0.2,env.ssil_enabled=false;hard:sun.shadow_blur=0.3"
##     draws every view once for each named setting (sun., env., vp., solid., road., glass., sky.)
## --cams=x,y,z:x,y,z:fov;...   places of your own.  --live  with breaking buildings.  --frames=3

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

func _ready() -> void:
	var a: Dictionary = Game.args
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
	for i in int(a.get("warm", "0")): await get_tree().process_frame
	var tries: PackedStringArray = str(a.get("try", "")).split(";", false)
	if tries.is_empty(): tries = [""]
	for one in tries:
		var tag := one.get_slice(":", 0) if one != "" else ""
		for s in (one.get_slice(":", 1).split(",", false) if one != "" else PackedStringArray()): _tweak(s)
		for v in list:
			cam.global_position = v[1]; cam.fov = v[3]
			cam.look_at(v[2], Vector3.UP if absf((v[2] - v[1]).normalized().y) < 0.99 else Vector3.FORWARD); cam.reset_physics_interpolation()
			for i in int(a.get("frames", "2")): await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s_%s%s.jpg" % [a.get("out", "/tmp/look"), v[0], "" if tag == "" else "_" + tag], 0.92)
			print(v[0], " ", tag, "  draw calls ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), "  at ", Time.get_ticks_msec() / 1000.0)
	get_tree().quit()

func _tweak(s: String) -> void:
	var key := s.get_slice("=", 0).strip_edges(); var v: Variant = str_to_var(s.get_slice("=", 1).replace("|", ","))
	var where := key.get_slice(".", 0); var what := key.substr(where.length() + 1)
	match where:
		"sun": (get_tree().get_first_node_in_group(&"sun") as Node).set(what, v)
		"env": _env().set(what, v)
		"vp": get_viewport().set(what, v)
		"sky": (_env().sky.sky_material as ShaderMaterial).set_shader_parameter(what, v)
		"solid": CityMats.solid().set_shader_parameter(what, v)
		"glass": CityMats.glass().set_shader_parameter(what, v)
		"atlas": RenderingServer.directional_shadow_atlas_set_size(int(v), true)
		"filter": RenderingServer.directional_soft_shadow_filter_set_quality(int(v))
		"global": RenderingServer.global_shader_parameter_set(what, v)

func _env() -> Environment:
	return (city.find_children("*", "WorldEnvironment", true, false)[0] as WorldEnvironment).environment
