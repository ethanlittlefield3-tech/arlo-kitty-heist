class_name MagnetPalm
extends Node3D
## The magnet palm, behind the plate: one button for the left hand. While it is up, rockets and
## bombs that fly at you are caught, what lies loose where you look comes along, small robots too,
## and when there is nothing it pulls pieces out of the wall in front of you. They hang in a ring
## round the crosshair with their flat sides outwards: a shield with a hole to look through.
## The pile button throws one where you look, letting go throws them all, and what the plate has
## stored goes into the throw.
##
## What it holds stays a real body: it stops bullets, knocks on walls and pulls on its cables.

signal caught(body: Node3D)
signal threw(body: Node3D)

const REACH := 18.0            ## metres
const CONE := 0.3              ## radians to each side
const SHOT_REACH := 15.0       ## rockets and bombs: nearer, but nearly all of the view
const SHOT_CONE := 0.85
const MOST := 6                ## pieces
const LOAD := 1900.0           ## kilograms in all, so one car, or a few pieces of wall
const ROBOT_MOST := 330.0      ## kilograms: a kite, a crawler, a drone
const ROBOT_QUICK := 150.0     ## kilograms: a living one over this comes only while it stands open
const TUG := 3.0               ## m/s² it drags at a robot of a ton that is too heavy to come
const TUG_REACH := 20.0        ## metres until it slips off that one
const HOLE := 0.5              ## metres free round the crosshair
const TEAR_REACH := 8.0        ## metres it pulls pieces out of a wall from
const TEAR_AFTER := 0.45       ## seconds of nothing else to catch before it does
const RIPPLE := 0.04           ## seconds between two throws
const UP_TIME := 1.4           ## seconds after a slam in which what it threw up is easy to take
const UP_REACH := 9.0
const UP_CONE := 1.45          ## radians: from the sides too
const JAMMED := 2.4            ## seconds a robot stands open after a shot that you threw back at it


class Held extends RefCounted:
	var body: Node3D
	var kg := 100.0
	var heft := 0.0
	var size := 0.5            ## half of its longest side
	var tall := 0.4            ## half of its middle side: it stands on the ring with this one
	var axes := [0, 1, 2]      ## its own axes: thinnest, middle, longest
	var even := false          ## as good as a cube: it just tumbles
	var shot := false
	var robot := false
	var t := 0.0
	var here := false          ## has reached its place
	var turn := 0.0            ## its place on the ring
	var club := false          ## long, and put into the hand: held upright at the left
	var way: StringName = &""  ## for the list of ways to win
	var life := 0.0            ## which piece it is (GadgetKit.life)
	var lost := 0.0


var exo: Node3D
var on := false
var held: Array[Held] = []
## Bodies somebody else has in his hands (the wrecking ball): the palm leaves them alone.
var leave: Callable
## Calls the rail spikes back that stand in things.
var spikes: SpikeCall
## The robot it drags at (its core): too heavy to lift, but the magnet pulls its aim aside.
var tug: RigidBody3D

var _t := 0.0
var _scan := 0
var _spin := 0.0
var _dry := 0.0                ## seconds since it last caught something
var _up := 0.0                 ## seconds left in which things hang in the air after a slam
var _stays := false            ## put into the hand while the button was up: it stays until thrown
var _charge := 0.0             ## what the plate has stored, a tick ago
var _throwing: Array[Held] = []
var _next := 0.0
var _sent := {}                ## what was just thrown is not caught again -> seconds
var _shots := {}               ## rockets and bombs on their way back -> seconds to go on looking
var _ghosts := {}              ## let go and still going through us -> seconds
## Who goes through whom: body -> {id at the physics server: the other}. The palm keeps this itself:
## the engine cannot name one that is gone, and a drum may burst in the air.
var _through := {}
var _loop: RefCounted
var _arcs: GadgetArcs
var _would: Node3D             ## what it would take now, asked every third step
var _would_at := -9
var _heavy: Node3D             ## the robot in sight that is too heavy for it


## Call it every physics step: is the button down?
func hold(down: bool) -> void:
	if _stays:
		if down or held.is_empty():
			_stays = false
		else:
			return
	if down and not on:
		on = true
		_t = 0.0
		_dry = 0.0
		_scan = 0
		_charge = 0.0
		_loop = Fx.loop(&"magnet_hold", exo.get(&"palm_l"))
		_loop.level = 0.0
		_pose(&"palm")
	elif on and not down:
		on = false
		_tug_at(null)
		_stop_loop()
		if held.is_empty():
			_pose(&"")
		else:
			_pose(&"throw")
			_throwing.append_array(held)
			held.clear()
			_throwing.sort_custom(func(a: Held, b: Held) -> bool: return a.kg < b.kg)
			_next = 0.0


## Throws one of them, the heaviest, and keeps the rest. False when the hand is empty.
func throw_one() -> bool:
	_miss_what_is_gone()
	if held.is_empty():
		return false
	var best := held[0]
	for h in held:
		if h.kg > best.kg:
			best = h
	held.erase(best)
	_pose(&"throw")
	_throw(best)
	_dry = -0.2
	_scan = 14
	return true


## Puts something into the hand from outside: a torn-off arm, the door of a car. What it had
## makes room. With the button up it stays there until the pile button throws it.
func take(body: Node3D) -> void:
	if not is_instance_valid(body) or has(body):
		return
	_tug_at(null)
	var kg := Phys.mass(body)
	held.sort_custom(func(a: Held, b: Held) -> bool: return a.kg > b.kg)
	while not held.is_empty() and (weight() + kg > LOAD * 1.3 or held.size() >= MOST):
		_free(held.pop_back())
	_sent.erase(body)
	var h := _take(body, body.is_in_group(&"catchable"))
	h.club = h.size > h.tall * 2.2 and not h.robot and held.size() == 1
	if not on:
		on = true
		_stays = true
		_loop = Fx.loop(&"magnet_hold", exo.get(&"palm_l"))
		_pose(&"palm")


## The exo has slammed the ground: what lay around is in the air for a moment, and light to catch.
func thrown_up(_at: Vector3, _level: float) -> void:
	_up = UP_TIME


## The hook lets go of this: the open palm has it if it can. False when it is shut, or too full.
func hand_over(body: Node3D) -> bool:
	if not on or _stays or held.size() >= MOST or weight() + Phys.mass(body) > LOAD \
			or (GadgetKit.robot_of(body) and Phys.mass(body) > ROBOT_MOST):
		return false
	take(body)
	return true


## Let everything fall: the exo is down.
func drop() -> void:
	_stays = false
	_tug_at(null)
	if on:
		on = false
		_stop_loop()
		_pose(&"")
	if held.is_empty() and _throwing.is_empty():
		return
	Fx.play(&"magnet_drop", _palm())
	for h: Held in held + _throwing:
		_free(h)
	held.clear()
	_throwing.clear()


func weight() -> float:
	var kg := 0.0
	for h in held:
		kg += h.kg
	return kg


func has(body: Node) -> bool:
	return held.any(func(h: Held) -> bool: return h.body == body)


func _palm() -> Vector3:
	var m: Node3D = exo.get(&"palm_l")
	return m.global_position if m else GadgetKit.eye(exo).origin


func _pose(called: StringName) -> void:
	if exo.has_method(&"pose_l"):
		exo.call(&"pose_l", called)


func _stop_loop() -> void:
	if _loop:
		_loop.stop()
		_loop = null


func _physics_process(delta: float) -> void:
	if not _ghosts.is_empty():
		_harden(delta)
	for body: Variant in _through.keys():
		if is_instance_valid(body):
			_let_touch(body as PhysicsBody3D, false)
		else:
			_through.erase(body)
	for body: Variant in _sent.keys():
		_sent[body] -= delta
		if _sent[body] <= 0.0 or not is_instance_valid(body):
			_sent.erase(body)
	if not _shots.is_empty():
		_mind_shots(delta)
	_throw_next(delta)
	_up = maxf(_up - delta, 0.0)
	if held.is_empty() and not on:
		return
	var plate: Object = exo.get(&"plate")
	if plate and plate.has_method(&"level"):
		_charge = maxf(_charge, plate.call(&"level"))
	_t += delta
	_dry += delta
	if on and not _stays:
		_scan -= 1
		if _scan <= 0:
			_scan = 3
			_look_for_more()
	if tug:
		_drag(delta)
	_miss_what_is_gone()
	_carry(held, delta)
	if _loop:
		_loop.level = clampf(0.25 + weight() / LOAD, 0.0, 1.0) if not held.is_empty() else 0.0


## The lines of force, from the hand to everything that hangs on it.
func _process(_delta: float) -> void:
	var pulls := is_instance_valid(tug) and tug.is_inside_tree()
	if held.is_empty() and not pulls:
		if _arcs and _arcs.visible:
			_arcs.clear()
			_arcs.done()
		return
	if _arcs == null:
		_arcs = GadgetArcs.new()
		add_child(_arcs)
	_arcs.clear()
	var hand := _palm()
	if pulls:
		# Two thin lines that end in the air before it: it feels the hand, it does not come.
		var goal := tug.get_global_transform_interpolated() * tug.center_of_mass
		for side: float in [-1.0, 1.0]:
			var end := hand.lerp(goal + tug.global_basis.x * side * 0.8, 0.8)
			_arcs.add(hand, end, 0.4, 2, _t * 0.5 + side)
	for h in held:
		if not is_instance_valid(h.body) or not h.body.is_inside_tree():
			continue
		var heart := GadgetKit.heart(h.body)
		var mid := heart.get_global_transform_interpolated().origin
		var to := mid - hand
		# On its way it glows; in its place it hangs on a few faint lines.
		_arcs.add(hand, hand + to * (1.0 - clampf(h.tall * 0.7 / maxf(to.length(), 0.5), 0.0, 0.5)), 0.55 if h.here else 1.4, 3, h.turn + _t * 0.6)
	_arcs.done()


# ------------------------------------------------------------ catching

## What the palm would take next, held or not: for the mark at the crosshair. Null for nothing.
func would_take() -> Node3D:
	var now := Engine.get_physics_frames()
	if now - _would_at >= 3 or now < _would_at:
		_would_at = now
		var seen := _in_sight()
		_would = seen[0] if not seen.is_empty() else null
	return _would if is_instance_valid(_would) else null


func _look_for_more() -> void:
	var best: Node3D = null
	for body in _in_sight():
		if body.is_in_group(&"catchable"):
			_take(body, true)
		elif best == null:
			best = body
	_tug_at(_heavy if best == null and held.is_empty() else null)
	if best:
		_take(best, false)
	elif _dry > TEAR_AFTER and held.size() < MOST and LOAD - weight() > 150.0 and not _under_fire():
		# Rail spikes first, then the wall.
		if spikes and spikes.call_back():
			_dry = TEAR_AFTER - 0.12
		elif tug == null and (spikes == null or spikes.flying() == 0):
			_tear_out(GadgetKit.eye(exo))


## Everything it could take now: shots first, then the loose thing it wants most.
func _in_sight() -> Array[Node3D]:
	var xf := GadgetKit.eye(exo)
	var look := -xf.basis.z
	var shots: Array[Node3D] = []
	var best: Node3D = null
	var best_score := INF
	var heavy_score := INF
	_heavy = null
	var room := LOAD - weight()
	for body in Phys.around(self, xf.origin + look * REACH * 0.55, REACH * 0.62, Layers.LOOSE | Layers.SHOTS | Layers.ROBOTS, 96):
		if not is_instance_valid(body) or has(body) or _sent.has(body) or (leave.is_valid() and leave.call(body)):
			continue
		var shot := body.is_in_group(&"catchable")
		var mid := GadgetKit.middle(body)
		var to := mid - xf.origin
		var far := to.length()
		if far < 0.3:
			continue
		var wide := asin(clampf(GadgetKit.radius(body) / far, 0.0, 0.95))
		var off := maxf(look.angle_to(to) - wide * 0.7, 0.0)
		if shot:
			if far < SHOT_REACH and off < SHOT_CONE and held.size() + shots.size() < MOST + 3 and _clear(xf.origin, mid, body):
				shots.append(body)
			continue
		var cone := UP_CONE if _up > 0.0 and far < UP_REACH and GadgetKit.speed(body).length_squared() > 2.0 else CONE
		if off > cone or far > REACH or held.size() >= MOST or body.has_meta(&"no_palm") or not Phys.movable(body):
			continue
		var kg := Phys.mass(body)
		var score := far * 0.5 + off * 26.0
		var robot := GadgetKit.robot_of(body)
		if robot and (kg > ROBOT_MOST or (kg > ROBOT_QUICK and robot.has_method(&"is_open") and not robot.call(&"is_open"))):
			if score < heavy_score and _clear(xf.origin, mid, body):
				heavy_score = score
				_heavy = body
			continue
		if kg > room:
			continue
		if score < best_score and _clear(xf.origin, mid, body):
			best_score = score
			best = body
	if best:
		shots.append(best)
	return shots


## It takes hold of a robot that is too heavy to come, or lets it go.
func _tug_at(body: Node3D) -> void:
	var core := GadgetKit.heart(body) as RigidBody3D if is_instance_valid(body) else null
	if core == tug:
		return
	if is_instance_valid(tug):
		GadgetKit.tell(tug, self, &"palm", false)
	tug = core
	if tug:
		GadgetKit.tell(tug, self, &"palm", true)


func _drag(delta: float) -> void:
	var who := GadgetKit.robot_of(tug) if is_instance_valid(tug) else null
	if who == null or who.get(&"dead") == true:
		tug = null
		return
	var mid := GadgetKit.middle(tug)
	var to := _palm() - mid
	if to.length() > TUG_REACH:
		_tug_at(null)
		return
	var kg := Phys.mass(tug)
	Phys.push(tug, to.normalized() * kg * TUG * clampf(1000.0 / kg, 0.1, 1.0) * delta, mid)


## The plate is busy with blows: no time to pull at walls.
func _under_fire() -> bool:
	var plate: Object = exo.get(&"plate")
	return plate != null and plate.get(&"last_eat") is float and float(plate.get(&"last_eat")) < 1.0


## Nothing solid between the eye and the thing: no wall, and no robot that stands before it.
func _clear(from: Vector3, to: Vector3, body: Node3D) -> bool:
	var hit := Phys.ray(self, from, to, Layers.WORLD | Layers.ROBOTS)
	return hit.is_empty() or hit.collider == body or hit.position.distance_to(to) < GadgetKit.radius(body) + 0.3


## Nothing loose in sight: a piece of the wall under the crosshair will do, or of what is left of
## it round the hole that the last piece left.
func _tear_out(xf: Transform3D) -> void:
	var skip: Array[RID] = []
	for h in held:
		for b in GadgetKit.bodies(h.body):
			skip.append(b.get_rid())
	var tries := 0
	var asked := {}
	for i in 15:
		var ring := 0.0 if i == 0 else (0.1 if i < 7 else 0.2)
		var turn := i * TAU / 6.0 if i < 7 else i * TAU / 8.0
		var look := (-xf.basis.z + (xf.basis.x * cos(turn) + xf.basis.y * sin(turn)) * ring).normalized()
		var hit := Phys.ray(self, xf.origin, xf.origin + look * TEAR_REACH, Layers.WORLD | Layers.LOOSE, skip)
		if hit.is_empty() or hit.collider is RigidBody3D or not hit.collider.has_method(&"rip"):
			continue
		var part := [hit.collider, hit.shape]
		if asked.has(part):
			continue
		asked[part] = true
		_dry = 0.0
		var chunk: RigidBody3D = hit.collider.call(&"rip", hit.position, _palm())
		if chunk:
			_take(chunk, false)
			return
		tries += 1
		if tries >= 3:
			return


func _take(body: Node3D, shot: bool) -> Held:
	var h := Held.new()
	h.body = body
	h.life = GadgetKit.life(body)
	h.shot = shot
	h.robot = GadgetKit.robot_of(body) != null
	h.kg = Phys.mass(body)
	if h.kg > 1e6:
		h.kg = 40.0
	h.heft = GadgetKit.heft(h.kg)
	if not shot and not h.robot and GadgetKit.speed(body).length() > 7.0:
		h.way = &"catch"
	var size := GadgetKit.half(body) if not h.robot else Vector3.ONE * GadgetKit.radius(body) * 0.7
	h.axes.sort_custom(func(a: int, b: int) -> bool: return size[a] < size[b])
	h.tall = size[h.axes[1]]
	h.size = size[h.axes[2]]
	h.even = h.size < size[h.axes[0]] * 1.35
	# In its place on the ring as it comes, so that they never cross.
	var cam := GadgetKit.eye(exo)
	var side := cam.basis.inverse() * (GadgetKit.middle(body) - cam.origin)
	h.turn = atan2(side.y, side.x)
	if exo is PhysicsBody3D:
		for b in GadgetKit.bodies(body):
			_ghosts.erase(b)
			_pass(b, exo as PhysicsBody3D)
			for other in held:
				if is_instance_valid(other.body) and other.body is PhysicsBody3D:
					_pass(b, other.body as PhysicsBody3D)
	if held.is_empty():
		Fx.play(&"magnet_on", _palm())
	held.append(h)
	held.sort_custom(func(a: Held, b: Held) -> bool: return a.turn < b.turn)
	_dry = 0.0
	GadgetKit.keep(body, true)
	GadgetKit.mine(body, exo)
	if shot and body.has_method(&"caught"):
		body.call(&"caught", exo)
	var r := GadgetKit.robot_of(body)
	if r and r.has_method(&"hauled"):
		r.call(&"hauled", true)
	GadgetKit.tell(body, exo, &"palm", true)
	caught.emit(body)
	return h


func _miss_what_is_gone() -> void:
	for h in held.duplicate():
		if not _still_there(h):
			held.erase(h)


func _still_there(h: Held) -> bool:
	if not is_instance_valid(h.body):
		return false
	if h.body.is_inside_tree() and not h.body.is_queued_for_deletion() and GadgetKit.life(h.body) == h.life \
			and (h.shot or Phys.movable(h.body)):
		return true
	_free(h)
	return false


# ------------------------------------------------------------ holding

## Keeps everything in its place: on the ring, or at the left like a club.
func _carry(all: Array[Held], delta: float) -> void:
	if all.is_empty():
		return
	var xf := GadgetKit.eye(exo)
	var look := -xf.basis.z
	var ve: Vector3 = exo.get(&"velocity")
	var list: Array[Held] = []
	for h in all:
		if h.club:
			var side := xf.origin + look * (1.7 + h.size * 0.3) - xf.basis.x * (0.95 + h.tall) - xf.basis.y * 0.25
			_steer(h, _off_ground(side, h), ve, look, (xf.basis.y - xf.basis.x * 0.28 + look * 0.3).normalized(), delta)
		else:
			list.append(h)
	if list.is_empty():
		return
	_spin += delta * 0.22
	# How much of the ring each one needs.
	var sum := 0.0
	for h in list:
		sum += _width(h)
	var spread := maxf(sum / TAU, 1.0)
	var spare := maxf(TAU - sum, 0.0) / list.size()
	# One alone hangs at the bottom, a small one on the side of the palm; two left and right.
	var ang := -PI * 0.5 - _width(list[0]) * 0.5 - spare * 0.5
	if list.size() == 1:
		ang -= clampf(0.7 - list[0].size * 0.5, 0.0, 0.7)
	elif list.size() == 2:
		ang -= PI * 0.5
	else:
		ang += _spin
	for h in list:
		var w := (_width(h) + spare) if sum < TAU else _width(h) * TAU / sum
		ang += w * 0.5
		var out := xf.basis.x * cos(ang) + xf.basis.y * sin(ang)
		var deep := 3.3 + maxf(h.size - 0.9, 0.0) * 0.7
		# Looking down it comes closer, or it would lie on the street.
		if look.y < -0.1:
			deep = clampf((xf.origin.y - exo.global_position.y - 0.5) / -look.y, 1.9, deep)
		var place := xf.origin + look * deep + out * (HOLE + h.tall) * spread
		_steer(h, _off_ground(place, h), ve, look, look.cross(out), delta)
		ang += w * 0.5


## Something big would stand in the street: it comes up until it just touches it.
func _off_ground(place: Vector3, h: Held) -> Vector3:
	var top := place + Vector3.UP * 2.0
	var hit := Phys.ray(self, top, place + Vector3.DOWN * (h.tall + 0.2), Layers.WORLD)
	if not hit.is_empty() and hit.normal.y > 0.6:
		place.y = maxf(place.y, hit.position.y + h.tall + 0.12)
	return place


func _width(h: Held) -> float:
	return 2.0 * atan2(h.size + 0.12, HOLE + h.tall)


## To its place, with its thin side towards `look` and its long one along `along`.
func _steer(h: Held, place: Vector3, ve: Vector3, look: Vector3, along: Vector3, delta: float) -> void:
	h.t += delta
	var rb := GadgetKit.heart(h.body) as RigidBody3D
	if rb == null:
		# A shot that is no rigid body: it is simply carried.
		h.body.global_position = h.body.global_position.lerp(place, 1.0 - exp(-14.0 * delta))
		h.here = true
		return
	var mid := GadgetKit.middle(h.body)
	var to := place - mid
	var far := to.length()
	var rel := GadgetKit.speed(h.body) - ve
	var a: Vector3
	if not h.here:
		# Flat out, and braking just in time.
		var brake := lerpf(150.0, 70.0, h.heft)
		var want := to.normalized() * minf(lerpf(38.0, 22.0, h.heft), sqrt(2.0 * brake * far))
		a = ((want - rel) / delta).limit_length(lerpf(320.0, 130.0, h.heft))
		if far < 0.7 or (h.t > 0.8 and far < 1.6):
			h.here = true
			Fx.play(&"magnet_catch", mid, clampf(h.kg / 300.0, 0.4, 3.0), -look)
	else:
		var w := lerpf(17.0, 8.5, h.heft)
		a = (to * w * w - rel * 1.7 * w).limit_length(lerpf(260.0, 110.0, h.heft))
	# Stuck behind something.
	h.lost = h.lost + delta if h.here and far > 5.0 else 0.0
	if h.lost > 0.7:
		held.erase(h)
		_free(h)
		return
	var st := PhysicsServer3D.body_get_direct_state(rb.get_rid())
	GadgetKit.shove(h.body, (a - st.total_gravity) * delta)
	if h.robot:
		return
	var turn := Vector3(0.5, 0.9, 0.3) * 0.8
	if not h.even:
		turn = _to_face(h, st.transform.basis, look, along) * 9.0
	rb.angular_velocity = st.angular_velocity.lerp(turn.limit_length(9.0), 1.0 - exp(-10.0 * delta))


## The turn (radians, as an axis) that brings its thin side to `thin` and its long one to `along`.
func _to_face(h: Held, now: Basis, thin: Vector3, along: Vector3) -> Vector3:
	var a := now[h.axes[0]].normalized()
	var c := now[h.axes[2]].normalized()
	var goal_a := thin * (1.0 if a.dot(thin) >= 0.0 else -1.0)
	var goal_c := along * (1.0 if c.dot(along) >= 0.0 else -1.0)
	# The least turn for the thin side, then round it for the long one.
	var first := a.cross(goal_a)
	var turn := first.normalized() * a.angle_to(goal_a) if first.length() > 0.001 else Vector3.ZERO
	var c2 := c.rotated(turn.normalized(), turn.length()) if turn.length() > 0.001 else c
	return turn + goal_a * c2.signed_angle_to(goal_c, goal_a)


# ------------------------------------------------------------ throwing

func _throw_next(delta: float) -> void:
	if _throwing.is_empty():
		return
	_next -= delta
	for h in _throwing.duplicate():
		if not _still_there(h):
			_throwing.erase(h)
	while _next <= 0.0 and not _throwing.is_empty():
		_throw(_throwing.pop_front())
		_next += RIPPLE
	_carry(_throwing, delta)


func _throw(h: Held) -> void:
	# What it holds, and what it has just thrown, is in the way of the crosshair, not what is meant.
	var skip: Array[RID] = []
	for other: Held in _throwing + held + ([h] as Array[Held]):
		for b in GadgetKit.bodies(other.body):
			skip.append(b.get_rid())
	for body: Variant in _sent:
		if is_instance_valid(body) and body is CollisionObject3D:
			skip.append((body as CollisionObject3D).get_rid())
	var from := GadgetKit.middle(h.body)
	var ve: Vector3 = exo.get(&"velocity")
	var fast := lerpf(60.0, 36.0, h.heft) * (1.0 + 0.6 * _charge)
	# A rocket flies straight, a stone and a keg do not.
	var heart := GadgetKit.heart(h.body) as RigidBody3D
	var falls := heart.gravity_scale if heart else 0.0
	var v := GadgetKit.throw_at(exo, from, fast, skip, GadgetKit.gravity() * falls, h.body) + ve * 0.25
	GadgetKit.mine(h.body, exo)
	if h.way != &"":
		GadgetKit.way(h.body, h.way, 3.0)
	_free(h, true)
	_sent[h.body] = 1.2
	if h.shot and h.body.has_method(&"thrown"):
		h.body.call(&"thrown", exo, v)
		_shots[h.body] = 4.0
	else:
		GadgetKit.shove(h.body, v - GadgetKit.speed(h.body))
		var rb := h.body as RigidBody3D
		if rb and not h.robot:
			rb.angular_velocity += v.normalized().cross(Vector3.UP) * -lerpf(9.0, 3.0, h.heft)
	Fx.play(&"magnet_throw", from, clampf(h.kg / 300.0, 0.5, 3.0) * (1.0 + _charge), v)
	# It pushes back a little.
	if exo.has_method(&"kick"):
		exo.call(&"kick", -v.normalized() * clampf(h.kg / 450.0, 0.15, 2.6))
	threw.emit(h.body)


## A shot thrown back jams the robot it strikes: that one stands open for a moment. It has to be asked
## a step ahead, the shot is gone the moment it touches.
func _mind_shots(delta: float) -> void:
	for k: Variant in _shots.keys():
		_shots[k] -= delta
		if not is_instance_valid(k) or not k.is_inside_tree() or k.collision_layer == 0 or _shots[k] <= 0.0:
			_shots.erase(k)
			continue
		var step := GadgetKit.speed(k) * delta
		for body in Phys.around(self, GadgetKit.middle(k) + step, step.length() * 0.6 + 0.5, Layers.ROBOTS, 4):
			var who := GadgetKit.robot_of(body)
			if who:
				GadgetKit.open_up(who, JAMMED, &"jam")
				_shots.erase(k)
				break


func _free(h: Held, thrown := false) -> void:
	if not is_instance_valid(h.body):
		return
	if GadgetKit.life(h.body) == h.life:
		GadgetKit.keep(h.body, false)
		if h.shot and not thrown and h.body.is_inside_tree() and not h.body.is_queued_for_deletion() and h.body.has_method(&"thrown"):
			# A keg or a rocket that is only let go still goes off: its fuse runs again.
			h.body.call(&"thrown", exo, GadgetKit.speed(h.body))
	GadgetKit.tell(h.body, exo, &"palm", false)
	var r := GadgetKit.robot_of(h.body)
	if r and r.has_method(&"hauled"):
		r.call(&"hauled", false)
	for b in GadgetKit.bodies(h.body):
		_ghosts[b] = 0.45


## These two go through each other from now on.
func _pass(b: PhysicsBody3D, other: PhysicsBody3D) -> void:
	b.add_collision_exception_with(other)
	if not _through.has(b):
		_through[b] = {}
	_through[b][other.get_rid()] = other


## What was let go is not solid for the exo, nor for the others, until it is well away.
func _harden(delta: float) -> void:
	for body: Variant in _ghosts.keys():
		if not is_instance_valid(body):
			_ghosts.erase(body)
			continue
		_ghosts[body] -= delta
		if _ghosts[body] <= 0.0:
			_ghosts.erase(body)
			_let_touch(body as PhysicsBody3D, true)


## Everything it went through is solid for it again, or only what is gone meanwhile.
func _let_touch(b: PhysicsBody3D, all: bool) -> void:
	var friends: Dictionary = _through.get(b, {})
	for rid: RID in friends.keys():
		if all or not is_instance_valid(friends[rid]):
			PhysicsServer3D.body_remove_collision_exception(b.get_rid(), rid)
			friends.erase(rid)
	if friends.is_empty():
		_through.erase(b)
