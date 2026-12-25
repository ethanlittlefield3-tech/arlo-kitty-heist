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
	if a.has("lod"): get_viewport().mesh_lod_threshold = float(a.lod)      # --lod=0: every shape in full, however far; 4: simple ones early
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
	if a.has("bang"):                                        # --bang=x,y,z,reach,age: the wave of a bang, so many seconds after it
		var q := str(a.bang).split_floats(","); CityWind.blow(Vector3(q[0], q[1], q[2]), q[3]); CityWind.tick(q[4]); (city.find_child("Life", true, false) as Node).set_process(false)
	if a.has("casts"): casts(city, true)                           # --casts: what the sun has to draw, biggest first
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
		if a.has("cost"): cost(cam, int(a.get("top", "30")))
		if a.has("without"): await left_out(city)
	get_tree().quit()

## --without: what each part of the city costs this view, by leaving it out for a picture: seen and shadow triangles, draw calls.
func left_out(city: City) -> void:
	var vp := get_viewport(); var rows := []; var kinds := [Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_TYPE_SHADOW]
	var all := kinds.map(func(t: int) -> int: return vp.get_render_info(t, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)); var calls := vp.get_render_info(kinds[0], Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
	for c in city.get_children() + get_tree().root.get_children():
		if not c is Node3D or not (c as Node3D).visible or c == self or c.name == &"Sky": continue
		(c as Node3D).visible = false
		for i in 2: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		rows.append([all[0] - vp.get_render_info(kinds[0], Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME), all[1] - vp.get_render_info(kinds[1], Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME), calls - vp.get_render_info(kinds[0], Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME), c.name])
		(c as Node3D).visible = true
	rows.sort_custom(func(x: Array, y: Array) -> bool: return x[0] + x[1] > y[0] + y[1])
	print("   all: seen %d, shadow %d, calls %d" % [all[0], all[1], calls])
	for r in rows: if r[0] + r[1] > 1500: print("   %8d seen %8d shadow %4d calls  %s" % r)

## --cost: what this view draws, by kind of piece, most triangles first. Shadows are counted by the engine alone.
func cost(cam: Camera3D, top: int) -> void:
	var vp := get_viewport()
	for t: Array in [["seen", Viewport.RENDER_INFO_TYPE_VISIBLE], ["shadow", Viewport.RENDER_INFO_TYPE_SHADOW]]:
		print("   ", t[0], "  ", vp.get_render_info(t[1], Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME), " calls  ", vp.get_render_info(t[1], Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME), " triangles")
	var planes := cam.get_frustum(); var by := {}; var groups := {}; var all := 0
	for g: GeometryInstance3D in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		if not g.is_visible_in_tree() or g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: continue
		var n := 0
		if g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh:
			var mm := (g as MultiMeshInstance3D).multimesh; n = tris(mm.mesh) * (mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count)
		elif g is MeshInstance3D: n = tris((g as MeshInstance3D).mesh)
		if n == 0: continue
		var box := g.global_transform * g.get_aabb(); var mid := box.get_center()
		if g.visibility_range_end > 0.0 and cam.global_position.distance_to(mid) > g.visibility_range_end: continue
		var out := false
		for p in planes:
			if p.distance_to(box.get_support(-p.normal)) > 0.0: out = true; break
		if out: continue
		var path := str(get_path_to(g)).split("/"); var house := "/".join(path.slice(0, 2)); var key := house + " " + (path[-1] if path.size() > 2 else "")
		by[key] = by.get(key, 0) + n; groups[house] = groups.get(house, 0) + n; all += n
	print("   counted here: ", all)
	for d: Dictionary in [groups, by]:
		var keys := d.keys(); keys.sort_custom(func(x: String, y: String) -> bool: return d[x] > d[y])
		for k in keys.slice(0, top): print("   %8d  %s" % [d[k], k])

static func tris(m: Mesh) -> int:
	var n := 0
	if m == null: return 0
	for i in m.get_surface_count():
		if m is ArrayMesh: n += ((m as ArrayMesh).surface_get_array_index_len(i) if (m as ArrayMesh).surface_get_array_index_len(i) > 0 else (m as ArrayMesh).surface_get_array_len(i)) / 3
		else: n += (m.surface_get_arrays(i)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	return n

func _surfaces(g: GeometryInstance3D) -> int:
	var m: Mesh = (g as MultiMeshInstance3D).multimesh.mesh if g is MultiMeshInstance3D else ((g as MeshInstance3D).mesh if g is MeshInstance3D else null)
	return m.get_surface_count() if m else 1

func casts(root: Node, a_top := false) -> void:
	var by := {}; var all := 0; var seen_all := 0
	for g: GeometryInstance3D in root.find_children("*", "GeometryInstance3D", true, false):
		var n := 0; var what := ""
		if g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh: var mm := (g as MultiMeshInstance3D).multimesh; n = tris(mm.mesh) * mm.instance_count; what = "x%d" % mm.instance_count
		elif g is MeshInstance3D: n = tris((g as MeshInstance3D).mesh)
		seen_all += n if g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY else 0
		if g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or n == 0: continue
		var path := str(root.get_path_to(g)).split("/"); var key := path[0] if a_top else "/".join(path.slice(0, 2))
		var q: Array = by.get(key, [0, 0, what]); q[0] += n; q[1] += _surfaces(g); by[key] = q; all += n
	var keys := by.keys(); keys.sort_custom(func(x: String, y: String) -> bool: return by[x][0] > by[y][0])
	print("CASTS ", all, " of ", seen_all, " seen")
	for k in keys.slice(0, 45): print("  %8d  %3d draws  %s %s" % [by[k][0], by[k][1], k, by[k][2]])
