extends PlayRun
## Hooks something that spins, or flies past, and holds on: the hook may drag the suit along, but it
## must not whirl it up to a speed that neither of them had.

func play() -> void:
	bot.on = false
	Game.exo.set(&"no_harm", true)
	var bad := 0
	var tried := 0
	var most := 0.0
	var i := -1
	for in_air: bool in [false, true]:
		for heavy: float in [1.0, 6.0, 12.0]:                  # of what a car weighs: hauled, or held on to
			for spin: float in [0.0, 6.0, 12.0, 25.0]:
				i += 1
				if i % parts != part:
					continue
				var got := await _hold(heavy, spin, in_air)
				if got.is_empty():
					continue
				tried += 1
				most = maxf(most, got.most)
				if got.most > maxf(45.0, got.edge * 1.3):
					bad += 1
					note("the hook whirls the exo up", Game.exo.global_position, "%.0f m/s, on %.0f kg turning at %.0f, %s" % [got.most, got.kg, spin, "in the air" if in_air else "standing"])
	result(bad == 0 and tried > 0, "Hooking a thing that spins does not fling the exo", {"tried": tried, "bad": bad, "most": snappedf(most, 0.1)})

func _hold(heavy: float, spin: float, in_air: bool) -> Dictionary:
	bot.rest()
	var at := Vector3(0, 0.2, 0)
	put(at)
	await ticks(10)
	var b := bot.loose_near(700.0, 2500.0, 400.0)
	if b == null:
		return {}
	var kg := b.mass
	b.mass = kg * heavy
	var layers := [b.collision_layer, b.collision_mask]
	b.collision_layer = 0
	b.collision_mask = 0
	b.global_position = at + Vector3(0, 7.0, -14.0)
	b.linear_velocity = Vector3.ZERO
	b.sleeping = false
	await ticks(2)
	b.collision_layer = layers[0]
	b.collision_mask = layers[1]
	if in_air:
		put(at + Vector3.UP * 6.0)
	for k in 12:
		b.linear_velocity = Vector3.ZERO
		bot.turn_to(b.global_position, 1.0)
		await ticks(1)
	bot.press(&"grapple", 3.0)
	var top := 0.0
	var hung := false
	for k in 180:
		await ticks(1)
		var g: Object = Game.exo.get(&"grapple")
		if not hung and (g.holding() or g.hauling()):
			hung = true
			b.angular_velocity = Vector3(0.3, 1.0, 0.2).normalized() * spin
		if hung:
			top = maxf(top, Game.exo.velocity.length())
			if not is_instance_valid(b):
				break
	bot.rest()
	print("WHIRL ", "air  " if in_air else "foot ", "%5.0f kg spin %4.1f hooked %s fastest %.1f" % [kg * heavy, spin, hung, top])
	if is_instance_valid(b):
		b.mass = kg
		b.linear_velocity = Vector3.ZERO
		b.angular_velocity = Vector3.ZERO
	await ticks(40)
	return {"most": top, "kg": kg * heavy, "edge": spin * 2.5} if hung else {}
