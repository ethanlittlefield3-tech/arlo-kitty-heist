class_name LandlordShell
extends RigidBody3D
## What the Landlord's chimneys throw: a keg of bricks with a short fuse. It bursts where it
## lands. Caught with the Magnet Palm or sent back by the Rebound Plate it is the player's, and
## then it hurts the Landlord.

const KG := 120.0
const RADIUS := 5.5
const POINTS := 42.0
const RETURNED := 190.0

var by: Node
var held := false
var mine: Node                ## the robot that shot it
var _t := 0.0
var _gone := false
var _ring: MeshInstance3D
var _loop: RefCounted

static var _mesh: Mesh
static var _ring_mesh: Mesh


const RISE := 0.5              ## seconds straight up, clear of the house, before it turns

var _to := Vector3.ZERO
var _fly := 0.0


## Goes straight up out of the chimney, then kicks over and flies to `to`, `time` seconds in all.
static func shoot(who: Node3D, from: Vector3, to: Vector3, time: float, over: Array[BreakBody] = []) -> LandlordShell:
	var s := LandlordShell.new()
	s.mine = who
	s.by = who
	s.position = from
	Game.home().add_child(s)
	for b in over:
		s.add_collision_exception_with(b)
	s.reset_physics_interpolation()
	s._to = to
	s._fly = maxf(time - RISE, 0.8)
	s.linear_velocity = Vector3.UP * (12.5 / RISE)
	s.angular_velocity = Vector3(randf_range(-4, 4), randf_range(-4, 4), randf_range(-4, 4))
	s._mark(to)
	return s


func _kick_over() -> void:
	var g := get_gravity().y if get_gravity().y < 0.0 else -12.0
	var way := _to - global_position
	linear_velocity = Vector3(way.x / _fly, way.y / _fly - 0.5 * g * _fly, way.z / _fly)
	_fly = 0.0
	Fx.play(&"spark", global_position, 2.0, way.normalized())


func _init() -> void:
	mass = KG
	collision_layer = Layers.SHOTS
	collision_mask = Layers.SHOT_MASK
	linear_damp_mode = DAMP_MODE_REPLACE
	contact_monitor = true
	max_contacts_reported = 2
	continuous_cd = true
	add_to_group(&"catchable")
	set_meta(&"surface", &"metal")
	var c := CollisionShape3D.new()
	var b := SphereShape3D.new()
	b.radius = 0.48
	c.shape = b
	add_child(c)
	var m := MeshInstance3D.new()
	m.mesh = _look()
	add_child(m)
	body_entered.connect(_touched)


func _ready() -> void:
	_loop = Fx.loop(&"rocket_fly", self)


static func _look() -> Mesh:
	if _mesh == null:
		var s := CylinderMesh.new()
		s.top_radius = 0.42
		s.bottom_radius = 0.42
		s.height = 0.95
		s.radial_segments = 12
		s.rings = 1
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.16, 0.09, 0.07)
		mat.metallic = 0.4
		mat.roughness = 0.5
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.42, 0.12)
		mat.emission_energy_multiplier = 1.4
		s.material = mat
		_mesh = s
	return _mesh


## A ring in the street where it will land.
func _mark(to: Vector3) -> void:
	var down := Phys.ray(mine as Node3D, to + Vector3.UP * 3.0, to + Vector3.DOWN * 40.0, Layers.WORLD)
	if down.is_empty():
		return
	if _ring_mesh == null:
		var t := TorusMesh.new()
		t.inner_radius = 0.9
		t.outer_radius = 1.0
		t.rings = 40
		t.ring_segments = 4
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(1.0, 0.42, 0.12)
		t.material = mat
		_ring_mesh = t
	_ring = MeshInstance3D.new()
	_ring.mesh = _ring_mesh
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.top_level = true
	_ring.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_ring)
	_ring.global_position = down.position + down.normal * 0.06
	_ring.scale = Vector3(RADIUS, 0.35, RADIUS)


func _physics_process(dt: float) -> void:
	if held:
		return
	_t += dt
	if _fly > 0.0 and _t >= RISE:
		_kick_over()
	if is_instance_valid(_ring):
		var s := RADIUS * (1.0 - 0.55 * clampf(_t / 2.6, 0.0, 1.0))
		_ring.scale = Vector3(s, 0.35, s)
	if _t > 9.0 or global_position.y < -20.0:
		burst()


## The Magnet Palm has it.
func caught(who: Node) -> void:
	held = true
	_fly = 0.0
	by = who
	_drop_ring()


## Somebody threw it: it is theirs now.
func thrown(who: Node, velocity: Vector3) -> void:
	held = false
	by = who
	_t = 0.0
	set_meta(&"by", who)
	_drop_ring()
	PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY, velocity)
	linear_velocity = velocity


func take_hit(hit: Hit) -> float:
	if _gone:
		return 0.0
	if hit.kind == Hit.REBOUND:
		return 0.0
	hit.broke = true
	if hit.by_player():
		by = hit.by
	burst.call_deferred()
	return hit.amount


func push(impulse: Vector3, at := Vector3.INF) -> void:
	apply_impulse(impulse, Vector3.ZERO if at == Vector3.INF else at - global_position)


func push_mass() -> float:
	return mass


func _drop_ring() -> void:
	if is_instance_valid(_ring):
		_ring.queue_free()


func _touched(other: Node) -> void:
	if held or _gone:
		return
	var r := Phys.owner_of(other)
	if r == mine or (r is RobotPart and (r as RobotPart).robot == mine):
		if by == mine:
			return
		# Sent back: the whole charge goes into what it struck.
		var h := Hit.make(Hit.BLAST, RETURNED, global_position, linear_velocity, by, self, 8000.0, 1.0)
		Hit.deal(other, h)
	burst.call_deferred()


func burst() -> void:
	if _gone:
		return
	_gone = true
	Fx.play(&"rocket_blast", global_position, 1.4)
	Wreck.blast(global_position, RADIUS, POINTS if by == mine else POINTS * 2.5, 3200.0, by)
	if _loop:
		_loop.stop()
	queue_free()
