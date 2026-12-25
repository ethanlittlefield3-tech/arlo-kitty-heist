class_name HiveTruck
extends Vehicle
## A truck with a nest on its back. It circles, rams, swings its tail round, stands on its jacks and
## drops its door: crawlers come out, and in the doorway hangs the nest, its weak spot. Keep that
## door shut with a cable, a spike or something heavy behind it, and what is inside wants out: the
## box swells and bursts.

enum {ROAM, RAM, SWING, UNLOAD, DAZED, JAM}
## The steps of letting crawlers out.
enum {BRAKES, JACKS, FALLS, OUT, HELD, SHUTS}

const NAMES: Array[StringName] = [&"roam", &"ram", &"swing", &"unload", &"crash", &"jam"]
const MODEL := "res://robots/ground/models/hive_truck.glb"
const SKIN := "res://robots/ground/truck_skin.tres"
## Where the parts are, from the street under its middle.
const AT := {
	&"chassis": Vector3(0, 1.3, 0),
	&"hive": Vector3(0, 1.6, 1.35),
	&"door": Vector3(0, 1.75, 4.47),
	&"nest": Vector3(0, 3.0, 3.65),
	&"plow": Vector3(0, 0.95, -4.9),
	&"grille": Vector3(0, 2.25, -4.72),
	&"engine": Vector3(0, 2.2, -4.0),
	&"jack_l": Vector3(-1.25, 1.3, -1.2),
	&"jack_r": Vector3(1.25, 1.3, -1.2),
	&"eye": Vector3(0, 3.5, -3.0),
}
const WHEEL_R := 0.78
const AXLES: Array[float] = [-3.3, 1.5, 3.3]
const RAMP := 2.39                    ## Radians the door falls: its edge lies on the street then.
const DOOR := Vector2(1.2, 2.35)      ## Half its width, and its length.
const CRUISE := 12.0
const FAST := 17.0
const MOST := 5                       ## Crawlers of its own that run about at once.
const HEAVY := 250.0                  ## Kilograms behind the door that keep it shut.
const JAM_TIME := 4.0
const JACK_HOLDS := 45.0              ## Points a jack takes while it carries the truck: one good kick.

var doing := ROAM
## Seconds in what it does now.
var t := 0.0
## How far the door is open, 0 to 1.
var door := 0.0
## How far the jacks are out, 0 to 1.
var jacks := 0.0
## How far the box is swollen, 0 to 1.
var swell := 0.0
## Crawlers ready inside.
var brood := 3
## Its engine is out: it stands where it is.
var stalled := false

var _step := BRAKES
var _step_t := 0.0
var _door_to := 0.0
var _door_speed := 2.0
var _ram_wait := 3.0
var _unload_wait := 5.0
var _breed := 0.0
var _next_out := 0.0
var _to_come := 0
var _side := 1.0
var _goal := Vector3.INF
var _goal_left := 0.0
var _lines_up := 0.0
var _fell_to := 0.0
var _was_fast := 0.0
var _nest_hurt := 99.0
var _burnout := 0.0
var _eye_yaw := 0.0
var _out: Array = []
var _tyres: Array[MeshInstance3D] = []
var _spun := PackedFloat32Array([0, 0, 0, 0, 0, 0])      # radians, a tick ago
var _fan: MeshInstance3D
var _fan_at := 0.0
var _lantern: SpotLight3D             # light out of its open door
var _hum: RefCounted
var _look: VehicleLook
var _n := 0


func _init() -> void:
	super()
	hud_name = "HIVE TRUCK"
	max_hull = 800.0
	size = 2.0
	bounce = 1.6
	damp = 0.35
	droop = 0.3
	power = 9.0
	brakes = 14.0
	grip = 10.5
	turns = 0.6
	base = 6.6
	girth = Vector3(7.4, 7.6, 1.7)
	grinds = 1000.0
	grinds_round = 1.3
	belly = AABB(Vector3(-2.0, -1.35, -5.2), Vector3(4.0, 1.0, 9.4))
	on_street = [&"door", &"jack_l", &"jack_r"]
	vents = [Vector3(-0.8, 1.2, -4.7), Vector3(0.8, 1.2, -4.7), Vector3(-1.4, 0.4, -2.2), Vector3(1.4, 0.4, -2.2)]


func _build() -> void:
	_look = VehicleLook.new(MODEL, SKIN)
	var frame := _add(&"chassis", 4300.0, &"", [
		VehicleLook.box(Vector3(2.0, 0.6, 9.2), Vector3(0, -0.1, 0.1)),
		VehicleLook.box(Vector3(2.9, 2.0, 2.7), Vector3(0, 1.1, -3.35)),
	])
	frame.armor = 0.3
	frame.center_of_mass = Vector3(0, -0.05, 0.5)
	var hive := _add(&"hive", 2400.0, &"chassis", [
		VehicleLook.box(Vector3(3.2, 2.0, 6.2), Vector3(0, 1.4, 0)),
		VehicleLook.box(Vector3(2.1, 2.75, 6.2), Vector3(0, 1.4, 0)),
	], VehicleLook.STEEL)
	hive.armor = 0.3
	hive.breaks = false
	hive.tear_dist = 4.0
	hive.set_meta(&"rip", &"never")
	var gate := _add(&"door", 480.0, &"hive", [VehicleLook.box(Vector3(2.5, 2.3, 0.26), Vector3(0, 1.2, 0))], VehicleLook.RED)
	gate.armor = 0.1
	gate.hp = 260.0
	gate.tear_force = 90000.0
	_grip(gate, Vector3(0, 2.2, 0.1), Vector3.BACK)
	var nest := _add(&"nest", 150.0, &"hive", [VehicleLook.ball(0.8)], VehicleLook.DARK, true)
	nest.breaks = false
	nest.armor = 0.2
	for i in 6:
		var s := -1.0 if i % 2 == 0 else 1.0
		var z := AXLES[i / 2]
		var rest := Vector3(s * 1.45, WHEEL_R, z)
		var shapes := [VehicleLook.axle(0.62, 0.56)]
		var id := StringName("wheel_%d" % i)
		var w := add_part(id, 180.0, frame, Transform3D(Basis.IDENTITY, rest - AT[&"chassis"]), _look.mesh(&"wheel"), shapes)
		var tyre := w.get_child(0) as MeshInstance3D
		# One mesh for all six; its hub looks out to the right.
		tyre.rotation.y = PI if s < 0.0 else 0.0
		VehicleLook.dirt(tyre, 0.7, true)
		w.armor = 0.1
		w.hp = 150.0
		w.tear_force = 60000.0
		_grip(w, Vector3(s * 0.3, 0, 0), Vector3(s, 0, 0))
		_tyres.append(tyre)
		foot(w, rest - AT[&"chassis"], WHEEL_R, i < 2, i >= 2)
	# Its lower edge is only drawn: it must not catch on the street when the nose dips.
	var plow := _add(&"plow", 700.0, &"chassis", [VehicleLook.box(Vector3(3.5, 0.9, 0.7), Vector3(0, 0.25, 0))], VehicleLook.RED)
	plow.armor = 0.05
	plow.hp = 420.0
	plow.tear_dist = 3.0
	var grille := _add(&"grille", 120.0, &"chassis", [VehicleLook.box(Vector3(1.9, 1.3, 0.16))], VehicleLook.STEEL)
	grille.armor = 0.15
	grille.hp = 110.0
	grille.tear_force = 26000.0
	_grip(grille, Vector3(0, 0.3, -0.1), Vector3.FORWARD)
	var engine := _add(&"engine", 420.0, &"chassis", [VehicleLook.box(Vector3(1.2, 1.0, 1.0))], VehicleLook.BLACK, true)
	engine.armor = 0.3
	engine.hp = 180.0
	engine.tear_force = 45000.0
	engine.set_meta(&"rip", &"never")
	_grip(engine, Vector3(0, 0.2, -0.5), Vector3.FORWARD)
	for s: float in [-1.0, 1.0]:
		var jack := _add(&"jack_l" if s < 0.0 else &"jack_r", 140.0, &"chassis", [VehicleLook.box(Vector3(0.3, 1.5, 0.35))], VehicleLook.STEEL)
		jack.armor = 0.15
		jack.hp = 90.0
		_grip(jack, Vector3(s * 0.15, 0.3, 0), Vector3(s, 0, 0))
	var eye := _add(&"eye", 110.0, &"chassis", [VehicleLook.box(Vector3(0.9, 0.5, 0.6))], VehicleLook.STEEL)
	eye.armor = 0.4
	eye.hp = 70.0
	eye.tear_force = 20000.0
	_grip(eye, Vector3(0, 0.1, 0.3), Vector3.UP)
	for p in parts:
		p.max_hp = p.hp
	_hang_in()


## What hangs and turns on it: the fan behind the grille, mud flaps, chains, a light in the box.
func _hang_in() -> void:
	part(&"jack_l").get_child(0).rotation.y = PI
	_fan = MeshInstance3D.new()
	_fan.mesh = _look.mesh(&"fan")
	# It turns round its own x: laid along the truck.
	_fan.transform = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, 0, -0.58))
	VehicleLook.dirt(_fan, 2.0)
	part(&"engine").add_child(_fan)
	for s: float in [-1.0, 1.0]:
		_hang(&"swing_flap", Vector3(s * 1.42, 0.16, 4.24))
		_hang(&"swing_chain", Vector3(s * 0.5, -0.3, 4.7))
	_lantern = SpotLight3D.new()
	# In the box, looking out of the door: down the ramp and over the street behind it. It throws no
	# shadow, so it hangs where little of it goes through the floor.
	_lantern.transform = Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, -0.36), Vector3(0, 1.7, 0.4))
	_lantern.spot_range = 13.0
	_lantern.spot_angle = 36.0
	_lantern.spot_angle_attenuation = 0.7
	_lantern.spot_attenuation = 0.8
	_lantern.light_color = Color(0.435, 0.953, 1.0)
	_lantern.light_specular = 0.3
	_lantern.shadow_enabled = false
	_lantern.distance_fade_enabled = true
	_lantern.distance_fade_begin = 60.0
	_lantern.distance_fade_length = 15.0
	_lantern.visible = false
	part(&"hive").add_child(_lantern)


func _hang(id: StringName, at: Vector3) -> void:
	var m := MeshInstance3D.new()
	m.name = String(id)
	m.mesh = _look.mesh(id)
	m.position = at
	VehicleLook.dirt(m, 1.0, true)
	part(&"chassis").add_child(m, true)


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
	react.ran_into.connect(_on_ran_into)


func _ready_robot() -> void:
	stunned.connect(_on_stunned)
	part_broken.connect(_on_part_off)
	hurt_taken.connect(func(_h: Hit) -> void: if door > 0.3: _nest_hurt = 0.0)
	_hum = Fx.loop(&"truck_loop", core, Vector3(0, 0.9, -3.8))


func _tune_react() -> void:
	react.top_speed = FAST
	react.smash = 230.0
	react.arms = 0.0
	react.carries = 0.5
	react.tips_at = 10.0
	react.gets_up = 1.3
	react.heave_speed = 4.0
	react.limps_at = 0.25


func act_name() -> StringName:
	return NAMES[doing]


# For tests and films: makes it do that now.
func begin_ram() -> void: _begin(RAM)
func begin_swing() -> void: _begin(SWING)
func begin_unload() -> void: _begin(UNLOAD)
func begin_jam() -> void: _begin(JAM)
func begin_crash() -> void: _crash()
func begin_nothing() -> void: idle = true


func _begin(what: int) -> void:
	doing = what
	t = 0.0
	power = 9.0
	handbrake = false
	_was_fast = 0.0
	_burnout = 0.0
	_step_to(BRAKES)
	parked = what in [UNLOAD, DAZED, JAM]
	if what not in [RAM, SWING]:
		attack_over()
	if what != JAM:
		swell = 0.0
	else:
		open_up(OPEN_MOST, &"jam")
	if what == UNLOAD:
		_to_come = mini(brood, MOST - alive())
	acted.emit(NAMES[what])


func _step_to(step: int) -> void:
	_step = step
	_step_t = 0.0


func _calm_down() -> void:
	_door_to = 0.0
	_door_speed = 1.0
	_goal_left = 0.0
	if doing == DAZED:
		_from_the_wall()
	_begin(ROAM)


## Its own crawlers that still run about.
func alive() -> int:
	_out = _out.filter(func(c: Variant) -> bool: return is_instance_valid(c) and not c.get(&"dead") == true)
	return _out.size()


func _collect() -> void:
	if doing == DAZED:
		_calm_down()


# ------------------------------------------------------------ what it thinks


func _brain(dt: float) -> void:
	t += dt
	_ram_wait -= dt
	_unload_wait -= dt
	match doing:
		ROAM: _roam(dt)
		RAM: _ram(dt)
		SWING: _swing(dt)
		DAZED:
			stop()
			if reels <= 0.0:
				_calm_down()
		UNLOAD, JAM: stop()


func _roam(dt: float) -> void:
	if not is_instance_valid(target) or idle:
		stop()
		return
	var to := target_at()
	var d := far(to)
	var b := bearing(to)
	var level := absf(to.y - (core.global_position.y - 1.3)) < 3.5
	if stalled:
		stop()
		if _unload_wait <= 0.0 and _to_let_out() > 0:
			_begin(UNLOAD)
		return
	if _backs > 0.0:
		drive_to(to, CRUISE, dt)
		return
	if _unload_wait <= 0.0 and d > 9.0 and d < 46.0 and _to_let_out() > 0 and door_held() != &"wall" and absf(pace_now) < 10.0 and _tail_room():
		_begin(UNLOAD)
		return
	if _ram_wait <= 0.0 and level and d > 12.0 and d < 44.0 and has(&"plow") and absf(b) < 0.3 and _sees(to) and may_attack():
		_begin(RAM)
		return
	# It brings its nose round for that when it is far enough off.
	_lines_up -= dt
	if _ram_wait <= 0.0 and level and _lines_up < -2.0 and d > 19.0 and d < 44.0 and has(&"plow") and _sees(to):
		_lines_up = 4.5
	if _lines_up > 0.0 and d > 9.0:
		turn = clampf(b * 2.5, -1.0, 1.0)
		gas = 8.0
		handbrake = false
		_mind_being_stuck(dt)
		return
	if level and d < 8.0 and absf(pace_now) > 6.0 and absf(b) > 0.8 and absf(b) < 2.3 and may_attack(true):
		_begin(SWING)
		return
	_goal_left -= dt
	if _goal_left <= 0.0 or not _goal.is_finite() or far(_goal) < 7.0:
		_pick_goal(to)
	drive_to(_goal, CRUISE, dt)


## How many it could let out now.
func _to_let_out() -> int:
	return mini(brood, MOST - alive())


## Somewhere round the player, best where it has a straight run at him.
func _pick_goal(to: Vector3) -> void:
	_goal_left = 7.0
	_goal = to
	var map := DriveMap.of(self)
	var best := INF
	for i in 12:
		var a := randf() * TAU
		var p := to + Vector3(cos(a), 0, sin(a)) * randf_range(20.0, 32.0)
		if not map.is_open(p):
			continue
		var s := absf(bearing(p)) * 8.0 + absf(far(p) - 28.0) * 0.5 + randf() * 8.0
		if map.clear(p, to):
			s -= 14.0
		if s < best:
			best = s
			_goal = p


func _sees(at: Vector3) -> bool:
	var from := core.global_position + Vector3.UP * 1.2
	return Phys.ray(self, from, at + Vector3.UP * 1.4, Layers.WORLD).is_empty()


## There is street behind it for the door to fall on.
func _tail_room() -> bool:
	return not DriveMap.of(self).is_shut(core.global_position + core.global_basis.z * 7.5)


# ---------------------------------------------- it rams


func _ram(_dt: float) -> void:
	var to := target_at()
	var b := bearing(to)
	if t < 0.75:
		# It stands on its brakes, the back wheels scream, the lamps flare: get out of the way.
		if _burnout == 0.0:
			Fx.play(&"truck_ram", core.global_transform * Vector3(0, 0.4, -3.4), 1.0, ahead())
		_burnout = 1.0
		gas = 0.0
		turn = clampf(b * 1.5, -1.0, 1.0)
		return
	_burnout = 0.0
	power = 14.0
	gas = FAST
	# It follows only so far: a step aside in time and it goes past.
	turn = clampf(b * 1.4, -0.35, 0.35) if absf(b) < 0.9 else 0.0
	_was_fast = maxf(_was_fast - 14.0 * _dt, pace_now)
	if _was_fast > 8.0 and pace_now < _was_fast - 6.0:
		_crash()
		return
	var past := absf(b) > 1.4 and t > 1.2
	if t > 6.0 or past or (t > 2.2 and pace_now < 2.0):
		_ram_wait = randf_range(3.5, 5.5)
		if past and far(to) < 9.0 and pace_now > 7.0:
			_begin(SWING)
		elif past and _to_let_out() > 0 and _unload_wait < 6.0:
			_begin(UNLOAD)
		else:
			_calm_down()


## The back wheels lock and its tail comes round: at whoever stands beside it.
func _swing(_dt: float) -> void:
	var b := bearing(target_at())
	if t < 0.05:
		_side = -signf(b)
	gas = 4.0
	turn = _side
	handbrake = t > 0.12
	if t > 1.5 or absf(pace_now) < 1.0 and t > 0.4 or absf(b) > 2.7:
		handbrake = false
		if _to_let_out() > 0 and _unload_wait < 5.0 and absf(b) > 1.9:
			_begin(UNLOAD)
		else:
			_calm_down()


## What stands in its way breaks or stops it dead. The reactions break it.
func _on_ran_into(_at: Vector3, _dir: Vector3, through: bool) -> void:
	if doing == RAM and not through and _was_fast > 7.0 and can_act():
		_crash()


## It ran into something stronger than it is: its door flies open.
func _crash() -> void:
	var at := core.global_transform * Vector3(0, 0.2, -5.0)
	Fx.play(&"crash", at, 2.2, -ahead())
	Fx.shake(0.4, at)
	_ram_wait = randf_range(7.0, 10.0)
	core.linear_velocity *= 0.3
	hull = maxf(hull - 50.0, 1.0)
	_begin(DAZED)
	stun(OPEN_MOST)


## What it was doing is over, and its door flies open.
func _out_of_step(why: StringName) -> void:
	if why == &"jam" or doing == JAM:
		return
	_ram_wait = maxf(_ram_wait, 2.5)
	_unload_wait = maxf(_unload_wait, 3.0)
	if doing != DAZED:
		_begin(DAZED)


func _sinks_to() -> float:
	return _fell_to if _fell_to != 0.0 else super()


## It stood on that jack: the whole corner comes down on the street.
func _topple(side: float) -> void:
	_fell_to = side
	var at := core.global_transform * Vector3(side * 1.6, -0.6, -1.2)
	Fx.play(&"metal_snap", at, 1.4, Vector3.UP)
	Fx.play(&"robot_step", at, 2.4, Vector3.UP)
	open_up(2.3, &"trip")
	# The other jack holds its side up.
	_slump = Vector3(-0.03, -0.05, -side * 0.17)
	core.push(Vector3.DOWN * core.mass * 1.4, at)
	core.angular_velocity -= core.global_basis.z * side * 1.1
	_fell_to = 0.0


func _on_stunned(seconds: float) -> void:
	if doing in [RAM, SWING, UNLOAD] and seconds >= SHRUGS:
		_unload_wait = maxf(_unload_wait, 3.0)
		_begin(DAZED)


# ---------------------------------------------- it lets them out


## What keeps the door shut: `cable`, `spike`, `rubble` or `wall`. Nothing: "".
func door_held() -> StringName:
	if not has(&"door"):
		return &""
	var by_hand := _held_by_hand()
	if by_hand != &"":
		return by_hand
	var xf := core.global_transform.orthonormalized()
	var s := BoxShape3D.new()
	s.size = Vector3(2.1, 2.6, 1.5)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = s
	q.transform = xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.9, 5.45))
	q.collision_mask = Layers.WORLD | Layers.LOOSE | Layers.ROBOTS
	var kg := 0.0
	for r in get_world_3d().direct_space_state.intersect_shape(q, 24):
		var b := r.collider as Node3D
		if Phys.robot_of(b) == self:
			continue
		if b is RigidBody3D and not (b as RigidBody3D).freeze:
			kg += Phys.mass(b)
		elif b is StaticBody3D and _stands_high(b, xf):
			return &"wall"
	return &"rubble" if kg >= HEAVY else &""


## A cable on the door, or a spike through it.
func _held_by_hand() -> StringName:
	if not has(&"door"):
		return &""
	var d := part(&"door")
	for h: Array in _hooks.get(d, []):
		if h[1] == &"tether":
			return &"cable"
	for s in react._spikes():
		if s.on == d:
			return &"spike"
	return &""


## Not the street, nor a kerb: something as high as the door's sill.
func _stands_high(_b: Node3D, xf: Transform3D) -> bool:
	return not Phys.ray(self, xf * Vector3(0, 1.3, 4.7), xf * Vector3(0, 1.3, 6.1), Layers.WORLD).is_empty()


## Step by step. It goes on while something else keeps its head busy.
func _unload(dt: float) -> void:
	_step_t += dt
	match _step:
		BRAKES:
			if absf(pace_now) < 0.7 or _step_t > 1.6:
				_step_to(JACKS)
				Fx.play(&"truck_jam", core.global_transform * Vector3(0, -0.4, -1.2), 0.35, Vector3.DOWN)
		JACKS:
			if _step_t > 0.45:
				if door_held() != &"":
					_step_to(HELD)
					open_up(OPEN_MOST, &"jam")
				else:
					_open()
		HELD:
			# It throws itself against the door from inside.
			var beat := fmod(_step_t, 0.42)
			_door_to = 0.05 if beat < 0.12 else 0.0
			_door_speed = 1.2
			if beat < dt:
				Fx.play(&"truck_jam", core.global_transform * Vector3(0, 1.4, 4.6), 0.7, core.global_basis.z)
				core.push(core.global_basis.z * core.mass * 0.5, core.global_transform * Vector3(0, 1.5, 0))
			if door_held() == &"":
				_open()
			elif _step_t > 1.3:
				_begin(JAM)
		FALLS:
			if door > 0.97:
				_slap()
				_step_to(OUT)
				_next_out = 0.2
		OUT:
			_next_out -= dt
			if _to_come > 0 and _next_out <= 0.0:
				_to_come -= 1
				_next_out = 0.45
				let_out()
			if _to_come <= 0 and (_step_t > 4.6 or (_step_t > 2.4 and _nest_hurt < 1.2)):
				_step_to(SHUTS)
				_door_to = 0.0
				_door_speed = 0.95
				Fx.play(&"truck_door", core.global_transform * Vector3(0, 0.6, 4.6), 0.5, Vector3.UP)
		SHUTS:
			if door < 0.02 or not has(&"door"):
				_unload_wait = randf_range(10.0, 14.0)
				_ram_wait = minf(_ram_wait, 1.5)
				_calm_down()


func _open() -> void:
	_step_to(FALLS)
	_door_to = 1.0
	_door_speed = 2.4
	Fx.play(&"truck_door", core.global_transform * Vector3(0, 0.6, 4.6), 1.0, core.global_basis.z)
	if not has(&"door"):
		door = 1.0


## The door lands on the street, and on whoever stood there.
func _slap() -> void:
	if not has(&"door"):
		return
	var back := core.global_basis.z
	var at := core.global_transform * Vector3(0, -1.0, 5.6)
	Fx.play(&"robot_step", at, 1.8, Vector3.UP)
	for b in Phys.around(self, at, 1.9, Layers.PLAYER | Layers.LOOSE | Layers.ROBOTS, 16):
		if Phys.robot_of(b) == self:
			continue
		var dir := (back + Vector3.UP * 0.5).normalized()
		if b.is_in_group(&"player"):
			strike(b, 16.0, b.global_position, dir, 3600.0, part(&"door"))
		elif Phys.movable(b) and b is RigidBody3D:
			GadgetKit.shove(b, dir * minf(6.0, 4000.0 / maxf(Phys.mass(b), 1.0)))


## One crawler jumps out over the sill.
func let_out(dizzy := 0.0, speed := 5.5) -> Node3D:
	brood = maxi(brood - 1, 0)
	_side = -_side
	if not ResourceLoader.exists(Game.ROBOTS[&"crawler"]):
		return null      # Nobody has built one yet.
	var xf := core.global_transform.orthonormalized()
	var back := xf.basis.z
	var at := xf * Vector3(0.62 * _side, 0.62, 4.5)
	var c := Game.spawn(&"crawler", at, at + back * 10.0 + xf.basis.x * _side * 3.0)
	_out.append(c)
	if c is Robot:
		var r := c as Robot
		for p in r.parts:
			for q in parts:
				p.add_collision_exception_with(q)
		r.push((back * speed + Vector3.UP * 2.6 + xf.basis.x * _side * randf_range(0.4, 1.6)) * r.mass_total)
		if dizzy > 0.0:
			r.stun(dizzy)
	get_tree().create_timer(1.2).timeout.connect(_apart.bind(weakref(c)))
	return c


## It is out of the way: from now on it bumps into the truck like anybody else.
func _apart(who: WeakRef) -> void:
	var r := who.get_ref() as Robot
	if r == null or not is_instance_valid(core):
		return
	for p in r.parts:
		if is_instance_valid(p):
			for q in parts:
				p.remove_collision_exception_with(q)


## Everything that is still inside falls out at once, and lies there for that long.
func spill(dizzy: float) -> void:
	if dead and brood <= 0:
		return
	_door_to = 1.0
	_door_speed = 4.0
	for i in mini(brood, 3):
		let_out(dizzy, randf_range(3.0, 7.0))


# ------------------------------------------------------------ the door will not open


func _jam(dt: float) -> void:
	swell = clampf(t / JAM_TIME, 0.0, 1.0)
	var every := lerpf(0.55, 0.16, swell)
	_step_t += dt
	if _step_t > every:
		_step_t = 0.0
		var side := Vector3(randf() - 0.5, randf() * 0.4, randf() - 0.5).normalized()
		core.push(side * core.mass * (0.6 + swell * 1.6), core.global_transform * Vector3(0, 1.8, 1.4))
		Fx.play(&"truck_jam", core.global_transform * (Vector3(0, 1.6, 1.4) + side * 1.6), 0.5 + swell, side)
	if t >= JAM_TIME:
		_burst()


## Somebody slammed the door and nailed it shut from outside: what is in there wants out at once. It
## swells for so many seconds and bursts, also when the truck is stunned.
func shut_in(_by: Node = null, seconds := 0.8) -> void:
	if dead:
		return
	door = 0.0
	_door_to = 0.0
	_begin(JAM)
	t = maxf(JAM_TIME - seconds, 0.0)


## The box bursts from inside, and that is the end of the truck.
func _burst() -> void:
	var xf := core.global_transform.orthonormalized()
	var at := xf * Vector3(0, 1.8, 1.6)
	set_meta(&"way", &"door")
	set_meta(&"by", Game.exo)
	Fx.play(&"truck_burst", at, 3.0, Vector3.UP)
	Fx.shake(0.8, at)
	spill(3.0)
	for id: StringName in [&"door", &"nest", &"hive"]:
		if has(id):
			var p := part(id)
			var out := (p.global_transform * p.center_of_mass - at).normalized() + Vector3.UP * 0.9
			p.break_off(out * p.mass * (13.0 if id == &"door" else 6.0))
	Wreck.blast(at, 7.0, 60.0, 5000.0, self)
	die(Hit.make(Hit.BLAST, max_hull, at, Vector3.UP, Game.exo, self))


# ------------------------------------------------------------ what comes off


func _on_part_off(p: RobotPart) -> void:
	match p.id:
		&"grille":
			if has(&"engine"):
				part(&"engine").weak = true
				part(&"engine").remove_meta(&"rip")
		&"engine":
			stalled = true
			if _hum:
				_hum.call(&"stop")
				_hum = null
			if doing in [RAM, SWING]:
				_begin(DAZED)
		&"door":
			door = 1.0
		&"jack_l", &"jack_r":
			if not dead and jacks > 0.4:
				_topple(signf(p.rest.origin.x))


# ------------------------------------------------------------ what it meets


## The plow throws up what it meets; a wheel or a flank at speed hurts too.
func _run_over() -> void:
	if pace_now < 5.0 or _n % 2 == 1:
		return
	var s := BoxShape3D.new()
	s.size = Vector3(3.5, 1.9, 1.6)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = s
	q.transform = core.global_transform.orthonormalized() * Transform3D(Basis.IDENTITY, Vector3(0, -0.1, -5.6))
	q.collision_mask = Layers.PLAYER | Layers.LOOSE | Layers.ROBOTS
	var way := ahead()
	var done: Array[Node] = []
	for r in get_world_3d().direct_space_state.intersect_shape(q, 20):
		var b := r.collider as Node3D
		var who := Phys.owner_of(b)
		var bot := Phys.robot_of(b)
		if b == null or bot == self or done.has(who):
			continue
		done.append(who)
		var aside := core.global_basis.x * signf((core.global_transform.affine_inverse() * b.global_position).x + 0.01)
		if b.is_in_group(&"player"):
			# Who flies in over its nose is not under it.
			if b.global_position.y < q.transform.origin.y - 0.2:
				# A ram is seen coming: that one is meant to hurt. Brushed by one that only drives past: less.
				var points := remap(clampf(pace_now, 6.0, FAST), 6.0, FAST, 18.0, 38.0) if doing == RAM else clampf(6.0 + pace_now, 11.0, 18.0)
				if strike(b, points, b.global_position, (way + Vector3.UP * 0.6 + aside * 0.4).normalized(), 450.0 * (6.0 + pace_now * 0.7), part(&"plow") if has(&"plow") else core):
					Fx.play(&"robot_step", b.global_position, 1.6, -way)
					if doing == RAM:
						_hit_wait = ONE_RUN
		elif bot and Phys.mass(b) < 4000.0:
			Hit.deal(b, Hit.make(Hit.CRUSH, 20.0 + pace_now * 5.0, b.global_position, (way + Vector3.UP * 0.5 + aside * 0.6).normalized(), self, self, Phys.mass(b) * 8.0, 1.0))
		elif b is BigCar:
			if pace_now > 8.0 and not b.has_meta(&"plowed"):
				b.set_meta(&"plowed", true)
				Hit.deal(b, Hit.make(Hit.CRUSH, 45.0, b.global_position - way * 0.8, (way + Vector3.UP * 0.55 + aside * 0.7).normalized(), self, self, Phys.mass(b) * pace_now * 0.55))
				get_tree().create_timer(1.5).timeout.connect(func() -> void: if is_instance_valid(b): b.remove_meta(&"plowed"))


## Its tail comes round and hits whoever stands there.
func _sweep() -> void:
	if absf(core.angular_velocity.y) < 0.9 or _hit_wait > 0.0 or not is_instance_valid(target):
		return
	var l := core.global_transform.affine_inverse() * target.global_position
	if absf(l.x) > 2.6 or absf(l.x) < 1.2 or l.z < 0.0 or l.z > 5.4 or l.y > 2.8 or l.y < -2.5:
		return
	# The side that comes, not the one that leaves. A turn to its left throws the tail to its right.
	var side := signf(core.angular_velocity.y)
	if signf(l.x) != side:
		return
	var goes := core.global_basis.x * side
	var v := absf(core.angular_velocity.y) * l.z
	strike(target, clampf(8.0 + v * 2.0, 12.0, 20.0), target.global_position + Vector3.UP, (goes + Vector3.UP * 0.45).normalized(), 450.0 * (4.0 + v), core)
	Fx.play(&"robot_step", target.global_position + Vector3.UP, 1.4, goes)


# ------------------------------------------------------------ every tick


func _move(dt: float) -> void:
	_n += 1
	_nest_hurt += dt
	if brood < 3 and doing != JAM:
		_breed += dt
		if _breed > 5.0:
			_breed = 0.0
			brood += 1
	if doing == JAM and not dead:
		# What is in there does not care how the truck feels.
		if not can_act():
			t += dt
		_jam(dt)
		if dead:
			return
	elif stun_left <= 0.0 and not dead:
		# Whatever holds the door, they want out soon.
		if _held_by_hand() != &"" and doing in [ROAM, RAM] and _step_t > 2.5 and brood > 0:
			_begin(UNLOAD)
		match doing:
			UNLOAD: _unload(dt)
			ROAM, RAM: _step_t = _step_t + dt if _held_by_hand() != &"" else 0.0
	if stalled or not can_act():
		stop()
	var up := doing in [UNLOAD, JAM] and _step != BRAKES and _step != SHUTS or doing == JAM or react.feet.off()
	jacks = move_toward(jacks, 1.0 if up else 0.0, dt * 2.6)
	for f in feet:
		f.radius = WHEEL_R + 0.12 * jacks
	super(dt)
	_run_over()
	_sweep()


func _pose(dt: float) -> void:
	ease_feet(dt)
	if doing == DAZED and (stun_left > 0.0 or reels > 0.0):
		_door_to = 1.0
		_door_speed = 3.0
	var was := door
	door = move_toward(door, _door_to, _door_speed * dt)
	if was < 1.0 and door >= 1.0 and doing == DAZED:
		_slap()
	var bare := door > 0.3 or not has(&"door")
	if has(&"nest") and part(&"nest").weak != bare:
		part(&"nest").weak = bare
	glow = 0.35 + 0.65 * maxf(clampf(door, 0.0, 1.0), swell) + 0.3 * sin(Engine.get_physics_frames() * 0.1)
	if doing == JAM or _burnout > 0.0:
		glow += 1.4 if _n % 8 < 4 else 0.0

	for i in feet.size():
		var f := feet[i]
		if not is_instance_valid(f.part) or f.part.loose:
			continue
		var yaw := wheel * turns if f.steers else 0.0
		var goes := pace_now
		if handbrake and f.locks or f.stuck > 0.0:
			goes = 0.0
		elif _burnout > 0.0 and f.locks:
			goes = 15.0
		_spun[i] = f.spin
		f.spin += goes / WHEEL_R * dt
		f.part.goal = core.goal * Transform3D(Basis(Vector3.UP, yaw), f.part.rest.origin + Vector3.UP * (f.lift - 0.12 * jacks))
	if has(&"hive"):
		var h := part(&"hive")
		# It breathes, always.
		var box := h.get_child(0) as GeometryInstance3D
		box.set_instance_shader_parameter(&"swell", maxf(swell, 0.07 + 0.05 * sin(Engine.get_physics_frames() * 0.03)))
		box.set_instance_shader_parameter(&"heat", smoothstep(0.25, 1.0, swell))
		if has(&"door"):
			# By where the box really hangs, and where its hinge will be when the door has followed: rearing
			# and reeling is laid over this afterwards.
			var hangs := h.global_transform.orthonormalized()
			hangs.origin.y += minf(Phys.velocity_at(h, hangs * part(&"door").rest.origin).y, 0.0) * dt * 2.0
			part(&"door").goal = h.goal * Transform3D(Basis(Vector3.RIGHT, _door_turns(hangs)), part(&"door").rest.origin)
	for id: StringName in [&"jack_l", &"jack_r"]:
		if has(id):
			var j := part(id)
			j.goal = core.goal * Transform3D(Basis.IDENTITY, j.rest.origin + Vector3.DOWN * 0.62 * jacks)
			# Out of its sleeve it is a weak spot, and one good kick takes it away.
			if j.weak != (jacks > 0.5):
				j.weak = jacks > 0.5
				j.hp = minf(j.hp, JACK_HOLDS)
	if has(&"plow"):
		var p := part(&"plow")
		var low := clampf(t * 3.0, 0.0, 1.0) if doing == RAM else 0.0
		p.goal = core.goal * Transform3D(Basis(Vector3.RIGHT, -0.12 * low), p.rest.origin + Vector3.DOWN * 0.12 * low)
	if has(&"eye"):
		var e := part(&"eye")
		var to := react.looks_at if react.looks_at.is_finite() else target_at()
		_eye_yaw = lerp_angle(_eye_yaw, clampf(bearing(to), -2.6, 2.6) if can_act() else sin(t * 2.3) * 0.5, 1.0 - exp(-8.0 * dt))
		e.goal = core.goal * Transform3D(Basis(Vector3.UP, _eye_yaw), e.rest.origin)
	if has(&"hive"):
		var shines := (clampf(door * 1.3 - 0.1, 0.0, 1.0) if has(&"door") else 1.0) * glow
		_lantern.visible = shines > 0.02
		_lantern.light_energy = shines * 6.0
	if _hum:
		_hum.set(&"level", clampf(0.25 + absf(pace_now) / FAST * 0.6 + _burnout * 0.5, 0.0, 1.0))


func _process(dt: float) -> void:
	# Between two ticks too, or the wheels flicker.
	var k := Engine.get_physics_interpolation_fraction()
	for i in feet.size():
		if absf(feet[i].spin - _spun[i]) > 0.0001 and is_instance_valid(_tyres[i]) and not feet[i].part.loose:
			var a := lerpf(_spun[i], feet[i].spin, k)
			_tyres[i].set_instance_shader_parameter(&"turn", fposmod(a if i % 2 == 0 else -a, TAU))
	if not stalled and not dead and is_instance_valid(_fan):
		_fan_at = fposmod(_fan_at + dt * (9.0 + absf(pace_now) + _burnout * 14.0), TAU)
		_fan.set_instance_shader_parameter(&"turn", _fan_at)


## Radians the door hangs down. It stops where its lower corner meets the street, also when the truck
## sags on its springs or leans over.
func _door_turns(box: Transform3D) -> float:
	var a := RAMP * _fall(door)
	if door < 0.6 or feet[4].at == Vector3.ZERO:
		return a
	var b := box.basis
	var hinge := box * part(&"door").rest.origin
	var high := hinge.y - DOOR.x * absf(b.x.y) - (feet[4].at.y + feet[5].at.y) * 0.5
	return clampf(atan2(b.z.y, b.y.y) + acos(clampf(-high / DOOR.y, -1.0, 1.0)), minf(a, 1.5), a)


## The door falls: slow at first, then all at once.
static func _fall(x: float) -> float:
	return x * x * (1.6 - 0.6 * x)


func _exit_tree() -> void:
	if _hum:
		_hum.call(&"stop")
