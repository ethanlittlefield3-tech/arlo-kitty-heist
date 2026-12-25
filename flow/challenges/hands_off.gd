extends Challenge
## Hands off: a Paver on Foundry Square, and only the city may hurt it. What is done to it by hand
## shoves it and tears things off it, but costs it nothing. Cars stand all round, it lays walls to
## throw, and its open mouth is where they go. One blow takes a fifth of it at the most: it is no
## matter of one lucky car.

const START := Vector3(18.0, 0.2, 24.0)      ## In the open: the houses are out of its way.
const AT := Vector3(-18.0, 0.2, 24.0)
## Two cars right in front, to begin with: [kind, where, turn]
const CARS: Array[Array] = [[&"sedan", Vector2(8.0, 16.5), 0.5], [&"hatch", Vector2(8.0, 31.5), -0.5]]
const ROUND := Rect2(-62, -20, 124, 96)      ## The square and the streets along it.
const MOST := 0.2                            ## Share of its hull that one blow can cost,
const BLOW := 0.6                            ## and everything within so many seconds is one blow.
## What the city does to a robot. The rest is by hand.
const CITY: Array[StringName] = [Hit.CRUSH, Hit.BLAST, Hit.SHOCK, Hit.BURN, Hit.FALL]

var robot: Robot
var throws := 0

var _ground: FightGround
var _hull := 0.0                     # what it had before the hit that lands now
var _told := 0.0
var _blow_at := -9.0
var _paid := 0.0                     # what this blow has cost it so far

func start_spot() -> Transform3D:
	return Transform3D(Basis.IDENTITY, START).looking_at(Vector3(AT.x, START.y, AT.z), Vector3.UP)

func set_up() -> void:
	card_wait = 3.0
	goes_on = true
	var belt := exo.get(&"belt") as Node
	if belt:
		belt.connect(&"threw", func(_b: Node3D, _v: float) -> void: throws += int(running))
	for i in CARS.size():
		var c := BigCar.park(CARS[i][0], Transform3D(Basis(Vector3.UP, CARS[i][2]), floor_at(CARS[i][1], 3.0)), CarLook.COLORS[i * 3 % CarLook.COLORS.size()])
		Game.home().add_child(c)
		c.reset_physics_interpolation()
	_ground = FightGround.of(ROUND, get_tree())
	_bring()

func rewind() -> bool:
	if is_instance_valid(robot):
		robot.queue_free()
	if not _ground.put_back():
		return false
	_bring()
	return true

func _bring() -> void:
	throws = 0
	_blow_at = -9.0
	robot = Game.spawn(&"paver", AT) as Robot
	robot.set_meta(&"no_finish", true)
	robot.set(&"idle", true)
	robot.hurt_taken.connect(_on_hurt)
	robot.died.connect(_on_died)
	_hull = robot.hull

func go() -> void:
	robot.set(&"idle", false)

func tick(dt: float) -> void:
	_told -= dt
	if is_instance_valid(robot) and not robot.dead:
		_hull = robot.hull

func _on_hurt(hit: Hit) -> void:
	var lost := 0.0
	if running and hit.kind in CITY:
		if clock - _blow_at > BLOW:
			_blow_at = clock
			_paid = 0.0
		lost = clampf(_hull - robot.hull, 0.0, maxf(MOST * robot.max_hull - _paid, 0.0))
		_paid += lost
	elif running and _told <= 0.0:
		_told = 3.0
		get_tree().call_group(&"tally", &"note", "Only the city counts", false)
	robot.hull = _hull - lost
	_hull = robot.hull

func _on_died(_hit: Hit) -> void:
	score = clock
	finish(true)

func hint() -> Array:
	var belt := exo.get(&"belt") as GadgetBelt
	if belt == null or not belt.haul.is_active():
		return [&"grapple", "Hook a car"]
	var mouth := robot.part(&"throat") if is_instance_valid(robot) else null
	return [&"pile", "Throw it in its mouth" if mouth and mouth.weak else "Throw it"]

func tally() -> Array[String]:
	return [ChallengeList.clock(clock), "%d%%" % ceili(100.0 * robot.hull01()) if is_instance_valid(robot) and not robot.dead else ""]

func lines() -> Array:
	return [["Throws", str(throws)]]
