extends Node3D
## Pictures of the display and the menus without the whole game: a yard, a stand-in exo and some
## stand-in robots, or a still picture behind a menu page.
##   bash tests/ui/look.sh /tmp/out hud title pause settings end panel challenges
## --what=hud,title  --out=folder  --back=picture.png  --pad (controller buttons)

class Suit extends "res://core/standins/dummy_exo.gd":
	var s := {hull = 0.74, speed = 12.0, thrust = 2.4, thrust_max = 3, jumps = 1,
		plate = {up = true, charge = 0.62}, driver = {ready = 1.0, charge = 0.35, spikes = 0},
		gadgets = [{id = &"tether", ready = 1.0, left = 3, on = true}, {id = &"puck", ready = 0.55, left = 1, on = false},
			{id = &"resonator", ready = 1.0, left = 2, on = false}, {id = &"magnet", ready = 1.0, left = 0, on = false}]}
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
	for w: String in str(a.get("what", "hud")).split(","):
		await call(StringName("_" + w))
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, w])
		print("LOOK ", w)
		Menu.close()
		Hud.finish()
		for r in Game.robots():
			r.free()
		await _frames(24)
	get_tree().quit()

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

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
	await _frames(50)

func _manual() -> void:
	Menu.title()
	Menu.wall.open(true)
	Menu.go(func() -> MenuPage: return MenuManual.new())
	await _frames(50)

func _challenges() -> void:
	Menu.title()
	Menu.wall.open(true)
	Menu.go(func() -> MenuPage: return MenuChallenges.new())
	await _frames(40)

func _end() -> void:
	Menu.end_card(true, {seconds = 612.0, robots = 14, deaths = 2, ways_all = 30, ways = ["Dropped a building on it",
		"Nailed it: a driven rail spike", "Swung something into it", "Gave its own hits back", "Beat it with its own arm", "Put it in front of the train", "Pulled out its supports"]})
	await _frames(120)

func _medal() -> void:
	Menu.end_card(true, {challenge = &"swing", title = "Swing line", score = "0:58.4", medal = 2, new_best = true, best = "0:58.4", next = "Gold 0:52.0",
		seconds = 58.4, robots = 0, deaths = 1, ways = [], ways_all = 0, lines = [["Top speed", "41 m/s"], ["Rings", "16 of 16"]]})
	await _frames(60)

func _panel() -> void:
	Menu.sandbox()
	await _frames(40)
