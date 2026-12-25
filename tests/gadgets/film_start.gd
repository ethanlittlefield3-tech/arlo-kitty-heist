extends Node
## Starts the real game with film.gd in it (see there).

func _ready() -> void:
	var run: PlayRun = (load("res://tests/gadgets/film.gd") as GDScript).new()
	run.name = "PlayRun"
	run.title = "film"
	get_tree().root.add_child.call_deferred(run)
	Game.next_mode = run.mode()
	get_tree().change_scene_to_file.call_deferred(run.scene())
