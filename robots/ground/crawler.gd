class_name Crawler
extends Robot
## What the Hive Truck lets out, and who lives on the Landlord: a biter on six legs, no higher than
## your knee, and never alone. It runs over whatever is in its way, up walls and over roofs, squats,
## leaps and bites. One jab breaks it. What it is good for: it can be picked up and thrown.
##
## It is one body and one mesh (`CrawlerLook`): its shader moves the legs.

enum {RUN, WIND, LEAP, SITS, FALLS}

const RIDE := 0.44             ## metres its middle is above what it runs on
const REACH := 1.25            ## metres down it feels for the ground
const PACE := 8.2              ## m/s on the street
const CLIMB := 6.4             ## and up a wall
const ACCEL := 34.0
const G := 12.0

const WIND_UP := 0.5           ## seconds it squats before it leaps
const FAR := 7.5               ## it leaps from this far (m)
const DECK := 11.0             ## from below at somebody on a deck that nothing leads up to
const RING := 5.2              ## and runs round the player that far away until it is its turn
const TOUCH := 1.15            ## metres from its middle to the player's: it bites
const BITE := 9.0
const AT_ONCE := 2             ## of all of them that squat or leap at the same time
const APART := 1.15           ## seconds between two that begin
const SPLAT := 7.5             ## m/s: thrown against something harder than that, it is done for
const UP_THERE := 4.5          ## metres: who is that much higher stands on something it has to climb
const LOOKS := 16              ## ways round him it looks for a wall that leads up to him
const HOLE := 4.5              ## metres of open windows it runs across on its way up
const THROWN := 30.0           ## points it hurts what it is thrown at with, at 20 m/s

const ON := Layers.WORLD | Layers.LOOSE

## It squats: it is going to leap in half a second. It leaps. It has bitten: `got` is what it did.
signal winds
signal leaps(at: Vector3)
signal bites(got: float)

var doing := RUN
## Seconds in it.
var t := 0.0
## What it stands on faces this way: up on the street, sideways on a wall.
var normal := Vector3.UP
## It has something under its feet, and that is flat enough to leap from.
var holds := false
var firm := false
## Somebody threw it, or is about to: it breaks on what it hits.
var thrown := false

var _look: MeshInstance3D
var _way := Vector3.FORWARD     # where it runs, along what it stands on
var _high := RIDE               # metres to what is under it
var _air := 0.0
var _wait := 0.0                # seconds until it wants to leap again
var _side := 1.0                # which way round the player it goes
var _set_v := Vector3.ZERO      # its speed as it left it
var _bit := false
var _by: Node                   # who threw it
var _sees_ := false
var _n := 0
var _path := PackedVector3Array()
var _was := Vector3.ZERO        # where it was a while ago
var _onto := Vector3.UP         # the other side of a corner it is going round
var _onto_left := 0.0
var _look_at := 0.0             # when it looks how far it got
var _up := {}                   # the wall that leads up to him: `at`, some metres over its head, and `n`
var _up_best := {}              # the best of this round of looks
var _looked := 0
var _jump := Vector3.INF        # there it leaps at once
var _wall := Vector3.ZERO       # the way the wall faces that it leaps at
var _above := false             # he is up on something
var _shun := Vector3.ZERO       # a wall that did not do, for so long
var _shun_left := 0.0
var _round := PackedVector3Array()   # out, up and back in again: past a ledge
var _round_t := 0.0
var _held_up := 0.0             # seconds something has kept it from going up
var _slide := Vector3.ZERO      # along a wall that leads nowhere, for so long
var _slide_left := 0.0
var _hole := 0.0                # seconds it has run across an open window
var _stray := 0.0               # seconds it runs somewhere else, because it got nowhere
var _stray_to := Vector3.ZERO
var _step := 0.0                # its legs: where in their step, how far, squatting, drawn in
var _strides := 0.0
var _fold := 0.0
var _curl := 0.0

static var _all: Array[Crawler] = []
static var _began := -999       # physics frame the last one squatted down
static var _hum: Node3D         # one sound for all of them, where the nearest is
static var _hum_loop: Object
static var _hum_at := -1


func _build() -> void:
	hud_name = "CRAWLER"
	max_hull = 8.0
	size = 0.4
	alert = true
	_look = CrawlerLook.make()
	var body := CapsuleShape3D.new()
	body.radius = 0.27
	body.height = 0.98
	core = add_part(&"core", 90.0, null, Transform3D(Basis.IDENTITY, Vector3(0, RIDE, 0)), _look, [[body, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, 0.02, 0))]])
	core.armor = 1.0
	core.impact_scale = 0.0          # what hurts it in a fall is up to `_part_hit`
	core.collision_mask = Layers.ROBOT_MASK & ~Layers.PLAYER
	core.can_sleep = false


func _ready_robot() -> void:
	add_to_group(&"crawlers")
	_all.append(self)
	_n = randi() % 60
	_side = 1.0 if randf() > 0.5 else -1.0
	_wait = randf_range(0.2, 1.4)
	_way = -core.global_basis.z
	_was = core.global_position


func _ready() -> void:
	super()
	react.top_speed = PACE
	react.falls = false              # it finds its own feet: `_fall`
	react.smash = 0.0
	react.arms = 0.0
	react.lifts = 0.0
	react.temper = 0.0
	react.limps_at = 0.0
	react.carries = 3.0
	react.patience = 1.2


func _exit_tree() -> void:
	_all.erase(self)
	_hush()


func center() -> Vector3:
	return core.global_position if is_instance_valid(core) else global_position


# ------------------------------------------------------------ what it wants


func _go(to: int) -> void:
	doing = to
	t = 0.0
	_onto_left = 0.0
	_look_at = 0.0
	_round.clear()
	_hole = 0.0


## Where it bites: the player's chest.
func prey() -> Vector3:
	if not is_instance_valid(target):
		return center() + _way * 10.0
	return target.call(&"chest") if target.has_method(&"chest") else target.global_position + Vector3.UP * 1.3


func _brain(dt: float) -> void:
	_wait -= dt
	if doing != RUN or not firm or not is_instance_valid(target) or target.get(&"alive") == false:
		return
	if _n % 7 == 0:
		_sees_ = Phys.ray(self, center() + normal * 0.3, prey(), Layers.WORLD).is_empty()
	var to := prey() - center()
	# From a low roof or a deck that nothing leads up to it gets him from below.
	var deck := _above and _up.is_empty() and _looked > LOOKS
	if _wait <= 0.0 and _sees_ and to.length() < (DECK if deck else FAR) and to.length() > 1.4 and to.y < (DECK if deck else 5.0) and _my_turn():
		_go(WIND)
		winds.emit()


## Never more than two of them at once, and one after the other.
func _my_turn() -> bool:
	var now := Engine.get_physics_frames()
	if now >= _began and now - _began < int(APART * 60.0):
		return false
	var busy := 0
	for c in _all:
		if is_instance_valid(c) and not c.dead and (c.doing == WIND or c.doing == LEAP):
			busy += 1
	if busy >= AT_ONCE:
		return false
	_began = now
	return true


## Where it runs, as far as the street and the houses let it: a direction, not a place.
func _wants() -> Vector3:
	if _stray > 0.0:
		return _stray_to
	var at := center()
	var goal := prey() - Vector3.UP * 1.0
	_above = goal.y - at.y > UP_THERE
	if _slide_left > 0.0 and normal.y > 0.6:
		return _slide
	if _above:
		if absf(normal.y) <= 0.6:
			return _up_the_wall(at)
		_look_up(goal)
		goal = _foot(at, goal)
	else:
		_up = {}
		_looked = 0
	var to := goal - at
	var flat := Vector3(to.x, 0, to.z)
	if normal.y > 0.6 and flat.length() < RING + 1.5 and absf(to.y) < 3.5 and _wait > -1.5 and not _above:
		# Round and round, until it may.
		var out := flat.normalized()
		return (out.cross(Vector3.UP) * _side + out * clampf((flat.length() - RING) * 0.5, -1.0, 1.0)).normalized()
	if normal.y > 0.6 and at.y < 2.5 and goal.y < 3.0 and flat.length() > 9.0:
		# From street to street it goes round the houses, like everybody else.
		var map := DriveMap.of(self)
		if _n % 40 == 0:
			_path = PackedVector3Array() if map.clear(at, goal, true) else map.way(at, goal)
		while _path.size() > 0 and Vector2(_path[0].x - at.x, _path[0].z - at.z).length() < 2.4:
			_path.remove_at(0)
		if _path.size() > 0:
			return Vector3(_path[0].x - at.x, 0, _path[0].z - at.z).normalized()
	return to.normalized()


## He is up on something. Round him, one way a tick: is there a wall that goes up to him with nothing
## in its way? It looks some metres over its own head, where a house is closed also when it stands
## open on the street. The nearest one is its way up.
func _look_up(goal: Vector3) -> void:
	if _looked % LOOKS == 0:
		_up = _up_best
		_up_best = {}
	var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * (_looked % LOOKS) / LOOKS)
	_looked += 1
	var at := center()
	var high := minf(at.y + 5.0, goal.y - 0.4)
	var middle := Vector3(goal.x, high, goal.z)
	for r: float in [6.0, 13.0, 21.0, 30.0, 40.0]:
		var from := middle + out * r
		if not Phys.ray(self, from, Vector3(from.x, goal.y + 1.0, from.z), Layers.WORLD).is_empty():
			continue                                # still under his roof
		var wall := Phys.ray(self, from, middle, Layers.WORLD)
		if wall.is_empty() or absf((wall.normal as Vector3).y) > 0.3 or _shun_left > 0.0 and _shun.distance_to(wall.position) < 5.0:
			return
		var n: Vector3 = wall.normal
		var line: Vector3 = wall.position
		var far := Vector2(line.x - at.x, line.z - at.z).length()
		var free := false
		for off: float in [0.25, 0.9, 1.9]:
			var foot := line + n * off
			free = Phys.ray(self, foot, Vector3(foot.x, goal.y + 0.5, foot.z), Layers.WORLD).is_empty()
			if free:
				break
			far += 6.0                              # ledges to get round
		if not free:
			return
		# One that ends below him leads to another roof, and from there it has to look again.
		var top := Vector3(line.x, goal.y - 1.5, line.z) + n * 0.25
		if Phys.ray(self, top, top - n * 1.2, Layers.WORLD).is_empty():
			far += 25.0
		if _up_best.is_empty() or far < _up_best.far:
			_up_best = {at = wall.position, n = n, far = far}
		return


## The place on the street it runs to when he is up there: in front of that wall. Closed down here it
## runs straight at it and up; else it leaps, over the shop windows. When nothing leads up to him it
## prowls round the spot below him.
func _foot(at: Vector3, goal: Vector3) -> Vector3:
	if _up.is_empty():
		var out := Vector3(at.x - goal.x, 0, at.z - goal.z)
		out = out.normalized() if out.length() > 0.3 else Vector3.RIGHT
		return Vector3(goal.x, at.y, goal.z) + out.rotated(Vector3.UP, 0.8 * _side) * 6.0
	var wall: Vector3 = _up.at
	var n: Vector3 = _up.n
	if _before_the_wall(at) and firm and normal.y > 0.6:
		var closed := Phys.ray(self, at, at - n * 6.5, Layers.WORLD)
		if not closed.is_empty() and absf((wall - (closed.position as Vector3)).dot(n)) < 0.7:
			return at - n * 8.0
		if (at - wall).dot(n) > 3.0 and _arc_is_free(at, wall + n * 0.3):
			_jump = wall
		elif (at - wall).dot(n) < 4.6 and (at - wall).dot(n) > 3.6:
			_shuns(wall)                            # not from here, whatever is in the way
	return Vector3(wall.x, at.y, wall.z) + n * 4.0


## The next ways up it looks for are others: this one did not do.
func _shuns(wall: Vector3) -> void:
	_shun = wall
	_shun_left = 7.0
	_up_best = {}
	_up = {}
	_looked = 1


static func _arc_time(from: Vector3, to: Vector3) -> float:
	return clampf(Vector2(to.x - from.x, to.z - from.z).length() / 7.0, 0.45, 0.8)


## Nothing in the way of a leap from there to there.
func _arc_is_free(from: Vector3, to: Vector3) -> bool:
	var time := _arc_time(from, to)
	var v := (to - from) / time + Vector3.UP * 0.5 * G * time
	var was := from
	for k in range(1, 5):
		var s := time * k / 4.0
		var on := from + v * s + Vector3.DOWN * 0.5 * G * s * s
		if not Phys.ray(self, was, on, Layers.WORLD).is_empty():
			return false
		was = on
	return true


## It stands in front of the wall that leads up to him, near enough to go at it.
func _before_the_wall(at: Vector3) -> bool:
	if _up.is_empty():
		return false
	var off := at - (_up.at as Vector3)
	off.y = 0.0
	return off.dot(_up.n) > 0.1 and off.length() < 6.0


## On the wall: up, and over to where it knows that nothing is in the way.
func _up_the_wall(at: Vector3) -> Vector3:
	var n := Vector3(normal.x, 0, normal.z).normalized()
	if _up.is_empty() or n.dot(_up.n) < 0.8 or absf((at - (_up.at as Vector3)).dot(_up.n)) > 1.5:
		return Vector3.UP
	var along := Vector3.UP.cross(n)
	return (Vector3.UP + along * clampf(((_up.at as Vector3) - at).dot(along) * 0.6, -1.0, 1.0)).normalized()


## Nothing to climb: no room over its head (it is under a truck), or he is up there and this wall does
## not lead to him and is too high to go over it. It runs along it.
func _runs_along(at: Vector3, wall: Vector3) -> bool:
	if normal.y < 0.6 or absf(wall.y) > 0.6:
		return false
	if Phys.ray(self, at, at + Vector3.UP * 1.3, ON).is_empty():
		if not _above or _before_the_wall(at):
			return false
		var tall := false
		for up: float in [1.7, 2.6, 3.6]:
			tall = tall or not Phys.ray(self, at + Vector3.UP * up, at + Vector3.UP * up + _way * 2.2, Layers.WORLD).is_empty()
		if not tall:
			return false
	var along := wall.cross(Vector3.UP).normalized()
	_slide = along if along.dot(_way) + 0.2 * _side > 0.0 else -along
	_slide = (_slide + wall * 0.15).normalized()
	_slide_left = 0.45
	return true


## That direction along what it stands on.
func _along(want: Vector3) -> Vector3:
	var flat := want - normal * want.dot(normal)
	if _above and absf(normal.y) <= 0.6:
		return flat.normalized() if flat.length() > 0.02 else _way
	if normal.y < 0.6 and (want.dot(normal) < -0.15 or want.y > 0.15):
		# What it wants is behind this wall or on top of it: up.
		var up := (Vector3.UP - normal * normal.y).normalized()
		return (up + flat.limit_length(1.0) * 0.4).normalized()
	return flat.normalized() if flat.length() > 0.02 else _way


# ------------------------------------------------------------ how it moves


func _move(dt: float) -> void:
	t += dt
	_n += 1
	if center().y < -25.0:
		die()
		return
	_mind_grip()
	match doing:
		RUN: _run(dt)
		WIND: _squat(dt)
		LEAP: _fly(dt)
		SITS: _sit(dt)
		FALLS: _fall(dt)
	_set_v = core.linear_velocity
	_sound()


## Somebody has it, or something hit it: it lets go of the ground.
func _mind_grip() -> void:
	var held := _held()
	if held:
		thrown = true
		_by = target
	if doing == FALLS:
		return
	var got := core.linear_velocity - _set_v
	var own := _set_v.length()
	if own > 0.1:
		# Stopped by a wall is not thrown: what only takes its own speed away does not count.
		got += _set_v / own * clampf(-got.dot(_set_v / own), 0.0, own)
	if held or stun_left > 0.0 or (doing != LEAP and got.length() > 4.5):
		_go(FALLS)


func _held() -> bool:
	if is_hauled:
		return true
	for h: Array in _hooks.get(core, []):
		if h[1] == &"palm" or h[1] == &"puck" or h[1] == &"grapple":
			return true
	return false


## What is under it, and what comes up in front of it: it puts its feet on that.
func _sense(dt: float, looks := true) -> void:
	var at := core.global_position
	if _onto_left > 0.0:
		# From one side of a corner to the other. It does not look back.
		_onto_left -= dt
		normal = _bend(_onto, 1.0 - exp(-20.0 * dt))
		holds = true
		firm = false
		var there := Phys.ray(self, at + _onto * 0.2, at - _onto * 1.7, ON)
		_high = (at - (there.position as Vector3)).dot(_onto) if not there.is_empty() else _high
		if not there.is_empty() and _high < RIDE * 1.4 and normal.dot(_onto) > 0.96:
			_onto_left = 0.0
		return
	var under := Phys.ray(self, at + normal * 0.2, at - normal * REACH, ON)
	firm = not under.is_empty()
	holds = firm
	var n := normal
	if firm:
		_high = (at - (under.position as Vector3)).dot(normal)
		n = under.normal
	_hole = _hole + dt if not firm and _goes_on_above(at) else 0.0
	if _hole > 0.0:
		holds = true
		_high = RIDE
		return
	if looks:
		var ahead := Phys.ray(self, at, at + _way * 1.3, ON)
		var stops: bool = not ahead.is_empty() and (ahead.normal as Vector3).dot(normal) < 0.7
		if absf(normal.y) < 0.4 and _way.y > 0.5:
			# On its way up: does something jut out over it, or hold it by its back?
			_held_up = _held_up + dt if t > 0.4 and core.linear_velocity.dot(_way) < 1.5 else 0.0
			if stops and ahead.normal.y < -0.4 or _held_up > 0.12:
				_held_up = 0.0
				if not _past_a_ledge(at):
					_lets_go()
				return
		if stops and ahead.normal.y > -0.4 and not _runs_along(at, ahead.normal):
			_turn_corner(ahead.normal, at.distance_to(ahead.position))
			return
		if not firm:
			# Over an edge: what was under it goes on round the corner.
			var over := at - normal * 0.8
			var back := Phys.ray(self, over, over - _way * 1.5, ON)
			if not back.is_empty() and (back.normal as Vector3).dot(normal) < 0.8:
				_turn_corner(back.normal, 0.1)
				return
	normal = _bend(n, 1.0 - exp(-15.0 * dt))


## Something juts out over it. Out from the wall, up past it, and back to the wall; or onto the roof,
## when that was the last of it. False: it is a ceiling.
func _past_a_ledge(at: Vector3) -> bool:
	var n := Vector3(normal.x, 0, normal.z).normalized()
	for out: float in [0.35, 0.7, 1.1, 1.6, 2.2]:
		var from := at + n * out
		if not Phys.ray(self, from - n * 0.28, from - n * 0.28 + Vector3.UP * 2.6, ON).is_empty():
			continue
		for up: float in [0.5, 0.9, 1.3, 1.7, 2.1]:
			var beside := from + Vector3.UP * up
			var on := Phys.ray(self, beside, beside - n * (out + 1.3), ON)
			var in_ := out + 1.0                    # over the edge of the roof
			if not on.is_empty():
				in_ = (beside - (on.position as Vector3)).dot(n) - RIDE
				if in_ < out - 0.25:
					continue                        # the ledge itself
			beside += Vector3.UP * 0.35
			_round = PackedVector3Array([from, beside, beside - n * in_])
			_round_t = 0.0
			return true
	return false


func _go_round(dt: float) -> void:
	_round_t += dt
	var at := core.global_position
	while _round.size() > 0 and at.distance_to(_round[0]) < 0.3:
		_round.remove_at(0)
	if _round.is_empty() or _round_t > 1.6:
		_round.clear()
		if Phys.ray(self, at, at - normal * REACH, ON).is_empty():
			normal = Vector3.UP
		return
	core.gravity_scale = 0.0
	core.linear_velocity = (_round[0] - at).normalized() * CLIMB * 1.25
	_turn(Vector3.UP, dt)


func _lets_go() -> void:
	_shuns(core.global_position)
	_stray = 0.8
	_stray_to = (Vector3(normal.x, 0, normal.z).normalized() + Vector3(randf() - 0.5, 0, randf() - 0.5)).normalized()
	core.gravity_scale = 1.0
	core.linear_velocity = _stray_to * 3.0
	_go(FALLS)


## An open window: the wall goes on behind it, further up.
func _goes_on_above(at: Vector3) -> bool:
	if absf(normal.y) > 0.3 or _way.y < 0.7 or _hole * CLIMB > HOLE:
		return false
	for up: float in [1.5, 3.0, HOLE]:
		var on := Phys.ray(self, at + _way * up, at + _way * up - normal * REACH, Layers.WORLD)
		if not on.is_empty() and (on.normal as Vector3).dot(normal) > 0.8:
			return true
	return false


func _turn_corner(to: Vector3, far: float) -> void:
	_onto = to
	_onto_left = 0.4
	_high = far
	holds = true
	firm = false


## Its feet turn towards another floor or wall, by that share of the way.
func _bend(to: Vector3, share: float) -> Vector3:
	var n := normal + (to - normal) * share
	return n.normalized() if n.length_squared() > 0.001 else _way


## Its middle stays over what it runs on, and it goes along it with that speed.
func _glide(v: Vector3, dt: float, ride := RIDE) -> void:
	core.gravity_scale = 0.0
	var now := core.linear_velocity
	var flat := now - normal * now.dot(normal)
	flat += (v - flat).limit_length(ACCEL * dt)
	var up := _onto if _onto_left > 0.0 else normal
	core.linear_velocity = flat - up * flat.dot(up) + up * clampf((ride - _high) * 13.0, -7.0, 7.0)


## Its feet to what it stands on, its jaws where it goes.
func _turn(way: Vector3, dt: float, quick := 13.0) -> void:
	var f := way - normal * way.dot(normal)
	if f.length() < 0.05:
		f = -core.global_basis.z
	var to := Basis.looking_at(f.normalized(), normal)
	var q := (to.get_rotation_quaternion() * core.global_basis.get_rotation_quaternion().inverse()).normalized()
	if q.w < 0.0:
		q = -q
	var a := 2.0 * acos(clampf(q.w, -1.0, 1.0))
	core.angular_velocity = Vector3(q.x, q.y, q.z).normalized() * minf(a * quick, 16.0) if a > 0.001 else Vector3.ZERO


func _run(dt: float) -> void:
	if not _round.is_empty():
		_go_round(dt)
		return
	_sense(dt)
	if doing != RUN or not _round.is_empty():
		return
	if not holds:
		core.gravity_scale = 1.0
		_air += dt
		if _air > 0.12:
			_go(FALLS)
		return
	_air = 0.0
	_stray -= dt
	_slide_left -= dt
	_shun_left -= dt
	_way = _along(_wants())
	if _jump.is_finite():
		_leap_up(_jump)
		return
	var v := _way * (PACE if normal.y > 0.6 else CLIMB) * react.pace * (1.0 if can_act() else 0.0)
	for c in _all:
		if c != self and is_instance_valid(c) and not c.dead:
			var off := core.global_position - c.center()
			if off.length_squared() < 1.9 and off != Vector3.ZERO:
				v += off.normalized() * 3.5
	v -= normal * v.dot(normal)
	_glide(v, dt)
	_turn(_way, dt)
	if t > _look_at:
		_look_at = t + 1.0
		if t > 1.0 and _was.distance_to(core.global_position) < 1.0 and can_act():
			# It gets nowhere: a jump, and for a moment another way.
			_side = -_side
			_stray = 0.8
			_stray_to = Vector3(randf() - 0.5, 0, randf() - 0.5).normalized()
			core.linear_velocity = normal * 5.0 + _stray_to * 4.0
			core.gravity_scale = 1.0
			_go(FALLS)
		_was = core.global_position


func _squat(dt: float) -> void:
	_sense(dt, false)
	if not holds:
		_go(FALLS)
		return
	_way = (prey() - core.global_position).normalized()
	_glide(Vector3.ZERO, dt, 0.30)
	_turn(_way, dt, 18.0)
	if t >= WIND_UP:
		_leap()


## At where the player will be, in a bow.
func _leap() -> void:
	_wall = Vector3.ZERO
	var from := core.global_position
	var d := prey() + (Phys.velocity_at(target, prey()) * 0.22).limit_length(2.5) - from
	var time := clampf(Vector2(d.x, d.z).length() / 12.5, 0.3, 0.62)
	core.gravity_scale = 1.0
	core.linear_velocity = (d / time + Vector3.UP * 0.5 * G * time).limit_length(18.0)
	_bit = false
	_go(LEAP)
	Fx.play(&"crawler_leap", from, 0.5, core.linear_velocity.normalized())
	leaps.emit(from + d)


## Up at a wall, over the shop windows: from there on it runs.
func _leap_up(at: Vector3) -> void:
	_jump = Vector3.INF
	_wall = _up.n
	_shun = at                       # should it come to nothing, the next try is somewhere else
	_shun_left = 7.0
	var from := core.global_position
	var d := at - from
	var time := _arc_time(from, at)
	core.gravity_scale = 1.0
	core.linear_velocity = (d / time + Vector3.UP * 0.5 * G * time).limit_length(18.0)
	_bit = false
	_go(LEAP)
	Fx.play(&"crawler_leap", from, 0.3, core.linear_velocity.normalized())


func _fly(dt: float) -> void:
	core.gravity_scale = 1.0
	var v := core.linear_velocity
	normal = _bend(Vector3.UP, 1.0 - exp(-8.0 * dt))
	_turn(v, dt)
	if not _bit and is_instance_valid(target):
		var feet: Vector3 = target.global_position
		var near_ := Geometry3D.get_closest_point_to_segment(core.global_position, feet + Vector3.UP * 0.5, feet + Vector3.UP * 2.0)
		if near_.distance_to(core.global_position) < TOUCH:
			_bite(near_)
			return
	if t < 0.12:
		return
	var r := Phys.ray(self, core.global_position, core.global_position + v.normalized() * maxf(0.7, v.length() * dt * 1.5), ON)
	if r.is_empty():
		r = Phys.ray(self, core.global_position, core.global_position + Vector3.DOWN * 0.6, ON) if v.y < 0.0 else r
	if r.is_empty() and _wall != Vector3.ZERO:
		# Going up along it, it takes hold of the wall beside it.
		r = Phys.ray(self, core.global_position, core.global_position - _wall * 0.9, Layers.WORLD)
	if not r.is_empty():
		normal = r.normal
		_wall = Vector3.ZERO
		_land()
	elif t > 1.6:
		_go(FALLS)


func _bite(at: Vector3) -> void:
	_bit = true
	var dir := (prey() - core.global_position).normalized()
	var got := Hit.deal(target, Hit.make(Hit.SLAM, BITE, at, dir, self, self, 700.0))
	var back := Vector3(-dir.x, 0, -dir.z).normalized()
	Fx.play(&"crawler_bite", at, 1.0, -dir)
	if got > 0.0:
		core.linear_velocity = back * 4.5 + Vector3.UP * 4.5
	else:
		# Into a shut plate: it flies back where it came from, and into its friends.
		core.linear_velocity = back * 15.0 + Vector3.UP * 4.0
		thrown = true
		_by = target
		stun(1.6)
	_set_v = core.linear_velocity
	_go(FALLS)
	bites.emit(got)


## It has its feet on something again, and needs a moment.
func _land() -> void:
	thrown = false
	flung = false
	_by = null
	holds = true
	_air = 0.0
	_high = RIDE
	_wait = randf_range(0.9, 2.0)
	_go(SITS)


func _sit(dt: float) -> void:
	_sense(dt, false)
	if not holds:
		_go(FALLS)
		return
	_glide(Vector3.ZERO, dt, 0.34)
	_turn(-core.global_basis.z, dt)
	if t > 0.5 and can_act():
		_go(RUN)


## In the air, in somebody's hand, or knocked out on the street.
func _fall(dt: float) -> void:
	core.gravity_scale = 1.0
	holds = false
	if _held():
		t = 0.0
		return
	if t < 0.12:
		return
	var at := core.global_position
	var v := core.linear_velocity
	var r := Phys.ray(self, at, at + Vector3.DOWN * 0.75, ON)
	if r.is_empty():
		if stun_left <= 0.0 and not thrown:
			# It comes down on its feet, like a cat.
			normal = _bend(Vector3.UP, 1.0 - exp(-6.0 * dt))
			_turn(v if Vector2(v.x, v.z).length() > 1.0 else -core.global_basis.z, dt, 9.0)
		return
	if stun_left > 0.0 or v.length() > 9.0 and thrown:
		core.linear_velocity = v * exp(-3.5 * dt)
		core.angular_velocity *= exp(-3.0 * dt)
		return
	if v.y < 1.0:
		normal = ((r.normal as Vector3) + core.global_basis.y * 0.7).normalized() if core.global_basis.y.y > 0.0 else r.normal
		_land()


# ------------------------------------------------------------ what is done to it


func hauled(on: bool) -> void:
	super(on)
	if on:
		thrown = true
		_by = target


func _part_hit(part_: RobotPart, other: Node3D, impulse: float, at: Vector3, speed: float) -> void:
	if dead:
		return
	if thrown and speed > SPLAT and not _held() and not other.is_in_group(&"player"):
		# Thrown at something: it breaks, and what it hit feels it.
		var by: Node = _by if is_instance_valid(_by) else null
		var dir := (center() - at).normalized()
		var harm := Hit.make(Hit.CRUSH, THROWN * clampf(speed / 20.0, 0.4, 1.6), at, -dir, by, self, impulse)
		harm.speed = speed
		Hit.deal(other, harm)
		if not dead:
			_part_hurt(part_, Hit.make(Hit.CRUSH, max_hull * 4.0, at, dir, by, other))
		return
	super(part_, other, impulse, at, speed)


## A wave or a blow that throws it, and whose it was.
func _part_hurt(part_: RobotPart, hit: Hit) -> float:
	if hit.push > 300.0:
		thrown = true
		_by = hit.by
	return super(part_, hit)


## On its back, its legs drawn in, like any spider. What is left can be thrown.
func _die(_hit: Hit) -> void:
	Sfx.play(&"crawler_die", center())
	_all.erase(self)
	_hush()
	remove_from_group(&"crawlers")
	core.gravity_scale = 1.0
	core.impact_scale = 1.0
	_set_legs(0.0, 0.0, 1.0)
	drop_dead(0.0)
	core.angular_velocity += Vector3(randf_range(-4, 4), randf_range(-3, 3), 9.0 * _side)
	core.linear_velocity += Vector3.UP * 2.5


# ------------------------------------------------------------ how it looks and sounds


func _pose(dt: float) -> void:
	var v := core.linear_velocity
	var fast := (v - normal * v.dot(normal)).length()
	var k := 1.0 - exp(-14.0 * dt)
	var strides := 0.0
	var fold := 0.0
	var curl := 0.0
	var rate := fast * 2.7
	match doing:
		RUN: strides = clampf(fast / 4.0, 0.0, 1.0)
		WIND: fold = smoothstep(0.0, 0.35, t)
		LEAP: fold = -0.75
		SITS: fold = 0.8 * (1.0 - smoothstep(0.0, 0.5, t))
		FALLS:
			if stun_left > 0.0:
				curl = 0.6
			else:
				strides = 1.25              # it kicks
				rate = 27.0
	_step = fposmod(_step + rate * dt, TAU)
	_strides = lerpf(_strides, strides, k)
	_fold = lerpf(_fold, fold, k)
	_curl = lerpf(_curl, curl, k)
	_set_legs(_strides, _fold, _curl)
	# Its eyes flare before it leaps.
	glow = 1.0 + 2.4 * smoothstep(0.0, WIND_UP * 0.8, t) if doing == WIND else (2.2 if doing == LEAP else lerpf(glow, 1.0 if stun_left <= 0.0 else 0.35, k))


func _set_legs(strides: float, fold: float, curl: float) -> void:
	_look.set_instance_shader_parameter(&"gait", Vector4(_step, strides, fold, curl))


## One sound for all of them, where the nearest one is.
func _sound() -> void:
	var now := Engine.get_physics_frames() / 6
	if now == _hum_at:
		return
	_hum_at = now
	var ear := prey()
	var best: Crawler = null
	var least := INF
	var running := 0.0
	for c in _all:
		if not is_instance_valid(c) or c.dead or not c.is_inside_tree():
			continue
		var d := c.center().distance_squared_to(ear)
		if d < least:
			least = d
			best = c
		running += 1.0 if c.doing == RUN else 0.4
	if best == null:
		return
	if not is_instance_valid(_hum) or not _hum.is_inside_tree():
		_hum = Node3D.new()
		_hum.name = "Crawlers"
		Game.home().add_child(_hum)
		_hum_loop = Fx.loop(&"crawler_loop", _hum)
	_hum.global_position = best.center()
	_hum_loop.set(&"level", clampf(0.25 + 0.15 * running, 0.0, 1.0))


## The last one is gone: quiet.
func _hush() -> void:
	for c in _all:
		if is_instance_valid(c) and not c.dead and c != self:
			return
	if is_instance_valid(_hum):
		_hum.queue_free()
	_hum = null
	_hum_loop = null
