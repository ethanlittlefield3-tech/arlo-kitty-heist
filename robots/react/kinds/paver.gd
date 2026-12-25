class_name PaverReact
extends RobotReact
## 21 tons of road machine: nothing holds it, so it does not fight what holds it. What gets it is
## its own strength. A cable on the roller winds up until something heavy jams it; a shaken, shocked
## or trodden hopper springs open; tar that burns leaves a trail of fire; and water sets the
## concrete inside it.

const JAMS := 260.0            ## kg that stop the roller. Less than that it grinds up
const HARD := 5.0              ## seconds it stands in its own concrete after a soaking
const TRAIL := 2.3             ## metres between two fires behind it

var winder: RobotWinder

var _burnt_at := Vector3.INF
var _was_wet := false


func _ready() -> void:
	drives = true
	top_speed = 10.5
	smash = 420.0
	arms = 0.0
	temper = 0.0
	patience = 2.5
	heaves = 2
	heave_every = 1.1
	heave_speed = 3.0
	carries = 0.45
	tips_at = 8.0
	gets_up = 1.6
	limps_at = 0.25
	stumbles = false
	scald = 9.0
	super()
	winder = RobotWinder.new(robot, self)
	winder.rolls = {&"drum": Paver.DRUM_R}
	winder.arrived.connect(_on_arrived)


func _more(dt: float) -> void:
	winder.tick(dt)
	if fire > 0.0:
		_leave_fire()
	else:
		_burnt_at = Vector3.INF
	if wet > 0.0 and not _was_wet:
		_call(&"set_hard", [HARD])
	_was_wet = wet > 0.0


func _deal_with(what: StringName, seconds: float, dt: float) -> bool:
	match what:
		&"cable":
			# On the roller it feels nothing and drives on: that is the trap. What does not come to
			# it, it goes to.
			if winder.winds():
				go_to = winder.drawn_to()
				return false
		&"fork":
			# The flaps rattle open with each beat.
			if fmod(seconds, 1.3) > 0.7:
				_call(&"gape", [0.12])
			aim_off = maxf(aim_off, 0.1)
			return false
	return super(what, seconds, dt)


## Its flaps are not made to be jumped on.
func _run_down(part: RobotPart, _speed: float, stomp: bool) -> void:
	if stomp and part.id in [&"wing_l", &"wing_r"]:
		_call(&"gape", [2.6])


func _call(what: StringName, args: Array) -> void:
	if robot.has_method(what):
		robot.callv(what, args)


# ------------------------------------------------------------ the roller

func _on_arrived(link: Tether.Link, mine: Grip, other: Grip, _metres: float) -> void:
	var at := mine.pos()
	var kg := other.mass()
	var belt := _belt()
	if belt:
		belt.tether.snap(link, at)
	var ahead := -robot.core.global_basis.z
	if not other.is_fixed():
		var h := Hit.make(Hit.CRUSH, 260.0, other.pos(), Vector3.DOWN + ahead * 0.3, Game.exo, robot)
		Hit.deal(other.body, h)
		if kg < JAMS:
			_motion(&"flinch", [at, -ahead, 0.3])
			return
	else:
		Hit.deal(other.body, _against(other, ahead))
	jam(at, clampf(kg / 420.0, 2.2, 3.4))


func _against(other: Grip, dir: Vector3) -> Hit:
	var h := Hit.make(Hit.SLAM, smash, other.pos(), dir, Game.exo, robot, robot.mass_total * 4.0)
	h.shape = other.shape
	h.radius = 1.2
	return h


## Something is wedged under the roller: it stops dead, and the hopper flies open.
func jam(at: Vector3, seconds: float) -> void:
	Fx.play(&"paver_jam", at, 1.0, Vector3.UP)
	heaved.emit(&"cable", at, robot.core.global_basis.z, 1.0)
	robot.core.push(robot.core.global_basis.z * robot.core.mass * 1.6 + Vector3.UP * robot.core.mass * 1.2, at)
	robot.stun(seconds)


# ------------------------------------------------------------ fire

func _leave_fire() -> void:
	var back := robot.core.global_transform * Vector3(0, -1.2, 3.4)
	if _burnt_at.is_finite() and back.distance_to(_burnt_at) < TRAIL:
		return
	_burnt_at = back
	FirePatch.start(back, 1.5, FirePatch.LASTS, _fire_by if is_instance_valid(_fire_by) else null, robot)
