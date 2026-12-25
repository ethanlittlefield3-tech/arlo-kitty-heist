extends PlayRun
## One robot at a time against one way of fighting, by the bot: can it be beaten that way, how
## long does it take, how much does it hurt the player, does it do anything to a player who only
## stands there. --kinds=... --ways=close,gadgets,shield,idle --limit=60
## --ways=hammer only runs up and clicks the punch as fast as it can: that must not win.
## --ways=mash presses every button at random, with its eye on the weak spot.

const WAYS := {
	"close": [&"ram", &"ram", &"jabs", &"slam", &"swing_at"],
	"gadgets": [&"car", &"car", &"tether", &"puck", &"palm", &"swing_at"],
	"shield": [&"shield", &"shield", &"jabs"],
	"hammer": [&"jabs"],
	"mash": [&"mash"],
	"idle": [],
}

var _last: Variant

func play() -> void:
	var some := names_in("kinds") if Game.args.has("kinds") else kinds()
	var limit := float(Game.args.get("limit", "60"))
	var i := 0
	for k in some:
		for w in str(Game.args.get("ways", "close,gadgets,shield,idle")).split(","):
			if i % parts == part:
				await _one(k, w, limit)
			i += 1

func _one(kind: StringName, way: String, limit: float) -> void:
	for r in Game.robots():
		r.queue_free()
	if is_instance_valid(_last):         # the beaten one too: the next would stand in its wreck
		_last.queue_free()
	var from := Transform3D(Basis.IDENTITY, Vector3(0, 0.1, 40))
	if in_city():
		from = Game.city.call(&"spawn_point", &"start")
	put(from.origin)
	await ticks(5)
	var exo := Game.exo
	exo.set(&"no_harm", true)
	var took := [0.0, 0]
	var count := func(hit: Hit) -> void:
		took[0] += hit.amount
		took[1] += 1
	exo.connect(&"hurt", count)
	var last: Array = [null]
	var heard := func(_r: Node3D, hit: Hit) -> void: last[0] = hit
	Game.robot_died.connect(heard)
	var from_what := {}
	var foe: Node3D = Game.spawn(kind, spot_for(kind))
	_last = foe
	if foe.has_signal(&"hurt_taken"):
		var had := [foe.get(&"hull")]
		foe.connect(&"hurt_taken", func(hit: Hit) -> void:
			var now: float = maxf(foe.get(&"hull"), 0.0)
			var what := str(hit.kind) + ("*" if hit.in_opening else "")
			from_what[what] = snappedf(from_what.get(what, 0.0) + had[0] - now, 1.0)
			had[0] = now)
	bot.plans.assign(WAYS[way])
	bot.plan = &""
	bot.on = way != "idle"
	var t0 := time
	var closest := INF
	while time - t0 < limit and is_instance_valid(foe) and foe.get(&"dead") != true:
		await ticks(6)
		if is_instance_valid(foe) and foe.is_inside_tree():
			closest = minf(closest, foe.global_position.distance_to(exo.global_position))
	bot.on = false
	bot.rest()
	var won: bool = not is_instance_valid(foe) or foe.get(&"dead") == true
	var left: float = foe.hull01() if not won and foe.has_method(&"hull01") else 0.0
	var h: Hit = last[0]
	var more := {"secs": snappedf(time - t0, 0.1), "hull_left": snappedf(left, 0.01), "hurt_player": roundi(took[0]), "hits_on_player": took[1], "closest": snappedf(closest, 0.1), "by": str(h.kind) if h else "", "from": from_what}
	if way == "idle":
		result(took[1] > 0, "%s hurts a player who stands still" % kind, more)
	else:
		result(won, "%s beaten by %s" % [kind, way], more)
	exo.disconnect(&"hurt", count)
	Game.robot_died.disconnect(heard)
	if is_instance_valid(foe) and not won:
		foe.queue_free()
	await ticks(30)
