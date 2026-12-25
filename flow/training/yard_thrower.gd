class_name YardThrower
extends StaticBody3D
## The machine in the scrap yard that throws barrels at you: made to be guarded against, and to
## have its own barrels given back. Two turning wheels, a barrel between them, a lamp that warns.

signal threw(barrel: Node3D)
signal broken

const FAST := 25.0             ## m/s of a barrel
const PAUSE := 2.4             ## seconds from one to the next, if nobody says otherwise
const WARN := 0.75             ## the lamp and the wheels say it this long before

var awake := false:
	set(v):
		awake = v
		_t = pause - WARN - 0.5
var pause := PAUSE
var hp := 6.0                  ## any barrel that comes back is one too many
var barrels: Array[Node3D] = []

var _t := 0.0
var _head := Node3D.new()
var _wheels: Array[MeshInstance3D] = []
var _lamp: MeshInstance3D
var _load: MeshInstance3D
var _spin := 0.0

static var _made := {}

func _init() -> void:
	collision_layer = Layers.WORLD
	collision_mask = 0
	set_meta(&"surface", &"metal")
	add_to_group(&"breakable")
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if _made.is_empty():
		_build()
	_show(_made.base, self)
	add_child(_head)
	_head.position.y = 1.5
	_show(_made.head, _head)
	for x: float in [-0.62, 0.62]:
		var w := _show(_made.wheel, _head)
		w.position = Vector3(x, 0.25, -0.75)
		_wheels.append(w)
	_load = _show((CityThings.kinds()[&"barrel"] as Dictionary).mesh, _head)
	_load.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.25, -0.35))
	_lamp = _show(_made.lamp, _head)
	_lamp.position = Vector3(0, 1.32, 0.2)
	for q: Array in [[Vector3(2.4, 1.2, 2.6), Vector3(0, 0.6, 0)], [Vector3(1.9, 1.7, 2.0), Vector3(0, 1.95, 0.2)]]:
		var c := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = q[0]
		c.shape = b
		c.position = q[1]
		add_child(c)

func _show(m: Mesh, on: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.set_instance_shader_parameter(&"own_space", 1.0)
	on.add_child(mi)
	return mi

func take_hit(hit: Hit) -> float:
	if hp <= 0.0:
		return 0.0
	hp -= hit.amount
	Fx.play(&"robot_hit", hit.at, clampf(hit.amount / 40.0, 0.3, 2.0), -hit.dir)
	if hp <= 0.0:
		hit.broke = true
		_fall_apart(hit)
	return hit.amount

func shake(at: Vector3, power: float, delta: float) -> void:
	take_hit(Hit.make(Hit.SHAKE, 14.0 * power * delta, at))

func _physics_process(dt: float) -> void:
	if hp <= 0.0:
		return
	var exo := Game.exo
	if not awake or not is_instance_valid(exo):
		_spin = move_toward(_spin, 0.0, dt * 12.0)
		_turn(dt)
		return
	var muzzle := _head.global_transform * Vector3(0, 0.25, -1.3)
	var chest: Vector3 = exo.global_position + Vector3.UP * 1.3
	var v := GadgetKit.lob(muzzle, chest + (exo.get(&"velocity") as Vector3) * 0.35, FAST)
	var want := Basis.looking_at(v.normalized(), Vector3.UP)
	_head.global_basis = _head.global_basis.orthonormalized().slerp(want, 1.0 - exp(-5.0 * dt))
	_t += dt
	var warn := _t > pause - WARN
	_spin = move_toward(_spin, 34.0 if warn else 7.0, dt * 40.0)
	_lamp.set_instance_shader_parameter(&"lights", 2.0 if warn and fmod(_t, 0.16) < 0.09 else 0.15)
	_load.visible = _t > 0.7
	_turn(dt)
	if _t >= pause:
		_t = 0.0
		_throw(muzzle, v)

## Its barrel is out of the way: from now on it can come back.
func _let_be(b: WeakRef) -> void:
	if b.get_ref():
		(b.get_ref() as RigidBody3D).remove_collision_exception_with(self)

## Takes away what it has thrown.
func sweep() -> void:
	for i in barrels.size():
		if is_instance_valid(barrels[i]):
			barrels[i].queue_free()
	barrels.clear()

func _turn(dt: float) -> void:
	for i in _wheels.size():
		_wheels[i].rotate_object_local(Vector3.UP, _spin * dt * (1.0 if i == 0 else -1.0))

func _throw(from: Vector3, v: Vector3) -> void:
	# The oldest go first: the yard is not to fill up with barrels. One close to the exo may be in
	# its hand.
	barrels = barrels.filter(func(b: Variant) -> bool: return is_instance_valid(b))
	if barrels.size() >= 7:
		var old := barrels.find_custom(func(b: Node3D) -> bool: return b.global_position.distance_to(Game.exo.global_position) > 5.0)
		barrels.pop_at(maxi(old, 0)).queue_free()
	var b := CityThings.put(&"barrel", Transform3D(Basis(Vector3.RIGHT, PI * 0.5), from), Game.home())
	b.global_basis = Basis.looking_at(v.normalized(), Vector3.UP) * Basis(Vector3.RIGHT, PI * 0.5)
	b.add_collision_exception_with(self)
	get_tree().create_timer(0.4, false).timeout.connect(_let_be.bind(weakref(b)))
	b.sleeping = false
	b.linear_velocity = v
	b.angular_velocity = Vector3(randf_range(-2, 2), randf_range(-1, 1), randf_range(-2, 2))
	b.reset_physics_interpolation()
	barrels.append(b)
	Fx.play(&"rocket_fire", from, 0.7, v.normalized())
	threw.emit(b)

## Its own barrel was too much for it.
func _fall_apart(hit: Hit) -> void:
	awake = false
	var at := _head.global_position
	Fx.play(&"blast", at, 0.9, Vector3.UP)
	Fx.play(&"robot_die", at, 1.0, hit.dir)
	Game.hitstop(0.06)
	collision_layer = 0
	for q: Array in [[_made.head, 420.0, Vector3(1.7, 1.2, 1.6), _head.global_transform], [_made.wheel, 90.0, Vector3(0.9, 0.3, 0.9), _wheels[0].global_transform], [_made.wheel, 90.0, Vector3(0.9, 0.3, 0.9), _wheels[1].global_transform]]:
		var p := BigPart.make(0, &"", q[0], Transform3D.IDENTITY, q[1], 400.0).box(q[2])
		var b := BigBody.make([p] as Array[BigPart], false)
		b.transform = (q[3] as Transform3D).orthonormalized()
		Game.home().add_child(b)
		b.reset_physics_interpolation()
		b.let_go(hit.dir * randf_range(3, 7) + Vector3(randf_range(-3, 3), randf_range(5, 9), randf_range(-3, 3)), Vector3(randf_range(-5, 5), randf_range(-5, 5), randf_range(-5, 5)))
	_head.hide()
	var smoke: Object = Fx.loop(&"smoke", self, Vector3(0, 1.4, 0))
	get_tree().create_timer(12.0, false).timeout.connect(func() -> void: smoke.call(&"stop"))
	broken.emit()

static func _build() -> void:
	var s := BigShape.new()
	var paint := Color(0.80, 0.30, 0.09)
	# a cart on four small wheels, with a hopper for the barrels
	s.paint(BigShape.TRIM, Color(0.05, 0.05, 0.055)).box(Vector3(2.4, 0.3, 2.6), Vector3(0, 0.45, 0))
	s.paint(BigShape.STEEL, Color(0.5, 0.5, 0.52)).round_bar(0.75, 0.75, Vector3(0, 0.95, 0), Vector3.UP, 18)
	for x: float in [-1.05, 1.05]:
		for z: float in [-0.95, 0.95]:
			s.paint(BigShape.RUBBER, Color(0.04, 0.04, 0.045)).round_bar(0.3, 0.24, Vector3(x, 0.3, z), Vector3.RIGHT, 14)
	_made.base = s.mesh()
	s = BigShape.new()
	s.paint(BigShape.TRIM, paint).box(Vector3(0.35, 0.9, 1.7), Vector3(-1.0, 0.25, 0.15)).box(Vector3(0.35, 0.9, 1.7), Vector3(1.0, 0.25, 0.15))
	s.box(Vector3(2.35, 0.18, 1.3), Vector3(0, 0.76, 0.35)).box(Vector3(2.0, 0.16, 1.7), Vector3(0, -0.24, 0.15))
	s.paint(BigShape.STEEL, Color(0.42, 0.42, 0.45))
	for x: float in [-0.62, 0.62]:
		s.round_bar(0.09, 1.0, Vector3(x, 0.25, -0.75), Vector3.UP, 8)
	for i in 5:
		s.paint(BigShape.TRIM, Color(0.95, 0.72, 0.1) if i % 2 == 0 else Color(0.05, 0.05, 0.055)).box(Vector3(0.47, 0.2, 0.02), Vector3(-0.94 + i * 0.47, 0.76, -0.31))
	_made.head = s.mesh()
	s = BigShape.new()
	s.paint(BigShape.RUBBER, Color(0.05, 0.05, 0.055)).round_bar(0.46, 0.34, Vector3.ZERO, Vector3.UP, 18, 0.06)
	s.paint(BigShape.TRIM, paint).round_bar(0.3, 0.4, Vector3.ZERO, Vector3.UP, 6)
	_made.wheel = s.mesh()
	s = BigShape.new()
	s.paint(BigShape.TRIM, Color(0.05, 0.05, 0.055)).round_bar(0.2, 0.16, Vector3(0, -0.3, 0), Vector3.UP, 12)
	s.paint(BigShape.LIGHT, Color(1.0, 0.42, 0.08), 7.0).round_bar(0.16, 0.34, Vector3(0, -0.06, 0), Vector3.UP, 12, 0.05)
	_made.lamp = s.mesh()
