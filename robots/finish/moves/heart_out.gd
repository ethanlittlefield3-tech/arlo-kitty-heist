extends FinishMove
## From behind: the left hand goes in through the back and comes out with its heart. The robot
## stands there for a moment, dark, and falls on its face. The heart is still hot: throw it.

const IN := 0.14
const POP := 0.36
const OUT := 0.56
const FALL := 0.74

var _to := Vector3.BACK
var _axis := Vector3.RIGHT
var _heart: RobotPart
var _place := Transform3D.IDENTITY   ## the heart on the core, as it was
var _back := Vector3.ZERO            ## where the hand goes in, on the core
var _snaps := 0


func _write() -> void:
	title = &"heart_out"
	long = 0.8
	var c := robot.core
	_to = towards()
	_axis = Vector3.UP.cross(_to)
	_heart = weak_spot(_to)
	_back = c.global_transform.affine_inverse() * (Seen.at(_heart) * _heart.center_of_mass) if _heart != null \
		else skin(c, (_to + Vector3.UP * 0.2).normalized())
	var floor_eye := exo.eye.eye_now().y
	key(&"eye", 0.0, exo.eye.eye_now())
	key(&"eye", IN, func() -> Vector3:
		var at := Seen.at(c) * _back + _to * 1.12
		at.y = clampf(at.y + 0.3, floor_eye - 0.3, floor_eye + 1.5)
		return at)
	key(&"eye", OUT, func() -> Vector3:
		var at := Seen.at(c) * _back + _to * 1.7
		at.y = clampf(at.y + 0.35, floor_eye - 0.3, floor_eye + 1.5)
		return at)
	key(&"look", 0.0, on(c, _back))
	key(&"left", 0.0, func() -> Transform3D: return Seen.hand(Seen.at(c) * _back + _to * 0.6, -_to))
	key(&"left", IN, func() -> Transform3D: return Seen.hand(_at_heart(), -_to))
	key(&"grip", 0.0, 0.0)
	key(&"grip", IN + 0.04, 1.0)
	key(&"left", OUT, null)                      # from here on it is a piece in the fist like any other
	var brace := func(back: float) -> Transform3D:
		return Seen.hand(Seen.at(c) * _back + _axis * 0.42 + Vector3.UP * 0.25 + _to * back, -_to)
	key(&"right", 0.05, brace.bind(0.7))
	key(&"right", POP - 0.05, brace.bind(0.08))
	key(&"right", OUT, null)
	beat(IN, _reach_in)
	beat(0.25, _snap)
	beat(POP, func() -> void:
		stroke(Seen.at(c) * _back + _axis * 0.42 + Vector3.UP * 0.25, -_to, 0.5)
		_snap())
	beat(0.47, _snap)
	beat(OUT, _out)
	beat(FALL, _fall)


func _at_heart() -> Vector3:
	return Seen.at(_heart) * _heart.center_of_mass if is_instance_valid(_heart) else Seen.at(robot.core) * _back


func _reach_in() -> void:
	Fx.play(&"glass_break", _at_heart(), 0.7, _to)
	Fx.play(&"grapple_hit", _at_heart(), 1.2, _to)
	Game.hitstop(0.035)
	exo.eye.push(Vector3(0, 0, -0.6), Vector3(-0.2, 0.2, 0.1))


func _snap() -> void:
	_snaps += 1
	Fx.play(&"metal_snap", _at_heart() - _to * 0.2, 0.5 + 0.2 * _snaps, _to)
	Fx.play(&"kite_zap", _at_heart(), 0.5, _to)
	exo.eye.push(Vector3(0, 0.05, 0.3), Vector3(0.15, -0.1, 0.15 if _snaps % 2 == 0 else -0.15))


func _bend(_dt: float) -> void:
	var a := (robot.core.global_basis.inverse() * _axis).normalized()
	var back := puppet.core().basis.inverse() * _to
	var pull := rise(IN, OUT)
	var arch := pull * (1.0 - rise(OUT, OUT + 0.08))
	var fall := rise(OUT + 0.04, FALL + 0.1)
	puppet.lean = Transform3D(Basis(a, 0.3 * arch - 0.75 * fall), back * (0.12 * arch - 0.5 * fall) - Vector3.UP * 0.35 * fall)
	rattle(_axis, -0.55 * arch + 0.35 * sin(t * 47.0) * arch + 0.2 * fall)
	if is_instance_valid(_heart) and not _heart.loose:
		# It comes a hand's width with every cable.
		var far := (0.06 + 0.17 * _snaps) * rise(IN, IN + 0.08) + 0.03 * sin(t * 70.0) * pull
		var out := (_heart.global_basis.inverse() * _to).normalized()
		puppet.bend(_heart, Transform3D(Basis(out, 0.25 * _snaps), out * far))
	glow(lerpf(1.0, 2.4, arch) * (0.7 + 0.3 * sin(t * 60.0)) if t < OUT else 0.0)


func _out() -> void:
	Fx.play(&"robot_part_off", _at_heart(), 1.6, _to)
	Game.hitstop(0.07)
	Game.slowmo(0.4, 0.14)
	exo.eye.push(Vector3(0, 0.1, 1.4), Vector3(0.6, -0.3, 0.4))
	var piece := _loose_heart()
	if piece != null:
		piece.set_meta(&"rip_blast", 150.0)
		var on_it := piece.global_transform.affine_inverse() * Seen.hand(piece.global_transform * piece.center_of_mass, -_to)
		(exo.moves as RipMoves).take(piece, on_it, &"heart")


## The heart as a loose thing: its own part, or a glowing cell when it has none.
func _loose_heart() -> RigidBody3D:
	if is_instance_valid(_heart) and not _heart.loose:
		var s := RipSpot.new()
		s.on = _heart
		s._rest = _heart.rest
		s.at = _heart.center_of_mass
		return s.take_out()
	return null


func _fall() -> void:
	kill(Seen.at(robot.core) * _back, (-_to - Vector3.UP * 0.1).normalized(), 2500.0)
	exo.velocity = _to * 2.0
