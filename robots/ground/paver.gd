class_name Paver
extends Vehicle
## A road machine that walls you in. It drives round you and leaves a wall of concrete behind it,
## slams its roller down so that slabs shoot out of the street, and runs you over. For all of that
## it needs its hopper open, and in the hopper is its throat: the weak spot. Throw rubble in and it
## chokes. Let it run into its own walls and it lies there with its mouth open.

enum {PROWL, LAY, WAVE, CHARGE, DAZED, JAM, SET}

const NAMES: Array[StringName] = [&"prowl", &"lay", &"wave", &"charge", &"crash", &"jam", &"set"]
const MODEL := "res://robots/ground/models/paver.glb"
const SKIN := "res://robots/ground/paver_skin.tres"
const BELT := "res://robots/ground/paver_belt.tres"
## Where the parts are, from the street under its middle.
const AT := {
	&"hull": Vector3(0, 1.9, 0),
	&"track_l": Vector3(-1.72, 0.95, 0.25),
	&"track_r": Vector3(1.72, 0.95, 0.25),
	&"fork": Vector3(0, 1.55, -2.2),
	&"drum": Vector3(0, 1.15, -4.2),
	&"wing_l": Vector3(-0.95, 2.75, -1.15),
	&"wing_r": Vector3(0.95, 2.75, -1.15),
	&"throat": Vector3(0, 2.65, -1.15),
	&"mould": Vector3(0, 2.1, 3.2),
	&"head": Vector3(0, 4.45, 0.75),
	&"stack_l": Vector3(-1.15, 4.35, 2.7),
	&"stack_r": Vector3(1.15, 4.35, 2.7),
}
const DRUM_R := 1.15
const SPROCKET_R := 0.8
const ROLLER_R := 0.29
const SHOES := 34                      ## In a belt.
const JAM_TIME := 2.4
const MOUTH := Vector3(0, 0, 4.1)      ## Where the wall leaves the mould, on the street.
const WALK := 5.0
const HURRY := 8.5                     ## Far off it comes faster.
const RUN := 10.5
const ROOM := 4.6                      ## Metres it needs over its middle to lay a wall: less, and it brings the ceiling down on itself.
const CHOKES := 240.0                  ## Kilograms in its throat that stop it: one of its own flaps is enough.
const LEAST := 40.0                    ## Lighter bits it grinds up and never feels.
const BITE := 1.3                      ## Metres round: what is larger lies on top and keeps the flaps open.
const LINE := 8                        ## Slabs in a wave.
const SLIDES := 0.18                   ## How well its belly holds on the street once a track is gone.

var doing := PROWL
## Seconds in what it does now.
var t := 0.0
var walls: PaverWalls
## How far the hopper is open: 0 shut, 1 open, more: thrown open.
var flaps := 0.0
## How high the roller is lifted, radians.
var lift := 0.0
## Its throat was torn open: the hopper never shuts again.
var gutted := false
## Kilograms in its throat.
var eaten := 0.0

var _lift_to := 0.0
var _lift_speed := 3.0
var _lay_wait := 1.5
var _wave_wait := 5.0
var _charge_wait := 8.0
var _ring := Vector3.ZERO
var _ring_r := 13.0
var _ring_way := 1.0
var _ring_left := 0.0
var _ring_last := 0.0
var _cast_from := Vector3.INF
var _wet: MeshInstance3D
var _slammed := false
var _goes_at := Vector3.ZERO
var _was_fast := 0.0
var _hard := 0.0
var _jam_left := 0.0
var _head_yaw := 0.0
var _least_lift := 0.0
var _held_open := 0.0
var _prey := Vector3.INF
var _look_wait := 0.0
var _bare := 0.0                       # the side whose track went last: -1 left, 1 right
var _dig := 0.0                        # seconds until it digs itself in, with a track gone
var _haul := 0.0
var _kick := 0.0                       # seconds the roller is still thrown up
# What turns on it. Metres each belt and the roller have run, now and a tick ago.
var _belts: Array[MultiMeshInstance3D] = []
var _sprockets: Array[MultiMeshInstance3D] = []
var _rollers: Array[MultiMeshInstance3D] = []
var _mixers: MultiMeshInstance3D
var _ember: SpotLight3D                # light out of its throat on the open flaps: you see it from below
var _smokes: Array[Object] = []
var _ran := Vector4.ZERO               # left belt, right belt, roller, shafts
var _ran_was := Vector4.ZERO
var _drum_pace := 0.0
var _hot := 0.0
var _hum: RefCounted
var _look: VehicleLook
var _n := 0
## How it holds itself on its springs, and how its engine shakes it (motion/).
var sway: VehicleMotion


func _init() -> void:
	super()
	hud_name = "PAVER"
	max_hull = 1000.0
	size = 2.2
	bounce = 2.1
	damp = 0.34
	droop = 0.38
	power = 4.0
	brakes = 9.0
	grip = 15.0
	skids = true
	turns = 0.95
	base = 3.44
	girth = Vector3(6.1, 7.0, 2.6)
	grinds = 2600.0
	grinds_round = 1.8
	belly = AABB(Vector3(-2.35, -1.9, -5.4), Vector3(4.7, 1.0, 8.7))
	vents = [Vector3(-1.1, 1.2, 2.2), Vector3(1.1, 1.2, 2.2), Vector3(-1.0, 1.0, -0.6), Vector3(1.0, 1.0, -0.6)]


func _build() -> void:
	_look = VehicleLook.new(MODEL, SKIN)
	var hull_ := _add(&"hull", 14000.0, &"", [
		VehicleLook.box(Vector3(2.3, 1.5, 5.8), Vector3(0, -0.35, 0.3)),
		VehicleLook.box(Vector3(4.3, 0.5, 5.6), Vector3(0, 0.55, 0.5)),
		VehicleLook.box(Vector3(3.0, 1.7, 2.7), Vector3(0, 1.6, 1.9)),
	])
	hull_.armor = 0.2
	hull_.center_of_mass = Vector3(0, -0.5, 0.1)
	for s: float in [-1.0, 1.0]:
		var side: StringName = &"_l" if s < 0.0 else &"_r"
		var tr := _add(StringName("track" + side), 1500.0, &"hull", [VehicleLook.box(Vector3(1.05, 1.55, 5.7), Vector3(0, 0.02, 0))], VehicleLook.BLACK)
		tr.armor = 0.12
		tr.hp = 320.0
		tr.set_meta(&"rip", &"never")
		for z: float in [-1.95, 0.25, 2.45]:
			foot(tr, Vector3(s * 1.72, -0.95, z), 0.95)
	var fork := _add(&"fork", 500.0, &"hull", [
		VehicleLook.box(Vector3(3.2, 0.7, 0.7), Vector3(0, 0.3, -0.65)),
		VehicleLook.box(Vector3(0.3, 0.6, 2.5), Vector3(-2.27, -0.1, -1.3)),
		VehicleLook.box(Vector3(0.3, 0.6, 2.5), Vector3(2.27, -0.1, -1.3)),
	], VehicleLook.RED)
	fork.breaks = false
	fork.armor = 0.12
	fork.tear_dist = 4.0
	fork.set_meta(&"rip", &"never")
	var drum := _add(&"drum", 1800.0, &"fork", [VehicleLook.axle(1.03, 4.1)], VehicleLook.STEEL)
	drum.armor = 0.08
	drum.hp = 520.0
	drum.tear_dist = 4.0
	for s: float in [-1.0, 1.0]:
		var wing := _add(&"wing_l" if s < 0.0 else &"wing_r", 250.0, &"hull", [VehicleLook.box(Vector3(0.24, 1.35, 2.7), Vector3(0, 0.68, 0))], VehicleLook.RED)
		wing.armor = 0.2
		wing.hp = 150.0
		wing.tear_force = 60000.0
		_grip(wing, Vector3(0, 1.1, 0), Vector3.UP)
	var throat := _add(&"throat", 100.0, &"hull", [VehicleLook.box(Vector3(1.7, 0.55, 2.4))], VehicleLook.DARK, true)
	throat.breaks = false
	throat.set_meta(&"rip", &"never")
	var mould := _add(&"mould", 900.0, &"hull", [VehicleLook.box(Vector3(1.9, 3.9, 1.5), Vector3(0, 0.1, 0))], VehicleLook.STEEL)
	mould.armor = 0.25
	mould.hp = 300.0
	var head := _add(&"head", 120.0, &"hull", [VehicleLook.box(Vector3(1.5, 0.6, 0.7))], VehicleLook.STEEL)
	head.armor = 0.35
	head.hp = 90.0
	head.tear_force = 24000.0
	_grip(head, Vector3(0, 0.1, 0.35), Vector3.UP)
	for s: float in [-1.0, 1.0]:
		var stack := _add(&"stack_l" if s < 0.0 else &"stack_r", 40.0, &"hull", [VehicleLook.post(0.2, 1.5)], VehicleLook.STEEL)
		stack.armor = 0.2
		stack.hp = 60.0
		stack.tear_force = 14000.0
		_grip(stack, Vector3(0, 0.3, 0), Vector3.UP)
	for p in parts:
		p.max_hp = p.hp
	_hang_in()


## Belts, sprockets, rollers and the two shafts that chew. The skin turns them: nothing of it moves in
## the scene.
func _hang_in() -> void:
	if not _look.has(&"shoe"):
		return
	for tr in [part(&"track_l"), part(&"track_r")]:
		var links: Array[Transform3D] = []
		for i in SHOES:
			links.append(Transform3D.IDENTITY)
		var belt_ := _look.many(&"shoe", links, true, load(BELT))
		# The shoes are laid out by the graphics card: this is where they can be.
		belt_.multimesh.custom_aabb = AABB(Vector3(-0.55, -1.0, -3.1), Vector3(1.1, 2.0, 6.2))
		VehicleLook.dirt(belt_, 1.0, true)
		tr.add_child(belt_)
		_belts.append(belt_)
		var ends: Array[Transform3D] = [_at(0, 0, -2.1), _at(0, 0, 2.1)]
		_sprockets.append(_look.many(&"sprocket", ends))
		var small: Array[Transform3D] = [_at(0, -0.53, 1.3), _at(0, -0.53, 0.4), _at(0, -0.53, -0.5), _at(0, -0.53, -1.4)]
		_rollers.append(_look.many(&"roller", small))
		for m: MultiMeshInstance3D in [_sprockets.back(), _rollers.back()]:
			VehicleLook.dirt(m, 1.1, true)
			tr.add_child(m)
	# One lies the other way round, so they turn towards each other.
	var two: Array[Transform3D] = [
		Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-0.4, 0.13, 0.03)),
		Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(0.4, 0.13, 0.03))]
	_mixers = _look.many(&"mixer", two)
	VehicleLook.dirt(_mixers, 1.2, true)
	part(&"throat").add_child(_mixers)
	# Up out of the throat, onto the flaps: a light without a shadow would shine through its belly too.
	_ember = SpotLight3D.new()
	_ember.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, -0.5, 0))
	_ember.spot_range = 5.0
	_ember.spot_angle = 62.0
	_ember.spot_angle_attenuation = 0.5
	_ember.spot_attenuation = 0.7
	_ember.light_specular = 0.2
	_ember.shadow_enabled = false
	_ember.distance_fade_enabled = true
	_ember.distance_fade_begin = 60.0
	_ember.distance_fade_length = 15.0
	_ember.visible = false
	part(&"throat").add_child(_ember)
	for c in part(&"drum").get_children():
		if c is GeometryInstance3D:
			VehicleLook.dirt(c, 1.25, true)
	# What hangs there swings by itself (motion kit).
	for x: float in [-1.0, 1.0]:
		_hang(&"swing_chain", Vector3(x * 1.72, 0.72, 3.28))
		_hang(&"swing_hose", Vector3(x * 2.2, 0.62, -0.75))


func _hang(id: StringName, at: Vector3) -> void:
	var m := MeshInstance3D.new()
	m.name = String(id)
	m.mesh = _look.mesh(id)
	m.position = at
	VehicleLook.dirt(m, 1.6, true)
	core.add_child(m, true)


func _at(x: float, y: float, z: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(x, y, z))


func _add(id: StringName, kg: float, on: StringName, shapes: Array, color := VehicleLook.DARK, lit := false) -> RobotPart:
	var h := part(on) if on != &"" else null
	var rest: Vector3 = AT[id] - (AT[on] if h else Vector3.ZERO)
	var p := add_part(id, kg, h, Transform3D(Basis.IDENTITY, rest), _look.of(id, shapes, color, lit), shapes)
	for c in p.get_children():
		if c is GeometryInstance3D:
			VehicleLook.dirt(c, AT[id].y)
	return p


func _ready() -> void:
	super()
	sway = motion as VehicleMotion
	react.ran_into.connect(_on_ran_into)


func _ready_robot() -> void:
	PaverWalls.warm()
	stunned.connect(_on_stunned)
	part_broken.connect(_on_part_off)
	_hum = Fx.loop(&"paver_loop", core, Vector3(0, 0.8, 1.5))
	for id: StringName in [&"stack_l", &"stack_r"]:
		var l: Object = Fx.loop(&"smoke", part(id), Vector3(0, 0.95, 0))
		if l:
			l.set(&"level", 0.0)
			_smokes.append(l)


func _tune_react() -> void:
	react.top_speed = RUN
	react.smash = 420.0
	react.arms = 0.0
	react.carries = 0.45
	react.tips_at = 8.0
	react.gets_up = 1.6
	react.heave_speed = 3.0
	react.limps_at = 0.25


func act_name() -> StringName:
	return NAMES[doing]


# For tests and films: makes it do that now.
func begin_lay() -> void: _begin_lay(target_at())
func begin_wave() -> void: _begin(WAVE)
func begin_charge() -> void: _begin(CHARGE)
func begin_jam() -> void:
	flaps = 1.0
	choke(part(&"throat").global_position, CHOKES)
func begin_crash() -> void: _crash()
func begin_nothing() -> void: idle = true


func _begin(what: int) -> void:
	doing = what
	t = 0.0
	power = 4.0
	parked = what in [WAVE, DAZED, JAM, SET]
	if what in [PROWL, DAZED, JAM, SET]:
		attack_over()
	acted.emit(NAMES[what])


func _calm_down() -> void:
	_lift_to = 0.0
	_lift_speed = 1.6
	_end_cast()
	if doing == DAZED:
		_from_the_wall()
	_begin(PROWL)


func _collect() -> void:
	if doing == DAZED:
		_calm_down()


# ------------------------------------------------------------ what it thinks


func _brain(dt: float) -> void:
	t += dt
	_lay_wait -= dt
	_wave_wait -= dt
	_charge_wait -= dt
	match doing:
		PROWL: _prowl(dt)
		LAY: _lay(dt)
		WAVE: _wave(dt)
		CHARGE: _charge(dt)
		DAZED:
			stop()
			if reels <= 0.0:
				_calm_down()
		JAM:
			stop()
			sway.rev(1.0)
		SET:
			# It throws itself back and forth to get out of the concrete.
			stop()
			sway.rev(1.0)
			sway.poise(0.06 * signf(sin(t * 6.0)), 0.0, 0.0, 3.0)


func _prowl(dt: float) -> void:
	var to := target_at()
	var d := far(to)
	var b := bearing(to)
	if not is_instance_valid(target) or idle:
		stop()
		return
	if feet_left() < feet.size():
		_crawl(to, dt)
		return
	if _backs > 0.0:
		drive_to(to, WALK, dt)
		return
	var high := to.y - (core.global_position.y - 1.9)
	var same_floor := absf(high) < 7.0
	if high > 5.0 and has(&"drum"):
		_bring_down(to, dt)
	elif d < 12.0 and absf(b) < 0.7 and _wave_wait < 3.0 and may_attack(d < 8.0):
		_begin(WAVE)
	elif _charge_wait <= 0.0 and d > 13.0 and d < 48.0 and absf(b) < 0.5 and has(&"drum") and _sees(to) and may_attack():
		_begin(CHARGE)
	elif _lay_wait <= 0.0 and d > 7.0 and d < 34.0 and same_floor and has(&"mould") and not _under_a_roof(0.0) and _room_for_ring(to) and may_attack():
		_begin_lay(to)
	elif _wave_wait <= 0.0 and d < 30.0 and absf(b) < 0.25 and has(&"drum") and _sees(to) and may_attack():
		_begin(WAVE)
	elif d > 11.0:
		drive_to(to, HURRY if d > 32.0 else WALK, dt)
	else:
		gas = 0.0
		turn = clampf(b * 2.0, -1.0, 1.0)


## A track is gone: it comes round on the other one, ploughing the street with its bare side. Both
## are gone: it hauls itself along with its roller. Every few seconds it digs itself in, and there it
## stands open.
func _crawl(to: Vector3, dt: float) -> void:
	var b := bearing(to)
	_dig -= dt
	if _dig <= 0.0:
		_dig = randf_range(4.0, 5.5)
		_drop(1.8)
		return
	if _wave_wait <= 0.0 and absf(b) < 0.4 and far(to) < 30.0 and has(&"drum") and _sees(to) and may_attack(far(to) < 8.0):
		_begin(WAVE)
		return
	stop()
	if feet_left() > 0:
		_plough(b, 2.6 if far(to) > 9.0 else 0.0, dt)
		return
	if not has(&"drum"):
		return
	# Up with the roller, down with it, and pull.
	_haul += dt
	if _haul < 0.55:
		_lift_to = 0.5
		_lift_speed = 2.2
		return
	_lift_to = -0.12
	_lift_speed = 7.0
	if lift < _least_lift + 0.03 and _haul < 2.0:
		_haul = 2.0
		var at := part(&"drum").global_position + Vector3.DOWN * 0.9
		Fx.play(&"robot_step", at, 2.4, Vector3.UP)
		Fx.hit(at, Vector3.UP, 1.6, &"asphalt")
		_shock(at, 2.6, 12.0)
		core.push((ahead() * 3.4 + Vector3.UP * 1.6) * core.mass)
		core.angular_velocity += Vector3.UP * clampf(b, -0.7, 0.7) * 1.3
	elif _haul > 2.7:
		_haul = 0.0


## In jerks: its one track pulls, its roller keeps it from going round in circles, and the bare side
## ploughs through the asphalt.
func _plough(b: float, speed: float, dt: float) -> void:
	var jerk := clampf(0.5 + 0.8 * sin(t * 5.0), 0.0, 1.0)
	gas = speed * jerk
	sway.rev(0.5 + 0.5 * jerk)
	if stands_on == 0:
		return
	var v := core.linear_velocity
	core.push((ahead() * gas - Vector3(v.x, 0, v.z)).limit_length(16.0 * dt) * core.mass)
	core.angular_velocity.y = move_toward(core.angular_velocity.y, clampf(b * 1.6, -0.6, 0.6) * jerk, 5.0 * dt)
	if jerk > 0.6 and _n % 9 == 0 and (absf(pace_now) > 0.5 or absf(core.angular_velocity.y) > 0.2):
		Fx.play(&"spark" if _n % 2 == 0 else &"robot_step", core.global_transform * Vector3(1.3 * _bare, -1.5, randf_range(-1.0, 2.2)), 0.7, (core.global_basis.z + Vector3.UP * 0.7).normalized())


## The corner without a track falls on the street and digs itself in.
func _drop(seconds: float) -> void:
	stop()
	var at := core.global_transform * Vector3(1.6 * _bare, -1.4, -0.8)
	Fx.play(&"robot_step", at, 1.8, Vector3.UP)
	Fx.play(&"metal_groan", at, 1.2, Vector3.UP)
	core.push(Vector3.DOWN * core.mass * 1.2, at)
	open_up(seconds, &"trip")


func _sinks_to() -> float:
	return _bare if _bare != 0.0 else super()


## What it was doing is over. Its hopper flies open, and its own blow throws the roller up again.
func _out_of_step(why: StringName) -> void:
	if why == &"jam" or doing in [JAM, SET]:
		return
	_end_cast()
	if doing != DAZED:
		_begin(DAZED)
	_lift_to = 0.0
	_lift_speed = 1.3
	if why == &"guard":
		_kick = 0.16


func _on_part_off(p: RobotPart) -> void:
	for l in _smokes:
		if l.get(&"on") == p:
			# It comes out of the stump now.
			l.set(&"on", core)
			l.set(&"offset", p.rest.origin + Vector3.DOWN * 0.7)
	if dead or not p.id in [&"track_l", &"track_r"]:
		return
	_bare = signf(p.rest.origin.x)
	_dig = randf_range(4.5, 6.0)
	# Steel on asphalt: it slides on its belly and on its roller, or it would lie there for good.
	var ice := PhysicsMaterial.new()
	ice.friction = SLIDES
	for q: RobotPart in [core, part(&"fork"), part(&"drum"), part(&"mould")]:
		if q and q != p:
			q.physics_material_override = ice
	_drop.call_deferred(2.4)


## The player is up in a building: it goes for what holds that building up.
func _bring_down(to: Vector3, dt: float) -> void:
	_look_wait -= dt
	if _look_wait <= 0.0:
		_look_wait = 2.5
		var s := Wreck.weakest_support(Vector3(to.x, core.global_position.y, to.z), 13.0)
		_prey = s.at if not s.is_empty() else Vector3.INF
	if not _prey.is_finite():
		drive_to(to, WALK, dt)
		return
	var d := far(_prey)
	if d > 11.0 and d < 45.0 and absf(bearing(_prey)) < 0.35 and _sees(_prey):
		if _charge_wait <= 8.5:
			_begin(CHARGE)
		else:
			# It takes a longer run while it waits.
			gas = -2.5 if d < 30.0 else 0.0
			turn = clampf(bearing(_prey) * 2.0, -1.0, 1.0)
			sway.rev(1.0)
	elif d < 14.0:
		# Too near to gather speed.
		gas = -WALK
		turn = clampf(bearing(_prey) * 2.0, -1.0, 1.0)
	else:
		drive_to(_prey, WALK, dt)


## Nothing of the block stands between it and that place.
func _sees(at: Vector3) -> bool:
	var from := core.global_position + Vector3.UP * 0.6
	var r := Phys.ray(self, from, at + Vector3.UP * 1.4, Layers.WORLD)
	return r.is_empty() or r.position.distance_to(at) < 3.0


# ---------------------------------------------- it drives round you and leaves a wall


## The ceiling hangs too low there, so many metres ahead of it.
func _under_a_roof(on: float) -> bool:
	var at := core.global_position + ahead() * on
	return not Phys.ray(self, at, at + Vector3.UP * ROOM, Layers.WORLD).is_empty()


func _room_for_ring(mid: Vector3) -> bool:
	var map := DriveMap.of(self)
	var r := clampf(far(mid), 10.0, 16.0)
	var room := 0
	for i in 8:
		var a := TAU * i / 8.0
		if not map.is_shut(mid + Vector3(cos(a), 0, sin(a)) * r):
			room += 1
	return room >= 4


func _begin_lay(mid: Vector3) -> void:
	_begin(LAY)
	_ring = mid
	_ring_r = clampf(far(mid), 10.0, 16.0)
	var out := core.global_position - mid
	_ring_last = atan2(out.z, out.x)
	# Round the way it already faces, unless that way is shut.
	var way := Vector3(-sin(_ring_last), 0, cos(_ring_last))
	_ring_way = 1.0 if way.dot(ahead()) >= 0.0 else -1.0
	if DriveMap.of(self).is_shut(_on_ring(_ring_last + _ring_way * 0.7)):
		_ring_way = -_ring_way
	_ring_left = deg_to_rad(randf_range(120.0, 190.0))


func _on_ring(a: float) -> Vector3:
	return _ring + Vector3(cos(a), 0, sin(a)) * _ring_r


func _lay(dt: float) -> void:
	var out := core.global_position - _ring
	var a := atan2(out.z, out.x)
	_ring_left -= maxf(wrapf(a - _ring_last, -PI, PI) * _ring_way, 0.0)
	_ring_last = a
	var aim := _on_ring(a + _ring_way * 6.0 / _ring_r)
	steer_at(aim, 7.0)
	var on_line := absf(bearing(aim)) < 0.6
	if on_line and pace_now > 1.5:
		_cast()
	var shut := t > 1.0 and DriveMap.of(self).is_shut(aim) and walls.in_box(AABB(Vector3(-2, 0, -2), Vector3(4, 4, 4)), Transform3D(Basis.IDENTITY, aim)) == null if walls else false
	_stuck = _stuck + dt if absf(pace_now) < 0.6 else 0.0
	shut = shut or _n % 10 == 0 and _under_a_roof(5.0)
	if _ring_left <= 0.0 or t > 9.0 or shut or _stuck > 1.2 or not has(&"mould"):
		_stuck = 0.0
		_lay_wait = randf_range(9.0, 13.0)
		_calm_down()


## The wall comes out of the mould as it drives: one slab each time there is room for one.
func _cast() -> void:
	var at := _street_at(core.global_transform * (MOUTH - AT[&"hull"]))
	if not at.is_finite():
		_end_cast()
		return
	if not _cast_from.is_finite():
		_cast_from = at
		_wall_node()
		Fx.play(&"paver_lay", at, 1.0, Vector3.UP)
		return
	var run := at - _cast_from
	run.y = 0.0
	var far_ := run.length()
	if far_ > PaverWalls.LONG * 1.8:
		_end_cast()
		return
	if far_ < 0.05:
		return
	var way := run / far_
	var place := Transform3D(Basis(way, Vector3.UP, way.cross(Vector3.UP)), _cast_from + way * PaverWalls.LONG * 0.5)
	if far_ >= PaverWalls.LONG:
		if _room_for_slab(place):
			walls.place(place)
			Fx.play(&"paver_lay", place.origin, 0.8, Vector3.UP)
		_cast_from += way * PaverWalls.LONG
		far_ -= PaverWalls.LONG
	if _wet:
		_wet.visible = far_ > 0.1
		var k := maxf(far_ / PaverWalls.LONG, 0.02)
		_wet.global_transform = Transform3D(Basis(way * k, Vector3.UP, way.cross(Vector3.UP)), _cast_from + way * far_ * 0.5)


func _wall_node() -> void:
	if not is_instance_valid(walls):
		walls = PaverWalls.new()
		walls.name = &"PaverWalls"
		walls.maker = self
		Game.home().add_child(walls)
	if _wet == null:
		_wet = MeshInstance3D.new()
		_wet.mesh = CityKit.piece(PaverWalls.piece(0)).mesh
		_wet.set_instance_shader_parameter(&"own_space", 1.0)
		_wet.top_level = true
		_wet.visible = false
		add_child(_wet)
	_wet.reset_physics_interpolation()


func _end_cast() -> void:
	_cast_from = Vector3.INF
	if _wet:
		_wet.visible = false


## The street under a place. INF: there is none.
func _street_at(at: Vector3) -> Vector3:
	var r := Phys.ray(self, Vector3(at.x, core.global_position.y, at.z), Vector3(at.x, core.global_position.y - 6.0, at.z), Layers.WORLD)
	return r.position if not r.is_empty() else Vector3.INF


func _room_for_slab(at: Transform3D) -> bool:
	var s := BoxShape3D.new()
	s.size = Vector3(PaverWalls.LONG * 0.8, 3.0, PaverWalls.THICK)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = s
	q.transform = at.translated(Vector3.UP * 2.2)
	q.collision_mask = Layers.WORLD
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


# ---------------------------------------------- it slams the roller down: slabs in a line


func _wave(_dt: float) -> void:
	var to := target_at()
	gas = 0.0
	var up := 0.75
	if t < up:
		_slammed = false
		_lift_to = 0.62
		_lift_speed = 1.5
		# It rears up on the back of its tracks.
		sway.poise(0.17, 0.03, 0.0, 1.5)
		sway.rev(1.0)
		turn = clampf(bearing(to) * 2.0, -1.0, 1.0)
		_goes_at = to
		return
	turn = 0.0
	_lift_to = -0.03
	_lift_speed = 9.0
	if not _slammed and lift < 0.05:
		_slammed = true
		_slam(_goes_at)
	if t > up + 1.15:
		_wave_wait = randf_range(4.5, 6.5)
		_calm_down()


func _slam(to: Vector3) -> void:
	var from := _street_at(core.global_position + ahead() * 5.2)
	if not from.is_finite():
		return
	_wall_node()
	# All of it falls on the roller: its tail comes off the street.
	core.push(Vector3.UP * core.mass * 0.9 - ahead() * core.mass * 0.6)
	core.angular_velocity -= core.global_basis.x * 1.7
	Fx.play(&"robot_step", from, 3.0, Vector3.UP)
	Fx.hit(from, Vector3.UP, 3.0, &"asphalt")
	_shock(from, 4.6, 22.0)
	if is_open():
		return      # Somebody caught it on a plate: nothing of it goes into the street.
	var way := to - core.global_position
	way.y = 0.0
	way = react.spoil(way.normalized() if way.length() > 0.5 else ahead())
	# Only as far round as the roller faces.
	var off := clampf(ahead().signed_angle_to(way, Vector3.UP), -0.5, 0.5)
	way = ahead().rotated(Vector3.UP, off)
	var n := LINE if far(to) > 9.0 else 4
	var been: Array[Node] = []
	for i in n:
		var at := _street_at(from + way * (1.0 + i * 2.25))
		if not at.is_finite() or not _room_for_slab(Transform3D(Basis.IDENTITY, at)):
			break
		var tall := clampf(0.3 + 0.16 * i, 0.0, 1.0)
		var s := walls.rise(Transform3D(Basis(way.cross(Vector3.UP), Vector3.UP, -way), at), 0.03 + i * 0.075, i >= n - 3)
		s.tall = tall
		s.been = been


## What stands on the street round a place is thrown off its feet.
func _shock(at: Vector3, radius: float, points: float) -> void:
	for b in Phys.around(self, at, radius, Layers.PLAYER | Layers.LOOSE | Layers.ROBOTS, 32):
		if Phys.robot_of(b) == self:
			continue
		var off := b.global_position - at
		if off.y > 1.6:
			continue
		var k := clampf(1.2 - off.length() / radius, 0.2, 1.0)
		off.y = 0.0
		var dir := (off.normalized() + Vector3.UP * 0.8).normalized()
		if b.is_in_group(&"player"):
			# Hardly touched, he is left for the slabs that follow.
			if points * k >= 9.0:
				strike(b, points * k, b.global_position, dir, 4500.0 * k, self)
		elif Phys.robot_of(b):
			Hit.deal(b, Hit.make(Hit.SLAM, points * k, b.global_position, dir, self, self, minf(Phys.mass(b) * 10.0 * k, 30000.0), 0.4 * k))
		elif Phys.movable(b) and b is RigidBody3D:
			GadgetKit.shove(b, dir * k * minf(8.0, 12000.0 / maxf(Phys.mass(b), 1.0)))


# ---------------------------------------------- it runs you over


func _charge(dt: float) -> void:
	var to := _prey if _prey.is_finite() else target_at()
	var b := bearing(to)
	if t < 1.0:
		# It backs up a little, the roller spins, the hopper opens: get out of the way.
		gas = -1.6 if t < 0.6 else 0.0
		turn = clampf(b * 2.0, -1.0, 1.0)
		_lift_to = 0.07
		# Head down, like a bull.
		sway.poise(-0.075, -0.05, 0.0, 1.6)
		sway.rev(1.0)
		return
	if t < 1.6:
		sway.poise(0.075, 0.03, 0.0, 2.2)
	sway.rev(1.0)
	power = 8.0
	gas = RUN
	turn = clampf(b * 1.2, -0.4, 0.4) if absf(b) < 1.2 else 0.0
	_lift_to = 0.05
	_was_fast = maxf(_was_fast - 20.0 * dt, pace_now)
	if t > 1.4:
		var ahead_box := AABB(Vector3(-2.2, -1.5, -6.7), Vector3(4.4, 2.6, 2.6))
		var own := walls.in_box(ahead_box, core.global_transform) if is_instance_valid(walls) else null
		if own and pace_now > 3.5:
			PaverWalls.burst(own, core.global_position + ahead() * 5.0, ahead())
			_crash()
			return
		if _was_fast > 6.0 and pace_now < _was_fast - 4.5:
			_crash()
			return
	if t > 7.0 or (t > 1.6 and absf(b) > 1.5 and far(to) > 4.0) or (t > 2.4 and pace_now < 1.0):
		_charge_wait = randf_range(9.0, 13.0)
		_prey = Vector3.INF
		_calm_down()


## What stands in its way breaks or stops it dead. The reactions break it.
func _on_ran_into(_at: Vector3, _dir: Vector3, through: bool) -> void:
	if doing == CHARGE and not through and _was_fast > 4.5 and can_act():
		_crash()


## It ran into something that is stronger than it is, or into its own wall.
func _crash() -> void:
	_prey = Vector3.INF
	var at := core.global_position + ahead() * 5.2 + Vector3.DOWN * 0.6
	Fx.play(&"crash", at, 2.4, -ahead())
	Fx.shake(0.5, at)
	_was_fast = 0.0
	_charge_wait = randf_range(11.0, 15.0)
	core.linear_velocity *= 0.25
	core.push(-ahead() * core.mass * 2.5 + Vector3.UP * core.mass * 1.0)
	# Its roller stops, the rest of it does not: the tail comes up.
	core.angular_velocity -= core.global_basis.x * 1.6
	hull = maxf(hull - 40.0, 1.0)
	_begin(DAZED)
	stun(OPEN_MOST)


func _on_stunned(seconds: float) -> void:
	if doing in [LAY, WAVE, CHARGE] and seconds >= SHRUGS:
		_end_cast()
		_begin(DAZED)
	_lift_to = 0.0


# ------------------------------------------------------------ what the roller meets


func _run_over() -> void:
	if pace_now < 2.5 or not has(&"drum") or _n % 2 == 1:
		return
	var s := BoxShape3D.new()
	s.size = Vector3(4.5, 1.9, 1.5)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = s
	q.transform = part(&"drum").global_transform.orthonormalized() * Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.75))
	q.transform.basis = core.global_basis.orthonormalized()
	q.collision_mask = Layers.PLAYER | Layers.LOOSE | Layers.ROBOTS
	var way := ahead()
	var done: Array[Node] = []
	for r in get_world_3d().direct_space_state.intersect_shape(q, 24):
		var b := r.collider as Node3D
		var who := Phys.owner_of(b)
		var bot := Phys.robot_of(b)
		if b == null or bot == self or done.has(who):
			continue
		done.append(who)
		if b.is_in_group(&"player"):
			# Who flies in over the roller is not under it.
			if b.global_position.y < q.transform.origin.y - 0.1:
				var points := remap(clampf(pace_now, 3.0, RUN), 3.0, RUN, 16.0, 38.0) if doing == CHARGE else clampf(7.0 + pace_now * 1.2, 10.0, 17.0)
				if strike(b, points, b.global_position, way + Vector3.UP * 0.55, 450.0 * (5.0 + pace_now * 0.9), part(&"drum")):
					Fx.play(&"robot_step", b.global_position, 1.6, -way)
					if doing == CHARGE:
						_hit_wait = ONE_RUN
		elif bot and Phys.mass(b) < 4000.0:
			Hit.deal(b, Hit.make(Hit.CRUSH, 40.0 + pace_now * 14.0, b.global_position, Vector3.DOWN + way * 0.4, self, part(&"drum"), 0.0, 1.0))
		elif b is BigCar:
			_flatten(b as BigCar, way)


## A car under the roller.
func _flatten(car: BigCar, way: Vector3) -> void:
	if car.has_method(&"flatten"):
		car.call(&"flatten", part(&"drum").global_position, way, self)
	elif Engine.get_physics_frames() % 12 < 2:
		Hit.deal(car, Hit.make(Hit.CRUSH, 26.0, car.global_transform * car.center_of_mass + Vector3.UP * 0.6 - way * 0.6, Vector3.DOWN + way * 0.3, self, part(&"drum")))


# ------------------------------------------------------------ its throat


## Somebody jumps on a flap: both spring open, and stay so for a while.
func gape(seconds: float) -> void:
	_held_open = maxf(_held_open, seconds)


## Something heavy fell into the open hopper. Enough of it, and it chokes.
func choke(at: Vector3, kg: float) -> void:
	if dead or doing == JAM or kg < LEAST:
		return
	eaten += kg
	Fx.play(&"paver_jam", at, clampf(kg / CHOKES, 0.3, 1.0), Vector3.UP)
	part(&"throat").push(Vector3.DOWN * 900.0)
	if eaten >= CHOKES:
		eaten = 0.0
		stop()
		_end_cast()
		_jam_left = JAM_TIME
		_begin(JAM)
		open_up(JAM_TIME, &"jam")


func _mind_throat() -> void:
	var shut := flaps < 0.45 and has(&"wing_l") and has(&"wing_r")      # without its flaps it is never shut
	if shut or not has(&"throat") or _n % 3 != 0 or doing == JAM:
		return
	var th := part(&"throat")
	var s := BoxShape3D.new()
	s.size = Vector3(1.6, 1.0, 2.3)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = s
	q.transform = th.global_transform.orthonormalized() * Transform3D(Basis.IDENTITY, Vector3(0, 0.6, 0))
	q.collision_mask = Layers.LOOSE
	for r in get_world_3d().direct_space_state.intersect_shape(q, 12):
		var b := r.collider as RigidBody3D
		# Also what a cable or a hand still holds: that is how you feed it.
		if b == null or b.freeze or b.has_meta(&"stay") or b.mass > 1600.0 or GadgetKit.radius(b) > BITE:
			continue
		# What its own work throws up or shakes loose does not choke it, unless somebody caught that and
		# threw it back.
		if doing in [LAY, WAVE] and (not b.has_meta(&"by") or b.get_meta(&"by") == self):
			continue
		var kg: float = (b as Debris).kg if b is Debris else b.mass
		var at := b.global_position
		if b is Debris:
			Wreck.retire(b)
		elif b is InsideThing:
			# Out of a room: it goes back to the rooms, which use it again.
			if (b as InsideThing).gone:
				continue
			(b as InsideThing).inside.crumble(b, Vector3.DOWN, 1.0, self)
		else:
			b.queue_free()
		choke(at, kg)
		if doing == JAM:
			return


## Where a throw goes that is meant for the open hopper (controls/drop_in.gd): over the roller and
## down its throat. Not when he looks at a thing that he rather means, or throws what does not fit in.
func mouth(on: Node3D, thing: Node3D) -> Dictionary:
	if dead or doing == JAM or flaps < 0.45 or not has(&"throat") or Phys.mass(thing) > 1600.0 or GadgetKit.radius(thing) > BITE:
		return {}
	var id := (on as RobotPart).id if on is RobotPart else &""
	if id in [&"head", &"stack_l", &"stack_r", &"track_l", &"track_r", &"mould"]:
		return {}
	# From the street its roller hides the throat: then only its upper edge will do.
	return {"at": part(&"throat").global_transform.orthonormalized() * Vector3(0, 0.7, 0), "wide": 1.3 if id == &"drum" else 1.7}


## The hopper bursts from inside.
func _burst() -> void:
	var th := part(&"throat")
	var at := th.global_position + Vector3.UP * 0.6
	Fx.play(&"paver_burst", at, 2.0, Vector3.UP)
	Wreck.blast(at + Vector3.UP * 1.2, 5.5, 40.0, 3000.0, self)
	for id: StringName in [&"wing_l", &"wing_r"]:
		if has(id):
			var p := part(id)
			p.break_off((p.global_basis.y * 6.0 + p.global_basis.x * (-5.0 if id == &"wing_l" else 5.0)) * p.mass)
	core.push(Vector3.DOWN * core.mass * 2.5)
	_begin(DAZED)
	stun(OPEN_MOST)
	var h := Hit.make(Hit.BLAST, 460.0, at, Vector3.UP, Game.exo, self)
	if gutted:
		h.amount = max_hull
		set_meta(&"way", &"throat")
	gutted = true
	hull -= h.amount
	hurt_taken.emit(h)
	if hull <= 0.0:
		die(h)


## Concrete sets round it: it can not move for that long.
func set_hard(seconds: float) -> void:
	if dead:
		return
	_hard = maxf(_hard, seconds)
	_end_cast()
	_begin(SET)


# ------------------------------------------------------------ every tick


func _move(dt: float) -> void:
	_n += 1
	if doing == JAM:
		_jam_left -= dt
		stop()
		if _n % 5 == 0:
			core.push(Vector3(randf() - 0.5, randf() * 0.5, randf() - 0.5) * core.mass * 1.6, core.global_position + Vector3.UP * 1.5)
		if _jam_left <= 0.0:
			_burst()
			if dead:
				return
	if doing == SET:
		_hard -= dt
		if _hard <= 0.0:
			_calm_down()
	if not can_act():
		stop()
	super(dt)
	if doing == SET:
		core.linear_velocity *= Vector3(0.6, 1.0, 0.6)
		core.angular_velocity *= 0.6
	_run_over()
	_mind_throat()


func _pose(dt: float) -> void:
	ease_feet(dt)
	_kick -= dt
	# With a track gone it lies on its roller, and that gives way: the bare side comes down.
	var low := maxf(_lift_to, 0.13) if feet_left() == 3 and doing != WAVE else _lift_to
	lift = move_toward(lift, 0.6, 8.0 * dt) if _kick > 0.0 else move_toward(lift, low, _lift_speed * dt)
	var open := 0.0
	match doing:
		LAY: open = 0.8
		WAVE, CHARGE: open = 1.0
		DAZED: open = 1.35
		JAM: open = 0.7 + 0.3 * sin(t * 31.0 + _jam_left * 40.0)
	_held_open -= dt
	if stun_left > 0.0 or reels > 0.0 or gutted or _held_open > 0.0 or feet_left() == 0:
		open = 1.35
	flaps = move_toward(flaps, open, dt * (7.0 if open > flaps else 2.6))
	var bare := flaps > 0.35 or not has(&"wing_l") or not has(&"wing_r")
	if has(&"throat") and part(&"throat").weak != bare:
		part(&"throat").weak = bare
	glow = (0.6 + 0.4 * sin(Engine.get_physics_frames() * 0.12)) * clampf(flaps, 0.15, 1.0) + (1.2 if doing == JAM and _n % 8 < 4 else 0.0)

	for i in 2:
		var tr := part([&"track_l", &"track_r"][i])
		if tr == null or tr.loose:
			continue
		var a := feet[i * 3]
		var c := feet[i * 3 + 2]
		var mid := feet[i * 3 + 1]
		var y := (a.lift + c.lift) * 0.4 + mid.lift * 0.2
		var tilt := (a.lift - c.lift) / (c.hub.z - a.hub.z)
		tr.goal = core.goal * Transform3D(Basis(Vector3.RIGHT, clampf(tilt, -0.2, 0.2)), tr.rest.origin + Vector3.UP * y)
	if has(&"fork"):
		var f := part(&"fork")
		lift = maxf(lift, _over_the_street())
		f.goal = core.goal * Transform3D(Basis(Vector3.RIGHT, lift), f.rest.origin)
		if has(&"drum"):
			part(&"drum").goal = f.goal * part(&"drum").rest
	for s: float in [-1.0, 1.0]:
		var id: StringName = &"wing_l" if s < 0.0 else &"wing_r"
		if has(id):
			var p := part(id)
			# Shut they lean over the throat; thrown open they hang out to the sides.
			p.goal = core.goal * Transform3D(Basis(Vector3.BACK, s * (1.36 * (1.0 - flaps))), p.rest.origin)
	if has(&"head"):
		var h := part(&"head")
		var to := react.looks_at if react.looks_at.is_finite() else target_at()
		_head_yaw = lerp_angle(_head_yaw, clampf(bearing(to), -2.2, 2.2) if can_act() else sin(t * 2.0) * 0.4, 1.0 - exp(-7.0 * dt))
		h.goal = core.goal * Transform3D(Basis(Vector3.UP, _head_yaw), h.rest.origin)
	_turn_on(dt)
	if _hum:
		_hum.set(&"level", clampf(0.25 + absf(pace_now) / RUN * 0.7 + (0.25 if doing == CHARGE else 0.0), 0.0, 1.0))


## How far its belts, its roller and its shafts have run, and how hot its throat is.
func _turn_on(dt: float) -> void:
	_ran_was = _ran
	var alive_ := not dead
	if has(&"track_l") and not part(&"track_l").loose:
		_ran.x += belt.x * dt
	if has(&"track_r") and not part(&"track_r").loose:
		_ran.y += belt.y * dt
	var chews := 0.0
	var spins := 0.0
	if alive_:
		match doing:
			PROWL: chews = 0.1 + flaps
			LAY: chews = 5.0
			WAVE: chews = 3.0
			CHARGE: chews = 4.0
			JAM: chews = 9.0 * sin(t * 47.0)
		if doing == WAVE and not _slammed:
			spins = -9.0
		elif doing == CHARGE:
			spins = maxf(pace_now, 9.0)
	if has(&"drum") and lift < _least_lift + 0.09 and doing != CHARGE:
		_drum_pace = pace_now
	else:
		_drum_pace = move_toward(_drum_pace, spins, dt * (18.0 if absf(spins) > absf(_drum_pace) else 5.0))
	_ran.z += _drum_pace * dt
	_ran.w += chews * dt
	if _ember:
		var shines := clampf(flaps * 1.4 - 0.3, 0.0, 1.0) * glow * (0.0 if dead else 1.0)
		_ember.visible = shines > 0.02
		_ember.light_energy = shines * 9.0
		_ember.light_color = Color(0.435, 0.953, 1.0).lerp(Color(1.0, 0.42, 0.12), clampf(_hot * 1.6, 0.0, 1.0))
	for l in _smokes:
		# Black out of the stacks whenever it works hard.
		l.set(&"level", 0.0 if dead or sway == null else clampf(sway.revs * 1.1 - 0.35, 0.0, 0.8))
	var hot := clampf(1.0 - _jam_left / JAM_TIME, 0.0, 1.0) if doing == JAM else maxf(_hot - dt * 0.35, 0.0)
	if hot != _hot:
		_hot = hot
		for id: StringName in [&"throat", &"wing_l", &"wing_r"]:
			if has(id):
				for c in part(id).get_children():
					if c is GeometryInstance3D:
						c.set_instance_shader_parameter(&"heat", hot)


func _process(_dt: float) -> void:
	if _belts.is_empty() or _ran == _ran_was:
		return
	# Between two ticks too: a belt that jumps from tick to tick flickers.
	var r := _ran_was.lerp(_ran, Engine.get_physics_interpolation_fraction())
	for i in 2:
		if is_instance_valid(_belts[i]):
			_belts[i].set_instance_shader_parameter(&"run", r[i])
			_sprockets[i].set_instance_shader_parameter(&"turn", fposmod(-r[i] / SPROCKET_R, TAU))
			_rollers[i].set_instance_shader_parameter(&"turn", fposmod(-r[i] / ROLLER_R, TAU))
	if is_instance_valid(_mixers):
		_mixers.set_instance_shader_parameter(&"turn", fposmod(r.w, TAU))
	if has(&"drum"):
		for c in part(&"drum").get_children():
			if c is GeometryInstance3D:
				c.set_instance_shader_parameter(&"turn", fposmod(-r.z / DRUM_R, TAU))


## The least the fork has to be up for the roller to lie on what is under it.
func _over_the_street() -> float:
	if _n % 2 == 1 or not has(&"drum"):
		return _least_lift
	var hinge := core.goal * (AT[&"fork"] - AT[&"hull"])
	var d := core.goal * (AT[&"drum"] - AT[&"hull"])
	_ask.from = Vector3(d.x, hinge.y + 1.2, d.z)
	_ask.to = Vector3(d.x, hinge.y - 3.0, d.z)
	var r := get_world_3d().direct_space_state.intersect_ray(_ask)
	_least_lift = -0.2
	if not r.is_empty():
		# The roller hangs 0.4 below its hinge and 2 m ahead of it.
		var high: float = r.position.y + DRUM_R - hinge.y
		var pitch := asin(clampf(-core.goal.basis.z.y, -0.9, 0.9))
		_least_lift = clampf(asin(clampf(high / 2.04, -0.6, 0.7)) + 0.197 - pitch, -0.2, 0.6)
	return _least_lift


func _exit_tree() -> void:
	if _hum:
		_hum.call(&"stop")
