extends Node
## Chains of moves on the real buildings: how long from one to the next, and where they end.
var d: Node

func run() -> void:
	var only := str(Game.args.get("part", ""))
	for part: String in ["hook_ram", "out", "kick_hook", "slam_catch", "roof"]:
		if only == "" or only == part:
			await call(part)

func _stand(at: Vector3, to: Vector3) -> void:
	var exo: Exo = d.exo
	d.want.grapple = false
	d.want.pile = false
	d.want.plate = false
	d.want.move = Vector2.ZERO
	exo.respawn(Transform3D(Basis.looking_at((to - at) * Vector3(1, 0, 1), Vector3.UP), at))
	await d.ticks(24)
	d.look_at_point(to)
	await d.ticks(4)

## From the street up to the third floor of Halden and straight in.
func hook_ram() -> void:
	var exo: Exo = d.exo
	var plan: CityPlan = CityPlans.get_plan(&"halden")
	var mid: Vector3 = plan.xf * plan.bounds.get_center()
	for side: float in ([-1.0] if DisplayServer.get_name() != "headless" else [-1.0, 1.0]):
		var face := mid + (plan.xf.basis * Vector3(plan.bounds.size.x * 0.5 * side, 0, 0))
		var out := (plan.xf.basis * Vector3(side, 0, 0)).normalized()
		var from := Vector3(face.x, 0.3, face.z) + out * 24.0
		await _stand(from, Vector3(face.x, 11.0, face.z))
		d.say("hook_ram: at Halden, side %d" % side)
		await d.snap("street")
		d.want.grapple = true
		var bit: int = await d.until(func() -> bool: return exo.grapple.holding(), 60)
		d.want.pile = true
		d.want.move = Vector2(0, 1)
		d.say("bit after %d" % bit)
		var near: int = await d.until(func() -> bool:
			var see := exo.aim(8.0)
			return not see.is_empty(), 90)
		d.say("near after %d" % near)
		await d.snap("near")
		d.want.pile = false
		d.want.grapple = false
		await d.ticks(12)
		d.say("rammed")
		await d.snap("ram")
		await d.ticks(20)
		d.say("then")
		await d.snap("in")
		await d.ticks(50)
		d.say("a second later, %.1f m in" % (-(exo.global_position - face).dot(out)))
		await d.snap("inside")

## Inside the tower's fourth floor: ram out through the outer wall, thrust, hook on to what is there.
func out() -> void:
	var exo: Exo = d.exo
	var plan: CityPlan = CityPlans.get_plan(StringName(str(Game.args.get("house", "tower"))))
	var mid: Vector3 = plan.xf * plan.bounds.get_center()
	var half: Vector3 = plan.bounds.size * 0.5
	var way := (Vector3.ZERO - mid) * Vector3(1, 0, 1)
	way = (Vector3(signf(way.x), 0, 0) if absf(way.x) > absf(way.z) else Vector3(0, 0, signf(way.z)))
	var from := mid + way * (absf(half.dot(way)) - 11.0)
	from.y = float(str(Game.args.get("up", "14.2")))
	await _stand(from, from + way * 40.0 + Vector3.UP * 2.0)
	d.say("out: inside %s" % str(way))
	await d.snap("room")
	d.want.move = Vector2(0, 1)
	d.want.pile = true
	await d.ticks(66)
	var n := 0
	while n < 4 and not exo.ray(exo.chest(), exo.chest() + way * 14.0).is_empty():
		n += 1
		d.want.pile = false
		await d.ticks(3)
		await d.snap("ram")
		await d.ticks(5)
		d.want.pile = true
		await d.ticks(64)
		d.say("after ram %d" % n)
	await d.until(func() -> bool: return not exo.on_foot, 90)
	d.want.pile = false
	d.say("out in the air")
	await d.snap("out")
	await d.tap(&"thrust", 24)
	d.say("thrust")
	await d.snap("thrust")
	d.want.grapple = true
	var bit: int = await d.until(func() -> bool: return exo.grapple.holding(), 60)
	d.say("hook %d" % bit)
	await d.ticks(20)
	await d.snap("hooked")

## Run at a wall, jump, kick off it, hook what is on the other side.
func kick_hook() -> void:
	var exo: Exo = d.exo
	var tried := 0
	for id: StringName in [&"tower", &"garage", &"lot9", &"exchange", &"halden"]:
		var plan: CityPlan = CityPlans.get_plan(id)
		var mid: Vector3 = plan.xf * plan.bounds.get_center()
		var half: Vector3 = plan.bounds.size * 0.5
		for side: Vector3 in [Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(1, 0, 0), Vector3(0, 0, -1)]:
			var n := (plan.xf.basis * side).normalized()
			var across := n.cross(Vector3.UP)
			for off: float in [0.0, 5.0, -5.0, 9.0, -9.0]:
				var from: Vector3 = Vector3(mid.x, 0.2, mid.z) + n * (absf(half.dot(side)) + 11.0) + across * off
				var far := []
				for up: float in [1.0, 2.5, 4.0, 5.5]:
					var r := exo.ray(from + Vector3.UP * up, from + Vector3.UP * up - n * 16.0)
					far.append(-1.0 if r.is_empty() else r.distance)
				if far.min() < 8.0 or far.max() - far.min() > 0.5:
					continue
				tried += 1
				await _one_kick(id, from, n)
				break
			if tried >= int(str(Game.args.get("tries", "6"))):
				return

func _one_kick(id: StringName, from: Vector3, n: Vector3) -> void:
	var exo: Exo = d.exo
	await _stand(from, from - n * 11.0 + Vector3.UP * 3.0)
	var kicked := [0]
	var see := func(k: StringName) -> void: kicked[0] += int(k == &"wall")
	exo.jumped.connect(see)
	d.want.move = Vector2(0, 1)
	await d.until(func() -> bool:
		var r := exo.ray(exo.chest(), exo.chest() - n * 12.0)
		return not r.is_empty() and r.distance < 4.6, 90)
	await d.tap(&"jump")
	await d.until(func() -> bool: return not exo.wall.is_empty() and exo.wall.normal.dot(n) > 0.7, 50)
	d.say("%s: at the wall" % id)
	await d.snap("wall")
	await d.tap(&"jump")
	await d.ticks(4)
	d.say("kicked %d" % kicked[0])
	# A player turns to where there is something to hook: the nearest of the block's middle, up a bit.
	var to: Vector3 = (Vector3(0, 16, 20) - exo.eye.eye_now()).normalized()
	await d.turn(rad_to_deg(atan2(-to.x, -to.z)), rad_to_deg(asin(to.y)) + 4.0, 12)
	await d.snap("away")
	await d.tap(&"jump")
	await d.ticks(8)
	await d.tap(&"thrust")
	d.want.grapple = true
	var bit: int = await d.until(func() -> bool: return exo.grapple.holding(), 40)
	d.say("hook after the kick %d, %.0f m away" % [bit, exo.grapple.hook_at.distance_to(exo.global_position) if bit > 0 else 0.0])
	await d.snap("line")
	await d.ticks(40)
	d.say("on the line")
	exo.jumped.disconnect(see)

## High over the street, slam down between the cars, then the palm takes what flies up.
func slam_catch() -> void:
	var exo: Exo = d.exo
	var cars := get_tree().get_nodes_in_group(&"car")
	var best: Node3D = null
	var most := -1
	for c: Node3D in cars:
		var near := 0
		for o: Node3D in cars:
			if o.global_position.distance_to(c.global_position) < 9.0:
				near += 1
		if near > most and c.global_position.y < 3.0:
			most = near
			best = c
	if best == null:
		d.say("no cars")
		return
	var at := best.global_position + Vector3(3.4, 0, 0)
	await _stand(at + Vector3.UP * 34.0, at + Vector3(0, 0, -1) + Vector3.UP * 34.0)
	exo.eye.pitch = -1.4
	d.want.pile = true
	exo.velocity = Vector3.ZERO
	await d.ticks(58)
	d.say("over %s, %d cars near" % [best.name, most])
	await d.snap("above")
	d.want.pile = false
	var last := Vector3.ZERO
	for i in 90:
		await d.ticks(1)
		var now: Vector3 = best.linear_velocity
		if Game.args.has("trace") and now.distance_to(last) > 1.5:
			print("DRIVE   tick %d: car v %s (was %s) at %s, exo %s v %s %s" % [i, now.snapped(Vector3.ONE * 0.1), last.snapped(Vector3.ONE * 0.1), best.global_position.snapped(Vector3.ONE * 0.01), exo.global_position.snapped(Vector3.ONE * 0.01), exo.velocity.snapped(Vector3.ONE * 0.1), PileDriver.State.keys()[exo.pile.state]])
		last = now
		if exo.on_foot: break
	d.say("slammed")
	await d.snap("slam")
	await d.ticks(4)
	d.look_at_point(best.global_position)
	d.want.plate = true
	for i in 10:
		await d.ticks(1)
		if exo.belt: print("DRIVE   car v %s exo %s v %s hands %s mark %s palm %s moves busy %s car %.1f m" % [best.linear_velocity.snapped(Vector3.ONE * 0.1), exo.global_position.snapped(Vector3.ONE * 0.01), exo.velocity.snapped(Vector3.ONE * 0.1), exo.hands.left, exo.hands.mark.get("left"), exo.belt.palm.on, exo.moves.busy() if exo.moves else "?", best.global_position.distance_to(exo.chest())])
	d.say("hands %s %s %s, car is at %s, %.1f m/s; palm %s holds %d" % [exo.hands.left, exo.hands.right, exo.hands.mark, str(best.global_position), (best as RigidBody3D).linear_velocity.length() if best is RigidBody3D else 0.0, exo.belt.palm.on if exo.belt else "?", exo.belt.palm.held.size() if exo.belt else 0])
	for i in 50:
		await d.ticks(1)
		if Game.args.has("trace"):
			print("DRIVE   %d exo %s v %s | car %s v %s w %.1f held %s | %s palm %s moves %s led %s" % [i, exo.global_position.snapped(Vector3.ONE * 0.01), exo.velocity.snapped(Vector3.ONE * 0.1), best.global_position.snapped(Vector3.ONE * 0.01), best.linear_velocity.snapped(Vector3.ONE * 0.1), best.angular_velocity.length(), best.freeze, exo.hands.left, exo.belt.palm.on, exo.moves.busy(), exo.mantling])
	d.say("palm holds %d, %.0f kg" % [exo.belt.palm.held.size(), exo.belt.palm.weight()])
	await d.snap("palm")

func roof() -> void:
	pass
