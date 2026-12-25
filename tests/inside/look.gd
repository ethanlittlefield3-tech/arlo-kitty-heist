extends Node3D
## Pictures of every thing that stands in the rooms, in rows, a picture a row:
##   ... res://tests/inside/look.tscn -- --out=/tmp/kit [--rows=0,1,2] [--far] [--only=sofa,desk]
## --far: the plain boxes they are from afar.

const WIDE := 15.0

func _ready() -> void:
	var a: Dictionary = Game.args
	add_child(CitySky.new())
	var floor_ := MeshInstance3D.new(); var m := CityMesher.new(); m.mat(&"tiles", CityKit.PALE).box(Vector3(0, -0.1, 0), Vector3(400, 0.2, 400), 0.0); floor_.mesh = m.mesh(); add_child(floor_)
	var rows: Array[Array] = [[]]; var x := 0.0; var only := str(a.get("only", "")).split(",", false)
	for id: StringName in InsideKit.kinds():
		if not only.is_empty() and not String(id) in only: continue
		var k := InsideKit.kind(id); var box := k.mesh.get_aabb(); var w := maxf(box.size.x, box.size.z * 0.6) + 0.5
		if x + w > WIDE: rows.append([]); x = 0.0
		rows[-1].append([k, x + w / 2]); x += w
	for r in rows.size():
		var end: float = rows[r][-1][1] + 0.5
		for q in rows[r]:
			var k: InsideKind = q[0]; var y := 0.0
			match k.hold:
				InsideKind.TOP: y = 0.7
				InsideKind.WALL: y = 1.6
				InsideKind.CEILING: y = 4.1
			if k.is_bit: y = 0.25
			var at := Transform3D(Basis(Vector3.UP, 0.45), Vector3(q[1] - end / 2, y, -r * 30.0))
			if a.has("far"):
				for i in k.stand.size():
					var b := MeshInstance3D.new(); var s := StandardMaterial3D.new(); s.albedo_color = k.stand_tint[i] * 0.6; var c := BoxMesh.new(); c.material = s; b.mesh = c; add_child(b); b.global_transform = at * k.stand[i]
			else:
				var n := MeshInstance3D.new(); n.mesh = k.mesh; add_child(n); n.global_transform = at; n.set_instance_shader_parameter(&"own_space", 1.0)
	var cam := Camera3D.new(); cam.far = 60.0; cam.fov = 50.0; cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; add_child(cam); cam.make_current()
	var want := str(a.get("rows", "")).split(",", false)
	for r in rows.size():
		if not want.is_empty() and not str(r) in want: continue
		cam.global_position = Vector3(0, 2.6, -r * 30.0 + 9.4); cam.look_at(Vector3(0, 1.35, -r * 30.0)); cam.reset_physics_interpolation()
		for i in 2: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s_%d.jpg" % [a.get("out", "/tmp/kit"), r], 0.88)
		print(r, ": ", " ".join(rows[r].map(func(q: Array) -> String: return q[0].id)))
	get_tree().quit()
