extends Node
## Is anything still made while somebody plays? Starts the real game, then does each thing for the
## first time and says how many shaders had to be made for it at that moment: each one is a
## hitch. (Those made in the background afterwards, to draw faster, are none.) Needs a picture,
## drawn in software here:
##   bash tests/speed/late.sh            (about a minute)
##   --only=landlord,spike               --cold (without the warming up, to compare)

var rows: Array[Array] = []
var _cam: Camera3D

func _ready() -> void:
	name = "Late"
	_go.call_deferred()

func _go() -> void:
	get_parent().remove_child(self)
	get_tree_root().add_child(self)
	Game.next_mode = &"title"
	get_tree().change_scene_to_file("res://flow/main.tscn")
	var t0 := Time.get_ticks_msec()
	var main: Node = null
	var n := 0
	while true:
		var t1 := Time.get_ticks_msec()
		await get_tree().process_frame
		n += 1
		_new_looks()
		if Game.args.has("tell"):
			print("  picture %d behind the cover took %d ms; %s" % [n, Time.get_ticks_msec() - t1, _all()])
		main = get_tree().current_scene
		if main and n > 6 and not main.get_children().any(func(c: Node) -> bool: return c is CanvasLayer and c.layer == 90):
			break                       # the cover is gone
		if Time.get_ticks_msec() - t0 > 200000:
			print("FAIL  the game never came out from behind its cover")
			get_tree().quit(1)
			return
	print("ready after %.1f s; behind the cover: %s" % [Time.get_ticks_msec() / 1000.0, _all()])
	if not is_instance_valid(Game.exo):
		await _try("start", func() -> void: main.call(&"_play", &"free"))
	var exo := Game.exo
	exo.set(&"no_harm", true)
	# The city was drawn behind the cover; without it each picture here takes a quarter of the time.
	for h in Wreck.houses:
		h.visible = false
	if is_instance_valid(Game.city) and Game.city is Node3D:
		(Game.city as Node3D).visible = false
	await _frames(1)
	var front := func(d: float, up := 0.0) -> Vector3: return exo.global_position - exo.global_basis.z * d + Vector3.UP * up
	for k: StringName in Game.ROBOTS:
		if ResourceLoader.exists(Game.ROBOTS[k]):
			var r: Array = []
			await _try(String(k), func() -> void: r.append(Game.spawn(k, front.call(24.0, 1.0))))
			if not r.is_empty():
				r[0].queue_free()
				await _frames(1)
	for a: StringName in [&"pile", &"plate", &"grapple", &"tether", &"puck", &"resonator", &"palm", &"thrust", &"jump"]:
		await _try("button " + String(a), func() -> void: Input.action_press(a), 6)
		Input.action_release(a)
		await _frames(2)
	await _try("something breaks", func() -> void: Wreck.blast(front.call(3.0), 7.0, 500.0), 6)
	await _try("a car goes up", func() -> void: _car(), 6)
	for c: StringName in [&"driver_hit", &"thrust_burst", &"wall_break", &"glass_break", &"collapse", &"blast", &"tank_burst", &"robot_die", &"rocket_blast", &"crush_ring", &"car_blast"]:
		await _try("effect " + String(c), func() -> void: Fx.play(c, front.call(8.0, 2.0), 1.5), 3)
	await _try("pause", func() -> void: Menu.call(&"pause"), 2)
	var all := 0
	for r in rows:
		all += r[1]
	print("%s  Nothing is made while somebody plays (%d shaders made late)" % ["PASS" if all == 0 else "FAIL", all])
	get_tree().quit(0 if all == 0 else 1)

func get_tree_root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root

func _car() -> void:
	for b in get_tree().get_nodes_in_group(&"loose"):
		if b.has_method(&"take_hit") and b is RigidBody3D and b.mass > 700.0:
			b.global_position = Game.exo.global_position - Game.exo.global_basis.z * 10.0 + Vector3.UP
			b.call(&"take_hit", Hit.make(Hit.BLAST, 400.0, b.global_position, Vector3.UP))
			return

func _try(what: String, does: Callable, frames := 3) -> void:
	var only := str(Game.args.get("only", ""))
	if only != "" and what != "start":
		var on := false
		for o in only.split(","):
			on = on or what.contains(o)
		if not on:
			return
	_new_looks()
	var was := _parts()
	var had := _all()
	var t := Time.get_ticks_usec()
	does.call()
	var made := (Time.get_ticks_usec() - t) / 1000.0
	await _frames(frames)
	var n := _parts() - was
	rows.append([what, n])
	print("%-28s %3d shaders made, %6.1f ms to bring it in" % [what, n, made])
	if n > 0:
		print("      before: %s\n      after:  %s" % [had, _all()])
		for l in _new_looks():
			print("      " + l)

func _parts() -> int:
	var n := 0
	for k: RenderingServer.RenderingInfo in [RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH,
			RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW]:
		n += RenderingServer.get_rendering_info(k)
	return n

func _all() -> String:
	return "canvas %d, mesh %d, surface %d, draw %d, background %d" % [
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION)]

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

# ------------------------------------------------------------ what was new to look at

var _seen := {}

## Everything drawable in the world whose look (shader, kind of mesh, how it fades) was never
## there before. A new look is a new shader to make; the path says whose it is.
func _new_looks() -> PackedStringArray:
	var out := PackedStringArray()
	var todo: Array[Node] = [get_tree_root()]
	while not todo.is_empty():
		var n: Node = todo.pop_back()
		todo.append_array(n.get_children(true))
		if not n is GeometryInstance3D:
			continue
		var g := n as GeometryInstance3D
		var mesh: Mesh = null
		if g is MeshInstance3D:
			mesh = (g as MeshInstance3D).mesh
		elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh:
			mesh = (g as MultiMeshInstance3D).multimesh.mesh
		elif g is GPUParticles3D:
			mesh = (g as GPUParticles3D).draw_pass_1
		if mesh == null:
			continue
		for i in mesh.get_surface_count():
			var m: Material = g.material_override
			if m == null and g is MeshInstance3D:
				m = (g as MeshInstance3D).get_active_material(i)
			if m == null:
				m = mesh.surface_get_material(i)
			var over := g.material_overlay
			var fade := g.transparency > 0.0 or g.visibility_range_fade_mode == GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			var kind := "%d %d" % [(mesh as ArrayMesh).surface_get_format(i), (mesh as ArrayMesh).surface_get_primitive_type(i)] if mesh is ArrayMesh else mesh.get_class()
			for mat: Material in [m, over, m.next_pass if m else null]:
				if mat == null and mat != m:
					continue
				var key := "%s | %s | fade %s | %s" % [_shader(mat), kind, fade, "shadow" if g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF else "no shadow"]
				if not _seen.has(key):
					_seen[key] = true
					out.append("%s: %s" % [str(n.get_path()).right(90), key.left(150)])
	return out

func _shader(m: Material) -> String:
	if m == null:
		return "no material"
	if m is ShaderMaterial:
		return (m as ShaderMaterial).shader.resource_path if (m as ShaderMaterial).shader else "empty"
	var k := PackedStringArray()
	for p in m.get_property_list():
		if (p.type == TYPE_BOOL or (p.type == TYPE_INT and p.hint == PROPERTY_HINT_ENUM)) and not String(p.name).begins_with("resource"):
			var v: Variant = m.get(p.name)
			if v:
				k.append("%s=%d" % [p.name, int(v)])
	return "%s(%s)" % [m.get_class(), ",".join(k)]
