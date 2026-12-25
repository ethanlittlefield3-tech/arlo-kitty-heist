class_name AirRocket
extends RigidBody3D
## A slow homing rocket. It is meant to be caught: the Magnet Palm holds it and throws it back,
## the piledriver and the Rebound Plate bat it back, the puck and the tether drag it off course,
## because it only has the push of its own motor (it never sets its speed).
##   AirRocket.launch(from, dir, target, by)

const SPEED := 17.0
## How fast it can turn, radians a second. A running player leads it into a wall.
const TURN := 1.1
const PUSH := 26.0        ## m/s2 of its motor
const LIFE := 7.0
const RADIUS := 4.5
const AMOUNT := 22.0      ## at the player
const THROWN_AMOUNT := 95.0  ## at a robot it is thrown back at
const THROWN_SPEED := 36.0
## Thrown back it still finds a robot that is this near its line, and bends this fast.
const THROWN_CONE := deg_to_rad(24.0)
const THROWN_TURN := 1.5

var target: Node3D
var by: Node
## The player once it was thrown, batted or bounced back.
var owner_now: Node
var held := false

var _left := LIFE
var _age := 0.0
var _gone := false
var _aim := Vector3.FORWARD
var _loop: Variant
var _flame := MeshInstance3D.new()

static var _mesh: Mesh
static var _paint: Material


static func launch(from: Vector3, dir: Vector3, at_target: Node3D, shooter: Node, start := Vector3.ZERO) -> AirRocket:
	var r := AirRocket.new()
	r.target = at_target
	r.by = shooter
	r._aim = dir.normalized()
	r.transform = Transform3D(Basis.looking_at(r._aim, Vector3.UP if absf(r._aim.y) < 0.98 else Vector3.FORWARD), from)
	r.linear_velocity = start + r._aim * 8.0
	if shooter is Robot:
		for p in (shooter as Robot).parts:
			r.add_collision_exception_with(p)
	Game.home().add_child(r)
	r.reset_physics_interpolation()
	Fx.play(&"rocket_fire", from, 1.0, r._aim)
	return r


func _init() -> void:
	mass = 40.0
	gravity_scale = 0.0
	can_sleep = false
	linear_damp_mode = DAMP_MODE_REPLACE
	angular_damp_mode = DAMP_MODE_REPLACE
	angular_damp = 4.0
	collision_layer = Layers.SHOTS
	collision_mask = Layers.SHOT_MASK
	contact_monitor = true
	max_contacts_reported = 2
	add_to_group(&"catchable")
	set_meta(&"surface", &"metal")


func _ready() -> void:
	var c := CollisionShape3D.new()
	var s := CapsuleShape3D.new()
	s.radius = 0.17
	s.height = 1.0
	c.shape = s
	c.rotation.x = PI / 2.0
	add_child(c)
	add_child(_body())
	var q := QuadMesh.new()
	q.size = Vector2(1.0, 1.0)
	q.material = preload("res://robots/air/beam_dot.tres")
	_flame.mesh = q
	_flame.position.z = 0.62
	_flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_flame)
	_loop = Fx.loop(&"rocket_fly", self, Vector3(0, 0, 0.5))
	body_entered.connect(_touched)


## The rocket's own piece of the Hornet's model, taken out of it once.
static func _body() -> MeshInstance3D:
	if _mesh == null:
		var all := AirModel.pieces(&"hornet")
		var piece: MeshInstance3D = all[&"Rocket"]
		_mesh = piece.mesh
		_paint = piece.get_active_material(0)
		for id in all:
			all[id].free()
	var m := MeshInstance3D.new()
	m.mesh = _mesh
	m.material_override = _paint
	return m


func _physics_process(dt: float) -> void:
	if _gone or held:
		return
	_age += dt
	_left -= dt
	if _left <= 0.0:
		explode()
		return
	var v := linear_velocity
	var want := v
	if owner_now:
		if is_instance_valid(target) and target.get(&"dead") != true:
			_bend(target.global_position, THROWN_TURN * dt)
		want = _aim * THROWN_SPEED
	else:
		if _age > 0.35 and is_instance_valid(target):
			# Past it: it has lost, it does not circle for ever.
			if _bend(target.global_position + Vector3.UP * 1.2, TURN * dt) > 1.9 and _left > 1.2:
				_left = 1.2
		want = _aim * move_toward(v.length(), SPEED, PUSH * dt)
	apply_central_force((want - v).limit_length(PUSH * dt) * mass / dt)
	if v.length_squared() > 4.0:
		angular_velocity = (-global_basis.z).cross(v.normalized()) * 9.0
	_flame.scale = Vector3.ONE * randf_range(0.8, 1.15)


## Turns its nose toward a place, `most` radians at the most. Returns how far off it was.
func _bend(place: Vector3, most: float) -> float:
	var to := (place - global_position).normalized()
	var angle := _aim.angle_to(to)
	if angle > 3.1:
		_aim = (_aim + to.cross(Vector3.UP) * 0.05).normalized()
	elif angle > 0.001:
		_aim = _aim.slerp(to, minf(1.0, most / angle)).normalized()
	return angle


func _touched(other: Node) -> void:
	if _gone or held or _age < 0.05:
		return
	if owner_now and Phys.owner_of(other) == owner_now:
		return
	if owner_now:
		var h := Hit.make(Hit.BLAST, THROWN_AMOUNT, global_position, linear_velocity, owner_now, self, 1600.0, 0.5)
		h.speed = linear_velocity.length()
		Hit.deal(other, h)
	explode()


func explode() -> void:
	if _gone:
		return
	_gone = true
	var at := global_position
	if _loop:
		_loop.stop()
	var who: Node = owner_now if is_instance_valid(owner_now) else (by if is_instance_valid(by) else null)
	collision_layer = 0
	collision_mask = 0
	remove_from_group(&"catchable")
	queue_free()
	Fx.play(&"rocket_blast", at, 1.0)
	# It chips walls harder than it hurts the exo, so a dodged rocket still leaves a mark.
	Wreck.hit(at, linear_velocity.normalized(), 60.0, 1.8, Hit.BLAST, who)
	Wreck.blast(at, RADIUS, AMOUNT if owner_now == null else 45.0, 700.0, who)


# --- what the player can do with it --------------------------------------------------------


## The Magnet Palm has it: the motor stops and so does the fuse.
func caught(_who: Node) -> void:
	held = true
	_flame.visible = false
	if _loop:
		_loop.level = 0.0


func thrown(who: Node, velocity: Vector3) -> void:
	held = false
	owner_now = who
	set_meta(&"by", who)
	_left = 4.0
	_age = 0.0
	_flame.visible = true
	if _loop:
		_loop.level = 1.0
	for b in get_collision_exceptions():
		remove_collision_exception_with(b)
	if who is PhysicsBody3D:
		add_collision_exception_with(who)
	_aim = velocity.normalized() if velocity.length_squared() > 1.0 else -global_basis.z
	target = _nearest_ahead()
	linear_velocity = _aim * maxf(velocity.length(), 22.0)
	global_basis = Basis.looking_at(_aim, Vector3.UP if absf(_aim.y) < 0.98 else Vector3.FORWARD)


## The robot closest to its line of flight, if there is one.
func _nearest_ahead() -> Node3D:
	var best: Node3D = null
	var least := THROWN_CONE
	for r in Game.robots():
		var to: Vector3 = r.global_position - global_position
		var off := _aim.angle_to(to)
		if off < least and to.length() < 90.0:
			least = off
			best = r
	return best


## Struck by the piledriver or the plate's shockwave it flies back; anything else sets it off.
func take_hit(h: Hit) -> float:
	if _gone:
		return 0.0
	if h.by_player() and h.kind in [Hit.PILE, Hit.SPIKE, Hit.REBOUND]:
		thrown(h.by, h.dir * THROWN_SPEED)
	elif h.amount > 3.0:
		explode()
		h.broke = true
	return h.amount
