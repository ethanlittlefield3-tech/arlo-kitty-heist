class_name RobotFall
extends RefCounted
## How a robot goes down, before it comes apart. On the ground its legs give way, it tips over the
## way it was struck and crashes. One on tracks or wheels is thrown up by what bursts inside it and
## comes down on its belly. In the air it loses its lift, spins out and breaks up on what it hits.
## One that hangs on the grapple or was thrown flies on as a dead weight.
##
## The robot is dead from the first moment: nobody has to wait for this, it is only what it looks
## like. What it falls on is crushed all the same.

signal crashed(at: Vector3, speed: float)

enum Phase { BUCKLE, TIP, LIE, TUMBLE, SPIN, HOP, DONE }

const G := 12.0                    ## m/s², a little more than real: big things look slow
const LONGEST := 5.0               ## seconds, then it comes apart wherever it is

var robot: Robot
var phase := Phase.BUCKLE
var way := Vector3.FORWARD         ## which way it goes over, flat
var t := 0.0
var _in := 0.0                     # seconds in this phase
var _high := 1.0                   # metres from the ground to its middle
var _turn := 0.0                   # rad/s it tips with
var _axis := Vector3.RIGHT
var _foot := Vector3.ZERO          # the place on the ground it tips over
var _by: Node
var _hit := {}                     # what it has crushed already
var _spin := 1.0
var _smoke: RefCounted
var _touch := 0.0                  # m/s of the hardest contact in this tick
var _touch_at := Vector3.ZERO
var _held := {}                    # RobotPart -> how it was held when it died, on what holds it
var _slapped := 0.0                # seconds since one end of it came down


static func start(r: Robot, hit: Hit) -> RobotFall:
	var f := RobotFall.new()
	f.robot = r
	f._begin(hit)
	return f


func _begin(hit: Hit) -> void:
	var core := robot.core
	_by = hit.by if hit and is_instance_valid(hit.by) else null
	way = hit.dir if hit else Vector3.ZERO
	way.y = 0.0
	if way.length() < 0.2:
		way = -core.global_basis.z * (1.0 if randf() > 0.4 else -1.0)
		way.y = 0.0
	way = way.normalized()
	_axis = Vector3.UP.cross(way).normalized()
	_spin = 1.0 if randf() > 0.5 else -1.0
	robot.touched.connect(_on_touched)
	for p in robot.parts:
		p.set_flash(0.0)
		if p.holder:
			_held[p] = p.holder.goal.affine_inverse() * p.goal
	core.angular_damp = 0.4
	core.linear_damp = 0.0
	var walks := robot.react == null or robot.react.walks
	if robot.is_hauled or robot.flung:
		_go(Phase.TUMBLE)
	elif robot.motion.rolls:
		_go(Phase.HOP)
	elif walks:
		_go(Phase.BUCKLE)
	else:
		_smoke = Fx.loop(&"robot_burn", core, core.center_of_mass)
		if robot.motion.spins:
			_go(Phase.SPIN)
		else:
			_go(Phase.TUMBLE)
			core.angular_velocity = core.angular_velocity * 0.5 + _axis * randf_range(1.6, 2.6) + core.global_basis.y * _spin * 0.8


func _go(to: Phase) -> void:
	phase = to
	_in = 0.0
	var core := robot.core
	match to:
		Phase.BUCKLE:
			core.gravity_scale = 0.0
			core.linear_velocity *= 0.4
			_high = clampf((core.global_transform * core.center_of_mass - _ground_under()).y, 0.6, 12.0)
		Phase.TIP:
			_foot = _ground_under() - way * minf(robot.size, 2.0) * 0.25
			_turn = 0.45
		Phase.LIE, Phase.TUMBLE:
			core.gravity_scale = G / 9.8
		Phase.SPIN:
			core.gravity_scale = 0.75
		Phase.HOP:
			core.gravity_scale = G / 9.8
			var up := clampf(4.6 * pow(8000.0 / maxf(robot.mass_total, 500.0), 0.12), 3.4, 5.4)
			core.linear_velocity = core.linear_velocity * 0.6 + way * 1.2 + Vector3.UP * up
			core.angular_velocity = core.angular_velocity * 0.4 + _axis * 0.8 + core.global_basis.z * _spin * 0.6
			# The light things on it are blown off.
			for p: RobotPart in robot.parts.duplicate():
				if p != core and not p.loose and p.breaks and p.mass < robot.mass_total * 0.03 and randf() < 0.5:
					var off := (p.global_position - core.global_position).normalized()
					p.break_off((off * randf_range(2.0, 5.0) + Vector3.UP * randf_range(4.0, 8.0)) * p.mass)


## One tick. False when it is over and the robot is in pieces.
func tick(dt: float) -> bool:
	if phase == Phase.DONE:
		return false
	t += dt
	_in += dt
	_touch = 0.0
	var core := robot.core
	if not is_instance_valid(core):
		phase = Phase.DONE
		return false
	for p in robot.parts.duplicate():
		p.measure(dt)
	match phase:
		Phase.BUCKLE: _buckle(core, dt)
		Phase.TIP: _tip(core, dt)
		Phase.LIE: _lie(core)
		Phase.TUMBLE: _tumble()
		Phase.SPIN: _spin_out(core, dt)
		Phase.HOP: _hop(core)
	if phase == Phase.DONE or t > LONGEST:
		_come_apart(1.5)
		return false
	if phase in [Phase.LIE, Phase.TUMBLE]:
		robot._feel(dt)
	var next := robot._core_next(dt)
	# What it held up sinks to where it hangs by itself.
	var gone := smoothstep(0.0, 0.5, t)
	for p in robot.parts:
		if p.holder == null:
			p.goal = next
		elif gone < 1.0 and _held.has(p):
			p.goal = p.holder.goal * (_held[p] as Transform3D).interpolate_with(p.rest, gone)
		else:
			p.goal = p.holder.goal * p.rest
	if phase in [Phase.BUCKLE, Phase.TIP] and robot.motion.legs.is_valid():
		robot.motion.legs.call()
	robot.motion.dying(dt)
	robot.motion.apply(dt)
	for p in robot.parts.duplicate():
		if not p.loose:
			p.follow(dt)
		p.set_glow(robot.glow)
	robot.global_transform = Transform3D(core.global_basis.orthonormalized(), core.global_position)
	return true


# ------------------------------------------------------------ on the ground

## The power goes: it sways, its head sinks, one knee gives and then the other, the light flickers.
func _buckle(core: RobotPart, dt: float) -> void:
	robot.motion.sag(1.0)
	var legs := robot.motion.legs.is_valid()
	var drop := 0.0
	if legs:
		drop = _high * (0.55 if _in < 0.22 else (0.15 if _in < 0.34 else 0.9))
	core.linear_velocity = core.linear_velocity * exp(-7.0 * dt)
	core.linear_velocity.y = move_toward(core.linear_velocity.y, -drop, 30.0 * dt)
	var roll := core.global_basis.z * _spin * (0.55 if _in < 0.25 else -0.25)
	core.angular_velocity = core.angular_velocity.lerp(roll + _axis * 0.25, 1.0 - exp(-9.0 * dt))
	robot.glow = randf_range(0.0, 0.9) * (1.0 - _in / 0.5)
	if _in > 0.38 + 0.1 * minf(robot.size, 3.0):
		robot.glow = 0.0
		_go(Phase.TIP)


## Like a tree: slowly at first, then all at once, round the place where its feet are.
func _tip(core: RobotPart, dt: float) -> void:
	robot.motion.sag(1.0)
	var arm := core.global_transform * core.center_of_mass - _foot
	var high := maxf(arm.length(), 0.8)
	var lean := arm.angle_to(Vector3.UP)
	_turn += G / high * sin(maxf(lean, 0.10)) * dt
	core.angular_velocity = _axis * _turn
	core.linear_velocity = (_axis * _turn).cross(arm)
	var over := core.global_basis.y.angle_to(Vector3.UP)
	if (_touch > 1.5 and over > 0.45) or over > 1.4 or _in > 2.5:
		_crash(maxf(_touch, _turn * high))


func _crash(speed: float) -> void:
	var core := robot.core
	var at := _touch_at if _touch > 0.0 else core.global_transform * core.center_of_mass + way * 0.5
	Fx.thud(at, robot.mass_total, speed, &"robot")
	Fx.play(&"robot_step", at, clampf(robot.size, 0.5, 3.0) * 1.4, Vector3.UP)
	crashed.emit(at, speed)
	core.linear_velocity *= 0.45
	core.angular_velocity *= 0.35
	robot.motion.flinch(at, Vector3.UP, clampf(speed / 6.0, 0.4, 1.6))
	# What sticks out breaks off first.
	for p: RobotPart in robot.parts.duplicate():
		if p != core and not p.loose and p.breaks and randf() < 0.3:
			p.break_off((p.global_position - at).normalized() * p.mass * randf_range(1.5, 4.0) + Vector3.UP * p.mass * 2.0)
	_go(Phase.LIE)


## Up, and down again: mostly on one end first, and then the other end slaps down.
func _hop(core: RobotPart) -> void:
	robot.motion.sag(1.0)
	robot.glow = randf_range(0.0, 0.9) * maxf(1.0 - _in / 0.5, 0.0)
	var over := core.global_basis.y.angle_to(Vector3.UP)
	if _slapped > 0.0:
		_slapped += 1.0 / 60.0
		if over < 0.12:
			core.angular_velocity *= 0.5
	var down := _touch > 1.0 and core.linear_velocity.y < 0.5
	if _in > 2.5 or (down and (over < 0.12 or _slapped > 0.3)):
		_crash(maxf(_touch, 4.0))
	elif down and _slapped == 0.0 and core.linear_velocity.y < -1.0:
		_slapped = 0.001
		Fx.thud(_touch_at, robot.mass_total * 0.5, _touch, &"robot")
		core.angular_velocity = core.angular_velocity * 0.2 + core.global_basis.y.cross(Vector3.UP).normalized() * minf(1.0 + over * 4.0, 2.6)
		core.linear_velocity *= Vector3(0.6, 0.35, 0.6)


func _lie(core: RobotPart) -> void:
	robot.motion.sag(1.0)
	if _in > 0.75 or (_in > 0.35 and core.linear_velocity.length() < 0.6):
		_come_apart(0.8)


# ------------------------------------------------------------ in the air

func _tumble() -> void:
	if _touch > 2.5:
		Fx.thud(_touch_at, robot.mass_total, _touch, &"robot")
		crashed.emit(_touch_at, _touch)
		_come_apart(clampf(_touch * 0.35, 1.5, 7.0))


## No lift on one side: round and round, down and down.
func _spin_out(core: RobotPart, dt: float) -> void:
	robot.motion.sag(0.6)
	var want := core.global_basis.y * _spin * 6.5 + _axis * sin(t * 5.0) * 1.6
	core.angular_velocity = core.angular_velocity.lerp(want, 1.0 - exp(-2.2 * dt))
	var side := core.global_basis.z
	side.y = 0.0
	core.linear_velocity += (side * 9.0 + way * 3.0) * dt
	robot.glow = maxf(0.0, robot.glow - dt * randf_range(0.0, 3.0))
	if _touch > 1.5:
		Fx.play(&"robot_die_small" if robot.size < 0.8 else &"robot_die", _touch_at, robot.size)
		Fx.thud(_touch_at, robot.mass_total, _touch, &"robot")
		crashed.emit(_touch_at, _touch)
		_come_apart(clampf(_touch * 0.5, 2.5, 7.0))


# ------------------------------------------------------------ the end of it

func _come_apart(burst: float) -> void:
	phase = Phase.DONE
	if _smoke:
		_smoke.call(&"stop")
		_smoke = null
	if robot.touched.is_connected(_on_touched):
		robot.touched.disconnect(_on_touched)
	var core := robot.core
	if not is_instance_valid(core):
		robot.drop_dead(burst)
		return
	var v := core.linear_velocity
	var w := core.angular_velocity
	robot.drop_dead(burst)
	# What hung on it flies. The heavy middle of it hits like a stone: it slides, it does not bounce.
	core.linear_velocity = Vector3(v.x * 0.6, clampf(v.y, -3.0, 0.4 + burst * 0.12), v.z * 0.6)
	core.angular_velocity = w * 0.6


func _ground_under() -> Vector3:
	var at := robot.core.global_transform * robot.core.center_of_mass
	var under := Phys.ray(robot, at, at + Vector3.DOWN * 40.0, Layers.WORLD)
	return under.position if not under.is_empty() else at + Vector3.DOWN * 2.0


## What it lands on is crushed by it, once each. Not the player: it is dead, no more tricks.
func _on_touched(part: RobotPart, other: Node3D, impulse: float, at: Vector3, speed: float) -> void:
	# Feet that stand on the ground have not hit anything.
	if phase in [Phase.BUCKLE, Phase.TIP] and robot.motion.stands(part):
		return
	if speed > _touch:
		_touch = speed
		_touch_at = at
	if speed < 2.5 or other.is_in_group(&"player") or other.is_in_group(&"loose") or _hit.has(other):
		return
	_hit[other] = true
	var dir := (at - part.global_transform * part.center_of_mass).normalized()
	var h := Hit.make(Hit.CRUSH, minf(impulse * speed * 0.5 / 3000.0, 260.0), at, dir, _by if is_instance_valid(_by) else null, robot, impulse * 0.5)
	h.speed = speed
	Hit.deal(other, h)
