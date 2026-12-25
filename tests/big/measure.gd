extends Node3D
## How long each tick takes while big things move, in the real city, without a window:
##   tools/godot/godot --headless --path . --fixed-fps 60 res://tests/big/measure.tscn -- --do=cars
## --do=cars (six are kicked down the street), pile (one falls on others), hits (a blast between
## the parked cars, then blows on one), crane, tower, wreck, idle
## --litter=400: first the buildings are shot at until so many loose pieces lie in the streets

func _ready() -> void:
	Game.arena = self
	# Drawn in software a picture takes a second or more: more ticks go into each, or it never ends.
	if Game.args.has("drawn"):
		Engine.max_physics_steps_per_frame = 15
	add_child((load("res://city/city.tscn") as PackedScene).instantiate())
	for i in 90:
		await get_tree().physics_frame
	var train := get_tree().get_first_node_in_group(&"train") as BigTrain
	train.auto = false
	var cars: Array[Node] = get_tree().get_nodes_in_group(&"car")
	var what := str(Game.args.get("do", "cars"))
	if Game.args.has("drawn"):
		var cam := Camera3D.new()
		add_child(cam)
		cam.global_position = Vector3(-20, 24, 70)
		cam.look_at(Vector3(5, 5, 0))
		cam.make_current()
		for i in 5:
			await get_tree().process_frame
		_watch(what)
	if Game.args.has("litter"):
		await _litter(int(Game.args.litter))
	var ms: Array[float] = []
	var reads := MeshCut.reads
	var t0 := Time.get_ticks_usec()
	for i in 600:
		if i % 60 == 5 and i < 360 and what == "cars":
			var c := cars[(i / 60) * 5] as BigCar
			c.sleeping = false
			c.linear_velocity = c.global_basis.x * 12.0 + Vector3.UP * 3.0
			c.angular_velocity = c.global_basis.z * 5.0
		if i == 5:
			match what:
				"pile":
					var c := cars[0] as BigCar
					c.sleeping = false
					c.global_position = (cars[5] as Node3D).global_position + Vector3.UP * 14.0
				"crane":
					var c := get_tree().get_first_node_in_group(&"crane") as BigCrane
					Hit.deal(c.mast, Hit.make(Hit.SPIKE, 400.0, c.global_transform * Vector3(1, 6, 0), Vector3.LEFT))
				"tower":
					var t := get_tree().get_first_node_in_group(&"water_tower") as BigTower
					Hit.deal(t.body, Hit.make(Hit.SPIKE, 400.0, t.global_transform * Vector3(-5, 3, -5), Vector3.LEFT))
				"wreck":
					train.call_now()
					train.coming.connect(func() -> void: train.at = 330.0, CONNECT_ONE_SHOT)
		if what == "hits" and i == 5:
			Wreck.blast((cars[0] as Node3D).global_position + Vector3(0, 0.5, 2), 14.0, 60.0)
		if what == "hits" and i >= 60 and i % 7 == 0:
			var c := cars[8] as BigCar
			Hit.deal(c, Hit.make(Hit.CRUSH, 30.0, c.global_position + Vector3(sin(i), 0.8, cos(i)), Vector3.DOWN))
		if what == "wreck" and i in [30, 40, 50, 60]:
			Wreck.blast(Vector3(44, 9, -30), 7.0, 900.0)
		await get_tree().physics_frame
		var t := Time.get_ticks_usec()
		ms.append((t - t0) / 1000.0)
		t0 = t
	var sorted := ms.duplicate()
	sorted.sort()
	var worst := []
	for k in 8:
		var v: float = sorted[-1 - k]
		worst.append("%.0f@%d" % [v, ms.find(v)])
	print("MEASURE %s: middle %.1f ms, over 8 ms: %d, over 16 ms: %d, worst %s, meshes read back %d" % [what, sorted[300], ms.filter(func(x: float) -> bool: return x > 8.0).size(), ms.filter(func(x: float) -> bool: return x > 16.0).size(), ", ".join(worst), MeshCut.reads - reads])
	get_tree().quit()


func _litter(most: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 120:
		if Wreck.live.size() >= most:
			break
		var h: Breakable = Wreck.houses[i % Wreck.houses.size()]
		var a := rng.randf_range(0.0, TAU)
		var mid: Vector3 = h.global_position
		var from := mid + Vector3(cos(a), 0, sin(a)) * 40.0 + Vector3.UP * rng.randf_range(2.0, 9.0)
		var r := Phys.ray(self, from, Vector3(mid.x, from.y, mid.z), Layers.WORLD)
		if not r.is_empty():
			Wreck.blast(r.position, 3.5, 260.0, 1500.0)
		for k in 8:
			await get_tree().physics_frame
	var had := Wreck.live.size()
	for i in 240:
		await get_tree().physics_frame
	print("LITTER %d loose pieces made, %d lie about, %d awake" % [had, Wreck.live.size(), Wreck.moving.size()])


const PIPES := [RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION]

## Pictures that took much longer than the ones around them, and the shaders made in them.
func _watch(what: String) -> void:
	var had: Array[int] = []
	for p: int in PIPES:
		had.append(RenderingServer.get_rendering_info(p))
	var last: Array[float] = []
	var t0 := Time.get_ticks_usec()
	var n := 0
	while true:
		await get_tree().process_frame
		n += 1
		var t := Time.get_ticks_usec()
		var ms := (t - t0) / 1000.0
		t0 = t
		var new := []
		for k in PIPES.size():
			var v := RenderingServer.get_rendering_info(PIPES[k])
			new.append(v - had[k])
			had[k] = v
		var usual := 0.0
		for x in last:
			usual += x / last.size()
		if new.max() > 0 or (last.size() > 5 and ms > usual * 1.8):
			print("DRAWN %s picture %d, tick %d: %.0f ms (usual %.0f), shaders canvas/mesh/surface/draw/special %s" % [what, n, Engine.get_physics_frames(), ms, usual, new])
		last.append(ms)
		if last.size() > 10:
			last.pop_front()
