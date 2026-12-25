extends "res://tests/controls/city_course.gd"
## One robot against the eight buttons, in the real street: what the signs say, whether each press
## does it, and what the guard is worth while it fights.
##   bash tests/exo/drive.sh ../../controls/robot_course /tmp/out --from=warmup_1 --who=hornet [--dry] [--part=signs|hook|guard|tear|open|gadgets|throw|finish]
const BUTTONS: Array[StringName] = [&"grapple", &"guard", &"pile", &"thrust", &"jump", &"tether", &"puck", &"resonator", &"move_forward", &"move_left"]
var who: StringName
var bot: Robot
var home := Vector3.ZERO
var lost := 0.0
var hits := {}

func run() -> void:
	exo = d.exo
	exo.brain = Callable()
	who = StringName(str(Game.args.get("who", "hornet")))
	home = exo.global_position
	var over := CanvasLayer.new()
	add_child(over)
	mark = AimMark.new()
	mark.book = "user://city_course.cfg"
	over.add_child(mark)
	mark.forget()
	exo.hurt.connect(func(a: Variant = null, _b: Variant = null, _c: Variant = null) -> void:
		if a is Hit:
			lost += (a as Hit).amount
			hits[(a as Hit).kind] = int(hits.get((a as Hit).kind, 0)) + 1)
	var only := str(Game.args.get("part", ""))
	for what: String in ["signs", "hook", "guard", "tear", "open", "gadgets", "throw", "finish"]:
		if only == "" or only == what:
			d.say("---- %s: %s" % [who, what])
			await call("_" + what)
	mark.forget()

func alive() -> bool:
	return is_instance_valid(bot) and not bot.dead

## A fresh one, so far ahead and so high, and the player whole again where he started.
func _meet(far: float, high: float) -> void:
	for a in BUTTONS:
		Input.action_release(a)
	if is_instance_valid(bot):
		bot.queue_free()
		await d.ticks(5)
	exo.put(Transform3D(Basis.IDENTITY, home))
	exo.velocity = Vector3.ZERO
	exo.hull = exo.tune.hull
	exo.charges = 3.0
	lost = 0.0
	hits.clear()
	bot = Game.spawn(who, home + Vector3(0, high, -far)) as Robot
	await d.ticks(20)
	bot.part_broken.connect(func(p: RobotPart) -> void: d.say("  ** its %s comes off" % p.name))
	bot.died.connect(func(h: Variant = null) -> void: d.say("  ** it is dead (%s)" % ((h as Hit).kind if h is Hit else &"?")))

func _at(id := &"") -> Vector3:
	if not is_instance_valid(bot):
		return home + Vector3(0, 5, -20)
	var p := bot.part(id) if id != &"" else null
	return p.global_transform * p.center_of_mass if is_instance_valid(p) else bot.center()

func _look(n: int, id := &"") -> void:
	for i in n:
		d.look_at_point(_at(id))
		await d.ticks(1)

func _tap(a: StringName, n := 3) -> void:
	Input.action_press(a)
	await d.ticks(n)
	Input.action_release(a)

func _far() -> float:
	return _at().distance_to(exo.eye.eye_now())

## It fights for twelve seconds and the player only looks at it: how often is there a sign?
func _signs() -> void:
	await _meet(22.0, 9.0)
	var seen := {}
	var n := 0
	for i in 720:
		d.look_at_point(_at())
		await d.ticks(1)
		if i % 6 == 0:
			n += 1
			var m: Dictionary = exo.hands.mark
			var key := "hook %s, left %s, right %s" % [m.hook, m.left, m.right]
			seen[key] = int(seen.get(key, 0)) + 1
		if i % 120 == 0:
			tell("%.0f m away" % _far())
	for k: String in seen:
		d.say("  .. %3.0f%% of the time: %s" % [100.0 * seen[k] / n, k])
	d.say("  .. it cost %.0f hull %s" % [lost, hits])
	await d.snap("signs")

## The hook on it: who goes where?
func _hook() -> void:
	await _meet(20.0, 8.0)
	for id: StringName in _parts():
		await _meet(20.0, 8.0)
		await _look(30, id)
		tell("%.0f m, its %s" % [_far(), id])
		Input.action_press(&"grapple")
		for i in 12:
			await _look(15, id)
			d.say("  .. hook %d, haul %s, %.1f m from it, it moves %.1f m/s, its hull %.0f, lost %.0f" % [exo.grapple.state, exo.belt.haul.is_active(), _far(),
				bot.velocity().length() if is_instance_valid(bot) else 0.0, bot.hull if is_instance_valid(bot) else 0.0, lost])
			if i == 5:
				await d.snap("hook_" + id)
		Input.action_release(&"grapple")
		await d.ticks(40)
		tell("let go")

## Twelve seconds of its fight, standing there, with and without the guard.
func _guard() -> void:
	for up: bool in [false, true]:
		await _meet(22.0, 9.0)
		var most := 0
		var had := {}
		for i in 900:
			d.look_at_point(_at())
			if up and i % 240 < 200:
				Input.action_press(&"guard")
			else:
				Input.action_release(&"guard")
			await d.ticks(1)
			most = maxi(most, exo.belt.palm.held.size())
			for h: Variant in exo.belt.palm.held:
				var b: Object = h.body if h is Object and &"body" in h else null
				if is_instance_valid(b) and not had.has(b.get_instance_id()):
					had[b.get_instance_id()] = true
					d.say("  .. into the palm: %s (%.0f kg), it is %.0f m away" % [b.name, Phys.mass(b), _far()])
			if up and i == 400:
				await d.snap("guard")
		d.say("%s: 15 s of its fight cost %.0f hull %s, most in the palm %d, its hull %.0f" % ["guard up" if up else "no guard", lost, hits, most, bot.hull if is_instance_valid(bot) else 0.0])

func _parts() -> Array[StringName]:
	var out: Array[StringName] = []
	var asked := str(Game.args.get("parts", ""))
	if asked != "":
		for a in asked.split(","):
			out.append(StringName(a))
		return out
	for p in bot.parts if is_instance_valid(bot) else [] as Array[RobotPart]:
		out.append(p.id)
	return out

## It reels: what can be had by hand, and does it come?
func _tear() -> void:
	await _meet(12.0, 4.0)
	bot.stun(20.0)
	await d.ticks(60)
	for id: StringName in _parts():
		if not is_instance_valid(bot):
			break
		# The player stands or hangs right beside it.
		var to := _at(id) - _at()
		to.y = 0.0
		exo.put(Transform3D(Basis.IDENTITY, _at(id) + (to.normalized() if to.length() > 0.3 else Vector3.BACK) * 2.6 - Vector3.UP * 1.6))
		exo.velocity = Vector3.ZERO
		await _look(4, id)
		tell("it reels, its %s, %.1f m" % [id, _at(id).distance_to(exo.eye.eye_now())])
		if exo.hands.mark.left == Hands.TEAR:
			await _tap(&"guard")
			await d.ticks(45)
			var held: RigidBody3D = exo.moves.call(&"holding") if exo.moves else null
			d.say("  .. in the fist: %s" % [held.name if held else "nothing"])
			await d.snap("torn_" + id)
			await _tap(&"pile")
			await d.ticks(30)
			bot.stun(20.0)

func _gadgets() -> void:
	for g: StringName in [&"tether", &"puck", &"resonator"]:
		await _meet(16.0, 7.0)
		await _look(40)
		tell("%s, %.0f m away" % [g, _far()])
		await _tap(g)
		await _look(20)
		if g == &"tether":
			# The other end: the ground at the player's feet.
			d.look(rad_to_deg(exo.eye.yaw), -40.0)
			await d.ticks(3)
			await _tap(g)
		await d.snap(g)
		var from := bot.hull
		for i in 5:
			await _look(60)
			d.say("  .. %d s: its hull %.0f of %.0f, %.1f m/s, %.1f m up, stunned %.1f s, lost %.0f" % [i + 1, bot.hull if is_instance_valid(bot) else 0.0, from,
				bot.velocity().length() if is_instance_valid(bot) else 0.0, _at().y, bot.stun_left if is_instance_valid(bot) else 0.0, lost])

## The nearest car on the hook and thrown at it, three times.
func _throw() -> void:
	for turn in 3:
		await _meet(20.0, 8.0)
		var car := nearest(&"car", 60.0) as RigidBody3D
		if car == null:
			d.say("no car near by")
			return
		car.global_position = exo.global_position + Vector3(5, 1.0, -3)
		await d.ticks(20)
		d.look_at_point(car.global_position)
		await d.ticks(4)
		Input.action_press(&"grapple")
		await d.ticks(60)
		await _look(40)
		tell("a car on the hook, aiming at it")
		var from := bot.hull
		await _tap(&"pile")
		Input.action_release(&"grapple")
		var near := INF
		for i in 90:
			await d.ticks(1)
			if is_instance_valid(car) and is_instance_valid(bot):
				near = minf(near, car.global_position.distance_to(_at()))
		d.say("  .. thrown: came within %.1f m, its hull %.0f to %.0f" % [near, from, bot.hull if is_instance_valid(bot) else 0.0])

func _finish() -> void:
	await _meet(10.0, 5.0)
	bot.hull = bot.hull * 0.1
	bot.stun(12.0)
	for far: float in [9.0, 6.0, 4.0]:
		var to := exo.global_position - _at()
		to.y = 0.0
		exo.put(Transform3D(Basis.IDENTITY, _at() + to.normalized() * far - Vector3.UP * 1.6))
		exo.velocity = Vector3.ZERO
		await _look(8)
		tell("nearly done for, %.0f m away" % _far())
	await d.snap("finish_offer")
	await _tap(&"pile")
	for i in 5:
		await d.ticks(14)
		await d.snap("finish_%d" % i)
	await d.ticks(60)
	d.say("  .. it is %s" % ("alive, hull %.0f" % bot.hull if alive() else "dead"))

## Thrown out of step for a moment, and a person's hand: a quarter of a second to see it, then the
## ram. Does it land in time, from near and far, wound up a little and all the way?
func _open() -> void:
	for far: float in [5.0, 9.0, 13.0]:
		if Game.args.has("far") and float(Game.args.far) != far:
			continue
		for hold: float in [0.35, 0.7, 1.05]:
			await _meet(far, 4.0 if who in [&"kites", &"balloonist", &"magpie", &"hornet"] else 0.0)
			if bot.has_method(&"begin_nothing"):
				bot.call(&"begin_nothing")
			exo.hull = 9999.0
			await _look(20)
			var blow: Array[Hit] = []
			exo.pile_hit.connect(func(h: Hit) -> void: blow.append(h))
			bot.open_up(1.6, &"trip")
			await _look(15)
			if hold > 1.0:
				await d.snap("open_%d" % int(far))
			var had := bot.hull
			Input.action_press(&"pile")
			await _look(int(hold * 60.0))
			Input.action_release(&"pile")
			if hold > 0.5 and hold < 1.0:
				await d.snap("late_%d" % int(far))
			await _look(40)
			d.say("  %.0f m, wound up %.2f s: %s, hull %.0f to %.0f" % [far, hold,
				"nothing met" if blow.is_empty() else "%.0f points, %s" % [blow[0].amount, "in the opening" if blow[0].in_opening else "too late or not at it"],
				had, bot.hull if is_instance_valid(bot) else 0.0])
