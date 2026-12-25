class_name LandlordLeg
extends RefCounted
## One leg of the Landlord: a foot that stands where it was put, steps when the body has moved on,
## and two long bones worked out from the hip to the ankle.

enum Is { STANDS, SWINGS, HELD }

const THIGH := 5.7
const SHIN := 6.4
const ANKLE := 1.2             ## the ankle over the sole
const LIFT := 2.4

var name: StringName
var thigh: RobotPart
var shin: RobotPart
var foot: RobotPart
## In the body's space.
var hip := Vector3.ZERO
var home := Vector3.ZERO       ## where the foot likes to stand, y is not used
var out := Vector3.ZERO        ## the way the knee points

var state := Is.STANDS
var at := Vector3.ZERO         ## the sole's middle, in the world
var yaw := 0.0
var v := Vector3.ZERO          ## how fast the foot moves
var hp := 420.0
var broken := false

var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _yaw_from := 0.0
var _yaw_to := 0.0
var _t := 0.0
var _time := 0.7
var _lift := LIFT
var _held_to := Vector3.ZERO
var _held_speed := 12.0
var _held_v := Vector3.ZERO
var _strikes := false
var _tip := 0.0                ## the toe hangs down, radians
var _under := 0.0              ## the ground below it


func stand(where: Vector3, turn: float) -> void:
	at = where
	yaw = turn
	v = Vector3.ZERO
	_held_v = Vector3.ZERO
	_tip = 0.0
	_under = where.y
	state = Is.STANDS


func step(to: Vector3, turn: float, time: float, wait := 0.0) -> void:
	state = Is.SWINGS
	_from = at
	_to = to
	_yaw_from = yaw
	_yaw_to = turn
	_time = time
	_t = -wait
	_lift = LIFT * (0.35 if broken else 1.0)


## Thrown off balance in the middle of a step: the foot comes down sooner, and somewhere else.
func thrown(to: Vector3) -> void:
	var go := smoothstep(0.0, 1.0, clampf(_t / _time, 0.0, 1.0))
	if state != Is.SWINGS or go > 0.75:
		return
	_from -= (to - _to) * go / (1.0 - go)       # where it is now does not change
	_to = to
	_time *= 0.7
	_t *= 0.7


## Carried by an attack: goes to `to` at up to `speed`, and stays in the air until it is put down.
## It is heavy: it takes a moment to get going, and slows down in time, unless it `strikes`.
func hold(to: Vector3, speed: float, strikes := false) -> void:
	if state != Is.HELD:
		_held_v = Vector3.ZERO
		_under = at.y
	state = Is.HELD
	_held_to = to
	_held_speed = speed
	_strikes = strikes


## Moves the foot. True on the tick it lands.
func tick(dt: float) -> bool:
	var before := at
	var landed := false
	match state:
		Is.SWINGS:
			_t += dt
			if _t > 0.0:
				var k := clampf(_t / _time, 0.0, 1.0)
				# Slow off the ground, over, and down hard.
				var go := smoothstep(0.0, 1.0, k)
				at = _from.lerp(_to, go)
				at.y = lerpf(_from.y, _to.y, go) + _lift * sin(PI * pow(k, 0.8)) * (1.0 - pow(k, 6.0))
				yaw = lerp_angle(_yaw_from, _yaw_to, go)
				_under = lerpf(_from.y, _to.y, go)
				_hang(0.42 * (1.0 - smoothstep(0.45, 0.85, k)))
				if k >= 1.0:
					at = _to
					state = Is.STANDS
					landed = true
		Is.HELD:
			var to := _held_to - at
			var far := to.length()
			var hard := _held_speed * (9.0 if _strikes else 4.5)
			var fast := _held_speed if _strikes else minf(_held_speed, sqrt(1.6 * hard * far))
			_held_v = _held_v.move_toward(to / maxf(far, 0.001) * fast, hard * dt)
			if far <= _held_v.length() * dt or far < 0.001:
				at = _held_to
			else:
				at += _held_v * dt
			_hang(0.0 if _strikes else 0.5)
	v = (at - before) / dt
	return landed


## The toe hangs, but never through the street: the foot rolls off it.
func _hang(most: float) -> void:
	_tip = minf(lerpf(_tip, most, 0.16), asin(clampf((at.y - _under) / 1.75, 0.0, 1.0)))


## True while it is on its way down, close to the ground.
func falling() -> bool:
	return state != Is.STANDS and v.y < -3.0 and at.y < 2.6


## Where it stands, or will when its step is over.
func lands() -> Vector3:
	return _to if state == Is.SWINGS else at


## Puts the three bones where they belong for a body at `body`.
func pose(body: Transform3D) -> void:
	var h := body * hip
	var a := at + Vector3.UP * ANKLE
	var to := a - h
	var far := clampf(to.length(), 1.2, THIGH + SHIN - 0.02)
	var u := to.normalized()
	# The knee stays in the plane of the leg, on the outer side.
	# The lower the body, the higher the knees: they never go into the street.
	var high := clampf(1.0 - (h.y - at.y - 2.0) / 7.0, 0.0, 1.0)
	var side := body.basis * out + Vector3.UP * high * 1.3
	side = (side - u * side.dot(u)).normalized()
	var along := (THIGH * THIGH - SHIN * SHIN + far * far) / (2.0 * far)
	var off := sqrt(maxf(THIGH * THIGH - along * along, 0.0))
	var knee := h + u * along + side * off
	var hinge := u.cross(side).normalized()
	var heel := h + u * far
	thigh.goal = _bone(h, knee, hinge)
	shin.goal = _bone(knee, heel, hinge)
	foot.goal = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -_tip), heel)


func knee_at() -> Vector3:
	return shin.global_position


## Origin at `a`, -Y along the bone, X on the hinge.
static func _bone(a: Vector3, b: Vector3, hinge: Vector3) -> Transform3D:
	var y := (a - b).normalized()
	var x := (hinge - y * hinge.dot(y)).normalized()
	return Transform3D(Basis(x, y, x.cross(y)), a)
