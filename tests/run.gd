extends Node
## Runs tests/<area>/test_*.gd one after the other. `-- --only=exo,core/test_hit` picks some.

func _ready() -> void:
	var files: Array[String] = []
	for area in DirAccess.get_directories_at("res://tests"):
		for f in DirAccess.get_files_at("res://tests/" + area):
			if f.begins_with("test_") and f.ends_with(".gd"):
				files.append(area + "/" + f.get_basename())
	files.sort()
	var only := str(Game.args.get("only", ""))
	if only != "":
		var want := only.split(",")
		files = files.filter(func(f: String) -> bool:
			for w in want:
				if f == w or f.begins_with(w + "/"):
					return true
			return false)
	var bad := 0
	var good := 0
	for f in files:
		print("\n== " + f)
		var script := load("res://tests/%s.gd" % f) as GDScript
		if script == null or not script.can_instantiate():
			print("FAIL  %s does not load" % f)
			bad += 1
			continue
		var t: TestCase = script.new()
		add_child(t)
		await t.run()
		good += t.passed
		bad += t.failed
		if t.passed + t.failed == 0:
			print("FAIL  %s checked nothing" % f)
			bad += 1
		Engine.time_scale = 1.0
		t.queue_free()
		Game.arena = null
		await get_tree().physics_frame
		await get_tree().physics_frame
	print("\n%s: %d passed, %d failed" % ["TESTS OK" if bad == 0 else "TESTS FAILED", good, bad])
	get_tree().quit(0 if bad == 0 else 1)
