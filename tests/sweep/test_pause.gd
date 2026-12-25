extends TestCase
## While the game is paused the warm-up waits: no lesson passes, no robot comes.

func run() -> void:
	yard(true)
	await ticks(3)
	var story := Story.new()
	story.exo = Game.exo
	story.ways = Ways.new()
	add_child(story.ways)
	story.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(story)
	story.start(&"")
	for i in 90:
		await get_tree().process_frame
	var l := story.get_node_or_null("Lessons") as Lessons
	check(l != null and l.asking == &"jump" and Game.stage == &"warmup", "A second and a half in, the warm-up asks for the first move")
	var played := (Time.get_ticks_msec() - story.began) / 1000.0
	get_tree().paused = true                           # Esc: the pause menu is up
	OS.delay_msec(1500)
	var n := 0
	while n < 60 * 60 and Game.stage == &"warmup":     # at most a minute in the menu
		n += 1
		await get_tree().process_frame
	var bots := Game.robots().size()
	check(Game.stage == &"warmup", "While the game is paused the warm-up waits")
	check(bots == 0, "No robot is put in while the game is paused")
	get_tree().paused = false
	await get_tree().process_frame
	var said: float = story.numbers().seconds
	check(said < played + 1.0, "The time on the end card leaves out the pause (%.1f s played, it says %.1f)" % [played, said])
	story.stop()
	await ticks(2)
	for r in get_tree().get_nodes_in_group(&"robots"):
		r.free()
	story.free()
	await ticks(2)
