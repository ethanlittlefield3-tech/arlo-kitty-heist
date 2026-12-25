class_name FinishMove
extends RefCounted
## One way to end a robot by hand, less than a second long. A move is written as keys on a clock:
## where the eye is, where it is drawn to look, where each hand is, how the robot is bent, and what
## happens at which beat. The mouse still moves the view, on a leash.
##
## Keys hold a value or a function that answers one, so they can stay on a part that moves.

var title: StringName = &""
var exo: Exo
var robot: Robot
var puppet: RobotPuppet
var t := 0.0
var long := 0.8                    ## seconds until the hands are free
var tail := 0.0                    ## seconds its last beats still go on after that, by themselves
var ahead := 0.0                   ## the same clock for his hands: they are moved a picture after they are told
var over := false
var sealed := false                ## as good as dead, by his hand: also when it dies a moment later
var strings := true                ## the robot hangs on the puppet's strings meanwhile; else it does as it likes

const REACH := 0.09                ## seconds a hand takes to get to its first key
const LEASH := 3.6                 ## radians a second his eye is drawn to what his hands do, at the most
const NIMBLE := 2.8                ## metres from its middle to its far end that a robot is still thrown about with
const COCKED := Vector3(0.40, -0.15, -0.72)     ## the tip of the pile drawn back for a blow, as he sees it
const EATEN := 0.13                ## seconds from his hand into the robot, for what he has in his fist

var _keys := {}                    ## track -> array of [time, value or Callable, which way round to the next]
var _beats: Array[Array] = []      ## [time, Callable], in order
var _next := 0
var _was_eye := Vector3.ZERO
var _ghosts: Array[RobotPart] = []
var _apart := 0.6                  ## seconds after it that he still goes through what is left of the robot
var _lit := []                     ## the parts that flash with a blow
var _flash := 0.0                  ## and how brightly they still do
var _nods := -1.0                  ## how much of a lean it takes, 0 to 1
var _turning := Vector2.ZERO       ## radians a second his eye is drawn, yaw and pitch
var _fed: RigidBody3D              ## what he had in his fist, on its way
var _fed_at := 0.0
var _fed_from := Transform3D.IDENTITY
var _fed_to := Callable()
var _fed_stays := false


# --- for the moves -------------------------------------------------------------------------

## Set the keys here.
func _write() -> void:
	pass


## A key on a track: `eye` (Vector3), `look` (Vector3), `left` and `right` (Transform3D),
## `grip` (0 open, 1 closed), `kneel` (metres he goes down for what is low, 0.95 at the most), or what
## a move makes up for itself. A key of null lets go of the track.
func key(track: StringName, when: float, what: Variant) -> void:
	if not _keys.has(track):
		_keys[track] = []
	_keys[track].append([when, what, OneWay.new()])


func beat(when: float, what: Callable) -> void:
	_beats.append([when, what])


## The value of a track right now, eased from key to key; null when it has none.
func now(track: StringName, clock := t) -> Variant:
	var list: Array = _keys.get(track, [])
	if list.is_empty() or clock < float(list[0][0]) - 0.0001 and list[0][0] > 0.0:
		return null
	var a: Array = list[0]
	var b: Array = list[-1]
	for k: Array in list:
		if k[0] <= clock:
			a = k
		else:
			b = k
			break
	var from: Variant = _of(a[1])
	if from == null or b[0] <= a[0] or b[1] == null:
		return from
	var k01 := smoothstep(0.0, 1.0, clampf((clock - float(a[0])) / (float(b[0]) - float(a[0])), 0.0, 1.0))
	var to: Variant = _of(b[1])
	if from is Transform3D:
		return (a[2] as OneWay).between(from, to, k01)
	return lerp(from, to, k01)


static func _of(v: Variant) -> Variant:
	return (v as Callable).call() if v is Callable else v


## A place on a part, in the world; follows it.
func on(part: RobotPart, local: Vector3) -> Callable:
	return func() -> Vector3:
		return Seen.at(part) * local if is_instance_valid(part) else robot.center()


## The pile, drawn back at his shoulder from `from` on and out at `when`. `goal` answers the place it
## strikes, in the world.
func drive(goal: Callable, from: float, when: float) -> void:
	key(&"right", from, tip.bind(goal, 0.0))
	key(&"right", when - 0.05, tip.bind(goal, 0.0))
	key(&"right", when, tip.bind(goal, 1.0))


## The tip of the pile between his shoulder (0) and what it strikes (1).
func tip(goal: Callable, k: float) -> Transform3D:
	var see := Transform3D(exo.eye.basis_now(), sees_from())
	var from := see * COCKED
	var to: Vector3 = goal.call()
	return Seen.hand(from.lerp(to, k), (to - from).normalized(), see.basis.y)


## Where he sees it from. On his knees that is lower than where the suit has its eye.
func sees_from() -> Vector3:
	return exo.eye.eye_now() + exo.eye.legs.x * exo.eye.feel()


## The pile strikes: the picture, the sound, the jolt. What it does to the robot says the move.
func stroke(at: Vector3, dir: Vector3, power: float) -> void:
	exo.arms.strike(0.75 + 0.6 * power, 0.4 + 0.6 * power)
	Fx.play(&"driver_fire", at - dir * 0.8, 0.6 + power, dir)
	Fx.play(&"driver_hit", at, 0.7 + power, -dir)
	Fx.play(&"robot_weak_hit", at, 0.8 + power, -dir)
	Game.hitstop(0.045 + 0.04 * power)
	exo.eye.push(Vector3(-0.08, 0.05, -0.9 * power), Vector3(-0.2, 0.3, -0.35) * (0.6 + power))
	flash(0.8)


## A blow lights the robot up for a blink.
func flash(much: float) -> void:
	_lit = robot.parts.duplicate()
	_flash = much
	_fade(0.0)


## On his strings it does not fade that by itself, and it is right in front of his eyes.
func _fade(dt: float) -> void:
	if _lit.is_empty():
		return
	_flash = maxf(_flash - dt * 12.0, 0.0)
	if is_instance_valid(robot):
		robot.set(&"_flash", 0.0)
	for p: Variant in _lit:
		if is_instance_valid(p):
			(p as RobotPart).set_flash(_flash)
	if _flash <= 0.0:
		_lit.clear()


func glow(level: float) -> void:
	for p in robot.parts:
		p.set_glow(level)


func hands() -> RipMoves:
	return exo.moves as RipMoves


## What he has in his fist flies at it first, and the hand is free for the rest. `to` answers where to,
## in the world. The robot swallows it, or it glances off.
func throw_in(to: Callable, swallowed := false) -> void:
	var h := hands().held
	if h == null or not is_instance_valid(h.body):
		return
	_fed = h.body
	_fed_at = t
	_fed_to = to
	_fed_stays = swallowed or _fed.has_meta(&"rip_blast")
	hands().held = null
	h.let_go(Vector3.ZERO, Vector3.ZERO)
	_fed.freeze = true
	_fed.collision_layer = 0
	_fed.collision_mask = 0
	_fed_from = _fed.global_transform
	exo.arms.lead_l(Transform3D.IDENTITY, 0.0, 0.0, true)
	exo.pose_l(&"throw")
	Fx.play(&"magnet_throw", _fed.global_position, 1.0, (to.call() as Vector3) - _fed.global_position)


func _fly_in() -> void:
	if not is_instance_valid(_fed):
		return
	var k := clampf((t - _fed_at) / EATEN, 0.0, 1.0)
	var where: Vector3 = _fed_to.call()
	_fed.global_transform = Transform3D(Basis(Vector3(1, 0.4, 0).normalized(), 4.0 * k) * _fed_from.basis, _fed_from.origin.lerp(where, k))
	if k >= 1.0:
		Fx.hit(where, exo.eye.eye_now() - where, 1.8, &"metal")
		Game.hitstop(0.03)
		_flown_in()


func _flown_in() -> void:
	if not is_instance_valid(_fed):
		return
	if _fed_stays:
		_fed.queue_free()
	else:
		# Off to the right of him, and it hurts nobody any more.
		var v := (exo.eye.basis_now().x + Vector3.UP * 0.8 + towards() * 0.3) * 7.0
		_fed.freeze = false
		_fed.collision_layer = Layers.LOOSE
		_fed.collision_mask = Layers.LOOSE_MASK
		_fed.add_collision_exception_with(exo)
		exo.get_tree().create_timer(_apart, false, true).timeout.connect(hands()._solid_again.bind(_fed.get_instance_id()))
		_fed.reset_physics_interpolation()
		_fed.linear_velocity = v
		_fed.angular_velocity = Vector3(5, 3, -4)
		_fed.set_meta(&"struck", Wreck.now + 1.2)
	_fed = null


## The end of it, by the hand of the player. `dir` is the way its pieces go.
func kill(at: Vector3, dir: Vector3, push := 6000.0) -> void:
	puppet.give_back()
	robot.set_meta(&"by", exo)
	robot.set_meta(&"way", &"finish")
	var h := Hit.make(Hit.PILE, robot.max_hull, at, dir, exo, exo, push, 0.0)
	h.speed = 20.0
	var parts := robot.parts.duplicate()
	robot.die(h)
	for p: Variant in parts:
		if is_instance_valid(p) and (p as RobotPart).loose:
			(p as RobotPart).apply_central_impulse(dir * p.mass * push / 1500.0)
	# Nobody else fades the flash of the last blow on something that is dead, or was torn out of it.
	_flash = 0.0
	_fade(0.0)


## From here on nothing saves it: it is his, however it dies.
func seal() -> void:
	sealed = true
	robot.set_meta(&"by", exo)
	robot.set_meta(&"way", &"finish")
	robot.set_meta(&"no_finish", true)
	robot.stun(2.0)


## The hands are free, and he goes off with this speed: from here on the suit has its own legs again.
func leave(speed: Vector3) -> void:
	stop()
	exo.velocity = speed


# --- the clock -----------------------------------------------------------------------------

func start(an_exo: Exo, a_robot: Robot) -> void:
	exo = an_exo
	robot = a_robot
	puppet = RobotPuppet.new()
	for p in robot.parts:
		p.add_collision_exception_with(exo)
		_ghosts.append(p)
	_was_eye = exo.eye.eye_now()
	_write()
	if strings:
		puppet.take(robot)
	for list: Array in _keys.values():
		list.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	_beats.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])


## One tick. The body goes where the keys say; false when the move is over.
func step(dt: float) -> bool:
	t += dt
	if not is_instance_valid(robot) or (robot.dead and _next < _beats.size()):
		stop()
		return false
	_due()
	_fade(dt)
	if over:
		return false
	_fly_in()
	_bend(dt)
	puppet.step(dt)
	_lead_body(dt)
	if t >= long:
		stop()
		return false
	return true


## The beats whose time has come. The one that lets him go is the last of those he is needed for.
func _due() -> void:
	while _next < _beats.size() and t >= float(_beats[_next][0]) and not (over and t < long):
		_next += 1
		(_beats[_next - 1][1] as Callable).call()


## One tick after the hands are free: its last beats. `watch`: his eye still goes with it, as far as
## the mouse lets it. False when that is over too.
func trail(dt: float, watch: bool) -> bool:
	t += dt
	_due()
	_fade(dt)
	_trail(dt)
	var look: Variant = now(&"look")
	if watch and look != null:
		exo.eye.steer((look as Vector3) - exo.eye.eye_now(), 1.0)
	return t < long + tail


## What still goes on then, every tick.
func _trail(_dt: float) -> void:
	pass


## How the robot is bent this tick: `puppet.lean`, `puppet.bend(...)`.
func _bend(_dt: float) -> void:
	pass


func _lead_body(dt: float) -> void:
	var kneel: Variant = now(&"kneel")
	exo.eye.legs.goal = Vector3.DOWN * (kneel if kneel != null else 0.0)
	var eye: Variant = now(&"eye")
	if eye != null:
		exo.velocity = ((eye as Vector3 - exo.eye.eye_now()) / dt).limit_length(26.0)
		exo.move_and_slide()
	var look: Variant = now(&"look")
	if look != null:
		_draw_eye(look, dt)


## Every frame: both hands to where the keys say. They reach out, they are not there at once.
func lead_hands() -> void:
	if over or not is_instance_valid(robot):
		return
	var clock := t - (1.0 - Engine.get_physics_interpolation_fraction()) / Engine.physics_ticks_per_second
	ahead = clock + exo.get_process_delta_time()
	var grip: Variant = now(&"grip", clock)
	var l: Variant = now(&"left", clock)
	if l != null:
		exo.arms.lead_l(l, smoothstep(0.0, REACH, clock), grip if grip != null else 1.0, false)
	var r: Variant = now(&"right", clock)
	if r != null:
		exo.arms.lead_r(r, smoothstep(0.0, REACH, clock - float(_keys[&"right"][0][0])), 1.0, false)
	_draw(clock)


## The left hand goes where this move says: also with a piece in it.
func has_left() -> bool:
	return not over and now(&"left") != null


## What a move draws by itself, every frame.
func _draw(_clock: float) -> void:
	pass


## Everything back in its place. Safe to call at any time.
func stop() -> void:
	if over:
		return
	over = true
	if not sealed:
		_flash = 0.0
		_fade(0.0)
	puppet.give_back()
	_flown_in()
	if _apart > 0.0:
		exo.get_tree().create_timer(_apart, false, true).timeout.connect(_solid)
	else:
		_solid()


func _solid() -> void:
	for p: Variant in _ghosts:
		if is_instance_valid(p) and is_instance_valid(exo):
			(p as RobotPart).remove_collision_exception_with(exo)
	_ghosts.clear()


## Its parts let him through for this long after the move.
func keep_apart(seconds: float) -> void:
	_apart = seconds


## Turns the eye to what his hands do. The mouse still moves it, but on a leash: the farther off, the
## harder it is drawn back.
func _draw_eye(at: Vector3, dt: float) -> void:
	var d := (at - sees_from()).normalized()
	var off := Vector2(wrapf(atan2(-d.x, -d.z) - exo.eye.yaw, -PI, PI), clampf(asin(clampf(d.y, -1.0, 1.0)), -1.3, 1.3) - exo.eye.pitch)
	_turning = _turning.move_toward((off * 9.0).limit_length(LEASH), LEASH * 11.0 * dt)
	exo.eye.yaw = wrapf(exo.eye.yaw + _turning.x * dt, -PI, PI)
	exo.eye.pitch = clampf(exo.eye.pitch + _turning.y * dt, -1.5, 1.5)


# --- the shape of a robot, for moves that fit any of them ----------------------------------

## Leans the whole robot. What is as tall as he or half as tall again goes all the way with his
## hands; something as long as a truck only nods.
func sway(by: Transform3D) -> void:
	if _nods < 0.0:
		var far := 0.1
		for p in robot.parts:
			var h := HeldPiece.half_of(p)
			far = maxf(far, robot.center().distance_to(p.global_transform * p.center_of_mass) + h[h.max_axis_index()])
		_nods = minf(pow(NIMBLE / far, 2.0), 1.0)
	puppet.lean = Transform3D.IDENTITY.interpolate_with(by, _nods)


## Flat, from the robot to the exo.
func towards() -> Vector3:
	var d := exo.eye.eye_now() - robot.center()
	d.y = 0.0
	return d.normalized() if d.length() > 0.05 else -exo.facing()


## The point on a part's skin in the direction `way` (world) from its middle, in the part's space.
static func skin(part: RobotPart, way: Vector3) -> Vector3:
	var h := HeldPiece.half_of(part)
	var l := part.global_basis.inverse() * way
	var k := INF
	for i in 3:
		if absf(l[i]) > 0.001:
			k = minf(k, h[i] / absf(l[i]))
	return part.center_of_mass + l * (k if k < INF else 0.0)


## The open weak spot that faces `way` most, or null.
func weak_spot(way: Vector3) -> RobotPart:
	var best: RobotPart = null
	var most := 0.1
	for p in robot.parts:
		if not p.weak or p == robot.core:
			continue
		var d := ((p.global_transform * p.center_of_mass) - robot.center()).normalized().dot(way)
		if d > most:
			most = d
			best = p
	return best


## What sits on top of it: a head, a turret, or the core itself.
func top_part() -> RobotPart:
	var best := robot.core
	var high := -INF
	for p in robot.parts:
		var y := (p.global_transform * p.center_of_mass).y
		var off := (p.global_position - robot.center()) * Vector3(1, 0, 1)
		if y > high and off.length() < 1.2:
			high = y
			best = p
	return best


## A knock that dies away: 0 before `when`, 1 at once, gone after a third of a second.
func knock(when: float, fade := 9.0) -> float:
	var x := t - when
	return 0.0 if x < 0.0 else exp(-x * fade)


## 0 before `from`, 1 after `to`, soft in between.
func rise(from: float, to: float) -> float:
	return smoothstep(from, to, t)


## Everything that hangs on the core is thrown about by a blow, the far ends most.
func rattle(axis: Vector3, much: float) -> void:
	for p in robot.parts:
		if p.holder == null or p.weak:
			continue
		var wild := 0.6 + 0.4 * sin(float(p.get_instance_id() % 97))
		var a := (p.global_basis.inverse() * axis).normalized()
		puppet.bend(p, Transform3D(Basis(a, much * wild), Vector3.ZERO))
