extends PlayRun
## Plays into the slow moment that comes when a big building lets go: does every button still do
## what it does, does the suit take the same way as at full speed, does the picture move evenly.
## Windowless runs have no slow motion, so it is switched on here. --only=ways,taps,real

const HEAVY := 900_000.0
const TAPS := {
	&"jump": [&"jumped"], &"thrust": [&"thrusted"], &"grapple": [&"grapple_fired", &"grapple_missed"],
	&"pile": [&"pile_fired"], &"guard": [&"plate_up"]}

var _trail: Array = []       # one for each picture: [game seconds, place, the eye, speed of time]
var _follow := false
var _clock := 0.0            # game seconds since the way began

func _process(dt: float) -> void:
	if _follow:
		_clock += dt
		_trail.append([_clock, Game.exo.global_position, Game.exo.cam.global_position, Engine.time_scale])

func play() -> void:
	Game.exo.no_harm = true
	bot.on = false
	Game.headless = false
	var only := names_in("only")
	if only.is_empty() or only.has(&"ways"):
		await _ways()
	if only.is_empty() or only.has(&"taps"):
		await _taps()
	if only.is_empty() or only.has(&"real"):
		await _real()
	Game.headless = DisplayServer.get_name() == "headless"

func _slow_down() -> void:
	for n in get_tree().root.find_children("*", "SlowFall", true, false):
		n.rest = 0.0
	Wreck.let_go.emit(null, Game.exo.global_position + Vector3(0, 6, -12), HEAVY)

func _calm() -> void:
	bot.rest()
	for i in 600:
		if Engine.time_scale > 0.999 and Engine.physics_ticks_per_second == 60:
			break
		await get_tree().process_frame
	await ticks(20)

func _pictures(n: int) -> void:
	for i in n:
		await get_tree().process_frame

## The same moves with and without the slow moment, timed by the game's own clock. A swing is never
## twice the same, not at full speed either: up to 6.5 m apart after two seconds.
func _ways() -> void:
	var ways := {
		"run": [[0.0, &"move_forward", 1.6]],
		"run and jump twice": [[0.0, &"move_forward", 1.8], [0.5, &"jump", 0.1], [0.9, &"jump", 0.1]],
		"dash on the ground": [[0.0, &"move_right", 1.6], [0.5, &"thrust", 0.08]],
		"dash in the air": [[0.0, &"move_forward", 1.8], [0.3, &"jump", 0.1], [0.6, &"thrust", 0.08]],
		"hook and swing": [[0.0, &"move_forward", 1.8], [0.1, &"jump", 0.1], [0.4, &"grapple", 1.3]],
		"ram": [[0.0, &"move_forward", 1.6], [0.2, &"pile", 0.9]],
	}
	for w: String in ways:
		var a: Array = await _way(ways[w], w.begins_with("hook"), false)
		var again: Array = await _way(ways[w], w.begins_with("hook"), false)
		var b: Array = await _way(ways[w], w.begins_with("hook"), true)
		var slowest := 1.0
		for m: Array in b:
			slowest = minf(slowest, m[3])
		var apart := _apart(a, b)
		var usual := _apart(a, again)
		var jerks := _uneven(b)
		result(slowest < 0.4 and apart < maxf(8.0 if w.begins_with("hook") else 1.0, usual * 2.0), "In slow time the way is the same: %s" % w,
			{"apart_m": snappedf(apart, 0.01), "two_at_full_speed_m": snappedf(usual, 0.01), "slowest": snappedf(slowest, 0.01), "far_m": snappedf(a[-1][1].distance_to(a[0][1]), 0.1)})
		result(jerks.worst < maxf(2.0, _uneven(a).worst * 1.5), "In slow time the picture moves evenly: %s" % w, {"slow": jerks, "full": _uneven(a)})

func _way(steps: Array, up: bool, slow: bool) -> Array:
	await _calm()
	put(Vector3(20, 0.2, 40))
	Game.exo.eye.pitch = 0.0
	if up:
		_face_a_wall()
	await wait(0.6)
	_trail = []
	_clock = 0.0
	_follow = true
	if slow:
		_slow_down()
	var todo := steps.duplicate()
	while _clock < 2.2:
		while not todo.is_empty() and _clock >= todo[0][0]:
			bot.press(todo[0][1], todo[0][2])
			todo.pop_front()
		await get_tree().process_frame
	_follow = false
	return _trail.duplicate()

## Turns to the first wall within reach of the hook, and looks well above the head.
func _face_a_wall() -> void:
	var exo := Game.exo
	for i in 24:
		var b := Basis.from_euler(Vector3(0.4, i * TAU / 24.0, 0.0))
		var r: Dictionary = exo.ray(exo.chest(), exo.chest() - b.z * 45.0)
		if not r.is_empty() and r.distance > 20.0:
			exo.eye.yaw = i * TAU / 24.0
			exo.eye.pitch = 0.4
			return

func _at(trail: Array, t: float) -> Vector3:
	for i in range(1, trail.size()):
		if trail[i][0] >= t:
			var a: Array = trail[i - 1]
			var b: Array = trail[i]
			return (a[1] as Vector3).lerp(b[1], clampf(inverse_lerp(a[0], b[0], t), 0.0, 1.0))
	return trail[-1][1]

func _apart(a: Array, b: Array) -> float:
	var worst := 0.0
	for i in 44:
		worst = maxf(worst, _at(a, i * 0.05).distance_to(_at(b, i * 0.05)))
	return worst

## How much the eye's speed, by the game's clock, changes from one picture to the next (m/s).
func _uneven(trail: Array) -> Dictionary:
	var worst := 0.0
	var at := 0.0
	var many := 0
	var last := Vector3.INF
	for i in range(1, trail.size()):
		var dt: float = trail[i][0] - trail[i - 1][0]
		if dt < 0.0005:
			continue
		var v: Vector3 = (trail[i][2] - trail[i - 1][2]) / dt
		if last.is_finite():
			var jump := v.distance_to(last)
			if jump > 4.0:
				many += 1
			if jump > worst:
				worst = jump
				at = trail[i][0]
		last = v
	return {"worst": snappedf(worst, 0.1), "at": snappedf(at, 0.01), "over_4": many}

## A tap as short as a finger's, at every place between two steps of the slow time.
func _taps() -> void:
	for a: StringName in TAPS:
		var full := await _tap_all(a, false)
		var slow := await _tap_all(a, true)
		result(slow.missed <= full.missed, "In slow time a short press still counts: %s" % a, {"slow": slow, "full": full})

func _tap_all(action: StringName, slow: bool) -> Dictionary:
	var missed := 0
	var waits: Array = []
	for i in 9:
		await _calm()
		put(Vector3(20, 0.2, 40))
		Game.exo.eye.pitch = 0.5 if action == &"grapple" else 0.0
		await wait(1.6)                  # everything ready again
		var got := [false]
		var hear := func(_a: Variant = null, _b: Variant = null, _c: Variant = null) -> void: got[0] = true
		for s: StringName in TAPS[action]:
			Game.exo.connect(s, hear)
		if slow:
			_slow_down()
			await _pictures(20 + i)
		else:
			await _pictures(1)
		_send(action, true)
		await _pictures(1 + i / 3)
		_send(action, false)
		var n := 0
		while not got[0] and n < 45:
			n += 1
			await get_tree().process_frame
		for s: StringName in TAPS[action]:
			Game.exo.disconnect(s, hear)
		if got[0]:
			waits.append(n)
		else:
			missed += 1
	return {"missed": missed, "of": 9, "pictures_until": waits}

## The first key or mouse button of an action, as the system would send it.
func _send(action: StringName, down: bool) -> void:
	for e in InputMap.action_get_events(action):
		if e is InputEventKey or e is InputEventMouseButton:
			var c: InputEvent = e.duplicate()
			c.set(&"pressed", down)
			Input.parse_input_event(c)
			return

## Buildings that really fall, with somebody who fights on at their feet all the while.
func _real() -> void:
	for plan in CityPlans.all():
		if not plan.id in [&"tower", &"exchange", &"halden"]:
			continue
		await _calm()
		var feet: Array[Vector3] = []
		for p in plan.parts:
			if p.on.is_empty() and p.role in [CityPart.COLUMN, CityPart.CORE]:
				feet.append(plan.xf * p.xf.origin)
		feet.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.x < b.x)
		feet = feet.slice(0, ceili(feet.size() * 0.4))
		var mid: Vector3 = (plan.xf * plan.bounds.get_center()) * Vector3(1, 0, 1)
		var off := (-mid if mid.length() > 30.0 else Vector3.BACK).normalized() * (18.0 + 0.5 * minf(plan.bounds.size.x, 80.0))
		put(mid + off + Vector3.UP * 0.2, atan2(off.x, off.z))
		for n in get_tree().root.find_children("*", "SlowFall", true, false):
			n.rest = 0.0
		if get_tree().get_nodes_in_group(&"robots").is_empty():
			Game.spawn(&"paver", mid + off * 1.6)
		bot.on = true
		var seen := {"slow_pictures": 0, "slowest": 1.0, "fastest_exo": 0.0, "times": 0}
		var was := false
		for f in feet:
			for y: float in [0.8, 2.4]:
				Wreck.blast(f + Vector3.UP * y, 2.0, 700.0, 3000.0, Game.exo)
			await ticks(3)
		for i in 60 * 14:
			await get_tree().process_frame
			var slow := Engine.physics_ticks_per_second < 40
			seen.slow_pictures += int(slow)
			seen.times += int(slow and not was)
			was = slow
			seen.slowest = minf(seen.slowest, Engine.time_scale)
			seen.fastest_exo = maxf(seen.fastest_exo, snappedf(Game.exo.velocity.length(), 0.1))
		bot.on = false
		await _calm()
		seen.speed_after = Engine.time_scale
		seen.steps_after = Engine.physics_ticks_per_second
		result(seen.times <= 1 and seen.fastest_exo < 90.0 and seen.speed_after > 0.999 and seen.steps_after == 60, "Time slows at most once when the %s falls, and comes all the way back" % plan.id, seen)
