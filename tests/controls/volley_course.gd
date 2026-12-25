extends "res://tests/controls/boss_course.gd"
## The Landlord's kegs against the left hand: what does a player keep of his hull who just stands,
## who holds the guard and looks at the boss, who holds it and looks at the kegs, or only presses it
## when they are close? And do they go back when he lets go?
##   bash tests/exo/drive.sh ../../controls/volley_course /tmp/out --from=warmup_1 --dry

func run() -> void:
	exo = d.exo
	exo.brain = Callable()
	boss = Game.spawn(&"landlord", Story.spot("boss")) as Landlord
	await d.ticks(60)
	for how: String in ["stands there", "guard, looks at the boss", "guard, looks at the kegs", "guard late, looks at the kegs"]:
		await _volley(how)

func _volley(how: String) -> void:
	_calm()
	boss.target = null
	await d.ticks(5)
	_stand(Vector3(0, 0, -30))
	exo.hull = exo.tune.hull
	exo.repaired.emit()
	await d.ticks(20)
	var caught := [0]
	var threw := [0]
	var on_catch := func(_b: Variant = null) -> void: caught[0] += 1
	var on_throw := func(_b: Variant = null) -> void: threw[0] += 1
	exo.belt.palm_caught.connect(on_catch)
	exo.belt.palm_threw.connect(on_throw)
	var lost := [0.0]
	var on_hurt := func(a: Variant = null, _b: Variant = null, _c: Variant = null) -> void:
		lost[0] += (a as Hit).amount if a is Hit else 0.0
		exo.hull = exo.tune.hull                 # it only counts: nobody dies here
	exo.hurt.connect(on_hurt)
	var hull := boss.hull
	boss.target = exo
	boss._start(Landlord.Do.VOLLEY)
	var kegs := 0
	var seen := {}
	for i in 420:
		var near: Node3D = null
		var far := INF
		for s: Node3D in get_tree().get_nodes_in_group(&"catchable"):
			if s.get(&"held") == true or s.get(&"by") == exo:
				continue
			seen[s.get_instance_id()] = true
			var a: float = s.global_position.distance_to(exo.global_position)
			if a < far:
				far = a
				near = s
		if how.ends_with("kegs") and near != null:
			d.look_at_point(near.global_position)
		else:
			d.look_at_point(boss.center())
		var up := how != "stands there" and (not how.contains("late") or far < 22.0)
		if up and i < 330:
			Input.action_press(&"guard")
		elif i >= 330 or (how.contains("late") and near == null):
			d.look_at_point(boss.center())
			await d.ticks(4)
			Input.action_release(&"guard")
		await d.ticks(1)
		if boss.act != Landlord.Do.VOLLEY:
			_calm()
	Input.action_release(&"guard")
	kegs = seen.size()
	await d.ticks(120)
	d.say("%-32s | %d kegs, %d caught, %d thrown back, the player lost %.0f, the boss %.0f" % [how, kegs, caught[0], threw[0], lost[0], hull - boss.hull])
	exo.hurt.disconnect(on_hurt)
	exo.belt.palm_caught.disconnect(on_catch)
	exo.belt.palm_threw.disconnect(on_throw)
