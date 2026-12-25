class_name RobotFeel
extends Node
## What gets to a robot from the world and from other robots: fire, water, current, a blow by
## another robot, a fallen one in its way, a crash near by. `RobotReact` stands on this and adds
## what holds the robot down.

## Something caught its eye: a crash, a robot that died, the thing that hit it.
signal startled(at: Vector3, power: float)

# ------------------------------------------------------------ numbers of its kind

## Hull it loses a second while it burns.
var scald := 6.0
var fireproof := false
## Share of a current's points that get to it. 0: current does nothing.
var conducts := 1.0
## Turns on another robot that hits it.
var spiteful := true
## Falls over a robot that lies in its way.
var stumbles := true

# ------------------------------------------------------------ how it is doing

var robot: Robot
## Seconds it still burns.
var fire := 0.0
## Seconds it is still wet.
var wet := 0.0
## The robot it is angry with, instead of the player.
var grudge: Robot

const BURNS := 6.0
const WETS := 12.0
const GRUDGE := 6.0

var _t := 0.0
var _n := 0
var _half := Vector3.ONE       # half its size, in its core's space
var _mid := Vector3.ZERO       # middle of that box
var _flames: Array[Array] = []   # a loop of flames, the part it burns on, that part's box
var _dice := RandomNumberGenerator.new()
var _fire_by: Node
var _near_fire := 0.0          # seconds a car has stood in its flames
var _sore := {}                # who hit it -> points, soon forgotten
var _grudge_left := 0.0
var _before: Node3D            # whom it was after
var _shocked := -9.0
var _stumbled := -9.0
var _look := Vector3.INF
var _look_left := 0.0
var _crackle := 0.0            # seconds the current still runs over it


func _ready() -> void:
	_n = randi() % 60
	_dice.seed = get_instance_id()
	_measure()
	robot.touched.connect(_on_touched)
	robot.hurt_taken.connect(_on_hurt)
	Wreck.landed.connect(_on_crash)
	Game.robot_died.connect(_on_death)


## How big it is with everything on.
func _measure() -> void:
	var back := robot.core.global_transform.affine_inverse()
	var box := AABB()
	for p in robot.parts:
		for id in p.get_shape_owners():
			for i in p.shape_owner_get_shape_count(id):
				var s: AABB = back * p.global_transform * p.shape_owner_get_transform(id) * _box_of(p.shape_owner_get_shape(id, i))
				box = s if box.size == Vector3.ZERO else box.merge(s)
	_half = box.size * 0.5
	_mid = box.get_center()


static func _box_of(s: Shape3D) -> AABB:
	var h := Vector3.ONE * 0.5
	if s is BoxShape3D:
		h = (s as BoxShape3D).size * 0.5
	elif s is SphereShape3D:
		h = Vector3.ONE * (s as SphereShape3D).radius
	elif s is CapsuleShape3D:
		h = Vector3((s as CapsuleShape3D).radius, (s as CapsuleShape3D).height * 0.5, (s as CapsuleShape3D).radius)
	elif s is CylinderShape3D:
		h = Vector3((s as CylinderShape3D).radius, (s as CylinderShape3D).height * 0.5, (s as CylinderShape3D).radius)
	elif s is ConvexPolygonShape3D and not (s as ConvexPolygonShape3D).points.is_empty():
		var box := AABB((s as ConvexPolygonShape3D).points[0], Vector3.ZERO)
		for p in (s as ConvexPolygonShape3D).points:
			box = box.expand(p)
		return box
	return AABB(-h, h * 2.0)


## Metres from its middle to its outside, on the street.
func reach() -> float:
	return maxf(_half.x, _half.z)


## Its lowest place, in the world.
func foot() -> Vector3:
	return robot.core.global_transform * (_mid - Vector3.UP * _half.y)


# ------------------------------------------------------------ fire and water

## Sets it on fire. `by` is who gets the credit.
func burn(seconds := BURNS, by: Node = null) -> void:
	if robot.dead or fireproof or wet > 0.0:
		return
	if fire <= 0.0:
		_set_alight()
		_caught_fire()
	fire = maxf(fire, seconds)
	if by:
		_fire_by = by


## Flames on its body and, when it is a big one, on its heaviest parts too.
func _set_alight() -> void:
	var size := _half.length()
	var on: Array[RobotPart] = [robot.core]
	if size > 1.3:
		var rest := robot.parts.filter(func(p: RobotPart) -> bool: return p != robot.core)
		rest.sort_custom(func(a: RobotPart, b: RobotPart) -> bool: return a.mass > b.mass)
		# (Not the second one: that is most often the first one's twin on the other side.)
		for i in [0, 2]:
			if i < rest.size() and on.size() < (2 if size < 2.6 else 3):
				on.append(rest[i])
	for p in on:
		var l := Fx.loop(&"fire" if size > 1.6 else &"robot_burn", p)
		_flames.append([l, p, _shape_of(p)])
		if p != robot.core:
			l.level = 1.0 if size < 2.6 else 1.6
			if is_instance_valid(l.sound):
				l.sound.call(&"stop")      # one fire, one sound
				l.sound = null
	_flicker()


## Ten times a second the flames come up somewhere else on it: on top, or out of one of its sides.
## Inside a body nobody would see them, and in one place it would look like a torch.
func _flicker() -> void:
	for f in _flames:
		if not is_instance_valid(f[1]):
			continue
		var box: AABB = f[2]
		var h := box.size * 0.5
		var at := Vector3(_dice.randf_range(-0.9, 0.9), _dice.randf_range(-0.5, 0.7), _dice.randf_range(-0.9, 0.9))
		if _dice.randf() < 0.35:
			at.y = 1.0
		elif _dice.randf() * (h.x + h.z) < h.z:
			at.x = signf(at.x) * 0.95
		else:
			at.z = signf(at.z) * 0.95
		f[0].offset = box.get_center() + at * h
		f[0].was = Vector3.INF             # it did not fly there


static func _shape_of(p: RobotPart) -> AABB:
	var box := AABB()
	for id in p.get_shape_owners():
		for i in p.shape_owner_get_shape_count(id):
			var s := p.shape_owner_get_transform(id) * _box_of(p.shape_owner_get_shape(id, i))
			box = s if box.size == Vector3.ZERO else box.merge(s)
	return box


## Called once each time it starts to burn.
func _caught_fire() -> void:
	pass


## Water went over it.
func soak(seconds := WETS) -> void:
	wet = maxf(wet, seconds)
	_put_out()


func _put_out() -> void:
	fire = 0.0
	for f in _flames:
		f[0].stop()
	_flames.clear()


func _burning(dt: float) -> void:
	fire -= dt
	if fire <= 0.0:
		_put_out()
		return
	robot.hull -= scald * dt
	if robot.hull <= 0.0:
		var by := _fire_by if is_instance_valid(_fire_by) else null
		robot.set_meta(&"way", &"fire")
		_put_out()
		robot.die(Hit.make(&"burn", 1.0, robot.center(), Vector3.UP, by))
		return
	if _n % 6 == 0:
		_flicker()
	if _n % 20 != 0 or fire < 1.5:
		return
	# What it runs past catches it, each time for a little less.
	var at := robot.center()
	for n in get_tree().get_nodes_in_group(&"robots"):
		var o := n as Robot
		if o and o != robot and o.react and o.react.fire <= 0.0 and Elements.beside(at, o.center(), reach() + o.react.reach() + 1.5):
			o.react.burn(fire * 0.75, _fire_by if is_instance_valid(_fire_by) else null)
	var hot := false
	for c in get_tree().get_nodes_in_group(&"car"):
		if c is BigCar and (c as BigCar).state == BigCar.FINE and Elements.beside(at, GadgetKit.middle(c), reach() + 2.4):
			hot = true
			_near_fire += 20.0 / 60.0
			if _near_fire > 1.3:
				_near_fire = 0.0
				(c as BigCar)._burn(3.0, _fire_by if is_instance_valid(_fire_by) else null)
			break
	if not hot:
		_near_fire = 0.0


# ------------------------------------------------------------ current

## Current goes through it: `Elements.shock` calls this and sees to where it goes from here.
func zap(points: float, by: Node = null) -> void:
	if conducts <= 0.0 or robot.dead:
		return
	var h := Hit.make(Hit.SHOCK, points * conducts * (1.4 if wet > 0.0 else 1.0), robot.center(), Vector3.UP, by)
	h.stun = clampf(points / 40.0, 0.4, 1.8)
	Fx.play(&"kite_zap", h.at, clampf(points / 50.0, 0.4, 2.0), Vector3.UP)
	_crackle = clampf(points / 50.0, 0.3, 1.1)
	robot.take_hit(h)


## Current that has nowhere to go runs over its outside for a moment.
func _spark() -> void:
	var a := _on_it()
	Arc.between(a, a.lerp(_on_it(), randf_range(0.4, 1.0)))


## Some place on its outside.
func _on_it() -> Vector3:
	var v := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1))
	v /= maxf(maxf(absf(v.x), absf(v.y)), maxf(absf(v.z), 0.01))
	return robot.core.global_transform * (_mid + v * _half * 1.04)


# ------------------------------------------------------------ what it touches, what touches it

func _on_touched(_part: RobotPart, other: Node3D, _impulse: float, at: Vector3, speed: float) -> void:
	if robot.dead:
		return
	if other.is_in_group(&"field"):
		_into_the_field(at, speed)
		return
	var charge := Mains.touch(other)
	if charge > 0.0:
		Elements.shock(robot, charge, Elements.player(), at)
	var p := other as RobotPart
	if p == null or p.loose or p.robot == null or p.robot == robot or p.robot.dead:
		return
	var o := p.robot
	if stumbles and speed > 2.5 and not robot.flung and robot.stun_left <= 0.0 and _t - _stumbled > 4.0:
		var down := o.flung or o.stun_left > 0.4
		if down and o.center().y < robot.center().y + _half.y * 0.4 and o.mass_total > robot.mass_total * 0.25:
			_stumbled = _t
			var way := robot.velocity()
			way.y = 0.0
			robot.trip(at, way.normalized() if way.length() > 0.5 else (robot.center() - at).normalized(), clampf(speed / 9.0, 0.35, 1.0))


## The force field round the block: whatever is thrown into it gets the current.
func _into_the_field(at: Vector3, speed: float) -> void:
	if _t - _shocked < 2.0 or (speed < 3.0 and not robot.flung and not robot.is_hauled):
		return
	_shocked = _t
	var by: Node = robot.get_meta(&"by") if robot.has_meta(&"by") and is_instance_valid(robot.get_meta(&"by")) else null
	if by == null and (robot.is_hauled or robot.is_hooked()):
		by = Elements.player()
	Elements.shock(robot, clampf(45.0 + speed * 3.0, 45.0, 110.0), by, at)


func _on_hurt(hit: Hit) -> void:
	if hit.kind == Hit.BLAST and hit.amount > 45.0:
		burn(clampf(hit.amount / 25.0, 2.5, BURNS), hit.by)
	var o := hit.by as Robot
	if o == null or o == robot or not spiteful or o.dead:
		if hit.amount > 12.0 and hit.by is Node3D:
			glance((hit.by as Node3D).global_position, 1.0)
		return
	_sore[o] = float(_sore.get(o, 0.0)) + hit.amount
	if _sore[o] > 20.0 and grudge == null:
		_sore.clear()
		_before = robot.target
		grudge = o
		_grudge_left = GRUDGE
		robot.set_target(o)
		startled.emit(o.center(), 1.0)


## It goes back to whom it was after when that is over.
func _nurse_grudge(dt: float) -> void:
	_grudge_left -= dt
	if _grudge_left > 0.0 and is_instance_valid(grudge) and not grudge.dead:
		return
	if robot.target == null or not is_instance_valid(robot.target) or robot.target == grudge:
		robot.set_target(_before if is_instance_valid(_before) else Elements.player())
	grudge = null


# ------------------------------------------------------------ what it sees

## Looks at a place for a moment.
func glance(at: Vector3, seconds := 0.8) -> void:
	_look = at
	_look_left = maxf(_look_left, seconds)


func _on_crash(at: Vector3, kg: float, speed: float) -> void:
	if kg * speed < 60000.0 or robot.dead or not is_inside_tree():
		return
	var far := robot.center().distance_to(at)
	var power := clampf(kg * speed / 400000.0, 0.2, 1.0)
	if far < 25.0 + 40.0 * power:
		_startle(at, power * clampf(1.4 - far / 60.0, 0.2, 1.0))


func _on_death(who: Node3D, _hit: Hit) -> void:
	if who == robot or robot.dead or not is_inside_tree() or not is_instance_valid(who):
		return
	if robot.center().distance_to(who.global_position) < 35.0:
		_startle(who.global_position, 0.5)


func _startle(at: Vector3, power: float) -> void:
	glance(at, 0.5 + power)
	startled.emit(at, power)


## All of the above, every tick.
func _feel(dt: float) -> void:
	_t += dt
	_n += 1
	wet = maxf(wet - dt, 0.0)
	if _crackle > 0.0:
		_crackle -= dt
		if _n % 4 == 0:
			_spark()
	_look_left = maxf(_look_left - dt, 0.0)
	if fire > 0.0:
		_burning(dt)
	elif _n % 15 == 0 and not fireproof and wet <= 0.0:
		var c := Elements.fire_near(get_tree(), robot.center(), reach() + 2.6)
		if c:
			burn(BURNS, c.get_meta(&"by") if c.has_meta(&"by") and is_instance_valid(c.get_meta(&"by")) else null)
	if grudge != null or _grudge_left > 0.0:
		_nurse_grudge(dt)
	if _n % 90 == 0 and not _sore.is_empty():
		_sore.clear()


func _exit_tree() -> void:
	for f in _flames:
		f[0].stop()
