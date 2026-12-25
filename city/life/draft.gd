class_name CityDraft extends Node3D
## Air that blows up out of a vent or through a shaft and carries whoever jumps into it; at the top it
## holds you up. It takes light things and light robots along, and stops the fall of whoever drops into
## it. Feet on the ground feel nothing of it. The vent under it is a part of a plan (`vent`): when that
## goes, the air goes.

const FORCE := 9000.0                 ## newtons: a crawler flies, a car stays where it is
const EVERY := 3                      ## ticks between two looks at loose things
const TIRES := 5.0                    ## seconds until it lets go of a loose thing for good
const SEEN := 170.0                   ## metres away it is still drawn

static var all: Array[CityDraft] = []
static var _air: Shader
static var _fan: ArrayMesh
static var _fan_look: ShaderMaterial

var radius := 2.4
var high := 14.0                      ## metres above it where the feet stay
var speed := 15.0                     ## m/s
var _in := false
var _since := 9.0
var _held := {}                       ## body -> seconds it was carried
var _shape := CylinderShape3D.new()
var _n := 0


static func make(r: float, h: float) -> CityDraft:
	var d := CityDraft.new()
	d.radius = r
	d.high = h
	d.speed = 15.0 if h < 40.0 else 19.0
	return d


func _enter_tree() -> void:
	process_physics_priority = -5
	all.append(self)
	_n = all.size()


func _exit_tree() -> void:
	all.erase(self)


func _ready() -> void:
	_shape.radius = radius
	_shape.height = high
	if not Game.headless:
		_look()


## Metres a second upwards, `h` metres over the vent. It slows down towards the top as a thrown
## thing does.
func pace(h: float) -> float:
	var top := high + 0.35 * sin(Time.get_ticks_msec() * 0.0021 + _n)
	return minf(speed, sqrt(22.0 * maxf(top - h, 0.0)))


func _physics_process(dt: float) -> void:
	if not is_instance_valid(Game.exo) or not Game.exo is Exo:
		return
	var e: Exo = Game.exo
	_since += dt
	var d := e.global_position - global_position
	var there := e.alive and not e.on_foot and d.y > -0.5 and d.y < high + 1.0 and Vector2(d.x, d.z).length() < radius + 0.2
	if there:
		_carry(e, d.y, dt)
	elif _in:
		_since = 0.0
	_in = there
	if (Engine.get_physics_frames() + _n) % EVERY == 0 and d.length_squared() < 90.0 ** 2:
		_lift(dt * EVERY)


func _carry(e: Exo, h: float, dt: float) -> void:
	if not _in and _since > 1.0:
		e.air_jumps = e.tune.air_jumps
		e.give_dash()
	var add := pace(h) - e.velocity.y
	if add > 0.0:
		e.kick(Vector3.UP * minf(add, (85.0 if e.velocity.y > -3.0 else 130.0) * dt))


## Loose things and small robots: as fast as their weight lets them, and out at the side in time.
func _lift(dt: float) -> void:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _shape
	q.transform = Transform3D(Basis.IDENTITY, global_position + Vector3.UP * (high * 0.5 + 0.3))
	q.collision_mask = Layers.LOOSE | Layers.ROBOTS
	var now := {}
	for r in get_world_3d().direct_space_state.intersect_shape(q, 12):
		var b := GadgetKit.heart(r.collider as Node3D)
		if b == null or now.has(b) or (b is RigidBody3D and Wreck.is_kept(b)):
			continue
		var kg := Phys.mass(b)
		var robot := Phys.robot_of(b) as Robot
		if robot:
			kg = robot.mass_total
		if kg == INF or FORCE / kg < GadgetKit.gravity() * 1.1:
			continue
		now[b] = float(_held.get(b, 0.0)) + dt
		if now[b] > TIRES:
			continue
		var at := GadgetKit.middle(b)
		var gain := minf(FORCE * dt / kg, maxf(pace(at.y - global_position.y) - Phys.velocity_at(b, at).y, 0.0) * 0.4)
		if gain <= 0.0:
			continue
		var side := Vector3(at.x - global_position.x, 0, at.z - global_position.z)
		Phys.push(b, (Vector3.UP + side.limit_length(1.0) * 0.12) * gain * kg, at)
		if robot and robot.react and robot.react.walks:
			robot.react.feet.throw_off()
	_held = now


# ------------------------------------------------------------ how it looks

func _look() -> void:
	if _air == null:
		_air = preload("res://city/life/draft.gdshader")
		_fan_look = ShaderMaterial.new()
		_fan_look.shader = preload("res://city/life/fan.gdshader")
	var f := MeshInstance3D.new()
	f.mesh = fan()
	f.material_override = _fan_look
	f.scale = Vector3(radius, 1.0, radius)
	f.position.y = -0.16
	f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	f.visibility_range_end = 70.0
	add_child(f)
	var m := ShaderMaterial.new()
	m.shader = _air
	m.set_shader_parameter(&"high", high)
	m.set_shader_parameter(&"wide", radius)
	m.set_shader_parameter(&"speed", speed)
	var quad := QuadMesh.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	# three kinds: steam at the foot, streaks of air, leaves that are carried round and round
	var steam := 14
	var streaks := 16 + int(high * 0.9)
	var leaves := 6 + int(high * 0.4)
	mm.instance_count = steam + streaks + leaves
	var r := RandomNumberGenerator.new()
	r.seed = _n * 77
	for i in mm.instance_count:
		var kind := 0.0 if i < steam else (0.5 if i < steam + streaks else 1.0)
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(r.randf(), sqrt(r.randf()), float(i) / steam if i < steam else r.randf(), kind))
	var a := MultiMeshInstance3D.new()
	a.multimesh = mm
	a.material_override = m
	a.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	a.custom_aabb = AABB(Vector3(-radius - 1.5, 0, -radius - 1.5), Vector3(radius * 2 + 3, high + 3, radius * 2 + 3))
	a.visibility_range_end = SEEN
	add_child(a)
	var l: Variant = Fx.loop(&"smoke", self, Vector3.UP)
	if l != null:
		l.set(&"level", 0.7)
		l.set(&"pitch", 0.62)


## Seven blades round a hub, 1 across from the middle. They turn by themselves (fan.gdshader).
static func fan() -> ArrayMesh:
	if _fan:
		return _fan
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	for i in 7:
		var a := TAU * i / 7.0
		var x := Vector3(cos(a), 0, sin(a))
		var z := Vector3(-sin(a), 0, cos(a))
		var p := [x * 0.16 + z * -0.05 + Vector3.UP * 0.05, x * 0.93 + z * -0.14 + Vector3.UP * 0.07, x * 0.93 + z * 0.24 - Vector3.UP * 0.07, x * 0.16 + z * 0.09 - Vector3.UP * 0.05]
		for k: int in [0, 1, 2, 0, 2, 3]:
			v.append(p[k])
			n.append((Vector3.UP + z * 0.35).normalized())
	for i in 12:
		var a := TAU * i / 12.0
		var b := TAU * (i + 1) / 12.0
		for q: Vector3 in [Vector3(0, 0.12, 0), Vector3(cos(a) * 0.17, 0.09, sin(a) * 0.17), Vector3(cos(b) * 0.17, 0.09, sin(b) * 0.17)]:
			v.append(q)
			n.append(Vector3.UP)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	_fan = ArrayMesh.new()
	_fan.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return _fan


# ------------------------------------------------------------ the vent, a part of a plan

## A round vent, 0.34 m high: a stone rim with lamps, a grating to walk on, and under it a fan and
## a warm light.
static func vent(r: float) -> StringName:
	var id := StringName("cv_vent_%d" % roundi(r * 10))
	if CityKit.has(id):
		return id
	var m := CityMesher.new().fine(0.1, 0.1)
	var o := r + 0.42
	m.mat(&"concrete", CityKit.PALE).lathe(PackedVector2Array([Vector2(o, 0.0), Vector2(o, 0.27), Vector2(o - 0.07, 0.34), Vector2(r + 0.06, 0.34), Vector2(r, 0.28), Vector2(r, 0.02)]), 32)
	m.mat(&"metal", CityKit.SAFETY).lathe(PackedVector2Array([Vector2(r + 0.30, 0.345), Vector2(r + 0.14, 0.345)]), 32)
	m.mat(&"plaster", Color(1.0, 0.30, 0.05), 0.75).lathe(PackedVector2Array([Vector2(r, 0.02), Vector2(0.0, 0.02)]), 24)
	m.lamps.append([Vector3(0, 0.36, 0), Vector3(r * 1.7, 0.1, r * 1.7), Color(1.0, 0.30, 0.05), 2, 1.4])
	m.mat(&"metal", CityKit.DARK)
	var n := int(r / 0.24)
	for i in range(-n, n + 1):
		var x := i * 0.24
		var half := sqrt(maxf(r * r - x * x, 0.0))
		if half > 0.2:
			m.box(Vector3(x, 0.29, 0), Vector3(0.045, 0.09, half * 2.0), 0.0)
	for z: float in [-r * 0.5, 0.0, r * 0.5]:
		m.box(Vector3(0, 0.27, z), Vector3(sqrt(r * r - z * z) * 2.0, 0.06, 0.07), 0.0)
	m.mat(&"plaster", Color(1.0, 0.50, 0.14), 3.2)
	for i in 8:
		var a := TAU * (i + 0.5) / 8.0
		m.box(Vector3(cos(a), 0, sin(a)) * (o + 0.005) + Vector3.UP * 0.15, Vector3(0.10, 0.07, 0.10), 0.02)
	for i in 6:
		var turn := Basis(Vector3.UP, PI / 6 * i)
		m.sun(Vector3(0, 0.17, 0), Vector3(o * 1.93, 0.3, o * 0.52), turn)
		if i % 2 == 0:
			m.solid(Vector3(0, 0.17, 0), Vector3(o * 1.95, 0.34, o * 0.72), turn)
	return CityKit.put(m.piece(id, &"steel", 2600.0, 230.0, Vector3i(4, 1, 4)))


## Light round the walls of a shaft, one for each storey: who is carried up flies past them.
static func ring(w: float, tint := Color(1.0, 0.62, 0.28)) -> StringName:
	var id := StringName("cv_ring_%d" % roundi(w * 10))
	if CityKit.has(id):
		return id
	var m := CityMesher.new()
	var h := w * 0.5
	for i in 4:
		m.push(Transform3D(Basis(Vector3.UP, PI / 2 * i), Vector3.ZERO))
		m.mat(&"metal", CityKit.DARK).box(Vector3(0, 0, -h + 0.05), Vector3(w, 0.26, 0.10), 0.0)
		m.mat(&"plaster", tint, 2.6).box(Vector3(0, 0, -h + 0.11), Vector3(w - 0.3, 0.09, 0.04), 0.0)
		m.pop()
	return CityKit.put(m.piece(id, &"steel", 60.0, 12.0, Vector3i(2, 1, 2), 120.0), &"none")


## Over the way into a shaft: an arrow up, and where it goes.
static func sign_() -> StringName:
	if CityKit.has(&"cv_sign"):
		return &"cv_sign"
	var m := CityMesher.new()
	m.mat(&"metal", CityKit.DARK).block(Vector3(0, 0, 0.07), Vector3(2.9, 0.78, 0.14), 0.03)
	m.mat(&"plaster", Color(1.0, 0.45, 0.10), 3.0)
	for s: float in [-1.0, 1.0]:
		m.bar(Vector3(-0.98, 0.26, 0.15), Vector3(-0.98 + s * 0.26, -0.02, 0.15), 0.11, 0.03)
	m.box(Vector3(-0.98, -0.06, 0.15), Vector3(0.11, 0.52, 0.03), 0.0)
	CityWords.write(m, "ROOF", Vector3(0.36, 0, 0.15), 0.46, 0.18)
	return CityKit.put(m.piece(&"cv_sign", &"steel", 40.0, 12.0, Vector3i(2, 1, 1), 90.0), &"none")


## Puts a vent into a plan, on what carries it, with the air over it. `high` counts from the vent.
static func add(p: CityPlan, at: Vector3, r: float, h: float, on := PackedInt32Array(), level := 0) -> int:
	var part := p.add(vent(r), Transform3D(Basis.IDENTITY, at), CityPart.PROP, level, on)
	p.nodes.append({part = part, node = make.bind(r, h), xf = Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.34)})
	return part
