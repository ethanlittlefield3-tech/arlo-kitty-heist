extends Node3D
## Pictures of the display and the menus without the whole game: a yard, a stand-in exo and some
## stand-in robots, or a still picture behind a menu page.
##   bash tests/ui/look.sh /tmp/out hud title pause settings end panel challenges
## --what=hud,title  --out=folder  --back=picture.png  --pad (controller buttons)
## --set=hud_size:1.4,helmet:false  (settings for these pictures only)
## --crop=1200,700,600,300  (only this part of the title's wall is drawn, and kept: it is slow without a card)

class Suit extends "res://core/standins/dummy_exo.gd":
	var s := {hull = 0.74, speed = 12.0, thrust = 2.4, thrust_max = 3, jumps = 1,
		plate = {up = true, charge = 0.62}, driver = {ready = 1.0, charge = 0.35, spikes = 0},
		gadgets = [{id = &"tether", ready = 1.0, left = 3, on = true}, {id = &"puck", ready = 0.55, left = 1, on = false},
			{id = &"resonator", ready = 1.0, left = 2, on = false}, {id = &"magnet", ready = 1.0, left = 0, on = false},
			{id = &"charges", ready = 0.4, left = 2, most = 3, on = false}]}
	func hud_state() -> Dictionary:
		return s

var suit: Suit
var _back: TextureRect

func _ready() -> void:
	var a: Dictionary = Game.args
	var out := str(a.get("out", "/tmp/ui"))
	DirAccess.make_dir_recursive_absolute(out)
	if a.has("pad"):
		Controls.pad = true
	if a.has("set"):
		Settings.file = "user://settings_look.cfg"
		for pair: String in str(a["set"]).split(","):
			Settings.set_value(StringName(pair.get_slice(":", 0)), str_to_var(pair.get_slice(":", 1)))
	var yard: Node3D = (load("res://core/standins/yard.gd") as GDScript).new()
	yard.set(&"with_exo", false)
	add_child(yard)
	suit = Suit.new()
	yard.add_child(suit)
	suit.cam.fov = 95.0
	suit.cam.make_current()
	Quality.hold = true
	get_viewport().scaling_3d_scale = 0.25           # only the display matters here
	if a.has("back"):
		var l := CanvasLayer.new()
		l.layer = 1
		_back = TextureRect.new()
		_back.texture = ImageTexture.create_from_image(Image.load_from_file(str(a.back)))
		_back.set_anchors_preset(Control.PRESET_FULL_RECT)
		_back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_back.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		l.add_child(_back)
		add_child(l)
	if a.has("crop"):
		var part: Rect2 = str_to_var("Rect2(%s)" % a.crop)
		Menu.wall._wall.draw.disconnect(Menu.wall._draw_wall)
		Menu.wall._wall.draw.connect(func() -> void: Menu.wall._wall.draw_rect(part, Color.WHITE))
	await _frames(48)                    # the engine draws its first pictures whatever `_pass` says
	var pages := str(a.get("what", "hud")).split(",")
	for w: String in pages:
		await call(StringName("_" + w))
		await RenderingServer.frame_post_draw
		var got := get_viewport().get_texture().get_image()
		if a.has("crop"):
			got = got.get_region(Rect2i(str_to_var("Rect2(%s)" % a.crop)))
		got.save_png("%s/%s.png" % [out, w])
		print("LOOK ", w)
		if w == pages[-1]:
			break
		get_viewport().scaling_3d_scale = 0.25
		Menu.close()
		Hud.finish()
		for r in Game.robots():
			r.free()
		await _pass(24)
	get_tree().quit()

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

## The same without drawing any of them, for pages that only have to come to rest: much faster without a card.
func _pass(n: int) -> void:
	RenderingServer.render_loop_enabled = false
	await _frames(n)
	RenderingServer.render_loop_enabled = true
	await _frames(2)

func _robots() -> void:
	var some := [["BULWARK", Vector3(-9, 0, -20), 0.62], ["HORNET", Vector3(13, 9, -34), 1.0], ["PAVER", Vector3(-40, 0, 6), 1.0], ["KITES", Vector3(30, 16, 24), 0.4]]
	for d: Array in some:
		var r := Game.spawn(&"no_such_robot", d[1])
		r.set(&"hud_name", d[0])
		r.set(&"hull", 150.0 * float(d[2]))
		r.set_physics_process(false)
		(r as RigidBody3D).freeze = true

func _hud() -> void:
	Hud.begin(suit, suit.cam)
	_robots()
	await _frames(4)
	Hud.task("Clear the street", Vector3(22, 0, -60))
	Hud.say("Its front can't be hurt. Get behind it.", 9.0)
	Hud.prompt(&"grapple", "Hook a car")
	await _frames(40)

## The real exo in the yard, seen out of its helmet: --yaw=40 --pitch=-5 --hull=0.4 --hit=0.7 --turn=3 (radians a second)
## --speed=0,0,0 (thrown sideways, up, back). Many cheap pictures until everything hangs still, then one that is sharp.
func _cockpit() -> void:
	var a: Dictionary = Game.args
	suit.queue_free()
	var exo: Node3D = (load("res://exo/exo.tscn") as PackedScene).instantiate()
	Game.arena.add_child(exo)
	exo.set(&"input_on", false)
	await _frames(3)
	var eye: Object = exo.get(&"eye")
	eye.set(&"yaw", deg_to_rad(float(a.get("yaw", 0.0))))
	eye.set(&"pitch", deg_to_rad(float(a.get("pitch", 0.0))))
	Hud.begin(exo, exo.get(&"cam"))
	if a.has("robots"):
		_robots()
	if a.has("wake"):
		Hud.wake(1.2)
		await _frames(int(a.wake))
	else:
		await _frames(50)
		if a.has("task"):
			Hud.task("Clear the street", Vector3(22, 0, -60))
			Hud.say("Its front can't be hurt. Get behind it.", 9.0)
			Hud.prompt(&"grapple", "Hook a car")
		exo.set(&"hull", 100.0 * float(a.get("hull", 1.0)))
		if a.has("hit"):
			Hud.hurt(exo.global_position + exo.global_basis * Vector3(7, 0, -4), float(a.hit))
			Hud.hurt(exo.global_position + exo.global_basis * Vector3(-7, 0, -1), float(a.hit) * 0.7)
		if a.has("dust"):
			Hud.dust(float(a.dust))
		if a.has("speed"):
			exo.call(&"kick", str_to_var("Vector3(%s)" % a.speed))
		for i in 10:
			eye.set(&"yaw", float(eye.get(&"yaw")) + float(a.get("turn", 0.0)) / 60.0)
			await _frames(1)
	get_viewport().scaling_3d_scale = 1.0
	await _frames(2)

func _shout() -> void:
	Hud.begin(suit, suit.cam)
	await _frames(10)
	Hud.shout("Dropped a building on it", "7 of 30", 1.0)
	for f: int in [2, 5, 40, 26, 14, 14]:
		await _frames(f)
		_seen += 1
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/shout_%d.jpg" % [str(Game.args.get("out", "/tmp/ui")), _seen], 0.9)

var _seen := 0

func _hurt() -> void:
	Hud.begin(suit, suit.cam)
	_robots()
	Hud.task("Bring down the Landlord")
	Hud.boss(Game.robots()[0])
	await _frames(70)
	suit.s.hull = 0.26
	Hud.hurt(suit.global_position + Vector3(9, 0, 3), 0.9)
	Hud.hurt(suit.global_position + Vector3(-9, 0, -6), 0.4)
	await _frames(9)

func _title() -> void:
	Menu.title()
	Menu.wall.open(true)                 # the letters are out already
	await _frames(20)

## The title from its first moment: a strip of pictures, --at=2,20,30 (frames). --cut begins with the saw,
## --play=80 picks the first line in that frame, --go=80 opens the settings.
func _film() -> void:
	var a: Dictionary = Game.args
	if a.has("cut"):
		Menu.loading()
		Menu.progress(1.0)
	else:
		Menu.title()
	var last := 0
	var at := str(a.get("at", "6,24,27,31,40,60,80")).split(",")
	for f in range(1, int(at[-1]) + 1):
		await get_tree().process_frame
		if f == int(str(a.get("open", "-1"))):
			Menu.title()
		if f == int(str(a.get("play", "-1"))):
			Menu.play(&"free")
		if f == int(str(a.get("go", "-1"))):
			Menu.go(func() -> MenuPage: return MenuSettings.new())
		if f == int(str(a.get("down", "-1"))):
			Menu.again()
		if str(f) in at:
			last = f
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s/film_%03d.jpg" % [str(a.get("out", "/tmp/ui")), last], 0.9)

func _pause() -> void:
	Menu.pause()
	await _frames(40)

func _settings() -> void:
	Menu.title()
	Menu.wall.open(true)
	Menu.go(func() -> MenuPage: return MenuSettings.new(int(Game.args.get("group", "-1"))))
	await _pass(80)

func _manual() -> void:
	Menu.title()
	Menu.wall.open(true)
	Menu.go(func() -> MenuPage: return MenuManual.new())
	await _pass(80)

## --best=58.4 seconds on the swing line
func _challenges() -> void:
	Bests.file = "user://challenges_look.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Bests.file))
	if Game.args.has("best"):
		Bests.keep(ChallengeList.find(&"swing"), float(Game.args.best))
	Menu.title()
	Menu.wall.open(true)
	Menu.go(func() -> MenuPage: return MenuChallenges.new())
	await _pass(80)

## --count=9 ways, --new=3 of them never done before, --after=60 frames.
func _end() -> void:
	var a: Dictionary = Game.args
	WaysBook.file = "user://ways_look.txt"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(WaysBook.file))
	var ids: Array = [&"building", &"spike", &"swing", &"rebound", &"arm", &"train", &"supports", &"jab", &"car"]
	ids += Ways.WAYS.keys().filter(func(w: StringName) -> bool: return not w in ids)
	ids = ids.slice(0, int(a.get("count", "7")))
	for w: StringName in ids:
		WaysBook.add(w)
	WaysBook.begin()
	for i in int(a.get("new", "2")):
		WaysBook.fresh[ids[(i * 3 + 2) % ids.size()]] = true
	Menu.end_card(true, {seconds = 612.0, robots = 14, deaths = 2, ways_all = Ways.WAYS.size(), ways = ids.map(func(w: StringName) -> String: return Ways.WAYS[w])})
	await _pass(int(a.get("after", "150")))

## From the end card back up the wall for another round: a strip of pictures, --at=3,7,11,18,26 (frames).
func _up() -> void:
	await _end()
	Menu.again()
	var was := 0
	for f: String in str(Game.args.get("at", "3,7,11,18,26")).split(","):
		RenderingServer.render_loop_enabled = false
		await _frames(int(f) - was - 1)
		RenderingServer.render_loop_enabled = true
		await _frames(1)
		was = int(f)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/up_%02d.jpg" % [str(Game.args.get("out", "/tmp/ui")), was], 0.9)

## --grade=0 to 3
func _medal() -> void:
	var grade := int(Game.args.get("grade", "2"))
	Menu.end_card(true, {challenge = &"swing", title = "Swing line", score = "0:58.4", medal = grade, new_best = grade > 1, best = "0:55.1",
		next = ["Bronze 2:05.0", "Silver 1:10.0", "Gold 0:52.0", ""][grade],
		seconds = 58.4, robots = 0, deaths = 1, ways = [], ways_all = 0, lines = [["Top speed", "41 m/s"], ["Rings", "16 of 16"]]})
	await _pass(int(Game.args.get("after", "90")))

## --paused: over the game instead of on the wall
func _ways() -> void:
	WaysBook.file = "user://ways_look.txt"
	for w: StringName in [&"jab", &"spike", &"swing", &"rebound", &"arm", &"train", &"supports", &"building", &"wheel", &"fire"]:
		WaysBook.add(w)
	if Game.args.has("paused"):
		Menu.pause()
	else:
		Menu.title()
		Menu.wall.open(true)
	Menu.go(func() -> MenuPage: return MenuWays.new())
	await _pass(80)

func _panel() -> void:
	Menu.sandbox()
	await _frames(40)
