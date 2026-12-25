class_name VehicleMotion
extends RobotMotion
## A machine on tracks or wheels. It stands on springs of its own, real ones, so its body is not
## shifted for the eye: its own code asks here how it holds itself on those springs (`stance`), and
## they carry it there. It rears, crouches, dives when it brakes and leans out of a bend.
##
## What is bolted on it is shifted as on any robot, and an engine runs in it: thin pipes whip,
## plates rattle, and the faster it goes or the harder it works, the more.

## How hard the engine shakes it: standing, at full speed, and while it gathers itself for something.
var rumble := 0.10
var rumble_fast := 0.34
var rumble_hard := 0.75
## m/s that count as full speed.
var fast := 10.0
## Radians its nose goes up for each m/s² it pulls away with, down when it brakes, and radians it
## leans out of a bend.
var dive := 0.007
var rolls_out := 0.009
## Metres the street throws it up and down at full speed.
var road := 0.011

## 0..1 how hard the engine works just now, eased.
var revs := 0.0
var _hard := 0.0
var _st := Vector3.ZERO          # how it holds itself, and how fast that changes
var _st_v := Vector3.ZERO
var _asks := Vector3.ZERO        # what it was asked for, and since when nobody asks any more
var _asks_hz := 1.8
var _asked := 0.0
var _way := 0.0                  # metres it has gone
var _beat := 0.0
var _gone := 0.0        # m/s forwards a moment ago


func _setup() -> void:
	lean = 0.0
	slack = 0.0
	idle = 0.0
	body_hz = 3.4
	body_damp = 0.3
	body_most = 0.05
	body_tilt = 0.05
	gives *= 0.85
	reels = 0.15                 # out of step its own code lets it sag already (vehicle.gd: `_slump`)
	rolls = true
	_parts_of_it()


## To fill in by a kind: what each part is like.
func _parts_of_it() -> void:
	pass


## Every tick for as long as it lasts: the engine is worked hard, 0..1.
func rev(power: float) -> void:
	_hard = maxf(_hard, clampf(power, 0.0, 1.0))


## Every tick for as long as it lasts: it holds itself like that. Radians its nose is up, metres it
## stands higher, radians its right side is up, and how quickly it gets there (swings a second).
func poise(nose: float, high := 0.0, right := 0.0, hz := 1.8) -> void:
	_asks = Vector3(nose, high, right)
	_asks_hz = hz
	_asked = 0.05


## Once a tick, for the springs of the robot's own code: the same three numbers, as they are now.
func stance(dt: float) -> Vector3:
	var to := Vector3.ZERO
	var hz := 1.4
	if _asked > 0.0:
		to = _asks
		hz = _asks_hz
	_asked -= dt
	if _wild > 0.3 and not robot.dead:
		# Out of step: its nose goes up, and it rocks from one side to the other on its springs.
		to = Vector3(0.10 + 0.035 * sin(_round), 0.05, 0.085 * cos(_round)) * _wild * reels
		hz = 2.3
	elif robot.stun_left > 0.0 or robot.dead:
		to = Vector3(-0.03, -0.12, 0.035)
		hz = 1.1
	else:
		to.x -= _own.z * dive
		to.z += _own.x * rolls_out
		var v := robot.core.linear_velocity
		var pace := Vector2(v.x, v.z).length()
		_way += pace * dt
		var k := road * minf(pace / fast, 1.2)
		to.x += (sin(_way * 0.93) + 0.6 * sin(_way * 2.3 + 1.0)) * k * 0.55
		to.y += (sin(_way * 1.27 + 2.0) + 0.6 * sin(_way * 2.9)) * k
		to.z += (sin(_way * 0.71 + 4.0) + 0.6 * sin(_way * 1.9)) * k * 0.7
	var w := TAU * hz
	_st_v += ((to - _st) * w * w - _st_v * 2.0 * w) * dt
	_st += _st_v * dt
	return _st


func _more(dt: float) -> void:
	var v := robot.core.linear_velocity
	var pace := Vector2(v.x, v.z).length()
	var speeds := absf(pace - _gone) / dt
	_gone = pace
	var want := 0.0
	if not robot.dead:
		want = maxf(clampf(pace / fast * 0.6 + speeds * 0.05, 0.0, 1.0), _hard)
	if robot.stun_left > 0.0:
		want *= 0.3
	revs = move_toward(revs, want, dt * (4.0 if want > revs else 1.3))
	_hard = maxf(_hard - dt * 6.0, 0.0)
	if robot.dead or robot.flung or robot.is_hauled:
		return
	var much := lerpf(rumble, rumble_fast, minf(revs * 1.6, 1.0)) if revs < 0.62 else lerpf(rumble_fast, rumble_hard, (revs - 0.62) / 0.38)
	if _wild > 0.3:
		much = 0.9 * _wild                   # the engine races against nothing
	elif robot.stun_left > 0.0:
		# It has stalled: now and then it coughs.
		much = 0.7 if fmod(_t, 0.85) < 0.12 else 0.0
	shiver(much)
	# The strokes of a big engine: what is thin on it jumps with each.
	_beat -= dt * lerpf(2.2, 7.0, revs)
	if _beat <= 0.0 and much > 0.0:
		_beat += 1.0
		_stroke(0.35 + revs)


## To fill in by a kind: one stroke of the engine.
func _stroke(_power: float) -> void:
	pass
