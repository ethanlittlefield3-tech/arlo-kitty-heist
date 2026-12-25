extends Node3D
## Pictures of the mark at the crosshair in a real yard, one after the other:
##   bash scripts/shot.sh res://tests/controls/mark_look.tscn out.png --state=bring
## go, bring, hit, ram, throw, into, tear, finish, take, open, open_late, open_far, open_side

const STATES := [&"go", &"bring", &"hit", &"ram", &"throw", &"into", &"tear", &"finish", &"take", &"open", &"open_late", &"open_far", &"open_side"]
var exo: Exo

func _ready() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.7, 0.6, 0)
	add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.86, 0.74, 0.6)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.8, 0.8, 0.85)
	add_child(env)
	_box(Vector3(0, -0.5, 0), Vector3(200, 1, 200), Color(0.5, 0.5, 0.52), 0.0)
	exo = (load("res://exo/exo.tscn") as PackedScene).instantiate()
	add_child(exo)
	exo.brain = func(_i: ExoInput, _dt: float) -> void: pass
	var layer := CanvasLayer.new()
	add_child(layer)
	var mark := AimMark.new()
	layer.add_child(mark)
	mark._used.clear()
	var state := StringName(str(Game.args.get("state", "bring")))
	match state:
		&"go": _box(Vector3(0, 6, -20), Vector3(14, 12, 1), Color(0.7, 0.66, 0.6), 0.0)
		&"into": _paver()
		&"open", &"open_late", &"open_far", &"open_side":
			var r: Robot = (load("res://tests/controls/test_open.gd") as GDScript).get_script_constant_map()["Box"].new()
			r.position = {&"open_far": Vector3(3.0, 1.6, -26.0), &"open_side": Vector3(20.0, 1.6, -3.0)}.get(state, Vector3(0.4, 1.6, -9.0))
			add_child(r)
			var m := MeshInstance3D.new()
			m.mesh = BoxMesh.new()
			(m.mesh as BoxMesh).size = Vector3(2, 2, 2)
			var dark := StandardMaterial3D.new()
			dark.albedo_color = Color(0.16, 0.17, 0.19)
			(m.mesh as BoxMesh).material = dark
			r.core.add_child(m)
			r.motion.on = false
			Game.robot_spawned.emit(r)
			get_tree().physics_frame.connect(func() -> void:
				if not r.is_open():
					r.open_up(1.0, &"trip")
				r.open_left = 0.35 if state == &"open_late" else 1.7)
		&"bring", &"throw", &"take": _box(Vector3(0.6, 1.0, -11 if state == &"take" else -14), Vector3(2.2, 1.6, 2.2), Color(0.5, 0.2, 0.12), 1200.0)
		_: _box(Vector3(0, 2, -4.6 if state != &"ram" else -9.5), Vector3(2.4, 4, 2), Color(0.16, 0.17, 0.19), 0.0, true)
	await get_tree().create_timer(0.3).timeout
	if state == &"throw":
		exo.grapple.haul = exo.belt.get(&"haul")
		exo.brain = func(i: ExoInput, _dt: float) -> void: i.grapple = true
	if state in [&"tear", &"finish"]:
		var fake := (load("res://tests/controls/hands_case.gd") as GDScript).get_script_constant_map()["FakeMoves"].new() as RefCounted
		fake.offers = {&"left": {what = Hands.TEAR, at = Vector3(-0.9, 2.6, -3.6), body = null, name = "Arm"}} if state == &"tear" \
			else {&"right": {what = Hands.FINISH, at = Vector3(0, 2, -3.6), body = null, name = "Bulwark"}}
		exo.hands.moves = fake
		set_meta(&"fake", fake)

## The real Paver, dazed with its throat open, and a lump of concrete in the hand.
func _paver() -> void:
	var r := (load(Game.ROBOTS[&"paver"]) as PackedScene).instantiate() as Paver
	r.position = Vector3(0, 0.4, -11)
	r.rotation.y = PI
	add_child(r)
	r.begin_nothing()
	var b := _box(Vector3(0, 1.4, -3), Vector3(0.9, 0.7, 0.9), Color(0.6, 0.58, 0.54), 420.0)
	await get_tree().create_timer(0.35).timeout
	exo.belt.palm.take(b)
	get_tree().physics_frame.connect(func() -> void:
		if r.stun_left < 1.0:
			r.stun(3.0)
		var way := (r.part(&"throat").global_position + Vector3(0.2, 0.5, 0) - exo.eye.eye_now()).normalized()
		exo.eye.yaw = atan2(-way.x, -way.z)
		exo.eye.pitch = asin(way.y))

func _box(at: Vector3, size: Vector3, tint: Color, kg: float, robot := false) -> PhysicsBody3D:
	var b: PhysicsBody3D = RigidBody3D.new() if kg > 0.0 else (ExoCase.Dummy.new() if robot else StaticBody3D.new())
	if kg > 0.0:
		(b as RigidBody3D).mass = kg
		b.collision_layer = Layers.LOOSE
		b.collision_mask = Layers.LOOSE_MASK
		b.add_to_group(&"loose")
	else:
		b.collision_layer = Layers.ROBOTS if robot else Layers.WORLD
		if robot:
			b.add_to_group(&"robots")
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	b.add_child(c)
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	bm.material = mat
	m.mesh = bm
	b.add_child(m)
	b.position = at
	add_child(b)
	return b
