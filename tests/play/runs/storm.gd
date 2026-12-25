extends PlayRun
## Breaks the block, building by building: takes the pillars of the ground floor along one side,
## as the player would, and looks at what comes down and what that costs. How much of the building
## still stands, the worst ticks, how much moves, how long until it lies still.
## --share=0.34 of the pillars, --only=tower,exchange, --middle

func play() -> void:
	bot.on = false
	Game.exo.set(&"no_harm", true)
	await wait(1.0)
	var rest := clock.moving()
	result(rest < 40, "The block lies still until somebody touches it", {"awake": rest})
	var share := float(Game.args.get("share", "0.34"))
	var only := names_in("only")
	var i := -1
	for plan in CityPlans.all():
		if not only.is_empty() and not only.has(plan.id):
			continue
		i += 1
		if i % parts == part:
			await _bring_down(plan, share, rest)

func _bring_down(plan: CityPlan, share: float, rest: int) -> void:
	var feet: Array[Vector3] = []
	for p in plan.parts:
		if p.on.is_empty() and p.role in [CityPart.COLUMN, CityPart.CORE]:
			feet.append(plan.xf * p.xf.origin)
	feet.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.x < b.x)
	if Game.args.has("middle"):              # the ones nearest the middle of the block first
		feet.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.length() < b.length())
	feet = feet.slice(0, maxi(1, ceili(feet.size() * share)))
	var house: Object = Game.city.get(&"buildings").get(plan.id) if in_city() else null
	# Stands well back, on the side of the block's middle, and looks at it.
	var mid := (plan.xf * plan.bounds.get_center()) * Vector3(1, 0, 1)
	var off := (-mid if mid.length() > 30.0 else Vector3.BACK).normalized() * (25.0 + 0.5 * minf(plan.bounds.size.x, 80.0))
	put(mid + off + Vector3.UP * 0.2, atan2(off.x, off.z))
	clock.clear()
	var t0 := time
	for f in feet:
		for y: float in [0.8, 2.4]:
			Wreck.blast(f + Vector3.UP * y, 2.0, 700.0, 3000.0, Game.exo)
		await ticks(6)
	await wait(1.0)
	await shot("storm-%s-falls" % plan.id)
	var still := -1.0
	var heap := {}                           # seconds after it fell -> how many still move
	while time - t0 < 60.0:
		await ticks(30)
		for at: int in [5, 10, 20, 30, 45]:
			if time - t0 >= at and not heap.has(at):
				heap[at] = clock.moving() - rest
		if clock.moving() <= rest + 20:
			await wait(1.5)                  # a groan, and the next floor goes
			if clock.moving() <= rest + 20:
				still = time - t0
				break
	var n := clock.numbers()
	n.pillars_taken = feet.size()
	n.heap = heap
	n.awake_end = clock.moving() - rest
	n.merge(_awake())
	n.still_after = snappedf(still, 0.1)
	n.loose = get_tree().get_nodes_in_group(&"loose").size()
	if house and house.get(&"full_kg"):
		n.stands = snappedf(house.stands_kg / house.full_kg, 0.01)
	Game.exo.eye.pitch = 0.12
	await shot("storm-%s" % plan.id)
	result(still > 0.0, "What fell of the %s lies still again" % plan.id, n)

## What is still awake: how many of them really move, and how many are only kept awake.
func _awake() -> Dictionary:
	var moves := 0
	var held := 0
	for b: Node in get_tree().get_nodes_in_group(&"loose"):
		if b is RigidBody3D and b.is_inside_tree() and not b.sleeping and not b.freeze:
			if b.linear_velocity.length() > 0.15 or b.angular_velocity.length() > 0.15:
				moves += 1
			else:
				held += 1
	return {"end_moves": moves, "end_lies_awake": held}
