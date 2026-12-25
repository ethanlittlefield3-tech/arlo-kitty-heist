extends PlayRun
## An air robot against a player who only stands there, in the real city, several times over: how
## soon it is there, how much of the time it sees him, how often it hits, whether it gets stuck or
## runs into houses, how long until he is down, and that it finds him again after that.
##   tools/godot/godot --headless --path . --fixed-fps 60 res://tests/air/city.tscn -- --kind=hornet --seed=1 --secs=60 --rounds=3

func _ready() -> void:
	title = "air"
	if get_tree().current_scene == self:
		# It has to outlive the scene it was started from.
		var me := duplicate() as Node
		me.name = "AirCity"
		get_tree().root.add_child.call_deferred(me)
		Game.next_mode = mode()
		get_tree().change_scene_to_file.call_deferred(scene())
		return
	super()


func play() -> void:
	var kind := StringName(str(Game.args.get("kind", "hornet")))
	for i in int(Game.args.get("rounds", "3")):
		await _one(kind, i)


func _one(kind: StringName, n: int) -> void:
	for r in Game.robots():
		r.queue_free()
	await ticks(3)
	var exo := Game.exo as Exo
	# On the street or on a roof, not always at the start.
	var spots: Array[StringName] = [&"start", &"warmup_2", &"warmup_4", &"warmup_1", &"warmup_3"]
	var at: Transform3D = Game.city.call(&"spawn_point", spots[(n + int(rng.seed)) % spots.size()])
	exo.respawn(at)
	if Game.args.has("nolift"):
		exo.platform_on_leave = CharacterBody3D.PLATFORM_ON_LEAVE_DO_NOTHING
	await ticks(5)
	var got := {"hits": 0, "hurt": 0.0, "downs": [], "first": -1.0, "bumps": 0, "worst_bump": 0.0, "stuck": 0.0}
	var t0 := time
	var hurt := func(h: Hit) -> void:
		got.hits += 1
		got.hurt += h.amount
		if got.first < 0.0:
			got.first = snappedf(time - t0, 0.1)
	var down := func() -> void: (got.downs as Array).append(snappedf(time - t0, 0.1))
	exo.hurt.connect(hurt)
	exo.died.connect(down)
	var from := Story.spot("air")
	var foe := Game.spawn(kind, from) as Flyer
	var f0 := foe
	foe.touched.connect(func(_p: RobotPart, other: Node3D, _j: float, _at: Vector3, speed: float) -> void:
		if not f0.flung and speed > 3.0 and not other.is_in_group(&"loose") and not other.is_in_group(&"player"):
			got.bumps += 1
			got.worst_bump = maxf(got.worst_bump, speed)
			if Game.args.has("log"):
				print("t %5.1f  BUMP %s on %s at %s with %.1f m/s, doing %s, v %s" % [time - t0, _p.id, path_of(other), _at.snappedf(0.1), speed, foe_state(f0), f0.velocity().snappedf(0.1)]))
	var lost := {}
	foe.hurt_taken.connect(func(h: Hit) -> void:
		var what := "%s by %s" % [h.kind, "nobody" if not is_instance_valid(h.by) else ("the player" if h.by == exo else ("itself" if h.by == f0 else str(h.by.name)))]
		lost[what] = roundi(lost.get(what, 0) + h.amount))
	var saw := 0
	var ticks_ := 0
	var far := 0.0
	var states := {}
	var was := foe.core.global_position
	var v_was := Vector3.ZERO
	var fastest := 0.0
	while time - t0 < seconds and is_instance_valid(foe) and not foe.dead:
		for i in 6:
			await ticks(1)
			var v := exo.velocity
			fastest = maxf(fastest, v.length())
			if (v - v_was).length() > 9.0 and Game.args.has("log"):
				var near := []
				for b in Phys.around(exo, exo.global_position + Vector3.UP, 4.0, Layers.ROBOTS | Layers.LOOSE | Layers.SHOTS, 8):
					near.append("%s v %s at %s" % [path_of(b).get_file(), Phys.velocity_at(b, (b as Node3D).global_position).snappedf(0.1), (b as Node3D).global_position.snappedf(0.1)])
				var touch := []
				for k in exo.get_slide_collision_count():
					touch.append("%s n %s" % [path_of(exo.get_slide_collision(k).get_collider()), exo.get_slide_collision(k).get_normal().snappedf(0.01)])
				print("t %6.2f  THROWN %s -> %s at %s  near %s  touches %s" % [time - t0, v_was.snappedf(0.1), v.snappedf(0.1), exo.global_position.snappedf(0.1), near, touch])
			v_was = v
		if not is_instance_valid(foe) or foe.dead:
			break
		ticks_ += 1
		saw += int(foe.sight)
		far += foe.core.global_position.distance_to(exo.global_position)
		var s: Variant = foe_state(foe)
		states[s] = int(states.get(s, 0)) + 1
		if foe.want_vel.length() > 3.0 and foe.core.global_position.distance_to(was) < 0.12:
			got.stuck += 0.1
		was = foe.core.global_position
		if Game.args.has("log") and ticks_ % int(Game.args.get("log")) == 0:
			print("t %5.1f  state %s  at %s  v %4.1f  want %4.1f  far %5.1f  sight %s  hull %.2f  exo %d at %s" % [time - t0, s, foe.core.global_position.snappedf(0.1), foe.velocity().length(), foe.want_vel.length(), foe.core.global_position.distance_to(exo.global_position), foe.sight, foe.hull01(), exo.hull, exo.global_position.snappedf(0.1)])
	exo.hurt.disconnect(hurt)
	exo.died.disconnect(down)
	var alive := is_instance_valid(foe) and not foe.dead
	var share := {}
	for s in states:
		share[s] = snappedf(float(states[s]) / maxf(ticks_, 1.0), 0.01)
	result(alive and got.hits > 0, "%s %d" % [kind, n], {"from": from.snappedf(1.0), "secs": snappedf(time - t0, 0.1), "alive": alive, "hull": snappedf(foe.hull01(), 0.01) if alive else 0.0,
		"sees": snappedf(float(saw) / maxf(ticks_, 1.0), 0.01), "far": snappedf(far / maxf(ticks_, 1.0), 0.1), "first": got.first, "hits": got.hits, "hurt": roundi(got.hurt),
		"downs": got.downs, "thrown": snappedf(fastest, 0.1), "bumps": got.bumps, "worst_bump": snappedf(got.worst_bump, 0.1), "stuck": snappedf(got.stuck, 0.1), "states": share, "lost": lost})
	if is_instance_valid(foe):
		foe.queue_free()
	await ticks(10)


func foe_state(foe: Flyer) -> Variant:
	for what: StringName in [&"doing", &"mode", &"mind"]:
		if foe.get(what) != null:
			return foe.get(what)
	return -1
