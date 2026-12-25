class_name GadgetBench
extends TestCase
## The gadgets' own test yard: a stand-in exo with the belt on, cars, slabs, a wall that breaks
## and a robot that walks.

var y: Node3D
var exo: CharacterBody3D
var belt: GadgetBelt
var caught := PlayCatch.new()


func set_up() -> void:
	caught = PlayCatch.new()
	OS.add_logger(caught)
	y = yard()
	exo = y.get(&"exo")
	belt = (load("res://gadgets/belt.tscn") as PackedScene).instantiate()
	exo.add_child(belt)
	await ticks(3)


func look(at: Vector3) -> void:
	var eye: Vector3 = exo.cam.global_position
	exo.cam.look_at(at, Vector3.UP if absf((at - eye).normalized().y) < 0.99 else Vector3.FORWARD)


func box(at: Vector3, size: Vector3, kg: float, tint := Color(0.66, 0.62, 0.57)) -> RigidBody3D:
	var rb := RigidBody3D.new()
	rb.mass = kg
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	c.shape = b
	rb.add_child(c)
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = 0.85
	bm.material = mat
	m.mesh = bm
	rb.add_child(m)
	rb.position = at
	y.add_child(rb)
	Wreck.adopt(rb, &"concrete")
	return rb


func car(at: Vector3, turn := 0.0, tint := Color(0.55, 0.16, 0.1)) -> RigidBody3D:
	var rb := box(at, Vector3(1.9, 0.8, 4.4), 1400.0, tint)
	rb.rotation.y = turn
	rb.set_meta(&"surface", &"metal")
	var top := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.65, 0.6, 2.3)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.08, 0.09, 0.11)
	mat.roughness = 0.15
	bm.material = mat
	top.mesh = bm
	top.position = Vector3(0, 0.68, 0.2)
	rb.add_child(top)
	return rb


## Something that does not move: a gantry, a pillar.
func post(at: Vector3, size: Vector3) -> StaticBody3D:
	var s := StaticBody3D.new()
	s.collision_layer = Layers.WORLD
	s.collision_mask = 0
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	c.shape = b
	s.add_child(c)
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.5, 0.48, 0.45)
	bm.material = mat
	m.mesh = bm
	s.add_child(m)
	s.position = at
	y.add_child(s)
	return s


func wall(at: Vector3, cols := 6, rows := 4, turn := 0.0) -> Node3D:
	var w: Node3D = (load("res://tests/gadgets/bench_wall.gd") as GDScript).new()
	w.position = at
	w.rotation.y = turn
	y.add_child(w)
	w.call(&"build", cols, rows)
	return w


## `at` is where its feet are; its node sits in its middle (r.center()).
func robot(at: Vector3, face := Vector3.INF) -> Robot:
	var r: Robot = (load("res://tests/gadgets/bench_robot.gd") as GDScript).new()
	r.position = at
	y.add_child(r)
	if face.is_finite():
		r.look_at(face, Vector3.UP)
	return r


func tap(action: StringName, hold := 2) -> void:
	Input.action_press(action)
	await ticks(hold)
	Input.action_release(action)
	await ticks(1)


func done() -> void:
	for a: StringName in [&"tether", &"puck", &"resonator", &"palm", &"pile", &"grapple", &"cut", &"reel_in", &"reel_out"]:
		Input.action_release(a)
	y.queue_free()
	await ticks(2)
	quiet(caught)


## A script error on the way fails a test, whatever its checks say.
func quiet(c: PlayCatch) -> void:
	OS.remove_logger(c)
	for e: Dictionary in c.list():
		if e.kind != "warning":
			check(false, "No error: %s (%s) %d times" % [e.text, e.where, e.count])
