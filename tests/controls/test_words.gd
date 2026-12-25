extends TestCase
## Few words, everywhere. Reads the game's own files, so a long sentence is found the day it is written.

const WHERE: Array[String] = ["res://flow", "res://ui", "res://exo", "res://motion", "res://gadgets", "res://robots", "res://city", "res://destruction", "res://core"]
const OLD: Array[StringName] = [&"plate", &"palm"]

func run() -> void:
	for kind: StringName in Tips.ROBOTS:
		var tip: String = Tips.ROBOTS[kind][1]
		check(_count(tip) <= 8 and not tip.contains("\n"), "%s: its tip is one line of 8 words at most (%d)" % [Tips.ROBOTS[kind][0], _count(tip)])
	for row: Array in Controls.MANUAL:
		check(Controls.ACTIONS.has(String(row[0])) and _count(row[1]) <= 4, "The manual explains %s in 4 words at most" % row[0])
	check(Controls.MANUAL.size() == 8, "The whole manual is eight lines")
	# Hud.prompt(&"pile", "Throw it"), _learn(&"pile", "Throw it", and the lessons' _ask(&"throw", &"pile", "Throw it".
	var ask := RegEx.create_from_string("(?:Hud\\.prompt\\(|_learn\\(|_ask\\(\\s*&\"\\w+\",)\\s*&?\"(\\w+)\",\\s*\"([^\"]*)\"")
	var seen := 0
	var long: Array[String] = []
	var old: Array[String] = []
	var strange: Array[String] = []
	for path in _files():
		for m in ask.search_all(FileAccess.get_file_as_string(path)):
			seen += 1
			var here := "%s: %s \"%s\"" % [path.trim_prefix("res://"), m.get_string(1), m.get_string(2)]
			if _count(m.get_string(2)) > 6:
				long.append(here)
			if StringName(m.get_string(1)) in OLD:
				old.append(here)
			if not Controls.ACTIONS.has(m.get_string(1)):
				strange.append(here)
	check(seen >= 20, "The prompts of the warm-up and of the lessons were found (%d)" % seen)
	check(long.is_empty(), "A prompt is 6 words at most %s" % "\n".join(long))
	check(old.is_empty(), "A prompt for the left hand names the guard button %s" % "\n".join(old))
	check(strange.is_empty(), "A prompt names a button that exists %s" % "\n".join(strange))

	check(KeyIcon.for_words(&"pile", "Ram the wall") == KeyIcon.LET_GO and KeyIcon.for_words(&"guard", "Let go: give it back") == KeyIcon.LET_GO,
		"The icon of a ram plays a button that is held and let go")
	check(KeyIcon.for_words(&"grapple", "Hook the car") == KeyIcon.HOLD and KeyIcon.for_words(&"guard", "Catch the barrel") == KeyIcon.HOLD,
		"The icon of the hook and of the guard is held")
	check(KeyIcon.for_words(&"pile", "Throw it") == KeyIcon.TAP and KeyIcon.for_words(&"jump", "Jump, twice") == KeyIcon.TAP, "The icon of a throw and of a jump is tapped")

func _count(text: String) -> int:
	var n := 0
	for w in text.split(" ", false):
		if w.length() > 1 or w.to_lower() in ["a", "i"]:
			n += 1
	return n

func _files() -> Array[String]:
	var out: Array[String] = []
	var todo := WHERE.duplicate()
	while not todo.is_empty():
		var d: String = todo.pop_back()
		if not DirAccess.dir_exists_absolute(d):
			continue
		for f in DirAccess.get_files_at(d):
			if f.ends_with(".gd"):
				out.append(d.path_join(f))
		for sub in DirAccess.get_directories_at(d):
			todo.append(d.path_join(sub))
	return out
