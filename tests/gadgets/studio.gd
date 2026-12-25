extends Node3D
## A small place with the city's own light, paving and walls, for close pictures of the gadgets
## (film.sh with --studio): it stands in two seconds, the city needs twenty.

func _ready() -> void:
	Game.arena = self
	add_child(CitySky.new())
	_slab(Vector3(0, -0.5, 0), Vector3(160, 1, 160), &"paving", &"concrete")
	_slab(Vector3(0, 4, -18), Vector3(30, 8, 0.6), &"stone", &"concrete")
	_slab(Vector3(-15.5, 4, -10), Vector3(0.6, 8, 16), &"brick", &"brick")
	for i in 3:
		_slab(Vector3(-8 + 8 * i, 3, -14), Vector3(0.9, 6, 0.9), &"concrete", &"concrete")
	var exo := (load("res://exo/exo.tscn") as PackedScene).instantiate() as Node3D
	exo.position = Vector3(0, 0.05, 6)
	add_child(exo)


func _slab(at: Vector3, size: Vector3, layer: StringName, sounds: StringName) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = Layers.WORLD
	b.collision_mask = 0
	b.set_meta(&"surface", sounds)
	b.position = at
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	b.add_child(c)
	var look := MeshInstance3D.new()
	var m := CityMesher.new()
	m.mat(layer)
	m.box(Vector3.ZERO, size)
	look.mesh = m.mesh()
	b.add_child(look)
	add_child(b)
