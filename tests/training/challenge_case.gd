class_name ChallengeCase
extends TestCase
## Plays a challenge the way the game does: the real block, the real mode, the real buttons.

var exo: Exo
var mode: Mode
var ch: Challenge
var bot: HandBot
var _city: Node3D

func open(id: StringName) -> void:
	Game.arena = self
	seed(int(Game.args.get("seed", "3")))
	_city = (load("res://city/city.tscn") as PackedScene).instantiate()
	add_child(_city)
	add_child(Yard.new())
	await ticks(4)
	Bests.file = "user://test_%s.cfg" % id
	DirAccess.remove_absolute(Bests.file)
	Bests._cfg = null
	exo = (load("res://exo/exo.tscn") as PackedScene).instantiate()
	exo.transform = _city.call(&"spawn_point", &"start")
	add_child(exo)
	exo.cam.make_current()
	mode = (load("res://flow/challenges/challenges.gd") as GDScript).new()
	mode.exo = exo
	mode.ways = Ways.new()
	add_child(mode.ways)
	add_child(mode)
	exo.died.connect(func(_a: Variant = null) -> void: mode.died())
	await mode.start(id)
	ch = mode.ch
	bot = HandBot.new(exo, func() -> bool: return is_instance_valid(ch) and (ch.running or mode.waiting))
	await ticks(30)
	check(exo.on_foot and exo.global_position.distance_to(ch.start_spot().origin) < 0.8, "The start is a place to stand")
	check(not ch.running, "Nothing counts before the first move")
	check(mode._hint.size() == 2 and str(mode._hint[1]).split(" ").size() <= 6, "Whoever plays it for the first time is told what to press, in six words at most (%s)" % [mode._hint])

## Waits until it is over. True when it was won.
func over(most: float) -> bool:
	for i in int(most * 60.0):
		if not ch.running and not mode.waiting:
			break
		await get_tree().physics_frame
	bot.rest()
	check(mode._hint.is_empty(), "No prompt stays up after the end")
	return mode.medal > 0

func close() -> void:
	bot.rest()
	DirAccess.remove_absolute(Bests.file)
	Bests._cfg = null

func say_score() -> void:
	print("%s: %s, %s (seed %s)" % [ch.row.title, ChallengeList.text(ch.row, ch.score), ChallengeList.MEDALS[mode.medal] if mode.medal > 0 else "no medal", Game.args.get("seed", "3")])
