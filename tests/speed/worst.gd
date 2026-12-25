extends Node3D
## The worst the game can ask of a machine, the same each time: the real block, eight robots
## round the exo, one building down, then half the block, then a tornado of loose cars, then
## everything lying about. Prints a table: a row for each of these, and what the slowest
## pictures had in them.
##   here, scripts and physics:  bash tests/speed/worst.sh
##   on the laptop:              powershell -ExecutionPolicy Bypass -File scripts\worst.ps1
## --only=stand,robots,one,half,storm,rest   --secs=0.5 (all times by half)   --out=file.json
## --profile   what each script function costs in every row (needs -d on the command line)

const CARS := 40
const KINDS: Array[StringName] = [&"bulwark", &"paver", &"hive_truck", &"kites", &"balloonist", &"hornet", &"magpie", &"landlord"]
const STEPS := {                      # name: [what it says in the table, seconds]
	&"stand": ["The block stands", 4.0],
	&"robots": ["Eight robots round the exo", 8.0],
	&"one": ["One building falls", 9.0],
	&"half": ["Half the block falls", 10.0],
	&"storm": ["A tornado of 40 cars", 7.0],
	&"rest": ["Everything lies about", 8.0],
}

var clock := SpeedClock.new()
var cam := Camera3D.new()
var rows: Array[Dictionary] = []
var step: StringName
var t := 0.0                          ## Seconds of the step, by ticks.
var _cars: Array[RigidBody3D] = []
var _whirl := false
var _scale := 1.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	seed(7)
	_scale = float(Game.args.get("secs", "1"))
	Quality.hold = true
	if not Game.headless:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		Engine.max_fps = 0
	Game.arena = self
	var t0 := Time.get_ticks_msec()
	add_child((load("res://city/city.tscn") as PackedScene).instantiate())
	for i in 4:
		await get_tree().process_frame
	if Fx.has_method(&"warm_up"):
		await Fx.call(&"warm_up")
	cam.fov = 80.0
	cam.far = 900.0
	add_child(cam)
	cam.make_current()
	add_child(clock)
	_enter_exo()
	print("%s, %s, %s, picture %s" % [OS.get_processor_name(), RenderingServer.get_video_adapter_name(), get_window().size, Quality.title()])
	for i in 60:
		await get_tree().physics_frame
	print("ready after %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	print("%-28s %6s | %-20s | %-20s | %-20s | %-20s | %-14s | %s" % ["ms: usual, 1 in 100, worst", "fps", "a picture", "scripts a tick", "physics a tick", "_process", "card", "draws, M triangles, moving of loose, shaders late"])
	var only := str(Game.args.get("only", "")).split(",", false)
	for s: StringName in STEPS:
		if only.is_empty() or only.has(String(s)):
			await _run(s)
	_report()
	get_tree().quit()

func _enter_exo() -> void:
	if not ResourceLoader.exists("res://exo/exo.tscn"):
		return
	var e: Node3D = (load("res://exo/exo.tscn") as PackedScene).instantiate()
	e.position = Vector3(2, 0.1, 46)
	add_child(e)
	e.set(&"no_harm", true)
	e.set(&"input_on", false)
	cam.make_current()

# ---------------------------------------------------------------- the steps

func _run(s: StringName) -> void:
	step = s
	t = 0.0
	call(&"_" + s)
	clock.clear()
	if Game.args.has("profile"):
		print("PROFILE %s" % s)
		EngineDebugger.profiler_enable(&"scripts", true)
	var n := int(float(STEPS[s][1]) * 60.0 * _scale)
	for i in n:
		await get_tree().physics_frame
		t += 1.0 / 60.0
		if i % 15 == 0:
			clock.count()
		if _whirl:
			_spin()
	if Game.args.has("profile"):
		EngineDebugger.profiler_enable(&"scripts", false)
	_whirl = false
	var f := clock.column(SpeedClock.FRAME)
	var card := clock.column(SpeedClock.CARD)
	var r := {"step": s, "fps": snappedf(1000.0 / maxf(SpeedClock.mean(f), 0.001), 0.1), "frame": SpeedClock.spread(f), "scripts": SpeedClock.spread(clock.scripts),
		"physics": SpeedClock.spread(clock.physics), "process": SpeedClock.spread(clock.column(SpeedClock.PROCESS)), "card": SpeedClock.spread(card),
		"scripts_mean": SpeedClock.mean(clock.scripts), "physics_mean": SpeedClock.mean(clock.physics),
		"draws": clock.draws_most, "tris": clock.tris_most, "awake": clock.awake_most, "loose": clock.loose_most, "late": clock.late_shaders, "slow": clock.slow()}
	rows.append(r)
	var three := func(a: Array) -> String: return "%5.1f %6.1f %7.1f" % a
	print("%-28s %6.1f | %s | %s | %s | %s | %5.1f %6.1f   | %d, %.2f, %d of %d, %d" % [STEPS[s][0], r.fps, three.call(r.frame), three.call(r.scripts), three.call(r.physics), three.call(r.process),
		r.card[0], r.card[1], r.draws, r.tris / 1e6, r.awake, r.loose, r.late])

func _stand() -> void:
	pass

func _robots() -> void:
	for i in KINDS.size():
		if not ResourceLoader.exists(Game.ROBOTS[KINDS[i]]):
			continue
		var a := i * TAU / KINDS.size()
		var up := 26.0 if KINDS[i] in [&"kites", &"balloonist", &"hornet", &"magpie"] else 0.2
		if KINDS[i] == &"landlord":
			Game.spawn(KINDS[i], Vector3(-6, 0.1, 22))
		else:
			Game.spawn(KINDS[i], Vector3(2, up, 46) + Vector3(cos(a), 0, sin(a)) * 26.0)

func _one() -> void:
	_fell(&"exchange")

func _half() -> void:
	_fell(&"tower")
	_fell(&"halden")

## Takes the ground floor's supports away on the side that faces the square.
func _fell(id: StringName) -> void:
	for b in Wreck.houses.duplicate():
		if b.plan == null or b.plan.id != id:
			continue
		var m: Transform3D = b.global_transform
		var toward := m.affine_inverse() * Vector3.ZERO
		toward.y = 0.0
		toward = toward.normalized()
		var low: int = b._levels[0]
		var list: Array = []
		for p in b.count:
			if b.level[p] == low and (b.role[p] == Breakable.COLUMN or b.role[p] == Breakable.WALL or b.role[p] == Breakable.CORE):
				list.append([b.box[p].get_center().dot(toward), p])
		list.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
		for i in ceili(list.size() * 0.62):
			var c: Vector3 = b.box[list[i][1]].get_center()
			Wreck.hit(m * c, m.basis * toward, 900.0, 1.8)

func _storm() -> void:
	for i in CARS:
		var a := i * TAU / 10.0
		var b := RigidBody3D.new()
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(1.9, 1.4, 4.4)
		cs.shape = box
		b.add_child(cs)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = box.size
		mi.mesh = bm
		b.add_child(mi)
		b.mass = 1300.0
		b.position = Vector3(cos(a) * (12.0 + i % 3), 4.0 + 3.0 * (i / 10), sin(a) * (12.0 + i % 3))
		b.rotation = Vector3(0, -a, 0)
		add_child(b)
		Wreck.adopt(b, &"metal")
		_cars.append(b)
	_whirl = true

## The cars and whatever small lies in reach go round and round: nothing falls asleep.
func _spin() -> void:
	for b in _cars:
		if is_instance_valid(b):
			_pull(b)
	for d in Wreck.live:
		if d.mass < 2500.0 and Vector2(d.global_position.x, d.global_position.z).length() < 34.0:
			_pull(d)

func _pull(b: RigidBody3D) -> void:
	var p := b.global_position
	var flat := Vector3(p.x, 0, p.z)
	var r := maxf(flat.length(), 1.0)
	var round_ := Vector3(-flat.z, 0, flat.x) / r
	var want := round_ * 17.0 - flat / r * clampf((r - 13.0) * 1.6, -9.0, 9.0) + Vector3.UP * clampf((9.0 - p.y) * 1.2, -5.0, 7.0)
	b.sleeping = false
	b.apply_central_force((want - b.linear_velocity).limit_length(14.0) * b.mass * 3.0)

func _rest() -> void:
	pass

# ---------------------------------------------------------------- the eye and the report

const EYES := {                       # from, looks at
	&"stand": [Vector3(4, 1.9, 62), Vector3(0, 16, -30)],
	&"robots": [Vector3(6, 6, 66), Vector3(2, 4, 40)],
	&"one": [Vector3(4, 1.9, 40), Vector3(-6, 14, -40)],
	&"half": [Vector3(-2, 2.4, 52), Vector3(0, 22, -40)],
	&"storm": [Vector3(0, 1.9, 34), Vector3(0, 9, 0)],
	&"rest": [Vector3(26, 20, 60), Vector3(-6, 2, -20)],
}

func _process(_dt: float) -> void:
	if step == &"":
		return
	var e: Array = EYES[step]
	var sway := sin(t * 0.7) * 0.35
	cam.global_position = e[0]
	cam.look_at(e[0] + ((e[1] - e[0]) as Vector3).rotated(Vector3.UP, sway))

func _report() -> void:
	print("\nThe slowest pictures:")
	for r in rows:
		for s: String in r.slow:
			print("  %-28s %s" % [STEPS[r.step][0], s])
	if Game.args.has("out"):
		var f := FileAccess.open(str(Game.args.out), FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify({"gpu": RenderingServer.get_video_adapter_name(), "cpu": OS.get_processor_name(), "picture": Quality.title(), "rows": rows}, " "))
			f.close()
