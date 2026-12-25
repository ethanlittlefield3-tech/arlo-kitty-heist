extends TestCase

func run() -> void:
	yard()
	await ticks(2)
	var ways := Ways.new()
	add_child(ways)
	var named: Array[StringName] = []
	ways.found.connect(func(id: StringName, _t: String) -> void: named.append(id))
	var bot := Game.spawn(&"no_such_robot", Vector3(0, 0, -20))
	Hit.deal(bot, Hit.make(Hit.PILE, 900.0, bot.global_position, Vector3.FORWARD, Game.exo))
	check(named.size() == 1 and named[0] == &"ram", "The first robot beaten with a full ram counts as a new way")
	var car := RigidBody3D.new()
	car.add_to_group(&"car")
	add_child(car)
	bot = Game.spawn(&"no_such_robot", Vector3(10, 0, -20))
	Hit.deal(bot, Hit.make(Hit.CRUSH, 900.0, bot.global_position, Vector3.FORWARD, Game.exo, car))
	check(named.back() == &"car", "Beating one with a car is another way")
	bot = Game.spawn(&"no_such_robot", Vector3(-10, 0, -20))
	Hit.deal(bot, Hit.make(Hit.CRUSH, 900.0, bot.global_position, Vector3.FORWARD, Game.exo, car))
	check(named.size() == 2 and ways.beaten == 3, "The same way twice is counted but not new")
	var other := Game.spawn(&"no_such_robot", Vector3(20, 0, -20))
	var limb := RigidBody3D.new()
	other.add_child(limb)
	bot = Game.spawn(&"no_such_robot", Vector3(28, 0, -20))
	Hit.deal(bot, Hit.make(Hit.CRUSH, 900.0, bot.global_position, Vector3.FORWARD, Game.exo, limb))
	check(named.back() == &"robot", "A robot thrown into another one counts as such, whichever part of it hits")
	for f: StringName in Tips.FIGHTS:
		for wave: Array in Tips.FIGHTS[f].waves:
			for r: Array in wave:
				check(Game.ROBOTS.has(r[0]), "%s brings a robot that exists: %s" % [f, r[0]])
	for k: StringName in Game.ROBOTS:
		check(k == &"crawler" or Tips.ROBOTS.has(k), "There is a tip for %s" % k)
	var up: Array[Node3D] = []
	for i in 3:
		up.append(Game.spawn(&"no_such_robot", Vector3(i * 8, 0, -40)))
	Hit.deal(up[0], Hit.make(Hit.PILE, 900.0, up[0].global_position, Vector3.FORWARD, Game.exo))
	up[1].free()
	up = Story.still_up(up)
	check(up.size() == 1, "A beaten robot, also one that is gone already, does not hold up the story")
