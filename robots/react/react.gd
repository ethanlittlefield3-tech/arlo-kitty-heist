class_name RobotReact
extends RobotFeel
## What a robot does about what is done to it. Every robot carries one: `robot.react`.
##
## It notices the cable, the fork, the spike, the puck; it looks at it, fights it, and gets rid of
## it or does not. That costs it time, and that time is what the player's gadgets buy. It goes
## through what it can break, is buried by what it can not carry, and digs itself out.
##
## What differs from kind to kind is in `kinds/`: numbers, and what only that kind does. How a
## reaction looks is the motion kit's business (`robot.motion`), when it is there.

## It has seen what holds it: cable, fork, spike, puck, rubble. Also fire.
signal noticed(what: StringName)
## One pull, shove or swat with all it has: where, which way, 0 to 1 how hard.
signal heaved(what: StringName, at: Vector3, dir: Vector3, power: float)
## What held it is gone, whoever did it.
signal got_free(what: StringName)
## It ran into something that stands. `through`: it broke.
signal ran_into(at: Vector3, dir: Vector3, through: bool)
## It has thrown a piece of the city at that place.
signal threw(body: RigidBody3D, at: Vector3)
## The player came running, thrusting or falling into it that fast (m/s).
signal run_down(at: Vector3, speed: float, stomp: bool)

# ------------------------------------------------------------ numbers of its kind

## Goes on the ground. False: it flies.
var walks := true
## m/s, for what counts as running into something, and for how fast it drags things along.
var top_speed := 6.0
## Seconds it lets a cable be before it fights it.
var patience := 0.8
## Pulls it needs to tear one cable off.
var heaves := 3
var heave_every := 0.8
## How strong it is: the speed (m/s) one heave would give its own weight.
var heave_speed := 5.0
## It walks on with this many times its own weight on its back. More pins it down.
var carries := 0.5
## Points it hits what stands in its way with, at top speed. 0: it never breaks anything.
var smash := 150.0
## Radians to each side of straight ahead in which it can lay hands on its own body. 0: no hands.
var arms := 1.7
## rad/s it whirls round with after something on its back.
var whirl := 3.4
## Closer than this (m) the player matters more than any cable.
var temper := 6.0
## Heaviest thing (kg) it can lift and throw. 0: it throws nothing.
var lifts := 0.0
## It throws when the player is farther than this (m), or this much too high for it.
var throw_from := 14.0
var too_high := 5.0
## Seconds between two throws.
var throw_every := 9.0
## Goes down when the floor goes or something heavy hits it. False: nothing throws it over.
var falls := true
## A blow that changes its speed by this much (m/s) takes it off its feet.
var tips_at := 5.0
## How slowly it gets up again: 1 is a second or two.
var gets_up := 1.0
## It limps below this share of its hull. 0: never.
var limps_at := 0.35
## On tracks or wheels: it drives to `go_to` by itself, and nothing here pushes or turns it there.
var drives := false

# ------------------------------------------------------------ how it is doing

## Too busy with something to think of anything else: `Robot._brain` waits.
var busy := false
## With what: "" is nothing.
var with: StringName = &""
## 0 to 1, how fast it can go just now.
var pace := 1.0
## How badly it aims just now, in radians. `spoil(dir)` does it.
var aim_off := 0.0
## What it looks at instead of its target. INF: nothing.
var looks_at := Vector3.INF
## kg lying on it, as far as it knows.
var load_kg := 0.0
## Where it wanted to go in the last tick (m/s).
var wants := Vector3.ZERO
## Where a reaction sends it: to water, to something it throws. INF: nowhere, it goes where it wants.
var go_to := Vector3.INF

## What it picks up and throws.
var throws: RobotThrow
## Whether it stands, falls, lies or gets up.
var feet: RobotFeet

const ORDER: Array[StringName] = [&"rubble", &"cable", &"fork", &"puck", &"spike", &"palm"]

## What leaves it open for one heavy blow (`Robot.open_up`): for how long, and the word for it.
const BARE := {
	&"cable": [1.7, &"tied"], &"rubble": [1.8, &"down"], &"fork": [1.4, &"jam"], &"spike": [1.4, &"jam"], &"puck": [1.4, &"jam"],
	&"fire": [1.3, &"blind"], &"water": [1.4, &"jam"], &"stomp": [1.4, &"trip"], &"check": [1.2, &"trip"], &"fright": [1.5, &"blind"],
}
## Seconds from one of these openings to the next.
const SHUT_FOR := 4.0

var _since := {}               # what holds it -> seconds
var _beat := 0.0               # seconds into the heave under way
var _spin := 0.0               # rad/s it turns with, after something on its back
var _lean := Vector3.ZERO      # the way it leans, before a heave
var _size := 0.0
var _hit_at := -1.0            # when it last ran into something
var _pressed := 0.0            # seconds against something that does not break
var _v0 := Vector3.ZERO        # its speed before it thought
var _w0 := Vector3.ZERO
var _throw_wait := 0.0
var _water := Vector3.INF      # where it runs to when it burns
var _smoke: RefCounted
var _clings := 0.0             # kg that a puck on it has gathered
var _checked := -9.0           # when the player last ran into it
var _bared := -9.0             # when it last stood open because of what is here
var _phase := float(get_instance_id() % 628) * 0.01   # not all of them limp in step


## The one for this robot: its kind's own, or the plain one.
static func of(r: Robot) -> RobotReact:
	var script := r.get_script() as Script
	var called := String(script.get_global_name()).to_snake_case() if script else ""
	var path := "res://robots/react/kinds/%s.gd" % called
	var out: RobotReact = (load(path) as GDScript).new() if called != "" and ResourceLoader.exists(path) else RobotReact.new()
	out.robot = r
	out.name = &"React"
	return out


func _ready() -> void:
	super()
	_size = _half.length()
	throws = RobotThrow.new(robot, self)
	feet = RobotFeet.new(robot, self)
	_throw_wait = throw_every * randf_range(0.3, 0.8)
	robot.opened.connect(_opened)


## A cable that pulls tight opens it by itself (`Tether`): that is the opening for this one.
func _opened(why: StringName, _seconds: float) -> void:
	if why == &"tied":
		_bared = _t


## Its highest place, in its core's space.
func top() -> float:
	return _mid.y + _half.y


# ------------------------------------------------------------ to fill in by a kind

## Something new holds it. Called once for each: cable, fork, spike, puck, rubble, and fire.
func _notice(_what: StringName) -> void:
	pass


func _caught_fire() -> void:
	_bare(&"fire")
	noticed.emit(&"fire")
	_notice(&"fire")


## What only this kind does about it, every tick. True: it takes care of it, the plain way waits.
func _own_way(_what: StringName, _seconds: float, _dt: float) -> bool:
	return false


## Every tick, whatever holds it: more of its own.
func _more(_dt: float) -> void:
	pass


## What it does while it burns. True: it has no time for anything else.
func _flee_fire(_dt: float) -> bool:
	return walks and _run_for_water()


## The player comes down on that part, or runs into it, and it gives way under him: a push, no blow.
func _gives_way(_part: RobotPart) -> bool:
	return false


## He came down on that part and stays on it. False: he is thrown up again.
func _carries_him(_part: RobotPart) -> bool:
	return false


## Calls something that only this robot can do, if it can.
func _call(what: StringName, args: Array = []) -> void:
	if robot.has_method(what):
		robot.callv(what, args)


# ------------------------------------------------------------ for the robots

## The way it really aims: right on it, or off when something rattles or drags it.
func spoil(dir: Vector3) -> Vector3:
	if aim_off <= 0.001:
		return dir
	var side := dir.cross(Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT).normalized()
	return dir.rotated(side, sin(_t * 7.3 + _n) * aim_off * 0.6).rotated(Vector3.UP, sin(_t * 5.1 + _n * 2.0) * aim_off)


## Called by the robot each tick, before it thinks.
func tick(dt: float) -> void:
	_feel(dt)
	if robot.dead:
		return
	_v0 = robot.core.linear_velocity
	_w0 = robot.core.angular_velocity
	var was := with
	busy = false
	with = &""
	pace = 1.0
	_spin = 0.0
	_lean = Vector3.ZERO
	looks_at = _look if _look_left > 0.0 else Vector3.INF
	aim_off = maxf(aim_off - dt * 0.6, 0.0)
	if fire > 0.0:
		aim_off = maxf(aim_off, 0.22)
	if walks:
		if _n % 12 == 0:
			_weigh_load()
		if load_kg > robot.mass_total * carries * 0.5:
			pace = 0.5
		# Coming through a wall is work.
		if _t - _hit_at < 0.4:
			pace = minf(pace, 0.55)
		if falls:
			feet.tick(dt)
	_ache()
	var held := _held_by()
	for what: StringName in _since.keys():
		if not held.has(what):
			_since.erase(what)
			got_free.emit(what)
	for what in held:
		if not _since.has(what):
			_since[what] = 0.0
			noticed.emit(what)
			_notice(what)
		_since[what] += dt
	_more(dt)
	go_to = Vector3.INF
	# Out cold, or swinging on the grapple: nothing it can do.
	if robot.stun_left > 0.0 or robot.is_hauled or robot.flung or feet.off():
		busy = feet.off()
		_beat = 0.0
		if throws.busy():
			throws.drop()
		throws.tick(dt)
		return
	for what in ORDER:
		if not held.has(what):
			continue
		if _own_way(what, _since[what], dt) or _deal_with(what, _since[what], dt):
			with = what
			break
	if with == &"" and fire > 0.8 and _flee_fire(dt):
		with = &"fire"
	if with == &"" and lifts > 0.0:
		_think_of_throwing(dt)
	elif throws.busy():
		throws.drop()
	busy = with != &""
	if with != was:
		_beat = 0.0
	elif busy and with in ORDER and (_beat > 0.0 or _spin != 0.0):
		_bare(with)
	if looks_at.is_finite():
		_motion(&"look", [looks_at, 1.0])
	if walks and smash > 0.0 and not robot.flung and _n % 2 == 0:
		_mind_the_wall()


## Called right after the robot has set how it wants to move.
func drive(dt: float) -> void:
	_steer(dt)
	feet.after()


func _steer(dt: float) -> void:
	var core := robot.core
	# What it just did to its own speed says where it wants to go, also when something stops it.
	wants = core.linear_velocity + (core.linear_velocity - _v0) * 8.0
	if robot.flung or robot.is_hauled:
		return
	if walks and pace < 1.0:
		var flat := Vector3(core.linear_velocity.x, 0, core.linear_velocity.z)
		var most := maxf(top_speed * pace, Vector3(_v0.x, 0, _v0.z).length() - 14.0 * dt)
		if flat.length() > most:
			core.linear_velocity -= flat.normalized() * (flat.length() - most)
	if go_to.is_finite() and not drives:
		var to := go_to - robot.center()
		to.y = 0.0
		var goal := to.normalized() * top_speed * 0.8 * clampf(to.length() / 4.0, 0.3, 1.0)
		# In place of what the robot just did to its speed: it brakes when it can not act.
		var flat := Vector3(_v0.x, 0, _v0.z)
		flat += (goal - flat).limit_length(20.0 * dt)
		core.linear_velocity = Vector3(flat.x, core.linear_velocity.y, flat.z)
	if _spin != 0.0 and not drives:
		core.angular_velocity.y = move_toward(_w0.y, _spin, 14.0 * dt)
	if _lean != Vector3.ZERO:
		core.angular_velocity += Vector3.UP.cross(_lean) * 5.0 * dt


# ------------------------------------------------------------ what holds it

func _held_by() -> Dictionary:
	var out := {}
	if load_kg > robot.mass_total * carries:
		out[&"rubble"] = true
	for p: RobotPart in robot._hooks:
		for h: Array in robot._hooks[p]:
			match h[1]:
				&"tether": out[&"cable"] = true
				&"resonator": out[&"fork"] = true
				&"puck": out[&"puck"] = true
				&"palm": out[&"palm"] = true
	if _puck_on_it():
		out[&"puck"] = true
	if not _spikes().is_empty():
		out[&"spike"] = true
	return out


## The plain ways to deal with each. True while that keeps it from everything else.
func _deal_with(what: StringName, seconds: float, dt: float) -> bool:
	match what:
		&"rubble": return _dig_out(dt)
		&"cable": return _fight_cable(seconds, dt)
		&"fork": return _swat(what, _fork_at(), seconds, 1.1, dt, _drop_fork)
		&"spike": return _swat(what, _spike_at(), seconds, 5.0, dt, _pull_spike)
		&"puck": return _wear_puck(seconds, dt) if _puck_on_it() else _brace(dt)
		&"palm": return _lean_from_palm(dt)
	return false


## Can it lay hands on that place on its own body?
func in_reach(at: Vector3) -> bool:
	var l := robot.core.global_transform.affine_inverse() * at - _mid
	return arms > 0.0 and absf(atan2(l.x, -l.z)) < arms


## The player stands so close that he comes first.
func _player_first() -> bool:
	return is_instance_valid(robot.target) and robot.target.global_position.distance_to(robot.center()) < temper + _size


func _belt() -> GadgetBelt:
	return get_tree().get_first_node_in_group(&"gadget_belt") as GadgetBelt


## The two halves of a heave: it gathers itself, then goes. True in the tick it goes.
func _gather(dt: float, every: float, lean: Vector3) -> bool:
	var before := _beat
	_beat += dt
	if _beat < every:
		if _beat > every * 0.35:
			_lean = lean * clampf((_beat / every - 0.35) * 2.0, 0.0, 1.0)
		return false
	_beat -= every
	return before < every


## Busy with its own body it cannot guard itself: one heavy blow goes through now. That is what every
## gadget is good for, also where it does no harm by itself. Not all the time: each such opening is
## followed by a few seconds in which it only heaves.
func _bare(what: StringName) -> void:
	if not BARE.has(what) or _t - _bared < SHUT_FOR:
		return
	_bared = _t
	robot.open_up(BARE[what][0], BARE[what][1])


func _motion(call: StringName, args: Array) -> void:
	var m: Variant = robot.get(&"motion")
	if m is Object and is_instance_valid(m) and (m as Object).has_method(call):
		(m as Object).callv(call, args)


# ------------------------------------------------------------ a cable

func _fight_cable(seconds: float, dt: float) -> bool:
	var l := _worst_cable()
	if l == null:
		return false
	var mine := l.a if l.a.robot == robot else l.b
	var other := l.b if mine == l.a else l.a
	if not mine.alive() or not other.alive():
		return false
	var at := mine.pos()
	var d := other.pos() - at
	var gap := maxf(d.length(), 0.01)
	var toward := d / gap
	looks_at = at.lerp(other.pos(), 0.3)
	_motion(&"strain", [other.pos(), clampf(l.cable.tension / 80000.0, 0.2, 1.0)])
	if walks:
		pace = 0.45 if other.is_fixed() or other.mass() > robot.mass_total * 0.7 else 0.75
	aim_off = maxf(aim_off, 0.12)
	# What stands right before it comes first: it hits out, then goes on pulling.
	if seconds < patience or (_player_first() and fmod(seconds, 4.0) < 2.0):
		return false
	pace = 0.15
	if _gather(dt, heave_every, -toward):
		_heave(l, mine, other, toward, gap)
	return true


func _worst_cable() -> Tether.Link:
	var belt := _belt()
	if belt == null or belt.tether == null:
		return null
	var best: Tether.Link = null
	var most := -1.0
	for l in belt.tether.links:
		if l.a and l.b and (l.a.robot == robot) != (l.b.robot == robot) and l.cable.tension > most:
			most = l.cable.tension
			best = l
	return best


## It throws its whole weight against the cable. What hangs on the other end comes flying at it,
## or is shoved off when it is already on top of it; a wall gets a jerk that can tear a piece out.
func _heave(l: Tether.Link, mine: Grip, other: Grip, toward: Vector3, gap: float) -> void:
	var j := robot.mass_total * heave_speed
	var at := mine.pos()
	Fx.play(&"tether_link", at, 1.6, toward)
	heaved.emit(&"cable", at, -toward, 1.0)
	var kg := other.mass()
	if other.is_fixed():
		robot.core.push(-toward * j * 0.5, at)
		var h := Hit.make(Hit.TEAR, clampf(j / 250.0, 20.0, 120.0), other.pos(), -toward, robot)
		h.shape = other.shape
		Hit.deal(other.body, h)
	elif gap < _size + 2.0:
		var off := (toward + Vector3.UP * 0.35).normalized()
		GadgetKit.shove(other.body, off * minf(j / kg, 15.0))
	else:
		GadgetKit.shove(other.body, (-toward + Vector3.UP * 0.12).normalized() * minf(j / kg, 15.0))
		robot.core.push(toward * j * 0.25, at)
	if other.is_robot() and kg < robot.mass_total * 1.6 and other.robot.has_method(&"trip"):
		other.robot.call(&"trip", other.pos(), -toward, clampf(j / kg / 6.0, 0.2, 1.0))
	l.wear += 1.0 / maxf(heaves, 1.0)
	if l.wear >= 0.999:
		var belt := _belt()
		if belt:
			belt.tether.snap(l, at)
		# It pulled against something that is no longer there.
		robot.core.push(-toward * j * 0.35, robot.center() + Vector3.UP * _half.y * 0.5)
		robot.stun(0.4)


# ------------------------------------------------------------ a fork, a spike

## Something small sits on it. In reach, it slaps it off; on its back, it turns and turns after it.
func _swat(what: StringName, at: Vector3, seconds: float, wait: float, dt: float, off: Callable) -> bool:
	if not at.is_finite():
		return false
	if seconds > wait * 0.35:
		looks_at = at
	if seconds < wait or _player_first():
		return false
	if arms <= 0.0:
		return false
	if in_reach(at):
		pace = 0.3
		if _gather(dt, 0.55, (robot.center() - at).normalized() * 0.4):
			heaved.emit(what, at, at - robot.center(), 0.6)
			off.call(at)
		return true
	# Like a dog after its tail: that is why the back is the place to put it.
	if fmod(seconds - wait, 4.5) > 2.6:
		return false
	var l := robot.core.global_transform.affine_inverse() * at
	_spin = whirl * (-1.0 if l.x > 0.0 else 1.0)
	pace = 0.2
	return true


func _fork_at() -> Vector3:
	var belt := _belt()
	if belt and belt.resonator:
		for f in belt.resonator.forks:
			if f.sits and f.grip and f.grip.robot == robot:
				return f.at
	return Vector3.INF


func _drop_fork(_at: Vector3) -> void:
	var belt := _belt()
	if belt:
		belt.resonator.drop_off(robot.core)


func _spikes() -> Array[RailSpike]:
	var out: Array[RailSpike] = []
	var exo := Elements.player() as Exo
	if exo and exo.pile:
		for s in exo.pile.spikes:
			if is_instance_valid(s) and s.set_in and Phys.robot_of(s.on) == robot:
				out.append(s)
	return out


func _spike_at() -> Vector3:
	var some := _spikes()
	return some[0].head() if some else Vector3.INF


func _pull_spike(at: Vector3) -> void:
	for s in _spikes():
		if s.head().distance_to(at) < 0.6:
			s.drop()
			return


# ------------------------------------------------------------ the puck

## It leans against the pull and comes only slowly; what it aims at, it misses.
func _brace(_dt: float) -> bool:
	pace = 0.3
	aim_off = 0.3
	var belt := _belt()
	if belt and belt.puck:
		looks_at = belt.puck.at
		_motion(&"strain", [belt.puck.at, 0.8])
	return false


## Is it the robot itself that everything flies at?
func _puck_on_it() -> bool:
	var belt := _belt()
	if belt == null or belt.puck == null or belt.puck.state != GravityPuck.Is.PULL:
		return false
	var g := belt.puck.grip
	return g != null and g.robot == robot and g.alive()


## The street hangs on it: every piece slows it down and is in its way when it aims. Hands that
## reach the thing pluck it off and throw it, and all that hung on it flies after it.
func _wear_puck(seconds: float, dt: float) -> bool:
	var puck := _belt().puck
	if _n % 10 == 0:
		_clings = 0.0
		for b in Phys.around(robot, puck.at, _half.length() + 1.5, Layers.LOOSE, 40):
			var kg := Phys.mass(b)
			if kg < INF:
				_clings += kg
	pace = minf(pace, clampf(1.0 - _clings / (robot.mass_total * 0.5), 0.3, 0.85))
	aim_off = maxf(aim_off, 0.14 + 0.2 * clampf(_clings / 500.0, 0.0, 1.0))
	if seconds > 0.4:
		looks_at = puck.at
	return _swat(&"puck", puck.at, seconds, 1.7, dt, _throw_puck)


## At the player when it sees him, else just away.
func _throw_puck(at: Vector3) -> void:
	var puck := _belt().puck
	if not puck.has_method(&"tossed"):
		return
	var goal := at + (at - robot.center()).normalized() * 14.0
	if is_instance_valid(robot.target) and robot.target.global_position.distance_to(at) < 45.0:
		goal = robot.target.global_position + Vector3.UP
	puck.call(&"tossed", GadgetKit.lob(at, goal, 24.0, GravityPuck.FALL))


# ------------------------------------------------------------ the open palm

## Too heavy to come along, but not to feel it: the magnet drags at its arms and its barrels, and
## it has to lean away from it.
func _lean_from_palm(_dt: float) -> bool:
	var belt := _belt()
	aim_off = maxf(aim_off, 0.24)
	pace = minf(pace, 0.7)
	if belt and belt.palm:
		_motion(&"strain", [belt.palm.call(&"_palm") as Vector3, 0.55])
	return false


# ------------------------------------------------------------ the player runs into it

## The player runs, thrusts or drops into it: `v` is how fast he came, `into` the way into its
## body. Walking he only leans on it. At speed it is a body check: small ones go flying, middle
## ones stagger, on big ones it rings. Out of the air onto its head it is a stomp.
func bumped(by: Node3D, part: RobotPart, v: Vector3, at: Vector3, into: Vector3) -> void:
	# What counts is how fast HE goes at it: whoever stands still and is run into has checked nobody.
	var speed := minf((v - part.velocity_at(at)).dot(into), v.dot(into))
	if speed <= 0.2 or robot.dead:
		return
	var kg := robot.mass_total
	var his := 450.0
	var both := his * kg / (his + kg)
	var stomp := into.y < -0.65
	# With the plate first it has had its blow already (ReboundPlate._ram).
	var plate: Object = by.get(&"plate")
	var bashed: bool = plate != null and plate.get(&"last_eat") is float and float(plate.get(&"last_eat")) < 0.35
	if _gives_way(part):
		_run_down(part, speed, stomp)
		return
	if speed < (8.0 if stomp else 12.0) or _t - _checked < 0.7 or bashed:
		part.push(into * minf(speed, 1.2) * both, at)
		return
	_checked = _t
	robot.set_meta(&"by", by)
	glance(by.global_position, 1.2)
	var small := clampf((1400.0 - kg) / 1000.0, 0.0, 1.0)      # 1: up to 400 kg, 0: from 1,400 kg
	var big := clampf((kg - 1400.0) / 2600.0, 0.0, 1.0)        # 1: from 4 tons
	var h := Hit.make(Hit.SLAM, speed * (2.4 if stomp else 1.1), at, into, by, by, both * speed, lerpf(0.6, 0.0 if not stomp else 0.35, big))
	h.speed = speed
	part.take_hit(h)
	Fx.hit(at, -into, clampf(speed / 14.0, 0.6, 1.8), part)
	Game.hitstop(0.035)
	if small > 0.0 and not stomp:
		var flat := Vector3(into.x, 0.0, into.z).normalized()
		GadgetKit.shove(robot.core, (flat + Vector3.UP * 0.4) * speed * 0.7 * small)
		if walks:
			feet.throw_off()
	if stomp and by.has_method(&"bounce") and not _carries_him(part):
		by.call(&"bounce")
	if stomp or kg < 2500.0:
		_bare(&"stomp" if stomp else &"check")
	_run_down(part, speed, stomp)
	run_down.emit(at, speed, stomp)


## For its kind: what a body check or a stomp on that part does besides. For a part that gives way
## this is all that happens, at any speed.
func _run_down(_part: RobotPart, _speed: float, _stomp: bool) -> void:
	pass


# ------------------------------------------------------------ badly hurt, or on fire

## You see how it is doing without a bar: it limps, and smoke comes out of it.
func _ache() -> void:
	var left := robot.hull01()
	if left > limps_at or limps_at <= 0.0:
		if _smoke:
			_smoke.call(&"stop")
			_smoke = null
		return
	if _smoke == null:
		_smoke = Fx.loop(&"smoke", robot.core, _mid + Vector3.UP * _half.y * 0.4)
	_smoke.set(&"level", clampf(1.2 - left / limps_at, 0.2, 1.0))
	if walks:
		# Each other step is shorter.
		pace = minf(pace, 0.62 + 0.28 * absf(sin(_t * 3.6 + _phase)))
		_motion(&"sag", [0.3 * (1.0 - left / limps_at)])


## It burns: it runs for water, or knocks a hydrant over to get at some. That is a robot that has
## no time for the player, and one that is easy to follow.
func _run_for_water() -> bool:
	if _n % 20 == 0 or not _water.is_finite():
		if _n % 20 != 0:
			return false
		_water = Mains.water_near(robot, robot.center(), 34.0, smash > 0.0)
	if not _water.is_finite():
		return false
	go_to = _water
	looks_at = _water
	_turn_to(_water)
	return true


# ------------------------------------------------------------ throwing the city about

## The player is out of its reach: it takes what lies about.
func _think_of_throwing(dt: float) -> void:
	if not throws.busy():
		throws.tick(dt)
		_throw_wait -= dt
		if _throw_wait > 0.0 or not is_instance_valid(robot.target):
			return
		_throw_wait = 1.0
		var to := robot.target.global_position - robot.center()
		var far := Vector2(to.x, to.z).length()
		if (far < throw_from and to.y < too_high) or far > 70.0:
			return
		if not throws.begin(16.0, lifts):
			_throw_wait = 2.5
			return
	with = &"throw"
	var go := throws.tick(dt)
	if go.is_finite():
		go_to = go
		looks_at = go
		_turn_to(go)
	elif throws.busy():
		pace = 0.12
		var goal: Vector3 = robot.target.global_position if is_instance_valid(robot.target) else robot.center() - robot.core.global_basis.z * 9.0
		looks_at = goal
		_turn_to(goal)
	else:
		_throw_wait = throw_every * randf_range(0.8, 1.3)


func _turn_to(at: Vector3) -> void:
	var l := robot.core.global_transform.affine_inverse() * at
	var off := atan2(l.x, -l.z)
	_spin = clampf(-off * 4.0, -2.6, 2.6) if absf(off) > 0.03 else 0.0


# ------------------------------------------------------------ under rubble

## What lies on it: every loose thing whose middle is above its own, inside its outline.
func _weigh_load() -> void:
	load_kg = 0.0
	if robot.flung or robot.is_hauled:
		return
	for b in _on_top():
		load_kg += b.mass


func _on_top() -> Array[RigidBody3D]:
	var out: Array[RigidBody3D] = []
	var xf := robot.core.global_transform
	var mid := xf * _mid
	var s := BoxShape3D.new()
	s.size = Vector3(_half.x * 1.8, _half.y * 1.2 + 0.6, _half.z * 1.8)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = s
	q.transform = Transform3D(xf.basis.orthonormalized(), mid + Vector3.UP * _half.y * 0.9)
	q.collision_mask = Layers.LOOSE
	for r in robot.get_world_3d().direct_space_state.intersect_shape(q, 48):
		var b := r.collider as RigidBody3D
		if b == null or b.freeze or out.has(b) or Wreck.is_kept(b):
			continue
		if b.linear_velocity.length() < 4.0:
			out.append(b)
	return out


## It gathers itself and throws off what it can: small pieces fly, a whole floor only jumps.
func _dig_out(dt: float) -> bool:
	pace = 0.0
	if _gather(dt, heave_every * 1.15, Vector3.ZERO):
		var j := robot.mass_total * heave_speed * 1.6
		var mid := robot.center()
		var on := _on_top()
		on.sort_custom(func(a: RigidBody3D, b: RigidBody3D) -> bool: return a.mass < b.mass)
		var share := j / maxf(on.size(), 1.0)
		for b in on:
			var at := GadgetKit.middle(b)
			var out := Vector3(at.x - mid.x, 0, at.z - mid.z)
			out = out.normalized() if out.length() > 0.2 else Vector3(randf() - 0.5, 0, randf() - 0.5).normalized()
			b.sleeping = false
			GadgetKit.shove(b, (out * 0.8 + Vector3.UP).normalized() * minf(share / b.mass, 8.5))
		heaved.emit(&"rubble", mid + Vector3.UP * _half.y, Vector3.UP, 1.0)
		Fx.play(&"dust_fall", mid + Vector3.UP * _half.y, _half.length() * 0.5, Vector3.UP)
		robot.core.push(Vector3.UP * robot.mass_total * 1.2)
	return true


# ------------------------------------------------------------ what stands in its way

## A box as big as itself, a little ahead: whatever of a building is in there gets its weight.
func _mind_the_wall() -> void:
	var dir := Vector3(wants.x, 0, wants.z)
	if dir.length() < 0.3:
		_pressed = maxf(_pressed - 0.03, 0.0)
		return
	dir = dir.normalized()
	# On the run it goes through one thing after another; standing against something it puts its
	# shoulder to it, twice a second.
	var speed := maxf(robot.core.linear_velocity.dot(dir), 0.0)
	var on_the_run := speed > top_speed * 0.35
	if _t - _hit_at < (0.12 if on_the_run else 0.5):
		return
	var ahead := 0.25 + speed * 0.045
	var xf := robot.core.global_transform.orthonormalized()
	var box := AABB(_mid - _half, _half * 2.0)
	# From just over what it stands on: the wall goes down to its foot, the floor stays. A body
	# that stands on legs tramples what is under it too: hydrants, fences, lamps.
	var low := xf * Vector3(_mid.x, box.position.y, _mid.z)
	var legs := clampf(feet.height - (robot.core.global_position.y - low.y), 0.5, 4.0)
	var under := Phys.ray(robot, low + Vector3.UP * _half.y, low + Vector3.DOWN * legs, Layers.WORLD, _bodies())
	if not under.is_empty():
		var lift: float = under.position.y + 0.15 - low.y
		box.position.y += lift
		box.size.y -= lift
	var s := BoxShape3D.new()
	s.size = box.size
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = s
	q.transform = xf * Transform3D(Basis.IDENTITY, box.get_center())
	q.transform.origin += dir * ahead
	q.collision_mask = Layers.WORLD
	var stands: Node3D = null
	for r in robot.get_world_3d().direct_space_state.intersect_shape(q, 12):
		var c := r.collider as Node3D
		if c and c.has_method(&"take_hit"):
			stands = c
			break
	if stands == null:
		_pressed = maxf(_pressed - 0.05, 0.0)
		return
	_hit_at = _t
	var hard := clampf(speed / maxf(top_speed, 1.0), 0.4, 2.2)
	var at := xf * box.get_center() + dir * _half.z
	var front := box
	front.position.z -= ahead + 0.3
	var came := Wreck.crush(front, xf, smash * hard, dir * speed)
	if not is_instance_valid(stands) or not stands is BreakBody:
		var h := Hit.make(Hit.SLAM, smash * hard, at, dir, robot, robot, robot.mass_total * speed)
		h.radius = _half.x
		if is_instance_valid(stands):
			Hit.deal(stands, h)
			came += int(h.broke)
	if came > 0:
		_pressed = 0.0
	else:
		_pressed += 0.12 if on_the_run else 0.5
		robot.core.linear_velocity -= dir * speed * 0.9
	Fx.play(&"robot_step", at, robot.size * 1.4, dir)
	_motion(&"flinch", [at, -dir, clampf(hard * 0.5, 0.2, 1.0)])
	ran_into.emit(at, dir, came > 0)


func _bodies() -> Array[RID]:
	var out: Array[RID] = []
	for p in robot.parts:
		if is_instance_valid(p):
			out.append(p.get_rid())
	return out


## Seconds it has been pushing against something that does not break: time to go round it.
func pressed() -> float:
	return _pressed
