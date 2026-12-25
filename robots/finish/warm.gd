class_name RipWarm
extends Node3D
## Everything that tearing and finishing draw, side by side, for the loading picture
## (core/warm.gd), so that no shader is made in the middle of a fight.


func _init() -> void:
	name = "Finish"


func _ready() -> void:
	var core := HeartCore.new()
	core.freeze = true
	core.position = Vector3(-1.5, 0, 8)
	add_child(core)
	var glass := LandlordLook.new().of(&"heart")[0] as Object
	var skin := MeshInstance3D.new()
	if glass is Mesh:
		skin.mesh = glass
	else:
		skin = glass
	add_child(skin)
	BrokenBall.open(skin, Vector3(0, 1.4, 0), 1.05, Vector3.FORWARD)
	_place.call_deferred()


## Cables are drawn in the world's own space: they go where this was put meanwhile.
func _place() -> void:
	var at := global_position
	var cords := RipCords.new()
	add_child(cords)
	cords.add(func() -> Vector3: return at + Vector3(1, 1, 8), func() -> Vector3: return at + Vector3(2.5, 1, 8), 0.04, 1.8, Vector3.DOWN)
	cords.add(func() -> Vector3: return at + Vector3(1, 2, 8), func() -> Vector3: return at + Vector3(2.5, 2, 8), 0.04, 1.8, Vector3.DOWN)
	cords.snap()
	cords._process(0.05)
