extends FinishMove
## From the front: the left hand has it by the collar and drags it down, the pile goes in twice,
## the second time all the way.

const GRAB := 0.13
const FIRST := 0.34
const SECOND := 0.57
const OFF := 0.7

var _to := Vector3.BACK
var _axis := Vector3.RIGHT
var _chest := Vector3.ZERO
var _collar := Vector3.ZERO


func _write() -> void:
	title = &"through"
	long = 0.8
	var c := robot.core
	_to = towards()
	_axis = Vector3.UP.cross(_to)
	var weak := weak_spot(_to)
	_chest = c.global_transform.affine_inverse() * (weak.global_transform * weak.center_of_mass) if weak != null \
		else skin(c, (_to + Vector3.UP * 0.15).normalized())
	_collar = skin(c, (_to + Vector3.UP * 0.9 + _axis * -0.35).normalized())
	var floor_eye := exo.eye.eye_now().y
	var eye := func() -> Vector3:
		var at := Seen.at(c) * _chest + _to * 1.25
		at.y = clampf(at.y + 0.3, floor_eye - 0.3, floor_eye + 1.5)
		return at
	key(&"eye", 0.0, exo.eye.eye_now())
	key(&"eye", GRAB, eye)
	key(&"eye", SECOND, func() -> Vector3: return (eye.call() as Vector3) - _to * 0.15)
	key(&"look", 0.0, on(c, _chest))
	var right := exo.eye.basis_now().x
	key(&"left", 0.0, func() -> Transform3D: return Seen.hand(Seen.at(c) * _collar + _to * 0.5, -_to))
	key(&"left", GRAB, func() -> Transform3D: return Seen.hand(Seen.at(c) * _collar + _to * 0.06, (-_to + Vector3.DOWN * 0.6).normalized()))
	key(&"grip", 0.0, 0.0)
	key(&"grip", GRAB, 1.0)
	var tip := func(back: float) -> Transform3D:
		var at := Seen.at(c) * _chest
		return Seen.hand(at + _to * back + right * 0.05, -_to)
	key(&"right", GRAB, tip.bind(0.75))
	key(&"right", FIRST - 0.06, tip.bind(0.12))
	key(&"right", FIRST + 0.05, tip.bind(0.2))
	key(&"right", SECOND - 0.1, tip.bind(0.55))
	key(&"right", SECOND, tip.bind(0.0))
	key(&"left", OFF, null)
	key(&"right", OFF + 0.03, null)
	beat(GRAB, _grab)
	beat(FIRST, func() -> void: stroke(Seen.at(c) * _chest, -_to, 0.45))
	beat(SECOND, func() -> void:
		stroke(Seen.at(c) * _chest, -_to, 1.0)
		glow(3.0)
		Game.slowmo(0.4, 0.14))
	beat(OFF, _throw_off)


func _grab() -> void:
	Fx.play(&"grapple_hit", Seen.at(robot.core) * _collar, 1.4, _to)
	Fx.play(&"metal_groan", robot.center(), 0.7, _to)
	Game.hitstop(0.035)
	exo.eye.push(Vector3(0, -0.1, -0.6), Vector3(-0.25, 0.1, 0.2))


func _bend(_dt: float) -> void:
	var a := (robot.core.global_basis.inverse() * _axis).normalized()
	var down := rise(GRAB, GRAB + 0.17)
	var one := knock(FIRST)
	var two := knock(SECOND, 6.0)
	var back := puppet.core().basis.inverse() * _to
	var under := puppet.core().basis.inverse() * Vector3.UP
	puppet.lean = Transform3D(Basis(a, 0.40 * down - 0.2 * one - 0.35 * two),
		back * (0.3 * down - 0.16 * one - 0.4 * two) - under * 0.3 * down)
	rattle(_axis, 0.25 * down + 0.5 * one + 0.9 * two)


func _throw_off() -> void:
	kill(Seen.at(robot.core) * _chest, (-_to + Vector3.UP * 0.25).normalized(), 9000.0)
	exo.velocity = _to * 4.5 + Vector3.UP * 2.5
	exo.eye.push(Vector3(0, 0.1, 1.2), Vector3(0.6, 0.0, 0.2))
