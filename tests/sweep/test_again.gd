extends TestCase
## Tab right after a challenge starts it over, and the old end card stays away.

class Fake extends Challenge:
	func start_spot() -> Transform3D:
		return Transform3D(Basis.IDENTITY, Vector3(0, 0.1, 0))
	func rewind() -> bool:
		return true

func run() -> void:
	Bests.file = "user://test_again.cfg"
	yard(true)
	await ticks(3)
	var exo: Node3D = Game.exo
	var game: Mode = (load("res://flow/challenges/challenges.gd") as GDScript).new()
	game.exo = exo
	add_child(game)
	var overs := [0]
	game.over.connect(func(_w: bool) -> void: overs[0] += 1)
	game.set(&"row", ChallengeList.ROWS[0])
	var tally := Tally.new()
	game.add_child(tally)
	game.set(&"_tally", tally)
	var ch := Fake.new()
	ch.row = ChallengeList.ROWS[0]
	ch.exo = exo
	add_child(ch)
	game.set(&"ch", ch)
	ch.done.connect(game.call.bind(&"_on_done").unbind(0) if false else Callable(game, &"_on_done"))
	game.call(&"_ready_up")
	await ticks(5)
	exo.global_position += Vector3(2, 0, 0)
	await ticks(3)
	check(ch.running, "The clock runs after the first move")
	ch.finish(false)                      # the run ends (lost: nothing is written to the bests)
	await ticks(20)                       # a third of a second later the player presses Tab
	game.panel()
	check(game.get(&"waiting") == true and not ch.running, "Tab right after the end puts the run up again")
	exo.global_position += Vector3(2, 0, 0)
	await ticks(10)
	check(ch.running, "The new run is under way")
	var frames := 0
	while frames < 150 and overs[0] == 0:
		frames += 1
		await get_tree().process_frame
	check(overs[0] == 0, "The end card of the run before does not come up in the middle of the new run")
	DirAccess.remove_absolute(Bests.file)
