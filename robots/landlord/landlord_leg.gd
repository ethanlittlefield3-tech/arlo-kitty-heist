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


func stand(where: Vector3, turn: float) -> void:
	at = where
	yaw = turn
	v = Vector3.ZERO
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


## Carried by an attack: goes to `to` at up to `speed`, and stays in the air until it is put down.
func hold(to: Vector3, speed: float) -> void:
	state = Is.HELD
	_held_to = to
	_held_speed = speed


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
				if k >= 1.0:
					at = _to
					state = Is.STANDS
					landed = true
		Is.HELD:
			at = at.move_toward(_held_to, _held_speed * dt)
	v = (at - before) / dt
	return landed


## True while it is on its way down, close to the ground.
func falling() -> bool:
	return state != Is.STANDS and v.y < -3.0 and at.y < 2.6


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
	foot.goal = Transform3D(Basis(Vector3.UP, yaw), heel)


func knee_at() -> Vector3:
	return shin.global_position


## Origin at `a`, -Y along the bone, X on the hinge.
static func _bone(a: Vector3, b: Vector3, hinge: Vector3) -> Transform3D:
	var y := (a - b).normalized()
	var x := (hinge - y * hinge.dot(y)).normalized()
	return Transform3D(Basis(x, y, x.cross(y)), a)
