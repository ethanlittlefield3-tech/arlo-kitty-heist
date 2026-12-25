extends TestCase

func run() -> void:
	var s: Node = (load("res://ui/settings.gd") as GDScript).new()
	var kept: String = s.file
	s.file = "user://settings_test.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(s.file))
	s.read()
	var told: Array[StringName] = []
	s.changed.connect(func(n: StringName, _v: Variant) -> void: told.append(n))
	check(is_equal_approx(s.get_value(&"fov"), 95.0), "A setting nobody touched has the value the game came with")
	s.set_value(&"fov", 110.0)
	check(told == [&"fov"], "A changed setting is told to whoever listens")
	s.set_value(&"fov", 110.0)
	check(told.size() == 1, "The same value again is no change")
	s.set_value(&"fov", 400.0)
	check(is_equal_approx(s.get_value(&"fov"), 120.0), "No setting goes past its range")
	s.set_value(&"quality", 1.0)
	check(s.get_value(&"quality") is int, "A setting keeps its kind")
	s.set_value(&"volume_all", "loud")
	check(is_equal_approx(s.get_value(&"volume_all"), 0.8), "A value of the wrong kind falls back to the default")
	s.set_value(&"volume_all", NAN)
	check(is_equal_approx(s.get_value(&"volume_all"), 0.8), "Nor does a number that is none get in")
	s.write()
	var again: Node = (load("res://ui/settings.gd") as GDScript).new()
	again.read()
	check(is_equal_approx(again.get_value(&"fov"), 120.0) and again.get_value(&"quality") == 1, "What was chosen is there the next time")
	var f := FileAccess.open(s.file, FileAccess.WRITE)
	f.store_string("[settings]\nfov=\"wide\"\nmouse_speed=99\nnothing=3\n{{{")
	f.close()
	again.read()
	check(is_equal_approx(again.get_value(&"fov"), 95.0), "A broken file leaves the game with its defaults")
	s.reset()
	check(is_equal_approx(s.get_value(&"fov"), 95.0) and s.get_value(&"quality") == 3, "Reset puts everything back")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(s.file))
	s.file = kept
	s.free()
	again.free()
