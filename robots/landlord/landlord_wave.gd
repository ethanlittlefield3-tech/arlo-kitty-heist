class_name LandlordWave
extends Node3D
## What runs out through the street when a foot or the whole Landlord comes down: a rolling front of
## dust, paving that jumps as it passes, a cracked place where it began, and cars that hop.
## The picture is worked out in the shaders from one number, how far the front has come.

const SPEED := 27.0
const STAY := 14.0                      ## seconds the broken paving lies there
const SINK := 3.0
const TOSS := 40                        ## loose things one wave throws, at most
## What a slab is the colour of (linear), by what it broke out of.
const STONE := {&"asphalt": Color(0.075, 0.072, 0.078), &"concrete": Color(0.235, 0.215, 0.20), &"brick": Color(0.22, 0.09, 0.06), &"dirt": Color(0.12, 0.085, 0.055)}

static var _front_mesh: MultiMesh
static var _slab_mesh: ArrayMesh
static var _slab_mat: ShaderMaterial

var by: Robot
var r := 2.0
var far := 36.0
var points := 26.0
var power := 1.5
var _done := false                      ## the player had it
var _dust := 0.0
var _front: MultiMeshInstance3D
var _slabs: MultiMeshInstance3D
var _loose: Array[Array] = []           ## [how far away, body], nearest first
var _age := 0.0


static func start(from: Robot, at: Vector3, how_far: float, harm: float, strength: float) -> LandlordWave:
	var w := LandlordWave.new()
	w.by = from
	w.far = how_far
	w.points = harm
	w.power = strength
	w.position = at
	w.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	Game.home().add_child(w)
	return w


func _ready() -> void:
	_front = MultiMeshInstance3D.new()
	_front.multimesh = _puffs()
	_front.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_front.custom_aabb = AABB(Vector3(-far - 4.0, -0.5, -far - 4.0), Vector3(far * 2.0 + 8.0, 5.0, far * 2.0 + 8.0))
	add_child(_front)
	_show(0.0)
	_break_up()
	LandlordMark.leave(Game.home(), global_position, clampf(far * 0.42, 6.0, 15.0), STAY)
	for b in Phys.around(self, global_position, far * 0.8, Layers.LOOSE, 128):
		var d := b.global_position - global_position
		if absf(d.y) < 2.5:
			d.y = 0.0
			_loose.append([d.length(), b])
	_loose.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	_loose.resize(mini(_loose.size(), TOSS))


func _physics_process(dt: float) -> void:
	_age += dt
	if r < far:
		_run(dt)
	elif _front.visible:
		_front.visible = false
	if _slabs:
		_slab_state()
	if _age > STAY + SINK:
		queue_free()


func _run(dt: float) -> void:
	var before := r
	r = minf(r + SPEED * dt, far)
	var k := clampf(1.0 - r / far, 0.0, 1.0)
	_show(k)
	_dust += r - before
	if _dust > 4.0:
		_dust = 0.0
		for i in 5:
			var a := randf() * TAU
			Fx.hit(global_position + Vector3(cos(a), 0, sin(a)) * r, Vector3.UP, 0.6 * k, &"asphalt")
	while not _loose.is_empty() and _loose[0][0] < r:
		_hop(_loose.pop_front()[1], k)
	if _done or points <= 0.0 or not is_instance_valid(by) or not is_instance_valid(by.target):
		return
	var who: Node3D = by.target
	var d := who.global_position - global_position
	var up := d.y
	d.y = 0.0
	if d.length() < r and d.length() >= before - 1.0 and up < 1.3 and up > -2.0:
		_done = true
		var way := d.normalized()
		var harm := points
		if points > 30.0 and by is Landlord:
			harm = (by as Landlord).blow(points)
		Hit.deal(who, Hit.make(Hit.SLAM, harm * (0.85 + 0.15 * k), who.global_position - way, way + Vector3.UP * 0.9, by, by, 4200.0 * power * (0.4 + 0.6 * k)))


## Over: the wave is thrown away with the robot that made it.
func stop() -> void:
	r = far
	_loose.clear()
	_age = maxf(_age, STAY - 2.0)


func _hop(b: Variant, k: float) -> void:
	if not is_instance_valid(b) or not (b as Node3D).is_inside_tree():
		return
	var body := b as Node3D
	var d := body.global_position - global_position
	d.y = 0.0
	# Up and a little out, and pushed under one side, so a car lands on its springs crooked.
	var kg := minf(Phys.mass(body), 9000.0)
	var side := Vector3(randf_range(-0.5, 0.5), 0.0, randf_range(-0.5, 0.5))
	Phys.push(body, (Vector3.UP * 3.6 + d.normalized() * 1.6) * kg * power * (0.35 + 0.65 * k), body.global_position + side)


func _show(k: float) -> void:
	_front.set_instance_shader_parameter(&"radius", r)
	_front.set_instance_shader_parameter(&"high", minf(power, 1.7) * (0.7 + 1.5 * sqrt(1.0 - k)) + 0.05)
	_front.set_instance_shader_parameter(&"fade", minf(k * 1.6, 1.0))


## Paving that comes loose. Each slab knows how far out it lies; the shader does the rest.
func _break_up() -> void:
	var want := int(far * 2.4)
	var put: Array[Transform3D] = []
	var out := PackedFloat32Array()
	var tints := PackedColorArray()
	var space := get_world_3d().direct_space_state
	for i in want:
		# More of them near the middle, where it hit.
		var d := 2.0 + (far * 0.8 - 2.0) * pow(randf(), 1.6)
		var a := randf() * TAU
		var p := global_position + Vector3(cos(a) * d, 0.0, sin(a) * d)
		var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.9, p + Vector3.DOWN * 1.2, Layers.WORLD)
		var hit := space.intersect_ray(q)
		if hit.is_empty() or hit.normal.y < 0.95 or hit.position.distance_to(q.from) < 0.05:
			continue
		var s := randf_range(0.45, 1.0) * lerpf(1.25, 0.6, d / far)
		put.append(Transform3D(Basis(Vector3.UP, randf() * TAU).scaled(Vector3(s, s, s)), hit.position - global_position))
		out.append(d)
		tints.append(STONE.get(Phys.surface(hit.collider), STONE[&"concrete"]))
	if put.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.use_colors = true
	mm.mesh = _slab()
	mm.instance_count = put.size()
	for i in put.size():
		mm.set_instance_transform(i, put[i])
		mm.set_instance_color(i, tints[i])
		mm.set_instance_custom_data(i, Color(out[i] / 64.0, randf(), randf(), randf()))
	_slabs = MultiMeshInstance3D.new()
	_slabs.multimesh = mm
	_slabs.custom_aabb = AABB(Vector3(-far, -1.0, -far), Vector3(far * 2.0, 5.0, far * 2.0))
	_slabs.visibility_range_end = 140.0
	add_child(_slabs)
	_slab_state()


func _slab_state() -> void:
	_slabs.set_instance_shader_parameter(&"age", _age)
	_slabs.set_instance_shader_parameter(&"power", power)
	_slabs.set_instance_shader_parameter(&"sink", clampf((_age - STAY) / SINK, 0.0, 1.0))


## The front and one slab, hidden: what hangs on the robot has its shaders made with it, and the
## first slam in a fight is no hitch.
static func ready_made() -> Array[MultiMeshInstance3D]:
	var front := MultiMeshInstance3D.new()
	front.multimesh = _puffs()
	front.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var one := MultiMesh.new()
	one.transform_format = MultiMesh.TRANSFORM_3D
	one.use_custom_data = true
	one.use_colors = true
	one.mesh = _slab()
	one.instance_count = 1
	var slab := MultiMeshInstance3D.new()
	slab.multimesh = one
	return [front, slab]


## The front: balls of dust all the way round, a thin second row behind them.
static func _puffs() -> MultiMesh:
	if _front_mesh:
		return _front_mesh
	const FRONT := 88
	const BEHIND := 40
	var card := QuadMesh.new()
	card.size = Vector2(2, 2)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://robots/landlord/wave.gdshader")
	card.material = mat
	var luck := RandomNumberGenerator.new()
	luck.seed = 5
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = card
	mm.instance_count = FRONT + BEHIND
	for i in FRONT + BEHIND:
		var front := i < FRONT
		var way := (i + luck.randf() * 0.8) / FRONT if front else (i - FRONT + luck.randf()) / BEHIND
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(way, luck.randf() * 0.12 if front else luck.randf_range(0.4, 1.0), luck.randf(), luck.randf()))
	_front_mesh = mm
	return mm


## A broken slab of paving: a crooked five-sided plate, flat faces.
static func _slab() -> ArrayMesh:
	if _slab_mesh:
		return _slab_mesh
	var rim: PackedVector2Array = [Vector2(0.62, 0.05), Vector2(0.2, 0.55), Vector2(-0.42, 0.44), Vector2(-0.6, -0.16), Vector2(0.08, -0.52)]
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	t.set_smooth_group(-1)
	const HALF := 0.11
	for i in rim.size():
		var a := rim[i]
		var b := rim[(i + 1) % rim.size()]
		var at := Vector3(a.x, HALF, a.y)
		var bt := Vector3(b.x, HALF, b.y)
		var al := Vector3(a.x * 0.86, -HALF, a.y * 0.86)
		var bl := Vector3(b.x * 0.86, -HALF, b.y * 0.86)
		for v: Vector3 in [Vector3(0, HALF, 0), at, bt, Vector3(0, -HALF, 0), bl, al, at, al, bt, bt, al, bl]:
			t.set_color(Color.WHITE if v.y > 0.0 else Color(0.45, 0.42, 0.4))
			t.add_vertex(v)
	t.generate_normals()
	_slab_mesh = t.commit()
	_slab_mat = ShaderMaterial.new()
	_slab_mat.shader = preload("res://robots/landlord/slab.gdshader")
	_slab_mesh.surface_set_material(0, _slab_mat)
	return _slab_mesh
