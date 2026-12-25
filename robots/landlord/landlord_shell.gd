class_name LandlordShell
extends RigidBody3D
## What the Landlord's chimneys throw: a keg of bricks with a short fuse. It bursts where it
## lands. Caught with the Magnet Palm or sent back by the Rebound Plate it is the player's, and
## then it hurts the Landlord.

const KG := 120.0
const RADIUS := 5.5
const POINTS := 42.0
const DIRECT := 3.0             ## closer to the player's feet than this, it hits him in full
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
var _whole := 2.6             ## seconds from the chimney to the street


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
	s._whole = s._fly + RISE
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


## An iron keg: bulging staves, hoops, and fire showing in the gaps and at the fuse.
static func _look() -> Mesh:
	if _mesh:
		return _mesh
	const IRON := Color(0.055, 0.05, 0.05)
	const HOOP := Color(0.30, 0.11, 0.06)
	const FIRE := Color(1.0, 0.36, 0.08)
	# Up the side: height, radius, colour of what lies above it.
	var side := [[-0.5, 0.0, IRON], [-0.5, 0.30, IRON], [-0.46, 0.34, HOOP], [-0.36, 0.385, FIRE], [-0.30, 0.36, IRON], [-0.10, 0.43, HOOP],
			[0.10, 0.43, IRON], [0.30, 0.36, FIRE], [0.36, 0.385, HOOP], [0.46, 0.34, IRON], [0.5, 0.30, IRON], [0.5, 0.13, IRON], [0.62, 0.11, FIRE], [0.60, 0.0, FIRE]]
	var mesh := ArrayMesh.new()
	for hot: bool in [false, true]:
		var t := SurfaceTool.new()
		t.begin(Mesh.PRIMITIVE_TRIANGLES)
		t.set_smooth_group(-1)
		const ROUND := 14
		for i in side.size() - 1:
			var low: Array = side[i]
			var up: Array = side[i + 1]
			if (low[2] == FIRE) != hot:
				continue
			t.set_color(low[2])
			for j in ROUND:
				var d := [Vector3.RIGHT.rotated(Vector3.UP, TAU * j / ROUND), Vector3.RIGHT.rotated(Vector3.UP, TAU * (j + 1) / ROUND)]
				var a: Vector3 = d[0] * low[1] + Vector3.UP * low[0]
				var b: Vector3 = d[1] * low[1] + Vector3.UP * low[0]
				var c: Vector3 = d[0] * up[1] + Vector3.UP * up[0]
				var e: Vector3 = d[1] * up[1] + Vector3.UP * up[0]
				for v: Vector3 in [a, c, b, b, c, e]:
					t.add_vertex(v)
		t.generate_normals()
		t.commit(mesh)
		var mat := StandardMaterial3D.new()
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		if hot:
			mat.albedo_color = Color.BLACK
			mat.emission_enabled = true
			mat.emission = FIRE
			mat.emission_energy_multiplier = 5.0
		else:
			mat.vertex_color_use_as_albedo = true
			mat.metallic = 0.55
			mat.roughness = 0.5
		mesh.surface_set_material(mesh.get_surface_count() - 1, mat)
	_mesh = mesh
	return _mesh


## Its keg and its ring, hidden (see LandlordWave.ready_made).
static func ready_made() -> Array[MeshInstance3D]:
	var keg := MeshInstance3D.new()
	keg.mesh = _look()
	var ring := MeshInstance3D.new()
	ring.mesh = _ring_look()
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return [keg, ring]


static func _ring_look() -> Mesh:
	if _ring_mesh == null:
		var t := PlaneMesh.new()
		t.size = Vector2(2, 2)
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://robots/landlord/aim.gdshader")
		t.material = mat
		_ring_mesh = t
	return _ring_mesh


## A ring in the street where it will land.
func _mark(to: Vector3) -> void:
	var down := Phys.ray(mine as Node3D, to + Vector3.UP * 3.0, to + Vector3.DOWN * 40.0, Layers.WORLD)
	if down.is_empty():
		return
	_ring = MeshInstance3D.new()
	_ring.mesh = _ring_look()
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.top_level = true
	_ring.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_ring)
	_ring.position = down.position + down.normal * 0.06
	_ring.scale = Vector3(RADIUS, 1.0, RADIUS)


func _physics_process(dt: float) -> void:
	if held:
		return
	_t += dt
	if _fly > 0.0 and _t >= RISE:
		_kick_over()
	if is_instance_valid(_ring):
		_ring.set_instance_shader_parameter(&"left", clampf(1.0 - _t / _whole, 0.0, 1.0))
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
	var down := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.5, global_position + Vector3.DOWN * 1.6, Layers.WORLD)
	var street := get_world_3d().direct_space_state.intersect_ray(down)
	if not street.is_empty() and street.normal.y > 0.8:
		LandlordMark.leave(Game.home(), street.position, 10.0, 20.0, 1.0)
	# Whoever sent it may be gone by now.
	var who: Node = by if is_instance_valid(by) else null
	var points := POINTS * 2.5 if who and who != mine else POINTS
	if who is Landlord and is_instance_valid((who as Landlord).target):
		# On him or right beside him it is a big blow, and it takes the same wherever on him it burst.
		var far := (who as Landlord).target.global_position.distance_to(global_position)
		if far < DIRECT:
			points = (who as Landlord).blow(points) / (1.0 - far / (RADIUS * 1.25))
	Wreck.blast(global_position, RADIUS, points, 3200.0, who)
	if _loop:
		_loop.stop()
	queue_free()
