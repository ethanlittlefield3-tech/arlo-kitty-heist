class_name HornetMotion
extends FlyerMotion
## The Hornet's own weight in what it does: its rotors turn toward where it wants to go before the
## body follows, its gun kicks it about, it holds its breath while it aims and hangs its tail while
## the gun cools. Dead, two of its rotors burst off and the others run down.

const PODS: Array[StringName] = [&"PodFL", &"PodFR", &"PodBL", &"PodBR"]

var bee: Hornet
var _shots := 0
var _rockets := 0
var _aim := 0.0
var _tired := 0.0
var _gone := 0.0                       # seconds since it died
var _bursts: Array[StringName] = []


func _setup() -> void:
	super()
	bee = robot as Hornet
	for id in PODS:
		var j := joint(id)
		j.gives = 0.35
		j.swings = 0.25
		j.most = 0.34
		j.hangs = 0.35
		j.tune(4.6, 0.42)
	var gun := joint(&"Turret")
	gun.gives = 0.7
	gun.swings = 0.6
	gun.most = 0.5
	gun.tune(4.0, 0.36)
	joint(&"Battery").still = true


func _more(dt: float) -> void:
	super(dt)
	if bee.dead:
		return
	# The rotors lead: they tilt the way it wants to go.
	var b := bee.core.global_basis.orthonormalized()
	var want := ((bee.want_vel - bee.core.linear_velocity) * b).limit_length(14.0) if bee.stun_left <= 0.0 and not bee.is_hauled else Vector3.ZERO
	var tilt := Vector3(want.z, 0.0, -want.x) * 0.020
	var turn := clampf(bee.core.angular_velocity.y, -2.0, 2.0) * 0.07
	for id in PODS:
		var j := joint(id)
		if j.part:
			# To turn, those on one side lean forward and those on the other back.
			j.aims = tilt + Vector3(turn * signf(j.part.rest.origin.x), 0.0, 0.0)
	_aim = move_toward(_aim, 1.0 if bee.doing == Hornet.Do.AIM else 0.0, dt * (1.6 if bee.doing == Hornet.Do.AIM else 6.0))
	_tired = move_toward(_tired, 1.0 if bee.doing == Hornet.Do.COOL else 0.0, dt * 2.6)
	# It takes aim: nose down over its gun, quite still, and then it trembles.
	var breath := sin(_t * 5.2)
	carry_turn = Vector3(-0.11 * smoothstep(0.0, 0.7, _aim) + _tired * (0.10 + 0.035 * breath), 0.0, 0.0)
	carry = Vector3(0.0, -0.10 * _aim - _tired * (0.16 + 0.05 * breath), 0.0)
	if _aim > 0.5:
		shiver((_aim - 0.5) * 0.9)
	if bee.shots_fired != _shots:
		_shots = bee.shots_fired
		var back := -bee.gun_dir()
		kick(&"Turret", back * 0.045, bee.core.global_basis.x * 0.05)
		kick(&"core", back * 0.012, bee.core.global_basis.x * 0.010)
	if bee.rockets_fired != _rockets:
		_rockets = bee.rockets_fired
		var side := 1.0 if _rockets % 2 == 1 else -1.0
		kick(&"core", bee.core.global_basis.z * 0.12, bee.core.global_basis * Vector3(0.05, side * 0.05, side * 0.10))


## Two rotors burst off, the others howl and run down, the gun swings loose.
func dying(dt: float) -> void:
	if _gone == 0.0:
		var left: Array[StringName] = PODS.filter(func(id: StringName) -> bool: return bee.has(id))
		left.shuffle()
		_bursts = left.slice(0, mini(2, left.size() - 1))
	var was := _gone
	_gone += dt
	for i in _bursts.size():
		var at := 0.05 + 0.42 * i
		if was <= at and _gone > at and bee.has(_bursts[i]):
			var p := bee.part(_bursts[i])
			var out := (p.global_position - bee.core.global_position).normalized()
			Fx.play(&"robot_part_off", p.global_position, 1.0, out)
			p.break_off((out * 7.0 + Vector3.UP * 5.0) * p.mass)
	for i in 4:
		bee._spin[i] = move_toward(bee._spin[i], 0.0, dt * (0.35 + 0.2 * i))
	bee._pitch = lerpf(bee._pitch, -1.2 + 0.5 * sin(_gone * 7.0), 1.0 - exp(-4.0 * dt))
	bee._yaw += sin(_gone * 3.1) * 4.0 * dt
	if bee.has(&"Turret"):
		bee._turret.goal = bee._turret.goal * Transform3D(Basis(Vector3.UP, bee._yaw), Vector3.ZERO)
		bee._pitcher.rotation.x = bee._pitch
	bee._hatch.rotation.x = -1.3 * minf(_gone * 5.0, 1.0) * (0.8 + 0.2 * sin(_gone * 19.0))
