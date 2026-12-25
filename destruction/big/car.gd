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

var _flat := -1.0              # 0 .. 1: how far a roller has pressed it, below 0: not at all
var _way := Vector3.ZERO       # that roller's, in the car's own space
var _span := Vector2.ZERO
var _alarm_on: Array = []      # the alarm's sound and the blinking of its lights
var _look: Dictionary
var _dust := 0.0               # what fell on it when something came down nearby
var _settling: Tween
var _loops: Array = []
var _dent_at := -100
var _alarmed := false
var _glass := true
var _gone := {}                # ids of what was torn off
var _banging := false          # its own blast is on its way
var _dents: Array[Array] = []  # [at, dir, deep, wide]: a door that comes off late has them too
var _fresh: Array[Array] = []  # dents that wait for their picture
var _jobs: Array[Array] = []   # [work, then, out]: changes to its mesh, one after the other
var _task := -1                # the first of them is being worked out


## Puts a car on the street. `at`: middle of it on the ground, front towards -Z.
static func park(a_kind: StringName, at: Transform3D, a_color := Color.WHITE) -> BigCar:
	var c := BigCar.new()
	c.kind = a_kind
	c.color = a_color
	c.transform = at
	c._look = CarLook.of(a_kind)
	var p := BigPart.make(0, &"car", with_wheels(a_kind, c._look), Transform3D.IDENTITY, c._look.mass, 100.0 * clampf(c._look.mass / 2000.0, 1.0, 2.6))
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
	c._whole.set_instance_shader_parameter(&"gloss", 1.0)
	c.add_to_group(&"car")
	if not Wreck.landed.is_connected(BigCar._came_down):
		Wreck.landed.connect(BigCar._came_down)
	c.let_go()
	c.sleeping = true
	return c


const HEAVY := 3000.0         ## kg that come down in one piece before they raise dust.
static var _dusted_at := -1

## Something heavy came down: the cars round it get their coat of dust. One landing a tick is
## enough, a falling house has hundreds.
static func _came_down(at: Vector3, kg: float, speed: float) -> void:
	var now := Engine.get_physics_frames()
	if kg < HEAVY or speed < 3.0 or now == _dusted_at:
		return
	_dusted_at = now
	var reach := minf(5.0 + 1.7 * sqrt(kg / 1000.0), 45.0)
	var much := clampf(kg / 80000.0, 0.12, 0.9)
	for c: Node in (Engine.get_main_loop() as SceneTree).get_nodes_in_group(&"car"):
		if c is BigCar:
			var near := 1.0 - (c as BigCar).global_position.distance_to(at) / reach
			if near > 0.0:
				(c as BigCar).dust(much * minf(near * 1.6, 1.0))


## Lets dust settle on it, up to 1 in all.
func dust(much: float) -> void:
	if _whole == null or _dust >= 0.95 or not is_inside_tree():
		return
	var was: float = _whole.get_instance_shader_parameter(&"dusty") if _dust > 0.0 else 0.0
	_dust = minf(_dust + much, 1.0)
	if _settling:
		_settling.kill()
	_settling = create_tween()
	_settling.tween_method(func(v: float) -> void:
		if _whole:
			_whole.set_instance_shader_parameter(&"dusty", v), was, _dust, 2.0)


static var _whole_meshes := {}

## Body and wheels as one mesh: a parked car is one draw call.
static func with_wheels(a_kind: StringName, look: Dictionary) -> Mesh:
	if not _whole_meshes.has(a_kind):
		var all := MeshCut.arrays(look.body)
		var from_afar: Array = (look.body.get_meta(&"simpler") as Array).duplicate(true)
		for w: Vector3 in look.wheels:
			CarParts.join(from_afar, look.wheel.get_meta(&"simpler"), (all[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
			MeshCut.add(all, MeshCut.arrays(look.wheel), w)
		_whole_meshes[a_kind] = BigShape.car_mesh(all, [], from_afar)
	return _whole_meshes[a_kind]


func _draw_whole() -> void:
	# Kept as it is (not merged again), so that every sedan shares one mesh until it is dented.
	_whole = MeshInstance3D.new()
	_whole.mesh = parts[0].mesh
	add_child(_whole)
	_draw_shade()


const SHADE := "res://city/kit/shade.gd"

## The sun draws every car up to four times: it gets a few plain boxes to draw instead, one mesh
## for all cars of a kind. What is torn off throws its own shadow.
func _draw_shade() -> void:
	if not ResourceLoader.exists(SHADE):
		return
	var boxes: Array = _look.boxes.duplicate()
	var r: float = _look.wheel_r
	for i in range(0, _look.wheels.size(), 2):
		boxes.append([Vector3(_look.wide * 0.9, r * 1.7, r * 1.8), Vector3(0, r * 0.9, (_look.wheels[i] as Vector3).z)])
	add_child((load(SHADE) as GDScript).call(&"body", kind, boxes, 160.0) as Node)
	_whole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Drops the plain boxes: from now on it throws the shadow of what it really looks like.
func _own_shadow() -> void:
	if has_node(^"Shade"):
		get_node(^"Shade").queue_free()
		_whole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func _hurt(p: BigPart, amount: float, hit: Hit) -> void:
	if amount < 1.0 and hit.kind != Hit.SHAKE:
		return
	if _flat >= 0.0 and state != BURNING:
		return                       # a plate of scrap: nothing left to break or to burn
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
	_crumple(back * hit.at, dir, 0.16 + 0.26 * k, 0.8 + 0.7 * k)
	Fx.play(&"car_crush", hit.at, k, -hit.dir)
	if _glass and k > 0.35:
		_glass = false
		Fx.play(&"glass_break", global_transform * Vector3(0, _look.high * 0.8, 0), 0.7, hit.dir)


func _crumple(at: Vector3, dir: Vector3, deep: float, wide: float) -> void:
	_fresh.append([at, dir, deep, wide])
	if _bent.has(self):
		return
	_bent.append(self)
	_watch()


## Cars with dents nobody has seen yet. A blast hits a whole row of them at once: one car a
## picture, with everything that hit it since.
static var _bent: Array[BigCar] = []
## Cars whose mesh is being worked out on another thread.
static var _busy: Array[BigCar] = []
static var _watching := false


static func _watch() -> void:
	if not _watching:
		_watching = true
		(Engine.get_main_loop() as SceneTree).process_frame.connect(BigCar._look_on)


## Once a picture: shows what is ready, and starts on the next dented car.
static func _look_on() -> void:
	while not _bent.is_empty():
		var c: Variant = _bent.pop_front()
		if is_instance_valid(c) and (c as BigCar)._press_in():
			break
	for c: BigCar in _busy.duplicate():
		if WorkerThreadPool.is_task_completed(c._task):
			c._show()
	if _bent.is_empty() and _busy.is_empty():
		_watching = false
		(Engine.get_main_loop() as SceneTree).process_frame.disconnect(BigCar._look_on)


## Has the dents that wait worked out. False when there was nothing to do.
func _press_in() -> bool:
	if _fresh.is_empty() or _whole == null:
		return false
	var fresh := _take_fresh()
	_change(func(a: Array, _out: Dictionary) -> void: BigShape.press(a, fresh))
	return true


func _take_fresh() -> Array[Array]:
	var out := _fresh.duplicate()
	for d in _fresh:
		if _dents.size() < 24:
			_dents.append(d)
	_fresh.clear()
	return out


## Changes its mesh without holding the game up: `work(arrays, out)` runs on another thread and
## changes the arrays (or answers others in `out.car`); a picture or two later the car looks like
## that, and `then(out)` is called. One after the other, in the order they were asked for.
## `work` must keep away from the scene.
func _change(work: Callable, then := Callable()) -> void:
	_jobs.append([work, then, {}])
	if _task < 0:
		_work()


func _work() -> void:
	var a := MeshCut.arrays(_whole.mesh)
	var work: Callable = _jobs[0][0]
	var out: Dictionary = _jobs[0][2]
	_task = WorkerThreadPool.add_task(func() -> void:
		out.car = a
		work.call(a, out)
		out.parts = BigShape.split(out.car), true, "car")
	_busy.append(self)
	_watch()


func _show() -> void:
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	_busy.erase(self)
	var job: Array = _jobs.pop_front()
	if _whole:
		# (Pressed flat, its windows are dark scrap like the rest.)
		_whole.mesh = BigShape.car_mesh(job[2].car, job[2].parts) if _flat < 0.0 else MeshCut.mesh(job[2].car, BigShape.material())
	if job[1]:
		(job[1] as Callable).call(job[2])
	if not _jobs.is_empty():
		_work()


## Waits until it looks as it should: for tests, and for a car that is about to be gone.
func settle() -> void:
	_press_in()
	while _task >= 0:
		_show()


# ---------------------------------------------------------------- torn off by hand

## What a hand can still tear off: [{id, at, out, kg}], all in the car's own space.
func rip_spots() -> Array[Dictionary]:
	if state == BURNING or _flat >= 0.0:
		return []
	# A rim that welded itself to its axle stays.
	return CarParts.spots(_look).filter(func(d: Dictionary) -> bool: return not _gone.has(d.id) and not (state == BURNT and String(d.id).begins_with("wheel")))


## Tears it off. Answers the loose piece, exactly where it was (or null when it is gone already).
## Its meta `rip_way` says what it is: cardoor, hood, wheel.
func rip_off(id: StringName, by: Node = null) -> RigidBody3D:
	if _gone.has(id) or _whole == null or _flat >= 0.0 or state == BURNT and String(id).begins_with("wheel"):
		return null
	var spot: Dictionary = {}
	for d in CarParts.spots(_look):
		if d.id == id:
			spot = d
	if spot.is_empty():
		return null
	_gone[id] = true
	_alarm()
	var body: BigBody
	if String(id).begins_with("wheel"):
		body = _wheel_off(int(String(id).get_slice("_", 1)), spot.kg)
	else:
		body = _panel_off(id, spot.kg)
	body.set_meta(&"rip_way", &"wheel" if String(id).begins_with("wheel") else &"hood" if id == &"hood" else &"cardoor")
	if by:
		body.set_meta(&"by", by)
	Game.home().add_child(body)
	body.reset_physics_interpolation()
	for u: StringName in [&"paint", &"seed", &"scorch", &"gloss", &"dusty"]:
		body._whole.set_instance_shader_parameter(u, _whole.get_instance_shader_parameter(u))
	_apart(body, 1.2)
	body.let_go(linear_velocity, angular_velocity)
	body._goes_later(45.0)
	return body


func _panel_off(id: StringName, kg: float) -> BigBody:
	var boxes: Array = []
	if id == &"hood":
		var h: Dictionary = _look.hood
		var ys: Array = h.y
		var y0: float = ys[0].y
		var y1: float = ys[-1].y
		var turn := Basis(Vector3.RIGHT, -atan2(y1 - y0, h.z1 - h.z0))
		boxes = [[Vector3(h.half * 2.0, 0.07, h.z1 - h.z0), Vector3(0, (y0 + y1) * 0.5 - 0.01, (h.z0 + h.z1) * 0.5), turn]]
	elif not CarParts.panel(_look, id).is_empty():
		var d := CarParts.panel(_look, id)
		var b: AABB = d.box
		var way: Vector3 = d.out
		# As thick as its back, on the skin's side of the cut.
		var across := Vector3.ONE - way.abs()
		boxes = [[b.size * across + way.abs() * 0.09, b.get_center() * across + way * (d.face - 0.04), Basis.IDENTITY]]
		if d.has("pane"):
			Fx.play(&"glass_break", global_transform * (d.at as Vector3), 0.5, global_basis * way)
	else:
		var d: Dictionary = _look.door
		var x := -1.0 if id == &"door_l" else 1.0
		var r := Rect2(d.side[0], Vector2.ZERO)
		for q: Vector2 in d.side:
			r = r.expand(q)
		var top: float = minf(d.belt, r.end.y)
		var out: float = d.skin.call((r.position.y + top) * 0.5) - 0.06
		boxes = [[Vector3(0.13, top - r.position.y, r.size.x), Vector3(x * out, (r.position.y + top) * 0.5, r.get_center().x), Basis.IDENTITY]]
		if r.end.y > top + 0.1:
			boxes.append([Vector3(0.06, 0.07, r.size.x * 0.6), Vector3(x * (d.house.call(r.end.y) - 0.02), r.end.y - 0.04, r.end.x - r.size.x * 0.3), Basis.IDENTITY])
			boxes.append([Vector3(0.06, r.end.y - top, 0.07), Vector3(x * (d.house.call((r.end.y + top) * 0.5) - 0.02), (r.end.y + top) * 0.5, r.end.x - 0.04), Basis.IDENTITY])
		if r.end.y > top + 0.1:
			Fx.play(&"glass_break", global_transform * Vector3(x * out, top + 0.2, r.get_center().x), 0.5, global_basis * Vector3(x, 0, 0))
	var room := &"bay" if id == &"hood" else &"cabin" if CarParts.panel(_look, id).is_empty() else &"hold"
	var as_new := _dents.is_empty() and _fresh.is_empty() and _gone.size() == 1
	var open := not _gone.has(room)
	_gone[room] = true
	_own_shadow()                # plain boxes would let the sun shine on the floor inside
	mass = maxf(mass - kg, 200.0)
	var mid: Vector3 = boxes[0][1]
	if id != &"hood" and boxes.size() > 1:
		mid.y += 0.12
	var body := _loose(boxes, mid, kg, id)
	# What the cut needs is made here, not on the other thread, should nobody have done it yet.
	CarParts.warm(kind)
	var of := kind
	var fresh := _take_fresh()
	var dents := _dents.duplicate()
	_change(func(a: Array, out: Dictionary) -> void:
		var got: Dictionary
		if as_new:
			got = CarParts.whole_cut(of, id)
		else:
			BigShape.press(a, fresh)
			got = CarParts.cut(a, of, id, open, dents)
		out.car = got.car
		out.piece = got.piece
		out.piece[Mesh.ARRAY_VERTEX] = Transform3D(Basis.IDENTITY, -mid) * (out.piece[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		out.piece_parts = BigShape.split(out.piece), _dress.bind(weakref(body)))
	return body


## The torn piece gets its look, in the same picture in which the car gets its hole.
func _dress(out: Dictionary, who: WeakRef) -> void:
	var body := who.get_ref() as BigBody
	if body == null:
		return
	body.parts[0].mesh = BigShape.car_mesh(out.piece, out.piece_parts)
	if body._whole:
		body._whole.mesh = body.parts[0].mesh


## A body of its own for a piece, `mid` of the car in its middle. `boxes`: [size, middle, turn].
func _loose(boxes: Array, mid: Vector3, kg: float, id: StringName) -> BigBody:
	var p := BigPart.make(0, id, ArrayMesh.new(), Transform3D.IDENTITY, kg, 500.0)
	for b: Array in boxes:
		p.box(b[0], b[1] - mid, b[2])
	var one: Array[BigPart] = [p]
	var body := BigBody.make(one, false, &"")
	body.transform = global_transform * Transform3D(Basis.IDENTITY, mid)
	body.tough = 0.2
	return body


func _wheel_off(i: int, kg: float) -> BigBody:
	var from: int = MeshCut.points(_look.body)
	var each: int = MeshCut.points(_look.wheel)
	var fresh := _take_fresh()
	_change(func(a: Array, _out: Dictionary) -> void:
		BigShape.press(a, fresh)
		MeshCut.without(a, from + i * each, from + (i + 1) * each))
	mass = maxf(mass - kg, 200.0)
	_corner_drops(i)
	sleeping = false
	var b := _wheel_body(kg)
	b.transform = global_transform * Transform3D(Basis.IDENTITY, _look.wheels[i])
	return b


## Without wheel `i` that corner has nothing to stand on any more: its axle's block shrinks to the
## other side.
func _corner_drops(i: int) -> void:
	var owner_id: int = get_shape_owners()[_look.boxes.size() + i / 2]
	var other := i ^ 1
	if _gone.has(StringName("wheel_%d" % other)):
		shape_owner_set_disabled(owner_id, true)
	else:
		var s := shape_owner_get_shape(owner_id, 0) as BoxShape3D
		var x := signf((_look.wheels[other] as Vector3).x)
		var t := shape_owner_get_transform(owner_id)
		t.origin.x = x * s.size.x * 0.375
		s.size.x *= 0.25
		shape_owner_set_transform(owner_id, t)


func _wheel_body(kg: float) -> BigBody:
	var r: float = _look.wheel_r
	var p := BigPart.make(0, &"wheel", _look.wheel, Transform3D.IDENTITY, kg, 400.0)
	p.box(Vector3(r * 0.6, r * 1.7, r * 1.7))
	return BigBody.make([p] as Array[BigPart], false, &"")


func _alarm() -> void:
	if _alarmed or _flat >= 0.0 or state != FINE or _alarms >= ALARMS or not is_inside_tree():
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
	_alarm_on = [l, t]
	get_tree().create_timer(7.2, false).timeout.connect(func() -> void: _alarms = maxi(_alarms - 1, 0))


func _lights(on: float) -> void:
	if _whole and state != BURNT:
		_whole.set_instance_shader_parameter(&"lights", on)


const PRESSED := 0.3          ## Seconds until all of it is flat.
const PLATE := 0.34           ## m, what is left of its height

## A roller drives over it: pressed flat from the end where the roller is. What stays is a plate of
## scrap that can still be hooked, tied, caught and thrown, and that does not burn. `from`: the
## middle of the roller, `way`: where it drives. Calling it again while it lies there does nothing.
func flatten(from: Vector3, way: Vector3, by: Node = null) -> void:
	if _flat >= 0.0 or _whole == null or state == BURNING:
		return
	_flat = 0.0
	if by:
		set_meta(&"by", by)
	if _alarm_on:
		(_alarm_on[0] as Object).call(&"stop")
		(_alarm_on[1] as Tween).kill()
		_alarm_on = []
	_lights(0.0)
	_glass = false
	Fx.play(&"car_crush", global_transform * center_of_mass, 1.6, Vector3.UP)
	Fx.play(&"glass_break", global_transform * Vector3(0, _look.high * 0.8, 0), 1.0, Vector3.UP)
	# It may lie on its side or on its roof: what is up is the side of it that looks up.
	var up := (global_basis.inverse() * Vector3.UP).normalized()
	var axis := up.abs().max_axis_index()
	var sky := Vector3.ZERO
	sky[axis] = signf(up[axis])
	var box := _whole.mesh.get_aabb()
	var mid := box.get_center()
	var low := mid.dot(sky) - box.size[axis] * 0.5
	_way = global_basis.inverse() * way
	_way = (_way - sky * _way.dot(sky)).normalized() if _way.length() > 0.1 else Vector3.BACK
	if (mid - global_transform.affine_inverse() * from).dot(_way) < 0.0:
		_way = -_way                 # it came from the other end
	var reach := box.size.dot(_way.abs()) * 0.5
	_span = Vector2(mid.dot(_way) - reach - 0.6, mid.dot(_way) + reach + 0.6)
	_own_shadow()
	if state == FINE:
		_wheels_off()
		_squeeze_wheels_out()
	_whole.set_instance_shader_parameter(&"press", Vector4(sky.x, sky.y, sky.z, low))
	_whole.set_instance_shader_parameter(&"roll", Vector4(_way.x, _way.y, _way.z, _span.x))
	# One low box instead of all it had.
	for id in get_shape_owners():
		remove_shape_owner(id)
	_owner_part.clear()
	var size := box.size
	size[axis] = PLATE
	var p := parts[0]
	p.box_xf.clear()
	p.box_size.clear()
	mid += sky * (low + PLATE * 0.5 + 0.01 - mid.dot(sky))
	p.box(size, mid)
	_add_shapes(p)
	center_of_mass = mid
	sleeping = false
	set_physics_process(true)


func _squeeze_wheels_out() -> void:
	for i in _look.wheels.size():
		var id := StringName("wheel_%d" % i)
		if _gone.has(id):
			continue
		_gone[id] = true
		var side := signf((_look.wheels[i] as Vector3).x)
		var w := _wheel_body(60.0)
		w.transform = global_transform * Transform3D(Basis.IDENTITY, (_look.wheels[i] as Vector3) + Vector3(side * 0.35, 0.05, 0))
		Game.home().add_child(w)
		w.reset_physics_interpolation()
		w.add_collision_exception_with(self)
		w.let_go(linear_velocity + global_basis * Vector3(side * randf_range(2.5, 5.0), randf_range(0.5, 2.0), randf_range(-1.0, 1.0)))
		w._goes_later(20.0)


func _burn(seconds: float, by: Node) -> void:
	if _flat >= 0.0:
		return                       # pressed flat: no tank, and no wheels to come down on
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


func _skids(normal: Vector3, b: Basis) -> bool:
	return _flat >= 0.0 or normal.dot(b.y) < 0.75 or _gone.size() > 0 and state == BURNT


func _stop_loops() -> void:
	for l: Object in _loops:
		l.call(&"stop")
	_loops.clear()


func _physics_process(dt: float) -> void:
	super(dt)
	if _flat >= 0.0 and _flat < 1.0:
		_flat = minf(_flat + dt / PRESSED, 1.0)
		_whole.set_instance_shader_parameter(&"roll", Vector4(_way.x, _way.y, _way.z, lerpf(_span.x, _span.y, _flat)))
	if state == BURNING:
		fuse -= dt
		_whole.set_instance_shader_parameter(&"scorch", clampf(0.45 - fuse * 0.18, 0.0, 0.45))
		if fuse <= 0.0:
			_bang()


func take_hit(hit: Hit) -> float:
	return 0.0 if _banging else super(hit)


func _bang() -> void:
	state = BURNT
	can_sleep = true
	_stop_loops()
	var by: Node = get_meta(&"by") if has_meta(&"by") and is_instance_valid(get_meta(&"by")) else null
	var at := global_transform * center_of_mass
	var big := clampf(sqrt(mass / 1400.0), 0.9, 1.7)
	parts[0].hp = INF
	Fx.play(&"car_blast", at, big)
	_banging = true                  # It jumps by itself, below: its own blast would press it down.
	Wreck.blast(at, BANG * big, BANG_POINTS, 8000.0, by)
	_banging = false
	_fresh.append([_look.fuel, Vector3.UP, 0.3, 1.6])
	var off := _thrown_wheels()
	_on_its_rims(off)
	_whole.set_instance_shader_parameter(&"scorch", 1.0)
	_whole.set_instance_shader_parameter(&"lights", 0.0)
	mass *= 0.75
	apply_impulse(Vector3(randf_range(-1.0, 1.0), 6.5, randf_range(-1.0, 1.0)) * mass, global_basis * Vector3(randf_range(-0.4, 0.4), 0, signf(_look.fuel.z) * 0.7))
	var smoke: Object = Fx.loop(&"smoke", self, Vector3(0, 0.8, 0))
	get_tree().create_timer(14.0, false).timeout.connect(func() -> void: smoke.call(&"stop"))
	_throw_wheels(off)


## Keeps the dents and holes it has, but not the wheels: they have their own stretch of the mesh.
func _wheels_off() -> void:
	var from: int = MeshCut.points(_look.body)
	var each: int = MeshCut.points(_look.wheel)
	var many: int = _look.wheels.size()
	var fresh := _take_fresh()
	_change(func(a: Array, _out: Dictionary) -> void:
		BigShape.press(a, fresh)
		MeshCut.without(a, from, from + each * many))


## Which wheels the bang tears off: one or two of those it still has.
func _thrown_wheels() -> Array[int]:
	var on: Array[int] = []
	for i in _look.wheels.size():
		if not _gone.has(StringName("wheel_%d" % i)):
			on.append(i)
	on.shuffle()
	return on.slice(0, randi_range(1, 2))


## The skin with its dents, the wheels in `off` gone and the tyres burnt from the others: it comes
## down on its rims.
func _on_its_rims(off: Array[int]) -> void:
	var from: int = MeshCut.points(_look.body)
	var each: int = MeshCut.points(_look.wheel)
	var many: int = _look.wheels.size()
	var fresh := _take_fresh()
	_change(func(a: Array, _out: Dictionary) -> void:
		BigShape.press(a, fresh)
		var u: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
		# A wheel starts with its tyre (`CarLook._wheel`).
		var tyre := 0
		while int(u[from + tyre].x + 0.5) == BigShape.RUBBER:
			tyre += 1
		for i in many:
			MeshCut.without(a, from + i * each, from + i * each + (each if i in off else tyre)))
	var r: float = _look.wheel_r
	var owns := get_shape_owners()
	for i in range(0, _look.wheels.size(), 2):
		if _look.boxes.size() + i / 2 >= owns.size():
			break                                # torn in two, it has fewer
		var id: int = owns[_look.boxes.size() + i / 2]
		var s := shape_owner_get_shape(id, 0) as BoxShape3D
		var t := shape_owner_get_transform(id)
		s.size.y -= r * (1.0 - CarLook.RIM)
		t.origin.y += r * (1.0 - CarLook.RIM) * 0.5
		shape_owner_set_transform(id, t)
	for i in off:
		_corner_drops(i)


func _throw_wheels(off: Array[int]) -> void:
	for i in off:
		_gone[StringName("wheel_%d" % i)] = true
		var side := signf((_look.wheels[i] as Vector3).x)
		var w := _wheel_body(60.0)
		w.transform = global_transform * Transform3D(Basis.IDENTITY, _look.wheels[i])
		Game.home().add_child(w)
		w.reset_physics_interpolation()
		w._whole.set_instance_shader_parameter(&"scorch", 0.85)
		w.add_collision_exception_with(self)
		w.let_go(linear_velocity + global_basis * Vector3(side * randf_range(4, 9), randf_range(3, 8), randf_range(-4, 4)), Vector3(randf_range(-9, 9), 0, 0))
		w._goes_later(12.0)


func _exit_tree() -> void:
	super()
	_stop_loops()
	settle()
