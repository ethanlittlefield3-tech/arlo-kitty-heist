class_name BotTakes
## The things a robot can be filmed at. Time 0 is when it begins.

func take_stand(_f: Node) -> void:
	pass

func take_walk(f: Node) -> void:
	f.lead = 2.0
	f.bot.set(&"walk", Vector3(0, 0, -3.2))

func take_start(f: Node) -> void:
	f.lead = 1.0
	f.at(0.0, func() -> void: f.bot.set(&"walk", Vector3(0, 0, -3.6)))
	f.at(1.6, func() -> void: f.bot.set(&"walk", Vector3.ZERO))

func take_jab(f: Node) -> void:
	f.lead = 1.0
	f.at(0.0, func() -> void: f.strike(&"arm_r", 30.0, Vector3(0.2, 0, 1), 3000.0))

func take_ram(f: Node) -> void:
	f.lead = 1.0
	f.at(0.0, func() -> void: f.strike(&"core", 140.0, Vector3(0.1, 0, 1), 26000.0))

func take_stun(f: Node) -> void:
	f.lead = 1.0
	f.at(0.0, func() -> void: f.bot.stun(1.4))

func take_strain(f: Node) -> void:
	f.lead = 1.0
	f.at(0.0, func() -> void: _every_tick(f, 1.4, func() -> void: f.bot.motion.strain(Vector3(14, 2, -4), 1.0)))

func take_haul(f: Node) -> void:
	f.lead = 1.0
	f.follow = false
	f.from_bot = Vector3(0, 3, -17)
	f.at(0.0, func() -> void: f.pull_to = Vector3(5, 9, 0))
	f.at(0.8, func() -> void: f.pull_to = Vector3(-7, 9, 0))
	f.at(1.6, func() -> void: f.pull_to = Vector3(7, 8, 0))

func take_die(f: Node) -> void:
	f.lead = 1.0
	f.at(0.0, func() -> void: f.strike(&"core", 5000.0, Vector3(0.3, 0, 1), 9000.0))

func take_diehaul(f: Node) -> void:
	take_haul(f)
	f.at(1.0, func() -> void:
		f.pull_to = Vector3.INF
		f.strike(&"core", 5000.0, Vector3(0.3, 0, 1), 0.0))

func take_fly(f: Node) -> void:
	f.lead = 1.0
	f.at(0.0, func() -> void: f.bot.set(&"fly_to", Vector3(12, 9, 0)))
	f.at(1.2, func() -> void: f.bot.set(&"fly_to", Vector3(0, 9, -10)))

func _every_tick(f: Node, seconds: float, what: Callable) -> void:
	var end: float = f.clock + seconds
	while f.clock < end and is_instance_valid(f.bot):
		what.call()
		await f.get_tree().physics_frame
