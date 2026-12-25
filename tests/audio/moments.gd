extends PlayRun
## The moments hear.sh can record. Each puts the exo somewhere in the real city, says who else is
## there, and presses the buttons at the right times. What is heard is what the player hears.

var keys := {}                      ## button of ExoInput -> array of [from, to]
var move := func(_t: float) -> Vector2: return Vector2.ZERO
var events: Array = []              ## [time, Callable]
var look := Callable()              ## (t) -> Vector3: where the eye turns to
var clock_t := -1.0                 ## seconds since the moment began, below 0: not yet
var _ended := false

## As in PlayRun, but nothing is ever drawn.
func standing() -> bool:
	for i in 1200:
		await get_tree().process_frame
		RenderingServer.render_loop_enabled = false
		if is_instance_valid(Game.exo) and Game.exo.is_inside_tree():
			await ticks(20)
			return true
	return false

func play() -> void:
	var what := str(Game.args.get("moment", "moves"))
	bot.on = false
	Game.exo.set(&"no_harm", true)
	for r in Game.robots():
		r.queue_free()
	if not Game.args.has("music"):
		AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Music"), true)
	var secs: float = await call("moment_" + what)
	Game.exo.brain = _drive
	clock_t = 0.0
	var from := Engine.get_process_frames()
	while clock_t < secs:
		await get_tree().process_frame
	print("HEARD %s %.3f %.3f" % [what, from / 60.0, Engine.get_process_frames() / 60.0])

func _drive(i: ExoInput, dt: float) -> void:
	if clock_t < 0.0:
		return
	clock_t += dt
	i.clear()
	i.move = move.call(clock_t)
	if look.is_valid():
		bot.turn_to(look.call(clock_t), dt, 5.0)
	for k: StringName in keys:
		for span: Array in keys[k]:
			if clock_t >= span[0] and clock_t < span[1]:
				i.set(k, true)
	for e: Array in events:
		if e.size() == 2 and clock_t >= e[0]:
			e.append(true)
			(e[1] as Callable).call()

func press(what: StringName, from: float, to: float) -> void:
	if not keys.has(what):
		keys[what] = []
	keys[what].append([from, to])

func at(when: float, what: Callable) -> void:
	events.append([when, what])

func hit(points: float, from: Vector3, push := 0.0) -> void:
	var exo := Game.exo
	exo.take_hit(Hit.make(Hit.SHOT, points, exo.chest(), (exo.chest() - from).normalized(), null, null, push))

## Stands the exo at a place, looking at another, until the sound of it coming back has gone.
func stand(where: Vector3, at_: Vector3, settle := 3.0) -> void:
	var d := at_ - where
	put(where, atan2(-d.x, -d.z))
	Game.exo.eye.pitch = clampf(atan2(at_.y - where.y - 2.12, Vector2(d.x, d.z).length()), -1.4, 1.4)
	await wait(settle)

func on_ground(x: float, z: float) -> Vector3:
	return Vector3(x, ground(x, z, 3.0, 0.0) + 0.1, z)

# --- the exo ----------------------------------------------------------------

## Walks, runs, jumps twice, bursts in the air, lands, bursts along the ground and stops.
func moment_moves() -> float:
	await stand(on_ground(44, 66), Vector3(44, 2, -60))
	move = func(t: float) -> Vector2: return Vector2(0, 0.45) if t > 0.4 and t < 2.2 else (Vector2(0, 1) if t >= 2.2 and t < 8.6 else Vector2.ZERO)
	press(&"jump", 4.2, 4.5)
	press(&"jump", 4.75, 5.05)
	press(&"thrust", 5.4, 5.45)
	press(&"thrust", 7.6, 7.65)
	return 10.0

## Hooks a wall high up, is reeled in, lets go and comes down.
func moment_hook() -> float:
	await stand(on_ground(44, 10), Vector3(20, 22, -40), 0.4)
	var best := Vector3.INF
	var far := 0.0
	for k in 48:
		for up: float in [14.0, 18.0, 22.0]:
			var a := k * TAU / 48.0
			var eye := bot.eye_at()
			var h := Phys.ray(Game.exo, eye, eye + Vector3(cos(a) * 48.0, up, sin(a) * 48.0), Layers.WORLD)
			if h and absf(h.normal.y) < 0.3:
				var d: float = eye.distance_to(h.position)
				if d > far and d < 46.0 and d > 26.0:
					far = d
					best = h.position
	await stand(on_ground(44, 10), best)
	press(&"grapple", 0.6, 2.3)
	return 6.0

## Two jabs, then the full charge and the blow, into the concrete of a real building.
func moment_pile() -> float:
	var w := wall(3.1)
	await stand(w[0], w[1])
	press(&"pile", 0.5, 0.55)
	press(&"pile", 1.05, 1.10)
	press(&"pile", 2.0, 3.35)
	return 6.5

## The spike stays in, and the second blow drives it.
func moment_spike() -> float:
	var w := wall(3.6)
	await stand(w[0], w[1])
	press(&"pile", 0.4, 1.15)
	press(&"pile", 2.4, 2.45)
	press(&"pile", 2.9, 2.95)
	return 5.5

## The plate comes up, eats a burst, and gives it all back.
func moment_plate() -> float:
	await stand(on_ground(44, 40), Vector3(44, 2, -20))
	press(&"plate", 0.4, 3.0)
	for i in 9:
		at(0.95 + i * 0.13, func() -> void: hit(9.0, Game.exo.global_position + Vector3(0, 3, -24), 260.0))
	at(2.45, func() -> void: hit(40.0, Game.exo.global_position + Vector3(2, 2, -24), 1500.0))
	return 5.0

# --- the gadgets ------------------------------------------------------------

## A button the belt reads itself.
func button(what: StringName, from: float, to: float) -> void:
	at(from, func() -> void: Input.action_press(what))
	at(to, func() -> void: Input.action_release(what))

## A loose block of that many kilos.
func lump(where: Vector3, size: float, kg: float, surface := &"concrete") -> RigidBody3D:
	var b := RigidBody3D.new()
	b.mass = kg
	b.collision_layer = Layers.LOOSE
	b.collision_mask = Layers.LOOSE_MASK
	b.add_to_group(&"loose")
	b.set_meta(&"surface", surface)
	var c := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3.ONE * size
	c.shape = box
	b.add_child(c)
	b.position = where
	Game.home().add_child(b)
	return b

## Fourteen of them, from a football to a stove, a few of steel.
func heap(mid: Vector3, wide: float) -> void:
	for i in 14:
		var a := i * 2.4
		var size := 0.35 + 0.07 * (i % 7)
		lump(mid + Vector3(cos(a), 0, sin(a)) * wide * sqrt((i + 1) / 14.0) + Vector3.UP * (size * 0.5 + 0.05), size, 1500.0 * size * size * size, &"metal" if i % 4 == 1 else &"concrete")

## One end on each of two blocks: they are hauled together. Then the rope is cut.
func moment_tether() -> float:
	var one := lump(on_ground(40, 24) + Vector3.UP * 0.6, 1.2, 1400.0)
	var two := lump(on_ground(49, 23) + Vector3.UP * 0.6, 1.2, 1100.0, &"metal")
	await stand(on_ground(44, 40), one.position)
	look = func(t: float) -> Vector3: return one.global_position if t < 0.8 else two.global_position
	button(&"tether", 0.6, 0.66)
	button(&"tether", 1.7, 1.76)
	button(&"cut", 4.2, 4.26)
	return 6.0

## It pulls the heap into a lump, holds it, and flips.
func moment_puck() -> float:
	var mid := on_ground(44, 24)
	heap(mid, 7.0)
	await stand(on_ground(44, 40), mid)
	button(&"puck", 0.5, 0.56)
	button(&"puck", 4.0, 4.06)
	return 7.0

## The fork goes into a wall and shakes it until it gives.
func moment_fork() -> float:
	var w := wall(11.0)
	await stand(w[0], w[1] + Vector3.UP * 1.5)
	button(&"resonator", 0.5, 0.56)
	return 8.5

## The palm fills itself, throws one, and then all of it.
func moment_palm() -> float:
	var mid := on_ground(44, 32)
	heap(mid, 3.0)
	await stand(on_ground(44, 40), mid)
	press(&"plate", 0.5, 3.6)
	press(&"pile", 2.4, 2.46)
	return 5.5

## Most of a ton on the hook, wound up and let go.
func moment_swing() -> float:
	var b := lump(on_ground(44, 26) + Vector3.UP * 0.6, 1.1, 900.0)
	await stand(on_ground(44, 40), b.position)
	press(&"grapple", 0.5, 4.2)
	press(&"pile", 1.4, 4.1)
	return 6.5

# --- breaking ---------------------------------------------------------------

## A face of a real building with room in front of it: [where to stand, what to look at].
func wall(gap: float, id := "") -> Array:
	var best: Array = []
	for p in street():
		for k in 16:
			var a := k * TAU / 16.0
			var d := Vector3(cos(a), 0, sin(a))
			var from := p + Vector3.UP * 1.7
			var h := Phys.ray(Game.exo, from, from + d * 30.0, Layers.WORLD)
			if not h or absf(h.normal.y) > 0.1 or h.normal.dot(-d) < 0.92:
				continue
			var house := Wreck.house_of(h.collider)
			if house == null or (id != "" and str(house.name).to_lower().find(id) < 0):
				continue
			var s := str(Sfx.call(&"surface_of", h.collider)) if Sfx.has_method(&"surface_of") else ""
			var stuff := str(h.collider.get_meta(&"surface", "concrete"))
			if stuff != "concrete":
				continue
			var spot: Vector3 = h.position + h.normal * gap
			spot.y = ground(spot.x, spot.z, 3.0, 0.0) + 0.1
			if not fits(spot) or spot.y > 1.0:
				continue
			best = [spot, h.position]
			print("wall of ", house.name, " at ", h.position, " ", stuff, " ", s)
			return best
	return best

## A window, a wall, a pillar: a few metres away, half a second between them.
func moment_break() -> float:
	var w := wall(7.0)
	await stand(w[0], w[1])
	var mid: Vector3 = w[1]
	at(0.5, func() -> void: Fx.play(&"glass_break", mid + Vector3(0, 2, 0), 1.0, Vector3.UP))
	at(1.7, func() -> void: Wreck.hit(mid, (mid - Game.exo.global_position).normalized(), 260.0, 0.8, Hit.PILE, Game.exo))
	at(3.2, func() -> void: Wreck.blast(mid + Vector3.UP * 0.8, 3.2, 700.0, 2500.0, Game.exo))
	return 6.5

## A whole building loses its feet on one side and comes down.
func moment_collapse() -> float:
	var plan: CityPlan
	for p in CityPlans.all():
		if str(p.id) == str(Game.args.get("house", "exchange")):
			plan = p
	var feet: Array[Vector3] = []
	for p in plan.parts:
		if p.on.is_empty() and p.role in [CityPart.COLUMN, CityPart.CORE]:
			feet.append(plan.xf * p.xf.origin)
	feet.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.length() < b.length())
	feet = feet.slice(0, maxi(1, ceili(feet.size() * float(Game.args.get("share", "0.5")))))
	var mid := (plan.xf * plan.bounds.get_center()) * Vector3(1, 0, 1)
	var off := (-mid if mid.length() > 30.0 else Vector3.BACK).normalized() * (16.0 + 0.5 * minf(plan.bounds.size.x, 80.0))
	var spot := mid + off
	await stand(on_ground(spot.x, spot.z), mid + Vector3.UP * 12.0)
	print("collapse of ", plan.id, " with ", feet.size(), " feet, from ", spot)
	for i in feet.size():
		var f := feet[i]
		at(0.5 + i * 0.12, func() -> void:
			for y: float in [0.8, 2.4]:
				Wreck.blast(f + Vector3.UP * y, 2.0, 700.0, 3000.0, null))
	return float(Game.args.get("secs", "14"))

# --- robots -----------------------------------------------------------------

func foe(kind: StringName, where: Vector3, secs: float) -> float:
	var r := Game.spawn(kind, where)
	look = func(_t: float) -> Vector3: return bot.heart(r) if is_instance_valid(r) and r.is_inside_tree() else Game.exo.global_position + Vector3(0, 2, -20)
	return secs

## It comes round the corner, sees you, runs at you and strikes.
func moment_bulwark() -> float:
	await stand(on_ground(44, 40), Vector3(44, 2, -20))
	return await foe(&"bulwark", on_ground(44, 4), 12.0)

func moment_hornet() -> float:
	await stand(on_ground(44, 40), Vector3(44, 12, -20))
	return await foe(&"hornet", Vector3(44, 20, -14), 13.0)

func moment_landlord() -> float:
	await stand(on_ground(30, 44), Vector3(0, 12, 0))
	return await foe(&"landlord", on_ground(-6, 4), 14.0)

func moment_paver() -> float:
	await stand(on_ground(44, 40), Vector3(44, 2, -20))
	return await foe(&"paver", on_ground(44, 6), 12.0)

func moment_kites() -> float:
	await stand(on_ground(44, 40), Vector3(44, 12, -20))
	return await foe(&"kites", Vector3(44, 14, 4), 11.0)

# --- all of it --------------------------------------------------------------

## The bot plays: a Bulwark, a Hornet, kites. For the mix as a whole, with the music.
func moment_fight() -> float:
	await stand(on_ground(44, 40), Vector3(44, 2, -20))
	Sfx.music(&"fight")
	for k in names_in("kinds") if Game.args.has("kinds") else [&"bulwark", &"hornet", &"kites"]:
		Game.spawn(k, spot_for(k))
	bot.on = true
	return float(Game.args.get("secs", "45"))
