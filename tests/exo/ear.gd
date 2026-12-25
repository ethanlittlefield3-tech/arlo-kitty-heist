extends Node
## Takes the place of Fx in a test and writes down what was called.

class Loop extends RefCounted:
	var cue := &""
	var level := 1.0
	var aim := Vector3.FORWARD
	var on := true
	func stop() -> void:
		on = false

var cues: Array[StringName] = []
var loops: Array[Loop] = []

## How loud this loop is now: -1 when nothing of the kind runs.
func level(cue: StringName) -> float:
	for l in loops:
		if l.on and l.cue == cue:
			return l.level
	return -1.0

func running(cue: StringName) -> int:
	return loops.filter(func(l: Loop) -> bool: return l.on and l.cue == cue).size()

func play(cue: StringName, _at: Vector3, _power := 1.0, _dir := Vector3.UP) -> void:
	cues.append(cue)

func loop(cue: StringName, _on: Node3D, _offset := Vector3.ZERO) -> Loop:
	var l := Loop.new()
	l.cue = cue
	loops.append(l)
	return l

func hit(_at: Vector3, _normal: Vector3, _power := 1.0, _surface: Variant = &"concrete") -> void:
	pass

func thud(_at: Vector3, _kg: float, _speed: float, _surface: Variant = &"concrete") -> void:
	pass

func shake(_amount: float, _at := Vector3.INF) -> void:
	pass

func shake_transform() -> Transform3D:
	return Transform3D.IDENTITY
