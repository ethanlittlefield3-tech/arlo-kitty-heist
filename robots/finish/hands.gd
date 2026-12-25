class_name RipMoves
extends Node3D
## What the exo does with its bare hands: tearing a piece off a robot or a car, holding it in the
## left fist, throwing it, and ending a robot that is at its end. Short, always in first person,
## and the player keeps looking around.
##
## `Hands` (core/hands.gd) asks what a press would do (`offer`), gives the press (`go`) and waits
## while both hands are needed (`busy`). The exo calls `tick` once a physics tick; when it answers
## true, this has moved the body and the legs rest.
##
## In the fist a piece follows the one rule of the left hand: guard held, it is a shield; let go,
## it flies. After a short press it stays until left click throws it.

signal took_hold(spot: RipSpot)
signal tore_off(piece: RigidBody3D, from: Node3D)
signal threw(piece: RigidBody3D, speed: float)
signal used_up(at: Vector3)
signal at_its_end(robot: Robot)           ## it reels, and a finishing move is open
signal finishing(robot: Robot, how: StringName)
signal finished(robot: Robot, how: StringName)

enum Is { FREE, REACH, PULL, THROW, FINISH }

## The ways to end a robot that fit any of them, by where he stands.
const THROUGH := preload("res://robots/finish/moves/through.gd")
const HEART_OUT := preload("res://robots/finish/moves/heart_out.gd")
const DRIVE_DOWN := preload("res://robots/finish/moves/drive_down.gd")
## And robots with ends of their own, by their class. A static `at_hand(robot, exo) -> Vector3` says
## where he would take hold (INF: not from here); the first that can be had from here counts.
const OWN := {
	&"Landlord": [preload("res://robots/finish/moves/evict.gd")],
	&"Paver": [preload("res://robots/finish/moves/feed.gd")],
	&"HiveTruck": [preload("res://robots/finish/moves/shut.gd"), preload("res://robots/finish/moves/engine_out.gd")],
}
## These end in no other way.
const ONLY: Array[StringName] = [&"Landlord"]


## For the loading picture (core/warm.gd): all there is to draw, before the first tear needs it.
static func warm_list() -> Array:
	return [RipWarm.new()]


const STAND := 1.15                ## metres from the eye to what the hand holds: a bent arm
const OVER := 0.85                 ## metres the eye may be over it: what is lower he kneels for
const KNEEL := 0.95                ## metres he goes down at the most
const STRETCH := 1.5               ## and with his arm as long as it gets
const CLEAR := 0.4                 ## metres of air between his eye and what stands round it
const GAIN := 8.0                  ## metres a second more than he came with: he never leaves faster
const STEP_SPEED := 22.0           ## metres a second the suit comes at most
const REACH_TIME := 0.14           ## seconds until the hand closes
const PULL_TIME := 0.3             ## and until the piece is off
const BOLTS: Array[float] = [0.3, 0.58, 0.84]
const AIM := 0.1                   ## radians the crosshair may be off a part
const KEEP := 0.2                  ## seconds an offer stays after the aim has slipped off
const BRACE := 2.6                 ## metres from the eye in which the pile finds something to push against
const TOO_NEAR := 0.9              ## nearer than this it would be in his face
const WIND_UP := 0.09              ## seconds from the click to the piece leaving the hand
const FAST := 58.0                 ## metres a second a light piece leaves with
const SLOW := 40.0                 ## and a heavy one

## How far the fingers close round what he holds.
const GRIP := {HeldPiece.Kind.PLATE: 0.85, HeldPiece.Kind.CLUB: 0.5, HeldPiece.Kind.LUMP: 0.2, HeldPiece.Kind.RAM: 0.15}

const END := 0.2                   ## share of its hull at which a robot is at its end
const REELS := 3.5                 ## seconds it reels then, once
const FINISH_REACH := 5.0          ## metres from the eye to its nearest side
const SAFE := 0.4                  ## seconds after it in which nothing that falls off it hurts him,
const ALOFT := 2.0                 ## from when he stands again: what he ends high up falls with him
const HULL_BACK := 30.0            ## points of hull for finishing one by hand
const HULL_BACK_ARM := 10.0        ## and for an arm torn off

var exo: Exo
var state := Is.FREE
var t := 0.0                       ## seconds in this state
var spot: RipSpot                  ## what the left hand is at
var held: HeldPiece                ## what is in the left fist
var move: FinishMove               ## the finishing move under way, or the last one
var trailing: Array[FinishMove] = []    ## those that still go on by themselves

var _seen: RipSpot
var _seen_for := 0.0
var _bolt := 0
var _cords: RipCords               ## the cables that still hold it
var _tick := -1
var _guarding := false             ## guard has been down since the piece is in the fist
var _afoot := false                ## he began it standing on something
var _came := 0.0                   ## and how fast he was
var _hold_on_at := Vector3.ZERO    ## where the robot at its end is taken hold of
var _brace_on: Node3D              ## the pile is set against this while the left hand pulls
var _brace := Transform3D.IDENTITY ## the tip of the pile, in its space
var _ghosts: Array[RobotPart] = [] ## parts he does not bump into meanwhile
var _safe := 0.0                   ## seconds that nothing hurts him yet
var _aloft := 0.0                  ## and that they wait for him to land, at the most


func _ready() -> void:
	exo = get_parent() as Exo


# --- what `Hands` asks ---------------------------------------------------------------------

func offer(hand: StringName) -> Dictionary:
	if state != Is.FREE:
		return {}
	if hand == &"right":
		var r := _at_hand()
		if r != null:
			return {what = Hands.FINISH, body = r, at = _hold_on_at, name = r.hud_name}
		if holding() != null:
			return {what = Hands.THROW, body = held.body, at = exo.eye.eye_now() + exo.eye.forward() * 3.0, name = ""}
		return {}
	if holding() != null:
		return {}
	_look()
	if _seen == null:
		return {}
	return {what = Hands.TEAR, body = _seen.on, at = _seen.grip(), name = _seen.title, held = _seen.while_guarding, spot = _seen}


func go(o: Dictionary) -> void:
	match o.what:
		Hands.TEAR:
			spot = o.spot
			spot.lay_hand(exo.eye.eye_now())
			_find_brace()
			_pass_through(spot.on)
			_afoot = exo.on_foot
			_came = exo.velocity.length()
			_go(Is.REACH)
		Hands.THROW:
			throw_it()
		Hands.FINISH:
			_finish(o.body)


## True while both hands are in it: nothing else may use them.
func busy() -> bool:
	return state != Is.FREE


## What is in the left fist, or null.
func holding() -> RigidBody3D:
	return held.body if held != null and is_instance_valid(held.body) else null


# --- what the exo calls --------------------------------------------------------------------

func tick(dt: float) -> bool:
	t += dt
	_seen_for -= dt
	_aloft -= dt
	if exo.on_foot or _aloft <= 0.0:
		_safe -= dt
	_watch()
	for m: FinishMove in trailing.duplicate():
		if not m.trail(dt, state == Is.FREE and m == move):
			trailing.erase(m)
	match state:
		Is.REACH:
			return _reach(dt)
		Is.PULL:
			return _pull(dt)
		Is.THROW:
			held.back = clampf(t / WIND_UP, 0.0, 1.0)
			if t >= WIND_UP:
				_let_fly()
		Is.FINISH:
			if move.step(dt):
				return true
			if move.sealed:
				trailing.append(move)
			_safe = SAFE
			_aloft = ALOFT
			_go(Is.FREE)
	if held != null:
		_hold(dt)
	return false


## Nobody can hurt the pilot while he has both hands in a robot, and what is in his fist stops
## what comes from the front until it is used up.
func eat(h: Hit, dir: Vector3) -> bool:
	if state == Is.REACH or state == Is.PULL or state == Is.FINISH or _safe > 0.0:
		return true
	if holding() == null or not held.covers(dir, exo.eye.forward()):
		return false
	held.hp -= h.amount
	var at := exo.eye.eye_now() - dir * 0.9
	exo.add_impulse(dir * h.push * 0.3)
	exo.eye.knock(dir, clampf(h.amount / 60.0, 0.1, 0.8))
	Fx.play(&"robot_blocked", at, clampf(h.amount / 30.0, 0.4, 2.0), -dir)
	if held.hp <= 0.0:
		_use_up(at, dir)
	return true


## He is down, or somewhere else: everything out of the hands.
func reset() -> void:
	if spot != null:
		spot.let_go()
	spot = null
	_cut()
	_solid()
	if state == Is.FINISH:
		move.stop()
	_drop()
	_go(Is.FREE)


func _go(s: Is) -> void:
	if state in [Is.REACH, Is.PULL] and s == Is.FREE:
		exo.velocity = exo.velocity.limit_length(_came + GAIN)
	state = s
	t = 0.0
	_bolt = 0
	if s != Is.REACH and s != Is.PULL:
		exo.eye.legs.goal = Vector3.ZERO


# --- finding something to tear off ---------------------------------------------------------

## What the crosshair is on, or was a moment ago. Asked many times a tick, looked for once.
func _look() -> void:
	var now := Engine.get_physics_frames()
	if _tick == now:
		return
	_tick = now
	var found := _find()
	if found != null and found.too_fast():
		found = null
		_seen = null
	if found != null:
		_seen = found
		_seen_for = KEEP
	elif _seen_for <= 0.0 or _seen == null or not _seen.alive() or exo.eye.eye_now().distance_to(_seen.grip()) > RipSpot.REACH:
		_seen = null


func _find() -> RipSpot:
	var eye := exo.eye.eye_now()
	var f := exo.eye.forward()
	var hit := exo.ray(eye, eye + f * RipSpot.REACH)
	if not hit.is_empty() and hit.collider is RobotPart:
		var s := RipSpot.of_part(hit.collider, eye)
		if s != null:
			return s
	elif not hit.is_empty() and hit.collider.has_method(&"rip_spots"):
		return ThingSpot.nearest(hit.collider, eye, f, 0.5)
	# Nothing right under the crosshair: the nearest to it on a robot in reach.
	var best: RobotPart = null
	var least := AIM
	for n in Phys.around(exo, eye + f * RipSpot.REACH * 0.5, RipSpot.REACH * 0.5, Layers.ROBOTS, 32):
		var part := n as RobotPart
		if part == null or not RipSpot.can_come_off(part):
			continue
		var to := part.global_transform * part.center_of_mass - eye
		var off := maxf(f.angle_to(to) - atan2(HeldPiece.half_of(part).length() * 0.6, to.length()), 0.0)
		if off < least and exo.ray(eye, eye + to, Layers.WORLD).is_empty():
			least = off
			best = part
	return RipSpot.of_part(best, eye) if best != null else null


# --- tearing -------------------------------------------------------------------------------

func _reach(dt: float) -> bool:
	if not spot.alive() or spot.too_fast():
		reset()
		return false
	_hang_on(dt, maxf(REACH_TIME - t, dt))
	if t >= REACH_TIME:
		_go(Is.PULL)
		spot.grab()
		_cords = spot.tie()
		took_hold.emit(spot)
		Fx.hit(spot.grip(), -spot.pull_way(), 1.1, &"metal")
		Game.hitstop(0.03)
		exo.eye.push(Vector3(0, 0, -0.5), Vector3(-0.2, 0.15, 0.1))
	return true


func _pull(dt: float) -> bool:
	if not spot.alive() or spot.too_fast():
		reset()
		return false
	_hang_on(dt, 0.06)
	var k := clampf(t / PULL_TIME, 0.0, 1.0)
	# It gives a little with every bolt, not evenly.
	spot.draw_out(k * k * 0.5 + 0.5 * _bolt / float(BOLTS.size()), k * 0.45)
	_struggle(0.5 + 0.5 * k)
	if _bolt < BOLTS.size() and k >= BOLTS[_bolt]:
		_bolt += 1
		var where := _cords.snap() if is_instance_valid(_cords) else spot.grip() - spot.pull_way() * 0.4
		Fx.play(&"metal_snap", where, 0.5 + 0.2 * _bolt, spot.pull_way())
		if spot.on is RobotPart:
			(spot.on as RobotPart).robot.motion.flinch(where, spot.pull_way(), 0.2)
		exo.eye.push(Vector3(0, 0.05, 0.25), Vector3(0.12, -0.1, 0.12 * (1 if _bolt % 2 == 0 else -1)))
	if t >= PULL_TIME:
		_tear()
	return true


## A robot throws its weight away from the hand that pulls at it.
func _struggle(much: float) -> void:
	if spot.on is RobotPart:
		(spot.on as RobotPart).robot.motion.strain(exo.eye.eye_now(), much)


## No cable holds any more: their ends whip back.
func _cut() -> void:
	if is_instance_valid(_cords):
		_cords.finish()
	_cords = null


func _tear() -> void:
	var from := spot.on
	var way := spot.pull_way()
	var at := spot.grip()
	var called := spot.way
	_cut()
	var piece := spot.come_off(exo)
	var on_it := spot.palm_on_piece()
	spot = null
	_solid()
	_go(Is.FREE)
	take(piece, on_it, called)
	Fx.play(&"robot_part_off", at, 1.4, way)
	Game.hitstop(0.065)
	exo.eye.push(Vector3(0, 0.1, 1.5), Vector3(0.7, -0.35, 0.5))
	exo.kick((way + Vector3.UP * 0.25).normalized() * 3.0)
	if not exo.on_foot:
		exo.air_jumps = exo.tune.air_jumps
	if from is RobotPart:
		_mend(HULL_BACK_ARM)
	tore_off.emit(piece, from)


## Going in close pays.
func _mend(points: float) -> void:
	exo.hull = minf(exo.tune.hull, exo.hull + points)
	Fx.play(&"repair", exo.chest(), points / 30.0)


## Holds the suit an arm's length from the grip, on foot or in the air, wherever that goes. For
## what is low he goes down on one knee.
func _hang_on(dt: float, within: float) -> void:
	var g := spot.grip()
	var eye := exo.eye.eye_now()
	var away := eye - g
	var to: Vector3
	if _afoot and away.y > -0.5:
		var flat := Vector3(away.x, 0.0, away.z)
		if flat.length() < 0.1:
			flat = -exo.facing()
		var kneel := clampf(away.y - OVER, 0.0, KNEEL)
		exo.eye.legs.goal = Vector3.DOWN * kneel
		var high := away.y - kneel
		to = _round_it(g, high, flat.normalized()) - flat
	else:
		away.y *= 0.5
		if away.length() < 0.1:
			away = -exo.eye.forward()
		to = _clear(g + away.normalized() * STAND) - eye
	exo.velocity = spot.velocity() + (to / maxf(within, dt)).limit_length(STEP_SPEED)
	exo.move_and_slide()


## On foot he steps round the grip, the short way, to where nothing else of that robot is in his face;
## with his arm stretched if there is no such place nearer by.
func _round_it(g: Vector3, high: float, way: Vector3) -> Vector3:
	var others := _others()
	var near := way * sqrt(maxf(STAND * STAND - high * high, 0.36))
	for far: Vector3 in [near, way * sqrt(maxf(STRETCH * STRETCH - high * high, 0.36))]:
		for i in 12:
			for s: float in [1.0, -1.0]:
				var to := far.rotated(Vector3.UP, 0.26 * i * s)
				var at := g + Vector3.UP * high + to
				if not others.any(func(o: Array) -> bool: return (o[1] as AABB).has_point((o[0] as Transform3D).affine_inverse() * at)):
					return to
	return near


## In the air he is let out through the nearest side of what is in his face.
func _clear(at: Vector3) -> Vector3:
	for o in _others():
		var box: AABB = o[1]
		var l := (o[0] as Transform3D).affine_inverse() * at
		if not box.has_point(l):
			continue
		var out := Vector3.ZERO
		var least := INF
		for axis in 3:
			for side: float in [box.position[axis], box.end[axis]]:
				if absf(side - l[axis]) < least:
					least = absf(side - l[axis])
					out = HeldPiece.unit(axis, side - l[axis])
		at = (o[0] as Transform3D) * (l + out)
	return at


## The boxes round the other parts of the robot he pulls at, with room for his head: [place, box].
func _others() -> Array[Array]:
	var all: Array[Array] = []
	if spot.on is RobotPart:
		for p in (spot.on as RobotPart).robot.parts:
			if p != spot.on and not p.loose and p.holder != spot.on:
				all.append([p.global_transform, HeldPiece.box_round(p).grow(CLEAR)])
	return all


## The right arm pushes while the left one pulls: the pile finds a hold a step to the right of the
## hand, on the same robot or car.
func _find_brace() -> void:
	_brace_on = null
	var g := spot.palm().origin
	var eye := exo.eye.eye_now()
	eye = g + (eye - g).normalized() * STAND
	var right := exo.eye.basis_now().x
	# Not on the part that he pulls at: that comes towards him.
	var same := func(n: Object) -> bool:
		if n is RobotPart and spot.on is RobotPart:
			return n != spot.on and (n as RobotPart).robot == (spot.on as RobotPart).robot
		return n == spot.on
	for to: Vector3 in [g + right * 0.8 - Vector3.UP * 0.12, g + right * 0.55 - Vector3.UP * 0.35, g + right * 1.2]:
		var hit := exo.ray(eye, eye + (to - eye).normalized() * BRACE)
		if hit.is_empty() or not same.call(hit.collider) or eye.distance_to(hit.position) < TOO_NEAR:
			continue
		_brace_on = hit.collider
		var shoulder := eye + right * 0.42 - Vector3.UP * 0.42
		_brace = _brace_on.global_transform.affine_inverse() * Seen.hand(hit.position, (hit.position - shoulder).normalized())
		return


## He gets close enough to pull: the robot's body does not keep him at arm's length.
func _pass_through(n: Node3D) -> void:
	_solid()
	if n is RobotPart and (n as RobotPart).robot != null:
		for p in (n as RobotPart).robot.parts:
			p.add_collision_exception_with(exo)
			_ghosts.append(p)


func _solid() -> void:
	for p: Variant in _ghosts:
		if is_instance_valid(p):
			(p as RobotPart).remove_collision_exception_with(exo)
	_ghosts.clear()


# --- ending a robot by hand ----------------------------------------------------------------

## A robot that falls under a fifth of its hull reels once, glowing: now is the time.
func _watch() -> void:
	for n in get_tree().get_nodes_in_group(&"robots"):
		var r := n as Robot
		if r == null or r.dead or r.hull <= 0.0 or r.hull01() >= END or r.has_method(&"can_finish"):
			continue
		if r.has_meta(&"no_finish") or r.mass_total <= RipSpot.SMALL:
			continue
		if not r.has_meta(&"at_its_end"):
			r.set_meta(&"at_its_end", true)
			r.stun(REELS)
			at_its_end.emit(r)
		if r.stun_left > 0.0:
			r.glow = 1.2 + sin(Wreck.now * 21.0)
		elif r.has_meta(&"at_its_end") and r.get_meta(&"at_its_end"):
			r.set_meta(&"at_its_end", false)
			r.glow = 1.0


static func can_finish(r: Robot, by: Node3D) -> bool:
	if r.dead or r.has_meta(&"no_finish"):
		return false
	if r.has_method(&"can_finish"):
		return r.call(&"can_finish", by)
	return r.has_meta(&"at_its_end") and r.stun_left > 0.0 and r.hull01() < END


## The robot at its end that he can lay hands on, nearest to the crosshair.
func _at_hand() -> Robot:
	var eye := exo.eye.eye_now()
	var f := exo.eye.forward()
	var best: Robot = null
	var least := 0.22
	for n in get_tree().get_nodes_in_group(&"robots"):
		var r := n as Robot
		if r == null or not can_finish(r, exo):
			continue
		var at := Vector3.INF
		var own := own_end(r, exo)
		if own != null:
			at = own.call(&"at_hand", r, exo)
			var off := f.angle_to(at - eye)
			if off < 0.45 and off * 0.5 < least:
				least = off * 0.5
				best = r
				_hold_on_at = at
		if _kind_of(r) in ONLY or _walled_off(eye, at if own != null else r.center()):
			continue
		for p in r.parts:
			var to := p.global_transform * p.center_of_mass - eye
			var d := to.length()
			var wide := HeldPiece.half_of(p).length() * 0.7
			if own == null and d - wide > FINISH_REACH:
				continue
			var off := maxf(f.angle_to(to) - atan2(wide, d), 0.0)
			if off < least:
				least = off
				best = r
				_hold_on_at = at if own != null else r.center()
	return best


## Something of the block stands between his eye and that place.
func _walled_off(eye: Vector3, at: Vector3) -> bool:
	var hit := exo.ray(eye, at, Layers.WORLD)
	return not hit.is_empty() and (hit.position as Vector3).distance_to(at) > 0.8


static func _kind_of(r: Robot) -> StringName:
	return (r.get_script() as Script).get_global_name()


## The end of its own that he can give it from where he is, or null.
static func own_end(r: Robot, who: Exo) -> GDScript:
	for end: GDScript in OWN.get(_kind_of(r), []):
		if end.call(&"at_hand", r, who) != Vector3.INF:
			return end
	return null


func _finish(r: Robot) -> void:
	if not is_instance_valid(r):
		return
	if exo.grapple.out():
		exo.grapple.let_go(&"finish")
	exo.bursting = 0.0
	exo.mantling = false
	move = _way_in(r)
	move.start(exo, r)
	r.died.connect(_done_for.bind(r, move), CONNECT_ONE_SHOT)
	_go(Is.FINISH)
	finishing.emit(r, move.title)


## Which move: from above, from behind, or from the front.
func _way_in(r: Robot) -> FinishMove:
	var own := own_end(r, exo)
	if own != null:
		return own.new()
	var mid := r.center()
	var d := exo.eye.eye_now() - mid
	var flat := Vector3(d.x, 0.0, d.z)
	if not exo.on_foot and exo.global_position.y > mid.y and flat.length() < 3.4:
		return DRIVE_DOWN.new()
	if flat.normalized().dot(-r.core.global_basis.z) < -0.25:
		return HEART_OUT.new()
	return THROUGH.new()


func _done_for(_h: Hit, r: Robot, by: FinishMove) -> void:
	if not by.sealed and (by != move or state != Is.FINISH or r.get_meta(&"way", &"") != &"finish"):
		return
	_mend(HULL_BACK)
	exo.charges = minf(exo.tune.charges, exo.charges + 1.0)
	exo.air_jumps = exo.tune.air_jumps
	exo.thrust_changed.emit(exo.charges)
	finished.emit(r, by.title)


# --- the piece in the fist -----------------------------------------------------------------

## Puts a loose thing into the left fist. `on_it`: how the palm lies on it, in its own space.
func take(piece: RigidBody3D, on_it: Transform3D, called: StringName = &"torn") -> void:
	_drop()
	held = HeldPiece.new()
	held.way = called
	held.take(piece, on_it, exo.cam.global_transform)
	_guarding = exo.raw.plate
	_beat()


## The heart of a robot goes on beating in his fist, until it blows up.
func _beat() -> void:
	if held.way == &"heart" and held.body is RobotPart:
		(held.body as RobotPart).set_glow(1.3 + 0.5 * sin(Wreck.now * 11.0))


func _hold(dt: float) -> void:
	if holding() == null:
		held = null
		return
	_beat()
	# The fist is full: plate and palm keep out of it, the piece is the shield.
	var down := exo.hands.left == Hands.GUARD
	exo.inp.plate = false
	exo.hands.guard = false
	if state == Is.FREE:
		if down:
			_guarding = true
			exo.slow = minf(exo.slow, lerpf(0.9, 0.62, held.heft))
		elif _guarding and not exo.raw.plate:
			throw_it()
	held.up = move_toward(held.up, 1.0 if down and state == Is.FREE else 0.0, dt / HeldPiece.LEAN)
	held.led = move_toward(held.led, 0.0, dt / HeldPiece.LEAN)


## Winds up; it leaves the hand a few ticks later.
func throw_it() -> void:
	if holding() == null or state != Is.FREE:
		return
	_guarding = false
	_go(Is.THROW)
	exo.eye.push(Vector3(-0.15, 0.0, 0.5), Vector3(0.1, 0.5, 0.3))


func _let_fly() -> void:
	var piece := holding()
	_go(Is.FREE)
	if piece == null:
		held = null
		return
	var eye := exo.eye.eye_now()
	var f := exo.eye.forward()
	# It leaves from in front of the shoulder, never from behind a wall.
	var from := eye + f * 1.1 - exo.eye.basis_now().x * 0.45 - Vector3.UP * 0.1
	var ram := held.kind == HeldPiece.Kind.RAM
	if ram:
		# From his shoulder, and its tip not in the wall that he stands at.
		from = eye + f * 0.6 - exo.eye.basis_now().x * 0.7 - Vector3.UP * 0.5
		var wall := exo.ray(eye, eye + f * (held.reach() + 0.8), Layers.WORLD)
		if not wall.is_empty():
			from -= f * (held.reach() + 0.8 - eye.distance_to(wall.position))
	else:
		var gap := exo.ray(eye, from + f * 0.4, Layers.WORLD)
		if not gap.is_empty():
			from = eye + (gap.position - eye) * 0.4
	var skip: Array[RID] = [piece.get_rid()]
	# What speed he has the way he looks goes into it; what he has to the side does not spoil his aim.
	var fast := lerpf(FAST, SLOW, held.heft) + maxf(exo.velocity.dot(f), 0.0) * 0.6
	var v := _aim(from, fast, skip, piece)
	var spin := exo.eye.basis_now() * (Vector3(2, 16, 0) if held.kind == HeldPiece.Kind.PLATE else Vector3(-11, 3, 0))
	var lies := piece.global_basis
	if held.kind == HeldPiece.Kind.PLATE:
		lies = held.flat(exo.eye.basis_now() * Basis(Vector3.BACK, 0.22))
	elif ram:
		lies = held.spear(v.normalized())
		spin = v.normalized() * 2.0
	piece.global_transform = Transform3D(lies, from - lies * piece.center_of_mass)
	piece.add_collision_exception_with(exo)
	get_tree().create_timer(0.5, false, true).timeout.connect(_solid_again.bind(piece.get_instance_id()))
	GadgetKit.mine(piece, exo)
	GadgetKit.way(piece, held.way, 4.0)
	var kg := held.kg
	PieceFlight.start(piece, exo, held.way)
	held.let_go(v, spin)
	Wreck.pushed(piece, v)
	held = null
	# The arm is at the end of its throw at once, as with the gadgets: what follows is follow-through.
	exo.arms.lead_l(Transform3D.IDENTITY, 0.0, 0.0, true)
	exo.pose_l(&"throw")
	Fx.play(&"magnet_throw", from, clampf(kg / 250.0, 0.6, 2.4), v)
	exo.eye.push(Vector3(0.1, 0, -0.9), Vector3(-0.45, -0.5, -0.35))
	exo.kick(-f * clampf(kg / 450.0, 0.15, 1.6))
	threw.emit(piece, v.length())


## The speed that takes it to what he looks at. A robot or a loose thing that runs is led all the way.
func _aim(from: Vector3, fast: float, skip: Array[RID], piece: Node3D) -> Vector3:
	var hit := GadgetKit.pick(exo, 160.0, Layers.WORLD | Layers.LOOSE | Layers.ROBOTS, 1.3, skip)
	var down := DropIn.aim(exo, hit, from, piece, GadgetKit.gravity(), skip)
	if down != Vector3.INF:
		return down                          # into an open mouth
	if hit.is_empty() or not GadgetKit.moves(hit.collider):
		return GadgetKit.throw_at(exo, from, fast, skip)
	var runs := GadgetKit.speed(hit.collider)
	var goal: Vector3 = hit.position
	for i in 4:
		goal = hit.position + runs * minf(from.distance_to(goal) / fast, 1.5)
	return GadgetKit.lob(from, goal, fast)


func _solid_again(id: int) -> void:
	var b := instance_from_id(id) as PhysicsBody3D
	if b != null and is_instance_valid(exo):
		b.remove_collision_exception_with(exo)


## It has stopped all it could: it breaks out of the hand.
func _use_up(at: Vector3, dir: Vector3) -> void:
	Fx.play(&"robot_part_off", at, 1.0, dir)
	used_up.emit(at)
	_guarding = false
	held.let_go(exo.velocity + dir * 5.0 + Vector3.UP * 3.0, Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 12.0)
	held = null
	if state == Is.THROW:
		_go(Is.FREE)


func _drop() -> void:
	if held != null:
		held.let_go(exo.velocity, Vector3.ZERO)
	held = null
	_guarding = false


# --- what is seen --------------------------------------------------------------------------

## The arms have moved already in this frame (they hang on the eye, which comes first): the piece
## goes where the hand is, and the hand is told where to be in the next one.
func _process(dt: float) -> void:
	match state:
		Is.REACH, Is.PULL:
			_draw_tear()
		Is.FINISH:
			move.lead_hands()
	if holding() == null:
		return
	held.draw(exo.palm_l.global_transform)
	if state == Is.FINISH and move.has_left():
		return      # the move leads the hand, and what is in it comes along
	var to := held.want(exo.eye.turn_rate, dt)
	# Hanging low it goes with the run and the fall of the arm; held up or thrown it is firm.
	var firm := maxf(maxf(held.up, held.back), held.fresh)
	exo.arms.lead_l(to, lerpf(0.86, 1.0, firm), GRIP[held.kind], true)


func _draw_tear() -> void:
	var palm := spot.palm()
	var reached := 1.0 if state == Is.PULL else smoothstep(0.0, REACH_TIME * 0.9, t)
	exo.arms.lead_l(palm, reached, 1.0 if state == Is.PULL else 0.05, false)
	if is_instance_valid(_brace_on):
		exo.arms.lead_r(Seen.at(_brace_on) * _brace, reached, 1.0, false)
