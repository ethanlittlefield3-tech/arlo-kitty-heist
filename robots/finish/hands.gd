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

enum Is { FREE, REACH, PULL, THROW }

const STAND := 1.9                 ## metres from the eye to what the hand holds
const STEP_SPEED := 22.0           ## metres a second the suit comes at most
const REACH_TIME := 0.14           ## seconds until the hand closes
const PULL_TIME := 0.3             ## and until the piece is off
const BOLTS: Array[float] = [0.3, 0.58, 0.84]
const AIM := 0.1                   ## radians the crosshair may be off a part
const KEEP := 0.2                  ## seconds an offer stays after the aim has slipped off
const WIND_UP := 0.09              ## seconds from the click to the piece leaving the hand
const FAST := 58.0                 ## metres a second a light piece leaves with
const SLOW := 40.0                 ## and a heavy one

var exo: Exo
var state := Is.FREE
var t := 0.0                       ## seconds in this state
var spot: RipSpot                  ## what the left hand is at
var held: HeldPiece                ## what is in the left fist

var _seen: RipSpot
var _seen_for := 0.0
var _bolt := 0
var _tick := -1
var _guarding := false             ## guard has been down since the piece is in the fist


func _ready() -> void:
	exo = get_parent() as Exo


# --- what `Hands` asks ---------------------------------------------------------------------

func offer(hand: StringName) -> Dictionary:
	if state != Is.FREE:
		return {}
	if holding() != null:
		return {what = Hands.THROW, body = held.body, at = exo.eye.eye_now() + exo.eye.forward() * 3.0, name = ""} if hand == &"right" else {}
	if hand != &"left":
		return {}
	_look()
	if _seen == null:
		return {}
	return {what = Hands.TEAR, body = _seen.on, at = _seen.grip(), name = _seen.title, held = _seen.while_guarding, spot = _seen}


func go(o: Dictionary) -> void:
	match o.what:
		Hands.TEAR:
			spot = o.spot
			_go(Is.REACH)
		Hands.THROW:
			throw_it()


## True while both hands are in it: nothing else may use them.
func busy() -> bool:
	return state == Is.REACH or state == Is.PULL or state == Is.THROW


## What is in the left fist, or null.
func holding() -> RigidBody3D:
	return held.body if held != null and is_instance_valid(held.body) else null


# --- what the exo calls --------------------------------------------------------------------

func tick(dt: float) -> bool:
	t += dt
	_seen_for -= dt
	match state:
		Is.REACH:
			return _reach(dt)
		Is.PULL:
			return _pull(dt)
		Is.THROW:
			held.back = clampf(t / WIND_UP, 0.0, 1.0)
			if t >= WIND_UP:
				_let_fly()
	if held != null:
		_hold(dt)
	return false


## Nobody can hurt the pilot while he has both hands in a robot, and what is in his fist stops
## what comes from the front until it is used up.
func eat(h: Hit, dir: Vector3) -> bool:
	if state == Is.REACH or state == Is.PULL:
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
	_drop()
	_go(Is.FREE)


func _go(s: Is) -> void:
	state = s
	t = 0.0
	_bolt = 0


# --- finding something to tear off ---------------------------------------------------------

## What the crosshair is on, or was a moment ago. Asked many times a tick, looked for once.
func _look() -> void:
	var now := Engine.get_physics_frames()
	if _tick == now:
		return
	_tick = now
	var found := _find()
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
		var off := maxf(f.angle_to(to) - atan2(GadgetKit.half(part).length() * 0.6, to.length()), 0.0)
		if off < least:
			least = off
			best = part
	return RipSpot.of_part(best, eye) if best != null else null


# --- tearing -------------------------------------------------------------------------------

func _reach(dt: float) -> bool:
	if not spot.alive():
		reset()
		return false
	_hang_on(dt, maxf(REACH_TIME - t, dt))
	if t >= REACH_TIME:
		_go(Is.PULL)
		spot.grab()
		took_hold.emit(spot)
		Fx.play(&"grapple_hit", spot.grip(), 1.2, -spot.pull_way())
		Game.hitstop(0.03)
		exo.eye.push(Vector3(0, 0, -0.5), Vector3(-0.2, 0.15, 0.1))
	return true


func _pull(dt: float) -> bool:
	if not spot.alive():
		reset()
		return false
	_hang_on(dt, 0.06)
	var k := clampf(t / PULL_TIME, 0.0, 1.0)
	# It gives a little with every bolt, not evenly.
	spot.draw_out(k * k * 0.5 + 0.5 * _bolt / float(BOLTS.size()), k * 0.45)
	if _bolt < BOLTS.size() and k >= BOLTS[_bolt]:
		_bolt += 1
		Fx.play(&"metal_snap", spot.grip() - spot.pull_way() * 0.4, 0.5 + 0.2 * _bolt, spot.pull_way())
		exo.eye.push(Vector3(0, 0.05, 0.25), Vector3(0.12, -0.1, 0.12 * (1 if _bolt % 2 == 0 else -1)))
	if t >= PULL_TIME:
		_tear()
	return true


func _tear() -> void:
	var from := spot.on
	var way := spot.pull_way()
	var at := spot.grip()
	var called := spot.way
	var piece := spot.come_off(exo)
	var in_it := spot.in_piece()
	spot = null
	_go(Is.FREE)
	take(piece, in_it, called)
	Fx.play(&"robot_part_off", at, 1.4, way)
	Game.hitstop(0.065)
	exo.eye.push(Vector3(0, 0.1, 1.5), Vector3(0.7, -0.35, 0.5))
	exo.kick((way + Vector3.UP * 0.25).normalized() * 3.0)
	if not exo.on_foot:
		exo.air_jumps = exo.tune.air_jumps
	tore_off.emit(piece, from)


## Holds the suit an arm's length from the grip, on foot or in the air, wherever that goes.
func _hang_on(dt: float, within: float) -> void:
	var g := spot.grip()
	var away := exo.eye.eye_now() - g
	away.y *= 0.5
	if away.length() < 0.1:
		away = -exo.eye.forward()
	var eye := g + away.normalized() * STAND
	var to := eye - exo.eye.eye_now()
	exo.velocity = spot.velocity() + (to / maxf(within, dt)).limit_length(STEP_SPEED)
	exo.move_and_slide()


# --- the piece in the fist -----------------------------------------------------------------

## Puts a loose thing into the left fist, held at `at` (in its own space).
func take(piece: RigidBody3D, at: Vector3, called: StringName = &"torn") -> void:
	_drop()
	held = HeldPiece.new()
	held.way = called
	held.take(piece, at, exo.cam.global_transform)
	_guarding = exo.raw.plate


func _hold(dt: float) -> void:
	if holding() == null:
		held = null
		return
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
	var gap := exo.ray(eye, from + f * 0.4, Layers.WORLD)
	if not gap.is_empty():
		from = eye + (gap.position - eye) * 0.4
	var skip: Array[RID] = [piece.get_rid()]
	var fast := lerpf(FAST, SLOW, held.heft)
	var goal := GadgetKit.far_point(exo, 160.0, skip)
	var v := GadgetKit.lob(from, goal, fast) + exo.velocity * 0.25
	var spin := exo.eye.basis_now() * (Vector3(0, 16, 0) if held.kind == HeldPiece.Kind.PLATE else Vector3(-11, 3, 0))
	piece.global_transform = Transform3D(piece.global_basis, from - piece.global_basis * piece.center_of_mass)
	piece.add_collision_exception_with(exo)
	get_tree().create_timer(0.5, false, true).timeout.connect(_solid_again.bind(piece.get_instance_id()))
	GadgetKit.mine(piece, exo)
	GadgetKit.way(piece, held.way, 4.0)
	var kg := held.kg
	PieceFlight.start(piece, exo, held.way)
	held.let_go(v, spin)
	GadgetKit.no_crash(piece, v)
	held = null
	Fx.play(&"magnet_throw", from, clampf(kg / 250.0, 0.6, 2.4), v)
	exo.eye.push(Vector3(0.1, 0, -0.9), Vector3(-0.45, -0.5, -0.35))
	exo.kick(-f * clampf(kg / 450.0, 0.15, 1.6))
	threw.emit(piece, v.length())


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


func _process(dt: float) -> void:
	if holding() != null:
		held.draw(exo.cam.global_transform, exo.eye.turn_rate, dt)
