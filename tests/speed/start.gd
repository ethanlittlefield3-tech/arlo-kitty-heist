extends Node
## How long the game takes from the first script line to the title, and how long the loading picture
## stands still on the way.
##
##   godot --headless --path . res://tests/speed/start.tscn            without a graphics card
##   godot --path . res://tests/speed/start.tscn -- --over=20          every stop from 20 ms on
##
## START ends with the sum: seconds until the title, the longest stop, and how many there were.

var _over := 40.0
var _last := 0
var _from := 0
var _longest := 0.0
var _stops := 0
var _stood := 0.0
var _pictures := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_over = float(Game.args.get("over", "40"))
	_move.call_deferred()

## Under the root, so that it stays while the scenes change.
func _move() -> void:
	get_parent().remove_child(self)
	(Engine.get_main_loop() as SceneTree).root.add_child(self)
	print("START %5.2f s  the scripts that are always there are loaded" % (Time.get_ticks_msec() / 1000.0))
	_from = Time.get_ticks_usec()
	_last = _from
	RenderingServer.frame_post_draw.connect(_picture)
	if Game.headless:                    # nothing is drawn by itself then
		get_tree().process_frame.connect(_picture)
	get_tree().change_scene_to_file("res://flow/main.tscn")
	get_tree().create_timer(float(Game.args.get("most", "30")), true, false, true).timeout.connect(_end.bind("not even now"))

func _picture() -> void:
	var now := Time.get_ticks_usec()
	var ms := (now - _last) / 1000.0
	_last = now
	_pictures += 1
	if ms > _over:
		_stops += 1
		_stood += ms
		_longest = maxf(_longest, ms)
		print("START %5.2f s  the picture stood still for %4.0f ms (%d nodes, %d resources)" % [
			now / 1e6, ms, Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)])
	var main := get_tree().current_scene
	if main and main.get(&"mode") == &"title" and Menu.is_connected(&"start", Callable(main, &"_on_start")):
		_end("the title is up")

func _end(what: String) -> void:
	RenderingServer.frame_post_draw.disconnect(_picture)
	if get_tree().process_frame.is_connected(_picture):
		get_tree().process_frame.disconnect(_picture)
	print("START %5.2f s  %s. %d pictures, %d stops over %d ms, together %.0f ms, the longest %.0f ms" % [
		Time.get_ticks_usec() / 1e6, what, _pictures, _stops, _over, _stood, _longest])
	get_tree().quit()
