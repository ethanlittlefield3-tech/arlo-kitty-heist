extends "res://tests/play/runs/soak.gd"
## A long fight that takes half the block down: robots keep coming, the bot fights on, and every
## 25 seconds the pillars of one more building go. Writes down what each half minute costs, and
## whether the cost goes down again when the fight is over and everything lies still.
## --houses=6, --share=0.4 of the pillars

func play() -> void:
	var parts_of: Array = []
	for plan in CityPlans.all():
		if plan.id in [&"tower", &"exchange", &"halden", &"garage", &"lot9", &"viaduct", &"shops", &"fuel"]:
			parts_of.append(plan)
	var houses := mini(int(Game.args.get("houses", "6")), parts_of.size())
	numbers.quiet = await _cost(6.0)
	seconds = 25.0 * houses + 20.0
	var curve: Array = []
	var fight := func() -> void:
		await super_play()
		curve.append("over")
	fight.call()
	for i in houses:
		await wait(5.0)
		_take_down(parts_of[i])
		var c := await _cost(20.0)
		c.fell = str(parts_of[i].id)
		curve.append(c)
		print("SIEGE ", JSON.stringify(c))
	while curve[-1] is not String:
		await ticks(15)
	curve.pop_back()
	bot.on = false
	bot.rest()
	for r in get_tree().get_nodes_in_group(&"robots"):
		r.queue_free()
	await wait(25.0)
	var after := await _cost(8.0)
	after.fell = "all over, 25 s later"
	numbers.siege = curve
	numbers.after = after
	print("SIEGE ", JSON.stringify(after))
	# Rubble and wrecks stay, so it never costs quite as little as an untouched block.
	result(after.scripts <= numbers.quiet.scripts * 2.0 + 1.0 and after.physics <= numbers.quiet.physics + 1.0 and after.moves <= numbers.quiet.moves + 30,
		"After a fight that took half the block down the game lies still again and costs little", {"before": numbers.quiet, "after": after})

func super_play() -> void:
	await super.play()

func _take_down(plan: CityPlan) -> void:
	var feet: Array[Vector3] = []
	for p in plan.parts:
		if p.on.is_empty() and p.role in [CityPart.COLUMN, CityPart.CORE]:
			feet.append(plan.xf * p.xf.origin)
	feet.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.x < b.x)
	for f: Vector3 in feet.slice(0, maxi(1, ceili(feet.size() * float(Game.args.get("share", "0.4"))))):
		for y: float in [0.8, 2.4]:
			Wreck.blast(f + Vector3.UP * y, 2.0, 700.0, 3000.0, Game.exo)
		await ticks(6)

func _cost(secs: float) -> Dictionary:
	var a := clock.scripts.size()
	var b := clock.physics.size()
	var c := clock.frame.size()
	await wait(secs)
	var s := clock.scripts.slice(a); var p := clock.physics.slice(b); var f := clock.frame.slice(c)
	s.sort(); p.sort(); f.sort()
	var pick := func(x: PackedFloat32Array, share: float) -> float: return snappedf(x[int((x.size() - 1) * share)], 0.01) if x.size() else 0.0
	return {"scripts": pick.call(s, 0.5), "scripts_p99": pick.call(s, 0.99), "scripts_worst": pick.call(s, 1.0),
		"physics": pick.call(p, 0.5), "physics_p99": pick.call(p, 0.99), "physics_worst": pick.call(p, 1.0), "frame": pick.call(f, 0.5),
		"moves": clock.moving(), "loose": get_tree().get_nodes_in_group(&"loose").size(), "robots": Game.robots().size(), "nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))}
