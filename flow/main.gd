extends Node3D
## The whole game: puts the city and the exo together and runs the story (flow/). Whatever is
## not merged yet is a stand-in, so this scene always starts.

const CITY := "res://city/city.tscn"
const EXO := "res://exo/exo.tscn"

func _ready() -> void:
	Game.arena = self
	var from := Transform3D(Basis.IDENTITY, Vector3(0, 0.1, 40))
	if ResourceLoader.exists(CITY):
		add_child((load(CITY) as PackedScene).instantiate())
		if is_instance_valid(Game.city) and Game.city.has_method(&"spawn_point"):
			from = Game.city.call(&"spawn_point", &"start")
	else:
		var yard: Node3D = (load("res://core/standins/yard.gd") as GDScript).new()
		yard.set(&"with_exo", not ResourceLoader.exists(EXO))
		add_child(yard)
	if ResourceLoader.exists(EXO):
		var exo: Node3D = (load(EXO) as PackedScene).instantiate()
		exo.transform = from
		add_child(exo)
