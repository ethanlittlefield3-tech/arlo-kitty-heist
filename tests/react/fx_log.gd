extends "res://fx/fx.gd"
## The effects, with a list of what was asked for: the matrix reads from it whether anything was
## seen or heard at all.

static var cues := {}


func play(cue: StringName, at: Vector3, power := 1.0, dir := Vector3.UP) -> void:
	cues[cue] = int(cues.get(cue, 0)) + 1
	super(cue, at, power, dir)


## A blow heard on what it met: steel rings, concrete thuds.
func hit(at: Vector3, normal: Vector3, power := 1.0, on: Variant = &"concrete") -> void:
	cues[&"hit"] = int(cues.get(&"hit", 0)) + 1
	super(at, normal, power, on)
