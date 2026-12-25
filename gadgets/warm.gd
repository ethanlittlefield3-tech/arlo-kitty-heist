class_name GadgetWarm
extends Node3D
## Everything the gadgets draw, side by side, for the loading cover (core/warm.gd): so that no press
## of a button has to make a model or a shader while somebody plays.


func _init() -> void:
	name = "Gadgets"


func _ready() -> void:
	var x := -3.0
	for made: Callable in [GadgetModels.clamp_end, GadgetModels.puck, GadgetModels.fork]:
		var n: Node3D = made.call()
		add_child(n)
		n.position = Vector3(x, 0, 6)
		x += 1.2
	_place.call_deferred()


## The rest is drawn in the world's own space: it goes where this was put meanwhile.
func _place() -> void:
	var at := global_position
	var cable := Cable.new()
	add_child(cable)
	cable.show_between(at + Vector3(-3, 1, 5), at + Vector3(3, 1.5, 5), 0.3)
	var whole: Array[StringName] = [&"lens", &"streaks", &"rings", &"light"]
	var field := GadgetField.make(self, whole, 6.0)
	field.global_position = at
	field.show_force(1.0, 2.0, 0.1)
	var arcs := GadgetArcs.new()
	add_child(arcs)
	arcs.add(at + Vector3(-2, -1, 5), at + Vector3(2, -1, 5), 1.0)
	arcs.done()
