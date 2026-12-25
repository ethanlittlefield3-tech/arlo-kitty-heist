extends TestCase
## The game writes down every picture that took too long, so a freeze on somebody's machine can be
## looked into afterwards.

func run() -> void:
	Game.args["freezes"] = "30"
	var rec := Freezes.new()
	add_child(rec)
	await ticks(10)
	var before := _text()
	await ticks(1)
	var from := Time.get_ticks_usec()
	OS.delay_msec(70)
	Freezes.took("a long think", from)
	await ticks(4)
	var said := _text().trim_prefix(before)
	print(said.strip_edges())
	check(said.contains("a long think 7"), "a picture that took too long is written down, with the big thing that was in it")
	check(said.contains("scripts") and said.contains("physics") and said.contains("drawing"), "and where its time went")
	before = _text()
	await ticks(30)
	check(_text() == before, "pictures that were quick enough are not")
	rec.queue_free()
	await ticks(2)
	Game.args.erase("freezes")
	from = Time.get_ticks_usec()
	OS.delay_msec(5)
	Freezes.took("nobody listens", from)
	check(not _text().contains("nobody listens"), "without the recorder nothing is kept")

func _text() -> String:
	return FileAccess.get_file_as_string(Freezes.FILE)
