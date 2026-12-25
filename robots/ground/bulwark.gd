class_name Bulwark
extends Robot
## A gate that walks. It keeps a shield as large as itself between you and it, shoves with it, slams
## it into the street, and charges through whatever stands in its way. From the front nothing gets
## through, so throw it out of step first: drag the shield aside with the hook, the palm or a cable,
## catch its slam at the last moment, trip it, ram the back of its knee, lure its charge into
## something solid. Or get behind it: after each big blow it lets off steam, and then the lids over
## its reactor stand open.

## What it has just begun to do, by name. For looks, sounds and the reactions.
signal acted(what: StringName)
## Somebody has been at its back too long: in HISS seconds it blows off its steam.
signal hisses

enum {WALK, WIND, CHARGE, BRAKE, SLAM, BASH, SHELL}

const NAMES: Array[StringName] = [&"walk", &"wind", &"charge", &"brake", &"slam", &"bash", &"shell"]
const MODEL := "res://robots/ground/models/bulwark.glb"
const LEGS: Array[StringName] = [&"thigh_l", &"thigh_r", &"shin_l", &"shin_r", &"foot_l", &"foot_r"]

const STAND := 3.2               ## Metres from the street to the middle of its body, knees a little bent.
const SOLE := 0.37
## Nobody stops it by standing in its way: the exo feels it, it does not feel the exo.
const TOUCHES := Layers.ROBOT_MASK & ~Layers.PLAYER
const PACE := 3.1                ## m/s
const RUN := 12.5
const TURN := 0.95               ## rad/s: slow enough to get behind it.
const UPPER := 1.15              ## From shoulder to elbow, and from there to what the hand holds.
const FORE := 1.60
const WIND_UP := 0.95            ## Seconds it gathers itself before it charges,
const RAISED := 0.92             ## and before the shield comes down.
const DRAWN := 0.48
const AIMED := 0.85
const SLAM_FAR := 13.0           ## Metres the wave of a slam runs.
const TUGS := 0.42               ## Seconds of dragging that pull the shield out of its hands.
const TIGHT := 7.0               ## Seconds it holds on tighter after that.

# Points. A big blow is seen coming at least 0.7 s ahead (docs/INTERFACES.md, "how hard it is").
const HARM_RUN := 40.0
const HARM_SLAM := 40.0
const HARM_WAVE := 32.0
const HARM_BASH := 18.0
const HARM_STEP := 9.0
## How often what falls on it counts: the city is what it can not hold its shield against.
const CRUSHED := 2.0
const LIGHT := 500.0             ## kg; anything lighter counts once
const AT_ITS_BACK := 1.3         ## seconds somebody may hammer away at its back;
const HISS := 0.75               ## then it hisses for so long, and blows him off with its steam
const HARM_STEAM := 12.0
const STEAM_WAIT := 4.5          ## seconds from one burst to the next, at least
const OWN_MESS := 12.0           ## seconds after it broke through a wall: what comes down then is its own doing
const AT_ONCE := 0.333           ## the most one blow takes of its hull: it is three openings at least
const OWN_MOST := 0.25           ## and leaves it this much of its hull, for the player

var doing := WALK
## Seconds in what it does now.
var t := 0.0
## For tests and films: it does nothing by itself; it walks and turns but does not attack.
var idle := false
var calm := false
var gait: Gait
var fall: BulwarkFall
## Seconds it still lets off steam: the lids stand open.
var venting := 0.0
## Seconds its shield is still out of the way, and to which side: -1 left, 1 right.
var aside := 0.0
var aside_way := 1.0
## Where it holds the shield, on its body.
var hold := Transform3D(Basis.IDENTITY, Vector3(0, -0.3, -2.0))

var _go := Vector3.ZERO          # m/s it wants to go
var _accel := 9.0
var _spin_to := 0.0              # rad/s it wants to turn
var _low := 0.0                  # metres it crouches
var _low_to := 0.0
var _pause := 1.2                # seconds it only walks after something it did
var _slam_wait := 1.0
var _charge_wait := 3.0
var _shell_wait := 5.0
var _way := Vector3.FORWARD      # of a charge
var _ran := 0.0
var _was_fast := 0.0
var _struck := {}                # whom this charge or blow has had already
var _done := false               # the blow of this act has fallen
var _aim := 0.0                  # radians the shield is turned after the player
var _hold_at := Vector3(0, -0.3, -2.0)
var _hold_turn := Vector3.ZERO   # pitch, yaw, roll
var _lids := 0.0
var _side_of := {}                 # and its right side
var _elbow := {-1.0: Vector3(-0.8, -0.6, 0.0), 1.0: Vector3(0.8, -0.6, 0.0)}     # which way it points
var _barrel := 0.3
var _tug := 0.0
var _tight := 0.0
var _back := 0.0                 # seconds somebody has been at its back
var _hiss := 0.0
var _steam_wait := 0.0
var _shut := 0.0                 # seconds the lids stay shut, whatever happens to it
var _own_mess := 0.0             # seconds what falls on it is its own doing
var _knees := 0.0                # points its legs took lately
var _feels := true
var _prey := Vector3.INF
var _falls_to := Vector3.ZERO
var _look_wait := 0.0
var _around := 0.0               # seconds it still goes round instead of through
var _path := PackedVector3Array()
var _path_wait := 0.0
var _hum: RefCounted
var _lamp: OmniLight3D
var _n := randi() % 30


func _init() -> void:
	super()
	hud_name = "BULWARK"
	max_hull = 900.0
	size = 1.0


func _build() -> void:
	var c := _add(&"core", 4300.0, &"", [_box(Vector3(2.2, 2.6, 2.0), Vector3(0, 0.65, 0.05))])
	c.armor = 0.5
	c.rest.origin = Vector3(0, STAND, 0)
	var r := _add(&"reactor", 170.0, &"core", [_box(Vector3(1.2, 1.2, 0.6), Vector3(0, 0, 0.27))])
	r.armor = 1.0
	r.breaks = false
	for s: float in [-1.0, 1.0]:
		var side := "_l" if s < 0.0 else "_r"
		var lid := _add(StringName("lid" + side), 70.0, &"core", [_box(Vector3(0.78, 1.1, 0.14), Vector3(-s * 0.33, 0, 0.66)), _box(Vector3(0.14, 1.1, 0.7), Vector3(-s * 0.02, 0, 0.3))])
		lid.armor = 0.3
		lid.hp = 110.0
		lid.tear_force = 30000.0
		_grip(lid, Vector3(-s * 0.4, 0, 0.7), Vector3.BACK)
	var head := _add(&"head", 90.0, &"core", [_box(Vector3(0.85, 0.5, 0.75), Vector3(0, 0.06, 0))])
	head.hp = 130.0
	head.armor = 0.6
	head.tear_force = 45000.0
	_grip(head, Vector3(0, 0.3, 0), Vector3.UP)
	var m := _add(&"mortar", 140.0, &"core", [_box(Vector3(0.55, 0.6, 1.2), Vector3(0, 0.05, -0.1))])
	m.hp = 110.0
	m.armor = 0.35
	m.tear_force = 40000.0
	_grip(m, Vector3(0, 0.3, 0.1), Vector3.UP)
	for s: float in [-1.0, 1.0]:
		var side := "_l" if s < 0.0 else "_r"
		var up := _add(StringName("upperarm" + side), 230.0, &"core", [_box(Vector3(0.75, 1.7, 0.95), Vector3(s * 0.1, -0.35, 0))])
		var fore := _add(StringName("forearm" + side), 260.0, up.id, [_box(Vector3(0.55, 1.75, 0.65), Vector3(0, -0.85, 0))])
		for a in [up, fore]:
			a.hp = 260.0
			a.armor = 0.4
			a.tear_force = 150000.0
			a.hold_accel = 900.0             # two long links: the second one has a long way round
		_grip(up, Vector3(s * 0.2, -0.3, 0), Vector3(s, 0, 0))
		var th := _add(StringName("thigh" + side), 330.0, &"core", [_box(Vector3(0.75, 1.6, 0.9), Vector3(0, -0.65, 0))])
		var sh := _add(StringName("shin" + side), 300.0, th.id, [_box(Vector3(0.75, 1.6, 0.9), Vector3(0, -0.72, 0))])
		var f := _add(StringName("foot" + side), 260.0, sh.id, [_box(Vector3(1.1, 0.5, 1.9), Vector3(0, -0.1, -0.2))])
		for l in [th, sh, f]:
			l.breaks = false
			l.armor = 0.45
			l.tear_force = INF
			l.tear_dist = INF
			l.set_meta(&"rip", &"never")
	var shield := _add(&"shield", 950.0, &"core", [_box(Vector3(4.4, 5.0, 0.7), Vector3(0, 0, -0.25)), _box(Vector3(0.8, 4.4, 0.8), Vector3(0, -0.1, -0.95))])
	shield.rest.origin = _hold_at
	shield.armor = 0.0
	shield.hp = 950.0
	shield.tear_force = 220000.0
	shield.tear_time = 0.25
	shield.tear_dist = 3.0
	shield.set_meta(&"rip", &"never")
	for p in parts:
		p.max_hp = p.hp
		p.collision_mask = TOUCHES & ~Layers.WORLD if p.id in LEGS else TOUCHES
	_lamp = OmniLight3D.new()
	_lamp.position = Vector3(0, 0, 0.9)
	_lamp.light_color = Color(0.435, 0.953, 1.0)
	_lamp.omni_range = 5.0
	_lamp.light_specular = 0.2
	_lamp.distance_fade_enabled = true
	_lamp.distance_fade_begin = 55.0
	_lamp.distance_fade_length = 15.0
	_lamp.visible = false
	r.add_child(_lamp)


func _add(id: StringName, kg: float, on: StringName, shapes: Array) -> RobotPart:
	var h := part(on) if on != &"" else null
	var rest := RobotModel.at(MODEL, id) - (RobotModel.at(MODEL, on) if h else Vector3.ZERO)
	return add_part(id, kg, h, Transform3D(Basis.IDENTITY, rest), RobotModel.look(MODEL, id), shapes)


static func _box(s: Vector3, at := Vector3.ZERO) -> Array:
	var b := BoxShape3D.new()
	b.size = s
	return [b, Transform3D(Basis.IDENTITY, at)]


## Where a hand takes hold of a part, and the way it comes out.
func _grip(p: RobotPart, at: Vector3, out: Vector3) -> void:
	var m := Marker3D.new()
	m.name = &"grip"
	m.transform = Transform3D(Basis.IDENTITY, at).looking_at(at + out, Vector3.BACK if absf(out.y) > 0.9 else Vector3.UP)
	p.add_child(m)


func _ready_robot() -> void:
	gait = Gait.new(self)
	gait.add(&"thigh_l", &"shin_l", &"foot_l", Vector3(-1.0, 0, 0.1), 0, Vector3.FORWARD, SOLE)
	gait.add(&"thigh_r", &"shin_r", &"foot_r", Vector3(1.0, 0, 0.1), 1, Vector3.FORWARD, SOLE)
	gait.stepped.connect(_on_step)
	fall = BulwarkFall.new(self)
	fall.landed.connect(_on_landed)
	_stroll()
	stunned.connect(_on_stunned)
	opened.connect(_on_opened)
	closed_up.connect(func(used: bool) -> void: aside = minf(aside, 0.35) if used else aside)
	part_broken.connect(_on_lets_go)
	_hum = Fx.loop(&"bulwark_loop", core, Vector3(0, 0.8, 0.6))
	for l in LandlordWave.ready_made() + LandlordShell.ready_made():
		l.visible = false
		core.add_child(l)


func _ready() -> void:
	super()
	react.ran_into.connect(_on_ran_into)
	react.feet.fell.connect(_on_fell)
	if react.get_script() == RobotReact:
		_tune_react()


## Numbers for the plain reactions, until it has its own kind in robots/react.
func _tune_react() -> void:
	react.top_speed = PACE
	react.smash = 210.0
	react.arms = 1.5
	react.carries = 0.7
	react.heaves = 3
	react.heave_speed = 4.5
	react.tips_at = 7.5
	react.gets_up = 1.5


func act_name() -> StringName:
	return NAMES[doing]


# For tests and films: makes it do that now.
func begin_charge() -> void: _begin(WIND)
func begin_slam() -> void: _begin(SLAM)
func begin_bash() -> void: _begin(BASH)
func begin_shell() -> void: _begin(SHELL)
func begin_nothing() -> void: idle = true


func _begin(what: int) -> void:
	doing = what
	t = 0.0
	_done = false
	if what != BRAKE:
		_struck.clear()
	acted.emit(NAMES[what])
	if what == WIND:
		Fx.play(&"bulwark_charge", center() + Vector3.DOWN * 2.0, 1.0, ahead())


## Back to walking, whatever it was doing.
func _stroll(rest_ := 1.5) -> void:
	attack_over()
	if doing == CHARGE or doing == WIND:
		_charge_wait = randf_range(7.0, 10.0)
	doing = WALK
	t = 0.0
	_pause = rest_
	_low_to = 0.0
	_accel = 9.0
	_go = Vector3.ZERO
	if gait:
		gait.stride = 1.9
		gait.pace = 0.5
		gait.lift = 0.5
		gait.wait = 0.05
		gait.leans = 0.34
		gait.thump = 0.55


# ------------------------------------------------------------ where things are


## Radians to a place from straight ahead; its left is above 0.
func bearing(at: Vector3) -> float:
	var l := core.global_transform.affine_inverse() * at
	return atan2(-l.x, -l.z)


## Metres to a place over the street.
func far(at: Vector3) -> float:
	return Vector2(at.x - core.global_position.x, at.z - core.global_position.z).length()


func ahead() -> Vector3:
	var f := -core.global_basis.z
	return Vector3(f.x, 0, f.z).normalized()


func target_at() -> Vector3:
	return target.global_position if is_instance_valid(target) else core.global_position + ahead() * 20.0


# ------------------------------------------------------------ what it thinks


func _brain(dt: float) -> void:
	t += dt
	_slam_wait -= dt
	_charge_wait -= dt
	_shell_wait -= dt
	match doing:
		WALK: _walk(dt)
		WIND: _wind()
		CHARGE: _charge(dt)
		BRAKE: _brake()
		SLAM: _slam()
		BASH: _bash()
		SHELL: _shell()


func _turn_to(at: Vector3, most: float) -> void:
	_spin_to = clampf(bearing(at) * 2.4, -most, most)


func _walk(dt: float) -> void:
	_go = Vector3.ZERO
	_spin_to = 0.0
	if idle or not is_instance_valid(target):
		return
	var to := target_at()
	var d := far(to)
	var high := to.y - gait.height()
	if not alert and d < 60.0:
		alert = true
		Fx.play(&"robot_alert", center(), 1.0)
	_pause -= dt
	if not calm and _pause <= 0.0 and venting <= 0.0 and aside <= 0.0 and _choose(to, d, high):
		return
	_walk_to(to, d, high, dt)


## Picks what it does next. False: it goes on walking.
func _choose(to: Vector3, d: float, high: float) -> bool:
	var b := absf(bearing(to))
	if high > 4.5:
		if _prey.is_finite() and _charge_wait <= 3.0 and far(_prey) > 8.0 and far(_prey) < 30.0 and absf(bearing(_prey)) < 0.3:
			return _go_for(WIND)
		if _shell_wait <= 0.0 and d < 60.0 and b < 0.7 and _sky_over_it():
			return _go_for(SHELL)
		return false
	if d < 5.8 and b < 0.8:
		return _go_for(SLAM if _slam_wait <= 0.0 else BASH, true)
	if _slam_wait <= 0.0 and d < 9.5 and b < 0.7:
		return _go_for(SLAM)
	if _charge_wait <= 0.0 and d > 8.0 and d < 38.0 and b < 0.3:
		_prey = Vector3.INF
		return _go_for(WIND)
	if _shell_wait <= 0.0 and d > 14.0 and d < 65.0 and b < 0.7 and _sky_over_it():
		return _go_for(SHELL)
	return false


## Begins it, if it is its turn.
func _go_for(what: int, close := false) -> bool:
	if not may_attack(close):
		return false
	_begin(what)
	return true


## The shield goes first: it walks the way it looks, and stands still while it turns round.
func _walk_to(to: Vector3, d: float, high: float, dt: float) -> void:
	var aim := to
	if high > 5.0:
		aim = _hold_of(to, dt)
	else:
		_look_wait -= dt
		if _look_wait <= 0.0:
			_look_wait = 0.6
			# Through a house it only goes at a run. At a walk it goes round.
			var r := Phys.ray(self, core.global_position, to + Vector3.UP * 1.5, Layers.WORLD)
			if not r.is_empty() and far(r.position) < d - 3.0 or react.pressed() > 1.2:
				_around = 2.0
	_around -= dt
	if d > 45.0 or _around > 0.0:
		aim = _round_to(aim, dt)
	_turn_to(aim, TURN)
	var b := bearing(aim)
	if aim == to and d < 4.3:
		return
	var way := aim - core.global_position
	way.y = 0.0
	way = (way.normalized() + ahead()).normalized()
	var fast := PACE * (0.45 if venting > 0.0 or aside > 0.0 else 1.0)
	_go = way * fast * clampf(1.5 - absf(b), 0.0, 1.0)
	_plough()


## The player is up in a building: it goes for what holds that up.
func _hold_of(to: Vector3, dt: float) -> Vector3:
	_look_wait -= dt
	if _look_wait <= 0.0:
		_look_wait = 2.5
		var s := Wreck.weakest_support(Vector3(to.x, core.global_position.y, to.z), 14.0)
		_prey = s.at if not s.is_empty() else Vector3.INF
	return _prey if _prey.is_finite() else to


## A way through the streets, for the times when straight on does not do.
func _round_to(to: Vector3, dt: float) -> Vector3:
	var map := DriveMap.of(self)
	if not map.ready_:
		return to
	_path_wait -= dt
	if _path_wait <= 0.0:
		_path_wait = 1.5
		_path = map.way(core.global_position, to)
	while _path.size() > 1 and far(_path[0]) < 5.0:
		_path.remove_at(0)
	return _path[0] if not _path.is_empty() else to


## Nothing over it that would stop a shell.
func _sky_over_it() -> bool:
	if not has(&"mortar"):
		return false
	var at := part(&"mortar").global_position + Vector3.UP
	return Phys.ray(self, at, at + Vector3.UP * 16.0, Layers.WORLD).is_empty()


# ---------------------------------------------- it charges


func _wind() -> void:
	var to := _prey if _prey.is_finite() else target_at()
	if t < WIND_UP * 0.8:
		_turn_to(to, TURN * 1.8)
	else:
		_spin_to = 0.0
	# A step back, down on its haunches, the nose of the shield out in front.
	_go = ahead() * (-1.1 if t < 0.55 else 0.0)
	_low_to = 0.45
	if t < WIND_UP:
		return
	_begin(CHARGE)
	_way = ahead()
	_ran = 0.0
	_was_fast = 0.0
	_accel = 26.0
	_low_to = 0.32
	gait.stride = 2.6
	gait.pace = 0.34
	gait.lift = 0.62
	gait.wait = 0.0
	gait.leans = 0.16


func _charge(dt: float) -> void:
	var to := (_prey if _prey.is_finite() else target_at()) - core.global_position
	to.y = 0.0
	# It hardly steers once it runs: who steps aside late enough is out of its way.
	var off := _way.signed_angle_to(to.normalized(), Vector3.UP) if to.length() > 0.1 else 0.0
	if to.length() > 6.0 and absf(off) < 0.9:
		_way = _way.rotated(Vector3.UP, clampf(off, -0.4 * dt, 0.4 * dt))
	_go = _way * RUN
	_turn_to(core.global_position + _way * 10.0, 2.5)
	var fast := _flat().length()
	_ran += fast * dt
	_was_fast = maxf(_was_fast - 8.0 * dt, fast)
	_burst(fast)
	_run_over(fast)
	if t > 0.5 and _was_fast > 6.0 and fast < _was_fast - 4.5:
		_crash()
		return
	var past := absf(off) > 1.4 and _ran > 4.0
	if _ran > 36.0 or t > 4.0 or (t > 0.8 and fast < 2.5) or past:
		_begin(BRAKE)


func _brake() -> void:
	_go = Vector3.ZERO
	_spin_to = 0.0
	_accel = 15.0
	_low_to = 0.4
	_run_over(_flat().length())
	if t > 1.0:
		_prey = Vector3.INF
		vent(2.6)
		_stroll(2.7)


func _flat() -> Vector3:
	return Vector3(core.linear_velocity.x, 0, core.linear_velocity.z)


## Houses do not stop it: what stands before the shield is broken before it gets there.
func _burst(fast: float) -> void:
	if fast < 5.0 or _n % 2 == 0:
		return
	var deep := 0.8 + fast * 0.06
	var low := 0.25 - STAND + _low
	var box := AABB(Vector3(-2.4, low, -3.7 - deep), Vector3(4.8, 2.5 - low, 2.2 + deep))
	var shape := BoxShape3D.new()
	shape.size = box.size
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	var xf := core.global_transform.orthonormalized()
	q.transform = xf * Transform3D(Basis.IDENTITY, box.get_center())
	q.collision_mask = Layers.WORLD
	var house := false
	for r in get_world_3d().direct_space_state.intersect_shape(q, 12):
		if r.collider is BreakBody:
			house = true
			break
	if not house:
		return
	if Wreck.crush(box, xf, 460.0, _way * fast) > 0:
		_own_mess = OWN_MESS
		core.linear_velocity *= 0.97
		_was_fast = minf(_was_fast, fast)
		if _n % 6 == 1:
			var at := core.global_position + _way * 3.6
			Fx.play(&"robot_step", at, 1.6, _way)
			motion.flinch(at, -_way, 0.4)


## What stands before the shield at a run.
func _run_over(fast: float) -> void:
	if fast < 4.0 or _n % 2 == 1:
		return
	for b in _before_it(Vector3(4.4, 4.6, 1.6), Vector3(0, -0.5, -3.1)):
		if b.is_in_group(&"player"):
			# Who is over the top of the shield is not in its way.
			if b.global_position.y < core.global_position.y + 2.2:
				_blow(b, HARM_RUN if fast > 6.5 else HARM_BASH, Hit.SLAM, _way + Vector3.UP * 0.5, 450.0 * (4.0 + fast * 0.9))
		elif Phys.robot_of(b):
			_blow(b, 110.0, Hit.CRUSH, _way + Vector3.UP * 0.2, minf(Phys.mass(b) * 5.0, 40000.0), 0.8)
		elif b is Debris and (b as Debris).kg < 900.0 and not Wreck.is_kept(b):
			Wreck.retire(b)                 # small rubble is dust under it
		elif b is RigidBody3D:
			var kg := Phys.mass(b)
			GadgetKit.shove(b, (_way * (fast * 1.15) + Vector3.UP * 2.5) * clampf(4200.0 / maxf(kg, 1.0), 0.15, 1.0))
			if kg > 300.0:
				_blow(b, 70.0, Hit.CRUSH, _way + Vector3.UP * 0.25, 0.0)      # last: it may not outlive it
	if _own_mess > 0.0:
		# What it breaks out of a ceiling hangs on there, jammed, just where its head goes through.
		for b in _before_it(Vector3(4.6, 2.0, 3.4), Vector3(0, 2.8, -2.4)):
			if b is Debris and (b as Debris).kg < 900.0 and not Wreck.is_kept(b):
				Wreck.retire(b)


## Rubble before the shield goes to both sides, like snow before a plough.
func _plough() -> void:
	if _n % 6 != 0 or _go.length() < 0.5:
		return
	var mid := core.global_position
	var front := ahead()
	var right := core.global_basis.x
	for b in _before_it(Vector3(4.6, 4.6, 1.8), Vector3(0, -0.6, -3.2)):
		if not b is RigidBody3D or b is RobotPart:
			continue
		var kg := Phys.mass(b)
		var v := Phys.velocity_at(b, b.global_position)
		if b is Debris and kg < 500.0 and not Wreck.is_kept(b):
			Wreck.retire(b)
			continue
		if kg > 7000.0 or v.dot(front) > 3.0:
			continue
		var side := signf((b.global_position - mid).dot(right))
		GadgetKit.shove(b, (front * 2.6 + right * side * 3.0 + Vector3.UP * 1.4) * clampf(2500.0 / maxf(kg, 1.0), 0.25, 1.0))


## It breaks what stands in its way, or that breaks its run.
func _on_ran_into(_at: Vector3, _dir: Vector3, through: bool) -> void:
	if through:
		_own_mess = OWN_MESS
	if doing != CHARGE:
		return
	if through:
		_was_fast = _flat().length()
	elif _was_fast > 5.0:
		_crash()


func _crash() -> void:
	var at := core.global_position + _way * 3.4 + Vector3.DOWN * 0.8
	Fx.play(&"crash", at, 2.0, -_way)
	Fx.shake(0.45, at)
	Wreck.hit(at, _way, 260.0, 1.6, Hit.SLAM, self)
	core.linear_velocity = -_way * 2.2
	motion.heave(at, _way, 1.0)
	hull = maxf(hull - 35.0, 1.0)
	_prey = Vector3.INF
	_stroll(1.0)
	stun(2.2)


# ---------------------------------------------- it slams the shield down


func _slam() -> void:
	_go = Vector3.ZERO
	_accel = 12.0
	if t < RAISED:
		_turn_to(target_at(), TURN if t < RAISED * 0.75 else 0.0)
		_low_to = -0.12
		return
	_spin_to = 0.0
	_low_to = 0.5
	if not _done and t > RAISED + 0.1:
		_done = true
		_slam_down()
	if t > RAISED + 1.0:
		_slam_wait = randf_range(6.0, 8.5)
		vent(2.4)
		_stroll(2.5)


func _slam_down() -> void:
	var from := core.global_position + ahead() * 2.9
	var r := Phys.ray(self, from + Vector3.UP, from + Vector3.DOWN * 7.0, Layers.WORLD)
	if r.is_empty():
		return
	var at: Vector3 = r.position
	Fx.play(&"bulwark_slam", at, 1.0, Vector3.UP)
	motion.bump(1.4)
	var had := false
	for b in _before_it(Vector3(4.6, 3.6, 2.6), Vector3(0, -1.6, -3.0)):
		if b.is_in_group(&"player"):
			had = true
			_blow(b, HARM_SLAM, Hit.SLAM, ahead() + Vector3.UP * 1.1, 4200.0)
		elif Phys.robot_of(b):
			_blow(b, 120.0, Hit.CRUSH, Vector3.DOWN + ahead() * 0.3, 0.0, 1.0)
		elif b is RigidBody3D and Phys.mass(b) > 250.0:
			_blow(b, 150.0, Hit.CRUSH, Vector3.DOWN + ahead() * 0.2, 0.0)
	var box := AABB(Vector3(-2.2, -STAND + 0.25, -3.9), Vector3(4.4, 3.0, 2.0))
	Wreck.crush(box, core.global_transform.orthonormalized(), 180.0, ahead() * 5.0)
	var w := LandlordWave.start(self, at, SLAM_FAR, HARM_WAVE, 0.62)
	w._done = had


# ---------------------------------------------- it shoves


func _bash() -> void:
	_accel = 30.0
	if t < DRAWN:
		_turn_to(target_at(), TURN * 1.3)
		_go = Vector3.ZERO
		_low_to = 0.2
		return
	_spin_to = 0.0
	_go = ahead() * (6.0 if t < DRAWN + 0.16 else 0.0)
	if t > DRAWN + 0.05 and t < DRAWN + 0.24:
		for b in _before_it(Vector3(4.6, 4.8, 2.6), Vector3(0, -0.6, -3.4)):
			if b.is_in_group(&"player"):
				_blow(b, HARM_BASH, Hit.SLAM, ahead() + Vector3.UP * 0.35, 450.0 * 13.0)
			elif Phys.robot_of(b):
				_blow(b, 60.0, Hit.SLAM, ahead(), minf(Phys.mass(b) * 5.0, 30000.0), 0.5)
			elif b is RigidBody3D and not _struck.has(b):
				_struck[b] = true
				b.set_meta(&"by", self)
				GadgetKit.shove(b, (ahead() * 12.0 + Vector3.UP * 3.0) * clampf(2600.0 / maxf(Phys.mass(b), 1.0), 0.1, 1.0))
		if not _done:
			_done = true
			Fx.play(&"bulwark_guard", core.global_position + ahead() * 3.4, 1.4, ahead())
			Wreck.crush(AABB(Vector3(-2.2, -2.6, -4.4), Vector3(4.4, 4.8, 2.4)), core.global_transform.orthonormalized(), 160.0, ahead() * 7.0)
	if t > DRAWN + 0.7:
		_stroll(randf_range(1.6, 2.4))


# ---------------------------------------------- it lobs a shell


func _shell() -> void:
	_go = Vector3.ZERO
	_turn_to(target_at(), TURN)
	if not has(&"mortar"):
		_stroll(0.5)
		return
	if not _done and t > AIMED:
		_done = true
		var from := part(&"mortar").global_transform * Vector3(0, 0.05, -0.8)
		var to := target_at()
		if is_instance_valid(target):
			var v := Phys.velocity_at(target, to)
			to += react.spoil(Vector3(v.x, 0, v.z).limit_length(9.0)) * 0.5
		LandlordShell.shoot(self, from, to, 2.3)
		Fx.play(&"bulwark_shell", from, 1.0, Vector3.UP)
		motion.kick(&"mortar", Vector3.DOWN * 0.2 - ahead() * 0.1, core.global_basis.x * 0.25)
		motion.kick(&"core", Vector3.DOWN * 0.08)
	if t > AIMED + 0.7:
		_shell_wait = randf_range(7.0, 10.0)
		_stroll(1.4)


# ------------------------------------------------------------ blows


## Everything in a box before it, in its own space.
func _before_it(box: Vector3, at: Vector3) -> Array[Node3D]:
	var s := BoxShape3D.new()
	s.size = box
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = s
	q.transform = core.global_transform.orthonormalized() * Transform3D(Basis.IDENTITY, at)
	q.collision_mask = Layers.PLAYER | Layers.LOOSE | Layers.ROBOTS
	var out: Array[Node3D] = []
	for r in get_world_3d().direct_space_state.intersect_shape(q, 32):
		var b := r.collider as Node3D
		if b and Phys.robot_of(b) != self and not (b is RobotPart and (b as RobotPart).robot == self) and not out.has(b):
			out.append(b)
	return out


## One blow of this act for each, however many parts of it are there.
func _blow(b: Node3D, points: float, kind: StringName, dir: Vector3, push_: float, stun_ := 0.0) -> void:
	var who := Phys.robot_of(b)
	var key: Node = who if who else b
	if _struck.has(key):
		return
	_struck[key] = true
	Hit.deal(b, Hit.make(kind, points, b.global_position, dir, self, self, push_, stun_))


## A foot of five tonnes comes down.
func _on_step(_f: Gait.Foot, at: Vector3, power: float) -> void:
	Fx.play(&"robot_step", at, clampf(power, 0.6, 1.5), Vector3.UP)
	for b in Phys.around(self, at + Vector3.UP * 0.3, 0.9, Layers.PLAYER | Layers.LOOSE, 8):
		if b.is_in_group(&"player"):
			Hit.deal(b, Hit.make(Hit.SLAM, HARM_STEP, b.global_position, (b.global_position - at).normalized() + Vector3.UP * 0.3, self, self, 2200.0))
		elif b is RigidBody3D and Phys.mass(b) > 300.0 and not (b is RobotPart and (b as RobotPart).robot == self):
			Hit.deal(b, Hit.make(Hit.CRUSH, 60.0, b.global_position, Vector3.DOWN, self, self))


# ------------------------------------------------------------ what throws it out of step


## Its shield is out of the way for so long, toward whoever dragged at it.
func guard_off(from: Vector3, seconds := 2.0) -> void:
	if dead or aside > 0.0 or not has(&"shield"):
		return
	aside = seconds
	var l := core.global_transform.affine_inverse() * from if from.is_finite() else Vector3.ZERO
	aside_way = signf(l.x) if absf(l.x) > 0.4 else (1.0 if randf() > 0.5 else -1.0)
	_tight = seconds + TIGHT
	_tug = 0.0
	if doing != WALK:
		_stroll(seconds)
	var at := part(&"shield").global_position
	Fx.play(&"bulwark_guard", at, 1.6, core.global_basis.x * aside_way)
	motion.flinch(at, core.global_basis.x * aside_way, 1.0)
	open_up(seconds, &"guard")


func _on_opened(why: StringName, seconds: float) -> void:
	if why == &"guard" and aside <= 0.0:
		guard_off(target_at(), seconds)
	elif doing != WALK:
		_stroll(seconds)
	_pause = maxf(_pause, seconds)       # standing open it begins nothing


func _on_stunned(seconds: float) -> void:
	if doing != WALK:
		_stroll(1.0)
	if seconds > 0.8:
		vent(seconds + 0.4)


## It lets off steam: the lids open for so long.
func vent(seconds: float) -> void:
	if venting <= 0.0 and is_instance_valid(part(&"reactor")):
		Fx.play(&"steam", part(&"reactor").global_position, 1.0, core.global_basis.z)
	venting = maxf(venting, seconds)


## Who drags at its shield, and from where. INF: nobody.
func _dragged_from() -> Vector3:
	var s := part(&"shield")
	if s == null or s.loose:
		return Vector3.INF
	var exo := Game.exo
	if is_instance_valid(exo):
		var hook: Variant = exo.get(&"grapple")
		if hook is Object and is_instance_valid(hook) and (hook as Object).has_method(&"holds") and hook.call(&"holds", s):
			return exo.global_position + Vector3.UP
	# The palm pulls at the whole of it: from in front the shield is what the magnet gets hold of.
	if is_instance_valid(exo) and absf(bearing(exo.global_position)) < 1.3:
		for p: RobotPart in _hooks:
			for h: Array in _hooks[p]:
				if h[1] == &"palm":
					return exo.global_position + Vector3.UP
	for h: Array in _hooks.get(s, []):
		if h[1] == &"tether" and is_instance_valid(h[0]) and (h[0] as Object).has_method(&"on_body"):
			for l: Tether.Link in h[0].call(&"on_body", s):
				var other := l.b if l.a and l.a.robot == self else l.a
				if other and other.alive() and other.robot != self:
					return other.pos()
	return Vector3.INF


func _mind_shield(dt: float) -> void:
	aside = maxf(aside - dt, 0.0)
	_tight -= dt
	var from := _dragged_from()
	if not from.is_finite() or aside > 0.0 or is_down():
		_tug = maxf(_tug - dt * 2.0, 0.0)
		return
	motion.strain(from, 0.8)
	if _tight > 0.0:
		return
	_tug += dt
	if _tug > TUGS:
		guard_off(from)


## It ran down the house that falls on it now, or the drum of fuel that goes off under it.
func _its_own_fault(hit: Hit) -> bool:
	return hit.by == self or (_own_mess > 0.0 and not is_instance_valid(hit.by))


func _least_hull(hit: Hit) -> float:
	if _its_own_fault(hit):
		return max_hull * OWN_MOST
	return hull - max_hull * AT_ONCE if hit.amount < 1000.0 else -INF


func _part_hurt(p: RobotPart, hit: Hit) -> float:
	if p.id == &"shield" and not is_open():
		# It stands behind that: nothing rattles it.
		hit.stun = 0.0
		if hit.kind == Hit.REBOUND and hit.amount > 90.0:
			guard_off(hit.at, 1.8)
		elif hit.kind == Hit.PILE:
			_pause = minf(_pause, 0.25)          # who hammers at it gets it in the face
	# What comes down on it is the best there is against it: no plate helps. Not what it brought down
	# on itself, and not on its shield.
	var plate := p.armor
	if hit.kind == Hit.CRUSH and p.id != &"shield":
		p.armor = _crushed_by(hit)
	var lost := super(p, hit)
	p.armor = plate
	if not dead and p.id in LEGS and hit.amount >= HEAVY_BLOW and hit.kind != Hit.CRUSH and not is_down():
		_knees += hit.amount
		if _knees > 200.0:
			_knees = 0.0
			trip(hit.at, hit.dir, 0.8)
	return lost


## How often a thing that falls on it counts. Its own doing hardly does. Light things, its own arm for
## one, and what a heavy blow in an opening throws it against count once; everything else is the city.
func _crushed_by(hit: Hit) -> float:
	if _its_own_fault(hit):
		return 0.4
	var light := hit.via is RigidBody3D and Phys.mass(hit.via) < LIGHT
	return 1.0 if light or _spent > 0.0 else CRUSHED


func trip(at: Vector3, dir: Vector3, power: float) -> void:
	var fast := _flat().length()
	super(at, dir, power)
	if dead or is_down() or (power < 0.3 and fast < 5.0):
		return
	_stroll(1.0)
	Fx.play(&"bulwark_trip", at, 0.8 + power, ahead())
	_falls_to = ahead()
	react.feet.throw_off()


## Off its feet: over its toes when there is a street under it, else it just drops.
func _on_fell() -> void:
	var v := _flat()
	var to := _falls_to
	_falls_to = Vector3.ZERO
	if to == Vector3.ZERO:
		to = v.normalized() if v.length() > 1.0 else ahead()
	if core.global_basis.y.y > 0.6 and core.global_position.y - gait.height() < STAND + 0.7:
		fall.tip(to, v.length())
	vent(3.0)


## Eight tons on their face.
func _on_landed(at: Vector3, speed: float) -> void:
	Fx.thud(at, mass_total, speed, &"robot")
	Fx.play(&"robot_step", at, 2.2, Vector3.UP)
	Fx.shake(0.4, at)
	motion.flinch(at, Vector3.UP, 1.0)
	_struck.clear()
	for o in _before_it(Vector3(3.4, 3.6, 2.0), Vector3(0, 0.8, -0.9 if fall.on_face else 0.9)):
		if o.is_in_group(&"player"):
			_blow(o, HARM_BASH, Hit.SLAM, fall.way + Vector3.UP * 0.4, 4200.0)
		elif Phys.robot_of(o):
			_blow(o, 160.0, Hit.CRUSH, Vector3.DOWN, 0.0, 1.0)
		elif o is RigidBody3D and Phys.mass(o) > 200.0:
			_blow(o, 170.0, Hit.CRUSH, Vector3.DOWN, 0.0)
	hull = maxf(hull - 25.0, 1.0)
	stun(1.6)
	open_up(2.2, &"trip")
	vent(3.2)


## Struck down where it lies it only comes apart, nothing topples any more.
func _die(hit: Hit) -> void:
	var lay := fall.state == BulwarkFall.LIES and not is_hauled and velocity().length() < 2.0
	super(hit)
	if lay and motion.fall:
		motion.fall._go(RobotFall.Phase.LIE)


## The blow that tears a piece off was meant for the whole of it: what is too much for the piece the
## body gets.
func _on_lets_go(p: RobotPart) -> void:
	if p == core or not is_instance_valid(core):
		return
	var over := p.linear_velocity - core.linear_velocity
	p.linear_velocity = core.linear_velocity + over.limit_length(12.0)
	p.angular_velocity = p.angular_velocity.limit_length(9.0)
	if String(p.id).begins_with("upperarm") and has(&"shield"):
		var other := &"upperarm_r" if p.id == &"upperarm_l" else &"upperarm_l"
		if not has(other):
			part(&"shield").break_off.call_deferred(ahead() * 900.0)


# ------------------------------------------------------------ every tick


func _move(dt: float) -> void:
	_n += 1
	_knees = maxf(_knees - 25.0 * dt, 0.0)
	_own_mess = maxf(_own_mess - dt, 0.0)
	venting = maxf(venting - dt, 0.0)
	_mind_shield(dt)
	_mind_its_back(dt)
	_mind_street()
	if is_hauled or is_down():
		if doing != WALK:
			_stroll(0.6)
		fall.move(dt)
		return
	fall.stood()
	core.gravity_scale = 0.0
	if not can_act():
		if doing != WALK:
			_stroll(0.6)
		_go = Vector3.ZERO
		_spin_to = 0.0
		_accel = 14.0
	_low = move_toward(_low, _low_to, dt * (1.2 if _low_to > _low else 1.6))
	var v := core.linear_velocity
	var flat := Vector3(v.x, 0, v.z)
	flat += (_go - flat).limit_length((_accel if _go != Vector3.ZERO else maxf(_accel, 12.0)) * dt)
	var up := clampf((gait.height() + STAND - _low - core.global_position.y) * 8.0, -8.0, 5.0)
	core.linear_velocity = Vector3(flat.x, move_toward(v.y, up, 45.0 * dt), flat.z)
	var w := core.angular_velocity
	var round_ := w.y
	w.y = 0.0
	w = w * exp(-8.0 * dt) + core.global_basis.y.cross(Vector3.UP) * 40.0 * dt
	w.y = move_toward(round_, _spin_to, (14.0 if doing == CHARGE else 3.4) * dt)
	core.angular_velocity = w


## Nobody stays at its back and hammers at the reactor as long as he likes: it hisses, claps the lids
## shut and lets off all its steam at him. Not while it stands open or is out of its wits, that is what
## those moments are for, and not with a cold reactor.
func _mind_its_back(dt: float) -> void:
	_steam_wait -= dt
	_shut -= dt
	if not can_act() or is_open() or is_down() or is_hauled or not has(&"reactor") or float(react.get(&"_cold")) > 0.0:
		_back = 0.0
		_hiss = 0.0
		return
	if _hiss > 0.0:
		_hiss -= dt
		if _hiss <= 0.0:
			_blows_off()
		return
	_back = _back + dt if _is_at_its_back() else maxf(_back - 2.0 * dt, 0.0)
	if _back > AT_ITS_BACK and _steam_wait <= 0.0:
		_back = 0.0
		_hiss = HISS
		Fx.play(&"steam", part(&"reactor").global_position, 0.7, core.global_basis.z)
		hisses.emit()


func _is_at_its_back() -> bool:
	if not is_instance_valid(target) or calm:
		return false
	var l := core.global_transform.affine_inverse() * (target.global_position + Vector3.UP)
	return l.z > 0.3 and l.length() < 5.0 or l.y > 0.8 and Vector2(l.x, l.z).length() < 2.6


func _blows_off() -> void:
	_steam_wait = STEAM_WAIT
	_shut = 2.2
	venting = 0.0
	var at := part(&"reactor").global_position
	var back := core.global_basis.z
	Fx.play(&"steam", at, 3.0, back)
	Fx.play(&"bulwark_guard", at, 1.2, back)
	motion.flinch(at, -back, 0.7)
	for b in Phys.around(self, at + back * 1.5, 4.2, Layers.PLAYER | Layers.LOOSE, 24):
		if b is RobotPart and (b as RobotPart).robot == self:
			continue
		var way: Vector3 = (b.global_position - at) * Vector3(1, 0, 1)
		way = ((way.normalized() if way.length() > 0.3 else back) + back * 0.6 + Vector3.UP * 0.7).normalized()
		if b.is_in_group(&"player"):
			Hit.deal(b, Hit.make(Hit.SLAM, HARM_STEAM, b.global_position + Vector3.UP, way, self, self, 450.0 * 14.0))
		elif Phys.mass(b) < 400.0:
			Phys.push(b, way * Phys.mass(b) * 9.0, b.global_position)


## Its legs stand where they are put and never feel the street. Down there only its body does: with
## its arms and the shield pushing at the street it would throw itself about.
func _mind_street() -> void:
	var feels := not (is_down() or is_hauled)
	if feels == _feels:
		return
	_feels = feels
	for p in parts:
		if p != core and not p.id in LEGS:
			p.collision_mask = TOUCHES if feels else TOUCHES & ~Layers.WORLD


func _pose(dt: float) -> void:
	_pose_back(dt)
	if fall.off():
		fall.pose(dt)
		return
	_pose_shield(dt)
	var to := react.looks_at if react.looks_at.is_finite() else target_at()
	if can_act():
		motion.look(to + Vector3.UP * 1.2, 1.0)
	gait.walk(dt)
	# What it does with its whole body: back before a blow, into it when it falls.
	var bow := 0.0
	match doing:
		WIND: bow = -0.14 * smoothstep(0.0, 0.6, t)
		CHARGE: bow = -0.20
		BRAKE: bow = 0.16 * (1.0 - smoothstep(0.4, 1.0, t))
		SLAM: bow = 0.16 * smoothstep(0.0, 0.6, t) if t < RAISED else -0.24 * (1.0 - smoothstep(0.5, 1.0, t - RAISED))
		BASH: bow = 0.09 if t < DRAWN else -0.13 * (1.0 - smoothstep(0.2, 0.6, t - DRAWN))
		SHELL: bow = 0.07
	motion.carry_turn.x += bow
	if _hum:
		_hum.set(&"level", clampf(0.2 + _flat().length() / RUN * 0.7 + (0.4 if doing in [WIND, SLAM] else 0.0), 0.0, 1.0))


## Where it holds the shield, and the hands that hold it.
func _pose_shield(dt: float) -> void:
	var at := Vector3(0, -0.3 + _low, -2.0)
	var turn := Vector3.ZERO
	var quick := 7.0
	var follows := 1.0
	match doing:
		WIND:
			at = Vector3(0, -0.32 + _low, -1.75)
			turn.x = -0.08
			quick = 6.0
			follows = 0.0
		CHARGE, BRAKE:
			at = Vector3(0, -0.40 + _low, -2.2)
			turn.x = -0.14
			quick = 10.0
			follows = 0.0
		SLAM:
			follows = 0.0
			if t < RAISED:
				at = Vector3(0, 1.35, -1.75)
				turn.x = 0.32
				quick = 6.5
			else:
				at = Vector3(0, -0.56 + _low, -2.15)
				turn.x = -0.10
				quick = 34.0
		BASH:
			follows = 0.4
			if t < DRAWN:
				at = Vector3(0.2, -0.15 + _low, -1.45)
				turn = Vector3(0.05, 0.28, 0)
				quick = 8.0
			else:
				at = Vector3(0, -0.15 + _low, -2.4)
				turn.x = 0.05
				quick = 36.0 if t < DRAWN + 0.3 else 6.0
		SHELL:
			at = Vector3(0.3, -0.34 + _low, -1.9)
	if aside > 0.0:
		at = Vector3(1.95 * aside_way, -0.25, -0.75)
		turn = Vector3(0, -1.25 * aside_way, -0.22 * aside_way)
		quick = 13.0
		follows = 0.0
	var k := 1.0 - exp(-quick * dt)
	_aim = lerpf(_aim, clampf(bearing(target_at()), -0.55, 0.55) * follows, 1.0 - exp(-4.0 * dt))
	_hold_at = _hold_at.lerp(at, k)
	_hold_turn = _hold_turn.lerp(turn, k)
	var swing := Basis(Vector3.UP, _aim)
	hold = Transform3D(swing * Basis.from_euler(_hold_turn), swing * _hold_at)
	var there := has(&"shield")
	if there:
		part(&"shield").goal = core.goal * hold
	for s: float in [-1.0, 1.0]:
		var hand := hold * Vector3(0.75 * s, 0, 0)
		if not there:
			hand = _fist(s)
		elif aside > 0.0 and s != aside_way:
			hand = Vector3(2.0 * s, 1.75, -0.95)       # the other hand has lost it
		_arm(s, hand)


## Without its shield: up in front of its face, and out for a blow.
func _fist(s: float) -> Vector3:
	var hand := Vector3(0.75 * s, 0.35, -1.5)
	match doing:
		BASH:
			if s > 0.0:
				hand = Vector3(1.3, 0.5, -0.3) if t < DRAWN else Vector3(0.3, 0.1, -2.6)
		SLAM:
			hand = Vector3(0.45 * s, 2.6, -1.0) if t < RAISED else Vector3(0.45 * s, -1.0, -1.9)
		CHARGE, WIND:
			hand = Vector3(0.7 * s, 0.2, -1.7)
	return hand


## Two bones from the shoulder to what the hand holds, the elbow out and down.
func _arm(s: float, hand: Vector3) -> void:
	var side := "_l" if s < 0.0 else "_r"
	var up := part(StringName("upperarm" + side))
	if up == null or up.loose:
		return
	var at := up.rest.origin
	var d := hand - at
	var reach := clampf(d.length(), 0.6, UPPER + FORE - 0.02)
	d = d.normalized()
	var c := clampf((UPPER * UPPER + reach * reach - FORE * FORE) / (2.0 * UPPER * reach), -1.0, 1.0)
	# An elbow never jumps to the other side of its arm: it comes round.
	var out := Vector3(s * 0.9, -0.7, 0.45)
	var was: Vector3 = _elbow[s]
	out = ((was - d * was.dot(d)).normalized() * 9.0 + out - d * out.dot(d)).normalized()
	_elbow[s] = out
	var elbow := at + d * UPPER * c + out * UPPER * sqrt(1.0 - c * c)
	up.goal = core.goal * Transform3D(_limb(elbow - at, s), at)
	var fore := part(StringName("forearm" + side))
	if fore and not fore.loose:
		fore.goal = core.goal * Transform3D(_limb(at + d * reach - elbow, s * 2.0), elbow)


## A limb that hangs down its own -Y, its sides to the left and right. Where that is no way to
## tell (it points to the side), it keeps the roll it had.
func _limb(way: Vector3, which: float) -> Basis:
	var y := -way.normalized()
	var was: Vector3 = _side_of.get(which, Vector3.RIGHT)
	var x := ((was - y * was.dot(y)).normalized() * 6.0 + Vector3.RIGHT - y * y.x).normalized()
	_side_of[which] = x
	return Basis(x, y, x.cross(y))


## The lids over the reactor, the mortar, the light.
func _pose_back(dt: float) -> void:
	var open := 1.0 if (venting > 0.0 or stun_left > 0.3) and _shut <= 0.0 or is_down() else 0.0
	_lids = lerpf(_lids, open, 1.0 - exp(-(11.0 if open > _lids else 4.0) * dt))
	for s: float in [-1.0, 1.0]:
		var lid := part(&"lid_l" if s < 0.0 else &"lid_r")
		if lid and not lid.loose:
			lid.goal = core.goal * Transform3D(Basis(Vector3.UP, s * 1.83 * _lids), lid.rest.origin)
	var bare := _lids > 0.35 or not has(&"lid_l") or not has(&"lid_r")
	var r := part(&"reactor")
	if r and r.weak != bare:
		r.weak = bare
	if has(&"mortar"):
		_barrel = lerpf(_barrel, 1.15 if doing == SHELL else 0.35, 1.0 - exp(-7.0 * dt))
		var m := part(&"mortar")
		m.goal = core.goal * Transform3D(Basis(Vector3.RIGHT, _barrel), m.rest.origin)
	var warn := doing in [WIND, SLAM] and not _done or _hiss > 0.0
	glow = (1.6 + 0.9 * sin(_n * 0.43) if warn else 0.75 + 0.15 * sin(_n * 0.08)) + _lids * 0.8
	if _lamp:
		_lamp.visible = _lids > 0.05 or warn
		_lamp.light_energy = (_lids * 2.2 + (1.0 if warn else 0.0)) * glow * 0.6


func _exit_tree() -> void:
	if _hum:
		_hum.call(&"stop")
