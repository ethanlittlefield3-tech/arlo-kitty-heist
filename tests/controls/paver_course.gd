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

func _throat() -> void:
	# A piece of rubble from the hook into the open hopper.
	await _meet(16.0)
	var thing := nearest(&"loose", 60.0, func(n: Node) -> bool: return n is RigidBody3D and not (n as RigidBody3D).freeze and (n as RigidBody3D).mass > 260.0 and (n as RigidBody3D).mass < 1500.0 and not n is RobotPart) as RigidBody3D
	if thing == null:
		d.say("nothing to throw near by")
		return
	d.say("%s, %.0f kg, %.0f m away" % [thing.name, thing.mass, thing.global_position.distance_to(exo.global_position)])
	thing.global_position = exo.global_position + Vector3(4, 1.5, 4)
	thing.linear_velocity = Vector3.ZERO
	await d.ticks(30)
	d.look_at_point(thing.global_position)
	await d.ticks(4)
	tell("at a loose thing")
	Input.action_press(&"grapple")
	await d.ticks(60)
	bot.stun(5.0)
	await d.ticks(20)
	await _look_at(&"throat", 30)
	tell("on the hook, aiming at the throat")
	await d.snap("throat_aim")
	var hull := bot.hull
	await _tap(&"pile")
	Input.action_release(&"grapple")
	await d.ticks(45)
	d.say("  .. thrown: hull %.0f to %.0f, it does %s, eaten %.0f" % [hull, bot.hull, bot.act_name(), bot.eaten])
	await d.snap("throat_hit")
	await d.ticks(200)
	d.say("  .. later: hull %.0f, it does %s" % [bot.hull, bot.act_name()])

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
