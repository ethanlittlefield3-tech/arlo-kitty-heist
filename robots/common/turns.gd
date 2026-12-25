class_name RobotTurns
extends RefCounted
## Whose turn it is to attack. Two robots at most come at the player at the same moment, those on the
## ground and those in the air counted together: there is always somebody to watch and somebody to go
## after. The others keep moving, get into place and wait.
##
## A robot asks right before it begins an attack (`Robot.may_attack`) and gives its turn back when the
## attack is over (`Robot.attack_over`). Whoever has waited longest is next. One that dies, or forgets
## to give its turn back, loses it by itself.

const MOST := 2
const LONGEST := 540  ## ticks one may keep its turn
const STILL := 90     ## ticks after its last question one still counts as waiting

static var _turns: Dictionary = {}    # robot -> the tick its turn began
static var _waits: Dictionary = {}    # robot -> [its number in the line, the tick it asked last]
static var _numbers := 0


static func ask(robot: Node) -> bool:
	var now := Engine.get_physics_frames()
	_tidy(now)
	if _turns.has(robot):
		return true
	if not _waits.has(robot):
		_numbers += 1
		_waits[robot] = [_numbers, now]
	_waits[robot][1] = now
	var free := MOST - _turns.size()
	for other: Variant in _waits:
		if other != robot and _waits[other][0] < _waits[robot][0]:
			free -= 1
	if free <= 0:
		return false
	_waits.erase(robot)
	_turns[robot] = now
	return true


static func done(robot: Node) -> void:
	_turns.erase(robot)


static func has(robot: Node) -> bool:
	return _turns.has(robot)


## How many are at it now.
static func busy() -> int:
	_tidy(Engine.get_physics_frames())
	return _turns.size()


static func _tidy(now: int) -> void:
	for r: Variant in _turns.keys():
		if not is_instance_valid(r) or r.get(&"dead") == true or not r.is_inside_tree() or now - _turns[r] > LONGEST:
			_turns.erase(r)
	for r: Variant in _waits.keys():
		if not is_instance_valid(r) or r.get(&"dead") == true or not r.is_inside_tree() or now - _waits[r][1] > STILL:
			_waits.erase(r)
