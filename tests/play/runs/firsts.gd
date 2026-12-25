extends "res://tests/play/runs/freeze.gd"
## Does everything the game can show for the first time, one thing after the other, and draws it:
## which of them compiles a shader in the middle of play? Whatever does belongs in the warm-up
## behind the loading cover. --only=train,landlord

var _doing := ""
var _by := {}

func play() -> void:
	RenderingServer.render_loop_enabled = true
	for i in 3:
		await RenderingServer.frame_post_draw
	_new_looks()
	Game.exo.set(&"no_harm", true)
	bot.on = false
	var all := {
		"looking round": func() -> void: Game.exo.eye.yaw += 2.0,
		"jump and thrust": _press.bind([&"jump", &"thrust"]), "pile driver": _press.bind([&"pile"]), "hook": _press.bind([&"grapple"]),
		"guard and palm": _press.bind([&"guard"]), "tether": _press.bind([&"tether"]), "puck": _press.bind([&"puck"]), "resonator": _press.bind([&"resonator"]),
		"wall breaks": func() -> void: _blast(&"exchange"), "tower falls": func() -> void: _blast(&"tower"),
		"car burns": _car, "train": func() -> void: Game.city.find_child("Train", true, false).call(&"call_now")}
	for k in kinds():
		all["robot " + k] = func() -> void: Game.spawn(k, Game.exo.global_position + Vector3(0, 0.5, -24))
	var only := names_in("only")
	var t0 := Time.get_ticks_msec()
	for what: String in all:
		if not only.is_empty() and not only.has(StringName(what.replace(" ", "_"))):
			continue
		if Time.get_ticks_msec() - t0 > float(Game.args.get("real", "85")) * 1000.0:
			numbers.ran_out_of_time_at = what
			break
		await _first(what, all[what])
	numbers.firsts = _by
	var bad := _by.keys().filter(func(k: String) -> bool: return _by[k].compiled > 0)
	result(bad.is_empty(), "Nothing compiles a shader the first time it is seen", {"these_do": bad})

func _count() -> int:
	var n := 0
	for k: String in ["mesh", "surface", "draw", "canvas"]:
		n += int(Performance.get_monitor(MONITORS[k]))
	return n

func _first(what: String, act: Callable) -> void:
	var before := _count()
	var worst := 0.0
	put(Vector3(20, 0.2, 40))
	act.call()
	for k in 9:                          # the things of the next second and a half
		RenderingServer.render_loop_enabled = false
		await ticks(3 if k < 4 else 14)
		RenderingServer.render_loop_enabled = true
		var t := Time.get_ticks_usec()
		await RenderingServer.frame_post_draw
		worst = maxf(worst, (Time.get_ticks_usec() - t) / 1000.0)
	bot.rest()
	_by[what] = {"compiled": _count() - before, "worst_ms": snappedf(worst, 1.0), "new_looks": _new_looks()}
	print("FIRST ", what, " ", JSON.stringify(_by[what]))

func _press(actions: Array) -> void:
	Game.exo.eye.pitch = 0.0
	for a: StringName in actions:
		bot.press(a, 0.5)

func _blast(id: StringName) -> void:
	for plan in CityPlans.all():
		if plan.id == id:
			var n := 0
			for p in plan.parts:
				if p.on.is_empty() and p.role in [CityPart.COLUMN, CityPart.CORE] and n < 14:
					n += 1
					var at: Vector3 = plan.xf * p.xf.origin
					Wreck.blast(at + Vector3.UP * 1.5, 2.0, 1400.0, 3000.0, Game.exo)
					if n == 1:
						put(at + Vector3(0, 0.2, 14))

func _car() -> void:
	for b in get_tree().get_nodes_in_group(&"loose"):
		if b.get_script() and b.get_script().resource_path.ends_with("car.gd"):
			put(b.global_position + Vector3(0, 0.2, 8))
			Hit.deal(b, Hit.make(Hit.BLAST, 900.0, b.global_position, Vector3.UP, Game.exo))
			return

func _process(_dt: float) -> void:
	pass
