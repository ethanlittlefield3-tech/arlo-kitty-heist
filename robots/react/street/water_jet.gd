class_name WaterJet
extends Node3D
## The water out of a hydrant that was torn off its pipe: it stands in the street like a tree.
## It throws light things into the air and carries the exo up to the second floor, puts out what
## burns, and leaves a pool. What stands in the pool is wet: current jumps to it.

const LASTS := 28.0
const SPEED := 15.0            ## m/s at the pipe: about 9 m high
const FORCE := 16000.0         ## newtons: a crawler flies, a Bulwark only gets wet
const WIDE := 1.25
const POOL := 7.0
const DRIES := 16.0
const EVERY := 2               ## ticks

static var all: Array[WaterJet] = []

static var _column: ArrayMesh
static var _look: Shader

var _t := 0.0
var _mat: ShaderMaterial
var _pool_mat: ShaderMaterial
var _tree: MeshInstance3D
var _sound: RefCounted
var _shape := CylinderShape3D.new()
var _far := PackedFloat32Array()


static func start(at: Vector3) -> WaterJet:
	var j := WaterJet.new()
	j.position = at
	Game.home().add_child(j)
	j.reset_physics_interpolation()
	return j


func _enter_tree() -> void:
	all.append(self)


func _exit_tree() -> void:
	all.erase(self)


func _ready() -> void:
	add_to_group(&"water")
	_shape.radius = WIDE
	_mat = ShaderMaterial.new()
	_mat.shader = look().shader
	_tree = MeshInstance3D.new()
	_tree.mesh = column()
	_tree.material_override = _mat
	_tree.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tree.custom_aabb = AABB(Vector3(-3, 0, -3), Vector3(6, 11, 6))
	add_child(_tree)
	_make_pool()
	_sound = Fx.loop(&"water_pour", self, Vector3.UP * 3.0)
	Fx.play(&"splash", global_position + Vector3.UP * 0.5, 2.0, Vector3.UP)


## A wet film on the street. It uses the burst tank's water, long after the wave has gone by.
func _make_pool() -> void:
	for i in Flood.SECTORS:
		var a := TAU * i / Flood.SECTORS
		var d := Vector3(cos(a), 0, sin(a))
		var from := global_position + Vector3.UP * 0.5
		var most := POOL * (1.0 + 0.16 * sin(a * 3.0 + global_position.x) + 0.1 * sin(a * 7.0))
		var r := Phys.ray(self, from, from + d * most, Layers.WORLD)
		_far.append(maxf(from.distance_to(r.position) - 0.1, 0.4) if r else most)
	_pool_mat = ShaderMaterial.new()
	_pool_mat.shader = preload("res://destruction/big/flood.gdshader")
	_pool_mat.set_shader_parameter(&"reach", _far)
	_pool_mat.set_shader_parameter(&"age", 1.3)
	var m := MeshInstance3D.new()
	m.mesh = Flood._disc()
	m.material_override = _pool_mat
	m.position.y = 0.05
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.custom_aabb = AABB(Vector3(-9, -1, -9), Vector3(18, 2, 18))
	add_child(m)


## 1 at full pressure, 0 when the pipe is empty.
func flow() -> float:
	return clampf((LASTS - _t) / 6.0, 0.0, 1.0) * clampf(_t / 0.25, 0.1, 1.0)


func runs() -> bool:
	return _t < LASTS - 2.0


## Metres from the pipe to the top of the water.
func high() -> float:
	return SPEED * SPEED * flow() / (2.0 * GadgetKit.gravity())


## Metres from the pipe to the edge of the pool.
func pool() -> float:
	return POOL * clampf(_t / 7.0, 0.2, 1.0) if _t < LASTS + DRIES * 0.6 else 0.0


## Does somebody whose lowest place is there stand in it?
func wets(low: Vector3) -> bool:
	var d := low - global_position
	return d.y > -1.0 and d.y < 2.5 and Vector2(d.x, d.z).length() < pool()


func _process(_dt: float) -> void:
	_mat.set_shader_parameter(&"high", maxf(high(), 0.05))
	_mat.set_shader_parameter(&"flow", flow())
	_pool_mat.set_shader_parameter(&"front", clampf(_t / 7.0, 0.2, 1.0))
	_pool_mat.set_shader_parameter(&"wet", clampf((LASTS + DRIES - _t) / DRIES, 0.0, 1.0))


func _physics_process(dt: float) -> void:
	_t += dt
	if _t > LASTS + DRIES:
		queue_free()
		return
	if _t > LASTS and _tree.visible:
		_tree.visible = false
		_sound.call(&"stop")
	var n := Engine.get_physics_frames()
	if _tree.visible:
		_sound.set(&"level", flow())
		if n % EVERY == 0:
			_lift(dt * EVERY)
	if n % 20 == 0:
		_wet()


## Whatever is in the water goes up with it, as fast as the water does there and as well as its
## weight lets it.
func _lift(dt: float) -> void:
	var top := high()
	if top < 0.5:
		return
	_shape.height = top
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _shape
	q.transform = Transform3D(Basis.IDENTITY, global_position + Vector3.UP * (top * 0.5 + 0.1))
	q.collision_mask = Layers.LOOSE | Layers.ROBOTS | Layers.PLAYER
	var done := {}
	for r in get_world_3d().direct_space_state.intersect_shape(q, 24):
		var b := GadgetKit.heart(r.collider as Node3D)
		if b == null or done.has(b) or (b is RigidBody3D and Wreck.is_kept(b)):
			continue
		done[b] = true
		var at := GadgetKit.middle(b)
		var up := sqrt(maxf(SPEED * SPEED * flow() - 2.0 * GadgetKit.gravity() * maxf(at.y - global_position.y, 0.0), 0.0))
		if b is Exo:
			var add := clampf(up * 0.85 - (b as Exo).velocity.y, 0.0, 78.0 * dt)
			if add > 0.0:
				(b as Exo).kick(Vector3.UP * maxf(add, 1.05))
			continue
		var kg := Phys.mass(b)
		if kg == INF:
			continue
		var robot := Phys.robot_of(b) as Robot
		if robot:
			kg = robot.mass_total
			if robot.react:
				robot.react.soak()
		var gain := minf(FORCE * dt / kg, maxf(up - Phys.velocity_at(b, at).y, 0.0) * 0.4)
		if gain <= 0.0 or (robot and FORCE / kg < GadgetKit.gravity()):
			continue
		var side := Vector3(at.x - global_position.x, 0, at.z - global_position.z)
		Phys.push(b, (Vector3.UP + side.limit_length(1.0) * 0.18) * gain * kg, at)
		if robot and robot.react and robot.react.walks:
			robot.react.feet.throw_off()
		if b.has_method(&"douse"):
			b.call(&"douse")


func _wet() -> void:
	for n in get_tree().get_nodes_in_group(&"robots"):
		var r := n as Robot
		if r and r.react and not r.dead and wets(r.react.foot()):
			r.react.soak(4.0)
	if not _tree.visible:
		return
	for c in get_tree().get_nodes_in_group(&"car"):
		if c.has_method(&"douse") and Elements.beside(GadgetKit.middle(c), global_position + Vector3.UP * 0.5, 4.5):
			c.call(&"douse")


# ------------------------------------------------------------ how it looks

static func look() -> ShaderMaterial:
	if _look == null:
		_look = preload("res://robots/react/street/water_jet.gdshader")
	var m := ShaderMaterial.new()
	m.shader = _look
	return m


## One sheet of water that goes up inside, over the top and down again outside. UV.y is the way
## along it: 0 at the pipe, 1 at the top, 2 on the street. One metre high; the shader does the rest.
static func column() -> ArrayMesh:
	if _column:
		return _column
	var around := 26
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var rings: Array[Vector3] = []             # radius, height 0..1, along
	for i in 9:
		var k := i / 8.0
		rings.append(Vector3(0.15 + 0.3 * pow(k, 1.6), 1.0 - (1.0 - k) * (1.0 - k) * 1.0, k))
	for i in range(1, 11):
		var k := i / 10.0
		rings.append(Vector3(0.45 + 1.75 * k, 1.0 - k * k, 1.0 + k))
	for r in rings:
		for s in around + 1:
			var a := TAU * s / around
			v.append(Vector3(cos(a) * r.x, r.y, sin(a) * r.x))
			uv.append(Vector2(float(s) / around, r.z))
	var w := around + 1
	for r in rings.size() - 1:
		for s in around:
			var i := r * w + s
			idx.append_array(PackedInt32Array([i, i + 1, i + w, i + 1, i + w + 1, i + w]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	_column = ArrayMesh.new()
	_column.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return _column
