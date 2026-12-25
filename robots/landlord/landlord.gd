class_name Landlord
extends Robot
## The boss: a deck on four legs with a tenement on its back, 26 m tall.
##
## The house stands three metres over the deck on four glowing columns, and right under it sits
## the heart. Take the columns away and its own house falls on its heart. That is one way; the
## others are its legs (a taut cable, broken knees), its open heart, and anything heavy.
##
## It walks by putting its feet down: the body follows a path through the streets and every foot
## steps when it is left behind. Its parts are not pushed about by rubble (they are far too
## heavy), but a cable on them pulls the whole robot, as on every robot.

signal support_out(which: int, left: int)
signal acted(what: StringName)
## It lies: the end of the fall.
signal down

enum Do { WALK, STOMP, SLAM, VOLLEY, SHAKE, CALL, KNEEL, STRAIN, KICK }

const STAND := 11.3            ## the deck's middle over the street
const KNELT := 5.4
const DECK := Vector3(11.0, 2.2, 13.0)
const DECK_TOP := 1.1
const BRACE := 8.0              ## seconds it holds the other supports tight after one is gone
## What its blows take from the 100 points of the exo. The big ones are always shown 0.7 s ahead or
## more, and never come twice within PAUSE.
const STEP := 15.0
const STOMP := 38.0
const SLAM := 42.0
const PAUSE := 1.5
const SHAKES := 8.0             ## seconds between two openings from punches alone
const SMALL := 18.0             ## what a big one does that comes too soon after another
const LAMPS := 2.4              ## how bright the lamps under its house are
const GAP := 3.0               ## from the deck to the house
const HOUSE_AT := Vector3(0, 0, 0.6)
const COLUMNS := Vector2(3.3, 3.7)
const FEET := Vector2(5.7, 6.9)
const HULL := 3500.0
const PATIENCE := 5.0          ## seconds it leaves somebody on a roof before it walks through the house

@export var walk_speed := 3.8
@export var turn_speed := 0.26

var legs: Array[LandlordLeg] = []
var supports: Array[LandlordSupport] = []
var heart: RobotPart
var tray: RobotPart
var chimneys: Array[RobotPart] = []
var house: LandlordHouse
var path := LandlordPath.new()

var act := Do.WALK
var _burst := 0.0               ## seconds since the house came down on the heart
var _seats: Array[LandlordSeat] = []
var _lamps: Array[OmniLight3D] = []      ## under its house
var _shine: OmniLight3D        ## what the open heart throws on the deck
var _train: BigTrain
var _rail_t := -99.0           ## when the train last hit it, and what it had left before
var _rail_hull := 0.0
var _ball: RigidBody3D          ## the car it is about to kick
var _next_act := -1            ## what it will do once it stands
var _perch_t := 0.0
var _own_mess := -99.0         ## when it last broke something itself
var act_t := 0.0
## 0 shut, 1 wide open.
var heart_open := 0.0
## The player stands on it, or climbs in its house, for this long.
var aboard_t := 0.0

var _step_no := 0
var _rest := 4.0
var _pair := 0
var _want := Vector3.ZERO      ## speed over the street
var _push := 3.2               ## m/s² it gets to that speed with
var _shove := Vector3.ZERO     ## m/s it stumbles with
var _shove_t := 0.0
var _yaw := 0.0
var _yaw_to := 0.0
var _yaw_v := 0.0
var _lean := Vector2.ZERO      ## pitch, roll: from what it does now
var _bounce := 0.0             ## in the fall: the body on its legs, metres
var _bounce_v := 0.0
var _lean_now := Vector2.ZERO
var _tilt := Vector2.ZERO      ## the house on its columns
var _tilt_v := Vector2.ZERO
var _sink := 0.0               ## how far the house has come down
var _sink_v := 0.0
var _way := PackedVector3Array()
var _way_t := 0.0
var _roam := Vector3.INF
var _leg: LandlordLeg          ## the one that stomps
var _stomp_at := Vector3.ZERO
var _done := 0                 ## what of the act has happened
var _last: Array[Do] = []
var _tripped := -99.0
var _staggered := -99.0
var _street := 0.0             ## the ground its feet stand on
var _clock := 0.0
var _waves: Array = []             ## LandlordWave, those still running or lying there
var _blast_seen := -1
var _falling := -1.0
var _fall_v := 0.0
var _crushed := false
var _fall_lean := Vector2.ZERO
var _under := {}
var _hums: Array[RefCounted] = []
var _told := {}
var _worker: Node             ## who last got a column out
var _big_t := -99.0            ## when a big blow last landed
var _heart_was := false        ## its heart was open a tick ago
var _heart_used := false       ## this opening of it has had its heavy blow
var _shaken_t := -99.0         ## when a round of punches last opened it
var _hobbled := -99.0          ## when a line last held a foot
var _brace := 0.0             ## seconds it still holds the other columns tight
var _petals: Array[Node3D] = []
## How the deck and the house answer to all of it: motion/kinds/landlord.gd.
var weight: LandlordMotion


func _init() -> void:
	super()
	hud_name = "THE LANDLORD"
	max_hull = HULL
	size = 4.0


# --- making it -----------------------------------------------------------------------------


func _build() -> void:
	var look := LandlordLook.new()
	var deck := add_part(&"deck", 40000.0, null, Transform3D.IDENTITY, look.of(&"deck"), look.shapes(&"deck"))
	look.hang(deck, &"deck")
	for i in 4:
		var l := LandlordLeg.new()
		var sx := -1.0 if i % 2 == 0 else 1.0
		var sz := -1.0 if i < 2 else 1.0
		l.name = [&"front_left", &"front_right", &"back_left", &"back_right"][i]
		l.hip = Vector3(4.7 * sx, -0.5, 5.3 * sz)
		l.home = Vector3(FEET.x * sx, 0, FEET.y * sz)
		l.out = Vector3(0.42 * sx, 0.12, 0.9 * sz).normalized()
		l.thigh = add_part(StringName("thigh_%d" % i), 4200.0, deck, Transform3D(Basis.IDENTITY, l.hip), look.of(&"thigh"), look.shapes(&"thigh"))
		l.shin = add_part(StringName("shin_%d" % i), 4200.0, l.thigh, Transform3D(Basis.IDENTITY, Vector3(0, -LandlordLeg.THIGH, 0)), look.of(&"shin"), look.shapes(&"shin"))
		l.foot = add_part(StringName("foot_%d" % i), 3200.0, l.shin, Transform3D(Basis.IDENTITY, Vector3(0, -LandlordLeg.SHIN, 0)), look.of(&"foot"), look.shapes(&"foot"))
		legs.append(l)
	tray = add_part(&"tray", 14000.0, deck, Transform3D(Basis.IDENTITY, HOUSE_AT + Vector3(0, DECK_TOP + GAP, 0)), look.of(&"tray"), look.shapes(&"tray"))
	heart = add_part(&"heart", 2200.0, deck, Transform3D(Basis.IDENTITY, HOUSE_AT + Vector3(0, DECK_TOP, 0)), look.of(&"heart"), look.shapes(&"heart"))
	_petals = look.petals(heart)
	_shine = OmniLight3D.new()
	_shine.position = Vector3(0, 2.0, 0)
	_shine.light_color = Color(0.435, 0.953, 1.0)
	_shine.omni_range = 9.0
	_shine.visible = false
	_shine.distance_fade_enabled = true
	_shine.distance_fade_begin = 60.0
	heart.add_child(_shine)
	# The caged lamps under its house light the deck, where the fight is spent.
	for z: float in [-2.6, 2.6]:
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(0, -0.35, z)
		lamp.light_color = Color(1.0, 0.68, 0.36)
		lamp.light_energy = LAMPS
		lamp.omni_range = 7.5
		lamp.omni_attenuation = 0.8
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 45.0
		tray.add_child(lamp)
		_lamps.append(lamp)
	for i in 4:
		var s := LandlordSupport.new()
		var sx := -1.0 if i % 2 == 0 else 1.0
		var sz := -1.0 if i < 2 else 1.0
		s.way = Vector3(sx * 0.75, 0, sz).normalized()
		var rest := Transform3D(Basis(Vector3.UP, atan2(s.way.x, s.way.z)), HOUSE_AT + Vector3(COLUMNS.x * sx, DECK_TOP, COLUMNS.y * sz))
		add_part(StringName("support_%d" % i), 1400.0, deck, rest, look.of(&"support"), look.shapes(&"support"), s)
		s.weak = true
		s.weak_scale = 0.35
		supports.append(s)
		var seat := LandlordSeat.new()
		seat.transform = rest
		deck.add_child(seat)
		_seats.append(seat)
	for i in 2:
		var c := add_part(StringName("chimney_%d" % i), 900.0, deck, Transform3D(Basis.IDENTITY, Vector3(-4.6 if i == 0 else 4.6, DECK_TOP, 5.95)), look.of(&"chimney"), look.shapes(&"chimney"))
		c.max_hp = 170.0
		c.hp = 170.0
		c.tear_force = 260000.0
		chimneys.append(c)
	for p in parts:
		p.armor = 0.25
		p.breaks = p in chimneys
		p.tear_dist = INF
		# Only other robots push it. Rubble and walls feel it, it does not feel them.
		p.collision_mask = Layers.ROBOTS
		p.touch_min = 2500.0
		p.hold_accel = 5000.0
		p.hold_spin = 4000.0
	# Everything it can bring into the fight later hangs on it from the start, unseen.
	for n: Node3D in LandlordWave.ready_made() + LandlordShell.ready_made() + LandlordMark.ready_made():
		n.name = "Ready"
		n.visible = false
		deck.add_child(n, true)
	house = LandlordHouse.new()
	house.name = "House"
	add_child(house)
	house.put_on(tray)


func _ready() -> void:
	super()
	weight = motion


func _ready_robot() -> void:
	_yaw = global_rotation.y
	_yaw_to = _yaw
	core.global_position = Vector3(global_position.x, STAND, global_position.z)
	core.goal = core.global_transform
	for l in legs:
		var p := core.global_transform * Vector3(l.home.x, 0, l.home.z)
		l.stand(Vector3(p.x, _ground(p), p.z), _yaw)
		l.pose(core.global_transform)
	for p in parts:
		p.goal = core.global_transform if p == core else (p.goal if _is_leg(p) else core.global_transform * _on_deck(p))
		p.snap(p.goal)
	house.placed()
	Wreck.changed.connect(path.changed)
	_hums.append(Fx.loop(&"landlord_loop", core))
	_rest = 5.0


func _is_leg(p: RobotPart) -> bool:
	return legs.any(func(l: LandlordLeg) -> bool: return p == l.thigh or p == l.shin or p == l.foot)


func _on_deck(p: RobotPart) -> Transform3D:
	return p.rest if p.holder == core else _on_deck(p.holder) * p.rest


func _exit_tree() -> void:
	for h in _hums:
		h.stop()


# --- what it knows -------------------------------------------------------------------------


func supports_left() -> int:
	return supports.filter(func(s: LandlordSupport) -> bool: return is_instance_valid(s) and not s.loose).size()


func legs_left() -> int:
	return legs.filter(func(l: LandlordLeg) -> bool: return not l.broken).size()


## Hurt enough to get angry.
func is_wild() -> bool:
	return supports_left() <= 2 or hull < max_hull * 0.55


func is_down() -> bool:
	return act == Do.KNEEL or legs_left() <= 1


func act_name() -> StringName:
	return StringName(String(Do.keys()[act]).to_lower())


## Where someone is, seen from the deck: x and z over the boards, y over them.
func on_deck(who: Node3D) -> Vector3:
	return core.global_transform.affine_inverse() * who.global_position - Vector3(0, DECK_TOP, 0)


func has_aboard(who: Node3D) -> bool:
	if not is_instance_valid(who):
		return false
	var p := on_deck(who)
	if absf(p.x) > 7.0 or absf(p.z) > 8.0 or p.y < -0.6 or p.y > 18.0:
		return false
	# On another roof its house leans over is not on its back.
	var on := Phys.ray(self, who.global_position + Vector3.UP * 0.6, who.global_position + Vector3.DOWN * 4.0, Layers.WORLD | Layers.ROBOTS)
	if on.is_empty():
		return true
	return on.collider is RobotPart and (on.collider as RobotPart).robot == self or on.collider is BreakBody and (on.collider as BreakBody).house == house.live


func weak_points() -> Array[Vector3]:
	var out: Array[Vector3] = []
	if dead:
		return out
	for s in supports:
		if is_instance_valid(s) and not s.loose:
			out.append(s.global_transform * s.center_of_mass)
	if heart_open > 0.5 and not heart.loose:
		out.append(heart.global_transform * heart.center_of_mass)
	return out


func _ground(p: Vector3) -> float:
	var hit := Phys.ray(self, Vector3(p.x, 3.0, p.z), Vector3(p.x, -6.0, p.z), Layers.WORLD)
	return clampf(hit.position.y, -2.0, 1.2) if hit else 0.0


# --- thinking ------------------------------------------------------------------------------


func _brain(dt: float) -> void:
	alert = true
	act_t += dt
	match act:
		Do.WALK: _walk(dt)
		Do.STOMP: _do_stomp()
		Do.SLAM: _do_slam()
		Do.VOLLEY: _do_volley()
		Do.SHAKE: _do_shake()
		Do.CALL: _do_call()
		Do.KNEEL: _do_kneel()
		Do.STRAIN: _do_strain()
		Do.KICK: _do_kick()


func _start(what: Do) -> void:
	act = what
	act_t = 0.0
	_next_act = -1
	_done = 0
	acted.emit(act_name())
	if what != Do.WALK:
		_want = Vector3.ZERO


func _finish(rest: float) -> void:
	_last.append(act)
	if _last.size() > 2:
		_last.pop_front()
	_rest = rest * (0.65 if is_wild() else 1.0)
	_lean = Vector2.ZERO
	_push = 3.2
	weight.poise()
	for l in legs:
		if l.state == LandlordLeg.Is.HELD:
			l.step(Vector3(l.at.x, _ground(l.at), l.at.z), _yaw, 0.5)
	_start(Do.WALK)


func _walk(dt: float) -> void:
	_rest -= dt
	var lame := 4 - legs_left()
	var waits := false                    # beside the line, for the train
	if is_instance_valid(target) and target.get(&"alive") == false:
		# Down. It lets him get up, and comes for him where he is then.
		_next_act = -1
		_rest = maxf(_rest, 2.2)
	if is_down():
		_want = Vector3.ZERO
	elif _mind_train(dt):
		waits = true
		if _want.length() > 0.5:
			_next_act = -1
			return
	elif is_instance_valid(target):
		if _next_act >= 0:
			# It knows what it wants: it stops walking and gets its feet under it first.
			_want = _want.move_toward(Vector3.ZERO, 7.0 * dt)
			# Turning on, it would go on stepping for seconds. Only a slam has to face him.
			if _next_act != Do.SLAM or absf(angle_difference(_yaw, _yaw_to)) < 0.6:
				_yaw_to = _yaw
			_start_next()
			return
		_steer(dt, walk_speed * (1.25 if is_wild() else 1.0) * (1.0 - 0.22 * lame))
	if waits and _next_act >= 0:
		_start_next()
		return
	_next_act = -1
	if _rest > 0.0 or not is_instance_valid(target) or is_down() and not _steady():
		return
	var aboard := has_aboard(target)
	var flat := target.global_position - core.global_position
	flat.y = 0.0
	var far := flat.length()
	var low := target.global_position.y < 5.0
	if aboard:
		if aboard_t > (4.0 if is_wild() else 7.0):
			_next_act = Do.SHAKE
		elif is_wild() and _tenants() < 3 and Do.CALL not in _last and ResourceLoader.exists(Game.ROBOTS[&"crawler"]):
			_next_act = Do.CALL
		return
	var can: Array[Do] = []
	var perched := not low and far < 30.0
	if low and far < 14.0 and not is_down():
		can.append(Do.STOMP)
		can.append(Do.STOMP)
	if low and far > 9.0 and far < 32.0 and legs_left() >= 3 and not is_down():
		can.append(Do.SLAM)
	if far < 95.0 and (far > 16.0 or perched and far > 5.0) and _tubes() > 0:
		can.append(Do.VOLLEY)
	if far > 13.0 and far < 60.0 and target.global_position.y < 12.0 and not is_down() and _to_kick():
		# It likes this best.
		for i in 4:
			can.append(Do.KICK)
	if waits:
		# Only what it can do without a step.
		can = can.filter(func(d: Do) -> bool: return d in [Do.VOLLEY, Do.KICK])
	if can.size() > 1:
		can = can.filter(func(d: Do) -> bool: return _last.is_empty() or d != _last[-1] or d == Do.STOMP)
	if can.is_empty():
		_rest = 0.4
		return
	_next_act = can.pick_random()


func _start_next() -> void:
	if _steady():
		var what := _next_act as Do
		_next_act = -1
		_start(what)


func _steady() -> bool:
	return legs.all(func(l: LandlordLeg) -> bool: return l.state == LandlordLeg.Is.STANDS)


func _tubes() -> int:
	return chimneys.filter(func(c: RobotPart) -> bool: return is_instance_valid(c) and not c.loose).size()


func _tenants() -> int:
	return get_tree().get_nodes_in_group(&"tenants").size()


## Walks after the player, or, with the player on its back, to and fro through the block.
func _steer(dt: float, speed: float) -> void:
	var here := core.global_position
	here.y = 0.0
	var goal := target.global_position
	goal.y = 0.0
	var aboard := has_aboard(target)
	if aboard:
		if not _roam.is_finite() or here.distance_to(_roam) < 14.0:
			_roam = _somewhere(here)
		goal = _roam
	else:
		_roam = Vector3.INF
	var far := here.distance_to(goal)
	# Somebody up on a roof: it waits a moment, then comes through the house to fetch them.
	var perched := not aboard and target.global_position.y > 7.0 and far < 32.0
	_perch_t = minf(_perch_t + dt, 14.0) if perched else maxf(_perch_t - dt * 3.0, 0.0)
	if perched and _perch_t > PATIENCE:
		if _perch_t >= 14.0:
			_perch_t = 0.0
		if far > 3.0:
			var through := (goal - here).normalized()
			_yaw_to = atan2(-through.x, -through.z)
			_want = _want.move_toward(through * speed * 0.7, 2.2 * dt)
		else:
			_want = _want.move_toward(Vector3.ZERO, 2.5 * dt)
		return
	if not aboard and far < 11.0:
		_want = _want.move_toward(Vector3.ZERO, 2.5 * dt)
		return
	_way_t -= dt
	if _way_t <= 0.0:
		_way_t = 1.3
		_way = path.way(here, goal)
	# Look a little ahead on the way, so it cuts no corners but does not zigzag either.
	var to := goal
	var i := 0
	while i < _way.size() - 1 and here.distance_to(_way[i]) < 9.0:
		i += 1
	if i > 0:
		_way = _way.slice(i)
	if not _way.is_empty() and far > 10.0:
		to = _way[0]
	var dir := (to - here)
	dir.y = 0.0
	if dir.length() < 0.5:
		return
	dir = dir.normalized()
	_yaw_to = atan2(-dir.x, -dir.z)
	# It has four sides alike: it can go sideways, but likes to go the way it looks.
	var ahead := maxf(-(Basis(Vector3.UP, _yaw).z).dot(dir), 0.0)
	_want = _want.move_toward(dir * speed * (0.45 + 0.55 * ahead), 2.2 * dt)


func _the_train() -> BigTrain:
	if not is_instance_valid(_train):
		_train = get_tree().get_first_node_in_group(&"train") as BigTrain
	return _train


## It has lived here for years and knows the train: it gets off the line in time and waits. Tied
## down, stunned or on its knees it can't, and that is a fine way to beat it. True while it does.
func _mind_train(dt: float) -> bool:
	const CLEAR := 13.5
	if _the_train() == null:
		return false
	if _train.broken or _train.line == null or not _train.running and _train.wait > 9.0:
		return false
	var here := core.global_position
	var s := _train.line.get_closest_offset(here)
	var eta := (s - _train.at) / _train.speed if _train.running else _train.wait + s / _train.speed
	if eta > 9.0 or _train.running and _train.at > s + 115.0:
		return false
	var off := here - _train.place(s)
	off.y = 0.0
	if off.length() > CLEAR + 3.5:
		return false
	var away := off.normalized() if off.length() > 0.5 else _train.heading(s).cross(Vector3.UP)
	if off.length() < CLEAR:
		_want = _want.move_toward(away * walk_speed * 1.5, 5.0 * dt)
	else:
		_want = _want.move_toward(Vector3.ZERO, 5.0 * dt)
	return true


func _somewhere(from: Vector3) -> Vector3:
	var best := from
	var best_far := 0.0
	for i in 12:
		var p := Vector3(randf_range(-80, 80), 0, randf_range(-80, 80))
		if path.ready and not path.is_open(p):
			continue
		var d := p.distance_to(from)
		if d > best_far and d < 75.0:
			best_far = d
			best = p
	return best


# --- what it does --------------------------------------------------------------------------


## One foot goes up over the player, waits a breath, and comes down.
func _do_stomp() -> void:
	const UP := 0.85
	const WAIT := 0.3
	if _done == 0:
		_leg = null
		var near := INF
		for l in legs:
			var d := Vector2(l.at.x - target.global_position.x, l.at.z - target.global_position.z).length()
			if not l.broken and d < near:
				near = d
				_leg = l
		if _leg == null:
			_finish(1.0)
			return
		_done = 1
		Hud.mark(_leg.foot, &"danger")
		Fx.play(&"landlord_call", _leg.foot.global_position, 0.5)
	var reach := core.global_transform * Vector3(_leg.home.x, 0, _leg.home.z)
	if act_t < UP:
		# Follows, but no farther than the leg can reach.
		var p := target.global_position + _speed_of(target) * 0.25 - reach
		p.y = 0.0
		p = p.limit_length(4.6)
		_stomp_at = Vector3(reach.x + p.x, 0.0, reach.z + p.z)
		_stomp_at.y = _ground(_stomp_at)
		_leg.hold(_stomp_at + Vector3.UP * 5.0, 14.0)
		# It takes its weight over to the other three.
		_lean = -LandlordMotion.toward(_leg.home) * 0.075
		weight.poise(0.8, 0.6, 0.25)
		_want = core.global_basis * -Vector3(_leg.home.x, 0, _leg.home.z).normalized() * (1.1 if act_t < 0.55 else 0.0)
	elif act_t < UP + WAIT:
		_want = Vector3.ZERO
	else:
		if _leg.at.y > _stomp_at.y + 0.02:
			_leg.hold(_stomp_at, 46.0, true)
			# And throws all of it after that foot.
			_push = 14.0
			_want = core.global_basis * Vector3(_leg.home.x, 0, _leg.home.z).normalized() * 2.6
			_lean = LandlordMotion.toward(_leg.home) * 0.05
			weight.poise(1.5, 0.6)
		elif _done < 3:
			_done = 3
			Hud.unmark(_leg.foot)
			_leg.stand(_stomp_at, _yaw)
			_land(_leg, 2.2)
			_ring(_stomp_at, 12.0, 16.0, 0.9)
			_lean = Vector2.ZERO
			_want = Vector3.ZERO
			weight.poise(0.7)
		elif act_t > UP + WAIT + 0.7:
			_finish(2.2)


## A car within reach of a front foot, or null. Sets the leg that gets there.
func _to_kick() -> RigidBody3D:
	var best: RigidBody3D = null
	var near := 6.0
	var way := (target.global_position - core.global_position).slide(Vector3.UP).normalized()
	for b in Phys.around(self, Vector3(core.global_position.x, 1.0, core.global_position.z), 13.0, Layers.LOOSE, 48):
		var car := b as RigidBody3D
		if car == null or car.freeze or not car.is_in_group(&"car") or car.mass > 7000.0 or car.linear_velocity.length() > 3.0:
			continue
		for l: LandlordLeg in legs:
			if l.broken or (l.home.z > 0.0) == ((core.global_basis.inverse() * way).z < 0.0):
				continue                  # with a leg on the side the player is on
			var hip := core.global_transform * Vector3(l.home.x, 0, l.home.z)
			var d := (car.global_position - hip).slide(Vector3.UP).length()
			if d < near:
				near = d
				best = car
				_leg = l
	return best


## Football. A foot swings back over a parked car and boots it down the street. It comes down short
## and slides, so there is time to jump it, eat it with the plate or catch it.
func _do_kick() -> void:
	const BACK := 0.95
	if _done == 0:
		_ball = _to_kick()
		if _ball == null:
			_finish(0.5)
			return
		_done = 1
		Hud.mark(_ball, &"danger")
		Fx.play(&"landlord_call", _leg.foot.global_position, 0.7)
		for p: RobotPart in [_leg.foot, _leg.shin]:
			p.add_collision_exception_with(_ball)
	if _done < 3 and (not is_instance_valid(_ball) or not _ball.is_inside_tree()):
		_finish(1.0)
		return
	if _done < 3:
		_stomp_at = _ball.global_position
	var way := (target.global_position - _stomp_at).slide(Vector3.UP).normalized()
	if act_t < BACK:
		_leg.hold(Vector3(_stomp_at.x, _ground(_stomp_at) + 1.6, _stomp_at.z) - way * 4.2 + Vector3.UP * 1.6 * sin(minf(act_t / BACK, 1.0) * PI), 13.0)
		_lean = Vector2(0.05, 0.0)
	elif _done == 1:
		var to := Vector3(_stomp_at.x, _ground(_stomp_at) + 0.5, _stomp_at.z)
		_leg.hold(to + way * 1.0, 38.0)
		if (to - _leg.at).dot(way) < 2.0:
			_done = 3
			_boot(way)
			_lean = Vector2(-0.07, 0.0)
	elif act_t < BACK + 0.5:
		_leg.hold(_stomp_at + way * 2.6 + Vector3.UP * 3.0, 24.0)
	else:
		_finish(2.2)


func _boot(way: Vector3) -> void:
	const FAST := 19.0
	Hud.unmark(_ball)
	var g := 12.0
	var to := target.global_position + _speed_of(target).slide(Vector3.UP).limit_length(9.0) * 0.6 - way * 3.5
	var go := to - _ball.global_position
	var time := maxf(go.slide(Vector3.UP).length() / FAST, 0.45)
	var v := go / time + Vector3.UP * 0.5 * g * time
	_ball.set_meta(&"by", self)
	Phys.push(_ball, (v - _ball.linear_velocity) * _ball.mass, _ball.global_position)
	_ball.angular_velocity += way.cross(Vector3.UP) * -1.6 + Vector3.UP * randf_range(-1.2, 1.2)
	Fx.play(&"landlord_step", _leg.at, 2.0)
	Fx.hit(_ball.global_position - way, -way, 3.0, &"metal")
	var car := _ball
	var bones: Array[RobotPart] = [_leg.foot, _leg.shin]
	await get_tree().create_timer(0.9, false).timeout
	for p: Variant in bones:
		if is_instance_valid(p) and is_instance_valid(car):
			p.remove_collision_exception_with(car)


## Ducks, rears up on its hind legs, hangs there and falls on its front feet with all it weighs:
## a wave runs out through the street.
func _do_slam() -> void:
	const DUCK := 0.32
	const UP := 1.05
	const FALL := 0.33            # seconds from the top to the street
	var front := [legs[0], legs[1]]
	if _done == 0:
		_done = 1
		Fx.play(&"landlord_call", center(), 1.0)
		_yaw_to = atan2(core.global_position.x - target.global_position.x, core.global_position.z - target.global_position.z)
	var ahead := -(Basis(Vector3.UP, _yaw).z)
	if act_t < DUCK:
		_lean = Vector2(-0.06, 0.0)
		weight.poise(1.5, 0.7, -1.1)
	elif act_t < UP:
		_lean = Vector2(0.27, 0.0)
		weight.poise(0.9, 0.72, -0.2)
		_push = 5.0
		_want = -ahead * (1.6 if act_t < 0.8 else 0.0)
		for l: LandlordLeg in front:
			var p := core.global_transform * Vector3(l.home.x, 0, l.home.z)
			l.hold(Vector3(p.x, _ground(p) + 5.6, p.z), 12.0)
	elif _done == 1:
		weight.plunge(5.6)
		_push = 30.0
		_want = ahead * 5.0
		var t := act_t - UP
		var down := true
		for l: LandlordLeg in front:
			var g := _ground(l.at)
			var to := Vector3(l.at.x, g, l.at.z) + ahead * (l.at.y - g) * 0.22
			l.hold(to, 6.0 + 11.2 / (FALL * FALL) * t, true)
			down = down and l.at.y < g + 0.05
		if down:
			_done = 2
			_lean = Vector2.ZERO
			_want = Vector3.ZERO
			weight.poise(0.62, 0.40)
			for l: LandlordLeg in front:
				l.stand(l.at, _yaw)
				_land(l, 2.6)
			var mid: Vector3 = (front[0].at + front[1].at) * 0.5
			Fx.play(&"landlord_slam", mid, 3.0)
			_ring(mid, 36.0, SLAM, 1.5)
	elif act_t > UP + 1.5:
		_finish(3.0)


## The chimneys throw kegs of bricks. While they do, the heart is open.
func _do_volley() -> void:
	var n := (6 if is_wild() else 4) * _tubes() / 2
	const WARN := 1.0
	const GAP_T := 0.42
	if _done == 0:
		_done = 1
		Fx.play(&"landlord_call", center(), 0.8)
	if act_t > WARN + (_done - 1) * GAP_T and _done <= n:
		var tubes := chimneys.filter(func(c: Variant) -> bool: return is_instance_valid(c) and not c.loose)
		if tubes.is_empty() or not is_instance_valid(target):
			_finish(2.0)
			return
		var tube: RobotPart = tubes[_done % tubes.size()]
		var from := tube.global_transform * Vector3(0, LandlordLook.CHIMNEY + 0.8, 0)
		var time := 2.5 + randf() * 0.4
		var spread := Vector3(randf_range(-4, 4), 0, randf_range(-4, 4)) * (0.3 if _done % 3 == 1 else 1.3)
		var to := target.global_position + _speed_of(target).limit_length(12.0) * Vector3(1, 0, 1) * time * 0.45 + spread
		LandlordShell.shoot(self, from, to, time, house.live.storeys if house.live else ([] as Array[BreakBody]))
		Fx.play(&"landlord_mortar", from, 1.0, Vector3.UP)
		tube.push(Vector3.DOWN * 5000.0)
		weight.recoil(tube)
		_done += 1
	elif _done > n and act_t > WARN + n * GAP_T + 1.6:
		# From afar it mostly comes closer.
		_finish(6.5 if is_instance_valid(target) and target.global_position.distance_to(core.global_position) > 55.0 else 2.5)


## Somebody on its back: it calls, then throws itself from side to side.
func _do_shake() -> void:
	const WARN := 1.3
	const LONG := 2.6
	if _done == 0:
		_done = 1
		Fx.play(&"landlord_call", center(), 1.5)
		if not _told.has(&"shake"):
			_told[&"shake"] = true
			Hud.say("It will shake you off. Hook it.", 3.0)
	if act_t < WARN:
		_lean = Vector2(0, 0.035 * sin(act_t * 24.0))
		weight.poise(3.0, 0.5, -0.5)
		return
	var t := act_t - WARN
	weight.poise(1.5, 0.55, -0.3)
	if t < LONG:
		var side := 1.0 if fmod(t, 0.9) < 0.45 else -1.0
		_lean = Vector2(0.035 * -side, 0.15 * side)
		if int(t / 0.45) + 2 > _done:
			_done = int(t / 0.45) + 2
			Fx.play(&"landlord_tilt", center(), 1.0)
			_throw_off(side)
	else:
		aboard_t = 0.0
		_finish(3.0)


## Whoever is not on a cable loses their feet.
func _throw_off(side: float) -> void:
	if not is_instance_valid(target) or not has_aboard(target):
		return
	if target.get(&"busy_l") == &"grapple" or not target.has_method(&"kick"):
		return
	var way := core.global_basis.x * side
	target.call(&"kick", way * 6.5 + Vector3.UP * 5.0)


## Its door opens and tenants come out.
func _do_call() -> void:
	if _done == 0:
		_done = 1
		Fx.play(&"landlord_call", center(), 1.2)
	elif _done < 3 and act_t > 0.6 * _done + 0.4:
		_done += 1
		var c := Game.spawn(&"crawler", core.global_transform * Vector3(1.6 if _done == 2 else -1.6, DECK_TOP + 0.6, -5.6))
		c.add_to_group(&"tenants")
	elif act_t > 2.4:
		_finish(3.0)


## On its knees: everything is within reach.
func _do_kneel() -> void:
	if act_t > 7.5 and legs_left() > 1:
		Fx.play(&"landlord_call", center(), 1.0)
		weight.rise()
		_finish(2.0)


## One column left, and it can't carry the house alone.
func _do_strain() -> void:
	_lean = Vector2(0, 0.02 * sin(act_t * 21.0))
	weight.poise(3.0, 0.5, -0.6)
	if int(act_t / 0.8) > _done:
		_done += 1
		Fx.play(&"landlord_support", tray.global_position, 1.0 + _done * 0.3)
	if act_t > 8.0:
		for s in supports:
			if is_instance_valid(s) and not s.loose:
				s.slid = 1.0


## What pulls at a column works that column out and does no more: whoever stands on the deck and
## walks away with the hook in one would else drag the whole robot along, and himself with it,
## faster with every step.
func _feel(dt: float) -> void:
	for s in supports:
		if is_instance_valid(s):
			s.knock = Vector3.ZERO
	super(dt)


func _speed_of(n: Node3D) -> Vector3:
	return n.get(&"velocity") if n is CharacterBody3D else Phys.velocity_at(n, n.global_position)


# --- moving --------------------------------------------------------------------------------


func _move(dt: float) -> void:
	_clock += dt
	path.look(get_world_3d())
	if is_instance_valid(target) and has_aboard(target):
		aboard_t += dt
	else:
		aboard_t = maxf(aboard_t - dt * 2.0, 0.0)
	var still := stun_left > 0.0
	if still:
		_want = Vector3.ZERO
	_step_legs(dt)
	_smash()
	if (Engine.get_physics_frames() % 10) == 0:
		_mind_hobble()

	# Its legs carry the deck, and it is as heavy as it looks.
	var up := 0.0
	var n := 0
	for l in legs:
		if l.state == LandlordLeg.Is.STANDS:
			up += l.at.y
			n += 1
	if n > 0:
		_street = lerpf(_street, up / n, 1.0 - exp(-dt * 4.0))
	if is_down():
		weight.buckle(Vector3.INF)
	weight.ride(dt)
	var want := _want
	var push := _push
	if _shove_t > 0.0:
		_shove_t -= dt
		want = _shove
		push = 9.0
	var vy := clampf((_street + weight.high - core.global_position.y) * 9.0 + weight.high_v, -16.0, 9.0)
	var v := core.linear_velocity
	var flat := Vector3(v.x, 0, v.z)
	flat += (want - flat).limit_length(push * dt)
	core.linear_velocity = Vector3(flat.x, move_toward(v.y, vy, 90.0 * dt), flat.z)

	# It is slow to start turning, and slow to stop.
	var turn := 0.0
	if not still and act in [Do.WALK, Do.SLAM]:
		turn = clampf(wrapf(_yaw_to - _yaw, -PI, PI) * 1.4, -turn_speed, turn_speed)
	_yaw_v = move_toward(_yaw_v, turn, 0.4 * dt)
	_yaw += _yaw_v * dt
	var b := Basis(Vector3.UP, _yaw)
	_turn_to(b * Basis(Vector3.RIGHT, weight.tip.x) * Basis(Vector3.BACK, weight.tip.y), dt, b * Vector3(weight.tip_v.x, _yaw_v, weight.tip_v.y), 40.0)
	_mind_heart(dt)


func _turn_to(b: Basis, dt: float, along := Vector3.ZERO, sharp := 9.0) -> void:
	var q := (b.get_rotation_quaternion() * core.global_basis.get_rotation_quaternion().inverse()).normalized()
	if q.w < 0.0:
		q = -q
	var angle := 2.0 * acos(clampf(q.w, -1.0, 1.0))
	var w := Vector3.ZERO
	if angle > 0.0003:
		w = Vector3(q.x, q.y, q.z).normalized() * angle * 6.0
	core.angular_velocity += (w + along - core.angular_velocity).limit_length(sharp * dt)


## Two feet at a time, crosswise, whenever the body has gone too far from them.
func _step_legs(dt: float) -> void:
	for l in legs:
		_spare(l)
		if l.tick(dt):
			_land(l, 1.0)
	if act in [Do.STOMP, Do.SLAM, Do.KICK] or not _steady():
		return
	var time := 0.95 if not is_wild() else 0.78
	var worst := [0.0, 0.0]
	var to: Array[Vector3] = []
	var ahead := Vector3(core.linear_velocity.x, 0, core.linear_velocity.z)
	for i in 4:
		var l := legs[i]
		var spread := 1.35 if is_down() else 1.0
		var home := Vector3(core.global_position.x, 0, core.global_position.z) + Basis(Vector3.UP, _yaw) * (l.home * spread)
		var p := home + (ahead * (time * 1.5)).limit_length(3.8)
		p.y = _ground(p)
		to.append(p)
		var pair := 0 if i in [0, 3] else 1
		worst[pair] = maxf(worst[pair], Vector2(l.at.x - home.x, l.at.z - home.z).length())
	var need := 1.6 if ahead.length() > 0.6 else 0.7
	if _next_act >= 0:
		need = 2.8        # it stands well enough for what it is about to do
	var pair := _pair
	if worst[pair] < need:
		pair = 1 - pair
	if worst[pair] < need:
		return
	_pair = 1 - pair
	var wait := 0.0
	for i in ([0, 3] if pair == 0 else [1, 2]):
		legs[i].step(to[i], _yaw, time, wait)
		wait += 0.13
	Fx.play(&"robot_servo_big", core.global_position, 0.6)


## A foot comes down.
func _land(l: LandlordLeg, power: float) -> void:
	_step_no += 1
	weight.trod(l, power)
	Fx.play(&"landlord_step", l.at, power)
	if power <= 1.0:
		LandlordMark.leave(Game.home(), l.at, 4.6, 6.0)
	var box := Transform3D(Basis(Vector3.UP, l.yaw), l.at + Vector3.UP * 1.0)
	_crush(Vector3(3.0, 2.6, 3.4), box, 500.0 * power, Vector3.DOWN * 12.0)
	# Loose things that were not flattened are thrown out sideways.
	for b in Phys.around(self, l.at + Vector3.UP * 0.6, 2.6, Layers.LOOSE, 24):
		var away := b.global_position - l.at
		away.y = 0.0
		Phys.push(b, (away.normalized() * 7.0 + Vector3.UP * 3.0) * minf(Phys.mass(b), 9000.0), b.global_position)
	if is_instance_valid(target) and power <= 1.0:
		var d := target.global_position - l.at
		d.y = 0.0
		if d.length() < 5.0 and target.global_position.y < l.at.y + 1.0:
			_hurt(target, 3.0, l.at, d.normalized() + Vector3.UP * 0.6, 2200.0)


## Nobody is pushed through the street: whoever is under a foot is hurt and thrown clear.
func _spare(l: LandlordLeg) -> void:
	if not is_instance_valid(target) or not target is PhysicsBody3D:
		return
	var d := target.global_position - l.at
	var is_under := absf(d.x) < 2.3 and absf(d.z) < 2.3 and d.y < 0.4 and d.y > -7.0
	if l.falling() and is_under and l.at.y - target.global_position.y < 3.4:
		if not _under.has(l):
			_under[l] = 0.6
			for p: RobotPart in [l.foot, l.shin]:
				p.add_collision_exception_with(target)
			d.y = 0.0
			var way := d.normalized() if d.length() > 0.3 else (l.at - core.global_position).slide(Vector3.UP).normalized()
			# A step is no attack: it hurts, but only what was aimed hurts badly.
			_hurt(target, blow(STOMP) if act == Do.STOMP and l == _leg else STEP, l.at, way + Vector3.UP * 0.35, 6500.0)
	elif _under.has(l):
		_under[l] -= get_physics_process_delta_time()
		if _under[l] <= 0.0 and not is_under:
			_under.erase(l)
			for p: RobotPart in [l.foot, l.shin]:
				p.remove_collision_exception_with(target)


## A big blow lands now: what it may take. Two of them at once would be no fight but an accident.
func blow(points: float) -> float:
	if _clock - _big_t < PAUSE:
		return minf(points, SMALL)
	_big_t = _clock
	return points


func _hurt(who: Node3D, points: float, at: Vector3, dir: Vector3, push_ns: float) -> void:
	Hit.deal(who, Hit.make(Hit.SLAM, points, at, dir, self, self, push_ns))


## What a foot or the deck goes through.
func _crush(box: Vector3, xf: Transform3D, points: float, v: Vector3) -> int:
	var n := Wreck.crush(AABB(-box * 0.5, box), xf, points, v, house.live)
	if n > 0:
		_own_mess = _clock
	return n


## Legs and deck break what they walk into. A few boxes, one after the other.
func _smash() -> void:
	var turn := Engine.get_physics_frames() % 24
	if turn % 4 != 0:
		return
	var i := turn / 4
	if i < 4:
		var l := legs[i]
		if l.v.length() > 0.5:
			_crush(Vector3(1.6, LandlordLeg.SHIN * 0.8, 1.6), l.shin.global_transform.translated_local(Vector3(0, -LandlordLeg.SHIN * 0.5, 0)), 260.0, l.v)
	elif i == 4 and core.linear_velocity.length() > 0.5:
		if _crush(DECK, core.global_transform, 260.0, core.linear_velocity) > 0:
			house.jolt(0.2)
	elif i == 5 and core.linear_velocity.length() > 0.5 and not tray.loose:
		# Its house goes through other houses, and loses its panes to them.
		var up := tray.global_transform.translated_local(Vector3.UP * (LandlordHouse.BASE + LandlordHouse.TALL * 0.5))
		if _crush(Vector3(8.4, LandlordHouse.TALL, 9.4), up, 260.0, core.linear_velocity) > 0:
			house.jolt(0.5)


# --- the wave through the street -----------------------------------------------------------


func _ring(at: Vector3, far: float, points: float, power: float) -> void:
	_waves = _waves.filter(func(w: Variant) -> bool: return is_instance_valid(w))
	_waves.append(LandlordWave.start(self, at, far, points, power))


# --- the heart and the house ---------------------------------------------------------------


func _mind_heart(dt: float) -> void:
	_brace = maxf(_brace - dt, 0.0)
	var open := dead or is_down() or _brace > 1.0 or act in [Do.VOLLEY, Do.STRAIN] or supports_left() <= 2 or stun_left > 0.6
	heart_open = move_toward(heart_open, 1.0 if open else 0.0, dt * 2.2)
	heart.weak = heart_open > 0.5
	if not heart.weak:
		_heart_used = false
	elif not _heart_was and not is_open_already():
		_say_open(&"heart", 2.0)
	_heart_was = heart.weak
	for i in _petals.size():
		_petals[i].rotation.x = 1.25 * smoothstep(0.0, 1.0, heart_open)
	var beat := pow(maxf(sin(_clock * TAU * (1.6 if is_wild() else 0.9)), 0.0), 6.0)
	# In steps: every step is sent to every part of it.
	glow = 0.75 + snappedf(0.65 * beat, 0.05)
	if is_open():
		# Out of step: every weak spot of it blinks, wherever he stands.
		glow = 1.55 if fmod(_clock, 0.24) < 0.14 else 0.9
	_shine.visible = heart_open > 0.05
	_shine.light_energy = heart_open * (1.4 + 2.2 * beat)


## The lamps under its house: they stutter when the house is hit, and go out with it.
func _mind_lamps() -> void:
	var on := not tray.loose and not _crushed
	var dim := 0.25 if on and house._flicker > 0.0 and randf() < 0.4 else 1.0
	for l in _lamps:
		l.visible = on
		l.light_energy = LAMPS * dim


func _pose(dt: float) -> void:
	_mind_lamps()
	for l in legs:
		l.pose(core.goal)
	var left := 0
	var lost := Vector2.ZERO
	for i in 4:
		var s := supports[i]
		_seats[i].show_slid(s.slid if is_instance_valid(s) and not s.loose else 1.0, dt)
		if not is_instance_valid(s) or s.loose:
			lost += Vector2(-1.0 if i % 2 == 0 else 1.0, -1.0 if i < 2 else 1.0)
			continue
		left += 1
		s.grip = 0.2 if _brace > 0.0 else 1.0
		s.work(dt, core.goal.basis)
		# A column on its way out carries less.
		lost += Vector2(-1.0 if i % 2 == 0 else 1.0, -1.0 if i < 2 else 1.0) * 0.25 * s.slid
		var out := s.way * LandlordSupport.TRAVEL * clampf(s.slid, 0.0, 1.0)
		s.goal = core.goal * s.rest.translated(out).rotated_local(Vector3.RIGHT, 0.0)
	if not dead:
		for s: LandlordSupport in supports.duplicate():
			if is_instance_valid(s) and not s.loose and s.slid >= 1.0:
				_lose_support(s)
				if dead:
					return
	if tray.loose:
		return
	# The house leans to the corners that are gone, slowly, and creaks past its place.
	var lean: Vector2 = lost * [0.0, 0.085, 0.085, 0.13, 0.13][4 - left]
	_tilt_v += ((lean - _tilt) * 7.0 - _tilt_v * 2.2) * dt
	_tilt += _tilt_v * dt
	var b := Basis(Vector3.RIGHT, _tilt.y + weight.sway.x) * Basis(Vector3.BACK, -_tilt.x + weight.sway.y)
	# It tips over the columns that stand, so the high side does not rise.
	var down := absf(_tilt.x) * COLUMNS.x * 0.6 + absf(_tilt.y) * COLUMNS.y * 0.6
	var place := tray.rest
	place.basis = b
	place.origin.y -= down + _sink
	tray.goal = core.goal * place


func _lose_support(s: LandlordSupport) -> void:
	var who := s.by if is_instance_valid(s.by) else (_worker if is_instance_valid(_worker) else null)
	_worker = who
	var way := core.global_basis * s.way
	Fx.play(&"landlord_support_off", s.global_transform * s.center_of_mass, 2.0, way)
	s.set_meta(&"by", who)
	s.break_off((way + Vector3.UP * 0.25) * s.mass * (3.0 if s.pull.length() > 18000.0 else 8.0))
	hull -= max_hull * 0.1
	# A glint, not a white robot.
	_flash = 0.25
	_stumble(way, 1.3)
	var left := supports_left()
	support_out.emit(supports.find(s), left)
	house.corner_out(supports.find(s))
	Game.hitstop(0.07)
	Fx.play(&"landlord_tilt", tray.global_position, 2.0)
	if hull <= 0.0 or left == 0:
		var h := Hit.make(Hit.CRUSH, 9999.0, heart.global_position, Vector3.DOWN, who, tray)
		set_meta(&"way", &"supports")
		die(h)
		return
	if left == 1:
		_finish(0.0)
		_start(Do.STRAIN)
		Hud.say("Its house is coming down. Get off.", 4.0)
	else:
		# It clamps down on the others, and has to open its heart for that.
		_brace = BRACE
		if not _told.has(&"brace"):
			_told[&"brace"] = true
			Hud.say("It braces the others. Its heart is open.", 3.5)
		if act != Do.KNEEL:
			stun(1.6)


## Knocked off its balance: the deck lurches that way, and its feet have to catch it.
func _stumble(way: Vector3, power: float) -> void:
	way = way.slide(Vector3.UP).normalized()
	weight.lurch(way, power)
	if is_down() or act not in [Do.WALK, Do.STRAIN]:
		return
	_shove = way * 2.6 * power
	_shove_t = 0.38
	if not _steady():
		# In the middle of a stride: what is in the air comes down where it falls.
		for l in legs:
			var p := l.lands() + way * 1.7 * power
			l.thrown(Vector3(p.x, _ground(p), p.z))
		return
	var side := legs.filter(func(l: LandlordLeg) -> bool: return not l.broken)
	side.sort_custom(func(a: LandlordLeg, b: LandlordLeg) -> bool:
		return (core.global_basis * a.home).dot(way) > (core.global_basis * b.home).dot(way))
	for i in mini(side.size(), 2):
		var p: Vector3 = side[i].at + way * (1.9 - 0.5 * i) * power
		side[i].step(Vector3(p.x, _ground(p), p.z), _yaw, 0.42, 0.06 + 0.5 * i)


# --- what is done to it --------------------------------------------------------------------


func _part_hurt(part_hit: RobotPart, hit: Hit) -> float:
	if dead or hit.by == self or hit.via == self:
		return 0.0
	# One blast reaches many parts: the hull pays once.
	var again := false
	if hit.radius > 0.0:
		var id := hash([Engine.get_physics_frames(), hit.kind, hit.by.get_instance_id() if is_instance_valid(hit.by) else 0])
		again = id == _blast_seen
		_blast_seen = id
	if hit.kind == Hit.CRUSH and not hit.by_player():
		# What it brings down on itself is its own rubble and does little. A house that the player
		# drops on it is another thing.
		# A support of its own that lies about on its deck is no more than that.
		var rubble := hit.via as Debris
		# So does what it steps on by itself: a car under its foot is a car under its foot.
		var trod := (part_hit.name.begins_with("foot") or part_hit.name.begins_with("shin")) and hit.via is RigidBody3D and (hit.via as RigidBody3D).mass < 6000.0
		if (rubble and rubble.house == house.live) or (hit.via is RobotPart and hit.via in parts) or _clock - _own_mess < 4.0 or trod:
			hit.amount *= 0.12
	# One train takes half of it at most, however its wagons and what was on them pile up.
	var train := _the_train()
	if train and _clock - _rail_t > 25.0 and hit.via is BigBody and (train.wagons.has(hit.via) or train.wrecks.has(hit.via)):
		_rail_t = _clock
		_rail_hull = hull
	if _clock - _rail_t < 15.0 and hit.kind != Hit.SHOCK and not hit.by_player() and hull < _rail_hull - max_hull * 0.4:
		return 0.0
	var heavy := hit.kind in [Hit.CRUSH, Hit.BLAST, Hit.REBOUND]
	if heavy and hit.amount < 6.0:
		return 0.0
	part_hit.armor = 0.0 if again else (0.55 if heavy else 0.25)
	if part_hit is LandlordSupport:
		part_hit.weak_scale = 0.0 if again else 0.35
		# In step it holds them fast: a blow in an opening is worth three of the others.
		var punch := hit.kind == Hit.PILE and hit.via == hit.by
		var full := hit.heavy or hit.amount >= HEAVY_BLOW
		var well := 1.0 if not punch else (0.2 if not full else (1.5 if is_open() else 0.5))
		(part_hit as LandlordSupport).knocked(hit.amount * well, hit.by)
	elif part_hit == heart:
		if heart_open > 0.5:
			part_hit.weak_scale = 0.0 if again else 1.8
		else:
			part_hit.armor = 0.05
	else:
		if hit.kind == Hit.SPIKE and part_hit in [core, tray]:
			# The plates are as thick as a house: a spike anywhere is work, a spike in the right place wins.
			hit.amount *= 0.5
		for l in legs:
			if part_hit == l.shin or part_hit == l.thigh:
				_hurt_knee(l, hit)
				if dead:
					return 0.0
	var lost := super(part_hit, hit)
	if not dead and heavy and hit.amount > 150.0:
		if _clock - _staggered > 7.0:
			_stumble(hit.dir, clampf(hit.amount / 260.0, 0.6, 1.2))
		stun(1.4)
		if hit.via is LandlordShell and hit.by_player():
			open_up(2.2, &"shell")
	return lost


# --- openings (docs/INTERFACES.md): one heavy blow for each ---------------------------------


## It is out of step as long as its heart is open, on top of what opens every robot.
func is_open() -> bool:
	return is_open_already() or (not dead and heart != null and heart.weak and not _heart_used)


func is_open_already() -> bool:
	return super.is_open()


## It is big: whoever caught its slam on the plate has a street to cross first.
func open_up(seconds: float, why: StringName) -> void:
	if why == &"stagger":
		# A round of well timed punches shakes a house on legs now and then, not every time.
		if _clock - _shaken_t < SHAKES or _clock - _staggered < 3.0:
			return
		_shaken_t = _clock
	if why == &"guard" and not dead:
		seconds = 2.5
		_stumble(core.global_basis.z, 0.7)
	super(seconds, why)


func _use_opening() -> void:
	super()
	_heart_used = heart.weak


## A foot came to the end of a cable: it has to look down, and stands open.
func hobbled(l: LandlordLeg) -> void:
	if dead or act == Do.KNEEL or _clock - _hobbled < 9.0:
		return
	_hobbled = _clock
	_stumble(l.v, 0.6)
	open_up(2.2, &"tied")


func _hurt_knee(l: LandlordLeg, hit: Hit) -> void:
	if l.broken:
		return
	var near := l.knee_at().distance_to(hit.at) < 2.6
	l.hp -= hit.amount * (1.0 if near else 0.45)
	l.shin.set_scorch(clampf(1.0 - l.hp / 420.0, 0.0, 1.0))
	if l.hp <= 0.0:
		_break_knee(l, hit)


func _break_knee(l: LandlordLeg, hit: Hit) -> void:
	l.broken = true
	hit.broke = true
	hull -= max_hull * 0.09
	Fx.play(&"robot_part_off", l.knee_at(), 3.0)
	_hums.append(Fx.loop(&"robot_burn", l.shin))
	if hull <= 0.0:
		die(hit)
	elif legs_left() <= 2:
		kneel()
	else:
		stun(2.0)


func _shaken(part_hit: RobotPart, at: Vector3, power: float, dt: float) -> void:
	if part_hit is LandlordSupport:
		var s := part_hit as LandlordSupport
		s.knocked(power * dt * 200.0, Game.exo)
		return
	for l in legs:
		if part_hit == l.shin or part_hit == l.thigh:
			var h := Hit.make(Hit.SHAKE, power * dt * 110.0, at, Vector3.DOWN, Game.exo)
			_hurt_knee(l, h)
			return
	if part_hit == heart and heart_open > 0.5:
		hull -= power * dt * 110.0
		if hull <= 0.0:
			die(Hit.make(Hit.SHAKE, 1.0, at, Vector3.DOWN, Game.exo))
		return
	super(part_hit, at, power, dt)


## Small knocks do not stop something this big, and nobody can keep it stunned.
func stun(seconds: float) -> void:
	if seconds < 1.2 or act == Do.KNEEL or _clock - _staggered < 7.0:
		return
	_staggered = _clock
	if act not in [Do.WALK, Do.STRAIN]:
		_drop_marks()
		_finish(1.5)
	Fx.play(&"landlord_stagger", center(), 1.0)
	super(minf(seconds, 3.0))


## Keeps it quiet for a finishing move: no cooldown, whatever it was doing.
func hold_still(seconds: float) -> void:
	if dead:
		return
	if act not in [Do.WALK, Do.STRAIN, Do.KNEEL]:
		_drop_marks()
		_finish(1.5)
	stun_left = maxf(stun_left, seconds)


## Its heart may be torn out by hand: open, nearly done for, and somebody can stand at it.
func can_finish(who: Node3D) -> bool:
	return not dead and heart_open > 0.5 and not heart.loose and hull < max_hull * 0.15 and (is_down() or has_aboard(who))


## A taut cable across its legs, or round two of them.
func trip(at: Vector3, _dir: Vector3, power: float) -> void:
	if dead or act == Do.KNEEL or _clock - _tripped < 14.0:
		return
	if power < 0.35:
		stun(1.5)
		return
	kneel(at)


## `at` is where it was caught: that knee gives first.
func kneel(at := Vector3.INF) -> void:
	if dead or act == Do.KNEEL:
		return
	_tripped = _clock
	stun_left = 0.0
	_drop_marks()
	if act == Do.STRAIN:
		return
	_finish(0.0)
	_start(Do.KNEEL)
	weight.buckle(at)
	Fx.play(&"landlord_stagger", center(), 2.0)
	if not _told.has(&"kneel"):
		_told[&"kneel"] = true
		Hud.say("It is down. Its heart is open.", 3.5)


func _drop_marks() -> void:
	if is_instance_valid(_ball):
		Hud.unmark(_ball)
	if _leg and is_instance_valid(_leg.foot):
		Hud.unmark(_leg.foot)


## The grapple flies the exo to it; nobody swings it.
func hauled(_on: bool) -> void:
	pass


## A tether from one leg to another: it falls over its own feet as soon as it steps too far.
func _mind_hobble() -> void:
	if act == Do.KNEEL or _clock - _tripped < 14.0:
		return
	var belt := get_tree().get_first_node_in_group(&"gadget_belt")
	var tether: Variant = belt.get(&"tether") if belt else null
	if not tether is Node or not (tether as Node).get(&"links") is Array:
		return
	for link: Variant in tether.links:
		var a := _leg_of(link.a.body)
		var b := _leg_of(link.b.body)
		if a and b and a != b and link.cable.taut and maxf(a.v.length(), b.v.length()) > 2.0:
			trip(link.a.pos(), Vector3.DOWN, 1.0)
			return
		var one := a if a else b
		if one and a != b and (a == null or b == null) and link.cable.taut and one.v.length() > 2.0:
			hobbled(one)


func _leg_of(b: Variant) -> LandlordLeg:
	for l in legs:
		if is_same(b, l.thigh) or is_same(b, l.shin) or is_same(b, l.foot):
			return l
	return null


## A torn column is as solid to the Landlord as any other thing, once it is clear of its place.
func _lost(p: RobotPart) -> void:
	super(p)
	if p is LandlordSupport and not dead:
		await get_tree().create_timer(0.7, false).timeout
		if is_instance_valid(p):
			for q: Variant in parts:
				if is_instance_valid(q) and q != p:
					p.remove_collision_exception_with(q)
					q.remove_collision_exception_with(p)


# --- the end -------------------------------------------------------------------------------


func _die(hit: Hit) -> void:
	for p in parts:
		p.set_meta(&"stay", true)         # it goes on moving them as it falls, and there is only one
	_drop_marks()
	_falling = 0.0
	_want = Vector3.ZERO
	stun_left = 0.0
	_fall_v = 0.0
	_lean_now = weight.tip
	var from := hit.at if hit else core.global_position + core.global_basis.x
	var d := core.global_transform.affine_inverse() * from
	_fall_lean = Vector2(0.10 * signf(d.z + 0.01), 0.13 * -signf(d.x + 0.01))
	for l in legs:
		if l.state != LandlordLeg.Is.STANDS:
			l.stand(Vector3(l.at.x, _ground(l.at), l.at.z), l.yaw)
	for w: Variant in _waves:
		if is_instance_valid(w):
			w.stop()
	_waves.clear()


## First its house comes down on the heart, then the legs give, then it lies in the street.
func _physics_process(dt: float) -> void:
	if not dead or _falling < 0.0:
		super(dt)
		return
	_falling += dt
	_clock += dt
	for p in parts:
		if not p.loose:
			p.measure(dt)
	# The house drops the height of its columns.
	if _sink < GAP - 0.45:
		_sink_v += 13.0 * dt
		_sink = minf(_sink + _sink_v * dt, GAP - 0.45)
		if _sink > 0.6:
			for s in supports:
				if is_instance_valid(s) and not s.loose:
					s.break_off(core.global_basis * s.way * s.mass * 7.0)
		if _sink >= GAP - 0.45:
			_crushed = true
			Fx.play(&"landlord_fall", heart.global_position, 2.0)
			Fx.play(&"collapse", tray.global_position, 4.0)
			_bounce_v -= 2.5
			house.jolt(1.0)
	var y := core.global_position.y
	var low := DECK.y * 0.5 + 0.35 + legs[0].at.y
	_bounce_v += (-_bounce * 60.0 - _bounce_v * 5.5) * dt
	_bounce += _bounce_v * dt
	if _crushed:
		_fall_v = minf(_fall_v + 9.0 * dt, 24.0)
		_lean_now = _lean_now.lerp(_fall_lean, 1.0 - exp(-dt * 1.6))
		# The feet slide out from under it.
		for l in legs:
			l.at += (core.global_basis * Vector3(l.out.x * 1.6, 0, l.out.z)).slide(Vector3.UP).normalized() * minf(_fall_v, 6.0) * 0.62 * dt
	else:
		_lean_now.y = 0.02 * sin(_clock * 40.0)
	core.linear_velocity = core.linear_velocity.move_toward(Vector3(0, -_fall_v + _bounce_v * 0.5, 0), 40.0 * dt)
	_turn_to(Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, _lean_now.x) * Basis(Vector3.BACK, _lean_now.y), dt)
	# The heart bursts under the house: one flash through every gap, then it dies down.
	_shine.visible = true
	if _crushed:
		_burst += dt
		_shine.omni_range = 26.0
		_shine.light_energy = 16.0 * exp(-_burst * 3.5) + (0.8 if randf() < 0.4 else 0.0)
	else:
		_shine.light_energy = 3.0 + 1.5 * sin(_clock * 38.0)
	glow = maxf(1.6 - _falling * 0.9, 0.0) * (0.6 + 0.4 * sin(_clock * 45.0))
	if _crushed and y + core.linear_velocity.y * dt <= low + 1.2:
		_lie_down()
		return
	var next := _core_next(dt)
	for p in parts:
		p.goal = next if p == core else p.holder.goal * p.rest
	_pose(dt)
	weight.dangle(dt)
	for p in parts.duplicate():
		if not p.loose:
			p.follow(dt)
	global_transform = Transform3D(core.global_basis.orthonormalized(), core.global_position)
	for p in parts:
		p.set_glow(glow)


func _lie_down() -> void:
	_falling = -1.0
	var at := core.global_position
	Fx.play(&"landlord_fall", at, 4.0)
	Fx.play(&"collapse", Vector3(at.x, 0.3, at.z), 8.0)
	# The whole street feels it; it hurts nobody.
	LandlordWave.start(self, Vector3(at.x, _ground(at), at.z), 48.0, 0.0, 2.2)
	_crush(Vector3(14, 4, 16), Transform3D(core.global_basis, at), 600.0, Vector3.DOWN * 12.0)
	# To the side it was hit from less, and never square on.
	var lean := core.global_basis * Vector3(-signf(_fall_lean.y), 0, 0.5 * signf(_fall_lean.x)).normalized()
	house.let_go(core.linear_velocity, lean)
	for h in _hums:
		h.stop()
	if is_instance_valid(Game.exo):
		var d := Game.exo.global_position - at
		d.y = 0.0
		if d.length() < 16.0 and Game.exo.has_method(&"kick"):
			Game.exo.call(&"kick", d.normalized() * 9.0 + Vector3.UP * 6.0)
	for p in parts.duplicate():
		if not is_instance_valid(p) or p.loose:
			continue
		var away: Vector3 = p.global_position - at
		away.y = 0.0
		p.break_off((away.normalized() * 2.0 + Vector3.DOWN) * p.mass)
		p.linear_velocity.y = maxf(p.linear_velocity.y, -6.0)
		Wreck.keep(p, true)
	down.emit()
	_settle()


## Parts that lie inside a wall or the street when they come loose are pushed out of it hard.
## For the first seconds nothing of this weight goes fast.
func _settle() -> void:
	for i in 100:
		await get_tree().physics_frame
		if not is_inside_tree():
			return
		for p: Variant in parts:
			if is_instance_valid(p):
				p.linear_velocity = p.linear_velocity.limit_length(9.0)
				p.angular_velocity = p.angular_velocity.limit_length(1.6)
