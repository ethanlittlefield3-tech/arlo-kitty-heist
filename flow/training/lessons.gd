class_name Lessons
extends Node
## The first two minutes: from the building site into the scrap yard, and every move and gadget
## learned by breaking something with it. One prompt at a time, never a mode, never a lecture: the
## thing stands there, the arrows point at it, and doing it (or having done it before) is enough.
##
## Nobody gets stuck: every question has a time after which the next one comes, and two in a row
## that nobody answers end it. The player wants to play.

signal learned(id: StringName)

const GIVE_UP := 2                    ## Questions in a row without an answer that end it.

var go_on := Callable()               ## Answers false: stop at once (skipped, or the player left).
var asking: StringName = &""           ## The lesson that waits for its answer now.
var done: Array[StringName] = []
var missed := 0

var _exo: Node3D
var _belt: Node
var _yard: Yard
var _pointer := Pointer.new()
var _heard := {}                      ## What happened, and how often, since the lessons began.
var _last := {}                       ## What it happened to: signal name -> body.
var _was_safe := false

func _ready() -> void:
	name = &"Lessons"
	add_child(_pointer)
	_exo = Game.exo
	_belt = get_tree().get_first_node_in_group(&"gadget_belt")
	_yard = Yard.here
	for q: Array in [[_exo, [&"thrusted", &"grapple_bit", &"pile_hit", &"plate_ate", &"plate_let_go", &"landed"]],
			[_belt, [&"hauling", &"threw", &"tethered", &"puck_thrown", &"resonator_stuck", &"palm_caught", &"palm_threw"]]]:
		for s: StringName in q[1]:
			_listen(q[0], s)
	if is_instance_valid(_exo) and _exo.has_signal(&"jumped"):
		_exo.connect(&"jumped", func(kind: StringName = &"") -> void: _hear(kind))
	if is_instance_valid(_exo) and _exo.get(&"no_harm") != null:
		_was_safe = _exo.get(&"no_harm")
		_exo.set(&"no_harm", true)

func _exit_tree() -> void:
	if is_instance_valid(_exo) and _exo.get(&"no_harm") != null:
		_exo.set(&"no_harm", _was_safe)
	if is_instance_valid(_yard) and is_instance_valid(_yard.thrower):
		_yard.thrower.awake = false

## Counts a signal, however many things it says.
func _listen(on: Object, s: StringName) -> void:
	if not is_instance_valid(on) or not on.has_signal(s):
		return
	var n := 0
	for q in on.get_signal_list():
		if q.name == s:
			n = q.args.size()
	on.connect(s, _hear.bind(s).unbind(n) if n > 0 else _hear.bind(s))

func _hear(what: StringName) -> void:
	_heard[what] = int(_heard.get(what, 0)) + 1

func heard(what: StringName) -> int:
	return _heard.get(what, 0)

# ---------------------------------------------------------------- the lessons

func run() -> void:
	await _wait(0.9)
	await _roof()
	if not is_instance_valid(_yard):
		_finish()
		return
	await _wall()
	await _car()
	await _barrels()
	await _tie()
	await _pull()
	await _shake()
	_finish()

func _finish() -> void:
	_pointer.leave()
	Hud.prompt_done()

## Off the building site, past the station, into the yard: the arrows are over the yard's crane.
func _roof() -> void:
	await _ask(&"jump", &"jump", "Jump, twice", null, func() -> bool: return heard(&"double") > 0, 14.0)
	await _ask(&"thrust", &"thrust", "Dash", null, func() -> bool: return heard(&"thrusted") > 0, 10.0)
	if not is_instance_valid(_yard) or not is_instance_valid(_yard.crane):
		await _ask(&"hook", &"grapple", "Hook a wall", null, func() -> bool: return heard(&"grapple_bit") > 0, 14.0)
		return
	var crane := _yard.crane
	await _ask(&"hook", &"grapple", "Swing to the yard", crane.sign_at, func() -> bool: return heard(&"grapple_bit") > 0 and _here(26.0), 40.0)

func _wall() -> void:
	var n := _yard.wall
	await _ask(&"ram", &"pile", "Ram the wall", Yard.WALL + Vector3(0.4, 3.1, 0), func() -> bool: return not is_instance_valid(n) or broken(n), 24.0)

func _car() -> void:
	var before := heard(&"hauling")
	if not is_instance_valid(_yard.car):
		return
	var car := _yard.car
	var over := func() -> Vector3: return car.global_transform * Vector3(0, 1.7, 0) if is_instance_valid(car) else Vector3.INF
	if not await _ask(&"haul", &"grapple", "Hook the car", over, func() -> bool: return heard(&"hauling") > before, 20.0):
		return
	var thrown := heard(&"threw")
	await _wait(0.35)
	if await _ask(&"throw", &"pile", "Throw it", Yard.PINS + Vector3(0, 4.9, 0), func() -> bool: return heard(&"threw") > thrown, 20.0):
		await _wait(2.4)                         # let it burn

## The machine throws barrels; the left hand catches them, and they go back.
func _barrels() -> void:
	var m := _yard.thrower
	if not is_instance_valid(m) or m.hp <= 0.0:
		return
	var caught := heard(&"palm_caught") + heard(&"plate_ate")
	m.awake = true
	var over := func() -> Vector3: return m.global_position + Vector3(0, 3.3, 0) if is_instance_valid(m) and m.hp > 0.0 else Vector3.INF
	if await _ask(&"guard", &"guard", "Catch the barrel", over, func() -> bool: return heard(&"palm_caught") + heard(&"plate_ate") > caught, 18.0):
		await _ask(&"give_back", &"guard", "Let go: give it back", over, func() -> bool: return not is_instance_valid(m) or m.hp <= 0.0, 16.0)
	if is_instance_valid(m):
		m.awake = false
	await _wait(0.8)

func _tie() -> void:
	var a: Variant = _yard.left
	var b: Variant = _yard.right
	if not is_instance_valid(a) or not is_instance_valid(b):
		return
	var tied := heard(&"tethered")
	var tether: Object = _belt.get(&"tether") if is_instance_valid(_belt) else null
	var other := func() -> Vector3:
		# The first end sits: the arrows go on to the car that has none yet.
		var open: Object = tether.get(&"open") if tether else null
		var to: Variant = a
		if open and open.get(&"a") and open.get(&"a").get(&"body") == a:
			to = b
		return (to as Node3D).global_transform * Vector3(0, 1.9, 0) if is_instance_valid(to) else Vector3.INF
	if await _ask(&"tie", &"tether", "Tie the two cars", other, func() -> bool: return heard(&"tethered") > tied, 24.0):
		await _wait(2.6)

func _pull() -> void:
	var puck: Object = _belt.get(&"puck") if is_instance_valid(_belt) else null
	if puck == null:
		return
	var n := heard(&"puck_thrown")
	if not await _ask(&"pull", &"puck", "Pull it all in", Yard.HEAP + Vector3(0, 3.6, 0), func() -> bool: return heard(&"puck_thrown") > n, 18.0):
		return
	# While it pulls, the same button turns it round.
	await _until(func() -> bool: return puck.get(&"state") == GravityPuck.Is.PULL, 2.0)
	await _wait(1.3)
	if puck.get(&"state") == GravityPuck.Is.PULL:
		await _ask(&"push", &"puck", "Again: blow it apart", func() -> Vector3: return (puck.get(&"at") as Vector3) + Vector3.UP * 2.6,
			func() -> bool: return puck.get(&"state") != GravityPuck.Is.PULL, 5.0)
	await _wait(1.2)

func _shake() -> void:
	var crane := _yard.crane
	if not is_instance_valid(crane) or crane.fallen:
		return
	var leg := func() -> Vector3: return crane.leg_near(_exo.global_position) + Vector3(0, 3.4, 0) if is_instance_valid(crane) and not crane.fallen else Vector3.INF
	if await _ask(&"shake", &"resonator", "Shake the crane", leg, func() -> bool: return not is_instance_valid(crane) or crane.fallen, 26.0):
		await _wait(3.6)

# ---------------------------------------------------------------- asking

## Shows one button and the thing it is for, and waits until it is done. Done before it was asked
## counts too. False when the time is up or the player had enough.
func _ask(id: StringName, action: StringName, words: String, where: Variant, test: Callable, most: float) -> bool:
	if not _on() or missed >= GIVE_UP:
		return false
	if where is Callable or where is Vector3:
		_pointer.show_at(where)
	asking = id
	Hud.prompt(action, words)
	var ok := await _until(test, most)
	asking = &""
	Hud.prompt_done()
	_pointer.leave(ok)
	if not _on():
		return false
	if not ok:
		missed += 1
		return false
	missed = 0
	done.append(id)
	learned.emit(id)
	Sfx.ui(&"task_done")
	await _wait(0.45)
	return true

func _on() -> bool:
	return is_inside_tree() and (not go_on.is_valid() or go_on.call())

func _until(test: Callable, most: float) -> bool:
	var t := 0.0
	while _on() and t < most:
		if test.call():
			return true
		await get_tree().process_frame
		if not is_inside_tree():
			return false
		if not get_tree().paused:        # behind the pause menu the lesson waits
			t += get_process_delta_time()
	return false

func _wait(seconds: float) -> void:
	await _until(func() -> bool: return false, seconds)

## In the yard, or this near to it.
func _here(more: float) -> bool:
	return is_instance_valid(_exo) and Yard.inside(_exo.global_position, more)

## Some of its parts do not stand any more.
static func broken(b: Breakable) -> bool:
	for i in b.count:
		if b.state[i] != Breakable.WHOLE:
			return true
	return false
