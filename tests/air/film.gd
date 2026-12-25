extends PlayRun
## Robots in the real city, as the player sees them: a sheet of pictures for each take, drawn in
## software. The first picture takes over a minute and every other one a second, so ask for many:
##   bash tests/air/film.sh /tmp/a "hornet act=1 every=10 count=12" "kites do=stun view=bare fov=30"
## makes /tmp/a_1.jpg and /tmp/a_2.jpg. What a take can say:
##   act=1       it begins one of its own things at time 0 (Hornet.Do, Kites.Doing, ...)
##   do=open     something happens to it at time 0: open, stun, lose:PodFL, die, hit:Body:40
##   from= every= (in ticks) count= cols=
##   far=14 up=8 where it starts, seen from the player; spot=start where he stands
##   view=eye    through his eyes, helmet and hands; `bare` the same without them;
##               `side` from outside, cam=x,y,z from its middle
##   fov=30      looks closer (bare and side)
##   play=2      seconds before time 0
## For all of them: --size=960x540, --light (with the light volume, a minute more).

var exo: Exo
var foe: Robot
var eye_on := Vector3.ZERO
var own: Camera3D
var view := "eye"
var beside := Vector3(-7, 1.5, -5)
var _mid := Vector3.ZERO
var _hidden := {}


func _ready() -> void:
	title = "film"
	if get_tree().current_scene == self:
		# It has to outlive the scene it was started from, and the game must not draw while it loads.
		var me := duplicate() as Node
		me.name = "Film"
		get_tree().root.add_child.call_deferred(me)
		Game.next_mode = mode()
		Game.headless = true
		get_tree().change_scene_to_file.call_deferred(scene())
		return
	draw(false)
	super()


func play() -> void:
	print("stands after %.0f s" % (Time.get_ticks_msec() * 0.001))
	Game.headless = false
	exo = Game.exo
	exo.no_harm = true
	exo.brain = _look
	var n := 0
	for words in str(Game.args.get("takes", "hornet")).split("|", false):
		var a := {"kind": words.get_slice(";", 0)}
		for w in words.split(";", false).slice(1):
			a[w.get_slice("=", 0)] = w.substr(w.find("=") + 1)
		n += 1
		var out := "%s_%d.jpg" % [Game.args.get("sheet", "/tmp/film"), n]
		_sheet(await _take(a), int(a.get("cols", "4")), out)
		print("saved %s after %.0f s" % [out, Time.get_ticks_msec() * 0.001])


func _take(a: Dictionary) -> Array[Image]:
	for r in Game.robots():
		r.queue_free()
	view = str(a.get("view", "eye"))
	_frame(view == "eye", float(a.get("fov", "60")))
	exo.respawn(Game.city.call(&"spawn_point", StringName(str(a.get("spot", "start")))))
	await ticks(10)
	var at := exo.global_position + exo.facing() * float(a.get("far", "14")) + Vector3.UP * float(a.get("up", "8"))
	foe = Game.spawn(StringName(a.kind), at)
	eye_on = at
	beside = _place(a.get("cam", "-7,1.5,-5"))
	_mid = foe.center()
	await wait(float(a.get("play", "2")))
	_begin(a)
	await ticks(int(a.get("from", "0")))
	var shots: Array[Image] = []
	for i in int(a.get("count", "12")):
		shots.append(await picture())
		await ticks(int(a.get("every", "10")))
	return shots


## The player's own view, or a camera of its own without helmet, hands and words.
func _frame(his: bool, fov: float) -> void:
	if own == null and not his:
		own = Camera3D.new()
		own.far = 900.0
		own.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		get_tree().current_scene.add_child(own)
	if his:
		exo.cam.make_current()
	else:
		own.fov = fov
		own.make_current()
	exo.arms.visible = his
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if his and _hidden.has(c) or not his and (c as CanvasLayer).visible:
			(c as CanvasLayer).visible = his
			if not his:
				_hidden[c] = true


func _begin(a: Dictionary) -> void:
	if a.has("act"):
		for how: StringName in [&"attack", &"go", &"_begin"]:
			if foe.has_method(how):
				foe.call(how, int(str(a.act)))
				break
	for what in str(a.get("do", "")).split(",", false):
		var w := what.split(":")
		match w[0]:
			"open": foe.open_up(2.4, &"trip")
			"stun": foe.stun(2.4)
			"lose": foe.part(StringName(w[1])).break_off(Vector3.UP * 60.0)
			"die": _hit(foe.core, 9999.0)
			"hit": _hit(foe.part(StringName(w[1])), float(w[2]))


func _hit(p: RobotPart, points: float) -> void:
	var at := p.global_transform * p.center_of_mass
	var way := (at - exo.eye.eye_now()).normalized()
	p.take_hit(Hit.make(Hit.PILE, points, at - way * 0.5, way, exo, exo, points * 120.0))


## He only keeps looking at it.
func _look(i: ExoInput, _dt: float) -> void:
	i.clear()
	if is_instance_valid(foe) and is_instance_valid(foe.core):
		eye_on = eye_on.lerp(foe.center(), 0.2)
	var to := eye_on - exo.eye.eye_now()
	exo.eye.yaw = atan2(-to.x, -to.z)
	exo.eye.pitch = clampf(atan2(to.y, Vector2(to.x, to.z).length()), -1.4, 1.4)


func _process(_dt: float) -> void:
	if own == null or not is_instance_valid(foe):
		return
	if is_instance_valid(foe.core):
		_mid = _mid.lerp(foe.center(), 0.3)
	var from := _mid + beside if view == "side" else exo.eye.eye_now()
	own.look_at_from_position(from, _mid)


func picture() -> Image:
	draw(true)
	for i in 2:
		await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	draw(false)
	return im


func _sheet(shots: Array[Image], cols: int, out: String) -> void:
	var w := shots[0].get_width()
	var h := shots[0].get_height()
	var sheet := Image.create(w * cols, h * ceili(shots.size() / float(cols)), false, shots[0].get_format())
	for i in shots.size():
		sheet.blit_rect(shots[i], Rect2i(0, 0, w, h), Vector2i(w * (i % cols), h * (i / cols)))
	sheet.convert(Image.FORMAT_RGB8)
	sheet.save_jpg(out, 0.9)


static func _place(from: Variant) -> Vector3:
	var c := str(from).split_floats(",")
	return Vector3(c[0], c[1], c[2])
