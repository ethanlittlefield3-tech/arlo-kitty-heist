extends Node
## Pictures of a scene at the moments asked for, drawn in software. The whole game runs, but only
## those moments are drawn, so it is quick. Use tests/scenes/film.sh.
## For the Landlord's fall and the ending the scenes before it are skipped and the robot is felled,
## with the exo standing at --place=deck, roof, under, near, street or far.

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
	if _which == "title" and Menu.get_child_count() == 0:
		Menu.add_child(Node.new())         # a menu, or main begins to play at once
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
	if _which in ["landlord_falls", "ending"]:
		_hurry()
	if _next >= _marks.size() or Time.get_ticks_msec() - _last > 60000:
		get_tree().quit()                  # done, or the scene never came
		return
	var t := _scene_time()
	if t >= 0.0 and t >= _marks[_next] - 0.001:
		_busy = true
		_shoot.call_deferred(t)

var _placed := -1

func _hurry() -> void:
	var s: Variant = _main.get(&"scenes")
	if not s is Scenes:
		return
	if s.now:
		if s.now.name() != _which and s._t > s.now.hold + 0.1 and (_which != "ending" or s.now.name() != "landlord_falls" or s._t > 2.4):
			s._skip = true
		return
	var boss: Landlord
	for r in Game.robots():
		if r is Landlord and not r.dead:
			boss = r
	if boss == null or boss.process_mode == Node.PROCESS_MODE_DISABLED:
		return
	_placed += 1
	if _placed == 0:
		var spots := {deck = boss.core.global_transform * Vector3(0.0, 1.2, -5.4), roof = boss.tray.global_transform * Vector3(1.0, 13.0, 1.0),
			under = boss.core.global_transform * Vector3(1.5, -11.2, 1.0), near = boss.core.global_transform * Vector3(6.0, -11.2, -13.0),
			street = boss.core.global_transform * Vector3(4.0, -11.2, -29.0), far = Vector3(-90, 0.3, -90)}
		Game.exo.call(&"put", Transform3D(Basis.IDENTITY, spots[str(Game.args.get("place", "deck"))]))
		var to: Vector3 = boss.heart.global_position - (Game.exo.global_position + Vector3.UP * 2.1)
		Game.exo.eye.yaw = atan2(-to.x, -to.z)
		Game.exo.eye.pitch = clampf(atan2(to.y, Vector2(to.x, to.z).length()), -1.0, 1.0)
	elif _placed == 14:
		boss.die(Hit.make(Hit.PILE, 9999.0, boss.heart.global_position, Vector3.DOWN, Game.exo, Game.exo))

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
