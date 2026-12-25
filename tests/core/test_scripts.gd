extends TestCase
## Every script can be read. A game only finds out about a broken one when it needs it.


func run() -> void:
	var bad := PackedStringArray()
	var n := 0
	for path in _all("res://"):
		n += 1
		var s := load(path) as GDScript
		if s == null or not (s.can_instantiate() or s.is_abstract()):
			bad.append(path.trim_prefix("res://"))
	check(n > 200 and bad.is_empty(), "Every script of the game can be read (%d of them)%s" % [n, "" if bad.is_empty() else ", but not " + ", ".join(bad)])


func _all(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	for d in DirAccess.get_directories_at(dir):
		if not d.begins_with(".") and d not in ["tools", "out", "addons"]:
			out.append_array(_all(dir.path_join(d)))
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	return out
