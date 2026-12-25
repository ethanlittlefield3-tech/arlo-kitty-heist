class_name HiveTruckReact
extends VehicleReact
## Ten tons at sixty kilometres an hour, full of crawlers. A cable on a wheel winds up and throws it
## round; wet streets make it slide; whoever shakes the box, with a Resonator or with both feet, has
## them all out at once, too dizzy to bite. Current jumps on to its brood, and fire drives it out.

const STAYS := 200.0           ## kg that stop a wheel. Less than that it runs over
const SPILLS := 8.0            ## seconds before the box can be shaken empty again
const JUMPS := 9.0             ## metres current jumps from it to one of its own

var _shaken := -99.0
var _door_holds := 90000.0     # newtons that tear its door off
var _smoked_out := INF         # seconds until fire drives them out


func _ready() -> void:
	top_speed = 17.0
	smash = 230.0
	patience = 1.2
	heaves = 3
	heave_every = 1.3
	heave_speed = 4.0
	carries = 0.5
	tips_at = 5.5
	gets_up = 1.3
	limps_at = 0.25
	super()
	for i in 6:
		winder.rolls[StringName("wheel_%d" % i)] = 0.78
	winder.pull = 130000.0
	winder.speed = 9.0
	var d := robot.part(&"door")
	if d:
		_door_holds = d.tear_force


func _more(dt: float) -> void:
	super(dt)
	_mind_the_door()
	if fire <= 0.0:
		_smoked_out = INF
	elif _smoked_out < INF:
		_smoked_out -= dt
		if _smoked_out <= 0.0:
			_smoked_out = INF
			_call(&"spill", [0.0])
			for c in _brood(12.0):
				c.react.burn(4.0, _fire_by if is_instance_valid(_fire_by) else null)


func _notice(what: StringName) -> void:
	if what == &"fire":
		_smoked_out = 1.2


func _deal_with(what: StringName, seconds: float, dt: float) -> bool:
	match what:
		&"cable":
			# Its own door is its own business: it stands still and those inside throw themselves at it.
			if _door_held():
				return false
			if winder.winds():
				return false
			return _drive_against(seconds, dt)
		&"spike":
			return false
		&"fork":
			if seconds > 0.9 and _on_the_box(_fork_part()):
				shake_out(2.6)
			else:
				# Its engine misses every other beat.
				pace = minf(pace, 0.35 + 0.65 * absf(sin(_t * 6.0)))
			return false
	return super(what, seconds, dt)


## A cable on its door. Tied to something behind the truck it tears the door off, and there hangs
## the nest. Tied to something beside it or before it, it holds the door shut.
func _mind_the_door() -> void:
	var d := robot.part(&"door")
	var belt := _belt()
	if d == null or d.loose or belt == null or belt.tether == null:
		return
	var shut := false
	for l in belt.tether.links:
		for g: Array in [[l.a, l.b], [l.b, l.a]]:
			if g[0] and g[1] and (g[0] as Grip).body == d:
				shut = ((g[1] as Grip).last - d.global_position).dot(robot.core.global_basis.z) < 1.0
	d.tear_force = INF if shut else _door_holds


func _door_held() -> bool:
	return robot.has_method(&"door_held") and robot.call(&"door_held") in [&"cable", &"spike"]


func _on_the_box(p: Node3D) -> bool:
	return p is RobotPart and (p as RobotPart).id in [&"hive", &"door", &"nest"]


func _fork_part() -> Node3D:
	var belt := _belt()
	if belt and belt.resonator:
		for f in belt.resonator.forks:
			if f.sits and f.grip and f.grip.robot == robot:
				return f.grip.body
	return null


## A shaken nest: everything inside comes out at once and lies there for so long.
func shake_out(dizzy: float) -> void:
	if _t - _shaken < SPILLS or int(robot.get(&"brood")) <= 0:
		return
	_shaken = _t
	_call(&"spill", [dizzy])


## Both feet on its roof.
func _run_down(part: RobotPart, _speed: float, stomp: bool) -> void:
	if stomp and _on_the_box(part):
		shake_out(1.6)


# ------------------------------------------------------------ a wheel

func _on_arrived(link: Tether.Link, mine: Grip, other: Grip, _metres: float) -> void:
	var at := mine.pos()
	var kg := other.mass()
	var wheel := mine.body as RobotPart
	var to := (other.pos() - robot.center())
	var belt := _belt()
	if belt:
		belt.tether.snap(link, at)
	if not other.is_fixed():
		Hit.deal(other.body, Hit.make(Hit.CRUSH, 150.0, other.pos(), Vector3.DOWN, Elements.player(), robot))
		if kg < STAYS:
			return
	var speed := robot.velocity().length()
	var xf := robot.core.global_transform
	var side := signf((xf.affine_inverse() * wheel.global_position).x)
	Fx.play(&"truck_jam", at, 1.0, Vector3.UP)
	heaved.emit(&"cable", at, to.normalized(), 1.0)
	# The wheel stands still and the rest goes on: round it comes.
	var turn := -side * clampf(2.0 + speed * 0.12, 2.0, 3.6)
	robot.core.angular_velocity += xf.basis.y * turn
	if other.is_fixed() or kg > robot.mass_total * 0.5:
		var off := (to.normalized() * 5.0 + Vector3.UP * 4.0 + xf.basis.x * side * 3.0) * wheel.mass
		Fx.play(&"robot_part_off", wheel.global_position, robot.size, off.normalized())
		wheel.break_off(off)
		if speed > 7.0:
			robot.core.push(Vector3.UP * robot.mass_total * 2.2, xf * Vector3(-side * 1.2, 0.0, 0.0))
			feet.throw_off()
		robot.stun(1.6)
	else:
		_call(&"block", [wheel.id, 2.6])
		_call(&"skid", [1.6])
		robot.stun(0.9)


# ------------------------------------------------------------ current, water

## It goes through the whole box: what belongs to it and is near gets it too.
func zap(points: float, by: Node = null) -> void:
	super(points, by)
	var from := robot.center()
	for c in _brood(JUMPS):
		Arc.between(from, c.center())
		c.react.zap(points * 0.7, by)


## Its own crawlers that run about within so many metres.
func _brood(within: float) -> Array[Robot]:
	var out: Array[Robot] = []
	var list: Variant = robot.get(&"_out")
	if list is Array:
		for c: Variant in list:
			if is_instance_valid(c) and c is Robot and not (c as Robot).dead and (c as Robot).react and (c as Robot).center().distance_to(robot.center()) < within:
				out.append(c)
	return out


func soak(seconds := WETS) -> void:
	super(seconds)
	_call(&"skid", [3.0])
