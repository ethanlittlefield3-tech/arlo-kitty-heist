extends Node
## Starts a play-test: the real game (flow/main.tscn) with a `PlayRun` watching and playing it.
##   tests/play/play.sh walk fights story        (several at once, then one summary)
## Words after `--`: --do=<run> (tests/play/runs/<run>.gd), --seed=1, --secs=60, --part=1/4,
## --out=<folder>, and what the run itself knows.

func _ready() -> void:
	var what := str(Game.args.get("do", "soak"))
	var script := load("res://tests/play/runs/%s.gd" % what) as GDScript
	if script == null or not script.can_instantiate():
		print("FAIL  no such run: ", what)
		get_tree().quit(2)
		return
	var run: PlayRun = script.new()
	run.name = "PlayRun"
	run.title = what
	get_tree().root.add_child.call_deferred(run)
	Game.next_mode = run.mode()
	get_tree().change_scene_to_file.call_deferred(run.scene())
