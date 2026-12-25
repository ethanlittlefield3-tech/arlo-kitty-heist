extends "res://robots/finish/moves/truck_end.gd"
## The Hive Truck's own end from behind: he takes its door off the street, slams it shut on the nest
## and nails it to its frame. What is in there wants out: the box swells and bursts, right after he
## has leapt off it. A door that is shut already is nailed at once.

const NEAR := 7.6                    ## metres from the eye to the doorway, one leap
const DOORWAY := Vector3(0, 2.9, 4.5)
const TALL := 2.33                   ## metres from its hinge to its free edge
const FACE := 0.15                   ## and from there to its outer side
const HEAVE := 0.3                   ## seconds from the hand closing to the door in its frame
const NAIL := 0.2                    ## and from there to the pile
const SWELL := 0.48                  ## seconds it holds then

var slam_at := 0.0
var nail_at := 0.0

var _go := 0.2                       ## he is there
var _was := 0.0                      ## radians the door hung open
var _door: RobotPart
var _gone := false                   ## it has burst


static func at_hand(r: Robot, who: Exo) -> Vector3:
	var l := he_is_at(r, who)
	if not l.is_finite() or l.z < 1.2 or not r.has(&"door") or l.distance_to(DOORWAY) > NEAR:
		return Vector3.INF
	return space(r) * DOORWAY


func _write() -> void:
	title = &"shut"
	_door = robot.part(&"door")
	var up := (_door.holder.global_basis.inverse() * _door.global_basis).y
	_was = atan2(up.z, up.y)
	if _was > 0.3:
		_heave_keys()
	else:
		_was = 0.0
		_go = leap(Vector3(-0.15, 3.0, 5.9), Vector3(2.9, 2.6, 5.7), Vector3(0, 5.6, 6.0))
		slam_at = _go
		key(&"look", 0.0, _on_door(0.15, 1.2))
		key(&"left", 0.0, _palm.bind(Vector3(-0.3, 1.45, FACE + 0.5)))
		beat(0.02, func() -> void: hands()._drop())
		beat(_go, _slam)
	_nail_keys()


## The door lies open: up with it, and shut.
func _heave_keys() -> void:
	_go = leap(Vector3(-0.2, 1.22, 7.1), Vector3(2.9, 2.0, 5.9), Vector3(0, 5.0, 7.0))
	slam_at = _go + HEAVE
	key(&"eye", _go, at(-0.2, 1.22, 7.1))
	key(&"eye", _go + 0.05, at(-0.2, 1.3, 7.2))
	key(&"eye", _go + 0.17, at(-0.15, 2.3, 7.75))
	key(&"kneel", 0.0, 0.0)
	key(&"kneel", _go * 0.6, 0.95)
	key(&"kneel", _go + 0.1, 0.5)
	key(&"kneel", _go + 0.2, 0.0)
	key(&"look", 0.0, at(0, 2.6, 4.2))
	key(&"look", _go * 0.5, at(0, 2.2, 4.4))
	key(&"look", _go, at(-0.1, 0.55, 6.0))
	key(&"look", _go + 0.15, _on_door(-0.05, 2.0))
	key(&"look", slam_at, _on_door(0.12, 1.25))
	# Its free edge lies on the street: the hand goes under it, and further down on its outer side as
	# soon as it stands.
	var edge := func(off: float) -> Transform3D:
		var d := _swung()
		var place := Vector3(-0.25, TALL - 0.06 + off, FACE + 0.02)
		# Where the truck has sagged, the edge has sunk into the street: he takes it that much higher up.
		var sunk := space(robot).origin.y + 0.26 - (d * place).y
		if sunk > 0.0 and d.basis.y.y < -0.3:
			place.y += sunk / d.basis.y.y
		return Seen.hand(d * place, -d.basis.y, d.basis.z)
	key(&"left", 0.0, edge.bind(0.5))
	key(&"left", _go, edge.bind(0.0))
	key(&"left", _go + HEAVE * 0.5, edge.bind(0.0))
	key(&"left", _go + HEAVE * 0.66, _palm.bind(Vector3(-0.34, 1.75, FACE + 0.22)))
	key(&"grip", 0.0, 0.0)
	key(&"grip", _go, 0.6)
	key(&"grip", _go + HEAVE * 0.5, 0.6)
	key(&"grip", _go + HEAVE * 0.62, 0.0)
	beat(0.02, throw_in.bind(Vector3(0, 2.7, 3.6)))
	beat(_go, _take_hold)
	beat(slam_at, _slam)


## Held shut with the flat hand, the pile through it beside that.
func _nail_keys() -> void:
	nail_at = slam_at + NAIL
	key(&"left", slam_at, _palm.bind(Vector3(-0.3, 1.3, FACE)))
	key(&"left", nail_at + 0.05, _palm.bind(Vector3(-0.3, 1.3, FACE)))
	key(&"left", nail_at + 0.08, null)
	key(&"eye", slam_at, at(-0.12, 3.0, 5.82))
	key(&"eye", nail_at - 0.05, at(-0.12, 3.02, 5.8))
	key(&"eye", nail_at + 0.05, at(-0.05, 3.05, 5.95))
	key(&"look", nail_at, _on_door(0.2, 1.2))
	drive(_on_door(0.42, 1.28), maxf(slam_at - 0.1, 0.03), nail_at)
	key(&"right", nail_at + 0.1, null)
	beat(nail_at, _nail)
	long = nail_at + 0.12
	tail = SWELL + 0.3
	beat(nail_at + 0.1, _leave)


## A place on its outer side, `x` to his right... seen from behind the truck its right is his right.
func _on_door(x: float, high: float) -> Callable:
	return func() -> Vector3: return Seen.at(_door) * Vector3(x, high, FACE)


## The flat hand on it, fingers up.
func _palm(place: Vector3) -> Transform3D:
	var d := _swung()
	return Seen.hand(d * place, d.basis.y, d.basis.z)


## The door in the picture in which his hand gets there. It swings too fast to be looked up.
func _swung() -> Transform3D:
	return Seen.at(_door.holder) * _hung(ahead)


## How it hangs on the box at that second.
func _hung(when: float) -> Transform3D:
	var open := _was * (1.0 - pow(clampf((when - _go) / HEAVE, 0.0, 1.0), 1.7))
	if when > slam_at:
		# They throw themselves against it from inside.
		open = 0.09 * _bump(when - slam_at - 0.05) + 0.06 * _bump(when - slam_at - 0.13) + 0.03 * _bump(when - nail_at - 0.03)
	return Transform3D(Basis(Vector3.RIGHT, open), _door.rest.origin)


# --- what happens --------------------------------------------------------------------------

func _take_hold() -> void:
	Fx.hit(Seen.at(_door) * Vector3(-0.25, TALL, 0), Vector3.UP, 0.8, &"metal")
	Fx.play(&"metal_groan", space(robot) * Vector3(0, 1.75, 4.5), 1.0, Vector3.UP)
	exo.eye.push(Vector3(0, -0.1, -0.2), Vector3(-0.15, 0.0, 0.1))


func _slam() -> void:
	var where := Seen.at(_door) * Vector3(0, 1.3, FACE)
	var out := space(robot).basis.z
	Fx.play(&"truck_door", where, 1.6, out)
	Fx.play(&"truck_jam", where, 1.2, out)
	Fx.hit(where + Vector3.UP * 0.8, out, 1.4, &"metal")
	Game.hitstop(0.05)
	exo.eye.push(Vector3(0, 0.0, -0.8), Vector3(-0.3, 0.1, 0.15))


func _nail() -> void:
	var on_it: Vector3 = _on_door(0.42, 1.28).call()
	var way := (on_it - (space(robot) * Vector3(0.42, 3.05, 6.4))).normalized()
	stroke(on_it, way, 0.9)
	Fx.play(&"spike_set", on_it, 1.4, -way)
	var s := RailSpike.new()
	s.exo = exo
	s.plant(_door, on_it, way)
	# It holds the door, no more: what ends the truck is on the other side.
	s.set_physics_process(false)


## Off it backwards, his eyes on it: it is about to go.
func _leave() -> void:
	keep_apart(0.8)
	seal()
	(robot as HiveTruck).shut_in(exo, SWELL)
	exo._leave_floor()
	leave(space(robot).basis * Vector3(-0.5, 0, 10.0) + Vector3.UP * 3.4)
	exo.eye.push(Vector3(0, -0.2, 0.9), Vector3(0.4, 0.0, 0.1))
	key(&"look", t, at(0, 2.5, 3.0))


func _trail(_dt: float) -> void:
	if not _gone and is_instance_valid(robot) and robot.dead:
		_gone = true
		Game.slowmo(0.35, 0.2)
		exo.eye.push(Vector3(0, 0.1, 1.2), Vector3(0.6, 0.1, 0.3))


# --- how it is bent ------------------------------------------------------------------------

func _bend(dt: float) -> void:
	super(dt)
	puppet.pose(_door, _hung(t))
	var nod := -0.03 * knock(slam_at, 9.0) - 0.02 * knock(nail_at, 9.0)
	puppet.lean = Transform3D(Basis(Vector3.RIGHT, nod), Vector3(0, -0.05 * knock(slam_at, 9.0), -0.12 * knock(slam_at, 7.0)))
	glow(1.0 + 1.6 * rise(_go, slam_at) * (0.7 + 0.3 * sin(t * 61.0)))


## Up and back again within a tenth of a second.
static func _bump(since: float) -> float:
	return sin(clampf(since / 0.09, 0.0, 1.0) * PI)
