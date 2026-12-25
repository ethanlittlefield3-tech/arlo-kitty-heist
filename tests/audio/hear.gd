extends Node
## Plays one moment of the game by itself so that its sound can be recorded: see hear.sh.
## The moments are in moments.gd. Words after `--`: --moment=<name>, --music (leave the music on).

func _enter_tree() -> void:
	Game.headless = true                 # nothing is drawn: no covers, no warm-up, no waiting for pictures
	var w := get_tree().root             # the recorder keeps a picture of every frame: a tiny one
	w.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	w.size = Vector2i(64, 36)

func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	var run := (load("res://tests/audio/moments.gd") as GDScript).new() as PlayRun
	run.name = "PlayRun"
	run.title = "hear"
	get_tree().root.add_child.call_deferred(run)
	Game.next_mode = run.mode()
	get_tree().change_scene_to_file.call_deferred(run.scene())
