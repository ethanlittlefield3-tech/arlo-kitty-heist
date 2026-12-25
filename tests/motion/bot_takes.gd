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

## The timed third punch throws it out of step: it stands open for `--secs=1.4`. With `--ram=1.0`
## a full ram goes through it that long after.
func take_open(f: Node) -> void:
	f.lead = 1.0
	var secs := float(str(Game.args.get("secs", "1.4")))
	f.bot.max_hull = 9000.0
	f.bot.hull = 9000.0
	f.at(0.0, func() -> void:
		f.strike(&"core", 70.0, Vector3(0.1, 0, 1), 6000.0)
		f.bot.open_up(secs, &"stagger")
		f.bot.push(Vector3(0, 0, 1) * minf(f.bot.push_mass() * 1.6, 42000.0), f.bot.center()))
	if Game.args.has("ram"):
		f.at(float(str(Game.args.ram)), func() -> void:
			f.strike(&"core", 150.0, Vector3(0.1, 0, 1), 11000.0)
			f.bot.call(&"_use_opening")
			f.bot.push(Vector3(0, 0, 1) * minf(f.bot.push_mass() * 3.4, 42000.0), f.bot.center()))

func take_strain(f: Node) -> void:
	f.lead = 1.0
	f.at(0.0, func() -> void: _every_tick(f, 1.4, func() -> void: f.bot.motion.strain(Vector3(14, 2, -4), 1.0)))

func take_haul(f: Node) -> void:
	f.lead = 1.0
	f.follow = false
	f.from_bot = Vector3(0, 3, -17)
	# `--up=0` for a robot that is up there already.
	var up := float(str(Game.args.get("up", "7")))
	f.at(0.0, func() -> void: f.pull_to = f.start + Vector3(5, up, 0))
	f.at(0.8, func() -> void: f.pull_to = f.start + Vector3(-7, up, 0))
	f.at(1.6, func() -> void: f.pull_to = f.start + Vector3(7, up, 0))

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

## A robot of the air does one of its own things: `--act=1` is the number of it in its list
## (`Do` of the Hornet, `Mind` of the Magpie, `Doing` of the Kites, `Mode` of the Balloonist).
func take_act(f: Node) -> void:
	f.lead = float(str(Game.args.get("lead", "1.5")))
	var what := int(str(Game.args.get("act", "1")))
	f.at(0.0, func() -> void:
		for how: StringName in [&"attack", &"go", &"_begin"]:
			if f.bot.has_method(how):
				f.bot.call(how, what)
				return)

## It comes for the player and does nothing else (a robot with `calm`).
func take_come(f: Node) -> void:
	f.lead = float(str(Game.args.get("lead", "2")))
	f.bot.set(&"calm", true)

## Its legs are swept from under it while it stands, or while it walks with `--walk=1`.
func take_trip(f: Node) -> void:
	f.lead = 1.5
	f.bot.set(&"calm" if Game.args.has("walk") else &"idle", true)
	f.at(0.0, func() -> void: f.bot.trip(f.bot.center() + Vector3.DOWN * 2.0, f.bot.core.global_basis.z, 1.0))

## The Bulwark's shield is dragged aside for two seconds, to its left or (`--side=1`) its right.
func take_guard(f: Node) -> void:
	f.lead = 1.0
	f.bot.set(&"idle", true)
	var side := float(str(Game.args.get("side", "-1")))
	f.at(0.0, func() -> void: f.bot.call(&"guard_off", f.bot.global_transform * Vector3(6.0 * side, 0, -5), 2.0))

## Parts come off: `--lose=PodFL,PodBR`, half a second apart.
func take_lose(f: Node) -> void:
	f.lead = 1.0
	var t := 0.0
	for id in str(Game.args.get("lose", "")).split(",", false):
		f.at(t, func() -> void:
			if f.bot.has(StringName(id)):
				f.bot.part(StringName(id)).break_off(Vector3.UP * 60.0))
		t += 0.5

func _every_tick(f: Node, seconds: float, what: Callable) -> void:
	var end: float = f.clock + seconds
	while f.clock < end and is_instance_valid(f.bot):
		what.call()
		await f.get_tree().physics_frame
