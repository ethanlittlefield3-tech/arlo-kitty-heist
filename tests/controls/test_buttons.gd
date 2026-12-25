extends TestCase
## The buttons themselves: few, the same moves on both devices, and no two moves on one button.

const PLAY: Array[StringName] = [&"jump", &"thrust", &"grapple", &"pile", &"guard", &"tether", &"puck", &"resonator"]
const OLD: Array[StringName] = [&"plate", &"palm"]                        # other names of guard
const EXTRA: Array[StringName] = [&"reel_in", &"reel_out", &"cut", &"stats"]    # nobody needs them

func run() -> void:
	check(PLAY.size() <= 8, "eight buttons play the whole game")
	var had := Controls.pad
	for on_pad: bool in [false, true]:
		Controls.pad = on_pad
		var dev := "controller" if on_pad else "keyboard and mouse"
		var bad: Array[String] = []
		for a in PLAY + ([&"sandbox", &"menu"] as Array[StringName]):
			if Controls.key(a) == "?" or KeyIcon.width(a, 48.0) < 20.0:
				bad.append(a)
		check(bad.is_empty(), "every move has a button and an icon on %s %s" % [dev, bad])
	Controls.pad = had
	var seen := {}
	var twice: Array[String] = []
	for name: String in Controls.ACTIONS:
		if StringName(name) in OLD:
			continue
		var a: Dictionary = Controls.ACTIONS[name]
		var all: Array[String] = []
		for k in a.get("keys", []): all.append("key %d" % k)
		for b in a.get("mouse", []): all.append("mouse %d" % b)
		for b in a.get("pad", []): all.append("pad %d" % b)
		if a.has("axis"): all.append("axis %d %d" % [a.axis[0], signi(int(a.axis[1]))])
		for b in all:
			if seen.has(b):
				twice.append("%s: %s and %s" % [b, seen[b], name])
			seen[b] = name
	check(twice.is_empty(), "no button does two things %s" % [twice])
	var needs: Array[String] = []
	for name: String in Controls.ACTIONS:
		var words := str(Controls.ACTIONS[name].name).split(" ")
		if words.size() > 3:
			needs.append(name)
	check(needs.is_empty(), "every button's name is three words at most %s" % [needs])
	for a in EXTRA:
		check(not a in PLAY, "%s is an extra that no move needs" % a)
