class_name Haul
extends Node3D
## The grapple as a wrecking ball. The hook has bitten something loose, or a robot light enough:
## it is yanked in, hangs on the cable where you look, swings with you, and with the pile button
## held it is wound up into circles round you. Let go and it flies where you look.
##
## The thing stays a real body the whole time: it knocks into walls, loses speed, drags what is
## tied to it. The hook's head has small jets, which is why it can also lift.
##
## A robot of some weight that is in step will not be swung: the exo's grapple only holds on to it. Out
## of step it hangs here like anything else, until it finds its feet and tears itself loose.
##
## The exo's grapple calls begin(grip) when the hook bites and release() when the button is let go,
## and adds pull_on_exo (newtons) to the exo.

signal took(grip: Grip)
signal threw(body: Node3D, speed: float)
signal dropped

enum Is { FREE, YANK, HOLD, SPIN, SEND }

const SEEN := 0.7                     ## seconds before it tears itself loose in which you see it coming

var exo: Node3D
var grip: Grip
var cable: Cable
var state := Is.FREE

## For the exo's camera and arm, the display and the sound.
var tension := 0.0                    ## 0..1, how hard it pulls
var swing_dir := Vector3.FORWARD      ## from the exo to the thing
var pull_on_exo := Vector3.ZERO       ## newtons
var speed := 0.0                      ## of the thing, seen from the exo
var length := 8.0                     ## how far out it hangs

## Hold to wind it up. The belt sets this from the pile button.
var wind := false
## Asked when the button is let go: does the left hand take it over? (body) -> bool
var hand: Callable

var _kg := 1000.0
var _heft := 0.4
var _size := 1.0
var _whole := false                   ## a robot hangs on it, not a single body
var _swung: Node3D                    ## the robot that was told so
var _seated := false                  ## its robot still holds it
var _arm := 0.0                       ## from its middle to where the hook sits
var _turn := 1.0
var _left := INF                      ## seconds until the robot on it tears itself loose
var _ridden: Grip                     ## the robot that the exo's own hook sits in, and that holds out
var _t := 0.0
var _sent := 0.0
var _swept := 0.0
var _from := Vector3.ZERO
var _tail: Cable
var _tail_at := Vector3.ZERO
var _tail_t := 1.0
var _loop: RefCounted
var _ghosts := {}                     ## bodies the exo still passes through -> seconds left


func is_active() -> bool:
	return state != Is.FREE


## The hook has bitten something that can be swung.
func begin(g: Grip) -> void:
	if is_active():
		_let_go()
	_ride(null)
	grip = g
	_weigh()
	length = clampf(3.4 + _size * 1.7, 4.6, 12.0)
	state = Is.YANK
	_t = 0.0
	wind = false
	_soften()
	GadgetKit.keep(g.body, true)
	if _whole and g.robot.has_method(&"hauled"):
		_swung = g.robot
		_swung.call(&"hauled", true)
	GadgetKit.tell(g.body, exo, &"grapple", true)
	global_position = _pivot()
	cable = Cable.new()
	cable.name = "HaulCable"
	cable.muzzle = exo.get(&"hand_l")
	add_child(cable)
	cable.link(Grip.on_exo(self, exo), g)
	_seated = _in_its_seat()
	cable.only_drawn = _whole or _seated
	cable.thickness = 0.04
	cable.shake = 0.12
	GadgetKit.mine(g.body, exo)
	# The jerk of the line going taut: most of the speed at once, the rest while it comes.
	var to_me := _pivot() - _middle()
	_shove(to_me.normalized() * _yank() * 0.62 - _speed().project(to_me.normalized()))
	_loop = Fx.loop(&"haul", g.body)
	took.emit(g)


## The button was let go: throw it, or when it is still on its way, just drop it. An open palm
## takes it over instead: from the hook into the hand.
func release() -> void:
	if is_active() and not grip.alive():
		drop()
		return
	if state != Is.FREE and hand.is_valid() and grip.alive() and hand.call(grip.body):
		drop()
		return
	match state:
		Is.SPIN:
			state = Is.SEND
			_sent = 0.0
			_swept = 0.0
		Is.HOLD:
			_throw()
		Is.YANK:
			if _middle().distance_to(_pivot()) < length + 2.0:
				_throw()
			else:
				_let_go()
				dropped.emit()


## Let go at once, with no throw: the exo is down, or its arm is needed.
func drop() -> void:
	if is_active():
		_let_go()
		dropped.emit()


## Reel in or pay out (metres), by the wheel.
func reel(by: float) -> void:
	length = clampf(length + by, 3.0 + _size, 16.0)


## What hangs on it now: how heavy, how big, for how long, how far the hook sits from its middle.
func _weigh() -> void:
	_whole = grip.is_robot()
	_left = grip.swings_for()
	_kg = maxf(grip.mass(), 1.0)
	_heft = GadgetKit.heft(_kg)
	_size = GadgetKit.radius(grip.body)
	_arm = minf(grip.pos().distance_to(_middle()), _size)


## A part that its robot still holds, though it answers for itself: the Landlord's columns. The hook
## pulls at it as hard as it can, but its seat says when it is out. The cable's own length does not:
## who walks away with it would else draw the column through the air behind him, still seated.
func _in_its_seat() -> bool:
	return grip.rb is RobotPart and not (grip.rb as RobotPart).loose


## The exo is in the middle of the circle: what it swings goes past it, not into it.
func _soften() -> void:
	if exo is PhysicsBody3D:
		for b in GadgetKit.bodies(grip.body):
			_ghosts.erase(b)
			b.add_collision_exception_with(exo)


func _pivot() -> Vector3:
	return exo.global_position + Vector3.UP * 2.35


func _middle() -> Vector3:
	return GadgetKit.middle(grip.body)


func _speed() -> Vector3:
	return GadgetKit.speed(grip.body)


## The gravity on it, which the hook's jets carry.
func _falling() -> Vector3:
	var h := GadgetKit.heart(grip.body) as RigidBody3D
	if h and not h.freeze:
		return PhysicsServer3D.body_get_direct_state(h.get_rid()).total_gravity
	return Vector3.DOWN * GadgetKit.gravity()


func _yank() -> float:
	return lerpf(36.0, 17.0, _heft)


func _throw_speed() -> float:
	return lerpf(56.0, 31.0, _heft)


func _spin_speed() -> float:
	return lerpf(37.0, 25.0, _heft)


## Changes its speed by this much.
func _shove(dv: Vector3) -> void:
	GadgetKit.shove(grip.body, dv)


func _process(delta: float) -> void:
	if _tail:
		# The hook coming back after a throw.
		_tail_t += delta / 0.28
		if _tail_t >= 1.0:
			_tail.queue_free()
			_tail = null
		else:
			var hand: Node3D = exo.get(&"hand_l")
			var h := hand.get_global_transform_interpolated().origin if hand else _pivot()
			_tail.show_between(h, _tail_at.lerp(h, _tail_t * _tail_t), (1.0 - _tail_t) * 1.2)


func _physics_process(delta: float) -> void:
	if not _ghosts.is_empty():
		_harden(delta)
	global_position = _pivot()
	pull_on_exo = Vector3.ZERO
	if state == Is.FREE:
		tension = move_toward(tension, 0.0, delta * 4.0)
		_ride(_held_robot())
		return
	if not grip.alive():
		# It broke in the air: swing the biggest piece that is left. Not on its last round: the
		# hook's button is up by then, and nothing would ever let go of the new piece.
		var sent := state == Is.SEND
		var next := grip.again(self)
		_drop_hold()
		state = Is.FREE
		if next and next.is_haulable() and not sent:
			begin(next)
			state = Is.HOLD
		else:
			dropped.emit()
		return
	if _whole != grip.is_robot():
		# The arm it hung on came off, or the robot fell apart: go on with what is left.
		_weigh()
		_soften()
		if not _whole:
			_off_the_hook()
	if _seated and not _in_its_seat():
		# Out at last, and he may be far away by now: it is yanked in like anything else.
		_seated = false
		if state != Is.SEND:           # let go already: then its last round goes on
			state = Is.YANK
			_t = 0.0
	cable.only_drawn = _whole or _seated
	if _has_had_enough(delta):
		_tear_loose()
		return
	_t += delta
	GadgetKit.way(grip.body, &"swing", 0.1)
	var pivot := _pivot()
	var ve: Vector3 = exo.get(&"velocity")
	var r := _middle() - pivot
	var far := maxf(r.length(), 0.6)
	var u := r / far
	var rel := _speed() - ve
	speed = rel.length()
	swing_dir = u
	var look := _look_dir()
	var a := Vector3.ZERO
	match state:
		Is.YANK:
			var spot := pivot + look * length
			var to := spot - _middle()
			var d := to.length()
			# Flat out, then braking just hard enough to stop in front of you.
			var brake := lerpf(95.0, 50.0, _heft)
			var want := to.normalized() * minf(_yank(), sqrt(2.0 * brake * maxf(d - 0.3, 0.0))) + ve
			a = ((want - _speed()) / delta).limit_length(lerpf(210.0, 90.0, _heft))
			cable.rest = maxf(length, far)
			if d < 1.6 or _t > 2.6 or far < length:
				state = Is.HOLD
		Is.HOLD:
			a = _hang(u, far, rel, look)
			if wind:
				state = Is.SPIN
				var n := _plane(look)
				var across := n.cross(u).dot(rel)
				_turn = 1.0 if across >= -0.5 else -1.0
		Is.SPIN, Is.SEND:
			a = _whirl(u, far, rel, look)
			if state == Is.SPIN and not wind and _t > 0.2:
				state = Is.HOLD
			if state == Is.SEND:
				_sent += delta
				_swept += speed / far * delta
				if _in_line(rel) or _swept > TAU * 1.1 or _sent > 1.6:
					_throw()
					return
	a = _keep_off_ground(a, rel)
	_shove((a - _falling()) * delta)
	if grip.is_rigid():
		grip.rb.angular_velocity *= exp(-(0.6 if state == Is.SPIN else 2.2) * delta)
	if state != Is.YANK:
		cable.rest = lerpf(cable.rest, maxf(length - _arm * 0.85, 1.5), 1.0 - exp(-10.0 * delta))
	# What the exo feels: a small share of the real pull, or it would be dragged off its feet.
	var pull := speed * speed / far * _kg
	tension = lerpf(tension, clampf(pull / 220000.0 + (0.5 if state == Is.YANK else 0.0), 0.0, 1.0), 1.0 - exp(-10.0 * delta))
	pull_on_exo = (u * pull * 0.026).limit_length(6500.0)
	cable.tension = pull
	cable.bow_most = lerpf(0.15, 0.0, clampf(tension / 0.3, 0.0, 1.0))
	if _loop:
		_loop.level = clampf(speed / 34.0, 0.0, 1.0)


## The robot on the cable finds its feet again. The way in does not count, so that one caught from far
## off can be swung as long as one from close by, and one that is on its way out is let go.
func _has_had_enough(delta: float) -> bool:
	if _left == INF or not state in [Is.HOLD, Is.SPIN]:
		return false
	if grip.swings_for() == INF:
		_left = INF                   # beaten: it is a wreck on a cable now
		return false
	_left -= delta
	if _left < SEEN:
		cable.shake = maxf(cable.shake, lerpf(0.6, 0.15, _left / SEEN))
	return _left <= 0.0


func _tear_loose() -> void:
	var away := (_middle() - _pivot()).normalized()
	_shove(away * maxf(8.0 - _speed().dot(away), 0.0) + Vector3.UP * 3.0)
	Fx.play(&"tether_snap", grip.pos(), 1.4, away)
	drop()


## The robot that the exo's own hook sits in, when it does.
func _held_robot() -> Grip:
	var hook := exo.get(&"grapple") as ExoGrapple
	var g := hook.grip as Grip if hook and hook.holding() else null
	return g if g and g.is_robot() else null


## A robot is told when somebody hangs on it, and when he is gone: it may want to shake him off.
func _ride(g: Grip) -> void:
	if g == _ridden:
		return
	if _ridden and _ridden.body:
		GadgetKit.tell(_ridden.body, exo, &"grapple", false)
	_ridden = g
	if g:
		GadgetKit.tell(g.body, exo, &"grapple", true)


## Where you look, but never so low that it is dragged along the street.
func _look_dir() -> Vector3:
	var d := -GadgetKit.eye(exo).basis.z
	return Vector3(d.x, maxf(d.y, -0.42), d.z).normalized()


## The circle it goes round in, tipped the way you look: it always passes the crosshair.
func _plane(look: Vector3) -> Vector3:
	var side := look.cross(Vector3.UP)
	if side.length() < 0.05:
		side = GadgetKit.eye(exo).basis.x
	side = side.normalized()
	var tip := clampf(asin(clampf(look.y, -1.0, 1.0)), deg_to_rad(-9.0), deg_to_rad(58.0))
	return Vector3.UP.rotated(side, tip)


## Hanging where you look. It runs along the ball round you, never through you, and lags by its
## weight: whip your view round and it whips after it.
func _hang(u: Vector3, far: float, rel: Vector3, look: Vector3) -> Vector3:
	var ang := u.angle_to(look)
	var axis := u.cross(look)
	if ang > 2.2 and rel.length() > 4.0:
		axis = u.cross(rel)
	if axis.length() < 0.001:
		axis = Vector3.UP
	axis = axis.normalized()
	var along := axis.cross(u)
	var w := lerpf(9.5, 4.6, _heft)
	var damp := lerpf(0.8, 0.52, _heft)
	var slide := rel - u * rel.dot(u)
	var a := along * ang * far * w * w - slide * 2.0 * damp * w
	a = a.limit_length(lerpf(170.0, 74.0, _heft))
	return a + u * clampf((length - far) * 46.0 - rel.dot(u) * 11.0, -120.0, 120.0)


## Round and round, faster every turn.
func _whirl(u: Vector3, far: float, rel: Vector3, look: Vector3) -> Vector3:
	var n := _plane(look)
	var flat := u - n * u.dot(n)
	flat = flat.normalized() if flat.length() > 0.05 else look
	var along := n.cross(flat) * _turn
	var fast := along.dot(rel)
	# Knocked back by something that would not break: go round the other way.
	if fast < -4.0:
		_turn = -_turn
		along = -along
		fast = -fast
	var a := along * clampf((_spin_speed() - fast) * 7.0, -20.0, lerpf(74.0, 34.0, _heft))
	a += n * (-u.dot(n) * far * 62.0 - rel.dot(n) * 13.0)
	a += flat * clampf((length - far) * 40.0 - rel.dot(flat) * 9.0, -160.0, 90.0)
	return a


func _keep_off_ground(a: Vector3, rel: Vector3) -> Vector3:
	var at := _middle() + rel * 0.13
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 3.0, at + Vector3.DOWN * (_size + 1.5), Layers.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or hit.normal.y < 0.5:
		return a
	var low: float = hit.position.y + minf(_size, 1.6) * 0.72 + 0.35 - _middle().y
	if low > 0.0:
		a.y = maxf(a.y, 0.0) + low * 95.0 - minf(rel.y, 0.0) * 12.0
	return a


## Is it flying at the point you look at right now? Then this is the moment to let go.
func _in_line(rel: Vector3) -> bool:
	var to := GadgetKit.far_point(exo, 160.0, _skip()) - _middle()
	to.y = 0.0
	var go := Vector3(rel.x, 0.0, rel.z)
	if go.length() < 3.0 or to.length() < 0.5:
		return true
	# One step turns it by this much: closer than that is not to be had.
	var step := clampf(speed / maxf(length, 1.0) / 60.0, 0.03, 0.3)
	return go.angle_to(to) < step * 1.6


func _skip() -> Array[RID]:
	var out: Array[RID] = []
	if grip.body is CollisionObject3D:
		out.append((grip.body as CollisionObject3D).get_rid())
	return out


func _throw() -> void:
	var ve: Vector3 = exo.get(&"velocity")
	var fast := maxf(_throw_speed(), minf(speed * 1.12, _throw_speed() * 1.35))
	var v := GadgetKit.throw_at(exo, _middle(), fast, _skip(), GadgetKit.gravity(), grip.body) + ve * 0.35
	_shove(v - _speed())
	if grip.is_rigid():
		grip.rb.angular_velocity += v.cross(Vector3.UP).normalized() * -lerpf(7.0, 2.5, _heft)
	GadgetKit.mine(grip.body, exo)
	var body := grip.body
	_let_go()
	threw.emit(body, v.length())


func _let_go() -> void:
	if grip and grip.alive():
		_tail_at = grip.pos()
		_tail = Cable.new()
		add_child(_tail)
		_tail.coil = 0.25
		_tail_t = 0.0
	_drop_hold()
	state = Is.FREE


func _drop_hold() -> void:
	if _loop:
		_loop.stop()
		_loop = null
	if cable:
		cable.cut()
		cable = null
	if grip and is_instance_valid(grip.body):
		if grip.same():
			GadgetKit.keep(grip.body, false)
		GadgetKit.tell(grip.body, exo, &"grapple", false)
		if exo is PhysicsBody3D:
			for b in GadgetKit.bodies(grip.body):
				_ghosts[b] = 0.5
	_off_the_hook()
	grip = null


## The robot is told that it is free, also when only the part it hung by stayed on the hook. A moment
## later all of it is solid for the exo again.
func _off_the_hook() -> void:
	var r := _swung if is_instance_valid(_swung) else null
	_swung = null
	if r == null:
		return
	r.call(&"hauled", false)
	if exo is PhysicsBody3D and r.get(&"parts") is Array:
		for p: Variant in r.get(&"parts"):
			if is_instance_valid(p) and not (grip and p == grip.body):
				_ghosts[p] = 0.5


## What was just let go is not solid for the exo until it is well away.
func _harden(delta: float) -> void:
	for body: Variant in _ghosts.keys():
		if not is_instance_valid(body):
			_ghosts.erase(body)
			continue
		_ghosts[body] -= delta
		if _ghosts[body] <= 0.0:
			_ghosts.erase(body)
			(body as PhysicsBody3D).remove_collision_exception_with(exo)
