extends Node3D
## Cuts pieces of the city's kit and shows them close up: for the look of what is broken.
##   godot --path . res://destruction/test/cuts.tscn -- --pieces=ex_arch,ha_front --shots=/tmp/cut
## Left out: every third chunk, so that the insides show. --time only says how long the cutting takes.

func _ready() -> void:
	var a: Dictionary = Game.args
	Game.arena = self
	var city := (load("res://city/city.tscn") as PackedScene).instantiate()
	add_child(city)
	await get_tree().process_frame
	var ids := str(a.get("pieces", "ex_arch,ex_brick,col_concrete_460_95_95_fffbf4,ha_front")).split(",")
	if a.has("time"):
		var t := 0
		var worst := 0
		var name_ := &""
		var tris := 0
		for k: WreckPiece in Wreck._pieces.values():
			var w := WreckPiece.from_kit(CityKit.piece(k.id)) if CityKit.has(k.id) else null
			if w == null:
				continue
			w.read()
			var from := Time.get_ticks_usec()
			w.cut_up()
			var took := Time.get_ticks_usec() - from
			w.finish()
			t += took
			if w.chunk_mesh:
				for s in w.chunk_mesh.get_surface_count():
					tris += w.chunk_mesh.surface_get_array_index_len(s) / 3
			if took > worst:
				worst = took
				name_ = k.id
		print("CUT all of them: %.0f ms, the slowest %s %.0f ms, %d triangles" % [t / 1000.0, name_, worst / 1000.0, tris])
		get_tree().quit()
		return
	Wreck.prepare()
	var at := Vector3(0, 40, 0)
	var spot: PackedStringArray = str(a.get("spot", "0,60,10")).split(",")
	at = Vector3(float(spot[0]), float(spot[1]), float(spot[2]))
	var x := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = int(a.get("seed", "3"))
	for id in ids:
		var k: WreckPiece = Wreck._pieces[StringName(id)]
		var base := Wreck.take_chunks(k.n)
		var turn := deg_to_rad(float(a.get("turn", "25")))
		x += k.bounds.size.x * 0.5 + 0.8
		Wreck.add_cut(k, Transform3D(Basis(Vector3.UP, turn), at + Vector3(x - k.bounds.get_center().x, 0, 0)), Color.WHITE, base)
		x += k.bounds.size.x * 0.5 + 0.8
		for c in k.n:
			var gone := rng.randf() < float(a.get("gone", "0.4"))
			Wreck.set_chunk(base + c, 0, -1.0 if gone else 0.0, float(a.get("crack", "0.3")), 0.0)
	var cam := Camera3D.new()
	cam.fov = float(a.get("fov", "50"))
	add_child(cam)
	var mid := at + Vector3(x * 0.5, float(a.get("high", "2.4")), 0)
	cam.position = mid + Vector3(0, 0.6, float(a.get("away", "11")))
	cam.look_at(mid)
	cam.make_current()
	for i in 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	if a.has("shots"):
		get_viewport().get_texture().get_image().save_jpg("%s.jpg" % a.shots, 0.92)
	get_tree().quit()
