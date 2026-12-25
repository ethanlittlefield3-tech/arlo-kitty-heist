extends Node3D
## The whole game: builds the city, shows the title, runs the story or free play, pause, death
## and starting over. Whatever is not merged yet is a stand-in, so this scene always starts.
##
## Command line (after `--`): --story, --free, --training, --challenge=<id>, --stats,
## --from=fight1|fight2|landlord, --spawn=bulwark,hornet (free play with these), --noscenes,
## --quit=30 (ends by itself, for tests).

const CITY := "res://city/city.tscn"
const EXO := "res://exo/exo.tscn"
const RESPAWN := 1.7            ## Seconds between losing the hull and the next exo: you can die, but you are back fast.
## The ways to play (flow/mode.gd). One whose file is not there yet starts plain free play.
const MODES := {
	&"story": "res://flow/story.gd",
	&"free": "res://flow/training/free_play.gd",
	&"training": "res://flow/training/training.gd",
	&"challenge": "res://flow/challenges/challenges.gd",
}
const SCENES := "res://flow/scenes/scenes.gd"
const YARD := "res://flow/training/yard.gd"
## What the city loads by name while it is built.
const ROOMS := ["res://city/inside/walls.gd", "res://city/inside/inside.gd"]

var mode: StringName = &"title"
var exo: Node3D
var game: Mode
var story: Story:
	get: return game as Story
var ways: Ways
var scenes: Node
var _title_cam: Camera3D
var _turn := 0.0
var _start := Transform3D(Basis.IDENTITY, Vector3(0, 0.1, 40))

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Game.arena = _play_node()
	add_child(Pace.new())
	_cover_up()
	var first := [CITY] + _textures() + ROOMS + [YARD]
	Loading.ask(first)                   # other threads read this now, and the rest while the city is built
	Loading.ask([SCENES] + Warm.paths())
	await _frames(2)
	Menu.call(&"progress", 0.6)          # the saw goes on to there meanwhile
	for p: String in first:
		await Loading.have(p)
	_build_city()
	Menu.call(&"progress", 0.8)
	if ResourceLoader.exists(SCENES):
		scenes = (await Loading.have(SCENES) as GDScript).new()
		scenes.set(&"main", self)
		add_child(scenes)
	await Warm.up(self)                  # draws one of everything that comes later
	if Fx.has_method(&"warm_up"):
		await Fx.call(&"warm_up")
	await Wreck.settle()                 # the pieces of the buildings are ready to break
	Menu.call(&"progress", 0.9)
	await LightVolume.wait()             # the light in the streets and rooms is worked out
	await Quality.settle()               # picks how rich the picture is, only the first time
	Menu.connect(&"start", _on_start)
	Menu.connect(&"resume", _on_resume)
	Menu.connect(&"restart", func() -> void: _again(mode))
	Menu.connect(&"quit_to_title", func() -> void: _again(&"title"))
	if Menu.has_signal(&"spawn"):
		Menu.connect(&"spawn", _on_spawn)
	if Menu.has_signal(&"reset_block"):
		Menu.connect(&"reset_block", func() -> void: _again(mode))
	if Menu.has_signal(&"no_harm"):
		Menu.connect(&"no_harm", func(on: bool) -> void: exo.set(&"no_harm", on))
	var want := Game.next_mode
	Game.next_mode = &""
	if want == &"":
		for m: StringName in [&"story", &"free", &"training"]:
			if Game.args.has(m):
				want = m
		if Game.args.has("challenge"):
			want = StringName("challenge/" + str(Game.args.challenge))
		if Game.args.has("from"):
			want = &"story"
		if Game.args.has("spawn"):
			want = &"free"
	_uncover()
	if want == &"" or want == &"title":
		_title()
	else:
		_play(want)
	if Game.args.has("quit"):
		get_tree().create_timer(float(Game.args.quit)).timeout.connect(get_tree().quit)

## What is made during play goes in here, so that pausing stops it.
func _play_node() -> Node3D:
	var n := Node3D.new()
	n.name = &"Play"
	n.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(n)
	return n

## What the city's materials are made of, so that it finds them read.
func _textures() -> Array:
	var from := "res://city/textures"
	return Array(ResourceLoader.list_directory(from)).map(func(f: String) -> String: return from.path_join(f))

func _build_city() -> void:
	if ResourceLoader.exists(CITY):
		Game.arena.add_child((load(CITY) as PackedScene).instantiate())
		if ResourceLoader.exists(YARD):      # the scrap yard on the bare lot, in every way to play
			Game.arena.add_child((load(YARD) as GDScript).new())
		if is_instance_valid(Game.city) and Game.city.has_method(&"spawn_point"):
			_start = Game.city.call(&"spawn_point", &"start")
		if get_tree().get_nodes_in_group(&"field").is_empty():
			_plain_field()
	else:
		var yard: Node3D = (load("res://core/standins/yard.gd") as GDScript).new()
		yard.set(&"with_exo", false)
		Game.arena.add_child(yard)
		Game.arena = $Play

## Four walls and a lid nobody sees, until the city brings its force field (group "field").
func _plain_field() -> void:
	var b := StaticBody3D.new()
	b.collision_layer = Layers.FIELD
	b.collision_mask = 0
	b.set_meta(&"surface", &"field")
	b.set_meta(&"no_hook", true)
	b.add_to_group(&"field")
	for w: Array in [[Vector3(118.5, 48, 0), Vector3(1, 96, 238)], [Vector3(-118.5, 48, 0), Vector3(1, 96, 238)],
			[Vector3(0, 48, 118.5), Vector3(238, 96, 1)], [Vector3(0, 48, -118.5), Vector3(238, 96, 1)], [Vector3(0, 96.5, 0), Vector3(238, 1, 238)]]:
		var c := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = w[1]
		c.shape = box
		c.position = w[0]
		b.add_child(c)
	Game.arena.add_child(b)

# ---------------------------------------------------------------- title

func _title() -> void:
	mode = &"title"
	Game.stage = &"title"
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Sfx.music(&"title")
	if scenes and scenes.has_method(&"title"):
		scenes.call(&"title", true)
	else:
		_title_cam = Camera3D.new()
		_title_cam.fov = 58.0
		_title_cam.far = 1500.0
		_title_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(_title_cam)
		_title_cam.make_current()
	Menu.call(&"title")
	if Menu.get_child_count() == 0:      # the menu is not merged yet
		_on_start(&"story")

func _process(dt: float) -> void:
	if is_instance_valid(_title_cam):
		_turn += dt * 0.035
		var a := _turn + 0.8
		_title_cam.global_position = Vector3(cos(a) * 96.0, 40.0 + sin(_turn * 1.7) * 9.0, sin(a) * 96.0)
		_title_cam.look_at(Vector3(0, 16, 0))

## From the title the block is still whole. From anywhere else it is built again first.
func _on_start(m: StringName) -> void:
	if mode == &"title":
		_play(m)
	else:
		_again(m)

# ---------------------------------------------------------------- play

func _play(m: StringName) -> void:
	mode = m
	if is_instance_valid(_title_cam):
		_title_cam.queue_free()
		_title_cam = null
	if scenes and scenes.has_method(&"title"):
		scenes.call(&"title", false)
	if Menu.has_method(&"close"):
		Menu.call(&"close")
	if ResourceLoader.exists(EXO):
		exo = (load(EXO) as PackedScene).instantiate()
	else:
		exo = (load("res://core/standins/dummy_exo.gd") as GDScript).new()
	exo.transform = _start
	Game.arena.add_child(exo)
	exo.reset_physics_interpolation()
	var cam := exo.get(&"cam") as Camera3D
	if cam:
		cam.make_current()
	if exo.has_signal(&"died"):
		exo.connect(&"died", _on_died)
	_take_mouse()
	Hud.call(&"begin", exo, cam)
	ways = Ways.new()
	add_child(ways)
	ways.found.connect(func(id: StringName, title: String) -> void:
		WaysBook.add(id)
		Hud.shout(title, "%d of %d ways" % [ways.used.size(), Ways.WAYS.size()])
		Sfx.ui(&"task_done"))
	add_child(SlowFall.new())
	var word := String(m).get_slice("/", 0)
	var arg := String(m).get_slice("/", 1) if "/" in String(m) else ""
	var path: String = MODES.get(StringName(word), "")
	if path != "" and ResourceLoader.exists(path):
		game = (load(path) as GDScript).new()
		game.main = self
		game.exo = exo
		game.ways = ways
		game.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(game)
		game.over.connect(_on_over)
		if word == "story":
			arg = str(Game.args.get("from", ""))
			if arg == "":
				await scene(&"opening")
		if is_instance_valid(game):
			game.start(StringName(arg))
	else:
		_plain_free_play()

func _plain_free_play() -> void:
	Game.stage = &"freeplay"
	Sfx.music(&"calm")
	Hud.say("Free play. %s opens the robot list." % Controls.key(&"sandbox"), 6.0)
	for k in str(Game.args.get("spawn", "")).split(",", false):
		Game.spawn(StringName(k), Story.spot("air" if k in ["kites", "balloonist", "hornet", "magpie"] else ("boss" if k == "landlord" else "ground")))

## Plays one of the scenes in flow/scenes and waits for it. False when there is none (or none
## wanted), so the caller can do something small instead.
func scene(which: StringName, about: Array = []) -> bool:
	if scenes == null or not scenes.has_method(which) or Game.headless or Game.args.has("noscenes"):
		return false
	await scenes.callv(which, about)
	return true

func _on_spawn(kind: StringName) -> void:
	var air := kind in [&"kites", &"balloonist", &"hornet", &"magpie"]
	Game.spawn(kind, Story.spot("air" if air else ("boss" if kind == &"landlord" else "ground")))

func _on_died() -> void:
	Game.slowmo(0.3, 1.2)
	Sfx.ui(&"lose")
	if game and game.died():
		return
	await get_tree().create_timer(RESPAWN, true, false, true).timeout
	if not is_instance_valid(exo):
		return
	if exo.has_method(&"respawn"):
		exo.call(&"respawn", _safe_spot())
	else:
		exo.global_transform = _safe_spot()

const ROOM := 32.0             ## No robot nearer than this to where the next exo comes down.

## Where the next exo comes down: as near to where the last one fell as can be with ROOM round it.
## Nowhere like that: the spot furthest from every robot.
func _safe_spot() -> Transform3D:
	var spots: Array[Transform3D] = [_start]
	if is_instance_valid(Game.city) and Game.city.has_method(&"spawn_point"):
		for spot_name: StringName in [&"warmup_1", &"warmup_2", &"warmup_3", &"warmup_4", &"ground_1",
				&"ground_2", &"ground_3", &"ground_4", &"ground_5", &"ground_6"]:
			spots.append(Game.city.call(&"spawn_point", spot_name))
	var foes := PackedVector3Array()
	for r in Game.robots():
		foes.append((r as Node3D).global_position)
	return back_in(spots, exo.global_position, foes)

static func back_in(spots: Array[Transform3D], fell: Vector3, foes: PackedVector3Array) -> Transform3D:
	var best := spots[0]
	var best_score := -INF
	for t in spots:
		var room := 999.0
		for f in foes:
			room = minf(room, f.distance_to(t.origin))
		var score := -fell.distance_to(t.origin) if room >= ROOM else room - 1000.0
		if score > best_score:
			best_score = score
			best = t
	return best

func _on_over(won: bool) -> void:
	var numbers := game.numbers()
	exo.set(&"input_on", false)
	Hud.call(&"finish")
	if not numbers.has("challenge"):
		await scene(&"ending", [won, numbers])
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Menu.call(&"end_card", won, numbers)

# ---------------------------------------------------------------- pause and starting over

func _unhandled_input(e: InputEvent) -> void:
	if mode == &"title" or not is_instance_valid(exo):
		return
	if e.is_action_pressed(&"menu") and not get_tree().paused:
		_pause()
	elif e.is_action_pressed(&"sandbox"):
		if game:
			game.panel()
		elif Menu.has_method(&"sandbox"):
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			Menu.call(&"sandbox")
	elif e is InputEventMouseButton and e.pressed and not get_tree().paused:
		if Menu.has_method(&"is_open") and Menu.call(&"is_open"):
			return                       # a click beside the lines of the end card: the card keeps the mouse
		_take_mouse()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and mode != &"title" and is_instance_valid(exo) and not get_tree().paused and not Game.args.has("quit"):
		if Menu.has_method(&"is_open") and Menu.call(&"is_open"):
			return                       # the end card is up: nothing runs that has to wait
		_pause()

func _pause() -> void:
	if Menu.get_child_count() == 0:      # no menu yet: Esc lets go of the mouse, Esc again leaves
		if Input.mouse_mode == Input.MOUSE_MODE_VISIBLE and Input.is_action_pressed(&"menu"):
			get_tree().quit()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Menu.call(&"pause")

func _on_resume() -> void:
	get_tree().paused = false
	_take_mouse()

func _take_mouse() -> void:
	if not Game.headless:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

## The block breaks for good, so starting over builds everything again.
func _again(m: StringName) -> void:
	if game:
		game.stop()
	get_tree().paused = false
	Game.full_speed()
	Game.next_mode = m
	Hud.call(&"finish")
	get_tree().reload_current_scene()

func _physics_process(_dt: float) -> void:
	if is_instance_valid(exo) and exo.global_position.y < -25.0:
		exo.call(&"put", _start)
		exo.set(&"velocity", Vector3.ZERO)

# ---------------------------------------------------------------- the cover while it builds

## The title's wall: it stands there already when the game is started over (ui/menu/wall.gd).
func _cover_up() -> void:
	Menu.call(&"loading", "" if Game.next_mode in [&"", &"title"] else "Building the block again")
	Loading.begin(Callable(Menu.get(&"wall"), &"_process"))

func _uncover() -> void:
	Loading.end()
	Pace.cover_off()           # shaders made from here on stop the game (F3 counts them)

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
