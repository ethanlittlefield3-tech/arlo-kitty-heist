class_name PlayRun
extends Node
## One play-test. A run in tests/play/runs/ extends this and fills in `play()`. It lives on the
## tree's root, so it goes on when the game starts over. At the end it writes one JSON report:
## errors, notes (what went wrong and where), numbers, results.

var title := ""
var rng := RandomNumberGenerator.new()
var seconds := 60.0           ## --secs
var part := 0                 ## --part=2/4 is part 1 of parts 4
var parts := 1
var out_dir := ""
var caught := PlayCatch.new()
var clock := PlayClock.new()
var watch := PlayWatch.new()
var bot: PlayBot
var time := 0.0               ## Seconds of play since the game stood.
var notes := {}
var results: Array[Dictionary] = []
var numbers := {}
var drawing := true
var _done := false

# --- to fill in -------------------------------------------------------------

func scene() -> String:
	return "res://flow/main.tscn"

## What flow/main starts with: &"free", &"story" or &"title".
func mode() -> StringName:
	return &"free"

func play() -> void:
	pass

# --- the frame round it -----------------------------------------------------

func _init() -> void:
	OS.add_logger(caught)
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	var a: Dictionary = Game.args
	seconds = float(a.get("secs", "60"))
	rng.seed = int(a.get("seed", "1"))
	seed(int(a.get("seed", "1")))
	var p := str(a.get("part", "1/1")).split("/")
	part = int(p[0]) - 1
	parts = maxi(1, int(p[1]) if p.size() > 1 else 1)
	out_dir = str(a.get("out", ProjectSettings.globalize_path("res://tests/out/play")))
	DirAccess.make_dir_recursive_absolute(out_dir)
	watch.run = self
	add_child(watch)
	add_child(clock)
	bot = PlayBot.new()
	bot.run = self
	add_child(bot)
	var t0 := Time.get_ticks_msec()
	if not await standing():
		note("the game did not start", Vector3.ZERO)
		finish()
		return
	numbers.load_ms = Time.get_ticks_msec() - t0
	if not Game.headless and RenderingServer.get_current_rendering_method() != "forward_plus":
		note("the pictures are not drawn the way the game is (%s): install mesa-vulkan-drivers" % RenderingServer.get_current_rendering_method())
	clock.clear()
	time = 0.0
	await play()
	finish()

func _physics_process(dt: float) -> void:
	if not get_tree().paused:
		time += dt
	caught.clock = time

## Waits until the game runs and there is an exo in it.
func standing() -> bool:
	# Loading goes on in other threads, by the real clock and not by the game's, which runs ahead here.
	var from := Time.get_ticks_msec()
	while Time.get_ticks_msec() - from < (90000 if Game.headless else 240000):
		await get_tree().process_frame
		var s := get_tree().current_scene
		if s and s.is_inside_tree() and mode() == &"title":
			await ticks(30)
			return true
		# The warm-up behind the cover has an exo of its own for a moment.
		if is_instance_valid(Game.exo) and Game.exo.is_inside_tree() and (s == null or not &"exo" in s or s.get(&"exo") == Game.exo):
			if Game.headless:
				_cut_ahead()
			draw(Game.headless)                  # only pictures are drawn: see shot()
			await ticks(20)
			return true
	return false

## The warm-up shows a Landlord behind the cover, so the pieces of his house are cut long before he
## comes. A run without a window has no warm-up: without this it would find a freeze nobody has.
func _cut_ahead() -> void:
	var plan := LandlordTenement.make()
	for p in plan.parts:
		Wreck.piece(p.piece, plan)
	Wreck.prepare()

func finish() -> void:
	if _done:
		return
	_done = true
	draw(true)
	bot.rest()
	var report := {
		"run": title, "seed": int(rng.seed), "part": "%d/%d" % [part + 1, parts], "args": Game.args, "played": snappedf(time, 0.1),
		"errors": caught.list(), "notes": notes.values(), "results": results, "numbers": numbers,
		"clock": clock.numbers(), "loose_most": watch.most_loose, "nodes_most": watch.most_nodes,
		"memory_mb": int(OS.get_static_memory_peak_usage() / 1048576.0),
	}
	var name_of := "%s-%s-%d.json" % [title, str(Game.args.get("tag", part + 1)), int(rng.seed)]
	var f := FileAccess.open(out_dir.path_join(name_of), FileAccess.WRITE)
	f.store_string(JSON.stringify(report, " "))
	f.close()
	print("REPORT ", out_dir.path_join(name_of))
	get_tree().quit()

# --- for the runs -----------------------------------------------------------

## Draws from now on, or not: a machine without a card needs half a second a picture. The render
## loop alone is not enough, the HUD gets its picture drawn all the same.
func draw(on: bool) -> void:
	drawing = on
	RenderingServer.render_loop_enabled = on
	RenderingServer.viewport_set_update_mode(get_tree().root.get_viewport_rid(), RenderingServer.VIEWPORT_UPDATE_ALWAYS if on else RenderingServer.VIEWPORT_UPDATE_DISABLED)

func ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func wait(secs: float) -> void:
	await ticks(int(secs * 60.0))

## Something that is not right. The same thing in the same place (8 m) is counted, not repeated.
func note(what: String, at := Vector3.ZERO, more := "") -> void:
	var key := "%s|%s" % [what, Vector3i(at / 8.0)]
	if notes.has(key):
		notes[key].count += 1
		return
	if notes.size() > 400:
		return
	notes[key] = {"what": what, "at": [snappedf(at.x, 0.1), snappedf(at.y, 0.1), snappedf(at.z, 0.1)], "more": more, "t": snappedf(time, 0.1), "count": 1}

func result(ok: bool, what: String, more := {}) -> void:
	var r := {"ok": ok, "what": what}
	r.merge(more)
	results.append(r)
	print("%s  %s  %s" % ["PASS" if ok else "FAIL", what, JSON.stringify(more) if not more.is_empty() else ""])

func path_of(n: Object) -> String:
	if not is_instance_valid(n) or not n is Node:
		return "?"
	var p := str((n as Node).get_path()) if (n as Node).is_inside_tree() else str((n as Node).name)
	return p.substr(maxi(0, p.length() - 90))

## Puts the exo somewhere, standing still, looking along `yaw`.
func put(at: Vector3, yaw := 0.0) -> void:
	var e := Game.exo
	if e.has_method(&"respawn"):
		e.call(&"respawn", Transform3D(Basis(Vector3.UP, yaw), at))
	else:
		e.global_position = at
	if e.get(&"eye"):
		e.eye.yaw = yaw

## The highest solid thing under a point, or y = `none` when there is nothing.
func ground(x: float, z: float, from_y := 120.0, none := -INF) -> float:
	var hit := Phys.ray(Game.exo, Vector3(x, from_y, z), Vector3(x, -3.0, z), Layers.WORLD)
	return hit.position.y if hit else none

## Room for the exo's body at that place?
func fits(at: Vector3) -> bool:
	var s := CapsuleShape3D.new()
	s.radius = 0.56
	s.height = 2.34
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = s
	q.transform.origin = at + Vector3.UP * 1.25
	q.collision_mask = Layers.WORLD | Layers.LOOSE | Layers.ROBOTS
	return Game.exo.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

func street() -> PackedVector3Array:
	if is_instance_valid(Game.city) and Game.city.has_method(&"street_points"):
		return Game.city.call(&"street_points")
	var out := PackedVector3Array()
	for x in range(-60, 61, 30):
		for z in range(-60, 61, 30):
			out.append(Vector3(x, 0.1, z))
	return out

## Every kind of robot that has a scene.
func kinds() -> Array[StringName]:
	var out: Array[StringName] = []
	for k: StringName in Game.ROBOTS:
		if ResourceLoader.exists(Game.ROBOTS[k]):
			out.append(k)
	return out

## A list of names from the command line: --kinds=bulwark,hornet
func names_in(key: String) -> Array[StringName]:
	var out: Array[StringName] = []
	for k in str(Game.args.get(key, "")).split(",", false):
		out.append(StringName(k))
	return out

func in_city() -> bool:
	return is_instance_valid(Game.city) and Game.city.has_method(&"spawn_point")

const AIR: Array[StringName] = [&"kites", &"balloonist", &"hornet", &"magpie"]

## Where the story would put a robot of that kind.
func spot_for(kind: StringName) -> Vector3:
	return Story.spot("boss" if kind == &"landlord" else ("air" if kind in AIR else "ground"))

func shot(name_of: String) -> void:
	if Game.headless:
		return
	draw(true)
	for i in 2:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(out_dir.path_join(name_of + ".jpg"), 0.88)
	draw(false)      # software drawing takes half a second a picture
