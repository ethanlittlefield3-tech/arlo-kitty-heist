class_name MagpieReact
extends FlyerReact
## A bird that can not keep hold of anything when something happens to it. Fire, current or somebody
## who flies into it: it screams and drops what it carries. Soaked it is too heavy for its wings, and
## has to sit down and dry. And with a beak like that no fork stays on it for long.

const HEAVY := 0.55            ## how fast it still flies with wet wings
const DRIES := 7.0             ## seconds

var _drips := 0.0


func _ready() -> void:
	top_speed = 14.0
	super()
	# A beak, on a neck that reaches a long way back.
	arms = 2.3
	# Light as it is, a wall at forty metres a second is the end of a bird.
	robot.core.impact_scale = 2.0


func _more(dt: float) -> void:
	super(dt)
	if _drips <= 0.0:
		return
	_drips -= dt
	pace = minf(pace, HEAVY)
	if _n % 25 == 0 and _can_choose() and robot.call(&"_find_perch"):
		robot.call(&"go", Magpie.Mind.TO_PERCH)


## It flies, and does nothing yet that it could not leave off.
func _can_choose() -> bool:
	return robot.get(&"mind") in [Magpie.Mind.SEEK, Magpie.Mind.LINE_UP, Magpie.Mind.GLOAT, Magpie.Mind.AWAY, Magpie.Mind.CARRY, Magpie.Mind.REAR_UP] \
		and robot.has_method(&"_find_perch")


func _notice(what: StringName) -> void:
	if what == &"fire":
		_fright()
		if robot.get(&"mind") == Magpie.Mind.PERCH:
			_call(&"go", [Magpie.Mind.AWAY])


func zap(points: float, by: Node = null) -> void:
	_fright()
	super(points, by)


func soak(seconds := WETS) -> void:
	super(seconds)
	if _drips <= 0.0:
		_fright()
	_drips = DRIES


func _run_down(_part: RobotPart, _speed: float, _stomp: bool) -> void:
	_fright()


## A scream, and its claws are open.
func _fright() -> void:
	if robot.dead:
		return
	_bare(&"fright")
	_call(&"call_out", [1.5])
	if robot.get(&"cargo") != null:
		_call(&"_drop", [Vector3.ZERO])
		if _can_choose():
			_call(&"go", [Magpie.Mind.AWAY])
