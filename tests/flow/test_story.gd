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
				check(ResourceLoader.exists(Game.ROBOTS.get(r[0], "")), "%s brings a robot that is really built, no stand-in: %s" % [f, r[0]])
	for k: StringName in Game.ROBOTS:
		check(k == &"crawler" or Tips.ROBOTS.has(k), "There is a tip for %s" % k)
	var up: Array[Node3D] = []
	for i in 3:
		up.append(Game.spawn(&"no_such_robot", Vector3(i * 8, 0, -40)))
	Hit.deal(up[0], Hit.make(Hit.PILE, 900.0, up[0].global_position, Vector3.FORWARD, Game.exo))
	up[1].free()
	up = Story.still_up(up)
	check(up.size() == 1, "A beaten robot, also one that is gone already, does not hold up the story")
	warm_once()
	back_in()

func warm_once() -> void:
	Story.file = "user://test_story.cfg"
	Story.hands = "user://test_story_hands.cfg"
	for f in [Story.file, Story.hands]:
		DirAccess.remove_absolute(f)
	check(not Story.warm(), "Somebody new gets the warm-up")
	Story.stay_warm()
	check(Story.warm(), "and only once: the next time starts in the first fight")
	DirAccess.remove_absolute(Story.file)
	var h := ConfigFile.new()
	for k in ["hit", "go", "ram", "bring", "take"]:
		h.set_value("used", k, 3)
	h.save(Story.hands)
	check(Story.warm(), "Somebody who used most buttons in an earlier version needs none either")
	for f in [Story.file, Story.hands]:
		DirAccess.remove_absolute(f)
	Story.file = "user://story.cfg"
	Story.hands = "user://hands.cfg"
	check(not Story.warm(), "A run without a window always has it")

func back_in() -> void:
	var main := load("res://flow/main.gd") as GDScript
	var spots: Array[Transform3D] = []
	for x: float in [0.0, 40.0, 80.0, 160.0]:
		spots.append(Transform3D(Basis.IDENTITY, Vector3(x, 0, 0)))
	var fell := Vector3(38, 0, 0)
	var at: Transform3D = main.call(&"back_in", spots, fell, PackedVector3Array([Vector3(42, 0, 0)]))
	check(at.origin.x == 0.0 or at.origin.x == 80.0, "The next exo comes down near where the last one fell, not in front of the robot (%.0f m off)" % at.origin.distance_to(fell))
	at = main.call(&"back_in", spots, fell, PackedVector3Array())
	check(at.origin.x == 40.0, "with nobody about, at the nearest spot")
	at = main.call(&"back_in", spots, fell, PackedVector3Array([Vector3(0, 0, 0), Vector3(30, 0, 0), Vector3(75, 0, 0), Vector3(140, 0, 0)]))
	check(at.origin.x == 160.0, "and with robots everywhere where the most room is")
