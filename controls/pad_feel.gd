class_name PadFeel
extends RefCounted
## The sticks of a controller. The right one answers how far the eye turns this frame: a round dead
## zone, fine near the middle, fast at the rim, and faster still when it stays there, so half a turn
## takes about half a second. With it comes an aim help that nobody should notice: over a robot, or
## a thing the hook or the fist would get, the eye turns a little slower, and while the player is
## steering it goes along with a share of the target's own movement. It never pulls.
## The mouse gets none of this.

const MOVE_DEAD := 0.16
const LOOK_DEAD := 0.12
const RIM := 0.93              ## worn sticks do not reach 1: from here on it is full
const CURVE := 1.75
const YAW := 3.5               ## radians a second at the rim
const PITCH := 2.4
const BOOST := 1.6             ## times faster, held at the rim
const SLOW := 0.56             ## the turn over a target, at full help
const ALONG := 0.4             ## share of the target's movement the eye goes along with
const EDGE := 0.045            ## radians round a target where the help begins

## What the help is on now, for tests and the readout: 0 nothing, 1 right in the middle of it.
var over := 0.0

var _rim_t := 0.0
var _was := Vector2.INF        ## yaw and pitch of the target seen from the eye, a frame ago
var _on: Object
var _seen := false
var _look_t := 0.0


## x right, y forward, length 0 to 1. Keys and stick alike.
static func move() -> Vector2:
	var v := Input.get_vector(&"move_left", &"move_right", &"move_back", &"move_forward", MOVE_DEAD)
	return (v / RIM).limit_length()


## Radians this frame: x to the right, y up.
func look(exo: Node3D, dt: float) -> Vector2:
	# Slow motion and the hold of a hard blow slow the world, not the player's thumb.
	var real := minf(dt / maxf(Engine.time_scale, 0.02), 0.1)
	var v := Input.get_vector(&"look_left", &"look_right", &"look_down", &"look_up", LOOK_DEAD)
	var size := minf(v.length() / RIM, 1.0)
	var help := float(Controls.setting(&"aim_help", 1.0)) if Controls.pad else 0.0
	var along := Vector2.ZERO
	var slow := 1.0
	if help > 0.0:
		along = _help(exo, real, size) * help
		slow = lerpf(1.0, SLOW, over * help * (1.0 - 0.45 * _full(size)))
	else:
		over = 0.0
		_was = Vector2.INF
	if size < 0.01:
		_rim_t = 0.0
		return along
	_rim_t = _rim_t + real if size > 0.96 else 0.0
	var speed := pow(size, CURVE) * float(Controls.setting(&"pad_speed", 1.0)) * slow
	var out := v.normalized() * speed * real
	out.x *= YAW * lerpf(1.0, BOOST, smoothstep(0.1, 0.42, _rim_t))
	out.y *= PITCH * (-1.0 if Controls.setting(&"invert_y", false) else 1.0)
	return out + along


static func _full(size: float) -> float:
	return smoothstep(0.85, 1.0, size)


## Finds what the player is aiming at, sets `over`, and answers the turn that goes along with it.
func _help(exo: Node3D, real: float, size: float) -> Vector2:
	var eye: Vector3 = exo.eye.eye_now()
	var f: Vector3 = exo.eye.forward()
	var best: Object = null
	var best_at := Vector3.ZERO
	var most := 0.0
	for r in Game.robots():
		if r is Node3D:
			var at := GadgetKit.middle(r)
			var k := _weight(eye, f, at, GadgetKit.radius(r))
			if k > most:
				most = k
				best = r
				best_at = at
	var hands: Hands = exo.get(&"hands")
	if hands:
		# What the hook would bring, or the next blow would meet: a thing without a name of its own.
		for p in [[&"bring", hands.mark.hook, hands.mark.hook_at], [Hands.HIT, hands.mark.right, hands.mark.right_at], [Hands.FINISH, hands.mark.right, hands.mark.right_at]]:
			if p[1] == p[0]:
				var k := _weight(eye, f, p[2], 0.8) * 0.7
				if k > most:
					most = k
					best = hands
					best_at = p[2]
	# Behind a wall it is no target. One look every few frames is enough.
	_look_t -= real
	if best != _on or _look_t <= 0.0:
		_look_t = 0.1
		_seen = best != null and Phys.ray(exo, eye, best_at, Layers.WORLD).is_empty()
	if not _seen:
		most = 0.0
	over = move_toward(over, most, real * 9.0)
	var now := _angles(best_at - eye) if best != null else Vector2.INF
	var out := Vector2.ZERO
	var steering: bool = size > 0.02 or exo.velocity.length() > 2.0
	if best == _on and best is Node3D and _was.is_finite() and now.is_finite() and steering:
		var d := Vector2(wrapf(now.x - _was.x, -PI, PI), now.y - _was.y)
		if d.length() < 0.2:
			out = d * ALONG * over
	_on = best
	_was = now
	return out


## How much the crosshair is on something: 1 on it, 0 a little beside it. What fills a big part of
## the view needs no help.
static func _weight(eye: Vector3, f: Vector3, at: Vector3, radius: float) -> float:
	var to := at - eye
	var far := to.length()
	if far < 1.0 or far > 90.0 or to.dot(f) <= 0.0:
		return 0.0
	var wide := asin(clampf(radius / far, 0.0, 0.9))
	var off := f.angle_to(to)
	return (1.0 - smoothstep(wide * 0.7, wide + EDGE, off)) * (1.0 - smoothstep(0.2, 0.42, wide))


## x to the right, y up.
static func _angles(d: Vector3) -> Vector2:
	return Vector2(atan2(d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))
