class_name Gait
extends RefCounted
## Legs that carry something heavy. A foot that stands stays where it stands; when the body has
## moved on it is lifted, swung forward and set down hard, never two that need each other at once.
## Thigh and shin follow from the foot. The body sinks and leans over the legs it stands on.
##
## In `_ready_robot`:  gait = Gait.new(self); gait.add(&"thigh_l", &"shin_l", &"foot_l", hip, home, 0)
## In `_pose`:         gait.walk(dt)        after everything else that holds a leg
## In `_move`:         gait.height() is where the ground under its feet is

signal stepped(foot: Foot, at: Vector3, power: float)

## Metres a foot may stay behind before it follows.
var stride := 1.5
## Metres a foot is lifted.
var lift := 0.5
## Seconds a step takes.
var pace := 0.42
## Seconds everything stands between two steps. This is what makes it heavy.
var wait := 0.04
## How far the body leans over the legs it stands on.
var leans := 0.30
## m/s the body comes down with when a foot does.
var thump := 0.40
var feet: Array[Foot] = []
## False: the feet stay where they are.
var walks := true

var robot: Robot
var _since := 9.0
var _still := 0.0


class Foot extends RefCounted:
	var thigh: RobotPart
	var shin: RobotPart
	var foot: RobotPart            # may be missing
	var hip := Vector3.ZERO        # on the core, in its space
	var home := Vector3.ZERO       # where it stands under the core, in the core's flat space
	var pair := 0                  # feet of different pairs are never in the air together
	var bend := Vector3.FORWARD    # the way the knee points, in the core's space
	var l1 := 1.0
	var l2 := 1.0
	var sole := 0.0                # metres from the ankle down to the ground
	var at := Vector3.ZERO         # where it is (the ground under it)
	var normal := Vector3.UP
	var yaw := 0.0
	var up := false
	var t := 0.0
	var from := Vector3.ZERO
	var to := Vector3.ZERO
	var turn_from := 0.0
	var takes := 0.4


func _init(r: Robot) -> void:
	robot = r


## Called by `RobotFall`: the feet stay down, the knees fold.
func hold() -> void:
	for f in feet:
		f.up = false
	_legs()


## A leg: its parts, the hip on the core, where the foot stands (x and z from the core's middle),
## and which pair it belongs to. The lengths are read from where the parts sit on each other.
func add(thigh: StringName, shin: StringName, foot: StringName, home: Vector3, pair: int, bend := Vector3.FORWARD, sole := 0.0) -> Foot:
	var f := Foot.new()
	f.thigh = robot.part(thigh)
	f.shin = robot.part(shin)
	f.foot = robot.part(foot)
	f.hip = f.thigh.rest.origin
	f.home = Vector3(home.x, 0.0, home.z)
	f.pair = pair
	f.bend = bend
	f.l1 = f.shin.rest.origin.length()
	f.l2 = f.foot.rest.origin.length() if f.foot else f.l1
	f.sole = sole
	feet.append(f)
	_plant(f, _want(f, Vector3.ZERO))
	return f


## Puts every foot down where it belongs, at once.
func reset() -> void:
	for f in feet:
		f.up = false
		_plant(f, _want(f, Vector3.ZERO))


## Where the ground is that it stands on.
func height() -> float:
	var y := 0.0
	var n := 0.0
	for f in feet:
		var w := 0.35 if f.up else 1.0
		y += (f.to.y if f.up else f.at.y) * w
		n += w
	return y / maxf(n, 0.001)


## How many feet are on the ground.
func standing() -> int:
	return feet.reduce(func(n: int, f: Foot) -> int: return n + (0 if f.up else 1), 0)


## One tick: which foot goes, where it is by now, and the legs that follow from it.
func walk(dt: float) -> void:
	var core := robot.core
	var v := core.linear_velocity
	v.y = 0.0
	_since += dt
	_still = 0.0 if v.length() > 0.25 else _still + dt
	if walks:
		_choose(v)
	var over := Vector3.ZERO
	var all := Vector3.ZERO
	var down := 0
	for f in feet:
		if f.up:
			_swing(f, dt)
		all += f.at
		if not f.up:
			over += f.at
			down += 1
	var m := robot.motion
	if m and down > 0:
		# Over the legs it stands on, and lower the wider they are apart.
		var b := core.global_basis.orthonormalized()
		var side := (over / down - all / feet.size()) * b
		m.carry = Vector3(side.x, 0.0, side.z) * leans
		m.carry_turn = Vector3(side.z, 0.0, -side.x) * leans * 0.10
	if m and not m.legs.is_valid():
		m.legs = hold
	_legs()


func _choose(v: Vector3) -> void:
	if _since < wait:
		return
	var best: Foot = null
	var most := stride * (0.5 if v.length() > 0.25 else (0.32 if _still < 1.2 else 0.12))
	for f in feet:
		if f.up:
			continue
		var d := _want(f, v * 0.12) - f.at
		d.y *= 0.5
		var off := d.length() + absf(wrapf(_yaw() - f.yaw, -PI, PI)) * f.home.length() * 0.6
		if off > most and not feet.any(func(o: Foot) -> bool: return o.up and o.pair != f.pair):
			most = off
			best = f
	if best == null:
		return
	for f in feet:
		if f.pair == best.pair and not f.up:
			_raise(f, v)


func _raise(f: Foot, v: Vector3) -> void:
	f.up = true
	f.t = 0.0
	f.from = f.at
	f.turn_from = f.yaw
	# A fast robot steps faster, a slow one does not get slower than its weight.
	f.takes = pace / clampf(v.length() * pace * 2.0 / stride, 1.0, 1.9)
	f.to = _want(f, v * (f.takes + wait) * 0.95)


func _swing(f: Foot, dt: float) -> void:
	f.t = minf(f.t + dt / f.takes, 1.0)
	var v := robot.core.linear_velocity
	v.y = 0.0
	if f.t < 0.7:
		f.to = _want(f, v * (1.0 - f.t) * f.takes + v * (f.takes + wait) * 0.5)
	var s := smoothstep(0.06, 0.92, f.t)
	f.at = f.from.lerp(f.to, s)
	# Up it is pulled, down it falls.
	f.at.y = lerpf(f.from.y, f.to.y, s) + lift * sin(PI * pow(f.t, 0.72))
	f.yaw = lerp_angle(f.turn_from, _yaw(), s)
	if f.t >= 1.0:
		f.up = false
		_plant(f, f.to)
		_since = 0.0
		var power := clampf(lift / f.takes * 0.8, 0.3, 1.6)
		if robot.motion:
			robot.motion.bump(thump * power, signf(f.hip.x))
		stepped.emit(f, f.at, power)


## Where that foot would stand if the body were `ahead` further on.
func _want(f: Foot, ahead: Vector3) -> Vector3:
	var core := robot.core
	var at := core.global_position + Basis(Vector3.UP, _yaw()) * f.home + ahead
	var hit := Phys.ray(robot, at + Vector3.UP * 1.0, at + Vector3.DOWN * 9.0, Layers.WORLD)
	if hit.is_empty():
		return Vector3(at.x, f.at.y, at.z)
	f.normal = hit.normal
	return hit.position


func _plant(f: Foot, at: Vector3) -> void:
	f.at = at
	f.to = at
	f.yaw = _yaw()


func _yaw() -> float:
	var z := robot.core.global_basis.z
	return atan2(z.x, z.z)


## Two bones from the hip to the ankle, the knee to the side it bends.
func _legs() -> void:
	var body := robot.core.goal * (robot.motion.body if robot.motion else Transform3D.IDENTITY)
	for f in feet:
		if f.thigh.loose or f.shin.loose:
			continue
		var h := body * f.hip
		var ankle := f.at + Vector3.UP * f.sole
		var d := ankle - h
		var far := clampf(d.length(), absf(f.l1 - f.l2) + 0.05, f.l1 + f.l2 - 0.01)
		d = d.normalized()
		var c := clampf((f.l1 * f.l1 + far * far - f.l2 * f.l2) / (2.0 * f.l1 * far), -1.0, 1.0)
		var n := body.basis * f.bend
		n = (n - d * n.dot(d)).normalized()
		var knee := h + d * f.l1 * c + n * f.l1 * sqrt(1.0 - c * c)
		ankle = h + d * far
		f.thigh.goal = Transform3D(_along(knee - h, n), h)
		f.shin.goal = Transform3D(_along(ankle - knee, n), knee)
		if f.foot and not f.foot.loose:
			var tip := 0.0
			if f.up:
				tip = -0.45 * sin(PI * minf(f.t * 1.5, 1.0))         # the toe hangs, then comes up
			var flat := Basis(Vector3.UP, f.yaw)
			if not f.up and f.normal.y > 0.6:
				flat = Basis(Quaternion(Vector3.UP, f.normal)) * flat
			f.foot.goal = Transform3D(flat * Basis(Vector3.RIGHT, tip), ankle)


## A limb that hangs down its own -Y, with the knee toward `front`.
static func _along(way: Vector3, front: Vector3) -> Basis:
	var y := -way.normalized()
	var x := y.cross(-front).normalized()
	return Basis(x, y, x.cross(y))
