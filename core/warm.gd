class_name Warm
extends Node3D
## Behind the loading cover: reads every scene the game can bring in later and draws each one
## once, so nothing is read from the disk and no shader is made while somebody plays.
##
##   await Warm.up(self)        flow/main.gd, with the city standing and the cover on
##
## Every robot in Game.ROBOTS is in it by itself. Something else that only appears during play
## (a wave, a burning car, a cable): give its script a static `warm_list() -> Array` of scenes,
## meshes, materials or nodes, and put the script's path in LISTS.
## `bash tests/speed/late.sh` says whether something was forgotten.

const LISTS: Array[String] = ["res://gadgets/kit.gd", "res://destruction/big/big_things.gd", "res://robots/common/robot.gd", "res://fx/fx.gd"]
const EXO := "res://exo/exo.tscn"
const HIGH_UP := Vector3(0, 90, 0)      ## Above the roofs, in the sun, nothing in between.

static var _kept: Array[Resource] = []  # what is held is not read again

static func up(under: Node) -> void:
	var w := Warm.new()
	w.process_mode = Node.PROCESS_MODE_DISABLED     # nobody walks, falls or shoots in there
	under.add_child(w)
	await w._all()
	w.queue_free()
	await under.get_tree().process_frame

func _all() -> void:
	var paths: Array[String] = [EXO]
	for k: StringName in Game.ROBOTS:
		paths.append(Game.ROBOTS[k])
	paths = paths.filter(func(p: String) -> bool: return ResourceLoader.exists(p))
	for p in paths:
		ResourceLoader.load_threaded_request(p)
	var things: Array = []
	for p in paths:
		var s := ResourceLoader.load_threaded_get(p) as PackedScene
		if s:
			_kept.append(s)
			things.append(s)
	for p in LISTS:
		if ResourceLoader.exists(p):
			var s := load(p) as GDScript
			if s and s.get_script_method_list().any(func(m: Dictionary) -> bool: return m.name == "warm_list"):
				things.append_array(s.call(&"warm_list"))
	if Game.headless:
		return
	var had := get_viewport().get_camera_3d()
	var cam := Camera3D.new()
	cam.fov = 70.0
	cam.far = 400.0
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(cam)
	cam.global_position = HIGH_UP
	cam.rotation.x = -0.25
	var mute := AudioServer.is_bus_mute(0)
	AudioServer.set_bus_mute(0, true)
	var exo := Game.exo
	for t: Variant in things:
		var n := _node(t)
		if n == null:
			continue
		add_child(n)
		if n is Node3D:
			(n as Node3D).global_position = HIGH_UP + Vector3(0, -8, -26)
		cam.make_current()
		for i in 2:
			await get_tree().process_frame
		n.queue_free()
	await get_tree().process_frame
	Game.exo = exo
	AudioServer.set_bus_mute(0, mute)
	if is_instance_valid(had):
		had.make_current()

func _node(t: Variant) -> Node:
	if t is PackedScene:
		return (t as PackedScene).instantiate()
	if t is Node:
		return t
	var mi := MeshInstance3D.new()
	if t is Mesh:
		mi.mesh = t
	elif t is Material:
		var ball := SphereMesh.new()
		ball.material = t
		mi.mesh = ball
	else:
		return null
	return mi
