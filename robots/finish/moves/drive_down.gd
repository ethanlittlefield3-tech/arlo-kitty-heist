extends FinishMove
## From above: both feet on its shoulders, the pile straight down through the neck. It folds up
## under him and he jumps off what is left.

const KNEEL := 1.25                  ## metres of the eye over the neck: he crouches on it
const LAND := 0.12
const STROKE := 0.32
const OFF := 0.54

var _top: RobotPart
var _neck := Vector3.ZERO            ## on the core
var _side := Vector3.RIGHT


func _write() -> void:
	title = &"drive_down"
	long = 0.6
	var c := robot.core
	_top = top_part()
	_side = exo.eye.basis_now().x
	_neck = c.global_transform.affine_inverse() * (_top.global_transform * skin(_top, Vector3.UP))
	var over_ := func(high: float) -> Vector3:
		return Seen.at(c) * _neck + Vector3.UP * (KNEEL + high) - exo.facing() * 0.5
	key(&"eye", 0.0, exo.eye.eye_now())
	key(&"eye", LAND, over_.bind(0.0))
	key(&"eye", STROKE - 0.08, over_.bind(0.12))
	key(&"eye", STROKE + 0.04, over_.bind(-0.45))
	key(&"look", 0.0, func() -> Vector3: return Seen.at(c) * _neck)
	key(&"left", 0.0, func() -> Transform3D: return Seen.hand(_hold() + Vector3.UP * 0.4, Vector3.DOWN, exo.facing()))
	key(&"left", LAND + 0.04, func() -> Transform3D: return Seen.hand(_hold(), Vector3.DOWN, exo.facing()))
	key(&"grip", 0.0, 0.0)
	key(&"grip", LAND + 0.05, 1.0)
	var tip := func(high: float) -> Transform3D:
		return Seen.hand(Seen.at(c) * _neck + Vector3.UP * high + _side * 0.05, Vector3.DOWN, exo.facing())
	key(&"right", 0.02, tip.bind(1.0))
	key(&"right", STROKE - 0.08, tip.bind(0.7))
	key(&"right", STROKE, tip.bind(0.0))
	key(&"left", OFF, null)
	key(&"right", OFF, null)
	beat(0.01, throw_in.bind(on(c, _neck)))
	beat(LAND, func() -> void:
		Fx.play(&"crash", Seen.at(c) * _neck, 1.2, Vector3.UP)
		exo.eye.land(9.0)
		Game.hitstop(0.03))
	beat(STROKE, func() -> void:
		stroke(Seen.at(c) * _neck, Vector3.DOWN, 1.0)
		glow(3.0)
		Game.slowmo(0.4, 0.12))
	beat(OFF, _leap_off)


func _hold() -> Vector3:
	var p := _top if is_instance_valid(_top) and _top != robot.core else robot.core
	return Seen.at(p) * skin(p, (Vector3.UP * 0.7 - _side).normalized())


func _bend(_dt: float) -> void:
	var land := knock(LAND, 14.0)
	var sink := rise(STROKE, OFF + 0.05)
	sway(Transform3D(Basis.IDENTITY, puppet.core().basis.inverse() * Vector3.DOWN * (0.12 * land + 0.1 * rise(LAND, LAND + 0.1) + 0.8 * sink)))
	rattle(_side, 0.3 * land + 0.9 * knock(STROKE, 7.0))


func _leap_off() -> void:
	kill(Seen.at(robot.core) * _neck, Vector3.DOWN, 2000.0)
	exo._leave_floor()
	leave(exo.wish * 5.0 + Vector3.UP * 11.0)
	exo.jumped.emit(&"pile")
	exo.eye.push(Vector3(0, -0.8, 0), Vector3(-0.5, 0, 0))
