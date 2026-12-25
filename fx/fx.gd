extends Node
## Stand-in for the Fx autoload: same calls, does nothing. The real one comes from the effects thread.

class Loop extends RefCounted:
	var level := 1.0
	var aim := Vector3.FORWARD
	func stop() -> void:
		pass

func play(_cue: StringName, _at: Vector3, _power := 1.0, _dir := Vector3.UP) -> void:
	pass

func hit(_at: Vector3, _normal: Vector3, _power := 1.0, _surface: Variant = &"concrete") -> void:
	pass

func thud(_at: Vector3, _kg: float, _speed: float, _surface: Variant = &"concrete") -> void:
	pass

func loop(_cue: StringName, _on: Node3D, _offset := Vector3.ZERO) -> Loop:
	return Loop.new()

func shake(_amount: float, _at := Vector3.INF) -> void:
	pass

func shake_transform() -> Transform3D:
	return Transform3D.IDENTITY
