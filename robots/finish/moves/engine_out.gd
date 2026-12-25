extends "res://robots/finish/moves/truck_end.gd"
## The Hive Truck's own end from the front: he lands on its plow, rips the grille away, gets hold of
## the engine and tears it out by its cables, the pile set against the frame. Off he goes with it:
## it is hot, and bursts where he throws it. What it was in burns out behind it.

const NEAR := 7.0                    ## metres from the eye to its grille, one leap
const NOSE := Vector3(0, 2.3, -4.8)
const RIP := 0.17                    ## seconds from the hand closing on the grille to that being gone
const IN := 0.13                     ## and to the hand on the engine
const PULL := 0.28                   ## and to the engine out of it
const HOT := 260.0                   ## points of harm it bursts with
const WIDE := 7.0                    ## metres round
const BURN := 0.32                   ## seconds after his leap the truck goes up

var _go := 0.2
var _bare := 0.0                     ## the grille is gone
var _in := 0.0                       ## his hand is on the engine
var _out := 0.0                      ## it is out
var _grille: RobotPart
var _engine: RobotPart
var _first: RipSpot                  ## his hold on the grille
var _then: RipSpot                   ## and on the engine
var _cords: RipCords
var _snaps := 0


static func at_hand(r: Robot, who: Exo) -> Vector3:
	var l := he_is_at(r, who)
	if not l.is_finite() or l.z > 1.2 or not r.has(&"engine") or l.distance_to(NOSE) > NEAR:
		return Vector3.INF
	return space(r) * NOSE


func _write() -> void:
	title = &"engine"
	tail = BURN + 0.3
	_grille = robot.part(&"grille") if robot.has(&"grille") else null
	_engine = robot.part(&"engine")
	_go = leap(Vector3(0.12, 2.95, -6.05), Vector3(2.7, 2.5, -5.9), Vector3(0, 5.0, -5.6))
	var thrown := hands().holding() != null
	_bare = _go if thrown or _grille == null else _go + RIP
	_in = _bare + IN
	_out = _in + PULL
	key(&"eye", _go, at(0.12, 2.95, -6.05))
	key(&"eye", _bare, at(0.15, 3.0, -6.2))
	key(&"eye", _in, at(0.1, 2.95, -5.75))
	key(&"eye", _out, at(0.18, 3.1, -6.45))
	key(&"look", 0.0, at(0, 2.35, -4.7))
	key(&"look", _in, at(-0.05, 2.35, -4.5))
	key(&"look", _out, at(-0.05, 2.4, -4.9))
	if thrown:
		beat(0.02, throw_in.bind(at(NOSE.x, NOSE.y, NOSE.z), true))
		beat(minf(0.03 + EATEN, _go), _knock_in)
	elif _grille != null:
		_grille_keys()
	_engine_keys()


func _grille_keys() -> void:
	_first = RipSpot.new()
	_first.on = _grille
	_first.at = Vector3(0, 0.3, -0.1)
	_first.out = Vector3.FORWARD
	_first.by_the_edge(_grille.global_transform, space(robot) * Vector3(0.12, 2.95, -6.05))
	var palm := _first.palm
	key(&"left", 0.0, func() -> Transform3D:
		var p: Transform3D = palm.call()
		return p.translated(p.basis.y * 0.4))
	key(&"left", _go, palm)
	key(&"left", _bare - 0.01, palm)
	key(&"left", _bare + 0.05, func() -> Transform3D:
		# Flung away over his left shoulder.
		return space(robot) * Transform3D(Basis.looking_at(Vector3(0.7, 0.3, 0.6), Vector3.UP), Vector3(0.95, 3.0, -5.5)))
	beat(_go, _take_grille)
	beat(_go + RIP * 0.55, _snap)
	beat(_bare, _grille_off)


func _engine_keys() -> void:
	var on_it := func(back: float) -> Transform3D:
		var e := Seen.at(_engine)
		return Seen.hand(e * Vector3(0.12, 0.3, -0.45 - back), e.basis.z, (e.basis.y - e.basis.x * 0.3).normalized())
	if _keys.has(&"left"):
		key(&"left", _in - 0.05, on_it.bind(0.25))
	else:
		key(&"left", maxf(_bare - 0.06, 0.03 + EATEN), on_it.bind(0.5))
	key(&"left", _in, on_it.bind(0.0))
	key(&"left", _out, null)
	key(&"grip", 0.0, 0.0)
	key(&"grip", _go, 1.0)
	key(&"grip", _bare, 1.0)
	key(&"grip", _bare + 0.05, 0.0)
	key(&"grip", _in - 0.02, 0.0)
	key(&"grip", _in + 0.03, 0.8)
	# The pile finds a hold on the frame beside it, and pushes.
	var brace := func(back: float) -> Transform3D:
		return Seen.hand(space(robot) * Vector3(-0.98, 2.62, -4.72 - back), space(robot).basis * Vector3(-0.12, -0.1, 1).normalized())
	key(&"right", _go * 0.6, brace.bind(0.5))
	key(&"right", _go + 0.03, brace.bind(0.0))
	key(&"right", _out, brace.bind(0.0))
	key(&"right", _out + 0.05, null)
	beat(_in, _take_engine)
	for k: float in [0.3, 0.55, 0.8]:
		beat(_in + PULL * k, _snap)
	beat(_out, _torn)
	long = _out + 0.08
	beat(_out + 0.06, _leave)
	beat(_out + 0.06 + BURN, _burn)


# --- what happens --------------------------------------------------------------------------

func _take_grille() -> void:
	_first.grab()
	_cords = _first.tie()
	Fx.hit(_first.grip(), -space(robot).basis.z, 1.2, &"metal")
	Fx.play(&"land", space(robot) * Vector3(0, 1.6, -5.2), 0.3)
	Game.hitstop(0.03)
	exo.eye.push(Vector3(0, -0.25, -0.3), Vector3(-0.3, 0.1, 0.1))


func _grille_off() -> void:
	_cut()
	var where := _first.grip()
	var piece := _first.take_out()
	piece.linear_velocity = space(robot).basis * Vector3(9.0, 5.0, -7.0)
	piece.angular_velocity = space(robot).basis * Vector3(-4.0, 11.0, 3.0)
	piece.add_collision_exception_with(exo)
	Fx.play(&"robot_part_off", where, 1.0, -space(robot).basis.z)
	Game.hitstop(0.03)
	exo.eye.push(Vector3(0, 0.05, 0.5), Vector3(0.2, 0.35, 0.3))


## What he had in his fist has gone through it.
func _knock_in() -> void:
	if _grille == null or _grille.loose:
		return
	_grille.break_off(space(robot).basis * Vector3(5.0, 6.0, -8.0) * _grille.mass)
	Fx.play(&"robot_part_off", space(robot) * NOSE, 1.4, -space(robot).basis.z)


func _take_engine() -> void:
	_then = RipSpot.new()
	_then.on = _engine
	_then.at = Vector3(0, 0.2, -0.5)
	_then.out = Vector3(0, 0.25, -1).normalized()
	_then.draw_most = 0.75
	_then.grab()
	_cords = _then.tie()
	Fx.hit(_then.grip(), -space(robot).basis.z, 1.2, &"metal")
	Fx.play(&"truck_jam", _then.grip(), 0.8, -space(robot).basis.z)
	Game.hitstop(0.035)
	exo.eye.push(Vector3(0, -0.05, -0.6), Vector3(-0.2, 0.2, 0.1))


func _snap() -> void:
	_snaps += 1
	Fx.play(&"metal_snap", _cords.snap() if is_instance_valid(_cords) else space(robot) * NOSE, 0.6 + 0.2 * _snaps, -space(robot).basis.z)
	exo.eye.push(Vector3(0, 0.05, 0.35), Vector3(0.15, -0.1, 0.15 if _snaps % 2 == 0 else -0.15))


func _torn() -> void:
	_cut()
	var where := _then.grip()
	var piece := _then.take_out()
	piece.set_meta(&"rip_blast", HOT)
	piece.set_meta(&"rip_wide", WIDE)
	var on_it := piece.global_transform.affine_inverse() * exo.palm_l.global_transform
	hands().take(piece, on_it, &"engine")
	Fx.play(&"robot_part_off", where, 2.2, -space(robot).basis.z)
	Fx.play(&"truck_jam", where, 1.6, -space(robot).basis.z)
	Game.hitstop(0.07)
	Game.slowmo(0.4, 0.14)
	exo.eye.push(Vector3(0, 0.1, 1.5), Vector3(0.7, -0.35, 0.45))
	flash(0.6)


func _leave() -> void:
	keep_apart(0.8)
	seal()
	exo._leave_floor()
	leave(space(robot).basis * Vector3(0.5, 0, -11.5) + Vector3.UP * 4.2)
	exo.eye.push(Vector3(0, -0.2, 0.9), Vector3(0.4, 0.0, 0.1))
	key(&"look", t, at(0, 2.3, -4.0))


func _burn() -> void:
	if not is_instance_valid(robot) or robot.dead or not is_instance_valid(robot.core):
		return
	var where := space(robot) * Vector3(0, 2.4, -4.3)
	Fx.play(&"truck_burst", where, 1.8, Vector3.UP)
	Game.slowmo(0.4, 0.14)
	kill(where, space(robot).basis.z, 2500.0)


func _cut() -> void:
	if is_instance_valid(_cords):
		_cords.finish()
	_cords = null


# --- how it is bent ------------------------------------------------------------------------

func _bend(_dt: float) -> void:
	var nose := 0.035 * knock(_go, 7.0) - 0.03 * rise(_in, _out) * (1.0 - rise(_out, _out + 0.05)) + 0.05 * knock(_out, 7.0)
	puppet.lean = Transform3D(Basis(Vector3.RIGHT, -nose), Vector3(0, -0.06 * knock(_go, 8.0), 0))
	if _first != null and t >= _go and t < _bare:
		var k := (t - _go) / RIP
		_first.draw_out(k * k, 0.0)
	if _then != null and t < _out:
		var k := (t - _in) / PULL
		_then.draw_out(clampf(k * k * 0.45 + 0.55 * (_snaps - (1 if _first != null else 0)) / 3.0, 0.0, 1.0), 0.35 * k + 0.05 * sin(t * 60.0))
	glow((1.0 + 1.5 * rise(_bare, _out)) * (0.7 + 0.3 * sin(t * 57.0)) if t < _out else 0.15)


func stop() -> void:
	if over:
		return
	super()
	_cut()
	for s: RipSpot in [_first, _then]:
		if s != null and is_instance_valid(s.on) and not (s.on as RobotPart).loose:
			s.let_go()
