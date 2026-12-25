extends PlayRun
## The effects in the real game, seen through the player's own eye. Each act sets a scene, does one
## thing with the real buttons and takes pictures at the moments named after it. Nothing is drawn
## between them, so an act takes seconds even in software. tests/fx/film.sh ram,land --times=0.05,0.3

const TIMES := {
	&"ram": [0.02, 0.10, 0.25, 0.6, 1.3, 2.5], &"jab": [0.02, 0.10, 0.25, 0.6], &"robot": [0.02, 0.10, 0.25, 0.6],
	&"thrust": [0.03, 0.12, 0.3, 0.6], &"land": [0.02, 0.12, 0.3, 0.8], &"car": [0.03, 0.15, 0.4, 0.9, 2.0, 4.0],
	&"wall": [0.03, 0.15, 0.4, 0.9, 1.8, 3.5], &"tower": [1.0, 3.0, 5.0, 7.0, 9.0, 11.0], &"slide": [0.2, 0.5, 0.9],
	&"puck": [0.3, 0.8, 1.6, 2.4], &"resonator": [0.2, 0.6, 1.2, 2.0], &"palm": [0.3, 0.8, 1.3, 1.8],
	&"open": [0.05, 0.2, 0.7, 1.3], &"openhit": [0.02, 0.06, 0.12, 0.25, 0.5, 1.0],
	&"tank": [0.2, 1.0, 2.5, 5.0], &"wire": [0.1, 0.5, 1.0], &"hydrant": [0.2, 0.8, 2.0],
}

var _struck := false

## Nothing is drawn, warmed up or shown off before the first picture: that saves three minutes in software.
func _init() -> void:
	super()
	Game.headless = true
	draw(false)

## Turning the render loop off is not enough: Godot still draws a whole picture in every frame in which a
## mesh or a picture was made or let go (4.8, Main::iteration), and in this game that is nearly every one.
func draw(on: bool) -> void:
	RenderingServer.render_loop_enabled = on
	var root := (Engine.get_main_loop() as SceneTree).root.get_viewport_rid()
	RenderingServer.viewport_set_update_mode(root, RenderingServer.VIEWPORT_UPDATE_ALWAYS if on else RenderingServer.VIEWPORT_UPDATE_DISABLED)

func shot(name_of: String) -> void:
	if Game.headless:
		return
	draw(true)
	for i in 2:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(out_dir.path_join(name_of + ".jpg"), 0.9)
	draw(false)
	for b in Fx.banks.all:
		print("%s: a cloud at (%.0f, %.0f, %.0f), %.0f m wide, %.0f tall, %.2f thick, %.1f s left%s" % [name_of, b.at.x, b.at.y, b.at.z, b.wide, b.tall, b.thick, b.left, ", running" if b.runs else ""])

## As every play run waits, but nothing is drawn meanwhile.
func standing() -> bool:
	for i in 1200:
		await get_tree().process_frame
		if is_instance_valid(Game.exo) and Game.exo.is_inside_tree():
			await ticks(20)
			return true
	return false

func play() -> void:
	title = "fx-film"
	print("the game stands after %.1f s" % (Time.get_ticks_msec() * 0.001))
	Game.headless = DisplayServer.get_name() == "headless"
	await wait(1.5)                      # the map of shade is made in the first second
	bot.on = false
	Game.exo.set(&"no_harm", true)
	Game.exo.pile_hit.connect(func(_h: Variant) -> void: _struck = true)
	if not Game.headless:
		await _first_look()
	await _acts(names_in("only"))
	if Game.args.has("stay"):
		await _stay()

## The first time a thing is drawn its shader is the big slow one: a few tiny pictures, until the quick ones are made.
func _first_look() -> void:
	var v := get_viewport()
	var was := v.scaling_3d_scale
	v.scaling_3d_scale = 0.1
	draw(true)
	for i in 6:
		var from := Time.get_ticks_msec()
		await RenderingServer.frame_post_draw
		print("tiny picture %d: %.1f s" % [i, (Time.get_ticks_msec() - from) * 0.001])
		if i == 1:
			OS.delay_msec(3000)
	v.scaling_3d_scale = was
	draw(false)

func _acts(names: Array[StringName]) -> void:
	for act in names:
		if not has_method("_" + act):
			result(false, "No such act: " + act)
			continue
		var from := Time.get_ticks_msec()
		await _clean()
		await call("_" + act)
		print("%s: %.1f s, %.0f s since the start" % [act, (Time.get_ticks_msec() - from) * 0.001, Time.get_ticks_msec() * 0.001])

## --stay: the game waits for more to do, so a change to an effect is seen in seconds. Write a line into
## the file `do` in the pictures' folder: "ram,land --times=0.1,0.5" takes up the newest fx/fx.gd and
## shaders and plays the acts, "quit" ends it. The file `done` says that it is finished.
func _stay() -> void:
	var ask := out_dir.path_join("do")
	while true:
		await get_tree().process_frame
		OS.delay_msec(40)
		if not FileAccess.file_exists(ask):
			continue
		var words := FileAccess.get_file_as_string(ask).strip_edges().split(" ", false)
		DirAccess.remove_absolute(ask)
		if words.is_empty() or words[0] == "quit":
			return
		for key: String in ["times", "spot", "to", "kind", "power", "far", "from", "look", "cue", "high", "dir", "go"]:
			Game.args.erase(key)
		for i in range(1, words.size()):
			var pair := words[i].trim_prefix("--").split("=")
			Game.args[pair[0]] = pair[1] if pair.size() > 1 else true
		_newest()
		var names: Array[StringName] = []
		for n in words[0].split(",", false):
			names.append(StringName(n))
		await _acts(names)
		FileAccess.open(out_dir.path_join("done"), FileAccess.WRITE).store_string(" ".join(words))

## Takes up what has changed in the effects since the game started.
func _newest() -> void:
	for at: Object in [Fx.marks, Fx.sunlight, Fx.banks, Fx.coat, Fx]:
		var script: GDScript = at.get_script()
		var code := FileAccess.get_file_as_string(script.resource_path)
		if script.source_code != code:
			script.source_code = code
			if script.reload(true) == OK and at == Fx:
				Fx.call(&"_learn")
	for f in DirAccess.get_files_at("res://fx/shaders"):
		if f.ends_with(".gdshader"):
			var shader: Shader = load("res://fx/shaders/" + f)
			var now := FileAccess.get_file_as_string("res://fx/shaders/" + f)
			if shader.code != now:
				shader.code = now

func _clean() -> void:
	bot.rest()
	for r: Node3D in Game.robots():
		r.queue_free()
	Fx.clear()
	await ticks(3)

## Between two pictures nothing is drawn, but what is in the air has to move on now and then: a system takes no more
## new particles than it holds until the next time it moves, and all later dust of a long gap would be lost.
func _air(moves: bool) -> void:
	if Game.headless:
		return
	RenderingServer.render_loop_enabled = moves
	if moves:
		for p: RID in [Fx.puffs.rid, Fx.chips.rid, Fx.sparks.rid, Fx.glows.rid]:
			RenderingServer.particles_request_process(p)

## The pictures of an act, each so many seconds after now.
func _roll(act: StringName, look := Vector3.INF) -> void:
	var at := 0.0
	var times: Array = TIMES.get(act, [0.05, 0.3, 1.0])
	if Game.args.has("times"):
		times = Array(str(Game.args.times).split(",", false)).map(func(s: String) -> float: return s.to_float())
	var n := 0
	for t: float in times:
		var steps := maxi(1, roundi((t - at) * 60.0))
		for i in steps:
			if look.is_finite():
				bot.turn_to(look, 1.0 / 60.0, 3.0)
			_air(i % 6 == 5)
			await get_tree().physics_frame
		_air(false)
		at = t
		await shot("%s-%d" % [act, n])
		n += 1

func _face(from: Vector3, to: Vector3) -> void:
	var d := to - from
	put(from, atan2(-d.x, -d.z))
	Game.exo.eye.pitch = atan2(to.y - from.y - 2.1, Vector2(d.x, d.z).length())
	await ticks(12)

## The nearest upright wall of the city from a place in the street: where it is and which way it faces.
func _wall_from(from: Vector3, toward: Vector3, high := 2.4) -> Dictionary:
	var a := from + Vector3.UP * high
	return Phys.ray(Game.exo, a, a + (toward - from).normalized() * 80.0, Layers.WORLD)

## The same, a few metres further along when an earlier act has taken that one out.
func _whole_wall() -> Dictionary:
	for i in 8:
		var w := _wall_from(_spot() + Vector3(5.0 * i, 0, 0), _toward() + Vector3(5.0 * i, 0, 0))
		if not w.is_empty() and w.position.distance_to(_spot()) < 45.0:
			return w
	return {}

# --- the acts -----------------------------------------------------------------

func _spot() -> Vector3:
	var s := str(Game.args.get("spot", "-6,20")).split(",")
	return Vector3(float(s[0]), 0.2, float(s[1]))

func _point(key: String, otherwise: Vector3) -> Vector3:
	var s := str(Game.args.get(key, "")).split(",", false)
	return Vector3(float(s[0]), float(s[1]), float(s[2])) if s.size() == 3 else otherwise

func _toward() -> Vector3:
	var s := str(Game.args.get("to", "-6,-60")).split(",")
	return Vector3(float(s[0]), 0.2, float(s[1]))

func _ram() -> void:
	var w := _whole_wall()
	if w.is_empty():
		result(false, "No wall there")
		return
	var from: Vector3 = w.position + (w.normal * Vector3(1, 0, 1)).normalized() * 2.2
	from.y = 0.2
	await _face(from, w.position)
	bot.press(&"pile", 1.2)
	await _until_struck()
	await _roll(&"ram")

## Waits until the driver has struck (or two seconds, whichever comes first).
func _until_struck() -> void:
	_struck = false
	for i in 120:
		if _struck:
			return
		await get_tree().physics_frame
	result(false, "The driver struck nothing")

func _jab() -> void:
	var w := _wall_from(_spot(), _toward())
	if w.is_empty():
		result(false, "No wall there")
		return
	var from: Vector3 = w.position + (w.normal * Vector3(1, 0, 1)).normalized() * 2.0
	from.y = 0.2
	await _face(from, w.position)
	bot.press(&"pile", 0.05)
	await _until_struck()
	await _roll(&"jab")

func _robot() -> void:
	await _before(await _one_robot())
	bot.press(&"pile", 1.0)
	await _until_struck()
	await _roll(&"robot")

## Something has thrown it out of step: seen from across the street.
func _open() -> void:
	var r := await _one_robot()
	await _face(r.global_position + Vector3(0, 0.1, float(Game.args.get("far", "14"))), bot.heart(r))
	r.call(&"stun", 4.0)
	await _roll(&"open")

func _openhit() -> void:
	var r := await _one_robot()
	await _before(r)
	r.call(&"stun", 6.0)
	bot.press(&"pile", 1.0)
	await _until_struck()
	await _roll(&"openhit")

## The exo stands an arm's length from where the robot's hull really is.
func _before(r: Node3D) -> void:
	var heart := bot.heart(r)
	var h := Phys.ray(Game.exo, heart + Vector3(0, 0, 14), heart, Layers.ROBOTS)
	var at: Vector3 = h.position if not h.is_empty() else heart + Vector3(0, 0, 1)
	await _face(Vector3(at.x, 0.2, at.z + 2.3), at)

func _one_robot() -> Node3D:
	var at := _spot()
	Game.spawn(StringName(str(Game.args.get("kind", "paver"))), at + Vector3(0, 0.3, -7))
	await _face(at, at + Vector3(0, 1.6, -7))
	await wait(0.6)
	return bot.nearest_robot()

## Any effect by its name, in the street before the player: --cue=tank_burst --power=2 --far=9 --high=1.5 --dir=0,1,0
func _cue() -> void:
	var at := await _ahead()
	Fx.play(StringName(str(Game.args.cue)), at, float(Game.args.get("power", "1")), _point("dir", Vector3.UP))
	await _roll(StringName(str(Game.args.cue)))

## The same for one that goes on, here at rest or flying: --cue=rocket_fly --go=12,0,0
func _loop() -> void:
	var n := Node3D.new()
	add_child(n)
	n.global_position = await _ahead()
	var l: Object = Fx.loop(StringName(str(Game.args.cue)), n)
	l.set(&"level", float(Game.args.get("power", "1")))
	var go := _point("go", Vector3.ZERO)
	if go != Vector3.ZERO:
		n.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).tween_property(n, "global_position", n.global_position + go * 4.0, 4.0)
	await _roll(StringName(str(Game.args.cue)))
	l.call(&"stop")
	n.queue_free()

func _ahead() -> Vector3:
	var at := _spot() + Vector3(0, float(Game.args.get("high", "1.5")), -float(Game.args.get("far", "9")))
	await _face(_spot(), _point("look", at))
	return at

func _puck() -> void:
	await _face(_spot(), _spot() + Vector3(0, 0.4, -14))
	bot.press(&"puck", 0.05)
	await _roll(&"puck")

func _resonator() -> void:
	var w := _whole_wall()
	if w.is_empty():
		result(false, "No wall there")
		return
	var from: Vector3 = w.position + (w.normal * Vector3(1, 0, 1)).normalized() * 9.0
	await _face(Vector3(from.x, 0.2, from.z), w.position)
	bot.press(&"resonator", 0.05)
	await _roll(&"resonator")

func _thrust() -> void:
	await _face(_spot(), _toward() + Vector3.UP * 3)
	bot.stick(Vector2(0, 1))
	await wait(0.5)
	bot.press(&"thrust", 0.3)
	await ticks(1)
	await _roll(&"thrust")

func _land() -> void:
	await _face(_spot() + Vector3.UP * 26.0, _spot() + Vector3(0, 6, -16))
	for i in 240:
		if Game.exo.is_on_floor():
			break
		await get_tree().physics_frame
	await _roll(&"land")

func _car() -> void:
	var best: RigidBody3D
	for b in get_tree().get_nodes_in_group(&"loose"):
		if b is RigidBody3D and b.get_script() and b.get_script().resource_path.ends_with("car.gd"):
			if best == null or b.global_position.distance_to(Vector3.ZERO) < best.global_position.distance_to(Vector3.ZERO):
				best = b
	if best == null:
		result(false, "No car")
		return
	var at := best.global_position
	await _face(at + Vector3(3, 0.2, 9), at + Vector3.UP)
	Hit.deal(best, Hit.make(Hit.BLAST, 900.0, at, Vector3.UP, Game.exo))
	await _roll(&"car")

func _wall() -> void:
	var w := _wall_from(_spot(), _toward())
	if w.is_empty():
		result(false, "No wall there")
		return
	var out: Vector3 = (w.normal * Vector3(1, 0, 1)).normalized()
	await _face(w.position + out * 13.0 + Vector3(2, -2.2, 0), w.position + Vector3.UP * 2)
	Wreck.blast(w.position, 3.5, 1400.0, 3000.0, Game.exo)
	await _roll(&"wall")

func _tower() -> void:
	for plan in CityPlans.all():
		if plan.id == &"tower":
			var n := 0
			for p in plan.parts:
				if p.on.is_empty() and p.role in [CityPart.COLUMN, CityPart.CORE] and n < 14:
					n += 1
					var at: Vector3 = plan.xf * p.xf.origin
					if n == 1:
						# --from=x,y,z --look=x,y,z: another place to stand
						var from := _point("from", at + Vector3(6, 0.2, 40))
						await _face(from, _point("look", at + Vector3.UP * 14))
						Game.exo.set_physics_process(from.y < 3.0)
					Wreck.blast(at + Vector3.UP * 1.5, 2.0, 1400.0, 3000.0, Game.exo)
	await _roll(&"tower")
