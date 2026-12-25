extends "res://tests/controls/city_course.gd"
## The Paver with the eight buttons, in the real street: what the sign says at each of its parts,
## whether the press does it, and what guard and dash are worth against its slam and its charge.
##   bash tests/exo/drive.sh ../../controls/paver_course /tmp/out --from=warmup_1 [--dry] [--part=signs|hook|tear|throat|slam|charge|finish]
var bot: Paver
var spot := Vector3.ZERO

func run() -> void:
	exo = d.exo
	exo.brain = Callable()
	var over := CanvasLayer.new()
	add_child(over)
	mark = AimMark.new()
	mark.book = "user://city_course.cfg"
	over.add_child(mark)
	mark.forget()
	spot = Story.spot("boss")
	exo.hurt.connect(func(a: Variant = null, _b: Variant = null, _c: Variant = null) -> void:
		if a is Hit:
			d.say("  ** hurt %.0f by %s, hull %.0f" % [(a as Hit).amount, (a as Hit).kind, exo.hull]))
	var only := str(Game.args.get("part", ""))
	for what: String in ["signs", "hook", "tear", "throat", "slam", "charge", "finish"]:
		if only == "" or only == what:
			d.say("---- %s" % what)
			await call("_" + what)
	mark.forget()

## A fresh Paver on the open street, the player so far in front of it.
func _meet(far: float, still := true) -> void:
	for a: StringName in [&"grapple", &"guard", &"pile", &"thrust", &"move_forward", &"move_left"]:
		Input.action_release(a)
	if is_instance_valid(bot):
		bot.queue_free()
		await d.ticks(5)
	bot = Game.spawn(&"paver", spot) as Paver
	await d.ticks(20)
	if still:
		bot.begin_nothing()
	bot.acted.connect(func(w: StringName) -> void: d.say("  .. it does: %s" % w))
	bot.died.connect(func(_h: Variant = null) -> void: d.say("  ** it is dead"))
	exo.hull = exo.tune.hull
	exo.charges = 3.0
	_stand(Vector3(0, 0, -far))
	await d.ticks(25)

func _stand(local: Vector3) -> void:
	var p := bot.core.global_transform.orthonormalized() * Vector3(local.x, 0.0, local.z)
	p.y = 0.4
	exo.put(Transform3D(Basis.IDENTITY, p))
	exo.velocity = Vector3.ZERO

func _part(id: StringName) -> Vector3:
	var p := bot.part(id)
	return p.global_transform * p.center_of_mass if is_instance_valid(p) else bot.center()

func _look_at(id: StringName, n := 14) -> void:
	for i in n:
		d.look_at_point(_part(id))
		await d.ticks(1)

func _tap(a: StringName, n := 3) -> void:
	Input.action_press(a)
	await d.ticks(n)
	Input.action_release(a)

func _signs() -> void:
	await _meet(12.0)
	for far: float in [12.0, 6.5]:
		_stand(Vector3(0.0, 0, -far - 0.0))
		await d.ticks(10)
		for id: StringName in [&"drum", &"fork", &"hull", &"head", &"wing_l", &"throat", &"stack_l"]:
			await _look_at(id)
			tell("%.0f m, its %s" % [far, id])
	_stand(Vector3(5.5, 0, 0))
	for id: StringName in [&"track_r", &"hull", &"wing_r", &"head", &"mould", &"stack_r"]:
		await _look_at(id)
		tell("beside it, its %s" % id)
	bot.stun(9.0)
	await d.ticks(30)
	for id: StringName in [&"track_r", &"hull", &"wing_r", &"head", &"mould", &"stack_r", &"throat"]:
		await _look_at(id)
		tell("it reels, its %s" % id)
	await _look_at(&"wing_r")
	await d.snap("reels")

func _hook() -> void:
	await _meet(22.0)
	for id: StringName in [&"head", &"wing_l", &"hull"]:
		_stand(Vector3(0, 0, -22))
		await d.ticks(20)
		await _look_at(id)
		tell("22 m, its %s" % id)
		Input.action_press(&"grapple")
		for i in 6:
			await d.ticks(15)
			d.say("  .. hook %d, haul %s, me at %s of it, it moves %.1f m/s" % [exo.grapple.state, exo.belt.haul.is_active(), (bot.core.global_transform.affine_inverse() * exo.global_position).snappedf(0.1), bot.core.linear_velocity.length()])
		Input.action_release(&"grapple")
		await d.ticks(40)
		d.say("  .. let go: me at %s of it, on foot %s" % [(bot.core.global_transform.affine_inverse() * exo.global_position).snappedf(0.1), exo.on_foot])
	await d.snap("after_hook")

func _tear() -> void:
	for id: StringName in [&"wing_r", &"head", &"stack_r"]:
		await _meet(12.0)
		_stand(Vector3(4.2, 0, 0.2) if id != &"stack_r" else Vector3(4.2, 0, 2.6))
		bot.stun(6.0)
		await d.ticks(30)
		await _look_at(id)
		tell("it reels, its %s, %.1f m away" % [id, _part(id).distance_to(exo.eye.eye_now())])
		await d.snap("tear_" + id)
		await _tap(&"guard")
		await d.ticks(50)
		tell("tapped guard")
		var held: RigidBody3D = exo.moves.call(&"holding") if exo.moves else null
		d.say("  .. in the fist: %s, the %s is %s" % [held, id, "on it" if bot.has(id) else "off"])
		await d.snap("torn_" + id)
		await _look_at(&"throat")
		tell("at its throat with that")
		var hull := bot.hull
		await _tap(&"pile")
		await d.ticks(60)
		d.say("  .. thrown into the throat: hull %.0f to %.0f, it does %s, eaten %.0f" % [hull, bot.hull, bot.act_name(), bot.eaten])

## What is thrown at its throat has to land in there: that is how a person beats it. A lump and a
## barrel, off the hook and out of the hand, from two distances. `--way=open|wave|prowl` for one.
func _throat() -> void:
	var good := 0
	var all := 0
	for way: String in ["open", "wave", "prowl"]:
		if not str(Game.args.get("way", way)) == way:
			continue
		for far: float in [9.0, 15.0]:
			for kg: float in [420.0, 160.0]:
				for hand: bool in [false, true]:
					all += 1
					good += 1 if await _feed(way, far, kg, hand) else 0
	d.say("  %d of %d went down its throat" % [good, all])

func _feed(way: String, far: float, kg: float, hand: bool) -> bool:
	await _meet(far, way != "prowl")
	var lump := RigidBody3D.new()
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(0.9, 0.7, 0.9) if kg > 200.0 else Vector3(0.6, 0.9, 0.6)
	c.shape = b
	lump.add_child(c)
	lump.mass = kg
	Game.home().add_child(lump)
	Wreck.adopt(lump, &"concrete" if kg > 200.0 else &"metal")
	var ahead := bot.core.global_position - exo.global_position
	ahead.y = 0.0
	lump.global_position = exo.global_position + ahead.normalized() * 3.5 + Vector3.UP * 1.2
	await d.ticks(4)
	if hand:
		exo.belt.palm.take(lump)
	else:
		for i in 6:
			d.look_at_point(lump.global_position)
			await d.ticks(1)
		Input.action_press(&"grapple")
		for i in 16:
			d.look_at_point(lump.global_position)
			await d.ticks(1)
	# A person looks at the glow between its flaps, not at a point.
	var off := Vector3(randf_range(-0.6, 0.6), randf_range(0.2, 1.3), 0.0)
	for i in 50:
		d.look_at_point(_part(&"throat") + bot.core.global_basis * off)
		await d.ticks(1)
	match way:
		"open": bot.stun(2.4)
		"wave": bot.begin_wave()
	for i in 26:
		d.look_at_point(_part(&"throat") + bot.core.global_basis * off)
		await d.ticks(1)
	if not is_instance_valid(lump) or not lump.is_inside_tree() or not exo.hands.full():
		d.say("  %s, %.0f m, %.0f kg, %s: he lost it before he could throw" % [way, far, kg, "hand" if hand else "hook"])
		return false
	var sign_: Dictionary = exo.hands.mark.duplicate()
	var open_ := bot.flaps
	var hull := bot.hull
	await _tap(&"pile")
	Input.action_release(&"grapple")
	var near := INF
	var by := Vector3.ZERO
	var ate := false
	for i in 80:
		await d.ticks(1)
		ate = ate or bot.eaten > 0.0 or bot.doing == Paver.JAM or bot.gutted
		if is_instance_valid(lump) and lump.is_inside_tree():
			var l := bot.part(&"throat").global_transform.affine_inverse() * lump.global_position if bot.has(&"throat") else Vector3.INF
			if l.length() < near:
				near = l.length()
				by = l
	d.say("  %s, %.0f m, %.0f kg, %s: %s. The sign said %s, flaps %.1f, nearest %s, hull %.0f to %.0f, eaten %.0f, it does %s" % [
		way, far, kg, "hand" if hand else "hook", "IN" if ate else "missed", sign_.right, open_, by.snappedf(0.1), hull, bot.hull, bot.eaten, bot.act_name()])
	if is_instance_valid(lump):
		lump.queue_free()
	return ate

func _slam() -> void:
	for how: String in ["stands there", "guard", "guard late", "dash aside", "jumps"]:
		await _meet(12.0)
		bot.begin_wave()
		var hull := exo.hull
		for i in 130:
			d.look_at_point(bot.center())
			match how:
				"guard": Input.action_press(&"guard")
				"guard late": if i == 48: Input.action_press(&"guard")
				"dash aside":
					Input.action_press(&"move_left")
					if i == 50: Input.action_press(&"thrust")
					if i == 53: Input.action_release(&"thrust")
				"jumps":
					if i == 50: Input.action_press(&"jump")
					if i == 66: Input.action_release(&"jump")
			await d.ticks(1)
			if i == 60 and how == "guard":
				await d.snap("slam_guard")
		Input.action_release(&"guard")
		Input.action_release(&"move_left")
		Input.action_release(&"jump")
		await d.ticks(30)
		d.say("%-14s against the slam: lost %.0f" % [how, hull - exo.hull])

func _charge() -> void:
	for how: String in ["stands there", "guard", "dash aside", "hits it"]:
		await _meet(26.0)
		bot.begin_charge()
		var hull := exo.hull
		var its := bot.hull
		var done := false
		for i in 260:
			d.look_at_point(bot.center())
			var gap := bot.center().distance_to(exo.global_position)
			match how:
				"guard": Input.action_press(&"guard")
				"dash aside":
					if gap < 13.0 and not done:
						done = true
						Input.action_press(&"move_left")
						_tap(&"thrust")
				"hits it":
					if i > 20: Input.action_press(&"pile")
					if gap < 8.0 and not done:
						done = true
						Input.action_release(&"pile")
			await d.ticks(1)
			if done and how == "hits it": Input.action_release(&"pile")
			if gap < 9.0 and how == "guard" and not done:
				done = true
				tell("it is about to hit the guard")
				await d.snap("charge_guard")
		Input.action_release(&"guard")
		Input.action_release(&"move_left")
		d.say("%-14s against the charge: lost %.0f, it lost %.0f and does %s" % [how, hull - exo.hull, its - bot.hull, bot.act_name()])

func _finish() -> void:
	await _meet(8.0)
	bot.hull = bot.max_hull * 0.1
	bot.stun(8.0)
	await d.ticks(20)
	for far: float in [14.0, 10.0, 7.5, 6.0]:
		_stand(Vector3(0, 0, -far))
		await d.ticks(10)
		await _look_at(&"throat")
		tell("nearly done for, %.0f m in front" % far)
	for side: float in [6.0, 4.5]:
		_stand(Vector3(side, 0, 0))
		await d.ticks(10)
		await _look_at(&"hull")
		tell("nearly done for, %.1f m beside" % side)
	await d.snap("finish_offer")
	await _tap(&"pile")
	for i in 6:
		await d.ticks(14)
		await d.snap("finish_%d" % i)
	await d.ticks(60)
	d.say("  .. it is %s" % ("dead" if not is_instance_valid(bot) or bot.dead else "alive, hull %.0f" % bot.hull))
