extends Node
## Stand-in for the Sfx autoload: same calls, does nothing.

var heat := 0.0
var inside := 0.0

func play(_sound: StringName, _at: Variant = null, _db := 0.0, _pitch := 1.0) -> void:
	pass

func ui(_sound: StringName) -> void:
	pass

func music(_mood: StringName) -> void:
	pass
