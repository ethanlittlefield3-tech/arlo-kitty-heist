extends Node
## Stand-in for the Fx autoload: no pictures yet, but every call is heard. The real one comes from the effects thread.

class Loop extends RefCounted:
	var level := 1.0:
		set(v):
			level = v
			if sound:
				sound.set(&"level", v)
	var aim := Vector3.FORWARD
	var sound: RefCounted
	func stop() -> void:
		if sound:
			sound.call(&"stop")

func play(cue: StringName, at: Vector3, power := 1.0, _dir := Vector3.UP) -> void:
	Sfx.cue(cue, at, power)

func hit(at: Vector3, _normal: Vector3, power := 1.0, surface: Variant = &"concrete") -> void:
	Sfx.strike(at, power, surface)

func thud(at: Vector3, kg: float, speed: float, surface: Variant = &"concrete") -> void:
	Sfx.thud(at, kg, speed, surface)

func loop(cue: StringName, on: Node3D, offset := Vector3.ZERO) -> Loop:
	var l := Loop.new()
	l.sound = Sfx.loop(cue, on, offset)
	return l

func shake(_amount: float, _at := Vector3.INF) -> void:
	pass

func shake_transform() -> Transform3D:
	return Transform3D.IDENTITY
