extends Node3D
## Measures frame times and writes them to a file. Runs on the machine with the graphics card:
##   scripts\bench.ps1 --scene=res://flow/main.tscn --sweep
## --scene=res://...   what to measure; without it a made-up block of boxes (--parts=4500 --loose=250)
## --seconds=4         per step        --sweep   also each picture setting on its own
## --size=1920x1080    --out=file.json (default user://bench.json)   --shots=folder for pictures
## A scene can bring its own camera path: a method `bench_path(t: float) -> Transform3D`, t 0..1.
## With the city in it, the camera flies from the start roof through the square, under the rail,
## through the station, past the tower and the crane, and back (TOUR).

const TOUR: Array[Vector3] = [Vector3(72, 26, -72), Vector3(46, 16, -46), Vector3(26, 3.0, -8), Vector3(2, 2.6, 14), Vector3(-6, 3.0, -14),
	Vector3(-20, 14, -52), Vector3(-44, 30, -40), Vector3(-46, 46, 6), Vector3(-30, 24, 56), Vector3(4, 8, 66), Vector3(40, 10, 44), Vector3(46, 30, -10)]

var seconds := 4.0
var rows: Array[Dictionary] = []
var cam: Camera3D
var env: Environment
var sun: DirectionalLight3D
var subject: Node3D
var vp: RID

func _ready() -> void:
	var a: Dictionary = Game.args
	seconds = float(a.get("seconds", "4"))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var size := str(a.get("size", "1920x1080")).split("x")
	get_window().mode = Window.MODE_FULLSCREEN if a.has("full") else Window.MODE_WINDOWED
	get_window().size = Vector2i(int(size[0]), int(size[1]))
	vp = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	print("GPU ", RenderingServer.get_video_adapter_name(), " | ", RenderingServer.get_video_adapter_api_version(),
		" | CPU ", OS.get_processor_name(), " x", OS.get_processor_count(), " | ", OS.get_name(), " | window ", get_window().size)
	if a.has("scene"):
		subject = (load(str(a.scene)) as PackedScene).instantiate()
	else:
		subject = _made_up(int(a.get("parts", "4500")), int(a.get("loose", "250")), a.has("multi"))
	add_child(subject)
	Game.arena = subject
	await get_tree().process_frame
	cam = Camera3D.new()
	cam.fov = 70.0
	cam.far = 900.0
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(cam)
	cam.make_current()
	var we := _find(subject, "WorldEnvironment") as WorldEnvironment
	env = we.environment if we else null
	sun = get_tree().get_first_node_in_group(&"sun") as DirectionalLight3D
	await _measure("warm up", 3.0)
	rows.clear()
	await _measure("as it is", seconds)
	if a.has("sweep") and env:
		await _sweep()
	_write(str(a.get("out", "user://bench.json")))
	get_tree().quit()

func _sweep() -> void:
	var was := {"ssao": env.ssao_enabled, "ssil": env.ssil_enabled, "sdfgi": env.sdfgi_enabled, "vol": env.volumetric_fog_enabled, "glow": env.glow_enabled, "ssr": env.ssr_enabled}
	for k in [["ssao_enabled", "ambient shadows (SSAO)"], ["ssil_enabled", "bounced light (SSIL)"], ["sdfgi_enabled", "global light (SDFGI)"], ["volumetric_fog_enabled", "light shafts (volumetric fog)"], ["glow_enabled", "glow"], ["ssr_enabled", "reflections (SSR)"]]:
		var before: bool = env.get(k[0])
		env.set(k[0], not before)
		await _measure(("+ " if not before else "- ") + k[1], seconds)
		env.set(k[0], before)
	var v := get_viewport()
	v.msaa_3d = Viewport.MSAA_2X
	await _measure("+ MSAA 2x", seconds)
	v.msaa_3d = Viewport.MSAA_DISABLED
	v.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA
	await _measure("SMAA instead of FXAA", seconds)
	v.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	v.use_taa = true
	await _measure("+ TAA", seconds)
	v.use_taa = false
	v.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
	v.scaling_3d_scale = 0.77
	await _measure("drawn at 77 percent (FSR 1)", seconds)
	v.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2
	await _measure("drawn at 77 percent (FSR 2)", seconds)
	v.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	v.scaling_3d_scale = 1.0
	if sun:
		sun.shadow_enabled = false
		await _measure("- sun shadows", seconds)
		sun.shadow_enabled = true
		for s in [2048, 8192]:
			RenderingServer.directional_shadow_atlas_set_size(s, true)
			await _measure("sun shadows at %d" % s, seconds)
		RenderingServer.directional_shadow_atlas_set_size(4096, true)

func _measure(what: String, secs: float) -> void:
	for i in 20:
		await get_tree().process_frame
	var times: Array[float] = []
	var gpu := 0.0
	var cpu := 0.0
	var phys := 0.0
	var draws := 0.0
	var tris := 0.0
	var t0 := Time.get_ticks_usec()
	var last := t0
	var n := 0
	while Time.get_ticks_usec() - t0 < secs * 1e6:
		_fly(float(Time.get_ticks_usec() - t0) / (secs * 1e6))
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		last = now
		n += 1
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()
		phys += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		tris += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	times.sort()
	var sum := 0.0
	for t in times:
		sum += t
	var row := {"what": what, "ms": snappedf(sum / n, 0.01), "fps": snappedf(1000.0 * n / sum, 0.1),
		"worst1_ms": snappedf(times[int(n * 0.99)], 0.01), "gpu_ms": snappedf(gpu / n, 0.01), "draw_cpu_ms": snappedf(cpu / n, 0.01),
		"physics_ms": snappedf(phys / n, 0.01), "draws": int(draws / n), "tris": int(tris / n),
		"vram_mb": int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0),
		"awake": _awake()}
	rows.append(row)
	print("%-34s %6.2f ms %6.1f fps | worst 1%% %6.2f | gpu %6.2f | draw cpu %5.2f | physics %5.2f | draws %5d | tris %8d | vram %d MB | awake %d" % [what, row.ms, row.fps, row.worst1_ms, row.gpu_ms, row.draw_cpu_ms, row.physics_ms, row.draws, row.tris, row.vram_mb, row.awake])
	if Game.args.has("shots"):
		var img := get_viewport().get_texture().get_image()
		img.save_jpg(str(Game.args.shots).path_join("%02d.jpg" % rows.size()), 0.85)

## Loose bodies that are moving (Jolt does not fill in Godot's own counter).
func _awake() -> int:
	var k := 0
	for b in get_tree().get_nodes_in_group(&"loose"):
		if b is RigidBody3D and not b.sleeping and not b.freeze:
			k += 1
	return k

func _fly(t: float) -> void:
	if not cam.current:              # the game brings a camera of its own
		cam.make_current()
	if subject.has_method(&"bench_path"):
		cam.global_transform = subject.call(&"bench_path", t)
		return
	if is_instance_valid(Game.city):
		cam.global_position = _tour(t)
		var ahead := _tour(t + 0.03) - cam.global_position
		if ahead.length() > 0.1:
			cam.look_at(cam.global_position + ahead)
		return
	var a := t * TAU
	cam.global_position = Vector3(cos(a) * 58.0, 6.0 + 14.0 * (0.5 - 0.5 * cos(a * 2.0)), sin(a) * 58.0)
	cam.look_at(Vector3(0, 12, 0))

func _tour(t: float) -> Vector3:
	var n := TOUR.size()
	var f := fposmod(t, 1.0) * n
	var i := int(f)
	return TOUR[i].cubic_interpolate(TOUR[(i + 1) % n], TOUR[(i - 1 + n) % n], TOUR[(i + 2) % n], f - i)

func _write(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		print("could not write ", path)
		return
	f.store_string(JSON.stringify({"gpu": RenderingServer.get_video_adapter_name(), "cpu": OS.get_processor_name(), "size": str(get_window().size), "rows": rows}, "  "))
	f.close()
	print("wrote ", ProjectSettings.globalize_path(path))

func _find(n: Node, type: String) -> Node:
	if n.is_class(type):
		return n
	for c in n.get_children():
		var r := _find(c, type)
		if r:
			return r
	return null

## A block of boxes with about the numbers the real one will have.
func _made_up(parts: int, loose: int, multi: bool) -> Node3D:
	var root := Node3D.new()
	var y: Node3D = (load("res://core/standins/yard.gd") as GDScript).new()
	y.set(&"with_exo", false)
	root.add_child(y)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var meshes: Array[Mesh] = []
	for i in 40:
		var m := BoxMesh.new()
		m.size = [Vector3(6.6, 0.45, 6.6), Vector3(6.4, 4.0, 0.3), Vector3(0.8, 4.1, 0.8), Vector3(3.0, 2.0, 0.2)][i % 4] * rng.randf_range(0.92, 1.0)
		m.subdivide_width = 3
		m.subdivide_height = 3
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color.from_hsv(rng.randf_range(0.05, 0.12), 0.12, rng.randf_range(0.5, 0.8))
		mat.roughness = 0.85
		m.material = mat
		meshes.append(m)
	var spots: Array[Array] = []
	for i in meshes.size():
		spots.append([])
	for i in parts:
		var b := i % 5
		var c := Vector3([-48, 48, -52, 50, 0][b], 0, [-44, -50, 46, 44, -70][b])
		var p := c + Vector3(rng.randi_range(-3, 3) * 6.6, rng.randi_range(0, 11) * 4.6 + 2.3, rng.randi_range(-3, 3) * 6.6)
		spots[i % 40].append(Transform3D(Basis(Vector3.UP, PI * 0.5 * rng.randi_range(0, 3)), p))
	for i in meshes.size():
		if multi:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = meshes[i]
			mm.instance_count = spots[i].size()
			for k in spots[i].size():
				mm.set_instance_transform(k, spots[i][k])
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			root.add_child(mi)
		else:
			for t: Transform3D in spots[i]:
				var mi := MeshInstance3D.new()
				mi.mesh = meshes[i]
				mi.transform = t
				root.add_child(mi)
	for i in loose:
		var b := RigidBody3D.new()
		var s := Vector3(rng.randf_range(0.6, 2.2), rng.randf_range(0.4, 1.4), rng.randf_range(0.6, 2.2))
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = s
		cs.shape = bs
		b.add_child(cs)
		var mi := MeshInstance3D.new()
		mi.mesh = meshes[i % 40]
		mi.scale = s / (meshes[i % 40] as BoxMesh).size
		b.add_child(mi)
		b.mass = s.x * s.y * s.z * 1200.0
		b.can_sleep = false          # the worst case: everything stays awake
		b.add_to_group(&"loose")
		b.position = Vector3(rng.randf_range(-14, 14), rng.randf_range(2, 60), rng.randf_range(-14, 14))
		root.add_child(b)
	return root
