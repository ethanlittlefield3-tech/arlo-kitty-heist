class_name BalloonistMotion
extends FlyerMotion
## The Balloonist: a cab on ropes. It sways under its bag, and when that is gone nothing holds it up:
## it drops like a stone, and its hands grab at the air until its power is out.

var cab: Balloonist
var _gone := 0.0


func _setup() -> void:
	super()
	cab = robot as Balloonist
	spins = false
	idle = 0.0
	body_hz = 0.7
	body_damp = 0.25
	for id: StringName in [&"fan_l", &"fan_r"]:
		var j := joint(id)
		j.gives = 0.5
		j.swings = 0.6
		j.tune(4.0, 0.3)


## The cab swings a little under the bag, about the place where the ropes meet, never the same twice.
func _more(dt: float) -> void:
	super(dt)
	carry_turn = Vector3(sin(_t * 0.93) + 0.5 * sin(_t * 1.61), 0.0, sin(_t * 0.71 + 1.0) + 0.5 * sin(_t * 1.37)) * 0.022
	carry = -carry_turn.cross(Balloonist.PIVOT - _pivot)


func dying(dt: float) -> void:
	_gone += dt
	cab._t += dt
	var wild := 1.0 - smoothstep(0.7, 1.5, _gone)
	var up := cab.core.global_basis.orthonormalized().inverse() * (-cab.core.linear_velocity).normalized()
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var grab := Vector3(s * (1.9 + 0.5 * sin(_gone * 13.0 + i * 2.0)), 1.2 + 0.6 * cos(_gone * 11.0 + i), -0.9)
		var loose := Vector3(s * 1.62, 0.18, -0.12) + (up + Vector3(s * 0.25, 0.0, -0.1)).normalized() * 2.6
		cab._hands[i] = cab._hands[i].lerp(loose.lerp(grab, wild), 1.0 - exp(-dt * lerpf(5.0, 14.0, wild)))
		cab._reach(i, cab._hands[i])
	cab._pupil.position = Balloonist.EYE + Vector3(cos(_gone * 9.0), sin(_gone * 9.0), 0.0) * 0.17 * wild
	for i in cab._props.size():
		if is_instance_valid(cab._props[i]):
			cab._props[i].rotate_object_local(Vector3.FORWARD, dt * 14.0 * wild)
