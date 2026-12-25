class_name Story
extends Mode
## The ten minutes: warm-up, two fights, the Landlord. Free play is the same block without them.
## One long function that reads like the story; `alive` ends it when the player leaves.

const REST := 7.0              ## Seconds between two waves.
const STALE := 75.0            ## After this long the next wave may come while one robot is left.

var began := 0
var skip := false
var _met := {}

func start(from: StringName) -> void:
	if from == &"":
		from = &"warmup"
	began = Time.get_ticks_msec()
	if from == &"warmup":
		Game.stage = &"warmup"
		Sfx.music(&"calm")
		await _warm_up()
	for f: StringName in [&"fight1", &"fight2"]:
		if not alive:
			return
		if from == &"landlord" or (from == &"fight2" and f == &"fight1"):
			continue
		Game.stage = f
		await _fight(f)
	if not alive:
		return
	Game.stage = &"landlord"
	await _landlord()
	if alive:
		Game.stage = &"won"
		over.emit(true)

## Skips the warm-up.
func panel() -> void:
	skip = true

# ---------------------------------------------------------------- the warm-up

const TRAINING := "res://flow/training/training.gd"

func _warm_up() -> void:
	skip = false
	if ResourceLoader.exists(TRAINING):
		var t := load(TRAINING) as GDScript
		for m in t.get_script_method_list():
			if m.name == "warm_up":
				await t.call(&"warm_up", self)
				return
	await _wait(1.2)
	Hud.say("Warm-up. %s skips it." % Controls.key(&"sandbox"), 5.0)
	var exo := Game.exo
	await _learn(&"jump", "Jump, and again in the air", exo, &"jumped", func(kind: Variant = null) -> bool: return str(kind) == "double" or kind == null, 14.0)
	await _learn(&"thrust", "Thrust: a burst the way you are moving", exo, &"thrusted", Callable(), 12.0)
	await _learn(&"grapple", "Hold on a wall to hook it and swing", exo, &"grapple_bit", Callable(), 16.0)
	await _learn(&"pile", "Hit a wall. Hold for a full ram", exo, &"pile_hit", Callable(), 14.0)
	await _learn(&"plate", "Hold to store hits, let go to give them back", exo, &"plate_up", Callable(), 10.0)
	var belt := _belt()
	if belt:
		await _learn(&"grapple", "Hook a car, then swing it", belt, &"hauling", Callable(), 16.0)
		await _learn(&"tether", "Aim at two things: a cable ties them", belt, &"tethered", Callable(), 16.0)
		await _learn(&"puck", "Throw it: everything near is pulled in", belt, &"puck_thrown", Callable(), 12.0)
		await _learn(&"resonator", "Stick it on a pillar and step back", belt, &"resonator_stuck", Callable(), 14.0)
		await _learn(&"palm", "Hold to catch something loose, let go to throw it", belt, &"palm_caught", Callable(), 14.0)
	Hud.prompt_done()

func _belt() -> Node:
	return get_tree().get_first_node_in_group(&"gadget_belt")

## Shows one button and waits until it was used (or the time is up, or the warm-up is skipped).
func _learn(action: StringName, text: String, on: Node, sig: StringName, test := Callable(), most := 12.0) -> void:
	if not alive or skip or not is_instance_valid(on) or not on.has_signal(sig):
		return
	var done := [false]
	var n := 0
	for s in on.get_signal_list():
		if s.name == sig:
			n = s.args.size()
	var heard := func(a: Variant = null, _b: Variant = null, _c: Variant = null, _d: Variant = null) -> void:
		if not test.is_valid() or test.call(a):
			done[0] = true
	on.connect(sig, heard)
	Hud.prompt(action, text)
	var t := 0.0
	while alive and not skip and not done[0] and t < most:
		await get_tree().process_frame
		t += get_process_delta_time()
	if is_instance_valid(on) and on.is_connected(sig, heard):
		on.disconnect(sig, heard)
	Hud.prompt_done()
	if done[0]:
		Sfx.ui(&"task_done")
		await _wait(0.8)

# ---------------------------------------------------------------- the fights

func _fight(id: StringName) -> void:
	var f: Dictionary = Tips.FIGHTS[id]
	Sfx.music(&"fight")
	Hud.task(f.title)
	var left: Array[Node3D] = []
	for wave: Array in f.waves:
		if not alive:
			return
		Sfx.ui(&"wave_start")
		for r: Array in wave:
			left.append(_bring(r[0], r[1]))
			await _wait(1.5)
		var t := 0.0
		while alive:
			left = still_up(left)
			if left.is_empty() or (left.size() == 1 and t > STALE):
				break
			t += 0.25
			await _wait(0.25)
		await _wait(REST if left.is_empty() else 1.0)
	while alive and not left.is_empty():
		left = still_up(left)
		await _wait(0.25)
	if alive:
		Sfx.ui(&"task_done")
		Hud.task("")
		Sfx.music(&"calm")
		await _wait(REST)

## The ones that still stand. A beaten robot is freed at some point, and Godot hands a freed object
## to nothing that names its type: so no typed loop and no typed lambda here.
static func still_up(some: Array[Node3D]) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for i in some.size():
		if is_instance_valid(some[i]) and not (some[i].get(&"dead") == true):
			out.append(some[i])
	return out

func _landlord() -> void:
	Hud.say("The ground shakes.", 4.0)
	Fx.shake(0.4)
	await _wait(3.0)
	Sfx.music(&"boss")
	Sfx.ui(&"boss_start")
	var boss := _bring(&"landlord", "boss")
	await main.scene(&"landlord_arrives", [boss])
	Hud.boss(boss)
	Hud.task("Bring down the Landlord", boss)
	while alive and is_instance_valid(boss) and not (boss.get(&"dead") == true):
		await _wait(0.25)
	Hud.boss(null)
	Hud.task("")
	if alive:
		Sfx.music(&"win")
		if not await main.scene(&"landlord_falls", [boss]):
			Game.slowmo(0.25, 2.5)
			await _wait(6.0)

## Puts a robot in at the spot of its kind that suits best: not on top of the player, not in view
## of them when it can be helped.
func _bring(kind: StringName, where: String) -> Node3D:
	var r := Game.spawn(kind, spot(where))
	if not _met.has(kind) and Tips.ROBOTS.has(kind):
		_met[kind] = true
		Hud.say("%s. %s" % Tips.ROBOTS[kind], 7.0)
	return r

static func spot(where: String) -> Vector3:
	var city := Game.city
	var me := Game.exo.global_position if is_instance_valid(Game.exo) else Vector3.ZERO
	if not is_instance_valid(city) or not city.has_method(&"spawn_point"):
		var a := randf() * TAU
		return me + Vector3(cos(a) * 45.0, 25.0 if where == "air" else 0.5, sin(a) * 45.0)
	if where == "boss":
		return (city.call(&"spawn_point", &"boss") as Transform3D).origin
	var best := Vector3.ZERO
	var best_score := -INF
	for i in range(1, 7):
		var p: Vector3 = (city.call(&"spawn_point", StringName("%s_%d" % [where, i])) as Transform3D).origin
		var d := p.distance_to(me)
		var score := -absf(d - 60.0) - (40.0 if d < 28.0 else 0.0) + randf() * 12.0
		for r in Game.robots():
			if (r as Node3D).global_position.distance_to(p) < 14.0:
				score -= 80.0
		if score > best_score:
			best_score = score
			best = p
	return best

func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout

func numbers() -> Dictionary:
	return {
		"seconds": (Time.get_ticks_msec() - began) / 1000.0,
		"robots": ways.beaten if ways else 0,
		"ways": ways.used.keys().map(func(id: StringName) -> String: return Ways.WAYS[id]) if ways else [],
		"ways_all": Ways.WAYS.size(),
		"deaths": deaths,
	}
