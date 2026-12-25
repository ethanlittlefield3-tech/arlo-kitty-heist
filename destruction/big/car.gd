class_name BigCar
extends BigBody
## A parked car: loose from the start, asleep until something touches it. Blows dent it. When it
## has had enough it burns, and blows up a moment later; the harder the last blow, the sooner.
## What is left is a burnt hulk: still cover, still something to throw.

const FUSE := 2.5             ## Seconds from fire to bang after a soft last blow.
const BANG := 6.0             ## Reach of the blast, m.
const BANG_POINTS := 180.0
const ALARMS := 2             ## Most car alarms at once.

enum { FINE, BURNING, BURNT }

static var _alarms := 0

var kind: StringName = &"sedan"
var color := Color.WHITE
var state := FINE
var fuse := 0.0

var _look: Dictionary
var _loops: Array = []
var _dent_at := -100
var _alarmed := false
var _glass := true


## Puts a car on the street. `at`: middle of it on the ground, front towards -Z.
static func park(a_kind: StringName, at: Transform3D, a_color := Color.WHITE) -> BigCar:
	var c := BigCar.new()
	c.kind = a_kind
	c.color = a_color
	c.transform = at
	c._look = CarLook.of(a_kind)
	var p := BigPart.make(0, &"car", _with_wheels(a_kind, c._look), Transform3D.IDENTITY, c._look.mass, 100.0 * clampf(c._look.mass / 2000.0, 1.0, 2.6))
	for b: Array in c._look.boxes:
		p.box(b[0], b[1])
	# It stands on its wheels: one block for each axle.
	var r: float = c._look.wheel_r
	for i in range(0, c._look.wheels.size(), 2):
		p.box(Vector3(c._look.wide * 0.96, r * 1.6, r * 1.7), Vector3(0, r * 0.8, (c._look.wheels[i] as Vector3).z))
	var one: Array[BigPart] = [p]
	c.take_parts(one)
	# Low, like a real one: it slides and tips before it rolls.
	c.center_of_mass = Vector3(0, c._look.high * 0.36, 0)
	c.tough = 1.0
	c._whole.set_instance_shader_parameter(&"paint", a_color)
	c._whole.set_instance_shader_parameter(&"seed", randf())
	c.add_to_group(&"car")
	c.let_go()
	c.sleeping = true
	return c


static var _whole_meshes := {}

## Body and wheels as one mesh: a parked car is one draw call.
static func _with_wheels(a_kind: StringName, look: Dictionary) -> Mesh:
	if not _whole_meshes.has(a_kind):
		var all: Array[BigPart] = [BigPart.make(0, &"", look.body, Transform3D.IDENTITY, 1.0, 1.0)]
		for w: Vector3 in look.wheels:
			all.append(BigPart.make(1, &"", look.wheel, Transform3D(Basis.IDENTITY, w), 1.0, 1.0))
		_whole_meshes[a_kind] = BigShape.merged(all)
	return _whole_meshes[a_kind]


func _draw_whole() -> void:
	# Kept as it is (not merged again), so that every sedan shares one mesh until it is dented.
	_whole = MeshInstance3D.new()
	_whole.mesh = parts[0].mesh
	add_child(_whole)


func _hurt(p: BigPart, amount: float, hit: Hit) -> void:
	if amount < 1.0 and hit.kind != Hit.SHAKE:
		return
	p.hp -= amount
	if hit.kind != Hit.SHAKE:
		_dent(hit, amount)
		_alarm()
	if state == FINE and p.hp <= 0.0:
		hit.broke = true
		_burn(clampf(FUSE + p.hp * 0.014, 0.3, FUSE), hit.by)
	elif state == BURNING and amount > 60.0:
		fuse = minf(fuse, 0.25)


func _dent(hit: Hit, amount: float) -> void:
	var now := Engine.get_physics_frames()
	if amount < 8.0 or now - _dent_at < 6 or _whole == null:
		return
	_dent_at = now
	var back := global_transform.affine_inverse()
	var dir := (back.basis * hit.dir).normalized()
	if dir.length() < 0.5:
		dir = Vector3.DOWN
	var k := clampf(amount / 100.0, 0.1, 1.6)
	var m := BigShape.dented(_whole.mesh, back * hit.at, dir, 0.16 + 0.26 * k, 0.8 + 0.7 * k)
	if m:
		_whole.mesh = m
	Fx.play(&"car_crush", hit.at, k, -hit.dir)
	if _glass and k > 0.35:
		_glass = false
		Fx.play(&"glass_break", global_transform * Vector3(0, _look.high * 0.8, 0), 0.7, hit.dir)


func _alarm() -> void:
	if _alarmed or state != FINE or _alarms >= ALARMS or not is_inside_tree():
		return
	_alarmed = true
	_alarms += 1
	var l: Object = Fx.loop(&"car_alarm", self)
	var t := create_tween()
	for i in 12:
		t.tween_callback(_lights.bind(1.0))
		t.tween_interval(0.3)
		t.tween_callback(_lights.bind(0.0))
		t.tween_interval(0.3)
	t.finished.connect(func() -> void: l.call(&"stop"))
	get_tree().create_timer(7.2, false).timeout.connect(func() -> void: _alarms = maxi(_alarms - 1, 0))


func _lights(on: float) -> void:
	if _whole and state != BURNT:
		_whole.set_instance_shader_parameter(&"lights", on)


func _burn(seconds: float, by: Node) -> void:
	state = BURNING
	fuse = seconds
	if by:
		set_meta(&"by", by)
	can_sleep = false
	sleeping = false
	_loops = [Fx.loop(&"fire", self, _look.fuel), Fx.loop(&"smoke", self, _look.fuel + Vector3(0, 0.6, 0))]
	set_physics_process(true)


## Water puts it out.
func douse() -> void:
	if state != BURNING:
		return
	state = FINE
	parts[0].hp = 30.0
	can_sleep = true
	_stop_loops()


func _stop_loops() -> void:
	for l: Object in _loops:
		l.call(&"stop")
	_loops.clear()


func _physics_process(dt: float) -> void:
	super(dt)
	if state == BURNING:
		fuse -= dt
		_whole.set_instance_shader_parameter(&"scorch", clampf(0.45 - fuse * 0.18, 0.0, 0.45))
		if fuse <= 0.0:
			_bang()


func _bang() -> void:
	state = BURNT
	can_sleep = true
	_stop_loops()
	var by: Node = get_meta(&"by") if has_meta(&"by") and is_instance_valid(get_meta(&"by")) else null
	var at := global_transform * center_of_mass
	var big := clampf(sqrt(mass / 1400.0), 0.9, 1.7)
	parts[0].hp = INF
	Fx.play(&"car_blast", at, big)
	Wreck.blast(at, BANG * big, BANG_POINTS, 8000.0, by)
	_whole.mesh = BigShape.dented(_with_wheels_off(), _look.fuel, Vector3.UP, 0.3, 1.6)
	_whole.set_instance_shader_parameter(&"scorch", 1.0)
	_whole.set_instance_shader_parameter(&"lights", 0.0)
	mass *= 0.75
	apply_impulse(Vector3(randf_range(-1.0, 1.0), 6.5, randf_range(-1.0, 1.0)) * mass, global_basis * Vector3(randf_range(-0.4, 0.4), 0, signf(_look.fuel.z) * 0.7))
	var smoke: Object = Fx.loop(&"smoke", self, Vector3(0, 0.8, 0))
	get_tree().create_timer(14.0, false).timeout.connect(func() -> void: smoke.call(&"stop"))
	_throw_wheels()


## The dents it has, without the wheels: they are at the end of the mesh.
func _with_wheels_off() -> Mesh:
	var n: int = (_look.body as Mesh).surface_get_array_len(0)
	var a := _whole.mesh.surface_get_arrays(0)
	var keep := PackedInt32Array()
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for i in range(0, idx.size(), 3):
		if idx[i] < n and idx[i + 1] < n and idx[i + 2] < n:
			keep.append(idx[i])
			keep.append(idx[i + 1])
			keep.append(idx[i + 2])
	if keep.is_empty():
		return _whole.mesh
	a[Mesh.ARRAY_INDEX] = keep
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.surface_set_material(0, _whole.mesh.surface_get_material(0))
	return m


func _throw_wheels() -> void:
	var r: float = _look.wheel_r
	for i in _look.wheels.size():
		var side := signf((_look.wheels[i] as Vector3).x)
		var p := BigPart.make(0, &"wheel", _look.wheel, Transform3D.IDENTITY, 60.0, 400.0)
		p.box(Vector3(r * 0.6, r * 1.7, r * 1.7))
		var w := BigBody.make([p] as Array[BigPart], false, &"")
		w.transform = global_transform * Transform3D(Basis.IDENTITY, _look.wheels[i])
		Game.home().add_child(w)
		w.reset_physics_interpolation()
		w._whole.set_instance_shader_parameter(&"scorch", 0.85)
		w.add_collision_exception_with(self)
		w.let_go(linear_velocity + global_basis * Vector3(side * randf_range(4, 9), randf_range(3, 8), randf_range(-4, 4)), Vector3(randf_range(-9, 9), 0, 0))
		w._goes_later(12.0)


func _exit_tree() -> void:
	_stop_loops()
