class_name BigTrain
extends Node3D
## The goods train. It comes through every minute or so and stops for nothing under eight tonnes:
## a robot on the rails is hit by the whole train. What is tied to it goes along. Something
## heavier on the rails, or a piece of rail that is gone, throws it off: the wagons pile up as
## loose things, and the cistern wagon burns.

const SPEED := 25.0
const FIRST := 25.0           ## Seconds until the first one
const EVERY := 60.0           ## Seconds between two
const AFTER_WRECK := 75.0
const STOPS := 8000.0         ## kg that throws it off
const POINTS := 450.0
const READY := 1.5            ## Seconds before it starts when it is put together, out of sight
const STEP := 4.0             ## m between two places where the rail is looked at
const MOST_WRECKS := 7

signal coming
signal derailed(at: Vector3)
signal hit_something(what: Node3D)

const MAKE_UP: Array[StringName] = [&"engine", &"boxes", &"steel", &"cistern", &"covered", &"boxes"]
const BOX_COLORS: Array[Color] = [Color(0.70, 0.22, 0.08), Color(0.10, 0.27, 0.36), Color(0.62, 0.55, 0.40), Color(0.16, 0.32, 0.22), Color(0.75, 0.48, 0.10)]

var line: Curve3D
var speed := SPEED
var running := false
var broken := false           ## It is coming off the rails.
var wait := FIRST
var auto := true              ## false: only `call_now()` brings one
var at := 0.0                 ## How far along the line its nose is, m

var wagons: Array[BigBody] = []
var wrecks: Array[BigBody] = []

var _long := 0.0
var _off := 0.0               # where on the line it comes off
var _pull := 0.0
var _rail_ok := {}            # places where there was rail when the city was whole
var _clutter := {}            # places where something of the city reaches into its way
var _hit := {}
var _horns := 0
var _roll: Object
var _brakes: Object
var _play: Array[Vector3] = []   # of each wagon in its couplings: metres off its place, m/s, seconds until the jolt gets there
var _jolt := 0.0
var _front: BoxShape3D


func _ready() -> void:
	add_to_group(&"train")
	_long = line.get_baked_length()
	_front = BoxShape3D.new()


## Brings the next one at once.
func call_now() -> void:
	if not running:
		wait = 0.0


func _physics_process(dt: float) -> void:
	if not running:
		if auto or wait <= 0.0:
			wait -= dt
		# Everything it needs is made a little at a time beforehand: one wagon a tick.
		if wait <= READY and _prepare() and wait <= 0.0:
			_start()
		return
	_run(dt)


# ---------------------------------------------------------------- the way

## The place on the line `s` metres along; straight on past both ends.
func place(s: float) -> Vector3:
	if s < 0.0:
		return line.sample_baked(0.0) + (line.sample_baked(0.0) - line.sample_baked(1.0)) * -s
	if s > _long:
		return line.sample_baked(_long) + (line.sample_baked(_long) - line.sample_baked(_long - 1.0)) * (s - _long)
	return line.sample_baked(s)


func heading(s: float) -> Vector3:
	return (place(s + 0.5) - place(s - 0.5)).normalized()


## Looks at some more of the line, while the city is whole. True when all of it is known.
func _look_over(most := 1000) -> bool:
	while _rail_ok.size() * STEP < _long:
		if most <= 0:
			return false
		most -= 1
		var k := _rail_ok.size()
		_rail_ok[k] = _rail_at(k * STEP)
		_clutter[k] = _blocked(k * STEP).size() > 0
	return true


func _rail_at(s: float) -> bool:
	var p := place(s)
	return not Phys.ray(self, p + Vector3.UP * 0.6, p + Vector3.DOWN * 1.6, Layers.WORLD).is_empty()


func _query(s: float, long: float, mask: int) -> Array[Dictionary]:
	_front.size = Vector3(2.0, 2.4, long)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _front
	q.transform = Transform3D(Basis.looking_at(heading(s), Vector3.UP), place(s) + Vector3.UP * 2.0)
	q.collision_mask = mask
	var no: Array[RID] = []
	for i in wagons.size():
		if is_instance_valid(wagons[i]):
			no.append(wagons[i].get_rid())
	q.exclude = no
	return get_world_3d().direct_space_state.intersect_shape(q, 24)


func _blocked(s: float) -> Array[Dictionary]:
	return _query(s, 3.0, Layers.WORLD)


## False once a piece of the line is missing.
func whole() -> bool:
	for k: int in _rail_ok:
		if _rail_ok[k] and not _rail_at(k * STEP):
			return false
	return true


# ---------------------------------------------------------------- running

## One small step towards the next train. True when it stands ready at the start of the line.
func _prepare() -> bool:
	if not _look_over(16):
		return false
	if wagons.is_empty():
		if wrecks and not whole():
			wait = 20.0              # the line is closed: one wreck on broken rails is enough
			return false
		_tidy()
		at = 0.0
		speed = 0.0
		broken = false
	if not _all_there():
		_gone()                      # somebody broke one before it set off: a new train later
		return false
	if wagons.size() < MAKE_UP.size():
		wagons.append(_wagon(MAKE_UP[wagons.size()]))
	return wagons.size() == MAKE_UP.size()


## A wagon that was broken to pieces is freed, and stays in the list as something that is no longer
## there: the places of the others count from the front. Never read one without asking first.
func _there(i: int) -> bool:
	return i < wagons.size() and is_instance_valid(wagons[i]) and not wagons[i].is_queued_for_deletion()


func _all_there() -> bool:
	for i in wagons.size():
		if not _there(i):
			return false
	return true


func _start() -> void:
	speed = SPEED
	running = true
	_horns = 0
	_hit.clear()
	_play.clear()
	for i in wagons.size():
		_play.append(Vector3.ZERO)
	_set_places()
	_roll = Fx.loop(&"train_roll", wagons[0])
	coming.emit()


func _wagon(kind: StringName) -> BigBody:
	var b := BigBody.make(TrainLook.parts(kind), true, &"train", kind)
	b.stand(true)
	b.name = String(kind).to_pascal_case()
	b.push_as = 60000.0
	b.on_push = func(j: Vector3, _p: Vector3) -> void: _pull += j.dot(heading(at))
	b.on_velocity = func(p: Vector3) -> Vector3: return -b.global_basis.z * speed if running else Vector3.ZERO * p
	b.crash_radius = 2.5
	b.max_contacts_reported = 16
	b.tough = 0.4
	b.pieces_stay = 120.0
	b.top_level = true
	# In its place before it is in the world: moved there afterwards, it would sweep through
	# the middle of the city in one tick and throw what stands there.
	b.transform = _place_of(wagons.size())
	add_child(b)
	b.reset_physics_interpolation()
	if kind == &"engine":
		b._whole.set_instance_shader_parameter(&"lights", 1.0)
	b._whole.set_instance_shader_parameter(&"seed", randf())
	if kind == &"cistern":
		b.cutter = _cistern_broken.bind(b)
	if kind == &"boxes":
		# Each box its own colour: these are drawn part by part from the start.
		b._draw_parts()
		for p in b.parts:
			if p.tag == &"container":
				b._looks[p].set_instance_shader_parameter(&"paint", BOX_COLORS.pick_random())
	return b


func _place_of(i: int) -> Transform3D:
	var mid := at - TrainLook.LONG * 0.5 - i * TrainLook.GAP
	var a := place(mid + 5.0)
	var b := place(mid - 5.0)
	return Transform3D(Basis.looking_at(a - b, Vector3.UP), (a + b) * 0.5)


func _set_places() -> void:
	for i in wagons.size():
		if _there(i) and wagons[i].standing:
			wagons[i].global_transform = _place_of(i) * _sway(i)


## Heavy wagons on old rails: they roll and nod by where they are, and have play in their couplings.
func _sway(i: int) -> Transform3D:
	var k := clampf(speed / SPEED, 0.0, 1.0)
	var s := at - i * TrainLook.GAP
	var turn := Basis(Vector3.BACK, (0.008 * sin(s * 0.21 + i * 1.7) + 0.005 * sin(s * 0.47 + i)) * k)
	turn *= Basis(Vector3.RIGHT, 0.0022 * sin(s * 0.33 + i * 2.3) * k)
	var off := _play[i].x if i < _play.size() else 0.0
	return Transform3D(turn, Vector3(0, (0.012 + 0.012 * sin(s * 0.55 + i * 2.1)) * k, off))


## Something stops the nose for a moment: the blow runs back from wagon to wagon.
func _bump(power: float) -> void:
	_jolt = power
	for i in _play.size():
		_play[i].z = 0.001 + i * 0.07


func _rattle(dt: float) -> void:
	for i in _play.size():
		var p := _play[i]
		if p.z > 0.0:
			p.z -= dt
			if p.z <= 0.0:
				p.y += _jolt * (1.0 - 0.09 * i)
				if i > 0 and _jolt > 0.7:
					Fx.hit(place(at - i * TrainLook.GAP + 0.5) + Vector3.UP, Vector3.UP, 0.5, &"metal")
		p.y += (-70.0 * p.x - 4.5 * p.y) * dt
		p.x = clampf(p.x + p.y * dt, -0.35, 0.35)
		_play[i] = p


## Locked wheels on the rail.
func _brake_sparks() -> void:
	if speed < 3.0 or Engine.get_physics_frames() % 4 != 0:
		return
	var n := Engine.get_physics_frames() / 4
	for k in wagons.size():
		var i := (n + k) % wagons.size()
		if _there(i) and wagons[i].standing:
			var side := 0.78 if n % 2 == 0 else -0.78
			var wheel := wagons[i].global_transform * Vector3(side, 0.05, -5.3 if n % 4 < 2 else 5.3)
			Fx.hit(wheel, (heading(at) + Vector3.UP * 0.45).normalized(), 0.4 + 1.2 * speed / SPEED, &"metal")
			return


func _run(dt: float) -> void:
	if broken:
		speed = maxf(speed - 5.5 * dt, 0.0)
	else:
		speed = clampf(speed + _pull / 160000.0, 6.0, SPEED + 4.0)
		speed = move_toward(speed, SPEED, 2.0 * dt)
	_pull = 0.0
	at += speed * dt
	_rattle(dt)
	_set_places()
	if broken:
		_brake_sparks()
		if _brakes:
			_brakes.set(&"level", clampf(speed / SPEED, 0.0, 1.0))
		_come_off()
		return
	_ahead()
	if _roll:
		_roll.set(&"level", clampf(speed / SPEED, 0.0, 1.0))
	if _horns < 2 and at > _long * (0.18 + 0.2 * _horns):
		_horns += 1
		Fx.play(&"train_horn", place(at) + Vector3.UP * 4.0, 1.5, heading(at))
	if at - wagons.size() * TrainLook.GAP > _long:
		_gone()


func _gone() -> void:
	running = false
	wait = EVERY
	_stop_roll()
	for i in wagons.size():
		if _there(i):
			wagons[i].queue_free()
	wagons.clear()


func _stop_roll() -> void:
	if _brakes:
		_brakes.call(&"stop")
		_brakes = null
	if _roll:
		_roll.call(&"stop")
		_roll = null


## Looks at the rail and at what stands on it, just before the nose.
func _ahead() -> void:
	var k := int((at + 1.0) / STEP)
	# Rail at both ends of this stretch when the city was whole: the last one, where the line
	# leaves the block, has only one, and the train goes on there as if there were more.
	var had: bool = _rail_ok.get(k, false) and _rail_ok.get(k + 1, false)
	if had and not _rail_at(at + 1.0) and not _rail_at(at + 1.8):
		_derail()
		return
	var mask := Layers.LOOSE | Layers.ROBOTS | Layers.PLAYER
	var free: bool = _clutter.get(k, false) or _clutter.get(k - 1, false) or _clutter.get(k + 1, false)
	if not free:
		mask |= Layers.WORLD
	for r in _query(at + 0.6, 1.4, mask):
		var n := r.collider as Node3D
		if n:
			_ram(n, r.shape)
		if broken:
			return


func _ram(n: Node3D, shape: int) -> void:
	var who := Phys.owner_of(n)
	if who is RobotPart:
		who = (who as RobotPart).robot
	if who == null:
		who = n
	var id := who.get_instance_id()
	var now := Engine.get_physics_frames()
	if now - int(_hit.get(id, -1000)) < 30:
		return
	_hit[id] = now
	var dir := heading(at)
	var p := place(at) + Vector3.UP * 1.8
	var kg := Phys.mass(n)
	var h := Hit.make(Hit.CRUSH, POINTS, p, (dir + Vector3.UP * 0.18).normalized(), null, wagons[0] if _there(0) else null)
	h.speed = speed
	h.shape = shape
	if n.has_meta(&"by") and is_instance_valid(n.get_meta(&"by")):
		h.by = n.get_meta(&"by")
	if n.is_in_group(&"player"):
		h.amount = 45.0
		h.dir = (dir.cross(Vector3.UP) * (1.0 if randf() < 0.5 else -1.0) + Vector3.UP * 0.6 + dir * 0.4).normalized()
		h.push = 450.0 * 20.0
	elif kg < INF:
		h.push = minf(kg, 6000.0) * speed * 0.8
	# A part on its robot answers with the whole robot's weight. Its body takes the push, not the part.
	var bot: Robot = (n as RobotPart).robot if n is RobotPart and not (n as RobotPart).loose else null
	var shove := Vector3.ZERO
	if is_instance_valid(bot) and not bot.dead:
		shove = h.dir * h.push
		h.push = 0.0
	Fx.play(&"crash", p, clampf(kg / 1500.0, 0.6, 3.0) if kg < INF else 3.0, dir)
	Hit.deal(n, h)
	if shove != Vector3.ZERO and is_instance_valid(bot):
		bot.push(shove, p)
	hit_something.emit(who as Node3D)
	_bump(clampf(kg / 3000.0, 0.3, 2.0) if kg < INF else 2.0)
	if kg == INF:
		if not h.broke and n.collision_layer & Layers.WORLD:
			_derail()
	elif kg >= STOPS:
		_derail()


# ---------------------------------------------------------------- off the rails

func _derail() -> void:
	if broken:
		return
	broken = true
	_off = at
	var p := place(at)
	Fx.play(&"train_brake", p, 2.0, heading(at))
	Fx.play(&"crash", p + Vector3.UP * 2.0, 3.0, Vector3.UP)
	derailed.emit(p)
	_bump(2.4)
	for i in range(1, wagons.size()):
		if _there(i):
			_brakes = Fx.loop(&"train_brake", wagons[i])
			break
	if _there(0):
		_let_go(wagons[0], 1.0)


func _let_go(w: BigBody, side: float) -> void:
	var v := -w.global_basis.z * speed
	w.let_go(v, Vector3(0, side * 0.35, 0))
	w.apply_central_impulse(w.global_basis.x * -side * w.mass * 1.6)
	w.angular_damp = 0.4
	w.linear_damp = 0.0
	w.crash_scale = 2.0
	# It ploughs on instead of stopping where it lands.
	var slick := PhysicsMaterial.new()
	slick.friction = 0.28
	w.physics_material_override = slick


## Every wagon leaves the line where the first one did, or where it stops.
func _come_off() -> void:
	var all := true
	for i in wagons.size():
		if not _there(i) or not wagons[i].standing:
			continue
		var w := wagons[i]
		var nose := at - i * TrainLook.GAP
		if nose >= _off or speed < 0.5:
			_let_go(w, 1.0 if i % 2 == 0 else -1.0)
		else:
			all = false
	if all:
		running = false
		wait = AFTER_WRECK
		_stop_roll()
		for i in wagons.size():
			if _there(i):
				wrecks.append(wagons[i])
		wagons.clear()


func _cistern_broken(p: BigPart, hit: Hit, b: BigBody) -> bool:
	if p.tag != &"cistern":
		return false
	b.cutter = Callable()
	p.hp = 5000.0
	p.max_hp = 5000.0
	_cistern_goes_up(p, hit.by, b)
	return true


## A moment of fire, then the bang.
func _cistern_goes_up(p: BigPart, by: Variant, b: BigBody) -> void:
	var fire: Object = Fx.loop(&"fire", b, Vector3(0, 3.6, 0))
	await get_tree().create_timer(0.9, false, true).timeout
	fire.call(&"stop")
	if not is_instance_valid(b) or p.body() != b:
		return
	var who: Node = by if is_instance_valid(by) else null
	var c := b.global_transform * (p.xf * Vector3(0, 2.5, 0))
	Fx.play(&"blast", c, 3.5)
	Fx.play(&"car_blast", c, 2.2)
	Wreck.blast(c, 13.0, 420.0, 14000.0, who)
	b._draw_parts()
	for q: BigPart in b._looks:
		b._looks[q].set_instance_shader_parameter(&"scorch", 1.0)
	if running and not broken:
		_derail()


## Old wrecks go, the furthest first, once nobody looks at them.
func _tidy() -> void:
	wrecks = wrecks.filter(func(w: Variant) -> bool: return is_instance_valid(w))
	var cam := get_viewport().get_camera_3d()
	for w: BigBody in wrecks.duplicate():
		if wrecks.size() <= MOST_WRECKS - MAKE_UP.size():
			return
		if cam == null or not cam.is_position_in_frustum(w.global_position):
			wrecks.erase(w)
			w.queue_free()


func _exit_tree() -> void:
	_stop_roll()
