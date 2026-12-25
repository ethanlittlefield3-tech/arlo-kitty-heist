extends Node
## Pictures of a scene at the moments asked for, drawn in software. The whole game runs, but only
## those moments are drawn, so it is quick. Use tests/scenes/film.sh.

var _main: Node
var _marks: PackedFloat32Array = []
var _next := 0
var _busy := false
var _which := ""
var _last := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000
	_which = str(Game.args.get("which", "opening"))
	for s in str(Game.args.get("at", "0,1,2,3,4,5,6,7,8,9")).split(",", false):
		_marks.append(float(s))
	RenderingServer.render_loop_enabled = false
	_main = (load("res://flow/main.tscn") as PackedScene).instantiate()
	add_child(_main)

func _scene_time() -> float:
	var s: Variant = _main.get(&"scenes")
	if not s is Scenes:
		return -1.0
	if _which == "title":
		if s._title == null and _main.get(&"mode") != &"title":
			s.title(true)                  # no menu yet, or play has begun: ask for the picture
		return s._title._t if s._title else -1.0
	return s._t if s.now and s.now.name() == _which else -1.0

func _process(_dt: float) -> void:
	if _busy:
		return
	if _next >= _marks.size() or Time.get_ticks_msec() - _last > 60000:
		get_tree().quit()                  # done, or the scene never came
		return
	var t := _scene_time()
	if t >= 0.0 and t >= _marks[_next] - 0.001:
		_busy = true
		_shoot.call_deferred(t)

func _shoot(t: float) -> void:
	var warm := int(Game.args.get("warm", "2")) + (4 if _next == 0 else 0)
	for i in warm:
		RenderingServer.force_draw(false, 1.0 / 30.0)
	var img := get_viewport().get_texture().get_image()
	var path := "%s/%s_%02d.jpg" % [str(Game.args.get("out", "/tmp/film")), _which, _next]
	img.save_jpg(path, 0.9)
	print("film %s %.2f s, draws %d, tris %d" % [path, t,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	_next += 1
	_last = Time.get_ticks_msec()
	_busy = false
