extends Node
## The real game, walked through like a player would, with a picture at every stop.
##   tests/ui/real.tscn -- --out=folder --walk=title,free,pause,settings,go_on,panel,end --scale=0.25

var _out := "/tmp/ui"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_out = str(Game.args.get("out", _out))
	DirAccess.make_dir_recursive_absolute(_out)
	var game := (load("res://flow/main.tscn") as PackedScene).instantiate()
	get_tree().root.add_child.call_deferred(game)
	await _frames(3)
	get_tree().current_scene = game
	while get_tree().current_scene == null or not Menu.is_open():
		await get_tree().process_frame
	var n := 0
	for w: String in str(Game.args.get("walk", "title,free,pause")).split(","):
		await call(StringName("_" + w))
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%d_%s.png" % [_out, n, w])
		print("REAL ", n, " ", w)
		n += 1
	get_tree().quit()

## Waits without drawing: in software a picture of the whole block takes half a second.
func _frames(n: int) -> void:
	RenderingServer.render_loop_enabled = n < 3
	for i in n:
		if i == n - 2:
			RenderingServer.render_loop_enabled = true
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = true

func _press(action: StringName) -> void:
	for down: bool in [true, false]:
		var e := InputEventAction.new()
		e.action = action
		e.pressed = down
		Input.parse_input_event(e)
		await _frames(3)

func _title() -> void:
	await _frames(12)
	Menu.wall.open(true)
	await _frames(12)

## A strip of pictures of the moment the wall breaks and the game begins: --mode=story --from=110 --every=20 (frames)
func _through() -> void:
	Menu.play(StringName(str(Game.args.get("mode", "free"))))
	await _frames(int(str(Game.args.get("from", "0"))))
	for i in 8:
		await _frames(int(str(Game.args.get("every", "5"))))
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/through_%d.jpg" % [_out, i], 0.9)

## From the pause menu to a whole new block: the wall comes down, and breaks again.
func _over() -> void:
	Menu.again()
	for i in 10:
		await _frames(4)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/over_%d.jpg" % [_out, i], 0.9)

func _free() -> void:
	Menu.play(&"free")
	await _frames(30)
	Game.spawn(&"bulwark", Story.spot("ground"))
	Game.spawn(&"hornet", Story.spot("air"))
	await _frames(45)

## Free play straight away, looking about: --yaw=90 --hull=0.4. The last picture is a sharp one.
func _inside() -> void:
	Menu.play(&"free")
	await _frames(12)
	Menu.wall.visible = false
	var exo: Node3D = Game.exo
	var eye: Object = exo.get(&"eye")
	eye.set(&"yaw", deg_to_rad(float(Game.args.get("yaw", rad_to_deg(float(eye.get(&"yaw")))))))
	exo.set(&"hull", 100.0 * float(Game.args.get("hull", 1.0)))
	await _frames(16)
	get_viewport().scaling_3d_scale = 1.0
	await _frames(2)

func _story() -> void:
	Menu.play(&"story")
	await _frames(150)

## From the first fight straight to the ending, the card after it, and back up the wall for another round.
func _ending() -> void:
	Game.args["from"] = "fight1"
	Menu.play(&"story")
	await _frames(24)
	var game := get_tree().current_scene
	for id: StringName in [&"building", &"spike", &"car", &"train", &"swing", &"finish", &"arm"]:
		game.ways.add(id)
	game.game.over.emit(true)
	var n := 0
	while not Menu.wall.coming() and n < 1500:
		await _frames(5)
		n += 5
	print("REAL the ending took ", n, " frames")
	for step: int in [2, 5, 24, 60, 90]:
		await _frames(step)
		await _keep("ending")
	Menu.again()
	for step: int in [4, 4, 5, 20]:
		await _frames(step)
		await _keep("ending")

var _kept := 0

func _keep(name_: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s_%02d.jpg" % [_out, name_, _kept], 0.9)
	_kept += 1

func _pause() -> void:
	await _press(&"menu")
	await _frames(20)

func _settings() -> void:
	Menu.go(func() -> MenuPage: return MenuSettings.new())
	await _frames(20)

func _go_on() -> void:
	Menu.go_on()
	await _frames(20)

func _panel() -> void:
	await _press(&"sandbox")
	await _frames(20)

## Says where the camera is and what it could see.
func _where() -> void:
	var c := get_viewport().get_camera_3d()
	print("REAL camera ", c.get_path(), " at ", c.global_position, " looks ", -c.global_basis.z, " far ", c.far, " mask ", c.cull_mask, " env ", c.environment)
	var we := get_tree().root.find_children("*", "WorldEnvironment", true, false)
	print("REAL environments ", we, " ", we.map(func(w: WorldEnvironment) -> Variant: return w.environment))
	print("REAL city ", Game.city, " ", Game.city.is_visible_in_tree() if Game.city is Node3D else "", " paused ", get_tree().paused)
